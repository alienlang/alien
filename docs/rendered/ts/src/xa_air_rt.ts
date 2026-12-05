// [Alien pure view (ts) | 330 fns, 0 structs | 0 effectful]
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Normalizes an Alien-S v2 keyword (symbol, string, or nil) to a lowercase string for dispatch. */
export function xaAirRtKwStr(x: unknown): unknown {
  if ((x === null)) {
    return "nil";
  } else if (symbolp(x)) {
    return symbolToString(x);
  } else if (stringp(x)) {
    return stringDowncase(x);
  } else {
    return null;
  }
}

/** Extracts a routine, data, or symbol label name verbatim from a string or symbol. */
export function xaAirRtLblStr(x: unknown): unknown {
  if (stringp(x)) {
    return x;
  } else if (symbolp(x)) {
    return symbolToString(x);
  } else {
    return null;
  }
}

/**
 * Parses and validates an Alien-S v2 type designator against the AIR type system: a scalar type name, or a
 * `(vec ELEM LANES)` SIMD vector type (canonicalized by the AIR type parser).
 */
export function xaAirRtParseTy(x: unknown): unknown {
  if (symbolp(x)) {
    const s = symbolToString(x);
    if (al_truthy(xaAirTypeValidP(s))) {
      return s;
    } else {
      throw new Error(("xa-air-rt: invalid type " + s));
    }
  } else if (stringp(x)) {
    if (al_truthy(xaAirTypeValidP(x))) {
      return x;
    } else {
      throw new Error(("xa-air-rt: invalid type " + x));
    }
  } else if (pairp(x)) {
    const r = xaAirParseType(x);
    if (al_truthy(xaAirErrP(r))) {
      throw new Error(tail(r));
    } else {
      return tail(r);
    }
  } else {
    throw new Error("xa-air-rt: type must be symbol, string or (vec ELEM LANES)");
  }
}

/** Wraps a list of SSA variable names into (var name) AIR operands in original order. */
export function xaAirRtRevMapVars(vnames: unknown, acc: unknown): unknown {
  if ((vnames === null)) {
    return reverse(acc);
  } else {
    return xaAirRtRevMapVars(tail(vnames), cons([sym("var"), head(vnames)], acc));
  }
}

/** Tail-recursive equality membership check for small Stage-0 slot-ID and symbol lists. */
export function xaAirRtInListP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirRtInListP(x, tail(xs));
  }
}

/** Removes all occurrences of a symbol from a list while preserving relative order. */
export function xaAirRtDelSymLoop(xs: unknown, nm: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(head(xs), nm)) {
    return xaAirRtDelSymLoop(tail(xs), nm, acc);
  } else {
    return xaAirRtDelSymLoop(tail(xs), nm, cons(head(xs), acc));
  }
}

/** Allocates a fresh 7-slot hot / 9-slot cold SSA lowering state for one Alien-S v2 routine. */
export function xaAirRtMkSt(target: unknown, fnSigs: unknown, fnRets: unknown): unknown {
  return [
    0n,
    null,
    null,
    [0n, new Map(), new Map(), new Map(), null, target, fnSigs, fnRets, null],
    0n,
    new Map(),
    null
  ];
}

/** Reports whether the lowerer currently has an open basic block accepting instructions. */
export function xaAirRtStOpenP(st: unknown): unknown {
  return al_bool((!(al_vec_ref(st, 6n) === null)));
}

/** Returns the label name of the currently open basic block, or nil when closed. */
export function xaAirRtStBname(st: unknown): unknown {
  const b = al_vec_ref(st, 6n);
  if ((b === null)) {
    return null;
  } else {
    return al_vec_ref(b, 0n);
  }
}

/** Returns the SSA block-parameter list of the currently open basic block, or nil when closed. */
export function xaAirRtStBparams(st: unknown): unknown {
  const b = al_vec_ref(st, 6n);
  if ((b === null)) {
    return null;
  } else {
    return al_vec_ref(b, 1n);
  }
}

/** Returns the attribute list (e.g. loop-header) of the currently open basic block. */
export function xaAirRtStBattrs(st: unknown): unknown {
  const b = al_vec_ref(st, 6n);
  if ((b === null)) {
    return null;
  } else {
    return al_vec_ref(b, 2n);
  }
}

/** Returns the reversed instruction accumulator for the currently open basic block. */
export function xaAirRtStInsts(st: unknown): unknown {
  return al_vec_ref(st, 1n);
}

/** Returns the reversed list of already-closed raw basic blocks for the current routine. */
export function xaAirRtStFblks(st: unknown): unknown {
  return al_vec_ref(st, 2n);
}

/** Returns the next monotonically increasing SSA value-ID counter from the hot state. */
export function xaAirRtStVid(st: unknown): unknown {
  return al_vec_ref(st, 0n);
}

/** Returns the next basic-block-ID counter from the hot state. */
export function xaAirRtStBid(st: unknown): unknown {
  return al_vec_ref(st, 4n);
}

/** Returns the map of already-allocated SSA value and block names to prevent collisions. */
export function xaAirRtStUsed(st: unknown): unknown {
  return al_vec_ref(st, 5n);
}

/** Returns the next lexical variable slot-ID counter from the cold state. */
export function xaAirRtStSid(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 0n);
}

/** Returns the lexical variable-name to slot-ID map active at the current program point. */
export function xaAirRtStEnv(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 1n);
}

/** Returns the slot-ID to AIR type map for all lexical variables in the current routine. */
export function xaAirRtStStys(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 2n);
}

/** Returns the current SSA operand map (slot-ID -> AIR operand) tracking mutable variable versions. */
export function xaAirRtStSvals(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 3n);
}

/** Returns the stack of enclosing while-loop descriptors used to lower break and continue. */
export function xaAirRtStLoops(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 4n);
}

/** Returns the compilation target string ("x86-64", "aarch64", or "portable") for impl selection. */
export function xaAirRtStTarget(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 5n);
}

/** Returns the module-wide routine-name to return-type-list map for call lowering. */
export function xaAirRtStSigs(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 6n);
}

/** Returns the declared return-type list of the routine currently being lowered. */
export function xaAirRtStRets(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 7n);
}

/** Returns the ordered list of in-scope lexical slot IDs eligible for join-point block parameters. */
export function xaAirRtStAsids(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 3n), 8n);
}

/** Functionally replaces the 9-slot cold state vector while keeping all hot slots. */
export function xaAirRtStWithCold(st: unknown, ncold: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    ncold,
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    al_vec_ref(st, 6n)
  ];
}

/** Updates the open basic block descriptor, current instruction list, and closed block list. */
export function xaAirRtStSetBlk(st: unknown, cbid: unknown, bname: unknown, bparams: unknown, battrs: unknown, instsRev: unknown, fblksRev: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    instsRev,
    fblksRev,
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    ((cbid === null) ? null : [bname, bparams, battrs])
  ];
}

/** Updates the SSA value/block ID counters and reserved-name set after allocating a fresh name. */
export function xaAirRtStSetIds(st: unknown, vid: unknown, bid: unknown, used: unknown): unknown {
  return [vid, al_vec_ref(st, 1n), al_vec_ref(st, 2n), al_vec_ref(st, 3n), bid, used, al_vec_ref(st, 6n)];
}

/** Replaces lexical environment, slot-type/value maps, and active slot-ID list on scope changes. */
export function xaAirRtStSetVars(st: unknown, sidCnt: unknown, env: unknown, stys: unknown, svals: unknown, asids: unknown): unknown {
  const c = al_vec_ref(st, 3n);
  return xaAirRtStWithCold(st, [
    sidCnt,
    env,
    stys,
    svals,
    al_vec_ref(c, 4n),
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    asids
  ]);
}

/** Replaces only the current slot-ID to SSA-operand map (used on set! and CFG joins). */
export function xaAirRtStSetSvals(st: unknown, svals: unknown): unknown {
  const c = al_vec_ref(st, 3n);
  return xaAirRtStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    svals,
    al_vec_ref(c, 4n),
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n)
  ]);
}

/** Replaces the active while-loop stack when entering or leaving a loop body. */
export function xaAirRtStSetLoops(st: unknown, loops: unknown): unknown {
  const c = al_vec_ref(st, 3n);
  return xaAirRtStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    al_vec_ref(c, 3n),
    loops,
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n)
  ]);
}

/** Probes prefixed numeric candidates until finding an unused SSA value or block name. */
export function xaAirRtFreshNameLoop(pfx: unknown, id: unknown, used: unknown): unknown {
  const cand = (pfx + numberToString(id));
  if (al_truthy(xaSbHasP(cand, used))) {
    return xaAirRtFreshNameLoop(pfx, al_wrap((id + 1n)), used);
  } else {
    return [cand, al_wrap((id + 1n)), xaSbPut(cand, true, used)];
  }
}

/** Allocates a collision-free SSA value name with the given prefix and advances the value counter. */
export function xaAirRtFreshVal(pfx: unknown, st: unknown): unknown {
  const r = xaAirRtFreshNameLoop(pfx, xaAirRtStVid(st), xaAirRtStUsed(st));
  return cons(nth(0n, r), xaAirRtStSetIds(st, nth(1n, r), xaAirRtStBid(st), nth(2n, r)));
}

/** Allocates a collision-free basic block label with the given prefix and advances the block counter. */
export function xaAirRtFreshBlk(pfx: unknown, st: unknown): unknown {
  const r = xaAirRtFreshNameLoop(pfx, xaAirRtStBid(st), xaAirRtStUsed(st));
  return cons(nth(0n, r), xaAirRtStSetIds(st, xaAirRtStVid(st), nth(1n, r), nth(2n, r)));
}

/** Opens a new basic block with empty instruction list, ready to receive lowered AIR instructions. */
export function xaAirRtOpenBlk(bname: unknown, bparams: unknown, battrs: unknown, st: unknown): unknown {
  return xaAirRtStSetBlk(st, 1n, bname, bparams, battrs, null, xaAirRtStFblks(st));
}

/** Appends an AIR instruction to the currently open block, dropping instructions in unreachable code. */
export function xaAirRtPushInst(ins: unknown, st: unknown): unknown {
  if ((!al_truthy(xaAirRtStOpenP(st)))) {
    return st;
  } else {
    return [
      al_vec_ref(st, 0n),
      cons(ins, al_vec_ref(st, 1n)),
      al_vec_ref(st, 2n),
      al_vec_ref(st, 3n),
      al_vec_ref(st, 4n),
      al_vec_ref(st, 5n),
      al_vec_ref(st, 6n)
    ];
  }
}

/** Finalizes the open basic block with its terminator and pushes it onto the closed-blocks list. */
export function xaAirRtCloseBlk(term: unknown, st: unknown): unknown {
  if ((!al_truthy(xaAirRtStOpenP(st)))) {
    return st;
  } else {
    const fb = [xaAirRtStBname(st), xaAirRtStBparams(st), reverse(xaAirRtStInsts(st)), term, xaAirRtStBattrs(st)];
    return xaAirRtStSetBlk(st, null, null, null, null, null, cons(fb, xaAirRtStFblks(st)));
  }
}

/**
 * Emits a single-result AIR instruction with attributes, returning ((var . ty) . next-state); the fresh
 * name and the instruction push share one hot-state rebuild (the push is dropped in unreachable code).
 */
export function xaAirRtEmit1Attrs(pfx: unknown, ty: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  const r = xaAirRtFreshNameLoop(pfx, al_vec_ref(st, 0n), al_vec_ref(st, 5n));
  const vn = head(r);
  const ins = xaAirMkInst([[vn, ty]], op, args, null, null, attrs);
  const insts = ((al_vec_ref(st, 6n) === null) ? al_vec_ref(st, 1n) : cons(ins, al_vec_ref(st, 1n)));
  return cons(
    cons([sym("var"), vn], ty),
    [
      nth(1n, r),
      insts,
      al_vec_ref(st, 2n),
      al_vec_ref(st, 3n),
      al_vec_ref(st, 4n),
      nth(2n, r),
      al_vec_ref(st, 6n)
    ]
  );
}

/** Emits a single-result AIR instruction without extra attributes, returning ((var . ty) . next-state). */
export function xaAirRtEmit1(pfx: unknown, ty: unknown, op: unknown, args: unknown, st: unknown): unknown {
  return xaAirRtEmit1Attrs(pfx, ty, op, args, null, st);
}

/** Emits a zero-result side-effecting AIR instruction carrying explicit attributes (e.g. memory ordering). */
export function xaAirRtEmit0Attrs(op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  return xaAirRtPushInst(xaAirMkInst(null, op, args, null, null, attrs), st);
}

/** Emits a zero-result side-effecting AIR instruction (stores, fences, memcpy, void calls). */
export function xaAirRtEmit0(op: unknown, args: unknown, st: unknown): unknown {
  return xaAirRtEmit0Attrs(op, args, null, st);
}

/** Allocates a new lexical slot ID, binding a source variable name to its AIR type and initial operand. */
export function xaAirRtBindSlot(nm: unknown, ty: unknown, op: unknown, st: unknown): unknown {
  const sid = xaAirRtStSid(st);
  const env = xaSbPut(nm, sid, xaAirRtStEnv(st));
  const stys = xaSbPut(sid, ty, xaAirRtStStys(st));
  const svals = xaSbPut(sid, op, xaAirRtStSvals(st));
  const asids = cons(sid, xaAirRtStAsids(st));
  return xaAirRtStSetVars(st, al_wrap((sid + 1n)), env, stys, svals, asids);
}

/** Collects identifier names introduced by a let/let* /let-mv binding list for shadowing analysis. */
export function xaAirRtExtractBindingsNames(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return acc;
  } else {
    const b = head(bs);
    if ((pairp(b) && pairp(tail(b)))) {
      const nm = xaAirIdentStr(head(b));
      return xaAirRtExtractBindingsNames(tail(bs), (stringp(nm) ? cons(nm, acc) : acc));
    } else {
      return xaAirRtExtractBindingsNames(tail(bs), acc);
    }
  }
}

/** Masks shadowed local variable names to nil in a scan environment so inner set! forms are ignored. */
export function xaAirRtShadowEnv(names: unknown, env: unknown): unknown {
  if ((names === null)) {
    return env;
  } else {
    return xaAirRtShadowEnv(tail(names), xaSbPut(head(names), null, env));
  }
}

/** Worklist-scans a while-loop body for outer slot IDs mutated by set! to determine loop-header SSA params. */
export function xaAirRtScanMutLoop(wl: unknown, sidsRev: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return reverse(sidsRev);
  } else {
    const item = head(wl);
    const rem = tail(wl);
    const form = head(item);
    const env = tail(item);
    if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
      return xaAirRtScanMutLoop(rem, sidsRev, seen);
    } else {
      const hd = xaAirRtKwStr(head(form));
      if (al_equal(hd, "set!")) {
        const nm = xaAirIdentStr(nth(1n, form));
        const h = (stringp(nm) ? xaSbGet(nm, env) : null);
        const sid = ((h === null) ? null : tail(h));
        if (((!(sid === null)) && (xaAirRtInListP(sid, seen) === null))) {
          return xaAirRtScanMutLoop(rem, cons(sid, sidsRev), cons(sid, seen));
        } else {
          return xaAirRtScanMutLoop(rem, sidsRev, seen);
        }
      } else if ((al_equal(hd, "let") || al_equal(hd, "let*"))) {
        const bnames = xaAirRtExtractBindingsNames(nth(1n, form), null);
        const nenv = xaAirRtShadowEnv(bnames, env);
        const body = tail(tail(form));
        const wl1 = xaAirRtPushForms(body, nenv, rem);
        return xaAirRtScanMutLoop(wl1, sidsRev, seen);
      } else if (al_equal(hd, "let-mv")) {
        const bnames = xaAirRtExtractBindingsNames(nth(1n, form), null);
        const nenv = xaAirRtShadowEnv(bnames, env);
        const body = tail(tail(tail(form)));
        const wl1 = xaAirRtPushForms(body, nenv, rem);
        return xaAirRtScanMutLoop(wl1, sidsRev, seen);
      } else if (al_equal(hd, "if")) {
        const w0 = ((xaListLen(form) >= 4n) ? cons(cons(nth(3n, form), env), rem) : rem);
        const w1 = ((xaListLen(form) >= 3n) ? cons(cons(nth(2n, form), env), w0) : w0);
        return xaAirRtScanMutLoop(w1, sidsRev, seen);
      } else if ((al_equal(hd, "progn") ||
        al_equal(hd, "when") ||
        al_equal(hd, "unless") ||
        al_equal(hd, "while"))) {
        const sub = (al_equal(hd, "progn") ? tail(form) : tail(tail(form)));
        return xaAirRtScanMutLoop(xaAirRtPushForms(sub, env, rem), sidsRev, seen);
      } else if (al_equal(hd, "impl")) {
        const wl1 = xaAirRtPushImplBodies(tail(form), env, rem);
        return xaAirRtScanMutLoop(wl1, sidsRev, seen);
      } else {
        return xaAirRtScanMutLoop(rem, sidsRev, seen);
      }
    }
  }
}

/** Pairs each form with its lexical scan environment and prepends them onto the mutation-scan worklist. */
export function xaAirRtPushFormsAcc(xs: unknown, env: unknown, acc: unknown, wl: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(acc, wl);
  } else {
    return xaAirRtPushFormsAcc(tail(xs), env, cons(cons(head(xs), env), acc), wl);
  }
}

/** Enqueues a sequence of AST forms under one scan environment onto the mutation-scan worklist. */
export function xaAirRtPushForms(xs: unknown, env: unknown, wl: unknown): unknown {
  return xaAirRtPushFormsAcc(xs, env, null, wl);
}

/** Enqueues all target-conditional (impl ...) arm bodies for conservative loop-mutation analysis. */
export function xaAirRtPushImplBodies(arms: unknown, env: unknown, wl: unknown): unknown {
  if ((arms === null)) {
    return wl;
  } else {
    const arm = head(arms);
    return xaAirRtPushImplBodies(tail(arms), env, (pairp(arm) ? xaAirRtPushForms(tail(arm), env, wl) : wl));
  }
}

/** Parses an Alien-S v2 routine parameter list ((name ty) ...) into AIR parameter descriptors. */
export function xaAirRtParseParamList(pforms: unknown, acc: unknown): unknown {
  if ((pforms === null)) {
    return reverse(acc);
  } else {
    const p = head(pforms);
    if ((!(pairp(p) && al_equal(xaListLen(p), 2n)))) {
      throw new Error("xa-air-rt: routine param must be (name ty)");
    } else {
      const nm = xaAirIdentStr(nth(0n, p));
      const ty = xaAirRtParseTy(nth(1n, p));
      return xaAirRtParseParamList(tail(pforms), cons([nm, ty, null], acc));
    }
  }
}

/** Parses and validates a routine's (-> (ty ...)) return-type list. */
export function xaAirRtParseRetList(rforms: unknown, acc: unknown): unknown {
  if ((rforms === null)) {
    return reverse(acc);
  } else {
    return xaAirRtParseRetList(tail(rforms), cons(xaAirRtParseTy(head(rforms)), acc));
  }
}

/** Extracts string label aliases from an (entry ...) routine attribute. */
export function xaAirRtParseEntryNames(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const s = xaAirRtLblStr(head(xs));
    if (stringp(s)) {
      return xaAirRtParseEntryNames(tail(xs), cons(s, acc));
    } else {
      throw new Error("xa-air-rt: invalid entry alias name");
    }
  }
}

/** Parses a routine's (attrs ...) clause into normalized AIR attribute strings and (entry ...) pairs. */
export function xaAirRtParseAttrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const a = head(xs);
    if ((symbolp(a) || stringp(a))) {
      return xaAirRtParseAttrs(tail(xs), cons(xaAirRtKwStr(a), acc));
    } else if ((pairp(a) && al_truthy(xaAirProperListP(a)))) {
      const hd = xaAirRtKwStr(head(a));
      if (al_equal(hd, "entry")) {
        return xaAirRtParseAttrs(tail(xs), cons(cons("entry", xaAirRtParseEntryNames(tail(a), null)), acc));
      } else {
        return xaAirRtParseAttrs(tail(xs), cons(cons(hd, tail(a)), acc));
      }
    } else {
      throw new Error("xa-air-rt: invalid routine attr");
    }
  }
}

/** Parses a top-level (routine name params [-> rets] [(attrs ...)] body...) header. */
export function xaAirRtParseRoutineHdr(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form)) && (xaListLen(form) >= 3n)))) {
    throw new Error("xa-air-rt: malformed routine form");
  } else {
    const hd = xaAirRtKwStr(nth(0n, form));
    const fname = xaAirRtLblStr(nth(1n, form));
    const params = xaAirRtParseParamList(nth(2n, form), null);
    const tail0 = tail(tail(tail(form)));
    const hasArrow = (pairp(tail0) && al_equal(xaAirRtKwStr(head(tail0)), "->"));
    const rets = (
      al_truthy(hasArrow)
        ? (() => {
          const rf = nth(1n, tail0);
          if ((rf === null)) {
            return null;
          } else {
            return xaAirRtParseRetList(rf, null);
          }
        })()
        : null
    );
    const tail1 = (al_truthy(hasArrow) ? tail(tail(tail0)) : tail0);
    const hasAttrs = (pairp(tail1) && (pairp(head(tail1)) && al_equal(xaAirRtKwStr(head(head(tail1))), "attrs")));
    const attrs = (al_truthy(hasAttrs) ? xaAirRtParseAttrs(tail(head(tail1)), null) : null);
    const body = (al_truthy(hasAttrs) ? tail(tail1) : tail1);
    if (((!(al_equal(hd, "routine"))) || (!stringp(fname)))) {
      throw new Error("xa-air-rt: expected (routine name ...)");
    } else {
      return [fname, params, rets, attrs, body];
    }
  }
}

/** Reports whether an external hand-assembled trampoline symbol is a non-GC leaf (read/write only). */
export function xaAirRtNogcExtP(fnm: unknown): unknown {
  return al_equal(fnm, "rt_sha256_blocks_shani");
}

/** Seeds the routine signature map with return types for hand-assembled trampolines and GC/allocator entries. */
export function xaAirRtDefaultSigs(): unknown {
  const m = new Map();
  const m_2 = xaSbPut("rt_gc_entry", null, m);
  const m_3 = xaSbPut("rt_alloc", ["i64"], m_2);
  const m_4 = xaSbPut("rt_alloc_slow", ["i64"], m_3);
  const m_5 = xaSbPut("rt_call_clo", ["val"], m_4);
  const m_6 = xaSbPut("rt_call_clo_vec", ["val"], m_5);
  const m_7 = xaSbPut("rt_clone_thread", ["i64"], m_6);
  const m_8 = xaSbPut("rt_jit_invoke_tramp", ["val"], m_7);
  const m_9 = xaSbPut("rt_sb_longjmp", null, m_8);
  const m_10 = xaSbPut("rt_sha256_blocks_shani", null, m_9);
  const m_11 = xaSbPut("rt_b_xa_try", ["val"], m_10);
  const m_12 = xaSbPut("rt_unwind_return", null, m_11);
  const m_13 = xaSbPut("rt_lib_run_init_on_tc", ["i64"], m_12);
  const m_14 = xaSbPut("xa_init_program", null, m_13);
  return m_14;
}

/** Pre-scans module forms to collect every routine's declared return-type list before lowering calls. */
export function xaAirRtScanModSigs(forms: unknown, sigs: unknown): unknown {
  if ((forms === null)) {
    return sigs;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const hdr = xaAirRtParseRoutineHdr(f);
      return xaAirRtScanModSigs(tail(forms), xaSbPut(nth(0n, hdr), nth(2n, hdr), sigs));
    } else {
      return xaAirRtScanModSigs(tail(forms), sigs);
    }
  }
}

/** Returns true if form x is a proper list of exact length n. */
export function xaAirRtSFormP(x: unknown, n: unknown): unknown {
  return (pairp(x) ? (al_truthy(xaAirProperListP(x)) ? al_bool((xaListLen(x) === n)) : null) : null);
}

/** Validates a typed Alien-S identifier symbol, rejecting empty, nil/t, and reserved xa-s- names. */
export function xaAirRtSName(x: unknown): unknown {
  if ((symbolp(x) && (!(x === null)) && (!(al_eq(x, true))))) {
    const s = symbolToString(x);
    if ((al_len(s) === 0n)) {
      throw new Error("Alien-S: empty identifier");
    } else if (((al_len(s) >= 5n) && al_equal(al_sub(s, 0n, 5n), "xa-s-"))) {
      throw new Error("Alien-S: names beginning with xa-s- are reserved");
    } else {
      return s;
    }
  } else {
    throw new Error("Alien-S: expected an identifier");
  }
}

/** Looks up an identifier in the typed Alien-S lexical environment or fails on unbound names. */
export function xaAirRtSBinding(x: unknown, env: unknown): unknown {
  const nm = xaAirRtSName(x);
  const entry = xaSbGet(nm, env);
  if ((entry === null)) {
    throw new Error(("Alien-S: unbound name " + nm));
  } else {
    return tail(entry);
  }
}

/** Resolves a borrowed byte-slice parameter binding, rejecting scalar i64 locals. */
export function xaAirRtSSlice(x: unknown, env: unknown): unknown {
  const b = xaAirRtSBinding(x, env);
  if (pairp(b)) {
    return b;
  } else {
    throw new Error("Alien-S: expected a (slice u8) parameter");
  }
}

/** Resolve a writable (slice u8 mut) parameter binding, rejecting read-only slices and scalars. */
export function xaAirRtSMutSlice(x: unknown, env: unknown): unknown {
  const b = xaAirRtSBinding(x, env);
  if ((pairp(b) && al_truthy(nth(2n, b)))) {
    return b;
  } else {
    throw new Error("Alien-S: put! requires a (slice u8 mut) parameter");
  }
}

/** Parses typed Alien-S parameters into the lexical env, flattened 64-bit ABI params, and hoisted ptr binds. */
export function xaAirRtSParams(ps: unknown, env: unknown, abiRev: unknown, ptrRev: unknown): unknown {
  if ((ps === null)) {
    return [env, reverse(abiRev), reverse(ptrRev)];
  } else {
    const p = head(ps);
    const valid = (
      al_truthy(xaAirRtSFormP(p, 2n))
        ? true
        : (() => { throw new Error("Alien-S: expected (name type) parameter"); })()
    );
    const nm = xaAirRtSName(head(p));
    const ty = nth(1n, p);
    if ((!(xaSbGet(nm, env) === null))) {
      throw new Error(("Alien-S: duplicate parameter " + nm));
    } else if (al_eq(ty, sym("i64"))) {
      return xaAirRtSParams(tail(ps), xaSbPut(nm, sym("i64"), env), cons(p, abiRev), ptrRev);
    } else if ((al_equal(ty, [sym("slice"), sym("u8")]) || al_equal(ty, [sym("slice"), sym("u8"), sym("mut")]))) {
      const base = stringToSymbol(("xa-s-base-" + nm));
      const len_2 = stringToSymbol(("xa-s-len-" + nm));
      const ptr = stringToSymbol(("xa-s-ptr-" + nm));
      const mut = al_equal(ty, [sym("slice"), sym("u8"), sym("mut")]);
      return xaAirRtSParams(tail(ps), xaSbPut(nm, [ptr, len_2, mut], env), cons([len_2, sym("i64")], cons([base, sym("i64")], abiRev)), cons([ptr, sym("ptr"), [sym("i64->ptr"), base]], ptrRev));
    } else {
      throw new Error("Alien-S: expected i64, (slice u8), or (slice u8 mut) parameter");
    }
  }
}

/** Atom naming the constant zero in bounds facts. */
export function xaAirRtSZero(): unknown {
  return "xa-s-zero";
}

/** Returns true if k is an integer with |k| < 2^31, the only constants bounds facts carry. */
export function xaAirRtSSmallP(k: unknown): unknown {
  return (
    numberp(k) &&
    (al_bool((!f64p(k))) && (al_bool((k >= -2147483648n)) && al_bool((k <= 2147483647n))))
  );
}

/** Records fact a - b <= c, dropping trivial or oversized facts and keeping only the tightest c per (a, b). */
export function xaAirRtSFactAdd(fs: unknown, a: unknown, b: unknown, c: unknown): unknown {
  if ((!al_truthy(xaAirRtSSmallP(c)))) {
    return fs;
  } else if ((al_equal(a, b) && (c >= 0n))) {
    return fs;
  } else {
    return xaAirRtSFactAddLoop(fs, fs, a, b, c, null);
  }
}

/** Scans for an existing (a b c') fact: keeps fs when c' <= c, replaces it when c is tighter, else prepends. */
export function xaAirRtSFactAddLoop(fs: unknown, xs: unknown, a: unknown, b: unknown, c: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons([a, b, c], fs);
  } else if ((al_equal(nth(0n, head(xs)), a) && al_equal(nth(1n, head(xs)), b))) {
    if ((nth(2n, head(xs)) <= c)) {
      return fs;
    } else {
      return xaRevPrepend(acc, cons([a, b, c], tail(xs)));
    }
  } else {
    return xaAirRtSFactAddLoop(fs, tail(xs), a, b, c, cons(head(xs), acc));
  }
}

/** Records every fact of xs into fs. */
export function xaAirRtSFactAddAll(fs: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return fs;
  } else {
    return xaAirRtSFactAddAll(xaAirRtSFactAdd(fs, nth(0n, head(xs)), nth(1n, head(xs)), nth(2n, head(xs))), tail(xs));
  }
}

/** One Bellman-Ford pass: each fact (a b c) relaxes edge b -> a with weight c; returns (changed . dist). */
export function xaAirRtSRelax(cs: unknown, dist: unknown, changed: unknown): unknown {
  if ((cs === null)) {
    return cons(changed, dist);
  } else {
    const c = head(cs);
    const db = xaSbGetVal(nth(1n, c), dist);
    if ((db === null)) {
      return xaAirRtSRelax(tail(cs), dist, changed);
    } else {
      const nd = (db + nth(2n, c));
      const da = xaSbGetVal(nth(0n, c), dist);
      if (((da === null) || (nd < da))) {
        return xaAirRtSRelax(tail(cs), xaSbPut(nth(0n, c), nd, dist), true);
      } else {
        return xaAirRtSRelax(tail(cs), dist, changed);
      }
    }
  }
}

/** Repeats relaxation passes until stable; returns nil if a pass still changes after the bound (contradictory facts). */
export function xaAirRtSDistsLoop(fs: unknown, dist: unknown, rounds: unknown): unknown {
  const r = xaAirRtSRelax(fs, dist, null);
  if ((head(r) === null)) {
    return tail(r);
  } else if ((rounds <= 0n)) {
    return null;
  } else {
    return xaAirRtSDistsLoop(fs, tail(r), al_wrap((rounds - 1n)));
  }
}

/** Maps each atom x reachable from src to the tightest c with x - src <= c, or nil when the facts contradict. */
export function xaAirRtSDists(fs: unknown, src: unknown): unknown {
  return xaAirRtSDistsLoop(fs, xaSbPut(src, 0n, new Map()), xaListLen(fs));
}

/** Returns the tightest derivable c with a - b <= c, or nil when unbounded or contradictory. */
export function xaAirRtSBound(fs: unknown, a: unknown, b: unknown): unknown {
  if (al_equal(a, b)) {
    return 0n;
  } else {
    const d = xaAirRtSDists(fs, b);
    if ((d === null)) {
      return null;
    } else {
      return xaSbGetVal(a, d);
    }
  }
}

/** Returns true if fs holds a direct fact (a b c') with c' <= c (the common one-step case, no path search). */
export function xaAirRtSDirectP(fs: unknown, a: unknown, b: unknown, c: unknown): unknown {
  if ((fs === null)) {
    return null;
  } else if ((al_equal(nth(0n, head(fs)), a) && al_equal(nth(1n, head(fs)), b) && (nth(2n, head(fs)) <= c))) {
    return true;
  } else {
    return xaAirRtSDirectP(tail(fs), a, b, c);
  }
}

/** Returns true if a - b <= c follows from fs. */
export function xaAirRtSProve(fs: unknown, a: unknown, b: unknown, c: unknown): unknown {
  if (al_truthy(xaAirRtSDirectP(fs, a, b, c))) {
    return true;
  } else {
    const k = xaAirRtSBound(fs, a, b);
    return (al_bool((!(k === null))) && al_bool((k <= c)));
  }
}

/** Reverses every fact edge, so distances from x give bounds of x - y instead of y - x. */
export function xaAirRtSRev(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    return xaAirRtSRev(tail(fs), cons([nth(1n, head(fs)), nth(0n, head(fs)), nth(2n, head(fs))], acc));
  }
}

/** Collects the distinct atoms mentioned by fs onto acc. */
export function xaAirRtSAtoms(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    const a = nth(0n, head(fs));
    const b = nth(1n, head(fs));
    const acc1 = (al_truthy(xaAirRtInListP(a, acc)) ? acc : cons(a, acc));
    return xaAirRtSAtoms(tail(fs), (al_truthy(xaAirRtInListP(b, acc1)) ? acc1 : cons(b, acc1)));
  }
}

/** Adds edge (atom src 0) for every atom, giving one source that reaches the whole fact graph. */
export function xaAirRtSSrcEdges(atoms: unknown, src: unknown, acc: unknown): unknown {
  if ((atoms === null)) {
    return acc;
  } else {
    return xaAirRtSSrcEdges(tail(atoms), src, cons([head(atoms), src, 0n], acc));
  }
}

/** Returns true unless fs is contradictory (a negative cycle, i.e. an unreachable program point). */
export function xaAirRtSFeasibleP(fs: unknown): unknown {
  return al_bool((!(xaAirRtSDists(xaAirRtSSrcEdges(xaAirRtSAtoms(fs, null), "xa-s-src", fs), "xa-s-src") === null)));
}

/**
 * Splits fs around atom x into (ins outs rest): ins are (u x c) facts and outs are (x v c) facts. A self-loop
 * (x x c) (c < 0: contradictory facts, an unreachable point) moves to rest as (zero zero c), keeping the
 * contradiction without mentioning x.
 */
export function xaAirRtSSplit(fs: unknown, x: unknown, ins: unknown, outs: unknown, rest: unknown): unknown {
  if ((fs === null)) {
    return [ins, outs, rest];
  } else if ((al_equal(nth(0n, head(fs)), x) && al_equal(nth(1n, head(fs)), x))) {
    return xaAirRtSSplit(tail(fs), x, ins, outs, cons([xaAirRtSZero(), xaAirRtSZero(), nth(2n, head(fs))], rest));
  } else if (al_equal(nth(1n, head(fs)), x)) {
    return xaAirRtSSplit(tail(fs), x, cons(head(fs), ins), outs, rest);
  } else if (al_equal(nth(0n, head(fs)), x)) {
    return xaAirRtSSplit(tail(fs), x, ins, cons(head(fs), outs), rest);
  } else {
    return xaAirRtSSplit(tail(fs), x, ins, outs, cons(head(fs), rest));
  }
}

/** Combines one (u x c1) fact with every (x v c2) fact into u - v <= c1 + c2. */
export function xaAirRtSElimPair(in_: unknown, outs: unknown, fs: unknown): unknown {
  if ((outs === null)) {
    return fs;
  } else {
    return xaAirRtSElimPair(in_, tail(outs), xaAirRtSFactAdd(fs, nth(0n, in_), nth(1n, head(outs)), (nth(2n, in_) + nth(2n, head(outs)))));
  }
}

/** Combines every (u x c1) fact with every (x v c2) fact. */
export function xaAirRtSElimIns(ins: unknown, outs: unknown, fs: unknown): unknown {
  if ((ins === null)) {
    return fs;
  } else {
    return xaAirRtSElimIns(tail(ins), outs, xaAirRtSElimPair(head(ins), outs, fs));
  }
}

/** Forgets atom x but keeps every fact it implied between other atoms (Fourier-Motzkin elimination). */
export function xaAirRtSElim(fs: unknown, x: unknown): unknown {
  const sp = xaAirRtSSplit(fs, x, null, null, null);
  return xaAirRtSElimIns(nth(0n, sp), nth(1n, sp), nth(2n, sp));
}

/** Eliminates every atom named in xs. */
export function xaAirRtSElimAll(fs: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return fs;
  } else {
    return xaAirRtSElimAll(xaAirRtSElim(fs, head(xs)), tail(xs));
  }
}

/**
 * Rewrites facts for x := x + k: (x b c) becomes (x b c+k) and (a x c) becomes (a x c-k); a self-loop
 * (x x c) is unchanged by the shift.
 */
export function xaAirRtSShift(fs: unknown, x: unknown, k: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    const f = head(fs);
    const a = nth(0n, f);
    const b = nth(1n, f);
    const c = nth(2n, f);
    return xaAirRtSShift(tail(fs), x, k, ((al_equal(a, x) && al_equal(b, x)) ? xaAirRtSFactAdd(acc, a, b, c) : (al_equal(a, x) ? xaAirRtSFactAdd(acc, a, b, (c + k)) : (al_equal(b, x) ? xaAirRtSFactAdd(acc, a, b, (c - k)) : xaAirRtSFactAdd(acc, a, b, c)))));
  }
}

/** Returns the larger of two bounds. */
export function xaAirRtSMax(a: unknown, b: unknown): unknown {
  if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/** Adds the join of both paths' bounds of each a - src (a in atoms) to acc. */
export function xaAirRtSJoinDst(atoms: unknown, src: unknown, d1: unknown, d2: unknown, acc: unknown): unknown {
  if ((atoms === null)) {
    return acc;
  } else {
    const a = head(atoms);
    const e1 = (((d1 === null) || al_equal(a, src)) ? null : xaSbGetVal(a, d1));
    const e2 = (((d2 === null) || al_equal(a, src)) ? null : xaSbGetVal(a, d2));
    return xaAirRtSJoinDst(tail(atoms), src, d1, d2, (((e1 === null) || (e2 === null)) ? acc : xaAirRtSFactAdd(acc, a, src, xaAirRtSMax(e1, e2))));
  }
}

/** Adds joined bounds for every source atom in srcs. */
export function xaAirRtSJoinSrc(srcs: unknown, atoms: unknown, f1: unknown, f2: unknown, acc: unknown): unknown {
  if ((srcs === null)) {
    return acc;
  } else {
    const b = head(srcs);
    return xaAirRtSJoinSrc(tail(srcs), atoms, f1, f2, xaAirRtSJoinDst(atoms, b, xaAirRtSDists(f1, b), xaAirRtSDists(f2, b), acc));
  }
}

/** Keeps the atoms of xs that also occur in ys. */
export function xaAirRtSCommon(xs: unknown, ys: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (al_truthy(xaAirRtInListP(head(xs), ys))) {
    return xaAirRtSCommon(tail(xs), ys, cons(head(xs), acc));
  } else {
    return xaAirRtSCommon(tail(xs), ys, acc);
  }
}

/**
 * Facts holding after either of two paths: every bound derivable on both, at the weaker constant
 * (only atoms mentioned on both paths can be bounded on both; a contradictory path contributes nothing).
 */
export function xaAirRtSJoin(f1: unknown, f2: unknown): unknown {
  if (al_equal(f1, f2)) {
    return f1;
  } else if ((!al_truthy(xaAirRtSFeasibleP(f1)))) {
    return f2;
  } else if ((!al_truthy(xaAirRtSFeasibleP(f2)))) {
    return f1;
  } else {
    const atoms = xaAirRtSCommon(xaAirRtSAtoms(f1, null), xaAirRtSAtoms(f2, null), null);
    return xaAirRtSJoinSrc(atoms, atoms, f1, f2, null);
  }
}

/** Joins a list of break-point fact sets into fs. */
export function xaAirRtSJoinAll(fss: unknown, fs: unknown): unknown {
  if ((fss === null)) {
    return fs;
  } else {
    return xaAirRtSJoinAll(tail(fss), xaAirRtSJoin(head(fss), fs));
  }
}

/** Returns true if the source expression x mentions any symbol in names. */
export function xaAirRtSMentionsP(stk: unknown, names: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (symbolp(head(stk))) {
    if (al_truthy(xaAirRtInListP(head(stk), names))) {
      return true;
    } else {
      return xaAirRtSMentionsP(tail(stk), names);
    }
  } else if (pairp(head(stk))) {
    return xaAirRtSMentionsP(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), names);
  } else {
    return xaAirRtSMentionsP(tail(stk), names);
  }
}

/** Collects the names assigned by set! anywhere in a statement worklist (conservatively ignoring shadowing). */
export function xaAirRtSAssigned(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if ((!pairp(head(stk)))) {
    return xaAirRtSAssigned(tail(stk), acc);
  } else if ((al_eq(head(head(stk)), sym("set!")) && pairp(tail(head(stk))) && symbolp(nth(1n, head(stk))))) {
    const nm = symbolToString(nth(1n, head(stk)));
    return xaAirRtSAssigned(tail(stk), (al_truthy(xaAirRtInListP(nm, acc)) ? acc : cons(nm, acc)));
  } else {
    return xaAirRtSAssigned(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc);
  }
}

/**
 * Returns true if atom p plus constant k stays in i64 range: some fact bounds p away from the end k moves toward.
 * Against zero the bound itself must leave room (k > 0: p <= e needs e <= INT64_MAX - k; k < 0: p >= -e needs
 * e <= 2^63 + k); against another atom y (itself in i64 range) it must keep a margin of |k|.
 */
export function xaAirRtSRoomP(fs: unknown, p: unknown, k: unknown): unknown {
  if ((al_equal(p, xaAirRtSZero()) || (k === 0n))) {
    return true;
  } else if ((k > 0n)) {
    return xaAirRtSRoomKeys(xaAirRtSAtoms(fs, null), xaAirRtSDists(xaAirRtSRev(fs, null), p), p, (0n - k), (9223372036854775807n - k));
  } else {
    return xaAirRtSRoomKeys(xaAirRtSAtoms(fs, null), xaAirRtSDists(fs, p), p, k, (9223372036854775808n + k));
  }
}

/** Scans atoms ks for zero bounded by at most zcap in distance map d, or another non-p atom bounded by at most lim. */
export function xaAirRtSRoomKeys(ks: unknown, d: unknown, p: unknown, lim: unknown, zcap: unknown): unknown {
  if (((ks === null) || (d === null))) {
    return null;
  } else {
    const e = (al_equal(head(ks), p) ? null : xaSbGetVal(head(ks), d));
    if ((e === null)) {
      return xaAirRtSRoomKeys(tail(ks), d, p, lim, zcap);
    } else if (al_equal(head(ks), xaAirRtSZero())) {
      if ((e <= zcap)) {
        return true;
      } else {
        return xaAirRtSRoomKeys(tail(ks), d, p, lim, zcap);
      }
    } else if ((e <= lim)) {
      return true;
    } else {
      return xaAirRtSRoomKeys(tail(ks), d, p, lim, zcap);
    }
  }
}

/** Collects the symbols occurring anywhere in the forms of worklist stk onto acc. */
export function xaAirRtSSyms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if (symbolp(head(stk))) {
    return xaAirRtSSyms(tail(stk), (
      ((head(stk) === null) || al_truthy(xaAirRtInListP(head(stk), acc)))
        ? acc
        : cons(head(stk), acc)
    ));
  } else if (pairp(head(stk))) {
    return xaAirRtSSyms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc);
  } else {
    return xaAirRtSSyms(tail(stk), acc);
  }
}

/**
 * Collects the symbols of the forms in stk that can carry an index-relevant value onto acc: subforms headed by
 * at, at-unchecked or load-u64 yield loaded data, so neither their slice nor their index symbols count.
 */
export function xaAirRtSFlowSyms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if (symbolp(head(stk))) {
    return xaAirRtSFlowSyms(tail(stk), (
      ((head(stk) === null) || al_truthy(xaAirRtInListP(head(stk), acc)))
        ? acc
        : cons(head(stk), acc)
    ));
  } else if ((pairp(head(stk)) &&
    al_truthy(xaAirRtInListP(head(head(stk)), [sym("at"), sym("at-unchecked"), sym("load-u64")])))) {
    return xaAirRtSFlowSyms(tail(stk), acc);
  } else if (pairp(head(stk))) {
    return xaAirRtSFlowSyms(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), acc);
  } else {
    return xaAirRtSFlowSyms(tail(stk), acc);
  }
}

/**
 * Collects the symbols a value can be a linear alias of: locals and slices of (len s) reached through +, -
 * and the arms of an if-expression (other operators and loads cannot alias an index for the prover).
 */
export function xaAirRtSValueSyms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    if (symbolp(x)) {
      return xaAirRtSValueSyms(tail(stk), (((x === null) || al_truthy(xaAirRtInListP(x, acc))) ? acc : cons(x, acc)));
    } else if ((al_truthy(xaAirRtSFormP(x, 2n)) && al_eq(head(x), sym("len")))) {
      return xaAirRtSValueSyms(cons(nth(1n, x), tail(stk)), acc);
    } else if ((al_truthy(xaAirRtSFormP(x, 3n)) && (al_eq(head(x), sym("+")) || al_eq(head(x), sym("-"))))) {
      return xaAirRtSValueSyms(cons(nth(1n, x), cons(nth(2n, x), tail(stk))), acc);
    } else if ((al_truthy(xaAirRtSFormP(x, 4n)) && al_eq(head(x), sym("if")))) {
      return xaAirRtSValueSyms(cons(nth(2n, x), cons(nth(3n, x), tail(stk))), acc);
    } else {
      return xaAirRtSValueSyms(tail(stk), acc);
    }
  }
}

/** Adds the symbols of xs missing from rel; returns (changed . rel). */
export function xaAirRtSRelAdd(xs: unknown, rel: unknown, changed: unknown): unknown {
  if ((xs === null)) {
    return cons(changed, rel);
  } else if (al_truthy(xaAirRtInListP(head(xs), rel))) {
    return xaAirRtSRelAdd(tail(xs), rel, changed);
  } else {
    return xaAirRtSRelAdd(tail(xs), cons(head(xs), rel), true);
  }
}

/** Returns true if any symbol of xs is in rel. */
export function xaAirRtSRelAnyP(xs: unknown, rel: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaAirRtInListP(head(xs), rel))) {
    return true;
  } else {
    return xaAirRtSRelAnyP(tail(xs), rel);
  }
}

/**
 * Relevance flows both ways across one assignment or binding of name x to e: a relevant x makes the symbols
 * e may alias relevant, and a relevant one of them makes x relevant (x may alias it). Returns (changed . rel).
 */
export function xaAirRtSRelFlow(x: unknown, e: unknown, rel: unknown, changed: unknown): unknown {
  const xs = xaAirRtSValueSyms([e], null);
  if (al_truthy(xaAirRtInListP(x, rel))) {
    return xaAirRtSRelAdd(xs, rel, changed);
  } else if (al_truthy(xaAirRtSRelAnyP(xs, rel))) {
    return xaAirRtSRelAdd([x], rel, changed);
  } else {
    return cons(changed, rel);
  }
}

/** Applies the relevance flow rule to every (name i64 init) binding of a let/let* list. */
export function xaAirRtSRelBinds(bs: unknown, rel: unknown, changed: unknown): unknown {
  if ((!pairp(bs))) {
    return cons(changed, rel);
  } else if ((al_truthy(xaAirRtSFormP(head(bs), 3n)) && symbolp(head(head(bs))))) {
    const r = xaAirRtSRelFlow(head(head(bs)), nth(2n, head(bs)), rel, changed);
    return xaAirRtSRelBinds(tail(bs), tail(r), head(r));
  } else {
    return xaAirRtSRelBinds(tail(bs), rel, changed);
  }
}

/**
 * One relevance pass over a worklist of source forms: index operands of at/load-u64/put! are relevant; relevance
 * flows both ways across assignments and bindings and to every symbol of a comparison that mentions a relevant
 * one. Returns (changed . rel).
 */
export function xaAirRtSRelPass(stk: unknown, rel: unknown, changed: unknown): unknown {
  if ((stk === null)) {
    return cons(changed, rel);
  } else {
    const f = head(stk);
    if ((!(pairp(f) && al_truthy(xaAirProperListP(f))))) {
      return xaAirRtSRelPass(tail(stk), rel, changed);
    } else {
      const op = head(f);
      const n = xaListLen(f);
      const r = (((al_eq(op, sym("at")) || al_eq(op, sym("load-u64")) || al_eq(op, sym("put!"))) && (n >= 3n)) ? xaAirRtSRelAdd(xaAirRtSSyms([nth(2n, f)], null), rel, changed) : ((al_eq(op, sym("set!")) && (n === 3n) && symbolp(nth(1n, f))) ? xaAirRtSRelFlow(nth(1n, f), nth(2n, f), rel, changed) : (((al_eq(op, sym("let")) || al_eq(op, sym("let*"))) && (n >= 2n)) ? xaAirRtSRelBinds(nth(1n, f), rel, changed) : (((n === 3n) &&
        al_truthy(xaAirRtInListP(op, [
          sym("<"),
          sym("<="),
          sym(">"),
          sym(">="),
          sym("="),
          sym("!="),
          sym("u<"),
          sym("u<="),
          sym("u>"),
          sym("u>=")
        ]))) ? (() => {
        const xs = xaAirRtSFlowSyms(tail(f), null);
        if (al_truthy(xaAirRtSRelAnyP(xs, rel))) {
          return xaAirRtSRelAdd(xs, rel, changed);
        } else {
          return cons(changed, rel);
        }
      })() : cons(changed, rel)))));
      return xaAirRtSRelPass(xaAppendFast((pairp(op) ? f : tail(f)), tail(stk)), tail(r), head(r));
    }
  }
}

/** Repeats relevance passes over the body until no symbol is added. */
export function xaAirRtSRelFix(body: unknown, rel: unknown): unknown {
  const r = xaAirRtSRelPass(body, rel, null);
  if (al_truthy(head(r))) {
    return xaAirRtSRelFix(body, tail(r));
  } else {
    return tail(r);
  }
}

/**
 * Map of locals that can matter to a bounds proof (by name, flow-insensitively), seeded with the slice
 * parameter names so locals tied to a length count; facts about other locals are never recorded, which keeps
 * the fact graph small and only ever loses precision.
 */
export function xaAirRtSRelevant(body: unknown, seeds: unknown): unknown {
  return xaAirRtSRelMap(xaAirRtSRelFix(body, seeds), new Map());
}

/** Symbols of the slice parameters in a typed parameter list (the relevance seeds). */
export function xaAirRtSSliceSyms(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return acc;
  } else if ((al_truthy(xaAirRtSFormP(head(ps), 2n)) && pairp(nth(1n, head(ps))) && symbolp(head(head(ps))))) {
    return xaAirRtSSliceSyms(tail(ps), cons(head(head(ps)), acc));
  } else {
    return xaAirRtSSliceSyms(tail(ps), acc);
  }
}

/** Converts a symbol list into a name-string set. */
export function xaAirRtSRelMap(syms: unknown, m: unknown): unknown {
  if ((syms === null)) {
    return m;
  } else {
    return xaAirRtSRelMap(tail(syms), xaSbPut(symbolToString(head(syms)), true, m));
  }
}

/** Returns true if fact atom a may carry facts: zero, slice lengths, and relevant locals (all, if no set is known). */
export function xaAirRtSRelP(a: unknown, env: unknown): unknown {
  const rel = xaSbGetVal("xa-s-rel", env);
  return (
    (rel === null)
      ? true
      : (
        al_equal(a, xaAirRtSZero())
          ? true
          : (((al_len(a) >= 9n) && al_equal(al_sub(a, 0n, 9n), "xa-s-len-")) ? true : xaSbHasP(a, rel))
      )
  );
}

/** Returns k when x is an integer literal usable as a bounds-fact constant (|k| < 2^31), else nil. */
export function xaAirRtSSmallLit(x: unknown): unknown {
  if ((numberp(x) && (!f64p(x)) && al_truthy(xaAirRtSSmallP(x)))) {
    return x;
  } else {
    return null;
  }
}

/** Resolves the innermost term of a constant chain: an i64 local, a slice length (len s), or a literal. */
export function xaAirRtSLinAtom(x: unknown, env: unknown): unknown {
  if ((!(xaAirRtSSmallLit(x) === null))) {
    return cons(xaAirRtSZero(), x);
  } else if (symbolp(x)) {
    const e = ((x === null) ? null : xaSbGet(symbolToString(x), env));
    if (((!(e === null)) && al_eq(tail(e), sym("i64")))) {
      return cons(symbolToString(x), 0n);
    } else {
      return null;
    }
  } else if ((al_truthy(xaAirRtSFormP(x, 2n)) && al_eq(head(x), sym("len")) && symbolp(nth(1n, x)))) {
    const e = ((nth(1n, x) === null) ? null : xaSbGet(symbolToString(nth(1n, x)), env));
    if (((!(e === null)) && pairp(tail(e)))) {
      return cons(symbolToString(nth(1n, tail(e))), 0n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Peels `(+ e k)`, `(+ k e)` and `(- e k)` layers off x, pushing each constant (outermost last) onto ks.
 * Returns (innermost-term . constants innermost-first).
 */
export function xaAirRtSLinPeel(x: unknown, ks: unknown): unknown {
  if ((al_truthy(xaAirRtSFormP(x, 3n)) && (al_eq(head(x), sym("+")) || al_eq(head(x), sym("-"))))) {
    const kr = xaAirRtSSmallLit(nth(2n, x));
    const kl = (al_eq(head(x), sym("+")) ? xaAirRtSSmallLit(nth(1n, x)) : null);
    if ((!(kr === null))) {
      return xaAirRtSLinPeel(nth(1n, x), cons((al_eq(head(x), sym("+")) ? kr : (0n - kr)), ks));
    } else if ((!(kl === null))) {
      return xaAirRtSLinPeel(nth(2n, x), cons(kl, ks));
    } else {
      return cons(x, ks);
    }
  } else {
    return cons(x, ks);
  }
}

/** Adds the peeled constants innermost-first, requiring each partial sum atom + k to stay in i64 range. */
export function xaAirRtSLinSum(fs: unknown, p: unknown, k: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return cons(p, k);
  } else {
    const k1 = (k + head(ks));
    if ((al_truthy(xaAirRtSSmallP(k1)) && al_truthy(xaAirRtSRoomP(fs, p, k1)))) {
      return xaAirRtSLinSum(fs, p, k1, tail(ks));
    } else {
      return null;
    }
  }
}

/** Returns (atom . k) when expression x equals atom + k without wrapping, or nil when x is not such a linear term. */
export function xaAirRtSLin(x: unknown, env: unknown, fs: unknown): unknown {
  const pk = xaAirRtSLinPeel(x, null);
  const base = xaAirRtSLinAtom(head(pk), env);
  if ((base === null)) {
    return null;
  } else {
    return xaAirRtSLinSum(fs, head(base), tail(base), tail(pk));
  }
}

/** Records lin(a) - lin(b) <= c when both sides are linear terms. */
export function xaAirRtSFactLin(fs: unknown, la: unknown, lb: unknown, c: unknown): unknown {
  if (((la === null) || (lb === null))) {
    return fs;
  } else {
    return xaAirRtSFactAdd(fs, head(la), head(lb), ((c - tail(la)) + tail(lb)));
  }
}

/** Linear term of x when its atom may carry facts (see xa-air-rt-s-rel-p), else nil. */
export function xaAirRtSRelLin(x: unknown, env: unknown, fs: unknown): unknown {
  const l = xaAirRtSLin(x, env, fs);
  if (((!(l === null)) && al_truthy(xaAirRtSRelP(head(l), env)))) {
    return l;
  } else {
    return null;
  }
}

/** Returns true if linear term l is provably >= 0. */
export function xaAirRtSNonnegP(fs: unknown, l: unknown): unknown {
  return ((!(l === null)) ? xaAirRtSProve(fs, xaAirRtSZero(), head(l), tail(l)) : null);
}

/** Adds the facts implied by comparison `(op a b)` evaluating to pol. */
export function xaAirRtSCmpFacts(op: unknown, a: unknown, b: unknown, pol: unknown, env: unknown, fs: unknown): unknown {
  if (al_eq(op, sym(">"))) {
    return xaAirRtSCmpFactsLin(sym("<"), b, a, pol, env, fs);
  } else if (al_eq(op, sym(">="))) {
    return xaAirRtSCmpFactsLin(sym("<="), b, a, pol, env, fs);
  } else if (al_eq(op, sym("u>"))) {
    return xaAirRtSCmpFactsLin(sym("u<"), b, a, pol, env, fs);
  } else if (al_eq(op, sym("u>="))) {
    return xaAirRtSCmpFactsLin(sym("u<="), b, a, pol, env, fs);
  } else {
    return xaAirRtSCmpFactsLin(op, a, b, pol, env, fs);
  }
}

/** Adds the facts of a normalized comparison (op is <, <=, =, !=, u< or u<=) evaluating to pol. */
export function xaAirRtSCmpFactsLin(op: unknown, a: unknown, b: unknown, pol: unknown, env: unknown, fs: unknown): unknown {
  const la = xaAirRtSRelLin(a, env, fs);
  const lb = xaAirRtSRelLin(b, env, fs);
  const z = cons(xaAirRtSZero(), 0n);
  if (al_eq(op, sym("<"))) {
    if (al_truthy(pol)) {
      return xaAirRtSFactLin(fs, la, lb, -1n);
    } else {
      return xaAirRtSFactLin(fs, lb, la, 0n);
    }
  } else if (al_eq(op, sym("<="))) {
    if (al_truthy(pol)) {
      return xaAirRtSFactLin(fs, la, lb, 0n);
    } else {
      return xaAirRtSFactLin(fs, lb, la, -1n);
    }
  } else if (((al_eq(op, sym("=")) && al_truthy(pol)) || (al_eq(op, sym("!=")) && (!al_truthy(pol))))) {
    return xaAirRtSFactLin(xaAirRtSFactLin(fs, la, lb, 0n), lb, la, 0n);
  } else if ((al_eq(op, sym("u<")) || al_eq(op, sym("u<=")))) {
    const strict = (al_eq(op, sym("u<")) ? -1n : 0n);
    if ((al_truthy(pol) && al_truthy(xaAirRtSNonnegP(fs, lb)))) {
      return xaAirRtSFactLin(xaAirRtSFactLin(fs, z, la, 0n), la, lb, strict);
    } else if (((!al_truthy(pol)) && al_truthy(xaAirRtSNonnegP(fs, la)) && al_truthy(xaAirRtSNonnegP(fs, lb)))) {
      return xaAirRtSFactLin(fs, lb, la, (-1n - strict));
    } else {
      return fs;
    }
  } else {
    return fs;
  }
}

/** Adds the facts implied by bool condition c evaluating to pol (and/or/not follow short-circuit order). */
export function xaAirRtSCondFacts(c: unknown, pol: unknown, env: unknown, fs: unknown): unknown {
  if ((!(pairp(c) && al_truthy(xaAirProperListP(c))))) {
    return fs;
  } else {
    const op = head(c);
    const n = xaListLen(c);
    if ((al_eq(op, sym("not")) && (n === 2n))) {
      return xaAirRtSCondFacts(nth(1n, c), al_bool((!al_truthy(pol))), env, fs);
    } else if (al_eq(op, sym("and"))) {
      if (al_truthy(pol)) {
        return xaAirRtSConjFacts(tail(c), true, env, fs);
      } else {
        return fs;
      }
    } else if (al_eq(op, sym("or"))) {
      if (al_truthy(pol)) {
        return fs;
      } else {
        return xaAirRtSConjFacts(tail(c), null, env, fs);
      }
    } else if (((n === 3n) &&
      al_truthy(xaAirRtInListP(op, [
        sym("<"),
        sym("<="),
        sym(">"),
        sym(">="),
        sym("="),
        sym("!="),
        sym("u<"),
        sym("u<="),
        sym("u>"),
        sym("u>=")
      ])))) {
      return xaAirRtSCmpFacts(op, nth(1n, c), nth(2n, c), pol, env, fs);
    } else {
      return fs;
    }
  }
}

/** Adds the facts of every operand of an and (pol true) or or (pol false) in evaluation order. */
export function xaAirRtSConjFacts(cs: unknown, pol: unknown, env: unknown, fs: unknown): unknown {
  if ((cs === null)) {
    return fs;
  } else {
    return xaAirRtSConjFacts(tail(cs), pol, env, xaAirRtSCondFacts(head(cs), pol, env, fs));
  }
}

/** Facts after local x takes the value of an if-expression: the join of both arms under their conditions. */
export function xaAirRtSAssignIf(fs: unknown, x: unknown, e: unknown, env: unknown): unknown {
  return xaAirRtSJoin(xaAirRtSAssign(xaAirRtSCondFacts(nth(1n, e), true, env, fs), x, nth(2n, e), env), xaAirRtSAssign(xaAirRtSCondFacts(nth(1n, e), null, env, fs), x, nth(3n, e), env));
}

/**
 * Facts after local x takes the value of source expression e (if-expressions join both arms);
 * a local that cannot matter to a bounds proof just loses its facts.
 */
export function xaAirRtSAssign(fs: unknown, x: unknown, e: unknown, env: unknown): unknown {
  if ((!(al_truthy(xaAirRtSRelP(x, env))))) {
    return xaAirRtSElim(fs, x);
  } else if ((al_truthy(xaAirRtSFormP(e, 4n)) && al_eq(head(e), sym("if")))) {
    return xaAirRtSAssignIf(fs, x, e, env);
  } else {
    return xaAirRtSAssignLin(fs, x, xaAirRtSRelLin(e, env, fs));
  }
}

/** Facts after local x takes the value lin l = (atom . k) (or an unknown value when l is nil). */
export function xaAirRtSAssignLin(fs: unknown, x: unknown, l: unknown): unknown {
  if ((l === null)) {
    return xaAirRtSElim(fs, x);
  } else if (al_equal(head(l), x)) {
    return xaAirRtSShift(fs, x, tail(l), null);
  } else {
    const fs1 = xaAirRtSElim(fs, x);
    return xaAirRtSFactAdd(xaAirRtSFactAdd(fs1, x, head(l), tail(l)), head(l), x, (0n - tail(l)));
  }
}

/** Chooses which index checks a w-byte access at source index idx must keep: both, neg, end, or none. */
export function xaAirRtSCheckMode(idx: unknown, sl: unknown, w: unknown, env: unknown, fs: unknown): unknown {
  const l = xaAirRtSLin(idx, env, fs);
  const lo = xaAirRtSNonnegP(fs, l);
  const hi = (
    (!(l === null))
      ? xaAirRtSProve(fs, head(l), symbolToString(nth(1n, sl)), (0n - (tail(l) + w)))
      : null
  );
  if ((al_truthy(lo) && al_truthy(hi))) {
    return sym("none");
  } else if (al_truthy(lo)) {
    return sym("end");
  } else if (al_truthy(hi)) {
    return sym("neg");
  } else {
    return sym("both");
  }
}

/** Keeps the facts of cands that still follow from fs. */
export function xaAirRtSProvable(fs: unknown, cands: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return reverse(acc);
  } else {
    const c = head(cands);
    return xaAirRtSProvable(fs, tail(cands), (al_truthy(xaAirRtSProve(fs, nth(0n, c), nth(1n, c), nth(2n, c))) ? cons(c, acc) : acc));
  }
}

/** Adds candidate invariants relating assigned local x to every atom y the loop leaves unchanged. */
export function xaAirRtSCandsYs(ys: unknown, x: unknown, dfw: unknown, dbw: unknown, assigned: unknown, acc: unknown): unknown {
  if ((ys === null)) {
    return acc;
  } else {
    const y = head(ys);
    const ef = (((dfw === null) || al_truthy(xaAirRtInListP(y, assigned))) ? null : xaSbGetVal(y, dfw));
    const eb = (((dbw === null) || al_truthy(xaAirRtInListP(y, assigned))) ? null : xaSbGetVal(y, dbw));
    const acc1 = ((ef === null) ? acc : xaAirRtSFactAdd(acc, y, x, ef));
    return xaAirRtSCandsYs(tail(ys), x, dfw, dbw, assigned, ((eb === null) ? acc1 : xaAirRtSFactAdd(acc1, x, y, eb)));
  }
}

/** Candidate loop invariants: every bound between an assigned local and an atom the loop leaves unchanged. */
export function xaAirRtSLoopCands(xs: unknown, fs: unknown, assigned: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    return xaAirRtSLoopCands(tail(xs), fs, assigned, xaAirRtSCandsYs(xaAirRtSAtoms(fs, null), x, xaAirRtSDists(fs, x), xaAirRtSDists(xaAirRtSRev(fs, null), x), assigned, acc));
  }
}

/** Drops facts about names from the break-point fact sets recorded since old (they leave a let scope). */
export function xaAirRtSBrkElim(brk: unknown, old: unknown, names: unknown, acc: unknown): unknown {
  if ((al_eq(brk, old) || (!pairp(brk)))) {
    return xaRevPrepend(acc, brk);
  } else {
    return xaAirRtSBrkElim(tail(brk), old, names, cons(xaAirRtSElimAll(head(brk), names), acc));
  }
}

/** Typechecks and expands a typed Alien-S expression, enforcing that its inferred type equals want. */
export function xaAirRtSExpr(x: unknown, want: unknown, env: unknown, fs: unknown): unknown {
  const typed = xaAirRtSExprType(x, env, fs);
  const actual = head(typed);
  if (al_eq(actual, want)) {
    return tail(typed);
  } else {
    throw new Error(("Alien-S: expected " + symbolToString(want) + ", got " + symbolToString(actual)));
  }
}

/** Expands and/or operands in order, each under the facts its evaluation implies (and: earlier true, or: earlier false). */
export function xaAirRtSBoolArgs(xs: unknown, pol: unknown, env: unknown, fs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const e = xaAirRtSExpr(head(xs), sym("bool"), env, fs);
    return xaAirRtSBoolArgs(tail(xs), pol, env, xaAirRtSCondFacts(head(xs), pol, env, fs), cons(e, acc));
  }
}

/** Infers type ('i64 or 'bool) and expands a whitelisted typed Alien-S expression into routine-DSL form. */
export function xaAirRtSExprType(x: unknown, env: unknown, fs: unknown): unknown {
  if ((numberp(x) && (!f64p(x)))) {
    if (((x < -9223372036854775808n) || (x > 9223372036854775807n))) {
      throw new Error("Alien-S: i64 literal out of range");
    } else {
      return cons(sym("i64"), x);
    }
  } else if (symbolp(x)) {
    if (al_eq(xaAirRtSBinding(x, env), sym("i64"))) {
      return cons(sym("i64"), x);
    } else {
      throw new Error("Alien-S: a slice isn't a scalar; use len or at");
    }
  } else if ((pairp(x) && al_truthy(xaAirProperListP(x)))) {
    const op = head(x);
    if ((al_eq(op, sym("len")) && al_truthy(xaAirRtSFormP(x, 2n)))) {
      return cons(sym("i64"), nth(1n, xaAirRtSSlice(nth(1n, x), env)));
    } else if ((al_eq(op, sym("at")) && al_truthy(xaAirRtSFormP(x, 3n)))) {
      const sl = xaAirRtSSlice(nth(1n, x), env);
      const idx = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      const mode = xaAirRtSCheckMode(nth(2n, x), sl, 1n, env, fs);
      return cons(
        sym("i64"),
        (
          al_eq(mode, sym("none"))
            ? [sym("zext"), sym("i64"), [sym("load"), sym("i8"), head(sl), idx]]
            : [sym("xa-s-byte-at"), mode, head(sl), nth(1n, sl), idx]
        )
      );
    } else if ((al_eq(op, sym("at-unchecked")) && al_truthy(xaAirRtSFormP(x, 3n)))) {
      const sl = xaAirRtSSlice(nth(1n, x), env);
      const idx = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      return cons(sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), head(sl), idx]]);
    } else if ((al_eq(op, sym("load-u64")) && al_truthy(xaAirRtSFormP(x, 3n)))) {
      const sl = xaAirRtSSlice(nth(1n, x), env);
      const idx = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      const mode = xaAirRtSCheckMode(nth(2n, x), sl, 8n, env, fs);
      return cons(
        sym("i64"),
        (
          al_eq(mode, sym("none"))
            ? [sym("load"), sym("i64"), head(sl), idx]
            : [sym("xa-s-load-u64"), mode, head(sl), nth(1n, sl), idx]
        )
      );
    } else if ((al_eq(op, sym("ctz")) && al_truthy(xaAirRtSFormP(x, 2n)))) {
      return cons(sym("i64"), [sym("ctz"), xaAirRtSExpr(nth(1n, x), sym("i64"), env, fs)]);
    } else if ((al_eq(op, sym("if")) && al_truthy(xaAirRtSFormP(x, 4n)))) {
      const c = xaAirRtSExpr(nth(1n, x), sym("bool"), env, fs);
      const a = xaAirRtSExpr(nth(2n, x), sym("i64"), env, xaAirRtSCondFacts(nth(1n, x), true, env, fs));
      const b = xaAirRtSExpr(nth(3n, x), sym("i64"), env, xaAirRtSCondFacts(nth(1n, x), null, env, fs));
      return cons(sym("i64"), [sym("if"), c, a, b]);
    } else if (((al_eq(op, sym("and")) || al_eq(op, sym("or"))) && (xaListLen(x) >= 2n))) {
      return cons(sym("bool"), cons(op, xaAirRtSBoolArgs(tail(x), al_eq(op, sym("and")), env, fs, null)));
    } else if ((al_eq(op, sym("not")) && al_truthy(xaAirRtSFormP(x, 2n)))) {
      return cons(sym("bool"), [sym("not"), xaAirRtSExpr(nth(1n, x), sym("bool"), env, fs)]);
    } else if ((al_truthy(xaAirRtSFormP(x, 3n)) && al_truthy(xaAirRtSBinopP(op)))) {
      const math = xaAirRtInListP(op, [sym("+"), sym("-"), sym("*"), sym("bit-and"), sym("bit-or"), sym("bit-xor")]);
      const a = xaAirRtSExpr(nth(1n, x), sym("i64"), env, fs);
      const b = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      return cons((al_truthy(math) ? sym("i64") : sym("bool")), [xaAirRtSBinopTarget(op), a, b]);
    } else if ((al_truthy(xaAirRtSFormP(x, 3n)) && al_truthy(xaAirRtSShiftP(op)))) {
      const a = xaAirRtSExpr(nth(1n, x), sym("i64"), env, fs);
      const b = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      return cons(sym("i64"), [op, a, xaAirRtSShiftCnt(b)]);
    } else {
      throw new Error("Alien-S: unsupported expression or wrong operand count");
    }
  } else {
    throw new Error("Alien-S: expected an i64 expression");
  }
}

/** Returns true if op is a whitelisted binary arithmetic, bitwise, or signed/unsigned comparison operator. */
export function xaAirRtSBinopP(op: unknown): unknown {
  return xaAirRtInListP(op, [
    sym("+"),
    sym("-"),
    sym("*"),
    sym("bit-and"),
    sym("bit-or"),
    sym("bit-xor"),
    sym("="),
    sym("!="),
    sym("<"),
    sym("<="),
    sym(">"),
    sym(">="),
    sym("u<"),
    sym("u<="),
    sym("u>"),
    sym("u>=")
  ]);
}

/** Map a typed Alien-S binary operator symbol to the underlying routine-DSL operator. */
export function xaAirRtSBinopTarget(op: unknown): unknown {
  if (al_eq(op, sym("bit-and"))) {
    return sym("and");
  } else if (al_eq(op, sym("bit-or"))) {
    return sym("or");
  } else if (al_eq(op, sym("bit-xor"))) {
    return sym("xor");
  } else if (al_eq(op, sym("="))) {
    return sym("==");
  } else {
    return op;
  }
}

/** Return true if op is one of the 64-bit i64 shift operators (shl, shr, sar). */
export function xaAirRtSShiftP(op: unknown): unknown {
  return xaAirRtInListP(op, [sym("shl"), sym("shr"), sym("sar")]);
}

/** Mask an i64 shift count modulo 64 (0..63), folding integer literals at expansion time. */
export function xaAirRtSShiftCnt(b: unknown): unknown {
  if (numberp(b)) {
    return al_mod((al_mod(b, 64n) + 64n), 64n);
  } else {
    return [sym("and"), b, 63n];
  }
}

/** Expands sequential let* scalar bindings left-to-right, returning (bindings env facts names). */
export function xaAirRtSBindings(bs: unknown, env: unknown, fs: unknown, acc: unknown, names: unknown): unknown {
  if ((bs === null)) {
    return [reverse(acc), env, fs, names];
  } else {
    const b = head(bs);
    const valid = (
      (al_truthy(xaAirRtSFormP(b, 3n)) && al_eq(nth(1n, b), sym("i64")))
        ? true
        : (() => { throw new Error("Alien-S: expected (name i64 initializer)"); })()
    );
    const nm = xaAirRtSName(head(b));
    const init = xaAirRtSExpr(nth(2n, b), sym("i64"), env, fs);
    return xaAirRtSBindings(tail(bs), xaSbPut(nm, sym("i64"), env), xaAirRtSAssign(fs, nm, nth(2n, b), env), cons([head(b), sym("i64"), init], acc), cons(nm, names));
  }
}

/**
 * Expand parallel let bindings in outer-env, rejecting duplicate names in the same binding list.
 * Initializers expand under the entry facts fs0 (they read the outer scope); fs accumulates the bindings.
 * Returns (bindings body-env facts names); an initializer naming an earlier sibling records no facts.
 */
export function xaAirRtSLetBindings(bs: unknown, outerEnv: unknown, bodyEnv: unknown, fs0: unknown, fs: unknown, seen: unknown, acc: unknown, syms: unknown): unknown {
  if ((bs === null)) {
    return [reverse(acc), bodyEnv, fs, xaAirRtSSymNames(syms, null)];
  } else {
    const b = head(bs);
    const valid = (
      (al_truthy(xaAirRtSFormP(b, 3n)) && al_eq(nth(1n, b), sym("i64")))
        ? true
        : (() => { throw new Error("Alien-S: expected (name i64 initializer)"); })()
    );
    const nm = xaAirRtSName(head(b));
    const dup = (
      (xaSbGet(nm, seen) === null)
        ? true
        : (() => { throw new Error(("Alien-S: duplicate let binding " + nm)); })()
    );
    const init = xaAirRtSExpr(nth(2n, b), sym("i64"), outerEnv, fs0);
    const fs1 = (
      al_truthy(xaAirRtSMentionsP([nth(2n, b)], syms))
        ? xaAirRtSElim(fs, nm)
        : xaAirRtSAssign(fs, nm, nth(2n, b), outerEnv)
    );
    return xaAirRtSLetBindings(tail(bs), outerEnv, xaSbPut(nm, sym("i64"), bodyEnv), fs0, fs1, xaSbPut(nm, true, seen), cons([head(b), sym("i64"), init], acc), cons(head(b), syms));
  }
}

/** Converts bound symbols to their name strings. */
export function xaAirRtSSymNames(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xaAirRtSSymNames(tail(syms), cons(symbolToString(head(syms)), acc));
  }
}

/**
 * Expands statements in order, threading facts; returns (stmts facts exits brk).
 * After a statement that never falls through, the rest is unreachable and keeps the earlier facts.
 */
export function xaAirRtSStmts(xs: unknown, env: unknown, fs: unknown, brk: unknown, acc: unknown, exits: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), fs, exits, brk];
  } else {
    const r = xaAirRtSStmt(head(xs), env, fs, brk);
    return xaAirRtSStmts(tail(xs), env, (al_truthy(nth(2n, r)) ? fs : nth(1n, r)), nth(3n, r), cons(nth(0n, r), acc), (al_truthy(exits) ? exits : nth(2n, r)));
  }
}

/** Expands a let/let* body and leaves its scope: facts about the bound names are forgotten (also at breaks inside). */
export function xaAirRtSScope(head_2: unknown, b: unknown, body: unknown, brk: unknown): unknown {
  const r = xaAirRtSStmts(body, nth(1n, b), nth(2n, b), brk, null, null);
  const names = nth(3n, b);
  return [
    cons(head_2, cons(nth(0n, b), nth(0n, r))),
    xaAirRtSElimAll(nth(1n, r), names),
    nth(2n, r),
    xaAirRtSBrkElim(nth(3n, r), brk, names, null)
  ];
}

/** Expands one if arm as a single statement, returning (stmt facts exits brk) like xa-air-rt-s-stmt. */
export function xaAirRtSArm(x: unknown, env: unknown, fs: unknown, brk: unknown): unknown {
  const r = xaAirRtSStmts([x], env, fs, brk, null, null);
  return [head(nth(0n, r)), nth(1n, r), nth(2n, r), nth(3n, r)];
}

/** Expands a while loop: candidate invariants that fail at the end of the body are dropped and the body re-expanded. */
export function xaAirRtSWhileFix(x: unknown, env: unknown, base: unknown, cands: unknown, brk: unknown): unknown {
  const head_2 = xaAirRtSFactAddAll(base, cands);
  const c = xaAirRtSExpr(nth(1n, x), sym("bool"), env, head_2);
  const r = xaAirRtSStmts(tail(tail(x)), env, xaAirRtSCondFacts(nth(1n, x), true, env, head_2), null, null, null);
  const kept = (al_truthy(nth(2n, r)) ? cands : xaAirRtSProvable(nth(1n, r), cands, null));
  if ((xaListLen(kept) < xaListLen(cands))) {
    return xaAirRtSWhileFix(x, env, base, kept, brk);
  } else {
    return [
      cons(sym("while"), cons(c, nth(0n, r))),
      xaAirRtSJoinAll(nth(3n, r), xaAirRtSCondFacts(nth(1n, x), null, env, head_2)),
      null,
      brk
    ];
  }
}

/**
 * Typechecks and expands one statement; returns (stmt facts exits brk), where brk lists break-point facts
 * of the innermost while (or is 'none outside loops) and exits is true when control never falls through.
 */
export function xaAirRtSStmt(x: unknown, env: unknown, fs: unknown, brk: unknown): unknown {
  if ((!(pairp(x) && al_truthy(xaAirProperListP(x))))) {
    throw new Error("Alien-S: expected a statement");
  } else {
    const op = head(x);
    const n = xaListLen(x);
    if ((al_eq(op, sym("return")) && (n === 2n))) {
      return [[sym("ret"), xaAirRtSExpr(nth(1n, x), sym("i64"), env, fs)], fs, true, brk];
    } else if ((al_eq(op, sym("set!")) && (n === 3n))) {
      const v = nth(1n, x);
      if (al_eq(xaAirRtSBinding(v, env), sym("i64"))) {
        return [
          [sym("set!"), v, xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs)],
          xaAirRtSAssign(fs, symbolToString(v), nth(2n, x), env),
          null,
          brk
        ];
      } else {
        throw new Error("Alien-S: slice parameters cannot be assigned");
      }
    } else if ((al_eq(op, sym("put!")) && (n === 4n))) {
      const sl = xaAirRtSMutSlice(nth(1n, x), env);
      const idx = xaAirRtSExpr(nth(2n, x), sym("i64"), env, fs);
      const val = xaAirRtSExpr(nth(3n, x), sym("i64"), env, fs);
      const mode = xaAirRtSCheckMode(nth(2n, x), sl, 1n, env, fs);
      return [[sym("xa-s-byte-put"), mode, head(sl), nth(1n, sl), idx, val], fs, null, brk];
    } else if ((al_eq(op, sym("break")) && (n === 1n))) {
      if (al_eq(brk, sym("none"))) {
        throw new Error("Alien-S: break outside while");
      } else {
        return [[sym("break")], fs, true, cons(fs, brk)];
      }
    } else if ((al_eq(op, sym("let")) && (n >= 3n) && al_truthy(xaAirProperListP(nth(1n, x))))) {
      return xaAirRtSScope(sym("let"), xaAirRtSLetBindings(nth(1n, x), env, env, fs, fs, new Map(), null, null), tail(tail(x)), brk);
    } else if ((al_eq(op, sym("let*")) && (n >= 3n) && al_truthy(xaAirProperListP(nth(1n, x))))) {
      return xaAirRtSScope(sym("let*"), xaAirRtSBindings(nth(1n, x), env, fs, null, null), tail(tail(x)), brk);
    } else if ((al_eq(op, sym("if")) && ((n === 3n) || (n === 4n)))) {
      const c = xaAirRtSExpr(nth(1n, x), sym("bool"), env, fs);
      const rt = xaAirRtSArm(nth(2n, x), env, xaAirRtSCondFacts(nth(1n, x), true, env, fs), brk);
      const fe = xaAirRtSCondFacts(nth(1n, x), null, env, fs);
      const re = ((n === 4n) ? xaAirRtSArm(nth(3n, x), env, fe, nth(3n, rt)) : [null, fe, null, nth(3n, rt)]);
      const ext = nth(2n, rt);
      const exe = nth(2n, re);
      return [
        ((n === 4n) ? [sym("if"), c, nth(0n, rt), nth(0n, re)] : [sym("if"), c, nth(0n, rt)]),
        ((al_truthy(ext) && al_truthy(exe)) ? fs : (al_truthy(ext) ? nth(1n, re) : (al_truthy(exe) ? nth(1n, rt) : xaAirRtSJoin(nth(1n, rt), nth(1n, re))))),
        (al_truthy(ext) ? exe : null),
        nth(3n, re)
      ];
    } else if ((al_eq(op, sym("while")) && (n >= 3n))) {
      const assigned = xaAirRtSAssigned(tail(tail(x)), null);
      return xaAirRtSWhileFix(x, env, xaAirRtSElimAll(fs, assigned), xaAirRtSLoopCands(assigned, fs, assigned, null), brk);
    } else if (al_eq(op, sym("progn"))) {
      const r = xaAirRtSStmts(tail(x), env, fs, brk, null, null);
      return [cons(sym("progn"), nth(0n, r)), nth(1n, r), nth(2n, r), nth(3n, r)];
    } else {
      throw new Error("Alien-S: unsupported statement or wrong operand count");
    }
  }
}

/** Expands a typed Alien-S leaf `(def name (params...) -> i64 stmts...)` into a noguard routine form. */
export function xaAirRtSExpand(form: unknown): unknown {
  if ((!(pairp(form) &&
    al_truthy(xaAirProperListP(form)) &&
    (xaListLen(form) >= 6n) &&
    al_eq(head(form), sym("def")) &&
    al_truthy(xaAirProperListP(nth(2n, form))) &&
    al_eq(nth(3n, form), sym("->")) &&
    al_eq(nth(4n, form), sym("i64"))))) {
    throw new Error("Alien-S: expected (def name (params...) -> i64 statements...)");
  } else {
    const name = xaAirRtSName(nth(1n, form));
    const p = xaAirRtSParams(nth(2n, form), new Map(), null, null);
    const src = tail(tail(tail(tail(tail(form)))));
    const env = xaSbPut("xa-s-rel", xaAirRtSRelevant(src, xaAirRtSSliceSyms(nth(2n, form), null)), nth(0n, p));
    const body = nth(0n, xaAirRtSStmts(src, env, null, sym("none"), null, null));
    const ptrs = nth(2n, p);
    const stmts = ((ptrs === null) ? body : [cons(sym("let"), cons(ptrs, body))]);
    return append(
      [sym("routine"), name, nth(1n, p), sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")]],
      stmts
    );
  }
}

/** Maps an Alien-S v2 integer/bitwise binary operator keyword to its AIR-L opcode. */
export function xaAirRtBinAluOp(hd: unknown): unknown {
  if (al_equal(hd, "+")) {
    return "l.add";
  } else if (al_equal(hd, "-")) {
    return "l.sub";
  } else if (al_equal(hd, "*")) {
    return "l.mul";
  } else if (al_equal(hd, "sdiv")) {
    return "l.sdiv";
  } else if (al_equal(hd, "srem")) {
    return "l.srem";
  } else if (al_equal(hd, "udiv")) {
    return "l.udiv";
  } else if (al_equal(hd, "urem")) {
    return "l.urem";
  } else if (al_equal(hd, "and")) {
    return "l.and";
  } else if (al_equal(hd, "or")) {
    return "l.or";
  } else if (al_equal(hd, "xor")) {
    return "l.xor";
  } else if (al_equal(hd, "shl")) {
    return "l.shl";
  } else if (al_equal(hd, "shr")) {
    return "l.shr";
  } else if (al_equal(hd, "sar")) {
    return "l.sar";
  } else {
    return null;
  }
}

/** Maps an Alien-S v2 signed or unsigned integer comparison keyword to its AIR-L opcode. */
export function xaAirRtCmpOp(hd: unknown): unknown {
  if (al_equal(hd, "==")) {
    return "l.eq";
  } else if (al_equal(hd, "!=")) {
    return "l.ne";
  } else if (al_equal(hd, "<")) {
    return "l.lt";
  } else if (al_equal(hd, "<=")) {
    return "l.le";
  } else if (al_equal(hd, ">")) {
    return "l.gt";
  } else if (al_equal(hd, ">=")) {
    return "l.ge";
  } else if (al_equal(hd, "u<")) {
    return "l.ult";
  } else if (al_equal(hd, "u<=")) {
    return "l.ule";
  } else if (al_equal(hd, "u>")) {
    return "l.ugt";
  } else if (al_equal(hd, "u>=")) {
    return "l.uge";
  } else {
    return null;
  }
}

/** Maps an Alien-S v2 f64 or f32 binary arithmetic keyword to its (AIR-L-opcode result-type) pair. */
export function xaAirRtFbinOp(hd: unknown): unknown {
  if (al_equal(hd, "fadd")) {
    return ["l.fadd", "f64"];
  } else if (al_equal(hd, "fsub")) {
    return ["l.fsub", "f64"];
  } else if (al_equal(hd, "fmul")) {
    return ["l.fmul", "f64"];
  } else if (al_equal(hd, "fdiv")) {
    return ["l.fdiv", "f64"];
  } else if (al_equal(hd, "f32-add")) {
    return ["l.fadd", "f32"];
  } else if (al_equal(hd, "f32-sub")) {
    return ["l.fsub", "f32"];
  } else if (al_equal(hd, "f32-mul")) {
    return ["l.fmul", "f32"];
  } else if (al_equal(hd, "f32-div")) {
    return ["l.fdiv", "f32"];
  } else {
    return null;
  }
}

/** Maps an Alien-S v2 floating-point comparison keyword to its AIR l.fcmp predicate symbol. */
export function xaAirRtFcmpOp(hd: unknown): unknown {
  if (al_equal(hd, "f==")) {
    return "oeq";
  } else if (al_equal(hd, "f!=")) {
    return "une";
  } else if (al_equal(hd, "f<")) {
    return "olt";
  } else if (al_equal(hd, "f<=")) {
    return "ole";
  } else if (al_equal(hd, "f>")) {
    return "ogt";
  } else if (al_equal(hd, "f>=")) {
    return "oge";
  } else if (al_equal(hd, "f-ord")) {
    return "ord";
  } else {
    return null;
  }
}

/**
 * Resolves an ISA string, canonical target triple, or target descriptor to its ordered (impl ...) fallback chain.
 * Legacy ISA strings ("x86-64", "aarch64") prepend "static" so zero-libc --out-elf builds emit zero external C calls.
 */
export function xaAirRtTargetChain(target: unknown): unknown {
  if ((pairp(target) && (xaListLen(target) >= 8n))) {
    return xaTgtImplChain(target);
  } else if (al_equal(target, "x86-64")) {
    return ["static", "x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"];
  } else if (al_equal(target, "aarch64")) {
    return ["static", "aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"];
  } else if (stringp(target)) {
    const td = xaTgtLookup(target);
    if ((!(td === null))) {
      return xaTgtImplChain(td);
    } else {
      return [target, "portable"];
    }
  } else {
    return ["portable"];
  }
}

/** Reports whether a target string or descriptor belongs to the Apple (Darwin/iOS) target family. */
export function xaAirRtTargetAppleP(target: unknown): unknown {
  return al_bool((!(xaAirRtInListP("apple", xaAirRtTargetChain(target)) === null)));
}

/** Reports whether a target string or descriptor belongs to the Windows target family. */
export function xaAirRtTargetWindowsP(target: unknown): unknown {
  return al_bool((!(xaAirRtInListP("windows", xaAirRtTargetChain(target)) === null)));
}

/** Reports whether a target lowers Linux (sys ...) forms through PAL bridge routines (Apple or Windows). */
export function xaAirRtTargetPalSysP(target: unknown): unknown {
  return al_or(xaAirRtTargetAppleP(target), () => xaAirRtTargetWindowsP(target));
}

/** Maps a Linux syscall name to its PAL compatibility bridge routine when lowering for Apple or Windows. */
export function xaAirRtSysPalName(sname: unknown): unknown {
  if (al_equal(sname, "mmap")) {
    return "rt_pal_sys_mmap";
  } else if (al_equal(sname, "munmap")) {
    return "rt_pal_munmap";
  } else if (al_equal(sname, "mprotect")) {
    return "rt_pal_mprotect";
  } else if (al_equal(sname, "madvise")) {
    return "rt_pal_madvise";
  } else if (al_equal(sname, "close")) {
    return "rt_pal_close";
  } else if (al_equal(sname, "read")) {
    return "rt_pal_read";
  } else if (al_equal(sname, "write")) {
    return "rt_pal_write";
  } else if (al_equal(sname, "openat")) {
    return "rt_pal_sys_openat";
  } else if (al_equal(sname, "exit_group")) {
    return "rt_pal_exit";
  } else if (al_equal(sname, "sched_yield")) {
    return "rt_pal_sched_yield";
  } else if (al_equal(sname, "gettid")) {
    return "rt_pal_tid";
  } else if (al_equal(sname, "getrandom")) {
    return "rt_pal_sys_getrandom";
  } else if (al_equal(sname, "clock_gettime")) {
    return "rt_pal_sys_clock_gettime";
  } else if (al_equal(sname, "nanosleep")) {
    return "rt_pal_sys_nanosleep";
  } else if (al_equal(sname, "futex")) {
    return "rt_pal_sys_futex";
  } else if (al_equal(sname, "fcntl")) {
    return "rt_pal_sys_fcntl";
  } else if (al_equal(sname, "socket")) {
    return "rt_pal_socket";
  } else if (al_equal(sname, "bind")) {
    return "rt_pal_bind";
  } else if (al_equal(sname, "listen")) {
    return "rt_pal_listen";
  } else if (al_equal(sname, "accept4")) {
    return "rt_pal_sys_accept4";
  } else if (al_equal(sname, "connect")) {
    return "rt_pal_connect";
  } else if (al_equal(sname, "sendto")) {
    return "rt_pal_sendto";
  } else if (al_equal(sname, "recvfrom")) {
    return "rt_pal_recvfrom";
  } else if (al_equal(sname, "setsockopt")) {
    return "rt_pal_setsockopt";
  } else if (al_equal(sname, "shutdown")) {
    return "rt_pal_shutdown";
  } else if (al_equal(sname, "ppoll")) {
    return "rt_pal_sys_ppoll";
  } else if (al_equal(sname, "pipe2")) {
    return "rt_pal_sys_pipe2";
  } else if (al_equal(sname, "mkdirat")) {
    return "rt_pal_sys_mkdirat";
  } else if (al_equal(sname, "unlinkat")) {
    return "rt_pal_sys_unlinkat";
  } else if (al_equal(sname, "renameat")) {
    return "rt_pal_sys_renameat";
  } else if (al_equal(sname, "readlinkat")) {
    return "rt_pal_sys_readlinkat";
  } else if (al_equal(sname, "getcwd")) {
    return "rt_pal_getcwd";
  } else if (al_equal(sname, "fchmod")) {
    return "rt_pal_sys_fchmod";
  } else if (al_equal(sname, "fchmodat")) {
    return "rt_pal_sys_fchmodat";
  } else if (al_equal(sname, "wait4")) {
    return "rt_pal_sys_wait4";
  } else if (al_equal(sname, "kill")) {
    return "rt_pal_sys_kill";
  } else if (al_equal(sname, "dup3")) {
    return "rt_pal_sys_dup3";
  } else if (al_equal(sname, "ioctl")) {
    return "rt_pal_sys_ioctl";
  } else if (al_equal(sname, "rt_sigaction")) {
    return "rt_pal_sys_sigaction";
  } else if (al_equal(sname, "prlimit64")) {
    return "rt_pal_sys_prlimit64";
  } else if (al_equal(sname, "getrlimit")) {
    return "rt_pal_sys_getrlimit";
  } else if (al_equal(sname, "prctl")) {
    return "rt_pal_sys_enosys5";
  } else if (al_equal(sname, "seccomp")) {
    return "rt_pal_sys_enosys3";
  } else if (al_equal(sname, "close_range")) {
    return "rt_pal_sys_enosys3";
  } else if (al_equal(sname, "clone")) {
    return "rt_pal_sys_enosys5";
  } else if (al_equal(sname, "execve")) {
    return "rt_pal_sys_enosys3";
  } else if (al_equal(sname, "statx")) {
    return "rt_pal_sys_statx";
  } else if (al_equal(sname, "newfstatat")) {
    return "rt_pal_sys_fstatat";
  } else if (al_equal(sname, "getdents64")) {
    return "rt_pal_sys_enosys3";
  } else {
    return "rt_pal_sys_enosys0";
  }
}

/** Compatibility alias mapping a Linux syscall name to its PAL bridge routine on Apple or Windows targets. */
export function xaAirRtAppleSysPalName(sname: unknown): unknown {
  return xaAirRtSysPalName(sname);
}

/** Searches (impl ...) arms for the exact key string and returns its body list or nil. */
export function xaAirRtFindImplArm(arms: unknown, key: unknown): unknown {
  if ((arms === null)) {
    return null;
  } else {
    const a = head(arms);
    const k = (pairp(a) ? xaAirRtKwStr(head(a)) : null);
    if (al_equal(k, key)) {
      return tail(a);
    } else {
      return xaAirRtFindImplArm(tail(arms), key);
    }
  }
}

/** Walks an ordered target-chain list, returning the first matching (impl ...) arm body or nil. */
export function xaAirRtPickImplChain(arms: unknown, chain: unknown): unknown {
  if ((chain === null)) {
    return null;
  } else {
    const hit = xaAirRtFindImplArm(arms, head(chain));
    if ((!(hit === null))) {
      return hit;
    } else {
      return xaAirRtPickImplChain(arms, tail(chain));
    }
  }
}

/** Selects the highest-priority matching target arm from an (impl ...) form using the target's impl-chain. */
export function xaAirRtPickImpl(arms: unknown, target: unknown): unknown {
  return xaAirRtPickImplChain(arms, xaAirRtTargetChain(target));
}

/** Snapshots the current SSA operand for each listed slot ID to form branch/jump block arguments. */
export function xaAirRtSidsOps(sids: unknown, svals: unknown, acc: unknown): unknown {
  if ((sids === null)) {
    return reverse(acc);
  } else {
    const sid = head(sids);
    const h = xaSbGet(sid, svals);
    return xaAirRtSidsOps(tail(sids), svals, cons(((h === null) ? [sym("imm-i"), 0n] : tail(h)), acc));
  }
}

/** Finds active slot IDs whose SSA operands differ between two branches and therefore need join parameters. */
export function xaAirRtDiffSidsLoop(sids: unknown, v1: unknown, v2: unknown, acc: unknown): unknown {
  if ((sids === null)) {
    return reverse(acc);
  } else {
    const sid = head(sids);
    const h1 = xaSbGet(sid, v1);
    const h2 = xaSbGet(sid, v2);
    const o1 = ((h1 === null) ? null : tail(h1));
    const o2 = ((h2 === null) ? null : tail(h2));
    return xaAirRtDiffSidsLoop(tail(sids), v1, v2, (al_equal(o1, o2) ? acc : cons(sid, acc)));
  }
}

/** Creates fresh SSA block parameters for mutated slots and returns the updated slot-to-operand map. */
export function xaAirRtMkBlkParams(sids: unknown, pfx: unknown, stys: unknown, st: unknown, paramsAcc: unknown, valsMap: unknown): unknown {
  if ((sids === null)) {
    return [reverse(paramsAcc), valsMap, st];
  } else {
    const sid = head(sids);
    const ty = tail(xaSbGet(sid, stys));
    const vr = xaAirRtFreshVal(pfx, st);
    const vn = head(vr);
    const st1 = tail(vr);
    return xaAirRtMkBlkParams(tail(sids), pfx, stys, st1, cons([vn, ty, null], paramsAcc), xaSbPut(sid, [sym("var"), vn], valsMap));
  }
}

/** Backpatches a branch's placeholder "__pending__" jump terminator once the join block and phi args are known. */
export function xaAirRtPatchLastJump(fblks: unknown, targetBid: unknown, jblkName: unknown, args: unknown): unknown {
  return xaAirRtPatchFblksLoop(fblks, targetBid, jblkName, args, null);
}

/** Searches closed blocks for a specific predecessor block and replaces its terminator with a finalized jump. */
export function xaAirRtPatchFblksLoop(fblks: unknown, targetBname: unknown, jblkName: unknown, args: unknown, acc: unknown): unknown {
  if ((fblks === null)) {
    return reverse(acc);
  } else {
    const fb = head(fblks);
    if (al_equal(nth(0n, fb), targetBname)) {
      const nfb = [
        nth(0n, fb),
        nth(1n, fb),
        nth(2n, fb),
        xaAirMkTerm("jump", [[sym("blk-ref"), jblkName, args]], null, null),
        nth(4n, fb)
      ];
      return xaRevPrepend(acc, cons(nfb, tail(fblks)));
    } else {
      return xaAirRtPatchFblksLoop(tail(fblks), targetBname, jblkName, args, cons(fb, acc));
    }
  }
}

/** Closes the current open block with an unconditional jump carrying block arguments. */
export function xaAirRtCloseWithJump(bname: unknown, args: unknown, st: unknown): unknown {
  return xaAirRtCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bname, args]], null, null), st);
}

/** Distinguishes integer literals from f64 constants during condition and memory-address folding. */
export function xaAirRtIntLitP(x: unknown): unknown {
  return (numberp(x) && al_bool((!f64p(x))));
}

/** Detects statically true integer `==`/`!=` literal comparisons so `while` and `step-cond` can elide dead tests. */
export function xaAirRtConstTrueP(form: unknown): unknown {
  if ((pairp(form) &&
    al_truthy(xaAirProperListP(form)) &&
    al_equal(xaListLen(form), 3n) &&
    al_truthy(xaAirRtIntLitP(nth(1n, form))) &&
    al_truthy(xaAirRtIntLitP(nth(2n, form))))) {
    const hd = xaAirRtKwStr(head(form));
    return (
      (al_equal(hd, "==") && al_bool((nth(1n, form) === nth(2n, form)))) ||
      (al_equal(hd, "!=") && al_bool((!(nth(1n, form) === nth(2n, form)))))
    );
  } else {
    return null;
  }
}

/** Recognizes expressions guaranteed to yield an AIR `b1` value for direct short-circuit branching and `select`-to-`zext` lowering. */
export function xaAirRtB1ExprP(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
    return null;
  } else {
    const hd = xaAirRtKwStr(head(form));
    if ((!(xaAirRtCmpOp(hd) === null))) {
      return true;
    } else if ((!(xaAirRtFcmpOp(hd) === null))) {
      return true;
    } else if (al_equal(hd, "not")) {
      return true;
    } else if ((al_equal(hd, "and") || al_equal(hd, "or"))) {
      if ((tail(form) === null)) {
        return true;
      } else {
        return xaAirRtB1ExprP(nth(1n, form));
      }
    } else {
      return null;
    }
  }
}

/**
 * Scans a loop body worklist (skipping nested `while`s and picking the active `impl` branch) to detect
 * whether any `break` exits the enclosing loop.
 */
export function xaAirRtScanBreakLoop(wl: unknown, target: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const f = head(wl);
    const rest = tail(wl);
    if ((!(pairp(f) && al_truthy(xaAirProperListP(f))))) {
      return xaAirRtScanBreakLoop(rest, target);
    } else {
      const hd = xaAirRtKwStr(head(f));
      if (al_equal(hd, "break")) {
        return true;
      } else if (al_equal(hd, "while")) {
        return xaAirRtScanBreakLoop(rest, target);
      } else if (al_equal(hd, "progn")) {
        return xaAirRtScanBreakLoop(xaAppendFast(tail(f), rest), target);
      } else if ((al_equal(hd, "let") || al_equal(hd, "let*"))) {
        return xaAirRtScanBreakLoop(xaAppendFast(tail(tail(f)), rest), target);
      } else if (al_equal(hd, "let-mv")) {
        return xaAirRtScanBreakLoop(xaAppendFast(tail(tail(tail(f))), rest), target);
      } else if (al_equal(hd, "if")) {
        const wl1 = ((xaListLen(f) >= 4n) ? cons(nth(3n, f), rest) : rest);
        return xaAirRtScanBreakLoop(cons(nth(2n, f), wl1), target);
      } else if ((al_equal(hd, "when") || al_equal(hd, "unless"))) {
        return xaAirRtScanBreakLoop(xaAppendFast(tail(tail(f)), rest), target);
      } else if (al_equal(hd, "impl")) {
        const br = xaAirRtPickImpl(tail(f), target);
        if ((br === null)) {
          return xaAirRtScanBreakLoop(rest, target);
        } else {
          return xaAirRtScanBreakLoop(xaAppendFast(br, rest), target);
        }
      } else {
        return xaAirRtScanBreakLoop(rest, target);
      }
    }
  }
}

/** Guards folded memory displacements within +/-1 MiB so combined offsets stay safely within native addressing-mode limits. */
export function xaAirRtDispOkP(d: unknown): unknown {
  return (al_bool((d >= -1048576n)) && al_bool((d <= 1048576n)));
}

/**
 * Peels constant integer offsets out of nested `+`/`-` chains into a `(residual . disp)` pair whenever
 * the accumulated displacement stays in range.
 */
export function xaAirRtPeelI64Const(expr: unknown, acc: unknown): unknown {
  if ((pairp(expr) && al_truthy(xaAirProperListP(expr)) && al_equal(xaListLen(expr), 3n))) {
    const hd = xaAirRtKwStr(head(expr));
    const a = nth(1n, expr);
    const b = nth(2n, expr);
    if ((al_equal(hd, "+") && al_truthy(xaAirRtIntLitP(b)) && al_truthy(xaAirRtDispOkP((acc + b))))) {
      return xaAirRtPeelI64Const(a, (acc + b));
    } else if ((al_equal(hd, "+") && al_truthy(xaAirRtIntLitP(a)) && al_truthy(xaAirRtDispOkP((acc + a))))) {
      return xaAirRtPeelI64Const(b, (acc + a));
    } else if ((al_equal(hd, "-") && al_truthy(xaAirRtIntLitP(b)) && al_truthy(xaAirRtDispOkP((acc - b))))) {
      return xaAirRtPeelI64Const(a, (acc - b));
    } else {
      return cons(expr, acc);
    }
  } else {
    return cons(expr, acc);
  }
}

/**
 * Extracts a constant byte displacement from `i64->ptr` (canceling `val->i64` round-trips) or constant `ptr+`
 * bases, returning `(base . disp)`.
 */
export function xaAirRtPeelBase(baseForm: unknown): unknown {
  if ((pairp(baseForm) && al_truthy(xaAirProperListP(baseForm)))) {
    const hd = xaAirRtKwStr(head(baseForm));
    const n = xaListLen(baseForm);
    if ((al_equal(hd, "i64->ptr") && al_equal(n, 2n))) {
      const pr = xaAirRtPeelI64Const(nth(1n, baseForm), 0n);
      const e0 = head(pr);
      const k0 = tail(pr);
      if ((pairp(e0) &&
        al_truthy(xaAirProperListP(e0)) &&
        al_equal(xaListLen(e0), 2n) &&
        al_equal(xaAirRtKwStr(head(e0)), "val->i64"))) {
        return cons(nth(1n, e0), k0);
      } else if ((k0 === 0n)) {
        return cons(baseForm, 0n);
      } else {
        return cons([sym("i64->ptr"), e0], k0);
      }
    } else if ((al_equal(hd, "ptr+") &&
      al_equal(n, 3n) &&
      al_truthy(xaAirRtIntLitP(nth(2n, baseForm))) &&
      al_truthy(xaAirRtDispOkP(nth(2n, baseForm))))) {
      return cons(nth(1n, baseForm), nth(2n, baseForm));
    } else {
      return cons(baseForm, 0n);
    }
  } else {
    return cons(baseForm, 0n);
  }
}

/**
 * Matches scaled-index expressions (`*` by scale, or `shl` by 2/3 for scale 4/8) and returns the unscaled
 * index expression or `nil` for SIB folding.
 */
export function xaAirRtMatchScaled(expr: unknown, scale: unknown): unknown {
  if ((pairp(expr) && al_truthy(xaAirProperListP(expr)) && al_equal(xaListLen(expr), 3n))) {
    const hd = xaAirRtKwStr(head(expr));
    const a = nth(1n, expr);
    const b = nth(2n, expr);
    if ((al_equal(hd, "*") && al_truthy(xaAirRtIntLitP(b)) && (b === scale))) {
      return a;
    } else if ((al_equal(hd, "*") && al_truthy(xaAirRtIntLitP(a)) && (a === scale))) {
      return b;
    } else if ((al_equal(hd, "shl") && (scale === 8n) && al_truthy(xaAirRtIntLitP(b)) && (b === 3n))) {
      return a;
    } else if ((al_equal(hd, "shl") && (scale === 4n) && al_truthy(xaAirRtIntLitP(b)) && (b === 2n))) {
      return a;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Maps an AIR memory element type to its native SIB index scale (8, 4, 1) or 0 when indexed addressing is unsupported. */
export function xaAirRtNativeSibScale(mty: unknown): unknown {
  if ((al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr"))) {
    return 8n;
  } else if (al_equal(mty, "i32")) {
    return 4n;
  } else if (al_equal(mty, "i8")) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Returns either (list 'load base-form off-form) or (list 'loadx base-form idx-form scale disp) */
export function xaAirRtFoldMem(mty: unknown, baseForm: unknown, offForm: unknown): unknown {
  const bp = xaAirRtPeelBase(baseForm);
  const b0 = head(bp);
  const k0 = tail(bp);
  const op = xaAirRtPeelI64Const(offForm, 0n);
  const o0 = head(op);
  const k1 = tail(op);
  const tot = (k0 + k1);
  const sc = xaAirRtNativeSibScale(mty);
  if ((al_truthy(xaAirRtIntLitP(o0)) && al_truthy(xaAirRtDispOkP((o0 + tot))))) {
    const cdisp = (o0 + tot);
    if (((sc > 0n) &&
      pairp(b0) &&
      al_truthy(xaAirProperListP(b0)) &&
      al_equal(xaListLen(b0), 2n) &&
      al_equal(xaAirRtKwStr(head(b0)), "i64->ptr") &&
      pairp(nth(1n, b0)) &&
      al_truthy(xaAirProperListP(nth(1n, b0))) &&
      al_equal(xaListLen(nth(1n, b0)), 3n) &&
      al_equal(xaAirRtKwStr(head(nth(1n, b0))), "+"))) {
      const a1 = nth(1n, nth(1n, b0));
      const a2 = nth(2n, nth(1n, b0));
      const idx2 = ((sc === 1n) ? a2 : xaAirRtMatchScaled(a2, sc));
      const idx1 = ((!(idx2 === null)) ? null : ((sc === 1n) ? null : xaAirRtMatchScaled(a1, sc)));
      if ((!(idx2 === null))) {
        const bp2 = xaAirRtPeelBase([sym("i64->ptr"), a1]);
        if (al_truthy(xaAirRtDispOkP((cdisp + tail(bp2))))) {
          return [sym("loadx"), head(bp2), idx2, sc, (cdisp + tail(bp2))];
        } else {
          return [sym("load"), b0, cdisp];
        }
      } else if (((!(idx1 === null)) && symbolp(a2))) {
        const bp2 = xaAirRtPeelBase([sym("i64->ptr"), a2]);
        if (al_truthy(xaAirRtDispOkP((cdisp + tail(bp2))))) {
          return [sym("loadx"), head(bp2), idx1, sc, (cdisp + tail(bp2))];
        } else {
          return [sym("load"), b0, cdisp];
        }
      } else {
        return [sym("load"), b0, cdisp];
      }
    } else {
      return [sym("load"), b0, cdisp];
    }
  } else if (((sc > 1n) && al_truthy(xaAirRtDispOkP(tot)))) {
    const idx = xaAirRtMatchScaled(o0, sc);
    if ((!(idx === null))) {
      return [sym("loadx"), b0, idx, sc, tot];
    } else if ((k0 === 0n)) {
      return [sym("load"), b0, offForm];
    } else {
      return [sym("load"), b0, [sym("+"), offForm, k0]];
    }
  } else if (((sc === 1n) && al_truthy(xaAirRtDispOkP(tot)))) {
    return [sym("loadx"), b0, o0, 1n, tot];
  } else {
    if ((k0 === 0n)) {
      return [sym("load"), b0, offForm];
    } else {
      return [sym("load"), baseForm, offForm];
    }
  }
}

/**
 * Lowers boolean conditions directly into CFG branches (inverting `not`, short-circuiting `b1` `and`/`or`,
 * and eliding constant-true tests) before falling back to value evaluation.
 */
export function xaAirRtStepCond(condE: unknown, tb: unknown, targs: unknown, fb: unknown, fargs: unknown, kstk: unknown, st: unknown): unknown {
  if (al_truthy(xaAirRtConstTrueP(condE))) {
    return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(tb, targs, st));
  } else if ((pairp(condE) && al_truthy(xaAirProperListP(condE)))) {
    const hd = xaAirRtKwStr(head(condE));
    const n = xaListLen(condE);
    if ((al_equal(hd, "not") && al_equal(n, 2n))) {
      return xaAirRtStepCond(nth(1n, condE), fb, fargs, tb, targs, kstk, st);
    } else if ((al_equal(hd, "and") && al_equal(n, 1n))) {
      return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(tb, targs, st));
    } else if ((al_equal(hd, "and") && al_equal(n, 2n))) {
      return xaAirRtStepCond(nth(1n, condE), tb, targs, fb, fargs, kstk, st);
    } else if ((al_equal(hd, "and") && (n >= 3n) && al_truthy(xaAirRtB1ExprP(nth(1n, condE))))) {
      const brm = xaAirRtFreshBlk("ca_", st);
      const mid = head(brm);
      const restE = (al_equal(n, 3n) ? nth(2n, condE) : cons(sym("and"), tail(tail(condE))));
      return xaAirRtStepCond(nth(1n, condE), mid, null, fb, fargs, cons([sym("k-cond-next"), mid, restE, tb, targs, fb, fargs], kstk), tail(brm));
    } else if ((al_equal(hd, "or") && al_equal(n, 1n))) {
      return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(fb, fargs, st));
    } else if ((al_equal(hd, "or") && al_equal(n, 2n))) {
      return xaAirRtStepCond(nth(1n, condE), tb, targs, fb, fargs, kstk, st);
    } else if ((al_equal(hd, "or") && (n >= 3n) && al_truthy(xaAirRtB1ExprP(nth(1n, condE))))) {
      const brm = xaAirRtFreshBlk("co_", st);
      const mid = head(brm);
      const restE = (al_equal(n, 3n) ? nth(2n, condE) : cons(sym("or"), tail(tail(condE))));
      return xaAirRtStepCond(nth(1n, condE), tb, targs, mid, null, cons([sym("k-cond-next"), mid, restE, tb, targs, fb, fargs], kstk), tail(brm));
    } else {
      return xaAirRtStep([sym("expr"), condE], cons([sym("k-br-cond"), tb, targs, fb, fargs], kstk), st);
    }
  } else {
    return xaAirRtStep([sym("expr"), condE], cons([sym("k-br-cond"), tb, targs, fb, fargs], kstk), st);
  }
}

/** Resolves a thread-context (TC) slot's AIR type ("val" for GC-traced slots, "i64" for raw slots). */
export function xaAirRtTcSlotTy(sname: unknown): unknown {
  const info = xaAirTcSlotInfo(sname);
  if ((info === null)) {
    throw new Error(("xa-air-rt: unknown TC slot " + sname));
  } else if (al_truthy(nth(1n, info))) {
    return "val";
  } else {
    return "i64";
  }
}

/** Looks up a lexical variable's current SSA operand and AIR type, erroring if unbound. */
export function xaAirRtEvalVar(nm: unknown, st: unknown): unknown {
  const key = (stringp(nm) ? nm : formatSexp(nm));
  const h = xaSbGet(key, xaAirRtStEnv(st));
  const sid = ((h === null) ? null : tail(h));
  if ((sid === null)) {
    throw new Error(("xa-air-rt: unbound variable " + key));
  } else {
    const vop = tail(xaSbGet(sid, xaAirRtStSvals(st)));
    const ty = tail(xaSbGet(sid, xaAirRtStStys(st)));
    return cons(vop, ty);
  }
}

/** Parses (let-mv ((name ty) ...) ...) multi-value result bindings into (name . ty) pairs. */
export function xaAirRtParseMvBindings(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    const b = head(bs);
    if ((!(pairp(b) && al_equal(xaListLen(b), 2n)))) {
      throw new Error("xa-air-rt: let-mv binding must be (name ty)");
    } else {
      const nm = xaAirIdentStr(nth(0n, b));
      const ty = xaAirRtParseTy(nth(1n, b));
      if ((!stringp(nm))) {
        throw new Error("xa-air-rt: let-mv binding name must be identifier");
      } else {
        return xaAirRtParseMvBindings(tail(bs), cons(cons(nm, ty), acc));
      }
    }
  }
}

/** Allocates fresh SSA destination names for a multi-value instruction (ovf arithmetic, CAS, multi-ret call). */
export function xaAirRtFreshMvDsts(bs: unknown, pfx: unknown, st: unknown, dstsRev: unknown, varsRev: unknown): unknown {
  if ((bs === null)) {
    return [reverse(dstsRev), reverse(varsRev), st];
  } else {
    const b = head(bs);
    const nm = head(b);
    const ty = tail(b);
    const vr = xaAirRtFreshVal(pfx, st);
    const vn = head(vr);
    return xaAirRtFreshMvDsts(tail(bs), pfx, tail(vr), cons([vn, ty], dstsRev), cons([nm, ty, [sym("var"), vn]], varsRev));
  }
}

/** Emits the AIR-L instruction for a unary Alien-S v2 operator (casts, bitops, float converts, boolean not). */
export function xaAirRtApplyUnop(hd: unknown, pairOp: unknown, st: unknown): unknown {
  const op = head(pairOp);
  if (al_equal(hd, "val->i64")) {
    return xaAirRtEmit1("vb_", "i64", "l.val.bits", [op], st);
  } else if (al_equal(hd, "i64->val")) {
    return xaAirRtEmit1("iv_", "val", "l.val.from.i64", [op], st);
  } else if (al_equal(hd, "ptr->i64")) {
    return xaAirRtEmit1("pi_", "i64", "l.ptr.to.i64", [op], st);
  } else if (al_equal(hd, "i64->ptr")) {
    return xaAirRtEmit1("ip_", "ptr", "l.i64.to.ptr", [op], st);
  } else if (al_equal(hd, "fix-word")) {
    return xaAirRtEmit1("fx_", "val", "l.fix.word", [op], st);
  } else if (al_equal(hd, "neg")) {
    return xaAirRtEmit1("ng_", "i64", "l.neg", [op], st);
  } else if (al_equal(hd, "fsqrt")) {
    return xaAirRtEmit1("sq_", "f64", "l.fsqrt", [op], st);
  } else if (al_equal(hd, "i64->f64")) {
    return xaAirRtEmit1("cf_", "f64", "l.cvt.f64.i64", [op], st);
  } else if (al_equal(hd, "f64->i64")) {
    return xaAirRtEmit1("ci_", "i64", "l.cvt.i64.f64", [op], st);
  } else if (al_equal(hd, "f32->f64")) {
    return xaAirRtEmit1("cf_", "f64", "l.cvt.f64.f32", [op], st);
  } else if (al_equal(hd, "f64->f32")) {
    return xaAirRtEmit1("cf_", "f32", "l.cvt.f32.f64", [op], st);
  } else if (al_equal(hd, "popcnt")) {
    return xaAirRtEmit1("pc_", "i64", "l.popcnt", [op], st);
  } else if (al_equal(hd, "clz")) {
    return xaAirRtEmit1("lz_", "i64", "l.clz", [op], st);
  } else if (al_equal(hd, "ctz")) {
    return xaAirRtEmit1("tz_", "i64", "l.ctz", [op], st);
  } else if (al_equal(hd, "bswap32")) {
    return xaAirRtEmit1("bs_", "i32", "l.bswap", [op], st);
  } else if (al_equal(hd, "bswap64")) {
    return xaAirRtEmit1("bs_", "i64", "l.bswap", [op], st);
  } else if (al_equal(hd, "not")) {
    const r1 = xaAirRtEmit1("nz_", "i64", "l.zext", [[sym("imm-type"), "i64"], op], st);
    return xaAirRtEmit1("nt_", "b1", "l.eq", [head(head(r1)), [sym("imm-i"), 0n]], tail(r1));
  } else {
    throw new Error(("xa-air-rt: unknown unary op " + hd));
  }
}

/**
 * Emits `opc a b` (true means out of bounds) in the open block and closes it with a branch to err-ref
 * or a fresh continuation block; returns (continuation-block . st) with the continuation still unopened.
 */
export function xaAirRtSGuard(opc: unknown, a: unknown, b: unknown, errRef: unknown, st: unknown): unknown {
  const c = xaAirRtEmit1("ck_", "b1", opc, [a, b], st);
  const nx = xaAirRtFreshBlk("sck_", tail(c));
  const br = xaAirMkTerm("br", [head(head(c)), errRef, [sym("blk-ref"), head(nx), null]], null, null);
  return cons(head(nx), xaAirRtCloseBlk(br, tail(nx)));
}

/**
 * Emits guard specs in order: `(opc a b)` traps when true (b may be 'tmp), `("sub8" x)` sets tmp = x - 8.
 * Returns (pending-block . st): pending, when non-nil, is the closed predecessor's unopened continuation.
 */
export function xaAirRtSGuardsLoop(specs: unknown, tmp: unknown, errRef: unknown, nxt: unknown, st: unknown): unknown {
  if ((specs === null)) {
    return cons(nxt, st);
  } else {
    const st1 = ((nxt === null) ? st : xaAirRtOpenBlk(nxt, null, null, st));
    const sp = head(specs);
    if (al_equal(head(sp), "sub8")) {
      const r = xaAirRtEmit1("lm_", "i64", "l.sub", [nth(1n, sp), [sym("imm-i"), 8n]], st1);
      return xaAirRtSGuardsLoop(tail(specs), head(head(r)), errRef, null, tail(r));
    } else {
      const g = xaAirRtSGuard(head(sp), nth(1n, sp), (al_eq(nth(2n, sp), sym("tmp")) ? tmp : nth(2n, sp)), errRef, st1);
      return xaAirRtSGuardsLoop(tail(specs), tmp, errRef, head(g), tail(g));
    }
  }
}

/**
 * Emits typed Alien-S bounds guards (ending in a guard), one shared cold `trap bounds` block, and
 * opens the in-bounds continuation block.
 */
export function xaAirRtSGuarded(specs: unknown, st: unknown): unknown {
  const chk = (
    (specs === null)
      ? (() => { throw new Error("xa-air-rt: checked access without guards"); })()
      : true
  );
  const err = xaAirRtFreshBlk("soob_", st);
  const r = xaAirRtSGuardsLoop(specs, null, [sym("blk-ref"), head(err), null], null, tail(err));
  const __th_1 = xaAirRtOpenBlk(head(err), null, ["cold"], tail(r));
  const __th_2 = xaAirRtCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "bounds"]], null, null), __th_1);
  return xaAirRtOpenBlk(head(r), null, null, __th_2);
}

/**
 * Guard specs for a w-byte (1 or 8) access at idx under check mode "both", "neg" (only idx >= 0 unproven),
 * "end" (only idx + w <= len unproven) or "none" (index proven; put! keeps its value guard); other modes are
 * rejected. Signed compares fail closed on negative lengths: idx >= len traps for w = 1; for w = 8, len < 8
 * traps and then idx u> len - 8 rejects both negative and too-large idx.
 */
export function xaAirRtSIdxSpecs(mode: unknown, len_2: unknown, idx: unknown, w: unknown): unknown {
  const neg = ["l.lt", idx, [sym("imm-i"), 0n]];
  const hasEnd = (al_equal(mode, "both") || al_equal(mode, "end"));
  if ((!(al_truthy(hasEnd) || al_equal(mode, "neg") || al_equal(mode, "none")))) {
    throw new Error(("xa-air-rt: unknown typed Alien-S check mode " + al_str(mode)));
  } else if (((w === 8n) && al_truthy(hasEnd))) {
    return [["l.lt", len_2, [sym("imm-i"), 8n]], ["sub8", len_2], ["l.ugt", idx, sym("tmp")]];
  } else if (al_equal(mode, "none")) {
    return null;
  } else if ((w === 8n)) {
    return [neg];
  } else if (al_equal(mode, "both")) {
    return [neg, ["l.ge", idx, len_2]];
  } else if (al_equal(mode, "end")) {
    return [["l.ge", idx, len_2]];
  } else {
    return [neg];
  }
}

/** Checked byte read for typed Alien-S `at`: emits the index guards mode requires, then zero-extends the byte. */
export function xaAirRtSByteAt(mode: unknown, ptr: unknown, len_2: unknown, idx: unknown, st: unknown): unknown {
  const st1 = xaAirRtSGuarded(xaAirRtSIdxSpecs(mode, len_2, idx, 1n), st);
  const byte = xaAirRtEmit1("ld_", "i8", "l.load", [[sym("imm-type"), "i8"], ptr, idx], st1);
  return xaAirRtEmit1("cv_", "i64", "l.zext", [[sym("imm-type"), "i64"], head(head(byte))], tail(byte));
}

/** Checked little-endian 8-byte read for typed Alien-S `load-u64` (unaligned; both targets are little-endian). */
export function xaAirRtSLoadU64(mode: unknown, ptr: unknown, len_2: unknown, idx: unknown, st: unknown): unknown {
  const st1 = xaAirRtSGuarded(xaAirRtSIdxSpecs(mode, len_2, idx, 8n), st);
  return xaAirRtEmit1("ld_", "i64", "l.load", [[sym("imm-type"), "i64"], ptr, idx], st1);
}

/**
 * Checked byte store for typed Alien-S `put!`: the index guards mode requires, then a value guard
 * (unsigned val > 255) before truncating and storing i8.
 */
export function xaAirRtSBytePut(mode: unknown, ptr: unknown, len_2: unknown, idx: unknown, val: unknown, st: unknown): unknown {
  const specs = xaAppendFast(xaAirRtSIdxSpecs(mode, len_2, idx, 1n), [["l.ugt", val, [sym("imm-i"), 255n]]]);
  const st1 = xaAirRtSGuarded(specs, st);
  const bval = xaAirRtEmit1("cv_", "i8", "l.trunc", [[sym("imm-type"), "i8"], val], st1);
  return xaAirRtEmit0("l.store", [[sym("imm-type"), "i8"], ptr, idx, head(head(bval))], tail(bval));
}

/** Emits the AIR instruction for a value-producing Alien-S v2 form once all argument expressions are lowered. */
export function xaAirRtFinishExprCall(kind: unknown, extra: unknown, vals: unknown, st: unknown): unknown {
  if (al_equal(kind, sym("unop"))) {
    return xaAirRtApplyUnop(extra, nth(0n, vals), st);
  } else if (al_equal(kind, sym("ty-unop"))) {
    const op = head(nth(0n, vals));
    const dty = extra;
    const airOp = head(extra);
    const mty = tail(extra);
    return xaAirRtEmit1("cv_", mty, airOp, [[sym("imm-type"), mty], op], st);
  } else if (al_equal(kind, sym("binop"))) {
    const a = head(nth(0n, vals));
    const b = head(nth(1n, vals));
    return xaAirRtEmit1("op_", nth(1n, extra), nth(0n, extra), [a, b], st);
  } else if (al_equal(kind, sym("fcmp"))) {
    return xaAirRtEmit1("fc_", "b1", "l.fcmp", [[sym("imm-sym"), extra], head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("rotr32"))) {
    const rty = (al_equal(tail(nth(0n, vals)), "i32") ? "i32" : "i64");
    return xaAirRtEmit1("rr_", rty, "l.rotr32", [head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("alloca"))) {
    return xaAirRtEmit1("al_", "ptr", "l.alloca", [head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("ptr+"))) {
    return xaAirRtEmit1("pa_", "ptr", "l.ptr.add", [head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("select"))) {
    return xaAirRtEmit1("sl_", tail(nth(1n, vals)), "l.select", [head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], st);
  } else if (al_equal(kind, sym("fma"))) {
    return xaAirRtEmit1("fm_", extra, "l.fma", [head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], st);
  } else if (al_equal(kind, sym("s-byte-at"))) {
    return xaAirRtSByteAt(extra, head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals)), st);
  } else if (al_equal(kind, sym("s-load-u64"))) {
    return xaAirRtSLoadU64(extra, head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals)), st);
  } else if (al_equal(kind, sym("load"))) {
    return xaAirRtEmit1("ld_", extra, "l.load", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("load-acq"))) {
    return xaAirRtEmit1Attrs("la_", extra, "l.load.acq", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals))], [["ord", "acq"]], st);
  } else if (al_equal(kind, sym("load-vol"))) {
    return xaAirRtEmit1("lv_", extra, "l.load.vol", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("xadd"))) {
    return xaAirRtEmit1Attrs("xa_", extra, "l.xadd", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], [["ord", "sc"]], st);
  } else if (al_equal(kind, sym("xchg"))) {
    return xaAirRtEmit1Attrs("xx_", extra, "l.xchg", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], [["ord", "sc"]], st);
  } else if (al_equal(kind, sym("loadx"))) {
    const mty = nth(0n, extra);
    const sc = nth(1n, extra);
    const disp = nth(2n, extra);
    return xaAirRtEmit1("lx_", mty, "l.loadx", [
      [sym("imm-type"), mty],
      head(nth(0n, vals)),
      head(nth(1n, vals)),
      [sym("imm-i"), sc],
      [sym("imm-i"), disp]
    ], st);
  } else if (al_equal(kind, sym("call-expr"))) {
    const fnm = extra;
    const h = xaSbGet(fnm, xaAirRtStSigs(st));
    const rets = ((h === null) ? null : tail(h));
    const rty = (
      pairp(rets)
        ? head(rets)
        : (() => { throw new Error(("xa-air-rt: void/unknown call in expr: " + fnm)); })()
    );
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit1("cr_", rty, "call", cons([sym("imm-sym"), fnm], ops), st);
  } else if (al_equal(kind, sym("call-clo-expr"))) {
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit1("cc_", "val", "call.clo", ops, st);
  } else if (al_equal(kind, sym("call-rt-expr"))) {
    const fnm = extra;
    const h = xaSbGet(fnm, xaAirRtStSigs(st));
    const rets = ((h === null) ? ["val"] : tail(h));
    const rty = (pairp(rets) ? head(rets) : "val");
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit1("rt_", rty, "call.rt", cons([sym("imm-sym"), fnm], ops), st);
  } else if (al_equal(kind, sym("call-ext-expr"))) {
    const csym = nth(0n, extra);
    const nfixed = nth(1n, extra);
    const rty = nth(2n, extra);
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit1("cx_", rty, "call.ext", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st);
  } else if (al_equal(kind, sym("call-ext-raw-expr"))) {
    const csym = nth(0n, extra);
    const nfixed = nth(1n, extra);
    const rty = nth(2n, extra);
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit1("cr_", rty, "call.ext.raw", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st);
  } else if (al_equal(kind, sym("sys-expr"))) {
    const ops = xaAirRtCollectOps(vals, null);
    if (al_truthy(xaAirRtTargetPalSysP(xaAirRtStTarget(st)))) {
      return xaAirRtEmit1("sy_", "i64", "call", cons([sym("imm-sym"), xaAirRtSysPalName(extra)], ops), st);
    } else {
      return xaAirRtEmit1("sy_", "i64", "l.sys", cons([sym("imm-sym"), extra], ops), st);
    }
  } else if (al_equal(kind, sym("vload"))) {
    return xaAirRtEmit1("vl_", extra, "v.load", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("vbin"))) {
    return xaAirRtEmit1("vb_", tail(nth(0n, vals)), extra, [head(nth(0n, vals)), head(nth(1n, vals))], st);
  } else if (al_equal(kind, sym("vfma"))) {
    return xaAirRtEmit1("vf_", tail(nth(2n, vals)), "v.fma", [head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], st);
  } else if (al_equal(kind, sym("vbcast"))) {
    return xaAirRtEmit1("vc_", extra, "v.broadcast", [[sym("imm-type"), extra], head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("vmask"))) {
    return xaAirRtEmit1("vm_", "i64", "v.movemask", [[sym("imm-type"), tail(nth(0n, vals))], head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("vred"))) {
    const vty = tail(nth(0n, vals));
    if ((!al_truthy(xaAirVVecTypeP(vty)))) {
      throw new Error("xa-air-rt: vred expects a (vec ELEM LANES) operand");
    } else if ((al_truthy(xaAirVFloatTypeP(nth(1n, vty))) &&
      (al_equal(extra, "and") || al_equal(extra, "or") || al_equal(extra, "xor")))) {
      throw new Error("xa-air-rt: vred and/or/xor needs integer lanes");
    } else {
      return xaAirRtEmit1("vr_", nth(1n, vty), "v.reduce", [[sym("imm-sym"), extra], [sym("imm-type"), vty], head(nth(0n, vals))], st);
    }
  } else if (al_equal(kind, sym("vwiden"))) {
    return xaAirRtEmit1("vw_", extra, "v.widen", [[sym("imm-type"), extra], head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("vget"))) {
    return xaAirRtEmit1("vg_", head(extra), "v.extract", [[sym("imm-type"), head(extra)], head(nth(0n, vals)), [sym("imm-i"), tail(extra)]], st);
  } else {
    throw new Error("xa-air-rt: unknown expr call kind");
  }
}

/** Strips type tags from evaluated (operand . type) pairs to produce a flat AIR argument operand list. */
export function xaAirRtCollectOps(vals: unknown, acc: unknown): unknown {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    return xaAirRtCollectOps(tail(vals), cons(head(head(vals)), acc));
  }
}

/** Emits the AIR instruction or block terminator for a statement form once all argument expressions are lowered. */
export function xaAirRtFinishStmtCall(kind: unknown, extra: unknown, vals: unknown, st: unknown): unknown {
  if (al_equal(kind, sym("s-byte-put"))) {
    return xaAirRtSBytePut(extra, head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals)), head(nth(3n, vals)), st);
  } else if (al_equal(kind, sym("store"))) {
    return xaAirRtEmit0("l.store", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], st);
  } else if (al_equal(kind, sym("store-rel"))) {
    return xaAirRtEmit0Attrs("l.store.rel", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], [["ord", "rel"]], st);
  } else if (al_equal(kind, sym("xadd-void"))) {
    return tail(xaAirRtEmit1Attrs("xa_", extra, "l.xadd", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], [["ord", "sc"]], st));
  } else if (al_equal(kind, sym("xchg-void"))) {
    return tail(xaAirRtEmit1Attrs("xx_", extra, "l.xchg", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], [["ord", "sc"]], st));
  } else if (al_equal(kind, sym("storex"))) {
    const mty = nth(0n, extra);
    const sc = nth(1n, extra);
    const disp = nth(2n, extra);
    return xaAirRtEmit0("l.storex", [
      [sym("imm-type"), mty],
      head(nth(0n, vals)),
      head(nth(1n, vals)),
      [sym("imm-i"), sc],
      [sym("imm-i"), disp],
      head(nth(2n, vals))
    ], st);
  } else if (al_equal(kind, sym("tc-store"))) {
    const sname = extra;
    const sty = xaAirRtTcSlotTy(sname);
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit0("l.tc.store", cons([sym("imm-type"), sty], cons([sym("imm-sym"), sname], ops)), st);
  } else if (al_equal(kind, sym("hp-set"))) {
    return xaAirRtEmit0("l.hp.set", [head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("hl-set"))) {
    return xaAirRtEmit0("l.hl.set", [head(nth(0n, vals))], st);
  } else if (al_equal(kind, sym("memcpy"))) {
    return xaAirRtEmit0("l.memcpy", xaAirRtCollectOps(vals, null), st);
  } else if (al_equal(kind, sym("memset"))) {
    return xaAirRtEmit0("l.memset", xaAirRtCollectOps(vals, null), st);
  } else if (al_equal(kind, sym("icache-flush"))) {
    return xaAirRtEmit0("l.icache.flush", xaAirRtCollectOps(vals, null), st);
  } else if (al_equal(kind, sym("let-mv"))) {
    const bs = nth(0n, extra);
    const aop = nth(1n, extra);
    const mty = nth(2n, extra);
    const attrs = nth(3n, extra);
    const ops0 = xaAirRtCollectOps(vals, null);
    const ops = ((mty === null) ? ops0 : cons([sym("imm-type"), mty], ops0));
    const mr = xaAirRtFreshMvDsts(bs, "mv_", st, null, null);
    const dsts = nth(0n, mr);
    const vars = nth(1n, mr);
    const st1 = xaAirRtPushInst(xaAirMkInst(dsts, aop, ops, null, null, attrs), nth(2n, mr));
    return xaAirRtBindListSlots(vars, st1);
  } else if (al_equal(kind, sym("let-mv-call"))) {
    const bs = nth(0n, extra);
    const fnm = nth(1n, extra);
    const ops = cons([sym("imm-sym"), fnm], xaAirRtCollectOps(vals, null));
    const mr = xaAirRtFreshMvDsts(bs, "mv_", st, null, null);
    const dsts = nth(0n, mr);
    const vars = nth(1n, mr);
    const st1 = xaAirRtPushInst(xaAirMkInst(dsts, "call", ops, null, null, null), nth(2n, mr));
    return xaAirRtBindListSlots(vars, st1);
  } else if (al_equal(kind, sym("let-mv-clo"))) {
    const bs = nth(0n, extra);
    const ops = xaAirRtCollectOps(vals, null);
    const mr = xaAirRtFreshMvDsts(bs, "mv_", st, null, null);
    const dsts = nth(0n, mr);
    const vars = nth(1n, mr);
    const st1 = xaAirRtPushInst(xaAirMkInst(dsts, "call.clo", ops, null, null, null), nth(2n, mr));
    return xaAirRtBindListSlots(vars, st1);
  } else if (al_equal(kind, sym("sys-void"))) {
    const ops = xaAirRtCollectOps(vals, null);
    if (al_truthy(xaAirRtTargetPalSysP(xaAirRtStTarget(st)))) {
      const pnm = xaAirRtSysPalName(extra);
      const h = xaSbGet(pnm, xaAirRtStSigs(st));
      const rets = ((h === null) ? null : tail(h));
      if (pairp(rets)) {
        return tail(xaAirRtEmit1("sv_", head(rets), "call", cons([sym("imm-sym"), pnm], ops), st));
      } else {
        return xaAirRtEmit0("call", cons([sym("imm-sym"), pnm], ops), st);
      }
    } else {
      return tail(xaAirRtEmit1("sv_", "i64", "l.sys", cons([sym("imm-sym"), extra], ops), st));
    }
  } else if (al_equal(kind, sym("call-ext-void"))) {
    const csym = nth(0n, extra);
    const nfixed = nth(1n, extra);
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit0("call.ext", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st);
  } else if (al_equal(kind, sym("call-ext-raw-void"))) {
    const csym = nth(0n, extra);
    const nfixed = nth(1n, extra);
    const ops = xaAirRtCollectOps(vals, null);
    return xaAirRtEmit0("call.ext.raw", cons([sym("imm-sym"), csym], cons([sym("imm-i"), nfixed], ops)), st);
  } else if (al_equal(kind, sym("call-void"))) {
    const fnm = extra;
    const h = xaSbGet(fnm, xaAirRtStSigs(st));
    const rets = ((h === null) ? null : tail(h));
    const ops = xaAirRtCollectOps(vals, null);
    if (al_truthy(xaAirRtNogcExtP(fnm))) {
      return xaAirRtEmit0Attrs("call.rt", cons([sym("imm-sym"), fnm], ops), [["nogc", true], ["eff", 3n]], st);
    } else if (pairp(rets)) {
      return tail(xaAirRtEmit1("cv_", head(rets), "call", cons([sym("imm-sym"), fnm], ops), st));
    } else {
      return xaAirRtEmit0("call", cons([sym("imm-sym"), fnm], ops), st);
    }
  } else if (al_equal(kind, sym("call-clo-void"))) {
    const ops = xaAirRtCollectOps(vals, null);
    return tail(xaAirRtEmit1("cv_", "val", "call.clo", ops, st));
  } else if (al_equal(kind, sym("ret"))) {
    return xaAirRtCloseBlk(xaAirMkTerm("ret", xaAirRtCollectOps(vals, null), null, null), st);
  } else if (al_equal(kind, sym("tailcall"))) {
    const ops = xaAirRtCollectOps(vals, null);
    if (al_truthy(xaAirRtNogcExtP(extra))) {
      return xaAirRtCloseBlk(xaAirMkTerm("tailcall.rt", cons([sym("imm-sym"), extra], ops), null, [["nogc", true], ["eff", 3n]]), st);
    } else {
      return xaAirRtCloseBlk(xaAirMkTerm("tailcall", cons([sym("imm-sym"), extra], ops), null, null), st);
    }
  } else if (al_equal(kind, sym("tailcall-clo"))) {
    return xaAirRtCloseBlk(xaAirMkTerm("tailcall.clo", xaAirRtCollectOps(vals, null), null, null), st);
  } else if (al_equal(kind, sym("vstore"))) {
    return xaAirRtEmit0("v.store", [[sym("imm-type"), extra], head(nth(0n, vals)), head(nth(1n, vals)), head(nth(2n, vals))], st);
  } else {
    throw new Error("xa-air-rt: unknown stmt call kind");
  }
}

/** Tail-recursive CPS trampoline dispatching statement, expression, value-continuation, and unit-continuation steps. */
export function xaAirRtStep(task: unknown, kstk: unknown, st: unknown): unknown {
  const tag = head(task);
  if (al_eq(tag, sym("unit"))) {
    return xaAirRtApplyKUnit(kstk, st);
  } else if (al_eq(tag, sym("val"))) {
    return xaAirRtApplyKVal(nth(1n, task), kstk, st);
  } else if (al_eq(tag, sym("expr"))) {
    return xaAirRtStepExpr(nth(1n, task), kstk, st);
  } else if (al_eq(tag, sym("stmt"))) {
    if ((!al_truthy(xaAirRtStOpenP(st)))) {
      return xaAirRtApplyKUnit(kstk, st);
    } else {
      return xaAirRtStepStmt(nth(1n, task), kstk, st);
    }
  } else {
    throw new Error("xa-air-rt: invalid CPS task");
  }
}

/** Resumes unit-returning continuations for sequencing, lexical scope exit, statement if-joins, and while exits. */
export function xaAirRtApplyKUnit(kstk: unknown, st: unknown): unknown {
  if ((kstk === null)) {
    return st;
  } else {
    const k = head(kstk);
    const krem = tail(kstk);
    const kt = head(k);
    if (al_eq(kt, sym("k-seq"))) {
      const stmts = nth(1n, k);
      if (((stmts === null) || (!al_truthy(xaAirRtStOpenP(st))))) {
        return xaAirRtApplyKUnit(krem, st);
      } else {
        return xaAirRtStep([sym("stmt"), head(stmts)], cons([sym("k-seq"), tail(stmts)], krem), st);
      }
    } else if (al_eq(kt, sym("k-let-end"))) {
      const savedEnv = nth(1n, k);
      const savedAsids = nth(2n, k);
      return xaAirRtApplyKUnit(krem, xaAirRtStSetVars(st, xaAirRtStSid(st), savedEnv, xaAirRtStStys(st), xaAirRtStSvals(st), savedAsids));
    } else if (al_eq(kt, sym("k-if-then"))) {
      const elseS = nth(1n, k);
      const hasElse = nth(2n, k);
      const preSids = nth(3n, k);
      const preVals = nth(4n, k);
      const elseB = nth(6n, k);
      const thenOpen = xaAirRtStOpenP(st);
      const thenEndB = xaAirRtStBname(st);
      const thenEndVals = xaAirRtStSvals(st);
      if ((!al_truthy(hasElse))) {
        if ((!al_truthy(thenOpen))) {
          const st1 = xaAirRtStSetSvals(st, preVals);
          return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(elseB, null, null, st1));
        } else {
          const jr = xaAirRtFreshBlk("ifj_", st);
          const joinB = head(jr);
          const st1 = tail(jr);
          const diffSids = xaAirRtDiffSidsLoop(preSids, preVals, thenEndVals, null);
          const thenArgs = xaAirRtSidsOps(diffSids, thenEndVals, null);
          const falseArgs = xaAirRtSidsOps(diffSids, preVals, null);
          const st2 = xaAirRtCloseWithJump(joinB, thenArgs, st1);
          const st3 = xaAirRtOpenBlk(elseB, null, null, st2);
          const st4 = xaAirRtCloseWithJump(joinB, falseArgs, st3);
          const jpr = xaAirRtMkBlkParams(diffSids, "jp_", xaAirRtStStys(st4), st4, null, preVals);
          return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, nth(0n, jpr), null, xaAirRtStSetSvals(nth(2n, jpr), nth(1n, jpr))));
        }
      } else {
        const st0 = (al_truthy(thenOpen) ? xaAirRtCloseWithJump("__pending__", null, st) : st);
        const st1 = xaAirRtOpenBlk(elseB, null, null, xaAirRtStSetSvals(st0, preVals));
        return xaAirRtStep([sym("stmt"), elseS], cons([sym("k-if-else"), preSids, preVals, thenOpen, thenEndB, thenEndVals], krem), st1);
      }
    } else if (al_eq(kt, sym("k-if-else"))) {
      const preSids = nth(1n, k);
      const preVals = nth(2n, k);
      const thenOpen = nth(3n, k);
      const thenEndB = nth(4n, k);
      const thenEndVals = nth(5n, k);
      const elseOpen = xaAirRtStOpenP(st);
      const elseEndB = xaAirRtStBname(st);
      const elseEndVals = xaAirRtStSvals(st);
      if (((!al_truthy(thenOpen)) && (!al_truthy(elseOpen)))) {
        return xaAirRtApplyKUnit(krem, st);
      } else if ((al_truthy(thenOpen) && (!al_truthy(elseOpen)))) {
        const jr = xaAirRtFreshBlk("ifj_", st);
        const joinB = head(jr);
        const st1 = tail(jr);
        const nfblks = xaAirRtPatchLastJump(xaAirRtStFblks(st1), thenEndB, joinB, null);
        const st2 = xaAirRtStSetBlk(st1, null, null, null, null, null, nfblks);
        const st3 = xaAirRtStSetSvals(st2, thenEndVals);
        return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, null, null, st3));
      } else if (((!al_truthy(thenOpen)) && al_truthy(elseOpen))) {
        const jr = xaAirRtFreshBlk("ifj_", st);
        const joinB = head(jr);
        const st1 = tail(jr);
        const st2 = xaAirRtCloseWithJump(joinB, null, st1);
        const st3 = xaAirRtStSetSvals(st2, elseEndVals);
        return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, null, null, st3));
      } else {
        const jr = xaAirRtFreshBlk("ifj_", st);
        const joinB = head(jr);
        const st1 = tail(jr);
        const diffSids = xaAirRtDiffSidsLoop(preSids, thenEndVals, elseEndVals, null);
        const thenArgs = xaAirRtSidsOps(diffSids, thenEndVals, null);
        const elseArgs = xaAirRtSidsOps(diffSids, elseEndVals, null);
        const st2 = xaAirRtCloseWithJump(joinB, elseArgs, st1);
        const nfblks = xaAirRtPatchLastJump(xaAirRtStFblks(st2), thenEndB, joinB, thenArgs);
        const st3 = xaAirRtStSetBlk(st2, null, null, null, null, null, nfblks);
        const jpr = xaAirRtMkBlkParams(diffSids, "jp_", xaAirRtStStys(st3), st3, null, thenEndVals);
        return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(joinB, nth(0n, jpr), null, xaAirRtStSetSvals(nth(2n, jpr), nth(1n, jpr))));
      }
    } else if (al_eq(kt, sym("k-cond-next"))) {
      const midB = nth(1n, k);
      const restE = nth(2n, k);
      const tb = nth(3n, k);
      const targs = nth(4n, k);
      const fb = nth(5n, k);
      const fargs = nth(6n, k);
      return xaAirRtStepCond(restE, tb, targs, fb, fargs, krem, xaAirRtOpenBlk(midB, null, null, st));
    } else if (al_eq(kt, sym("k-if-enter"))) {
      const thenS = nth(1n, k);
      const elseS = nth(2n, k);
      const hasElse = nth(3n, k);
      const preSids = nth(4n, k);
      const preVals = nth(5n, k);
      const thenB = nth(6n, k);
      const elseB = nth(7n, k);
      return xaAirRtStep([sym("stmt"), thenS], cons([sym("k-if-then"), elseS, hasElse, preSids, preVals, thenB, elseB], krem), xaAirRtOpenBlk(thenB, null, null, st));
    } else if (al_eq(kt, sym("k-if-expr-enter"))) {
      const thenE = nth(1n, k);
      const elseE = nth(2n, k);
      const preSids = nth(3n, k);
      const preVals = nth(4n, k);
      const thenB = nth(5n, k);
      const elseB = nth(6n, k);
      return xaAirRtStep([sym("expr"), thenE], cons([sym("k-if-expr-then"), elseE, elseB, preSids, preVals], krem), xaAirRtOpenBlk(thenB, null, null, st));
    } else if (al_eq(kt, sym("k-while-enter"))) {
      const hdrB = nth(1n, k);
      const bodyB = nth(2n, k);
      const afterB = nth(3n, k);
      const mutSids = nth(4n, k);
      const afterParams = nth(5n, k);
      const afterSvals = nth(6n, k);
      const savedLoops = nth(7n, k);
      const body = nth(8n, k);
      const hasBrk = nth(9n, k);
      const loopRec = [hdrB, afterB, mutSids];
      const st2 = xaAirRtOpenBlk(bodyB, null, null, xaAirRtStSetLoops(st, cons(loopRec, savedLoops)));
      return xaAirRtStep([sym("stmt"), cons(sym("progn"), body)], cons(
        [sym("k-while-body-end"), hdrB, afterB, mutSids, afterParams, afterSvals, savedLoops, hasBrk],
        krem
      ), st2);
    } else if (al_eq(kt, sym("k-while-body-end"))) {
      const hdrB = nth(1n, k);
      const afterB = nth(2n, k);
      const mutSids = nth(3n, k);
      const afterParams = nth(4n, k);
      const afterSvals = nth(5n, k);
      const savedLoops = nth(6n, k);
      const hasBrk = nth(7n, k);
      const st0 = xaAirRtStSetLoops(st, savedLoops);
      const st1 = (
        al_truthy(xaAirRtStOpenP(st0))
          ? xaAirRtCloseWithJump(hdrB, xaAirRtSidsOps(mutSids, xaAirRtStSvals(st0), null), st0)
          : st0
      );
      if (al_truthy(hasBrk)) {
        return xaAirRtApplyKUnit(krem, xaAirRtOpenBlk(afterB, afterParams, null, xaAirRtStSetSvals(st1, afterSvals)));
      } else {
        return xaAirRtApplyKUnit(krem, st1);
      }
    } else {
      throw new Error("xa-air-rt: unexpected unit kont");
    }
  }
}

/** Resumes value-receiving continuations for argument evaluation, n-ary folds, short-circuit logic, set!, let, if, and while. */
export function xaAirRtApplyKVal(valPair: unknown, kstk: unknown, st: unknown): unknown {
  const k = head(kstk);
  const krem = tail(kstk);
  const kt = head(k);
  const op = head(valPair);
  const ty = tail(valPair);
  if (al_eq(kt, sym("k-args"))) {
    const fnKind = nth(1n, k);
    const extra = nth(2n, k);
    const remExprs = nth(3n, k);
    const accPairs = cons(valPair, nth(4n, k));
    const isStmt = nth(5n, k);
    if (pairp(remExprs)) {
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-args"), fnKind, extra, tail(remExprs), accPairs, isStmt], krem), st);
    } else {
      const vals = reverse(accPairs);
      if (al_truthy(isStmt)) {
        return xaAirRtApplyKUnit(krem, xaAirRtFinishStmtCall(fnKind, extra, vals, st));
      } else {
        const res = xaAirRtFinishExprCall(fnKind, extra, vals, st);
        return xaAirRtApplyKVal(head(res), krem, tail(res));
      }
    }
  } else if (al_eq(kt, sym("k-fold"))) {
    const airOp = nth(1n, k);
    const outTy = nth(2n, k);
    const remExprs = nth(3n, k);
    const prevPair = nth(4n, k);
    const res = (
      (prevPair === null)
        ? cons(valPair, st)
        : xaAirRtEmit1("fl_", outTy, airOp, [head(prevPair), op], st)
    );
    if (pairp(remExprs)) {
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-fold"), airOp, outTy, tail(remExprs), head(res)], krem), tail(res));
    } else {
      return xaAirRtApplyKVal(head(res), krem, tail(res));
    }
  } else if (al_eq(kt, sym("k-and-first"))) {
    const remExprs = nth(1n, k);
    if ((remExprs === null)) {
      return xaAirRtApplyKVal(valPair, krem, st);
    } else if (al_equal(ty, "b1")) {
      const brt = xaAirRtFreshBlk("andt_", st);
      const tb = head(brt);
      const brj = xaAirRtFreshBlk("andj_", tail(brt));
      const jb = head(brj);
      const __th_1 = brj;
      const __th_2 = tail(__th_1);
      const __th_3 = xaAirRtCloseBlk(xaAirMkTerm("br", [op, [sym("blk-ref"), tb, null], [sym("blk-ref"), jb, [op]]], null, null), __th_2);
      const __th_4 = xaAirRtOpenBlk(tb, null, null, __th_3);
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-logic-rest"), sym("and"), tail(remExprs), jb], krem), __th_4);
    } else {
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-fold"), "l.and", ty, tail(remExprs), valPair], krem), st);
    }
  } else if (al_eq(kt, sym("k-or-first"))) {
    const remExprs = nth(1n, k);
    if ((remExprs === null)) {
      return xaAirRtApplyKVal(valPair, krem, st);
    } else if (al_equal(ty, "b1")) {
      const brf = xaAirRtFreshBlk("orf_", st);
      const fb = head(brf);
      const brj = xaAirRtFreshBlk("orj_", tail(brf));
      const jb = head(brj);
      const __th_1 = brj;
      const __th_2 = tail(__th_1);
      const __th_3 = xaAirRtCloseBlk(xaAirMkTerm("br", [op, [sym("blk-ref"), jb, [op]], [sym("blk-ref"), fb, null]], null, null), __th_2);
      const __th_4 = xaAirRtOpenBlk(fb, null, null, __th_3);
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-logic-rest"), sym("or"), tail(remExprs), jb], krem), __th_4);
    } else {
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-fold"), "l.or", ty, tail(remExprs), valPair], krem), st);
    }
  } else if (al_eq(kt, sym("k-logic-rest"))) {
    const lkind = nth(1n, k);
    const remExprs = nth(2n, k);
    const jb = nth(3n, k);
    if ((remExprs === null)) {
      const vr = xaAirRtFreshVal("lg_", st);
      const vn = head(vr);
      const __th_1 = xaAirRtCloseWithJump(jb, [op], tail(vr));
      const __th_2 = xaAirRtOpenBlk(jb, [[vn, "b1", null]], null, __th_1);
      return xaAirRtApplyKVal(cons([sym("var"), vn], "b1"), krem, __th_2);
    } else {
      const brn = xaAirRtFreshBlk("lgn_", st);
      const nb = head(brn);
      const st1 = tail(brn);
      const tref = (al_eq(lkind, sym("and")) ? [sym("blk-ref"), nb, null] : [sym("blk-ref"), jb, [op]]);
      const fref = (al_eq(lkind, sym("and")) ? [sym("blk-ref"), jb, [op]] : [sym("blk-ref"), nb, null]);
      const __th_1 = st1;
      const __th_2 = xaAirRtCloseBlk(xaAirMkTerm("br", [op, tref, fref], null, null), __th_1);
      const __th_3 = xaAirRtOpenBlk(nb, null, null, __th_2);
      return xaAirRtStep([sym("expr"), head(remExprs)], cons([sym("k-logic-rest"), lkind, tail(remExprs), jb], krem), __th_3);
    }
  } else if (al_eq(kt, sym("k-set"))) {
    const nm = nth(1n, k);
    const h = xaSbGet(nm, xaAirRtStEnv(st));
    const sid = ((h === null) ? (() => { throw new Error(("xa-air-rt: set! unbound " + nm)); })() : tail(h));
    const st1 = xaAirRtStSetSvals(st, xaSbPut(sid, op, xaAirRtStSvals(st)));
    return xaAirRtApplyKUnit(krem, st1);
  } else if (al_eq(kt, sym("k-let-step"))) {
    const isSeq = nth(1n, k);
    const remBs = nth(2n, k);
    const doneBs = cons([nth(7n, k), nth(8n, k), op], nth(3n, k));
    const body = nth(4n, k);
    const savedEnv = nth(5n, k);
    const savedAsids = nth(6n, k);
    const st1 = (al_truthy(isSeq) ? xaAirRtBindSlot(nth(7n, k), nth(8n, k), op, st) : st);
    if (pairp(remBs)) {
      const nb = head(remBs);
      const nnm = xaAirIdentStr(nth(0n, nb));
      const nty = xaAirRtParseTy(nth(1n, nb));
      return xaAirRtStep([sym("expr"), nth(2n, nb)], cons([sym("k-let-step"), isSeq, tail(remBs), doneBs, body, savedEnv, savedAsids, nnm, nty], krem), st1);
    } else {
      const st2 = (al_truthy(isSeq) ? st1 : xaAirRtBindListSlots(reverse(doneBs), st1));
      return xaAirRtStep([sym("stmt"), cons(sym("progn"), body)], cons([sym("k-let-end"), savedEnv, savedAsids], krem), st2);
    }
  } else if (al_eq(kt, sym("k-br-cond"))) {
    const tb = nth(1n, k);
    const targs = nth(2n, k);
    const fb = nth(3n, k);
    const fargs = nth(4n, k);
    return xaAirRtApplyKUnit(krem, xaAirRtCloseBlk(xaAirMkTerm("br", [op, [sym("blk-ref"), tb, targs], [sym("blk-ref"), fb, fargs]], null, null), st));
  } else if (al_eq(kt, sym("k-if-expr-then"))) {
    const elseE = nth(1n, k);
    const elseB = nth(2n, k);
    const preSids = nth(3n, k);
    const preVals = nth(4n, k);
    const thenEndB = xaAirRtStBname(st);
    const thenEndVals = xaAirRtStSvals(st);
    const st0 = xaAirRtCloseWithJump("__pending__", null, st);
    const st1 = xaAirRtOpenBlk(elseB, null, null, xaAirRtStSetSvals(st0, preVals));
    return xaAirRtStep([sym("expr"), elseE], cons([sym("k-if-expr-else"), preSids, preVals, thenEndB, thenEndVals, valPair], krem), st1);
  } else if (al_eq(kt, sym("k-if-expr-else"))) {
    const preSids = nth(1n, k);
    const preVals = nth(2n, k);
    const thenEndB = nth(3n, k);
    const thenEndVals = nth(4n, k);
    const thenPair = nth(5n, k);
    const thenOp = head(thenPair);
    const rty = tail(thenPair);
    const jr = xaAirRtFreshBlk("iej_", st);
    const joinB = head(jr);
    const st1 = tail(jr);
    const diffSids = xaAirRtDiffSidsLoop(preSids, thenEndVals, xaAirRtStSvals(st1), null);
    const thenArgs = cons(thenOp, xaAirRtSidsOps(diffSids, thenEndVals, null));
    const elseArgs = cons(op, xaAirRtSidsOps(diffSids, xaAirRtStSvals(st1), null));
    const st2 = xaAirRtCloseWithJump(joinB, elseArgs, st1);
    const nfblks = xaAirRtPatchLastJump(xaAirRtStFblks(st2), thenEndB, joinB, thenArgs);
    const st3 = xaAirRtStSetBlk(st2, null, null, null, null, null, nfblks);
    const vr = xaAirRtFreshVal("ie_", st3);
    const rvn = head(vr);
    const jpr = xaAirRtMkBlkParams(diffSids, "jep_", xaAirRtStStys(tail(vr)), tail(vr), null, thenEndVals);
    const jparams = cons([rvn, rty, null], nth(0n, jpr));
    const st4 = xaAirRtOpenBlk(joinB, jparams, null, xaAirRtStSetSvals(nth(2n, jpr), nth(1n, jpr)));
    return xaAirRtApplyKVal(cons([sym("var"), rvn], rty), krem, st4);
  } else {
    throw new Error("xa-air-rt: unexpected val kont");
  }
}

/** Commits a batch of evaluated (name ty operand) bindings into the lexical environment (parallel let / let-mv). */
export function xaAirRtBindListSlots(items: unknown, st: unknown): unknown {
  if ((items === null)) {
    return st;
  } else {
    const it = head(items);
    return xaAirRtBindListSlots(tail(items), xaAirRtBindSlot(nth(0n, it), nth(1n, it), nth(2n, it), st));
  }
}

/** Evaluates an argument expression list left-to-right in CPS before finalizing a statement or expression call. */
export function xaAirRtEvalArgs(kind: unknown, extra: unknown, exprs: unknown, isStmt: unknown, kstk: unknown, st: unknown): unknown {
  if ((exprs === null)) {
    if (al_truthy(isStmt)) {
      return xaAirRtApplyKUnit(kstk, xaAirRtFinishStmtCall(kind, extra, null, st));
    } else {
      const res = xaAirRtFinishExprCall(kind, extra, null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    }
  } else {
    return xaAirRtStep([sym("expr"), head(exprs)], cons([sym("k-args"), kind, extra, tail(exprs), null, isStmt], kstk), st);
  }
}

/** Lowers one value-producing Alien-S v2 expression (literals, vars, TC/heap regs, ALU, loads, calls, if-expr) via CPS. */
export function xaAirRtStepExpr(form: unknown, kstk: unknown, st: unknown): unknown {
  if (f64p(form)) {
    return xaAirRtApplyKVal(cons([sym("imm-f"), f64ToStr(form)], "f64"), kstk, st);
  } else if (numberp(form)) {
    return xaAirRtApplyKVal(cons([sym("imm-i"), form], "i64"), kstk, st);
  } else if (symbolp(form)) {
    const nm = symbolToString(form);
    const res = xaAirRtEvalVar(nm, st);
    return xaAirRtApplyKVal(res, kstk, st);
  } else if (stringp(form)) {
    const res = xaAirRtEmit1("cs_", "val", "h.const", [[sym("imm-str"), form]], st);
    return xaAirRtApplyKVal(head(res), kstk, tail(res));
  } else if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
    throw new Error("xa-air-rt: invalid expr");
  } else {
    const hd = xaAirRtKwStr(head(form));
    if (al_equal(hd, "nil")) {
      const res = xaAirRtEmit1("cn_", "val", "h.const", [[sym("imm-nil")]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "true")) {
      const res = xaAirRtEmit1("ct_", "val", "h.const", [[sym("imm-t")]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "f")) {
      const fr = xaAirParseOperandF(nth(1n, form));
      if (al_truthy(xaAirErrP(fr))) {
        throw new Error(tail(fr));
      } else {
        return xaAirRtApplyKVal(cons(tail(fr), "f64"), kstk, st);
      }
    } else if (al_equal(hd, "arch-id")) {
      const aid = (al_truthy(xaAirRtInListP("aarch64", xaAirRtTargetChain(xaAirRtStTarget(st)))) ? 1n : 0n);
      return xaAirRtApplyKVal(cons([sym("imm-i"), aid], "i64"), kstk, st);
    } else if (al_equal(hd, "alloca")) {
      const sz = nth(1n, form);
      if ((numberp(sz) && (!f64p(sz)))) {
        return xaAirRtEvalArgs(sym("alloca"), null, [sz], null, kstk, st);
      } else {
        throw new Error("xa-air-rt: alloca size must be integer constant");
      }
    } else if (al_equal(hd, "sym")) {
      const sn = xaAirRtLblStr(nth(1n, form));
      const res = xaAirRtEmit1("cs_", "val", "h.const", [[sym("imm-sym"), sn]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "data")) {
      const dn = xaAirRtLblStr(nth(1n, form));
      const res = xaAirRtEmit1("cd_", "val", "h.const", [[sym("imm-data"), dn]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "hp-get")) {
      const res = xaAirRtEmit1("hp_", "i64", "l.hp.get", null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "hl-get")) {
      const res = xaAirRtEmit1("hl_", "i64", "l.hl.get", null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "fp-get")) {
      const res = xaAirRtEmit1("fp_", "i64", "l.fp.get", null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "cycles")) {
      const res = xaAirRtEmit1("cy_", "i64", "l.cycles", null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "clo-self")) {
      const res = xaAirRtEmit1("cs_", "val", "l.clo.self", null, st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "sym-addr")) {
      const lbl = xaAirRtLblStr(nth(1n, form));
      const res = xaAirRtEmit1("sa_", "i64", "l.sym.addr", [[sym("imm-sym"), lbl]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "tc-load")) {
      const sname = xaAirRtKwStr(nth(1n, form));
      const sty = xaAirRtTcSlotTy(sname);
      const res = xaAirRtEmit1("tc_", sty, "l.tc.load", [[sym("imm-type"), sty], [sym("imm-sym"), sname]], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if ((al_equal(hd, "val->i64") ||
      al_equal(hd, "i64->val") ||
      al_equal(hd, "ptr->i64") ||
      al_equal(hd, "i64->ptr") ||
      al_equal(hd, "fix-word") ||
      al_equal(hd, "neg") ||
      al_equal(hd, "not") ||
      al_equal(hd, "fsqrt") ||
      al_equal(hd, "i64->f64") ||
      al_equal(hd, "f64->i64") ||
      al_equal(hd, "f32->f64") ||
      al_equal(hd, "f64->f32") ||
      al_equal(hd, "popcnt") ||
      al_equal(hd, "clz") ||
      al_equal(hd, "ctz") ||
      al_equal(hd, "bswap32") ||
      al_equal(hd, "bswap64"))) {
      return xaAirRtEvalArgs(sym("unop"), hd, [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "f64->bits")) {
      return xaAirRtEvalArgs(sym("ty-unop"), cons("l.bitcast", "i64"), [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "bits->f64")) {
      return xaAirRtEvalArgs(sym("ty-unop"), cons("l.bitcast", "f64"), [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "f32->bits")) {
      return xaAirRtEvalArgs(sym("ty-unop"), cons("l.bitcast", "i32"), [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "bits->f32")) {
      return xaAirRtEvalArgs(sym("ty-unop"), cons("l.bitcast", "f32"), [nth(1n, form)], null, kstk, st);
    } else if ((al_equal(hd, "zext") || al_equal(hd, "sext") || al_equal(hd, "trunc"))) {
      const mty = xaAirRtParseTy(nth(1n, form));
      const aop = ("l." + hd);
      return xaAirRtEvalArgs(sym("ty-unop"), cons(aop, mty), [nth(2n, form)], null, kstk, st);
    } else if ((al_equal(hd, "-") && al_equal(xaListLen(form), 2n))) {
      return xaAirRtEvalArgs(sym("unop"), "neg", [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "and")) {
      if ((tail(form) === null)) {
        const res = xaAirRtEmit1("tr_", "b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], st);
        return xaAirRtApplyKVal(head(res), kstk, tail(res));
      } else {
        return xaAirRtStep([sym("expr"), nth(1n, form)], cons([sym("k-and-first"), tail(tail(form))], kstk), st);
      }
    } else if (al_equal(hd, "or")) {
      if ((tail(form) === null)) {
        const res = xaAirRtEmit1("fl_", "b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 1n]], st);
        return xaAirRtApplyKVal(head(res), kstk, tail(res));
      } else {
        return xaAirRtStep([sym("expr"), nth(1n, form)], cons([sym("k-or-first"), tail(tail(form))], kstk), st);
      }
    } else if ((!(xaAirRtBinAluOp(hd) === null))) {
      const aop = xaAirRtBinAluOp(hd);
      if ((xaListLen(form) > 3n)) {
        return xaAirRtStep([sym("expr"), nth(1n, form)], cons([sym("k-fold"), aop, "i64", tail(tail(form)), null], kstk), st);
      } else {
        return xaAirRtEvalArgs(sym("binop"), [aop, "i64"], [nth(1n, form), nth(2n, form)], null, kstk, st);
      }
    } else if ((!(xaAirRtFbinOp(hd) === null))) {
      const fpair = xaAirRtFbinOp(hd);
      if ((xaListLen(form) > 3n)) {
        return xaAirRtStep([sym("expr"), nth(1n, form)], cons([sym("k-fold"), nth(0n, fpair), nth(1n, fpair), tail(tail(form)), null], kstk), st);
      } else {
        return xaAirRtEvalArgs(sym("binop"), fpair, [nth(1n, form), nth(2n, form)], null, kstk, st);
      }
    } else if ((!(xaAirRtCmpOp(hd) === null))) {
      return xaAirRtEvalArgs(sym("binop"), [xaAirRtCmpOp(hd), "b1"], [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if ((!(xaAirRtFcmpOp(hd) === null))) {
      return xaAirRtEvalArgs(sym("fcmp"), xaAirRtFcmpOp(hd), [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "rotr32")) {
      return xaAirRtEvalArgs(sym("rotr32"), null, [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "mulh")) {
      return xaAirRtEvalArgs(sym("binop"), ["l.mulh", "i64"], [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "umulh")) {
      return xaAirRtEvalArgs(sym("binop"), ["l.umulh", "i64"], [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "ptr+")) {
      return xaAirRtEvalArgs(sym("ptr+"), null, [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "select")) {
      if ((al_equal(xaListLen(form), 4n) &&
        al_truthy(xaAirRtB1ExprP(nth(1n, form))) &&
        al_truthy(xaAirRtIntLitP(nth(2n, form))) &&
        al_truthy(xaAirRtIntLitP(nth(3n, form))) &&
        (nth(2n, form) === 1n) &&
        (nth(3n, form) === 0n))) {
        return xaAirRtEvalArgs(sym("ty-unop"), cons("l.zext", "i64"), [nth(1n, form)], null, kstk, st);
      } else {
        return xaAirRtEvalArgs(sym("select"), null, [nth(1n, form), nth(2n, form), nth(3n, form)], null, kstk, st);
      }
    } else if (al_equal(hd, "fma")) {
      return xaAirRtEvalArgs(sym("fma"), "f64", [nth(1n, form), nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "f32-fma")) {
      return xaAirRtEvalArgs(sym("fma"), "f32", [nth(1n, form), nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "if")) {
      const ce = nth(1n, form);
      const te = nth(2n, form);
      const ee = nth(3n, form);
      if ((al_truthy(xaAirRtIntLitP(te)) &&
        al_truthy(xaAirRtIntLitP(ee)) &&
        (te === 1n) &&
        (ee === 0n) &&
        pairp(ce) &&
        al_truthy(xaAirProperListP(ce)) &&
        ((!(xaAirRtCmpOp(xaAirRtKwStr(head(ce))) === null)) ||
          (!(xaAirRtFcmpOp(xaAirRtKwStr(head(ce))) === null))))) {
        return xaAirRtEvalArgs(sym("ty-unop"), cons("l.zext", "i64"), [ce], null, kstk, st);
      } else {
        const preSids = xaAirRtStAsids(st);
        const preVals = xaAirRtStSvals(st);
        const brt = xaAirRtFreshBlk("iet_", st);
        const thenB = head(brt);
        const bre = xaAirRtFreshBlk("iee_", tail(brt));
        const elseB = head(bre);
        return xaAirRtStepCond(ce, thenB, null, elseB, null, cons([sym("k-if-expr-enter"), te, ee, preSids, preVals, thenB, elseB], kstk), tail(bre));
      }
    } else if (al_equal(hd, "xa-s-byte-at")) {
      return xaAirRtEvalArgs(sym("s-byte-at"), xaAirRtKwStr(nth(1n, form)), tail(tail(form)), null, kstk, st);
    } else if (al_equal(hd, "xa-s-load-u64")) {
      return xaAirRtEvalArgs(sym("s-load-u64"), xaAirRtKwStr(nth(1n, form)), tail(tail(form)), null, kstk, st);
    } else if (al_equal(hd, "load")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      const fm = xaAirRtFoldMem(mty, nth(2n, form), nth(3n, form));
      if (al_eq(head(fm), sym("loadx"))) {
        return xaAirRtEvalArgs(sym("loadx"), [mty, nth(3n, fm), nth(4n, fm)], [nth(1n, fm), nth(2n, fm)], null, kstk, st);
      } else {
        return xaAirRtEvalArgs(sym("load"), mty, [nth(1n, fm), nth(2n, fm)], null, kstk, st);
      }
    } else if (al_equal(hd, "load-acq")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("load-acq"), mty, [nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "load-vol")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("load-vol"), mty, [nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "xadd")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("xadd"), mty, [nth(2n, form), nth(3n, form), nth(4n, form)], null, kstk, st);
    } else if (al_equal(hd, "xchg")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("xchg"), mty, [nth(2n, form), nth(3n, form), nth(4n, form)], null, kstk, st);
    } else if (al_equal(hd, "loadx")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      const sc = nth(4n, form);
      const disp = nth(5n, form);
      return xaAirRtEvalArgs(sym("loadx"), [mty, sc, disp], [nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "call")) {
      return xaAirRtEvalArgs(sym("call-expr"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), null, kstk, st);
    } else if (al_equal(hd, "call-clo")) {
      return xaAirRtEvalArgs(sym("call-clo-expr"), null, tail(form), null, kstk, st);
    } else if (al_equal(hd, "call-rt")) {
      return xaAirRtEvalArgs(sym("call-rt-expr"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), null, kstk, st);
    } else if (al_equal(hd, "call-ext")) {
      return xaAirRtEvalArgs(sym("call-ext-expr"), [xaAirRtLblStr(nth(1n, form)), nth(2n, form), "i64"], tail(tail(tail(form))), null, kstk, st);
    } else if (al_equal(hd, "call-ext-raw")) {
      return xaAirRtEvalArgs(sym("call-ext-raw-expr"), [xaAirRtLblStr(nth(1n, form)), nth(2n, form), "i64"], tail(tail(tail(form))), null, kstk, st);
    } else if (al_equal(hd, "call-ext-ty")) {
      return xaAirRtEvalArgs(sym("call-ext-expr"), [xaAirRtLblStr(nth(2n, form)), nth(3n, form), xaAirRtParseTy(nth(1n, form))], tail(tail(tail(tail(form)))), null, kstk, st);
    } else if (al_equal(hd, "call-ext-raw-ty")) {
      return xaAirRtEvalArgs(sym("call-ext-raw-expr"), [xaAirRtLblStr(nth(2n, form)), nth(3n, form), xaAirRtParseTy(nth(1n, form))], tail(tail(tail(tail(form)))), null, kstk, st);
    } else if (al_equal(hd, "sys")) {
      return xaAirRtEvalArgs(sym("sys-expr"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), null, kstk, st);
    } else if (al_equal(hd, "vload")) {
      return xaAirRtEvalArgs(sym("vload"), xaAirRtParseTy(nth(1n, form)), [nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if ((al_equal(hd, "vadd") || al_equal(hd, "vmul") || al_equal(hd, "veq") || al_equal(hd, "vor"))) {
      return xaAirRtEvalArgs(sym("vbin"), (al_equal(hd, "vadd") ? "v.add" : (al_equal(hd, "vmul") ? "v.mul" : (al_equal(hd, "vor") ? "v.or" : "v.cmpeq"))), [nth(1n, form), nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "vfma")) {
      return xaAirRtEvalArgs(sym("vfma"), null, [nth(1n, form), nth(2n, form), nth(3n, form)], null, kstk, st);
    } else if (al_equal(hd, "vbcast")) {
      return xaAirRtEvalArgs(sym("vbcast"), xaAirRtParseTy(nth(1n, form)), [nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "vzero")) {
      const vty = xaAirRtParseTy(nth(1n, form));
      const chk = (
        al_truthy(xaAirVVecTypeP(vty))
          ? true
          : (() => { throw new Error("xa-air-rt: vzero expects (vec ELEM LANES)"); })()
      );
      const z = (al_truthy(xaAirVFloatTypeP(nth(1n, vty))) ? [sym("imm-f"), "0.0"] : [sym("imm-i"), 0n]);
      const res = xaAirRtEmit1("vz_", vty, "v.broadcast", [[sym("imm-type"), vty], z], st);
      return xaAirRtApplyKVal(head(res), kstk, tail(res));
    } else if (al_equal(hd, "vmask")) {
      return xaAirRtEvalArgs(sym("vmask"), null, [nth(1n, form)], null, kstk, st);
    } else if (al_equal(hd, "vred")) {
      const rop = (symbolp(nth(1n, form)) ? symbolToString(nth(1n, form)) : "");
      if ((!(xaListLen(form) === 3n))) {
        throw new Error("xa-air-rt: vred expects (vred OP v)");
      } else if ((!(al_equal(rop, "add") ||
        al_equal(rop, "mul") ||
        al_equal(rop, "min") ||
        al_equal(rop, "max") ||
        al_equal(rop, "and") ||
        al_equal(rop, "or") ||
        al_equal(rop, "xor")))) {
        throw new Error("xa-air-rt: vred op must be add, mul, min, max, and, or or xor");
      } else {
        return xaAirRtEvalArgs(sym("vred"), rop, [nth(2n, form)], null, kstk, st);
      }
    } else if (al_equal(hd, "vwiden")) {
      return xaAirRtEvalArgs(sym("vwiden"), xaAirRtParseTy(nth(1n, form)), [nth(2n, form)], null, kstk, st);
    } else if (al_equal(hd, "vget")) {
      const k = nth(3n, form);
      if ((!(numberp(k) && (k >= 0n) && (k < 64n)))) {
        throw new Error("xa-air-rt: vget lane/half index must be a literal 0..63");
      } else {
        return xaAirRtEvalArgs(sym("vget"), cons(xaAirRtParseTy(nth(1n, form)), k), [nth(2n, form)], null, kstk, st);
      }
    } else {
      throw new Error(("xa-air-rt: unsupported expr op " + (stringp(hd) ? hd : formatSexp(form))));
    }
  }
}

/** Lowers one Alien-S v2 statement (progn, let/let* /let-mv, set!, if/when/unless, while/break/continue, stores, ret/tailcall, impl). */
export function xaAirRtStepStmt(form: unknown, kstk: unknown, st: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
    throw new Error("xa-air-rt: invalid stmt");
  } else {
    const hd = xaAirRtKwStr(head(form));
    if (al_equal(hd, "progn")) {
      return xaAirRtApplyKUnit(cons([sym("k-seq"), tail(form)], kstk), st);
    } else if ((al_equal(hd, "let") || al_equal(hd, "let*"))) {
      const isSeq = al_equal(hd, "let*");
      const bs = nth(1n, form);
      const body = tail(tail(form));
      const savedEnv = xaAirRtStEnv(st);
      const savedAsids = xaAirRtStAsids(st);
      if ((bs === null)) {
        return xaAirRtStep([sym("stmt"), cons(sym("progn"), body)], kstk, st);
      } else {
        const b0 = head(bs);
        const nm0 = xaAirIdentStr(nth(0n, b0));
        const ty0 = xaAirRtParseTy(nth(1n, b0));
        return xaAirRtStep([sym("expr"), nth(2n, b0)], cons([sym("k-let-step"), isSeq, tail(bs), null, body, savedEnv, savedAsids, nm0, ty0], kstk), st);
      }
    } else if (al_equal(hd, "let-mv")) {
      const bs = xaAirRtParseMvBindings(nth(1n, form), null);
      const expr = nth(2n, form);
      const body = tail(tail(tail(form)));
      const savedEnv = xaAirRtStEnv(st);
      const savedAsids = xaAirRtStAsids(st);
      const kstk1 = cons([sym("k-seq"), body], cons([sym("k-let-end"), savedEnv, savedAsids], kstk));
      const ehd = (
        (pairp(expr) && al_truthy(xaAirProperListP(expr)))
          ? xaAirRtKwStr(head(expr))
          : (() => { throw new Error("xa-air-rt: let-mv expr must be a form"); })()
      );
      if (al_equal(ehd, "add-ovf")) {
        return xaAirRtEvalArgs(sym("let-mv"), [bs, "l.add.ovf", null, null], [nth(1n, expr), nth(2n, expr)], true, kstk1, st);
      } else if (al_equal(ehd, "sub-ovf")) {
        return xaAirRtEvalArgs(sym("let-mv"), [bs, "l.sub.ovf", null, null], [nth(1n, expr), nth(2n, expr)], true, kstk1, st);
      } else if (al_equal(ehd, "mul-ovf")) {
        return xaAirRtEvalArgs(sym("let-mv"), [bs, "l.mul.ovf", null, null], [nth(1n, expr), nth(2n, expr)], true, kstk1, st);
      } else if (al_equal(ehd, "cas")) {
        const mty = xaAirRtParseTy(nth(1n, expr));
        return xaAirRtEvalArgs(sym("let-mv"), [bs, "l.cas", mty, [["ord", "sc"]]], [nth(2n, expr), nth(3n, expr), nth(4n, expr), nth(5n, expr)], true, kstk1, st);
      } else if (al_equal(ehd, "call")) {
        return xaAirRtEvalArgs(sym("let-mv-call"), [bs, xaAirRtLblStr(nth(1n, expr))], tail(tail(expr)), true, kstk1, st);
      } else if (al_equal(ehd, "call-clo")) {
        return xaAirRtEvalArgs(sym("let-mv-clo"), [bs], tail(expr), true, kstk1, st);
      } else {
        throw new Error(("xa-air-rt: unsupported let-mv expr " + (stringp(ehd) ? ehd : formatSexp(expr))));
      }
    } else if (al_equal(hd, "set!")) {
      const nm = xaAirIdentStr(nth(1n, form));
      return xaAirRtStep([sym("expr"), nth(2n, form)], cons([sym("k-set"), nm], kstk), st);
    } else if (al_equal(hd, "if")) {
      const n = xaListLen(form);
      const condE = nth(1n, form);
      const thenS = nth(2n, form);
      const hasElse = al_bool((n >= 4n));
      const elseS = (al_truthy(hasElse) ? nth(3n, form) : null);
      const preSids = xaAirRtStAsids(st);
      const preVals = xaAirRtStSvals(st);
      const brt = xaAirRtFreshBlk("ift_", st);
      const thenB = head(brt);
      const bre = xaAirRtFreshBlk("ife_", tail(brt));
      const elseB = head(bre);
      return xaAirRtStepCond(condE, thenB, null, elseB, null, cons([sym("k-if-enter"), thenS, elseS, hasElse, preSids, preVals, thenB, elseB], kstk), tail(bre));
    } else if (al_equal(hd, "when")) {
      return xaAirRtStepStmt([sym("if"), nth(1n, form), cons(sym("progn"), tail(tail(form)))], kstk, st);
    } else if (al_equal(hd, "unless")) {
      return xaAirRtStepStmt([sym("if"), [sym("not"), nth(1n, form)], cons(sym("progn"), tail(tail(form)))], kstk, st);
    } else if (al_equal(hd, "while")) {
      const condE = nth(1n, form);
      const body = tail(tail(form));
      const env = xaAirRtStEnv(st);
      const mutSids = xaAirRtScanMutLoop(xaAirRtPushForms(body, env, null), null, null);
      const preVals = xaAirRtStSvals(st);
      const stys = xaAirRtStStys(st);
      const initArgs = xaAirRtSidsOps(mutSids, preVals, null);
      const isInf = xaAirRtConstTrueP(condE);
      const hasBrk = (al_truthy(isInf) ? xaAirRtScanBreakLoop(body, xaAirRtStTarget(st)) : true);
      const brh = xaAirRtFreshBlk("wh_", st);
      const hdrB = head(brh);
      const brb = (al_truthy(isInf) ? cons(hdrB, tail(brh)) : xaAirRtFreshBlk("wb_", tail(brh)));
      const bodyB = head(brb);
      const bra = xaAirRtFreshBlk("wa_", tail(brb));
      const afterB = head(bra);
      const st1 = xaAirRtCloseWithJump(hdrB, initArgs, tail(bra));
      const hpr = xaAirRtMkBlkParams(mutSids, "whp_", stys, st1, null, preVals);
      const hdrParams = nth(0n, hpr);
      const hdrSvals = nth(1n, hpr);
      const hdrOps = xaAirRtSidsOps(mutSids, hdrSvals, null);
      const apr = xaAirRtMkBlkParams(mutSids, "wap_", stys, nth(2n, hpr), null, preVals);
      const afterParams = nth(0n, apr);
      const afterSvals = nth(1n, apr);
      const st2 = xaAirRtOpenBlk(hdrB, hdrParams, ["loop-header"], xaAirRtStSetSvals(nth(2n, apr), hdrSvals));
      const savedLoops = xaAirRtStLoops(st2);
      if (al_truthy(isInf)) {
        const loopRec = [hdrB, afterB, mutSids];
        const st3 = xaAirRtStSetLoops(st2, cons(loopRec, savedLoops));
        return xaAirRtStep([sym("stmt"), cons(sym("progn"), body)], cons(
          [sym("k-while-body-end"), hdrB, afterB, mutSids, afterParams, afterSvals, savedLoops, hasBrk],
          kstk
        ), st3);
      } else {
        return xaAirRtStepCond(condE, bodyB, null, afterB, hdrOps, cons(
          [
            sym("k-while-enter"),
            hdrB,
            bodyB,
            afterB,
            mutSids,
            afterParams,
            afterSvals,
            savedLoops,
            body,
            true
          ],
          kstk
        ), st2);
      }
    } else if (al_equal(hd, "break")) {
      const loops = xaAirRtStLoops(st);
      if ((loops === null)) {
        throw new Error("xa-air-rt: break outside while");
      } else {
        const lp = head(loops);
        const afterB = nth(1n, lp);
        const mutSids = nth(2n, lp);
        const args = xaAirRtSidsOps(mutSids, xaAirRtStSvals(st), null);
        return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(afterB, args, st));
      }
    } else if (al_equal(hd, "continue")) {
      const loops = xaAirRtStLoops(st);
      if ((loops === null)) {
        throw new Error("xa-air-rt: continue outside while");
      } else {
        const lp = head(loops);
        const hdrB = nth(0n, lp);
        const mutSids = nth(2n, lp);
        const args = xaAirRtSidsOps(mutSids, xaAirRtStSvals(st), null);
        return xaAirRtApplyKUnit(kstk, xaAirRtCloseWithJump(hdrB, args, st));
      }
    } else if (al_equal(hd, "ret")) {
      return xaAirRtEvalArgs(sym("ret"), null, tail(form), true, kstk, st);
    } else if ((al_equal(hd, "call") || al_equal(hd, "call-void"))) {
      return xaAirRtEvalArgs(sym("call-void"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), true, kstk, st);
    } else if ((al_equal(hd, "call-ext") || al_equal(hd, "call-ext-void"))) {
      return xaAirRtEvalArgs(sym("call-ext-void"), [xaAirRtLblStr(nth(1n, form)), nth(2n, form)], tail(tail(tail(form))), true, kstk, st);
    } else if ((al_equal(hd, "call-ext-raw") || al_equal(hd, "call-ext-raw-void"))) {
      return xaAirRtEvalArgs(sym("call-ext-raw-void"), [xaAirRtLblStr(nth(1n, form)), nth(2n, form)], tail(tail(tail(form))), true, kstk, st);
    } else if (al_equal(hd, "call-clo")) {
      return xaAirRtEvalArgs(sym("call-clo-void"), null, tail(form), true, kstk, st);
    } else if (al_equal(hd, "tailcall")) {
      return xaAirRtEvalArgs(sym("tailcall"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), true, kstk, st);
    } else if (al_equal(hd, "tailcall-clo")) {
      return xaAirRtEvalArgs(sym("tailcall-clo"), null, tail(form), true, kstk, st);
    } else if (al_equal(hd, "xa-s-byte-put")) {
      return xaAirRtEvalArgs(sym("s-byte-put"), xaAirRtKwStr(nth(1n, form)), tail(tail(form)), true, kstk, st);
    } else if (al_equal(hd, "store")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      const fm = xaAirRtFoldMem(mty, nth(2n, form), nth(3n, form));
      if (al_eq(head(fm), sym("loadx"))) {
        return xaAirRtEvalArgs(sym("storex"), [mty, nth(3n, fm), nth(4n, fm)], [nth(1n, fm), nth(2n, fm), nth(4n, form)], true, kstk, st);
      } else {
        return xaAirRtEvalArgs(sym("store"), mty, [nth(1n, fm), nth(2n, fm), nth(4n, form)], true, kstk, st);
      }
    } else if (al_equal(hd, "store-rel")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("store-rel"), mty, [nth(2n, form), nth(3n, form), nth(4n, form)], true, kstk, st);
    } else if (al_equal(hd, "xadd")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("xadd-void"), mty, [nth(2n, form), nth(3n, form), nth(4n, form)], true, kstk, st);
    } else if (al_equal(hd, "xchg")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      return xaAirRtEvalArgs(sym("xchg-void"), mty, [nth(2n, form), nth(3n, form), nth(4n, form)], true, kstk, st);
    } else if (al_equal(hd, "fence")) {
      const ord = (pairp(tail(form)) ? xaAirRtKwStr(nth(1n, form)) : "sc");
      return xaAirRtApplyKUnit(kstk, xaAirRtEmit0Attrs("l.fence", null, [["ord", ord]], st));
    } else if (al_equal(hd, "spin-hint")) {
      return xaAirRtApplyKUnit(kstk, xaAirRtEmit0("l.spin-hint", null, st));
    } else if (al_equal(hd, "storex")) {
      const mty = xaAirRtParseTy(nth(1n, form));
      const sc = nth(4n, form);
      const disp = nth(5n, form);
      return xaAirRtEvalArgs(sym("storex"), [mty, sc, disp], [nth(2n, form), nth(3n, form), nth(6n, form)], true, kstk, st);
    } else if (al_equal(hd, "tc-store")) {
      return xaAirRtEvalArgs(sym("tc-store"), xaAirRtKwStr(nth(1n, form)), tail(tail(form)), true, kstk, st);
    } else if (al_equal(hd, "hp-set")) {
      return xaAirRtEvalArgs(sym("hp-set"), null, [nth(1n, form)], true, kstk, st);
    } else if (al_equal(hd, "hl-set")) {
      return xaAirRtEvalArgs(sym("hl-set"), null, [nth(1n, form)], true, kstk, st);
    } else if (al_equal(hd, "memcpy")) {
      return xaAirRtEvalArgs(sym("memcpy"), null, [nth(1n, form), nth(2n, form), nth(3n, form)], true, kstk, st);
    } else if (al_equal(hd, "memset")) {
      return xaAirRtEvalArgs(sym("memset"), null, [nth(1n, form), nth(2n, form), nth(3n, form)], true, kstk, st);
    } else if (al_equal(hd, "icache-flush")) {
      return xaAirRtEvalArgs(sym("icache-flush"), null, [nth(1n, form), nth(2n, form)], true, kstk, st);
    } else if (al_equal(hd, "sys-void")) {
      return xaAirRtEvalArgs(sym("sys-void"), xaAirRtLblStr(nth(1n, form)), tail(tail(form)), true, kstk, st);
    } else if (al_equal(hd, "trap")) {
      const tk = xaAirRtKwStr(nth(1n, form));
      return xaAirRtApplyKUnit(kstk, xaAirRtCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), tk]], null, null), st));
    } else if (al_equal(hd, "impl")) {
      const branch = xaAirRtPickImpl(tail(form), xaAirRtStTarget(st));
      if ((branch === null)) {
        return xaAirRtApplyKUnit(kstk, st);
      } else {
        return xaAirRtStep([sym("stmt"), cons(sym("progn"), branch)], kstk, st);
      }
    } else if (al_equal(hd, "vstore")) {
      return xaAirRtEvalArgs(sym("vstore"), xaAirRtParseTy(nth(1n, form)), [nth(2n, form), nth(3n, form), nth(4n, form)], true, kstk, st);
    } else if (al_equal(hd, "vzeroupper")) {
      return xaAirRtApplyKUnit(kstk, xaAirRtEmit0("v.zeroupper", null, st));
    } else {
      throw new Error(("xa-air-rt: unsupported stmt op " + hd));
    }
  }
}

/** Reserves routine parameter names in the used-name map and binds their initial SSA slots before lowering the body. */
export function xaAirRtSeedParams(params: unknown, st: unknown): unknown {
  if ((params === null)) {
    return st;
  } else {
    const p = head(params);
    const nm = nth(0n, p);
    const ty = nth(1n, p);
    const __th_1 = st;
    const __th_2 = xaAirRtStUsed(__th_1);
    const __th_3 = xaSbPut(nm, true, __th_2);
    const __th_4 = xaAirRtStSetIds(st, xaAirRtStVid(st), xaAirRtStBid(st), __th_3);
    const __th_5 = xaAirRtBindSlot(nm, ty, [sym("var"), nm], __th_4);
    return xaAirRtSeedParams(tail(params), __th_5);
  }
}

/** Lowers one Alien-S v2 (routine ...) form into a verified AIR-L function record using the module signature map. */
export function xaAirRtLowerRoutineSigs(form: unknown, target: unknown, sigMap: unknown): unknown {
  const hdr = xaAirRtParseRoutineHdr(form);
  const fname = nth(0n, hdr);
  const params = nth(1n, hdr);
  const rets = nth(2n, hdr);
  const attrs = nth(3n, hdr);
  const body = nth(4n, hdr);
  const st0 = xaAirRtSeedParams(params, xaAirRtMkSt(target, sigMap, rets));
  const st1 = xaAirRtOpenBlk("entry", params, null, st0);
  const st2 = xaAirRtStep([sym("stmt"), cons(sym("progn"), body)], null, st1);
  const st3 = (
    al_truthy(xaAirRtStOpenP(st2))
      ? (
        (rets === null)
          ? xaAirRtCloseBlk(xaAirMkTerm("ret", null, null, null), st2)
          : (() => { throw new Error(("xa-air-rt: missing ret in non-void routine " + fname)); })()
      )
      : st2
  );
  const rawBlks = reverse(xaAirRtStFblks(st3));
  const bi = xaAirLBuildBlksLoop(rawBlks, 0n, null, null, null, new Map(), null, 0n, new Map());
  return xaAirMkFn(
    fname,
    params,
    rets,
    0n,
    0n,
    xaAirListToVec(nth(0n, bi)),
    nth(1n, bi),
    nth(2n, bi),
    nth(3n, bi),
    attrs
  );
}

/** Standalone entry point lowering a single Alien-S v2 routine with default trampoline signatures. */
export function xaAirRtLowerRoutine(form: unknown, target: unknown): unknown {
  const hdr = xaAirRtParseRoutineHdr(form);
  const sigs = xaSbPut(nth(0n, hdr), nth(2n, hdr), xaAirRtDefaultSigs());
  return xaAirRtLowerRoutineSigs(form, target, sigs);
}

/** Partitions module forms into parsed static (data ...) records and raw (routine ...) forms. */
export function xaAirRtSplitModItems(forms: unknown, dataRev: unknown, rformsRev: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(dataRev), reverse(rformsRev));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "data"))) {
      const dr = xaAirParseData(f);
      if (al_truthy(xaAirErrP(dr))) {
        throw new Error(tail(dr));
      } else {
        return xaAirRtSplitModItems(tail(forms), cons(tail(dr), dataRev), rformsRev);
      }
    } else if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      return xaAirRtSplitModItems(tail(forms), dataRev, cons(f, rformsRev));
    } else {
      throw new Error("xa-air-rt: unknown module form");
    }
  }
}

/** Tail-recursively lowers a list of Alien-S v2 routine forms into AIR-L functions. */
export function xaAirRtLowerRoutinesSeq(rforms: unknown, target: unknown, sigs: unknown, acc: unknown): unknown {
  if ((rforms === null)) {
    return reverse(acc);
  } else {
    const fn = xaAirRtLowerRoutineSigs(head(rforms), target, sigs);
    return xaAirRtLowerRoutinesSeq(tail(rforms), target, sigs, cons(fn, acc));
  }
}

/** Lowers a list of Alien-S v2 routines under shared module signatures. */
export function xaAirRtLowerRoutines(rforms: unknown, target: unknown, sigs: unknown): unknown {
  return xaAirRtLowerRoutinesSeq(rforms, target, sigs, null);
}

/** Splits and lowers a module's static data and routines into a (data . funcs) pair. */
export function xaAirRtLowerModItems(forms: unknown, target: unknown, sigs: unknown, dataRev: unknown, fnsRev: unknown): unknown {
  const dr = xaAirRtSplitModItems(forms, dataRev, null);
  const data = head(dr);
  const fns = xaAirRtLowerRoutines(tail(dr), target, sigs);
  return cons(data, ((fnsRev === null) ? fns : xaAppendFast(reverse(fnsRev), fns)));
}

/** Lowers an Alien-S v2 module into a privileged AIR-L module, optionally running fixed-point effect inference. */
export function xaAirRtLowerModOpts(name: unknown, forms: unknown, target: unknown, fixEffP: unknown): unknown {
  const mn = xaAirRtLblStr(name);
  const sigs = xaAirRtScanModSigs(forms, xaAirRtDefaultSigs());
  const df = xaAirRtLowerModItems(forms, target, sigs, null, null);
  const fns = (al_truthy(fixEffP) ? xaAirLFixEffectsOpts(tail(df), true) : tail(df));
  return xaAirMkMod(mn, head(df), fns, ["privileged"]);
}

/** Public entry lowering an Alien-S v2 module with full effect inference enabled. */
export function xaAirRtLowerMod(name: unknown, forms: unknown, target: unknown): unknown {
  return xaAirRtLowerModOpts(name, forms, target, true);
}

/** Extracts the string name of a raw (routine ...) form, or nil for non-routine forms. */
export function xaAirRtRoutineName(f: unknown): unknown {
  if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine") && pairp(tail(f)))) {
    return xaAirRtLblStr(nth(1n, f));
  } else {
    return null;
  }
}

/** Indexes an override routine list by routine name so later waves replace M4a core stubs in place. */
export function xaAirRtBuildOvMap(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const f = head(xs);
    const nm = xaAirRtRoutineName(f);
    if (stringp(nm)) {
      return xaAirRtBuildOvMap(tail(xs), xaSbPut(nm, f, m));
    } else {
      return xaAirRtBuildOvMap(tail(xs), m);
    }
  }
}

/** Replaces matching base routines with their override definitions while preserving base declaration order. */
export function xaAirRtMergeBaseLoop(base: unknown, ovMap: unknown, seen: unknown, acc: unknown): unknown {
  if ((base === null)) {
    return cons(seen, acc);
  } else {
    const f = head(base);
    const nm = xaAirRtRoutineName(f);
    const h = (stringp(nm) ? xaSbGet(nm, ovMap) : null);
    if ((!(h === null))) {
      return xaAirRtMergeBaseLoop(tail(base), ovMap, xaSbPut(nm, true, seen), cons(tail(h), acc));
    } else {
      return xaAirRtMergeBaseLoop(tail(base), ovMap, seen, cons(f, acc));
    }
  }
}

/** Appends newly introduced override routines that did not replace an existing base routine. */
export function xaAirRtMergeOvLoop(ovs: unknown, ovMap: unknown, seen: unknown, acc: unknown): unknown {
  if ((ovs === null)) {
    return reverse(acc);
  } else {
    const f = head(ovs);
    const nm = xaAirRtRoutineName(f);
    if ((!stringp(nm))) {
      return xaAirRtMergeOvLoop(tail(ovs), ovMap, seen, cons(f, acc));
    } else if ((!(xaSbGet(nm, seen) === null))) {
      return xaAirRtMergeOvLoop(tail(ovs), ovMap, seen, acc);
    } else {
      const h = xaSbGet(nm, ovMap);
      return xaAirRtMergeOvLoop(tail(ovs), ovMap, xaSbPut(nm, true, seen), cons(((h === null) ? f : tail(h)), acc));
    }
  }
}

/** Merges two routine lists by name so later runtime waves cleanly override earlier core stubs. */
export function xaAirRtMergeRoutines(baseRoutines: unknown, overrideRoutines: unknown): unknown {
  if ((overrideRoutines === null)) {
    return baseRoutines;
  } else {
    const ovMap = xaAirRtBuildOvMap(overrideRoutines, new Map());
    const r0 = xaAirRtMergeBaseLoop(baseRoutines, ovMap, new Map(), null);
    return xaAirRtMergeOvLoop(overrideRoutines, ovMap, head(r0), tail(r0));
  }
}

/** Merges raw routine layers, keeping the pairwise semantics for an explicitly supplied base list. */
export function xaAirRtMergeRoutineGroups(routineLists: unknown, acc: unknown): unknown {
  if ((routineLists === null)) {
    return acc;
  } else if ((acc === null)) {
    return xaAirRtMergeRoutineGroupsIndexed(routineLists);
  } else {
    return xaAirRtMergeRoutineGroups(tail(routineLists), xaAirRtMergeRoutines(acc, head(routineLists)));
  }
}

/** Flattens nested lists of static (data ...) forms from all runtime waves into a single list. */
export function xaAirRtFlattenData(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((x === null)) {
      return xaAirRtFlattenData(tail(xs), acc);
    } else if ((pairp(x) && al_equal(xaAirRtKwStr(head(x)), "data"))) {
      return xaAirRtFlattenData(tail(xs), cons(x, acc));
    } else if (pairp(x)) {
      return xaAirRtFlattenData(tail(xs), xaRevPrepend(x, acc));
    } else {
      throw new Error("xa-air-rt: invalid data-list item");
    }
  }
}

/** Flattens wave data, merges layered routine groups by name, and lowers them as one privileged AIR-L module. */
export function xaAirRtLowerModGroups(modName: unknown, target: unknown, dataList: unknown, routineLists: unknown): unknown {
  const dlist = xaAirRtFlattenData(dataList, null);
  const routines = xaAirRtMergeRoutineGroups(routineLists, null);
  const forms = xaAppendFast(dlist, routines);
  return xaAirRtLowerMod(modName, forms, target);
}

/** Returns M4a core portable runtime static (data ...) forms: formatting tokens, type names, and error messages. */
export function xaAirRtCoreData(): unknown {
  return [
    [sym("data"), "rt_d_err_pfx", "string", "LispError: "],
    [sym("data"), "rt_d_bt_hdr", "string", "Backtrace:\n"],
    [sym("data"), "rt_d_bt_at", "string", "  at "],
    [sym("data"), "rt_d_nl", "string", "\n"],
    [sym("data"), "rt_d_sp", "string", " "],
    [sym("data"), "rt_d_dot", "string", " . "],
    [sym("data"), "rt_d_lparen", "string", "("],
    [sym("data"), "rt_d_rparen", "string", ")"],
    [sym("data"), "rt_d_vec_open", "string", "#("],
    [sym("data"), "rt_d_nil", "string", "nil"],
    [sym("data"), "rt_d_t", "string", "t"],
    [sym("data"), "rt_d_empty", "string", ""],
    [sym("data"), "rt_d_quote", "string", "\""],
    [sym("data"), "rt_d_esc_q", "string", "\\\""],
    [sym("data"), "rt_d_esc_bs", "string", "\\\\"],
    [sym("data"), "rt_d_clo_str", "string", "#<fn>"],
    [sym("data"), "rt_d_f64_str", "string", "#<f64>"],
    [sym("data"), "rt_d_big_str", "string", "#<bigint>"],
    [sym("data"), "rt_d_obj_str", "string", "#<obj>"],
    [sym("data"), "rt_d_msg_pair", "string", "Expected pair\n"],
    [sym("data"), "rt_d_msg_not_num", "string", "Expected integer\n"],
    [sym("data"), "rt_d_msg_not_str", "string", "Expected string\n"],
    [sym("data"), "rt_d_msg_not_vec", "string", "Expected vector\n"],
    [sym("data"), "rt_d_msg_div_zero", "string", "Division by zero\n"],
    [sym("data"), "rt_d_msg_oob", "string", "Index out of bounds\n"],
    [sym("data"), "rt_d_msg_str_big", "string", "String length limit exceeded (limit 67108864 bytes)\n"],
    [sym("data"), "rt_d_msg_arity", "string", "Arity mismatch\n"],
    [sym("data"), "rt_d_msg_notfn", "string", "Not callable\n"],
    [
      sym("data"),
      "rt_d_msg_gc_oom",
      "string",
      "Out of memory: heap size limit exceeded or cannot map more heap\n"
    ],
    [sym("data"), "rt_d_msg_stk_ovf", "string", "Stack overflow\n"],
    [sym("data"), "rt_d_msg_append_arg", "string", "append expects lists, got "],
    [sym("data"), "rt_d_type_nil", "string", "nil"],
    [sym("data"), "rt_d_type_int", "string", "integer"],
    [sym("data"), "rt_d_type_pair", "string", "pair"],
    [sym("data"), "rt_d_type_str", "string", "string"],
    [sym("data"), "rt_d_type_sym", "string", "symbol"],
    [sym("data"), "rt_d_type_fn", "string", "function"],
    [sym("data"), "rt_d_type_obj", "string", "object"],
    [sym("data"), "rt_d_type_vec", "string", "vec"],
    [sym("data"), "rt_d_type_f32v", "string", "f32-vec"],
    [sym("data"), "rt_d_type_i64v", "string", "i64-vec"],
    [sym("data"), "rt_d_type_map", "string", "map"],
    [sym("data"), "rt_d_type_i32v", "string", "i32-vec"],
    [sym("data"), "rt_d_type_slice", "string", "slice"],
    [sym("data"), "rt_d_type_strbuf", "string", "strbuf"],
    [sym("data"), "rt_d_type_f64", "string", "f64"],
    [sym("data"), "rt_d_type_u8v", "string", "u8-vec"],
    [sym("data"), "rt_d_type_f64v", "string", "f64-vec"],
    [sym("data"), "rt_d_type_pid", "string", "pid"],
    [sym("data"), "rt_d_type_struct", "string", "struct"],
    [sym("data"), "rt_d_msg_user", "string", "Runtime error"],
    [sym("data"), "rt_d_msg_error", "string", "error"],
    [sym("data"), "rt_d_msg_type", "string", "Runtime type error\n"],
    [
      sym("data"),
      "rt_d_msg_i64raw_ovf",
      "string",
      "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"
    ],
    [
      sym("data"),
      "rt_d_msg_i64ovf",
      "string",
      "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"
    ],
    [sym("data"), "rt_d_msg_i64ty_pair", "string", "Type error: expected i64, got pair\n"],
    [sym("data"), "rt_d_msg_i64ty_str", "string", "Type error: expected i64, got string\n"],
    [sym("data"), "rt_d_msg_i64ty_sym", "string", "Type error: expected i64, got symbol\n"],
    [sym("data"), "rt_d_msg_i64ty_fn", "string", "Type error: expected i64, got function\n"],
    [sym("data"), "rt_d_msg_i64ty_vec", "string", "Type error: expected i64, got vec\n"],
    [sym("data"), "rt_d_msg_i64ty_f32v", "string", "Type error: expected i64, got f32-vec\n"],
    [sym("data"), "rt_d_msg_i64ty_i64v", "string", "Type error: expected i64, got i64-vec\n"],
    [sym("data"), "rt_d_msg_i64ty_map", "string", "Type error: expected i64, got map\n"],
    [sym("data"), "rt_d_msg_i64ty_i32v", "string", "Type error: expected i64, got i32-vec\n"],
    [sym("data"), "rt_d_msg_i64ty_slice", "string", "Type error: expected i64, got slice\n"],
    [sym("data"), "rt_d_msg_i64ty_f64", "string", "Type error: expected i64, got f64\n"],
    [sym("data"), "rt_d_msg_i64ty_u8v", "string", "Type error: expected i64, got u8-vec\n"],
    [sym("data"), "rt_d_msg_i64ty_f64v", "string", "Type error: expected i64, got f64-vec\n"],
    [sym("data"), "rt_d_msg_i64ty_pid", "string", "Type error: expected i64, got pid\n"],
    [sym("data"), "rt_d_msg_i64ty_struct", "string", "Type error: expected i64, got struct\n"],
    [sym("data"), "rt_d_msg_i64ty_obj", "string", "Type error: expected i64, got object\n"],
    [sym("data"), "rt_d_msg_i64ty_nil", "string", "Type error: expected i64, got nil\n"],
    [sym("data"), "rt_d_msg_i64ty_int", "string", "Type error: expected i64, got integer\n"],
    [sym("data"), "rt_d_ar_pfx", "string", "Arity mismatch: "],
    [sym("data"), "rt_d_ar_expects", "string", " expects "],
    [sym("data"), "rt_d_ar_arg", "string", " argument"],
    [sym("data"), "rt_d_ar_s", "string", "s"],
    [sym("data"), "rt_d_ar_got", "string", ", got "],
    [sym("data"), "rt_d_msg_sb_cap", "string", "Capability violation"],
    [sym("data"), "rt_d_msg_fuel", "string", "Sandbox fuel exhausted"],
    [sym("data"), "rt_d_msg_catch_depth", "string", "Catch-return nesting depth exceeded"],
    [sym("data"), "rt_d_efs_sapp", "string", "string-append expects strings, got "],
    [sym("data"), "rt_d_ef_len", "string", "len expects str, vec, map, slice, or list, got "],
    [sym("data"), "rt_d_ef_at", "string", "at expects str, list, vec, typed vec, or slice, got "],
    [sym("data"), "rt_d_ef_put", "string", "put expects vec, typed vec, f64-vec, or map, got "],
    [sym("data"), "rt_d_ef_int", "string", "int expects integer, str, or f64, got "],
    [sym("data"), "rt_d_ef_sym", "string", "sym expects str, sym, or slice, got "],
    [sym("data"), "rt_d_ef_vref", "string", "vec-ref expects vec, got "],
    [sym("data"), "rt_d_ef_vset", "string", "vec-set expects vec, got "],
    [sym("data"), "rt_d_ef_f64", "string", "expected an f64 value, got "],
    [sym("data"), "rt_d_ef_f64v", "string", "f64-vec operation expects an f64-vec, got "],
    [sym("data"), "rt_d_ef_f32v", "string", "f32-vec operation expects an f32-vec, got "],
    [sym("data"), "rt_d_ef_i32v", "string", "i32-vec operation expects an i32-vec, got "],
    [sym("data"), "rt_d_ef_u8v", "string", "u8-vec operation expects a u8-vec, got "],
    [sym("data"), "rt_d_ef_i64v", "string", "i64-vec operation expects an i64-vec, got "],
    [sym("data"), "rt_d_ef_aplist", "string", "apply expects a proper list as its last argument, got "],
    [sym("data"), "rt_d_ef_vsz1", "string", "Vector size out of range (valid sizes are 0 to "],
    [sym("data"), "rt_d_ef_vsz2", "string", " elements)\n"],
    [sym("data"), "rt_d_prof_hdr", "string", "PROFILE_TOP:\n"],
    [sym("data"), "rt_d_prof_at", "string", "  at "],
    [sym("data"), "rt_d_prof_calls", "string", " calls="],
    [sym("data"), "rt_d_prof_cyc", "string", " cycles="],
    [sym("data"), "rt_d_profj_hdr", "string", "{\"profile\":["],
    [sym("data"), "rt_d_profj_fn", "string", "{\"fn\":\""],
    [sym("data"), "rt_d_profj_calls", "string", "\",\"calls\":"],
    [sym("data"), "rt_d_profj_cyc", "string", ",\"cycles\":"],
    [sym("data"), "rt_d_profj_rbrace", "string", "}"],
    [sym("data"), "rt_d_profj_comma", "string", ","],
    [sym("data"), "rt_d_profj_end", "string", "]}\n"],
    [sym("data"), "rt_d_profj_esc_q", "string", "\\\""],
    [sym("data"), "rt_d_profj_esc_bs", "string", "\\\\"],
    [sym("data"), "rt_d_profj_ufffd", "string", "\\ufffd"],
    [sym("data"), "rt_d_env_profjson", "string", "ALIEN_PROFILE_JSON="],
    [sym("data"), "rt_d_env_gcstats", "string", "ALIEN_GC_STATS="]
  ];
}

/** Returns M4a core low-level write helpers, fatal/type/arity/OOB error traps, and stub GC/arena/i64 helpers. */
export function xaAirRtCoreIoErrRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_write_all",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("off"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("write"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), sym("n"), sym("off")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("rc"), -4n],
              [sym("continue")],
              [
                sym("if"),
                [sym("<="), sym("rc"), 0n],
                [sym("break")],
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_write_cstr",
      [[sym("fd"), sym("i64")], [sym("s"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
          [sym("buf"), sym("i64"), [sym("+"), sym("obj"), 16n]]
        ],
        [sym("call-void"), "rt_write_all", sym("fd"), sym("buf"), sym("slen")]
      ]
    ],
    [
      sym("routine"),
      "rt_write_raw_cstr",
      [[sym("fd"), sym("i64")], [sym("p"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [
            sym("!="),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("n")]],
            0n
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
        ],
        [sym("call-void"), "rt_write_all", sym("fd"), sym("p"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_bt_scan_tbl",
      [
        [sym("ret_addr"), sym("i64")],
        [sym("tbl"), sym("i64")],
        [sym("end_addr"), sym("i64")],
        [sym("best"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tbl"), 0n], [sym("u>="), sym("ret_addr"), sym("end_addr")]],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [sym("best_start"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 0n]],
          [sym("best_name"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 8n]],
          [sym("cur"), sym("i64"), sym("tbl")]
        ],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
          [
            sym("let"),
            [
              [sym("name"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("clo"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("clo"), 0n],
              [
                sym("let"),
                [[sym("fn_start"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("clo")], 8n]]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("u<"), sym("fn_start"), sym("ret_addr")],
                    [sym("u>"), sym("fn_start"), sym("best_start")]
                  ],
                  [
                    sym("progn"),
                    [sym("set!"), sym("best_start"), sym("fn_start")],
                    [sym("set!"), sym("best_name"), sym("name")]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("bar_va"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("bar_va"), 0n],
                    [sym("u<"), sym("bar_va"), sym("ret_addr")],
                    [sym("u>"), sym("bar_va"), sym("best_start")]
                  ],
                  [sym("progn"), [sym("set!"), sym("best_start"), sym("bar_va")], [sym("set!"), sym("best_name"), 0n]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24n]]
        ],
        [sym("store"), sym("i64"), sym("best"), 0n, sym("best_start")],
        [sym("store"), sym("i64"), sym("best"), 8n, sym("best_name")]
      ]
    ],
    [
      sym("routine"),
      "rt_bt_scan_any",
      [
        [sym("ret_addr"), sym("i64")],
        [sym("tbl"), sym("i64")],
        [sym("end_addr"), sym("i64")],
        [sym("best"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tbl"), 0n], [sym("u>="), sym("ret_addr"), sym("end_addr")]],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), sym("tbl")]],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 1112817986n],
          [
            sym("tailcall"),
            "rt_bt_scan_tbl",
            sym("ret_addr"),
            [sym("+"), sym("cur"), 24n],
            sym("end_addr"),
            sym("best")
          ],
          [sym("tailcall"), "rt_bt_scan_tbl", sym("ret_addr"), sym("tbl"), sym("end_addr"), sym("best")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_print_backtrace",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("fp"), sym("i64"), [sym("fp-get")]],
          [sym("depth"), sym("i64"), 0n],
          [sym("printed"), sym("i64"), 0n],
          [sym("steps"), sym("i64"), 0n],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("aot_exp"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]],
          [sym("aot_end"), sym("i64"), [sym("sym-addr"), "xa_init_program"]],
          [sym("best"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("while"),
          [
            sym("and"),
            [sym("u>="), sym("fp"), 4096n],
            [sym("=="), [sym("and"), sym("fp"), 7n], 0n],
            [sym("<"), sym("depth"), 24n],
            [sym("<"), sym("steps"), 4096n]
          ],
          [
            sym("let"),
            [[sym("ret_addr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 8n]]],
            [sym("store"), sym("i64"), sym("best"), 0n, 0n],
            [sym("store"), sym("i64"), sym("best"), 8n, 0n],
            [sym("call-void"), "rt_bt_scan_any", sym("ret_addr"), sym("aot_exp"), sym("aot_end"), sym("best")],
            [
              sym("if"),
              [sym("!="), sym("tc"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("jit_exp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
                  ],
                  [
                    sym("jit_end"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("jit_exp"), 0n],
                  [sym("call-void"), "rt_bt_scan_any", sym("ret_addr"), sym("jit_exp"), sym("jit_end"), sym("best")]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("name"), sym("i64"), [sym("load"), sym("i64"), sym("best"), 8n]]],
              [
                sym("if"),
                [sym("!="), sym("name"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("printed"), 0n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("printed"), 1n],
                      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_bt_hdr"]]
                    ]
                  ],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_bt_at"]],
                  [sym("call-void"), "rt_write_raw_cstr", 2n, sym("name")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
                  [sym("set!"), sym("depth"), [sym("+"), sym("depth"), 1n]]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("prev_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u<="), sym("prev_fp"), sym("fp")],
                  [sym("u>"), [sym("-"), sym("prev_fp"), sym("fp")], 16777216n],
                  [sym("!="), [sym("and"), sym("prev_fp"), 7n], 0n]
                ],
                [sym("break")]
              ],
              [sym("set!"), sym("fp"), sym("prev_fp")],
              [sym("set!"), sym("steps"), [sym("+"), sym("steps"), 1n]]
            ]
          ]
        ],
        [sym("ret"), sym("printed")]
      ]
    ],
    [
      sym("routine"),
      "rt_fatal_nl",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("obj")], [sym("+"), 15n, sym("n")]]
              ],
              10n
            ],
            [sym("ret")]
          ]
        ],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]]
      ]
    ],
    [
      sym("routine"),
      "rt_fatal_str",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
      [sym("call-void"), "rt_write_cstr", 2n, sym("msg")],
      [sym("call-void"), "rt_fatal_nl", sym("msg")],
      [sym("call-void"), "rt_print_backtrace"],
      [sym("sys-void"), sym("exit_group"), 1n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_type_name",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("word"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tag"), sym("i64"), [sym("and"), sym("word"), 7n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tag"), 0n], [sym("=="), sym("tag"), 6n]],
          [sym("ret"), [sym("data"), "rt_d_type_int"]]
        ],
        [sym("if"), [sym("=="), sym("tag"), 1n], [sym("ret"), [sym("data"), "rt_d_type_pair"]]],
        [sym("if"), [sym("=="), sym("tag"), 2n], [sym("ret"), [sym("data"), "rt_d_type_str"]]],
        [sym("if"), [sym("=="), sym("tag"), 3n], [sym("ret"), [sym("data"), "rt_d_type_sym"]]],
        [sym("if"), [sym("=="), sym("tag"), 4n], [sym("ret"), [sym("data"), "rt_d_type_fn"]]],
        [
          sym("if"),
          [sym("=="), sym("tag"), 5n],
          [
            sym("let"),
            [
              [
                sym("kind"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("word"), 5n]], 0n], 248n]
              ]
            ],
            [sym("if"), [sym("=="), sym("kind"), 104n], [sym("ret"), [sym("data"), "rt_d_type_vec"]]],
            [sym("if"), [sym("=="), sym("kind"), 88n], [sym("ret"), [sym("data"), "rt_d_type_f32v"]]],
            [sym("if"), [sym("=="), sym("kind"), 136n], [sym("ret"), [sym("data"), "rt_d_type_i64v"]]],
            [sym("if"), [sym("=="), sym("kind"), 168n], [sym("ret"), [sym("data"), "rt_d_type_map"]]],
            [sym("if"), [sym("=="), sym("kind"), 184n], [sym("ret"), [sym("data"), "rt_d_type_i32v"]]],
            [sym("if"), [sym("=="), sym("kind"), 200n], [sym("ret"), [sym("data"), "rt_d_type_slice"]]],
            [sym("if"), [sym("=="), sym("kind"), 208n], [sym("ret"), [sym("data"), "rt_d_type_strbuf"]]],
            [sym("if"), [sym("=="), sym("kind"), 216n], [sym("ret"), [sym("data"), "rt_d_type_f64"]]],
            [sym("if"), [sym("=="), sym("kind"), 248n], [sym("ret"), [sym("data"), "rt_d_type_u8v"]]],
            [sym("if"), [sym("=="), sym("kind"), 56n], [sym("ret"), [sym("data"), "rt_d_type_f64v"]]],
            [sym("if"), [sym("=="), sym("kind"), 72n], [sym("ret"), [sym("data"), "rt_d_type_pid"]]],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("kind"), 120n], [sym("=="), sym("kind"), 152n]],
              [sym("ret"), [sym("data"), "rt_d_type_struct"]]
            ],
            [sym("ret"), [sym("data"), "rt_d_type_obj"]]
          ]
        ],
        [sym("ret"), [sym("data"), "rt_d_type_nil"]]
      ]
    ],
    [
      sym("routine"),
      "rt_err_pair",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_pair"]]
    ],
    [
      sym("routine"),
      "rt_err_pair_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_pair"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_not_num",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_num"]]
    ],
    [
      sym("routine"),
      "rt_err_not_str",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_str"]]
    ],
    [
      sym("routine"),
      "rt_err_not_vec",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_not_vec"]]
    ],
    [
      sym("routine"),
      "rt_div_zero",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_div_zero"]]
    ],
    [
      sym("routine"),
      "rt_prim_oob",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_oob"]]
    ],
    [
      sym("routine"),
      "rt_prim_oob_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_prim_oob"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_str_big",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_str_big"]]
    ],
    [
      sym("routine"),
      "rt_err_str_big_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_str_big"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_arity",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_arity"]]
    ],
    [
      sym("routine"),
      "rt_err_notfn",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_notfn"]]
    ],
    [
      sym("routine"),
      "rt_gc_oom",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_gc_oom"]]
    ],
    [
      sym("routine"),
      "rt_sb_stack_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_stk_ovf"]]
    ],
    [
      sym("routine"),
      "rt_err_user",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_user"]]
    ],
    [
      sym("routine"),
      "rt_err_type",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_type"]]
    ],
    [
      sym("routine"),
      "rt_err_type_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_type"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_not_str_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_not_str"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_not_num_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_not_num"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_err_i64raw_ovf",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_i64raw_ovf"]]
    ],
    [
      sym("routine"),
      "rt_err_i64_msg",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("ret"), [sym("data"), "rt_d_msg_i64ovf"]]],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_int"]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pair"]]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_str"]]],
        [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_sym"]]],
        [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_fn"]]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [sym("if"), [sym("=="), sym("sub"), 104n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_vec"]]],
            [sym("if"), [sym("=="), sym("sub"), 88n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f32v"]]],
            [sym("if"), [sym("=="), sym("sub"), 136n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i64v"]]],
            [sym("if"), [sym("=="), sym("sub"), 168n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_map"]]],
            [sym("if"), [sym("=="), sym("sub"), 184n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i32v"]]],
            [sym("if"), [sym("=="), sym("sub"), 200n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_slice"]]],
            [sym("if"), [sym("=="), sym("sub"), 216n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64"]]],
            [sym("if"), [sym("=="), sym("sub"), 248n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_u8v"]]],
            [sym("if"), [sym("=="), sym("sub"), 56n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64v"]]],
            [sym("if"), [sym("=="), sym("sub"), 72n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pid"]]],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [sym("ret"), [sym("data"), "rt_d_msg_i64ty_struct"]]
            ],
            [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]]
          ]
        ],
        [sym("ret"), [sym("data"), "rt_d_msg_i64ty_nil"]]
      ]
    ],
    [
      sym("routine"),
      "rt_err_i64_val",
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("call"), "rt_err_i64_msg", sym("w")]]
    ],
    [
      sym("routine"),
      "rt_sb_cap_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_sb_cap"]]
    ],
    [
      sym("routine"),
      "rt_sandbox_fuel_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_fuel"]]
    ],
    [
      sym("routine"),
      "rt_sb_charge",
      [[sym("cost"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("cur"), sym("cost")],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, -1n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("ret")]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]],
              0n,
              [sym("-"), sym("cur"), sym("cost")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_err_catch_depth",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_catch_depth"]]
    ],
    [
      sym("routine"),
      "rt_rem_slot",
      [[sym("slot_addr"), sym("i64")], [sym("vw"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_arena_unwind_to",
      [[sym("fp"), sym("i64")], [sym("cb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_val_to_i64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [sym("ret"), [sym("sar"), sym("w"), 3n]]
      ]
    ],
    [
      sym("routine"),
      "rt_val_to_raw_i64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_val_to_i64", sym("x")]
    ],
    [
      sym("routine"),
      "rt_i64_to_val",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("s"), sym("i64"), [sym("shl"), sym("x"), 3n]]],
        [
          sym("if"),
          [sym("!="), [sym("sar"), sym("s"), 3n], sym("x")],
          [sym("progn"), [sym("call-void"), "rt_err_i64raw_ovf"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("i64->val"), sym("s")]]
      ]
    ],
    [
      sym("routine"),
      "rt_err_expects",
      [[sym("pfx"), sym("val")], [sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [
        sym("let*"),
        [
          [sym("ty"), sym("val"), [sym("call"), "rt_type_name", [sym("i64->val"), sym("w")]]],
          [sym("m1"), sym("val"), [sym("call"), "rt_str_append2", sym("pfx"), sym("ty")]],
          [sym("m2"), sym("val"), [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_nl"]]]
        ],
        [sym("tailcall"), "rt_fatal_str", sym("m2")]
      ]
    ],
    [
      sym("routine"),
      "rt_clo_name_in_table",
      [[sym("w"), sym("i64")], [sym("tbl"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), sym("tbl")]],
        [sym("if"), [sym("=="), sym("cur"), 0n], [sym("ret"), 0n]],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
          [
            sym("if"),
            [sym("=="), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 4n], sym("w")],
            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_clo_name",
      [[sym("clo"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("clo")]],
          [
            sym("name"),
            sym("i64"),
            [sym("call"), "rt_clo_name_in_table", sym("w"), [sym("sym-addr"), "xa_exports_table"]]
          ],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("name"), 0n], [sym("!="), sym("tc"), 0n]],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("name"),
              [
                sym("call"),
                "rt_clo_name_in_table",
                sym("w"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("node"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
                ]
              ],
              [
                sym("while"),
                [sym("and"), [sym("=="), sym("name"), 0n], [sym("!="), sym("node"), 0n]],
                [
                  sym("set!"),
                  sym("name"),
                  [
                    sym("call"),
                    "rt_clo_name_in_table",
                    sym("w"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376n]], 0n]
                  ]
                ],
                [
                  sym("set!"),
                  sym("node"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("nm"), sym("val"), [sym("data"), "rt_d_type_fn"]]],
          [
            sym("if"),
            [sym("!="), sym("name"), 0n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), 0n]],
              [
                sym("while"),
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name")], sym("n")]],
                  0n
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                    [sym("i64->ptr"), sym("name")],
                    sym("n")
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), sym("nm")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_err_arity_clo",
      [[sym("clo"), sym("val")], [sym("got"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("clo")]],
          [sym("ar"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), 12n]], 0n]]
        ],
        [
          sym("let"),
          [[sym("nm"), sym("val"), [sym("call"), "rt_clo_name", sym("clo")]]],
          [
            sym("let*"),
            [
              [sym("m1"), sym("val"), [sym("call"), "rt_str_append2", [sym("data"), "rt_d_ar_pfx"], sym("nm")]],
              [
                sym("m2"),
                sym("val"),
                [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_ar_expects"]]
              ],
              [
                sym("m3"),
                sym("val"),
                [
                  sym("call"),
                  "rt_str_append2",
                  sym("m2"),
                  [sym("call"), "rt_b_number_to_string", [sym("fix-word"), [sym("shl"), sym("ar"), 3n]]]
                ]
              ],
              [sym("m4"), sym("val"), [sym("call"), "rt_str_append2", sym("m3"), [sym("data"), "rt_d_ar_arg"]]],
              [
                sym("m5"),
                sym("val"),
                [
                  sym("if"),
                  [sym("=="), sym("ar"), 1n],
                  sym("m4"),
                  [sym("call"), "rt_str_append2", sym("m4"), [sym("data"), "rt_d_ar_s"]]
                ]
              ],
              [sym("m6"), sym("val"), [sym("call"), "rt_str_append2", sym("m5"), [sym("data"), "rt_d_ar_got"]]],
              [
                sym("m7"),
                sym("val"),
                [
                  sym("call"),
                  "rt_str_append2",
                  sym("m6"),
                  [sym("call"), "rt_b_number_to_string", [sym("fix-word"), [sym("shl"), sym("got"), 3n]]]
                ]
              ],
              [sym("m8"), sym("val"), [sym("call"), "rt_str_append2", sym("m7"), [sym("data"), "rt_d_nl"]]]
            ],
            [sym("tailcall"), "rt_fatal_str", sym("m8")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_err_len_type",
      [[sym("x"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), "rt_d_ef_len"], [sym("val->i64"), sym("x")]]
    ]
  ];
}

/** Returns M4a core noguard copying-GC routines (rt_alloc, rt_alloc_slow, copy, scan, sweep, run, grow_for). */
export function xaAirRtCoreGcRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_alloc",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), [sym("-"), sym("nbytes"), 1n], 536870911n],
        [sym("tailcall"), "rt_alloc_slow", sym("nbytes")]
      ],
      [
        sym("let*"),
        [
          [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]],
          [sym("cur"), sym("i64"), [sym("hp-get")]],
          [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("sz")]]
        ],
        [
          sym("if"),
          [sym("u<="), sym("nxt"), [sym("hl-get")]],
          [sym("progn"), [sym("hp-set"), sym("nxt")], [sym("ret"), sym("cur")]],
          [sym("tailcall"), "rt_alloc_slow", sym("sz")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_alloc_slow",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("nbytes"), 536870912n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
      ],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]]
          ],
          [sym("p"), sym("i64"), [sym("hp-get")]],
          [sym("np"), sym("i64"), [sym("+"), sym("p"), sym("sz")]]
        ],
        [
          sym("if"),
          [
            sym("not"),
            [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_gc_entry"],
            [sym("set!"), sym("p"), [sym("hp-get")]],
            [sym("set!"), sym("np"), [sym("+"), sym("p"), sym("sz")]],
            [
              sym("if"),
              [
                sym("not"),
                [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_gc_grow_for", sym("sz")],
                [sym("set!"), sym("p"), [sym("hp-get")]],
                [sym("set!"), sym("np"), [sym("+"), sym("p"), sym("sz")]],
                [
                  sym("if"),
                  [
                    sym("not"),
                    [sym("and"), [sym("u>="), sym("np"), sym("p")], [sym("u<="), sym("np"), [sym("hl-get")]]]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
                ]
              ]
            ]
          ]
        ],
        [sym("hp-set"), sym("np")],
        [sym("ret"), sym("p")]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_copy",
      [
        [sym("v"), sym("i64")],
        [sym("from_s"), sym("i64")],
        [sym("from_e"), sym("i64")],
        [sym("to_ptr_slot"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("v"), 7n]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("let"),
          [[sym("obj"), sym("i64"), [sym("and"), sym("v"), -8n]]],
          [
            sym("if"),
            [sym("or"), [sym("u<"), sym("obj"), sym("from_s")], [sym("u>="), sym("obj"), sym("from_e")]],
            [sym("ret"), sym("v")]
          ],
          [
            sym("let*"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("to_ptr_slot")]],
                [sym("dst"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 0n]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
              ],
              [sym("store"), sym("i64"), sym("tp"), 0n, [sym("+"), sym("dst"), sym("totb")]],
              [
                sym("if"),
                [sym("=="), sym("totb"), 24n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]]
                ],
                [sym("memcpy"), sym("dp"), sym("op"), sym("totb")]
              ],
              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]],
              [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_scan_range",
      [
        [sym("start_i"), sym("i64")],
        [sym("end_i"), sym("i64")],
        [sym("from_s"), sym("i64")],
        [sym("from_e"), sym("i64")],
        [sym("to_ptr_slot"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), sym("start_i")]],
        [
          sym("while"),
          [sym("u<"), sym("cur"), sym("end_i")],
          [
            sym("let"),
            [[sym("old_v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [
              sym("if"),
              [sym("and"), [sym("!="), [sym("and"), sym("old_v"), 7n], 0n], [sym("!="), sym("old_v"), 7n]],
              [
                sym("let"),
                [
                  [
                    sym("new_v"),
                    sym("i64"),
                    [sym("call"), "rt_gc_copy", sym("old_v"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("new_v"), sym("old_v")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("new_v")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_scan_obj",
      [
        [sym("p"), sym("i64")],
        [sym("from_s"), sym("i64")],
        [sym("from_e"), sym("i64")],
        [sym("to_ptr_slot"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [
            sym("let"),
            [
              [sym("a"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
              [sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), [sym("and"), sym("a"), 7n], 0n], [sym("!="), sym("a"), 7n]],
              [
                sym("let"),
                [
                  [
                    sym("na"),
                    sym("i64"),
                    [sym("call"), "rt_gc_copy", sym("a"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                  ]
                ],
                [sym("if"), [sym("!="), sym("na"), sym("a")], [sym("store"), sym("i64"), sym("pp"), 8n, sym("na")]]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), [sym("and"), sym("b"), 7n], 0n], [sym("!="), sym("b"), 7n]],
              [
                sym("let"),
                [
                  [
                    sym("nb"),
                    sym("i64"),
                    [sym("call"), "rt_gc_copy", sym("b"), sym("from_s"), sym("from_e"), sym("to_ptr_slot")]
                  ]
                ],
                [sym("if"), [sym("!="), sym("nb"), sym("b")], [sym("store"), sym("i64"), sym("pp"), 16n, sym("nb")]]
              ]
            ],
            [sym("ret"), [sym("+"), sym("p"), 24n]]
          ]
        ],
        [
          sym("let"),
          [[sym("next"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]],
          [sym("if"), [sym("=="), sym("sub"), 16n], [sym("ret"), sym("next")]],
          [
            sym("if"),
            [sym("=="), sym("sub"), 104n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]]],
              [
                sym("call-void"),
                "rt_gc_scan_range",
                [sym("+"), sym("p"), 16n],
                [sym("+"), sym("p"), [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]],
                sym("from_s"),
                sym("from_e"),
                sym("to_ptr_slot")
              ],
              [sym("ret"), sym("next")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 32n],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_gc_scan_range",
                [sym("+"), sym("p"), 32n],
                sym("next"),
                sym("from_s"),
                sym("from_e"),
                sym("to_ptr_slot")
              ],
              [sym("ret"), sym("next")]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("shr"), 38305832n, [sym("shr"), sym("sub"), 3n]], 1n], 0n],
            [
              sym("call-void"),
              "rt_gc_scan_range",
              [sym("+"), sym("p"), 8n],
              [sym("+"), sym("p"), 16n],
              sym("from_s"),
              sym("from_e"),
              sym("to_ptr_slot")
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 168n],
              [
                sym("call-void"),
                "rt_gc_scan_range",
                [sym("+"), sym("p"), 16n],
                [sym("+"), sym("p"), 24n],
                sym("from_s"),
                sym("from_e"),
                sym("to_ptr_slot")
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 232n],
                [
                  sym("call-void"),
                  "rt_gc_scan_range",
                  [sym("+"), sym("p"), 16n],
                  sym("next"),
                  sym("from_s"),
                  sym("from_e"),
                  sym("to_ptr_slot")
                ]
              ]
            ]
          ],
          [sym("ret"), sym("next")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_sweep_syms",
      [[sym("tc"), sym("i64")], [sym("from_s"), sym("i64")], [sym("from_e"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104n]],
          [sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [
                sym("nxt"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 24n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("cur"), sym("from_s")], [sym("u<"), sym("cur"), sym("from_e")]],
              [
                sym("let"),
                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                  [
                    sym("let"),
                    [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0n, sym("moved")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24n]], 0n, sym("nxt")],
                    [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24n]]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0n, sym("nxt")]
                ]
              ],
              [sym("set!"), sym("prev_addr"), [sym("+"), sym("cur"), 24n]]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_run",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("from_s"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("from_e"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("sz0"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
          [
            sym("sz"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), sym("sz0"), 0n],
              [
                sym("if"),
                [sym("u>"), sym("from_e"), sym("from_s")],
                [sym("-"), sym("from_e"), sym("from_s")],
                65536n
              ],
              sym("sz0")
            ]
          ],
          [sym("to_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
          [sym("to_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("to_s"), 0n],
            [sym("u<"), [sym("-"), sym("to_e"), sym("to_s")], sym("sz")]
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("to_s"), 0n], [sym("u>"), sym("to_e"), sym("to_s")]],
              [sym("sys-void"), sym("munmap"), sym("to_s"), [sym("-"), sym("to_e"), sym("to_s")]]
            ],
            [
              sym("let"),
              [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
              ],
              [sym("set!"), sym("to_s"), sym("m")],
              [sym("set!"), sym("to_e"), [sym("+"), sym("m"), sym("sz")]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n, sym("to_s")],
          [
            sym("if"),
            [sym("!="), sym("from_s"), 0n],
            [
              sym("progn"),
              [
                sym("let"),
                [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
                [
                  sym("while"),
                  [sym("and"), [sym("!="), sym("cur_fp"), 0n], [sym("=="), [sym("and"), sym("cur_fp"), 7n], 0n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("nslots"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8n]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
                      [
                        sym("let"),
                        [
                          [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                          [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8n]]
                        ],
                        [
                          sym("call-void"),
                          "rt_gc_scan_range",
                          sym("s_beg"),
                          sym("s_end"),
                          sym("from_s"),
                          sym("from_e"),
                          sym("to_slot")
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0n]]
                ]
              ],
              [
                sym("let"),
                [[sym("seg"), sym("i64"), [sym("tc-load"), sym("ffi-saved-fp")]]],
                [
                  sym("while"),
                  [sym("and"), [sym("!="), sym("seg"), 0n], [sym("=="), [sym("and"), sym("seg"), 7n], 0n]],
                  [
                    sym("let"),
                    [[sym("sfp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 8n]]],
                    [
                      sym("while"),
                      [sym("and"), [sym("!="), sym("sfp"), 0n], [sym("=="), [sym("and"), sym("sfp"), 7n], 0n]],
                      [
                        sym("let"),
                        [
                          [
                            sym("nslots"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sfp"), 8n]], 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
                          [
                            sym("let"),
                            [
                              [sym("s_beg"), sym("i64"), [sym("-"), sym("sfp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                              [sym("s_end"), sym("i64"), [sym("-"), sym("sfp"), 8n]]
                            ],
                            [
                              sym("call-void"),
                              "rt_gc_scan_range",
                              sym("s_beg"),
                              sym("s_end"),
                              sym("from_s"),
                              sym("from_e"),
                              sym("to_slot")
                            ]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("sfp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sfp")], 0n]]
                    ]
                  ],
                  [sym("set!"), sym("seg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 0n]]
                ]
              ],
              [
                sym("call-void"),
                "rt_gc_scan_range",
                [sym("+"), sym("tc"), 232n],
                [sym("+"), sym("tc"), 264n],
                sym("from_s"),
                sym("from_e"),
                sym("to_slot")
              ],
              [
                sym("call-void"),
                "rt_gc_scan_range",
                [sym("+"), sym("tc"), 65480n],
                [sym("+"), sym("tc"), 65488n],
                sym("from_s"),
                sym("from_e"),
                sym("to_slot")
              ],
              [
                sym("let"),
                [
                  [
                    sym("jrs"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
                  ],
                  [
                    sym("jre"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("jrs"), 0n], [sym("u<"), sym("jrs"), sym("jre")]],
                  [
                    sym("call-void"),
                    "rt_gc_scan_range",
                    sym("jrs"),
                    sym("jre"),
                    sym("from_s"),
                    sym("from_e"),
                    sym("to_slot")
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
                [
                  sym("if"),
                  [sym(">"), sym("eargc"), 0n],
                  [
                    sym("call-void"),
                    "rt_gc_scan_range",
                    [sym("+"), sym("tc"), 512n],
                    [sym("+"), sym("tc"), [sym("+"), 512n, [sym("*"), sym("eargc"), 8n]]],
                    sym("from_s"),
                    sym("from_e"),
                    sym("to_slot")
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("scan"), sym("i64"), sym("to_s")]],
                [
                  sym("while"),
                  [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]],
                  [
                    sym("set!"),
                    sym("scan"),
                    [sym("call"), "rt_gc_scan_obj", sym("scan"), sym("from_s"), sym("from_e"), sym("to_slot")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_gc_sweep_syms", sym("tc"), sym("from_s"), sym("from_e")]
            ]
          ],
          [
            sym("let"),
            [[sym("new_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]]],
            [sym("tc-store"), sym("nursery-start"), sym("to_s")],
            [sym("tc-store"), sym("nursery-end"), sym("to_e")],
            [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("to_e"), sym("to_s")]],
            [sym("tc-store"), sym("old-alt-start"), sym("from_s")],
            [sym("tc-store"), sym("old-alt-end"), sym("from_e")],
            [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1n]],
            [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_hp"), sym("to_s")]],
            [sym("hp-set"), sym("new_hp")],
            [sym("hl-set"), sym("to_e")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_grow_for",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cur_s"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("cur_e"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
          [
            sym("live"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("cur_s"), 0n], [sym("u>="), sym("cur_hp"), sym("cur_s")]],
              [sym("-"), sym("cur_hp"), sym("cur_s")],
              0n
            ]
          ],
          [sym("need"), sym("i64"), [sym("+"), sym("live"), sym("nbytes")]],
          [
            sym("cur_sz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("cur_s"), 0n], [sym("u>"), sym("cur_e"), sym("cur_s")]],
              [sym("-"), sym("cur_e"), sym("cur_s")],
              65536n
            ]
          ],
          [sym("new_sz"), sym("i64"), [sym("if"), [sym("u<"), sym("cur_sz"), 65536n], 65536n, sym("cur_sz")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("new_sz"), sym("need")],
          [
            sym("if"),
            [sym("u>="), sym("new_sz"), 2147483648n],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
          ],
          [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1n]]
        ],
        [
          sym("let"),
          [
            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("alt_s"), 0n], [sym("u>"), sym("alt_e"), sym("alt_s")]],
            [
              sym("progn"),
              [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
              [sym("tc-store"), sym("old-alt-start"), 0n],
              [sym("tc-store"), sym("old-alt-end"), 0n]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("new_sz"), 3n, 34n, -1n, 0n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
          ],
          [
            sym("if"),
            [sym("=="), sym("cur_s"), 0n],
            [
              sym("progn"),
              [sym("tc-store"), sym("nursery-start"), sym("m")],
              [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("m"), sym("new_sz")]],
              [sym("tc-store"), sym("nursery-size"), sym("new_sz")],
              [sym("hp-set"), sym("m")],
              [sym("hl-set"), [sym("+"), sym("m"), sym("new_sz")]]
            ],
            [
              sym("progn"),
              [sym("tc-store"), sym("old-alt-start"), sym("m")],
              [sym("tc-store"), sym("old-alt-end"), [sym("+"), sym("m"), sym("new_sz")]],
              [sym("call-void"), "rt_gc_entry"]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Returns M4a core fixnum/variadic arithmetic, bitwise fx* ops, comparisons, eq, and type predicate routines. */
export function xaAirRtCoreNumRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_add2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("+"), sym("wa"), sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_sub2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("-"), sym("wa"), sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_mul2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("*"), [sym("sar"), sym("wa"), 3n], sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_div2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("wb"), 0n],
          [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3n]],
            [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
            [sym("q"), sym("i64"), [sym("sdiv"), sym("ax"), sym("bx")]],
            [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("r"), 0n], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0n]],
            [sym("set!"), sym("q"), [sym("-"), sym("q"), 1n]]
          ],
          [sym("ret"), [sym("i64->val"), [sym("shl"), sym("q"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_mod2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("wb"), 0n],
          [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("ax"), sym("i64"), [sym("sar"), sym("wa"), 3n]],
            [sym("bx"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
            [sym("r"), sym("i64"), [sym("srem"), sym("ax"), sym("bx")]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("r"), 0n], [sym("<"), [sym("xor"), sym("r"), sym("bx")], 0n]],
            [sym("set!"), sym("r"), [sym("+"), sym("r"), sym("bx")]]
          ],
          [sym("ret"), [sym("i64->val"), [sym("shl"), sym("r"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_lt",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("if"), [sym("<"), sym("wa"), sym("wb")], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_gt",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("if"), [sym(">"), sym("wa"), sym("wb")], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_le",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("if"), [sym("<="), sym("wa"), sym("wb")], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_ge",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("if"), [sym(">="), sym("wa"), sym("wb")], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_num_eq",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("wa"), sym("wb")], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_fx_add",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_add2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_sub",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_mul",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_div",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_div2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_mod",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_mod2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_lt",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_lt", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_gt",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_gt", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_le",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_le", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_ge",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_ge", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fx_eq",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_num_eq", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_b_fxand",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [sym("ret"), [sym("i64->val"), [sym("and"), sym("wa"), sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_fxor",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("wa"), sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_fxxor",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [sym("ret"), [sym("i64->val"), [sym("xor"), sym("wa"), sym("wb")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_fxshl",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), sym("wa"), [sym("sar"), sym("wb"), 3n]]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_fxshr",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [
          sym("ret"),
          [
            sym("i64->val"),
            [sym("shl"), [sym("sar"), [sym("sar"), sym("wa"), 3n], [sym("sar"), sym("wb"), 3n]], 3n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_numberp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7n]]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
            [sym("true")],
            [null]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_null",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), [sym("entry"), "rt_b_not"]],
      [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("x")], 7n], [sym("true")], [null]]]
    ],
    [
      sym("routine"),
      "rt_b_pairp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 1n], [sym("true")], [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_symbolp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 3n], [sym("true")], [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_stringp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 2n], [sym("true")], [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_functionp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 4n], [sym("true")], [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vecp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
        [
          sym("let"),
          [
            [
              sym("sub"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
            ]
          ],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 120n],
                [sym("=="), sym("sub"), 152n]
              ],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_eq",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("if"),
          [sym("=="), [sym("val->i64"), sym("a")], [sym("val->i64"), sym("b")]],
          [sym("true")],
          [null]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_variadic_arg",
      [[sym("args"), sym("val")], [sym("argv"), sym("i64")], [sym("i"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("val->i64"), sym("args")], 7n],
        [sym("ret"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]
      ],
      [
        sym("ret"),
        [
          sym("loadx"),
          sym("val"),
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("args")], 5n]],
          sym("i"),
          8n,
          16n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_variadic_f64p",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), 0n]],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              216n
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_add",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("acc"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), [sym("loadx"), sym("val"), sym("argv"), sym("i"), 8n, 0n]]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("w"), 7n], 0n],
              [sym("tailcall"), "rt_variadic_add", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
            ],
            [
              sym("let"),
              [[sym("s"), sym("i64"), [sym("+"), sym("acc"), sym("w")]]],
              [
                sym("if"),
                [sym("<"), [sym("and"), [sym("xor"), sym("s"), sym("acc")], [sym("xor"), sym("s"), sym("w")]], 0n],
                [sym("tailcall"), "rt_variadic_add", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
              ],
              [sym("set!"), sym("acc"), sym("s")],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [sym("ret"), [sym("i64->val"), sym("acc")]]
      ]
    ],
    [
      sym("routine"),
      "rt_variadic_add",
      [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("av"), sym("i64"), sym("argv")],
          [sym("acc"), sym("val"), [sym("i64->val"), 0n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym(">="), sym("argc"), 2n],
          [
            sym("let"),
            [
              [sym("a0"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0n]],
              [sym("a1"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a0")], 0n],
                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a1")], 0n]
              ],
              [
                sym("let"),
                [
                  [sym("facc"), sym("val"), [sym("call"), "rt_add2", sym("a0"), sym("a1")]],
                  [sym("j"), sym("i64"), 2n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("j"), sym("argc")],
                  [
                    sym("let"),
                    [[sym("fe"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_variadic_f64p", sym("fe")], 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("fe")]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [sym("set!"), sym("facc"), [sym("call"), "rt_add2", sym("facc"), sym("fe")]],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                  ]
                ],
                [sym("ret"), sym("facc")]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let"),
            [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
            [sym("set!"), sym("acc"), [sym("call"), "rt_add2", sym("acc"), sym("elem")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_mul",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_variadic_mul", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
    ],
    [
      sym("routine"),
      "rt_variadic_mul",
      [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("av"), sym("i64"), sym("argv")],
          [sym("acc"), sym("val"), [sym("i64->val"), 8n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym(">="), sym("argc"), 2n],
          [
            sym("let"),
            [
              [sym("a0"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 0n]],
              [sym("a1"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), 1n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a0")], 0n],
                [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a1")], 0n]
              ],
              [
                sym("let"),
                [
                  [sym("facc"), sym("val"), [sym("call"), "rt_mul2", sym("a0"), sym("a1")]],
                  [sym("j"), sym("i64"), 2n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("j"), sym("argc")],
                  [
                    sym("let"),
                    [[sym("fe"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_variadic_f64p", sym("fe")], 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("fe")]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [sym("set!"), sym("facc"), [sym("call"), "rt_mul2", sym("facc"), sym("fe")]],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                  ]
                ],
                [sym("ret"), sym("facc")]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let"),
            [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
            [sym("set!"), sym("acc"), [sym("call"), "rt_mul2", sym("acc"), sym("elem")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sub",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("<"), sym("argc"), 1n],
        [sym("progn"), [sym("call-void"), "rt_err_arity"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [sym("first"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0n, 8n, 0n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("argc"), 1n],
          [sym("tailcall"), "rt_sub2", [sym("i64->val"), 0n], sym("first")]
        ],
        [
          sym("let"),
          [
            [sym("acc"), sym("val"), sym("first")],
            [sym("f64_fold"), sym("i64"), 0n],
            [sym("i"), sym("i64"), 1n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym(">="), sym("argc"), 3n],
              [sym("!="), [sym("call"), "rt_variadic_f64p", sym("first")], 0n]
            ],
            [
              sym("set!"),
              sym("f64_fold"),
              [
                sym("call"),
                "rt_variadic_f64p",
                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1n, 8n, 0n]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("argc")],
            [
              sym("let"),
              [
                [
                  sym("elem"),
                  sym("val"),
                  [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("f64_fold"), 0n],
                  [sym("=="), [sym("call"), "rt_variadic_f64p", sym("elem")], 0n]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("elem")]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("set!"), sym("acc"), [sym("call"), "rt_sub2", sym("acc"), sym("elem")]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret"), sym("acc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_add2_fold",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0n],
          [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0n]
        ],
        [
          sym("progn"),
          [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
          [sym("ret"), [null]]
        ]
      ],
      [sym("tailcall"), "rt_add2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_sub2_fold",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0n],
          [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0n]
        ],
        [
          sym("progn"),
          [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
          [sym("ret"), [null]]
        ]
      ],
      [sym("tailcall"), "rt_sub2", sym("a"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_mul2_fold",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), [sym("call"), "rt_variadic_f64p", sym("a")], 0n],
          [sym("=="), [sym("call"), "rt_variadic_f64p", sym("b")], 0n]
        ],
        [
          sym("progn"),
          [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_f64"], [sym("val->i64"), sym("b")]],
          [sym("ret"), [null]]
        ]
      ],
      [sym("tailcall"), "rt_mul2", sym("a"), sym("b")]
    ]
  ];
}

/** Returns M4a core pair/list routines (cons, car, cdr, length, nth, elt, reverse, list, append, equal). */
export function xaAirRtCoreListRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_cons_slow",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
        [sym("store"), sym("val"), sym("pp"), 8n, sym("a")],
        [sym("store"), sym("val"), sym("pp"), 16n, sym("b")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 1n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_cons",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24n]]],
        [
          sym("if"),
          [sym("u<="), sym("nxt"), [sym("hl-get")]],
          [
            sym("progn"),
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
              [sym("store"), sym("val"), sym("pp"), 8n, sym("a")],
              [sym("store"), sym("val"), sym("pp"), 16n, sym("b")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 1n]]]
            ]
          ],
          [sym("tailcall"), "rt_cons_slow", sym("a"), sym("b")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_car",
      [[sym("p"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_err_pair_val"]],
        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 8n]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_cdr",
      [[sym("p"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_err_pair_val"]],
        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 16n]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_length",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n], 3n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("ret"),
                [
                  sym("fix-word"),
                  [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n], 3n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n]]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_length_slow", sym("v")]
        ],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), sym("w")], [sym("cnt"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
            [
              sym("set!"),
              sym("cur"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
            ]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cnt"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_length_slow",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("val->i64"), sym("v")]], [sym("cnt"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
          [sym("if"), [sym("=="), [sym("and"), sym("cnt"), 63n], 0n], [sym("call-void"), "rt_sb_charge", 1n]],
          [
            sym("set!"),
            sym("cur"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
          ]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cnt"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_nth",
      [[sym("idx"), sym("val")], [sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("tailcall"), "rt_nth_slow", sym("idx"), sym("lst")]
        ],
        [
          sym("let"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("ret"), [null]]],
          [
            sym("while"),
            [sym(">"), sym("i"), 0n],
            [sym("if"), [sym("!="), [sym("and"), sym("cur"), 7n], 1n], [sym("ret"), [null]]],
            [
              sym("set!"),
              sym("cur"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
            ],
            [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]]
          ],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_nth_slow",
      [[sym("idx"), sym("val")], [sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("while"),
              [sym("and"), [sym(">"), sym("i"), 0n], [sym("=="), [sym("and"), sym("cur"), 7n], 1n]],
              [sym("if"), [sym("=="), [sym("and"), sym("i"), 63n], 0n], [sym("call-void"), "rt_sb_charge", 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
              ],
              [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
            ],
            [
              sym("while"),
              [sym("and"), [sym(">"), sym("i"), 0n], [sym("=="), [sym("and"), sym("cur"), 7n], 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
              ],
              [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]],
            [sym("ret"), [null]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_elt",
      [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("idx")], 7n], 0n],
        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [sym("tailcall"), "rt_b_string_ref", sym("col"), sym("idx")]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("hdr"), 248n], 104n],
              [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
            ]
          ]
        ],
        [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
      ]
    ],
    [
      sym("routine"),
      "rt_reverse_slow",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_reverse_onto", sym("lst"), [null]]
    ],
    [
      sym("routine"),
      "rt_reverse_onto",
      [[sym("lst"), sym("val")], [sym("acc"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("lst")],
          [sym("out"), sym("val"), sym("acc")],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
        ],
        [sym("if"), [sym("=="), sym("sb"), 2n], [sym("call-void"), "rt_sandbox_tick"]],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [sym("if"), [sym("=="), sym("sb"), 2n], [sym("call-void"), "rt_sandbox_tick"]],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ],
              [
                sym("tl"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
              ]
            ],
            [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("hd"), sym("out")]],
            [sym("set!"), sym("cur"), sym("tl")]
          ]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_reverse",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_reverse_onto", sym("lst"), [null]]
      ],
      [
        sym("let"),
        [[sym("c"), sym("i64"), [sym("val->i64"), sym("lst")]]],
        [sym("if"), [sym("!="), [sym("and"), [sym("-"), sym("c"), 1n], 7n], 0n], [sym("ret"), [null]]],
        [
          sym("let*"),
          [
            [sym("cur0"), sym("i64"), [sym("hp-get")]],
            [sym("nxt0"), sym("i64"), [sym("+"), sym("cur0"), 24n]]
          ],
          [
            sym("if"),
            [sym("u>"), sym("nxt0"), [sym("hl-get")]],
            [sym("tailcall"), "rt_reverse_onto", sym("lst"), [null]]
          ],
          [sym("hp-set"), sym("nxt0")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur0")], 0n, 6152n],
          [
            sym("store"),
            sym("val"),
            [sym("i64->ptr"), sym("cur0")],
            8n,
            [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur0")], 16n, 7n]
        ],
        [
          sym("set!"),
          sym("c"),
          [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15n]]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("-"), sym("c"), 1n], 7n], 0n],
          [
            sym("let*"),
            [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 24n]]],
            [
              sym("if"),
              [sym("u>"), sym("nxt"), [sym("hl-get")]],
              [
                sym("tailcall"),
                "rt_reverse_onto",
                [sym("i64->val"), sym("c")],
                [sym("i64->val"), [sym("-"), sym("cur"), 23n]]
              ]
            ],
            [sym("hp-set"), sym("nxt")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, 6152n],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), sym("cur")],
              8n,
              [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n, [sym("-"), sym("cur"), 23n]],
            [
              sym("set!"),
              sym("c"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15n]]
            ]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("-"), [sym("hp-get")], 23n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_list",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("argc"), 0n], [sym("ret"), [null]]],
      [
        sym("if"),
        [sym("<="), sym("argc"), 33554432n],
        [
          sym("let*"),
          [
            [sym("totb"), sym("i64"), [sym("*"), sym("argc"), 24n]],
            [sym("hp0"), sym("i64"), [sym("hp-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
          ],
          [
            sym("if"),
            [sym("u<="), sym("nxt"), [sym("hl-get")]],
            [
              sym("progn"),
              [sym("hp-set"), sym("nxt")],
              [
                sym("let"),
                [
                  [sym("wp"), sym("i64"), sym("hp0")],
                  [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                  [sym("last"), sym("i64"), [sym("-"), sym("argc"), 1n]],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("last")],
                  [
                    sym("let"),
                    [[sym("nwp"), sym("i64"), [sym("+"), sym("wp"), 24n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n, 6152n],
                    [
                      sym("store"),
                      sym("val"),
                      [sym("i64->ptr"), sym("wp")],
                      8n,
                      [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 16n, [sym("or"), sym("nwp"), 1n]],
                    [sym("set!"), sym("wp"), sym("nwp")],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 0n, 6152n],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), sym("wp")],
                  8n,
                  [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("last"), 8n, 0n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wp")], 16n, 7n],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 1n]]]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_variadic_list", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
    ],
    [
      sym("routine"),
      "rt_variadic_list",
      [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("av"), sym("i64"), sym("argv")],
          [sym("acc"), sym("val"), [null]],
          [sym("i"), sym("i64"), [sym("-"), sym("argc"), 1n]]
        ],
        [
          sym("while"),
          [sym(">="), sym("i"), 0n],
          [
            sym("let"),
            [[sym("elem"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("elem"), sym("acc")]],
            [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_append",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_variadic_append", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
    ],
    [
      sym("routine"),
      "rt_variadic_append",
      [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("argc"), 0n], [sym("ret"), [null]]],
      [
        sym("if"),
        [sym("=="), sym("argc"), 1n],
        [sym("ret"), [sym("call"), "rt_variadic_arg", sym("args"), sym("argv"), 0n]]
      ],
      [
        sym("let"),
        [[sym("av"), sym("i64"), sym("argv")], [sym("lim"), sym("i64"), [sym("-"), sym("argc"), 1n]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("val->i64"), sym("args")], 7n],
            [sym("!="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), 0n], [sym("i0"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("and"), [sym("<"), sym("i0"), sym("lim")], [sym("<="), sym("n"), 33554432n]],
              [
                sym("let"),
                [
                  [
                    sym("c0"),
                    sym("i64"),
                    [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i0"), 8n, 0n]]
                  ]
                ],
                [
                  sym("while"),
                  [sym("and"), [sym("=="), [sym("and"), sym("c0"), 7n], 1n], [sym("<="), sym("n"), 33554432n]],
                  [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
                  [
                    sym("set!"),
                    sym("c0"),
                    [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("c0"), 1n]], 16n]]
                  ]
                ]
              ],
              [sym("set!"), sym("i0"), [sym("+"), sym("i0"), 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 0n],
              [sym("ret"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("lim"), 8n, 0n]]
            ],
            [
              sym("if"),
              [sym("<="), sym("n"), 33554432n],
              [
                sym("let*"),
                [
                  [sym("totb"), sym("i64"), [sym("*"), sym("n"), 24n]],
                  [sym("hp0"), sym("i64"), [sym("hp-get")]],
                  [sym("hlim"), sym("i64"), [sym("hl-get")]],
                  [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("u>="), sym("nxt"), sym("hp0")], [sym("u<="), sym("nxt"), sym("hlim")]],
                  [
                    sym("progn"),
                    [sym("hp-set"), sym("nxt")],
                    [
                      sym("let"),
                      [[sym("wp"), sym("i64"), sym("hp0")], [sym("i1"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("i1"), sym("lim")],
                        [
                          sym("let"),
                          [
                            [
                              sym("c1"),
                              sym("i64"),
                              [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i1"), 8n, 0n]]
                            ]
                          ],
                          [
                            sym("while"),
                            [sym("=="), [sym("and"), sym("c1"), 7n], 1n],
                            [
                              sym("let*"),
                              [
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("c1"), 1n]]],
                                [sym("hd"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                                [sym("tl"), sym("i64"), [sym("val->i64"), [sym("load"), sym("val"), sym("cp"), 16n]]],
                                [sym("wpp"), sym("ptr"), [sym("i64->ptr"), sym("wp")]],
                                [sym("nwp"), sym("i64"), [sym("+"), sym("wp"), 24n]]
                              ],
                              [sym("store"), sym("i64"), sym("wpp"), 0n, 6152n],
                              [sym("store"), sym("val"), sym("wpp"), 8n, sym("hd")],
                              [sym("store"), sym("val"), sym("wpp"), 16n, [sym("i64->val"), [sym("or"), sym("nwp"), 1n]]],
                              [sym("set!"), sym("wp"), sym("nwp")],
                              [sym("set!"), sym("c1"), sym("tl")]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("i1"), [sym("+"), sym("i1"), 1n]]
                      ],
                      [
                        sym("store"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), sym("wp"), 24n]],
                        16n,
                        [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("lim"), 8n, 0n]
                      ],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 1n]]]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("head"), sym("val"), [null]], [sym("tail"), sym("val"), [null]], [sym("i"), sym("i64"), 0n]],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("args")], 7n],
            [
              sym("let"),
              [[sym("j"), sym("i64"), [sym("-"), sym("lim"), 1n]]],
              [
                sym("while"),
                [sym(">="), sym("j"), 0n],
                [
                  sym("let"),
                  [[sym("arg"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), [sym("val->i64"), sym("arg")], 7n],
                      [sym("!="), [sym("and"), [sym("val->i64"), sym("arg")], 7n], 1n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("call-void"),
                        "rt_fatal_str",
                        [
                          sym("call"),
                          "rt_str_append2",
                          [
                            sym("call"),
                            "rt_str_append2",
                            [sym("data"), "rt_d_msg_append_arg"],
                            [sym("call"), "rt_type_name", sym("arg")]
                          ],
                          [sym("data"), "rt_d_nl"]
                        ]
                      ],
                      [sym("ret"), [null]]
                    ]
                  ]
                ],
                [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("lim")],
            [
              sym("let"),
              [[sym("cur"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]]],
              [
                sym("while"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
                [
                  sym("let*"),
                  [
                    [sym("cp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]],
                    [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cp")], 8n]],
                    [sym("nxt"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cp")], 16n]],
                    [sym("node"), sym("val"), [sym("call"), "rt_b_cons", sym("hd"), [null]]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("tail")], 7n],
                    [sym("progn"), [sym("set!"), sym("head"), sym("node")], [sym("set!"), sym("tail"), sym("node")]],
                    [
                      sym("let"),
                      [[sym("slot"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tail")], 1n], 16n]]],
                      [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot")], 0n, sym("node")],
                      [sym("call-void"), "rt_rem_slot", sym("slot"), [sym("val->i64"), sym("node")]],
                      [sym("set!"), sym("tail"), sym("node")]
                    ]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("let"),
            [[sym("last"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("lim")]]],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("tail")], 7n],
              [sym("ret"), sym("last")],
              [
                sym("let"),
                [[sym("slot"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tail")], 1n], 16n]]],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot")], 0n, sym("last")],
                [sym("call-void"), "rt_rem_slot", sym("slot"), [sym("val->i64"), sym("last")]],
                [sym("ret"), sym("head")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_core_eq_self_kind",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), 2n]],
        [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [
              sym("sub"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 216n],
              [sym("=="), sym("sub"), 56n],
              [sym("=="), sym("sub"), 88n],
              [sym("=="), sym("sub"), 120n]
            ],
            [sym("ret"), 1n]
          ],
          [sym("if"), [sym("=="), sym("sub"), 104n], [sym("ret"), 2n]],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_core_nan_cand",
      [[sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), 1n]],
        [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
            [sym("sub"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("op"), 0n], 248n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 216n],
            [
              sym("let"),
              [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
              [sym("ret"), [sym("if"), [sym("f-ord"), sym("fv"), sym("fv")], 0n, 2n]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 56n],
              [sym("=="), sym("sub"), 88n],
              [sym("=="), sym("sub"), 104n],
              [sym("=="), sym("sub"), 120n]
            ],
            [sym("ret"), 1n]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_core_has_nan",
      [[sym("root_w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("v_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
          [sym("s_ptr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
          [sym("v_cap"), sym("i64"), 64n],
          [sym("v_len"), sym("i64"), 0n],
          [sym("s_cap"), sym("i64"), 64n],
          [sym("s_len"), sym("i64"), 0n],
          [sym("cur"), sym("i64"), sym("root_w")],
          [sym("res"), sym("i64"), 0n],
          [sym("zi"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("zi"), 64n],
          [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("zi"), 8n, 0n, 0n],
          [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), sym("cur"), 0n],
            [
              sym("progn"),
              [sym("if"), [sym("=="), sym("s_len"), 0n], [sym("break")]],
              [sym("set!"), sym("s_len"), [sym("-"), sym("s_len"), 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("mask"), sym("i64"), [sym("-"), sym("v_cap"), 1n]],
              [sym("hk"), sym("i64"), [sym("shr"), sym("cur"), 3n]],
              [
                sym("idx"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30n]], -7046029254386353131n],
                  sym("mask")
                ]
              ],
              [sym("seen"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [
                  [
                    sym("ek"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("ek"), sym("cur")],
                  [sym("progn"), [sym("set!"), sym("seen"), 1n], [sym("break")]]
                ],
                [sym("if"), [sym("=="), sym("ek"), 0n], [sym("break")]],
                [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("mask")]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("seen"), 0n],
              [sym("progn"), [sym("set!"), sym("cur"), 0n], [sym("continue")]]
            ],
            [
              sym("if"),
              [sym(">="), [sym("shl"), sym("v_len"), 1n], sym("v_cap")],
              [
                sym("let*"),
                [
                  [
                    sym("ncap"),
                    sym("i64"),
                    [sym("if"), [sym("=="), sym("v_cap"), 64n], 512n, [sym("shl"), sym("v_cap"), 1n]]
                  ],
                  [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3n]],
                  [sym("nv"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("nv"), 0n], [sym("u>"), sym("nv"), -4096n]],
                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                ],
                [
                  sym("let"),
                  [[sym("nmask"), sym("i64"), [sym("-"), sym("ncap"), 1n]], [sym("ri"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("ri"), sym("v_cap")],
                    [
                      sym("let"),
                      [
                        [
                          sym("ek"),
                          sym("i64"),
                          [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("ri"), 8n, 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("ek"), 0n],
                        [
                          sym("let*"),
                          [
                            [sym("rk"), sym("i64"), [sym("shr"), sym("ek"), 3n]],
                            [
                              sym("rj"),
                              sym("i64"),
                              [
                                sym("and"),
                                [sym("*"), [sym("xor"), sym("rk"), [sym("shr"), sym("rk"), 30n]], -7046029254386353131n],
                                sym("nmask")
                              ]
                            ]
                          ],
                          [
                            sym("while"),
                            [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8n, 0n], 0n],
                            [sym("set!"), sym("rj"), [sym("and"), [sym("+"), sym("rj"), 1n], sym("nmask")]]
                          ],
                          [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("rj"), 8n, 0n, sym("ek")]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("v_cap"), 64n],
                    [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3n]]
                  ],
                  [sym("set!"), sym("v_ptr"), sym("nv")],
                  [sym("set!"), sym("v_cap"), sym("ncap")],
                  [
                    sym("set!"),
                    sym("idx"),
                    [
                      sym("and"),
                      [sym("*"), [sym("xor"), sym("hk"), [sym("shr"), sym("hk"), 30n]], -7046029254386353131n],
                      sym("nmask")
                    ]
                  ],
                  [
                    sym("while"),
                    [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n], 0n],
                    [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("nmask")]]
                  ]
                ]
              ]
            ],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("v_ptr")], sym("idx"), 8n, 0n, sym("cur")],
            [sym("set!"), sym("v_len"), [sym("+"), sym("v_len"), 1n]]
          ],
          [
            sym("let"),
            [[sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7n]]],
            [
              sym("if"),
              [sym("=="), sym("tg"), 1n],
              [
                sym("let*"),
                [
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]]],
                  [sym("hd"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
                  [sym("tl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]],
                  [sym("hc"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("hd")]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("hc"), 2n],
                  [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("hc"), 1n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">="), sym("s_len"), sym("s_cap")],
                      [
                        sym("let*"),
                        [
                          [
                            sym("ncap"),
                            sym("i64"),
                            [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
                          ],
                          [
                            sym("ns"),
                            sym("i64"),
                            [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("ncap"), 3n], 3n, 34n, -1n, 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                          [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                        ],
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), sym("ns")],
                          [sym("i64->ptr"), sym("s_ptr")],
                          [sym("shl"), sym("s_len"), 3n]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("s_cap"), 64n],
                          [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3n]]
                        ],
                        [sym("set!"), sym("s_ptr"), sym("ns")],
                        [sym("set!"), sym("s_cap"), sym("ncap")]
                      ]
                    ],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n, sym("hd")],
                    [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1n]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("tc_c"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("tl")]]],
                  [
                    sym("if"),
                    [sym("=="), sym("tc_c"), 2n],
                    [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc_c"), 1n],
                    [sym("progn"), [sym("set!"), sym("cur"), sym("tl")], [sym("continue")]]
                  ]
                ],
                [sym("set!"), sym("cur"), 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("tg"), 5n],
              [
                sym("let*"),
                [
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5n]]],
                  [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
                  [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 216n],
                  [
                    sym("let"),
                    [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
                    [
                      sym("if"),
                      [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                      [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                    ],
                    [sym("set!"), sym("cur"), 0n],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 56n],
                  [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]], [sym("k"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("n")],
                      [
                        sym("let"),
                        [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]]],
                        [
                          sym("if"),
                          [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                          [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                        ]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                    [sym("set!"), sym("cur"), 0n],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 88n],
                  [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]], [sym("k"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("n")],
                      [
                        sym("let"),
                        [[sym("fv"), sym("f64"), [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4n, 16n]]]],
                        [
                          sym("if"),
                          [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                          [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                        ]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                    [sym("set!"), sym("cur"), 0n],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 120n],
                  [
                    sym("let"),
                    [
                      [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("n")],
                      [
                        sym("let"),
                        [[sym("fv"), sym("f64"), [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]]],
                        [
                          sym("if"),
                          [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                          [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                        ]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                    [sym("set!"), sym("cur"), 0n],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]], [sym("k"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("n")],
                      [
                        sym("let*"),
                        [
                          [sym("el"), sym("i64"), [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8n, 16n]],
                          [sym("ec"), sym("i64"), [sym("call"), "rt_core_nan_cand", sym("el")]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("ec"), 2n],
                          [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("ec"), 1n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym(">="), sym("s_len"), sym("s_cap")],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("ncap"),
                                    sym("i64"),
                                    [sym("if"), [sym("=="), sym("s_cap"), 64n], 512n, [sym("shl"), sym("s_cap"), 1n]]
                                  ],
                                  [
                                    sym("ns"),
                                    sym("i64"),
                                    [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("ncap"), 3n], 3n, 34n, -1n, 0n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ],
                                [
                                  sym("memcpy"),
                                  [sym("i64->ptr"), sym("ns")],
                                  [sym("i64->ptr"), sym("s_ptr")],
                                  [sym("shl"), sym("s_len"), 3n]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), sym("s_cap"), 64n],
                                  [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3n]]
                                ],
                                [sym("set!"), sym("s_ptr"), sym("ns")],
                                [sym("set!"), sym("s_cap"), sym("ncap")]
                              ]
                            ],
                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("s_ptr")], sym("s_len"), 8n, 0n, sym("el")],
                            [sym("set!"), sym("s_len"), [sym("+"), sym("s_len"), 1n]]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]],
                    [sym("set!"), sym("cur"), 0n],
                    [sym("continue")]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("v_cap"), 64n],
          [sym("sys-void"), sym("munmap"), sym("v_ptr"), [sym("shl"), sym("v_cap"), 3n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("s_cap"), 64n],
          [sym("sys-void"), sym("munmap"), sym("s_ptr"), [sym("shl"), sym("s_cap"), 3n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("res"), 4n],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
        ],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("routine"),
      "rt_equal_bool",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [[sym("ca"), sym("val"), sym("a")], [sym("cb"), sym("val"), sym("b")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [sym("wa"), sym("i64"), [sym("val->i64"), sym("ca")]],
              [sym("wb"), sym("i64"), [sym("val->i64"), sym("cb")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("wa"), sym("wb")],
              [
                sym("let"),
                [[sym("t0"), sym("i64"), [sym("and"), sym("wa"), 7n]]],
                [sym("if"), [sym("and"), [sym("!="), sym("t0"), 1n], [sym("!="), sym("t0"), 5n]], [sym("ret"), 1n]],
                [
                  sym("let"),
                  [[sym("sk"), sym("i64"), [sym("call"), "rt_core_eq_self_kind", sym("wa")]]],
                  [sym("if"), [sym("=="), sym("sk"), 0n], [sym("ret"), 1n]],
                  [
                    sym("if"),
                    [sym("=="), sym("sk"), 2n],
                    [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_core_has_nan", sym("wa")], 0n], 1n, 0n]]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]],
                [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7n]]
              ],
              [sym("if"), [sym("!="), sym("ta"), sym("tb")], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("ta"), 2n],
                [
                  sym("let*"),
                  [
                    [sym("oa"), sym("i64"), [sym("-"), sym("wa"), 2n]],
                    [sym("ob"), sym("i64"), [sym("-"), sym("wb"), 2n]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oa")], 8n]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n]]
                  ],
                  [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                  [
                    sym("let"),
                    [
                      [sym("pa"), sym("i64"), [sym("+"), sym("oa"), 16n]],
                      [sym("pb"), sym("i64"), [sym("+"), sym("ob"), 16n]],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("la"), 8n],
                      [
                        sym("progn"),
                        [
                          sym("while"),
                          [sym("<="), [sym("+"), sym("k"), 8n], sym("la")],
                          [
                            sym("if"),
                            [
                              sym("!="),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pa"), sym("k")]], 0n],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pb"), sym("k")]], 0n]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pa"), [sym("-"), sym("la"), 8n]]], 0n],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pb"), [sym("-"), sym("la"), 8n]]], 0n]
                          ],
                          [sym("ret"), 0n]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("la"), 4n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pa")], 0n]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pb")], 0n]]
                          ],
                          [sym("ret"), 0n]
                        ],
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("pa"), [sym("-"), sym("la"), 4n]]], 0n]
                            ],
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("pb"), [sym("-"), sym("la"), 4n]]], 0n]
                            ]
                          ],
                          [sym("ret"), 0n]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("la")],
                      [
                        sym("let"),
                        [
                          [sym("ba"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pa")], sym("k")]],
                          [sym("bb"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pb")], sym("k")]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("zext"), sym("i64"), sym("ba")], [sym("zext"), sym("i64"), sym("bb")]],
                          [sym("ret"), 0n]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ]
                    ]
                  ],
                  [sym("ret"), 1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 3n],
                [
                  sym("let"),
                  [
                    [sym("sa"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("ca")]],
                    [sym("sb"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("cb")]]
                  ],
                  [sym("tailcall"), "rt_equal_bool", sym("sa"), sym("sb")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 1n],
                [
                  sym("let*"),
                  [
                    [sym("ha"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wa"), 1n]], 8n]],
                    [sym("hb"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wb"), 1n]], 8n]]
                  ],
                  [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ha"), sym("hb")], 0n], [sym("ret"), 0n]],
                  [
                    sym("set!"),
                    sym("ca"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 1n]], 16n]
                  ],
                  [
                    sym("set!"),
                    sym("cb"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 1n]], 16n]
                  ],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ta"), 5n],
                [
                  sym("let*"),
                  [
                    [sym("pa_i"), sym("i64"), [sym("-"), sym("wa"), 5n]],
                    [sym("pb_i"), sym("i64"), [sym("-"), sym("wb"), 5n]],
                    [sym("ha"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 0n]],
                    [sym("hb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 0n]],
                    [sym("suba"), sym("i64"), [sym("and"), sym("ha"), 248n]],
                    [sym("subb"), sym("i64"), [sym("and"), sym("hb"), 248n]]
                  ],
                  [sym("if"), [sym("!="), sym("suba"), sym("subb")], [sym("ret"), 0n]],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 216n],
                    [
                      sym("ret"),
                      [
                        sym("if"),
                        [
                          sym("f=="),
                          [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], 8n],
                          [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], 8n]
                        ],
                        1n,
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 56n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("la")],
                          [
                            sym("if"),
                            [
                              sym("not"),
                              [
                                sym("f=="),
                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 8n, 16n],
                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 8n, 16n]
                              ]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 88n],
                    [
                      sym("let"),
                      [
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                        [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                      ],
                      [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("la")],
                          [
                            sym("if"),
                            [
                              sym("not"),
                              [
                                sym("f=="),
                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pa_i")], sym("k"), 4n, 16n]],
                                [sym("f32->f64"), [sym("loadx"), sym("f32"), [sym("i64->ptr"), sym("pb_i")], sym("k"), 4n, 16n]]
                              ]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("suba"), 120n],
                    [
                      sym("progn"),
                      [sym("if"), [sym("!="), sym("ha"), sym("hb")], [sym("ret"), 0n]],
                      [
                        sym("let"),
                        [
                          [sym("s0a"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                          [sym("s0b"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("val->i64"), sym("s0a")], [sym("val->i64"), sym("s0b")]],
                          [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_equal_bool", sym("s0a"), sym("s0b")], 0n],
                            [sym("ret"), 0n]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("ha"), 8n], 16n], 3n]],
                          [sym("k"), sym("i64"), 0n]
                        ],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("let"),
                            [
                              [sym("pa_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ca")], 5n]],
                              [sym("pb_c"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cb")], 5n]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("not"),
                                [
                                  sym("f=="),
                                  [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pa_c")], sym("k"), 8n, 16n],
                                  [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("pb_c")], sym("k"), 8n, 16n]
                                ]
                              ],
                              [sym("ret"), 0n]
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("ret"), 1n]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("suba"), 104n], [sym("ret"), 0n]],
                  [
                    sym("let"),
                    [
                      [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa_i")], 8n]],
                      [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pb_i")], 8n]]
                    ],
                    [sym("if"), [sym("!="), sym("la"), sym("lb")], [sym("ret"), 0n]],
                    [
                      sym("let"),
                      [[sym("k"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), sym("la")],
                        [
                          sym("let"),
                          [
                            [
                              sym("ea"),
                              sym("val"),
                              [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("ca")], 5n]],
                                sym("k"),
                                8n,
                                16n
                              ]
                            ],
                            [
                              sym("eb"),
                              sym("val"),
                              [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cb")], 5n]],
                                sym("k"),
                                8n,
                                16n
                              ]
                            ]
                          ],
                          [sym("if"), [sym("=="), [sym("call"), "rt_equal_bool", sym("ea"), sym("eb")], 0n], [sym("ret"), 0n]],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ]
                    ],
                    [sym("ret"), 1n]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_equal_slow",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_equal_bool", sym("a"), sym("b")], 0n],
          [sym("true")],
          [null]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_equal",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("wa"), sym("wb")],
          [
            sym("progn"),
            [sym("if"), [sym("!="), [sym("and"), sym("wa"), 3n], 1n], [sym("ret"), [sym("true")]]],
            [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("xor"), sym("wa"), sym("wb")], 7n], 0n],
          [sym("ret"), [null]]
        ],
        [
          sym("let"),
          [[sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]]],
          [
            sym("if"),
            [sym("=="), sym("ta"), 2n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
              ],
              [
                sym("let"),
                [[sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 6n]]],
                [
                  sym("if"),
                  [sym("!="), sym("la"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 6n]],
                  [sym("ret"), [null]]
                ],
                [sym("if"), [sym("=="), sym("la"), 0n], [sym("ret"), [sym("true")]]],
                [
                  sym("if"),
                  [sym("u<="), sym("la"), 8n],
                  [
                    sym("let"),
                    [
                      [
                        sym("diff"),
                        sym("i64"),
                        [
                          sym("xor"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14n]
                        ]
                      ],
                      [sym("mask"), sym("i64"), [sym("shr"), -1n, [sym("shl"), [sym("-"), 8n, sym("la")], 3n]]]
                    ],
                    [
                      sym("ret"),
                      [sym("if"), [sym("=="), [sym("and"), sym("diff"), sym("mask")], 0n], [sym("true")], [null]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<="), sym("la"), 16n],
                  [
                    sym("let"),
                    [
                      [
                        sym("d0"),
                        sym("i64"),
                        [
                          sym("xor"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14n]
                        ]
                      ],
                      [
                        sym("d1"),
                        sym("i64"),
                        [
                          sym("xor"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], 6n]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("if"), [sym("=="), [sym("or"), sym("d0"), sym("d1")], 0n], [sym("true")], [null]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<="), sym("la"), 32n],
                  [
                    sym("ret"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 14n]
                        ],
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 22n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 22n]
                        ],
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], -2n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], -2n]
                        ],
                        [
                          sym("=="),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("la")]], 6n]
                        ]
                      ],
                      [sym("true")],
                      [null]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 0n], [sym("lim"), sym("i64"), [sym("-"), sym("la"), 8n]]],
                  [
                    sym("while"),
                    [sym("u<"), sym("k"), sym("lim")],
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("k")]], 14n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("k")]], 14n]
                      ],
                      [sym("ret"), [null]]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [
                    sym("ret"),
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("lim")]], 14n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wb"), sym("lim")]], 14n]
                      ],
                      [sym("true")],
                      [null]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("if"), [sym("=="), [sym("and"), [sym("shr"), 98n, sym("ta")], 1n], 0n], [sym("ret"), [null]]],
          [sym("tailcall"), "rt_equal_slow", sym("a"), sym("b")]
        ]
      ]
    ]
  ];
}

/** Returns M4a core string allocation, indexing, concatenation, downcasing, symbol interning, and number/string conversions. */
export function xaAirRtCoreStrRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_str_alloc_slow",
      [[sym("nbytes"), sym("i64")], [sym("totb"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("nbytes")],
        [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_str_alloc",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), [sym("-"), sym("nbytes"), 1n], 67108863n],
        [
          sym("if"),
          [sym("=="), sym("nbytes"), 0n],
          [sym("ret"), [sym("data"), "rt_d_empty"]],
          [
            sym("if"),
            [sym("<"), sym("nbytes"), 0n],
            [sym("tailcall"), "rt_prim_oob_val"],
            [sym("tailcall"), "rt_err_str_big_val"]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 24n], -8n]],
          [sym("cur"), sym("i64"), [sym("hp-get")]],
          [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("nxt"), [sym("hl-get")]],
          [sym("tailcall"), "rt_str_alloc_slow", sym("nbytes"), sym("totb")]
        ],
        [sym("hp-set"), sym("nxt")],
        [
          sym("let"),
          [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("nbytes")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_alloc_any",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u<="), sym("nbytes"), 67108864n],
        [sym("tailcall"), "rt_str_alloc", sym("nbytes")]
      ],
      [sym("if"), [sym("u>"), sym("nbytes"), 536870888n], [sym("tailcall"), "rt_prim_oob_val"]],
      [
        sym("tailcall"),
        "rt_str_alloc_slow",
        sym("nbytes"),
        [sym("and"), [sym("+"), sym("nbytes"), 24n], -8n]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_length",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 2n], [sym("tailcall"), "rt_err_not_str_val"]],
        [
          sym("ret"),
          [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6n], 3n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_char_code_at",
      [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("slen")]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("b"),
                sym("i8"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], [sym("+"), 16n, sym("i")]]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_append2",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("!="),
            [
              sym("and"),
              [
                sym("or"),
                [sym("xor"), [sym("val->i64"), sym("a")], 2n],
                [sym("xor"), [sym("val->i64"), sym("b")], 2n]
              ],
              7n
            ],
            0n
          ],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        [sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
      ],
      [
        sym("let"),
        [
          [
            sym("la"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 6n]
          ],
          [
            sym("lb"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 6n]
          ]
        ],
        [sym("if"), [sym("=="), sym("la"), 0n], [sym("ret"), sym("b")]],
        [sym("if"), [sym("=="), sym("lb"), 0n], [sym("ret"), sym("a")]],
        [
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("+"), sym("la"), sym("lb")]],
            [sym("cur"), sym("i64"), [sym("hp-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24n], -8n]]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u>"), sym("n"), 67108864n], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
            [sym("tailcall"), "rt_str_append2_slow", sym("a"), sym("b")]
          ],
          [sym("hp-set"), sym("nxt")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("cur")],
            0n,
            [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8n], 16n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("n")],
          [
            sym("if"),
            [sym("u<="), sym("la"), 16n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u<"), sym("la"), 8n],
                [
                  sym("if"),
                  [sym("u<"), sym("la"), 4n],
                  [
                    sym("if"),
                    [sym("u<"), sym("la"), 2n],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("cur")],
                      16n,
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), sym("cur")],
                        16n,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                        14n,
                        [
                          sym("load"),
                          sym("i16"),
                          [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]],
                          12n
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("cur")],
                      16n,
                      [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14n]
                    ],
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                      12n,
                      [
                        sym("load"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]],
                        10n
                      ]
                    ]
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("cur")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("a")]], 14n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("cur"), sym("la")]],
                    8n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], sym("la")]], 6n]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("db"), sym("i64"), [sym("+"), sym("cur"), sym("la")]]],
                [
                  sym("if"),
                  [sym("u<="), sym("lb"), 16n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("u<"), sym("lb"), 8n],
                      [
                        sym("if"),
                        [sym("u<"), sym("lb"), 4n],
                        [
                          sym("if"),
                          [sym("u<"), sym("lb"), 2n],
                          [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("db")],
                            16n,
                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("store"),
                              sym("i16"),
                              [sym("i64->ptr"), sym("db")],
                              16n,
                              [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                            ],
                            [
                              sym("store"),
                              sym("i16"),
                              [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                              14n,
                              [
                                sym("load"),
                                sym("i16"),
                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]],
                                12n
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("progn"),
                          [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("db")],
                            16n,
                            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                          ],
                          [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                            12n,
                            [
                              sym("load"),
                              sym("i32"),
                              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]],
                              10n
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("db")],
                          16n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                          8n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 6n]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                  ]
                ],
                [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("db"), [sym("val->i64"), sym("b")], sym("lb")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("u<="), sym("lb"), 16n],
            [
              sym("let"),
              [[sym("db"), sym("i64"), [sym("+"), sym("cur"), sym("la")]]],
              [
                sym("if"),
                [sym("u<"), sym("lb"), 8n],
                [
                  sym("if"),
                  [sym("u<"), sym("lb"), 4n],
                  [
                    sym("if"),
                    [sym("u<"), sym("lb"), 2n],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("db")],
                      16n,
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), sym("db")],
                        16n,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                        14n,
                        [
                          sym("load"),
                          sym("i16"),
                          [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]],
                          12n
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("db")],
                      16n,
                      [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                    ],
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                      12n,
                      [
                        sym("load"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]],
                        10n
                      ]
                    ]
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("db")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("b")]], 14n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("db"), sym("lb")]],
                    8n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], sym("lb")]], 6n]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_str_fill_at", sym("cur"), sym("cur"), [sym("val->i64"), sym("a")], sym("la")]
            ]
          ],
          [
            sym("tailcall"),
            "rt_str_fill2",
            sym("cur"),
            [sym("val->i64"), sym("a")],
            sym("la"),
            [sym("val->i64"), sym("b")],
            sym("lb")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_fill2",
      [
        [sym("dst"), sym("i64")],
        [sym("wa"), sym("i64")],
        [sym("la"), sym("i64")],
        [sym("wb"), sym("i64")],
        [sym("lb"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>="), sym("la"), 64n],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]],
          [sym("i64->ptr"), [sym("+"), sym("wa"), 14n]],
          sym("la")
        ],
        [
          sym("let"),
          [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("la"), 8n]]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("dst")],
            16n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 14n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("la")]],
            8n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("la")]], 6n]
          ],
          [
            sym("while"),
            [sym("u<"), sym("off"), sym("lim")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
              16n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wa"), sym("off")]], 14n]
            ],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
          ]
        ]
      ],
      [
        sym("tailcall"),
        "rt_str_fill_at",
        sym("dst"),
        [sym("+"), sym("dst"), sym("la")],
        sym("wb"),
        sym("lb")
      ]
    ],
    [
      sym("routine"),
      "rt_str_append2_slow",
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]],
            [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("la"), 0n],
            [sym("progn"), [sym("call-void"), "rt_sb_charge", 1n], [sym("ret"), sym("b")]]
          ],
          [
            sym("if"),
            [sym("=="), sym("lb"), 0n],
            [sym("progn"), [sym("call-void"), "rt_sb_charge", 1n], [sym("ret"), sym("a")]]
          ],
          [
            sym("call-void"),
            "rt_sb_charge",
            [sym("+"), 1n, [sym("shr"), [sym("+"), sym("la"), sym("lb")], 6n]]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("la"), sym("lb")]]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [sym("oa"), sym("i64"), [sym("-"), [sym("val->i64"), sym("a")], 2n]],
              [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("b")], 2n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("la"), 64n],
              [
                sym("let"),
                [
                  [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]]],
                  [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oa"), 16n]]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("k"), 8n], sym("la")],
                  [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("la")],
                  [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                [sym("i64->ptr"), [sym("+"), sym("oa"), 16n]],
                sym("la")
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("lb"), 64n],
              [
                sym("let"),
                [
                  [sym("db"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("la")]]],
                  [sym("sb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ob"), 16n]]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("k"), 8n], sym("lb")],
                  [sym("store"), sym("i64"), sym("db"), sym("k"), [sym("load"), sym("i64"), sym("sb"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("lb")],
                  [sym("store"), sym("i8"), sym("db"), sym("k"), [sym("load"), sym("i8"), sym("sb"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("la")]],
                [sym("i64->ptr"), [sym("+"), sym("ob"), 16n]],
                sym("lb")
              ]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_append",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_variadic_string_append", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
      ],
      [
        sym("let"),
        [[sym("tot"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let"),
            [
              [
                sym("ws"),
                sym("i64"),
                [sym("val->i64"), [sym("loadx"), sym("val"), sym("argv"), sym("i"), 8n, 0n]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
              [sym("tailcall"), "rt_variadic_string_append", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
            ],
            [
              sym("set!"),
              sym("tot"),
              [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("if"), [sym("=="), sym("tot"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("let*"),
          [
            [sym("cur"), sym("i64"), [sym("hp-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24n], -8n]]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u>"), sym("tot"), 67108864n], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
            [sym("tailcall"), "rt_variadic_string_append", [null], sym("argc"), [sym("ptr->i64"), sym("argv")]]
          ],
          [sym("hp-set"), sym("nxt")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("cur")],
            0n,
            [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8n], 16n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("tot")],
          [sym("tailcall"), "rt_str_append_fill", sym("cur"), sym("argc"), [sym("ptr->i64"), sym("argv")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_append_fill",
      [[sym("dst"), sym("i64")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("dw"), sym("i64"), sym("dst")], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let*"),
            [
              [
                sym("ws"),
                sym("i64"),
                [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]
              ],
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("n"), 0n],
              [
                sym("if"),
                [sym("u<="), sym("n"), 16n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("u<"), sym("n"), 8n],
                    [
                      sym("if"),
                      [sym("u<"), sym("n"), 4n],
                      [
                        sym("if"),
                        [sym("u<"), sym("n"), 2n],
                        [
                          sym("store"),
                          sym("i8"),
                          [sym("i64->ptr"), sym("dw")],
                          16n,
                          [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ws")], 14n]
                        ],
                        [
                          sym("progn"),
                          [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), sym("dw")],
                            16n,
                            [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ws")], 14n]
                          ],
                          [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                            14n,
                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 12n]
                          ]
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("dw")],
                          16n,
                          [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ws")], 14n]
                        ],
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                          12n,
                          [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 10n]
                        ]
                      ]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("dw")],
                        16n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 6n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("n")]]
                ],
                [
                  sym("let"),
                  [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("dw")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 14n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                    8n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("n")]], 6n]
                  ],
                  [
                    sym("while"),
                    [sym("u<"), sym("off"), sym("lim")],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                      16n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("off")]], 14n]
                    ],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                  ],
                  [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8n]]]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_variadic_string_append",
      [[sym("args"), sym("val")], [sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_sb_charge", [sym("+"), 1n, sym("argc")]],
      [
        sym("let"),
        [[sym("av"), sym("i64"), sym("argv")], [sym("tot"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let*"),
            [
              [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("i")]],
              [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym(">"), sym("argc"), 1030n],
                  [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_efs_sapp"], sym("ws")],
                  [sym("call-void"), "rt_err_not_str"]
                ],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("set!"),
              sym("tot"),
              [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("if"), [sym("=="), sym("tot"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("call-void"),
          "rt_sb_charge",
          [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864n], 67108864n, sym("tot")], 6n]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
            [sym("dst_off"), sym("i64"), 0n],
            [sym("j"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("argc")],
            [
              sym("let*"),
              [
                [sym("s"), sym("val"), [sym("call"), "rt_variadic_arg", sym("args"), sym("av"), sym("j")]],
                [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
              ],
              [
                sym("if"),
                [sym(">"), sym("slen"), 0n],
                [
                  sym("if"),
                  [sym("<"), sym("slen"), 64n],
                  [
                    sym("let"),
                    [
                      [sym("da"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("dst_off")]]],
                      [sym("sa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]]],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<="), [sym("+"), sym("k"), 8n], sym("slen")],
                      [sym("store"), sym("i64"), sym("da"), sym("k"), [sym("load"), sym("i64"), sym("sa"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("slen")],
                      [sym("store"), sym("i8"), sym("da"), sym("k"), [sym("load"), sym("i8"), sym("sa"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("dst_off")]],
                    [sym("i64->ptr"), [sym("+"), sym("os"), 16n]],
                    sym("slen")
                  ]
                ]
              ],
              [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("slen")]],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_join",
      [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("sep")], 7n], 2n],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
      ],
      [
        sym("let"),
        [
          [sym("c"), sym("i64"), [sym("val->i64"), sym("lst")]],
          [sym("cnt"), sym("i64"), 0n],
          [sym("sum"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), sym("c"), 7n], 1n],
          [
            sym("let"),
            [
              [
                sym("we"),
                sym("i64"),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7n]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("we"), 7n], 2n],
              [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
            ],
            [
              sym("set!"),
              sym("sum"),
              [sym("+"), sym("sum"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6n]]
            ],
            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
            [
              sym("set!"),
              sym("c"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("c"), 7n],
          [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("if"),
          [sym("=="), sym("cnt"), 1n],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("lst")]], 7n]]
        ],
        [
          sym("let"),
          [
            [
              sym("tot"),
              sym("i64"),
              [
                sym("+"),
                sym("sum"),
                [
                  sym("*"),
                  [sym("-"), sym("cnt"), 1n],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6n]
                ]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("tot"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("let*"),
            [
              [sym("cur"), sym("i64"), [sym("hp-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("tot"), 24n], -8n]]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("u>"), sym("tot"), 67108864n], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              [sym("tailcall"), "rt_string_join_slow", sym("lst"), sym("sep")]
            ],
            [sym("hp-set"), sym("nxt")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("cur")],
              0n,
              [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8n], 16n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("tot")],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sep")]], 6n], 0n],
              [sym("tailcall"), "rt_str_join_fill0", sym("cur"), [sym("val->i64"), sym("lst")]]
            ],
            [
              sym("tailcall"),
              "rt_str_join_fill",
              sym("cur"),
              [sym("val->i64"), sym("lst")],
              [sym("val->i64"), sym("sep")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_join_fill0",
      [[sym("dst"), sym("i64")], [sym("c"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
          [sym("cv"), sym("val"), [sym("i64->val"), sym("c")]]
        ],
        [
          sym("while"),
          [sym("!="), [sym("val->i64"), sym("cv")], 7n],
          [
            sym("let"),
            [[sym("wv"), sym("val"), [sym("load"), sym("val"), sym("cv"), 7n]]],
            [
              sym("if"),
              [sym("u<="), [sym("load"), sym("i64"), sym("wv"), 6n], 16n],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("wv"), 6n]]],
                [
                  sym("if"),
                  [sym("!="), sym("n"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("u<"), sym("n"), 8n],
                      [
                        sym("if"),
                        [sym("u<"), sym("n"), 4n],
                        [
                          sym("if"),
                          [sym("u<"), sym("n"), 2n],
                          [sym("store"), sym("i8"), sym("dp"), 16n, [sym("load"), sym("i8"), sym("wv"), 14n]],
                          [
                            sym("progn"),
                            [sym("store"), sym("i16"), sym("dp"), 16n, [sym("load"), sym("i16"), sym("wv"), 14n]],
                            [
                              sym("store"),
                              sym("i16"),
                              [sym("ptr+"), sym("dp"), sym("n")],
                              14n,
                              [
                                sym("load"),
                                sym("i16"),
                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]],
                                12n
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("store"), sym("i32"), sym("dp"), 16n, [sym("load"), sym("i32"), sym("wv"), 14n]],
                          [
                            sym("store"),
                            sym("i32"),
                            [sym("ptr+"), sym("dp"), sym("n")],
                            12n,
                            [
                              sym("load"),
                              sym("i32"),
                              [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]],
                              10n
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("wv"), 14n]],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("ptr+"), sym("dp"), sym("n")],
                          8n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 6n]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), sym("n")]]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("wv"), 6n]],
                  [sym("off"), sym("i64"), 8n],
                  [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]
                ],
                [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("wv"), 14n]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("ptr+"), sym("dp"), sym("n")],
                  8n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("n")]], 6n]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("off"), sym("lim")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("ptr+"), sym("dp"), sym("off")],
                    16n,
                    [
                      sym("load"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("wv")], sym("off")]],
                      14n
                    ]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                ],
                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), [sym("+"), sym("lim"), 8n]]]
              ]
            ]
          ],
          [sym("set!"), sym("cv"), [sym("load"), sym("val"), sym("cv"), 15n]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_str_join_fill",
      [[sym("dst"), sym("i64")], [sym("c"), sym("i64")], [sym("wsep"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("dw"), sym("i64"), sym("dst")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let*"),
            [
              [
                sym("we"),
                sym("i64"),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 7n]]
              ],
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 6n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("n"), 0n],
              [
                sym("if"),
                [sym("u<="), sym("n"), 16n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("u<"), sym("n"), 8n],
                    [
                      sym("if"),
                      [sym("u<"), sym("n"), 4n],
                      [
                        sym("if"),
                        [sym("u<"), sym("n"), 2n],
                        [
                          sym("store"),
                          sym("i8"),
                          [sym("i64->ptr"), sym("dw")],
                          16n,
                          [sym("load"), sym("i8"), [sym("i64->ptr"), sym("we")], 14n]
                        ],
                        [
                          sym("progn"),
                          [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), sym("dw")],
                            16n,
                            [sym("load"), sym("i16"), [sym("i64->ptr"), sym("we")], 14n]
                          ],
                          [
                            sym("store"),
                            sym("i16"),
                            [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                            14n,
                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 12n]
                          ]
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("dw")],
                          16n,
                          [sym("load"), sym("i32"), [sym("i64->ptr"), sym("we")], 14n]
                        ],
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                          12n,
                          [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 10n]
                        ]
                      ]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("dw")],
                        16n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 6n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("n")]]
                ],
                [
                  sym("let"),
                  [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("dw")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("we")], 14n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("n")]],
                    8n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("n")]], 6n]
                  ],
                  [
                    sym("while"),
                    [sym("u<"), sym("off"), sym("lim")],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                      16n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("we"), sym("off")]], 14n]
                    ],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                  ],
                  [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8n]]]
                ]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("c"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c")], 15n]]
          ],
          [sym("if"), [sym("=="), sym("c"), 7n], [sym("break")]],
          [
            sym("let"),
            [[sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 6n]]],
            [
              sym("if"),
              [sym("u<="), sym("sl"), 16n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("u<"), sym("sl"), 8n],
                  [
                    sym("if"),
                    [sym("u<"), sym("sl"), 4n],
                    [
                      sym("if"),
                      [sym("u<"), sym("sl"), 2n],
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("dw")],
                        16n,
                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("wsep")], 14n]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i16"),
                          [sym("i64->ptr"), sym("dw")],
                          16n,
                          [sym("load"), sym("i16"), [sym("i64->ptr"), sym("wsep")], 14n]
                        ],
                        [
                          sym("store"),
                          sym("i16"),
                          [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                          14n,
                          [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 12n]
                        ]
                      ]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("dw")],
                        16n,
                        [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wsep")], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                        12n,
                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 10n]
                      ]
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("dw")],
                      16n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 14n]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                      8n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 6n]
                    ]
                  ]
                ],
                [sym("set!"), sym("dw"), [sym("+"), sym("dw"), sym("sl")]]
              ],
              [
                sym("let"),
                [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("sl"), 8n]]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("dw")],
                  16n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wsep")], 14n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("dw"), sym("sl")]],
                  8n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("sl")]], 6n]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("off"), sym("lim")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("dw"), sym("off")]],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wsep"), sym("off")]], 14n]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                ],
                [sym("set!"), sym("dw"), [sym("+"), sym("dw"), [sym("+"), sym("lim"), 8n]]]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_string_join_slow",
      [[sym("lst"), sym("val")], [sym("sep"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wsep"), sym("i64"), [sym("val->i64"), sym("sep")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wsep"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [sym("call-void"), "rt_sb_charge", 1n],
        [
          sym("let"),
          [
            [sym("cur"), sym("val"), sym("lst")],
            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
            [sym("cnt"), sym("i64"), 0n],
            [sym("sum"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [sym("if"), [sym("=="), sym("sb"), 2n], [sym("call-void"), "rt_sb_charge", 1n]],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
                [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                [sym("we"), sym("i64"), [sym("val->i64"), sym("el")]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("we"), 7n], 2n],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("elen"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("we"), 2n]], 8n]
                  ]
                ],
                [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("elen")]],
                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
                [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("cur")], 7n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [sym("if"), [sym("=="), sym("cnt"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("if"),
            [sym("=="), sym("cnt"), 1n],
            [
              sym("ret"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("lst")], 1n]], 8n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("seplen"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sep")], 2n]], 8n]
              ],
              [
                sym("tot"),
                sym("i64"),
                [sym("+"), sym("sum"), [sym("*"), [sym("-"), sym("cnt"), 1n], sym("seplen")]]
              ]
            ],
            [sym("if"), [sym("=="), sym("tot"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("call-void"),
                "rt_sb_charge",
                [sym("shr"), [sym("if"), [sym("u>"), sym("tot"), 67108864n], 67108864n, sym("tot")], 6n]
              ]
            ],
            [
              sym("let"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                [sym("dst_off"), sym("i64"), 0n],
                [sym("c2"), sym("val"), sym("lst")],
                [sym("fst"), sym("i64"), 1n]
              ],
              [
                sym("while"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("c2")], 7n], 1n],
                [
                  sym("if"),
                  [sym("=="), sym("fst"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sep")], 2n]],
                      [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
                      [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("sl"), 0n],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("dst_off")]],
                        [sym("i64->ptr"), [sym("+"), sym("os"), 16n]],
                        sym("sl")
                      ]
                    ],
                    [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("sl")]]
                  ]
                ],
                [sym("set!"), sym("fst"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]]],
                    [sym("el"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                    [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                    [sym("oe"), sym("i64"), [sym("-"), [sym("val->i64"), sym("el")], 2n]],
                    [sym("el_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oe")], 8n]],
                    [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("el_len"), 0n],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16n], sym("dst_off")]],
                      [sym("i64->ptr"), [sym("+"), sym("oe"), 16n]],
                      sym("el_len")
                    ]
                  ],
                  [sym("set!"), sym("dst_off"), [sym("+"), sym("dst_off"), sym("el_len")]],
                  [sym("set!"), sym("c2"), sym("tl")]
                ]
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_substring",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("!="),
            [
              sym("and"),
              [
                sym("or"),
                [sym("xor"), [sym("val->i64"), sym("s")], 2n],
                [sym("or"), [sym("val->i64"), sym("start")], [sym("val->i64"), sym("end")]]
              ],
              7n
            ],
            0n
          ],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        [sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
      ],
      [
        sym("let*"),
        [
          [
            sym("slen"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6n]
          ],
          [sym("si"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("start")], 3n]],
          [sym("ei"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("end")], 3n]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("si"), sym("slen")],
          [
            sym("if"),
            [sym("<"), sym("si"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("si"), [sym("+"), sym("si"), sym("slen")]],
              [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), 0n]]
            ],
            [sym("set!"), sym("si"), sym("slen")]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("ei"), sym("slen")],
          [
            sym("if"),
            [sym("<"), sym("ei"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("ei"), [sym("+"), sym("ei"), sym("slen")]],
              [sym("if"), [sym("<"), sym("ei"), 0n], [sym("set!"), sym("ei"), 0n]]
            ],
            [sym("set!"), sym("ei"), sym("slen")]
          ]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("-"), sym("ei"), sym("si")]]],
          [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [sym("if"), [sym("=="), sym("n"), sym("slen")], [sym("ret"), sym("s")]],
          [
            sym("let*"),
            [
              [sym("cur"), sym("i64"), [sym("hp-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), [sym("and"), [sym("+"), sym("n"), 24n], -8n]]],
              [sym("w"), sym("i64"), [sym("+"), [sym("val->i64"), sym("s")], sym("si")]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("u>"), sym("n"), 67108864n], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
              [sym("tailcall"), "rt_substring_slow", sym("s"), sym("start"), sym("end")]
            ],
            [sym("hp-set"), sym("nxt")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("cur")],
              0n,
              [sym("or"), [sym("shl"), [sym("-"), sym("nxt"), sym("cur")], 8n], 16n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("n")],
            [
              sym("if"),
              [sym("u<="), sym("n"), 16n],
              [
                sym("if"),
                [sym("u<"), sym("n"), 8n],
                [
                  sym("if"),
                  [sym("u<"), sym("n"), 4n],
                  [
                    sym("if"),
                    [sym("u<"), sym("n"), 2n],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("cur")],
                        16n,
                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14n]
                      ],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                    ],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), sym("cur")],
                        16n,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14n]
                      ],
                      [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                        14n,
                        [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12n]
                      ],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                    ]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("cur")],
                      16n,
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14n]
                    ],
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                      12n,
                      [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10n]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("cur")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("cur"), sym("n")]],
                    8n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6n]
                  ],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                ]
              ]
            ],
            [sym("tailcall"), "rt_str_fill_long", sym("cur"), sym("w"), sym("n")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_fill_long",
      [[sym("dst"), sym("i64")], [sym("w"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>="), sym("n"), 64n],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]],
          [sym("i64->ptr"), [sym("+"), sym("w"), 14n]],
          sym("n")
        ],
        [
          sym("let"),
          [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("dst")],
            16n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]],
            8n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6n]
          ],
          [
            sym("while"),
            [sym("u<"), sym("off"), sym("lim")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
              16n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("off")]], 14n]
            ],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
          ]
        ]
      ],
      [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
    ],
    [
      sym("routine"),
      "rt_str_fill_at",
      [[sym("dst"), sym("i64")], [sym("d"), sym("i64")], [sym("w"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u<="), sym("n"), 16n],
        [
          sym("if"),
          [sym("u<"), sym("n"), 8n],
          [
            sym("if"),
            [sym("u<"), sym("n"), 4n],
            [
              sym("if"),
              [sym("u<"), sym("n"), 2n],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("d")],
                16n,
                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14n]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i16"),
                  [sym("i64->ptr"), sym("d")],
                  16n,
                  [sym("load"), sym("i16"), [sym("i64->ptr"), sym("w")], 14n]
                ],
                [
                  sym("store"),
                  sym("i16"),
                  [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                  14n,
                  [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 12n]
                ]
              ]
            ],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("d")],
                16n,
                [sym("load"), sym("i32"), [sym("i64->ptr"), sym("w")], 14n]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
                12n,
                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 10n]
              ]
            ]
          ],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("d")],
              16n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
              8n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("u>="), sym("n"), 64n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("d"), 16n]],
            [sym("i64->ptr"), [sym("+"), sym("w"), 14n]],
            sym("n")
          ],
          [
            sym("let"),
            [[sym("off"), sym("i64"), 8n], [sym("lim"), sym("i64"), [sym("-"), sym("n"), 8n]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("d")],
              16n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 14n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("d"), sym("n")]],
              8n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("n")]], 6n]
            ],
            [
              sym("while"),
              [sym("u<"), sym("off"), sym("lim")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("d"), sym("off")]],
                16n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("off")]], 14n]
              ],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
            ]
          ]
        ]
      ],
      [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
    ],
    [
      sym("routine"),
      "rt_substring_slow",
      [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("w1"), sym("i64"), [sym("val->i64"), sym("start")]],
          [sym("w2"), sym("i64"), [sym("val->i64"), sym("end")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w1"), 7n], 0n],
            [sym("!="), [sym("and"), sym("w2"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("si"), sym("i64"), [sym("sar"), sym("w1"), 3n]],
            [sym("ei"), sym("i64"), [sym("sar"), sym("w2"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), [sym("+"), sym("si"), sym("slen")]]],
          [sym("if"), [sym("<"), sym("si"), 0n], [sym("set!"), sym("si"), 0n]],
          [sym("if"), [sym(">"), sym("si"), sym("slen")], [sym("set!"), sym("si"), sym("slen")]],
          [sym("if"), [sym("<"), sym("ei"), 0n], [sym("set!"), sym("ei"), [sym("+"), sym("ei"), sym("slen")]]],
          [sym("if"), [sym("<"), sym("ei"), 0n], [sym("set!"), sym("ei"), 0n]],
          [sym("if"), [sym(">"), sym("ei"), sym("slen")], [sym("set!"), sym("ei"), sym("slen")]],
          [
            sym("let"),
            [[sym("sub_len"), sym("i64"), [sym("-"), sym("ei"), sym("si")]]],
            [
              sym("if"),
              [sym("<="), sym("sub_len"), 0n],
              [sym("progn"), [sym("call-void"), "rt_sb_charge", 1n], [sym("ret"), [sym("data"), "rt_d_empty"]]]
            ],
            [sym("call-void"), "rt_sb_charge", [sym("+"), 1n, [sym("shr"), sym("sub_len"), 6n]]],
            [sym("if"), [sym("=="), sym("sub_len"), sym("slen")], [sym("ret"), sym("s")]],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("sub_len")]],
                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
                [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("os"), 16n], sym("si")]],
                sym("sub_len")
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_string_downcase_slow",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [
            sym("slen"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
          ]
        ],
        [sym("call-void"), "rt_sb_charge", [sym("+"), 1n, [sym("shr"), sym("slen"), 6n]]],
        [sym("if"), [sym("=="), sym("slen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("let"),
          [
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2n], 16n]]],
            [sym("m80"), sym("i64"), -9187201950435737472n],
            [sym("c3f"), sym("i64"), 4557430888798830399n],
            [sym("c25"), sym("i64"), 2676586395008836901n],
            [sym("has_up"), sym("i64"), 0n],
            [sym("si"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("si"), 8n], sym("slen")],
            [
              sym("let"),
              [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("si")]]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("w"), sym("m80")], 0n],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("and"),
                      [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                      sym("m80")
                    ],
                    0n
                  ],
                  [sym("progn"), [sym("set!"), sym("has_up"), 1n], [sym("break")]]
                ],
                [
                  sym("let"),
                  [[sym("e8"), sym("i64"), [sym("+"), sym("si"), 8n]], [sym("j"), sym("i64"), sym("si")]],
                  [
                    sym("while"),
                    [sym("<"), sym("j"), sym("e8")],
                    [
                      sym("let"),
                      [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]]],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                        [sym("progn"), [sym("set!"), sym("has_up"), 1n], [sym("break")]]
                      ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                  ],
                  [sym("if"), [sym("!="), sym("has_up"), 0n], [sym("break")]]
                ]
              ]
            ],
            [sym("set!"), sym("si"), [sym("+"), sym("si"), 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("has_up"), 0n],
            [
              sym("while"),
              [sym("<"), sym("si"), sym("slen")],
              [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("si")]]]],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                  [sym("progn"), [sym("set!"), sym("has_up"), 1n], [sym("break")]]
                ]
              ],
              [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
            ]
          ],
          [sym("if"), [sym("=="), sym("has_up"), 0n], [sym("ret"), sym("s")]]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
            [sym("oo"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("os"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]],
            [sym("m80"), sym("i64"), -9187201950435737472n],
            [sym("c3f"), sym("i64"), 4557430888798830399n],
            [sym("c25"), sym("i64"), 2676586395008836901n],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("w"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("os"), sym("i")]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("w"), sym("m80")], 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("up"),
                      sym("i64"),
                      [
                        sym("and"),
                        [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                        sym("m80")
                      ]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("oo"), sym("i")]],
                    0n,
                    [sym("or"), sym("w"), [sym("shr"), sym("up"), 2n]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("e8"), sym("i64"), [sym("+"), sym("i"), 8n]], [sym("j"), sym("i64"), sym("i")]],
                  [
                    sym("while"),
                    [sym("<"), sym("j"), sym("e8")],
                    [
                      sym("let"),
                      [
                        [
                          sym("c"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("os")], sym("j")]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("oo")],
                        sym("j"),
                        [sym("trunc"), sym("i8"), sym("c")]
                      ],
                      [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("os")], sym("i")]]
                ]
              ],
              [
                sym("if"),
                [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("oo")],
                sym("i"),
                [sym("trunc"), sym("i8"), sym("c")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_downcase",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7n], 2n], [sym("tailcall"), "rt_err_not_str_val"]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
        ],
        [
          sym("let"),
          [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]],
          [sym("if"), [sym("=="), sym("slen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14n]]], [sym("w"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("u<="), sym("slen"), 8n],
              [
                sym("set!"),
                sym("w"),
                [
                  sym("and"),
                  [sym("load"), sym("i64"), sym("sp"), 0n],
                  [sym("shr"), -1n, [sym("shl"), [sym("-"), 8n, sym("slen")], 3n]]
                ]
              ],
              [
                sym("let"),
                [[sym("si"), sym("i64"), 0n], [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 8n]]],
                [
                  sym("while"),
                  [sym("u<"), sym("si"), sym("lim")],
                  [
                    sym("let*"),
                    [
                      [sym("cw"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), sym("si")]],
                      [sym("lo"), sym("i64"), [sym("and"), sym("cw"), 9187201950435737471n]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("and"),
                          [
                            sym("and"),
                            [
                              sym("xor"),
                              [sym("+"), sym("lo"), 4557430888798830399n],
                              [sym("+"), sym("lo"), 2676586395008836901n]
                            ],
                            [sym("xor"), sym("cw"), -1n]
                          ],
                          -9187201950435737472n
                        ],
                        0n
                      ],
                      [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
                    ]
                  ],
                  [sym("set!"), sym("si"), [sym("+"), sym("si"), 8n]]
                ],
                [sym("set!"), sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("lim")]]
              ]
            ],
            [
              sym("let"),
              [[sym("lo"), sym("i64"), [sym("and"), sym("w"), 9187201950435737471n]]],
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("and"),
                    [
                      sym("and"),
                      [
                        sym("xor"),
                        [sym("+"), sym("lo"), 4557430888798830399n],
                        [sym("+"), sym("lo"), 2676586395008836901n]
                      ],
                      [sym("xor"), sym("w"), -1n]
                    ],
                    -9187201950435737472n
                  ],
                  0n
                ],
                [sym("tailcall"), "rt_string_downcase_slow", sym("s")]
              ]
            ],
            [sym("ret"), sym("s")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_ref",
      [[sym("s"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("slen")]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("slen")]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 1n]],
              [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [
                sym("b"),
                sym("i8"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("i")]
              ]
            ],
            [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]], 0n, sym("b")],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_char_code",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 2n], [sym("tailcall"), "rt_err_not_str_val"]],
        [
          sym("let"),
          [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6n]]],
          [sym("if"), [sym("<="), sym("slen"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
          [
            sym("let"),
            [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("w")], 14n]]],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_symbol_to_string",
      [[sym("sym"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sym")]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), [sym("-"), sym("w"), 3n], 7n], 0n],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("w")], 5n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("data"), "rt_d_nil"]]],
        [
          sym("if"),
          [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
          [sym("ret"), [sym("data"), "rt_d_t"]]
        ],
        [sym("tailcall"), "rt_err_type_val"]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_to_symbol",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("os"), sym("i64"), [sym("-"), sym("ws"), 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("slen"), 1n],
            [
              sym("let"),
              [
                [
                  sym("c0"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], 0n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c0"), 116n], [sym("=="), sym("c0"), 84n]],
                [
                  sym("let"),
                  [[sym("tv"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                  [sym("if"), [sym("!="), sym("tv"), 7n], [sym("ret"), [sym("i64->val"), sym("tv")]]]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("h"), sym("i64"), -3750763034362895579n], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("c"),
                    sym("i64"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("i")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("c"), 65n], [sym("<="), sym("c"), 90n]],
                  [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
                ],
                [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
                  [
                    sym("let*"),
                    [
                      [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8n]],
                      [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("nv")], 2n]],
                      [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("nl"), sym("slen")],
                      [
                        sym("let"),
                        [[sym("eq_p"), sym("i64"), 1n], [sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("slen")],
                          [
                            sym("let"),
                            [
                              [
                                sym("c1"),
                                sym("i64"),
                                [
                                  sym("zext"),
                                  sym("i64"),
                                  [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("k")]
                                ]
                              ],
                              [
                                sym("c2"),
                                sym("i64"),
                                [
                                  sym("zext"),
                                  sym("i64"),
                                  [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]], sym("k")]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym(">="), sym("c1"), 65n], [sym("<="), sym("c1"), 90n]],
                              [sym("set!"), sym("c1"), [sym("+"), sym("c1"), 32n]]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("c1"), sym("c2")],
                              [sym("progn"), [sym("set!"), sym("eq_p"), 0n], [sym("break")]]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("eq_p"), 0n],
                          [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3n]]]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nm"), sym("val"), [sym("call"), "rt_b_string_downcase", sym("s")]],
                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("head"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
              [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
              [sym("store"), sym("i64"), sym("pp"), 16n, sym("h")],
              [sym("store"), sym("i64"), sym("pp"), 24n, sym("head")],
              [sym("tc-store"), sym("weak-sym-head"), sym("p")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_buf",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [
            sym("let"),
            [[sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("os"), 16n]],
              [sym("i64->ptr"), sym("buf")],
              sym("n")
            ]
          ]
        ],
        [sym("tailcall"), "rt_b_string_to_symbol", sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sym",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_to_symbol", sym("x")]],
        [sym("call-void"), "rt_err_user"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_str",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 3n], [sym("=="), sym("w"), 7n]],
          [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
        ],
        [sym("tailcall"), "rt_b_format_sexp", sym("x")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_number_to_string",
      [[sym("n"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3n]],
            [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n]],
            [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]],
            [sym("tmp"), sym("i64"), sym("u")],
            [sym("nd"), sym("i64"), 1n]
          ],
          [
            sym("while"),
            [sym("u>="), sym("tmp"), 10n],
            [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
            [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10n]]
          ],
          [
            sym("let*"),
            [
              [sym("tot"), sym("i64"), [sym("+"), sym("nd"), sym("neg")]],
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [sym("idx"), sym("i64"), [sym("-"), sym("tot"), 1n]]
            ],
            [
              sym("while"),
              [sym("u>="), sym("u"), 10n],
              [
                sym("let"),
                [[sym("d"), sym("i64"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                  sym("idx"),
                  [sym("trunc"), sym("i8"), sym("d")]
                ],
                [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]],
                [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), sym("u"), 48n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("neg"), 0n],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                0n,
                [sym("trunc"), sym("i8"), 45n]
              ]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_string_to_number",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("os"), sym("i64"), [sym("-"), sym("ws"), 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os")], 8n]],
            [sym("i"), sym("i64"), 0n],
            [sym("sign"), sym("i64"), 1n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("i")]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("c"), 32n],
                  [sym("=="), sym("c"), 10n],
                  [sym("=="), sym("c"), 9n],
                  [sym("=="), sym("c"), 13n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("break")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("i")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("c"), 45n],
                [sym("progn"), [sym("set!"), sym("sign"), -1n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
                [sym("if"), [sym("=="), sym("c"), 43n], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("acc"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("d"),
                    sym("i64"),
                    [
                      sym("-"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("i")]
                      ],
                      48n
                    ]
                  ]
                ],
                [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("d")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("*"), sym("acc"), sym("sign")], 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_int",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7n]]],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_to_number", sym("x")]],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ]
  ];
}

/** Returns M4a core vector ops, f64 boxing, polymorphic len/at/put stubs, S-exp formatter, print, and error routines. */
export function xaAirRtCoreVecIoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_vec_slow",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("argc"), 33554432n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("argc"), 3n]]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("argc")],
        [
          sym("if"),
          [sym(">"), sym("argc"), 0n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
            [sym("i64->ptr"), sym("av")],
            [sym("shl"), sym("argc"), 3n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vec",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("argc"), 33554432n],
        [sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
      ],
      [
        sym("let*"),
        [
          [sym("bytes"), sym("i64"), [sym("shl"), sym("argc"), 3n]],
          [sym("totb"), sym("i64"), [sym("+"), 16n, sym("bytes")]],
          [sym("cur"), sym("i64"), [sym("hp-get")]],
          [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), sym("totb")]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("nxt"), [sym("hl-get")]],
          [sym("tailcall"), "rt_vec_slow", sym("argc"), sym("argv")]
        ],
        [sym("hp-set"), sym("nxt")],
        [
          sym("let"),
          [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("argc")],
          [
            sym("if"),
            [sym("u>="), sym("bytes"), 32n],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("ptr+"), sym("pp"), 16n]],
                [sym("sp"), sym("ptr"), sym("argv")],
                [sym("end32"), sym("i64"), [sym("-"), sym("nxt"), 32n]]
              ],
              [
                sym("while"),
                [sym("u<"), [sym("ptr->i64"), sym("dp")], sym("end32")],
                [sym("store"), sym("val"), sym("dp"), 0n, [sym("load"), sym("val"), sym("sp"), 0n]],
                [sym("store"), sym("val"), sym("dp"), 8n, [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("store"), sym("val"), sym("dp"), 16n, [sym("load"), sym("val"), sym("sp"), 16n]],
                [sym("store"), sym("val"), sym("dp"), 24n, [sym("load"), sym("val"), sym("sp"), 24n]],
                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 32n]],
                [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 32n]]
              ],
              [
                sym("let"),
                [
                  [sym("ts"), sym("ptr"), [sym("ptr+"), sym("argv"), [sym("-"), sym("bytes"), 32n]]],
                  [sym("td"), sym("ptr"), [sym("i64->ptr"), sym("end32")]]
                ],
                [sym("store"), sym("val"), sym("td"), 0n, [sym("load"), sym("val"), sym("ts"), 0n]],
                [sym("store"), sym("val"), sym("td"), 8n, [sym("load"), sym("val"), sym("ts"), 8n]],
                [sym("store"), sym("val"), sym("td"), 16n, [sym("load"), sym("val"), sym("ts"), 16n]],
                [sym("store"), sym("val"), sym("td"), 24n, [sym("load"), sym("val"), sym("ts"), 24n]]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("bytes"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("val"), sym("pp"), 16n, [sym("load"), sym("val"), sym("argv"), 0n]],
                [
                  sym("if"),
                  [sym("u>="), sym("bytes"), 16n],
                  [
                    sym("progn"),
                    [sym("store"), sym("val"), sym("pp"), 24n, [sym("load"), sym("val"), sym("argv"), 8n]],
                    [
                      sym("if"),
                      [sym("=="), sym("bytes"), 24n],
                      [sym("store"), sym("val"), sym("pp"), 32n, [sym("load"), sym("val"), sym("argv"), 16n]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vec_len",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 5n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
            [sym("ret"), [sym("fix-word"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n]]]
          ],
          [
            sym("if"),
            [sym("!="), sym("sub"), 104n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n], 3n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_box",
      [[sym("x"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 16n]]],
        [
          sym("if"),
          [sym("u<="), sym("nxt"), [sym("hl-get")]],
          [
            sym("progn"),
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, 4312n],
              [sym("store"), sym("f64"), sym("pp"), 8n, sym("x")],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
            ]
          ],
          [sym("tailcall"), "rt_f64_box_slow", sym("x")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_f64_box_slow",
      [[sym("x"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("bits"), sym("i64"), [sym("f64->bits"), sym("x")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 4312n],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("bits")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vec_ref",
      [[sym("v"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
          [
            sym("progn"),
            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("sub"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 120n],
            [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 152n],
            [sym("tailcall"), "rt_vec_ref_raw", sym("v"), sym("idx"), 1n]
          ],
          [
            sym("if"),
            [sym("!="), sym("sub"), 104n],
            [
              sym("progn"),
              [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vref"], sym("wv")],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 8n]],
              [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
            ],
            [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("ret"),
              [sym("loadx"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], sym("i"), 8n, 16n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_vec_ref_raw",
      [[sym("col"), sym("val")], [sym("idx"), sym("val")], [sym("is_i64"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("col")], 5n]],
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oc")], 0n]],
          [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]],
          [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("i"), 0n],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("is_i64"), 0n],
          [
            sym("tailcall"),
            "rt_i64_to_val",
            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
          ],
          [
            sym("tailcall"),
            "rt_f64_box",
            [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_try_unbox_i64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tag"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("tag"), 0n], [sym("ret"), [sym("sar"), sym("w"), 3n], 1n]],
        [sym("if"), [sym("!="), sym("tag"), 6n], [sym("ret"), 0n, 0n]],
        [
          sym("let*"),
          [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6n]]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16n]]
          ],
          [sym("if"), [sym("u>"), sym("n"), 2n], [sym("ret"), 0n, 0n]],
          [
            sym("let"),
            [
              [
                sym("mag"),
                sym("i64"),
                [
                  sym("if"),
                  [sym(">"), sym("n"), 0n],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 24n]],
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 2n],
              [
                sym("set!"),
                sym("mag"),
                [
                  sym("or"),
                  sym("mag"),
                  [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 28n]], 32n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("<"), [sym("load"), sym("i64"), sym("p"), 8n], 0n],
              [
                sym("progn"),
                [sym("if"), [sym("u>"), sym("mag"), -9223372036854775808n], [sym("ret"), 0n, 0n]],
                [sym("ret"), [sym("-"), 0n, sym("mag")], 1n]
              ]
            ],
            [sym("if"), [sym("<"), sym("mag"), 0n], [sym("ret"), 0n, 0n]],
            [sym("ret"), sym("mag"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_vec_set_raw",
      [
        [sym("v"), sym("val")],
        [sym("idx"), sym("val")],
        [sym("replacement"), sym("val")],
        [sym("sub"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("totb"),
            sym("i64"),
            [
              sym("shr"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 0n],
              8n
            ]
          ],
          [sym("n"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 8n], 3n]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]],
          [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
          [sym("raw_bits"), sym("i64"), 0n],
          [sym("raw_ok"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym(">"), sym("i"), 0n],
          [
            sym("if"),
            [sym("=="), sym("sub"), 152n],
            [
              sym("let-mv"),
              [[sym("bits"), sym("i64")], [sym("ok"), sym("i64")]],
              [sym("call"), "rt_try_unbox_i64", sym("replacement")],
              [sym("set!"), sym("raw_bits"), sym("bits")],
              [sym("set!"), sym("raw_ok"), sym("ok")]
            ],
            [
              sym("let"),
              [[sym("w"), sym("i64"), [sym("val->i64"), sym("replacement")]]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("w"), 7n], 5n],
                [
                  sym("let"),
                  [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0n], 248n], 216n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("raw_bits"), [sym("load"), sym("i64"), sym("p"), 8n]],
                      [sym("set!"), sym("raw_ok"), 1n]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("raw_ok"), 0n],
          [
            sym("let*"),
            [
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("p")], sym("src"), sym("totb")],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("p")],
              0n,
              [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]
            ],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 8n, sym("raw_bits")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ],
        [
          sym("let"),
          [[sym("rev"), sym("val"), [null]], [sym("j"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("n")],
            [
              sym("let"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("if"),
                    [sym("=="), sym("j"), sym("i")],
                    sym("replacement"),
                    [
                      sym("call"),
                      "rt_vec_ref_raw",
                      sym("v"),
                      [sym("fix-word"), [sym("shl"), sym("j"), 3n]],
                      [sym("if"), [sym("=="), sym("sub"), 152n], 1n, 0n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [
            sym("let*"),
            [
              [sym("size"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("size")]],
              [sym("cur"), sym("val"), sym("rev")],
              [sym("j2"), sym("i64"), [sym("-"), sym("n"), 1n]]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("p")],
              0n,
              [sym("or"), [sym("shl"), sym("size"), 8n], 104n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("n")],
            [
              sym("while"),
              [sym(">="), sym("j2"), 0n],
              [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]]],
                [
                  sym("storex"),
                  sym("val"),
                  [sym("i64->ptr"), sym("p")],
                  sym("j2"),
                  8n,
                  16n,
                  [sym("load"), sym("val"), sym("cp"), 8n]
                ],
                [sym("set!"), sym("cur"), [sym("load"), sym("val"), sym("cp"), 16n]]
              ],
              [sym("set!"), sym("j2"), [sym("-"), sym("j2"), 1n]]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_vec_set",
      [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
          [
            sym("progn"),
            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("sub"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
            [sym("tailcall"), "rt_vec_set_raw", sym("v"), sym("idx"), sym("val_v"), sym("sub")]
          ],
          [
            sym("if"),
            [sym("!="), sym("sub"), 104n],
            [
              sym("progn"),
              [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_vset"], sym("wv")],
              [sym("ret"), [null]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 8n]],
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("ov"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("ov")], sym("totb")],
            [sym("storex"), sym("val"), [sym("i64->ptr"), sym("p")], sym("i"), 8n, 16n, sym("val_v")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_len",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("i64->val"), 0n]]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_b_string_length", sym("v")]],
        [sym("if"), [sym("=="), sym("tg"), 1n], [sym("tailcall"), "rt_b_length", sym("v")]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 120n],
                [sym("=="), sym("sub"), 152n]
              ],
              [sym("tailcall"), "rt_b_vec_len", sym("v")]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_len_type", sym("v")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_at",
      [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 1n], [sym("=="), sym("w"), 7n]],
          [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 120n],
                [sym("=="), sym("sub"), 152n]
              ],
              [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_user"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_put",
      [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("sub"), 104n],
                [sym("=="), sym("sub"), 120n],
                [sym("=="), sym("sub"), 152n]
              ],
              [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
            ]
          ]
        ],
        [sym("call-void"), "rt_err_not_vec"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_quote_str",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("os0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n]],
          [sym("extra"), sym("i64"), 2n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("slen")],
          [
            sym("let"),
            [
              [
                sym("c"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os0"), 16n]], sym("i")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("c"), 34n], [sym("=="), sym("c"), 92n]],
              [sym("set!"), sym("extra"), [sym("+"), sym("extra"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("slen"), sym("extra")]]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
            [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
            [sym("wp"), sym("i64"), 1n],
            [sym("j"), sym("i64"), 0n]
          ],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
            0n,
            [sym("trunc"), sym("i8"), 34n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("os"), 16n]], sym("j")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 34n], [sym("=="), sym("c"), 92n]],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                    sym("wp"),
                    [sym("trunc"), sym("i8"), 92n]
                  ],
                  [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
                ]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                sym("wp"),
                [sym("trunc"), sym("i8"), sym("c")]
              ],
              [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ]
          ],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
            sym("wp"),
            [sym("trunc"), sym("i8"), 34n]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_format_sexp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("data"), "rt_d_nil"]]],
        [
          sym("if"),
          [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
          [sym("ret"), [sym("data"), "rt_d_t"]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("tailcall"), "rt_b_number_to_string", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_quote_str", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 3n], [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]],
        [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("ret"), [sym("data"), "rt_d_big_str"]]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 1n],
          [
            sym("let*"),
            [
              [sym("hd"), sym("val"), [sym("call"), "rt_b_car", sym("x")]],
              [sym("hs"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("hd")]],
              [sym("acc"), sym("val"), [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], sym("hs")]],
              [sym("cur"), sym("val"), [sym("call"), "rt_b_cdr", sym("x")]]
            ],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
              [
                sym("let*"),
                [
                  [sym("eh"), sym("val"), [sym("call"), "rt_b_car", sym("cur")]],
                  [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("eh")]],
                  [sym("sp"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]]
                ],
                [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("sp"), sym("es")]],
                [sym("set!"), sym("cur"), [sym("call"), "rt_b_cdr", sym("cur")]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("val->i64"), sym("cur")], 7n],
              [
                sym("let*"),
                [
                  [sym("ds"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_dot"]]],
                  [sym("ts"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("cur")]]
                ],
                [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("ds"), sym("ts")]]
              ]
            ],
            [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            [sym("if"), [sym("=="), sym("sub"), 216n], [sym("ret"), [sym("data"), "rt_d_f64_str"]]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                  [sym("acc"), sym("val"), [sym("data"), "rt_d_vec_open"]],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("if"),
                    [sym(">"), sym("i"), 0n],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]]
                  ],
                  [
                    sym("let*"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                          sym("i"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("acc"), sym("es")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("tailcall"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_rparen"]]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("data"), "rt_d_obj_str"]]
      ]
    ],
    [
      sym("routine"),
      "rt_print_fd",
      [[sym("fd"), sym("i64")], [sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [sym("last"), sym("val"), [null]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 1n], 0n]
          ],
          [sym("call-void"), "rt_sb_cap_err"]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("if"),
            [sym(">"), sym("i"), 0n],
            [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_sp"]]
          ],
          [
            sym("let"),
            [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]]],
            [sym("set!"), sym("last"), sym("arg")],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7n], 2n],
              [sym("call-void"), "rt_write_cstr", sym("fd"), sym("arg")],
              [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                [sym("call-void"), "rt_write_cstr", sym("fd"), sym("s")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_nl"]],
        [sym("ret"), sym("last")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_print",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_print_fd", 1n, sym("argc"), sym("argv")]
    ],
    [
      sym("routine"),
      "rt_b_print_err",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_print_fd", 2n, sym("argc"), sym("argv")]
    ],
    [
      sym("routine"),
      "rt_b_error",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0n]],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
        [
          sym("if"),
          [sym("<="), sym("argc"), 0n],
          [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_msg_error"]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("if"),
            [sym(">"), sym("i"), 0n],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_sp"]]
          ],
          [
            sym("let"),
            [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7n], 2n],
              [sym("call-void"), "rt_write_cstr", 2n, sym("arg")],
              [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                [sym("call-void"), "rt_write_cstr", 2n, sym("s")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
        [sym("call-void"), "rt_print_backtrace"],
        [sym("sys-void"), sym("exit_group"), 1n],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_time_ns",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
        [sym("store"), sym("i64"), sym("ts"), 8n, 0n],
        [
          sym("let*"),
          [
            [sym("_rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1n, [sym("ptr->i64"), sym("ts")]]],
            [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0n]],
            [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8n]],
            [sym("tot"), sym("i64"), [sym("+"), [sym("*"), sym("sec"), 1000000000n], sym("nsec")]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_prof_write_u64",
      [[sym("fd"), sym("i64")], [sym("v"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("pos"), sym("i64"), 24n],
          [sym("u"), sym("i64"), sym("v")]
        ],
        [
          sym("if"),
          [sym("=="), sym("u"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("pos"), 23n],
            [sym("store"), sym("i8"), sym("buf"), 23n, [sym("trunc"), sym("i8"), 48n]]
          ],
          [
            sym("while"),
            [sym("!="), sym("u"), 0n],
            [sym("set!"), sym("pos"), [sym("-"), sym("pos"), 1n]],
            [
              sym("store"),
              sym("i8"),
              sym("buf"),
              sym("pos"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
            ],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]]
          ]
        ],
        [
          sym("call-void"),
          "rt_write_all",
          sym("fd"),
          [sym("+"), [sym("ptr->i64"), sym("buf")], sym("pos")],
          [sym("-"), 24n, sym("pos")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_prof_write_cstr_raw",
      [[sym("fd"), sym("i64")], [sym("cstr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("cstr"), 0n], [sym("ret")]],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]], [sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("n")]], 0n],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [sym("call-void"), "rt_write_all", sym("fd"), sym("cstr"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_prof_utf8_len",
      [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("and"), [sym(">="), sym("b"), 194n], [sym("<="), sym("b"), 223n]],
        [
          sym("let"),
          [
            [
              sym("b1"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1n]]]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym(">="), sym("b1"), 128n], [sym("<="), sym("b1"), 191n]],
            [sym("ret"), 2n],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("and"), [sym(">="), sym("b"), 224n], [sym("<="), sym("b"), 239n]],
        [
          sym("let"),
          [
            [
              sym("b1"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1n]]]
            ]
          ],
          [sym("if"), [sym("=="), sym("b1"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [
              [
                sym("b2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 2n]]]
              ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128n], [sym(">"), sym("b2"), 191n]], [sym("ret"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("b"), 224n],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("b1"), 160n], [sym("<="), sym("b1"), 191n]],
                [sym("ret"), 3n],
                [sym("ret"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("b"), 237n],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("b1"), 128n], [sym("<="), sym("b1"), 159n]],
                  [sym("ret"), 3n],
                  [sym("ret"), 0n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("b1"), 128n], [sym("<="), sym("b1"), 191n]],
                  [sym("ret"), 3n],
                  [sym("ret"), 0n]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("and"), [sym(">="), sym("b"), 240n], [sym("<="), sym("b"), 244n]],
        [
          sym("let"),
          [
            [
              sym("b1"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 1n]]]
            ]
          ],
          [sym("if"), [sym("=="), sym("b1"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [
              [
                sym("b2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 2n]]]
              ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("b2"), 128n], [sym(">"), sym("b2"), 191n]], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("b3"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), [sym("+"), sym("i"), 3n]]]
                ]
              ],
              [sym("if"), [sym("or"), [sym("<"), sym("b3"), 128n], [sym(">"), sym("b3"), 191n]], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("b"), 240n],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("b1"), 144n], [sym("<="), sym("b1"), 191n]],
                  [sym("ret"), 4n],
                  [sym("ret"), 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("b"), 244n],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("b1"), 128n], [sym("<="), sym("b1"), 143n]],
                    [sym("ret"), 4n],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("b1"), 128n], [sym("<="), sym("b1"), 191n]],
                    [sym("ret"), 4n],
                    [sym("ret"), 0n]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_prof_write_u00xx",
      [[sym("fd"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("b"), 4n], 15n]],
          [sym("lo"), sym("i64"), [sym("and"), sym("b"), 15n]],
          [
            sym("hc"),
            sym("i64"),
            [sym("if"), [sym("<"), sym("hi"), 10n], [sym("+"), sym("hi"), 48n], [sym("+"), sym("hi"), 87n]]
          ],
          [
            sym("lc"),
            sym("i64"),
            [sym("if"), [sym("<"), sym("lo"), 10n], [sym("+"), sym("lo"), 48n], [sym("+"), sym("lo"), 87n]]
          ]
        ],
        [sym("store"), sym("i8"), sym("buf"), 0n, [sym("trunc"), sym("i8"), 92n]],
        [sym("store"), sym("i8"), sym("buf"), 1n, [sym("trunc"), sym("i8"), 117n]],
        [sym("store"), sym("i8"), sym("buf"), 2n, [sym("trunc"), sym("i8"), 48n]],
        [sym("store"), sym("i8"), sym("buf"), 3n, [sym("trunc"), sym("i8"), 48n]],
        [sym("store"), sym("i8"), sym("buf"), 4n, [sym("trunc"), sym("i8"), sym("hc")]],
        [sym("store"), sym("i8"), sym("buf"), 5n, [sym("trunc"), sym("i8"), sym("lc")]],
        [sym("call-void"), "rt_write_all", sym("fd"), [sym("ptr->i64"), sym("buf")], 6n]
      ]
    ],
    [
      sym("routine"),
      "rt_prof_write_json_cstr",
      [[sym("fd"), sym("i64")], [sym("cstr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("cstr"), 0n], [sym("ret")]],
      [
        sym("let"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]],
          [sym("start"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
            [sym("if"), [sym("=="), sym("b"), 0n], [sym("break")]],
            [
              sym("if"),
              [sym(">="), sym("b"), 128n],
              [
                sym("let"),
                [[sym("k"), sym("i64"), [sym("call"), "rt_prof_utf8_len", sym("p"), sym("i"), sym("b")]]],
                [
                  sym("if"),
                  [sym(">"), sym("k"), 0n],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("k")]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">"), sym("i"), sym("start")],
                      [
                        sym("call-void"),
                        "rt_write_all",
                        sym("fd"),
                        [sym("+"), sym("cstr"), sym("start")],
                        [sym("-"), sym("i"), sym("start")]
                      ]
                    ],
                    [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_ufffd"]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                    [sym("set!"), sym("start"), sym("i")]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("b"), 34n],
                  [sym("=="), sym("b"), 92n],
                  [sym("<"), sym("b"), 32n],
                  [sym("=="), sym("b"), 127n]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym(">"), sym("i"), sym("start")],
                    [
                      sym("call-void"),
                      "rt_write_all",
                      sym("fd"),
                      [sym("+"), sym("cstr"), sym("start")],
                      [sym("-"), sym("i"), sym("start")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("b"), 34n],
                    [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_q"]],
                    [
                      sym("if"),
                      [sym("=="), sym("b"), 92n],
                      [sym("call-void"), "rt_write_cstr", sym("fd"), [sym("data"), "rt_d_profj_esc_bs"]],
                      [sym("call-void"), "rt_prof_write_u00xx", sym("fd"), sym("b")]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                  [sym("set!"), sym("start"), sym("i")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("i"), sym("start")],
          [
            sym("call-void"),
            "rt_write_all",
            sym("fd"),
            [sym("+"), sym("cstr"), sym("start")],
            [sym("-"), sym("i"), sym("start")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_print_profile",
      [[sym("json_flag"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("tab"), sym("i64"), [sym("sym-addr"), "xa_prof_table"]],
          [sym("emitted"), sym("i64"), 0n],
          [sym("top"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("json_flag"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n], 0n],
              [sym("ret")]
            ],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_prof_hdr"]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_hdr"]],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_end"]],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("top"), 25n],
          [
            sym("let"),
            [
              [sym("cur"), sym("i64"), sym("tab")],
              [sym("best_p"), sym("i64"), 0n],
              [sym("best_cyc"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
              [
                sym("let"),
                [
                  [sym("calls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                  [sym("cyc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("u>"), sym("calls"), 0n],
                    [sym("or"), [sym("=="), sym("best_p"), 0n], [sym("u>"), sym("cyc"), sym("best_cyc")]]
                  ],
                  [sym("progn"), [sym("set!"), sym("best_p"), sym("cur")], [sym("set!"), sym("best_cyc"), sym("cyc")]]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 24n]]
            ],
            [sym("if"), [sym("=="), sym("best_p"), 0n], [sym("break")]],
            [
              sym("let"),
              [
                [sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 0n]],
                [sym("calls"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 8n]],
                [sym("cyc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 16n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("json_flag"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_prof_at"]],
                  [sym("call-void"), "rt_prof_write_cstr_raw", 2n, sym("nm")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_prof_calls"]],
                  [sym("call-void"), "rt_prof_write_u64", 2n, sym("calls")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_prof_cyc"]],
                  [sym("call-void"), "rt_prof_write_u64", 2n, sym("cyc")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym(">"), sym("emitted"), 0n],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_comma"]]
                  ],
                  [sym("set!"), sym("emitted"), [sym("+"), sym("emitted"), 1n]],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_fn"]],
                  [sym("call-void"), "rt_prof_write_json_cstr", 2n, sym("nm")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_calls"]],
                  [sym("call-void"), "rt_prof_write_u64", 2n, sym("calls")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_cyc"]],
                  [sym("call-void"), "rt_prof_write_u64", 2n, sym("cyc")],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_rbrace"]]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("best_p")], 8n, 0n],
              [sym("set!"), sym("top"), [sym("+"), sym("top"), 1n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("json_flag"), 0n],
          [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_profj_end"]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_cli_env_prefix_eq1",
      [[sym("ent"), sym("i64")], [sym("pfx_s"), sym("val")], [sym("plen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("ent")]],
          [
            sym("pp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pfx_s")], 2n], 16n]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("plen")],
          [
            sym("if"),
            [
              sym("!="),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), sym("i")]],
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pp"), sym("i")]]
            ],
            [sym("ret"), 0n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), sym("plen")]], 49n],
            [
              sym("=="),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), [sym("+"), sym("plen"), 1n]]],
              0n
            ]
          ],
          [sym("ret"), 1n],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_cli_env_telemetry",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("envp"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
          ],
          [sym("flags"), sym("i64"), 0n],
          [sym("idx"), sym("i64"), 0n]
        ],
        [sym("if"), [sym("=="), sym("envp"), 0n], [sym("ret"), 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("ent"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("envp")], sym("idx"), 8n, 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("ent"), 0n], [sym("break")]],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 0n]],
                65n
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_gcstats"], 15n],
                    0n
                  ],
                  [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 1n]]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), [sym("data"), "rt_d_env_profjson"], 19n],
                    0n
                  ],
                  [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 2n]]
                ]
              ]
            ],
            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
          ]
        ],
        [sym("ret"), sym("flags")]
      ]
    ]
  ];
}

/** Concatenates all six M4a core portable runtime routine groups in canonical order. */
export function xaAirRtCoreRoutines(): unknown {
  const __th_1 = xaAirRtCoreVecIoRoutines();
  const __th_2 = xaAppendFast(xaAirRtCoreStrRoutines(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtCoreListRoutines(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtCoreNumRoutines(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtCoreGcRoutines(), __th_4);
  return xaAppendFast(xaAirRtCoreIoErrRoutines(), __th_5);
}

/** Lowers the standalone M4a core runtime module (xa_rt_core) for a given target architecture. */
export function xaAirRtCoreMod(target: unknown): unknown {
  const forms = xaAppendFast(xaAirRtCoreData(), xaAirRtCoreRoutines());
  return xaAirRtLowerMod("xa_rt_core", forms, target);
}

/** Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table. */
export function xaAirRtVariadicRtP(nm: unknown): unknown {
  return (
    al_equal(nm, "rt_b_vec") ||
    (
      al_equal(nm, "rt_b_list") ||
      (
        al_equal(nm, "rt_b_append") ||
        (
          al_equal(nm, "rt_b_string_append") ||
          (
            al_equal(nm, "rt_b_print") ||
            (
              al_equal(nm, "rt_b_print_err") ||
              (
                al_equal(nm, "rt_b_error") ||
                (
                  al_equal(nm, "rt_b_add") ||
                  (
                    al_equal(nm, "rt_b_sub") ||
                    (
                      al_equal(nm, "rt_b_mul") ||
                      (
                        al_equal(nm, "rt_b_funcall") ||
                        (
                          al_equal(nm, "rt_b_apply") ||
                          (
                            al_equal(nm, "rt_b_fx_sub_v") ||
                            (
                              al_equal(nm, "rt_b_map_new") ||
                              (
                                al_equal(nm, "rt_b_xa_jit_sandbox") ||
                                (al_equal(nm, "rt_b_xa_jit_sandbox_stats") || al_equal(nm, "rt_b_xa_jit_sandbox_isolated"))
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

/** Registers any extra (entry alias ...) labels from a routine's attributes into the label map. */
export function xaAirRtRegEntryAliases(aliases: unknown, arity: unknown, acc: unknown): unknown {
  if ((aliases === null)) {
    return acc;
  } else {
    const it = head(aliases);
    if ((pairp(it) && al_equal(al_str(head(it)), "entry"))) {
      return xaAirRtRegEntryAliases(tail(aliases), arity, xaAirRtRegEntryNames(tail(it), arity, acc));
    } else {
      return xaAirRtRegEntryAliases(tail(aliases), arity, acc);
    }
  }
}

/** Inserts each entry-alias symbol into the (label nil arity) dispatch map. */
export function xaAirRtRegEntryNames(names: unknown, arity: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const s = al_str(head(names));
    return xaAirRtRegEntryNames(tail(names), arity, xaSbPut(s, [s, null, arity], acc));
  }
}

/** Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions. */
export function xaAirRtBuildFnLblLoop(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const arity = (al_truthy(xaAirRtVariadicRtP(nm)) ? -1n : xaListLen(xaAirFnParams(fn)));
    const __th_1 = acc;
    const __th_2 = xaSbPut(nm, [nm, null, arity], __th_1);
    const __th_3 = xaAirRtRegEntryAliases(xaAirFnAttrs(fn), arity, __th_2);
    return xaAirRtBuildFnLblLoop(tail(fns), __th_3);
  }
}

/** Returns the function-label map for the M4a core runtime plus the hand-assembled rt_gc_entry trampoline. */
export function xaAirRtCoreFnLblMap(): unknown {
  const m0 = xaAirRtBuildFnLblLoop(xaAirModFuncs(xaAirRtCoreMod("x86-64")), new Map());
  return xaSbPut("rt_gc_entry", ["rt_gc_entry", null, 0n], m0);
}

/**
 * Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
 * prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
 */
export function xaAirRtFullDataForms(): unknown {
  return xaAirRtFullDataFormsPal(xaAirRtPalData());
}

/** `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels). */
export function xaAirRtFullDataFormsPal(pal: unknown): unknown {
  return xaAirRtFlattenData([
    xaAirRtCoreData(),
    xaAirRtW1nData(),
    xaAirRtW1dData(),
    xaAirRtW1sData(),
    xaAirRtW2sData(),
    xaAirRtW2pData(),
    pal
  ], null);
}

/** Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL. */
export function xaAirRtFullMergedForms(): unknown {
  const dlist = xaAirRtFullDataForms();
  const routineLists = [
    xaAirRtCoreRoutines(),
    xaAirRtW1nRoutines(),
    xaAirRtW1dRoutines(),
    xaAirRtW1sRoutines(),
    xaAirRtW2sRoutines(),
    xaAirRtW2pRoutines(),
    xaAirRtPalRoutines()
  ];
  const routines = xaAirRtMergeRoutineGroups(routineLists, null);
  return xaAppendFast(dlist, routines);
}

/** Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map. */
export function xaAirRtAddTrampLbls(m: unknown): unknown {
  const __th_1 = m;
  const __th_2 = xaSbPut("rt_gc_entry", ["rt_gc_entry", null, 0n], __th_1);
  const __th_3 = xaSbPut("rt_call_clo", ["rt_call_clo", null, 3n], __th_2);
  const __th_4 = xaSbPut("rt_call_clo_vec", ["rt_call_clo_vec", null, 2n], __th_3);
  const __th_5 = xaSbPut("rt_b_xa_try", ["rt_b_xa_try", null, 1n], __th_4);
  const __th_6 = xaSbPut("rt_unwind_return", ["rt_unwind_return", null, 1n], __th_5);
  const __th_7 = xaSbPut("rt_clone_thread", ["rt_clone_thread", null, 4n], __th_6);
  const __th_8 = xaSbPut("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", null, 7n], __th_7);
  const __th_9 = xaSbPut("rt_sb_longjmp", ["rt_sb_longjmp", null, 1n], __th_8);
  const __th_10 = xaSbPut("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", null, 1n], __th_9);
  const __th_11 = xaSbPut("xa_init_program", ["xa_init_program", null, 0n], __th_10);
  return xaSbPut("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", null, 3n], __th_11);
}

/** Assembles merged runtime forms for a specific target, layering Win32 PAL overrides only on Windows targets. */
export function xaAirRtFullMergedFormsFor(target: unknown): unknown {
  if (al_truthy(xaAirRtTargetWindowsP(target))) {
    const dataList = [
      xaAirRtCoreData(),
      xaAirRtW1nData(),
      xaAirRtW1dData(),
      xaAirRtW1sData(),
      xaAirRtW2sData(),
      xaAirRtW2pData(),
      xaAirRtPalData(),
      xaAirRtPalWinData()
    ];
    const routineLists = [
      xaAirRtCoreRoutines(),
      xaAirRtW1nRoutines(),
      xaAirRtW1dRoutines(),
      xaAirRtW1sRoutines(),
      xaAirRtW2sRoutines(),
      xaAirRtW2pRoutines(),
      xaAirRtPalRoutines(),
      xaAirRtPalWinRoutines()
    ];
    const dlist = xaAirRtFlattenData(dataList, null);
    const routines = xaAirRtMergeRoutineGroups(routineLists, null);
    return xaAppendFast(dlist, routines);
  } else {
    return xaAirRtFullMergedForms();
  }
}

/** Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target. */
export function xaAirRtFullMod(target: unknown): unknown {
  return xaAirRtLowerMod("xa_rt_full", xaAirRtFullMergedFormsFor(target), target);
}

/** Lowers the full runtime without effect fixup and pairs it with its complete function-label map. */
export function xaAirRtFullModAndLblMap(target: unknown): unknown {
  const rtMod = xaAirRtLowerModOpts("xa_rt_full", xaAirRtFullMergedFormsFor(target), target, null);
  const lblMap = xaAirRtAddTrampLbls(xaAirRtBuildFnLblLoop(xaAirModFuncs(rtMod), new Map()));
  return cons(rtMod, lblMap);
}

/** Builds the function-label map directly from raw routine headers without paying full lowering cost. */
export function xaAirRtHdrLblLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const hdr = xaAirRtParseRoutineHdr(f);
      const nm = nth(0n, hdr);
      const params = nth(1n, hdr);
      const attrs = nth(3n, hdr);
      const arity = (al_truthy(xaAirRtVariadicRtP(nm)) ? -1n : xaListLen(params));
      const __th_1 = acc;
      const __th_2 = xaSbPut(nm, [nm, null, arity], __th_1);
      const __th_3 = xaAirRtRegEntryAliases(attrs, arity, __th_2);
      return xaAirRtHdrLblLoop(tail(forms), __th_3);
    } else {
      return xaAirRtHdrLblLoop(tail(forms), acc);
    }
  }
}

/** Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers. */
export function xaAirRtFullFnLblMap(): unknown {
  return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(xaAirRtFullMergedForms(), new Map()));
}

/** Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors. */
export function xaAirRtBcloAddSpecs(specs: unknown, m: unknown): unknown {
  if ((specs === null)) {
    return m;
  } else {
    const sp = head(specs);
    const sfx = nth(0n, sp);
    const arity = nth(1n, sp);
    const flbl = ((tail(tail(sp)) === null) ? ("rt_b_" + sfx) : nth(2n, sp));
    const clbl = ("rt_clo_" + sfx);
    return xaAirRtBcloAddSpecs(tail(specs), xaSbPut(clbl, [flbl, arity], m));
  }
}

/** Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand. */
export function xaAirRtBcloTable(): unknown {
  const m0 = xaAirRtBcloAddSpecs([
    ["cons", 2n],
    ["car", 1n],
    ["cdr", 1n],
    ["cadr", 1n],
    ["cddr", 1n],
    ["caar", 1n],
    ["cdar", 1n],
    ["list", -1n],
    ["null", 1n],
    ["not", 1n],
    ["pairp", 1n],
    ["symbolp", 1n],
    ["stringp", 1n],
    ["numberp", 1n],
    ["functionp", 1n],
    ["eq", 2n],
    ["equal", 2n],
    ["append", -1n],
    ["reverse", 1n],
    ["length", 1n],
    ["nth", 2n],
    ["elt", 2n],
    ["assoc", 2n],
    ["member", 2n],
    ["add", -1n],
    ["sub", -1n],
    ["mul", -1n],
    ["div", 2n, "rt_div2"],
    ["mod", 2n, "rt_mod2"],
    ["lt", 2n],
    ["gt", 2n],
    ["le", 2n],
    ["ge", 2n],
    ["num_eq", 2n],
    ["string_length", 1n],
    ["string_ref", 2n],
    ["substring", 3n],
    ["string_append", -1n],
    ["string_downcase", 1n],
    ["char_code", 1n],
    ["string_to_symbol", 1n],
    ["symbol_to_string", 1n],
    ["string_to_number", 1n],
    ["number_to_string", 1n],
    ["funcall", -1n],
    ["apply", -1n],
    ["read_file", 1n],
    ["write_file", 2n],
    ["write_stdout", 1n],
    ["read_line", 0n],
    ["cli_args", 0n],
    ["format_sexp", 1n],
    ["format_program", 1n],
    ["parse_lisp", 1n],
    ["print", -1n],
    ["print_err", -1n],
    ["xa_try", 1n],
    ["error", -1n],
    ["vec", -1n],
    ["vec_ref", 2n],
    ["vec_set", 3n],
    ["vec_len", 1n],
    ["vecp", 1n],
    ["make_map", 0n],
    ["map", -1n, "rt_b_map_new"],
    ["map_get", 2n],
    ["map_put", 3n],
    ["map_has", 2n],
    ["map_del", 2n],
    ["map_len", 1n],
    ["map_keys", 1n],
    ["mapp", 1n],
    ["bytes_byte", 1n],
    ["bytes_u32", 1n],
    ["bytes_u64", 1n],
    ["bytes_concat", 1n],
    ["bytes_patch_u32", 3n],
    ["bytes_write_file", 3n],
    ["spawn", 2n],
    ["self", 0n],
    ["pidp", 1n],
    ["send", 2n],
    ["recv", 0n],
    ["recv_timeout", 1n],
    ["recv_mbox_raw", 1n],
    ["recv_deadline", 1n],
    ["recv_stash_put", 1n],
    ["recv_stash_take", 0n],
    ["monitor", 1n],
    ["node_listen", 2n],
    ["node_connect", 3n],
    ["make_pid", 2n],
    ["char_code_at", 2n],
    ["string_eq_at", 3n],
    ["string_find", 3n],
    ["string_join", 2n],
    ["xa_jit_call", 3n],
    ["xa_jit_sandbox", -1n],
    ["fx_add", 2n],
    ["fx_sub", -1n, "rt_b_fx_sub_v"],
    ["fx_mul", 2n],
    ["fx_div", 2n],
    ["fx_mod", 2n],
    ["fx_lt", 2n],
    ["fx_gt", 2n],
    ["fx_le", 2n],
    ["fx_ge", 2n],
    ["fx_eq", 2n],
    ["fxand", 2n],
    ["fxor", 2n],
    ["fxxor", 2n],
    ["fxshl", 2n],
    ["fxshr", 2n],
    ["sys_argv", 0n],
    ["sys_stat", 1n],
    ["sys_lstat", 1n],
    ["sys_readlink", 1n],
    ["sys_getcwd", 0n],
    ["append_file", 2n],
    ["sys_mkdir", 1n],
    ["sys_rename", 2n],
    ["sys_unlink", 1n],
    ["sys_time_ns", 0n],
    ["sys_readdir", 1n],
    ["sys_exec", 2n],
    ["proc_spawn", 1n],
    ["proc_write", 2n],
    ["proc_read_line", 1n],
    ["proc_wait", 1n],
    ["bytes_u32_at", 2n],
    ["bytes_u64_at", 2n],
    ["mmap_file", 1n],
    ["f64_vec_axpy", 3n],
    ["xa_jit_sandbox_stats", -1n],
    ["unix_listen", 1n],
    ["unix_accept", 1n],
    ["unix_connect", 1n],
    ["unix_read_line_bounded", 3n],
    ["unix_read_line", 1n],
    ["unix_write_bounded", 3n],
    ["unix_write", 2n],
    ["unix_close", 1n],
    ["write_elf_raw", 2n],
    ["shm_ring_attach", 1n],
    ["shm_ring_call", 3n],
    ["shm_ring_close", 1n]
  ], new Map());
  const m1 = xaAirRtBcloAddSpecs([
    ["bytes_skip_ws", 2n],
    ["bytes_scan_atom", 2n],
    ["bytes_find_byte", 3n],
    ["bytes_find_non_ascii", 2n],
    ["bytes_find_byte_in", 4n],
    ["bytes_find_json_special", 3n],
    ["bytes_skip_json_ws", 3n],
    ["strbuf_new", 1n],
    ["strbufp", 1n],
    ["strbuf_len", 1n],
    ["strbuf_to_str", 1n],
    ["strbuf_clear", 1n],
    ["strbuf_push_byte", 2n],
    ["strbuf_push_str", 2n],
    ["strbuf_push_i64", 2n],
    ["strbuf_push_slice", 4n],
    ["bytes_i64_at", 2n],
    ["slice", 3n],
    ["slicep", 1n],
    ["slice_len", 1n],
    ["slice_ref", 2n],
    ["slice_to_string", 1n],
    ["slice_to_symbol", 1n],
    ["slice_eq", 2n],
    ["map_from_pairs", 1n],
    ["map_merge", 2n],
    ["f64_vec_from_list", 1n],
    ["f64_vec_len", 1n],
    ["f64_vec_ref", 2n],
    ["f64_vec_dot", 2n],
    ["f64", 1n],
    ["f64_to_int", 1n],
    ["f64_to_str", 1n],
    ["f64p", 1n],
    ["f64_add", 2n],
    ["f64_sub", 2n],
    ["f64_mul", 2n],
    ["f64_div", 2n],
    ["f64_sqrt", 1n],
    ["f64_lt", 2n],
    ["f64_gt", 2n],
    ["f64_eq", 2n],
    ["pmap", 2n],
    ["len", 1n],
    ["at", 2n],
    ["put", 3n],
    ["str", 1n],
    ["sym", 1n],
    ["int", 1n],
    ["i64_vecp", 1n],
    ["i64_vec_len", 1n],
    ["i64_vec_make", 2n],
    ["i64_vec_from_list", 1n],
    ["i64_vec_ref", 2n],
    ["i64_vec_set", 3n],
    ["i64_vec_sum", 1n],
    ["f64_vec_add", 2n],
    ["f64_vec_mul", 2n],
    ["f64_vec_scale", 2n],
    ["f64_vec_sum", 1n],
    ["f64_vec_set", 3n],
    ["f32_vec_make", 2n],
    ["f32_vec_from_list", 1n],
    ["f32_vecp", 1n],
    ["f64_vecp", 1n],
    ["f32_vec_len", 1n],
    ["f32_vec_ref", 2n],
    ["f32_vec_set", 3n],
    ["f32_vec_dot", 2n],
    ["f32_vec_add", 2n],
    ["f32_vec_scale", 2n],
    ["f32_vec_sum", 1n],
    ["i32_vec_make", 2n],
    ["i32_vec_from_list", 1n],
    ["i32_vecp", 1n],
    ["i32_vec_len", 1n],
    ["i32_vec_ref", 2n],
    ["i32_vec_set", 3n],
    ["i32_vec_add", 2n],
    ["i32_vec_dot", 2n],
    ["i32_vec_sum", 1n],
    ["u8_vec_make", 2n],
    ["u8_vec_from_list", 1n],
    ["u8_vecp", 1n],
    ["u8_vec_len", 1n],
    ["u8_vec_ref", 2n],
    ["u8_vec_set", 3n],
    ["u8_vec_find", 3n],
    ["u8_vec_copy_str", 3n],
    ["u8_vec_sum", 1n],
    ["pmap_vec", 2n],
    ["pfold", 4n],
    ["par_run", 1n],
    ["future", 1n],
    ["force", 1n],
    ["futurep", 1n],
    ["sha256", 1n],
    ["hmac_sha256", 2n],
    ["xa_jit_sandbox_isolated", -1n]
  ], m0);
  const m2 = xaAirRtBcloAddSpecs([
    ["ffi_ptr_add", 2n, "rt_ffi_ptr_add"],
    ["ffi_read_bytes", 2n, "rt_ffi_read_bytes"],
    ["ffi_write_bytes", 3n, "rt_ffi_write_bytes"],
    ["ffi_read_str", 2n, "rt_ffi_read_str"],
    ["ffi_read_cstr", 2n, "rt_ffi_read_cstr"],
    ["ffi_read_i64", 2n, "rt_ffi_read_i64"],
    ["ffi_write_i64", 3n, "rt_ffi_write_i64"],
    ["ffi_read_f64", 2n, "rt_ffi_read_f64"],
    ["ffi_write_f64", 3n, "rt_ffi_write_f64"],
    ["ffi_read_u8", 2n, "rt_ffi_read_u8"],
    ["ffi_write_u8", 3n, "rt_ffi_write_u8"],
    ["ffi_memcpy", 3n, "rt_ffi_memcpy"],
    ["ffi_memset", 3n, "rt_ffi_memset"],
    ["ffi_read_f64_vec", 2n, "rt_ffi_read_f64_vec"],
    ["ffi_read_f64_vec_into", 3n, "rt_ffi_read_f64_vec_into"],
    ["ffi_write_f64_vec", 3n, "rt_ffi_write_f64_vec"],
    ["ffi_read_i64_vec", 2n, "rt_ffi_read_i64_vec"],
    ["ffi_write_i64_vec", 3n, "rt_ffi_write_i64_vec"],
    ["ffi_f64_dot_ptr", 3n, "rt_ffi_f64_dot_ptr"],
    ["ffi_f64_dot_norm_ptr", 3n, "rt_ffi_f64_dot_norm_ptr"],
    ["ffi_alloc_buf", 1n, "rt_ffi_alloc_buf"],
    ["ffi_free_buf", 2n, "rt_ffi_free_buf"],
    ["sys_fd_read_ptr", 3n],
    ["sys_fd_read_exact_ptr", 3n],
    ["sys_fd_write_ptr", 3n],
    ["sys_fd_read_bytes", 2n],
    ["sys_fd_write_bytes", 4n]
  ], m1);
  return m2;
}

/** Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing). */
export function xaAirRtNewBcloP(lbl: unknown, tbl: unknown, seen: unknown): unknown {
  return (
    (al_len(lbl) >= 7n)
      ? (
        (al_at(lbl, 0n) === 114n)
          ? (
            al_truthy(stringEqAt(lbl, 0n, "rt_clo_"))
              ? (al_truthy(xaSbHasP(lbl, tbl)) ? al_bool((!(al_truthy(xaSbHasP(lbl, seen))))) : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Records a referenced builtin closure label once if present in the builtin-closure table. Every table key
 * starts with "rt_clo_", so a non-allocating prefix test rejects all other strings before any hashing.
 */
export function xaAirRtAddBclo(lbl: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((stringp(lbl) && al_truthy(xaAirRtNewBcloP(lbl, tbl, seen)))) {
    return cons(xaSbPut(lbl, true, seen), cons(lbl, acc));
  } else {
    return cons(seen, acc);
  }
}

/** Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label. */
export function xaAirRtResolveCloLbl(cname: unknown): unknown {
  const subnm = (
    ((al_len(cname) >= 7n) && al_equal(al_sub(cname, 0n, 7n), "__xa_b_"))
      ? al_sub(cname, 7n, al_len(cname))
      : cname
  );
  const bi = xaBuiltinInfo(subnm);
  if ((!(bi === null))) {
    return nth(2n, bi);
  } else {
    return cname;
  }
}

/** Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery. */
export function xaAirRtPushVecElems(v: unknown, i: unknown, n: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    return xaAirRtPushVecElems(v, al_wrap((i + 1n)), n, cons(al_at(v, i), stk));
  }
}

/** Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning. */
export function xaAirRtAirTagSymP(x: unknown): unknown {
  return (
    al_eq(x, sym("var")) ||
    (
      al_eq(x, sym("imm-i")) ||
      (
        al_eq(x, sym("imm-sym")) ||
        (
          al_eq(x, sym("imm-f")) ||
          (al_eq(x, sym("imm-b")) || (al_eq(x, sym("type")) || al_eq(x, sym("blk"))))
        )
      )
    )
  );
}

/**
 * Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
 * operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
 */
export function xaAirRtScanListBclos(xs: unknown, stk: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    if ((stk === null)) {
      return cons(seen, acc);
    } else {
      return xaAirRtScanListBclos(head(stk), tail(stk), tbl, seen, acc);
    }
  } else if (pairp(xs)) {
    const hd = head(xs);
    const tl = tail(xs);
    if (pairp(hd)) {
      const h1 = head(hd);
      const h2 = tail(hd);
      if ((pairp(h2) && (tail(h2) === null) && symbolp(h1) && al_truthy(xaAirRtAirTagSymP(h1)))) {
        const v = head(h2);
        if (stringp(v)) {
          if (al_truthy(xaAirRtNewBcloP(v, tbl, seen))) {
            return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(v, true, seen), cons(v, acc));
          } else {
            return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
          }
        } else if ((numberp(v) || (v === null) || f64p(v))) {
          return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
        } else {
          return xaAirRtScanListBclos(h2, ((tl === null) ? stk : cons(tl, stk)), tbl, seen, acc);
        }
      } else {
        return xaAirRtScanListBclos(hd, ((tl === null) ? stk : cons(tl, stk)), tbl, seen, acc);
      }
    } else if (stringp(hd)) {
      if (al_truthy(xaAirRtNewBcloP(hd, tbl, seen))) {
        return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(hd, true, seen), cons(hd, acc));
      } else {
        return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
      }
    } else if (symbolp(hd)) {
      if (al_truthy(xaAirRtAirTagSymP(hd))) {
        return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
      } else {
        const s = symbolToString(hd);
        if (al_truthy(xaAirRtNewBcloP(s, tbl, seen))) {
          return xaAirRtScanListBclos(tl, stk, tbl, xaSbPut(s, true, seen), cons(s, acc));
        } else {
          return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
        }
      }
    } else if (vecp(hd)) {
      return xaAirRtScanListBclos(xaAirRtPushVecElems(hd, 0n, al_len(hd), null), ((tl === null) ? stk : cons(tl, stk)), tbl, seen, acc);
    } else {
      return xaAirRtScanListBclos(tl, stk, tbl, seen, acc);
    }
  } else if ((stringp(xs) || symbolp(xs) || vecp(xs))) {
    return xaAirRtScanListBclos([xs], stk, tbl, seen, acc);
  } else {
    return xaAirRtScanListBclos(null, stk, tbl, seen, acc);
  }
}

/** Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels. */
export function xaAirRtScanSexpBclos(stk: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  return xaAirRtScanListBclos(stk, null, tbl, seen, acc);
}

/** Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels. */
export function xaAirRtCollectInstsBclos(insts: unknown, i: unknown, n: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(seen, acc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    if (((al_len(op) === 9n) && al_equal(op, "h.clo.new"))) {
      const lbl = xaAirRtResolveCloLbl(xaAirVCalleeName(args));
      const res1 = (
        (stringp(lbl) && al_truthy(xaAirRtNewBcloP(lbl, tbl, seen)))
          ? xaAirRtScanListBclos(args, null, tbl, xaSbPut(lbl, true, seen), cons(lbl, acc))
          : xaAirRtScanListBclos(args, null, tbl, seen, acc)
      );
      return xaAirRtCollectInstsBclos(insts, al_wrap((i + 1n)), n, tbl, head(res1), tail(res1));
    } else {
      const res1 = xaAirRtScanListBclos(args, null, tbl, seen, acc);
      return xaAirRtCollectInstsBclos(insts, al_wrap((i + 1n)), n, tbl, head(res1), tail(res1));
    }
  }
}

/** Scans all basic blocks and terminators of a function for referenced builtin closure labels. */
export function xaAirRtCollectBlksBclos(blks: unknown, b: unknown, nb: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return cons(seen, acc);
  } else {
    const blk = xaAirVBlkAt(blks, b);
    const insts = xaAirBlkInsts(blk);
    const r0 = xaAirRtCollectInstsBclos(insts, 0n, xaAirVNinsts(insts), tbl, seen, acc);
    const tm = xaAirBlkTerm(blk);
    const r1 = ((tm === null) ? r0 : xaAirRtScanSexpBclos(xaAirTermArgs(tm), tbl, head(r0), tail(r0)));
    return xaAirRtCollectBlksBclos(blks, al_wrap((b + 1n)), nb, tbl, head(r1), tail(r1));
  }
}

/** Scans all functions in a lowered module for referenced builtin closure labels. */
export function xaAirRtCollectFnsBclos(fns: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return cons(seen, acc);
  } else {
    const blks = xaAirFnBlocks(head(fns));
    const r = xaAirRtCollectBlksBclos(blks, 0n, xaAirVNblks(blks), tbl, seen, acc);
    return xaAirRtCollectFnsBclos(tail(fns), tbl, head(r), tail(r));
  }
}

/** Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes. */
export function xaAirRtCollectBcloRefs(lmod: unknown, cmod: unknown): unknown {
  const tbl = xaAirRtBcloTable();
  const r0 = (
    (lmod === null)
      ? cons(new Map(), null)
      : xaAirRtCollectFnsBclos(xaAirModFuncs(lmod), tbl, new Map(), null)
  );
  const r1 = ((lmod === null) ? r0 : xaAirRtScanSexpBclos(xaAirModData(lmod), tbl, head(r0), tail(r0)));
  const r2 = ((cmod === null) ? r1 : xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, head(r1), tail(r1)));
  const r3 = ((cmod === null) ? r2 : xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, head(r2), tail(r2)));
  return reverse(tail(r3));
}

/** Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label. */
export function xaAirRtTrapLabel(kind: unknown): unknown {
  if (al_equal(kind, "type")) {
    return "rt_err_type";
  } else if (al_equal(kind, "pair")) {
    return "rt_err_pair";
  } else if (al_equal(kind, "int")) {
    return "rt_err_not_num";
  } else if (al_equal(kind, "i64")) {
    return "rt_err_i64_val";
  } else if (al_equal(kind, "bounds")) {
    return "rt_prim_oob";
  } else if (al_equal(kind, "div0")) {
    return "rt_div_zero";
  } else if (al_equal(kind, "arity")) {
    return "rt_err_arity";
  } else if (al_equal(kind, "overflow")) {
    return "rt_err_i64raw_ovf";
  } else if (al_equal(kind, "cap")) {
    return "rt_sb_cap_err";
  } else if (al_equal(kind, "stack")) {
    return "rt_sb_stack_err";
  } else if (al_equal(kind, "fuel")) {
    return "rt_sandbox_fuel_err";
  } else if (al_equal(kind, "oom")) {
    return "rt_gc_oom";
  } else {
    return "rt_err_type";
  }
}

/** Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee. */
export function xaAirRtShakeAddCloRef(cname: unknown, acc: unknown): unknown {
  const subnm = (
    ((al_len(cname) >= 7n) && al_equal(al_sub(cname, 0n, 7n), "__xa_b_"))
      ? al_sub(cname, 7n, al_len(cname))
      : cname
  );
  const bi = xaBuiltinInfo(subnm);
  if ((bi === null)) {
    return cons(cname, acc);
  } else {
    return cons(nth(1n, bi), cons(nth(2n, bi), acc));
  }
}

/** Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking. */
export function xaAirRtShakeFnRefsInst(ins: unknown, acc: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))) {
    return cons(xaAirVCalleeName(args), acc);
  } else if (al_equal(op, "l.sym.addr")) {
    return cons(
      (() => {
        const a0 = xaAirVOpArg1(nth(0n, args));
        if (stringp(a0)) {
          return a0;
        } else {
          return al_str(a0);
        }
      })(),
      acc
    );
  } else if (al_equal(op, "h.clo.new")) {
    const acc1 = ((xaListLen(args) > 1n) ? cons("rt_alloc_clo", acc) : acc);
    return xaAirRtShakeAddCloRef(xaAirVCalleeName(args), acc1);
  } else if (al_equal(op, "h.const")) {
    if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      return cons(
        (() => {
          const a0 = xaAirVOpArg1(head(args));
          if (stringp(a0)) {
            return a0;
          } else {
            return al_str(a0);
          }
        })(),
        acc
      );
    } else {
      return acc;
    }
  } else if (al_equal(op, "h.arena.enter")) {
    return cons("rt_arena_enter", acc);
  } else if (al_equal(op, "h.arena.exit")) {
    return cons("rt_arena_exit", cons("rt_arena_exit_mv", acc));
  } else if (al_equal(op, "h.catch.enter")) {
    return cons("rt_err_catch_depth", acc);
  } else if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return cons("rt_call_clo", acc);
  } else if ((al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill"))) {
    return cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)));
  } else if (al_equal(op, "l.store.wb")) {
    return cons("rt_rem_slot", acc);
  } else if ((al_equal(op, "l.sdiv") ||
    al_equal(op, "l.udiv") ||
    al_equal(op, "l.srem") ||
    al_equal(op, "l.urem"))) {
    return cons("rt_div_zero", acc);
  } else {
    return acc;
  }
}

/** Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps). */
export function xaAirRtShakeFnRefsTerm(tm: unknown, acc: unknown): unknown {
  if ((tm === null)) {
    return acc;
  } else {
    const op0 = xaAirTermOp(tm);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      return cons(xaAirVCalleeName(args), acc);
    } else if (al_equal(op, "tailcall.clo")) {
      return cons("rt_call_clo", acc);
    } else if (al_equal(op, "h.catch-ret")) {
      return cons("rt_arena_unwind_to", cons("rt_unwind_return", acc));
    } else if (al_equal(op, "trap")) {
      if (pairp(args)) {
        const k0 = xaAirVOpArg1(head(args));
        const kind = (stringp(k0) ? k0 : al_str(k0));
        return cons((al_equal(kind, "user") ? "rt_b_error" : xaAirRtTrapLabel(kind)), acc);
      } else {
        return acc;
      }
    } else if (al_equal(op, "unreachable")) {
      return cons("rt_err_type", acc);
    } else {
      return acc;
    }
  }
}

/** Collects runtime routine references across all instructions in a basic block. */
export function xaAirRtShakeScanInsts(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirRtShakeScanInsts(insts, al_wrap((i + 1n)), n, xaAirRtShakeFnRefsInst(xaAirVInstAt(insts, i), acc));
  }
}

/** Collects runtime routine references across all blocks and terminators of an AIR function. */
export function xaAirRtShakeScanBlks(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const __th_1 = acc;
    const __th_2 = xaAirRtShakeScanInsts(insts, 0n, xaAirVNinsts(insts), __th_1);
    const __th_3 = xaAirRtShakeFnRefsTerm(xaAirBlkTerm(blk), __th_2);
    return xaAirRtShakeScanBlks(blks, al_wrap((i + 1n)), n, __th_3);
  }
}

/** Scans every function in a user AIR module to seed the runtime tree-shaker root set. */
export function xaAirRtShakeScanModFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaAirRtShakeScanModFns(tail(fns), xaAirRtShakeScanBlks(blks, 0n, xaAirVNblks(blks), acc));
  }
}

/** Maps each (entry ...) alias label back to its canonical defining routine name. */
export function xaAirRtShakeCollectEntryNames(names: unknown, canon: unknown, aliasM: unknown): unknown {
  if ((names === null)) {
    return aliasM;
  } else {
    return xaAirRtShakeCollectEntryNames(tail(names), canon, xaSbPut(al_str(head(names)), canon, aliasM));
  }
}

/** Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map. */
export function xaAirRtShakeRegAttrAliases(attrs: unknown, canon: unknown, aliasM: unknown): unknown {
  if ((attrs === null)) {
    return aliasM;
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(al_str(head(it)), "entry"))) {
      return xaAirRtShakeRegAttrAliases(tail(attrs), canon, xaAirRtShakeCollectEntryNames(tail(it), canon, aliasM));
    } else {
      return xaAirRtShakeRegAttrAliases(tail(attrs), canon, aliasM);
    }
  }
}

/** Builds function-lookup, alias-to-canonical, and always-kept rt_err_* maps for lowered runtime tree shaking. */
export function xaAirRtShakeBuildRtMaps(fns: unknown, fnM: unknown, aliasM: unknown, alwaysAcc: unknown): unknown {
  if ((fns === null)) {
    return [fnM, aliasM, alwaysAcc];
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const fnM1 = xaSbPut(nm, fn, fnM);
    const aliasM1 = xaAirRtShakeRegAttrAliases(xaAirFnAttrs(fn), nm, xaSbPut(nm, nm, aliasM));
    const alw1 = (
      ((al_len(nm) >= 7n) && al_equal(al_sub(nm, 0n, 7n), "rt_err_"))
        ? cons(nm, alwaysAcc)
        : alwaysAcc
    );
    return xaAirRtShakeBuildRtMaps(tail(fns), fnM1, aliasM1, alw1);
  }
}

/** Computes transitive reachability over lowered AIR runtime functions from the root worklist. */
export function xaAirRtShakeWorklist(wl: unknown, visited: unknown, aliasM: unknown, fnM: unknown): unknown {
  if ((wl === null)) {
    return visited;
  } else {
    const sym_2 = head(wl);
    const rest = tail(wl);
    const ch = (stringp(sym_2) ? xaSbGet(sym_2, aliasM) : null);
    if ((ch === null)) {
      return xaAirRtShakeWorklist(rest, visited, aliasM, fnM);
    } else {
      const cname = tail(ch);
      if ((!(xaSbGet(cname, visited) === null))) {
        return xaAirRtShakeWorklist(rest, visited, aliasM, fnM);
      } else {
        const visited1 = xaSbPut(cname, true, visited);
        const fh = xaSbGet(cname, fnM);
        const blks = ((fh === null) ? null : xaAirFnBlocks(tail(fh)));
        const refs = ((blks === null) ? null : xaAirRtShakeScanBlks(blks, 0n, xaAirVNblks(blks), null));
        return xaAirRtShakeWorklist(xaRevPrepend(refs, rest), visited1, aliasM, fnM);
      }
    }
  }
}

/** Filters a runtime function list down to routines reached by the tree-shaker. */
export function xaAirRtShakeFilterFns(fns: unknown, visited: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    return xaAirRtShakeFilterFns(tail(fns), visited, ((xaSbGet(xaAirFnName(fn), visited) === null) ? acc : cons(fn, acc)));
  }
}

/** Tree-shakes an already-lowered AIR runtime module against user-module references, core GC/error roots, and extra roots. */
export function xaAirRtShakeMod(userMod: unknown, rtMod: unknown, extraRoots: unknown): unknown {
  const rtFns = xaAirModFuncs(rtMod);
  const maps = xaAirRtShakeBuildRtMaps(rtFns, new Map(), new Map(), null);
  const fnM = nth(0n, maps);
  const aliasM = nth(1n, maps);
  const errRoots = nth(2n, maps);
  const coreRoots = [
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_gc_run",
    "rt_gc_copy",
    "rt_gc_scan_obj",
    "rt_gc_scan_range",
    "rt_gc_sweep_syms",
    "rt_gc_grow_for",
    "rt_intern_buf",
    "rt_b_string_to_symbol",
    "rt_str_alloc",
    "rt_sb_stack_err",
    "rt_div_zero",
    "rt_prim_oob",
    "rt_b_error",
    "rt_fatal_str",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_arena_enter",
    "rt_arena_exit",
    "rt_arena_exit_mv",
    "rt_arena_unwind_to",
    "rt_alloc_clo"
  ];
  const uRefs = ((userMod === null) ? null : xaAirRtShakeScanModFns(xaAirModFuncs(userMod), null));
  const wl0 = xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)));
  const visited = xaAirRtShakeWorklist(wl0, new Map(), aliasM, fnM);
  const keptFns = xaAirRtShakeFilterFns(rtFns, visited, null);
  return xaAirMkMod(xaAirModName(rtMod), xaAirModData(rtMod), keptFns, xaAirModAttrs(rtMod));
}

/** Pushes a list of raw Alien-S v2 AST subforms onto the pre-lowering reachability scan stack. */
export function xaAirRtRawPushList(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaAirRtRawPushList(tail(xs), cons(head(xs), stk));
  }
}

/** Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning. */
export function xaAirRtRawPushLetInits(bs: unknown, stk: unknown): unknown {
  if ((bs === null)) {
    return stk;
  } else {
    const b = head(bs);
    if ((pairp(b) && (xaListLen(b) >= 3n))) {
      return xaAirRtRawPushLetInits(tail(bs), cons(nth(2n, b), stk));
    } else {
      return xaAirRtRawPushLetInits(tail(bs), stk);
    }
  }
}

/** Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies. */
export function xaAirRtRawScanBody(stk: unknown, target: unknown, bcloTbl: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const form = head(stk);
    const rem = tail(stk);
    if (stringp(form)) {
      if (((al_len(form) >= 7n) && al_equal(al_sub(form, 0n, 7n), "rt_clo_"))) {
        const h = xaSbGet(form, bcloTbl);
        return xaAirRtRawScanBody(rem, target, bcloTbl, ((h === null) ? cons(form, acc) : cons(head(tail(h)), cons(form, acc))));
      } else {
        return xaAirRtRawScanBody(rem, target, bcloTbl, acc);
      }
    } else if ((!pairp(form))) {
      return xaAirRtRawScanBody(rem, target, bcloTbl, acc);
    } else if ((!al_truthy(xaAirProperListP(form)))) {
      return xaAirRtRawScanBody(cons(head(form), cons(tail(form), rem)), target, bcloTbl, acc);
    } else {
      const hd = xaAirRtKwStr(head(form));
      if (al_equal(hd, "impl")) {
        const branch = xaAirRtPickImpl(tail(form), target);
        return xaAirRtRawScanBody(((branch === null) ? rem : xaAirRtRawPushList(branch, rem)), target, bcloTbl, acc);
      } else if ((al_equal(hd, "let") || al_equal(hd, "let*"))) {
        const stk1 = xaAirRtRawPushList(tail(tail(form)), rem);
        const stk2 = xaAirRtRawPushLetInits(nth(1n, form), stk1);
        return xaAirRtRawScanBody(stk2, target, bcloTbl, acc);
      } else if (al_equal(hd, "let-mv")) {
        const stk1 = xaAirRtRawPushList(tail(tail(tail(form))), rem);
        const stk2 = cons(nth(2n, form), stk1);
        return xaAirRtRawScanBody(stk2, target, bcloTbl, acc);
      } else if ((al_equal(hd, "call") ||
        al_equal(hd, "call-void") ||
        al_equal(hd, "call-rt") ||
        al_equal(hd, "tailcall"))) {
        const nm = xaAirRtLblStr(nth(1n, form));
        const stk1 = xaAirRtRawPushList(tail(tail(form)), rem);
        return xaAirRtRawScanBody(stk1, target, bcloTbl, (stringp(nm) ? cons(nm, acc) : acc));
      } else if ((al_equal(hd, "call-ext") ||
        al_equal(hd, "call-ext-raw") ||
        al_equal(hd, "call-ext-void") ||
        al_equal(hd, "call-ext-raw-void"))) {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(tail(tail(form))), rem), target, bcloTbl, acc);
      } else if ((al_equal(hd, "call-ext-ty") || al_equal(hd, "call-ext-raw-ty"))) {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(tail(tail(tail(form)))), rem), target, bcloTbl, acc);
      } else if ((al_equal(hd, "sys") || al_equal(hd, "sys-void"))) {
        const stk1 = xaAirRtRawPushList(tail(tail(form)), rem);
        if (al_truthy(xaAirRtTargetPalSysP(target))) {
          return xaAirRtRawScanBody(stk1, target, bcloTbl, cons(xaAirRtSysPalName(xaAirRtLblStr(nth(1n, form))), acc));
        } else {
          return xaAirRtRawScanBody(stk1, target, bcloTbl, acc);
        }
      } else if ((al_equal(hd, "sym-addr") || al_equal(hd, "data") || al_equal(hd, "sym"))) {
        const nm = xaAirRtLblStr(nth(1n, form));
        return xaAirRtRawScanBody(rem, target, bcloTbl, (stringp(nm) ? cons(nm, acc) : acc));
      } else if ((al_equal(hd, "call-clo") || al_equal(hd, "tailcall-clo"))) {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(form), rem), target, bcloTbl, cons("rt_call_clo", acc));
      } else if ((al_equal(hd, "sdiv") || al_equal(hd, "udiv") || al_equal(hd, "srem") || al_equal(hd, "urem"))) {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(form), rem), target, bcloTbl, cons("rt_div_zero", acc));
      } else if ((al_equal(hd, "xa-s-byte-at") || al_equal(hd, "xa-s-load-u64") || al_equal(hd, "xa-s-byte-put"))) {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(tail(form)), rem), target, bcloTbl, cons("rt_prim_oob", acc));
      } else if (al_equal(hd, "trap")) {
        const kind = xaAirRtKwStr(nth(1n, form));
        return xaAirRtRawScanBody(rem, target, bcloTbl, cons((al_equal(kind, "user") ? "rt_b_error" : xaAirRtTrapLabel(kind)), acc));
      } else {
        return xaAirRtRawScanBody(xaAirRtRawPushList(tail(form), rem), target, bcloTbl, acc);
      }
    }
  }
}

/** Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass. */
export function xaAirRtRawBuildMapsAndLbls(forms: unknown, bodyM: unknown, aliasM: unknown, sigs: unknown, errAcc: unknown, lblM: unknown): unknown {
  if ((forms === null)) {
    return [bodyM, aliasM, sigs, errAcc, lblM];
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const hdr = xaAirRtParseRoutineHdr(f);
      const nm = nth(0n, hdr);
      const params = nth(1n, hdr);
      const rets = nth(2n, hdr);
      const attrs = nth(3n, hdr);
      const body = nth(4n, hdr);
      const arity = (al_truthy(xaAirRtVariadicRtP(nm)) ? -1n : xaListLen(params));
      const bodyM1 = xaSbPut(nm, body, bodyM);
      const aliasM1 = xaAirRtShakeRegAttrAliases(attrs, nm, xaSbPut(nm, nm, aliasM));
      const sigs1 = xaSbPut(nm, rets, sigs);
      const err1 = (((al_len(nm) >= 7n) && al_equal(al_sub(nm, 0n, 7n), "rt_err_")) ? cons(nm, errAcc) : errAcc);
      const lblM1 = xaAirRtRegEntryAliases(attrs, arity, xaSbPut(nm, [nm, null, arity], lblM));
      return xaAirRtRawBuildMapsAndLbls(tail(forms), bodyM1, aliasM1, sigs1, err1, lblM1);
    } else {
      return xaAirRtRawBuildMapsAndLbls(tail(forms), bodyM, aliasM, sigs, errAcc, lblM);
    }
  }
}

/** Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking. */
export function xaAirRtRawBuildMaps(forms: unknown, bodyM: unknown, aliasM: unknown, sigs: unknown, errAcc: unknown): unknown {
  const r = xaAirRtRawBuildMapsAndLbls(forms, bodyM, aliasM, sigs, errAcc, new Map());
  return [nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r)];
}

/** Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering. */
export function xaAirRtRawWorklist(wl: unknown, visited: unknown, aliasM: unknown, bodyM: unknown, target: unknown, bcloTbl: unknown): unknown {
  if ((wl === null)) {
    return visited;
  } else {
    const sym_2 = head(wl);
    const rest = tail(wl);
    const ch = (stringp(sym_2) ? xaSbGet(sym_2, aliasM) : null);
    if ((ch === null)) {
      return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl);
    } else {
      const cname = tail(ch);
      if ((!(xaSbGet(cname, visited) === null))) {
        return xaAirRtRawWorklist(rest, visited, aliasM, bodyM, target, bcloTbl);
      } else {
        const visited1 = xaSbPut(cname, true, visited);
        const bh = xaSbGet(cname, bodyM);
        const refs = ((bh === null) ? null : xaAirRtRawScanBody(tail(bh), target, bcloTbl, null));
        return xaAirRtRawWorklist(xaRevPrepend(refs, rest), visited1, aliasM, bodyM, target, bcloTbl);
      }
    }
  }
}

/** Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking. */
export function xaAirRtRawFilterForms(forms: unknown, visited: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const nm = xaAirRtRoutineName(f);
      return xaAirRtRawFilterForms(tail(forms), visited, ((xaSbGet(nm, visited) === null) ? acc : cons(f, acc)));
    } else {
      return xaAirRtRawFilterForms(tail(forms), visited, cons(f, acc));
    }
  }
}

/** Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds). */
export function xaAirRtStaticTargetP(target: unknown): unknown {
  return al_bool((!(xaAirRtInListP("static", xaAirRtTargetChain(target)) === null)));
}

/** Maps every label declared by a PAL data form list to t. */
export function xaAirRtPalDataLabelSet(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    return xaAirRtPalDataLabelSet(tail(ds), xaSbPut(nth(1n, head(ds)), true, m));
  }
}

/** Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) needed by zero-libc raw-buffer builtins. */
export function xaAirRtPalFfiStrP(nm: unknown): unknown {
  return (al_bool((al_len(nm) >= 9n)) && al_equal(al_sub(nm, 0n, 9n), "rt_d_ffi_"));
}

/** Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`). */
export function xaAirRtPalNonffiLabelSet(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    const nm = nth(1n, head(ds));
    return xaAirRtPalNonffiLabelSet(tail(ds), (al_truthy(xaAirRtPalFfiStrP(nm)) ? m : xaSbPut(nm, true, m)));
  }
}

/**
 * Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
 * targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
 */
export function xaAirRtDropPalData(forms: unknown, palM: unknown, keepFfi: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xaAirRtDropPalData(tail(forms), palM, keepFfi, (
      (pairp(f) &&
        al_equal(xaAirRtKwStr(head(f)), "data") &&
        pairp(tail(f)) &&
        stringp(nth(1n, f)) &&
        al_truthy(xaSbHasP(nth(1n, f), palM)) &&
        (!(al_truthy(keepFfi) && al_truthy(xaAirRtPalFfiStrP(nth(1n, f))))))
        ? acc
        : cons(f, acc)
    ));
  }
}

/** Returns the GC, allocation, symbol, arena and error routines every shaken raw runtime keeps, whatever the program. */
export function xaAirRtShakeCoreRoots(): unknown {
  return [
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_gc_run",
    "rt_gc_copy",
    "rt_gc_scan_obj",
    "rt_gc_scan_range",
    "rt_gc_sweep_syms",
    "rt_gc_grow_for",
    "rt_intern_buf",
    "rt_b_string_to_symbol",
    "rt_str_alloc",
    "rt_sb_stack_err",
    "rt_div_zero",
    "rt_prim_oob",
    "rt_b_error",
    "rt_fatal_str",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_arena_enter",
    "rt_arena_exit",
    "rt_arena_exit_mv",
    "rt_arena_unwind_to",
    "rt_alloc_clo"
  ];
}

/**
 * Select reachable raw routines and, for static x86 ELFs only, their portable data pre-interns (also dropping PAL-only
 * data on static targets), keeping complete signatures and function label map for lowering and lookup.
 */
export function xaAirRtShakenRawFromRefsOpts(target: unknown, uRefs: unknown, extraRoots: unknown, trimData: unknown, index: unknown): unknown {
  const forms = xaAirRtFullMergedFormsFor(target);
  const maps = xaAirRtRawBuildMapsAndLbls(forms, new Map(), new Map(), xaAirRtDefaultSigs(), null, new Map());
  const bodyM = nth(0n, maps);
  const aliasM = nth(1n, maps);
  const sigs = nth(2n, maps);
  const errRoots = nth(3n, maps);
  const lblMap = xaAirRtAddTrampLbls(nth(4n, maps));
  const wl0 = xaRevPrepend(errRoots, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(extraRoots, uRefs)));
  const bcloTbl = xaAirRtBcloTable();
  const visited = (
    al_truthy(trimData)
      ? xaAirRtRawWorklistIndexed(wl0, new Map(), aliasM, bodyM, target, bcloTbl, index)
      : xaAirRtRawWorklist(wl0, new Map(), aliasM, bodyM, target, bcloTbl)
  );
  const keptForms0 = xaAirRtRawFilterForms(forms, visited, null);
  const keptForms = (
    al_truthy(xaAirRtStaticTargetP(target))
      ? xaAirRtDropPalData(keptForms0, xaAirRtPalDataLabelSet(xaAirRtPalData(), new Map()), al_bool((!(xaSbGet("rt_ffi_trap_msg", visited) === null))), null)
      : keptForms0
  );
  const dr = xaAirRtSplitModItems(keptForms, null, null);
  return [
    (al_truthy(trimData) ? xaAirRtRawLiveData(head(dr), visited, null) : head(dr)),
    tail(dr),
    sigs,
    lblMap
  ];
}

/** Pre-shakes raw merged runtime routines before lowering to skip dead routines, returning (rt-mod . full-lbl-map). */
export function xaAirRtShakenModFromRefsOpts(target: unknown, uRefs: unknown, extraRoots: unknown, fixEffP: unknown): unknown {
  const raw = xaAirRtShakenRawFromRefs(target, uRefs, extraRoots);
  const fns0 = xaAirRtLowerRoutines(nth(1n, raw), target, nth(2n, raw));
  const fns = (al_truthy(fixEffP) ? xaAirLFixEffectsOpts(fns0, true) : fns0);
  return cons(xaAirMkMod("xa_rt_full", nth(0n, raw), fns, ["privileged"]), nth(3n, raw));
}

/**
 * Splits the complete merged runtime WITHOUT lowering its routines, returning (data rforms sigs full-lbl-map);
 * lowering each rform with `xa-air-rt-lower-routine-sigs` reproduces `xa-air-rt-full-mod-and-lbl-map` exactly.
 */
export function xaAirRtFullRawAndLblMap(): unknown {
  const forms = xaAirRtFullMergedForms();
  const sigs = xaAirRtScanModSigs(forms, xaAirRtDefaultSigs());
  const dr = xaAirRtSplitModItems(forms, null, null);
  return [head(dr), tail(dr), sigs, xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(forms, new Map()))];
}

/** Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups). */
export function xaAirRtRformNamesMap(rforms: unknown, m: unknown): unknown {
  if ((rforms === null)) {
    return m;
  } else {
    const nm = xaAirRtRoutineName(head(rforms));
    return xaAirRtRformNamesMap(tail(rforms), (stringp(nm) ? xaSbPut(nm, true, m) : m));
  }
}

/**
 * Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
 * of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
 */
export function xaAirRtFnBcloList(fn: unknown, tbl: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  return reverse(tail(xaAirRtCollectBlksBclos(blks, 0n, xaAirVNblks(blks), tbl, new Map(), null)));
}

/** Per-function builtin-closure label lists for a lowered function list (module order). */
export function xaAirRtFnsBcloLists(fns: unknown, tbl: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirRtFnsBcloLists(tail(fns), tbl, cons(xaAirRtFnBcloList(head(fns), tbl), acc));
  }
}

/** Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair. */
export function xaAirRtMergeBcloList(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(seen, acc);
  } else if (al_truthy(xaSbHasP(head(xs), seen))) {
    return xaAirRtMergeBcloList(tail(xs), seen, acc);
  } else {
    return xaAirRtMergeBcloList(tail(xs), xaSbPut(head(xs), true, seen), cons(head(xs), acc));
  }
}

/**
 * Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
 * matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
 */
export function xaAirRtMergeFnBcloLists(lists: unknown, seen: unknown, acc: unknown): unknown {
  if ((lists === null)) {
    return cons(seen, acc);
  } else {
    const m = xaAirRtMergeBcloList(head(lists), seen, acc);
    return xaAirRtMergeFnBcloLists(tail(lists), head(m), tail(m));
  }
}

/**
 * Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
 * (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
 */
export function xaAirRtBcloRefsFromFnLists(fnLists: unknown, data: unknown, cmod: unknown, tbl: unknown): unknown {
  const r0 = xaAirRtMergeFnBcloLists(fnLists, new Map(), null);
  const r1 = xaAirRtScanSexpBclos(data, tbl, head(r0), tail(r0));
  const r2 = ((cmod === null) ? r1 : xaAirRtScanSexpBclos(xaCmodXcmdata(cmod), tbl, head(r1), tail(r1)));
  const r3 = ((cmod === null) ? r2 : xaAirRtScanSexpBclos(xaCmodXcmquos(cmod), tbl, head(r2), tail(r2)));
  return reverse(tail(r3));
}

/** Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup. */
export function xaAirRtShakenModAndLblMapOpts(target: unknown, userLmod: unknown, extraRoots: unknown, fixEffP: unknown): unknown {
  const uRefs = ((userLmod === null) ? null : xaAirRtShakeScanModFns(xaAirModFuncs(userLmod), null));
  return xaAirRtShakenModFromRefsOpts(target, uRefs, extraRoots, fixEffP);
}

/** Pre-shakes and lowers the portable runtime (without effect fixup) together with its full label map. */
export function xaAirRtShakenModAndLblMap(target: unknown, userLmod: unknown, extraRoots: unknown): unknown {
  return xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, null);
}

/** Returns only the pre-shaken lowered AIR runtime module for a user program and extra roots. */
export function xaAirRtShakenMod(target: unknown, userLmod: unknown, extraRoots: unknown): unknown {
  return head(xaAirRtShakenModAndLblMapOpts(target, userLmod, extraRoots, null));
}

/** Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table. */
export function xaAirRtJitSymsDedup(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const s = head(xs);
    if ((stringp(s) && (xaSbGet(s, seen) === null))) {
      return xaAirRtJitSymsDedup(tail(xs), xaSbPut(s, true, seen), cons(s, acc));
    } else {
      return xaAirRtJitSymsDedup(tail(xs), seen, acc);
    }
  }
}

/**
 * Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
 * `rt_tail_guard_chk`) onto an xa-asm accumulator.
 * Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
 * rax = guard code (0 = MV truncation only, 1..21 = primitive type guard + MV truncation).
 * Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 45-bit exact-order guard state):
 *   bits  2..21: mask_B  (non-fix guards inner to the most recent fix guard)
 *   bit   22   : has_fix (whether code 1 / i64 guard is active)
 *   bits 23..44: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 23)
 */
export function xaAirRtEmitTailGuardX64Onto(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_tail_guard"),
    push(0n),
    push(1n),
    push(7n),
    leaRip(7n, "rt_tail_guard_ret"),
    movRm(1n, 4n, 24n),
    cmpRr(1n, 7n),
    jcc("ne", ".Lrt_tg_push_new"),
    cmpRi(0n, 0n),
    jcc("e", ".Lrt_tg_go"),
    cmpRi(0n, 1n),
    jcc("ne", ".Lrt_tg_upd_b"),
    movRm(1n, 4n, 32n),
    movRr(7n, 1n),
    andRi(7n, 4194300n),
    shlRi(7n, 23n),
    andRi(1n, -4194304n),
    orRr(1n, 7n),
    orRi(1n, 4194304n),
    movMr(4n, 32n, 1n),
    jmp(".Lrt_tg_go"),
    label(".Lrt_tg_upd_b"),
    movRr(1n, 0n),
    movRi(7n, 1n),
    shlRcl(7n),
    movRm(1n, 4n, 32n),
    orRr(1n, 7n),
    movMr(4n, 32n, 1n),
    label(".Lrt_tg_go"),
    pop(7n),
    pop(1n),
    pop(0n),
    jmpR(11n),
    label(".Lrt_tg_push_new"),
    cmpRi(0n, 0n),
    jcc("e", ".Lrt_tg_push"),
    cmpRi(0n, 1n),
    jcc("ne", ".Lrt_tg_init_b"),
    movRi(0n, 4194304n),
    jmp(".Lrt_tg_push"),
    label(".Lrt_tg_init_b"),
    movRr(1n, 0n),
    movRi(0n, 1n),
    shlRcl(0n),
    label(".Lrt_tg_push"),
    pop(7n),
    pop(1n),
    addRi(4n, 8n),
    push(5n),
    movRr(5n, 4n),
    pushI(0n),
    push(0n),
    callR(11n),
    label("rt_tail_guard_ret"),
    movRm(11n, 5n, -16n),
    andRi(11n, 4194300n),
    call(".Lrt_tg_chk_mask"),
    movRm(11n, 5n, -16n),
    testRi(11n, 4194304n),
    jcc("e", ".Lrt_tg_p3"),
    movRi(11n, 1n),
    call("rt_tail_guard_chk"),
    label(".Lrt_tg_p3"),
    movRm(11n, 5n, -16n),
    shrRi(11n, 23n),
    call(".Lrt_tg_chk_mask"),
    movGsi64(224n, 0n),
    movRr(4n, 5n),
    pop(5n),
    ret(),
    label(".Lrt_tg_chk_mask"),
    cmpRi(11n, 0n),
    jcc("e", ".Lrt_tg_cm_done"),
    push(11n),
    bsfRr(11n, 11n),
    call("rt_tail_guard_chk"),
    pop(11n),
    leaRm(10n, 11n, -1n),
    andRr(11n, 10n),
    jmp(".Lrt_tg_chk_mask"),
    label(".Lrt_tg_cm_done"),
    ret(),
    label("rt_tail_guard_chk"),
    movGsi64(224n, 0n),
    cmpRi(11n, 0n),
    jcc("e", ".Lrt_tg_ok"),
    cmpRi(11n, 1n),
    jcc("ne", ".Lrt_tg_c6"),
    testRi(0n, 7n),
    jcc("e", ".Lrt_tg_ok"),
    movRr(7n, 0n),
    movRr(6n, 0n),
    jmp("rt_err_i64_val"),
    label(".Lrt_tg_c6"),
    cmpRi(11n, 6n),
    jcc("ne", ".Lrt_tg_c17"),
    cmpRi(0n, 7n),
    jcc("e", ".Lrt_tg_ok"),
    movRr(10n, 0n),
    andRi(10n, 7n),
    cmpRi(10n, 1n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_c17"),
    cmpRi(11n, 17n),
    jcc("ne", ".Lrt_tg_c7"),
    movRr(10n, 0n),
    andRi(10n, 7n),
    cmpRi(10n, 0n),
    jcc("e", ".Lrt_tg_ok"),
    cmpRi(10n, 6n),
    jcc("e", ".Lrt_tg_ok"),
    cmpRi(10n, 5n),
    jcc("ne", "rt_err_type"),
    movRm(10n, 0n, -5n),
    andRi(10n, 248n),
    cmpRi(10n, 216n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_c7"),
    cmpRi(11n, 7n),
    jcc("ne", ".Lrt_tg_tags"),
    movRr(10n, 0n),
    andRi(10n, 7n),
    cmpRi(10n, 5n),
    jcc("ne", "rt_err_type"),
    movRm(10n, 0n, -5n),
    andRi(10n, 248n),
    cmpRi(10n, 104n),
    jcc("e", ".Lrt_tg_ok"),
    cmpRi(10n, 120n),
    jcc("e", ".Lrt_tg_ok"),
    cmpRi(10n, 152n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_tags"),
    movRr(10n, 0n),
    andRi(10n, 7n),
    cmpRi(11n, 3n),
    jcc("ne", ".Lrt_tg_t4"),
    cmpRi(10n, 2n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t4"),
    cmpRi(11n, 4n),
    jcc("ne", ".Lrt_tg_t5"),
    cmpRi(10n, 3n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t5"),
    cmpRi(11n, 5n),
    jcc("ne", ".Lrt_tg_t9"),
    cmpRi(10n, 1n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t9"),
    cmpRi(11n, 9n),
    jcc("ne", ".Lrt_tg_t18"),
    cmpRi(10n, 4n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_t18"),
    cmpRi(11n, 18n),
    jcc("ne", ".Lrt_tg_sub"),
    cmpRi(10n, 6n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_sub"),
    cmpRi(10n, 5n),
    jcc("ne", "rt_err_type"),
    movRm(10n, 0n, -5n),
    andRi(10n, 248n),
    cmpRi(11n, 2n),
    jcc("ne", ".Lrt_tg_s8"),
    cmpRi(10n, 216n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s8"),
    cmpRi(11n, 8n),
    jcc("ne", ".Lrt_tg_s10"),
    cmpRi(10n, 168n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s10"),
    cmpRi(11n, 10n),
    jcc("ne", ".Lrt_tg_s11"),
    cmpRi(10n, 200n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s11"),
    cmpRi(11n, 11n),
    jcc("ne", ".Lrt_tg_s12"),
    cmpRi(10n, 72n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s12"),
    cmpRi(11n, 12n),
    jcc("ne", ".Lrt_tg_s13"),
    cmpRi(10n, 136n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s13"),
    cmpRi(11n, 13n),
    jcc("ne", ".Lrt_tg_s14"),
    cmpRi(10n, 56n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s14"),
    cmpRi(11n, 14n),
    jcc("ne", ".Lrt_tg_s15"),
    cmpRi(10n, 88n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s15"),
    cmpRi(11n, 15n),
    jcc("ne", ".Lrt_tg_s16"),
    cmpRi(10n, 184n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s16"),
    cmpRi(11n, 16n),
    jcc("ne", ".Lrt_tg_s19"),
    cmpRi(10n, 248n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s19"),
    cmpRi(11n, 19n),
    jcc("ne", ".Lrt_tg_s20"),
    cmpRi(10n, 176n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s20"),
    cmpRi(11n, 20n),
    jcc("ne", ".Lrt_tg_s21"),
    cmpRi(10n, 120n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_s21"),
    cmpRi(11n, 21n),
    jcc("ne", "rt_err_type"),
    cmpRi(10n, 152n),
    jcc("e", ".Lrt_tg_ok"),
    jmp("rt_err_type"),
    label(".Lrt_tg_ok"),
    ret()
  );
}

/**
 * Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
 * their entry routines and builtin closures.
 */
export function xaAirRtRawFdPtrSymP(s: unknown): unknown {
  return (
    al_equal(s, "rt_b_sys_fd_read_ptr") ||
    (
      al_equal(s, "rt_b_sys_fd_read_exact_ptr") ||
      (
        al_equal(s, "rt_b_sys_fd_write_ptr") ||
        (
          al_equal(s, "rt_clo_sys_fd_read_ptr") ||
          (al_equal(s, "rt_clo_sys_fd_read_exact_ptr") || al_equal(s, "rt_clo_sys_fd_write_ptr"))
        )
      )
    )
  );
}

/**
 * Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
 * sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
 * the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
 */
export function xaAirRtJitSkipKeyP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        ((al_len(s) >= 7n) && al_equal(al_sub(s, 0n, 7n), "rt_lib_"))
          ? true
          : (
            ((al_len(s) >= 7n) && al_equal(al_sub(s, 0n, 7n), "rt_pal_"))
              ? true
              : (
                ((al_len(s) >= 7n) && al_equal(al_sub(s, 0n, 7n), "rt_ffi_"))
                  ? true
                  : (
                    ((al_len(s) >= 12n) && al_equal(al_sub(s, 0n, 12n), "rt_fbip_ffi_"))
                      ? true
                      : (
                        ((al_len(s) >= 11n) && al_equal(al_sub(s, 0n, 11n), "rt_clo_ffi_"))
                          ? true
                          : al_or(xaAirRtRawFdPtrSymP(s), () => al_equal(s, "rt_init_main_tc"))
                      )
                  )
              )
          )
      )
      : null
  );
}

/** Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list. */
export function xaAirRtJitFilterKeys(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    return xaAirRtJitFilterKeys(tail(xs), (al_truthy(xaAirRtJitSkipKeyP(x)) ? acc : cons(x, acc)));
  }
}

/** Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures). */
export function xaAirRtJitSymsFrom(lmap: unknown): unknown {
  const bclo = xaAirRtBcloTable();
  const tramps = [
    "_start",
    "rt_gc_entry",
    "rt_call_clo",
    "rt_call_clo_vec",
    "rt_tail_guard",
    "rt_tail_guard_chk",
    "rt_b_xa_try",
    "rt_unwind_return",
    "rt_bad_ret",
    "rt_try_catch",
    "rt_clone_thread",
    "rt_jit_invoke_tramp",
    "rt_sb_longjmp",
    "rt_sha256_blocks_shani",
    "rt_cons_slow",
    "rt_f64_xmm0_to_int",
    "rt_bytes_notstr",
    "rt_err_i64_r0",
    "rt_err_i64_r1",
    "rt_err_i64_r2",
    "rt_err_i64_r3",
    "rt_err_i64_r4",
    "rt_err_i64_r5",
    "rt_err_i64_r6",
    "rt_err_i64_r7",
    "rt_err_i64_r8",
    "rt_err_i64_r9",
    "rt_err_i64_r10",
    "rt_err_i64_r11",
    "rt_err_i64_r12",
    "rt_err_i64_r13",
    "rt_err_i64_r14",
    "rt_err_i64_r15"
  ];
  const globals = [
    "xa_bss_base",
    "rt_static_roots_start",
    "rt_val_t",
    "rt_val_empty_str",
    "rt_user_cli_list",
    "rt_cli_call_args",
    "rt_static_roots_end",
    "rt_str_empty",
    "rt_jit_symtab",
    "rt_opt_sbworker",
    "rt_dyn_roots_head",
    "rt_mut_roots_head",
    "rt_const_roots_head",
    "rt_arena_stack",
    "rt_rem_head",
    "rt_cli_argc",
    "rt_cli_argv",
    "rt_cli_envp",
    "rt_main_stk_limit",
    "rt_const_frozen",
    "rt_perm_lock",
    "rt_perm_ptr",
    "rt_perm_end",
    "rt_sym_lock",
    "rt_sym_buckets",
    "rt_hash_seed",
    "rt_semi_size",
    "rt_multicore_active",
    "rt_weak_swept",
    "rt_node_id",
    "rt_next_local_id",
    "rt_actor_lock",
    "rt_actor_buckets",
    "rt_mon_fl_lock",
    "rt_mon_freelist",
    "rt_msg_slab_lock",
    "rt_msg_slab_head",
    "rt_msg_slab_cnt",
    "rt_xf_blk_lock",
    "rt_xf_blk_head",
    "rt_xf_blk_cnt",
    "rt_dead_thr_lock",
    "rt_dead_thr_head",
    "rt_pool_lock",
    "rt_pool_inited",
    "rt_pool_nworkers",
    "rt_pool_wake_seq",
    "rt_pool_l0_lock",
    "rt_pool_l0_job",
    "rt_pool_l0_gen",
    "rt_pool_l0_done",
    "rt_pool_l0_scratch",
    "rt_pool_l0_inline_job",
    "rt_pool_l1_lock",
    "rt_pool_l1_job",
    "rt_pool_l1_done",
    "rt_pool_l1_helpers",
    "rt_pool_l1_inline_job",
    "rt_pool_fut_lock",
    "rt_pool_fut_ring",
    "rt_pool_fut_head",
    "rt_pool_fut_tail",
    "rt_peer_lock",
    "rt_peer_buckets",
    "rt_listen_fd",
    "rt_listen_port",
    "rt_tcp_conn_cnt",
    "rt_remote_pend",
    "rt_cpend_next",
    "rt_conn_pend",
    "rt_hs_next",
    "rt_hs_slots",
    "rt_ux_fd_lock",
    "rt_ux_fd_generation",
    "rt_unix_fd_tab",
    "rt_shm_generation",
    "rt_shm_tab",
    "rt_proc_lock",
    "rt_proc_generation",
    "rt_rl_stdin_poison",
    "rt_proc_tab",
    "rt_has_avx2_fma",
    "rt_has_sha_ni"
  ];
  const all = xaAppendFast(
    xaAirRtJitFilterKeys(mapKeys(lmap), null),
    xaAppendFast(tramps, xaAppendFast(globals, xaAirRtJitFilterKeys(mapKeys(bclo), null)))
  );
  return xaAirRtJitSymsDedup(all, new Map(), null);
}

/** Returns the full deduplicated JIT runtime symbol table derived from the full merged label map. */
export function xaAirRtJitSyms(): unknown {
  return xaAirRtJitSymsFrom(xaAirRtFullFnLblMap());
}

/** Tests whether a symbol references any JIT or sandbox runtime entry point or closure. */
export function xaAirRtJitRefP(sym_2: unknown): unknown {
  return (
    al_equal(sym_2, "rt_b_xa_jit_call") ||
    (
      al_equal(sym_2, "rt_b_xa_jit_sandbox") ||
      (
        al_equal(sym_2, "rt_b_xa_jit_sandbox_stats") ||
        (
          al_equal(sym_2, "rt_b_xa_jit_sandbox_isolated") ||
          (
            al_equal(sym_2, "rt_build_jit_symalist") ||
            (
              al_equal(sym_2, "rt_clo_xa_jit_call") ||
              (
                al_equal(sym_2, "rt_clo_xa_jit_sandbox") ||
                (
                  al_equal(sym_2, "rt_clo_xa_jit_sandbox_stats") ||
                  al_equal(sym_2, "rt_clo_xa_jit_sandbox_isolated")
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Reports whether any symbol in a reference list invokes JIT or sandbox runtime support. */
export function xaAirRtAnyJitRefP(refs: unknown): unknown {
  if ((refs === null)) {
    return null;
  } else if (al_truthy(xaAirRtJitRefP(head(refs)))) {
    return true;
  } else {
    return xaAirRtAnyJitRefP(tail(refs));
  }
}

/** Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*). */
export function xaAirRtJitFnNameP(nm: unknown): unknown {
  return (
    al_equal(nm, "xa-jit-compile") ||
    (
      al_equal(nm, "xa-jit-compile-sandbox") ||
      (al_equal(nm, "xa_jit_compile") || al_equal(nm, "xa_jit_compile_sandbox"))
    )
  );
}

/** Reports whether any function in a module is a JIT compiler entry point. */
export function xaAirRtAnyJitFnP(fns: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else if (al_truthy(xaAirRtJitFnNameP(xaAirFnName(head(fns))))) {
    return true;
  } else {
    return xaAirRtAnyJitFnP(tail(fns));
  }
}

/** Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports. */
export function xaAirRtModUsesJitP(lmod: unknown): unknown {
  if ((lmod === null)) {
    return null;
  } else {
    return al_or(
      xaAirRtAnyJitFnP(xaAirModFuncs(lmod)),
      () => al_or(
        xaAirRtAnyJitRefP(xaAirRtShakeScanModFns(xaAirModFuncs(lmod), null)),
        () => xaAirRtAnyJitRefP(xaAirRtCollectBcloRefs(lmod, null))
      )
    );
  }
}

/** Filters candidate JIT symbol names to those actually defined in the linked symbol map. */
export function xaAirRtFilterDefinedSyms(syms: unknown, defMap: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const s = head(syms);
    return xaAirRtFilterDefinedSyms(tail(syms), defMap, ((xaSbGet(s, defMap) === null) ? acc : cons(s, acc)));
  }
}

/** Builds a name-presence map from a list of AIR functions for subset parity assertions. */
export function xaAirRtFnNamesMap(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    return xaAirRtFnNamesMap(tail(fns), xaSbPut(xaAirFnName(head(fns)), true, m));
  }
}

/** Checks that every function in a list is present in a target name map. */
export function xaAirRtFnSubsetP(fns: unknown, targetM: unknown): unknown {
  if ((fns === null)) {
    return true;
  } else if ((xaSbGet(xaAirFnName(head(fns)), targetM) === null)) {
    return null;
  } else {
    return xaAirRtFnSubsetP(tail(fns), targetM);
  }
}

/**
 * True when IR instructions a, b are `(15 r lbl)` (lea-rip) then `(71 360 r)`: lbl becomes the gs:[360] landing pad
 * that rt_sb_longjmp jumps to.
 */
export function xaAirRtM4bPadPairP(a: unknown, b: unknown): unknown {
  return (
    pairp(a) &&
    (
      pairp(b) &&
      (
        al_equal(head(a), 15n) &&
        (al_equal(head(b), 71n) && (al_equal(nth(1n, b), 360n) && al_equal(nth(2n, b), nth(1n, a))))
      )
    )
  );
}

/** Collects, in order, every rt_sb_longjmp landing-pad label the M4b x86-64 trampoline IR xs publishes in gs:[360]. */
export function xaAirRtM4bUnwindPads(xs: unknown, acc: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return reverse(acc);
  } else if (al_truthy(xaAirRtM4bPadPairP(head(xs), head(tail(xs))))) {
    return xaAirRtM4bUnwindPads(tail(tail(xs)), cons(nth(2n, head(xs)), acc));
  } else {
    return xaAirRtM4bUnwindPads(tail(xs), acc);
  }
}

/** Returns the IR instructions after the label `(0 lbl)` in xs, or nil when xs never defines lbl. */
export function xaAirRtM4bAfterLabel(xs: unknown, lbl: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((pairp(head(xs)) && al_equal(head(head(xs)), 0n) && al_equal(nth(1n, head(xs)), lbl))) {
    return tail(xs);
  } else {
    return xaAirRtM4bAfterLabel(tail(xs), lbl);
  }
}

/**
 * True when the straight-line prefix xs of a landing pad (up to its first label, branch, call, ret or jmp-r) reloads
 * each GC-root callee-saved register rbx/r14/r15 from an rbp frame slot (`(2 reg 5 off)`) and keeps it; flags r3/r14/r15
 * record the reloads seen so far, and a later mov-rr / mov-ri / gs load into that register clears its flag.
 */
export function xaAirRtM4bPadReloadsP(xs: unknown, r3: unknown, r14: unknown, r15: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = (pairp(ins) ? head(ins) : -1n);
    const stop = (
      al_equal(op, 0n) ||
      (
        al_equal(op, 5n) ||
        (al_equal(op, 7n) || (al_equal(op, 9n) || (al_equal(op, 21n) || al_equal(op, 60n))))
      )
    );
    const ld = (al_equal(op, 2n) && al_equal(nth(2n, ins), 5n));
    const wr = (al_equal(op, 1n) || (al_equal(op, 4n) || al_equal(op, 70n)));
    const dst = ((al_truthy(ld) || al_truthy(wr)) ? nth(1n, ins) : -1n);
    if (al_truthy(stop)) {
      return (al_truthy(r3) ? (al_truthy(r14) ? r15 : null) : null);
    } else {
      return xaAirRtM4bPadReloadsP(tail(xs), (al_equal(dst, 3n) ? ld : r3), (al_equal(dst, 14n) ? ld : r14), (al_equal(dst, 15n) ? ld : r15));
    }
  }
}

/**
 * Returns the landing pads in lbls whose straight-line prefix in the trampoline IR ir reaches a call (or any branch)
 * before reloading rbx/r14/r15 from the counted frame. rt_sb_longjmp restores the entry-time TC+376..392 copies,
 * which no GC updates, and rt_gc_entry pushes those registers as roots.
 */
export function xaAirRtM4bStalePads(ir: unknown, lbls: unknown, acc: unknown): unknown {
  if ((lbls === null)) {
    return reverse(acc);
  } else {
    return xaAirRtM4bStalePads(ir, tail(lbls), (
      al_truthy(xaAirRtM4bPadReloadsP(xaAirRtM4bAfterLabel(ir, head(lbls)), null, null, null))
        ? acc
        : cons(head(lbls), acc)
    ));
  }
}

/** True when the string s is an element of the list xs. */
export function xaAirRtM4bStrInP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xaAirRtM4bStrInP(s, tail(xs));
  }
}

/**
 * Verifies the full M4b merged runtime on x86-64 and aarch64, label-map parity, pre-shaken vs post-shaken soundness,
 * and that every x86-64 rt_sb_longjmp landing pad reloads its GC-updated rbx/r14/r15 before any call.
 */
export function xaAirRtM4bSelftest(): unknown {
  const mX64 = xaAirRtFullMod("x86-64");
  const mA64 = xaAirRtFullMod("aarch64");
  const vx64 = xaAirVerifyModOpts(mX64, true);
  const va64 = xaAirVerifyModOpts(mA64, true);
  const e0 = (
    al_truthy(head(vx64))
      ? null
      : cons(("x64 full verify failed: " + al_str(nth(1n, vx64))), null)
  );
  const e1 = (al_truthy(head(va64)) ? e0 : cons(("a64 full verify failed: " + al_str(nth(1n, va64))), e0));
  const lmap = xaAirRtFullFnLblMap();
  const loweredLmap = (() => {
    const __th_1 = xaAirRtBuildFnLblLoop(xaAirModFuncs(mX64), new Map());
    const __th_2 = xaSbPut("rt_gc_entry", ["rt_gc_entry", null, 0n], __th_1);
    const __th_3 = xaSbPut("rt_call_clo", ["rt_call_clo", null, 3n], __th_2);
    const __th_4 = xaSbPut("rt_call_clo_vec", ["rt_call_clo_vec", null, 2n], __th_3);
    const __th_5 = xaSbPut("rt_b_xa_try", ["rt_b_xa_try", null, 1n], __th_4);
    const __th_6 = xaSbPut("rt_unwind_return", ["rt_unwind_return", null, 1n], __th_5);
    const __th_7 = xaSbPut("rt_clone_thread", ["rt_clone_thread", null, 4n], __th_6);
    const __th_8 = xaSbPut("rt_jit_invoke_tramp", ["rt_jit_invoke_tramp", null, 7n], __th_7);
    const __th_9 = xaSbPut("rt_sb_longjmp", ["rt_sb_longjmp", null, 1n], __th_8);
    const __th_10 = xaSbPut("rt_lib_run_init_on_tc", ["rt_lib_run_init_on_tc", null, 1n], __th_9);
    const __th_11 = xaSbPut("xa_init_program", ["xa_init_program", null, 0n], __th_10);
    return xaSbPut("rt_sha256_blocks_shani", ["rt_sha256_blocks_shani", null, 3n], __th_11);
  })();
  const e2 = (
    (al_equal(lmap, loweredLmap) &&
      al_equal(tail(xaSbGet("rt_b_sha256", lmap)), ["rt_b_sha256", null, 1n]) &&
      al_equal(tail(xaSbGet("rt_b_hmac_sha256", lmap)), ["rt_b_hmac_sha256", null, 2n]) &&
      al_equal(tail(xaSbGet("rt_b_funcall", lmap)), ["rt_b_funcall", null, -1n]) &&
      al_equal(tail(xaSbGet("rt_b_apply", lmap)), ["rt_b_apply", null, -1n]) &&
      al_equal(tail(xaSbGet("rt_b_xa_jit_sandbox", lmap)), ["rt_b_xa_jit_sandbox", null, -1n]) &&
      al_equal(tail(xaSbGet("rt_clone_thread", lmap)), ["rt_clone_thread", null, 4n]) &&
      al_equal(tail(xaSbGet("rt_jit_invoke_tramp", lmap)), ["rt_jit_invoke_tramp", null, 7n]) &&
      al_equal(tail(xaSbGet("rt_call_clo_vec", lmap)), ["rt_call_clo_vec", null, 2n]) &&
      al_equal(tail(xaSbGet("rt_lib_run_init_on_tc", lmap)), ["rt_lib_run_init_on_tc", null, 1n]) &&
      al_equal(tail(xaSbGet("xa_init_program", lmap)), ["xa_init_program", null, 0n]))
      ? e1
      : cons("full fn-lbl-map check failed", e1)
  );
  const shkX64 = xaAirRtShakeMod(null, mX64, null);
  const shkPrX64 = xaAirRtShakenModAndLblMapOpts("x86-64", null, null, true);
  const shknX64 = head(shkPrX64);
  const shkA64 = xaAirRtShakeMod(null, mA64, null);
  const shknA64 = head(xaAirRtShakenModAndLblMapOpts("aarch64", null, null, true));
  const vshkX64 = xaAirVerifyModOpts(shknX64, true);
  const vshkA64 = xaAirVerifyModOpts(shknA64, true);
  const e3 = (
    (al_truthy(head(vshkX64)) &&
      al_truthy(head(vshkA64)) &&
      al_equal(tail(shkPrX64), lmap) &&
      al_truthy(xaAirRtFnSubsetP(xaAirModFuncs(shkX64), xaAirRtFnNamesMap(xaAirModFuncs(shknX64), new Map()))) &&
      al_truthy(xaAirRtFnSubsetP(xaAirModFuncs(shkA64), xaAirRtFnNamesMap(xaAirModFuncs(shknA64), new Map()))))
      ? e2
      : cons("shaken-mod parity/verify failed", e2)
  );
  const trampIr = xaAirM4bTrampolineIr();
  const pads = xaAirRtM4bUnwindPads(trampIr, null);
  const stale = xaAirRtM4bStalePads(trampIr, pads, null);
  const e4 = ((!(al_truthy(xaAirRtM4bStrInP("rt_sb_catch", pads)) &&
    al_truthy(xaAirRtM4bStrInP("rt_try_catch", pads)))) ? cons(("m4b unwind landing pads not found: " + al_str(pads)), e3) : ((stale === null) ? e3 : cons(("m4b unwind landing pads use stale TC+376..392 rbx/r14/r15: " + al_str(stale)), e3)));
  if ((e4 === null)) {
    return [true, "xa-air-rt-m4b-selftest", xaListLen(xaAirModFuncs(mX64))];
  } else {
    return [null, "xa-air-rt-m4b-selftest", reverse(e4)];
  }
}

/** Asserts that every GC/allocator routine carries noguard and never declares a GC-traced val SSA slot. */
export function xaAirRtCheckGcNogcSlots(fns: unknown, names: unknown, errs: unknown): unknown {
  if ((names === null)) {
    return errs;
  } else {
    const nm = head(names);
    const fn = xaAirRtFindFn(fns, nm);
    if ((fn === null)) {
      return xaAirRtCheckGcNogcSlots(fns, tail(names), cons(("missing GC fn: " + nm), errs));
    } else {
      const hasVal = xaAirRtValtblHasValP(xaAirFnValord(fn), xaAirFnValtbl(fn));
      const hasNg = xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard");
      const e1 = (al_truthy(hasVal) ? cons(("GC fn uses val type (N>0): " + nm), errs) : errs);
      const e2 = (al_truthy(hasNg) ? e1 : cons(("GC fn missing noguard: " + nm), e1));
      return xaAirRtCheckGcNogcSlots(fns, tail(names), e2);
    }
  }
}

/** Finds a lowered AIR function by exact string name in a module's function list. */
export function xaAirRtFindFn(fns: unknown, nm: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else if (al_equal(xaAirFnName(head(fns)), nm)) {
    return head(fns);
  } else {
    return xaAirRtFindFn(tail(fns), nm);
  }
}

/** Checks whether a lowered function's SSA value table contains any GC-traced "val"-typed slot. */
export function xaAirRtValtblHasValP(vord: unknown, valtbl: unknown): unknown {
  if ((vord === null)) {
    return null;
  } else {
    const e = xaSbGet(head(vord), valtbl);
    const ty = ((e === null) ? null : nth(1n, tail(e)));
    if ((stringp(ty) && al_equal(ty, "val"))) {
      return true;
    } else {
      return xaAirRtValtblHasValP(tail(vord), valtbl);
    }
  }
}

/** Checks whether any instruction in a block issues a direct call to a named target routine. */
export function xaAirRtInstsCallP(insts: unknown, i: unknown, n: unknown, target: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(ins);
    const args = xaAirInstArgs(ins);
    if ((al_equal(op, "call") && pairp(args) && al_equal(head(args), [sym("imm-sym"), target]))) {
      return true;
    } else {
      return xaAirRtInstsCallP(insts, al_wrap((i + 1n)), n, target);
    }
  }
}

/** Checks whether any block in a function calls or tailcalls a named target routine. */
export function xaAirRtBlksCallP(blocks: unknown, b: unknown, nb: unknown, target: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    if ((al_truthy(xaAirRtInstsCallP(insts, 0n, xaAirVNinsts(insts), target)) ||
      ((!(tm === null)) &&
        al_equal(xaAirTermOp(tm), "tailcall") &&
        pairp(targs) &&
        al_equal(head(targs), [sym("imm-sym"), target])))) {
      return true;
    } else {
      return xaAirRtBlksCallP(blocks, al_wrap((b + 1n)), nb, target);
    }
  }
}

/** Reports whether a lowered AIR function directly calls or tailcalls a given target symbol. */
export function xaAirRtFnCallsP(fn: unknown, target: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  return xaAirRtBlksCallP(blocks, 0n, xaAirVNblks(blocks), target);
}

/** Returns the first non-void return operand found across a function's basic blocks. */
export function xaAirRtBlksRetOp(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const tm = xaAirBlkTerm(blk);
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    if (((!(tm === null)) && al_equal(xaAirTermOp(tm), "ret") && pairp(targs))) {
      return head(targs);
    } else {
      return xaAirRtBlksRetOp(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/** Extracts the return operand of a single-return test function for selftest assertions. */
export function xaAirRtFnRetOp(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  return xaAirRtBlksRetOp(blocks, 0n, xaAirVNblks(blocks));
}

/**
 * Selftest probe: lowers a one-routine module returning (arch-id) for the named target descriptor and reports
 * whether it folded to the constant want (1 for AArch64 targets, 0 for x86-64).
 */
export function xaAirRtSelftestArchTdP(tname: unknown, want: unknown): unknown {
  const m = xaAirRtLowerModGroups("m4b_arch_td", xaTgtLookup(tname), null, [[[sym("routine"), "f_arch_td", null, sym("->"), [sym("i64")], [sym("ret"), [sym("arch-id")]]]]]);
  const f = xaAirRtFindFn(xaAirModFuncs(m), "f_arch_td");
  return (al_bool((!(f === null))) && al_equal(xaAirRtFnRetOp(f), [sym("imm-i"), want]));
}

/** Self-test suite verifying M4a core and M4b Alien-S v2 lowering, print/parse roundtrip, noguard GC invariants, and regressions. */
export function xaAirRtSelftest(): unknown {
  const mX64 = xaAirRtCoreMod("x86-64");
  const mA64 = xaAirRtCoreMod("aarch64");
  const vx64 = xaAirVerifyModOpts(mX64, true);
  const va64 = xaAirVerifyModOpts(mA64, true);
  const e0 = (al_truthy(head(vx64)) ? null : cons(("x64 verify failed: " + al_str(nth(1n, vx64))), null));
  const e1 = (al_truthy(head(va64)) ? e0 : cons(("a64 verify failed: " + al_str(nth(1n, va64))), e0));
  const px64 = xaAirParseStr(xaAirPrintMod(mX64));
  const e2 = (al_truthy(head(px64)) ? e1 : cons(("x64 print/parse failed: " + al_str(tail(px64))), e1));
  const e3 = xaAirRtCheckGcNogcSlots(xaAirModFuncs(mX64), [
    "rt_alloc",
    "rt_alloc_slow",
    "rt_gc_copy",
    "rt_gc_scan_range",
    "rt_gc_scan_obj",
    "rt_gc_sweep_syms",
    "rt_gc_run",
    "rt_gc_grow_for"
  ], e2);
  const lmap = xaAirRtCoreFnLblMap();
  const e4 = (
    (al_equal(tail(xaSbGet("rt_b_cons", lmap)), ["rt_b_cons", null, 2n]) &&
      al_equal(tail(xaSbGet("rt_b_vec", lmap)), ["rt_b_vec", null, -1n]) &&
      al_equal(tail(xaSbGet("rt_b_not", lmap)), ["rt_b_not", null, 1n]) &&
      al_equal(tail(xaSbGet("rt_intern_buf", lmap)), ["rt_intern_buf", null, 2n]) &&
      al_equal(tail(xaSbGet("rt_err_type", lmap)), ["rt_err_type", null, 0n]))
      ? e3
      : cons("fn-lbl-map check failed", e3)
  );
  const tmod = xaAirRtLowerMod("t_impl", [
    [
      sym("routine"),
      "f_impl",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sum"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
          [sym("let"), [[sym("i"), sym("i64"), 99n]], [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]],
          [sym("if"), [sym("=="), sym("i"), 2n], [sym("continue")]],
          [sym("if"), [sym(">"), sym("i"), 5n], [sym("break")]],
          [
            sym("impl"),
            [sym("x86-64"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("i")]]],
            [sym("aarch64"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), [sym("*"), sym("i"), 2n]]]],
            [sym("portable"), [sym("set!"), sym("sum"), [sym("+"), sym("sum"), sym("i")]]]
          ]
        ],
        [sym("ret"), sym("sum")]
      ]
    ]
  ], "aarch64");
  const vt = xaAirVerifyModOpts(tmod, true);
  const e5 = (al_truthy(head(vt)) ? e4 : cons(("t_impl verify failed: " + al_str(nth(1n, vt))), e4));
  const growX64 = xaAirRtFindFn(xaAirModFuncs(mX64), "rt_gc_grow_for");
  const growA64 = xaAirRtFindFn(xaAirModFuncs(mA64), "rt_gc_grow_for");
  const e6 = (
    ((!(growX64 === null)) &&
      (!(growA64 === null)) &&
      al_truthy(xaAirRtFnCallsP(growX64, "rt_gc_entry")) &&
      (!(al_truthy(xaAirRtFnCallsP(growX64, "rt_gc_run")))) &&
      al_truthy(xaAirRtFnCallsP(growA64, "rt_gc_entry")) &&
      (!(al_truthy(xaAirRtFnCallsP(growA64, "rt_gc_run")))))
      ? e5
      : cons("rt_gc_grow_for gc_entry check failed", e5)
  );
  const eqsetMod = xaAirRtLowerMod("t_eq_set", [
    [
      sym("routine"),
      "f_eq_set",
      [[sym("c"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [[sym("x"), sym("i64"), 10n]],
        [
          sym("if"),
          [sym("!="), sym("c"), 0n],
          [sym("set!"), sym("x"), sym("y")],
          [sym("set!"), sym("x"), sym("y")]
        ],
        [sym("ret"), sym("x")]
      ]
    ]
  ], "x86-64");
  const veq = xaAirVerifyModOpts(eqsetMod, true);
  const eqsetFn = xaAirRtFindFn(xaAirModFuncs(eqsetMod), "f_eq_set");
  const e7 = (
    (al_truthy(head(veq)) &&
      (!(eqsetFn === null)) &&
      al_equal(xaAirRtFnRetOp(eqsetFn), [sym("var"), "y"]))
      ? e6
      : cons("t_eq_set check failed", e6)
  );
  const m4bFormsA = [
    [sym("data"), "d_m4b", "string", "m4b"],
    [sym("routine"), "f_arch", null, sym("->"), [sym("i64")], [sym("ret"), 999n]],
    [
      sym("routine"),
      "f_mem_jit",
      null,
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("alloca"), 64n]]],
        [sym("icache-flush"), [sym("ptr->i64"), sym("p")], 64n],
        [sym("ret"), [sym("ptr->i64"), sym("p")]]
      ]
    ],
    [
      sym("routine"),
      "f_float",
      [[sym("x"), sym("i64")], [sym("a"), sym("f64")], [sym("b"), sym("f64")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let*"),
        [
          [
            sym("c"),
            sym("f64"),
            [
              sym("fadd"),
              [sym("fsub"), [sym("fmul"), sym("a"), sym("b")], [sym("fdiv"), sym("a"), [sym("f"), 2.0]]],
              [sym("fsqrt"), [sym("f"), 9.0]]
            ]
          ],
          [sym("cf"), sym("f64"), [sym("fma"), sym("a"), sym("b"), sym("c")]],
          [sym("d"), sym("f64"), [sym("fadd"), sym("cf"), [sym("i64->f64"), sym("x")]]],
          [sym("f32a"), sym("f32"), [sym("f64->f32"), sym("a")]],
          [sym("f32b"), sym("f32"), [sym("f64->f32"), sym("b")]],
          [
            sym("f32c"),
            sym("f32"),
            [
              sym("f32-fma"),
              sym("f32a"),
              sym("f32b"),
              [
                sym("f32-add"),
                [sym("f32-sub"), sym("f32a"), sym("f32b")],
                [sym("f32-mul"), sym("f32a"), [sym("f32-div"), sym("f32b"), [sym("f64->f32"), [sym("f"), 2.0]]]]
              ]
            ]
          ],
          [sym("d2"), sym("f64"), [sym("fadd"), sym("d"), [sym("f32->f64"), sym("f32c")]]],
          [
            sym("ok"),
            sym("b1"),
            [
              sym("and"),
              [sym("f=="), sym("d2"), sym("d2")],
              [sym("f!="), sym("d2"), [sym("f"), 0.0]],
              [sym("f<"), [sym("f"), 1.0], [sym("f"), 2.0]],
              [sym("f<="), [sym("f"), 1.0], [sym("f"), 1.0]],
              [sym("f>"), [sym("f"), 2.0], [sym("f"), 1.0]],
              [sym("f>="), [sym("f"), 2.0], [sym("f"), 2.0]],
              [sym("f-ord"), sym("d2"), sym("d2")]
            ]
          ],
          [sym("b64"), sym("i64"), [sym("f64->bits"), [sym("bits->f64"), [sym("f64->bits"), sym("d2")]]]],
          [sym("b32"), sym("i32"), [sym("f32->bits"), [sym("bits->f32"), [sym("f32->bits"), sym("f32c")]]]]
        ],
        [
          sym("ret"),
          [
            sym("+"),
            [sym("f64->i64"), sym("d2")],
            sym("b64"),
            [sym("zext"), sym("i64"), sym("b32")],
            [sym("if"), sym("ok"), 1n, 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "f_bits",
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("popcnt"), sym("x")]],
          [sym("l"), sym("i64"), [sym("clz"), sym("x")]],
          [sym("tz"), sym("i64"), [sym("ctz"), sym("x")]],
          [sym("sw"), sym("i32"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("x")]]],
          [sym("r1"), sym("i64"), [sym("rotr32"), sym("x"), 7n]],
          [sym("r2"), sym("i32"), [sym("rotr32"), sym("sw"), 5n]],
          [sym("mh"), sym("i64"), [sym("mulh"), sym("x"), sym("y")]],
          [sym("umh"), sym("i64"), [sym("umulh"), sym("x"), sym("y")]],
          [sym("cy"), sym("i64"), [sym("cycles")]]
        ],
        [
          sym("ret"),
          [
            sym("+"),
            sym("p"),
            sym("l"),
            sym("tz"),
            [sym("zext"), sym("i64"), sym("sw")],
            sym("r1"),
            [sym("zext"), sym("i64"), sym("r2")],
            sym("mh"),
            sym("umh"),
            sym("cy")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "f_atomics",
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [
          [sym("p"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("acc"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [sym("store-rel"), sym("i64"), sym("p"), 0n, 10n],
        [
          sym("let"),
          [
            [sym("la"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0n]],
            [sym("lv"), sym("i64"), [sym("load-vol"), sym("i64"), sym("p"), 0n]],
            [sym("xa"), sym("i64"), [sym("xadd"), sym("i64"), sym("p"), 0n, 5n]],
            [sym("xx"), sym("i64"), [sym("xchg"), sym("i64"), sym("p"), 0n, 20n]]
          ],
          [sym("fence")],
          [sym("spin-hint")],
          [
            sym("while"),
            [sym("<"), sym("i"), 2n],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
            [
              sym("let-mv"),
              [[sym("s"), sym("i64")], [sym("ov1"), sym("b1")]],
              [sym("add-ovf"), sym("x"), sym("y")],
              [
                sym("let-mv"),
                [[sym("d"), sym("i64")], [sym("ov2"), sym("b1")]],
                [sym("sub-ovf"), sym("s"), sym("y")],
                [
                  sym("let-mv"),
                  [[sym("m"), sym("i64")], [sym("ov3"), sym("b1")]],
                  [sym("mul-ovf"), sym("d"), sym("y")],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("p"), 0n, 20n, 30n],
                    [
                      sym("set!"),
                      sym("acc"),
                      [
                        sym("+"),
                        sym("acc"),
                        sym("m"),
                        sym("old"),
                        [sym("if"), [sym("and"), sym("ov1"), sym("ov2"), sym("ov3"), sym("ok")], 1n, 0n]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("+"), sym("acc"), sym("la"), sym("lv"), sym("xa"), sym("xx")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "f_clo",
      [[sym("c"), sym("val")], [sym("a"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("r"), sym("val"), [sym("call-clo"), sym("c"), sym("self"), sym("a")]]
        ],
        [sym("tailcall-clo"), sym("c"), sym("r")]
      ]
    ]
  ];
  const m4bData = [head(m4bFormsA)];
  const m4bR1 = tail(m4bFormsA);
  const m4bR2 = [
    [sym("routine"), "f_arch", null, sym("->"), [sym("i64")], [sym("ret"), [sym("arch-id")]]],
    [sym("routine"), "f_merged_new", null, sym("->"), [sym("i64")], [sym("ret"), 77n]]
  ];
  const m4bX64 = xaAirRtLowerModGroups("m4b_test", "x86-64", m4bData, [m4bR1, m4bR2]);
  const m4bA64 = xaAirRtLowerModGroups("m4b_test", "aarch64", m4bData, [m4bR1, m4bR2]);
  const vm4bX64 = xaAirVerifyModOpts(m4bX64, true);
  const vm4bA64 = xaAirVerifyModOpts(m4bA64, true);
  const e8 = (
    al_truthy(head(vm4bX64))
      ? e7
      : cons(("m4b x64 verify failed: " + al_str(nth(1n, vm4bX64))), e7)
  );
  const e9 = (
    al_truthy(head(vm4bA64))
      ? e8
      : cons(("m4b a64 verify failed: " + al_str(nth(1n, vm4bA64))), e8)
  );
  const archX64 = xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_arch");
  const archA64 = xaAirRtFindFn(xaAirModFuncs(m4bA64), "f_arch");
  const newX64 = xaAirRtFindFn(xaAirModFuncs(m4bX64), "f_merged_new");
  const e10 = (
    (al_equal(xaListLen(xaAirModFuncs(m4bX64)), 7n) &&
      (!(archX64 === null)) &&
      (!(archA64 === null)) &&
      (!(newX64 === null)) &&
      al_equal(xaAirRtFnRetOp(archX64), [sym("imm-i"), 0n]) &&
      al_equal(xaAirRtFnRetOp(archA64), [sym("imm-i"), 1n]) &&
      al_equal(xaAirRtFnRetOp(newX64), [sym("imm-i"), 77n]))
      ? e9
      : cons("m4b merge/arch-id check failed", e9)
  );
  const badSelMod = xaAirRtLowerMod("t_bad_sel", [
    [
      sym("routine"),
      "f_bad_sel",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("ret"), [sym("select"), sym("x"), 1n, 0n]]
    ]
  ], "x86-64");
  const vbadSel = xaAirVerifyModOpts(badSelMod, true);
  const e11 = (
    (head(vbadSel) === null)
      ? e10
      : cons("non-b1 (select x 1 0) unexpectedly passed verification", e10)
  );
  const merged = xaAirRtMergeRoutineGroups([
    null,
    [[sym("routine"), "b", 1n], [sym("routine"), sym("a"), 2n], "b", null, [sym("routine"), "b", 3n]],
    [
      [sym("routine"), "c", 4n],
      [sym("routine"), sym("b"), 5n],
      [sym("extra"), sym("form")],
      [sym("routine"), "c", 6n]
    ]
  ], null);
  const e12 = (
    al_equal(merged, [
      [sym("routine"), sym("b"), 5n],
      [sym("routine"), sym("a"), 2n],
      "b",
      null,
      [sym("routine"), "c", 6n],
      [sym("extra"), sym("form")]
    ])
      ? e11
      : cons("indexed runtime merge changed declaration order or override semantics", e11)
  );
  const e13 = (
    (al_truthy(xaAirRtSelftestArchTdP("aarch64-apple-darwin", 1n)) &&
      al_truthy(xaAirRtSelftestArchTdP("aarch64-apple-ios", 1n)) &&
      al_truthy(xaAirRtSelftestArchTdP("aarch64-linux-android", 1n)) &&
      al_truthy(xaAirRtSelftestArchTdP("aarch64-linux", 1n)) &&
      al_truthy(xaAirRtSelftestArchTdP("x86-64-linux-android", 0n)) &&
      al_truthy(xaAirRtSelftestArchTdP("x86-64-linux", 0n)))
      ? e12
      : cons("(arch-id) ignored the ISA of a target descriptor", e12)
  );
  if ((e13 === null)) {
    return [true, "xa-air-rt-selftest", xaListLen(xaAirModFuncs(mX64))];
  } else {
    return [null, "xa-air-rt-selftest", reverse(e13)];
  }
}

/** Index each named routine once: keep its first position and last definition, and retain unnamed forms in place. */
export function xaAirRtIndexRoutineGroups(groups: unknown, forms: unknown, byName: unknown, order: unknown): unknown {
  if ((!(forms === null))) {
    const f = head(forms);
    const nm = xaAirRtRoutineName(f);
    if (stringp(nm)) {
      const order1 = (byName.has(nm) ? order : cons(nm, order));
      return xaAirRtIndexRoutineGroups(groups, tail(forms), mapPut(byName, nm, f), order1);
    } else {
      return xaAirRtIndexRoutineGroups(groups, tail(forms), byName, cons(cons(null, f), order));
    }
  } else if ((groups === null)) {
    return cons(byName, order);
  } else {
    return xaAirRtIndexRoutineGroups(tail(groups), head(groups), byName, order);
  }
}

/** Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup. */
export function xaAirRtEmitRoutineGroups(order: unknown, byName: unknown, acc: unknown): unknown {
  if ((order === null)) {
    return acc;
  } else {
    const item = head(order);
    const form = (stringp(item) ? byName.get(item) : tail(item));
    return xaAirRtEmitRoutineGroups(tail(order), byName, cons(form, acc));
  }
}

/** Merge raw runtime waves from an empty base in one index pass and one emission pass. */
export function xaAirRtMergeRoutineGroupsIndexed(groups: unknown): unknown {
  const indexed = xaAirRtIndexRoutineGroups(groups, null, new Map(), null);
  return xaAirRtEmitRoutineGroups(tail(indexed), head(indexed), null);
}

/** Pre-shake raw merged runtime routines for backends that need all portable data records. */
export function xaAirRtShakenRawFromRefs(target: unknown, uRefs: unknown, extraRoots: unknown): unknown {
  return xaAirRtShakenRawFromRefsOpts(target, uRefs, extraRoots, null, null);
}

/** Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness. */
export function xaAirRtRawWorklistIndexed(wl: unknown, visited: unknown, aliasM: unknown, bodyM: unknown, target: unknown, bcloTbl: unknown, index: unknown): unknown {
  if ((wl === null)) {
    return visited;
  } else {
    const sym_2 = head(wl);
    const rest = tail(wl);
    const canon = (stringp(sym_2) ? xaSbGetVal(sym_2, aliasM) : null);
    const key = ((canon === null) ? sym_2 : canon);
    if (((!stringp(key)) || al_truthy(xaSbHasP(key, visited)))) {
      return xaAirRtRawWorklistIndexed(rest, visited, aliasM, bodyM, target, bcloTbl, index);
    } else {
      const visited1 = xaSbPut(key, true, visited);
      const deps = ((canon === null) ? null : xaAirM4bTmplDeps(index, canon, rest));
      const next = ((canon === null) ? (() => {
        const clo = (
          ((al_len(key) >= 7n) && al_equal(al_sub(key, 0n, 7n), "rt_clo_"))
            ? xaSbGetVal(key, bcloTbl)
            : null
        );
        if ((clo === null)) {
          return rest;
        } else {
          return cons(head(clo), rest);
        }
      })() : (al_truthy(deps) ? tail(deps) : xaAirRtRawScanBody(xaSbGetVal(canon, bodyM), target, bcloTbl, rest)));
      return xaAirRtRawWorklistIndexed(next, visited1, aliasM, bodyM, target, bcloTbl, index);
    }
  }
}

/** Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF. */
export function xaAirRtRawLiveData(data: unknown, visited: unknown, acc: unknown): unknown {
  if ((data === null)) {
    return reverse(acc);
  } else {
    const item = head(data);
    return xaAirRtRawLiveData(tail(data), visited, (al_truthy(xaSbHasP(head(item), visited)) ? cons(item, acc) : acc));
  }
}

/**
 * Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
 * (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
 * Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
 * gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
 */
export function xaAirRtLiveDataForms(forms: unknown, palM: unknown, visited: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const lbl = ((pairp(f) && pairp(tail(f))) ? head(tail(f)) : null);
    if ((stringp(lbl) &&
      (al_truthy(xaSbHasP(lbl, palM)) ||
        (!(al_truthy(xaSbHasP(lbl, visited)))) ||
        (al_truthy(xaAirRtPalFfiStrP(lbl)) && (!(al_truthy(xaSbHasP("rt_ffi_trap_msg", visited)))))))) {
      return xaAirRtLiveDataForms(tail(forms), palM, visited, acc);
    } else {
      const dr = xaAirParseData(f);
      if (al_truthy(xaAirErrP(dr))) {
        throw new Error(tail(dr));
      } else if ((al_truthy(xaSbHasP(head(tail(dr)), visited)) &&
        ((!al_truthy(xaAirRtPalFfiStrP(head(tail(dr))))) ||
          al_truthy(xaSbHasP("rt_ffi_trap_msg", visited))))) {
        return xaAirRtLiveDataForms(tail(forms), palM, visited, cons(tail(dr), acc));
      } else {
        return xaAirRtLiveDataForms(tail(forms), palM, visited, acc);
      }
    }
  }
}

/**
 * The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
 * data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
 * finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
 */
export function xaAirRtStaticDataItems(forms: unknown, palM: unknown, tbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const lbl = ((pairp(f) && pairp(tail(f))) ? head(tail(f)) : null);
    if ((stringp(lbl) && al_truthy(xaSbHasP(lbl, palM)))) {
      return xaAirRtStaticDataItems(tail(forms), palM, tbl, acc);
    } else {
      const dr = xaAirParseData(f);
      if (al_truthy(xaAirErrP(dr))) {
        throw new Error(tail(dr));
      } else {
        return xaAirRtStaticDataItems(tail(forms), palM, tbl, cons(cons(tail(dr), reverse(tail(xaAirRtScanSexpBclos([tail(dr)], tbl, new Map(), null)))), acc));
      }
    }
  }
}

/**
 * Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
 * strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
 */
export function xaAirRtLiveDataItems(items: unknown, visited: unknown, acc: unknown, bacc: unknown): unknown {
  if ((items === null)) {
    return cons(reverse(acc), reverse(bacc));
  } else {
    const it = head(items);
    const lbl = head(head(it));
    if ((al_truthy(xaSbHasP(lbl, visited)) &&
      ((!al_truthy(xaAirRtPalFfiStrP(lbl))) || al_truthy(xaSbHasP("rt_ffi_trap_msg", visited))))) {
      return xaAirRtLiveDataItems(tail(items), visited, cons(head(it), acc), cons(tail(it), bacc));
    } else {
      return xaAirRtLiveDataItems(tail(items), visited, acc, bacc);
    }
  }
}

/**
 * `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
 * (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
 */
export function xaAirRtBcloRefsFromLists(fnLists: unknown, dataLists: unknown): unknown {
  const r0 = xaAirRtMergeFnBcloLists(fnLists, new Map(), null);
  const r1 = xaAirRtMergeFnBcloLists(dataLists, head(r0), tail(r0));
  return reverse(tail(r1));
}

/** Map routine names (a template-selected runtime carries names) back to their merged raw forms; forms pass through. */
export function xaAirRtNamedForms(rforms: unknown): unknown {
  if (((rforms === null) || (!stringp(head(rforms))))) {
    return rforms;
  } else {
    return xaAirRtNamesToForms(rforms, xaAirRtIndexFormsByName(xaAirRtFullMergedForms(), new Map()), null);
  }
}

/** Index the merged raw routine forms by routine name. */
export function xaAirRtIndexFormsByName(forms: unknown, m: unknown): unknown {
  if ((forms === null)) {
    return m;
  } else {
    const nm = xaAirRtRoutineName(head(forms));
    return xaAirRtIndexFormsByName(tail(forms), (stringp(nm) ? xaSbPut(nm, head(forms), m) : m));
  }
}

/** Look every name up in the form index, raising on a name that is not a runtime routine. */
export function xaAirRtNamesToForms(names: unknown, m: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const f = xaSbGetVal(head(names), m);
    if ((f === null)) {
      throw new Error(("xa-air-rt: unknown runtime routine " + head(names)));
    } else {
      return xaAirRtNamesToForms(tail(names), m, cons(f, acc));
    }
  }
}

