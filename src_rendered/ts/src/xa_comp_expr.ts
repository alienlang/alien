// [Alien pure view (ts) | 824 fns, 0 structs | 0 effectful]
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

/** List of integer hardware register indices for expression codegen. */
export type XaCompExprRegList = readonly bigint[];

/** List of strings used for expression codegen labels and identifiers. */
export type XaCompExprStrList = readonly string[];

/** Generic list of `(a . b)` pairs for expression codegen binding tables. */
export type XaCompExprPairList<A, B> = readonly [A, B][];

/**
 * Discovered pure macro (via alien-fmt --discover-macros)
 * Convenience macro that rewinds the slot cursor on the context returned in the car of a codegen result pair.
 */
// macro
export function xaCtxRestoreCar(saved: unknown, res: unknown): unknown {
  return [sym("xa-ctx-restore-slot"), saved, [sym("car"), res]];
}

/** Append a single encoded IR instruction into the current compilation module's code buffer. */
export function xaEmitSeq(mod: unknown, ins: unknown): unknown {
  return xaCmodEmit(ins, mod);
}

/** Emit RDTSC function-exit cycle accounting before a non-leaf return when profiling instrumentation is enabled. */
export function xaEmitProfExitIn(ctx: unknown, mod: unknown): unknown {
  if ((xaCmodXcmprof(mod) === null)) {
    return mod;
  } else {
    const fn = xaFnctxXfcfn(ctx);
    if (al_equal(al_len(fn), 0n)) {
      return mod;
    } else {
      const frec = xaSbGetVal(fn, xaCmodXcmfuns(mod));
      if ((frec === null)) {
        return mod;
      } else {
        const fid = head(frec);
        const tlbl = xaCat3("xpc_", String(fid), "_t");
        return xaEmit(
          mod,
          movRr(11n, 0n),
          movRm(10n, 4n, 0n),
          movMr(4n, 0n, 2n),
          rdtsc(),
          shlRi(2n, 32n),
          orRr(0n, 2n),
          subRr(0n, 10n),
          movRrip(10n, tlbl),
          addRr(10n, 0n),
          movRipr(tlbl, 10n),
          movRm(2n, 4n, 0n),
          movRr(0n, 11n)
        );
      }
    }
  }
}

/** Zero the thread-local multi-value frame marker (gs:[224]) when a single-value expression sits in mv-let tail mode. */
export function xaClearMvIf2(intail: unknown, mod: unknown): unknown {
  if ((!(al_equal(intail, 2n)))) {
    return mod;
  } else {
    const m1 = xaEmit(mod, movRi(11n, 0n));
    return xaEmit(m1, movGsr(224n, 11n));
  }
}

/** Emit a runtime type guard check against a register, bypassing untyped or boolean annotations. */
export function xaCgEmitTypeGuard(pt: unknown, reg: unknown, scr: unknown, scr2: unknown, allowbig: unknown, mod: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return mod;
  } else {
    const lp = xaCmodLabel(".Ltg", mod);
    const lok = head(lp);
    const mod1 = tail(lp);
    const nc = xaEmitTypeGuardCore(pt, reg, scr, scr2, lok, allowbig, mod1, xaCmodXcmcode(mod1));
    return cons(nc, tail(mod1));
  }
}

/** Check whether the current function is declared to return exactly one value (scalar return contract). */
export function xaCgScalarReturnP(ctx: unknown, mod: unknown): unknown {
  return al_equal(xaCmodDeclaredRetcnt(xaFnctxXfcfn(ctx), mod), 1n);
}

/**
 * Map legacy return-guard + scalar-return flag to rt_tail_guard descriptor code:
 * nil (plain tail jump), 0..16 (O(1)-stack trampoline), or 'unsupported (struct/ADT guard).
 */
export function xaCgTailGuardCode(rg: unknown, scalarP: unknown): unknown {
  if ((rg === null)) {
    if (al_truthy(scalarP)) {
      return 0n;
    } else {
      return null;
    }
  } else if (al_equal(rg, 1n)) {
    return 1n;
  } else if (al_equal(rg, "f64")) {
    return 2n;
  } else if (al_equal(rg, "str")) {
    return 3n;
  } else if (al_equal(rg, "sym")) {
    return 4n;
  } else if (al_equal(rg, "pair")) {
    return 5n;
  } else if (al_equal(rg, "list")) {
    return 6n;
  } else if (al_equal(rg, "vec")) {
    return 7n;
  } else if (al_equal(rg, "map")) {
    return 8n;
  } else if (al_equal(rg, "fn")) {
    return 9n;
  } else if (al_equal(rg, "slice")) {
    return 10n;
  } else if (al_equal(rg, "pid")) {
    return 11n;
  } else if (al_equal(rg, "i64-vec")) {
    return 12n;
  } else if (al_equal(rg, "f64-vec")) {
    return 13n;
  } else if (al_equal(rg, "f32-vec")) {
    return 14n;
  } else if (al_equal(rg, "i32-vec")) {
    return 15n;
  } else if (al_equal(rg, "u8-vec")) {
    return 16n;
  } else {
    return sym("unsupported");
  }
}

/** True when a direct callee already enforces caller's return type guard `rg` itself. */
export function xaCgCalleeCoversRetguardP(callee: unknown, rg: unknown, mod: unknown): unknown {
  if ((rg === null)) {
    return true;
  } else {
    const crt = xaTypFnRet(callee, mod);
    if ((al_equal(crt, rg) && al_equal(xaCmodDeclaredRetcnt(callee, mod), 1n))) {
      if (al_equal(rg, 1n)) {
        const frec = xaSbGetVal(callee, xaCmodXcmfuns(mod));
        return (al_bool((!(frec === null))) && al_bool((xaBodyIsRawI64RefP(nth(3n, frec)) === null)));
      } else {
        return true;
      }
    } else {
      return null;
    }
  }
}

/** Classify a direct tail call as `'tail-jmp` (covered single-return) or `'scalar-tail` (needs truncation/guard). */
export function xaCgCallTailMode(callee: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((!(al_equal(intail, true)))) {
    return intail;
  } else {
    const rg = xaCmodRetguard(mod);
    const needTrunc = (
      al_truthy(xaCgScalarReturnP(ctx, mod))
        ? al_bool((!(al_truthy(xaO2CalleeSingleRetP(callee, mod)))))
        : null
    );
    const needRg = (
      al_bool((!(rg === null))) &&
      al_bool((!(al_truthy(xaCgCalleeCoversRetguardP(callee, rg, mod)))))
    );
    if (((needTrunc === null) && (needRg === null))) {
      return sym("tail-jmp");
    } else {
      return sym("scalar-tail");
    }
  }
}

/** Finalize expression codegen in tail or mv-let mode by clearing MV state, checking return guards, and emitting epilogue/ret. */
export function xaFinishTail(intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(intail, 2n)) {
    return xaClearMvIf2(2n, mod);
  } else if ((al_equal(intail, true) === null)) {
    return mod;
  } else {
    const rg = xaCmodRetguard(mod);
    const m0 = (al_truthy(xaCgScalarReturnP(ctx, mod)) ? xaClearMvIf2(2n, mod) : mod);
    const mg = ((rg === null) ? m0 : xaCgEmitTypeGuard(rg, 0n, 11n, 10n, null, m0));
    if (al_truthy(xaFnctxXfcleaf(ctx))) {
      return xaEmit(mg, ret());
    } else {
      const mp = xaEmitProfExitIn(ctx, mg);
      const nc = xaRtEpiOnto(xaCmodXcmcode(mp));
      return xaCmodUpd(mp, _code, nc);
    }
  }
}

/** Load a lexical binding from its register, stack frame slot, raw-sp slot, or closure environment slot into a target register. */
export function xaEmitLoadLoc(loc: unknown, reg: unknown, mod: unknown): unknown {
  const kind = head(loc);
  const idx = nth(1n, loc);
  if (al_equal(kind, 0n)) {
    return xaEmit(mod, movRr(reg, idx));
  } else if (al_equal(kind, 1n)) {
    return xaEmit(mod, movRm(reg, 5n, xaSlotOff(idx)));
  } else if (al_equal(kind, 4n)) {
    return xaEmit(mod, movRm(reg, 4n, (idx * 8n)));
  } else {
    const i8 = (idx * 8n);
    const off = (36n + i8);
    const mod2 = xaEmit(mod, movRm(reg, 5n, -40n));
    return xaEmit(mod2, movRm(reg, reg, off));
  }
}

/** Read a lexical variable into a general-purpose register, boxing unboxed XMM f64 locals on the fly. */
export function xaEmitReadVar(loc: unknown, reg: unknown, mod: unknown): unknown {
  if (al_equal(head(loc), 3n)) {
    const m1 = xaEmit(mod, movsdXx(0n, nth(1n, loc)));
    const m2 = xaCgF64BoxXmm0(m1);
    if (al_equal(reg, 0n)) {
      return m2;
    } else {
      return xaEmit(m2, movRr(reg, 0n));
    }
  } else {
    return xaEmitLoadLoc(loc, reg, mod);
  }
}

/** Store a register value into a mutable lexical binding's register, frame slot, or sp-relative slot. */
export function xaEmitStoreLoc(loc: unknown, reg: unknown, mod: unknown): unknown {
  const kind = head(loc);
  const idx = nth(1n, loc);
  if (al_equal(kind, 0n)) {
    return xaEmit(mod, movRr(idx, reg));
  } else if (al_equal(kind, 2n)) {
    throw new Error("Compiler error: unboxed closure slot store");
  } else if (al_equal(kind, 4n)) {
    return xaEmit(mod, movMr(4n, (idx * 8n), reg));
  } else {
    return xaEmit(mod, movMr(5n, xaSlotOff(idx), reg));
  }
}

/** Resolve the data label for a top-level global variable slot in standalone or XAO mode. */
export function xaGlobLblOf(gid: unknown, gname: unknown, mod: unknown): unknown {
  if (al_equal(al_len(xaCmodXcmobjpfx(mod)), 0n)) {
    return ("xg_" + String(gid));
  } else {
    return ("xg:" + gname);
  }
}

/** Materialize any quoted datum into a register, using immediate encodings for atoms and interned quote slots for aggregates. */
export function xaCgQuoteInto(qval: unknown, reg: unknown, mod: unknown): unknown {
  if ((qval === null)) {
    return xaEmit(mod, movRi(reg, 7n));
  } else if (numberp(qval)) {
    return xaCgIntInto(qval, reg, mod);
  } else if (stringp(qval)) {
    return xaCgStrInto(qval, reg, mod);
  } else if (symbolp(qval)) {
    return xaCgSymLitInto(String(qval), reg, mod);
  } else {
    const pair = xaCmodAddQuote(qval, mod);
    const qid = head(pair);
    const mod2 = tail(pair);
    const lbl = xaObjSym("xq_", qid, mod2);
    return xaEmit(mod2, movRrip(reg, lbl));
  }
}

/** Compile a `(quote ...)` expression into rax and apply tail-position finalization. */
export function xaCgQuote(qval: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaClearMvIf2(intail, __th_1);
  const __th_3 = xaCgQuoteInto(qval, 0n, __th_2);
  const __th_4 = xaFinishTail(intail, ctx, __th_3);
  return cons(ctx, __th_4);
}

/** Load a variable reference into a target register, resolving locals, `__xa_b_` builtin aliases, `t`/`nil`, functions, and builtins. */
export function xaCgVarInto(vname: unknown, reg: unknown, ctx: unknown, mod: unknown): unknown {
  const loc = xaLexLookup(vname, xaFnctxXfcenv(ctx));
  if ((al_bool((loc === null)) === null)) {
    return xaEmitReadVar(loc, reg, mod);
  } else if (al_truthy(xaBiAliasP(vname))) {
    const bn = al_sub(vname, 7n, al_len(vname));
    const binfo = xaBuiltinInfo(bn);
    if ((al_bool((binfo === null)) === null)) {
      return xaCgVarBuiltinInto(nth(2n, binfo), reg, xaCgCapGuard(bn, ctx, mod));
    } else {
      throw new Error(("Unbound variable: " + vname));
    }
  } else if (al_equal(vname, "t")) {
    return xaEmit(mod, movRrip(reg, "rt_val_t"));
  } else if (al_equal(vname, "nil")) {
    return xaEmit(mod, movRi(reg, 7n));
  } else {
    const frec = xaSbGetVal(vname, xaCmodXcmfuns(mod));
    if ((!(frec === null))) {
      return xaCgVarFunInto(head(frec), vname, reg, mod);
    } else {
      const binfo = xaBuiltinInfo(vname);
      if ((al_bool((binfo === null)) === null)) {
        return xaCgVarBuiltinInto(nth(2n, binfo), reg, xaCgCapGuard(vname, ctx, mod));
      } else {
        throw new Error(("Unbound variable: " + vname));
      }
    }
  }
}

/**
 * Direct calls must pass exactly the callee's parameters (missing arguments would otherwise be taken from whatever
 * the argument registers still hold). Checked before any inlining / fast-path decision, identically at -O1 and -O2.
 */
export function xaCgArityGuardFn(hname: unknown, frec: unknown, args: unknown, mod: unknown): unknown {
  const ar = nth(1n, frec);
  if ((ar < 0n)) {
    return mod;
  } else {
    const ok = xaArityCheck(hname, cons(ar, ar), xaListLen(args));
    return mod;
  }
}

/** Enforce compile-time builtin call arity against the builtin's allowed range before any fast-path lowering. */
export function xaCgArityGuardBi(hname: unknown, binfo: unknown, args: unknown, mod: unknown): unknown {
  const ok = xaArityCheck(hname, xaBuiltinArityRange(hname, head(binfo)), xaListLen(args));
  return mod;
}

/**
 * Defense in depth: codegen itself refuses to emit a capability-gated builtin that the (pre-/post-optimizer)
 * capability walk did not allow, so an optimizer bug can never turn into a capability bypass.
 */
export function xaCgCapGuard(hname: unknown, ctx: unknown, mod: unknown): unknown {
  const cspec = xaCmodCaps(mod);
  if ((cspec === null)) {
    return mod;
  } else {
    const rc = xaOpRequiredCap(hname);
    if (((!(rc === null)) && (xaCapAllowedP(rc, tail(cspec)) === null))) {
      throw new Error(("Capability error in codegen: " + (hname + (" requires capability " + rc))));
    } else {
      return mod;
    }
  }
}

/** Load a tagged first-class closure pointer (tag 4) for a top-level user function into a register. */
export function xaCgVarFunInto(fid: unknown, fname: unknown, reg: unknown, mod: unknown): unknown {
  const lbl = xaCloLblOf(fid, fname, mod);
  const mod2 = xaEmit(mod, leaRip(reg, lbl));
  return xaEmit(mod2, addRi(reg, 4n));
}

/** Load a tagged first-class closure pointer (tag 4) for a runtime builtin stub into a register. */
export function xaCgVarBuiltinInto(clbl: unknown, reg: unknown, mod: unknown): unknown {
  const mod2 = xaEmit(mod, leaRip(reg, clbl));
  return xaEmit(mod2, addRi(reg, 4n));
}

/** Compile a variable reference expression into rax and finish tail handling. */
export function xaCgVar(vname: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaClearMvIf2(intail, __th_1);
  const __th_3 = xaCgVarInto(vname, 0n, ctx, __th_2);
  const __th_4 = xaFinishTail(intail, ctx, __th_3);
  return cons(ctx, __th_4);
}

/** Predicate for side-effect-free atomic expressions (literals, symbols, quotes, vector literals) evaluable without clobbering temporaries. */
export function xaAtomP(expr: unknown): unknown {
  if ((expr === null)) {
    return true;
  } else if (numberp(expr)) {
    return true;
  } else if (stringp(expr)) {
    return true;
  } else if (symbolp(expr)) {
    return true;
  } else if ((pairp(expr) === null)) {
    return true;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) && al_equal(String(hd), "quote"))) {
      return true;
    } else if ((symbolp(hd) && al_equal(String(hd), "__xa_vec_lit"))) {
      return true;
    } else {
      return null;
    }
  }
}

/** Context-aware atomic predicate that excludes unboxed XMM f64 locals because reading them allocates a heap box. */
export function xaAtomInP(expr: unknown, ctx: unknown): unknown {
  if (symbolp(expr)) {
    const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
    if (((al_bool((loc === null)) === null) && al_equal(head(loc), 3n))) {
      return null;
    } else {
      return true;
    }
  } else {
    return xaAtomP(expr);
  }
}

/** Check that every expression in a list is context-atomically evaluable without clobbering calls. */
export function xaAllAtomsInP(xs: unknown, ctx: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((xaAtomInP(head(xs), ctx) === null)) {
    return null;
  } else {
    return xaAllAtomsInP(tail(xs), ctx);
  }
}

/** Emit code to load an atomic expression directly into a chosen register without touching stack spill slots. */
export function xaEmitAtomInto(expr: unknown, reg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return xaEmit(mod, movRi(reg, 7n));
  } else if (numberp(expr)) {
    return xaCgIntInto(expr, reg, mod);
  } else if (stringp(expr)) {
    return xaCgStrInto(expr, reg, mod);
  } else if (symbolp(expr)) {
    return xaCgVarInto(String(expr), reg, ctx, mod);
  } else if ((pairp(expr) === null)) {
    return xaEmit(mod, movRi(reg, 7n));
  } else {
    const hd = head(expr);
    if ((symbolp(hd) && al_equal(String(hd), "__xa_vec_lit"))) {
      return xaCgQuoteInto(expr, reg, mod);
    } else {
      return xaCgQuoteInto(nth(1n, expr), reg, mod);
    }
  }
}

/** Return the GPR id (non-rax) holding an immutable, unboxed lexical symbol in `ctx`, or `nil`. */
export function xaCgRegAtom(expr: unknown, ctx: unknown): unknown {
  if ((symbolp(expr) === null)) {
    return null;
  } else {
    const sname = String(expr);
    const loc = xaLexLookup(sname, xaFnctxXfcenv(ctx));
    if (((al_bool((loc === null)) === null) &&
      al_equal(head(loc), 0n) &&
      al_equal(nth(2n, loc), 0n) &&
      (!(al_equal(nth(1n, loc), 0n))) &&
      (xaAvlGet(sname, xaFnctxXfcboxed(ctx)) === null) &&
      (xaAvlGet(sname, xaFnctxXfcmut(ctx)) === null))) {
      return nth(1n, loc);
    } else {
      return null;
    }
  }
}

/** Check whether a register id is callee-saved (`rbx`=3, `r14`=14, `r15`=15). */
export function xaCgCalleeSavedP(r: unknown): unknown {
  return (al_equal(r, 3n) || (al_equal(r, 14n) || al_equal(r, 15n)));
}

/** Test whether an atomic expression is pure and immutable across subexpression evaluation. */
export function xaCgAtomPureP(expr: unknown, ctx: unknown): unknown {
  if ((expr === null)) {
    return true;
  } else if (numberp(expr)) {
    return true;
  } else if (stringp(expr)) {
    return true;
  } else if (symbolp(expr)) {
    const sname = String(expr);
    return (
      al_bool((xaAvlGet(sname, xaFnctxXfcmut(ctx)) === null)) &&
      al_bool((xaAvlGet(sname, xaFnctxXfcboxed(ctx)) === null))
    );
  } else if ((pairp(expr) && symbolp(head(expr)) && al_equal(String(head(expr)), "quote"))) {
    return true;
  } else {
    return null;
  }
}

/** Evaluate a two-argument expression pair into rdi (7) and rsi (6), spilling the first only when both operands are non-atomic. */
export function xaCgPairArgs(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomInP(e2, ctx))) {
    return xaCgPairArgsAtom(e1, e2, ctx, mod);
  } else if ((al_truthy(xaAtomInP(e1, ctx)) && al_truthy(xaCgAtomPureP(e1, ctx)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r2 = xaCgExpr(e2, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r2);
    const __th_1 = xaEmit(tail(r2), movRr(6n, 0n));
    const __th_2 = xaEmitAtomInto(e1, 7n, ctx1, __th_1);
    return cons(ctx1, __th_2);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlot(ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(e1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExpr(e2, null, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, r2);
    return cons(ctx3, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRm(7n, 5n, xaSlotOff(s0))));
  }
}

/** Check whether any active lexical binding in `env` lives in an unboxed XMM register (`kind 3`). */
export function xaEnvHasXmmP(env: unknown): unknown {
  if ((env === null)) {
    return null;
  } else if (al_equal(head(tail(head(env))), 3n)) {
    return true;
  } else {
    return xaEnvHasXmmP(tail(env));
  }
}

/** Match an `-O2` typed `(i64-vec-ref v i)` or `(at v i)` where `v` is proven `i64-vec` and `i` is a fixnum. */
export function xaO2TypedI64vecrefP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  return (
    al_truthy(xaCmodO2P(mod))
      ? (
        pairp(expr)
          ? (
            symbolp(head(expr))
              ? (() => {
                const hn = String(head(expr));
                const args = tail(expr);
                return (
                  (al_equal(hn, "i64-vec-ref") || al_equal(hn, "at"))
                    ? (
                      al_equal(xaListLen(args), 2n)
                        ? (
                          al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod))
                            ? (
                              al_equal(xaExprType(head(args), ctx, mod), "i64-vec")
                                ? xaExprFixnumP(nth(1n, args), ctx, mod)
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
  );
}

/** Match an `-O2` typed `u8-vec-ref`/`i32-vec-ref` or `(at v i)` on `u8-vec`/`i32-vec` with a fixnum index. */
export function xaO2TypedPvecrefP(hn: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  return (
    al_truthy(xaCmodO2P(mod))
      ? (
        al_equal(argc, 2n)
          ? (
            al_truthy((
              (al_equal(hn, "u8-vec-ref") && al_equal(xaExprType(head(args), ctx, mod), "u8-vec"))
                ? true
                : (
                  (al_equal(hn, "i32-vec-ref") && al_equal(xaExprType(head(args), ctx, mod), "i32-vec"))
                    ? true
                    : (
                      al_equal(hn, "at")
                        ? (() => {
                          const vt = xaExprType(head(args), ctx, mod);
                          return (al_equal(vt, "u8-vec") || al_equal(vt, "i32-vec"));
                        })()
                        : null
                    )
                )
            ))
              ? xaExprFixnumP(nth(1n, args), ctx, mod)
              : null
          )
          : null
      )
      : null
  );
}

/** Tail-recursive worklist verifier proving an expression tree consists solely of atoms and pure inline `fx*` or zero-call typed-load ops. */
export function xaCgFxTreeLoop(wl: unknown, steps: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if ((steps <= 0n)) {
    return null;
  } else {
    const expr = head(wl);
    const rem = tail(wl);
    if (al_truthy(xaAtomInP(expr, ctx))) {
      return xaCgFxTreeLoop(rem, (steps - 1n), ctx, mod);
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      const args = tail(expr);
      const argc = xaListLen(args);
      if ((xaUnshadowedBuiltinP(hn, ctx, mod) === null)) {
        return null;
      } else if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
        const a0 = head(args);
        if (al_truthy(xaO2TypedI64vecrefP(a0, ctx, mod))) {
          return xaCgFxTreeLoop(cons(head(tail(a0)), cons(nth(1n, tail(a0)), rem)), (steps - 1n), ctx, mod);
        } else {
          return xaCgFxTreeLoop(cons(a0, rem), (steps - 1n), ctx, mod);
        }
      } else if ((al_equal(argc, 2n) &&
        (al_equal(hn, "fx+") ||
          al_equal(hn, "fx-") ||
          al_equal(hn, "fx*") ||
          al_equal(hn, "fxand") ||
          al_equal(hn, "fxor") ||
          al_equal(hn, "fxxor") ||
          al_equal(hn, "fxshl") ||
          al_equal(hn, "fxshr")))) {
        const a1 = head(args);
        const a2 = nth(1n, args);
        const w1 = (
          al_truthy(xaO2TypedI64vecrefP(a2, ctx, mod))
            ? cons(head(tail(a2)), cons(nth(1n, tail(a2)), rem))
            : cons(a2, rem)
        );
        const w2 = (
          (al_truthy(xaAtomInP(a2, ctx)) && al_truthy(xaO2TypedI64vecrefP(a1, ctx, mod)))
            ? cons(head(tail(a1)), cons(nth(1n, tail(a1)), w1))
            : cons(a1, w1)
        );
        return xaCgFxTreeLoop(w2, (steps - 1n), ctx, mod);
      } else if ((al_truthy(xaCmodO2P(mod)) && al_equal(argc, 2n) && al_equal(hn, "bytes-u32-at"))) {
        return xaCgFxTreeLoop(cons(head(args), cons(nth(1n, args), rem)), (steps - 1n), ctx, mod);
      } else if (al_truthy(xaO2TypedPvecrefP(hn, args, argc, ctx, mod))) {
        return xaCgFxTreeLoop(cons(head(args), cons(nth(1n, args), rem)), (steps - 1n), ctx, mod);
      } else {
        return null;
      }
    }
  }
}

/** Test whether an expression is a bounded pure `fx*` tree (or direct typed `i64-vec` load) safe while holding a temporary in `r10`/`r9`/`r11`. */
export function xaCgFxTreeP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else if (al_truthy(xaO2TypedI64vecrefP(expr, ctx, mod))) {
    return xaCgFxTreeLoop([head(tail(expr)), nth(1n, tail(expr))], 16n, ctx, mod);
  } else {
    return xaCgFxTreeLoop([expr], 16n, ctx, mod);
  }
}

/** Pick the first unused temporary scratch register from `(r10, r9, r11)` not occupied in `env`. */
export function xaCgPickAluTreg(env: unknown): unknown {
  if ((xaEnvUsesRegP(env, 10n) === null)) {
    return 10n;
  } else if ((xaEnvUsesRegP(env, 9n) === null)) {
    return 9n;
  } else if ((xaEnvUsesRegP(env, 11n) === null)) {
    return 11n;
  } else {
    return null;
  }
}

/** Tail-recursive worklist verifier proving an expression compiles via atomic/linear `fx*` or zero-call typed-load ops without touching `r10`. */
export function xaCgR10FreeLoop(wl: unknown, steps: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else if ((steps <= 0n)) {
    return null;
  } else {
    const expr = head(wl);
    const rem = tail(wl);
    if (al_truthy(xaAtomInP(expr, ctx))) {
      return xaCgR10FreeLoop(rem, (steps - 1n), ctx, mod);
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      const args = tail(expr);
      const argc = xaListLen(args);
      if ((xaUnshadowedBuiltinP(hn, ctx, mod) === null)) {
        return null;
      } else if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
        const a0 = head(args);
        if (al_truthy(xaO2TypedI64vecrefP(a0, ctx, mod))) {
          return xaCgR10FreeLoop(cons(head(tail(a0)), cons(nth(1n, tail(a0)), rem)), (steps - 1n), ctx, mod);
        } else {
          return xaCgR10FreeLoop(cons(a0, rem), (steps - 1n), ctx, mod);
        }
      } else if ((al_equal(argc, 2n) &&
        (al_equal(hn, "fx+") ||
          al_equal(hn, "fx-") ||
          al_equal(hn, "fx*") ||
          al_equal(hn, "fxand") ||
          al_equal(hn, "fxor") ||
          al_equal(hn, "fxxor") ||
          al_equal(hn, "fxshl") ||
          al_equal(hn, "fxshr")))) {
        const a1 = head(args);
        const a2 = nth(1n, args);
        if (al_truthy(xaAtomInP(a2, ctx))) {
          if (al_truthy(xaO2TypedI64vecrefP(a1, ctx, mod))) {
            return xaCgR10FreeLoop(cons(head(tail(a1)), cons(nth(1n, tail(a1)), rem)), (steps - 1n), ctx, mod);
          } else {
            return xaCgR10FreeLoop(cons(a1, rem), (steps - 1n), ctx, mod);
          }
        } else if ((al_truthy(xaAtomInP(a1, ctx)) && al_truthy(xaCgAtomPureP(a1, ctx)))) {
          if (al_truthy(xaO2TypedI64vecrefP(a2, ctx, mod))) {
            return xaCgR10FreeLoop(cons(head(tail(a2)), cons(nth(1n, tail(a2)), rem)), (steps - 1n), ctx, mod);
          } else {
            return xaCgR10FreeLoop(cons(a2, rem), (steps - 1n), ctx, mod);
          }
        } else {
          return null;
        }
      } else if ((al_truthy(xaCmodO2P(mod)) && al_equal(argc, 2n) && al_equal(hn, "bytes-u32-at"))) {
        return xaCgR10FreeLoop(cons(head(args), cons(nth(1n, args), rem)), (steps - 1n), ctx, mod);
      } else if (al_truthy(xaO2TypedPvecrefP(hn, args, argc, ctx, mod))) {
        return xaCgR10FreeLoop(cons(head(args), cons(nth(1n, args), rem)), (steps - 1n), ctx, mod);
      } else {
        return null;
      }
    }
  }
}

/** Test whether an expression compiles via linear `fx*` or zero-call typed-load ops without clobbering `r10`. */
export function xaCgR10FreeE2P(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    return xaCgR10FreeLoop([expr], 8n, ctx, mod);
  }
}

/** Evaluate an expression into rax, using zero-call direct-trap fixnum loading for `-O2` typed `i64-vec` indexing. */
export function xaCgExprFx(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaO2TypedI64vecrefP(expr, ctx, mod))) {
    return xaCgInlineI64vecrefFxOver(tail(expr), null, ctx, mod);
  } else {
    return xaCgExpr(expr, null, ctx, mod);
  }
}

/** Evaluate a two-argument expression pair into rdi (7) and rsi (6) for fixnum-only ops, eliding BigInt boxing on terminal typed `i64-vec` loads. */
export function xaCgPairArgsFx(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomInP(e2, ctx))) {
    if (al_truthy(xaAtomInP(e1, ctx))) {
      const __th_1 = mod;
      const __th_2 = xaEmitAtomInto(e1, 7n, ctx, __th_1);
      const __th_3 = xaEmitAtomInto(e2, 6n, ctx, __th_2);
      return cons(ctx, __th_3);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExprFx(e1, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const __th_1 = xaEmit(tail(r1), movRr(7n, 0n));
      const __th_2 = xaEmitAtomInto(e2, 6n, ctx1, __th_1);
      return cons(ctx1, __th_2);
    }
  } else if ((al_truthy(xaAtomInP(e1, ctx)) && al_truthy(xaCgAtomPureP(e1, ctx)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r2 = xaCgExprFx(e2, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r2);
    const __th_1 = xaEmit(tail(r2), movRr(6n, 0n));
    const __th_2 = xaEmitAtomInto(e1, 7n, ctx1, __th_1);
    return cons(ctx1, __th_2);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlot(ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(e1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExprFx(e2, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, r2);
    return cons(ctx3, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRm(7n, 5n, xaSlotOff(s0))));
  }
}

/** Evaluate a two-argument pair into rax (0) and rsi (6) for binary fixnum ALU ops, eliding BigInt boxing on terminal typed `i64-vec` loads. */
export function xaCgPairArgsAluFx(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomInP(e2, ctx))) {
    if (al_truthy(xaAtomInP(e1, ctx))) {
      const __th_1 = mod;
      const __th_2 = xaEmitAtomInto(e1, 0n, ctx, __th_1);
      const __th_3 = xaEmitAtomInto(e2, 6n, ctx, __th_2);
      return cons(ctx, __th_3);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExprFx(e1, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmitAtomInto(e2, 6n, ctx1, tail(r1));
      return cons(ctx1, m1);
    }
  } else if ((al_truthy(xaAtomInP(e1, ctx)) && al_truthy(xaCgAtomPureP(e1, ctx)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r2 = xaCgExprFx(e2, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r2);
    const __th_1 = xaEmit(tail(r2), movRr(6n, 0n));
    const __th_2 = xaEmitAtomInto(e1, 0n, ctx1, __th_1);
    return cons(ctx1, __th_2);
  } else if ((al_truthy(xaCmodO2P(mod)) &&
    (xaFnctxXfcleaf(ctx) === null) &&
    (xaEnvUsesRegP(xaFnctxXfcenv(ctx), 10n) === null) &&
    al_truthy((
      al_truthy(xaO2TypedI64vecrefP(e2, ctx, mod))
        ? xaCgR10FreeLoop([head(tail(e2)), nth(1n, tail(e2))], 8n, ctx, mod)
        : xaCgR10FreeE2P(e2, ctx, mod)
    )))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(10n, 0n));
    const r2 = xaCgExprFx(e2, ctx1, m1);
    const ctx2 = xaCtxRestoreCar(saved, r2);
    return cons(ctx2, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRr(0n, 10n)));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlot(ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(e1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExprFx(e2, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, r2);
    return cons(ctx3, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRm(0n, 5n, xaSlotOff(s0))));
  }
}

/** Evaluate a two-argument pair directly into rax (0) and rsi (6) for binary ALU operations without mov-rr 0 7 trampolines. */
export function xaCgPairArgsAlu(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomInP(e2, ctx))) {
    if (al_truthy(xaAtomInP(e1, ctx))) {
      const __th_1 = mod;
      const __th_2 = xaEmitAtomInto(e1, 0n, ctx, __th_1);
      const __th_3 = xaEmitAtomInto(e2, 6n, ctx, __th_2);
      return cons(ctx, __th_3);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(e1, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmitAtomInto(e2, 6n, ctx1, tail(r1));
      return cons(ctx1, m1);
    }
  } else if ((al_truthy(xaAtomInP(e1, ctx)) && al_truthy(xaCgAtomPureP(e1, ctx)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r2 = xaCgExpr(e2, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r2);
    const __th_1 = xaEmit(tail(r2), movRr(6n, 0n));
    const __th_2 = xaEmitAtomInto(e1, 0n, ctx1, __th_1);
    return cons(ctx1, __th_2);
  } else if ((al_truthy(xaCmodO2P(mod)) &&
    (xaFnctxXfcleaf(ctx) === null) &&
    (xaEnvUsesRegP(xaFnctxXfcenv(ctx), 10n) === null) &&
    al_truthy(xaCgR10FreeE2P(e2, ctx, mod)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(10n, 0n));
    const r2 = xaCgExpr(e2, null, ctx1, m1);
    const ctx2 = xaCtxRestoreCar(saved, r2);
    return cons(ctx2, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRr(0n, 10n)));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlot(ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(e1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExpr(e2, null, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, r2);
    return cons(ctx3, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRm(0n, 5n, xaSlotOff(s0))));
  }
}

/** Fast path for evaluating a binary argument pair into rdi/rsi when the second operand is atomic. */
export function xaCgPairArgsAtom(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(e1))) {
    return xaCgPairArgsBothatom(e1, e2, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const __th_1 = xaEmit(tail(r1), movRr(7n, 0n));
    const __th_2 = xaEmitAtomInto(e2, 6n, ctx1, __th_1);
    return cons(ctx1, __th_2);
  }
}

/** Fast path that loads two atomic operands directly into rdi and rsi without temporaries. */
export function xaCgPairArgsBothatom(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaEmitAtomInto(e1, 7n, ctx, __th_1);
  const __th_3 = xaEmitAtomInto(e2, 6n, ctx, __th_2);
  return cons(ctx, __th_3);
}

/** Read the current lexical `with-arena` nesting depth tracked in the fixnum/type environment. */
export function xaCgArenaDepth(ctx: unknown): unknown {
  const d = xaLexLookup("__xa_arena_depth", xaFnctxXfcfix(ctx));
  if (numberp(d)) {
    return d;
  } else {
    return 0n;
  }
}

/** Record or clear FBIP unique-ownership metadata (tagged with arena depth) for a newly bound variable. */
export function xaUqFixExtend(vn: unknown, rhs: unknown, adepth: unknown, fix: unknown): unknown {
  const k = ("__u:" + vn);
  if (al_truthy(xaUqWrapP(rhs))) {
    return cons(cons(k, cons(head(tail(rhs)), adepth)), fix);
  } else if ((xaLexLookup(k, fix) === null)) {
    return fix;
  } else {
    return cons(cons(k, null), fix);
  }
}

/** Invalidate any outer FBIP unique-ownership entry when a variable name is shadowed. */
export function xaUqShadowFix1(vn: unknown, fix: unknown): unknown {
  const k = ("__u:" + vn);
  if ((xaLexLookup(k, fix) === null)) {
    return fix;
  } else {
    return cons(cons(k, null), fix);
  }
}

/** Invalidate outer FBIP unique-ownership entries for a list of newly bound parameter or pattern names. */
export function xaUqShadowFixVars(vars: unknown, fix: unknown): unknown {
  if ((vars === null)) {
    return fix;
  } else {
    return xaUqShadowFixVars(tail(vars), xaUqShadowFix1(String(head(vars)), fix));
  }
}

/** Return the FBIP container kind of a uniquely owned immutable local variable if it belongs to the current arena depth. */
export function xaCgUniqueBase(expr: unknown, ctx: unknown): unknown {
  if ((symbolp(expr) === null)) {
    return null;
  } else {
    const vn = String(expr);
    if (((!(xaAvlGet(vn, xaFnctxXfcmut(ctx)) === null)) ||
      (!(xaAvlGet(vn, xaFnctxXfcboxed(ctx)) === null)))) {
      return null;
    } else {
      const ent = xaLexLookup(("__u:" + vn), xaFnctxXfcfix(ctx));
      if ((pairp(ent) && al_equal(tail(ent), xaCgArenaDepth(ctx)))) {
        return head(ent);
      } else {
        return null;
      }
    }
  }
}

/** Identify builtins that always allocate a fresh unique container (vec, map, or typed numeric vec) eligible for FBIP reuse. */
export function xaCgFreshProdBase(hn: unknown, argc: unknown): unknown {
  if (al_equal(hn, "vec")) {
    return "vec";
  } else if (((al_equal(hn, "make-map") || al_equal(hn, "map")) && al_equal(argc, 0n))) {
    return "map";
  } else if (((al_equal(argc, 2n) && al_equal(hn, "i64-vec-make")) ||
    (al_equal(argc, 1n) && al_equal(hn, "i64-vec-from-list")))) {
    return "i64-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "f64-vec-from-list")) ||
    (al_equal(argc, 2n) &&
      (al_equal(hn, "f64-vec-add") || al_equal(hn, "f64-vec-mul") || al_equal(hn, "f64-vec-scale"))))) {
    return "f64-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "f32-vec-from-list")) ||
    (al_equal(argc, 2n) &&
      (al_equal(hn, "f32-vec-make") || al_equal(hn, "f32-vec-add") || al_equal(hn, "f32-vec-scale"))))) {
    return "f32-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "i32-vec-from-list")) ||
    (al_equal(argc, 2n) && (al_equal(hn, "i32-vec-make") || al_equal(hn, "i32-vec-add"))))) {
    return "i32-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "u8-vec-from-list")) ||
    (al_equal(argc, 2n) && al_equal(hn, "u8-vec-make")))) {
    return "u8-vec";
  } else {
    return null;
  }
}

/** Return the target container argument index for functional update builtins that preserve uniqueness along update chains. */
export function xaCgChainUpdIdx(hn: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 3n) && al_equal(hn, "f64-vec-axpy"))) {
    return 2n;
  } else if ((al_equal(argc, 3n) &&
    (al_equal(hn, "put") ||
      al_equal(hn, "vec-set") ||
      al_equal(hn, "i64-vec-set") ||
      al_equal(hn, "f64-vec-set") ||
      al_equal(hn, "f32-vec-set") ||
      al_equal(hn, "i32-vec-set") ||
      al_equal(hn, "u8-vec-set") ||
      al_equal(hn, "map-put")))) {
    return 0n;
  } else {
    return -1n;
  }
}

/** Infer whether an expression yields a uniquely owned container (via local ownership, unique-returning callees, or fresh/chained ops). */
export function xaCgUniqueExprBase(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (symbolp(expr)) {
    return xaCgUniqueBase(expr, ctx);
  } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = String(head(expr));
    const args = tail(expr);
    if (al_equal(hn, "__xa_uniq")) {
      if (pairp(tail(args))) {
        return xaCgUniqueExprBase(nth(1n, args), ctx, mod);
      } else {
        return null;
      }
    } else if ((!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) === null))) {
      return null;
    } else {
      const uhit = xaUqUtblGet(hn, xaCmodUtbl(mod));
      if ((!(uhit === null))) {
        if (((tail(uhit) === null) || (tail(tail(uhit)) === null))) {
          return null;
        } else {
          return tail(tail(uhit));
        }
      } else if (al_truthy(xaSbHasP(hn, xaCmodXcmfuns(mod)))) {
        return null;
      } else {
        const argc = xaListLen(args);
        const fp = xaCgFreshProdBase(hn, argc);
        if ((!(fp === null))) {
          return fp;
        } else {
          const ui = xaCgChainUpdIdx(hn, argc);
          if ((ui >= 0n)) {
            return xaCgUniqueExprBase(nth(ui, args), ctx, mod);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Map a uniquely owned container kind to its in-place FBIP runtime update entry point. */
export function xaCgFbipPutLbl(ubase: unknown): unknown {
  if (al_equal(ubase, "map")) {
    return "rt_fbip_map_put";
  } else if (al_equal(ubase, "i64-vec")) {
    return "rt_fbip_i64_vec_set";
  } else if (al_equal(ubase, "f64-vec")) {
    return "rt_fbip_f64_vec_set";
  } else if (al_equal(ubase, "f32-vec")) {
    return "rt_fbip_f32_vec_set";
  } else if (al_equal(ubase, "i32-vec")) {
    return "rt_fbip_i32_vec_set";
  } else if (al_equal(ubase, "u8-vec")) {
    return "rt_fbip_u8_vec_set";
  } else if (al_equal(ubase, "vec")) {
    return "rt_fbip_vec_set";
  } else {
    return null;
  }
}

/** Select an in-place FBIP runtime entry point for 3-argument vector/map update builtins when the target is provably unique. */
export function xaCgFbip3argLbl(hname: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(hname, "f64-vec-axpy")) {
    if ((!(xaCgUniqueExprBase(nth(2n, args), ctx, mod) === null))) {
      return "rt_fbip_f64_vec_axpy";
    } else {
      return null;
    }
  } else if (((al_equal(hname, "vec-set") ||
      al_equal(hname, "i64-vec-set") ||
      al_equal(hname, "f64-vec-set") ||
      al_equal(hname, "f32-vec-set") ||
      al_equal(hname, "i32-vec-set") ||
      al_equal(hname, "u8-vec-set") ||
      al_equal(hname, "map-put")) &&
    (!(xaCgUniqueExprBase(head(args), ctx, mod) === null)))) {
    if (al_equal(hname, "vec-set")) {
      return "rt_fbip_vec_set";
    } else if (al_equal(hname, "i64-vec-set")) {
      return "rt_fbip_i64_vec_set";
    } else if (al_equal(hname, "f64-vec-set")) {
      return "rt_fbip_f64_vec_set";
    } else if (al_equal(hname, "f32-vec-set")) {
      return "rt_fbip_f32_vec_set";
    } else if (al_equal(hname, "i32-vec-set")) {
      return "rt_fbip_i32_vec_set";
    } else if (al_equal(hname, "u8-vec-set")) {
      return "rt_fbip_u8_vec_set";
    } else {
      return "rt_fbip_map_put";
    }
  } else {
    return null;
  }
}

/** Return the final expression in a sequence of forms to inspect a `with-arena` body's result shape. */
export function xaArenaLastForm(forms: unknown): unknown {
  if (((forms === null) || (pairp(forms) === null))) {
    return null;
  } else if ((tail(forms) === null)) {
    return head(forms);
  } else {
    return xaArenaLastForm(tail(forms));
  }
}

/** Join two multi-value exit classifications (`single`, `mv`, `dyn`) across control-flow branches. */
export function xaArenaMvJoin(cur: unknown, prev: unknown): unknown {
  if ((prev === null)) {
    return cur;
  } else if (al_eq(cur, prev)) {
    return cur;
  } else {
    return sym("dyn");
  }
}

/** Iteratively classify whether a `with-arena` body exits with a single value, multiple values, or dynamically unknown arity. */
export function xaArenaMvKindLoop(stk: unknown, kind: unknown): unknown {
  if (al_eq(kind, sym("dyn"))) {
    return sym("dyn");
  } else if ((stk === null)) {
    if ((kind === null)) {
      return sym("single");
    } else {
      return kind;
    }
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaArenaMvKindLoop(rem, xaArenaMvJoin(sym("single"), kind));
    } else if ((symbolp(head(e)) === null)) {
      return sym("dyn");
    } else {
      const hn = String(head(e));
      const eargs = tail(e);
      if (al_equal(hn, "values")) {
        const nv = xaListLen(eargs);
        return xaArenaMvKindLoop(rem, xaArenaMvJoin(((nv >= 2n) ? sym("mv") : sym("single")), kind));
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        if ((eargs === null)) {
          return xaArenaMvKindLoop(rem, xaArenaMvJoin(sym("single"), kind));
        } else {
          return xaArenaMvKindLoop(cons(xaArenaLastForm(eargs), rem), kind);
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        const body = (pairp(eargs) ? tail(eargs) : null);
        if ((body === null)) {
          return xaArenaMvKindLoop(rem, xaArenaMvJoin(sym("single"), kind));
        } else {
          return xaArenaMvKindLoop(cons(xaArenaLastForm(body), rem), kind);
        }
      } else if (al_equal(hn, "mv-let")) {
        const body = ((pairp(eargs) && pairp(tail(eargs))) ? tail(tail(eargs)) : null);
        if ((body === null)) {
          return xaArenaMvKindLoop(rem, xaArenaMvJoin(sym("single"), kind));
        } else {
          return xaArenaMvKindLoop(cons(xaArenaLastForm(body), rem), kind);
        }
      } else if (al_equal(hn, "__xa_uniq")) {
        const inner = (pairp(tail(eargs)) ? nth(1n, eargs) : null);
        return xaArenaMvKindLoop(cons(inner, rem), kind);
      } else if (al_equal(hn, "if")) {
        const thn = (pairp(tail(eargs)) ? nth(1n, eargs) : null);
        const els = (pairp(tail(tail(eargs))) ? nth(2n, eargs) : null);
        return xaArenaMvKindLoop(cons(thn, cons(els, rem)), kind);
      } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "lambda"))) {
        return xaArenaMvKindLoop(rem, xaArenaMvJoin(sym("single"), kind));
      } else {
        return sym("dyn");
      }
    }
  }
}

/** Decide whether a `with-arena` block can use single-value exit, multi-value exit, or a runtime MV check. */
export function xaArenaExitKind(args: unknown, intail: unknown): unknown {
  if (al_equal(intail, 3n)) {
    return sym("mv");
  } else if ((al_equal(intail, true) || al_equal(intail, 2n))) {
    if ((args === null)) {
      return sym("single");
    } else {
      return xaArenaMvKindLoop([xaArenaLastForm(args)], null);
    }
  } else {
    return sym("single");
  }
}

/** Compile `(with-arena ...)`: enter the arena, compile body at incremented depth, scrub dead roots, and evacuate results on exit. */
export function xaCgWithArena(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const subt = xaCatchSubTail(intail);
  const ekind = xaArenaExitKind(args, intail);
  const m0 = xaClearMvIf2(subt, xaEmit(mod, call("rt_arena_enter")));
  const actx = xaCtxWithFix(ctx, cons(cons("__xa_arena_depth", (xaCgArenaDepth(ctx) + 1n)), savedfix));
  const rb = xaCgSeq(args, subt, actx, m0);
  const ctx1 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), savedfix);
  const m1 = xaEmit(tail(rb), movRr(7n, 0n));
  const m2 = xaCgArenaClearRegs(xaFnctxXfcfreeregs(ctx1), xaCgArenaClearSlots(xaFnctxXfcslot(ctx1), xaFnctxXfcmaxslot(head(rb)), xaEmit(m1, movRi(0n, 7n))));
  const m3 = (al_eq(ekind, sym("mv")) ? xaEmit(m2, call("rt_arena_exit_mv")) : (al_eq(ekind, sym("single")) ? xaEmit(m2, movRi(11n, 0n), movGsr(224n, 11n), call("rt_arena_exit")) : (() => {
    const lsvp = xaCmodLabel(".Laesv_", m2);
    const lsv = head(lsvp);
    const ldnp = xaCmodLabel(".Laedn_", tail(lsvp));
    const ldn = head(ldnp);
    return xaEmit(
      tail(ldnp),
      movRgs(11n, 224n),
      cmpRr(11n, 4n),
      jcc("ne", lsv),
      movRgs(11n, 216n),
      cmpRi(11n, 1n),
      jcc("le", lsv),
      call("rt_arena_exit_mv"),
      jmp(ldn),
      label(lsv),
      movRi(11n, 0n),
      movGsr(224n, 11n),
      call("rt_arena_exit"),
      label(ldn)
    );
  })()));
  return xaCgCatchFinish(intail, ctx1, m3);
}

/** Zero dead frame slots with nil (7) before `rt_arena_exit` so stale pointers into the dying arena are not scanned by GC. */
export function xaCgArenaClearSlots(s: unknown, mx: unknown, mod: unknown): unknown {
  if ((s >= mx)) {
    return mod;
  } else {
    return xaCgArenaClearSlots((s + 1n), mx, xaEmit(mod, movMr(5n, xaSlotOff(s), 0n)));
  }
}

/** Scrub free callee-saved registers with nil (7) before `rt_arena_exit` to prevent stale arena references during evacuation. */
export function xaCgArenaClearRegs(regs: unknown, mod: unknown): unknown {
  if ((regs === null)) {
    return mod;
  } else {
    return xaCgArenaClearRegs(tail(regs), xaEmit(mod, movRi(head(regs), 7n)));
  }
}

/** Main expression codegen dispatcher handling literals, variables, special forms, purity rejections, and function/builtin calls. */
export function xaCgExpr(expr: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0n, 7n))));
  } else if (numberp(expr)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaCgInt(expr, xaClearMvIf2(intail, mod))));
  } else if (stringp(expr)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaCgStr(expr, xaClearMvIf2(intail, mod))));
  } else if (symbolp(expr)) {
    return xaCgVar(String(expr), intail, ctx, mod);
  } else if ((pairp(expr) === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0n, 7n))));
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaCgIndirectCall(hd, args, intail, ctx, mod);
    } else {
      const hname = String(hd);
      if (al_equal(hname, "__xa_contract_fail")) {
        return xaCgVariadicBuiltin("rt_b_error", args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_contract_nonnegative")) {
        return xaCgBuiltin(">=", xaBuiltinInfo(">="), args, intail, ctx, mod);
      } else if (al_equal(hname, "quote")) {
        return xaCgQuote(head(args), intail, ctx, mod);
      } else if (al_equal(hname, "__xa_vec_lit")) {
        return xaCgQuote(expr, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_f64_struct")) {
        return xaCgRawF64Struct(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_f64_ref")) {
        return xaCgRawF64Ref(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_i64_struct")) {
        return xaCgRawI64Struct(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_i64_ref")) {
        return xaCgRawI64Ref(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_plain_vec_p")) {
        return xaCgPlainVecP(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_f64_struct_p")) {
        return xaCgRawStructP(120n, args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_raw_i64_struct_p")) {
        return xaCgRawStructP(152n, args, intail, ctx, mod);
      } else if (al_equal(hname, "if")) {
        return xaCgIf(args, intail, ctx, mod);
      } else if (al_equal(hname, "let")) {
        return xaCgLet(args, intail, ctx, mod);
      } else if (al_equal(hname, "let*")) {
        return xaCgLetstar(args, intail, ctx, mod);
      } else if (al_equal(hname, "values")) {
        return xaCgValues(args, intail, ctx, mod);
      } else if (al_equal(hname, "mv-let")) {
        return xaCgMvlet(args, intail, ctx, mod);
      } else if (al_equal(hname, "case")) {
        return xaCgCase(args, intail, ctx, mod);
      } else if (al_equal(hname, "progn")) {
        return xaCgSeq(args, intail, ctx, mod);
      } else if (al_equal(hname, "with-arena")) {
        return xaCgWithArena(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_uniq")) {
        return xaCgExpr((pairp(tail(args)) ? nth(1n, args) : null), intail, ctx, mod);
      } else if (al_equal(hname, "and")) {
        return xaCgAnd(args, intail, ctx, mod);
      } else if (al_equal(hname, "or")) {
        return xaCgOr(args, intail, ctx, mod);
      } else if (al_equal(hname, "cond")) {
        return xaCgCond(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_setq")) {
        return xaCgSetq(args, intail, ctx, mod);
      } else if (al_equal(hname, "__xa_while")) {
        return xaCgWhile(args, intail, ctx, mod);
      } else if (al_equal(hname, "setq")) {
        throw new Error("Pure error: Alien is strictly pure; setq is not supported");
      } else if (al_equal(hname, "while")) {
        throw new Error("Pure error: Alien is strictly pure; while is not supported");
      } else if (al_equal(hname, "catch-return")) {
        return xaCgCatch(args, intail, ctx, mod);
      } else if (al_equal(hname, "return-val")) {
        return xaCgReturnval(args, ctx, mod);
      } else if (al_equal(hname, "lambda")) {
        return xaCgLambda(args, intail, ctx, mod);
      } else if (al_equal(hname, "defvar")) {
        throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
      } else {
        return xaCgCall(hname, args, intail, ctx, mod);
      }
    }
  }
}

/** Compile an implicit `progn` sequence, discarding intermediate values and forwarding tail mode only to the last form. */
export function xaCgSeq(forms: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((forms === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 7n))));
  } else if ((tail(forms) === null)) {
    return xaCgExpr(head(forms), intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(head(forms), null, ctx, mod);
    const ctx2 = xaCtxRestoreCar(saved, r1);
    return xaCgSeq(tail(forms), intail, ctx2, tail(r1));
  }
}

/** Entry point for compiling `(if test then [else])`, supplying `nil` when the else branch is omitted. */
export function xaCgIf(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const tst = head(args);
  const thn = nth(1n, args);
  const haselse = al_bool((al_bool((tail(tail(args)) === null)) === null));
  if (al_truthy(haselse)) {
    return xaCgIfFull(tst, thn, nth(2n, args), intail, ctx, mod);
  } else {
    return xaCgIfFull(tst, thn, null, intail, ctx, mod);
  }
}

/** Dispatch `(if ...)` to branchless CMOV selection when both arms are atomic, or to full conditional branching otherwise. */
export function xaCgIfFull(tst: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaAtomInP(thn, ctx)) && al_truthy(xaAtomInP(els, ctx)))) {
    return xaCgIfAtomTry(tst, thn, els, intail, ctx, mod);
  } else {
    return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
  }
}

/** Return a copy of the function context with an updated flow-sensitive type/BCE fact table. */
export function xaCtxWithFix(ctx: unknown, fix: unknown): unknown {
  return xaFnctxUpd(ctx, _fix, fix);
}

/** Map a single-argument type-predicate builtin name to the narrowed runtime type tag it proves on the true branch. */
export function xaNarrowPredType(hn: unknown): unknown {
  if (al_equal(hn, "pairp")) {
    return "pair";
  } else if (al_equal(hn, "vecp")) {
    return "vec";
  } else if (al_equal(hn, "stringp")) {
    return "str";
  } else if (al_equal(hn, "mapp")) {
    return "map";
  } else if (al_equal(hn, "slicep")) {
    return "slice";
  } else if (al_equal(hn, "i64-vecp")) {
    return "i64-vec";
  } else if (al_equal(hn, "f32-vecp")) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vecp")) {
    return "i32-vec";
  } else if (al_equal(hn, "u8-vecp")) {
    return "u8-vec";
  } else if (al_equal(hn, "f64p")) {
    return "f64";
  } else if (al_equal(hn, "f64-vecp")) {
    return "f64-vec";
  } else if (al_equal(hn, "symbolp")) {
    return "sym";
  } else {
    return null;
  }
}

/** Build a shadowing-safe identity stamp `(loc shadow-depth)` for an immutable local variable used in bounds-check elimination. */
export function xaBceVarStamp(vname: unknown, ctx: unknown): unknown {
  const loc = xaLexLookup(vname, xaFnctxXfcenv(ctx));
  if (((loc === null) ||
    (!(xaAvlGet(vname, xaFnctxXfcmut(ctx)) === null)) ||
    (!(xaAvlGet(vname, xaFnctxXfcboxed(ctx)) === null)))) {
    return null;
  } else {
    return [loc, xaEnvCountName(vname, xaFnctxXfcenv(ctx), 0n)];
  }
}

/** Verify that a recorded BCE variable stamp still refers to the exact same unshadowed lexical binding. */
export function xaBceStampOkP(vname: unknown, stamp: unknown, ctx: unknown): unknown {
  if ((stamp === null)) {
    return null;
  } else {
    const cur = xaBceVarStamp(vname, ctx);
    return (
      (!(cur === null))
        ? (al_truthy(xaLocEqP(head(cur), head(stamp))) ? al_equal(nth(1n, cur), nth(1n, stamp)) : null)
        : null
    );
  }
}

/** Recognize length-query builtins (`len`, `vec-len`, `string-length`, typed-vec/slice len) usable in BCE facts. */
export function xaBceLenBuiltinP(hn: unknown): unknown {
  return (
    al_equal(hn, "len") ||
    (
      al_equal(hn, "string-length") ||
      (
        al_equal(hn, "vec-len") ||
        (
          al_equal(hn, "i64-vec-len") ||
          (
            al_equal(hn, "f64-vec-len") ||
            (
              al_equal(hn, "f32-vec-len") ||
              (al_equal(hn, "i32-vec-len") || (al_equal(hn, "u8-vec-len") || al_equal(hn, "slice-len")))
            )
          )
        )
      )
    )
  );
}

/** Extract the target container variable name from an unshadowed unary length call `(len v)` for BCE tracking. */
export function xaBceLenArg(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)) && pairp(tail(expr)) && (tail(tail(expr)) === null))) {
    const hn = String(head(expr));
    if ((al_truthy(xaBceLenBuiltinP(hn)) &&
      al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
      symbolp(nth(1n, expr)))) {
      return String(nth(1n, expr));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Record a flow-sensitive BCE fact proving a local variable is a non-negative integer (`>= 0`). */
export function xaBceAddGe0(vname: unknown, fix: unknown, ctx: unknown): unknown {
  const st = xaBceVarStamp(vname, ctx);
  if ((st === null)) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_ge0"), vname), st), fix);
  }
}

/** Record a BCE fact proving index variable `i < (len v)` for a stamped pair of immutable locals. */
export function xaBceAddLtlen(iname: unknown, vname: unknown, fix: unknown, ctx: unknown): unknown {
  const ist = xaBceVarStamp(iname, ctx);
  const vst = xaBceVarStamp(vname, ctx);
  if (((ist === null) || (vst === null))) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_ltlen"), cons(iname, vname)), cons(ist, vst)), fix);
  }
}

/** Record a relational BCE fact proving `i < n` between two stamped immutable locals. */
export function xaBceAddLtvar(iname: unknown, nname: unknown, fix: unknown, ctx: unknown): unknown {
  const ist = xaBceVarStamp(iname, ctx);
  const nst = xaBceVarStamp(nname, ctx);
  if (((ist === null) || (nst === null))) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_ltvar"), cons(iname, nname)), cons(ist, nst)), fix);
  }
}

/** Compare two BCE variable stamps for identical lexical location and shadowing depth. */
export function xaBceStampEqP(s1: unknown, s2: unknown): unknown {
  return (
    (!(s1 === null))
      ? (
        (!(s2 === null))
          ? (al_truthy(xaLocEqP(head(s1), head(s2))) ? al_equal(nth(1n, s1), nth(1n, s2)) : null)
          : null
      )
      : null
  );
}

/** Record a constant lower bound on a container's length (`len v >= k`), keeping the strongest known bound. */
export function xaBceAddMinlen(vname: unknown, k: unknown, fix: unknown, ctx: unknown): unknown {
  if (((numberp(k) === null) || (k < 1n) || (k > 1000000n))) {
    return fix;
  } else {
    const vst = xaBceVarStamp(vname, ctx);
    if ((vst === null)) {
      return fix;
    } else {
      const key = cons(sym("bce_minlen"), vname);
      const old = xaLexLookup(key, fix);
      const nk = (
        ((!(old === null)) && al_truthy(xaBceStampOkP(vname, head(old), ctx)) && (tail(old) > k))
          ? tail(old)
          : k
      );
      return cons(cons(key, cons(vst, nk)), fix);
    }
  }
}

/** Propagate a constant lower bound on variable `n` to all containers known to satisfy `n <= len v`. */
export function xaBceMinlenForNLoop(nname: unknown, k: unknown, scan: unknown, fix: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return fix;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if ((pairp(ek) &&
      (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
      al_equal(tail(ek), nname))) {
      const val = tail(ent);
      const vn = nth(1n, val);
      const nf = (
        (al_truthy(xaBceStampOkP(nname, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(vn, nth(2n, val), ctx)))
          ? xaBceAddMinlen(vn, k, fix, ctx)
          : fix
      );
      return xaBceMinlenForNLoop(nname, k, tail(scan), nf, ctx);
    } else {
      return xaBceMinlenForNLoop(nname, k, tail(scan), fix, ctx);
    }
  }
}

/** Record `n >= k` for a stamped variable and propagate resulting minimum-length facts to linked containers. */
export function xaBceAddGeconst(nname: unknown, k: unknown, fix: unknown, ctx: unknown): unknown {
  if (((numberp(k) === null) || (k < 1n) || (k > 1000000n))) {
    return fix;
  } else {
    const nst = xaBceVarStamp(nname, ctx);
    if ((nst === null)) {
      return fix;
    } else {
      const key = cons(sym("bce_geconst"), nname);
      const old = xaLexLookup(key, fix);
      const nk = (
        ((!(old === null)) && al_truthy(xaBceStampOkP(nname, head(old), ctx)) && (tail(old) > k))
          ? tail(old)
          : k
      );
      const f1 = cons(cons(key, cons(nst, nk)), fix);
      return xaBceMinlenForNLoop(nname, nk, f1, f1, ctx);
    }
  }
}

/** Apply any existing `n >= k` fact to derive a minimum-length bound when linking `n` to a container's length. */
export function xaBceApplyNGeconst(nname: unknown, nst: unknown, vname: unknown, fix: unknown, ctx: unknown): unknown {
  const gc = xaLexLookup(cons(sym("bce_geconst"), nname), fix);
  if (((!(gc === null)) && al_truthy(xaBceStampEqP(head(gc), nst)))) {
    return xaBceAddMinlen(vname, tail(gc), fix, ctx);
  } else {
    return fix;
  }
}

/** Record a `bce_leneq` or `bce_lelen` link relating a variable to a container's length and propagate constant bounds. */
export function xaBceAddLePair(tag: unknown, nname: unknown, vname: unknown, nst: unknown, fix: unknown, ctx: unknown): unknown {
  const vst = xaBceVarStamp(vname, ctx);
  if (((nst === null) || (vst === null))) {
    return fix;
  } else {
    const f1 = cons(cons(cons(tag, nname), [nst, vname, vst]), fix);
    return xaBceApplyNGeconst(nname, nst, vname, f1, ctx);
  }
}

/** Record that a local variable equals `(len v)` for BCE bound propagation. */
export function xaBceAddLeneq(nname: unknown, vname: unknown, nst: unknown, fix: unknown, ctx: unknown): unknown {
  return xaBceAddLePair(sym("bce_leneq"), nname, vname, nst, fix, ctx);
}

/** Record that a local variable is bounded above by `(len v)` for BCE bound propagation. */
export function xaBceAddLelen(nname: unknown, vname: unknown, nst: unknown, fix: unknown, ctx: unknown): unknown {
  return xaBceAddLePair(sym("bce_lelen"), nname, vname, nst, fix, ctx);
}

/** Record a constant upper bound `i < k` for a stamped local variable to prove fixnum range safety. */
export function xaBceAddLtconst(iname: unknown, k: unknown, fix: unknown, ctx: unknown): unknown {
  if (((numberp(k) === null) || (k < 1n) || (k > 1000000n))) {
    return fix;
  } else {
    const ist = xaBceVarStamp(iname, ctx);
    if ((ist === null)) {
      return fix;
    } else {
      return cons(cons(cons(sym("bce_ltconst"), iname), cons(ist, k)), fix);
    }
  }
}

/** Transitively copy `src <= len v` facts to `dst` when a branch proves `dst <= src`. */
export function xaBceCopyLelenLoop(dst: unknown, dstst: unknown, src: unknown, scan: unknown, fix: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return fix;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if ((pairp(ek) &&
      (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
      al_equal(tail(ek), src))) {
      const val = tail(ent);
      const vn = nth(1n, val);
      const nf = (
        (al_truthy(xaBceStampOkP(src, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(vn, nth(2n, val), ctx)))
          ? xaBceAddLelen(dst, vn, dstst, fix, ctx)
          : fix
      );
      return xaBceCopyLelenLoop(dst, dstst, src, tail(scan), nf, ctx);
    } else {
      return xaBceCopyLelenLoop(dst, dstst, src, tail(scan), fix, ctx);
    }
  }
}

/** Match an index-plus-small-offset expression `(+ i k)` or `(fx+ i k)` (`1 <= k <= 16`) for offset-BCE proofs. */
export function xaBceOffPlusK(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)) && al_equal(xaListLen(tail(expr)), 2n))) {
    const hn = String(head(expr));
    if (((al_equal(hn, "fx+") || al_equal(hn, "+")) && al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
      const a0 = nth(1n, expr);
      const a1 = nth(2n, expr);
      const isfx = al_equal(hn, "fx+");
      if ((symbolp(a0) && numberp(a1) && (a1 >= 1n) && (a1 <= 16n))) {
        return [isfx, String(a0), a1];
      } else if ((numberp(a0) && (a0 >= 1n) && (a0 <= 16n) && symbolp(a1))) {
        return [isfx, String(a1), a0];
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

/** Record an offset BCE fact proving `i + k < len v` for loop unrolling and adjacent-element accesses. */
export function xaBceAddOffltlen(iname: unknown, vname: unknown, k: unknown, isfx: unknown, fix: unknown, ctx: unknown): unknown {
  const ist = xaBceVarStamp(iname, ctx);
  const vst = xaBceVarStamp(vname, ctx);
  if (((ist === null) || (vst === null))) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_offltlen"), [iname, vname, k]), [ist, vst, isfx]), fix);
  }
}

/** Record a relational offset BCE fact proving `i + k < n`. */
export function xaBceAddOffltvar(iname: unknown, nname: unknown, k: unknown, isfx: unknown, fix: unknown, ctx: unknown): unknown {
  const ist = xaBceVarStamp(iname, ctx);
  const nst = xaBceVarStamp(nname, ctx);
  if (((ist === null) || (nst === null))) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_offltvar"), [iname, nname, k]), [ist, nst, isfx]), fix);
  }
}

/** Match `(- (len v) k)` or `(- n k)` on the RHS of a comparison so `<` / `<=` still proves in-bounds access. */
export function xaBceRhsLenMinusK(expr: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)) && al_equal(xaListLen(tail(expr)), 2n))) {
    const hn = String(head(expr));
    if (((al_equal(hn, "fx-") || al_equal(hn, "-")) && al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
      const a0 = nth(1n, expr);
      const k = nth(2n, expr);
      if ((numberp(k) && (k >= 1n) && (k <= 1000000n))) {
        const lv = xaBceLenArg(a0, ctx, mod);
        if ((!(lv === null))) {
          return cons(sym("len"), lv);
        } else if ((symbolp(a0) && al_truthy(xaBceGe0P(String(a0), fix, ctx)))) {
          return cons(sym("var"), String(a0));
        } else {
          return null;
        }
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

/** Normalize a comparison builtin and branch polarity (true/false) into a canonical relational operator (`lt`/`le`/`gt`/`ge`/`eq`). */
export function xaBceCmpOp(hn: unknown, wt: unknown): unknown {
  if ((al_equal(hn, "fx<") || al_equal(hn, "<"))) {
    if (al_truthy(wt)) {
      return sym("lt");
    } else {
      return sym("ge");
    }
  } else if ((al_equal(hn, "fx<=") || al_equal(hn, "<="))) {
    if (al_truthy(wt)) {
      return sym("le");
    } else {
      return sym("gt");
    }
  } else if ((al_equal(hn, "fx>") || al_equal(hn, ">"))) {
    if (al_truthy(wt)) {
      return sym("gt");
    } else {
      return sym("le");
    }
  } else if ((al_equal(hn, "fx>=") || al_equal(hn, ">="))) {
    if (al_truthy(wt)) {
      return sym("ge");
    } else {
      return sym("lt");
    }
  } else if ((al_truthy(wt) && (al_equal(hn, "fx=") || al_equal(hn, "=")))) {
    return sym("eq");
  } else {
    return null;
  }
}

/** Harvest BCE facts (`>= 0`, `< len`, `< var`, `< const`, `i+k < len`, minlen) from a strict `<` condition. */
export function xaBceApplyLt(e1: unknown, e2: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && al_truthy(xaFixnumFits(e1)))) {
    if (((e1 >= -1n) && symbolp(e2))) {
      const f1 = xaBceAddGe0(String(e2), fix, ctx);
      if (((e1 >= 0n) && (e1 < 1000000n))) {
        return xaBceAddGeconst(String(e2), (e1 + 1n), f1, ctx);
      } else {
        return f1;
      }
    } else {
      const lv = ((e1 >= 0n) ? xaBceLenArg(e2, ctx, mod) : null);
      if ((lv === null)) {
        return fix;
      } else {
        return xaBceAddMinlen(lv, (e1 + 1n), fix, ctx);
      }
    }
  } else if (symbolp(e1)) {
    const inm = String(e1);
    const lv = xaBceLenArg(e2, ctx, mod);
    if ((!(lv === null))) {
      const ist = xaBceVarStamp(inm, ctx);
      return xaBceAddLelen(inm, lv, ist, xaBceAddLtlen(inm, lv, fix, ctx), ctx);
    } else if (symbolp(e2)) {
      return xaBceAddLtvar(inm, String(e2), fix, ctx);
    } else if ((numberp(e2) && (e2 >= 1n) && (e2 <= 1000000n))) {
      return xaBceAddLtconst(inm, e2, fix, ctx);
    } else {
      const mk = xaBceRhsLenMinusK(e2, fix, ctx, mod);
      if ((mk === null)) {
        return fix;
      } else if (al_eq(head(mk), sym("len"))) {
        const ist = xaBceVarStamp(inm, ctx);
        return xaBceAddLelen(inm, tail(mk), ist, xaBceAddLtlen(inm, tail(mk), fix, ctx), ctx);
      } else {
        return xaBceAddLtvar(inm, tail(mk), fix, ctx);
      }
    }
  } else {
    const okp = xaBceOffPlusK(e1, ctx, mod);
    if ((okp === null)) {
      return fix;
    } else {
      const isfx = nth(0n, okp);
      const inm = nth(1n, okp);
      const k = nth(2n, okp);
      const lv = xaBceLenArg(e2, ctx, mod);
      if ((!(lv === null))) {
        return xaBceAddOffltlen(inm, lv, k, isfx, fix, ctx);
      } else if (symbolp(e2)) {
        return xaBceAddOffltvar(inm, String(e2), k, isfx, fix, ctx);
      } else {
        return fix;
      }
    }
  }
}

/** Harvest BCE facts (`>= 0`, `<= len`, transitive `<=`, minlen, `< const`) from a non-strict `<=` condition. */
export function xaBceApplyLe(e1: unknown, e2: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && al_truthy(xaFixnumFits(e1)))) {
    if (((e1 >= 0n) && symbolp(e2))) {
      const f1 = xaBceAddGe0(String(e2), fix, ctx);
      if (((e1 >= 1n) && (e1 <= 1000000n))) {
        return xaBceAddGeconst(String(e2), e1, f1, ctx);
      } else {
        return f1;
      }
    } else {
      const lv = ((e1 >= 1n) ? xaBceLenArg(e2, ctx, mod) : null);
      if ((lv === null)) {
        return fix;
      } else {
        return xaBceAddMinlen(lv, e1, fix, ctx);
      }
    }
  } else if (symbolp(e1)) {
    const inm = String(e1);
    const lv = xaBceLenArg(e2, ctx, mod);
    if ((!(lv === null))) {
      return xaBceAddLelen(inm, lv, xaBceVarStamp(inm, ctx), fix, ctx);
    } else if (symbolp(e2)) {
      return xaBceCopyLelenLoop(inm, xaBceVarStamp(inm, ctx), String(e2), fix, fix, ctx);
    } else if ((numberp(e2) && (e2 >= 0n) && (e2 < 1000000n))) {
      return xaBceAddLtconst(inm, (e2 + 1n), fix, ctx);
    } else {
      const mk = xaBceRhsLenMinusK(e2, fix, ctx, mod);
      if ((mk === null)) {
        return fix;
      } else if (al_eq(head(mk), sym("len"))) {
        const ist = xaBceVarStamp(inm, ctx);
        return xaBceAddLelen(inm, tail(mk), ist, xaBceAddLtlen(inm, tail(mk), fix, ctx), ctx);
      } else {
        return xaBceAddLtvar(inm, tail(mk), fix, ctx);
      }
    }
  } else {
    return fix;
  }
}

/** Harvest non-negativity, constant lower bounds, and `n == len v` facts from an equality guard. */
export function xaBceApplyEq(e1: unknown, e2: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((symbolp(e1) && numberp(e2) && (e2 >= 0n) && al_truthy(xaFixnumFits(e2)))) {
    const f1 = xaBceAddGe0(String(e1), fix, ctx);
    if (((e2 >= 1n) && (e2 <= 1000000n))) {
      return xaBceAddGeconst(String(e1), e2, f1, ctx);
    } else {
      return f1;
    }
  } else if ((symbolp(e2) && numberp(e1) && (e1 >= 0n) && al_truthy(xaFixnumFits(e1)))) {
    const f1 = xaBceAddGe0(String(e2), fix, ctx);
    if (((e1 >= 1n) && (e1 <= 1000000n))) {
      return xaBceAddGeconst(String(e2), e1, f1, ctx);
    } else {
      return f1;
    }
  } else {
    const lv2 = (symbolp(e1) ? xaBceLenArg(e2, ctx, mod) : null);
    if ((!(lv2 === null))) {
      const nst = xaBceVarStamp(String(e1), ctx);
      return xaBceAddLeneq(String(e1), lv2, nst, xaBceAddGe0(String(e1), fix, ctx), ctx);
    } else {
      const lv1 = (symbolp(e2) ? xaBceLenArg(e1, ctx, mod) : null);
      if ((!(lv1 === null))) {
        const nst = xaBceVarStamp(String(e2), ctx);
        return xaBceAddLeneq(String(e2), lv1, nst, xaBceAddGe0(String(e2), fix, ctx), ctx);
      } else {
        return fix;
      }
    }
  }
}

/** Extract BCE bounds facts from an unshadowed binary comparison predicate under the given branch polarity. */
export function xaBceApplyCmp(hn: unknown, args: unknown, wt: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if (((!(al_equal(xaListLen(args), 2n))) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
    return fix;
  } else {
    const cop = xaBceCmpOp(hn, wt);
    if ((cop === null)) {
      return fix;
    } else {
      const e1 = head(args);
      const e2 = nth(1n, args);
      if (al_eq(cop, sym("lt"))) {
        return xaBceApplyLt(e1, e2, fix, ctx, mod);
      } else if (al_eq(cop, sym("gt"))) {
        return xaBceApplyLt(e2, e1, fix, ctx, mod);
      } else if (al_eq(cop, sym("le"))) {
        return xaBceApplyLe(e1, e2, fix, ctx, mod);
      } else if (al_eq(cop, sym("ge"))) {
        return xaBceApplyLe(e2, e1, fix, ctx, mod);
      } else {
        return xaBceApplyEq(e1, e2, fix, ctx, mod);
      }
    }
  }
}

/** Push a list of sub-conditions with a shared truth polarity onto the flow-narrowing worklist. */
export function xaBcePushList<A, B>(xs: readonly A[], wt: B, wl: XaCompExprPairList<A, B>): XaCompExprPairList<A, B> {
  if ((xs === null)) {
    return wl;
  } else {
    return xaBcePushList(tail(xs), wt, cons(cons(head(xs), wt), wl));
  }
}

/** Record a flow-sensitive fact proving an immutable unboxed local variable is non-nil (`!= 7`). */
export function xaBceAddNonnil(vname: unknown, fix: unknown, ctx: unknown): unknown {
  const st = xaBceVarStamp(vname, ctx);
  if ((st === null)) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_nonnil"), vname), st), fix);
  }
}

/** Check whether an expression is a stamped local variable currently proven non-nil (`!= 7`). */
export function xaBceNonnilP(expr: unknown, ctx: unknown): unknown {
  const fix = xaFnctxXfcfix(ctx);
  if (((symbolp(expr) === null) || (fix === null))) {
    return null;
  } else {
    const vn = String(expr);
    const st = xaLexLookup(cons(sym("bce_nonnil"), vn), fix);
    return ((!(st === null)) ? xaBceStampOkP(vn, st, ctx) : null);
  }
}

/** Record a flow-sensitive fact proving an immutable unboxed local variable is a boxed vector (tag 5, subtag 104). */
export function xaBceAddBvec(vname: unknown, fix: unknown, ctx: unknown): unknown {
  const st = xaBceVarStamp(vname, ctx);
  if ((st === null)) {
    return fix;
  } else {
    return cons(cons(cons(sym("bce_bvec"), vname), st), fix);
  }
}

/** Check whether an expression is a stamped local variable proven to be a boxed vector (subtag 104) under `-O2`. */
export function xaBceBvecP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (((xaCmodO2P(mod) === null) || (symbolp(expr) === null))) {
    return null;
  } else {
    const fix = xaFnctxXfcfix(ctx);
    if ((fix === null)) {
      return null;
    } else {
      const vn = String(expr);
      const st = xaLexLookup(cons(sym("bce_bvec"), vn), fix);
      return ((!(st === null)) ? xaBceStampOkP(vn, st, ctx) : null);
    }
  }
}

/** Check whether a builtin name is an unshadowed unary car/cdr accessor whose success on a non-nil value proves `pair`. */
export function xaNarrowCarcdrP(hn: unknown): unknown {
  return (
    al_equal(hn, "car") ||
    (
      al_equal(hn, "cdr") ||
      (
        al_equal(hn, "caar") ||
        (al_equal(hn, "cadr") || (al_equal(hn, "cdar") || al_equal(hn, "cddr")))
      )
    )
  );
}

/** Check whether a builtin name is a unary predicate/accessor whose argument evaluates unconditionally. */
export function xaNarrowUncondUnaryP(hn: unknown): unknown {
  return (
    al_equal(hn, "not") ||
    (
      al_equal(hn, "null") ||
      (
        al_equal(hn, "pairp") ||
        (
          al_equal(hn, "symbolp") ||
          (
            al_equal(hn, "numberp") ||
            (al_equal(hn, "stringp") || (al_equal(hn, "vecp") || al_equal(hn, "mapp")))
          )
        )
      )
    )
  );
}

/** Check whether a builtin name is a binary comparison/arithmetic op whose both operands evaluate unconditionally. */
export function xaNarrowUncondBinP(hn: unknown): unknown {
  return (
    al_equal(hn, "eq") ||
    (
      al_equal(hn, "equal") ||
      (
        al_equal(hn, "=") ||
        (
          al_equal(hn, "<") ||
          (
            al_equal(hn, ">") ||
            (
              al_equal(hn, "<=") ||
              (
                al_equal(hn, ">=") ||
                (
                  al_equal(hn, "fx=") ||
                  (
                    al_equal(hn, "fx<") ||
                    (
                      al_equal(hn, "fx>") ||
                      (
                        al_equal(hn, "fx<=") ||
                        (
                          al_equal(hn, "fx>=") ||
                          (
                            al_equal(hn, "+") ||
                            (
                              al_equal(hn, "-") ||
                              (al_equal(hn, "*") || (al_equal(hn, "fx+") || (al_equal(hn, "fx-") || al_equal(hn, "fx*"))))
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

/** Tail-recursively narrow non-nil locals to `pair` when a test unconditionally evaluates `(car/cdr v)` before branching. */
export function xaNarrowMustCarcdrLoop(wl: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return fix;
  } else {
    const e = head(wl);
    const rem = tail(wl);
    if (((pairp(e) === null) || (symbolp(head(e)) === null))) {
      return xaNarrowMustCarcdrLoop(rem, fix, ctx, mod);
    } else {
      const hn = String(head(e));
      const args = tail(e);
      if ((al_truthy(xaNarrowCarcdrP(hn)) &&
        pairp(args) &&
        (tail(args) === null) &&
        al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
        const a0 = head(args);
        const nfix = (
          (symbolp(a0) && al_truthy(xaBceNonnilP(a0, ctx)))
            ? (() => {
              const vn = String(a0);
              const cur = xaLexLookup(vn, fix);
              if (((cur === null) || al_equal(cur, 0n))) {
                return cons(cons(vn, "pair"), fix);
              } else {
                return fix;
              }
            })()
            : fix
        );
        return xaNarrowMustCarcdrLoop(cons(a0, rem), nfix, ctx, mod);
      } else if (((al_equal(hn, "and") || al_equal(hn, "or")) && pairp(args))) {
        return xaNarrowMustCarcdrLoop(cons(head(args), rem), fix, ctx, mod);
      } else if ((al_truthy(xaNarrowUncondUnaryP(hn)) &&
        pairp(args) &&
        (tail(args) === null) &&
        al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
        return xaNarrowMustCarcdrLoop(cons(head(args), rem), fix, ctx, mod);
      } else if ((al_truthy(xaNarrowUncondBinP(hn)) &&
        pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
        return xaNarrowMustCarcdrLoop(cons(head(args), cons(nth(1n, args), rem)), fix, ctx, mod);
      } else {
        return xaNarrowMustCarcdrLoop(rem, fix, ctx, mod);
      }
    }
  }
}

/** Worklist pass that decomposes `and`/`or`/`not`/`null`, type predicates, and comparisons to narrow types and BCE facts. */
export function xaNarrowFixLoop(wl: unknown, fix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return fix;
  } else {
    const item = head(wl);
    const rem = tail(wl);
    const e = (pairp(item) ? head(item) : item);
    const wt = (pairp(item) ? tail(item) : true);
    if ((al_truthy(wt) && symbolp(e) && (!(al_eq(e, true))) && (!(e === null)))) {
      const vn = String(e);
      const cur = xaLexLookup(vn, fix);
      const nfix = (((cur === null) || al_equal(cur, 0n)) ? xaBceAddNonnil(vn, fix, ctx) : fix);
      return xaNarrowFixLoop(rem, nfix, ctx, mod);
    } else if (((pairp(e) === null) || (symbolp(head(e)) === null))) {
      return xaNarrowFixLoop(rem, fix, ctx, mod);
    } else {
      const hn = String(head(e));
      const args = tail(e);
      if ((al_truthy(wt) && al_equal(hn, "and"))) {
        return xaNarrowFixLoop(xaBcePushList(reverse(args), true, rem), fix, ctx, mod);
      } else if (((wt === null) && al_equal(hn, "or"))) {
        return xaNarrowFixLoop(xaBcePushList(reverse(args), null, rem), fix, ctx, mod);
      } else if (((al_equal(hn, "not") || al_equal(hn, "null")) &&
        pairp(args) &&
        (tail(args) === null) &&
        al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))) {
        return xaNarrowFixLoop(cons(cons(head(args), al_bool((wt === null))), rem), fix, ctx, mod);
      } else {
        const nt = (
          (al_truthy(wt) &&
            pairp(args) &&
            (tail(args) === null) &&
            al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)))
            ? xaNarrowPredType(hn)
            : null
        );
        if (((!(nt === null)) && symbolp(head(args)))) {
          const vn = String(head(args));
          const nfix = (
            ((al_bool((xaLexLookup(vn, xaFnctxXfcenv(ctx)) === null)) === null) &&
              (xaAvlGet(vn, xaFnctxXfcmut(ctx)) === null) &&
              al_truthy((() => {
                const cur = xaLexLookup(vn, fix);
                return (al_bool((cur === null)) || al_equal(cur, 0n));
              })()))
              ? cons(cons(vn, nt), fix)
              : fix
          );
          return xaNarrowFixLoop(rem, nfix, ctx, mod);
        } else {
          return xaNarrowFixLoop(rem, xaBceApplyCmp(hn, args, wt, fix, ctx, mod), ctx, mod);
        }
      }
    }
  }
}

/** Derive a narrowed context carrying type and BCE facts implied when a branch test evaluates truthy. */
export function xaNarrowCtxForTest(tst: unknown, ctx: unknown, mod: unknown): unknown {
  const oldfix = xaFnctxXfcfix(ctx);
  const fix1 = xaNarrowFixLoop([cons(tst, true)], oldfix, ctx, mod);
  const newfix = ((pairp(tst) && (!(oldfix === null))) ? xaNarrowMustCarcdrLoop([tst], fix1, ctx, mod) : fix1);
  if (al_eq(newfix, oldfix)) {
    return ctx;
  } else {
    return xaCtxWithFix(ctx, newfix);
  }
}

/** Derive a narrowed context carrying BCE facts implied when a branch test evaluates falsy. */
export function xaNarrowCtxForFalse(tst: unknown, ctx: unknown, mod: unknown): unknown {
  const oldfix = xaFnctxXfcfix(ctx);
  const fix1 = xaNarrowFixLoop([cons(tst, null)], oldfix, ctx, mod);
  const newfix = ((pairp(tst) && (!(oldfix === null))) ? xaNarrowMustCarcdrLoop([tst], fix1, ctx, mod) : fix1);
  if (al_eq(newfix, oldfix)) {
    return ctx;
  } else {
    return xaCtxWithFix(ctx, newfix);
  }
}

/** Check whether a variable name appears among a list of `let` binding pairs (used to detect shadowing). */
export function xaBceNameInBndsP(nm: unknown, bnds: unknown): unknown {
  if ((bnds === null)) {
    return null;
  } else {
    const b = head(bnds);
    if ((pairp(b) && symbolp(head(b)) && al_equal(String(head(b)), nm))) {
      return true;
    } else {
      return xaBceNameInBndsP(nm, tail(bnds));
    }
  }
}

/** Check whether a variable name appears in a list of normalized binding tuples. */
export function xaBceNameInPairsP(nm: unknown, pairs: unknown): unknown {
  if ((pairs === null)) {
    return null;
  } else if (al_equal(nth(0n, head(pairs)), nm)) {
    return true;
  } else {
    return xaBceNameInPairsP(nm, tail(pairs));
  }
}

/** Detect an unshadowed indexed container read `(at/byte/vec-ref v i)` whose success proves `i < len v` afterward. */
export function xaBceAddBndReadPair(urhs: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(urhs) === null) ||
    (symbolp(head(urhs)) === null) ||
    (!(al_equal(xaListLen(tail(urhs)), 2n))))) {
    return null;
  } else {
    const hn = String(head(urhs));
    if ((xaUnshadowedBuiltinP(hn, ctx, mod) === null)) {
      return null;
    } else {
      const a0 = nth(1n, urhs);
      const a1 = nth(2n, urhs);
      if (((symbolp(a0) === null) || (symbolp(a1) === null))) {
        return null;
      } else if ((al_equal(hn, "byte") ||
        al_equal(hn, "char-code-at") ||
        al_equal(hn, "vec-ref") ||
        al_equal(hn, "i64-vec-ref") ||
        al_equal(hn, "f64-vec-ref") ||
        al_equal(hn, "f32-vec-ref") ||
        al_equal(hn, "i32-vec-ref") ||
        al_equal(hn, "u8-vec-ref"))) {
        return cons(String(a1), String(a0));
      } else if (al_equal(hn, "at")) {
        const t0 = xaExprType(a0, ctx, mod);
        if ((al_equal(t0, "str") ||
          al_equal(t0, "vec") ||
          al_equal(t0, "i64-vec") ||
          al_equal(t0, "f64-vec") ||
          al_equal(t0, "f32-vec") ||
          al_equal(t0, "i32-vec") ||
          al_equal(t0, "u8-vec") ||
          al_truthy(xaBoxedVecTypeP(t0, mod)))) {
          return cons(String(a1), String(a0));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Transfer `i + k < len v` / `i + k < n` facts onto a new local bound to `i + k` when `i` is non-negative and bounded. */
export function xaBceInheritOffLoop(vname: unknown, vst: unknown, iname: unknown, k: unknown, scan: unknown, fix: unknown, ctx_rhs: unknown): unknown {
  if ((scan === null)) {
    return fix;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if (pairp(ek)) {
      if ((al_eq(head(ek), sym("bce_offltlen")) && pairp(tail(ek)) && al_equal(nth(0n, tail(ek)), iname))) {
        const kd = tail(ek);
        const kp = nth(2n, kd);
        const val = tail(ent);
        const nf = (
          ((kp >= k) &&
            al_truthy(xaBceStampOkP(iname, nth(0n, val), ctx_rhs)) &&
            al_truthy(xaBceStampOkP(nth(1n, kd), nth(1n, val), ctx_rhs)) &&
            ((nth(2n, val) === null) || al_truthy(xaBceVarBoundedP(iname, xaFnctxXfcfix(ctx_rhs), ctx_rhs))))
            ? cons(
              cons(cons(sym("bce_lelen"), vname), [vst, nth(1n, kd), nth(1n, val)]),
              cons(cons(cons(sym("bce_ltlen"), cons(vname, nth(1n, kd))), cons(vst, nth(1n, val))), fix)
            )
            : fix
        );
        return xaBceInheritOffLoop(vname, vst, iname, k, tail(scan), nf, ctx_rhs);
      } else if ((al_eq(head(ek), sym("bce_offltvar")) && pairp(tail(ek)) && al_equal(nth(0n, tail(ek)), iname))) {
        const kd = tail(ek);
        const kp = nth(2n, kd);
        const val = tail(ent);
        const nf = (
          ((kp >= k) &&
            al_truthy(xaBceStampOkP(iname, nth(0n, val), ctx_rhs)) &&
            al_truthy(xaBceStampOkP(nth(1n, kd), nth(1n, val), ctx_rhs)) &&
            ((nth(2n, val) === null) || al_truthy(xaBceVarBoundedP(iname, xaFnctxXfcfix(ctx_rhs), ctx_rhs))))
            ? cons(cons(cons(sym("bce_ltvar"), cons(vname, nth(1n, kd))), cons(vst, nth(1n, val))), fix)
            : fix
        );
        return xaBceInheritOffLoop(vname, vst, iname, k, tail(scan), nf, ctx_rhs);
      } else {
        return xaBceInheritOffLoop(vname, vst, iname, k, tail(scan), fix, ctx_rhs);
      }
    } else {
      return xaBceInheritOffLoop(vname, vst, iname, k, tail(scan), fix, ctx_rhs);
    }
  }
}

/** Augment the fix/BCE table on a new local binding from non-negative literals, `(len v)`, successful reads, or `i + k` offsets. */
export function xaBceAddBndChk(vname: unknown, loc: unknown, rhs: unknown, ctx_rhs: unknown, cur_env: unknown, cur_fix: unknown, shadp: unknown, mod: unknown): unknown {
  const fix0 = xaUqFixExtend(vname, rhs, xaCgArenaDepth(ctx_rhs), cur_fix);
  const urhs = (al_truthy(xaUqWrapP(rhs)) ? nth(1n, tail(rhs)) : rhs);
  const chkctx = xaCtxWithFix(xaCtxWithEnv(ctx_rhs, cur_env), fix0);
  const vst = xaBceVarStamp(vname, chkctx);
  if ((vst === null)) {
    return fix0;
  } else if ((numberp(urhs) && (urhs >= 0n) && al_truthy(xaFixnumFits(urhs)))) {
    return cons(cons(cons(sym("bce_ge0"), vname), vst), fix0);
  } else {
    const lv = xaBceLenArg(urhs, ctx_rhs, mod);
    if ((!(lv === null))) {
      const f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0);
      if (al_truthy(shadp)) {
        return f1;
      } else {
        return xaBceAddLeneq(vname, lv, vst, f1, ctx_rhs);
      }
    } else {
      const rp = xaBceAddBndReadPair(urhs, ctx_rhs, mod);
      if ((!(rp === null))) {
        return xaBceAddLtlen(head(rp), tail(rp), fix0, ctx_rhs);
      } else {
        const okp = xaBceOffPlusK(urhs, ctx_rhs, mod);
        if ((okp === null)) {
          return fix0;
        } else {
          const inm = nth(1n, okp);
          const k = nth(2n, okp);
          const rfix = xaFnctxXfcfix(ctx_rhs);
          if ((al_equal(xaLexLookup(inm, rfix), 1n) &&
            al_truthy(xaBceGe0P(inm, rfix, ctx_rhs)) &&
            ((nth(0n, okp) === null) || al_truthy(xaBceVarBoundedP(inm, rfix, ctx_rhs))))) {
            const f1 = cons(cons(cons(sym("bce_ge0"), vname), vst), fix0);
            return xaBceInheritOffLoop(vname, vst, inm, k, rfix, f1, ctx_rhs);
          } else {
            return fix0;
          }
        }
      }
    }
  }
}

/** Convenience wrapper around `xa-bce-add-bnd-chk` when the bound length source is not shadowed in the same `let`. */
export function xaBceAddBnd(vname: unknown, loc: unknown, rhs: unknown, ctx_rhs: unknown, cur_env: unknown, cur_fix: unknown, mod: unknown): unknown {
  return xaBceAddBndChk(vname, loc, rhs, ctx_rhs, cur_env, cur_fix, null, mod);
}

/** Iteratively propagate BCE and FBIP uniqueness facts for all parallel `let` bindings while respecting mutual shadowing. */
export function xaBceNarrowLetLoop(bnds: unknown, allbnds: unknown, origctx: unknown, origfix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return ctx;
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null))) {
      return xaBceNarrowLetLoop(tail(bnds), allbnds, origctx, origfix, ctx, mod);
    } else {
      const vn = String(head(b));
      if (al_truthy(xaBceNameInBndsP(vn, tail(bnds)))) {
        return xaBceNarrowLetLoop(tail(bnds), allbnds, origctx, origfix, ctx, mod);
      } else {
        const loc = xaLexLookup(vn, xaFnctxXfcenv(ctx));
        const rhsctx = xaCtxWithFix(origctx, origfix);
        const rhs = nth(1n, b);
        const urhs = (al_truthy(xaUqWrapP(rhs)) ? nth(1n, tail(rhs)) : rhs);
        const lv = xaBceLenArg(urhs, rhsctx, mod);
        const shadp = ((lv === null) ? null : xaBceNameInBndsP(lv, allbnds));
        const nfix = xaBceAddBndChk(vn, loc, rhs, rhsctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), shadp, mod);
        return xaBceNarrowLetLoop(tail(bnds), allbnds, origctx, origfix, xaCtxWithFix(ctx, nfix), mod);
      }
    }
  }
}

/** Entry point to enrich a `let` body context with BCE and uniqueness facts derived from all binding RHS expressions. */
export function xaBceNarrowLet(bnds: unknown, origctx: unknown, origfix: unknown, ctx: unknown, mod: unknown): unknown {
  return xaBceNarrowLetLoop(bnds, bnds, origctx, origfix, ctx, mod);
}

/** Query whether a local variable has a valid unshadowed BCE proof of non-negativity (`>= 0`). */
export function xaBceGe0P(iname: unknown, fix: unknown, ctx: unknown): unknown {
  const st = xaLexLookup(cons(sym("bce_ge0"), iname), fix);
  return xaBceStampOkP(iname, st, ctx);
}

/** Check whether variable `n` is proven to satisfy `n == len v` or `n <= len v` for target container `v`. */
export function xaBceNHasVLoop(nname: unknown, vname: unknown, scan: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return null;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if ((pairp(ek) &&
      (al_eq(head(ek), sym("bce_leneq")) || al_eq(head(ek), sym("bce_lelen"))) &&
      al_equal(tail(ek), nname))) {
      const val = tail(ent);
      if ((al_equal(nth(1n, val), vname) &&
        al_truthy(xaBceStampOkP(nname, nth(0n, val), ctx)) &&
        al_truthy(xaBceStampOkP(vname, nth(2n, val), ctx)))) {
        return true;
      } else {
        return xaBceNHasVLoop(nname, vname, tail(scan), ctx);
      }
    } else {
      return xaBceNHasVLoop(nname, vname, tail(scan), ctx);
    }
  }
}

/** Check whether a variable has any valid upper bound (container length or constant) preventing fixnum overflow on `+ k`. */
export function xaBceNHasAnyLenP(nname: unknown, scan: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return null;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if (pairp(ek)) {
      const tag = head(ek);
      if (((al_eq(tag, sym("bce_leneq")) || al_eq(tag, sym("bce_lelen"))) && al_equal(tail(ek), nname))) {
        const val = tail(ent);
        if ((al_truthy(xaBceStampOkP(nname, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(nth(1n, val), nth(2n, val), ctx)))) {
          return true;
        } else {
          return xaBceNHasAnyLenP(nname, tail(scan), ctx);
        }
      } else if ((al_eq(tag, sym("bce_ltlen")) && pairp(tail(ek)) && al_equal(head(tail(ek)), nname))) {
        const val = tail(ent);
        if ((al_truthy(xaBceStampOkP(nname, head(val), ctx)) &&
          al_truthy(xaBceStampOkP(tail(tail(ek)), tail(val), ctx)))) {
          return true;
        } else {
          return xaBceNHasAnyLenP(nname, tail(scan), ctx);
        }
      } else if ((al_eq(tag, sym("bce_ltconst")) && al_equal(tail(ek), nname))) {
        if (al_truthy(xaBceStampOkP(nname, head(tail(ent)), ctx))) {
          return true;
        } else {
          return xaBceNHasAnyLenP(nname, tail(scan), ctx);
        }
      } else {
        return xaBceNHasAnyLenP(nname, tail(scan), ctx);
      }
    } else {
      return xaBceNHasAnyLenP(nname, tail(scan), ctx);
    }
  }
}

/** Scan BCE facts to prove a variable has a small upper bound (direct length, constant, or via a bounded variable). */
export function xaBceVarBoundedLoop(iname: unknown, scan: unknown, allfix: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return null;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if (pairp(ek)) {
      const tag = head(ek);
      if (((al_eq(tag, sym("bce_leneq")) || al_eq(tag, sym("bce_lelen"))) && al_equal(tail(ek), iname))) {
        const val = tail(ent);
        if ((al_truthy(xaBceStampOkP(iname, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(nth(1n, val), nth(2n, val), ctx)))) {
          return true;
        } else {
          return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
        }
      } else if ((al_eq(tag, sym("bce_ltlen")) && pairp(tail(ek)) && al_equal(head(tail(ek)), iname))) {
        const val = tail(ent);
        if ((al_truthy(xaBceStampOkP(iname, head(val), ctx)) &&
          al_truthy(xaBceStampOkP(tail(tail(ek)), tail(val), ctx)))) {
          return true;
        } else {
          return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
        }
      } else if ((al_eq(tag, sym("bce_ltconst")) && al_equal(tail(ek), iname))) {
        if (al_truthy(xaBceStampOkP(iname, head(tail(ent)), ctx))) {
          return true;
        } else {
          return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
        }
      } else if ((al_eq(tag, sym("bce_ltvar")) && pairp(tail(ek)) && al_equal(head(tail(ek)), iname))) {
        const nnm = tail(tail(ek));
        const pair = tail(ent);
        if ((al_truthy(xaBceStampOkP(iname, head(pair), ctx)) &&
          al_truthy(xaBceStampOkP(nnm, tail(pair), ctx)) &&
          al_truthy(xaBceNHasAnyLenP(nnm, allfix, ctx)))) {
          return true;
        } else {
          return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
        }
      } else {
        return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
      }
    } else {
      return xaBceVarBoundedLoop(iname, tail(scan), allfix, ctx);
    }
  }
}

/** Predicate proving an index variable is bounded above so `fx+ i k` cannot wrap around fixnum limits. */
export function xaBceVarBoundedP(iname: unknown, fix: unknown, ctx: unknown): unknown {
  return xaBceVarBoundedLoop(iname, fix, fix, ctx);
}

/** Prove `i < len v` transitively by matching `i < n` against a recorded `n <= len v` fact. */
export function xaBceLtvarMatchesVLoop(vname: unknown, iname: unknown, scan: unknown, allfix: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return null;
  } else {
    const ent = head(scan);
    const k = head(ent);
    if ((pairp(k) &&
      al_eq(head(k), sym("bce_ltvar")) &&
      pairp(tail(k)) &&
      al_equal(head(tail(k)), iname))) {
      const nnm = tail(tail(k));
      const pair = tail(ent);
      if ((al_truthy(xaBceStampOkP(iname, head(pair), ctx)) &&
        al_truthy(xaBceStampOkP(nnm, tail(pair), ctx)) &&
        al_truthy(xaBceNHasVLoop(nnm, vname, allfix, ctx)))) {
        return true;
      } else {
        return xaBceLtvarMatchesVLoop(vname, iname, tail(scan), allfix, ctx);
      }
    } else {
      return xaBceLtvarMatchesVLoop(vname, iname, tail(scan), allfix, ctx);
    }
  }
}

/** Prove `i + k < len v` from `bce_offltlen` or transitive `bce_offltvar` facts with stronger-or-equal offset. */
export function xaBceOffInboundsLoop(vname: unknown, iname: unknown, k: unknown, scan: unknown, allfix: unknown, ctx: unknown): unknown {
  if ((scan === null)) {
    return null;
  } else {
    const ent = head(scan);
    const ek = head(ent);
    if (pairp(ek)) {
      const tag = head(ek);
      if ((al_eq(tag, sym("bce_offltlen")) && pairp(tail(ek)) && al_equal(nth(0n, tail(ek)), iname))) {
        const kd = tail(ek);
        const val = tail(ent);
        if ((al_equal(nth(1n, kd), vname) &&
          (nth(2n, kd) >= k) &&
          al_truthy(xaBceStampOkP(iname, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(vname, nth(1n, val), ctx)) &&
          ((nth(2n, val) === null) || al_truthy(xaBceVarBoundedP(iname, allfix, ctx))))) {
          return true;
        } else {
          return xaBceOffInboundsLoop(vname, iname, k, tail(scan), allfix, ctx);
        }
      } else if ((al_eq(tag, sym("bce_offltvar")) && pairp(tail(ek)) && al_equal(nth(0n, tail(ek)), iname))) {
        const kd = tail(ek);
        const nnm = nth(1n, kd);
        const val = tail(ent);
        if (((nth(2n, kd) >= k) &&
          al_truthy(xaBceStampOkP(iname, nth(0n, val), ctx)) &&
          al_truthy(xaBceStampOkP(nnm, nth(1n, val), ctx)) &&
          ((nth(2n, val) === null) || al_truthy(xaBceVarBoundedP(iname, allfix, ctx))) &&
          al_truthy(xaBceNHasVLoop(nnm, vname, allfix, ctx)))) {
          return true;
        } else {
          return xaBceOffInboundsLoop(vname, iname, k, tail(scan), allfix, ctx);
        }
      } else {
        return xaBceOffInboundsLoop(vname, iname, k, tail(scan), allfix, ctx);
      }
    } else {
      return xaBceOffInboundsLoop(vname, iname, k, tail(scan), allfix, ctx);
    }
  }
}

/** Top-level BCE query proving a container access `(v, i)` is provably in-bounds for constant, variable, or `i + k` indices. */
export function xaBceInboundsP(vexpr: unknown, iexpr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((symbolp(vexpr) === null)) {
    return null;
  } else {
    const vname = String(vexpr);
    if ((xaBceVarStamp(vname, ctx) === null)) {
      return null;
    } else {
      const fix = xaFnctxXfcfix(ctx);
      if ((numberp(iexpr) && (iexpr >= 0n) && (iexpr <= 1000000n))) {
        const ml = xaLexLookup(cons(sym("bce_minlen"), vname), fix);
        return (
          (!(ml === null))
            ? (al_truthy(xaBceStampOkP(vname, head(ml), ctx)) ? al_bool((iexpr < tail(ml))) : null)
            : null
        );
      } else if (symbolp(iexpr)) {
        if ((xaExprFixnumP(iexpr, ctx, mod) === null)) {
          return null;
        } else {
          const iname = String(iexpr);
          if ((xaBceGe0P(iname, fix, ctx) === null)) {
            return null;
          } else {
            const lt = xaLexLookup(cons(sym("bce_ltlen"), cons(iname, vname)), fix);
            if (((!(lt === null)) &&
              al_truthy(xaBceStampOkP(iname, head(lt), ctx)) &&
              al_truthy(xaBceStampOkP(vname, tail(lt), ctx)))) {
              return true;
            } else {
              return xaBceLtvarMatchesVLoop(vname, iname, fix, fix, ctx);
            }
          }
        }
      } else {
        const okp = xaBceOffPlusK(iexpr, ctx, mod);
        if ((okp === null)) {
          return null;
        } else {
          const iname = nth(1n, okp);
          const k = nth(2n, okp);
          if (((xaLexLookup(iname, xaFnctxXfcenv(ctx)) === null) ||
            (!(al_equal(xaLexLookup(iname, fix), 1n))))) {
            return null;
          } else if ((xaBceGe0P(iname, fix, ctx) === null)) {
            return null;
          } else {
            return xaBceOffInboundsLoop(vname, iname, k, fix, fix, ctx);
          }
        }
      }
    }
  }
}

/** Tail-recursively count AST pairs and `vec-len`/`vec-ref`/`at`/`len` uses of `vn` inside `thn` to gate `-O2` `vecp` splitting. */
export function xaCgVecpSplitScan(wl: unknown, vn: unknown, pairs: unknown, uses: unknown): unknown {
  if ((pairs > 200n)) {
    return null;
  } else if ((wl === null)) {
    return al_bool((uses >= 2n));
  } else {
    const e = head(wl);
    const rem = tail(wl);
    if (pairp(e)) {
      const hd = head(e);
      const tl = tail(e);
      const isvop = (
        symbolp(hd)
          ? (
            pairp(tl)
              ? (
                symbolp(head(tl))
                  ? (
                    al_equal(String(head(tl)), vn)
                      ? (() => {
                        const hn = String(hd);
                        return (
                          al_equal(hn, "vec-len") ||
                          (al_equal(hn, "vec-ref") || (al_equal(hn, "len") || al_equal(hn, "at")))
                        );
                      })()
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      return xaCgVecpSplitScan(cons(hd, cons(tl, rem)), vn, (pairs + 1n), (al_truthy(isvop) ? (uses + 1n) : uses));
    } else {
      return xaCgVecpSplitScan(rem, vn, pairs, uses);
    }
  }
}

/** Extract immutable unboxed local symbol `v` when `tst` is `(vecp v)` eligible for `-O2` subtag-104 fast-path splitting. */
export function xaCgIfVecpSplitVar(tst: unknown, thn: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaCmodO2P(mod)) &&
    (xaLexLookup(sym("__vecp_nosplit"), xaFnctxXfcfix(ctx)) === null) &&
    pairp(tst) &&
    symbolp(head(tst)) &&
    al_equal(String(head(tst)), "vecp") &&
    pairp(tail(tst)) &&
    (tail(tail(tst)) === null) &&
    symbolp(nth(1n, tst)) &&
    al_truthy(xaUnshadowedBuiltinP("vecp", ctx, mod)))) {
    const v = nth(1n, tst);
    if ((al_truthy(xaAtomInP(v, ctx)) &&
      (xaStaticTag5pFold(104n, v, ctx, mod) === null) &&
      (!(xaBceVarStamp(String(v), ctx) === null)) &&
      al_truthy(xaCgVecpSplitScan([thn], String(v), 0n, 0n)))) {
      return v;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Compile `(if (vecp v) thn els)` with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path. */
export function xaCgIfVecpSplit(v: unknown, tst: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const lp1 = xaCmodLabel(".Le", mod);
  const lels = head(lp1);
  const lp2 = xaCmodLabel(".Lvr", tail(lp1));
  const lraw = head(lp2);
  const lp3 = xaCmodLabel(".Lvt", tail(lp2));
  const lrawthn = head(lp3);
  const m0 = xaEmitAtomInto(v, 0n, ctx, tail(lp3));
  const m1 = xaEmit(
    m0,
    leaRm(1n, 0n, -5n),
    testRi(1n, 7n),
    jcc("ne", lels),
    movRm(1n, 0n, -5n),
    andRi(1n, 248n),
    cmpRi(1n, 104n),
    jcc("ne", lraw)
  );
  const ctxThn = xaNarrowCtxForTest(tst, ctx, m1);
  const fixNs = cons(cons(sym("__vecp_nosplit"), true), xaFnctxXfcfix(ctxThn));
  const ctxBvec = xaCtxWithFix(ctxThn, xaBceAddBvec(String(v), fixNs, ctxThn));
  const rthn = xaCgExpr(thn, intail, ctxBvec, m1);
  const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rthn), xaFnctxXfcfix(ctx));
  if (al_equal(intail, true)) {
    const mraw = xaEmit(
      tail(rthn),
      label(lraw),
      cmpRi(1n, 120n),
      jcc("e", lrawthn),
      cmpRi(1n, 152n),
      jcc("ne", lels),
      label(lrawthn)
    );
    const ctxRaw = xaCtxWithFix(ctx2, fixNs);
    const rraw = xaCgExpr(thn, intail, ctxRaw, mraw);
    const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx));
    const ctxEls = xaNarrowCtxForFalse(tst, ctx3, tail(rraw));
    const rels = xaCgIfTailAlt(els, lels, ctxEls, tail(rraw));
    return cons(xaCtxWithFix(head(rels), xaFnctxXfcfix(ctx)), tail(rels));
  } else {
    const ldp = xaCmodLabel(".Ld", tail(rthn));
    const ldone = head(ldp);
    const mraw = xaEmit(
      tail(ldp),
      jmp(ldone),
      label(lraw),
      cmpRi(1n, 120n),
      jcc("e", lrawthn),
      cmpRi(1n, 152n),
      jcc("ne", lels),
      label(lrawthn)
    );
    const ctxRaw = xaCtxWithFix(ctx2, fixNs);
    const rraw = xaCgExpr(thn, intail, ctxRaw, mraw);
    const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx));
    const m2 = xaEmit(tail(rraw), jmp(ldone), label(lels));
    const ctxEls = xaNarrowCtxForFalse(tst, ctx3, m2);
    const rels = xaCgExpr(els, intail, ctxEls, m2);
    const ctx4 = xaCtxWithFix(xaCtxRestoreCar(saved, rels), xaFnctxXfcfix(ctx));
    return cons(ctx4, xaEmit(tail(rels), label(ldone)));
  }
}

/** Compile `(if ...)` with conditional jump, applying flow-sensitive type/BCE narrowing separately to then and else arms. */
export function xaCgIfBranch(tst: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vsplit = xaCgIfVecpSplitVar(tst, thn, ctx, mod);
  if ((!(vsplit === null))) {
    return xaCgIfVecpSplit(vsplit, tst, thn, els, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const lepair = xaCmodLabel(".Le", mod);
    const lels = head(lepair);
    const mod2 = tail(lepair);
    const rtst = xaCgBranch(tst, null, lels, ctx, mod2);
    const ctx1 = xaCtxRestoreCar(saved, rtst);
    const mod5 = tail(rtst);
    const ctxThn = xaNarrowCtxForTest(tst, ctx1, mod5);
    const rthn = xaCgExpr(thn, intail, ctxThn, mod5);
    const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rthn), xaFnctxXfcfix(ctx1));
    const mod6 = tail(rthn);
    const ctxEls = xaNarrowCtxForFalse(tst, ctx2, mod6);
    if (al_equal(intail, true)) {
      const res = xaCgIfTailAlt(els, lels, ctxEls, mod6);
      return cons(xaCtxWithFix(head(res), xaFnctxXfcfix(ctx1)), tail(res));
    } else {
      const ldpair = xaCmodLabel(".Ld", mod6);
      const ldone = head(ldpair);
      const mod7 = tail(ldpair);
      const mod8 = xaEmit(mod7, jmp(ldone));
      const mod9 = xaEmit(mod8, label(lels));
      const rels = xaCgExpr(els, intail, ctxEls, mod9);
      const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rels), xaFnctxXfcfix(ctx1));
      const mod10 = xaEmit(tail(rels), label(ldone));
      return cons(ctx3, mod10);
    }
  }
}

/** Emit branchless CMOV selection comparing an expression against a small immediate. */
export function xaCgIfCmovImm(expr: unknown, imm: unknown, cc: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(expr))) {
    return xaCgIfCmovImmFinish(xaEmitAtomInto(expr, 7n, ctx, mod), imm, cc, thn, els, intail, ctx);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(expr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    return xaCgIfCmovImmFinish(m1, imm, cc, thn, els, intail, ctx1);
  }
}

/** Emit the atomic-arm loads, `cmp reg, imm`, and `cmovcc` sequence for immediate-tested branchless `if`. */
export function xaCgIfCmovImmFinish(m1: unknown, imm: unknown, cc: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown): unknown {
  return cons(
    ctx,
    xaEmit(
      m1,
      xaEmitAtomInto(els, 0n, ctx),
      xaEmitAtomInto(thn, 1n, ctx),
      cmpRi(7n, imm),
      cmovcc(cc, 0n, 1n),
      xaFinishTail(intail, ctx)
    )
  );
}

/** Emit branchless CMOV selection comparing two evaluated operands in rdi/rsi. */
export function xaCgIfCmovPair(cc: unknown, e1: unknown, e2: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(e1, e2, ctx, mod);
  const ctx1 = head(pr);
  const __th_1 = pr;
  const __th_2 = tail(__th_1);
  const __th_3 = xaEmitAtomInto(els, 0n, ctx1, __th_2);
  const __th_4 = xaEmitAtomInto(thn, 1n, ctx1, __th_3);
  const __th_5 = xaCmodEmit([22n, 7n, 6n], __th_4);
  const __th_6 = xaCmodEmit([76n, cc, 0n, 1n], __th_5);
  const __th_7 = xaFinishTail(intail, ctx1, __th_6);
  return cons(ctx1, __th_7);
}

/** Emit branchless CMOV selection testing a 3-bit low runtime value tag on an expression. */
export function xaCgIfCmovTagp(tag: unknown, expr: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(expr))) {
    return xaCgIfCmovTagpFinish(tag, xaEmitAtomInto(expr, 7n, ctx, mod), thn, els, intail, ctx);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(expr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    return xaCgIfCmovTagpFinish(tag, m1, thn, els, intail, ctx1);
  }
}

/** Emit the low-tag subtraction/test and `cmovcc` sequence for tag-predicate branchless `if`. */
export function xaCgIfCmovTagpFinish(tag: unknown, m1: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown): unknown {
  return cons(
    ctx,
    xaEmit(
      m1,
      leaRm(7n, 7n, (0n - tag)),
      xaEmitAtomInto(els, 0n, ctx),
      xaEmitAtomInto(thn, 1n, ctx),
      testRi(7n, 7n),
      cmovcc("e", 0n, 1n),
      xaFinishTail(intail, ctx)
    )
  );
}

/** Compile branchless CMOV for `(eq a b)`, folding small immediate operands to avoid register-register comparisons. */
export function xaCgIfCmovEq(e1: unknown, e2: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const imm2 = xaSmallEqImm(e2, ctx);
  if ((al_bool((imm2 === null)) === null)) {
    return xaCgIfCmovImm(e1, tail(imm2), "e", thn, els, intail, ctx, mod);
  } else {
    const imm1 = xaSmallEqImm(e1, ctx);
    if ((al_bool((imm1 === null)) === null)) {
      return xaCgIfCmovImm(e2, tail(imm1), "e", thn, els, intail, ctx, mod);
    } else {
      return xaCgIfCmovPair("e", e1, e2, thn, els, intail, ctx, mod);
    }
  }
}

/** Compile branchless CMOV for fixnum comparisons (`fx<`, `fx=`, etc.) when operands are proven fixnums. */
export function xaCgIfCmovFxcmp(cc: unknown, tst: unknown, e1: unknown, e2: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaSmallFixImmP(e2)) && al_truthy(xaExprFixnumP(e1, ctx, mod)))) {
    return xaCgIfCmovImm(e1, (e2 * 8n), cc, thn, els, intail, ctx, mod);
  } else if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgIfCmovPair(cc, e1, e2, thn, els, intail, ctx, mod);
  } else {
    return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
  }
}

/** Compile branchless CMOV for generic numeric comparisons when operands are proven fixnums, else fall back to branching. */
export function xaCgIfCmovCmp(cc: unknown, tst: unknown, e1: unknown, e2: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaSmallFixImmP(e2)) && al_truthy(xaExprFixnumP(e1, ctx, mod)))) {
    return xaCgIfCmovImm(e1, (e2 * 8n), cc, thn, els, intail, ctx, mod);
  } else if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgIfCmovPair(cc, e1, e2, thn, els, intail, ctx, mod);
  } else {
    return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
  }
}

/** Compile branchless CMOV for a bare symbol test against `nil` (7), avoiding literal `t`/`nil`. */
export function xaCgIfAtomSym(tst: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vname = String(tst);
  const loc = xaLexLookup(vname, xaFnctxXfcenv(ctx));
  if (((loc === null) && (al_equal(vname, "t") || al_equal(vname, "nil")))) {
    return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
  } else {
    return xaCgIfCmovImm(tst, 7n, "ne", thn, els, intail, ctx, mod);
  }
}

/** Match simple predicates and comparisons in `(if ...)` with atomic arms to lower into branchless CMOV instructions. */
export function xaCgIfAtomTry(tst: unknown, thn: unknown, els: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (symbolp(tst)) {
    return xaCgIfAtomSym(tst, thn, els, intail, ctx, mod);
  } else if ((pairp(tst) === null)) {
    return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
  } else {
    const hd = head(tst);
    const args = tail(tst);
    if ((symbolp(hd) === null)) {
      return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
    } else {
      const hname = String(hd);
      if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
        return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
      } else {
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && (al_equal(hname, "null") || al_equal(hname, "not")))) {
          return xaCgIfCmovImm(head(args), 7n, "e", thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "pairp"))) {
          return xaCgIfCmovTagp(1n, head(args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "stringp"))) {
          return xaCgIfCmovTagp(2n, head(args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "symbolp"))) {
          return xaCgIfCmovTagp(3n, head(args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "functionp"))) {
          return xaCgIfCmovTagp(4n, head(args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "eq"))) {
          return xaCgIfCmovEq(head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) &&
          al_equal(hname, "equal") &&
          (al_truthy(xaEqOnlyLitP(nth(1n, args), ctx)) || al_truthy(xaEqOnlyLitP(head(args), ctx))))) {
          return xaCgIfCmovEq(head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx<"))) {
          return xaCgIfCmovFxcmp("l", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx>"))) {
          return xaCgIfCmovFxcmp("g", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx<="))) {
          return xaCgIfCmovFxcmp("le", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx>="))) {
          return xaCgIfCmovFxcmp("ge", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx="))) {
          return xaCgIfCmovFxcmp("e", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "<"))) {
          return xaCgIfCmovCmp("l", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, ">"))) {
          return xaCgIfCmovCmp("g", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "<="))) {
          return xaCgIfCmovCmp("le", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, ">="))) {
          return xaCgIfCmovCmp("ge", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "="))) {
          return xaCgIfCmovCmp("e", tst, head(args), nth(1n, args), thn, els, intail, ctx, mod);
        } else {
          return xaCgIfBranch(tst, thn, els, intail, ctx, mod);
        }
      }
    }
  }
}

/** Emit the else label and tail-compile the else branch when the then arm already returned. */
export function xaCgIfTailAlt(els: unknown, lels: unknown, ctx: unknown, mod: unknown): unknown {
  const mod2 = xaEmit(mod, label(lels));
  return xaCgExpr(els, true, ctx, mod2);
}

/** Return the final expression of a non-empty body sequence for static type inference. */
export function xaTypeLastExpr(forms: unknown): unknown {
  if ((tail(forms) === null)) {
    return head(forms);
  } else {
    return xaTypeLastExpr(tail(forms));
  }
}

/** Extend a context's static type map with inferred types of parallel `let` bindings for downstream type inference. */
export function xaExprTypeBindLet(bnds: unknown, origctx: unknown, env: unknown, fix: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return xaFnctxUpd(origctx, _env, env, _fix, fix);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null))) {
      return xaExprTypeBindLet(tail(bnds), origctx, env, fix, mod);
    } else {
      const vn = String(head(b));
      const ismut = al_bool((al_bool((xaAvlGet(vn, xaFnctxXfcmut(origctx)) === null)) === null));
      const vt = (al_truthy(ismut) ? 0n : xaExprType(nth(1n, b), origctx, mod));
      const nenv = cons(cons(vn, [0n, 0n, 0n]), env);
      const nfix = cons(cons(vn, vt), fix);
      return xaExprTypeBindLet(tail(bnds), origctx, nenv, nfix, mod);
    }
  }
}

/** Sequentially extend a context's static type map across `let*` bindings for downstream type inference. */
export function xaExprTypeBindLetstar(bnds: unknown, ctx: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return ctx;
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null))) {
      return xaExprTypeBindLetstar(tail(bnds), ctx, mod);
    } else {
      const vn = String(head(b));
      const ismut = al_bool((al_bool((xaAvlGet(vn, xaFnctxXfcmut(ctx)) === null)) === null));
      const vt = (al_truthy(ismut) ? 0n : xaExprType(nth(1n, b), ctx, mod));
      const nenv = cons(cons(vn, [0n, 0n, 0n]), xaFnctxXfcenv(ctx));
      const nfix = cons(cons(vn, vt), xaFnctxXfcfix(ctx));
      const nctx = xaFnctxUpd(ctx, _env, nenv, _fix, nfix);
      return xaExprTypeBindLetstar(tail(bnds), nctx, mod);
    }
  }
}

/** Infer the static runtime type tag of a quoted literal datum (fixnum `1`, `str`, `sym`, `f64`, or dynamic `0`). */
export function xaExprTypeQval(qv: unknown): unknown {
  if (numberp(qv)) {
    if (al_truthy(xaFixnumFits(qv))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (stringp(qv)) {
    return "str";
  } else if (symbolp(qv)) {
    return "sym";
  } else if (f64p(qv)) {
    return "f64";
  } else {
    return 0n;
  }
}

/** Verify every field argument of a candidate `(vec '__struct_foo ...)` statically matches its declared field type. */
export function xaExprTypeVecFieldsOk(es: unknown, st: unknown, idx: unknown, nf: unknown, ctx: unknown, mod: unknown): unknown {
  if (((es === null) || (idx > nf))) {
    return true;
  } else {
    const ft = xaTypStructFieldType(st, idx, mod);
    if (((ft === null) ||
      al_equal(ft, 0n) ||
      al_equal(ft, "bool") ||
      al_equal(xaExprType(head(es), ctx, mod), ft))) {
      return xaExprTypeVecFieldsOk(tail(es), st, (idx + 1n), nf, ctx, mod);
    } else {
      return null;
    }
  }
}

/** Recognize `(vec '__struct_foo ...)` struct constructors and infer their concrete `struct:foo` type when arity and field types match. */
export function xaExprTypeVec(args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(args) &&
    pairp(head(args)) &&
    symbolp(head(head(args))) &&
    al_equal(String(head(head(args))), "quote") &&
    pairp(tail(head(args))) &&
    (tail(tail(head(args))) === null) &&
    symbolp(nth(1n, head(args))))) {
    const qs = stringDowncase(String(nth(1n, head(args))));
    if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
      const st = ("struct:" + al_sub(qs, 9n, al_len(qs)));
      const nf = xaTypStructNf(st, mod);
      if ((numberp(nf) &&
        al_equal(xaListLen(args), (nf + 1n)) &&
        (xaRawF64StructP(st, mod) === null) &&
        (xaRawI64StructP(st, mod) === null) &&
        al_truthy(xaExprTypeVecFieldsOk(tail(args), st, 1n, nf, ctx, mod)))) {
        return st;
      } else {
        return "vec";
      }
    } else {
      return "vec";
    }
  } else {
    return "vec";
  }
}

/** Preserve a concrete struct type across `(vec-set s idx val)` when the updated field value satisfies the struct's field type. */
export function xaExprTypeVecsetRet(vt: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((stringp(vt) && numberp(xaTypStructNf(vt, mod)))) {
    const nf = xaTypStructNf(vt, mod);
    if ((pairp(tail(args)) &&
      pairp(tail(tail(args))) &&
      numberp(nth(1n, args)) &&
      (nth(1n, args) >= 1n) &&
      (nth(1n, args) <= nf))) {
      if (al_truthy(xaRawF64StructP(vt, mod))) {
        if (al_equal(xaExprType(nth(2n, args), ctx, mod), "f64")) {
          return vt;
        } else {
          return "vec";
        }
      } else if (al_truthy(xaRawI64StructP(vt, mod))) {
        if (al_equal(xaExprType(nth(2n, args), ctx, mod), 1n)) {
          return vt;
        } else {
          return "vec";
        }
      } else {
        const ft = xaTypStructFieldType(vt, nth(1n, args), mod);
        if ((al_equal(ft, 0n) || al_equal(xaExprType(nth(2n, args), ctx, mod), ft))) {
          return vt;
        } else {
          return "vec";
        }
      }
    } else {
      return "vec";
    }
  } else {
    return "vec";
  }
}

/** Infer the return type of a `vec-set` call from its target vector/struct expression. */
export function xaExprTypeVecset(args: unknown, ctx: unknown, mod: unknown): unknown {
  return xaExprTypeVecsetRet(xaExprType(head(args), ctx, mod), args, ctx, mod);
}

/** Infer `f64` when `vec-ref` reads a valid field from a raw all-f64 struct. */
export function xaExprTypeVecref(vexpr: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(vexpr, ctx, mod);
  if ((stringp(vt) && al_truthy(xaRawF64StructP(vt, mod)))) {
    const nf = xaTypStructNf(vt, mod);
    if ((numberp(nf) && (idx >= 1n) && (idx <= nf))) {
      return "f64";
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Infer the element type returned by polymorphic `(at container idx)`, leaving packed i64 reads potentially boxed. */
export function xaExprTypeAt(args: unknown, ctx: unknown, mod: unknown): unknown {
  const ct = xaExprType(head(args), ctx, mod);
  if ((al_equal(ct, "str") ||
    al_equal(ct, "slice") ||
    al_equal(ct, "i32-vec") ||
    al_equal(ct, "u8-vec"))) {
    return 1n;
  } else if ((al_equal(ct, "f64-vec") || al_equal(ct, "f32-vec"))) {
    return "f64";
  } else if ((stringp(ct) &&
    al_truthy(xaRawF64StructP(ct, mod)) &&
    numberp(nth(1n, args)) &&
    (nth(1n, args) >= 1n))) {
    const nf = xaTypStructNf(ct, mod);
    if ((numberp(nf) && (nth(1n, args) <= nf))) {
      return "f64";
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Infer the container type returned by polymorphic `(put container k v)` across maps, typed vectors, and structs. */
export function xaExprTypePut(args: unknown, ctx: unknown, mod: unknown): unknown {
  const ct = xaExprType(head(args), ctx, mod);
  if (al_equal(ct, "map")) {
    return "map";
  } else if (al_equal(ct, "i64-vec")) {
    return "i64-vec";
  } else if (al_equal(ct, "f64-vec")) {
    return "f64-vec";
  } else if (al_equal(ct, "f32-vec")) {
    return "f32-vec";
  } else if (al_equal(ct, "i32-vec")) {
    return "i32-vec";
  } else if (al_equal(ct, "u8-vec")) {
    return "u8-vec";
  } else if ((al_equal(ct, "vec") || (stringp(ct) && numberp(xaTypStructNf(ct, mod))))) {
    return xaExprTypeVecsetRet(ct, args, ctx, mod);
  } else {
    return 0n;
  }
}

/** Infer fixnum type `1` for `(int x)` when its argument is already statically known to be a fixnum. */
export function xaExprTypeInt(args: unknown, ctx: unknown, mod: unknown): unknown {
  const at = xaExprType(head(args), ctx, mod);
  if (al_equal(at, 1n)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Check whether every argument expression in a call is statically inferred as `f64`. */
export function xaAllF64P(args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_equal(xaExprType(head(args), ctx, mod), "f64")) {
    return xaAllF64P(tail(args), ctx, mod);
  } else {
    return null;
  }
}

/** Infer return types for polymorphic and overloaded builtins (`len`, `at`, `put`, `cat`, f64 arithmetic, etc.). */
export function xaExprTypePoly(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(argc, 1n) && al_equal(hname, "len"))) {
    return 1n;
  } else if ((al_equal(argc, 2n) && al_equal(hname, "byte"))) {
    return 1n;
  } else if (al_equal(hname, "cat")) {
    return "str";
  } else if ((al_equal(argc, 3n) && al_equal(hname, "sub"))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_equal(hname, "str"))) {
    return "str";
  } else if ((al_equal(argc, 1n) && al_equal(hname, "sym"))) {
    return "sym";
  } else if ((al_equal(argc, 2n) && al_equal(hname, "has"))) {
    return "bool";
  } else if ((al_equal(argc, 2n) && al_equal(hname, "del"))) {
    return "map";
  } else if ((al_equal(argc, 2n) && al_equal(hname, "at"))) {
    return xaExprTypeAt(args, ctx, mod);
  } else if ((al_equal(argc, 3n) && al_equal(hname, "put"))) {
    return xaExprTypePut(args, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "int"))) {
    return xaExprTypeInt(args, ctx, mod);
  } else if ((((al_equal(argc, 2n) &&
        (al_equal(hname, "+") || al_equal(hname, "-") || al_equal(hname, "*") || al_equal(hname, "/"))) ||
      ((argc >= 3n) && (al_equal(hname, "+") || al_equal(hname, "*") || al_equal(hname, "-")))) &&
    al_truthy(xaAllF64P(args, ctx, mod)))) {
    return "f64";
  } else {
    return null;
  }
}

/** Infer the concrete `struct:<name>` type of an internal `__xa_raw_f64_struct` or `__xa_raw_i64_struct` constructor call. */
export function xaRawF64StructType(hname: unknown, args: unknown, mod: unknown): unknown {
  if ((pairp(args) &&
    pairp(head(args)) &&
    symbolp(head(head(args))) &&
    al_equal(String(head(head(args))), "quote") &&
    pairp(tail(head(args))) &&
    (tail(tail(head(args))) === null) &&
    symbolp(nth(1n, head(args))))) {
    const qs = stringDowncase(String(nth(1n, head(args))));
    if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
      const st = ("struct:" + al_sub(qs, 9n, al_len(qs)));
      const nf = xaTypStructNf(st, mod);
      if ((numberp(nf) &&
        al_equal(xaListLen(args), (nf + 1n)) &&
        al_truthy((al_equal(hname, "__xa_raw_f64_struct") ? xaRawF64StructP(st, mod) : xaRawI64StructP(st, mod))))) {
        return st;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Infer the static result type of a function or builtin call using module return-type summaries and builtin rules. */
export function xaExprTypeCall(hname: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(hname, "__xa_par_vec") || al_equal(hname, "__xa_par_run"))) {
    return "vec";
  } else if ((al_equal(hname, "__xa_par_ref") || al_equal(hname, "__xa_future"))) {
    return 0n;
  } else if ((al_bool((xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)) === null)) {
    return 0n;
  } else if ((al_equal(hname, "xa-std-lparen") || al_equal(hname, "xa-std-rparen"))) {
    return "str";
  } else if (al_equal(hname, "__xa_str_range_to_sym")) {
    return "sym";
  } else if (al_equal(hname, "__xa_str_range_to_str")) {
    return "str";
  } else if ((al_equal(hname, "__xa_raw_f64_struct") || al_equal(hname, "__xa_raw_i64_struct"))) {
    return xaRawF64StructType(hname, args, mod);
  } else if (al_equal(hname, "__xa_raw_f64_ref")) {
    return "f64";
  } else if (al_equal(hname, "__xa_raw_i64_ref")) {
    return 0n;
  } else if ((al_equal(hname, "__xa_plain_vec_p") ||
    al_equal(hname, "__xa_raw_f64_struct_p") ||
    al_equal(hname, "__xa_raw_i64_struct_p"))) {
    return "bool";
  } else if (al_truthy(xaSbHasP(hname, xaCmodXcmfuns(mod)))) {
    const rt = xaTypFnRet(hname, mod);
    if ((rt === null)) {
      return 0n;
    } else if ((al_equal(rt, 1n) && al_truthy(xaFnReturnsRawI64P(hname, mod)))) {
      return 0n;
    } else {
      return rt;
    }
  } else {
    const hname_2 = xaBiName(hname);
    if ((xaBuiltinInfo(hname_2) === null)) {
      return 0n;
    } else {
      const argc = xaListLen(args);
      const prt = xaExprTypePoly(hname_2, args, argc, ctx, mod);
      if ((al_bool((prt === null)) === null)) {
        return prt;
      } else if ((al_equal(hname_2, "cons") && al_equal(argc, 2n))) {
        return "pair";
      } else if ((al_equal(hname_2, "list") && (argc > 0n))) {
        return "list";
      } else if (al_equal(hname_2, "vec")) {
        if ((argc >= 1n)) {
          return xaExprTypeVec(args, ctx, mod);
        } else {
          return "vec";
        }
      } else if ((al_equal(hname_2, "vec-set") && (argc >= 1n))) {
        return xaExprTypeVecset(args, ctx, mod);
      } else if ((al_equal(hname_2, "f64-vec-set") && al_equal(argc, 3n))) {
        return "f64-vec";
      } else if ((al_equal(hname_2, "vec-ref") &&
        al_equal(argc, 2n) &&
        numberp(nth(1n, args)) &&
        (nth(1n, args) >= 1n))) {
        return xaExprTypeVecref(head(args), nth(1n, args), ctx, mod);
      } else if (al_equal(hname_2, "f64->int")) {
        return 0n;
      } else if ((al_equal(argc, 2n) && (al_equal(hname_2, "/") || al_equal(hname_2, "mod")))) {
        if (al_truthy(xaExprFixnumDivmodP(args, ctx, mod))) {
          return 1n;
        } else {
          const rt = xaTypBuiltinRet(hname_2, argc);
          if ((rt === null)) {
            return 0n;
          } else {
            return rt;
          }
        }
      } else {
        const rt = xaTypBuiltinRet(hname_2, argc);
        if (((!(rt === null)) && (!(al_equal(rt, 0n))))) {
          return rt;
        } else if (al_truthy(xaExprFixnumBuiltinP(hname_2, args, argc, ctx, mod))) {
          return 1n;
        } else {
          return 0n;
        }
      }
    }
  }
}

/** Infer the static type of `(if ...)` when both then and else branches agree on the exact same type. */
export function xaExprTypeIf(args: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(xaListLen(args), 3n)) {
    const t1 = xaExprType(nth(1n, args), ctx, mod);
    const t2 = xaExprType(nth(2n, args), ctx, mod);
    if (al_equal(t1, t2)) {
      return t1;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Join branch result types across `cond` clauses, requiring a catch-all clause and identical non-dynamic branch types. */
export function xaExprTypeCondLoop(cls: unknown, acc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return 0n;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (tail(cl) === null))) {
      return 0n;
    } else {
      const tst = head(cl);
      const bty = xaExprType(xaTypeLastExpr(tail(cl)), ctx, mod);
      if (al_equal(bty, 0n)) {
        return 0n;
      } else {
        const nacc = (al_equal(acc, -1n) ? bty : (al_equal(acc, bty) ? acc : 0n));
        if (al_equal(nacc, 0n)) {
          return 0n;
        } else if (((al_equal(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) === null)) ||
          (al_equal(tst, sym("else")) && al_truthy(xaCgKwFreeP("else", ctx, mod))) ||
          (al_equal(tst, sym("otherwise")) && al_truthy(xaCgKwFreeP("otherwise", ctx, mod))))) {
          return nacc;
        } else {
          return xaExprTypeCondLoop(tail(cls), nacc, ctx, mod);
        }
      }
    }
  }
}

/** Entry point to infer a uniform static result type for a `cond` expression. */
export function xaExprTypeCond(cls: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return 0n;
  } else {
    return xaExprTypeCondLoop(cls, -1n, ctx, mod);
  }
}

/** Flow-sensitive static expression type inferrer returning `1` (fixnum), type-name string, or `0` (dynamic/unknown). */
export function xaExprType(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return 0n;
  } else if (f64p(expr)) {
    return "f64";
  } else if (numberp(expr)) {
    if (al_truthy(xaFixnumFits(expr))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (stringp(expr)) {
    return "str";
  } else if (symbolp(expr)) {
    const vname = String(expr);
    if ((xaLexLookup(vname, xaFnctxXfcenv(ctx)) === null)) {
      return 0n;
    } else {
      const hit = xaLexLookup(vname, xaFnctxXfcfix(ctx));
      if ((hit === null)) {
        return 0n;
      } else {
        return hit;
      }
    }
  } else if ((pairp(expr) === null)) {
    return 0n;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) === null)) {
      return 0n;
    } else {
      const hname = String(hd);
      const args = tail(expr);
      if (al_equal(hname, "quote")) {
        if (pairp(args)) {
          return xaExprTypeQval(head(args));
        } else {
          return 0n;
        }
      } else if (al_equal(hname, "__xa_vec_lit")) {
        return "vec";
      } else if (al_equal(hname, "if")) {
        return xaExprTypeIf(args, ctx, mod);
      } else if (al_equal(hname, "cond")) {
        return xaExprTypeCond(args, ctx, mod);
      } else if ((al_equal(hname, "progn") || al_equal(hname, "with-arena"))) {
        if ((args === null)) {
          return 0n;
        } else {
          return xaExprType(xaTypeLastExpr(args), ctx, mod);
        }
      } else if (al_equal(hname, "__xa_uniq")) {
        if (pairp(tail(args))) {
          return xaExprType(nth(1n, args), ctx, mod);
        } else {
          return 0n;
        }
      } else if (al_equal(hname, "let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return 0n;
        } else {
          const ctx2 = xaExprTypeBindLet(head(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod);
          return xaExprType(xaTypeLastExpr(tail(args)), ctx2, mod);
        }
      } else if (al_equal(hname, "let*")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return 0n;
        } else {
          const ctx2 = xaExprTypeBindLetstar(head(args), ctx, mod);
          return xaExprType(xaTypeLastExpr(tail(args)), ctx2, mod);
        }
      } else {
        return xaExprTypeCall(hname, args, ctx, mod);
      }
    }
  }
}

/** Determine whether a builtin call is guaranteed to return a tagged fixnum (never promoting to a bignum). */
export function xaExprFixnumBuiltinP(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(argc, 1n) && (al_equal(hname, "string-length") || al_equal(hname, "len")))) {
    return true;
  } else if ((al_equal(argc, 1n) && al_equal(hname, "char-code"))) {
    return true;
  } else if ((al_equal(argc, 1n) && al_equal(hname, "length"))) {
    return true;
  } else if ((al_equal(argc, 1n) && al_equal(hname, "vec-len"))) {
    return true;
  } else if ((al_equal(argc, 1n) &&
    (al_equal(hname, "map-len") ||
      al_equal(hname, "i64-vec-len") ||
      al_equal(hname, "f32-vec-len") ||
      al_equal(hname, "i32-vec-len") ||
      al_equal(hname, "u8-vec-len") ||
      al_equal(hname, "u8-vec-sum")))) {
    return true;
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hname, "char-code-at") ||
      al_equal(hname, "byte") ||
      al_equal(hname, "bytes-u32-at") ||
      al_equal(hname, "i32-vec-ref") ||
      al_equal(hname, "u8-vec-ref")))) {
    return true;
  } else if ((al_equal(argc, 2n) && al_equal(hname, "at"))) {
    return al_equal(xaExprTypeAt(args, ctx, mod), 1n);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "int"))) {
    return al_equal(xaExprTypeInt(args, ctx, mod), 1n);
  } else if ((al_equal(argc, 3n) && (al_equal(hname, "string-find") || al_equal(hname, "u8-vec-find")))) {
    return true;
  } else if ((al_equal(hname, "fx+") ||
    al_equal(hname, "fx-") ||
    al_equal(hname, "fx*") ||
    al_equal(hname, "fx/") ||
    al_equal(hname, "fxmod"))) {
    return true;
  } else if ((al_equal(hname, "fxand") ||
    al_equal(hname, "fxor") ||
    al_equal(hname, "fxxor") ||
    al_equal(hname, "fxshl") ||
    al_equal(hname, "fxshr"))) {
    return true;
  } else if ((al_equal(hname, "bytes-skip-ws") ||
    al_equal(hname, "bytes-scan-atom") ||
    al_equal(hname, "bytes-find-byte") ||
    al_equal(hname, "slice-len") ||
    al_equal(hname, "slice-ref") ||
    al_equal(hname, "f64-vec-len") ||
    al_truthy(null))) {
    return true;
  } else if ((al_equal(hname, "f64->int") || al_equal(hname, "__xa_raw_i64_ref"))) {
    return null;
  } else if ((al_equal(argc, 2n) && al_equal(hname, "/"))) {
    return xaExprFixnumDivmodP(args, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "mod"))) {
    return xaExprFixnumDivmodP(args, ctx, mod);
  } else if ((al_equal(argc, 2n) &&
    al_equal(hname, "vec-ref") &&
    numberp(nth(1n, args)) &&
    (nth(1n, args) >= 1n))) {
    return (
      al_bool((xaRawI64StructP(xaExprType(head(args), ctx, mod), mod) === null)) &&
      al_equal(xaExprTypeVecref(head(args), nth(1n, args), ctx, mod), 1n)
    );
  } else {
    return al_equal(xaTypBuiltinRet(hname, argc), 1n);
  }
}

/** Predicate checking whether an expression is statically guaranteed to evaluate to a tagged fixnum. */
export function xaExprFixnumP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (numberp(expr)) {
    return xaFixnumFits(expr);
  } else if (symbolp(expr)) {
    return al_equal(xaLexLookup(String(expr), xaFnctxXfcfix(ctx)), 1n);
  } else if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) === null)) {
      return null;
    } else {
      const hname = String(hd);
      if (al_equal(hname, "quote")) {
        return xaExprFixnumQvalP(nth(1n, expr));
      } else if ((al_equal(hname, "if") ||
        al_equal(hname, "cond") ||
        al_equal(hname, "let") ||
        al_equal(hname, "let*") ||
        al_equal(hname, "progn") ||
        al_equal(hname, "with-arena") ||
        al_equal(hname, "__xa_uniq"))) {
        return al_equal(xaExprType(expr, ctx, mod), 1n);
      } else if ((al_bool((xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)) === null)) {
        return null;
      } else if (al_truthy(xaSbHasP(hname, xaCmodXcmfuns(mod)))) {
        return (al_equal(xaTypFnRet(hname, mod), 1n) && al_bool((xaFnReturnsRawI64P(hname, mod) === null)));
      } else {
        const hname_2 = xaBiName(hname);
        if ((xaBuiltinInfo(hname_2) === null)) {
          return null;
        } else {
          const args = tail(expr);
          return xaExprFixnumBuiltinP(hname_2, args, xaListLen(args), ctx, mod);
        }
      }
    }
  }
}

/** Check whether a quoted datum is a number that fits within the tagged fixnum range. */
export function xaExprFixnumQvalP(qv: unknown): unknown {
  if (numberp(qv)) {
    return xaFixnumFits(qv);
  } else {
    return null;
  }
}

/** Prove `(/ a d)` or `(mod a d)` stays a fixnum when `a` is a fixnum and `d` is a positive 32-bit integer literal. */
export function xaExprFixnumDivmodP(args: unknown, ctx: unknown, mod: unknown): unknown {
  const d = nth(1n, args);
  if ((numberp(d) === null)) {
    return null;
  } else if (((d < 1n) || (d > 2147483647n))) {
    return null;
  } else {
    return xaExprFixnumP(head(args), ctx, mod);
  }
}

/** Compute the static type entry to record for a new binding, conservatively returning `0` for boxed or mutable variables. */
export function xaFixFlag(isbox: unknown, ismut: unknown, rhs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(isbox) || al_truthy(ismut))) {
    return 0n;
  } else {
    return xaExprType(rhs, ctx, mod);
  }
}

/** Map callee-saved register ids (`rbx`=3, `r14`=14, `r15`=15) to their 3-bit liveness bitmask positions. */
export function xaO2RegBit(r: bigint): bigint {
  if (al_equal(r, 3n)) {
    return 1n;
  } else if (al_equal(r, 14n)) {
    return 2n;
  } else if (al_equal(r, 15n)) {
    return 4n;
  } else {
    return 0n;
  }
}

/** Membership test for an integer register id in a list. */
export function xaIntInListP(x: bigint, xs: XaCompExprRegList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), x)) {
    return true;
  } else {
    return xaIntInListP(x, tail(xs));
  }
}

/** Compute the bitmask of callee-saved registers (`rbx`/`r14`/`r15`) holding lexical variables still referenced in remaining expressions. */
export function xaO2LiveRegMask(env: unknown, remexprs: unknown, seen: unknown, mask: unknown): unknown {
  if ((env === null)) {
    return mask;
  } else if (al_equal(mask, 7n)) {
    return 7n;
  } else {
    const ent = head(env);
    const vname = head(ent);
    if ((stringp(vname) === null)) {
      const loc = tail(ent);
      if (al_equal(head(loc), 0n)) {
        return xaO2LiveRegMask(tail(env), remexprs, seen, (mask | xaO2RegBit(nth(1n, loc))));
      } else {
        return xaO2LiveRegMask(tail(env), remexprs, seen, mask);
      }
    } else if ((al_bool((xaAvlGet(vname, seen) === null)) === null)) {
      return xaO2LiveRegMask(tail(env), remexprs, seen, mask);
    } else {
      const nseen = xaAvlPut(vname, true, seen);
      const loc = tail(ent);
      if (al_equal(head(loc), 0n)) {
        const bit = xaO2RegBit(nth(1n, loc));
        if (((!(al_equal(bit, 0n))) && al_truthy(xaExprsUseVarP(remexprs, vname)))) {
          return xaO2LiveRegMask(tail(env), remexprs, nseen, (mask | bit));
        } else {
          return xaO2LiveRegMask(tail(env), remexprs, nseen, mask);
        }
      } else {
        return xaO2LiveRegMask(tail(env), remexprs, nseen, mask);
      }
    }
  }
}

/** Append callee-saved registers not present in the live bitmask to the available free-register pool. */
export function xaO2AddDeadRegs(cands: XaCompExprRegList, mask: bigint, freeregs: XaCompExprRegList, acc: XaCompExprRegList): XaCompExprRegList {
  if ((cands === null)) {
    return xaAppendFast(freeregs, reverse(acc));
  } else {
    const r = head(cands);
    const bit = xaO2RegBit(r);
    if ((al_equal((mask & bit), 0n) && (xaIntInListP(r, freeregs) === null))) {
      return xaO2AddDeadRegs(tail(cands), mask, freeregs, cons(r, acc));
    } else {
      return xaO2AddDeadRegs(tail(cands), mask, freeregs, acc);
    }
  }
}

/** Reclaim dead callee-saved registers for reuse in `-O2` tail-position `let` bindings, respecting an already-claimed mask. */
export function xaO2ReclaimTailRegsMask(env: unknown, freeregs: unknown, remexprs: unknown, initmask: unknown): unknown {
  const mask = xaO2LiveRegMask(env, remexprs, null, initmask);
  if (al_equal(mask, 7n)) {
    return freeregs;
  } else {
    return xaO2AddDeadRegs([3n, 14n, 15n], mask, freeregs, null);
  }
}

/** Reclaim dead callee-saved registers with an empty initial reserved mask. */
export function xaO2ReclaimTailRegs(env: unknown, freeregs: unknown, remExprs: unknown): unknown {
  return xaO2ReclaimTailRegsMask(env, freeregs, remExprs, 0n);
}

/** Collect the register bitmask already assigned to earlier bindings in an in-progress `let` accumulator. */
export function xaO2AccRegMask(acc: unknown, mask: unknown): unknown {
  if ((acc === null)) {
    return mask;
  } else {
    const loc = nth(1n, head(acc));
    if (al_equal(head(loc), 0n)) {
      return xaO2AccRegMask(tail(acc), (mask | xaO2RegBit(nth(1n, loc))));
    } else {
      return xaO2AccRegMask(tail(acc), mask);
    }
  }
}

/** Extract the RHS expressions from a list of `let` binding pairs for liveness and call-free analysis. */
export function xaBndsRhss(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    return xaBndsRhss(tail(bnds), cons(nth(1n, head(bnds)), acc));
  }
}

/** Return a copy of the function context with an updated free callee-saved register list. */
export function xaCtxWithFreeregs(ctx: unknown, freeregs: unknown): unknown {
  return xaFnctxUpd(ctx, _freeregs, freeregs);
}

/** Return a copy of the function context with an updated lexical environment alist. */
export function xaCtxWithEnv(ctx: unknown, env: unknown): unknown {
  return xaFnctxUpd(ctx, _env, env);
}

/** Check whether every field type in a struct descriptor is `f64`. */
export function xaAllEqF64P(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if (al_equal(head(ts), "f64")) {
    return xaAllEqF64P(tail(ts));
  } else {
    return null;
  }
}

/** Predicate identifying non-generic structs with 1-6 all-`f64` fields eligible for unboxed raw-f64 representation. */
export function xaRawF64StructP(sname: unknown, mod: unknown): unknown {
  if (((stringp(sname) === null) || al_truthy(xaTypStructGenericP(sname, mod)))) {
    return null;
  } else {
    const rec = xaTypStructRec(sname, mod);
    if ((rec === null)) {
      return null;
    } else {
      const nf = head(rec);
      if (((nf >= 1n) && (nf <= 6n))) {
        return xaAllEqF64P(tail(rec));
      } else {
        return null;
      }
    }
  }
}

/** Check whether every field type in a struct descriptor is fixnum (`1`) or `i64`. */
export function xaAllEqI64P(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if ((al_equal(head(ts), 1n) || al_equal(head(ts), "i64"))) {
    return xaAllEqI64P(tail(ts));
  } else {
    return null;
  }
}

/** Predicate identifying non-generic structs with 1-6 all-`i64` fields eligible for unboxed raw-i64 representation. */
export function xaRawI64StructP(sname: unknown, mod: unknown): unknown {
  if (((stringp(sname) === null) || al_truthy(xaTypStructGenericP(sname, mod)))) {
    return null;
  } else {
    const rec = xaTypStructRec(sname, mod);
    if ((rec === null)) {
      return null;
    } else {
      const nf = head(rec);
      if (((nf >= 1n) && (nf <= 6n))) {
        return xaAllEqI64P(tail(rec));
      } else {
        return null;
      }
    }
  }
}

/** Check whether a struct type uses either the raw all-f64 or raw all-i64 unboxed heap layout. */
export function xaRawStructP(sname: unknown, mod: unknown): unknown {
  return al_or(xaRawF64StructP(sname, mod), () => xaRawI64StructP(sname, mod));
}

/** Check whether a type name denotes a registered algebraic data type (`data`). */
export function xaAdtTypeP(ty: unknown, mod: unknown): unknown {
  if (stringp(ty)) {
    return al_bool((al_bool((xaTypDataRec(ty, mod) === null)) === null));
  } else {
    return null;
  }
}

/** Check whether a type is a tagged vector-backed aggregate (ADT or non-raw struct) supporting inline vector length/field ops. */
export function xaBoxedVecTypeP(ty: unknown, mod: unknown): unknown {
  if ((stringp(ty) === null)) {
    return null;
  } else if (al_truthy(xaAdtTypeP(ty, mod))) {
    return true;
  } else {
    return (numberp(xaTypStructNf(ty, mod)) && al_bool((xaRawStructP(ty, mod) === null)));
  }
}

/** Check whether any active lexical binding in an environment currently occupies a specific register. */
export function xaEnvUsesRegP(env: unknown, r: unknown): unknown {
  if ((env === null)) {
    return null;
  } else {
    const loc = tail(head(env));
    if ((al_equal(head(loc), 0n) && al_equal(nth(1n, loc), r))) {
      return true;
    } else {
      return xaEnvUsesRegP(tail(env), r);
    }
  }
}

/** Compare two lexical location tuples `(kind index extra)` for equality. */
export function xaLocEqP(l1: unknown, l2: unknown): unknown {
  return (
    al_equal(head(l1), head(l2)) &&
    (al_equal(nth(1n, l1), nth(1n, l2)) && al_equal(nth(2n, l1), nth(2n, l2)))
  );
}

/** Pick the first unused caller-saved scratch register from `r8`, `r9`, `r11` for a call-free `-O2` binding. */
export function xaO2PickScratchReg(env: unknown): unknown {
  if ((xaEnvUsesRegP(env, 8n) === null)) {
    return 8n;
  } else if ((xaEnvUsesRegP(env, 9n) === null)) {
    return 9n;
  } else if ((xaEnvUsesRegP(env, 11n) === null)) {
    return 11n;
  } else {
    return null;
  }
}

/** Check whether an expression is a non-negative fixnum literal (used to know whether `char-code-at` needs dynamic register `r8`). */
export function xaO2NonnegFixlitP(expr: unknown): unknown {
  return (numberp(expr) ? ((expr >= 0n) ? xaFixnumFits(expr) : null) : null);
}

/** Tag worklist `(expr . ctx)` items as non-tail for the extended call-free/self-TCO analyzer. */
export function xaO2CfWrapNontail(items: unknown, rem: unknown): unknown {
  if ((items === null)) {
    return rem;
  } else {
    const it = head(items);
    return xaO2CfWrapNontail(tail(items), cons([head(it), tail(it), null], rem));
  }
}

/** Push a list of non-tail expressions onto the extended call-free analysis worklist. */
export function xaO2Cf2PushNontail(es: unknown, ctx: unknown, wl: unknown): unknown {
  if ((es === null)) {
    return wl;
  } else {
    return xaO2Cf2PushNontail(tail(es), ctx, cons([head(es), ctx, null], wl));
  }
}

/** Push an expression sequence onto the extended call-free worklist, preserving tail flag only on the final expression. */
export function xaO2Cf2PushSeq(es: unknown, ctx: unknown, tail_2: unknown, wl: unknown): unknown {
  if ((es === null)) {
    return wl;
  } else if ((tail(es) === null)) {
    return cons([head(es), ctx, tail_2], wl);
  } else {
    return xaO2Cf2PushSeq(tail(es), ctx, tail_2, cons([head(es), ctx, null], wl));
  }
}

/** Push parallel `let` binding RHS expressions as non-tail items onto the extended call-free worklist. */
export function xaO2Cf2PushBnds(bnds: unknown, ctx: unknown, wl: unknown): unknown {
  if ((bnds === null)) {
    return cons(true, wl);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null) || (pairp(tail(b)) === null))) {
      return null;
    } else {
      return xaO2Cf2PushBnds(tail(bnds), ctx, cons([nth(1n, b), ctx, null], wl));
    }
  }
}

/** Walk `let*` bindings for extended call-free analysis, threading inferred types while queuing each RHS. */
export function xaO2Cf2LetstarStep(bnds: unknown, curctx: unknown, mod: unknown, wl: unknown): unknown {
  if ((bnds === null)) {
    return cons(curctx, wl);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null) || (pairp(tail(b)) === null))) {
      return null;
    } else {
      const vn = String(head(b));
      const ismut = al_bool((al_bool((xaAvlGet(vn, xaFnctxXfcmut(curctx)) === null)) === null));
      const vt = (al_truthy(ismut) ? 0n : xaExprType(nth(1n, b), curctx, mod));
      const nenv = cons(cons(vn, [0n, 0n, 0n]), xaFnctxXfcenv(curctx));
      const nfix = cons(cons(vn, vt), xaFnctxXfcfix(curctx));
      const nctx = xaCtxWithFix(xaCtxWithEnv(curctx, nenv), nfix);
      return xaO2Cf2LetstarStep(tail(bnds), nctx, mod, cons([nth(1n, b), curctx, null], wl));
    }
  }
}

/** Queue all tests and clause bodies of a `cond` expression onto the extended call-free worklist. */
export function xaO2Cf2CondLoop(cls: unknown, ctx: unknown, tail_2: unknown, wl: unknown): unknown {
  if ((cls === null)) {
    return cons(true, wl);
  } else if ((pairp(cls) === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const tst = head(cl);
      const isdef = xaCondIsDefaultP(tst, xaLexLookup("t", xaFnctxXfcenv(ctx)));
      const wl1 = (al_truthy(isdef) ? wl : cons([tst, ctx, null], wl));
      return xaO2Cf2CondLoop(tail(cls), ctx, tail_2, xaO2Cf2PushSeq(tail(cl), ctx, tail_2, wl1));
    }
  }
}

/** Validate that a `case` form uses only immediate/symbol datums and queue its clause bodies for extended call-free analysis. */
export function xaO2Cf2CaseLoop(cls: unknown, ctx: unknown, tail_2: unknown, wl: unknown): unknown {
  if ((cls === null)) {
    return cons(true, wl);
  } else if ((pairp(cls) === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const hd = head(cl);
      if (al_truthy(xaCaseIsDefHeadP(hd))) {
        return xaO2Cf2CaseLoop(tail(cls), ctx, tail_2, xaO2Cf2PushSeq(tail(cl), ctx, tail_2, wl));
      } else if ((xaO2CfCaseDatumsP(xaCaseNormDatums(hd)) === null)) {
        return null;
      } else {
        return xaO2Cf2CaseLoop(tail(cls), ctx, tail_2, xaO2Cf2PushSeq(tail(cl), ctx, tail_2, wl));
      }
    }
  }
}

/** Check whether a builtin compiles without clobbering caller-saved scratch registers, flagging `'dyn-cca` when `r8` is needed. */
export function xaO2Cf2Builtin(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown, allowcca: unknown, mode: unknown, rem: unknown): unknown {
  const br = xaO2CfBuiltinP(hname, args, argc, ctx, mod, null);
  if ((al_bool((br === null)) === null)) {
    return cons(mode, xaO2CfWrapNontail(tail(br), rem));
  } else if ((al_truthy(allowcca) &&
    al_equal(argc, 2n) &&
    (al_equal(hname, "byte") || al_equal(hname, "char-code-at") || al_equal(hname, "at")) &&
    al_equal(xaExprType(head(args), ctx, mod), "str") &&
    al_truthy(xaExprFixnumP(nth(1n, args), ctx, mod)))) {
    const nmode = (al_truthy(xaO2NonnegFixlitP(nth(1n, args))) ? mode : sym("dyn-cca"));
    return cons(nmode, cons([head(args), ctx, null], cons([nth(1n, args), ctx, null], rem)));
  } else {
    return null;
  }
}

/** Check whether any binding in a `let`/`let*` list requires a heap-allocated mutable/captured cell. */
export function xaBndsAnyBoxedP(bnds: unknown, boxed: unknown): unknown {
  if (((bnds === null) || (boxed === null))) {
    return null;
  } else if ((pairp(bnds) === null)) {
    return true;
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null))) {
      return true;
    } else if ((al_bool((xaAvlGet(String(head(b)), boxed) === null)) === null)) {
      return true;
    } else {
      return xaBndsAnyBoxedP(tail(bnds), boxed);
    }
  }
}

/** Check whether any accumulated `let` binding requires heap boxing. */
export function xaAccAnyBoxedP(acc: unknown, boxed: unknown): unknown {
  if (((acc === null) || (boxed === null))) {
    return null;
  } else if ((al_bool((xaAvlGet(head(head(acc)), boxed) === null)) === null)) {
    return true;
  } else {
    return xaAccAnyBoxedP(tail(acc), boxed);
  }
}

/** Extended call-free worklist analyzer proving a region (including self tail-loops) makes no runtime calls that clobber scratch regs. */
export function xaO2CfExtLoop(wl: unknown, selffn: unknown, allowcca: unknown, mod: unknown, mode: unknown): unknown {
  if ((wl === null)) {
    return mode;
  } else {
    const item = head(wl);
    const rem = tail(wl);
    const expr = nth(0n, item);
    const ctx = nth(1n, item);
    const tail_2 = nth(2n, item);
    if (((expr === null) || numberp(expr) || stringp(expr))) {
      return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode);
    } else if (symbolp(expr)) {
      const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
      if (((al_bool((loc === null)) === null) && al_equal(head(loc), 3n))) {
        return null;
      } else {
        return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode);
    } else {
      const hd = head(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hname = String(hd);
        const args = tail(expr);
        if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
          return xaO2CfExtLoop(rem, selffn, allowcca, mod, mode);
        } else if (al_equal(hname, "__xa_uniq")) {
          return xaO2CfExtLoop((pairp(tail(args)) ? cons([nth(1n, args), ctx, tail_2], rem) : rem), selffn, allowcca, mod, mode);
        } else if ((al_equal(hname, "and") || al_equal(hname, "or") || al_equal(hname, "progn"))) {
          return xaO2CfExtLoop(xaO2Cf2PushSeq(args, ctx, tail_2, rem), selffn, allowcca, mod, mode);
        } else if (al_equal(hname, "if")) {
          const argc = xaListLen(args);
          if (((argc < 2n) || (argc > 3n))) {
            return null;
          } else {
            const ctxThn = xaNarrowCtxForTest(head(args), ctx, mod);
            const wl1 = cons([head(args), ctx, null], cons([nth(1n, args), ctxThn, tail_2], rem));
            const wl2 = (al_equal(argc, 3n) ? cons([nth(2n, args), ctx, tail_2], wl1) : wl1);
            return xaO2CfExtLoop(wl2, selffn, allowcca, mod, mode);
          }
        } else if (al_equal(hname, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            al_truthy(xaBndsAnyBoxedP(head(args), xaFnctxXfcboxed(ctx))))) {
            return null;
          } else {
            const pr = xaO2Cf2PushBnds(head(args), ctx, rem);
            if ((pr === null)) {
              return null;
            } else {
              const ctx2 = xaExprTypeBindLet(head(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod);
              return xaO2CfExtLoop(xaO2Cf2PushSeq(tail(args), ctx2, tail_2, tail(pr)), selffn, allowcca, mod, mode);
            }
          }
        } else if (al_equal(hname, "let*")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            al_truthy(xaBndsAnyBoxedP(head(args), xaFnctxXfcboxed(ctx))))) {
            return null;
          } else {
            const pr = xaO2Cf2LetstarStep(head(args), ctx, mod, rem);
            if ((pr === null)) {
              return null;
            } else {
              return xaO2CfExtLoop(xaO2Cf2PushSeq(tail(args), head(pr), tail_2, tail(pr)), selffn, allowcca, mod, mode);
            }
          }
        } else if (al_equal(hname, "cond")) {
          const pr = xaO2Cf2CondLoop(args, ctx, tail_2, rem);
          if ((pr === null)) {
            return null;
          } else {
            return xaO2CfExtLoop(tail(pr), selffn, allowcca, mod, mode);
          }
        } else if (al_equal(hname, "case")) {
          if ((pairp(args) === null)) {
            return null;
          } else {
            const pr = xaO2Cf2CaseLoop(tail(args), ctx, tail_2, cons([head(args), ctx, null], rem));
            if ((pr === null)) {
              return null;
            } else {
              return xaO2CfExtLoop(tail(pr), selffn, allowcca, mod, mode);
            }
          }
        } else if ((al_equal(hname, "values") &&
          al_equal(tail_2, true) &&
          (xaListLen(args) <= 8n) &&
          (xaLexLookup("values", xaFnctxXfcenv(ctx)) === null))) {
          return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode);
        } else {
          const argc = xaListLen(args);
          if (((al_len(selffn) > 0n) &&
            al_equal(hname, selffn) &&
            al_equal(tail_2, true) &&
            (xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null) &&
            al_equal(argc, xaListLen(xaFnctxXfcparams(ctx))))) {
            return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode);
          } else if ((al_equal(tail_2, true) &&
            al_equal(xaFnctxXfcinlinedepth(ctx), 0n) &&
            al_equal(xaCgArenaDepth(ctx), 0n) &&
            (xaCmodXcmprof(mod) === null) &&
            (xaFnctxXfcleaf(ctx) === null) &&
            (xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null) &&
            al_truthy((() => {
              const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
              return (
                al_bool((!(frec === null))) &&
                (
                  al_equal(argc, nth(1n, frec)) &&
                  (
                    al_bool((xaO2FnF64abiP(hname, mod) === null)) &&
                    (
                      al_equal(xaCmodDeclaredRetcnt(hname, mod), 1n) ||
                      al_bool((xaSbGet(hname, xaCmodXcminline(mod)) === null))
                    )
                  )
                )
              );
            })()))) {
            return xaO2CfExtLoop(xaO2Cf2PushNontail(args, ctx, rem), selffn, allowcca, mod, mode);
          } else if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
            return null;
          } else {
            const br = xaO2Cf2Builtin(hname, args, argc, ctx, mod, allowcca, mode, rem);
            if ((br === null)) {
              return null;
            } else {
              return xaO2CfExtLoop(tail(br), selffn, allowcca, mod, head(br));
            }
          }
        }
      }
    }
  }
}

/** Return the extended register pool (`rbx/r14/r15` plus caller-saved `r11/r9/[r8]`) safe to allocate in a call-free self-TCO loop. */
export function xaO2CfLoopExtRegs(fname: unknown, body: unknown, ctx: unknown, mod: unknown): unknown {
  const res = xaO2CfExtLoop(xaO2Cf2PushSeq(body, ctx, true, null), fname, true, mod, sym("safe"));
  if ((res === null)) {
    return null;
  } else if (al_equal(res, sym("dyn-cca"))) {
    return [3n, 14n, 15n, 11n, 9n];
  } else {
    return [3n, 14n, 15n, 11n, 9n, 8n];
  }
}

/** Push expressions with a shared context onto the basic call-free analysis worklist. */
export function xaO2CfPushList<A, B>(es: readonly A[], ctx: B, wl: XaCompExprPairList<A, B>): XaCompExprPairList<A, B> {
  if ((es === null)) {
    return wl;
  } else {
    return xaO2CfPushList(tail(es), ctx, cons(cons(head(es), ctx), wl));
  }
}

/** Push `let` binding RHS expressions onto the basic call-free analysis worklist. */
export function xaO2CfPushBnds(bnds: unknown, ctx: unknown, wl: unknown): unknown {
  if ((bnds === null)) {
    return cons(true, wl);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null) || (pairp(tail(b)) === null))) {
      return null;
    } else {
      return xaO2CfPushBnds(tail(bnds), ctx, cons(cons(nth(1n, b), ctx), wl));
    }
  }
}

/** Thread static types through `let*` bindings while queuing RHS forms for basic call-free analysis. */
export function xaO2CfLetstarStep(bnds: unknown, curctx: unknown, mod: unknown, wl: unknown): unknown {
  if ((bnds === null)) {
    return cons(curctx, wl);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null) || (pairp(tail(b)) === null))) {
      return null;
    } else {
      const vn = String(head(b));
      const ismut = al_bool((al_bool((xaAvlGet(vn, xaFnctxXfcmut(curctx)) === null)) === null));
      const vt = (al_truthy(ismut) ? 0n : xaExprType(nth(1n, b), curctx, mod));
      const nenv = cons(cons(vn, [0n, 0n, 0n]), xaFnctxXfcenv(curctx));
      const nfix = cons(cons(vn, vt), xaFnctxXfcfix(curctx));
      const nctx = xaCtxWithFix(xaCtxWithEnv(curctx, nenv), nfix);
      return xaO2CfLetstarStep(tail(bnds), nctx, mod, cons(cons(nth(1n, b), curctx), wl));
    }
  }
}

/** Queue non-default `cond` tests and clause bodies onto the basic call-free analysis worklist. */
export function xaO2CfCondLoop(cls: unknown, ctx: unknown, wl: unknown): unknown {
  if ((cls === null)) {
    return cons(true, wl);
  } else if ((pairp(cls) === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const tst = head(cl);
      const isdef = xaCondIsDefaultP(tst, xaLexLookup("t", xaFnctxXfcenv(ctx)));
      const wl1 = (al_truthy(isdef) ? wl : cons(cons(tst, ctx), wl));
      return xaO2CfCondLoop(tail(cls), ctx, xaO2CfPushList(tail(cl), ctx, wl1));
    }
  }
}

/** Verify that all `case` datums are nil, symbols, or fixnums so comparison needs no runtime helper call. */
export function xaO2CfCaseDatumsP(ds: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if ((pairp(ds) === null)) {
    return null;
  } else {
    const d = head(ds);
    if (((d === null) || symbolp(d) || (numberp(d) && al_truthy(xaFixnumFits(d))))) {
      return xaO2CfCaseDatumsP(tail(ds));
    } else {
      return null;
    }
  }
}

/** Validate `case` datums and queue clause bodies for basic call-free analysis. */
export function xaO2CfCaseLoop(cls: unknown, ctx: unknown, wl: unknown): unknown {
  if ((cls === null)) {
    return cons(true, wl);
  } else if ((pairp(cls) === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return null;
    } else {
      const hd = head(cl);
      if (al_truthy(xaCaseIsDefHeadP(hd))) {
        return xaO2CfCaseLoop(tail(cls), ctx, xaO2CfPushList(tail(cl), ctx, wl));
      } else if ((xaO2CfCaseDatumsP(xaCaseNormDatums(hd)) === null)) {
        return null;
      } else {
        return xaO2CfCaseLoop(tail(cls), ctx, xaO2CfPushList(tail(cl), ctx, wl));
      }
    }
  }
}

/** Recognize fixnum arithmetic, comparison, and bitwise builtins that emit inline instructions with no runtime calls. */
export function xaO2CfFxopP(hname: unknown, argc: unknown): unknown {
  if ((al_equal(hname, "fx-") && (al_equal(argc, 1n) || al_equal(argc, 2n)))) {
    return true;
  } else if ((!(al_equal(argc, 2n)))) {
    return null;
  } else {
    return (
      al_equal(hname, "fx+") ||
      (
        al_equal(hname, "fx*") ||
        (
          al_equal(hname, "fx<") ||
          (
            al_equal(hname, "fx<=") ||
            (
              al_equal(hname, "fx>") ||
              (
                al_equal(hname, "fx>=") ||
                (
                  al_equal(hname, "fx=") ||
                  (
                    al_equal(hname, "fxand") ||
                    (
                      al_equal(hname, "fxor") ||
                      (al_equal(hname, "fxxor") || (al_equal(hname, "fxshl") || al_equal(hname, "fxshr")))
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
}

/** Recognize inline type-predicate builtins that never emit runtime calls. */
export function xaO2CfPredP(hname: unknown): unknown {
  return (
    al_equal(hname, "null") ||
    (
      al_equal(hname, "not") ||
      (
        al_equal(hname, "pairp") ||
        (
          al_equal(hname, "symbolp") ||
          (
            al_equal(hname, "stringp") ||
            (
              al_equal(hname, "numberp") ||
              (
                al_equal(hname, "vecp") ||
                (
                  al_equal(hname, "mapp") ||
                  (
                    al_equal(hname, "slicep") ||
                    (
                      al_equal(hname, "f64p") ||
                      (
                        al_equal(hname, "f64-vecp") ||
                        (
                          al_equal(hname, "i64-vecp") ||
                          (al_equal(hname, "f32-vecp") || (al_equal(hname, "i32-vecp") || al_equal(hname, "u8-vecp")))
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

/** Queue arguments of a fixnum builtin for call-free analysis, unwrapping zero-call terminal typed `i64-vec` loads. */
export function xaO2CfPushFxargs(args: unknown, argc: unknown, ctx: unknown, mod: unknown, wl: unknown): unknown {
  if (al_equal(argc, 1n)) {
    const e1 = head(args);
    if (al_truthy(xaO2TypedI64vecrefP(e1, ctx, mod))) {
      return xaO2CfPushList(tail(e1), ctx, wl);
    } else {
      return cons(cons(e1, ctx), wl);
    }
  } else {
    const e1 = head(args);
    const e2 = nth(1n, args);
    const wl1 = (
      al_truthy(xaO2TypedI64vecrefP(e2, ctx, mod))
        ? xaO2CfPushList(tail(e2), ctx, wl)
        : cons(cons(e2, ctx), wl)
    );
    if ((al_truthy(xaAtomInP(e2, ctx)) && al_truthy(xaO2TypedI64vecrefP(e1, ctx, mod)))) {
      return xaO2CfPushList(tail(e1), ctx, wl1);
    } else {
      return cons(cons(e1, ctx), wl1);
    }
  }
}

/** Check whether a builtin call compiles completely inline (call-free) under current inferred argument types. */
export function xaO2CfBuiltinP(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown, wl: unknown): unknown {
  if (al_truthy(xaO2CfFxopP(hname, argc))) {
    return cons(true, xaO2CfPushFxargs(args, argc, ctx, mod, wl));
  } else if (al_truthy(xaO2TypedPvecrefP(hname, args, argc, ctx, mod))) {
    return cons(true, xaO2CfPushList(args, ctx, wl));
  } else if ((al_equal(argc, 2n) && al_equal(hname, "eq"))) {
    return cons(true, xaO2CfPushList(args, ctx, wl));
  } else if ((al_equal(argc, 1n) && al_truthy(xaO2CfPredP(hname)))) {
    return cons(true, xaO2CfPushList(args, ctx, wl));
  } else if ((al_equal(argc, 1n) && al_equal(hname, "string-length"))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "str")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "vec-len"))) {
    const vt = xaExprType(head(args), ctx, mod);
    if (al_truthy(xaBoxedVecTypeP(vt, mod))) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i64-vec-len"))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "i64-vec")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f32-vec-len"))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "f32-vec")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i32-vec-len"))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "i32-vec")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "u8-vec-len"))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "u8-vec")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "len"))) {
    const xt = xaExprType(head(args), ctx, mod);
    if ((al_equal(xt, "str") ||
      al_equal(xt, "i64-vec") ||
      al_equal(xt, "f32-vec") ||
      al_equal(xt, "i32-vec") ||
      al_equal(xt, "u8-vec") ||
      al_truthy(xaBoxedVecTypeP(xt, mod)))) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 1n) && (al_equal(hname, "car") || al_equal(hname, "cdr")))) {
    if (al_equal(xaExprType(head(args), ctx, mod), "pair")) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_equal(argc, 2n) && (al_equal(hname, "vec-ref") || al_equal(hname, "at")))) {
    const vt = xaExprType(head(args), ctx, mod);
    const nf = (stringp(vt) ? xaTypStructNf(vt, mod) : null);
    if (((numberp(nf) &&
        (xaRawStructP(vt, mod) === null) &&
        numberp(nth(1n, args)) &&
        (nth(1n, args) >= 0n) &&
        (nth(1n, args) <= nf)) ||
      (al_truthy(xaAdtTypeP(vt, mod)) && al_equal(nth(1n, args), 0n)))) {
      return cons(true, cons(cons(head(args), ctx), wl));
    } else {
      return null;
    }
  } else if ((al_truthy(xaCmodO2P(mod)) && al_equal(argc, 2n) && al_equal(hname, "bytes-u32-at"))) {
    return cons(true, xaO2CfPushList(args, ctx, wl));
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hname, "<") ||
      al_equal(hname, "<=") ||
      al_equal(hname, ">") ||
      al_equal(hname, ">=") ||
      al_equal(hname, "=")) &&
    al_truthy(xaExprFixnumP(head(args), ctx, mod)) &&
    al_truthy(xaExprFixnumP(nth(1n, args), ctx, mod)))) {
    return cons(true, xaO2CfPushList(args, ctx, wl));
  } else {
    return null;
  }
}

/** Worklist analyzer verifying an expression subtree emits zero function or runtime-helper calls. */
export function xaO2CallfreeLoop(wl: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const item = head(wl);
    const rem = tail(wl);
    const expr = head(item);
    const ctx = tail(item);
    if (((expr === null) || numberp(expr) || stringp(expr))) {
      return xaO2CallfreeLoop(rem, mod);
    } else if (symbolp(expr)) {
      const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
      if (((al_bool((loc === null)) === null) && al_equal(head(loc), 3n))) {
        return null;
      } else {
        return xaO2CallfreeLoop(rem, mod);
      }
    } else if ((pairp(expr) === null)) {
      return xaO2CallfreeLoop(rem, mod);
    } else {
      const hd = head(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hname = String(hd);
        const args = tail(expr);
        if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
          return xaO2CallfreeLoop(rem, mod);
        } else if (al_equal(hname, "__xa_uniq")) {
          return xaO2CallfreeLoop((pairp(tail(args)) ? cons(cons(nth(1n, args), ctx), rem) : rem), mod);
        } else if ((al_equal(hname, "and") || al_equal(hname, "or") || al_equal(hname, "progn"))) {
          return xaO2CallfreeLoop(xaO2CfPushList(args, ctx, rem), mod);
        } else if (al_equal(hname, "if")) {
          const argc = xaListLen(args);
          if (((argc < 2n) || (argc > 3n))) {
            return null;
          } else {
            const ctxThn = xaNarrowCtxForTest(head(args), ctx, mod);
            const wl1 = cons(cons(head(args), ctx), cons(cons(nth(1n, args), ctxThn), rem));
            const wl2 = (al_equal(argc, 3n) ? cons(cons(nth(2n, args), ctx), wl1) : wl1);
            return xaO2CallfreeLoop(wl2, mod);
          }
        } else if (al_equal(hname, "let")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            al_truthy(xaBndsAnyBoxedP(head(args), xaFnctxXfcboxed(ctx))))) {
            return null;
          } else {
            const pr = xaO2CfPushBnds(head(args), ctx, rem);
            if ((pr === null)) {
              return null;
            } else {
              const ctx2 = xaExprTypeBindLet(head(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod);
              return xaO2CallfreeLoop(xaO2CfPushList(tail(args), ctx2, tail(pr)), mod);
            }
          }
        } else if (al_equal(hname, "let*")) {
          if (((pairp(args) === null) ||
            (pairp(tail(args)) === null) ||
            al_truthy(xaBndsAnyBoxedP(head(args), xaFnctxXfcboxed(ctx))))) {
            return null;
          } else {
            const pr = xaO2CfLetstarStep(head(args), ctx, mod, rem);
            if ((pr === null)) {
              return null;
            } else {
              return xaO2CallfreeLoop(xaO2CfPushList(tail(args), head(pr), tail(pr)), mod);
            }
          }
        } else if (al_equal(hname, "cond")) {
          const pr = xaO2CfCondLoop(args, ctx, rem);
          if ((pr === null)) {
            return null;
          } else {
            return xaO2CallfreeLoop(tail(pr), mod);
          }
        } else if (al_equal(hname, "case")) {
          if ((pairp(args) === null)) {
            return null;
          } else {
            const pr = xaO2CfCaseLoop(tail(args), ctx, cons(cons(head(args), ctx), rem));
            if ((pr === null)) {
              return null;
            } else {
              return xaO2CallfreeLoop(tail(pr), mod);
            }
          }
        } else if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
          return null;
        } else {
          const br = xaO2CfBuiltinP(hname, args, xaListLen(args), ctx, mod, rem);
          if ((br === null)) {
            return null;
          } else {
            return xaO2CallfreeLoop(tail(br), mod);
          }
        }
      }
    }
  }
}

/** Entry point testing whether a list of expressions compiles without any function or runtime calls. */
export function xaO2CallfreeExprsP(exprs: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2CallfreeLoop(xaO2CfPushList(exprs, ctx, null), mod);
}

/** Add already-evaluated `let` sibling names as opaque entries so scratch-register call-free checks respect shadowing. */
export function xaEnvAddAccSibs(acc: unknown, env: unknown, fix: unknown): unknown {
  if ((acc === null)) {
    return cons(env, fix);
  } else {
    const aname = head(head(acc));
    return xaEnvAddAccSibs(tail(acc), cons(cons(aname, [0n, 0n, 0n]), env), cons(cons(aname, 0n), fix));
  }
}

/** Add remaining `let` binding names as opaque entries to preserve shadowing during call-free analysis. */
export function xaEnvAddBndSibs(bnds: unknown, env: unknown, fix: unknown): unknown {
  if ((bnds === null)) {
    return cons(env, fix);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null))) {
      return xaEnvAddBndSibs(tail(bnds), env, fix);
    } else {
      const bn = String(head(b));
      return xaEnvAddBndSibs(tail(bnds), cons(cons(bn, [0n, 0n, 0n]), env), cons(cons(bn, 0n), fix));
    }
  }
}

/** Find `(first-free . first-non8)` unused candidate scratch registers in one scan so call-free analysis runs at most once. */
export function xaPickFreeScratchPair(cands: unknown, env: unknown, firstFree: unknown): unknown {
  if ((cands === null)) {
    return cons(firstFree, null);
  } else {
    const r = head(cands);
    if ((xaEnvUsesRegP(env, r) === null)) {
      const ff = ((firstFree === null) ? r : firstFree);
      if ((!(al_equal(r, 8n)))) {
        return cons(ff, r);
      } else {
        return xaPickFreeScratchPair(tail(cands), env, ff);
      }
    } else {
      return xaPickFreeScratchPair(tail(cands), env, firstFree);
    }
  }
}

/** Run call-free analysis once for a `let` binding's remaining scope, returning `nil`, `'dyn-cca`, or `'safe`. */
export function xaCgLetScratchRes(vname: unknown, isfix: unknown, sreg: unknown, acc: unknown, rembnds: unknown, body: unknown, outerctx: unknown, tailo2: unknown, mod: unknown): unknown {
  const boxed = xaFnctxXfcboxed(outerctx);
  if (((!(xaAvlGet(vname, boxed) === null)) ||
    al_truthy(xaAccAnyBoxedP(acc, boxed)) ||
    al_truthy(xaBndsAnyBoxedP(rembnds, boxed)))) {
    return null;
  } else {
    const wl1 = xaO2Cf2PushNontail(xaBndsRhss(rembnds, null), outerctx, null);
    const p1 = xaEnvAddAccSibs(reverse(acc), xaFnctxXfcenv(outerctx), xaFnctxXfcfix(outerctx));
    const nenv1 = cons(cons(vname, [0n, sreg, 0n]), head(p1));
    const nfix1 = cons(cons(vname, isfix), tail(p1));
    const p2 = xaEnvAddBndSibs(rembnds, nenv1, nfix1);
    const chkctx = xaCtxWithFix(xaCtxWithEnv(outerctx, head(p2)), tail(p2));
    const wl2 = xaO2Cf2PushSeq(body, chkctx, tailo2, wl1);
    const selffn = (
      (al_truthy(tailo2) && (al_len(xaFnctxXfcbodylbl(outerctx)) > 0n))
        ? xaFnctxXfcfn(outerctx)
        : ""
    );
    return xaO2CfExtLoop(wl2, selffn, true, mod, sym("safe"));
  }
}

/** Prove it is safe to home a `let` variable in a caller-saved scratch register (`r8`/`r9`/`r11`) across remaining RHSs and body. */
export function xaCgLetScratchOkP(vname: unknown, isfix: unknown, sreg: unknown, acc: unknown, rembnds: unknown, body: unknown, outerctx: unknown, tailo2: unknown, mod: unknown): unknown {
  if ((sreg === null)) {
    return null;
  } else {
    const res = xaCgLetScratchRes(vname, isfix, sreg, acc, rembnds, body, outerctx, tailo2, mod);
    if ((res === null)) {
      return null;
    } else if ((al_equal(sreg, 8n) && al_equal(res, sym("dyn-cca")))) {
      return null;
    } else {
      return true;
    }
  }
}

/** Choose the first free caller-saved scratch register proven safe for a `let` binding across the remaining scope. */
export function xaCgLetPickScratch(cands: unknown, vname: unknown, isfix: unknown, acc: unknown, rembnds: unknown, body: unknown, outerctx: unknown, tailo2: unknown, mod: unknown): unknown {
  const fp = xaPickFreeScratchPair(cands, xaFnctxXfcenv(outerctx), null);
  const ff = head(fp);
  const fn8 = tail(fp);
  if ((ff === null)) {
    return null;
  } else {
    const res = xaCgLetScratchRes(vname, isfix, ff, acc, rembnds, body, outerctx, tailo2, mod);
    if ((res === null)) {
      return null;
    } else if (al_equal(res, sym("dyn-cca"))) {
      return fn8;
    } else {
      return ff;
    }
  }
}

/** Evaluate parallel `let` binding RHSs into callee-saved regs, reclaimed tail regs, call-free scratch regs, or stack spill slots. */
export function xaCgLetEval(bnds: unknown, outerctx: unknown, ctx: unknown, mod: unknown, acc: unknown, tailo2: unknown, allowscr: unknown, body: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(acc), ctx, mod];
  } else {
    const b = head(bnds);
    const vname = String(head(b));
    const rhs = nth(1n, b);
    const fregs = xaFnctxXfcfreeregs(ctx);
    const isbox = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) === null)) === null));
    const ismut = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcmut(ctx)) === null)) === null));
    if (((al_bool((fregs === null)) === null) && (isbox === null) && (ismut === null))) {
      return xaCgLetEvalReg(vname, rhs, head(fregs), tail(fregs), tail(bnds), outerctx, ctx, mod, acc, tailo2, allowscr, body);
    } else if ((al_truthy(tailo2) && (isbox === null) && (ismut === null))) {
      return xaCgLetEvalReclaim(vname, rhs, tail(bnds), outerctx, ctx, mod, acc, allowscr, body);
    } else {
      const iscapt = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfccapt(ctx)) === null)) === null));
      const isfix = xaFixFlag(isbox, ismut, rhs, outerctx, mod);
      const sreg = (
        (al_truthy(allowscr) && (isbox === null) && (ismut === null) && (iscapt === null))
          ? xaCgLetPickScratch([8n, 9n, 11n], vname, isfix, acc, tail(bnds), body, outerctx, tailo2, mod)
          : null
      );
      if ((al_bool((sreg === null)) === null)) {
        return xaCgLetEvalScratch(vname, rhs, isfix, sreg, tail(bnds), outerctx, ctx, mod, acc, tailo2, allowscr, body);
      } else {
        const sp = xaCtxAllocSlot(ctx);
        const sl = head(sp);
        const ctx1 = tail(sp);
        const evctx = xaFnctxUpd(
          outerctx,
          _slot,
          xaFnctxXfcslot(ctx1),
          _maxslot,
          xaFnctxXfcmaxslot(ctx1),
          _freeregs,
          xaFnctxXfcfreeregs(ctx1)
        );
        const rr = xaCgExpr(rhs, null, evctx, mod);
        const ctx2 = xaFnctxUpd(ctx1, _maxslot, xaFnctxXfcmaxslot(head(rr)));
        const mod2 = xaEmit(tail(rr), movMr(5n, xaSlotOff(sl), 0n));
        const loc = [1n, sl, 0n];
        const ent = [vname, loc, isfix];
        return xaCgLetEval(tail(bnds), outerctx, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body);
      }
    }
  }
}

/** Insert an unforgeable non-string placeholder binding into the context env to prevent inner allocations from reusing a claimed register. */
export function xaCtxReserveReg(ctx: unknown, reg: unknown): unknown {
  return xaCtxWithEnv(ctx, cons(cons(sym("__xa_reg_rsv"), [0n, reg, 0n]), xaFnctxXfcenv(ctx)));
}

/** Evaluate a `let` binding RHS directly into a proven-safe caller-saved scratch register and reserve it in outerctx. */
export function xaCgLetEvalScratch(vname: unknown, rhs: unknown, isfix: unknown, sreg: unknown, rembnds: unknown, outerctx: unknown, ctx: unknown, mod: unknown, acc: unknown, tailo2: unknown, allowscr: unknown, body: unknown): unknown {
  const evctx = xaFnctxUpd(
    outerctx,
    _slot,
    xaFnctxXfcslot(ctx),
    _maxslot,
    xaFnctxXfcmaxslot(ctx),
    _freeregs,
    xaFnctxXfcfreeregs(ctx)
  );
  const ev = (
    al_truthy(xaAtomP(rhs))
      ? cons(xaFnctxXfcmaxslot(ctx), xaEmitAtomInto(rhs, sreg, evctx, mod))
      : (() => {
        const rr = xaCgExpr(rhs, null, evctx, mod);
        return cons(xaFnctxXfcmaxslot(head(rr)), xaEmit(tail(rr), movRr(sreg, 0n)));
      })()
  );
  const ctx2 = xaFnctxUpd(ctx, _maxslot, head(ev));
  const outerctx2 = xaCtxReserveReg(outerctx, sreg);
  const ent = [vname, [0n, sreg, 0n], isfix];
  return xaCgLetEval(rembnds, outerctx2, ctx2, tail(ev), cons(ent, acc), tailo2, allowscr, body);
}

/** Evaluate a tail-position `-O2` `let` binding and place it into a reclaimed dead callee-saved register, scratch register, or stack slot. */
export function xaCgLetEvalReclaim(vname: unknown, rhs: unknown, rembnds: unknown, outerctx: unknown, ctx: unknown, mod: unknown, acc: unknown, allowscr: unknown, body: unknown): unknown {
  const isfix = xaFixFlag(null, null, rhs, outerctx, mod);
  const evctx = xaFnctxUpd(
    outerctx,
    _slot,
    xaFnctxXfcslot(ctx),
    _maxslot,
    xaFnctxXfcmaxslot(ctx),
    _freeregs,
    xaFnctxXfcfreeregs(ctx)
  );
  const ev = (
    al_truthy(xaAtomP(rhs))
      ? cons(xaFnctxXfcmaxslot(ctx), xaEmitAtomInto(rhs, 0n, evctx, mod))
      : (() => {
        const rr = xaCgExpr(rhs, null, evctx, mod);
        return cons(xaFnctxXfcmaxslot(head(rr)), tail(rr));
      })()
  );
  const mx = head(ev);
  const mod1 = tail(ev);
  const remexprs = xaAppendFast(xaBndsRhss(rembnds, null), body);
  const accmask = xaO2AccRegMask(acc, 0n);
  const nfregs = xaO2ReclaimTailRegsMask(xaFnctxXfcenv(outerctx), null, remexprs, accmask);
  if ((al_bool((nfregs === null)) === null)) {
    const reg = head(nfregs);
    const ctx2 = xaFnctxUpd(ctx, _maxslot, mx, _freeregs, tail(nfregs));
    const outerctx2 = xaCtxReserveReg(outerctx, reg);
    const mod2 = xaEmit(mod1, movRr(reg, 0n));
    const ent = [vname, [0n, reg, 0n], isfix];
    return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), true, allowscr, body);
  } else {
    const iscapt = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfccapt(ctx)) === null)) === null));
    const sreg = (
      (al_truthy(allowscr) && (iscapt === null))
        ? xaCgLetPickScratch([8n, 9n, 11n], vname, isfix, acc, rembnds, body, outerctx, true, mod1)
        : null
    );
    if ((al_bool((sreg === null)) === null)) {
      const ctx2 = xaFnctxUpd(ctx, _maxslot, mx, _freeregs, null);
      const outerctx2 = xaCtxReserveReg(outerctx, sreg);
      const mod2 = xaEmit(mod1, movRr(sreg, 0n));
      const ent = [vname, [0n, sreg, 0n], isfix];
      return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), true, allowscr, body);
    } else {
      const ctxm = xaFnctxUpd(ctx, _maxslot, mx, _freeregs, null);
      const sp = xaCtxAllocSlot(ctxm);
      const sl = head(sp);
      const ctx2 = tail(sp);
      const mod2 = xaEmit(mod1, movMr(5n, xaSlotOff(sl), 0n));
      const ent = [vname, [1n, sl, 0n], isfix];
      return xaCgLetEval(rembnds, outerctx, ctx2, mod2, cons(ent, acc), true, allowscr, body);
    }
  }
}

/** Evaluate a `let` binding RHS into a free callee-saved register, dispatching to the atomic fast path when possible. */
export function xaCgLetEvalReg(vname: unknown, rhs: unknown, reg: unknown, remregs: unknown, rembnds: unknown, outerctx: unknown, ctx: unknown, mod: unknown, acc: unknown, tailo2: unknown, allowscr: unknown, body: unknown): unknown {
  const evctx = xaFnctxUpd(
    outerctx,
    _slot,
    xaFnctxXfcslot(ctx),
    _maxslot,
    xaFnctxXfcmaxslot(ctx),
    _freeregs,
    xaFnctxXfcfreeregs(ctx)
  );
  if (al_truthy(xaAtomP(rhs))) {
    return xaCgLetEvalRegAtom(vname, rhs, reg, remregs, rembnds, outerctx, ctx, evctx, mod, acc, tailo2, allowscr, body);
  } else {
    const isfix = xaFixFlag(null, null, rhs, outerctx, mod);
    const rr = xaCgExpr(rhs, null, evctx, mod);
    const ctx2 = xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(head(rr)), _freeregs, remregs);
    const outerctx2 = xaCtxReserveReg(outerctx, reg);
    const mod2 = xaEmit(tail(rr), movRr(reg, 0n));
    const loc = [0n, reg, 0n];
    const ent = [vname, loc, isfix];
    return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body);
  }
}

/** Fast path that loads an atomic `let` binding RHS directly into a free callee-saved register without using rax. */
export function xaCgLetEvalRegAtom(vname: unknown, rhs: unknown, reg: unknown, remregs: unknown, rembnds: unknown, outerctx: unknown, ctx: unknown, evctx: unknown, mod: unknown, acc: unknown, tailo2: unknown, allowscr: unknown, body: unknown): unknown {
  const isfix = xaFixFlag(null, null, rhs, outerctx, mod);
  const mod2 = xaEmitAtomInto(rhs, reg, evctx, mod);
  const ctx2 = xaFnctxUpd(ctx, _freeregs, remregs);
  const outerctx2 = xaCtxReserveReg(outerctx, reg);
  const loc = [0n, reg, 0n];
  const ent = [vname, loc, isfix];
  return xaCgLetEval(rembnds, outerctx2, ctx2, mod2, cons(ent, acc), tailo2, allowscr, body);
}

/** Install evaluated parallel `let` binding locations and static type flags into the body context. */
export function xaCgLetBind(pairs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairs === null)) {
    return cons(ctx, mod);
  } else {
    const p = head(pairs);
    const vname = head(p);
    const loc = nth(1n, p);
    const isfix = nth(2n, p);
    return xaCgLetBindDirect(vname, loc, isfix, tail(pairs), ctx, mod);
  }
}

/** Bind one evaluated `let` variable into the lexical environment and static type table before continuing. */
export function xaCgLetBindDirect(vname: unknown, loc: unknown, isfix: unknown, rem: unknown, ctx: unknown, mod: unknown): unknown {
  const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx));
  const nfix = cons(cons(vname, isfix), xaFnctxXfcfix(ctx));
  const ctx2 = xaFnctxUpd(ctx, _env, nenv, _fix, nfix);
  return xaCgLetBind(rem, ctx2, mod);
}

/** Compile `(let ((v e) ...) body ...)` with `-O2` tail-register reclamation, call-free scratch regs, and BCE/FBIP narrowing. */
export function xaCgLet(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const savedenv = xaFnctxXfcenv(ctx);
  const savedslot = xaFnctxXfcslot(ctx);
  const savedregs = xaFnctxXfcfreeregs(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const tailo2 = (
    al_truthy(xaCmodO2P(mod))
      ? (al_equal(intail, true) && al_bool((xaFnctxXfcleaf(ctx) === null)))
      : null
  );
  const allowscr = (
    al_truthy(xaCmodO2P(mod))
      ? (al_bool((xaFnctxXfcleaf(ctx) === null)) && al_bool((!(al_equal(intail, 2n)))))
      : null
  );
  const initregs = (
    al_truthy(tailo2)
      ? xaO2ReclaimTailRegs(savedenv, savedregs, xaAppendFast(xaBndsRhss(bnds, null), body))
      : savedregs
  );
  const ctx0 = (al_truthy(tailo2) ? xaCtxWithFreeregs(ctx, initregs) : ctx);
  const ev = xaCgLetEval(bnds, ctx, ctx0, mod, null, tailo2, allowscr, body);
  const pairs = head(ev);
  const ctx1 = nth(1n, ev);
  const mod1 = nth(2n, ev);
  const bd = xaCgLetBind(pairs, ctx1, mod1);
  const ctx2 = xaBceNarrowLet(bnds, ctx, savedfix, head(bd), tail(bd));
  const mod2 = tail(bd);
  const rb = xaCgSeq(body, intail, ctx2, mod2);
  const ctx3 = (() => {
    const __rec = head(rb);
    return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix);
  })();
  return cons(ctx3, tail(rb));
}

/** Check whether any active (unshadowed) binding in `env` currently occupying register `r` is referenced in `remexprs`. */
export function xaO2RegLiveInEnvP(env: unknown, r: unknown, remexprs: unknown, seen: unknown): unknown {
  if ((env === null)) {
    return null;
  } else {
    const ent = head(env);
    const nm = head(ent);
    const loc = tail(ent);
    if ((stringp(nm) === null)) {
      if ((al_equal(head(loc), 0n) && al_equal(nth(1n, loc), r))) {
        return true;
      } else {
        return xaO2RegLiveInEnvP(tail(env), r, remexprs, seen);
      }
    } else if ((!(xaAvlGet(nm, seen) === null))) {
      return xaO2RegLiveInEnvP(tail(env), r, remexprs, seen);
    } else {
      const nseen = xaAvlPut(nm, true, seen);
      if ((al_equal(head(loc), 0n) &&
        al_equal(nth(1n, loc), r) &&
        al_truthy(xaExprsUseVarP(remexprs, nm)))) {
        return true;
      } else {
        return xaO2RegLiveInEnvP(tail(env), r, remexprs, nseen);
      }
    }
  }
}

/** Report whether scratch register `r` is free or holds only bindings dead in `remexprs` (reclaiming dead `savedenv` regs in tail position). */
export function xaO2ScratchRegFreeP(r: unknown, ctx: unknown, savedenv: unknown, remexprs: unknown, tailo2: unknown): unknown {
  if ((xaEnvUsesRegP(xaFnctxXfcenv(ctx), r) === null)) {
    return true;
  } else if (((al_equal(tailo2, true) === null) && al_truthy(xaEnvUsesRegP(savedenv, r)))) {
    return null;
  } else {
    return al_bool((xaO2RegLiveInEnvP(xaFnctxXfcenv(ctx), r, remexprs, null) === null));
  }
}

/** Find `(first-free . first-non8)` available scratch registers (including dead intra-`let*` and tail `savedenv` regs) in one scan. */
export function xaPickFreeScratchPairDead(cands: unknown, ctx: unknown, savedenv: unknown, remexprs: unknown, tailo2: unknown, firstFree: unknown): unknown {
  if ((cands === null)) {
    return cons(firstFree, null);
  } else {
    const r = head(cands);
    if (al_truthy(xaO2ScratchRegFreeP(r, ctx, savedenv, remexprs, tailo2))) {
      const ff = ((firstFree === null) ? r : firstFree);
      if ((!(al_equal(r, 8n)))) {
        return cons(ff, r);
      } else {
        return xaPickFreeScratchPairDead(tail(cands), ctx, savedenv, remexprs, tailo2, ff);
      }
    } else {
      return xaPickFreeScratchPairDead(tail(cands), ctx, savedenv, remexprs, tailo2, firstFree);
    }
  }
}

/** Check whether a `let*` binding `vname` remains unshadowed through `rembnds` and is referenced in `body`. */
export function xaCgLetstarLiveToBodyP(vname: unknown, rembnds: unknown, body: unknown): unknown {
  if ((rembnds === null)) {
    return xaExprsUseVarP(body, vname);
  } else if ((pairp(head(rembnds)) &&
    symbolp(head(head(rembnds))) &&
    al_equal(String(head(head(rembnds))), vname))) {
    return null;
  } else {
    return xaCgLetstarLiveToBodyP(vname, tail(rembnds), body);
  }
}

/** Extract the shortest prefix of `rembnds` (stopping before any shadow of `vname`) containing all references to `vname`. */
export function xaCgLetstarLivePrefixLoop(vname: unknown, rembnds: unknown, cur: unknown, best: unknown): unknown {
  if ((rembnds === null)) {
    return reverse(best);
  } else {
    const b = head(rembnds);
    if (((pairp(b) === null) || (symbolp(head(b)) === null) || (pairp(tail(b)) === null))) {
      return reverse(best);
    } else {
      const ncur = cons(b, cur);
      const nbest = (al_truthy(xaExprsUseVarP([nth(1n, b)], vname)) ? ncur : best);
      if (al_equal(String(head(b)), vname)) {
        return reverse(nbest);
      } else {
        return xaCgLetstarLivePrefixLoop(vname, tail(rembnds), ncur, nbest);
      }
    }
  }
}

/** Recognize a terminal unshadowed 3-arg container-update builtin (`put`/`*-vec-set`/`map-put`) with atomic args so `sreg` is read into `rdi/rsi/rdx` before any call. */
export function xaCgAtomicCallRhsP(rhs: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(rhs) === null) || (symbolp(head(rhs)) === null))) {
    return null;
  } else {
    const hn = String(head(rhs));
    const args = tail(rhs);
    return (
      al_equal(xaListLen(args), 3n)
        ? (
          (al_equal(hn, "put") ||
            al_equal(hn, "i64-vec-set") ||
            al_equal(hn, "vec-set") ||
            al_equal(hn, "f64-vec-set") ||
            al_equal(hn, "f32-vec-set") ||
            al_equal(hn, "i32-vec-set") ||
            al_equal(hn, "u8-vec-set") ||
            al_equal(hn, "map-put"))
            ? (al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)) ? xaAllAtomsInP(args, ctx) : null)
            : null
        )
        : null
    );
  }
}

/** Split a non-empty list into `(init . last)` via tail-recursive accumulation. */
export function xaListInitLast(xs: unknown, acc: unknown): unknown {
  if ((tail(xs) === null)) {
    return cons(reverse(acc), head(xs));
  } else {
    return xaListInitLast(tail(xs), cons(head(xs), acc));
  }
}

/** Run call-free analysis once over a `let*` binding's live range (full scope or live prefix), returning `nil`, `'dyn-cca`, or `'safe`. */
export function xaCgLetstarScratchRes(vname: unknown, isfix: unknown, sreg: unknown, rembnds: unknown, body: unknown, ctx: unknown, tailo2: unknown, mod: unknown): unknown {
  const boxed = xaFnctxXfcboxed(ctx);
  if (((!(xaAvlGet(vname, boxed) === null)) || al_truthy(xaBndsAnyBoxedP(rembnds, boxed)))) {
    return null;
  } else {
    const nenv = cons(cons(vname, [0n, sreg, 0n]), xaFnctxXfcenv(ctx));
    const nfix = cons(cons(vname, isfix), xaFnctxXfcfix(ctx));
    const chkctx = xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix);
    const toBody = xaCgLetstarLiveToBodyP(vname, rembnds, body);
    if (al_truthy(toBody)) {
      const wexpr = [sym("let*"), rembnds, cons(sym("progn"), body)];
      const selffn = ((al_truthy(tailo2) && (al_len(xaFnctxXfcbodylbl(ctx)) > 0n)) ? xaFnctxXfcfn(ctx) : "");
      return xaO2CfExtLoop([[wexpr, chkctx, tailo2]], selffn, true, mod, sym("safe"));
    } else {
      const pref = xaCgLetstarLivePrefixLoop(vname, rembnds, null, null);
      if ((pref === null)) {
        return sym("safe");
      } else {
        const il = xaListInitLast(pref, null);
        const initb = head(il);
        const lastb = tail(il);
        const step = xaO2Cf2LetstarStep(initb, chkctx, mod, null);
        const lastctx = ((step === null) ? null : head(step));
        const chkPref = (
          ((!(lastctx === null)) && al_truthy(xaCgAtomicCallRhsP(nth(1n, lastb), lastctx, mod)))
            ? initb
            : pref
        );
        if ((chkPref === null)) {
          return sym("safe");
        } else {
          return xaO2CfExtLoop([[[sym("let*"), chkPref, 0n], chkctx, null]], "", true, mod, sym("safe"));
        }
      }
    }
  }
}

/** Prove a `let*` binding can safely live in a caller-saved scratch register across its live range (or full remaining scope). */
export function xaCgLetstarScratchOkP(vname: unknown, isfix: unknown, sreg: unknown, rembnds: unknown, body: unknown, ctx: unknown, tailo2: unknown, mod: unknown): unknown {
  if ((sreg === null)) {
    return null;
  } else {
    const res = xaCgLetstarScratchRes(vname, isfix, sreg, rembnds, body, ctx, tailo2, mod);
    if ((res === null)) {
      return null;
    } else if ((al_equal(sreg, 8n) && al_equal(res, sym("dyn-cca")))) {
      return null;
    } else {
      return true;
    }
  }
}

/** Select the first available caller-saved scratch register (including dead intra-`let*` and tail regs) proven call-free over `vname`'s live range. */
export function xaCgLetstarPickScratch(cands: unknown, vname: unknown, isfix: unknown, rembnds: unknown, body: unknown, ctx: unknown, savedenv: unknown, remexprs: unknown, tailo2: unknown, mod: unknown): unknown {
  const fp = xaPickFreeScratchPairDead(cands, ctx, savedenv, remexprs, tailo2, null);
  const ff = head(fp);
  const fn8 = tail(fp);
  if ((ff === null)) {
    return null;
  } else {
    const res = xaCgLetstarScratchRes(vname, isfix, ff, rembnds, body, ctx, tailo2, mod);
    if ((res === null)) {
      return null;
    } else if (al_equal(res, sym("dyn-cca"))) {
      return fn8;
    } else {
      return ff;
    }
  }
}

/** Sequentially evaluate and bind `let*` bindings into free regs, reclaimed regs, scratch regs, or stack slots with BCE facts. */
export function xaCgLetstarLoop(bnds: unknown, tailo2: unknown, allowscr: unknown, body: unknown, savedenv: unknown, ctx: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return cons(ctx, mod);
  } else {
    const b = head(bnds);
    const vname = String(head(b));
    const rhs = nth(1n, b);
    const fregs = xaFnctxXfcfreeregs(ctx);
    const isbox = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) === null)) === null));
    const ismut = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcmut(ctx)) === null)) === null));
    if (((al_bool((fregs === null)) === null) && (isbox === null) && (ismut === null))) {
      return xaCgLetstarReg(vname, rhs, head(fregs), tail(fregs), tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod);
    } else if ((al_truthy(tailo2) && (isbox === null) && (ismut === null))) {
      return xaCgLetstarReclaim(vname, rhs, tail(bnds), allowscr, body, savedenv, ctx, mod);
    } else {
      const iscapt = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfccapt(ctx)) === null)) === null));
      const isfix = xaFixFlag(isbox, ismut, rhs, ctx, mod);
      const remexprs = (
        (al_truthy(allowscr) && (isbox === null) && (ismut === null) && (iscapt === null))
          ? cons(rhs, xaAppendFast(xaBndsRhss(tail(bnds), null), body))
          : null
      );
      const sreg = (
        (al_truthy(allowscr) && (isbox === null) && (ismut === null) && (iscapt === null))
          ? xaCgLetstarPickScratch([8n, 9n, 11n], vname, isfix, tail(bnds), body, ctx, savedenv, remexprs, tailo2, mod)
          : null
      );
      if ((al_bool((sreg === null)) === null)) {
        return xaCgLetstarScratch(vname, rhs, isfix, sreg, tail(bnds), tailo2, allowscr, body, savedenv, ctx, mod);
      } else {
        const sp = xaCtxAllocSlot(ctx);
        const sl = head(sp);
        const ctx1 = tail(sp);
        const rr = xaCgExpr(rhs, null, ctx1, mod);
        const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rr);
        const mod2 = tail(rr);
        const mod3 = xaEmit(mod2, movMr(5n, xaSlotOff(sl), 0n));
        const loc = [1n, sl, 0n];
        const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx2));
        const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx2));
        const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
        const ctx3 = xaFnctxUpd(ctx2, _env, nenv, _fix, nfix);
        return xaCgLetstarLoop(tail(bnds), tailo2, allowscr, body, savedenv, ctx3, mod3);
      }
    }
  }
}

/** Evaluate a `let*` binding into a caller-saved scratch register and install it immediately into the lexical environment. */
export function xaCgLetstarScratch(vname: unknown, rhs: unknown, isfix: unknown, sreg: unknown, rembnds: unknown, tailo2: unknown, allowscr: unknown, body: unknown, savedenv: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const ev = (
    al_truthy(xaAtomP(rhs))
      ? cons(ctx, xaEmitAtomInto(rhs, sreg, ctx, mod))
      : (() => {
        const rr = xaCgExpr(rhs, null, ctx, mod);
        return cons(xaCtxRestoreCar(saved, rr), xaEmit(tail(rr), movRr(sreg, 0n)));
      })()
  );
  const ctx1 = head(ev);
  const loc = [0n, sreg, 0n];
  const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx1));
  const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx1));
  const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, tail(ev));
  const ctx2 = xaCtxWithFix(xaCtxWithEnv(ctx1, nenv), nfix);
  return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, tail(ev));
}

/** Evaluate a tail-position `-O2` `let*` binding and place it in a reclaimed dead register, scratch register, or stack slot. */
export function xaCgLetstarReclaim(vname: unknown, rhs: unknown, rembnds: unknown, allowscr: unknown, body: unknown, savedenv: unknown, ctx: unknown, mod: unknown): unknown {
  const isfix = xaFixFlag(null, null, rhs, ctx, mod);
  const saved = xaFnctxXfcslot(ctx);
  const ev = (
    al_truthy(xaAtomP(rhs))
      ? cons(ctx, xaEmitAtomInto(rhs, 0n, ctx, mod))
      : (() => {
        const rr = xaCgExpr(rhs, null, ctx, mod);
        return cons(xaCtxRestoreCar(saved, rr), tail(rr));
      })()
  );
  const ctx1 = head(ev);
  const mod1 = tail(ev);
  const remexprs = xaAppendFast(xaBndsRhss(rembnds, null), body);
  const nfregs = xaO2ReclaimTailRegs(xaFnctxXfcenv(ctx1), null, remexprs);
  if ((al_bool((nfregs === null)) === null)) {
    const reg = head(nfregs);
    const mod2 = xaEmit(mod1, movRr(reg, 0n));
    const loc = [0n, reg, 0n];
    const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx1));
    const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx1));
    const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
    const ctx2 = xaFnctxUpd(ctx1, _env, nenv, _freeregs, tail(nfregs), _fix, nfix);
    return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx2, mod2);
  } else {
    const iscapt = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfccapt(ctx1)) === null)) === null));
    const sreg = (
      (al_truthy(allowscr) && (iscapt === null))
        ? xaCgLetstarPickScratch([8n, 9n, 11n], vname, isfix, rembnds, body, ctx1, savedenv, remexprs, true, mod1)
        : null
    );
    if ((al_bool((sreg === null)) === null)) {
      const mod2 = xaEmit(mod1, movRr(sreg, 0n));
      const loc = [0n, sreg, 0n];
      const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx1));
      const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx1));
      const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
      const ctx2 = xaCtxWithFix(xaCtxWithEnv(ctx1, nenv), nfix);
      return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx2, mod2);
    } else {
      const sp = xaCtxAllocSlot(ctx1);
      const sl = head(sp);
      const ctx2 = tail(sp);
      const mod2 = xaEmit(mod1, movMr(5n, xaSlotOff(sl), 0n));
      const loc = [1n, sl, 0n];
      const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx2));
      const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx2));
      const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
      const ctx3 = xaFnctxUpd(ctx2, _env, nenv, _freeregs, null, _fix, nfix);
      return xaCgLetstarLoop(rembnds, true, allowscr, body, savedenv, ctx3, mod2);
    }
  }
}

/** Evaluate a `let*` binding into a free callee-saved register, using the atomic fast path when possible. */
export function xaCgLetstarReg(vname: unknown, rhs: unknown, reg: unknown, remregs: unknown, rembnds: unknown, tailo2: unknown, allowscr: unknown, body: unknown, savedenv: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(rhs))) {
    return xaCgLetstarRegAtom(vname, rhs, reg, remregs, rembnds, tailo2, allowscr, body, savedenv, ctx, mod);
  } else {
    const isfix = xaFixFlag(null, null, rhs, ctx, mod);
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaCgExpr(rhs, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rr);
    const mod2 = xaEmit(tail(rr), movRr(reg, 0n));
    const loc = [0n, reg, 0n];
    const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx1));
    const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx1));
    const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
    const ctx2 = xaFnctxUpd(ctx1, _env, nenv, _freeregs, remregs, _fix, nfix);
    return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2);
  }
}

/** Fast path loading an atomic `let*` RHS directly into a callee-saved register and recording its BCE/type facts. */
export function xaCgLetstarRegAtom(vname: unknown, rhs: unknown, reg: unknown, remregs: unknown, rembnds: unknown, tailo2: unknown, allowscr: unknown, body: unknown, savedenv: unknown, ctx: unknown, mod: unknown): unknown {
  const isfix = xaFixFlag(null, null, rhs, ctx, mod);
  const mod2 = xaEmitAtomInto(rhs, reg, ctx, mod);
  const loc = [0n, reg, 0n];
  const nenv = cons(cons(vname, loc), xaFnctxXfcenv(ctx));
  const nfix0 = cons(cons(vname, isfix), xaFnctxXfcfix(ctx));
  const nfix = xaBceAddBnd(vname, loc, rhs, ctx, nenv, nfix0, mod2);
  const ctx2 = xaFnctxUpd(ctx, _env, nenv, _freeregs, remregs, _fix, nfix);
  return xaCgLetstarLoop(rembnds, tailo2, allowscr, body, savedenv, ctx2, mod2);
}

/** Compile `(let* ((v e) ...) body ...)` with sequential scoping, `-O2` register reclamation, and scope restoration on exit. */
export function xaCgLetstar(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const savedenv = xaFnctxXfcenv(ctx);
  const savedslot = xaFnctxXfcslot(ctx);
  const savedregs = xaFnctxXfcfreeregs(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const tailo2 = (
    al_truthy(xaCmodO2P(mod))
      ? (al_equal(intail, true) && al_bool((xaFnctxXfcleaf(ctx) === null)))
      : null
  );
  const allowscr = (
    al_truthy(xaCmodO2P(mod))
      ? (al_bool((xaFnctxXfcleaf(ctx) === null)) && al_bool((!(al_equal(intail, 2n)))))
      : null
  );
  const initregs = (
    al_truthy(tailo2)
      ? xaO2ReclaimTailRegs(savedenv, savedregs, xaAppendFast(xaBndsRhss(bnds, null), body))
      : savedregs
  );
  const ctx0 = (al_truthy(tailo2) ? xaCtxWithFreeregs(ctx, initregs) : ctx);
  const bd = xaCgLetstarLoop(bnds, tailo2, allowscr, body, savedenv, ctx0, mod);
  const ctx1 = head(bd);
  const mod1 = tail(bd);
  const rb = xaCgSeq(body, intail, ctx1, mod1);
  const ctx2 = (() => {
    const __rec = head(rb);
    return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix);
  })();
  return cons(ctx2, tail(rb));
}

/** Compile short-circuiting `(and ...)` with flow-sensitive narrowing across successive operands. */
export function xaCgAnd(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0n, "rt_val_t"))));
  } else if ((tail(args) === null)) {
    return xaCgExpr(head(args), intail, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Land_d_", mod);
    const ldone = head(lp);
    const mod2 = tail(lp);
    const sp = (al_equal(intail, 2n) ? xaCmodLabel(".Land_s_", mod2) : cons(ldone, mod2));
    const lshort = head(sp);
    const mod2s = tail(sp);
    const res = xaCgAndLoop(args, lshort, intail, ctx, mod2s);
    const ctxf = xaCtxWithFix(head(res), savedfix);
    return xaCgShortEnd(ldone, lshort, intail, ctxf, tail(res));
  }
}

/** Emit the shared short-circuit exit label and tail epilogue for tail-position `and`/`or` expressions. */
export function xaCgAndTailEnd(ldone: unknown, ctx: unknown, mod: unknown): unknown {
  const mod2 = xaEmit(mod, label(ldone));
  return cons(ctx, xaFinishTail(true, ctx, mod2));
}

/** Emit the short-circuit exit for `and`/`or`, clearing stale MV state on non-final short-circuits when `intail` is 2. */
export function xaCgShortEnd(ldone: unknown, lshort: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(intail, true)) {
    return xaCgAndTailEnd(ldone, ctx, mod);
  } else if (al_equal(intail, 2n)) {
    const m1 = xaEmit(mod, jmp(ldone), label(lshort));
    const m2 = xaClearMvIf2(2n, m1);
    return cons(ctx, xaEmit(m2, label(ldone)));
  } else {
    return cons(ctx, xaEmit(mod, label(ldone)));
  }
}

/** Emit sequential short-circuit checks for `(and ...)`, branching out on `nil` (7) and narrowing subsequent operands. */
export function xaCgAndLoop(args: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgExpr(head(args), intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(head(args), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const mod2 = xaEmit(tail(r1), cmpRi(0n, 7n));
    const mod3 = xaEmit(mod2, jcc("e", ldone));
    const ctx2 = xaNarrowCtxForTest(head(args), ctx1, mod3);
    return xaCgAndLoop(tail(args), ldone, intail, ctx2, mod3);
  }
}

/** Compile short-circuiting `(or ...)`, returning the first truthy operand and narrowing false branches as it advances. */
export function xaCgOr(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0n, 7n))));
  } else if ((tail(args) === null)) {
    return xaCgExpr(head(args), intail, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Lor_d_", mod);
    const ldone = head(lp);
    const mod2 = tail(lp);
    const sp = (al_equal(intail, 2n) ? xaCmodLabel(".Lor_s_", mod2) : cons(ldone, mod2));
    const lshort = head(sp);
    const mod2s = tail(sp);
    const res = xaCgOrLoop(args, lshort, intail, ctx, mod2s);
    const ctxf = xaCtxWithFix(head(res), savedfix);
    return xaCgShortEnd(ldone, lshort, intail, ctxf, tail(res));
  }
}

/** Emit sequential short-circuit checks for `(or ...)`, branching out on non-`nil` and narrowing falsy facts for remaining terms. */
export function xaCgOrLoop(args: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgExpr(head(args), intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(head(args), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const mod2 = xaEmit(tail(r1), cmpRi(0n, 7n));
    const mod3 = xaEmit(mod2, jcc("ne", ldone));
    const ctx2 = xaNarrowCtxForFalse(head(args), ctx1, mod3);
    return xaCgOrLoop(tail(args), ldone, intail, ctx2, mod3);
  }
}

/** Compile `(cond (test body ...) ...)` with short-circuit branch fusion and flow-sensitive false-branch narrowing. */
export function xaCgCond(cls: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(xaClearMvIf2(intail, mod), movRi(0n, 7n))));
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Lcond_d_", mod);
    const ldone = head(lp);
    const mod2 = tail(lp);
    const res = xaCgCondLoop(cls, ldone, intail, ctx, mod2);
    const ctxf = xaCtxWithFix(head(res), savedfix);
    if (al_equal(intail, true)) {
      return cons(ctxf, tail(res));
    } else {
      const mod3 = xaEmit(tail(res), label(ldone));
      return cons(ctxf, mod3);
    }
  }
}

/** else/otherwise act as the catch-all clause only when not bound as a local, global or function. */
export function xaCgKwFreeP(nm: unknown, ctx: unknown, mod: unknown): unknown {
  return (
    al_bool((xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null)) &&
    (
      al_bool((xaSbHasP(nm, xaCmodXcmglobs(mod)) === null)) &&
      al_bool((xaSbHasP(nm, xaCmodXcmfuns(mod)) === null))
    )
  );
}

/** Emit `cond` clauses in order, handling catch-all `t`/`else`/`otherwise`, test-only clauses, and fused-branch clauses. */
export function xaCgCondLoop(cls: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 7n))));
  } else {
    const cl = head(cls);
    const tst = head(cl);
    const body = tail(cl);
    if (((al_equal(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) === null)) ||
      (al_equal(tst, sym("else")) && al_truthy(xaCgKwFreeP("else", ctx, mod))) ||
      (al_equal(tst, sym("otherwise")) && al_truthy(xaCgKwFreeP("otherwise", ctx, mod))))) {
      return xaCgCondTclause(body, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const np = xaCmodLabel(".Ln", mod);
      const lnxt = head(np);
      const mod2 = tail(np);
      if ((al_bool((body === null)) === null)) {
        return xaCgCondFused(tst, body, tail(cls), lnxt, ldone, intail, ctx, mod2);
      } else {
        const rtst = xaCgExpr(tst, null, ctx, mod2);
        const ctx1 = xaCtxRestoreCar(saved, rtst);
        const mod3 = xaEmit(tail(rtst), cmpRi(0n, 7n));
        const mod4 = xaEmit(mod3, jcc("e", lnxt));
        const mod5 = xaFinishTail(intail, ctx1, mod4);
        const mod6 = xaCgCondJmpdone(intail, ldone, mod5);
        const mod7 = xaEmit(mod6, label(lnxt));
        const ctxNx = xaNarrowCtxForFalse(tst, ctx1, mod7);
        return xaCgCondLoop(tail(cls), ldone, intail, ctxNx, mod7);
      }
    }
  }
}

/** Compile a `cond` `(vecp v)` clause with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path. */
export function xaCgCondVecpSplit(v: unknown, tst: unknown, body: unknown, remcls: unknown, lnxt: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const lp1 = xaCmodLabel(".Lvr", mod);
  const lraw = head(lp1);
  const lp2 = xaCmodLabel(".Lvt", tail(lp1));
  const lrawthn = head(lp2);
  const m0 = xaEmitAtomInto(v, 0n, ctx, tail(lp2));
  const m1 = xaEmit(
    m0,
    leaRm(1n, 0n, -5n),
    testRi(1n, 7n),
    jcc("ne", lnxt),
    movRm(1n, 0n, -5n),
    andRi(1n, 248n),
    cmpRi(1n, 104n),
    jcc("ne", lraw)
  );
  const ctxThn = xaNarrowCtxForTest(tst, ctx, m1);
  const fixNs = cons(cons(sym("__vecp_nosplit"), true), xaFnctxXfcfix(ctxThn));
  const ctxBvec = xaCtxWithFix(ctxThn, xaBceAddBvec(String(v), fixNs, ctxThn));
  const rb = xaCgSeq(body, intail, ctxBvec, m1);
  const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx));
  const m2 = xaCgCondJmpdone(intail, ldone, tail(rb));
  const mraw = xaEmit(
    m2,
    label(lraw),
    cmpRi(1n, 120n),
    jcc("e", lrawthn),
    cmpRi(1n, 152n),
    jcc("ne", lnxt),
    label(lrawthn)
  );
  const ctxRaw = xaCtxWithFix(ctx2, fixNs);
  const rraw = xaCgSeq(body, intail, ctxRaw, mraw);
  const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rraw), xaFnctxXfcfix(ctx));
  const m3 = xaCgCondJmpdone(intail, ldone, tail(rraw));
  const m4 = xaEmit(m3, label(lnxt));
  const ctxNx = xaNarrowCtxForFalse(tst, ctx3, m4);
  return xaCgCondLoop(remcls, ldone, intail, ctxNx, m4);
}

/** Compile a `cond` clause with a body by fusing its test directly into `xa-cg-branch` and narrowing both true and false paths. */
export function xaCgCondFused(tst: unknown, body: unknown, remcls: unknown, lnxt: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vsplit = xaCgIfVecpSplitVar(tst, body, ctx, mod);
  if ((!(vsplit === null))) {
    return xaCgCondVecpSplit(vsplit, tst, body, remcls, lnxt, ldone, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rtst = xaCgBranch(tst, null, lnxt, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rtst);
    const ctxThn = xaNarrowCtxForTest(tst, ctx1, tail(rtst));
    const rb = xaCgSeq(body, intail, ctxThn, tail(rtst));
    const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1));
    const mod6 = xaCgCondJmpdone(intail, ldone, tail(rb));
    const mod7 = xaEmit(mod6, label(lnxt));
    const ctxNx = xaNarrowCtxForFalse(tst, ctx2, mod7);
    return xaCgCondLoop(remcls, ldone, intail, ctxNx, mod7);
  }
}

/** Compile a catch-all `cond` clause, returning `rt_val_t` when the clause has no body expressions. */
export function xaCgCondTclause(body: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((body === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0n, "rt_val_t"))));
  } else {
    return xaCgSeq(body, intail, ctx, mod);
  }
}

/** Compile a `cond` clause body sequence, defaulting to `rt_val_t` when empty. */
export function xaCgCondBody(body: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((body === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0n, "rt_val_t"))));
  } else {
    return xaCgSeq(body, intail, ctx, mod);
  }
}

/** Emit a jump to the `cond` join label for non-tail clauses while omitting it in tail position. */
export function xaCgCondJmpdone(intail: unknown, ldone: unknown, mod: unknown): unknown {
  if (al_equal(intail, true)) {
    return mod;
  } else {
    return xaEmit(mod, jmp(ldone));
  }
}

/** Compile internal `__xa_setq` mutation for unboxed local loop slots (user-level `setq` is rejected as impure). */
export function xaCgSetq(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vname = String(head(args));
  const rhs = nth(1n, args);
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaCgExpr(rhs, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rr);
  const mod1 = tail(rr);
  const loc = xaLexLookup(vname, xaFnctxXfcenv(ctx1));
  if (((loc === null) || (!(al_equal(nth(2n, loc), 0n))) || al_equal(head(loc), 4n))) {
    throw new Error(("Pure error: __xa_setq requires unboxed local slot: " + vname));
  } else {
    const mod2 = xaEmitStoreLoc(loc, 0n, xaClearMvIf2(intail, mod1));
    return cons(ctx1, xaFinishTail(intail, ctx1, mod2));
  }
}

/** Emit per-iteration sandbox fuel decrement and stack-limit guard checks inside loops when compiling for sandbox execution. */
export function xaCgEmitSandboxFuel(mod: unknown): unknown {
  if ((xaCmodSandboxP(mod) === null)) {
    return mod;
  } else {
    return xaEmit(
      mod,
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

/** Compile internal `__xa_while` loop with 16-byte loop-header alignment, sandbox fuel checks, and branch narrowing. */
export function xaCgWhile(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const cond = head(args);
  const body = tail(args);
  const saved = xaFnctxXfcslot(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const lp1 = xaCmodLabel(".Lwt", mod);
  const ltop = head(lp1);
  const lp2 = xaCmodLabel(".Lwd", tail(lp1));
  const ldone = head(lp2);
  const mod0 = xaEmit(tail(lp2), align16());
  const mod1 = xaEmit(mod0, label(ltop));
  const mod1f = xaCgEmitSandboxFuel(mod1);
  const rc = xaCgBranch(cond, null, ldone, ctx, mod1f);
  const ctx1 = xaCtxRestoreCar(saved, rc);
  const ctxB = xaNarrowCtxForTest(cond, ctx1, tail(rc));
  const rb = xaCgSeq(body, null, ctxB, tail(rc));
  const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), savedfix);
  return cons(
    ctx2,
    xaEmit(xaEmit(tail(rb), jmp(ltop)), label(ldone), movRi(0n, 7n), xaFinishTail(intail, ctx2))
  );
}

/** Compile `(catch-return ...)`, pushing a frame onto the thread-local unwind stack (`gs:[208]`) and saving callee-saved regs. */
export function xaCgCatch(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const sp = xaCtxAllocSlots(3n, ctx);
  const sb = head(sp);
  const ctx1 = tail(sp);
  const lp1 = xaCmodLabel(".Lct_h_", mod);
  const lhnd = head(lp1);
  const lp2 = xaCmodLabel(".Lct_d_", tail(lp1));
  const ldone = head(lp2);
  const lp3 = xaCmodLabel(".Lct_z_", tail(lp2));
  const lzer = head(lp3);
  const lp4 = xaCmodLabel(".Lct_p_", tail(lp3));
  const lpush = head(lp4);
  const m0 = tail(lp4);
  const o0 = xaSlotOff(sb);
  const sb1 = (sb + 1n);
  const o1 = xaSlotOff(sb1);
  const sb2 = (sb + 2n);
  const o2 = xaSlotOff(sb2);
  const m1 = xaEmit(m0, movMr(5n, o0, 3n));
  const m2 = xaEmit(m1, movMr(5n, o1, 14n));
  const m3 = xaEmit(m2, movMr(5n, o2, 15n));
  const m4 = xaEmit(m3, movRgs(1n, 208n));
  const m5 = xaEmit(m4, cmpRi(1n, 0n));
  const m6 = xaEmit(m5, jcc("e", lzer));
  const m7 = xaEmit(m6, leaRm(2n, 1n, 32n));
  const m7a = xaEmit(m7, movRgs(0n, 0n));
  const m7b = xaEmit(m7a, addRi(0n, 63392n));
  const m7c = xaEmit(m7b, cmpRr(2n, 0n));
  const m7d = xaEmit(m7c, jcc("ae", "rt_err_catch_depth"));
  const m8 = xaEmit(m7d, jmp(lpush));
  const m9 = xaEmit(m8, label(lzer));
  const m10 = xaEmit(m9, movRgs(2n, 0n));
  const m11 = xaEmit(m10, addRi(2n, 8704n));
  const m12 = xaEmit(m11, label(lpush));
  const m13 = xaEmit(m12, movMr(2n, 0n, 1n));
  const m14 = xaEmit(m13, movMr(2n, 8n, 5n));
  const m15 = xaEmit(m14, movMr(2n, 16n, 4n));
  const m16 = xaEmit(m15, leaRip(0n, lhnd));
  const m17 = xaEmit(m16, movMr(2n, 24n, 0n));
  const m18 = xaEmit(m17, movGsr(208n, 2n));
  const rb = xaCgSeq(args, xaCatchSubTail(intail), ctx1, m18);
  const ctx2 = xaCtxRestoreCar(saved, rb);
  return xaEmit(
    xaEmit(tail(rb), movRgs(9n, 208n)),
    movRm(9n, 9n, 0n),
    movGsr(208n, 9n),
    jmp(ldone),
    label(lhnd),
    movRm(3n, 5n, o0),
    movRm(14n, 5n, o1),
    movRm(15n, 5n, o2),
    label(ldone),
    xaCgCatchFinish(intail, ctx2)
  );
}

/** Map outer tail mode into mv-let preservation mode (`2`) inside `catch-return`/`with-arena` bodies so cleanup still runs. */
export function xaCatchSubTail(intail: unknown): unknown {
  if ((al_equal(intail, true) || al_equal(intail, 2n))) {
    return 2n;
  } else {
    return null;
  }
}

/** Finalize a `catch-return` or `with-arena` block in tail position, relocating the thread-local MV marker (`gs:[224]`) before epilogue. */
export function xaCgCatchFinish(intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((!(al_equal(intail, true)))) {
    return cons(ctx, mod);
  } else if (al_truthy(xaCgScalarReturnP(ctx, mod))) {
    return cons(ctx, xaFinishTail(true, ctx, mod));
  } else {
    const rg = xaCmodRetguard(mod);
    const mg = ((rg === null) ? mod : xaCgEmitTypeGuard(rg, 0n, 11n, 10n, null, mod));
    const lp = xaCmodLabel(".Lcf", mg);
    const lskip = head(lp);
    const m0 = xaEmitProfExitIn(ctx, tail(lp));
    const m1 = xaEmit(m0, movRgs(9n, 224n));
    const m2 = xaEmit(m1, cmpRr(9n, 4n));
    const m3 = xaEmit(m2, jcc("ne", lskip));
    const m4 = xaEmit(m3, leaRm(9n, 5n, 16n));
    const m5 = xaEmit(m4, movGsr(224n, 9n));
    const m6 = xaEmit(m5, label(lskip));
    const nc = xaRtEpiOnto(xaCmodXcmcode(m6));
    return cons(ctx, xaCmodUpd(m6, _code, nc));
  }
}

/** Compile `(return-val [expr])`, forwarding multi-value state to the enclosing catch frame and jumping to `rt_unwind_return`. */
export function xaCgReturnval(args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return xaCgReturnvalNilIn(ctx, mod);
  } else {
    const rr = xaCgExpr(head(args), 2n, ctx, mod);
    const lp = xaCmodLabel(".Lrv", tail(rr));
    const lskip = head(lp);
    const __th_1 = lp;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCmodEmit([70n, 9n, 224n], __th_2);
    const __th_4 = xaCmodEmit([22n, 9n, 4n], __th_3);
    const __th_5 = xaCmodEmit([5n, "ne", lskip], __th_4);
    const __th_6 = xaCmodEmit([70n, 9n, 208n], __th_5);
    const __th_7 = xaCmodEmit([10n, 9n, 0n], __th_6);
    const __th_8 = xaCmodEmit([5n, "e", lskip], __th_7);
    const __th_9 = xaCmodEmit([2n, 10n, 9n, 16n], __th_8);
    const __th_10 = xaCmodEmit([71n, 224n, 10n], __th_9);
    const __th_11 = xaCmodEmit([0n, lskip], __th_10);
    const __th_12 = xaCmodEmit([1n, 7n, 0n], __th_11);
    const __th_13 = xaCmodEmit([7n, "rt_unwind_return"], __th_12);
    return cons(head(rr), __th_13);
  }
}

/** Fast path for 0-argument `(return-val)` that unwinds directly with `nil` (7). */
export function xaCgReturnvalNilIn(ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, movRi(7n, 7n), jmp("rt_unwind_return")));
}

/** Pair each lambda free-variable name with its boxed flag from the enclosing lexical environment. */
export function xaMakeFvarSpecs(fvars: unknown, lexenv: unknown, acc: unknown): unknown {
  if ((fvars === null)) {
    return reverse(acc);
  } else {
    const nm = head(fvars);
    const loc = xaLexLookup(nm, lexenv);
    const box = nth(2n, loc);
    const spec = cons(nm, box);
    return xaMakeFvarSpecs(tail(fvars), lexenv, cons(spec, acc));
  }
}

/** Compile `(lambda params body ...)` by registering its lifted body and emitting `rt_alloc_clo` plus environment capture stores. */
export function xaCgLambda(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ps = head(args);
  const body = tail(args);
  const fvars = xaLambdaFreeVars(ps, body, xaFnctxXfcenv(ctx));
  const fspecs = xaMakeFvarSpecs(fvars, xaFnctxXfcenv(ctx), null);
  const idp = xaCmodNextId(mod);
  const lid = head(idp);
  const m1 = tail(idp);
  const lrec = [lid, ps, body, fspecs];
  const m2 = xaCmodUpd(m1, _lams, cons(lrec, xaCmodXcmlams(m1)));
  const llbl = xaObjSym("xlam_", lid, m2);
  const arity = xaListLen(ps);
  const nenv = xaListLen(fvars);
  return cons(
    ctx,
    xaEmit(
      m2,
      leaRip(7n, llbl),
      movRi(6n, arity),
      movRi(2n, nenv),
      movRi(1n, 7n),
      call("rt_alloc_clo"),
      xaCgFillCloenv(fvars, 0n, ctx),
      xaFinishTail(intail, ctx)
    )
  );
}

/** Populate a freshly allocated closure's environment slots via write-barriered `rt_rem_slot` calls. */
export function xaCgFillCloenv(fvars: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((fvars === null)) {
    return mod;
  } else {
    const nm = head(fvars);
    const loc = xaLexLookup(nm, xaFnctxXfcenv(ctx));
    const m1 = xaEmitLoadLoc(loc, 6n, mod);
    const i8 = (idx * 8n);
    const off = (36n + i8);
    return xaEmit(
      m1,
      push(0n),
      push(0n),
      leaRm(7n, 0n, off),
      call("rt_rem_slot"),
      pop(0n),
      pop(0n),
      xaCgFillCloenv(tail(fvars), (idx + 1n), ctx)
    );
  }
}

/** Compile `(vec ...)` inline for up to 12 elements or via the variadic `rt_b_vec` runtime helper for larger vectors. */
export function xaCgVec(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const argc = xaListLen(args);
  if ((argc <= 12n)) {
    return xaCgInlineVec(args, argc, intail, ctx, mod);
  } else {
    return xaCgVariadicBuiltin("rt_b_vec", args, intail, ctx, mod);
  }
}

/** Dispatch a named call form to internal intrinsics, local closure calls, `__xa_b_` aliases, direct defuns, builtins, or indirect calls. */
export function xaCgCall(hname: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(hname, "__xa_par_vec")) {
    return xaCgVec(args, intail, ctx, mod);
  } else if (al_equal(hname, "__xa_par_ref")) {
    const prbi = [2n, "rt_b_vec_ref", "rt_clo_vec_ref"];
    return xaCgBuiltin(hname, prbi, args, intail, ctx, xaCgArityGuardBi(hname, prbi, args, xaCgCapGuard(hname, ctx, mod)));
  } else if ((al_equal(hname, "__xa_par_run") || al_equal(hname, "__xa_future"))) {
    const pbi = xaBuiltinInfo(hname);
    return xaCgBuiltin(hname, pbi, args, intail, ctx, xaCgArityGuardBi(hname, pbi, args, xaCgCapGuard(hname, ctx, mod)));
  } else {
    const lhit = xaLexLookup(hname, xaFnctxXfcenv(ctx));
    if ((al_bool((lhit === null)) === null)) {
      return xaCgIndirectCall(stringToSymbol(hname), args, intail, ctx, mod);
    } else if (al_truthy(xaBiAliasP(hname))) {
      return xaCgBiAliasCall(xaBiName(hname), args, intail, ctx, mod);
    } else if ((al_equal(hname, "xa-std-lparen") && (args === null))) {
      return xaCgCharstr(33600n, intail, ctx, mod);
    } else if ((al_equal(hname, "xa-std-rparen") && (args === null))) {
      return xaCgCharstr(33608n, intail, ctx, mod);
    } else if ((al_equal(hname, "__xa_str_range_to_sym") && al_equal(xaListLen(args), 3n))) {
      return xaCgFixed3("rt_str_range_to_sym", args, intail, ctx, mod);
    } else if ((al_equal(hname, "__xa_str_range_to_str") && al_equal(xaListLen(args), 3n))) {
      return xaCgFixed3("rt_str_range_to_str", args, intail, ctx, mod);
    } else if ((al_equal(hname, "__xa_slice_chk") && al_equal(xaListLen(args), 3n))) {
      return xaCgFixed3("rt_slice_chk", args, intail, ctx, mod);
    } else if ((al_equal(hname, "__xa_map_get_str_range") && al_equal(xaListLen(args), 4n))) {
      return xaCgFixed4("rt_map_get_str_range", args, intail, ctx, mod);
    } else if ((al_equal(hname, "__xa_str_range_eq") && al_equal(xaListLen(args), 4n))) {
      return xaCgFixed4("rt_str_range_eq", args, intail, ctx, mod);
    } else {
      const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
      if ((!(frec === null))) {
        return xaCgDefunCall(hname, frec, args, intail, ctx, xaCgArityGuardFn(hname, frec, args, mod));
      } else {
        const binfo = xaBuiltinInfo(hname);
        if ((al_bool((binfo === null)) === null)) {
          return xaCgBuiltin(hname, binfo, args, intail, ctx, xaCgArityGuardBi(hname, binfo, args, xaCgCapGuard(hname, ctx, mod)));
        } else {
          return xaCgIndirectCall(stringToSymbol(hname), args, intail, ctx, mod);
        }
      }
    }
  }
}

/**
 * Embedded-stdlib call sites that a user definition would otherwise hijack are spelled __xa_b_<builtin> (see
 * xa-prep-std-forms); they always resolve to the real builtin, never to a user function of the same name.
 */
export function xaCgBiAliasCall(bn: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const binfo = xaBuiltinInfo(bn);
  if ((binfo === null)) {
    return xaCgIndirectCall(stringToSymbol(bn), args, intail, ctx, mod);
  } else {
    return xaCgBuiltin(bn, binfo, args, intail, ctx, xaCgArityGuardBi(bn, binfo, args, xaCgCapGuard(bn, ctx, mod)));
  }
}

/** Load a pre-initialized singleton character string (`xa-std-lparen`/`xa-std-rparen`) from its fixed offset in `xa_bss_base`. */
export function xaCgCharstr(bssoff: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, leaRip(0n, "xa_bss_base"), movRm(0n, 0n, bssoff), xaFinishTail(intail, ctx)));
}

/** Evaluate call arguments left-to-right and spill each result into consecutive stack frame slots. */
export function xaCgEvalArgsToSlots(args: unknown, curslot: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaCgExpr(head(args), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rr);
    const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff(curslot), 0n));
    return xaCgEvalArgsToSlots(tail(args), (curslot + 1n), ctx1, m1);
  }
}

/** Evaluate indirect-call arguments left-to-right into descending stack slots matching `rt_call_clo`'s reverse-order argv layout. */
export function xaCgEvalArgsRevSlots(args: unknown, topslot: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaCgExpr(head(args), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rr);
    const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff(topslot), 0n));
    return xaCgEvalArgsRevSlots(tail(args), (topslot - 1n), ctx1, m1);
  }
}

/** Map 0-based call argument index (0..5) to the System V x86-64 register id (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`). */
export function xaArgReg(idx: bigint): bigint {
  if (al_equal(idx, 0n)) {
    return 7n;
  } else if (al_equal(idx, 1n)) {
    return 6n;
  } else if (al_equal(idx, 2n)) {
    return 2n;
  } else if (al_equal(idx, 3n)) {
    return 1n;
  } else if (al_equal(idx, 4n)) {
    return 8n;
  } else {
    return 9n;
  }
}

/** Reload the first up to 6 spilled call arguments from stack slots into System V argument registers. */
export function xaCgLoadCallRegsFrom(base: unknown, argc: unknown, idx: unknown, mod: unknown): unknown {
  if (((idx >= argc) || (idx >= 6n))) {
    return mod;
  } else {
    const sl = (base + idx);
    const reg = xaArgReg(idx);
    const m1 = xaEmit(mod, movRm(reg, 5n, xaSlotOff(sl)));
    return xaCgLoadCallRegsFrom(base, argc, (idx + 1n), m1);
  }
}

/** Copy spilled call arguments beyond index 5 into the thread-local extra-argument buffer at `gs:[512+]`. */
export function xaCgStoreExtraArgsFrom(base: unknown, argc: unknown, idx: unknown, mod: unknown): unknown {
  if ((idx >= argc)) {
    return mod;
  } else {
    const sl = (base + idx);
    const xidx = (idx - 6n);
    const x8 = (xidx * 8n);
    const xoff = (512n + x8);
    return xaEmit(
      mod,
      movRm(0n, 5n, xaSlotOff(sl)),
      movMr(11n, xoff, 0n),
      xaCgStoreExtraArgsFrom(base, argc, (idx + 1n))
    );
  }
}

/** Stage arguments beyond 6 into the thread-local extra-arg area and record the extra-arg count in `gs:[200]` (max 1030 args). */
export function xaCgSetupExtraArgsFrom(base: unknown, argc: unknown, mod: unknown): unknown {
  if ((argc <= 6n)) {
    return mod;
  } else {
    const xcnt = (argc - 6n);
    if ((xcnt > 1024n)) {
      throw new Error("Too many call arguments (max 1030)");
    } else {
      return xaEmit(
        mod,
        movRgs(11n, 0n),
        xaCgStoreExtraArgsFrom(base, argc, 6n),
        movRi(0n, xcnt),
        movGsr(200n, 0n)
      );
    }
  }
}

/** Copy spilled self-TCO argument values from temporary stack slots directly into parameter registers or home slots. */
export function xaCgSelfMoveDirect(locs: unknown, base: unknown, idx: unknown, mod: unknown): unknown {
  if ((locs === null)) {
    return mod;
  } else {
    const loc = head(locs);
    const sl = (base + idx);
    const off = xaSlotOff(sl);
    const kind = head(loc);
    const lidx = nth(1n, loc);
    if (al_equal(kind, 0n)) {
      return xaCgSelfMoveDirect(tail(locs), base, (idx + 1n), xaEmit(mod, movRm(lidx, 5n, off)));
    } else {
      return xaEmit(
        mod,
        movRm(0n, 5n, off),
        movMr(5n, xaSlotOff(lidx), 0n),
        xaCgSelfMoveDirect(tail(locs), base, (idx + 1n))
      );
    }
  }
}

/** Detect self-tail-call arguments that pass an unshadowed immutable parameter back to itself unchanged so no move is needed. */
export function xaSelfUnchangedP(arg: unknown, pname: unknown, loc: unknown, ctx: unknown): unknown {
  if ((symbolp(arg) === null)) {
    return null;
  } else if ((al_equal(String(arg), pname) === null)) {
    return null;
  } else if ((al_bool((xaAvlGet(pname, xaFnctxXfcmut(ctx)) === null)) === null)) {
    return null;
  } else {
    const curloc = xaLexLookup(pname, xaFnctxXfcenv(ctx));
    if ((curloc === null)) {
      return null;
    } else {
      return (
        al_equal(head(curloc), head(loc)) &&
        (al_equal(nth(1n, curloc), nth(1n, loc)) && al_equal(nth(2n, curloc), nth(2n, loc)))
      );
    }
  }
}

/** Filter self-tail-call arguments down to `(arg pname loc)` triples whose parameter value actually changes on the recursive step. */
export function xaSelfCollectChanged(args: unknown, pnames: unknown, parlocs: unknown, ctx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const arg = head(args);
    const pname = head(pnames);
    const loc = head(parlocs);
    if (al_truthy(xaSelfUnchangedP(arg, pname, loc, ctx))) {
      return xaSelfCollectChanged(tail(args), tail(pnames), tail(parlocs), ctx, acc);
    } else {
      const item = [arg, pname, loc];
      return xaSelfCollectChanged(tail(args), tail(pnames), tail(parlocs), ctx, cons(item, acc));
    }
  }
}

/** Emit a parameter store instruction into the module's cold code buffer (used by FBIP slow-path fallback). */
export function xaEmitStoreLocCold(loc: unknown, reg: unknown, mod: unknown): unknown {
  const kind = head(loc);
  const idx = nth(1n, loc);
  if (al_equal(kind, 0n)) {
    return xaCmodEmitCold([1n, idx, reg], mod);
  } else if (al_equal(kind, 2n)) {
    throw new Error("Compiler error: unboxed closure slot store");
  } else {
    return xaCmodEmitCold([3n, 5n, xaSlotOff(idx), reg], mod);
  }
}

/** Recognize an unshadowed `(cdr p)` expression targeting the same parameter `p` for FBIP cons-cell reuse. */
export function xaFbipCdrSelfP(expr: unknown, pname: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(expr) &&
    symbolp(head(expr)) &&
    al_equal(String(head(expr)), "cdr") &&
    al_equal(xaListLen(tail(expr)), 1n))) {
    const sym_2 = nth(1n, expr);
    if ((symbolp(sym_2) && al_equal(String(sym_2), pname))) {
      return xaUnshadowedBuiltinP("cdr", ctx, mod);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Match `-O2` linear-parameter self-TCO updates of the form `(cons newcar (cdr p))` eligible for in-place cons-car overwrite. */
export function xaFbipConsCdrMatch(arg: unknown, pname: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  if (((xaCmodO2P(mod) === null) || (!(al_equal(xaCgArenaDepth(ctx), 0n))))) {
    return null;
  } else if (al_truthy(xaFnctxXfcleaf(ctx))) {
    return null;
  } else if ((xaO2ParamLinearP(xaFnctxXfcfn(ctx), pname, mod) === null)) {
    return null;
  } else if (((pairp(arg) && symbolp(head(arg))) === null)) {
    return null;
  } else if (((al_equal(String(head(arg)), "cons") && al_equal(xaListLen(tail(arg)), 2n)) === null)) {
    return null;
  } else if (((!(xaLexLookup("cons", xaFnctxXfcenv(ctx)) === null)) ||
    (!(xaLexLookup("cdr", xaFnctxXfcenv(ctx)) === null)) ||
    (!(xaLexLookup(xaFnctxXfcfn(ctx), xaFnctxXfcenv(ctx)) === null)))) {
    return null;
  } else if ((xaUnshadowedBuiltinP("cons", ctx, mod) === null)) {
    return null;
  } else if ((xaFbipCdrSelfP(nth(2n, arg), pname, ctx, mod) === null)) {
    return null;
  } else if ((al_equal(xaEnvCountName(pname, xaFnctxXfcenv(ctx), 0n), 1n) === null)) {
    return null;
  } else if ((al_bool((xaAvlGet(pname, xaFnctxXfcmut(ctx)) === null)) === null)) {
    return null;
  } else {
    const curloc = xaLexLookup(pname, xaFnctxXfcenv(ctx));
    if ((curloc === null)) {
      return null;
    } else {
      return (
        al_equal(head(curloc), head(loc)) &&
        (al_equal(nth(1n, curloc), nth(1n, loc)) && al_equal(nth(2n, curloc), nth(2n, loc)))
      );
    }
  }
}

/**
 * Emit in-place FBIP cons-car update on young pairs ([TLS[16], TLS[24]) above the arena mark) with a cold-path
 * write-barrier (`rt_rem_slot`) and `nil`-allocation fallback.
 */
export function xaCgSelfStoreFbip(newcar: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaCgExpr(newcar, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rr);
  const lp1 = xaCmodLabel(".Lfbo", tail(rr));
  const lold = head(lp1);
  const lp2 = xaCmodLabel(".Lfbn", tail(lp1));
  const lnil = head(lp2);
  const lp3 = xaCmodLabel(".Lfbd", tail(lp2));
  const ldone = head(lp3);
  return cons(
    ctx1,
    xaEmit(
      tail(lp3),
      xaEmitLoadLoc(loc, 9n),
      movRgs(10n, 16n),
      cmpRr(9n, 10n),
      jcc("b", lold),
      movRgs(10n, 24n),
      cmpRr(9n, 10n),
      jcc("ae", lold),
      movRgs(10n, 65488n),
      cmpRr(9n, 10n),
      jcc("b", lold),
      movMr(9n, 7n, 0n),
      label(ldone),
      xaCmodEmitCold([0n, lold]),
      xaCmodEmitCold([10n, 9n, 7n]),
      xaCmodEmitCold([5n, "e", lnil]),
      xaCmodEmitCold([14n, 7n, 9n, 7n]),
      xaCmodEmitCold([1n, 6n, 0n]),
      xaCmodEmitCold([9n, "rt_rem_slot"]),
      xaCmodEmitCold([7n, ldone]),
      xaCmodEmitCold([0n, lnil]),
      xaCmodEmitCold([1n, 7n, 0n]),
      xaCmodEmitCold([4n, 6n, 7n]),
      xaCmodEmitCold([9n, "rt_b_cons"]),
      xaEmitStoreLocCold(loc, 0n),
      xaCmodEmitCold([7n, ldone])
    )
  );
}

/** Map a statically typed vector/struct parameter to its in-place FBIP vector-update runtime label for polymorphic `put`. */
export function xaO2VlinPutRtlbl(v: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(v, ctx, mod);
  if (al_equal(vt, "i64-vec")) {
    return "rt_fbip_i64_vec_set";
  } else if (al_equal(vt, "f64-vec")) {
    return "rt_fbip_f64_vec_set";
  } else if (al_equal(vt, "f32-vec")) {
    return "rt_fbip_f32_vec_set";
  } else if (al_equal(vt, "i32-vec")) {
    return "rt_fbip_i32_vec_set";
  } else if (al_equal(vt, "u8-vec")) {
    return "rt_fbip_u8_vec_set";
  } else if ((al_equal(vt, "vec") || al_truthy(xaBoxedVecTypeP(vt, mod)))) {
    return "rt_fbip_vec_set";
  } else {
    return null;
  }
}

/** Match `-O2` linear vector parameter updates (`vec-set`, typed `*-vec-set`, `f64-vec-axpy`, `put`) in self-TCO position. */
export function xaO2VlinMatch(arg: unknown, pname: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  if (((xaCmodO2P(mod) === null) || (!(al_equal(xaCgArenaDepth(ctx), 0n))))) {
    return null;
  } else if (al_truthy(xaFnctxXfcleaf(ctx))) {
    return null;
  } else if ((xaO2ParamVlinP(xaFnctxXfcfn(ctx), pname, mod) === null)) {
    return null;
  } else if (((pairp(arg) && symbolp(head(arg))) === null)) {
    return null;
  } else if ((al_bool((xaAvlGet(pname, xaFnctxXfcmut(ctx)) === null)) === null)) {
    return null;
  } else {
    const curloc = xaLexLookup(pname, xaFnctxXfcenv(ctx));
    if (((curloc === null) || (!(al_truthy(xaLocEqP(curloc, loc)))))) {
      return null;
    } else {
      const op = String(head(arg));
      const args = tail(arg);
      if (((!(al_equal(xaListLen(args), 3n))) || (xaUnshadowedBuiltinP(op, ctx, mod) === null))) {
        return null;
      } else if (al_equal(op, "f64-vec-axpy")) {
        if (al_truthy(xaO2IsVarP(nth(2n, args), pname))) {
          return cons("rt_fbip_f64_vec_axpy", args);
        } else {
          return null;
        }
      } else if ((!(al_truthy(xaO2IsVarP(head(args), pname))))) {
        return null;
      } else if (al_equal(op, "i64-vec-set")) {
        return cons("rt_fbip_i64_vec_set", args);
      } else if (al_equal(op, "vec-set")) {
        return cons("rt_fbip_vec_set", args);
      } else if (al_equal(op, "f64-vec-set")) {
        return cons("rt_fbip_f64_vec_set", args);
      } else if (al_equal(op, "f32-vec-set")) {
        return cons("rt_fbip_f32_vec_set", args);
      } else if (al_equal(op, "i32-vec-set")) {
        return cons("rt_fbip_i32_vec_set", args);
      } else if (al_equal(op, "u8-vec-set")) {
        return cons("rt_fbip_u8_vec_set", args);
      } else if (al_equal(op, "put")) {
        const rlbl = xaO2VlinPutRtlbl(head(args), ctx, mod);
        if ((rlbl === null)) {
          return null;
        } else {
          return cons(rlbl, args);
        }
      } else {
        return null;
      }
    }
  }
}

/** Match `-O2` linear map parameter updates (`map-put`, `put`) in self-TCO position for in-place `rt_fbip_map_put`. */
export function xaO2MlinMatch(arg: unknown, pname: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  if (((xaCmodO2P(mod) === null) || (!(al_equal(xaCgArenaDepth(ctx), 0n))))) {
    return null;
  } else if (al_truthy(xaFnctxXfcleaf(ctx))) {
    return null;
  } else if ((xaO2ParamMlinP(xaFnctxXfcfn(ctx), pname, mod) === null)) {
    return null;
  } else if (((pairp(arg) && symbolp(head(arg))) === null)) {
    return null;
  } else if ((al_bool((xaAvlGet(pname, xaFnctxXfcmut(ctx)) === null)) === null)) {
    return null;
  } else {
    const curloc = xaLexLookup(pname, xaFnctxXfcenv(ctx));
    if (((curloc === null) || (!(al_truthy(xaLocEqP(curloc, loc)))))) {
      return null;
    } else {
      const op = String(head(arg));
      const args = tail(arg);
      if (((!(al_equal(xaListLen(args), 3n))) || (xaUnshadowedBuiltinP(op, ctx, mod) === null))) {
        return null;
      } else if (((al_equal(op, "map-put") || al_equal(op, "put")) && al_truthy(xaO2IsVarP(head(args), pname)))) {
        return cons("rt_fbip_map_put", args);
      } else {
        return null;
      }
    }
  }
}

/** Attempt either vector-linear or map-linear FBIP matching on a self-TCO argument update. */
export function xaO2LinMatchAny(arg: unknown, pname: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  const vm = xaO2VlinMatch(arg, pname, loc, ctx, mod);
  if ((vm === null)) {
    return xaO2MlinMatch(arg, pname, loc, ctx, mod);
  } else {
    return vm;
  }
}

/** Emit an in-place FBIP 3-argument runtime call and store its returned container handle back into the parameter home. */
export function xaCgSelfStoreVlin(vmatch: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  const rr = xaCgFixed3(head(vmatch), tail(vmatch), null, ctx, mod);
  return cons(head(rr), xaEmitStoreLoc(loc, 0n, tail(rr)));
}

/**
 * Emit one self-TCO parameter update, selecting cons FBIP, vector/map linear FBIP, or general expression evaluation.
 * The written register leaves `:freeregs` (see `xa-self-claim-param-reg`) before any later update is generated.
 */
export function xaCgSelfStoreParam(arg: unknown, pname: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  return xaSelfClaimParamReg(loc, (
    al_truthy(xaFbipConsCdrMatch(arg, pname, loc, ctx, mod))
      ? xaCgSelfStoreFbip(nth(1n, arg), loc, ctx, mod)
      : (() => {
        const vm = xaO2LinMatchAny(arg, pname, loc, ctx, mod);
        if ((vm === null)) {
          return xaCgSelfStoreExpr(arg, loc, ctx, mod);
        } else {
          return xaCgSelfStoreVlin(vm, loc, ctx, mod);
        }
      })()
  ));
}

/**
 * A tail `let*` may hand a dead parameter's home register back to `:freeregs`; once a self-TCO update has written
 * the new value there, drop and reserve it so an inlined callee or scratch binding in a later update cannot clobber it.
 */
export function xaSelfClaimParamReg(loc: unknown, r: unknown): unknown {
  if (al_equal(head(loc), 0n)) {
    const reg = nth(1n, loc);
    const c = head(r);
    if (al_truthy(xaIntInListP(reg, xaFnctxXfcfreeregs(c)))) {
      return cons(
        xaCtxReserveReg(xaCtxWithFreeregs(c, xaO2UnrollDropReg(xaFnctxXfcfreeregs(c), reg, null)), reg),
        tail(r)
      );
    } else {
      return r;
    }
  } else {
    return r;
  }
}

/** Evaluate a self-TCO argument and write it into the parameter's register or stack slot, using atomic direct load when possible. */
export function xaCgSelfStoreExpr(arg: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  const kind = head(loc);
  const lidx = nth(1n, loc);
  if ((al_equal(kind, 0n) && al_truthy(xaAtomP(arg)))) {
    return cons(ctx, xaEmitAtomInto(arg, lidx, ctx, mod));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rr);
    const m1 = xaEmitStoreLoc(loc, 0n, tail(rr));
    return cons(ctx1, m1);
  }
}

/** Check whether any parameter of the current function lives unboxed in an XMM register (location kind 3). */
export function xaParlocsHasKind3P(parlocs: unknown): unknown {
  if ((parlocs === null)) {
    return null;
  } else if (al_equal(head(head(parlocs)), 3n)) {
    return true;
  } else {
    return xaParlocsHasKind3P(tail(parlocs));
  }
}

/** Partition changed self-TCO parameter updates into unboxed XMM (`kind 3`) updates and GPR/slot updates. */
export function xaSelfSplitK3(chg: unknown, k3acc: unknown, gpracc: unknown): unknown {
  if ((chg === null)) {
    return cons(reverse(k3acc), reverse(gpracc));
  } else {
    const it = head(chg);
    if (al_equal(head(nth(2n, it)), 3n)) {
      return xaSelfSplitK3(tail(chg), cons(it, k3acc), gpracc);
    } else {
      return xaSelfSplitK3(tail(chg), k3acc, cons(it, gpracc));
    }
  }
}

/** Verify all changed XMM f64 self-TCO arguments can be evaluated directly into scratch XMM registers without boxing. */
export function xaSelfK3AllUnboxableP(k3s: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((k3s === null)) {
    return true;
  } else if (al_truthy(xaF64UnboxableP(head(head(k3s)), ctx, mod, idx))) {
    return xaSelfK3AllUnboxableP(tail(k3s), (idx + 1n), ctx, mod);
  } else {
    return null;
  }
}

/** Evaluate unboxed f64 self-TCO arguments sequentially into scratch registers `xmm0..xmmN`. */
export function xaCgSelfK3EvalXmm(k3s: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((k3s === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(head(head(k3s)), idx, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgSelfK3EvalXmm(tail(k3s), (idx + 1n), ctx1, tail(r1));
  }
}

/** Move evaluated scratch XMM values into their final unboxed parameter XMM home registers. */
export function xaCgSelfK3CopyXmm(k3s: unknown, idx: unknown, mod: unknown): unknown {
  if ((k3s === null)) {
    return mod;
  } else {
    const txmm = nth(1n, nth(2n, head(k3s)));
    const m1 = (al_equal(txmm, idx) ? mod : xaEmit(mod, movsdXx(txmm, idx)));
    return xaCgSelfK3CopyXmm(tail(k3s), (idx + 1n), m1);
  }
}

/** Identify typed parameters in a self-TCO step whose new argument is not statically proven to match the declared parameter type. */
export function xaSelfCollectGuards(args: unknown, pnames: unknown, parlocs: unknown, ptypes: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const arg = head(args);
    const pname = head(pnames);
    const loc = head(parlocs);
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
      return xaSelfCollectGuards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc);
    } else if ((al_truthy(xaSelfUnchangedP(arg, pname, loc, ctx)) &&
      (xaAvlGet(pname, xaFnctxXfcmut(ctx)) === null))) {
      return xaSelfCollectGuards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc);
    } else if (al_equal(xaExprType(arg, ctx, mod), pt)) {
      return xaSelfCollectGuards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, acc);
    } else {
      return xaSelfCollectGuards(tail(args), tail(pnames), tail(parlocs), rpt, ctx, mod, cons(cons(pt, loc), acc));
    }
  }
}

/** Emit a runtime parameter type guard on a register or stack-slot parameter before jumping back to the self-TCO loop header. */
export function xaCgEmitSelfLocGuard(pt: unknown, loc: unknown, mod: unknown): unknown {
  const kind = head(loc);
  const lidx = nth(1n, loc);
  if (al_equal(kind, 0n)) {
    return xaCgEmitTypeGuard(pt, lidx, 0n, 7n, null, mod);
  } else if (al_equal(kind, 1n)) {
    const m1 = xaEmit(mod, movRm(0n, 5n, xaSlotOff(lidx)));
    return xaCgEmitTypeGuard(pt, 0n, 7n, 6n, null, m1);
  } else {
    return mod;
  }
}

/** Emit all required parameter type guards for changed self-TCO arguments. */
export function xaCgEmitSelfGuards(guards: unknown, mod: unknown): unknown {
  if ((guards === null)) {
    return mod;
  } else {
    const g = head(guards);
    return xaCgEmitSelfGuards(tail(guards), xaCgEmitSelfLocGuard(head(g), tail(g), mod));
  }
}

/** Pop leaf-function self-TCO arguments off the stack, unboxing and type-checking kind-3 XMM f64 parameters. */
export function xaCgSelfPopK3OrGpr(revlocs: unknown, mod: unknown): unknown {
  if ((revlocs === null)) {
    return mod;
  } else {
    const loc = head(revlocs);
    const kind = head(loc);
    const lidx = nth(1n, loc);
    if (al_equal(kind, 3n)) {
      const m1 = xaEmit(mod, pop(0n));
      const m1g = xaCgEmitTypeGuard("f64", 0n, 7n, 6n, null, m1);
      return xaCgSelfPopK3OrGpr(tail(revlocs), xaEmit(m1g, movsdXm(lidx, 0n, 3n)));
    } else {
      return xaCgSelfPopK3OrGpr(tail(revlocs), xaEmit(mod, pop(lidx)));
    }
  }
}

/** Reload spilled non-leaf self-TCO arguments into XMM (with f64 guard/unbox), GPR, or stack-slot parameter homes. */
export function xaCgSelfMoveK3OrGpr(locs: unknown, base: unknown, idx: unknown, mod: unknown): unknown {
  if ((locs === null)) {
    return mod;
  } else {
    const loc = head(locs);
    const sl = (base + idx);
    const off = xaSlotOff(sl);
    const kind = head(loc);
    const lidx = nth(1n, loc);
    if (al_equal(kind, 3n)) {
      return xaEmit(
        mod,
        movRm(0n, 5n, off),
        xaCgEmitTypeGuard("f64", 0n, 7n, 6n, null),
        movsdXm(lidx, 0n, 3n),
        xaCgSelfMoveK3OrGpr(tail(locs), base, (idx + 1n))
      );
    } else if (al_equal(kind, 0n)) {
      return xaCgSelfMoveK3OrGpr(tail(locs), base, (idx + 1n), xaEmit(mod, movRm(lidx, 5n, off)));
    } else {
      return xaEmit(
        mod,
        movRm(0n, 5n, off),
        movMr(5n, xaSlotOff(lidx), 0n),
        xaCgSelfMoveK3OrGpr(tail(locs), base, (idx + 1n))
      );
    }
  }
}

/** General spill-and-reload fallback for self-TCO functions that have unboxed XMM parameters when direct XMM evaluation cannot apply. */
export function xaCgSelfTcoK3Fallback(chg: unknown, guards: unknown, ctx: unknown, mod: unknown): unknown {
  const cargs = xaSelfExtractArgs(chg, null);
  const clocs = xaSelfExtractLocs(chg, null);
  if (al_truthy(xaFnctxXfcleaf(ctx))) {
    const ev = xaCgSelfPushArgs(cargs, ctx, mod);
    const m1 = xaCgSelfPopK3OrGpr(reverse(clocs), tail(ev));
    const m2 = xaCgEmitSelfGuards(guards, m1);
    return cons(head(ev), xaEmit(m2, jmp(xaFnctxXfcbodylbl(head(ev)))));
  } else {
    const cnt = xaListLen(chg);
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(cnt, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const ev = (
      (al_truthy(xaCmodO2P(mod)) && al_truthy(xaSelfHasVlinOrMlinP(chg, ctx1, mod)))
        ? xaCgSelfEvalChgToSlots(chg, base, xaFnctxXfcslot(ctx1), ctx1, mod)
        : xaCgEvalArgsToSlots(cargs, base, ctx1, mod)
    );
    const ctx2 = xaCtxRestoreCar(saved, ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgSelfMoveK3OrGpr(clocs, base, 0n, __th_2);
    const __th_4 = xaCgEmitSelfGuards(guards, __th_3);
    const __th_5 = xaCmodEmit([7n, xaFnctxXfcbodylbl(ctx2)], __th_4);
    return cons(ctx2, __th_5);
  }
}

/** Compile self-TCO jumps for functions with unboxed XMM f64 parameters, avoiding heap boxing when GPR updates are call-free. */
export function xaCgSelfTcoK3(chg: unknown, guards: unknown, ctx: unknown, mod: unknown): unknown {
  const sp = xaSelfSplitK3(chg, null, null);
  const k3s = head(sp);
  const gprs = tail(sp);
  if ((k3s === null)) {
    const r1 = xaCgSelfTcoGprBody(gprs, ctx, mod);
    const m1 = xaCgEmitSelfGuards(guards, tail(r1));
    return cons(head(r1), xaEmit(m1, jmp(xaFnctxXfcbodylbl(head(r1)))));
  } else if (((xaListLen(k3s) <= 4n) &&
    al_truthy(xaSelfK3AllUnboxableP(k3s, 0n, ctx, mod)) &&
    al_truthy(xaO2CallfreeExprsP(xaSelfExtractArgs(gprs, null), ctx, mod)))) {
    const ek = xaCgSelfK3EvalXmm(k3s, 0n, ctx, mod);
    const rg = ((gprs === null) ? ek : xaCgSelfTcoGprBody(gprs, head(ek), tail(ek)));
    const m1 = xaCgSelfK3CopyXmm(k3s, 0n, tail(rg));
    const m2 = xaCgEmitSelfGuards(guards, m1);
    return cons(head(rg), xaEmit(m2, jmp(xaFnctxXfcbodylbl(head(rg)))));
  } else {
    return xaCgSelfTcoK3Fallback(chg, guards, ctx, mod);
  }
}

/** Dispatch changed GPR/slot self-TCO parameter updates to the 1-arg, 2-arg conflict-aware, or multi-arg peeling emitters. */
export function xaCgSelfTcoGprBody(chg: unknown, ctx: unknown, mod: unknown): unknown {
  const nchg = xaListLen(chg);
  if (al_equal(nchg, 1n)) {
    return xaCgSelfTco1Body(head(chg), ctx, mod);
  } else if (al_equal(nchg, 2n)) {
    return xaCgSelfTco2Body(head(chg), nth(1n, chg), ctx, mod);
  } else {
    return xaCgSelfTcoMultiBody(chg, ctx, mod);
  }
}

/** Compile a self-recursive tail call into an in-place parameter update and jump to the loop body label with required type guards. */
export function xaCgSelfTcoSmart(args: unknown, ctx: unknown, mod: unknown): unknown {
  const chg = xaSelfCollectChanged(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, null);
  if ((chg === null)) {
    return cons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))));
  } else {
    const ptypes = xaTypFnParams(xaFnctxXfcfn(ctx), mod);
    const guards = (
      (ptypes === null)
        ? null
        : xaSelfCollectGuards(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ptypes, ctx, mod, null)
    );
    if (al_truthy(xaParlocsHasKind3P(xaFnctxXfcparlocs(ctx)))) {
      return xaCgSelfTcoK3(chg, guards, ctx, mod);
    } else {
      const r1 = xaCgSelfTcoGprBody(chg, ctx, mod);
      const m1 = xaCgEmitSelfGuards(guards, tail(r1));
      return cons(head(r1), xaEmit(m1, jmp(xaFnctxXfcbodylbl(head(r1)))));
    }
  }
}

/** Emit a single changed parameter update for self-TCO. */
export function xaCgSelfTco1Body(c1: unknown, ctx: unknown, mod: unknown): unknown {
  return xaCgSelfStoreParam(head(c1), nth(1n, c1), nth(2n, c1), ctx, mod);
}

/** Collect all currently visible lexical variable names aliased to a given register or stack slot location. */
export function xaEnvVarsAtLoc(env: unknown, kind: unknown, lidx: unknown, seen: unknown, acc: unknown): unknown {
  if ((env === null)) {
    return acc;
  } else {
    const ent = head(env);
    const vname = head(ent);
    if (((stringp(vname) === null) || (al_bool((xaAvlGet(vname, seen) === null)) === null))) {
      return xaEnvVarsAtLoc(tail(env), kind, lidx, seen, acc);
    } else {
      const nseen = xaAvlPut(vname, true, seen);
      const vloc = tail(ent);
      if ((al_equal(head(vloc), kind) && al_equal(nth(1n, vloc), lidx))) {
        return xaEnvVarsAtLoc(tail(env), kind, lidx, nseen, cons(vname, acc));
      } else {
        return xaEnvVarsAtLoc(tail(env), kind, lidx, nseen, acc);
      }
    }
  }
}

/** Check whether an expression references any variable name from a given list. */
export function xaExprUsesAnyVarP(expr: unknown, vnames: unknown): unknown {
  if ((vnames === null)) {
    return null;
  } else if (al_truthy(xaExprUsesVarP(expr, head(vnames)))) {
    return true;
  } else {
    return xaExprUsesAnyVarP(expr, tail(vnames));
  }
}

/** Determine whether evaluating an expression reads the parameter or any lexical alias sharing its target location. */
export function xaExprConflictsLocP(expr: unknown, pname: unknown, loc: unknown, ctx: unknown): unknown {
  const aliases = xaEnvVarsAtLoc(xaFnctxXfcenv(ctx), head(loc), nth(1n, loc), null, null);
  return xaExprUsesAnyVarP(expr, cons(pname, aliases));
}

/** Emit two changed self-TCO updates without spilling whenever one order avoids location clobbering (reordering pure expressions). */
export function xaCgSelfTco2Body(c1: unknown, c2: unknown, ctx: unknown, mod: unknown): unknown {
  const a1 = head(c1);
  const p1 = nth(1n, c1);
  const l1 = nth(2n, c1);
  const a2 = head(c2);
  const p2 = nth(1n, c2);
  const l2 = nth(2n, c2);
  if ((xaExprConflictsLocP(a2, p1, l1, ctx) === null)) {
    return xaCgSelfTco2SeqBody(a1, p1, l1, a2, p2, l2, ctx, mod);
  } else if (((xaExprConflictsLocP(a1, p2, l2, ctx) === null) &&
    al_truthy(xaPureExprP(a1, ctx, mod)) &&
    al_truthy(xaPureExprP(a2, ctx, mod)))) {
    return xaCgSelfTco2SeqBody(a2, p2, l2, a1, p1, l1, ctx, mod);
  } else {
    return xaCgSelfTcoSpillBody([c1, c2], ctx, mod);
  }
}

/** Emit two non-conflicting self-TCO parameter updates directly in sequence. */
export function xaCgSelfTco2SeqBody(e1: unknown, p1: unknown, l1: unknown, e2: unknown, p2: unknown, l2: unknown, ctx: unknown, mod: unknown): unknown {
  const r1 = xaCgSelfStoreParam(e1, p1, l1, ctx, mod);
  return xaCgSelfStoreParam(e2, p2, l2, head(r1), tail(r1));
}

/** Project the argument expressions out of a list of changed self-TCO `(arg pname loc)` items. */
export function xaSelfExtractArgs(chg: unknown, acc: unknown): unknown {
  if ((chg === null)) {
    return reverse(acc);
  } else {
    return xaSelfExtractArgs(tail(chg), cons(head(head(chg)), acc));
  }
}

/** Project the destination locations out of a list of changed self-TCO `(arg pname loc)` items. */
export function xaSelfExtractLocs(chg: unknown, acc: unknown): unknown {
  if ((chg === null)) {
    return reverse(acc);
  } else {
    return xaSelfExtractLocs(tail(chg), cons(nth(2n, head(chg)), acc));
  }
}

/** Check whether any remaining self-TCO update expression depends on a location about to be overwritten. */
export function xaSelfItemsConflictLocP(items: unknown, pname: unknown, loc: unknown, ctx: unknown): unknown {
  if ((items === null)) {
    return null;
  } else if (al_truthy(xaExprConflictsLocP(head(head(items)), pname, loc, ctx))) {
    return true;
  } else {
    return xaSelfItemsConflictLocP(tail(items), pname, loc, ctx);
  }
}

/** Pick a conflict-free self-TCO parameter update that can be written directly in place (only reordering pure expressions). */
export function xaSelfPickPeel(rem: unknown, prev: unknown, ctx: unknown, mod: unknown): unknown {
  if ((rem === null)) {
    return null;
  } else {
    const it = head(rem);
    const tail_2 = tail(rem);
    const arg = head(it);
    const pname = nth(1n, it);
    const loc = nth(2n, it);
    if ((prev === null)) {
      if ((xaSelfItemsConflictLocP(tail_2, pname, loc, ctx) === null)) {
        return cons(it, tail_2);
      } else if (al_truthy(xaPureExprP(arg, ctx, mod))) {
        return xaSelfPickPeel(tail_2, cons(it, prev), ctx, mod);
      } else {
        return null;
      }
    } else if ((xaPureExprP(arg, ctx, mod) === null)) {
      return null;
    } else if (((xaSelfItemsConflictLocP(prev, pname, loc, ctx) === null) &&
      (xaSelfItemsConflictLocP(tail_2, pname, loc, ctx) === null))) {
      return cons(it, xaRevPrepend(prev, tail_2));
    } else {
      return xaSelfPickPeel(tail_2, cons(it, prev), ctx, mod);
    }
  }
}

/** Repeatedly peel conflict-free self-TCO updates in place and spill only the remaining cyclic/conflicting subset. */
export function xaCgSelfTcoMultiBody(chg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((chg === null)) {
    return cons(ctx, mod);
  } else if ((tail(chg) === null)) {
    return xaCgSelfTco1Body(head(chg), ctx, mod);
  } else {
    const pick = xaSelfPickPeel(chg, null, ctx, mod);
    if ((pick === null)) {
      return xaCgSelfTcoSpillBody(chg, ctx, mod);
    } else {
      const it = head(pick);
      const nrem = tail(pick);
      const r1 = xaCgSelfStoreParam(head(it), nth(1n, it), nth(2n, it), ctx, mod);
      return xaCgSelfTcoMultiBody(nrem, head(r1), tail(r1));
    }
  }
}

/** Evaluate leaf-function self-TCO arguments and push them onto the hardware stack to resolve cycles without frame slots. */
export function xaCgSelfPushArgs(cargs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cargs === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rr = xaCgExpr(head(cargs), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rr);
    const m1 = xaEmit(tail(rr), push(0n));
    return xaCgSelfPushArgs(tail(cargs), ctx1, m1);
  }
}

/** Pop pushed leaf-function self-TCO values in reverse order into their destination parameter registers. */
export function xaCgSelfPopLocs(revlocs: unknown, mod: unknown): unknown {
  if ((revlocs === null)) {
    return mod;
  } else {
    const loc = head(revlocs);
    const lidx = nth(1n, loc);
    return xaCgSelfPopLocs(tail(revlocs), xaEmit(mod, pop(lidx)));
  }
}

/** Check whether every expression in a list has the exact static type `ty`. */
export function xaO2AllTypeP(args: unknown, ty: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_equal(xaExprType(head(args), ctx, mod), ty)) {
    return xaO2AllTypeP(tail(args), ty, ctx, mod);
  } else {
    return null;
  }
}

/** Check whether a static type supports `len` without throwing a runtime type error. */
export function xaO2LenSafeTypeP(ty: unknown, mod: unknown): unknown {
  if ((stringp(ty) === null)) {
    return null;
  } else if ((al_equal(ty, "str") ||
    al_equal(ty, "vec") ||
    al_equal(ty, "map") ||
    al_equal(ty, "i64-vec") ||
    al_equal(ty, "f64-vec") ||
    al_equal(ty, "slice") ||
    al_equal(ty, "f32-vec") ||
    al_equal(ty, "i32-vec") ||
    al_equal(ty, "u8-vec"))) {
    return true;
  } else {
    return al_or(xaAdtTypeP(ty, mod), () => numberp(xaTypStructNf(ty, mod)));
  }
}

/** Recognize fixnum arithmetic/bitwise/comparison builtins that cannot throw once operands are proven fixnums. */
export function xaO2SpillFxOpP(hname: unknown, argc: unknown): unknown {
  if ((al_equal(hname, "fx-") && (al_equal(argc, 1n) || al_equal(argc, 2n)))) {
    return true;
  } else if ((!(al_equal(argc, 2n)))) {
    return null;
  } else {
    return (
      al_equal(hname, "fx+") ||
      (
        al_equal(hname, "fx*") ||
        (
          al_equal(hname, "fxand") ||
          (
            al_equal(hname, "fxor") ||
            (
              al_equal(hname, "fxxor") ||
              (
                al_equal(hname, "fxshl") ||
                (
                  al_equal(hname, "fxshr") ||
                  (
                    al_equal(hname, "fx<") ||
                    (
                      al_equal(hname, "fx>") ||
                      (al_equal(hname, "fx<=") || (al_equal(hname, "fx>=") || al_equal(hname, "fx=")))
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
}

/** Recognize generic numeric builtins that are total/error-free once operands are proven fixnums or f64s. */
export function xaO2SpillNumOpP(hname: unknown, argc: unknown): unknown {
  if ((al_equal(hname, "-") && (al_equal(argc, 1n) || al_equal(argc, 2n)))) {
    return true;
  } else if ((!(al_equal(argc, 2n)))) {
    return null;
  } else {
    return (
      al_equal(hname, "+") ||
      (
        al_equal(hname, "*") ||
        (
          al_equal(hname, "<") ||
          (
            al_equal(hname, ">") ||
            (al_equal(hname, "<=") || (al_equal(hname, ">=") || al_equal(hname, "=")))
          )
        )
      )
    );
  }
}

/** Recognize `f64` arithmetic and comparison builtins that are total once operands are proven `f64`. */
export function xaO2SpillF64OpP(hname: unknown, argc: unknown): unknown {
  if ((!(al_equal(argc, 2n)))) {
    return null;
  } else {
    return (
      al_equal(hname, "f64+") ||
      (
        al_equal(hname, "f64-") ||
        (
          al_equal(hname, "f64*") ||
          (
            al_equal(hname, "f64<") ||
            (
              al_equal(hname, "f64>") ||
              (al_equal(hname, "f64<=") || (al_equal(hname, "f64>=") || al_equal(hname, "f64=")))
            )
          )
        )
      )
    );
  }
}

/** Recognize pure, total type-predicate and equality builtins safe to reorder across FBIP spills. */
export function xaO2SpillPredOpP(hname: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 2n) && (al_equal(hname, "eq") || al_equal(hname, "equal")))) {
    return true;
  } else if ((!(al_equal(argc, 1n)))) {
    return null;
  } else {
    return (
      al_equal(hname, "not") ||
      (
        al_equal(hname, "null") ||
        (
          al_equal(hname, "pairp") ||
          (
            al_equal(hname, "numberp") ||
            (
              al_equal(hname, "stringp") ||
              (
                al_equal(hname, "symbolp") ||
                (
                  al_equal(hname, "vecp") ||
                  (
                    al_equal(hname, "mapp") ||
                    (
                      al_equal(hname, "f64p") ||
                      (
                        al_equal(hname, "i64-vecp") ||
                        (
                          al_equal(hname, "f64-vecp") ||
                          (
                            al_equal(hname, "f32-vecp") ||
                            (
                              al_equal(hname, "i32-vecp") ||
                              (
                                al_equal(hname, "u8-vecp") ||
                                (al_equal(hname, "functionp") || (al_equal(hname, "pidp") || al_equal(hname, "slicep")))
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
}

/** Verify a builtin call is pure and cannot raise a runtime error under the current inferred operand types. */
export function xaO2SpillSafeOpP(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaO2SpillPredOpP(hname, argc))) {
    return true;
  } else if (al_truthy(xaO2SpillFxOpP(hname, argc))) {
    return xaO2AllTypeP(args, 1n, ctx, mod);
  } else if (al_truthy(xaO2SpillNumOpP(hname, argc))) {
    if (al_truthy(xaO2AllTypeP(args, 1n, ctx, mod))) {
      return true;
    } else if ((al_equal(argc, 2n) &&
      (al_equal(hname, "+") ||
        al_equal(hname, "-") ||
        al_equal(hname, "*") ||
        al_equal(hname, "<") ||
        al_equal(hname, ">") ||
        al_equal(hname, "=")))) {
      return xaO2AllTypeP(args, "f64", ctx, mod);
    } else {
      return null;
    }
  } else if (al_truthy(xaO2SpillF64OpP(hname, argc))) {
    return xaO2AllTypeP(args, "f64", ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "len"))) {
    return xaO2LenSafeTypeP(xaExprType(head(args), ctx, mod), mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "string-length"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "str");
  } else if ((al_equal(argc, 1n) && al_equal(hname, "vec-len"))) {
    const ty = xaExprType(head(args), ctx, mod);
    return (
      al_equal(ty, "vec")
        ? true
        : al_or(xaAdtTypeP(ty, mod), () => (stringp(ty) && numberp(xaTypStructNf(ty, mod))))
    );
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i64-vec-len"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "i64-vec");
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f64-vec-len"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "f64-vec");
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f32-vec-len"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "f32-vec");
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i32-vec-len"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "i32-vec");
  } else if ((al_equal(argc, 1n) && al_equal(hname, "u8-vec-len"))) {
    return al_equal(xaExprType(head(args), ctx, mod), "u8-vec");
  } else {
    return null;
  }
}

/** Worklist verifier proving expressions are side-effect-free and error-free so reordering around linear FBIP updates is sound. */
export function xaO2SpillSafeLoop(stk: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    const expr = head(item);
    const ctx = tail(item);
    if (((expr === null) || numberp(expr) || stringp(expr))) {
      return xaO2SpillSafeLoop(rem, mod);
    } else if (symbolp(expr)) {
      const sn = String(expr);
      if ((al_equal(sn, "t") || (al_bool((xaLexLookup(sn, xaFnctxXfcenv(ctx)) === null)) === null))) {
        return xaO2SpillSafeLoop(rem, mod);
      } else {
        return null;
      }
    } else if ((pairp(expr) === null)) {
      return null;
    } else {
      const hd = head(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hname = String(hd);
        const args = tail(expr);
        if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
          return xaO2SpillSafeLoop(rem, mod);
        } else if (al_equal(hname, "__xa_uniq")) {
          return xaO2SpillSafeLoop((pairp(tail(args)) ? cons(cons(nth(1n, args), ctx), rem) : rem), mod);
        } else if ((al_equal(hname, "and") || al_equal(hname, "or") || al_equal(hname, "progn"))) {
          return xaO2SpillSafeLoop(xaO2CfPushList(args, ctx, rem), mod);
        } else if (al_equal(hname, "if")) {
          const argc = xaListLen(args);
          if (((argc < 2n) || (argc > 3n))) {
            return null;
          } else {
            const ctxThn = xaNarrowCtxForTest(head(args), ctx, mod);
            const wl1 = cons(cons(head(args), ctx), cons(cons(nth(1n, args), ctxThn), rem));
            const wl2 = (al_equal(argc, 3n) ? cons(cons(nth(2n, args), ctx), wl1) : wl1);
            return xaO2SpillSafeLoop(wl2, mod);
          }
        } else if (al_equal(hname, "let")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const pr = xaO2CfPushBnds(head(args), ctx, rem);
            if ((pr === null)) {
              return null;
            } else {
              const ctx2 = xaExprTypeBindLet(head(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod);
              return xaO2SpillSafeLoop(xaO2CfPushList(tail(args), ctx2, tail(pr)), mod);
            }
          }
        } else if (al_equal(hname, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return null;
          } else {
            const pr = xaO2CfLetstarStep(head(args), ctx, mod, rem);
            if ((pr === null)) {
              return null;
            } else {
              return xaO2SpillSafeLoop(xaO2CfPushList(tail(args), head(pr), tail(pr)), mod);
            }
          }
        } else if ((al_truthy(xaUnshadowedBuiltinP(hname, ctx, mod)) &&
          al_truthy(xaO2SpillSafeOpP(hname, args, xaListLen(args), ctx, mod)))) {
          return xaO2SpillSafeLoop(xaO2CfPushList(args, ctx, rem), mod);
        } else {
          return null;
        }
      }
    }
  }
}

/** Check that every expression in a list is pure and error-free for safe self-TCO spill reordering. */
export function xaO2SpillSafeExprsP(exprs: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2SpillSafeLoop(xaO2CfPushList(exprs, ctx, null), mod);
}

/** Check that a single expression is pure and error-free for safe reordering. */
export function xaO2SpillSafeExprP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2SpillSafeLoop([cons(expr, ctx)], mod);
}

/** Alias for `xa-o2-spill-safe-exprs-p` proving total purity across a list of expressions. */
export function xaO2TrulyPureExprsP(exprs: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2SpillSafeExprsP(exprs, ctx, mod);
}

/** Alias for `xa-o2-spill-safe-expr-p` proving total purity for a single expression. */
export function xaO2TrulyPureExprP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2SpillSafeExprP(expr, ctx, mod);
}

/** Check whether a linear-update target location is the final item in the changed self-TCO list. */
export function xaVlinIsLastChgP(chg: unknown, vloc: unknown): unknown {
  if ((chg === null)) {
    return null;
  } else if ((tail(chg) === null)) {
    return xaLocEqP(nth(2n, head(chg)), vloc);
  } else {
    return xaVlinIsLastChgP(tail(chg), vloc);
  }
}

/** Verify both the linear-update operands and sibling self-TCO arguments are pure/error-free before reordering. */
export function xaVlinArgsPureP(vp: unknown, nvs: unknown, ctx: unknown, mod: unknown): unknown {
  return xaO2SpillSafeExprsP(xaAppendFast(tail(head(vp)), xaSelfExtractArgs(nvs, null)), ctx, mod);
}

/** Gate deciding whether a linear vector/map FBIP update can be deferred after evaluating sibling self-TCO arguments. */
export function xaVlinSpillReorderOkP(vp: unknown, nvs: unknown, ctx: unknown, mod: unknown): unknown {
  return xaVlinArgsPureP(vp, nvs, ctx, mod);
}

/** Partition changed self-TCO updates into ordinary updates and linear vector/map FBIP updates. */
export function xaSelfSplitVlin(chg: unknown, ctx: unknown, mod: unknown, nvacc: unknown, vacc: unknown): unknown {
  if ((chg === null)) {
    return cons(reverse(nvacc), reverse(vacc));
  } else {
    const it = head(chg);
    const vm = xaO2LinMatchAny(head(it), nth(1n, it), nth(2n, it), ctx, mod);
    if ((vm === null)) {
      return xaSelfSplitVlin(tail(chg), ctx, mod, cons(it, nvacc), vacc);
    } else {
      return xaSelfSplitVlin(tail(chg), ctx, mod, nvacc, cons(cons(vm, nth(2n, it)), vacc));
    }
  }
}

/** Check whether a self-TCO update list contains any vector-linear or map-linear FBIP candidate. */
export function xaSelfHasVlinOrMlinP(chg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((chg === null)) {
    return null;
  } else {
    const it = head(chg);
    if ((al_bool((xaO2LinMatchAny(head(it), nth(1n, it), nth(2n, it), ctx, mod) === null)) === null)) {
      return true;
    } else {
      return xaSelfHasVlinOrMlinP(tail(chg), ctx, mod);
    }
  }
}

/** Check whether any self-TCO argument appearing after a linear FBIP update reads the linear parameter's location. */
export function xaSelfVpConflictsAfterP(vloc: unknown, chg: unknown, ctx: unknown): unknown {
  if ((chg === null)) {
    return null;
  } else {
    const it = head(chg);
    if (al_truthy(xaLocEqP(nth(2n, it), vloc))) {
      return xaSelfItemsConflictLocP(tail(chg), nth(1n, it), vloc, ctx);
    } else {
      return xaSelfVpConflictsAfterP(vloc, tail(chg), ctx);
    }
  }
}

/** Evaluate spilled self-TCO updates into temp slots, firing linear FBIP in place once no later argument reads that location. */
export function xaCgSelfEvalChgToSlots(chg: unknown, curslot: unknown, guardSlot: unknown, ctx: unknown, mod: unknown): unknown {
  if ((chg === null)) {
    return cons(ctx, mod);
  } else {
    const it = head(chg);
    const rest = tail(chg);
    const arg = nth(0n, it);
    const pname = nth(1n, it);
    const loc = nth(2n, it);
    const lm = (
      (al_truthy(xaCmodO2P(mod)) && (xaFnctxXfcleaf(ctx) === null))
        ? xaO2LinMatchAny(arg, pname, loc, ctx, mod)
        : null
    );
    const rr = (
      ((al_bool((lm === null)) === null) && (xaSelfItemsConflictLocP(rest, pname, loc, ctx) === null))
        ? xaCgFixed3(head(lm), tail(lm), null, ctx, mod)
        : xaCgExpr(arg, null, ctx, mod)
    );
    const ctx1 = xaCtxRestoreCar(guardSlot, rr);
    const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff(curslot), 0n));
    return xaCgSelfEvalChgToSlots(rest, (curslot + 1n), guardSlot, ctx1, m1);
  }
}

/** Standard non-leaf self-TCO spill path: evaluate changed arguments to temp slots, then copy into parameter homes. */
export function xaCgSelfTcoSpillStd(cargs: unknown, clocs: unknown, chg: unknown, ctx: unknown, mod: unknown): unknown {
  const cnt = xaListLen(chg);
  const saved = xaFnctxXfcslot(ctx);
  const sp = xaCtxAllocSlots(cnt, ctx);
  const base = head(sp);
  const ctx1 = tail(sp);
  const ev = (
    (al_truthy(xaCmodO2P(mod)) && al_truthy(xaSelfHasVlinOrMlinP(chg, ctx1, mod)))
      ? xaCgSelfEvalChgToSlots(chg, base, xaFnctxXfcslot(ctx1), ctx1, mod)
      : xaCgEvalArgsToSlots(cargs, base, ctx1, mod)
  );
  const ctx2 = xaCtxRestoreCar(saved, ev);
  const m1 = xaCgSelfMoveDirect(clocs, base, 0n, tail(ev));
  return cons(ctx2, m1);
}

/** Handle cyclic or conflicting self-TCO updates via leaf push/pop, reordered linear-FBIP spill, or standard temp-slot spill. */
export function xaCgSelfTcoSpillBody(chg: unknown, ctx: unknown, mod: unknown): unknown {
  const cargs = xaSelfExtractArgs(chg, null);
  const clocs = xaSelfExtractLocs(chg, null);
  if (al_truthy(xaFnctxXfcleaf(ctx))) {
    const ev = xaCgSelfPushArgs(cargs, ctx, mod);
    const m1 = xaCgSelfPopLocs(reverse(clocs), tail(ev));
    return cons(head(ev), m1);
  } else {
    const spv = (al_truthy(xaCmodO2P(mod)) ? xaSelfSplitVlin(chg, ctx, mod, null, null) : null);
    if (((al_bool((spv === null)) === null) && pairp(tail(spv)) && (tail(tail(spv)) === null))) {
      const nvs = head(spv);
      const vp = head(tail(spv));
      if ((nvs === null)) {
        return xaCgSelfStoreVlin(head(vp), tail(vp), ctx, mod);
      } else if ((al_truthy(xaSelfVpConflictsAfterP(tail(vp), chg, ctx)) &&
        al_truthy(xaVlinSpillReorderOkP(vp, nvs, ctx, mod)))) {
        const cnt = xaListLen(nvs);
        const saved = xaFnctxXfcslot(ctx);
        const sp = xaCtxAllocSlots(cnt, ctx);
        const base = head(sp);
        const ctx1 = tail(sp);
        const ev = xaCgEvalArgsToSlots(xaSelfExtractArgs(nvs, null), base, ctx1, mod);
        const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), ev);
        const vr = xaCgSelfStoreVlin(head(vp), tail(vp), ctx2, tail(ev));
        const ctx3 = xaCtxRestoreCar(saved, vr);
        const m1 = xaCgSelfMoveDirect(xaSelfExtractLocs(nvs, null), base, 0n, tail(vr));
        return cons(ctx3, m1);
      } else {
        return xaCgSelfTcoSpillStd(cargs, clocs, chg, ctx, mod);
      }
    } else {
      return xaCgSelfTcoSpillStd(cargs, clocs, chg, ctx, mod);
    }
  }
}

/** Tear down the callee-saved frame and jump through `rt_tail_guard` with target label `flbl` and guard code `tg`. */
export function xaEmitTailGuardJmpTo(flbl: unknown, tg: unknown, mod: unknown): unknown {
  return xaEmit(
    mod,
    movRm(15n, 5n, -32n),
    movRm(14n, 5n, -24n),
    movRm(3n, 5n, -16n),
    movRr(4n, 5n),
    pop(5n),
    leaRip(11n, flbl),
    movRi(0n, tg),
    jmp("rt_tail_guard")
  );
}

/** Emit the final call or tail-call jump (restoring callee-saved frame) to a direct user function label. */
export function xaCgDefunFinish(flbl: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_eq(intail, sym("tail-jmp")) || (al_equal(intail, true) && (xaCmodRetguard(mod) === null)))) {
    return cons(ctx, xaEmitTailJmpTo(flbl, xaEmitProfExitIn(ctx, mod)));
  } else if ((al_equal(intail, true) || al_eq(intail, sym("scalar-tail")))) {
    const tg = xaCgTailGuardCode(xaCmodRetguard(mod), xaCgScalarReturnP(ctx, mod));
    if ((numberp(tg) && (xaFnctxXfcleaf(ctx) === null))) {
      return cons(ctx, xaEmitTailGuardJmpTo(flbl, tg, xaEmitProfExitIn(ctx, mod)));
    } else {
      return cons(ctx, xaFinishTail(true, ctx, xaEmit(mod, call(flbl))));
    }
  } else {
    const m0 = xaClearMvIf2(intail, mod);
    return cons(ctx, xaEmit(m0, call(flbl)));
  }
}

/** Fast-path direct 1-argument user function call loading the argument into rdi (7) without spill slots. */
export function xaCgDefunCall1(flbl: unknown, arg0: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(arg0))) {
    return xaCgDefunFinish(flbl, intail, ctx, xaEmitAtomInto(arg0, 7n, ctx, mod));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg0, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    return xaCgDefunFinish(flbl, intail, ctx1, m1);
  }
}

/** Check whether an atomic expression is a local variable living in a specific GPR `reg`. */
export function xaCgAtomReadsRegP(expr: unknown, reg: unknown, ctx: unknown): unknown {
  if ((symbolp(expr) === null)) {
    return null;
  } else {
    const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
    return (al_bool((!(loc === null))) && (al_equal(head(loc), 0n) && al_equal(nth(1n, loc), reg)));
  }
}

/** Check whether an atomic expression is pure, immutable, and survives arbitrary subexpression evaluation without clobber. */
export function xaCgAtomCallSafeP(expr: unknown, ctx: unknown): unknown {
  if ((al_truthy(xaAtomInP(expr, ctx)) && al_truthy(xaCgAtomPureP(expr, ctx)))) {
    if (symbolp(expr)) {
      const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
      if (((!(loc === null)) && al_equal(head(loc), 0n))) {
        return xaCgCalleeSavedP(nth(1n, loc));
      } else {
        return true;
      }
    } else {
      return true;
    }
  } else {
    return null;
  }
}

/** Scan call arguments returning `nil` if all are atomic, the sole non-atomic index `0..argc-1`, or `-1` if 2+ are non-atomic. */
export function xaCgFindNonatomIdx(args: unknown, idx: unknown, nonidx: unknown, ctx: unknown): unknown {
  if ((args === null)) {
    return nonidx;
  } else if (al_truthy(xaAtomInP(head(args), ctx))) {
    return xaCgFindNonatomIdx(tail(args), (idx + 1n), nonidx, ctx);
  } else if ((nonidx === null)) {
    return xaCgFindNonatomIdx(tail(args), (idx + 1n), idx, ctx);
  } else {
    return -1n;
  }
}

/** Verify that every leading argument before index `k` is pure and call-safe so evaluating argument `k` first preserves semantics. */
export function xaCgLeadingCallSafeP(args: unknown, idx: unknown, k: unknown, ctx: unknown): unknown {
  if (((args === null) || (idx >= k))) {
    return true;
  } else if ((xaCgAtomCallSafeP(head(args), ctx) === null)) {
    return null;
  } else {
    return xaCgLeadingCallSafeP(tail(args), (idx + 1n), k, ctx);
  }
}

/** Load all atomic arguments (skipping index `skipidx` if non-nil) directly into System V argument registers `0..argc-1`. */
export function xaCgLoadFastAtoms(args: unknown, idx: unknown, skipidx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return mod;
  } else if (((!(skipidx === null)) && al_equal(idx, skipidx))) {
    return xaCgLoadFastAtoms(tail(args), (idx + 1n), skipidx, ctx, mod);
  } else {
    return xaCgLoadFastAtoms(tail(args), (idx + 1n), skipidx, ctx, xaEmitAtomInto(head(args), xaArgReg(idx), ctx, mod));
  }
}

/** Zero-spill direct call fast path for `2..6` arguments when at most one argument (at index `0..3`) is non-atomic. */
export function xaCgDefunCallFast(flbl: unknown, args: unknown, nonidx: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((nonidx === null)) {
    return xaCgDefunFinish(flbl, intail, ctx, xaCgLoadFastAtoms(args, 0n, null, ctx, mod));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const rk = xaCgExpr(nth(nonidx, args), null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, rk);
    const __th_1 = xaEmit(tail(rk), movRr(xaArgReg(nonidx), 0n));
    const __th_2 = xaCgLoadFastAtoms(args, 0n, nonidx, ctx1, __th_1);
    return xaCgDefunFinish(flbl, intail, ctx1, __th_2);
  }
}

/** Evaluate arguments for an inlined callee, aliasing immutable local symbols directly and binding expressions to regs/slots. */
export function xaCgInlineEvalArgs(params: unknown, args: unknown, outerctx: unknown, curctx: unknown, ienv: unknown, mod: unknown): unknown {
  if ((params === null)) {
    return [ienv, curctx, mod];
  } else {
    const pname = String(head(params));
    const arg = head(args);
    if (symbolp(arg)) {
      return xaCgInlineArgSym(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod);
    } else {
      return xaCgInlineArgExpr(pname, arg, tail(params), tail(args), outerctx, curctx, ienv, mod);
    }
  }
}

/** Zero-copy fast path aliasing an inlined parameter directly to an unboxed immutable caller variable's location. */
export function xaCgInlineArgSym(pname: unknown, arg: unknown, remp: unknown, rema: unknown, outerctx: unknown, curctx: unknown, ienv: unknown, mod: unknown): unknown {
  const aname = String(arg);
  const aloc = xaLexLookup(aname, xaFnctxXfcenv(outerctx));
  const isbox = al_bool((al_bool((xaAvlGet(aname, xaFnctxXfcboxed(outerctx)) === null)) === null));
  const ismut = al_bool((al_bool((xaAvlGet(aname, xaFnctxXfcmut(outerctx)) === null)) === null));
  if (((al_bool((aloc === null)) === null) && (isbox === null) && (ismut === null))) {
    return xaCgInlineEvalArgs(remp, rema, outerctx, curctx, cons(cons(pname, aloc), ienv), mod);
  } else {
    return xaCgInlineArgExpr(pname, arg, remp, rema, outerctx, curctx, ienv, mod);
  }
}

/** Evaluate a non-aliased argument of an inlined callee into a free callee-saved register or a stack slot. */
export function xaCgInlineArgExpr(pname: unknown, arg: unknown, remp: unknown, rema: unknown, outerctx: unknown, curctx: unknown, ienv: unknown, mod: unknown): unknown {
  const fregs = xaFnctxXfcfreeregs(curctx);
  if ((al_bool((fregs === null)) === null)) {
    return xaCgInlineArgReg(pname, arg, head(fregs), tail(fregs), remp, rema, outerctx, curctx, ienv, mod);
  } else {
    const sp = xaCtxAllocSlot(curctx);
    const sl = head(sp);
    const ctx1 = tail(sp);
    const evctx = xaFnctxUpd(
      outerctx,
      _slot,
      xaFnctxXfcslot(ctx1),
      _maxslot,
      xaFnctxXfcmaxslot(ctx1),
      _freeregs,
      xaFnctxXfcfreeregs(ctx1)
    );
    const rr = xaCgExpr(arg, null, evctx, mod);
    const ctx2 = xaFnctxUpd(ctx1, _maxslot, xaFnctxXfcmaxslot(head(rr)));
    const mod2 = xaEmit(tail(rr), movMr(5n, xaSlotOff(sl), 0n));
    const nenv = cons(cons(pname, [1n, sl, 0n]), ienv);
    return xaCgInlineEvalArgs(remp, rema, outerctx, ctx2, nenv, mod2);
  }
}

/** Evaluate an inlined argument expression into a free callee-saved register and reserve it against subsequent arguments. */
export function xaCgInlineArgReg(pname: unknown, arg: unknown, reg: unknown, remregs: unknown, remp: unknown, rema: unknown, outerctx: unknown, curctx: unknown, ienv: unknown, mod: unknown): unknown {
  const evctx = xaFnctxUpd(
    outerctx,
    _slot,
    xaFnctxXfcslot(curctx),
    _maxslot,
    xaFnctxXfcmaxslot(curctx),
    _freeregs,
    xaFnctxXfcfreeregs(curctx)
  );
  if (al_truthy(xaAtomP(arg))) {
    return xaCgInlineArgRegAtom(pname, arg, reg, remregs, remp, rema, outerctx, curctx, evctx, ienv, mod);
  } else {
    const rr = xaCgExpr(arg, null, evctx, mod);
    const ctx2 = xaFnctxUpd(curctx, _maxslot, xaFnctxXfcmaxslot(head(rr)), _freeregs, remregs);
    const outerctx2 = xaCtxReserveReg(outerctx, reg);
    const mod2 = xaEmit(tail(rr), movRr(reg, 0n));
    const nenv = cons(cons(pname, [0n, reg, 0n]), ienv);
    return xaCgInlineEvalArgs(remp, rema, outerctx2, ctx2, nenv, mod2);
  }
}

/** Atomic fast path loading an inlined argument directly into a free callee-saved register. */
export function xaCgInlineArgRegAtom(pname: unknown, arg: unknown, reg: unknown, remregs: unknown, remp: unknown, rema: unknown, outerctx: unknown, curctx: unknown, evctx: unknown, ienv: unknown, mod: unknown): unknown {
  const mod2 = xaEmitAtomInto(arg, reg, evctx, mod);
  const ctx2 = xaFnctxUpd(curctx, _freeregs, remregs);
  const outerctx2 = xaCtxReserveReg(outerctx, reg);
  const nenv = cons(cons(pname, [0n, reg, 0n]), ienv);
  return xaCgInlineEvalArgs(remp, rema, outerctx2, ctx2, nenv, mod2);
}

/** Seed the inlined callee's static type and FBIP unique-ownership table from the caller's argument expressions. */
export function xaInlineFixEnv(params: unknown, args: unknown, pu: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const pname = String(head(params));
    const arg = head(args);
    const flg = xaFixFlag(null, null, arg, ctx, mod);
    const pt = ((pu === null) ? null : head(pu));
    const rpu = ((pu === null) ? null : tail(pu));
    const acc1 = cons(cons(pname, flg), acc);
    const acc2 = (
      ((!(pt === null)) && (!(xaCgUniqueExprBase(arg, ctx, mod) === null)))
        ? cons(cons(("__u:" + pname), cons(pt, xaCgArenaDepth(ctx))), acc1)
        : acc1
    );
    return xaInlineFixEnv(tail(params), tail(args), rpu, ctx, mod, acc2);
  }
}

/** Inline a small user function directly at an expression call site in a fresh child `xa-fnctx`. */
export function xaCgInlineCallExpr(hname: unknown, irec: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const params = nth(1n, irec);
  const bexpr = nth(2n, irec);
  const ispeel = ((pairp(tail(tail(tail(irec)))) && al_truthy(nth(3n, irec))) ? true : null);
  const ad = xaCgArenaDepth(ctx);
  const uhit = xaUqUtblGet(hname, xaCmodUtbl(mod));
  const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
  const initfix = (al_equal(ad, 0n) ? null : [cons("__xa_arena_depth", ad)]);
  const ifix = xaInlineFixEnv(params, args, pu, ctx, mod, initfix);
  const ev = xaCgInlineEvalArgs(params, args, ctx, ctx, null, mod);
  const ienv = head(ev);
  const ctx1 = nth(1n, ev);
  const mod1 = nth(2n, ev);
  const ndepth = (al_truthy(ispeel) ? 4n : (xaFnctxXfcinlinedepth(ctx) + 1n));
  const ictx = makeXaFnctx(
    "",
    "",
    ienv,
    null,
    xaFnctxXfcslot(ctx1),
    xaFnctxXfcmaxslot(ctx1),
    null,
    null,
    null,
    null,
    null,
    xaFnctxXfcfreeregs(ctx1),
    ndepth,
    ifix
  );
  const rb = xaCgExpr(bexpr, intail, ictx, mod1);
  const ctxf = xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(head(rb)));
  return cons(ctxf, tail(rb));
}

/** Inline a small user predicate directly into branch-context (`xa-cg-branch`) to eliminate intermediate boolean materialization. */
export function xaCgInlineCallBranch(hname: unknown, irec: unknown, args: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const params = nth(1n, irec);
  const bexpr = nth(2n, irec);
  const ispeel = ((pairp(tail(tail(tail(irec)))) && al_truthy(nth(3n, irec))) ? true : null);
  const ad = xaCgArenaDepth(ctx);
  const uhit = xaUqUtblGet(hname, xaCmodUtbl(mod));
  const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
  const initfix = (al_equal(ad, 0n) ? null : [cons("__xa_arena_depth", ad)]);
  const ifix = xaInlineFixEnv(params, args, pu, ctx, mod, initfix);
  const ev = xaCgInlineEvalArgs(params, args, ctx, ctx, null, mod);
  const ienv = head(ev);
  const ctx1 = nth(1n, ev);
  const mod1 = nth(2n, ev);
  const ndepth = (al_truthy(ispeel) ? 4n : (xaFnctxXfcinlinedepth(ctx) + 1n));
  const ictx = makeXaFnctx(
    "",
    "",
    ienv,
    null,
    xaFnctxXfcslot(ctx1),
    xaFnctxXfcmaxslot(ctx1),
    null,
    null,
    null,
    null,
    null,
    xaFnctxXfcfreeregs(ctx1),
    ndepth,
    ifix
  );
  const rb = xaCgBranch(bexpr, wanttrue, lbl, ictx, mod1);
  const ctxf = xaFnctxUpd(ctx, _maxslot, xaFnctxXfcmaxslot(head(rb)));
  return cons(ctxf, tail(rb));
}

/** Compile a direct user function call, enforcing arity and choosing between inlining and direct/tail invocation. */
export function xaCgDefunCall(hname: unknown, frec: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const fid = head(frec);
  const expected = nth(1n, frec);
  const argc = xaListLen(args);
  if ((!(al_equal(argc, expected)))) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))));
  } else {
    const flbl = xaFnLblOf(fid, hname, mod);
    const maxd = (al_truthy(xaCmodO2P(mod)) ? 4n : 2n);
    const caninl = (
      al_bool((xaCmodXcmprof(mod) === null)) &&
      (
        al_bool((xaFnctxXfcleaf(ctx) === null)) &&
        (
          al_bool((!(al_eq(xaCgCallTailMode(hname, intail, ctx, mod), sym("scalar-tail"))))) &&
          (
            (
              (al_bool((!(al_equal(intail, true)))) && al_bool((!(al_equal(intail, 2n))))) ||
              al_bool((!(al_equal(xaCmodDeclaredRetcnt(hname, mod), 1n))))
            ) &&
            (
              al_bool((xaFnctxXfcinlinedepth(ctx) < maxd)) &&
              al_bool((!(al_equal(hname, xaFnctxXfcfn(ctx)))))
            )
          )
        )
      )
    );
    if (al_truthy(caninl)) {
      return xaCgDefunTryInline(hname, flbl, argc, args, intail, ctx, mod);
    } else {
      return xaCgDefunCallDirect(hname, flbl, argc, args, intail, ctx, mod);
    }
  }
}

/** Check whether a function's parameter-type list contains any non-trivial runtime type guard. */
export function xaPtypesHasGuardP(ptypes: unknown): unknown {
  if ((ptypes === null)) {
    return null;
  } else {
    const pt = head(ptypes);
    if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
      return xaPtypesHasGuardP(tail(ptypes));
    } else {
      return true;
    }
  }
}

/** Check whether `--trace` instrumentation is currently active in the compilation module. */
export function xaTraceActiveP(mod: unknown): unknown {
  const tfn = xaCmodTraceFn(mod);
  if ((tfn === null)) {
    return null;
  } else {
    return al_bool((al_len(tfn) > 0n));
  }
}

/** Recognize literal `nil` or `'nil` (when `nil` is not lexically shadowed) for `list` parameter-type satisfaction. */
export function xaNilLitP(arg: unknown, ctx: unknown): unknown {
  if ((arg === null)) {
    return true;
  } else if ((symbolp(arg) && al_equal(String(arg), "nil"))) {
    return al_bool((xaLexLookup("nil", xaFnctxXfcenv(ctx)) === null));
  } else {
    return (
      pairp(arg) &&
      (
        symbolp(head(arg)) &&
        (
          al_equal(String(head(arg)), "quote") &&
          (pairp(tail(arg)) && (al_bool((tail(tail(arg)) === null)) && al_bool((nth(1n, arg) === null))))
        )
      )
    );
  }
}

/** Check whether a call argument's static type satisfies a callee parameter's declared type without a runtime guard. */
export function xaArgTypedMatchP(pt: unknown, arg: unknown, allowbig: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else if (al_equal(pt, 1n)) {
    if (al_truthy(allowbig)) {
      return al_equal(xaExprType(arg, ctx, mod), 1n);
    } else {
      return xaExprFixnumP(arg, ctx, mod);
    }
  } else {
    const at = xaExprType(arg, ctx, mod);
    if (al_equal(pt, "vec")) {
      return (al_equal(at, "vec") ? true : al_or(xaBoxedVecTypeP(at, mod), () => xaRawStructP(at, mod)));
    } else if (al_equal(pt, "list")) {
      return (al_equal(at, "list") ? true : (al_equal(at, "pair") ? true : xaNilLitP(arg, ctx)));
    } else {
      return al_equal(at, pt);
    }
  }
}

/** Verify every argument in a call statically satisfies the callee's declared parameter types. */
export function xaArgsUncheckedOkP(ptypes: unknown, args: unknown, allowbig: unknown, ctx: unknown, mod: unknown): unknown {
  if (((ptypes === null) || (args === null))) {
    return true;
  } else if (al_truthy(xaArgTypedMatchP(head(ptypes), head(args), allowbig, ctx, mod))) {
    return xaArgsUncheckedOkP(tail(ptypes), tail(args), allowbig, ctx, mod);
  } else {
    return null;
  }
}

/** Verify arguments statically satisfy declared parameter types so an inlined callee can omit entry type guards. */
export function xaInlineArgsTypedOkP(ptypes: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  return xaArgsUncheckedOkP(ptypes, args, null, ctx, mod);
}

/** Select the unchecked `$u` entry point of a typed callee at `-O2` when all arguments statically satisfy its parameter guards. */
export function xaCallULbl(hname: unknown, flbl: unknown, argc: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaCmodO2P(mod)) &&
    (argc <= 6n) &&
    (xaCmodXcmprof(mod) === null) &&
    (xaCmodSandboxP(mod) === null) &&
    (xaTraceActiveP(mod) === null))) {
    const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
    if ((frec === null)) {
      return flbl;
    } else if ((nth(3n, frec) === null)) {
      return flbl;
    } else {
      const ptypes = xaTypFnParams(hname, mod);
      if ((xaPtypesHasGuardP(ptypes) === null)) {
        return flbl;
      } else {
        const allowbig = xaBodyIsRawI64CtorP(hname, nth(3n, frec), mod);
        if (al_truthy(xaArgsUncheckedOkP(ptypes, args, allowbig, ctx, mod))) {
          return (flbl + "$u");
        } else {
          return flbl;
        }
      }
    }
  } else {
    return flbl;
  }
}

/** Inline a direct call if the callee is in the inline table and passes argument-type and return-guard checks; else call directly. */
export function xaCgDefunTryInline(hname: unknown, flbl: unknown, argc: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ihit = xaSbGet(hname, xaCmodXcminline(mod));
  if (((al_bool((ihit === null)) === null) &&
    al_equal(head(tail(ihit)), argc) &&
    al_truthy(xaInlineArgsTypedOkP(xaTypFnParams(hname, mod), args, ctx, mod)) &&
    (xaFnNeedsRetGuardP(hname, mod) === null))) {
    return xaCgInlineCallExpr(hname, tail(ihit), args, intail, ctx, mod);
  } else {
    return xaCgDefunCallDirect(hname, flbl, argc, args, intail, ctx, mod);
  }
}

/** Count how many parameters of a typed function pass in GPRs versus unboxed XMM registers under the `$f64` ABI. */
export function xaF64abiCountParts(ptypes: unknown, ng: unknown, nf: unknown): unknown {
  if ((ptypes === null)) {
    return cons(ng, nf);
  } else if (al_equal(head(ptypes), "f64")) {
    return xaF64abiCountParts(tail(ptypes), ng, (nf + 1n));
  } else {
    return xaF64abiCountParts(tail(ptypes), (ng + 1n), nf);
  }
}

/** Check whether every call argument is unboxable (`f64`) or type-matched (GPR) for calling a `$f64` unboxed-ABI entry. */
export function xaF64abiCallArgsUnboxOkP(ptypes: unknown, args: unknown, ctx: unknown, mod: unknown, depth: unknown): unknown {
  if (((ptypes === null) || (args === null))) {
    return (al_bool((ptypes === null)) && al_bool((args === null)));
  } else {
    const pt = head(ptypes);
    const arg = head(args);
    const ok = (
      al_equal(pt, "f64")
        ? al_or(
          ((depth <= 7n) ? xaF64UnboxableP(arg, ctx, mod, depth) : null),
          () => al_equal(xaExprType(arg, ctx, mod), "f64")
        )
        : xaArgTypedMatchP(pt, arg, null, ctx, mod)
    );
    if (al_truthy(ok)) {
      return xaF64abiCallArgsUnboxOkP(tail(ptypes), tail(args), ctx, mod, depth);
    } else {
      return null;
    }
  }
}

/** Spill live caller XMM scratch registers `xmm0..cnt-1` onto the stack before evaluating a nested `$f64` ABI call. */
export function xaCgSaveXmmsLoop(idx: unknown, cnt: unknown, mod: unknown): unknown {
  if ((idx >= cnt)) {
    return mod;
  } else {
    return xaCgSaveXmmsLoop((idx + 1n), cnt, xaEmit(mod, movsdMx(4n, (idx * 8n), idx)));
  }
}

/** Restore previously saved caller XMM scratch registers `xmm0..cnt-1` after a nested `$f64` ABI call. */
export function xaCgRestXmmsLoop(idx: unknown, cnt: unknown, mod: unknown): unknown {
  if ((idx >= cnt)) {
    return mod;
  } else {
    return xaCgRestXmmsLoop((idx + 1n), cnt, xaEmit(mod, movsdXm(idx, 4n, (idx * 8n))));
  }
}

/** Load staged unboxed `f64` call arguments from stack slots into `xmm0..nf64-1` right before calling `$f64`. */
export function xaCgLoadF64RspLoop(base: unknown, idx: unknown, cnt: unknown, mod: unknown): unknown {
  if ((idx >= cnt)) {
    return mod;
  } else {
    return xaCgLoadF64RspLoop(base, (idx + 1n), cnt, xaEmit(mod, movsdXm(idx, 4n, ((base + idx) * 8n))));
  }
}

/** Load staged GPR call arguments from frame slots into System V argument registers before calling `$f64`. */
export function xaCgLoadGprRbpLoop(base: unknown, idx: unknown, cnt: unknown, mod: unknown): unknown {
  if ((idx >= cnt)) {
    return mod;
  } else {
    return xaCgLoadGprRbpLoop(base, (idx + 1n), cnt, xaEmit(mod, movRm(xaArgReg(idx), 5n, xaSlotOff((base + idx)))));
  }
}

/** Evaluate mixed GPR and unboxed `f64` arguments left-to-right into their respective staging slots for a `$f64` ABI call. */
export function xaCgF64abiEvalCallArgs(ptypes: unknown, args: unknown, savecnt: unknown, fi: unknown, gprbase: unknown, gi: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const pt = head(ptypes);
    const arg = head(args);
    const saved = xaFnctxXfcslot(ctx);
    if (al_equal(pt, "f64")) {
      const rr = (
        al_truthy(xaF64UnboxableP(arg, ctx, mod, 0n))
          ? xaCgF64Unboxed(arg, 0n, ctx, mod)
          : (() => {
            const er = xaCgExpr(arg, null, ctx, mod);
            return cons(head(er), xaEmit(tail(er), movsdXm(0n, 0n, 3n)));
          })()
      );
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaEmit(tail(rr), movsdMx(4n, ((savecnt + fi) * 8n), 0n));
      return xaCgF64abiEvalCallArgs(tail(ptypes), tail(args), savecnt, (fi + 1n), gprbase, gi, ctx1, m1);
    } else {
      const rr = xaCgExpr(arg, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaEmit(tail(rr), movMr(5n, xaSlotOff((gprbase + gi)), 0n));
      return xaCgF64abiEvalCallArgs(tail(ptypes), tail(args), savecnt, fi, gprbase, (gi + 1n), ctx1, m1);
    }
  }
}

/** Emit a full `$f64` unboxed-ABI call sequence, preserving caller XMMs, staging args, calling `flbl$f64`, and optionally boxing `xmm0`. */
export function xaCgF64abiCallEmit(flbl: unknown, ptypes: unknown, args: unknown, savecnt: unknown, dstxmm: unknown, intail: unknown, isboxed: unknown, ctx: unknown, mod: unknown): unknown {
  const cts = xaF64abiCountParts(ptypes, 0n, 0n);
  const ngpr = head(cts);
  const nf64 = tail(cts);
  const totstack = (savecnt + nf64);
  const evstack = (al_equal(al_mod(totstack, 2n), 0n) ? totstack : (totstack + 1n));
  const stackbytes = (evstack * 8n);
  const saved = xaFnctxXfcslot(ctx);
  const sp = ((ngpr > 0n) ? xaCtxAllocSlots(ngpr, ctx) : cons(saved, ctx));
  const gprbase = head(sp);
  const ctx1 = tail(sp);
  const m0 = ((stackbytes > 0n) ? xaEmit(mod, subRi(4n, stackbytes)) : mod);
  const m1 = xaCgSaveXmmsLoop(0n, savecnt, m0);
  const ev = xaCgF64abiEvalCallArgs(ptypes, args, savecnt, 0n, gprbase, 0n, ctx1, m1);
  const ctx2 = xaCtxRestoreCar(saved, ev);
  const m2 = xaCgLoadF64RspLoop(savecnt, 0n, nf64, tail(ev));
  const m3 = ((al_equal(savecnt, 0n) && (stackbytes > 0n)) ? xaEmit(m2, addRi(4n, stackbytes)) : m2);
  const m4 = xaCgLoadGprRbpLoop(gprbase, 0n, ngpr, m3);
  const m5 = (al_truthy(isboxed) ? xaClearMvIf2(intail, m4) : m4);
  const m6 = xaEmit(m5, call((flbl + "$f64")));
  if (al_truthy(isboxed)) {
    const m7 = xaCgF64BoxXmm0(m6);
    return cons(ctx2, xaFinishTail(intail, ctx2, m7));
  } else {
    const m7 = ((dstxmm > 0n) ? xaEmit(m6, movsdXx(dstxmm, 0n)) : m6);
    const m8 = xaCgRestXmmsLoop(0n, savecnt, m7);
    const m9 = (((savecnt > 0n) && (stackbytes > 0n)) ? xaEmit(m8, addRi(4n, stackbytes)) : m8);
    return cons(ctx2, m9);
  }
}

/** Compile a direct non-inlined user call via self-TCO, `$f64` unboxed ABI, `$u` unchecked entry, fast 1-6 arg paths, or general spill. */
export function xaCgDefunCallDirect(hname: unknown, flbl: unknown, argc: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(argc, 0n)) {
    return xaCgDefunCall0(hname, flbl, intail, ctx, mod);
  } else {
    const isself = (
      al_equal(intail, true) &&
      (al_equal(hname, xaFnctxXfcfn(ctx)) && al_bool((al_len(xaFnctxXfcbodylbl(ctx)) > 0n)))
    );
    if (al_truthy(isself)) {
      return xaCgSelfTcoSmart(args, ctx, mod);
    } else if ((al_truthy(xaCmodO2P(mod)) &&
      (xaFnctxXfcleaf(ctx) === null) &&
      (xaCmodXcmprof(mod) === null) &&
      (xaCmodSandboxP(mod) === null) &&
      (xaTraceActiveP(mod) === null) &&
      al_truthy(xaO2FnF64abiP(hname, mod)) &&
      al_truthy(xaF64abiCallArgsUnboxOkP(xaTypFnParams(hname, mod), args, ctx, mod, 0n)))) {
      return xaCgF64abiCallEmit(flbl, xaTypFnParams(hname, mod), args, 0n, 0n, intail, true, ctx, mod);
    } else {
      const tflbl = xaCallULbl(hname, flbl, argc, args, ctx, mod);
      const tailMode = xaCgCallTailMode(hname, intail, ctx, mod);
      if (al_equal(argc, 1n)) {
        return xaCgDefunCall1(tflbl, head(args), tailMode, ctx, mod);
      } else if ((argc <= 6n)) {
        const nonidx = xaCgFindNonatomIdx(args, 0n, null, ctx);
        if (((!(al_equal(nonidx, -1n))) &&
          ((argc < 6n) || (xaCgAtomReadsRegP(nth(5n, args), 8n, ctx) === null)) &&
          ((nonidx === null) ||
            al_equal(nonidx, 0n) ||
            ((nonidx <= 3n) && al_truthy(xaCgLeadingCallSafeP(args, 0n, nonidx, ctx)))))) {
          return xaCgDefunCallFast(tflbl, args, nonidx, tailMode, ctx, mod);
        } else {
          const saved = xaFnctxXfcslot(ctx);
          const sp = xaCtxAllocSlots(argc, ctx);
          const base = head(sp);
          const ctx1 = tail(sp);
          const ev = xaCgEvalArgsToSlots(args, base, ctx1, mod);
          const ctx2 = xaCtxRestoreCar(saved, ev);
          const __th_1 = ev;
          const __th_2 = tail(__th_1);
          const __th_3 = xaCgSetupExtraArgsFrom(base, argc, __th_2);
          const __th_4 = xaCgLoadCallRegsFrom(base, argc, 0n, __th_3);
          return xaCgDefunFinish(tflbl, tailMode, ctx2, __th_4);
        }
      } else {
        const saved = xaFnctxXfcslot(ctx);
        const sp = xaCtxAllocSlots(argc, ctx);
        const base = head(sp);
        const ctx1 = tail(sp);
        const ev = xaCgEvalArgsToSlots(args, base, ctx1, mod);
        const ctx2 = xaCtxRestoreCar(saved, ev);
        const __th_1 = ev;
        const __th_2 = tail(__th_1);
        const __th_3 = xaCgSetupExtraArgsFrom(base, argc, __th_2);
        const __th_4 = xaCgLoadCallRegsFrom(base, argc, 0n, __th_3);
        return xaCgDefunFinish(tflbl, tailMode, ctx2, __th_4);
      }
    }
  }
}

/** Compile a 0-argument direct user function call as a self-TCO loop jump or standard call/tail-jump. */
export function xaCgDefunCall0(hname: unknown, flbl: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isself = (
    al_equal(intail, true) &&
    (al_equal(hname, xaFnctxXfcfn(ctx)) && al_bool((al_len(xaFnctxXfcbodylbl(ctx)) > 0n)))
  );
  if (al_truthy(isself)) {
    return cons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))));
  } else {
    return xaCgDefunFinish(flbl, xaCgCallTailMode(hname, intail, ctx, mod), ctx, mod);
  }
}

/** Tear down the current stack frame (restoring `r15`, `r14`, `rbx`, `rbp`) and emit a tail `jmp` to the callee. */
export function xaEmitTailJmpTo(flbl: unknown, mod: unknown): unknown {
  return xaEmit(
    mod,
    movRm(15n, 5n, -32n),
    movRm(14n, 5n, -24n),
    movRm(3n, 5n, -16n),
    movRr(4n, 5n),
    pop(5n),
    jmp(flbl)
  );
}

/** Compile a higher-order closure call, lowering unshadowed known-fn tail calls directly and using `rt_tail_guard` for O(1) tail calls. */
export function xaCgIndirectCall(fnexpr: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(intail, true) &&
    symbolp(fnexpr) &&
    (!(fnexpr === null)) &&
    (!(al_eq(fnexpr, true))) &&
    al_truthy((() => {
      const fnm = String(fnexpr);
      return (
        (!al_truthy(xaBiAliasP(fnm)))
          ? (
            (xaLexLookup(fnm, xaFnctxXfcenv(ctx)) === null)
              ? (() => {
                const frec = xaSbGetVal(fnm, xaCmodXcmfuns(mod));
                return (al_bool((!(frec === null))) && al_equal(xaListLen(args), nth(1n, frec)));
              })()
              : null
          )
          : null
      );
    })()))) {
    const fnm = String(fnexpr);
    return xaCgDefunCall(fnm, xaSbGetVal(fnm, xaCmodXcmfuns(mod)), args, intail, ctx, mod);
  } else {
    const argc = xaListLen(args);
    const saved = xaFnctxXfcslot(ctx);
    const tot = (argc + 1n);
    const sp = xaCtxAllocSlots(tot, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const fnslot = (base + argc);
    const arg0sl = (fnslot - 1n);
    const rfn = xaCgExpr(fnexpr, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rfn);
    const m1 = xaEmit(tail(rfn), movMr(5n, xaSlotOff(fnslot), 0n));
    const ev = xaCgEvalArgsRevSlots(args, arg0sl, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, ev);
    const m2 = tail(ev);
    const m3 = xaEmit(m2, movRm(7n, 5n, xaSlotOff(fnslot)));
    const m4 = xaEmit(m3, movRi(6n, argc));
    const aoff = xaSlotOff(arg0sl);
    const m5 = xaEmit(m4, leaRm(2n, 5n, aoff));
    if (al_equal(intail, true)) {
      const tg = xaCgTailGuardCode(xaCmodRetguard(m5), xaCgScalarReturnP(ctx3, m5));
      if (((!(al_eq(tg, sym("unsupported")))) && (argc <= 1030n) && (xaFnctxXfcleaf(ctx3) === null))) {
        return xaCgIndirectTail(argc, fnslot, tg, ctx3, m5);
      } else {
        const m6 = xaEmit(m5, call("rt_call_clo"));
        return cons(ctx3, xaFinishTail(true, ctx3, m6));
      }
    } else {
      return cons(ctx3, xaEmit(m5, xaClearMvIf2(intail), call("rt_call_clo")));
    }
  }
}

/** Emit tail-call dispatch for indirect calls: jump directly (or via `rt_tail_guard`) on tag-4 exact-arity match, else call `rt_call_clo`. */
export function xaCgIndirectTail(argc: unknown, fnslot: unknown, tg: unknown, ctx: unknown, mod: unknown): unknown {
  const lp = xaCmodLabel(".Lit_v_", mod);
  const lvar = head(lp);
  const m1 = (() => {
    const __th_1 = lp;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCmodEmit([1n, 0n, 7n], __th_2);
    const __th_4 = xaCmodEmit([31n, 0n, 7n], __th_3);
    const __th_5 = xaCmodEmit([10n, 0n, 4n], __th_4);
    const __th_6 = xaCmodEmit([5n, "ne", lvar], __th_5);
    const __th_7 = xaCmodEmit([2n, 0n, 7n, 12n], __th_6);
    const __th_8 = xaCmodEmit([10n, 0n, argc], __th_7);
    const __th_9 = xaCmodEmit([5n, "ne", lvar], __th_8);
    const __th_10 = xaEmitProfExitIn(ctx, __th_9);
    const __th_11 = xaCmodEmit([1n, 10n, 7n], __th_10);
    const __th_12 = xaCgIndTailExtra(argc, fnslot, __th_11);
    const __th_13 = xaCgIndTailRegs(argc, fnslot, 0n, __th_12);
    const __th_14 = xaCmodEmit([2n, 11n, 10n, 4n], __th_13);
    const __th_15 = xaCmodEmit([2n, 15n, 5n, -32n], __th_14);
    const __th_16 = xaCmodEmit([2n, 14n, 5n, -24n], __th_15);
    const __th_17 = xaCmodEmit([2n, 3n, 5n, -16n], __th_16);
    const __th_18 = xaCmodEmit([1n, 4n, 5n], __th_17);
    return xaCmodEmit([19n, 5n], __th_18);
  })();
  const m2 = (
    (tg === null)
      ? xaCmodEmit([60n, 11n], m1)
      : (() => {
        const __th_1 = m1;
        const __th_2 = xaCmodEmit([4n, 0n, tg], __th_1);
        return xaCmodEmit([7n, "rt_tail_guard"], __th_2);
      })()
  );
  const __th_1 = m2;
  const __th_2 = xaCmodEmit([0n, lvar], __th_1);
  const __th_3 = xaCmodEmit([9n, "rt_call_clo"], __th_2);
  const __th_4 = xaFinishTail(true, ctx, __th_3);
  return cons(ctx, __th_4);
}

/** Stage arguments beyond index 5 into `gs:[512+]` for an indirect fixed-arity tail jump. */
export function xaCgIndTailExtra(argc: unknown, fnslot: unknown, mod: unknown): unknown {
  if ((argc <= 6n)) {
    return mod;
  } else {
    const xcnt = (argc - 6n);
    if ((xcnt > 1024n)) {
      throw new Error("Too many call arguments (max 1030)");
    } else {
      return xaEmit(mod, movRgs(11n, 0n), xaCgIndTailXloop(argc, fnslot, 6n), movRi(0n, xcnt), movGsr(200n, 0n));
    }
  }
}

/** Copy extra indirect-tail arguments from reverse-order frame slots into the thread-local extra-arg buffer. */
export function xaCgIndTailXloop(argc: unknown, fnslot: unknown, idx: unknown, mod: unknown): unknown {
  if ((idx >= argc)) {
    return mod;
  } else {
    const sl = ((fnslot - 1n) - idx);
    const xidx = (idx - 6n);
    const x8 = (xidx * 8n);
    const xoff = (512n + x8);
    return xaEmit(
      mod,
      movRm(0n, 5n, xaSlotOff(sl)),
      movMr(11n, xoff, 0n),
      xaCgIndTailXloop(argc, fnslot, (idx + 1n))
    );
  }
}

/** Load the first up to 6 indirect-tail arguments from reverse-order frame slots into System V argument registers. */
export function xaCgIndTailRegs(argc: unknown, fnslot: unknown, idx: unknown, mod: unknown): unknown {
  if (((idx >= argc) || (idx >= 6n))) {
    return mod;
  } else {
    const sl = ((fnslot - 1n) - idx);
    const reg = xaArgReg(idx);
    const m1 = xaEmit(mod, movRm(reg, 5n, xaSlotOff(sl)));
    return xaCgIndTailRegs(argc, fnslot, (idx + 1n), m1);
  }
}

/** Check whether a symbol is an unshadowed `t` or `nil` whose `equal` check reduces to pointer `eq`. */
export function xaEqOnlySymLitP(nm: unknown, ctx: unknown): unknown {
  if (((!(al_equal(nm, "t"))) && (!(al_equal(nm, "nil"))))) {
    return null;
  } else {
    return al_bool((xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null));
  }
}

/** Check whether an expression is an immediate/symbol literal for which structural `equal` is equivalent to bitwise `eq`. */
export function xaEqOnlyLitP(expr: unknown, ctx: unknown): unknown {
  if ((expr === null)) {
    return true;
  } else if (numberp(expr)) {
    return xaFixnumFits(expr);
  } else if (symbolp(expr)) {
    return xaEqOnlySymLitP(String(expr), ctx);
  } else if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) && al_equal(String(hd), "quote"))) {
      return xaEqOnlyQvalP(nth(1n, expr));
    } else {
      return null;
    }
  }
}

/** Check whether a quoted datum (nil, symbol, or fixnum) can be compared with bitwise `eq` instead of structural `equal`. */
export function xaEqOnlyQvalP(qv: unknown): unknown {
  if ((qv === null)) {
    return true;
  } else if (symbolp(qv)) {
    return true;
  } else if (numberp(qv)) {
    return xaFixnumFits(qv);
  } else {
    return null;
  }
}

/** Extract a 32-bit immediate representation (`7` for nil or `n*8` for small fixnums) for `cmp reg, imm` equality tests. */
export function xaSmallEqImm(expr: unknown, ctx: unknown): unknown {
  if ((expr === null)) {
    return cons(true, 7n);
  } else if ((symbolp(expr) &&
    al_equal(String(expr), "nil") &&
    (xaLexLookup("nil", xaFnctxXfcenv(ctx)) === null))) {
    return cons(true, 7n);
  } else if (al_truthy(xaSmallFixImmP(expr))) {
    return cons(true, (expr * 8n));
  } else if ((pairp(expr) && symbolp(head(expr)) && al_equal(String(head(expr)), "quote"))) {
    return xaSmallEqQimm(nth(1n, expr));
  } else {
    return null;
  }
}

/** Extract a 32-bit immediate encoding for a quoted `nil` or small fixnum. */
export function xaSmallEqQimm(qv: unknown): unknown {
  if ((qv === null)) {
    return cons(true, 7n);
  } else if (al_truthy(xaSmallFixImmP(qv))) {
    return cons(true, (qv * 8n));
  } else {
    return null;
  }
}

/** Iteratively compute `log2(n)` for a positive integer, returning `nil` if `n` is not a power of two <= 2^31. */
export function xaPow2ExpLoop(n: unknown, k: unknown): unknown {
  if (al_equal(n, 1n)) {
    return k;
  } else if ((k >= 32n)) {
    return null;
  } else if ((!(al_equal(al_mod(n, 2n), 0n)))) {
    return null;
  } else {
    return xaPow2ExpLoop(al_div(n, 2n), (k + 1n));
  }
}

/** Return the integer exponent `k` when `n == 2^k` (`n >= 2`), enabling shift/mask lowering for multiply, divide, and mod. */
export function xaPow2Exp(n: unknown): unknown {
  if ((numberp(n) === null)) {
    return null;
  } else if ((n < 2n)) {
    return null;
  } else {
    return xaPow2ExpLoop(n, 0n);
  }
}

/** Invert an x86-64 condition code string (`e`<->`ne`, `l`<->`ge`, `g`<->`le`). */
export function xaInvCc(cc: unknown): unknown {
  if (al_equal(cc, "e")) {
    return "ne";
  } else if (al_equal(cc, "ne")) {
    return "e";
  } else if (al_equal(cc, "l")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "l";
  } else if (al_equal(cc, "g")) {
    return "le";
  } else {
    return "g";
  }
}

/** Select a condition code or its inverse according to whether the branch jumps on true or false. */
export function xaPickCc(cc: unknown, wanttrue: unknown): unknown {
  if (al_truthy(wanttrue)) {
    return cc;
  } else {
    return xaInvCc(cc);
  }
}

/** Verify a builtin name is neither lexically bound nor shadowed by a top-level user function in the module. */
export function xaUnshadowedBuiltinP(hname: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_bool((xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)) === null)) {
    return null;
  } else if (al_truthy(xaSbHasP(hname, xaCmodXcmfuns(mod)))) {
    return null;
  } else {
    return true;
  }
}

/** Fused conditional-branch codegen jumping directly to `lbl` without materializing `t`/`nil` for predicates, `and`/`or`, and comparisons. */
export function xaCgBranch(expr: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return xaCgBranchConst(null, wanttrue, lbl, ctx, mod);
  } else if ((numberp(expr) || stringp(expr))) {
    return xaCgBranchConst(true, wanttrue, lbl, ctx, mod);
  } else if (symbolp(expr)) {
    return xaCgBranchSym(String(expr), wanttrue, lbl, ctx, mod);
  } else if ((pairp(expr) === null)) {
    return xaCgBranchConst(null, wanttrue, lbl, ctx, mod);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
    } else {
      const hname = String(hd);
      if (al_equal(hname, "quote")) {
        return xaCgBranchConst(nth(1n, expr), wanttrue, lbl, ctx, mod);
      } else if (al_equal(hname, "and")) {
        return xaCgBranchAnd(args, wanttrue, lbl, ctx, mod);
      } else if (al_equal(hname, "or")) {
        return xaCgBranchOr(args, wanttrue, lbl, ctx, mod);
      } else if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
        return xaCgBranchUserOrFallback(expr, hname, args, wanttrue, lbl, ctx, mod);
      } else {
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && al_equal(hname, "null"))) {
          return xaCgBranchFlip(head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "not"))) {
          return xaCgBranchFlip(head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "pairp"))) {
          return xaCgBranchTagp(1n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "stringp"))) {
          return xaCgBranchTagp(2n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "symbolp"))) {
          return xaCgBranchTagp(3n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "functionp"))) {
          return xaCgBranchTagp(4n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "numberp"))) {
          return xaCgBranchNumpOn(head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "vecp"))) {
          return xaCgBranchTag5p(104n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "mapp"))) {
          return xaCgBranchTag5p(168n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "pidp"))) {
          return xaCgBranchTag5p(72n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "slicep"))) {
          return xaCgBranchTag5p(200n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "f64p"))) {
          return xaCgBranchTag5p(216n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "i64-vecp"))) {
          return xaCgBranchTag5p(136n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "f32-vecp"))) {
          return xaCgBranchTag5p(88n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && al_equal(hname, "i32-vecp"))) {
          return xaCgBranchTag5p(184n, head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 1n) && (al_equal(hname, "u8-vecp") || al_equal(hname, "f64-vecp")))) {
          return xaCgBranchTag5p((al_equal(hname, "f64-vecp") ? 56n : 248n), head(args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "eq"))) {
          return xaCgBranchEq(head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "equal"))) {
          return xaCgBranchEqual(head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "<"))) {
          if (al_truthy(xaAllF64P(args, ctx, mod))) {
            return xaCgBranchF64Cmp(expr, "f64<", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          } else {
            return xaCgBranchCmp("l", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          }
        } else if ((al_equal(argc, 2n) && al_equal(hname, ">"))) {
          if (al_truthy(xaAllF64P(args, ctx, mod))) {
            return xaCgBranchF64Cmp(expr, "f64>", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          } else {
            return xaCgBranchCmp("g", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          }
        } else if ((al_equal(argc, 2n) && al_equal(hname, "<="))) {
          return xaCgBranchCmp("le", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, ">="))) {
          return xaCgBranchCmp("ge", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "="))) {
          if (al_truthy(xaAllF64P(args, ctx, mod))) {
            return xaCgBranchF64Cmp(expr, "f64=", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          } else {
            return xaCgBranchCmp("e", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
          }
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx<"))) {
          return xaCgBranchFxCmp("l", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx>"))) {
          return xaCgBranchFxCmp("g", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx<="))) {
          return xaCgBranchFxCmp("le", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx>="))) {
          return xaCgBranchFxCmp("ge", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) && al_equal(hname, "fx="))) {
          return xaCgBranchFxCmp("e", head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else if ((al_equal(argc, 2n) &&
          (al_equal(hname, "f64<") || al_equal(hname, "f64>") || al_equal(hname, "f64=")))) {
          return xaCgBranchF64Cmp(expr, hname, head(args), nth(1n, args), wanttrue, lbl, ctx, mod);
        } else {
          return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
        }
      }
    }
  }
}

/** Emit unboxed `ucomisd` floating-point comparison branches (preserving NaN semantics) when both operands unbox to XMM. */
export function xaCgBranchF64Cmp(expr: unknown, hname: unknown, e1: unknown, e2: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaF64UnboxableP(e1, ctx, mod, 0n)) && al_truthy(xaF64UnboxableP(e2, ctx, mod, 1n)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(e1, 0n, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const r2 = xaCgF64Unboxed(e2, 1n, ctx1, tail(r1));
    const ctx2 = xaCtxRestoreCar(saved, r2);
    const m0 = tail(r2);
    if (al_equal(hname, "f64<")) {
      const m1 = xaEmit(m0, ucomisdXx(1n, 0n));
      const cc = (al_truthy(wanttrue) ? "a" : "be");
      return cons(ctx2, xaEmit(m1, jcc(cc, lbl)));
    } else if (al_equal(hname, "f64>")) {
      const m1 = xaEmit(m0, ucomisdXx(0n, 1n));
      const cc = (al_truthy(wanttrue) ? "a" : "be");
      return cons(ctx2, xaEmit(m1, jcc(cc, lbl)));
    } else {
      const m1 = xaEmit(m0, ucomisdXx(0n, 1n));
      if (al_truthy(wanttrue)) {
        const lp = xaCmodLabel(".Lfe", m1);
        const lskip = head(lp);
        return cons(ctx2, xaEmit(xaEmit(tail(lp), jcc("b", lskip)), jcc("e", lbl), label(lskip)));
      } else {
        const m2 = xaEmit(m1, jcc("b", lbl));
        return cons(ctx2, xaEmit(m2, jcc("ne", lbl)));
      }
    }
  } else {
    return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
  }
}

/** Attempt to inline a small user predicate directly into branch context before falling back to value-then-test. */
export function xaCgBranchUserOrFallback(expr: unknown, hname: unknown, args: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_bool((xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)) === null)) {
    return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
  } else {
    const maxd = (al_truthy(xaCmodO2P(mod)) ? 4n : 2n);
    const caninl = (
      al_bool((xaCmodXcmprof(mod) === null)) &&
      (
        al_bool((xaFnctxXfcleaf(ctx) === null)) &&
        (
          al_bool((xaFnctxXfcinlinedepth(ctx) < maxd)) &&
          al_bool((!(al_equal(hname, xaFnctxXfcfn(ctx)))))
        )
      )
    );
    if ((caninl === null)) {
      return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
    } else {
      const ihit = xaSbGet(hname, xaCmodXcminline(mod));
      if ((ihit === null)) {
        return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
      } else {
        const irec = tail(ihit);
        if ((al_equal(head(irec), xaListLen(args)) &&
          al_truthy(xaInlineArgsTypedOkP(xaTypFnParams(hname, mod), args, ctx, mod)) &&
          (xaFnNeedsRetGuardP(hname, mod) === null))) {
          return xaCgInlineCallBranch(hname, irec, args, wanttrue, lbl, ctx, mod);
        } else {
          return xaCgBranchFallback(expr, wanttrue, lbl, ctx, mod);
        }
      }
    }
  }
}

/** Compile `(not x)` / `(null x)` in branch context by inverting `wanttrue` without emitting extra instructions. */
export function xaCgBranchFlip(arg: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const inv = al_bool((wanttrue === null));
  return xaCgBranch(arg, inv, lbl, ctx, mod);
}

/** Constant-fold a known truthy/falsy branch condition into either an unconditional `jmp` or a no-op fallthrough. */
export function xaCgBranchConst(val: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const truthy = al_bool((al_bool((val === null)) === null));
  if ((al_equal(truthy, wanttrue) === null)) {
    return cons(ctx, mod);
  } else {
    return cons(ctx, xaEmit(mod, jmp(lbl)));
  }
}

/** Fold unshadowed `t`/`nil` symbols in branch context and delegate bound variables to the general branch test. */
export function xaCgBranchSym(vname: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const loc = xaLexLookup(vname, xaFnctxXfcenv(ctx));
  if (((loc === null) && al_equal(vname, "t"))) {
    return xaCgBranchConst(true, wanttrue, lbl, ctx, mod);
  } else if (((loc === null) && al_equal(vname, "nil"))) {
    return xaCgBranchConst(null, wanttrue, lbl, ctx, mod);
  } else {
    return xaCgBranchFallback(stringToSymbol(vname), wanttrue, lbl, ctx, mod);
  }
}

/** General fallback for branch context: evaluate the expression into rax, compare against `nil` (7), and emit `jcc`. */
export function xaCgBranchFallback(expr: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rr);
  const m1 = xaEmit(tail(rr), cmpRi(0n, 7n));
  const cc = xaPickCc("ne", wanttrue);
  const m2 = xaEmit(m1, jcc(cc, lbl));
  return cons(ctx1, m2);
}

/** Short-circuit `(and ...)` directly in branch context while propagating narrowed facts across conjuncts. */
export function xaCgBranchAnd(args: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return xaCgBranchConst(true, wanttrue, lbl, ctx, mod);
  } else if ((tail(args) === null)) {
    return xaCgBranch(head(args), wanttrue, lbl, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    if ((wanttrue === null)) {
      const r1 = xaCgBranchAndFalseLoop(args, lbl, ctx, mod);
      return cons(xaCtxWithFix(head(r1), savedfix), tail(r1));
    } else {
      const lp = xaCmodLabel(".Ls", mod);
      const lskip = head(lp);
      const r1 = xaCgBranchAndTrueLoop(args, lbl, lskip, ctx, tail(lp));
      const m2 = xaEmit(tail(r1), label(lskip));
      return cons(xaCtxWithFix(head(r1), savedfix), m2);
    }
  }
}

/** Emit jump-on-false short-circuit tests for `(and ...)`, narrowing each subsequent conjunct on the fallthrough path. */
export function xaCgBranchAndFalseLoop(args: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgBranch(head(args), null, lbl, ctx, mod);
    const ctx1 = xaNarrowCtxForTest(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgBranchAndFalseLoop(tail(args), lbl, ctx1, tail(r1));
  }
}

/** Emit jump-on-true short-circuit tests for `(and ...)`, bailing to a local skip label on any false conjunct. */
export function xaCgBranchAndTrueLoop(args: unknown, lbl: unknown, lskip: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgBranch(head(args), true, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgBranch(head(args), null, lskip, ctx, mod);
    const ctx1 = xaNarrowCtxForTest(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgBranchAndTrueLoop(tail(args), lbl, lskip, ctx1, tail(r1));
  }
}

/** Short-circuit `(or ...)` directly in branch context while propagating false-branch facts across disjuncts. */
export function xaCgBranchOr(args: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return xaCgBranchConst(null, wanttrue, lbl, ctx, mod);
  } else if ((tail(args) === null)) {
    return xaCgBranch(head(args), wanttrue, lbl, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    if (al_truthy(wanttrue)) {
      const r1 = xaCgBranchOrTrueLoop(args, lbl, ctx, mod);
      return cons(xaCtxWithFix(head(r1), savedfix), tail(r1));
    } else {
      const lp = xaCmodLabel(".Ls", mod);
      const lskip = head(lp);
      const r1 = xaCgBranchOrFalseLoop(args, lbl, lskip, ctx, tail(lp));
      const m2 = xaEmit(tail(r1), label(lskip));
      return cons(xaCtxWithFix(head(r1), savedfix), m2);
    }
  }
}

/** Emit jump-on-true short-circuit tests for `(or ...)`, narrowing falsy facts for each remaining disjunct. */
export function xaCgBranchOrTrueLoop(args: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgBranch(head(args), true, lbl, ctx, mod);
    const ctx1 = xaNarrowCtxForFalse(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgBranchOrTrueLoop(tail(args), lbl, ctx1, tail(r1));
  }
}

/** Emit jump-on-false short-circuit tests for `(or ...)`, bailing to a local skip label on any true disjunct. */
export function xaCgBranchOrFalseLoop(args: unknown, lbl: unknown, lskip: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgBranch(head(args), null, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgBranch(head(args), true, lskip, ctx, mod);
    const ctx1 = xaNarrowCtxForFalse(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgBranchOrFalseLoop(tail(args), lbl, lskip, ctx1, tail(r1));
  }
}

/** Emit a 3-bit low-tag branch check (with static folding when the operand's type is already known). */
export function xaCgBranchTagp(tag: unknown, arg: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticTagpFold(tag, arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgBranchConst(al_equal(fold, 1n), wanttrue, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), leaRm(1n, 0n, (0n - tag)));
    const m2 = xaEmit(m1, testRi(1n, 7n));
    const cc = xaPickCc("e", wanttrue);
    const m3 = xaEmit(m2, jcc(cc, lbl));
    return cons(ctx1, m3);
  }
}

/** Emit a branch check for `numberp` (fixnum low tag 0 or bignum low tag 6), folding statically when type is known. */
export function xaCgBranchNumpOn(arg: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticNumpFold(arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgBranchConst(al_equal(fold, 1n), wanttrue, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m0 = tail(r1);
    if (al_truthy(wanttrue)) {
      return xaCgBranchNumpTrueTo(lbl, ctx1, m0);
    } else {
      const lp = xaCmodLabel(".Ln", m0);
      const lok = head(lp);
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(lp), testRi(0n, 7n)),
          jcc("e", lok),
          leaRm(1n, 0n, -6n),
          testRi(1n, 7n),
          jcc("ne", lbl),
          label(lok)
        )
      );
    }
  }
}

/** Emit the jump-on-true sequence for `numberp` testing both fixnum (tag 0) and bignum (tag 6). */
export function xaCgBranchNumpTrueTo(lbl: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(
    ctx,
    xaEmit(mod, testRi(0n, 7n), jcc("e", lbl), leaRm(1n, 0n, -6n), testRi(1n, 7n), jcc("e", lbl))
  );
}

/** Emit a fused `(eq a b)` conditional branch using immediate, register-direct, or single-load compares before falling back to `pair-args`. */
export function xaCgBranchEq(e1: unknown, e2: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const imm2 = xaSmallEqImm(e2, ctx);
  if ((al_bool((imm2 === null)) === null)) {
    return xaCgBranchEqImm(e1, tail(imm2), wanttrue, lbl, ctx, mod);
  } else {
    const imm1 = xaSmallEqImm(e1, ctx);
    if ((al_bool((imm1 === null)) === null)) {
      return xaCgBranchEqImm(e2, tail(imm1), wanttrue, lbl, ctx, mod);
    } else {
      const r1 = xaCgRegAtom(e1, ctx);
      const r2 = xaCgRegAtom(e2, ctx);
      const cc = xaPickCc("e", wanttrue);
      if (((!(r1 === null)) && (!(r2 === null)))) {
        return cons(ctx, xaEmit(mod, cmpRr(r1, r2), jcc(cc, lbl)));
      } else if ((!(r2 === null))) {
        const saved = xaFnctxXfcslot(ctx);
        const res1 = xaCgExpr(e1, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res1);
        return cons(ctx1, xaEmit(tail(res1), cmpRr(0n, r2), jcc(cc, lbl)));
      } else if (((!(r1 === null)) && al_truthy(xaCgCalleeSavedP(r1)))) {
        const saved = xaFnctxXfcslot(ctx);
        const res2 = xaCgExpr(e2, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res2);
        return cons(ctx1, xaEmit(tail(res2), cmpRr(0n, r1), jcc(cc, lbl)));
      } else if (al_truthy(xaAtomInP(e2, ctx))) {
        const saved = xaFnctxXfcslot(ctx);
        const res1 = xaCgExpr(e1, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res1);
        const m1 = xaEmitAtomInto(e2, 1n, ctx1, tail(res1));
        return cons(ctx1, xaEmit(m1, cmpRr(0n, 1n), jcc(cc, lbl)));
      } else {
        const pr = xaCgPairArgs(e1, e2, ctx, mod);
        const m1 = xaEmit(tail(pr), cmpRr(7n, 6n));
        const m2 = xaEmit(m1, jcc(cc, lbl));
        return cons(head(pr), m2);
      }
    }
  }
}

/** Emit a fused immediate equality branch (`cmp rax, imm` + `jcc`). */
export function xaCgBranchEqImm(expr: unknown, imm: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m1 = xaEmit(tail(r1), cmpRi(0n, imm));
  const cc = xaPickCc("e", wanttrue);
  const m2 = xaEmit(m1, jcc(cc, lbl));
  return cons(ctx1, m2);
}

/** Emit a fused `(equal a b)` branch, specializing for `eq`-only literals, empty/1-char/constant strings, or `rt_equal_bool`. */
export function xaCgBranchEqual(e1: unknown, e2: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaEqOnlyLitP(e2, ctx)) || al_truthy(xaEqOnlyLitP(e1, ctx)))) {
    return xaCgBranchEq(e1, e2, wanttrue, lbl, ctx, mod);
  } else if ((stringp(e2) && al_equal(al_len(e2), 1n))) {
    return xaCgBranchEqCh1(e1, charCode(e2), wanttrue, lbl, ctx, mod);
  } else if ((stringp(e1) && al_equal(al_len(e1), 1n))) {
    return xaCgBranchEqCh1(e2, charCode(e1), wanttrue, lbl, ctx, mod);
  } else if ((stringp(e2) && al_equal(al_len(e2), 0n))) {
    return xaCgBranchEqStr0(e1, wanttrue, lbl, ctx, mod);
  } else if ((stringp(e1) && al_equal(al_len(e1), 0n))) {
    return xaCgBranchEqStr0(e2, wanttrue, lbl, ctx, mod);
  } else if (stringp(e2)) {
    return xaCgBranchEqCstr(e1, e2, wanttrue, lbl, ctx, mod);
  } else if (stringp(e1)) {
    return xaCgBranchEqCstr(e2, e1, wanttrue, lbl, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    return cons(
      head(pr),
      xaEmit(tail(pr), call("rt_equal_bool"), cmpRi(0n, 0n), jcc(xaPickCc("ne", wanttrue), lbl))
    );
  }
}

/** Emit an inline empty-string equality branch checking string low tag (2) and zero byte length without calling `rt_equal_bool`. */
export function xaCgBranchEqStr0(expr: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = tail(r1);
  if ((wanttrue === null)) {
    return xaCgBranchEqStr0FalseTo(lbl, ctx1, m0);
  } else {
    const lp = xaCmodLabel(".Lf", m0);
    const lfail = head(lp);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp), leaRm(1n, 0n, -2n)),
        testRi(1n, 7n),
        jcc("ne", lfail),
        movRm(1n, 0n, 6n),
        cmpRi(1n, 0n),
        jcc("e", lbl),
        label(lfail)
      )
    );
  }
}

/** Emit the jump-on-false sequence for empty-string equality (jump if non-string tag or non-zero byte length). */
export function xaCgBranchEqStr0FalseTo(lbl: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(
    ctx,
    xaEmit(
      mod,
      leaRm(1n, 0n, -2n),
      testRi(1n, 7n),
      jcc("ne", lbl),
      movRm(1n, 0n, 6n),
      cmpRi(1n, 0n),
      jcc("ne", lbl)
    )
  );
}

/** Emit a fast-reject constant-string equality branch checking pointer eq, string tag, length, and first byte before `rt_equal_bool`. */
export function xaCgBranchEqCstr(expr: unknown, lit: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = xaCgStrInto(lit, 6n, tail(r1));
  const slen = al_len(lit);
  const c0 = charCode(stringRef(lit, 0n));
  if (al_truthy(wanttrue)) {
    return xaCgBranchEqCstrTrueWith(slen, c0, lbl, ctx1, m0);
  } else {
    const lp = xaCmodLabel(".Lk", m0);
    const lok = head(lp);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp), cmpRr(0n, 6n)),
        jcc("e", lok),
        leaRm(1n, 0n, -2n),
        testRi(1n, 7n),
        jcc("ne", lbl),
        movRm(1n, 0n, 6n),
        cmpRi(1n, slen),
        jcc("ne", lbl),
        movzxRm8(1n, 0n, 14n),
        cmpRi(1n, c0),
        jcc("ne", lbl),
        movRr(7n, 0n),
        call("rt_equal_bool"),
        cmpRi(0n, 0n),
        jcc("e", lbl),
        label(lok)
      )
    );
  }
}

/** Emit the jump-on-true path of a constant-string equality branch using pointer, length, and first-byte prefilters. */
export function xaCgBranchEqCstrTrueWith(slen: unknown, c0: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const lp = xaCmodLabel(".Lf", mod);
  const lfail = head(lp);
  return cons(
    ctx,
    xaEmit(
      xaEmit(tail(lp), cmpRr(0n, 6n)),
      jcc("e", lbl),
      leaRm(1n, 0n, -2n),
      testRi(1n, 7n),
      jcc("ne", lfail),
      movRm(1n, 0n, 6n),
      cmpRi(1n, slen),
      jcc("ne", lfail),
      movzxRm8(1n, 0n, 14n),
      cmpRi(1n, c0),
      jcc("ne", lfail),
      movRr(7n, 0n),
      call("rt_equal_bool"),
      cmpRi(0n, 0n),
      jcc("ne", lbl),
      label(lfail)
    )
  );
}

/** Emit a completely inline equality branch against a 1-byte string literal (checking string tag, len == 1, and byte 0). */
export function xaCgBranchEqCh1(expr: unknown, chcode: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = tail(r1);
  if ((wanttrue === null)) {
    return xaCgBranchEqCh1FalseAgainst(chcode, lbl, ctx1, m0);
  } else {
    const lp = xaCmodLabel(".Lf", m0);
    const lfail = head(lp);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp), leaRm(1n, 0n, -2n)),
        testRi(1n, 7n),
        jcc("ne", lfail),
        movRm(1n, 0n, 6n),
        cmpRi(1n, 1n),
        jcc("ne", lfail),
        movzxRm8(1n, 0n, 14n),
        cmpRi(1n, chcode),
        jcc("e", lbl),
        label(lfail)
      )
    );
  }
}

/** Emit the jump-on-false path for 1-byte string equality without calling `rt_equal_bool`. */
export function xaCgBranchEqCh1FalseAgainst(chcode: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(
    ctx,
    xaEmit(
      mod,
      leaRm(1n, 0n, -2n),
      testRi(1n, 7n),
      jcc("ne", lbl),
      movRm(1n, 0n, 6n),
      cmpRi(1n, 1n),
      jcc("ne", lbl),
      movzxRm8(1n, 0n, 14n),
      cmpRi(1n, chcode),
      jcc("ne", lbl)
    )
  );
}

/** <= and >= never accept a pair of boxed f64 (typed f64 <= / >= is an error), so they use rt_cmp_i; < > = use rt_cmp. */
export function xaCmpCallee(cc: unknown): unknown {
  if ((al_equal(cc, "le") || al_equal(cc, "ge"))) {
    return "rt_cmp_i";
  } else {
    return "rt_cmp";
  }
}

/** Emit a fused numeric comparison branch with inline fixnum fast path and cold-path `rt_cmp`/`rt_cmp_i` fallback (handling NaN). */
export function xaCgBranchCmp(cc: unknown, e1: unknown, e2: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const jccuse = xaPickCc(cc, wanttrue);
  if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgBranchCmpImm(jccuse, e1, e2, lbl, ctx, mod);
  } else if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgBranchCmpFast(jccuse, e1, e2, lbl, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    const ctx1 = head(pr);
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Lp", tail(lp1));
    const lpass = head(lp2);
    const lp3 = xaCmodLabel(".Ln", tail(lp2));
    const lnan = head(lp3);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp3), movRr(0n, 7n)),
        orRr(0n, 6n),
        testRi(0n, 7n),
        jcc("ne", lslow),
        cmpRr(7n, 6n),
        jcc(jccuse, lbl),
        label(lpass),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([9n, xaCmpCallee(cc)]),
        xaCmodEmitCold([10n, 0n, 2n]),
        xaCmodEmitCold([5n, "e", lnan]),
        xaCmodEmitCold([10n, 0n, 0n]),
        xaCmodEmitCold([5n, jccuse, lbl]),
        xaCmodEmitCold([7n, lpass]),
        xaCmodEmitCold([0n, lnan]),
        xaCmodEmitCold([7n, (al_truthy(wanttrue) ? lpass : lbl)])
      )
    );
  }
}

/** Fast path for fused comparison branches when both operands are statically proven fixnums. */
export function xaCgBranchCmpFast(jccuse: unknown, e1: unknown, e2: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const r1 = xaCgRegAtom(e1, ctx);
  const r2 = xaCgRegAtom(e2, ctx);
  if (((al_bool((r1 === null)) === null) && (al_bool((r2 === null)) === null))) {
    return cons(ctx, xaEmit(mod, cmpRr(r1, r2), jcc(jccuse, lbl)));
  } else if (((al_bool((r2 === null)) === null) &&
    (al_truthy(xaAtomInP(e1, ctx)) || al_truthy(xaCgCalleeSavedP(r2))))) {
    const saved = xaFnctxXfcslot(ctx);
    const ev = (
      al_truthy(xaAtomInP(e1, ctx))
        ? cons(ctx, xaEmitAtomInto(e1, 0n, ctx, mod))
        : (() => {
          const rr = xaCgExpr(e1, null, ctx, mod);
          return cons(xaCtxRestoreCar(saved, rr), tail(rr));
        })()
    );
    return cons(head(ev), xaEmit(tail(ev), cmpRr(0n, r2), jcc(jccuse, lbl)));
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    return cons(head(pr), xaEmit(xaEmit(tail(pr), cmpRr(7n, 6n)), jcc(jccuse, lbl)));
  }
}

/** Emit a fused comparison branch against a small fixnum immediate with a cold `rt_cmp` slow path for non-fixnums. */
export function xaCgBranchCmpImm(jccuse: unknown, e1: unknown, k: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgBranchCmpImmFast(jccuse, e1, k, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Lp", tail(lp1));
    const lpass = head(lp2);
    const k8 = (k * 8n);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp2), testRi(0n, 7n)),
        jcc("ne", lslow),
        cmpRi(0n, k8),
        jcc(jccuse, lbl),
        label(lpass),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([1n, 7n, 0n]),
        xaCmodEmitCold([4n, 6n, k8]),
        xaCmodEmitCold([9n, "rt_cmp"]),
        xaCmodEmitCold([10n, 0n, 0n]),
        xaCmodEmitCold([5n, jccuse, lbl]),
        xaCmodEmitCold([7n, lpass])
      )
    );
  }
}

/** Fast path for immediate comparison branches when the operand is statically proven to be a fixnum. */
export function xaCgBranchCmpImmFast(jccuse: unknown, e1: unknown, k: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const k8 = (k * 8n);
  return cons(ctx1, xaEmit(xaEmit(tail(r1), cmpRi(0n, k8)), jcc(jccuse, lbl)));
}

/** Left-fold an n-ary `f64` arithmetic call into nested binary calls so unboxed XMM codegen can compile it. */
export function xaF64LeftFold(fsym: unknown, acc: unknown, rem: unknown): unknown {
  if ((rem === null)) {
    return acc;
  } else {
    return xaF64LeftFold(fsym, [fsym, acc, head(rem)], tail(rem));
  }
}

/** Compile an n-ary all-`f64` `+`, `*`, or `-` call by left-folding it into binary `f64` builtin expressions. */
export function xaCgF64ArithFold(fop: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const folded = xaF64LeftFold(stringToSymbol(fop), head(args), tail(args));
  return xaCgF64Builtin(fop, xaBuiltinInfo(fop), tail(folded), 2n, intail, ctx, mod);
}

/** Specialize polymorphic `(len x)` by static operand type into inline string/vec/typed-vec/map/slice length loads or runtime calls. */
export function xaCgPolyLen(a0: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ty = xaExprType(a0, ctx, mod);
  if (al_equal(ty, "str")) {
    return xaCgInlineStrlenOn(a0, intail, ctx, mod);
  } else if ((al_equal(ty, "vec") ||
    al_truthy(xaAdtTypeP(ty, mod)) ||
    (stringp(ty) && numberp(xaTypStructNf(ty, mod))))) {
    return xaCgInlineVeclenOn(a0, intail, ctx, mod);
  } else if (al_equal(ty, "i64-vec")) {
    return xaCgInlineI64veclenOn(a0, intail, ctx, mod);
  } else if (al_equal(ty, "f32-vec")) {
    return xaCgInlinePveclenOn("f32-vec", 88n, "rt_b_f32_vec_len", a0, intail, ctx, mod);
  } else if (al_equal(ty, "i32-vec")) {
    return xaCgInlinePveclenOn("i32-vec", 184n, "rt_b_i32_vec_len", a0, intail, ctx, mod);
  } else if (al_equal(ty, "u8-vec")) {
    return xaCgInlinePveclenOn("u8-vec", 248n, "rt_b_u8_vec_len", a0, intail, ctx, mod);
  } else if (al_equal(ty, "map")) {
    return xaCgInlineTag5len(168n, "rt_b_map_len", a0, intail, ctx, mod);
  } else if (al_equal(ty, "slice")) {
    return xaCgInlineTag5lenOff(200n, 19n, "rt_b_slice_len", a0, intail, ctx, mod);
  } else if (al_equal(ty, "f64-vec")) {
    return xaCgFixed1("rt_b_f64_vec_len", args, intail, ctx, mod);
  } else if ((al_equal(ty, "pair") || al_equal(ty, "list"))) {
    return xaCgFixed1("rt_b_length", args, intail, ctx, mod);
  } else {
    return xaCgFixed1("rt_b_len", args, intail, ctx, mod);
  }
}

/** Specialize polymorphic `(at c i)` by static container type into inline byte, vector, typed-vec, slice, `f64-vec`, or `nth` indexing. */
export function xaCgPolyAt(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const c = head(args);
  const i = nth(1n, args);
  const ty = xaExprType(c, ctx, mod);
  if (al_equal(ty, "str")) {
    return xaCgInlineCcaOver(args, intail, ctx, mod);
  } else if ((al_equal(ty, "vec") ||
    al_truthy(xaAdtTypeP(ty, mod)) ||
    (stringp(ty) && numberp(xaTypStructNf(ty, mod))))) {
    return xaCgInlineVecrefOver(args, intail, ctx, mod);
  } else if (al_equal(ty, "i64-vec")) {
    return xaCgInlineI64vecrefOver(args, intail, ctx, mod);
  } else if (al_equal(ty, "f32-vec")) {
    return xaCgFixed2("rt_b_f32_vec_ref", args, intail, ctx, mod);
  } else if (al_equal(ty, "i32-vec")) {
    return xaCgInlinePvecrefOver("i32-vec", 184n, true, "rt_b_i32_vec_ref", args, intail, ctx, mod);
  } else if (al_equal(ty, "u8-vec")) {
    return xaCgInlinePvecrefOver("u8-vec", 248n, null, "rt_b_u8_vec_ref", args, intail, ctx, mod);
  } else if (al_equal(ty, "slice")) {
    return xaCgInlineSlicerefOver(args, intail, ctx, mod);
  } else if (al_equal(ty, "f64-vec")) {
    return xaCgF64Builtin("f64-vec-ref", xaBuiltinInfo("f64-vec-ref"), args, 2n, intail, ctx, mod);
  } else if ((al_equal(ty, "pair") || al_equal(ty, "list"))) {
    return xaCgTryInlineNthOver([i, c], intail, ctx, mod);
  } else {
    return xaCgFixed2("rt_b_at", args, intail, ctx, mod);
  }
}

/** Specialize polymorphic `(put c k v)` to FBIP in-place updates when uniquely owned, or to type-specific map/vector update helpers. */
export function xaCgPolyPut(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const flbl = xaCgFbipPutLbl(xaCgUniqueExprBase(head(args), ctx, mod));
  if ((!(flbl === null))) {
    return xaCgFixed3(flbl, args, intail, ctx, mod);
  } else {
    const ty = xaExprType(head(args), ctx, mod);
    if (al_equal(ty, "map")) {
      return xaCgFixed3("rt_b_map_put", args, intail, ctx, mod);
    } else if (al_equal(ty, "i64-vec")) {
      return xaCgFixed3("rt_b_i64_vec_set", args, intail, ctx, mod);
    } else if (al_equal(ty, "f64-vec")) {
      return xaCgFixed3("rt_b_f64_vec_set", args, intail, ctx, mod);
    } else if (al_equal(ty, "f32-vec")) {
      return xaCgFixed3("rt_b_f32_vec_set", args, intail, ctx, mod);
    } else if (al_equal(ty, "i32-vec")) {
      return xaCgFixed3("rt_b_i32_vec_set", args, intail, ctx, mod);
    } else if (al_equal(ty, "u8-vec")) {
      return xaCgFixed3("rt_b_u8_vec_set", args, intail, ctx, mod);
    } else if ((al_equal(ty, "vec") ||
      al_truthy(xaAdtTypeP(ty, mod)) ||
      (stringp(ty) && numberp(xaTypStructNf(ty, mod))))) {
      return xaCgFixed3("rt_b_vec_set", args, intail, ctx, mod);
    } else {
      return xaCgFixed3("rt_b_put", args, intail, ctx, mod);
    }
  }
}

/** Specialize polymorphic `(str x)` by static type (no-op for strings, direct int/f64/sym/slice converters otherwise). */
export function xaCgPolyStr(a0: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ty = xaExprType(a0, ctx, mod);
  if (al_equal(ty, "str")) {
    return xaCgExpr(a0, intail, ctx, mod);
  } else if (al_equal(ty, 1n)) {
    return xaCgFixed1("rt_b_number_to_string", args, intail, ctx, mod);
  } else if (al_equal(ty, "f64")) {
    return xaCgFixed1("rt_b_f64_to_str", args, intail, ctx, mod);
  } else if (al_equal(ty, "sym")) {
    return xaCgFixed1("rt_b_symbol_to_string", args, intail, ctx, mod);
  } else if (al_equal(ty, "slice")) {
    return xaCgFixed1("rt_b_slice_to_string", args, intail, ctx, mod);
  } else {
    return xaCgFixed1("rt_b_str", args, intail, ctx, mod);
  }
}

/** Specialize polymorphic `(sym x)` by static type (no-op for symbols, direct string/slice-to-symbol converters otherwise). */
export function xaCgPolySym(a0: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ty = xaExprType(a0, ctx, mod);
  if (al_equal(ty, "sym")) {
    return xaCgExpr(a0, intail, ctx, mod);
  } else if (al_equal(ty, "str")) {
    return xaCgFixed1("rt_b_string_to_symbol", args, intail, ctx, mod);
  } else if (al_equal(ty, "slice")) {
    return xaCgFixed1("rt_b_slice_to_symbol", args, intail, ctx, mod);
  } else {
    return xaCgFixed1("rt_b_sym", args, intail, ctx, mod);
  }
}

/** Specialize polymorphic `(int x)` by static type (no-op for fixnums, inline `f64->int`, or string parser). */
export function xaCgPolyInt(a0: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ty = xaExprType(a0, ctx, mod);
  if (al_equal(ty, 1n)) {
    return xaCgExpr(a0, intail, ctx, mod);
  } else if (al_equal(ty, "f64")) {
    return xaCgF64Builtin("f64->int", xaBuiltinInfo("f64->int"), args, 1n, intail, ctx, mod);
  } else if (al_equal(ty, "str")) {
    return xaCgFixed1("rt_b_string_to_number", args, intail, ctx, mod);
  } else {
    return xaCgFixed1("rt_b_int", args, intail, ctx, mod);
  }
}

/** Dispatch overloaded numeric operators (`+`, `-`, `*`, `/`, `<`, `>`, `=`) to unboxed `f64` codegen when all arguments are `f64`. */
export function xaCgBuiltinPolyF64(hname: unknown, args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(hname, "+") && (argc >= 2n) && al_truthy(xaAllF64P(args, ctx, mod)))) {
    return xaCgF64ArithFold("f64+", args, intail, ctx, mod);
  } else if ((al_equal(hname, "*") && (argc >= 2n) && al_truthy(xaAllF64P(args, ctx, mod)))) {
    return xaCgF64ArithFold("f64*", args, intail, ctx, mod);
  } else if ((al_equal(hname, "-") && (argc >= 3n) && al_truthy(xaAllF64P(args, ctx, mod)))) {
    return xaCgF64ArithFold("f64-", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_truthy(xaAllF64P(args, ctx, mod)))) {
    if (al_equal(hname, "-")) {
      return xaCgF64Builtin("f64-", xaBuiltinInfo("f64-"), args, 2n, intail, ctx, mod);
    } else if (al_equal(hname, "/")) {
      return xaCgF64Builtin("f64/", xaBuiltinInfo("f64/"), args, 2n, intail, ctx, mod);
    } else if (al_equal(hname, "<")) {
      return xaCgF64Builtin("f64<", xaBuiltinInfo("f64<"), args, 2n, intail, ctx, mod);
    } else if (al_equal(hname, ">")) {
      return xaCgF64Builtin("f64>", xaBuiltinInfo("f64>"), args, 2n, intail, ctx, mod);
    } else if (al_equal(hname, "=")) {
      return xaCgF64Builtin("f64=", xaBuiltinInfo("f64="), args, 2n, intail, ctx, mod);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Dispatch polymorphic and short-alias builtins (`cat`, `byte`, `sub`, `get`, `has`, `del`, `len`, `at`, `put`, `str`, `sym`, `int`, f64 ops). */
export function xaCgBuiltinPoly(hname: unknown, args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(hname, "cat")) {
    if (al_equal(argc, 0n)) {
      return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0n, "rt_val_empty_str"))));
    } else if (al_equal(argc, 1n)) {
      return xaCgCat1(head(args), intail, ctx, mod);
    } else if (al_equal(argc, 2n)) {
      return xaCgFixed2("rt_str_append2", args, intail, ctx, mod);
    } else {
      return xaCgVariadicBuiltin("rt_b_string_append", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "byte"))) {
    return xaCgInlineCcaOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 3n) && al_equal(hname, "sub"))) {
    return xaCgFixed3("rt_b_substring", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "get"))) {
    if ((al_truthy(xaCmodO2P(mod)) && al_equal(xaExprType(head(args), ctx, mod), "map"))) {
      return xaCgInlineMapGetHas("rt_b_map_get_raw", args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_map_get", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "has"))) {
    if ((al_truthy(xaCmodO2P(mod)) && al_equal(xaExprType(head(args), ctx, mod), "map"))) {
      return xaCgInlineMapGetHas("rt_b_map_has_raw", args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_map_has", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "del"))) {
    return xaCgFixed2("rt_b_map_del", args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "len"))) {
    return xaCgPolyLen(head(args), args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "at"))) {
    return xaCgPolyAt(args, intail, ctx, mod);
  } else if ((al_equal(argc, 3n) && al_equal(hname, "put"))) {
    return xaCgPolyPut(args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "str"))) {
    return xaCgPolyStr(head(args), args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "sym"))) {
    return xaCgPolySym(head(args), args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "int"))) {
    return xaCgPolyInt(head(args), args, intail, ctx, mod);
  } else {
    return xaCgBuiltinPolyF64(hname, args, argc, intail, ctx, mod);
  }
}

/** Entry point for builtin call codegen: enforce fixed arity (emitting `rt_err_arity` on mismatch) before specialized lowering. */
export function xaCgBuiltin(hname: unknown, binfo: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const argc = xaListLen(args);
  const barity = head(binfo);
  if ((numberp(barity) && (barity >= 0n) && (!(al_equal(argc, barity))))) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))));
  } else {
    return xaCgBuiltinChecked(hname, binfo, args, argc, intail, ctx, mod);
  }
}

/** Main builtin codegen dispatcher routing each builtin to its inline fast path, FBIP variant, `f64` path, or fixed/variadic runtime call. */
export function xaCgBuiltinChecked(hname: unknown, binfo: unknown, args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const _chk_argc = argc;
  const poly = xaCgBuiltinPoly(hname, args, argc, intail, ctx, mod);
  if ((al_bool((poly === null)) === null)) {
    return poly;
  } else if (al_equal(hname, "list")) {
    return xaCgInlineList(args, intail, ctx, mod);
  } else if (al_equal(hname, "vec")) {
    return xaCgVec(args, intail, ctx, mod);
  } else if (al_equal(hname, "+")) {
    return xaCgArithAdd(args, intail, ctx, mod);
  } else if (al_equal(hname, "-")) {
    return xaCgArithSub(args, intail, ctx, mod);
  } else if (al_equal(hname, "*")) {
    return xaCgArithMul(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "/"))) {
    return xaCgArithDivmod(null, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "mod"))) {
    return xaCgArithDivmod(true, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "string-append") && al_equal(argc, 0n))) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRrip(0n, "rt_val_empty_str"))));
  } else if ((al_equal(hname, "string-append") && al_equal(argc, 1n))) {
    return xaCgCat1(head(args), intail, ctx, mod);
  } else if ((al_equal(hname, "string-append") && al_equal(argc, 2n))) {
    return xaCgFixed2("rt_str_append2", args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "car"))) {
    return xaCgInlineCarcdr(7n, "rt_b_car", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "cdr"))) {
    return xaCgInlineCarcdr(15n, "rt_b_cdr", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "cadr"))) {
    return xaCgInlineCarcdr2(15n, "rt_b_cdr", 7n, "rt_b_car", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "cddr"))) {
    return xaCgInlineCarcdr2(15n, "rt_b_cdr", 15n, "rt_b_cdr", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "caar"))) {
    return xaCgInlineCarcdr2(7n, "rt_b_car", 7n, "rt_b_car", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "cdar"))) {
    return xaCgInlineCarcdr2(7n, "rt_b_car", 15n, "rt_b_cdr", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "null"))) {
    return xaCgInlineNullOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "not"))) {
    return xaCgInlineNullOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "pairp"))) {
    return xaCgInlineTagp(1n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "symbolp"))) {
    return xaCgInlineTagp(3n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "stringp"))) {
    return xaCgInlineTagp(2n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "numberp"))) {
    return xaCgInlineNumpOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "functionp"))) {
    return xaCgInlineTagp(4n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "string-length"))) {
    return xaCgInlineStrlenOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "char-code"))) {
    return xaCgInlineCharcodeOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "nth"))) {
    return xaCgTryInlineNthOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "string-ref"))) {
    return xaCgInlineSrefOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "cons"))) {
    return xaCgInlineConsOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "eq"))) {
    return xaCgInlineEqOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "equal"))) {
    return xaCgInlineEqualOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "<"))) {
    return xaCgInlineCmp("l", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, ">"))) {
    return xaCgInlineCmp("g", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "<="))) {
    return xaCgInlineCmp("le", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, ">="))) {
    return xaCgInlineCmp("ge", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "="))) {
    return xaCgInlineCmp("e", args, intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "vecp"))) {
    return xaCgInlineTag5p(104n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "mapp"))) {
    return xaCgInlineTag5p(168n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "pidp"))) {
    return xaCgInlineTag5p(72n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "slicep"))) {
    return xaCgInlineTag5p(200n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f64p"))) {
    return xaCgInlineTag5p(216n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i64-vecp"))) {
    return xaCgInlineTag5p(136n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f32-vecp"))) {
    return xaCgInlineTag5p(88n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i32-vecp"))) {
    return xaCgInlineTag5p(184n, head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && (al_equal(hname, "u8-vecp") || al_equal(hname, "f64-vecp")))) {
    return xaCgInlineTag5p((al_equal(hname, "f64-vecp") ? 56n : 248n), head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "vec-len"))) {
    return xaCgInlineVeclenOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i64-vec-len"))) {
    return xaCgInlineI64veclenOn(head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f32-vec-len"))) {
    return xaCgInlinePveclenOn("f32-vec", 88n, "rt_b_f32_vec_len", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "i32-vec-len"))) {
    return xaCgInlinePveclenOn("i32-vec", 184n, "rt_b_i32_vec_len", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "u8-vec-len"))) {
    return xaCgInlinePveclenOn("u8-vec", 248n, "rt_b_u8_vec_len", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "map-len"))) {
    return xaCgInlineTag5len(168n, "rt_b_map_len", head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "slice-len"))) {
    return xaCgInlineTag5lenOff(200n, 19n, nth(1n, binfo), head(args), intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && (al_equal(hname, "vec-ref") || al_equal(hname, "__xa_par_ref")))) {
    return xaCgInlineVecrefOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "i64-vec-ref"))) {
    return xaCgInlineI64vecrefOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "i32-vec-ref"))) {
    return xaCgInlinePvecrefOver("i32-vec", 184n, true, "rt_b_i32_vec_ref", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "u8-vec-ref"))) {
    return xaCgInlinePvecrefOver("u8-vec", 248n, null, "rt_b_u8_vec_ref", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) &&
    al_equal(hname, "map-get") &&
    al_truthy(xaCmodO2P(mod)) &&
    al_equal(xaExprType(head(args), ctx, mod), "map"))) {
    return xaCgInlineMapGetHas("rt_b_map_get_raw", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) &&
    al_equal(hname, "map-has") &&
    al_truthy(xaCmodO2P(mod)) &&
    al_equal(xaExprType(head(args), ctx, mod), "map"))) {
    return xaCgInlineMapGetHas("rt_b_map_has_raw", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "slice-ref"))) {
    return xaCgInlineSlicerefOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "char-code-at"))) {
    return xaCgInlineCcaOver(args, intail, ctx, mod);
  } else if ((al_equal(argc, 3n) && al_equal(hname, "string-eq-at"))) {
    return xaCgFixed3("rt_b_string_eq_at", args, intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "slice-eq"))) {
    return xaCgFixed2("rt_b_slice_eq", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fx+") && al_equal(argc, 2n))) {
    return xaCgInlineFxaddsub(23n, 11n, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fx-") && al_equal(argc, 1n))) {
    return xaCgInlineFxnegOn(head(args), intail, ctx, mod);
  } else if ((al_equal(hname, "fx-") && al_equal(argc, 2n))) {
    return xaCgInlineFxaddsub(24n, 12n, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fx*") && al_equal(argc, 2n))) {
    return xaCgInlineFxmulOn(head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fx/") && al_equal(argc, 2n))) {
    return xaCgInlineFxdivmod(null, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fxmod") && al_equal(argc, 2n))) {
    return xaCgInlineFxdivmod(true, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fx<") && al_equal(argc, 2n))) {
    return xaCgInlineFxcmp("l", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fx>") && al_equal(argc, 2n))) {
    return xaCgInlineFxcmp("g", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fx<=") && al_equal(argc, 2n))) {
    return xaCgInlineFxcmp("le", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fx>=") && al_equal(argc, 2n))) {
    return xaCgInlineFxcmp("ge", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fx=") && al_equal(argc, 2n))) {
    return xaCgInlineFxcmp("e", args, intail, ctx, mod);
  } else if ((al_equal(hname, "fxand") && al_equal(argc, 2n))) {
    return xaCgInlineFxbit(26n, 31n, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fxor") && al_equal(argc, 2n))) {
    return xaCgInlineFxbit(25n, 32n, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fxxor") && al_equal(argc, 2n))) {
    return xaCgInlineFxbit(27n, 33n, head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fxshl") && al_equal(argc, 2n))) {
    return xaCgInlineFxshlOn(head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(hname, "fxshr") && al_equal(argc, 2n))) {
    return xaCgInlineFxshrOn(head(args), nth(1n, args), intail, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "bytes-skip-ws"))) {
    if (al_truthy(xaCmodO2P(mod))) {
      return xaCgInlineBytesSkipWsOver(args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_bytes_skip_ws", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "bytes-u32-at"))) {
    if (al_truthy(xaCmodO2P(mod))) {
      return xaCgInlineBytesAtOver(4n, 0n, args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_bytes_u32_at", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "bytes-u64-at"))) {
    if (al_truthy(xaCmodO2P(mod))) {
      return xaCgInlineBytesAtOver(8n, 1n, args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_bytes_u64_at", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) && al_equal(hname, "bytes-i64-at"))) {
    if (al_truthy(xaCmodO2P(mod))) {
      return xaCgInlineBytesAtOver(8n, 2n, args, intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_b_bytes_i64_at", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 3n) && al_equal(hname, "bytes-find-byte"))) {
    if (((xaEnvHasXmmP(xaFnctxXfcenv(ctx)) === null) &&
      al_equal(xaExprType(head(args), ctx, mod), "str") &&
      al_truthy(xaExprFixnumP(nth(1n, args), ctx, mod)) &&
      al_truthy(xaExprFixnumP(nth(2n, args), ctx, mod)))) {
      return xaCgFixed3("rt_b_bytes_find_byte_raw", args, intail, ctx, mod);
    } else {
      return xaCgFixed3("rt_b_bytes_find_byte", args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 1n) && al_equal(hname, "reverse"))) {
    if ((al_truthy(xaCmodO2P(mod)) &&
      symbolp(head(args)) &&
      al_truthy(xaUnshadowedBuiltinP("reverse", ctx, mod)) &&
      al_truthy((() => {
        const pname = String(head(args));
        return (
          al_truthy(xaO2ParamRlinP(xaFnctxXfcfn(ctx), pname, mod))
            ? al_equal(xaEnvCountName(pname, xaFnctxXfcenv(ctx), 0n), 1n)
            : null
        );
      })()))) {
      return xaCgFixed1("rt_fbip_reverse", args, intail, ctx, mod);
    } else {
      return xaCgFixed1("rt_b_reverse", args, intail, ctx, mod);
    }
  } else if ((al_equal(hname, "funcall") && (argc >= 1n))) {
    return xaCgIndirectCall(head(args), tail(args), intail, ctx, mod);
  } else if (al_equal(hname, "apply")) {
    return xaCgApplyBuiltinOver(args, intail, ctx, mod);
  } else if (al_truthy(xaF64BuiltinNameP(hname))) {
    return xaCgF64Builtin(hname, binfo, args, argc, intail, ctx, mod);
  } else {
    const barity = head(binfo);
    const flbl = nth(1n, binfo);
    if (al_equal(barity, -1n)) {
      return xaCgVariadicBuiltin(flbl, args, intail, ctx, mod);
    } else if (al_equal(argc, 0n)) {
      return xaCgFixed0(flbl, intail, ctx, mod);
    } else if (al_equal(argc, 1n)) {
      return xaCgFixed1(flbl, args, intail, ctx, mod);
    } else if (al_equal(argc, 2n)) {
      return xaCgFixed2(flbl, args, intail, ctx, mod);
    } else if (al_equal(argc, 4n)) {
      return xaCgFixed4(flbl, args, intail, ctx, mod);
    } else {
      const fblbl = xaCgFbip3argLbl(hname, args, ctx, mod);
      return xaCgFixed3(((fblbl === null) ? flbl : fblbl), args, intail, ctx, mod);
    }
  }
}

/** Emit an inline HAMT root-level symbol-key probe for `-O2` `map-get`/`map-has` with cold-path fallbacks for collisions/non-symbols. */
export function xaCgInlineMapGetHas(rawlbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isget = al_equal(rawlbl, "rt_b_map_get_raw");
  const symlbl = (al_truthy(isget) ? "rt_b_map_get_sym_raw" : "rt_b_map_has_sym_raw");
  const issym = al_equal(xaExprType(nth(1n, args), ctx, mod), "sym");
  const pr = xaCgPairArgs(head(args), nth(1n, args), ctx, mod);
  const ctx1 = head(pr);
  const lp1 = xaCmodLabel(".Lme", tail(pr));
  const lempty = head(lp1);
  const lp2 = xaCmodLabel(".Lms", tail(lp1));
  const lslows = head(lp2);
  const lp3 = xaCmodLabel(".Lmd", tail(lp2));
  const ldone = head(lp3);
  const lp4 = (al_truthy(issym) ? cons(null, tail(lp3)) : xaCmodLabel(".Lma", tail(lp3)));
  const lslowa = head(lp4);
  const m0 = xaEmit(tail(lp4), movRm(8n, 7n, 11n));
  const m1 = xaEmit(m0, cmpRi(8n, 7n));
  const m2 = xaEmit(m1, jcc("e", lempty));
  const m3 = (
    al_truthy(issym)
      ? m2
      : xaEmit(m2, movRr(10n, 6n), andRi(10n, 7n), cmpRi(10n, 3n), jcc("ne", lslowa))
  );
  const m4 = xaEmit(m3, movRm(9n, 6n, 13n));
  const m5 = xaEmit(m4, movRm(11n, 8n, 3n));
  const m6 = xaEmit(m5, movRi(10n, 4294967296n));
  const m7 = xaEmit(m6, testRr(11n, 10n));
  const m8 = xaEmit(m7, jcc("ne", lslows));
  const m9 = xaEmit(m8, movRr(1n, 9n));
  const m10 = xaEmit(m9, andRi(1n, 31n));
  const m11 = xaEmit(m10, movRi(2n, 1n));
  const m12 = xaEmit(m11, shlRcl(2n));
  const m13 = xaEmit(m12, testRr(11n, 2n));
  const m14 = xaEmit(m13, jcc("e", lempty));
  const m15 = xaEmit(m14, subRi(2n, 1n));
  const m16 = xaEmit(m15, andRr(2n, 11n));
  const m17 = xaEmit(m16, popcntRr(2n, 2n));
  const m18 = xaEmit(m17, leaRm(0n, 8n, 11n));
  const m19 = xaEmit(m18, movRx64(2n, 0n, 2n));
  const m20 = xaEmit(m19, movRr(0n, 2n));
  const m21 = xaEmit(m20, andRi(0n, 7n));
  const m22 = xaEmit(m21, cmpRi(0n, 1n));
  const m23 = xaEmit(m22, jcc("ne", lslows));
  const m24 = xaEmit(m23, movRm(0n, 2n, 7n));
  const m25 = xaEmit(m24, cmpRr(0n, 6n));
  const m26 = xaEmit(m25, jcc("ne", lempty));
  const m27 = (al_truthy(isget) ? xaEmit(m26, movRm(0n, 2n, 15n)) : xaEmit(m26, movRrip(0n, "rt_val_t")));
  const m28 = xaEmit(m27, label(ldone));
  const mc1 = xaCmodEmitCold([0n, lempty], m28);
  const mc2 = xaCmodEmitCold([4n, 0n, 7n], mc1);
  const mc3 = xaCmodEmitCold([7n, ldone], mc2);
  const mc4 = xaCmodEmitCold([0n, lslows], mc3);
  const mc5 = xaCmodEmitCold([9n, symlbl], mc4);
  const mc6 = xaCmodEmitCold([7n, ldone], mc5);
  const mc7 = (
    al_truthy(issym)
      ? mc6
      : (() => {
        const __th_1 = mc6;
        const __th_2 = xaCmodEmitCold([0n, lslowa], __th_1);
        const __th_3 = xaCmodEmitCold([9n, rawlbl], __th_2);
        return xaCmodEmitCold([7n, ldone], __th_3);
      })()
  );
  return cons(ctx1, xaFinishTail(intail, ctx1, mc7));
}

/** Emit inline `vec-len`: constant-fold raw structs, load raw length directly on proven boxed vectors, skip tag-5 on `"vec"`, or check tag-5 subtag 104. */
export function xaCgInlineVeclenOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(arg, ctx, mod);
  const nf = (stringp(vt) ? xaTypStructNf(vt, mod) : null);
  if ((numberp(nf) && al_truthy(xaRawStructP(vt, mod)) && al_truthy(xaAtomInP(arg, ctx)))) {
    return cons(ctx, xaFinishTail(intail, ctx, xaCgInt((nf + 1n), mod)));
  } else {
    const isvec = al_or(xaBoxedVecTypeP(vt, mod), () => xaBceBvecP(arg, ctx, mod));
    if (al_truthy(isvec)) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(arg, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return cons(ctx1, xaEmit(xaEmit(tail(r1), movRm(0n, 0n, 3n)), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
    } else {
      return xaCgInlineTag5len(104n, "rt_b_vec_len", arg, intail, ctx, mod);
    }
  }
}

/** Emit inline `i64-vec-len` (direct length load when statically proven `i64-vec`, else tag-5 subtag 136 guard). */
export function xaCgInlineI64veclenOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(arg, ctx, mod);
  if (al_equal(vt, "i64-vec")) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(ctx1, xaEmit(xaEmit(tail(r1), movRm(0n, 0n, 3n)), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
  } else {
    return xaCgInlineTag5len(136n, "rt_b_i64_vec_len", arg, intail, ctx, mod);
  }
}

/** Emit a runtime tag-5 + subtag-136 (`i64-vec`) check jumping to `lslow` unless already statically proven. */
export function xaCgI64vecTag5Chk(isi64v: unknown, reg: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isi64v)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      leaRm(1n, reg, -5n),
      testRi(1n, 7n),
      jcc("ne", lslow),
      movRm(1n, reg, -5n),
      andRi(1n, 248n),
      cmpRi(1n, 136n),
      jcc("ne", lslow)
    );
  }
}

/** Emit inline length load for packed numeric vectors (`f32-vec`, `i32-vec`, `u8-vec`), skipping the tag check when statically typed. */
export function xaCgInlinePveclenOn(ty: unknown, sub: unknown, slowlbl: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(arg, ctx, mod);
  if (al_equal(vt, ty)) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(ctx1, xaEmit(xaEmit(tail(r1), movRm(0n, 0n, 3n)), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
  } else {
    return xaCgInlineTag5len(sub, slowlbl, arg, intail, ctx, mod);
  }
}

/** Emit a runtime tag-5 + packed-vector subtag guard jumping to `lslow` unless statically proven. */
export function xaCgPvecTag5Chk(ispv: unknown, sub: unknown, reg: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(ispv)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      leaRm(1n, reg, -5n),
      testRi(1n, 7n),
      jcc("ne", lslow),
      movRm(1n, reg, -5n),
      andRi(1n, 248n),
      cmpRi(1n, sub),
      jcc("ne", lslow)
    );
  }
}

/** Emit `-O2` zero-call inline `i32-vec-ref` / `u8-vec-ref` load for proven typed vector and fixnum index, handling negative wraparound in a cold stub. */
export function xaCgInlinePvecrefBodyO2(isi32: unknown, vreg: unknown, ireg: unknown, inb: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(inb)) {
    return cons(
      ctx,
      xaEmit(
        mod,
        movRr(1n, ireg),
        sarRi(1n, 3n),
        leaRm(2n, vreg, 11n),
        xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
        shlRi(0n, 3n),
        xaFinishTail(intail, ctx)
      )
    );
  } else {
    const lp1 = xaCmodLabel(".Ln", mod);
    const lneg = head(lp1);
    const lp2 = xaCmodLabel(".Ll", tail(lp1));
    const lload = head(lp2);
    return cons(
      ctx,
      xaEmit(
        tail(lp2),
        movRr(1n, ireg),
        sarRi(1n, 3n),
        movRm(2n, vreg, 3n),
        cmpRr(1n, 2n),
        jcc("ae", lneg),
        label(lload),
        leaRm(2n, vreg, 11n),
        xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
        shlRi(0n, 3n),
        xaCmodEmitCold([0n, lneg]),
        xaCmodEmitCold([10n, 1n, 0n]),
        xaCmodEmitCold([5n, "ge", "rt_prim_oob"]),
        xaCmodEmitCold([23n, 1n, 2n]),
        xaCmodEmitCold([10n, 1n, 0n]),
        xaCmodEmitCold([5n, "l", "rt_prim_oob"]),
        xaCmodEmitCold([7n, lload]),
        xaFinishTail(intail, ctx)
      )
    );
  }
}

/** Emit inline `i32-vec-ref` / `u8-vec-ref` indexed element load, eliding tag and bounds checks when proven by static types and BCE. */
export function xaCgInlinePvecrefOver(ty: unknown, sub: unknown, isi32: unknown, slowlbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vexpr = head(args);
  const iexpr = nth(1n, args);
  const vt = xaExprType(vexpr, ctx, mod);
  const ispv = al_equal(vt, ty);
  const ifix = xaExprFixnumP(iexpr, ctx, mod);
  const inb = xaBceInboundsP(vexpr, iexpr, ctx, mod);
  if ((al_truthy(xaCmodO2P(mod)) && al_truthy(ispv) && al_truthy(ifix))) {
    const rv = xaCgRegAtom(vexpr, ctx);
    const ri = xaCgRegAtom(iexpr, ctx);
    if (((!(rv === null)) && (!(ri === null)))) {
      return xaCgInlinePvecrefBodyO2(isi32, rv, ri, inb, intail, ctx, mod);
    } else if (((!(rv === null)) && al_truthy(xaAtomInP(iexpr, ctx)))) {
      return xaCgInlinePvecrefBodyO2(isi32, rv, 0n, inb, intail, ctx, xaEmitAtomInto(iexpr, 0n, ctx, mod));
    } else if (((!(rv === null)) && al_truthy(xaCgCalleeSavedP(rv)))) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(iexpr, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return xaCgInlinePvecrefBodyO2(isi32, rv, 0n, inb, intail, ctx1, tail(r1));
    } else {
      const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
      return xaCgInlinePvecrefBodyO2(isi32, 7n, 6n, inb, intail, head(pr), tail(pr));
    }
  } else {
    const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
    const ctx1 = head(pr);
    if ((al_truthy(ispv) && al_truthy(ifix) && al_truthy(inb))) {
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(pr), movRr(1n, 6n)),
          sarRi(1n, 3n),
          leaRm(2n, 7n, 11n),
          xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
          shlRi(0n, 3n),
          xaFinishTail(intail, ctx1)
        )
      );
    } else {
      const lp1 = xaCmodLabel(".Ls", tail(pr));
      const lslow = head(lp1);
      const lp2 = xaCmodLabel(".Ld", tail(lp1));
      const ldone = head(lp2);
      const m7 = xaCgPvecTag5Chk(ispv, sub, 7n, lslow, tail(lp2));
      const m8 = xaCgVecrefIdxTag(ifix, lslow, m7);
      const m9 = xaEmit(m8, movRr(1n, 6n));
      const m10 = xaEmit(m9, sarRi(1n, 3n));
      return cons(
        ctx1,
        xaEmit(
          (al_truthy(inb) ? m10 : xaEmit(m10, movRm(2n, 7n, 3n), cmpRr(1n, 2n), jcc("ae", lslow))),
          leaRm(2n, 7n, 11n),
          xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
          shlRi(0n, 3n),
          label(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([9n, slowlbl]),
          xaCmodEmitCold([7n, ldone]),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Emit `-O2` typed `i64-vec` load with zero-call cold negative-index wraparound and either BigInt boxing or direct `rt_err_not_num` trap (`fxonly`). */
export function xaCgInlineI64vecrefBodyO2(vreg: unknown, ireg: unknown, inb: unknown, fxonly: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(inb)) {
    const m0 = xaEmit(mod, leaRm(2n, vreg, 11n), addRr(2n, ireg), movRm(0n, 2n, 0n));
    if (al_truthy(fxonly)) {
      return cons(ctx, xaEmit(m0, imulRri(0n, 0n, 8n), jcc("o", "rt_err_not_num"), xaFinishTail(intail, ctx)));
    } else {
      const lp = xaCmodLabel(".Ld", m0);
      const ldone = head(lp);
      return cons(ctx, xaEmit(tail(lp), xaCgRawI64BoxRax(ldone), xaFinishTail(intail, ctx)));
    }
  } else {
    const m0 = (al_equal(ireg, 6n) ? mod : xaEmit(mod, movRr(6n, ireg)));
    const lp1 = xaCmodLabel(".Ln", m0);
    const lneg = head(lp1);
    const lp2 = xaCmodLabel(".Ll", tail(lp1));
    const lload = head(lp2);
    const m1 = xaEmit(
      tail(lp2),
      movRm(1n, vreg, 3n),
      shlRi(1n, 3n),
      cmpRr(6n, 1n),
      jcc("ae", lneg),
      label(lload),
      leaRm(2n, vreg, 11n),
      addRr(2n, 6n),
      movRm(0n, 2n, 0n)
    );
    const m2 = (
      al_truthy(fxonly)
        ? xaEmit(m1, imulRri(0n, 0n, 8n), jcc("o", "rt_err_not_num"))
        : (() => {
          const lp3 = xaCmodLabel(".Ld", m1);
          const ldone = head(lp3);
          return xaCgRawI64BoxRax(ldone, tail(lp3));
        })()
    );
    return cons(
      ctx,
      xaEmit(
        m2,
        xaCmodEmitCold([0n, lneg]),
        xaCmodEmitCold([10n, 6n, 0n]),
        xaCmodEmitCold([5n, "ge", "rt_prim_oob"]),
        xaCmodEmitCold([23n, 6n, 1n]),
        xaCmodEmitCold([10n, 6n, 0n]),
        xaCmodEmitCold([5n, "l", "rt_prim_oob"]),
        xaCmodEmitCold([7n, lload]),
        xaFinishTail(intail, ctx)
      )
    );
  }
}

/** Emit an `-O2` typed `i64-vec` element load that traps directly to `rt_err_not_num` on 61-bit fixnum overflow for fixnum-only consumers. */
export function xaCgInlineI64vecrefFxOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vexpr = head(args);
  const iexpr = nth(1n, args);
  const inb = xaBceInboundsP(vexpr, iexpr, ctx, mod);
  const rv = xaCgRegAtom(vexpr, ctx);
  const ri = xaCgRegAtom(iexpr, ctx);
  if (((!(rv === null)) && (!(ri === null)))) {
    return xaCgInlineI64vecrefBodyO2(rv, ri, inb, true, intail, ctx, mod);
  } else if (((!(rv === null)) && al_truthy(xaAtomInP(iexpr, ctx)))) {
    return xaCgInlineI64vecrefBodyO2(rv, 6n, inb, true, intail, ctx, xaEmitAtomInto(iexpr, 6n, ctx, mod));
  } else if (((!(rv === null)) && al_truthy(xaCgCalleeSavedP(rv)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(iexpr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgInlineI64vecrefBodyO2(rv, 0n, inb, true, intail, ctx1, tail(r1));
  } else {
    const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
    return xaCgInlineI64vecrefBodyO2(7n, 6n, inb, true, intail, head(pr), tail(pr));
  }
}

/** Emits a checked packed i64 load, boxing it on fixnum overflow and eliding bounds checks when proven. */
export function xaCgInlineI64vecrefOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vexpr = head(args);
  const iexpr = nth(1n, args);
  const vt = xaExprType(vexpr, ctx, mod);
  const isi64v = al_equal(vt, "i64-vec");
  const ifix = xaExprFixnumP(iexpr, ctx, mod);
  const inb = xaBceInboundsP(vexpr, iexpr, ctx, mod);
  if ((al_truthy(xaCmodO2P(mod)) && al_truthy(isi64v) && al_truthy(ifix))) {
    const rv = xaCgRegAtom(vexpr, ctx);
    const ri = xaCgRegAtom(iexpr, ctx);
    if (((!(rv === null)) && (!(ri === null)))) {
      return xaCgInlineI64vecrefBodyO2(rv, ri, inb, null, intail, ctx, mod);
    } else if (((!(rv === null)) && al_truthy(xaAtomInP(iexpr, ctx)))) {
      return xaCgInlineI64vecrefBodyO2(rv, 6n, inb, null, intail, ctx, xaEmitAtomInto(iexpr, 6n, ctx, mod));
    } else if (((!(rv === null)) && al_truthy(xaCgCalleeSavedP(rv)))) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(iexpr, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return xaCgInlineI64vecrefBodyO2(rv, 0n, inb, null, intail, ctx1, tail(r1));
    } else {
      const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
      return xaCgInlineI64vecrefBodyO2(7n, 6n, inb, null, intail, head(pr), tail(pr));
    }
  } else {
    const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
    const ctx1 = head(pr);
    const lp = xaCmodLabel(".Ld", tail(pr));
    const ldone = head(lp);
    if ((al_truthy(isi64v) && al_truthy(ifix) && al_truthy(inb))) {
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(lp), leaRm(2n, 7n, 11n)),
          addRr(2n, 6n),
          movRm(0n, 2n, 0n),
          xaCgRawI64BoxRax(ldone),
          xaFinishTail(intail, ctx1)
        )
      );
    } else {
      const lp1 = xaCmodLabel(".Ls", tail(lp));
      const lslow = head(lp1);
      const m7 = xaCgI64vecTag5Chk(isi64v, 7n, lslow, tail(lp1));
      const m8 = xaCgVecrefIdxTag(ifix, lslow, m7);
      return cons(
        ctx1,
        xaEmit(
          (
            al_truthy(inb)
              ? m8
              : xaEmit(m8, movRm(1n, 7n, 3n), shlRi(1n, 3n), cmpRr(6n, 1n), jcc("ae", lslow))
          ),
          leaRm(2n, 7n, 11n),
          addRr(2n, 6n),
          movRm(0n, 2n, 0n),
          xaCgRawI64BoxRax(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([9n, "rt_b_i64_vec_ref"]),
          xaCmodEmitCold([7n, ldone]),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Worklist verifier proving an integer subexpression compiles call-free without clobbering live XMM scratch registers. */
export function xaF64SafeFixexprLoop(wl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const expr = head(wl);
    const rem = tail(wl);
    if (numberp(expr)) {
      if (al_truthy(xaFixnumFits(expr))) {
        return xaF64SafeFixexprLoop(rem, ctx, mod);
      } else {
        return null;
      }
    } else if (symbolp(expr)) {
      const vname = String(expr);
      if (((al_bool((xaLexLookup(vname, xaFnctxXfcenv(ctx)) === null)) === null) &&
        al_equal(xaLexLookup(vname, xaFnctxXfcfix(ctx)), 1n))) {
        return xaF64SafeFixexprLoop(rem, ctx, mod);
      } else {
        return null;
      }
    } else if ((pairp(expr) === null)) {
      return null;
    } else {
      const hd = head(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hname = String(hd);
        if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
          return null;
        } else {
          const args = tail(expr);
          const argc = xaListLen(args);
          if ((al_equal(argc, 1n) && al_equal(hname, "fx-"))) {
            return xaF64SafeFixexprLoop(cons(head(args), rem), ctx, mod);
          } else if ((al_equal(argc, 2n) &&
            (al_equal(hname, "fx+") ||
              al_equal(hname, "fx-") ||
              al_equal(hname, "fx*") ||
              al_equal(hname, "fxand") ||
              al_equal(hname, "fxor") ||
              al_equal(hname, "fxxor") ||
              al_equal(hname, "fxshl") ||
              al_equal(hname, "fxshr")))) {
            return xaF64SafeFixexprLoop(cons(head(args), cons(nth(1n, args), rem)), ctx, mod);
          } else if ((al_equal(argc, 1n) && al_equal(hname, "string-length"))) {
            const s = head(args);
            if ((symbolp(s) &&
              (al_bool((xaLexLookup(String(s), xaFnctxXfcenv(ctx)) === null)) === null) &&
              al_equal(xaExprType(s, ctx, mod), "str"))) {
              return xaF64SafeFixexprLoop(rem, ctx, mod);
            } else {
              return null;
            }
          } else if ((al_equal(argc, 1n) && al_equal(hname, "vec-len"))) {
            const v = head(args);
            if ((symbolp(v) &&
              (al_bool((xaLexLookup(String(v), xaFnctxXfcenv(ctx)) === null)) === null) &&
              al_truthy(xaBoxedVecTypeP(xaExprType(v, ctx, mod), mod)))) {
              return xaF64SafeFixexprLoop(rem, ctx, mod);
            } else {
              return null;
            }
          } else if ((al_equal(argc, 1n) &&
            (al_equal(hname, "i64-vec-len") ||
              al_equal(hname, "f32-vec-len") ||
              al_equal(hname, "i32-vec-len") ||
              al_equal(hname, "u8-vec-len")))) {
            const v = head(args);
            const want = (al_equal(hname, "i64-vec-len") ? "i64-vec" : (al_equal(hname, "f32-vec-len") ? "f32-vec" : (al_equal(hname, "i32-vec-len") ? "i32-vec" : "u8-vec")));
            if ((symbolp(v) &&
              (al_bool((xaLexLookup(String(v), xaFnctxXfcenv(ctx)) === null)) === null) &&
              al_equal(xaExprType(v, ctx, mod), want))) {
              return xaF64SafeFixexprLoop(rem, ctx, mod);
            } else {
              return null;
            }
          } else if ((al_equal(argc, 1n) && al_equal(hname, "len"))) {
            const x = head(args);
            if ((symbolp(x) &&
              (al_bool((xaLexLookup(String(x), xaFnctxXfcenv(ctx)) === null)) === null) &&
              al_truthy((() => {
                const xt = xaExprType(x, ctx, mod);
                return (
                  al_equal(xt, "str")
                    ? true
                    : (
                      al_equal(xt, "i64-vec")
                        ? true
                        : (
                          al_equal(xt, "f32-vec")
                            ? true
                            : (al_equal(xt, "i32-vec") ? true : (al_equal(xt, "u8-vec") ? true : xaBoxedVecTypeP(xt, mod)))
                        )
                    )
                );
              })()))) {
              return xaF64SafeFixexprLoop(rem, ctx, mod);
            } else {
              return null;
            }
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Check whether an integer expression (for `(f64 n)` or `f64-vec-ref` index) can run safely inside an unboxed XMM expression tree. */
export function xaF64SafeFixexprP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  return xaF64SafeFixexprLoop([expr], ctx, mod);
}

/** Check whether `(vec-ref v ci)` reads a valid field from a statically typed local raw all-`f64` struct. */
export function xaF64StructVecrefP(v: unknown, ci: unknown, ctx: unknown, mod: unknown): unknown {
  if ((symbolp(v) &&
    (al_bool((xaLexLookup(String(v), xaFnctxXfcenv(ctx)) === null)) === null) &&
    numberp(ci) &&
    (ci >= 1n))) {
    const vt = xaExprType(v, ctx, mod);
    if ((stringp(vt) && al_truthy(xaRawF64StructP(vt, mod)))) {
      const nf = xaTypStructNf(vt, mod);
      return (numberp(nf) && al_bool((ci <= nf)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Recognize 1-argument user struct field getter functions so unboxed `f64` codegen can load their field directly into XMM. */
export function xaF64StructAccIdx(hname: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if (((!(al_equal(xaListLen(args), 1n))) ||
    (al_bool((xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)) === null) ||
    al_truthy(xaTraceMatchesP(xaCmodTraceFn(mod), hname)))) {
    return null;
  } else {
    const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
    if ((frec === null)) {
      return null;
    } else {
      const ps = nth(2n, frec);
      const bd = nth(3n, frec);
      if ((pairp(ps) && (tail(ps) === null) && pairp(bd) && (tail(bd) === null))) {
        const b0 = head(bd);
        if ((pairp(b0) && symbolp(head(b0)) && al_equal(xaListLen(tail(b0)), 2n))) {
          const bh = String(head(b0));
          const ba0 = nth(1n, b0);
          const ba1 = nth(2n, b0);
          if (((al_equal(bh, "__xa_raw_f64_ref") ||
              ((al_equal(bh, "vec-ref") || al_equal(bh, "at")) &&
                (!(al_equal(bh, String(head(ps))))) &&
                (xaSbHasP(bh, xaCmodXcmfuns(mod)) === null))) &&
            symbolp(ba0) &&
            al_equal(String(ba0), String(head(ps))) &&
            al_truthy(xaF64StructVecrefP(head(args), ba1, ctx, mod)))) {
            if ((al_equal(bh, "__xa_raw_f64_ref") ||
              al_truthy(xaRawF64StructP(xaExprType(head(args), ctx, mod), mod)))) {
              return cons(sym("raw"), ba1);
            } else {
              return cons(sym("boxed"), ba1);
            }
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
  }
}

/** Determine whether a builtin/arithmetic operation can execute directly in XMM registers within the 8-register scratch depth limit. */
export function xaF64UnboxableOpP(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown, depth: unknown): unknown {
  if ((depth > 7n)) {
    return null;
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f64sqrt"))) {
    return xaF64UnboxableP(head(args), ctx, mod, depth);
  } else if ((al_equal(argc, 1n) && al_equal(hname, "quote") && f64p(head(args)))) {
    return true;
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f64"))) {
    return xaF64SafeFixexprP(head(args), ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hname, "__xa_raw_f64_ref"))) {
    const s = head(args);
    const ci = nth(1n, args);
    if ((symbolp(s) &&
      (al_bool((xaLexLookup(String(s), xaFnctxXfcenv(ctx)) === null)) === null) &&
      numberp(ci) &&
      (ci >= 1n) &&
      (ci <= 6n))) {
      const st = xaExprType(s, ctx, mod);
      if (al_truthy(xaRawF64StructP(st, mod))) {
        const nf = xaTypStructNf(st, mod);
        return (numberp(nf) && al_bool((ci <= nf)));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (((al_equal(argc, 2n) && al_equal(hname, "f64-vec-ref")) ||
    (al_equal(argc, 2n) &&
      al_equal(hname, "at") &&
      al_equal(xaExprType(head(args), ctx, mod), "f64-vec")))) {
    const v = head(args);
    return (
      symbolp(v)
        ? (
          (al_bool((xaLexLookup(String(v), xaFnctxXfcenv(ctx)) === null)) === null)
            ? (
              al_equal(xaExprType(v, ctx, mod), "f64-vec")
                ? xaF64SafeFixexprP(nth(1n, args), ctx, mod)
                : null
            )
            : null
        )
        : null
    );
  } else if ((al_equal(argc, 2n) && (al_equal(hname, "vec-ref") || al_equal(hname, "at")))) {
    return xaF64StructVecrefP(head(args), nth(1n, args), ctx, mod);
  } else if (((argc >= 3n) &&
    (al_equal(hname, "+") || al_equal(hname, "*")) &&
    al_truthy(xaAllF64P(args, ctx, mod)))) {
    const folded = xaF64LeftFold((al_equal(hname, "+") ? sym("f64+") : sym("f64*")), head(args), tail(args));
    return xaF64UnboxableP(folded, ctx, mod, depth);
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hname, "f64+") ||
      al_equal(hname, "f64-") ||
      al_equal(hname, "f64*") ||
      al_equal(hname, "f64/") ||
      ((al_equal(hname, "+") || al_equal(hname, "-") || al_equal(hname, "*") || al_equal(hname, "/")) &&
        al_truthy(xaAllF64P(args, ctx, mod)))))) {
    if ((depth >= 7n)) {
      return null;
    } else {
      return (
        al_truthy(xaF64UnboxableP(head(args), ctx, mod, depth))
          ? xaF64UnboxableP(nth(1n, args), ctx, mod, (depth + 1n))
          : null
      );
    }
  } else {
    return null;
  }
}

/** Determine whether an expression (local, struct getter, `$f64` ABI call, or `f64` op tree) can be evaluated unboxed into an XMM register. */
export function xaF64UnboxableP(expr: unknown, ctx: unknown, mod: unknown, depth: unknown): unknown {
  if ((depth > 7n)) {
    return null;
  } else if (symbolp(expr)) {
    const vname = String(expr);
    return (
      al_bool((al_bool((xaLexLookup(vname, xaFnctxXfcenv(ctx)) === null)) === null)) &&
      al_equal(xaLexLookup(vname, xaFnctxXfcfix(ctx)), "f64")
    );
  } else if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) === null)) {
      return null;
    } else {
      const hname = String(hd);
      const args = tail(expr);
      if ((xaUnshadowedBuiltinP(hname, ctx, mod) === null)) {
        if (pairp(xaF64StructAccIdx(hname, args, ctx, mod))) {
          return true;
        } else {
          return (
            al_truthy(xaCmodO2P(mod))
              ? (
                (xaFnctxXfcleaf(ctx) === null)
                  ? (
                    (xaCmodXcmprof(mod) === null)
                      ? (
                        (xaCmodSandboxP(mod) === null)
                          ? (
                            (xaTraceActiveP(mod) === null)
                              ? (
                                (xaLexLookup(hname, xaFnctxXfcenv(ctx)) === null)
                                  ? (
                                    (!(al_equal(hname, xaFnctxXfcfn(ctx))))
                                      ? (
                                        al_truthy(xaO2FnF64abiP(hname, mod))
                                          ? xaF64abiCallArgsUnboxOkP(xaTypFnParams(hname, mod), args, ctx, mod, (depth + 1n))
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
        }
      } else {
        return xaF64UnboxableOpP(hname, args, xaListLen(args), ctx, mod, depth);
      }
    }
  }
}

/** Return the 0-based parameter index of a variable name in the current function's parameter list. */
export function xaPnamesFindIdx(pname: unknown, pnames: unknown, idx: unknown): unknown {
  if ((pnames === null)) {
    return null;
  } else if (al_equal(head(pnames), pname)) {
    return idx;
  } else {
    return xaPnamesFindIdx(pname, tail(pnames), (idx + 1n));
  }
}

/** Count how many times a variable name is bound in the lexical environment (to detect shadowing). */
export function xaEnvCountName(vname: unknown, env: unknown, cnt: unknown): unknown {
  if ((env === null)) {
    return cnt;
  } else if (al_equal(head(head(env)), vname)) {
    return xaEnvCountName(vname, tail(env), (cnt + 1n));
  } else {
    return xaEnvCountName(vname, tail(env), cnt);
  }
}

/** Prove a local symbol refers directly to an unshadowed, immutable parameter whose entry guard already verified its raw struct tag/size. */
export function xaVerifiedRawStructParamP(s: unknown, sub: unknown, ci: unknown, ctx: unknown, mod: unknown): unknown {
  if (((symbolp(s) === null) || (numberp(ci) === null) || (ci < 1n))) {
    return null;
  } else {
    const fn = xaFnctxXfcfn(ctx);
    if (al_equal(al_len(fn), 0n)) {
      return null;
    } else {
      const sname = String(s);
      if (((!(xaAvlGet(sname, xaFnctxXfcmut(ctx)) === null)) ||
        (!(xaAvlGet(sname, xaFnctxXfcboxed(ctx)) === null)))) {
        return null;
      } else if ((!(al_equal(xaEnvCountName(sname, xaFnctxXfcenv(ctx), 0n), 1n)))) {
        return null;
      } else {
        const pidx = xaPnamesFindIdx(sname, xaFnctxXfcparams(ctx), 0n);
        if ((pidx === null)) {
          return null;
        } else {
          const parloc = nth(pidx, xaFnctxXfcparlocs(ctx));
          const curloc = xaLexLookup(sname, xaFnctxXfcenv(ctx));
          if (((curloc === null) || (!(al_truthy(xaLocEqP(curloc, parloc)))))) {
            return null;
          } else {
            const pt = nth(pidx, xaTypFnParams(fn, mod));
            const isok = (al_equal(sub, 120n) ? xaRawF64StructP(pt, mod) : xaRawI64StructP(pt, mod));
            if (((isok === null) || (!(al_equal(xaLexLookup(sname, xaFnctxXfcfix(ctx)), pt))))) {
              return null;
            } else {
              const nf = xaTypStructNf(pt, mod);
              if ((numberp(nf) && (ci <= nf))) {
                return curloc;
              } else {
                return null;
              }
            }
          }
        }
      }
    }
  }
}

/** Emit a direct field load (and boxing) from an entry-verified raw `f64` or `i64` struct parameter without re-checking header tags. */
export function xaCgRawVerifiedRef(vloc: unknown, sub: unknown, ci: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isreg = (al_equal(head(vloc), 0n) && al_equal(nth(2n, vloc), 0n));
  const fastreg = (al_truthy(isreg) ? nth(1n, vloc) : 0n);
  const m0 = (al_truthy(isreg) ? mod : xaEmitReadVar(vloc, 0n, mod));
  const off = (11n + ((ci - 1n) * 8n));
  if (al_equal(sub, 120n)) {
    return cons(ctx, xaEmit(m0, movsdXm(0n, fastreg, off), xaCgF64BoxXmm0, xaFinishTail(intail, ctx)));
  } else {
    const lp = xaCmodLabel(".Ld", m0);
    const ldone = head(lp);
    const __th_1 = xaEmit(tail(lp), movRm(0n, fastreg, off));
    const __th_2 = xaCgRawI64BoxRax(ldone, __th_1);
    const __th_3 = xaFinishTail(intail, ctx, __th_2);
    return cons(ctx, __th_3);
  }
}

/** Load an unboxed `f64` struct field directly into `dstxmm`, skipping header checks on verified params and emitting cold fallback otherwise. */
export function xaCgF64LoadRawField(s: unknown, ci: unknown, dstxmm: unknown, ctx: unknown, mod: unknown): unknown {
  const vloc = xaVerifiedRawStructParamP(s, 120n, ci, ctx, mod);
  if ((al_bool((vloc === null)) === null)) {
    const isreg = (al_equal(head(vloc), 0n) && al_equal(nth(2n, vloc), 0n));
    const fastreg = (al_truthy(isreg) ? nth(1n, vloc) : 0n);
    const m0 = (al_truthy(isreg) ? mod : xaEmitReadVar(vloc, 0n, mod));
    const off = (11n + ((ci - 1n) * 8n));
    return cons(ctx, xaEmit(m0, movsdXm(dstxmm, fastreg, off)));
  } else {
    const loc = xaLexLookup(String(s), xaFnctxXfcenv(ctx));
    const isreg = (al_equal(head(loc), 0n) && al_equal(nth(2n, loc), 0n));
    const fastreg = (al_truthy(isreg) ? nth(1n, loc) : 0n);
    const m0 = (al_truthy(isreg) ? mod : xaEmitReadVar(loc, 0n, mod));
    const lp1 = xaCmodLabel(".Lrf", m0);
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Lrd", tail(lp1));
    const ldone = head(lp2);
    return cons(
      ctx,
      xaEmit(
        xaEmit(tail(lp2), leaRm(1n, fastreg, -5n)),
        testRi(1n, 7n),
        jcc("ne", lslow),
        movRm(1n, fastreg, -5n),
        movRr(2n, 1n),
        andRi(1n, 248n),
        cmpRi(1n, 120n),
        jcc("ne", lslow),
        shrRi(2n, 8n),
        cmpRi(2n, (16n + (ci * 8n))),
        jcc("b", lslow),
        movsdXm(dstxmm, fastreg, (11n + ((ci - 1n) * 8n))),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([1n, 7n, fastreg]),
        xaCmodEmitCold([4n, 6n, (ci * 8n)]),
        xaCmodEmitCold([9n, "rt_b_vec_ref"]),
        xaCmodEmitCold([14n, 1n, 0n, -5n]),
        xaCmodEmitCold([13n, 1n, 7n]),
        xaCmodEmitCold([5n, "ne", "rt_err_type"]),
        xaCmodEmitCold([2n, 1n, 0n, -5n]),
        xaCmodEmitCold([31n, 1n, 248n]),
        xaCmodEmitCold([10n, 1n, 216n]),
        xaCmodEmitCold([5n, "ne", "rt_err_type"]),
        xaCmodEmitCold([2n, 0n, 0n, 3n]),
        xaCmodEmitCold([79n, dstxmm, 0n]),
        xaCmodEmitCold([7n, ldone])
      )
    );
  }
}

/** Emit SSE2/XMM instructions for unboxed `f64` operations (`+`/`-`/`*`/`/`/`sqrt`, struct/vec loads, `f64` casts, and `$f64` ABI calls). */
export function xaCgF64UnboxedOp(hname: unknown, args: unknown, dstxmm: unknown, ctx: unknown, mod: unknown): unknown {
  const accCi = (
    (xaUnshadowedBuiltinP(hname, ctx, mod) === null)
      ? xaF64StructAccIdx(hname, args, ctx, mod)
      : null
  );
  if (pairp(accCi)) {
    if (al_eq(head(accCi), sym("raw"))) {
      return xaCgF64LoadRawField(head(args), tail(accCi), dstxmm, ctx, mod);
    } else {
      return cons(
        ctx,
        xaEmit(
          mod,
          xaEmitAtomInto(head(args), 0n, ctx),
          movRm(0n, 0n, (11n + (tail(accCi) * 8n))),
          movRm(0n, 0n, 3n),
          movqXr(dstxmm, 0n)
        )
      );
    }
  } else if (((xaUnshadowedBuiltinP(hname, ctx, mod) === null) && al_truthy(xaO2FnF64abiP(hname, mod)))) {
    const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
    const flbl = xaFnLblOf(head(frec), hname, mod);
    return xaCgF64abiCallEmit(flbl, xaTypFnParams(hname, mod), args, dstxmm, dstxmm, null, null, ctx, mod);
  } else if (al_equal(hname, "__xa_raw_f64_ref")) {
    return xaCgF64LoadRawField(head(args), nth(1n, args), dstxmm, ctx, mod);
  } else if ((al_equal(hname, "quote") && f64p(head(args)))) {
    const __th_1 = mod;
    const __th_2 = xaCgQuoteInto(head(args), 0n, __th_1);
    const __th_3 = xaCmodEmit([2n, 0n, 0n, 3n], __th_2);
    const __th_4 = xaCmodEmit([79n, dstxmm, 0n], __th_3);
    return cons(ctx, __th_4);
  } else if (al_equal(hname, "f64")) {
    const a0 = head(args);
    if ((numberp(a0) && al_truthy(xaFixnumFits(a0)))) {
      const m1 = xaEmit(mod, movRi(0n, a0));
      return cons(ctx, xaEmit(m1, cvtsi2sdXr(dstxmm, 0n)));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(a0, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), sarRi(0n, 3n));
      return cons(ctx1, xaEmit(m1, cvtsi2sdXr(dstxmm, 0n)));
    }
  } else if ((al_equal(hname, "f64-vec-ref") ||
    (al_equal(hname, "at") && al_equal(xaExprType(head(args), ctx, mod), "f64-vec")))) {
    return xaCgF64VecrefUnboxed(head(args), nth(1n, args), dstxmm, ctx, mod);
  } else if ((al_equal(hname, "vec-ref") || al_equal(hname, "at"))) {
    const ci = nth(1n, args);
    if (al_truthy(xaRawF64StructP(xaExprType(head(args), ctx, mod), mod))) {
      return xaCgF64LoadRawField(head(args), ci, dstxmm, ctx, mod);
    } else {
      return cons(
        ctx,
        xaEmit(
          mod,
          xaEmitAtomInto(head(args), 0n, ctx),
          movRm(0n, 0n, (11n + (ci * 8n))),
          movRm(0n, 0n, 3n),
          movqXr(dstxmm, 0n)
        )
      );
    }
  } else if (((xaListLen(args) >= 3n) && (al_equal(hname, "+") || al_equal(hname, "*")))) {
    const folded = xaF64LeftFold((al_equal(hname, "+") ? sym("f64+") : sym("f64*")), head(args), tail(args));
    return xaCgF64Unboxed(folded, dstxmm, ctx, mod);
  } else if (al_equal(hname, "f64sqrt")) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(head(args), dstxmm, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(ctx1, xaEmit(tail(r1), sqrtsdXx(dstxmm, dstxmm)));
  } else {
    const sseop = ((al_equal(hname, "f64+") || al_equal(hname, "+")) ? 86n : ((al_equal(hname, "f64-") || al_equal(hname, "-")) ? 87n : ((al_equal(hname, "f64*") || al_equal(hname, "*")) ? 88n : 89n)));
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(head(args), dstxmm, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const r2 = xaCgF64Unboxed(nth(1n, args), (dstxmm + 1n), ctx1, tail(r1));
    const ctx2 = xaCtxRestoreCar(saved, r2);
    return cons(ctx2, xaCmodEmit([sseop, dstxmm, (dstxmm + 1n)], tail(r2)));
  }
}

/** Evaluate an unboxable `f64` expression into `dstxmm`, reading unboxed XMM locals, unboxing boxed locals, or dispatching ops. */
export function xaCgF64Unboxed(expr: unknown, dstxmm: unknown, ctx: unknown, mod: unknown): unknown {
  if (symbolp(expr)) {
    const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
    if (al_equal(head(loc), 3n)) {
      return cons(ctx, xaEmit(mod, movsdXx(dstxmm, nth(1n, loc))));
    } else if ((al_equal(head(loc), 0n) && al_equal(nth(2n, loc), 0n))) {
      const m1 = xaEmit(mod, movRm(0n, nth(1n, loc), 3n));
      return cons(ctx, xaEmit(m1, movqXr(dstxmm, 0n)));
    } else {
      return cons(ctx, xaEmit(mod, xaEmitReadVar(loc, 0n), movRm(0n, 0n, 3n), movqXr(dstxmm, 0n)));
    }
  } else {
    return xaCgF64UnboxedOp(String(head(expr)), tail(expr), dstxmm, ctx, mod);
  }
}

/** Emit an unboxed `f64-vec-ref` directly into `dstxmm` with BCE bounds-check elision and negative-index support. */
export function xaCgF64VecrefUnboxed(v: unknown, i: unknown, dstxmm: unknown, ctx: unknown, mod: unknown): unknown {
  const inb = xaBceInboundsP(v, i, ctx, mod);
  if ((numberp(i) && (i >= 0n) && (i <= 268435455n))) {
    const m0 = xaEmitAtomInto(v, 0n, ctx, mod);
    return cons(
      ctx,
      xaEmit(
        (al_truthy(inb) ? m0 : xaEmit(m0, movRm(1n, 0n, 3n), cmpRi(1n, i), jcc("be", "rt_prim_oob"))),
        movRm(0n, 0n, (11n + (i * 8n))),
        movqXr(dstxmm, 0n)
      )
    );
  } else {
    const pr = xaCgPairArgs(v, i, ctx, mod);
    const m3 = (
      al_truthy(inb)
        ? tail(pr)
        : (() => {
          const m1 = xaEmit(tail(pr), movRm(1n, 7n, 3n), shlRi(1n, 3n));
          const lp = xaCmodLabel(".Lfvp", m1);
          const lpos = head(lp);
          return xaEmit(
            xaEmit(tail(lp), cmpRi(6n, 0n)),
            jcc("ge", lpos),
            addRr(6n, 1n),
            label(lpos),
            cmpRr(6n, 1n),
            jcc("ae", "rt_prim_oob")
          );
        })()
    );
    const m4 = xaEmit(m3, leaRm(2n, 7n, 11n));
    const m5 = xaEmit(m4, addRr(2n, 6n));
    const m6 = xaEmit(m5, movRm(0n, 2n, 0n));
    return cons(head(pr), xaEmit(m6, movqXr(dstxmm, 0n)));
  }
}

/** Allocate a 16-byte tagged `f64` box (header 4312, tag 5) in the nursery from `xmm0` with a cold `rt_f64_box_slow` fallback. */
export function xaCgF64BoxXmm0(mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Lfbs", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lfbd", tail(lp1));
  const ldone = head(lp2);
  return xaEmit(
    xaEmit(tail(lp2), movRr(0n, 12n)),
    addRi(0n, 16n),
    cmpRr(0n, 13n),
    jcc("a", lslow),
    movRi(1n, 4312n),
    movMr(12n, 0n, 1n),
    movqRx(1n, 0n),
    movMr(12n, 8n, 1n),
    leaRm(0n, 12n, 5n),
    addRi(12n, 16n),
    label(ldone),
    xaCmodEmitCold([0n, lslow]),
    xaCmodEmitCold([9n, "rt_f64_box_slow"]),
    xaCmodEmitCold([7n, ldone])
  );
}

/** Recognize explicit `f64*` arithmetic, conversion, vector-ref, and comparison builtin names. */
export function xaF64BuiltinNameP(hname: unknown): unknown {
  return (
    al_equal(hname, "f64+") ||
    (
      al_equal(hname, "f64-") ||
      (
        al_equal(hname, "f64*") ||
        (
          al_equal(hname, "f64/") ||
          (
            al_equal(hname, "f64sqrt") ||
            (
              al_equal(hname, "f64") ||
              (
                al_equal(hname, "f64-vec-ref") ||
                (
                  al_equal(hname, "f64->int") ||
                  (al_equal(hname, "f64<") || (al_equal(hname, "f64>") || al_equal(hname, "f64=")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Emit unboxed `ucomisd` comparisons materializing `t`/`nil` in rax while preserving IEEE-754 NaN-false semantics. */
export function xaCgF64CmpVal(hname: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgF64Unboxed(e1, 0n, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const r2 = xaCgF64Unboxed(e2, 1n, ctx1, tail(r1));
  const ctx2 = xaCtxRestoreCar(saved, r2);
  const m0 = tail(r2);
  if (al_equal(hname, "f64<")) {
    const m1 = xaEmit(m0, ucomisdXx(1n, 0n));
    return cons(ctx2, xaFinishTail(intail, ctx2, xaEmitBoolCmov("a", m1)));
  } else if (al_equal(hname, "f64>")) {
    const m1 = xaEmit(m0, ucomisdXx(0n, 1n));
    return cons(ctx2, xaFinishTail(intail, ctx2, xaEmitBoolCmov("a", m1)));
  } else {
    const lp = xaCmodLabel(".Lfev", m0);
    const ldone = head(lp);
    return cons(
      ctx2,
      xaEmit(
        xaEmit(tail(lp), ucomisdXx(0n, 1n)),
        movRi(0n, 7n),
        jcc("b", ldone),
        movRrip(1n, "rt_val_t"),
        cmovcc("e", 0n, 1n),
        label(ldone),
        xaFinishTail(intail, ctx2)
      )
    );
  }
}

/** Compile `f64` builtins using unboxed XMM evaluation + boxing whenever operands unbox, else falling back to runtime helpers. */
export function xaCgF64Builtin(hname: unknown, binfo: unknown, args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const barity = head(binfo);
  if ((numberp(barity) && (barity >= 0n) && (!(al_equal(argc, barity))))) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))));
  } else if ((al_equal(argc, 1n) && al_equal(hname, "f64->int"))) {
    if (al_truthy(xaF64UnboxableP(head(args), ctx, mod, 0n))) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64Unboxed(head(args), 0n, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), call("rt_f64_xmm0_to_int"));
      return cons(ctx1, xaFinishTail(intail, ctx1, m1));
    } else {
      return xaCgFixed1(nth(1n, binfo), args, intail, ctx, mod);
    }
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hname, "f64<") || al_equal(hname, "f64>") || al_equal(hname, "f64=")))) {
    if ((al_truthy(xaF64UnboxableP(head(args), ctx, mod, 0n)) &&
      al_truthy(xaF64UnboxableP(nth(1n, args), ctx, mod, 1n)))) {
      return xaCgF64CmpVal(hname, head(args), nth(1n, args), intail, ctx, mod);
    } else {
      return xaCgFixed2(nth(1n, binfo), args, intail, ctx, mod);
    }
  } else if (al_truthy(xaF64UnboxableOpP(hname, args, argc, ctx, mod, 0n))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(cons(stringToSymbol(hname), args), 0n, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaCgF64BoxXmm0(tail(r1));
    return cons(ctx1, xaFinishTail(intail, ctx1, m1));
  } else if (al_equal(argc, 1n)) {
    return xaCgFixed1(nth(1n, binfo), args, intail, ctx, mod);
  } else {
    return xaCgFixed2(nth(1n, binfo), args, intail, ctx, mod);
  }
}

/** Flatten prefix arguments and trailing `(list ...)` elements from an `apply` call into a direct argument list. */
export function xaCgApplySpreadArgs(args: unknown, acc: unknown): unknown {
  if ((tail(args) === null)) {
    return xaAppendFast(reverse(acc), tail(head(args)));
  } else {
    return xaCgApplySpreadArgs(tail(args), cons(head(args), acc));
  }
}

/** True when `(apply fn p... (list ...))` targets an unshadowed known user function with matching spread arity. */
export function xaCgApplyDirectFnP(args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(args) &&
    pairp(tail(args)) &&
    al_truthy(xaProperListP(args)) &&
    symbolp(head(args)) &&
    (!(head(args) === null)) &&
    (!(al_eq(head(args), true))))) {
    const fnm = String(head(args));
    const l = head(reverse(args));
    return (
      (!al_truthy(xaBiAliasP(fnm)))
        ? (
          (xaLexLookup(fnm, xaFnctxXfcenv(ctx)) === null)
            ? (
              pairp(l)
                ? (
                  al_truthy(xaProperListP(l))
                    ? (
                      symbolp(head(l))
                        ? (
                          al_equal(String(head(l)), "list")
                            ? (
                              al_truthy(xaUnshadowedBuiltinP("list", ctx, mod))
                                ? (() => {
                                  const frec = xaSbGetVal(fnm, xaCmodXcmfuns(mod));
                                  return (
                                    al_bool((!(frec === null))) &&
                                    al_equal(xaListLen(xaCgApplySpreadArgs(tail(args), null)), nth(1n, frec))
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
        )
        : null
    );
  } else {
    return null;
  }
}

/** Compile `(apply fn arg ... list)`, lowering known-fn `(list ...)` tail calls directly and using `xa-cg-apply-tail` for O(1) tail calls. */
export function xaCgApplyBuiltinOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(intail, true) && al_truthy(xaCgApplyDirectFnP(args, ctx, mod)))) {
    const fnm = String(head(args));
    const frec = xaSbGetVal(fnm, xaCmodXcmfuns(mod));
    const sargs = xaCgApplySpreadArgs(tail(args), null);
    return xaCgDefunCall(fnm, frec, sargs, intail, ctx, mod);
  } else {
    const argc = xaListLen(args);
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(argc, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const topsl = ((base + argc) - 1n);
    const ev = xaCgEvalArgsRevSlots(args, topsl, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(saved, ev);
    const m0 = xaClearMvIf2(intail, tail(ev));
    const m1 = xaEmit(m0, movRi(7n, argc));
    const m2 = xaEmit(m1, leaRm(6n, 5n, xaSlotOff(topsl)));
    const tg = xaCgTailGuardCode(xaCmodRetguard(m2), xaCgScalarReturnP(ctx2, m2));
    if ((al_equal(intail, true) &&
      (argc >= 2n) &&
      (!(al_eq(tg, sym("unsupported")))) &&
      (xaCmodXcmprof(m2) === null) &&
      (xaFnctxXfcleaf(ctx2) === null))) {
      return xaCgApplyTail(argc, topsl, tg, ctx2, m2);
    } else {
      const m3 = xaEmit(m2, call("rt_b_apply"));
      if (al_equal(intail, 2n)) {
        return cons(ctx2, m3);
      } else {
        return cons(ctx2, xaFinishTail(intail, ctx2, m3));
      }
    }
  }
}

/**
 * Tail-position apply: rt_apply_tp stages a fixed-arity closure call into the argument registers (r10 = closure);
 * the frame is then torn down and entered with a jump (or via rt_tail_guard when a return-type guard or
 * single-value truncation applies), keeping tail apply O(1) stack. Anything declined falls back to rt_b_apply.
 */
export function xaCgApplyTail(argc: unknown, topsl: unknown, tg: unknown, ctx: unknown, mod: unknown): unknown {
  const lp = xaCmodLabel(".Lap_fb_", mod);
  const lfb = head(lp);
  const lp2 = xaCmodLabel(".Lap_mv_", tail(lp));
  const lmv = head(lp2);
  const m1 = xaEmit(
    xaEmit(tail(lp2), call("rt_apply_tp")),
    cmpRi(0n, 0n),
    jcc("e", lfb),
    movRm(11n, 10n, 4n),
    movRm(15n, 5n, -32n),
    movRm(14n, 5n, -24n),
    movRm(3n, 5n, -16n),
    movRr(4n, 5n),
    pop(5n)
  );
  const m2 = ((tg === null) ? xaEmit(m1, jmpR(11n)) : xaEmit(m1, movRi(0n, tg), jmp("rt_tail_guard")));
  const m3 = xaEmit(m2, label(lfb), movRi(7n, argc), leaRm(6n, 5n, xaSlotOff(topsl)), call("rt_b_apply"));
  const m4 = (
    (tg === null)
      ? xaEmit(
        m3,
        movRgs(9n, 224n),
        cmpRr(9n, 4n),
        jcc("ne", lmv),
        leaRm(9n, 5n, 16n),
        movGsr(224n, 9n),
        label(lmv)
      )
      : m3
  );
  return cons(ctx, xaFinishTail(true, ctx, m4));
}

/** Emit a 0-argument runtime helper call and finalize tail position. */
export function xaCgFixed0(flbl: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const m1 = xaEmit(mod, call(flbl));
  return cons(ctx, xaFinishTail(intail, ctx, m1));
}

/** Emit a 1-argument runtime helper call (staging arg in `rdi`), using the atomic fast path when applicable. */
export function xaCgFixed1(flbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const arg0 = head(args);
  if (al_truthy(xaAtomP(arg0))) {
    return xaCgFixed1Atom(flbl, arg0, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg0, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(ctx1, xaEmit(xaEmit(tail(r1), movRr(7n, 0n)), call(flbl), xaFinishTail(intail, ctx1)));
  }
}

/** Fast path loading an atomic single argument directly into `rdi` before calling a runtime helper. */
export function xaCgFixed1Atom(flbl: unknown, arg0: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, xaEmitAtomInto(arg0, 7n, ctx), call(flbl), xaFinishTail(intail, ctx)));
}

/** Emit a 2-argument runtime helper call with operands evaluated into `rdi` and `rsi`. */
export function xaCgFixed2(flbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(head(args), nth(1n, args), ctx, mod);
  const m1 = xaEmit(tail(pr), call(flbl));
  return cons(head(pr), xaFinishTail(intail, head(pr), m1));
}

/** Check whether an atomic expression is pure, non-mutable, and guaranteed not to trap as an unbound global. */
export function xaCgAtomPureLocalP(expr: unknown, ctx: unknown): unknown {
  if (((expr === null) || numberp(expr) || stringp(expr))) {
    return true;
  } else if (symbolp(expr)) {
    const sname = String(expr);
    return (
      al_bool((al_bool((xaLexLookup(sname, xaFnctxXfcenv(ctx)) === null)) === null)) &&
      (
        al_bool((xaAvlGet(sname, xaFnctxXfcmut(ctx)) === null)) &&
        al_bool((xaAvlGet(sname, xaFnctxXfcboxed(ctx)) === null))
      )
    );
  } else if ((pairp(expr) && symbolp(head(expr)) && al_equal(String(head(expr)), "quote"))) {
    return true;
  } else {
    return null;
  }
}

/** Evaluate 3 arguments into `rdi` (7), `rsi` (6), `rdx` (2), avoiding stack spills when `a3` or both `(a1, a2)` are pure atoms. */
export function xaCgLoad3Args(a1: unknown, a2: unknown, a3: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomInP(a3, ctx))) {
    const pr = xaCgPairArgs(a1, a2, ctx, mod);
    const m1 = xaEmitAtomInto(a3, 2n, head(pr), tail(pr));
    return cons(head(pr), m1);
  } else if ((al_truthy(xaAtomInP(a1, ctx)) &&
    al_truthy(xaCgAtomPureLocalP(a1, ctx)) &&
    al_truthy(xaAtomInP(a2, ctx)) &&
    al_truthy(xaCgAtomPureLocalP(a2, ctx)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r3 = xaCgExpr(a3, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r3);
    const __th_1 = xaEmit(tail(r3), movRr(2n, 0n));
    const __th_2 = xaEmitAtomInto(a1, 7n, ctx1, __th_1);
    const __th_3 = xaEmitAtomInto(a2, 6n, ctx1, __th_2);
    return cons(ctx1, __th_3);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(2n, ctx);
    const s0 = head(sp);
    const s1 = (s0 + 1n);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(a1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExpr(a2, null, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2);
    const m2 = xaEmit(tail(r2), movMr(5n, xaSlotOff(s1), 0n));
    const r3 = xaCgExpr(a3, null, ctx3, m2);
    const ctx4 = xaCtxRestoreCar(saved, r3);
    return cons(
      ctx4,
      xaEmit(xaEmit(tail(r3), movRr(2n, 0n)), movRm(7n, 5n, xaSlotOff(s0)), movRm(6n, 5n, xaSlotOff(s1)))
    );
  }
}

/** Emit an `-O2` inline nursery fast path for FBIP `i64-vec-set` / `put`, falling back to cold `rt_fbip_i64_vec_set` when tenured/OOB/negative. */
export function xaCgInlineFbipI64vecset(a1: unknown, a2: unknown, a3: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isi64v = al_equal(xaExprType(a1, ctx, mod), "i64-vec");
  const ifix = xaExprFixnumP(a2, ctx, mod);
  const vfix = xaExprFixnumP(a3, ctx, mod);
  const inb = xaBceInboundsP(a1, a2, ctx, mod);
  const pr = xaCgLoad3Args(a1, a2, a3, ctx, mod);
  const ctx1 = head(pr);
  const lp1 = xaCmodLabel(".Ls", tail(pr));
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const m1 = xaCgI64vecTag5Chk(isi64v, 7n, lslow, tail(lp2));
  const m2 = (al_truthy(ifix) ? m1 : xaEmit(m1, testRi(6n, 7n), jcc("ne", lslow)));
  const m3 = (al_truthy(vfix) ? m2 : xaEmit(m2, testRi(2n, 7n), jcc("ne", lslow)));
  const m4 = xaEmit(
    m3,
    movRgs(10n, 320n),
    cmpRi(10n, 2n),
    jcc("e", lslow),
    movRgs(10n, 16n),
    movRgs(11n, 65488n),
    cmpRr(10n, 11n),
    cmovcc("b", 10n, 11n),
    leaRm(11n, 7n, -5n),
    cmpRr(11n, 10n),
    jcc("b", lslow),
    movRgs(10n, 24n),
    cmpRr(11n, 10n),
    jcc("ae", lslow)
  );
  const m5 = (
    al_truthy(inb)
      ? m4
      : xaEmit(m4, movRm(1n, 7n, 3n), shlRi(1n, 3n), cmpRr(6n, 1n), jcc("ae", lslow))
  );
  return cons(
    ctx1,
    xaEmit(
      m5,
      leaRm(1n, 7n, 11n),
      addRr(1n, 6n),
      movRr(0n, 2n),
      sarRi(0n, 3n),
      movMr(1n, 0n, 0n),
      movRr(0n, 7n),
      label(ldone),
      xaCmodEmitCold([0n, lslow]),
      xaCmodEmitCold([9n, "rt_fbip_i64_vec_set"]),
      xaCmodEmitCold([7n, ldone]),
      xaFinishTail(intail, ctx1)
    )
  );
}

/** Emit a 3-argument runtime helper call (`rdi`, `rsi`, `rdx`), specializing `-O2` FBIP `i64-vec-set` inline and avoiding unnecessary spills. */
export function xaCgFixed3(flbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const a1 = head(args);
  const a2 = nth(1n, args);
  const a3 = nth(2n, args);
  if ((al_truthy(xaCmodO2P(mod)) &&
    al_equal(flbl, "rt_fbip_i64_vec_set") &&
    (xaFnctxXfcleaf(ctx) === null))) {
    return xaCgInlineFbipI64vecset(a1, a2, a3, intail, ctx, mod);
  } else {
    const pr = xaCgLoad3Args(a1, a2, a3, ctx, mod);
    const m1 = xaEmit(tail(pr), call(flbl));
    return cons(head(pr), xaFinishTail(intail, head(pr), m1));
  }
}

/** Emit a 4-argument runtime helper call (`rdi`, `rsi`, `rdx`, `rcx`), spilling earlier args when args 3-4 are non-atomic. */
export function xaCgFixed4(flbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const a1 = head(args);
  const a2 = nth(1n, args);
  const a3 = nth(2n, args);
  const a4 = nth(3n, args);
  if ((al_truthy(xaAtomInP(a3, ctx)) && al_truthy(xaAtomInP(a4, ctx)))) {
    return xaCgFixed4Atoms(flbl, a1, a2, a3, a4, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(3n, ctx);
    const s0 = head(sp);
    const s1 = (s0 + 1n);
    const s2 = (s0 + 2n);
    const ctx1 = tail(sp);
    const r1 = xaCgExpr(a1, null, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(s0), 0n));
    const r2 = xaCgExpr(a2, null, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2);
    const m2 = xaEmit(tail(r2), movMr(5n, xaSlotOff(s1), 0n));
    const r3 = xaCgExpr(a3, null, ctx3, m2);
    const ctx4 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r3);
    const m3 = xaEmit(tail(r3), movMr(5n, xaSlotOff(s2), 0n));
    const r4 = xaCgExpr(a4, null, ctx4, m3);
    const ctx5 = xaCtxRestoreCar(saved, r4);
    return cons(
      ctx5,
      xaEmit(
        xaEmit(tail(r4), movRr(1n, 0n)),
        movRm(7n, 5n, xaSlotOff(s0)),
        movRm(6n, 5n, xaSlotOff(s1)),
        movRm(2n, 5n, xaSlotOff(s2)),
        call(flbl),
        xaFinishTail(intail, ctx5)
      )
    );
  }
}

/** Fast path for 4-argument runtime calls when arguments 3 and 4 are atomic. */
export function xaCgFixed4Atoms(flbl: unknown, a1: unknown, a2: unknown, a3: unknown, a4: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(a1, a2, ctx, mod);
  const ctx1 = head(pr);
  const __th_1 = pr;
  const __th_2 = tail(__th_1);
  const __th_3 = xaEmitAtomInto(a3, 2n, ctx1, __th_2);
  const __th_4 = xaEmitAtomInto(a4, 1n, ctx1, __th_3);
  const __th_5 = xaCmodEmit([9n, flbl], __th_4);
  const __th_6 = xaFinishTail(intail, ctx1, __th_5);
  return cons(ctx1, __th_6);
}

/** Emit a variadic runtime builtin call passing argc in `rdi` and a pointer to reverse-order spilled args in `rsi`. */
export function xaCgVariadicBuiltin(flbl: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const argc = xaListLen(args);
  if (al_equal(argc, 0n)) {
    return xaCgVariadic0(flbl, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(argc, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const topsl = ((base + argc) - 1n);
    const ev = xaCgEvalArgsRevSlots(args, topsl, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(saved, ev);
    return cons(
      ctx2,
      xaEmit(
        xaEmit(tail(ev), movRi(7n, argc)),
        leaRm(6n, 5n, xaSlotOff(topsl)),
        call(flbl),
        xaFinishTail(intail, ctx2)
      )
    );
  }
}

/** Fast path for 0-argument calls to variadic runtime builtins (`rdi = 0`, `rsi = 0`). */
export function xaCgVariadic0(flbl: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, movRi(7n, 0n), movRi(6n, 0n), call(flbl), xaFinishTail(intail, ctx)));
}

/** Emit one inline `car`/`cdr` dereference step (passing `nil` through, checking tag 1, and cold-calling on type error). */
export function xaCgCarcdrStep(off: unknown, slowlbl: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Ld", mod);
  const ldone = head(lp1);
  const lp2 = xaCmodLabel(".Ls", tail(lp1));
  const lslow = head(lp2);
  return xaEmit(
    xaEmit(tail(lp2), cmpRi(0n, 7n)),
    jcc("e", ldone),
    leaRm(1n, 0n, -1n),
    testRi(1n, 7n),
    jcc("ne", lslow),
    movRm(0n, 0n, off),
    label(ldone),
    xaCmodEmitCold([0n, lslow]),
    xaCmodEmitCold([1n, 7n, 0n]),
    xaCmodEmitCold([9n, slowlbl]),
    xaCmodEmitCold([7n, ldone])
  );
}

/** Emit one inline `car`/`cdr` dereference step for a value already proven non-nil (omitting the `cmp rax, 7` guard). */
export function xaCgCarcdrStepNonnil(off: unknown, slowlbl: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Ld", mod);
  const ldone = head(lp1);
  const lp2 = xaCmodLabel(".Ls", tail(lp1));
  const lslow = head(lp2);
  return xaEmit(
    tail(lp2),
    leaRm(1n, 0n, -1n),
    testRi(1n, 7n),
    jcc("ne", lslow),
    movRm(0n, 0n, off),
    label(ldone),
    xaCmodEmitCold([0n, lslow]),
    xaCmodEmitCold([1n, 7n, 0n]),
    xaCmodEmitCold([9n, slowlbl]),
    xaCmodEmitCold([7n, ldone])
  );
}

/** Emit inline `car` or `cdr`, eliding tag checks on proven `pair` and nil checks on proven non-nil locals. */
export function xaCgInlineCarcdr(off: unknown, slowlbl: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ispair = al_equal(xaExprType(arg, ctx, mod), "pair");
  const isnonnil = (al_truthy(ispair) ? null : xaBceNonnilP(arg, ctx));
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m1 = (al_truthy(ispair) ? xaEmit(tail(r1), movRm(0n, 0n, off)) : (al_truthy(isnonnil) ? xaCgCarcdrStepNonnil(off, slowlbl, tail(r1)) : xaCgCarcdrStep(off, slowlbl, tail(r1))));
  return cons(ctx1, xaFinishTail(intail, ctx1, m1));
}

/** Emit fused two-step inline `caar`/`cadr`/`cdar`/`cddr` dereferences without intermediate function calls. */
export function xaCgInlineCarcdr2(off1: unknown, slow1: unknown, off2: unknown, slow2: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const ispair = al_equal(xaExprType(arg, ctx, mod), "pair");
  const isnonnil = (al_truthy(ispair) ? null : xaBceNonnilP(arg, ctx));
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const __th_1 = (al_truthy(ispair) ? xaEmit(tail(r1), movRm(0n, 0n, off1)) : (al_truthy(isnonnil) ? xaCgCarcdrStepNonnil(off1, slow1, tail(r1)) : xaCgCarcdrStep(off1, slow1, tail(r1))));
  const __th_2 = xaCgCarcdrStep(off2, slow2, __th_1);
  const __th_3 = xaFinishTail(intail, ctx1, __th_2);
  return cons(ctx1, __th_3);
}

/** Unroll `(nth k lst)` inline for constant indices `0 <= k <= 7`, falling back to `rt_b_nth` otherwise. */
export function xaCgTryInlineNthOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const k = head(args);
  const lst = nth(1n, args);
  if ((numberp(k) && (k >= 0n) && (k <= 7n))) {
    return xaCgInlineNth(k, lst, intail, ctx, mod);
  } else {
    return xaCgFixed2("rt_b_nth", args, intail, ctx, mod);
  }
}

/** Emit `k` unrolled pair-tag checks and `cdr` loads for inline `(nth k lst)`. */
export function xaCgNthCdrSteps(k: unknown, lnil: unknown, mod: unknown): unknown {
  if ((k <= 0n)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      leaRm(1n, 0n, -1n),
      testRi(1n, 7n),
      jcc("ne", lnil),
      movRm(0n, 0n, 15n),
      xaCgNthCdrSteps((k - 1n), lnil)
    );
  }
}

/** Compile `(nth k lst)` for small constant `k` into unrolled `cdr` steps followed by `car`, returning `nil` if the list ends early. */
export function xaCgInlineNth(k: unknown, lst: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(lst, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const lp1 = xaCmodLabel(".Ln", tail(r1));
  const lnil = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const __th_1 = lp2;
  const __th_2 = tail(__th_1);
  const __th_3 = xaCgNthCdrSteps(k, lnil, __th_2);
  const __th_4 = xaCmodEmit([14n, 1n, 0n, -1n], __th_3);
  const __th_5 = xaCmodEmit([13n, 1n, 7n], __th_4);
  const __th_6 = xaCmodEmit([5n, "ne", lnil], __th_5);
  const __th_7 = xaCmodEmit([2n, 0n, 0n, 7n], __th_6);
  const __th_8 = xaCmodEmit([7n, ldone], __th_7);
  const __th_9 = xaCmodEmit([0n, lnil], __th_8);
  const __th_10 = xaCmodEmit([4n, 0n, 7n], __th_9);
  const __th_11 = xaCmodEmit([0n, ldone], __th_10);
  const __th_12 = xaFinishTail(intail, ctx1, __th_11);
  return cons(ctx1, __th_12);
}

/** Materialize a Lisp boolean (`rt_val_t` vs `nil` = 7) into rax from CPU flags using branchless `cmovcc`. */
export function xaEmitBoolCmov(cc: unknown, mod: unknown): unknown {
  return xaEmit(mod, movRi(0n, 7n), movRrip(1n, "rt_val_t"), cmovcc(cc, 0n, 1n));
}

/** Emit the branchless `cmovcc` boolean materialization sequence into the cold code buffer. */
export function xaEmitBoolCmovCold(cc: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaCmodEmitCold([4n, 0n, 7n], __th_1);
  const __th_3 = xaCmodEmitCold([16n, 1n, "rt_val_t"], __th_2);
  return xaCmodEmitCold([76n, cc, 0n, 1n], __th_3);
}

/** Emit inline `(null x)` / `(not x)` comparing rax against `nil` (7) and selecting boolean via `cmov`. */
export function xaCgInlineNullOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const __th_1 = xaEmit(tail(r1), cmpRi(0n, 7n));
  const __th_2 = xaEmitBoolCmov("e", __th_1);
  const __th_3 = xaFinishTail(intail, ctx1, __th_2);
  return cons(ctx1, __th_3);
}

/** Canonicalize inferred expression types into coarse runtime tag kinds for static predicate folding. */
export function xaStaticTypeKind(ty: unknown, mod: unknown): unknown {
  if (al_equal(ty, 1n)) {
    return "num";
  } else if ((stringp(ty) === null)) {
    return null;
  } else if ((al_equal(ty, "bool") || al_equal(ty, "list"))) {
    return null;
  } else if ((al_equal(ty, "str") || al_equal(ty, "sym") || al_equal(ty, "pair") || al_equal(ty, "fn"))) {
    return ty;
  } else if ((al_equal(ty, "f64-vec") || al_equal(ty, "vec") || al_equal(ty, "map") || al_equal(ty, "slice"))) {
    return ty;
  } else if ((al_equal(ty, "f64") || al_equal(ty, "pid") || al_equal(ty, "i64-vec"))) {
    return ty;
  } else if ((al_equal(ty, "f32-vec") || al_equal(ty, "i32-vec") || al_equal(ty, "u8-vec"))) {
    return ty;
  } else if (al_truthy(xaRawF64StructP(ty, mod))) {
    return "raw-f64-struct";
  } else if (al_truthy(xaRawI64StructP(ty, mod))) {
    return "raw-i64-struct";
  } else if ((al_truthy(xaAdtTypeP(ty, mod)) || numberp(xaTypStructNf(ty, mod)))) {
    return "vec";
  } else {
    return null;
  }
}

/** Statically fold low-tag predicates (`pairp`, `stringp`, `symbolp`, `functionp`) on atomic operands to `1`/`0` when type is known. */
export function xaStaticTagpFold(tag: unknown, arg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaAtomP(arg) === null)) {
    return null;
  } else {
    const k = xaStaticTypeKind(xaExprType(arg, ctx, mod), mod);
    if ((k === null)) {
      return null;
    } else if (al_equal(tag, 1n)) {
      if (al_equal(k, "pair")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(tag, 2n)) {
      if (al_equal(k, "str")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(tag, 3n)) {
      if (al_equal(k, "sym")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(tag, 4n)) {
      if (al_equal(k, "fn")) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return null;
    }
  }
}

/** Statically fold `numberp` on atomic operands to `1` or `0` when the operand's runtime kind is known. */
export function xaStaticNumpFold(arg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaAtomP(arg) === null)) {
    return null;
  } else {
    const k = xaStaticTypeKind(xaExprType(arg, ctx, mod), mod);
    if ((k === null)) {
      return null;
    } else if (al_equal(k, "num")) {
      return 1n;
    } else {
      return 0n;
    }
  }
}

/** Statically fold tag-5 heap subtag predicates (`vecp`, `mapp`, `f64p`, typed-vec predicates, etc.) on atomic operands. */
export function xaStaticTag5pFold(sub: unknown, arg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaAtomP(arg) === null)) {
    return null;
  } else {
    const k = xaStaticTypeKind(xaExprType(arg, ctx, mod), mod);
    if ((k === null)) {
      return null;
    } else if (al_equal(sub, 104n)) {
      if ((al_equal(k, "vec") || al_equal(k, "raw-f64-struct") || al_equal(k, "raw-i64-struct"))) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 168n)) {
      if (al_equal(k, "map")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 200n)) {
      if (al_equal(k, "slice")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 216n)) {
      if (al_equal(k, "f64")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 72n)) {
      if (al_equal(k, "pid")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 136n)) {
      if (al_equal(k, "i64-vec")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 88n)) {
      if (al_equal(k, "f32-vec")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 184n)) {
      if (al_equal(k, "i32-vec")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 248n)) {
      if (al_equal(k, "u8-vec")) {
        return 1n;
      } else {
        return 0n;
      }
    } else if (al_equal(sub, 56n)) {
      if (al_equal(k, "f64-vec")) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return null;
    }
  }
}

/** Materialize a statically folded boolean constant (`rt_val_t` or `nil`) into rax and apply tail handling. */
export function xaCgEmitStaticBool(isone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const m1 = (al_equal(isone, 1n) ? xaEmit(mod, movRrip(0n, "rt_val_t")) : xaEmit(mod, movRi(0n, 7n)));
  return cons(ctx, xaFinishTail(intail, ctx, m1));
}

/** Emit inline 3-bit low-tag predicate check (`pairp`/`stringp`/`symbolp`/`functionp`) with static folding. */
export function xaCgInlineTagp(tag: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticTagpFold(tag, arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgEmitStaticBool(fold, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(r1), leaRm(1n, 0n, (0n - tag))),
        testRi(1n, 7n),
        xaEmitBoolCmov("e"),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Emit branchless inline `numberp` testing both fixnum (tag 0) and bignum (tag 6) via two `cmov` instructions. */
export function xaCgInlineNumpOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticNumpFold(arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgEmitStaticBool(fold, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(r1), movRr(2n, 0n)),
        movRi(0n, 7n),
        movRrip(1n, "rt_val_t"),
        testRi(2n, 7n),
        cmovcc("e", 0n, 1n),
        leaRm(2n, 2n, -6n),
        testRi(2n, 7n),
        cmovcc("e", 0n, 1n),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Emit a string low-tag (2) guard on rax jumping to `rt_bytes_notstr` unless statically known to be a string. */
export function xaCgStrTagChkRax(isstr: unknown, mod: unknown): unknown {
  if (al_truthy(isstr)) {
    return mod;
  } else {
    return xaEmit(mod, leaRm(1n, 0n, -2n), testRi(1n, 7n), jcc("ne", "rt_bytes_notstr"));
  }
}

/** Emit a string low-tag (2) guard on rdi jumping to `rt_bytes_notstr` unless statically known to be a string. */
export function xaCgStrTagChkRdi(isstr: unknown, mod: unknown): unknown {
  if (al_truthy(isstr)) {
    return mod;
  } else {
    return xaEmit(mod, leaRm(1n, 7n, -2n), testRi(1n, 7n), jcc("ne", "rt_bytes_notstr"));
  }
}

/** Compile 1-argument `(cat x)` / `(string-append x)` as a type-checked identity (zero-cost when already statically `str`). */
export function xaCgCat1(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(xaExprType(arg, ctx, mod), "str")) {
    return xaCgExpr(arg, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaCgStrTagChkRax(null, tail(r1));
    return cons(ctx1, xaFinishTail(intail, ctx1, m1));
  }
}

/** Emit inline `string-length` loading the byte length at `[rax+6]` and tagging it, with cold fallback unless statically `str`. */
export function xaCgInlineStrlenOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isstr = al_equal(xaExprType(arg, ctx, mod), "str");
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  if (al_truthy(isstr)) {
    return cons(ctx1, xaEmit(xaEmit(tail(r1), movRm(0n, 0n, 6n)), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
  } else {
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp2), leaRm(1n, 0n, -2n)),
        testRi(1n, 7n),
        jcc("ne", lslow),
        movRm(0n, 0n, 6n),
        shlRi(0n, 3n),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([1n, 7n, 0n]),
        xaCmodEmitCold([9n, "rt_b_string_length"]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Emit a string low-tag guard on rax jumping to a local slow label unless statically proven `str`. */
export function xaCgRaxStrChk(isstr: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isstr)) {
    return mod;
  } else {
    return xaEmit(mod, leaRm(1n, 0n, -2n), testRi(1n, 7n), jcc("ne", lslow));
  }
}

/** Emit inline `char-code` (fusing `(char-code (string-ref s i))` into `char-code-at` to avoid allocating a 1-char string). */
export function xaCgInlineCharcodeOn(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(arg) &&
    symbolp(head(arg)) &&
    al_equal(String(head(arg)), "string-ref") &&
    al_equal(xaListLen(tail(arg)), 2n) &&
    al_truthy(xaUnshadowedBuiltinP("string-ref", ctx, mod)))) {
    return xaCgInlineCcaOver([nth(1n, arg), nth(2n, arg)], intail, ctx, mod);
  } else {
    const isstr = al_equal(xaExprType(arg, ctx, mod), "str");
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const __th_1 = lp2;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgRaxStrChk(isstr, lslow, __th_2);
    const __th_4 = xaCmodEmit([2n, 1n, 0n, 6n], __th_3);
    const __th_5 = xaCmodEmit([10n, 1n, 0n], __th_4);
    const __th_6 = xaCmodEmit([5n, "le", lslow], __th_5);
    const __th_7 = xaCmodEmit([38n, 0n, 0n, 14n], __th_6);
    const __th_8 = xaCmodEmit([34n, 0n, 3n], __th_7);
    const __th_9 = xaCmodEmit([0n, ldone], __th_8);
    const __th_10 = xaCmodEmitCold([0n, lslow], __th_9);
    const __th_11 = xaCmodEmitCold([1n, 7n, 0n], __th_10);
    const __th_12 = xaCmodEmitCold([9n, "rt_b_char_code"], __th_11);
    const __th_13 = xaCmodEmitCold([7n, ldone], __th_12);
    const __th_14 = xaFinishTail(intail, ctx1, __th_13);
    return cons(ctx1, __th_14);
  }
}

/** Emit inline `string-ref` indexing directly into the preallocated 256-entry single-byte string table in `xa_bss_base`. */
export function xaCgInlineSrefOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const sexpr = head(args);
  const iexpr = nth(1n, args);
  const isstr = al_equal(xaExprType(sexpr, ctx, mod), "str");
  const isidx = xaExprFixnumP(iexpr, ctx, mod);
  const pr = xaCgPairArgs(sexpr, iexpr, ctx, mod);
  const ctx1 = head(pr);
  const lp1 = xaCmodLabel(".Ls", tail(pr));
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const __th_1 = lp2;
  const __th_2 = tail(__th_1);
  const __th_3 = xaCgCcaStrChk(isstr, lslow, __th_2);
  const __th_4 = xaCgCcaIdxChk(isidx, lslow, __th_3);
  const __th_5 = xaCmodEmit([1n, 1n, 6n], __th_4);
  const __th_6 = xaCmodEmit([36n, 1n, 3n], __th_5);
  const __th_7 = xaCmodEmit([2n, 2n, 7n, 6n], __th_6);
  const __th_8 = xaCmodEmit([22n, 1n, 2n], __th_7);
  const __th_9 = xaCmodEmit([5n, "ae", lslow], __th_8);
  const __th_10 = xaCmodEmit([14n, 2n, 7n, 14n], __th_9);
  const __th_11 = xaCmodEmit([40n, 1n, 2n, 1n], __th_10);
  const __th_12 = xaCmodEmit([15n, 2n, "xa_bss_base"], __th_11);
  const __th_13 = xaCmodEmit([11n, 2n, 33280n], __th_12);
  const __th_14 = xaCmodEmit([44n, 0n, 2n, 1n], __th_13);
  const __th_15 = xaCmodEmit([0n, ldone], __th_14);
  const __th_16 = xaCmodEmitCold([0n, lslow], __th_15);
  const __th_17 = xaCmodEmitCold([9n, "rt_b_string_ref"], __th_16);
  const __th_18 = xaCmodEmitCold([7n, ldone], __th_17);
  const __th_19 = xaFinishTail(intail, ctx1, __th_18);
  return cons(ctx1, __th_19);
}

/** Match an unshadowed `(cons a b)` with atomic operands eligible for `-O2` batched 2-cons nursery allocation. */
export function xaO2ConsCallP(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairp(expr) &&
    symbolp(head(expr)) &&
    al_equal(String(head(expr)), "cons") &&
    al_equal(xaListLen(tail(expr)), 2n) &&
    al_truthy(xaUnshadowedBuiltinP("cons", ctx, mod)))) {
    return (al_truthy(xaAtomInP(nth(1n, expr), ctx)) ? xaAtomInP(nth(2n, expr), ctx) : null);
  } else {
    return null;
  }
}

/** Emit a single 48-byte nursery bump allocation for nested `(cons (cons a b) c)` or `(cons a (cons b c))` at `-O2`. */
export function xaCgCons2Batch(outerfirst: unknown, a: unknown, b: unknown, c: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Ls", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lg", tail(lp1));
  const lgo = head(lp2);
  const m1 = xaEmit(tail(lp2), movRr(10n, 12n));
  const m2 = xaEmit(m1, leaRm(0n, 12n, 48n));
  const m3 = xaEmit(m2, cmpRr(0n, 13n));
  const m4 = xaEmit(m3, jcc("a", lslow));
  const m5 = xaEmit(m4, movRr(12n, 0n));
  const m6 = xaEmit(m5, label(lgo));
  const m7 = xaCmodEmitCold([0n, lslow], m6);
  const m8 = xaCmodEmitCold([4n, 7n, 48n], m7);
  const m9 = xaCmodEmitCold([9n, "rt_alloc"], m8);
  const m10 = xaCmodEmitCold([1n, 10n, 0n], m9);
  const m11 = xaCmodEmitCold([7n, lgo], m10);
  const m12 = xaEmit(m11, movRi(1n, 6152n));
  const m13 = xaEmit(m12, movMr(10n, 0n, 1n));
  if (al_truthy(outerfirst)) {
    return cons(
      ctx,
      xaEmit(
        m13,
        xaEmitAtomInto(a, 0n, ctx),
        movMr(10n, 8n, 0n),
        leaRm(0n, 10n, 25n),
        movMr(10n, 16n, 0n),
        movMr(10n, 24n, 1n),
        xaEmitAtomInto(b, 0n, ctx),
        movMr(10n, 32n, 0n),
        xaEmitAtomInto(c, 0n, ctx),
        movMr(10n, 40n, 0n),
        leaRm(0n, 10n, 1n),
        xaFinishTail(intail, ctx)
      )
    );
  } else {
    return cons(
      ctx,
      xaEmit(
        m13,
        xaEmitAtomInto(a, 0n, ctx),
        movMr(10n, 8n, 0n),
        xaEmitAtomInto(b, 0n, ctx),
        movMr(10n, 16n, 0n),
        movMr(10n, 24n, 1n),
        leaRm(0n, 10n, 1n),
        movMr(10n, 32n, 0n),
        xaEmitAtomInto(c, 0n, ctx),
        movMr(10n, 40n, 0n),
        leaRm(0n, 10n, 25n),
        xaFinishTail(intail, ctx)
      )
    );
  }
}

/** Emit inline 24-byte nursery bump allocation for `(cons a b)` (or 48-byte `-O2` pair batching) with cold `rt_cons_slow` fallback. */
export function xaCgInlineConsOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const e0 = head(args);
  const e1 = nth(1n, args);
  if ((al_truthy(xaCmodO2P(mod)) &&
    al_truthy(xaO2ConsCallP(e0, ctx, mod)) &&
    al_truthy(xaAtomInP(e1, ctx)))) {
    return xaCgCons2Batch(null, nth(1n, e0), nth(2n, e0), e1, intail, ctx, mod);
  } else if ((al_truthy(xaCmodO2P(mod)) &&
    al_truthy(xaAtomInP(e0, ctx)) &&
    al_truthy(xaO2ConsCallP(e1, ctx, mod)))) {
    return xaCgCons2Batch(true, e0, nth(1n, e1), nth(2n, e1), intail, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e0, e1, ctx, mod);
    const ctx3 = head(pr);
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    return cons(
      ctx3,
      xaEmit(
        xaEmit(tail(lp2), movRr(0n, 12n)),
        addRi(0n, 24n),
        cmpRr(0n, 13n),
        jcc("a", lslow),
        movRi(1n, 6152n),
        movMr(12n, 0n, 1n),
        movMr(12n, 8n, 7n),
        movMr(12n, 16n, 6n),
        leaRm(0n, 12n, 1n),
        addRi(12n, 24n),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([9n, "rt_cons_slow"]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx3)
      )
    );
  }
}

/** Check that every expression in a list is syntactically atomic (`xa-atom-p`). */
export function xaAllAtomsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((xaAtomP(head(xs)) === null)) {
    return null;
  } else {
    return xaAllAtomsP(tail(xs));
  }
}

/** Fill pre-allocated contiguous 24-byte cons cells for an atomic `(list ...)` batch, linking each cell's `cdr` to the next. */
export function xaCgBatchListFill(args: unknown, off: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return mod;
  } else {
    const a0 = head(args);
    const rem = tail(args);
    const m1 = xaEmit(mod, movMr(10n, off, 1n));
    const m2 = xaEmitAtomInto(a0, 0n, ctx, m1);
    const m3 = xaEmit(m2, movMr(10n, (off + 8n), 0n));
    if ((rem === null)) {
      return xaCgBatchListLastAt(off, m3);
    } else {
      const nextoff = (off + 25n);
      return xaEmit(
        m3,
        leaRm(0n, 10n, nextoff),
        movMr(10n, (off + 16n), 0n),
        xaCgBatchListFill(rem, (off + 24n), ctx)
      );
    }
  }
}

/** Terminate the final cons cell of a batched `(list ...)` allocation by storing `nil` (7) in its `cdr` slot. */
export function xaCgBatchListLastAt(off: unknown, mod: unknown): unknown {
  const m1 = xaEmit(mod, movRi(0n, 7n));
  return xaEmit(m1, movMr(10n, (off + 16n), 0n));
}

/** Allocate and initialize an atomic `(list ...)` of up to 6 elements with a single nursery bump check. */
export function xaCgInlineListBatch(args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const totb = (argc * 24n);
  const lp1 = xaCmodLabel(".Ls", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lg", tail(lp1));
  const lgo = head(lp2);
  return cons(
    ctx,
    xaEmit(
      xaEmit(tail(lp2), movRr(10n, 12n)),
      leaRm(0n, 12n, totb),
      cmpRr(0n, 13n),
      jcc("a", lslow),
      movRr(12n, 0n),
      label(lgo),
      xaCmodEmitCold([0n, lslow]),
      xaCmodEmitCold([4n, 7n, totb]),
      xaCmodEmitCold([9n, "rt_alloc"]),
      xaCmodEmitCold([1n, 10n, 0n]),
      xaCmodEmitCold([7n, lgo]),
      movRi(1n, 6152n),
      xaCgBatchListFill(args, 0n, ctx),
      leaRm(0n, 10n, 1n),
      xaFinishTail(intail, ctx)
    )
  );
}

/** Compile `(list ...)` via `nil`, single `cons`, batched 2-6 atomic conses, or spilled reverse `rt_b_cons` loop. */
export function xaCgInlineList(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 7n))));
  } else {
    const argc = xaListLen(args);
    if (al_equal(argc, 1n)) {
      return xaCgInlineConsOver([head(args), null], intail, ctx, mod);
    } else if (((argc <= 6n) && al_truthy(xaAllAtomsInP(args, ctx)))) {
      return xaCgInlineListBatch(args, argc, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const sp = xaCtxAllocSlots(argc, ctx);
      const base = head(sp);
      const ctx1 = tail(sp);
      const ev = xaCgEvalArgsToSlots(args, base, ctx1, mod);
      const ctx2 = xaCtxRestoreCar(saved, ev);
      const __th_1 = xaEmit(tail(ev), movRi(0n, 7n));
      const __th_2 = xaCgListConsLoopFrom(base, (argc - 1n), __th_1);
      const __th_3 = xaFinishTail(intail, ctx2, __th_2);
      return cons(ctx2, __th_3);
    }
  }
}

/** Build a list right-to-left from spilled element slots via repeated `rt_b_cons` calls. */
export function xaCgListConsLoopFrom(base: unknown, idx: unknown, mod: unknown): unknown {
  if ((idx < 0n)) {
    return mod;
  } else {
    const sl = (base + idx);
    return xaEmit(
      mod,
      movRr(6n, 0n),
      movRm(7n, 5n, xaSlotOff(sl)),
      call("rt_b_cons"),
      xaCgListConsLoopFrom(base, (idx - 1n))
    );
  }
}

/** Emit an inline nursery bump allocation and header/length initialization for a boxed vector (tag-5 subtag 104). */
export function xaCgVecAllocBump(totb: unknown, argc: unknown, mod: unknown): unknown {
  const hdr = ((totb * 256n) + 104n);
  const lp1 = xaCmodLabel(".Ls", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lg", tail(lp1));
  const lgo = head(lp2);
  return xaEmit(
    xaEmit(tail(lp2), movRr(10n, 12n)),
    leaRm(0n, 12n, totb),
    cmpRr(0n, 13n),
    jcc("a", lslow),
    movRr(12n, 0n),
    label(lgo),
    xaCmodEmitCold([0n, lslow]),
    xaCmodEmitCold([4n, 7n, totb]),
    xaCmodEmitCold([9n, "rt_alloc"]),
    xaCmodEmitCold([1n, 10n, 0n]),
    xaCmodEmitCold([7n, lgo]),
    movRi(1n, hdr),
    movMr(10n, 0n, 1n),
    movRi(1n, argc),
    movMr(10n, 8n, 1n)
  );
}

/** Populate a freshly bump-allocated vector directly from atomic element expressions. */
export function xaCgVecFillAtoms(args: unknown, off: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      xaEmitAtomInto(head(args), 0n, ctx),
      movMr(10n, off, 0n),
      xaCgVecFillAtoms(tail(args), (off + 8n), ctx)
    );
  }
}

/** Populate a freshly bump-allocated vector from previously spilled element stack slots. */
export function xaCgVecFillSlots(base: unknown, idx: unknown, argc: unknown, off: unknown, mod: unknown): unknown {
  if ((idx >= argc)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      movRm(0n, 5n, xaSlotOff((base + idx))),
      movMr(10n, off, 0n),
      xaCgVecFillSlots(base, (idx + 1n), argc, (off + 8n))
    );
  }
}

/** Compile `(vec ...)` inline with a single nursery bump allocation for up to 12 elements. */
export function xaCgInlineVec(args: unknown, argc: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const totb = (16n + (argc * 8n));
  if ((al_equal(argc, 0n) || al_truthy(xaAllAtomsInP(args, ctx)))) {
    return cons(
      ctx,
      xaEmit(
        mod,
        xaCgVecAllocBump(totb, argc),
        xaCgVecFillAtoms(args, 16n, ctx),
        leaRm(0n, 10n, 5n),
        xaFinishTail(intail, ctx)
      )
    );
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(argc, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const ev = xaCgEvalArgsToSlots(args, base, ctx1, mod);
    const ctx2 = head(ev);
    const m1 = xaCgVecAllocBump(totb, argc, tail(ev));
    const m2 = xaCgVecFillSlots(base, 0n, argc, 16n, m1);
    const ctx3 = xaCtxRestoreSlot(saved, ctx2);
    const m3 = xaEmit(m2, leaRm(0n, 10n, 5n));
    return cons(ctx3, xaFinishTail(intail, ctx3, m3));
  }
}

/** Check whether all field expressions of a raw `f64` struct constructor can be evaluated unboxed into `xmm0..k-1`. */
export function xaRawF64AllUnboxableP(es: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if (al_truthy(xaF64UnboxableP(head(es), ctx, mod, idx))) {
    return xaRawF64AllUnboxableP(tail(es), (idx + 1n), ctx, mod);
  } else {
    return null;
  }
}

/** Evaluate raw `f64` struct field expressions sequentially into `xmm0..k-1` before allocating the struct. */
export function xaCgRawF64EvalXmm(es: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((es === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64Unboxed(head(es), idx, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgRawF64EvalXmm(tail(es), (idx + 1n), ctx1, tail(r1));
  }
}

/** Emit an inline nursery bump allocation for a raw unboxed struct (`sub` 120 for f64, 152 for i64) and store its tag symbol. */
export function xaCgRawStructAlloc(sub: unknown, totb: unknown, tagQ: unknown, mod: unknown): unknown {
  const hdr = ((totb * 256n) + sub);
  const lp1 = xaCmodLabel(".Ls", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lg", tail(lp1));
  const lgo = head(lp2);
  const m1 = xaEmit(tail(lp2), movRr(10n, 12n));
  const m2 = xaEmit(m1, leaRm(0n, 12n, totb));
  const m3 = xaEmit(m2, cmpRr(0n, 13n));
  const m4 = xaEmit(m3, jcc("a", lslow));
  const m5 = xaEmit(m4, movRr(12n, 0n));
  const m6 = xaEmit(m5, label(lgo));
  const m7 = xaCmodEmitCold([0n, lslow], m6);
  const m8 = xaCmodEmitCold([4n, 7n, totb], m7);
  const m9 = xaCmodEmitCold([9n, "rt_alloc"], m8);
  const m10 = xaCmodEmitCold([1n, 10n, 0n], m9);
  const m11 = xaCmodEmitCold([7n, lgo], m10);
  const m12 = xaEmit(m11, movRi(0n, hdr));
  const m13 = xaEmit(m12, movMr(10n, 0n, 0n));
  const qv = (
    (pairp(tagQ) && symbolp(head(tagQ)) && al_equal(String(head(tagQ)), "quote"))
      ? nth(1n, tagQ)
      : tagQ
  );
  const m14 = xaCgQuoteInto(qv, 0n, m13);
  return xaEmit(m14, movMr(10n, 8n, 0n));
}

/** Convenience wrapper allocating a raw all-`f64` struct header (subtag 120) with its struct tag symbol. */
export function xaCgRawF64StructAlloc(totb: unknown, tagQ: unknown, mod: unknown): unknown {
  return xaCgRawStructAlloc(120n, totb, tagQ, mod);
}

/** Store unboxed `xmm0..k-1` values directly into raw `f64` struct payload offsets `[r10+16+8*i]`. */
export function xaCgRawF64StoreXmm(idx: unknown, k: unknown, mod: unknown): unknown {
  if ((idx >= k)) {
    return mod;
  } else {
    const m1 = xaEmit(mod, movsdMx(10n, (16n + (idx * 8n)), idx));
    return xaCgRawF64StoreXmm((idx + 1n), k, m1);
  }
}

/** Type-check and unbox spilled `f64` arguments into raw `f64` struct payload slots when expressions could not stay in XMM. */
export function xaCgRawF64StoreSlots(base: unknown, idx: unknown, k: unknown, mod: unknown): unknown {
  if ((idx >= k)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      movRm(0n, 5n, xaSlotOff((base + idx))),
      leaRm(1n, 0n, -5n),
      testRi(1n, 7n),
      jcc("ne", "rt_err_type"),
      movRm(1n, 0n, -5n),
      andRi(1n, 248n),
      cmpRi(1n, 216n),
      jcc("ne", "rt_err_type"),
      movRm(0n, 0n, 3n),
      movMr(10n, (16n + (idx * 8n)), 0n),
      xaCgRawF64StoreSlots(base, (idx + 1n), k)
    );
  }
}

/** Compile internal `__xa_raw_f64_struct` constructor using direct XMM field evaluation when possible, else spill+unbox. */
export function xaCgRawF64Struct(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const tagQ = head(args);
  const fexprs = tail(args);
  const k = xaListLen(fexprs);
  const totb = (16n + (k * 8n));
  if (((k >= 1n) && (k <= 6n) && al_truthy(xaRawF64AllUnboxableP(fexprs, 0n, ctx, mod)))) {
    const ev = xaCgRawF64EvalXmm(fexprs, 0n, ctx, mod);
    const ctx1 = head(ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgRawF64StructAlloc(totb, tagQ, __th_2);
    const __th_4 = xaCgRawF64StoreXmm(0n, k, __th_3);
    const __th_5 = xaCmodEmit([14n, 0n, 10n, 5n], __th_4);
    const __th_6 = xaFinishTail(intail, ctx1, __th_5);
    return cons(ctx1, __th_6);
  } else if (al_equal(k, 0n)) {
    return cons(
      ctx,
      xaEmit(mod, xaCgRawF64StructAlloc(16n, tagQ), leaRm(0n, 10n, 5n), xaFinishTail(intail, ctx))
    );
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(k, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const ev = xaCgEvalArgsToSlots(fexprs, base, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(saved, ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgRawF64StructAlloc(totb, tagQ, __th_2);
    const __th_4 = xaCgRawF64StoreSlots(base, 0n, k, __th_3);
    const __th_5 = xaCmodEmit([14n, 0n, 10n, 5n], __th_4);
    const __th_6 = xaFinishTail(intail, ctx2, __th_5);
    return cons(ctx2, __th_6);
  }
}

/** Emit a tag-5 + raw-struct subtag and minimum byte-size guard on rax, branching to `lslow` on mismatch. */
export function xaCgEmitRawVecChk(sub: unknown, reqb: unknown, lslow: unknown, mod: unknown): unknown {
  return xaEmit(
    mod,
    leaRm(1n, 0n, -5n),
    testRi(1n, 7n),
    jcc("ne", lslow),
    movRm(1n, 0n, -5n),
    movRr(2n, 1n),
    andRi(1n, 248n),
    cmpRi(1n, sub),
    jcc("ne", lslow),
    shrRi(2n, 8n),
    cmpRi(2n, reqb),
    jcc("b", lslow)
  );
}

/** Emit the cold-path `rt_b_vec_ref` fallback for a raw struct field access when the runtime tag/size check fails. */
export function xaCgEmitRawVecrefCold(idx: unknown, lslow: unknown, ldone: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaCmodEmitCold([0n, lslow], __th_1);
  const __th_3 = xaCmodEmitCold([1n, 7n, 0n], __th_2);
  const __th_4 = xaCmodEmitCold([4n, 6n, (idx * 8n)], __th_3);
  const __th_5 = xaCmodEmitCold([9n, "rt_b_vec_ref"], __th_4);
  return xaCmodEmitCold([7n, ldone], __th_5);
}

/** Emit a guarded raw struct field read (tag symbol at idx 0, or unboxed f64/i64 payload boxed on return) with cold fallback. */
export function xaCgRawCheckedRef(sub: unknown, idx: unknown, intail: unknown, ctx1: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Ls", mod);
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const reqb = (al_equal(idx, 0n) ? 16n : (16n + (idx * 8n)));
  const mc = xaCgEmitRawVecChk(sub, reqb, lslow, tail(lp2));
  if (al_equal(idx, 0n)) {
    return cons(
      ctx1,
      xaEmit(
        mc,
        movRm(0n, 0n, 3n),
        label(ldone),
        xaCgEmitRawVecrefCold(0n, lslow, ldone),
        xaFinishTail(intail, ctx1)
      )
    );
  } else {
    const off = (11n + ((idx - 1n) * 8n));
    if (al_equal(sub, 120n)) {
      return cons(
        ctx1,
        xaEmit(
          mc,
          movsdXm(0n, 0n, off),
          xaCgF64BoxXmm0,
          label(ldone),
          xaCgEmitRawVecrefCold(idx, lslow, ldone),
          xaFinishTail(intail, ctx1)
        )
      );
    } else {
      return cons(
        ctx1,
        xaEmit(
          mc,
          movRm(0n, 0n, off),
          xaCgRawI64BoxRax(ldone),
          xaCgEmitRawVecrefCold(idx, lslow, ldone),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Compile internal `__xa_raw_f64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values. */
export function xaCgRawF64Ref(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const s = head(args);
  const ci = nth(1n, args);
  if (((numberp(ci) === null) || (ci < 1n) || (ci > 6n))) {
    return xaCgFixed2("rt_b_vec_ref", args, intail, ctx, mod);
  } else {
    const vloc = xaVerifiedRawStructParamP(s, 120n, ci, ctx, mod);
    if ((al_bool((vloc === null)) === null)) {
      return xaCgRawVerifiedRef(vloc, 120n, ci, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(s, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return xaCgRawCheckedRef(120n, ci, intail, ctx1, tail(r1));
    }
  }
}

/** Unbox rax into a raw 64-bit integer field via inline fixnum shift or checked bignum conversion. */
export function xaCgRawI64UnboxRax(isfix: unknown, off: unknown, mod: unknown): unknown {
  if (al_truthy(isfix)) {
    const m1 = xaEmit(mod, sarRi(0n, 3n));
    return xaEmit(m1, movMr(10n, off, 0n));
  } else {
    const lp1 = xaCmodLabel(".Li64u", mod);
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Li64s", tail(lp1));
    const lstore = head(lp2);
    return xaEmit(
      xaEmit(tail(lp2), testRi(0n, 7n)),
      jcc("ne", lslow),
      sarRi(0n, 3n),
      label(lstore),
      movMr(10n, off, 0n),
      xaCmodEmitCold([0n, lslow]),
      xaCmodEmitCold([1n, 7n, 0n]),
      xaCmodEmitCold([18n, 10n]),
      xaCmodEmitCold([18n, 10n]),
      xaCmodEmitCold([9n, "rt_val_to_raw_i64"]),
      xaCmodEmitCold([19n, 10n]),
      xaCmodEmitCold([19n, 10n]),
      xaCmodEmitCold([7n, lstore])
    );
  }
}

/** Unbox and store atomic field expressions directly into a freshly allocated raw `i64` struct. */
export function xaCgRawI64StoreAtoms(fexprs: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((fexprs === null)) {
    return mod;
  } else {
    const fk = head(fexprs);
    const off = (16n + (idx * 8n));
    const m1 = (
      (numberp(fk) && al_truthy(xaFixnumFits(fk)))
        ? (() => {
          const ma = xaEmit(mod, movRi(0n, fk));
          return xaEmit(ma, movMr(10n, off, 0n));
        })()
        : (() => {
          const ma = xaEmitAtomInto(fk, 0n, ctx, mod);
          return xaCgRawI64UnboxRax(null, off, ma);
        })()
    );
    return xaCgRawI64StoreAtoms(tail(fexprs), (idx + 1n), ctx, m1);
  }
}

/** Unbox and store spilled field slots into a freshly allocated raw `i64` struct. */
export function xaCgRawI64StoreSlots(fexprs: unknown, base: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((fexprs === null)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      movRm(0n, 5n, xaSlotOff((base + idx))),
      xaCgRawI64UnboxRax(null, (16n + (idx * 8n))),
      xaCgRawI64StoreSlots(tail(fexprs), base, (idx + 1n), ctx)
    );
  }
}

/** Compile internal `__xa_raw_i64_struct` constructor (subtag 152) with fast paths for empty and all-atomic field lists. */
export function xaCgRawI64Struct(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const tagQ = head(args);
  const fexprs = tail(args);
  const k = xaListLen(fexprs);
  const totb = (16n + (k * 8n));
  if (al_equal(k, 0n)) {
    return cons(
      ctx,
      xaEmit(mod, xaCgRawStructAlloc(152n, 16n, tagQ), leaRm(0n, 10n, 5n), xaFinishTail(intail, ctx))
    );
  } else if (al_truthy(xaAllAtomsInP(fexprs, ctx))) {
    return cons(
      ctx,
      xaEmit(
        mod,
        xaCgRawStructAlloc(152n, totb, tagQ),
        xaCgRawI64StoreAtoms(fexprs, 0n, ctx),
        leaRm(0n, 10n, 5n),
        xaFinishTail(intail, ctx)
      )
    );
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(k, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const ev = xaCgEvalArgsToSlots(fexprs, base, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(saved, ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgRawStructAlloc(152n, totb, tagQ, __th_2);
    const __th_4 = xaCgRawI64StoreSlots(fexprs, base, 0n, ctx2, __th_3);
    const __th_5 = xaCmodEmit([14n, 0n, 10n, 5n], __th_4);
    const __th_6 = xaFinishTail(intail, ctx2, __th_5);
    return cons(ctx2, __th_6);
  }
}

/** Tag a raw 64-bit signed integer in rax as a fixnum (`imul rax, 8`) with cold `rt_i64_to_val` fallback on overflow. */
export function xaCgRawI64BoxRax(ldone: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Li64b", mod);
  const lcold = head(lp1);
  return xaEmit(
    xaEmit(tail(lp1), movRr(7n, 0n)),
    imulRri(0n, 0n, 8n),
    jcc("o", lcold),
    label(ldone),
    xaCmodEmitCold([0n, lcold]),
    xaCmodEmitCold([9n, "rt_i64_to_val"]),
    xaCmodEmitCold([7n, ldone])
  );
}

/** Compile internal `__xa_raw_i64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values. */
export function xaCgRawI64Ref(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const s = head(args);
  const ci = nth(1n, args);
  if (((numberp(ci) === null) || (ci < 1n) || (ci > 6n))) {
    return xaCgFixed2("rt_b_vec_ref", args, intail, ctx, mod);
  } else {
    const vloc = xaVerifiedRawStructParamP(s, 152n, ci, ctx, mod);
    if ((al_bool((vloc === null)) === null)) {
      return xaCgRawVerifiedRef(vloc, 152n, ci, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(s, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return xaCgRawCheckedRef(152n, ci, intail, ctx1, tail(r1));
    }
  }
}

/** Compile internal `__xa_plain_vec_p`, matching tag-5 boxed vector subtag 104 only (excluding raw structs 120/152). */
export function xaCgPlainVecP(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(head(args), null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const lp = xaCmodLabel(".Lpv", tail(r1));
  const ldone = head(lp);
  return cons(
    ctx1,
    xaEmit(
      tail(lp),
      movRr(2n, 0n),
      movRi(0n, 7n),
      leaRm(1n, 2n, -5n),
      testRi(1n, 7n),
      jcc("ne", ldone),
      movRm(1n, 2n, -5n),
      andRi(1n, 248n),
      cmpRi(1n, 104n),
      movRrip(1n, "rt_val_t"),
      cmovcc("e", 0n, 1n),
      label(ldone),
      xaFinishTail(intail, ctx1)
    )
  );
}

/**
 * Compile internal `__xa_raw_{f64,i64}_struct_p`, matching tag-5 subtag (`120`/`152`), byte size (`16 + nf*8`),
 * and slot-0 interned struct tag symbol using only `rax`/`rcx`/`rdx`.
 */
export function xaCgRawStructP(sub: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const nf = nth(1n, args);
  const totb = (16n + (nf * 8n));
  const tagQ = nth(2n, args);
  const qv = (
    (pairp(tagQ) && symbolp(head(tagQ)) && al_equal(String(head(tagQ)), "quote"))
      ? nth(1n, tagQ)
      : tagQ
  );
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(head(args), null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const lp = xaCmodLabel(".Lrp", tail(r1));
  const ldone = head(lp);
  const m1 = xaEmit(
    tail(lp),
    movRr(2n, 0n),
    movRi(0n, 7n),
    leaRm(1n, 2n, -5n),
    testRi(1n, 7n),
    jcc("ne", ldone),
    movRm(1n, 2n, -5n),
    andRi(1n, 248n),
    cmpRi(1n, sub),
    jcc("ne", ldone),
    movRm(1n, 2n, -5n),
    shrRi(1n, 8n),
    cmpRi(1n, totb),
    jcc("ne", ldone),
    movRm(1n, 2n, 3n)
  );
  const m2 = xaCgSymLitInto(String(qv), 2n, m1);
  return cons(
    ctx1,
    xaEmit(
      m2,
      cmpRr(1n, 2n),
      movRrip(1n, "rt_val_t"),
      cmovcc("e", 0n, 1n),
      label(ldone),
      xaFinishTail(intail, ctx1)
    )
  );
}

/** Compile `(eq a b)` inline via immediate, register-direct, or single-load compare + `cmovcc` boolean materialization. */
export function xaCgInlineEqOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const e1 = head(args);
  const e2 = nth(1n, args);
  const imm2 = xaSmallEqImm(e2, ctx);
  if ((al_bool((imm2 === null)) === null)) {
    return xaCgInlineEqImm(e1, tail(imm2), intail, ctx, mod);
  } else {
    const imm1 = xaSmallEqImm(e1, ctx);
    if ((al_bool((imm1 === null)) === null)) {
      return xaCgInlineEqImm(e2, tail(imm1), intail, ctx, mod);
    } else {
      const r1 = xaCgRegAtom(e1, ctx);
      const r2 = xaCgRegAtom(e2, ctx);
      if (((!(r1 === null)) && (!(r2 === null)))) {
        return cons(ctx, xaFinishTail(intail, ctx, xaEmitBoolCmov("e", xaEmit(mod, cmpRr(r1, r2)))));
      } else if ((!(r2 === null))) {
        const saved = xaFnctxXfcslot(ctx);
        const res1 = xaCgExpr(e1, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res1);
        return cons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(tail(res1), cmpRr(0n, r2)))));
      } else if (((!(r1 === null)) && al_truthy(xaCgCalleeSavedP(r1)))) {
        const saved = xaFnctxXfcslot(ctx);
        const res2 = xaCgExpr(e2, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res2);
        return cons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(tail(res2), cmpRr(0n, r1)))));
      } else if (al_truthy(xaAtomInP(e2, ctx))) {
        const saved = xaFnctxXfcslot(ctx);
        const res1 = xaCgExpr(e1, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, res1);
        const m1 = xaEmitAtomInto(e2, 1n, ctx1, tail(res1));
        return cons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("e", xaEmit(m1, cmpRr(0n, 1n)))));
      } else {
        const pr = xaCgPairArgs(e1, e2, ctx, mod);
        const m3 = xaEmit(tail(pr), cmpRr(7n, 6n));
        const m4 = xaEmitBoolCmov("e", m3);
        return cons(head(pr), xaFinishTail(intail, head(pr), m4));
      }
    }
  }
}

/** Fast path for `(eq expr imm)` comparing rax against a 32-bit immediate and materializing `t`/`nil`. */
export function xaCgInlineEqImm(expr: unknown, imm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(expr, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const __th_1 = xaEmit(tail(r1), cmpRi(0n, imm));
  const __th_2 = xaEmitBoolCmov("e", __th_1);
  const __th_3 = xaFinishTail(intail, ctx1, __th_2);
  return cons(ctx1, __th_3);
}

/** Reduce `equal` against immediate or symbol literals to `eq`, using structural equality otherwise. */
export function xaCgInlineEqualOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const e1 = head(args);
  const e2 = nth(1n, args);
  if ((al_truthy(xaEqOnlyLitP(e2, ctx)) || al_truthy(xaEqOnlyLitP(e1, ctx)))) {
    return xaCgInlineEqOver(args, intail, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    const ctx1 = head(pr);
    const m1 = xaEmit(tail(pr), call("rt_equal_bool"), cmpRi(0n, 0n));
    return cons(ctx1, xaFinishTail(intail, ctx1, xaEmitBoolCmov("ne", m1)));
  }
}

/** Compile generic numeric comparison (`<`, `>`, `<=`, `>=`, `=`) with inline fixnum fast path and cold `rt_cmp`/`rt_cmp_i` fallback. */
export function xaCgInlineCmp(cc: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const e1 = head(args);
  const e2 = nth(1n, args);
  if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgInlineCmpImm(cc, e1, e2, intail, ctx, mod);
  } else if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgInlineCmpFast(cc, e1, e2, intail, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const lp3 = xaCmodLabel(".Ln", tail(lp2));
    const lnan = head(lp3);
    const m4 = xaEmit(tail(lp3), movRr(0n, 7n));
    const m5 = xaEmit(m4, orRr(0n, 6n));
    const m6 = xaEmit(m5, testRi(0n, 7n));
    const m7 = xaEmit(m6, jcc("ne", lslow));
    const m8 = xaEmit(m7, cmpRr(7n, 6n));
    const m9 = xaEmitBoolCmov(cc, m8);
    const m10 = xaEmit(m9, label(ldone));
    const m11 = xaCmodEmitCold([0n, lslow], m10);
    const m12 = xaCmodEmitCold([9n, xaCmpCallee(cc)], m11);
    const m12a = xaCmodEmitCold([10n, 0n, 2n], m12);
    const m12b = xaCmodEmitCold([5n, "e", lnan], m12a);
    const m13 = xaCmodEmitCold([10n, 0n, 0n], m12b);
    const m14 = xaEmitBoolCmovCold(cc, m13);
    const m15 = xaCmodEmitCold([7n, ldone], m14);
    const m16 = xaCmodEmitCold([0n, lnan], m15);
    const m17 = xaCmodEmitCold([4n, 0n, 7n], m16);
    const m18 = xaCmodEmitCold([7n, ldone], m17);
    return cons(head(pr), xaFinishTail(intail, head(pr), m18));
  }
}

/** Fast path for value-producing numeric comparisons when both operands are statically proven fixnums. */
export function xaCgInlineCmpFast(cc: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(e1, e2, ctx, mod);
  const m1 = xaEmit(tail(pr), cmpRr(7n, 6n));
  const m2 = xaEmitBoolCmov(cc, m1);
  return cons(head(pr), xaFinishTail(intail, head(pr), m2));
}

/** Compile value-producing numeric comparison against a small fixnum immediate with cold `rt_cmp` fallback for non-fixnums. */
export function xaCgInlineCmpImm(cc: unknown, e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgInlineCmpImmFast(cc, e1, k, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const k8 = (k * 8n);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp2), testRi(0n, 7n)),
        jcc("ne", lslow),
        cmpRi(0n, k8),
        xaEmitBoolCmov(cc),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([1n, 7n, 0n]),
        xaCmodEmitCold([4n, 6n, k8]),
        xaCmodEmitCold([9n, "rt_cmp"]),
        xaCmodEmitCold([10n, 0n, 0n]),
        xaEmitBoolCmovCold(cc),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Fast path for value-producing immediate comparison when the operand is statically proven to be a fixnum. */
export function xaCgInlineCmpImmFast(cc: unknown, e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const k8 = (k * 8n);
  const __th_1 = xaEmit(tail(r1), cmpRi(0n, k8));
  const __th_2 = xaEmitBoolCmov(cc, __th_1);
  const __th_3 = xaFinishTail(intail, ctx1, __th_2);
  return cons(ctx1, __th_3);
}

/** Check whether an integer literal's shifted tagged value (`n * 8`) fits in a signed 32-bit x86-64 immediate. */
export function xaSmallFixImmP(expr: unknown): unknown {
  if ((numberp(expr) === null)) {
    return null;
  } else {
    return (al_bool((expr >= -268435456n)) && al_bool((expr <= 268435455n)));
  }
}

/** Compute the bit length of a non-negative integer for magic-multiplier constant-division codegen. */
export function xaBitLenLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBitLenLoop(al_div(n, 2n), (acc + 1n));
  }
}

/** Compute `2^k` by repeated doubling for magic-multiplier constant-division codegen. */
export function xaPow2NLoop(k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaPow2NLoop((k - 1n), (acc * 2n));
  }
}

/** Compile `/` or `mod` via constant folding, power-of-two shift/mask, Granlund-Montgomery magic multiply, or `rt_div2`/`rt_mod2`. */
export function xaCgArithDivmod(ismod: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && numberp(e2) && (!(al_equal(e2, 0n))))) {
    return xaCgFoldDivmod(ismod, e1, e2, intail, ctx, mod);
  } else {
    const p2 = xaPow2Exp(e2);
    if ((al_bool((p2 === null)) === null)) {
      return xaCgDivmodPow2(ismod, e1, e2, p2, intail, ctx, mod);
    } else if ((numberp(e2) && (e2 >= 1n) && (e2 <= 2147483647n))) {
      return xaCgDivmodPosconst(ismod, e1, e2, intail, ctx, mod);
    } else if (al_truthy(ismod)) {
      return xaCgFixed2("rt_mod2", [e1, e2], intail, ctx, mod);
    } else {
      return xaCgFixed2("rt_div2", [e1, e2], intail, ctx, mod);
    }
  }
}

/** Constant-fold integer division or modulo when both operands are numeric literals (divisor non-zero). */
export function xaCgFoldDivmod(ismod: unknown, n1: unknown, n2: unknown, intail: unknown, ctx: unknown, cmod: unknown): unknown {
  if (al_truthy(ismod)) {
    return xaCgFoldConst(al_mod(n1, n2), intail, ctx, cmod);
  } else {
    return xaCgFoldConst(al_div(n1, n2), intail, ctx, cmod);
  }
}

/** Compile division or modulo by a constant power of two with a fixnum fast path and cold `rt_div2`/`rt_mod2` fallback. */
export function xaCgDivmodPow2(ismod: unknown, e1: unknown, d: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgDivmodPow2Fast(ismod, e1, d, k, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m1 = xaEmit(tail(lp2), testRi(0n, 7n));
    const m2 = xaEmit(m1, jcc("ne", lslow));
    const m3 = xaCgDivmodPow2Body(ismod, d, k, m2);
    const m4 = xaEmit(m3, label(ldone));
    const m5 = xaCmodEmitCold([0n, lslow], m4);
    const m6 = xaCmodEmitCold([1n, 7n, 0n], m5);
    const d8 = (d * 8n);
    const m7 = xaCmodEmitCold([4n, 6n, d8], m6);
    if (al_truthy(ismod)) {
      return xaCgDivmodFinishCold("rt_mod2", ldone, intail, ctx1, m7);
    } else {
      return xaCgDivmodFinishCold("rt_div2", ldone, intail, ctx1, m7);
    }
  }
}

/** Fast path for power-of-two division or modulo when the dividend is statically proven to be a fixnum. */
export function xaCgDivmodPow2Fast(ismod: unknown, e1: unknown, d: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m1 = xaCgDivmodPow2Body(ismod, d, k, tail(r1));
  return cons(ctx1, xaFinishTail(intail, ctx1, m1));
}

/** Emit shift/mask instructions for tagged fixnum floor-division or modulo by `2^k`. */
export function xaCgDivmodPow2Body(ismod: unknown, d: unknown, k: unknown, mod: unknown): unknown {
  if ((ismod === null)) {
    return xaCgDivPow2Body(k, mod);
  } else if ((k <= 28n)) {
    return xaCgModPow2Mask(d, mod);
  } else {
    const sh = (61n - k);
    const m1 = xaEmit(mod, shlRi(0n, sh));
    return xaEmit(m1, shrRi(0n, sh));
  }
}

/** Emit tagged fixnum arithmetic right-shift by `k` followed by tag-bit clear (`and rax, -8`) for floor division by `2^k`. */
export function xaCgDivPow2Body(k: unknown, mod: unknown): unknown {
  const m1 = xaEmit(mod, sarRi(0n, k));
  return xaEmit(m1, andRi(0n, -8n));
}

/** Emit single-instruction bitmask (`and rax, (d-1)*8`) for tagged fixnum modulo by a small power of two. */
export function xaCgModPow2Mask(d: unknown, mod: unknown): unknown {
  const dm1 = (d - 1n);
  const mask = (dm1 * 8n);
  return xaEmit(mod, andRi(0n, mask));
}

/** Compile division or modulo by a positive 32-bit constant via magic multiplication with cold fallback for non-fixnums. */
export function xaCgDivmodPosconst(ismod: unknown, e1: unknown, d: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgDivmodPosconstFast(ismod, e1, d, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m1 = xaEmit(tail(lp2), testRi(0n, 7n));
    const m2 = xaEmit(m1, jcc("ne", lslow));
    const m3 = xaCgDivmodPosconstBody(ismod, d, m2);
    const m4 = xaEmit(m3, label(ldone));
    const m5 = xaCmodEmitCold([0n, lslow], m4);
    const m6 = xaCmodEmitCold([1n, 7n, 0n], m5);
    const d8 = (d * 8n);
    const m7 = xaCmodEmitCold([4n, 6n, d8], m6);
    if (al_truthy(ismod)) {
      return xaCgDivmodFinishCold("rt_mod2", ldone, intail, ctx1, m7);
    } else {
      return xaCgDivmodFinishCold("rt_div2", ldone, intail, ctx1, m7);
    }
  }
}

/** Fast path for positive-constant division/modulo when the dividend is statically proven to be a fixnum. */
export function xaCgDivmodPosconstFast(ismod: unknown, e1: unknown, d: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m1 = xaCgDivmodPosconstBody(ismod, d, tail(r1));
  return cons(ctx1, xaFinishTail(intail, ctx1, m1));
}

/** Emit optional post-multiply arithmetic right shift on `rdx` when the magic-division shift count is positive. */
export function xaCgOptSarRdx(sh: unknown, mod: unknown): unknown {
  if ((sh <= 0n)) {
    return mod;
  } else {
    return xaEmit(mod, sarRi(2n, sh));
  }
}

/** Compute the 64-bit magic multiplier and emit `imul` + floor-division/modulo adjustment for a positive constant divisor. */
export function xaCgDivmodPosconstBody(ismod: unknown, d: unknown, mod: unknown): unknown {
  if ((al_equal(d, 1n) && al_truthy(ismod))) {
    return xaEmit(mod, movRi(0n, 0n));
  } else if (al_equal(d, 1n)) {
    return mod;
  } else {
    const dm1 = (d - 1n);
    const bl = xaBitLenLoop(dm1, 0n);
    const sh = (bl - 2n);
    const k64 = (64n + sh);
    const p2 = xaPow2NLoop(k64, 1n);
    const qm = al_div(p2, d);
    const magic = (qm + 1n);
    const m1 = xaEmit(mod, sarRi(0n, 3n));
    const m2 = xaEmit(m1, movRr(8n, 0n));
    const m3 = xaEmit(m2, movRi(1n, magic));
    const m4 = xaEmit(m3, imulR(1n));
    const m5 = xaCgOptSarRdx(sh, m4);
    if (al_truthy(ismod)) {
      return xaCgMagicModTailBy(d, m5);
    } else {
      return xaCgMagicDivTailBy(d, m5);
    }
  }
}

/** Finish magic-multiplier modulo by subtracting `q * d` and adjusting in a cold path if the remainder overshoots `d`. */
export function xaCgMagicModTailBy(d: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Lm", mod);
  const ladj = head(lp1);
  const lp2 = xaCmodLabel(".Lk", tail(lp1));
  const lok = head(lp2);
  return xaEmit(
    xaEmit(tail(lp2), imulRri(0n, 2n, d)),
    subRr(8n, 0n),
    cmpRi(8n, d),
    jcc("ge", ladj),
    label(lok),
    movRr(0n, 8n),
    shlRi(0n, 3n),
    xaCmodEmitCold([0n, ladj]),
    xaCmodEmitCold([12n, 8n, d]),
    xaCmodEmitCold([7n, lok])
  );
}

/** Finish magic-multiplier floor division with a cold-path fixup when the negative dividend remainder reaches `d`. */
export function xaCgMagicDivTailBy(d: unknown, mod: unknown): unknown {
  const lp1 = xaCmodLabel(".Lm", mod);
  const lneg = head(lp1);
  const lp2 = xaCmodLabel(".Lk", tail(lp1));
  const lok = head(lp2);
  return xaEmit(
    xaEmit(tail(lp2), cmpRi(8n, 0n)),
    jcc("l", lneg),
    label(lok),
    movRr(0n, 2n),
    shlRi(0n, 3n),
    xaCmodEmitCold([0n, lneg]),
    xaCmodEmitCold([77n, 0n, 2n, d]),
    xaCmodEmitCold([24n, 8n, 0n]),
    xaCmodEmitCold([10n, 8n, d]),
    xaCmodEmitCold([5n, "l", lok]),
    xaCmodEmitCold([11n, 2n, 1n]),
    xaCmodEmitCold([7n, lok])
  );
}

/** Append the cold slow-path call (`rt_div2` or `rt_mod2`) and jump back to `ldone`. */
export function xaCgDivmodFinishCold(slbl: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const __th_1 = mod;
  const __th_2 = xaCmodEmitCold([9n, slbl], __th_1);
  const __th_3 = xaCmodEmitCold([7n, ldone], __th_2);
  const __th_4 = xaFinishTail(intail, ctx, __th_3);
  return cons(ctx, __th_4);
}

/** Compile unary `(+ x)` / `(* x)` with a runtime fixnum/bignum tag check unless statically proven a fixnum. */
export function xaCgNum1Checked(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(arg, ctx, mod))) {
    return xaCgExpr(arg, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp = xaCmodLabel(".Ln", tail(r1));
    const lok = head(lp);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp), testRi(0n, 7n)),
        jcc("e", lok),
        leaRm(1n, 0n, -6n),
        testRi(1n, 7n),
        jcc("ne", "rt_err_not_num"),
        label(lok),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Compile n-ary `+` (0-arg -> `0`, 1-arg checked identity, 2-arg inline add, >2 left-folded). */
export function xaCgArithAdd(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 0n))));
  } else if ((tail(args) === null)) {
    return xaCgNum1Checked(head(args), intail, ctx, mod);
  } else if ((tail(tail(args)) === null)) {
    return xaCgAdd2(head(args), nth(1n, args), intail, ctx, mod);
  } else {
    const fold = [sym("+"), head(args), nth(1n, args)];
    return xaCgArithAdd(cons(fold, tail(tail(args))), intail, ctx, mod);
  }
}

/** Compile binary `+` via constant folding, small-immediate add, or binary fixnum add with cold `rt_add2` fallback. */
export function xaCgAdd2(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && numberp(e2))) {
    return xaCgFoldConst((e1 + e2), intail, ctx, mod);
  } else if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgAddsubImm(11n, "rt_add2", e1, e2, intail, ctx, mod);
  } else if (al_truthy(xaSmallFixImmP(e1))) {
    return xaCgAddsubImm(11n, "rt_add2", e2, e1, intail, ctx, mod);
  } else {
    return xaCgBinfix(23n, "rt_add2", e1, e2, intail, ctx, mod);
  }
}

/** Emit a constant-folded integer result into rax and apply tail handling. */
export function xaCgFoldConst(val: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const m1 = xaCgInt(val, mod);
  return cons(ctx, xaFinishTail(intail, ctx, m1));
}

/** Compile n-ary `-` (0-arg arity error, 1-arg `rt_neg`, 2-arg inline sub, >2 left-folded). */
export function xaCgArithSub(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, call("rt_err_arity"))));
  } else if ((tail(args) === null)) {
    return xaCgFixed1("rt_neg", args, intail, ctx, mod);
  } else if ((tail(tail(args)) === null)) {
    return xaCgSub2(head(args), nth(1n, args), intail, ctx, mod);
  } else {
    const fold = [sym("-"), head(args), nth(1n, args)];
    return xaCgArithSub(cons(fold, tail(tail(args))), intail, ctx, mod);
  }
}

/** Compile binary `-` via constant folding, small-immediate subtract, or binary fixnum sub with cold `rt_sub2` fallback. */
export function xaCgSub2(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && numberp(e2))) {
    return xaCgFoldConst((e1 - e2), intail, ctx, mod);
  } else if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgAddsubImm(12n, "rt_sub2", e1, e2, intail, ctx, mod);
  } else {
    return xaCgBinfix(24n, "rt_sub2", e1, e2, intail, ctx, mod);
  }
}

/** Compile n-ary `*` (0-arg -> `1`, 1-arg checked identity, 2-arg inline mul, >2 left-folded). */
export function xaCgArithMul(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 8n))));
  } else if ((tail(args) === null)) {
    return xaCgNum1Checked(head(args), intail, ctx, mod);
  } else if ((tail(tail(args)) === null)) {
    return xaCgMul2(head(args), nth(1n, args), intail, ctx, mod);
  } else {
    const fold = [sym("*"), head(args), nth(1n, args)];
    return xaCgArithMul(cons(fold, tail(tail(args))), intail, ctx, mod);
  }
}

/** Check whether an integer literal is within the range usable for inline constant-multiplier codegen. */
export function xaMulConstOkP(expr: unknown): unknown {
  if ((numberp(expr) === null)) {
    return null;
  } else {
    return (al_bool((expr >= -2147483648n)) && al_bool((expr <= 4294967295n)));
  }
}

/** Compile binary `*` via constant folding, constant multiply, or inline tagged `imul` with overflow/tag fallback to `rt_mul2`. */
export function xaCgMul2(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((numberp(e1) && numberp(e2))) {
    return xaCgFoldConst((e1 * e2), intail, ctx, mod);
  } else if (al_truthy(xaMulConstOkP(e2))) {
    return xaCgMulConstOn(e1, e2, intail, ctx, mod);
  } else if (al_truthy(xaMulConstOkP(e1))) {
    return xaCgMulConstOn(e2, e1, intail, ctx, mod);
  } else if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgMul2FastOn(e1, e2, intail, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m4 = xaEmit(tail(lp2), movRr(0n, 7n));
    const m5 = xaEmit(m4, orRr(0n, 6n));
    const m6 = xaEmit(m5, testRi(0n, 7n));
    const m7 = xaEmit(m6, jcc("ne", lslow));
    const m8 = xaEmit(m7, movRr(0n, 7n));
    const m9 = xaEmit(m8, sarRi(0n, 3n));
    const m10 = xaEmit(m9, imulRr(0n, 6n));
    const m11 = xaEmit(m10, jcc("o", lslow));
    const m12 = xaEmit(m11, label(ldone));
    const m13 = xaCmodEmitCold([0n, lslow], m12);
    const m14 = xaCmodEmitCold([9n, "rt_mul2"], m13);
    const m15 = xaCmodEmitCold([7n, ldone], m14);
    return cons(head(pr), xaFinishTail(intail, head(pr), m15));
  }
}

/** Fast path for binary `*` on two proven fixnums: skip tag checks and trap only signed overflow to `rt_mul2`. */
export function xaCgMul2FastOn(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(e1, e2, ctx, mod);
  const lp1 = xaCmodLabel(".Ls", tail(pr));
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const m8 = xaEmit(tail(lp2), movRr(0n, 7n));
  const m9 = xaEmit(m8, sarRi(0n, 3n));
  const m10 = xaEmit(m9, imulRr(0n, 6n));
  const m11 = xaEmit(m10, jcc("o", lslow));
  const m12 = xaEmit(m11, label(ldone));
  const m13 = xaCmodEmitCold([0n, lslow], m12);
  const m14 = xaCmodEmitCold([9n, "rt_mul2"], m13);
  const m15 = xaCmodEmitCold([7n, ldone], m14);
  return cons(head(pr), xaFinishTail(intail, head(pr), m15));
}

/** Compile `*` with one constant factor via inline `imul` and cold `rt_mul2` fallback on non-fixnum or overflow. */
export function xaCgMulConstOn(e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgMulConstFastOn(e1, k, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m1 = xaEmit(tail(lp2), movRr(7n, 0n));
    const m2 = xaEmit(m1, testRi(0n, 7n));
    const m3 = xaEmit(m2, jcc("ne", lslow));
    const m4 = xaCgMulConstBody(k, lslow, m3);
    const m5 = xaEmit(m4, label(ldone));
    const m6 = xaCmodEmitCold([0n, lslow], m5);
    const k8 = (k * 8n);
    const __th_1 = m6;
    const __th_2 = xaCmodEmitCold([4n, 6n, k8], __th_1);
    const __th_3 = xaCmodEmitCold([9n, "rt_mul2"], __th_2);
    const __th_4 = xaCmodEmitCold([7n, ldone], __th_3);
    const __th_5 = xaFinishTail(intail, ctx1, __th_4);
    return cons(ctx1, __th_5);
  }
}

/** Fast path for multiplying a proven fixnum by a constant (handling `0`, `1`, and overflow-checked `imul`). */
export function xaCgMulConstFastOn(e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = tail(r1);
  if (al_equal(k, 1n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else if (al_equal(k, 0n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, movRi(0n, 0n))));
  } else {
    const lp1 = xaCmodLabel(".Ls", m0);
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m1 = xaEmit(tail(lp2), movRr(7n, 0n));
    const m4 = xaCgMulConstBody(k, lslow, m1);
    const m5 = xaEmit(m4, label(ldone));
    const m6 = xaCmodEmitCold([0n, lslow], m5);
    const k8 = (k * 8n);
    const __th_1 = m6;
    const __th_2 = xaCmodEmitCold([4n, 6n, k8], __th_1);
    const __th_3 = xaCmodEmitCold([9n, "rt_mul2"], __th_2);
    const __th_4 = xaCmodEmitCold([7n, ldone], __th_3);
    const __th_5 = xaFinishTail(intail, ctx1, __th_4);
    return cons(ctx1, __th_5);
  }
}

/** Emit the core constant multiply instruction (`mov 0`, no-op for `1`, `imul-rri`, or 64-bit `imul-rr`) with overflow jump. */
export function xaCgMulConstBody(k: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_equal(k, 0n)) {
    return xaEmit(mod, movRi(0n, 0n));
  } else if (al_equal(k, 1n)) {
    return mod;
  } else if (al_truthy(xaI32Fits(k))) {
    const m1 = xaEmit(mod, imulRri(0n, 0n, k));
    return xaEmit(m1, jcc("o", lslow));
  } else {
    return xaEmit(mod, movRi(1n, k), imulRr(0n, 1n), jcc("o", lslow));
  }
}

/** Compile binary `+`/`-` with a small immediate, checking fixnum tag and signed overflow with cold slow-path fallback. */
export function xaCgAddsubImm(op: unknown, slowlbl: unknown, e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
    return xaCgAddsubImmFast(op, slowlbl, e1, k, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const k8 = (k * 8n);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp2), movRr(7n, 0n)),
        testRi(0n, 7n),
        jcc("ne", lslow),
        xaCmodEmit([op, 0n, k8]),
        jcc("o", lslow),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([4n, 6n, k8]),
        xaCmodEmitCold([9n, slowlbl]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Fast path for adding/subtracting a small immediate on a proven fixnum (eliding `+ 0` and tag check, keeping overflow check). */
export function xaCgAddsubImmFast(op: unknown, slowlbl: unknown, e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(e1, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = tail(r1);
  if (al_equal(k, 0n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else {
    const lp1 = xaCmodLabel(".Ls", m0);
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const k8 = (k * 8n);
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(lp2), movRr(7n, 0n)),
        xaCmodEmit([op, 0n, k8]),
        jcc("o", lslow),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([4n, 6n, k8]),
        xaCmodEmitCold([9n, slowlbl]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Compile binary fixnum add/sub checking both tags and signed overflow with cold fallback to `rt_add2`/`rt_sub2`. */
export function xaCgBinfix(op: unknown, slowlbl: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_truthy(xaExprFixnumP(e1, ctx, mod)) && al_truthy(xaExprFixnumP(e2, ctx, mod)))) {
    return xaCgBinfixFast(op, slowlbl, e1, e2, intail, ctx, mod);
  } else {
    const pr = xaCgPairArgs(e1, e2, ctx, mod);
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m4 = xaEmit(tail(lp2), movRr(0n, 7n));
    const m5 = xaEmit(m4, orRr(0n, 6n));
    const m6 = xaEmit(m5, testRi(0n, 7n));
    const m7 = xaEmit(m6, jcc("ne", lslow));
    const m8 = xaEmit(m7, movRr(0n, 7n));
    const m9 = xaCmodEmit([op, 0n, 6n], m8);
    const m10 = xaEmit(m9, jcc("o", lslow));
    const m11 = xaEmit(m10, label(ldone));
    const m12 = xaCmodEmitCold([0n, lslow], m11);
    const m13 = xaCmodEmitCold([9n, slowlbl], m12);
    const m14 = xaCmodEmitCold([7n, ldone], m13);
    return cons(head(pr), xaFinishTail(intail, head(pr), m14));
  }
}

/** Fast path for binary add/sub on two proven fixnums, checking only signed overflow. */
export function xaCgBinfixFast(op: unknown, slowlbl: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaCgPairArgs(e1, e2, ctx, mod);
  const lp1 = xaCmodLabel(".Ls", tail(pr));
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Ld", tail(lp1));
  const ldone = head(lp2);
  const m8 = xaEmit(tail(lp2), movRr(0n, 7n));
  const m9 = xaCmodEmit([op, 0n, 6n], m8);
  const m10 = xaEmit(m9, jcc("o", lslow));
  const m11 = xaEmit(m10, label(ldone));
  const m12 = xaCmodEmitCold([0n, lslow], m11);
  const m13 = xaCmodEmitCold([9n, slowlbl], m12);
  const m14 = xaCmodEmitCold([7n, ldone], m13);
  return cons(head(pr), xaFinishTail(intail, head(pr), m14));
}

/** Map extra multi-value return indices 4..7 to their thread-local GC-rooted spill offsets in `gs:[232..256]`. */
export function xaMvRootOff(idx: unknown): unknown {
  if (al_equal(idx, 4n)) {
    return 232n;
  } else if (al_equal(idx, 5n)) {
    return 240n;
  } else if (al_equal(idx, 6n)) {
    return 248n;
  } else if (al_equal(idx, 7n)) {
    return 256n;
  } else {
    throw new Error("values: more than 8 return values not supported");
  }
}

/** Finalize `(values ...)` according to caller position (scalar drop, tail return, mv-let direct, or normal single-value). */
export function xaCgValuesFinish(nv: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(intail, true) && al_truthy(xaCgScalarReturnP(ctx, mod)))) {
    return cons(ctx, xaFinishTail(true, ctx, mod));
  } else if (al_equal(intail, true)) {
    return xaCgValuesFinishTail(nv, ctx, mod);
  } else if (al_equal(intail, 2n)) {
    return xaCgValuesFinishMv(nv, ctx, mod);
  } else {
    return cons(ctx, mod);
  }
}

/** Publish the multi-value frame marker (`gs:[224] = rsp`) and count (`gs:[216] = nv`) for an enclosing `mv-let`. */
export function xaCgValuesFinishMv(nv: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, movGsr(224n, 4n), movRi(9n, nv), movGsr(216n, 9n)));
}

/** Tear down a non-leaf frame and stamp `gs:[224]` with the caller's post-`ret` `rsp` so `mv-let` recognizes the multi-value return. */
export function xaCgValuesFinishTail(nv: unknown, ctx: unknown, mod: unknown): unknown {
  const rg = xaCmodRetguard(mod);
  const mg = ((rg === null) ? mod : xaCgEmitTypeGuard(rg, 0n, 11n, 10n, null, mod));
  if (al_truthy(xaFnctxXfcleaf(ctx))) {
    return xaCgValuesFinishLeaf(nv, ctx, mg);
  } else {
    return cons(
      ctx,
      xaEmit(
        mg,
        xaEmitProfExitIn(ctx),
        movRm(15n, 5n, -32n),
        movRm(14n, 5n, -24n),
        movRm(3n, 5n, -16n),
        movRr(4n, 5n),
        pop(5n),
        leaRm(9n, 4n, 8n),
        movGsr(224n, 9n),
        movRi(9n, nv),
        movGsr(216n, 9n),
        ret()
      )
    );
  }
}

/** Publish multi-value metadata for a leaf function returning directly via `ret`. */
export function xaCgValuesFinishLeaf(nv: unknown, ctx: unknown, mod: unknown): unknown {
  return cons(ctx, xaEmit(mod, leaRm(9n, 4n, 8n), movGsr(224n, 9n), movRi(9n, nv), movGsr(216n, 9n), ret()));
}

/** Load spilled `(values ...)` results into return registers (`rax`, `rdx`, `rcx`, `r8`) and extra TLS slots (indices 4..7). */
export function xaCgValuesLoadRegsFrom(base: unknown, nv: unknown, idx: unknown, mod: unknown): unknown {
  if ((idx >= nv)) {
    return mod;
  } else {
    const sl = (base + idx);
    const off = xaSlotOff(sl);
    if (al_equal(idx, 0n)) {
      return xaCgValuesLoadRegsFrom(base, nv, 1n, xaEmit(mod, movRm(0n, 5n, off)));
    } else if (al_equal(idx, 1n)) {
      return xaCgValuesLoadRegsFrom(base, nv, 2n, xaEmit(mod, movRm(2n, 5n, off)));
    } else if (al_equal(idx, 2n)) {
      return xaCgValuesLoadRegsFrom(base, nv, 3n, xaEmit(mod, movRm(1n, 5n, off)));
    } else if (al_equal(idx, 3n)) {
      return xaCgValuesLoadRegsFrom(base, nv, 4n, xaEmit(mod, movRm(8n, 5n, off)));
    } else if ((idx <= 7n)) {
      return xaCgValuesLoadExtraFrom(base, off, nv, idx, mod);
    } else {
      throw new Error("values: more than 8 return values not supported");
    }
  }
}

/** Store a 5th-8th multi-value result from its stack spill slot into its TLS GC-rooted slot. */
export function xaCgValuesLoadExtraFrom(base: unknown, off: unknown, nv: unknown, idx: unknown, mod: unknown): unknown {
  return xaEmit(
    mod,
    movRm(11n, 5n, off),
    movGsr(xaMvRootOff(idx), 11n),
    xaCgValuesLoadRegsFrom(base, nv, (idx + 1n))
  );
}

/** Compile `(values e0 ...)` supporting 0-8 return values with fast paths for 0, 1, and 2-with-atomic-second arguments. */
export function xaCgValues(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const nv = xaListLen(args);
  if ((nv > 8n)) {
    throw new Error("values: more than 8 return values not supported");
  } else if (al_equal(nv, 0n)) {
    return xaCgValuesFinish(0n, intail, ctx, xaEmit(mod, movRi(0n, 7n)));
  } else if (al_equal(nv, 1n)) {
    return xaCgValues1(head(args), intail, ctx, mod);
  } else if ((al_equal(nv, 2n) && al_truthy(xaAtomInP(nth(1n, args), ctx)))) {
    return xaCgValues2Atom(head(args), nth(1n, args), intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(nv, ctx);
    const base = head(sp);
    const ctx1 = tail(sp);
    const ev = xaCgEvalArgsToSlots(args, base, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(saved, ev);
    const m1 = xaCgValuesLoadRegsFrom(base, nv, 0n, tail(ev));
    return xaCgValuesFinish(nv, intail, ctx2, m1);
  }
}

/** Fast path for 2-value `(values e0 a1)` when `a1` is atomic, loading `a1` directly into `rdx` without spilling. */
export function xaCgValues2Atom(e0: unknown, a1: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaCgExpr(e0, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rr);
  const m1 = xaEmitAtomInto(a1, 2n, ctx1, tail(rr));
  return xaCgValuesFinish(2n, intail, ctx1, m1);
}

/** Fast path for 1-value `(values e0)` avoiding stack spill slots. */
export function xaCgValues1(arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rr = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rr);
  return xaCgValuesFinish(1n, intail, ctx1, tail(rr));
}

/** Map secondary multi-value indices 1..3 to their ABI return registers (`rdx`, `rcx`, `r8`). */
export function xaCgMvletValReg(idx: unknown): unknown {
  if (al_equal(idx, 1n)) {
    return 2n;
  } else if (al_equal(idx, 2n)) {
    return 1n;
  } else {
    return 8n;
  }
}

/** Load the `idx`-th multi-value result into `dst`, defaulting missing values (when `r10 < idx + 1`) to `nil` (7). */
export function xaCgMvletLoadInto(idx: unknown, dst: unknown, mod: unknown): unknown {
  if (al_equal(idx, 0n)) {
    return xaEmit(mod, movRr(dst, 0n));
  } else if ((idx <= 3n)) {
    const src = xaCgMvletValReg(idx);
    const need = (idx + 1n);
    return xaEmit(mod, movRi(dst, 7n), cmpRi(10n, need), cmovcc("ge", dst, src));
  } else if ((idx <= 7n)) {
    const lp = xaCmodLabel(".Lmvs", mod);
    const lskip = head(lp);
    const m0 = xaEmit(tail(lp), movRi(dst, 7n));
    const need = (idx + 1n);
    return xaEmit(m0, cmpRi(10n, need), jcc("l", lskip), movRgs(dst, xaMvRootOff(idx)), label(lskip));
  } else {
    return xaEmit(mod, movRi(dst, 7n));
  }
}

/** Store one dynamic multi-value result into its target local stack slot, defaulting missing values to `nil`. */
export function xaCgMvletStoreOne(idx: unknown, sl: unknown, mod: unknown): unknown {
  const off = xaSlotOff(sl);
  if (al_equal(idx, 0n)) {
    return xaEmit(mod, movMr(5n, off, 0n));
  } else {
    const m1 = xaCgMvletLoadInto(idx, 11n, mod);
    return xaEmit(m1, movMr(5n, off, 11n));
  }
}

/** Return the ABI register (`rax`/`rdx`/`rcx`/`r8`) holding result `idx` for exact-arity `-O2` `mv-let`. */
export function xaCgMvletExactSrc(idx: unknown): unknown {
  if (al_equal(idx, 0n)) {
    return 0n;
  } else {
    return xaCgMvletValReg(idx);
  }
}

/** Store an `mv-let` result into a stack slot either directly (exact-arity fast path) or with runtime count checking. */
export function xaCgMvletEmitSlot(exactp: unknown, idx: unknown, sl: unknown, mod: unknown): unknown {
  if (al_truthy(exactp)) {
    return xaEmit(mod, movMr(5n, xaSlotOff(sl), xaCgMvletExactSrc(idx)));
  } else {
    return xaCgMvletStoreOne(idx, sl, mod);
  }
}

/** Move an `mv-let` result into a callee-saved register either directly (exact-arity fast path) or with runtime count checking. */
export function xaCgMvletEmitReg(exactp: unknown, idx: unknown, reg: unknown, mod: unknown): unknown {
  if (al_truthy(exactp)) {
    const src = xaCgMvletExactSrc(idx);
    if (al_equal(reg, src)) {
      return mod;
    } else {
      return xaEmit(mod, movRr(reg, src));
    }
  } else {
    return xaCgMvletLoadInto(idx, reg, mod);
  }
}

/** Assign `mv-let` bound variables to free callee-saved registers or stack slots and emit moves from the MV return locations. */
export function xaCgMvletStoreLoop(exactp: unknown, vars: unknown, idx: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return [reverse(acc), ctx, mod];
  } else {
    const vname = String(head(vars));
    const fregs = xaFnctxXfcfreeregs(ctx);
    const isbox = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcboxed(ctx)) === null)) === null));
    const ismut = al_bool((al_bool((xaAvlGet(vname, xaFnctxXfcmut(ctx)) === null)) === null));
    if (((al_bool((fregs === null)) === null) && (isbox === null) && (ismut === null))) {
      return xaCgMvletStoreReg(exactp, vname, idx, head(fregs), tail(fregs), tail(vars), ctx, mod, acc);
    } else {
      const sp = xaCtxAllocSlot(ctx);
      const sl = head(sp);
      const ctx1 = tail(sp);
      const m1 = xaCgMvletEmitSlot(exactp, idx, sl, mod);
      const loc = [1n, sl, 0n];
      const ent = [vname, loc, 0n];
      return xaCgMvletStoreLoop(exactp, tail(vars), (idx + 1n), ctx1, m1, cons(ent, acc));
    }
  }
}

/** Store one `mv-let` variable into a free callee-saved register and continue processing remaining bindings. */
export function xaCgMvletStoreReg(exactp: unknown, vname: unknown, idx: unknown, reg: unknown, remregs: unknown, remvars: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  const m1 = xaCgMvletEmitReg(exactp, idx, reg, mod);
  const ctx1 = xaFnctxUpd(ctx, _freeregs, remregs);
  const loc = [0n, reg, 0n];
  const ent = [vname, loc, 0n];
  return xaCgMvletStoreLoop(exactp, remvars, (idx + 1n), ctx1, m1, cons(ent, acc));
}

/** Bind stored `mv-let` variables (invalidating shadowed FBIP uniqueness), compile the body, and restore outer scope. */
export function xaCgMvletFinish(exactp: unknown, vars: unknown, body: unknown, intail: unknown, savedenv: unknown, savedslot: unknown, savedregs: unknown, savedfix: unknown, ctx1: unknown, m1: unknown): unknown {
  const st = xaCgMvletStoreLoop(exactp, vars, 0n, ctx1, m1, null);
  const pairs = head(st);
  const ctx2 = nth(1n, st);
  const m2 = nth(2n, st);
  const ctx2u = xaCtxWithFix(ctx2, xaUqShadowFixVars(vars, xaFnctxXfcfix(ctx2)));
  const bd = xaCgLetBind(pairs, ctx2u, m2);
  const ctx3 = head(bd);
  const m3 = tail(bd);
  const rb = xaCgSeq(body, intail, ctx3, m3);
  const ctx4 = (() => {
    const __rec = head(rb);
    return xaFnctxUpd(__rec, _env, savedenv, _slot, savedslot, _freeregs, savedregs, _fix, savedfix);
  })();
  return cons(ctx4, tail(rb));
}

/** Fast `-O2` `mv-let` path when the producer is statically proven to return the exact arity (1..4), skipping TLS MV protocol. */
export function xaCgMvletExact(vars: unknown, prod: unknown, body: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const savedenv = xaFnctxXfcenv(ctx);
  const savedslot = xaFnctxXfcslot(ctx);
  const savedregs = xaFnctxXfcfreeregs(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const rp = xaCgExpr(prod, 3n, ctx, mod);
  const ctx1 = xaCtxRestoreCar(savedslot, rp);
  return xaCgMvletFinish(true, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1, tail(rp));
}

/** General `mv-let` path using thread-local `gs:[224]`/`gs:[216]` frame-matched count validation and clearing `gs:[224]` after capture. */
export function xaCgMvletTls(vars: unknown, prod: unknown, body: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const savedenv = xaFnctxXfcenv(ctx);
  const savedslot = xaFnctxXfcslot(ctx);
  const savedregs = xaFnctxXfcfreeregs(ctx);
  const savedfix = xaFnctxXfcfix(ctx);
  const m0 = xaClearMvIf2(2n, mod);
  const rp = xaCgExpr(prod, 2n, ctx, m0);
  const ctx1 = xaCtxRestoreCar(savedslot, rp);
  const m1 = tail(rp);
  const lp = xaCmodLabel(".Lmvc", m1);
  const lsng = head(lp);
  return xaEmit(
    xaEmit(tail(lp), movRi(10n, 1n)),
    movRgs(9n, 224n),
    cmpRr(9n, 4n),
    jcc("ne", lsng),
    movRgs(10n, 216n),
    label(lsng),
    movRi(9n, 0n),
    movGsr(224n, 9n),
    xaCgMvletFinish(null, vars, body, intail, savedenv, savedslot, savedregs, savedfix, ctx1)
  );
}

/** Compile `(mv-let (vars...) producer body...)`, selecting the register-only exact path at `-O2` or the general TLS protocol. */
export function xaCgMvlet(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vars = head(args);
  const prod = nth(1n, args);
  const body = tail(tail(args));
  const nv = xaListLen(vars);
  if ((al_truthy(xaCmodO2P(mod)) &&
    (xaCmodTraceFn(mod) === null) &&
    (nv >= 1n) &&
    (nv <= 4n) &&
    al_truthy(xaO2ExactMvP(prod, nv, mod, xaFnctxXfcenv(ctx))))) {
    return xaCgMvletExact(vars, prod, body, intail, ctx, mod);
  } else {
    return xaCgMvletTls(vars, prod, body, intail, ctx, mod);
  }
}

/** Normalize a `case` clause head (single datum or list of datums) into a flat list of match keys. */
export function xaCaseNormDatums(hd: unknown): unknown {
  if ((hd === null)) {
    return null;
  } else if (pairp(hd)) {
    return hd;
  } else {
    return [hd];
  }
}

/** Track distinct fixnum keys, min/max bounds, and arm mapping while checking whether a `case` qualifies for a dense jump table. */
export function xaCaseDenseAddKeys(ks: unknown, arm: unknown, state: unknown): unknown {
  if ((ks === null)) {
    return state;
  } else if ((head(state) === null)) {
    return state;
  } else {
    const k = head(ks);
    if ((numberp(k) === null)) {
      return [null, 0n, 0n, 0n, null];
    } else if ((xaFixnumFits(k) === null)) {
      return [null, 0n, 0n, 0n, null];
    } else {
      const cnt = nth(1n, state);
      const mink = nth(2n, state);
      const maxk = nth(3n, state);
      const kmap = nth(4n, state);
      const kstr = String(k);
      if (al_truthy(xaSbHasP(kstr, kmap))) {
        return xaCaseDenseAddKeys(tail(ks), arm, state);
      } else {
        const nkmap = xaSbPut(kstr, arm, kmap);
        if (al_equal(cnt, 0n)) {
          return xaCaseDenseAddKeys(tail(ks), arm, [true, 1n, k, k, nkmap]);
        } else {
          const nmin = mink;
          if ((k < mink)) {
            return xaCaseDenseAddKeys(tail(ks), arm, [true, (cnt + 1n), k, maxk, nkmap]);
          } else if ((k > maxk)) {
            return xaCaseDenseAddKeys(tail(ks), arm, [true, (cnt + 1n), mink, k, nkmap]);
          } else {
            return xaCaseDenseAddKeys(tail(ks), arm, [true, (cnt + 1n), nmin, maxk, nkmap]);
          }
        }
      }
    }
  }
}

/** Scan `case` clauses to collect integer jump-table metadata, arm bodies, and any trailing default clause. */
export function xaCaseScanDense(cls: unknown, arm: unknown, state: unknown, arms: unknown, defbody: unknown): unknown {
  if ((cls === null)) {
    return [state, reverse(arms), defbody];
  } else {
    const cl = head(cls);
    const hd = head(cl);
    const body = tail(cl);
    if (al_truthy(xaCaseIsDefHeadP(hd))) {
      return [state, reverse(arms), cons(true, body)];
    } else {
      const ks = xaCaseNormDatums(hd);
      const nstate = xaCaseDenseAddKeys(ks, arm, state);
      return xaCaseScanDense(tail(cls), (arm + 1n), nstate, cons(cons(arm, body), arms), defbody);
    }
  }
}

/** Emit the `.data` pointer table for a dense integer `case` jump table, filling gaps with the default label. */
export function xaCaseEmitJtblData(tid: unknown, cur: unknown, lim: unknown, kmap: unknown, dlbl: unknown, mod: unknown): unknown {
  if ((cur >= lim)) {
    return mod;
  } else {
    const arm = xaSbGetVal(String(cur), kmap);
    if ((arm === null)) {
      return xaCaseEmitJtblData(tid, (cur + 1n), lim, kmap, dlbl, xaCmodEmitData([47n, dlbl], mod));
    } else {
      const albl = xaCat3(xaObjSym(".Lcta_", tid, mod), "_", String(arm));
      return xaCaseEmitJtblData(tid, (cur + 1n), lim, kmap, dlbl, xaCmodEmitData([47n, albl], mod));
    }
  }
}

/** Emit labeled arm bodies for a jump-table `case` (used by both dense integer and perfect-hash symbol jump tables). */
export function xaCaseEmitArms(arms: unknown, tid: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((arms === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const ent = head(arms);
    const arm = head(ent);
    const body = tail(ent);
    const albl = xaCat3(xaObjSym(".Lcta_", tid, mod), "_", String(arm));
    const m1 = xaEmit(mod, label(albl));
    const rb = xaCgSeq(body, intail, ctx, m1);
    const ctx1 = xaCtxRestoreCar(saved, rb);
    const m2 = xaCgCondJmpdone(intail, ldone, tail(rb));
    return xaCaseEmitArms(tail(arms), tid, ldone, intail, ctx1, m2);
  }
}

/** Subtract the minimum key from the untagged discriminant in rax to zero-base the dense jump-table index. */
export function xaCgCaseSubMin(mink: unknown, mod: unknown): unknown {
  if (al_equal(mink, 0n)) {
    return mod;
  } else if (al_truthy(xaI32Fits(mink))) {
    return xaEmit(mod, subRi(0n, mink));
  } else {
    const m1 = xaEmit(mod, movRi(1n, mink));
    return xaEmit(m1, subRr(0n, 1n));
  }
}

/** Compile a dense integer `case` (`cnt >= 4`, `span <= 256`) into an O(1) bounds-checked indirect jump table. */
export function xaCgCaseJtbl(keye: unknown, mink: unknown, span: unknown, kmap: unknown, arms: unknown, defbody: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const idp = xaCmodNextId(mod);
  const tid = head(idp);
  const m0 = tail(idp);
  const tlbl = xaObjSym(".Lctbl_", tid, m0);
  const dlbl = xaObjSym(".Lctd_", tid, m0);
  const ldp = xaCmodLabel(".Lce", m0);
  const ldone = head(ldp);
  const m1 = tail(ldp);
  const rk = xaCgExpr(keye, null, ctx, m1);
  const ctx1 = xaCtxRestoreCar(saved, rk);
  const m2 = xaEmit(tail(rk), testRi(0n, 7n));
  const m3 = xaEmit(m2, jcc("ne", dlbl));
  const m4 = xaEmit(m3, sarRi(0n, 3n));
  const m5 = xaCgCaseSubMin(mink, m4);
  const m6 = xaEmit(m5, cmpRi(0n, span));
  const m7 = xaEmit(m6, jcc("ae", dlbl));
  const m8 = xaEmit(m7, leaRip(1n, tlbl));
  const m9 = xaEmit(m8, movRx64(2n, 1n, 0n));
  const m10 = xaEmit(m9, jmpR(2n));
  const m11 = xaCmodEmitData([50n], m10);
  const m12 = xaCmodEmitData([0n, tlbl], m11);
  const lim = (mink + span);
  const m13 = xaCaseEmitJtblData(tid, mink, lim, kmap, dlbl, m12);
  const ra = xaCaseEmitArms(arms, tid, ldone, intail, ctx1, m13);
  const ctx2 = xaCtxRestoreCar(saved, ra);
  const m14 = xaEmit(tail(ra), label(dlbl));
  const rd = xaCgCaseDefBody(defbody, intail, ctx2, m14);
  const ctx3 = xaCtxRestoreCar(saved, rd);
  if (al_equal(intail, true)) {
    return cons(ctx3, tail(rd));
  } else {
    const m15 = xaEmit(tail(rd), label(ldone));
    return cons(ctx3, m15);
  }
}

/** Emit the default arm of a jump-table `case`, returning `nil` (7) when no default clause is present. */
export function xaCgCaseDefBody(defbody: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((defbody === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 7n))));
  } else {
    return xaCgSeq(tail(defbody), intail, ctx, mod);
  }
}

/** Emit a match test for one datum in a sequential `case` chain (immediate, fixnum, symbol pointer eq, or `rt_equal_bool`). */
export function xaCgCaseCmpOne(datum: unknown, koff: unknown, lhit: unknown, ctx: unknown, mod: unknown): unknown {
  if ((datum === null)) {
    return xaCgCaseCmpImm(7n, koff, lhit, mod);
  } else if ((numberp(datum) && al_truthy(xaSmallFixImmP(datum)))) {
    return xaCgCaseCmpImm((datum * 8n), koff, lhit, mod);
  } else if ((numberp(datum) && al_truthy(xaFixnumFits(datum)))) {
    return xaCgCaseCmpEqreg(xaCgIntInto(datum, 6n, mod), koff, lhit);
  } else if (symbolp(datum)) {
    return xaCgCaseCmpEqreg(xaCgSymLitInto(String(datum), 6n, mod), koff, lhit);
  } else {
    return xaEmit(
      mod,
      xaCgQuoteInto(datum, 6n),
      movRm(7n, 5n, koff),
      cmpRr(7n, 6n),
      jcc("e", lhit),
      call("rt_equal_bool"),
      cmpRi(0n, 0n),
      jcc("ne", lhit)
    );
  }
}

/** Emit a stack-slot load and immediate comparison jumping to `lhit` on match. */
export function xaCgCaseCmpImm(imm: unknown, koff: unknown, lhit: unknown, mod: unknown): unknown {
  return xaEmit(mod, movRm(0n, 5n, koff), cmpRi(0n, imm), jcc("e", lhit));
}

/** Emit a stack-slot load and register `eq` comparison against `rsi` jumping to `lhit` on match. */
export function xaCgCaseCmpEqreg(mod: unknown, koff: unknown, lhit: unknown): unknown {
  return xaEmit(mod, movRm(7n, 5n, koff), cmpRr(7n, 6n), jcc("e", lhit));
}

/** Emit sequential match tests for all datums belonging to one `case` clause. */
export function xaCgCaseCmpList(ks: unknown, koff: unknown, lhit: unknown, ctx: unknown, mod: unknown): unknown {
  if ((ks === null)) {
    return mod;
  } else {
    const m1 = xaCgCaseCmpOne(head(ks), koff, lhit, ctx, mod);
    return xaCgCaseCmpList(tail(ks), koff, lhit, ctx, m1);
  }
}

/** Compile fallback `case` clauses as a sequential test-and-branch chain against the spilled discriminant slot. */
export function xaCgCaseChainLoop(cls: unknown, koff: unknown, ldone: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, xaFinishTail(intail, ctx, xaEmit(mod, movRi(0n, 7n))));
  } else {
    const cl = head(cls);
    const hd = head(cl);
    const body = tail(cl);
    if (al_truthy(xaCaseIsDefHeadP(hd))) {
      return xaCgSeq(body, intail, ctx, mod);
    } else {
      const ks = xaCaseNormDatums(hd);
      const lp1 = xaCmodLabel(".Lch", mod);
      const lhit = head(lp1);
      const lp2 = xaCmodLabel(".Lcn", tail(lp1));
      const lnxt = head(lp2);
      const m1 = xaCgCaseCmpList(ks, koff, lhit, ctx, tail(lp2));
      const m2 = xaEmit(m1, jmp(lnxt));
      const m3 = xaEmit(m2, label(lhit));
      const saved = xaFnctxXfcslot(ctx);
      const rb = xaCgSeq(body, intail, ctx, m3);
      const ctx1 = xaCtxRestoreCar(saved, rb);
      return xaEmit(
        tail(rb),
        xaCgCondJmpdone(intail, ldone),
        label(lnxt),
        xaCgCaseChainLoop(tail(cls), koff, ldone, intail, ctx1)
      );
    }
  }
}

/** Validate distinct non-empty symbol keys (< 256 bytes) and track min/max name lengths for perfect-hash symbol `case` dispatch. */
export function xaSymcaseAddKeys(ks: unknown, arm: unknown, state: unknown): unknown {
  if ((ks === null)) {
    return state;
  } else if ((head(state) === null)) {
    return state;
  } else {
    const k = head(ks);
    if ((symbolp(k) === null)) {
      return [null, 0n, 0n, 0n, null, null];
    } else {
      const low = stringDowncase(String(k));
      const slen = al_len(low);
      if (((slen < 1n) || (slen >= 256n))) {
        return [null, 0n, 0n, 0n, null, null];
      } else {
        const cnt = nth(1n, state);
        const minlen = nth(2n, state);
        const maxlen = nth(3n, state);
        const kmap = nth(4n, state);
        const syms = nth(5n, state);
        if (al_truthy(xaSbHasP(low, kmap))) {
          return [null, 0n, 0n, 0n, null, null];
        } else {
          const nkmap = xaSbPut(low, arm, kmap);
          const nsyms = cons(cons(low, arm), syms);
          if (al_equal(cnt, 0n)) {
            return xaSymcaseAddKeys(tail(ks), arm, [true, 1n, slen, slen, nkmap, nsyms]);
          } else {
            const nmin = ((slen < minlen) ? slen : minlen);
            const nmax = ((slen > maxlen) ? slen : maxlen);
            return xaSymcaseAddKeys(tail(ks), arm, [true, (cnt + 1n), nmin, nmax, nkmap, nsyms]);
          }
        }
      }
    }
  }
}

/** Scan `case` clauses to verify all non-default arms are distinct symbols eligible for O(1) perfect-hash dispatch. */
export function xaCaseScanSym(cls: unknown, arm: unknown, state: unknown, arms: unknown, defbody: unknown): unknown {
  if ((cls === null)) {
    return [state, reverse(arms), defbody];
  } else if ((head(state) === null)) {
    return [state, reverse(arms), defbody];
  } else {
    const cl = head(cls);
    const hd = head(cl);
    const body = tail(cl);
    if (al_truthy(xaCaseIsDefHeadP(hd))) {
      return [state, reverse(arms), cons(true, body)];
    } else if ((hd === null)) {
      return [[null, 0n, 0n, 0n, null, null], reverse(arms), defbody];
    } else {
      const ks = xaCaseNormDatums(hd);
      const nstate = xaSymcaseAddKeys(ks, arm, state);
      return xaCaseScanSym(tail(cls), (arm + 1n), nstate, cons(cons(arm, body), arms), defbody);
    }
  }
}

/**
 * Sample a discriminating byte from a symbol name at index `sel` (`>=0` fixed offset, `-1` last byte, `-2` middle byte,
 * `-3` second-to-last byte or `0` for 1-byte names, `<= -100` clamped offset `k = -100 - sel`: byte `min(k, len-1)`).
 */
export function xaSymcaseByteAt(s: unknown, sel: unknown): unknown {
  if ((sel >= 0n)) {
    return al_at(s, sel);
  } else if (al_equal(sel, -1n)) {
    return al_at(s, al_wrap((al_len(s) - 1n)));
  } else if (al_equal(sel, -3n)) {
    if ((al_len(s) < 2n)) {
      return 0n;
    } else {
      return al_at(s, al_wrap((al_len(s) - 2n)));
    }
  } else if ((sel <= -100n)) {
    const k = al_wrap((-100n - sel));
    const lst = al_wrap((al_len(s) - 1n));
    return al_at(s, ((k < lst) ? k : lst));
  } else {
    return al_at(s, (al_len(s) >> 1n));
  }
}

/** Pack symbol length and up to two discriminating bytes into a compact integer hash pre-key. */
export function xaSymcaseKey(s: unknown, sel1: unknown, sel2: unknown): unknown {
  const n = al_len(s);
  const b1 = ((sel1 === null) ? 0n : xaSymcaseByteAt(s, sel1));
  const b2 = ((sel2 === null) ? 0n : xaSymcaseByteAt(s, sel2));
  return al_wrap((al_wrap((n << 16n)) + al_wrap((al_wrap((b1 << 8n)) + b2))));
}

/** Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint) for symbol discrimination. */
export function xaSymcaseCandsLoop(cur: unknown, lim: unknown, acc: unknown): unknown {
  if ((cur >= lim)) {
    return reverse(cons(-2n, cons(-1n, acc)));
  } else {
    return xaSymcaseCandsLoop((cur + 1n), lim, cons(cur, acc));
  }
}

/**
 * Append clamped selectors (`-100 - k`) for offsets `k` in `cur..lim-1`, which only some (longer) names reach, so
 * sets mixing short and long names (e.g. `+` with `map-get`/`map-put`) can still be told apart.
 */
export function xaSymcaseClampCandsLoop(cur: unknown, lim: unknown, acc: unknown): unknown {
  if ((cur >= lim)) {
    return reverse(acc);
  } else {
    return xaSymcaseClampCandsLoop((cur + 1n), lim, cons((-100n - cur), acc));
  }
}

/** Search selector triples `a < b < c` drawn in order from `cs` for a collision-free 3-byte pre-key; nil if none. */
export function xaSymcaseFindSels3(syms: unknown, c1: unknown, c2: unknown, c3: unknown): unknown {
  if ((c1 === null)) {
    return null;
  } else if (((c2 === null) || (tail(c2) === null))) {
    if ((tail(c1) === null)) {
      return null;
    } else {
      return xaSymcaseFindSels3(syms, tail(c1), tail(tail(c1)), (pairp(tail(tail(c1))) ? tail(tail(tail(c1))) : null));
    }
  } else if ((c3 === null)) {
    return xaSymcaseFindSels3(syms, c1, tail(c2), tail(tail(c2)));
  } else {
    const r = xaSymcasePairKeys3(syms, head(c1), head(c2), head(c3), null, null);
    if ((al_bool((r === null)) === null)) {
      return [head(c1), head(c2), head(c3), r];
    } else {
      return xaSymcaseFindSels3(syms, c1, c2, tail(c3));
    }
  }
}

/** Take at most `n` leading items of `xs` (bounds the selector-triple search). */
export function xaSymcaseTake(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xaSymcaseTake(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Test whether a 1- or 2-byte selector pair assigns a unique pre-key to every symbol in the `case`. */
export function xaSymcasePairKeys(syms: unknown, sel1: unknown, sel2: unknown, seen: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const it = head(syms);
    const k = xaSymcaseKey(head(it), sel1, sel2);
    const kstr = String(k);
    if (al_truthy(xaSbHasP(kstr, seen))) {
      return null;
    } else {
      return xaSymcasePairKeys(tail(syms), sel1, sel2, xaSbPut(kstr, true, seen), cons(cons(k, it), acc));
    }
  }
}

/** Search pairs of byte-offset selectors for a collision-free symbol pre-key. */
export function xaSymcaseFindSels2(syms: unknown, c1: unknown, rem2: unknown, allc: unknown): unknown {
  if ((c1 === null)) {
    return null;
  } else if ((rem2 === null)) {
    const nx = tail(c1);
    if (((nx === null) || (tail(nx) === null))) {
      return null;
    } else {
      return xaSymcaseFindSels2(syms, nx, tail(nx), allc);
    }
  } else {
    const res = xaSymcasePairKeys(syms, head(c1), head(rem2), null, null);
    if ((al_bool((res === null)) === null)) {
      return [head(c1), head(rem2), res];
    } else {
      return xaSymcaseFindSels2(syms, c1, tail(rem2), allc);
    }
  }
}

/** Try single byte-offset selectors first before falling back to 2-byte selector pairs. */
export function xaSymcaseFindSels1(syms: unknown, cands: unknown, allc: unknown): unknown {
  if ((cands === null)) {
    return xaSymcaseFindSels2(syms, allc, (pairp(allc) ? tail(allc) : null), allc);
  } else {
    const res = xaSymcasePairKeys(syms, head(cands), null, null, null);
    if ((al_bool((res === null)) === null)) {
      return [head(cands), null, res];
    } else {
      return xaSymcaseFindSels1(syms, tail(cands), allc);
    }
  }
}

/** Combine symbol length and three sampled bytes (`0`, mid, last) via shifts/XOR when 2 bytes cannot disambiguate all symbols. */
export function xaSymcaseKey3(s: unknown, sel1: unknown, sel2: unknown, sel3: unknown): unknown {
  const n = al_len(s);
  const b1 = xaSymcaseByteAt(s, sel1);
  const b2 = xaSymcaseByteAt(s, sel2);
  const b3 = xaSymcaseByteAt(s, sel3);
  return (((al_wrap((n << 18n)) ^ al_wrap((b1 << 11n))) ^ al_wrap((b2 << 5n))) ^ b3);
}

/** Verify that the 3-byte hash pre-key produces unique keys across all case symbols. */
export function xaSymcasePairKeys3(syms: unknown, sel1: unknown, sel2: unknown, sel3: unknown, seen: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const it = head(syms);
    const k = xaSymcaseKey3(head(it), sel1, sel2, sel3);
    const kstr = String(k);
    if (al_truthy(xaSbHasP(kstr, seen))) {
      return null;
    } else {
      return xaSymcasePairKeys3(tail(syms), sel1, sel2, sel3, xaSbPut(kstr, true, seen), cons(cons(k, it), acc));
    }
  }
}

/**
 * Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols: in-range
 * offsets first, then clamped offsets (`xa-symcase-byte-at`) up to `min(maxlen, 16)`, then a bounded triple search.
 */
export function xaSymcaseFindSels(syms: unknown, minlen: unknown, maxlen: unknown): unknown {
  const res0 = xaSymcasePairKeys(syms, null, null, null, null);
  if ((al_bool((res0 === null)) === null)) {
    return [null, null, null, res0];
  } else {
    const lim = ((minlen < 16n) ? minlen : 16n);
    const clim = ((maxlen < 16n) ? maxlen : 16n);
    const cands = append(xaSymcaseCandsLoop(0n, lim, null), xaSymcaseClampCandsLoop(lim, clim, null));
    const r12 = xaSymcaseFindSels1(syms, cands, cands);
    if ((al_bool((r12 === null)) === null)) {
      return [head(r12), nth(1n, r12), null, nth(2n, r12)];
    } else {
      const r3a = (
        ((minlen >= 1n) && (maxlen <= 255n))
          ? xaSymcasePairKeys3(syms, 0n, -3n, -1n, null, null)
          : null
      );
      if ((al_bool((r3a === null)) === null)) {
        return [0n, -3n, -1n, r3a];
      } else {
        const r3 = xaSymcasePairKeys3(syms, 0n, -2n, -1n, null, null);
        if ((al_bool((r3 === null)) === null)) {
          return [0n, -2n, -1n, r3];
        } else {
          const tc = xaSymcaseTake(cands, 12n, null);
          return xaSymcaseFindSels3(syms, tc, tail(tc), (pairp(tail(tc)) ? tail(tail(tc)) : null));
        }
      }
    }
  }
}

/** Round a count up to the next power of two (minimum 4) for perfect-hash table sizing. */
export function xaSymcaseNextPow2(n: unknown, p: unknown): unknown {
  if ((p >= n)) {
    return p;
  } else {
    return xaSymcaseNextPow2(n, (p * 2n));
  }
}

/** Test whether `(key * mult >> sh) & mask` maps every symbol pre-key to a distinct hash-table slot. */
export function xaSymcaseTrySlots(klist: unknown, mask: unknown, mult: unknown, sh: unknown, smap: unknown): unknown {
  if ((klist === null)) {
    return smap;
  } else {
    const it = head(klist);
    const key = head(it);
    const slot = ((al_wrap((key * mult)) >> (sh & 63n)) & mask);
    const sstr = String(slot);
    if (al_truthy(xaSbHasP(sstr, smap))) {
      return null;
    } else {
      return xaSymcaseTrySlots(tail(klist), mask, mult, sh, xaSbPut(sstr, tail(it), smap));
    }
  }
}

/** Search shift amounts for a collision-free multiplicative perfect hash with a given multiplier and table mask. */
export function xaSymcaseTryShifts(klist: unknown, mask: unknown, mult: unknown, shifts: unknown): unknown {
  if ((shifts === null)) {
    return null;
  } else {
    const sh = head(shifts);
    const hit = xaSymcaseTrySlots(klist, mask, mult, sh, null);
    if ((al_bool((hit === null)) === null)) {
      return cons(sh, hit);
    } else {
      return xaSymcaseTryShifts(klist, mask, mult, tail(shifts));
    }
  }
}

/** Search candidate hash multipliers for a collision-free slot mapping. */
export function xaSymcaseTryMults(klist: unknown, mask: unknown, mults: unknown, shifts: unknown): unknown {
  if ((mults === null)) {
    return null;
  } else {
    const mult = head(mults);
    const hit = xaSymcaseTryShifts(klist, mask, mult, shifts);
    if ((al_bool((hit === null)) === null)) {
      return cons(mult, hit);
    } else {
      return xaSymcaseTryMults(klist, mask, tail(mults), shifts);
    }
  }
}

/** Search candidate power-of-two table sizes (up to 256) to find a minimal collision-free perfect hash. */
export function xaSymcaseTryMs(klist: unknown, ms: unknown, mults: unknown, shifts: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else {
    const m = head(ms);
    const hit = xaSymcaseTryMults(klist, (m - 1n), mults, shifts);
    if ((al_bool((hit === null)) === null)) {
      return [m, head(hit), head(tail(hit)), tail(tail(hit))];
    } else {
      return xaSymcaseTryMs(klist, tail(ms), mults, shifts);
    }
  }
}

/** Solve an O(1) multiplicative perfect hash `(sel1, sel2, sel3, size, mult, shift, slotmap)` for a symbol `case`. */
export function xaSymcaseSolve(syms: unknown, cnt: unknown, minlen: unknown, maxlen: unknown): unknown {
  const sels = xaSymcaseFindSels(syms, minlen, maxlen);
  if ((sels === null)) {
    return null;
  } else {
    const sel1 = head(sels);
    const sel2 = nth(1n, sels);
    const sel3 = nth(2n, sels);
    const klist = nth(3n, sels);
    const m0 = xaSymcaseNextPow2(cnt, 4n);
    const m1 = (((m0 * 2n) < 256n) ? (m0 * 2n) : 256n);
    const m2 = (((m0 * 4n) < 256n) ? (m0 * 4n) : 256n);
    const ms = (al_equal(m0, 256n) ? [256n] : (al_equal(m1, m2) ? [m0, m1] : [m0, m1, m2]));
    const s1 = [16n, 8n, 0n, 12n, 4n, 20n, 24n, 28n, 22n, 18n, 14n, 10n, 6n, 2n, 26n, 30n, 32n, 34n, 36n];
    const h1 = xaSymcaseTryMs(klist, ms, [1n], [0n, 8n, 16n, 1n, 2n, 4n, 12n, 20n]);
    const sol = (
      (al_bool((h1 === null)) === null)
        ? h1
        : xaSymcaseTryMs(klist, ms, [
          1103515245n,
          1664525n,
          2147483629n,
          1597334677n,
          2050157723n,
          1839767929n,
          134775813n,
          2000000033n,
          1013904223n,
          48271n
        ], s1)
    );
    if ((sol === null)) {
      return null;
    } else {
      return [sel1, sel2, head(sol), nth(1n, sol), nth(2n, sol), nth(3n, sol), sel3];
    }
  }
}

/** Intern all symbol literals referenced by a symbol-`case` dispatch table and return their `xsym_*` label map. */
export function xaSymcaseInternAll(syms: unknown, map: unknown, mod: unknown): unknown {
  if ((syms === null)) {
    return cons(map, mod);
  } else {
    const low = head(head(syms));
    const pair = xaCmodInternSym(low, mod);
    const slbl = xaObjSym("xsym_", head(pair), tail(pair));
    return xaSymcaseInternAll(tail(syms), xaSbPut(low, slbl, map), tail(pair));
  }
}

/** Emit machine code loading one discriminating byte from a symbol's name string (rsi, length rcx) into `rdx`. */
export function xaSymcaseEmitLoadByte(sel: unknown, mod: unknown): unknown {
  if ((sel >= 0n)) {
    return xaEmit(mod, movzxRm8(2n, 6n, (14n + sel)));
  } else if ((sel <= -100n)) {
    const k = (-100n - sel);
    const lp = xaCmodLabel(".Lcsk", mod);
    const lok = head(lp);
    return xaEmit(
      tail(lp),
      leaRm(2n, 1n, -1n),
      cmpRi(2n, k),
      jcc("be", lok),
      movRi(2n, k),
      label(lok),
      addRi(2n, 14n),
      movzxRx8(2n, 6n, 2n)
    );
  } else if (al_equal(sel, -1n)) {
    const m1 = xaEmit(mod, leaRm(2n, 1n, 13n));
    return xaEmit(m1, movzxRx8(2n, 6n, 2n));
  } else if (al_equal(sel, -3n)) {
    const m1 = xaEmit(mod, leaRm(2n, 1n, 12n));
    return xaEmit(m1, movzxRx8(2n, 6n, 2n));
  } else {
    return xaEmit(mod, movRr(2n, 1n), shrRi(2n, 1n), addRi(2n, 14n), movzxRx8(2n, 6n, 2n));
  }
}

/** Emit instructions computing the packed length+bytes hash pre-key into `r10` matching `xa-symcase-key`/`xa-symcase-key3`. */
export function xaSymcaseEmitKeyBuild(sel1: unknown, sel2: unknown, sel3: unknown, mod: unknown): unknown {
  if ((al_bool((sel3 === null)) === null)) {
    return xaEmit(
      mod,
      movRr(10n, 1n),
      shlRi(10n, 18n),
      xaSymcaseEmitLoadByte(sel1),
      shlRi(2n, 11n),
      xorRr(10n, 2n),
      xaSymcaseEmitLoadByte(sel2),
      shlRi(2n, 5n),
      xorRr(10n, 2n),
      xaSymcaseEmitLoadByte(sel3),
      xorRr(10n, 2n)
    );
  } else {
    const m1 = xaEmit(mod, movRr(10n, 1n));
    const m2 = xaEmit(m1, shlRi(10n, 16n));
    const m3 = ((sel1 === null) ? m2 : xaEmit(m2, xaSymcaseEmitLoadByte(sel1), shlRi(2n, 8n), orRr(10n, 2n)));
    if ((sel2 === null)) {
      return m3;
    } else {
      const mc = xaSymcaseEmitLoadByte(sel2, m3);
      return xaEmit(mc, orRr(10n, 2n));
    }
  }
}

/** Emit the `.data` verification table of expected `xsym_*` addresses (or 0 for empty slots) for perfect-hash symbol `case`. */
export function xaSymcaseEmitSymtbl(cur: unknown, lim: unknown, smap: unknown, symmap: unknown, mod: unknown): unknown {
  if ((cur >= lim)) {
    return mod;
  } else {
    const hit = xaSbGetVal(String(cur), smap);
    if ((hit === null)) {
      return xaSymcaseEmitSymtbl((cur + 1n), lim, smap, symmap, xaCmodEmitData([46n, 0n], mod));
    } else {
      const slbl = xaSbGetVal(head(hit), symmap);
      return xaSymcaseEmitSymtbl((cur + 1n), lim, smap, symmap, xaCmodEmitData([47n, slbl], mod));
    }
  }
}

/** Emit the `.data` jump-target table for a perfect-hash symbol `case`, pointing empty slots to the default label. */
export function xaSymcaseEmitJtbl(tid: unknown, cur: unknown, lim: unknown, smap: unknown, dlbl: unknown, mod: unknown): unknown {
  if ((cur >= lim)) {
    return mod;
  } else {
    const hit = xaSbGetVal(String(cur), smap);
    if ((hit === null)) {
      return xaSymcaseEmitJtbl(tid, (cur + 1n), lim, smap, dlbl, xaCmodEmitData([47n, dlbl], mod));
    } else {
      const arm = tail(hit);
      const albl = xaCat3(xaObjSym(".Lcta_", tid, mod), "_", String(arm));
      return xaSymcaseEmitJtbl(tid, (cur + 1n), lim, smap, dlbl, xaCmodEmitData([47n, albl], mod));
    }
  }
}

/** Compile a symbol `case` (`4..128` symbols) into O(1) perfect-hash dispatch with exact interned-symbol pointer verification. */
export function xaCgCaseSymjtbl(keye: unknown, minlen: unknown, maxlen: unknown, syms: unknown, arms: unknown, defbody: unknown, sol: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const sel1 = nth(0n, sol);
  const sel2 = nth(1n, sol);
  const msz = nth(2n, sol);
  const mult = nth(3n, sol);
  const sh = nth(4n, sol);
  const smap = nth(5n, sol);
  const issym = al_equal(xaExprType(keye, ctx, mod), "sym");
  const saved = xaFnctxXfcslot(ctx);
  const sip = xaSymcaseInternAll(syms, null, mod);
  const symmap = head(sip);
  const idp = xaCmodNextId(tail(sip));
  const tid = head(idp);
  const m0 = tail(idp);
  const symlbl = xaObjSym(".Lcsy_", tid, m0);
  const tlbl = xaObjSym(".Lctbl_", tid, m0);
  const dlbl = xaObjSym(".Lctd_", tid, m0);
  const ldp = xaCmodLabel(".Lce", m0);
  const ldone = head(ldp);
  const rk = xaCgExpr(keye, null, ctx, tail(ldp));
  const ctx1 = xaCtxRestoreCar(saved, rk);
  const m4 = (
    al_truthy(issym)
      ? tail(rk)
      : xaEmit(tail(rk), movRr(10n, 0n), andRi(10n, 7n), cmpRi(10n, 3n), jcc("ne", dlbl))
  );
  const m5 = xaEmit(m4, movRm(6n, 0n, 5n));
  const m6 = xaEmit(m5, movRm(1n, 6n, 6n));
  const m7 = (
    al_equal(minlen, maxlen)
      ? xaEmit(m6, cmpRi(1n, minlen), jcc("ne", dlbl))
      : xaEmit(m6, cmpRi(1n, minlen), jcc("b", dlbl), cmpRi(1n, maxlen), jcc("a", dlbl))
  );
  const m8 = xaSymcaseEmitKeyBuild(sel1, sel2, nth(6n, sol), m7);
  const m9 = (al_equal(mult, 1n) ? m8 : xaEmit(m8, imulRri(10n, 10n, mult)));
  const m10 = (al_equal(sh, 0n) ? m9 : xaEmit(m9, shrRi(10n, sh)));
  const m11 = xaEmit(m10, andRi(10n, (msz - 1n)));
  const m12 = xaEmit(m11, leaRip(6n, symlbl));
  const m13 = xaEmit(m12, movRx64(2n, 6n, 10n));
  const m14 = xaEmit(m13, testRr(2n, 2n));
  const m15 = xaEmit(m14, jcc("e", dlbl));
  const m16 = xaEmit(m15, movRm(2n, 2n, 0n));
  const m17 = xaEmit(m16, cmpRr(0n, 2n));
  const m18 = xaEmit(m17, jcc("ne", dlbl));
  const m19 = xaEmit(m18, leaRip(6n, tlbl));
  const m20 = xaEmit(m19, movRx64(2n, 6n, 10n));
  const m21 = xaEmit(m20, jmpR(2n));
  const md1 = xaCmodEmitData([50n], m21);
  const md2 = xaCmodEmitData([0n, symlbl], md1);
  const md3 = xaSymcaseEmitSymtbl(0n, msz, smap, symmap, md2);
  const md4 = xaCmodEmitData([50n], md3);
  const md5 = xaCmodEmitData([0n, tlbl], md4);
  const md6 = xaSymcaseEmitJtbl(tid, 0n, msz, smap, dlbl, md5);
  const ra = xaCaseEmitArms(arms, tid, ldone, intail, ctx1, md6);
  const ctx2 = xaCtxRestoreCar(saved, ra);
  const me1 = xaEmit(tail(ra), label(dlbl));
  const rd = xaCgCaseDefBody(defbody, intail, ctx2, me1);
  const ctx3 = xaCtxRestoreCar(saved, rd);
  if (al_equal(intail, true)) {
    return cons(ctx3, tail(rd));
  } else {
    return cons(ctx3, xaEmit(tail(rd), label(ldone)));
  }
}

/** Attempt to compile a `case` expression as an O(1) perfect-hash symbol jump table, returning `nil` if ineligible. */
export function xaCgCaseTrySym(keye: unknown, cls: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const sc = xaCaseScanSym(cls, 0n, [true, 0n, 0n, 0n, null, null], null, null);
  const st = head(sc);
  const ok = head(st);
  const cnt = nth(1n, st);
  if ((al_truthy(ok) && (cnt >= 4n) && (cnt <= 128n))) {
    const syms = reverse(nth(5n, st));
    const sol = xaSymcaseSolve(syms, cnt, nth(2n, st), nth(3n, st));
    if ((sol === null)) {
      return null;
    } else {
      return xaCgCaseSymjtbl(keye, nth(2n, st), nth(3n, st), syms, nth(1n, sc), nth(2n, sc), sol, intail, ctx, mod);
    }
  } else {
    return null;
  }
}

/** Compile `(case key clause ...)` via dense integer jump table, perfect-hash symbol jump table, or sequential chain. */
export function xaCgCase(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const keye = head(args);
  const cls = tail(args);
  if ((cls === null)) {
    return xaCgCaseEmpty(keye, intail, ctx, mod);
  } else {
    const initst = [true, 0n, 0n, 0n, null];
    const sc = xaCaseScanDense(cls, 0n, initst, null, null);
    const st = head(sc);
    const ok = head(st);
    const cnt = nth(1n, st);
    const mink = nth(2n, st);
    const maxk = nth(3n, st);
    const kmap = nth(4n, st);
    const span = ((maxk - mink) + 1n);
    if ((al_truthy(ok) && (cnt >= 4n) && (span <= 256n))) {
      return xaCgCaseJtbl(keye, mink, span, kmap, nth(1n, sc), nth(2n, sc), intail, ctx, mod);
    } else {
      const sres = xaCgCaseTrySym(keye, cls, intail, ctx, mod);
      if ((al_bool((sres === null)) === null)) {
        return sres;
      } else {
        const saved = xaFnctxXfcslot(ctx);
        const sp = xaCtxAllocSlot(ctx);
        const ks = head(sp);
        const ctx1 = tail(sp);
        const koff = xaSlotOff(ks);
        const rk = xaCgExpr(keye, null, ctx1, mod);
        const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), rk);
        const m1 = xaEmit(tail(rk), movMr(5n, koff, 0n));
        const lp = xaCmodLabel(".Lce", m1);
        const ldone = head(lp);
        const rc = xaCgCaseChainLoop(cls, koff, ldone, intail, ctx2, tail(lp));
        const ctx3 = xaCtxRestoreCar(saved, rc);
        if (al_equal(intail, true)) {
          return cons(ctx3, tail(rc));
        } else {
          const m2 = xaEmit(tail(rc), label(ldone));
          return cons(ctx3, m2);
        }
      }
    }
  }
}

/** Compile a clausal-less `(case key)` by evaluating `key` for side effects and returning `nil`. */
export function xaCgCaseEmpty(keye: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const rk = xaCgExpr(keye, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, rk);
  const m1 = xaEmit(tail(rk), movRi(0n, 7n));
  return cons(ctx1, xaFinishTail(intail, ctx1, m1));
}

/** Emit a fused tag-5 + header-subtag conditional branch (matching raw structs 120/152 alongside boxed vec 104 for `vecp`). */
export function xaCgBranchTag5p(sub: unknown, arg: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticTag5pFold(sub, arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgBranchConst(al_equal(fold, 1n), wanttrue, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m0 = tail(r1);
    if ((wanttrue === null)) {
      return xaCgBranchTag5pFalse(sub, lbl, ctx1, m0);
    } else {
      const lp = xaCmodLabel(".Lf", m0);
      const lfail = head(lp);
      const m1 = xaEmit(tail(lp), leaRm(1n, 0n, -5n));
      const m2 = xaEmit(m1, testRi(1n, 7n));
      const m3 = xaEmit(m2, jcc("ne", lfail));
      const m4 = xaEmit(m3, movRm(1n, 0n, -5n));
      if (al_equal(sub, 104n)) {
        return cons(
          ctx1,
          xaEmit(
            m4,
            movRr(2n, 1n),
            andRi(1n, 232n),
            cmpRi(1n, 104n),
            jcc("e", lbl),
            andRi(2n, 248n),
            cmpRi(2n, 152n),
            jcc("e", lbl),
            label(lfail)
          )
        );
      } else {
        return cons(ctx1, xaEmit(m4, andRi(1n, 248n), cmpRi(1n, sub), jcc("e", lbl), label(lfail)));
      }
    }
  }
}

/** Emit the jump-on-false path of a tag-5 + header-subtag branch check. */
export function xaCgBranchTag5pFalse(sub: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const m1 = xaEmit(mod, leaRm(1n, 0n, -5n));
  const m2 = xaEmit(m1, testRi(1n, 7n));
  const m3 = xaEmit(m2, jcc("ne", lbl));
  const m4 = xaEmit(m3, movRm(1n, 0n, -5n));
  if (al_equal(sub, 104n)) {
    const lp = xaCmodLabel(".Lok", m4);
    const lok = head(lp);
    return cons(
      ctx,
      xaEmit(
        xaEmit(tail(lp), movRr(2n, 1n)),
        andRi(1n, 232n),
        cmpRi(1n, 104n),
        jcc("e", lok),
        andRi(2n, 248n),
        cmpRi(2n, 152n),
        jcc("ne", lbl),
        label(lok)
      )
    );
  } else {
    return cons(ctx, xaEmit(m4, andRi(1n, 248n), cmpRi(1n, sub), jcc("ne", lbl)));
  }
}

/** Compile a value-producing tag-5 heap-subtag predicate (`vecp`, `mapp`, `f64p`, etc.) with static folding and branchless `cmov`. */
export function xaCgInlineTag5p(sub: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const fold = xaStaticTag5pFold(sub, arg, ctx, mod);
  if ((al_bool((fold === null)) === null)) {
    return xaCgEmitStaticBool(fold, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(arg, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const lp = xaCmodLabel(".Ld", tail(r1));
    const ldone = head(lp);
    const m0 = xaEmit(tail(lp), movRr(2n, 0n));
    const m1 = xaEmit(m0, movRi(0n, 7n));
    const m2 = xaEmit(m1, leaRm(1n, 2n, -5n));
    const m3 = xaEmit(m2, testRi(1n, 7n));
    const m4 = xaEmit(m3, jcc("ne", ldone));
    const m5 = xaEmit(m4, movRm(1n, 2n, -5n));
    if (al_equal(sub, 104n)) {
      const lp2 = xaCmodLabel(".Lh", m5);
      const lhit = head(lp2);
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(lp2), andRi(1n, 232n)),
          cmpRi(1n, 104n),
          jcc("e", lhit),
          movRm(1n, 2n, -5n),
          andRi(1n, 248n),
          cmpRi(1n, 152n),
          jcc("ne", ldone),
          label(lhit),
          movRrip(0n, "rt_val_t"),
          label(ldone),
          xaFinishTail(intail, ctx1)
        )
      );
    } else {
      return cons(
        ctx1,
        xaEmit(
          m5,
          andRi(1n, 248n),
          cmpRi(1n, sub),
          movRrip(1n, "rt_val_t"),
          cmovcc("e", 0n, 1n),
          label(ldone),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Emit an inline tag-5 length load from object payload offset +3 with cold slow-path fallback. */
export function xaCgInlineTag5len(sub: unknown, slowlbl: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  return xaCgInlineTag5lenOff(sub, 3n, slowlbl, arg, intail, ctx, mod);
}

/** Emit an inline tag-5 length load from a caller-specified payload offset (e.g., `+19` for `slice-len`) with cold fallback. */
export function xaCgInlineTag5lenOff(sub: unknown, off: unknown, slowlbl: unknown, arg: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const at = xaExprType(arg, ctx, mod);
  const isslice = (al_equal(sub, 200n) && al_equal(at, "slice"));
  const istag5 = (al_equal(sub, 104n) && al_equal(at, "vec"));
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExpr(arg, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  if (al_truthy(isslice)) {
    return cons(ctx1, xaEmit(xaEmit(tail(r1), movRm(0n, 0n, off)), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
  } else {
    const lp1 = xaCmodLabel(".Ls", tail(r1));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m0 = (
      al_truthy(istag5)
        ? tail(lp2)
        : xaEmit(tail(lp2), leaRm(1n, 0n, -5n), testRi(1n, 7n), jcc("ne", lslow))
    );
    return cons(
      ctx1,
      xaEmit(
        m0,
        movRm(1n, 0n, -5n),
        andRi(1n, 248n),
        cmpRi(1n, sub),
        jcc("ne", lslow),
        movRm(0n, 0n, off),
        shlRi(0n, 3n),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([1n, 7n, 0n]),
        xaCmodEmitCold([9n, slowlbl]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Emit a fixnum tag check on index register `rsi` unless statically proven a fixnum. */
export function xaCgVecrefIdxTag(isfix: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isfix)) {
    return mod;
  } else {
    const m1 = xaEmit(mod, testRi(6n, 7n));
    return xaEmit(m1, jcc("ne", lslow));
  }
}

/** Emit a tag-5 + boxed-vector subtag (104) check on `reg`, skipping tag-5 when `istag5` (`"vec"`) or all checks when `isvec`. */
export function xaCgVecrefTag5ChkEx(isvec: unknown, istag5: unknown, reg: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isvec)) {
    return mod;
  } else if (al_truthy(istag5)) {
    return xaEmit(mod, movRm(1n, reg, -5n), andRi(1n, 248n), cmpRi(1n, 104n), jcc("ne", lslow));
  } else {
    return xaEmit(
      mod,
      leaRm(1n, reg, -5n),
      testRi(1n, 7n),
      jcc("ne", lslow),
      movRm(1n, reg, -5n),
      andRi(1n, 248n),
      cmpRi(1n, 104n),
      jcc("ne", lslow)
    );
  }
}

/** Emit a tag-5 + boxed-vector subtag (104) check on `reg` unless statically proven a boxed vector. */
export function xaCgVecrefTag5Chk(isvec: unknown, reg: unknown, lslow: unknown, mod: unknown): unknown {
  return xaCgVecrefTag5ChkEx(isvec, null, reg, lslow, mod);
}

/** Compile `vec-ref` inline, specializing constant indices and eliding tag/bounds checks when proven by static types and BCE. */
export function xaCgInlineVecrefOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vexpr = head(args);
  const iexpr = nth(1n, args);
  if ((numberp(iexpr) && (iexpr >= 0n) && (iexpr <= 1000000n))) {
    return xaCgInlineVecrefConst(vexpr, iexpr, intail, ctx, mod);
  } else {
    const vt = xaExprType(vexpr, ctx, mod);
    const isvec = al_or(xaBoxedVecTypeP(vt, mod), () => xaBceBvecP(vexpr, ctx, mod));
    const istag5 = al_equal(vt, "vec");
    const ifix = xaExprFixnumP(iexpr, ctx, mod);
    const inb = xaBceInboundsP(vexpr, iexpr, ctx, mod);
    const pr = xaCgPairArgs(vexpr, iexpr, ctx, mod);
    const ctx1 = head(pr);
    if ((al_truthy(isvec) && al_truthy(ifix) && al_truthy(inb))) {
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(pr), leaRm(2n, 7n, 11n)),
          addRr(2n, 6n),
          movRm(0n, 2n, 0n),
          xaFinishTail(intail, ctx1)
        )
      );
    } else {
      const lp1 = xaCmodLabel(".Ls", tail(pr));
      const lslow = head(lp1);
      const lp2 = xaCmodLabel(".Ld", tail(lp1));
      const ldone = head(lp2);
      const m7 = xaCgVecrefTag5ChkEx(isvec, istag5, 7n, lslow, tail(lp2));
      const m8 = xaCgVecrefIdxTag(ifix, lslow, m7);
      return cons(
        ctx1,
        xaEmit(
          (
            al_truthy(inb)
              ? m8
              : xaEmit(m8, movRm(1n, 7n, 3n), shlRi(1n, 3n), cmpRr(6n, 1n), jcc("ae", lslow))
          ),
          leaRm(2n, 7n, 11n),
          addRr(2n, 6n),
          movRm(0n, 2n, 0n),
          label(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([9n, "rt_b_vec_ref"]),
          xaCmodEmitCold([7n, ldone]),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Compile `vec-ref` with a non-negative constant index for ADT tags, raw/boxed structs, and BCE-verified vectors. */
export function xaCgInlineVecrefConst(vexpr: unknown, idx: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const vt = xaExprType(vexpr, ctx, mod);
  const nf = (stringp(vt) ? xaTypStructNf(vt, mod) : null);
  const israw = (numberp(nf) ? xaRawF64StructP(vt, mod) : null);
  const isi64raw = (numberp(nf) ? xaRawI64StructP(vt, mod) : null);
  if ((al_equal(idx, 0n) && al_truthy(xaAdtTypeP(vt, mod)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(vexpr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRm(0n, 0n, 11n));
    return cons(ctx1, xaFinishTail(intail, ctx1, m1));
  } else if ((numberp(nf) && (idx >= 0n) && (idx <= nf))) {
    if (al_truthy(israw)) {
      const vloc = ((idx >= 1n) ? xaVerifiedRawStructParamP(vexpr, 120n, idx, ctx, mod) : null);
      if ((al_bool((vloc === null)) === null)) {
        return xaCgRawVerifiedRef(vloc, 120n, idx, intail, ctx, mod);
      } else {
        const saved = xaFnctxXfcslot(ctx);
        const r1 = xaCgExpr(vexpr, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, r1);
        return xaCgRawCheckedRef(120n, idx, intail, ctx1, tail(r1));
      }
    } else if (al_truthy(isi64raw)) {
      const vloc = ((idx >= 1n) ? xaVerifiedRawStructParamP(vexpr, 152n, idx, ctx, mod) : null);
      if ((al_bool((vloc === null)) === null)) {
        return xaCgRawVerifiedRef(vloc, 152n, idx, intail, ctx, mod);
      } else {
        const saved = xaFnctxXfcslot(ctx);
        const r1 = xaCgExpr(vexpr, null, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, r1);
        return xaCgRawCheckedRef(152n, idx, intail, ctx1, tail(r1));
      }
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(vexpr, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), movRm(0n, 0n, (11n + (idx * 8n))));
      return cons(ctx1, xaFinishTail(intail, ctx1, m1));
    }
  } else {
    const isvec = al_or(
      xaBceBvecP(vexpr, ctx, mod),
      () => (
        (israw === null)
          ? ((isi64raw === null) ? al_or(xaAdtTypeP(vt, mod), () => numberp(nf)) : null)
          : null
      )
    );
    const istag5 = al_equal(vt, "vec");
    const inb = xaBceInboundsP(vexpr, idx, ctx, mod);
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(vexpr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const i8 = (idx * 8n);
    if ((al_truthy(isvec) && al_truthy(inb))) {
      const m11 = xaEmit(tail(r1), movRm(0n, 0n, (11n + i8)));
      return cons(ctx1, xaFinishTail(intail, ctx1, m11));
    } else {
      const lp1 = xaCmodLabel(".Ls", tail(r1));
      const lslow = head(lp1);
      const lp2 = xaCmodLabel(".Ld", tail(lp1));
      const ldone = head(lp2);
      const m7 = xaCgVecrefTag5ChkEx(isvec, istag5, 0n, lslow, tail(lp2));
      return cons(
        ctx1,
        xaEmit(
          (al_truthy(inb) ? m7 : xaEmit(m7, movRm(1n, 0n, 3n), cmpRi(1n, idx), jcc("be", lslow))),
          movRm(0n, 0n, (11n + i8)),
          label(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([1n, 7n, 0n]),
          xaCmodEmitCold([4n, 6n, i8]),
          xaCmodEmitCold([9n, "rt_b_vec_ref"]),
          xaCmodEmitCold([7n, ldone]),
          xaFinishTail(intail, ctx1)
        )
      );
    }
  }
}

/** Emit a string low-tag (2) check on `rdi` jumping to `lslow` unless statically known to be `str`. */
export function xaCgCcaStrChk(isstr: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isstr)) {
    return mod;
  } else {
    return xaEmit(mod, leaRm(1n, 7n, -2n), testRi(1n, 7n), jcc("ne", lslow));
  }
}

/** Emit a fixnum tag check on `rsi` jumping to `lslow` unless statically known to be a fixnum. */
export function xaCgCcaIdxChk(isidx: unknown, lslow: unknown, mod: unknown): unknown {
  if (al_truthy(isidx)) {
    return mod;
  } else {
    const m1 = xaEmit(mod, testRi(6n, 7n));
    return xaEmit(m1, jcc("ne", lslow));
  }
}

/** Compile `char-code-at` / `byte` inline with optional static type and BCE bounds-check elision. */
export function xaCgInlineCcaOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isstr = al_equal(xaExprType(head(args), ctx, mod), "str");
  const isidx = xaExprFixnumP(nth(1n, args), ctx, mod);
  const inb = xaBceInboundsP(head(args), nth(1n, args), ctx, mod);
  const pr = xaCgPairArgs(head(args), nth(1n, args), ctx, mod);
  const ctx1 = head(pr);
  if ((al_truthy(isstr) && al_truthy(isidx) && al_truthy(inb))) {
    return cons(
      ctx1,
      xaEmit(
        xaEmit(tail(pr), movRr(1n, 6n)),
        sarRi(1n, 3n),
        leaRm(2n, 7n, 14n),
        movzxRx8(0n, 2n, 1n),
        shlRi(0n, 3n),
        xaFinishTail(intail, ctx1)
      )
    );
  } else {
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m3 = xaCgCcaIdxChk(isidx, lslow, xaCgCcaStrChk(isstr, lslow, tail(lp2)));
    const m4 = xaEmit(m3, movRr(1n, 6n));
    const m5 = xaEmit(m4, sarRi(1n, 3n));
    return cons(
      ctx1,
      xaEmit(
        (al_truthy(inb) ? m5 : xaEmit(m5, movRm(2n, 7n, 6n), cmpRr(1n, 2n), jcc("ae", lslow))),
        leaRm(2n, 7n, 14n),
        movzxRx8(0n, 2n, 1n),
        shlRi(0n, 3n),
        label(ldone),
        xaCmodEmitCold([0n, lslow]),
        xaCmodEmitCold([9n, "rt_b_char_code_at"]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx1)
      )
    );
  }
}

/** Emit an `-O2` inline fast path for `bytes-skip-ws` handling 0 or 1 leading ASCII space without a runtime call. */
export function xaCgInlineBytesSkipWsOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const sexpr = head(args);
  const iexpr = nth(1n, args);
  const isstr = al_equal(xaExprType(sexpr, ctx, mod), "str");
  const isfix = xaExprFixnumP(iexpr, ctx, mod);
  const pr = xaCgPairArgs(sexpr, iexpr, ctx, mod);
  const ctx1 = head(pr);
  const lp1 = xaCmodLabel(".Ls", tail(pr));
  const lslow = head(lp1);
  const lp2 = xaCmodLabel(".Lr", tail(lp1));
  const lret0 = head(lp2);
  const lp3 = xaCmodLabel(".Ld", tail(lp2));
  const ldone = head(lp3);
  const __th_1 = lp3;
  const __th_2 = tail(__th_1);
  const __th_3 = xaCgCcaStrChk(isstr, lslow, __th_2);
  const __th_4 = xaCgCcaIdxChk(isfix, lslow, __th_3);
  const __th_5 = xaCmodEmit([1n, 1n, 6n], __th_4);
  const __th_6 = xaCmodEmit([36n, 1n, 3n], __th_5);
  const __th_7 = xaCmodEmit([2n, 2n, 7n, 6n], __th_6);
  const __th_8 = xaCmodEmit([22n, 1n, 2n], __th_7);
  const __th_9 = xaCmodEmit([5n, "e", lret0], __th_8);
  const __th_10 = xaCmodEmit([5n, "a", lslow], __th_9);
  const __th_11 = xaCmodEmit([14n, 11n, 7n, 14n], __th_10);
  const __th_12 = xaCmodEmit([40n, 0n, 11n, 1n], __th_11);
  const __th_13 = xaCmodEmit([10n, 0n, 32n], __th_12);
  const __th_14 = xaCmodEmit([5n, "a", lret0], __th_13);
  const __th_15 = xaCmodEmit([5n, "ne", lslow], __th_14);
  const __th_16 = xaCmodEmit([11n, 1n, 1n], __th_15);
  const __th_17 = xaCmodEmit([22n, 1n, 2n], __th_16);
  const __th_18 = xaCmodEmit([5n, "a", lslow], __th_17);
  const __th_19 = xaCmodEmit([5n, "e", lslow], __th_18);
  const __th_20 = xaCmodEmit([40n, 0n, 11n, 1n], __th_19);
  const __th_21 = xaCmodEmit([10n, 0n, 32n], __th_20);
  const __th_22 = xaCmodEmit([5n, "be", lslow], __th_21);
  const __th_23 = xaCmodEmit([14n, 0n, 6n, 8n], __th_22);
  const __th_24 = xaCmodEmit([7n, ldone], __th_23);
  const __th_25 = xaCmodEmit([0n, lret0], __th_24);
  const __th_26 = xaCmodEmit([1n, 0n, 6n], __th_25);
  const __th_27 = xaCmodEmit([0n, ldone], __th_26);
  const __th_28 = xaCmodEmitCold([0n, lslow], __th_27);
  const __th_29 = xaCmodEmitCold([9n, "rt_b_bytes_skip_ws"], __th_28);
  const __th_30 = xaCmodEmitCold([7n, ldone], __th_29);
  const __th_31 = xaFinishTail(intail, ctx1, __th_30);
  return cons(ctx1, __th_31);
}

/** Emit direct-trap tag checks and bounds-checked inline load for `-O2` `bytes-u32-at` (0), `bytes-u64-at` (1), and `bytes-i64-at` (2). */
export function xaCgInlineBytesAtBody(width: unknown, kind: unknown, sreg: unknown, ireg: unknown, isstr: unknown, isidx: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const m1 = (
    al_truthy(isstr)
      ? mod
      : xaEmit(mod, leaRm(1n, sreg, -2n), testRi(1n, 7n), jcc("ne", "rt_bytes_notstr"))
  );
  const m2 = (al_truthy(isidx) ? m1 : xaEmit(m1, testRi(ireg, 7n), jcc("ne", "rt_prim_oob")));
  const m3 = xaEmit(
    m2,
    movRr(1n, ireg),
    sarRi(1n, 3n),
    movRm(2n, sreg, 6n),
    subRi(2n, width),
    jcc("b", "rt_prim_oob"),
    cmpRr(1n, 2n),
    jcc("a", "rt_prim_oob"),
    leaRm(2n, sreg, 14n),
    addRr(2n, 1n)
  );
  if (al_equal(kind, 0n)) {
    return cons(ctx, xaEmit(m3, movRm32(0n, 2n, 0n), shlRi(0n, 3n), xaFinishTail(intail, ctx)));
  } else if (al_equal(kind, 1n)) {
    const lp1 = xaCmodLabel(".Lu64b", m3);
    const lcold = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    return cons(
      ctx,
      xaEmit(
        tail(lp2),
        movRm(0n, 2n, 0n),
        movRr(1n, 0n),
        shrRi(1n, 60n),
        jcc("ne", lcold),
        shlRi(0n, 3n),
        label(ldone),
        xaCmodEmitCold([0n, lcold]),
        xaCmodEmitCold([9n, "rt_b_bytes_u64_at"]),
        xaCmodEmitCold([7n, ldone]),
        xaFinishTail(intail, ctx)
      )
    );
  } else {
    const lp = xaCmodLabel(".Ld", m3);
    const ldone = head(lp);
    return cons(ctx, xaEmit(tail(lp), movRm(0n, 2n, 0n), xaCgRawI64BoxRax(ldone), xaFinishTail(intail, ctx)));
  }
}

/** Compile `-O2` `bytes-u32-at`, `bytes-u64-at`, and `bytes-i64-at` inline with zero-call bounds checks and cold BigInt boxing. */
export function xaCgInlineBytesAtOver(width: unknown, kind: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const sexpr = head(args);
  const iexpr = nth(1n, args);
  const isstr = al_equal(xaExprType(sexpr, ctx, mod), "str");
  const isidx = xaExprFixnumP(iexpr, ctx, mod);
  const rs = (al_equal(kind, 0n) ? xaCgRegAtom(sexpr, ctx) : null);
  const ri = (al_equal(kind, 0n) ? xaCgRegAtom(iexpr, ctx) : null);
  if ((al_equal(kind, 0n) &&
    (!(rs === null)) &&
    numberp(iexpr) &&
    (iexpr >= 0n) &&
    al_truthy(xaI32Fits((iexpr + 14n))))) {
    const m1 = (
      al_truthy(isstr)
        ? mod
        : xaEmit(mod, leaRm(1n, rs, -2n), testRi(1n, 7n), jcc("ne", "rt_bytes_notstr"))
    );
    return cons(
      ctx,
      xaEmit(
        m1,
        movRm(2n, rs, 6n),
        cmpRi(2n, (iexpr + 4n)),
        jcc("b", "rt_prim_oob"),
        movRm32(0n, rs, (iexpr + 14n)),
        shlRi(0n, 3n),
        xaFinishTail(intail, ctx)
      )
    );
  } else if (((al_bool((rs === null)) === null) && (al_bool((ri === null)) === null))) {
    return xaCgInlineBytesAtBody(width, kind, rs, ri, isstr, isidx, intail, ctx, mod);
  } else if ((al_equal(kind, 0n) && (!(rs === null)) && al_truthy(xaAtomInP(iexpr, ctx)))) {
    return xaCgInlineBytesAtBody(width, kind, rs, 0n, isstr, isidx, intail, ctx, xaEmitAtomInto(iexpr, 0n, ctx, mod));
  } else if ((al_equal(kind, 0n) && (!(rs === null)) && al_truthy(xaCgCalleeSavedP(rs)))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgExpr(iexpr, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgInlineBytesAtBody(width, kind, rs, 0n, isstr, isidx, intail, ctx1, tail(r1));
  } else {
    const pr = xaCgPairArgs(sexpr, iexpr, ctx, mod);
    const ctx1 = head(pr);
    return xaCgInlineBytesAtBody(width, kind, 7n, 6n, isstr, isidx, intail, ctx1, tail(pr));
  }
}

/** Emit a slice tag-5 + subtag-200 guard on `rdi` jumping to `rt_err_not_slice` unless statically typed `slice`. */
export function xaCgSlicerefTagChk(isslice: unknown, mod: unknown): unknown {
  if (al_truthy(isslice)) {
    return mod;
  } else {
    return xaEmit(
      mod,
      movRr(0n, 7n),
      andRi(0n, 7n),
      cmpRi(0n, 5n),
      jcc("ne", "rt_err_not_slice"),
      movRm(0n, 7n, -5n),
      andRi(0n, 248n),
      cmpRi(0n, 200n),
      jcc("ne", "rt_err_not_slice")
    );
  }
}

/** Emit a fixnum tag guard on `rsi` for `slice-ref` unless statically proven a fixnum. */
export function xaCgSlicerefIdxChk(isfix: unknown, mod: unknown): unknown {
  if (al_truthy(isfix)) {
    return mod;
  } else {
    const m1 = xaEmit(mod, testRi(6n, 7n));
    return xaEmit(m1, jcc("ne", "rt_prim_oob"));
  }
}

/** Emit Python-style negative-index wraparound and underflow guard for `slice-ref` unless the index is a non-negative literal. */
export function xaCgSlicerefNegAdj(nonneglit: unknown, mod: unknown): unknown {
  if (al_truthy(nonneglit)) {
    return mod;
  } else {
    const lp = xaCmodLabel(".Lp", mod);
    const lpos = head(lp);
    return xaEmit(
      xaEmit(tail(lp), cmpRi(6n, 0n)),
      jcc("ge", lpos),
      addRr(6n, 1n),
      label(lpos),
      cmpRi(6n, 0n),
      jcc("l", "rt_prim_oob")
    );
  }
}

/** Compile `slice-ref` inline by reading the backing string, start offset, and slice length with full bounds checking. */
export function xaCgInlineSlicerefOver(args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const slexpr = head(args);
  const iexpr = nth(1n, args);
  const isslice = al_equal(xaExprType(slexpr, ctx, mod), "slice");
  const isfix = xaExprFixnumP(iexpr, ctx, mod);
  const nonneglit = (numberp(iexpr) ? ((iexpr >= 0n) ? xaFixnumFits(iexpr) : null) : null);
  const pr = xaCgPairArgs(slexpr, iexpr, ctx, mod);
  const ctx1 = head(pr);
  const __th_1 = pr;
  const __th_2 = tail(__th_1);
  const __th_3 = xaCgSlicerefTagChk(isslice, __th_2);
  const __th_4 = xaCgSlicerefIdxChk(isfix, __th_3);
  const __th_5 = xaCmodEmit([36n, 6n, 3n], __th_4);
  const __th_6 = xaCmodEmit([2n, 1n, 7n, 19n], __th_5);
  const __th_7 = xaCgSlicerefNegAdj(nonneglit, __th_6);
  const __th_8 = xaCmodEmit([22n, 6n, 1n], __th_7);
  const __th_9 = xaCmodEmit([5n, "ge", "rt_prim_oob"], __th_8);
  const __th_10 = xaCmodEmit([2n, 2n, 7n, 3n], __th_9);
  const __th_11 = xaCmodEmit([2n, 1n, 7n, 11n], __th_10);
  const __th_12 = xaCmodEmit([14n, 2n, 2n, 14n], __th_11);
  const __th_13 = xaCmodEmit([23n, 2n, 1n], __th_12);
  const __th_14 = xaCmodEmit([40n, 0n, 2n, 6n], __th_13);
  const __th_15 = xaCmodEmit([34n, 0n, 3n], __th_14);
  const __th_16 = xaFinishTail(intail, ctx1, __th_15);
  return cons(ctx1, __th_16);
}

/** Emit a fixnum low-tag check on one register jumping to `rt_err_not_num` unless statically proven a fixnum. */
export function xaCgChkFixReg(reg: unknown, isfix: unknown, mod: unknown): unknown {
  if (al_truthy(isfix)) {
    return mod;
  } else {
    const m1 = xaEmit(mod, testRi(reg, 7n));
    return xaEmit(m1, jcc("ne", "rt_err_not_num"));
  }
}

/** Emit a combined fixnum tag check on `rdi` and `rsi` (`or` + `test`) skipping operands already proven fixnums. */
export function xaCgChkFix2(isf1: unknown, isf2: unknown, mod: unknown): unknown {
  if ((al_truthy(isf1) && al_truthy(isf2))) {
    return mod;
  } else if (al_truthy(isf1)) {
    return xaCgChkFixReg(6n, null, mod);
  } else if (al_truthy(isf2)) {
    return xaCgChkFixReg(7n, null, mod);
  } else {
    return xaEmit(mod, movRr(0n, 7n), orRr(0n, 6n), testRi(0n, 7n), jcc("ne", "rt_err_not_num"));
  }
}

/** Emit fixnum tag checks for binary ALU operands residing in `rax` (0) and `rsi` (6). */
export function xaCgChkFixAlu(isf1: unknown, isf2: unknown, mod: unknown): unknown {
  if ((al_truthy(isf1) && al_truthy(isf2))) {
    return mod;
  } else if (al_truthy(isf1)) {
    return xaCgChkFixReg(6n, null, mod);
  } else if (al_truthy(isf2)) {
    return xaCgChkFixReg(0n, null, mod);
  } else {
    return xaEmit(mod, xaCgChkFixReg(0n, null), xaCgChkFixReg(6n, null));
  }
}

/** Emit a fused branch for `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline fixnum tag guards (erroring on non-fixnums). */
export function xaCgBranchFxCmp(cc: unknown, e1: unknown, e2: unknown, wanttrue: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const jccuse = xaPickCc(cc, wanttrue);
  if (al_truthy(xaSmallFixImmP(e2))) {
    if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
      return xaCgBranchCmpImmFast(jccuse, e1, e2, lbl, ctx, mod);
    } else if (al_truthy(xaO2TypedI64vecrefP(e1, ctx, mod))) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExprFx(e1, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const k8 = (e2 * 8n);
      return cons(ctx1, xaEmit(tail(r1), cmpRi(0n, k8), jcc(jccuse, lbl)));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(e1, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m0 = xaCgChkFixReg(0n, null, tail(r1));
      const k8 = (e2 * 8n);
      return cons(ctx1, xaEmit(m0, cmpRi(0n, k8), jcc(jccuse, lbl)));
    }
  } else {
    const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, mod) : null);
    const usefx2 = xaO2TypedI64vecrefP(e2, ctx, mod);
    const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
    const isf2 = al_or(xaExprFixnumP(e2, ctx, mod), () => usefx2);
    if ((al_truthy(isf1) && al_truthy(isf2) && (usefx1 === null) && (usefx2 === null))) {
      return xaCgBranchCmpFast(jccuse, e1, e2, lbl, ctx, mod);
    } else {
      const pr = xaCgPairArgsFx(e1, e2, ctx, mod);
      return cons(head(pr), xaEmit(tail(pr), xaCgChkFix2(isf1, isf2), cmpRr(7n, 6n), jcc(jccuse, lbl)));
    }
  }
}

/** Compile value-producing `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline tag checks and branchless `cmov`. */
export function xaCgInlineFxcmp(cc: unknown, args: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const e1 = head(args);
  const e2 = nth(1n, args);
  if (al_truthy(xaSmallFixImmP(e2))) {
    if (al_truthy(xaExprFixnumP(e1, ctx, mod))) {
      return xaCgInlineCmpImmFast(cc, e1, e2, intail, ctx, mod);
    } else if (al_truthy(xaO2TypedI64vecrefP(e1, ctx, mod))) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExprFx(e1, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const k8 = (e2 * 8n);
      return cons(ctx1, xaEmit(tail(r1), cmpRi(0n, k8), xaEmitBoolCmov(cc), xaFinishTail(intail, ctx1)));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(e1, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m0 = xaCgChkFixReg(0n, null, tail(r1));
      const k8 = (e2 * 8n);
      return cons(ctx1, xaEmit(m0, cmpRi(0n, k8), xaEmitBoolCmov(cc), xaFinishTail(intail, ctx1)));
    }
  } else {
    const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, mod) : null);
    const usefx2 = xaO2TypedI64vecrefP(e2, ctx, mod);
    const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
    const isf2 = al_or(xaExprFixnumP(e2, ctx, mod), () => usefx2);
    if ((al_truthy(isf1) && al_truthy(isf2) && (usefx1 === null) && (usefx2 === null))) {
      return xaCgInlineCmpFast(cc, e1, e2, intail, ctx, mod);
    } else {
      const pr = xaCgPairArgsFx(e1, e2, ctx, mod);
      const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
      const m1 = xaEmit(m0, cmpRr(7n, 6n));
      const m2 = xaEmitBoolCmov(cc, m1);
      return cons(head(pr), xaFinishTail(intail, head(pr), m2));
    }
  }
}

/** Compile unary `(fx- x)` inline with a fixnum tag check and wrapping `neg rax`. */
export function xaCgInlineFxnegOn(e1: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = xaO2TypedI64vecrefP(e1, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExprFx(e1, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const __th_1 = r1;
  const __th_2 = tail(__th_1);
  const __th_3 = xaCgChkFixReg(0n, isf1, __th_2);
  const __th_4 = xaCmodEmit([61n, 0n], __th_3);
  const __th_5 = xaFinishTail(intail, ctx1, __th_4);
  return cons(ctx1, __th_5);
}

/** Emit a binary fixnum ALU op (`add`/`sub`/`or`/`and`/`xor`) using direct reg-reg or reserved scratch-reg (`r10`/`r9`/`r11`) targeting when safe. */
export function xaCgInlineFxbinAlu(rrop: unknown, comm: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, mod) : null);
  const usefx2 = xaO2TypedI64vecrefP(e2, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const isf2 = al_or(xaExprFixnumP(e2, ctx, mod), () => usefx2);
  const r1 = (al_truthy(comm) ? xaCgRegAtom(e1, ctx) : null);
  const r2 = xaCgRegAtom(e2, ctx);
  if (((al_bool((r2 === null)) === null) &&
    (al_truthy(xaAtomInP(e1, ctx)) ||
      al_truthy(xaCgCalleeSavedP(r2)) ||
      (al_truthy(xaCmodO2P(mod)) && al_truthy(xaCgFxTreeP(e1, ctx, mod)))))) {
    const saved = xaFnctxXfcslot(ctx);
    const ev = (
      al_truthy(xaAtomInP(e1, ctx))
        ? cons(ctx, xaEmitAtomInto(e1, 0n, ctx, mod))
        : (() => {
          const rr = xaCgExprFx(e1, ctx, mod);
          return cons(xaCtxRestoreCar(saved, rr), tail(rr));
        })()
    );
    const ctx1 = head(ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgChkFixReg(0n, isf1, __th_2);
    const __th_4 = xaCgChkFixReg(r2, isf2, __th_3);
    const __th_5 = xaCmodEmit([rrop, 0n, r2], __th_4);
    const __th_6 = xaFinishTail(intail, ctx1, __th_5);
    return cons(ctx1, __th_6);
  } else if ((al_truthy(comm) &&
    (al_bool((r1 === null)) === null) &&
    (al_truthy(xaAtomInP(e2, ctx)) ||
      al_truthy(xaCgCalleeSavedP(r1)) ||
      (al_truthy(xaCmodO2P(mod)) && al_truthy(xaCgFxTreeP(e2, ctx, mod)))))) {
    const saved = xaFnctxXfcslot(ctx);
    const ev = (
      al_truthy(xaAtomInP(e2, ctx))
        ? cons(ctx, xaEmitAtomInto(e2, 0n, ctx, mod))
        : (() => {
          const rr = xaCgExprFx(e2, ctx, mod);
          return cons(xaCtxRestoreCar(saved, rr), tail(rr));
        })()
    );
    const ctx1 = head(ev);
    const __th_1 = ev;
    const __th_2 = tail(__th_1);
    const __th_3 = xaCgChkFixReg(0n, isf2, __th_2);
    const __th_4 = xaCgChkFixReg(r1, isf1, __th_3);
    const __th_5 = xaCmodEmit([rrop, 0n, r1], __th_4);
    const __th_6 = xaFinishTail(intail, ctx1, __th_5);
    return cons(ctx1, __th_6);
  } else if ((al_truthy(xaCmodO2P(mod)) &&
    (xaFnctxXfcleaf(ctx) === null) &&
    (xaAtomInP(e1, ctx) === null) &&
    (xaAtomInP(e2, ctx) === null) &&
    (!(xaCgPickAluTreg(xaFnctxXfcenv(ctx)) === null)) &&
    al_truthy(xaCgFxTreeP(e2, ctx, mod)))) {
    const treg = xaCgPickAluTreg(xaFnctxXfcenv(ctx));
    const saved = xaFnctxXfcslot(ctx);
    const r1ev = xaCgExpr(e1, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1ev);
    const oldenv = xaFnctxXfcenv(ctx1);
    const resctx = xaCtxReserveReg(ctx1, treg);
    const m1 = xaEmit(tail(r1ev), movRr(treg, 0n));
    const r2ev = xaCgExprFx(e2, resctx, m1);
    const ctx2 = xaCtxWithEnv(xaCtxRestoreCar(saved, r2ev), oldenv);
    const m2 = xaCgChkFixReg(0n, isf2, xaCgChkFixReg(treg, xaExprFixnumP(e1, ctx, mod), tail(r2ev)));
    const m3 = (
      al_truthy(comm)
        ? xaCmodEmit([rrop, 0n, treg], m2)
        : xaCmodEmit([rrop, 0n, 6n], xaEmit(xaEmit(m2, movRr(6n, 0n)), movRr(0n, treg)))
    );
    return cons(ctx2, xaFinishTail(intail, ctx2, m3));
  } else {
    const pr = xaCgPairArgsAluFx(e1, e2, ctx, mod);
    const m0 = xaCgChkFixAlu(isf1, isf2, tail(pr));
    const m1 = xaCmodEmit([rrop, 0n, 6n], m0);
    return cons(head(pr), xaFinishTail(intail, head(pr), m1));
  }
}

/** Compile wrapping fixnum `fx+`/`fx-` inline, folding small immediate operands and eliding proven tag checks. */
export function xaCgInlineFxaddsub(rrop: unknown, riop: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgInlineFxRiop(riop, e1, e2, intail, ctx, mod);
  } else if ((al_equal(rrop, 23n) && al_truthy(xaSmallFixImmP(e1)))) {
    return xaCgInlineFxRiop(riop, e2, e1, intail, ctx, mod);
  } else {
    return xaCgInlineFxbinAlu(rrop, al_equal(rrop, 23n), e1, e2, intail, ctx, mod);
  }
}

/** Emit an immediate fixnum arithmetic or bitwise instruction (`add`/`sub`/`and`/`or`/`xor` with `k * 8`), eliding no-op 0. */
export function xaCgInlineFxRiop(riop: unknown, e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = xaO2TypedI64vecrefP(e1, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExprFx(e1, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = xaCgChkFixReg(0n, isf1, tail(r1));
  if ((al_equal(k, 0n) && (!(al_equal(riop, 31n))))) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else {
    const k8 = (k * 8n);
    const m1 = xaCmodEmit([riop, 0n, k8], m0);
    return cons(ctx1, xaFinishTail(intail, ctx1, m1));
  }
}

/** Compile `fxand`/`fxor`/`fxxor` inline on tagged fixnums (low 3 tag bits remain 0) with small-immediate specialization. */
export function xaCgInlineFxbit(rrop: unknown, riop: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaSmallFixImmP(e2))) {
    return xaCgInlineFxRiop(riop, e1, e2, intail, ctx, mod);
  } else if (al_truthy(xaSmallFixImmP(e1))) {
    return xaCgInlineFxRiop(riop, e2, e1, intail, ctx, mod);
  } else {
    return xaCgInlineFxbinAlu(rrop, true, e1, e2, intail, ctx, mod);
  }
}

/** Compile wrapping fixnum `fx*` inline, specializing constant factors or untagging one operand before `imul`. */
export function xaCgInlineFxmulOn(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaMulConstOkP(e2))) {
    return xaCgInlineFxmulConstOn(e1, e2, intail, ctx, mod);
  } else if (al_truthy(xaMulConstOkP(e1))) {
    return xaCgInlineFxmulConstOn(e2, e1, intail, ctx, mod);
  } else {
    const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, mod) : null);
    const usefx2 = xaO2TypedI64vecrefP(e2, ctx, mod);
    const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
    const isf2 = al_or(xaExprFixnumP(e2, ctx, mod), () => usefx2);
    const pr = xaCgPairArgsAluFx(e1, e2, ctx, mod);
    const m0 = xaCgChkFixAlu(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, sarRi(0n, 3n));
    const m2 = xaEmit(m1, imulRr(0n, 6n));
    return cons(head(pr), xaFinishTail(intail, head(pr), m2));
  }
}

/** Compile wrapping `fx*` by a constant using `0`/`1`/`-1`, power-of-two `shl`, `imul-rri`, or 64-bit `imul-rr`. */
export function xaCgInlineFxmulConstOn(e1: unknown, k: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = xaO2TypedI64vecrefP(e1, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExprFx(e1, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = xaCgChkFixReg(0n, isf1, tail(r1));
  if (al_equal(k, 1n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else if (al_equal(k, 0n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, movRi(0n, 0n))));
  } else if (al_equal(k, -1n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, negR(0n))));
  } else {
    const p2 = ((k > 0n) ? xaPow2Exp(k) : null);
    if ((al_bool((p2 === null)) === null)) {
      return cons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, shlRi(0n, p2))));
    } else if (al_truthy(xaI32Fits(k))) {
      return cons(ctx1, xaFinishTail(intail, ctx1, xaEmit(m0, imulRri(0n, 0n, k))));
    } else {
      return cons(ctx1, xaEmit(m0, movRi(1n, k), imulRr(0n, 1n), xaFinishTail(intail, ctx1)));
    }
  }
}

/** Compile `fx/` and `fxmod` inline via power-of-two shift/mask or magic-multiplier division, else calling `rt_b_fx_div`/`mod`. */
export function xaCgInlineFxdivmod(ismod: unknown, e1: unknown, e2: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const isf1 = xaExprFixnumP(e1, ctx, mod);
  const p2 = xaPow2Exp(e2);
  if ((al_bool((p2 === null)) === null)) {
    if (al_truthy(isf1)) {
      return xaCgDivmodPow2Fast(ismod, e1, e2, p2, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(e1, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const __th_1 = r1;
      const __th_2 = tail(__th_1);
      const __th_3 = xaCgChkFixReg(0n, null, __th_2);
      const __th_4 = xaCgDivmodPow2Body(ismod, e2, p2, __th_3);
      const __th_5 = xaFinishTail(intail, ctx1, __th_4);
      return cons(ctx1, __th_5);
    }
  } else if ((numberp(e2) && (e2 >= 1n) && (e2 <= 2147483647n))) {
    if (al_truthy(isf1)) {
      return xaCgDivmodPosconstFast(ismod, e1, e2, intail, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgExpr(e1, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const __th_1 = r1;
      const __th_2 = tail(__th_1);
      const __th_3 = xaCgChkFixReg(0n, null, __th_2);
      const __th_4 = xaCgDivmodPosconstBody(ismod, e2, __th_3);
      const __th_5 = xaFinishTail(intail, ctx1, __th_4);
      return cons(ctx1, __th_5);
    }
  } else if (al_truthy(ismod)) {
    return xaCgFixed2("rt_b_fx_mod", [e1, e2], intail, ctx, mod);
  } else {
    return xaCgFixed2("rt_b_fx_div", [e1, e2], intail, ctx, mod);
  }
}

/** Compile `fxshl` inline via constant `shl` (mod 64) or variable `shl-rcl` (preserving 0 tag bits). */
export function xaCgInlineFxshlOn(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, cmod: unknown): unknown {
  if (numberp(e2)) {
    return xaCgInlineFxshlConstOn(e1, al_mod(e2, 64n), intail, ctx, cmod);
  } else {
    const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, cmod) : null);
    const usefx2 = xaO2TypedI64vecrefP(e2, ctx, cmod);
    const isf1 = al_or(xaExprFixnumP(e1, ctx, cmod), () => usefx1);
    const isf2 = al_or(xaExprFixnumP(e2, ctx, cmod), () => usefx2);
    const pr = xaCgPairArgsFx(e1, e2, ctx, cmod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(1n, 6n));
    const m2 = xaEmit(m1, sarRi(1n, 3n));
    const m3 = xaEmit(m2, movRr(0n, 7n));
    const m4 = xaEmit(m3, shlRcl(0n));
    return cons(head(pr), xaFinishTail(intail, head(pr), m4));
  }
}

/** Emit a constant-shift `fxshl` on a tag-checked fixnum (no-op when shift is 0). */
export function xaCgInlineFxshlConstOn(e1: unknown, sh: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = xaO2TypedI64vecrefP(e1, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExprFx(e1, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = xaCgChkFixReg(0n, isf1, tail(r1));
  if (al_equal(sh, 0n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else {
    const m1 = xaEmit(m0, shlRi(0n, sh));
    return cons(ctx1, xaFinishTail(intail, ctx1, m1));
  }
}

/** Compile arithmetic `fxshr` inline via constant shift or variable untag-shift-retag sequence. */
export function xaCgInlineFxshrOn(e1: unknown, e2: unknown, intail: unknown, ctx: unknown, cmod: unknown): unknown {
  if (numberp(e2)) {
    return xaCgInlineFxshrConstOn(e1, al_mod(e2, 64n), intail, ctx, cmod);
  } else {
    const usefx1 = (al_truthy(xaAtomInP(e2, ctx)) ? xaO2TypedI64vecrefP(e1, ctx, cmod) : null);
    const usefx2 = xaO2TypedI64vecrefP(e2, ctx, cmod);
    const isf1 = al_or(xaExprFixnumP(e1, ctx, cmod), () => usefx1);
    const isf2 = al_or(xaExprFixnumP(e2, ctx, cmod), () => usefx2);
    const pr = xaCgPairArgsFx(e1, e2, ctx, cmod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(1n, 6n));
    const m2 = xaEmit(m1, sarRi(1n, 3n));
    const m3 = xaEmit(m2, movRr(0n, 7n));
    const m4 = xaEmit(m3, sarRi(0n, 3n));
    const m5 = xaEmit(m4, sarRcl(0n));
    const m6 = xaEmit(m5, shlRi(0n, 3n));
    return cons(head(pr), xaFinishTail(intail, head(pr), m6));
  }
}

/** Emit a constant arithmetic right shift on a fixnum using fast shift+mask when `sh <= 60`. */
export function xaCgInlineFxshrConstOn(e1: unknown, sh: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const usefx1 = xaO2TypedI64vecrefP(e1, ctx, mod);
  const isf1 = al_or(xaExprFixnumP(e1, ctx, mod), () => usefx1);
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgExprFx(e1, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const m0 = xaCgChkFixReg(0n, isf1, tail(r1));
  if (al_equal(sh, 0n)) {
    return cons(ctx1, xaFinishTail(intail, ctx1, m0));
  } else if ((sh <= 60n)) {
    return xaCgInlineFxshrFast(sh, ctx1, m0, intail);
  } else {
    return cons(ctx1, xaEmit(m0, sarRi(0n, 3n), sarRi(0n, sh), shlRi(0n, 3n), xaFinishTail(intail, ctx1)));
  }
}

/** Fast path for `(fxshr x sh)` (`1 <= sh <= 60`): shift tagged fixnum directly and clear the low 3 tag bits. */
export function xaCgInlineFxshrFast(sh: unknown, ctx: unknown, mod: unknown, intail: unknown): unknown {
  return cons(ctx, xaEmit(mod, sarRi(0n, sh), andRi(0n, -8n), xaFinishTail(intail, ctx)));
}

/** Check whether a parameter name is still marked true (loop-invariant) in the LICM AVL set. */
export function xaLicmInSetP(nm: unknown, set_2: unknown): unknown {
  const hit = xaAvlGet(nm, set_2);
  return ((al_bool((hit === null)) === null) ? tail(hit) : null);
}

/** Initialize the LICM candidate set with all non-mutable, non-boxed function parameters. */
export function xaLicmInvInit(pnames: unknown, mset: unknown, boxed: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return acc;
  } else {
    const pn = head(pnames);
    if (((xaAvlGet(pn, mset) === null) && (xaAvlGet(pn, boxed) === null))) {
      return xaLicmInvInit(tail(pnames), mset, boxed, xaAvlPut(pn, true, acc));
    } else {
      return xaLicmInvInit(tail(pnames), mset, boxed, acc);
    }
  }
}

/** Remove any parameter from the LICM invariant set whose corresponding argument changes in a self-recursive call. */
export function xaLicmDropSelfArgs(args: unknown, pnames: unknown, shad: unknown, cands: unknown): unknown {
  if ((pnames === null)) {
    return cands;
  } else {
    const pn = head(pnames);
    const a = head(args);
    if ((symbolp(a) && al_equal(String(a), pn) && (xaAvlGet(pn, shad) === null))) {
      return xaLicmDropSelfArgs(tail(args), tail(pnames), shad, cands);
    } else {
      return xaLicmDropSelfArgs(tail(args), tail(pnames), shad, xaAvlPut(pn, null, cands));
    }
  }
}

/** Walk a function body to detect self-recursion and determine which parameters are passed unchanged on every self-call. */
export function xaLicmInvLoop(stk: unknown, fname: unknown, arity: unknown, pnames: unknown, hasTco: unknown, cands: unknown): unknown {
  if ((stk === null)) {
    if (al_truthy(hasTco)) {
      return cands;
    } else {
      return null;
    }
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const shad = tail(top);
    if ((pairp(expr) === null)) {
      return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaLicmInvLoop(xaPushExprsWith(shad, rem, expr), fname, arity, pnames, hasTco, cands);
      } else {
        const hn = String(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
        } else if (al_equal(hn, "let")) {
          if ((pairp(args) && pairp(tail(args)))) {
            const bnds = head(args);
            const s1 = xaPushLetRhss(bnds, shad, rem);
            const nshad = xaSymSetAddList(xaLetBindNames(bnds, null), shad);
            return xaLicmInvLoop(xaPushExprsWith(nshad, s1, tail(args)), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if (al_equal(hn, "let*")) {
          if ((pairp(args) && pairp(tail(args)))) {
            const res = xaO2OrdPushLetstar(head(args), shad, rem);
            return xaLicmInvLoop(xaPushExprsWith(head(res), tail(res), tail(args)), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if (al_equal(hn, "mv-let")) {
          if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
            const s1 = cons(cons(nth(1n, args), shad), rem);
            const nshad = xaSymSetAddList(head(args), shad);
            return xaLicmInvLoop(xaPushExprsWith(nshad, s1, tail(tail(args))), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if (al_equal(hn, "lambda")) {
          if (pairp(args)) {
            const nshad = xaSymSetAddList(head(args), shad);
            return xaLicmInvLoop(xaPushExprsWith(nshad, rem, tail(args)), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if (al_equal(hn, "case")) {
          if (pairp(args)) {
            return xaLicmInvLoop(cons(cons(head(args), shad), xaPushCaseClauses(tail(args), shad, rem)), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if (al_equal(hn, "cond")) {
          return xaLicmInvLoop(xaPushCondClauses(args, shad, rem), fname, arity, pnames, hasTco, cands);
        } else if (al_equal(hn, "__xa_setq")) {
          if ((pairp(args) && pairp(tail(args)))) {
            return xaLicmInvLoop(cons(cons(nth(1n, args), shad), rem), fname, arity, pnames, hasTco, cands);
          } else {
            return xaLicmInvLoop(rem, fname, arity, pnames, hasTco, cands);
          }
        } else if ((al_equal(hn, fname) && (xaAvlGet(hn, shad) === null) && al_equal(xaListLen(args), arity))) {
          const nc = xaLicmDropSelfArgs(args, pnames, shad, cands);
          return xaLicmInvLoop(xaPushExprsWith(shad, rem, args), fname, arity, pnames, true, nc);
        } else {
          return xaLicmInvLoop(xaPushExprsWith(shad, rem, args), fname, arity, pnames, hasTco, cands);
        }
      }
    }
  }
}

/** Identify the set of loop-invariant parameters for a self-TCO function eligible for `-O2` LICM hoisting. */
export function xaLicmInvParams(fname: unknown, pnames: unknown, mset: unknown, boxed: unknown, body: unknown): unknown {
  const init = xaLicmInvInit(pnames, mset, boxed, null);
  if ((init === null)) {
    return null;
  } else {
    return xaLicmInvLoop(xaPushExprsWith(null, null, body), fname, xaListLen(pnames), pnames, null, init);
  }
}

/** Verify an integer subexpression inside an `f64` LICM candidate uses only invariant fixnums and trap-free `fx*` ops. */
export function xaLicmSafeFixLoop(wl: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const expr = head(wl);
    const rem = tail(wl);
    if (numberp(expr)) {
      if (al_truthy(xaFixnumFits(expr))) {
        return xaLicmSafeFixLoop(rem, invset, shad, ctx, mod);
      } else {
        return null;
      }
    } else if (symbolp(expr)) {
      const nm = String(expr);
      if (((xaAvlGet(nm, shad) === null) &&
        al_truthy(xaLicmInSetP(nm, invset)) &&
        al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1n))) {
        return xaLicmSafeFixLoop(rem, invset, shad, ctx, mod);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      if (((!(xaAvlGet(hn, shad) === null)) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
        return null;
      } else {
        const args = tail(expr);
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
          return xaLicmSafeFixLoop(cons(head(args), rem), invset, shad, ctx, mod);
        } else if ((al_equal(argc, 2n) &&
          (al_equal(hn, "fx+") ||
            al_equal(hn, "fx-") ||
            al_equal(hn, "fx*") ||
            al_equal(hn, "fxand") ||
            al_equal(hn, "fxor") ||
            al_equal(hn, "fxxor") ||
            al_equal(hn, "fxshl") ||
            al_equal(hn, "fxshr")))) {
          return xaLicmSafeFixLoop(cons(head(args), cons(nth(1n, args), rem)), invset, shad, ctx, mod);
        } else {
          return null;
        }
      }
    }
  }
}

/** Check whether an expression is a trap-free field read from a loop-invariant, entry-verified raw `f64` struct parameter. */
export function xaLicmVerifiedF64AccP(hname: unknown, args: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  const argc = xaListLen(args);
  if ((al_equal(argc, 1n) && (xaAvlGet(hname, shad) === null))) {
    const accCi = (
      (xaUnshadowedBuiltinP(hname, ctx, mod) === null)
        ? xaF64StructAccIdx(hname, args, ctx, mod)
        : null
    );
    if ((pairp(accCi) && al_eq(head(accCi), sym("raw")))) {
      const s = head(args);
      return (
        symbolp(s)
          ? (
            (xaAvlGet(String(s), shad) === null)
              ? (
                al_truthy(xaLicmInSetP(String(s), invset))
                  ? al_bool((al_bool((xaVerifiedRawStructParamP(s, 120n, tail(accCi), ctx, mod) === null)) === null))
                  : null
              )
              : null
          )
          : null
      );
    } else {
      return null;
    }
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hname, "__xa_raw_f64_ref") ||
      ((al_equal(hname, "vec-ref") || al_equal(hname, "at")) &&
        (xaAvlGet(hname, shad) === null) &&
        al_truthy(xaUnshadowedBuiltinP(hname, ctx, mod)))))) {
    const s = head(args);
    return (
      symbolp(s)
        ? (
          (xaAvlGet(String(s), shad) === null)
            ? (
              al_truthy(xaLicmInSetP(String(s), invset))
                ? al_bool((al_bool((xaVerifiedRawStructParamP(s, 120n, nth(1n, args), ctx, mod) === null)) === null))
                : null
            )
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Verify an `f64` LICM candidate expression is completely trap-free and depends solely on loop-invariant parameters. */
export function xaLicmTrapfreeLoop(wl: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const it = head(wl);
    const rem = tail(wl);
    const expr = head(it);
    const depth = tail(it);
    if ((depth > 7n)) {
      return null;
    } else if (symbolp(expr)) {
      const nm = String(expr);
      if (((xaAvlGet(nm, shad) === null) &&
        al_truthy(xaLicmInSetP(nm, invset)) &&
        al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), "f64"))) {
        return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      const args = tail(expr);
      if (al_truthy(xaLicmVerifiedF64AccP(hn, args, invset, shad, ctx, mod))) {
        return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod);
      } else if (((!(xaAvlGet(hn, shad) === null)) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
        return null;
      } else {
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && al_equal(hn, "f64"))) {
          if (al_truthy(xaLicmSafeFixLoop([head(args)], invset, shad, ctx, mod))) {
            return xaLicmTrapfreeLoop(rem, invset, shad, ctx, mod);
          } else {
            return null;
          }
        } else if ((al_equal(argc, 2n) && (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*")))) {
          if ((depth >= 7n)) {
            return null;
          } else {
            return xaLicmTrapfreeLoop(cons(cons(head(args), depth), cons(cons(nth(1n, args), (depth + 1n)), rem)), invset, shad, ctx, mod);
          }
        } else if (((al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*")) &&
          al_truthy(xaAllF64P(args, ctx, mod)))) {
          if (al_equal(argc, 2n)) {
            if ((depth >= 7n)) {
              return null;
            } else {
              return xaLicmTrapfreeLoop(cons(cons(head(args), depth), cons(cons(nth(1n, args), (depth + 1n)), rem)), invset, shad, ctx, mod);
            }
          } else if (((argc >= 3n) && (al_equal(hn, "+") || al_equal(hn, "*")))) {
            const fop = (al_equal(hn, "+") ? "f64+" : "f64*");
            if (((!(xaAvlGet(fop, shad) === null)) || (xaUnshadowedBuiltinP(fop, ctx, mod) === null))) {
              return null;
            } else {
              const folded = xaF64LeftFold(stringToSymbol(fop), head(args), tail(args));
              return xaLicmTrapfreeLoop(cons(cons(folded, depth), rem), invset, shad, ctx, mod);
            }
          } else {
            return null;
          }
        } else {
          return null;
        }
      }
    }
  }
}

/** Gate checking whether an `f64` subexpression is trap-free, invariant, and unboxable into `xmm12..xmm15` for LICM. */
export function xaLicmHoistableP(expr: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else if ((!(al_equal(xaExprType(expr, ctx, mod), "f64")))) {
    return null;
  } else {
    return (
      al_truthy(xaLicmTrapfreeLoop([cons(expr, 0n)], invset, shad, ctx, mod))
        ? xaF64UnboxableP(expr, ctx, mod, 0n)
        : null
    );
  }
}

/** Check whether an expression is already present in the collected LICM candidate list. */
export function xaLicmCandHasP(expr: unknown, cands: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else if (al_equal(expr, head(head(cands)))) {
    return true;
  } else {
    return xaLicmCandHasP(expr, tail(cands));
  }
}

/** Check whether an AST node is an unshadowed reference to a loop-invariant parameter of the current function. */
export function xaLicmInvParamP(e: unknown, invset: unknown, shad: unknown, ctx: unknown): unknown {
  if ((symbolp(e) === null)) {
    return null;
  } else {
    const nm = String(e);
    return (
      (xaAvlGet(nm, shad) === null)
        ? (
          al_truthy(xaLicmInSetP(nm, invset))
            ? (
              al_bool((al_bool((xaPnamesFindIdx(nm, xaFnctxXfcparams(ctx), 0n) === null)) === null)) &&
              al_equal(xaEnvCountName(nm, xaFnctxXfcenv(ctx), 0n), 1n)
            )
            : null
        )
        : null
    );
  }
}

/** Verify a GPR fixnum LICM candidate uses only constants, invariant fixnum params, and trap-free wrapping `fx*` ops. */
export function xaLicmGprFixLoop(wl: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const it = head(wl);
    const rem = tail(wl);
    const expr = head(it);
    const depth = tail(it);
    if ((depth > 7n)) {
      return null;
    } else if (numberp(expr)) {
      if (al_truthy(xaFixnumFits(expr))) {
        return xaLicmGprFixLoop(rem, invset, shad, ctx, mod);
      } else {
        return null;
      }
    } else if (symbolp(expr)) {
      if ((al_truthy(xaLicmInvParamP(expr, invset, shad, ctx)) &&
        al_equal(xaLexLookup(String(expr), xaFnctxXfcfix(ctx)), 1n))) {
        return xaLicmGprFixLoop(rem, invset, shad, ctx, mod);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      if (((!(xaAvlGet(hn, shad) === null)) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
        return null;
      } else {
        const args = tail(expr);
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
          if ((depth >= 7n)) {
            return null;
          } else {
            return xaLicmGprFixLoop(cons(cons(head(args), (depth + 1n)), rem), invset, shad, ctx, mod);
          }
        } else if ((al_equal(argc, 2n) &&
          (al_equal(hn, "fx+") ||
            al_equal(hn, "fx-") ||
            al_equal(hn, "fx*") ||
            al_equal(hn, "fxand") ||
            al_equal(hn, "fxor") ||
            al_equal(hn, "fxxor") ||
            al_equal(hn, "fxshl") ||
            al_equal(hn, "fxshr")))) {
          if ((depth >= 7n)) {
            return null;
          } else {
            return xaLicmGprFixLoop(cons(cons(head(args), (depth + 1n)), cons(cons(nth(1n, args), (depth + 1n)), rem)), invset, shad, ctx, mod);
          }
        } else {
          return null;
        }
      }
    }
  }
}

/** Check whether a length call on a typed, loop-invariant container parameter is trap-free and hoistable into a GPR. */
export function xaLicmGprLenOkP(hn: unknown, args: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown, hasCfext: unknown): unknown {
  if ((!(al_equal(xaListLen(args), 1n)))) {
    return null;
  } else if (((!(xaAvlGet(hn, shad) === null)) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
    return null;
  } else {
    const p = head(args);
    if ((xaLicmInvParamP(p, invset, shad, ctx) === null)) {
      return null;
    } else {
      const pt = xaExprType(p, ctx, mod);
      if ((!(al_equal(xaLexLookup(String(p), xaFnctxXfcfix(ctx)), pt)))) {
        return null;
      } else if (al_equal(hn, "string-length")) {
        return al_equal(pt, "str");
      } else if (al_equal(hn, "vec-len")) {
        return al_or(xaBoxedVecTypeP(pt, mod), () => (al_equal(pt, "vec") && al_bool((hasCfext === null))));
      } else if (al_equal(hn, "i64-vec-len")) {
        return al_equal(pt, "i64-vec");
      } else if (al_equal(hn, "f32-vec-len")) {
        return al_equal(pt, "f32-vec");
      } else if (al_equal(hn, "i32-vec-len")) {
        return al_equal(pt, "i32-vec");
      } else if (al_equal(hn, "u8-vec-len")) {
        return al_equal(pt, "u8-vec");
      } else if (al_equal(hn, "f64-vec-len")) {
        return (al_equal(pt, "f64-vec") && al_bool((hasCfext === null)));
      } else if (al_equal(hn, "map-len")) {
        return al_equal(pt, "map");
      } else if (al_equal(hn, "slice-len")) {
        return al_equal(pt, "slice");
      } else if (al_equal(hn, "len")) {
        return (
          al_equal(pt, "str")
            ? true
            : al_or(
              xaBoxedVecTypeP(pt, mod),
              () => (
                al_equal(pt, "i64-vec") ||
                (
                  al_equal(pt, "f32-vec") ||
                  (
                    al_equal(pt, "i32-vec") ||
                    (
                      al_equal(pt, "u8-vec") ||
                      (
                        al_equal(pt, "map") ||
                        (
                          al_equal(pt, "slice") ||
                          (al_bool((hasCfext === null)) && (al_equal(pt, "vec") || al_equal(pt, "f64-vec")))
                        )
                      )
                    )
                  )
                )
              )
            )
        );
      } else {
        return null;
      }
    }
  }
}

/** Match a 1-arg inlineable struct getter whose body is a trap-free `vec-ref`/`at` on a boxed struct for GPR LICM. */
export function xaLicmGprAccIdx(hn: unknown, pt: unknown, nf: unknown, mod: unknown): unknown {
  const frec = xaSbGetVal(hn, xaCmodXcmfuns(mod));
  const ihit = xaSbGet(hn, xaCmodXcminline(mod));
  if (((frec === null) || (ihit === null))) {
    return null;
  } else if (((nth(3n, frec) === null) ||
    (!(al_equal(nth(1n, frec), 1n))) ||
    al_truthy(xaFnNeedsRetGuardP(hn, mod)) ||
    al_truthy(xaFnReturnsRawI64P(hn, mod)))) {
    return null;
  } else {
    const fptypes = xaTypFnParams(hn, mod);
    if (((fptypes === null) || (!(al_equal(head(fptypes), pt))))) {
      return null;
    } else {
      const fparams = nth(2n, frec);
      const fbody = nth(3n, frec);
      if (((!(al_equal(xaListLen(fparams), 1n))) || (pairp(fbody) === null) || (!(tail(fbody) === null)))) {
        return null;
      } else {
        const fpname = String(head(fparams));
        const e = head(fbody);
        if (((pairp(e) === null) || (symbolp(head(e)) === null) || (!(al_equal(xaListLen(tail(e)), 2n))))) {
          return null;
        } else {
          const bhn = String(head(e));
          const bargs = tail(e);
          if (((al_equal(bhn, "vec-ref") || al_equal(bhn, "at")) &&
            (!(al_equal(bhn, fpname))) &&
            (xaSbHasP(bhn, xaCmodXcmfuns(mod)) === null) &&
            symbolp(head(bargs)) &&
            al_equal(String(head(bargs)), fpname))) {
            const idx = nth(1n, bargs);
            if ((numberp(idx) && (idx >= 0n) && (idx <= nf))) {
              return idx;
            } else {
              return null;
            }
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Check whether a constant field read or getter call on a typed, loop-invariant boxed struct is hoistable into a GPR. */
export function xaLicmGprStructRefOkP(hn: unknown, args: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  const argc = xaListLen(args);
  if ((al_equal(argc, 2n) && (al_equal(hn, "vec-ref") || al_equal(hn, "at")))) {
    if (((!(xaAvlGet(hn, shad) === null)) || (xaUnshadowedBuiltinP(hn, ctx, mod) === null))) {
      return null;
    } else {
      const p = head(args);
      const idx = nth(1n, args);
      if (((xaLicmInvParamP(p, invset, shad, ctx) === null) || (numberp(idx) === null))) {
        return null;
      } else {
        const pt = xaExprType(p, ctx, mod);
        if (((stringp(pt) === null) || (!(al_equal(xaLexLookup(String(p), xaFnctxXfcfix(ctx)), pt))))) {
          return null;
        } else {
          const nf = xaTypStructNf(pt, mod);
          return (
            numberp(nf) &&
            (
              al_bool((xaRawStructP(pt, mod) === null)) &&
              (al_bool((xaAdtTypeP(pt, mod) === null)) && (al_bool((idx >= 0n)) && al_bool((idx <= nf))))
            )
          );
        }
      }
    }
  } else if ((al_equal(argc, 1n) &&
    (xaAvlGet(hn, shad) === null) &&
    (xaLexLookup(hn, xaFnctxXfcenv(ctx)) === null) &&
    (xaBuiltinInfo(hn) === null))) {
    const p = head(args);
    if ((xaLicmInvParamP(p, invset, shad, ctx) === null)) {
      return null;
    } else {
      const pt = xaExprType(p, ctx, mod);
      if (((stringp(pt) === null) || (!(al_equal(xaLexLookup(String(p), xaFnctxXfcfix(ctx)), pt))))) {
        return null;
      } else {
        const nf = xaTypStructNf(pt, mod);
        if (((numberp(nf) === null) || al_truthy(xaRawStructP(pt, mod)) || al_truthy(xaAdtTypeP(pt, mod)))) {
          return null;
        } else {
          return al_bool((!(xaLicmGprAccIdx(hn, pt, nf, mod) === null)));
        }
      }
    }
  } else {
    return null;
  }
}

/** Check whether an argument to a pure hoistable call is a loop-invariant parameter or a compile-time literal. */
export function xaLicmArgInvOrLitP(a: unknown, invset: unknown, shad: unknown, ctx: unknown): unknown {
  if (al_truthy(xaLicmInvParamP(a, invset, shad, ctx))) {
    return true;
  } else if ((numberp(a) && al_truthy(xaFixnumFits(a)))) {
    return true;
  } else if (((a === null) || stringp(a))) {
    return true;
  } else if (symbolp(a)) {
    const nm = String(a);
    return (
      (al_equal(nm, "nil") || al_equal(nm, "t")) &&
      (
        al_bool((xaAvlGet(nm, shad) === null)) &&
        al_bool((xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null))
      )
    );
  } else {
    return (
      pairp(a) &&
      (
        symbolp(head(a)) &&
        (al_equal(String(head(a)), "quote") && (pairp(tail(a)) && al_bool((tail(tail(a)) === null))))
      )
    );
  }
}

/** Check that every argument in a list is a loop-invariant parameter or literal for LICM pure-call hoisting. */
export function xaLicmArgsInvOrLitP(args: unknown, invset: unknown, shad: unknown, ctx: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaLicmArgInvOrLitP(head(args), invset, shad, ctx))) {
    return xaLicmArgsInvOrLitP(tail(args), invset, shad, ctx);
  } else {
    return null;
  }
}

/** Check whether an expression is an unquoted or quoted integer literal that fits in a tagged fixnum. */
export function xaLicmFixnumLitP(a: unknown): unknown {
  if (numberp(a)) {
    return xaFixnumFits(a);
  } else {
    return (
      pairp(a)
        ? (
          symbolp(head(a))
            ? (
              al_equal(String(head(a)), "quote")
                ? (
                  pairp(tail(a))
                    ? ((tail(tail(a)) === null) ? (numberp(nth(1n, a)) ? xaFixnumFits(nth(1n, a)) : null) : null)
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

/** Verify an argument to a hoistable pure call is either a fixnum literal or an unshadowed fixnum-typed local. */
export function xaLicmVerifiedFixnumArgP(a: unknown, shad: unknown, ctx: unknown): unknown {
  if (al_truthy(xaLicmFixnumLitP(a))) {
    return true;
  } else if (symbolp(a)) {
    const nm = String(a);
    return (
      al_bool((xaAvlGet(nm, shad) === null)) &&
      (
        al_bool((!(xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null))) &&
        al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1n)
      )
    );
  } else {
    return null;
  }
}

/** Match a quoted datum against a callee parameter's declared type (`list`, `str`, `sym`, `pair`) for LICM safety. */
export function xaLicmQvalMatchesPtypeP(qv: unknown, pt: unknown): unknown {
  if ((qv === null)) {
    return al_equal(pt, "list");
  } else if (stringp(qv)) {
    return al_equal(pt, "str");
  } else if (symbolp(qv)) {
    return al_equal(pt, "sym");
  } else if (pairp(qv)) {
    return (al_equal(pt, "pair") || al_equal(pt, "list"));
  } else {
    return null;
  }
}

/** Check whether a local variable's static type satisfies a callee parameter's declared type (handling `vec`/`list` subtypes). */
export function xaLicmLocalTypeMatchesP(lt: unknown, pt: unknown, mod: unknown): unknown {
  if (al_equal(lt, pt)) {
    return true;
  } else if (al_equal(pt, "vec")) {
    return al_or(xaBoxedVecTypeP(lt, mod), () => xaRawStructP(lt, mod));
  } else if (al_equal(pt, "list")) {
    return al_equal(lt, "pair");
  } else {
    return null;
  }
}

/** Verify a call argument statically satisfies a callee parameter type so a hoisted total call cannot fail entry guards. */
export function xaLicmArgMatchesPtypeP(arg: unknown, pt: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return true;
  } else if (al_equal(pt, 1n)) {
    return xaLicmVerifiedFixnumArgP(arg, shad, ctx);
  } else if ((stringp(pt) === null)) {
    return null;
  } else if ((arg === null)) {
    return al_equal(pt, "list");
  } else if (stringp(arg)) {
    return al_equal(pt, "str");
  } else if (symbolp(arg)) {
    const nm = String(arg);
    if ((al_equal(nm, "nil") &&
      (xaAvlGet(nm, shad) === null) &&
      (xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null))) {
      return al_equal(pt, "list");
    } else {
      return (
        (xaAvlGet(nm, shad) === null)
          ? (
            (!(xaLexLookup(nm, xaFnctxXfcenv(ctx)) === null))
              ? xaLicmLocalTypeMatchesP(xaLexLookup(nm, xaFnctxXfcfix(ctx)), pt, mod)
              : null
          )
          : null
      );
    }
  } else if ((pairp(arg) && symbolp(head(arg)))) {
    const hn = String(head(arg));
    if (al_equal(hn, "__xa_vec_lit")) {
      return al_equal(pt, "vec");
    } else if ((al_equal(hn, "quote") && pairp(tail(arg)) && (tail(tail(arg)) === null))) {
      return xaLicmQvalMatchesPtypeP(nth(1n, arg), pt);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verify every argument of a candidate pure call satisfies the callee's declared parameter types. */
export function xaLicmCallArgsMatchPtypesP(args: unknown, ptypes: unknown, shad: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const pt = ((ptypes === null) ? 0n : head(ptypes));
    const rpt = ((ptypes === null) ? null : tail(ptypes));
    if (al_truthy(xaLicmArgMatchesPtypeP(head(args), pt, shad, ctx, mod))) {
      return xaLicmCallArgsMatchPtypesP(tail(args), rpt, shad, ctx, mod);
    } else {
      return null;
    }
  }
}

/** Return the type of a scalar, total, non-allocating call whose arguments are safe to hoist. */
export function xaLicmPureCallType(hn: unknown, args: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown, hasCfext: unknown, hasXmm: unknown): unknown {
  if ((al_truthy(hasCfext) ||
    al_truthy(hasXmm) ||
    al_truthy(xaCmodSandboxP(mod)) ||
    (!(xaCmodXcmprof(mod) === null)) ||
    al_truthy(xaTraceActiveP(mod)))) {
    return null;
  } else if ((al_equal(hn, xaFnctxXfcfn(ctx)) ||
    (!(xaAvlGet(hn, shad) === null)) ||
    (!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) === null)))) {
    return null;
  } else {
    const frec = xaSbGetVal(hn, xaCmodXcmfuns(mod));
    if ((frec === null)) {
      return null;
    } else if (((!(al_equal(xaListLen(args), nth(1n, frec)))) ||
      (xaO2FnPureP(hn, mod) === null) ||
      (xaO2FnNoallocP(hn, mod) === null))) {
      return null;
    } else {
      const uhit = xaSbGet(hn, xaCmodUtbl(mod));
      if (((!(uhit === null)) && (!(tail(uhit) === null)))) {
        return null;
      } else if ((xaLicmArgsInvOrLitP(args, invset, shad, ctx) === null)) {
        return null;
      } else if (((xaO2FnTotalP(hn, mod) === null) ||
        (xaLicmCallArgsMatchPtypesP(args, xaTypFnParams(hn, mod), shad, ctx, mod) === null) ||
        (xaO2CalleeSingleRetP(hn, mod) === null))) {
        return null;
      } else if (al_truthy(xaFnReturnsRawI64P(hn, mod))) {
        return null;
      } else {
        const rt = xaTypFnRet(hn, mod);
        if (al_equal(rt, "f64")) {
          return null;
        } else if ((rt === null)) {
          return 0n;
        } else {
          return rt;
        }
      }
    }
  }
}

/** Classify an expression as a hoistable GPR LICM candidate (length, invariant fixnum expr, struct field read, or pure call). */
export function xaLicmGprCandType(expr: unknown, invset: unknown, shad: unknown, ctx: unknown, mod: unknown, hasCfext: unknown, hasXmm: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = String(head(expr));
    const args = tail(expr);
    if (al_truthy(xaLicmGprLenOkP(hn, args, invset, shad, ctx, mod, hasCfext))) {
      return 1n;
    } else if (al_truthy(xaLicmGprFixLoop([cons(expr, 0n)], invset, shad, ctx, mod))) {
      return 1n;
    } else if (al_truthy(xaLicmGprStructRefOkP(hn, args, invset, shad, ctx, mod))) {
      return xaExprType(expr, ctx, mod);
    } else {
      return xaLicmPureCallType(hn, args, invset, shad, ctx, mod, hasCfext, hasXmm);
    }
  }
}

/** Push a reversed list of expressions onto the LICM collection worklist preserving left-to-right execution order. */
export function xaLicmPushSeqRev(rxs: unknown, shad: unknown, stk: unknown): unknown {
  if ((rxs === null)) {
    return stk;
  } else {
    return xaLicmPushSeqRev(tail(rxs), shad, cons(cons(head(rxs), shad), stk));
  }
}

/** Push a sequence of expressions onto the LICM worklist with shared lexical shadowing. */
export function xaLicmPushSeq(xs: unknown, shad: unknown, stk: unknown): unknown {
  return xaLicmPushSeqRev(reverse(xs), shad, stk);
}

/** Collect parallel `let` RHS expressions in reverse order for pushing onto the LICM worklist. */
export function xaLicmLetRhssRev(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return acc;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      return xaLicmLetRhssRev(tail(bnds), cons(nth(1n, b), acc));
    } else {
      return xaLicmLetRhssRev(tail(bnds), acc);
    }
  }
}

/** Collect `let*` RHS expressions paired with their incrementally shadowed sets in reverse order for LICM traversal. */
export function xaLicmLetstarRev(bnds: unknown, shad: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return cons(shad, acc);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const nacc = cons(cons(nth(1n, b), shad), acc);
      const nshad = (symbolp(head(b)) ? xaAvlPut(String(head(b)), true, shad) : shad);
      return xaLicmLetstarRev(tail(bnds), nshad, nacc);
    } else {
      return xaLicmLetstarRev(tail(bnds), shad, acc);
    }
  }
}

/** Push `(expr . shad)` pairs onto the LICM worklist in evaluation order. */
export function xaLicmPushPairs(ps: unknown, stk: unknown): unknown {
  if ((ps === null)) {
    return stk;
  } else {
    const p = head(ps);
    return xaLicmPushPairs(tail(ps), cons(p, stk));
  }
}

/** Push `case` clause bodies onto the LICM worklist. */
export function xaLicmPushCaseRev(rcls: unknown, shad: unknown, stk: unknown): unknown {
  if ((rcls === null)) {
    return stk;
  } else {
    const cl = head(rcls);
    const ns = (pairp(cl) ? xaLicmPushSeq(tail(cl), shad, stk) : stk);
    return xaLicmPushCaseRev(tail(rcls), shad, ns);
  }
}

/** Push `cond` clause expressions onto the LICM worklist. */
export function xaLicmPushCondRev(rcls: unknown, shad: unknown, stk: unknown): unknown {
  if ((rcls === null)) {
    return stk;
  } else {
    const cl = head(rcls);
    const ns = (pairp(cl) ? xaLicmPushSeq(cl, shad, stk) : stk);
    return xaLicmPushCondRev(tail(rcls), shad, ns);
  }
}

/** Descend through expression positions while preserving lexical scopes and excluding syntax data. */
export function xaLicmPushForm(hn: unknown, args: unknown, shad: unknown, rem: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return rem;
  } else if (al_equal(hn, "let")) {
    const bnds = head(args);
    const nshad = xaSymSetAddList(xaLetBindNames(bnds, null), shad);
    const s1 = xaLicmPushSeq(tail(args), nshad, rem);
    return xaLicmPushSeqRev(xaLicmLetRhssRev(bnds, null), shad, s1);
  } else if (al_equal(hn, "let*")) {
    const res = xaLicmLetstarRev(head(args), shad, null);
    return xaLicmPushPairs(tail(res), xaLicmPushSeq(tail(args), head(res), rem));
  } else if (al_equal(hn, "mv-let")) {
    const nshad = xaSymSetAddList(head(args), shad);
    const s1 = xaLicmPushSeq(tail(tail(args)), nshad, rem);
    return cons(cons(nth(1n, args), shad), s1);
  } else if (al_equal(hn, "lambda")) {
    const nshad = xaSymSetAddList(xaParamNamesList(head(args), null), shad);
    return xaLicmPushSeq(tail(args), nshad, rem);
  } else if (al_equal(hn, "case")) {
    return cons(cons(head(args), shad), xaLicmPushCaseRev(reverse(tail(args)), shad, rem));
  } else if (al_equal(hn, "cond")) {
    return xaLicmPushCondRev(reverse(args), shad, rem);
  } else if ((al_equal(hn, "__xa_uniq") || al_equal(hn, "__xa_setq"))) {
    if (pairp(tail(args))) {
      return cons(cons(nth(1n, args), shad), rem);
    } else {
      return rem;
    }
  } else {
    return xaLicmPushSeq(args, shad, rem);
  }
}

/** Collect trap-free, single-value expressions for the self-TCO preheader. */
export function xaLicmCollectLoop(stk: unknown, invset: unknown, ctx: unknown, mod: unknown, hasXmm: unknown, hasCfext: unknown, nf64: unknown, ngpr: unknown, cands: unknown): unknown {
  if (((stk === null) || (((hasXmm === null) || (nf64 >= 4n)) && (ngpr >= 6n)))) {
    return reverse(cands);
  } else {
    const expr = head(head(stk));
    const shad = tail(head(stk));
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands);
    } else if ((symbolp(head(expr)) === null)) {
      return xaLicmCollectLoop(xaLicmPushSeq(expr, shad, rem), invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands);
    } else if ((al_truthy(hasXmm) && (nf64 < 4n) && al_truthy(xaLicmHoistableP(expr, invset, shad, ctx, mod)))) {
      if (al_truthy(xaLicmCandHasP(expr, cands))) {
        return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands);
      } else {
        return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, (nf64 + 1n), ngpr, cons([expr, 3n, 0n, "f64"], cands));
      }
    } else {
      const gty = ((ngpr < 6n) ? xaLicmGprCandType(expr, invset, shad, ctx, mod, hasCfext, hasXmm) : null);
      if ((gty === null)) {
        return xaLicmCollectLoop(xaLicmPushForm(String(head(expr)), tail(expr), shad, rem), invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands);
      } else if (al_truthy(xaLicmCandHasP(expr, cands))) {
        return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, ngpr, cands);
      } else {
        return xaLicmCollectLoop(rem, invset, ctx, mod, hasXmm, hasCfext, nf64, (ngpr + 1n), cons([expr, 1n, 0n, gty], cands));
      }
    }
  }
}

/** Entry point collecting hoistable `f64` (XMM) and GPR loop-invariant expressions for a self-TCO function. */
export function xaLicmCollectCands(body: unknown, invset: unknown, ctx: unknown, mod: unknown): unknown {
  const parlocs = xaFnctxXfcparlocs(ctx);
  const hasXmm = xaParlocsHasKind3P(parlocs);
  const hasCfext = xaParlocsHasExtNonleafP(parlocs, null, null);
  return xaLicmCollectLoop(xaLicmPushSeq(body, null, null), invset, ctx, mod, hasXmm, hasCfext, 0n, 0n, null);
}

/** Verify no symbol occurring inside a candidate expression is shadowed at a substitution site. */
export function xaLicmAllSymsUnshadLoop(wl: unknown, shad: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const e = head(wl);
    const rem = tail(wl);
    if (symbolp(e)) {
      if ((xaAvlGet(String(e), shad) === null)) {
        return xaLicmAllSymsUnshadLoop(rem, shad);
      } else {
        return null;
      }
    } else if (pairp(e)) {
      if ((symbolp(head(e)) && al_equal(String(head(e)), "quote"))) {
        return xaLicmAllSymsUnshadLoop(rem, shad);
      } else {
        return xaLicmAllSymsUnshadLoop(xaRevPrepend(e, rem), shad);
      }
    } else {
      return xaLicmAllSymsUnshadLoop(rem, shad);
    }
  }
}

/** Check whether a symbol name starts with the reserved `__xa_licm_` synthetic binding prefix. */
export function xaStrIsLicmP(s: unknown): unknown {
  if ((al_len(s) < 10n)) {
    return null;
  } else {
    return al_equal(al_sub(stringDowncase(s), 0n, 10n), "__xa_licm_");
  }
}

/** Check whether any name in a string list collides with the reserved `__xa_licm_` prefix. */
export function xaStrListMentionsLicmP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaStrIsLicmP(head(xs)))) {
    return true;
  } else {
    return xaStrListMentionsLicmP(tail(xs));
  }
}

/** Iteratively scan an S-expression for any occurrence of a `__xa_licm_*` symbol. */
export function xaExprMentionsLicmLoop(wl: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const e = head(wl);
    const rem = tail(wl);
    if (symbolp(e)) {
      if (al_truthy(xaStrIsLicmP(String(e)))) {
        return true;
      } else {
        return xaExprMentionsLicmLoop(rem);
      }
    } else if (pairp(e)) {
      return xaExprMentionsLicmLoop(cons(head(e), cons(tail(e), rem)));
    } else {
      return xaExprMentionsLicmLoop(rem);
    }
  }
}

/** Guard checking whether user source already mentions any `__xa_licm_*` identifier before LICM runs. */
export function xaExprMentionsLicmP(expr: unknown): unknown {
  return xaExprMentionsLicmLoop([expr]);
}

/** Match an AST subexpression against hoisted LICM candidates (respecting shadowing) and return its synthetic `__xa_licm_N` symbol. */
export function xaLicmFindCand(expr: unknown, cands: unknown, idx: unknown, shad: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else if ((al_equal(expr, head(cands)) && al_truthy(xaLicmAllSymsUnshadLoop([expr], shad)))) {
    const nm = ("__xa_licm_" + String(idx));
    if ((xaAvlGet(nm, shad) === null)) {
      return stringToSymbol(nm);
    } else {
      return null;
    }
  } else {
    return xaLicmFindCand(expr, tail(cands), (idx + 1n), shad);
  }
}

/** CPS-style tail-recursive helper substituting LICM candidates across a list of expressions. */
export function xaLicmSubstList(xs: unknown, shad: unknown, kstk: unknown, cands: unknown): unknown {
  if ((xs === null)) {
    return xaLicmSubstCont(null, kstk, cands);
  } else {
    return xaLicmSubstEval(head(xs), shad, cons([0n, null, tail(xs), shad], kstk), cands);
  }
}

/** CPS-style helper substituting LICM candidates across `case` clause bodies while leaving datum heads untouched. */
export function xaLicmSubstClauses(cls: unknown, shad: unknown, kstk: unknown, cands: unknown): unknown {
  if ((cls === null)) {
    return xaLicmSubstCont(null, kstk, cands);
  } else {
    const cl0 = head(cls);
    return xaLicmSubstList(tail(cl0), shad, cons([4n, null, tail(cls), head(cl0), shad], kstk), cands);
  }
}

/** CPS-style helper substituting LICM candidates in `let`/`let*` bindings and bodies while tracking lexical shadowing. */
export function xaLicmSubstLet(hd: unknown, args: unknown, shad: unknown, kstk: unknown, cands: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  if ((bnds === null)) {
    return xaLicmSubstList(body, shad, cons([1n, [hd, null]], kstk), cands);
  } else {
    const b0 = head(bnds);
    const isstar = al_equal(String(hd), "let*");
    return xaLicmSubstEval(nth(1n, b0), shad, cons([2n, hd, null, tail(bnds), body, head(b0), shad, isstar], kstk), cands);
  }
}

/** CPS-style helper substituting LICM candidates across `cond` clauses. */
export function xaLicmSubstCond(hd: unknown, args: unknown, shad: unknown, kstk: unknown, cands: unknown): unknown {
  if ((args === null)) {
    return xaLicmSubstCont([hd], kstk, cands);
  } else {
    return xaLicmSubstList(head(args), shad, cons([3n, null, tail(args), shad], kstk), cands);
  }
}

/** CPS-style AST rewriter replacing every unshadowed occurrence of a hoisted LICM expression with its `__xa_licm_N` temp symbol. */
export function xaLicmSubstEval(expr: unknown, shad: unknown, kstk: unknown, cands: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaLicmSubstCont(expr, kstk, cands);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaLicmSubstList(expr, shad, kstk, cands);
    } else {
      const hn = String(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaLicmSubstCont(expr, kstk, cands);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if ((pairp(args) && pairp(tail(args)))) {
          return xaLicmSubstLet(hd, args, shad, kstk, cands);
        } else {
          return xaLicmSubstCont(expr, kstk, cands);
        }
      } else if (al_equal(hn, "cond")) {
        return xaLicmSubstCond(hd, args, shad, kstk, cands);
      } else if (al_equal(hn, "mv-let")) {
        if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
          return xaLicmSubstEval(nth(1n, args), shad, cons([6n, hd, head(args), tail(tail(args)), xaSymSetAddList(head(args), shad)], kstk), cands);
        } else {
          return xaLicmSubstCont(expr, kstk, cands);
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(args)) {
          const nshad = xaSymSetAddList(head(args), shad);
          return xaLicmSubstList(tail(args), nshad, cons([1n, [hd, head(args)]], kstk), cands);
        } else {
          return xaLicmSubstCont(expr, kstk, cands);
        }
      } else if (al_equal(hn, "__xa_setq")) {
        if ((pairp(args) && pairp(tail(args)))) {
          return xaLicmSubstList(tail(args), shad, cons([1n, [hd, head(args)]], kstk), cands);
        } else {
          return xaLicmSubstCont(expr, kstk, cands);
        }
      } else if (al_equal(hn, "case")) {
        if ((pairp(args) && pairp(tail(args)))) {
          return xaLicmSubstEval(head(args), shad, cons([5n, hd, tail(args), shad], kstk), cands);
        } else {
          return xaLicmSubstCont(expr, kstk, cands);
        }
      } else {
        const hit = xaLicmFindCand(expr, cands, 0n, shad);
        if ((al_bool((hit === null)) === null)) {
          return xaLicmSubstCont(hit, kstk, cands);
        } else {
          return xaLicmSubstList(args, shad, cons([8n, hd], kstk), cands);
        }
      }
    }
  }
}

/** Continuation dispatcher for the tail-recursive CPS LICM AST substitution pass. */
export function xaLicmSubstCont(val: unknown, kstk: unknown, cands: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaLicmSubstCont(reverse(ndone), rem, cands);
      } else {
        return xaLicmSubstEval(head(todo), nth(3n, fr), cons([0n, ndone, tail(todo), nth(3n, fr)], rem), cands);
      }
    } else if (al_equal(kind, 1n)) {
      return xaLicmSubstCont(xaAppendFast(nth(1n, fr), val), rem, cands);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const bvar = nth(5n, fr);
      const ndone = cons([bvar, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const cshad = nth(6n, fr);
      const isstar = nth(7n, fr);
      const nshad = (al_truthy(isstar) ? xaAvlPut(String(bvar), true, cshad) : cshad);
      if ((btodo === null)) {
        const rbnds = reverse(ndone);
        const fshad = (al_truthy(isstar) ? nshad : xaSymSetAddList(xaO2LetBndNames(rbnds, null), cshad));
        return xaLicmSubstList(body, fshad, cons([1n, [hd, rbnds]], rem), cands);
      } else {
        const bn = head(btodo);
        return xaLicmSubstEval(nth(1n, bn), nshad, cons([2n, hd, ndone, tail(btodo), body, head(bn), nshad, isstar], rem), cands);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaLicmSubstCont(cons(sym("cond"), reverse(ndone)), rem, cands);
      } else {
        return xaLicmSubstList(head(todo), nth(3n, fr), cons([3n, ndone, tail(todo), nth(3n, fr)], rem), cands);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaLicmSubstCont(reverse(ndone), rem, cands);
      } else {
        const nxt = head(todo);
        return xaLicmSubstList(tail(nxt), nth(4n, fr), cons([4n, ndone, tail(todo), head(nxt), nth(4n, fr)], rem), cands);
      }
    } else if (al_equal(kind, 5n)) {
      return xaLicmSubstClauses(nth(2n, fr), nth(3n, fr), cons([1n, [nth(1n, fr), val]], rem), cands);
    } else if (al_equal(kind, 6n)) {
      return xaLicmSubstList(nth(3n, fr), nth(4n, fr), cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem), cands);
    } else {
      return xaLicmSubstCont(cons(nth(1n, fr), val), rem, cands);
    }
  }
}

/** Rewrite a function body sequence by replacing all hoisted LICM candidate expressions with their synthetic temp variables. */
export function xaLicmSubstSeq(xs: unknown, cands: unknown): unknown {
  return xaLicmSubstList(xs, null, null, cands);
}

/** Assign hoisted LICM candidates to unboxed `xmm12..xmm15` registers (`kind 3`) or dedicated frame spill slots (`kind 1`). */
export function xaLicmAssignLocs(cands: unknown, fidx: unknown, ctx: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return cons(reverse(acc), ctx);
  } else {
    const it = head(cands);
    const expr = nth(0n, it);
    const kind = nth(1n, it);
    const ty = nth(3n, it);
    if (al_equal(kind, 3n)) {
      const loc = [3n, (12n + fidx), 0n];
      return xaLicmAssignLocs(tail(cands), (fidx + 1n), ctx, cons([expr, 3n, loc, ty], acc));
    } else {
      const sp = xaCtxAllocSlot(ctx);
      const loc = [1n, head(sp), 0n];
      return xaLicmAssignLocs(tail(cands), fidx, tail(sp), cons([expr, 1n, loc, ty], acc));
    }
  }
}

/** Project the original candidate expressions from the location-assigned LICM descriptor list. */
export function xaLicmExtractExprs(acands: unknown, acc: unknown): unknown {
  if ((acands === null)) {
    return reverse(acc);
  } else {
    return xaLicmExtractExprs(tail(acands), cons(head(head(acands)), acc));
  }
}

/** Emit loop-preheader code evaluating each hoisted LICM candidate once into its assigned `xmm12..15` register or frame slot. */
export function xaLicmEmitPreheader(cands: unknown, saved: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cands === null)) {
    return cons(ctx, mod);
  } else {
    const it = head(cands);
    const expr = nth(0n, it);
    const kind = nth(1n, it);
    const loc = nth(2n, it);
    if (al_equal(kind, 3n)) {
      const r1 = xaCgF64Unboxed(expr, 0n, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), movsdXx(nth(1n, loc), 0n));
      return xaLicmEmitPreheader(tail(cands), saved, ctx1, m1);
    } else {
      const r1 = xaCgExpr(expr, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), movMr(5n, xaSlotOff(nth(1n, loc)), 0n));
      return xaLicmEmitPreheader(tail(cands), saved, ctx1, m1);
    }
  }
}

/** Register hoisted `__xa_licm_N` synthetic variables, their static types, and derived BCE facts into the loop body context. */
export function xaLicmBindCtx(acands: unknown, idx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((acands === null)) {
    return ctx;
  } else {
    const it = head(acands);
    const expr = nth(0n, it);
    const loc = nth(2n, it);
    const ty = nth(3n, it);
    const nm = ("__xa_licm_" + String(idx));
    const nenv = cons(cons(nm, loc), xaFnctxXfcenv(ctx));
    const nfix0 = cons(cons(nm, ty), xaFnctxXfcfix(ctx));
    const nfix = xaBceAddBnd(nm, loc, expr, ctx, nenv, nfix0, mod);
    const ctx1 = xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix);
    return xaLicmBindCtx(tail(acands), (idx + 1n), ctx1, mod);
  }
}

/** Match a counted-loop induction update `(+ i 1)`/`(fx+ i 1)` (`+1`) or `(- i 1)`/`(fx- i 1)` (`-1`). */
export function xaO2UnrollStepDir(expr: unknown, iname: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const op = String(head(expr));
    const args = tail(expr);
    if (((!(al_equal(xaListLen(args), 2n))) || (xaUnshadowedBuiltinP(op, ctx, mod) === null))) {
      return null;
    } else if ((al_equal(op, "fx+") || al_equal(op, "+"))) {
      if (((al_truthy(xaO2IsVarP(head(args), iname)) && al_equal(nth(1n, args), 1n)) ||
        (al_equal(head(args), 1n) && al_truthy(xaO2IsVarP(nth(1n, args), iname))))) {
        return 1n;
      } else {
        return null;
      }
    } else if (((al_equal(op, "fx-") || al_equal(op, "-")) &&
      al_truthy(xaO2IsVarP(head(args), iname)) &&
      al_equal(nth(1n, args), 1n))) {
      return -1n;
    } else {
      return null;
    }
  }
}

/** Derive the iteration direction (`+1` upward, `-1` downward) implied by a loop-exit fixnum comparison. */
export function xaO2UnrollCmpDir(op: unknown, wanttrue: unknown, e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  const isfx = (al_equal(op, "fx<") || (al_equal(op, "fx>") || (al_equal(op, "fx<=") || al_equal(op, "fx>="))));
  const isgen = (al_equal(op, "<") || (al_equal(op, ">") || (al_equal(op, "<=") || al_equal(op, ">="))));
  if (((isfx === null) &&
    ((isgen === null) ||
      (xaExprFixnumP(e1, ctx, mod) === null) ||
      (xaExprFixnumP(e2, ctx, mod) === null)))) {
    return null;
  } else if ((al_equal(op, "fx>=") || al_equal(op, ">="))) {
    if ((wanttrue === null)) {
      return 1n;
    } else {
      return null;
    }
  } else if ((al_equal(op, "fx<") || al_equal(op, "<"))) {
    if (al_truthy(wanttrue)) {
      return 1n;
    } else {
      return null;
    }
  } else if ((al_equal(op, "fx<=") || al_equal(op, "<="))) {
    if ((wanttrue === null)) {
      return -1n;
    } else {
      return null;
    }
  } else if (((al_equal(op, "fx>") || al_equal(op, ">")) && al_truthy(wanttrue))) {
    return -1n;
  } else {
    return null;
  }
}

/** Flip a comparison operator name when swapping operands to normalize `(cmp lim i)` into `(cmp i lim)`. */
export function xaO2UnrollFlipOp(op: unknown): unknown {
  if (al_equal(op, "fx>=")) {
    return "fx<=";
  } else if (al_equal(op, "fx<=")) {
    return "fx>=";
  } else if (al_equal(op, "fx<")) {
    return "fx>";
  } else if (al_equal(op, "fx>")) {
    return "fx<";
  } else if (al_equal(op, ">=")) {
    return "<=";
  } else if (al_equal(op, "<=")) {
    return ">=";
  } else if (al_equal(op, "<")) {
    return ">";
  } else if (al_equal(op, ">")) {
    return "<";
  } else {
    return null;
  }
}

/** Verify a loop index or bound variable is an unshadowed, fixnum-typed function parameter and return its location. */
export function xaO2UnrollParamLoc(nm: unknown, ctx: unknown): unknown {
  const pidx = xaPnamesFindIdx(nm, xaFnctxXfcparams(ctx), 0n);
  if ((pidx === null)) {
    return null;
  } else if ((!(al_equal(xaEnvCountName(nm, xaFnctxXfcenv(ctx), 0n), 1n)))) {
    return null;
  } else if ((!(al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), 1n)))) {
    return null;
  } else {
    const parloc = nth(pidx, xaFnctxXfcparlocs(ctx));
    const curloc = xaLexLookup(nm, xaFnctxXfcenv(ctx));
    if (((curloc === null) || (!(al_truthy(xaLocEqP(curloc, parloc)))))) {
      return null;
    } else {
      return curloc;
    }
  }
}

/** Validate that a loop bound is either an invariant fixnum parameter or a small immediate safe to offset by `+/- 4`. */
export function xaO2UnrollLimOk(limexpr: unknown, iname: unknown, selfargs: unknown, ctx: unknown): unknown {
  if (symbolp(limexpr)) {
    const lname = String(limexpr);
    if (al_equal(lname, iname)) {
      return null;
    } else {
      const lloc = xaO2UnrollParamLoc(lname, ctx);
      if ((lloc === null)) {
        return null;
      } else if (((!(al_equal(head(lloc), 0n))) && (!(al_equal(head(lloc), 1n))))) {
        return null;
      } else {
        const lidx = xaPnamesFindIdx(lname, xaFnctxXfcparams(ctx), 0n);
        if (al_truthy(xaO2IsVarP(nth(lidx, selfargs), lname))) {
          return cons(sym("param"), [lname, lloc]);
        } else {
          return null;
        }
      }
    }
  } else if ((numberp(limexpr) &&
    al_truthy(xaSmallFixImmP(limexpr)) &&
    al_truthy(xaSmallFixImmP((limexpr - 4n))) &&
    al_truthy(xaSmallFixImmP((limexpr + 4n))))) {
    return cons(sym("imm"), limexpr);
  } else {
    return null;
  }
}

/** Match a direct self-tail-call of exact arity and return its argument list for tight-loop unrolling analysis. */
export function xaO2UnrollMatchSelf(expr: unknown, fname: unknown, arity: unknown, ctx: unknown): unknown {
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = String(head(expr));
    if ((al_equal(hn, fname) &&
      (xaLexLookup(hn, xaFnctxXfcenv(ctx)) === null) &&
      al_equal(xaListLen(tail(expr)), arity))) {
      return tail(expr);
    } else {
      return null;
    }
  }
}

/** Attempt to identify `(iname, iloc, dir, liminfo)` for one operand orientation of a tight-loop test. */
export function xaO2UnrollTryOrient(op: unknown, wanttrue: unknown, iexpr: unknown, limexpr: unknown, selfargs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((symbolp(iexpr) === null)) {
    return null;
  } else {
    const iname = String(iexpr);
    const iloc = xaO2UnrollParamLoc(iname, ctx);
    if (((iloc === null) || (!(al_equal(head(iloc), 0n))) || al_equal(nth(1n, iloc), 0n))) {
      return null;
    } else {
      const cdir = xaO2UnrollCmpDir(op, wanttrue, iexpr, limexpr, ctx, mod);
      if ((cdir === null)) {
        return null;
      } else {
        const iidx = xaPnamesFindIdx(iname, xaFnctxXfcparams(ctx), 0n);
        const sdir = xaO2UnrollStepDir(nth(iidx, selfargs), iname, ctx, mod);
        if (((sdir === null) || (!(al_equal(cdir, sdir))))) {
          return null;
        } else {
          const liminfo = xaO2UnrollLimOk(limexpr, iname, selfargs, ctx);
          if ((liminfo === null)) {
            return null;
          } else {
            return [iname, iloc, cdir, liminfo];
          }
        }
      }
    }
  }
}

/** Verify every changed parameter in a tight-loop self-call resides in a GPR (`kind 0`) or unboxed XMM (`kind 3`). */
export function xaO2UnrollAllRegsP(chg: unknown): unknown {
  if ((chg === null)) {
    return true;
  } else {
    const k = head(nth(2n, head(chg)));
    if ((al_equal(k, 0n) || al_equal(k, 3n))) {
      return xaO2UnrollAllRegsP(tail(chg));
    } else {
      return null;
    }
  }
}

/** Filter out the induction variable from the changed self-TCO list, leaving only loop-carried accumulators. */
export function xaO2UnrollOtherChg(chg: unknown, iname: unknown, acc: unknown): unknown {
  if ((chg === null)) {
    return reverse(acc);
  } else {
    const it = head(chg);
    if (al_equal(nth(1n, it), iname)) {
      return xaO2UnrollOtherChg(tail(chg), iname, acc);
    } else {
      return xaO2UnrollOtherChg(tail(chg), iname, cons(it, acc));
    }
  }
}

/** Recognize call-free, trap-free GPR fixnum/equality/boolean builtins safe inside a 4x-unrolled tight loop body. */
export function xaO2UnrollGprOpOkP(hn: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
    return xaExprFixnumP(head(args), ctx, mod);
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "null") || al_equal(hn, "not")))) {
    return true;
  } else if ((al_equal(argc, 2n) && al_equal(hn, "eq"))) {
    return true;
  } else if ((al_equal(argc, 2n) && al_equal(hn, "equal"))) {
    return al_or(xaEqOnlyLitP(head(args), ctx), () => xaEqOnlyLitP(nth(1n, args), ctx));
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "fx+") ||
      al_equal(hn, "fx-") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "fxand") ||
      al_equal(hn, "fxor") ||
      al_equal(hn, "fxxor") ||
      al_equal(hn, "fxshl") ||
      al_equal(hn, "fxshr")))) {
    return (al_truthy(xaExprFixnumP(head(args), ctx, mod)) ? xaExprFixnumP(nth(1n, args), ctx, mod) : null);
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "fx<") ||
      al_equal(hn, "fx>") ||
      al_equal(hn, "fx<=") ||
      al_equal(hn, "fx>=") ||
      al_equal(hn, "fx=")))) {
    return (al_truthy(xaExprFixnumP(head(args), ctx, mod)) ? xaExprFixnumP(nth(1n, args), ctx, mod) : null);
  } else {
    return null;
  }
}

/** Worklist verifier proving a GPR accumulator update compiles call-free and trap-free for tight-loop unrolling. */
export function xaO2UnrollSafeGprLoop(stk: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    const expr = head(item);
    const ctx = tail(item);
    if ((expr === null)) {
      return xaO2UnrollSafeGprLoop(rem, mod);
    } else if (numberp(expr)) {
      if (al_truthy(xaFixnumFits(expr))) {
        return xaO2UnrollSafeGprLoop(rem, mod);
      } else {
        return null;
      }
    } else if (stringp(expr)) {
      return xaO2UnrollSafeGprLoop(rem, mod);
    } else if (symbolp(expr)) {
      const sn = String(expr);
      if (al_equal(sn, "t")) {
        return xaO2UnrollSafeGprLoop(rem, mod);
      } else {
        const loc = xaLexLookup(sn, xaFnctxXfcenv(ctx));
        if (((al_bool((loc === null)) === null) && (!(al_equal(head(loc), 3n))))) {
          return xaO2UnrollSafeGprLoop(rem, mod);
        } else {
          return null;
        }
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hname = String(head(expr));
      const args = tail(expr);
      if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
        return xaO2UnrollSafeGprLoop(rem, mod);
      } else if ((al_equal(hname, "and") || al_equal(hname, "or") || al_equal(hname, "progn"))) {
        return xaO2UnrollSafeGprLoop(xaO2CfPushList(args, ctx, rem), mod);
      } else if (al_equal(hname, "if")) {
        const argc = xaListLen(args);
        if (((argc < 2n) || (argc > 3n))) {
          return null;
        } else {
          const ctxThn = xaNarrowCtxForTest(head(args), ctx, mod);
          const wl1 = cons(cons(head(args), ctx), cons(cons(nth(1n, args), ctxThn), rem));
          const wl2 = (al_equal(argc, 3n) ? cons(cons(nth(2n, args), ctx), wl1) : wl1);
          return xaO2UnrollSafeGprLoop(wl2, mod);
        }
      } else if (al_equal(hname, "let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const pr = xaO2CfPushBnds(head(args), ctx, rem);
          if ((pr === null)) {
            return null;
          } else {
            const ctx2 = xaExprTypeBindLet(head(args), ctx, xaFnctxXfcenv(ctx), xaFnctxXfcfix(ctx), mod);
            return xaO2UnrollSafeGprLoop(xaO2CfPushList(tail(args), ctx2, tail(pr)), mod);
          }
        }
      } else if (al_equal(hname, "let*")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return null;
        } else {
          const pr = xaO2CfLetstarStep(head(args), ctx, mod, rem);
          if ((pr === null)) {
            return null;
          } else {
            return xaO2UnrollSafeGprLoop(xaO2CfPushList(tail(args), head(pr), tail(pr)), mod);
          }
        }
      } else if ((al_truthy(xaUnshadowedBuiltinP(hname, ctx, mod)) &&
        al_truthy(xaO2UnrollGprOpOkP(hname, args, xaListLen(args), ctx, mod)))) {
        return xaO2UnrollSafeGprLoop(xaO2CfPushList(args, ctx, rem), mod);
      } else {
        return null;
      }
    }
  }
}

/** Worklist verifier proving an XMM `f64` accumulator update uses only unboxed XMM ops and safe `f64` casts. */
export function xaO2UnrollSafeF64Loop(wl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((wl === null)) {
    return true;
  } else {
    const expr = head(wl);
    const rem = tail(wl);
    if (symbolp(expr)) {
      const nm = String(expr);
      const loc = xaLexLookup(nm, xaFnctxXfcenv(ctx));
      if (((al_bool((loc === null)) === null) &&
        al_equal(head(loc), 3n) &&
        al_equal(xaLexLookup(nm, xaFnctxXfcfix(ctx)), "f64"))) {
        return xaO2UnrollSafeF64Loop(rem, ctx, mod);
      } else {
        return null;
      }
    } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
      return null;
    } else {
      const hn = String(head(expr));
      const args = tail(expr);
      if ((xaUnshadowedBuiltinP(hn, ctx, mod) === null)) {
        return null;
      } else {
        const argc = xaListLen(args);
        if ((al_equal(argc, 1n) && al_equal(hn, "f64"))) {
          if ((al_truthy(xaO2UnrollSafeGprLoop([cons(head(args), ctx)], mod)) &&
            al_truthy(xaF64SafeFixexprP(head(args), ctx, mod)))) {
            return xaO2UnrollSafeF64Loop(rem, ctx, mod);
          } else {
            return null;
          }
        } else if ((al_equal(argc, 1n) && al_equal(hn, "f64sqrt"))) {
          return xaO2UnrollSafeF64Loop(cons(head(args), rem), ctx, mod);
        } else if (((al_equal(argc, 2n) &&
            (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*") || al_equal(hn, "f64/"))) ||
          ((al_equal(argc, 2n) || ((argc >= 3n) && (al_equal(hn, "+") || al_equal(hn, "*")))) &&
            (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/")) &&
            al_truthy(xaAllF64P(args, ctx, mod))))) {
          return xaO2UnrollSafeF64Loop(xaAppendFast(args, rem), ctx, mod);
        } else {
          return null;
        }
      }
    }
  }
}

/** Verify a single loop-carried accumulator update is pure, trap-free, and safe to duplicate 4x. */
export function xaO2UnrollSafeExprP(expr: unknown, loc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((xaO2TrulyPureExprP(expr, ctx, mod) === null)) {
    return null;
  } else if (al_equal(head(loc), 3n)) {
    return (
      al_truthy(xaF64UnboxableP(expr, ctx, mod, 0n))
        ? xaO2UnrollSafeF64Loop([expr], ctx, mod)
        : null
    );
  } else {
    return xaO2UnrollSafeGprLoop([cons(expr, ctx)], mod);
  }
}

/** Check that every non-induction accumulator update in a tight loop is safe for 4x unrolling. */
export function xaO2UnrollAllSafeP(ochg: unknown, ctx: unknown, mod: unknown): unknown {
  if ((ochg === null)) {
    return true;
  } else {
    const it = head(ochg);
    if (al_truthy(xaO2UnrollSafeExprP(head(it), nth(2n, it), ctx, mod))) {
      return xaO2UnrollAllSafeP(tail(ochg), ctx, mod);
    } else {
      return null;
    }
  }
}

/** Check whether any accumulator update reads the induction variable (requiring per-step `i` increments instead of `+4` once). */
export function xaO2UnrollOtherUseIP(ochg: unknown, iname: unknown): unknown {
  if ((ochg === null)) {
    return null;
  } else if (al_truthy(xaExprUsesVarP(head(head(ochg)), iname))) {
    return true;
  } else {
    return xaO2UnrollOtherUseIP(tail(ochg), iname);
  }
}

/** Pick a free scratch register (`r10` or `r11`) to hold the precomputed `limit -/+ 4` bound in the unrolled loop. */
export function xaO2UnrollPickLimreg(env: unknown): unknown {
  if ((xaEnvUsesRegP(env, 10n) === null)) {
    return 10n;
  } else if ((xaEnvUsesRegP(env, 11n) === null)) {
    return 11n;
  } else {
    return null;
  }
}

/** Remove a reserved register from a free-register list. */
export function xaO2UnrollDropReg(regs: unknown, r: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return reverse(acc);
  } else if (al_equal(head(regs), r)) {
    return xaO2UnrollDropReg(tail(regs), r, acc);
  } else {
    return xaO2UnrollDropReg(tail(regs), r, cons(head(regs), acc));
  }
}

/** Map a binary `f64` arithmetic builtin name to its SSE2 IR opcode (`86`=addsd, `87`=subsd, `88`=mulsd, `89`=divsd). */
export function xaO2TightSseOp(hname: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((!(al_equal(argc, 2n)))) {
    return null;
  } else if (al_equal(hname, "f64+")) {
    return 86n;
  } else if (al_equal(hname, "f64-")) {
    return 87n;
  } else if (al_equal(hname, "f64*")) {
    return 88n;
  } else if (al_equal(hname, "f64/")) {
    return 89n;
  } else if ((xaAllF64P(args, ctx, mod) === null)) {
    return null;
  } else if (al_equal(hname, "+")) {
    return 86n;
  } else if (al_equal(hname, "-")) {
    return 87n;
  } else if (al_equal(hname, "*")) {
    return 88n;
  } else if (al_equal(hname, "/")) {
    return 89n;
  } else {
    return null;
  }
}

/** Match an accumulator chain `acc = acc op rhs1 op rhs2 ...` so tight-loop steps update `txmm` in place without temp copies. */
export function xaO2TightXmmCollect(expr: unknown, pname: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  if (al_truthy(xaO2IsVarP(expr, pname))) {
    if ((acc === null)) {
      return null;
    } else {
      return cons(true, acc);
    }
  } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = String(head(expr));
    const args = tail(expr);
    const argc = xaListLen(args);
    if (((argc >= 3n) &&
      (al_equal(hn, "+") || al_equal(hn, "*")) &&
      al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
      al_truthy(xaAllF64P(args, ctx, mod)))) {
      const folded = xaF64LeftFold((al_equal(hn, "+") ? sym("f64+") : sym("f64*")), head(args), tail(args));
      return xaO2TightXmmCollect(folded, pname, ctx, mod, acc);
    } else {
      const sop = (
        al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod))
          ? xaO2TightSseOp(hn, args, argc, ctx, mod)
          : null
      );
      if ((sop === null)) {
        return null;
      } else {
        const rhs = nth(1n, args);
        if ((al_truthy(xaF64UnboxableP(rhs, ctx, mod, 0n)) && (xaExprUsesVarP(rhs, pname) === null))) {
          return xaO2TightXmmCollect(head(args), pname, ctx, mod, cons(cons(sop, rhs), acc));
        } else {
          return null;
        }
      }
    }
  }
}

/** Emit in-place SSE2 operations directly into an XMM accumulator register along a collected accumulator chain. */
export function xaCgTightXmmChainEmit(items: unknown, txmm: unknown, ctx: unknown, mod: unknown): unknown {
  if ((items === null)) {
    return cons(ctx, mod);
  } else {
    const it = head(items);
    const sop = head(it);
    const rhs = tail(it);
    const rloc = (symbolp(rhs) ? xaLexLookup(String(rhs), xaFnctxXfcenv(ctx)) : null);
    if (((al_bool((rloc === null)) === null) &&
      al_equal(head(rloc), 3n) &&
      (!(al_equal(nth(1n, rloc), txmm))))) {
      return xaCgTightXmmChainEmit(tail(items), txmm, ctx, xaCmodEmit([sop, txmm, nth(1n, rloc)], mod));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64Unboxed(rhs, 0n, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaCmodEmit([sop, txmm, 0n], tail(r1));
      return xaCgTightXmmChainEmit(tail(items), txmm, ctx1, m1);
    }
  }
}

/** Emit single-instruction in-place `add`/`sub` directly on a GPR accumulator (`acc = fx+/- acc delta`) in a tight loop. */
export function xaCgTightDirectGpr(item: unknown, ctx: unknown, mod: unknown): unknown {
  const expr = head(item);
  const pname = nth(1n, item);
  const loc = nth(2n, item);
  const rdst = nth(1n, loc);
  if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const op = String(head(expr));
    const args = tail(expr);
    if (((!(al_equal(xaListLen(args), 2n))) || (xaUnshadowedBuiltinP(op, ctx, mod) === null))) {
      return null;
    } else if (al_equal(op, "fx+")) {
      if ((al_truthy(xaO2IsVarP(head(args), pname)) && al_truthy(xaSmallFixImmP(nth(1n, args))))) {
        return cons(ctx, (al_equal(nth(1n, args), 0n) ? mod : xaEmit(mod, addRi(rdst, (nth(1n, args) * 8n)))));
      } else if ((al_truthy(xaO2IsVarP(nth(1n, args), pname)) && al_truthy(xaSmallFixImmP(head(args))))) {
        return cons(ctx, (al_equal(head(args), 0n) ? mod : xaEmit(mod, addRi(rdst, (head(args) * 8n)))));
      } else if ((al_truthy(xaO2IsVarP(head(args), pname)) && symbolp(nth(1n, args)))) {
        const vl = xaLexLookup(String(nth(1n, args)), xaFnctxXfcenv(ctx));
        if (((al_bool((vl === null)) === null) &&
          al_equal(head(vl), 0n) &&
          (!(al_equal(nth(1n, vl), rdst))))) {
          return cons(ctx, xaEmit(mod, addRr(rdst, nth(1n, vl))));
        } else {
          return null;
        }
      } else if ((al_truthy(xaO2IsVarP(nth(1n, args), pname)) && symbolp(head(args)))) {
        const vl = xaLexLookup(String(head(args)), xaFnctxXfcenv(ctx));
        if (((al_bool((vl === null)) === null) &&
          al_equal(head(vl), 0n) &&
          (!(al_equal(nth(1n, vl), rdst))))) {
          return cons(ctx, xaEmit(mod, addRr(rdst, nth(1n, vl))));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_equal(op, "fx-")) {
      if ((al_truthy(xaO2IsVarP(head(args), pname)) && al_truthy(xaSmallFixImmP(nth(1n, args))))) {
        return cons(ctx, (al_equal(nth(1n, args), 0n) ? mod : xaEmit(mod, subRi(rdst, (nth(1n, args) * 8n)))));
      } else if ((al_truthy(xaO2IsVarP(head(args), pname)) && symbolp(nth(1n, args)))) {
        const vl = xaLexLookup(String(nth(1n, args)), xaFnctxXfcenv(ctx));
        if (((al_bool((vl === null)) === null) &&
          al_equal(head(vl), 0n) &&
          (!(al_equal(nth(1n, vl), rdst))))) {
          return cons(ctx, xaEmit(mod, subRr(rdst, nth(1n, vl))));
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
}

/** Emit one unrolled iteration of a tight loop's accumulator updates, using direct XMM/GPR in-place updates when applicable. */
export function xaCgTightOneStep(k3s: unknown, otherGprs: unknown, ctx: unknown, mod: unknown): unknown {
  if (((k3s === null) && (otherGprs === null))) {
    return cons(ctx, mod);
  } else if ((al_equal(xaListLen(k3s), 1n) && (otherGprs === null))) {
    const k0 = head(k3s);
    const ch = xaO2TightXmmCollect(head(k0), nth(1n, k0), ctx, mod, null);
    if ((ch === null)) {
      const ek = xaCgSelfK3EvalXmm(k3s, 0n, ctx, mod);
      return cons(head(ek), xaCgSelfK3CopyXmm(k3s, 0n, tail(ek)));
    } else {
      return xaCgTightXmmChainEmit(tail(ch), nth(1n, nth(2n, k0)), ctx, mod);
    }
  } else if (((k3s === null) && al_equal(xaListLen(otherGprs), 1n))) {
    const dr = xaCgTightDirectGpr(head(otherGprs), ctx, mod);
    if ((dr === null)) {
      return xaCgSelfTcoGprBody(otherGprs, ctx, mod);
    } else {
      return dr;
    }
  } else {
    const ek = ((k3s === null) ? cons(ctx, mod) : xaCgSelfK3EvalXmm(k3s, 0n, ctx, mod));
    const rg = ((otherGprs === null) ? ek : xaCgSelfTcoGprBody(otherGprs, head(ek), tail(ek)));
    const m1 = ((k3s === null) ? tail(rg) : xaCgSelfK3CopyXmm(k3s, 0n, tail(rg)));
    return cons(head(rg), m1);
  }
}

/** Emit `cnt` unrolled body steps, optionally stepping the induction register by `+/- 8` (tagged 1) after each step. */
export function xaCgTightRepeatStep(cnt: unknown, withI: unknown, rI: unknown, iop: unknown, k3s: unknown, otherGprs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cnt <= 0n)) {
    return cons(ctx, mod);
  } else {
    const r1 = xaCgTightOneStep(k3s, otherGprs, ctx, mod);
    const m1 = (al_truthy(withI) ? xaCmodEmit([iop, rI, 8n], tail(r1)) : tail(r1));
    return xaCgTightRepeatStep((cnt - 1n), withI, rI, iop, k3s, otherGprs, head(r1), m1);
  }
}

/** Emit the 4x-unrolled body block, advancing `i` either after every step (when read) or once by `+/- 32` at the end. */
export function xaCgTight4steps(useI: unknown, rI: unknown, dir: unknown, k3s: unknown, otherGprs: unknown, ctx: unknown, mod: unknown): unknown {
  const iop = (al_equal(dir, 1n) ? 11n : 12n);
  if (al_truthy(useI)) {
    return xaCgTightRepeatStep(4n, true, rI, iop, k3s, otherGprs, ctx, mod);
  } else {
    const r1 = xaCgTightRepeatStep(4n, null, rI, iop, k3s, otherGprs, ctx, mod);
    return cons(head(r1), xaCmodEmit([iop, rI, 32n], tail(r1)));
  }
}

/** Emit a comparison and conditional jump between the induction register and an immediate, register, or slot loop bound. */
export function xaCgTightCmpJcc(rI: unknown, liminfo: unknown, limreg: unknown, cc: unknown, lbl: unknown, mod: unknown): unknown {
  if (al_eq(head(liminfo), sym("imm"))) {
    const m1 = xaEmit(mod, cmpRi(rI, (tail(liminfo) * 8n)));
    return xaEmit(m1, jcc(cc, lbl));
  } else {
    const lloc = nth(1n, tail(liminfo));
    if (al_equal(head(lloc), 0n)) {
      const m1 = xaEmit(mod, cmpRr(rI, nth(1n, lloc)));
      return xaEmit(m1, jcc(cc, lbl));
    } else {
      const scr = ((limreg === null) ? 0n : limreg);
      return xaEmit(mod, movRm(scr, 5n, xaSlotOff(nth(1n, lloc))), cmpRr(rI, scr), jcc(cc, lbl));
    }
  }
}

/** Emit the loop-inversion entry check jumping straight to the exit expression when the loop runs zero iterations. */
export function xaCgTightEntryGuard(rI: unknown, liminfo: unknown, limreg: unknown, dir: unknown, lexit: unknown, mod: unknown): unknown {
  const exitCc = (al_equal(dir, 1n) ? "ge" : "le");
  if (al_eq(head(liminfo), sym("param"))) {
    const lloc = nth(1n, tail(liminfo));
    if (al_equal(head(lloc), 1n)) {
      return xaEmit(mod, movRm(limreg, 5n, xaSlotOff(nth(1n, lloc))), cmpRr(rI, limreg), jcc(exitCc, lexit));
    } else {
      return xaCgTightCmpJcc(rI, liminfo, limreg, exitCc, lexit, mod);
    }
  } else {
    return xaCgTightCmpJcc(rI, liminfo, limreg, exitCc, lexit, mod);
  }
}

/** Emit the 4x-unroll preheader test checking whether at least 4 iterations remain (handling signed overflow on `lim -/+ 4`). */
export function xaCgTightPreheader(rI: unknown, liminfo: unknown, limreg: unknown, dir: unknown, l4body: unknown, l1body: unknown, mod: unknown): unknown {
  if (al_eq(head(liminfo), sym("imm"))) {
    const k = tail(liminfo);
    const k4 = (al_equal(dir, 1n) ? (k - 4n) : (k + 4n));
    const m1 = xaEmit(mod, cmpRi(rI, (k4 * 8n)));
    return xaEmit(m1, jcc((al_equal(dir, 1n) ? "g" : "l"), l1body));
  } else {
    const lloc = nth(1n, tail(liminfo));
    if ((limreg === null)) {
      const rN = nth(1n, lloc);
      return xaEmit(
        mod,
        movRr(0n, (al_equal(dir, 1n) ? rN : rI)),
        subRr(0n, (al_equal(dir, 1n) ? rI : rN)),
        jcc("o", l4body),
        cmpRi(0n, 32n),
        jcc("l", l1body)
      );
    } else {
      return xaEmit(
        (al_equal(head(lloc), 0n) ? xaEmit(mod, movRr(limreg, nth(1n, lloc))) : mod),
        xaCmodEmit([(al_equal(dir, 1n) ? 12n : 11n), limreg, 32n]),
        jcc("o", l1body),
        cmpRr(rI, limreg),
        jcc((al_equal(dir, 1n) ? "g" : "l"), l1body)
      );
    }
  }
}

/** Emit the 4x-unrolled loop backedge comparison and jump back to the 16-byte-aligned 4x body. */
export function xaCgTight4back(rI: unknown, liminfo: unknown, limreg: unknown, dir: unknown, l4body: unknown, mod: unknown): unknown {
  if (al_eq(head(liminfo), sym("imm"))) {
    const k = tail(liminfo);
    const k4 = (al_equal(dir, 1n) ? (k - 4n) : (k + 4n));
    const m1 = xaEmit(mod, cmpRi(rI, (k4 * 8n)));
    return xaEmit(m1, jcc((al_equal(dir, 1n) ? "le" : "ge"), l4body));
  } else if ((limreg === null)) {
    const rN = nth(1n, nth(1n, tail(liminfo)));
    return xaEmit(
      mod,
      movRr(0n, (al_equal(dir, 1n) ? rN : rI)),
      subRr(0n, (al_equal(dir, 1n) ? rI : rN)),
      jcc("o", l4body),
      cmpRi(0n, 32n),
      jcc("ge", l4body)
    );
  } else {
    const m1 = xaEmit(mod, cmpRr(rI, limreg));
    return xaEmit(m1, jcc((al_equal(dir, 1n) ? "le" : "ge"), l4body));
  }
}

/** Emit the complete inverted 4x-unrolled main loop, 1x epilogue tail loop, and tail-compiled exit expression. */
export function xaCgTightEmitLoop(iname: unknown, iloc: unknown, dir: unknown, liminfo: unknown, exitExpr: unknown, k3s: unknown, otherGprs: unknown, otherChg: unknown, ctx: unknown, mod: unknown): unknown {
  const limreg = (al_eq(head(liminfo), sym("param")) ? xaO2UnrollPickLimreg(xaFnctxXfcenv(ctx)) : null);
  if ((al_eq(head(liminfo), sym("param")) &&
    al_equal(head(nth(1n, tail(liminfo))), 1n) &&
    (limreg === null))) {
    return null;
  } else {
    const ctxLoop = (
      (limreg === null)
        ? ctx
        : xaCtxReserveReg(xaCtxWithFreeregs(ctx, xaO2UnrollDropReg(xaFnctxXfcfreeregs(ctx), limreg, null)), limreg)
    );
    const rI = nth(1n, iloc);
    const lp1 = xaCmodLabel(".Luex", mod);
    const lexit = head(lp1);
    const lp2 = xaCmodLabel(".Lu4", tail(lp1));
    const l4body = head(lp2);
    const lp3 = xaCmodLabel(".Lu1", tail(lp2));
    const l1body = head(lp3);
    const m1 = xaCgTightEntryGuard(rI, liminfo, limreg, dir, lexit, tail(lp3));
    const m2 = xaCgTightPreheader(rI, liminfo, limreg, dir, l4body, l1body, m1);
    const m3 = xaEmit(m2, align16());
    const m4 = xaEmit(m3, label(l4body));
    const useI = xaO2UnrollOtherUseIP(otherChg, iname);
    const r4 = xaCgTight4steps(useI, rI, dir, k3s, otherGprs, ctxLoop, m4);
    const m5 = xaCgTight4back(rI, liminfo, limreg, dir, l4body, tail(r4));
    const m6 = xaCgTightCmpJcc(rI, liminfo, null, (al_equal(dir, 1n) ? "ge" : "le"), lexit, m5);
    const m7 = xaEmit(m6, label(l1body));
    const r1 = xaCgTightRepeatStep(1n, true, rI, (al_equal(dir, 1n) ? 11n : 12n), k3s, otherGprs, head(r4), m7);
    const m8 = xaCgTightCmpJcc(rI, liminfo, null, (al_equal(dir, 1n) ? "l" : "g"), l1body, tail(r1));
    const m9 = xaEmit(m8, label(lexit));
    const mx = xaMax2(xaFnctxXfcmaxslot(ctx), xaFnctxXfcmaxslot(head(r1)));
    const ctxEx = xaFnctxUpd(ctx, _maxslot, mx);
    return xaCgExpr(exitExpr, true, ctxEx, m9);
  }
}

/** Analyze a tail `(if tst thn els)` form to extract counted-loop induction variable, direction, bound, exit, and self-call args. */
export function xaO2UnrollAnalyze(tst: unknown, thn: unknown, els: unknown, ctx: unknown, mod: unknown): unknown {
  if (((pairp(tst) === null) || (symbolp(head(tst)) === null))) {
    return null;
  } else {
    const op = String(head(tst));
    const targs = tail(tst);
    if (((!(al_equal(xaListLen(targs), 2n))) || (xaUnshadowedBuiltinP(op, ctx, mod) === null))) {
      return null;
    } else {
      const fname = xaFnctxXfcfn(ctx);
      const arity = xaListLen(xaFnctxXfcparams(ctx));
      const sEls = xaO2UnrollMatchSelf(els, fname, arity, ctx);
      const sThn = ((sEls === null) ? xaO2UnrollMatchSelf(thn, fname, arity, ctx) : null);
      const wanttrue = al_bool((sEls === null));
      const selfargs = (al_truthy(wanttrue) ? sThn : sEls);
      const exitExpr = (al_truthy(wanttrue) ? els : thn);
      if (((selfargs === null) || al_truthy(xaExprUsesVarP(exitExpr, fname)))) {
        return null;
      } else {
        const o1 = xaO2UnrollTryOrient(op, wanttrue, head(targs), nth(1n, targs), selfargs, ctx, mod);
        const res = (
          (o1 === null)
            ? (() => {
              const fop = xaO2UnrollFlipOp(op);
              if ((fop === null)) {
                return null;
              } else {
                return xaO2UnrollTryOrient(fop, wanttrue, nth(1n, targs), head(targs), selfargs, ctx, mod);
              }
            })()
            : o1
        );
        if ((res === null)) {
          return null;
        } else {
          return [nth(0n, res), nth(1n, res), nth(2n, res), nth(3n, res), exitExpr, selfargs];
        }
      }
    }
  }
}

/** Push expressions with current nested-let count onto the tight-loop register-pressure estimator stack. */
export function xaO2TightPushList(es: unknown, cur: unknown, stk: unknown): unknown {
  if ((es === null)) {
    return stk;
  } else {
    return xaO2TightPushList(tail(es), cur, cons(cons(head(es), cur), stk));
  }
}

/** Push `let` binding RHSs onto the tight-loop let-depth estimator stack while incrementing the binding count. */
export function xaO2TightPushBnds(bnds: unknown, cur: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(cur, stk);
  } else {
    const b = head(bnds);
    const s1 = ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), cur), stk) : stk);
    return xaO2TightPushBnds(tail(bnds), (cur + 1n), s1);
  }
}

/** Push `cond` clause expressions onto the tight-loop let-depth estimator stack. */
export function xaO2TightPushCond(cls: unknown, cur: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2TightPushCond(tail(cls), cur, xaO2TightPushList(cl, cur, stk));
    } else {
      return xaO2TightPushCond(tail(cls), cur, stk);
    }
  }
}

/** Push `case` clause bodies onto the tight-loop let-depth estimator stack. */
export function xaO2TightPushCase(cls: unknown, cur: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaO2TightPushCase(tail(cls), cur, xaO2TightPushList(tail(cl), cur, stk));
    } else {
      return xaO2TightPushCase(tail(cls), cur, stk);
    }
  }
}

/** Compute the maximum simultaneous `let`/`let*`/`mv-let` binding depth across tight-loop expressions. */
export function xaO2TightMaxLetsLoop(stk: unknown, mx: unknown): unknown {
  if ((stk === null)) {
    return mx;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const cur = tail(top);
    const nmx = xaMax2(mx, cur);
    if ((pairp(expr) === null)) {
      return xaO2TightMaxLetsLoop(rem, nmx);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaO2TightMaxLetsLoop(xaO2TightPushList(expr, cur, rem), nmx);
      } else {
        const hn = String(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "lambda"))) {
          return xaO2TightMaxLetsLoop(rem, nmx);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          if ((pairp(args) && pairp(tail(args)))) {
            const pr = xaO2TightPushBnds(head(args), cur, rem);
            const ncur = head(pr);
            return xaO2TightMaxLetsLoop(xaO2TightPushList(tail(args), ncur, tail(pr)), xaMax2(nmx, ncur));
          } else {
            return xaO2TightMaxLetsLoop(rem, nmx);
          }
        } else if (al_equal(hn, "mv-let")) {
          if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
            const ncur = (cur + xaListLen(head(args)));
            const s1 = cons(cons(nth(1n, args), cur), rem);
            return xaO2TightMaxLetsLoop(xaO2TightPushList(tail(tail(args)), ncur, s1), xaMax2(nmx, ncur));
          } else {
            return xaO2TightMaxLetsLoop(rem, nmx);
          }
        } else if (al_equal(hn, "cond")) {
          return xaO2TightMaxLetsLoop(xaO2TightPushCond(args, cur, rem), nmx);
        } else if (al_equal(hn, "case")) {
          if (pairp(args)) {
            return xaO2TightMaxLetsLoop(cons(cons(head(args), cur), xaO2TightPushCase(tail(args), cur, rem)), nmx);
          } else {
            return xaO2TightMaxLetsLoop(rem, nmx);
          }
        } else {
          return xaO2TightMaxLetsLoop(xaO2TightPushList(args, cur, rem), nmx);
        }
      }
    }
  }
}

/** Estimate peak local-binding register demand to ensure leaf tight loops never exhaust callee-saved registers. */
export function xaO2TightMaxLets(exprs: unknown): unknown {
  return xaO2TightMaxLetsLoop(xaO2TightPushList(exprs, 0n, null), 0n);
}

/** Verify XMM unboxability, call-freedom, and leaf register headroom before emitting a 4x-unrolled tight loop. */
export function xaCgTightTcoEmitIfOk(iname: unknown, iloc: unknown, dir: unknown, liminfo: unknown, exitExpr: unknown, otherChg: unknown, ctx: unknown, mod: unknown): unknown {
  const sp = xaSelfSplitK3(otherChg, null, null);
  const k3s = head(sp);
  const otherGprs = tail(sp);
  if (((xaListLen(k3s) > 4n) || (xaSelfK3AllUnboxableP(k3s, 0n, ctx, mod) === null))) {
    return null;
  } else if (((!(k3s === null)) &&
    (!(otherGprs === null)) &&
    (xaO2CallfreeExprsP(xaSelfExtractArgs(otherGprs, null), ctx, mod) === null))) {
    return null;
  } else if ((al_truthy(xaFnctxXfcleaf(ctx)) &&
    al_truthy((() => {
      const needLim = (
        (al_eq(head(liminfo), sym("param")) &&
          (al_bool((xaO2UnrollPickLimreg(xaFnctxXfcenv(ctx)) === null)) === null))
          ? 1n
          : 0n
      );
      const maxLets = xaO2TightMaxLets(cons(exitExpr, xaSelfExtractArgs(otherGprs, null)));
      return al_bool((xaListLen(xaFnctxXfcfreeregs(ctx)) < (needLim + maxLets)));
    })()))) {
    return null;
  } else {
    return xaCgTightEmitLoop(iname, iloc, dir, liminfo, exitExpr, k3s, otherGprs, otherChg, ctx, mod);
  }
}

/** Attempt to recognize and compile a counted self-TCO `(if ...)` function body as a 4x-unrolled inverted loop. */
export function xaCgTightTcoTry(e0: unknown, ctx: unknown, mod: unknown): unknown {
  const args = tail(e0);
  const info = xaO2UnrollAnalyze(head(args), nth(1n, args), nth(2n, args), ctx, mod);
  if ((info === null)) {
    return null;
  } else {
    const iname = nth(0n, info);
    const iloc = nth(1n, info);
    const dir = nth(2n, info);
    const liminfo = nth(3n, info);
    const exitExpr = nth(4n, info);
    const selfargs = nth(5n, info);
    const chg = xaSelfCollectChanged(selfargs, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, null);
    if (((chg === null) || (xaO2UnrollAllRegsP(chg) === null))) {
      return null;
    } else {
      const ptypes = xaTypFnParams(xaFnctxXfcfn(ctx), mod);
      const guards = (
        (ptypes === null)
          ? null
          : xaSelfCollectGuards(selfargs, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ptypes, ctx, mod, null)
      );
      if ((al_bool((guards === null)) === null)) {
        return null;
      } else {
        const otherChg = xaO2UnrollOtherChg(chg, iname, null);
        if ((xaO2UnrollAllSafeP(otherChg, ctx, mod) === null)) {
          return null;
        } else {
          return xaCgTightTcoEmitIfOk(iname, iloc, dir, liminfo, exitExpr, otherChg, ctx, mod);
        }
      }
    }
  }
}

/** Entry gate for `-O2` tight self-TCO loop inversion + 4x unrolling, falling back to normal `xa-cg-seq` if ineligible. */
export function xaCgTightTcoSeq(forms: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(intail, true) &&
    al_truthy(xaCmodO2P(mod)) &&
    (xaCmodXcmprof(mod) === null) &&
    (xaCmodSandboxP(mod) === null) &&
    al_equal(xaFnctxXfcinlinedepth(ctx), 0n) &&
    (al_len(xaFnctxXfcfn(ctx)) > 0n) &&
    (al_len(xaFnctxXfcbodylbl(ctx)) > 0n) &&
    (xaFnctxXfcboxed(ctx) === null) &&
    (xaFnctxXfccapt(ctx) === null) &&
    (xaFnctxXfcmut(ctx) === null))) {
    if ((pairp(forms) && (tail(forms) === null))) {
      const e0 = head(forms);
      if ((pairp(e0) &&
        symbolp(head(e0)) &&
        al_equal(String(head(e0)), "if") &&
        al_equal(xaListLen(tail(e0)), 3n))) {
        const res = xaCgTightTcoTry(e0, ctx, mod);
        if ((res === null)) {
          return xaCgSeq(forms, intail, ctx, mod);
        } else {
          return res;
        }
      } else {
        return xaCgSeq(forms, intail, ctx, mod);
      }
    } else {
      return xaCgSeq(forms, intail, ctx, mod);
    }
  } else {
    return xaCgSeq(forms, intail, ctx, mod);
  }
}

/** Load a GPR value from an `rsp`-relative slot inside a frameless `$f64` ABI function. */
export function xaF64abiEmitLoadSlot(sl: unknown, reg: unknown, mod: unknown): unknown {
  return xaEmit(mod, movRm(reg, 4n, (sl * 8n)));
}

/** Store a GPR value into an `rsp`-relative slot inside a frameless `$f64` ABI function. */
export function xaF64abiEmitStoreSlot(sl: unknown, reg: unknown, mod: unknown): unknown {
  return xaEmit(mod, movMr(4n, (sl * 8n), reg));
}

/** Load an unboxed `f64` from an `rsp`-relative slot into an XMM register in `$f64` ABI codegen. */
export function xaF64abiEmitLoadXmm(sl: unknown, xreg: unknown, mod: unknown): unknown {
  return xaEmit(mod, movsdXm(xreg, 4n, (sl * 8n)));
}

/** Store an unboxed `f64` from an XMM register into an `rsp`-relative slot in `$f64` ABI codegen. */
export function xaF64abiEmitStoreXmm(sl: unknown, xreg: unknown, mod: unknown): unknown {
  return xaEmit(mod, movsdMx(4n, (sl * 8n), xreg));
}

/** Read the shared epilogue return label stored in the `$f64` ABI context's `capt` slot. */
export function xaF64abiCtxRetlbl(ctx: unknown): unknown {
  return head(xaFnctxXfccapt(ctx));
}

/** Read the list of deferred `$f64` tail-call trampolines accumulated in the `$f64` ABI context. */
export function xaF64abiCtxThunks(ctx: unknown): unknown {
  return tail(xaFnctxXfccapt(ctx));
}

/** Register a deferred `(thunk-label . target-label)` tail-call trampoline for a frameless `$f64` ABI function. */
export function xaF64abiCtxAddThunk(ctx: unknown, tlbl: unknown, dest: unknown): unknown {
  const c = xaFnctxXfccapt(ctx);
  const nc = cons(head(c), cons(cons(tlbl, dest), tail(c)));
  return xaFnctxUpd(ctx, _capt, nc);
}

/** Merge max-slot watermark and accumulated tail-call thunks back into an outer `$f64` ABI context. */
export function xaF64abiCtxMerge(dstctx: unknown, srcctx: unknown): unknown {
  const mx = xaMax2(xaFnctxXfcmaxslot(dstctx), xaFnctxXfcmaxslot(srcctx));
  return xaFnctxUpd(dstctx, _maxslot, mx, _capt, xaFnctxXfccapt(srcctx));
}

/** Propagate the high-water max-slot count into the updated sequential `$f64` ABI context. */
export function xaF64abiCtxMergeOpen(dstctx: unknown, srcctx: unknown): unknown {
  const mx = xaMax2(xaFnctxXfcmaxslot(dstctx), xaFnctxXfcmaxslot(srcctx));
  return xaFnctxUpd(srcctx, _maxslot, mx);
}

/** Emit a jump to the shared `$f64` ABI epilogue label when finishing a tail-position expression. */
export function xaF64abiFinishRet(intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_equal(intail, true)) {
    return xaEmit(mod, jmp(xaF64abiCtxRetlbl(ctx)));
  } else {
    return mod;
  }
}

/** Check whether an expression is a non-`f64` atom loadable directly into a GPR inside `$f64` ABI codegen. */
export function xaF64abiAtomOkP(expr: unknown, ctx: unknown): unknown {
  if (symbolp(expr)) {
    return al_bool((!(al_equal(xaLexLookup(String(expr), xaFnctxXfcfix(ctx)), "f64"))));
  } else {
    return xaAtomP(expr);
  }
}

/** Evaluate a binary GPR argument pair into `rdi`/`rsi` using `rsp`-relative spills inside `$f64` ABI functions. */
export function xaF64abiPairArgs(e1: unknown, e2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaF64abiAtomOkP(e2, ctx))) {
    if (al_truthy(xaAtomP(e1))) {
      const m1 = xaEmitAtomInto(e1, 7n, ctx, mod);
      return cons(ctx, xaEmitAtomInto(e2, 6n, ctx, m1));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64abiEmitGpr(e1, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), movRr(7n, 0n));
      return cons(ctx1, xaEmitAtomInto(e2, 6n, ctx1, m1));
    }
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlot(ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgF64abiEmitGpr(e1, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(4n, (s0 * 8n), 0n));
    const r2 = xaCgF64abiEmitGpr(e2, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(saved, r2);
    return cons(ctx3, xaEmit(xaEmit(tail(r2), movRr(6n, 0n)), movRm(7n, 4n, (s0 * 8n))));
  }
}

/** Emit a 1-argument GPR runtime call inside a `$f64` ABI function. */
export function xaF64abiFixed1(flbl: unknown, a0: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaAtomP(a0))) {
    const m1 = xaEmitAtomInto(a0, 7n, ctx, mod);
    return cons(ctx, xaEmit(m1, call(flbl)));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(a0, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movRr(7n, 0n));
    return cons(ctx1, xaEmit(m1, call(flbl)));
  }
}

/** Emit a 2-argument GPR runtime call inside a `$f64` ABI function. */
export function xaF64abiFixed2(flbl: unknown, a0: unknown, a1: unknown, ctx: unknown, mod: unknown): unknown {
  const pr = xaF64abiPairArgs(a0, a1, ctx, mod);
  return cons(head(pr), xaEmit(tail(pr), call(flbl)));
}

/** Emit a 3-argument GPR runtime call (`rdi`/`rsi`/`rdx`) using `rsp`-relative spills inside a `$f64` ABI function. */
export function xaF64abiFixed3(flbl: unknown, a0: unknown, a1: unknown, a2: unknown, ctx: unknown, mod: unknown): unknown {
  if (al_truthy(xaF64abiAtomOkP(a2, ctx))) {
    const pr = xaF64abiPairArgs(a0, a1, ctx, mod);
    const m1 = xaEmitAtomInto(a2, 2n, head(pr), tail(pr));
    return cons(head(pr), xaEmit(m1, call(flbl)));
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const sp = xaCtxAllocSlots(2n, ctx);
    const s0 = head(sp);
    const ctx1 = tail(sp);
    const r1 = xaCgF64abiEmitGpr(a0, ctx1, mod);
    const ctx2 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r1);
    const m1 = xaEmit(tail(r1), movMr(4n, (s0 * 8n), 0n));
    const r2 = xaCgF64abiEmitGpr(a1, ctx2, m1);
    const ctx3 = xaCtxRestoreCar(xaFnctxXfcslot(ctx1), r2);
    const m2 = xaEmit(tail(r2), movMr(4n, ((s0 + 1n) * 8n), 0n));
    const r3 = xaCgF64abiEmitGpr(a2, ctx3, m2);
    const ctx4 = xaCtxRestoreCar(saved, r3);
    return cons(
      ctx4,
      xaEmit(
        xaEmit(tail(r3), movRr(2n, 0n)),
        movRm(7n, 4n, (s0 * 8n)),
        movRm(6n, 4n, ((s0 + 1n) * 8n)),
        call(flbl)
      )
    );
  }
}

/** Check whether every argument expression produces an unboxed `f64` under `$f64` ABI type rules. */
export function xaF64abiAllF64P(args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaF64abiRtIsF64P(head(args), ctx, mod))) {
    return xaF64abiAllF64P(tail(args), ctx, mod);
  } else {
    return null;
  }
}

/** Extend a `$f64` ABI context's type map with `let` or `let*` bindings to classify whether the body produces an `f64`. */
export function xaF64abiRtLetExtend(isstar: unknown, bnds: unknown, origctx: unknown, ctx: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return ctx;
  } else {
    const b = head(bnds);
    const vn = String(head(b));
    const rhs = nth(1n, b);
    const evalctx = (al_truthy(isstar) ? ctx : origctx);
    const isf = xaF64abiRtIsF64P(rhs, evalctx, mod);
    const vt = (al_truthy(isf) ? "f64" : xaExprType(rhs, evalctx, mod));
    const nctx = xaCtxWithFix(xaCtxWithEnv(ctx, cons(cons(vn, [4n, 0n, 0n]), xaFnctxXfcenv(ctx))), cons(cons(vn, vt), xaFnctxXfcfix(ctx)));
    return xaF64abiRtLetExtend(isstar, tail(bnds), origctx, nctx, mod);
  }
}

/** Verify every `cond` clause body produces an unboxed `f64` under `$f64` ABI codegen. */
export function xaF64abiRtCondF64P(cls: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(tail(cl)) && al_truthy(xaF64abiRtIsF64P(xaTypeLastExpr(tail(cl)), ctx, mod)))) {
      return xaF64abiRtCondF64P(tail(cls), ctx, mod);
    } else {
      return null;
    }
  }
}

/** Determine whether an expression evaluates directly to an unboxed `f64` inside a `$f64` ABI function. */
export function xaF64abiRtIsF64P(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if (symbolp(expr)) {
    return al_equal(xaLexLookup(String(expr), xaFnctxXfcfix(ctx)), "f64");
  } else if (((pairp(expr) === null) || (symbolp(head(expr)) === null))) {
    return null;
  } else {
    const hn = String(head(expr));
    const args = tail(expr);
    const argc = xaListLen(args);
    if ((!(xaLexLookup(hn, xaFnctxXfcenv(ctx)) === null))) {
      return null;
    } else if (al_equal(hn, "progn")) {
      return (pairp(args) ? xaF64abiRtIsF64P(xaTypeLastExpr(args), ctx, mod) : null);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
      return (
        pairp(args)
          ? (
            pairp(tail(args))
              ? (() => {
                const ectx = xaF64abiRtLetExtend(al_equal(hn, "let*"), head(args), ctx, ctx, mod);
                return xaF64abiRtIsF64P(xaTypeLastExpr(tail(args)), ectx, mod);
              })()
              : null
          )
          : null
      );
    } else if (al_equal(hn, "cond")) {
      return (pairp(args) ? xaF64abiRtCondF64P(args, ctx, mod) : null);
    } else if ((al_equal(hn, "if") && al_equal(argc, 3n))) {
      return xaF64abiAllF64P(tail(args), ctx, mod);
    } else {
      if (al_truthy(xaSbHasP(hn, xaCmodXcmfuns(mod)))) {
        return al_or(xaO2FnF64abiP(hn, mod), () => pairp(xaF64StructAccIdx(hn, args, ctx, mod)));
      } else {
        return (
          (al_equal(argc, 1n) && (al_equal(hn, "f64") || al_equal(hn, "f64sqrt")))
            ? true
            : (
              (al_equal(argc, 2n) &&
                (al_equal(hn, "f64+") || al_equal(hn, "f64-") || al_equal(hn, "f64*") || al_equal(hn, "f64/")))
                ? true
                : (
                  (al_equal(argc, 2n) && (al_equal(hn, "__xa_raw_f64_ref") || al_equal(hn, "f64-vec-ref")))
                    ? true
                    : (
                      (al_equal(argc, 2n) &&
                        al_equal(hn, "at") &&
                        al_equal(xaExprType(head(args), ctx, mod), "f64-vec"))
                        ? true
                        : (
                          (argc >= 2n)
                            ? (
                              (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/"))
                                ? xaF64abiAllF64P(args, ctx, mod)
                                : null
                            )
                            : null
                        )
                    )
                )
            )
        );
      }
    }
  }
}

/** Check whether evaluating an `f64` RHS subexpression may issue a call that clobbers caller-saved XMM registers. */
export function xaF64abiHasCallLoop(stk: unknown, ctx: unknown, mod: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((symbolp(e) || numberp(e))) {
      return xaF64abiHasCallLoop(rem, ctx, mod);
    } else if (((pairp(e) === null) || (symbolp(head(e)) === null))) {
      return true;
    } else {
      const hn = String(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaF64abiHasCallLoop(rem, ctx, mod);
      } else if ((al_truthy(xaUnshadowedBuiltinP(hn, ctx, mod)) &&
        (al_equal(hn, "f64+") ||
          al_equal(hn, "f64-") ||
          al_equal(hn, "f64*") ||
          al_equal(hn, "f64/") ||
          al_equal(hn, "f64sqrt") ||
          al_equal(hn, "+") ||
          al_equal(hn, "-") ||
          al_equal(hn, "*") ||
          al_equal(hn, "/")))) {
        return xaF64abiHasCallLoop(xaAppendFast(args, rem), ctx, mod);
      } else {
        return true;
      }
    }
  }
}

/** Allocate `cnt` `rsp`-relative spill slots and return their slot indices paired with the updated context. */
export function xaCgF64abiAllocLocs(cnt: unknown, ctx: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return cons(reverse(acc), ctx);
  } else {
    const sp = xaCtxAllocSlot(ctx);
    return xaCgF64abiAllocLocs((cnt - 1n), tail(sp), cons(head(sp), acc));
  }
}

/** Evaluate mixed `f64` and GPR arguments for a nested `$f64` ABI call into their allocated `rsp`-relative staging slots. */
export function xaCgF64abiInEvalArgs(ptypes: unknown, args: unknown, flocs: unknown, glocs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const pt = head(ptypes);
    const arg = head(args);
    const saved = xaFnctxXfcslot(ctx);
    if (al_equal(pt, "f64")) {
      const rr = xaCgF64abiEmitF64(arg, 0n, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreXmm(head(flocs), 0n, tail(rr));
      return xaCgF64abiInEvalArgs(tail(ptypes), tail(args), tail(flocs), glocs, ctx1, m1);
    } else {
      const rr = xaCgF64abiEmitGpr(arg, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreSlot(head(glocs), 0n, tail(rr));
      return xaCgF64abiInEvalArgs(tail(ptypes), tail(args), flocs, tail(glocs), ctx1, m1);
    }
  }
}

/** Load staged unboxed `f64` call arguments from `rsp`-relative slots into `xmm0..k-1`. */
export function xaCgF64abiLoadXmmList(flocs: unknown, idx: unknown, mod: unknown): unknown {
  if ((flocs === null)) {
    return mod;
  } else {
    return xaCgF64abiLoadXmmList(tail(flocs), (idx + 1n), xaF64abiEmitLoadXmm(head(flocs), idx, mod));
  }
}

/** Load staged GPR call arguments from `rsp`-relative slots into System V argument registers. */
export function xaCgF64abiLoadGprList(glocs: unknown, idx: unknown, mod: unknown): unknown {
  if ((glocs === null)) {
    return mod;
  } else {
    return xaCgF64abiLoadGprList(tail(glocs), (idx + 1n), xaF64abiEmitLoadSlot(head(glocs), xaArgReg(idx), mod));
  }
}

/** Save live caller XMM registers `xmm0..k-1` into `rsp`-relative spill slots before a nested call. */
export function xaCgF64abiSaveXmms(idx: unknown, slocs: unknown, mod: unknown): unknown {
  if ((slocs === null)) {
    return mod;
  } else {
    return xaCgF64abiSaveXmms((idx + 1n), tail(slocs), xaF64abiEmitStoreXmm(head(slocs), idx, mod));
  }
}

/** Restore caller XMM registers `xmm0..k-1` from `rsp`-relative spill slots after a nested call. */
export function xaCgF64abiRestXmms(idx: unknown, slocs: unknown, mod: unknown): unknown {
  if ((slocs === null)) {
    return mod;
  } else {
    return xaCgF64abiRestXmms((idx + 1n), tail(slocs), xaF64abiEmitLoadXmm(head(slocs), idx, mod));
  }
}

/** Emit a call (or deferred epilogue tail-jump thunk) to another function's `$f64` unboxed-ABI entry point. */
export function xaCgF64abiCallOther(hname: unknown, args: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const frec = xaSbGetVal(hname, xaCmodXcmfuns(mod));
  const flbl = xaFnLblOf(head(frec), hname, mod);
  const ptypes = xaTypFnParams(hname, mod);
  const cts = xaF64abiCountParts(ptypes, 0n, 0n);
  const ngpr = head(cts);
  const nf64 = tail(cts);
  const savecnt = (al_equal(intail, true) ? 0n : dstxmm);
  const saved = xaFnctxXfcslot(ctx);
  const sa = xaCgF64abiAllocLocs(savecnt, ctx, null);
  const fa = xaCgF64abiAllocLocs(nf64, tail(sa), null);
  const ga = xaCgF64abiAllocLocs(ngpr, tail(fa), null);
  const slocs = head(sa);
  const flocs = head(fa);
  const glocs = head(ga);
  const ctx0 = tail(ga);
  const m0 = xaCgF64abiSaveXmms(0n, slocs, mod);
  const ev = xaCgF64abiInEvalArgs(ptypes, args, flocs, glocs, ctx0, m0);
  const ctx1 = xaCtxRestoreCar(saved, ev);
  const m1 = xaCgF64abiLoadXmmList(flocs, 0n, tail(ev));
  const m2 = xaCgF64abiLoadGprList(glocs, 0n, m1);
  const dest = (flbl + "$f64");
  if (al_equal(intail, true)) {
    const lp = xaCmodLabel(".Ltc", m2);
    const tlbl = head(lp);
    const m3 = xaEmit(tail(lp), jmp(tlbl));
    return cons(xaF64abiCtxAddThunk(ctx1, tlbl, dest), m3);
  } else {
    const m3 = xaEmit(m2, call(dest));
    const __th_1 = ((dstxmm > 0n) ? xaEmit(m3, movsdXx(dstxmm, 0n)) : m3);
    const __th_2 = xaCgF64abiRestXmms(0n, slocs, __th_1);
    return cons(ctx1, __th_2);
  }
}

/** Evaluate multiple changed self-TCO arguments into temporary `rsp`-relative slots inside a `$f64` ABI function. */
export function xaCgF64abiSelfEvalChg(chg: unknown, tmplocs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((chg === null)) {
    return cons(ctx, mod);
  } else {
    const it = head(chg);
    const arg = nth(0n, it);
    const pname = nth(1n, it);
    const tsl = head(tmplocs);
    const saved = xaFnctxXfcslot(ctx);
    if (al_equal(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64")) {
      const rr = xaCgF64abiEmitF64(arg, 0n, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreXmm(tsl, 0n, tail(rr));
      return xaCgF64abiSelfEvalChg(tail(chg), tail(tmplocs), ctx1, m1);
    } else {
      const rr = xaCgF64abiEmitGpr(arg, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreSlot(tsl, 0n, tail(rr));
      return xaCgF64abiSelfEvalChg(tail(chg), tail(tmplocs), ctx1, m1);
    }
  }
}

/** Copy evaluated self-TCO temporaries into parameter `rsp`-relative slots inside a `$f64` ABI function. */
export function xaCgF64abiSelfCopyChg(chg: unknown, tmplocs: unknown, ctx: unknown, mod: unknown): unknown {
  if ((chg === null)) {
    return mod;
  } else {
    const it = head(chg);
    const pname = nth(1n, it);
    const loc = nth(2n, it);
    const tsl = head(tmplocs);
    const psl = nth(1n, loc);
    const m1 = (
      al_equal(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64")
        ? xaF64abiEmitStoreXmm(psl, 0n, xaF64abiEmitLoadXmm(tsl, 0n, mod))
        : xaF64abiEmitStoreSlot(psl, 0n, xaF64abiEmitLoadSlot(tsl, 0n, mod))
    );
    return xaCgF64abiSelfCopyChg(tail(chg), tail(tmplocs), ctx, m1);
  }
}

/** Compile a self-recursive tail call inside a `$f64` ABI function by updating changed `rsp` slots and jumping to the body label. */
export function xaCgF64abiSelfTco(args: unknown, ctx: unknown, mod: unknown): unknown {
  const chg = xaSelfCollectChanged(args, xaFnctxXfcparams(ctx), xaFnctxXfcparlocs(ctx), ctx, null);
  if ((chg === null)) {
    return cons(ctx, xaEmit(mod, jmp(xaFnctxXfcbodylbl(ctx))));
  } else if ((tail(chg) === null)) {
    const it = head(chg);
    const arg = nth(0n, it);
    const pname = nth(1n, it);
    const psl = nth(1n, nth(2n, it));
    const saved = xaFnctxXfcslot(ctx);
    if (al_equal(xaLexLookup(pname, xaFnctxXfcfix(ctx)), "f64")) {
      const rr = xaCgF64abiEmitF64(arg, 0n, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreXmm(psl, 0n, tail(rr));
      return cons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))));
    } else {
      const rr = xaCgF64abiEmitGpr(arg, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, rr);
      const m1 = xaF64abiEmitStoreSlot(psl, 0n, tail(rr));
      return cons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))));
    }
  } else {
    const nchg = xaListLen(chg);
    const saved = xaFnctxXfcslot(ctx);
    const ta = xaCgF64abiAllocLocs(nchg, ctx, null);
    const tmplocs = head(ta);
    const ev = xaCgF64abiSelfEvalChg(chg, tmplocs, tail(ta), mod);
    const ctx1 = xaCtxRestoreCar(saved, ev);
    const m1 = xaCgF64abiSelfCopyChg(chg, tmplocs, ctx1, tail(ev));
    return cons(ctx1, xaEmit(m1, jmp(xaFnctxXfcbodylbl(ctx1))));
  }
}

/** Evaluate parallel `let` RHSs into `rsp`-relative slots (unboxed `f64` or tagged GPR) inside a `$f64` ABI function. */
export function xaCgF64abiBindLetEval(bnds: unknown, outerctx: unknown, ctx: unknown, mod: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [reverse(acc), ctx, mod];
  } else {
    const b = head(bnds);
    const vn = String(head(b));
    const rhs = nth(1n, b);
    const sp = xaCtxAllocSlot(ctx);
    const sl = head(sp);
    const ctx1 = tail(sp);
    const evctx = xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), outerctx), xaFnctxXfcenv(outerctx)), xaFnctxXfcfix(outerctx));
    const evctx2 = xaFnctxUpd(
      evctx,
      _maxslot,
      xaFnctxXfcmaxslot(ctx1),
      _boxed,
      null,
      _capt,
      xaFnctxXfccapt(ctx1),
      _mut,
      null,
      _leaf,
      null,
      _freeregs,
      null,
      _inlinedepth,
      0n
    );
    if (al_truthy(xaF64abiRtIsF64P(rhs, outerctx, mod))) {
      const rr = xaCgF64abiEmitF64(rhs, 0n, null, evctx2, mod);
      const ctx2 = xaF64abiCtxMerge(ctx1, head(rr));
      const m1 = xaF64abiEmitStoreXmm(sl, 0n, tail(rr));
      return xaCgF64abiBindLetEval(tail(bnds), outerctx, ctx2, m1, cons([vn, [4n, sl, 0n], "f64", rhs], acc));
    } else {
      const rr = xaCgF64abiEmitGpr(rhs, evctx2, mod);
      const ctx2 = xaF64abiCtxMerge(ctx1, head(rr));
      const m1 = xaF64abiEmitStoreSlot(sl, 0n, tail(rr));
      const ty = xaExprType(rhs, outerctx, mod);
      return xaCgF64abiBindLetEval(tail(bnds), outerctx, ctx2, m1, cons([vn, [4n, sl, 0n], ty, rhs], acc));
    }
  }
}

/** Install parallel `let` bindings and derived BCE facts into a `$f64` ABI body context. */
export function xaCgF64abiBindLetApplyLoop(pairs: unknown, allpairs: unknown, origctx: unknown, origfix: unknown, ctx: unknown, mod: unknown): unknown {
  if ((pairs === null)) {
    return ctx;
  } else {
    const p = head(pairs);
    const vn = nth(0n, p);
    const loc = nth(1n, p);
    const ty = nth(2n, p);
    const rhs = nth(3n, p);
    const nenv = cons(cons(vn, loc), xaFnctxXfcenv(ctx));
    const nfix0 = cons(cons(vn, ty), xaFnctxXfcfix(ctx));
    const nfix = (
      al_truthy(xaBceNameInPairsP(vn, tail(pairs)))
        ? nfix0
        : (() => {
          const rhsctx = xaCtxWithFix(origctx, origfix);
          const urhs = (al_truthy(xaUqWrapP(rhs)) ? nth(1n, tail(rhs)) : rhs);
          const lv = xaBceLenArg(urhs, rhsctx, mod);
          const shadp = ((lv === null) ? null : xaBceNameInPairsP(lv, allpairs));
          return xaBceAddBndChk(vn, loc, rhs, rhsctx, nenv, nfix0, shadp, mod);
        })()
    );
    const nctx = xaCtxWithFix(xaCtxWithEnv(ctx, nenv), nfix);
    return xaCgF64abiBindLetApplyLoop(tail(pairs), allpairs, origctx, origfix, nctx, mod);
  }
}

/** Entry point binding evaluated parallel `let` slots into a `$f64` ABI body context. */
export function xaCgF64abiBindLetApply(pairs: unknown, origctx: unknown, origfix: unknown, ctx: unknown, mod: unknown): unknown {
  return xaCgF64abiBindLetApplyLoop(pairs, pairs, origctx, origfix, ctx, mod);
}

/** Sequentially evaluate and bind `let*` slots (unboxed `f64` or tagged GPR with BCE facts) inside a `$f64` ABI function. */
export function xaCgF64abiBindLetstar(bnds: unknown, ctx: unknown, mod: unknown): unknown {
  if ((bnds === null)) {
    return cons(ctx, mod);
  } else {
    const b = head(bnds);
    const vn = String(head(b));
    const rhs = nth(1n, b);
    const sp = xaCtxAllocSlot(ctx);
    const sl = head(sp);
    const ctx1 = tail(sp);
    const loc = [4n, sl, 0n];
    if (al_truthy(xaF64abiRtIsF64P(rhs, ctx, mod))) {
      const rr = xaCgF64abiEmitF64(rhs, 0n, null, ctx1, mod);
      const ctx2 = xaF64abiCtxMergeOpen(ctx1, head(rr));
      const m1 = xaF64abiEmitStoreXmm(sl, 0n, tail(rr));
      const nenv = cons(cons(vn, loc), xaFnctxXfcenv(ctx2));
      const nfix = cons(cons(vn, "f64"), xaFnctxXfcfix(ctx2));
      const ctx3 = xaCtxWithFix(xaCtxWithEnv(ctx2, nenv), nfix);
      return xaCgF64abiBindLetstar(tail(bnds), ctx3, m1);
    } else {
      const rr = xaCgF64abiEmitGpr(rhs, ctx1, mod);
      const ctx2 = xaF64abiCtxMergeOpen(ctx1, head(rr));
      const m1 = xaF64abiEmitStoreSlot(sl, 0n, tail(rr));
      const ty = xaExprType(rhs, ctx, mod);
      const nenv = cons(cons(vn, loc), xaFnctxXfcenv(ctx2));
      const nfix0 = cons(cons(vn, ty), xaFnctxXfcfix(ctx2));
      const nfix = xaBceAddBnd(vn, loc, rhs, ctx, nenv, nfix0, m1);
      const ctx3 = xaCtxWithFix(xaCtxWithEnv(ctx2, nenv), nfix);
      return xaCgF64abiBindLetstar(tail(bnds), ctx3, m1);
    }
  }
}

/** Compile an expression sequence whose final expression yields an unboxed `f64` in `dstxmm`. */
export function xaCgF64abiEmitF64Seq(forms: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((forms === null)) {
    return cons(ctx, mod);
  } else if ((tail(forms) === null)) {
    return xaCgF64abiEmitF64(head(forms), dstxmm, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(forms), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgF64abiEmitF64Seq(tail(forms), dstxmm, intail, ctx1, tail(r1));
  }
}

/** Compile a `cond` returning an unboxed `f64` inside a `$f64` ABI function. */
export function xaCgF64abiEmitF64Cond(cls: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Lfc", mod);
    const ldone = head(lp);
    const rr = xaCgF64abiEmitF64CondLoop(cls, ldone, dstxmm, intail, ctx, tail(lp));
    const ctxf = xaCtxWithFix(head(rr), savedfix);
    if (al_equal(intail, true)) {
      return cons(ctxf, tail(rr));
    } else {
      return cons(ctxf, xaEmit(tail(rr), label(ldone)));
    }
  }
}

/** Emit sequential branches for an unboxed `f64`-returning `cond` with flow-sensitive true/false narrowing. */
export function xaCgF64abiEmitF64CondLoop(cls: unknown, ldone: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const cl = head(cls);
  const tst = head(cl);
  const body = tail(cl);
  if ((al_equal(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) === null))) {
    return xaCgF64abiEmitF64Seq(body, dstxmm, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const np = xaCmodLabel(".Lfn", mod);
    const lnxt = head(np);
    const rtst = xaCgF64abiBranch(tst, null, lnxt, ctx, tail(np));
    const ctx1 = xaCtxRestoreCar(saved, rtst);
    const ctxThn = xaNarrowCtxForTest(tst, ctx1, tail(rtst));
    const rb = xaCgF64abiEmitF64Seq(body, dstxmm, intail, ctxThn, tail(rtst));
    const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1));
    const m1 = (al_equal(intail, true) ? tail(rb) : xaEmit(tail(rb), jmp(ldone)));
    const m2 = xaEmit(m1, label(lnxt));
    const ctxEls = xaNarrowCtxForFalse(tst, ctx2, m2);
    return xaCgF64abiEmitF64CondLoop(tail(cls), ldone, dstxmm, intail, ctxEls, m2);
  }
}

/** Emit an unboxed `f64-vec-ref` directly into `dstxmm` inside a `$f64` ABI function with BCE bounds-check elision. */
export function xaCgF64abiVecref(v: unknown, i: unknown, dstxmm: unknown, ctx: unknown, mod: unknown): unknown {
  const inb = xaBceInboundsP(v, i, ctx, mod);
  if ((numberp(i) && (i >= 0n) && (i <= 268435455n))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(v, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return cons(
      ctx1,
      xaEmit(
        (
          al_truthy(inb)
            ? tail(r1)
            : xaEmit(xaEmit(tail(r1), movRm(1n, 0n, 3n)), cmpRi(1n, i), jcc("be", "rt_prim_oob"))
        ),
        movRm(0n, 0n, (11n + (i * 8n))),
        movqXr(dstxmm, 0n)
      )
    );
  } else {
    const pr = xaF64abiPairArgs(v, i, ctx, mod);
    const m3 = (
      al_truthy(inb)
        ? tail(pr)
        : (() => {
          const m1 = xaEmit(tail(pr), movRm(1n, 7n, 3n), shlRi(1n, 3n));
          const lp = xaCmodLabel(".Lfvp", m1);
          const lpos = head(lp);
          return xaEmit(
            xaEmit(tail(lp), cmpRi(6n, 0n)),
            jcc("ge", lpos),
            addRr(6n, 1n),
            label(lpos),
            cmpRr(6n, 1n),
            jcc("ae", "rt_prim_oob")
          );
        })()
    );
    const m4 = xaEmit(m3, leaRm(2n, 7n, 11n));
    const m5 = xaEmit(m4, addRr(2n, 6n));
    const m6 = xaEmit(m5, movRm(0n, 2n, 0n));
    return cons(head(pr), xaEmit(m6, movqXr(dstxmm, 0n)));
  }
}

/** Emit unboxed `f64` compound forms (`if`/`cond`/`let`/`let*`/struct getters/self-TCO/`$f64` calls/SSE2 arithmetic) into `dstxmm`. */
export function xaCgF64abiEmitF64Op(expr: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  const hn = String(head(expr));
  const args = tail(expr);
  const argc = xaListLen(args);
  if (al_equal(hn, "if")) {
    const saved = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const lepair = xaCmodLabel(".Lfe", mod);
    const lels = head(lepair);
    const rtst = xaCgF64abiBranch(head(args), null, lels, ctx, tail(lepair));
    const ctx1 = xaCtxRestoreCar(saved, rtst);
    const ctxThn = xaNarrowCtxForTest(head(args), ctx1, tail(rtst));
    const rthn = xaCgF64abiEmitF64(nth(1n, args), dstxmm, intail, ctxThn, tail(rtst));
    const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rthn), savedfix);
    const ctxEls = xaNarrowCtxForFalse(head(args), ctx2, tail(rthn));
    if (al_equal(intail, true)) {
      const m1 = xaEmit(tail(rthn), label(lels));
      const rels = xaCgF64abiEmitF64(nth(2n, args), dstxmm, true, ctxEls, m1);
      return cons(xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix), tail(rels));
    } else {
      const ldpair = xaCmodLabel(".Lfd", tail(rthn));
      const ldone = head(ldpair);
      const m1 = xaEmit(tail(ldpair), jmp(ldone));
      const m2 = xaEmit(m1, label(lels));
      const rels = xaCgF64abiEmitF64(nth(2n, args), dstxmm, null, ctxEls, m2);
      const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix);
      return cons(ctx3, xaEmit(tail(rels), label(ldone)));
    }
  } else if (al_equal(hn, "progn")) {
    return xaCgF64abiEmitF64Seq(args, dstxmm, intail, ctx, mod);
  } else if (al_equal(hn, "cond")) {
    return xaCgF64abiEmitF64Cond(args, dstxmm, intail, ctx, mod);
  } else if (al_equal(hn, "let")) {
    const savedenv = xaFnctxXfcenv(ctx);
    const savedslot = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const ev = xaCgF64abiBindLetEval(head(args), ctx, ctx, mod, null);
    const ctx1 = xaCgF64abiBindLetApply(nth(0n, ev), ctx, savedfix, nth(1n, ev), nth(2n, ev));
    const rb = xaCgF64abiEmitF64Seq(tail(args), dstxmm, intail, ctx1, nth(2n, ev));
    const ctxf = xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix);
    return cons(ctxf, tail(rb));
  } else if (al_equal(hn, "let*")) {
    const savedenv = xaFnctxXfcenv(ctx);
    const savedslot = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const bd = xaCgF64abiBindLetstar(head(args), ctx, mod);
    const rb = xaCgF64abiEmitF64Seq(tail(args), dstxmm, intail, head(bd), tail(bd));
    const ctxf = xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix);
    return cons(ctxf, tail(rb));
  } else if (((xaUnshadowedBuiltinP(hn, ctx, mod) === null) && al_truthy(xaSbHasP(hn, xaCmodXcmfuns(mod))))) {
    const accCi = xaF64StructAccIdx(hn, args, ctx, mod);
    if (pairp(accCi)) {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64abiEmitGpr(head(args), ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), movsdXm(dstxmm, 0n, (11n + ((tail(accCi) - 1n) * 8n))));
      return cons(ctx1, xaF64abiFinishRet(intail, ctx1, m1));
    } else if ((al_equal(intail, true) && al_equal(hn, xaFnctxXfcfn(ctx)))) {
      return xaCgF64abiSelfTco(args, ctx, mod);
    } else {
      const cr = xaCgF64abiCallOther(hn, args, dstxmm, intail, ctx, mod);
      return cons(head(cr), tail(cr));
    }
  } else if (al_equal(hn, "__xa_raw_f64_ref")) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(args), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), movsdXm(dstxmm, 0n, (11n + ((nth(1n, args) - 1n) * 8n))));
    return cons(ctx1, xaF64abiFinishRet(intail, ctx1, m1));
  } else if ((al_equal(hn, "f64-vec-ref") || al_equal(hn, "at"))) {
    const vr = xaCgF64abiVecref(head(args), nth(1n, args), dstxmm, ctx, mod);
    return cons(head(vr), xaF64abiFinishRet(intail, head(vr), tail(vr)));
  } else if (al_equal(hn, "f64")) {
    const a0 = head(args);
    if (al_truthy(xaF64abiRtIsF64P(a0, ctx, mod))) {
      return xaCgF64abiEmitF64(a0, dstxmm, intail, ctx, mod);
    } else if ((numberp(a0) && al_truthy(xaFixnumFits(a0)))) {
      const m1 = xaEmit(mod, movRi(0n, a0), cvtsi2sdXr(dstxmm, 0n));
      return cons(ctx, xaF64abiFinishRet(intail, ctx, m1));
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64abiEmitGpr(a0, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      return cons(
        ctx1,
        xaEmit(xaEmit(tail(r1), sarRi(0n, 3n)), cvtsi2sdXr(dstxmm, 0n), xaF64abiFinishRet(intail, ctx1))
      );
    }
  } else if (al_equal(hn, "f64sqrt")) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitF64(head(args), dstxmm, null, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), sqrtsdXx(dstxmm, dstxmm));
    return cons(ctx1, xaF64abiFinishRet(intail, ctx1, m1));
  } else if (((argc >= 3n) && (al_equal(hn, "+") || al_equal(hn, "*")))) {
    return xaCgF64abiEmitF64(xaF64LeftFold((al_equal(hn, "+") ? sym("f64+") : sym("f64*")), head(args), tail(args)), dstxmm, intail, ctx, mod);
  } else {
    const sseop = ((al_equal(hn, "f64+") || al_equal(hn, "+")) ? 86n : ((al_equal(hn, "f64-") || al_equal(hn, "-")) ? 87n : ((al_equal(hn, "f64*") || al_equal(hn, "*")) ? 88n : 89n)));
    const lhs = head(args);
    const rhs = nth(1n, args);
    const saved = xaFnctxXfcslot(ctx);
    if (((dstxmm >= 7n) || al_truthy(xaF64abiHasCallLoop([rhs], ctx, mod)))) {
      const sa = xaCgF64abiAllocLocs(dstxmm, ctx, null);
      const slocs = head(sa);
      const sp = xaCtxAllocSlot(tail(sa));
      const tmp = head(sp);
      const m0 = xaCgF64abiSaveXmms(0n, slocs, mod);
      const r1 = xaCgF64abiEmitF64(lhs, 0n, null, tail(sp), m0);
      const ctx1 = xaCtxRestoreCar(xaFnctxXfcslot(tail(sp)), r1);
      const m1 = xaF64abiEmitStoreXmm(tmp, 0n, tail(r1));
      const r2 = xaCgF64abiEmitF64(rhs, 0n, null, ctx1, m1);
      const ctx2 = xaCtxRestoreCar(saved, r2);
      const m2 = xaEmit(tail(r2), movsdXx(1n, 0n));
      const m3 = xaF64abiEmitLoadXmm(tmp, 0n, m2);
      const m4 = xaCmodEmit([sseop, 0n, 1n], m3);
      const __th_1 = (al_equal(dstxmm, 0n) ? m4 : xaEmit(m4, movsdXx(dstxmm, 0n)));
      const __th_2 = xaCgF64abiRestXmms(0n, slocs, __th_1);
      const __th_3 = xaF64abiFinishRet(intail, ctx2, __th_2);
      return cons(ctx2, __th_3);
    } else {
      const r1 = xaCgF64abiEmitF64(lhs, dstxmm, null, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const r2 = xaCgF64abiEmitF64(rhs, (dstxmm + 1n), null, ctx1, tail(r1));
      const ctx2 = xaCtxRestoreCar(saved, r2);
      const m1 = xaCmodEmit([sseop, dstxmm, (dstxmm + 1n)], tail(r2));
      return cons(ctx2, xaF64abiFinishRet(intail, ctx2, m1));
    }
  }
}

/** Entry point compiling an unboxed `f64` expression into `dstxmm` inside a `$f64` ABI function. */
export function xaCgF64abiEmitF64(expr: unknown, dstxmm: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if (symbolp(expr)) {
    const loc = xaLexLookup(String(expr), xaFnctxXfcenv(ctx));
    const m1 = xaF64abiEmitLoadXmm(nth(1n, loc), dstxmm, mod);
    return cons(ctx, xaF64abiFinishRet(intail, ctx, m1));
  } else {
    return xaCgF64abiEmitF64Op(expr, dstxmm, intail, ctx, mod);
  }
}

/** Short-circuit `(and ...)` in branch context inside a `$f64` ABI function. */
export function xaCgF64abiBranchAnd(args: unknown, wt: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, (al_truthy(wt) ? xaEmit(mod, jmp(lbl)) : mod));
  } else if ((tail(args) === null)) {
    return xaCgF64abiBranch(head(args), wt, lbl, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    if ((wt === null)) {
      const r1 = xaCgF64abiBranchAndFalse(args, lbl, ctx, mod);
      return cons(xaCtxWithFix(head(r1), savedfix), tail(r1));
    } else {
      const lp = xaCmodLabel(".Lfs", mod);
      const lskip = head(lp);
      const r1 = xaCgF64abiBranchAndTrue(args, lbl, lskip, ctx, tail(lp));
      return cons(xaCtxWithFix(head(r1), savedfix), xaEmit(tail(r1), label(lskip)));
    }
  }
}

/** Emit jump-on-false short-circuit tests for `(and ...)` inside a `$f64` ABI function. */
export function xaCgF64abiBranchAndFalse(args: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiBranch(head(args), null, lbl, ctx, mod);
    const ctx1 = xaNarrowCtxForTest(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgF64abiBranchAndFalse(tail(args), lbl, ctx1, tail(r1));
  }
}

/** Emit jump-on-true short-circuit tests for `(and ...)` inside a `$f64` ABI function. */
export function xaCgF64abiBranchAndTrue(args: unknown, lbl: unknown, lskip: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgF64abiBranch(head(args), true, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiBranch(head(args), null, lskip, ctx, mod);
    const ctx1 = xaNarrowCtxForTest(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgF64abiBranchAndTrue(tail(args), lbl, lskip, ctx1, tail(r1));
  }
}

/** Short-circuit `(or ...)` in branch context inside a `$f64` ABI function. */
export function xaCgF64abiBranchOr(args: unknown, wt: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, (al_truthy(wt) ? mod : xaEmit(mod, jmp(lbl))));
  } else if ((tail(args) === null)) {
    return xaCgF64abiBranch(head(args), wt, lbl, ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    if (al_truthy(wt)) {
      const r1 = xaCgF64abiBranchOrTrue(args, lbl, ctx, mod);
      return cons(xaCtxWithFix(head(r1), savedfix), tail(r1));
    } else {
      const lp = xaCmodLabel(".Lfs", mod);
      const lskip = head(lp);
      const r1 = xaCgF64abiBranchOrFalse(args, lbl, lskip, ctx, tail(lp));
      return cons(xaCtxWithFix(head(r1), savedfix), xaEmit(tail(r1), label(lskip)));
    }
  }
}

/** Emit jump-on-true short-circuit tests for `(or ...)` inside a `$f64` ABI function. */
export function xaCgF64abiBranchOrTrue(args: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiBranch(head(args), true, lbl, ctx, mod);
    const ctx1 = xaNarrowCtxForFalse(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgF64abiBranchOrTrue(tail(args), lbl, ctx1, tail(r1));
  }
}

/** Emit jump-on-false short-circuit tests for `(or ...)` inside a `$f64` ABI function. */
export function xaCgF64abiBranchOrFalse(args: unknown, lbl: unknown, lskip: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgF64abiBranch(head(args), null, lbl, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiBranch(head(args), true, lskip, ctx, mod);
    const ctx1 = xaNarrowCtxForFalse(head(args), xaCtxRestoreCar(saved, r1), tail(r1));
    return xaCgF64abiBranchOrFalse(tail(args), lbl, lskip, ctx1, tail(r1));
  }
}

/** Emit unboxed `ucomisd` comparison branches (preserving NaN semantics) inside a `$f64` ABI function. */
export function xaCgF64abiBranchF64cmp(hn: unknown, e1: unknown, e2: unknown, wt: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  const saved = xaFnctxXfcslot(ctx);
  const r1 = xaCgF64abiEmitF64(e1, 0n, null, ctx, mod);
  const ctx1 = xaCtxRestoreCar(saved, r1);
  const sp = xaCtxAllocSlot(ctx1);
  const sl = head(sp);
  const m1 = xaF64abiEmitStoreXmm(sl, 0n, tail(r1));
  const r2 = xaCgF64abiEmitF64(e2, 0n, null, tail(sp), m1);
  const ctx2 = xaCtxRestoreCar(saved, r2);
  const m2 = xaEmit(tail(r2), movsdXx(1n, 0n));
  const m3 = xaF64abiEmitLoadXmm(sl, 0n, m2);
  if ((al_equal(hn, "f64<") || al_equal(hn, "<"))) {
    if (al_truthy(wt)) {
      return cons(ctx2, xaEmit(m3, ucomisdXx(1n, 0n), jcc("a", lbl)));
    } else {
      return cons(ctx2, xaEmit(m3, ucomisdXx(1n, 0n), jcc("be", lbl)));
    }
  } else if ((al_equal(hn, "f64<=") || al_equal(hn, "<="))) {
    if (al_truthy(wt)) {
      return cons(ctx2, xaEmit(m3, ucomisdXx(1n, 0n), jcc("ae", lbl)));
    } else {
      return cons(ctx2, xaEmit(m3, ucomisdXx(1n, 0n), jcc("b", lbl)));
    }
  } else if ((al_equal(hn, "f64>") || al_equal(hn, ">"))) {
    if (al_truthy(wt)) {
      return cons(ctx2, xaEmit(m3, ucomisdXx(0n, 1n), jcc("a", lbl)));
    } else {
      return cons(ctx2, xaEmit(m3, ucomisdXx(0n, 1n), jcc("be", lbl)));
    }
  } else if ((al_equal(hn, "f64>=") || al_equal(hn, ">="))) {
    if (al_truthy(wt)) {
      return cons(ctx2, xaEmit(m3, ucomisdXx(0n, 1n), jcc("ae", lbl)));
    } else {
      return cons(ctx2, xaEmit(m3, ucomisdXx(0n, 1n), jcc("b", lbl)));
    }
  } else if (al_truthy(wt)) {
    const lp = xaCmodLabel(".Lfbf", m3);
    const lfail = head(lp);
    return cons(
      ctx2,
      xaEmit(xaEmit(tail(lp), ucomisdXx(0n, 1n)), jcc("b", lfail), jcc("e", lbl), label(lfail))
    );
  } else {
    return cons(ctx2, xaEmit(m3, ucomisdXx(0n, 1n), jcc("b", lbl), jcc("ne", lbl)));
  }
}

/** Fused conditional-branch codegen inside a `$f64` ABI function handling `and`/`or`/`not`, `f64` and fixnum comparisons, and GPR tests. */
export function xaCgF64abiBranch(expr: unknown, wt: unknown, lbl: unknown, ctx: unknown, mod: unknown): unknown {
  if ((expr === null)) {
    return cons(ctx, (al_truthy(wt) ? mod : xaEmit(mod, jmp(lbl))));
  } else if ((numberp(expr) || al_eq(expr, true))) {
    return cons(ctx, (al_truthy(wt) ? xaEmit(mod, jmp(lbl)) : mod));
  } else if ((symbolp(expr) && (xaLexLookup(String(expr), xaFnctxXfcenv(ctx)) === null))) {
    const isT = al_equal(String(expr), "t");
    return cons(ctx, (al_equal(isT, wt) ? xaEmit(mod, jmp(lbl)) : mod));
  } else if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = String(head(expr));
    const args = tail(expr);
    const argc = xaListLen(args);
    if (al_equal(hn, "and")) {
      return xaCgF64abiBranchAnd(args, wt, lbl, ctx, mod);
    } else if (al_equal(hn, "or")) {
      return xaCgF64abiBranchOr(args, wt, lbl, ctx, mod);
    } else if ((al_equal(argc, 1n) && (al_equal(hn, "not") || al_equal(hn, "null")))) {
      return xaCgF64abiBranch(head(args), al_bool((wt === null)), lbl, ctx, mod);
    } else if ((al_equal(argc, 2n) &&
      (al_equal(hn, "f64<") ||
        al_equal(hn, "f64<=") ||
        al_equal(hn, "f64>") ||
        al_equal(hn, "f64>=") ||
        al_equal(hn, "f64=") ||
        ((al_equal(hn, "<") || al_equal(hn, ">") || al_equal(hn, "=")) &&
          al_truthy(xaF64abiRtIsF64P(head(args), ctx, mod)) &&
          al_truthy(xaF64abiRtIsF64P(nth(1n, args), ctx, mod)))))) {
      return xaCgF64abiBranchF64cmp(hn, head(args), nth(1n, args), wt, lbl, ctx, mod);
    } else if ((al_equal(argc, 2n) &&
      (al_equal(hn, "fx<") ||
        al_equal(hn, "<") ||
        al_equal(hn, "fx<=") ||
        al_equal(hn, "<=") ||
        al_equal(hn, "fx>") ||
        al_equal(hn, ">") ||
        al_equal(hn, "fx>=") ||
        al_equal(hn, ">=") ||
        al_equal(hn, "fx=") ||
        al_equal(hn, "=")))) {
      const cc = ((al_equal(hn, "fx<") || al_equal(hn, "<")) ? "l" : ((al_equal(hn, "fx<=") || al_equal(hn, "<=")) ? "le" : ((al_equal(hn, "fx>") || al_equal(hn, ">")) ? "g" : ((al_equal(hn, "fx>=") || al_equal(hn, ">=")) ? "ge" : "e"))));
      const jcc = xaPickCc(cc, wt);
      const e1 = head(args);
      const e2 = nth(1n, args);
      if ((al_truthy(xaSmallFixImmP(e2)) && al_truthy(xaExprFixnumP(e1, ctx, mod)))) {
        const saved = xaFnctxXfcslot(ctx);
        const r1 = xaCgF64abiEmitGpr(e1, ctx, mod);
        const ctx1 = xaCtxRestoreCar(saved, r1);
        const m1 = xaEmit(tail(r1), cmpRi(0n, (e2 * 8n)));
        return cons(ctx1, xaEmit(m1, jcc(jcc, lbl)));
      } else {
        const isf1 = xaExprFixnumP(e1, ctx, mod);
        const isf2 = xaExprFixnumP(e2, ctx, mod);
        const pr = xaF64abiPairArgs(e1, e2, ctx, mod);
        const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
        const m1 = xaEmit(m0, cmpRr(7n, 6n));
        return cons(head(pr), xaEmit(m1, jcc(jcc, lbl)));
      }
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const r1 = xaCgF64abiEmitGpr(expr, ctx, mod);
      const ctx1 = xaCtxRestoreCar(saved, r1);
      const m1 = xaEmit(tail(r1), cmpRi(0n, 7n));
      return cons(ctx1, xaEmit(m1, jcc(xaPickCc("ne", wt), lbl)));
    }
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(expr, ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), cmpRi(0n, 7n));
    return cons(ctx1, xaEmit(m1, jcc(xaPickCc("ne", wt), lbl)));
  }
}

/** Compile an expression sequence yielding a tagged GPR value in rax inside a `$f64` ABI function. */
export function xaCgF64abiEmitGprSeq(forms: unknown, ctx: unknown, mod: unknown): unknown {
  if ((forms === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else if ((tail(forms) === null)) {
    return xaCgF64abiEmitGpr(head(forms), ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(forms), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgF64abiEmitGprSeq(tail(forms), ctx1, tail(r1));
  }
}

/** Compile value-producing short-circuiting `and`/`or` yielding a tagged GPR value inside a `$f64` ABI function. */
export function xaCgF64abiEmitAndor(isand: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  if ((args === null)) {
    return cons(ctx, (al_truthy(isand) ? xaEmit(mod, movRrip(0n, "rt_val_t")) : xaEmit(mod, movRi(0n, 7n))));
  } else if ((tail(args) === null)) {
    return xaCgF64abiEmitGpr(head(args), ctx, mod);
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Lfao", mod);
    const ldone = head(lp);
    const rr = xaCgF64abiEmitAndorLoop(isand, args, ldone, ctx, tail(lp));
    const ctxf = xaCtxWithFix(head(rr), savedfix);
    return cons(ctxf, xaEmit(tail(rr), label(ldone)));
  }
}

/** Emit short-circuit steps with true/false flow narrowing for GPR `and`/`or` inside a `$f64` ABI function. */
export function xaCgF64abiEmitAndorLoop(isand: unknown, args: unknown, ldone: unknown, ctx: unknown, mod: unknown): unknown {
  if ((tail(args) === null)) {
    return xaCgF64abiEmitGpr(head(args), ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(args), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m1 = xaEmit(tail(r1), cmpRi(0n, 7n));
    const m2 = xaEmit(m1, jcc((al_truthy(isand) ? "e" : "ne"), ldone));
    const ctx2 = (
      al_truthy(isand)
        ? xaNarrowCtxForTest(head(args), ctx1, m2)
        : xaNarrowCtxForFalse(head(args), ctx1, m2)
    );
    return xaCgF64abiEmitAndorLoop(isand, tail(args), ldone, ctx2, m2);
  }
}

/** Compile a tagged GPR-returning `cond` inside a `$f64` ABI function. */
export function xaCgF64abiEmitGprCond(cls: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else {
    const savedfix = xaFnctxXfcfix(ctx);
    const lp = xaCmodLabel(".Lfcg", mod);
    const ldone = head(lp);
    const rr = xaCgF64abiEmitGprCondLoop(cls, ldone, ctx, tail(lp));
    return cons(xaCtxWithFix(head(rr), savedfix), xaEmit(tail(rr), label(ldone)));
  }
}

/** Emit clauses of a GPR-returning `cond` with branch fusion and flow narrowing inside a `$f64` ABI function. */
export function xaCgF64abiEmitGprCondLoop(cls: unknown, ldone: unknown, ctx: unknown, mod: unknown): unknown {
  if ((cls === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else {
    const cl = head(cls);
    const tst = head(cl);
    const body = tail(cl);
    if ((al_equal(tst, true) && (xaLexLookup("t", xaFnctxXfcenv(ctx)) === null))) {
      return xaCgF64abiEmitGprSeq(body, ctx, mod);
    } else {
      const saved = xaFnctxXfcslot(ctx);
      const np = xaCmodLabel(".Lfcn", mod);
      const lnxt = head(np);
      const rtst = xaCgF64abiBranch(tst, null, lnxt, ctx, tail(np));
      const ctx1 = xaCtxRestoreCar(saved, rtst);
      const ctxThn = xaNarrowCtxForTest(tst, ctx1, tail(rtst));
      const rb = xaCgF64abiEmitGprSeq(body, ctxThn, tail(rtst));
      const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rb), xaFnctxXfcfix(ctx1));
      const m1 = xaEmit(tail(rb), jmp(ldone));
      const m2 = xaEmit(m1, label(lnxt));
      const ctxEls = xaNarrowCtxForFalse(tst, ctx2, m2);
      return xaCgF64abiEmitGprCondLoop(tail(cls), ldone, ctxEls, m2);
    }
  }
}

/** Emit inline `u8-vec-ref`/`i32-vec-ref`/`vec-ref` inside a `$f64` ABI function using `rsp`-relative spills and BCE. */
export function xaCgF64abiGprPvecref(ty: unknown, sub: unknown, isbytes: unknown, isi32: unknown, slowlbl: unknown, args: unknown, ctx: unknown, mod: unknown): unknown {
  const vexpr = head(args);
  const iexpr = nth(1n, args);
  const ispv = al_equal(xaExprType(vexpr, ctx, mod), ty);
  const ifix = xaExprFixnumP(iexpr, ctx, mod);
  const inb = xaBceInboundsP(vexpr, iexpr, ctx, mod);
  const pr = xaF64abiPairArgs(vexpr, iexpr, ctx, mod);
  const ctx1 = head(pr);
  if ((al_truthy(ispv) && al_truthy(ifix) && al_truthy(inb))) {
    if (al_truthy(isbytes)) {
      return cons(
        ctx1,
        xaEmit(
          xaEmit(tail(pr), movRr(1n, 6n)),
          sarRi(1n, 3n),
          leaRm(2n, 7n, 11n),
          xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
          shlRi(0n, 3n)
        )
      );
    } else {
      return cons(ctx1, xaEmit(xaEmit(tail(pr), leaRm(2n, 7n, 11n)), addRr(2n, 6n), movRm(0n, 2n, 0n)));
    }
  } else {
    const lp1 = xaCmodLabel(".Ls", tail(pr));
    const lslow = head(lp1);
    const lp2 = xaCmodLabel(".Ld", tail(lp1));
    const ldone = head(lp2);
    const m7 = xaCgPvecTag5Chk(ispv, sub, 7n, lslow, tail(lp2));
    const m8 = xaCgVecrefIdxTag(ifix, lslow, m7);
    if (al_truthy(isbytes)) {
      const m9 = xaEmit(m8, movRr(1n, 6n));
      const m10 = xaEmit(m9, sarRi(1n, 3n));
      return cons(
        ctx1,
        xaEmit(
          (al_truthy(inb) ? m10 : xaEmit(m10, movRm(2n, 7n, 3n), cmpRr(1n, 2n), jcc("ae", lslow))),
          leaRm(2n, 7n, 11n),
          xaCmodEmit([(al_truthy(isi32) ? 120n : 40n), 0n, 2n, 1n]),
          shlRi(0n, 3n),
          label(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([9n, slowlbl]),
          xaCmodEmitCold([7n, ldone])
        )
      );
    } else {
      return cons(
        ctx1,
        xaEmit(
          (
            al_truthy(inb)
              ? m8
              : xaEmit(m8, movRm(1n, 7n, 3n), shlRi(1n, 3n), cmpRr(6n, 1n), jcc("ae", lslow))
          ),
          leaRm(2n, 7n, 11n),
          addRr(2n, 6n),
          movRm(0n, 2n, 0n),
          label(ldone),
          xaCmodEmitCold([0n, lslow]),
          xaCmodEmitCold([9n, slowlbl]),
          xaCmodEmitCold([7n, ldone])
        )
      );
    }
  }
}

/** Dispatch compound GPR-valued expressions (`if`/`cond`/`let`/`let*`/`and`/`or`/`$f64` calls/builtins) inside a `$f64` ABI function. */
export function xaCgF64abiEmitGprForm(expr: unknown, ctx: unknown, mod: unknown): unknown {
  const hn = String(head(expr));
  const args = tail(expr);
  const argc = xaListLen(args);
  if (al_equal(hn, "quote")) {
    return cons(ctx, xaCgQuoteInto(head(args), 0n, mod));
  } else if (al_equal(hn, "progn")) {
    return xaCgF64abiEmitGprSeq(args, ctx, mod);
  } else if (al_equal(hn, "and")) {
    return xaCgF64abiEmitAndor(true, args, ctx, mod);
  } else if (al_equal(hn, "or")) {
    return xaCgF64abiEmitAndor(null, args, ctx, mod);
  } else if (al_equal(hn, "cond")) {
    return xaCgF64abiEmitGprCond(args, ctx, mod);
  } else if (al_equal(hn, "if")) {
    const saved = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const lepair = xaCmodLabel(".Lfge", mod);
    const lels = head(lepair);
    const rtst = xaCgF64abiBranch(head(args), null, lels, ctx, tail(lepair));
    const ctx1 = xaCtxRestoreCar(saved, rtst);
    const ctxThn = xaNarrowCtxForTest(head(args), ctx1, tail(rtst));
    const rthn = xaCgF64abiEmitGpr(nth(1n, args), ctxThn, tail(rtst));
    const ctx2 = xaCtxWithFix(xaCtxRestoreCar(saved, rthn), savedfix);
    const ldpair = xaCmodLabel(".Lfgd", tail(rthn));
    const ldone = head(ldpair);
    const m1 = xaEmit(tail(ldpair), jmp(ldone));
    const m2 = xaEmit(m1, label(lels));
    const ctxEls = xaNarrowCtxForFalse(head(args), ctx2, m2);
    const rels = (
      al_equal(argc, 3n)
        ? xaCgF64abiEmitGpr(nth(2n, args), ctxEls, m2)
        : cons(ctxEls, xaEmit(m2, movRi(0n, 7n)))
    );
    const ctx3 = xaCtxWithFix(xaCtxRestoreCar(saved, rels), savedfix);
    return cons(ctx3, xaEmit(tail(rels), label(ldone)));
  } else if (al_equal(hn, "let")) {
    const savedenv = xaFnctxXfcenv(ctx);
    const savedslot = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const ev = xaCgF64abiBindLetEval(head(args), ctx, ctx, mod, null);
    const ctx1 = xaCgF64abiBindLetApply(nth(0n, ev), ctx, savedfix, nth(1n, ev), nth(2n, ev));
    const rb = xaCgF64abiEmitGprSeq(tail(args), ctx1, nth(2n, ev));
    const ctxf = xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix);
    return cons(ctxf, tail(rb));
  } else if (al_equal(hn, "let*")) {
    const savedenv = xaFnctxXfcenv(ctx);
    const savedslot = xaFnctxXfcslot(ctx);
    const savedfix = xaFnctxXfcfix(ctx);
    const bd = xaCgF64abiBindLetstar(head(args), ctx, mod);
    const rb = xaCgF64abiEmitGprSeq(tail(args), head(bd), tail(bd));
    const ctxf = xaCtxWithFix(xaCtxWithEnv(xaCtxRestoreCar(savedslot, rb), savedenv), savedfix);
    return cons(ctxf, tail(rb));
  } else if (((xaUnshadowedBuiltinP(hn, ctx, mod) === null) && al_truthy(xaO2FnF64abiP(hn, mod)))) {
    return xaCgF64abiCallOther(hn, args, 0n, null, ctx, mod);
  } else {
    return xaCgF64abiEmitGprBi(hn, args, argc, ctx, mod);
  }
}

/** Entry point compiling a tagged GPR expression into rax inside a `$f64` ABI function. */
export function xaCgF64abiEmitGpr(expr: unknown, ctx: unknown, mod: unknown): unknown {
  if ((symbolp(expr) && al_equal(xaLexLookup(String(expr), xaFnctxXfcfix(ctx)), "f64"))) {
    return cons(ctx, mod);
  } else if (((expr === null) || numberp(expr) || symbolp(expr) || al_eq(expr, true))) {
    return cons(ctx, xaEmitAtomInto(expr, 0n, ctx, mod));
  } else if ((pairp(expr) === null)) {
    return cons(ctx, xaEmit(mod, movRi(0n, 7n)));
  } else {
    return xaCgF64abiEmitGprForm(expr, ctx, mod);
  }
}

/** Whitelist pure 1-3 argument builtins callable via `xa-f64abi-fixed*` inside a `$f64` ABI function. */
export function xaF64abiSafeFixedBiP(hn: unknown, argc: unknown): unknown {
  if (al_equal(argc, 1n)) {
    return (
      al_equal(hn, "car") ||
      (
        al_equal(hn, "cdr") ||
        (
          al_equal(hn, "pairp") ||
          (
            al_equal(hn, "symbolp") ||
            (
              al_equal(hn, "stringp") ||
              (
                al_equal(hn, "numberp") ||
                (
                  al_equal(hn, "vecp") ||
                  (
                    al_equal(hn, "mapp") ||
                    (
                      al_equal(hn, "slicep") ||
                      (
                        al_equal(hn, "f64p") ||
                        (
                          al_equal(hn, "i64-vecp") ||
                          (
                            al_equal(hn, "f64-vecp") ||
                            (
                              al_equal(hn, "f32-vecp") ||
                              (
                                al_equal(hn, "i32-vecp") ||
                                (
                                  al_equal(hn, "u8-vecp") ||
                                  (
                                    al_equal(hn, "string-length") ||
                                    (
                                      al_equal(hn, "vec-len") ||
                                      (
                                        al_equal(hn, "f64-vec-len") ||
                                        (
                                          al_equal(hn, "i64-vec-len") ||
                                          (
                                            al_equal(hn, "f32-vec-len") ||
                                            (
                                              al_equal(hn, "i32-vec-len") ||
                                              (
                                                al_equal(hn, "u8-vec-len") ||
                                                (
                                                  al_equal(hn, "u8-vec-sum") ||
                                                  (al_equal(hn, "slice-len") || (al_equal(hn, "len") || al_equal(hn, "length")))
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
  } else if (al_equal(argc, 2n)) {
    return (
      al_equal(hn, "fx/") ||
      (al_equal(hn, "fxmod") || (al_equal(hn, "char-code-at") || al_equal(hn, "byte")))
    );
  } else {
    return (al_equal(argc, 3n) && al_equal(hn, "u8-vec-find"));
  }
}

/** Compile inline fixnum ops, boolean/eq ops, packed-vec refs, and whitelisted runtime builtins in `$f64` ABI GPR mode. */
export function xaCgF64abiEmitGprBi(hn: unknown, args: unknown, argc: unknown, ctx: unknown, mod: unknown): unknown {
  if ((al_equal(argc, 1n) && al_equal(hn, "fx-"))) {
    const isf = xaExprFixnumP(head(args), ctx, mod);
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(args), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m0 = xaCgChkFixReg(0n, isf, tail(r1));
    return cons(ctx1, xaEmit(m0, negR(0n)));
  } else if ((al_equal(argc, 2n) &&
    (al_equal(hn, "fx+") ||
      al_equal(hn, "fx-") ||
      al_equal(hn, "fxand") ||
      al_equal(hn, "fxor") ||
      al_equal(hn, "fxxor")))) {
    const op = (al_equal(hn, "fx+") ? 23n : (al_equal(hn, "fx-") ? 24n : (al_equal(hn, "fxand") ? 26n : (al_equal(hn, "fxor") ? 25n : 27n))));
    const isf1 = xaExprFixnumP(head(args), ctx, mod);
    const isf2 = xaExprFixnumP(nth(1n, args), ctx, mod);
    const pr = xaF64abiPairArgs(head(args), nth(1n, args), ctx, mod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(0n, 7n));
    return cons(head(pr), xaCmodEmit([op, 0n, 6n], m1));
  } else if ((al_equal(argc, 2n) && al_equal(hn, "fx*"))) {
    const isf1 = xaExprFixnumP(head(args), ctx, mod);
    const isf2 = xaExprFixnumP(nth(1n, args), ctx, mod);
    const pr = xaF64abiPairArgs(head(args), nth(1n, args), ctx, mod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(0n, 7n));
    const m2 = xaEmit(m1, sarRi(0n, 3n));
    return cons(head(pr), xaEmit(m2, imulRr(0n, 6n)));
  } else if ((al_equal(argc, 2n) && al_equal(hn, "fxshl"))) {
    const isf1 = xaExprFixnumP(head(args), ctx, mod);
    const isf2 = xaExprFixnumP(nth(1n, args), ctx, mod);
    const pr = xaF64abiPairArgs(head(args), nth(1n, args), ctx, mod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(1n, 6n));
    const m2 = xaEmit(m1, sarRi(1n, 3n));
    const m3 = xaEmit(m2, movRr(0n, 7n));
    return cons(head(pr), xaEmit(m3, shlRcl(0n)));
  } else if ((al_equal(argc, 2n) && al_equal(hn, "fxshr"))) {
    const isf1 = xaExprFixnumP(head(args), ctx, mod);
    const isf2 = xaExprFixnumP(nth(1n, args), ctx, mod);
    const pr = xaF64abiPairArgs(head(args), nth(1n, args), ctx, mod);
    const m0 = xaCgChkFix2(isf1, isf2, tail(pr));
    const m1 = xaEmit(m0, movRr(1n, 6n));
    const m2 = xaEmit(m1, sarRi(1n, 3n));
    const m3 = xaEmit(m2, movRr(0n, 7n));
    const m4 = xaEmit(m3, sarRi(0n, 3n));
    const m5 = xaEmit(m4, sarRcl(0n));
    return cons(head(pr), xaEmit(m5, shlRi(0n, 3n)));
  } else if ((al_equal(argc, 1n) && (al_equal(hn, "not") || al_equal(hn, "null")))) {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(args), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    const m0 = xaEmit(tail(r1), cmpRi(0n, 7n));
    return cons(ctx1, xaEmitBoolCmov("e", m0));
  } else if ((al_equal(argc, 2n) && al_equal(hn, "eq"))) {
    const pr = xaF64abiPairArgs(head(args), nth(1n, args), ctx, mod);
    const m1 = xaEmit(tail(pr), cmpRr(7n, 6n));
    return cons(head(pr), xaEmitBoolCmov("e", m1));
  } else if ((al_equal(argc, 2n) && al_equal(hn, "u8-vec-ref"))) {
    return xaCgF64abiGprPvecref("u8-vec", 248n, true, null, "rt_b_u8_vec_ref", args, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hn, "i32-vec-ref"))) {
    return xaCgF64abiGprPvecref("i32-vec", 184n, true, true, "rt_b_i32_vec_ref", args, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hn, "vec-ref"))) {
    return xaCgF64abiGprPvecref("vec", 104n, null, null, "rt_b_vec_ref", args, ctx, mod);
  } else if ((al_equal(argc, 2n) && al_equal(hn, "at"))) {
    const at = xaExprType(head(args), ctx, mod);
    if (al_equal(at, "u8-vec")) {
      return xaCgF64abiGprPvecref("u8-vec", 248n, true, null, "rt_b_u8_vec_ref", args, ctx, mod);
    } else if (al_equal(at, "i32-vec")) {
      return xaCgF64abiGprPvecref("i32-vec", 184n, true, true, "rt_b_i32_vec_ref", args, ctx, mod);
    } else if (al_equal(at, "vec")) {
      return xaCgF64abiGprPvecref("vec", 104n, null, null, "rt_b_vec_ref", args, ctx, mod);
    } else {
      return xaF64abiFixed2("rt_b_at", head(args), nth(1n, args), ctx, mod);
    }
  } else if (((al_equal(argc, 2n) &&
      (al_equal(hn, "f64<") ||
        al_equal(hn, "f64<=") ||
        al_equal(hn, "f64>") ||
        al_equal(hn, "f64>=") ||
        al_equal(hn, "f64="))) ||
    (al_equal(argc, 2n) &&
      (al_equal(hn, "fx<") ||
        al_equal(hn, "fx<=") ||
        al_equal(hn, "fx>") ||
        al_equal(hn, "fx>=") ||
        al_equal(hn, "fx=") ||
        al_equal(hn, "<") ||
        al_equal(hn, "<=") ||
        al_equal(hn, ">") ||
        al_equal(hn, ">=") ||
        al_equal(hn, "="))))) {
    const lp1 = xaCmodLabel(".Lbt", mod);
    const ltrue = head(lp1);
    const lp2 = xaCmodLabel(".Lbd", tail(lp1));
    const ldone = head(lp2);
    const rb = xaCgF64abiBranch(cons(stringToSymbol(hn), args), true, ltrue, ctx, tail(lp2));
    const m1 = xaEmit(tail(rb), movRi(0n, 7n));
    const m2 = xaEmit(m1, jmp(ldone));
    const m3 = xaEmit(m2, label(ltrue));
    const m4 = xaEmit(m3, movRrip(0n, "rt_val_t"));
    return cons(head(rb), xaEmit(m4, label(ldone)));
  } else if ((xaF64abiSafeFixedBiP(hn, argc) === null)) {
    throw new Error(("f64abi: forbidden runtime call in $f64 body: " + hn));
  } else {
    const binfo = xaBuiltinInfo(hn);
    const flbl = nth(1n, binfo);
    if (al_equal(argc, 1n)) {
      return xaF64abiFixed1(flbl, head(args), ctx, mod);
    } else if (al_equal(argc, 2n)) {
      return xaF64abiFixed2(flbl, head(args), nth(1n, args), ctx, mod);
    } else {
      return xaF64abiFixed3(flbl, head(args), nth(1n, args), nth(2n, args), ctx, mod);
    }
  }
}

/** Compile a top-level `$f64` ABI function body sequence, emitting intermediate forms for GPR effects and the final form into `xmm0`. */
export function xaCgF64abiSeq(forms: unknown, intail: unknown, ctx: unknown, mod: unknown): unknown {
  if ((forms === null)) {
    return cons(ctx, mod);
  } else if ((tail(forms) === null)) {
    return xaCgF64abiEmitF64(head(forms), 0n, intail, ctx, mod);
  } else {
    const saved = xaFnctxXfcslot(ctx);
    const r1 = xaCgF64abiEmitGpr(head(forms), ctx, mod);
    const ctx1 = xaCtxRestoreCar(saved, r1);
    return xaCgF64abiSeq(tail(forms), intail, ctx1, tail(r1));
  }
}

/** Top-level driver compiling an unboxed `$f64` ABI function body and returning its final context, tail thunks, and updated module. */
export function xaCgF64abiFn(body: unknown, retlbl: unknown, ctx0: unknown, mod: unknown): unknown {
  const ctxin = xaFnctxUpd(
    ctx0,
    _boxed,
    null,
    _capt,
    [retlbl],
    _mut,
    null,
    _leaf,
    null,
    _freeregs,
    null,
    _inlinedepth,
    0n
  );
  const res = xaCgF64abiSeq(body, true, ctxin, mod);
  const ctxf = head(res);
  return [ctxf, xaF64abiCtxThunks(ctxf), tail(res)];
}

