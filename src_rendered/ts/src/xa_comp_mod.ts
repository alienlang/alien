// [Alien pure view (ts) | 950 fns, 0 structs | 142 effectful]
// effects: sys-exec=2, xa-jit-call=2, io=8
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** List of strings used across compiler-driver symbol, export, and path tables. */
export type XaCompStrList = readonly string[];

/** Pair of strings used for compiler-driver name/label mappings. */
export type XaCompStrPair = [string, string];

/** Map from string labels or symbols to 64-bit offsets or indices. */
export type XaCompU64Map = ReadonlyMap<string, bigint>;

/** Generic association list mapping keys of type `k` to values of type `v`. */
export type XaCompAlist<K, V> = readonly [K, V][];

/** String-keyed association list alias for compiler-driver tables. */
export type XaCompStrAlist<V> = readonly [string, V][];

/** Fixnum-keyed association list alias for compiler-driver tables. */
export type XaCompFxAlist<V> = readonly [bigint, V][];

/** Checked unary predicate function type used by compiler-driver filters. */
export type XaCompPred<A> = ((a0: A) => boolean);

/** Assign function parameters to available GPRs or frame spill slots (always spilling boxed parameters). */
export function xaAssignParams(params: unknown, regs: unknown, boxed: unknown, slot: unknown, env: unknown, locs: unknown): unknown {
  if ((params === null)) {
    return [env, reverse(locs), slot, regs];
  } else {
    const pname = String(head(params));
    const isbox = al_bool((al_bool((xaAvlGet(pname, boxed) === null)) === null));
    if (((isbox === null) && (al_bool((regs === null)) === null))) {
      return xaAssignParamReg(pname, head(regs), tail(params), tail(regs), boxed, slot, env, locs);
    } else {
      const boxflag = 0n;
      if (al_truthy(isbox)) {
        return xaAssignParamSlot(pname, 1n, tail(params), regs, boxed, slot, env, locs);
      } else {
        return xaAssignParamSlot(pname, 0n, tail(params), regs, boxed, slot, env, locs);
      }
    }
  }
}

/** Bind one parameter to a GPR location (`kind 0`) and recurse on the remaining parameters. */
export function xaAssignParamReg(pname: unknown, reg: unknown, rem: unknown, rregs: unknown, boxed: unknown, slot: unknown, env: unknown, locs: unknown): unknown {
  const loc = [0n, reg, 0n];
  const nenv = cons(cons(pname, loc), env);
  return xaAssignParams(rem, rregs, boxed, slot, nenv, cons(loc, locs));
}

/** Bind one parameter to a stack frame slot (`kind 1`, recording its boxed flag) and advance the slot counter. */
export function xaAssignParamSlot(pname: unknown, bflag: unknown, rem: unknown, regs: unknown, boxed: unknown, slot: unknown, env: unknown, locs: unknown): unknown {
  const loc = [1n, slot, bflag];
  const nenv = cons(cons(pname, loc), env);
  return xaAssignParams(rem, regs, boxed, (slot + 1n), nenv, cons(loc, locs));
}

/** Populate a lambda's initial lexical environment with closure-captured free-variable slots (`kind 2`). */
export function xaAddFvarEnv(fspecs: unknown, idx: unknown, env: unknown): unknown {
  if ((fspecs === null)) {
    return env;
  } else {
    const sp = head(fspecs);
    const nm = head(sp);
    const box = tail(sp);
    const loc = [2n, idx, box];
    return xaAddFvarEnv(tail(fspecs), (idx + 1n), cons(cons(nm, loc), env));
  }
}

/** Emit a 3-bit low-tag runtime type check on `reg`, jumping to `rt_err_type` on mismatch. */
export function xaEmitTgTag(reg: unknown, scr: unknown, tag: unknown, acc: unknown): unknown {
  return xaAsm(acc, leaRm(scr, reg, (0n - tag)), testRi(scr, 7n), jcc("ne", "rt_err_type"));
}

/** Emit a tag-5 heap object + header subtag type check on `reg`, jumping to `rt_err_type` on mismatch. */
export function xaEmitTgBoxSub(reg: unknown, scr: unknown, sub: unknown, acc: unknown): unknown {
  return xaAsm(
    acc,
    xaEmitTgTag(reg, scr, 5n),
    movRm(scr, reg, -5n),
    andRi(scr, 248n),
    cmpRi(scr, sub),
    jcc("ne", "rt_err_type")
  );
}

/** Map a `struct:<name>` type string to its runtime tag symbol name (`__struct_<name>`). */
export function xaStructTagSymName(pt: unknown): unknown {
  const low = stringDowncase(pt);
  if (((al_len(low) >= 7n) && al_equal(al_sub(low, 0n, 7n), "struct:"))) {
    return ("__struct_" + al_sub(low, 7n, al_len(low)));
  } else {
    return ("__struct_" + low);
  }
}

/** Emit a struct-tag symbol pointer comparison at `off` against the interned `__struct_*` global slot. */
export function xaEmitTgStructTag(reg: unknown, scr: unknown, scr2: unknown, off: unknown, pt: unknown, mod: unknown, acc: unknown): unknown {
  const symnm = xaStructTagSymName(pt);
  const hit = xaSbGet(symnm, xaCmodXcmsyms(mod));
  if ((hit === null)) {
    return acc;
  } else {
    const slbl = xaObjSym("xsym_", tail(hit), mod);
    return xaAsm(acc, movRm(scr, reg, off), movRrip(scr2, slbl), cmpRr(scr, scr2), jcc("ne", "rt_err_type"));
  }
}

/**
 * Emit a runtime type guard for persistent vectors (`vec` subtag 104, length 5, slot 0 == `'__pvec`) that also
 * enforces the `xa-pvec-ok-p` invariants (N-10): a forged pvec never passes a `(pvec T)` parameter/return guard.
 */
export function xaEmitTgPvec(reg: unknown, scr: unknown, scr2: unknown, lok: unknown, mod: unknown, acc: unknown): unknown {
  const hit = ((mod === null) ? null : xaSbGet("__pvec", xaCmodXcmsyms(mod)));
  const b1 = xaAsm(
    acc,
    xaEmitTgBoxSub(reg, scr, 104n),
    movRm(scr, reg, 3n),
    cmpRi(scr, 5n),
    jcc("ne", "rt_err_type")
  );
  const b2 = (
    (!(hit === null))
      ? (() => {
        const slbl = xaObjSym("xsym_", tail(hit), mod);
        return xaAsm(b1, movRm(scr, reg, 11n), movRrip(scr2, slbl), cmpRr(scr, scr2), jcc("ne", "rt_err_type"));
      })()
      : xaAsm(
        b1,
        movRm(scr, reg, 11n),
        leaRm(scr2, scr, -3n),
        testRi(scr2, 7n),
        jcc("ne", "rt_err_type"),
        movRm(scr, scr, 5n),
        movRm(scr2, scr, 6n),
        cmpRi(scr2, 6n),
        jcc("ne", "rt_err_type"),
        movRm(scr2, scr, 14n),
        shlRi(scr2, 16n),
        shrRi(scr2, 16n),
        movRi(scr, 109287429922655n),
        cmpRr(scr2, scr),
        jcc("ne", "rt_err_type")
      )
  );
  return xaEmitTgPvecFields(reg, scr, scr2, lok, b2);
}

/** Emit a heap vector check (tag 5, vec subtag 104/120/152, like the `vec` guard) on `reg` using scratch `scr`. */
export function xaEmitTgAnyvec(reg: unknown, scr: unknown, lok: unknown, acc: unknown): unknown {
  return xaAsm(
    acc,
    xaEmitTgTag(reg, scr, 5n),
    movRm(scr, reg, -5n),
    andRi(scr, 248n),
    cmpRi(scr, 104n),
    jcc("e", lok),
    cmpRi(scr, 120n),
    jcc("e", lok),
    cmpRi(scr, 152n),
    jcc("ne", "rt_err_type"),
    label(lok)
  );
}

/**
 * Emit the pvec field checks: `cnt` a non-negative fixnum, `shift` one of 5,10,...,60 (tagged 40..480), `tail` a
 * 32-slot vector and `root` nil or a 32-slot vector; any violation jumps to `rt_err_type`. Local labels derive from
 * the guard's unique label `lok` (a string or a numeric label id).
 */
export function xaEmitTgPvecFields(reg: unknown, scr: unknown, scr2: unknown, lok: unknown, acc: unknown): unknown {
  const base = (".Lpv" + String(lok));
  const ls = (base + "s");
  const lt = (base + "t");
  const lr = (base + "r");
  const lr1 = (base + "q");
  const b1 = xaAsm(
    acc,
    movRm(scr, reg, 19n),
    testRi(scr, 7n),
    jcc("ne", "rt_err_type"),
    testRr(scr, scr),
    jcc("s", "rt_err_type"),
    movRm(scr, reg, 27n)
  );
  const b2 = xaEmitTgPvecShiftLoop(scr, 40n, ls, b1);
  return xaAsm(
    b2,
    jmp("rt_err_type"),
    label(ls),
    movRm(scr, reg, 43n),
    xaEmitTgAnyvec(scr, scr2, lt),
    movRm(scr2, scr, 3n),
    cmpRi(scr2, 32n),
    jcc("ne", "rt_err_type"),
    movRm(scr, reg, 35n),
    cmpRi(scr, 7n),
    jcc("e", lr),
    xaEmitTgAnyvec(scr, scr2, lr1),
    movRm(scr2, scr, 3n),
    cmpRi(scr2, 32n),
    jcc("ne", "rt_err_type"),
    label(lr)
  );
}

/** Emit `cmp scr, v; je ls` for every tagged shift value v = 40, 80, ..., 480 (shift 5..60 in steps of 5). */
export function xaEmitTgPvecShiftLoop(scr: unknown, v: unknown, ls: unknown, acc: unknown): unknown {
  if ((v > 480n)) {
    return acc;
  } else {
    return xaEmitTgPvecShiftLoop(scr, (v + 40n), ls, xaAsm(acc, cmpRi(scr, v), jcc("e", ls)));
  }
}

/** Emit runtime type guards for raw `f64`/`i64` structs, boxed structs (length + tag symbol), and ADTs (variant tag range). */
export function xaEmitTgStruct(reg: unknown, scr: unknown, scr2: unknown, pt: unknown, mod: unknown, acc: unknown): unknown {
  const nf = xaTypStructNf(pt, mod);
  if (numberp(nf)) {
    if (al_truthy(xaRawF64StructP(pt, mod))) {
      return xaAsm(
        acc,
        xaEmitTgBoxSub(reg, scr, 120n),
        movRm(scr, reg, -5n),
        shrRi(scr, 8n),
        cmpRi(scr, (16n + (nf * 8n))),
        jcc("ne", "rt_err_type"),
        xaEmitTgStructTag(reg, scr, scr2, 3n, pt, mod)
      );
    } else if (al_truthy(xaRawI64StructP(pt, mod))) {
      return xaAsm(
        acc,
        xaEmitTgBoxSub(reg, scr, 152n),
        movRm(scr, reg, -5n),
        shrRi(scr, 8n),
        cmpRi(scr, (16n + (nf * 8n))),
        jcc("ne", "rt_err_type"),
        xaEmitTgStructTag(reg, scr, scr2, 3n, pt, mod)
      );
    } else {
      return xaAsm(
        acc,
        xaEmitTgBoxSub(reg, scr, 104n),
        movRm(scr, reg, 3n),
        cmpRi(scr, (nf + 1n)),
        jcc("ne", "rt_err_type"),
        xaEmitTgStructTag(reg, scr, scr2, 11n, pt, mod)
      );
    }
  } else if (al_truthy(xaAdtTypeP(pt, mod))) {
    const b1 = xaEmitTgBoxSub(reg, scr, 104n, acc);
    const b2 = xaAsm(b1, movRm(scr, reg, 3n));
    const b3 = xaAsm(b2, cmpRi(scr, 1n));
    const b4 = xaAsm(b3, jcc("b", "rt_err_type"));
    const drec = xaTypDataRec(pt, mod);
    const base = head(drec);
    const nvars = xaListLen(nth(1n, drec));
    return xaAsm(
      b4,
      movRm(scr, reg, 11n),
      testRi(scr, 7n),
      jcc("ne", "rt_err_type"),
      cmpRi(scr, (base * 8n)),
      jcc("l", "rt_err_type"),
      cmpRi(scr, ((base + nvars) * 8n)),
      jcc("ge", "rt_err_type")
    );
  } else {
    return acc;
  }
}

/**
 * Parameter guard of a raw all-i64 struct constructor / -with- updater: the value must be a fixnum or a bignum that fits
 * in 64 bits. A non-integer raises the same "Type error: expected i64, got <type>" as every other typed i64 field
 * (rt_err_i64_r<reg>); a bignum outside the 64-bit range raises one "i64 overflow" message from every entry point.
 */
export function xaEmitRawI64Guard(reg: unknown, scr: unknown, scr2: unknown, lok: unknown, acc: unknown): unknown {
  const errn = ("rt_err_i64_r" + String(reg));
  const lneg = (lok + "n");
  return xaAsm(
    acc,
    testRi(reg, 7n),
    jcc("e", lok),
    leaRm(scr, reg, -6n),
    testRi(scr, 7n),
    jcc("ne", errn),
    movRm(scr, reg, 10n),
    cmpRi(scr, 2n),
    jcc("a", "rt_err_i64raw_ovf"),
    jcc("b", lok),
    movRm(scr, reg, 18n),
    movRm(scr2, reg, 2n),
    cmpRi(scr2, 0n),
    jcc("l", lneg),
    testRr(scr, scr),
    jcc("s", "rt_err_i64raw_ovf"),
    jmp(lok),
    label(lneg),
    movRi(scr2, -9223372036854775808n),
    cmpRr(scr, scr2),
    jcc("a", "rt_err_i64raw_ovf"),
    label(lok)
  );
}

/** Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters. */
export function xaTgParseUintLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaTgParseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    } else {
      return null;
    }
  }
}

/** Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal. */
export function xaTgParseUint(s: unknown): unknown {
  if ((stringp(s) && (al_len(s) > 0n))) {
    return xaTgParseUintLoop(s, 0n, al_len(s), 0n);
  } else {
    return null;
  }
}

/** Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string. */
export function xaTgStripOptPfx(s: unknown): unknown {
  if ((stringp(s) && (al_len(s) >= 5n) && al_equal(al_sub(s, 0n, 4n), "opt:"))) {
    return xaTgStripOptPfx(al_sub(s, 4n, al_len(s)));
  } else {
    return s;
  }
}

/** Non-optional runtime type guard emitter for fixnums, raw i64s, primitives, futures, tuples, vectors, structs, and ADTs. */
export function xaEmitTypeGuardNonopt(pt: unknown, reg: unknown, scr: unknown, scr2: unknown, lok: unknown, allowbig: unknown, mod: unknown, acc: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return acc;
  } else if (al_equal(pt, 1n)) {
    if (al_truthy(allowbig)) {
      return xaEmitRawI64Guard(reg, scr, scr2, lok, acc);
    } else {
      const b1 = xaAsm(acc, testRi(reg, 7n));
      return xaAsm(b1, jcc("ne", ("rt_err_i64_r" + String(reg))));
    }
  } else if (al_equal(pt, "f64")) {
    return xaEmitTgBoxSub(reg, scr, 216n, acc);
  } else if (al_equal(pt, "str")) {
    return xaEmitTgTag(reg, scr, 2n, acc);
  } else if (al_equal(pt, "sym")) {
    return xaEmitTgTag(reg, scr, 3n, acc);
  } else if (al_equal(pt, "pair")) {
    return xaEmitTgTag(reg, scr, 1n, acc);
  } else if (al_equal(pt, "fn")) {
    return xaEmitTgTag(reg, scr, 4n, acc);
  } else if (al_equal(pt, "list")) {
    return xaAsm(acc, cmpRi(reg, 7n), jcc("e", lok), xaEmitTgTag(reg, scr, 1n), label(lok));
  } else if (al_equal(pt, "f64-vec")) {
    return xaEmitTgBoxSub(reg, scr, 56n, acc);
  } else if (al_equal(pt, "i64-vec")) {
    return xaEmitTgBoxSub(reg, scr, 136n, acc);
  } else if (al_equal(pt, "f32-vec")) {
    return xaEmitTgBoxSub(reg, scr, 88n, acc);
  } else if (al_equal(pt, "i32-vec")) {
    return xaEmitTgBoxSub(reg, scr, 184n, acc);
  } else if (al_equal(pt, "u8-vec")) {
    return xaEmitTgBoxSub(reg, scr, 248n, acc);
  } else if (al_equal(pt, "map")) {
    return xaEmitTgBoxSub(reg, scr, 168n, acc);
  } else if (al_equal(pt, "slice")) {
    return xaEmitTgBoxSub(reg, scr, 200n, acc);
  } else if (al_equal(pt, "pid")) {
    return xaEmitTgBoxSub(reg, scr, 72n, acc);
  } else if (al_equal(pt, "future")) {
    return xaEmitTgBoxSub(reg, scr, 176n, acc);
  } else if (al_equal(pt, "vec")) {
    return xaAsm(
      acc,
      xaEmitTgTag(reg, scr, 5n),
      movRm(scr, reg, -5n),
      andRi(scr, 248n),
      cmpRi(scr, 104n),
      jcc("e", lok),
      cmpRi(scr, 120n),
      jcc("e", lok),
      cmpRi(scr, 152n),
      jcc("ne", "rt_err_type"),
      label(lok)
    );
  } else if (al_equal(pt, "pvec")) {
    return xaEmitTgPvec(reg, scr, scr2, lok, mod, acc);
  } else if ((stringp(pt) && (al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "tup:"))) {
    const n = xaTgParseUint(al_sub(pt, 4n, al_len(pt)));
    if ((n === null)) {
      return acc;
    } else {
      return xaAsm(
        acc,
        xaEmitTgBoxSub(reg, scr, 104n),
        movRm(scr, reg, 3n),
        cmpRi(scr, n),
        jcc("ne", "rt_err_type")
      );
    }
  } else if (stringp(pt)) {
    return xaEmitTgStruct(reg, scr, scr2, pt, mod, acc);
  } else {
    return acc;
  }
}

/** Core emitter for declared parameter/return runtime type guards across fixnums, raw i64s, primitives, futures, tuples, optionals, vectors, structs, and ADTs. */
export function xaEmitTypeGuardCore(pt: unknown, reg: unknown, scr: unknown, scr2: unknown, lok: unknown, allowbig: unknown, mod: unknown, acc: unknown): unknown {
  if ((stringp(pt) && (al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "opt:"))) {
    const inner = xaTgStripOptPfx(pt);
    if ((al_equal(inner, "") || al_equal(inner, "any") || al_equal(inner, "bool"))) {
      return acc;
    } else {
      const innerPt = (al_equal(inner, "i64") ? 1n : inner);
      const innerLok = (stringp(lok) ? (lok + "o") : al_wrap((lok + 536870912n)));
      const b1 = xaAsm(acc, cmpRi(reg, 7n), jcc("e", lok));
      const b2 = xaEmitTypeGuardNonopt(innerPt, reg, scr, scr2, innerLok, null, mod, b1);
      return xaAsm(b2, label(lok));
    }
  } else {
    return xaEmitTypeGuardNonopt(pt, reg, scr, scr2, lok, allowbig, mod, acc);
  }
}

/** Emit a labeled runtime type guard for a single function parameter at entry, choosing non-clobbering scratch registers. */
export function xaEmitParamTypeGuard(pt: unknown, reg: unknown, idx: unknown, flbl: unknown, allowbig: unknown, mod: unknown, acc: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return acc;
  } else {
    const scr = (al_equal(reg, 0n) ? 11n : 0n);
    const scr2 = (al_equal(reg, 0n) ? 7n : 11n);
    const lok = xaCat3(flbl, "_tg", String(idx));
    return xaEmitTypeGuardCore(pt, reg, scr, scr2, lok, allowbig, mod, acc);
  }
}

/** Detect whether a call-free `-O2` self-TCO function allocates parameters into caller-saved `r8`/`r9`/`r11` (and not leaf `r10`). */
export function xaParlocsHasExtNonleafP(parlocs: unknown, hasext: unknown, has10: unknown): unknown {
  if ((parlocs === null)) {
    return (al_truthy(hasext) ? al_bool((has10 === null)) : null);
  } else {
    const loc = head(parlocs);
    if (al_equal(head(loc), 0n)) {
      const r = nth(1n, loc);
      const nh10 = (al_truthy(has10) ? has10 : al_equal(r, 10n));
      const nhext = (al_truthy(hasext) ? hasext : (al_equal(r, 8n) || (al_equal(r, 9n) || al_equal(r, 11n))));
      return xaParlocsHasExtNonleafP(tail(parlocs), nhext, nh10);
    } else {
      return xaParlocsHasExtNonleafP(tail(parlocs), hasext, has10);
    }
  }
}

/** Run all parameter entry type guards on System V argument registers before moving arguments into their home locations. */
export function xaEmitParamGuardsPass(ptypes: unknown, idx: unknown, flbl: unknown, allowbig: unknown, mod: unknown, acc: unknown, arity: unknown): unknown {
  if ((idx >= arity)) {
    return acc;
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    const reg = xaArgReg(idx);
    const b1 = xaEmitParamTypeGuard(pt, reg, idx, flbl, allowbig, mod, acc);
    return xaEmitParamGuardsPass(rpt, (idx + 1n), flbl, allowbig, mod, b1, arity);
  }
}

/** Map parameter index to its staged source register (`r10` for arg 4, `rax` for arg 5) when `r8`/`r9` are used as parameter homes. */
export function xaCfSrcReg(idx: unknown): unknown {
  if (al_equal(idx, 4n)) {
    return 10n;
  } else if (al_equal(idx, 5n)) {
    return 0n;
  } else {
    return xaArgReg(idx);
  }
}

/** Move staged arguments into their call-free extended parameter homes after preserving `r8`/`r9`. */
export function xaEmitParamStoresCf(parlocs: unknown, idx: unknown, acc: unknown): unknown {
  if ((parlocs === null)) {
    return acc;
  } else {
    const b1 = xaEmitStoreLocAcc(head(parlocs), xaCfSrcReg(idx), acc);
    return xaEmitParamStoresCf(tail(parlocs), (idx + 1n), b1);
  }
}

/** Emit function-entry parameter type guards and stores from System V regs (0..5) and thread-local extra-arg slots (`gs:[512+]`). */
export function xaEmitParamEntryTyped(parlocs: unknown, ptypes: unknown, idx: unknown, flbl: unknown, allowbig: unknown, mod: unknown, acc: unknown): unknown {
  if ((al_equal(idx, 0n) &&
    (xaListLen(parlocs) <= 6n) &&
    al_truthy(xaParlocsHasExtNonleafP(parlocs, null, null)))) {
    const arity = xaListLen(parlocs);
    const b1 = xaEmitParamGuardsPass(ptypes, 0n, flbl, allowbig, mod, acc, arity);
    const b2 = ((arity >= 5n) ? xaAsm(b1, movRr(10n, 8n)) : b1);
    const b3 = ((arity >= 6n) ? xaAsm(b2, movRr(0n, 9n)) : b2);
    return xaEmitParamStoresCf(parlocs, 0n, b3);
  } else if ((parlocs === null)) {
    return acc;
  } else {
    const loc = head(parlocs);
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if ((idx < 6n)) {
      const reg = xaArgReg(idx);
      const __th_1 = acc;
      const __th_2 = xaEmitParamTypeGuard(pt, reg, idx, flbl, allowbig, mod, __th_1);
      const __th_3 = xaEmitStoreLocAcc(loc, reg, __th_2);
      return xaEmitParamEntryTyped(tail(parlocs), rpt, (idx + 1n), flbl, allowbig, mod, __th_3);
    } else {
      const xidx = (idx - 6n);
      if ((xidx >= 1024n)) {
        throw new Error("Too many function parameters (max 1030)");
      } else {
        const x8 = (xidx * 8n);
        const xoff = (512n + x8);
        return xaAsm(
          acc,
          movRgs(11n, 0n),
          movRm(0n, 11n, xoff),
          xaEmitParamTypeGuard(pt, 0n, idx, flbl, allowbig, mod),
          xaEmitStoreLocAcc(loc, 0n),
          xaEmitParamEntryTyped(tail(parlocs), rpt, (idx + 1n), flbl, allowbig, mod)
        );
      }
    }
  }
}

/** Emit unchecked function-entry parameter stores (used by `$u` unchecked entries after guards already ran). */
export function xaEmitParamEntry(parlocs: unknown, idx: unknown, acc: unknown): unknown {
  return xaEmitParamEntryTyped(parlocs, null, idx, "", null, null, acc);
}

/** Append a single parameter-entry move into a GPR, unboxed XMM (`movsd [reg+3]`), `rsp`-relative slot, or `rbp` frame slot. */
export function xaEmitStoreLocAcc(loc: unknown, reg: unknown, acc: unknown): unknown {
  const kind = head(loc);
  const idx = nth(1n, loc);
  if (al_equal(kind, 0n)) {
    return xaAsm(acc, movRr(idx, reg));
  } else if (al_equal(kind, 3n)) {
    return cons([95n, idx, reg, 3n], acc);
  } else if (al_equal(kind, 4n)) {
    return xaAsm(acc, movMr(4n, (idx * 8n), reg));
  } else {
    return xaAsm(acc, movMr(5n, xaSlotOff(idx), reg));
  }
}

/** Clear the thread-local extra-argument count (`gs:[200]`) after copying arguments beyond index 5. */
export function xaEmitResetExtra(arity: unknown, acc: unknown): unknown {
  if ((arity <= 6n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, movRi(0n, 0n));
    return xaAsm(buf, movGsr(200n, 0n));
  }
}

/** Look up a function's original uninstrumented body in the module table (used when `--trace` wraps the compiled body). */
export function xaOrigFnBody(fname: unknown, body: unknown, mod: unknown): unknown {
  if (al_equal(al_len(fname), 0n)) {
    return body;
  } else {
    const fhit = xaSbGet(fname, xaCmodXcmfuns(mod));
    if ((fhit === null)) {
      return body;
    } else {
      return nth(3n, tail(fhit));
    }
  }
}

/** Check whether a single-expression body is an internal `__xa_raw_i64_ref` getter (which may return a bignum outside fixnum range). */
export function xaBodyIsRawI64RefP(body: unknown): unknown {
  if ((pairp(body) && (tail(body) === null))) {
    const e = head(body);
    return (pairp(e) && (symbolp(head(e)) && al_equal(String(head(e)), "__xa_raw_i64_ref")));
  } else {
    return null;
  }
}

/** Check whether a named function is a raw `i64` struct field getter whose return value can promote to a bignum. */
export function xaFnReturnsRawI64P(fname: unknown, mod: unknown): unknown {
  const fhit = xaSbGet(fname, xaCmodXcmfuns(mod));
  if ((fhit === null)) {
    return null;
  } else {
    return xaBodyIsRawI64RefP(nth(3n, tail(fhit)));
  }
}

/** Identify generated raw `i64` struct constructors and `-with-` updaters whose `i64` parameters accept 64-bit bignums. */
export function xaBodyIsRawI64CtorP(fname: unknown, body: unknown, mod: unknown): unknown {
  if ((xaRawI64StructP(xaTypFnRet(fname, mod), mod) === null)) {
    return null;
  } else if ((pairp(body) && (tail(body) === null))) {
    const e = head(body);
    if ((pairp(e) && symbolp(head(e)))) {
      const hn = String(head(e));
      if (al_equal(hn, "__xa_raw_i64_struct")) {
        return true;
      } else if (al_equal(hn, "vec-set")) {
        return (
          al_equal(xaListLen(tail(e)), 3n) &&
          (symbolp(nth(1n, e)) && (numberp(nth(2n, e)) && symbolp(nth(3n, e))))
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Seed the initial static type/fixnum table for function parameters from inferred fixnum flags and declared parameter types. */
export function xaSeedParamFixLoop(pnames: unknown, flags: unknown, typs: unknown, mset: unknown, allowbig: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return acc;
  } else {
    const pn = head(pnames);
    const fpFlag = ((flags === null) ? 0n : head(flags));
    const declType = ((typs === null) ? null : head(typs));
    const remFlags = ((flags === null) ? null : tail(flags));
    const remTyps = ((typs === null) ? null : tail(typs));
    const ismut = al_bool((!(xaAvlGet(pn, mset) === null)));
    const val = (al_truthy(ismut) ? 0n : (((!(declType === null)) && (!(al_equal(declType, 0n)))) ? ((al_truthy(allowbig) && al_equal(declType, 1n)) ? 0n : declType) : ((al_equal(fpFlag, 1n) && (allowbig === null)) ? 1n : 0n)));
    const ent = cons(pn, val);
    return xaSeedParamFixLoop(tail(pnames), remFlags, remTyps, mset, allowbig, cons(ent, acc));
  }
}

/** Seed initial FBIP unique-ownership entries (`__u:<param>`) at arena depth 0 for immutable `!`-annotated parameters. */
export function xaSeedUniqParamFixLoop(pnames: unknown, puniqs: unknown, mset: unknown, acc: unknown): unknown {
  if (((pnames === null) || (puniqs === null))) {
    return acc;
  } else {
    const pn = head(pnames);
    const ub = head(puniqs);
    const nacc = (
      ((!(ub === null)) && (xaAvlGet(pn, mset) === null))
        ? cons(cons(("__u:" + pn), cons(ub, 0n)), acc)
        : acc
    );
    return xaSeedUniqParamFixLoop(tail(pnames), tail(puniqs), mset, nacc);
  }
}

/** Look up a function's uniqueness signature in `utbl` and add its unique-parameter entries to the initial fix map. */
export function xaSeedUniqParamFix(fname: unknown, pnames: unknown, mset: unknown, mod: unknown, acc: unknown): unknown {
  const uhit = xaUqUtblGet(fname, xaCmodUtbl(mod));
  if (((uhit === null) || (tail(uhit) === null))) {
    return acc;
  } else {
    return xaSeedUniqParamFixLoop(pnames, head(tail(uhit)), mset, acc);
  }
}

/** Build the complete initial flow-sensitive type and uniqueness fact table for compiling a function body. */
export function xaSeedParamFix(fname: unknown, pnames: unknown, mset: unknown, allowbig: unknown, mod: unknown): unknown {
  if (al_equal(al_len(fname), 0n)) {
    return null;
  } else {
    const hit = xaSbGet(fname, xaCmodXcmfixparams(mod));
    const flags = ((hit === null) ? null : tail(hit));
    const typs = xaTypFnParams(fname, mod);
    const base = (
      ((flags === null) && (typs === null))
        ? null
        : xaSeedParamFixLoop(pnames, flags, typs, mset, allowbig, null)
    );
    return xaSeedUniqParamFix(fname, pnames, mset, mod, base);
  }
}

/** Construct a placeholder lexical environment for a parameter list to support static return-type and call-free pre-checks. */
export function xaMkDummyEnv(pnames: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return acc;
  } else {
    return xaMkDummyEnv(tail(pnames), cons(cons(head(pnames), [0n, 0n, 0n]), acc));
  }
}

/** Determine whether a function needs a runtime return-type guard or whether static inference already proves its declared return type. */
export function xaFnRetGuardType(fname: unknown, params: unknown, body: unknown, origbody: unknown, mset: unknown, allowbig: unknown, mod: unknown): unknown {
  if ((al_equal(al_len(fname), 0n) || (body === null))) {
    return null;
  } else {
    const rt = xaTypFnRet(fname, mod);
    if (((rt === null) || al_equal(rt, 0n) || al_equal(rt, "bool"))) {
      return null;
    } else if ((al_equal(rt, 1n) && al_truthy(xaBodyIsRawI64RefP(origbody)))) {
      return null;
    } else {
      const pnames = xaParamNamesList(params, null);
      const pfix = xaSeedParamFix(fname, pnames, mset, allowbig, mod);
      const env = xaMkDummyEnv(pnames, null);
      const tctx = makeXaFnctx(fname, "", env, null, 0n, 0n, null, null, pnames, mset, null, null, 0n, pfix);
      const bty = xaExprType(xaTypeLastExpr(body), tctx, mod);
      if (al_equal(bty, rt)) {
        return null;
      } else {
        return rt;
      }
    }
  }
}

/** Predicate checking whether calling/inlining a function requires enforcing a runtime return-type guard. */
export function xaFnNeedsRetGuardP(fname: unknown, mod: unknown): unknown {
  const rt = xaTypFnRet(fname, mod);
  if (((rt === null) || al_equal(rt, 0n) || al_equal(rt, "bool"))) {
    return null;
  } else {
    const fhit = xaSbGet(fname, xaCmodXcmfuns(mod));
    if ((fhit === null)) {
      return null;
    } else {
      const frec = tail(fhit);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const mset = nth(2n, xaAnalyzeFnBodyWith(params, body));
      const allowbig = xaBodyIsRawI64CtorP(fname, body, mod);
      return al_bool((!(xaFnRetGuardType(fname, params, body, body, mset, allowbig, mod) === null)));
    }
  }
}

/** Emit function-entry profiling instrumentation incrementing the call counter and recording entry RDTSC at `[rsp]`. */
export function xaEmitProfEntry(fname: unknown, mod: unknown, acc: unknown): unknown {
  if ((xaCmodXcmprof(mod) === null)) {
    return acc;
  } else if (al_equal(al_len(fname), 0n)) {
    return acc;
  } else {
    const hit = xaSbGet(fname, xaCmodXcmfuns(mod));
    if ((hit === null)) {
      return acc;
    } else {
      const fid = head(tail(hit));
      const clbl = xaCat3("xpc_", String(fid), "_c");
      return xaAsm(
        acc,
        movRrip(10n, clbl),
        addRi(10n, 1n),
        movRipr(clbl, 10n),
        rdtsc(),
        shlRi(2n, 32n),
        orRr(0n, 2n),
        movMr(4n, 0n, 0n)
      );
    }
  }
}

/** Emit function-entry sandbox fuel decrement and stack-limit check into an accumulator. */
export function xaEmitSandboxFuel(mod: unknown, acc: unknown): unknown {
  if ((xaCmodSandboxP(mod) === null)) {
    return acc;
  } else {
    return xaAsm(
      acc,
      movRgs(0n, 328n),
      subRi(0n, 1n),
      movGsr(328n, 0n),
      jcc("l", "rt_sandbox_fuel_err"),
      movRgs(0n, 504n),
      cmpRr(4n, 0n),
      jcc("be", "rt_sb_stack_err")
    );
  }
}

/** Emit a non-sandbox stack-overflow check comparing `rsp` against `gs:[504]` at function entry. */
export function xaEmitPrologueStackGuard(mod: unknown, acc: unknown): unknown {
  if (al_truthy(xaCmodSandboxP(mod))) {
    return acc;
  } else {
    return xaAsm(acc, movRgs(11n, 504n), cmpRr(4n, 11n), jcc("be", "rt_sb_stack_err"));
  }
}

/**
 * Sandbox stack budget: reject huge frames (> 4096 slots) at compile time and before the frame
 * is built check that rsp minus the frame size stays above gs:[65472] (the 16 MiB sandbox stack
 * limit published by rt_b_xa_jit_sandbox); r11 is dead at function entry.
 */
export function xaEmitSandboxStackchk(mod: unknown, nslots: unknown, acc: unknown): unknown {
  if ((xaCmodSandboxP(mod) === null)) {
    return acc;
  } else if ((nslots > 4096n)) {
    throw new Error("Sandbox frame size limit exceeded");
  } else {
    return xaAsm(
      acc,
      movRgs(11n, 65472n),
      addRi(11n, (8n * (nslots + 4n))),
      cmpRr(4n, 11n),
      jcc("be", "rt_sb_stack_err")
    );
  }
}

/** Dispatch a non-leaf function or lambda to `xa-compile-fn-setup` (reserving frame slot 0 for a lambda's closure pointer). */
export function xaCompileFnNonleaf(flbl: unknown, fname: unknown, params: unknown, body: unknown, fspecs: unknown, islam: unknown, boxed: unknown, cset: unknown, mset: unknown, mod: unknown): unknown {
  if (al_truthy(islam)) {
    return xaCompileFnSetup(flbl, fname, params, body, fspecs, true, boxed, cset, mset, 1n, mod);
  } else {
    return xaCompileFnSetup(flbl, fname, params, body, fspecs, null, boxed, cset, mset, 0n, mod);
  }
}

/** Extract the list of captured free-variable names from a lambda's `(name . boxed)` free-variable spec list. */
export function xaFspecsNames(fspecs: unknown, acc: unknown): unknown {
  if ((fspecs === null)) {
    return reverse(acc);
  } else {
    return xaFspecsNames(tail(fspecs), cons(head(head(fspecs)), acc));
  }
}

/** Partition a `$f64` ABI function's parameters into GPR parameters and unboxed XMM `f64` parameters with their ABI indices. */
export function xaF64abiSplitParams(params: unknown, ptypes: unknown, idx: unknown, gidx: unknown, fidx: unknown, gprs: unknown, f64s: unknown): unknown {
  if ((params === null)) {
    return cons(reverse(gprs), reverse(f64s));
  } else {
    const pn = String(head(params));
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_equal(pt, "f64")) {
      return xaF64abiSplitParams(tail(params), rpt, (idx + 1n), gidx, (fidx + 1n), gprs, cons([pn, idx, fidx], f64s));
    } else {
      return xaF64abiSplitParams(tail(params), rpt, (idx + 1n), (gidx + 1n), fidx, cons([pn, pt, idx, gidx], gprs), f64s);
    }
  }
}

/** Allocate `rsp`-relative slots for unboxed `f64` parameters and emit entry stores from `xmm0..k-1`. */
export function xaF64abiBindF64s(f64s: unknown, slot: unknown, env: unknown, fix: unknown, acc: unknown): unknown {
  if ((f64s === null)) {
    return [env, fix, slot, acc];
  } else {
    const it = head(f64s);
    const pn = nth(0n, it);
    const fidx = nth(2n, it);
    const loc = [4n, slot, 0n];
    const nacc = xaAsm(acc, movsdMx(4n, (slot * 8n), fidx));
    return xaF64abiBindF64s(tail(f64s), (slot + 1n), cons(cons(pn, loc), env), cons(cons(pn, "f64"), fix), nacc);
  }
}

/** Allocate `rsp`-relative slots for GPR parameters of a `$f64` ABI function and emit entry stores from System V regs. */
export function xaF64abiBindGprs(gprs: unknown, slot: unknown, env: unknown, fix: unknown, acc: unknown): unknown {
  if ((gprs === null)) {
    return [env, fix, slot, acc];
  } else {
    const it = head(gprs);
    const pn = nth(0n, it);
    const pt = nth(1n, it);
    const gidx = nth(3n, it);
    const loc = [4n, slot, 0n];
    const ft = (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool")) ? 0n : pt);
    const nacc = xaAsm(acc, movMr(4n, (slot * 8n), xaArgReg(gidx)));
    return xaF64abiBindGprs(tail(gprs), (slot + 1n), cons(cons(pn, loc), env), cons(cons(pn, ft), fix), nacc);
  }
}

/** Build the parameter-location vector in source parameter order from a `$f64` ABI lexical environment. */
export function xaF64abiOrderParlocs(params: unknown, env: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const loc = xaLexLookup(String(head(params)), env);
    return xaF64abiOrderParlocs(tail(params), env, cons(loc, acc));
  }
}

/** Emit the boxed-wrapper stub instructions unboxing tagged `f64` arguments into `xmm0..k-1` before calling `$f64`. */
export function xaF64abiEmitUnboxF64s(f64s: unknown, acc: unknown): unknown {
  if ((f64s === null)) {
    return acc;
  } else {
    const it = head(f64s);
    const oidx = nth(1n, it);
    const fidx = nth(2n, it);
    return xaF64abiEmitUnboxF64s(tail(f64s), xaAsm(acc, movsdXm(fidx, xaArgReg(oidx), 3n)));
  }
}

/** Compact remaining GPR arguments into contiguous System V registers for the boxed-to-`$f64` wrapper stub. */
export function xaF64abiEmitPackGprs(gprs: unknown, acc: unknown): unknown {
  if ((gprs === null)) {
    return acc;
  } else {
    const it = head(gprs);
    const oidx = nth(2n, it);
    const gidx = nth(3n, it);
    const nacc = (al_equal(oidx, gidx) ? acc : xaAsm(acc, movRr(xaArgReg(gidx), xaArgReg(oidx))));
    return xaF64abiEmitPackGprs(tail(gprs), nacc);
  }
}

/** Scan compiled `$f64` ABI IR for `call` instructions (opcode 9) to decide whether 16-byte stack alignment padding is needed. */
export function xaF64abiIrHasCallsP(insts: unknown): unknown {
  if ((insts === null)) {
    return null;
  } else if (al_equal(head(head(insts)), 9n)) {
    return true;
  } else {
    return xaF64abiIrHasCallsP(tail(insts));
  }
}

/** Emit deferred tail-call trampolines that deallocate the frameless `$f64` stack frame before jumping to callee `$f64` entries. */
export function xaF64abiEmitThunks(thunks: unknown, framesz: unknown, acc: unknown): unknown {
  if ((thunks === null)) {
    return acc;
  } else {
    const it = head(thunks);
    const b1 = xaAsm(acc, label(head(it)));
    return xaAsm(
      ((framesz > 0n) ? xaAsm(b1, addRi(4n, framesz)) : b1),
      jmp(tail(it)),
      xaF64abiEmitThunks(tail(thunks), framesz)
    );
  }
}

/** Compile an `-O2` dual-entry `$f64` function: guarded boxed wrapper (`flbl`/`flbl$u`) plus unboxed XMM body (`flbl$f64`). */
export function xaCompileF64abiFn(flbl: unknown, fname: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  const ptypes = xaTypFnParams(fname, mod);
  const arity = xaListLen(params);
  const pnames = xaParamNamesList(params, null);
  const sp = xaF64abiSplitParams(params, ptypes, 0n, 0n, 0n, null, null);
  const gprs = head(sp);
  const f64s = tail(sp);
  const bf = xaF64abiBindF64s(f64s, 0n, null, null, null);
  const bg = xaF64abiBindGprs(gprs, nth(2n, bf), nth(0n, bf), nth(1n, bf), nth(3n, bf));
  const env1 = nth(0n, bg);
  const pfix = xaSeedUniqParamFix(fname, pnames, null, mod, nth(1n, bg));
  const nslot0 = nth(2n, bg);
  const psavecode = reverse(nth(3n, bg));
  const parlocs = xaF64abiOrderParlocs(params, env1, null);
  const bodylbl = (flbl + "$f64_body");
  const retlbl = (flbl + "$f64_ret");
  const ctx0 = makeXaFnctx(
    fname,
    bodylbl,
    env1,
    parlocs,
    nslot0,
    nslot0,
    null,
    null,
    pnames,
    null,
    null,
    null,
    0n,
    pfix
  );
  const savedcode = xaCmodXcmcode(mod);
  const savedcold = xaCmodXcmcold(mod);
  const bmod0 = xaCmodUpd(mod, _code, null, _cold, null);
  const res = xaCgF64abiFn(body, retlbl, ctx0, bmod0);
  const ctxf = head(res);
  const thunks = nth(1n, res);
  const bmod1 = nth(2n, res);
  const bodycode = reverse(xaCmodXcmcode(bmod1));
  const coldcode = reverse(xaCmodXcmcold(bmod1));
  const mx = xaFnctxXfcmaxslot(ctxf);
  const hascalls = al_or(xaF64abiIrHasCallsP(bodycode), () => xaF64abiIrHasCallsP(coldcode));
  const slots = ((al_truthy(hascalls) && al_equal(al_mod(mx, 2n), 0n)) ? (mx + 1n) : mx);
  const framesz = (slots * 8n);
  const f64lbl = (flbl + "$f64");
  const buf = xaAsm(savedcode, label(flbl));
  const buf_2 = xaEmitParamGuardsPass(ptypes, 0n, flbl, null, bmod1, buf, arity);
  const buf_3 = xaAsm(buf_2, label((flbl + "$u")));
  const buf_4 = xaF64abiEmitUnboxF64s(f64s, buf_3);
  const buf_5 = xaF64abiEmitPackGprs(gprs, buf_4);
  const buf_6 = xaAsm(buf_5, subRi(4n, 8n));
  const buf_7 = xaAsm(buf_6, call(f64lbl));
  const buf_8 = xaAsm(buf_7, addRi(4n, 8n));
  const buf_9 = xaAsm(buf_8, jmp("rt_f64_box"));
  const buf_10 = xaAsm(buf_9, align16());
  const buf_11 = xaAsm(buf_10, label(f64lbl));
  const buf_12 = xaEmitPrologueStackGuard(bmod1, buf_11);
  const buf_13 = ((framesz > 0n) ? xaAsm(buf_12, subRi(4n, framesz)) : buf_12);
  const buf_14 = xaRevPrepend(psavecode, buf_13);
  const buf_15 = xaAsm(buf_14, label(bodylbl));
  const buf_16 = xaRevPrepend(bodycode, buf_15);
  const buf_17 = xaAsm(buf_16, label(retlbl));
  const buf_18 = ((framesz > 0n) ? xaAsm(buf_17, addRi(4n, framesz)) : buf_17);
  const buf_19 = xaAsm(buf_18, ret());
  const buf_20 = xaF64abiEmitThunks(reverse(thunks), framesz, buf_19);
  const buf_21 = xaRevPrepend(coldcode, buf_20);
  return xaCmodUpd(bmod1, _code, buf_21, _cold, savedcold, _o2, xaCmodXcmo2(mod));
}

/** Top-level function/lambda compiler routing to charstr stubs, `$f64` dual-entry, leaf (`-O1`/`-O2`), or full frame setup. */
export function xaCompileFnCommon(flbl: unknown, fname: unknown, params: unknown, body: unknown, fspecs: unknown, islam: unknown, mod: unknown): unknown {
  if (al_equal(fname, "xa-std-lparen")) {
    return xaEmitCharstrFn(flbl, 33600n, mod);
  } else if (al_equal(fname, "xa-std-rparen")) {
    return xaEmitCharstrFn(flbl, 33608n, mod);
  } else {
    const fres = xaAnalyzeFnBodyWith(xaAppendFast(params, xaFspecsNames(fspecs, null)), body);
    const boxed = head(fres);
    const cset = nth(1n, fres);
    const mset = nth(2n, fres);
    if ((al_bool((boxed === null)) === null)) {
      throw new Error("Pure error: TAG_CELL mutable closure box is not supported");
    } else if (al_truthy(xaCmodSandboxP(mod))) {
      return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod);
    } else {
      const profon = (al_truthy(xaCmodXcmprof(mod)) ? al_bool((al_len(fname) > 0n)) : null);
      if (((profon === null) &&
        al_truthy(xaCmodO2P(mod)) &&
        (islam === null) &&
        (boxed === null) &&
        (cset === null) &&
        al_equal(al_len(xaCmodXcmobjpfx(mod)), 0n) &&
        (xaCmodRetguard(mod) === null) &&
        (xaCmodContractsP(mod) === null) &&
        al_truthy(xaO2FnF64abiP(fname, mod)))) {
        return xaCompileF64abiFn(flbl, fname, params, body, mod);
      } else {
        const isxmm = xaXmmTcoEligibleP(fname, params, body, mset, boxed, mod);
        if (((profon === null) && al_truthy(xaCmodO2P(mod)))) {
          if (((isxmm === null) &&
            al_truthy(xaIsLeafFnO2P(fname, params, body, mset, cset, islam, xaCmodXcmfuns(mod))))) {
            return xaCompileLeafFnO2(flbl, fname, params, body, mod);
          } else {
            return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod);
          }
        } else {
          const isleaf = (
            (profon === null)
              ? ((isxmm === null) ? xaIsLeafFnP(params, body, mset, cset, islam, xaCmodXcmfuns(mod)) : null)
              : null
          );
          if (al_truthy(isleaf)) {
            return xaCompileLeafFn(flbl, fname, params, body, mod);
          } else {
            return xaCompileFnNonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod);
          }
        }
      }
    }
  }
}

/** Encode an optional return-type guard into the module's `o2` metadata word for expression codegen. */
export function xaO2RetguardO2val(rg: unknown, mod: unknown): unknown {
  if ((rg === null)) {
    return xaCmodXcmo2(mod);
  } else {
    return xaCmodXcmo2(xaCmodSetRetguard(mod, rg));
  }
}

/** Compile a frameless `-O1` leaf function using scratch registers `r9`/`r10`/`r11` without building an `rbp` stack frame. */
export function xaCompileLeafFn(flbl: unknown, fname: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  const lregs = [9n, 10n, 11n];
  const pas = xaAssignParams(params, lregs, null, 0n, null, null);
  const env1 = head(pas);
  const parlocs = nth(1n, pas);
  const pnames = xaParamNamesList(params, null);
  const origbody = xaOrigFnBody(fname, body, mod);
  const allowbig = xaBodyIsRawI64CtorP(fname, origbody, mod);
  const pfix = xaSeedParamFix(fname, pnames, null, allowbig, mod);
  const rg = xaFnRetGuardType(fname, params, body, origbody, null, allowbig, mod);
  const ctx0 = makeXaFnctx(fname, "", env1, parlocs, 0n, 0n, null, null, pnames, null, true, null, 0n, pfix);
  const savedcode = xaCmodXcmcode(mod);
  const savedcold = xaCmodXcmcold(mod);
  const bo2 = xaO2RetguardO2val(rg, mod);
  const bmod0 = xaCmodUpd(mod, _code, null, _cold, null, _o2, bo2);
  const rb = xaCgSeq(body, true, ctx0, bmod0);
  const bmod1 = tail(rb);
  const bodycode = reverse(xaCmodXcmcode(bmod1));
  const coldcode = reverse(xaCmodXcmcold(bmod1));
  const buf = xaAsm(savedcode, label(flbl));
  const buf_2 = xaEmitParamEntryTyped(parlocs, xaTypFnParams(fname, bmod1), 0n, flbl, allowbig, bmod1, buf);
  const buf_3 = xaRevPrepend(bodycode, buf_2);
  const buf_4 = xaRevPrepend(coldcode, buf_3);
  return xaCmodUpd(bmod1, _code, buf_4, _cold, savedcold, _o2, xaCmodXcmo2(mod));
}

/** Decide whether to emit a dual unchecked `$u` entry point bypassing parameter type guards at `-O2`. */
export function xaFnEmitUEntryP(ptypes: unknown, arity: unknown, islam: unknown, mod: unknown): unknown {
  return (
    al_truthy(xaCmodO2P(mod))
      ? (
        (islam === null)
          ? (
            (arity <= 6n)
              ? (
                (xaCmodXcmprof(mod) === null)
                  ? (
                    (xaCmodSandboxP(mod) === null)
                      ? ((xaTraceActiveP(mod) === null) ? xaPtypesHasGuardP(ptypes) : null)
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
}

/** Seed interprocedural `-O2` non-negativity (`>= 0`) BCE facts onto function parameters at function entry. */
export function xaSeedBceGe0Loop(ge0s: unknown, fix: unknown, ctx: unknown): unknown {
  if ((ge0s === null)) {
    return fix;
  } else {
    return xaSeedBceGe0Loop(tail(ge0s), xaBceAddGe0(head(ge0s), fix, ctx), ctx);
  }
}

/** Seed interprocedural `-O2` `n <= len v` BCE facts onto function parameters at function entry. */
export function xaSeedBceLelenLoop(pairs: unknown, fix: unknown, ctx: unknown): unknown {
  if ((pairs === null)) {
    return fix;
  } else {
    const p = head(pairs);
    const nnm = head(p);
    const vnm = tail(p);
    const nst = xaBceVarStamp(nnm, ctx);
    const nf = xaBceAddLelen(nnm, vnm, nst, fix, ctx);
    return xaSeedBceLelenLoop(tail(pairs), nf, ctx);
  }
}

/** Enrich a function's initial context with module-inferred interprocedural BCE parameter facts at `-O2`. */
export function xaSeedO2BceFacts(fname: unknown, ctx: unknown, mod: unknown): unknown {
  if (((xaCmodO2P(mod) === null) || al_equal(al_len(fname), 0n))) {
    return ctx;
  } else {
    const facts = xaO2FnBceFacts(fname, mod);
    if ((facts === null)) {
      return ctx;
    } else {
      const fix1 = xaSeedBceGe0Loop(head(facts), xaFnctxXfcfix(ctx), ctx);
      const fix2 = xaSeedBceLelenLoop(tail(facts), fix1, ctx);
      return xaCtxWithFix(ctx, fix2);
    }
  }
}

/** Construct the self-TCO loop-target label (`<flbl>_body` or `xbody:<flbl>` in XAO object mode). */
export function xaFnBodyLabel(flbl: unknown, mod: unknown): unknown {
  if (al_equal(al_len(xaCmodXcmobjpfx(mod)), 0n)) {
    return (flbl + "_body");
  } else {
    return ("xbody:" + flbl);
  }
}

/** Compile a frameless `-O2` leaf function with scratch regs `r8..r11`, `$u` entry, interprocedural BCE, and tight-TCO unrolling. */
export function xaCompileLeafFnO2(flbl: unknown, fname: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  const lregs = [8n, 9n, 10n, 11n];
  const pas = xaAssignParams(params, lregs, null, 0n, null, null);
  const env1 = head(pas);
  const parlocs = nth(1n, pas);
  const freeregs = nth(3n, pas);
  const pnames = xaParamNamesList(params, null);
  const origbody = xaOrigFnBody(fname, body, mod);
  const allowbig = xaBodyIsRawI64CtorP(fname, origbody, mod);
  const pfix = xaSeedParamFix(fname, pnames, null, allowbig, mod);
  const rg = xaFnRetGuardType(fname, params, body, origbody, null, allowbig, mod);
  const bodylbl = ((al_len(fname) > 0n) ? xaFnBodyLabel(flbl, mod) : "");
  const ctx00 = makeXaFnctx(
    fname,
    bodylbl,
    env1,
    parlocs,
    0n,
    0n,
    null,
    null,
    pnames,
    null,
    true,
    freeregs,
    0n,
    pfix
  );
  const ctx0 = xaSeedO2BceFacts(fname, ctx00, mod);
  const savedcode = xaCmodXcmcode(mod);
  const savedcold = xaCmodXcmcold(mod);
  const bo2 = xaO2RetguardO2val(rg, mod);
  const bmod0 = xaCmodUpd(mod, _code, null, _cold, null, _o2, bo2);
  const rb = xaCgTightTcoSeq(body, true, ctx0, bmod0);
  const bmod1 = tail(rb);
  const bodycode = reverse(xaCmodXcmcode(bmod1));
  const coldcode = reverse(xaCmodXcmcold(bmod1));
  const ptypes = xaTypFnParams(fname, bmod1);
  const arity = xaListLen(params);
  const hasu = xaFnEmitUEntryP(ptypes, arity, null, bmod1);
  const buf = xaAsm(savedcode, label(flbl));
  const buf_2 = (
    al_truthy(hasu)
      ? xaAsm(xaEmitParamGuardsPass(ptypes, 0n, flbl, allowbig, bmod1, buf, arity), label((flbl + "$u")))
      : buf
  );
  const buf_3 = (
    al_truthy(hasu)
      ? xaEmitParamEntry(parlocs, 0n, buf_2)
      : xaEmitParamEntryTyped(parlocs, ptypes, 0n, flbl, allowbig, bmod1, buf_2)
  );
  const buf_4 = xaEmitOptLabel(bodylbl, buf_3);
  const buf_5 = xaRevPrepend(bodycode, buf_4);
  const buf_6 = xaRevPrepend(coldcode, buf_5);
  return xaCmodUpd(bmod1, _code, buf_6, _cold, savedcold, _o2, xaCmodXcmo2(mod));
}

/** Emit a tiny 3-instruction stub function returning the preallocated singleton `(` or `)` string from `xa_bss_base`. */
export function xaEmitCharstrFn(flbl: unknown, bssoff: unknown, mod: unknown): unknown {
  return xaEmit(mod, label(flbl), leaRip(0n, "xa_bss_base"), movRm(0n, 0n, bssoff), ret());
}

/** Look up a parameter name in the `-O2` register-assignment alist. */
export function xaO2AlistGet(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (al_equal(k, head(head(al)))) {
    return head(al);
  } else {
    return xaO2AlistGet(k, tail(al));
  }
}

/** Pair priority-ordered parameter names with available registers, returning the assignment alist and leftover registers. */
export function xaO2BuildRegmap<A, B>(names: readonly A[], regs: readonly B[], rmap: XaCompAlist<A, B>): [XaCompAlist<A, B>, readonly B[]] {
  if (((names === null) || (regs === null))) {
    return cons(rmap, regs);
  } else {
    return xaO2BuildRegmap(tail(names), tail(regs), cons(cons(head(names), head(regs)), rmap));
  }
}

/** Assign parameters using the `-O2` hotness-ordered register map, spilling remaining or boxed parameters to frame slots. */
export function xaAssignParamsO2(params: unknown, rmap: unknown, boxed: unknown, slot: unknown, env: unknown, locs: unknown, remregs: unknown): unknown {
  if ((params === null)) {
    return [env, reverse(locs), slot, remregs];
  } else {
    const pname = String(head(params));
    const isbox = al_bool((al_bool((xaAvlGet(pname, boxed) === null)) === null));
    const hit = (al_truthy(isbox) ? null : xaO2AlistGet(pname, rmap));
    if ((al_bool((hit === null)) === null)) {
      const loc = [0n, tail(hit), 0n];
      return xaAssignParamsO2(tail(params), rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), remregs);
    } else {
      const bflag = (al_truthy(isbox) ? 1n : 0n);
      const loc = [1n, slot, bflag];
      return xaAssignParamsO2(tail(params), rmap, boxed, (slot + 1n), cons(cons(pname, loc), env), cons(loc, locs), remregs);
    }
  }
}

/** Order function parameters by `-O2` hotness/usage frequency and assign the hottest ones to available registers. */
export function xaAssignParamsO2Entry(fname: unknown, params: unknown, body: unknown, regs: unknown, boxed: unknown, startslot: unknown, env0: unknown): unknown {
  const ordered = xaO2OrderParams(fname, params, body, boxed);
  const mp = xaO2BuildRegmap(ordered, regs, null);
  return xaAssignParamsO2(params, head(mp), boxed, startslot, env0, null, tail(mp));
}

/** Filter out `f64`-typed parameters so GPR register prioritization runs only on non-`f64` parameters. */
export function xaFilterNonf64Params(params: unknown, ptypes: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_equal(pt, "f64")) {
      return xaFilterNonf64Params(tail(params), rpt, acc);
    } else {
      return xaFilterNonf64Params(tail(params), rpt, cons(head(params), acc));
    }
  }
}

/** Collect parameter names that do not require heap boxing for linear register assignment. */
export function xaFilterUnboxedNames(params: unknown, boxed: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const pn = String(head(params));
    if ((xaAvlGet(pn, boxed) === null)) {
      return xaFilterUnboxedNames(tail(params), boxed, cons(pn, acc));
    } else {
      return xaFilterUnboxedNames(tail(params), boxed, acc);
    }
  }
}

/** Assign `f64` parameters to unboxed `xmm8+` registers (`kind 3`) and remaining parameters to GPRs or frame slots. */
export function xaAssignParamsXmmLoop(params: unknown, ptypes: unknown, rmap: unknown, boxed: unknown, slot: unknown, env: unknown, locs: unknown, xmmreg: unknown, remregs: unknown): unknown {
  if ((params === null)) {
    return [env, reverse(locs), slot, remregs];
  } else {
    const pname = String(head(params));
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_equal(pt, "f64")) {
      const loc = [3n, xmmreg, 0n];
      return xaAssignParamsXmmLoop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), (xmmreg + 1n), remregs);
    } else {
      const isbox = al_bool((al_bool((xaAvlGet(pname, boxed) === null)) === null));
      const hit = (al_truthy(isbox) ? null : xaO2AlistGet(pname, rmap));
      if ((al_bool((hit === null)) === null)) {
        const loc = [0n, tail(hit), 0n];
        return xaAssignParamsXmmLoop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs);
      } else {
        const bflag = (al_truthy(isbox) ? 1n : 0n);
        const loc = [1n, slot, bflag];
        return xaAssignParamsXmmLoop(tail(params), rpt, rmap, boxed, (slot + 1n), cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs);
      }
    }
  }
}

/** Entry point assigning mixed XMM (`f64`) and GPR/slot parameter locations for XMM-TCO functions. */
export function xaAssignParamsXmm(fname: unknown, params: unknown, body: unknown, ptypes: unknown, regs: unknown, boxed: unknown, startslot: unknown, env0: unknown, mod: unknown): unknown {
  const nonf64 = xaFilterNonf64Params(params, ptypes, null);
  const mp = (
    (al_truthy(xaCmodO2P(mod)) && (xaListLen(nonf64) > 3n))
      ? xaO2BuildRegmap(xaO2OrderParams(fname, nonf64, body, boxed), regs, null)
      : xaO2BuildRegmap(xaFilterUnboxedNames(nonf64, boxed, null), regs, null)
  );
  return xaAssignParamsXmmLoop(params, ptypes, head(mp), boxed, startslot, env0, null, 8n, tail(mp));
}

/** Determine whether a 4-6 arg self-TCO function is call-free and can safely use caller-saved `r11`/`r9`/`r8` as parameter homes. */
export function xaO2CfLoopRegs(fname: unknown, params: unknown, body: unknown, mset: unknown, mod: unknown): unknown {
  const pnames = xaParamNamesList(params, null);
  const origbody = xaOrigFnBody(fname, body, mod);
  const allowbig = xaBodyIsRawI64CtorP(fname, origbody, mod);
  const pfix = xaSeedParamFix(fname, pnames, mset, allowbig, mod);
  const env = xaMkDummyEnv(pnames, null);
  const ctx0 = makeXaFnctx(fname, "", env, null, 0n, 0n, null, null, pnames, mset, null, null, 0n, pfix);
  return xaO2CfLoopExtRegs(fname, body, ctx0, mod);
}

/** Run `-O2` self-TCO LICM on a function body: collect hoistable candidates, emit preheader code, and rewrite the body. */
export function xaMaybeLicmFn(body: unknown, bodylbl: unknown, pnames: unknown, mset: unknown, boxed: unknown, ctx0: unknown, bmod0: unknown): unknown {
  if (((xaCmodO2P(bmod0) === null) || al_equal(al_len(bodylbl), 0n))) {
    return [body, ctx0, null, null, bmod0];
  } else if ((al_truthy(xaStrIsLicmP(xaFnctxXfcfn(ctx0))) ||
    al_truthy(xaStrListMentionsLicmP(pnames)) ||
    al_truthy(xaExprMentionsLicmP(body)))) {
    return [body, ctx0, null, null, bmod0];
  } else {
    const invset = xaLicmInvParams(xaFnctxXfcfn(ctx0), pnames, mset, boxed, body);
    if ((invset === null)) {
      return [body, ctx0, null, null, bmod0];
    } else {
      const cands = xaLicmCollectCands(body, invset, ctx0, bmod0);
      if ((cands === null)) {
        return [body, ctx0, null, null, bmod0];
      } else {
        const al = xaLicmAssignLocs(cands, 0n, ctx0, null);
        const acands = head(al);
        const ctxa = tail(al);
        const pr = xaLicmEmitPreheader(acands, xaFnctxXfcslot(ctxa), ctxa, bmod0);
        const bm = tail(pr);
        const licmcode = reverse(xaCmodXcmcode(bm));
        const licmcold = reverse(xaCmodXcmcold(bm));
        const bmod1 = xaCmodUpd(bm, _code, null, _cold, null);
        const ctx1 = xaLicmBindCtx(acands, 0n, head(pr), bmod1);
        const compbody = xaLicmSubstSeq(body, xaLicmExtractExprs(acands, null));
        return [compbody, ctx1, licmcode, licmcold, bmod1];
      }
    }
  }
}

/** Choose parameter register strategy (XMM-TCO, call-free extended regs, `-O2` hotness ordering, or default) and invoke body compilation. */
export function xaCompileFnSetup(flbl: unknown, fname: unknown, params: unknown, body: unknown, fspecs: unknown, islam: unknown, boxed: unknown, cset: unknown, mset: unknown, startslot: unknown, mod: unknown): unknown {
  const env0 = xaAddFvarEnv(fspecs, 0n, null);
  const isxmm = xaXmmTcoEligibleP(fname, params, body, mset, boxed, mod);
  const arity = xaListLen(params);
  const cfregs = (
    (al_truthy(xaCmodO2P(mod)) &&
      (islam === null) &&
      (cset === null) &&
      (mset === null) &&
      (boxed === null) &&
      (xaCmodXcmprof(mod) === null) &&
      (xaCmodSandboxP(mod) === null) &&
      al_equal(xaCmodTraceFn(mod), null) &&
      (al_len(fname) > 0n) &&
      (isxmm === null) &&
      (arity >= 4n) &&
      (arity <= 6n) &&
      al_truthy(xaFnHasSelfTco(fname, arity, body)))
      ? xaO2CfLoopRegs(fname, params, body, mset, mod)
      : null
  );
  const regs = ((cfregs === null) ? [3n, 14n, 15n] : cfregs);
  const pas = (al_truthy(isxmm) ? xaAssignParamsXmm(fname, params, body, xaTypFnParams(fname, mod), regs, boxed, startslot, env0, mod) : ((al_truthy(xaCmodO2P(mod)) && (arity > 3n)) ? xaAssignParamsO2Entry(fname, params, body, regs, boxed, startslot, env0) : xaAssignParams(params, regs, boxed, startslot, env0, null)));
  const env1 = head(pas);
  const parlocs = nth(1n, pas);
  const nextslot = nth(2n, pas);
  const freeregs = nth(3n, pas);
  const canself = (al_bool((islam === null)) && al_bool((cset === null)));
  if (al_truthy(canself)) {
    return xaCompileFnBody(flbl, fname, xaFnBodyLabel(flbl, mod), params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod);
  } else {
    return xaCompileFnBody(flbl, fname, "", params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod);
  }
}

/** Emit a streamlined `-O2` function prologue for proven non-allocating functions without zero-initializing GC spill slots. */
export function xaRtProNoalloc(nslots: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, push(5n));
  const buf_2 = xaAsm(buf, movRr(5n, 4n));
  const buf_3 = xaAsm(buf_2, pushI(0n));
  const buf_4 = xaAsm(buf_3, push(3n));
  const buf_5 = xaAsm(buf_4, push(14n));
  const buf_6 = xaAsm(buf_5, push(15n));
  const extra = (nslots - 3n);
  if ((extra > 0n)) {
    return xaAsm(buf_6, subRi(4n, (extra * 8n)));
  } else {
    return buf_6;
  }
}

/** Check that a form or builtin name is not shadowed by function parameters, module functions, or globals for shrink-wrapping. */
export function xaSwUnshadP(hn: unknown, pnames: unknown, mod: unknown): unknown {
  const low = stringDowncase(hn);
  return (
    al_bool((xaPnamesFindIdx(hn, pnames, 0n) === null)) &&
    (
      al_bool((xaPnamesFindIdx(low, pnames, 0n) === null)) &&
      (
        al_bool((xaSbGet(hn, xaCmodXcmfuns(mod)) === null)) &&
        (
          al_bool((xaSbGet(low, xaCmodXcmfuns(mod)) === null)) &&
          al_bool((xaSbGet(low, xaCmodXcmglobs(mod)) === null))
        )
      )
    )
  );
}

/** Classify a quoted datum (`nil`, fixnum, or symbol) as a shrink-wrap fast-return atom descriptor. */
export function xaSwQvalAtom(qv: unknown): unknown {
  if ((qv === null)) {
    return [sym("imm"), 7n];
  } else if ((numberp(qv) && al_truthy(xaFixnumFits(qv)))) {
    return [sym("imm"), (qv * 8n)];
  } else if (symbolp(qv)) {
    const low = stringDowncase(String(qv));
    if (al_equal(low, "t")) {
      return [sym("rt-t")];
    } else {
      return [sym("sym"), low];
    }
  } else {
    return null;
  }
}

/** Classify a trivial expression (parameter register, `nil`, `t`, fixnum, or quoted atom) returnable without building a frame. */
export function xaSwLeafVal(expr: unknown, pnames: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return [sym("imm"), 7n];
  } else if ((numberp(expr) && al_truthy(xaFixnumFits(expr)))) {
    return [sym("imm"), (expr * 8n)];
  } else if (symbolp(expr)) {
    const nm = String(expr);
    const pidx = xaPnamesFindIdx(nm, pnames, 0n);
    if ((al_bool((pidx === null)) === null)) {
      return [sym("reg"), xaArgReg(pidx)];
    } else if ((al_equal(nm, "nil") && (xaSbGet("nil", xaCmodXcmglobs(mod)) === null))) {
      return [sym("imm"), 7n];
    } else if ((al_equal(nm, "t") && (xaSbGet("t", xaCmodXcmglobs(mod)) === null))) {
      return [sym("rt-t")];
    } else {
      return null;
    }
  } else if ((pairp(expr) &&
    symbolp(head(expr)) &&
    al_equal(String(head(expr)), "quote") &&
    pairp(tail(expr)) &&
    (tail(tail(expr)) === null))) {
    return xaSwQvalAtom(nth(1n, expr));
  } else {
    return null;
  }
}

/** Match a shrink-wrap fixnum comparison operand (literal or unboxed fixnum-typed parameter register). */
export function xaSwFxOperand(e: unknown, pnames: unknown, ctx: unknown, allowbig: unknown): unknown {
  if ((numberp(e) && al_truthy(xaFixnumFits(e)))) {
    return [sym("imm"), (e * 8n)];
  } else if (symbolp(e)) {
    const nm = String(e);
    const pidx = xaPnamesFindIdx(nm, pnames, 0n);
    if (((al_bool((pidx === null)) === null) &&
      (allowbig === null) &&
      al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1n))) {
      return [sym("reg"), xaArgReg(pidx)];
    } else {
      return null;
    }
  } else if ((pairp(e) &&
    symbolp(head(e)) &&
    al_equal(String(head(e)), "quote") &&
    pairp(tail(e)) &&
    (tail(tail(e)) === null) &&
    numberp(nth(1n, e)) &&
    al_truthy(xaFixnumFits(nth(1n, e))))) {
    return [sym("imm"), (nth(1n, e) * 8n)];
  } else {
    return null;
  }
}

/** Match both operands of an `(eq a b)` shrink-wrap guard as register/immediate/symbol atoms. */
export function xaSwMatchEqArgs(e1: unknown, e2: unknown, pnames: unknown, mod: unknown): unknown {
  const v1 = xaSwLeafVal(e1, pnames, mod);
  if ((v1 === null)) {
    return null;
  } else {
    const v2 = xaSwLeafVal(e2, pnames, mod);
    if ((v2 === null)) {
      return null;
    } else {
      return cons(v1, v2);
    }
  }
}

/** Match both operands of a fixnum comparison shrink-wrap guard as fixnum literals or fixnum-typed parameters. */
export function xaSwMatchFxArgs(e1: unknown, e2: unknown, pnames: unknown, ctx: unknown, allowbig: unknown): unknown {
  const v1 = xaSwFxOperand(e1, pnames, ctx, allowbig);
  if ((v1 === null)) {
    return null;
  } else {
    const v2 = xaSwFxOperand(e2, pnames, ctx, allowbig);
    if ((v2 === null)) {
      return null;
    } else {
      return cons(v1, v2);
    }
  }
}

/** Map a low-tag predicate name (`pairp`/`stringp`/`symbolp`/`functionp`) to its 3-bit runtime tag for shrink-wrapping. */
export function xaSwTagOfPred(hn: unknown): unknown {
  if (al_equal(hn, "pairp")) {
    return 1n;
  } else if (al_equal(hn, "stringp")) {
    return 2n;
  } else if (al_equal(hn, "symbolp")) {
    return 3n;
  } else if (al_equal(hn, "functionp")) {
    return 4n;
  } else {
    return null;
  }
}

/** Map a fixnum comparison builtin name to its x86-64 condition code string for shrink-wrapping. */
export function xaSwFxcmpCc(hn: unknown): unknown {
  if (al_equal(hn, "fx<")) {
    return "l";
  } else if (al_equal(hn, "fx<=")) {
    return "le";
  } else if (al_equal(hn, "fx>")) {
    return "g";
  } else if (al_equal(hn, "fx>=")) {
    return "ge";
  } else if (al_equal(hn, "fx=")) {
    return "e";
  } else {
    return null;
  }
}

/** Push sub-conditions of `and`/`or` with incremented nesting depth onto the shrink-wrap guard validator worklist. */
export function xaSwPushArgsDepth(args: unknown, depth: unknown, wl: unknown): unknown {
  if ((args === null)) {
    return wl;
  } else {
    return xaSwPushArgsDepth(tail(args), depth, cons(cons(head(args), depth), wl));
  }
}

/** Validate that an entry branch condition (up to depth 4) can execute framelessly using only argument registers and `r10`. */
export function xaSwTestLoop(wl: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const it = head(wl);
    const rem = tail(wl);
    const expr = head(it);
    const depth = tail(it);
    if ((depth > 4n)) {
      return null;
    } else if (((expr === null) || (numberp(expr) && al_truthy(xaFixnumFits(expr))))) {
      return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
    } else if (symbolp(expr)) {
      const nm = String(expr);
      if (((al_bool((xaPnamesFindIdx(nm, pnames, 0n) === null)) === null) ||
        ((al_equal(nm, "t") || al_equal(nm, "nil")) &&
          (xaSbGet(stringDowncase(nm), xaCmodXcmglobs(mod)) === null)))) {
        return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      const args = tail(expr);
      const argc = xaListLen(args);
      if ((xaSwUnshadP(hn, pnames, mod) === null)) {
        return null;
      } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
        return xaSwTestLoop(xaSwPushArgsDepth(args, (depth + 1n), rem), pnames, ctx, allowbig, mod);
      } else if ((al_equal(argc, 1n) && (al_equal(hn, "null") || al_equal(hn, "not")))) {
        return xaSwTestLoop(cons(cons(head(args), (depth + 1n)), rem), pnames, ctx, allowbig, mod);
      } else if ((al_equal(argc, 1n) && (!(xaSwTagOfPred(hn) === null)))) {
        if ((symbolp(head(args)) && (!(xaPnamesFindIdx(String(head(args)), pnames, 0n) === null)))) {
          return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
        } else {
          return null;
        }
      } else if ((al_equal(argc, 1n) && al_equal(hn, "numberp"))) {
        if ((symbolp(head(args)) && (!(xaPnamesFindIdx(String(head(args)), pnames, 0n) === null)))) {
          return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
        } else {
          return null;
        }
      } else if ((al_equal(argc, 2n) && al_equal(hn, "eq"))) {
        if ((al_bool((xaSwMatchEqArgs(head(args), nth(1n, args), pnames, mod) === null)) === null)) {
          return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
        } else {
          return null;
        }
      } else if ((al_equal(argc, 2n) &&
        (!(xaSwFxcmpCc(hn) === null)) &&
        (al_bool((xaSwMatchFxArgs(head(args), nth(1n, args), pnames, ctx, allowbig) === null)) === null))) {
        return xaSwTestLoop(rem, pnames, ctx, allowbig, mod);
      } else {
        return null;
      }
    }
  }
}

/** Recognize an unshadowed 3-argument `(if test then else)` form for shrink-wrap analysis. */
export function xaSwIsIf3P(expr: unknown, pnames: unknown, mod: unknown): unknown {
  return (
    pairp(expr)
      ? (
        symbolp(head(expr))
          ? (
            al_equal(String(head(expr)), "if")
              ? (al_equal(xaListLen(tail(expr)), 3n) ? xaSwUnshadP("if", pnames, mod) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Recognize a frameless leaf return or 1-level nested `(if ...)` with at least one frameless leaf arm for shrink-wrapping. */
export function xaSwBranch1(e: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  const lv = xaSwLeafVal(e, pnames, mod);
  if ((al_bool((lv === null)) === null)) {
    return [sym("leaf"), lv];
  } else if (al_truthy(xaSwIsIf3P(e, pnames, mod))) {
    const tst = nth(1n, e);
    if ((xaSwTestLoop([cons(tst, 0n)], pnames, ctx, allowbig, mod) === null)) {
      return null;
    } else {
      const l1 = xaSwLeafVal(nth(2n, e), pnames, mod);
      const l2 = xaSwLeafVal(nth(3n, e), pnames, mod);
      if (((l1 === null) && (l2 === null))) {
        return null;
      } else {
        const p1 = ((l1 === null) ? null : [sym("leaf"), l1]);
        const p2 = ((l2 === null) ? null : [sym("leaf"), l2]);
        return [sym("if"), tst, p1, p2];
      }
    }
  } else {
    return null;
  }
}

/** Analyze a function body for `-O2` shrink-wrapping: detect an entry `(if ...)` whose fast path returns without a stack frame. */
export function xaSwAnalyze(body: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  if (((pairp(body) === null) || (!(tail(body) === null)))) {
    return null;
  } else {
    const e0 = head(body);
    if ((xaSwIsIf3P(e0, pnames, mod) === null)) {
      return null;
    } else {
      const tst = nth(1n, e0);
      if ((xaSwTestLoop([cons(tst, 0n)], pnames, ctx, allowbig, mod) === null)) {
        return null;
      } else {
        const tp = xaSwBranch1(nth(2n, e0), pnames, ctx, allowbig, mod);
        const ep = xaSwBranch1(nth(3n, e0), pnames, ctx, allowbig, mod);
        if (((tp === null) && (ep === null))) {
          return null;
        } else {
          return [sym("if"), tst, tp, ep];
        }
      }
    }
  }
}

/** Emit frameless shrink-wrap code loading an atom descriptor (`reg`/`imm`/`rt-t`/`sym`) into a register. */
export function xaSwEmitValInto(val: unknown, reg: unknown, mod: unknown): unknown {
  const k = head(val);
  if (al_eq(k, sym("reg"))) {
    if (al_equal(nth(1n, val), reg)) {
      return mod;
    } else {
      return xaEmit(mod, movRr(reg, nth(1n, val)));
    }
  } else if (al_eq(k, sym("imm"))) {
    return xaEmit(mod, movRi(reg, nth(1n, val)));
  } else if (al_eq(k, sym("rt-t"))) {
    return xaEmit(mod, movRrip(reg, "rt_val_t"));
  } else {
    const pair = xaCmodInternSym(nth(1n, val), mod);
    const slbl = xaObjSym("xsym_", head(pair), tail(pair));
    return xaEmit(tail(pair), movRrip(reg, slbl));
  }
}

/** Swap `<`/`>` and `<=`/`>=` condition codes when commuting operands of a shrink-wrap comparison. */
export function xaSwFlipCmpCc(cc: unknown): unknown {
  if (al_equal(cc, "l")) {
    return "g";
  } else if (al_equal(cc, "g")) {
    return "l";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else {
    return cc;
  }
}

/** Emit a shrink-wrap comparison between an argument register and a register/immediate/symbol value followed by `jcc`. */
export function xaSwEmitCmpRegVal(reg: unknown, val: unknown, cc: unknown, lbl: unknown, mod: unknown): unknown {
  const k = head(val);
  if (al_eq(k, sym("reg"))) {
    const m1 = xaEmit(mod, cmpRr(reg, nth(1n, val)));
    return xaEmit(m1, jcc(cc, lbl));
  } else if ((al_eq(k, sym("imm")) && al_truthy(xaI32Fits(nth(1n, val))))) {
    const m1 = xaEmit(mod, cmpRi(reg, nth(1n, val)));
    return xaEmit(m1, jcc(cc, lbl));
  } else {
    return xaEmit(mod, xaSwEmitValInto(val, 10n), cmpRr(reg, 10n), jcc(cc, lbl));
  }
}

/** Emit a frameless `(eq a b)` shrink-wrap conditional branch. */
export function xaSwEmitEq(v1: unknown, v2: unknown, wanttrue: unknown, lbl: unknown, mod: unknown): unknown {
  const cc = (al_truthy(wanttrue) ? "e" : "ne");
  if (al_eq(head(v1), sym("reg"))) {
    return xaSwEmitCmpRegVal(nth(1n, v1), v2, cc, lbl, mod);
  } else if (al_eq(head(v2), sym("reg"))) {
    return xaSwEmitCmpRegVal(nth(1n, v2), v1, cc, lbl, mod);
  } else {
    return xaEmit(mod, xaSwEmitValInto(v1, 0n), xaSwEmitValInto(v2, 10n), cmpRr(0n, 10n), jcc(cc, lbl));
  }
}

/** Emit a frameless fixnum comparison shrink-wrap conditional branch. */
export function xaSwEmitFxcmp(v1: unknown, v2: unknown, cc: unknown, wanttrue: unknown, lbl: unknown, mod: unknown): unknown {
  const jcc = (al_truthy(wanttrue) ? cc : xaInvCc(cc));
  if (al_eq(head(v1), sym("reg"))) {
    return xaSwEmitCmpRegVal(nth(1n, v1), v2, jcc, lbl, mod);
  } else if (al_eq(head(v2), sym("reg"))) {
    return xaSwEmitCmpRegVal(nth(1n, v2), v1, xaSwFlipCmpCc(jcc), lbl, mod);
  } else {
    return xaEmit(mod, xaSwEmitValInto(v1, 0n), xaSwEmitValInto(v2, 10n), cmpRr(0n, 10n), jcc(jcc, lbl));
  }
}

/** Emit a frameless `numberp` (fixnum tag 0 or bignum tag 6) shrink-wrap conditional branch. */
export function xaSwEmitNump(reg: unknown, wanttrue: unknown, lbl: unknown, mod: unknown): unknown {
  if (al_truthy(wanttrue)) {
    return xaEmit(mod, testRi(reg, 7n), jcc("e", lbl), leaRm(10n, reg, -6n), testRi(10n, 7n), jcc("e", lbl));
  } else {
    const lp = xaCmodLabel(".Lsn", mod);
    const lok = head(lp);
    return xaEmit(
      xaEmit(tail(lp), testRi(reg, 7n)),
      jcc("e", lok),
      leaRm(10n, reg, -6n),
      testRi(10n, 7n),
      jcc("ne", lbl),
      label(lok)
    );
  }
}

/** Push a sequence of short-circuit branch items onto the shrink-wrap branch emission stack. */
export function xaSwPushChainBrs(revargs: unknown, lastwt: unknown, lastlbl: unknown, midwt: unknown, midlbl: unknown, rem: unknown): unknown {
  if ((revargs === null)) {
    return rem;
  } else {
    const it = [sym("br"), head(revargs), ((rem === null) ? lastwt : midwt), ((rem === null) ? lastlbl : midlbl)];
    return xaSwPushChainBrs(tail(revargs), lastwt, lastlbl, midwt, midlbl, cons(it, rem));
  }
}

/** Expand `and`/`or` into short-circuit branch items and optional skip labels for shrink-wrap emission. */
export function xaSwPushAndor(isand: unknown, args: unknown, wanttrue: unknown, lbl: unknown, rem: unknown, mod: unknown): unknown {
  if ((args === null)) {
    const hits = (al_truthy(isand) ? wanttrue : al_bool((wanttrue === null)));
    return cons((al_truthy(hits) ? xaEmit(mod, jmp(lbl)) : mod), rem);
  } else if ((tail(args) === null)) {
    return cons(mod, cons([sym("br"), head(args), wanttrue, lbl], rem));
  } else if (al_truthy((al_truthy(isand) ? al_bool((wanttrue === null)) : wanttrue))) {
    return cons(mod, xaSwPushChainBrs(reverse(args), wanttrue, lbl, wanttrue, lbl, rem));
  } else {
    const lp = xaCmodLabel(".Lsws", mod);
    const lskip = head(lp);
    const nrem = cons([sym("lbl"), lskip], rem);
    const midwt = (al_truthy(isand) ? null : true);
    const s1 = cons([sym("br"), head(reverse(args)), wanttrue, lbl], nrem);
    return cons(tail(lp), xaSwPushChainBrs(tail(reverse(args)), midwt, lskip, midwt, lskip, s1));
  }
}

/** Emit frameless shrink-wrap branch instructions for `and`/`or`/`not`/tag-pred/`numberp`/`eq`/`fx*` comparisons. */
export function xaSwEmitBrHead(expr: unknown, wanttrue: unknown, lbl: unknown, rem: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  const hn = String(head(expr));
  const args = tail(expr);
  if (al_equal(hn, "and")) {
    const ar = xaSwPushAndor(true, args, wanttrue, lbl, rem, mod);
    return xaSwBrLoop(tail(ar), pnames, ctx, allowbig, head(ar));
  } else if (al_equal(hn, "or")) {
    const ar = xaSwPushAndor(null, args, wanttrue, lbl, rem, mod);
    return xaSwBrLoop(tail(ar), pnames, ctx, allowbig, head(ar));
  } else if ((al_equal(hn, "null") || al_equal(hn, "not"))) {
    return xaSwBrLoop(cons([sym("br"), head(args), al_bool((wanttrue === null)), lbl], rem), pnames, ctx, allowbig, mod);
  } else {
    const tag = xaSwTagOfPred(hn);
    if ((al_bool((tag === null)) === null)) {
      const reg = xaArgReg(xaPnamesFindIdx(String(head(args)), pnames, 0n));
      return xaEmit(
        mod,
        leaRm(10n, reg, (0n - tag)),
        testRi(10n, 7n),
        jcc((al_truthy(wanttrue) ? "e" : "ne"), lbl),
        xaSwBrLoop(rem, pnames, ctx, allowbig)
      );
    } else if (al_equal(hn, "numberp")) {
      const reg = xaArgReg(xaPnamesFindIdx(String(head(args)), pnames, 0n));
      return xaSwBrLoop(rem, pnames, ctx, allowbig, xaSwEmitNump(reg, wanttrue, lbl, mod));
    } else if (al_equal(hn, "eq")) {
      const ep = xaSwMatchEqArgs(head(args), nth(1n, args), pnames, mod);
      return xaSwBrLoop(rem, pnames, ctx, allowbig, xaSwEmitEq(head(ep), tail(ep), wanttrue, lbl, mod));
    } else {
      const cc = xaSwFxcmpCc(hn);
      const fp = xaSwMatchFxArgs(head(args), nth(1n, args), pnames, ctx, allowbig);
      return xaSwBrLoop(rem, pnames, ctx, allowbig, xaSwEmitFxcmp(head(fp), tail(fp), cc, wanttrue, lbl, mod));
    }
  }
}

/** Worklist emitter lowering validated shrink-wrap test expressions into conditional branches without clobbering arg regs. */
export function xaSwBrLoop(stk: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return mod;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    if (al_eq(head(it), sym("lbl"))) {
      return xaSwBrLoop(rem, pnames, ctx, allowbig, xaEmit(mod, label(nth(1n, it))));
    } else {
      const expr = nth(1n, it);
      const wanttrue = nth(2n, it);
      const lbl = nth(3n, it);
      if ((expr === null)) {
        const m1 = ((wanttrue === null) ? xaEmit(mod, jmp(lbl)) : mod);
        return xaSwBrLoop(rem, pnames, ctx, allowbig, m1);
      } else if (numberp(expr)) {
        const m1 = (al_truthy(wanttrue) ? xaEmit(mod, jmp(lbl)) : mod);
        return xaSwBrLoop(rem, pnames, ctx, allowbig, m1);
      } else if (symbolp(expr)) {
        const nm = String(expr);
        const pidx = xaPnamesFindIdx(nm, pnames, 0n);
        if ((al_bool((pidx === null)) === null)) {
          return xaEmit(
            mod,
            cmpRi(xaArgReg(pidx), 7n),
            jcc((al_truthy(wanttrue) ? "ne" : "e"), lbl),
            xaSwBrLoop(rem, pnames, ctx, allowbig)
          );
        } else {
          const truthy = al_equal(nm, "t");
          const m1 = (al_equal(truthy, wanttrue) ? xaEmit(mod, jmp(lbl)) : mod);
          return xaSwBrLoop(rem, pnames, ctx, allowbig, m1);
        }
      } else {
        return xaSwEmitBrHead(expr, wanttrue, lbl, rem, pnames, ctx, allowbig, mod);
      }
    }
  }
}

/** Lower a shrink-wrap decision tree into frameless fast-return `ret` paths and jumps to the heavy prologue label `lheavy`. */
export function xaSwPlanLoop(stk: unknown, lheavy: unknown, pnames: unknown, ctx: unknown, allowbig: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return mod;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    if (al_eq(head(it), sym("lbl"))) {
      return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(mod, label(nth(1n, it))));
    } else {
      const p = nth(1n, it);
      if ((p === null)) {
        return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(mod, jmp(lheavy)));
      } else if (al_eq(head(p), sym("leaf"))) {
        const m1 = xaSwEmitValInto(nth(1n, p), 0n, mod);
        return xaSwPlanLoop(rem, lheavy, pnames, ctx, allowbig, xaEmit(m1, ret()));
      } else {
        const tst = nth(1n, p);
        const tp = nth(2n, p);
        const ep = nth(3n, p);
        if ((tp === null)) {
          const m1 = xaSwBrLoop([[sym("br"), tst, true, lheavy]], pnames, ctx, allowbig, mod);
          return xaSwPlanLoop(cons([sym("plan"), ep], rem), lheavy, pnames, ctx, allowbig, m1);
        } else if ((ep === null)) {
          const m1 = xaSwBrLoop([[sym("br"), tst, null, lheavy]], pnames, ctx, allowbig, mod);
          return xaSwPlanLoop(cons([sym("plan"), tp], rem), lheavy, pnames, ctx, allowbig, m1);
        } else {
          const lp = xaCmodLabel(".Lswe", mod);
          const lels = head(lp);
          const m1 = xaSwBrLoop([[sym("br"), tst, null, lels]], pnames, ctx, allowbig, tail(lp));
          const s1 = cons([sym("plan"), tp], cons([sym("lbl"), lels], cons([sym("plan"), ep], rem)));
          return xaSwPlanLoop(s1, lheavy, pnames, ctx, allowbig, m1);
        }
      }
    }
  }
}

/** Attempt `-O2` shrink-wrapping on a function body, returning `(lheavy . swmod)` when a frameless fast path is emitted. */
export function xaMaybeEmitShrinkwrap(compbody: unknown, pnames: unknown, ctx0: unknown, allowbig: unknown, mod: unknown): unknown {
  const plan = xaSwAnalyze(compbody, pnames, ctx0, allowbig, mod);
  if ((plan === null)) {
    return null;
  } else {
    const swmod0 = xaCmodUpd(mod, _code, null, _cold, null);
    const lp = xaCmodLabel(".LswH", swmod0);
    const lheavy = head(lp);
    const swmod1 = xaSwPlanLoop([[sym("plan"), plan]], lheavy, pnames, ctx0, allowbig, tail(lp));
    return cons(lheavy, swmod1);
  }
}

/** Compile a full non-leaf function: LICM preheader, body + cold paths, `$u` entry, shrink-wrap prefix, prologue, and entry guards. */
export function xaCompileFnBody(flbl: unknown, fname: unknown, bodylbl: unknown, params: unknown, body: unknown, islam: unknown, boxed: unknown, cset: unknown, mset: unknown, env1: unknown, parlocs: unknown, nextslot: unknown, freeregs: unknown, mod: unknown): unknown {
  const pnames = xaParamNamesList(params, null);
  const origbody = xaOrigFnBody(fname, body, mod);
  const allowbig = xaBodyIsRawI64CtorP(fname, origbody, mod);
  const pfix = xaSeedParamFix(fname, pnames, mset, allowbig, mod);
  const rg = xaFnRetGuardType(fname, params, body, origbody, mset, allowbig, mod);
  const ctx00 = makeXaFnctx(
    fname,
    bodylbl,
    env1,
    parlocs,
    nextslot,
    nextslot,
    boxed,
    cset,
    pnames,
    mset,
    null,
    freeregs,
    0n,
    pfix
  );
  const ctx0 = xaSeedO2BceFacts(fname, ctx00, mod);
  const savedcode = xaCmodXcmcode(mod);
  const savedcold = xaCmodXcmcold(mod);
  const bo2 = xaO2RetguardO2val(rg, mod);
  const bmod0 = xaCmodUpd(mod, _code, null, _cold, null, _o2, bo2);
  const lr = xaMaybeLicmFn(body, bodylbl, pnames, mset, boxed, ctx0, bmod0);
  const compbody = head(lr);
  const ctx_in = nth(1n, lr);
  const licmcode = nth(2n, lr);
  const licmcold = nth(3n, lr);
  const bmod_in = nth(4n, lr);
  const rb = xaCgTightTcoSeq(compbody, true, ctx_in, bmod_in);
  const ctxf = head(rb);
  const bmod1 = tail(rb);
  const bodycode = reverse(xaCmodXcmcode(bmod1));
  const coldcode = reverse(xaCmodXcmcold(bmod1));
  const nslots = (3n + xaFnctxXfcmaxslot(ctxf));
  const arity = xaListLen(params);
  const profraw = xaProfRawBytes(fname, bmod1);
  const ptypes = xaTypFnParams(fname, bmod1);
  const hasu = xaFnEmitUEntryP(ptypes, arity, islam, bmod1);
  const cansw = (
    al_truthy(xaCmodO2P(bmod1))
      ? (
        al_bool((xaCmodXcmprof(bmod1) === null)) &&
        (
          al_bool((xaCmodSandboxP(bmod1) === null)) &&
          (
            al_bool((xaTraceActiveP(bmod1) === null)) &&
            (
              al_bool((islam === null)) &&
              (
                al_bool((boxed === null)) &&
                (
                  al_bool((cset === null)) &&
                  (
                    al_bool((xaParlocsHasKind3P(parlocs) === null)) &&
                    (al_bool((rg === null)) && al_bool((arity <= 6n)))
                  )
                )
              )
            )
          )
        )
      )
      : null
  );
  const swres = (al_truthy(cansw) ? xaMaybeEmitShrinkwrap(compbody, pnames, ctx0, allowbig, bmod1) : null);
  const bmod2 = ((swres === null) ? bmod1 : tail(swres));
  const buf = xaAsm(savedcode, label(flbl));
  const buf_2 = (
    al_truthy(hasu)
      ? xaAsm(xaEmitParamGuardsPass(ptypes, 0n, flbl, allowbig, bmod2, buf, arity), label((flbl + "$u")))
      : buf
  );
  const buf_3 = (
    (swres === null)
      ? buf_2
      : xaAsm(xaRevPrepend(reverse(xaCmodXcmcode(bmod2)), buf_2), label(head(swres)))
  );
  const isnoalloc = (
    al_truthy(xaCmodO2P(bmod2))
      ? (
        (xaCmodXcmprof(bmod2) === null)
          ? (
            (xaCmodSandboxP(bmod2) === null)
              ? (
                (islam === null)
                  ? (
                    (boxed === null)
                      ? (
                        (cset === null)
                          ? (
                            (xaParlocsHasKind3P(parlocs) === null)
                              ? (
                                (!(al_truthy(xaTraceMatchesP(xaCmodTraceFn(bmod2), fname))))
                                  ? xaO2FnNoallocP(fname, bmod2)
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
  const pfx = xaEmitPrologueStackGuard(bmod2, null);
  const pfx_2 = xaEmitLamCloSave(islam, pfx);
  const pfx_3 = (
    al_truthy(hasu)
      ? xaEmitParamEntry(parlocs, 0n, pfx_2)
      : xaEmitParamEntryTyped(parlocs, ptypes, 0n, flbl, allowbig, bmod2, pfx_2)
  );
  const pfx_4 = xaEmitResetExtra(arity, pfx_3);
  const pfx_5 = xaEmitProfEntry(fname, bmod2, pfx_4);
  const pfx_6 = xaRevPrepend(licmcode, pfx_5);
  const pfx_7 = xaEmitOptLabel(bodylbl, pfx_6);
  const pfx_8 = xaEmitSandboxFuel(bmod2, pfx_7);
  const chunks = [reverse(pfx_8), bodycode, coldcode, licmcold];
  const dyn = (
    (al_truthy(isnoalloc) || (!al_truthy(xaCmodO2P(bmod2))))
      ? null
      : xaGcdRun(
        chunks,
        nslots,
        3n,
        xaCmodXcmdata(bmod2),
        xaCmodXcmdata(mod),
        new Map(),
        al_wrap((al_len(head(chunks)) + al_len(bodycode)))
      )
  );
  const buf_4 = (al_truthy(isnoalloc) ? xaRtProNoalloc(nslots, buf_3) : ((dyn === null) ? xaRtProWith(nslots, profraw, xaEmitSandboxStackchk(bmod2, nslots, buf_3)) : xaRtProDyn(nslots, profraw, nth(2n, dyn), head(dyn), xaEmitSandboxStackchk(bmod2, nslots, buf_3))));
  const buf_5 = (
    (dyn === null)
      ? xaGcdPushChunks(chunks, buf_4)
      : xaGcdRewrite(head(chunks), tail(chunks), 0n, nth(1n, dyn), buf_4)
  );
  return xaCmodUpd(bmod2, _code, buf_5, _cold, savedcold, _o2, xaCmodXcmo2(mod));
}

/**
 * Emit the counted-frame prologue of xa-gcd-run: push rbp, the initial count (3 = rbx/r14/r15 in running mode, the
 * largest needed count in static mode) and rbx/r14/r15, then reserve the other GC slots and raw scratch without
 * nil-filling them, nil-filling only the slots in INITMASK.
 */
export function xaRtProDyn(nslots: unknown, rawb: unknown, count: unknown, initmask: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, push(5n));
  const buf_2 = xaAsm(buf, movRr(5n, 4n));
  const buf_3 = xaAsm(buf_2, pushI(count));
  const buf_4 = xaAsm(buf_3, push(3n));
  const buf_5 = xaAsm(buf_4, push(14n));
  const buf_6 = xaAsm(buf_5, push(15n));
  const sub = ((8n * (nslots - 3n)) + rawb);
  const buf_7 = ((sub > 0n) ? xaAsm(buf_6, subRi(4n, sub)) : buf_6);
  return xaGcdEmitFills(initmask, 0n, buf_7);
}

/** Reserve 8 raw stack bytes for the entry RDTSC timestamp when profiling a named function. */
export function xaProfRawBytes(fname: unknown, mod: unknown): unknown {
  if ((al_truthy(xaCmodXcmprof(mod)) && (al_len(fname) > 0n))) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Store a lambda's incoming closure pointer (`r10`) into frame slot 0 (`[rbp-40]`) at lambda entry. */
export function xaEmitLamCloSave(islam: unknown, acc: unknown): unknown {
  if ((islam === null)) {
    return acc;
  } else {
    return xaAsm(acc, movMr(5n, -40n, 10n));
  }
}

/** Emit a 16-byte-aligned label when non-empty (used for self-TCO loop headers). */
export function xaEmitOptLabel(lbl: unknown, acc: unknown): unknown {
  if (al_equal(al_len(lbl), 0n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, align16());
    return xaAsm(buf, label(lbl));
  }
}

/** Convert a 0..15 nibble to its lowercase hexadecimal character for JSON string escaping. */
export function xaHexDigit(d: unknown): unknown {
  return al_sub("0123456789abcdef", d, (d + 1n));
}

/** Format a control character code (`< 32`) as a JSON `\u00xx` escape sequence. */
export function xaJsonU00(c: unknown): unknown {
  const hi = al_div(c, 16n);
  const lo = al_mod(c, 16n);
  return ("\\u00" + (xaHexDigit(hi) + xaHexDigit(lo)));
}

/** Iteratively escape quotes, backslashes, and control characters for `--trace` JSON output. */
export function xaJsonEscLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaJoinRev(acc);
  } else {
    const c = al_at(s, i);
    const p = (al_equal(c, 34n) ? "\\\"" : (al_equal(c, 92n) ? "\\\\" : (al_equal(c, 10n) ? "\\n" : (al_equal(c, 13n) ? "\\r" : (al_equal(c, 9n) ? "\\t" : ((c < 32n) ? xaJsonU00(c) : al_sub(s, i, (i + 1n))))))));
    return xaJsonEscLoop(s, (i + 1n), n, cons(p, acc));
  }
}

/** Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`). */
export function xaJsonEscStr(s: unknown): unknown {
  return xaStdJxLoop(s, 0n, al_len(s), null);
}

/** Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names. */
export function xaTraceFreshParams(params: unknown, idx: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaTraceFreshParams(tail(params), (idx + 1n), cons(stringToSymbol(("__xa_tr_p" + String(idx))), acc));
  }
}

/** Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body. */
export function xaTraceParamBnds(params: unknown, tparams: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaTraceParamBnds(tail(params), tail(tparams), cons([head(params), head(tparams)], acc));
  }
}

/**
 * Reuse AIR's return-arity analysis on the uninstrumented functions. A
 * dynamic tail call reserves all result slots so its caller can still bind
 * any of the values, including the nils supplied for unavailable slots.
 */
export function xaTraceRetcntDefs(names: unknown, funs: unknown, declarations: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const fn = xaSbGetVal(name, funs);
    const body = nth(3n, fn);
    const externP = al_bool((body === null));
    const params = xaParamNamesList(nth(2n, fn), null);
    const scalarP = al_equal(xaSbGetVal(name, declarations), 1n);
    const arity = ((al_truthy(externP) && (!al_truthy(scalarP))) ? -1n : 1n);
    const item = [name, null, arity, 0n, body, null, null, null, (al_truthy(externP) ? externP : scalarP), params];
    return xaTraceRetcntDefs(tail(names), funs, declarations, cons(item, acc));
  }
}

/** Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns. */
export function xaTraceRetcounts(mod: unknown): unknown {
  const funs = xaCmodXcmfuns(mod);
  const declarations = xaNthSafe(5n, xaCmodCflags(mod));
  const defs = xaTraceRetcntDefs(((funs === null) ? null : mapKeys(funs)), funs, declarations, null);
  const seed = xaAirLFnsigsToRetmapDefs(defs, new Map());
  return xaAirLRetcntFpLoop(defs, seed, al_wrap((xaListLen(defs) + 2n)));
}

/** Test whether a compiler runtime flag consumes the following argv element as its value. */
export function xaCliValFlagP(a: unknown): unknown {
  return xaStrIn(
    a,
    "--call",
    "--args",
    "--arg",
    "--int-arg",
    "--file-arg",
    "--file-arg2",
    "--aln-file-arg",
    "--aln-manifest",
    "--out",
    "--out-elf",
    "--out-elf-hex",
    "--out-elf-raw",
    "--jit-aln",
    "--gc-size",
    "--gc-thresh",
    "-s",
    "--bench",
    "--repl-init",
    "--repl-step",
    "--repl-reply",
    "--turn-sep",
    "--script-file"
  );
}

/** Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags. */
export function xaCliNoTypecheckLoop(argv: unknown): unknown {
  if ((pairp(argv) === null)) {
    return null;
  } else {
    const a = head(argv);
    if (al_equal(a, "--")) {
      return null;
    } else if (al_equal(a, "--no-typecheck")) {
      return true;
    } else if (al_truthy(xaCliValFlagP(a))) {
      const rest = tail(argv);
      if (pairp(rest)) {
        return xaCliNoTypecheckLoop(tail(rest));
      } else {
        return null;
      }
    } else {
      return xaCliNoTypecheckLoop(tail(argv));
    }
  }
}

/** Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1). */
/** @caps !io */
export function xaCliNoTypecheckDirectP(): unknown {
  const av = sysArgv();
  if (pairp(av)) {
    return xaCliNoTypecheckLoop(tail(av));
  } else {
    return null;
  }
}

/** Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent. */
/** @caps (!io !try) */
export function xaCliNoTypecheckP(): unknown {
  const r = xaTry(
    (() => {
      return sysArgv();
    })
  );
  if ((al_eq(al_vec_ref(r, 0n), sym("ok")) && pairp(al_vec_ref(r, 1n)))) {
    return xaCliNoTypecheckLoop(tail(al_vec_ref(r, 1n)));
  } else {
    return null;
  }
}

/** Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags. */
export function xaCliStrictTypesLoop(argv: unknown): unknown {
  if ((pairp(argv) === null)) {
    return null;
  } else {
    const a = head(argv);
    if (al_equal(a, "--")) {
      return null;
    } else if (al_equal(a, "--strict-types")) {
      return true;
    } else if (al_truthy(xaCliValFlagP(a))) {
      const rest = tail(argv);
      if (pairp(rest)) {
        return xaCliStrictTypesLoop(tail(rest));
      } else {
        return null;
      }
    } else {
      return xaCliStrictTypesLoop(tail(argv));
    }
  }
}

/** Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1). */
/** @caps !io */
export function xaCliStrictTypesDirectP(): unknown {
  const av = sysArgv();
  if (pairp(av)) {
    return xaCliStrictTypesLoop(tail(av));
  } else {
    return null;
  }
}

/** Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent. */
/** @caps (!io !try) */
export function xaCliStrictTypesP(): unknown {
  const r = xaTry(
    (() => {
      return sysArgv();
    })
  );
  if ((al_eq(al_vec_ref(r, 0n), sym("ok")) && pairp(al_vec_ref(r, 1n)))) {
    return xaCliStrictTypesLoop(tail(al_vec_ref(r, 1n)));
  } else {
    return null;
  }
}

/** Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5 and slot 7 (`pend`). */
export function xaCflagsWithTc(cflags: unknown, noTc: unknown, strictTc: unknown): unknown {
  const pend = xaNthSafe(7n, cflags);
  if (((noTc === null) && (strictTc === null))) {
    return cflags;
  } else if ((strictTc === null)) {
    if ((pend === null)) {
      return [
        xaNthSafe(0n, cflags),
        xaNthSafe(1n, cflags),
        xaNthSafe(2n, cflags),
        xaNthSafe(3n, cflags),
        xaNthSafe(4n, cflags),
        xaNthSafe(5n, cflags),
        true
      ];
    } else {
      return [
        xaNthSafe(0n, cflags),
        xaNthSafe(1n, cflags),
        xaNthSafe(2n, cflags),
        xaNthSafe(3n, cflags),
        xaNthSafe(4n, cflags),
        xaNthSafe(5n, cflags),
        true,
        pend
      ];
    }
  } else {
    return [
      xaNthSafe(0n, cflags),
      xaNthSafe(1n, cflags),
      xaNthSafe(2n, cflags),
      xaNthSafe(3n, cflags),
      xaNthSafe(4n, cflags),
      xaNthSafe(5n, cflags),
      al_bool((!(noTc === null))),
      pend,
      true
    ];
  }
}

/** Return `cflags` with slot 6 (`no-tc`) set to `t` when `no-tc` is truthy, preserving slots 0..5, slot 7 (`pend`), and slot 8 (`strict-tc`). */
export function xaCflagsWithNoTc(cflags: unknown, noTc: unknown): unknown {
  if ((noTc === null)) {
    return cflags;
  } else {
    return xaCflagsWithTc(cflags, true, xaNthSafe(8n, cflags));
  }
}

/** Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`). */
export function xaCmodNoTypecheckP(mod: unknown): unknown {
  return al_bool((!(xaNthSafe(6n, xaCmodCflags(mod)) === null)));
}

/** Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set). */
export function xaCmodStrictTypesP(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  return (al_bool((xaNthSafe(6n, cf) === null)) && al_bool((!(xaNthSafe(8n, cf) === null))));
}

/** Compute and cache per-function return-value counts in `cflags` once when `--trace` is active. */
export function xaTraceCacheRetcounts(mod: unknown): unknown {
  if ((xaCmodTraceFn(mod) === null)) {
    return mod;
  } else {
    const cf = xaCmodCflags(mod);
    return xaCmodSetCflags(
      mod,
      xaCflagsWithTc([
        nth(0n, cf),
        nth(1n, cf),
        nth(2n, cf),
        nth(3n, cf),
        xaTraceRetcounts(mod),
        xaNthSafe(5n, cf),
        null,
        xaNthSafe(7n, cf)
      ], xaNthSafe(6n, cf), xaNthSafe(8n, cf))
    );
  }
}

/** Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity). */
export function xaTraceRetcnt(name: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  if (al_equal(xaCmodDeclaredRetcnt(name, mod), 1n)) {
    return 1n;
  } else {
    const cached = xaNthSafe(4n, xaCmodCflags(mod));
    const counts = ((cached === null) ? xaTraceRetcounts(mod) : cached);
    return xaAirLRetcntCapacity(xaAirLInferFnRetcnt(body, xaParamNamesList(params, null), counts));
  }
}

/** Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function. */
export function xaTraceResultNames(n: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    return xaTraceResultNames(n, al_wrap((idx + 1n)), cons(stringToSymbol(("__xa_tr_r" + String(idx))), acc));
  }
}

/** Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns. */
export function xaWrapTraceBody(fname: unknown, params: unknown, tparams: unknown, body: unknown, retcnt: unknown): unknown {
  const pbnds = xaTraceParamBnds(params, tparams, null);
  const bodyExpr = ((pbnds === null) ? ((body === null) ? null : ((tail(body) === null) ? head(body) : cons(sym("let"), cons(null, body)))) : ((body === null) ? [sym("let"), pbnds, null] : cons(sym("let"), cons(pbnds, body))));
  const efn = xaJsonEscStr(fname);
  const results = xaTraceResultNames(retcnt, 0n, null);
  const primary = head(results);
  const emit = [
    sym("print-err"),
    [
      sym("cat"),
      ("TRACE {\"fn\":\"" + (efn + "\",\"args\":")),
      [
        sym("cat"),
        sym("__xa_tr_args"),
        [
          sym("cat"),
          ",\"ret\":",
          [
            sym("cat"),
            [sym("xa-std-json-str"), [sym("format-sexp"), primary]],
            [
              sym("cat"),
              ",\"ns\":",
              [sym("cat"), [sym("str"), [sym("-"), [sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
            ]
          ]
        ]
      ]
    ]
  ];
  const resultExpr = (
    (retcnt === 1n)
      ? [sym("let"), [[primary, bodyExpr]], emit, primary]
      : [sym("mv-let"), results, bodyExpr, emit, cons(sym("values"), results)]
  );
  return [
    [
      sym("let"),
      [[sym("__xa_tr_args"), [sym("xa-std-json-str"), [sym("format-sexp"), cons(sym("list"), tparams)]]]],
      [sym("let"), [[sym("__xa_tr_t0"), [sym("sys-time-ns")]]], resultExpr]
    ]
  ];
}

/** Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter. */
export function xaMaybeTraceFn(fname: unknown, params: unknown, body: unknown, mod: unknown): unknown {
  if (al_truthy(xaTraceMatchesP(xaCmodTraceFn(mod), fname))) {
    const tparams = xaTraceFreshParams(params, 0n, null);
    const retcnt = xaTraceRetcnt(fname, params, body, mod);
    return cons(tparams, xaWrapTraceBody(fname, params, tparams, body, retcnt));
  } else {
    return cons(params, body);
  }
}

/** Compile every top-level function and its immediate lifted lambdas in module order into the module's IR buffer. */
export function xaCompileDefunsLoop(names: unknown, mod: unknown): unknown {
  if ((names === null)) {
    return mod;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const tr = xaMaybeTraceFn(fname, params, body, mod);
    const __th_1 = mod;
    const __th_2 = xaCompileFnCommon(flbl, fname, head(tr), tail(tr), null, null, __th_1);
    const __th_3 = xaCompileLambdasLoop(__th_2);
    return xaCompileDefunsLoop(tail(names), __th_3);
  }
}

/** Drain and compile all lifted lambda bodies (including nested lambdas discovered during lambda compilation) until empty. */
export function xaCompileLambdasLoop(mod: unknown): unknown {
  const lams = xaCmodXcmlams(mod);
  if ((lams === null)) {
    return mod;
  } else {
    const __th_1 = xaCmodUpd(mod, _lams, null);
    const __th_2 = xaCompileLamBatch(reverse(lams), __th_1);
    return xaCompileLambdasLoop(__th_2);
  }
}

/** Compile one batch of lifted `(lid params body fspecs)` lambda records into `xlam_*` functions. */
export function xaCompileLamBatch(lams: unknown, mod: unknown): unknown {
  if ((lams === null)) {
    return mod;
  } else {
    const lr = head(lams);
    const lid = head(lr);
    const ps = nth(1n, lr);
    const body = nth(2n, lr);
    const fspecs = nth(3n, lr);
    const llbl = xaObjSym("xlam_", lid, mod);
    const mod2 = xaCompileFnCommon(llbl, "", ps, body, fspecs, true, mod);
    return xaCompileLamBatch(tail(lams), mod2);
  }
}

/** Emit a fixed runtime-hook trampoline (`xfn___xa_*`) jumping to the stdlib implementation or `rt_err_type` if shaken out. */
export function xaEmitHookAlias(hlbl: unknown, fname: unknown, mod: unknown): unknown {
  if (al_truthy(xaStrInListP(fname, xaCmodXcmfunord(mod)))) {
    const hit = xaSbGet(fname, xaCmodXcmfuns(mod));
    const fid = head(tail(hit));
    const flbl = xaFnLblOf(fid, fname, mod);
    const m1 = xaEmit(mod, label(hlbl));
    return xaEmit(m1, jmp(flbl));
  } else {
    const m1 = xaEmit(mod, label(hlbl));
    return xaEmit(m1, jmp("rt_err_type"));
  }
}

/** Emit all fixed runtime-to-stdlib bridge hooks (`parse-lisp`, `format-sexp`, `format-program`, `sort-keys`, `f64-parse`). */
export function xaEmitStdlibHooksIn(mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaEmitHookAlias("xfn___xa_parse_lisp", "xa-std-parse-lisp", __th_1);
  const __th_3 = xaEmitHookAlias("xfn___xa_format_sexp", "xa-std-format-sexp", __th_2);
  const __th_4 = xaEmitHookAlias("xfn___xa_format_program", "xa-std-format-program", __th_3);
  const __th_5 = xaEmitHookAlias("xfn___xa_sort_keys", "xa-std-sort-keys", __th_4);
  return xaEmitHookAlias("xfn___xa_f64_parse", "xa-std-f64-parse", __th_5);
}

/** Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes. */
export function xaObjSym(pfx: unknown, id: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return (pfx + String(id));
  } else {
    return xaCat3(op, pfx, String(id));
  }
}

/** Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit. */
export function xaIsLocalFnP(fname: unknown, mod: unknown): unknown {
  const hit = xaSbGet(fname, xaCmodXcmlocals(mod));
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/** Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode. */
export function xaFnLblOf(fid: unknown, fname: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return ("xfn_" + String(fid));
  } else if (al_truthy(xaIsLocalFnP(fname, mod))) {
    return xaCat3(op, "xfn:", fname);
  } else {
    return ("xfn:" + fname);
  }
}

/** Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode. */
export function xaCloLblOf(fid: unknown, fname: unknown, mod: unknown): unknown {
  const op = xaCmodXcmobjpfx(mod);
  if (al_equal(al_len(op), 0n)) {
    return ("xclo_" + String(fid));
  } else if (al_truthy(xaIsLocalFnP(fname, mod))) {
    return xaCat3(op, "xclo:", fname);
  } else {
    return ("xclo:" + fname);
  }
}

/** Reserve one stack spill slot in the function context and advance the high-water max-slot watermark. */
export function xaCtxAllocSlot(ctx: unknown): unknown {
  const s = xaFnctxXfcslot(ctx);
  const ns = (s + 1n);
  const mx = xaMax2(xaFnctxXfcmaxslot(ctx), ns);
  const nctx = xaFnctxUpd(ctx, _slot, ns, _maxslot, mx);
  return cons(s, nctx);
}

/** Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark. */
export function xaCtxAllocSlots(cnt: unknown, ctx: unknown): unknown {
  const s = xaFnctxXfcslot(ctx);
  const ns = (s + cnt);
  const mx = xaMax2(xaFnctxXfcmaxslot(ctx), ns);
  const nctx = xaFnctxUpd(ctx, _slot, ns, _maxslot, mx);
  return cons(s, nctx);
}

/** Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark. */
export function xaCtxRestoreSlot(saved: unknown, ctx: unknown): unknown {
  return xaFnctxUpd(ctx, _slot, saved);
}

/** Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load. */
export function xaCgIntInto(n: unknown, reg: unknown, mod: unknown): unknown {
  if (al_truthy(xaFixnumFits(n))) {
    return xaCgIntFixInto(n, reg, mod);
  } else {
    const pair = xaCmodInternBig(String(n), mod);
    const bid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xbig_", bid, mod2);
    return xaEmit(mod2, movRrip(reg, lbl));
  }
}

/** Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register. */
export function xaCgIntFixInto(n: unknown, reg: unknown, mod: unknown): unknown {
  const n8 = (n * 8n);
  return xaEmit(mod, movRi(reg, n8));
}

/** Materialize an integer literal into the primary result register rax. */
export function xaCgInt(n: unknown, mod: unknown): unknown {
  return xaCgIntInto(n, 0n, mod);
}

/** Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer. */
export function xaCgStrInto(s: unknown, reg: unknown, mod: unknown): unknown {
  if (al_equal(al_len(s), 0n)) {
    return xaEmit(mod, movRrip(reg, "rt_val_empty_str"));
  } else {
    const pair = xaCmodInternStr(s, mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xstr_", sid, mod2);
    const mod3 = xaEmit(mod2, leaRip(reg, lbl));
    return xaEmit(mod3, addRi(reg, 2n));
  }
}

/** Materialize a string literal into rax. */
export function xaCgStr(s: unknown, mod: unknown): unknown {
  return xaCgStrInto(s, 0n, mod);
}

/** Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t. */
export function xaCgSymLitInto(sname: unknown, reg: unknown, mod: unknown): unknown {
  const low = stringDowncase(sname);
  if (al_equal(low, "t")) {
    return xaEmit(mod, movRrip(reg, "rt_val_t"));
  } else {
    const pair = xaCmodInternSym(low, mod);
    const sid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xsym_", sid, mod2);
    return xaEmit(mod2, movRrip(reg, lbl));
  }
}

/** Materialize a symbol literal into rax. */
export function xaCgSymLit(sname: unknown, mod: unknown): unknown {
  return xaCgSymLitInto(sname, 0n, mod);
}

/** Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`. */
export function xaInitSymsBuf(symord: unknown, objpfx: unknown, buf: unknown): unknown {
  if ((symord === null)) {
    return buf;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const idstr = String(sid);
    const slbl = ((al_len(objpfx) === 0n) ? ("xsym_" + idstr) : xaCat3(objpfx, "xsym_", idstr));
    const nlbl = ((al_len(objpfx) === 0n) ? ("xsymn_" + idstr) : xaCat3(objpfx, "xsymn_", idstr));
    const b1 = xaAsm(buf, leaRip(7n, nlbl), movRi(6n, al_len(nm)), call("rt_intern_buf"), movRipr(slbl, 0n));
    return xaInitSymsBuf(tail(symord), objpfx, b1);
  }
}

/** Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`. */
export function xaInitBigsBuf(bigord: unknown, objpfx: unknown, buf: unknown): unknown {
  if ((bigord === null)) {
    return buf;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const idstr = String(bid);
    const blbl = ((al_len(objpfx) === 0n) ? ("xbig_" + idstr) : xaCat3(objpfx, "xbig_", idstr));
    const nlbl = ((al_len(objpfx) === 0n) ? ("xbign_" + idstr) : xaCat3(objpfx, "xbign_", idstr));
    const b1 = xaAsm(buf, leaRip(7n, nlbl), movRi(6n, al_len(dec)), call("rt_cstr_to_num"), movRipr(blbl, 0n));
    return xaInitBigsBuf(tail(bigord), objpfx, b1);
  }
}

/** Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix. */
export function xaInitQenvLbl(pfx: unknown, id: unknown, objpfx: unknown): unknown {
  if ((al_len(objpfx) === 0n)) {
    return (pfx + String(id));
  } else {
    return xaCat3(objpfx, pfx, String(id));
  }
}

/** Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight. */
export function xaInitPreinternQelems(xs: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((xs === null)) {
    return [maxs, w, mod];
  } else {
    const r = xaInitPreinternQval(head(xs), slot, maxs, w, mod);
    return xaInitPreinternQelems(tail(xs), slot, nth(0n, r), nth(1n, r), nth(2n, r));
  }
}

/** Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order. */
export function xaInitPreinternQmap(pairs: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  return xaInitPreinternQval(pairs, slot, maxs, al_wrap((w + 2n)), mod);
}

/** Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark. */
export function xaInitPreinternQvec(elems: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((xaChkPlen(elems, 0n) < 0n)) {
    throw new Error("Malformed vector literal: improper argument list");
  } else {
    const n = xaListLen(elems);
    if ((n === 0n)) {
      return [maxs, al_wrap((w + 3n)), mod];
    } else {
      const slot1 = al_wrap((slot + n));
      const max1 = ((slot1 > maxs) ? slot1 : maxs);
      return xaInitPreinternQelems(elems, slot1, max1, al_wrap((w + 3n)), mod);
    }
  }
}

/** Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly. */
export function xaInitPreinternQlist(qv: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const slot1 = al_wrap((slot + 1n));
  const max1 = ((slot1 > maxs) ? slot1 : maxs);
  const rt = xaInitPreinternQval(tail_2, slot1, max1, al_wrap((w + 1n)), mod);
  return xaInitPreinternQelems(revs, slot1, nth(0n, rt), nth(1n, rt), nth(2n, rt));
}

/** Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR. */
export function xaInitPreinternQval(qv: unknown, slot: unknown, maxs: unknown, w: unknown, mod: unknown): unknown {
  if ((qv === null)) {
    return [maxs, al_wrap((w + 1n)), mod];
  } else if (numberp(qv)) {
    return [
      maxs,
      al_wrap((w + 1n)),
      (al_truthy(xaFixnumFits(qv)) ? mod : tail(xaCmodInternBig(String(qv), mod)))
    ];
  } else if (stringp(qv)) {
    return [maxs, al_wrap((w + 1n)), ((al_len(qv) === 0n) ? mod : tail(xaCmodInternStr(qv, mod)))];
  } else if (symbolp(qv)) {
    const low = stringDowncase(String(qv));
    return [maxs, al_wrap((w + 1n)), (al_equal(low, "t") ? mod : tail(xaCmodInternSym(low, mod)))];
  } else if (f64p(qv)) {
    const fs = f64ToStr(qv);
    return [maxs, al_wrap((w + 2n)), ((al_len(fs) === 0n) ? mod : tail(xaCmodInternStr(fs, mod)))];
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_vec_lit"))) {
    return xaInitPreinternQvec(tail(qv), slot, maxs, w, mod);
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_map_lit"))) {
    return xaInitPreinternQmap(tail(qv), slot, maxs, w, mod);
  } else {
    return xaInitPreinternQlist(qv, slot, maxs, w, mod);
  }
}

/** Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`. */
export function xaInitPreinternQuotes(quos: unknown, slot: unknown, maxs: unknown, totw: unknown, wacc: unknown, mod: unknown): unknown {
  if ((quos === null)) {
    return [maxs, totw, reverse(wacc), mod];
  } else {
    const ent = head(quos);
    const r = xaInitPreinternQval(tail(ent), slot, maxs, 0n, mod);
    const nmax = nth(0n, r);
    const qw = nth(1n, r);
    const nmod = nth(2n, r);
    return xaInitPreinternQuotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod);
  }
}

/** Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitStrBuf(s: unknown, reg: unknown, qenv: unknown, acc: unknown): unknown {
  if ((al_len(s) === 0n)) {
    return cons([16n, reg, "rt_val_empty_str"], acc);
  } else {
    const lbl = xaInitQenvLbl("xstr_", (al_at(qenv, 1n)).get(s), al_at(qenv, 3n));
    return cons([11n, reg, 2n], cons([15n, reg, lbl], acc));
  }
}

/** Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi. */
export function xaInitQvalAtomP(qv: unknown): unknown {
  return (
    al_bool((qv === null)) ||
    ((numberp(qv) && al_bool((!f64p(qv)))) || (stringp(qv) || symbolp(qv)))
  );
}

/** Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitQmapBuf(pairs: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const a1 = xaInitEmitQvalDst(pairs, 7n, slot, qenv, acc);
  return cons([9n, "rt_b_map_from_pairs"], a1);
}

/** Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitQvecLoopBuf(elems: unknown, sl: unknown, slot1: unknown, qenv: unknown, acc: unknown): unknown {
  if ((elems === null)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaInitEmitQvalDst(head(elems), 0n, slot1, qenv, __th_1);
    const __th_3 = cons([3n, 5n, xaSlotOff(sl), 0n], __th_2);
    return xaInitEmitQvecLoopBuf(tail(elems), al_wrap((sl - 1n)), slot1, qenv, __th_3);
  }
}

/** Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. */
export function xaInitEmitQvecBuf(elems: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const n = xaListLen(elems);
  if ((n === 0n)) {
    return cons([9n, "rt_b_vec"], cons([4n, 6n, 0n], cons([4n, 7n, 0n], acc)));
  } else {
    const slot1 = al_wrap((slot + n));
    const topsl = al_wrap((slot1 - 1n));
    const a1 = xaInitEmitQvecLoopBuf(elems, topsl, slot1, qenv, acc);
    return cons([9n, "rt_b_vec"], cons([14n, 6n, 5n, xaSlotOff(topsl)], cons([4n, 7n, n], a1)));
  }
}

/**
 * Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
 * steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
 */
export function xaInitEmitQlistConsBuf(revs: unknown, toff: unknown, slot1: unknown, qenv: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return acc;
  } else {
    const el = head(revs);
    if (al_truthy(xaInitQvalAtomP(el))) {
      const __th_1 = acc;
      const __th_2 = cons([1n, 6n, 0n], __th_1);
      const __th_3 = xaInitEmitQvalDst(el, 7n, slot1, qenv, __th_2);
      const __th_4 = cons([9n, "rt_b_cons"], __th_3);
      return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, __th_4);
    } else {
      const a1 = cons([3n, 5n, toff, 0n], acc);
      const a2 = xaInitEmitQvalDst(el, 7n, slot1, qenv, a1);
      const a3 = cons([9n, "rt_b_cons"], cons([2n, 6n, 5n, toff], a2));
      return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, a3);
    }
  }
}

/** Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations. */
export function xaInitEmitQlistBuf(qv: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const toff = xaSlotOff(slot);
  const slot1 = al_wrap((slot + 1n));
  const el0 = head(revs);
  if (al_truthy(xaInitQvalAtomP(el0))) {
    const __th_1 = acc;
    const __th_2 = xaInitEmitQvalDst(tail_2, 6n, slot1, qenv, __th_1);
    const __th_3 = xaInitEmitQvalDst(el0, 7n, slot1, qenv, __th_2);
    const __th_4 = cons([9n, "rt_b_cons"], __th_3);
    return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, __th_4);
  } else {
    const a1 = xaInitEmitQvalDst(tail_2, 0n, slot1, qenv, acc);
    const a2 = cons([3n, 5n, toff, 0n], a1);
    const a3 = xaInitEmitQvalDst(el0, 7n, slot1, qenv, a2);
    const a4 = cons([9n, "rt_b_cons"], cons([2n, 6n, 5n, toff], a3));
    return xaInitEmitQlistConsBuf(tail(revs), toff, slot1, qenv, a4);
  }
}

/** Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi). */
export function xaInitEmitQvalDst(qv: unknown, dst: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  if ((qv === null)) {
    return cons([4n, dst, 7n], acc);
  } else if ((numberp(qv) && (!f64p(qv)))) {
    if (al_truthy(xaFixnumFits(qv))) {
      return cons([4n, dst, (qv * 8n)], acc);
    } else {
      const lbl = xaInitQenvLbl("xbig_", (al_at(qenv, 2n)).get(String(qv)), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (stringp(qv)) {
    return xaInitEmitStrBuf(qv, dst, qenv, acc);
  } else if (symbolp(qv)) {
    const low = stringDowncase(String(qv));
    if (al_equal(low, "t")) {
      return cons([16n, dst, "rt_val_t"], acc);
    } else {
      const lbl = xaInitQenvLbl("xsym_", (al_at(qenv, 0n)).get(low), al_at(qenv, 3n));
      return cons([16n, dst, lbl], acc);
    }
  } else if (f64p(qv)) {
    const a1 = cons([9n, "rt_b_f64"], xaInitEmitStrBuf(f64ToStr(qv), 7n, qenv, acc));
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_vec_lit"))) {
    const a1 = xaInitEmitQvecBuf(tail(qv), slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_map_lit"))) {
    const a1 = xaInitEmitQmapBuf(tail(qv), slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  } else {
    const a1 = xaInitEmitQlistBuf(qv, slot, qenv, acc);
    if ((dst === 0n)) {
      return a1;
    } else {
      return cons([1n, dst, 0n], a1);
    }
  }
}

/** Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator. */
export function xaInitEmitQvalBuf(qv: unknown, slot: unknown, qenv: unknown, acc: unknown): unknown {
  return xaInitEmitQvalDst(qv, 0n, slot, qenv, acc);
}

/** Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`. */
export function xaInitParQuotesLoop(quos: unknown, slot: unknown, o2p: unknown, qenv: unknown, csst: unknown): unknown {
  if ((quos === null)) {
    return csst;
  } else {
    const ent = head(quos);
    const qid = head(ent);
    const qv = tail(ent);
    const qlbl = xaInitQenvLbl("xq_", qid, al_at(qenv, 3n));
    const a1 = xaInitEmitQvalDst(qv, 0n, slot, qenv, null);
    const a2 = cons([17n, qlbl, 0n], a1);
    const ir = reverse(a2);
    const nsst = xaStreamAddFnIrNorm(ir, head(csst), 0n, nth(1n, csst), nth(2n, csst));
    return xaInitParQuotesLoop(tail(quos), slot, o2p, qenv, nsst);
  }
}

/** `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes. */
export function xaInitParQuoteChunk(task: unknown): unknown {
  const quos = nth(0n, task);
  const slot = nth(1n, task);
  const o2p = nth(2n, task);
  const qenv = nth(3n, task);
  const csst = xaInitParQuotesLoop(quos, slot, o2p, qenv, xaStreamNew(0n, null));
  const cpos = head(csst);
  const packed = xaParPackCacc(nth(2n, csst), 0n, null, null);
  return [cpos, nth(0n, packed), nth(1n, packed), nth(2n, packed)];
}

/** Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight. */
export function xaInitSplitWquos(wquos: unknown, remk: unknown, target: unknown, cur: unknown, curw: unknown, acc: unknown): unknown {
  if ((wquos === null)) {
    return reverse(((cur === null) ? acc : cons(reverse(cur), acc)));
  } else if ((remk <= 1n)) {
    return xaInitSplitWquos(tail(wquos), 1n, target, cons(tail(head(wquos)), cur), curw, acc);
  } else {
    const it = head(wquos);
    const w = head(it);
    const ent = tail(it);
    const nw = al_wrap((curw + w));
    if (((!(cur === null)) && (nw >= target))) {
      return xaInitSplitWquos(tail(wquos), al_wrap((remk - 1n)), target, [ent], w, cons(reverse(cur), acc));
    } else {
      return xaInitSplitWquos(tail(wquos), remk, target, cons(ent, cur), nw, acc);
    }
  }
}

/** Build a vector of parallel quote-worker tasks from partitioned quote chunks. */
export function xaInitMkQtasks(chunks: unknown, slot: unknown, o2p: unknown, qenv: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaInitMkQtasks(tail(chunks), slot, o2p, qenv, cons([head(chunks), slot, o2p, qenv], acc));
  }
}

/** Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells. */
export function xaInitMergeQchunks(resVec: unknown, idx: unknown, n: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return [pos, gtbl, acc];
  } else {
    const ch = al_at(resVec, idx);
    const cpos = nth(0n, ch);
    const plen = nth(1n, ch);
    const pvec = nth(2n, ch);
    const rels = nth(3n, ch);
    const cvbase = al_wrap((vbase + pos));
    const nacc = ((plen === 0n) ? acc : cons([pvec, plen, rels, cvbase], acc));
    return xaInitMergeQchunks(resVec, al_wrap((idx + 1n)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc);
  }
}

/** Compile pre-interned weighted quotes in parallel chunks and stream their packed byte chunks onto `sst`. */
export function xaInitStreamParQuotes(wquos: unknown, totw: unknown, slot: unknown, o2p: unknown, mod: unknown, vbase: unknown, sst: unknown): unknown {
  const nw = ((totw >= 4000n) ? 8n : 4n);
  const target = (() => {
    const t0 = al_wrap(al_div(al_wrap((totw + al_wrap((nw - 1n)))), nw));
    if ((t0 < 1n)) {
      return 1n;
    } else {
      return t0;
    }
  })();
  const chunks = xaInitSplitWquos(wquos, nw, target, null, 0n, null);
  const qenv = [xaCmodXcmsyms(mod), xaCmodXcmstrs(mod), xaCmodXcmbigs(mod), xaCmodXcmobjpfx(mod)];
  const tasks = xaInitMkQtasks(chunks, slot, o2p, qenv, null);
  const resVec = pmapVec(xaInitParQuoteChunk, tasks);
  return xaInitMergeQchunks(resVec, 0n, al_len(resVec), vbase, head(sst), nth(1n, sst), nth(2n, sst));
}

/** Emit startup code interning every module symbol literal via `rt_intern_buf` into its `xsym_*` global slot. */
export function xaInitSymsLoop(symord: unknown, mod: unknown): unknown {
  if ((symord === null)) {
    return mod;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const slbl = xaObjSym("xsym_", sid, mod);
    const nlbl = xaObjSym("xsymn_", sid, mod);
    return xaEmit(
      mod,
      leaRip(7n, nlbl),
      movRi(6n, al_len(nm)),
      call("rt_intern_buf"),
      movRipr(slbl, 0n),
      xaInitSymsLoop(tail(symord))
    );
  }
}

/** Emit startup code parsing every module bignum literal via `rt_cstr_to_num` into its `xbig_*` global slot. */
export function xaInitBigsLoop(bigord: unknown, mod: unknown): unknown {
  if ((bigord === null)) {
    return mod;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const blbl = xaObjSym("xbig_", bid, mod);
    const nlbl = xaObjSym("xbign_", bid, mod);
    return xaEmit(
      mod,
      leaRip(7n, nlbl),
      movRi(6n, al_len(dec)),
      call("rt_cstr_to_num"),
      movRipr(blbl, 0n),
      xaInitBigsLoop(tail(bigord))
    );
  }
}

/**
 * Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
 * An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
 */
export function xaInitBuildQval(qv: unknown, ctx: unknown, mod: unknown): unknown {
  if ((qv === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else if (numberp(qv)) {
    return cons(ctx, xaCgInt(qv, mod));
  } else if (stringp(qv)) {
    return cons(ctx, xaCgStr(qv, mod));
  } else if (symbolp(qv)) {
    return cons(ctx, xaCgSymLit(String(qv), mod));
  } else if (f64p(qv)) {
    return cons(ctx, xaEmit(xaCgStrInto(f64ToStr(qv), 7n, mod), call("rt_b_f64")));
  } else if ((pairp(qv) === null)) {
    throw new Error(("Unsupported quoted literal value: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_vec_lit"))) {
    return xaInitBuildQvec(tail(qv), ctx, mod);
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_map_lit"))) {
    return xaInitBuildQmap(tail(qv), ctx, mod);
  } else {
    return xaInitBuildQlistSpine(qv, ctx, mod);
  }
}

/** Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`. */
export function xaInitBuildQmap(pairs: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaInitBuildQval(pairs, ctx, mod);
  const ctx1 = xaCtxRestoreSlot(saved, head(rr));
  const m1 = xaEmit(tail(rr), movRr(7n, 0n), call("rt_b_map_from_pairs"));
  return cons(ctx1, m1);
}

/** Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`. */
export function xaInitBuildQvecLoop(elems: unknown, sl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((elems === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaInitBuildQval(head(elems), ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff(sl), 0n));
    return xaInitBuildQvecLoop(tail(elems), (sl - 1n), ctx1, m1);
  }
}

/** Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`. */
export function xaInitBuildQvec(elems: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaChkPlen(elems, 0n) < 0n)) {
    throw new Error("Malformed vector literal: improper argument list");
  } else {
    const n = xaListLen(elems);
    if (al_equal(n, 0n)) {
      return xaInitBuildQvec0In(ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const sp = xaCtxAllocSlots(n, ctx);
      const base = head(sp);
      const ctx1 = tail(sp);
      const topsl = ((base + n) - 1n);
      const ev = xaInitBuildQvecLoop(elems, topsl, ctx1, mod);
      const ctx2 = xaCtxRestoreSlot(saved, head(ev));
      return cons(
        ctx2,
        xaEmit(xaEmit(tail(ev), movRi(7n, n)), leaRm(6n, 5n, xaSlotOff(topsl)), call("rt_b_vec"))
      );
    }
  }
}

/** Fast path emitting startup construction of an empty quoted vector `#()`. */
export function xaInitBuildQvec0In(ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, movRi(7n, 0n), movRi(6n, 0n), call("rt_b_vec")));
}

/** Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`. */
export function xaQpairSplit(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return cons(acc, xs);
  } else if ((symbolp(head(xs)) &&
    (al_equal(String(head(xs)), "__xa_vec_lit") || al_equal(String(head(xs)), "__xa_map_lit")))) {
    return cons(acc, xs);
  } else {
    return xaQpairSplit(tail(xs), cons(head(xs), acc));
  }
}

/** Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot. */
export function xaInitQlistConsLoop(revs: unknown, stail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((revs === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaInitBuildQval(head(revs), ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(r1));
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    const m2 = xaEmit(m1, movRm(6n, 5n, xaSlotOff(stail)));
    const m3 = xaEmit(m2, call("rt_b_cons"));
    if ((tail(revs) === null)) {
      return cons(ctx1, m3);
    } else {
      const m4 = xaEmit(m3, movMr(5n, xaSlotOff(stail), 0n));
      return xaInitQlistConsLoop(tail(revs), stail, ctx1, m4);
    }
  }
}

/** Emit iterative startup code constructing a quoted proper or dotted list without deep recursion. */
export function xaInitBuildQlistSpine(qv: unknown, ctx: unknown, mod: unknown): unknown {
  const sp = xaQpairSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const saved = xaFnctxXfcslot(ctx);
  const slp = xaCtxAllocSlot(ctx);
  const stail = head(slp);
  const ctx1 = tail(slp);
  const rt = xaInitBuildQval(tail_2, ctx1, mod);
  const ctx2 = xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), head(rt));
  const m1 = xaEmit(tail(rt), movMr(5n, xaSlotOff(stail), 0n));
  const rl = xaInitQlistConsLoop(revs, stail, ctx2, m1);
  return cons(xaCtxRestoreSlot(saved, head(rl)), tail(rl));
}

/** Emit startup code populating every `xq_*` quoted-aggregate global slot in the module. */
export function xaInitQuotesLoop(quos: unknown, ctx: unknown, mod: unknown): unknown {
  if ((quos === null)) {
    return cons(ctx, mod);
  } else {
    const ent = head(quos);
    const qid = head(ent);
    const qv = tail(ent);
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaInitBuildQval(qv, ctx, mod);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    const qlbl = xaObjSym("xq_", qid, tail(rr));
    const m1 = xaEmit(tail(rr), movRipr(qlbl, 0n));
    return xaInitQuotesLoop(tail(quos), ctx1, m1);
  }
}

/** Emit startup code executing top-level expressions in source order (with sandbox fuel checks when sandboxed). */
export function xaInitTopsLoop(tops: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tops === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const m0 = xaCgEmitSandboxFuel(mod);
    const rr = xaCgExpr(head(tops), null, ctx, m0);
    const ctx1 = xaCtxRestoreSlot(saved, head(rr));
    return xaInitTopsLoop(tail(tops), ctx1, tail(rr));
  }
}

/** Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`. */
export function xaEmitInitTopcode(topcode: unknown, allowskip: unknown, mod: unknown, buf: unknown): unknown {
  if ((topcode === null)) {
    return cons(buf, mod);
  } else if ((allowskip === null)) {
    return cons(xaRevPrepend(topcode, buf), mod);
  } else {
    const lp = xaCmodLabel(".Lst", mod);
    const skiplbl = head(lp);
    const mod2 = tail(lp);
    const b1 = cons([16n, 0n, "rt_opt_sbworker"], buf);
    const b2 = cons([10n, 0n, 0n], b1);
    const b3 = cons([5n, "ne", skiplbl], b2);
    const b4 = xaRevPrepend(topcode, b3);
    return cons(cons([0n, skiplbl], b4), mod2);
  }
}

/** Compile module initialization under `initlbl`; for XAO units, split top-level exprs into `xa_top_<objid>` so the linker freezes all units' constants first. */
export function xaCompileInitProgramAs(initlbl: unknown, mod: unknown): unknown {
  const fres = xaAnalyzeFnBodyWith(null, xaCmodXcmtops(mod));
  const boxed = head(fres);
  const cset = nth(1n, fres);
  const mset = nth(2n, fres);
  if ((al_truthy(xaCmodXcmpure(mod)) && (al_bool((boxed === null)) === null))) {
    throw new Error("Pure mode forbids captured mutable cell");
  } else {
    const initregs = [3n, 14n, 15n];
    const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, boxed, cset, null, mset, null, initregs, 0n, null);
    const savedcode = xaCmodXcmcode(mod);
    const tmod0 = xaCmodUpd(mod, _code, null, _cold, null);
    const rtop = xaInitTopsLoop(xaCmodXcmtops(tmod0), ctx0, tmod0);
    const ctx1 = head(rtop);
    const tmod1 = tail(rtop);
    const topcode = reverse(xaCmodXcmcode(tmod1));
    const topcold = reverse(xaCmodXcmcold(tmod1));
    const hasTlam = (al_equal(initlbl, "xa_init_program") && al_bool((!(xaCmodXcmlams(tmod1) === null))));
    const tmod2 = xaCmodUpd(
      tmod1,
      _code,
      (al_truthy(hasTlam) ? cons([0n, "xa_bt_top_bar"], savedcode) : savedcode),
      _cold,
      null
    );
    const tmod2b = (al_truthy(hasTlam) ? xaCmodEmitData([0n, "xa_bt_top_bar_mark"], tmod2) : tmod2);
    const tmod3 = xaCompileLambdasLoop(tmod2b);
    const savedcode2 = xaCmodXcmcode(tmod3);
    const qmod0 = xaCmodUpd(tmod3, _code, null);
    const rq = xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx1, qmod0);
    const ctx2 = head(rq);
    const qmod1 = tail(rq);
    const quocode = reverse(xaCmodXcmcode(qmod1));
    const smod0 = xaCmodUpd(qmod1, _code, null);
    const smod1 = xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0);
    const smod2 = xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1);
    const symbigcode = reverse(xaCmodXcmcode(smod2));
    const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const splitXao = (
      al_bool((xaCmodSandboxP(smod2) === null)) &&
      al_bool((!(al_equal(initlbl, "xa_init_program"))))
    );
    const buf = xaAsm(savedcode2, label(initlbl));
    const buf_2 = xaEmitSandboxStackchk(smod2, nslots, buf);
    const buf_3 = xaRtProWith(nslots, 0n, buf_2);
    const buf_4 = xaRevPrepend(symbigcode, buf_3);
    const buf_5 = xaRevPrepend(quocode, buf_4);
    if (al_truthy(splitXao)) {
      const buf1 = xaRtEpiOnto(buf_5);
      if ((topcode === null)) {
        return xaCmodUpd(smod2, _code, buf1);
      } else {
        const toplbl = ("xa_top_" + xaCmodXcmobjpfx(smod2));
        const buf2 = xaRtProWith(nslots, 0n, xaAsm(buf1, label(toplbl)));
        const tpr = xaEmitInitTopcode(topcode, true, smod2, buf2);
        const smod2b = tail(tpr);
        const buf3 = xaRevPrepend(topcold, xaRtEpiOnto(head(tpr)));
        return xaCmodUpd(smod2b, _code, buf3);
      }
    } else {
      const buf1 = (
        ((xaCmodSandboxP(smod2) === null) && al_equal(initlbl, "xa_init_program"))
          ? xaAsm(buf_5, call("rt_freeze_const_globals"))
          : buf_5
      );
      const tpr = xaEmitInitTopcode(topcode, al_bool((xaCmodSandboxP(smod2) === null)), smod2, buf1);
      const smod2b = tail(tpr);
      const buf2 = xaRevPrepend(topcold, xaRtEpiOnto(head(tpr)));
      return xaCmodUpd(smod2b, _code, buf2);
    }
  }
}

/** Compile the standard standalone program entry initializer `xa_init_program`. */
export function xaCompileInitProgram(mod: unknown): unknown {
  return xaCompileInitProgramAs("xa_init_program", mod);
}

/** Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee. */
export function xaEmitDataGlobs(globord: unknown, mod: unknown, acc: unknown): unknown {
  if ((globord === null)) {
    return acc;
  } else {
    throw new Error(("Pure error: mutable globals are not supported: " + tail(head(globord))));
  }
}

/** Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals. */
export function xaEmitDataBigslots(bigord: unknown, mod: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const bid = head(head(bigord));
    const lbl = xaObjSym("xbig_", bid, mod);
    return xaAsm(acc, label(lbl), quadData(0n), xaEmitDataBigslots(tail(bigord), mod));
  }
}

/** Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates. */
export function xaEmitDataQuoslots(quos: unknown, mod: unknown, acc: unknown): unknown {
  if ((quos === null)) {
    return acc;
  } else {
    const qid = head(head(quos));
    const lbl = xaObjSym("xq_", qid, mod);
    return xaAsm(acc, label(lbl), quadData(7n), xaEmitDataQuoslots(tail(quos), mod));
  }
}

/** Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols. */
export function xaEmitDataSymslots(symord: unknown, mod: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const slbl = xaObjSym("xsym_", sid, mod);
    return xaAsm(acc, label(slbl), quadData(7n), xaEmitDataSymslots(tail(symord), mod));
  }
}

/** Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup. */
export function xaEmitDataSymstrs(symord: unknown, mod: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const nlbl = xaObjSym("xsymn_", sid, mod);
    const buf = xaRtDataCstr(nlbl, nm, acc);
    return xaEmitDataSymstrs(tail(symord), mod, buf);
  }
}

/** Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup. */
export function xaEmitDataBigstrs(bigord: unknown, mod: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const nlbl = xaObjSym("xbign_", bid, mod);
    const buf = xaRtDataCstr(nlbl, dec, acc);
    return xaEmitDataBigstrs(tail(bigord), mod, buf);
  }
}

/** Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`. */
export function xaEmitDataStrs(strord: unknown, mod: unknown, acc: unknown): unknown {
  if ((strord === null)) {
    return acc;
  } else {
    const ent = head(strord);
    const sid = head(ent);
    const sval = tail(ent);
    const slen = al_len(sval);
    const rawlen = (17n + slen);
    const pad8 = xaAlign8Pad(rawlen);
    const aligned = (rawlen + pad8);
    const hshift = (aligned * 256n);
    const hdr = (hshift + 16n);
    const zpad = (1n + pad8);
    const lbl = xaObjSym("xstr_", sid, mod);
    return xaAsm(
      acc,
      label(lbl),
      quadData(hdr),
      quadData(slen),
      ascii(sval),
      zeroBytes(zpad),
      xaEmitDataStrs(tail(strord), mod)
    );
  }
}

/** Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions. */
export function xaEmitDataFnclos(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const __th_1 = acc;
    const __th_2 = xaRtDataCstr(elbl, fname, __th_1);
    const __th_3 = xaRtDataBclo(clbl, flbl, arity, __th_2);
    return xaEmitDataFnclos(tail(names), mod, __th_3);
  }
}

/** Convert a list of exported function names into an AVL string set for O(log n) filtering. */
export function xaBuildNameSet(names: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else {
    return xaBuildNameSet(tail(names), xaSbPut(head(names), true, tbl));
  }
}

/** Filter the module's function order down to names present in the explicit `(export ...)` set. */
export function xaFilterExportNames(names: unknown, eset: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if ((al_bool((xaSbGet(nm, eset) === null)) === null)) {
      return xaFilterExportNames(tail(names), eset, cons(nm, acc));
    } else {
      return xaFilterExportNames(tail(names), eset, acc);
    }
  }
}

/** Determine the list of externally visible exported function names (explicit exports, or all non-private functions). */
export function xaExportNamesFor(mod: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  if ((al_bool((exps === null)) === null)) {
    return xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, null), null);
  } else {
    return xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  }
}

/** Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter. */
export function xaJitExportUniqLoop(names: unknown, utbl: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const uhit = xaUqUtblGet(head(names), utbl);
    if (((!(uhit === null)) && (!(tail(uhit) === null)) && al_truthy(xaUqAnyNonnullP(head(tail(uhit)))))) {
      throw new Error(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " + (head(names) + " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
    } else {
      return xaJitExportUniqLoop(tail(names), utbl);
    }
  }
}

/**
 * JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
 * check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
 * updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
 * xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
 */
export function xaCheckJitExportUniq(mod: unknown): unknown {
  const _ok = xaJitExportUniqLoop(xaExportNamesFor(mod), xaCmodUtbl(mod));
  return mod;
}

/** Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator. */
export function xaEmitDataExportsBody(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    return xaAsm(
      acc,
      quadLabel(elbl),
      quadLabel(clbl),
      quadData(arity),
      xaEmitDataExportsBody(tail(names), mod)
    );
  }
}

/** Emit the function exports table entries followed by the three-qword zero terminator. */
export function xaEmitDataExports(names: unknown, mod: unknown, acc: unknown): unknown {
  return xaEmitExportsTermOnto(xaEmitDataExportsBody(names, mod, acc));
}

/** Emit the three-qword zero terminator closing an exports or profiling table. */
export function xaEmitExportsTermOnto(acc: unknown): unknown {
  return xaAsm(acc, quadData(0n), quadData(0n), quadData(0n));
}

/** Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword. */
export function xaEmitExportsBtblTermOnto(acc: unknown): unknown {
  return xaAsm(acc, quadData(0n), quadData(1112817986n), quadData(0n));
}

/** Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch. */
export function xaParseUintUntil(s: unknown, i: unknown, n: unknown, endCh: unknown, acc: unknown, gotP: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (al_equal(c, endCh)) {
      if (al_truthy(gotP)) {
        return acc;
      } else {
        return null;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaParseUintUntil(s, al_wrap((i + 1n)), n, endCh, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))), true);
    } else {
      return null;
    }
  }
}

/** Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`. */
export function xaParseLamBtblFid(lbl: unknown, objpfx: unknown): unknown {
  const pl = al_len(objpfx);
  const n = al_len(lbl);
  if (((n >= al_wrap((pl + 12n))) &&
    ((pl === 0n) || al_truthy(stringEqAt(lbl, 0n, objpfx))) &&
    al_truthy(stringEqAt(lbl, pl, "xclo_lam_f")))) {
    return xaParseUintUntil(lbl, al_wrap((pl + 10n)), n, 95n, 0n, null);
  } else {
    return null;
  }
}

/**
 * Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
 * plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
 */
export function xaEmitDataLamBtblLoop(items: unknown, mod: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      if (al_equal(clbl, "xa_bt_top_bar_mark")) {
        return xaAsm(
          acc,
          quadData(1n),
          quadData(0n),
          quadLabel("xa_bt_top_bar"),
          xaEmitDataLamBtblLoop(tail(items), mod)
        );
      } else {
        const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
        if ((fid === null)) {
          return xaEmitDataLamBtblLoop(tail(items), mod, acc);
        } else {
          const elbl = xaObjSym("xen_", fid, mod);
          return xaAsm(acc, quadLabel(elbl), quadLabel(clbl), quadData(0n), xaEmitDataLamBtblLoop(tail(items), mod));
        }
      }
    } else {
      return xaEmitDataLamBtblLoop(tail(items), mod, acc);
    }
  }
}

/** Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function. */
export function xaEmitDataProfLoop(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return xaEmitExportsTermOnto(acc);
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const elbl = xaObjSym("xen_", fid, mod);
    const clbl = xaCat3("xpc_", String(fid), "_c");
    const tlbl = xaCat3("xpc_", String(fid), "_t");
    return xaAsm(
      acc,
      quadLabel(elbl),
      label(clbl),
      quadData(0n),
      label(tlbl),
      quadData(0n),
      xaEmitDataProfLoop(tail(names), mod)
    );
  }
}

/** Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled). */
export function xaEmitDataProfTable(mod: unknown, acc: unknown): unknown {
  const b0 = xaAsm(acc, align8());
  const b1 = xaAsm(b0, label("xa_prof_table"));
  if ((xaCmodXcmprof(mod) === null)) {
    return xaAsm(b1, quadData(0n));
  } else {
    return xaEmitDataProfLoop(xaCmodXcmfunord(mod), mod, b1);
  }
}

/** Assemble the entire user `.data` IR section: GC-root global ranges, strings, jump tables, closures, exports, and prof table. */
export function xaBuildUserData(mod: unknown): unknown {
  const d0 = xaAsm(null, label("xa_user_globals_start"));
  const d1 = xaAsm(d0, label("xa_const_globals_start"));
  const d2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod)), mod, d1);
  const d3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, d2);
  const d4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod)), mod, d3);
  const d4b = xaAsm(d4, label("xa_const_globals_end"));
  const d4c = xaAsm(d4b, label("xa_mut_globals_start"));
  const d4d = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, d4c);
  const d4e = xaAsm(d4d, label("xa_mut_globals_end"));
  const d5 = xaAsm(d4e, label("xa_user_globals_end"));
  const d6 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod)), mod, d5);
  const d7 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod)), mod, d6);
  const d8 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod)), mod, d7);
  const d8b = xaRevPrepend(reverse(xaCmodXcmdata(mod)), d8);
  const d9 = xaEmitDataFnclos(xaCmodXcmfunord(mod), mod, d8b);
  const d10 = xaAsm(d9, label("xa_exports_table"));
  const expnames = xaExportNamesFor(mod);
  const __th_1 = d10;
  const __th_2 = xaEmitDataExportsBody(expnames, mod, __th_1);
  const __th_3 = xaEmitExportsBtblTermOnto(__th_2);
  const __th_4 = xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_3);
  const __th_5 = xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_4);
  const __th_6 = xaEmitExportsTermOnto(__th_5);
  const __th_7 = xaEmitDataProfTable(mod, __th_6);
  return reverse(__th_7);
}

/** Pre-emit and relax the shared runtime code and data prefix once at virtual base `0x400000` for fast repeated compiles. */
export function xaRtBuildPrefix(): unknown {
  const rtcode = reverse(xaRtEmitAllCodeOnto(null));
  const rel = xaRelaxCodeChunk(rtcode, 176n, 4194304n, null);
  const rtend = head(rel);
  const rttbl = nth(1n, rel);
  const rtrcode = nth(2n, rel);
  const rtdata = reverse(xaRtEmitAllDataOnto(null));
  return [rtrcode, rtend, rttbl, rtdata];
}

/** Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list. */
export function xaPeepholeForMod(insts: unknown, mod: unknown): unknown {
  if (al_truthy(xaCmodO2P(mod))) {
    return xaPeepholeO2(insts);
  } else {
    return xaPeephole(insts);
  }
}

/** Exclude functions matched by `--trace` from the inline table so traced calls are never silently inlined away. */
export function xaFilterUntracedNames(names: unknown, tfn: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if (al_truthy(xaTraceMatchesP(tfn, nm))) {
      return xaFilterUntracedNames(tail(names), tfn, acc);
    } else {
      return xaFilterUntracedNames(tail(names), tfn, cons(nm, acc));
    }
  }
}

/** Build the module's function-inlining table (`-O1` or `-O2`), excluding traced functions. */
export function xaBuildInlineTblMod(mod: unknown, o2: unknown): unknown {
  const tfn = xaCmodTraceFn(mod);
  const names = (
    ((tfn === null) || al_equal(al_len(tfn), 0n))
      ? xaCmodXcmfunord(mod)
      : xaFilterUntracedNames(xaCmodXcmfunord(mod), tfn, null)
  );
  if (al_truthy(o2)) {
    return xaBuildInlineTblO2(names, xaCmodXcmfuns(mod), null);
  } else {
    return xaBuildInlineTblLoop(names, xaCmodXcmfuns(mod), null);
  }
}

/** Compile user S-expression forms into `(code-ir . data-ir)` without tree-shaking. */
/** @caps (!jit !io !try) */
export function xaBuildUserIr(forms: unknown): unknown {
  return xaBuildUserIrShk(forms, null);
}

/** Full non-streaming frontend+codegen pipeline compiling user forms (with optional tree-shaking) into `(code-ir . data-ir)`. */
/** @caps (!jit !io !try) */
export function xaBuildUserIrShk(forms: unknown, shk: unknown): unknown {
  const uforms = xaExpandUserMacros(forms);
  const pforms = xaPrepForms(uforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0 = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod1 = xaScanTopLoopPre(pforms, mod0);
  const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null)), shk);
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  const inltbl = xaBuildInlineTblMod(mod1ty, null);
  const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
  const mod2 = xaCompileDefunsLoop(xaCmodXcmfunord(mod1b), mod1b);
  const mod3 = xaCompileLambdasLoop(mod2);
  const mod4 = xaEmitStdlibHooksIn(mod3);
  const mod5 = xaCompileInitProgram(mod4);
  const optuser = xaPeepholeForMod(reverse(xaCmodXcmcode(mod5)), mod5);
  const udata = xaBuildUserData(mod5);
  return cons(optuser, udata);
}

/** Combine user-compiled IR with the full runtime code and data IR into a standalone `(fullcode . fulldata)` pair. */
/** @caps (!jit !io !try) */
export function xaBuildModuleIr(forms: unknown): unknown {
  const uir = xaBuildUserIr(forms);
  const rtcode = xaRtEmitAllCodeOnto(null);
  const fullcode = xaRevPrepend(rtcode, head(uir));
  const rtdata = xaRtEmitAllDataOnto(null);
  const fulldata = xaRevPrepend(rtdata, tail(uir));
  return cons(fullcode, fulldata);
}

/** Pre-stream the runtime code IR into a reusable streaming-assembler state paired with runtime data IR. */
export function xaRtStreamPrefix(): unknown {
  const rtcode = reverse(xaRtEmitAllCodeOnto(null));
  const sst0 = xaStreamNew(176n, null);
  const sst1 = xaStreamAddIr(rtcode, 4194304n, sst0);
  const rtdata = reverse(xaRtEmitAllDataOnto(null));
  return cons(sst1, rtdata);
}

/** Peephole-optimize and feed the module's accumulated code IR into the streaming assembler, then clear the buffer. */
export function xaStreamFlushMod(mod: unknown, vbase: unknown, sst: unknown): unknown {
  const raw = xaCmodXcmcode(mod);
  if ((raw === null)) {
    return cons(mod, sst);
  } else {
    const opt = xaPeepholeForMod(reverse(raw), mod);
    const nsst = xaStreamAddIr(opt, vbase, sst);
    const mod2 = xaCmodUpd(mod, _code, null);
    return cons(mod2, nsst);
  }
}

/** Compile and stream all lifted lambda bodies (including nested ones) into the streaming assembler. */
export function xaStreamCompileLambdas(mod: unknown, vbase: unknown, sst: unknown): unknown {
  const lams = xaCmodXcmlams(mod);
  if ((lams === null)) {
    return cons(mod, sst);
  } else {
    const mod0 = xaCmodUpd(mod, _lams, null);
    const pr = xaStreamLamBatch(reverse(lams), mod0, vbase, sst);
    return xaStreamCompileLambdas(head(pr), vbase, tail(pr));
  }
}

/** Compile and flush one batch of lifted lambda bodies into the streaming assembler. */
export function xaStreamLamBatch(lams: unknown, mod: unknown, vbase: unknown, sst: unknown): unknown {
  if ((lams === null)) {
    return cons(mod, sst);
  } else {
    const lr = head(lams);
    const lid = head(lr);
    const ps = nth(1n, lr);
    const body = nth(2n, lr);
    const fspecs = nth(3n, lr);
    const llbl = xaObjSym("xlam_", lid, mod);
    const m0 = xaCmodUpd(mod, _code, null);
    const m1 = xaCompileFnCommon(llbl, "", ps, body, fspecs, true, m0);
    const fl = xaStreamFlushMod(m1, vbase, sst);
    return xaStreamLamBatch(tail(lams), head(fl), vbase, tail(fl));
  }
}

/** Compile each top-level function and its nested lambdas one at a time, streaming bytes incrementally to bound memory. */
export function xaStreamCompileDefuns(names: unknown, mod: unknown, vbase: unknown, sst: unknown): unknown {
  if ((names === null)) {
    return cons(mod, sst);
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const m0 = xaCmodUpd(mod, _code, null);
    const tr = xaMaybeTraceFn(fname, params, body, m0);
    const m1 = xaCompileFnCommon(flbl, fname, head(tr), tail(tr), null, null, m0);
    const fl = xaStreamFlushMod(m1, vbase, sst);
    const lm = xaStreamCompileLambdas(head(fl), vbase, tail(fl));
    return xaStreamCompileDefuns(tail(names), head(lm), vbase, tail(lm));
  }
}

/** Split a list into its first `k` elements and remaining tail for parallel chunk partitioning. */
export function xaTakeDrop(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((k <= 0n) || (xs === null))) {
    return cons(reverse(acc), xs);
  } else {
    return xaTakeDrop(tail(xs), (k - 1n), cons(head(xs), acc));
  }
}

/** Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation. */
export function xaParResetCode(mod: unknown): unknown {
  return cons(null, tail(mod));
}

/** Clear the pending lambda list in `cmod` slot 5 during parallel chunk compilation. */
export function xaParClearLams(mod: unknown): unknown {
  const v = tail(tail(tail(mod)));
  return xaCmodWithV(mod, mapPut(v, 5n, null));
}

/** Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence. */
export function xaParCollectStrDefs(insts: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    if ((head(ins) === 0n)) {
      const lbl = nth(1n, ins);
      if (stringp(lbl)) {
        const addr = xaSbGetVal(lbl, tbl);
        if ((addr === null)) {
          return xaParCollectStrDefs(tail(insts), tbl, acc);
        } else {
          return xaParCollectStrDefs(tail(insts), tbl, cons(cons(lbl, addr), acc));
        }
      } else {
        return xaParCollectStrDefs(tail(insts), tbl, acc);
      }
    } else {
      return xaParCollectStrDefs(tail(insts), tbl, acc);
    }
  }
}

/** Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk. */
export function xaParStreamFn(insts: unknown, sst: unknown, sdefs: unknown): unknown {
  const pos = head(sst);
  const gtbl = nth(1n, sst);
  const acc = nth(2n, sst);
  const p1 = xaStreamPass1AlignFn(insts, pos, 0n, null, 0n);
  if ((p1 === null)) {
    const out = xaStreamAddFnIr(insts, 0n, sst);
    return cons(out, xaParCollectStrDefs(insts, nth(1n, out), sdefs));
  } else {
    const nlbls = nth(3n, p1);
    if ((nlbls === 0n)) {
      return cons([head(p1), gtbl, xaStreamFnPass2Loop(insts, pos, gtbl, null, null, acc)], sdefs);
    } else {
      const evts = reverse(nth(2n, p1));
      const usemap = al_bool((nlbls > 8n));
      const ltbl = (al_truthy(usemap) ? new Map() : null);
      const lay = (
        al_truthy(nth(4n, p1))
          ? (() => {
            const tbla = (al_truthy(usemap) ? xaBuildTblaMap(evts, new Map()) : xaBuildTblaAlist(evts, null));
            const rel = xaRelaxFnEvents(evts, pos, 0n, tbla, usemap, gtbl, ltbl, null);
            return cons(al_wrap((head(rel) + nth(1n, p1))), tail(rel));
          })()
          : (() => {
            const tp = xaApplyEvtsNobr(evts, 0n, usemap, gtbl, ltbl);
            return [head(p1), head(tp), tail(tp), null];
          })()
      );
      const g1 = nth(1n, lay);
      const a1 = xaStreamFnPass2Loop(insts, pos, g1, nth(2n, lay), nth(3n, lay), acc);
      return cons([head(lay), g1, a1], xaParAddEventDefs(evts, g1, sdefs));
    }
  }
}

/** Export only named labels, in reverse definition order matching the worker's original IR walk. */
export function xaParAddEventDefs(evts: unknown, tbl: unknown, acc: unknown): unknown {
  if ((evts === null)) {
    return acc;
  } else {
    const ev = head(evts);
    if ((pairp(ev) && ((head(ev) & 63n) === 0n))) {
      const lbl = tail(tail(ev));
      if (stringp(lbl)) {
        return xaParAddEventDefs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc));
      } else {
        return xaParAddEventDefs(tail(evts), tbl, acc);
      }
    } else {
      return xaParAddEventDefs(tail(evts), tbl, acc);
    }
  }
}

/** Peephole-optimize and assemble one function into a parallel worker's chunk stream, recording exported string label offsets. */
export function xaParFlushIr(mod: unknown, sst: unknown, sdefs: unknown): unknown {
  const raw = xaCmodXcmcode(mod);
  if ((raw === null)) {
    return [mod, sst, sdefs];
  } else {
    const opt = xaPeepholeForMod(reverse(raw), mod);
    const out = xaParStreamFn(opt, sst, sdefs);
    return [xaParResetCode(mod), head(out), tail(out)];
  }
}

/** Compile and flush a batch of lifted lambdas inside a parallel chunk worker. */
export function xaParLamBatch(lams: unknown, mod: unknown, sst: unknown, sdefs: unknown): unknown {
  if ((lams === null)) {
    return [mod, sst, sdefs];
  } else {
    const lr = head(lams);
    const lid = head(lr);
    const ps = nth(1n, lr);
    const body = nth(2n, lr);
    const fspecs = nth(3n, lr);
    const llbl = xaObjSym("xlam_", lid, mod);
    const m0 = xaParResetCode(mod);
    const m1 = xaCompileFnCommon(llbl, "", ps, body, fspecs, true, m0);
    const fl = xaParFlushIr(m1, sst, sdefs);
    return xaParLamBatch(tail(lams), head(fl), nth(1n, fl), nth(2n, fl));
  }
}

/** Drain and compile all lifted lambdas generated inside a parallel chunk worker. */
export function xaParCompileLambdas(mod: unknown, sst: unknown, sdefs: unknown): unknown {
  const lams = xaCmodXcmlams(mod);
  if ((lams === null)) {
    return [mod, sst, sdefs];
  } else {
    const mod0 = xaParClearLams(mod);
    const pr = xaParLamBatch(reverse(lams), mod0, sst, sdefs);
    return xaParCompileLambdas(head(pr), nth(1n, pr), nth(2n, pr));
  }
}

/** Compile a worker's assigned slice of top-level functions and their lambdas into a relocatable chunk byte stream. */
export function xaParCompileDefunsLoop(names: unknown, mod: unknown, sst: unknown, sdefs: unknown): unknown {
  if ((names === null)) {
    return [mod, sst, sdefs];
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const flbl = xaFnLblOf(fid, fname, mod);
    const m0 = xaParResetCode(mod);
    const tr = xaMaybeTraceFn(fname, params, body, m0);
    const m1 = xaCompileFnCommon(flbl, fname, head(tr), tail(tr), null, null, m0);
    const fl = xaParFlushIr(m1, sst, sdefs);
    const lm = xaParCompileLambdas(head(fl), nth(1n, fl), nth(2n, fl));
    return xaParCompileDefunsLoop(tail(names), head(lm), nth(1n, lm), nth(2n, lm));
  }
}

/** Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer. */
export function xaParPackCacc(cacc: unknown, revIdx: unknown, pkFwd: unknown, relsFwd: unknown): unknown {
  if ((cacc === null)) {
    return [revIdx, [...pkFwd], relsFwd];
  } else {
    const el = head(cacc);
    if (pairp(el)) {
      return xaParPackCacc(tail(cacc), al_wrap((revIdx + 1n)), cons(0n, pkFwd), cons(cons(revIdx, el), relsFwd));
    } else {
      return xaParPackCacc(tail(cacc), al_wrap((revIdx + 1n)), cons(el, pkFwd), relsFwd);
    }
  }
}

/** Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk. */
export function xaPushNops(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaPushNops(al_wrap((n - 1n)), cons(xaPk1(144n), acc));
  }
}

/** Parallel worker entry point compiling one slice of defuns into packed code bytes, relocations, label offsets, and interned tables. */
export function xaParCompileChunk(task: unknown): unknown {
  const baseId = head(task);
  const chunkNames = nth(1n, task);
  const mod1b = nth(2n, task);
  const m0 = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const res = xaParCompileDefunsLoop(chunkNames, m0, xaStreamNew(0n, null), null);
  const mf = head(res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf)
  ];
}

/** Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table. */
export function xaParShiftDefs(sdefs: unknown, chunkVbase: unknown, gtbl: unknown): unknown {
  if ((sdefs === null)) {
    return gtbl;
  } else {
    const d = head(sdefs);
    return xaParShiftDefs(tail(sdefs), chunkVbase, xaLblPut(head(d), al_wrap((chunkVbase + tail(d))), gtbl));
  }
}

/** Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator. */
export function xaParUnpackPvec(pvec: unknown, idx: unknown, plen: unknown, last: unknown, rels: unknown, chunkVbase: unknown, acc: unknown): unknown {
  if ((idx >= plen)) {
    return acc;
  } else if (((!(rels === null)) && (idx === al_wrap((last - head(head(rels))))))) {
    const el = tail(head(rels));
    const ref = cons(head(el), al_wrap((chunkVbase + tail(el))));
    return xaParUnpackPvec(pvec, al_wrap((idx + 1n)), plen, last, tail(rels), chunkVbase, cons(ref, acc));
  } else {
    return xaParUnpackPvec(pvec, al_wrap((idx + 1n)), plen, last, rels, chunkVbase, cons(al_vec_ref(pvec, idx), acc));
  }
}

/** Merge a worker's newly interned symbol/string/bignum entries into the master module intern table. */
export function xaParMergeInternMap(ord: unknown, tbl: unknown): unknown {
  if ((ord === null)) {
    return tbl;
  } else {
    const it = head(ord);
    if ((xaSbGet(tail(it), tbl) === null)) {
      return xaParMergeInternMap(tail(ord), xaSbPut(tail(it), head(it), tbl));
    } else {
      return xaParMergeInternMap(tail(ord), tbl);
    }
  }
}

/** Push all elements of a vector onto the pre-interning traversal stack. */
export function xaParPushVec(v: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx < 0n)) {
    return acc;
  } else {
    return xaParPushVec(v, (idx - 1n), cons(al_at(v, idx), acc));
  }
}

/** Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers. */
export function xaParPreinternCaseKey(k: unknown, mod: unknown): unknown {
  if ((k === null)) {
    return mod;
  } else if (stringp(k)) {
    return tail(xaCmodInternStr(k, mod));
  } else if (numberp(k)) {
    if (al_truthy(xaFixnumFits(k))) {
      return mod;
    } else {
      return tail(xaCmodInternBig(String(k), mod));
    }
  } else if (symbolp(k)) {
    const low = stringDowncase(String(k));
    if ((al_eq(k, true) ||
      al_equal(low, "else") ||
      al_equal(low, "otherwise") ||
      al_equal(low, "default"))) {
      return mod;
    } else {
      return tail(xaCmodInternSym(low, mod));
    }
  } else {
    return mod;
  }
}

/** Pre-intern a list of `case` datums before parallel compilation. */
export function xaParPreinternCaseKeys(ks: unknown, mod: unknown): unknown {
  if ((pairp(ks) === null)) {
    return mod;
  } else {
    return xaParPreinternCaseKeys(tail(ks), xaParPreinternCaseKey(head(ks), mod));
  }
}

/** Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack. */
export function xaParPreinternCaseCls(cls: unknown, mod: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return cons(mod, stk);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const kh = head(cl);
      const m1 = (pairp(kh) ? xaParPreinternCaseKeys(kh, mod) : xaParPreinternCaseKey(kh, mod));
      return xaParPreinternCaseCls(tail(cls), m1, cons(tail(cl), stk));
    } else {
      return xaParPreinternCaseCls(tail(cls), mod, stk);
    }
  }
}

/** Read a pair head only when its length could match a special literal form. */
export function xaParPreinternHead(hd: unknown): unknown {
  if (symbolp(hd)) {
    const s = String(hd);
    const n = al_len(s);
    if (((n === 4n) || (n === 5n))) {
      return stringDowncase(s);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Pre-intern one node; descend into its left child without consing it onto the traversal stack. */
export function xaParPreinternNode(cur: unknown, rem: unknown, mod: unknown): unknown {
  if (stringp(cur)) {
    return xaParPreinternLoop(rem, tail(xaCmodInternStr(cur, mod)));
  } else if (numberp(cur)) {
    if (al_truthy(xaFixnumFits(cur))) {
      return xaParPreinternLoop(rem, mod);
    } else {
      return xaParPreinternLoop(rem, tail(xaCmodInternBig(String(cur), mod)));
    }
  } else if (pairp(cur)) {
    const hd = head(cur);
    const tl = tail(cur);
    const name = xaParPreinternHead(hd);
    if (al_equal(name, "quote")) {
      return xaParPreinternLoop(rem, (
        pairp(tl)
          ? (() => {
            const qv = head(tl);
            if (stringp(qv)) {
              return tail(xaCmodInternStr(qv, mod));
            } else if (numberp(qv)) {
              if (al_truthy(xaFixnumFits(qv))) {
                return mod;
              } else {
                return tail(xaCmodInternBig(String(qv), mod));
              }
            } else if ((symbolp(qv) && (!(qv === null)) && (!(al_eq(qv, true))))) {
              return tail(xaCmodInternSym(String(qv), mod));
            } else {
              return mod;
            }
          })()
          : mod
      ));
    } else if ((al_equal(name, "case") && pairp(tl))) {
      const pr = xaParPreinternCaseCls(tail(tl), mod, cons(head(tl), rem));
      return xaParPreinternLoop(tail(pr), head(pr));
    } else if (symbolp(hd)) {
      return xaParPreinternNode(tl, rem, mod);
    } else {
      return xaParPreinternNode(hd, cons(tl, rem), mod);
    }
  } else if (vecp(cur)) {
    return xaParPreinternLoop(xaParPushVec(cur, (al_len(cur) - 1n), rem), mod);
  } else {
    return xaParPreinternLoop(rem, mod);
  }
}

/** Visit literals in source order so parallel workers share the same pre-assigned IDs. */
export function xaParPreinternLoop(stk: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return mod;
  } else {
    return xaParPreinternNode(head(stk), tail(stk), mod);
  }
}

/** Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen. */
export function xaParPreinternDefuns(names: unknown, mod: unknown): unknown {
  if ((names === null)) {
    return mod;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const tr = xaMaybeTraceFn(fname, nth(2n, frec), nth(3n, frec), mod);
    return xaParPreinternDefuns(tail(names), xaParPreinternLoop([tail(tr)], mod));
  }
}

/** Merge 4 parallel worker chunk outputs (relocated code/vecs, labels, cold IR, interned literals, data) into the master module. */
export function xaParMergeChunksOpts(resVec: unknown, idx: unknown, mod1b: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown, cold: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown, keepVecP: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    const mod2 = xaCmodUpd(
      mod1b,
      _code,
      null,
      _cold,
      cold,
      _id,
      (xaCmodXcmid(mod1b) + ((al_len(resVec) + 1n) * 10000000n)),
      _lams,
      null,
      _syms,
      syms,
      _symord,
      symord,
      _strs,
      strs,
      _strord,
      strord,
      _bigs,
      bigs,
      _bigord,
      bigord,
      _quos,
      quos,
      _data,
      data
    );
    return cons(mod2, [pos, gtbl, acc]);
  } else {
    const cres = al_at(resVec, idx);
    const cpos = nth(0n, cres);
    const plen = nth(1n, cres);
    const pvec = nth(2n, cres);
    const rels = nth(3n, cres);
    const sdefs = nth(4n, cres);
    const cvbase = al_wrap((vbase + pos));
    const gtbl1 = xaParShiftDefs(sdefs, cvbase, gtbl);
    const acc1 = (
      al_truthy(keepVecP)
        ? ((plen === 0n) ? acc : cons([pvec, plen, rels, cvbase], acc))
        : xaParUnpackPvec(pvec, 0n, plen, al_wrap((plen - 1n)), rels, cvbase, acc)
    );
    const cold1 = xaAppendFast(nth(5n, cres), cold);
    const csyms = nth(6n, cres);
    const cstrs = nth(7n, cres);
    const cbigs = nth(8n, cres);
    const syms1 = xaParMergeInternMap(csyms, syms);
    const symord1 = xaAppendFast(csyms, symord);
    const strs1 = xaParMergeInternMap(cstrs, strs);
    const strord1 = xaAppendFast(cstrs, strord);
    const bigs1 = xaParMergeInternMap(cbigs, bigs);
    const bigord1 = xaAppendFast(cbigs, bigord);
    const quos1 = xaAppendFast(nth(9n, cres), quos);
    const data1 = xaAppendFast(nth(10n, cres), data);
    return xaParMergeChunksOpts(resVec, (idx + 1n), mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keepVecP);
  }
}

/** Merge parallel worker chunks unpacking each chunk's `i64-vec` directly into the streaming code accumulator. */
export function xaParMergeChunks(resVec: unknown, idx: unknown, mod1b: unknown, vbase: unknown, pos: unknown, gtbl: unknown, acc: unknown, cold: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  return xaParMergeChunksOpts(resVec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, null);
}

/** Partition top-level function names into `nw` contiguous parallel codegen tasks with disjoint label ID ranges. */
export function xaParMkDefunTasks(names: unknown, idx: unknown, nw: unknown, q: unknown, r: unknown, id0: unknown, mod1p: unknown, acc: unknown): unknown {
  if ((idx >= nw)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const sz = al_wrap((q + ((idx < r) ? 1n : 0n)));
    const sp = xaTakeDrop(names, sz, null);
    const baseId = (id0 + ((idx + 1n) * 10000000n));
    return xaParMkDefunTasks(tail(sp), al_wrap((idx + 1n)), nw, q, r, id0, mod1p, cons([baseId, head(sp), mod1p], acc));
  }
}

/** Compile top-level functions via parallel `pmap-vec` workers (16-way work-stealing for >=640 defs, 8-way for >=320, 4-way for >=160) when non-sandbox, else stream sequentially. */
export function xaParCompileDefuns(names: unknown, mod1b: unknown, vbase: unknown, sst0: unknown): unknown {
  const nDefuns = xaListLen(names);
  if (((nDefuns >= 160n) && (xaCmodSandboxP(mod1b) === null))) {
    const mod1p = xaParPreinternDefuns(names, mod1b);
    const nw = ((nDefuns >= 640n) ? 16n : ((nDefuns >= 320n) ? 8n : 4n));
    const q = al_wrap(al_div(nDefuns, nw));
    const r = al_mod(nDefuns, nw);
    const tasks = xaParMkDefunTasks(names, 0n, nw, q, r, xaCmodXcmid(mod1p), mod1p, null);
    const resVec = pmapVec(xaParCompileChunk, tasks);
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    return xaParMergeChunksOpts(resVec, 0n, mod1p, vbase, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(mod1p), xaCmodXcmsyms(mod1p), xaCmodXcmsymord(mod1p), xaCmodXcmstrs(mod1p), xaCmodXcmstrord(mod1p), xaCmodXcmbigs(mod1p), xaCmodXcmbigord(mod1p), xaCmodXcmquos(mod1p), xaCmodXcmdata(mod1p), true);
  } else {
    return xaStreamCompileDefuns(names, mod1b, vbase, sst0);
  }
}

/** Emit startup code setting `rt_flag_pure_binary = 1` in standalone `--pure` ELF binaries. */
export function xaEmitPureFlag(initlbl: unknown, vbase: unknown, mod: unknown, acc: unknown): unknown {
  if ((al_truthy(xaCmodXcmpure(mod)) &&
    (xaCmodSandboxP(mod) === null) &&
    al_equal(initlbl, "xa_init_program") &&
    al_equal(vbase, 4194304n))) {
    return xaAsm(acc, movRi(0n, 1n), movRipr("rt_flag_pure_binary", 0n));
  } else {
    return acc;
  }
}

/** Install the compiled `xa-std-sort-keys` function pointer into the sandbox TLS hook slot at sandbox unit initialization. */
export function xaEmitSbSortHook(mod: unknown, acc: unknown): unknown {
  if ((xaCmodSandboxP(mod) === null)) {
    return acc;
  } else {
    const hit = xaSbGet("xa-std-sort-keys", xaCmodXcmfuns(mod));
    if ((hit === null)) {
      return acc;
    } else {
      const flbl = xaFnLblOf(head(tail(hit)), "xa-std-sort-keys", mod);
      return xaAsm(acc, leaRip(0n, flbl), movGsr(xaRtTlsSortkeysOff(), 0n));
    }
  }
}

/** Compile and stream the module init routine (`initlbl`) along with its lambdas, quotes, symbols, bignums, and top-level forms. */
export function xaStreamCompileInitAs(initlbl: unknown, mod: unknown, vbase: unknown, sst: unknown): unknown {
  const fres = xaAnalyzeFnBodyWith(null, xaCmodXcmtops(mod));
  const boxed = head(fres);
  const cset = nth(1n, fres);
  const mset = nth(2n, fres);
  if ((al_truthy(xaCmodXcmpure(mod)) && (al_bool((boxed === null)) === null))) {
    throw new Error("Pure mode forbids captured mutable cell");
  } else {
    const initregs = [3n, 14n, 15n];
    const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, boxed, cset, null, mset, null, initregs, 0n, null);
    const tmod0 = xaCmodUpd(mod, _code, null, _cold, null);
    const rtop = xaInitTopsLoop(xaCmodXcmtops(tmod0), ctx0, tmod0);
    const ctx1 = head(rtop);
    const tmod1 = tail(rtop);
    const topcode = reverse(xaCmodXcmcode(tmod1));
    const topcold = reverse(xaCmodXcmcold(tmod1));
    const tmod2 = xaCmodUpd(tmod1, _code, null, _cold, null);
    const hasTlam = (al_equal(initlbl, "xa_init_program") && al_bool((!(xaCmodXcmlams(tmod2) === null))));
    const sst0b = (al_truthy(hasTlam) ? xaStreamAddIr([[0n, "xa_bt_top_bar"]], vbase, sst) : sst);
    const tmod2b = (al_truthy(hasTlam) ? xaCmodEmitData([0n, "xa_bt_top_bar_mark"], tmod2) : tmod2);
    const lpr = xaStreamCompileLambdas(tmod2b, vbase, sst0b);
    const tmod3 = head(lpr);
    const sst1 = tail(lpr);
    const qmod0 = xaCmodUpd(tmod3, _code, null);
    const rquos = reverse(xaCmodXcmquos(qmod0));
    const allowskip = (
      al_bool((xaCmodSandboxP(qmod0) === null)) &&
      (al_equal(initlbl, "xa_init_program") && al_equal(vbase, 4194304n))
    );
    if (((xaCmodSandboxP(qmod0) === null) && al_equal(vbase, 4194304n) && (xaListLen(rquos) >= 16n))) {
      const pi = xaInitPreinternQuotes(rquos, xaFnctxXfcslot(ctx1), xaFnctxXfcmaxslot(ctx1), 0n, null, qmod0);
      const maxs = nth(0n, pi);
      const totw = nth(1n, pi);
      const wquos = nth(2n, pi);
      const smod2 = nth(3n, pi);
      const nslots0 = (3n + maxs);
      const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
      const objpfx = xaCmodXcmobjpfx(smod2);
      const pbuf0 = xaAsm(null, label(initlbl));
      const pbuf1 = xaRtProWith(nslots, 0n, pbuf0);
      const pbuf2 = xaEmitSbSortHook(smod2, xaEmitPureFlag(initlbl, vbase, smod2, pbuf1));
      const pbuf3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, pbuf2);
      const pbuf4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf3);
      const sst2 = xaStreamAddIr(xaPeepholeForMod(reverse(pbuf4), smod2), vbase, sst1);
      const sst3 = xaInitStreamParQuotes(wquos, totw, xaFnctxXfcslot(ctx1), xaCmodO2P(smod2), smod2, vbase, sst2);
      const fbuf = (al_truthy(allowskip) ? xaAsm(null, call("rt_freeze_const_globals")) : null);
      const tpr = xaEmitInitTopcode(topcode, allowskip, smod2, fbuf);
      const smod2b = tail(tpr);
      const tbuf = xaRevPrepend(topcold, xaRtEpiOnto(head(tpr)));
      const sst4 = xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), vbase, sst3);
      const smod3 = xaCmodUpd(smod2b, _code, null);
      return cons(smod3, sst4);
    } else {
      const rq = xaInitQuotesLoop(rquos, ctx1, qmod0);
      const ctx2 = head(rq);
      const qmod1 = tail(rq);
      const quocode = reverse(xaCmodXcmcode(qmod1));
      const smod2 = xaCmodUpd(qmod1, _code, null);
      const objpfx = xaCmodXcmobjpfx(smod2);
      const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
      const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
      const buf = xaAsm(null, label(initlbl));
      const buf_2 = xaEmitSandboxStackchk(smod2, nslots, buf);
      const buf_3 = xaRtProWith(nslots, 0n, buf_2);
      const buf_4 = xaEmitSbSortHook(smod2, xaEmitPureFlag(initlbl, vbase, smod2, buf_3));
      const buf_5 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_4);
      const buf_6 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_5);
      const buf_7 = xaRevPrepend(quocode, buf_6);
      const buf_8 = (al_truthy(allowskip) ? xaAsm(buf_7, call("rt_freeze_const_globals")) : buf_7);
      const tpr = xaEmitInitTopcode(topcode, allowskip, smod2, buf_8);
      const smod2b = tail(tpr);
      const buf_9 = xaRtEpiOnto(head(tpr));
      const buf_10 = xaRevPrepend(topcold, buf_9);
      const opt = xaPeepholeForMod(reverse(buf_10), smod2b);
      const sst2 = xaStreamAddIr(opt, vbase, sst1);
      const smod3 = xaCmodUpd(smod2b, _code, null);
      return cons(smod3, sst2);
    }
  }
}

/** Expand user macros and compile forms into a streaming ELF/JIT image with full option flags (`pfx`, `shk`, `prof`, `pure`, `o2`, `cflags`). */
/** @caps (!jit !io !try) */
export function xaCompileStreamOpts3(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, cflags: unknown): unknown {
  const cf = xaCflagsWithTc(cflags, al_or(xaNthSafe(6n, cflags), () => xaCliNoTypecheckP()), al_or(xaNthSafe(8n, cflags), () => xaCliStrictTypesP()));
  return xaCompileStreamOpts3Core(xaExpandUserMacros(forms), pfx, shk, prof, pure, o2, cf);
}

/** Compile pre-macro-expanded forms into a streaming ELF/JIT image with full option flags. */
export function xaCompileStreamOpts3Pre(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, cflags: unknown): unknown {
  return xaCompileStreamOpts3Core(forms, pfx, shk, prof, pure, o2, cflags);
}

/**
 * Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
 * reusing precomputed `mres-tbl` entries during fixparam inference.
 */
export function xaO2PrecheckTypesWith(mod: unknown, mresTbl: unknown): unknown {
  if ((al_truthy(xaCmodNoTypecheckP(mod)) || al_truthy(xaTypTableEmptyP(xaCmodTyptbl(mod))))) {
    return null;
  } else {
    return xaInferTypesModOpts(xaInferFixparamsWith(mod, mresTbl), true, null);
  }
}

/** Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away. */
export function xaO2PrecheckTypes(mod: unknown): unknown {
  return xaO2PrecheckTypesWith(mod, null);
}

/** Transfer precomputed fixparams and inferred types from `prety` onto an unchanged `-O2` module and attach `$f64` ABI. */
export function xaO2ReusePrety(mod1t: unknown, prety: unknown): unknown {
  const v = tail(tail(tail(mod1t)));
  const mod1f = xaCmodWithV(mod1t, mapPut(v, 17n, xaCmodXcmfixparams(prety)));
  const mod1ty = xaCmodSetTyptbl(mod1f, xaCmodTyptbl(prety));
  return xaO2AttachF64abi(mod1ty);
}

/**
 * Core streaming compilation pipeline: scan, uniqueness/caps/shake, `-O2` transforms, type/fixnum inference,
 * parallel codegen, and ELF finish (optionally allowing host stash ops in trusted evaluator builds).
 */
export function xaCompileStreamOpts3CoreOpts(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, cflags: unknown, allowStash: unknown): unknown {
  const pforms = xaPrepFormsOpts(forms, true, allowStash);
  const mod0a = xaCmodNew();
  const xcmo2 = ((al_truthy(o2) || (!(cflags === null))) ? [o2, null, null, cflags] : null);
  const mod0 = xaCmodUpd(mod0a, _prof, prof, _pure, true, _o2, xcmo2);
  const mod1 = xaScanTopLoopPre(pforms, mod0);
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, al_bool((shk === null))));
  const mod1s = xaShakeMod(mod1u, shk);
  const mod1c = xaCheckCapsMod((((shk === null) || (xaCmodCaps(mod1s) === null)) ? mod1s : xaCheckFnCapsMod(mod1s, true)));
  const mres0 = (al_truthy(o2) ? xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), null) : null);
  const prety = (al_truthy(o2) ? xaO2PrecheckTypesWith(mod1c, mres0) : null);
  const mod1pre = (al_truthy(o2) ? xaO2PrecheckModWith(mod1c, mres0) : mod1c);
  const tr = (
    al_truthy(o2)
      ? xaO2TransformModMresOpts(mod1pre, mres0, al_bool((!(prety === null))))
      : [mod1pre, true, null]
  );
  const mod1t = nth(0n, tr);
  const rwchg = nth(1n, tr);
  const mres1 = nth(2n, tr);
  const mod1ty = (
    (al_truthy(o2) && (!(prety === null)) && (rwchg === null))
      ? xaO2ReusePrety(mod1t, prety)
      : xaInferTypesModOpts(xaInferFixparamsWith(mod1t, mres1), al_bool((prety === null)), true)
  );
  const inltbl = xaBuildInlineTblMod(mod1ty, o2);
  const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
  const sst0 = head(pfx);
  const rtdata = tail(pfx);
  const dpr = xaParCompileDefuns(xaCmodXcmfunord(mod1b), xaTraceCacheRetcounts(mod1b), 4194304n, sst0);
  const mod2 = head(dpr);
  const sst1 = tail(dpr);
  const mod2c = xaCmodUpd(mod2, _code, null);
  const hmod = xaEmitStdlibHooksIn(mod2c);
  const hpr = xaStreamFlushMod(hmod, 4194304n, sst1);
  const ipr = xaStreamCompileInitAs("xa_init_program", head(hpr), 4194304n, tail(hpr));
  const modf = head(ipr);
  const sstf = tail(ipr);
  const udata = xaBuildUserData(modf);
  return xaStreamFinishElf(sstf, rtdata, udata, 180224n);
}

/** Compile forms into a streaming ELF image with optional shaking, profiling, purity, and `-O2` (no extra `cflags`). */
/** @caps (!jit !io !try) */
export function xaCompileStreamOpts2(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown): unknown {
  return xaCompileStreamOpts3(forms, pfx, shk, prof, pure, o2, null);
}

/** Compile forms into a streaming ELF image at `-O1` with shaking, profiling, and purity options. */
/** @caps (!jit !io !try) */
export function xaCompileStreamOpts(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown): unknown {
  return xaCompileStreamOpts2(forms, pfx, shk, prof, pure, null);
}

/** Compile forms into a pure streaming ELF image at `-O1` using a pre-built runtime stream prefix. */
/** @caps (!jit !io !try) */
export function xaCompileStreamCore(forms: unknown, pfx: unknown, shk: unknown, prof: unknown): unknown {
  return xaCompileStreamOpts(forms, pfx, shk, prof, true);
}

/** Compile forms at `-O1` without shaking or profiling against a pre-built runtime stream prefix. */
/** @caps (!jit !io !try) */
export function xaStreamCompilePfx(forms: unknown, pfx: unknown): unknown {
  return xaCompileStreamCore(forms, pfx, null, null);
}

/** Compile forms into GNU assembler (`.s`) text using the non-streaming full module IR builder. */
/** @caps (!jit !io !try) */
export function xaCompileToGas(forms: unknown): unknown {
  const ir = xaBuildModuleIr(forms);
  const code = head(ir);
  const data = tail(ir);
  return xaEmitGas(code, data, 180224n);
}

/** Compile forms into a hex-encoded ELF64 binary string via the non-streaming module IR path. */
/** @caps (!jit !io !try) */
export function xaCompileToElfRes(forms: unknown): unknown {
  const ir = xaBuildModuleIr(forms);
  const code = head(ir);
  const data = tail(ir);
  return xaEmitElfHex(code, data, 180224n);
}

/** Core streaming compilation pipeline for normal user code (strict internal-op checks). */
export function xaCompileStreamOpts3Core(forms: unknown, pfx: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, cflags: unknown): unknown {
  return xaCompileStreamOpts3CoreOpts(forms, pfx, shk, prof, pure, o2, cflags, null);
}

/** Compile forms at `-O1` into a packed `(size . byte-chunks)` ELF64 image with a fresh runtime stream prefix. */
/** @caps (!jit !io !try) */
export function xaCompileToElfPacked(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamCore(forms, pfx, null, null);
}

/** Compile trusted `tools/xa_eval_ext.aln` into a packed ELF64 image with host `TLS[65480]` stash ops enabled. */
/** @caps (!jit !io !try) */
export function xaCompileToElfEval(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  const cf = xaCflagsWithTc(null, xaCliNoTypecheckP(), xaCliStrictTypesP());
  return xaCompileStreamOpts3CoreOpts(xaExpandUserMacrosOpts(forms, true), pfx, null, null, null, null, cf, true);
}

/** Compile forms at `-O1` with tree-shaking enabled into a packed ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompileToElfShaken(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamCore(forms, pfx, true, null);
}

/** Compile forms at `-O2` without tree-shaking into a packed ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompileToElfO2(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamOpts2(forms, pfx, null, null, null, true);
}

/** Compile forms at `-O2` with tree-shaking enabled into a packed ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompileToElfShakenO2(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamOpts2(forms, pfx, true, null, null, true);
}

/** Compile forms at `-O1` with `--profile` RDTSC instrumentation into a packed ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompileToElfProfiled(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamCore(forms, pfx, null, true);
}

/** Compile forms at `-O1` with both tree-shaking and `--profile` enabled into a packed ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompileToElfShakenProfiled(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamCore(forms, pfx, true, true);
}

/** Compile forms at `-O1` with runtime `requires`/`ensures` contract checks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileToElfContracts(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamOpts3(forms, pfx, null, null, null, null, [true, null, null]);
}

/** Compile forms at `-O2` with runtime `requires`/`ensures` contract checks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileToElfContractsO2(forms: unknown): unknown {
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamOpts3(forms, pfx, null, null, null, true, [true, null, null]);
}

/** Full-featured ELF64 entrypoint accepting capability specs, shaking, profiling, purity, `-O2`, contracts, and `--trace`. */
/** @caps (!jit !io !try) */
export function xaCompileToElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const cspec = xaParseCapsSpec(capsStr);
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const cflags = (
    (al_truthy(contracts) || (!(cspec === null)) || (!(tfn === null)))
      ? [contracts, cspec, null, tfn]
      : null
  );
  const pfx = xaRtStreamPrefix();
  return xaCompileStreamOpts3(forms, pfx, shk, prof, pure, o2, cflags);
}

/** ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, contracts, and `--trace` flags (profiling off). */
/** @caps (!jit !io !try) */
export function xaCompileToElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaCompileToElfFullProf(forms, capsStr, shk, null, pure, o2, contracts, traceFn);
}

/** ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, and contracts flags (profiling and tracing off). */
/** @caps (!jit !io !try) */
export function xaCompileToElfCaps(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, contracts: unknown): unknown {
  return xaCompileToElfFull(forms, capsStr, shk, pure, o2, contracts, null);
}

/** Compile forms at `-O1` and serialize the resulting ELF64 image to a lowercase hex string. */
/** @caps (!jit !io !try) */
export function xaCompileToElfHexStr(forms: unknown): unknown {
  const packed = xaCompileToElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
}

/** Compile forms via non-streaming user IR against a pre-relaxed runtime prefix into an ELF64 image. */
/** @caps (!jit !io !try) */
export function xaCompilePfx(forms: unknown, pfx: unknown): unknown {
  const uir = xaBuildUserIr(forms);
  return xaEmitElfPfx(pfx, head(uir), tail(uir), 180224n);
}

/** Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaBeA64CompileJit(forms, symalist, jitvbase);
}

/** Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend. */
/** @caps !io */
export function xaCompileAirA64ToJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps);
}

/** Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend. */
/** @caps (!jit !io !try) */
export function xaCompileAirX64ToJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  return xaBeX64CompileJit(forms, symalist, jitvbase);
}

/** Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend. */
/** @caps !io */
export function xaCompileAirX64ToJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps);
}

/**
 * Find the two runtime architecture markers without building a throwaway assembler label map.
 * AArch64 takes precedence if both markers are present, just as in the legacy table lookup.
 */
export function xaJitHostKind(symalist: unknown, airX64P: unknown): unknown {
  if ((symalist === null)) {
    if (al_truthy(airX64P)) {
      return sym("air-x64");
    } else {
      return sym("legacy");
    }
  } else {
    const nm = head(head(symalist));
    if (al_equal(nm, "__xa_arch_a64")) {
      return sym("air-a64");
    } else if (al_equal(nm, "__xa_arch_x64_air")) {
      return xaJitHostKind(tail(symalist), true);
    } else {
      return xaJitHostKind(tail(symalist), airX64P);
    }
  }
}

/**
 * Compile user forms into a relocatable W^X JIT code/data payload at `jitvbase`, routed by the host runtime's
 * `rt_jit_symtab` marker. Only the legacy path needs an assembler label map here.
 */
/** @caps (!jit !io !try) */
export function xaJitCompile(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  switch (xaJitHostKind(symalist, null)) {
    case sym("air-a64"):
    {
      return xaBeA64CompileJit(forms, symalist, jitvbase);
    }
    case sym("air-x64"):
    {
      return xaBeX64CompileJit(forms, symalist, jitvbase);
    }
    default:
    {
      const seedtbl = xaBuildSymTblLoop(symalist, null);
      const uforms = xaExpandUserMacros(forms);
      const mforms = xaPrepFormsWith(uforms, xaFormsUseStdP([uforms]));
      const noTc = xaCliNoTypecheckP();
      const strictTc = xaCliStrictTypesP();
      const mod0a = xaCmodNew();
      const mod0 = (
        (al_truthy(noTc) || al_truthy(strictTc))
          ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
          : mod0a
      );
      const mod1 = xaScanTopLoopPre(mforms, mod0);
      const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), null)), null);
      const mod1f = xaInferFixparams(mod1s);
      const mod1ty = xaInferTypesMod(mod1f);
      const inltbl = xaBuildInlineTblMod(mod1ty, null);
      const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
      const sst0 = xaStreamNew(0n, seedtbl);
      const dpr = xaStreamCompileDefuns(xaCmodXcmfunord(mod1b), mod1b, jitvbase, sst0);
      const ipr = xaStreamCompileInitAs("xa_init_program", head(dpr), jitvbase, tail(dpr));
      const modf = head(ipr);
      const sstf = tail(ipr);
      const udata = xaBuildUserData(modf);
      return xaStreamFinishJit(sstf, udata, jitvbase);
    }
  }
}

/**
 * Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
 * source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
 * deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
 * minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
 * nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
 * capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
 * Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
 * list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
 * total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
 * form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
 * captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
 * the captured references). Worst-case compile time at the limits is
 * ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
 */
export function xaSbxPushKids(x: unknown, d: unknown, ld: unknown, inq: unknown, wlim: unknown, n: unknown, syms: unknown, stk: unknown): unknown {
  if (pairp(x)) {
    if ((n >= wlim)) {
      return "wide";
    } else {
      const stk1 = (pairp(head(x)) ? cons([head(x), d, ld, inq], stk) : stk);
      const syms1 = (symbolp(head(x)) ? (syms + 1n) : syms);
      return xaSbxPushKids(tail(x), d, ld, inq, wlim, (n + 1n), syms1, stk1);
    }
  } else {
    return [stk, n, syms];
  }
}

/** Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards. */
export function xaSbxHeadIs(form: unknown, nm: unknown): unknown {
  if (pairp(form)) {
    const hd = head(form);
    if (symbolp(hd)) {
      return al_equal(String(hd), nm);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget. */
export function xaSbxArithHeadP(form: unknown): unknown {
  if (al_truthy(xaSbxHeadIs(form, "+"))) {
    return true;
  } else if (al_truthy(xaSbxHeadIs(form, "-"))) {
    return true;
  } else {
    return xaSbxHeadIs(form, "*");
  }
}

/** Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits. */
export function xaSbxMsgShape(): unknown {
  return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)";
}

/** Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits. */
export function xaSbxMsgCost(): unknown {
  return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)";
}

/** Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node. */
export function xaSbxStep(r: unknown, form: unknown, ld: unknown, tot: unknown, wtot: unknown, lw: unknown, maxd: unknown): unknown {
  const tot2 = (tot + nth(1n, r));
  if ((tot2 > 10000n)) {
    return xaSbxMsgShape();
  } else {
    const argc = (nth(1n, r) - 1n);
    const w2 = (al_truthy(xaSbxArithHeadP(form)) ? (wtot + (argc * argc)) : wtot);
    const lw2 = (lw + (ld * nth(2n, r)));
    if ((w2 > 131072n)) {
      return xaSbxMsgCost();
    } else if ((lw2 > 1500n)) {
      return xaSbxMsgCost();
    } else {
      return xaSbxDepthLoop(head(r), maxd, tot2, w2, lw2);
    }
  }
}

/** Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input. */
export function xaSbxDepthLoop(stk: unknown, maxd: unknown, tot: unknown, wtot: unknown, lw: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const form = head(top);
    const d = nth(1n, top);
    const ld = (nth(2n, top) + (al_truthy(xaSbxHeadIs(form, "lambda")) ? 1n : 0n));
    const inq = al_or(nth(3n, top), () => xaSbxHeadIs(form, "quote"));
    if ((d > maxd)) {
      return xaSbxMsgShape();
    } else if ((ld > 24n)) {
      return xaSbxMsgCost();
    } else {
      const r = xaSbxPushKids(form, (d + 1n), ld, inq, (al_truthy(inq) ? 4096n : 2048n), 0n, 0n, tail(stk));
      if (stringp(r)) {
        return xaSbxMsgShape();
      } else {
        return xaSbxStep(r, form, ld, tot, wtot, lw, maxd);
      }
    }
  }
}

/** Validate sandbox source shape and compile-cost limits before running macro expansion or codegen. */
export function xaSbxCheckDepth(forms: unknown): unknown {
  const r = xaSbxDepthLoop([[forms, 0n, 0n, null]], 256n, 0n, 0n, 0n);
  if (stringp(r)) {
    throw new Error(r);
  } else {
    return true;
  }
}

/**
 * Hardened sandbox JIT compiler enforcing AST shape/cost limits, purity, capability isolation, fuel checks, and
 * no-defmacro rules, routed like `xa-jit-compile` (AIR AArch64, AIR x86-64 on air-m4b hosts, else legacy x86-64).
 */
/** @caps !io */
export function xaJitCompileSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  switch (xaJitHostKind(symalist, null)) {
    case sym("air-a64"):
    {
      return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps);
    }
    case sym("air-x64"):
    {
      return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps);
    }
    default:
    {
      const seedtbl = xaBuildSymTblLoop(symalist, null);
      const forms = xaNormVecLits(forms0);
      const _dchk = xaSbxCheckDepth(forms);
      const _chk = xaCheckNoInternalOps(forms);
      const _pchk = xaCheckPureSyntax(forms);
      const _sbok = xaSbValidateAst(forms);
      const _nchk = xaModChkNestedModimp(forms);
      const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModules(forms) : forms);
      const _nomac = (
        al_truthy(xaUmacHasDefmacroP(mforms))
          ? (() => { throw new Error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first"); })()
          : true
      );
      const expanded = xaExpandMacrosLim(mforms, 20000n);
      const _dchk2 = xaSbxCheckDepth(expanded);
      const _nstd = xaSbCheckNoStdRedef(expanded);
      const pforms = xaAppendFast(xaPrepStdForms(expanded), expanded);
      const cspec = xaSandboxCapsSpec(caps);
      const cf = xaCflagsWithTc([null, cspec, true], xaCliNoTypecheckDirectP(), xaCliStrictTypesDirectP());
      const mod0a = xaCmodNew();
      const mod0 = xaCmodUpd(mod0a, _pure, true, _o2, [null, null, null, cf]);
      const mod1 = xaScanTopLoop(pforms, mod0);
      const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true));
      const mod1s = xaShakeMod(mod1u, null);
      const mod1c = xaCheckCapsMod(mod1s);
      const mod1f = xaInferFixparams(mod1c);
      const mod1ty = xaInferTypesMod(mod1f);
      const inltbl = null;
      const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
      const sst0 = xaStreamNew(0n, seedtbl);
      const dpr = xaStreamCompileDefuns(xaCmodXcmfunord(mod1b), mod1b, jitvbase, sst0);
      const ipr = xaStreamCompileInitAs("xa_init_program", head(dpr), jitvbase, tail(dpr));
      const modf = head(ipr);
      const sstf = tail(ipr);
      const udata = xaBuildUserData(modf);
      return xaStreamFinishJit(sstf, udata, jitvbase);
    }
  }
}

/** Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external. */
export function xaXaoTextRel5(opc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextLoop(rem, (pos + 5n), tbl, cons(xaPk1U32(opc, 0n), chs), defs, cons(cons((pos + 1n), lbl), rels));
  } else {
    return xaXaoTextLoop(rem, (pos + 5n), tbl, xaEncRel5Raw(opc, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations. */
export function xaXaoTextJcc(cc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextJccExt(cc, lbl, pos, rem, tbl, chs, defs, rels);
  } else {
    return xaXaoTextLoop(rem, (pos + 6n), tbl, xaEncJccRaw(cc, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry. */
export function xaXaoTextJccExt(cc: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  const ccnum = xaCcCode(cc);
  const opc2 = (128n + ccnum);
  const pk = xaPk2U32(15n, opc2, 0n);
  return xaXaoTextLoop(rem, (pos + 6n), tbl, cons(pk, chs), defs, cons(cons((pos + 2n), lbl), rels));
}

/** Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external. */
export function xaXaoTextRipop(opc: unknown, r: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(lbl, tbl))))) {
    return xaXaoTextRipopExt(opc, r, lbl, pos, rem, tbl, chs, defs, rels);
  } else {
    return xaXaoTextLoop(rem, (pos + 7n), tbl, xaEncRipopRaw(opc, r, lbl, pos, tbl, chs), defs, rels);
  }
}

/** Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry. */
export function xaXaoTextRipopExt(opc: unknown, r: unknown, lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(r), 0n, 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 5n);
  const pk = xaPk3U32(rex, opc, mrm, 0n);
  return xaXaoTextLoop(rem, (pos + 7n), tbl, cons(pk, chs), defs, cons(cons((pos + 3n), lbl), rels));
}

/** Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations. */
export function xaXaoTextLoop(insts: unknown, pos: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((insts === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rels)];
  } else {
    const ins = head(insts);
    const rem = tail(insts);
    const op = head(ins);
    if (al_equal(op, 0n)) {
      return xaXaoTextLbl(nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 7n)) {
      return xaXaoTextRel5(233n, nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 9n)) {
      return xaXaoTextRel5(232n, nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 5n)) {
      return xaXaoTextJcc(nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 15n)) {
      return xaXaoTextRipop(141n, nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 16n)) {
      return xaXaoTextRipop(139n, nth(1n, ins), nth(2n, ins), pos, rem, tbl, chs, defs, rels);
    } else if (al_equal(op, 17n)) {
      return xaXaoTextRipop(137n, nth(2n, ins), nth(1n, ins), pos, rem, tbl, chs, defs, rels);
    } else {
      const sz = xaInstSize(ins, pos);
      const nchs = xaEncInstRaw(ins, pos, tbl, chs);
      return xaXaoTextLoop(rem, (pos + sz), tbl, nchs, defs, rels);
    }
  }
}

/** Record a string-named label's `.text` byte offset into the XAO symbol-definition list. */
export function xaXaoTextLbl(lbl: unknown, pos: unknown, rem: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if (stringp(lbl)) {
    return xaXaoTextLoop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels);
  } else {
    return xaXaoTextLoop(rem, pos, tbl, chs, defs, rels);
  }
}

/** Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations. */
export function xaXaoEncTextChs(codeinsts: unknown): unknown {
  const rel = xaRelaxCodeChunk(codeinsts, 0n, 0n, null);
  const tbl = nth(1n, rel);
  const rcode = nth(2n, rel);
  return xaXaoTextLoop(rcode, 0n, tbl, null, null, null);
}

/** Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects. */
export function xaXaoEncText(codeinsts: unknown): unknown {
  const r = xaXaoEncTextChs(codeinsts);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects. */
export function xaXaoEncTextBin(codeinsts: unknown): unknown {
  const r = xaXaoEncTextChs(codeinsts);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/** Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations. */
export function xaXaoDataLoop(insts: unknown, pos: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((insts === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rels)];
  } else {
    const ins = head(insts);
    const rem = tail(insts);
    const op = head(ins);
    if (al_equal(op, 0n)) {
      return xaXaoDataLbl(nth(1n, ins), pos, rem, chs, defs, rels);
    } else if (al_equal(op, 47n)) {
      return xaXaoDataLoop(rem, (pos + 8n), cons(-8n, chs), defs, cons(cons(pos, nth(1n, ins)), rels));
    } else {
      const sz = xaInstSize(ins, pos);
      const nchs = xaEncInstRaw(ins, pos, null, chs);
      return xaXaoDataLoop(rem, (pos + sz), nchs, defs, rels);
    }
  }
}

/** Record a string-named label's data-section byte offset into the XAO symbol-definition list. */
export function xaXaoDataLbl(lbl: unknown, pos: unknown, rem: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if (stringp(lbl)) {
    return xaXaoDataLoop(rem, pos, chs, cons(cons(lbl, pos), defs), rels);
  } else {
    return xaXaoDataLoop(rem, pos, chs, defs, rels);
  }
}

/** Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations. */
export function xaXaoEncDataChs(datainsts: unknown): unknown {
  const dnorm = xaNormInsts(datainsts);
  return xaXaoDataLoop(dnorm, 0n, null, null, null);
}

/** Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects. */
export function xaXaoEncData(datainsts: unknown): unknown {
  const r = xaXaoEncDataChs(datainsts);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects. */
export function xaXaoEncDataBin(datainsts: unknown): unknown {
  const r = xaXaoEncDataChs(datainsts);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/**
 * XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
 * (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
 */
export function xaXaoEscRep(c: unknown): unknown {
  if (al_equal(c, 92n)) {
    return "\\\\";
  } else if (al_equal(c, 32n)) {
    return "\\s";
  } else if (al_equal(c, 9n)) {
    return "\\t";
  } else if (al_equal(c, 10n)) {
    return "\\n";
  } else if (al_equal(c, 13n)) {
    return "\\r";
  } else {
    return null;
  }
}

/** Iteratively escape whitespace/backslash characters in an XAO1 symbol token. */
export function xaXaoEscLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaJoinRev(cons(al_sub(s, start, n), acc));
  } else {
    const r = xaXaoEscRep(al_at(s, i));
    if ((r === null)) {
      return xaXaoEscLoop(s, (i + 1n), n, start, acc);
    } else {
      return xaXaoEscLoop(s, (i + 1n), n, (i + 1n), cons(r, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`). */
export function xaXaoEsc(s: unknown): unknown {
  if (al_equal(al_len(s), 0n)) {
    return "\\e";
  } else {
    return xaXaoEscLoop(s, 0n, al_len(s), 0n, null);
  }
}

/** Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines. */
export function xaXaoFmtDefs(tag: unknown, defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const ln = xaCat5(tag, " ", xaXaoEsc(head(d)), " ", (String(tail(d)) + "\n"));
    return xaXaoFmtDefs(tag, tail(defs), cons(ln, acc));
  }
}

/** Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines. */
export function xaXaoFmtRels(tag: unknown, rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return acc;
  } else {
    const r = head(rels);
    const ln = xaCat5(tag, " ", String(head(r)), " ", (xaXaoEsc(tail(r)) + "\n"));
    return xaXaoFmtRels(tag, tail(rels), cons(ln, acc));
  }
}

/** Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines. */
export function xaXaoFmtExports(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const arity = nth(1n, frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const p1 = xaCat4("EXPORT ", xaXaoEsc(fname), " ", xaXaoEsc(clbl));
    const p2 = xaCat5(" ", xaXaoEsc(elbl), " ", String(arity), "\n");
    return xaXaoFmtExports(tail(names), mod, cons((p1 + p2), acc));
  }
}

/** Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs. */
export function xaXaoExtractUserTextEnd(defs: unknown, lbl: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return cons(null, reverse(acc));
  } else {
    const d = head(defs);
    if (al_equal(head(d), lbl)) {
      return cons(tail(d), xaRevPrepend(acc, tail(defs)));
    } else {
      return xaXaoExtractUserTextEnd(tail(defs), lbl, cons(d, acc));
    }
  }
}

/** Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`). */
export function xaXaoFmtBtblFuns(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const ln = xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n");
    return xaXaoFmtBtblFuns(tail(names), mod, cons(ln, acc));
  }
}

/** Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions. */
export function xaXaoFmtBtblLams(items: unknown, mod: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
      if ((fid === null)) {
        return xaXaoFmtBtblLams(tail(items), mod, acc);
      } else {
        const elbl = xaObjSym("xen_", fid, mod);
        const ln = xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n");
        return xaXaoFmtBtblLams(tail(items), mod, cons(ln, acc));
      }
    } else {
      return xaXaoFmtBtblLams(tail(items), mod, acc);
    }
  }
}

/** Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded. */
export function xaXaoFmtUserTextEnd(ute: unknown, acc: unknown): unknown {
  if ((ute === null)) {
    return acc;
  } else {
    return cons(xaCat3("USER_TEXT_END ", String(ute), "\n"), acc);
  }
}

/** Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata. */
export function xaXaoPuMask(pu: unknown, idx: unknown, acc: unknown): unknown {
  if ((pu === null)) {
    return acc;
  } else {
    const nacc = (((idx < 60n) && (!(head(pu) === null))) ? (acc | al_wrap((1n << (idx & 63n)))) : acc);
    return xaXaoPuMask(tail(pu), (idx + 1n), nacc);
  }
}

/** Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters. */
export function xaXaoFmtUniqExports(names: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const uhit = (
      (utbl === null)
        ? null
        : (() => {
          const h1 = xaSbGet(fname, utbl);
          if ((h1 === null)) {
            return xaSbGet(stringDowncase(fname), utbl);
          } else {
            return h1;
          }
        })()
    );
    if (((uhit === null) || (tail(uhit) === null))) {
      return xaXaoFmtUniqExports(tail(names), utbl, acc);
    } else {
      const umask = xaXaoPuMask(head(tail(uhit)), 0n, 0n);
      if ((umask > 0n)) {
        const ln = xaCat5("UNIQ_EXPORT ", xaXaoEsc(stringDowncase(fname)), " ", String(umask), "\n");
        return xaXaoFmtUniqExports(tail(names), utbl, cons(ln, acc));
      } else {
        return xaXaoFmtUniqExports(tail(names), utbl, acc);
      }
    }
  }
}

/** Insertion-sort helper placing a `(key . val)` pair in lexicographical key order. */
export function xaXaoInsPairLoop<V>(p: [string, V], xs: XaCompStrAlist<V>, revpfx: XaCompStrAlist<V>): XaCompStrAlist<V> {
  if (((xs === null) || (xaStrCmp(head(p), head(head(xs))) <= 0n))) {
    return xaRevPrepend(revpfx, cons(p, xs));
  } else {
    return xaXaoInsPairLoop(p, tail(xs), cons(head(xs), revpfx));
  }
}

/** Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible. */
export function xaXaoSortPairs<V>(xs: XaCompStrAlist<V>, acc: XaCompStrAlist<V>): XaCompStrAlist<V> {
  if ((xs === null)) {
    return acc;
  } else {
    return xaXaoSortPairs(tail(xs), xaXaoInsPairLoop(head(xs), acc, null));
  }
}

/** Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map. */
export function xaXaoCollectCheckedUniq(ks: unknown, globs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (((al_len(k) >= 6n) && al_equal(al_sub(k, 0n, 5n), " ?xu "))) {
      const vhit = xaSbGet(k, globs);
      const umask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(umask) && (umask > 0n))) {
        return xaXaoCollectCheckedUniq(tail(ks), globs, cons(cons(al_sub(k, 5n, al_len(k)), umask), acc));
      } else {
        return xaXaoCollectCheckedUniq(tail(ks), globs, acc);
      }
    } else {
      return xaXaoCollectCheckedUniq(tail(ks), globs, acc);
    }
  }
}

/** Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines. */
export function xaXaoEmitUniqChecked(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    const ln = xaCat5("UNIQ_CHECKED ", xaXaoEsc(head(p)), " ", String(tail(p)), "\n");
    return xaXaoEmitUniqChecked(tail(pairs), cons(ln, acc));
  }
}

/** Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs. */
export function xaXaoFmtUniqChecked(mod: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return acc;
  } else {
    const pairs = xaXaoCollectCheckedUniq(mapKeys(globs), globs, null);
    if ((pairs === null)) {
      return acc;
    } else {
      return xaXaoEmitUniqChecked(xaXaoSortPairs(pairs, null), acc);
    }
  }
}

/** Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask. */
export function xaXaoFmtCapExports(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const low = stringDowncase(fname);
    const globs = xaCmodXcmglobs(mod);
    const xhit = ((globs === null) ? null : xaSbGet((" ?xf " + low), globs));
    const xmask = ((xhit === null) ? 0n : tail(xhit));
    const fchit = xaSbGet(fname, xaCmodFncaps(mod));
    const dcaps = (((fchit === null) || (tail(fchit) === null)) ? null : head(tail(fchit)));
    const cmask = (xmask | xaCapsToMask(dcaps));
    if ((cmask > 0n)) {
      const ln = xaCat5("CAP_EXPORT ", xaXaoEsc(low), " ", String(cmask), "\n");
      return xaXaoFmtCapExports(tail(names), mod, cons(ln, acc));
    } else {
      return xaXaoFmtCapExports(tail(names), mod, acc);
    }
  }
}

/** Collect `?xc <name>` cross-module capability masks checked against external callees. */
export function xaXaoCollectCheckedCaps(ks: unknown, globs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (((al_len(k) >= 6n) && al_equal(al_sub(k, 0n, 5n), " ?xc "))) {
      const vhit = xaSbGet(k, globs);
      const cmask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(cmask) && (cmask > 0n))) {
        return xaXaoCollectCheckedCaps(tail(ks), globs, cons(cons(al_sub(k, 5n, al_len(k)), cmask), acc));
      } else {
        return xaXaoCollectCheckedCaps(tail(ks), globs, acc);
      }
    } else {
      return xaXaoCollectCheckedCaps(tail(ks), globs, acc);
    }
  }
}

/** Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines. */
export function xaXaoEmitCapChecked(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    const ln = xaCat5("CAP_CHECKED ", xaXaoEsc(head(p)), " ", String(tail(p)), "\n");
    return xaXaoEmitCapChecked(tail(pairs), cons(ln, acc));
  }
}

/** Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees. */
export function xaXaoFmtCapChecked(mod: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return acc;
  } else {
    const pairs = xaXaoCollectCheckedCaps(mapKeys(globs), globs, null);
    if ((pairs === null)) {
      return acc;
    } else {
      return xaXaoEmitCapChecked(xaXaoSortPairs(pairs, null), acc);
    }
  }
}

/** Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals. */
export function xaXaoFmtGlobFlag(mod: unknown, key: unknown, line: unknown, acc: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  const hit = ((globs === null) ? null : xaSbGet(key, globs));
  if (((!(hit === null)) && al_equal(tail(hit), 1n))) {
    return cons(line, acc);
  } else {
    return acc;
  }
}

/** Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`. */
export function xaXaoFormat(objid: unknown, initsym: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, userTextEnd: unknown): unknown {
  const a0 = cons(xaCat3("XAO1 ", objid, "\n"), null);
  const a1 = cons(xaCat3("INIT ", initsym, "\n"), a0);
  const a2 = cons(xaCat3("TEXT_LEN ", String(head(tres)), "\n"), a1);
  const a3 = cons(xaCat3("TEXT_HEX ", nth(1n, tres), "\n"), a2);
  const a4 = xaXaoFmtDefs("TEXT_DEF", nth(2n, tres), a3);
  const a5 = xaXaoFmtRels("TEXT_REL32", nth(3n, tres), a4);
  const a6 = cons(xaCat3("GDATA_LEN ", String(head(gres)), "\n"), a5);
  const a7 = cons(xaCat3("GDATA_HEX ", nth(1n, gres), "\n"), a6);
  const a8 = xaXaoFmtDefs("GDATA_DEF", nth(2n, gres), a7);
  const a8b = cons(xaCat3("MDATA_LEN ", String(head(mres)), "\n"), a8);
  const a8c = cons(xaCat3("MDATA_HEX ", nth(1n, mres), "\n"), a8b);
  const a8d = xaXaoFmtDefs("MDATA_DEF", nth(2n, mres), a8c);
  const a9 = cons(xaCat3("CDATA_LEN ", String(head(cres)), "\n"), a8d);
  const a10 = cons(xaCat3("CDATA_HEX ", nth(1n, cres), "\n"), a9);
  const a11 = xaXaoFmtDefs("CDATA_DEF", nth(2n, cres), a10);
  const a12 = xaXaoFmtRels("CDATA_REL64", nth(3n, cres), a11);
  const a13 = xaXaoFmtExports(expnames, mod, a12);
  const a13b = xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13);
  const a13c = xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b);
  const a13d = xaXaoFmtUserTextEnd(userTextEnd, a13c);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const __th_1 = a13d;
  const __th_2 = xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1);
  const __th_3 = xaXaoFmtUniqChecked(mod, __th_2);
  const __th_4 = xaXaoFmtCapExports(pubs, mod, __th_3);
  const __th_5 = xaXaoFmtCapChecked(mod, __th_4);
  const __th_6 = xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
  const __th_7 = xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
  const __th_8 = cons("END\n", __th_7);
  return xaJoinRev(__th_8);
}

/** Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks. */
export function xaXaoSeedExterns(extlist: unknown, mod: unknown): unknown {
  if ((extlist === null)) {
    return mod;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const rest = (pairp(raw) ? tail(raw) : 0n);
    const umask = (pairp(rest) ? head(rest) : rest);
    const cmask0 = (pairp(rest) ? tail(rest) : 0n);
    const cmask = (numberp(cmask0) ? cmask0 : 0n);
    const nm = xaXaoExtName(sym_2);
    if (al_equal(ar, -2n)) {
      throw new Error(("Pure error: extern mutable globals are not supported: " + nm));
    } else {
      const rec = [0n, ar, null, null];
      const nfuns = xaSbPut(nm, rec, xaCmodXcmfuns(mod));
      const nglobs0 = (
        ((ar > 0n) && numberp(umask) && (umask > 0n))
          ? xaSbPut((" ?xu " + nm), umask, xaCmodXcmglobs(mod))
          : xaCmodXcmglobs(mod)
      );
      const nglobs = xaSbPut((" ?xc " + nm), cmask, nglobs0);
      const mod2 = xaCmodUpd(mod, _funs, nfuns, _globs, nglobs);
      return xaXaoSeedExterns(tail(extlist), mod2);
    }
  }
}

/** Normalize an external symbol or string name to lowercase for XAO extern table lookup. */
export function xaXaoExtName(sym_2: unknown): unknown {
  if (symbolp(sym_2)) {
    return stringDowncase(String(sym_2));
  } else {
    return stringDowncase(sym_2);
  }
}

/** Emit stdlib runtime-bridge hooks into an XAO unit when forced or when the unit defines `xa-std-parse-lisp`. */
export function xaXaoOptHooks(mod: unknown, force_2: unknown): unknown {
  if (al_truthy(force_2)) {
    return xaEmitStdlibHooksIn(mod);
  } else {
    const hit = xaSbGet("xa-std-parse-lisp", xaCmodXcmfuns(mod));
    if ((hit === null)) {
      return mod;
    } else if ((head(tail(hit)) > 0n)) {
      return xaEmitStdlibHooksIn(mod);
    } else {
      return mod;
    }
  }
}

/** Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads. */
export function xaZeroBytesLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else if ((n >= 8n)) {
    return xaZeroBytesLoop(al_wrap((n - 8n)), cons(bytesU64(0n), acc));
  } else if ((n >= 4n)) {
    return xaZeroBytesLoop(al_wrap((n - 4n)), cons(bytesU32(0n), acc));
  } else {
    return xaZeroBytesLoop(al_wrap((n - 1n)), cons(bytesByte(0n), acc));
  }
}

/** Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks. */
export function xaPkBytesLoop(val: unknown, cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else if ((cnt >= 4n)) {
    return xaPkBytesLoop((val >> 32n), al_wrap((cnt - 4n)), cons(bytesU32((val & 4294967295n)), acc));
  } else {
    return xaPkBytesLoop((val >> 8n), al_wrap((cnt - 1n)), cons(bytesByte((val & 255n)), acc));
  }
}

/** Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string. */
export function xaChunksToBytesLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const ch = head(xs);
    if (stringp(ch)) {
      return xaChunksToBytesLoop(tail(xs), cons(ch, acc));
    } else if ((ch < 0n)) {
      return xaChunksToBytesLoop(tail(xs), xaZeroBytesLoop((0n - ch), acc));
    } else {
      const cnt = (ch >> 56n);
      if ((cnt === 4n)) {
        return xaChunksToBytesLoop(tail(xs), cons(bytesU32((ch & 4294967295n)), acc));
      } else {
        return xaChunksToBytesLoop(tail(xs), xaPkBytesLoop(ch, cnt, acc));
      }
    }
  }
}

/** Entry point materializing an assembler chunk list into a contiguous raw binary string. */
export function xaChunksToBytes(xs: unknown): unknown {
  return xaChunksToBytesLoop(xs, null);
}

/** Decode one ASCII hexadecimal character into its 0..15 nibble value. */
export function xaXao6HexNib(c: unknown): unknown {
  if (((c >= 48n) && (c <= 57n))) {
    return al_wrap((c - 48n));
  } else if (((c >= 97n) && (c <= 102n))) {
    return al_wrap((c - 87n));
  } else if (((c >= 65n) && (c <= 70n))) {
    return al_wrap((c - 55n));
  } else {
    throw new Error("Invalid hex digit in XAO7");
  }
}

/** Decode the trailing `< 4` bytes of a hex string into raw bytes. */
export function xaXao6HexDecTail(s: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const hi = xaXao6HexNib(al_at(s, i));
    const lo = xaXao6HexNib(al_at(s, al_wrap((i + 1n))));
    return xaXao6HexDecTail(s, al_wrap((i + 2n)), end, cons(bytesByte((al_wrap((hi << 4n)) | lo)), acc));
  }
}

/** Fast-path decode 8 hex characters at a time into little-endian 32-bit binary chunks. */
export function xaXao6HexDecU32(s: unknown, i: unknown, lim: unknown, end: unknown, acc: unknown): unknown {
  if ((i > lim)) {
    return xaXao6HexDecTail(s, i, end, acc);
  } else {
    const b0 = (al_wrap((xaXao6HexNib(al_at(s, i)) << 4n)) | xaXao6HexNib(al_at(s, al_wrap((i + 1n)))));
    const b1 = (al_wrap((xaXao6HexNib(al_at(s, al_wrap((i + 2n)))) << 4n)) | xaXao6HexNib(al_at(s, al_wrap((i + 3n)))));
    const b2 = (al_wrap((xaXao6HexNib(al_at(s, al_wrap((i + 4n)))) << 4n)) | xaXao6HexNib(al_at(s, al_wrap((i + 5n)))));
    const b3 = (al_wrap((xaXao6HexNib(al_at(s, al_wrap((i + 6n)))) << 4n)) | xaXao6HexNib(al_at(s, al_wrap((i + 7n)))));
    const w = (b0 | (al_wrap((b1 << 8n)) | (al_wrap((b2 << 16n)) | al_wrap((b3 << 24n)))));
    return xaXao6HexDecU32(s, al_wrap((i + 8n)), lim, end, cons(bytesU32(w), acc));
  }
}

/** Decode an even-length hexadecimal string into a raw byte string. */
export function xaXao6HexDecode(s: unknown): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return "";
  } else {
    return xaXao6HexDecU32(s, 0n, al_wrap((n - 8n)), n, null);
  }
}

/** Lexicographically compare two strings byte-by-byte up to `lim`. */
export function xaXao6StrCmpLoop(a: unknown, b: unknown, i: unknown, lim: unknown): unknown {
  if ((i >= lim)) {
    return 0n;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca === cb)) {
      return xaXao6StrCmpLoop(a, b, al_wrap((i + 1n)), lim);
    } else if ((ca < cb)) {
      return -1n;
    } else {
      return 1n;
    }
  }
}

/** Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting. */
export function xaXao6StrLt(a: unknown, b: unknown): unknown {
  const la = al_len(a);
  const lb = al_len(b);
  const lim = ((la < lb) ? la : lb);
  const c = xaXao6StrCmpLoop(a, b, 0n, lim);
  if ((c === 0n)) {
    return al_bool((la < lb));
  } else {
    return al_bool((c < 0n));
  }
}

/** Merge two sorted lists of strings in ascending lexicographical order. */
export function xaXao6MergeStr(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if (al_truthy(xaXao6StrLt(head(b), head(a)))) {
    return xaXao6MergeStr(a, tail(b), cons(head(b), acc));
  } else {
    return xaXao6MergeStr(tail(a), b, cons(head(a), acc));
  }
}

/** Perform one bottom-up natural merge-sort pass over sorted string runs. */
export function xaXao6MergeStrPass(runs: readonly XaCompStrList[], acc: readonly XaCompStrList[]): readonly XaCompStrList[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaXao6MergeStrPass(tail(tail(runs)), cons(xaXao6MergeStr(head(runs), head(tail(runs)), null), acc));
  }
}

/** Partition a string list into ascending runs for bottom-up natural merge sort. */
export function xaXao6RunsStr(xs: XaCompStrList, curRev: XaCompStrList, runs: readonly XaCompStrList[]): readonly XaCompStrList[] {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (!(al_truthy(xaXao6StrLt(x, head(curRev))))))) {
      return xaXao6RunsStr(tail(xs), cons(x, curRev), runs);
    } else {
      return xaXao6RunsStr(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge string runs until a single sorted list remains. */
export function xaXao6MsortStrRuns(runs: readonly XaCompStrList[]): XaCompStrList {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaXao6MsortStrRuns(xaXao6MergeStrPass(runs, null));
  }
}

/** Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps. */
export function xaXao6SortStrList(xs: XaCompStrList): XaCompStrList {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaXao6MsortStrRuns(xaXao6RunsStr(xs, null, null));
  }
}

/** Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`. */
export function xaXao6MergeFx<V>(a: XaCompFxAlist<V>, b: XaCompFxAlist<V>, acc: XaCompFxAlist<V>): XaCompFxAlist<V> {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(b)) < head(head(a)))) {
    return xaXao6MergeFx(a, tail(b), cons(head(b), acc));
  } else {
    return xaXao6MergeFx(tail(a), b, cons(head(a), acc));
  }
}

/** Perform one pairwise merge pass over sorted fixnum-keyed runs. */
export function xaXao6MergeFxPass<V>(runs: readonly XaCompFxAlist<V>[], acc: readonly XaCompFxAlist<V>[]): readonly XaCompFxAlist<V>[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaXao6MergeFxPass(tail(tail(runs)), cons(xaXao6MergeFx(head(runs), head(tail(runs)), null), acc));
  }
}

/** Split a fixnum-keyed pair list into ascending runs for natural merge sort. */
export function xaXao6RunsFx<V>(xs: XaCompFxAlist<V>, curRev: XaCompFxAlist<V>, runs: readonly XaCompFxAlist<V>[]): readonly XaCompFxAlist<V>[] {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (head(x) >= head(head(curRev))))) {
      return xaXao6RunsFx(tail(xs), cons(x, curRev), runs);
    } else {
      return xaXao6RunsFx(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Iteratively merge fixnum-keyed runs until one sorted list remains. */
export function xaXao6MsortFxRuns<V>(runs: readonly XaCompFxAlist<V>[]): XaCompFxAlist<V> {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaXao6MsortFxRuns(xaXao6MergeFxPass(runs, null));
  }
}

/** Sort relocation pairs ascending by byte offset via natural merge sort. */
export function xaXao6SortByCarFx<V>(xs: XaCompFxAlist<V>): XaCompFxAlist<V> {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaXao6MsortFxRuns(xaXao6RunsFx(xs, null, null));
  }
}

/** Detect whether a `.text` symbol table defines `_start` (identifying the runtime object). */
export function xaXao6HasStartDef(defs: unknown): unknown {
  if ((defs === null)) {
    return null;
  } else if (al_equal(head(head(defs)), "_start")) {
    return true;
  } else {
    return xaXao6HasStartDef(tail(defs));
  }
}

/** Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`. */
export function xaXao6ObjHasLocalPfx(objId: unknown): unknown {
  const n = al_len(objId);
  return (
    al_bool((n >= 3n)) &&
    (
      al_bool((!(al_equal(objId, "_runtime")))) &&
      (al_bool((al_at(objId, 0n) === 111n)) && al_bool((al_at(objId, al_wrap((n - 1n))) === 95n)))
    )
  );
}

/** Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label). */
export function xaXao6IsPrivateSym(sym_2: unknown, objId: unknown, hasPfx: unknown, isText: unknown): unknown {
  return al_or(
    (al_truthy(hasPfx) ? stringEqAt(sym_2, 0n, objId) : null),
    () => (al_truthy(isText) ? stringEqAt(sym_2, 0n, "xbody:") : null)
  );
}

/** Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`. */
export function xaXao6SplitDefsLoop(defs: unknown, objId: unknown, hasPfx: unknown, sec: unknown, secLen: unknown, locMap: unknown, gacc: unknown): unknown {
  if ((defs === null)) {
    return cons(((gacc === null) ? "" : bytesConcat(reverse(gacc))), locMap);
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) ||
      (off > secLen) ||
      (off >= 536870912n) ||
      (((sec === 1n) || (sec === 2n)) && (secLen === 0n)))) {
      throw new Error(("Object " + (objId + (": def " + (sym_2 + (" offset " + (String(off) + " out of range")))))));
    } else if (al_truthy(xaXao6IsPrivateSym(sym_2, objId, hasPfx, al_bool((sec === 0n))))) {
      const code = (2147483648n | (al_wrap((sec << 29n)) | off));
      return xaXao6SplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, mapPut(locMap, sym_2, code), gacc);
    } else {
      return xaXao6SplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, locMap, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))));
    }
  }
}

/** Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs. */
export function xaXao6SplitCdataDefsLoop(defs: unknown, objId: unknown, hasPfx: unknown, clen: unknown, locMap: unknown, xcloMap: unknown, gacc: unknown, xacc: unknown): unknown {
  if ((defs === null)) {
    return [
      ((gacc === null) ? "" : bytesConcat(reverse(gacc))),
      ((xacc === null) ? "" : bytesConcat(reverse(xacc))),
      locMap,
      xcloMap
    ];
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) || (off > clen) || (off >= 536870912n) || (clen === 0n))) {
      throw new Error(("Object " + (objId + (": CDATA_DEF " + (sym_2 + (" offset " + (String(off) + " out of range")))))));
    } else if (al_truthy(xaXao6IsPrivateSym(sym_2, objId, hasPfx, null))) {
      const code = (2147483648n | (1610612736n | off));
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, mapPut(locMap, sym_2, code), xcloMap, gacc, xacc);
    } else if (((al_len(sym_2) >= 5n) && al_truthy(stringEqAt(sym_2, 0n, "xclo:")))) {
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, mapPut(xcloMap, sym_2, off), gacc, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), xacc))));
    } else {
      return xaXao6SplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, xcloMap, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))), xacc);
    }
  }
}

/** Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3). */
export function xaXao6A64RelKind(tag: unknown): unknown {
  if (al_equal(tag, "TEXT_REL_A64_CALL26")) {
    return 0n;
  } else if (al_equal(tag, "TEXT_REL_A64_JUMP26")) {
    return 1n;
  } else if (al_equal(tag, "TEXT_REL_A64_ADR21")) {
    return 2n;
  } else if (al_equal(tag, "TEXT_REL_A64_ABS64")) {
    return 3n;
  } else {
    throw new Error(("Unknown AArch64 reloc tag: " + tag));
  }
}

/** Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`. */
export function xaXao6PackA64Trels(rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return reverse(acc);
  } else {
    const r = head(rels);
    const kind = xaXao6A64RelKind(nth(0n, r));
    const off = nth(1n, r);
    const sym_2 = nth(2n, r);
    if (((off >= 0n) && (off < 536870912n) && ((kind === 3n) || ((off & 3n) === 0n)))) {
      return xaXao6PackA64Trels(tail(rels), cons(cons((al_wrap((kind << 29n)) | off), sym_2), acc));
    } else {
      throw new Error(("Malformed AArch64 XAO7 text reloc offset: " + String(off)));
    }
  }
}

/** Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`. */
export function xaXao6InternRelsLoop(rels: unknown, locMap: unknown, smap: unknown, srev: unknown, cnt: unknown, out: unknown): unknown {
  if ((rels === null)) {
    return [reverse(out), smap, srev, cnt];
  } else {
    const r = head(rels);
    const off = head(r);
    const sym_2 = tail(r);
    const lv = locMap.get(sym_2);
    if (al_truthy(lv)) {
      return xaXao6InternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, lv), out));
    } else {
      const sv = smap.get(sym_2);
      if (al_truthy(sv)) {
        return xaXao6InternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, sv), out));
      } else {
        return xaXao6InternRelsLoop(tail(rels), locMap, mapPut(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1n)), cons(cons(off, cnt), out));
      }
    }
  }
}

/** Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records. */
export function xaXao6PackRelPairsLoop(rps: unknown, acc: unknown): unknown {
  if ((rps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = head(rps);
    return xaXao6PackRelPairsLoop(tail(rps), cons(bytesU32(tail(p)), cons(bytesU32(head(p)), acc)));
  }
}

/** Sort x86-64 relocations by offset and serialize them into `XAO7` binary format. */
export function xaXao6PackRelPairs(rps: unknown): unknown {
  if ((rps === null)) {
    return "";
  } else {
    return xaXao6PackRelPairsLoop(xaXao6SortByCarFx(rps), null);
  }
}

/** Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key. */
export function xaXao6TagOff29(rps: unknown, acc: unknown): unknown {
  if ((rps === null)) {
    return reverse(acc);
  } else {
    const p = head(rps);
    return xaXao6TagOff29(tail(rps), cons(cons((head(p) & 536870911n), p), acc));
  }
}

/** Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations. */
export function xaXao6UntagRelPairs(tagged: unknown, acc: unknown): unknown {
  if ((tagged === null)) {
    return reverse(acc);
  } else {
    return xaXao6UntagRelPairs(tail(tagged), cons(tail(head(tagged)), acc));
  }
}

/** Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format. */
export function xaXao6PackRelPairsA64(rps: unknown): unknown {
  if ((rps === null)) {
    return "";
  } else {
    return xaXao6PackRelPairsLoop(xaXao6UntagRelPairs(xaXao6SortByCarFx(xaXao6TagOff29(rps, null)), null), null);
  }
}

/** Serialize the deduplicated external relocation symbol table as length-prefixed binary strings. */
export function xaXao6PackSymsLoop(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = head(syms);
    return xaXao6PackSymsLoop(tail(syms), cons(s, cons(bytesU32(al_len(s)), acc)));
  }
}

/** Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible. */
export function xaXao6PackExportsLoop(names: unknown, mod: unknown, locMap: unknown, xcloMap: unknown, acc: unknown): unknown {
  if ((names === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const fn = head(names);
    const frec = tail(xaSbGet(fn, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const ar = nth(1n, frec);
    const clo = xaCloLblOf(fid, fn, mod);
    const cstr = xaObjSym("xen_", fid, mod);
    const a0 = cons(fn, cons(bytesU32(al_len(fn)), acc));
    const xoff = xcloMap.get(clo);
    const a1 = (
      al_truthy(xoff)
        ? cons(bytesU32(xoff), a0)
        : cons(clo, cons(bytesU32(al_len(clo)), cons(bytesU32(4294967295n), a0)))
    );
    const lv = locMap.get(cstr);
    if ((al_truthy(lv) && (((lv >> 29n) & 3n) === 3n))) {
      const coff = (lv & 536870911n);
      return xaXao6PackExportsLoop(tail(names), mod, locMap, xcloMap, cons(bytesU32(ar), cons(bytesU32(coff), a1)));
    } else {
      return xaXao6PackExportsLoop(tail(names), mod, locMap, xcloMap, cons(bytesU32(ar), cons(cstr, cons(bytesU32(al_len(cstr)), cons(bytesU32(4294967295n), a1)))));
    }
  }
}

/** Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records. */
export function xaXao6PackU64MapLoop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList): string {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    return xaXao6PackU64MapLoop(tail(keys), mp, cons(bytesU64(mp.get(k)), cons(k, cons(bytesU32(al_len(k)), acc))));
  }
}

/** Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections. */
export function xaXao6PackU64Map(mp: XaCompU64Map): string {
  const keys = mapKeys(mp);
  if ((keys === null)) {
    return "";
  } else {
    return xaXao6PackU64MapLoop(xaXao6SortStrList(keys), mp, null);
  }
}

/** Collect exported functions' unique-parameter bitmasks into a map for `XAO7`. */
export function xaXao6CollectUexp(names: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const uhit = (
      (utbl === null)
        ? null
        : (() => {
          const h1 = xaSbGet(fname, utbl);
          if ((h1 === null)) {
            return xaSbGet(stringDowncase(fname), utbl);
          } else {
            return h1;
          }
        })()
    );
    if (((uhit === null) || (tail(uhit) === null))) {
      return xaXao6CollectUexp(tail(names), utbl, acc);
    } else {
      const umask = xaXaoPuMask(head(tail(uhit)), 0n, 0n);
      return xaXao6CollectUexp(tail(names), utbl, ((umask > 0n) ? mapPut(acc, stringDowncase(fname), umask) : acc));
    }
  }
}

/** Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization. */
export function xaXao6PairsToMap<V>(pairs: XaCompStrAlist<V>, mp: ReadonlyMap<string, V>): ReadonlyMap<string, V> {
  if ((pairs === null)) {
    return mp;
  } else {
    const p = head(pairs);
    return xaXao6PairsToMap(tail(pairs), mapPut(mp, stringDowncase(head(p)), tail(p)));
  }
}

/** Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`. */
export function xaXao6CollectUchk(mod: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return new Map();
  } else {
    return xaXao6PairsToMap(xaXaoCollectCheckedUniq(mapKeys(globs), globs, null), new Map());
  }
}

/** Collect exported functions' required capability bitmasks into a map for `XAO7`. */
export function xaXao6CollectCexp(names: unknown, mod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const low = stringDowncase(fname);
    const globs = xaCmodXcmglobs(mod);
    const xhit = ((globs === null) ? null : xaSbGet((" ?xf " + low), globs));
    const xmask = ((xhit === null) ? 0n : tail(xhit));
    const fchit = xaSbGet(fname, xaCmodFncaps(mod));
    const dcaps = (((fchit === null) || (tail(fchit) === null)) ? null : head(tail(fchit)));
    const cmask = (xmask | xaCapsToMask(dcaps));
    return xaXao6CollectCexp(tail(names), mod, ((cmask > 0n) ? mapPut(acc, low, cmask) : acc));
  }
}

/** Collect caller-checked extern capability bitmasks into a map for `XAO7`. */
export function xaXao6CollectCchk(mod: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return new Map();
  } else {
    return xaXao6PairsToMap(xaXaoCollectCheckedCaps(mapKeys(globs), globs, null), new Map());
  }
}

/** Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map. */
export function xaXao6GlobFlagP(mod: unknown, key: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  const hit = ((globs === null) ? null : xaSbGet(key, globs));
  return (al_bool((!(hit === null))) && al_equal(tail(hit), 1n));
}

/** Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing. */
export function xaXao7BuildCdataMap(defs: unknown, mp: unknown): unknown {
  if ((defs === null)) {
    return mp;
  } else {
    const d = head(defs);
    return xaXao7BuildCdataMap(tail(defs), mapPut(mp, head(d), tail(d)));
  }
}

/** Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name. */
export function xaXao7PackBtblField(sym_2: unknown, cmap: unknown, clen: unknown, need: unknown, acc: unknown): unknown {
  const off = cmap.get(sym_2);
  if ((!(off === null))) {
    if (((off >= 0n) && (al_wrap((off + need)) <= clen))) {
      return cons(bytesU32(off), acc);
    } else {
      throw new Error(("Malformed XAO7 BTBL local .cdata offset: " + sym_2));
    }
  } else {
    return cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(4294967295n), acc)));
  }
}

/** Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks. */
export function xaXao7PackBtblFuns(names: unknown, mod: unknown, cmap: unknown, clen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const frec = tail(xaSbGet(fname, xaCmodXcmfuns(mod)));
    const fid = head(frec);
    const clbl = xaCloLblOf(fid, fname, mod);
    const elbl = xaObjSym("xen_", fid, mod);
    const __th_1 = acc;
    const __th_2 = xaXao7PackBtblField(clbl, cmap, clen, 16n, __th_1);
    const __th_3 = xaXao7PackBtblField(elbl, cmap, clen, 1n, __th_2);
    return xaXao7PackBtblFuns(tail(names), mod, cmap, clen, __th_3);
  }
}

/** Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks. */
export function xaXao7PackBtblLams(items: unknown, mod: unknown, cmap: unknown, clen: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(head(it), 0n) && pairp(tail(it)) && stringp(nth(1n, it)))) {
      const clbl = nth(1n, it);
      const fid = xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod));
      if ((fid === null)) {
        return xaXao7PackBtblLams(tail(items), mod, cmap, clen, acc);
      } else {
        const elbl = xaObjSym("xen_", fid, mod);
        const __th_1 = acc;
        const __th_2 = xaXao7PackBtblField(clbl, cmap, clen, 16n, __th_1);
        const __th_3 = xaXao7PackBtblField(elbl, cmap, clen, 1n, __th_2);
        return xaXao7PackBtblLams(tail(items), mod, cmap, clen, __th_3);
      }
    } else {
      return xaXao7PackBtblLams(tail(items), mod, cmap, clen, acc);
    }
  }
}

/** Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps). */
export function xaXao7Format(objid: unknown, initsym: unknown, isRt: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, isA64: unknown, userTextEnd: unknown): unknown {
  const tb = nth(1n, tres);
  const tdefs = nth(2n, tres);
  const trels0 = nth(3n, tres);
  const gb = nth(1n, gres);
  const gdefs = nth(2n, gres);
  const mb = nth(1n, mres);
  const mdefs = nth(2n, mres);
  const cb = nth(1n, cres);
  const cdefs = nth(2n, cres);
  const crels = nth(3n, cres);
  const rt = (
    al_truthy(isRt)
      ? isRt
      : (
        al_equal(objid, "_runtime")
          ? true
          : (al_equal(objid, "rt") ? true : (al_equal(objid, "runtime") ? true : xaXao6HasStartDef(tdefs)))
      )
  );
  const hasPfx = ((!al_truthy(rt)) ? xaXao6ObjHasLocalPfx(objid) : null);
  const tdPr = xaXao6SplitDefsLoop(tdefs, objid, hasPfx, 0n, al_len(tb), new Map(), null);
  const gdPr = xaXao6SplitDefsLoop(gdefs, objid, hasPfx, 1n, al_len(gb), tail(tdPr), null);
  const mdPr = xaXao6SplitDefsLoop(mdefs, objid, hasPfx, 2n, al_len(mb), tail(gdPr), null);
  const cdRes = xaXao6SplitCdataDefsLoop(cdefs, objid, hasPfx, al_len(cb), tail(mdPr), new Map(), null, null);
  const lm4 = nth(2n, cdRes);
  const xcloMap = nth(3n, cdRes);
  const trels = (al_truthy(isA64) ? xaXao6PackA64Trels(trels0, null) : trels0);
  const ir1 = xaXao6InternRelsLoop(trels, lm4, new Map(), null, 0n, null);
  const ir2 = xaXao6InternRelsLoop(crels, lm4, nth(1n, ir1), nth(2n, ir1), nth(3n, ir1), null);
  const trBin = (al_truthy(isA64) ? xaXao6PackRelPairsA64(nth(0n, ir1)) : xaXao6PackRelPairs(nth(0n, ir1)));
  const crBin = xaXao6PackRelPairs(nth(0n, ir2));
  const srev2 = nth(2n, ir2);
  const rsBin = ((srev2 === null) ? "" : xaXao6PackSymsLoop(reverse(srev2), null));
  const exBin = ((expnames === null) ? "" : xaXao6PackExportsLoop(expnames, mod, lm4, xcloMap, null));
  const cmap = xaXao7BuildCdataMap(cdefs, new Map());
  const btAcc0 = xaXao7PackBtblFuns(xaCmodXcmfunord(mod), mod, cmap, al_len(cb), null);
  const btAcc1 = xaXao7PackBtblLams(xaCmodXcmdata(mod), mod, cmap, al_len(cb), btAcc0);
  const btBin = ((btAcc1 === null) ? "" : bytesConcat(reverse(btAcc1)));
  const uteU32 = ((userTextEnd === null) ? 4294967295n : userTextEnd);
  const tdBin = head(tdPr);
  const gdBin = head(gdPr);
  const mdBin = head(mdPr);
  const cdBin = nth(0n, cdRes);
  const xcBin = nth(1n, cdRes);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const ueBin = xaXao6PackU64Map(xaXao6CollectUexp(pubs, xaCmodUtbl(mod), new Map()));
  const ucBin = xaXao6PackU64Map(xaXao6CollectUchk(mod));
  const ceBin = xaXao6PackU64Map(xaXao6CollectCexp(pubs, mod, new Map()));
  const ccBin = xaXao6PackU64Map(xaXao6CollectCchk(mod));
  const effEsc = xaXao6GlobFlagP(mod, " ?xe ");
  const pureInd = xaXao6GlobFlagP(mod, " ?xi ");
  const initS = (al_truthy(initsym) ? initsym : "");
  const flags = ((al_truthy(rt) ? 1n : 0n) | ((al_truthy(initsym) ? 2n : 0n) | ((al_truthy(effEsc) ? 4n : 0n) | ((al_truthy(pureInd) ? 8n : 0n) | (al_truthy(isA64) ? 16n : 0n)))));
  return bytesConcat(
    [
      "XAO7",
      bytesU32(flags),
      bytesU32(al_len(objid)),
      bytesU32(al_len(initS)),
      bytesU32(al_len(tb)),
      bytesU32(al_len(gb)),
      bytesU32(al_len(mb)),
      bytesU32(al_len(cb)),
      bytesU32(al_len(tdBin)),
      bytesU32(al_len(gdBin)),
      bytesU32(al_len(mdBin)),
      bytesU32(al_len(cdBin)),
      bytesU32(al_len(trBin)),
      bytesU32(al_len(crBin)),
      bytesU32(al_len(rsBin)),
      bytesU32(al_len(exBin)),
      bytesU32(al_len(xcBin)),
      bytesU32(al_len(ueBin)),
      bytesU32(al_len(ucBin)),
      bytesU32(al_len(ceBin)),
      bytesU32(al_len(ccBin)),
      bytesU32(al_len(btBin)),
      bytesU32(uteU32),
      objid,
      initS,
      tb,
      gb,
      mb,
      cb,
      tdBin,
      gdBin,
      mdBin,
      cdBin,
      trBin,
      crBin,
      rsBin,
      exBin,
      xcBin,
      ueBin,
      ucBin,
      ceBin,
      ccBin,
      btBin
    ]
  );
}

/** Compile one x86-64 incremental module with externs and cross-module interface items into either `XAO1` text or `XAO7` binary. */
/** @caps (!jit !io !try) */
export function xaCompileXaoCoreFmt(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown, xao7P: unknown): unknown {
  const ifm = xaXifPickItemMetas(ifitems, null);
  const mforms = xaExpandProgramIf(forms0, ifm);
  const _pchk = xaCheckPureSyntax(mforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0b = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod0 = xaCmodUpd(mod0b, _objpfx, objid);
  const mod0e = xaXaoSeedExterns(extalist, mod0);
  const mod1a = xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e);
  const mod1 = (
    (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) === null))
      ? mod1a
      : xaXaoSeedExterns([cons("xa-std-proper-list-p", 1n)], mod1a)
  );
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null));
  const mod1s0 = xaShakeMod(mod1u, null);
  const mod1s = (
    al_eq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u))
      ? mod1s0
      : xaCheckFnCapsMod(mod1s0, null)
  );
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  const inltbl = xaBuildInlineTblMod(mod1ty, null);
  const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
  const mod2 = xaCompileDefunsLoop(xaCmodXcmfunord(mod1b), mod1b);
  const mod3 = xaCompileLambdasLoop(mod2);
  const btEndLbl = (objid + "xbt_end");
  const mod3b = xaEmit(mod3, label(btEndLbl));
  const mod4 = xaXaoOptHooks(mod3b, forcehooks);
  const initlbl = ("xa_init_" + objid);
  const mod5 = xaCompileInitProgramAs(initlbl, mod4);
  const optcode = xaPeepholeForMod(reverse(xaCmodXcmcode(mod5)), mod5);
  const tres0 = (al_truthy(xao7P) ? xaXaoEncTextBin(optcode) : xaXaoEncText(optcode));
  const utePr = xaXaoExtractUserTextEnd(nth(2n, tres0), btEndLbl, null);
  const userTextEnd = head(utePr);
  const tres = [nth(0n, tres0), nth(1n, tres0), tail(utePr), nth(3n, tres0)];
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3);
  const gres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(g4)) : xaXaoEncData(reverse(g4)));
  const m1 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, null);
  const mres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(m1)) : xaXaoEncData(reverse(m1)));
  const c1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, null);
  const c2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1);
  const c3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2);
  const c4 = xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3);
  const c5 = xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4);
  const cres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(c5)) : xaXaoEncData(reverse(c5)));
  const expnames = xaExportNamesFor(mod5);
  if (al_truthy(xao7P)) {
    return xaXao7Format(objid, initlbl, null, tres, gres, mres, cres, expnames, mod5, null, userTextEnd);
  } else {
    return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd);
  }
}

/** Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix. */
export function xaXaoStdConflict(std: unknown, defs: unknown): unknown {
  if ((std === null)) {
    return null;
  } else {
    const f = head(std);
    if ((pairp(f) && pairp(tail(f)) && symbolp(nth(1n, f)))) {
      const nm = stringDowncase(String(nth(1n, f)));
      if ((al_truthy(xaPrepStdNameP(nm)) && al_truthy(xaSbHasP(nm, defs)))) {
        return nm;
      } else {
        return xaXaoStdConflict(tail(std), defs);
      }
    } else {
      return xaXaoStdConflict(tail(std), defs);
    }
  }
}

/**
 * Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
 * self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
 */
export function xaXaoChkReservedDefs(forms: unknown): unknown {
  if ((xaXaoHasXaDefP(forms) === null)) {
    return true;
  } else {
    const defs = xaPrepUserStdDefs(forms, null);
    const std = xaStdEmbeddedForms();
    const pdef = xaPrepFirstPrivateDef(forms, xaPrepStdPrivateNames(std, null));
    const conflict = ((defs === null) ? null : xaXaoStdConflict(std, defs));
    if (al_truthy(pdef)) {
      throw new Error(("Reserved internal name: " + pdef));
    } else if ((al_truthy(conflict) && al_truthy(xaPrepStdMissing(std, defs)))) {
      throw new Error(("Reserved internal name: " + conflict));
    } else {
      return true;
    }
  }
}

/** Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`? */
export function xaXaoHasXaDefP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    const nm = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy(xaPrepDefHeadP(stringDowncase(String(head(f))))))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    const ns = ((nm === null) ? "" : stringDowncase(String(nm)));
    if (((al_len(ns) >= 3n) && al_equal(al_sub(ns, 0n, 3n), "xa-"))) {
      return true;
    } else {
      return xaXaoHasXaDefP(tail(forms));
    }
  }
}

/** Compile one x86-64 module into text-format `XAO1` object representation. */
/** @caps (!jit !io !try) */
export function xaCompileXaoCore(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoCoreFmt(forms0, objid, extalist, forcehooks, ifitems, null);
}

/** Compile one x86-64 module into compact binary `XAO7` object representation. */
/** @caps (!jit !io !try) */
export function xaCompileXao7Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoCoreFmt(forms0, objid, extalist, forcehooks, ifitems, true);
}

/** Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO1` text object. */
export function xaCompileRtXao(): unknown {
  const rtcode = reverse(xaRtEmitAllCodeOnto(null));
  const rtdata = reverse(xaRtEmitAllDataOnto(null));
  const tres = xaXaoEncText(rtcode);
  const gres = [0n, "", null, null];
  const mres = [0n, "", null, null];
  const cres = xaXaoEncData(rtdata);
  return xaXaoFormat("_runtime", "NONE", tres, gres, mres, cres, null, xaCmodNew(), 0n);
}

/** Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO7` binary object. */
export function xaCompileRtXao7(): unknown {
  const rtcode = reverse(xaRtEmitAllCodeOnto(null));
  const rtdata = reverse(xaRtEmitAllDataOnto(null));
  const tres = xaXaoEncTextBin(rtcode);
  const gres = [0n, "", null, null];
  const mres = [0n, "", null, null];
  const cres = xaXaoEncDataBin(rtdata);
  return xaXao7Format("_runtime", null, true, tres, gres, mres, cres, null, xaCmodNew(), null, 0n);
}

/** Compile the embedded standard library into a linkable `std_` `XAO1` text object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao(): unknown {
  return xaCompileXaoCore(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Compile the embedded standard library into a linkable `std_` `XAO7` binary object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao7(): unknown {
  return xaCompileXao7Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair. */
export function xaXaoChkExtalist(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    throw new Error("Malformed XAO externs list");
  } else {
    const e = head(xs);
    if ((!pairp(e))) {
      throw new Error("Malformed XAO externs entry");
    } else {
      const k = head(e);
      const v = tail(e);
      const kok = ((symbolp(k) && al_bool((!(k === null)))) || stringp(k));
      const vok = (numberp(v) ? true : ((pairp(v) && numberp(head(v))) ? (() => {
        const r = tail(v);
        return (numberp(r) || (pairp(r) && (numberp(head(r)) && numberp(tail(r)))));
      })() : null));
      if ((al_truthy(kok) && al_truthy(vok))) {
        return xaXaoChkExtalist(tail(xs));
      } else {
        throw new Error("Malformed XAO externs entry");
      }
    }
  }
}

/** Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple. */
export function xaXaoChkIfitems(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    throw new Error("Malformed XAO interface items");
  } else {
    const it = head(xs);
    if (al_truthy(xaXifItemKindP(it, "xif-meta"))) {
      if ((pairp(tail(it)) &&
        (tail(tail(it)) === null) &&
        al_truthy((() => {
          const m = nth(1n, it);
          return (
            pairp(m)
              ? (
                symbolp(head(m))
                  ? (() => {
                    const mh = stringDowncase(String(head(m)));
                    return (
                      al_equal(mh, "__xa_struct_meta")
                        ? true
                        : (
                          al_equal(mh, "__xa_data_meta")
                            ? true
                            : (al_equal(mh, "__xa_type_meta") ? xaTaValidMetaP(m) : null)
                        )
                    );
                  })()
                  : null
              )
              : null
          );
        })()))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface meta item");
      }
    } else if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      if ((pairp(tail(it)) &&
        pairp(tail(tail(it))) &&
        pairp(tail(tail(tail(it)))) &&
        (tail(tail(tail(tail(it)))) === null) &&
        stringp(nth(1n, it)) &&
        numberp(nth(2n, it)) &&
        al_truthy((() => {
          const st = nth(3n, it);
          return (
            pairp(st)
              ? (
                symbolp(head(st))
                  ? (
                    al_truthy((() => {
                      const sh = stringDowncase(String(head(st)));
                      return (al_equal(sh, "def") || al_equal(sh, "defun"));
                    })())
                      ? (
                        pairp(tail(st))
                          ? (
                            pairp(tail(tail(st)))
                              ? (() => {
                                const hdn = xaDefHdrName(nth(1n, st));
                                return (symbolp(hdn) && al_equal(stringDowncase(String(hdn)), stringDowncase(nth(1n, it))));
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
          );
        })()))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface sig item");
      }
    } else if (al_truthy(xaXifItemKindP(it, "xif-ustd"))) {
      if ((pairp(tail(it)) &&
        (tail(tail(it)) === null) &&
        stringp(nth(1n, it)) &&
        (al_len(nth(1n, it)) > 0n))) {
        return xaXaoChkIfitems(tail(xs));
      } else {
        throw new Error("Malformed XAO interface ustd item");
      }
    } else {
      throw new Error("Unknown XAO interface item");
    }
  }
}

/** Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items. */
export function xaXaoUnpackExtforms(extforms: unknown): unknown {
  if ((extforms === null)) {
    return cons(null, null);
  } else if ((!pairp(extforms))) {
    throw new Error("Malformed XAO extforms");
  } else if ((tail(extforms) === null)) {
    const _ok = xaXaoChkExtalist(head(extforms));
    return cons(head(extforms), null);
  } else if ((pairp(tail(extforms)) && (tail(tail(extforms)) === null))) {
    const _ok1 = xaXaoChkExtalist(head(extforms));
    const _ok2 = xaXaoChkIfitems(head(tail(extforms)));
    return cons(head(extforms), head(tail(extforms)));
  } else {
    throw new Error("Malformed XAO extforms: unexpected trailing forms");
  }
}

/** Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO1` text object. */
/** @caps (!jit !io !try) */
export function xaCompileXao(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoCore(forms, objid, head(u), null, tail(u));
}

/** Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO7` binary object. */
/** @caps (!jit !io !try) */
export function xaCompileXao7(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXao7Core(forms, objid, head(u), null, tail(u));
}

/** Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines. */
export function xaXaoFmtRelsA64(rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return acc;
  } else {
    const r = head(rels);
    const ln = xaCat5(nth(0n, r), " ", String(nth(1n, r)), " ", (xaXaoEsc(nth(2n, r)) + "\n"));
    return xaXaoFmtRelsA64(tail(rels), cons(ln, acc));
  }
}

/** Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format. */
export function xaXaoFormatA64(objid: unknown, initsym: unknown, tres: unknown, gres: unknown, mres: unknown, cres: unknown, expnames: unknown, mod: unknown, userTextEnd: unknown): unknown {
  const a0 = cons(xaCat3("XAO1 ", objid, "\n"), null);
  const a0a = cons("ARCH aarch64\n", a0);
  const a1 = cons(xaCat3("INIT ", initsym, "\n"), a0a);
  const a2 = cons(xaCat3("TEXT_LEN ", String(head(tres)), "\n"), a1);
  const a3 = cons(xaCat3("TEXT_HEX ", nth(1n, tres), "\n"), a2);
  const a4 = xaXaoFmtDefs("TEXT_DEF", nth(2n, tres), a3);
  const a5 = xaXaoFmtRelsA64(nth(3n, tres), a4);
  const a6 = cons(xaCat3("GDATA_LEN ", String(head(gres)), "\n"), a5);
  const a7 = cons(xaCat3("GDATA_HEX ", nth(1n, gres), "\n"), a6);
  const a8 = xaXaoFmtDefs("GDATA_DEF", nth(2n, gres), a7);
  const a8b = cons(xaCat3("MDATA_LEN ", String(head(mres)), "\n"), a8);
  const a8c = cons(xaCat3("MDATA_HEX ", nth(1n, mres), "\n"), a8b);
  const a8d = xaXaoFmtDefs("MDATA_DEF", nth(2n, mres), a8c);
  const a9 = cons(xaCat3("CDATA_LEN ", String(head(cres)), "\n"), a8d);
  const a10 = cons(xaCat3("CDATA_HEX ", nth(1n, cres), "\n"), a9);
  const a11 = xaXaoFmtDefs("CDATA_DEF", nth(2n, cres), a10);
  const a12 = xaXaoFmtRels("CDATA_REL64", nth(3n, cres), a11);
  const a13 = xaXaoFmtExports(expnames, mod, a12);
  const a13b = xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13);
  const a13c = xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b);
  const a13d = xaXaoFmtUserTextEnd(userTextEnd, a13c);
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  const __th_1 = a13d;
  const __th_2 = xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1);
  const __th_3 = xaXaoFmtUniqChecked(mod, __th_2);
  const __th_4 = xaXaoFmtCapExports(pubs, mod, __th_3);
  const __th_5 = xaXaoFmtCapChecked(mod, __th_4);
  const __th_6 = xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
  const __th_7 = xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
  const __th_8 = cons("END\n", __th_7);
  return xaJoinRev(__th_8);
}

/** Extract non-scalar return counts from sibling `xif-sig` interface stubs so AArch64 AIR lowering knows extern MV arities. */
export function xaXaoA64MvRetMap(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      const nm = stringDowncase(nth(1n, it));
      const stub = nth(3n, it);
      const sig = xaSplitDefunSig(tail(tail(tail(stub))));
      const rawret = (al_truthy(head(sig)) ? nth(1n, sig) : null);
      const rc = (al_truthy(head(sig)) ? xaAirLRetCountFromType(rawret) : 1n);
      const sname = ((pairp(tail(stub)) && symbolp(nth(1n, stub))) ? stringDowncase(String(nth(1n, stub))) : nm);
      const acc1 = ((!(al_equal(rc, 1n))) ? xaSbPut(nm, rc, acc) : acc);
      const acc2 = (((!(al_equal(rc, 1n))) && (!(al_equal(sname, nm)))) ? xaSbPut(sname, rc, acc1) : acc1);
      return xaXaoA64MvRetMap(tail(items), acc2);
    } else {
      return xaXaoA64MvRetMap(tail(items), acc);
    }
  }
}

/** Build the extern `(arity retcnt capmask)` signature table consumed by AArch64 AIR lowering. */
export function xaXaoA64ExtSigsLoop(extlist: unknown, localSet: unknown, mvRetMap: unknown, acc: unknown): unknown {
  if ((extlist === null)) {
    return acc;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const rest = (pairp(raw) ? tail(raw) : 0n);
    const cmask0 = (pairp(rest) ? tail(rest) : 0n);
    const cmask = (numberp(cmask0) ? cmask0 : 0n);
    const nm = xaXaoExtName(sym_2);
    if ((!(xaSbGet(nm, localSet) === null))) {
      return xaXaoA64ExtSigsLoop(tail(extlist), localSet, mvRetMap, acc);
    } else {
      const mvh = xaSbGet(nm, mvRetMap);
      const rc = ((mvh === null) ? 1n : tail(mvh));
      return xaXaoA64ExtSigsLoop(tail(extlist), localSet, mvRetMap, xaSbPut(nm, [ar, rc, cmask], acc));
    }
  }
}

/** Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels. */
export function xaXaoA64ExtLblsLoop(extlist: unknown, localSet: unknown, acc: unknown): unknown {
  if ((extlist === null)) {
    return acc;
  } else {
    const ent = head(extlist);
    const sym_2 = head(ent);
    const raw = tail(ent);
    const ar = (pairp(raw) ? head(raw) : raw);
    const nm = xaXaoExtName(sym_2);
    if ((!(xaSbGet(nm, localSet) === null))) {
      return xaXaoA64ExtLblsLoop(tail(extlist), localSet, acc);
    } else {
      return xaXaoA64ExtLblsLoop(tail(extlist), localSet, xaSbPut(nm, [("xfn:" + nm), ("xclo:" + nm), ar], acc));
    }
  }
}

/** Overlay local module function labels on top of the extern label map so local definitions shadow externs. */
export function xaXaoA64OverlayMap<Tk, Tv>(keys: readonly Tk[], src: ReadonlyMap<Tk, Tv>, dst: ReadonlyMap<Tk, Tv>): ReadonlyMap<Tk, Tv> {
  if ((keys === null)) {
    return dst;
  } else {
    const k = head(keys);
    const h = xaSbGet(k, src);
    return xaXaoA64OverlayMap(tail(keys), src, ((h === null) ? dst : xaSbPut(k, tail(h), dst)));
  }
}

/** Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object. */
export function xaXaoOptHooksA64(localSet: unknown, force_2: unknown): unknown {
  if ((!(al_truthy(force_2) || (!(xaSbGet("xa-std-parse-lisp", localSet) === null))))) {
    return null;
  } else {
    return [
      [sym("lbl"), "xfn___xa_parse_lisp"],
      [sym("b"), "xfn:xa-std-parse-lisp"],
      [sym("lbl"), "xfn___xa_format_sexp"],
      [sym("b"), "xfn:xa-std-format-sexp"],
      [sym("lbl"), "xfn___xa_format_program"],
      [sym("b"), "xfn:xa-std-format-program"],
      [sym("lbl"), "xfn___xa_sort_keys"],
      [sym("b"), "xfn:xa-std-sort-keys"],
      [sym("lbl"), "xfn___xa_f64_parse"],
      [sym("b"), "xfn:xa-std-f64-parse"]
    ];
  }
}

/** Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64CoreFmt(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown, xao7P: unknown): unknown {
  const ifm = xaXifPickItemMetas(ifitems, null);
  const mforms = xaExpandProgramIf(forms0, ifm);
  const _pchk = xaCheckPureSyntax(mforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0b = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod0 = xaCmodUpd(mod0b, _objpfx, objid);
  const mod0e = xaXaoSeedExterns(extalist, mod0);
  const mod1a = xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e);
  const mod1 = (
    (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) === null))
      ? mod1a
      : xaXaoSeedExterns([cons("xa-std-proper-list-p", 1n)], mod1a)
  );
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null));
  const mod1s0 = xaShakeMod(mod1u, null);
  const mod1s = (
    al_eq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u))
      ? mod1s0
      : xaCheckFnCapsMod(mod1s0, null)
  );
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  const localSet = xaBuildNameSet(xaCmodXcmfunord(mod1ty), null);
  const extalist1 = (
    (!(xaSbGet("xa-std-proper-list-p", localSet) === null))
      ? extalist
      : cons(cons("xa-std-proper-list-p", 1n), extalist)
  );
  const mvRetMap = xaXaoA64MvRetMap(ifitems, new Map());
  const extSigs = xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, new Map());
  const fnLblMapExt = xaXaoA64ExtLblsLoop(extalist1, localSet, new Map());
  const topFn = xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, ("xa_top_" + objid), 0n);
  const lr = xaAirLLowerModCmodOpts(mod1ty, topFn, [("xao_" + objid), true, extSigs]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMapLoc = xaAirBuildFnLblMap(mod1ty, topFn);
  const fnLblMap0 = xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt);
  const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0n);
  const lamDacc = xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(mod1ty), xaCmodXcmdata(mod1ty));
  const cmod0b = xaBeA64CmodSetData(mod1ty, lamDacc);
  const dataMap = xaBeA64BuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const uRes = xaBeA64CompileModLoopOpts(head(fSp), fnLblMap, dataMap, cmod0b, null, null, null);
  const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
  const uIrs = nth(0n, uPl);
  const cmod0c1 = xaBeA64CmodResetCode(nth(1n, uPl));
  const tRes = (
    (tail(fSp) === null)
      ? xaAirOk([null, cmod0c1])
      : xaBeA64CompileModLoopOpts(tail(fSp), fnLblMap, dataMap, cmod0c1, null, null, null)
  );
  const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
  const tIrs = nth(0n, tPl);
  const cmod0c = xaBeA64CmodResetCode(nth(1n, tPl));
  const hookIr = xaXaoOptHooksA64(localSet, forcehooks);
  const initlbl = ("xa_init_" + objid);
  const ipr = xaBeA64InitProgramIrAs(initlbl, true, cmod0c, topFn, fnLblMap);
  const mod5 = head(ipr);
  const initIr = tail(ipr);
  const btEndLbl = (objid + "xbt_end");
  const codeForms = reverse(
    xaRevPrepend(
      initIr,
      xaRevPrepend(
        hookIr,
        xaBeA64FlattenIrs(tIrs, cons([sym("lbl"), btEndLbl], xaBeA64FlattenIrs(uIrs, null)))
      )
    )
  );
  const tres0 = (al_truthy(xao7P) ? xaBeA64EncTextXaoBin(codeForms) : xaBeA64EncTextXao(codeForms));
  const utePr = xaXaoExtractUserTextEnd(nth(2n, tres0), btEndLbl, null);
  const userTextEnd = head(utePr);
  const tres = [nth(0n, tres0), nth(1n, tres0), tail(utePr), nth(3n, tres0)];
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3);
  const ga = xaBeA64X86dataToA64Loop(reverse(g4), null);
  const gres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ga) : xaBeA64EncDataXao(ga));
  const m1 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, null);
  const ma = xaBeA64X86dataToA64Loop(reverse(m1), null);
  const mres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ma) : xaBeA64EncDataXao(ma));
  const c1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, null);
  const c2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1);
  const c3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2);
  const c4 = xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3);
  const c5 = xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4);
  const ca = xaBeA64X86dataToA64Loop(reverse(c5), null);
  const cres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(ca) : xaBeA64EncDataXao(ca));
  const expnames = xaExportNamesFor(mod5);
  if (al_truthy(xao7P)) {
    return xaXao7Format(objid, initlbl, null, tres, gres, mres, cres, expnames, mod5, true, userTextEnd);
  } else {
    return xaXaoFormatA64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd);
  }
}

/** Compile one AArch64 module into `XAO1` text format. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, null);
}

/** Compile one AArch64 module into `XAO7` binary format. */
/** @caps (!jit !io !try) */
export function xaCompileXao7A64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true);
}

/** Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`. */
export function xaCompileRtXaoA64Fmt(xao7P: unknown): unknown {
  const rtPr = xaAirRtFullModAndLblMap("aarch64");
  const rtMod = head(rtPr);
  const rtFnLblMap = tail(rtPr);
  const cmod0 = xaCmodUpd(xaCmodNew(), _objpfx, "_rt_");
  const rtRes = xaBeA64CompileModParOpts(rtMod, rtFnLblMap, cmod0, null, true, null, null);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtIrs = nth(0n, rtPl);
  const cmod1 = xaBeA64CmodResetCode(nth(1n, rtPl));
  const rtCode = reverse(xaBeA64FlattenIrs(rtIrs, xaRevPrepend(xaBeA64TrampolineIr(), null)));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const extraC = xaBeA64X86dataToA64Loop(
    reverse(
      xaRevPrepend(
        reverse(xaCmodXcmdata(cmod1)),
        xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod1)), cmod1, null)
      )
    ),
    null
  );
  const rtData0 = xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, null), extraC);
  const defLbls = (() => {
    const __th_1 = xaSbPut("xa_bss_base", true, new Map());
    const __th_2 = xaBeA64CollectLblsInto(rtCode, __th_1);
    return xaBeA64CollectLblsInto(rtData0, __th_2);
  })();
  const jitSyms = xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
  const rtData = xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), extraC);
  const tres = (al_truthy(xao7P) ? xaBeA64EncTextXaoBin(rtCode) : xaBeA64EncTextXao(rtCode));
  const gres = [0n, "", null, null];
  const mres = [0n, "", null, null];
  const cres = (al_truthy(xao7P) ? xaBeA64EncDataXaoBin(rtData) : xaBeA64EncDataXao(rtData));
  if (al_truthy(xao7P)) {
    return xaXao7Format("_runtime", null, true, tres, gres, mres, cres, null, xaCmodNew(), true, 0n);
  } else {
    return xaXaoFormatA64("_runtime", "NONE", tres, gres, mres, cres, null, xaCmodNew(), 0n);
  }
}

/** Compile the AArch64 runtime into `XAO1` text format. */
export function xaCompileRtXaoA64(): unknown {
  return xaCompileRtXaoA64Fmt(null);
}

/** Compile the AArch64 runtime into `XAO7` binary format. */
export function xaCompileRtXao7A64(): unknown {
  return xaCompileRtXaoA64Fmt(true);
}

/** Compile the embedded standard library for AArch64 into a `std_` `XAO1` object. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXaoA64(): unknown {
  return xaCompileXaoA64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Compile the embedded standard library for AArch64 into a `std_` `XAO7` object. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao7A64(): unknown {
  return xaCompileXao7A64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object. */
/** @caps (!jit !io !try) */
export function xaCompileXaoA64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoA64Core(forms, objid, head(u), null, tail(u));
}

/** Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object. */
/** @caps (!jit !io !try) */
export function xaCompileXao7A64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXao7A64Core(forms, objid, head(u), null, tail(u));
}

/**
 * Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
 * when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
 */
export function xaXaoOptHooksAirX64(localSet: unknown, force_2: unknown): unknown {
  if ((!(al_truthy(force_2) || (!(xaSbGet("xa-std-parse-lisp", localSet) === null))))) {
    return null;
  } else {
    return reverse(
      xaAsm(
        null,
        label("xfn___xa_parse_lisp"),
        jmp("xfn:xa-std-parse-lisp"),
        label("xfn___xa_format_sexp"),
        jmp("xfn:xa-std-format-sexp"),
        label("xfn___xa_format_program"),
        jmp("xfn:xa-std-format-program"),
        label("xfn___xa_sort_keys"),
        jmp("xfn:xa-std-sort-keys"),
        label("xfn___xa_f64_parse"),
        jmp("xfn:xa-std-f64-parse")
      )
    );
  }
}

/** Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator. */
export function xaAirXaoX64FlattenIrs(irs: unknown, mod: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return acc;
  } else {
    const opt = xaPeepholeForMod(head(irs), mod);
    return xaAirXaoX64FlattenIrs(tail(irs), mod, xaRevPrepend(opt, acc));
  }
}

/**
 * Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
 * accumulator, using M4b's buffer-based quote emitter so AIR XAO7 init never reaches the legacy code generator.
 */
export function xaAirXaoX64QuotesBuf(wquos: unknown, qenv: unknown, acc: unknown): unknown {
  if ((wquos === null)) {
    return acc;
  } else {
    const ent = tail(head(wquos));
    const qlbl = xaInitQenvLbl("xq_", head(ent), al_at(qenv, 3n));
    const a1 = xaInitEmitQvalBuf(tail(ent), 0n, qenv, acc);
    return xaAirXaoX64QuotesBuf(tail(wquos), qenv, xaAsm(a1, movRipr(qlbl, 0n)));
  }
}

/**
 * Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
 * a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
 * the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
 * any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
 * 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
 */
export function xaAirXaoX64InitIrAs(initlbl: unknown, allowskip: unknown, cmod: unknown, topFn: unknown, fnLblMap: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const pi = xaInitPreinternQuotes(reverse(xaCmodXcmquos(qmod0)), 0n, 0n, 0n, null, qmod0);
  const smod2 = nth(3n, pi);
  const objpfx = xaCmodXcmobjpfx(smod2);
  const qenv = [xaCmodXcmsyms(smod2), xaCmodXcmstrs(smod2), xaCmodXcmbigs(smod2), objpfx];
  const nslots0 = (3n + nth(0n, pi));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const buf = xaAsm(null, label(initlbl));
  const buf_2 = xaRtProWith(nslots, 0n, buf);
  const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2);
  const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
  const buf_5 = xaAirXaoX64QuotesBuf(nth(2n, pi), qenv, buf_4);
  const hasTop = ((!(xaCmodXcmtops(smod2) === null)) ? true : xaSbHasP(topFn, fnLblMap));
  const topcode = (al_truthy(hasTop) ? xaAsm(null, call(xaBeX64FnLbl(topFn, fnLblMap))) : null);
  const splitP = (al_truthy(allowskip) ? al_bool((xaCmodSandboxP(smod2) === null)) : null);
  const tpr = ((!al_truthy(splitP)) ? xaEmitInitTopcode(topcode, allowskip, smod2, buf_5) : ((topcode === null) ? cons(buf_5, smod2) : xaEmitInitTopcode(topcode, true, smod2, xaRtProWith(nslots, 0n, xaAsm(xaRtEpiOnto(buf_5), label(("xa_top_" + objpfx)))))));
  const smod2b = tail(tpr);
  const buf_6 = xaRtEpiOnto(head(tpr));
  const opt = xaPeepholeForMod(reverse(buf_6), smod2b);
  const smod3 = xaCmodUpd(smod2b, _code, null);
  return cons(smod3, opt);
}

/**
 * Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
 * the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
 */
export function xaAirXaoX64ParChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const cmod = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const m0 = xaCmodUpd(
    cmod,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  return xaBeX64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, null, null, null);
}

/**
 * Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
 * symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
 */
export function xaAirXaoX64ParMerge(resVec: unknown, idx: unknown, nchunks: unknown, cmod: unknown, newId: unknown, irsRev: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  if ((idx >= nchunks)) {
    return xaAirOk(
      [
        reverse(irsRev),
        xaCmodUpd(
          cmod,
          _code,
          null,
          _cold,
          null,
          _id,
          newId,
          _syms,
          syms,
          _symord,
          symord,
          _strs,
          strs,
          _strord,
          strord,
          _bigs,
          bigs,
          _bigord,
          bigord,
          _quos,
          quos,
          _data,
          data
        )
      ]
    );
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      const pl = tail(cr);
      const cirs = nth(0n, pl);
      const cm = nth(1n, pl);
      const csymord = xaCmodXcmsymord(cm);
      const cstrord = xaCmodXcmstrord(cm);
      const cbigord = xaCmodXcmbigord(cm);
      return xaAirXaoX64ParMerge(resVec, al_wrap((idx + 1n)), nchunks, cmod, newId, xaRevPrepend(cirs, irsRev), xaParMergeInternMap(csymord, syms), xaAppendFast(csymord, symord), xaParMergeInternMap(cstrord, strs), xaAppendFast(cstrord, strord), xaParMergeInternMap(cbigord, bigs), xaAppendFast(cbigord, bigord), xaAppendFast(xaCmodXcmquos(cm), quos), xaAppendFast(xaCmodXcmdata(cm), data));
    }
  }
}

/**
 * Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
 * else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
 */
export function xaAirXaoX64CompilePar(funcs: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown): unknown {
  const nfuncs = xaListLen(funcs);
  if ((nfuncs < 32n)) {
    return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, null, null, null);
  } else {
    const cmodp = ((modData === null) ? cmod : xaAirPreinternDataLoop(modData, cmod));
    const nworkers = 8n;
    const q = al_div(nfuncs, nworkers);
    const r = al_mod(nfuncs, nworkers);
    const id0 = xaCmodXcmid(cmodp);
    const tasks = xaAirSplitChunksLoop(funcs, 0n, nworkers, q, r, id0, 10000000n, cmodp, fnLblMap, dataMap, null, null, null);
    const resVec = pmapVec(xaAirXaoX64ParChunk, tasks);
    const newId = (id0 + ((nworkers + 1n) * 10000000n));
    return xaAirXaoX64ParMerge(resVec, 0n, nworkers, cmodp, newId, null, xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp));
  }
}

/**
 * Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
 * x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
 */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64CoreFmt(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown, xao7P: unknown): unknown {
  const ifm = xaXifPickItemMetas(ifitems, null);
  const mforms = xaExpandProgramIf(forms0, ifm);
  const _pchk = xaCheckPureSyntax(mforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const mod0a = xaCmodNew();
  const mod0b = (
    (al_truthy(noTc) || al_truthy(strictTc))
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithTc(null, noTc, strictTc)])
      : mod0a
  );
  const mod0 = xaCmodUpd(mod0b, _objpfx, objid);
  const mod0e = xaXaoSeedExterns(extalist, mod0);
  const mod1a = xaXifScanUnit(mforms, objid, ifitems, ifm, mod0e);
  const mod1 = (
    (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) === null))
      ? mod1a
      : xaXaoSeedExterns([cons("xa-std-proper-list-p", 1n)], mod1a)
  );
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null));
  const mod1s0 = xaShakeMod(mod1u, null);
  const mod1s = (
    al_eq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u))
      ? mod1s0
      : xaCheckFnCapsMod(mod1s0, null)
  );
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  const localSet = xaBuildNameSet(xaCmodXcmfunord(mod1ty), null);
  const extalist1 = (
    (!(xaSbGet("xa-std-proper-list-p", localSet) === null))
      ? extalist
      : cons(cons("xa-std-proper-list-p", 1n), extalist)
  );
  const mvRetMap = xaXaoA64MvRetMap(ifitems, new Map());
  const extSigs = xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, new Map());
  const fnLblMapExt = xaXaoA64ExtLblsLoop(extalist1, localSet, new Map());
  const topFn = xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, ("xa_top_" + objid), 0n);
  const lr = xaAirLLowerModCmodOpts(mod1ty, topFn, [("xao_" + objid), true, extSigs]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMapLoc = xaAirBuildFnLblMap(mod1ty, topFn);
  const fnLblMap0 = xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt);
  const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, mod1ty);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
  const uRes = xaAirXaoX64CompilePar(head(fSp), modData, fnLblMap, dataMap, cmod0b);
  const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
  const uIrs = nth(0n, uPl);
  const cmod0c1 = xaCmodUpd(nth(1n, uPl), _code, null);
  const tRes = (
    (tail(fSp) === null)
      ? xaAirOk([null, cmod0c1])
      : xaAirXaoX64CompilePar(tail(fSp), modData, fnLblMap, dataMap, cmod0c1)
  );
  const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
  const tIrs = nth(0n, tPl);
  const cmod0c = xaCmodUpd(nth(1n, tPl), _code, null);
  const hookIr = xaXaoOptHooksAirX64(localSet, forcehooks);
  const initlbl = ("xa_init_" + objid);
  const ipr = xaAirXaoX64InitIrAs(initlbl, true, cmod0c, topFn, fnLblMap);
  const mod5 = head(ipr);
  const initIr = tail(ipr);
  const btEndLbl = (objid + "xbt_end");
  const codeForms = reverse(
    xaRevPrepend(
      initIr,
      xaRevPrepend(
        hookIr,
        xaAirXaoX64FlattenIrs(tIrs, mod5, xaAsm(xaAirXaoX64FlattenIrs(uIrs, mod5, null), label(btEndLbl)))
      )
    )
  );
  const tres0 = (al_truthy(xao7P) ? xaXaoEncTextBin(codeForms) : xaXaoEncText(codeForms));
  const utePr = xaXaoExtractUserTextEnd(nth(2n, tres0), btEndLbl, null);
  const userTextEnd = head(utePr);
  const tres = [nth(0n, tres0), nth(1n, tres0), tail(utePr), nth(3n, tres0)];
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3);
  const gres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(g4)) : xaXaoEncData(reverse(g4)));
  const m1 = xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, null);
  const mres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(m1)) : xaXaoEncData(reverse(m1)));
  const c1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, null);
  const c2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1);
  const c3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2);
  const c4 = xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3);
  const c5 = xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4);
  const cres = (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(c5)) : xaXaoEncData(reverse(c5)));
  const expnames = xaExportNamesFor(mod5);
  if (al_truthy(xao7P)) {
    return xaXao7Format(objid, initlbl, null, tres, gres, mres, cres, expnames, mod5, null, userTextEnd);
  } else {
    return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd);
  }
}

/** Compile one x86-64 AIR module into text-format `XAO1`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, null);
}

/** Compile one x86-64 AIR module into binary `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7AirX64Core(forms0: unknown, objid: unknown, extalist: unknown, forcehooks: unknown, ifitems: unknown): unknown {
  return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true);
}

/**
 * Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
 * a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
 */
export function xaCompileRtXaoAirX64Fmt(xao7P: unknown): unknown {
  const rtPr = xaAirRtFullModAndLblMap("x86-64");
  const rtMod = head(rtPr);
  const rtFnLblMap = tail(rtPr);
  const cmod0 = xaCmodUpd(xaCmodNew(), _objpfx, "_rt_");
  const rtDm = xaBeX64BuildDataMapLoop(xaAirModData(rtMod), new Map());
  const rtRes = xaAirXaoX64CompilePar(xaAirModFuncs(rtMod), xaAirModData(rtMod), rtFnLblMap, rtDm, cmod0);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtIrs = nth(0n, rtPl);
  const cmod1 = xaCmodUpd(nth(1n, rtPl), _code, null);
  const needInit = (
    al_bool((!(xaCmodXcmquos(cmod1) === null))) ||
    (al_bool((!(xaCmodXcmsymord(cmod1) === null))) || al_bool((!(xaCmodXcmbigord(cmod1) === null))))
  );
  const ipr = (
    al_truthy(needInit)
      ? xaAirXaoX64InitIrAs("xa_init__rt_", null, cmod1, "", new Map())
      : cons(cmod1, null)
  );
  const cmod2 = head(ipr);
  const initIr = tail(ipr);
  const trampCode = xaAppendFast(xaAirM4bTrampolineIr(), xaAirM4bJitCompatIr());
  const rtCode0 = xaAirXaoX64FlattenIrs(rtIrs, cmod2, xaRevPrepend(trampCode, null));
  const rtCode = reverse((al_truthy(needInit) ? xaRevPrepend(initIr, rtCode0) : rtCode0));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const g2 = xaEmitDataBigslots(reverse(xaCmodXcmbigord(cmod2)), cmod2, null);
  const g3 = xaEmitDataQuoslots(reverse(xaCmodXcmquos(cmod2)), cmod2, g2);
  const g4 = xaEmitDataSymslots(reverse(xaCmodXcmsymord(cmod2)), cmod2, g3);
  const ec1 = xaEmitDataSymstrs(reverse(xaCmodXcmsymord(cmod2)), cmod2, null);
  const ec2 = xaEmitDataBigstrs(reverse(xaCmodXcmbigord(cmod2)), cmod2, ec1);
  const ec3 = xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod2)), cmod2, ec2);
  const extraC = reverse(xaRevPrepend(reverse(xaCmodXcmdata(cmod2)), ec3));
  const rtData0 = xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, null), extraC);
  const defLbls = xaAirM4bCollectDataLbls(rtCode, xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, null)));
  const jitSyms = xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
  const rtData = xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, jitSyms), extraC);
  const tres = (al_truthy(xao7P) ? xaXaoEncTextBin(rtCode) : xaXaoEncText(rtCode));
  const gres = ((g4 === null) ? [0n, "", null, null] : (al_truthy(xao7P) ? xaXaoEncDataBin(reverse(g4)) : xaXaoEncData(reverse(g4))));
  const mres = [0n, "", null, null];
  const cres = (al_truthy(xao7P) ? xaXaoEncDataBin(rtData) : xaXaoEncData(rtData));
  if (al_truthy(xao7P)) {
    return xaXao7Format("_runtime", (al_truthy(needInit) ? "xa_init__rt_" : null), true, tres, gres, mres, cres, null, xaCmodNew(), null, 0n);
  } else {
    return xaXaoFormat("_runtime", (al_truthy(needInit) ? "xa_init__rt_" : "NONE"), tres, gres, mres, cres, null, xaCmodNew(), 0n);
  }
}

/** Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object. */
export function xaCompileRtXaoAirX64(): unknown {
  return xaCompileRtXaoAirX64Fmt(null);
}

/** Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object. */
export function xaCompileRtXao7AirX64(): unknown {
  return xaCompileRtXaoAirX64Fmt(true);
}

/** Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXaoAirX64(): unknown {
  return xaCompileXaoAirX64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileStdlibXao7AirX64(): unknown {
  return xaCompileXao7AirX64Core(xaStdEmbeddedForms(), "std_", null, true, null);
}

/** Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`. */
/** @caps (!jit !io !try) */
export function xaCompileXaoAirX64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXaoAirX64Core(forms, objid, head(u), null, tail(u));
}

/** Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`. */
/** @caps (!jit !io !try) */
export function xaCompileXao7AirX64(forms: unknown, objid: unknown, extforms: unknown): unknown {
  const u = xaXaoUnpackExtforms(extforms);
  return xaCompileXao7AirX64Core(forms, objid, head(u), null, tail(u));
}

/** Check whether a form's head symbol (case-insensitively) matches one of the names in `names`. */
export function xaXifHeadInP(f: unknown, names: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = stringDowncase(String(head(f)));
    return xaXifNameInP(hn, names);
  } else {
    return null;
  }
}

/** Linear membership test for a lowercased string in a list of head names. */
export function xaXifNameInP(hn: unknown, names: unknown): unknown {
  if ((names === null)) {
    return null;
  } else if (al_equal(hn, head(names))) {
    return true;
  } else {
    return xaXifNameInP(hn, tail(names));
  }
}

/** Filter a list of top-level forms down to those whose head symbol appears in `names`. */
export function xaXifPick(forms: unknown, names: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaXifPick(tail(forms), names, (al_truthy(xaXifHeadInP(head(forms), names)) ? cons(head(forms), acc) : acc));
  }
}

/** Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs. */
export function xaXifStripParams(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaXifStripParams(tail(ps), cons(((pairp(p) && pairp(tail(p))) ? [head(p), nth(1n, p)] : p), acc));
  }
}

/** Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`. */
export function xaXifParamsTypedP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if (pairp(head(ps))) {
    return true;
  } else {
    return xaXifParamsTypedP(tail(ps));
  }
}

/** Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names. */
export function xaXifStripRetRef(rawret: unknown, fntpset: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null) &&
    pairp(nth(1n, rawret)))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const resIsTp = (al_bool((!(fntpset === null))) && al_bool((!(xaSbHasP("result", fntpset) === null))));
    const mentRes = ((resIsTp === null) ? xaRetMentionsResultP(p0) : null);
    if ((symbolp(t0) &&
      (al_equal(stringDowncase(String(t0)), "values") ||
        al_equal(stringDowncase(String(t0)), "fn") ||
        al_equal(stringDowncase(String(t0)), "struct") ||
        al_equal(stringDowncase(String(t0)), "?") ||
        al_equal(stringDowncase(String(t0)), "tuple") ||
        al_equal(stringDowncase(String(t0)), "future")))) {
      return rawret;
    } else if ((al_truthy(mentRes) || al_truthy(xaRetPredHeadP(p0)))) {
      return t0;
    } else {
      return rawret;
    }
  } else {
    return rawret;
  }
}

/** Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect vars. */
export function xaXifHdrTpset(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    const p = head(ps);
    if ((symbolp(p) && (xaSymBangP(p) === null))) {
      return xaXifHdrTpset(tail(ps), xaAvlPut(stringDowncase(String(p)), true, acc));
    } else {
      return xaXifHdrTpset(tail(ps), acc);
    }
  }
}

/** Test whether a generic function header tail declares any `!e` effect variable. */
export function xaXifHdrHasEffvarP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if (al_truthy(xaSymBangP(head(ps)))) {
    return true;
  } else {
    return xaXifHdrHasEffvarP(tail(ps));
  }
}

/** Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form. */
export function xaXifRawHasFnEffP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) &&
      symbolp(head(x)) &&
      al_equal(stringDowncase(String(head(x))), "fn") &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))) &&
      pairp(tail(tail(tail(x)))) &&
      al_truthy((() => {
        const ef = nth(3n, x);
        return al_or(xaSymBangP(ef), () => (pairp(ef) ? xaSymBangP(head(ef)) : null));
      })()))) {
      return true;
    } else if (pairp(x)) {
      return xaXifRawHasFnEffP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaXifRawHasFnEffP(rem);
    }
  }
}

/** Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing. */
export function xaXifEscLineRep(c: unknown): unknown {
  if (al_equal(c, 92n)) {
    return "\\\\";
  } else if (al_equal(c, 10n)) {
    return "\\n";
  } else if (al_equal(c, 13n)) {
    return "\\r";
  } else {
    return null;
  }
}

/** Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload. */
export function xaXifEscLineLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaJoinRev(cons(al_sub(s, start, n), acc));
  } else {
    const r = xaXifEscLineRep(al_at(s, i));
    if ((r === null)) {
      return xaXifEscLineLoop(s, (i + 1n), n, start, acc);
    } else {
      return xaXifEscLineLoop(s, (i + 1n), n, (i + 1n), cons(r, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing. */
export function xaXifEscLine(s: unknown): unknown {
  return xaXifEscLineLoop(s, 0n, al_len(s), 0n, null);
}

/**
 * Format a typed, generic, unique-annotated, effect-polymorphic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
 * without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
 */
export function xaXifSigLine(f: unknown, stypes: unknown, isgen: unknown): unknown {
  const hdr = nth(1n, f);
  const isgenfn = pairp(hdr);
  const hdn = xaDefHdrName(hdr);
  const fname = (symbolp(hdn) ? stringDowncase(String(hdn)) : stringDowncase(String(hdr)));
  const fntpset = (al_truthy(isgenfn) ? xaXifHdrTpset(tail(hdr), null) : null);
  const params = nth(2n, f);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const hasret = head(sig);
  const rawret = (al_truthy(hasret) ? xaXifStripRetRef(nth(1n, sig), fntpset) : null);
  const hascap = nth(2n, sig);
  const rawcap = nth(3n, sig);
  if ((al_truthy(isgen) ||
    al_truthy(isgenfn) ||
    al_truthy(hasret) ||
    al_truthy(xaXifParamsTypedP(params)))) {
    const sp = xaXifStripParams(params, null);
    const pts = xaXifParamRawTypes(sp, null);
    const rawtypes = (al_truthy(hasret) ? cons(rawret, pts) : pts);
    const keepCap = (
      al_truthy(hascap)
        ? al_or(
          (al_truthy(isgenfn) ? xaXifHdrHasEffvarP(tail(hdr)) : null),
          () => xaXifRawHasFnEffP(rawtypes)
        )
        : null
    );
    const stub = ((al_truthy(hasret) && al_truthy(keepCap)) ? [sym("def"), hdr, sp, sym("->"), rawret, rawcap, null] : (al_truthy(hasret) ? [sym("def"), hdr, sp, sym("->"), rawret, null] : (al_truthy(keepCap) ? [sym("def"), hdr, sp, rawcap, null] : [sym("def"), hdr, sp, null])));
    return xaCat5(
      "S ",
      xaXaoEsc(fname),
      " ",
      String(xaListLen(params)),
      (" " + xaXifEscLine(xaStdFormatSexp(stub)) + "\n")
    );
  } else {
    return null;
  }
}

/** Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator. */
export function xaXifSigLines(defs: unknown, stypes: unknown, isgen: unknown, seen: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return cons(acc, seen);
  } else {
    const f = head(defs);
    const nm = stringDowncase(String(xaDefHdrName(nth(1n, f))));
    if (al_truthy(xaSbGet(nm, seen))) {
      return xaXifSigLines(tail(defs), stypes, isgen, seen, acc);
    } else {
      const ln = xaXifSigLine(f, stypes, isgen);
      if ((ln === null)) {
        return xaXifSigLines(tail(defs), stypes, isgen, seen, acc);
      } else {
        return xaXifSigLines(tail(defs), stypes, isgen, xaSbPut(nm, true, seen), cons(ln, acc));
      }
    }
  }
}

/** Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list. */
export function xaXifVariantNames(vmeta: unknown, acc: unknown): unknown {
  if ((vmeta === null)) {
    return acc;
  } else {
    return xaXifVariantNames(tail(vmeta), cons(stringDowncase(String(head(head(vmeta)))), acc));
  }
}

/** Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines. */
export function xaXifMetaTriggers(metas: unknown, acc: unknown): unknown {
  if ((metas === null)) {
    return acc;
  } else {
    const m = head(metas);
    if (al_equal(head(m), sym("__xa_data_meta"))) {
      return xaXifMetaTriggers(tail(metas), xaXifVariantNames(nth(3n, m), cons(stringDowncase(String(nth(1n, m))), acc)));
    } else {
      return xaXifMetaTriggers(tail(metas), cons(stringDowncase(String(nth(1n, m))), acc));
    }
  }
}

/** Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names. */
export function xaXifDefTriggers(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    return xaXifDefTriggers(tail(defs), cons(stringDowncase(String(xaDefHdrName(nth(1n, head(defs))))), acc));
  }
}

/** Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas. */
export function xaXifModTriggers(forms: unknown, seen: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(seen, acc);
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "module") &&
      pairp(tail(f)))) {
      const mp = stringDowncase(String(nth(1n, f)));
      if ((xaAvlGet(mp, seen) === null)) {
        return xaXifModTriggers(tail(forms), xaAvlPut(mp, true, seen), cons(("mod:" + mp), acc));
      } else {
        return xaXifModTriggers(tail(forms), seen, acc);
      }
    } else {
      return xaXifModTriggers(tail(forms), seen, acc);
    }
  }
}

/** Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened. */
export function xaXifSlashModTriggers(names: unknown, seen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    const sl = stringFind(nm, "/", 0n);
    if (((sl > 0n) && (xaAvlGet(al_sub(nm, 0n, sl), seen) === null))) {
      const mp = al_sub(nm, 0n, sl);
      return xaXifSlashModTriggers(tail(names), xaAvlPut(mp, true, seen), cons(("mod:" + mp), acc));
    } else {
      return xaXifSlashModTriggers(tail(names), seen, acc);
    }
  }
}

/** Format expanded struct/data metadata forms as `M <meta>` XIF1 lines. */
export function xaXifMetaLines(metas: unknown, acc: unknown): unknown {
  if ((metas === null)) {
    return acc;
  } else {
    return xaXifMetaLines(tail(metas), cons(("M " + xaXifEscLine(xaStdFormatSexp(head(metas))) + "\n"), acc));
  }
}

/** Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line. */
export function xaXifJoinNames(ns: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  if ((ns === null)) {
    return acc;
  } else {
    return xaXifJoinNames(tail(ns), cons((" " + xaXaoEsc(head(ns))), acc));
  }
}

/** Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction. */
export function xaXifStripForms(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaXifStripForms(tail(forms), cons(xaXifStripDef(head(forms)), acc));
  }
}

/** Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction. */
export function xaXifStripDef(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = stringDowncase(String(head(f)));
    if ((al_equal(hn, "def") || al_equal(hn, "defun"))) {
      if ((pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f)))))) {
        const tail_2 = tail(tail(tail(f)));
        const sig = xaSplitDefunSig(tail_2);
        if ((al_truthy(head(sig)) && al_truthy(nth(2n, sig)))) {
          return [head(f), nth(1n, f), nth(2n, f), sym("->"), nth(1n, sig), nth(3n, sig), null];
        } else if (al_truthy(head(sig))) {
          return [head(f), nth(1n, f), nth(2n, f), sym("->"), nth(1n, sig), null];
        } else if (al_truthy(nth(2n, sig))) {
          return [head(f), nth(1n, f), nth(2n, f), nth(3n, sig), null];
        } else {
          return [head(f), nth(1n, f), nth(2n, f), null];
        }
      } else {
        return f;
      }
    } else if ((al_equal(hn, "module") && pairp(tail(f)))) {
      return cons(head(f), cons(nth(1n, f), xaXifStripForms(tail(tail(f)), null)));
    } else {
      return f;
    }
  } else {
    return f;
  }
}

/** Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking. */
/** @caps !jit */
export function xaXaoIface(forms0: unknown): unknown {
  return xaXaoIfaceCore(forms0, null, true);
}

/**
 * Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
 * unit's own compile will see, so its struct/data metas use cross-unit aliases and type names exactly as compiled.
 */
/** @caps !jit */
export function xaXaoIfaceWith(forms0: unknown, extforms: unknown): unknown {
  const _shape = (
    ((extforms === null) || (pairp(extforms) && (tail(extforms) === null)))
      ? true
      : (() => { throw new Error("Malformed XAO extforms"); })()
  );
  const items = (pairp(extforms) ? head(extforms) : null);
  const _ok = xaXaoChkIfitems(items);
  return xaXaoIfaceCore(forms0, xaXifPickItemMetas(items, null), null);
}

/** Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table. */
/** @caps !jit */
export function xaXaoIfaceCore(forms0: unknown, ifm: unknown, partial: unknown): unknown {
  const hasMac = xaUmacHasDefmacroP(forms0);
  const hasMod = (al_truthy(hasMac) ? null : xaModHasFormsP(forms0));
  const mforms0 = (al_truthy(hasMac) ? xaExpandProgramIf(forms0, ifm) : (al_truthy(hasMod) ? xaExpandModulesIfOpt(xaXifStripForms(forms0, null), ifm, partial) : forms0));
  const tares = xaTaXifExpandIf(mforms0, ifm);
  const mforms = head(tares);
  const tmetas = tail(tares);
  const sd0 = xaXifPick(mforms, ["struct", "defstruct", "data"], null);
  const sd = (al_truthy(hasMac) ? sd0 : xaNormVecLits(sd0));
  const init = (al_truthy(partial) ? xaAvlPut("__xif_partial_fields", true, null) : null);
  const seed = xaMacSeedMetas(ifm, init, null);
  const alltp = tail(xaAvlGet("__all_tparams", seed));
  const stbl = xaMacCollectBodies(sd, xaMacCollectHdrs(sd, seed, alltp));
  const exp = xaMacExpandTopLoop(sd, stbl, cons(1n, null), null);
  const sdmetas = xaXifPick(exp, ["__xa_struct_meta", "__xa_data_meta"], null);
  const metas = xaAppendFast(tmetas, sdmetas);
  const mod1 = xaScanPreMetas(sdmetas, xaCmodNew());
  const tt = xaCmodTyptbl(mod1);
  const stypes = ((tt === null) ? null : head(tail(tt)));
  const gdefs = xaXifPick(exp, ["defun"], null);
  const _rsv = xaXaoChkReservedDefs(xaAppendFast(mforms, gdefs));
  const udefs = xaXifPick(mforms, ["def", "defun"], null);
  const r1 = xaXifSigLines(gdefs, stypes, true, null, null);
  const r2 = xaXifSigLines(udefs, stypes, null, tail(r1), head(r1));
  const trigs0 = xaXifDefTriggers(gdefs, xaXifMetaTriggers(metas, null));
  const mtrig = xaXifModTriggers(forms0, null, trigs0);
  const trigs = xaXifSlashModTriggers(trigs0, head(mtrig), tail(mtrig));
  const tline = xaJoinRev(cons("\n", xaXifJoinNames(trigs, ["T"])));
  const mlines = xaXifMetaLines(metas, null);
  return xaJoinRev(xaRevPrepend(reverse(head(r2)), xaRevPrepend(reverse(mlines), [tline, "XIF1\n"])));
}

/**
 * Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
 * Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
 */
export function xaXifItemKindP(it: unknown, kind: unknown): unknown {
  return (pairp(it) && (symbolp(head(it)) && al_equal(stringDowncase(String(head(it))), kind)));
}

/** Extract the list of raw `__xa_struct_meta`/`__xa_data_meta` forms from XIF interface items. */
export function xaXifPickItemMetas(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    return xaXifPickItemMetas(tail(items), (al_truthy(xaXifItemKindP(it, "xif-meta")) ? cons(nth(1n, it), acc) : acc));
  }
}

/** Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map. */
export function xaXifRecordXu(name: unknown, pu: unknown, mod: unknown): unknown {
  const umask = xaXaoPuMask(pu, 0n, 0n);
  if ((umask > 0n)) {
    const k = (" ?xu " + stringDowncase(name));
    const nglobs = xaSbPut(k, umask, xaCmodXcmglobs(mod));
    return xaCmodUpd(mod, _globs, nglobs);
  } else {
    return mod;
  }
}

/** Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type. */
export function xaXifRawHasParamP(stk: unknown, stypes: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) && symbolp(head(x)) && pairp(tail(x)))) {
      const hs = stringDowncase(String(head(x)));
      if ((al_equal(hs, "vec") ||
        al_equal(hs, "!vec") ||
        al_equal(hs, "list") ||
        al_equal(hs, "pvec") ||
        al_equal(hs, "map") ||
        al_equal(hs, "!map") ||
        al_equal(hs, "pair") ||
        al_equal(hs, "slice") ||
        al_equal(hs, "fn") ||
        al_equal(hs, "?") ||
        al_equal(hs, "tuple") ||
        al_equal(hs, "future") ||
        al_equal(hs, "values"))) {
        return true;
      } else if (al_equal(hs, "struct")) {
        return xaXifRawHasParamP(rem, stypes);
      } else {
        const tm = ((stypes === null) ? null : xaSbGetVal((" ?typmeta:" + hs), stypes));
        if (((!(tm === null)) && (nth(0n, tm) > 0n))) {
          return true;
        } else {
          return xaXifRawHasParamP(xaRevPrepend(tail(x), rem), stypes);
        }
      }
    } else if (pairp(x)) {
      return xaXifRawHasParamP(cons(head(x), cons(tail(x), rem)), stypes);
    } else {
      return xaXifRawHasParamP(rem, stypes);
    }
  }
}

/** Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed). */
export function xaXifRecordGfn(fname: unknown, rawptypes: unknown, rawret: unknown, hasret: unknown, fntps: unknown, needGen: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st0 = ((tt === null) ? null : head(tail(tt)));
  const st1 = (
    ((al_truthy(needGen) || (!(fntps === null))) &&
      ((st0 === null) || (xaSbGet(" ?has_gen", st0) === null)))
      ? xaSbPut(" ?has_gen", true, st0)
      : st0
  );
  if (((st1 === null) || (xaSbGet(" ?has_gen", st1) === null))) {
    return mod;
  } else {
    const st2 = xaSbPut((" ?gfn:" + fname), cons(rawptypes, (al_truthy(hasret) ? rawret : null)), st1);
    const st3 = ((fntps === null) ? st2 : xaSbPut((" ?gfntp:" + fname), fntps, st2));
    return xaCmodSetTyptbl(mod, [ft, st3]);
  }
}

/**
 * Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
 * (strictly: an unknown bare name is not assumed to be a struct).
 */
export function xaXifTypeKnownP(rawt: unknown, stypes: unknown, fntpset: unknown): unknown {
  return xaIsTypeExprLoop([cons(rawt, null)], stypes, true, fntpset, true, true);
}

/**
 * Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
 * struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
 * an alias name as a struct.
 */
export function xaXifChkKnownType(rawt: unknown, stypes: unknown, fntpset: unknown, name: unknown): unknown {
  if (al_truthy(xaXifTypeKnownP(rawt, stypes, fntpset))) {
    return true;
  } else {
    throw new Error(("Link error: interface of " + (name + (" references unknown type " + xaStdFormatSexp(rawt)))));
  }
}

/**
 * Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a legacy string-spelled type
 * (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
 */
export function xaXifSanitizeParams(ps: unknown, stypes: unknown, fntpset: unknown, name: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if (((pairp(p) && pairp(tail(p))) === null)) {
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(p, acc));
    } else if (stringp(nth(1n, p))) {
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(head(p), acc));
    } else {
      const _ok = xaXifChkKnownType(nth(1n, p), stypes, fntpset, name);
      return xaXifSanitizeParams(tail(ps), stypes, fntpset, name, cons(p, acc));
    }
  }
}

/** Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module. */
export function xaXifApplySigIf(name: unknown, stub0: unknown, ifm: unknown, mod: unknown): unknown {
  const stub = (
    (ifm === null)
      ? stub0
      : (() => {
        const ex = xaExpandTypeAliasesIf([stub0], ifm);
        if (pairp(ex)) {
          return head(ex);
        } else {
          return stub0;
        }
      })()
  );
  const tt0 = xaCmodTyptbl(mod);
  const stypes = ((tt0 === null) ? null : head(tail(tt0)));
  const hdr = (pairp(tail(stub)) ? nth(1n, stub) : null);
  const isgenfn = pairp(hdr);
  const hinfo = (al_truthy(isgenfn) ? xaParseFnHdr(hdr, "Function error") : null);
  const fntps = (al_truthy(isgenfn) ? nth(2n, hinfo) : null);
  const fneff = (al_truthy(isgenfn) ? nth(3n, hinfo) : null);
  const fntpset = ((fntps === null) ? null : xaStrListToAvl(fntps, null));
  const effset = ((fneff === null) ? null : xaStrListToAvl(fneff, null));
  const rawparams = nth(2n, stub);
  const pu = xaParseParamUniques(rawparams, null, null);
  const params = xaXifSanitizeParams(rawparams, stypes, fntpset, name, null);
  const pr = xaParseTypedParamsTp(params, stypes, fntpset, null, null, null, null, null);
  const sig = xaSplitDefunSig(tail(tail(tail(stub))));
  const rawret0 = (
    al_truthy(head(sig))
      ? head(xaSplitRetRefinementTp(nth(1n, sig), stypes, true, fntpset))
      : null
  );
  const retOk = (
    al_truthy(head(sig))
      ? ((!stringp(rawret0)) ? xaXifChkKnownType(rawret0, stypes, fntpset, name) : null)
      : null
  );
  const rawret = (al_truthy(retOk) ? rawret0 : null);
  const rtype = (al_truthy(retOk) ? xaNormTypeValIn(rawret, stypes, true, fntpset, true) : 0n);
  const runiq = (
    (al_truthy(head(sig)) && al_truthy(xaTypeIsUniqueP(rawret0)))
      ? xaTypeUniqueBase(rawret0)
      : null
  );
  const sname = (al_truthy(isgenfn) ? String(head(hdr)) : (symbolp(hdr) ? String(hdr) : name));
  const rawptypes = nth(4n, pr);
  const _effok = xaValidateFnTypeEffs((al_truthy(retOk) ? cons(rawret, rawptypes) : rawptypes), effset);
  const cres = (al_truthy(nth(2n, sig)) ? xaParseFnCapSpecIn(nth(3n, sig), effset) : null);
  const fneffdecl = ((cres === null) ? null : nth(1n, cres));
  const needGen = (
    al_truthy(isgenfn)
      ? isgenfn
      : (
        (!(fneff === null))
          ? true
          : (
            (!(fneffdecl === null))
              ? true
              : xaXifRawHasParamP((al_truthy(retOk) ? cons(rawret, rawptypes) : rawptypes), stypes)
          )
      )
  );
  const mod1 = xaXifRecordXu(name, head(pu), xaScanRecordFnmeta(sname, cons(tail(pu), head(pu)), runiq, null, mod));
  const mod2 = xaXifPutExtft(name, nth(1n, pr), rtype, nth(2n, pr), mod1);
  const mod3 = (al_equal(sname, name) ? mod2 : xaXifPutExtft(sname, nth(1n, pr), rtype, nth(2n, pr), mod2));
  const mod4 = xaXifRecordGfn(name, rawptypes, rawret, retOk, fntps, needGen, mod3);
  const mod5 = (
    al_equal(sname, name)
      ? mod4
      : xaXifRecordGfn(sname, rawptypes, rawret, retOk, fntps, needGen, mod4)
  );
  const mod6 = xaScanRecordFneff(name, fneff, fneffdecl, mod5);
  if (al_equal(sname, name)) {
    return mod6;
  } else {
    return xaScanRecordFneff(sname, fneff, fneffdecl, mod6);
  }
}

/** Wrapper registering a single `xif-sig` stub without sibling type-alias metas. */
export function xaXifApplySig(name: unknown, stub: unknown, mod: unknown): unknown {
  return xaXifApplySigIf(name, stub, null, mod);
}

/** Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table. */
export function xaXifPutExtft(name: unknown, ptypes: unknown, rtype: unknown, hastyp: unknown, mod: unknown): unknown {
  if ((al_truthy(hastyp) || (!(al_equal(rtype, 0n))))) {
    const tt = xaCmodTyptbl(mod);
    const ft = ((tt === null) ? null : head(tt));
    const st = ((tt === null) ? null : head(tail(tt)));
    const old = (() => {
      const h = xaSbGet(" ?extft", st);
      if ((h === null)) {
        return null;
      } else {
        return tail(h);
      }
    })();
    return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)]);
  } else {
    return mod;
  }
}

/**
 * Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
 * `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
 */
export function xaXifApplySigsLoop(items: unknown, ifm: unknown, mod: unknown): unknown {
  if ((items === null)) {
    return mod;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      return xaXifApplySigsLoop(tail(items), ifm, xaXifApplySigIf(nth(1n, it), nth(3n, it), ifm, mod));
    } else if (al_truthy(xaXifItemKindP(it, "xif-ustd"))) {
      return xaXifApplySigsLoop(tail(items), ifm, xaScanPreMarkUserStd(nth(1n, it), mod));
    } else {
      return xaXifApplySigsLoop(tail(items), ifm, mod);
    }
  }
}

/** Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types. */
export function xaXifStubRawTypes(stub: unknown): unknown {
  const ps = (pairp(tail(tail(stub))) ? nth(2n, stub) : null);
  const sig = xaSplitDefunSig((pairp(tail(tail(stub))) ? tail(tail(tail(stub))) : null));
  const pts = xaXifParamRawTypes(ps, null);
  if ((al_truthy(head(sig)) && (!(stringp(nth(1n, sig)))))) {
    return cons(nth(1n, sig), pts);
  } else {
    return pts;
  }
}

/** Collects the declared raw types of a stub parameter list (non-string annotations only). */
export function xaXifParamRawTypes(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else if ((pairp(head(ps)) && pairp(tail(head(ps))) && (!(stringp(nth(1n, head(ps))))))) {
    return xaXifParamRawTypes(tail(ps), cons(nth(1n, head(ps)), acc));
  } else {
    return xaXifParamRawTypes(tail(ps), acc);
  }
}

/**
 * Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
 * whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
 */
export function xaXifSigsNeedGenP(items: unknown, ifm: unknown, stypes: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const it = head(items);
    if (al_truthy(xaXifItemKindP(it, "xif-sig"))) {
      const stub0 = nth(3n, it);
      const stub = (
        (ifm === null)
          ? stub0
          : (() => {
            const ex = xaExpandTypeAliasesIf([stub0], ifm);
            if (pairp(ex)) {
              return head(ex);
            } else {
              return stub0;
            }
          })()
      );
      const hdr = (pairp(tail(stub)) ? nth(1n, stub) : null);
      if ((pairp(hdr) || al_truthy(xaXifRawHasParamP(xaXifStubRawTypes(stub), stypes)))) {
        return true;
      } else {
        return xaXifSigsNeedGenP(tail(items), ifm, stypes);
      }
    } else {
      return xaXifSigsNeedGenP(tail(items), ifm, stypes);
    }
  }
}

/**
 * Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
 * BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
 */
export function xaXifPreMarkGen(items: unknown, ifm: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((!(st === null)) && al_truthy(xaSbHasP(" ?has_gen", st)))) {
    return mod;
  } else if (al_truthy(xaXifSigsNeedGenP(items, ifm, st))) {
    return xaScanPreMarkGen(mod);
  } else {
    return mod;
  }
}

/** Apply all `xif-sig` items from sibling modules before scanning and type-checking the current XAO unit. */
export function xaXifApplySigs(items: unknown, mod: unknown): unknown {
  return xaXifApplySigsLoop(items, xaXifPickItemMetas(items, null), mod);
}

/**
 * Expand built-in macros (`struct`/`data`/type aliases) against sibling metas, enforce reserved stdlib names on
 * expanded defs (unless compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
 */
export function xaXifScanUnit(forms: unknown, objid: unknown, items: unknown, ifm: unknown, mod: unknown): unknown {
  const _pchk = xaCheckPureSyntax(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModulesIf(forms, ifm) : forms);
  const xforms = xaExpandMacrosSeeded(mforms, ifm);
  const _rsv = (al_equal(objid, "std_") ? true : xaXaoChkReservedDefs(xforms));
  const aliasMetas = xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm));
  const __th_1 = mod;
  const __th_2 = xaScanPreMetas(ifm, __th_1);
  const __th_3 = xaXifPreMarkGen(items, aliasMetas, __th_2);
  const __th_4 = xaScanPreMetas(xforms, __th_3);
  const __th_5 = xaScanTopRaw(xforms, __th_4);
  return xaXifApplySigsLoop(items, aliasMetas, __th_5);
}

/** Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing. */
export function xaUxdWsP(ch: bigint): boolean {
  return (al_equal(ch, 32n) || (al_equal(ch, 9n) || al_equal(ch, 13n)));
}

/** Advance an index past leading horizontal whitespace in a daemon manifest line. */
export function xaUxdSkipWsL(s: string, i: bigint, end: bigint): bigint {
  if ((i >= end)) {
    return i;
  } else if (al_truthy(xaUxdWsP(al_at(s, i)))) {
    return xaUxdSkipWsL(s, (i + 1n), end);
  } else {
    return i;
  }
}

/** Trim trailing horizontal whitespace from a daemon manifest line. */
export function xaUxdTrimWsR(s: string, l0: bigint, i: bigint): bigint {
  if ((i <= l0)) {
    return i;
  } else if (al_truthy(xaUxdWsP(al_at(s, (i - 1n))))) {
    return xaUxdTrimWsR(s, l0, (i - 1n));
  } else {
    return i;
  }
}

/** Join a base directory and relative file path for daemon manifest resolution. */
export function xaUxdJoinPath(dir: string, rel: string): string {
  if (al_equal(dir, ".")) {
    return rel;
  } else if (al_equal(dir, "/")) {
    return ("/" + rel);
  } else {
    return (dir + ("/" + rel));
  }
}

/** Check via `sys-stat` whether a path exists and is a regular non-directory file. */
/** @caps !fs-ro */
export function xaUxdRegfileP(p: unknown): unknown {
  const st = sysStat(p);
  if ((st === null)) {
    return null;
  } else {
    return al_bool((nth(3n, st) === null));
  }
}

/** Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files. */
/** @caps !fs-ro */
export function xaUxdManLoop(text: unknown, pos: unknown, n: unknown, mdir: unknown, acc: unknown): unknown {
  if ((pos >= n)) {
    return cons(true, reverse(acc));
  } else {
    const nl = stringFind(text, "\n", pos);
    const rawEnd = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : (nl + 1n));
    const l0 = xaUxdSkipWsL(text, pos, rawEnd);
    const l1 = xaUxdTrimWsR(text, l0, rawEnd);
    if (((l0 >= l1) || al_equal(al_at(text, l0), 35n))) {
      return xaUxdManLoop(text, nxt, n, mdir, acc);
    } else {
      const entry = al_sub(text, l0, l1);
      const fpath = (al_equal(al_at(entry, 0n), 47n) ? entry : xaUxdJoinPath(mdir, entry));
      if ((xaUxdRegfileP(fpath) === null)) {
        return cons(null, ("manifest entry not found: " + entry));
      } else {
        const pforms = xaStdParseLisp(readFile(fpath));
        return xaUxdManLoop(text, nxt, n, mdir, xaRevPrepend(pforms, acc));
      }
    }
  }
}

/** Load and parse all source files listed in a compiler-daemon manifest file. */
/** @caps !fs-ro */
export function xaUxdReadManifest(mpath: unknown, cwd: unknown): unknown {
  if ((xaUxdRegfileP(mpath) === null)) {
    return cons(null, ("manifest file not found: " + mpath));
  } else {
    const text = readFile(mpath);
    return xaUxdManLoop(text, 0n, al_len(text), cwd, null);
  }
}

/** Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed. */
export function xaUxdOneLineLoop(s: string, i: bigint, n: bigint, acc: XaCompStrList): string {
  if ((i >= n)) {
    return xaJoinRev(acc);
  } else {
    const c = al_at(s, i);
    const p = ((al_equal(c, 10n) || al_equal(c, 13n)) ? " " : al_sub(s, i, (i + 1n)));
    return xaUxdOneLineLoop(s, (i + 1n), n, cons(p, acc));
  }
}

/** Sanitize an arbitrary message string into a single-line daemon response. */
export function xaUxdOneLine(s: string): string {
  return xaUxdOneLineLoop(s, 0n, al_len(s), null);
}

/** Write a bounded-timeout reply to a client Unix socket fd and close it. */
/** @caps !net */
export function xaUxdReplyClose(cfd: unknown, msg: unknown): unknown {
  const _ = unixWriteBounded(cfd, msg, 2000n);
  return unixClose(cfd);
}

/** Verify a single capability token requested for daemon eval is empty or `none`. */
export function xaUxdEvalCapSafeP(c: string): boolean {
  return (al_equal(c, "") || al_equal(c, "none"));
}

/** Verify every comma-separated capability token in a daemon eval request is safe (`none`). */
export function xaUxdEvalCapsListOkP(xs: XaCompStrList): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaUxdEvalCapSafeP(head(xs)))) {
    return xaUxdEvalCapsListOkP(tail(xs));
  } else {
    return null;
  }
}

/** Reject any daemon `(eval ...)` request asking for capabilities beyond `none`. */
export function xaUxdEvalCapsOkP(caps: unknown): unknown {
  if ((caps === null)) {
    return true;
  } else if (stringp(caps)) {
    if ((al_equal(caps, "") || al_equal(caps, "none"))) {
      return true;
    } else {
      return xaUxdEvalCapsListOkP(xaSplitComma(caps));
    }
  } else {
    return null;
  }
}

/** Check that a daemon compile request path is a non-empty absolute path starting with `/`. */
export function xaUxdAbsolutePathP(path: unknown): unknown {
  return (stringp(path) && (al_bool((al_len(path) > 0n)) && al_equal(al_at(path, 0n), 47n)));
}

/**
 * Backend a `compile-v2` request selects: its optional 15th element ("elf" or "air-m4b"), "elf" for the 13- and
 * 14-element forms, or nil for any other value.
 */
export function xaUxdReqBackend(req: unknown): unknown {
  const b = xaNthSafe(14n, req);
  if (((b === null) || al_equal(b, "elf"))) {
    return "elf";
  } else if (al_equal(b, "air-m4b")) {
    return "air-m4b";
  } else {
    return null;
  }
}

/**
 * Validate a 13-, 14- or 15-element `compile-v2` daemon request (compiler binary fingerprint, a backend this daemon
 * serves: `elf` needs the legacy daemon, `legacy-p`) and read/parse its source or manifest.
 */
/** @caps !fs */
export function xaUxdReadCompileReq(req: unknown, fingerprint: unknown, legacyP: unknown): unknown {
  const rlen = xaListLen(req);
  const backend = xaUxdReqBackend(req);
  if ((((!(al_equal(rlen, 13n))) && (!(al_equal(rlen, 14n))) && (!(al_equal(rlen, 15n)))) ||
    (!(al_equal(nth(11n, req), fingerprint))))) {
    return cons(null, "bad compile request or compiler identity mismatch");
  } else if ((backend === null)) {
    return cons(null, "unsupported compile backend");
  } else if ((al_equal(backend, "elf") && (!al_truthy(legacyP)))) {
    return cons(null, "backend elf unavailable: this daemon serves --backend air-m4b only");
  } else {
    const srcPath = nth(1n, req);
    const outPath = nth(2n, req);
    const isMan = nth(9n, req);
    if (((xaUxdAbsolutePathP(srcPath) === null) ||
      (xaUxdAbsolutePathP(outPath) === null) ||
      (xaUxdAbsolutePathP(nth(12n, req)) === null))) {
      return cons(null, "bad compile paths");
    } else if (al_truthy(isMan)) {
      return xaUxdReadManifest(srcPath, nth(12n, req));
    } else if ((xaUxdRegfileP(srcPath) === null)) {
      return cons(null, "file not found");
    } else {
      return cons(true, xaStdParseLisp(readFile(srcPath)));
    }
  }
}

/** Compile pre-macro-expanded forms for a daemon `compile-v2` request against the cached runtime prefix and write the ELF output. */
/** @caps !fs */
export function xaUxdHandleCompilePre(forms: unknown, req: unknown, pfx: unknown): unknown {
  const outPath = nth(2n, req);
  const caps = nth(3n, req);
  const shk = nth(4n, req);
  const pure = nth(5n, req);
  const o2 = nth(6n, req);
  const contracts = nth(7n, req);
  const traceFn = nth(8n, req);
  const prof = nth(10n, req);
  const tcRaw = xaNthSafe(13n, req);
  const strictTc = al_eq(tcRaw, sym("strict"));
  const noTc = (al_bool((!al_truthy(strictTc))) && al_bool((!(tcRaw === null))));
  const cspec = ((caps === null) ? null : xaParseCapsSpec(caps));
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const cflags0 = (
    (al_truthy(contracts) || (!(cspec === null)) || (!(tfn === null)))
      ? [contracts, cspec, null, tfn]
      : null
  );
  const cflags = xaCflagsWithTc(cflags0, noTc, strictTc);
  const packed = xaCompileStreamOpts3Pre(forms, pfx, shk, prof, pure, o2, cflags);
  const _ = xaWriteElfRaw(outPath, packed);
  return ("OK " + (String(head(packed)) + "\n"));
}

/**
 * Compile pre-macro-expanded forms for an `air-m4b` daemon request through the portable M4b pipeline (request caps,
 * shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold `alien --backend air-m4b` build) and write the ELF.
 */
/** @caps (!jit !try !fs) */
export function xaUxdHandleCompileAir(forms: unknown, req: unknown): unknown {
  const caps = nth(3n, req);
  const traceFn = nth(8n, req);
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const tcRaw = xaNthSafe(13n, req);
  const tcMode = (al_eq(tcRaw, sym("strict")) ? sym("strict") : ((!(tcRaw === null)) ? true : null));
  const cmod = xaAirPrepCmodTc(forms, ((caps === null) ? "all" : caps), nth(4n, req), nth(10n, req), nth(5n, req), nth(6n, req), nth(7n, req), tfn, true, tcMode, true);
  const packed = xaCompileAirM4bCmodElf(cmod, nth(10n, req));
  const _ = xaWriteElfRaw(nth(2n, req), packed);
  return ("OK " + (String(head(packed)) + "\n"));
}

/** Error payload of a failed `xa-try` (or an error message) as text. */
export function xaUxdErrText(v: unknown): unknown {
  if (stringp(v)) {
    return v;
  } else {
    return formatSexp(v);
  }
}

/** Single-line `ERR <msg>` daemon reply for an error payload. */
export function xaUxdErrLine(v: unknown): unknown {
  return ("ERR " + (xaUxdOneLine(xaUxdErrText(v)) + "\n"));
}

/** Compile a prepared `air-m4b` request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line. */
/** @caps (!jit !try !fs) */
export function xaUxdCompileAirReply(req: unknown, forms: unknown): unknown {
  const res = xaTry(
    (() => {
      return xaUxdHandleCompileAir(forms, req);
    })
  );
  if (al_equal(al_at(res, 0n), sym("ok"))) {
    return al_at(res, 1n);
  } else {
    return xaUxdErrLine(al_at(res, 1n));
  }
}

/**
 * Compile a prepared `elf` request against the legacy runtime prefix `pfx` (built under `xa-try` on the first `elf`
 * request), reply, and return the prefix boxed in a list so the daemon keeps it warm for later `elf` requests.
 */
/** @caps (!try !fs !net) */
export function xaUxdCompileElfReply(cfd: unknown, req: unknown, forms: unknown, pfx: unknown): unknown {
  const pres = (
    (pfx === null)
      ? xaTry(
        (() => {
          return xaRtStreamPrefix();
        })
      )
      : [sym("ok"), pfx]
  );
  if ((!(al_equal(al_at(pres, 0n), sym("ok"))))) {
    const _ = xaUxdReplyClose(cfd, xaUxdErrLine(al_at(pres, 1n)));
    return [null];
  } else {
    const p = al_at(pres, 1n);
    const res = xaTry(
      (() => {
        return xaUxdHandleCompilePre(forms, req, p);
      })
    );
    const _ = xaUxdReplyClose(cfd, (al_equal(al_at(res, 0n), sym("ok")) ? al_at(res, 1n) : xaUxdErrLine(al_at(res, 1n))));
    return [p];
  }
}

/** Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`). */
export function xaUxdEvalParse(req: unknown): unknown {
  const rlen = xaListLen(req);
  if (((!(al_equal(rlen, 7n))) && (!(al_equal(rlen, 8n))))) {
    return cons(null, "bad eval request");
  } else {
    const formsRaw = nth(1n, req);
    const fnName = nth(2n, req);
    const argsRaw = nth(3n, req);
    const caps = nth(4n, req);
    const mbRaw = nth(5n, req);
    const msRaw = nth(6n, req);
    const tcRaw = xaNthSafe(7n, req);
    const tcMode = (al_eq(tcRaw, sym("strict")) ? sym("strict") : ((!(tcRaw === null)) ? true : null));
    if ((stringp(fnName) === null)) {
      return cons(null, "bad eval fn name");
    } else if ((xaUxdEvalCapsOkP(caps) === null)) {
      return cons(null, "eval daemon forbids requested capability");
    } else {
      const maxBytes = ((numberp(mbRaw) && (mbRaw > 0n)) ? ((mbRaw > 67108864n) ? 67108864n : mbRaw) : 1048576n);
      const maxSteps = ((numberp(msRaw) && (msRaw > 0n)) ? ((msRaw > 10000000n) ? 10000000n : msRaw) : 1000000n);
      const forms = (stringp(formsRaw) ? xaStdParseLisp(formsRaw) : formsRaw);
      const args = (
        stringp(argsRaw)
          ? (
            (al_equal(argsRaw, "") || al_equal(argsRaw, "()"))
              ? null
              : (() => {
                const ap = xaStdParseLisp(argsRaw);
                if ((ap === null)) {
                  return null;
                } else {
                  return head(ap);
                }
              })()
          )
          : argsRaw
      );
      return cons(true, [forms, fnName, args, ((caps === null) ? "none" : caps), maxBytes, maxSteps, tcMode]);
    }
  }
}

/** Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`. */
/** @caps !jit */
export function xaUxdRunEval(line: unknown): unknown {
  const parsed = xaStdParseLisp(line);
  if (((pairp(head(parsed)) === null) ||
    al_truthy(tail(parsed)) ||
    (!(al_eq(head(head(parsed)), sym("eval")))))) {
    return "ERR bad eval request";
  } else {
    const p = xaUxdEvalParse(head(parsed));
    if ((head(p) === null)) {
      return ("ERR " + tail(p));
    } else {
      const spec = tail(p);
      const res = xaJitSandbox(
        nth(0n, spec),
        nth(1n, spec),
        nth(2n, spec),
        nth(3n, spec),
        nth(4n, spec),
        nth(5n, spec)
      );
      if (al_equal(al_at(res, 0n), sym("ok"))) {
        return ("OK " + xaUxdOneLine(formatSexp(al_at(res, 1n))));
      } else {
        const value = al_at(res, 1n);
        return ("ERR " + xaUxdOneLine((stringp(value) ? value : formatSexp(value))));
      }
    }
  }
}

/** Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin. */
/** @caps (!io !jit) */
export function xaUxdEvalWorker(): unknown {
  return xaUxdRunEval(readLine());
}

/** Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`). */
export function xaUxdEvalTcMode(line: string): unknown {
  const pres = xaStdParseLispTry(line);
  if ((!(al_eq(al_at(pres, 0n), sym("ok"))))) {
    return null;
  } else {
    const parsed = al_at(pres, 1n);
    if ((pairp(head(parsed)) && (tail(parsed) === null) && al_eq(head(head(parsed)), sym("eval")))) {
      const v = xaNthSafe(7n, head(parsed));
      if (al_eq(v, sym("strict"))) {
        return sym("strict");
      } else if ((!(v === null))) {
        return true;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Inspect a raw daemon `(eval ...)` wire line to check whether its optional 8th element requests `--no-typecheck`. */
export function xaUxdEvalNoTcP(line: string): boolean {
  return al_eq(xaUxdEvalTcMode(line), true);
}

/** Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely. */
/** @caps (!exec !net) */
export function xaUxdHandleEval(cfd: unknown, line: string): unknown {
  const tcm = xaUxdEvalTcMode(line);
  const cmd = (al_eq(tcm, sym("strict")) ? "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" : ((!(tcm === null)) ? "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" : "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"));
  const res = sysExec(["/bin/sh", "-c", cmd], (line + "\n"));
  const out = head(tail(res));
  if ((al_equal(head(res), 0n) && (al_len(out) > 0n) && (al_len(out) <= 262144n))) {
    return xaUxdReplyClose(cfd, (xaUxdOneLine(out) + "\n"));
  } else {
    return xaUxdReplyClose(cfd, "ERR eval worker failed or exceeded a resource limit\n");
  }
}

/**
 * Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try` (`legacy-p`: this
 * daemon also serves `elf`), read its sources and expand user macros: `(t req . forms)` or `(nil . err-msg)`.
 */
/** @caps (!try !fs !jit) */
export function xaUxdPrepCompile(line: string, fingerprint: unknown, legacyP: unknown): unknown {
  const pres = xaStdParseLispTry(line);
  if ((!(al_eq(al_at(pres, 0n), sym("ok"))))) {
    return cons(null, "parse error");
  } else {
    const parsed = al_at(pres, 1n);
    if ((!(pairp(head(parsed)) && (tail(parsed) === null) && al_eq(head(head(parsed)), sym("compile-v2"))))) {
      return cons(null, "bad compile request");
    } else {
      const req = head(parsed);
      const rres = xaTry(
        (() => {
          return xaUxdReadCompileReq(req, fingerprint, legacyP);
        })
      );
      if ((!(al_equal(al_at(rres, 0n), sym("ok"))))) {
        return cons(null, xaUxdErrText(al_at(rres, 1n)));
      } else if ((head(al_at(rres, 1n)) === null)) {
        return cons(null, tail(al_at(rres, 1n)));
      } else {
        const ures = xaExpandUserMacrosTry(tail(al_at(rres, 1n)));
        if ((head(ures) === null)) {
          return ures;
        } else {
          return cons(true, cons(req, tail(ures)));
        }
      }
    }
  }
}

/**
 * Handle the backend-neutral daemon commands of one request line (`(ping)`, `(identity)`, `(flavor)` (the backend the
 * daemon compiles: "elf" or "air-m4b"), `(eval ...)`, oversized and unknown requests reply and return t; `(quit)`
 * replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
 */
/** @caps (!exec !net) */
export function xaUxdDispatchControl(cfd: unknown, line: unknown, fingerprint: unknown, flavor: unknown): unknown {
  if (al_equal(line, "(ping)")) {
    const _ = xaUxdReplyClose(cfd, "PONG\n");
    return true;
  } else if (al_equal(line, "(identity)")) {
    const _ = xaUxdReplyClose(cfd, ("PONG " + (fingerprint + "\n")));
    return true;
  } else if (al_equal(line, "(flavor)")) {
    const _ = xaUxdReplyClose(cfd, ("FLAVOR " + (flavor + "\n")));
    return true;
  } else if (al_equal(line, "(quit)")) {
    const _ = xaUxdReplyClose(cfd, "BYE\n");
    return null;
  } else if ((al_len(line) > 65535n)) {
    const _ = xaUxdReplyClose(cfd, "ERR daemon request too large\n");
    return true;
  } else if (al_truthy(stringEqAt(line, 0n, "(eval "))) {
    const _ = xaUxdHandleEval(cfd, line);
    return true;
  } else if (al_truthy(stringEqAt(line, 0n, "(compile-v2 "))) {
    return sym("compile");
  } else {
    const _ = xaUxdReplyClose(cfd, "ERR unknown command\n");
    return true;
  }
}

/**
 * Route one portable-daemon request: control and eval commands plus `air-m4b` compiles (an `elf` compile is refused,
 * so the client falls back to a cold compile); returns nil after `(quit)`.
 */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdDispatchAir(cfd: unknown, line: unknown, fingerprint: unknown): unknown {
  const ctl = xaUxdDispatchControl(cfd, line, fingerprint, "air-m4b");
  if ((!(al_eq(ctl, sym("compile"))))) {
    return ctl;
  } else {
    const pr = xaUxdPrepCompile(line, fingerprint, null);
    const _ = xaUxdReplyClose(cfd, (
      al_truthy(head(pr))
        ? xaUxdCompileAirReply(head(tail(pr)), tail(tail(pr)))
        : xaUxdErrLine(tail(pr))
    ));
    return true;
  }
}

/**
 * Route one legacy-daemon request like `xa-uxd-dispatch-air`, also serving `elf` compiles against the lazily built
 * legacy runtime prefix `pfx`; returns nil after `(quit)`, else the (possibly new) prefix boxed in a list.
 */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdDispatch(cfd: unknown, line: unknown, pfx: unknown, fingerprint: unknown): unknown {
  const ctl = xaUxdDispatchControl(cfd, line, fingerprint, "elf");
  if ((ctl === null)) {
    return null;
  } else if ((!(al_eq(ctl, sym("compile"))))) {
    return [pfx];
  } else {
    const pr = xaUxdPrepCompile(line, fingerprint, true);
    if ((head(pr) === null)) {
      const _ = xaUxdReplyClose(cfd, xaUxdErrLine(tail(pr)));
      return [pfx];
    } else if (al_equal(xaUxdReqBackend(head(tail(pr))), "air-m4b")) {
      const _ = xaUxdReplyClose(cfd, xaUxdCompileAirReply(head(tail(pr)), tail(tail(pr))));
      return [pfx];
    } else {
      return xaUxdCompileElfReply(cfd, head(tail(pr)), tail(tail(pr)), pfx);
    }
  }
}

/** Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0. */
/** @caps (!net !fs) */
export function xaUxdShutdown(lfd: unknown, sockPath: unknown): unknown {
  const _ = unixClose(lfd);
  const _2 = sysUnlink(sockPath);
  return 0n;
}

/** Accept loop of the portable warm daemon: serve one bounded request line per connection until `(quit)`. */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdLoopAir(lfd: unknown, sockPath: unknown, fingerprint: unknown): unknown {
  const cfd = unixAccept(lfd);
  if ((cfd === null)) {
    return xaUxdShutdown(lfd, sockPath);
  } else {
    const line = unixReadLineBounded(cfd, 65535n, 2000n);
    if (((line === null) || al_equal(al_len(line), 0n))) {
      const _ = unixClose(cfd);
      return xaUxdLoopAir(lfd, sockPath, fingerprint);
    } else if (al_truthy(xaUxdDispatchAir(cfd, line, fingerprint))) {
      return xaUxdLoopAir(lfd, sockPath, fingerprint);
    } else {
      return xaUxdShutdown(lfd, sockPath);
    }
  }
}

/** Accept loop of the legacy warm daemon, threading the lazily built legacy runtime prefix `pfx` between requests. */
/** @caps (!exec !net !try !fs !jit) */
export function xaUxdLoop(lfd: unknown, sockPath: unknown, pfx: unknown, fingerprint: unknown): unknown {
  const cfd = unixAccept(lfd);
  if ((cfd === null)) {
    return xaUxdShutdown(lfd, sockPath);
  } else {
    const line = unixReadLineBounded(cfd, 65535n, 2000n);
    if (((line === null) || al_equal(al_len(line), 0n))) {
      const _ = unixClose(cfd);
      return xaUxdLoop(lfd, sockPath, pfx, fingerprint);
    } else {
      const st = xaUxdDispatch(cfd, line, pfx, fingerprint);
      if ((st === null)) {
        return xaUxdShutdown(lfd, sockPath);
      } else {
        return xaUxdLoop(lfd, sockPath, head(st), fingerprint);
      }
    }
  }
}

/** Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`. */
/** @caps !exec */
export function xaUxdSelfFingerprint(): unknown {
  const identity = sysExec(["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "");
  if ((!(al_equal(head(identity), 0n)))) {
    throw new Error("could not fingerprint running compiler");
  } else {
    const fp = head(tail(identity));
    return al_sub(fp, 0n, (al_len(fp) - 1n));
  }
}

/**
 * Portable warm compiler daemon (`alien --backend air-m4b --daemon-start`): listens on `sock-path` and serves
 * `air-m4b` compiles, evals and control requests with zero legacy x86-64 codegen.
 */
/** @caps (!exec !net !try !fs !jit) */
export function xaUnixDaemonServeAir(sockPath: unknown): unknown {
  const fingerprint = xaUxdSelfFingerprint();
  const lfd = unixListen(sockPath);
  if ((lfd === null)) {
    throw new Error(("unix-listen failed: " + sockPath));
  } else {
    return xaUxdLoopAir(lfd, sockPath, fingerprint);
  }
}

/**
 * Legacy warm compiler daemon (`alien --daemon-start`): like `xa-unix-daemon-serve-air`, plus `elf` compiles against
 * the legacy runtime prefix, built on the first `elf` request.
 */
/** @caps (!exec !net !try !fs !jit) */
export function xaUnixDaemonServe(sockPath: unknown): unknown {
  const fingerprint = xaUxdSelfFingerprint();
  const lfd = unixListen(sockPath);
  if ((lfd === null)) {
    throw new Error(("unix-listen failed: " + sockPath));
  } else {
    return xaUxdLoop(lfd, sockPath, null, fingerprint);
  }
}

/** Tail-recursive generic list filter retaining elements satisfying `pred` in original order. */
export function xaCompFilterList<A>(pred: XaCompPred<A>, xs: readonly A[], acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if (al_truthy(pred(x))) {
      return xaCompFilterList(pred, tail(xs), cons(x, acc));
    } else {
      return xaCompFilterList(pred, tail(xs), acc);
    }
  }
}

/** Predicate recognizing embedded `xa-std-*` stdlib function names. */
export function xaCompStdFunnameP(nm: string): boolean {
  return (al_bool((al_len(nm) >= 7n)) && al_equal(al_sub(nm, 0n, 7n), "xa-std-"));
}

/** Predicate recognizing non-stdlib (user/compiler) function names. */
export function xaCompUserFunnameP(nm: string): boolean {
  return al_bool((!al_truthy(xaCompStdFunnameP(nm))));
}

/** Filter module function names to exclude embedded `xa-std-*` stdlib functions for Lean 4 IR export. */
export function xaFilterUserFunnames(names: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  return xaCompFilterList(xaCompUserFunnameP, names, acc);
}

/** Filter module function names to keep only embedded `xa-std-*` stdlib functions for Lean 4 IR export. */
export function xaFilterStdFunnames(names: XaCompStrList, acc: XaCompStrList): XaCompStrList {
  return xaCompFilterList(xaCompStdFunnameP, names, acc);
}

/** Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed). */
export function xaLeanNat(n: unknown): unknown {
  if ((numberp(n) && (n >= 0n))) {
    return String(n);
  } else {
    return "999";
  }
}

/** Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel). */
export function xaLeanInt(n: unknown): unknown {
  if ((numberp(n) === null)) {
    return "18446744073709551616";
  } else if ((n < 0n)) {
    return xaCat3("(", String(n), ")");
  } else {
    return String(n);
  }
}

/** Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed. */
export function xaLeanPushInvalid(op: unknown, acc: unknown): unknown {
  return cons((".invalidOp " + xaLeanNat(op)), acc);
}

/** Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement. */
export function xaLeanPushBr(op: unknown, lbl: unknown, nextva: unknown, tbl: unknown, acc: unknown): unknown {
  const dst = xaSbGetVal(lbl, tbl);
  if ((dst === null)) {
    return xaLeanPushInvalid(op, acc);
  } else {
    const rel = (dst - nextva);
    return cons(xaCat4(".branchRel ", xaLeanNat(op), " ", xaLeanInt(rel)), acc);
  }
}

/** Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement. */
export function xaLeanPushBr8(op: unknown, lbl: unknown, nextva: unknown, tbl: unknown, acc: unknown): unknown {
  const dst = xaSbGetVal(lbl, tbl);
  if ((dst === null)) {
    return xaLeanPushInvalid(op, acc);
  } else {
    const rel = (dst - nextva);
    return cons(xaCat4(".branchRel8 ", xaLeanNat(op), " ", xaLeanInt(rel)), acc);
  }
}

/** Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices. */
export function xaLeanPushRegreg(op: unknown, dst: unknown, src: unknown, acc: unknown): unknown {
  return cons(xaCat5(".regReg ", xaLeanNat(op), " ", xaLeanNat(dst), (" " + xaLeanNat(src))), acc);
}

/** Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement. */
export function xaLeanPushRegmem(op: unknown, reg: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".regMem ", xaLeanNat(op), " ", xaLeanNat(reg), " ");
  return cons(xaCat4(p1, xaLeanNat(base), " ", xaLeanInt(disp)), acc);
}

/**
 * Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
 * `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
 */
export function xaLeanPushMemimm(op: unknown, base: unknown, disp: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".memImm32 ", xaLeanNat(op), " ", xaLeanNat(base), " ");
  return cons(xaCat4(p1, xaLeanInt(disp), " ", xaLeanInt(imm)), acc);
}

/** Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement. */
export function xaLeanPushSib(op: unknown, reg: unknown, base: unknown, idx: unknown, scale: unknown, disp: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".sibOp ", xaLeanNat(op), " ", xaLeanNat(reg), " ");
  const p2 = xaCat5(xaLeanNat(base), " ", xaLeanNat(idx), " ", xaLeanNat(scale));
  return cons(xaCat4(p1, p2, " ", xaLeanInt(disp)), acc);
}

/** Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices. */
export function xaLeanPushVex(op: unknown, dst: unknown, src1: unknown, src2: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".vexOp ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons(xaCat4(p1, xaLeanNat(src1), " ", xaLeanNat(src2)), acc);
}

/** Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate. */
export function xaLeanPushVeximm(op: unknown, dst: unknown, src: unknown, imm8: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".vexImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons(xaCat4(p1, xaLeanNat(src), " ", xaLeanNat(imm8)), acc);
}

/** Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction. */
export function xaLeanPushAluimm(op: unknown, dst: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".aluImm32 ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons((p1 + xaLeanInt(imm)), acc);
}

/** Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction. */
export function xaLeanPushShiftimm(op: unknown, dst: unknown, imm: unknown, acc: unknown): unknown {
  const p1 = xaCat5(".shiftImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ");
  return cons((p1 + xaLeanInt(imm)), acc);
}

/** Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move. */
export function xaLeanPushMovimm(dst: unknown, imm: unknown, acc: unknown): unknown {
  return cons(xaCat4(".movImm64 ", xaLeanNat(dst), " ", xaLeanInt(imm)), acc);
}

/** Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations. */
export function xaLeanInstChecks(ins: unknown, va: unknown, tbl: unknown, acc: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 21n:
    case 46n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 52n:
    case 53n:
    case 54n:
    case 55n:
    case 68n:
    case 75n:
    case 103n:
    case 104n:
    case 105n:
    {
      return acc;
    }
    case 47n:
    {
      if ((!(al_truthy(xaSbHasP(nth(1n, ins), tbl))))) {
        return xaLeanPushInvalid(47n, acc);
      } else {
        return acc;
      }
    }
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 29n:
    case 30n:
    case 37n:
    case 56n:
    case 69n:
    case 78n:
    case 139n:
    case 79n:
    case 80n:
    case 82n:
    case 83n:
    case 84n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 92n:
    case 93n:
    case 94n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 132n:
    case 133n:
    case 152n:
    case 153n:
    case 154n:
    case 156n:
    case 158n:
    case 159n:
    case 160n:
    case 163n:
    {
      return xaLeanPushRegreg(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 2n:
    case 14n:
    case 38n:
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 135n:
    {
      return xaLeanPushRegmem(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 3n:
    case 39n:
    case 72n:
    case 73n:
    case 74n:
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return xaLeanPushRegmem(op, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 4n:
    {
      return xaLeanPushMovimm(nth(1n, ins), nth(2n, ins), acc);
    }
    case 142n:
    {
      return xaLeanPushMemimm(142n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 5n:
    {
      return xaLeanPushBr(5n, nth(2n, ins), (va + 6n), tbl, acc);
    }
    case 6n:
    {
      return xaLeanPushBr8(6n, nth(2n, ins), (va + 2n), tbl, acc);
    }
    case 7n:
    {
      return xaLeanPushBr(7n, nth(1n, ins), (va + 5n), tbl, acc);
    }
    case 8n:
    {
      return xaLeanPushBr8(8n, nth(1n, ins), (va + 2n), tbl, acc);
    }
    case 9n:
    {
      return xaLeanPushBr(9n, nth(1n, ins), (va + 5n), tbl, acc);
    }
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 70n:
    {
      return xaLeanPushAluimm(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 15n:
    case 16n:
    {
      const a1 = xaLeanPushRegreg(op, nth(1n, ins), nth(1n, ins), acc);
      return xaLeanPushBr(op, nth(2n, ins), (va + 7n), tbl, a1);
    }
    case 17n:
    {
      const a1 = xaLeanPushRegreg(17n, nth(2n, ins), nth(2n, ins), acc);
      return xaLeanPushBr(17n, nth(1n, ins), (va + 7n), tbl, a1);
    }
    case 18n:
    case 19n:
    case 57n:
    case 58n:
    case 59n:
    case 60n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 67n:
    {
      return xaLeanPushRegreg(op, nth(1n, ins), nth(1n, ins), acc);
    }
    case 20n:
    {
      return xaLeanPushAluimm(20n, 0n, nth(1n, ins), acc);
    }
    case 34n:
    case 35n:
    case 36n:
    {
      return xaLeanPushShiftimm(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 40n:
    {
      return xaLeanPushSib(40n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 0n, xaIdxDisp(ins), acc);
    }
    case 41n:
    {
      return xaLeanPushSib(41n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 0n, xaIdxDisp(ins), acc);
    }
    case 42n:
    {
      return xaLeanPushSib(42n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 120n:
    {
      return xaLeanPushSib(120n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 43n:
    {
      return xaLeanPushSib(43n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 44n:
    {
      return xaLeanPushSib(44n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 45n:
    {
      return xaLeanPushSib(45n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 71n:
    {
      return xaLeanPushAluimm(71n, nth(2n, ins), nth(1n, ins), acc);
    }
    case 76n:
    {
      return xaLeanPushRegreg(76n, nth(2n, ins), nth(3n, ins), acc);
    }
    case 77n:
    {
      const a1 = xaLeanPushRegreg(77n, nth(1n, ins), nth(2n, ins), acc);
      return xaLeanPushAluimm(77n, nth(1n, ins), nth(3n, ins), a1);
    }
    case 108n:
    case 109n:
    case 110n:
    case 113n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 161n:
    case 162n:
    {
      return xaLeanPushVex(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 112n:
    case 155n:
    case 157n:
    {
      return xaLeanPushVeximm(op, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    default:
    {
      return xaLeanPushInvalid(op, acc);
    }
  }
}

/** Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items. */
export function xaLeanCollectIrRaw(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const va = al_wrap((vbase + pos));
    const nacc = xaLeanInstChecks(ins, va, tbl, acc);
    return xaLeanCollectIrRaw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc);
  }
}

/** Collect Lean 4 `RawEncCheck` items for an IR stream in forward instruction order. */
export function xaLeanCollectIrLoop(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown, acc: unknown): unknown {
  return reverse(xaLeanCollectIrRaw(insts, pos, vbase, tbl, acc));
}

/** Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime. */
export function xaLeanCollectRtVexLoop(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const op = head(ins);
    if ((((op >= 106n) && (op <= 135n)) ||
      (op === 142n) ||
      ((op >= 151n) && (op <= 163n)) ||
      ((op >= 40n) && (op <= 45n)))) {
      const va = al_wrap((vbase + pos));
      const nacc = xaLeanInstChecks(ins, va, tbl, acc);
      return xaLeanCollectRtVexLoop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc);
    } else {
      return xaLeanCollectRtVexLoop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc);
    }
  }
}

/** Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal. */
export function xaLeanFmtItemsLoop(items: unknown, first: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return xaJoinRev(cons("  ]\n", acc));
  } else {
    const pfx = (al_truthy(first) ? "  [ " : "  , ");
    return xaLeanFmtItemsLoop(tail(items), null, cons(xaCat3(pfx, head(items), "\n"), acc));
  }
}

/** Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty). */
export function xaLeanFmtChecks(items: unknown): unknown {
  if ((items === null)) {
    return "  []\n";
  } else {
    return xaLeanFmtItemsLoop(items, true, null);
  }
}

/** Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`. */
export function xaLeanFormatLiveIr(items: unknown): unknown {
  const hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n";
  const body = xaLeanFmtChecks(items);
  const ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n";
  return xaCat3(hdr, body, ftr);
}

/** Compile forms separating stdlib (`optstd`) and user (`optuser`) IR + `udata` for Lean 4 live-IR verification. */
/** @caps (!jit !io !try) */
export function xaBuildUserIrForLean(forms: unknown, o2: unknown): unknown {
  const uforms = xaExpandUserMacros(forms);
  const pforms = xaPrepForms(uforms);
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const cflags = xaCflagsWithTc(null, noTc, strictTc);
  const mod0a = xaCmodNew();
  const xcmo2 = ((al_truthy(o2) || (!(cflags === null))) ? [o2, null, null, cflags] : null);
  const mod0 = xaCmodUpd(mod0a, _o2, xcmo2);
  const mod1 = xaScanTopLoopPre(pforms, mod0);
  const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(mod1, null)), null);
  const _prety = (al_truthy(o2) ? xaO2PrecheckTypes(mod1s) : null);
  const mod1t = (
    al_truthy(o2)
      ? nth(0n, xaO2TransformModMresOpts(mod1s, null, al_bool((!(_prety === null)))))
      : mod1s
  );
  const mod1f = xaInferFixparams(mod1t);
  const mod1ty = xaInferTypesMod(mod1f);
  const inltbl = xaBuildInlineTblMod(mod1ty, o2);
  const mod1b = xaCmodUpd(mod1ty, _inline, inltbl);
  const allnames = xaCmodXcmfunord(mod1b);
  const unames = xaFilterUserFunnames(allnames, null);
  const snames = ((unames === null) ? null : xaFilterStdFunnames(allnames, null));
  const cnames = ((unames === null) ? allnames : unames);
  const mods1 = xaCompileDefunsLoop(snames, mod1b);
  const mods2 = xaCompileLambdasLoop(mods1);
  const mods3 = ((snames === null) ? mods2 : xaEmitStdlibHooksIn(mods2));
  const rawstd = xaAppendFast(reverse(xaCmodXcmcode(mods3)), reverse(xaCmodXcmcold(mods3)));
  const optstd = xaPeepholeForMod(rawstd, mods3);
  const modu0 = xaCmodUpd(mods3, _code, null, _cold, null);
  const mod2 = xaCompileDefunsLoop(cnames, modu0);
  const mod3 = xaCompileLambdasLoop(mod2);
  const mod3h = ((snames === null) ? xaEmitStdlibHooksIn(mod3) : mod3);
  const mod4 = xaCompileInitProgram(mod3h);
  const rawuser = xaAppendFast(reverse(xaCmodXcmcode(mod4)), reverse(xaCmodXcmcold(mod4)));
  const optuser = xaPeepholeForMod(rawuser, mod4);
  const udata = xaBuildUserData(mod4);
  return [optstd, optuser, udata];
}

/** Relax full runtime, stdlib, user code, and data sections to compute exact VAs and emit a Lean 4 verification file. */
/** @caps (!jit !io !try) */
export function xaDumpIrLeanCore(forms: unknown, o2: unknown): unknown {
  const pfx = xaRtBuildPrefix();
  const rtrcode = head(pfx);
  const rtend = nth(1n, pfx);
  const rttbl = nth(2n, pfx);
  const rtdata = nth(3n, pfx);
  const uir = xaBuildUserIrForLean(forms, o2);
  const optstd = head(uir);
  const optuser = nth(1n, uir);
  const udata = nth(2n, uir);
  const srel = xaRelaxCodeChunk(optstd, rtend, 4194304n, rttbl);
  const stdend = head(srel);
  const tbls = nth(1n, srel);
  const urel = xaRelaxCodeChunk(optuser, stdend, 4194304n, tbls);
  const codeend = head(urel);
  const tbl1 = nth(1n, urel);
  const rcode = nth(2n, urel);
  const rtnorm = xaNormInsts(rtdata);
  const unorm = xaNormInsts(udata);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (4194304n + dataoff);
  const p1rd = xaPass1Loop(rtnorm, 0n, datavaddr, tbl1);
  const rtdsz = head(p1rd);
  const p1ud = xaPass1Loop(unorm, rtdsz, datavaddr, tail(p1rd));
  const datasz = head(p1ud);
  const tbl2 = tail(p1ud);
  const bsspad = xaAlign8Pad(datasz);
  const bssvaddr = ((datavaddr + datasz) + bsspad);
  const fulltbl = xaLblPut("xa_bss_base", bssvaddr, tbl2);
  const __th_1 = null;
  const __th_2 = xaLeanCollectRtVexLoop(rtrcode, 176n, 4194304n, fulltbl, __th_1);
  const __th_3 = xaLeanCollectIrRaw(rcode, stdend, 4194304n, fulltbl, __th_2);
  const __th_4 = xaLeanCollectIrRaw(unorm, rtdsz, datavaddr, fulltbl, __th_3);
  const __th_5 = reverse(__th_4);
  return xaLeanFormatLiveIr(__th_5);
}

/** Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O1`. */
/** @caps (!jit !io !try) */
export function xaDumpIrLean(forms: unknown): unknown {
  return xaDumpIrLeanCore(forms, null);
}

/** Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O2`. */
/** @caps (!jit !io !try) */
export function xaDumpIrLeanO2(forms: unknown): unknown {
  return xaDumpIrLeanCore(forms, true);
}

/** Compile forms at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpIrLeanTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpIrLeanCore(forms, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Compile forms at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpIrLeanO2To(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpIrLeanCore(forms, true);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions. */
export function xaIrSexpEscLoop(s: unknown, i: unknown, start: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if ((acc === null)) {
      return xaCat3("\"", s, "\"");
    } else {
      const tail_2 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return xaJoinRev(cons("\"", tail_2));
    }
  } else {
    const c = al_at(s, i);
    const esc = (() => {
      switch (c) {
        case 92n:
        {
          return "\\\\";
        }
        case 34n:
        {
          return "\\\"";
        }
        case 10n:
        {
          return "\\n";
        }
        case 13n:
        {
          return "\\r";
        }
        case 9n:
        {
          return "\\t";
        }
        default:
        {
          return null;
        }
      }
    })();
    if ((esc === null)) {
      return xaIrSexpEscLoop(s, al_wrap((i + 1n)), start, n, acc);
    } else {
      const a1 = ((acc === null) ? cons("\"", acc) : acc);
      const a2 = ((start < i) ? cons(al_sub(s, start, i), a1) : a1);
      return xaIrSexpEscLoop(s, al_wrap((i + 1n)), al_wrap((i + 1n)), n, cons(esc, a2));
    }
  }
}

/** Serialize a string as a double-quoted escaped S-expression literal. */
export function xaIrSexpEsc(s: unknown): unknown {
  return xaIrSexpEscLoop(s, 0n, 0n, al_len(s), null);
}

/** Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text. */
export function xaIrSexpArg(v: unknown): unknown {
  if (numberp(v)) {
    return String(v);
  } else if (stringp(v)) {
    return xaIrSexpEsc(v);
  } else if ((v === null)) {
    return "nil";
  } else if (al_eq(v, true)) {
    return "t";
  } else if (symbolp(v)) {
    return String(v);
  } else {
    return xaIrSexpEsc(String(v));
  }
}

/** Format remaining operands of an instruction with 4+ arguments into an S-expression line. */
export function xaIrSexpArgsLoop(args: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return xaJoinRev(cons(")\n", acc));
  } else {
    return xaIrSexpArgsLoop(tail(args), cons(xaIrSexpArg(head(args)), cons(" ", acc)));
  }
}

/** Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length). */
export function xaIrSexpInst(ins: unknown): unknown {
  const op = head(ins);
  if ((op === 48n)) {
    const arg = nth(1n, ins);
    const n = (stringp(arg) ? al_len(arg) : (numberp(arg) ? arg : 0n));
    return xaCat3("(48 ", String(n), ")\n");
  } else {
    const args = tail(ins);
    if ((args === null)) {
      return xaCat3("(", String(op), ")\n");
    } else {
      const a0 = xaIrSexpArg(head(args));
      const r1 = tail(args);
      if ((r1 === null)) {
        return xaCat5("(", String(op), " ", a0, ")\n");
      } else {
        const a1 = xaIrSexpArg(head(r1));
        const r2 = tail(r1);
        if ((r2 === null)) {
          return xaCat4(xaCat4("(", String(op), " ", a0), " ", a1, ")\n");
        } else {
          const a2 = xaIrSexpArg(head(r2));
          const r3 = tail(r2);
          if ((r3 === null)) {
            return xaCat4(xaCat4("(", String(op), " ", a0), xaCat3(" ", a1, " "), a2, ")\n");
          } else {
            return xaIrSexpArgsLoop(args, cons(String(op), cons("(", null)));
          }
        }
      }
    }
  }
}

/** Serialize a list of IR instructions into an S-expression list body. */
export function xaIrSexpListLoop(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    return xaIrSexpListLoop(tail(insts), cons(xaIrSexpInst(head(insts)), acc));
  }
}

/** Serialize an IR instruction sequence as a parenthesized S-expression list. */
export function xaIrSexpList(insts: unknown): unknown {
  if ((insts === null)) {
    return "()";
  } else {
    return xaIrSexpListLoop(insts, cons("(\n", null));
  }
}

/** Build `(xa-ir-dump <o2?> <std-ir> <user-ir>)` S-expression text for differential and encoder tooling. */
/** @caps (!jit !io !try) */
export function xaDumpIrSexpCore(forms: unknown, o2: unknown): unknown {
  const uir = xaBuildUserIrForLean(forms, o2);
  const optstd = xaNormInsts(head(uir));
  const optuser = xaNormInsts(nth(1n, uir));
  const flag = (al_truthy(o2) ? "t" : "nil");
  const sstd = xaIrSexpList(optstd);
  const susr = xaIrSexpList(optuser);
  return xaCat5(xaCat3("(xa-ir-dump ", flag, "\n"), sstd, "\n", susr, ")\n");
}

/** Dump `-O1` compiled IR as S-expressions to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpIrSexpTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpIrSexpCore(forms, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Dump `-O2` compiled IR as S-expressions to `out-path`. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpIrSexpO2To(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpIrSexpCore(forms, true);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests). */
export function xaAssembleRawIrElf(codeinsts: unknown): unknown {
  return xaEmitElfPacked(codeinsts, null, 0n);
}

/** Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`. */
/** @caps !fs-rw */
export function xaEmitRawIrGasTo(codeinsts: unknown, outPath: unknown): unknown {
  const txt = xaEmitGas(codeinsts, null, 0n);
  const _ = writeFile(outPath, txt);
  return "OK";
}

/** Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word). */
export function xaEncChunkLen(ch: unknown): unknown {
  if (stringp(ch)) {
    return al_len(ch);
  } else if ((ch < 0n)) {
    return (0n - ch);
  } else {
    return (ch >> 56n);
  }
}

/** Sum the encoded byte lengths of all chunks produced for a single IR instruction. */
export function xaEncChunksLen(chs: unknown, acc: unknown): unknown {
  if ((chs === null)) {
    return acc;
  } else {
    return xaEncChunksLen(tail(chs), (acc + xaEncChunkLen(head(chs))));
  }
}

/** Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`. */
export function xaCheckEncSizesLoop(insts: unknown, pos: unknown, codeend: unknown, tbl: unknown, idx: unknown): unknown {
  if ((insts === null)) {
    if ((!(al_equal(pos, codeend)))) {
      throw new Error(xaCat4("enc-size total mismatch: pos=", String(pos), " codeend=", String(codeend)));
    } else {
      return ("OK:" + String(idx));
    }
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const va = (4194304n + pos);
    const chs = xaEncInstRaw(ins, va, tbl, null);
    const actual = xaEncChunksLen(chs, 0n);
    if ((!(al_equal(actual, sz)))) {
      throw new Error(xaCat5(
  xaCat4("enc-size mismatch at idx=", String(idx), " op=", String(head(ins))),
  " expected=",
  String(sz),
  " actual=",
  String(actual)
));
    } else {
      return xaCheckEncSizesLoop(tail(insts), (pos + sz), codeend, tbl, (idx + 1n));
    }
  }
}

/** Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence. */
export function xaCheckEncSizes(codeinsts: unknown): unknown {
  const ninsts = xaNormInsts(codeinsts);
  const rel = xaRelaxCodeChunk(ninsts, 176n, 4194304n, null);
  const codeend = head(rel);
  const tbl1 = nth(1n, rel);
  const rcode = nth(2n, rel);
  return xaCheckEncSizesLoop(rcode, 176n, codeend, tbl1, 0n);
}

/** Check whether an S-expression form is a `(defmacro ...)` definition. */
export function xaUmacFormIsDefmacroP(f: unknown): unknown {
  return (pairp(f) && (symbolp(head(f)) && al_equal(stringDowncase(String(head(f))), "defmacro")));
}

/** Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition. */
export function xaUmacHasDefmacroLoop(stk: unknown): unknown {
  if ((pairp(stk) === null)) {
    return null;
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      return true;
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "module") &&
      pairp(tail(f)) &&
      pairp(tail(tail(f))))) {
      return xaUmacHasDefmacroLoop(xaModPushAny(tail(tail(f)), rem));
    } else {
      return xaUmacHasDefmacroLoop(rem);
    }
  }
}

/** Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion. */
export function xaUmacHasDefmacroP(forms: unknown): unknown {
  return xaUmacHasDefmacroLoop(forms);
}

/** Push all elements of a vector literal onto a symbol-scanning worklist. */
export function xaUmacPushVec(v: unknown, i: unknown, n: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    return xaUmacPushVec(v, (i + 1n), n, cons(al_at(v, i), stk));
  }
}

/** Check whether a symbol name begins with the expander's reserved `__xam_` prefix. */
export function xaUmacXamPfxP(s: unknown): unknown {
  return (
    al_bool((al_len(s) >= 6n)) &&
    (
      al_bool((al_at(s, 0n) === 95n)) &&
      (al_bool((al_at(s, 1n) === 95n)) && al_equal(al_sub(stringDowncase(s), 0n, 6n), "__xam_"))
    )
  );
}

/** Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter. */
export function xaUmacXamPreDigitsP(low: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(low, i);
    if (al_equal(c, 95n)) {
      return (al_bool((i > 7n)) && al_bool(((i + 1n) < n)));
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaUmacXamPreDigitsP(low, (i + 1n), n);
    } else {
      return null;
    }
  }
}

/** Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol. */
export function xaUmacXamPreP(s: unknown): unknown {
  const low = stringDowncase(s);
  const n = al_len(low);
  return (
    (n >= 10n)
      ? (al_equal(al_sub(low, 0n, 7n), "__xam_p") ? xaUmacXamPreDigitsP(low, 7n, n) : null)
      : null
  );
}

/** Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders). */
export function xaUmacXamBadP(s: unknown, allowPre: unknown): unknown {
  return (
    al_truthy(xaUmacXamPfxP(s))
      ? (al_bool((allowPre === null)) || al_bool((xaUmacXamPreP(s) === null)))
      : null
  );
}

/** Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol. */
export function xaUmacChkNoXamIn(stk: unknown, allowPre: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_truthy(xaUmacXamBadP(String(e), allowPre))) {
        throw new Error(("Forbidden internal macro symbol in user code: " + String(e)));
      } else {
        return xaUmacChkNoXamIn(rem, allowPre);
      }
    } else if (pairp(e)) {
      return xaUmacChkNoXamIn(cons(head(e), cons(tail(e), rem)), allowPre);
    } else if (vecp(e)) {
      return xaUmacChkNoXamIn(xaUmacPushVec(e, 0n, al_len(e), rem), allowPre);
    } else {
      return xaUmacChkNoXamIn(rem, allowPre);
    }
  }
}

/** Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting. */
export function xaUmacChkNoXamPreOnly(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_truthy(xaUmacXamPreP(String(e)))) {
        throw new Error(("Forbidden internal macro symbol in user code: " + String(e)));
      } else {
        return xaUmacChkNoXamPreOnly(rem);
      }
    } else if (pairp(e)) {
      return xaUmacChkNoXamPreOnly(cons(head(e), cons(tail(e), rem)));
    } else if (vecp(e)) {
      return xaUmacChkNoXamPreOnly(xaUmacPushVec(e, 0n, al_len(e), rem));
    } else {
      return xaUmacChkNoXamPreOnly(rem);
    }
  }
}

/** Reject every `__xam_*` symbol anywhere in user source before macro expansion. */
export function xaUmacChkNoXamLoop(stk: unknown): unknown {
  return xaUmacChkNoXamIn(stk, null);
}

/** Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`). */
export function xaUmacCapAtomP(x: unknown): unknown {
  return (symbolp(x) && (al_bool((al_len(String(x)) > 1n)) && al_equal(al_at(String(x), 0n), 33n)));
}

/** Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header. */
export function xaUmacCapSpecP(x: unknown): unknown {
  return al_or(xaUmacCapAtomP(x), () => (pairp(x) ? xaUmacCapAtomP(head(x)) : null));
}

/** Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine. */
export function xaUmacReservedP(hn: unknown): unknown {
  return (
    al_equal(hn, "nil") ||
    (
      al_equal(hn, "t") ||
      (
        al_equal(hn, "quote") ||
        (
          al_equal(hn, "quasiquote") ||
          (
            al_equal(hn, "unquote") ||
            (
              al_equal(hn, "unquote-splicing") ||
              (
                al_equal(hn, "if") ||
                (
                  al_equal(hn, "cond") ||
                  (
                    al_equal(hn, "case") ||
                    (
                      al_equal(hn, "match") ||
                      (
                        al_equal(hn, "recv-match") ||
                        (
                          al_equal(hn, "let") ||
                          (
                            al_equal(hn, "let*") ||
                            (
                              al_equal(hn, "par-let") ||
                              (
                                al_equal(hn, "mv-let") ||
                                (
                                  al_equal(hn, "bind") ||
                                  (
                                    al_equal(hn, "lambda") ||
                                    (
                                      al_equal(hn, "progn") ||
                                      (
                                        al_equal(hn, "and") ||
                                        (
                                          al_equal(hn, "or") ||
                                          (
                                            al_equal(hn, "def") ||
                                            (
                                              al_equal(hn, "defun") ||
                                              (
                                                al_equal(hn, "def-") ||
                                                (
                                                  al_equal(hn, "defun-local") ||
                                                  (
                                                    al_equal(hn, "defmacro") ||
                                                    (
                                                      al_equal(hn, "struct") ||
                                                      (
                                                        al_equal(hn, "defstruct") ||
                                                        (
                                                          al_equal(hn, "data") ||
                                                          (
                                                            al_equal(hn, "type") ||
                                                            (
                                                              al_equal(hn, "module") ||
                                                              (
                                                                al_equal(hn, "import") ||
                                                                (
                                                                  al_equal(hn, "export") ||
                                                                  (
                                                                    al_equal(hn, "law") ||
                                                                    (
                                                                      al_equal(hn, "bidi-law") ||
                                                                      (
                                                                        al_equal(hn, "verify-theorem") ||
                                                                        (
                                                                          al_equal(hn, "requires") ||
                                                                          (
                                                                            al_equal(hn, "ensures") ||
                                                                            (
                                                                              al_equal(hn, "decreases") ||
                                                                              (
                                                                                al_equal(hn, "setq") ||
                                                                                (
                                                                                  al_equal(hn, "defvar") ||
                                                                                  (
                                                                                    al_equal(hn, "while") ||
                                                                                    (
                                                                                      al_equal(hn, "with-arena") ||
                                                                                      (
                                                                                        al_equal(hn, "catch-return") ||
                                                                                        (
                                                                                          al_equal(hn, "return-val") ||
                                                                                          (
                                                                                            al_equal(hn, "values") ||
                                                                                            (
                                                                                              al_equal(hn, "future") ||
                                                                                              (
                                                                                                al_equal(hn, "map") ||
                                                                                                (
                                                                                                  al_equal(hn, "->>") ||
                                                                                                  (
                                                                                                    (al_bool((al_len(hn) >= 5n)) && al_equal(al_sub(hn, 0n, 5n), "__xa_")) ||
                                                                                                    (
                                                                                                      (al_bool((al_len(hn) >= 6n)) && al_equal(al_sub(hn, 0n, 6n), "__xam_")) ||
                                                                                                      (
                                                                                                        (al_bool((al_len(hn) >= 7n)) && al_equal(al_sub(hn, 0n, 7n), "xa-std-")) ||
                                                                                                        (al_bool((al_len(hn) >= 8n)) && al_equal(al_sub(hn, 0n, 8n), "xa-pvec-"))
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

/** Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names. */
export function xaUmacParseParamsLoop(ps: unknown, seen: unknown, fixed: unknown, mname: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(fixed), null);
  } else if (symbolp(ps)) {
    const pn = stringDowncase(String(ps));
    if ((al_equal(pn, "nil") ||
      al_equal(pn, "t") ||
      al_equal(pn, "&rest") ||
      al_truthy(xaUmacXamPfxP(pn)) ||
      al_truthy(xaChkBadBindP(pn, null)))) {
      throw new Error(("Invalid defmacro rest parameter in " + mname));
    } else if ((!(xaAvlGet(pn, seen) === null))) {
      throw new Error(("Duplicate defmacro parameter " + (pn + (" in " + mname))));
    } else {
      return cons(reverse(fixed), ps);
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const tl = tail(ps);
    if (((symbolp(p) === null) || (p === null) || al_eq(p, true))) {
      throw new Error(("Invalid defmacro parameter in " + mname));
    } else {
      const pn = stringDowncase(String(p));
      if (al_equal(pn, "&rest")) {
        if (((pairp(tl) === null) ||
          (!(tail(tl) === null)) ||
          (symbolp(head(tl)) === null) ||
          (head(tl) === null) ||
          al_eq(head(tl), true))) {
          throw new Error(("Malformed &rest parameter in defmacro " + mname));
        } else {
          const rn = stringDowncase(String(head(tl)));
          if ((al_equal(rn, "&rest") || al_truthy(xaUmacXamPfxP(rn)) || al_truthy(xaChkBadBindP(rn, null)))) {
            throw new Error(("Invalid &rest parameter name in defmacro " + mname));
          } else if ((!(xaAvlGet(rn, seen) === null))) {
            throw new Error(("Duplicate defmacro parameter " + (rn + (" in " + mname))));
          } else {
            return cons(reverse(fixed), head(tl));
          }
        }
      } else if ((al_truthy(xaUmacXamPfxP(pn)) || al_truthy(xaChkBadBindP(pn, null)))) {
        throw new Error(("Invalid defmacro parameter " + (pn + (" in " + mname))));
      } else if ((!(xaAvlGet(pn, seen) === null))) {
        throw new Error(("Duplicate defmacro parameter " + (pn + (" in " + mname))));
      } else {
        return xaUmacParseParamsLoop(tl, xaAvlPut(pn, true, seen), cons(p, fixed), mname);
      }
    }
  } else {
    throw new Error(("Malformed parameter list in defmacro " + mname));
  }
}

/** Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem. */
export function xaUmacGsPrefix(s: unknown): unknown {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = String(s);
    const n = al_len(st);
    if (((n >= 2n) && al_equal(al_at(st, (n - 1n)), 35n))) {
      return al_sub(st, 0n, (n - 1n));
    } else {
      return null;
    }
  }
}

/** CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`. */
export function xaUmacRwGsEval(expr: unknown, qqmode: unknown, depth: unknown, kstk: unknown): unknown {
  if ((pairp(expr) === null)) {
    if ((al_truthy(qqmode) && al_equal(depth, 0n))) {
      const pfx = xaUmacGsPrefix(expr);
      if ((pfx === null)) {
        return xaUmacRwGsCont(expr, kstk);
      } else {
        return xaUmacRwGsCont([sym("unquote"), [sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk);
      }
    } else {
      return xaUmacRwGsCont(expr, kstk);
    }
  } else if (al_truthy(qqmode)) {
    const hd = head(expr);
    const tl = tail(expr);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(String(hd)), "unquote") ||
        al_equal(stringDowncase(String(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if (al_equal(depth, 0n)) {
        return xaUmacRwGsEval(head(tl), null, 0n, cons([(al_equal(stringDowncase(String(hd)), "unquote-splicing") ? 3n : 2n), hd], kstk));
      } else {
        return xaUmacRwGsEval(head(tl), true, (depth - 1n), cons([2n, hd], kstk));
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaUmacRwGsEval(head(tl), true, (depth + 1n), cons([2n, hd], kstk));
    } else {
      return xaUmacRwGsEval(hd, true, depth, cons([0n, tl, true, depth], kstk));
    }
  } else {
    const hd = head(expr);
    const tl = tail(expr);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(String(hd)), "quote") ||
        al_equal(stringDowncase(String(hd)), "__xa_vec_lit")))) {
      return xaUmacRwGsCont(expr, kstk);
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaUmacRwGsEval(head(tl), true, 0n, cons([2n, hd], kstk));
    } else {
      return xaUmacRwGsEval(hd, null, 0n, cons([0n, tl, null, 0n], kstk));
    }
  }
}

/** Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter. */
export function xaUmacRwGsCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      return xaUmacRwGsEval(nth(1n, fr), nth(2n, fr), nth(3n, fr), cons([1n, val], rem));
    } else if (al_equal(kind, 1n)) {
      return xaUmacRwGsCont(cons(nth(1n, fr), val), rem);
    } else if (al_equal(kind, 3n)) {
      return xaUmacRwGsCont([nth(1n, fr), [sym("__xam_spl"), val]], rem);
    } else {
      return xaUmacRwGsCont([nth(1n, fr), val], rem);
    }
  }
}

/** Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch). */
export function xaUmacParseMgIdLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if (al_equal(c, 95n)) {
      if ((i > 5n)) {
        return acc;
      } else {
        return -1n;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaUmacParseMgIdLoop(s, (i + 1n), n, ((acc * 10n) + (c - 48n)));
    } else {
      return -1n;
    }
  }
}

/** Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide. */
export function xaUmacMaxMgLoop(stk: unknown, best: unknown): unknown {
  if ((stk === null)) {
    return best;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = String(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        if (al_equal(al_sub(s, 0n, 5n), "__mg_")) {
          const v = xaUmacParseMgIdLoop(s, 5n, n, 0n);
          return xaUmacMaxMgLoop(rem, ((v > best) ? v : best));
        } else {
          return xaUmacMaxMgLoop(rem, best);
        }
      } else {
        return xaUmacMaxMgLoop(rem, best);
      }
    } else if (pairp(x)) {
      return xaUmacMaxMgLoop(cons(head(x), cons(tail(x), rem)), best);
    } else if (vecp(x)) {
      return xaUmacMaxMgLoop(xaUmacPushVec(x, 0n, al_len(x), rem), best);
    } else {
      return xaUmacMaxMgLoop(rem, best);
    }
  }
}

/** Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions. */
export function xaUmacMgUniqLoop(stk: unknown, seen: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = String(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        const v = (al_equal(al_sub(s, 0n, 5n), "__mg_") ? xaUmacParseMgIdLoop(s, 5n, n, 0n) : -1n);
        if (((v >= 0n) && (xaSbHasP(s, seen) === null))) {
          return xaUmacMgUniqLoop(rem, xaAvlPut(s, true, seen), cons(s, acc));
        } else {
          return xaUmacMgUniqLoop(rem, seen, acc);
        }
      } else {
        return xaUmacMgUniqLoop(rem, seen, acc);
      }
    } else if (pairp(x)) {
      return xaUmacMgUniqLoop(cons(head(x), cons(tail(x), rem)), seen, acc);
    } else if (vecp(x)) {
      return xaUmacMgUniqLoop(xaUmacPushVec(x, 0n, al_len(x), rem), seen, acc);
    } else {
      return xaUmacMgUniqLoop(rem, seen, acc);
    }
  }
}

/** Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches. */
export function xaUmacListToAvl(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaUmacListToAvl(tail(xs), xaAvlPut(head(xs), true, acc));
  }
}

/** Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them. */
export function xaUmacMgIdsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const raw = String(x);
      const n = al_len(raw);
      if (((n > 6n) && (al_at(raw, 0n) === 95n) && (al_at(raw, 1n) === 95n))) {
        const s = stringDowncase(raw);
        const v = (al_equal(al_sub(s, 0n, 5n), "__mg_") ? xaUmacParseMgIdLoop(s, 5n, n, 0n) : -1n);
        return xaUmacMgIdsLoop(rem, ((v >= 0n) ? cons(s, acc) : acc));
      } else {
        return xaUmacMgIdsLoop(rem, acc);
      }
    } else if (pairp(x)) {
      return xaUmacMgIdsLoop(cons(head(x), cons(tail(x), rem)), acc);
    } else if (vecp(x)) {
      return xaUmacMgIdsLoop(xaUmacPushVec(x, 0n, al_len(x), rem), acc);
    } else {
      return xaUmacMgIdsLoop(rem, acc);
    }
  }
}

/** Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form. */
export function xaUmacAddStructOps(sname: unknown, fields: unknown, f: unknown, hmap: unknown): unknown {
  if ((fields === null)) {
    return hmap;
  } else {
    const fl = head(fields);
    const fn = stringDowncase(String((pairp(fl) ? head(fl) : fl)));
    const __th_1 = hmap;
    const __th_2 = xaAvlPut((sname + ("-" + fn)), f, __th_1);
    const __th_3 = xaAvlPut((sname + ("-with-" + fn)), f, __th_2);
    return xaUmacAddStructOps(sname, tail(fields), f, __th_3);
  }
}

/** Index generated ADT constructor variant names back to their defining `data` form. */
export function xaUmacAddDataOps(vars: unknown, f: unknown, hmap: unknown): unknown {
  if ((vars === null)) {
    return hmap;
  } else {
    const v = head(vars);
    const vn = stringDowncase(String((pairp(v) ? head(v) : v)));
    const h1 = xaAvlPut(vn, f, hmap);
    return xaUmacAddDataOps(tail(vars), f, h1);
  }
}

/** Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers. */
export function xaUmacIndexHelpersIn(forms: unknown, vmap: unknown, tmap: unknown, allowPre: unknown): unknown {
  if ((forms === null)) {
    return cons(vmap, tmap);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (xaListLen(f) >= 4n) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(String(xaDefHdrName(nth(1n, f))));
        if ((al_truthy(nth(2n, sig)) || al_truthy(xaUmacXamBadP(nm, allowPre)))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          return xaUmacIndexHelpersIn(tail(forms), xaAvlPut(nm, f, vmap), tmap, allowPre);
        }
      } else if ((al_equal(hn, "type") &&
        al_equal(xaListLen(f), 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(tn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          return xaUmacIndexHelpersIn(tail(forms), vmap, xaAvlPut(tn, f, tmap), allowPre);
        }
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(sn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          const tpset = xaStrListToAvl(nth(2n, hinfo), null);
          const fields = xaMacStructFieldsInWith(f, null, tpset);
          const v1 = xaAvlPut(("make-" + sn), f, xaAvlPut((sn + "-p"), f, vmap));
          const v2 = xaUmacAddStructOps(sn, fields, f, v1);
          const t1 = xaAvlPut(sn, f, tmap);
          return xaUmacIndexHelpersIn(tail(forms), v2, t1, allowPre);
        }
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        if (al_truthy(xaUmacXamBadP(tn, allowPre))) {
          return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
        } else {
          const v1 = xaAvlPut((tn + "-p"), f, vmap);
          const v2 = xaUmacAddDataOps(tail(tail(f)), f, v1);
          const t1 = xaAvlPut(tn, f, tmap);
          return xaUmacIndexHelpersIn(tail(forms), v2, t1, allowPre);
        }
      } else {
        return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
      }
    } else {
      return xaUmacIndexHelpersIn(tail(forms), vmap, tmap, allowPre);
    }
  }
}

/** Wrapper around `xa-umac-index-helpers-in` disallowing `__xam_p*` placeholder names. */
export function xaUmacIndexHelpers(forms: unknown, vmap: unknown): unknown {
  return xaUmacIndexHelpersIn(forms, vmap, null, null);
}

/** Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis. */
export function xaUmacBindOneAvl(p: unknown, lex: unknown): unknown {
  const s = (pairp(p) ? head(p) : p);
  if ((symbolp(s) && (!(s === null)))) {
    const sn = stringDowncase(String(s));
    if (al_equal(sn, "&rest")) {
      return lex;
    } else {
      return xaAvlPut(sn, true, lex);
    }
  } else {
    return lex;
  }
}

/** Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set. */
export function xaUmacBindPsAvl(ps: unknown, lex: unknown): unknown {
  if ((ps === null)) {
    return lex;
  } else if (pairp(ps)) {
    return xaUmacBindPsAvl(tail(ps), xaUmacBindOneAvl(head(ps), lex));
  } else {
    return xaUmacBindOneAvl(ps, lex);
  }
}

/**
 * Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
 * a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
 */
export function xaUmacPatLexAvl(stk: unknown, lex: unknown): unknown {
  if ((stk === null)) {
    return lex;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || al_eq(p, true) || numberp(p) || stringp(p))) {
      return xaUmacPatLexAvl(rem, lex);
    } else if (symbolp(p)) {
      const sn = stringDowncase(String(p));
      if (al_equal(sn, "_")) {
        return xaUmacPatLexAvl(rem, lex);
      } else {
        return xaUmacPatLexAvl(rem, xaAvlPut(sn, true, lex));
      }
    } else if (pairp(p)) {
      if ((symbolp(head(p)) &&
        (al_equal(stringDowncase(String(head(p))), "quote") ||
          al_equal(stringDowncase(String(head(p))), "__xa_vec_lit")))) {
        return xaUmacPatLexAvl(rem, lex);
      } else {
        return xaUmacPatLexAvl(xaModPushAny(tail(p), rem), lex);
      }
    } else {
      return xaUmacPatLexAvl(rem, lex);
    }
  }
}

/**
 * Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
 * `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
 */
export function xaUmacClausePatLexAvl(pat: unknown, lex: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
    return lex;
  } else {
    return xaUmacPatLexAvl([pat], lex);
  }
}

/** Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist. */
export function xaUmacPushLexList(xs: unknown, lex: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaUmacPushLexList(tail(xs), lex, cons(cons(head(xs), lex), stk));
  } else {
    return cons(cons(xs, lex), stk);
  }
}

/** Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions. */
export function xaUmacPushQqUnq(stk: unknown, lex: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if ((pairp(e) === null)) {
      return xaUmacPushQqUnq(rem, lex, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(String(hd)), "unquote") ||
          al_equal(stringDowncase(String(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(d, 0n)) {
          return xaUmacPushQqUnq(rem, lex, cons(cons(head(tl), lex), out));
        } else {
          return xaUmacPushQqUnq(cons(cons(head(tl), (d - 1n)), rem), lex, out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(String(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaUmacPushQqUnq(cons(cons(head(tl), (d + 1n)), rem), lex, out);
      } else {
        return xaUmacPushQqUnq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out);
      }
    }
  }
}

/** Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set. */
export function xaUmacScanLetBnds(bnds: unknown, lex: unknown, blex: unknown, isSt: unknown, stk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(stk, blex);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      const s1 = cons(cons(nth(1n, b), (al_truthy(isSt) ? blex : lex)), stk);
      const nb = xaUmacBindOneAvl(head(b), blex);
      return xaUmacScanLetBnds(tail(bnds), lex, nb, isSt, s1);
    } else {
      const nb = (pairp(b) ? xaUmacBindOneAvl(head(b), blex) : xaUmacBindOneAvl(b, blex));
      return xaUmacScanLetBnds(tail(bnds), lex, nb, isSt, stk);
    }
  }
}

/** Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning. */
export function xaUmacScanCaseCls(cls: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaUmacScanCaseCls(tail(cls), lex, xaUmacPushLexList(tail(cl), lex, stk));
    } else {
      return xaUmacScanCaseCls(tail(cls), lex, stk);
    }
  }
}

/** Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in. */
export function xaUmacPushPatCtors(pstk: unknown, lex: unknown, stk: unknown): unknown {
  if ((pstk === null)) {
    return stk;
  } else {
    const p = head(pstk);
    const rem = tail(pstk);
    if ((pairp(p) === null)) {
      return xaUmacPushPatCtors(rem, lex, stk);
    } else {
      const hd = head(p);
      if ((symbolp(hd) === null)) {
        return xaUmacPushPatCtors(rem, lex, stk);
      } else {
        const hn = stringDowncase(String(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaUmacPushPatCtors(rem, lex, stk);
        } else if ((al_equal(hn, "or") ||
          al_equal(hn, "cons") ||
          al_equal(hn, "list") ||
          al_equal(hn, "vec") ||
          al_equal(hn, "and") ||
          al_equal(hn, "as"))) {
          return xaUmacPushPatCtors(xaModPushAny(tail(p), rem), lex, stk);
        } else {
          return xaUmacPushPatCtors(xaModPushAny(tail(p), rem), lex, cons(cons(hd, lex), stk));
        }
      }
    }
  }
}

/** Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed. */
export function xaUmacScanMatchCls(cls: unknown, isrecv: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaUmacScanMatchCls(tail(cls), isrecv, lex, stk);
    } else {
      const pat = head(cl);
      const crem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(String(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        return xaUmacScanMatchCls(tail(cls), isrecv, lex, cons(cons(nth(1n, pat), lex), xaUmacPushLexList(crem, lex, stk)));
      } else {
        const nlex = xaUmacClausePatLexAvl(pat, lex);
        const stk1 = xaUmacPushPatCtors([pat], lex, xaUmacPushLexList(crem, nlex, stk));
        return xaUmacScanMatchCls(tail(cls), isrecv, lex, stk1);
      }
    }
  }
}

/** Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability. */
export function xaUmacScanEvalSyms(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const lex = tail(it);
    if (symbolp(e)) {
      const sn = stringDowncase(String(e));
      if ((!(xaAvlGet(sn, lex) === null))) {
        return xaUmacScanEvalSyms(rem, out);
      } else {
        return xaUmacScanEvalSyms(rem, cons(sn, out));
      }
    } else if ((pairp(e) === null)) {
      return xaUmacScanEvalSyms(rem, out);
    } else if ((symbolp(head(e)) === null)) {
      return xaUmacScanEvalSyms(xaUmacPushLexList(e, lex, rem), out);
    } else {
      const hd = head(e);
      const args = tail(e);
      const hn = stringDowncase(String(head(e)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaUmacScanEvalSyms(rem, out);
      } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
        return xaUmacScanEvalSyms(xaUmacPushQqUnq([cons(head(args), 0n)], lex, rem), out);
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(args))) {
        const pr = xaUmacScanLetBnds(head(args), lex, lex, al_equal(hn, "let*"), rem);
        return xaUmacScanEvalSyms(xaUmacPushLexList(tail(args), tail(pr), head(pr)), out);
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(args) && pairp(tail(args)))) {
        const nlex = xaUmacBindPsAvl(head(args), lex);
        return xaUmacScanEvalSyms(cons(cons(nth(1n, args), lex), xaUmacPushLexList(tail(tail(args)), nlex, rem)), out);
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const nlex = xaUmacBindPsAvl(head(args), lex);
        return xaUmacScanEvalSyms(xaUmacPushLexList(tail(args), nlex, rem), out);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return xaUmacScanEvalSyms(cons(cons(head(args), lex), xaUmacScanCaseCls(tail(args), lex, rem)), out);
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return xaUmacScanEvalSyms(cons(cons(head(args), lex), xaUmacScanMatchCls(tail(args), null, lex, rem)), out);
      } else if (al_equal(hn, "recv-match")) {
        return xaUmacScanEvalSyms(xaUmacScanMatchCls(args, true, lex, rem), out);
      } else {
        return xaUmacScanEvalSyms(cons(cons(hd, lex), xaUmacPushLexList(args, lex, rem)), out);
      }
    }
  }
}

/** Check whether any symbol in a list matches an active macro name in `mset`. */
export function xaUmacSymsHitMsetP(syms: unknown, mset: unknown): unknown {
  if ((syms === null)) {
    return null;
  } else if ((!(xaAvlGet(head(syms), mset) === null))) {
    return true;
  } else {
    return xaUmacSymsHitMsetP(tail(syms), mset);
  }
}

/** Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree. */
export function xaUmacAllSymsLoop(stk: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xaUmacAllSymsLoop(rem, cons(stringDowncase(String(e)), out));
    } else if (pairp(e)) {
      return xaUmacAllSymsLoop(cons(head(e), cons(tail(e), rem)), out);
    } else if (vecp(e)) {
      return xaUmacAllSymsLoop(xaUmacPushVec(e, 0n, al_len(e), rem), out);
    } else {
      return xaUmacAllSymsLoop(rem, out);
    }
  }
}

/** Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist. */
export function xaUmacTagTypeSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaUmacTagTypeSyms(tail(syms), cons(cons(true, head(syms)), acc));
  }
}

/** Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist. */
export function xaUmacTagValSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaUmacTagValSyms(tail(syms), cons(cons(null, head(syms)), acc));
  }
}

/** Collect type-namespace symbols referenced in a `struct` definition's field annotations. */
export function xaUmacStructFieldTypeSyms(fields: unknown, acc: unknown): unknown {
  if ((pairp(fields) === null)) {
    return acc;
  } else {
    const fl = head(fields);
    if ((pairp(fl) && pairp(tail(fl)))) {
      return xaUmacStructFieldTypeSyms(tail(fields), xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(1n, fl)], null), acc));
    } else {
      return xaUmacStructFieldTypeSyms(tail(fields), acc);
    }
  }
}

/** Collect type-namespace symbols referenced in a `data` ADT's variant field annotations. */
export function xaUmacDataVarTypeSyms(vars: unknown, acc: unknown): unknown {
  if ((pairp(vars) === null)) {
    return acc;
  } else {
    const v = head(vars);
    if ((pairp(v) && pairp(tail(v)))) {
      return xaUmacDataVarTypeSyms(tail(vars), xaUmacStructFieldTypeSyms(tail(v), acc));
    } else {
      return xaUmacDataVarTypeSyms(tail(vars), acc);
    }
  }
}

/** Collect type-namespace symbols referenced in a function's parameter type annotations. */
export function xaUmacParamTypeSyms(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return acc;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)))) {
      return xaUmacParamTypeSyms(tail(ps), xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(1n, p)], null), acc));
    } else {
      return xaUmacParamTypeSyms(tail(ps), acc);
    }
  }
}

/** Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox. */
export function xaUmacParamRefEvals(ps: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(ps) === null)) {
    return stk;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      return xaUmacParamRefEvals(tail(ps), lex, cons(cons(nth(2n, p), lex), stk));
    } else {
      return xaUmacParamRefEvals(tail(ps), lex, stk);
    }
  }
}

/** Check whether a return type annotation carries a refinement predicate. */
export function xaUmacRetRefP(rt: unknown): unknown {
  return al_bool((!(tail(xaSplitRetRefinementIn(rt, null, null)) === null)));
}

/** Collect type-namespace symbols referenced inside a return-type annotation. */
export function xaUmacRetTypeSyms(rt: unknown, acc: unknown): unknown {
  return xaUmacTagTypeSyms(xaUmacAllSymsLoop([rt], null), acc);
}

/** Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability. */
export function xaUmacRetRefEvals(rt: unknown, lex: unknown, stk: unknown): unknown {
  if (al_truthy(xaUmacRetRefP(rt))) {
    return cons(cons(nth(1n, rt), xaAvlPut("result", true, lex)), stk);
  } else {
    return stk;
  }
}

/** Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in. */
export function xaUmacFilterDataSyms(syms: unknown, vmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    const hit = xaAvlGet(nm, vmap);
    if (((!(hit === null)) &&
      pairp(tail(hit)) &&
      symbolp(head(tail(hit))) &&
      al_equal(stringDowncase(String(head(tail(hit)))), "data"))) {
      return xaUmacFilterDataSyms(tail(syms), vmap, cons(cons(null, nm), acc));
    } else {
      return xaUmacFilterDataSyms(tail(syms), vmap, acc);
    }
  }
}

/** Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form. */
export function xaUmacHelperExtraSyms(hf: unknown, vmap: unknown): unknown {
  const hhd = stringDowncase(String(head(hf)));
  if ((al_equal(hhd, "struct") || al_equal(hhd, "defstruct"))) {
    return xaUmacStructFieldTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "data")) {
    return xaUmacDataVarTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "type")) {
    return xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(2n, hf)], null), null);
  } else if ((al_equal(hhd, "def") ||
    al_equal(hhd, "defun") ||
    al_equal(hhd, "def-") ||
    al_equal(hhd, "defun-local"))) {
    const sig = xaSplitDefunSig(tail(tail(tail(hf))));
    const hlex = xaUmacBindPsAvl(nth(2n, hf), null);
    const ts1 = xaUmacParamTypeSyms(nth(2n, hf), null);
    const ts2 = (al_truthy(head(sig)) ? xaUmacRetTypeSyms(nth(1n, sig), ts1) : ts1);
    const rstk0 = xaUmacParamRefEvals(nth(2n, hf), hlex, null);
    const rstk = (al_truthy(head(sig)) ? xaUmacRetRefEvals(nth(1n, sig), hlex, rstk0) : rstk0);
    const rsyms = xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, null), ts2);
    const hbody = nth(4n, sig);
    return xaUmacFilterDataSyms(xaUmacAllSymsLoop([hbody], null), vmap, rsyms);
  } else {
    return null;
  }
}

/** Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro). */
export function xaUmacReachLoop(todo: unknown, vmap: unknown, tmap: unknown, allMset: unknown, vseen: unknown, tseen: unknown, formsAcc: unknown): unknown {
  if ((todo === null)) {
    return cons(true, formsAcc);
  } else {
    const it = head(todo);
    const isTreq = head(it);
    const nm = tail(it);
    const rem = tail(todo);
    if (al_truthy(isTreq)) {
      if ((!(xaAvlGet(nm, tseen) === null))) {
        return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc);
      } else {
        const hit = xaAvlGet(nm, tmap);
        if ((hit === null)) {
          return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, xaAvlPut(nm, true, tseen), formsAcc);
        } else {
          const hf = tail(hit);
          const hnm0 = stringDowncase(String((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
          const already = al_bool((!(xaAvlGet(hnm0, tseen) === null)));
          const tseen1 = xaAvlPut(nm, true, xaAvlPut(hnm0, true, tseen));
          const facc1 = (al_truthy(already) ? formsAcc : cons(hf, formsAcc));
          const hsyms = (al_truthy(already) ? null : xaUmacHelperExtraSyms(hf, vmap));
          return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen, tseen1, facc1);
        }
      }
    } else if ((!(xaAvlGet(nm, allMset) === null))) {
      return cons(null, null);
    } else if ((!(xaAvlGet(nm, vseen) === null))) {
      return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc);
    } else {
      const hit = xaAvlGet(nm, vmap);
      if ((hit === null)) {
        return xaUmacReachLoop(rem, vmap, tmap, allMset, xaAvlPut(nm, true, vseen), tseen, formsAcc);
      } else {
        const hf = tail(hit);
        const hhd = stringDowncase(String(head(hf)));
        const isType = (
          al_equal(hhd, "struct") ||
          (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
        );
        const hnm0 = stringDowncase(String((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
        const vseen1 = (
          al_truthy(isType)
            ? xaAvlPut(nm, true, vseen)
            : xaAvlPut(nm, true, xaAvlPut(hnm0, true, vseen))
        );
        const tseen1 = (al_truthy(isType) ? xaAvlPut(hnm0, true, tseen) : tseen);
        const already = (
          al_truthy(isType)
            ? al_bool((!(xaAvlGet(hnm0, tseen) === null)))
            : al_bool((!(xaAvlGet(hnm0, vseen) === null)))
        );
        const facc1 = (al_truthy(already) ? formsAcc : cons(hf, formsAcc));
        const isDef = (
          al_equal(hhd, "def") ||
          (al_equal(hhd, "defun") || (al_equal(hhd, "def-") || al_equal(hhd, "defun-local")))
        );
        const hbody = (
          (al_truthy(isDef) && (already === null))
            ? nth(4n, xaSplitDefunSig(tail(tail(tail(hf)))))
            : null
        );
        const hlex = ((al_truthy(isDef) && (already === null)) ? xaUmacBindPsAvl(nth(2n, hf), null) : null);
        const hsyms0 = (
          al_truthy(already)
            ? null
            : xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, null), null), null)
        );
        const hsyms1 = (
          (al_truthy(isDef) && (already === null))
            ? xaUmacFilterTypeSyms(xaUmacAllSymsLoop([hbody], null), tmap, hsyms0)
            : hsyms0
        );
        const hsyms = (al_truthy(already) ? null : xaRevPrepend(xaUmacHelperExtraSyms(hf, vmap), hsyms1));
        return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen1, tseen1, facc1);
      }
    }
  }
}

/** Deduplicate reachable helper forms across multiple ready macros in the same expansion wave. */
export function xaUmacMergeHelpers(hfs: unknown, hseen: unknown, acc: unknown): unknown {
  if ((hfs === null)) {
    return cons(hseen, acc);
  } else {
    const hf = head(hfs);
    const hhd = stringDowncase(String(head(hf)));
    const isType = (
      al_equal(hhd, "struct") ||
      (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
    );
    const hnm0 = stringDowncase(String((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
    const vs = head(hseen);
    const ts = tail(hseen);
    if (al_truthy(isType)) {
      if ((!(xaAvlGet(hnm0, ts) === null))) {
        return xaUmacMergeHelpers(tail(hfs), hseen, acc);
      } else {
        return xaUmacMergeHelpers(tail(hfs), cons(vs, xaAvlPut(hnm0, true, ts)), cons(hf, acc));
      }
    } else if ((!(xaAvlGet(hnm0, vs) === null))) {
      return xaUmacMergeHelpers(tail(hfs), hseen, acc);
    } else {
      return xaUmacMergeHelpers(tail(hfs), cons(xaAvlPut(hnm0, true, vs), ts), cons(hf, acc));
    }
  }
}

/** Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params. */
export function xaUmacCollectMacros(forms: unknown, mset: unknown, macs: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, reverse(macs));
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(String(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          return xaUmacCollectMacros(tail(forms), xaAvlPut(mnm, true, mset), cons(f, macs));
        }
      }
    } else {
      return xaUmacCollectMacros(tail(forms), mset, macs);
    }
  }
}

/** Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox. */
export function xaUmacFilterTypeSyms(syms: unknown, tmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    if ((!(xaAvlGet(nm, tmap) === null))) {
      return xaUmacFilterTypeSyms(tail(syms), tmap, cons(cons(true, nm), acc));
    } else {
      return xaUmacFilterTypeSyms(tail(syms), tmap, acc);
    }
  }
}

/** Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves. */
export function xaUmacSplitReady(macs: unknown, allMset: unknown, vmap: unknown, tmap: unknown, ready: unknown, defer: unknown, hseen: unknown, hacc: unknown): unknown {
  if ((macs === null)) {
    return [reverse(ready), reverse(defer), reverse(hacc)];
  } else {
    const mf = head(macs);
    const body = tail(tail(tail(mf)));
    const mlex = xaUmacBindPsAvl(nth(2n, mf), null);
    const allS = xaUmacAllSymsLoop([body], null);
    const bsyms0 = xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, null), null), null);
    const bsyms1 = xaUmacFilterDataSyms(allS, vmap, bsyms0);
    const bsyms = xaUmacFilterTypeSyms(allS, tmap, bsyms1);
    const rr = xaUmacReachLoop(bsyms, vmap, tmap, allMset, null, null, null);
    if ((head(rr) === null)) {
      return xaUmacSplitReady(tail(macs), allMset, vmap, tmap, ready, cons(mf, defer), hseen, hacc);
    } else {
      const mg = xaUmacMergeHelpers(tail(rr), hseen, hacc);
      return xaUmacSplitReady(tail(macs), allMset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg));
    }
  }
}

/** Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function. */
export function xaUmacBuildBnds(fixed: unknown, restSym: unknown, idx: unknown, acc: unknown): unknown {
  if ((fixed === null)) {
    return reverse(((restSym === null) ? acc : cons([restSym, [sym("__xam_drop"), idx, sym("__xam_args")]], acc)));
  } else {
    return xaUmacBuildBnds(tail(fixed), restSym, (idx + 1n), cons([head(fixed), [sym("nth"), idx, sym("__xam_args")]], acc));
  }
}

/** Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite. */
export function xaUmacCompileOne(idx: unknown, mf: unknown): unknown {
  const mname = stringDowncase(String(nth(1n, mf)));
  const ps = xaUmacParseParamsLoop(nth(2n, mf), null, null, mname);
  const fixed = head(ps);
  const restSym = tail(ps);
  const nfix = xaListLen(fixed);
  const rawBody = tail(tail(tail(mf)));
  const body0 = ((tail(rawBody) === null) ? head(rawBody) : cons(sym("progn"), rawBody));
  const body1 = xaUmacRwGsEval(body0, null, 0n, null);
  const bnds = xaUmacBuildBnds(fixed, restSym, 0n, null);
  const inner = ((bnds === null) ? body1 : [sym("let"), bnds, body1]);
  const chk = (
    (restSym === null)
      ? [
        sym("if"),
        [sym("not"), [sym("fx="), [sym("__xam_len"), sym("__xam_args"), 0n], nfix]],
        [sym("error"), ("Macro " + (mname + (" expects " + (String(nfix) + " arg(s)"))))],
        inner
      ]
      : [
        sym("if"),
        [sym("fx<"), [sym("__xam_len"), sym("__xam_args"), 0n], nfix],
        [sym("error"), ("Macro " + (mname + (" expects at least " + (String(nfix) + " arg(s)"))))],
        inner
      ]
  );
  const fnSym = stringToSymbol(("__xam_m" + String(idx)));
  return [sym("def"), fnSym, [sym("__xam_args"), sym("__xam_mid")], chk];
}

/** Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, and `__xam_defids` dispatchers. */
export function xaUmacCompileReady(ready: unknown, idx: unknown, fnsAcc: unknown, dispAcc: unknown, isAcc: unknown, idsAcc: unknown): unknown {
  if ((ready === null)) {
    const isFn = [sym("def"), sym("__xam_is"), [sym("h")], cons(sym("or"), reverse(isAcc))];
    const dispFn = [
      sym("def"),
      sym("__xam_call"),
      [sym("h"), sym("a"), sym("m")],
      cons(
        sym("cond"),
        reverse(cons([true, [sym("error"), [sym("cat"), "Unknown macro: ", sym("h")]]], dispAcc))
      )
    ];
    const idsFn = [
      sym("def"),
      sym("__xam_defids"),
      [sym("h")],
      cons(sym("cond"), reverse(cons([true, null], idsAcc)))
    ];
    return xaAppendFast(reverse(fnsAcc), [isFn, dispFn, idsFn]);
  } else {
    const mf = head(ready);
    const mname = stringDowncase(String(nth(1n, mf)));
    const fnSym = stringToSymbol(("__xam_m" + String(idx)));
    const fdef = xaUmacCompileOne(idx, mf);
    const dcl = [[sym("equal"), sym("h"), mname], [fnSym, sym("a"), sym("m")]];
    const icl = [sym("equal"), sym("h"), mname];
    const mids = xaUmacMgIdsLoop([tail(tail(tail(mf)))], null);
    const idcl = [[sym("equal"), sym("h"), mname], [sym("quote"), mids]];
    return xaUmacCompileReady(tail(ready), (idx + 1n), cons(fdef, fnsAcc), cons(dcl, dispAcc), cons(icl, isAcc), cons(idcl, idsAcc));
  }
}

/** Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks). */
export function xaUmacWalkerSrc(): unknown {
  return xaJoinRev(
    (() => {
      const __th_1 = null;
      const __th_2 = cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1);
      const __th_3 = cons(
        "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
        __th_2
      );
      const __th_4 = cons(
        "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
        __th_3
      );
      const __th_5 = cons(
        "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
        __th_4
      );
      const __th_6 = cons(
        "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
        __th_5
      );
      const __th_7 = cons(
        "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
        __th_6
      );
      const __th_8 = cons(
        "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
        __th_7
      );
      const __th_9 = cons(
        "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
        __th_8
      );
      const __th_10 = cons(
        "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
        __th_9
      );
      const __th_11 = cons(
        "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
        __th_10
      );
      const __th_12 = cons(
        "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) (t (__xam_chk_out_l rem args mid am hn gm))))))\n",
        __th_11
      );
      const __th_13 = cons(
        "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
        __th_12
      );
      const __th_14 = cons(
        "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
        __th_13
      );
      const __th_15 = cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_14);
      const __th_16 = cons(
        "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
        __th_15
      );
      const __th_17 = cons(
        "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
        __th_16
      );
      const __th_18 = cons(
        "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
        __th_17
      );
      const __th_19 = cons(
        "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
        __th_18
      );
      const __th_20 = cons(
        "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
        __th_19
      );
      const __th_21 = cons(
        "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
        __th_20
      );
      const __th_22 = cons(
        "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
        __th_21
      );
      const __th_23 = cons(
        "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
        __th_22
      );
      const __th_24 = cons(
        "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
        __th_23
      );
      const __th_25 = cons(
        "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
        __th_24
      );
      const __th_26 = cons(
        "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
        __th_25
      );
      const __th_27 = cons(
        "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
        __th_26
      );
      const __th_28 = cons(
        "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
        __th_27
      );
      const __th_29 = cons(
        "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
        __th_28
      );
      const __th_30 = cons(
        "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
        __th_29
      );
      const __th_31 = cons(
        "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (__xam_ev_list (cdr args) (__xam_bind_ps (car args) lex) mid tot (cons (list 1 (list hd (car args))) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
        __th_30
      );
      const __th_32 = cons(
        "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
        __th_31
      );
      const __th_33 = cons(
        "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
        __th_32
      );
      const __th_34 = cons(
        "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
        __th_33
      );
      const __th_35 = cons(
        "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
        __th_34
      );
      const __th_36 = cons(
        "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
        __th_35
      );
      const __th_37 = cons(
        "(def __xam_tctor_p (x) (and (pairp x) (symbolp (car x)) (let ((hn (string-downcase (str (car x))))) (or (equal hn \"vec\") (equal hn \"list\") (equal hn \"values\") (equal hn \"fn\") (equal hn \"struct\")))))\n",
        __th_36
      );
      const __th_38 = cons(
        "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (symbolp t0) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"struct\")) nil) ((or (equal ts \"list\") (equal ts \"vec\")) (or (__xam_has_res_l (list p0)) (not (__xam_tctor_p p0)))) (t t))) t)) nil))\n",
        __th_37
      );
      const __th_39 = cons(
        "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
        __th_38
      );
      const __th_40 = cons(
        "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"export\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
        __th_39
      );
      const __th_41 = cons(
        "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
        __th_40
      );
      return cons(
        "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
        __th_41
      );
    })()
  );
}

/** Build an AVL set of lowercase macro names ready to expand in the current wave. */
export function xaUmacReadySet(ready: unknown, acc: unknown): unknown {
  if ((ready === null)) {
    return acc;
  } else {
    const mn = stringDowncase(String(nth(1n, head(ready))));
    return xaUmacReadySet(tail(ready), xaAvlPut(mn, true, acc));
  }
}

/** Scan one cdr spine for macro name mentions, queuing only nested pairs. */
export function xaUmacMentionsSpine(x: unknown, rem: unknown, rset: unknown): unknown {
  if (pairp(x)) {
    const hd = head(x);
    if (pairp(hd)) {
      return xaUmacMentionsSpine(hd, cons(tail(x), rem), rset);
    } else if ((symbolp(hd) && al_truthy(xaSbHasP(stringDowncase(String(hd)), rset)))) {
      return true;
    } else {
      return xaUmacMentionsSpine(tail(x), rem, rset);
    }
  } else if ((symbolp(x) && al_truthy(xaSbHasP(stringDowncase(String(x)), rset)))) {
    return true;
  } else {
    return xaUmacMentionsAny(rem, rset);
  }
}

/** Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox. */
export function xaUmacMentionsAny(stk: unknown, rset: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    return xaUmacMentionsSpine(head(stk), tail(stk), rset);
  }
}

/** Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items. */
export function xaUmacPartition(forms: unknown, rset: unknown, idx: unknown, skel: unknown, work: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(skel), reverse(work));
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "defmacro") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(xaAvlGet(stringDowncase(String(nth(1n, f))), rset) === null)))) {
      return xaUmacPartition(tail(forms), rset, idx, skel, work);
    } else if (al_truthy(xaUmacMentionsAny([f], rset))) {
      return xaUmacPartition(tail(forms), rset, (idx + 1n), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work));
    } else {
      return xaUmacPartition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work);
    }
  }
}

/** Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch. */
export function xaUmacTakeN(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return cons(reverse(acc), xs);
  } else {
    return xaUmacTakeN(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map. */
export function xaUmacPutBatch(pairs: unknown, amap: unknown): unknown {
  if ((pairs === null)) {
    return amap;
  } else {
    const p = head(pairs);
    return xaUmacPutBatch(tail(pairs), xaAvlPut(String(head(p)), tail(p), amap));
  }
}

/** Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order. */
export function xaUmacSpliceSkel(skel: unknown, amap: unknown, acc: unknown): unknown {
  if ((skel === null)) {
    return reverse(acc);
  } else {
    const it = head(skel);
    if (al_eq(head(it), sym("keep"))) {
      return xaUmacSpliceSkel(tail(skel), amap, cons(tail(it), acc));
    } else {
      const hit = xaAvlGet(String(tail(it)), amap);
      return xaUmacSpliceSkel(tail(skel), amap, xaRevPrepend(((hit === null) ? null : tail(hit)), acc));
    }
  }
}

/** Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry. */
export function xaUmacIsOomErrP(msg: unknown): unknown {
  return (stringp(msg) && al_equal(msg, "Sandbox memory limit exceeded"));
}

/**
 * Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
 * xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
 * head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
 * bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
 * xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
 * call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
 */
export function xaUmacBatchFuel(): unknown {
  return 50000000n;
}

/** Return the initial per-compilation macro-expansion CPU step pool (2e8 steps). */
export function xaUmacTotalFuel(): unknown {
  return 200000000n;
}

/** Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool. */
export function xaUmacSiteFuel(): unknown {
  return 1000000n;
}

/** Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool. */
export function xaUmacFuelCap(): unknown {
  return 1000000000n;
}

/** Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size. */
export function xaUmacPairFuel(): unknown {
  return 30000n;
}

/** Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry. */
export function xaUmacFuelErrP(msg: unknown): unknown {
  return (stringp(msg) && al_equal(msg, "Sandbox fuel limit exceeded"));
}

/** Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting. */
export function xaUmacUnqForms(ents: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return acc;
  } else {
    return xaUmacUnqForms(tail(ents), cons(head(head(ents)), acc));
  }
}

/**
 * (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
 * operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
 */
export function xaUmacCountSites(stk: unknown, rset: unknown, n: unknown, p: unknown): unknown {
  if ((stk === null)) {
    return cons(n, p);
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) === null)) {
      return xaUmacCountSites(rem, rset, n, p);
    } else {
      const hd = head(x);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(String(hd)), "quote") ||
          al_equal(stringDowncase(String(hd)), "__xa_vec_lit")))) {
        return xaUmacCountSites(rem, rset, n, (p + 1n));
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(String(hd)), "quasiquote") &&
        pairp(tail(x)) &&
        (tail(tail(x)) === null))) {
        return xaUmacCountSites(xaUmacUnqForms(xaUmacPushQqUnq([cons(nth(1n, x), 0n)], null, null), rem), rset, n, (p + 1n));
      } else {
        return xaUmacCountSites(xaModPushAny(x, rem), rset, ((symbolp(hd) && (!(xaAvlGet(stringDowncase(String(hd)), rset) === null))) ? (n + 1n) : n), (p + 1n));
      }
    }
  }
}

/** Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`. */
export function xaUmacAllow(stk: unknown, rset: unknown): unknown {
  const cp = xaUmacCountSites(stk, rset, 0n, 0n);
  const a = (xaUmacSiteFuel() * head(cp));
  const b = (xaUmacPairFuel() * tail(cp));
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Run macro-expansion batches inside `--caps none` `xa-jit-sandbox-stats`, halving batch size on OOM and accounting fuel. */
/** @caps !jit */
export function xaUmacExecBatches(bundle: unknown, work: unknown, curId: unknown, curTot: unknown, amap: unknown, firstP: unknown, bsize: unknown, left: unknown, rset: unknown, seedMgs: unknown): unknown {
  if (((work === null) && (firstP === null))) {
    return cons(true, [amap, curId, curTot, left]);
  } else {
    const tk = xaUmacTakeN(work, bsize, null);
    const chunk = head(tk);
    const rem = tail(tk);
    const allow = xaUmacAllow([chunk], rset);
    const avail = (() => {
      const a = (left + allow);
      if ((a < xaUmacFuelCap())) {
        return a;
      } else {
        return xaUmacFuelCap();
      }
    })();
    const blim = (xaUmacBatchFuel() + allow);
    const cap = ((avail < blim) ? avail : blim);
    const res = (
      (cap <= 0n)
        ? [sym("err"), "Macro expansion step budget exceeded", 0n, 0n]
        : xaJitSandboxStats(bundle, "__xam_expand_batch", [chunk, curId, curTot, seedMgs], "none", 67108864n, cap)
    );
    const used = ((vecp(res) && (al_len(res) > 2n) && numberp(al_at(res, 2n))) ? al_at(res, 2n) : 0n);
    const left2 = (avail - used);
    if ((!(al_equal(al_at(res, 0n), sym("ok"))))) {
      const emsg0 = (stringp(al_at(res, 1n)) ? al_at(res, 1n) : formatSexp(al_at(res, 1n)));
      const emsg = (
        (al_truthy(xaUmacFuelErrP(emsg0)) && (avail < blim))
          ? "Macro expansion step budget exceeded"
          : emsg0
      );
      const clen = xaListLen(chunk);
      if (((clen > 1n) && al_truthy(xaUmacIsOomErrP(emsg)))) {
        return xaUmacExecBatches(bundle, work, curId, curTot, amap, firstP, al_div(clen, 2n), left2, rset, seedMgs);
      } else {
        return cons(null, emsg);
      }
    } else {
      const out = al_at(res, 1n);
      const pairs = nth(0n, out);
      const nid = nth(1n, out);
      const ntot = nth(2n, out);
      const amap2 = xaUmacPutBatch(pairs, amap);
      const seed2 = ((rem === null) ? seedMgs : xaUmacMgUniqLoop([pairs], xaUmacListToAvl(seedMgs, null), seedMgs));
      return xaUmacExecBatches(bundle, rem, nid, ntot, amap2, null, bsize, left2, rset, seed2);
    }
  }
}

/** Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions. */
export function xaUmacChkNoXamDefsLoop(stk: unknown): unknown {
  if ((pairp(stk) === null)) {
    return true;
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "def") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun-local"))) {
        const fn = xaDefHdrName(nth(1n, f));
        if (((!(fn === null)) && al_truthy(xaUmacXamPfxP(String(fn))))) {
          throw new Error(("Forbidden internal macro symbol in user code: " + String(fn)));
        } else {
          return xaUmacChkNoXamDefsLoop(rem);
        }
      } else if ((al_equal(hn, "module") && pairp(tail(tail(f))))) {
        return xaUmacChkNoXamDefsLoop(xaModPushAny(tail(tail(f)), rem));
      } else if (al_equal(hn, "progn")) {
        return xaUmacChkNoXamDefsLoop(xaModPushAny(tail(f), rem));
      } else if ((al_equal(hn, "__xa_mod_top") && pairp(tail(tail(f))))) {
        return xaUmacChkNoXamDefsLoop(cons(nth(2n, f), rem));
      } else {
        return xaUmacChkNoXamDefsLoop(rem);
      }
    } else {
      return xaUmacChkNoXamDefsLoop(rem);
    }
  }
}

/**
 * A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the
 * sandbox walker's helpers); matches alien-eval's "Forbidden internal macro symbol in user code".
 */
export function xaUmacChkNoXamDefs(forms: unknown): unknown {
  return xaUmacChkNoXamDefsLoop(forms);
}

/**
 * Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
 * check fn/macro clashes), optionally allowing host stash ops in trusted evaluator builds.
 */
export function xaUmacPrepOpts(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  const forms = xaNormVecLits(forms0);
  const _chk = xaCheckNoInternalSymsOnlyOpts(forms, allowStash);
  const _chkx = xaUmacChkNoXamDefs(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const hasm = xaModHasFormsP(forms);
  const mforms = (al_truthy(hasm) ? xaExpandModulesIf(forms, ifm) : forms);
  const _pchk = (al_truthy(hasm) ? xaModEnforcePrivs(mforms) : null);
  const _clash = xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, null));
  const startId = (xaUmacMaxMgLoop([mforms], 0n) + 1n);
  return [hasm, mforms, startId];
}

/** Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes). */
export function xaUmacPrep(forms0: unknown): unknown {
  return xaUmacPrepOpts(forms0, null, null);
}

/** Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking. */
export function xaUmacTopMacroNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) && pairp(tail(f)) && symbolp(nth(1n, f)))) {
      return xaUmacTopMacroNames(tail(forms), xaAvlPut(stringDowncase(String(nth(1n, f))), true, acc));
    } else {
      return xaUmacTopMacroNames(tail(forms), acc);
    }
  }
}

/** Reject programs that define the same name as both a function and a macro. */
export function xaUmacChkFnMacroClash(forms: unknown, mset: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const f = head(forms);
    const fn = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    if ((!(fn === null))) {
      const hn = stringDowncase(String(head(f)));
      const nm = stringDowncase(String(fn));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (!(xaAvlGet(nm, mset) === null)))) {
        throw new Error(("Name defined as both a function and a macro: " + nm));
      } else {
        return xaUmacChkFnMacroClash(tail(forms), mset);
      }
    } else {
      return xaUmacChkFnMacroClash(tail(forms), mset);
    }
  }
}

/**
 * Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
 * pulled into a macro expansion wave and are unreferenced by surviving runtime code.
 */
export function xaUmacPrivDefName(f: unknown): unknown {
  if ((pairp(f) &&
    symbolp(head(f)) &&
    pairp(tail(f)) &&
    pairp(tail(tail(f))) &&
    pairp(tail(tail(tail(f)))))) {
    const hd = stringDowncase(String(head(f)));
    const fn = xaDefHdrName(nth(1n, f));
    if (((!(fn === null)) && (al_equal(hd, "def-") || al_equal(hd, "defun-local")))) {
      return stringDowncase(String(fn));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form. */
export function xaUmacAnyDefName(f: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
    const hd = stringDowncase(String(head(f)));
    const fn = xaDefHdrName(nth(1n, f));
    if (((!(fn === null)) &&
      (al_equal(hd, "def") ||
        al_equal(hd, "defun") ||
        al_equal(hd, "def-") ||
        al_equal(hd, "defun-local")))) {
      return stringDowncase(String(fn));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
 * the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
 */
export function xaUmacMhOrigName(nm: unknown): unknown {
  const i = stringFind(nm, "/__xa_mh_", 0n);
  if ((i < 0n)) {
    return null;
  } else {
    return (al_sub(nm, 0n, (i + 1n)) + al_sub(nm, (i + 9n), al_len(nm)));
  }
}

/** Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates. */
export function xaUmacRecordPrivHelpers(helpers: unknown, hset: unknown): unknown {
  if ((helpers === null)) {
    return hset;
  } else {
    const nm = xaUmacPrivDefName(head(helpers));
    if ((nm === null)) {
      return xaUmacRecordPrivHelpers(tail(helpers), hset);
    } else {
      const orig = xaUmacMhOrigName(nm);
      return xaUmacRecordPrivHelpers(tail(helpers), xaAvlPut(nm, true, ((orig === null) ? hset : xaAvlPut(orig, true, hset))));
    }
  }
}

/** Check whether any parameter in a definition carries a refinement predicate. */
export function xaUmacParamsHaveRefP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      return true;
    } else {
      return xaUmacParamsHaveRefP(tail(ps));
    }
  }
}

/** Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning). */
export function xaUmacDefHasSpecP(f: unknown): unknown {
  if (((pairp(f) === null) ||
    (pairp(tail(f)) === null) ||
    (pairp(tail(tail(f))) === null) ||
    (pairp(tail(tail(tail(f)))) === null))) {
    return null;
  } else {
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const cs = xaSplitDefunContracts(nth(4n, sig), null, null, null);
    return al_or(
      xaUmacParamsHaveRefP(nth(2n, f)),
      () => al_or(
        (al_truthy(head(sig)) ? xaUmacRetRefP(nth(1n, sig)) : null),
        () => (
          al_bool((!(nth(0n, cs) === null))) ||
          (al_bool((!(nth(1n, cs) === null))) || al_bool((!(nth(2n, cs) === null))))
        )
      )
    );
  }
}

/** Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable. */
export function xaUmacIndexPruneCands(forms: unknown, hset: unknown, cmap: unknown, dups: unknown): unknown {
  if ((forms === null)) {
    return cons(cmap, dups);
  } else {
    const f = head(forms);
    const anm = xaUmacAnyDefName(f);
    if (((anm === null) || (xaAvlGet(anm, hset) === null))) {
      return xaUmacIndexPruneCands(tail(forms), hset, cmap, dups);
    } else {
      const pnm = xaUmacPrivDefName(f);
      if (((pnm === null) ||
        al_truthy(xaUmacDefHasSpecP(f)) ||
        (!(xaAvlGet(anm, cmap) === null)) ||
        (!(xaAvlGet(anm, dups) === null)))) {
        return xaUmacIndexPruneCands(tail(forms), hset, cmap, xaAvlPut(anm, true, dups));
      } else {
        return xaUmacIndexPruneCands(tail(forms), hset, xaAvlPut(pnm, f, cmap), dups);
      }
    }
  }
}

/** Check whether a top-level form is a non-duplicate prunable private macro helper. */
export function xaUmacIsPrunableCandP(f: unknown, cmap: unknown, dups: unknown): unknown {
  const nm = xaUmacPrivDefName(f);
  return (
    al_bool((!(nm === null))) &&
    (al_bool((!(xaAvlGet(nm, cmap) === null))) && al_bool((xaAvlGet(nm, dups) === null)))
  );
}

/** Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list. */
export function xaUmacAllSymsInLoop(stk: unknown, cmap: unknown, out: unknown): unknown {
  if ((stk === null)) {
    return out;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      const s = stringDowncase(String(e));
      if (al_truthy(xaSbHasP(s, cmap))) {
        return xaUmacAllSymsInLoop(rem, cmap, cons(s, out));
      } else {
        return xaUmacAllSymsInLoop(rem, cmap, out);
      }
    } else if (pairp(e)) {
      return xaUmacAllSymsInLoop(cons(head(e), cons(tail(e), rem)), cmap, out);
    } else if (vecp(e)) {
      return xaUmacAllSymsInLoop(xaUmacPushVec(e, 0n, al_len(e), rem), cmap, out);
    } else {
      return xaUmacAllSymsInLoop(rem, cmap, out);
    }
  }
}

/** Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers. */
export function xaUmacCollectNoncandSyms(forms: unknown, cmap: unknown, dups: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacIsPrunableCandP(f, cmap, dups))) {
      return xaUmacCollectNoncandSyms(tail(forms), cmap, dups, acc);
    } else {
      return xaUmacCollectNoncandSyms(tail(forms), cmap, dups, xaUmacAllSymsInLoop([f], cmap, acc));
    }
  }
}

/** Compute the transitive set of private macro helpers still referenced by surviving runtime code. */
export function xaUmacLivePrivLoop(todo: unknown, cmap: unknown, dups: unknown, live: unknown): unknown {
  if ((todo === null)) {
    return live;
  } else {
    const nm = head(todo);
    const rem = tail(todo);
    const hit = xaAvlGet(nm, cmap);
    if (((!(hit === null)) && (xaAvlGet(nm, dups) === null) && (xaAvlGet(nm, live) === null))) {
      const f = tail(hit);
      return xaUmacLivePrivLoop(xaUmacAllSymsLoop([tail(tail(f))], rem), cmap, dups, xaAvlPut(nm, true, live));
    } else {
      return xaUmacLivePrivLoop(rem, cmap, dups, live);
    }
  }
}

/** Drop unreferenced compile-time-only private macro helpers from the post-expansion form list. */
export function xaUmacFilterLivePrivs(forms: unknown, cmap: unknown, dups: unknown, live: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacIsPrunableCandP(f, cmap, dups)) &&
      (xaAvlGet(xaUmacPrivDefName(f), live) === null))) {
      return xaUmacFilterLivePrivs(tail(forms), cmap, dups, live, acc);
    } else {
      return xaUmacFilterLivePrivs(tail(forms), cmap, dups, live, cons(f, acc));
    }
  }
}

/** Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete. */
export function xaUmacPruneDeadHelpers(forms: unknown, hset: unknown): unknown {
  if ((hset === null)) {
    return forms;
  } else {
    const idx = xaUmacIndexPruneCands(forms, hset, null, null);
    const cmap = head(idx);
    const dups = tail(idx);
    if ((cmap === null)) {
      return forms;
    } else {
      const seeds = xaUmacCollectNoncandSyms(forms, cmap, dups, null);
      const live = xaUmacLivePrivLoop(seeds, cmap, dups, null);
      return xaUmacFilterLivePrivs(forms, cmap, dups, live, null);
    }
  }
}

/** Plan one macro-expansion wave: split ready macros, compile dispatchers+walker bundle, and partition forms into work batches. */
export function xaUmacPlanPassIn(forms: unknown, allowPre: unknown): unknown {
  const col = xaUmacCollectMacros(forms, null, null);
  const allMset = head(col);
  const macs = tail(col);
  const hm = xaUmacIndexHelpersIn(forms, null, null, allowPre);
  const sp = xaUmacSplitReady(macs, allMset, head(hm), tail(hm), null, null, cons(null, null), null);
  const ready = nth(0n, sp);
  const helpers = nth(2n, sp);
  if ((ready === null)) {
    return cons(
      null,
      "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
    );
  } else {
    const _xchk1 = xaUmacChkNoXamIn(ready, allowPre);
    const _xchk2 = xaUmacChkNoXamIn(helpers, allowPre);
    const macFns = xaUmacCompileReady(ready, 0n, null, null, null, null);
    const walker = xaStdParseLisp(xaUmacWalkerSrc());
    const bundle = xaAppendFast(helpers, xaAppendFast(macFns, walker));
    const rset = xaUmacReadySet(ready, null);
    const part = xaUmacPartition(forms, rset, 0n, null, null);
    return cons(true, [bundle, head(part), tail(part), rset, helpers]);
  }
}

/** Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed. */
export function xaUmacPlanPass(forms: unknown): unknown {
  return xaUmacPlanPassIn(forms, null);
}

/** Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, accumulating private macro helper candidates. */
/** @caps !jit */
export function xaUmacRunPassH(forms: unknown, startId: unknown, passNum: unknown, allowPre: unknown, hset: unknown, left: unknown): unknown {
  if ((xaUmacHasDefmacroP(forms) === null)) {
    return cons(true, cons(forms, hset));
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const plan = xaUmacPlanPassIn(forms, allowPre);
    if ((head(plan) === null)) {
      return plan;
    } else {
      const pinfo = tail(plan);
      const bundle = nth(0n, pinfo);
      const skel = nth(1n, pinfo);
      const work = nth(2n, pinfo);
      const hset2 = xaUmacRecordPrivHelpers(nth(4n, pinfo), hset);
      const smgs = xaUmacMgUniqLoop([forms], null, null);
      const bres = xaUmacExecBatches(bundle, work, startId, 0n, null, true, 512n, left, nth(3n, pinfo), smgs);
      if ((head(bres) === null)) {
        return bres;
      } else {
        const bo = tail(bres);
        const nforms = xaUmacSpliceSkel(skel, nth(0n, bo), null);
        const nid = nth(1n, bo);
        if (al_truthy(xaUmacHasDefmacroP(nforms))) {
          return xaUmacRunPassH(nforms, nid, (passNum + 1n), allowPre, hset2, nth(3n, bo));
        } else {
          return cons(true, cons(nforms, hset2));
        }
      }
    }
  }
}

/** Run macro-expansion waves returning `(t . expanded-forms)` or `(nil . err-msg)` without exposing the helper set. */
/** @caps !jit */
export function xaUmacRunPassIn(forms: unknown, startId: unknown, passNum: unknown, allowPre: unknown, left: unknown): unknown {
  const r = xaUmacRunPassH(forms, startId, passNum, allowPre, null, left);
  if (al_truthy(head(r))) {
    return cons(true, head(tail(r)));
  } else {
    return r;
  }
}

/** Standard macro-expansion wave driver starting with the full per-compilation fuel budget. */
/** @caps !jit */
export function xaUmacRunPass(forms: unknown, startId: unknown, passNum: unknown): unknown {
  return xaUmacRunPassIn(forms, startId, passNum, null, xaUmacTotalFuel());
}

/** Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server. */
/** @caps (!try !jit) */
export function xaUmacRunPassTryH(forms: unknown, startId: unknown, passNum: unknown, hset: unknown, left: unknown): unknown {
  const htry = xaTry(
    (() => {
      return xaUmacHasDefmacroP(forms);
    })
  );
  if ((!(al_equal(al_at(htry, 0n), sym("ok"))))) {
    return cons(null, (stringp(al_at(htry, 1n)) ? al_at(htry, 1n) : formatSexp(al_at(htry, 1n))));
  } else if ((al_at(htry, 1n) === null)) {
    return cons(true, cons(forms, hset));
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const ptry = xaTry(
      (() => {
        return xaUmacPlanPass(forms);
      })
    );
    if ((!(al_equal(al_at(ptry, 0n), sym("ok"))))) {
      return cons(null, (stringp(al_at(ptry, 1n)) ? al_at(ptry, 1n) : formatSexp(al_at(ptry, 1n))));
    } else {
      const plan = al_at(ptry, 1n);
      if ((head(plan) === null)) {
        return plan;
      } else {
        const pinfo = tail(plan);
        const bundle = nth(0n, pinfo);
        const skel = nth(1n, pinfo);
        const work = nth(2n, pinfo);
        const hset2 = xaUmacRecordPrivHelpers(nth(4n, pinfo), hset);
        const smgs = xaUmacMgUniqLoop([forms], null, null);
        const bres = xaUmacExecBatches(bundle, work, startId, 0n, null, true, 512n, left, nth(3n, pinfo), smgs);
        if ((head(bres) === null)) {
          return bres;
        } else {
          const bo = tail(bres);
          const stry = xaTry(
            (() => {
              return xaUmacSpliceSkel(skel, nth(0n, bo), null);
            })
          );
          if ((!(al_equal(al_at(stry, 0n), sym("ok"))))) {
            return cons(null, (stringp(al_at(stry, 1n)) ? al_at(stry, 1n) : formatSexp(al_at(stry, 1n))));
          } else {
            const nforms = al_at(stry, 1n);
            const nid = nth(1n, bo);
            return xaUmacRunPassTryH(nforms, nid, (passNum + 1n), hset2, nth(3n, bo));
          }
        }
      }
    }
  }
}

/** Exception-safe macro-expansion wave driver returning `(t . expanded-forms)` or `(nil . err-msg)`. */
/** @caps (!try !jit) */
export function xaUmacRunPassTry(forms: unknown, startId: unknown, passNum: unknown, left: unknown): unknown {
  const r = xaUmacRunPassTryH(forms, startId, passNum, null, left);
  if (al_truthy(head(r))) {
    return cons(true, head(tail(r)));
  } else {
    return r;
  }
}

/**
 * macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
 * from the expanded program so the run-time code is exactly the module's own definitions
 */
export function xaMhCopyFormP(f: unknown): unknown {
  const fn = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
  return (
    (!(fn === null))
      ? (
        al_truthy((() => {
          const hn = stringDowncase(String(head(f)));
          return (
            al_equal(hn, "def") ||
            (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
          );
        })())
          ? al_bool((stringFind(stringDowncase(String(fn)), "/__xa_mh_", 0n) >= 0n))
          : null
      )
      : null
  );
}

/** Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list. */
export function xaMhStripLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else if (al_truthy(xaMhCopyFormP(head(forms)))) {
    return xaMhStripLoop(tail(forms), acc);
  } else {
    return xaMhStripLoop(tail(forms), cons(head(forms), acc));
  }
}

/** Entry point removing module-internal macro-time helper copies after macro expansion finishes. */
export function xaMhStrip(forms: unknown): unknown {
  return xaMhStripLoop(forms, null);
}

/**
 * Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
 * dead private helpers (optionally allowing host stash ops in trusted evaluator builds).
 */
/** @caps !jit */
export function xaExpandUserMacrosSafeOpts(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  if ((xaUmacHasDefmacroP(forms0) === null)) {
    const _chkx = xaUmacChkNoXamDefs(forms0);
    return cons(true, forms0);
  } else {
    const pr = xaUmacPrepOpts(forms0, allowStash, ifm);
    const hasm = nth(0n, pr);
    const mforms = nth(1n, pr);
    const startId = nth(2n, pr);
    const res = xaUmacRunPassH(mforms, startId, 0n, null, null, xaUmacTotalFuel());
    if ((head(res) === null)) {
      return res;
    } else {
      const out0 = head(tail(res));
      const hset = tail(tail(res));
      const out1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(out0)) : out0);
      const _chk = xaCheckNoInternalOpsOpts(out1, allowStash);
      const out = xaUmacPruneDeadHelpers(out1, hset);
      return cons(true, out);
    }
  }
}

/** Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune dead private helpers. */
/** @caps !jit */
export function xaExpandUserMacrosSafe(forms0: unknown): unknown {
  return xaExpandUserMacrosSafeOpts(forms0, null, null);
}

/** Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t . forms)` or `(nil . err-msg)`. */
/** @caps (!try !jit) */
export function xaExpandUserMacrosTry(forms0: unknown): unknown {
  const htry = xaTry(
    (() => {
      return xaUmacHasDefmacroP(forms0);
    })
  );
  if ((!(al_equal(al_at(htry, 0n), sym("ok"))))) {
    return cons(null, (stringp(al_at(htry, 1n)) ? al_at(htry, 1n) : formatSexp(al_at(htry, 1n))));
  } else if ((al_at(htry, 1n) === null)) {
    const xtry = xaTry(
      (() => {
        return xaUmacChkNoXamDefs(forms0);
      })
    );
    if (al_equal(al_at(xtry, 0n), sym("ok"))) {
      return cons(true, forms0);
    } else {
      return cons(null, (stringp(al_at(xtry, 1n)) ? al_at(xtry, 1n) : formatSexp(al_at(xtry, 1n))));
    }
  } else {
    const ptry = xaTry(
      (() => {
        return xaUmacPrep(forms0);
      })
    );
    if ((!(al_equal(al_at(ptry, 0n), sym("ok"))))) {
      return cons(null, (stringp(al_at(ptry, 1n)) ? al_at(ptry, 1n) : formatSexp(al_at(ptry, 1n))));
    } else {
      const pr = al_at(ptry, 1n);
      const hasm = nth(0n, pr);
      const mforms = nth(1n, pr);
      const startId = nth(2n, pr);
      const res = xaUmacRunPassTryH(mforms, startId, 0n, null, xaUmacTotalFuel());
      if ((head(res) === null)) {
        return res;
      } else {
        const etry = xaTry(
          (() => {
            const out0 = head(tail(res));
            const hset = tail(tail(res));
            const out1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(out0)) : out0);
            const _chk = xaCheckNoInternalOps(out1);
            return xaUmacPruneDeadHelpers(out1, hset);
          })
        );
        if (al_equal(al_at(etry, 0n), sym("ok"))) {
          return cons(true, al_at(etry, 1n));
        } else {
          return cons(null, (stringp(al_at(etry, 1n)) ? al_at(etry, 1n) : formatSexp(al_at(etry, 1n))));
        }
      }
    }
  }
}

/** Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops). */
/** @caps !jit */
export function xaExpandUserMacrosOpts(forms0: unknown, allowStash: unknown): unknown {
  return xaExpandUserMacrosIf(forms0, allowStash, null);
}

/** Expand user macros after recognizing field type names supplied by sibling XIF metadata. */
/** @caps !jit */
export function xaExpandUserMacrosIf(forms0: unknown, allowStash: unknown, ifm: unknown): unknown {
  if ((xaUmacHasDefmacroP(forms0) === null)) {
    const _chkx = xaUmacChkNoXamDefs(forms0);
    return forms0;
  } else {
    const r = xaExpandUserMacrosSafeOpts(forms0, allowStash, ifm);
    if (al_truthy(head(r))) {
      return tail(r);
    } else {
      throw new Error(("Macro expansion error: " + tail(r)));
    }
  }
}

/** Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists). */
/** @caps !jit */
export function xaExpandUserMacros(forms0: unknown): unknown {
  return xaExpandUserMacrosOpts(forms0, null);
}

/** Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules. */
/** @caps !jit */
export function xaExpandProgram(forms0: unknown): unknown {
  return xaExpandProgramIf(forms0, null);
}

/** Shares the frontend with standalone builds while keeping XIF type names visible during module flattening. */
/** @caps !jit */
export function xaExpandProgramIf(forms0: unknown, ifm: unknown): unknown {
  if (al_truthy(xaUmacHasDefmacroP(forms0))) {
    return xaExpandUserMacrosIf(forms0, null, ifm);
  } else {
    const forms = xaNormVecLits(forms0);
    const _chk = xaCheckNoInternalOps(forms);
    const _chkx = xaUmacChkNoXamDefs(forms);
    const _nchk = xaModChkNestedModimp(forms);
    const hasm = xaModHasFormsP(forms);
    if (al_truthy(hasm)) {
      return xaModEnforcePrivs(xaExpandModulesIf(forms, ifm));
    } else {
      return forms;
    }
  }
}

/** Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix. */
export function xaFmtF64HasDotExpP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const cc = al_at(s, i);
    if ((al_equal(cc, 46n) || al_equal(cc, 101n) || al_equal(cc, 69n))) {
      return true;
    } else {
      return xaFmtF64HasDotExpP(s, (i + 1n), n);
    }
  }
}

/** Format an `f64` value as valid readable Alien source (`(f64 "nan")`, `1e999`, `-1e999`, or decimal with `.0`). */
export function xaFmtSrcF64(x: unknown): unknown {
  if ((!(x === x))) {
    return "(f64 \"nan\")";
  } else {
    const s = f64ToStr(x);
    if (al_equal(s, "inf")) {
      return "1e999";
    } else if (al_equal(s, "-inf")) {
      return "-1e999";
    } else if (al_truthy(xaFmtF64HasDotExpP(s, 0n, al_len(s)))) {
      return s;
    } else {
      return (s + ".0");
    }
  }
}

/** Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`. */
export function xaFmtSrcIsVeclitP(v: unknown): unknown {
  if ((pairp(v) === null)) {
    return null;
  } else {
    const hd = head(v);
    return (symbolp(hd) ? (al_equal(String(hd), "__xa_vec_lit") ? xaStdProperListP(tail(v)) : null) : null);
  }
}

/** Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist. */
export function xaFmtSrcPushRevElems(relems: unknown, mode: unknown, stk: unknown): unknown {
  if ((relems === null)) {
    return stk;
  } else {
    const itm = head(relems);
    const nxt = tail(relems);
    const s1 = cons(cons(1n, cons(mode, itm)), stk);
    if ((nxt === null)) {
      return s1;
    } else {
      const s2 = cons(cons(0n, " "), s1);
      return xaFmtSrcPushRevElems(nxt, mode, s2);
    }
  }
}

/** Push vector elements separated by spaces onto the iterative source-printer worklist in quoted-datum mode. */
export function xaFmtSrcPushVecElems(v: unknown, i: unknown, stk: unknown): unknown {
  if ((i < 0n)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, cons(4n, al_vec_ref(v, i))), stk);
    const s2 = ((i > 0n) ? cons(cons(0n, " "), s1) : s1);
    return xaFmtSrcPushVecElems(v, (i - 1n), s2);
  }
}

/** Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist. */
export function xaFmtSrcPairTail(tail_2: unknown, mode: unknown, stk: unknown): unknown {
  if ((tail_2 === null)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, cons(mode, tail_2)), stk);
    return cons(cons(0n, " . "), s1);
  }
}

/** Collect a list spine in reverse order paired with its terminating tail, stopping before embedded `__xa_vec_lit` forms. */
export function xaFmtSrcCollectList(cur: unknown, acc: unknown): unknown {
  if ((pairp(cur) === null)) {
    return cons(acc, cur);
  } else if (al_truthy(xaFmtSrcIsVeclitP(cur))) {
    return cons(acc, cur);
  } else {
    return xaFmtSrcCollectList(tail(cur), cons(head(cur), acc));
  }
}

/** Render a pair form as `#(...)`, `'datum` (or unquoted f64 in code mode), or a proper/dotted parenthesized list. */
export function xaFmtSrcPair(item: unknown, mode: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if (al_truthy(xaFmtSrcIsVeclitP(item))) {
    const elems = tail(item);
    if ((elems === null)) {
      return xaFmtSrcLoop(stk, cons("#()", out), lp, rp);
    } else {
      const s1 = cons(cons(0n, rp), stk);
      const s2 = xaFmtSrcPushRevElems(reverse(elems), 4n, s1);
      return xaFmtSrcLoop(s2, cons(("#" + lp), out), lp, rp);
    }
  } else if (al_truthy(xaStdIsQuoteForm(item))) {
    const qval = nth(1n, item);
    if ((al_equal(mode, 1n) && f64p(qval))) {
      return xaFmtSrcLoop(stk, cons(xaFmtSrcF64(qval), out), lp, rp);
    } else {
      return xaFmtSrcLoop(cons(cons(1n, cons(4n, qval)), stk), cons("'", out), lp, rp);
    }
  } else {
    const col = xaFmtSrcCollectList(item, null);
    const relems = head(col);
    const tail_2 = tail(col);
    const s1 = cons(cons(0n, rp), stk);
    const s2 = xaFmtSrcPairTail(tail_2, mode, s1);
    const s3 = xaFmtSrcPushRevElems(relems, mode, s2);
    return xaFmtSrcLoop(s3, cons(lp, out), lp, rp);
  }
}

/** Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text. */
export function xaFmtSrcLoop(stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if ((stk === null)) {
    return xaStdJoinRev(out);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    if (al_equal(tag, 0n)) {
      return xaFmtSrcLoop(rem, cons(tail(top), out), lp, rp);
    } else {
      const payload = tail(top);
      const mode = head(payload);
      const item = tail(payload);
      if ((item === null)) {
        return xaFmtSrcLoop(rem, cons("nil", out), lp, rp);
      } else if (symbolp(item)) {
        return xaFmtSrcLoop(rem, cons(xaStdSymRepr(String(item)), out), lp, rp);
      } else if (f64p(item)) {
        return xaFmtSrcLoop(rem, cons(xaFmtSrcF64(item), out), lp, rp);
      } else if (numberp(item)) {
        return xaFmtSrcLoop(rem, cons(String(item), out), lp, rp);
      } else if (stringp(item)) {
        return xaFmtSrcLoop(rem, cons(xaStdEscapeStr(item), out), lp, rp);
      } else if (vecp(item)) {
        const n = al_len(item);
        if (al_equal(n, 0n)) {
          return xaFmtSrcLoop(rem, cons("#()", out), lp, rp);
        } else {
          const s1 = cons(cons(0n, rp), rem);
          const s2 = xaFmtSrcPushVecElems(item, (n - 1n), s1);
          return xaFmtSrcLoop(s2, cons(("#" + lp), out), lp, rp);
        }
      } else if (pairp(item)) {
        return xaFmtSrcPair(item, mode, rem, out, lp, rp);
      } else {
        return xaFmtSrcLoop(rem, cons(formatSexp(item), out), lp, rp);
      }
    }
  }
}

/** Format a single expanded AST expression as Alien source text. */
export function xaFmtSrcSexp(val: unknown): unknown {
  const lp = xaStdLparen();
  const rp = xaStdRparen();
  const job = cons(1n, cons(1n, val));
  return xaFmtSrcLoop([job], null, lp, rp);
}

/** Format a sequence of top-level expanded forms separated by blank lines into a source program string. */
export function xaFmtSrcProgLoop(forms: unknown, acc: unknown, lp: unknown, rp: unknown): unknown {
  if ((forms === null)) {
    return xaStdJoinRev(cons("\n", acc));
  } else {
    const job = cons(1n, cons(1n, head(forms)));
    const fstr = xaFmtSrcLoop([job], null, lp, rp);
    const nxt = tail(forms);
    if ((nxt === null)) {
      return xaFmtSrcProgLoop(nxt, cons(fstr, acc), lp, rp);
    } else {
      return xaFmtSrcProgLoop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp);
    }
  }
}

/** Expand macros and modules in `forms0` and print the resulting canonical Alien source program. */
/** @caps !jit */
export function xaExpandProgramSource(forms0: unknown): unknown {
  const forms = xaExpandProgram(forms0);
  if ((forms === null)) {
    return "";
  } else {
    const lp = xaStdLparen();
    const rp = xaStdRparen();
    return xaFmtSrcProgLoop(forms, null, lp, rp);
  }
}

/** Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set. */
export function xaXaoAddModExps(mname: unknown, syms: unknown, acc: unknown): unknown {
  if ((pairp(syms) === null)) {
    return acc;
  } else {
    const s = head(syms);
    if (symbolp(s)) {
      return xaXaoAddModExps(mname, tail(syms), xaAvlPut((mname + ("/" + stringDowncase(String(s)))), true, acc));
    } else {
      return xaXaoAddModExps(mname, tail(syms), acc);
    }
  }
}

/** Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported. */
export function xaXaoScanModExps(mname: unknown, body: unknown, acc: unknown): unknown {
  if ((pairp(body) === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(String(head(f))), "export"))) {
      return xaXaoScanModExps(mname, tail(body), xaXaoAddModExps(mname, tail(f), acc));
    } else {
      return xaXaoScanModExps(mname, tail(body), acc);
    }
  }
}

/** Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit. */
export function xaXaoUnitModExports(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)))) {
      return xaXaoUnitModExports(tail(forms), xaXaoScanModExps(stringDowncase(String(nth(1n, f))), tail(tail(f)), acc));
    } else {
      return xaXaoUnitModExports(tail(forms), acc);
    }
  }
}

/** Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`). */
export function xaXaoCollectPrivRmap(forms: unknown, uid: unknown, rmap: unknown): unknown {
  if ((pairp(forms) === null)) {
    return rmap;
  } else {
    const f = head(forms);
    const fn = (
      (pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && (xaListLen(f) >= 4n))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    if ((!(fn === null))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "def-") || al_equal(hn, "defun-local"))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(String(fn));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
        } else {
          const mangled = stringToSymbol(("__xam_p" + (String(uid) + ("_" + nm))));
          return xaXaoCollectPrivRmap(tail(forms), uid, xaAvlPut(nm, mangled, rmap));
        }
      } else {
        return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
      }
    } else {
      return xaXaoCollectPrivRmap(tail(forms), uid, rmap);
    }
  }
}

/** CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling. */
export function xaXaoArwList(xs: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xaXaoArwCo(null, kstk);
  } else if (pairp(xs)) {
    return xaXaoArwEv(head(xs), rmap, lex, cons([0n, null, tail(xs), rmap, lex], kstk));
  } else {
    return xaXaoArwEv(xs, rmap, lex, kstk);
  }
}

/** CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes. */
export function xaXaoArwQq(form: unknown, depth: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((pairp(form) === null)) {
    return xaXaoArwCo(form, kstk);
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(String(hd)), "unquote") ||
        al_equal(stringDowncase(String(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if (al_equal(depth, 0n)) {
        return xaXaoArwEv(head(tl), rmap, lex, cons([5n, hd], kstk));
      } else {
        return xaXaoArwQq(head(tl), (depth - 1n), rmap, lex, cons([5n, hd], kstk));
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaXaoArwQq(head(tl), (depth + 1n), rmap, lex, cons([5n, hd], kstk));
    } else {
      return xaXaoArwQq(hd, depth, rmap, lex, cons([3n, tl, depth, rmap, lex], kstk));
    }
  }
}

/** CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing. */
export function xaXaoArwLetStep(hd: unknown, nd: unknown, td: unknown, body: unknown, blex: unknown, isSt: unknown, olex: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((td === null)) {
    return xaXaoArwList(body, rmap, blex, cons([1n, [hd, reverse(nd)]], kstk));
  } else {
    const b0 = head(td);
    const nlex = (al_truthy(isSt) ? blex : olex);
    if ((pairp(b0) && pairp(tail(b0)) && (tail(tail(b0)) === null))) {
      return xaXaoArwEv(nth(1n, b0), rmap, nlex, cons(
        [2n, hd, nd, tail(td), body, head(b0), xaUmacBindOneAvl(head(b0), blex), isSt, olex, rmap],
        kstk
      ));
    } else if ((pairp(b0) && (tail(b0) === null))) {
      return xaXaoArwLetStep(hd, cons(b0, nd), tail(td), body, xaUmacBindOneAvl(head(b0), blex), isSt, olex, rmap, kstk);
    } else if (symbolp(b0)) {
      return xaXaoArwLetStep(hd, cons(b0, nd), tail(td), body, xaUmacBindOneAvl(b0, blex), isSt, olex, rmap, kstk);
    } else {
      return xaXaoArwList(body, rmap, blex, cons([1n, [hd, xaAppendFast(reverse(nd), td)]], kstk));
    }
  }
}

/** CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched. */
export function xaXaoArwCase(cls: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return xaXaoArwCo(cls, kstk);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaXaoArwList(tail(cl), rmap, lex, cons([6n, null, tail(cls), head(cl), rmap, lex], kstk));
    } else {
      return xaXaoArwCo(cls, kstk);
    }
  }
}

/** CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables. */
export function xaXaoArwMatchCl(cl: unknown, done: unknown, rest: unknown, isrecv: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
    return xaXaoArwCo(cl, cons([8n, done, rest, isrecv, rmap, lex], kstk));
  } else {
    const pat = head(cl);
    const crem = tail(cl);
    if ((al_truthy(isrecv) &&
      pairp(pat) &&
      symbolp(head(pat)) &&
      al_equal(stringDowncase(String(head(pat))), ":after") &&
      pairp(tail(pat)))) {
      return xaXaoArwEv(nth(1n, pat), rmap, lex, cons([9n, done, rest, head(pat), crem, isrecv, rmap, lex], kstk));
    } else {
      const nlex = xaUmacClausePatLexAvl(pat, lex);
      return xaXaoArwList(crem, rmap, nlex, cons([7n, done, rest, pat, isrecv, rmap, lex], kstk));
    }
  }
}

/** CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies. */
export function xaXaoArwEv(expr: unknown, rmap: unknown, lex: unknown, kstk: unknown): unknown {
  if (symbolp(expr)) {
    const sn = stringDowncase(String(expr));
    if ((xaAvlGet(sn, lex) === null)) {
      const hit = xaAvlGet(sn, rmap);
      return xaXaoArwCo(((hit === null) ? expr : tail(hit)), kstk);
    } else {
      return xaXaoArwCo(expr, kstk);
    }
  } else if ((pairp(expr) === null)) {
    return xaXaoArwCo(expr, kstk);
  } else if ((symbolp(head(expr)) === null)) {
    return xaXaoArwList(expr, rmap, lex, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const hn = stringDowncase(String(head(expr)));
    if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
      return xaXaoArwCo(expr, kstk);
    } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
      return xaXaoArwQq(head(args), 0n, rmap, lex, cons([5n, hd], kstk));
    } else if (((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*")) && pairp(args))) {
      if (pairp(head(args))) {
        return xaXaoArwLetStep(hd, null, head(args), tail(args), lex, al_equal(hn, "let*"), lex, rmap, kstk);
      } else {
        return xaXaoArwList(tail(args), rmap, lex, cons([1n, [hd, head(args)]], kstk));
      }
    } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(args) && pairp(tail(args)))) {
      const nlex = xaUmacBindPsAvl(head(args), lex);
      return xaXaoArwEv(nth(1n, args), rmap, lex, cons([10n, hd, head(args), tail(tail(args)), rmap, nlex], kstk));
    } else if ((al_equal(hn, "lambda") && pairp(args))) {
      const nlex = xaUmacBindPsAvl(head(args), lex);
      return xaXaoArwList(tail(args), rmap, nlex, cons([1n, [hd, head(args)]], kstk));
    } else if ((al_equal(hn, "case") && pairp(args))) {
      return xaXaoArwEv(head(args), rmap, lex, cons([11n, hd, tail(args), rmap, lex], kstk));
    } else if ((al_equal(hn, "match") && pairp(args))) {
      return xaXaoArwEv(head(args), rmap, lex, cons([12n, hd, tail(args), rmap, lex], kstk));
    } else if (al_equal(hn, "recv-match")) {
      if (pairp(args)) {
        return xaXaoArwMatchCl(head(args), null, tail(args), true, rmap, lex, cons([1n, [hd]], kstk));
      } else {
        return xaXaoArwCo(expr, kstk);
      }
    } else {
      const hit = ((xaAvlGet(hn, lex) === null) ? xaAvlGet(hn, rmap) : null);
      const nhd = ((hit === null) ? hd : tail(hit));
      return xaXaoArwList(args, rmap, lex, cons([1n, [nhd]], kstk));
    }
  }
}

/** Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer. */
export function xaXaoArwCo(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if (al_equal(k, 0n)) {
      const nd = cons(val, nth(1n, fr));
      const td = nth(2n, fr);
      if ((td === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else if (pairp(td)) {
        return xaXaoArwEv(head(td), nth(3n, fr), nth(4n, fr), cons([0n, nd, tail(td), nth(3n, fr), nth(4n, fr)], rem));
      } else {
        return xaXaoArwEv(td, nth(3n, fr), nth(4n, fr), cons([13n, reverse(nd)], rem));
      }
    } else if (al_equal(k, 1n)) {
      return xaXaoArwCo(xaAppendFast(nth(1n, fr), val), rem);
    } else if (al_equal(k, 2n)) {
      return xaXaoArwLetStep(nth(1n, fr), cons([nth(5n, fr), val], nth(2n, fr)), nth(3n, fr), nth(4n, fr), nth(6n, fr), nth(7n, fr), nth(8n, fr), nth(9n, fr), rem);
    } else if (al_equal(k, 3n)) {
      return xaXaoArwQq(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([4n, val], rem));
    } else if (al_equal(k, 4n)) {
      return xaXaoArwCo(cons(nth(1n, fr), val), rem);
    } else if (al_equal(k, 5n)) {
      return xaXaoArwCo([nth(1n, fr), val], rem);
    } else if (al_equal(k, 6n)) {
      const nd = cons(cons(nth(3n, fr), val), nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        const cl = head(td);
        if (pairp(cl)) {
          return xaXaoArwList(tail(cl), nth(4n, fr), nth(5n, fr), cons([6n, nd, tail(td), head(cl), nth(4n, fr), nth(5n, fr)], rem));
        } else {
          return xaXaoArwCo(xaAppendFast(reverse(nd), td), rem);
        }
      }
    } else if (al_equal(k, 7n)) {
      const nd = cons(cons(nth(3n, fr), val), nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        return xaXaoArwMatchCl(head(td), nd, tail(td), nth(4n, fr), nth(5n, fr), nth(6n, fr), rem);
      }
    } else if (al_equal(k, 8n)) {
      const nd = cons(val, nth(1n, fr));
      const td = nth(2n, fr);
      if ((pairp(td) === null)) {
        return xaXaoArwCo(reverse(nd), rem);
      } else {
        return xaXaoArwMatchCl(head(td), nd, tail(td), nth(3n, fr), nth(4n, fr), nth(5n, fr), rem);
      }
    } else if (al_equal(k, 9n)) {
      return xaXaoArwList(nth(4n, fr), nth(6n, fr), nth(7n, fr), cons([7n, nth(1n, fr), nth(2n, fr), [nth(3n, fr), val], nth(5n, fr), nth(6n, fr), nth(7n, fr)], rem));
    } else if (al_equal(k, 10n)) {
      return xaXaoArwList(nth(3n, fr), nth(4n, fr), nth(5n, fr), cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem));
    } else if (al_equal(k, 11n)) {
      return xaXaoArwCase(nth(2n, fr), nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), val]], rem));
    } else if (al_equal(k, 12n)) {
      const cls = nth(2n, fr);
      if (pairp(cls)) {
        return xaXaoArwMatchCl(head(cls), null, tail(cls), null, nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), val]], rem));
      } else {
        return xaXaoArwCo([nth(1n, fr), val], rem);
      }
    } else {
      return xaXaoArwCo(xaXaoAppendDotted(nth(1n, fr), val), rem);
    }
  }
}

/** Prepend a proper list prefix onto an arbitrary (possibly dotted) tail. */
export function xaXaoAppendDotted(xs: unknown, tl: unknown): unknown {
  return xaXaoRevDotted(reverse(xs), tl);
}

/** Tail-recursive helper reversing a prefix onto a possibly improper tail. */
export function xaXaoRevDotted(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaXaoRevDotted(tail(rxs), cons(head(rxs), acc));
  }
}

/** Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope. */
export function xaXaoArwExprs(exprs: unknown, rmap: unknown, lex: unknown, acc: unknown): unknown {
  if ((exprs === null)) {
    return reverse(acc);
  } else {
    return xaXaoArwExprs(tail(exprs), rmap, lex, cons(xaXaoArwEv(head(exprs), rmap, lex, null), acc));
  }
}

/** Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails. */
export function xaXaoArwParamsLoop(ps: unknown, rmap: unknown, lex: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    if ((ps === null)) {
      return reverse(acc);
    } else {
      return xaXaoAppendDotted(reverse(acc), ps);
    }
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      const np = [head(p), nth(1n, p), xaXaoArwEv(nth(2n, p), rmap, lex, null)];
      return xaXaoArwParamsLoop(tail(ps), rmap, lex, cons(np, acc));
    } else {
      return xaXaoArwParamsLoop(tail(ps), rmap, lex, cons(p, acc));
    }
  }
}

/** Alpha-rename a return-type refinement predicate (with `result` shadowed). */
export function xaXaoArwRet(rt: unknown, rmap: unknown, lex: unknown): unknown {
  if (al_truthy(xaUmacRetRefP(rt))) {
    return [head(rt), xaXaoArwEv(nth(1n, rt), rmap, xaAvlPut("result", true, lex), null)];
  } else {
    return rt;
  }
}

/** Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body. */
export function xaXaoArwDefForm(f: unknown, rmap: unknown): unknown {
  if ((rmap === null)) {
    return f;
  } else {
    const hdr = nth(1n, f);
    const fn = xaDefHdrName(hdr);
    const nm = stringDowncase(String(fn));
    const hit = xaAvlGet(nm, rmap);
    const outHd = ((hit === null) ? head(f) : sym("def"));
    const outHdr = ((hit === null) ? hdr : (pairp(hdr) ? cons(tail(hit), tail(hdr)) : tail(hit)));
    const ps = nth(2n, f);
    const lex = xaUmacBindPsAvl(ps, null);
    const nps = xaXaoArwParamsLoop(ps, rmap, lex, null);
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const nret = (al_truthy(head(sig)) ? xaXaoArwRet(nth(1n, sig), rmap, lex) : null);
    const nbody = xaXaoArwExprs(nth(4n, sig), rmap, lex, null);
    const withcap = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), nbody) : nbody);
    const nrest = (al_truthy(head(sig)) ? cons(sym("->"), cons(nret, withcap)) : withcap);
    return cons(outHd, cons(outHdr, cons(nps, nrest)));
  }
}

/** Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies. */
export function xaXaoArwMacForm(mf: unknown, rmap: unknown): unknown {
  if ((rmap === null)) {
    return mf;
  } else {
    const ps = nth(2n, mf);
    const lex = xaUmacBindPsAvl(ps, null);
    const nbody = xaXaoArwExprs(tail(tail(tail(mf))), rmap, lex, null);
    return cons(sym("defmacro"), cons(nth(1n, mf), cons(ps, nbody)));
  }
}

/** Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`). */
export function xaXaoMacExportedP(mf: unknown, modExps: unknown): unknown {
  const mnm = stringDowncase(String(nth(1n, mf)));
  const sl = stringFind(mnm, "/", 0n);
  if ((sl < 0n)) {
    return true;
  } else {
    return al_bool((!(xaAvlGet(mnm, modExps) === null)));
  }
}

/** Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units. */
export function xaXaoCollectPubRmap(forms: unknown, uid: unknown, rmap: unknown): unknown {
  if ((pairp(forms) === null)) {
    return rmap;
  } else {
    const f = head(forms);
    const fn = (
      (pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && (xaListLen(f) >= 4n))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    if ((!(fn === null))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "def") || al_equal(hn, "defun"))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        const nm = stringDowncase(String(fn));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoCollectPubRmap(tail(forms), uid, rmap);
        } else {
          const mangled = stringToSymbol(("__xam_p" + (String(uid) + ("_" + nm))));
          return xaXaoCollectPubRmap(tail(forms), uid, xaAvlPut(nm, mangled, rmap));
        }
      } else {
        return xaXaoCollectPubRmap(tail(forms), uid, rmap);
      }
    } else {
      return xaXaoCollectPubRmap(tail(forms), uid, rmap);
    }
  }
}

/** Copy entries for `ks` from one AVL map into another. */
export function xaXaoMergeAvlKeys(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    const k = head(ks);
    const hit = xaAvlGet(k, src);
    return xaXaoMergeAvlKeys(tail(ks), src, ((hit === null) ? dst : xaAvlPut(k, tail(hit), dst)));
  }
}

/** Overlay a unit's private mangling map on top of the shared public mangling map. */
export function xaXaoMergeAvl(over: unknown, base: unknown): unknown {
  if ((over === null)) {
    return base;
  } else {
    return xaXaoMergeAvlKeys(xaAvlKeysStk([over], null), over, base);
  }
}

/** Partition a unit's forms into module-private macros, exported macros, and non-macro forms. */
export function xaXaoSplitUnitMacs(forms: unknown, modExps: unknown, privMacs: unknown, expMacs: unknown, otherForms: unknown): unknown {
  if ((forms === null)) {
    return [reverse(privMacs), reverse(expMacs), reverse(otherForms)];
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) &&
      al_truthy(xaProperListP(f)) &&
      (xaListLen(f) >= 4n) &&
      symbolp(nth(1n, f)))) {
      if (al_truthy(xaXaoMacExportedP(f, modExps))) {
        return xaXaoSplitUnitMacs(tail(forms), modExps, privMacs, cons(f, expMacs), otherForms);
      } else {
        return xaXaoSplitUnitMacs(tail(forms), modExps, cons(f, privMacs), expMacs, otherForms);
      }
    } else {
      return xaXaoSplitUnitMacs(tail(forms), modExps, privMacs, expMacs, cons(f, otherForms));
    }
  }
}

/** Filter a form list down to `defmacro` forms whose names appear in `mset`. */
export function xaXaoPickMsetMacs(forms: unknown, mset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((al_truthy(xaUmacFormIsDefmacroP(f)) &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(xaAvlGet(stringDowncase(String(nth(1n, f))), mset) === null)))) {
      return xaXaoPickMsetMacs(tail(forms), mset, cons(f, acc));
    } else {
      return xaXaoPickMsetMacs(tail(forms), mset, acc);
    }
  }
}

/** Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active. */
/** @caps !jit */
export function xaXaoRunBaseWaves(forms: unknown, baseMset: unknown, startId: unknown, passNum: unknown, allowPre: unknown, left: unknown): unknown {
  const actMacs = xaXaoPickMsetMacs(forms, baseMset, null);
  if ((actMacs === null)) {
    return cons(true, forms);
  } else if ((passNum >= 16n)) {
    return cons(null, "Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const col = xaUmacCollectMacros(actMacs, null, null);
    const allMset = head(col);
    const macs = tail(col);
    const hm = xaUmacIndexHelpersIn(forms, null, null, allowPre);
    const sp = xaUmacSplitReady(macs, allMset, head(hm), tail(hm), null, null, cons(null, null), null);
    const ready = nth(0n, sp);
    const helpers = nth(2n, sp);
    if ((ready === null)) {
      return cons(
        null,
        "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
      );
    } else {
      const _xchk1 = xaUmacChkNoXamIn(ready, allowPre);
      const _xchk2 = xaUmacChkNoXamIn(helpers, allowPre);
      const macFns = xaUmacCompileReady(ready, 0n, null, null, null, null);
      const walker = xaStdParseLisp(xaUmacWalkerSrc());
      const bundle = xaAppendFast(helpers, xaAppendFast(macFns, walker));
      const rset = xaUmacReadySet(ready, null);
      const part = xaUmacPartition(forms, rset, 0n, null, null);
      const smgs = xaUmacMgUniqLoop([forms], null, null);
      const bres = xaUmacExecBatches(bundle, tail(part), startId, 0n, null, true, 512n, left, rset, smgs);
      if ((head(bres) === null)) {
        return bres;
      } else {
        const bo = tail(bres);
        const nforms = xaUmacSpliceSkel(head(part), nth(0n, bo), null);
        const nid = nth(1n, bo);
        return xaXaoRunBaseWaves(nforms, baseMset, nid, (passNum + 1n), allowPre, nth(3n, bo));
      }
    }
  }
}

/** Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units. */
/** @caps !jit */
export function xaXaoExpandPrivModMacs(um: unknown, modExps: unknown): unknown {
  const sp = xaXaoSplitUnitMacs(um, modExps, null, null, null);
  const pmacs = nth(0n, sp);
  const emacs = nth(1n, sp);
  const others = nth(2n, sp);
  if ((pmacs === null)) {
    return um;
  } else {
    const pmset = head(xaUmacCollectMacros(pmacs, null, null));
    if ((al_or(xaUmacMentionsAny(emacs, pmset), () => xaUmacMentionsAny(others, pmset)) === null)) {
      return um;
    } else {
      const startId = (xaUmacMaxMgLoop([um], 0n) + 1n);
      const comb = xaAppendFast(pmacs, cons([sym("__xa_xao_unit_sep__")], xaAppendFast(others, emacs)));
      const res = xaXaoRunBaseWaves(comb, pmset, startId, 0n, null, xaUmacTotalFuel());
      if ((head(res) === null)) {
        throw new Error(("Macro expansion error: " + tail(res)));
      } else {
        const newAfter = xaXaoAfterSep(tail(res));
        return xaAppendFast(pmacs, newAfter);
      }
    }
  }
}

/** Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction. */
export function xaXaoIndexUnitHelpers(forms: unknown, uid: unknown, rmap: unknown, hmap: unknown, tmap: unknown, privRaw: unknown, pubRaw: unknown): unknown {
  if ((forms === null)) {
    return [hmap, tmap, cons(privRaw, pubRaw)];
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (xaListLen(f) >= 4n) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        const sig = xaSplitDefunSig(tail(tail(tail(f))));
        if (al_truthy(nth(2n, sig))) {
          return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
        } else {
          const origNm = stringDowncase(String(xaDefHdrName(nth(1n, f))));
          const isPub = (al_equal(hn, "def") || al_equal(hn, "defun"));
          const isModPriv = (al_bool((isPub === null)) && al_bool((stringFind(origNm, "/", 0n) >= 0n)));
          const nf = xaXaoArwDefForm(f, rmap);
          const nfn = xaDefHdrName(nth(1n, nf));
          const nm = stringDowncase(String(nfn));
          const entry = [uid, origNm, nth(2n, f), nfn];
          const pr1 = (
            (al_truthy(isPub) || al_truthy(isModPriv))
              ? privRaw
              : xaAvlPut((String(uid) + (":" + origNm)), entry, privRaw)
          );
          const pu1 = (al_truthy(isPub) ? xaAvlPut(origNm, entry, pubRaw) : pubRaw);
          return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, xaAvlPut(nm, cons(uid, nf), hmap), tmap, pr1, pu1);
        }
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const fields = xaMacStructFieldsInWith(f, null, tpset);
        const tagf = cons(uid, f);
        const h1 = xaAvlPut(("make-" + sn), tagf, xaAvlPut((sn + "-p"), tagf, hmap));
        const h2 = xaUmacAddStructOps(sn, fields, tagf, h1);
        const t1 = xaAvlPut(sn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, h2, t1, privRaw, pubRaw);
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        const tagf = cons(uid, f);
        const h1 = xaAvlPut((tn + "-p"), tagf, hmap);
        const h2 = xaUmacAddDataOps(tail(tail(f)), tagf, h1);
        const t1 = xaAvlPut(tn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, h2, t1, privRaw, pubRaw);
      } else if ((al_equal(hn, "type") &&
        al_equal(xaListLen(f), 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Type error");
        const tn = nth(0n, hinfo);
        const tagf = cons(uid, f);
        const t1 = xaAvlPut(tn, tagf, tmap);
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, t1, privRaw, pubRaw);
      } else {
        return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
      }
    } else {
      return xaXaoIndexUnitHelpers(tail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw);
    }
  }
}

/** Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed. */
export function xaXaoCollectUnitMacs(forms: unknown, uid: unknown, modExps: unknown, rmap: unknown, mset: unknown, macsAcc: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, macsAcc);
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(String(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          if (al_truthy(xaXaoMacExportedP(f, modExps))) {
            const nf = xaXaoArwMacForm(f, rmap);
            return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, xaAvlPut(mnm, true, mset), cons(cons(uid, nf), macsAcc));
          } else {
            return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, mset, macsAcc);
          }
        }
      }
    } else {
      return xaXaoCollectUnitMacs(tail(forms), uid, modExps, rmap, mset, macsAcc);
    }
  }
}

/** Collect global type headers before the macro pass flattens any unit's modules. */
export function xaXaoPrescanTypes(units: unknown, acc: unknown): unknown {
  if ((units === null)) {
    return acc;
  } else {
    return xaXaoPrescanTypes(tail(units), xaModPrescanTypes(head(units), acc));
  }
}

/** Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps. */
/** @caps !jit */
export function xaXaoPass1Units(units: unknown, uid: unknown, pubRmap: unknown, uinfoAcc: unknown, outerTypes: unknown): unknown {
  if ((units === null)) {
    return cons(pubRmap, reverse(uinfoAcc));
  } else {
    const u0 = xaNormVecLits(head(units));
    const _chk1 = xaCheckNoInternalSymsOnly(u0);
    const _chk2 = xaModChkNestedModimp(u0);
    const _chk3 = xaUmacChkNoXamPreOnly(u0);
    const hasm = xaModHasFormsP(u0);
    const modExps = (al_truthy(hasm) ? xaXaoUnitModExports(u0, null) : null);
    const um0 = (al_truthy(hasm) ? xaModEnforcePrivs(xaExpandModulesWithTypes(u0, outerTypes)) : u0);
    const um = (al_truthy(hasm) ? xaXaoExpandPrivModMacs(um0, modExps) : um0);
    const privRmap = xaXaoCollectPrivRmap(um, uid, null);
    const pubRmap1 = xaXaoCollectPubRmap(um, uid, pubRmap);
    return xaXaoPass1Units(tail(units), (uid + 1n), pubRmap1, cons([uid, modExps, um, privRmap], uinfoAcc), outerTypes);
  }
}

/** Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros. */
export function xaXaoPass2Units(uinfos: unknown, pubRmap: unknown, mset: unknown, macsAcc: unknown, hmap: unknown, tmap: unknown, rawPair: unknown, rmapsAcc: unknown): unknown {
  if ((uinfos === null)) {
    return [reverse(macsAcc), hmap, tmap, rawPair, rmapsAcc];
  } else {
    const ui = head(uinfos);
    const uid = nth(0n, ui);
    const modExps = nth(1n, ui);
    const um = nth(2n, ui);
    const privRmap = nth(3n, ui);
    const rmap = xaXaoMergeAvl(privRmap, pubRmap);
    const hr = xaXaoIndexUnitHelpers(um, uid, rmap, hmap, tmap, head(rawPair), tail(rawPair));
    const mr = xaXaoCollectUnitMacs(um, uid, modExps, rmap, mset, macsAcc);
    return xaXaoPass2Units(tail(uinfos), pubRmap, head(mr), tail(mr), nth(0n, hr), nth(1n, hr), nth(2n, hr), xaAvlPut(String(uid), rmap, rmapsAcc));
  }
}

/** Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map. */
export function xaXaoIndexMacMap(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const mnm = stringDowncase(String(nth(1n, mf)));
    return xaXaoIndexMacMap(tail(tmacs), xaAvlPut(mnm, mf, acc));
  }
}

/** Linear membership test checking whether `target` occurs in a list of lowercase symbol strings. */
export function xaXaoSymInListP(target: string, xs: XaCompStrList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xaXaoSymInListP(target, tail(xs));
  }
}

/** Filter symbols down to ADT constructors registered in the unit-tagged helper map. */
export function xaXaoFilterTaggedDataSyms(syms: unknown, hmap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const nm = head(syms);
    const hit = xaAvlGet(nm, hmap);
    if (((!(hit === null)) &&
      pairp(tail(hit)) &&
      pairp(tail(tail(hit))) &&
      symbolp(head(tail(tail(hit)))) &&
      al_equal(stringDowncase(String(head(tail(tail(hit))))), "data"))) {
      return xaXaoFilterTaggedDataSyms(tail(syms), hmap, cons(cons(null, nm), acc));
    } else {
      return xaXaoFilterTaggedDataSyms(tail(syms), hmap, acc);
    }
  }
}

/** Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`). */
export function xaXaoSeedMacSyms(tmacs: unknown, hmap: unknown, tmap: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const body = tail(tail(tail(mf)));
    const mlex = xaUmacBindPsAvl(nth(2n, mf), null);
    const bsyms = xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, null), null);
    const allS = xaUmacAllSymsLoop([body], null);
    const acc0 = xaUmacTagValSyms(bsyms, acc);
    const acc1 = xaXaoFilterTaggedDataSyms(allS, hmap, acc0);
    const acc1b = xaUmacFilterTypeSyms(allS, tmap, acc1);
    const acc2 = (al_truthy(xaXaoSymInListP("defmacro", allS)) ? xaUmacTagValSyms(allS, acc1b) : acc1b);
    return xaXaoSeedMacSyms(tail(tmacs), hmap, tmap, acc2);
  }
}

/** Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form. */
export function xaXaoTaggedExtraSyms(hf: unknown, hmap: unknown): unknown {
  const hhd = stringDowncase(String(head(hf)));
  if ((al_equal(hhd, "struct") || al_equal(hhd, "defstruct"))) {
    return xaUmacStructFieldTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "data")) {
    return xaUmacDataVarTypeSyms(tail(tail(hf)), null);
  } else if (al_equal(hhd, "type")) {
    return xaUmacTagTypeSyms(xaUmacAllSymsLoop([nth(2n, hf)], null), null);
  } else if ((al_equal(hhd, "def") ||
    al_equal(hhd, "defun") ||
    al_equal(hhd, "def-") ||
    al_equal(hhd, "defun-local"))) {
    const sig = xaSplitDefunSig(tail(tail(tail(hf))));
    const hlex = xaUmacBindPsAvl(nth(2n, hf), null);
    const ts1 = xaUmacParamTypeSyms(nth(2n, hf), null);
    const ts2 = (al_truthy(head(sig)) ? xaUmacRetTypeSyms(nth(1n, sig), ts1) : ts1);
    const rstk0 = xaUmacParamRefEvals(nth(2n, hf), hlex, null);
    const rstk = (al_truthy(head(sig)) ? xaUmacRetRefEvals(nth(1n, sig), hlex, rstk0) : rstk0);
    const rsyms = xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, null), ts2);
    const hbody = nth(4n, sig);
    return xaXaoFilterTaggedDataSyms(xaUmacAllSymsLoop([hbody], null), hmap, rsyms);
  } else {
    return null;
  }
}

/** Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros. */
export function xaXaoReachAll(todo: unknown, hmap: unknown, tmap: unknown, mmap: unknown, vseen: unknown, tseen: unknown, mseen: unknown, facc: unknown): unknown {
  if ((todo === null)) {
    return reverse(facc);
  } else {
    const it = head(todo);
    const isTreq = head(it);
    const nm = tail(it);
    const rem = tail(todo);
    if (al_truthy(isTreq)) {
      const tvis = head(tseen);
      const temit = tail(tseen);
      if ((!(xaAvlGet(nm, tvis) === null))) {
        return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc);
      } else {
        const hit = xaAvlGet(nm, tmap);
        if ((hit === null)) {
          return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, cons(xaAvlPut(nm, true, tvis), temit), mseen, facc);
        } else {
          const tagf = tail(hit);
          const uid = head(tagf);
          const hf = tail(tagf);
          const hnm0 = stringDowncase(String((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
          const tkey = (String(uid) + (":" + hnm0));
          const already = al_bool((!(xaAvlGet(tkey, temit) === null)));
          const tseen1 = cons(xaAvlPut(nm, true, tvis), xaAvlPut(tkey, true, temit));
          const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
          const hsyms = (al_truthy(already) ? null : xaXaoTaggedExtraSyms(hf, hmap));
          return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1);
        }
      }
    } else {
      const vvis = head(vseen);
      const vemit = tail(vseen);
      if ((!(xaAvlGet(nm, vvis) === null))) {
        return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc);
      } else {
        const mhit = xaAvlGet(nm, mmap);
        if (((!(mhit === null)) && (xaAvlGet(nm, mseen) === null))) {
          const mf = tail(mhit);
          const msyms = xaUmacTagValSyms(xaUmacAllSymsLoop([tail(tail(tail(mf)))], null), null);
          return xaXaoReachAll(xaRevPrepend(msyms, rem), hmap, tmap, mmap, cons(xaAvlPut(nm, true, vvis), vemit), tseen, xaAvlPut(nm, true, mseen), facc);
        } else {
          const hit = xaAvlGet(nm, hmap);
          if ((hit === null)) {
            return xaXaoReachAll(rem, hmap, tmap, mmap, cons(xaAvlPut(nm, true, vvis), vemit), tseen, mseen, facc);
          } else {
            const tagf = tail(hit);
            const uid = head(tagf);
            const hf = tail(tagf);
            const hhd = stringDowncase(String(head(hf)));
            const isType = (
              al_equal(hhd, "struct") ||
              (al_equal(hhd, "defstruct") || (al_equal(hhd, "data") || al_equal(hhd, "type")))
            );
            const hnm0 = stringDowncase(String((pairp(nth(1n, hf)) ? head(nth(1n, hf)) : nth(1n, hf))));
            const fkey = (String(uid) + (":" + hnm0));
            if (al_truthy(isType)) {
              const tvis = head(tseen);
              const temit = tail(tseen);
              const already = al_bool((!(xaAvlGet(fkey, temit) === null)));
              const vseen1 = cons(xaAvlPut(nm, true, vvis), vemit);
              const tseen1 = cons(tvis, xaAvlPut(fkey, true, temit));
              const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
              const hsyms = (al_truthy(already) ? null : xaXaoTaggedExtraSyms(hf, hmap));
              return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1);
            } else {
              const already = al_bool((!(xaAvlGet(fkey, vemit) === null)));
              const vseen1 = cons(xaAvlPut(nm, true, vvis), xaAvlPut(fkey, true, vemit));
              const facc1 = (al_truthy(already) ? facc : cons(tagf, facc));
              const isDef = (
                al_equal(hhd, "def") ||
                (al_equal(hhd, "defun") || (al_equal(hhd, "def-") || al_equal(hhd, "defun-local")))
              );
              const hbody = (
                (al_truthy(isDef) && (already === null))
                  ? nth(4n, xaSplitDefunSig(tail(tail(tail(hf)))))
                  : null
              );
              const hlex = ((al_truthy(isDef) && (already === null)) ? xaUmacBindPsAvl(nth(2n, hf), null) : null);
              const hsyms0 = (
                al_truthy(already)
                  ? null
                  : xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, null), null), null)
              );
              const hsyms = (al_truthy(already) ? null : xaRevPrepend(xaXaoTaggedExtraSyms(hf, hmap), hsyms0));
              return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1);
            }
          }
        }
      }
    }
  }
}

/** Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units. */
export function xaXaoMacgenSet(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mf = tail(head(tmacs));
    const mnm = stringDowncase(String(nth(1n, mf)));
    const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
    if (al_truthy(xaXaoSymInListP("defmacro", allS))) {
      return xaXaoMacgenSet(tail(tmacs), xaAvlPut(mnm, true, acc));
    } else {
      return xaXaoMacgenSet(tail(tmacs), acc);
    }
  }
}

/** Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested. */
export function xaXaoPickTopCalls(forms: unknown, mgset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(xaAvlGet(stringDowncase(String(head(f))), mgset) === null)))) {
      return xaXaoPickTopCalls(tail(forms), mgset, cons(f, acc));
    } else {
      return xaXaoPickTopCalls(tail(forms), mgset, acc);
    }
  }
}

/** Strip leading unit-id tags from `(uid . form)` pairs. */
export function xaXaoStripTags(tforms: unknown, acc: unknown): unknown {
  if ((tforms === null)) {
    return reverse(acc);
  } else {
    return xaXaoStripTags(tail(tforms), cons(tail(head(tforms)), acc));
  }
}

/** Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit. */
export function xaXaoPickGenMacs(forms: unknown, uid: unknown, modExps: unknown, rmap: unknown, mset: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(mset, acc);
  } else {
    const f = head(forms);
    if (al_truthy(xaUmacFormIsDefmacroP(f))) {
      if (((xaProperListP(f) === null) || (xaListLen(f) < 4n) || (symbolp(nth(1n, f)) === null))) {
        throw new Error("Malformed defmacro: expected (defmacro name (params...) body...)");
      } else {
        const mnm = stringDowncase(String(nth(1n, f)));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaUmacReservedP(mnm))) {
          throw new Error(("Cannot define defmacro with reserved name: " + mnm));
        } else if ((!(xaAvlGet(mnm, mset) === null))) {
          throw new Error(("Duplicate defmacro: " + mnm));
        } else if ((pairp(tail(body)) && al_truthy(xaUmacCapSpecP(head(body))))) {
          throw new Error(("defmacro must be pure; capability annotations are not allowed on " + mnm));
        } else {
          const _pchk = xaUmacParseParamsLoop(nth(2n, f), null, null, mnm);
          if (al_truthy(xaXaoMacExportedP(f, modExps))) {
            const nf = xaXaoArwMacForm(f, rmap);
            return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, xaAvlPut(mnm, true, mset), cons(cons(uid, nf), acc));
          } else {
            return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, mset, acc);
          }
        }
      }
    } else {
      return xaXaoPickGenMacs(tail(forms), uid, modExps, rmap, mset, acc);
    }
  }
}

/** Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s. */
/** @caps !jit */
export function xaXaoHarvestMacgenUnits(uinfos: unknown, mgset: unknown, baseForms: unknown, baseMset: unknown, rmaps: unknown, mset: unknown, acc: unknown): unknown {
  if ((uinfos === null)) {
    return acc;
  } else {
    const ui = head(uinfos);
    const uid = nth(0n, ui);
    const modExps = nth(1n, ui);
    const uforms = nth(2n, ui);
    const calls = xaXaoPickTopCalls(uforms, mgset, null);
    if ((calls === null)) {
      return xaXaoHarvestMacgenUnits(tail(uinfos), mgset, baseForms, baseMset, rmaps, mset, acc);
    } else {
      const startId = (xaUmacMaxMgLoop([baseForms, calls], 0n) + 1n);
      const combined = xaAppendFast(baseForms, cons([sym("__xa_xao_unit_sep__")], calls));
      const res = xaXaoRunBaseWaves(combined, baseMset, startId, 0n, true, xaUmacTotalFuel());
      if ((head(res) === null)) {
        throw new Error(("Macro expansion error: " + tail(res)));
      } else {
        const out = xaXaoAfterSep(tail(res));
        const rhit = xaAvlGet(String(uid), rmaps);
        const urmap = ((rhit === null) ? null : tail(rhit));
        const pk = xaXaoPickGenMacs(out, uid, modExps, urmap, mset, acc);
        return xaXaoHarvestMacgenUnits(tail(uinfos), mgset, baseForms, baseMset, rmaps, head(pk), tail(pk));
      }
    }
  }
}

/** Strip type/refinement wrappers from a parameter list to build forwarding alias definitions. */
export function xaXaoParamNamesOnly(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaXaoParamNamesOnly(tail(ps), cons((pairp(p) ? head(p) : p), acc));
  }
}

/** Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros. */
export function xaXaoCollectMgPubSyms(syms: unknown, pubRaw: unknown, seen: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((syms === null)) {
    return [seen, extraTodo, aliases];
  } else {
    const nm = head(syms);
    if ((!(xaAvlGet(nm, seen) === null))) {
      return xaXaoCollectMgPubSyms(tail(syms), pubRaw, seen, extraTodo, aliases);
    } else {
      const hit = xaAvlGet(nm, pubRaw);
      if ((hit === null)) {
        return xaXaoCollectMgPubSyms(tail(syms), pubRaw, seen, extraTodo, aliases);
      } else {
        const info = tail(hit);
        const huid = nth(0n, info);
        const onm = nth(1n, info);
        const ps = xaXaoParamNamesOnly(nth(2n, info), null);
        const msym = nth(3n, info);
        const fdef = [sym("def"), stringToSymbol(onm), ps, cons(msym, ps)];
        const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
        return xaXaoCollectMgPubSyms(tail(syms), pubRaw, xaAvlPut(nm, true, seen), cons(cons(null, stringDowncase(String(msym))), extraTodo), cons(aitem, aliases));
      }
    }
  }
}

/** Collect public helper forwarding aliases across all macro-generating macros. */
export function xaXaoCollectMgPub(tmacs: unknown, mgset: unknown, pubRaw: unknown, seen: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((tmacs === null)) {
    return [seen, extraTodo, aliases];
  } else {
    const tm = head(tmacs);
    const mf = tail(tm);
    const mnm = stringDowncase(String(nth(1n, mf)));
    if ((xaAvlGet(mnm, mgset) === null)) {
      return xaXaoCollectMgPub(tail(tmacs), mgset, pubRaw, seen, extraTodo, aliases);
    } else {
      const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
      const r = xaXaoCollectMgPubSyms(allS, pubRaw, seen, extraTodo, aliases);
      return xaXaoCollectMgPub(tail(tmacs), mgset, pubRaw, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/** Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros. */
export function xaXaoCollectMgPrivSyms(syms: unknown, muid: unknown, privRaw: unknown, pubRaw: unknown, seen: unknown, privOwners: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((syms === null)) {
    return [seen, privOwners, extraTodo, aliases];
  } else {
    const nm = head(syms);
    const phit = xaAvlGet((String(muid) + (":" + nm)), privRaw);
    if (((phit === null) || (!(xaAvlGet(nm, pubRaw) === null)))) {
      return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
    } else {
      const info = tail(phit);
      const huid = nth(0n, info);
      const ohit = xaAvlGet(nm, privOwners);
      if (((!(ohit === null)) && (!(al_equal(tail(ohit), huid))))) {
        throw new Error(("Ambiguous cross-unit private macro-generator helper: " + nm));
      } else if ((!(xaAvlGet(nm, seen) === null))) {
        return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
      } else {
        const onm = nth(1n, info);
        const ps = xaXaoParamNamesOnly(nth(2n, info), null);
        const msym = nth(3n, info);
        const fdef = [sym("def"), stringToSymbol(onm), ps, cons(msym, ps)];
        const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
        return xaXaoCollectMgPrivSyms(tail(syms), muid, privRaw, pubRaw, xaAvlPut(nm, true, seen), xaAvlPut(nm, huid, privOwners), cons(cons(null, stringDowncase(String(msym))), extraTodo), cons(aitem, aliases));
      }
    }
  }
}

/** Collect private helper forwarding aliases across all macro-generating macros. */
export function xaXaoCollectMgPriv(tmacs: unknown, mgset: unknown, privRaw: unknown, pubRaw: unknown, seen: unknown, privOwners: unknown, extraTodo: unknown, aliases: unknown): unknown {
  if ((tmacs === null)) {
    return cons(extraTodo, reverse(aliases));
  } else {
    const tm = head(tmacs);
    const muid = head(tm);
    const mf = tail(tm);
    const mnm = stringDowncase(String(nth(1n, mf)));
    if ((xaAvlGet(mnm, mgset) === null)) {
      return xaXaoCollectMgPriv(tail(tmacs), mgset, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
    } else {
      const allS = xaUmacAllSymsLoop([tail(tail(tail(mf)))], null);
      const r = xaXaoCollectMgPrivSyms(allS, muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases);
      return xaXaoCollectMgPriv(tail(tmacs), mgset, privRaw, pubRaw, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
    }
  }
}

/** Collect both public and private forwarding aliases needed by macro-generating macros. */
export function xaXaoCollectMgAliases(tmacs: unknown, mgset: unknown, privRaw: unknown, pubRaw: unknown): unknown {
  const pr = xaXaoCollectMgPub(tmacs, mgset, pubRaw, null, null, null);
  return xaXaoCollectMgPriv(tmacs, mgset, privRaw, pubRaw, nth(0n, pr), null, nth(1n, pr), nth(2n, pr));
}

/** Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering. */
export function xaXaoWrapPreItems(tforms: unknown, acc: unknown): unknown {
  if ((tforms === null)) {
    return reverse(acc);
  } else {
    const it = head(tforms);
    return xaXaoWrapPreItems(tail(tforms), cons([sym("xao-pre-item"), head(it), tail(it)], acc));
  }
}

/** Build an AVL set of lowercase macro names from unit-tagged macro records. */
export function xaXaoMacNamesSet(tmacs: unknown, acc: unknown): unknown {
  if ((tmacs === null)) {
    return acc;
  } else {
    const mnm = stringDowncase(String(nth(1n, tail(head(tmacs)))));
    return xaXaoMacNamesSet(tail(tmacs), xaAvlPut(mnm, true, acc));
  }
}

/** Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol. */
export function xaXaoMangledOrigName(s: unknown): unknown {
  const low = stringDowncase(s);
  const n = al_len(low);
  if (al_truthy(xaUmacXamPreP(low))) {
    const us = stringFind(low, "_", 7n);
    if (((us > 7n) && ((us + 1n) < n))) {
      return al_sub(low, (us + 1n), n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units. */
export function xaXaoCollectPubAliases(helpers: unknown, pubRaw: unknown, seen: unknown, acc: unknown): unknown {
  if ((helpers === null)) {
    return cons(seen, reverse(acc));
  } else {
    const it = head(helpers);
    const hf = tail(it);
    if (al_truthy(xaXaoIsMangledHelperP(hf))) {
      const onm = xaXaoMangledOrigName(String(xaDefHdrName(nth(1n, hf))));
      if (((onm === null) || (!(xaAvlGet(onm, seen) === null)))) {
        return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
      } else {
        const hit = xaAvlGet(onm, pubRaw);
        if (((hit === null) || (!(al_equal(nth(0n, tail(hit)), head(it)))))) {
          return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
        } else {
          const info = tail(hit);
          const huid = nth(0n, info);
          const ps = xaXaoParamNamesOnly(nth(2n, info), null);
          const msym = nth(3n, info);
          const fdef = [sym("def"), stringToSymbol(onm), ps, cons(msym, ps)];
          const aitem = [sym("xao-pre-alias"), huid, onm, fdef];
          return xaXaoCollectPubAliases(tail(helpers), pubRaw, xaAvlPut(onm, true, seen), cons(aitem, acc));
        }
      }
    } else {
      return xaXaoCollectPubAliases(tail(helpers), pubRaw, seen, acc);
    }
  }
}

/** Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object. */
export function xaXaoPreTypeEntries(keys: unknown, types: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return reverse(acc);
  } else {
    const key = head(keys);
    return xaXaoPreTypeEntries(tail(keys), types, cons([key, tail(xaAvlGet(key, types))], acc));
  }
}

/** Include the header lookup in the prelude so its consumer uses the same struct field syntax as prelude extraction. */
/** @caps !jit */
export function xaXaoMacroPrelude(units: unknown): unknown {
  const outerTypes = xaXaoPrescanTypes(units, null);
  const items = xaXaoMacroPreludeWithTypes(units, outerTypes);
  if ((al_truthy(items) && al_truthy(outerTypes))) {
    return cons(
      [sym("xao-pre-types"), xaXaoPreTypeEntries(xaAvlKeysStk([outerTypes], null), outerTypes, null)],
      items
    );
  } else {
    return items;
  }
}

/** Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds. */
/** @caps !jit */
export function xaXaoMacroPreludeWithTypes(units: unknown, outerTypes: unknown): unknown {
  const p1 = xaXaoPass1Units(units, 0n, null, null, outerTypes);
  const pubRmap = head(p1);
  const uinfos = tail(p1);
  const p2 = xaXaoPass2Units(uinfos, pubRmap, null, null, null, null, cons(null, null), null);
  const tmacs0 = nth(0n, p2);
  const hmap = nth(1n, p2);
  const tmap = nth(2n, p2);
  const rawPair = nth(3n, p2);
  const privRaw = head(rawPair);
  const pubRaw = tail(rawPair);
  const rmaps = nth(4n, p2);
  if ((tmacs0 === null)) {
    return null;
  } else {
    const mmap0 = xaXaoIndexMacMap(tmacs0, null);
    const todo0 = xaXaoSeedMacSyms(tmacs0, hmap, tmap, null);
    const helpers0 = xaXaoReachAll(todo0, hmap, tmap, mmap0, cons(null, null), cons(null, null), null, null);
    const mgset = xaXaoMacgenSet(tmacs0, null);
    if ((mgset === null)) {
      const pal = xaXaoCollectPubAliases(helpers0, pubRaw, null, null);
      const items = xaXaoWrapPreItems(xaAppendFast(helpers0, tmacs0), null);
      return xaAppendFast(items, tail(pal));
    } else {
      const alr = xaXaoCollectMgAliases(tmacs0, mgset, privRaw, pubRaw);
      const alTodo = head(alr);
      const mgAliases = tail(alr);
      const baseForms = xaAppendFast(xaXaoStripTags(helpers0, null), xaXaoStripTags(tmacs0, null));
      const mset0 = xaXaoMacNamesSet(tmacs0, null);
      const extraTmacs = xaXaoHarvestMacgenUnits(uinfos, mgset, baseForms, mset0, rmaps, mset0, null);
      const tmacs1 = ((extraTmacs === null) ? tmacs0 : xaAppendFast(tmacs0, reverse(extraTmacs)));
      const mmap1 = xaXaoIndexMacMap(tmacs1, null);
      const todo1 = xaRevPrepend(alTodo, xaXaoSeedMacSyms(tmacs1, hmap, tmap, null));
      const helpers1 = xaXaoReachAll(todo1, hmap, tmap, mmap1, cons(null, null), cons(null, null), null, null);
      const mgSeen = xaXaoAliasNamesSet(mgAliases, null);
      const pal = xaXaoCollectPubAliases(helpers1, pubRaw, mgSeen, null);
      const items = xaXaoWrapPreItems(xaAppendFast(helpers1, tmacs1), null);
      return xaAppendFast(items, xaAppendFast(mgAliases, tail(pal)));
    }
  }
}

/** Validate that every entry in `srcs` is a string and count the list length before parallel parsing. */
export function xaXaoCheckUnitSrcs(srcs: unknown, n: unknown): unknown {
  if ((srcs === null)) {
    return n;
  } else if ((pairp(srcs) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else if ((stringp(head(srcs)) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else {
    return xaXaoCheckUnitSrcs(tail(srcs), al_wrap((n + 1n)));
  }
}

/** Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200. */
export function xaXaoParseUnitWorker(s: unknown): unknown {
  const parsed = xaStdParseLisp(s);
  if (al_truthy(xaAstExceedsDepthP(parsed, 200n))) {
    return sym("__xa_deep_unit");
  } else {
    return parsed;
  }
}

/** Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread. */
export function xaXaoVecToListRev(v: unknown, srcv: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const it = al_at(v, i);
    const val = (al_eq(it, sym("__xa_deep_unit")) ? xaStdParseLisp(al_at(srcv, i)) : it);
    return xaXaoVecToListRev(v, srcv, al_wrap((i - 1n)), cons(val, acc));
  }
}

/** Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units. */
export function xaXaoParseUnitSrcs(srcs: unknown, acc: unknown): unknown {
  if (((acc === null) && pairp(srcs))) {
    const n = xaXaoCheckUnitSrcs(srcs, 0n);
    if ((n >= 4n)) {
      const srcv = xaAirListToVec(srcs);
      const pv = pmapVec(xaXaoParseUnitWorker, srcv);
      return xaXaoVecToListRev(pv, srcv, al_wrap((al_len(pv) - 1n)), null);
    } else {
      return xaXaoParseUnitSrcsSeq(srcs, null);
    }
  } else {
    return xaXaoParseUnitSrcsSeq(srcs, acc);
  }
}

/** Sequential fallback parsing unit source strings into S-expression lists. */
export function xaXaoParseUnitSrcsSeq(srcs: unknown, acc: unknown): unknown {
  if ((srcs === null)) {
    return reverse(acc);
  } else if ((pairp(srcs) === null)) {
    throw new Error("Malformed XAO unit source entry");
  } else {
    const s = head(srcs);
    if ((stringp(s) === null)) {
      throw new Error("Malformed XAO unit source entry");
    } else {
      return xaXaoParseUnitSrcsSeq(tail(srcs), cons(xaStdParseLisp(s), acc));
    }
  }
}

/** Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings. */
/** @caps !jit */
export function xaXaoMacroPreludeSrcs(unitSrcs: unknown): unknown {
  return xaXaoMacroPrelude(xaXaoParseUnitSrcs(unitSrcs, null));
}

/** Build an AVL set of original function names covered by a list of `xao-pre-alias` items. */
export function xaXaoAliasNamesSet(aliases: unknown, acc: unknown): unknown {
  if ((aliases === null)) {
    return acc;
  } else {
    return xaXaoAliasNamesSet(tail(aliases), xaAvlPut(nth(2n, head(aliases)), true, acc));
  }
}

/** Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`. */
export function xaXaoAfterSep(forms: unknown): unknown {
  if ((forms === null)) {
    throw new Error("Internal error: XAO macro unit separator missing");
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "__xa_xao_unit_sep__"))) {
      return tail(forms);
    } else {
      return xaXaoAfterSep(tail(forms));
    }
  }
}

/** Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases. */
export function xaXaoUnitFnNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xaProperListP(f)) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (!(xaDefHdrName(nth(1n, f)) === null)))) {
        return xaXaoUnitFnNames(tail(forms), xaAvlPut(stringDowncase(String(xaDefHdrName(nth(1n, f)))), true, acc));
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Struct error");
        const sn = nth(0n, hinfo);
        const tpset = xaStrListToAvl(nth(2n, hinfo), null);
        const fields = xaMacStructFieldsInWith(f, null, tpset);
        const __th_1 = xaAvlPut(("make-" + sn), true, xaAvlPut((sn + "-p"), true, acc));
        const __th_2 = xaUmacAddStructOps(sn, fields, true, __th_1);
        return xaXaoUnitFnNames(tail(forms), __th_2);
      } else if ((al_equal(hn, "data") &&
        (xaListLen(f) >= 3n) &&
        (symbolp(nth(1n, f)) || (pairp(nth(1n, f)) && symbolp(head(nth(1n, f))))))) {
        const hinfo = xaParseTypeHdr(nth(1n, f), "Data error");
        const tn = nth(0n, hinfo);
        const __th_1 = acc;
        const __th_2 = xaAvlPut((tn + "-p"), true, __th_1);
        const __th_3 = xaUmacAddDataOps(tail(tail(f)), true, __th_2);
        return xaXaoUnitFnNames(tail(forms), __th_3);
      } else {
        return xaXaoUnitFnNames(tail(forms), acc);
      }
    } else {
      return xaXaoUnitFnNames(tail(forms), acc);
    }
  }
}

/** Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition. */
export function xaXaoIsMangledHelperP(f: unknown): unknown {
  const fn = (
    (pairp(f) &&
      symbolp(head(f)) &&
      pairp(tail(f)) &&
      al_equal(stringDowncase(String(head(f))), "def"))
      ? xaDefHdrName(nth(1n, f))
      : null
  );
  return ((!(fn === null)) ? xaUmacXamPreP(String(fn)) : null);
}

/** Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases. */
export function xaXaoExtractOtherPrelude(pitems: unknown, uidStr: unknown, ufnNames: unknown, acc: unknown): unknown {
  if ((pitems === null)) {
    return reverse(acc);
  } else {
    const it = head(pitems);
    if ((pairp(it) && al_truthy(xaProperListP(it)) && symbolp(head(it)))) {
      const tag = stringDowncase(String(head(it)));
      if ((al_equal(tag, "xao-pre-item") && al_equal(xaListLen(it), 3n))) {
        const form = nth(2n, it);
        if ((al_equal(String(nth(1n, it)), uidStr) && (xaXaoIsMangledHelperP(form) === null))) {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, acc);
        } else {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, cons(form, acc));
        }
      } else if ((al_equal(tag, "xao-pre-alias") && al_equal(xaListLen(it), 4n))) {
        if ((al_equal(String(nth(1n, it)), uidStr) ||
          (!(xaAvlGet(stringDowncase(String(nth(2n, it))), ufnNames) === null)))) {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, acc);
        } else {
          return xaXaoExtractOtherPrelude(tail(pitems), uidStr, ufnNames, cons(nth(3n, it), acc));
        }
      } else {
        throw new Error("Malformed XAO macro prelude item");
      }
    } else {
      throw new Error("Malformed XAO macro prelude item");
    }
  }
}

/** Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation. */
export function xaXaoReadPreTypes(entries: unknown, acc: unknown): unknown {
  if ((entries === null)) {
    return acc;
  } else if ((!pairp(entries))) {
    throw new Error("Malformed XAO macro prelude type headers");
  } else {
    const e = head(entries);
    if ((pairp(e) &&
      stringp(head(e)) &&
      pairp(tail(e)) &&
      (tail(tail(e)) === null) &&
      numberp(nth(1n, e)) &&
      al_truthy(xaFixnumFits(nth(1n, e))) &&
      (nth(1n, e) >= 0n))) {
      return xaXaoReadPreTypes(tail(entries), xaAvlPut(stringDowncase(head(e)), nth(1n, e), acc));
    } else {
      throw new Error("Malformed XAO macro prelude type header");
    }
  }
}

/** Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers. */
/** @caps !jit */
export function xaXaoExpandUnit(unitForms: unknown, preludeItems: unknown, unitIdxStr: unknown): unknown {
  const uforms = xaNormVecLits(unitForms);
  const prelude = xaNormVecLits(preludeItems);
  const _chk1 = xaCheckNoInternalSymsOnly(uforms);
  const _chk2 = xaCheckNoInternalSymsOnly(prelude);
  const hasTypes = (
    pairp(prelude) &&
    (pairp(head(prelude)) && al_equal(head(head(prelude)), sym("xao-pre-types")))
  );
  const _thdr = (
    (al_truthy(hasTypes) && (!(pairp(tail(head(prelude))) && (tail(tail(head(prelude))) === null))))
      ? (() => { throw new Error("Malformed XAO macro prelude type headers"); })()
      : true
  );
  const outerTypes = (al_truthy(hasTypes) ? xaXaoReadPreTypes(nth(1n, head(prelude)), null) : null);
  const pitems = (al_truthy(hasTypes) ? tail(prelude) : prelude);
  const _chk3 = xaUmacChkNoXamPreOnly(uforms);
  const _chk3b = xaUmacChkNoXamDefs(uforms);
  const _chk3p = xaUmacChkNoXamIn(pitems, true);
  const _nchk = xaModChkNestedModimp(uforms);
  const hasm = xaModHasFormsP(uforms);
  const umforms = (al_truthy(hasm) ? xaExpandModulesWithTypes(uforms, outerTypes) : uforms);
  const umchk = (al_truthy(hasm) ? xaModEnforcePrivs(umforms) : umforms);
  const ufnNames = xaXaoUnitFnNames(umchk, null);
  const otherP = xaXaoExtractOtherPrelude(pitems, unitIdxStr, ufnNames, null);
  const pcol = xaUmacCollectMacros(otherP, null, null);
  const pmset = head(pcol);
  if (((xaUmacHasDefmacroP(uforms) === null) &&
    (hasm === null) &&
    (xaUmacMentionsAny(uforms, pmset) === null))) {
    return uforms;
  } else {
    const _clash0 = xaUmacChkFnMacroClash(umforms, xaUmacTopMacroNames(umforms, null));
    const startId = (xaUmacMaxMgLoop([otherP, umforms], 0n) + 1n);
    const combined = xaAppendFast(otherP, cons([sym("__xa_xao_unit_sep__")], umforms));
    const res = xaUmacRunPassH(combined, startId, 0n, true, null, xaUmacTotalFuel());
    if ((head(res) === null)) {
      throw new Error(("Macro expansion error: " + tail(res)));
    } else {
      const uout0 = xaXaoAfterSep(head(tail(res)));
      const hset = tail(tail(res));
      const uout1 = (al_truthy(hasm) ? xaModEnforcePrivs(xaMhStrip(uout0)) : uout0);
      const _chk4 = xaCheckNoInternalOps(uout1);
      return xaUmacPruneDeadHelpers(uout1, hset);
    }
  }
}

/** Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string. */
export function xaAirDrvJoinErrs(errs: unknown, acc: unknown): unknown {
  if ((errs === null)) {
    return acc;
  } else if (pairp(errs)) {
    const hd = head(errs);
    const s = (stringp(hd) ? hd : String(hd));
    const nxt = (al_equal(acc, "") ? s : xaCat3(acc, "; ", s));
    return xaAirDrvJoinErrs(tail(errs), nxt);
  } else {
    const s = (stringp(errs) ? errs : String(errs));
    if (al_equal(acc, "")) {
      return s;
    } else {
      return xaCat3(acc, "; ", s);
    }
  }
}

/** Convert a legacy compiler type code (`1` -> `i64`, primitive string -> symbol; skip struct/adt/bool/pvec/future/tup/opt) for AIR def reconstruction. */
export function xaAirTypeCodeToSym(tc: unknown): unknown {
  if (((tc === null) ||
    al_equal(tc, 0n) ||
    al_equal(tc, "bool") ||
    al_equal(tc, "pvec") ||
    al_equal(tc, "future"))) {
    return null;
  } else if (al_equal(tc, 1n)) {
    return sym("i64");
  } else if (stringp(tc)) {
    if ((((al_len(tc) >= 7n) && al_equal(al_sub(tc, 0n, 7n), "struct:")) ||
      ((al_len(tc) >= 4n) && al_equal(al_sub(tc, 0n, 4n), "adt:")) ||
      ((al_len(tc) >= 5n) && al_equal(al_sub(tc, 0n, 4n), "tup:")) ||
      ((al_len(tc) >= 5n) && al_equal(al_sub(tc, 0n, 4n), "opt:")))) {
      return null;
    } else {
      return stringToSymbol(tc);
    }
  } else {
    return null;
  }
}

/** Linear membership test for a string in a capability list. */
export function xaAirInStrListP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaAirInStrListP(s, tail(xs));
  }
}

/** Synthesize an explicit S-expression runtime type-check predicate for a struct, ADT, or `pvec` annotation lowered to AIR. */
export function xaAirStructGuardExpr(varSym: unknown, pt: unknown, cmod: unknown): unknown {
  return xaAirLCmodStructGuardExpr(varSym, pt, cmod);
}

/** Wrap a multi-expression function body list in `(progn ...)` (or return its single expression / `nil`). */
export function xaAirBodyExpr(body: unknown): unknown {
  return xaAirLCmodBodyExpr(body);
}

/** Wrap a function body with an explicit runtime struct/ADT return-type check when lowering to AIR. */
export function xaAirWrapRetGuard(body: unknown, rtype: unknown, cmod: unknown): unknown {
  return xaAirLCmodWrapRetGuard(body, rtype, cmod);
}

/** Pair and reverse parameter names with their declared types for nested guard wrapping. */
export function xaAirRevParamTypes(params: unknown, ptypes: unknown, pacc: unknown, tacc: unknown): unknown {
  return xaAirLCmodRevParamTypes(params, ptypes, pacc, tacc);
}

/** Wrap a function body in nested `(if guard ... (__xa_b_error ...))` checks for struct/ADT parameter annotations in AIR. */
export function xaAirWrapParamGuardsRev(rparams: unknown, rptypes: unknown, body: unknown, cmod: unknown): unknown {
  return xaAirLCmodWrapParamGuardsRev(rparams, rptypes, body, cmod);
}

/** Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`. */
export function xaAirPickTopFn(funs: unknown, idx: unknown): unknown {
  const cand = ((idx === 0n) ? "__air_top_init" : ("__air_top_init_" + String(idx)));
  if ((xaSbGet(cand, funs) === null)) {
    return cand;
  } else {
    return xaAirPickTopFn(funs, al_wrap((idx + 1n)));
  }
}

/**
 * Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
 * and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
 */
export function xaAirPickTopFnPfx(funs: unknown, extMap: unknown, pfx: unknown, idx: unknown): unknown {
  const cand = ((idx === 0n) ? pfx : (pfx + ("_" + String(idx))));
  if (((xaSbGet(cand, funs) === null) && ((extMap === null) || (xaSbGet(cand, extMap) === null)))) {
    return cand;
  } else {
    return xaAirPickTopFnPfx(funs, extMap, pfx, al_wrap((idx + 1n)));
  }
}

/** Reattach non-struct/non-ADT type annotations onto parameter names for AIR frontend reconstruction. */
export function xaAirRebuildParams(params: unknown, ptypes: unknown, allowbig: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const p = head(params);
    const pt = (pairp(ptypes) ? head(ptypes) : 0n);
    const tsym = ((al_truthy(allowbig) && al_equal(pt, 1n)) ? null : xaAirTypeCodeToSym(pt));
    const item = ((tsym === null) ? p : [p, tsym]);
    const npt = (pairp(ptypes) ? tail(ptypes) : null);
    return xaAirRebuildParams(tail(params), npt, allowbig, cons(item, acc));
  }
}

/** Format a list of capability names as `!cap` or `(!cap ...)` syntax for AIR def reconstruction. */
export function xaAirCapsToForm(dcaps: unknown, acc: unknown): unknown {
  if ((dcaps === null)) {
    const cs = reverse(acc);
    if ((tail(cs) === null)) {
      return head(cs);
    } else {
      return cs;
    }
  } else {
    return xaAirCapsToForm(tail(dcaps), cons(stringToSymbol(("!" + head(dcaps))), acc));
  }
}

/** Check whether any parameter type in `ptypes` needs a reconstructed struct, ADT, or `pvec` runtime guard. */
export function xaAirHasStructParamP(ptypes: unknown, cmod: unknown): unknown {
  if ((ptypes === null)) {
    return null;
  } else {
    const pt = head(ptypes);
    if ((stringp(pt) && (!(xaAirStructGuardExpr(sym("p"), pt, cmod) === null)))) {
      return true;
    } else {
      return xaAirHasStructParamP(tail(ptypes), cmod);
    }
  }
}

/** Reconstruct a standalone typed, capability-annotated, guard-wrapped, optionally traced `(def ...)` form for AIR lowering. */
export function xaAirReconstructDef(fname: unknown, frec: unknown, cmod: unknown): unknown {
  if (al_equal(fname, "xa-std-lparen")) {
    return [sym("def"), stringToSymbol(fname), null, xaStdLparen()];
  } else if (al_equal(fname, "xa-std-rparen")) {
    return [sym("def"), stringToSymbol(fname), null, xaStdRparen()];
  } else {
    const oparams0 = nth(2n, frec);
    const body0 = nth(3n, frec);
    const obody1 = ((body0 === null) ? [null] : body0);
    const tt = xaCmodTyptbl(cmod);
    const ftypes = ((tt === null) ? null : head(tt));
    const fthit = ((ftypes === null) ? null : xaSbGet(fname, ftypes));
    const ptypes = ((fthit === null) ? null : head(tail(fthit)));
    const rtype = ((fthit === null) ? 0n : tail(tail(fthit)));
    const guardP = al_or(
      xaAirLCmodHasStructParamP(ptypes, cmod),
      () => al_bool((!(xaAirStructGuardExpr(sym("__air_ret"), rtype, cmod) === null)))
    );
    const renameP = (al_truthy(guardP) ? xaAirLCmodAnyReservedParamP(oparams0) : null);
    const params0 = (al_truthy(renameP) ? xaAirLCmodGuardFreshParams(oparams0, 0n, null) : oparams0);
    const body1 = (
      al_truthy(renameP)
        ? [cons(sym("let"), cons(xaTraceParamBnds(oparams0, params0, null), obody1))]
        : obody1
    );
    const body2 = xaAirWrapRetGuard(body1, rtype, cmod);
    const tfn = xaCmodTraceFn(cmod);
    const tracedP = xaTraceMatchesP(tfn, fname);
    const tr = (al_truthy(tracedP) ? xaMaybeTraceFn(fname, params0, body2, cmod) : cons(params0, body2));
    const useParams = head(tr);
    const body3 = tail(tr);
    const body = (
      (xaAirLCmodHasStructParamP(ptypes, cmod) === null)
        ? body3
        : (() => {
          const rp = xaAirRevParamTypes(useParams, ptypes, null, null);
          return xaAirWrapParamGuardsRev(head(rp), tail(rp), body3, cmod);
        })()
    );
    const allowbig = xaBodyIsRawI64CtorP(fname, obody1, cmod);
    const tparams = xaAirRebuildParams(useParams, ptypes, allowbig, null);
    const rsym = ((al_equal(rtype, 1n) && al_truthy(xaBodyIsRawI64RefP(obody1))) ? null : ((al_equal(rtype, 0n) && al_equal(xaCmodDeclaredRetcnt(fname, cmod), 1n)) ? sym("any") : xaAirTypeCodeToSym(rtype)));
    const fncaps = xaCmodFncaps(cmod);
    const chit = ((fncaps === null) ? null : xaSbGet(fname, fncaps));
    const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
    const dcaps0 = ((cspec === null) ? null : head(cspec));
    const needIo = (
      (!(tfn === null))
        ? (
          al_truthy(tracedP)
            ? tracedP
            : (al_bool((al_len(fname) < 7n)) || al_bool((!(al_equal(al_sub(fname, 0n, 7n), "xa-std-")))))
        )
        : null
    );
    const dcaps = ((al_truthy(needIo) && (xaAirInStrListP("io", dcaps0) === null)) ? cons("io", dcaps0) : dcaps0);
    const tail1 = ((dcaps === null) ? body : cons(xaAirCapsToForm(dcaps, null), body));
    const tail2 = ((rsym === null) ? tail1 : cons(sym("->"), cons(rsym, tail1)));
    return cons(sym("def"), cons(stringToSymbol(fname), cons(tparams, tail2)));
  }
}

/** Reconstruct all top-level function definitions from a scanned `cmod` in declaration order for AIR lowering. */
export function xaAirReconstructDefsLoop(names: unknown, cmod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fname = head(names);
    const fhit = xaSbGet(fname, xaCmodXcmfuns(cmod));
    if ((fhit === null)) {
      return xaAirReconstructDefsLoop(tail(names), cmod, acc);
    } else {
      return xaAirReconstructDefsLoop(tail(names), cmod, cons(xaAirReconstructDef(fname, tail(fhit), cmod), acc));
    }
  }
}

/** Reconstruct the full list of top-level defs and init expressions from a `cmod` for AIR lowering. */
export function xaAirReconstructForms(cmod: unknown): unknown {
  return xaAppendFast(xaAirReconstructDefsLoop(xaCmodXcmfunord(cmod), cmod, null), xaCmodXcmtops(cmod));
}

/** Build a map from function name to `(fn-label clo-label arity)` for AIR code generation. */
export function xaAirBuildFnLblMapLoop(names: unknown, cmod: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fname = head(names);
    const fhit = xaSbGet(fname, xaCmodXcmfuns(cmod));
    if ((fhit === null)) {
      return xaAirBuildFnLblMapLoop(tail(names), cmod, acc);
    } else {
      const frec = tail(fhit);
      const fid = head(frec);
      const arity = nth(1n, frec);
      const flbl = xaFnLblOf(fid, fname, cmod);
      const clbl = xaCloLblOf(fid, fname, cmod);
      return xaAirBuildFnLblMapLoop(tail(names), cmod, xaSbPut(fname, [flbl, clbl, arity, fid], acc));
    }
  }
}

/** Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist. */
export function xaAirBuildFnLblMap(cmod: unknown, topFn: unknown): unknown {
  const m0 = xaAirBuildFnLblMapLoop(xaCmodXcmfunord(cmod), cmod, new Map());
  if ((xaCmodXcmtops(cmod) === null)) {
    return m0;
  } else {
    return xaSbPut(topFn, [("xfn_" + topFn), ("xclo_" + topFn), 0n, null], m0);
  }
}

/** Index AIR module data items by label into `(kind payload)` entries for backend data lowering. */
export function xaAirBuildDataMapLoop(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    const lbl = nth(0n, it);
    const kind = nth(1n, it);
    const payload = nth(2n, it);
    return xaAirBuildDataMapLoop(tail(items), xaSbPut(lbl, [kind, payload], acc));
  }
}

/** Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds. */
export function xaAirExtraPubStdP(nm: unknown): unknown {
  return (
    al_equal(nm, "map-get-or") ||
    (
      al_equal(nm, "get-or") ||
      (
        al_equal(nm, "vec-get-or") ||
        (
          al_equal(nm, "pvec-get-or") ||
          (al_equal(nm, "list-head-or") || al_equal(nm, "try-parse-lisp"))
        )
      )
    )
  );
}

/**
 * Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
 * functions vs user-defined roots.
 */
export function xaAirEmbeddedStdFnP(nm: unknown, locals: unknown): unknown {
  const n = al_len(nm);
  return (
    ((n >= 7n) && al_equal(al_sub(nm, 0n, 7n), "xa-std-"))
      ? true
      : al_or(
        ((n >= 8n) ? (al_equal(al_sub(nm, 0n, 8n), "xa-pvec-") ? xaSbGetVal(nm, locals) : null) : null),
        () => al_or(xaStdTwinNameP(nm), () => al_or(xaPubStdNameP(nm), () => xaAirExtraPubStdP(nm)))
      )
  );
}

/** Collect non-stdlib user function names as reachability roots for AIR dead-function shaking. */
export function xaAirCollectUserRoots(names: unknown, locals: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    return xaAirCollectUserRoots(tail(names), locals, (al_truthy(xaAirEmbeddedStdFnP(nm, locals)) ? acc : cons(nm, acc)));
  }
}

/** Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a symbol needs. */
export function xaAirHookMaskSym(sn0: unknown, mask: unknown): unknown {
  const sn = xaBiName(sn0);
  if (al_equal(sn, "parse-lisp")) {
    return (mask | 1n);
  } else if (al_equal(sn, "format-program")) {
    return (mask | 2n);
  } else if (al_equal(sn, "map-keys")) {
    return (mask | 4n);
  } else if ((al_equal(sn, "eval") || ((al_len(sn) >= 7n) && al_equal(al_sub(sn, 0n, 7n), "xa-jit-")))) {
    return (mask | 16n);
  } else if ((al_equal(sn, "try-parse-lisp") || al_equal(sn, "xa-std-parse-lisp-try"))) {
    return (mask | 33n);
  } else if (al_truthy(xaStdTwinNameP(sn))) {
    return (mask | 32n);
  } else if ((al_truthy(xaPubStdNameP(sn)) ||
    al_truthy(xaAirExtraPubStdP(sn)) ||
    al_equal(sn, "unquote-splicing"))) {
    return (mask | 32n);
  } else {
    return mask;
  }
}

/** Walk expanded forms only until all requested hooks are found. Keep the active subtree out of the worklist. */
export function xaAirHookMaskWalk(x: unknown, stk: unknown, mask: unknown, want: unknown): unknown {
  if (((mask & want) === want)) {
    return mask;
  } else if (pairp(x)) {
    return xaAirHookMaskWalk(head(x), cons(tail(x), stk), mask, want);
  } else {
    const next = (symbolp(x) ? xaAirHookMaskSym(stringDowncase(String(x)), mask) : mask);
    if ((stk === null)) {
      return next;
    } else {
      return xaAirHookMaskWalk(head(stk), tail(stk), next, want);
    }
  }
}

/** Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary. */
export function xaAirNeededHookMask(forms: unknown, noStdHooksP: unknown, hasUserStd: unknown): unknown {
  if (al_truthy(hasUserStd)) {
    return 0n;
  } else {
    return xaAirHookMaskWalk(forms, null, 0n, (al_truthy(noStdHooksP) ? 32n : 53n));
  }
}

/** Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking. */
export function xaAirStdRoots(noStdHooksP: unknown, mask: unknown, tfn: unknown): unknown {
  const r0 = (((!(tfn === null)) && (al_len(tfn) > 0n)) ? ["xa-std-json-str"] : null);
  const r1 = (
    ((noStdHooksP === null) && ((!((mask & 4n) === 0n)) || (!((mask & 16n) === 0n))))
      ? cons("xa-std-sort-keys", r0)
      : r0
  );
  const r2 = ((noStdHooksP === null) ? cons("xa-std-format-program", r1) : r1);
  const r3 = (
    ((noStdHooksP === null) && ((!((mask & 1n) === 0n)) || (!((mask & 16n) === 0n))))
      ? cons("xa-std-parse-lisp", r2)
      : r2
  );
  const r4 = ((noStdHooksP === null) ? cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3)) : r3);
  if ((!((mask & 32n) === 0n))) {
    return cons(
      "pvec-empty",
      cons(
        "pvecp",
        cons(
          "pvec-len",
          cons(
            "pvec-ref",
            cons(
              "pvec-set",
              cons(
                "pvec-push",
                cons(
                  "map-get-or",
                  cons(
                    "get-or",
                    cons("vec-get-or", cons("pvec-get-or", cons("list-head-or", cons("try-parse-lisp", r4))))
                  )
                )
              )
            )
          )
        )
      )
    );
  } else {
    return r4;
  }
}

/** Seed and visit public roots, stopping when every definition is already proven reachable. */
export function xaAirShakeAllLoop(work: unknown, funs: unknown, vis: unknown, remaining: unknown): unknown {
  if ((al_len(vis) === remaining)) {
    return null;
  } else if ((work === null)) {
    return vis;
  } else {
    const frec = xaSbGetVal(head(work), funs);
    const res = xaRefScanLoop(nth(3n, frec), funs, vis, tail(work));
    return xaAirShakeAllLoop(tail(res), funs, head(res), remaining);
  }
}

/** Use a saturated reachable set to retain the original function order without walking every public body. */
export function xaAirShakeAllStd(mod: unknown): unknown {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const pubs = xaShakeCollectPub(names, xaCmodXcmlocals(mod), null);
  const stds = [
    "xa-std-parse-lisp",
    "xa-std-format-sexp",
    "xa-std-format-program",
    "xa-std-sort-keys",
    "xa-std-f64-parse"
  ];
  const tfn = xaCmodTraceFn(mod);
  const roots = (((!(tfn === null)) && (al_len(tfn) > 0n)) ? cons("xa-std-json-str", stds) : stds);
  const seeds = xaShakeSeedNames(roots, funs, new Map(), null);
  const r1 = xaShakeSeedNames(pubs, funs, head(seeds), tail(seeds));
  const r2 = xaRefScanLoop(xaCmodXcmtops(mod), funs, head(r1), tail(r1));
  const vis = xaAirShakeAllLoop(tail(r2), funs, head(r2), al_len(funs));
  if ((vis === null)) {
    return mod;
  } else {
    const kept = xaShakeFilterOrd(names, vis, null);
    const v = tail(tail(tail(mod)));
    return xaCmodWithV(mod, mapPut(v, 1n, kept));
  }
}

/** Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required stdlib hook roots. */
export function xaAirShakeMod(mod: unknown, force_2: unknown, stdRoots: unknown, keepAllStdP: unknown): unknown {
  if (al_truthy(keepAllStdP)) {
    if ((al_truthy(force_2) && (xaCmodXcmexports(mod) === null) && (!(xaCmodXcmfuns(mod) === null)))) {
      return xaAirShakeAllStd(mod);
    } else {
      return xaShakeModOpts(mod, force_2, true);
    }
  } else {
    const exps = xaCmodXcmexports(mod);
    const funs = xaCmodXcmfuns(mod);
    const r0 = xaShakeSeedNames(stdRoots, funs, null, null);
    if (((exps === null) && (force_2 === null))) {
      return xaShakeModFinish(mod, xaAirCollectUserRoots(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null), r0);
    } else if ((exps === null)) {
      return xaShakeModPub(mod, r0);
    } else {
      return xaShakeModFinish(mod, exps, r0);
    }
  }
}

/** Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR. */
/** @caps (!jit !io !try) */
export function xaAirPrepCmodOpts(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown): unknown {
  const noTc = xaCliNoTypecheckP();
  const strictTc = xaCliStrictTypesP();
  const tcMode = ((al_truthy(noTc) && al_truthy(strictTc)) ? (() => { throw new Error("CLI error: --strict-types cannot be combined with --no-typecheck"); })() : (al_truthy(noTc) ? true : (al_truthy(strictTc) ? sym("strict") : null)));
  return xaAirPrepCmodTc(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, noStdHooksP, tcMode, null);
}

/**
 * `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
 * instead of reading process argv (so it needs no `!io`), and `pre-p` for pre-macro-expanded forms.
 */
/** @caps (!jit !try) */
export function xaAirPrepCmodTc(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, noStdHooksP: unknown, tcMode: unknown, preP: unknown): unknown {
  const cspec = xaParseCapsSpec(capsStr);
  const tfn = ((stringp(traceFn) && (al_len(traceFn) > 0n)) ? traceFn : null);
  const cflags0 = (
    (al_truthy(contracts) || (!(cspec === null)) || (!(tfn === null)))
      ? [contracts, cspec, null, tfn]
      : null
  );
  const strictTc = al_eq(tcMode, sym("strict"));
  const noTc = (al_bool((!al_truthy(strictTc))) && al_bool((!(tcMode === null))));
  const cflags = xaCflagsWithTc(cflags0, noTc, strictTc);
  const uforms = (al_truthy(preP) ? forms : xaExpandUserMacros(forms));
  const hasUserStd = al_bool((!(xaPrepUserStdDefs(uforms, null) === null)));
  const hmask = xaAirNeededHookMask(uforms, noStdHooksP, hasUserStd);
  const needEmbed = (
    (noStdHooksP === null)
      ? true
      : (
        al_truthy(hasUserStd)
          ? hasUserStd
          : (al_bool((!(tfn === null))) || al_bool((!((hmask & 32n) === 0n))))
      )
  );
  const pforms = xaPrepFormsWith(uforms, needEmbed);
  const stdRoots = xaAirStdRoots(noStdHooksP, hmask, tfn);
  const mod0a = xaCmodNew();
  const xcmo2 = ((al_truthy(o2) || (!(cflags === null))) ? [o2, null, null, cflags] : null);
  const mod0 = xaCmodUpd(mod0a, _prof, prof, _pure, (al_truthy(pure) ? true : true), _o2, xcmo2);
  const mod1 = xaScanTopLoopPre(pforms, mod0);
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(mod1, al_bool((shk === null))));
  const mod1s = xaAirShakeMod(mod1u, shk, stdRoots, hasUserStd);
  const mod1c = xaCheckCapsMod((((shk === null) || (xaCmodCaps(mod1s) === null)) ? mod1s : xaCheckFnCapsMod(mod1s, true)));
  const mres0 = (al_truthy(o2) ? xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), null) : null);
  const prety = (al_truthy(o2) ? xaO2PrecheckTypesWith(mod1c, mres0) : null);
  const mod1pre = (al_truthy(o2) ? xaO2PrecheckModWith(mod1c, mres0) : mod1c);
  const mod1t = (
    al_truthy(o2)
      ? nth(0n, xaO2TransformModMresOpts(mod1pre, mres0, al_bool((!(prety === null)))))
      : mod1pre
  );
  return xaTraceCacheRetcounts(xaInferTypesModOpts(mod1t, al_bool((prety === null)), true));
}

/** Standard AIR frontend preparation wrapper with stdlib hooks enabled. */
/** @caps (!jit !io !try) */
export function xaAirPrepCmod(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, null);
}

/**
 * Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
 * function's intermediate forms are live at a time (no materialized H-opt or H2L module).
 */
export function xaAirOptHlFnsLoop(fns: unknown, dataKinds: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHlFnsLoop(tail(fns), dataKinds, cons(xaAirOptLFn(xaAirH2lFnWithData(xaAirOptHFn(head(fns)), dataKinds)), acc));
  }
}

/**
 * Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
 * The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
 * final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
 * before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
 */
export function xaAirOptCompileHmodOpts(fastP: unknown, hmod: unknown, noInlineP: unknown): unknown {
  if (al_truthy(fastP)) {
    const hlr = xaAirH2lMod(hmod);
    if (al_truthy(xaAirErrP(hlr))) {
      throw new Error(tail(hlr));
    } else {
      return tail(hlr);
    }
  } else if ((!(pairp(hmod) && al_eq(head(hmod), sym("air-mod"))))) {
    throw new Error("xa-air-opt-h-mod: expected air-mod record");
  } else {
    const hmod1 = (al_truthy(noInlineP) ? hmod : xaAirOptHInlineMod(hmod));
    const dataKinds = xaAirH2lBuildDataKinds(xaAirModData(hmod1), new Map());
    const privP = xaAirVHasAttrP(xaAirModAttrs(hmod1), "privileged");
    const lfns = xaAirLFixEffectsOpts(xaAirOptHlFnsLoop(xaAirModFuncs(hmod1), dataKinds, null), privP);
    return xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), lfns, xaAirModAttrs(hmod1));
  }
}

/** Optimize and lower an AIR-H module to AIR-L with inlining enabled. */
export function xaAirOptCompileHmod(fastP: unknown, hmod: unknown): unknown {
  return xaAirOptCompileHmodOpts(fastP, hmod, null);
}

/** Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds). */
export function xaAirOptVerifyHmodOpts(sb: unknown, hmod: unknown, noInlineP: unknown): unknown {
  const hor = (al_truthy(sb) ? xaAirOk(hmod) : xaAirOptHModOpts(hmod, noInlineP));
  if (al_truthy(xaAirErrP(hor))) {
    throw new Error(tail(hor));
  } else {
    const hmod1 = tail(hor);
    const vr1 = xaAirVerifyMod(hmod1);
    if ((head(vr1) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr1), ""));
    } else {
      const hlr = xaAirH2lMod(hmod1);
      if (al_truthy(xaAirErrP(hlr))) {
        throw new Error(tail(hlr));
      } else {
        const lor = (al_truthy(sb) ? hlr : xaAirOptLMod(tail(hlr)));
        if (al_truthy(xaAirErrP(lor))) {
          throw new Error(tail(lor));
        } else {
          const lmod = tail(lor);
          const vr2 = xaAirVerifyMod(lmod);
          if ((head(vr2) === null)) {
            throw new Error(xaAirDrvJoinErrs(nth(1n, vr2), ""));
          } else {
            return lmod;
          }
        }
      }
    }
  }
}

/** Optimize, lower, and verify an AIR-H module with inlining enabled. */
export function xaAirOptVerifyHmod(sb: unknown, hmod: unknown): unknown {
  return xaAirOptVerifyHmodOpts(sb, hmod, null);
}

/** Lower reconstructed forms into AIR-H and run verified H->L optimization for AIR text emission. */
export function xaAirLowerAndOpt(cmod: unknown, rforms: unknown, topFn: unknown): unknown {
  const lr = xaAirLowerModFormsOpts("module", rforms, topFn, xaAirLCmodPureCloP(cmod, true));
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    return xaAirOptVerifyHmod(xaCmodSandboxP(cmod), tail(lr));
  }
}

/** Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent. */
export function xaStrLastByte(s: unknown, ch: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if (al_equal(al_at(s, i), ch)) {
    return i;
  } else {
    return xaStrLastByte(s, ch, (i - 1n));
  }
}

/** Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`. */
export function xaAirLamOwner(fname: unknown): unknown {
  const n = al_len(fname);
  if (((n > 10n) && al_equal(al_sub(fname, 0n, 10n), "__air_lam_"))) {
    const us = xaStrLastByte(fname, 95n, al_wrap((n - 1n)));
    if ((us > 10n)) {
      return al_sub(fname, 10n, us);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering. */
export function xaAirRegLiftedLamsPfxLoop(funcs: unknown, fnLblMap: unknown, objpfx: unknown, idx: unknown): unknown {
  if ((funcs === null)) {
    return fnLblMap;
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    if ((xaSbGet(fname, fnLblMap) === null)) {
      const owner = xaAirLamOwner(fname);
      const ohit = ((owner === null) ? null : xaSbGet(owner, fnLblMap));
      const ofid = (((!(ohit === null)) && pairp(tail(tail(tail(tail(ohit)))))) ? nth(3n, tail(ohit)) : null);
      const flbl = xaCat3(objpfx, "xfn_lam_", String(idx));
      const clbl = (
        (ofid === null)
          ? xaCat3(objpfx, "xclo_lam_t_", String(idx))
          : xaCat4(objpfx, "xclo_lam_f", String(ofid), ("_" + String(idx)))
      );
      const arity = xaListLen(xaAirFnParams(afn));
      return xaAirRegLiftedLamsPfxLoop(tail(funcs), xaSbPut(fname, [flbl, clbl, arity], fnLblMap), objpfx, (idx + 1n));
    } else {
      return xaAirRegLiftedLamsPfxLoop(tail(funcs), fnLblMap, objpfx, idx);
    }
  }
}

/** Register lifted AIR lambda labels with an empty object prefix. */
export function xaAirRegLiftedLamsLoop(funcs: unknown, fnLblMap: unknown, idx: unknown): unknown {
  return xaAirRegLiftedLamsPfxLoop(funcs, fnLblMap, "", idx);
}

/** Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions. */
export function xaAirEmitLamClosLoop(funcs: unknown, fnLblMap: unknown, topFn: unknown, funs: unknown, dacc: unknown): unknown {
  if ((funcs === null)) {
    return dacc;
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    if (((xaSbGet(fname, funs) === null) && (!(al_equal(fname, topFn))))) {
      const hit = xaSbGet(fname, fnLblMap);
      if ((hit === null)) {
        return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, dacc);
      } else {
        const spec = tail(hit);
        const flbl = nth(0n, spec);
        const clbl = nth(1n, spec);
        const arity = nth(2n, spec);
        return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, xaRtDataBclo(clbl, flbl, arity, dacc));
      }
    } else {
      return xaAirEmitLamClosLoop(tail(funcs), fnLblMap, topFn, funs, dacc);
    }
  }
}

/** Append static closure records for all lifted AIR lambdas onto `cmod`'s data section. */
export function xaAirEmitLamClos(funcs: unknown, fnLblMap: unknown, topFn: unknown, cmod: unknown): unknown {
  const dacc = xaAirEmitLamClosLoop(funcs, fnLblMap, topFn, xaCmodXcmfuns(cmod), xaCmodXcmdata(cmod));
  return xaCmodUpd(cmod, _data, dacc);
}

/** Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters. */
export function xaAirAttachProfFidOne(afn: unknown, funs: unknown, topFn: unknown): unknown {
  const fname = xaAirFnName(afn);
  const fhit = (al_equal(fname, topFn) ? null : xaSbGet(fname, funs));
  if ((fhit === null)) {
    return afn;
  } else {
    return xaAirMkFn(
      xaAirFnName(afn),
      xaAirFnParams(afn),
      xaAirFnRets(afn),
      xaAirFnEffects(afn),
      xaAirFnCaps(afn),
      xaAirFnBlocks(afn),
      xaAirFnValtbl(afn),
      xaAirFnValord(afn),
      xaAirFnBlkidx(afn),
      cons(["prof-fid", head(tail(fhit))], xaAirFnAttrs(afn))
    );
  }
}

/** Attach profiling function IDs across a list of AIR functions. */
export function xaAirAttachProfFidsLoop(funcs: unknown, funs: unknown, topFn: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return reverse(acc);
  } else {
    return xaAirAttachProfFidsLoop(tail(funcs), funs, topFn, cons(xaAirAttachProfFidOne(head(funcs), funs, topFn), acc));
  }
}

/** Pre-intern AIR module strings, symbols, and bignums into `cmod` before parallel x86-64 codegen workers fork. */
export function xaAirPreinternDataLoop(items: unknown, mod: unknown): unknown {
  if ((items === null)) {
    return mod;
  } else {
    const it = head(items);
    const kind = nth(1n, it);
    const payload = nth(2n, it);
    if ((al_equal(kind, "string") || (al_equal(kind, "bytes") && stringp(payload)))) {
      if ((al_len(payload) > 0n)) {
        return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternStr(payload, mod)));
      } else {
        return xaAirPreinternDataLoop(tail(items), mod);
      }
    } else if (al_equal(kind, "symbol")) {
      const low = stringDowncase(String(payload));
      if (al_equal(low, "t")) {
        return xaAirPreinternDataLoop(tail(items), mod);
      } else {
        return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternSym(low, mod)));
      }
    } else if (al_equal(kind, "bigint")) {
      const dec = (stringp(payload) ? payload : numberToString(payload));
      return xaAirPreinternDataLoop(tail(items), tail(xaCmodInternBig(dec, mod)));
    } else {
      return xaAirPreinternDataLoop(tail(items), mod);
    }
  }
}

/** Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`). */
/** @caps (!jit !io !try) */
export function xaEmitAirText(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown): unknown {
  const cmod = xaAirPrepCmod(forms, capsStr, shk, null, true, o2, null, null);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hmod = tail(lr);
    const vr = xaAirVerifyMod(hmod);
    if ((head(vr) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr), ""));
    } else {
      return xaAirPrintMod(hmod);
    }
  }
}

/** Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`). */
/** @caps (!jit !io !try) */
export function xaEmitAirLText(forms: unknown, capsStr: unknown, shk: unknown, o2: unknown): unknown {
  const cmod = xaAirPrepCmod(forms, capsStr, shk, null, true, o2, null, null);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const lmod = xaAirOptVerifyHmod(xaCmodSandboxP(cmod), tail(lr));
    return xaAirPrintMod(lmod);
  }
}

/** Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text. */
export function xaAirH2lText(src: unknown): unknown {
  const pr = xaAirParseStr(src);
  if ((head(pr) === null)) {
    throw new Error(tail(pr));
  } else {
    const hmod = tail(pr);
    const vr1 = xaAirVerifyMod(hmod);
    if ((head(vr1) === null)) {
      throw new Error(xaAirDrvJoinErrs(nth(1n, vr1), ""));
    } else {
      const lr = xaAirH2lMod(hmod);
      if (al_truthy(xaAirErrP(lr))) {
        throw new Error(tail(lr));
      } else {
        const lmod = tail(lr);
        const vr2 = xaAirVerifyMod(lmod);
        if ((head(vr2) === null)) {
          throw new Error(xaAirDrvJoinErrs(nth(1n, vr2), ""));
        } else {
          return xaAirPrintMod(lmod);
        }
      }
    }
  }
}

/** Convenience wrapper lowering raw Alien source text directly to textual AIR-H. */
export function xaAirLowerSrcHText(src: unknown): unknown {
  const r = xaAirLowerToText("src_mod", src);
  if (al_truthy(xaAirErrP(r))) {
    throw new Error(tail(r));
  } else {
    return tail(r);
  }
}

/** Convenience wrapper lowering raw Alien source text directly to textual AIR-L. */
export function xaAirLowerSrcLText(src: unknown): unknown {
  const r = xaAirLowerToLText("src_mod", src);
  if (al_truthy(xaAirErrP(r))) {
    throw new Error(tail(r));
  } else {
    return tail(r);
  }
}

/**
 * Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --air).
 * Format:
 *   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts>) ...))
 */
export function xaDumpAirMirFnsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return xaJoinRev(cons(")", acc));
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, null, true);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const meta = nth(2n, payload);
      const nGcSlots = nth(1n, meta);
      const totBytes = nth(2n, meta);
      const noguardP = xaAirVHasAttrP(xaAirFnAttrs(afn), "noguard");
      const opt = xaPeepholeForMod(irList, newCmod);
      const ninsts = xaNormInsts(opt);
      const flbl = xaBeX64FnLbl(xaAirFnName(afn), fnLblMap);
      const entry = xaCat5(
        xaCat5("(", xaIrSexpEsc(flbl), " ", String(nGcSlots), " "),
        String(totBytes),
        (al_truthy(noguardP) ? " t\n" : " nil\n"),
        xaIrSexpList(ninsts),
        ")\n"
      );
      return xaDumpAirMirFnsLoop(tail(funcs), fnLblMap, dataMap, newCmod, cons(entry, acc));
    }
  }
}

/**
 * Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
 * stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
 */
/** @caps (!jit !io !try) */
export function xaDumpAirMirSexpCore(forms: unknown, m4bP: unknown, o2: unknown): unknown {
  const cmod0 = (
    al_truthy(m4bP)
      ? xaAirPrepCmodOpts(forms, "all", true, null, true, o2, null, null, true)
      : xaAirPrepCmod(forms, "all", null, null, true, o2, null, null)
  );
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const sh = xaAirPrintMod(hmod);
  const sl = xaAirPrintMod(lmod);
  const smir = xaDumpAirMirFnsLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, cons("(\n", null));
  const modeStr = (al_truthy(m4bP) ? (al_truthy(o2) ? "\"air-m4b-o2\"" : "\"air-m4b\"") : (al_truthy(o2) ? "\"air-o2\"" : "\"air\""));
  return xaCat5(xaCat4("(xa-air-mir-dump ", modeStr, "\n", sh), "\n", sl, "\n", (smir + ")\n"));
}

/** Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`). */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirMirTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, null, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirMirO2To(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, null, true);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks. */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirM4bMirTo(forms: unknown, outPath: unknown): unknown {
  const src = xaDumpAirMirSexpCore(forms, true, null);
  const _ = writeFile(outPath, src);
  return "OK";
}

/** Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`. */
export function xaAirCompileFnsTgtLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown, target: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, sst);
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithTgt(
      afn,
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(cmod) === null))),
      target
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const opt = xaPeepholeForMod(irList, newCmod);
      const nsst = xaStreamAddFnIr(opt, 4194304n, sst);
      return xaAirCompileFnsTgtLoop(tail(funcs), fnLblMap, dataMap, newCmod, fastRaP, nsst, target);
    }
  }
}

/** Sequentially compile AIR-L functions using the default x86-64 RA target. */
export function xaAirCompileFnsLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst: unknown): unknown {
  return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64());
}

/** Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list. */
export function xaAirParCompileChunkLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, fastRaP: unknown, sst: unknown, sdefs: unknown, target: unknown): unknown {
  if ((funcs === null)) {
    return [mod, sst, sdefs];
  } else {
    const afn = head(funcs);
    const res = xaBeX64CompileFnWithTgt(
      afn,
      fnLblMap,
      dataMap,
      mod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(mod) === null))),
      target
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(irList, newMod) : xaPeepholeO2(irList));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirParCompileChunkLoop(tail(funcs), fnLblMap, dataMap, xaParResetCode(newMod), fastRaP, nsst, nsdefs, target);
    }
  }
}

/** Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals. */
export function xaAirParCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const fastRaP = nth(5n, task);
  const m0 = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const target = xaAirRaTargetX64();
  const res = xaAirParCompileChunkLoop(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, xaStreamNew(0n, null), null, target);
  const mf = head(res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf)
  ];
}

/** Deterministic round-robin bucket distributor for balanced parallel compilation chunks */
export function xaAirRrDealLoop(items: unknown, k: unknown, nworkers: unknown, bmap: unknown): unknown {
  if ((items === null)) {
    return bmap;
  } else {
    const cur = xaSbGetVal(k, bmap);
    const nbmap = xaSbPut(k, cons(head(items), cur), bmap);
    const nk = al_wrap((k + 1n));
    const nk2 = ((nk >= nworkers) ? 0n : nk);
    return xaAirRrDealLoop(tail(items), nk2, nworkers, nbmap);
  }
}

/** Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges. */
export function xaAirRrBuildChunksLoop(bmap: unknown, k: unknown, nworkers: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const task = [(id0 + ((k + 1n) * idStep)), reverse(xaSbGetVal(k, bmap)), a1, a2, a3, a4, a5];
    return xaAirRrBuildChunksLoop(bmap, al_wrap((k + 1n)), nworkers, id0, idStep, a1, a2, a3, a4, a5, cons(task, acc));
  }
}

/** Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks. */
export function xaAirSplitChunksRr(items: unknown, nworkers: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown): unknown {
  const bmap = xaAirRrDealLoop(items, 0n, nworkers, new Map());
  return xaAirRrBuildChunksLoop(bmap, 0n, nworkers, id0, idStep, a1, a2, a3, a4, a5, null);
}

/** Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off). */
export function xaAirStripCmodWorker(cmodp: unknown, prof: unknown): unknown {
  if ((prof === null)) {
    const m1 = xaCmodUpd(cmodp, _funs, null, _tops, null);
    if ((xaCmodTyptbl(m1) === null)) {
      return m1;
    } else {
      return xaCmodSetTyptbl(m1, null);
    }
  } else {
    return cmodp;
  }
}

/** Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially. */
export function xaAirParCompileFns(funcs: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, sst0: unknown): unknown {
  const nAirFns = xaListLen(funcs);
  if (((nAirFns >= 48n) && (xaCmodSandboxP(cmod) === null))) {
    const cmodp = xaAirPreinternDataLoop(modData, cmod);
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = 8n;
    const id0 = xaCmodXcmid(cmodp);
    const tasks = xaAirSplitChunksRr(funcs, nworkers, id0, 10000000n, cmodw, fnLblMap, dataMap, fastRaP, null);
    const resVec = pmapVec(xaAirParCompileChunk, tasks);
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    return xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
  } else {
    return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0);
  }
}

/** Compile one native runtime routine on the live path, retaining any module data it emits. */
export function xaAirParRtCompileOne(form: unknown, targetS: unknown, sigs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, target: unknown): unknown {
  const afn = xaAirRtLowerRoutineSigs(form, targetS, sigs);
  const res = xaBeX64CompileFnWithTgt(
    afn,
    fnLblMap,
    dataMap,
    mod,
    null,
    al_bool((!(xaCmodSandboxP(mod) === null))),
    target
  );
  if (al_truthy(xaAirErrP(res))) {
    throw new Error(tail(res));
  } else {
    const payload = tail(res);
    const newMod = nth(1n, payload);
    const ir = head(payload);
    const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(ir, newMod) : xaPeepholeO2(ir));
    return [opt, xaParResetCode(newMod), afn];
  }
}

/**
 * Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
 * has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
 * boundary, so a single template layout reproduces the live bytes at any chunk position.
 */
export function xaAirParRtLowerCompileLoop(rforms: unknown, targetS: unknown, sigs: unknown, bcloTbl: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, bacc: unknown, tmpl: unknown): unknown {
  if ((rforms === null)) {
    return [mod, sst, sdefs, reverse(bacc)];
  } else {
    const form = head(rforms);
    const start = xaAirM4bTmplFind(tmpl, xaAirRtRoutineName(form), mod);
    if ((start === null)) {
      const res = xaAirParRtCompileOne(form, targetS, sigs, fnLblMap, dataMap, mod, target);
      const opt = head(res);
      const sst1 = (al_truthy(xaAirM4bTmplAlignP(opt)) ? xaAirM4bTmplAlign(sst) : sst);
      const nsst = xaStreamAddFnIr(opt, 0n, sst1);
      const nsdefs = xaParCollectStrDefs(opt, nth(1n, nsst), sdefs);
      const nbacc = ((bcloTbl === null) ? bacc : cons(xaAirRtFnBcloList(nth(2n, res), bcloTbl), bacc));
      return xaAirParRtLowerCompileLoop(tail(rforms), targetS, sigs, bcloTbl, fnLblMap, dataMap, nth(1n, res), nsst, nsdefs, target, nbacc, tmpl);
    } else {
      const res = xaAirM4bTmplLink(tmpl, start, mod, sst, sdefs);
      return xaAirParRtLowerCompileLoop(tail(rforms), targetS, sigs, bcloTbl, fnLblMap, dataMap, head(res), nth(1n, res), nth(2n, res), target, ((bcloTbl === null) ? bacc : cons(nth(3n, res), bacc)), tmpl);
    }
  }
}

/**
 * Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
 * record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
 */
export function xaAirParRtLowerCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkRforms = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const sigs = nth(5n, task);
  const opts = nth(6n, task);
  const m0 = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const target = xaAirRaTargetX64();
  const res = xaAirParRtLowerCompileLoop(chunkRforms, nth(0n, opts), sigs, nth(1n, opts), fnLblMap, dataMap, m0, xaStreamNew(0n, null), null, target, null, nth(2n, opts));
  const mf = nth(0n, res);
  const csst = nth(1n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    nth(2n, res),
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf),
    nth(3n, res)
  ];
}

/** Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order. */
export function xaAirRrUnchunkLoop(cvecs: unknown, j: unknown, n: unknown, nworkers: unknown, acc: unknown): unknown {
  if ((j >= n)) {
    return reverse(acc);
  } else {
    return xaAirRrUnchunkLoop(cvecs, al_wrap((j + 1n)), n, nworkers, cons(al_at(al_at(cvecs, al_mod(j, nworkers)), al_div(j, nworkers)), acc));
  }
}

/** Collects element 11 of every worker result as a vector per chunk (index = round-robin position). */
export function xaAirRrChunkVecsLoop(resVec: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRrChunkVecsLoop(resVec, al_wrap((idx + 1n)), cons(xaAirListToVec(nth(11n, al_at(resVec, idx))), acc));
  }
}

/**
 * Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
 * but with lowering fused into the parallel workers instead of serialized on the main thread.
 * Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
 */
export function xaAirParLowerCompileRt(rforms: unknown, targetS: unknown, sigs: unknown, bcloTbl: unknown, modData: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, sst0: unknown): unknown {
  const n = xaListLen(rforms);
  if (((n >= 48n) && (xaCmodSandboxP(cmod) === null))) {
    const cmodp = xaAirPreinternDataLoop(modData, cmod);
    const cmodw = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
    const nworkers = 8n;
    const id0 = xaCmodXcmid(cmodp);
    const tmpl = xaAirM4bTmplIndex(xaAirM4bTmplText());
    const tasks = xaAirSplitChunksRr(rforms, nworkers, id0, 10000000n, cmodw, fnLblMap, dataMap, sigs, [targetS, bcloTbl, tmpl]);
    const resVec = pmapVec(xaAirParRtLowerCompileChunk, tasks);
    const pos0 = head(sst0);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst0));
    const mpr = xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
    return [
      head(mpr),
      tail(mpr),
      (
        (bcloTbl === null)
          ? null
          : xaAirRrUnchunkLoop(xaAirRrChunkVecsLoop(resVec, 0n, null), 0n, n, nworkers, null)
      )
    ];
  } else {
    const fns = xaAirRtLowerRoutines(rforms, targetS, sigs);
    const cpr = xaAirCompileFnsLoop(fns, fnLblMap, dataMap, cmod, null, sst0);
    return [head(cpr), tail(cpr), ((bcloTbl === null) ? null : xaAirRtFnsBcloLists(fns, bcloTbl, null))];
  }
}

/** Compile the AIR ELF `xa_init_program` routine initializing symbols, bignums, quotes, pure/sandbox hooks, and calling `top-fn`. */
export function xaAirCompileInitProgram(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const rq = xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0);
  const ctx2 = head(rq);
  const qmod1 = tail(rq);
  const quocode = reverse(xaCmodXcmcode(qmod1));
  const smod0 = xaCmodUpd(qmod1, _code, null);
  const smod1 = xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0);
  const smod2 = xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1);
  const symbigcode = reverse(xaCmodXcmcode(smod2));
  const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const buf = xaAsm(null, label("xa_init_program"));
  const buf_2 = xaEmitSandboxStackchk(smod2, nslots, buf);
  const buf_3 = xaRtProWith(nslots, 0n, buf_2);
  const buf_4 = xaEmitSbSortHook(smod2, xaEmitPureFlag("xa_init_program", 4194304n, smod2, buf_3));
  const buf_5 = xaRevPrepend(symbigcode, buf_4);
  const buf_6 = xaRevPrepend(quocode, buf_5);
  const allowskip = al_bool((xaCmodSandboxP(smod2) === null));
  const buf_7 = (al_truthy(allowskip) ? xaAsm(buf_6, call("rt_freeze_const_globals")) : buf_6);
  const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
  const tpr = xaEmitInitTopcode(topcode, allowskip, smod2, buf_7);
  const smod2b = tail(tpr);
  const buf_8 = xaRtEpiOnto(head(tpr));
  const opt = xaPeepholeForMod(reverse(buf_8), smod2b);
  const sst2 = xaStreamAddIr(opt, 4194304n, sst);
  const smod3 = xaCmodUpd(smod2b, _code, null);
  return cons(smod3, sst2);
}

/** Build a signature-only function header map (checking for duplicate names) for parallel per-function AIR verification. */
export function xaAirBuildFnHdrMapLoop(fns: unknown, fm: unknown, errs: unknown): unknown {
  if ((fns === null)) {
    return cons(fm, errs);
  } else {
    const f = head(fns);
    const nm = xaAirFnName(f);
    const stub = xaAirMkFn(
      nm,
      xaAirFnParams(f),
      xaAirFnRets(f),
      xaAirFnEffects(f),
      xaAirFnCaps(f),
      [],
      new Map(),
      new Map(),
      new Map(),
      xaAirFnAttrs(f)
    );
    if ((!(xaSbGet(nm, fm) === null))) {
      return xaAirBuildFnHdrMapLoop(tail(fns), fm, cons(("Duplicate AIR function: " + nm), errs));
    } else {
      return xaAirBuildFnHdrMapLoop(tail(fns), xaSbPut(nm, stub, fm), errs);
    }
  }
}

/** Concatenate a vector of worker-produced function lists back into a single flat list in chunk order. */
export function xaAirParFlattenVec(v: unknown, idx: unknown, accRev: unknown): unknown {
  if ((idx >= al_len(v))) {
    return reverse(accRev);
  } else {
    return xaAirParFlattenVec(v, al_wrap((idx + 1n)), xaRevPrepend(al_at(v, idx), accRev));
  }
}

/** Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions. */
export function xaAirParVhlList(fns: unknown, dataKinds: unknown, vctx: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const afn1 = xaAirOptHFn(head(fns));
    const _vr1 = (
      (vctx === null)
        ? null
        : (() => {
          const vr = xaAirVVerifyFnOpts(afn1, nth(0n, vctx), nth(1n, vctx), nth(2n, vctx), null);
          if ((head(vr) === null)) {
            throw new Error(xaAirDrvJoinErrs(nth(1n, vr), ""));
          } else {
            return null;
          }
        })()
    );
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    return xaAirParVhlList(tail(fns), dataKinds, vctx, cons(afn3, acc));
  }
}

/** Parallel worker entrypoint running H-opt -> verify -> H2L -> L-opt on one slice of AIR functions. */
export function xaAirParVhlChunk(task: unknown): unknown {
  const fns = nth(1n, task);
  const dataKinds = nth(2n, task);
  const vctx = nth(3n, task);
  return xaAirParVhlList(fns, dataKinds, vctx, null);
}

/** Worker inner loop verifying AIR-L functions (when `vctx` is set) and compiling them to x86-64 IR/bytes. */
export function xaAirParOptCompileChunkLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, vctx: unknown, mod: unknown, fastRaP: unknown, sst: unknown, sdefs: unknown, target: unknown): unknown {
  if ((funcs === null)) {
    return [mod, sst, sdefs];
  } else {
    const afn = head(funcs);
    const _vr = (
      (vctx === null)
        ? null
        : (() => {
          const vr = xaAirVVerifyFnOpts(afn, nth(0n, vctx), nth(1n, vctx), nth(2n, vctx), null);
          if ((head(vr) === null)) {
            throw new Error(xaAirDrvJoinErrs(nth(1n, vr), ""));
          } else {
            return null;
          }
        })()
    );
    const res = xaBeX64CompileFnWithTgt(afn, fnLblMap, dataMap, mod, fastRaP, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(irList, newMod) : xaPeepholeO2(irList));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirParOptCompileChunkLoop(tail(funcs), fnLblMap, dataMap, vctx, xaParResetCode(newMod), fastRaP, nsst, nsdefs, target);
    }
  }
}

/** Parallel worker entrypoint combining optional AIR-L verification with x86-64 backend compilation into a packed chunk. */
export function xaAirParOptCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const mod1b = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const vctx = nth(5n, task);
  const fastRaP = nth(6n, task);
  const m0 = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const target = xaAirRaTargetX64();
  const res = xaAirParOptCompileChunkLoop(chunkFuncs, fnLblMap, dataMap, vctx, m0, fastRaP, xaStreamNew(0n, null), null, target);
  const mf = head(res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf)
  ];
}

/** Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution. */
export function xaAirSplitChunksLoop(items: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, id0: unknown, idStep: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, a5: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ck = (q + ((k < r) ? 1n : 0n));
    const pr = xaTakeDrop(items, ck, null);
    const task = [(id0 + ((k + 1n) * idStep)), head(pr), a1, a2, a3, a4, a5];
    return xaAirSplitChunksLoop(tail(pr), (k + 1n), nworkers, q, r, id0, idStep, a1, a2, a3, a4, a5, cons(task, acc));
  }
}

/** Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data. */
export function xaAirParLowerChunk(task: unknown): unknown {
  const baseDid = nth(0n, task);
  const chunkDefs = nth(1n, task);
  const fnSigs = nth(2n, task);
  const topFn = nth(3n, task);
  const pureCloP = nth(4n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureCloP, null, null, topFn);
  return xaAirLLowerDefsLoop(chunkDefs, st0a, null);
}

/** Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error. */
export function xaAirMergeLowerChunks(resVec: unknown, idx: unknown, faccRev: unknown, daccRev: unknown): unknown {
  if ((idx >= al_len(resVec))) {
    return cons(reverse(faccRev), reverse(daccRev));
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      throw new Error(tail(cr));
    } else {
      const payload = tail(cr);
      return xaAirMergeLowerChunks(resVec, al_wrap((idx + 1n)), xaRevPrepend(head(payload), faccRev), xaRevPrepend(tail(payload), daccRev));
    }
  }
}

/** Scan top-level forms and lower definitions in 8-way parallel into AIR-H, optionally running cross-function effect fixpoint. */
export function xaAirParLowerModOpts(rforms: unknown, topFn: unknown, fixEffP: unknown): unknown {
  const sr = xaAirLScanTopLoop(rforms, new Map(), null, null, topFn);
  if (al_truthy(xaAirErrP(sr))) {
    throw new Error(tail(sr));
  } else {
    const fnSigs = nth(0n, tail(sr));
    const defs = nth(1n, tail(sr));
    const nDefs = xaListLen(defs);
    const nworkers = 8n;
    const qd = al_div(nDefs, nworkers);
    const rd = al_mod(nDefs, nworkers);
    const tasks = xaAirSplitChunksLoop(defs, 0n, nworkers, qd, rd, 0n, 1000000n, fnSigs, topFn, null, null, null, null);
    const resVec = pmapVec(xaAirParLowerChunk, tasks);
    const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
    return cons((al_truthy(fixEffP) ? xaAirLFixEffects(head(mpr)) : head(mpr)), tail(mpr));
  }
}

/** Scan a compiled module (`cmod0`) directly and lower definitions in 8-way parallel into AIR-H with optional effect fixpoint. */
export function xaAirParLowerCmodOpts(cmod0: unknown, topFn: unknown, fixEffP: unknown): unknown {
  const sr = xaAirLScanCmod(cmod0, topFn, null);
  if (al_truthy(xaAirErrP(sr))) {
    throw new Error(tail(sr));
  } else {
    const fnSigs = nth(0n, tail(sr));
    const defs = nth(1n, tail(sr));
    const pureCloP = xaAirLCmodPureCloP(cmod0, true);
    const nDefs = xaListLen(defs);
    const nworkers = 8n;
    const qd = al_div(nDefs, nworkers);
    const rd = al_mod(nDefs, nworkers);
    const tasks = xaAirSplitChunksLoop(defs, 0n, nworkers, qd, rd, 0n, 1000000n, fnSigs, topFn, pureCloP, null, null, null);
    const resVec = pmapVec(xaAirParLowerChunk, tasks);
    const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
    return cons((al_truthy(fixEffP) ? xaAirLFixEffects(head(mpr)) : head(mpr)), tail(mpr));
  }
}

/** Parallel AIR-H module lowering wrapper with cross-function effect fixpoint enabled. */
export function xaAirParLowerMod(rforms: unknown, topFn: unknown): unknown {
  return xaAirParLowerModOpts(rforms, topFn, true);
}

/** Partition definitions into 8 fused worker tasks carrying disjoint code IDs and data-label ID ranges. */
export function xaAirRrBuildFusedLoop(bmap: unknown, k: unknown, nworkers: unknown, id0: unknown, cmodp: unknown, fnSigs: unknown, fnLblMap0: unknown, topFn: unknown, prof: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const task = [
      k,
      (id0 + ((k + 1n) * 10000000n)),
      ((k + 1n) * 1000000n),
      reverse(xaSbGetVal(k, bmap)),
      cmodp,
      fnSigs,
      fnLblMap0,
      topFn,
      prof
    ];
    return xaAirRrBuildFusedLoop(bmap, al_wrap((k + 1n)), nworkers, id0, cmodp, fnSigs, fnLblMap0, topFn, prof, cons(task, acc));
  }
}

/** Partition definitions round-robin into fused parallel worker tasks with disjoint ID ranges. */
export function xaAirSplitFusedChunksLoop(items: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, id0: unknown, cmodp: unknown, fnSigs: unknown, fnLblMap0: unknown, topFn: unknown, prof: unknown, acc: unknown): unknown {
  const bmap = xaAirRrDealLoop(items, 0n, nworkers, new Map());
  return xaAirRrBuildFusedLoop(bmap, 0n, nworkers, id0, cmodp, fnSigs, fnLblMap0, topFn, prof, null);
}

/** Inner loop of a fused worker: H-opt -> H2L -> L-opt -> optional prof-fid -> x86-64 codegen -> peephole -> stream. */
export function xaAirParFusedChunkLoop(hfuncs: unknown, dataKinds: unknown, funs: unknown, topFn: unknown, prof: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown): unknown {
  if ((hfuncs === null)) {
    return [mod, sst, sdefs];
  } else {
    const afn1 = xaAirOptHFn(head(hfuncs));
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    const afn4 = ((prof === null) ? afn3 : xaAirAttachProfFidOne(afn3, funs, topFn));
    const res = xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, null, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt = (al_truthy(xaCmodSandboxP(newMod)) ? xaPeepholeForMod(irList, newMod) : xaPeepholeO2(irList));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirParFusedChunkLoop(tail(hfuncs), dataKinds, funs, topFn, prof, fnLblMap, dataMap, xaParResetCode(newMod), nsst, nsdefs, target);
    }
  }
}

/** Fused 8-way worker performing lowering, lifted-lambda registration, H/L optimization, and x86-64 codegen in one pass. */
export function xaAirParFusedChunk(task: unknown): unknown {
  const k = nth(0n, task);
  const baseId = nth(1n, task);
  const baseDid = nth(2n, task);
  const chunkDefs = nth(3n, task);
  const cmodp = nth(4n, task);
  const fnSigs = nth(5n, task);
  const fnLblMap0 = nth(6n, task);
  const topFn = nth(7n, task);
  const prof = nth(8n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, xaAirLCmodPureCloP(cmodp, true), null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataMap = xaAirBuildDataMapLoop(chunkData, new Map());
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const objpfx = xaCat3("_c", String(k), "_");
    const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs, fnLblMap0, objpfx, 0n);
    const m0a = xaCmodUpd(
      cmodp,
      _code,
      null,
      _cold,
      null,
      _id,
      baseId,
      _lams,
      null,
      _symord,
      null,
      _strord,
      null,
      _bigord,
      null,
      _quos,
      null,
      _data,
      null
    );
    const m0 = xaCmodUpd(m0a, _data, xaAirEmitLamClosLoop(hfuncs, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)));
    const target = xaAirRaTargetX64();
    const res = xaAirParFusedChunkLoop(hfuncs, dataKinds, xaCmodXcmfuns(m0), topFn, prof, fnLblMap, dataMap, m0, xaStreamNew(0n, null), null, target);
    const mf = head(res);
    const csst = nth(1n, res);
    const sdefs = nth(2n, res);
    const cpos0 = head(csst);
    const cpad = xaAlign16Pad(cpos0);
    const cpos = al_wrap((cpos0 + cpad));
    const cacc = xaPushNops(cpad, nth(2n, csst));
    const packed = xaParPackCacc(cacc, 0n, null, null);
    return [
      cpos,
      nth(0n, packed),
      nth(1n, packed),
      nth(2n, packed),
      sdefs,
      xaCmodXcmcold(mf),
      xaCmodXcmsymord(mf),
      xaCmodXcmstrord(mf),
      xaCmodXcmbigord(mf),
      xaCmodXcmquos(mf),
      xaCmodXcmdata(mf)
    ];
  }
}

/** Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`. */
export function xaAirTopFnP(fname: unknown, topFn: unknown, funs: unknown): unknown {
  return (
    al_equal(fname, topFn)
      ? true
      : (
        (xaSbGet(fname, funs) === null)
          ? (() => {
            const pfx = ("__air_lam_" + (topFn + "_"));
            const pl = al_len(pfx);
            return (al_bool((al_len(fname) >= pl)) && al_equal(al_sub(fname, 0n, pl), pfx));
          })()
          : null
      )
  );
}

/** Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`. */
export function xaAirSplitTopFn(funcs: unknown, topFn: unknown, funs: unknown, nonAcc: unknown, topAcc: unknown): unknown {
  if ((funcs === null)) {
    return cons(reverse(nonAcc), reverse(topAcc));
  } else {
    const afn = head(funcs);
    if (al_truthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs))) {
      return xaAirSplitTopFn(tail(funcs), topFn, funs, nonAcc, cons(afn, topAcc));
    } else {
      return xaAirSplitTopFn(tail(funcs), topFn, funs, cons(afn, nonAcc), topAcc);
    }
  }
}

/** Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation. */
export function xaAirSplitTopDefs(defs: unknown, topFn: unknown, nonAcc: unknown, topAcc: unknown): unknown {
  if ((defs === null)) {
    return cons(reverse(nonAcc), reverse(topAcc));
  } else {
    const d = head(defs);
    if (al_equal(nth(0n, d), topFn)) {
      return xaAirSplitTopDefs(tail(defs), topFn, nonAcc, cons(d, topAcc));
    } else {
      return xaAirSplitTopDefs(tail(defs), topFn, cons(d, nonAcc), topAcc);
    }
  }
}

/** Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`. */
export function xaAirCompileTopIrs(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return cons(cmod, reverse(acc));
  } else {
    const res = xaBeX64CompileFnOpts(
      head(funcs),
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      al_bool((!(xaCmodSandboxP(cmod) === null)))
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      return xaAirCompileTopIrs(tail(funcs), fnLblMap, dataMap, xaCmodUpd(newCmod, _code, null), fastRaP, cons(xaPeepholeForMod(irList, newCmod), acc));
    }
  }
}

/** Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`. */
export function xaAirStreamIrs(irs: unknown, sst: unknown): unknown {
  if ((irs === null)) {
    return sst;
  } else {
    return xaAirStreamIrs(tail(irs), xaStreamAddFnIr(head(irs), 4194304n, sst));
  }
}

/** Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`. */
export function xaAirMergeChunkCmod(cres: unknown, mod: unknown): unknown {
  const csyms = nth(6n, cres);
  const cstrs = nth(7n, cres);
  const cbigs = nth(8n, cres);
  return xaCmodUpd(
    mod,
    _code,
    null,
    _cold,
    xaAppendFast(nth(5n, cres), xaCmodXcmcold(mod)),
    _id,
    (xaCmodXcmid(mod) + 10000000n),
    _syms,
    xaParMergeInternMap(csyms, xaCmodXcmsyms(mod)),
    _symord,
    xaAppendFast(csyms, xaCmodXcmsymord(mod)),
    _strs,
    xaParMergeInternMap(cstrs, xaCmodXcmstrs(mod)),
    _strord,
    xaAppendFast(cstrs, xaCmodXcmstrord(mod)),
    _bigs,
    xaParMergeInternMap(cbigs, xaCmodXcmbigs(mod)),
    _bigord,
    xaAppendFast(cbigs, xaCmodXcmbigord(mod)),
    _quos,
    xaAppendFast(nth(9n, cres), xaCmodXcmquos(mod)),
    _data,
    xaAppendFast(nth(10n, cres), xaCmodXcmdata(mod))
  );
}

/** Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`. */
export function xaAirAppendChunkCode(cres: unknown, vbase: unknown, sst: unknown): unknown {
  const pos0 = head(sst);
  const pad0 = xaAlign16Pad(pos0);
  const pos0a = al_wrap((pos0 + pad0));
  const acc0a = xaPushNops(pad0, nth(2n, sst));
  const cpos = nth(0n, cres);
  const plen = nth(1n, cres);
  const pvec = nth(2n, cres);
  const rels = nth(3n, cres);
  const sdefs = nth(4n, cres);
  const cvbase = al_wrap((vbase + pos0a));
  const gtbl1 = xaParShiftDefs(sdefs, cvbase, nth(1n, sst));
  const acc1 = ((plen === 0n) ? acc0a : cons([pvec, plen, rels, cvbase], acc0a));
  return [al_wrap((pos0a + cpos)), gtbl1, acc1];
}

/** Full x86-64 AIR-to-ELF64 compiler choosing fused parallel, split parallel-verified, or sequential pipelines with full flags. */
/** @caps (!jit !io !try) */
export function xaCompileAirToElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const cmod0 = xaAirPrepCmod(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const parLowerP = (al_bool((sb === null)) && al_bool((nF0 >= 160n)));
  const pfx = xaRtStreamPrefix();
  const sst0 = head(pfx);
  const rtdata = tail(pfx);
  const fastRaP = sb;
  const fpr = (
    (al_truthy(parLowerP) && (verifyP === null))
      ? (() => {
        const sr = xaAirLScanCmod(cmod0, topFn, null);
        if (al_truthy(xaAirErrP(sr))) {
          throw new Error(tail(sr));
        } else {
          const fnSigs = nth(0n, tail(sr));
          const dSp = xaAirSplitTopDefs(nth(1n, tail(sr)), topFn, null, null);
          const defs = head(dSp);
          const topDefs = tail(dSp);
          const nDefs = xaListLen(defs);
          const nworkers = 8n;
          const qd = al_div(nDefs, nworkers);
          const rd = al_mod(nDefs, nworkers);
          const cmodp = xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0));
          const cmodw = xaAirStripCmodWorker(cmodp, prof);
          const id0 = xaCmodXcmid(cmodp);
          const tasks = xaAirSplitFusedChunksLoop(defs, 0n, nworkers, qd, rd, id0, cmodw, fnSigs, fnLblMap0, topFn, prof, null);
          const resVec = pmapVec(xaAirParFusedChunk, tasks);
          const topCres = (
            (topDefs === null)
              ? null
              : xaAirParFusedChunk([
                nworkers,
                (id0 + ((nworkers + 1n) * 10000000n)),
                ((nworkers + 1n) * 1000000n),
                topDefs,
                cmodw,
                fnSigs,
                fnLblMap0,
                topFn,
                prof
              ])
          );
          const pos0 = head(sst0);
          const pad0 = xaAlign16Pad(pos0);
          const pos0a = al_wrap((pos0 + pad0));
          const acc0a = xaPushNops(pad0, nth(2n, sst0));
          const mpr = xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
          const cm1 = ((topCres === null) ? head(mpr) : xaAirMergeChunkCmod(topCres, head(mpr)));
          return [cm1, tail(mpr), ((topCres === null) ? null : sym("chunk")), topCres];
        }
      })()
      : (() => {
        const lres = (
          al_truthy(parLowerP)
            ? (() => {
              const pr = xaAirParLowerCmodOpts(cmod0, topFn, verifyP);
              return [null, head(pr), tail(pr)];
            })()
            : (() => {
              const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
              if (al_truthy(xaAirErrP(lr))) {
                throw new Error(tail(lr));
              } else {
                const hm = tail(lr);
                return [hm, xaAirModFuncs(hm), xaAirModData(hm)];
              }
            })()
        );
        const hmod = nth(0n, lres);
        const hfuncs0 = nth(1n, lres);
        const modData = nth(2n, lres);
        const nAirFns = xaListLen(hfuncs0);
        const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
        const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
        const dataMap = xaAirBuildDataMapLoop(modData, new Map());
        if (((sb === null) && (al_truthy(parLowerP) || (nAirFns >= 160n)))) {
          const modAttrs = (al_truthy(verifyP) ? ["target-independent"] : null);
          const vDataMap = (
            al_truthy(verifyP)
              ? (() => {
                const dmRes = xaAirVBuildDataMap(modData, new Map(), null);
                if ((tail(dmRes) === null)) {
                  return head(dmRes);
                } else {
                  throw new Error(xaAirDrvJoinErrs(reverse(tail(dmRes)), ""));
                }
              })()
              : null
          );
          const dataKinds = xaAirH2lBuildDataKinds(modData, new Map());
          const vctxH = (
            al_truthy(verifyP)
              ? (() => {
                const fmRes = xaAirBuildFnHdrMapLoop(hfuncs0, new Map(), null);
                if ((tail(fmRes) === null)) {
                  return [modAttrs, head(fmRes), vDataMap];
                } else {
                  throw new Error(xaAirDrvJoinErrs(reverse(tail(fmRes)), ""));
                }
              })()
              : null
          );
          const nworkers = 8n;
          const q = al_div(nAirFns, nworkers);
          const r = al_mod(nAirFns, nworkers);
          const tVhl = xaAirSplitChunksLoop(hfuncs0, 0n, nworkers, q, r, 0n, 1n, dataKinds, vctxH, null, null, null, null);
          const lfuncs0 = (() => {
            const lf0 = xaAirParFlattenVec(pmapVec(xaAirParVhlChunk, tVhl), 0n, null);
            if (al_truthy(verifyP)) {
              return xaAirLFixEffects(lf0);
            } else {
              return lf0;
            }
          })();
          const lfuncs = (
            (prof === null)
              ? lfuncs0
              : xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, null)
          );
          const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
          const vctx = (
            al_truthy(verifyP)
              ? (() => {
                const lfmRes = xaAirBuildFnHdrMapLoop(lfuncs, new Map(), null);
                if ((tail(lfmRes) === null)) {
                  return [modAttrs, head(lfmRes), vDataMap];
                } else {
                  throw new Error(xaAirDrvJoinErrs(reverse(tail(lfmRes)), ""));
                }
              })()
              : null
          );
          const cmodp = xaAirPreinternDataLoop(modData, cmod0b);
          const cmodw = xaAirStripCmodWorker(cmodp, prof);
          const id0 = xaCmodXcmid(cmodp);
          const nMain = xaListLen(head(fSp));
          const qm = al_div(nMain, nworkers);
          const rm = al_mod(nMain, nworkers);
          const tasks = xaAirSplitChunksLoop(head(fSp), 0n, nworkers, qm, rm, id0, 10000000n, cmodw, fnLblMap, dataMap, vctx, fastRaP, null);
          const resVec = pmapVec(xaAirParOptCompileChunk, tasks);
          const topCres = (
            (tail(fSp) === null)
              ? null
              : xaAirParOptCompileChunk([(id0 + ((nworkers + 1n) * 10000000n)), tail(fSp), cmodw, fnLblMap, dataMap, vctx, fastRaP])
          );
          const pos0 = head(sst0);
          const pad0 = xaAlign16Pad(pos0);
          const pos0a = al_wrap((pos0 + pad0));
          const acc0a = xaPushNops(pad0, nth(2n, sst0));
          const mpr = xaParMergeChunksOpts(resVec, 0n, cmodp, 4194304n, pos0a, nth(1n, sst0), acc0a, xaCmodXcmcold(cmodp), xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp), true);
          const cm1 = ((topCres === null) ? head(mpr) : xaAirMergeChunkCmod(topCres, head(mpr)));
          return [cm1, tail(mpr), ((topCres === null) ? null : sym("chunk")), topCres];
        } else {
          const noInl = al_bool((!(prof === null)));
          const lmod = (
            al_truthy(verifyP)
              ? xaAirOptVerifyHmodOpts(sb, hmod, noInl)
              : xaAirOptCompileHmodOpts(null, hmod, noInl)
          );
          const lfuncs0 = xaAirModFuncs(lmod);
          const lfuncs = (
            (prof === null)
              ? lfuncs0
              : xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, null)
          );
          const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), null, null);
          const mpr = xaAirCompileFnsLoop(head(fSp), fnLblMap, dataMap, cmod0b, fastRaP, sst0);
          const tpr = xaAirCompileTopIrs(tail(fSp), fnLblMap, dataMap, head(mpr), fastRaP, null);
          return [head(tpr), tail(mpr), ((tail(tpr) === null) ? null : sym("irs")), tail(tpr)];
        }
      })()
  );
  const cmod1 = xaCmodUpd(nth(0n, fpr), _code, null);
  const sst1 = nth(1n, fpr);
  const topKind = nth(2n, fpr);
  const topVal = nth(3n, fpr);
  const hmodIr = xaEmitStdlibHooksIn(cmod1);
  const hpr = xaStreamFlushMod(hmodIr, 4194304n, sst1);
  const ipr = xaAirCompileInitProgram(head(hpr), topFn, tail(hpr));
  const modf = head(ipr);
  const sstInit = tail(ipr);
  const sstf = (al_eq(topKind, sym("chunk")) ? xaAirAppendChunkCode(topVal, 4194304n, sstInit) : (al_eq(topKind, sym("irs")) ? xaAirStreamIrs(topVal, sstInit) : sstInit));
  const udata = xaBuildUserData(modf);
  return xaStreamFinishElf(sstf, rtdata, udata, 180224n);
}

/** x86-64 AIR-to-ELF64 entrypoint with caps, shaking, purity, `-O2`, contracts, and `--trace` (profiling off). */
/** @caps (!jit !io !try) */
export function xaCompileAirToElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaCompileAirToElfFullProf(forms, capsStr, shk, null, pure, o2, contracts, traceFn);
}

/** Default x86-64 AIR-to-ELF64 packed-binary entrypoint (`--caps all`, pure, `-O1`). */
/** @caps (!jit !io !try) */
export function xaCompileAirToElfPacked(forms: unknown): unknown {
  return xaCompileAirToElfFull(forms, "all", null, true, null, null, null);
}

/** Emit minimal static runtime `.data` symbols (`rt_str_empty`, `rt_val_empty_str`, `rt_val_t`) for M4a ELF binaries. */
export function xaAirM4aRtData(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(null, align8(), label("m4a_str_t_raw"), ascii("t"), zeroBytes(7n));
      const __th_2 = xaRtDataCstr("m4a_fl_dashdash", "--", __th_1);
      const __th_3 = xaRtDataCstr("m4a_fl_gcsize", "--gc-size", __th_2);
      const __th_4 = xaRtDataCstr("m4a_fl_gcs", "-s", __th_3);
      const __th_5 = xaRtDataCstr("m4a_fl_call", "--call", __th_4);
      const __th_6 = xaRtDataCstr("m4a_fl_profile", "--profile", __th_5);
      const __th_7 = xaRtDataCstr("m4a_fl_profjson", "--profile-json", __th_6);
      const __th_8 = xaAirM4bDataTstr("m4a_msg_nl", "\n", __th_7);
      const __th_9 = xaAirM4bDataTstr("m4a_msg_bad_call", "Unknown exported function", __th_8);
      const __th_10 = xaAirM4bDataTstr("m4a_msg_bad_cli", "Invalid CLI option\n", __th_9);
      const __th_11 = xaRtDataQ("rt_cli_envp", 0n, __th_10);
      const __th_12 = xaRtDataQ("m4a_opt_call_cstr", 0n, __th_11);
      const __th_13 = xaRtDataQ("m4a_opt_profile", 0n, __th_12);
      const __th_14 = xaRtDataQ("m4a_opt_profjson", 0n, __th_13);
      return xaAsmM4aTail(__th_14);
    })()
  );
}

/** Append the M4a static GC-root region (`rt_str_empty`, `rt_val_empty_str`, `m4a_static_roots_start`, `rt_val_t`). */
export function xaAsmM4aTail(acc: unknown): unknown {
  return xaAsm(
    acc,
    align8(),
    label("rt_str_empty"),
    quadData(6160n),
    quadData(0n),
    quadData(0n),
    label("rt_val_empty_str"),
    quadData(7n),
    label("m4a_static_roots_start"),
    label("rt_val_t"),
    quadData(7n)
  );
}

/** Emit the minimal M4a `_start` bootstrap (parsing `-s`/`--gc-size`, mmap TC+nursery, init, exit) and `rt_gc_entry`. */
export function xaAirM4aTrampolineIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("_start"),
      movRm(14n, 4n, 0n),
      leaRm(15n, 4n, 8n),
      movRr(2n, 14n),
      addRi(2n, 1n),
      shlRi(2n, 3n),
      addRr(2n, 15n),
      movRipr("rt_cli_envp", 2n),
      andRi(4n, -16n),
      movRi(3n, 4194304n),
      movRi(8n, 1n),
      label(".Lm4a_arg_lp"),
      cmpRr(8n, 14n),
      jcc("ge", ".Lm4a_arg_dn"),
      movRx64(9n, 15n, 8n),
      cmpRi(9n, 0n),
      jcc("e", ".Lm4a_arg_dn"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_dashdash"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lm4a_arg_dn"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_profile"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_arg_pj"),
      movRi(0n, 1n),
      movRipr("m4a_opt_profile", 0n),
      jmp(".Lm4a_arg_nx"),
      label(".Lm4a_arg_pj"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_profjson"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_arg_cl"),
      movRi(0n, 1n),
      movRipr("m4a_opt_profile", 0n),
      movRipr("m4a_opt_profjson", 0n),
      jmp(".Lm4a_arg_nx"),
      label(".Lm4a_arg_cl"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_call"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_arg_gc"),
      addRi(8n, 1n),
      cmpRr(8n, 14n),
      jcc("ge", ".Lm4a_bad_cli"),
      movRx64(0n, 15n, 8n),
      movRipr("m4a_opt_call_cstr", 0n),
      jmp(".Lm4a_arg_nx"),
      label(".Lm4a_arg_gc"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_gcsize"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lm4a_arg_sz"),
      movRr(7n, 9n),
      leaRip(6n, "m4a_fl_gcs"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_arg_nx"),
      label(".Lm4a_arg_sz"),
      addRi(8n, 1n),
      cmpRr(8n, 14n),
      jcc("ge", ".Lm4a_bad_cli"),
      movRx64(9n, 15n, 8n),
      cmpRi(9n, 0n),
      jcc("e", ".Lm4a_arg_dn"),
      movRi(0n, 0n),
      movRi(1n, 0n),
      label(".Lm4a_num_lp"),
      movzxRx8(2n, 9n, 1n),
      subRi(2n, 48n),
      cmpRi(2n, 0n),
      jcc("l", ".Lm4a_num_dn"),
      cmpRi(2n, 9n),
      jcc("g", ".Lm4a_num_dn"),
      imulRri(0n, 0n, 10n),
      addRr(0n, 2n),
      cmpRi(0n, 1073741824n),
      jcc("le", ".Lm4a_num_nx"),
      movRi(0n, 1073741824n),
      label(".Lm4a_num_nx"),
      addRi(1n, 1n),
      jmp(".Lm4a_num_lp"),
      label(".Lm4a_num_dn"),
      cmpRi(1n, 0n),
      jcc("e", ".Lm4a_arg_nx"),
      cmpRi(0n, 65536n),
      jcc("ae", ".Lm4a_num_ok"),
      movRi(0n, 65536n),
      label(".Lm4a_num_ok"),
      addRi(0n, 4095n),
      andRi(0n, -4096n),
      movRr(3n, 0n),
      label(".Lm4a_arg_nx"),
      addRi(8n, 1n),
      jmp(".Lm4a_arg_lp"),
      label(".Lm4a_arg_dn"),
      movRi(7n, 0n),
      movRi(6n, 131072n),
      movRi(2n, 3n),
      movRi(10n, 34n),
      movRi(8n, -1n),
      movRi(9n, 0n),
      movRi(0n, 9n),
      syscall(),
      cmpRi(0n, 0n),
      jcc("le", ".Lm4a_oom"),
      movRr(14n, 0n),
      movRi(7n, 4097n),
      movRr(6n, 14n),
      movRi(0n, 158n),
      syscall(),
      cmpRi(0n, 0n),
      jcc("l", ".Lm4a_oom"),
      movGsr(0n, 14n),
      movRi(7n, 0n),
      movRr(6n, 3n),
      movRi(2n, 3n),
      movRi(10n, 34n),
      movRi(8n, -1n),
      movRi(9n, 0n),
      movRi(0n, 9n),
      syscall(),
      cmpRi(0n, 0n),
      jcc("le", ".Lm4a_oom"),
      movRr(2n, 0n),
      addRr(2n, 3n),
      movGsr(16n, 0n),
      movGsr(24n, 2n),
      movGsr(32n, 3n),
      movRr(12n, 0n),
      movRr(13n, 2n),
      movRr(0n, 4n),
      subRi(0n, 6291456n),
      movGsr(504n, 0n),
      leaRip(0n, "m4a_static_roots_start"),
      movGsr(280n, 0n),
      leaRip(0n, "xa_const_globals_end"),
      movGsr(288n, 0n),
      leaRip(0n, "rt_str_empty"),
      addRi(0n, 2n),
      movRipr("rt_val_empty_str", 0n),
      movRi(5n, 0n),
      movRi(3n, 7n),
      movRi(14n, 7n),
      movRi(15n, 7n),
      call("rt_cli_env_telemetry"),
      testRi(0n, 2n),
      jcc("e", ".Lm4a_env_noprof"),
      movRi(1n, 1n),
      movRipr("m4a_opt_profile", 1n),
      movRipr("m4a_opt_profjson", 1n),
      label(".Lm4a_env_noprof"),
      leaRip(7n, "m4a_str_t_raw"),
      movRi(6n, 1n),
      call("rt_intern_buf"),
      movRipr("rt_val_t", 0n),
      call("xa_init_program"),
      movRrip(0n, "m4a_opt_call_cstr"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_after_call"),
      call("m4a_run_call"),
      label(".Lm4a_after_call"),
      movRrip(0n, "m4a_opt_profile"),
      movRrip(1n, "m4a_opt_profjson"),
      orRr(0n, 1n),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_exit0"),
      movRr(7n, 1n),
      call("rt_print_profile"),
      label(".Lm4a_exit0"),
      movRi(7n, 0n),
      movRi(0n, 231n),
      syscall(),
      label(".Lm4a_bad_cli"),
      movRi(7n, 2n),
      leaRip(6n, "m4a_msg_bad_cli"),
      addRi(6n, 16n),
      movRi(2n, 19n),
      movRi(0n, 1n),
      syscall(),
      movRi(7n, 2n),
      movRi(0n, 231n),
      syscall(),
      label(".Lm4a_oom"),
      movRi(7n, 1n),
      movRi(0n, 231n),
      syscall(),
      label("m4a_cstr_eq"),
      movRi(2n, 0n),
      label(".Lm4a_ce_lp"),
      movzxRx8(0n, 7n, 2n),
      movzxRx8(1n, 6n, 2n),
      cmpRr(0n, 1n),
      jcc("ne", ".Lm4a_ce_no"),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_ce_yes"),
      addRi(2n, 1n),
      jmp(".Lm4a_ce_lp"),
      label(".Lm4a_ce_yes"),
      movRi(0n, 1n),
      ret(),
      label(".Lm4a_ce_no"),
      movRi(0n, 0n),
      ret(),
      label("m4a_run_call"),
      push(5n),
      movRr(5n, 4n),
      pushI(0n),
      subRi(4n, 8n),
      leaRip(8n, "xa_exports_table"),
      label(".Lm4a_fe_lp"),
      movRm(7n, 8n, 0n),
      cmpRi(7n, 0n),
      jcc("e", ".Lm4a_fe_miss"),
      movRrip(6n, "m4a_opt_call_cstr"),
      call("m4a_cstr_eq"),
      cmpRi(0n, 0n),
      jcc("ne", ".Lm4a_fe_hit"),
      addRi(8n, 24n),
      jmp(".Lm4a_fe_lp"),
      label(".Lm4a_fe_miss"),
      leaRip(7n, "m4a_msg_bad_call"),
      addRi(7n, 2n),
      call("rt_fatal_str"),
      label(".Lm4a_fe_hit"),
      movRm(0n, 8n, 16n),
      cmpRi(0n, 0n),
      jcc("e", ".Lm4a_fe_ar_ok"),
      call("rt_err_arity"),
      label(".Lm4a_fe_ar_ok"),
      movRm(10n, 8n, 8n),
      movRm(11n, 10n, 8n),
      addRi(10n, 4n),
      callR(11n),
      movRr(7n, 0n),
      call("rt_b_format_sexp"),
      movRi(7n, 1n),
      movRr(6n, 0n),
      call("rt_write_cstr"),
      movRi(7n, 1n),
      leaRip(6n, "m4a_msg_nl"),
      addRi(6n, 2n),
      call("rt_write_cstr"),
      movRr(4n, 5n),
      pop(5n),
      ret(),
      label("rt_gc_entry"),
      push(5n),
      movRr(5n, 4n),
      pushI(3n),
      push(3n),
      push(14n),
      push(15n),
      call("rt_gc_run"),
      pop(15n),
      pop(14n),
      pop(3n),
      addRi(4n, 8n),
      pop(5n),
      ret(),
      xaAirRtEmitTailGuardX64Onto
    )
  );
}

/** Peephole-optimize and stream compiled M4a AIR core-runtime IR lists into the streaming assembler. */
export function xaAirM4aStreamRtIrs(irs: unknown, cmod: unknown, sst: unknown): unknown {
  if ((irs === null)) {
    return cons(cmod, sst);
  } else {
    const opt = xaPeepholeForMod(head(irs), cmod);
    const nsst = xaStreamAddIr(opt, 4194304n, sst);
    return xaAirM4aStreamRtIrs(tail(irs), cmod, nsst);
  }
}

/** Compile `xa_init_program` for M4a standalone AIR-runtime ELF binaries with odd-slot 16-byte stack alignment. */
export function xaAirM4aCompileInitProgram(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const rq = xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0);
  const ctx2 = head(rq);
  const qmod1 = tail(rq);
  const quocode = reverse(xaCmodXcmcode(qmod1));
  const smod0 = xaCmodUpd(qmod1, _code, null);
  const smod1 = xaInitSymsLoop(reverse(xaCmodXcmsymord(smod0)), smod0);
  const smod2 = xaInitBigsLoop(reverse(xaCmodXcmbigord(smod1)), smod1);
  const symbigcode = reverse(xaCmodXcmcode(smod2));
  const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const buf = xaAsm(null, label("xa_init_program"));
  const buf_2 = xaRtProWith(nslots, 0n, buf);
  const buf_3 = xaRevPrepend(symbigcode, buf_2);
  const buf_4 = xaRevPrepend(quocode, buf_3);
  const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
  const tpr = xaEmitInitTopcode(topcode, null, smod2, buf_4);
  const smod2b = tail(tpr);
  const buf_5 = xaRtEpiOnto(head(tpr));
  const opt = xaPeepholeForMod(reverse(buf_5), smod2b);
  const sst2 = xaStreamAddIr(opt, 4194304n, sst);
  const smod3 = xaCmodUpd(smod2b, _code, null);
  return cons(smod3, sst2);
}

/** True if a relocation names a runtime symbol that the minimal M4a image does not define. */
export function xaAirM4aMissingRtLabelP(lbl: unknown, tbl: unknown): unknown {
  return (
    stringp(lbl) &&
    (
      al_bool((al_len(lbl) >= 3n)) &&
      (al_equal(al_sub(lbl, 0n, 3n), "rt_") && al_bool((xaLblGetVal(lbl, tbl) === null)))
    )
  );
}

/** Scan the serial M4a code stream's deferred rel32/RIP-relative references. */
export function xaAirM4aMissingCodeRtP(revCode: unknown, tbl: unknown): unknown {
  if ((revCode === null)) {
    return null;
  } else {
    const chunk = head(revCode);
    if ((pairp(chunk) && al_truthy(xaAirM4aMissingRtLabelP(head(chunk), tbl)))) {
      return true;
    } else {
      return xaAirM4aMissingCodeRtP(tail(revCode), tbl);
    }
  }
}

/** Include absolute runtime relocations in static closure and export data. */
export function xaAirM4aMissingDataRtP(data: unknown, tbl: unknown): unknown {
  if ((data === null)) {
    return null;
  } else {
    const ins = head(data);
    if ((al_equal(head(ins), 47n) && al_truthy(xaAirM4aMissingRtLabelP(nth(1n, ins), tbl)))) {
      return true;
    } else {
      return xaAirM4aMissingDataRtP(tail(data), tbl);
    }
  }
}

/**
 * Keep the historical small runtime for core-only binaries; link the shared full runtime on demand.
 * Inspect emitted relocations rather than maintaining a separate list of AIR-lowering dependencies.
 */
/** @caps (!jit !try) */
export function xaAirM4aFinishElf(sst: unknown, rtdata: unknown, udata: unknown, cmod: unknown, prof: unknown): unknown {
  const rt = xaNormInsts(rtdata);
  const user = xaNormInsts(udata);
  const tbl = xaAirM4bCollectDataLbls(user, xaAirM4bCollectDataLbls(rt, nth(1n, sst)));
  if ((al_truthy(xaAirM4aMissingCodeRtP(nth(2n, sst), tbl)) ||
    al_truthy(xaAirM4aMissingDataRtP(rt, tbl)) ||
    al_truthy(xaAirM4aMissingDataRtP(user, tbl)))) {
    return xaCompileAirM4bCmodElf(cmod, prof);
  } else {
    return xaStreamFinishElf(sst, rt, user, 0n);
  }
}

/**
 * Compile forms into a self-contained M4a x86-64 ELF64 binary, honoring
 * `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4aElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const cmod0 = xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const sst0 = xaStreamNew(176n, null);
  const sst1 = xaStreamAddIr(xaAirM4aTrampolineIr(), 4194304n, sst0);
  const rtMod = xaAirRtCoreMod("x86-64");
  const rtFnLblMap = xaAirRtCoreFnLblMap();
  const rtRes = xaBeX64CompileModFullOpts(rtMod, rtFnLblMap, cmod0b, null, true, null, null);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtIrs = nth(0n, rtPl);
  const cmod0c = nth(1n, rtPl);
  const rpr = xaAirM4aStreamRtIrs(rtIrs, cmod0c, sst1);
  const cmod0d = head(rpr);
  const sst2 = tail(rpr);
  const rtdata = xaAirM4aRtData();
  const noInl = (al_bool((!(prof === null))) || al_bool((!(xaCmodTraceFn(cmod0) === null))));
  const lmod = xaAirOptCompileHmodOpts(null, hmod, noInl);
  const lfuncs0 = xaAirModFuncs(lmod);
  const lfuncs = (
    (prof === null)
      ? lfuncs0
      : xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0d), topFn, null)
  );
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), null, null);
  const fpr = xaAirCompileFnsLoop(head(fSp), fnLblMap, dataMap, cmod0d, null, sst2);
  const cmod1 = xaCmodUpd(head(fpr), _code, null);
  const sst3 = tail(fpr);
  const tpr = xaAirCompileTopIrs(tail(fSp), fnLblMap, dataMap, cmod1, null, null);
  const ipr = xaAirM4aCompileInitProgram(head(tpr), topFn, sst3);
  const modf = head(ipr);
  const sstf = xaAirStreamIrs(tail(tpr), tail(ipr));
  const udata = xaBuildUserData(modf);
  return xaAirM4aFinishElf(sstf, rtdata, udata, cmod0, prof);
}

/** Default-option M4a build (no profiling, contracts, or tracing). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4aElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaCompileAirM4aElfFullProf(forms, capsStr, shk, null, pure, o2, null, null);
}

/** Compile forms into a packed shaken M4a AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4aElfPacked(forms: unknown): unknown {
  return xaCompileAirM4aElfFull(forms, "all", true, true, null);
}

/** Compile forms into a hex-encoded M4a AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4aElf(forms: unknown): unknown {
  const packed = xaCompileAirM4aElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
}

/** Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
}

/** Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaBeA64BuildElfFromAir(forms, capsStr, shk, pure, o2);
}

/** Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElfPacked(forms: unknown): unknown {
  return xaBeA64CompileElfPacked(forms);
}

/** Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex. */
/** @caps (!jit !io !try) */
export function xaCompileAirA64ToElf(forms: unknown): unknown {
  const packed = xaCompileAirA64ToElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
}

/** Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages. */
export function xaAirM4bDataTstr(lbl: unknown, sval: unknown, acc: unknown): unknown {
  const slen = al_len(sval);
  const rawlen = (17n + slen);
  const pad8 = xaAlign8Pad(rawlen);
  const aligned = (rawlen + pad8);
  const hdr = ((aligned * 256n) + 16n);
  const zpad = (1n + pad8);
  return xaAsm(acc, align8(), label(lbl), quadData(hdr), quadData(slen), ascii(sval), zeroBytes(zpad));
}

/** Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`. */
export function xaAirM4bDataBclos(refs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const clbl = head(refs);
    const hit = xaSbGet(clbl, tbl);
    if ((hit === null)) {
      return xaAirM4bDataBclos(tail(refs), tbl, acc);
    } else {
      const spec = tail(hit);
      const flbl = nth(0n, spec);
      const arity = nth(1n, spec);
      return xaAirM4bDataBclos(tail(refs), tbl, xaRtDataBclo(clbl, flbl, arity, acc));
    }
  }
}

/** Emit a labeled zero-initialized byte block of size `n` in M4b `.data`. */
export function xaAirM4bDataZ(lbl: unknown, n: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), zeroBytes(n));
}

/** Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b. */
export function xaAirM4bRtDataScalars(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataQ("rt_cli_argc", 0n, __th_1);
  const __th_3 = xaRtDataQ("rt_cli_argv", 0n, __th_2);
  const __th_4 = xaRtDataQ("rt_cli_envp", 0n, __th_3);
  const __th_5 = xaRtDataQ("rt_main_stk_limit", 0n, __th_4);
  const __th_6 = xaRtDataQ("rt_const_frozen", 0n, __th_5);
  const __th_7 = xaRtDataQ("rt_perm_lock", 0n, __th_6);
  const __th_8 = xaRtDataQ("rt_perm_ptr", 0n, __th_7);
  const __th_9 = xaRtDataQ("rt_perm_end", 0n, __th_8);
  const __th_10 = xaRtDataQ("rt_sym_lock", 0n, __th_9);
  const __th_11 = xaRtDataQ("rt_hash_seed", 0n, __th_10);
  const __th_12 = xaRtDataQ("rt_semi_size", 33554432n, __th_11);
  const __th_13 = xaRtDataQ("rt_multicore_active", 0n, __th_12);
  const __th_14 = xaRtDataQ("rt_weak_swept", 0n, __th_13);
  const __th_15 = xaRtDataQ("rt_node_id", 0n, __th_14);
  const __th_16 = xaRtDataQ("rt_next_local_id", 2n, __th_15);
  const __th_17 = xaRtDataQ("rt_actor_lock", 0n, __th_16);
  const __th_18 = xaRtDataQ("rt_mon_fl_lock", 0n, __th_17);
  const __th_19 = xaRtDataQ("rt_mon_freelist", 0n, __th_18);
  const __th_20 = xaRtDataQ("rt_msg_slab_lock", 0n, __th_19);
  const __th_21 = xaRtDataQ("rt_msg_slab_head", 0n, __th_20);
  const __th_22 = xaRtDataQ("rt_msg_slab_cnt", 0n, __th_21);
  const __th_23 = xaRtDataQ("rt_xf_blk_lock", 0n, __th_22);
  const __th_24 = xaAirM4bDataZ("rt_xf_blk_head", 40n, __th_23);
  const __th_25 = xaAirM4bDataZ("rt_xf_blk_cnt", 40n, __th_24);
  const __th_26 = xaRtDataQ("rt_dead_thr_lock", 0n, __th_25);
  const __th_27 = xaRtDataQ("rt_dead_thr_head", 0n, __th_26);
  const __th_28 = xaRtDataQ("rt_pool_lock", 0n, __th_27);
  const __th_29 = xaRtDataQ("rt_pool_inited", 0n, __th_28);
  const __th_30 = xaRtDataQ("rt_pool_nworkers", 0n, __th_29);
  const __th_31 = xaRtDataQ("rt_pool_wake_seq", 0n, __th_30);
  const __th_32 = xaRtDataQ("rt_pool_l0_lock", 0n, __th_31);
  const __th_33 = xaRtDataQ("rt_pool_l0_job", 0n, __th_32);
  const __th_34 = xaRtDataQ("rt_pool_l0_gen", 0n, __th_33);
  const __th_35 = xaRtDataQ("rt_pool_l0_done", 0n, __th_34);
  const __th_36 = xaRtDataQ("rt_pool_l0_scratch", 0n, __th_35);
  const __th_37 = xaRtDataQ("rt_pool_l1_lock", 0n, __th_36);
  const __th_38 = xaRtDataQ("rt_pool_l1_job", 0n, __th_37);
  const __th_39 = xaRtDataQ("rt_pool_l1_done", 0n, __th_38);
  const __th_40 = xaRtDataQ("rt_pool_l1_helpers", 0n, __th_39);
  const __th_41 = xaRtDataQ("rt_pool_fut_lock", 0n, __th_40);
  const __th_42 = xaRtDataQ("rt_pool_fut_ring", 0n, __th_41);
  const __th_43 = xaRtDataQ("rt_pool_fut_head", 0n, __th_42);
  const __th_44 = xaRtDataQ("rt_pool_fut_tail", 0n, __th_43);
  const __th_45 = xaRtDataQ("rt_peer_lock", 0n, __th_44);
  const __th_46 = xaRtDataQ("rt_listen_fd", -1n, __th_45);
  const __th_47 = xaRtDataQ("rt_listen_port", 0n, __th_46);
  const __th_48 = xaRtDataQ("rt_tcp_conn_cnt", 0n, __th_47);
  const __th_49 = xaRtDataQ("rt_remote_pend", 0n, __th_48);
  const __th_50 = xaRtDataQ("rt_cpend_next", 0n, __th_49);
  const __th_51 = xaRtDataQ("rt_hs_next", 0n, __th_50);
  const __th_52 = xaRtDataQ("rt_ux_fd_lock", 0n, __th_51);
  const __th_53 = xaRtDataQ("rt_ux_fd_generation", 0n, __th_52);
  const __th_54 = xaRtDataQ("rt_proc_lock", 0n, __th_53);
  const __th_55 = xaRtDataQ("rt_proc_generation", 0n, __th_54);
  const __th_56 = xaRtDataQ("rt_rl_stdin_poison", 0n, __th_55);
  const __th_57 = xaRtDataQ("rt_opt_sbworker", 0n, __th_56);
  const __th_58 = xaRtDataQ("m4b_opt_call_cstr", 0n, __th_57);
  const __th_59 = xaRtDataQ("m4b_opt_out_cstr", 0n, __th_58);
  const __th_60 = xaRtDataQ("m4b_opt_outelf_cstr", 0n, __th_59);
  const __th_61 = xaRtDataQ("m4b_opt_outelfhex_cstr", 0n, __th_60);
  const __th_62 = xaRtDataQ("m4b_opt_jit_cstr", 0n, __th_61);
  const __th_63 = xaRtDataQ("m4b_opt_bench", 0n, __th_62);
  const __th_64 = xaRtDataQ("m4b_opt_gcstats", 0n, __th_63);
  const __th_65 = xaRtDataQ("m4b_opt_raw", 0n, __th_64);
  const __th_66 = xaRtDataQ("m4b_opt_fmtprog", 0n, __th_65);
  const __th_67 = xaRtDataQ("m4b_opt_profile", 0n, __th_66);
  const __th_68 = xaRtDataQ("m4b_opt_profjson", 0n, __th_67);
  const __th_69 = xaRtDataQ("m4b_opt_compd", 0n, __th_68);
  const __th_70 = xaRtDataQ("m4b_opt_rinit", 0n, __th_69);
  const __th_71 = xaRtDataQ("m4b_opt_rstep", 0n, __th_70);
  const __th_72 = xaRtDataQ("m4b_opt_rreply", 0n, __th_71);
  const __th_73 = xaRtDataQ("m4b_opt_tsep", 0n, __th_72);
  const __th_74 = xaRtDataQ("m4b_opt_sfile", 0n, __th_73);
  const __th_75 = xaRtDataQ("rt_has_avx2_fma", 0n, __th_74);
  const __th_76 = xaRtDataQ("rt_has_sha_ni", 0n, __th_75);
  const __th_77 = xaRtDataQ("rt_nur_rsv_base", 0n, __th_76);
  return xaRtDataQ("rt_nur_rsv_end", 0n, __th_77);
}

/** Emit CLI flag C-strings and tagged runtime error/bench/GC-stats messages for M4b. */
export function xaAirM4bRtDataCstrs(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaRtDataCstr("m4b_str_t_raw", "t", __th_1);
  const __th_3 = xaRtDataCstr("m4b_str_ok_raw", "ok", __th_2);
  const __th_4 = xaRtDataCstr("m4b_str_err_raw", "err", __th_3);
  const __th_5 = xaRtDataCstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4);
  const __th_6 = xaRtDataCstr("m4b_fl_dashdash", "--", __th_5);
  const __th_7 = xaRtDataCstr("m4b_fl_gcsize", "--gc-size", __th_6);
  const __th_8 = xaRtDataCstr("m4b_fl_gcthresh", "--gc-thresh", __th_7);
  const __th_9 = xaRtDataCstr("m4b_fl_gcs", "-s", __th_8);
  const __th_10 = xaRtDataCstr("m4b_fl_sbworker", "--sandbox-worker", __th_9);
  const __th_11 = xaRtDataCstr("m4b_fl_call", "--call", __th_10);
  const __th_12 = xaRtDataCstr("m4b_fl_arg", "--arg", __th_11);
  const __th_13 = xaRtDataCstr("m4b_fl_intarg", "--int-arg", __th_12);
  const __th_14 = xaRtDataCstr("m4b_fl_args", "--args", __th_13);
  const __th_15 = xaRtDataCstr("m4b_fl_filearg", "--file-arg", __th_14);
  const __th_16 = xaRtDataCstr("m4b_fl_filearg2", "--file-arg2", __th_15);
  const __th_17 = xaRtDataCstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_16);
  const __th_18 = xaRtDataCstr("m4b_fl_alnmanifest", "--aln-manifest", __th_17);
  const __th_19 = xaRtDataCstr("m4b_fl_out", "--out", __th_18);
  const __th_20 = xaRtDataCstr("m4b_fl_outelf", "--out-elf", __th_19);
  const __th_21 = xaRtDataCstr("m4b_fl_outelfhex", "--out-elf-hex", __th_20);
  const __th_22 = xaRtDataCstr("m4b_fl_jitaln", "--jit-aln", __th_21);
  const __th_23 = xaRtDataCstr("m4b_fl_bench", "--bench", __th_22);
  const __th_24 = xaRtDataCstr("m4b_fl_gcstats", "--gc-stats", __th_23);
  const __th_25 = xaRtDataCstr("m4b_fl_raw", "--raw", __th_24);
  const __th_26 = xaRtDataCstr("m4b_fl_fmtprog", "--format-program", __th_25);
  const __th_27 = xaRtDataCstr("m4b_fl_profile", "--profile", __th_26);
  const __th_28 = xaRtDataCstr("m4b_fl_profjson", "--profile-json", __th_27);
  const __th_29 = xaRtDataCstr("m4b_fl_compd", "--compile-daemon", __th_28);
  const __th_30 = xaRtDataCstr("m4b_fl_rinit", "--repl-init", __th_29);
  const __th_31 = xaRtDataCstr("m4b_fl_rstep", "--repl-step", __th_30);
  const __th_32 = xaRtDataCstr("m4b_fl_rreply", "--repl-reply", __th_31);
  const __th_33 = xaRtDataCstr("m4b_fl_tsep", "--turn-sep", __th_32);
  const __th_34 = xaRtDataCstr("m4b_fl_sfile", "--script-file", __th_33);
  const __th_35 = xaRtDataCstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_34);
  const __th_36 = xaAirM4bDataTstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_35);
  const __th_37 = xaAirM4bDataTstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_36);
  const __th_38 = xaAirM4bDataTstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_37);
  const __th_39 = xaAirM4bDataTstr("m4b_msg_bad_call", "Unknown exported function\n", __th_38);
  const __th_40 = xaAirM4bDataTstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_39);
  const __th_41 = xaAirM4bDataTstr("m4b_msg_nl", "\n", __th_40);
  const __th_42 = xaAirM4bDataTstr("m4b_msg_dot", ".", __th_41);
  const __th_43 = xaAirM4bDataTstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_42);
  const __th_44 = xaAirM4bDataTstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_43);
  const __th_45 = xaAirM4bDataTstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_44);
  const __th_46 = xaAirM4bDataTstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_45);
  const __th_47 = xaAirM4bDataTstr("m4b_msg_gc_minor", " MINOR=", __th_46);
  const __th_48 = xaAirM4bDataTstr("m4b_msg_gc_major", " MAJOR=", __th_47);
  return xaAirM4bDataTstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_48);
}

/** Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table. */
export function xaAirM4bRtJsymStrs(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaAirM4bRtJsymStrs(tail(syms), (idx + 1n), xaRtDataCstr(("rt_js_" + String(idx)), head(syms), acc));
  }
}

/** Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`. */
export function xaAirM4bRtJsymEnts(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return xaAsm(acc, quadData(0n), quadData(0n));
  } else {
    const lbl = ("rt_js_" + String(idx));
    return xaAsm(acc, quadLabel(lbl), quadLabel(head(syms)), xaAirM4bRtJsymEnts(tail(syms), (idx + 1n)));
  }
}

/**
 * Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
 * AIR x86-64 JIT, never the legacy codegen) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
 */
export function xaAirM4bRtSymtabOnto(jitSyms: unknown, acc: unknown): unknown {
  if ((jitSyms === null)) {
    return xaAsm(acc, label("rt_jit_symtab"), quadData(0n), quadData(0n));
  } else {
    const acc1 = xaAsm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zeroBytes(1n), align8());
    const __th_1 = acc1;
    const __th_2 = xaAirM4bRtJsymStrs(jitSyms, 0n, __th_1);
    const __th_3 = xaAsmLbl("rt_jit_symtab", __th_2);
    const __th_4 = xaOp1("quad-label", "rt_js_arch", __th_3);
    const __th_5 = xaOp1("quad-data", 1n, __th_4);
    return xaAirM4bRtJsymEnts(jitSyms, 0n, __th_5);
  }
}

/** Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper). */
export function xaAsmLbl(nm: unknown, acc: unknown): unknown {
  return cons([0n, nm], acc);
}

/** Record all string-named label definitions from an IR data list into an assembler label table. */
export function xaAirM4bCollectDataLbls(xs: unknown, tbl: unknown): unknown {
  if ((xs === null)) {
    return tbl;
  } else {
    const f = head(xs);
    if ((pairp(f) && al_equal(head(f), 0n) && stringp(nth(1n, f)))) {
      return xaAirM4bCollectDataLbls(tail(xs), xaLblPut(nth(1n, f), true, tbl));
    } else {
      return xaAirM4bCollectDataLbls(tail(xs), tbl);
    }
  }
}

/** Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab. */
export function xaAirM4bRtDataOpts(bcloRefs: unknown, jitSyms: unknown): unknown {
  const __th_1 = xaAsm(
    null,
    align8(),
    label("rt_static_roots_start"),
    label("rt_val_t"),
    quadData(7n),
    label("rt_val_empty_str"),
    quadData(7n),
    label("rt_user_cli_list"),
    quadData(7n),
    label("rt_cli_call_args"),
    quadData(7n),
    label("rt_static_roots_end"),
    label("rt_str_empty"),
    quadData(6160n),
    quadData(0n),
    quadData(0n),
    label("m4b_bench_ts0"),
    zeroBytes(16n),
    label("m4b_bench_ts1"),
    zeroBytes(16n),
    label("rt_sym_buckets"),
    zeroBytes(8n),
    label("rt_actor_buckets"),
    zeroBytes(8192n),
    label("rt_pool_l0_inline_job"),
    zeroBytes(2112n),
    label("rt_pool_l1_inline_job"),
    zeroBytes(320n),
    label("rt_peer_buckets"),
    zeroBytes(2048n),
    label("rt_conn_pend"),
    zeroBytes(2048n),
    label("rt_hs_slots"),
    zeroBytes(256n),
    label("rt_unix_fd_tab"),
    zeroBytes(32768n),
    label("rt_proc_tab"),
    zeroBytes(2048n),
    align8(),
    label("m4b_shani_shuf"),
    xaRtActEmitU32sOnto([66051n, 67438087n, 134810123n, 202182159n]),
    label("m4b_shani_k32"),
    xaRtActEmitU32sOnto(xaRtActShaKList()),
    align8()
  );
  const __th_2 = xaAirM4bRtDataScalars(__th_1);
  const __th_3 = xaAirM4bRtDataCstrs(__th_2);
  const __th_4 = xaAirM4bDataBclos(bcloRefs, xaAirRtBcloTable(), __th_3);
  const __th_5 = xaAirM4bRtSymtabOnto(jitSyms, __th_4);
  return reverse(__th_5);
}

/** Assemble M4b runtime `.data` without a JIT symbol table. */
export function xaAirM4bRtData(bcloRefs: unknown): unknown {
  return xaAirM4bRtDataOpts(bcloRefs, null);
}

/** Emit the M4b `_start` entry: pre-scan GC/worker flags, mmap TC+nursery, detect CPU features, run init, dispatch `xa-cli-main` or `--call`. */
export function xaAirM4bTrampStartIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("_start"),
    movRm(7n, 4n, 0n),
    leaRm(6n, 4n, 8n),
    movRipr("rt_cli_argc", 7n),
    movRipr("rt_cli_argv", 6n),
    movRr(2n, 7n),
    addRi(2n, 1n),
    shlRi(2n, 3n),
    addRr(2n, 6n),
    movRipr("rt_cli_envp", 2n),
    andRi(4n, -16n),
    movRi(15n, 1n),
    label(".Lm4b_pre_lp"),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(15n, 8n),
    jcc("ge", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_pre_dn"),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_sbworker"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_pre_gc"),
    movRi(0n, 1n),
    movRipr("rt_opt_sbworker", 0n),
    jmp(".Lm4b_pre_nx"),
    label(".Lm4b_pre_gc"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcsize"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_gcsz"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcthresh"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_pre_gcsz"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    leaRip(6n, "m4b_fl_gcs"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_pre_nx"),
    label(".Lm4b_pre_gcsz"),
    addRi(15n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(15n, 8n),
    jcc("ge", ".Lm4b_pre_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 15n),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_pre_dn"),
    movRi(0n, 0n),
    movRi(1n, 0n),
    label(".Lm4b_num_lp"),
    movzxRx8(2n, 7n, 1n),
    cmpRi(2n, 0n),
    jcc("e", ".Lm4b_num_dn"),
    subRi(2n, 48n),
    cmpRi(2n, 0n),
    jcc("l", ".Lm4b_pre_nx"),
    cmpRi(2n, 9n),
    jcc("g", ".Lm4b_pre_nx"),
    imulRri(0n, 0n, 10n),
    addRr(0n, 2n),
    cmpRi(0n, 1073741824n),
    jcc("le", ".Lm4b_num_nx"),
    movRi(0n, 1073741824n),
    label(".Lm4b_num_nx"),
    addRi(1n, 1n),
    jmp(".Lm4b_num_lp"),
    label(".Lm4b_num_dn"),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_pre_nx"),
    cmpRi(0n, 65536n),
    jcc("ae", ".Lm4b_num_ok"),
    movRi(0n, 65536n),
    label(".Lm4b_num_ok"),
    addRi(0n, 4095n),
    andRi(0n, -4096n),
    movRipr("rt_semi_size", 0n),
    label(".Lm4b_pre_nx"),
    addRi(15n, 1n),
    jmp(".Lm4b_pre_lp"),
    label(".Lm4b_pre_dn"),
    movRi(7n, 0n),
    movRi(6n, 131072n),
    movRi(2n, 3n),
    movRi(10n, 34n),
    movRi(8n, -1n),
    movRi(9n, 0n),
    movRi(0n, 9n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_oom"),
    movRr(14n, 0n),
    movRi(7n, 4097n),
    movRr(6n, 14n),
    movRi(0n, 158n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("l", ".Lm4b_oom"),
    movGsr(0n, 14n),
    movRi(11n, 7n),
    movGsr(65480n, 11n),
    movRrip(3n, "rt_semi_size"),
    movRr(7n, 3n),
    call("rt_w1s_init_heap"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_oom"),
    movRr(2n, 0n),
    addRr(2n, 3n),
    movGsr(16n, 0n),
    movGsr(24n, 2n),
    movGsr(32n, 3n),
    movRr(12n, 0n),
    movRr(13n, 2n),
    movRr(0n, 4n),
    subRi(0n, 6291456n),
    movGsr(504n, 0n),
    leaRip(0n, "rt_str_empty"),
    addRi(0n, 2n),
    movRipr("rt_val_empty_str", 0n),
    movRi(5n, 0n),
    movRi(3n, 7n),
    movRi(14n, 7n),
    movRi(15n, 7n),
    call("rt_sigaction_ign_pipe"),
    call("rt_init_main_stk"),
    call("m4b_detect_cpu_features"),
    call("rt_cli_env_telemetry"),
    testRi(0n, 1n),
    jcc("e", ".Lm4b_env_nogc"),
    movRi(1n, 1n),
    movRipr("m4b_opt_gcstats", 1n),
    label(".Lm4b_env_nogc"),
    testRi(0n, 2n),
    jcc("e", ".Lm4b_env_noprof"),
    movRi(1n, 1n),
    movRipr("m4b_opt_profile", 1n),
    movRipr("m4b_opt_profjson", 1n),
    label(".Lm4b_env_noprof"),
    leaRip(7n, "m4b_str_t_raw"),
    movRi(6n, 1n),
    call("rt_intern_buf"),
    movRipr("rt_val_t", 0n),
    call("m4b_parse_cli_dashdash"),
    call("xa_init_program"),
    call("rt_freeze_const_globals"),
    movRrip(0n, "rt_opt_sbworker"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_chk_climain"),
    jmp("rt_sandbox_worker_main"),
    label(".Lm4b_chk_climain"),
    leaRip(7n, "xa_exports_table"),
    leaRip(6n, "m4b_cstr_xa_cli_main"),
    call("rt_find_export"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_nocli"),
    movRr(7n, 0n),
    movRi(6n, 0n),
    movRr(2n, 4n),
    call("rt_call_clo"),
    movRr(14n, 0n),
    movRrip(0n, "m4b_opt_profile"),
    movRrip(1n, "m4b_opt_profjson"),
    orRr(0n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_climain_gc"),
    movRr(7n, 1n),
    call("rt_print_profile"),
    label(".Lm4b_climain_gc"),
    movRrip(0n, "m4b_opt_gcstats"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_climain_exit"),
    call("m4b_print_gc_stats"),
    label(".Lm4b_climain_exit"),
    movRi(7n, 0n),
    testRi(14n, 7n),
    jcc("ne", ".Lm4b_do_exit"),
    movRr(7n, 14n),
    sarRi(7n, 3n),
    jmp(".Lm4b_do_exit"),
    label(".Lm4b_nocli"),
    call("rt_cli_validate_flags"),
    call("m4b_run_cli_call"),
    movRrip(0n, "m4b_opt_profile"),
    movRrip(1n, "m4b_opt_profjson"),
    orRr(0n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_nocli_gc"),
    movRr(7n, 1n),
    call("rt_print_profile"),
    label(".Lm4b_nocli_gc"),
    movRrip(0n, "m4b_opt_gcstats"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_exit0"),
    call("m4b_print_gc_stats"),
    label(".Lm4b_exit0"),
    movRi(7n, 0n),
    label(".Lm4b_do_exit"),
    movRi(0n, 231n),
    syscall(),
    label(".Lm4b_oom"),
    movRi(7n, 1n),
    movRi(0n, 231n),
    syscall()
  );
}

/** Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser). */
export function xaAirM4bTrampCliHelpersIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("m4b_detect_cpu_features"),
    push(3n),
    movRi(0n, 0n),
    movRipr("rt_has_avx2_fma", 0n),
    movRipr("rt_has_sha_ni", 0n),
    cpuid(),
    movRr(8n, 0n),
    cmpRi(8n, 7n),
    jcc("b", ".Lm4b_cpu_done"),
    movRi(0n, 1n),
    cpuid(),
    movRr(9n, 1n),
    movRr(10n, 9n),
    andRi(10n, 402657280n),
    cmpRi(10n, 402657280n),
    jcc("ne", ".Lm4b_cpu_chk_shani"),
    xorRr(1n, 1n),
    xgetbv(),
    andRi(0n, 6n),
    cmpRi(0n, 6n),
    jcc("ne", ".Lm4b_cpu_chk_shani"),
    movRi(0n, 7n),
    xorRr(1n, 1n),
    cpuid(),
    testRi(3n, 32n),
    jcc("e", ".Lm4b_cpu_chk_shani"),
    movRi(0n, 1n),
    movRipr("rt_has_avx2_fma", 0n),
    label(".Lm4b_cpu_chk_shani"),
    movRr(10n, 9n),
    andRi(10n, 524800n),
    cmpRi(10n, 524800n),
    jcc("ne", ".Lm4b_cpu_done"),
    movRi(0n, 7n),
    xorRr(1n, 1n),
    cpuid(),
    testRi(3n, 536870912n),
    jcc("e", ".Lm4b_cpu_done"),
    movRrip(8n, "rt_cli_envp"),
    cmpRi(8n, 0n),
    jcc("e", ".Lm4b_cpu_set_shani"),
    label(".Lm4b_shani_env_lp"),
    movRm(9n, 8n, 0n),
    cmpRi(9n, 0n),
    jcc("e", ".Lm4b_cpu_set_shani"),
    addRi(8n, 8n),
    leaRip(10n, "m4b_env_no_shani"),
    movRi(11n, 16n),
    label(".Lm4b_shani_env_cmp"),
    cmpRi(11n, 0n),
    jcc("e", ".Lm4b_shani_env_hit"),
    movzxRm8(0n, 9n, 0n),
    movzxRm8(2n, 10n, 0n),
    cmpRr(0n, 2n),
    jcc("ne", ".Lm4b_shani_env_lp"),
    addRi(9n, 1n),
    addRi(10n, 1n),
    subRi(11n, 1n),
    jmp(".Lm4b_shani_env_cmp"),
    label(".Lm4b_shani_env_hit"),
    movzxRm8(0n, 9n, 0n),
    cmpRi(0n, 49n),
    jcc("ne", ".Lm4b_cpu_set_shani"),
    movzxRm8(0n, 9n, 1n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cpu_done"),
    label(".Lm4b_cpu_set_shani"),
    movRi(0n, 1n),
    movRipr("rt_has_sha_ni", 0n),
    label(".Lm4b_cpu_done"),
    pop(3n),
    ret(),
    label("m4b_cstr_eq"),
    movRi(2n, 0n),
    label(".Lm4b_ce_lp"),
    movzxRx8(0n, 7n, 2n),
    movzxRx8(1n, 6n, 2n),
    cmpRr(0n, 1n),
    jcc("ne", ".Lm4b_ce_no"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_ce_yes"),
    addRi(2n, 1n),
    jmp(".Lm4b_ce_lp"),
    label(".Lm4b_ce_yes"),
    movRi(0n, 1n),
    ret(),
    label(".Lm4b_ce_no"),
    movRi(0n, 0n),
    ret(),
    label("m4b_cstr_len"),
    movRi(0n, 0n),
    label(".Lm4b_cl_lp"),
    movzxRx8(1n, 7n, 0n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cl_dn"),
    addRi(0n, 1n),
    jmp(".Lm4b_cl_lp"),
    label(".Lm4b_cl_dn"),
    ret(),
    label("m4b_write_u64"),
    push(5n),
    movRr(5n, 4n),
    subRi(4n, 32n),
    movMr(5n, -32n, 7n),
    movRr(0n, 6n),
    movRr(8n, 5n),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_wu_lp"),
    subRi(8n, 1n),
    movRi(2n, 48n),
    movMr8(8n, 0n, 2n),
    jmp(".Lm4b_wu_wr"),
    label(".Lm4b_wu_lp"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_wu_wr"),
    movRi(2n, 0n),
    movRi(1n, 10n),
    divR(1n),
    addRi(2n, 48n),
    subRi(8n, 1n),
    movMr8(8n, 0n, 2n),
    jmp(".Lm4b_wu_lp"),
    label(".Lm4b_wu_wr"),
    movRm(7n, 5n, -32n),
    movRr(6n, 8n),
    movRr(2n, 5n),
    subRr(2n, 8n),
    call("rt_write_all"),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label("m4b_print_gc_stats"),
    push(5n),
    movRr(5n, 4n),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_pfx"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 144n),
    movRgs(0n, 152n),
    addRr(6n, 0n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_peak"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 168n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_alloc"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 160n),
    movRr(0n, 12n),
    movRgs(1n, 16n),
    subRr(0n, 1n),
    addRr(6n, 0n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_minor"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 144n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_major"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRgs(6n, 152n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_gc_wswept"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRrip(6n, "rt_weak_swept"),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_nl"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    pop(5n),
    ret(),
    label("m4b_parse_cli_dashdash"),
    push(5n),
    movRr(5n, 4n),
    pushI(1n),
    pushI(7n),
    subRi(4n, 16n),
    movRrip(8n, "rt_cli_argc"),
    movRrip(9n, "rt_cli_argv"),
    movRi(10n, 1n),
    label(".Lm4b_dd_find"),
    cmpRr(10n, 8n),
    jcc("ge", ".Lm4b_dd_dn"),
    movMr(5n, -24n, 10n),
    movRx64(7n, 9n, 10n),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    movRm(10n, 5n, -24n),
    movRrip(8n, "rt_cli_argc"),
    movRrip(9n, "rt_cli_argv"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_dd_build"),
    addRi(10n, 1n),
    jmp(".Lm4b_dd_find"),
    label(".Lm4b_dd_build"),
    addRi(10n, 1n),
    movMr(5n, -24n, 10n),
    subRi(8n, 1n),
    movMr(5n, -32n, 8n),
    movRi(0n, 7n),
    movMr(5n, -16n, 0n),
    label(".Lm4b_dd_lp"),
    movRm(1n, 5n, -32n),
    movRm(2n, 5n, -24n),
    cmpRr(1n, 2n),
    jcc("l", ".Lm4b_dd_st"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    movRm(1n, 5n, -32n),
    subRi(1n, 1n),
    movMr(5n, -32n, 1n),
    jmp(".Lm4b_dd_lp"),
    label(".Lm4b_dd_st"),
    movRm(0n, 5n, -16n),
    movRipr("rt_user_cli_list", 0n),
    label(".Lm4b_dd_dn"),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/** Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports. */
export function xaAirM4bTrampCliCallIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("m4b_run_cli_call"),
    push(5n),
    movRr(5n, 4n),
    pushI(3n),
    pushI(7n),
    pushI(7n),
    pushI(7n),
    subRi(4n, 48n),
    movRi(0n, 1n),
    movMr(5n, -40n, 0n),
    label(".Lm4b_cf_lp"),
    movRm(1n, 5n, -40n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_dn"),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_dashdash"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_dn"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_call"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_arg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_call_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_arg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_arg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_intarg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_intarg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_intarg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_args"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    movMr(5n, -48n, 7n),
    call("m4b_cstr_len"),
    movRm(7n, 5n, -48n),
    movRr(6n, 0n),
    call("rt_cstr_to_num"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_args"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_args"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_bench"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_w1s_str_from_cstr"),
    movRr(7n, 0n),
    call("rt_b_parse_lisp"),
    movRr(7n, 0n),
    call("rt_cli_args_list"),
    movMr(5n, -24n, 0n),
    label(".Lm4b_cfa_lp"),
    movRm(0n, 5n, -24n),
    movRr(1n, 0n),
    andRi(1n, 7n),
    cmpRi(1n, 1n),
    jcc("ne", ".Lm4b_cf_nx"),
    movRm(7n, 0n, 7n),
    movRm(2n, 0n, 15n),
    movMr(5n, -24n, 2n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cfa_lp"),
    label(".Lm4b_cf_bench"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_bench"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_gcs"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    movRi(0n, 0n),
    movRi(1n, 0n),
    label(".Lm4b_bn_lp"),
    movzxRx8(2n, 7n, 1n),
    cmpRi(2n, 0n),
    jcc("e", ".Lm4b_bn_dn"),
    subRi(2n, 48n),
    cmpRi(2n, 0n),
    jcc("l", ".Lm4b_cf_bad"),
    cmpRi(2n, 9n),
    jcc("g", ".Lm4b_cf_bad"),
    imulRri(0n, 0n, 10n),
    addRr(0n, 2n),
    addRi(1n, 1n),
    cmpRi(1n, 18n),
    jcc("g", ".Lm4b_cf_bad"),
    jmp(".Lm4b_bn_lp"),
    label(".Lm4b_bn_dn"),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cf_bad"),
    movRipr("m4b_opt_bench", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_gcs"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcstats"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_raw"),
    movRi(0n, 1n),
    movRipr("m4b_opt_gcstats", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_raw"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_raw"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_skipgc"),
    movRi(0n, 1n),
    movRipr("m4b_opt_raw", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_skipgc"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_filearg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_do_filearg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_filearg2"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_alnfilearg"),
    label(".Lm4b_cf_do_filearg"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_file_arg"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_alnfilearg"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_alnfilearg"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_alnmanifest"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_aln_file_arg"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_alnmanifest"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_alnmanifest"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_out"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    call("rt_cli_aln_manifest"),
    movRr(7n, 0n),
    movRm(6n, 5n, -16n),
    call("rt_b_cons"),
    movMr(5n, -16n, 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_out"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_out"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_outelf"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_out_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_outelf"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_outelf"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_outelfhex"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_outelf_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_outelfhex"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_outelfhex"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_jitaln"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_outelfhex_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_jitaln"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_jitaln"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_prof"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_jit_cstr", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_prof"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_profile"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_profj"),
    movRi(0n, 1n),
    movRipr("m4b_opt_profile", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_profj"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_profjson"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_fmtp"),
    movRi(0n, 1n),
    movRipr("m4b_opt_profile", 0n),
    movRipr("m4b_opt_profjson", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_fmtp"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_fmtprog"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_compd"),
    movRi(0n, 1n),
    movRipr("m4b_opt_fmtprog", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_compd"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_compd"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rinit"),
    movRi(0n, 1n),
    movRipr("m4b_opt_compd", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rinit"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rinit"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rstep"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rinit", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rstep"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rstep"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_rreply"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rstep", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_rreply"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_rreply"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_tsep"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_rreply", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_tsep"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_tsep"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_sfile"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_tsep", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_sfile"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_sfile"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_skgc2"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(0n, 9n, 1n),
    movRipr("m4b_opt_sfile", 0n),
    jmp(".Lm4b_cf_nx"),
    label(".Lm4b_cf_skgc2"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcsize"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcthresh"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    movRrip(9n, "rt_cli_argv"),
    movRx64(7n, 9n, 1n),
    leaRip(6n, "m4b_fl_gcs"),
    call("m4b_cstr_eq"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_cf_nx"),
    label(".Lm4b_cf_sk1"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movRrip(8n, "rt_cli_argc"),
    cmpRr(1n, 8n),
    jcc("ge", ".Lm4b_cf_bad"),
    movMr(5n, -40n, 1n),
    label(".Lm4b_cf_nx"),
    movRm(1n, 5n, -40n),
    addRi(1n, 1n),
    movMr(5n, -40n, 1n),
    jmp(".Lm4b_cf_lp"),
    label(".Lm4b_cf_dn"),
    movRm(7n, 5n, -16n),
    call("rt_b_reverse"),
    movRipr("rt_cli_call_args", 0n),
    movRrip(0n, "m4b_opt_compd"),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_rc_chkrepl"),
    call("rt_cli_run_comp_daemon"),
    jmp(".Lm4b_rc_ret"),
    label(".Lm4b_rc_chkrepl"),
    movRrip(7n, "m4b_opt_rinit"),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_rc_chkjit"),
    movRrip(6n, "m4b_opt_rstep"),
    movRrip(2n, "m4b_opt_rreply"),
    movRrip(1n, "m4b_opt_tsep"),
    movRrip(8n, "m4b_opt_sfile"),
    movRrip(9n, "m4b_opt_raw"),
    call("rt_cli_run_repl"),
    jmp(".Lm4b_rc_ret"),
    label(".Lm4b_rc_chkjit"),
    movRrip(7n, "m4b_opt_jit_cstr"),
    cmpRi(7n, 0n),
    jcc("e", ".Lm4b_rc_nojit"),
    call("rt_cli_aln_file_arg"),
    movRr(7n, 0n),
    movRrip(6n, "m4b_opt_call_cstr"),
    movRrip(2n, "rt_cli_call_args"),
    call("rt_w2s_jit_cli_exec"),
    movMr(5n, -32n, 0n),
    movRrip(6n, "m4b_opt_call_cstr"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_ret"),
    jmp(".Lm4b_rc_out"),
    label(".Lm4b_rc_nojit"),
    movRrip(6n, "m4b_opt_call_cstr"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_ret"),
    leaRip(7n, "xa_exports_table"),
    call("rt_find_export"),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_rc_found"),
    leaRip(7n, "m4b_msg_bad_call"),
    addRi(7n, 2n),
    call("rt_fatal_str"),
    label(".Lm4b_rc_found"),
    movMr(5n, -64n, 0n),
    movRrip(1n, "m4b_opt_bench"),
    cmpRi(1n, 0n),
    jcc("g", ".Lm4b_rc_hi"),
    movRi(1n, 1n),
    label(".Lm4b_rc_hi"),
    movMr(5n, -48n, 1n),
    movMr(5n, -56n, 1n),
    movRrip(0n, "m4b_opt_bench"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_rc_blp"),
    movRi(0n, 228n),
    movRi(7n, 1n),
    leaRip(6n, "m4b_bench_ts0"),
    syscall(),
    label(".Lm4b_rc_blp"),
    movRm(7n, 5n, -64n),
    movRrip(6n, "rt_cli_call_args"),
    call("rt_apply_list"),
    movMr(5n, -32n, 0n),
    movRm(1n, 5n, -56n),
    subRi(1n, 1n),
    movMr(5n, -56n, 1n),
    cmpRi(1n, 0n),
    jcc("g", ".Lm4b_rc_blp"),
    movRrip(0n, "m4b_opt_bench"),
    cmpRi(0n, 0n),
    jcc("le", ".Lm4b_rc_out"),
    movRi(0n, 228n),
    movRi(7n, 1n),
    leaRip(6n, "m4b_bench_ts1"),
    syscall(),
    movRrip(0n, "m4b_bench_ts1"),
    movRrip(1n, "m4b_bench_ts0"),
    subRr(0n, 1n),
    movRi(2n, 1000000000n),
    imulRr(0n, 2n),
    leaRip(8n, "m4b_bench_ts1"),
    movRm(1n, 8n, 8n),
    addRr(0n, 1n),
    leaRip(8n, "m4b_bench_ts0"),
    movRm(1n, 8n, 8n),
    subRr(0n, 1n),
    movRm(1n, 5n, -48n),
    movRi(2n, 1000n),
    imulRr(1n, 2n),
    movRi(2n, 0n),
    divR(1n),
    movRi(1n, 1000n),
    movRi(2n, 0n),
    divR(1n),
    movMr(5n, -72n, 0n),
    movMr(5n, -80n, 2n),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_bench_pfx"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRm(6n, 5n, -72n),
    movRi(7n, 2n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_dot"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRm(6n, 5n, -80n),
    movRi(7n, 2n),
    call("m4b_write_u64"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_nl"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    label(".Lm4b_rc_out"),
    movRm(7n, 5n, -32n),
    movRrip(6n, "m4b_opt_fmtprog"),
    cmpRi(6n, 0n),
    jcc("e", ".Lm4b_rc_raw"),
    movRi(6n, 2n),
    jmp(".Lm4b_rc_emit"),
    label(".Lm4b_rc_raw"),
    movRrip(6n, "m4b_opt_raw"),
    label(".Lm4b_rc_emit"),
    movRrip(2n, "m4b_opt_out_cstr"),
    movRrip(1n, "m4b_opt_outelf_cstr"),
    movRrip(8n, "m4b_opt_outelfhex_cstr"),
    call("rt_cli_emit_result"),
    call("rt_w2s_jit_cli_cleanup"),
    label(".Lm4b_rc_ret"),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label(".Lm4b_cf_bad"),
    movRi(7n, 2n),
    leaRip(6n, "m4b_msg_bad_cli"),
    addRi(6n, 2n),
    call("rt_write_cstr"),
    movRi(7n, 2n),
    movRi(0n, 231n),
    syscall()
  );
}

/** Emit M4b assembly trampolines `rt_gc_entry`, `rt_call_clo` (with 6+ arg unpacker), and `rt_call_clo_vec`. */
export function xaAirM4bTrampCloIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_gc_entry"),
    push(5n),
    movRr(5n, 4n),
    pushI(3n),
    push(3n),
    push(14n),
    push(15n),
    call("rt_gc_run"),
    pop(15n),
    pop(14n),
    pop(3n),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label("rt_call_clo"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", "rt_err_notfn"),
    movRr(10n, 7n),
    movRm(11n, 10n, 4n),
    movRm(0n, 10n, 12n),
    cmpRi(0n, -1n),
    jcc("ne", ".Lm4b_cclo_chk"),
    movRr(7n, 6n),
    movRr(6n, 2n),
    jmpR(11n),
    label(".Lm4b_cclo_chk"),
    cmpRr(0n, 6n),
    jcc("ne", "rt_err_arity_clo"),
    label(".Lm4b_cclo_unpack"),
    cmpRi(6n, 6n),
    jcc("le", ".Lm4b_cclo_regs"),
    movRgs(8n, 0n),
    addRi(8n, 512n),
    movRr(1n, 6n),
    subRi(1n, 6n),
    cmpRi(1n, 1024n),
    jcc("a", "rt_err_arity"),
    movGsr(200n, 1n),
    movRi(9n, 0n),
    label(".Lm4b_cclo_xlp"),
    cmpRr(9n, 1n),
    jcc("ae", ".Lm4b_cclo_regs"),
    movRr(0n, 9n),
    addRi(0n, 6n),
    movRx64(7n, 2n, 0n),
    movXr64(8n, 9n, 7n),
    addRi(9n, 1n),
    jmp(".Lm4b_cclo_xlp"),
    label(".Lm4b_cclo_regs"),
    movRr(0n, 2n),
    cmpRi(6n, 1n),
    jcc("l", ".Lm4b_cclo_go"),
    movRm(7n, 0n, 0n),
    cmpRi(6n, 2n),
    jcc("l", ".Lm4b_cclo_go"),
    movRr(1n, 6n),
    movRm(6n, 0n, 8n),
    cmpRi(1n, 3n),
    jcc("l", ".Lm4b_cclo_go"),
    movRm(2n, 0n, 16n),
    cmpRi(1n, 4n),
    jcc("l", ".Lm4b_cclo_go"),
    cmpRi(1n, 5n),
    jcc("l", ".Lm4b_cclo_4"),
    movRm(8n, 0n, 32n),
    cmpRi(1n, 6n),
    jcc("l", ".Lm4b_cclo_4"),
    movRm(9n, 0n, 40n),
    label(".Lm4b_cclo_4"),
    movRm(1n, 0n, 24n),
    label(".Lm4b_cclo_go"),
    jmpR(11n),
    xaAirRtEmitTailGuardX64Onto,
    label("rt_call_clo_vec"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", "rt_err_notfn"),
    movRr(0n, 6n),
    andRi(0n, 7n),
    cmpRi(0n, 5n),
    jcc("ne", "rt_err_type"),
    movRm(0n, 6n, -5n),
    andRi(0n, 248n),
    cmpRi(0n, 104n),
    jcc("ne", "rt_err_type"),
    movRr(10n, 7n),
    movRm(11n, 10n, 4n),
    movRm(0n, 10n, 12n),
    movRm(2n, 6n, 3n),
    leaRm(6n, 6n, 11n),
    cmpRi(0n, -1n),
    jcc("e", ".Lm4b_ccv_var"),
    cmpRr(0n, 2n),
    jcc("ne", ".Lm4b_ccv_arerr"),
    movRr(0n, 6n),
    movRr(6n, 2n),
    movRr(2n, 0n),
    jmp(".Lm4b_cclo_unpack"),
    label(".Lm4b_ccv_arerr"),
    movRr(6n, 2n),
    jmp("rt_err_arity_clo"),
    label(".Lm4b_ccv_var"),
    cmpRi(2n, 1030n),
    jcc("a", "rt_prim_oob"),
    movRr(0n, 2n),
    shlRi(0n, 3n),
    addRi(0n, 32n),
    movRgs(8n, 504n),
    cmpRi(8n, 0n),
    jcc("e", ".Lm4b_ccv_stk"),
    addRr(8n, 0n),
    cmpRr(4n, 8n),
    jcc("be", "rt_sb_stack_err"),
    label(".Lm4b_ccv_stk"),
    push(5n),
    movRr(5n, 4n),
    movRr(1n, 2n),
    orRi(1n, 1n),
    push(1n),
    movRr(0n, 1n),
    shlRi(0n, 3n),
    subRr(4n, 0n),
    movRi(0n, 7n),
    movMr(5n, -16n, 0n),
    movRi(8n, 0n),
    label(".Lm4b_ccv_cp"),
    cmpRr(8n, 2n),
    jcc("ae", ".Lm4b_ccv_call"),
    movRx64(0n, 6n, 8n),
    movXr64(4n, 8n, 0n),
    addRi(8n, 1n),
    jmp(".Lm4b_ccv_cp"),
    label(".Lm4b_ccv_call"),
    movRr(7n, 2n),
    movRr(6n, 4n),
    callR(11n),
    movRgs(11n, 224n),
    cmpRr(11n, 4n),
    jcc("ne", ".Lm4b_ccv_nomv"),
    leaRm(11n, 5n, 16n),
    movGsr(224n, 11n),
    label(".Lm4b_ccv_nomv"),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/** Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`. */
export function xaAirM4bTrampTryUnwindIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_catch_barrier"),
    push(0n),
    push(1n),
    push(2n),
    movRgs(1n, 208n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_cb_zero"),
    leaRm(2n, 1n, 32n),
    movRgs(0n, 0n),
    addRi(0n, 63392n),
    cmpRr(2n, 0n),
    jcc("ne", ".Lm4b_cb_nj"),
    movRgs(2n, 0n),
    addRi(2n, 66624n),
    jmp(".Lm4b_cb_push"),
    label(".Lm4b_cb_nj"),
    cmpRr(2n, 0n),
    jcc("b", ".Lm4b_cb_push"),
    movRgs(0n, 0n),
    addRi(0n, 69632n),
    cmpRr(2n, 0n),
    jcc("ae", "rt_err_catch_depth"),
    jmp(".Lm4b_cb_push"),
    label(".Lm4b_cb_zero"),
    movRgs(2n, 0n),
    addRi(2n, 8704n),
    label(".Lm4b_cb_push"),
    movMr(2n, 0n, 1n),
    movMr(2n, 8n, 5n),
    leaRm(0n, 4n, 32n),
    movMr(2n, 16n, 0n),
    leaRip(0n, "rt_bad_ret"),
    movMr(2n, 24n, 0n),
    movGsr(208n, 2n),
    pop(2n),
    pop(1n),
    pop(0n),
    ret(),
    label("rt_bad_ret"),
    leaRip(7n, "m4b_msg_bad_ret"),
    addRi(7n, 2n),
    jmp("rt_fatal_str"),
    label("rt_unwind_return"),
    movRgs(9n, 208n),
    cmpRi(9n, 0n),
    jcc("e", "rt_bad_ret"),
    movRgs(0n, 65496n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_ur_noar"),
    push(7n),
    push(9n),
    movRr(10n, 4n),
    andRi(4n, -16n),
    push(10n),
    subRi(4n, 8n),
    movRm(7n, 9n, 8n),
    movRr(6n, 9n),
    call("rt_arena_unwind_to"),
    addRi(4n, 8n),
    pop(10n),
    movRr(4n, 10n),
    pop(9n),
    pop(7n),
    label(".Lm4b_ur_noar"),
    movRm(10n, 9n, 0n),
    movGsr(208n, 10n),
    movRm(5n, 9n, 8n),
    movRm(4n, 9n, 16n),
    movRi(11n, 0n),
    movGsr(224n, 11n),
    movRm(11n, 9n, 24n),
    movRr(0n, 7n),
    jmpR(11n),
    label("rt_b_xa_try"),
    movRgs(0n, 320n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_try_mok"),
    cmpRi(0n, 3n),
    jcc("ne", ".Lm4b_try_nested"),
    label(".Lm4b_try_mok"),
    movRr(0n, 7n),
    andRi(0n, 7n),
    cmpRi(0n, 4n),
    jcc("ne", ".Lm4b_try_notfn"),
    movRgs(0n, 504n),
    cmpRr(4n, 0n),
    jcc("be", "rt_sb_stack_err"),
    push(5n),
    movRr(5n, 4n),
    pushI(5n),
    push(3n),
    push(14n),
    push(15n),
    push(7n),
    pushI(7n),
    subRi(4n, 176n),
    movRgs(8n, 320n),
    movMr(5n, -56n, 8n),
    movRgs(8n, 344n),
    movMr(5n, -64n, 8n),
    movRgs(8n, 352n),
    movMr(5n, -72n, 8n),
    movRgs(8n, 360n),
    movMr(5n, -80n, 8n),
    movRgs(8n, 376n),
    movMr(5n, -88n, 8n),
    movRgs(8n, 384n),
    movMr(5n, -96n, 8n),
    movRgs(8n, 392n),
    movMr(5n, -104n, 8n),
    movRgs(8n, 208n),
    movMr(5n, -112n, 8n),
    movRgs(8n, 224n),
    movMr(5n, -120n, 8n),
    movRgs(8n, 504n),
    movMr(5n, -128n, 8n),
    movRgs(8n, 65496n),
    movMr(5n, -136n, 8n),
    movRgs(8n, 496n),
    movMr(5n, -144n, 8n),
    movRgs(8n, 63400n),
    movMr(5n, -152n, 8n),
    movRgs(8n, 65528n),
    movMr(5n, -160n, 8n),
    movRgs(8n, 69696n),
    movMr(5n, -168n, 8n),
    movRgs(8n, 63408n),
    movMr(5n, -176n, 8n),
    movRgs(8n, 69656n),
    movMr(5n, -184n, 8n),
    movRgs(8n, 69664n),
    movMr(5n, -192n, 8n),
    movRgs(8n, 69672n),
    movMr(5n, -200n, 8n),
    movRgs(8n, 69680n),
    movMr(5n, -208n, 8n),
    movRgs(8n, 69688n),
    movMr(5n, -216n, 8n),
    call("rt_catch_barrier"),
    movGsr(344n, 5n),
    movGsr(352n, 4n),
    leaRip(0n, "rt_try_catch"),
    movGsr(360n, 0n),
    movGsr(376n, 3n),
    movGsr(384n, 14n),
    movGsr(392n, 15n),
    movRi(0n, 0n),
    movGsr(69656n, 0n),
    movGsr(69664n, 0n),
    movGsr(69672n, 0n),
    movGsr(69680n, 0n),
    movGsr(69688n, 0n),
    movGsr(69696n, 0n),
    movRgs(0n, 400n),
    movGsr(63408n, 0n),
    movRr(0n, 4n),
    subRi(0n, 1048576n),
    cmpRr(0n, 4n),
    jcc("b", ".Lm4b_try_nw"),
    movRi(0n, 0n),
    label(".Lm4b_try_nw"),
    movRgs(1n, 504n),
    cmpRi(1n, 0n),
    jcc("e", ".Lm4b_try_fok"),
    cmpRr(0n, 1n),
    jcc("ae", ".Lm4b_try_fok"),
    movRr(0n, 1n),
    label(".Lm4b_try_fok"),
    movGsr(504n, 0n),
    movRi(0n, 3n),
    movGsr(320n, 0n),
    movRm(7n, 5n, -40n),
    movRi(6n, 0n),
    movRr(2n, 4n),
    call("rt_call_clo"),
    movMr(5n, -40n, 0n),
    movRm(8n, 5n, -56n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -64n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -72n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -80n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -88n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -96n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -104n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -112n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(63400n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(65528n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(69696n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(63408n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(69656n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(69664n, 8n),
    movRm(8n, 5n, -200n),
    movGsr(69672n, 8n),
    movRm(8n, 5n, -208n),
    movGsr(69680n, 8n),
    movRm(8n, 5n, -216n),
    movGsr(69688n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    leaRip(7n, "m4b_str_ok_raw"),
    movRi(6n, 2n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    jmp(".Lm4b_try_mkvec"),
    label("rt_try_catch"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movMr(5n, -40n, 0n),
    movRm(8n, 5n, -56n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -64n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -72n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -80n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -88n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -96n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -104n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -112n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(63400n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(65528n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(69696n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(63408n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(69656n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(69664n, 8n),
    movRm(8n, 5n, -200n),
    movGsr(69672n, 8n),
    movRm(8n, 5n, -208n),
    movGsr(69680n, 8n),
    movRm(8n, 5n, -216n),
    movGsr(69688n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    movRgs(0n, 65496n),
    movRm(1n, 5n, -136n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_try_noar"),
    movRr(7n, 5n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to"),
    label(".Lm4b_try_noar"),
    leaRip(7n, "m4b_str_err_raw"),
    movRi(6n, 3n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    label(".Lm4b_try_mkvec"),
    movRi(7n, 2n),
    leaRm(6n, 5n, -48n),
    call("rt_b_vec"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label(".Lm4b_try_notfn"),
    leaRip(7n, "m4b_msg_bad_try"),
    addRi(7n, 2n),
    jmp("rt_fatal_str"),
    label(".Lm4b_try_nested"),
    leaRip(7n, "m4b_msg_sb_try"),
    addRi(7n, 2n),
    jmp("rt_fatal_str")
  );
}

/** Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`. */
export function xaAirM4bTrampParSbIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_clone_thread"),
    andRi(2n, -16n),
    subRi(2n, 32n),
    movMr(2n, 0n, 7n),
    movMr(2n, 8n, 6n),
    movMr(2n, 16n, 1n),
    movRi(0n, 0n),
    movMr(2n, 24n, 0n),
    movRi(7n, 331520n),
    movRr(6n, 2n),
    movRi(2n, 0n),
    movRi(10n, 0n),
    movRi(8n, 0n),
    movRi(0n, 56n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_ct_parent"),
    movRm(14n, 4n, 0n),
    movRm(15n, 4n, 8n),
    movRm(3n, 4n, 16n),
    addRi(4n, 32n),
    movRi(7n, 4097n),
    movRr(6n, 3n),
    movRi(0n, 158n),
    syscall(),
    cmpRi(0n, 0n),
    jcc("l", ".Lm4b_ct_fail"),
    movGsr(0n, 3n),
    movRi(5n, 0n),
    movRgs(12n, 16n),
    movRgs(13n, 24n),
    movRgs(0n, 504n),
    cmpRi(0n, 0n),
    jcc("ne", ".Lm4b_ct_slok"),
    movRr(0n, 4n),
    subRi(0n, 262144n),
    movGsr(504n, 0n),
    label(".Lm4b_ct_slok"),
    movRr(0n, 14n),
    movRr(7n, 15n),
    movRi(3n, 7n),
    movRi(14n, 7n),
    movRi(15n, 7n),
    callR(0n),
    xorRr(7n, 7n),
    movRi(0n, 60n),
    syscall(),
    label(".Lm4b_ct_fail"),
    movRi(7n, 1n),
    movRi(0n, 60n),
    syscall(),
    label(".Lm4b_ct_parent"),
    ret(),
    label("rt_sb_longjmp"),
    movRr(0n, 7n),
    movRgs(5n, 344n),
    movRgs(4n, 352n),
    movRgs(3n, 376n),
    movRgs(14n, 384n),
    movRgs(15n, 392n),
    movRgs(11n, 360n),
    jmpR(11n),
    label("rt_jit_invoke_tramp"),
    movRgs(10n, 512n),
    movRi(0n, 0n),
    movGsr(200n, 0n),
    cmpRi(1n, 0n),
    jcc("ne", ".Lm4b_jit_sb"),
    movRr(11n, 7n),
    jmp(".Lm4b_cclo_unpack"),
    label(".Lm4b_jit_sb"),
    movRgs(0n, 504n),
    cmpRr(4n, 0n),
    jcc("be", "rt_sb_stack_err"),
    push(5n),
    movRr(5n, 4n),
    pushI(5n),
    push(3n),
    push(14n),
    push(15n),
    pushI(7n),
    pushI(7n),
    subRi(4n, 192n),
    movMr(5n, -56n, 7n),
    movMr(5n, -64n, 6n),
    movMr(5n, -72n, 2n),
    movMr(5n, -80n, 1n),
    movMr(5n, -88n, 8n),
    movMr(5n, -96n, 9n),
    movMr(5n, -104n, 10n),
    movRgs(11n, 320n),
    movMr(5n, -112n, 11n),
    movRgs(11n, 344n),
    movMr(5n, -120n, 11n),
    movRgs(11n, 352n),
    movMr(5n, -128n, 11n),
    movRgs(11n, 360n),
    movMr(5n, -136n, 11n),
    movRgs(11n, 376n),
    movMr(5n, -144n, 11n),
    movRgs(11n, 384n),
    movMr(5n, -152n, 11n),
    movRgs(11n, 392n),
    movMr(5n, -160n, 11n),
    movRgs(11n, 208n),
    movMr(5n, -168n, 11n),
    movRgs(11n, 224n),
    movMr(5n, -176n, 11n),
    movRgs(11n, 496n),
    movMr(5n, -184n, 11n),
    movRgs(11n, 504n),
    movMr(5n, -192n, 11n),
    movRgs(11n, 65496n),
    movMr(5n, -200n, 11n),
    movRgs(11n, 408n),
    movMr(5n, -208n, 11n),
    movRgs(11n, 416n),
    movMr(5n, -216n, 11n),
    movRgs(11n, 424n),
    movMr(5n, -224n, 11n),
    movRgs(11n, 368n),
    movMr(5n, -232n, 11n),
    call("rt_catch_barrier"),
    movGsr(344n, 5n),
    movGsr(352n, 4n),
    leaRip(0n, "rt_sb_catch"),
    movGsr(360n, 0n),
    movGsr(376n, 3n),
    movGsr(384n, 14n),
    movGsr(392n, 15n),
    movRm(0n, 5n, -88n),
    movGsr(328n, 0n),
    movRm(0n, 5n, -96n),
    movGsr(336n, 0n),
    movRm(0n, 5n, -104n),
    movGsr(496n, 0n),
    movRm(0n, 5n, -80n),
    movGsr(320n, 0n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jit_stk"),
    movGsr(408n, 12n),
    movGsr(368n, 13n),
    movRi(0n, 0n),
    movGsr(416n, 0n),
    movGsr(424n, 0n),
    movRr(0n, 12n),
    movRm(1n, 5n, -96n),
    addRr(0n, 1n),
    jcc("b", ".Lm4b_jit_stk"),
    cmpRr(0n, 13n),
    jcc("ae", ".Lm4b_jit_stk"),
    movRr(13n, 0n),
    label(".Lm4b_jit_stk"),
    movRgs(0n, 65472n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jit_hstk"),
    movGsr(504n, 0n),
    addRi(0n, 16646128n),
    movRr(4n, 0n),
    jmp(".Lm4b_jit_invoke"),
    label(".Lm4b_jit_hstk"),
    movRr(0n, 4n),
    movRi(1n, 1048576n),
    cmpRr(0n, 1n),
    jcc("ae", ".Lm4b_jit_sub"),
    movRi(0n, 0n),
    jmp(".Lm4b_jit_max"),
    label(".Lm4b_jit_sub"),
    subRr(0n, 1n),
    label(".Lm4b_jit_max"),
    movRgs(1n, 504n),
    cmpRr(1n, 0n),
    jcc("ae", ".Lm4b_jit_invoke"),
    movGsr(504n, 0n),
    label(".Lm4b_jit_invoke"),
    movRm(11n, 5n, -56n),
    movRm(6n, 5n, -64n),
    movRm(2n, 5n, -72n),
    call(".Lm4b_cclo_unpack"),
    movRgs(4n, 352n),
    movMr(5n, -40n, 0n),
    movRm(0n, 5n, -80n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jit_rst"),
    movRgs(0n, 368n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jit_rst"),
    movRr(13n, 0n),
    label(".Lm4b_jit_rst"),
    movRm(8n, 5n, -112n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -136n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -232n),
    movGsr(368n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    movRgs(0n, 65496n),
    movRm(1n, 5n, -200n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_jit_noar"),
    movRm(7n, 5n, -200n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to_depth"),
    label(".Lm4b_jit_noar"),
    leaRip(7n, "m4b_str_ok_raw"),
    movRi(6n, 2n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    jmp(".Lm4b_jit_mkvec"),
    label("rt_sb_catch"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movMr(5n, -40n, 0n),
    movRm(0n, 5n, -80n),
    cmpRi(0n, 2n),
    jcc("ne", ".Lm4b_jcat_rst"),
    movRgs(0n, 368n),
    cmpRi(0n, 0n),
    jcc("e", ".Lm4b_jcat_rst"),
    movRr(13n, 0n),
    label(".Lm4b_jcat_rst"),
    movRm(8n, 5n, -112n),
    movGsr(320n, 8n),
    movRm(8n, 5n, -120n),
    movGsr(344n, 8n),
    movRm(8n, 5n, -128n),
    movGsr(352n, 8n),
    movRm(8n, 5n, -136n),
    movGsr(360n, 8n),
    movRm(8n, 5n, -144n),
    movGsr(376n, 8n),
    movRm(8n, 5n, -152n),
    movGsr(384n, 8n),
    movRm(8n, 5n, -160n),
    movGsr(392n, 8n),
    movRm(8n, 5n, -168n),
    movGsr(208n, 8n),
    movRm(8n, 5n, -176n),
    movGsr(224n, 8n),
    movRm(8n, 5n, -184n),
    movGsr(496n, 8n),
    movRm(8n, 5n, -192n),
    movGsr(504n, 8n),
    movRm(8n, 5n, -232n),
    movGsr(368n, 8n),
    movRi(8n, 0n),
    movGsr(200n, 8n),
    movRgs(0n, 65496n),
    movRm(1n, 5n, -200n),
    cmpRr(0n, 1n),
    jcc("be", ".Lm4b_jcat_noar"),
    movRm(7n, 5n, -200n),
    movRi(6n, 0n),
    call("rt_arena_unwind_to_depth"),
    label(".Lm4b_jcat_noar"),
    leaRip(7n, "m4b_str_err_raw"),
    movRi(6n, 3n),
    call("rt_intern_buf"),
    movMr(5n, -48n, 0n),
    label(".Lm4b_jit_mkvec"),
    movRi(7n, 2n),
    leaRm(6n, 5n, -48n),
    call("rt_b_vec"),
    movRm(3n, 5n, -16n),
    movRm(14n, 5n, -24n),
    movRm(15n, 5n, -32n),
    movRr(4n, 5n),
    pop(5n),
    ret()
  );
}

/**
 * Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
 * Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
 */
export function xaAirM4bTrampShaniIr(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_sha256_blocks_shani"),
    cmpRi(2n, 0n),
    jcc("le", ".Lm4b_shani_ret"),
    movdquXm(4n, 7n, 0n),
    movdquXm(5n, 7n, 16n),
    pshufdXxi(4n, 4n, 27n),
    pshufdXxi(5n, 5n, 27n),
    movdqaXx(1n, 5n),
    punpckhqdqXx(1n, 4n),
    movdqaXx(2n, 5n),
    punpcklqdqXx(2n, 4n),
    leaRip(8n, "m4b_shani_shuf"),
    movdquXm(8n, 8n, 0n),
    leaRip(8n, "m4b_shani_k32"),
    label(".Lm4b_shani_blk_lp"),
    xaRtActEmitShani64roundsOnto,
    addRi(6n, 64n),
    subRi(2n, 1n),
    jcc("ne", ".Lm4b_shani_blk_lp"),
    movdqaXx(4n, 2n),
    punpckhqdqXx(4n, 1n),
    movdqaXx(5n, 2n),
    punpcklqdqXx(5n, 1n),
    pshufdXxi(4n, 4n, 27n),
    pshufdXxi(5n, 5n, 27n),
    movdquMx(7n, 0n, 4n),
    movdquMx(7n, 16n, 5n),
    label(".Lm4b_shani_ret"),
    ret()
  );
}

/** Concatenate all seven M4b x86-64 assembly trampoline blocks into a single forward IR list. */
export function xaAirM4bTrampolineIr(): unknown {
  return reverse(
    (() => {
      const __th_1 = null;
      const __th_2 = xaAirM4bTrampStartIr(__th_1);
      const __th_3 = xaAirM4bTrampCliHelpersIr(__th_2);
      const __th_4 = xaAirM4bTrampCliCallIr(__th_3);
      const __th_5 = xaAirM4bTrampCloIr(__th_4);
      const __th_6 = xaAirM4bTrampTryUnwindIr(__th_5);
      const __th_7 = xaAirM4bTrampParSbIr(__th_6);
      return xaAirM4bTrampShaniIr(__th_7);
    })()
  );
}

/** Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment. */
export function xaAirM4bCompileInitProgram(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const rquos = reverse(xaCmodXcmquos(qmod0));
  if ((xaListLen(rquos) >= 16n)) {
    const pi = xaInitPreinternQuotes(rquos, 0n, 0n, 0n, null, qmod0);
    const maxs = nth(0n, pi);
    const totw = nth(1n, pi);
    const wquos = nth(2n, pi);
    const smod2 = nth(3n, pi);
    const nslots0 = (3n + maxs);
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const pbuf0 = xaAsm(null, label("xa_init_program"));
    const pbuf1 = xaRtProWith(nslots, 0n, pbuf0);
    const pbuf2 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, pbuf1);
    const pbuf3 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2);
    const sst1 = xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304n, sst);
    const sst2 = xaInitStreamParQuotes(wquos, totw, 0n, xaCmodO2P(smod2), smod2, 4194304n, sst1);
    const fbuf = xaAsm(null, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, fbuf);
    const smod2b = tail(tpr);
    const tbuf = xaRtEpiOnto(head(tpr));
    const sst3 = xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), 4194304n, sst2);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst3);
  } else {
    const rq = xaInitQuotesLoop(rquos, ctx0, qmod0);
    const ctx2 = head(rq);
    const qmod1 = tail(rq);
    const quocode = reverse(xaCmodXcmcode(qmod1));
    const smod2 = xaCmodUpd(qmod1, _code, null);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const buf = xaAsm(null, label("xa_init_program"));
    const buf_2 = xaRtProWith(nslots, 0n, buf);
    const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2);
    const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
    const buf_5 = xaRevPrepend(quocode, buf_4);
    const buf_6 = xaAsm(buf_5, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, buf_6);
    const smod2b = tail(tpr);
    const buf_7 = xaRtEpiOnto(head(tpr));
    const opt = xaPeepholeForMod(reverse(buf_7), smod2b);
    const sst2 = xaStreamAddIr(opt, 4194304n, sst);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst2);
  }
}

/** Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots. */
export function xaAirM4bBcloTargetFns(refs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const hit = xaSbGet(head(refs), tbl);
    if ((hit === null)) {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, acc);
    } else {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, cons(nth(0n, tail(hit)), acc));
    }
  }
}

/** Deduplicate a concatenated list of builtin closure label names while preserving first-seen order. */
export function xaAirM4bMergeBclosLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((xaSbGet(x, seen) === null)) {
      return xaAirM4bMergeBclosLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bMergeBclosLoop(tail(xs), seen, acc);
    }
  }
}

/** Merge two builtin-closure reference lists without duplicates. */
export function xaAirM4bMergeBclos(a: unknown, b: unknown): unknown {
  return xaAirM4bMergeBclosLoop(xaAppendFast(a, b), new Map(), null);
}

/** Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking. */
export function xaAirM4bExtraRootsOpts(cmod: unknown, bcloRefs: unknown, bcloTbl: unknown, usesJitP: unknown): unknown {
  const r0a = [
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_b_format_sexp",
    "rt_write_cstr",
    "rt_write_all",
    "rt_b_string_to_number",
    "rt_b_number_to_string",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_b_car",
    "rt_apply_list",
    "rt_cstr_to_num",
    "rt_w2s_cstr_len",
    "rt_prim_oob",
    "rt_sb_stack_err",
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_env_telemetry",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result",
    "rt_print_profile"
  ];
  const r0 = (
    al_truthy(usesJitP)
      ? cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
      : r0a
  );
  const r1 = ((xaCmodXcmbigord(cmod) === null) ? r0 : cons("rt_cstr_to_num", r0));
  const r2 = (
    (xaCmodXcmquos(cmod) === null)
      ? r1
      : cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
  );
  return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, r2);
}

/** Wrapper returning M4b non-JIT runtime tree-shaking roots. */
export function xaAirM4bExtraRoots(cmod: unknown, bcloRefs: unknown, bcloTbl: unknown): unknown {
  return xaAirM4bExtraRootsOpts(cmod, bcloRefs, bcloTbl, null);
}

/**
 * Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
 * `rt-names` is the name -> t membership map of the kept runtime routines.
 */
export function xaAirM4bNonjitStubsIr(rtNames: unknown): unknown {
  const a0 = null;
  const a1 = (
    (xaSbHasP("rt_sandbox_worker_main", rtNames) === null)
      ? xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a0
  );
  const a2 = (
    (xaSbHasP("rt_w2s_jit_cli_exec", rtNames) === null)
      ? xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a1
  );
  const a3 = (
    (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) === null)
      ? xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
      : a2
  );
  return reverse(a3);
}

/** Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries. */
export function xaAirM4bJitErrI64Stubs(i: unknown, acc: unknown): unknown {
  if ((i > 15n)) {
    return acc;
  } else {
    return xaAirM4bJitErrI64Stubs((i + 1n), xaAsm(acc, label(("rt_err_i64_r" + String(i))), jmp("rt_err_not_num")));
  }
}

/** Emit legacy-JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b. */
export function xaAirM4bJitCompatIr(): unknown {
  return reverse(
    xaAirM4bJitErrI64Stubs(0n, xaAsm(
      null,
      label("rt_bytes_notstr"),
      jmp("rt_err_not_str"),
      label("rt_f64_xmm0_to_int"),
      movqRx(1n, 0n),
      shrRi(1n, 52n),
      andRi(1n, 2047n),
      cmpRi(1n, 2047n),
      jcc("e", "rt_err_type"),
      cvttsd2siRx(7n, 0n),
      movRi(1n, 1n),
      shlRi(1n, 63n),
      cmpRr(7n, 1n),
      jcc("ne", "rt_i64_to_val"),
      movqRx(1n, 0n),
      movRi(2n, 50144n),
      shlRi(2n, 48n),
      cmpRr(1n, 2n),
      jcc("ne", "rt_err_type"),
      jmp("rt_i64_to_val")
    ))
  );
}

/** Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`. */
export function xaAirM4bDedupRefsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(seen, acc);
  } else {
    const x = head(xs);
    if ((stringp(x) && (xaSbGet(x, seen) === null))) {
      return xaAirM4bDedupRefsLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bDedupRefsLoop(tail(xs), seen, acc);
    }
  }
}

/**
 * Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
 * -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
 */
export function xaAirM4bParFusedChunkLoop(hfuncs: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, bcloTbl: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown, pctx: unknown): unknown {
  if ((hfuncs === null)) {
    return [mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc];
  } else {
    const afn1 = xaAirOptHFn(head(hfuncs));
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    const afn4 = ((pctx === null) ? afn3 : xaAirAttachProfFidOne(afn3, head(pctx), tail(pctx)));
    const blks = xaAirFnBlocks(afn3);
    const nb = xaAirVNblks(blks);
    const fnRefs = (al_truthy(jitP) ? null : xaAirRtShakeScanBlks(blks, 0n, nb, null));
    const br = (
      al_truthy(jitP)
        ? cons(bcloSeen, bcloAcc)
        : xaAirRtCollectBlksBclos(blks, 0n, nb, bcloTbl, bcloSeen, bcloAcc)
    );
    const nbSeen = head(br);
    const nbAcc = tail(br);
    const jit1 = (
      al_truthy(jitP)
        ? jitP
        : al_or(
          xaAirRtJitFnNameP(xaAirFnName(afn3)),
          () => al_or(xaAirRtAnyJitRefP(fnRefs), () => xaAirRtAnyJitRefP(nbAcc))
        )
    );
    const rr = (al_truthy(jit1) ? cons(rtSeen, rtAcc) : xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc));
    const res = xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, null, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt = xaPeepholeO2(irList);
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirM4bParFusedChunkLoop(tail(hfuncs), dataKinds, fnLblMap, dataMap, bcloTbl, xaParResetCode(newMod), nsst, nsdefs, target, jit1, nbSeen, nbAcc, head(rr), tail(rr), pctx);
    }
  }
}

/** Whether source-level instrumentation requires preserving M4b calls as written. */
export function xaAirM4bNoInlineP(cmod: unknown, prof: unknown): unknown {
  return (al_truthy(prof) ? prof : al_or(xaCmodTraceFn(cmod), () => xaCmodContractsP(cmod)));
}

/** Find private inlinees using the legacy 95-node AST screen, without admitting a self-recursive peel. */
export function xaAirM4bInlineCandidates(names: unknown, funs: unknown, counts: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const count = xaO2CcGet(name, counts);
    const rec = xaSbGetVal(name, funs);
    const body = nth(3n, rec);
    const uniq = tail(xaUqUtblGet(name, utbl));
    const cost = (
      ((count > 0n) &&
        (count <= 3n) &&
        (nth(1n, rec) <= 6n) &&
        pairp(body) &&
        (tail(body) === null) &&
        (uniq === null))
        ? xaO2InlineAstLoop(body, name, funs, 0n, 0n, 0n)
        : null
    );
    return xaAirM4bInlineCandidates(tail(names), funs, counts, utbl, (
      (al_truthy(cost) && (nth(1n, cost) === 0n) && ((count === 1n) || (head(cost) <= 35n)))
        ? mapPut(acc, name, count)
        : acc
    ));
  }
}

/** Reuse the legacy call-site cost estimate. Dead-definition removal separately proves there are no references. */
export function xaAirM4bInlinePlan(cmod: unknown): unknown {
  const locals = xaCmodXcmlocals(cmod);
  const names = xaCmodXcmfunord(cmod);
  const exports = xaBuildNameSet(xaCmodXcmexports(cmod), null);
  const private_ = xaAirM4bInlinePrivate(names, locals, exports, null);
  if ((private_ === null)) {
    return new Map();
  } else {
    const funs = xaCmodXcmfuns(cmod);
    const counts = xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, new Map()));
    return xaAirM4bInlineCandidates(private_, funs, counts, xaCmodUtbl(cmod), new Map());
  }
}

/** Collect only private definitions which are not named in an explicit export list. */
export function xaAirM4bInlinePrivate(names: unknown, locals: unknown, exports: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const name = head(names);
    return xaAirM4bInlinePrivate(tail(names), locals, exports, (
      (al_truthy(xaSbGetVal(name, locals)) && (!(al_truthy(xaSbHasP(name, exports)))))
        ? cons(name, acc)
        : acc
    ));
  }
}

/** Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner. */
export function xaAirM4bInlineSafeInsts(insts: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_at(insts, i);
    const op = xaAirInstOp(ins);
    return (
      (!(al_equal(op, "h.catch.enter") ||
        al_equal(op, "h.catch.exit") ||
        al_equal(op, "h.arena.enter") ||
        al_equal(op, "h.arena.exit") ||
        al_equal(op, "h.clo.new") ||
        al_equal(op, "h.case") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        (al_equal(op, "call.rt") && al_truthy(xaAirVFbipRtP(xaAirVCalleeName(xaAirInstArgs(ins)))))))
        ? (
          (!al_truthy(xaAirVIsConsumingP(ins)))
            ? (
              (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique"))))
                ? (
                  (!(al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt))))
                    ? (
                      al_truthy(xaAirOptHInlineDataOkP(xaAirInstArgs(ins), kinds))
                        ? xaAirM4bInlineSafeInsts(insts, al_wrap((i + 1n)), n, vt, kinds)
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
  }
}

/** Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation. */
export function xaAirM4bInlineReturningBlock(blk: unknown, sigs: unknown, nrets: unknown, rets: unknown, used: unknown, next: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const args = xaAirTermArgs(term);
  const op = xaAirTermOp(term);
  const sig = (al_equal(op, "tailcall") ? xaSbGetVal(xaAirVCalleeName(args), sigs) : null);
  const tret = ((al_truthy(sig) && (xaListLen(sig) > 5n) && pairp(nth(5n, sig))) ? tail(nth(5n, sig)) : "val");
  if ((!al_truthy(xaAirVTailcallOpP(op)))) {
    return cons(blk, next);
  } else if ((al_truthy(sig) &&
    (xaAirTermAttrs(term) === null) &&
    (nth(1n, sig) === nrets) &&
    (((nrets === 1n) && al_equal(tret, head(rets))) || ((nrets > 1n) && al_truthy(nth(4n, sig)))))) {
    const fr = xaAirM4bInlineResults(rets, used, next, null);
    const dsts = head(fr);
    const c = xaAirMkInst(
      dsts,
      "call",
      args,
      null,
      xaAirTermSrc(term),
      ((nrets > 1n) ? [["mv-exact", true]] : null)
    );
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirListToVec(reverse(cons(c, xaAirOptVecToRevList(insts, 0n, al_len(insts), null))));
    const ret = xaAirMkTerm("ret", xaAirM4bInlineResultOps(dsts, null), xaAirTermSrc(term), null);
    return cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, ret, xaAirBlkAttrs(blk)),
      tail(fr)
    );
  } else {
    return null;
  }
}

/** Make collision-free AIR destinations preserving exact return types for a fixed-width tail call. */
export function xaAirM4bInlineResults(rets: unknown, used: unknown, next: unknown, acc: unknown): unknown {
  if ((rets === null)) {
    return cons(reverse(acc), next);
  } else {
    const fr = xaAirOptFreshVar("inlret", next, used);
    return xaAirM4bInlineResults(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc));
  }
}

/** Project SSA variables from a fixed-width result list. */
export function xaAirM4bInlineResultOps(dsts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineResultOps(tail(dsts), cons([sym("var"), head(head(dsts))], acc));
  }
}

/** Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner. */
export function xaAirM4bInlineCalleeBlocks(blocks: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown, sigs: unknown, nrets: unknown, rets: unknown, next: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const op = xaAirTermOp(term);
    if (((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
      al_truthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), vt)) &&
      al_truthy(xaAirM4bInlineSafeInsts(ins, 0n, al_len(ins), vt, kinds)) &&
      al_truthy((
        al_equal(op, "ret")
          ? (
            al_bool((xaAirTermAttrs(term) === null)) &&
            al_bool((xaListLen(xaAirTermArgs(term)) === nrets))
          )
          : (
            al_equal(op, "jump")
              ? true
              : (
                al_equal(op, "br")
                  ? true
                  : (al_equal(op, "switch") ? true : (al_equal(op, "trap") ? true : xaAirVTailcallOpP(op)))
              )
          )
      )))) {
      const r = xaAirM4bInlineReturningBlock(blk, sigs, nrets, rets, vt, next);
      if (al_truthy(r)) {
        return xaAirM4bInlineCalleeBlocks(blocks, al_wrap((i + 1n)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. */
export function xaAirM4bInlineAirCandidates(fns: unknown, plan: unknown, sigs: unknown, kinds: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    const sig = (plan.has(name) ? xaSbGetVal(name, sigs) : null);
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const rets = xaAirFnRets(fn);
    const nrets = (al_truthy(sig) ? nth(1n, sig) : 0n);
    const new_ = (
      (al_truthy(sig) &&
        (nrets > 0n) &&
        (xaListLen(rets) === nrets) &&
        ((nrets === 1n) || al_truthy(nth(4n, sig))) &&
        (nb <= 16n) &&
        (xaAirFnCaps(fn) === 0n) &&
        (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn))) &&
        al_truthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn))))
        ? xaAirM4bInlineCalleeBlocks(blocks, 0n, nb, xaAirFnValtbl(fn), kinds, sigs, nrets, rets, 0n, null)
        : null
    );
    return xaAirM4bInlineAirCandidates(tail(fns), plan, sigs, kinds, (al_truthy(new_) ? mapPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_))) : acc));
  }
}

/** Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee. */
export function xaAirM4bInlineCallCandidate(ins: unknown, caller: unknown, candidates: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const name = (al_equal(xaAirInstOp(ins), "call") ? xaAirVCalleeName(args) : null);
  const cand = ((al_truthy(name) && (!(al_equal(name, xaAirFnName(caller))))) ? candidates.get(name) : null);
  const attrs = xaAirInstAttrs(ins);
  const dsts = xaAirInstDsts(ins);
  const vt = xaAirFnValtbl(caller);
  if ((al_truthy(cand) &&
    ((attrs === null) || al_equal(attrs, [["mv-exact", true]])) &&
    (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
    (!(al_truthy(xaAirOptHInlineDstsUniqueP(dsts, vt)))) &&
    al_truthy(xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(cand))) &&
    al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(cand), vt)))) {
    return cand;
  } else {
    return null;
  }
}

/** Split the original block once per selected call. Never rescan a cloned body, including mutual recursion. */
export function xaAirM4bInlineBlock(ins: unknown, i: unknown, n: unknown, curName: unknown, params: unknown, attrs: unknown, term: unknown, caller: unknown, candidates: unknown, acc: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    return [
      cons(xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4n, ctx)),
      nth(0n, ctx),
      nth(1n, ctx),
      nth(2n, ctx),
      nth(3n, ctx),
      nth(5n, ctx)
    ];
  } else {
    const site = al_at(ins, i);
    const cand = ((nth(5n, ctx) < 3n) ? xaAirM4bInlineCallCandidate(site, caller, candidates) : null);
    if ((cand === null)) {
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, curName, params, attrs, term, caller, candidates, cons(site, acc), ctx);
    } else {
      const blocks = xaAirFnBlocks(cand);
      const src = xaAirInstSrc(site);
      const abn = xaAirOptHInlineAllocBnames(blocks, 0n, al_len(blocks), nth(2n, ctx), nth(3n, ctx), new Map());
      const bmap = nth(2n, abn);
      const post = xaAirOptFreshVar("inljoin", nth(1n, abn), nth(0n, abn));
      const entry = bmap.get(xaAirBlkName(al_at(blocks, 0n)));
      const args = tail(xaAirInstArgs(site));
      const bp = xaAirOptHInlineBindParams(
        xaAirFnParams(cand),
        args,
        src,
        nth(0n, ctx),
        xaAirFnValtbl(caller),
        nth(1n, ctx),
        new Map(),
        acc,
        0n
      );
      const jmp = xaAirMkTerm("jump", [[sym("blk-ref"), entry, null]], src, null);
      const pre = xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(nth(4n, bp))), jmp, attrs);
      const crpo = head(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(cand)));
      const cl = xaAirOptHInlineCloneBlksRpo(
        crpo,
        blocks,
        bmap,
        head(post),
        src,
        nth(0n, bp),
        nth(1n, bp),
        nth(2n, bp),
        nth(3n, bp),
        0n,
        new Map()
      );
      const out = xaAirM4bInlineClones(nth(5n, cl), 0n, nth(4n, cl), cons(pre, nth(4n, ctx)));
      const postParams = xaAirM4bInlinePostParams(xaAirInstDsts(site), xaAirInstFacts(site), null);
      const next = [
        nth(0n, cl),
        nth(2n, cl),
        mapPut(nth(0n, abn), head(post), true),
        tail(post),
        out,
        al_wrap((nth(5n, ctx) + 1n))
      ];
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, head(post), postParams, null, term, caller, candidates, null, next);
    }
  }
}

/** Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs. */
export function xaAirM4bInlineClones(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirM4bInlineClones(blks, al_wrap((i + 1n)), n, cons(blks.get(i), acc));
  }
}

/** Bind the original call result names, including all MV slots, on the continuation block. */
export function xaAirM4bInlinePostParams(dsts: unknown, facts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const d = head(dsts);
    return xaAirM4bInlinePostParams(tail(dsts), facts, cons([xaAirVDstName(d), xaAirVDstType(d), facts], acc));
  }
}

/** Walk only original blocks and preserve the original function when no call was changed. */
export function xaAirM4bInlineBlocks(blocks: unknown, i: unknown, n: unknown, caller: unknown, candidates: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    if ((nth(5n, ctx) === 0n)) {
      return caller;
    } else {
      return xaAirOptRebuildFn(caller, xaAirListToVec(reverse(nth(4n, ctx))));
    }
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const r = xaAirM4bInlineBlock(ins, 0n, al_len(ins), xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkAttrs(blk), xaAirBlkTerm(blk), caller, candidates, null, ctx);
    return xaAirM4bInlineBlocks(blocks, al_wrap((i + 1n)), n, caller, candidates, [nth(1n, r), nth(2n, r), nth(3n, r), nth(4n, r), nth(0n, r), nth(5n, r)]);
  }
}

/** Rewrite callers with a small per-function expansion budget, retaining original exported definitions. */
export function xaAirM4bInlineAirFns(fns: unknown, candidates: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const nf = xaAirM4bInlineBlocks(blocks, 0n, nb, fn, candidates, [xaAirFnValtbl(fn), 0n, xaAirOptHInlineSeedBnames(blocks, 0n, nb, new Map()), 0n, null, 0n]);
    return xaAirM4bInlineAirFns(tail(fns), candidates, cons(nf, acc));
  }
}

/** Lower the whole module once to make cross-worker call replacement and dead-definition removal agree. */
export function xaAirM4bInlineModule(cmod: unknown, topFn: unknown, plan: unknown): unknown {
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const defs = nth(1n, tail(sr));
  const n = xaListLen(defs);
  const pureClo = xaAirLCmodPureCloP(cmod, true);
  const hd = (
    (n >= 64n)
      ? xaAirMergeLowerChunks(pmapVec(
        xaAirParLowerChunk,
        xaAirSplitChunksLoop(defs, 0n, 8n, al_wrap(al_div(n, 8n)), al_mod(n, 8n), 0n, 1000000n, sigs, topFn, pureClo, null, null, null)
      ), 0n, null, null)
      : (() => {
        const r = xaAirParLowerChunk([0n, defs, sigs, topFn, pureClo]);
        if (al_truthy(xaAirErrP(r))) {
          throw new Error(tail(r));
        } else {
          return tail(r);
        }
      })()
  );
  const fns = head(hd);
  const data = tail(hd);
  const kinds = xaAirOptHInlineBuildDataKinds(data, new Map());
  const cands = xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, new Map());
  if ((al_len(cands) === 0n)) {
    return null;
  } else {
    const rw = xaAirM4bInlineAirFns(fns, cands, null);
    const live = xaAirM4bInlineLiveFns(rw, cands, new Map());
    const shaken = xaAirM4bInlineShakeFns(rw, cands, live, new Map(), null);
    return cons(xaAirMkMod("module", data, head(shaken), ["target-independent"]), tail(shaken));
  }
}

/** Prove a private definition has no remaining direct call, tail call, or closure reference. */
export function xaAirM4bInlineLiveName(op: unknown, args: unknown, candidates: unknown, live: unknown): unknown {
  if ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "h.clo.new"))) {
    const name = xaAirVCalleeName(args);
    if (candidates.has(name)) {
      return mapPut(live, name, true);
    } else {
      return live;
    }
  } else {
    return live;
  }
}

/** Accumulate candidate references in one lowered instruction vector. */
export function xaAirM4bInlineLiveInsts(ins: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const in_ = al_at(ins, i);
    return xaAirM4bInlineLiveInsts(ins, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveName(xaAirInstOp(in_), xaAirInstArgs(in_), candidates, live));
  }
}

/** Include terminators so a surviving tail call keeps its target and closure metadata. */
export function xaAirM4bInlineLiveBlocks(blocks: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const b = al_at(blocks, i);
    const ins = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const next = xaAirM4bInlineLiveName(xaAirTermOp(term), xaAirTermArgs(term), candidates, live);
    return xaAirM4bInlineLiveBlocks(blocks, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveInsts(ins, 0n, al_len(ins), candidates, next));
  }
}

/** Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions. */
export function xaAirM4bInlineLiveFns(fns: unknown, candidates: unknown, live: unknown): unknown {
  if ((fns === null)) {
    return live;
  } else {
    const blocks = xaAirFnBlocks(head(fns));
    return xaAirM4bInlineLiveFns(tail(fns), candidates, xaAirM4bInlineLiveBlocks(blocks, 0n, al_len(blocks), candidates, live));
  }
}

/** Keep emitted code in order; retain runtime hooks even when they have no source-level callers. */
export function xaAirM4bInlineShakeFns(fns: unknown, candidates: unknown, live: unknown, dead: unknown, kept: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(kept), dead);
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    if ((candidates.has(name) &&
      (!live.has(name)) &&
      (!al_truthy(xaFpStdHookP(name))) &&
      (!al_truthy(xaAirRtJitFnNameP(name))))) {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, mapPut(dead, name, true), kept);
    } else {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, dead, cons(fn, kept));
    }
  }
}

/** Drop closure and backtrace data for the private definitions removed from codegen. */
export function xaAirM4bInlineKeepOrd(names: unknown, dead: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineKeepOrd(tail(names), dead, (dead.has(head(names)) ? acc : cons(head(names), acc)));
  }
}

/** Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state. */
export function xaAirM4bWorkerCmod(mod: unknown, prof: unknown): unknown {
  return makeXaCmod(
    null,
    null,
    xaCmodXcmid(mod),
    (al_truthy(prof) ? xaCmodXcmfuns(mod) : null),
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmsyms(mod),
    null,
    xaCmodXcmstrs(mod),
    null,
    xaCmodXcmbigs(mod),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmprof(mod),
    xaCmodXcmobjpfx(mod),
    xaCmodXcmpure(mod),
    xaCmodO2P(mod)
  );
}

/**
 * Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
 * registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
 */
export function xaAirM4bParFusedChunk(task: unknown): unknown {
  const k = nth(0n, task);
  const baseId = nth(1n, task);
  const baseDid = nth(2n, task);
  const chunkDefs = nth(3n, task);
  const cmodp = nth(4n, task);
  const fnSigs = nth(5n, task);
  const fnLblMap0 = nth(6n, task);
  const topFn = nth(7n, task);
  const wopts = nth(8n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
  const inlineP = nth(2n, wopts);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, true, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataMap = xaAirBuildDataMapLoop(chunkData, new Map());
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const hfuncs1 = (al_truthy(inlineP) ? xaAirOptHKnownCloLocal(hfuncs) : hfuncs);
    const objpfx = xaCat3("_c", String(k), "_");
    const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs1, fnLblMap0, objpfx, 0n);
    const m0a = xaCmodUpd(
      cmodp,
      _code,
      null,
      _cold,
      null,
      _id,
      baseId,
      _lams,
      null,
      _symord,
      null,
      _strord,
      null,
      _bigord,
      null,
      _quos,
      null,
      _data,
      null
    );
    const m0 = xaCmodUpd(m0a, _data, xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)));
    const bcloTbl = (al_truthy(initJitP) ? new Map() : xaAirRtBcloTable());
    const target = xaAirRaTargetX64();
    const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
    const res = xaAirM4bParFusedChunkLoop(hfuncs1, dataKinds, fnLblMap, dataMap, bcloTbl, m0, xaStreamNew(0n, null), null, target, initJitP, new Map(), null, new Map(), null, pctx);
    const mf = nth(0n, res);
    const csst = nth(1n, res);
    const sdefs = nth(2n, res);
    const jit0 = nth(3n, res);
    const bseen0 = nth(4n, res);
    const bacc0 = nth(5n, res);
    const rtRefs = nth(6n, res);
    const b1 = (
      al_truthy(jit0)
        ? cons(bseen0, bacc0)
        : xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0)
    );
    const b2 = (al_truthy(jit0) ? b1 : xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, head(b1), tail(b1)));
    const b3 = (al_truthy(jit0) ? b2 : xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, head(b2), tail(b2)));
    const bclos = (al_truthy(jit0) ? null : reverse(tail(b3)));
    const jitF = (al_truthy(jit0) ? jit0 : xaAirRtAnyJitRefP(bclos));
    const cpos0 = head(csst);
    const cpad = xaAlign16Pad(cpos0);
    const cpos = al_wrap((cpos0 + cpad));
    const cacc = xaPushNops(cpad, nth(2n, csst));
    const packed = xaParPackCacc(cacc, 0n, null, null);
    const pchunk = [
      cpos,
      nth(0n, packed),
      nth(1n, packed),
      nth(2n, packed),
      sdefs,
      xaCmodXcmcold(mf),
      xaCmodXcmsymord(mf),
      xaCmodXcmstrord(mf),
      xaCmodXcmbigord(mf),
      xaCmodXcmquos(mf),
      xaCmodXcmdata(mf)
    ];
    return [pchunk, jitF, bclos, (al_truthy(jitF) ? null : rtRefs)];
  }
}

/** Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs. */
export function xaAirM4bUnpackFusedLoop(rawVec: unknown, idx: unknown, n: unknown, chunksRev: unknown, jitP: unknown, bseen: unknown, bacc: unknown, rseen: unknown, racc: unknown, hasQuosP: unknown): unknown {
  if ((idx >= n)) {
    return [xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, hasQuosP];
  } else {
    const it = al_at(rawVec, idx);
    const pch = nth(0n, it);
    const cjit = nth(1n, it);
    const cbclos = nth(2n, it);
    const crefs = nth(3n, it);
    const njit = (al_truthy(jitP) ? jitP : cjit);
    const nhq = (al_truthy(hasQuosP) ? hasQuosP : al_bool((!(nth(9n, pch) === null))));
    const br = (al_truthy(njit) ? cons(bseen, bacc) : xaAirM4bDedupRefsLoop(cbclos, bseen, bacc));
    const rr = (al_truthy(njit) ? cons(rseen, racc) : xaAirM4bDedupRefsLoop(crefs, rseen, racc));
    return xaAirM4bUnpackFusedLoop(rawVec, al_wrap((idx + 1n)), n, cons(pch, chunksRev), njit, head(br), tail(br), head(rr), tail(rr), nhq);
  }
}

/**
 * Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
 * runtime when the program can JIT, else the routines its references reach plus element 4, the kept-name set.
 */
export function xaAirM4bSelectRtRaw(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown): unknown {
  if (al_truthy(usesJitP)) {
    return xaAirRtFullRawAndLblMap();
  } else {
    const er0 = xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, null);
    const extraRoots = (
      al_truthy(hasQuosP)
        ? cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
        : er0
    );
    const r1 = xaAirRtShakenRawFromRefs("x86-64", uRefs, extraRoots);
    const nm1 = xaAirRtRformNamesMap(nth(1n, r1), new Map());
    if ((al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", nm1)) &&
      (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", nm1)))))) {
      const r2 = xaAirRtShakenRawFromRefs("x86-64", uRefs, cons("rt_sandbox_worker_main", extraRoots));
      return xaAppendFast(r2, [xaAirRtRformNamesMap(nth(1n, r2), new Map())]);
    } else {
      return xaAppendFast(r1, [nm1]);
    }
  }
}

/**
 * M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
 * stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
 * collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
 */
export function xaAirM4bStage2RtFromRefs(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown): unknown {
  const bcloTbl = xaAirRtBcloTable();
  const raw = xaAirM4bSelectRtRaw(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl);
  const rtData = nth(0n, raw);
  const rtRforms = nth(1n, raw);
  const rtFnLblMap = nth(3n, raw);
  const sst0 = xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : 176n), null);
  const sst1a = xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304n, sst0);
  const sst1 = (
    al_truthy(usesJitP)
      ? xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a)
      : (() => {
        const stubs = xaAirM4bNonjitStubsIr(nth(4n, raw));
        if ((stubs === null)) {
          return sst1a;
        } else {
          return xaStreamAddIr(stubs, 4194304n, sst1a);
        }
      })()
  );
  const rtDm = xaBeX64BuildDataMapLoop(rtData, new Map());
  const rpr = xaAirParLowerCompileRt(rtRforms, "x86-64", nth(2n, raw), (al_truthy(usesJitP) ? null : bcloTbl), rtData, rtFnLblMap, rtDm, cmod0b, sst1);
  const cmod0d = nth(0n, rpr);
  const sst2 = nth(1n, rpr);
  const bcloRefs = (
    al_truthy(usesJitP)
      ? mapKeys(bcloTbl)
      : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), rtData, cmod0b, bcloTbl))
  );
  const jitSyms = (
    al_truthy(usesJitP)
      ? (() => {
        const rtData0 = xaAirM4bRtDataOpts(bcloRefs, null);
        const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
        return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
      })()
      : null
  );
  return [cmod0d, sst2, bcloRefs, jitSyms];
}

/** Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1. */
export function xaAirM4bParVhlChunk(task: unknown): unknown {
  const baseDid = nth(0n, task);
  const chunkDefs = nth(1n, task);
  const fnSigs = nth(2n, task);
  const topFn = nth(3n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, true, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    return lr;
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const lfuncs = xaAirParVhlList(hfuncs, dataKinds, null, null);
    return xaAirOk(cons(lfuncs, chunkData));
  }
}

/** M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage. */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1User(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  const cmod0 = xaAirPrepCmodOpts(forms, capsStr, shk, null, pure, o2, null, null, true);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const parP = (al_bool((sb === null)) && (al_bool((verifyP === null)) && al_bool((nF0 >= 160n))));
  const resPr = (
    al_truthy(parP)
      ? (() => {
        const sr = xaAirLScanCmod(cmod0, topFn, null);
        if (al_truthy(xaAirErrP(sr))) {
          throw new Error(tail(sr));
        } else {
          const fnSigs = nth(0n, tail(sr));
          const defs = nth(1n, tail(sr));
          const nDefs = xaListLen(defs);
          const nworkers = 8n;
          const qd = al_div(nDefs, nworkers);
          const rd = al_mod(nDefs, nworkers);
          const tasks = xaAirSplitChunksLoop(defs, 0n, nworkers, qd, rd, 0n, 1000000n, fnSigs, topFn, null, null, null, null);
          const resVec = pmapVec(xaAirM4bParVhlChunk, tasks);
          const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
          const lfuncs = head(mpr);
          const modData = tail(mpr);
          const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
          const cmod0b = xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0);
          const dataMap = xaAirBuildDataMapLoop(modData, new Map());
          const lmod = xaAirMkMod("module", modData, lfuncs, ["target-independent"]);
          return [fnLblMap, cmod0b, dataMap, lmod];
        }
      })()
      : (() => {
        const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
        const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
        const hfuncs0 = xaAirModFuncs(hmod);
        const modData = xaAirModData(hmod);
        const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
        const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
        const dataMap = xaAirBuildDataMapLoop(modData, new Map());
        const lmod = xaAirOptCompileHmod(null, hmod);
        return [fnLblMap, cmod0b, dataMap, lmod];
      })()
  );
  const fnLblMap = nth(0n, resPr);
  const cmod0b = nth(1n, resPr);
  const dataMap = nth(2n, resPr);
  const lmod = nth(3n, resPr);
  const usesJitP = xaAirRtModUsesJitP(lmod);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  return [topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0];
}

/**
 * M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
 * compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
 */
export function xaAirM4bStage2RtOpts(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown): unknown {
  const uRefs = (
    (al_truthy(usesJitP) || (lmod === null))
      ? null
      : xaAirRtShakeScanModFns(xaAirModFuncs(lmod), null)
  );
  return xaAirM4bStage2RtFromRefs(uRefs, cmod0b, usesJitP, bcloRefs0, null, jitNoteP);
}

/** M4b Stage 2: select full or shaken AIR runtime, emit trampolines + compat/stubs, compile RT functions, and collect `rt_jit_symtab`. */
export function xaAirM4bStage2Rt(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown): unknown {
  return xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, null);
}

/**
 * True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
 * so it carries the `M4B_X64_JIT_V01` ELF note that `alien --backend air-m4b --jit-aln` requires.
 * Get the named export's membership without rebuilding the full ordered exports list.
 */
export function xaAirM4bJitNoteP(usesJitP: unknown, cmod: unknown): unknown {
  return (
    al_truthy(usesJitP)
      ? (
        al_truthy(xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)))
          ? (
            al_truthy(xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)))
              ? (() => {
                const exports = xaCmodXcmexports(cmod);
                if ((exports === null)) {
                  return al_bool((xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) === null));
                } else {
                  return xaStrInListP("xa-jit-compile", exports);
                }
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`. */
export function xaAirM4bStage3Compile(lfuncs: unknown, fnLblMap: unknown, dataMap: unknown, cmod0d: unknown, topFn: unknown, sst2: unknown): unknown {
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), null, null);
  const fpr = xaAirParCompileFns(head(fSp), null, fnLblMap, dataMap, cmod0d, null, sst2);
  const cmod1 = xaCmodUpd(head(fpr), _code, null);
  const sst3 = tail(fpr);
  const tpr = xaAirCompileTopIrs(tail(fSp), fnLblMap, dataMap, cmod1, null, null);
  const ipr = xaAirM4bCompileInitProgram(head(tpr), topFn, sst3);
  const modf = head(ipr);
  const sstf = xaAirStreamIrs(tail(tpr), tail(ipr));
  return cons(modf, sstf);
}

/**
 * Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
 * `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  return xaCompileAirM4bCmodElf(xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true), prof);
}

/**
 * Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
 * it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
 * Select the compiled image only when the inlining delta stays below 1% of the original ELF size.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElf(cmod: unknown, prof: unknown): unknown {
  const verifyP = al_or(xaCmodSandboxP(cmod), () => al_bool((!(xaCmodCaps(cmod) === null))));
  const enabled = (
    al_truthy(xaCmodO2P(cmod))
      ? (al_bool((!al_truthy(verifyP))) && al_bool((!(al_truthy(xaAirM4bNoInlineP(cmod, prof))))))
      : null
  );
  const plan = (al_truthy(enabled) ? xaAirM4bInlinePlan(cmod) : new Map());
  const baseline = xaCompileAirM4bCmodElfPlan(cmod, prof);
  const alt = ((al_len(plan) === 0n) ? null : xaAirM4bInlineElf(cmod, plan));
  if ((al_truthy(alt) && ((head(alt) * 100n) <= (head(baseline) * 101n)))) {
    return alt;
  } else {
    return baseline;
  }
}

/** Compile the rewritten module with the normal M4b runtime and codegen stages. */
export function xaAirM4bInlineElf(cmod: unknown, plan: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const rw = xaAirM4bInlineModule(cmod, topFn, plan);
  if ((rw === null)) {
    return null;
  } else {
    const ord = xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), tail(rw), null);
    const next = xaCmodUpd(cmod, _funord, ord);
    return xaAirM4bFinishHmod(next, topFn, null, true, true, head(rw));
  }
}

/** Emit the unchanged M4b pipeline for normal builds and as the size-guard reference. */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfPlan(cmod0: unknown, prof: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const noInl = xaAirM4bNoInlineP(cmod0, prof);
  const inlineP = (
    al_truthy(xaCmodO2P(cmod0))
      ? (al_bool((noInl === null)) && al_bool((verifyP === null)))
      : null
  );
  const parFusedP = (al_bool((sb === null)) && (al_bool((verifyP === null)) && al_bool((nF0 >= 64n))));
  if (al_truthy(parFusedP)) {
    const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
    const sr = xaAirLScanCmod(cmod0, topFn, null);
    if (al_truthy(xaAirErrP(sr))) {
      throw new Error(tail(sr));
    } else {
      const fnSigs = nth(0n, tail(sr));
      const dSp = xaAirSplitTopDefs(nth(1n, tail(sr)), topFn, null, null);
      const defs = head(dSp);
      const topDefs = tail(dSp);
      const funs0 = xaCmodXcmfuns(cmod0);
      const preJitP = (
        al_bool((!(xaSbGet("xa-jit-compile", funs0) === null))) ||
        (
          al_bool((!(xaSbGet("xa-jit-compile-sandbox", funs0) === null))) ||
          (
            al_bool((!(xaSbGet("xa_jit_compile", funs0) === null))) ||
            al_bool((!(xaSbGet("xa_jit_compile_sandbox", funs0) === null)))
          )
        )
      );
      const nworkers = ((nF0 >= 160n) ? 8n : 4n);
      const cmodp = xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0));
      const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
      const id0 = xaCmodXcmid(cmodp);
      const wopts = [preJitP, prof, inlineP];
      const tasks = xaAirSplitFusedChunksLoop(defs, 0n, nworkers, 0n, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, null);
      const rawVec = pmapVec(xaAirM4bParFusedChunk, tasks);
      const topRaw = (
        (topDefs === null)
          ? null
          : xaAirM4bParFusedChunk([
            nworkers,
            (id0 + ((nworkers + 1n) * 10000000n)),
            ((nworkers + 1n) * 1000000n),
            topDefs,
            cmodw,
            fnSigs,
            fnLblMap0,
            topFn,
            wopts
          ])
      );
      const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, al_len(rawVec), null, preJitP, new Map(), null, new Map(), null, null);
      const unp = (
        (topRaw === null)
          ? unp0
          : (() => {
            const tUnp = xaAirM4bUnpackFusedLoop([topRaw], 0n, 1n, null, nth(1n, unp0), new Map(), null, new Map(), null, nth(4n, unp0));
            const tj = nth(1n, tUnp);
            const tb = (al_truthy(tj) ? null : xaAirM4bMergeBclos(nth(2n, tUnp), nth(2n, unp0)));
            const tr = (al_truthy(tj) ? null : xaAppendFast(nth(3n, tUnp), nth(3n, unp0)));
            return [nth(0n, unp0), tj, tb, tr, nth(4n, tUnp)];
          })()
      );
      const userResVec = nth(0n, unp);
      const topCres = ((topRaw === null) ? null : nth(0n, topRaw));
      const jitChunks = nth(1n, unp);
      const chunkBclos = nth(2n, unp);
      const uRefs = nth(3n, unp);
      const hasQuosP = nth(4n, unp);
      const cmodBclos = (al_truthy(jitChunks) ? null : xaAirRtCollectBcloRefs(null, cmodp));
      const bcloRefs0 = (al_truthy(jitChunks) ? null : xaAirM4bMergeBclos(chunkBclos, cmodBclos));
      const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirRtAnyJitRefP(bcloRefs0));
      const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
      const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + 100000000n));
      const s2 = xaAirM4bStage2RtFromRefs(uRefs, cmodRt0, usesJitP, bcloRefs0, hasQuosP, jitNoteP);
      const cmod0d = nth(0n, s2);
      const sst2 = nth(1n, s2);
      const bcloRefs = nth(2n, s2);
      const jitSyms = nth(3n, s2);
      const pos0 = head(sst2);
      const pad0 = xaAlign16Pad(pos0);
      const pos0a = al_wrap((pos0 + pad0));
      const acc0a = xaPushNops(pad0, nth(2n, sst2));
      const fpr = xaParMergeChunksOpts(userResVec, 0n, cmod0d, 4194304n, pos0a, nth(1n, sst2), acc0a, xaCmodXcmcold(cmod0d), xaCmodXcmsyms(cmod0d), xaCmodXcmsymord(cmod0d), xaCmodXcmstrs(cmod0d), xaCmodXcmstrord(cmod0d), xaCmodXcmbigs(cmod0d), xaCmodXcmbigord(cmod0d), xaCmodXcmquos(cmod0d), xaCmodXcmdata(cmod0d), true);
      const cmod1a = xaCmodUpd(head(fpr), _code, null);
      const cmod1 = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
      const sst3 = tail(fpr);
      const ipr = xaAirM4bCompileInitProgram(cmod1, topFn, sst3);
      const modf = head(ipr);
      const sstf0 = tail(ipr);
      const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
      const bcloRefsF = (
        al_truthy(usesJitP)
          ? bcloRefs
          : xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
      );
      const rtdata = xaAirM4bRtDataOpts(bcloRefsF, jitSyms);
      const udata = xaBuildUserData(modf);
      return xaStreamFinishElfOpts(
        sstf,
        rtdata,
        udata,
        0n,
        (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null)
      );
    }
  } else {
    const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod);
  }
}

/** Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data. */
export function xaAirM4bFinishHmod(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const hfuncs1 = (
    al_truthy(inlineP)
      ? xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, new Map()))
      : hfuncs0
  );
  const hmod1 = (
    al_truthy(inlineP)
      ? xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod))
      : hmod
  );
  const lmod0 = xaAirOptCompileHmodOpts(null, hmod1, (al_truthy(inlineP) ? inlineP : noInl));
  const lmod = (
    (prof === null)
      ? lmod0
      : xaAirMkMod(
        xaAirModName(lmod0),
        xaAirModData(lmod0),
        xaAirAttachProfFidsLoop(xaAirModFuncs(lmod0), xaCmodXcmfuns(cmod0b), topFn, null),
        xaAirModAttrs(lmod0)
      )
  );
  const usesJitP = xaAirRtModUsesJitP(lmod);
  const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmod0b);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const s2 = xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP);
  const cmod0d = nth(0n, s2);
  const sst2 = nth(1n, s2);
  const bcloRefs = nth(2n, s2);
  const jitSyms = nth(3n, s2);
  const ipr = xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2);
  const modf = head(ipr);
  const sstf = tail(ipr);
  const bcloRefsF = (
    al_truthy(usesJitP)
      ? bcloRefs
      : xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
  );
  const rtdata = xaAirM4bRtDataOpts(bcloRefsF, jitSyms);
  const udata = xaBuildUserData(modf);
  return xaStreamFinishElfOpts(
    sstf,
    rtdata,
    udata,
    0n,
    (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null)
  );
}

/** Default-option M4b build (no profiling, contracts, or tracing). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, capsStr, shk, null, pure, o2, null, null);
}

/** Compile forms into a packed shaken M4b AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfPacked(forms: unknown): unknown {
  return xaCompileAirM4bElfFull(forms, "all", true, true, null);
}

/** Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElf(forms: unknown): unknown {
  const packed = xaCompileAirM4bElfPacked(forms);
  return xaChunksToHexLoop(tail(packed), null);
}

/**
 * Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
 * no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
 */
export function xaDaemonPrefix(): unknown {
  return null;
}

/**
 * Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
 * prefix is unused), so a portable-runtime compiler's daemon never reaches the legacy x86-64 pipeline.
 */
/** @caps (!jit !io !try) */
export function xaDaemonCompile(forms: unknown, _pfx: unknown): unknown {
  return xaCompileAirM4bElfPacked(forms);
}

