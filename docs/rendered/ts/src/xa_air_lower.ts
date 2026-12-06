// [Alien pure view (ts) | 933 fns, 0 structs | 0 effectful]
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

/** List of SSA variable names, diagnostic messages, or reserved identifier strings. */
export type XaAirLStrList = readonly string[];

/** List of generated or parameter symbol names in AST lowering. */
export type XaAirLSymList = readonly string[];

/** Pair of AIR-H opcode strings for compound accessor expansions (`cadr`/`cddr`/etc.). */
export type XaAirLStrPair = [string, string];

/** String-to-string lookup map used by lowering environments and kind maps. */
export type XaAirLStrMap = ReadonlyMap<string, string>;

/** String membership set used by Tarjan SCC and f64 box-elision analyses. */
export type XaAirLStrSet = ReadonlyMap<string, boolean>;

/** Function-name to effect-bitmask map used by interprocedural effect summarization. */
export type XaAirLEffMap = ReadonlyMap<string, bigint>;

/** Check whether an integer fits in the signed 61-bit tagged fixnum range ([-2^60, 2^60-1]). */
export function xaAirLFixnumFits(n: unknown): boolean {
  return (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n)));
}

/** Test whether a value is a symbol whose print name equals the target string. */
export function xaAirLSymEq(s: unknown, target: string): boolean {
  return (symbolp(s) && al_equal(symbolToString(s), target));
}

/** Extract the leading symbol name of a list form as a string, or nil for non-symbol heads. */
export function xaAirLHeadName(expr: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)))) {
    return symbolToString(head(expr));
  } else {
    return null;
  }
}

/** Concatenate verifier error entries into a single `; `-delimited diagnostic string. */
export function xaAirLJoinErrs(errs: unknown, acc: string): string {
  if ((errs === null)) {
    return acc;
  } else if (pairp(errs)) {
    const hd = head(errs);
    const s = (stringp(hd) ? hd : al_str(hd));
    const nxt = (al_equal(acc, "") ? s : xaCat3(acc, "; ", s));
    return xaAirLJoinErrs(tail(errs), nxt);
  } else {
    const s = (stringp(errs) ? errs : al_str(errs));
    if (al_equal(acc, "")) {
      return s;
    } else {
      return xaCat3(acc, "; ", s);
    }
  }
}

/** Build an AIR return-type list containing the requested count of `val` entries. */
export function xaAirLNVals(n: bigint, acc: XaAirLStrList): XaAirLStrList {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAirLNVals(al_wrap((n - 1n)), cons("val", acc));
  }
}

/** Take the first N elements of a list, padding missing tail slots with nil. */
export function xaAirLTakeN(xs: readonly unknown[], n: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((n <= 0n)) {
    return reverse(acc);
  } else if ((xs === null)) {
    return xaAirLTakeN(null, al_wrap((n - 1n)), cons(null, acc));
  } else {
    return xaAirLTakeN(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Wrap SSA variable names into `(var <name>)` AIR instruction operands. */
export function xaAirLMapVars(vnames: XaAirLStrList, acc: readonly unknown[]): readonly unknown[] {
  if ((vnames === null)) {
    return reverse(acc);
  } else {
    return xaAirLMapVars(tail(vnames), cons([sym("var"), head(vnames)], acc));
  }
}

/** Recognize `!`-prefixed capability or annotation symbols (length > 1, leading `!`). */
export function xaAirLBangSymP(x: unknown): boolean {
  return (
    symbolp(x)
      ? (() => {
        const s = symbolToString(x);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Check that a syntactic keyword is not shadowed by a lexical binding or user function. */
export function xaAirLKwFreeP(nm: string, env: unknown, fnSigs: unknown): boolean {
  return (al_bool((xaSbHasP(nm, env) === null)) && al_bool((xaSbHasP(nm, fnSigs) === null)));
}

/**
 * State vector: 5-slot hot (vec vid insts-rev blk-hdr fblks cold) + 25-slot cold
 * Hot slots:
 *  0: next-vid          1: cur-binsts-rev    2: blk-hdr (nil or (vec bname bparams battrs))
 *  3: finished-blks-rev 4: cold (25 slots)
 * Cold slots:
 *  0: cur-fn            1: cur-arity         2: cur-ret-count     3: fn-sigs
 *  4: data-tbl          5: data-rev          6: next-data-id      7: next-bid
 *  8: used-names        9: loop-hdr-p       10: arena-depth      11: catch-stack
 *  12: req-caps         13: fn-caps          14: ret-guards       15: (self-target . pguards)
 *  16: pure-clo-p       17: is-main-p        18: next-lam-id      19: lifted-fns-rev
 *  20: setq-names       21: mut-keys         22: mut-vals         23: next-mut-id
 *  24: root-fn
 */
export function xaAirLMkSt(fnSigs: unknown, dataTbl: unknown, dataRev: unknown, nextDataId: unknown): unknown {
  return [
    0n,
    null,
    null,
    null,
    [
      null,
      0n,
      1n,
      fnSigs,
      dataTbl,
      dataRev,
      nextDataId,
      0n,
      new Map(),
      null,
      0n,
      null,
      0n,
      0n,
      null,
      cons("entry", null),
      null,
      null,
      0n,
      null,
      null,
      null,
      null,
      0n,
      null,
      null
    ]
  ];
}

/** Read the name of the function currently being lowered from cold state. */
export function xaAirLStFn(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 0n);
}

/** Read the parameter count of the function currently being lowered. */
export function xaAirLStArity(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 1n);
}

/** Read the declared or inferred return arity of the current function (negative means callee-forwarded). */
export function xaAirLStRetcnt(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 2n);
}

/** Read the module function signature map (`name -> (arity retcnt caps ret-guards)`). */
export function xaAirLStFnsigs(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 3n);
}

/** Read the deduplication map from interned constant keys to module data labels. */
export function xaAirLStDatatbl(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 4n);
}

/** Read the reversed list of interned module data entries emitted so far. */
export function xaAirLStDatarev(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 5n);
}

/** Read the next sequential counter for interned module data labels. */
export function xaAirLStDataid(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 6n);
}

/** Read the next SSA value counter used to mint fresh virtual register names. */
export function xaAirLStVid(st: unknown): unknown {
  return al_vec_ref(st, 0n);
}

/** Read the next basic-block counter used to mint fresh block labels. */
export function xaAirLStBid(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 7n);
}

/** Read the set of reserved SSA names (such as parameters) that fresh value IDs must avoid. */
export function xaAirLStUsed(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 8n);
}

/** Read the label of the currently open basic block, or nil when no block is open. */
export function xaAirLStBname(st: unknown): unknown {
  const h = al_vec_ref(st, 2n);
  if ((h === null)) {
    return null;
  } else {
    return al_vec_ref(h, 0n);
  }
}

/** Read the SSA block-parameter list of the currently open basic block. */
export function xaAirLStBparams(st: unknown): unknown {
  const h = al_vec_ref(st, 2n);
  if ((h === null)) {
    return null;
  } else {
    return al_vec_ref(h, 1n);
  }
}

/** Read the reversed instruction list accumulated in the currently open basic block. */
export function xaAirLStBinsts(st: unknown): unknown {
  return al_vec_ref(st, 1n);
}

/** Read the attribute list (e.g. `cold`, `handler`) of the currently open basic block. */
export function xaAirLStBattrs(st: unknown): unknown {
  const h = al_vec_ref(st, 2n);
  if ((h === null)) {
    return null;
  } else {
    return al_vec_ref(h, 2n);
  }
}

/** Read the reversed list of finalized raw basic blocks for the current function. */
export function xaAirLStFblks(st: unknown): unknown {
  return al_vec_ref(st, 3n);
}

/** Read whether a self-tail-call back-edge was emitted, requiring a `loop-header` block attribute. */
export function xaAirLStLoophdr(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 9n);
}

/** Read the current lexical nesting depth of enclosing `with-arena` regions. */
export function xaAirLStAdepth(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 10n);
}

/** Read the stack of lexically enclosing `catch-return` frames for local early-return lowering. */
export function xaAirLStCstack(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 11n);
}

/** Read the bitmask of capabilities dynamically required by instructions lowered in the current function. */
export function xaAirLStRcaps(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 12n);
}

/** Read the declared capability bitmask of the function currently being lowered. */
export function xaAirLStFncaps(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 13n);
}

/** Read the per-slot return type guard kinds enforced before returning from the current function. */
export function xaAirLStRetguards(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 14n);
}

/** Read the target block label for self-tail-call jumps (`entry` or `body_0` after parameter guards). */
export function xaAirLStSelftgt(st: unknown): unknown {
  return head(al_vec_ref(al_vec_ref(st, 4n), 15n));
}

/** Read the per-parameter scalar guard kinds re-enforced on self-tail-call back-edges, or nil when none exist. */
export function xaAirLStPguards(st: unknown): unknown {
  return tail(al_vec_ref(al_vec_ref(st, 4n), 15n));
}

/** Read whether closures in this module are statically verified pure (omitting `dyn` caps on calls). */
export function xaAirLStPureclop(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 16n);
}

/** Read whether the function currently being lowered is the synthetic top-level entry function. */
export function xaAirLStIsmainp(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 17n);
}

/** Read the next sequential counter for naming lifted `lambda` functions. */
export function xaAirLStLamid(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 18n);
}

/** Read the reversed list of lifted `lambda` AIR functions accumulated across the module. */
export function xaAirLStLifted(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 19n);
}

/** Read the set of variable names assigned via `__xa_setq` anywhere in the current function. */
export function xaAirLStSetqnames(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 20n);
}

/** Read the ordered list of active mutable-variable keys threaded as implicit SSA block parameters. */
export function xaAirLStMutkeys(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 21n);
}

/** Read the map from active mutable-variable keys to their current SSA value names. */
export function xaAirLStMutvals(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 22n);
}

/** Read the next disambiguating ID counter for unique mutable-variable keys (`name@id`). */
export function xaAirLStMutid(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 23n);
}

/** Read the enclosing top-level function name used to namespace lifted lambda symbols. */
export function xaAirLStRootfn(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 24n);
}

/** Read the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`, or nil. */
export function xaAirLStFbip(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 4n), 25n);
}

/** Rebuild the hot 5-slot lowering state vector with a replacement cold state vector. */
export function xaAirLStWithCold(st: unknown, ncold: unknown): unknown {
  return [al_vec_ref(st, 0n), al_vec_ref(st, 1n), al_vec_ref(st, 2n), al_vec_ref(st, 3n), ncold];
}

/**
 * Reset per-function lowering state (blocks, counters, caps, mutables) while preserving module-wide data
 * and lifted lambdas.
 */
export function xaAirLStResetFn(st: unknown, fname: unknown, arity: unknown, retcnt: unknown, used: unknown, fnCaps: unknown, retGuards: unknown, selfTgt: unknown, pguards: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return [
    0n,
    null,
    null,
    null,
    [
      fname,
      arity,
      retcnt,
      al_vec_ref(c, 3n),
      al_vec_ref(c, 4n),
      al_vec_ref(c, 5n),
      al_vec_ref(c, 6n),
      0n,
      used,
      null,
      0n,
      null,
      0n,
      fnCaps,
      retGuards,
      cons(selfTgt, pguards),
      al_vec_ref(c, 16n),
      al_vec_ref(c, 17n),
      al_vec_ref(c, 18n),
      al_vec_ref(c, 19n),
      al_vec_ref(c, 20n),
      null,
      new Map(),
      0n,
      al_vec_ref(c, 24n),
      null
    ]
  ];
}

/** Replace the currently open basic block header and instruction list in the lowering state. */
export function xaAirLStSetBlk(st: unknown, bname: unknown, bparams: unknown, binsts: unknown, battrs: unknown): unknown {
  const hdr = (
    ((bname === null) && (bparams === null) && (battrs === null))
      ? null
      : [bname, bparams, battrs]
  );
  return [al_vec_ref(st, 0n), binsts, hdr, al_vec_ref(st, 3n), al_vec_ref(st, 4n)];
}

/** Prepend a closed raw block to the function's finished block list and clear the open block. */
export function xaAirLStAddFblk(st: unknown, fblk: unknown): unknown {
  return [al_vec_ref(st, 0n), null, null, cons(fblk, al_vec_ref(st, 3n)), al_vec_ref(st, 4n)];
}

/** Update both the next SSA value counter and the reserved-names map. */
export function xaAirLStSetVid(st: unknown, vid: unknown, used: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return [
    vid,
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    [
      al_vec_ref(c, 0n),
      al_vec_ref(c, 1n),
      al_vec_ref(c, 2n),
      al_vec_ref(c, 3n),
      al_vec_ref(c, 4n),
      al_vec_ref(c, 5n),
      al_vec_ref(c, 6n),
      al_vec_ref(c, 7n),
      used,
      al_vec_ref(c, 9n),
      al_vec_ref(c, 10n),
      al_vec_ref(c, 11n),
      al_vec_ref(c, 12n),
      al_vec_ref(c, 13n),
      al_vec_ref(c, 14n),
      al_vec_ref(c, 15n),
      al_vec_ref(c, 16n),
      al_vec_ref(c, 17n),
      al_vec_ref(c, 18n),
      al_vec_ref(c, 19n),
      al_vec_ref(c, 20n),
      al_vec_ref(c, 21n),
      al_vec_ref(c, 22n),
      al_vec_ref(c, 23n),
      al_vec_ref(c, 24n),
      al_vec_ref(c, 25n)
    ]
  ];
}

/** Advance the hot SSA value counter without reallocating the cold state vector. */
export function xaAirLStSetVidOnly(st: unknown, vid: unknown): unknown {
  return [vid, al_vec_ref(st, 1n), al_vec_ref(st, 2n), al_vec_ref(st, 3n), al_vec_ref(st, 4n)];
}

/** Atomically advance the SSA value counter and prepend an emitted instruction to the open block. */
export function xaAirLStSetVidInst(st: unknown, vid: unknown, ins: unknown): unknown {
  return [vid, cons(ins, al_vec_ref(st, 1n)), al_vec_ref(st, 2n), al_vec_ref(st, 3n), al_vec_ref(st, 4n)];
}

/** Prepend an instruction onto the currently open basic block's reversed instruction list. */
export function xaAirLStPushInst(st: unknown, ins: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    cons(ins, al_vec_ref(st, 1n)),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n)
  ];
}

/** Update the next basic-block ID counter in the cold lowering state. */
export function xaAirLStSetBid(st: unknown, bid: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, vecSet(c, 7n, bid));
}

/** Update the module interned-data lookup table, reversed entry list, and next data ID counter. */
export function xaAirLStSetData(st: unknown, dataTbl: unknown, dataRev: unknown, dataId: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    al_vec_ref(c, 3n),
    dataTbl,
    dataRev,
    dataId,
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n),
    al_vec_ref(c, 11n),
    al_vec_ref(c, 12n),
    al_vec_ref(c, 13n),
    al_vec_ref(c, 14n),
    al_vec_ref(c, 15n),
    al_vec_ref(c, 16n),
    al_vec_ref(c, 17n),
    al_vec_ref(c, 18n),
    al_vec_ref(c, 19n),
    al_vec_ref(c, 20n),
    al_vec_ref(c, 21n),
    al_vec_ref(c, 22n),
    al_vec_ref(c, 23n),
    al_vec_ref(c, 24n),
    al_vec_ref(c, 25n)
  ]);
}

/** Mark the current function as having a self-tail-call back-edge so its target block gets `loop-header`. */
export function xaAirLStSetLoophdr(st: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, vecSet(c, 9n, true));
}

/** Update the active `with-arena` nesting depth in the lowering state. */
export function xaAirLStSetAdepth(st: unknown, ad: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, vecSet(c, 10n, ad));
}

/** Replace the active lexical `catch-return` handler stack in the lowering state. */
export function xaAirLStSetCstack(st: unknown, cs: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, vecSet(c, 11n, cs));
}

/** Bitwise-OR a required capability bitmask into the current function's observed capability set. */
export function xaAirLStAddCap(st: unknown, capBit: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  if (((al_vec_ref(c, 12n) & capBit) === capBit)) {
    return st;
  } else {
    return xaAirLStWithCold(st, vecSet(c, 12n, (al_vec_ref(c, 12n) | capBit)));
  }
}

/**
 * Configure per-function lowering options: immutable module-wide pure-closure mode, entry-function flag, `setq` set,
 * and root function name.
 */
export function xaAirLStSetOpts(st: unknown, pureCloP: unknown, isMainP: unknown, setqNames: unknown, rootFn: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    al_vec_ref(c, 3n),
    al_vec_ref(c, 4n),
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n),
    al_vec_ref(c, 11n),
    al_vec_ref(c, 12n),
    al_vec_ref(c, 13n),
    al_vec_ref(c, 14n),
    al_vec_ref(c, 15n),
    pureCloP,
    isMainP,
    al_vec_ref(c, 18n),
    al_vec_ref(c, 19n),
    setqNames,
    al_vec_ref(c, 21n),
    al_vec_ref(c, 22n),
    al_vec_ref(c, 23n),
    rootFn,
    al_vec_ref(c, 25n)
  ]);
}

/** Set the current function's FBIP linear-ownership SSA variable maps `(rlin mlin vlin)`. */
export function xaAirLStSetFbip(st: unknown, fbipVars: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, vecSet(c, 25n, fbipVars));
}

/** Update the SSA mutable-variable threading state (key order, key-to-SSA map, and key counter). */
export function xaAirLStSetMut(st: unknown, mutKeys: unknown, mutVals: unknown, mutId: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    al_vec_ref(c, 3n),
    al_vec_ref(c, 4n),
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n),
    al_vec_ref(c, 11n),
    al_vec_ref(c, 12n),
    al_vec_ref(c, 13n),
    al_vec_ref(c, 14n),
    al_vec_ref(c, 15n),
    al_vec_ref(c, 16n),
    al_vec_ref(c, 17n),
    al_vec_ref(c, 18n),
    al_vec_ref(c, 19n),
    al_vec_ref(c, 20n),
    mutKeys,
    mutVals,
    mutId,
    al_vec_ref(c, 24n),
    al_vec_ref(c, 25n)
  ]);
}

/** Update module-wide function signatures, lambda counter, and lifted lambda list. */
export function xaAirLStSetLam(st: unknown, fnSigs: unknown, lamId: unknown, liftedFns: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    fnSigs,
    al_vec_ref(c, 4n),
    al_vec_ref(c, 5n),
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n),
    al_vec_ref(c, 11n),
    al_vec_ref(c, 12n),
    al_vec_ref(c, 13n),
    al_vec_ref(c, 14n),
    al_vec_ref(c, 15n),
    al_vec_ref(c, 16n),
    al_vec_ref(c, 17n),
    lamId,
    liftedFns,
    al_vec_ref(c, 20n),
    al_vec_ref(c, 21n),
    al_vec_ref(c, 22n),
    al_vec_ref(c, 23n),
    al_vec_ref(c, 24n),
    al_vec_ref(c, 25n)
  ]);
}

/**
 * Construct a fresh per-function lowering state for a lifted `lambda` while sharing module data and
 * lambda counters.
 */
export function xaAirLStMkLam(st: unknown, lamName: unknown, arity: unknown, retcnt: unknown, fnSigs0: unknown, rguards: unknown, selfTgt: unknown, pguards: unknown, nlamId: unknown, sq: unknown, root0: unknown, used0: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return [
    0n,
    null,
    null,
    null,
    [
      lamName,
      arity,
      retcnt,
      fnSigs0,
      al_vec_ref(c, 4n),
      al_vec_ref(c, 5n),
      al_vec_ref(c, 6n),
      0n,
      used0,
      null,
      0n,
      null,
      0n,
      al_vec_ref(c, 13n),
      rguards,
      cons(selfTgt, pguards),
      al_vec_ref(c, 16n),
      null,
      nlamId,
      al_vec_ref(c, 19n),
      sq,
      null,
      new Map(),
      0n,
      root0,
      null
    ]
  ];
}

/**
 * Restore the enclosing function's lowering state after compiling a lambda, merging back data,
 * signatures, and lifted lambdas.
 */
export function xaAirLStRestoreLam(st: unknown, stEnd: unknown, fnSigs1: unknown, nlifted: unknown): unknown {
  const c = al_vec_ref(st, 4n);
  return xaAirLStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    fnSigs1,
    xaAirLStDatatbl(stEnd),
    xaAirLStDatarev(stEnd),
    xaAirLStDataid(stEnd),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n),
    al_vec_ref(c, 11n),
    al_vec_ref(c, 12n),
    al_vec_ref(c, 13n),
    al_vec_ref(c, 14n),
    al_vec_ref(c, 15n),
    al_vec_ref(c, 16n),
    al_vec_ref(c, 17n),
    xaAirLStLamid(stEnd),
    nlifted,
    al_vec_ref(c, 20n),
    al_vec_ref(c, 21n),
    al_vec_ref(c, 22n),
    al_vec_ref(c, 23n),
    al_vec_ref(c, 24n),
    al_vec_ref(c, 25n)
  ]);
}

/** Scan forward from the value counter until finding a prefixed SSA name absent from the reserved set. */
export function xaAirLFreshValLoop(pfx: unknown, vid: unknown, used: unknown): unknown {
  const cand = (pfx + numberToString(vid));
  if ((al_bool(used.has(cand)) === null)) {
    return cons(cand, al_wrap((vid + 1n)));
  } else {
    return xaAirLFreshValLoop(pfx, al_wrap((vid + 1n)), used);
  }
}

/** Allocate a single fresh SSA variable name and advance the lowering state's value counter. */
export function xaAirLFreshVal(pfx: unknown, st: unknown): unknown {
  const r = xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st));
  return cons(head(r), xaAirLStSetVidOnly(st, tail(r)));
}

/** Allocate a sequence of fresh SSA variable names for multi-value destinations or block parameters. */
export function xaAirLFreshValsLoop(pfx: unknown, n: unknown, st: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return cons(reverse(acc), st);
  } else {
    const vr = xaAirLFreshVal(pfx, st);
    return xaAirLFreshValsLoop(pfx, al_wrap((n - 1n)), tail(vr), cons(head(vr), acc));
  }
}

/** Allocate a fresh basic-block label and advance the lowering state's block counter. */
export function xaAirLFreshBlk(pfx: unknown, st: unknown): unknown {
  const bid = xaAirLStBid(st);
  const nm = (pfx + numberToString(bid));
  const st1 = xaAirLStSetBid(st, al_wrap((bid + 1n)));
  return cons(nm, st1);
}

/** Deduplicate a constant payload into module data, returning an existing label on hit or allocating a new entry. */
export function xaAirLInternData(pfx: unknown, kind: unknown, key: unknown, payload: unknown, st: unknown): unknown {
  const tbl = xaAirLStDatatbl(st);
  const lbl0 = tbl.get(key);
  if ((!(lbl0 === null))) {
    return cons(lbl0, st);
  } else {
    const did = xaAirLStDataid(st);
    const lbl = (pfx + numberToString(did));
    const ntbl = mapPut(tbl, key, lbl);
    const ndata = cons([lbl, kind, payload], xaAirLStDatarev(st));
    const st1 = xaAirLStSetData(st, ntbl, ndata, al_wrap((did + 1n)));
    return cons(lbl, st1);
  }
}

/** Push vector elements `i..n-1` onto the bounded-size traversal stack `stk` tail-recursively. */
export function xaAirLSmallVecPush(v: unknown, i: unknown, n: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    return xaAirLSmallVecPush(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), stk));
  }
}

/** Tail-recursively check whether an S-expression datum (pairs and vectors) contains at most `rem` nodes. */
export function xaAirLSmallSexpP(cur: unknown, stk: unknown, rem: unknown): unknown {
  if ((rem <= 0n)) {
    return null;
  } else if (pairp(cur)) {
    return xaAirLSmallSexpP(head(cur), cons(tail(cur), stk), al_wrap((rem - 1n)));
  } else if (vecp(cur)) {
    const n = al_len(cur);
    if ((n >= rem)) {
      return null;
    } else if ((n === 0n)) {
      if ((stk === null)) {
        return true;
      } else {
        return xaAirLSmallSexpP(head(stk), tail(stk), al_wrap((rem - 1n)));
      }
    } else {
      return xaAirLSmallSexpP(al_vec_ref(cur, 0n), xaAirLSmallVecPush(cur, 1n, n, stk), al_wrap((rem - 1n)));
    }
  } else if ((stk === null)) {
    return true;
  } else {
    return xaAirLSmallSexpP(head(stk), tail(stk), al_wrap((rem - 1n)));
  }
}

/** Encode a capability bitmask into AIR `cap` or `caps` instruction attributes (collapsing mask 6 to `fs`). */
export function xaAirLCapsAttrs(mask: unknown): unknown {
  if ((mask === 0n)) {
    return null;
  } else if ((mask === 6n)) {
    return [["cap", "fs"]];
  } else {
    const names = xaAirCapNames(mask);
    if ((pairp(names) && (tail(names) === null))) {
      return [["cap", head(names)]];
    } else {
      return [["caps", mask]];
    }
  }
}

/** Open a new basic block with empty instructions, explicit parameters, and attributes. */
export function xaAirLOpenBlk(bname: unknown, bparams: unknown, battrs: unknown, st: unknown): unknown {
  return xaAirLStSetBlk(st, bname, bparams, null, battrs);
}

/** Append a constructed AIR instruction to the currently open basic block. */
export function xaAirLEmitInst(ins: unknown, st: unknown): unknown {
  return xaAirLStPushInst(st, ins);
}

/** Finalize the open basic block with a terminator, reversing its instructions into program order. */
export function xaAirLCloseBlk(term: unknown, st: unknown): unknown {
  const fblk = [xaAirLStBname(st), xaAirLStBparams(st), reverse(xaAirLStBinsts(st)), term, xaAirLStBattrs(st)];
  return xaAirLStAddFblk(st, fblk);
}

/** Emit a single-result AIR instruction with a fresh SSA destination and no attributes. */
export function xaAirLEmit1(pfx: unknown, ty: unknown, op: unknown, args: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st));
  const vn = head(vr);
  const ins = xaAirMkInst([[vn, ty]], op, args, null, null, null);
  return cons(vn, xaAirLStSetVidInst(st, tail(vr), ins));
}

/** Emit a single-result AIR instruction with a fresh SSA destination and explicit attributes. */
export function xaAirLEmit1Attrs(pfx: unknown, ty: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st));
  const vn = head(vr);
  const ins = xaAirMkInst([[vn, ty]], op, args, null, null, attrs);
  return cons(vn, xaAirLStSetVidInst(st, tail(vr), ins));
}

/** Like xa-air-l-emit1, attaching `facts` to the single destination (e.g. a callee's enforced return kind). */
export function xaAirLEmit1Facts(pfx: unknown, ty: unknown, op: unknown, args: unknown, facts: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValLoop(pfx, xaAirLStVid(st), xaAirLStUsed(st));
  const vn = head(vr);
  const ins = xaAirMkInst([[vn, ty]], op, args, facts, null, null);
  return cons(vn, xaAirLStSetVidInst(st, tail(vr), ins));
}

/** Convert SSA variable names into `(name "val")` instruction destination descriptors. */
export function xaAirLMkDstSpecs(vns: unknown, acc: unknown): unknown {
  if ((vns === null)) {
    return reverse(acc);
  } else {
    return xaAirLMkDstSpecs(tail(vns), cons([head(vns), "val"], acc));
  }
}

/** Emit a multi-value AIR instruction producing multiple fresh `val` SSA destinations. */
export function xaAirLEmitMv(pfx: unknown, n: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValsLoop(pfx, n, st, null);
  const vns = head(vr);
  const st1 = tail(vr);
  const dsts = xaAirLMkDstSpecs(vns, null);
  const ins = xaAirMkInst(dsts, op, args, null, null, attrs);
  return cons(vns, xaAirLEmitInst(ins, st1));
}

/** Emit a zero-result side-effecting AIR instruction (e.g. region enter/exit or store). */
export function xaAirLEmit0(op: unknown, args: unknown, st: unknown): unknown {
  return xaAirLEmitInst(xaAirMkInst(null, op, args, null, null, null), st);
}

/** Intern a string literal in module data and emit an `h.const` referencing its label with `(kind string)` fact. */
export function xaAirLEmitStrConst(s: unknown, st: unknown): unknown {
  const dr = xaAirLInternData("str_", "string", ("S:" + s), s, st);
  return xaAirLEmit1Facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "string"]], tail(dr));
}

/** Emit an `h.const` producing the immediate `nil` value. */
export function xaAirLEmitNil(st: unknown): unknown {
  return xaAirLEmit1("v", "val", "h.const", [[sym("imm-nil")]], st);
}

/** Emit an `h.const` producing the immediate `t` value. */
export function xaAirLEmitT(st: unknown): unknown {
  return xaAirLEmit1("v", "val", "h.const", [[sym("imm-t")]], st);
}

/** Emit an immediate `h.const` for 61-bit fixnums, or intern wider integers as `bigint` module data. */
export function xaAirLEmitInt(n: unknown, st: unknown): unknown {
  if (al_truthy(xaAirLFixnumFits(n))) {
    return xaAirLEmit1("v", "val", "h.const", [[sym("imm-i"), n]], st);
  } else {
    const dr = xaAirLInternData("bi_", "bigint", ("B:" + numberToString(n)), n, st);
    return xaAirLEmit1Facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "bigint"]], tail(dr));
  }
}

/**
 * Intern an `f64` constant in module data and emit an `h.const` referencing its label. No `(kind f64)` fact is
 * attached: a speculative fixed-offset load inside a branch the optimizer has not yet proven dead would then be
 * bounds-checked against the `f64` header window and rejected by `xa-air-verify-mod`.
 */
export function xaAirLEmitF64(f: unknown, st: unknown): unknown {
  const dr = xaAirLInternData("f64_", "f64", ("F:" + f64ToStr(f)), f, st);
  return xaAirLEmit1("v", "val", "h.const", [[sym("imm-data"), head(dr)]], tail(dr));
}

/** True when element x is a list headed by the reader's `__xa_vec_lit` vector-literal marker. */
export function xaAirLVecLitHeadP(x: unknown): boolean {
  return (pairp(x) ? (symbolp(head(x)) ? xaAirLSymEq(head(x), "__xa_vec_lit") : null) : null);
}

/** Push every car of list spine x, then a non-nil improper tail (or embedded `__xa_vec_lit` tail), onto the element worklist. */
export function xaAirLMlSpinePush(x: unknown, work: unknown): unknown {
  if (al_truthy(xaAirLVecLitHeadP(x))) {
    return cons(x, work);
  } else if (pairp(x)) {
    return xaAirLMlSpinePush(tail(x), cons(head(x), work));
  } else if ((x === null)) {
    return work;
  } else {
    return cons(x, work);
  }
}

/** Push the elements of vector v from index i onto acc (the result is the element list reversed). */
export function xaAirLMlVecRev(v: unknown, i: bigint, acc: unknown): unknown {
  if ((i >= al_len(v))) {
    return acc;
  } else {
    return xaAirLMlVecRev(v, al_wrap((i + 1n)), cons(al_vec_ref(v, i), acc));
  }
}

/** Scan a worklist of element-position values for a `(__xa_vec_lit ...)` form inside pairs or vectors. */
export function xaAirLHasVecLitLoop(work: unknown): boolean {
  if ((work === null)) {
    return null;
  } else {
    const x = head(work);
    if (al_truthy(xaAirLVecLitHeadP(x))) {
      return true;
    } else if (pairp(x)) {
      return xaAirLHasVecLitLoop(xaAirLMlSpinePush(x, tail(work)));
    } else if (vecp(x)) {
      return xaAirLHasVecLitLoop(xaAirLMlVecRev(x, 0n, tail(work)));
    } else {
      return xaAirLHasVecLitLoop(tail(work));
    }
  }
}

/** Turn reversed elements into `(v e)` conversion items in source order ahead of work. */
export function xaAirLMlPushRev(rev: unknown, work: unknown): unknown {
  if ((rev === null)) {
    return work;
  } else {
    return xaAirLMlPushRev(tail(rev), cons([sym("v"), head(rev)], work));
  }
}

/** Pop n converted values from vals onto acc (restoring source order); returns (acc . remaining-vals). */
export function xaAirLMlPop(n: bigint, vals: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return cons(acc, vals);
  } else {
    return xaAirLMlPop(al_wrap((n - 1n)), tail(vals), cons(head(vals), acc));
  }
}

/** Walk list spine x collecting its cars reversed and their count (stopping before embedded proper `__xa_vec_lit` tails); returns (rev-cars n tail). */
export function xaAirLMlSpine(x: unknown, rev: unknown, n: bigint): unknown {
  if ((pairp(x) && (!((n > 0n) && al_truthy(xaAirLVecLitHeadP(x)) && al_truthy(xaAirProperListP(x)))))) {
    return xaAirLMlSpine(tail(x), cons(head(x), rev), al_wrap((n + 1n)));
  } else {
    return [rev, n, x];
  }
}

/**
 * Iterative post-order rebuild: `(v x)` converts an element, `(w n)` pops n values into a vector and
 * `(l n tail?)` pops n cars (after the converted improper tail when tail? is set) into a list.
 */
export function xaAirLMlLoop(work: unknown, vals: unknown): unknown {
  if ((work === null)) {
    return head(vals);
  } else {
    const it = head(work);
    const rest = tail(work);
    const tag = head(it);
    if (al_eq(tag, sym("v"))) {
      const x = nth(1n, it);
      if ((al_truthy(xaAirLVecLitHeadP(x)) && al_truthy(xaAirProperListP(x)))) {
        return xaAirLMlLoop(xaAirLMlPushRev(reverse(tail(x)), cons([sym("w"), xaListLen(tail(x))], rest)), vals);
      } else if (pairp(x)) {
        const sp = xaAirLMlSpine(x, null, 0n);
        const tl = nth(2n, sp);
        const hasTl = al_bool((!(tl === null)));
        const rev = (al_truthy(hasTl) ? cons(tl, head(sp)) : head(sp));
        return xaAirLMlLoop(xaAirLMlPushRev(rev, cons([sym("l"), nth(1n, sp), hasTl], rest)), vals);
      } else if (vecp(x)) {
        return xaAirLMlLoop(xaAirLMlPushRev(xaAirLMlVecRev(x, 0n, null), cons([sym("w"), al_len(x)], rest)), vals);
      } else {
        return xaAirLMlLoop(rest, cons(x, vals));
      }
    } else if (al_eq(tag, sym("w"))) {
      const pr = xaAirLMlPop(nth(1n, it), vals, null);
      return xaAirLMlLoop(rest, cons(xaAirListToVec(head(pr)), tail(pr)));
    } else {
      const hasTl = nth(2n, it);
      const tl = (al_truthy(hasTl) ? head(vals) : null);
      const vals1 = (al_truthy(hasTl) ? tail(vals) : vals);
      const pr = xaAirLMlPop(nth(1n, it), vals1, tl);
      return xaAirLMlLoop(rest, cons(head(pr), tail(pr)));
    }
  }
}

/**
 * Materialize every nested `(__xa_vec_lit ...)` form of quoted or vector literal data into a real vector (improper
 * pairs preserved) so module data, `--emit-air` text and alien-air-eval agree with native code; marker-free data is
 * returned unchanged.
 */
export function xaAirLMaterializeVecLits(x: unknown): unknown {
  if (al_truthy(xaAirLHasVecLitLoop([x]))) {
    return xaAirLMlLoop([[sym("v"), x]], null);
  } else {
    return x;
  }
}

/**
 * Emit a quoted cons-list constant keyed by source datum identity `src` (distinct source literals never alias under
 * `eq`, while copies sharing one source datum share its label). No `(kind pair)` fact is attached: speculative tag-5
 * header reads (`rt_b_at`, `vecp`) inside a branch the optimizer has not yet proven dead would then be bounds-checked
 * against the pair window `[-1..15]` and rejected by `xa-air-verify-mod`.
 */
export function xaAirLEmitPairDataSrc(src: unknown, p0: unknown, st: unknown): unknown {
  const p = xaAirLMaterializeVecLits(p0);
  const dr = xaAirLIdentData("pair_", "pair", src, p, st);
  return xaAirLEmit1("v", "val", "h.const", [[sym("imm-data"), head(dr)]], tail(dr));
}

/**
 * Emit a constant vector literal keyed by source datum identity `src` (distinct source literals never alias under
 * `eq`, while copies sharing one source datum share its label) with `(kind vec)` fact.
 */
export function xaAirLEmitVecDataSrc(src: unknown, v0: unknown, st: unknown): unknown {
  const v = xaAirLMaterializeVecLits(v0);
  const dr = xaAirLIdentData("vec_", "vec", src, v, st);
  return xaAirLEmit1Facts("v", "val", "h.const", [[sym("imm-data"), head(dr)]], [["kind", "vec"]], tail(dr));
}

/** Emit a constant vector literal keyed by `v0`'s own object identity. */
export function xaAirLEmitVecData(v0: unknown, st: unknown): unknown {
  return xaAirLEmitVecDataSrc(v0, v0, st);
}

/** Emit an `h.const` producing an immediate symbol value. */
export function xaAirLEmitSym(s: unknown, st: unknown): unknown {
  return xaAirLEmit1("v", "val", "h.const", [[sym("imm-sym"), s]], st);
}

/** Materialize a `b1` condition into a boxed Lisp boolean (`t` or `nil`) using a branch diamond and join block. */
export function xaAirLB1ToVal(cvar: unknown, st: unknown): unknown {
  const brt = xaAirLFreshBlk("bt_", st);
  const bt = head(brt);
  const brf = xaAirLFreshBlk("bf_", tail(brt));
  const bf = head(brf);
  const brj = xaAirLFreshBlk("bj_", tail(brf));
  const bj = head(brj);
  const vr = xaAirLFreshVal("b_", tail(brj));
  const rnm = head(vr);
  const st1 = tail(vr);
  const term = xaAirMkTerm(
    "br",
    [[sym("var"), cvar], [sym("blk-ref"), bt, null], [sym("blk-ref"), bf, null]],
    null,
    null
  );
  const st2 = xaAirLCloseBlk(term, st1);
  const st3 = xaAirLOpenBlk(bt, null, null, st2);
  const rt = xaAirLEmitT(st3);
  const st4 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bj, [[sym("var"), head(rt)]]]], null, null), tail(rt));
  const st5 = xaAirLOpenBlk(bf, null, null, st4);
  const rf = xaAirLEmitNil(st5);
  const __th_1 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bj, [[sym("var"), head(rf)]]]], null, null), tail(rf));
  const __th_2 = xaAirLOpenBlk(bj, [[rnm, "val", null]], null, __th_1);
  return cons(rnm, __th_2);
}

/** Normalize a list of SSA values to a target arity by truncating or padding trailing slots with `nil`. */
export function xaAirLPadValsLoop(vns: unknown, targetN: unknown, st: unknown, acc: unknown): unknown {
  if ((targetN <= 0n)) {
    return cons(reverse(acc), st);
  } else if (pairp(vns)) {
    return xaAirLPadValsLoop(tail(vns), al_wrap((targetN - 1n)), st, cons(head(vns), acc));
  } else {
    const nr = xaAirLEmitNil(st);
    return xaAirLPadValsLoop(null, al_wrap((targetN - 1n)), tail(nr), cons(head(nr), acc));
  }
}

/** Map a canonical lowercase type annotation name (e.g. `i64`, `str`, `fn`) to its AIR runtime guard kind. */
export function xaAirLGuardKindSym(s: unknown): unknown {
  const low = stringDowncase(s);
  if ((al_equal(low, "i64") || al_equal(low, "fixnum") || al_equal(low, "fix"))) {
    return "fix";
  } else if ((al_equal(low, "int") || al_equal(low, "integer"))) {
    return "int";
  } else if ((al_equal(low, "num") || al_equal(low, "number"))) {
    return "number";
  } else if ((al_equal(low, "str") || al_equal(low, "string"))) {
    return "string";
  } else if ((al_equal(low, "sym") || al_equal(low, "symbol"))) {
    return "symbol";
  } else if ((al_equal(low, "vec") || al_equal(low, "vector"))) {
    return "vec";
  } else if (al_equal(low, "map")) {
    return "map";
  } else if (al_equal(low, "pair")) {
    return "pair";
  } else if (al_equal(low, "list")) {
    return "list";
  } else if ((al_equal(low, "f64") || al_equal(low, "float"))) {
    return "f64";
  } else if (al_equal(low, "pid")) {
    return "pid";
  } else if (al_equal(low, "slice")) {
    return "slice";
  } else if (al_equal(low, "strbuf")) {
    return "strbuf";
  } else if ((al_equal(low, "closure") || al_equal(low, "fn") || al_equal(low, "function"))) {
    return "closure";
  } else if ((al_equal(low, "f64-vec") ||
    al_equal(low, "i64-vec") ||
    al_equal(low, "f32-vec") ||
    al_equal(low, "i32-vec") ||
    al_equal(low, "u8-vec") ||
    al_equal(low, "bigint") ||
    al_equal(low, "future") ||
    al_equal(low, "cell") ||
    al_equal(low, "hnode") ||
    al_equal(low, "raw-f64-struct") ||
    al_equal(low, "raw-i64-struct"))) {
    return low;
  } else {
    return null;
  }
}

/**
 * Extract an AIR guard kind from a parameter or return type annotation (stripping leading `!` and
 * handling compound heads).
 */
export function xaAirLGuardKind(typ: unknown): unknown {
  if (symbolp(typ)) {
    const s = symbolToString(typ);
    if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
      return xaAirLGuardKindSym(al_sub(s, 1n, al_len(s)));
    } else {
      return xaAirLGuardKindSym(s);
    }
  } else if (stringp(typ)) {
    return xaAirLGuardKindSym(typ);
  } else if ((pairp(typ) && al_truthy(xaAirProperListP(typ)) && symbolp(head(typ)))) {
    const hs = stringDowncase(symbolToString(head(typ)));
    if (al_equal(hs, "pair")) {
      return "pair";
    } else if (al_equal(hs, "list")) {
      return "list";
    } else if ((al_equal(hs, "vec") || al_equal(hs, "vector") || al_equal(hs, "!vec"))) {
      return "vec";
    } else if ((al_equal(hs, "map") || al_equal(hs, "!map"))) {
      return "map";
    } else if (al_equal(hs, "future")) {
      return "future";
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether a parameter name can serve directly as an AIR SSA identifier without alpha-renaming. */
export function xaAirLValidSsaNmP(nm: unknown): unknown {
  return (
    stringp(nm) &&
    (
      al_bool((al_len(nm) > 0n)) &&
      (
        al_bool((!(al_equal(nm, "t")))) &&
        (
          al_bool((!(al_equal(nm, "nil")))) &&
          al_bool((!(xaAirValIdentStr(stringToSymbol(nm)) === null)))
        )
      )
    )
  );
}

/**
 * Synthesize a collision-free `p_<raw>_<idx>` SSA identifier for a parameter whose source name is not
 * valid in AIR.
 */
export function xaAirLFreshParamName(rawNm: unknown, idx: unknown, seen: unknown): unknown {
  const cand = xaCat4("p_", rawNm, "_", numberToString(idx));
  if ((al_truthy(xaAirLValidSsaNmP(cand)) && (xaSbHasP(cand, seen) === null))) {
    return cons(cand, al_wrap((idx + 1n)));
  } else {
    return xaAirLFreshParamName(rawNm, al_wrap((idx + 1n)), seen);
  }
}

/** Extract an Alien source variable name from a symbol (allowing the empty symbol `||`). */
export function xaAirLVarSymStr(x: unknown): unknown {
  if (symbolp(x)) {
    return symbolToString(x);
  } else {
    return null;
  }
}

/** Parse a single untyped `x` or typed `(x Type)` parameter form into `(name . guard-kind)`. */
export function xaAirLParseParam(p: unknown): unknown {
  if (symbolp(p)) {
    const nm = xaAirLVarSymStr(p);
    if ((nm === null)) {
      return xaAirErr("air-lower: invalid parameter name");
    } else {
      return xaAirOk(cons(nm, null));
    }
  } else if ((pairp(p) && al_truthy(xaAirProperListP(p)) && (xaListLen(p) >= 2n))) {
    const nm = xaAirLVarSymStr(head(p));
    if ((nm === null)) {
      return xaAirErr("air-lower: invalid typed parameter name");
    } else {
      return xaAirOk(cons(nm, xaAirLGuardKind(nth(1n, p))));
    }
  } else {
    return xaAirErr("air-lower: malformed parameter");
  }
}

/** Validate parameter forms in order, rejecting malformed entries and duplicate names. */
export function xaAirLParseParamsCollect(ps: unknown, seen: unknown, rawsRev: unknown): unknown {
  if ((ps === null)) {
    return xaAirOk(cons(reverse(rawsRev), seen));
  } else {
    const pr = xaAirLParseParam(head(ps));
    if (al_truthy(xaAirErrP(pr))) {
      return pr;
    } else {
      const nm = head(tail(pr));
      const gk = tail(tail(pr));
      if (al_truthy(xaSbHasP(nm, seen))) {
        return xaAirErr(("air-lower: duplicate parameter " + nm));
      } else {
        return xaAirLParseParamsCollect(tail(ps), xaSbPut(nm, true, seen), cons(cons(nm, gk), rawsRev));
      }
    }
  }
}

/** Assign valid AIR SSA identifiers to parsed parameters while preserving their guard kinds and raw source names. */
export function xaAirLFinalizeParamsLoop(raws: unknown, seen: unknown, idx: unknown, pacc: unknown, gacc: unknown, rnacc: unknown): unknown {
  if ((raws === null)) {
    return [reverse(pacc), reverse(gacc), reverse(rnacc)];
  } else {
    const it = head(raws);
    const rawNm = head(it);
    const gk = tail(it);
    if (al_truthy(xaAirLValidSsaNmP(rawNm))) {
      return xaAirLFinalizeParamsLoop(tail(raws), seen, idx, cons([rawNm, "val", null], pacc), cons(gk, gacc), cons(rawNm, rnacc));
    } else {
      const fr = xaAirLFreshParamName(rawNm, idx, seen);
      const ssaNm = head(fr);
      return xaAirLFinalizeParamsLoop(tail(raws), xaSbPut(ssaNm, true, seen), tail(fr), cons([ssaNm, "val", null], pacc), cons(gk, gacc), cons(rawNm, rnacc));
    }
  }
}

/** Parse a parameter list into `(ssa-params guard-kinds raw-names)` ready for entry block construction. */
export function xaAirLParseParamsFull(ps: unknown): unknown {
  const cr = xaAirLParseParamsCollect(ps, new Map(), null);
  if (al_truthy(xaAirErrP(cr))) {
    return cr;
  } else {
    const raws = head(tail(cr));
    const seen = tail(tail(cr));
    return xaAirOk(xaAirLFinalizeParamsLoop(raws, seen, 0n, null, null, null));
  }
}

/** Parse a parameter list and return only the `(ssa-params . guard-kinds)` projection. */
export function xaAirLParseParamsLoop(ps: unknown, seen: unknown, acc: unknown, gacc: unknown): unknown {
  const fr = xaAirLParseParamsFull(ps);
  if (al_truthy(xaAirErrP(fr))) {
    return fr;
  } else {
    return xaAirOk(cons(nth(0n, tail(fr)), nth(1n, tail(fr))));
  }
}

/** Parse a single `!cap` symbol into its capability bitmask, rejecting removed `!pure` and unknown caps. */
export function xaAirLParseOneCap(sym_2: unknown): unknown {
  if ((!al_truthy(xaAirLBangSymP(sym_2)))) {
    return xaAirErr(("air-lower: invalid capability annotation " + al_str(sym_2)));
  } else {
    const raw = symbolToString(sym_2);
    const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
    const bit = xaAirCapBit(low);
    if (al_equal(low, "pure")) {
      return xaAirErr("air-lower: !pure is removed; functions are pure by default");
    } else if ((bit === 0n)) {
      return xaAirErr(("air-lower: unknown capability " + raw));
    } else {
      return xaAirOk(bit);
    }
  }
}

/** Combine a list of `!cap` capability symbols into a bitwise-OR capability mask. */
export function xaAirLParseCapList(xs: unknown, mask: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(mask);
  } else {
    const cr = xaAirLParseOneCap(head(xs));
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      return xaAirLParseCapList(tail(xs), (mask | tail(cr)));
    }
  }
}

/** Parse either a single `!cap` annotation or a non-empty list of capability annotations into a bitmask. */
export function xaAirLParseCaps(c0: unknown): unknown {
  if (symbolp(c0)) {
    return xaAirLParseOneCap(c0);
  } else if ((pairp(c0) && al_truthy(xaAirProperListP(c0)))) {
    if ((c0 === null)) {
      return xaAirErr("air-lower: empty capability list");
    } else {
      return xaAirLParseCapList(c0, 0n);
    }
  } else {
    return xaAirErr("air-lower: malformed capability spec");
  }
}

/** Drop leading `requires`, `ensures`, and `decreases` contract clauses before lowering a function body. */
export function xaAirLStripContracts(body: unknown): unknown {
  if ((pairp(body) && pairp(tail(body)))) {
    const hn = xaAirLHeadName(head(body));
    if ((al_equal(hn, "requires") || al_equal(hn, "ensures") || al_equal(hn, "decreases"))) {
      return xaAirLStripContracts(tail(body));
    } else {
      return body;
    }
  } else {
    return body;
  }
}

/** Determine the declared return-value count from a return type (`(values ...)` arity or 1). */
export function xaAirLRetCountFromType(rawret: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaAirProperListP(rawret)) &&
    al_truthy(xaAirLSymEq(head(rawret), "values")))) {
    return xaListLen(tail(rawret));
  } else {
    return 1n;
  }
}

/** Map a list of `(values ...)` return types to guard kinds, returning nil when none require runtime checks. */
export function xaAirLRetGuardsList(ts: unknown, hasAny: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    if (al_truthy(hasAny)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const gk = xaAirLGuardKind(head(ts));
    return xaAirLRetGuardsList(tail(ts), (al_truthy(hasAny) ? hasAny : al_bool((!(gk === null)))), cons(gk, acc));
  }
}

/** Extract per-slot return guard kinds from a scalar or `(values ...)` return type annotation. */
export function xaAirLRetGuardsFromType(rawret: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaAirProperListP(rawret)) &&
    al_truthy(xaAirLSymEq(head(rawret), "values")))) {
    return xaAirLRetGuardsList(tail(rawret), null, null);
  } else {
    const gk = xaAirLGuardKind(rawret);
    if ((gk === null)) {
      return null;
    } else {
      return [gk];
    }
  }
}

/** Parse a `let`/`let*` binding (`(x e)`, `((x T) e)`, or `(x !T e)`) into `(name rhs-expr)`. */
export function xaAirLLetBindName(b: unknown): unknown {
  if ((!(pairp(b) && al_truthy(xaAirProperListP(b))))) {
    return null;
  } else if (((xaListLen(b) === 2n) && symbolp(head(b)))) {
    return [symbolToString(head(b)), nth(1n, b)];
  } else if (((xaListLen(b) === 2n) &&
    pairp(head(b)) &&
    al_truthy(xaAirProperListP(head(b))) &&
    symbolp(head(head(b))))) {
    return [symbolToString(head(head(b))), nth(1n, b)];
  } else if (((xaListLen(b) === 3n) && symbolp(head(b)) && al_truthy(xaAirLBangSymP(nth(1n, b))))) {
    return [symbolToString(head(b)), nth(2n, b)];
  } else {
    return null;
  }
}

/** Recognize special forms that are lowered structurally rather than called as ordinary functions or `->>` steps. */
export function xaAirLSpecialFormP(hn: unknown): unknown {
  return (
    al_equal(hn, "quote") ||
    (
      al_equal(hn, "__xa_vec_lit") ||
      (
        al_equal(hn, "__xa_uniq") ||
        (
          al_equal(hn, "__xa_while") ||
          (
            al_equal(hn, "__xa_setq") ||
            (
              al_equal(hn, "__xa_raw_f64_struct") ||
              (
                al_equal(hn, "__xa_raw_f64_ref") ||
                (
                  al_equal(hn, "__xa_raw_i64_struct") ||
                  (
                    al_equal(hn, "__xa_raw_i64_ref") ||
                    (
                      al_equal(hn, "__xa_plain_vec_p") ||
                      (
                        al_equal(hn, "__xa_raw_f64_struct_p") ||
                        (
                          al_equal(hn, "__xa_raw_i64_struct_p") ||
                          (
                            al_equal(hn, "__xa_lam_ret") ||
                            (
                              al_equal(hn, "lambda") ||
                              (
                                al_equal(hn, "->>") ||
                                (
                                  al_equal(hn, "progn") ||
                                  (
                                    al_equal(hn, "let") ||
                                    (
                                      al_equal(hn, "let*") ||
                                      (
                                        al_equal(hn, "if") ||
                                        (
                                          al_equal(hn, "cond") ||
                                          (
                                            al_equal(hn, "case") ||
                                            (
                                              al_equal(hn, "and") ||
                                              (
                                                al_equal(hn, "or") ||
                                                (
                                                  al_equal(hn, "values") ||
                                                  (
                                                    al_equal(hn, "mv-let") ||
                                                    (
                                                      al_equal(hn, "bind") ||
                                                      (
                                                        al_equal(hn, "with-arena") ||
                                                        (
                                                          al_equal(hn, "catch-return") ||
                                                          (
                                                            al_equal(hn, "return-val") ||
                                                            (
                                                              al_equal(hn, "def") ||
                                                              (
                                                                al_equal(hn, "def-") ||
                                                                (al_equal(hn, "defun") || (al_equal(hn, "defun-local") || al_equal(hn, "export")))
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

/** Push every expression in a list onto the return-count analysis worklist with the same mode and environment. */
export function xaAirLPushAllMode(exprs: unknown, mode: unknown, env: unknown, inCatch: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else {
    return xaAirLPushAllMode(tail(exprs), mode, env, inCatch, cons([mode, head(exprs), env, inCatch], stk));
  }
}

/**
 * Push a sequential body onto the return-count worklist, analyzing only the tail form in `mode` (and
 * non-tail forms when inside `catch-return`).
 */
export function xaAirLPushSeqMode(exprs: unknown, mode: unknown, env: unknown, inCatch: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else if ((tail(exprs) === null)) {
    return cons([mode, head(exprs), env, inCatch], stk);
  } else if (al_truthy(inCatch)) {
    return xaAirLPushSeqMode(tail(exprs), mode, env, inCatch, cons([sym("scan-ret"), head(exprs), env, true], stk));
  } else {
    return xaAirLPushSeqMode(tail(exprs), mode, env, inCatch, stk);
  }
}

/** Add all names bound by a `let` binding list into a lexical shadowing set. */
export function xaAirLBindLetNames(bs: unknown, env: unknown): unknown {
  if ((bs === null)) {
    return env;
  } else {
    const bn = xaAirLLetBindName(head(bs));
    if ((bn === null)) {
      return xaAirLBindLetNames(tail(bs), env);
    } else {
      return xaAirLBindLetNames(tail(bs), xaSbPut(head(bn), true, env));
    }
  }
}

/** Add a list of symbol names (e.g. `mv-let`/`bind` targets) into a lexical shadowing set. */
export function xaAirLBindSymNames(vs: unknown, env: unknown): unknown {
  if ((vs === null)) {
    return env;
  } else {
    const nm = xaAirLVarSymStr(head(vs));
    if ((nm === null)) {
      return xaAirLBindSymNames(tail(vs), env);
    } else {
      return xaAirLBindSymNames(tail(vs), xaSbPut(nm, true, env));
    }
  }
}

/**
 * Walk `let`/`let*` bindings for return-count inference, scanning RHS forms inside `catch-return` and
 * updating sequential shadowing.
 */
export function xaAirLPushLetBinds(bs: unknown, seqP: unknown, modeRhs: unknown, env: unknown, inCatch: unknown, stk: unknown): unknown {
  if ((bs === null)) {
    return cons(env, stk);
  } else {
    const bn = xaAirLLetBindName(head(bs));
    const s1 = (
      (al_truthy(inCatch) && (!(bn === null)))
        ? cons([sym("scan-ret"), nth(1n, bn), env, true], stk)
        : stk
    );
    const nenv = ((al_truthy(seqP) && (!(bn === null))) ? xaSbPut(head(bn), true, env) : env);
    return xaAirLPushLetBinds(tail(bs), seqP, modeRhs, nenv, inCatch, s1);
  }
}

/** Push `cond` test and body expressions onto the return-count inference worklist. */
export function xaAirLPushCondClauses(cls: unknown, mode: unknown, env: unknown, inCatch: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCondClauses(tail(cls), mode, env, inCatch, stk);
    } else {
      const tst = head(cl);
      const cbdy = tail(cl);
      if ((cbdy === null)) {
        return xaAirLPushCondClauses(tail(cls), mode, env, inCatch, cons([mode, tst, env, inCatch], stk));
      } else {
        const __th_1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), tst, env, true], stk) : stk);
        const __th_2 = xaAirLPushSeqMode(cbdy, mode, env, inCatch, __th_1);
        return xaAirLPushCondClauses(tail(cls), mode, env, inCatch, __th_2);
      }
    }
  }
}

/** Push `case` clause bodies onto the return-count worklist and track whether any clause has an empty body. */
export function xaAirLPushCaseClauses(cls: unknown, mode: unknown, env: unknown, inCatch: unknown, stk: unknown, hasEmpty: unknown): unknown {
  if ((cls === null)) {
    return cons(hasEmpty, stk);
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCaseClauses(tail(cls), mode, env, inCatch, stk, hasEmpty);
    } else {
      const cbdy = tail(cl);
      if ((cbdy === null)) {
        return xaAirLPushCaseClauses(tail(cls), mode, env, inCatch, stk, true);
      } else {
        return xaAirLPushCaseClauses(tail(cls), mode, env, inCatch, xaAirLPushSeqMode(cbdy, mode, env, inCatch, stk), hasEmpty);
      }
    }
  }
}

/** Inside `catch-return`, queue non-final `->>` step arguments for `return-val` scanning. */
export function xaAirLPushThreadNonlast(steps: unknown, env: unknown, stk: unknown): unknown {
  if (((steps === null) || (tail(steps) === null))) {
    return stk;
  } else {
    const s = head(steps);
    const s1 = (
      (pairp(s) && al_truthy(xaAirProperListP(s)))
        ? xaAirLPushAllMode(tail(s), sym("scan-ret"), env, true, stk)
        : stk
    );
    return xaAirLPushThreadNonlast(tail(steps), env, s1);
  }
}

/**
 * A negative inferred count describes a function whose actual result arity
 * follows its tail callee. Its AIR signature reserves up to eight value lanes.
 */
export function xaAirLRetcntCapacity(rc: unknown): unknown {
  if ((rc < 0n)) {
    return 8n;
  } else {
    return rc;
  }
}

/**
 * Query either the scalar arities used during the module fixpoint or a read-only signature table view.
 * The latter avoids projecting the whole module before inferring each lambda or return-val expression.
 */
// local
function xaAirLRetcntGet(name: unknown, arities: unknown): unknown {
  if (pairp(arities)) {
    return nth(1n, xaSbGetVal(name, head(arities)));
  } else {
    return xaSbGetVal(name, arities);
  }
}

/** Test membership independently of the result count, preserving catch-return's unknown-callee rules. */
// local
function xaAirLRetcntHasP(name: unknown, arities: unknown): unknown {
  return xaSbHasP(name, (pairp(arities) ? head(arities) : arities));
}

/** Look up the inferred return-value count of a call target, returning -1 for dynamic/higher-order callees. */
export function xaAirLInferCallRetcnt(hn: unknown, env: unknown, fnRetMap: unknown): unknown {
  const aliasP = ((!(hn === null)) ? xaBiAliasP(hn) : null);
  const name = (al_truthy(aliasP) ? xaBiName(hn) : hn);
  const lexicalP = ((!al_truthy(aliasP)) ? ((!(name === null)) ? xaSbHasP(name, env) : null) : null);
  const rc = (
    (al_truthy(aliasP) || al_truthy(lexicalP) || (name === null))
      ? null
      : xaAirLRetcntGet(name, fnRetMap)
  );
  if ((!(rc === null))) {
    return rc;
  } else if (((!al_truthy(lexicalP)) && al_equal(name, "ffi-f64-dot-norm-ptr"))) {
    return 2n;
  } else if (((name === null) || al_truthy(lexicalP) || al_equal(name, "funcall") || al_equal(name, "apply"))) {
    return -1n;
  } else {
    return 1n;
  }
}

/** Infer the return-value count of a call with arguments, resolving unshadowed known-fn/builtin `funcall`/`apply` targets. */
export function xaAirLInferCallRetcntArgs(hn: unknown, args: unknown, env: unknown, fnRetMap: unknown): unknown {
  const aliasP = ((!(hn === null)) ? xaBiAliasP(hn) : null);
  const name = (al_truthy(aliasP) ? xaBiName(hn) : hn);
  const lexicalP = ((!al_truthy(aliasP)) ? ((!(name === null)) ? xaSbHasP(name, env) : null) : null);
  const rc = (
    (al_truthy(aliasP) || al_truthy(lexicalP) || (name === null))
      ? null
      : xaAirLRetcntGet(name, fnRetMap)
  );
  if ((!(rc === null))) {
    return rc;
  } else if (((!al_truthy(lexicalP)) && al_equal(name, "ffi-f64-dot-norm-ptr"))) {
    return 2n;
  } else if (((!al_truthy(lexicalP)) && (al_equal(name, "funcall") || al_equal(name, "apply")))) {
    if ((pairp(args) && symbolp(head(args)) && (!(head(args) === null)) && (!(al_eq(head(args), true))))) {
      const tnm = symbolToString(head(args));
      const tAlias = xaBiAliasP(tnm);
      const tBase = (al_truthy(tAlias) ? xaBiName(tnm) : tnm);
      if ((al_equal(tBase, "funcall") || al_equal(tBase, "apply"))) {
        return -1n;
      } else if (((!al_truthy(tAlias)) && al_truthy(xaSbHasP(tBase, env)))) {
        return -1n;
      } else if (((!al_truthy(tAlias)) && al_truthy(xaAirLRetcntHasP(tBase, fnRetMap)))) {
        return xaAirLRetcntGet(tBase, fnRetMap);
      } else if (al_equal(tBase, "ffi-f64-dot-norm-ptr")) {
        return 2n;
      } else if (al_truthy(xaAirLBuiltinSymP(tBase))) {
        return 1n;
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  } else if (((name === null) || al_truthy(lexicalP))) {
    return -1n;
  } else {
    return 1n;
  }
}

/**
 * Worklist-driven analyzer inferring a function body's return arity (1, N, or -1 for callee-forwarded
 * dynamic arity).
 */
export function xaAirLInferRetcntLoop(stk: unknown, fnRetMap: unknown, hasMv: unknown, maxCnt: unknown): unknown {
  if ((stk === null)) {
    if (al_truthy(hasMv)) {
      return maxCnt;
    } else {
      return 1n;
    }
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const mode = nth(0n, it);
    const e = nth(1n, it);
    const env = nth(2n, it);
    const inCatch = nth(3n, it);
    if ((!pairp(e))) {
      const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
      return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc);
    } else if ((!al_truthy(xaAirProperListP(e)))) {
      return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
    } else if ((!symbolp(head(e)))) {
      if ((al_eq(mode, sym("tail")) || al_truthy(inCatch))) {
        return -1n;
      } else {
        return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
      }
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "lambda") || al_equal(hn, "__xa_vec_lit"))) {
        const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
        return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc);
      } else if ((al_equal(hn, "__xa_while") ||
        al_equal(hn, "__xa_raw_f64_struct") ||
        al_equal(hn, "__xa_raw_f64_ref") ||
        al_equal(hn, "__xa_raw_i64_struct") ||
        al_equal(hn, "__xa_raw_i64_ref") ||
        al_equal(hn, "__xa_plain_vec_p") ||
        al_equal(hn, "__xa_raw_f64_struct_p") ||
        al_equal(hn, "__xa_raw_i64_struct_p") ||
        al_equal(hn, "__xa_lam_ret"))) {
        const s1 = (al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem);
        const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
        return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc);
      } else if (al_equal(hn, "__xa_setq")) {
        const s1 = (
          (al_truthy(inCatch) && pairp(tail(args)))
            ? cons([sym("scan-ret"), nth(1n, args), env, true], rem)
            : rem
        );
        const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
        return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc);
      } else if (al_equal(hn, "__xa_uniq")) {
        if (pairp(tail(args))) {
          return xaAirLInferRetcntLoop(cons([mode, nth(1n, args), env, inCatch], rem), fnRetMap, hasMv, maxCnt);
        } else {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        }
      } else if (al_equal(hn, "values")) {
        const s1 = (al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem);
        if (al_eq(mode, sym("tail"))) {
          const nv = xaListLen(args);
          return xaAirLInferRetcntLoop(s1, fnRetMap, true, ((nv > maxCnt) ? nv : maxCnt));
        } else {
          return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, maxCnt);
        }
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        if ((args === null)) {
          const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc);
        } else {
          return xaAirLInferRetcntLoop(xaAirLPushSeqMode(args, mode, env, inCatch, rem), fnRetMap, hasMv, maxCnt);
        }
      } else if (al_equal(hn, "catch-return")) {
        if (al_eq(mode, sym("scan-ret"))) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else if ((args === null)) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, ((maxCnt < 1n) ? 1n : maxCnt));
        } else {
          return xaAirLInferRetcntLoop(xaAirLPushSeqMode(args, sym("tail"), env, true, rem), fnRetMap, hasMv, maxCnt);
        }
      } else if (al_equal(hn, "return-val")) {
        if (al_truthy(inCatch)) {
          if (pairp(args)) {
            return xaAirLInferRetcntLoop(cons([sym("tail"), head(args), env, true], rem), fnRetMap, hasMv, maxCnt);
          } else {
            return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, ((maxCnt < 1n) ? 1n : maxCnt));
          }
        } else {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else {
          const seqP = al_equal(hn, "let*");
          const pr = xaAirLPushLetBinds(head(args), seqP, sym("scan-ret"), env, inCatch, rem);
          const nenv = (al_truthy(seqP) ? head(pr) : xaAirLBindLetNames(head(args), env));
          const s1 = tail(pr);
          const bdy = tail(args);
          if ((bdy === null)) {
            const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
            return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc);
          } else {
            return xaAirLInferRetcntLoop(xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1), fnRetMap, hasMv, maxCnt);
          }
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((args === null) || (tail(args) === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else {
          const vars = head(args);
          const prod = nth(1n, args);
          const bdy = tail(tail(args));
          const nenv = xaAirLBindSymNames(vars, env);
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), prod, env, true], rem) : rem);
          if ((bdy === null)) {
            const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
            return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, nc);
          } else {
            return xaAirLInferRetcntLoop(xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1), fnRetMap, hasMv, maxCnt);
          }
        }
      } else if (al_equal(hn, "if")) {
        if ((tail(args) === null)) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else {
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), nth(0n, args), env, true], rem) : rem);
          const s2 = cons([mode, nth(1n, args), env, inCatch], s1);
          const hasEls = pairp(tail(tail(args)));
          const s3 = (al_truthy(hasEls) ? cons([mode, nth(2n, args), env, inCatch], s2) : s2);
          const nc = (((!al_truthy(hasEls)) && al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
          return xaAirLInferRetcntLoop(s3, fnRetMap, hasMv, nc);
        }
      } else if (al_equal(hn, "cond")) {
        if ((args === null)) {
          const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc);
        } else {
          return xaAirLInferRetcntLoop(xaAirLPushCondClauses(args, mode, env, inCatch, rem), fnRetMap, hasMv, maxCnt);
        }
      } else if (al_equal(hn, "case")) {
        if ((args === null)) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else {
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), head(args), env, true], rem) : rem);
          const cr = xaAirLPushCaseClauses(tail(args), mode, env, inCatch, s1, null);
          const nc = (
            (((tail(args) === null) || al_truthy(head(cr))) && al_eq(mode, sym("tail")) && (maxCnt < 1n))
              ? 1n
              : maxCnt
          );
          return xaAirLInferRetcntLoop(tail(cr), fnRetMap, hasMv, nc);
        }
      } else if ((al_equal(hn, "and") || al_equal(hn, "or"))) {
        if ((args === null)) {
          const nc = ((al_eq(mode, sym("tail")) && (maxCnt < 1n)) ? 1n : maxCnt);
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, nc);
        } else {
          return xaAirLInferRetcntLoop(xaAirLPushSeqMode(args, mode, env, inCatch, rem), fnRetMap, hasMv, maxCnt);
        }
      } else if ((al_equal(hn, "->>") && al_truthy(inCatch) && pairp(tail(args)))) {
        return -1n;
      } else if (al_equal(hn, "->>")) {
        if ((args === null)) {
          return xaAirLInferRetcntLoop(rem, fnRetMap, hasMv, maxCnt);
        } else {
          const init = head(args);
          const steps = tail(args);
          if ((steps === null)) {
            return xaAirLInferRetcntLoop(cons([mode, init, env, inCatch], rem), fnRetMap, hasMv, maxCnt);
          } else {
            const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), init, env, true], rem) : rem);
            const s2 = (al_truthy(inCatch) ? xaAirLPushThreadNonlast(steps, env, s1) : s1);
            const ls = head(reverse(steps));
            const s3 = (
              (al_truthy(inCatch) && pairp(ls) && al_truthy(xaAirProperListP(ls)))
                ? xaAirLPushAllMode(tail(ls), sym("scan-ret"), env, true, s2)
                : s2
            );
            const lhn = (symbolp(ls) ? symbolToString(ls) : ((pairp(ls) && al_truthy(xaAirProperListP(ls)) && symbolp(head(ls))) ? symbolToString(head(ls)) : null));
            if ((!(al_eq(mode, sym("tail"))))) {
              return xaAirLInferRetcntLoop(s3, fnRetMap, hasMv, maxCnt);
            } else {
              const rc = xaAirLInferCallRetcnt(lhn, env, fnRetMap);
              if ((rc < 0n)) {
                return -1n;
              } else if ((rc === 1n)) {
                return xaAirLInferRetcntLoop(s3, fnRetMap, hasMv, ((maxCnt < 1n) ? 1n : maxCnt));
              } else {
                return xaAirLInferRetcntLoop(s3, fnRetMap, true, ((rc > maxCnt) ? rc : maxCnt));
              }
            }
          }
        }
      } else {
        const s1 = (al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem);
        const rc = xaAirLInferCallRetcntArgs(hn, args, env, fnRetMap);
        const bn = (al_truthy(xaBiAliasP(hn)) ? xaBiName(hn) : hn);
        if ((al_truthy(inCatch) &&
          ((rc < 0n) ||
            al_truthy(xaAirLRetcntHasP(hn, fnRetMap)) ||
            al_equal(bn, "funcall") ||
            al_equal(bn, "apply")))) {
          return -1n;
        } else if ((!(al_eq(mode, sym("tail"))))) {
          return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, maxCnt);
        } else if ((rc < 0n)) {
          return -1n;
        } else if ((rc === 1n)) {
          return xaAirLInferRetcntLoop(s1, fnRetMap, hasMv, ((maxCnt < 1n) ? 1n : maxCnt));
        } else {
          return xaAirLInferRetcntLoop(s1, fnRetMap, true, ((rc > maxCnt) ? rc : maxCnt));
        }
      }
    }
  }
}

/** Seed a lexical shadowing set with parameter names from either string names or `(name ...)` descriptors. */
export function xaAirLSeedParamNamesSet(params: unknown, m: unknown): unknown {
  if ((params === null)) {
    return m;
  } else {
    const it = head(params);
    return xaAirLSeedParamNamesSet(tail(params), xaSbPut((stringp(it) ? it : nth(0n, it)), true, m));
  }
}

/** Infer the return-value arity of a single expression in tail position. */
export function xaAirLInferExprRetcnt(expr: unknown, env: unknown, fnRetMap: unknown): unknown {
  return xaAirLInferRetcntLoop([[sym("tail"), expr, env, null]], fnRetMap, null, 0n);
}

/** Infer the return-value arity of a function or lambda from its tail body expression and parameter shadowing set. */
export function xaAirLInferFnRetcnt(body: unknown, params: unknown, fnRetMap: unknown): unknown {
  const lastB = head(reverse(body));
  const env0 = xaAirLSeedParamNamesSet(params, new Map());
  return xaAirLInferExprRetcnt(lastB, env0, fnRetMap);
}

/** Initialize the function return-count map from parsed top-level definition records. */
export function xaAirLFnsigsToRetmapDefs(defs: unknown, m: unknown): unknown {
  if ((defs === null)) {
    return m;
  } else {
    const d = head(defs);
    return xaAirLFnsigsToRetmapDefs(tail(defs), xaSbPut(nth(0n, d), nth(2n, d), m));
  }
}

/** The prefilter must admit every call the fixed-point pass could widen. */
export function xaAirLCallCanMvP(hn: unknown, env: unknown, mvSet: unknown, fnRetMap: unknown): unknown {
  return (
    (!(xaAirLInferCallRetcnt(hn, env, fnRetMap) === 1n))
      ? true
      : ((!(hn === null)) ? ((!al_truthy(xaBiAliasP(hn))) ? xaSbHasP(hn, mvSet) : null) : null)
  );
}

/** Prefilter helper checking whether a call (including `funcall`/`apply` of a candidate callee) may yield multiple values. */
export function xaAirLCallCanMvPArgs(hn: unknown, args: unknown, env: unknown, mvSet: unknown, fnRetMap: unknown): unknown {
  return (
    (!(xaAirLInferCallRetcntArgs(hn, args, env, fnRetMap) === 1n))
      ? true
      : al_or(
        ((!(hn === null)) ? ((!al_truthy(xaBiAliasP(hn))) ? xaSbHasP(hn, mvSet) : null) : null),
        () => (() => {
          const bn = (((!(hn === null)) && al_truthy(xaBiAliasP(hn))) ? xaBiName(hn) : hn);
          return (
            (al_equal(bn, "funcall") || al_equal(bn, "apply"))
              ? (
                pairp(args)
                  ? (
                    symbolp(head(args))
                      ? (() => {
                        const tnm = symbolToString(head(args));
                        return ((!al_truthy(xaBiAliasP(tnm))) ? xaSbHasP(tnm, mvSet) : null);
                      })()
                      : null
                  )
                  : null
              )
              : null
          );
        })()
      )
  );
}

/**
 * Fast prefilter worklist checking whether an expression can return multiple values or forward a dynamic
 * multi-value tail call.
 */
export function xaAirLExprCanMvLoop(stk: unknown, mvSet: unknown, fnRetMap: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const mode = nth(0n, it);
    const e = nth(1n, it);
    const env = nth(2n, it);
    const inCatch = nth(3n, it);
    if (((!pairp(e)) || (!al_truthy(xaAirProperListP(e))))) {
      return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
    } else if ((!symbolp(head(e)))) {
      return (
        al_eq(mode, sym("tail"))
          ? true
          : (al_truthy(inCatch) ? inCatch : xaAirLExprCanMvLoop(rem, mvSet, fnRetMap))
      );
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "lambda") || al_equal(hn, "__xa_vec_lit"))) {
        return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
      } else if ((al_equal(hn, "__xa_while") ||
        al_equal(hn, "__xa_raw_f64_struct") ||
        al_equal(hn, "__xa_raw_f64_ref") ||
        al_equal(hn, "__xa_raw_i64_struct") ||
        al_equal(hn, "__xa_raw_i64_ref") ||
        al_equal(hn, "__xa_plain_vec_p") ||
        al_equal(hn, "__xa_raw_f64_struct_p") ||
        al_equal(hn, "__xa_raw_i64_struct_p") ||
        al_equal(hn, "__xa_lam_ret"))) {
        return xaAirLExprCanMvLoop((al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem), mvSet, fnRetMap);
      } else if (al_equal(hn, "__xa_setq")) {
        return xaAirLExprCanMvLoop((
          (al_truthy(inCatch) && pairp(tail(args)))
            ? cons([sym("scan-ret"), nth(1n, args), env, true], rem)
            : rem
        ), mvSet, fnRetMap);
      } else if (al_equal(hn, "__xa_uniq")) {
        return xaAirLExprCanMvLoop((pairp(tail(args)) ? cons([mode, nth(1n, args), env, inCatch], rem) : rem), mvSet, fnRetMap);
      } else if (al_equal(hn, "values")) {
        if ((al_eq(mode, sym("tail")) && (!(xaListLen(args) === 1n)))) {
          return true;
        } else {
          return xaAirLExprCanMvLoop((al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem), mvSet, fnRetMap);
        }
      } else if ((al_equal(hn, "progn") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or"))) {
        return xaAirLExprCanMvLoop(((args === null) ? rem : xaAirLPushSeqMode(args, mode, env, inCatch, rem)), mvSet, fnRetMap);
      } else if (al_equal(hn, "catch-return")) {
        if ((al_eq(mode, sym("scan-ret")) || (args === null))) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else {
          return xaAirLExprCanMvLoop(xaAirLPushSeqMode(args, sym("tail"), env, true, rem), mvSet, fnRetMap);
        }
      } else if (al_equal(hn, "return-val")) {
        return xaAirLExprCanMvLoop(((al_truthy(inCatch) && pairp(args)) ? cons([sym("tail"), head(args), env, true], rem) : rem), mvSet, fnRetMap);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else {
          const seqP = al_equal(hn, "let*");
          const pr = xaAirLPushLetBinds(head(args), seqP, sym("scan-ret"), env, inCatch, rem);
          const nenv = (al_truthy(seqP) ? head(pr) : xaAirLBindLetNames(head(args), env));
          const s1 = tail(pr);
          const bdy = tail(args);
          return xaAirLExprCanMvLoop(((bdy === null) ? s1 : xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1)), mvSet, fnRetMap);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((args === null) || (tail(args) === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else {
          const nenv = xaAirLBindSymNames(head(args), env);
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), nth(1n, args), env, true], rem) : rem);
          const bdy = tail(tail(args));
          return xaAirLExprCanMvLoop(((bdy === null) ? s1 : xaAirLPushSeqMode(bdy, mode, nenv, inCatch, s1)), mvSet, fnRetMap);
        }
      } else if (al_equal(hn, "if")) {
        if ((tail(args) === null)) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else {
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), nth(0n, args), env, true], rem) : rem);
          const s2 = cons([mode, nth(1n, args), env, inCatch], s1);
          const s3 = (pairp(tail(tail(args))) ? cons([mode, nth(2n, args), env, inCatch], s2) : s2);
          return xaAirLExprCanMvLoop(s3, mvSet, fnRetMap);
        }
      } else if (al_equal(hn, "cond")) {
        return xaAirLExprCanMvLoop(((args === null) ? rem : xaAirLPushCondClauses(args, mode, env, inCatch, rem)), mvSet, fnRetMap);
      } else if (al_equal(hn, "case")) {
        if ((args === null)) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else {
          const s1 = (al_truthy(inCatch) ? cons([sym("scan-ret"), head(args), env, true], rem) : rem);
          const cr = xaAirLPushCaseClauses(tail(args), mode, env, inCatch, s1, null);
          return xaAirLExprCanMvLoop(tail(cr), mvSet, fnRetMap);
        }
      } else if (al_equal(hn, "->>")) {
        if ((args === null)) {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        } else if ((tail(args) === null)) {
          return xaAirLExprCanMvLoop(cons([mode, head(args), env, inCatch], rem), mvSet, fnRetMap);
        } else if (al_truthy(inCatch)) {
          return true;
        } else if (al_eq(mode, sym("tail"))) {
          const step = head(reverse(tail(args)));
          const head_2 = (pairp(step) ? head(step) : step);
          const lhn = (symbolp(head_2) ? symbolToString(head_2) : null);
          return al_or(
            xaAirLCallCanMvP(lhn, env, mvSet, fnRetMap),
            () => xaAirLExprCanMvLoop(rem, mvSet, fnRetMap)
          );
        } else {
          return xaAirLExprCanMvLoop(rem, mvSet, fnRetMap);
        }
      } else {
        const bn = (al_truthy(xaBiAliasP(hn)) ? xaBiName(hn) : hn);
        return al_or(
          (
            al_truthy((al_truthy(inCatch) ? inCatch : al_eq(mode, sym("tail"))))
              ? xaAirLCallCanMvPArgs(hn, args, env, mvSet, fnRetMap)
              : null
          ),
          () => al_or(
            (
              al_truthy(inCatch)
                ? al_or(xaSbHasP(hn, fnRetMap), () => (al_equal(bn, "funcall") || al_equal(bn, "apply")))
                : null
            ),
            () => xaAirLExprCanMvLoop((al_truthy(inCatch) ? xaAirLPushAllMode(args, sym("scan-ret"), env, true, rem) : rem), mvSet, fnRetMap)
          )
        );
      }
    }
  }
}

/** Collect top-level functions lacking explicit return annotations as candidates for multi-value arity widening. */
export function xaAirLBuildMvCandSet(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    return xaAirLBuildMvCandSet(tail(defs), ((al_truthy(nth(5n, d)) || al_truthy(nth(8n, d))) ? acc : xaSbPut(nth(0n, d), true, acc)));
  }
}

/** Filter unannotated definitions down to those whose bodies can potentially return multiple values. */
export function xaAirLFilterMvDefs(defs: unknown, mvSet: unknown, fnRetMap: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    const isMain = nth(5n, d);
    const hasRet = nth(8n, d);
    if ((al_truthy(isMain) || al_truthy(hasRet))) {
      return xaAirLFilterMvDefs(tail(defs), mvSet, fnRetMap, acc);
    } else {
      const lastB = head(reverse(nth(4n, d)));
      const env0 = xaAirLSeedParamNamesSet(nth(9n, d), new Map());
      const keep = xaAirLExprCanMvLoop([[sym("tail"), lastB, env0, null]], mvSet, fnRetMap);
      return xaAirLFilterMvDefs(tail(defs), mvSet, fnRetMap, (al_truthy(keep) ? cons(d, acc) : acc));
    }
  }
}

/** Run one fixpoint pass updating inferred return counts across candidate multi-value definitions. */
export function xaAirLRetcntFpPass(defs: unknown, fnRetMap: unknown, changed: unknown): unknown {
  if ((defs === null)) {
    return cons(fnRetMap, changed);
  } else {
    const d = head(defs);
    const fname = nth(0n, d);
    const params = nth(9n, d);
    const body = nth(4n, d);
    const isMain = nth(5n, d);
    const hasRet = nth(8n, d);
    if ((al_truthy(isMain) || al_truthy(hasRet))) {
      return xaAirLRetcntFpPass(tail(defs), fnRetMap, changed);
    } else {
      const oldRc = xaSbGetVal(fname, fnRetMap);
      const newRc = xaAirLInferFnRetcnt(body, params, fnRetMap);
      if ((oldRc === newRc)) {
        return xaAirLRetcntFpPass(tail(defs), fnRetMap, changed);
      } else {
        return xaAirLRetcntFpPass(tail(defs), xaSbPut(fname, newRc, fnRetMap), true);
      }
    }
  }
}

/** Iterate return-count inference until fixpoint or the iteration bound is reached. */
export function xaAirLRetcntFpLoop(defs: unknown, fnRetMap: unknown, iters: unknown): unknown {
  if ((iters <= 0n)) {
    return fnRetMap;
  } else {
    const res = xaAirLRetcntFpPass(defs, fnRetMap, null);
    if ((tail(res) === null)) {
      return head(res);
    } else {
      return xaAirLRetcntFpLoop(defs, head(res), al_wrap((iters - 1n)));
    }
  }
}

/**
 * Write converged return counts back into parsed definition records and the module signature table; a sig's fifth
 * element marks callees that return exactly `rc` values on every path (see `xa-air-l-exact-mv-loop`).
 */
export function xaAirLApplyRetcntDefs(defs: unknown, fnRetMap: unknown, exactM: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return [fnSigs, reverse(acc)];
  } else {
    const d = head(defs);
    const fname = nth(0n, d);
    const params = nth(1n, d);
    const rc = xaSbGetVal(fname, fnRetMap);
    const caps = nth(3n, d);
    const fbip = ((xaListLen(d) > 10n) ? nth(10n, d) : null);
    const nd = xaAppendFast(
      [
        fname,
        params,
        rc,
        caps,
        nth(4n, d),
        nth(5n, d),
        nth(6n, d),
        nth(7n, d),
        nth(8n, d),
        nth(9n, d),
        fbip
      ],
      xaAirLDefTail(d, 11n)
    );
    const nsigs = xaSbPut(fname, [xaListLen(params), rc, caps, nth(7n, d), xaSbGetVal(fname, exactM)], fnSigs);
    return xaAirLApplyRetcntDefs(tail(defs), fnRetMap, exactM, nsigs, cons(nd, acc));
  }
}

/** Optional trailing fields of a def record from index `k` on (`kst` at 11, struct guard info at 12), or nil. */
export function xaAirLDefTail(d: unknown, k: unknown): unknown {
  if ((d === null)) {
    return null;
  } else if ((k <= 0n)) {
    return d;
  } else {
    return xaAirLDefTail(tail(d), al_wrap((k - 1n)));
  }
}

/**
 * Parse a top-level `def`/`defun` form into a normalized definition record with params, return guards,
 * caps, and stripped body.
 */
export function xaAirLParseDef(form: unknown): unknown {
  if (((!al_truthy(xaAirProperListP(form))) || (xaListLen(form) < 4n))) {
    return xaAirErr("air-lower: malformed def form");
  } else {
    const fname = xaAirIdentStr(nth(1n, form));
    const pforms = nth(2n, form);
    const rest = tail(tail(tail(form)));
    if ((fname === null)) {
      return xaAirErr("air-lower: def name must be non-empty symbol");
    } else if ((!al_truthy(xaAirProperListP(pforms)))) {
      return xaAirErr("air-lower: def params must be proper list");
    } else {
      const pr = xaAirLParseParamsFull(pforms);
      if (al_truthy(xaAirErrP(pr))) {
        return pr;
      } else {
        const pinfo = tail(pr);
        const params = nth(0n, pinfo);
        const pguards = nth(1n, pinfo);
        const rawPnames = nth(2n, pinfo);
        const hasRet = (pairp(rest) ? (al_truthy(xaAirLSymEq(head(rest), "->")) ? pairp(tail(rest)) : null) : null);
        const rawret = (al_truthy(hasRet) ? nth(1n, rest) : null);
        const afterRet = (al_truthy(hasRet) ? tail(tail(rest)) : rest);
        const hasCap = (
          pairp(afterRet)
            ? (
              pairp(tail(afterRet))
                ? al_or(
                  xaAirLBangSymP(head(afterRet)),
                  () => (pairp(head(afterRet)) ? xaAirLBangSymP(head(head(afterRet))) : null)
                )
                : null
            )
            : null
        );
        const cr = (al_truthy(hasCap) ? xaAirLParseCaps(head(afterRet)) : xaAirOk(0n));
        const body0 = (al_truthy(hasCap) ? tail(afterRet) : afterRet);
        const body = xaAirLStripContracts(body0);
        if (al_truthy(xaAirErrP(cr))) {
          return cr;
        } else if ((xaListLen(params) > 1030n)) {
          return xaAirErr(("air-lower: Too many function parameters (max 1030) in " + fname));
        } else if ((body === null)) {
          return xaAirErr(("air-lower: empty body in " + fname));
        } else {
          const retcnt = (al_truthy(hasRet) ? xaAirLRetCountFromType(rawret) : 1n);
          const rguards = (al_truthy(hasRet) ? xaAirLRetGuardsFromType(rawret) : null);
          if ((retcnt > 8n)) {
            return xaAirErr("values: more than 8 return values not supported");
          } else {
            return xaAirOk([fname, params, retcnt, tail(cr), body, null, pguards, rguards, hasRet, rawPnames]);
          }
        }
      }
    }
  }
}

/**
 * Run the multi-value prefilter and fixpoint return-arity inference across all module definitions, then find the
 * exact multi-value functions. Imported signatures (`sigs0` entries no local def overrides, e.g. XAO externs whose
 * dynamic -1 count is unknown) seed the map so a local tail call to them widens the caller exactly as a funcall does.
 */
export function xaAirLResolveRetcnts(defs0: unknown, sigs0: unknown): unknown {
  const rm0 = xaAirLFnsigsToRetmapDefs(defs0, xaAirLFnsigsToRetmap(sigs0));
  const mvSet = xaAirLBuildMvCandSet(defs0, new Map());
  const mvDefs = xaAirLFilterMvDefs(defs0, mvSet, rm0, null);
  const rm1 = ((mvDefs === null) ? rm0 : xaAirLRetcntFpLoop(mvDefs, rm0, al_wrap((xaListLen(mvDefs) + 2n))));
  const ex0 = xaAirLExactCands(mvDefs, rm1, new Map());
  const ex1 = (
    (al_len(ex0) === 0n)
      ? ex0
      : xaAirLExactFpLoop(mvDefs, rm1, sigs0, ex0, al_wrap((xaListLen(mvDefs) + 2n)))
  );
  return xaAirLApplyRetcntDefs(defs0, rm1, ex1, sigs0, null);
}

/**
 * Tail-position worklist: t when every path returns exactly `n` values (non-call tails pad to `n`; tail calls must hit an
 * exact local function of count `n`); nil for other user/imported, closure, funcall/apply, `->>` or catch tails.
 */
export function xaAirLExactMvLoop(stk: unknown, n: unknown, fnRetMap: unknown, sigs: unknown, exactM: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = nth(1n, it);
    const env = nth(2n, it);
    if ((!pairp(e))) {
      return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM);
    } else if (((!al_truthy(xaAirProperListP(e))) || (!symbolp(head(e))))) {
      return null;
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") ||
        al_equal(hn, "lambda") ||
        al_equal(hn, "values") ||
        al_equal(hn, "__xa_vec_lit") ||
        al_equal(hn, "__xa_while") ||
        al_equal(hn, "__xa_setq") ||
        al_equal(hn, "__xa_raw_f64_struct") ||
        al_equal(hn, "__xa_raw_f64_ref") ||
        al_equal(hn, "__xa_raw_i64_struct") ||
        al_equal(hn, "__xa_raw_i64_ref") ||
        al_equal(hn, "__xa_plain_vec_p") ||
        al_equal(hn, "__xa_raw_f64_struct_p") ||
        al_equal(hn, "__xa_raw_i64_struct_p") ||
        al_equal(hn, "__xa_lam_ret"))) {
        return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM);
      } else if (al_equal(hn, "__xa_uniq")) {
        return xaAirLExactMvLoop((pairp(tail(args)) ? cons([sym("tail"), nth(1n, args), env, null], rem) : rem), n, fnRetMap, sigs, exactM);
      } else if ((al_equal(hn, "catch-return") || al_equal(hn, "return-val") || al_equal(hn, "->>"))) {
        return null;
      } else if ((al_equal(hn, "progn") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or"))) {
        return xaAirLExactMvLoop(xaAirLPushSeqMode(args, sym("tail"), env, null, rem), n, fnRetMap, sigs, exactM);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return null;
        } else {
          return xaAirLExactMvLoop(xaAirLPushSeqMode(tail(args), sym("tail"), xaAirLBindLetNames(head(args), env), null, rem), n, fnRetMap, sigs, exactM);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((args === null) || (tail(args) === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return null;
        } else {
          return xaAirLExactMvLoop(xaAirLPushSeqMode(tail(tail(args)), sym("tail"), xaAirLBindSymNames(head(args), env), null, rem), n, fnRetMap, sigs, exactM);
        }
      } else if (al_equal(hn, "if")) {
        const s1 = (pairp(tail(args)) ? cons([sym("tail"), nth(1n, args), env, null], rem) : rem);
        const s2 = (
          (pairp(tail(args)) && pairp(tail(tail(args))))
            ? cons([sym("tail"), nth(2n, args), env, null], s1)
            : s1
        );
        return xaAirLExactMvLoop(s2, n, fnRetMap, sigs, exactM);
      } else if (al_equal(hn, "cond")) {
        return xaAirLExactMvLoop(xaAirLPushCondClauses(args, sym("tail"), env, null, rem), n, fnRetMap, sigs, exactM);
      } else if (al_equal(hn, "case")) {
        if ((args === null)) {
          return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM);
        } else {
          return xaAirLExactMvLoop(tail(xaAirLPushCaseClauses(tail(args), sym("tail"), env, null, rem, null)), n, fnRetMap, sigs, exactM);
        }
      } else {
        const aliasP = xaBiAliasP(hn);
        const bn = (al_truthy(aliasP) ? xaBiName(hn) : hn);
        if (((!al_truthy(aliasP)) && al_truthy(xaSbHasP(hn, env)))) {
          return null;
        } else if (((!al_truthy(aliasP)) && (al_truthy(xaSbHasP(hn, fnRetMap)) || al_truthy(xaSbHasP(hn, sigs))))) {
          if ((al_truthy(xaSbGetVal(hn, exactM)) && al_equal(xaSbGetVal(hn, fnRetMap), n))) {
            return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM);
          } else {
            return null;
          }
        } else if ((al_equal(bn, "funcall") || al_equal(bn, "apply"))) {
          return null;
        } else {
          return xaAirLExactMvLoop(rem, n, fnRetMap, sigs, exactM);
        }
      }
    }
  }
}

/** Optimistic exact-MV candidates: unannotated non-entry definitions whose inferred return count is >= 2. */
export function xaAirLExactCands(defs: unknown, fnRetMap: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const rc = xaSbGetVal(nth(0n, d), fnRetMap);
    return xaAirLExactCands(tail(defs), fnRetMap, (
      (numberp(rc) && (rc >= 2n) && (!(al_truthy(nth(5n, d)))) && (!(al_truthy(nth(8n, d)))))
        ? xaSbPut(nth(0n, d), true, acc)
        : acc
    ));
  }
}

/** One pass dropping candidates that have an inexact tail position under the current exact set. */
export function xaAirLExactFpPass(defs: unknown, fnRetMap: unknown, sigs: unknown, exactM: unknown, changed: unknown): unknown {
  if ((defs === null)) {
    return cons(exactM, changed);
  } else {
    const d = head(defs);
    const fname = nth(0n, d);
    if ((!(al_truthy(xaSbGetVal(fname, exactM))))) {
      return xaAirLExactFpPass(tail(defs), fnRetMap, sigs, exactM, changed);
    } else {
      const n = xaSbGetVal(fname, fnRetMap);
      const env0 = xaAirLSeedParamNamesSet(nth(9n, d), new Map());
      const ok = xaAirLExactMvLoop([[sym("tail"), head(reverse(nth(4n, d))), env0, null]], n, fnRetMap, sigs, exactM);
      if (al_truthy(ok)) {
        return xaAirLExactFpPass(tail(defs), fnRetMap, sigs, exactM, changed);
      } else {
        return xaAirLExactFpPass(tail(defs), fnRetMap, sigs, xaSbPut(fname, null, exactM), true);
      }
    }
  }
}

/** Iterate the exact-MV pass to its greatest fixpoint (a non-converged bound falls back to no exact functions). */
export function xaAirLExactFpLoop(defs: unknown, fnRetMap: unknown, sigs: unknown, exactM: unknown, iters: unknown): unknown {
  if ((iters <= 0n)) {
    return new Map();
  } else {
    const res = xaAirLExactFpPass(defs, fnRetMap, sigs, exactM, null);
    if ((tail(res) === null)) {
      return head(res);
    } else {
      return xaAirLExactFpLoop(defs, fnRetMap, sigs, head(res), al_wrap((iters - 1n)));
    }
  }
}

/**
 * Partition top-level forms into function definitions and top-level statements, synthesizing the entry
 * function and resolving return arities.
 */
export function xaAirLScanTopLoop(forms: unknown, fnSigs: unknown, defsRev: unknown, topsRev: unknown, topFnName: unknown): unknown {
  if ((forms === null)) {
    const tfn = ((stringp(topFnName) && (al_len(topFnName) > 0n)) ? topFnName : "xa_main");
    const baseRes = ((topsRev === null) ? xaAirOk([fnSigs, reverse(defsRev)]) : (al_truthy(xaSbHasP(tfn, fnSigs)) ? xaAirErr(("air-lower: top-level expressions conflict with existing " + (tfn + " definition"))) : (() => {
      const mainDef = [tfn, null, 1n, 0n, reverse(topsRev), true, null, null, true, null];
      const nsigs = xaSbPut(tfn, [0n, 1n, 0n], fnSigs);
      return xaAirOk([nsigs, reverse(cons(mainDef, defsRev))]);
    })()));
    if (al_truthy(xaAirErrP(baseRes))) {
      return baseRes;
    } else {
      return xaAirOk(xaAirLResolveRetcnts(nth(1n, tail(baseRes)), nth(0n, tail(baseRes))));
    }
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (pairp(f)) {
      const hn = xaAirLHeadName(f);
      if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const dr = xaAirLParseDef(f);
        if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else {
          const d = tail(dr);
          const fnm = nth(0n, d);
          if (al_truthy(xaSbHasP(fnm, fnSigs))) {
            return xaAirErr(("air-lower: duplicate function " + fnm));
          } else {
            const nsigs = xaSbPut(fnm, [xaListLen(nth(1n, d)), nth(2n, d), nth(3n, d), nth(7n, d)], fnSigs);
            return xaAirLScanTopLoop(rem, nsigs, cons(d, defsRev), topsRev, topFnName);
          }
        }
      } else if (al_equal(hn, "extern-c")) {
        const d = xaFfiParseExtern(f);
        const anm = xaFfiExtAlienName(d);
        const csym = xaFfiExtCSym(d);
        const ps = xaFfiExtParams(d);
        const rty = xaFfiExtRet(d);
        if (al_truthy(xaSbHasP(anm, fnSigs))) {
          return xaAirErr(("air-lower: duplicate function " + anm));
        } else {
          const nsigs = xaSbPut(anm, [xaFfiListLen(ps), 1n, 512n, null, null, null, sym("extern-c"), csym, ps, rty], fnSigs);
          return xaAirLScanTopLoop(rem, nsigs, defsRev, topsRev, topFnName);
        }
      } else if ((al_equal(hn, "export") ||
        al_equal(hn, "export-c") ||
        al_equal(hn, "module") ||
        al_equal(hn, "import") ||
        al_equal(hn, "declare"))) {
        return xaAirLScanTopLoop(rem, fnSigs, defsRev, topsRev, topFnName);
      } else {
        return xaAirLScanTopLoop(rem, fnSigs, defsRev, cons(f, topsRev), topFnName);
      }
    } else {
      return xaAirLScanTopLoop(rem, fnSigs, defsRev, cons(f, topsRev), topFnName);
    }
  }
}

/** Verify that every `->>` pipeline step is a callable symbol or proper list and not a special form. */
export function xaAirLValidateThreadSteps(steps: unknown): unknown {
  if ((steps === null)) {
    return xaAirOk(true);
  } else {
    const s = head(steps);
    if ((symbolp(s) && (!(s === null)) && (!(al_eq(s, true))))) {
      if (al_truthy(xaAirLSpecialFormP(symbolToString(s)))) {
        return xaAirErr(("air-lower: special form not allowed as ->> step: " + symbolToString(s)));
      } else {
        return xaAirLValidateThreadSteps(tail(steps));
      }
    } else if ((pairp(s) && al_truthy(xaAirProperListP(s)))) {
      if ((symbolp(head(s)) && al_truthy(xaAirLSpecialFormP(symbolToString(head(s)))))) {
        return xaAirErr(("air-lower: special form not allowed as ->> step: " + symbolToString(head(s))));
      } else {
        return xaAirLValidateThreadSteps(tail(steps));
      }
    } else {
      return xaAirErr("air-lower: invalid ->> step");
    }
  }
}

/** Lower a `quote` datum into an `h.const` immediate or interned module data reference. */
export function xaAirLQuoteEval(qval: unknown, st: unknown): unknown {
  if ((qval === null)) {
    return xaAirLEmitNil(st);
  } else if (al_eq(qval, true)) {
    return xaAirLEmitT(st);
  } else if (numberp(qval)) {
    return xaAirLEmitInt(qval, st);
  } else if (f64p(qval)) {
    return xaAirLEmitF64(qval, st);
  } else if (stringp(qval)) {
    return xaAirLEmitStrConst(qval, st);
  } else if (symbolp(qval)) {
    return xaAirLEmitSym(symbolToString(qval), st);
  } else if (vecp(qval)) {
    return xaAirLEmitVecDataSrc(qval, qval, st);
  } else if (pairp(qval)) {
    if ((al_truthy(xaAirProperListP(qval)) &&
      symbolp(head(qval)) &&
      al_truthy(xaAirLSymEq(head(qval), "__xa_vec_lit")))) {
      return xaAirLEmitVecDataSrc(qval, xaAirListToVec(tail(qval)), st);
    } else {
      return xaAirLEmitPairDataSrc(qval, qval, st);
    }
  } else {
    return xaAirLEmitNil(st);
  }
}

/**
 * Builtins the lowerer expands inline rather than via a runtime `rt_clo_*` symbol. `fixnump` is the whole list:
 * direct calls lower to one `h.is fix` tag test on x86-64 and AArch64, and value-position references synthesize
 * a zero-capture pure lambda `(lambda (__xa_fp_x) (__xa_b_fixnump __xa_fp_x))` so `(map fixnump xs)` and
 * Phase 19 builtin parity work without adding a runtime template entry.
 */
export function xaAirLInlineOnlyBuiltinP(bnm: unknown): unknown {
  return al_equal(bnm, "fixnump");
}

/**
 * Map a single-argument type predicate builtin (e.g. `pairp`, `f64p`) to its AIR `h.is` kind name. `fixnump`
 * and the compiler-synthesized `__xa_fixp` (user code cannot name `__xa_` operators) share the one-op `fix`
 * tag test, so `fixnump` needs no runtime routine and no x86-64 template entry of its own.
 */
export function xaAirLPredKind(hn: unknown): unknown {
  if (al_equal(hn, "pairp")) {
    return "pair";
  } else if (al_equal(hn, "stringp")) {
    return "string";
  } else if (al_equal(hn, "symbolp")) {
    return "symbol";
  } else if (al_equal(hn, "vecp")) {
    return "vec";
  } else if (al_equal(hn, "f64p")) {
    return "f64";
  } else if (al_equal(hn, "mapp")) {
    return "map";
  } else if (al_equal(hn, "pidp")) {
    return "pid";
  } else if (al_equal(hn, "slicep")) {
    return "slice";
  } else if (al_equal(hn, "strbufp")) {
    return "strbuf";
  } else if (al_equal(hn, "functionp")) {
    return "closure";
  } else if (al_equal(hn, "i64-vecp")) {
    return "i64-vec";
  } else if (al_equal(hn, "f64-vecp")) {
    return "f64-vec";
  } else if (al_equal(hn, "f32-vecp")) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vecp")) {
    return "i32-vec";
  } else if (al_equal(hn, "u8-vecp")) {
    return "u8-vec";
  } else if (al_equal(hn, "futurep")) {
    return "future";
  } else if ((al_equal(hn, "fixnump") || al_equal(hn, "__xa_fixp"))) {
    return "fix";
  } else {
    return null;
  }
}

/** Map a binary comparison builtin (generic, fixnum, `eq`, `equal`) to its AIR-H `b1`-producing opcode. */
export function xaAirLCmpOp(hn: string): unknown {
  if (al_equal(hn, "<")) {
    return "h.lt";
  } else if (al_equal(hn, "<=")) {
    return "h.le";
  } else if (al_equal(hn, ">")) {
    return "h.gt";
  } else if ((al_equal(hn, ">=") || al_equal(hn, "__xa_contract_nonnegative"))) {
    return "h.ge";
  } else if (al_equal(hn, "=")) {
    return "h.num.eq";
  } else if (al_equal(hn, "fx<")) {
    return "h.fx.lt";
  } else if (al_equal(hn, "fx<=")) {
    return "h.fx.le";
  } else if (al_equal(hn, "fx>")) {
    return "h.fx.gt";
  } else if (al_equal(hn, "fx>=")) {
    return "h.fx.ge";
  } else if (al_equal(hn, "fx=")) {
    return "h.fx.eq";
  } else if (al_equal(hn, "eq")) {
    return "h.eq";
  } else if (al_equal(hn, "equal")) {
    return "h.equal";
  } else {
    return null;
  }
}

/** Map a unary structural builtin (`car`, `cdr`, `vec-len`, `string-length`) to its AIR-H opcode. */
export function xaAirLUnaryHOp(hn: string): unknown {
  if (al_equal(hn, "car")) {
    return "h.car";
  } else if (al_equal(hn, "cdr")) {
    return "h.cdr";
  } else if (al_equal(hn, "vec-len")) {
    return "h.vec.len";
  } else if (al_equal(hn, "string-length")) {
    return "h.str.len";
  } else {
    return null;
  }
}

/** Expand 2-deep cons accessors (`cadr`, `cddr`, `caar`, `cdar`) into ordered pairs of `h.car`/`h.cdr` opcodes. */
export function xaAirLCompoundPairOps(hn: string): unknown {
  if (al_equal(hn, "cadr")) {
    return cons("h.cdr", "h.car");
  } else if (al_equal(hn, "cddr")) {
    return cons("h.cdr", "h.cdr");
  } else if (al_equal(hn, "caar")) {
    return cons("h.car", "h.car");
  } else if (al_equal(hn, "cdar")) {
    return cons("h.car", "h.cdr");
  } else {
    return null;
  }
}

/** Map a binary fixnum, pair, vector, string-byte, or map builtin to its AIR-H opcode. */
export function xaAirLBinaryHOp(hn: string): unknown {
  if (al_equal(hn, "fx+")) {
    return "h.fx.add";
  } else if (al_equal(hn, "fx*")) {
    return "h.fx.mul";
  } else if (al_equal(hn, "fx/")) {
    return "h.fx.div";
  } else if (al_equal(hn, "fxmod")) {
    return "h.fx.mod";
  } else if (al_equal(hn, "fxand")) {
    return "h.fx.and";
  } else if (al_equal(hn, "fxor")) {
    return "h.fx.or";
  } else if (al_equal(hn, "fxxor")) {
    return "h.fx.xor";
  } else if (al_equal(hn, "fxshl")) {
    return "h.fx.shl";
  } else if (al_equal(hn, "fxshr")) {
    return "h.fx.shr";
  } else if (al_equal(hn, "cons")) {
    return "h.cons";
  } else if (al_equal(hn, "mod")) {
    return "h.mod";
  } else if (al_equal(hn, "vec-ref")) {
    return "h.vec.ref";
  } else if ((al_equal(hn, "char-code-at") || al_equal(hn, "byte"))) {
    return "h.str.byte";
  } else if ((al_equal(hn, "get") || al_equal(hn, "map-get"))) {
    return "h.map.get";
  } else {
    return null;
  }
}

/** Map a ternary container update builtin (`vec-set`, `map-put`) to its AIR-H opcode. */
export function xaAirLTernaryHOp(hn: unknown): unknown {
  if (al_equal(hn, "vec-set")) {
    return "h.vec.set";
  } else if (al_equal(hn, "map-put")) {
    return "h.map.put";
  } else {
    return null;
  }
}

/** Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `< 109` (`_`..`l`), else nil. */
export function xaAirLRtBuiltinLo(hn: unknown): unknown {
  if (al_equal(hn, "len")) {
    return [1n, 1n, "rt_b_len", null];
  } else if (al_equal(hn, "length")) {
    return [1n, 1n, "rt_b_length", null];
  } else if (al_equal(hn, "at")) {
    return [2n, 2n, "rt_b_at", null];
  } else if (al_equal(hn, "elt")) {
    return [2n, 2n, "rt_b_elt", null];
  } else if (al_equal(hn, "append")) {
    return [0n, -1n, "rt_b_append", null];
  } else if (al_equal(hn, "assoc")) {
    return [2n, 2n, "rt_b_assoc", null];
  } else if (al_equal(hn, "del")) {
    return [2n, 2n, "rt_b_map_del", null];
  } else if (al_equal(hn, "has")) {
    return [2n, 2n, "rt_b_map_has", null];
  } else if (al_equal(hn, "apply")) {
    return [2n, -1n, "rt_b_apply", "dyn"];
  } else if (al_equal(hn, "funcall")) {
    return [1n, -1n, "rt_b_funcall", "dyn"];
  } else if (al_equal(hn, "char-code")) {
    return [1n, 1n, "rt_b_char_code", null];
  } else if (al_equal(hn, "int")) {
    return [1n, 1n, "rt_b_int", null];
  } else if (al_equal(hn, "f64")) {
    return [1n, 1n, "rt_b_f64", null];
  } else if (al_equal(hn, "f64->int")) {
    return [1n, 1n, "rt_b_f64_to_int", null];
  } else if (al_equal(hn, "f64->str")) {
    return [1n, 1n, "rt_b_f64_to_str", null];
  } else if (al_equal(hn, "f64+")) {
    return [2n, 2n, "rt_b_f64_add", null];
  } else if (al_equal(hn, "f64-")) {
    return [2n, 2n, "rt_b_f64_sub", null];
  } else if (al_equal(hn, "f64*")) {
    return [2n, 2n, "rt_b_f64_mul", null];
  } else if (al_equal(hn, "f64/")) {
    return [2n, 2n, "rt_b_f64_div", null];
  } else if (al_equal(hn, "f64sqrt")) {
    return [1n, 1n, "rt_b_f64_sqrt", null];
  } else if (al_equal(hn, "f64<")) {
    return [2n, 2n, "rt_b_f64_lt", null];
  } else if (al_equal(hn, "f64>")) {
    return [2n, 2n, "rt_b_f64_gt", null];
  } else if (al_equal(hn, "f64=")) {
    return [2n, 2n, "rt_b_f64_eq", null];
  } else if (al_equal(hn, "format-sexp")) {
    return [1n, 1n, "rt_b_format_sexp", null];
  } else if (al_equal(hn, "ffi-ptr-add")) {
    return [2n, 2n, "rt_ffi_ptr_add", "ffi"];
  } else if (al_equal(hn, "ffi-read-bytes")) {
    return [2n, 2n, "rt_ffi_read_bytes", "ffi"];
  } else if (al_equal(hn, "ffi-write-bytes")) {
    return [3n, 3n, "rt_ffi_write_bytes", "ffi"];
  } else if (al_equal(hn, "ffi-read-str")) {
    return [2n, 2n, "rt_ffi_read_str", "ffi"];
  } else if (al_equal(hn, "ffi-read-cstr")) {
    return [2n, 2n, "rt_ffi_read_cstr", "ffi"];
  } else if (al_equal(hn, "ffi-read-i64")) {
    return [2n, 2n, "rt_ffi_read_i64", "ffi"];
  } else if (al_equal(hn, "ffi-write-i64")) {
    return [3n, 3n, "rt_ffi_write_i64", "ffi"];
  } else if (al_equal(hn, "ffi-read-f64")) {
    return [2n, 2n, "rt_ffi_read_f64", "ffi"];
  } else if (al_equal(hn, "ffi-write-f64")) {
    return [3n, 3n, "rt_ffi_write_f64", "ffi"];
  } else if (al_equal(hn, "ffi-alloc-buf")) {
    return [1n, 1n, "rt_ffi_alloc_buf", "ffi"];
  } else if (al_equal(hn, "ffi-free-buf")) {
    return [2n, 2n, "rt_ffi_free_buf", "ffi"];
  } else if (al_equal(hn, "ffi-read-u8")) {
    return [2n, 2n, "rt_ffi_read_u8", "ffi"];
  } else if (al_equal(hn, "ffi-write-u8")) {
    return [3n, 3n, "rt_ffi_write_u8", "ffi"];
  } else if (al_equal(hn, "ffi-memcpy")) {
    return [3n, 3n, "rt_ffi_memcpy", "ffi"];
  } else if (al_equal(hn, "ffi-memset")) {
    return [3n, 3n, "rt_ffi_memset", "ffi"];
  } else if (al_equal(hn, "ffi-find-json-special")) {
    return [3n, 3n, "rt_ffi_find_json_special", "ffi"];
  } else if (al_equal(hn, "ffi-skip-json-ws")) {
    return [3n, 3n, "rt_ffi_skip_json_ws", "ffi"];
  } else if (al_equal(hn, "ffi-span-eq")) {
    return [3n, 3n, "rt_ffi_span_eq", "ffi"];
  } else if (al_equal(hn, "ffi-copy-at")) {
    return [5n, 5n, "rt_ffi_copy_at", "ffi"];
  } else if (al_equal(hn, "ffi-scan-copy-json-str")) {
    return [6n, 6n, "rt_ffi_scan_copy_json_str", "ffi"];
  } else if (al_equal(hn, "ffi-parse-i64-to")) {
    return [5n, 5n, "rt_ffi_parse_i64_to", "ffi"];
  } else if (al_equal(hn, "ffi-parse-f64-to")) {
    return [5n, 5n, "rt_ffi_parse_f64_to", "ffi"];
  } else if (al_equal(hn, "ffi-read-f64-vec")) {
    return [2n, 2n, "rt_ffi_read_f64_vec", "ffi"];
  } else if (al_equal(hn, "ffi-read-f64-vec-into!")) {
    return [3n, 3n, "rt_ffi_read_f64_vec_into", "ffi"];
  } else if (al_equal(hn, "ffi-write-f64-vec")) {
    return [3n, 3n, "rt_ffi_write_f64_vec", "ffi"];
  } else if (al_equal(hn, "ffi-read-i64-vec")) {
    return [2n, 2n, "rt_ffi_read_i64_vec", "ffi"];
  } else if (al_equal(hn, "ffi-write-i64-vec")) {
    return [3n, 3n, "rt_ffi_write_i64_vec", "ffi"];
  } else if (al_equal(hn, "ffi-f64-dot-ptr")) {
    return [3n, 3n, "rt_ffi_f64_dot_ptr", "ffi"];
  } else if (al_equal(hn, "ffi-f64-dot-norm-ptr")) {
    return [3n, 3n, "rt_ffi_f64_dot_norm_ptr", "ffi"];
  } else if (al_equal(hn, "cli-args")) {
    return [0n, 0n, "rt_b_cli_args", "io"];
  } else if (al_equal(hn, "append-file")) {
    return [2n, 2n, "rt_b_append_file", "fs-rw"];
  } else if (al_equal(hn, "fd-open")) {
    return [3n, 3n, "rt_b_fd_open", "fs-rw"];
  } else if (al_equal(hn, "fd-close")) {
    return [1n, 1n, "rt_b_fd_close", "fs-rw"];
  } else if (al_equal(hn, "fd-size")) {
    return [1n, 1n, "rt_b_fd_size", "fs-ro"];
  } else if (al_equal(hn, "fd-pread")) {
    return [3n, 3n, "rt_b_fd_pread", "fs-ro"];
  } else if (al_equal(hn, "fd-pwrite")) {
    return [3n, 3n, "rt_b_fd_pwrite", "fs-rw"];
  } else if (al_equal(hn, "fd-write-append")) {
    return [2n, 2n, "rt_b_fd_write_append", "fs-rw"];
  } else if (al_equal(hn, "fd-pread-u8")) {
    return [3n, 3n, "rt_b_fd_pread_u8", "fs-ro"];
  } else if (al_equal(hn, "fd-pwrite-u8")) {
    return [5n, 5n, "rt_b_fd_pwrite_u8", "fs-rw"];
  } else if (al_equal(hn, "fd-fdatasync")) {
    return [1n, 1n, "rt_b_fd_fdatasync", "fs-rw"];
  } else if (al_equal(hn, "fd-ftruncate")) {
    return [2n, 2n, "rt_b_fd_ftruncate", "fs-rw"];
  } else if (al_equal(hn, "fd-fsync-dir")) {
    return [1n, 1n, "rt_b_fd_fsync_dir", "fs-rw"];
  } else if (al_equal(hn, "fd-flock")) {
    return [2n, 2n, "rt_b_fd_flock", "fs-rw"];
  } else if (al_equal(hn, "fd-mmap-ro")) {
    return [3n, 3n, "rt_b_fd_mmap_ro", "fs-ro"];
  } else if (al_equal(hn, "fd-munmap")) {
    return [1n, 1n, "rt_b_fd_munmap", "fs-ro"];
  } else if (al_equal(hn, "fd-mmap-len")) {
    return [1n, 1n, "rt_b_fd_mmap_len", "fs-ro"];
  } else if (al_equal(hn, "fd-mmap-read-u8")) {
    return [3n, 3n, "rt_b_fd_mmap_read_u8", "fs-ro"];
  } else if (al_equal(hn, "fd-mmap-read-i64")) {
    return [2n, 2n, "rt_b_fd_mmap_read_i64", "fs-ro"];
  } else if (al_equal(hn, "fd-mmap-read-i64-vec")) {
    return [3n, 3n, "rt_b_fd_mmap_read_i64_vec", "fs-ro"];
  } else if (al_equal(hn, "fd-mmap-read-f64-vec")) {
    return [3n, 3n, "rt_b_fd_mmap_read_f64_vec", "fs-ro"];
  } else if (al_equal(hn, "__xa_b_f64")) {
    return [1n, 1n, "rt_b_f64", null];
  } else if (al_equal(hn, "__xa_slice_chk")) {
    return [3n, 3n, "rt_slice_chk", null];
  } else if (al_equal(hn, "__xa_str_range_to_str")) {
    return [3n, 3n, "rt_str_range_to_str", null];
  } else if (al_equal(hn, "__xa_str_range_to_sym")) {
    return [3n, 3n, "rt_str_range_to_sym", null];
  } else if (al_equal(hn, "__xa_map_get_str_range")) {
    return [4n, 4n, "rt_map_get_str_range", null];
  } else if (al_equal(hn, "__xa_str_range_eq")) {
    return [4n, 4n, "rt_str_range_eq", null];
  } else {
    return null;
  }
}

/** Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte in `109..114` (`m`..`r`), else nil. */
export function xaAirLRtBuiltinMid(hn: unknown): unknown {
  if (al_equal(hn, "nth")) {
    return [2n, 2n, "rt_b_nth", null];
  } else if (al_equal(hn, "put")) {
    return [3n, 3n, "rt_b_put", null];
  } else if (al_equal(hn, "reverse")) {
    return [1n, 1n, "rt_b_reverse", null];
  } else if (al_equal(hn, "member")) {
    return [2n, 2n, "rt_b_member", null];
  } else if (al_equal(hn, "make-map")) {
    return [0n, 0n, "rt_b_make_map", null];
  } else if (al_equal(hn, "map-has")) {
    return [2n, 2n, "rt_b_map_has", null];
  } else if (al_equal(hn, "map-del")) {
    return [2n, 2n, "rt_b_map_del", null];
  } else if (al_equal(hn, "map-len")) {
    return [1n, 1n, "rt_b_map_len", null];
  } else if (al_equal(hn, "map-keys")) {
    return [1n, 1n, "rt_b_map_keys", null];
  } else if (al_equal(hn, "map-from-pairs")) {
    return [1n, 1n, "rt_b_map_from_pairs", null];
  } else if (al_equal(hn, "map-merge")) {
    return [2n, 2n, "rt_b_map_merge", null];
  } else if (al_equal(hn, "number-to-string")) {
    return [1n, 1n, "rt_b_number_to_string", null];
  } else if (al_equal(hn, "numberp")) {
    return [1n, 1n, "rt_b_numberp", null];
  } else if (al_equal(hn, "parse-lisp")) {
    return [1n, 1n, "rt_b_parse_lisp", null];
  } else if (al_equal(hn, "print")) {
    return [0n, -1n, "rt_b_print", "io"];
  } else if (al_equal(hn, "print-err")) {
    return [0n, -1n, "rt_b_print_err", "io"];
  } else if (al_equal(hn, "read-line")) {
    return [0n, 0n, "rt_b_read_line", "io"];
  } else if (al_equal(hn, "proc-spawn")) {
    return [1n, 1n, "rt_b_proc_spawn", "exec"];
  } else if (al_equal(hn, "proc-write")) {
    return [2n, 2n, "rt_b_proc_write", "exec"];
  } else if (al_equal(hn, "proc-read-line")) {
    return [1n, 1n, "rt_b_proc_read_line", "exec"];
  } else if (al_equal(hn, "proc-wait")) {
    return [1n, 1n, "rt_b_proc_wait", "exec"];
  } else if (al_equal(hn, "read-file")) {
    return [1n, 1n, "rt_b_read_file", "fs-ro"];
  } else {
    return null;
  }
}

/** Returns `(list min-args max-args rt-name cap-or-nil)` for builtins with first byte `>= 115` (`s`..`z`), else nil. */
export function xaAirLRtBuiltinHi(hn: unknown): unknown {
  if (al_equal(hn, "str")) {
    return [1n, 1n, "rt_b_str", null];
  } else if (al_equal(hn, "sym")) {
    return [1n, 1n, "rt_b_sym", null];
  } else if ((al_equal(hn, "sub") || al_equal(hn, "substring"))) {
    return [3n, 3n, "rt_b_substring", null];
  } else if (al_equal(hn, "symbol-to-string")) {
    return [1n, 1n, "rt_b_symbol_to_string", null];
  } else if (al_equal(hn, "string-downcase")) {
    return [1n, 1n, "rt_b_string_downcase", null];
  } else if (al_equal(hn, "string-to-symbol")) {
    return [1n, 1n, "rt_b_string_to_symbol", null];
  } else if (al_equal(hn, "string-to-number")) {
    return [1n, 1n, "rt_b_string_to_number", null];
  } else if (al_equal(hn, "string-ref")) {
    return [2n, 2n, "rt_b_string_ref", null];
  } else if (al_equal(hn, "string-find")) {
    return [3n, 3n, "rt_b_string_find", null];
  } else if (al_equal(hn, "string-eq-at")) {
    return [3n, 3n, "rt_b_string_eq_at", null];
  } else if (al_equal(hn, "string-join")) {
    return [2n, 2n, "rt_b_string_join", null];
  } else if (al_equal(hn, "sha256")) {
    return [1n, 1n, "rt_b_sha256", null];
  } else if (al_equal(hn, "sys-argv")) {
    return [0n, 0n, "rt_b_sys_argv", "io"];
  } else if (al_equal(hn, "sys-time-ns")) {
    return [0n, 0n, "rt_b_sys_time_ns", "io"];
  } else if (al_equal(hn, "sys-random-bytes")) {
    return [1n, 1n, "rt_b_sys_random_bytes", "fs-ro"];
  } else if (al_equal(hn, "sys-fd-read-ptr")) {
    return [3n, 3n, "rt_b_sys_fd_read_ptr", "io+ffi"];
  } else if (al_equal(hn, "sys-fd-read-exact-ptr")) {
    return [3n, 3n, "rt_b_sys_fd_read_exact_ptr", "io+ffi"];
  } else if (al_equal(hn, "sys-fd-write-ptr")) {
    return [3n, 3n, "rt_b_sys_fd_write_ptr", "io+ffi"];
  } else if (al_equal(hn, "sys-fd-read-bytes")) {
    return [2n, 2n, "rt_b_sys_fd_read_bytes", "io+fs-ro"];
  } else if (al_equal(hn, "sys-fd-write-bytes")) {
    return [4n, 4n, "rt_b_sys_fd_write_bytes", "io+fs-rw"];
  } else if (al_equal(hn, "write-file")) {
    return [2n, 2n, "rt_b_write_file", "fs-rw"];
  } else if (al_equal(hn, "write-stdout")) {
    return [1n, 1n, "rt_b_write_stdout", "io"];
  } else if (al_equal(hn, "xa-try")) {
    return [1n, 1n, "rt_b_xa_try", "try"];
  } else if (al_equal(hn, "uring-probe")) {
    return [0n, 0n, "rt_b_uring_probe", "fs-ro"];
  } else if (al_equal(hn, "uring-batch-pwrite-sync")) {
    return [4n, 4n, "rt_b_uring_batch_pwrite_sync", "fs-rw"];
  } else if (al_equal(hn, "uring-batch-pread-u8")) {
    return [3n, 3n, "rt_b_uring_batch_pread_u8", "fs-ro"];
  } else {
    return null;
  }
}

/** Returns `(list min-args max-args rt-name cap-or-nil)` or nil, dispatched by first character before general fallback. */
export function xaAirLRtBuiltin(hn: unknown): unknown {
  const c0 = ((stringp(hn) && (al_len(hn) > 0n)) ? al_at(hn, 0n) : 0n);
  const hit = ((c0 < 109n) ? xaAirLRtBuiltinLo(hn) : ((c0 < 115n) ? xaAirLRtBuiltinMid(hn) : xaAirLRtBuiltinHi(hn)));
  if ((!(hit === null))) {
    return hit;
  } else {
    const bi = xaBuiltinInfo(hn);
    if ((bi === null)) {
      return null;
    } else {
      const ar = nth(0n, bi);
      const rt = nth(1n, bi);
      const rng = xaBuiltinArityRange(hn, ar);
      const cap = xaOpRequiredCap(hn);
      return [head(rng), tail(rng), rt, cap];
    }
  }
}

/** Left-fold a variadic arithmetic operator over evaluated SSA operands using binary AIR-H instructions. */
export function xaAirLFoldBinopLoop(op: unknown, acc: unknown, vnames: unknown, st: unknown): unknown {
  if ((vnames === null)) {
    return cons(acc, st);
  } else {
    const r = xaAirLEmit1("v", "val", op, [[sym("var"), acc], [sym("var"), head(vnames)]], st);
    return xaAirLFoldBinopLoop(op, head(r), tail(vnames), tail(r));
  }
}

/**
 * Fold the third and later operands of a direct +, - or * call, tagging each step `(attr vfold t)` so its cold path
 * (rt_add2_fold / rt_sub2_fold / rt_mul2_fold) raises alien-eval's f64-fold diagnostic for a non-f64 operand.
 */
export function xaAirLFoldArithLoop(op: unknown, acc: unknown, vnames: unknown, st: unknown): unknown {
  if ((vnames === null)) {
    return cons(acc, st);
  } else {
    const r = xaAirLEmit1Attrs("v", "val", op, [[sym("var"), acc], [sym("var"), head(vnames)]], [["vfold", true]], st);
    return xaAirLFoldArithLoop(op, head(r), tail(vnames), tail(r));
  }
}

/**
 * Left-fold a direct 2+ operand +, - or *: the first binary step is a plain AIR-H op (so (+ 1.5 2) still raises
 * "Expected integer") and every later step continues the fold through xa-air-l-fold-arith-loop.
 */
export function xaAirLFoldArith(op: unknown, vnames: unknown, st: unknown): unknown {
  const r = xaAirLEmit1("v", "val", op, [[sym("var"), head(vnames)], [sym("var"), head(tail(vnames))]], st);
  return xaAirLFoldArithLoop(op, head(r), tail(tail(vnames)), tail(r));
}

/** Right-fold reversed evaluated element SSA values into a linked list via `h.cons` instructions. */
export function xaAirLBuildListLoop(revVs: unknown, tailV: unknown, st: unknown): unknown {
  if ((revVs === null)) {
    return cons(tailV, st);
  } else {
    const r = xaAirLEmit1("p", "val", "h.cons", [[sym("var"), head(revVs)], [sym("var"), tailV]], st);
    return xaAirLBuildListLoop(tail(revVs), head(r), tail(r));
  }
}

/** Sequentially insert evaluated key/value SSA pairs into a map via `h.map.put` instructions. */
export function xaAirLBuildMapLoop(vs: unknown, curM: unknown, st: unknown): unknown {
  if ((vs === null)) {
    return cons(curM, st);
  } else {
    const k = head(vs);
    const v = nth(1n, vs);
    const r = xaAirLEmit1("m", "val", "h.map.put", [[sym("var"), curM], [sym("var"), k], [sym("var"), v]], st);
    return xaAirLBuildMapLoop(tail(tail(vs)), head(r), tail(r));
  }
}

/** Validate parallel `let` bindings for syntactic well-formedness and duplicate variable names. */
export function xaAirLCheckLetBinds(bs: unknown, seen: unknown): unknown {
  if ((bs === null)) {
    return xaAirOk(true);
  } else {
    const bn = xaAirLLetBindName(head(bs));
    if ((bn === null)) {
      return xaAirErr("air-lower: malformed let binding");
    } else {
      const nm = head(bn);
      if (al_truthy(xaSbHasP(nm, seen))) {
        return xaAirErr(("air-lower: duplicate let binding " + nm));
      } else {
        return xaAirLCheckLetBinds(tail(bs), xaSbPut(nm, true, seen));
      }
    }
  }
}

/** Validate `mv-let`/`bind` target variable symbols, rejecting non-symbols and duplicates. */
export function xaAirLCheckMvVars(vars: unknown, seen: unknown): unknown {
  if ((vars === null)) {
    return xaAirOk(true);
  } else {
    const v = head(vars);
    if ((!symbolp(v))) {
      return xaAirErr("air-lower: mv-let/bind target must be symbol");
    } else {
      const nm = xaAirLVarSymStr(v);
      if ((nm === null)) {
        return xaAirErr("air-lower: invalid mv-let/bind variable");
      } else if (al_truthy(xaSbHasP(nm, seen))) {
        return xaAirErr(("air-lower: duplicate mv-let/bind variable " + nm));
      } else {
        return xaAirLCheckMvVars(tail(vars), xaSbPut(nm, true, seen));
      }
    }
  }
}

/** Resolve an environment entry to its current SSA variable name, dereferencing `(mut key)` slots via state. */
export function xaAirLLookupVar(vh: unknown, st: unknown): unknown {
  if ((pairp(vh) && al_eq(head(vh), sym("mut")))) {
    return xaSbGetVal(nth(1n, vh), xaAirLStMutvals(st));
  } else {
    return vh;
  }
}

/**
 * Bind a lexical variable in the environment, allocating a threaded `(mut key)` slot when the name is
 * mutated by `__xa_setq`.
 */
export function xaAirLBindLex(nm: unknown, ssaVar: unknown, env: unknown, st0: unknown): unknown {
  const st = ((xaAirLStFbip(st0) === null) ? st0 : xaAirLUniqBind(st0, nm, ssaVar));
  const sq = xaAirLStSetqnames(st);
  if (((sq === null) || (xaSbHasP(nm, sq) === null))) {
    return cons(xaSbPut(nm, ssaVar, env), st);
  } else {
    const mid = xaAirLStMutid(st);
    const mkey = (nm + ("@" + numberToString(mid)));
    const nenv = xaSbPut(nm, [sym("mut"), mkey], env);
    const st1 = xaAirLStSetMut(st, xaAppendFast(xaAirLStMutkeys(st), [mkey]), xaSbPut(mkey, ssaVar, xaAirLStMutvals(st)), al_wrap((mid + 1n)));
    return cons(nenv, st1);
  }
}

/** Commit all evaluated parallel `let` bindings into the lexical environment and mutable-variable state. */
export function xaAirLBindParallelEnvSt(pairs: unknown, env: unknown, st: unknown): unknown {
  if ((pairs === null)) {
    return cons(env, st);
  } else {
    const p = head(pairs);
    const br = xaAirLBindLex(head(p), tail(p), env, st);
    return xaAirLBindParallelEnvSt(tail(pairs), head(br), tail(br));
  }
}

/** Bind `mv-let`/`bind` target variables to produced SSA values, threading mutable slots for `setq`-assigned names. */
export function xaAirLBindMvEnvSt(vars: unknown, vnames: unknown, env: unknown, st: unknown): unknown {
  if ((vars === null)) {
    return cons(env, st);
  } else {
    const nm = xaAirLVarSymStr(head(vars));
    if ((nm === null)) {
      return xaAirLBindMvEnvSt(tail(vars), tail(vnames), env, st);
    } else {
      const br = xaAirLBindLex(nm, head(vnames), env, st);
      return xaAirLBindMvEnvSt(tail(vars), tail(vnames), head(br), tail(br));
    }
  }
}

/** Bind a list of `(name . ssa-var)` pairs directly into an immutable lexical environment. */
export function xaAirLBindParallelEnv(pairs: unknown, env: unknown): unknown {
  if ((pairs === null)) {
    return env;
  } else {
    const p = head(pairs);
    return xaAirLBindParallelEnv(tail(pairs), xaSbPut(head(p), tail(p), env));
  }
}

/** Bind target variable symbols to SSA value names directly into an immutable lexical environment. */
export function xaAirLBindMvEnv(vars: unknown, vnames: unknown, env: unknown): unknown {
  if ((vars === null)) {
    return env;
  } else {
    const nm = xaAirLVarSymStr(head(vars));
    if ((nm === null)) {
      return xaAirLBindMvEnv(tail(vars), tail(vnames), env);
    } else {
      return xaAirLBindMvEnv(tail(vars), tail(vnames), xaSbPut(nm, head(vnames), env));
    }
  }
}

/** Collect `(var <ssa>)` branch arguments for an ordered list of active mutable-variable keys. */
export function xaAirLMutBlkArgsKeys(mkeys: unknown, mvals: unknown, acc: unknown): unknown {
  if ((mkeys === null)) {
    return reverse(acc);
  } else {
    const mv = xaSbGetVal(head(mkeys), mvals);
    return xaAirLMutBlkArgsKeys(tail(mkeys), mvals, cons([sym("var"), ((mv === null) ? "" : mv)], acc));
  }
}

/** Collect implicit branch arguments for all currently active mutable variables in state. */
export function xaAirLMutBlkArgs(st: unknown): unknown {
  const mkeys = xaAirLStMutkeys(st);
  if ((mkeys === null)) {
    return null;
  } else {
    return xaAirLMutBlkArgsKeys(mkeys, xaAirLStMutvals(st), null);
  }
}

/** Rebind active mutable-variable keys to the fresh SSA block parameters of a newly opened block. */
export function xaAirLPutMutParams(mkeys: unknown, mpnames: unknown, mvals: unknown): unknown {
  if (((mkeys === null) || (mpnames === null))) {
    return mvals;
  } else {
    return xaAirLPutMutParams(tail(mkeys), tail(mpnames), xaSbPut(head(mkeys), head(mpnames), mvals));
  }
}

/** Open a basic block and append fresh SSA block parameters for all active mutable variables. */
export function xaAirLOpenBlkMut(bname: unknown, bparams: unknown, battrs: unknown, st: unknown): unknown {
  const mkeys = xaAirLStMutkeys(st);
  if ((mkeys === null)) {
    return xaAirLOpenBlk(bname, bparams, battrs, st);
  } else {
    const vr = xaAirLFreshValsLoop("mv_", xaListLen(mkeys), st, null);
    const mpnames = head(vr);
    const st1 = tail(vr);
    const mparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(mpnames, null), null);
    const nmvals = xaAirLPutMutParams(mkeys, mpnames, xaAirLStMutvals(st1));
    const st2 = xaAirLStSetMut(st1, mkeys, nmvals, xaAirLStMutid(st1));
    return xaAirLOpenBlk(bname, xaAppendFast(bparams, mparams), battrs, st2);
  }
}

/**
 * Build an unconditional `jump` terminator forwarding explicit arguments plus all active
 * mutable-variable SSA values.
 */
export function xaAirLJumpTerm(target: unknown, argVars: unknown, st: unknown): unknown {
  const vargs = xaAirLMapVars(argVars, null);
  const margs = xaAirLMutBlkArgs(st);
  return xaAirMkTerm(
    "jump",
    [[sym("blk-ref"), target, ((margs === null) ? vargs : xaAppendFast(vargs, margs))]],
    null,
    null
  );
}

/** Build a conditional `br` terminator forwarding all active mutable-variable SSA values along both branches. */
export function xaAirLBrTerm(cvar: unknown, tBlk: unknown, fBlk: unknown, st: unknown): unknown {
  const margs = xaAirLMutBlkArgs(st);
  return xaAirMkTerm(
    "br",
    [[sym("var"), cvar], [sym("blk-ref"), tBlk, margs], [sym("blk-ref"), fBlk, margs]],
    null,
    null
  );
}

/**
 * Emit an `h.refine` flow-sensitive type narrowing instruction at a branch target and rebind the refined variable
 * (the fixnum kind is the bare `fix` fact; every other predicate kind is a `(kind K)` fact).
 */
export function xaAirLApplyRefine(bname: unknown, refInfo: unknown, env: unknown, st: unknown): unknown {
  if (((!(refInfo === null)) && al_equal(bname, nth(0n, refInfo)))) {
    const sym_2 = nth(1n, refInfo);
    const origV = nth(2n, refInfo);
    const kind = nth(3n, refInfo);
    const rr = xaAirLEmit1((sym_2 + "_r"), "val", "h.refine", [[sym("var"), origV], [sym("imm-fact"), (al_equal(kind, "fix") ? "fix" : ["kind", kind])]], st);
    return cons(xaSbPut(sym_2, head(rr), env), tail(rr));
  } else {
    return cons(env, st);
  }
}

/**
 * Emit `h.check` runtime guards for each non-nil parameter guard slot on a self-tail-call edge so
 * recursive iterations enforce declared scalar parameter types identically to function entry. A descriptor
 * with no single AIR kind (the `int` union) re-enforces through the same member chain function entry uses.
 */
export function xaAirLApplyPguardsLoop(vnames: unknown, pguards: unknown, st: unknown, acc: unknown): unknown {
  if (((vnames === null) || (pguards === null))) {
    return cons(xaRevPrepend(acc, vnames), st);
  } else if ((head(pguards) === null)) {
    return xaAirLApplyPguardsLoop(tail(vnames), tail(pguards), st, cons(head(vnames), acc));
  } else if (stringp(xaAirLGkExpand(head(pguards)))) {
    const r = xaAirLEmit1("pg", "val", "h.check", [[sym("imm-kind"), xaAirLGkExpand(head(pguards))], [sym("var"), head(vnames)]], st);
    return xaAirLApplyPguardsLoop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc));
  } else {
    const r = xaAirLEmitOneRetguardNonopt(head(vnames), xaAirLGkExpand(head(pguards)), st);
    return xaAirLApplyPguardsLoop(tail(vnames), tail(pguards), tail(r), cons(head(r), acc));
  }
}

/** Build a plain conditional `br` terminator without mutable-variable block arguments for local guard checks. */
export function xaAirLEmitBrPlain(cvar: unknown, tBlk: unknown, fBlk: unknown): unknown {
  return xaAirMkTerm(
    "br",
    [[sym("var"), cvar], [sym("blk-ref"), tBlk, null], [sym("blk-ref"), fBlk, null]],
    null,
    null
  );
}

/**
 * Branch to `bok` iff `v` is a plain tag-5 boxed vector (subtag 104 only, rejecting raw structs 120/152), else `btr`.
 * The vec-family test goes through `h.is`, whose own header read is lowered in H->L (so no AIR-H kind window
 * applies), and the subtag read is taken through an `h.refine (kind vec)` justified by that test, keeping the
 * `-5` offset in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint fact such as `(kind pair)`.
 */
export function xaAirLEmitPlainVecGuardBr(v: unknown, bok: unknown, btr: unknown, st: unknown): unknown {
  const kr = xaAirLEmit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), v]], st);
  const bh = xaAirLFreshBlk("pvh_", tail(kr));
  const st1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(kr), head(bh), btr), tail(bh));
  const st2 = xaAirLOpenBlk(head(bh), null, null, st1);
  const vvr = xaAirLEmit1("pvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2);
  const hdr = xaAirLEmit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5n]], tail(vvr));
  const subr = xaAirLEmit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248n]], tail(hdr));
  const i104 = xaAirLEmit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
  return xaAirLCloseBlk(xaAirLEmitBrPlain(head(i104), bok, btr), tail(i104));
}

/** Mint a guard's success block, reusing the caller's block when a union member supplies one. */
export function xaAirLGuardOkBlk(pfx: unknown, bok0: unknown, st: unknown): unknown {
  if ((bok0 === null)) {
    return xaAirLFreshBlk(pfx, st);
  } else {
    return cons(bok0, st);
  }
}

/** Mint a guard's failure block: the caller's next-member block for a union member, else a private trap block. */
export function xaAirLGuardFailBlk(pfx: unknown, bfail: unknown, st: unknown): unknown {
  if ((bfail === null)) {
    return xaAirLFreshBlk(pfx, st);
  } else {
    return cons(bfail, st);
  }
}

/**
 * Close a guard emitted in trapping mode by raising `Type error` on the cold failure block and opening the
 * success block; a union member (non-nil `bfail`) leaves both blocks to the chain that owns them.
 */
export function xaAirLFinishGuardBlks(bok: unknown, btr: unknown, bfail: unknown, st: unknown): unknown {
  if ((bfail === null)) {
    const __th_1 = st;
    const __th_2 = xaAirLOpenBlk(btr, null, ["cold"], __th_1);
    const __th_3 = xaAirLCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "type"]], null, null), __th_2);
    return xaAirLOpenBlk(bok, null, null, __th_3);
  } else {
    return st;
  }
}

/**
 * Emit a runtime return guard validating a `(tuple ...)` plain boxed vector (subtag 104) of exact length `n`.
 * `bok0`/`bfail` are nil for a standalone guard (own success block, trap on failure) and name the chain's
 * blocks when this is one member of a `(or ...)` union guard.
 */
export function xaAirLEmitTupRetguard(v: unknown, n: unknown, bok0: unknown, bfail: unknown, st: unknown): unknown {
  const bl = xaAirLFreshBlk("tgl_", st);
  const okr = xaAirLGuardOkBlk("tgok_", bok0, tail(bl));
  const trr = xaAirLGuardFailBlk("tgtr_", bfail, tail(okr));
  const bok = head(okr);
  const btr = head(trr);
  if ((n === null)) {
    const __th_1 = xaAirLEmitPlainVecGuardBr(v, bok, btr, tail(trr));
    const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
    return cons(v, __th_2);
  } else {
    const st1 = xaAirLEmitPlainVecGuardBr(v, head(bl), btr, tail(trr));
    const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
    const vvr = xaAirLEmit1("tgv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2);
    const lnr = xaAirLEmit1("tgln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3n]], tail(vvr));
    const lck = xaAirLEmit1("tglk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), n]], tail(lnr));
    const __th_1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(lck), bok, btr), tail(lck));
    const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
    return cons(head(vvr), __th_2);
  }
}

/**
 * Emit a runtime return guard validating a Wave-T9B length-indexed typed vector (`f64-vec` .. `u8-vec`) of
 * exact length `n`: the AIR kind test, then the element count the header stores at +3. The count load runs on
 * the refined value, so its offset stays inside that kind's layout window for `xa-air-verify-mod`.
 * `bok0`/`bfail` are nil for a standalone guard and name the chain's blocks inside a `(or ...)` union guard.
 */
export function xaAirLEmitTvecRetguard(v: unknown, kind: unknown, n: unknown, bok0: unknown, bfail: unknown, st: unknown): unknown {
  const bl = xaAirLFreshBlk("tvl_", st);
  const okr = xaAirLGuardOkBlk("tvok_", bok0, tail(bl));
  const trr = xaAirLGuardFailBlk("tvtr_", bfail, tail(okr));
  const bok = head(okr);
  const btr = head(trr);
  const kr = xaAirLEmit1("tvk", "b1", "h.is", [[sym("imm-kind"), kind], [sym("var"), v]], tail(trr));
  const st1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(kr), head(bl), btr), tail(kr));
  const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
  const vvr = xaAirLEmit1("tvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kind]]], st2);
  const lnr = xaAirLEmit1("tvln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3n]], tail(vvr));
  const lck = xaAirLEmit1("tvlk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), n]], tail(lnr));
  const __th_1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(lck), bok, btr), tail(lck));
  const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
  return cons(head(vvr), __th_2);
}

/**
 * Emit a runtime guard validating an ADT value: a plain boxed vector whose slot-0 fixnum tag lies in
 * `[base, base + nvars)`. Returns the `vec`-refined value so field reads inside the guarded region stay in bounds.
 */
export function xaAirLEmitAdtRetguard(v: unknown, base: unknown, nvars: unknown, bok0: unknown, bfail: unknown, st: unknown): unknown {
  const bl = xaAirLFreshBlk("agl_", st);
  const bt = xaAirLFreshBlk("agt_", tail(bl));
  const blo = xaAirLFreshBlk("aglo_", tail(bt));
  const bhi = xaAirLFreshBlk("aghi_", tail(blo));
  const okr = xaAirLGuardOkBlk("agok_", bok0, tail(bhi));
  const trr = xaAirLGuardFailBlk("agtr_", bfail, tail(okr));
  const bok = head(okr);
  const btr = head(trr);
  const st1 = xaAirLEmitPlainVecGuardBr(v, head(bl), btr, tail(trr));
  const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
  const vvr = xaAirLEmit1("agv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2);
  const lnr = xaAirLEmit1("agln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), 3n]], tail(vvr));
  const lck = xaAirLEmit1("aglk", "b1", "l.ge", [[sym("var"), head(lnr)], [sym("imm-i"), 1n]], tail(lnr));
  const st3 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(lck), head(bt), btr), tail(lck));
  const st4 = xaAirLOpenBlk(head(bt), null, null, st3);
  const t0r = xaAirLEmit1("agtg", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(vvr)], [sym("imm-i"), 11n]], st4);
  const fkr = xaAirLEmit1("agfk", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(t0r)]], tail(t0r));
  const st5 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(fkr), head(blo), btr), tail(fkr));
  const st6 = xaAirLOpenBlk(head(blo), null, null, st5);
  const tfr = xaAirLEmit1("agtf", "val", "h.refine", [[sym("var"), head(t0r)], [sym("imm-fact"), "fix"]], st6);
  const cbr = xaAirLEmitInt(base, tail(tfr));
  const g1r = xaAirLEmit1("agg1", "b1", "h.fx.ge", [[sym("var"), head(tfr)], [sym("var"), head(cbr)]], tail(cbr));
  const st7 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(g1r), head(bhi), btr), tail(g1r));
  const st8 = xaAirLOpenBlk(head(bhi), null, null, st7);
  const cer = xaAirLEmitInt(al_wrap((base + nvars)), st8);
  const g2r = xaAirLEmit1("agg2", "b1", "h.fx.lt", [[sym("var"), head(tfr)], [sym("var"), head(cer)]], tail(cer));
  const __th_1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(g2r), bok, btr), tail(g2r));
  const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
  return cons(head(vvr), __th_2);
}

/**
 * Emit a runtime guard validating a boxed (`struct`) or raw (`raw-f64-struct` / `raw-i64-struct`) struct value:
 * its kind, its exact field count, and its slot-0 tag symbol. The field reads go through an `h.refine` justified
 * by the kind test just branched on, so the header and slot offsets stay in bounds for `xa-air-verify-mod` even
 * when `v` still carries a disjoint fact such as `(kind pair)` (a union member sees exactly that).
 */
export function xaAirLEmitStructRetguard(v: unknown, gk: unknown, bok0: unknown, bfail: unknown, st: unknown): unknown {
  const isBoxed = al_eq(head(gk), sym("struct"));
  const kstr = (al_eq(head(gk), sym("raw-f64-struct")) ? "raw-f64-struct" : (al_eq(head(gk), sym("raw-i64-struct")) ? "raw-i64-struct" : "vec"));
  const nf = nth(1n, gk);
  const tsymStr = nth(2n, gk);
  const bl = xaAirLFreshBlk("sgl_", st);
  const bt = xaAirLFreshBlk("sgt_", tail(bl));
  const okr = xaAirLGuardOkBlk("sgok_", bok0, tail(bt));
  const trr = xaAirLGuardFailBlk("sgtr_", bfail, tail(okr));
  const bok = head(okr);
  const btr = head(trr);
  const st1 = (
    al_truthy(isBoxed)
      ? xaAirLEmitPlainVecGuardBr(v, head(bl), btr, tail(trr))
      : (() => {
        const kr = xaAirLEmit1("sgk", "b1", "h.is", [[sym("imm-kind"), kstr], [sym("var"), v]], tail(trr));
        return xaAirLCloseBlk(xaAirLEmitBrPlain(head(kr), head(bl), btr), tail(kr));
      })()
  );
  const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
  const vvr = xaAirLEmit1("sgv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kstr]]], st2);
  const sv = head(vvr);
  const rawP = al_bool((!(al_eq(head(gk), sym("struct")))));
  const lck = (
    al_truthy(rawP)
      ? (() => {
        const hdr = xaAirLEmit1("sghd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5n]], tail(vvr));
        const szr = xaAirLEmit1("sgsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8n]], tail(hdr));
        return xaAirLEmit1("sglk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8n * al_wrap((nf + 2n))))]], tail(szr));
      })()
      : (() => {
        const lnr = xaAirLEmit1("sgln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), 3n]], tail(vvr));
        return xaAirLEmit1("sglk", "b1", "l.eq", [[sym("var"), head(lnr)], [sym("imm-i"), al_wrap((nf + 1n))]], tail(lnr));
      })()
  );
  const st3 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(lck), head(bt), btr), tail(lck));
  const st4 = xaAirLOpenBlk(head(bt), null, null, st3);
  const t0r = xaAirLEmit1("sgt0", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), (al_truthy(rawP) ? 3n : 11n)]], st4);
  const tgr = xaAirLQuoteEval(stringToSymbol(tsymStr), tail(t0r));
  const tck = xaAirLEmit1("sgtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr));
  const __th_1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(tck), bok, btr), tail(tck));
  const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
  return cons(sv, __th_2);
}

/**
 * Emit one non-optional return-type guard (scalar `h.check`, boxed/raw struct, ADT, `pvec`, `tup`, or `(or ...)`
 * union) on `v`; a nested `(opt ...)` descriptor goes back through the nullable wrapper.
 */
export function xaAirLEmitOneRetguardNonopt(v: unknown, gk0: unknown, st: unknown): unknown {
  const gk = xaAirLGkExpand(gk0);
  if (stringp(gk)) {
    return xaAirLEmit1("rg", "val", "h.check", [[sym("imm-kind"), gk], [sym("var"), v]], st);
  } else if (al_truthy(xaAirLGkOrP(gk))) {
    return xaAirLEmitOrRetguard(v, tail(gk), st);
  } else if ((pairp(gk) && al_eq(head(gk), sym("opt")))) {
    return xaAirLEmitOneRetguard(v, gk, st);
  } else if ((pairp(gk) && al_eq(head(gk), sym("adt")))) {
    return xaAirLEmitAdtRetguard(v, nth(1n, gk), nth(2n, gk), null, null, st);
  } else if ((pairp(gk) &&
    (al_eq(head(gk), sym("struct")) ||
      al_eq(head(gk), sym("raw-f64-struct")) ||
      al_eq(head(gk), sym("raw-i64-struct"))))) {
    return xaAirLEmitStructRetguard(v, gk, null, null, st);
  } else if ((pairp(gk) && al_eq(head(gk), sym("pvec")))) {
    return xaAirLEmitPvecRetguard(v, null, null, st);
  } else if ((pairp(gk) && al_eq(head(gk), sym("tup")))) {
    return xaAirLEmitTupRetguard(v, nth(1n, gk), null, null, st);
  } else if (al_truthy(xaAirLGkTvecP(gk))) {
    return xaAirLEmitTvecRetguard(v, nth(1n, gk), nth(2n, gk), null, null, st);
  } else {
    return cons(v, st);
  }
}

/** True for a union guard descriptor `(cons 'or members)`: the value must satisfy at least one member. */
export function xaAirLGkOrP(gk: unknown): unknown {
  return (pairp(gk) && al_eq(head(gk), sym("or")));
}

/**
 * True for the `int` guard descriptor (spelled `int` or `integer` in source): the Alien integer type, whose
 * values are the 61-bit tagged fixnums and the heap BigInts alike, never an `f64`. It is kept as a descriptor
 * string rather than an AIR kind because no single header kind covers both representations, so the closed-world
 * analysis can still reason about it while `xa-air-l-gk-expand` turns it into a test at every emission site.
 */
export function xaAirLGkIntP(gk: unknown): unknown {
  return (stringp(gk) && (al_equal(gk, "int") || al_equal(gk, "integer")));
}

/**
 * Expand a scalar guard descriptor into one an emitter can lower directly: `int` becomes the `(or fix bigint)`
 * union matching `integerp` (a BigInt argument must never trap), `num` the `number` kind matching `numberp`
 * (fixnum, BigInt or `f64`), and every other descriptor passes through untouched. Both expansions use only
 * kinds `h.is` already lowers, so x86-64 and AArch64, `-O1` and `-O2` enforce the identical test.
 */
export function xaAirLGkExpand(gk: unknown): unknown {
  if (al_truthy(xaAirLGkIntP(gk))) {
    return [sym("or"), "fix", "bigint"];
  } else if ((stringp(gk) && al_equal(gk, "num"))) {
    return "number";
  } else {
    return gk;
  }
}

/** True for the kinds the `int` guard accepts: a tagged fixnum or a heap BigInt (never `f64`). */
export function xaAirLIntKindP(k: unknown): unknown {
  return (al_equal(k, "fix") || al_equal(k, "bigint"));
}

/**
 * True for the head symbol of a composite guard descriptor, so a descriptor carried as the cdr of a dotted
 * `(cons 'opt inner)` is recognized as the whole inner descriptor and never read as a one-element list.
 */
export function xaAirLGkHeadP(h: unknown): unknown {
  return (
    al_eq(h, sym("or")) ||
    (
      al_eq(h, sym("opt")) ||
      (
        al_eq(h, sym("pvec")) ||
        (
          al_eq(h, sym("tup")) ||
          (
            al_eq(h, sym("adt")) ||
            (
              al_eq(h, sym("tvec")) ||
              (
                al_eq(h, sym("struct")) ||
                (al_eq(h, sym("raw-f64-struct")) || al_eq(h, sym("raw-i64-struct")))
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Inner descriptor of a nullable guard descriptor, accepting the canonical `(list 'opt inner)` spelling and the
 * dotted `(cons 'opt inner)` one a normalized `(? T)` type carries.
 */
export function xaAirLGkOptInner(gk: unknown): unknown {
  const d = tail(gk);
  if ((!pairp(d))) {
    return d;
  } else if (al_truthy(xaAirLGkHeadP(head(d)))) {
    return d;
  } else if ((tail(d) === null)) {
    return head(d);
  } else {
    return d;
  }
}

/**
 * True for an AIR kind name `h.is` can test (exactly the names `xa-air-h2l-kind-spec` lowers); an unknown name
 * would lower to a constant-false test, so a guard naming one is elided instead of rejecting every value.
 */
export function xaAirLKindTestableP(k: unknown): unknown {
  return (stringp(k) && al_bool((!(xaAirH2lKindSpec(k) === null))));
}

/** Emit an unconditional jump to `blk`, used when a guard descriptor carries no runtime check. */
export function xaAirLEmitGuardJump(v: unknown, blk: unknown, st: unknown): unknown {
  return cons(v, xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), blk, null]], null, null), st));
}

/** Emit a scalar kind test on `v` branching to `bok` or `bfail` (the non-trapping `h.is` form of `h.check`). */
export function xaAirLEmitKindTestBr(v: unknown, k: unknown, bok: unknown, bfail: unknown, st: unknown): unknown {
  if ((xaAirLKindTestableP(k) === null)) {
    return xaAirLEmitGuardJump(v, bok, st);
  } else {
    const kr = xaAirLEmit1("mgk", "b1", "h.is", [[sym("imm-kind"), k], [sym("var"), v]], st);
    return cons(v, xaAirLCloseBlk(xaAirLEmitBrPlain(head(kr), bok, bfail), tail(kr)));
  }
}

/** Emit a nullable guard test: `nil` short-circuits to `bok`, any other value must satisfy `inner`. */
export function xaAirLEmitOptTestBr(v: unknown, inner: unknown, bok: unknown, bfail: unknown, st: unknown): unknown {
  const knil = xaAirLEmit1("ogn", "b1", "h.null?", [[sym("var"), v]], st);
  const bchk = xaAirLFreshBlk("ogc_", tail(knil));
  const st1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(knil), bok, head(bchk)), tail(bchk));
  return xaAirLEmitGuardTestBr(v, inner, bok, bfail, xaAirLOpenBlk(head(bchk), null, null, st1));
}

/**
 * Emit one guard descriptor as a test on `v` branching to `bok` (passes) or `bfail` (fails), never trapping:
 * the building block union members chain through. An unrecognized descriptor jumps to `bok` (no check).
 */
export function xaAirLEmitGuardTestBr(v: unknown, gk0: unknown, bok: unknown, bfail: unknown, st: unknown): unknown {
  const gk = xaAirLGkExpand(gk0);
  if (al_equal(gk, 1n)) {
    return xaAirLEmitKindTestBr(v, "fix", bok, bfail, st);
  } else if (stringp(gk)) {
    return xaAirLEmitKindTestBr(v, gk, bok, bfail, st);
  } else if ((!pairp(gk))) {
    return xaAirLEmitGuardJump(v, bok, st);
  } else if (al_eq(head(gk), sym("or"))) {
    return xaAirLEmitOrMembersBr(v, tail(gk), bok, bfail, st);
  } else if (al_eq(head(gk), sym("opt"))) {
    return xaAirLEmitOptTestBr(v, xaAirLGkOptInner(gk), bok, bfail, st);
  } else if (al_eq(head(gk), sym("adt"))) {
    return xaAirLEmitAdtRetguard(v, nth(1n, gk), nth(2n, gk), bok, bfail, st);
  } else if ((al_eq(head(gk), sym("struct")) ||
    al_eq(head(gk), sym("raw-f64-struct")) ||
    al_eq(head(gk), sym("raw-i64-struct")))) {
    return xaAirLEmitStructRetguard(v, gk, bok, bfail, st);
  } else if (al_eq(head(gk), sym("pvec"))) {
    return xaAirLEmitPvecRetguard(v, bok, bfail, st);
  } else if (al_eq(head(gk), sym("tup"))) {
    return xaAirLEmitTupRetguard(v, nth(1n, gk), bok, bfail, st);
  } else if (al_eq(head(gk), sym("tvec"))) {
    return xaAirLEmitTvecRetguard(v, nth(1n, gk), nth(2n, gk), bok, bfail, st);
  } else {
    return xaAirLEmitGuardJump(v, bok, st);
  }
}

/**
 * Emit a short-circuiting chain of union member tests: the first member that accepts `v` jumps to `bok`, and
 * the last member's failure falls through to `bfail`. An empty member list carries no check.
 */
export function xaAirLEmitOrMembersBr(v: unknown, ms: unknown, bok: unknown, bfail: unknown, st: unknown): unknown {
  if ((ms === null)) {
    return xaAirLEmitGuardJump(v, bok, st);
  } else if ((tail(ms) === null)) {
    return xaAirLEmitGuardTestBr(v, head(ms), bok, bfail, st);
  } else {
    const bn = xaAirLFreshBlk("orn_", st);
    const r = xaAirLEmitGuardTestBr(v, head(ms), bok, head(bn), tail(bn));
    return xaAirLEmitOrMembersBr(v, tail(ms), bok, bfail, xaAirLOpenBlk(head(bn), null, null, tail(r)));
  }
}

/**
 * Emit a union return guard: `v` must satisfy at least one member descriptor, else it raises `Type error`.
 * The result keeps the unrefined value because each member proves a different kind on its own edge.
 */
export function xaAirLEmitOrRetguard(v: unknown, ms: unknown, st: unknown): unknown {
  const bok = xaAirLFreshBlk("orok_", st);
  const btr = xaAirLFreshBlk("ortr_", tail(bok));
  const r = xaAirLEmitOrMembersBr(v, ms, head(bok), head(btr), tail(btr));
  const __th_1 = tail(r);
  const __th_2 = xaAirLOpenBlk(head(btr), null, ["cold"], __th_1);
  const __th_3 = xaAirLCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "type"]], null, null), __th_2);
  const __th_4 = xaAirLOpenBlk(head(bok), null, null, __th_3);
  return cons(v, __th_4);
}

/** Emit one return-type guard on `v`, handling optional `(? T)` (`(opt inner-gk)`) by short-circuiting `nil`. */
export function xaAirLEmitOneRetguard(v: unknown, gk: unknown, st: unknown): unknown {
  if ((pairp(gk) && al_eq(head(gk), sym("opt")))) {
    const knil = xaAirLEmit1("ogn", "b1", "h.null?", [[sym("var"), v]], st);
    const bchk = xaAirLFreshBlk("ogc_", tail(knil));
    const bok = xaAirLFreshBlk("ogok_", tail(bchk));
    const st1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(knil), head(bok), head(bchk)), tail(bok));
    const st2 = xaAirLOpenBlk(head(bchk), null, null, st1);
    const ir = xaAirLEmitOneRetguardNonopt(v, xaAirLGkOptInner(gk), st2);
    const __th_1 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bok), null]], null, null), tail(ir));
    const __th_2 = xaAirLOpenBlk(head(bok), null, null, __th_1);
    return cons(v, __th_2);
  } else {
    return xaAirLEmitOneRetguardNonopt(v, gk, st);
  }
}

/**
 * Emit a full AIR-H return guard validating all `xa-pvec-ok-p` invariants (N-10) on value `v`:
 * 5-slot plain vec tagged `'__pvec`, fixnum `cnt >= 0`, fixnum `shift` in `{5,10,...,60}`,
 * 32-slot `tail` vec, and `nil` or 32-slot `root` vec. `bok0`/`bfail` name the chain's blocks when this is
 * one member of a `(or ...)` union guard, and are nil for a standalone trapping guard.
 */
export function xaAirLEmitPvecRetguard(v: unknown, bok0: unknown, bfail: unknown, st: unknown): unknown {
  const bl = xaAirLFreshBlk("pvl_", st);
  const bt = xaAirLFreshBlk("pvt_", tail(bl));
  const bc = xaAirLFreshBlk("pvc_", tail(bt));
  const bcg = xaAirLFreshBlk("pvcg_", tail(bc));
  const bs = xaAirLFreshBlk("pvs_", tail(bcg));
  const bsg = xaAirLFreshBlk("pvsg_", tail(bs));
  const bsl = xaAirLFreshBlk("pvsl_", tail(bsg));
  const bsm = xaAirLFreshBlk("pvsm_", tail(bsl));
  const btl = xaAirLFreshBlk("pvtl_", tail(bsm));
  const btll = xaAirLFreshBlk("pvtll_", tail(btl));
  const br = xaAirLFreshBlk("pvr_", tail(btll));
  const brv = xaAirLFreshBlk("pvrv_", tail(br));
  const brvl = xaAirLFreshBlk("pvrvl_", tail(brv));
  const okr = xaAirLGuardOkBlk("pvok_", bok0, tail(brvl));
  const trr = xaAirLGuardFailBlk("pvtr_", bfail, tail(okr));
  const bok = head(okr);
  const btr = head(trr);
  const st1 = xaAirLEmitPlainVecGuardBr(v, head(bl), btr, tail(trr));
  const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
  const lnr = xaAirLEmit1("pvln", "val", "h.vec.len", [[sym("var"), v]], st2);
  const c5 = xaAirLEmitInt(5n, tail(lnr));
  const lck = xaAirLEmit1("pvlk", "b1", "h.fx.eq", [[sym("var"), head(lnr)], [sym("var"), head(c5)]], tail(c5));
  const st3 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(lck), head(bt), btr), tail(lck));
  const st4 = xaAirLOpenBlk(head(bt), null, null, st3);
  const c0 = xaAirLEmitInt(0n, st4);
  const t0r = xaAirLEmit1("pvt0", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c0)]], tail(c0));
  const tgr = xaAirLQuoteEval(sym("__pvec"), tail(t0r));
  const tck = xaAirLEmit1("pvtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr));
  const st5 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(tck), head(bc), btr), tail(tck));
  const st6 = xaAirLOpenBlk(head(bc), null, null, st5);
  const c1 = xaAirLEmitInt(1n, st6);
  const cntr = xaAirLEmit1("pvcnt", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c1)]], tail(c1));
  const cfix = xaAirLEmit1("pvcf", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(cntr)]], tail(cntr));
  const st7 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(cfix), head(bcg), btr), tail(cfix));
  const st8 = xaAirLOpenBlk(head(bcg), null, null, st7);
  const z0 = xaAirLEmitInt(0n, st8);
  const cge = xaAirLEmit1("pvcg", "b1", "h.fx.ge", [[sym("var"), head(cntr)], [sym("var"), head(z0)]], tail(z0));
  const st9 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(cge), head(bs), btr), tail(cge));
  const st10 = xaAirLOpenBlk(head(bs), null, null, st9);
  const c2 = xaAirLEmitInt(2n, st10);
  const shfr = xaAirLEmit1("pvshf", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c2)]], tail(c2));
  const sfix = xaAirLEmit1("pvsf", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), head(shfr)]], tail(shfr));
  const st11 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(sfix), head(bsg), btr), tail(sfix));
  const st12 = xaAirLOpenBlk(head(bsg), null, null, st11);
  const k5 = xaAirLEmitInt(5n, st12);
  const sge5 = xaAirLEmit1("pvsg5", "b1", "h.fx.ge", [[sym("var"), head(shfr)], [sym("var"), head(k5)]], tail(k5));
  const st13 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(sge5), head(bsl), btr), tail(sge5));
  const st14 = xaAirLOpenBlk(head(bsl), null, null, st13);
  const k60 = xaAirLEmitInt(60n, st14);
  const sle60 = xaAirLEmit1("pvsl60", "b1", "h.fx.le", [[sym("var"), head(shfr)], [sym("var"), head(k60)]], tail(k60));
  const st15 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(sle60), head(bsm), btr), tail(sle60));
  const st16 = xaAirLOpenBlk(head(bsm), null, null, st15);
  const k60b = xaAirLEmitInt(60n, st16);
  const seq60 = xaAirLEmit1("pvse60", "b1", "h.fx.eq", [[sym("var"), head(shfr)], [sym("var"), head(k60b)]], tail(k60b));
  const bmask = xaAirLFreshBlk("pvmk_", tail(seq60));
  const st17 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(seq60), head(btl), head(bmask)), tail(bmask));
  const st18 = xaAirLOpenBlk(head(bmask), null, null, st17);
  const km = xaAirLEmitInt(37191016277640224n, st18);
  const k1 = xaAirLEmitInt(1n, tail(km));
  const shr1 = xaAirLEmit1("pvshr", "val", "h.fx.shr", [[sym("var"), head(km)], [sym("var"), head(shfr)]], tail(k1));
  const and1 = xaAirLEmit1("pvand", "val", "h.fx.and", [[sym("var"), head(shr1)], [sym("var"), head(k1)]], tail(shr1));
  const meq1 = xaAirLEmit1("pvmeq", "b1", "h.fx.eq", [[sym("var"), head(and1)], [sym("var"), head(k1)]], tail(and1));
  const st19 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(meq1), head(btl), btr), tail(meq1));
  const st20 = xaAirLOpenBlk(head(btl), null, null, st19);
  const c4 = xaAirLEmitInt(4n, st20);
  const tlr = xaAirLEmit1("pvtl", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c4)]], tail(c4));
  const tlvec = xaAirLEmit1("pvtlv", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), head(tlr)]], tail(tlr));
  const st21 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(tlvec), head(btll), btr), tail(tlvec));
  const st22 = xaAirLOpenBlk(head(btll), null, null, st21);
  const tlln = xaAirLEmit1("pvtll", "val", "h.vec.len", [[sym("var"), head(tlr)]], st22);
  const k32a = xaAirLEmitInt(32n, tail(tlln));
  const tllck = xaAirLEmit1("pvtlk", "b1", "h.fx.eq", [[sym("var"), head(tlln)], [sym("var"), head(k32a)]], tail(k32a));
  const st23 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(tllck), head(br), btr), tail(tllck));
  const st24 = xaAirLOpenBlk(head(br), null, null, st23);
  const c3 = xaAirLEmitInt(3n, st24);
  const rtr = xaAirLEmit1("pvrt", "val", "h.vec.ref", [[sym("var"), v], [sym("var"), head(c3)]], tail(c3));
  const rtnil = xaAirLEmit1("pvrn", "b1", "h.null?", [[sym("var"), head(rtr)]], tail(rtr));
  const st25 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(rtnil), bok, head(brv)), tail(rtnil));
  const st26 = xaAirLOpenBlk(head(brv), null, null, st25);
  const rtvec = xaAirLEmit1("pvrv", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), head(rtr)]], st26);
  const st27 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(rtvec), head(brvl), btr), tail(rtvec));
  const st28 = xaAirLOpenBlk(head(brvl), null, null, st27);
  const rtln = xaAirLEmit1("pvrl", "val", "h.vec.len", [[sym("var"), head(rtr)]], st28);
  const k32b = xaAirLEmitInt(32n, tail(rtln));
  const rtlck = xaAirLEmit1("pvrlk", "b1", "h.fx.eq", [[sym("var"), head(rtln)], [sym("var"), head(k32b)]], tail(k32b));
  const __th_1 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(rtlck), bok, btr), tail(rtlck));
  const __th_2 = xaAirLFinishGuardBlks(bok, btr, bfail, __th_1);
  return cons(v, __th_2);
}

/** Emit return type guards for each non-nil guard slot before a function returns. */
export function xaAirLApplyRetguardsLoop(rvars: unknown, rguards: unknown, st: unknown, acc: unknown): unknown {
  if (((rvars === null) || (rguards === null))) {
    return cons(xaRevPrepend(acc, rvars), st);
  } else if ((head(rguards) === null)) {
    return xaAirLApplyRetguardsLoop(tail(rvars), tail(rguards), st, cons(head(rvars), acc));
  } else {
    const r = xaAirLEmitOneRetguard(head(rvars), head(rguards), st);
    return xaAirLApplyRetguardsLoop(tail(rvars), tail(rguards), tail(r), cons(head(r), acc));
  }
}

/**
 * Classify the current function's tail-call return guard for `rt_tail_guard`: nil (var-results, direct tailcall),
 * `"any"` (MV truncation only), `"<kind>"` (primitive type guard + truncation, which `(pid M)` normalizes into),
 * or `'unsupported` (struct/ADT/`pvec`/tuple/union/MV, all composite checks that need a full post-call guard).
 */
export function xaAirLTailRetguardKind(st: unknown): unknown {
  const rcnt = xaAirLStRetcnt(st);
  const rguards = xaAirLStRetguards(st);
  if (((rcnt < 0n) && (rguards === null))) {
    return null;
  } else if ((rcnt === 1n)) {
    if ((rguards === null)) {
      return "any";
    } else if ((tail(rguards) === null)) {
      const g0 = head(rguards);
      if ((g0 === null)) {
        return "any";
      } else if (al_equal(g0, "strbuf")) {
        return sym("unsupported");
      } else if (al_truthy(xaAirLGkIntP(g0))) {
        return sym("unsupported");
      } else if (stringp(g0)) {
        return g0;
      } else {
        return sym("unsupported");
      }
    } else {
      return sym("unsupported");
    }
  } else {
    return sym("unsupported");
  }
}

/**
 * Extract the static or dynamic (`"call"` / join / handler) result-count metadata carried by a lowered
 * value result.
 */
export function xaAirLResultCount(vres: unknown): unknown {
  const count = nth(3n, vres);
  if ((!(count === null))) {
    return count;
  } else if (al_eq(head(vres), sym("ok"))) {
    return 1n;
  } else {
    return xaListLen(nth(1n, vres));
  }
}

/**
 * Emit `h.catch.exit` on normal or local-return exit from `catch-return`, attaching result-count
 * metadata for multi-value handlers.
 */
export function xaAirLEmitCatchExit(handler: unknown, vres: unknown, st: unknown): unknown {
  if ((handler === null)) {
    return xaAirLEmit0("h.catch.exit", null, st);
  } else {
    const count = xaAirLResultCount(vres);
    const args = (al_equal(count, "call") ? [[sym("var"), head(nth(1n, vres))]] : null);
    const attrs = [["catch-result-count", count]];
    return xaAirLEmitInst(xaAirMkInst(null, "h.catch.exit", args, null, null, attrs), st);
  }
}

/**
 * Coerce a lowered expression result to the caller's expected value arity, or emit return guards and
 * close the block with `ret` in tail position.
 */
export function xaAirLFinishVal(vres: unknown, inTail: unknown, wantMv: unknown, st: unknown): unknown {
  if ((al_eq(head(vres), sym("err")) || al_eq(head(vres), sym("term")))) {
    return cons(vres, st);
  } else if ((inTail === null)) {
    const tag = head(vres);
    if ((al_eq(tag, sym("ok")) && (wantMv > 1n))) {
      const pr = xaAirLPadValsLoop([nth(1n, vres)], wantMv, st, null);
      return cons([sym("mv"), head(pr), null, 1n], tail(pr));
    } else if ((al_eq(tag, sym("mv")) && (wantMv === 1n))) {
      const vs = nth(1n, vres);
      if (pairp(vs)) {
        return cons([sym("ok"), head(vs)], st);
      } else {
        const nr = xaAirLEmitNil(st);
        return cons([sym("ok"), head(nr)], tail(nr));
      }
    } else {
      return cons(vres, st);
    }
  } else {
    const rcnt = xaAirLStRetcnt(st);
    const vs = (al_eq(head(vres), sym("ok")) ? [nth(1n, vres)] : nth(1n, vres));
    const pr = ((rcnt < 0n) ? cons(vs, st) : ((xaListLen(vs) < rcnt) ? xaAirLPadValsLoop(vs, rcnt, st, null) : cons(xaAirLTakeN(vs, rcnt, null), st)));
    const rguards = xaAirLStRetguards(st);
    const gr0 = ((rguards === null) ? pr : xaAirLApplyRetguardsLoop(head(pr), rguards, tail(pr), null));
    const gr = (
      ((rcnt === 1n) && pairp(head(gr0)) && al_equal(xaAirLRccCurRty(tail(gr0)), "f64"))
        ? (() => {
          const u = xaAirLEmit1("ur", "f64", "h.f64.unbox", [[sym("var"), head(head(gr0))]], tail(gr0));
          return cons([head(u)], tail(u));
        })()
        : gr0
    );
    const rvars = head(gr);
    const st1 = tail(gr);
    const attrs = (
      (rcnt < 0n)
        ? ((nth(3n, vres) === null) ? nth(2n, vres) : [["catch-result-count", nth(3n, vres)]])
        : null
    );
    const term = xaAirMkTerm("ret", xaAirLMapVars(rvars, null), null, attrs);
    return cons([sym("term")], xaAirLCloseBlk(term, st1));
  }
}

/**
 * True when every non-nil caller return guard slot is implied by the callee's own (identical) declared guard,
 * i.e. a tail call may skip the caller's guard because the callee checks its result itself.
 */
export function xaAirLRetGuardsCoveredP(caller: unknown, callee: unknown): unknown {
  if ((caller === null)) {
    return true;
  } else if ((callee === null)) {
    return null;
  } else if (((head(caller) === null) || al_equal(head(caller), head(callee)))) {
    return xaAirLRetGuardsCoveredP(tail(caller), tail(callee));
  } else {
    return null;
  }
}

/**
 * Finalize a lowered expression value for the current tail/multi-value context and invoke the
 * continuation machine.
 */
export function xaAirLReturn(vres: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  const fr = xaAirLFinishVal(vres, inTail, wantMv, st);
  return xaAirLCont(head(fr), kstk, tail(fr));
}

/** Emit a `jump` to a control-flow join block, attaching `catch-result-count` when joining multi-value results. */
export function xaAirLJumpResult(jblk: unknown, vals: unknown, vres: unknown, wantMv: unknown, st: unknown): unknown {
  const jump = xaAirLJumpTerm(jblk, vals, st);
  if ((wantMv <= 1n)) {
    return jump;
  } else {
    return xaAirMkTerm("jump", xaAirTermArgs(jump), null, [["catch-result-count", xaAirLResultCount(vres)]]);
  }
}

/**
 * Open a control-flow join block with fresh result parameters (plus mutable threads) and continue with
 * its merged value(s).
 */
export function xaAirLOpenJoinReturn(jblk: unknown, wantMv: unknown, inTail: unknown, rem: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValsLoop("mr_", wantMv, st, null);
  const pnames = head(vr);
  const jparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, null), null);
  const st1 = xaAirLOpenBlkMut(jblk, jparams, null, tail(vr));
  return xaAirLReturn(((wantMv === 1n) ? [sym("ok"), head(pnames)] : [sym("mv"), pnames, null, ["join", jblk]]), inTail, wantMv, rem, st1);
}

/**
 * Normalize an `(ok v)` or `(mv vs ...)` result to an exact list of `want-n` SSA variables, padding with
 * `nil` or truncating.
 */
export function xaAirLResToVars(vres: unknown, wantN: unknown, st: unknown): unknown {
  const vs = (al_eq(head(vres), sym("ok")) ? [nth(1n, vres)] : nth(1n, vres));
  const n = xaListLen(vs);
  if ((n === wantN)) {
    return cons(vs, st);
  } else if ((n < wantN)) {
    return xaAirLPadValsLoop(vs, wantN, st, null);
  } else {
    return cons(xaAirLTakeN(vs, wantN, null), st);
  }
}

/**
 * Check whether indirect closure calls may be marked `pure`: the per-function declared caps lack `!dyn`
 * (bit 256) AND either the module-wide pure-clo flag is set or the capability checker already verified
 * this module (pureclop = `'caps-verified`), so per-function declared caps are authoritative.
 */
export function xaAirLPureCloOkP(st: unknown): unknown {
  return (al_bool((!(xaAirLStPureclop(st) === null))) && al_bool(((xaAirLStFncaps(st) & 256n) === 0n)));
}

/** Return `((pure t))` when closure calls are statically known pure, otherwise `nil`. */
export function xaAirLCloCallAttrs(st: unknown): unknown {
  if (al_truthy(xaAirLPureCloOkP(st))) {
    return [["pure", true]];
  } else {
    return null;
  }
}

/** Recognize a `case` catch-all clause key (`t` or `else`). */
export function xaAirLIsCaseDefaultP(hd: unknown): unknown {
  return (al_eq(hd, true) || (symbolp(hd) && al_equal(symbolToString(hd), "else")));
}

/** Recognize an unshadowed `cond` default clause test (`t`, `else`, or `otherwise`). */
export function xaAirLIsCondDefaultP(tst: unknown, env: unknown, fnSigs: unknown): unknown {
  return al_or(
    (al_eq(tst, true) ? xaAirLKwFreeP("t", env, fnSigs) : null),
    () => al_or(
      (
        symbolp(tst)
          ? (al_equal(symbolToString(tst), "else") ? xaAirLKwFreeP("else", env, fnSigs) : null)
          : null
      ),
      () => (
        symbolp(tst)
          ? (al_equal(symbolToString(tst), "otherwise") ? xaAirLKwFreeP("otherwise", env, fnSigs) : null)
          : null
      )
    )
  );
}

/**
 * Emit `n` nested `h.arena.exit` instructions along a local `return-val` exit, promoting surviving
 * result values out of each arena.
 */
export function xaAirLUnwindArenasLoop(n: unknown, vars: unknown, st: unknown): unknown {
  if ((n <= 0n)) {
    return cons(vars, st);
  } else if ((vars === null)) {
    const nr = xaAirLEmitNil(st);
    const er = xaAirLEmit1("ev", "val", "h.arena.exit", [[sym("var"), head(nr)]], tail(nr));
    return xaAirLUnwindArenasLoop(al_wrap((n - 1n)), null, tail(er));
  } else {
    const er = xaAirLEmitMv("ev", xaListLen(vars), "h.arena.exit", xaAirLMapVars(vars, null), null, st);
    return xaAirLUnwindArenasLoop(al_wrap((n - 1n)), head(er), tail(er));
  }
}

/**
 * Lower a sequential expression list (`progn`/body), discarding non-final results and forwarding tail/MV
 * context to the last form.
 */
export function xaAirLEvalSeq(exprs: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if ((exprs === null)) {
    const nr = xaAirLEmitNil(st);
    return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
  } else if ((tail(exprs) === null)) {
    return xaAirLEval(head(exprs), env, inTail, wantMv, kstk, st);
  } else {
    return xaAirLEval(head(exprs), env, null, 1n, cons([sym("seq"), tail(exprs), env, inTail, wantMv], kstk), st);
  }
}

/**
 * Check whether `args` of an `and` condition is the exact shadow-proof 61-bit fixnum guard pattern
 * `((__xa_b_numberp x) (__xa_b_not (__xa_b_f64p x)) (__xa_b_>= x -2^60) (__xa_b_<= x 2^60-1))`, returning `x` or nil.
 */
export function xaAirLCondFixnumAndSym(args: unknown): unknown {
  if ((!(xaListLen(args) === 4n))) {
    return null;
  } else {
    const c0 = nth(0n, args);
    if ((!(pairp(c0) &&
      al_truthy(xaAirProperListP(c0)) &&
      (xaListLen(c0) === 2n) &&
      al_truthy(xaAirLSymEq(head(c0), "__xa_b_numberp")) &&
      symbolp(nth(1n, c0)) &&
      (!(nth(1n, c0) === null)) &&
      (!(al_eq(nth(1n, c0), true)))))) {
      return null;
    } else {
      const vs = nth(1n, c0);
      const cNf = nth(1n, args);
      const cLo = nth(2n, args);
      const cHi = nth(3n, args);
      if ((pairp(cNf) &&
        al_truthy(xaAirProperListP(cNf)) &&
        (xaListLen(cNf) === 2n) &&
        al_truthy(xaAirLSymEq(head(cNf), "__xa_b_not")) &&
        al_truthy((() => {
          const nf1 = nth(1n, cNf);
          return (
            pairp(nf1)
              ? (
                al_truthy(xaAirProperListP(nf1))
                  ? (
                    (xaListLen(nf1) === 2n)
                      ? (al_truthy(xaAirLSymEq(head(nf1), "__xa_b_f64p")) ? al_eq(nth(1n, nf1), vs) : null)
                      : null
                  )
                  : null
              )
              : null
          );
        })()) &&
        pairp(cLo) &&
        al_truthy(xaAirProperListP(cLo)) &&
        (xaListLen(cLo) === 3n) &&
        al_truthy(xaAirLSymEq(head(cLo), "__xa_b_>=")) &&
        al_eq(nth(1n, cLo), vs) &&
        al_equal(nth(2n, cLo), -1152921504606846976n) &&
        pairp(cHi) &&
        al_truthy(xaAirProperListP(cHi)) &&
        (xaListLen(cHi) === 3n) &&
        al_truthy(xaAirLSymEq(head(cHi), "__xa_b_<=")) &&
        al_eq(nth(1n, cHi), vs) &&
        al_equal(nth(2n, cHi), 1152921504606846975n))) {
        return vs;
      } else {
        return null;
      }
    }
  }
}

/** Return the immutable lexical variable name of symbol expression `e` when `allow` is true, else nil. */
export function xaAirLCondRefSym(allow: unknown, e: unknown, env: unknown): unknown {
  if ((al_truthy(allow) && symbolp(e) && (!(e === null)) && (!(al_eq(e, true))))) {
    const sn = symbolToString(e);
    const vh = xaSbGetVal(sn, env);
    if (stringp(vh)) {
      return sn;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Return the proven non-nil refinement kind of an elided `opt:<inner>` parameter named by symbol `e`, else nil. */
export function xaAirLKnownOptKind(e: unknown, env: unknown, st: unknown): unknown {
  const fb = xaAirLStFbip(st);
  if (((!pairp(fb)) ||
    (!pairp(tail(fb))) ||
    (!pairp(tail(tail(fb)))) ||
    (!symbolp(e)) ||
    (e === null) ||
    al_eq(e, true))) {
    return null;
  } else {
    const km = nth(2n, fb);
    const vh = xaSbGetVal(symbolToString(e), env);
    const hit = ((stringp(vh) && (!(km === null))) ? xaSbGetVal(vh, km) : null);
    if ((pairp(hit) && al_eq(head(hit), sym("opt")))) {
      return tail(hit);
    } else {
      return null;
    }
  }
}

/**
 * Lower a boolean condition directly into control-flow branches
 * (`and`/`or`/`not`/`null`/comparisons/`h.is`/plain-vec/raw-struct) with type-refinement propagation.
 */
export function xaAirLEvalCond(test: unknown, env: unknown, trueBlk: unknown, falseBlk: unknown, allowT: unknown, allowF: unknown, kstk: unknown, st: unknown): unknown {
  if ((!(pairp(test) && al_truthy(xaAirProperListP(test)) && symbolp(head(test))))) {
    const okind = (al_truthy(allowT) ? xaAirLKnownOptKind(test, env, st) : null);
    const rsym = ((okind === null) ? null : xaAirLCondRefSym(allowT, test, env));
    return xaAirLEval(test, env, null, 1n, cons([sym("cond-val"), trueBlk, falseBlk, env, rsym, okind], kstk), st);
  } else {
    const hn0 = symbolToString(head(test));
    const isAlias = xaBiAliasP(hn0);
    const hn = (al_truthy(isAlias) ? xaBiName(hn0) : hn0);
    const args = tail(test);
    const fnSigs = xaAirLStFnsigs(st);
    if (((!al_truthy(isAlias)) && al_equal(hn, "and"))) {
      const fxSym = xaAirLCondFixnumAndSym(args);
      if ((!(fxSym === null))) {
        const refSym = xaAirLCondRefSym(allowT, fxSym, env);
        return xaAirLEval(fxSym, env, null, 1n, cons([sym("cond-is"), "fix", refSym, trueBlk, falseBlk, env], kstk), st);
      } else if ((args === null)) {
        const st1 = xaAirLCloseBlk(xaAirLJumpTerm(trueBlk, null, st), st);
        return xaAirLCont([sym("cond-done"), null, true, null, env, env], kstk, st1);
      } else if ((tail(args) === null)) {
        return xaAirLEvalCond(head(args), env, trueBlk, falseBlk, allowT, allowF, kstk, st);
      } else {
        const br = xaAirLFreshBlk("and_", st);
        const nxt = head(br);
        const st1 = tail(br);
        return xaAirLEvalCond(head(args), env, nxt, falseBlk, true, null, cons([sym("cond-and-next"), nxt, tail(args), env, trueBlk, falseBlk, allowT, allowF], kstk), st1);
      }
    } else if (((!al_truthy(isAlias)) && al_equal(hn, "or"))) {
      if ((args === null)) {
        const st1 = xaAirLCloseBlk(xaAirLJumpTerm(falseBlk, null, st), st);
        return xaAirLCont([sym("cond-done"), null, null, true, env, env], kstk, st1);
      } else if ((tail(args) === null)) {
        return xaAirLEvalCond(head(args), env, trueBlk, falseBlk, allowT, allowF, kstk, st);
      } else {
        const br = xaAirLFreshBlk("or_", st);
        const nxt = head(br);
        const st1 = tail(br);
        return xaAirLEvalCond(head(args), env, trueBlk, nxt, null, true, cons([sym("cond-or-next"), nxt, tail(args), env, trueBlk, falseBlk, allowT, allowF], kstk), st1);
      }
    } else if (((!al_truthy(isAlias)) && al_equal(hn, "progn"))) {
      return xaAirLEvalCondBody(args, env, trueBlk, falseBlk, allowT, allowF, null, kstk, st);
    } else if (((!al_truthy(isAlias)) &&
      (al_equal(hn, "let") || al_equal(hn, "let*")) &&
      al_truthy(xaAirLCondLetOkP(al_equal(hn, "let*"), args, st)))) {
      return xaAirLEvalCondLet(al_equal(hn, "let*"), args, env, trueBlk, falseBlk, allowT, allowF, kstk, st);
    } else if (((!al_truthy(isAlias)) && al_equal(hn, "__xa_plain_vec_p") && (xaListLen(args) === 1n))) {
      const a0 = head(args);
      const refSym = xaAirLCondRefSym(allowT, a0, env);
      return xaAirLEval(a0, env, null, 1n, cons([sym("cond-plain-vec-p"), refSym, trueBlk, falseBlk, env], kstk), st);
    } else if (((!al_truthy(isAlias)) &&
      (al_equal(hn, "__xa_raw_f64_struct_p") || al_equal(hn, "__xa_raw_i64_struct_p")) &&
      (xaListLen(args) === 3n) &&
      al_truthy((() => {
        const nf = nth(1n, args);
        const tagSym = xaAirLUnwrapTagSym(nth(2n, args));
        return (
          numberp(nf)
            ? (
              (!f64p(nf))
                ? ((nf >= 0n) ? (al_truthy(xaAirLFixnumFits((nf + 1n))) ? symbolp(tagSym) : null) : null)
                : null
            )
            : null
        );
      })()))) {
      const sub = (al_equal(hn, "__xa_raw_f64_struct_p") ? 120n : 152n);
      const a0 = head(args);
      const nf = nth(1n, args);
      const tagSym = xaAirLUnwrapTagSym(nth(2n, args));
      const refSym = xaAirLCondRefSym(allowT, a0, env);
      return xaAirLEval(a0, env, null, 1n, cons([sym("cond-raw-struct-p"), sub, nf, tagSym, refSym, trueBlk, falseBlk, env], kstk), st);
    } else if (((!al_truthy(isAlias)) && (!(al_truthy(xaAirLKwFreeP(hn, env, fnSigs)))))) {
      return xaAirLEval(test, env, null, 1n, cons([sym("cond-val"), trueBlk, falseBlk, env, null, null], kstk), st);
    } else if ((al_equal(hn, "not") && (xaListLen(args) === 1n))) {
      return xaAirLEvalCond(head(args), env, falseBlk, trueBlk, allowF, allowT, cons([sym("cond-swap")], kstk), st);
    } else if ((al_equal(hn, "null") && (xaListLen(args) === 1n))) {
      const a0 = head(args);
      const okind = (al_truthy(allowF) ? xaAirLKnownOptKind(a0, env, st) : null);
      const rsym = ((okind === null) ? null : xaAirLCondRefSym(allowF, a0, env));
      return xaAirLEval(a0, env, null, 1n, cons([sym("cond-null"), trueBlk, falseBlk, env, rsym, okind], kstk), st);
    } else if (((!(xaAirLCmpOp(hn) === null)) && (xaListLen(args) === 2n))) {
      const cop = xaAirLCmpOp(hn);
      return xaAirLEval(head(args), env, null, 1n, cons([sym("cond-cmp-l"), cop, nth(1n, args), env, trueBlk, falseBlk], kstk), st);
    } else if (((!(xaAirLPredKind(hn) === null)) && (xaListLen(args) === 1n))) {
      const pk = xaAirLPredKind(hn);
      const a0 = head(args);
      const refSym = ((!(al_equal(pk, "number"))) ? xaAirLCondRefSym(allowT, a0, env) : null);
      return xaAirLEval(a0, env, null, 1n, cons([sym("cond-is"), pk, refSym, trueBlk, falseBlk, env], kstk), st);
    } else {
      return xaAirLEval(test, env, null, 1n, cons([sym("cond-val"), trueBlk, falseBlk, env, null, null], kstk), st);
    }
  }
}

/**
 * Lower a `progn`/`let` body in test position: earlier forms as discarded values, the final form as the condition.
 * `outer-env` is nil when the body binds nothing (its branch scopes then stand), else the scope of the `let` itself:
 * the condition's scopes and refinement mention the `let` names, so the `cond-env-exit` frame reports `outer-env`.
 */
export function xaAirLEvalCondBody(body: unknown, env: unknown, trueBlk: unknown, falseBlk: unknown, allowT: unknown, allowF: unknown, outerEnv: unknown, kstk: unknown, st: unknown): unknown {
  if ((body === null)) {
    const st1 = xaAirLCloseBlk(xaAirLJumpTerm(falseBlk, null, st), st);
    const oe = ((outerEnv === null) ? env : outerEnv);
    return xaAirLCont([sym("cond-done"), null, null, true, oe, oe], kstk, st1);
  } else if ((tail(body) === null)) {
    return xaAirLEvalCond(head(body), env, trueBlk, falseBlk, allowT, allowF, ((outerEnv === null) ? kstk : cons([sym("cond-env-exit"), outerEnv], kstk)), st);
  } else {
    return xaAirLEval(head(body), env, null, 1n, cons([sym("cond-seq"), tail(body), env, trueBlk, falseBlk, allowT, allowF, outerEnv], kstk), st);
  }
}

/**
 * True for a well-formed `let`/`let*` (proper binding list, every binding parseable, no duplicate `let` names) that
 * binds no `__xa_setq`-assigned name (whose mutable slot would add block arguments to the condition's edges).
 */
export function xaAirLCondLetOkP(seqP: unknown, args: unknown, st: unknown): unknown {
  return (
    pairp(args)
      ? (
        al_truthy(xaAirProperListP(head(args)))
          ? (
            al_truthy(xaAirLCondLetBindsOkP(head(args), xaAirLStSetqnames(st)))
              ? (
                al_truthy(seqP)
                  ? seqP
                  : al_bool((!(al_truthy(xaAirErrP(xaAirLCheckLetBinds(head(args), new Map()))))))
              )
              : null
          )
          : null
      )
      : null
  );
}

/** True when every binding parses and none of the bound names is in the setq name set `sq`. */
export function xaAirLCondLetBindsOkP(bs: unknown, sq: unknown): unknown {
  if ((bs === null)) {
    return true;
  } else {
    const bn = xaAirLLetBindName(head(bs));
    return (
      (!(bn === null))
        ? (
          ((sq === null) || (xaSbHasP(head(bn), sq) === null))
            ? xaAirLCondLetBindsOkP(tail(bs), sq)
            : null
        )
        : null
    );
  }
}

/**
 * Lower a well-formed `let`/`let*` in test position: bindings evaluate exactly as in value position, then the body
 * runs in test position (`xa-air-l-eval-cond-body`) and the branch scopes revert to `env`.
 */
export function xaAirLEvalCondLet(seqP: unknown, args: unknown, env: unknown, trueBlk: unknown, falseBlk: unknown, allowT: unknown, allowF: unknown, kstk: unknown, st: unknown): unknown {
  const bs = head(args);
  const body = tail(args);
  if ((bs === null)) {
    return xaAirLEvalCondBody(body, env, trueBlk, falseBlk, allowT, allowF, null, kstk, st);
  } else {
    const b0 = xaAirLLetBindName(head(bs));
    return xaAirLEval(nth(1n, b0), env, null, 1n, cons(
      (
        al_truthy(seqP)
          ? [sym("cond-letstar-rhs"), head(b0), tail(bs), body, env, trueBlk, falseBlk, allowT, allowF, env]
          : [sym("cond-let-rhs"), head(b0), tail(bs), null, body, env, trueBlk, falseBlk, allowT, allowF]
      ),
      kstk
    ), st);
  }
}

/** Emit a chain of `h.null?`/`h.eq`/`h.equal` branches testing a `case` subject against one clause's literal keys. */
export function xaAirLEvalCaseKeys(keys: unknown, subj: unknown, hitBlk: unknown, nextBlk: unknown, env: unknown, kstk: unknown, st: unknown): unknown {
  if ((keys === null)) {
    const st1 = xaAirLCloseBlk(xaAirLJumpTerm(nextBlk, null, st), st);
    return xaAirLCont([sym("case-keys-done")], kstk, st1);
  } else {
    const k = head(keys);
    const rem = tail(keys);
    const kr = ((k === null) ? xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), subj]], st) : (al_eq(k, true) ? (() => {
      const r0 = xaAirLEmitT(st);
      const r1 = xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
      return r1;
    })() : ((numberp(k) && al_truthy(xaAirLFixnumFits(k))) ? (() => {
      const r0 = xaAirLEmitInt(k, st);
      const r1 = xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
      return r1;
    })() : (symbolp(k) ? (() => {
      const r0 = xaAirLEmitSym(symbolToString(k), st);
      const r1 = xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
      return r1;
    })() : (() => {
      const r0 = xaAirLQuoteEval(k, st);
      const r1 = xaAirLEmit1("c", "b1", "h.equal", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
      return r1;
    })()))));
    const cvar = head(kr);
    const st1 = tail(kr);
    if ((rem === null)) {
      const st2 = xaAirLCloseBlk(xaAirLBrTerm(cvar, hitBlk, nextBlk, st1), st1);
      return xaAirLCont([sym("case-keys-done")], kstk, st2);
    } else {
      const br = xaAirLFreshBlk("ck_", st1);
      const nk = head(br);
      const __th_1 = br;
      const __th_2 = tail(__th_1);
      const __th_3 = xaAirLCloseBlk(xaAirLBrTerm(cvar, hitBlk, nk, tail(br)), __th_2);
      const __th_4 = xaAirLOpenBlkMut(nk, null, null, __th_3);
      return xaAirLEvalCaseKeys(rem, subj, hitBlk, nextBlk, env, kstk, __th_4);
    }
  }
}

/** Advance lowering through `case` clauses one by one, dispatching key tests or default/fallback `nil` arms. */
export function xaAirLStepCaseClause(cls: unknown, subj: unknown, env: unknown, inTail: unknown, wantMv: unknown, jblk: unknown, jcnt: unknown, kstk: unknown, st: unknown): unknown {
  if ((cls === null)) {
    const nr = xaAirLEmitNil(st);
    return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), tail(nr));
  } else {
    const cl = head(cls);
    const rem = tail(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLCont([sym("err"), "air-lower: malformed case clause"], kstk, st);
    } else {
      const hd = head(cl);
      const body = tail(cl);
      if (al_truthy(xaAirLIsCaseDefaultP(hd))) {
        return xaAirLEvalSeq(body, env, inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), st);
      } else if ((pairp(hd) && (!al_truthy(xaAirProperListP(hd))))) {
        return xaAirLCont([sym("err"), "air-lower: malformed case key list"], kstk, st);
      } else {
        const keys = ((hd === null) ? null : (pairp(hd) ? hd : [hd]));
        if ((keys === null)) {
          return xaAirLStepCaseClause(rem, subj, env, inTail, wantMv, jblk, jcnt, kstk, st);
        } else {
          const brh = xaAirLFreshBlk("chit_", st);
          const hitB = head(brh);
          const brn = xaAirLFreshBlk("cnxt_", tail(brh));
          const nxtB = head(brn);
          const st1 = tail(brn);
          return xaAirLEvalCaseKeys(keys, subj, hitB, nxtB, env, cons([sym("case-after-keys"), hitB, nxtB, body, rem, subj, env, inTail, wantMv, jblk, jcnt], kstk), st1);
        }
      }
    }
  }
}

/**
 * Advance lowering through `cond` clauses, handling default clauses, 1-element value-returning tests,
 * and guarded test/body arms.
 */
export function xaAirLStepCondClause(cls: unknown, env: unknown, inTail: unknown, wantMv: unknown, jblk: unknown, jcnt: unknown, kstk: unknown, st: unknown): unknown {
  if ((cls === null)) {
    const nr = xaAirLEmitNil(st);
    return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), tail(nr));
  } else {
    const cl = head(cls);
    const rem = tail(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLCont([sym("err"), "air-lower: malformed cond clause"], kstk, st);
    } else {
      const tst = head(cl);
      const body = tail(cl);
      if (al_truthy(xaAirLIsCondDefaultP(tst, env, xaAirLStFnsigs(st)))) {
        if ((body === null)) {
          const tr = xaAirLEmitT(st);
          return xaAirLReturn([sym("ok"), head(tr)], inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), tail(tr));
        } else {
          return xaAirLEvalSeq(body, env, inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), st);
        }
      } else if (((!(body === null)) && (numberp(tst) || stringp(tst)))) {
        return xaAirLEvalSeq(body, env, inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), st);
      } else if ((body === null)) {
        return xaAirLEval(tst, env, null, 1n, cons([sym("cond-1test"), rem, env, inTail, wantMv, jblk, jcnt], kstk), st);
      } else {
        const brt = xaAirLFreshBlk("cth_", st);
        const thnB = head(brt);
        const bre = xaAirLFreshBlk("cel_", tail(brt));
        const elsB = head(bre);
        const st1 = tail(bre);
        return xaAirLEvalCond(tst, env, thnB, elsB, true, true, cons([sym("cond-after-test"), thnB, elsB, body, rem, env, inTail, wantMv, jblk, jcnt], kstk), st1);
      }
    }
  }
}

/** Return t when `rt-name` is one of the 6 scalar FFI builtins lowered inline to AIR-L. */
export function xaAirLFfiInlineP(rtName: unknown): unknown {
  return (
    al_equal(rtName, "rt_ffi_ptr_add") ||
    (
      al_equal(rtName, "rt_ffi_read_i64") ||
      (
        al_equal(rtName, "rt_ffi_write_i64") ||
        (
          al_equal(rtName, "rt_ffi_read_u8") ||
          (al_equal(rtName, "rt_ffi_write_u8") || al_equal(rtName, "rt_ffi_write_f64"))
        )
      )
    )
  );
}

/**
 * Shared helper: convert the fixnum-sum result `(sum . st)` from `xa-air-l-emit-ffi-addr-guard` into a
 * cap-ffi-tagged raw foreign pointer; returns `(ptr-var . st)` for the open fast block.
 */
export function xaAirLEmitFfiAddrPtr(gr: unknown): unknown {
  const addr = xaAirLEmit1("ffa", "i64", "l.shr", [[sym("var"), head(gr)], [sym("imm-i"), 3n]], tail(gr));
  return xaAirLEmit1Attrs("ffp", "ptr", "l.i64.to.ptr", [[sym("var"), head(addr)]], [["cap", "ffi"]], tail(addr));
}

/**
 * Guard inline scalar FFI base pointer and offset as fixnums with `wp > 0` and non-wrapping sum; branch to
 * `b-cold` on any edge case and leave the fast block open returning `(sum . st)`.
 */
export function xaAirLEmitFfiAddrGuard(pv: unknown, offv: unknown, allowZeroSumP: unknown, bCold: unknown, st: unknown): unknown {
  const wpr = xaAirLEmit1("fpw", "i64", "l.val.bits", [[sym("var"), pv]], st);
  const wp = head(wpr);
  const ptg = xaAirLEmit1("fpt", "i64", "l.and", [[sym("var"), wp], [sym("imm-i"), 7n]], tail(wpr));
  const pfix = xaAirLEmit1("fpf", "b1", "l.eq", [[sym("var"), head(ptg)], [sym("imm-i"), 0n]], tail(ptg));
  const bp1 = xaAirLFreshBlk("ffp_", tail(pfix));
  const st1 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(pfix)], [sym("blk-ref"), head(bp1), null], [sym("blk-ref"), bCold, null]],
    null,
    null
  ), tail(bp1));
  const st1o = xaAirLOpenBlk(head(bp1), null, null, st1);
  const ppos = xaAirLEmit1("fpp", "b1", "l.gt", [[sym("var"), wp], [sym("imm-i"), 0n]], st1o);
  const bp2 = xaAirLFreshBlk("ffo_", tail(ppos));
  const st2 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(ppos)], [sym("blk-ref"), head(bp2), null], [sym("blk-ref"), bCold, null]],
    null,
    null
  ), tail(bp2));
  const st2o = xaAirLOpenBlk(head(bp2), null, null, st2);
  const wor = xaAirLEmit1("fow", "i64", "l.val.bits", [[sym("var"), offv]], st2o);
  const wo = head(wor);
  const otg = xaAirLEmit1("fot", "i64", "l.and", [[sym("var"), wo], [sym("imm-i"), 7n]], tail(wor));
  const ofix = xaAirLEmit1("fof", "b1", "l.eq", [[sym("var"), head(otg)], [sym("imm-i"), 0n]], tail(otg));
  const bp3 = xaAirLFreshBlk("ffs_", tail(ofix));
  const st3 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(ofix)], [sym("blk-ref"), head(bp3), null], [sym("blk-ref"), bCold, null]],
    null,
    null
  ), tail(bp3));
  const st3o = xaAirLOpenBlk(head(bp3), null, null, st3);
  const sumr = xaAirLEmit1("fsu", "i64", "l.add", [[sym("var"), wp], [sym("var"), wo]], st3o);
  const sum_2 = head(sumr);
  const sok = xaAirLEmit1("fsk", "b1", (al_truthy(allowZeroSumP) ? "l.ge" : "l.gt"), [[sym("var"), sum_2], [sym("imm-i"), 0n]], tail(sumr));
  const bfast = xaAirLFreshBlk("fff_", tail(sok));
  const st4 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(sok)], [sym("blk-ref"), head(bfast), null], [sym("blk-ref"), bCold, null]],
    null,
    null
  ), tail(bfast));
  return cons(sum_2, xaAirLOpenBlk(head(bfast), null, null, st4));
}

/**
 * Guard an inline FFI write value as a fixnum (and in `[0..255]` when `u8-p` is true), branching to
 * `b-cold` on failure and returning `(wv . st)` in the open fast block.
 */
export function xaAirLEmitFfiValGuard(vv: unknown, u8P: unknown, bCold: unknown, st: unknown): unknown {
  const wvr = xaAirLEmit1("fvw", "i64", "l.val.bits", [[sym("var"), vv]], st);
  const wv = head(wvr);
  const vtg = xaAirLEmit1("fvt", "i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7n]], tail(wvr));
  const vfix = xaAirLEmit1("fvf", "b1", "l.eq", [[sym("var"), head(vtg)], [sym("imm-i"), 0n]], tail(vtg));
  const bv1 = xaAirLFreshBlk("ffv_", tail(vfix));
  const st1 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(vfix)], [sym("blk-ref"), head(bv1), null], [sym("blk-ref"), bCold, null]],
    null,
    null
  ), tail(bv1));
  const st1o = xaAirLOpenBlk(head(bv1), null, null, st1);
  if ((u8P === null)) {
    return cons(wv, st1o);
  } else {
    const vok = xaAirLEmit1("fvu", "b1", "l.ule", [[sym("var"), wv], [sym("imm-i"), 2040n]], st1o);
    const bv2 = xaAirLFreshBlk("ffb_", tail(vok));
    const st2 = xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(vok)], [sym("blk-ref"), head(bv2), null], [sym("blk-ref"), bCold, null]],
      null,
      null
    ), tail(bv2));
    return cons(wv, xaAirLOpenBlk(head(bv2), null, null, st2));
  }
}

/** Emit the cold `call.rt` fallback block for an inline scalar FFI op and open `b-join` with its `val` result. */
export function xaAirLEmitFfiColdJoin(rtName: unknown, vnames: unknown, bCold: unknown, bJoin: unknown, st: unknown): unknown {
  const stc = xaAirLOpenBlk(bCold, null, ["cold"], st);
  const cargs = cons([sym("imm-sym"), rtName], xaAirLMapVars(vnames, null));
  const cr = xaAirLEmit1Attrs("ffc", "val", "call.rt", cargs, [["cap", "ffi"]], stc);
  const st1 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(cr)]]]], null, null), tail(cr));
  const resr = xaAirLFreshVal("ffr_", st1);
  return cons(head(resr), xaAirLOpenBlk(bJoin, [[head(resr), "val", null]], null, tail(resr)));
}

/**
 * Lower scalar FFI builtins (`ffi-ptr-add`, `ffi-read/write-i64`, `ffi-read/write-u8`) to inline AIR-L fast paths,
 * using `call.rt rt_ffi_*` on edge cases and, for memory accesses, in a Tier-1 sandbox (its entry gate refuses).
 */
export function xaAirLEmitFfiScalar(rtName: unknown, vnames: unknown, st: unknown): unknown {
  const bc = xaAirLFreshBlk("ffcl_", st);
  const bj = xaAirLFreshBlk("ffjn_", tail(bc));
  const bCold = head(bc);
  const bJoin = head(bj);
  const st0 = (al_equal(rtName, "rt_ffi_ptr_add") ? tail(bj) : xaAirLEmitSb2Br(bCold, tail(bj)));
  const pv = nth(0n, vnames);
  const offv = nth(1n, vnames);
  if (al_equal(rtName, "rt_ffi_ptr_add")) {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, true, bCold, st0);
    const fwr = xaAirLEmit1Attrs("ffx", "val", "l.fix.word", [[sym("var"), head(gr)]], [["tag0", true]], tail(gr));
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(fwr)]]]], null, null), tail(fwr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  } else if (al_equal(rtName, "rt_ffi_read_i64")) {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, null, bCold, st0);
    const ptr = xaAirLEmitFfiAddrPtr(gr);
    const raw = xaAirLEmit1("ffv", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(ptr)], [sym("imm-i"), 0n]], tail(ptr));
    const sh = xaAirLEmit1("ffh", "i64", "l.shl", [[sym("var"), head(raw)], [sym("imm-i"), 3n]], tail(raw));
    const chk = xaAirLEmit1("ffk", "i64", "l.sar", [[sym("var"), head(sh)], [sym("imm-i"), 3n]], tail(sh));
    const fits = xaAirLEmit1("ffq", "b1", "l.eq", [[sym("var"), head(chk)], [sym("var"), head(raw)]], tail(chk));
    const bok = xaAirLFreshBlk("ffok_", tail(fits));
    const st1 = xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(fits)], [sym("blk-ref"), head(bok), null], [sym("blk-ref"), bCold, null]],
      null,
      null
    ), tail(bok));
    const fwr = xaAirLEmit1Attrs("ffx", "val", "l.fix.word", [[sym("var"), head(sh)]], [["tag0", true]], xaAirLOpenBlk(head(bok), null, null, st1));
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(fwr)]]]], null, null), tail(fwr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  } else if (al_equal(rtName, "rt_ffi_write_i64")) {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, null, bCold, st0);
    const vr = xaAirLEmitFfiValGuard(nth(2n, vnames), null, bCold, tail(gr));
    const ptr = xaAirLEmitFfiAddrPtr(cons(head(gr), tail(vr)));
    const iv = xaAirLEmit1("ffi", "i64", "l.sar", [[sym("var"), head(vr)], [sym("imm-i"), 3n]], tail(ptr));
    const sts = xaAirLEmit0("l.store", [[sym("imm-type"), "i64"], [sym("var"), head(ptr)], [sym("imm-i"), 0n], [sym("var"), head(iv)]], tail(iv));
    const nr = xaAirLEmitNil(sts);
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(nr)]]]], null, null), tail(nr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  } else if (al_equal(rtName, "rt_ffi_read_u8")) {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, null, bCold, st0);
    const ptr = xaAirLEmitFfiAddrPtr(gr);
    const br = xaAirLEmit1("ffb", "i8", "l.load", [[sym("imm-type"), "i8"], [sym("var"), head(ptr)], [sym("imm-i"), 0n]], tail(ptr));
    const zr = xaAirLEmit1("ffz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(br)]], tail(br));
    const sh = xaAirLEmit1("ffh", "i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3n]], tail(zr));
    const fwr = xaAirLEmit1Attrs("ffx", "val", "l.fix.word", [[sym("var"), head(sh)]], [["tag0", true]], tail(sh));
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(fwr)]]]], null, null), tail(fwr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  } else if (al_equal(rtName, "rt_ffi_write_f64")) {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, null, bCold, st0);
    const wvr = xaAirLEmit1("fvw", "i64", "l.val.bits", [[sym("var"), nth(2n, vnames)]], tail(gr));
    const vtg = xaAirLEmit1("fvt", "i64", "l.and", [[sym("var"), head(wvr)], [sym("imm-i"), 7n]], tail(wvr));
    const vok1 = xaAirLEmit1("fv1", "b1", "l.eq", [[sym("var"), head(vtg)], [sym("imm-i"), 5n]], tail(vtg));
    const bv1 = xaAirLFreshBlk("ffvf_", tail(vok1));
    const st1o = xaAirLOpenBlk(head(bv1), null, null, xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(vok1)], [sym("blk-ref"), head(bv1), null], [sym("blk-ref"), bCold, null]],
      null,
      null
    ), tail(bv1)));
    const hoff = xaAirLEmit1("fvo", "i64", "l.sub", [[sym("var"), head(wvr)], [sym("imm-i"), 5n]], st1o);
    const hp = xaAirLEmit1Attrs("fvhp", "ptr", "l.i64.to.ptr", [[sym("var"), head(hoff)]], [["cap", "ffi"]], tail(hoff));
    const hdr = xaAirLEmit1("fvh", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(hp)], [sym("imm-i"), 0n]], tail(hp));
    const sub = xaAirLEmit1("fvs", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248n]], tail(hdr));
    const vok2 = xaAirLEmit1("fv2", "b1", "l.eq", [[sym("var"), head(sub)], [sym("imm-i"), 216n]], tail(sub));
    const bv2 = xaAirLFreshBlk("ffvf2_", tail(vok2));
    const st2o = xaAirLOpenBlk(head(bv2), null, null, xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(vok2)], [sym("blk-ref"), head(bv2), null], [sym("blk-ref"), bCold, null]],
      null,
      null
    ), tail(bv2)));
    const payld = xaAirLEmit1("fvf", "f64", "l.load", [[sym("imm-type"), "f64"], [sym("var"), head(hp)], [sym("imm-i"), 8n]], st2o);
    const ptr = xaAirLEmitFfiAddrPtr(cons(head(gr), tail(payld)));
    const sts = xaAirLEmit0("l.store", [[sym("imm-type"), "f64"], [sym("var"), head(ptr)], [sym("imm-i"), 0n], [sym("var"), head(payld)]], tail(ptr));
    const nr = xaAirLEmitNil(sts);
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(nr)]]]], null, null), tail(nr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  } else {
    const gr = xaAirLEmitFfiAddrGuard(pv, offv, null, bCold, st0);
    const vr = xaAirLEmitFfiValGuard(nth(2n, vnames), true, bCold, tail(gr));
    const ptr = xaAirLEmitFfiAddrPtr(cons(head(gr), tail(vr)));
    const iv = xaAirLEmit1("ffi", "i64", "l.shr", [[sym("var"), head(vr)], [sym("imm-i"), 3n]], tail(ptr));
    const bv = xaAirLEmit1("ffb", "i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(iv)]], tail(iv));
    const sts = xaAirLEmit0("l.store", [[sym("imm-type"), "i8"], [sym("var"), head(ptr)], [sym("imm-i"), 0n], [sym("var"), head(bv)]], tail(bv));
    const nr = xaAirLEmitNil(sts);
    const stf = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), bJoin, [[sym("var"), head(nr)]]]], null, null), tail(nr));
    return xaAirLEmitFfiColdJoin(rtName, vnames, bCold, bJoin, stf);
  }
}

/**
 * Emit the AIR-H instruction or terminator for a planned primitive, raw-struct op, direct call, runtime
 * call, or closure call after all arguments are evaluated.
 */
export function xaAirLFinishArgs(tag: unknown, data: unknown, vnames: unknown, env: unknown, kstk: unknown, st: unknown): unknown {
  if (al_eq(tag, sym("values"))) {
    const inTail = nth(0n, data);
    const wantMv = nth(1n, data);
    return xaAirLReturn([sym("mv"), vnames], inTail, wantMv, kstk, st);
  } else if (al_eq(tag, sym("prim-h"))) {
    const r = xaAirLEmit1("v", "val", nth(0n, data), xaAirLMapVars(vnames, null), st);
    return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
  } else if (al_eq(tag, sym("prim-pair2"))) {
    const r1 = xaAirLEmit1("v", "val", nth(0n, data), [[sym("var"), head(vnames)]], st);
    const r2 = xaAirLEmit1("v", "val", nth(1n, data), [[sym("var"), head(r1)]], tail(r1));
    return xaAirLReturn([sym("ok"), head(r2)], nth(2n, data), nth(3n, data), kstk, tail(r2));
  } else if (al_eq(tag, sym("prim-null"))) {
    const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), head(vnames)]], st);
    const rb = xaAirLB1ToVal(head(rc), tail(rc));
    return xaAirLReturn([sym("ok"), head(rb)], nth(0n, data), nth(1n, data), kstk, tail(rb));
  } else if (al_eq(tag, sym("prim-is"))) {
    const rc = xaAirLEmit1("c", "b1", "h.is", [[sym("imm-kind"), nth(0n, data)], [sym("var"), head(vnames)]], st);
    const rb = xaAirLB1ToVal(head(rc), tail(rc));
    return xaAirLReturn([sym("ok"), head(rb)], nth(1n, data), nth(2n, data), kstk, tail(rb));
  } else if (al_eq(tag, sym("val-cmp"))) {
    const rc = xaAirLEmit1("c", "b1", nth(0n, data), xaAirLMapVars(vnames, null), st);
    const rb = xaAirLB1ToVal(head(rc), tail(rc));
    return xaAirLReturn([sym("ok"), head(rb)], nth(1n, data), nth(2n, data), kstk, tail(rb));
  } else if (al_eq(tag, sym("prim-add"))) {
    if ((vnames === null)) {
      const r = xaAirLEmitInt(0n, st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else if ((tail(vnames) === null)) {
      const rz = xaAirLEmitInt(0n, st);
      const r = xaAirLEmit1("v", "val", "h.add", [[sym("var"), head(vnames)], [sym("var"), head(rz)]], tail(rz));
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else {
      const r = xaAirLFoldArith("h.add", vnames, st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-sub"))) {
    if ((tail(vnames) === null)) {
      const rz = xaAirLEmitInt(0n, st);
      const r = xaAirLEmit1("v", "val", "h.sub", [[sym("var"), head(rz)], [sym("var"), head(vnames)]], tail(rz));
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else {
      const r = xaAirLFoldArith("h.sub", vnames, st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-mul"))) {
    if ((vnames === null)) {
      const r = xaAirLEmitInt(1n, st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else if ((tail(vnames) === null)) {
      const ro = xaAirLEmitInt(1n, st);
      const r = xaAirLEmit1("v", "val", "h.mul", [[sym("var"), head(vnames)], [sym("var"), head(ro)]], tail(ro));
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else {
      const r = xaAirLFoldArith("h.mul", vnames, st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-div"))) {
    const r = xaAirLFoldBinopLoop("h.div", head(vnames), tail(vnames), st);
    return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
  } else if (al_eq(tag, sym("prim-fxsub"))) {
    if ((tail(vnames) === null)) {
      const rz = xaAirLEmitInt(0n, st);
      const r = xaAirLEmit1("v", "val", "h.fx.sub", [[sym("var"), head(rz)], [sym("var"), head(vnames)]], tail(rz));
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else {
      const r = xaAirLEmit1("v", "val", "h.fx.sub", xaAirLMapVars(vnames, null), st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-list"))) {
    if ((vnames === null)) {
      const rn = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(rn)], nth(0n, data), nth(1n, data), kstk, tail(rn));
    } else {
      const rn = xaAirLEmitNil(st);
      const rl = xaAirLBuildListLoop(reverse(vnames), head(rn), tail(rn));
      return xaAirLReturn([sym("ok"), head(rl)], nth(0n, data), nth(1n, data), kstk, tail(rl));
    }
  } else if (al_eq(tag, sym("prim-cat"))) {
    if ((vnames === null)) {
      const r = xaAirLEmitStrConst("", st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    } else if ((tail(vnames) === null)) {
      const re = xaAirLEmitStrConst("", st);
      const rc = xaAirLEmit1("s", "val", "h.str.cat", [[sym("var"), head(vnames)], [sym("var"), head(re)]], tail(re));
      return xaAirLReturn([sym("ok"), head(rc)], nth(0n, data), nth(1n, data), kstk, tail(rc));
    } else {
      const r = xaAirLEmit1("v", "val", "h.str.cat", xaAirLMapVars(vnames, null), st);
      return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-map"))) {
    const rm = xaAirLEmit1("m", "val", "call.rt", [[sym("imm-sym"), "rt_b_make_map"]], st);
    const rp = xaAirLBuildMapLoop(vnames, head(rm), tail(rm));
    return xaAirLReturn([sym("ok"), head(rp)], nth(0n, data), nth(1n, data), kstk, tail(rp));
  } else if (al_eq(tag, sym("prim-call-rt"))) {
    const rtName = nth(0n, data);
    const cap = nth(1n, data);
    const inTail = nth(2n, data);
    const wantMv = nth(3n, data);
    const xattrs = xaAirLNthOrNil(data, 4n);
    const attrs = ((cap === null) ? xattrs : cons(["cap", cap], xattrs));
    const st1 = ((cap === null) ? st : xaAirLStAddCap(st, xaAirCapBit(cap)));
    const mvRtP = (
      al_equal(rtName, "rt_b_apply") ||
      (al_equal(rtName, "rt_b_funcall") || al_equal(rtName, "rt_ffi_f64_dot_norm_ptr"))
    );
    const rcnt = xaAirLStRetcnt(st1);
    const effMv0 = (
      (al_truthy(inTail) && (xaAirLRetcntCapacity(rcnt) > wantMv))
        ? xaAirLRetcntCapacity(rcnt)
        : wantMv
    );
    const effMv = ((al_equal(rtName, "rt_ffi_f64_dot_norm_ptr") && (effMv0 < 2n)) ? 2n : effMv0);
    const callArgs = cons([sym("imm-sym"), rtName], xaAirLMapVars(vnames, null));
    const tg = xaAirLTailRetguardKind(st1);
    const tgOk = (al_bool((tg === null)) || stringp(tg));
    if ((al_equal(rtName, "rt_b_funcall") && pairp(vnames) && (xaListLen(tail(vnames)) > 1030n))) {
      return xaAirLCont([sym("err"), "Too many call arguments (max 1030)"], kstk, st1);
    } else if ((al_equal(rtName, "rt_b_funcall") &&
      pairp(vnames) &&
      al_truthy(inTail) &&
      al_truthy(tgOk) &&
      (xaAirLStAdepth(st1) === 0n) &&
      (xaAirLStCstack(st1) === null))) {
      const a0 = ((cap === null) ? [["pure", true]] : null);
      const a1 = (stringp(tg) ? cons(["ret-guard", tg], a0) : a0);
      const st2 = xaAirLCloseBlk(xaAirMkTerm("tailcall.clo", xaAirLMapVars(vnames, null), null, a1), st1);
      return xaAirLCont([sym("term")], kstk, st2);
    } else if ((al_truthy(mvRtP) &&
      al_truthy(inTail) &&
      al_truthy(tgOk) &&
      (xaAirLStAdepth(st1) === 0n) &&
      (xaAirLStCstack(st1) === null))) {
      const a1 = (stringp(tg) ? cons(["ret-guard", tg], attrs) : attrs);
      const st2 = xaAirLCloseBlk(xaAirMkTerm("tailcall.rt", callArgs, null, a1), st1);
      return xaAirLCont([sym("term")], kstk, st2);
    } else if ((al_truthy(mvRtP) && (effMv > 8n))) {
      return xaAirLCont([sym("err"), "air-lower: call.rt exceeds max 8 return values"], kstk, st1);
    } else if ((al_truthy(mvRtP) && (effMv > 1n))) {
      const r = xaAirLEmitMv("r", effMv, "call.rt", callArgs, attrs, st1);
      return xaAirLReturn([sym("mv"), head(r), null, "call"], inTail, wantMv, kstk, tail(r));
    } else if (al_truthy(xaAirLFfiInlineP(rtName))) {
      const r = xaAirLEmitFfiScalar(rtName, vnames, st1);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else {
      const r = xaAirLEmit1Attrs("r", "val", "call.rt", callArgs, attrs, st1);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    }
  } else if (al_eq(tag, sym("prim-ffi-null-ptr"))) {
    const r = xaAirLEmitInt(0n, st);
    return xaAirLReturn([sym("ok"), head(r)], nth(0n, data), nth(1n, data), kstk, tail(r));
  } else if (al_eq(tag, sym("prim-ffi-ptr-null-p"))) {
    const rz = xaAirLEmitInt(0n, st);
    const rc = xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), head(vnames)], [sym("var"), head(rz)]], tail(rz));
    const rb = xaAirLB1ToVal(head(rc), tail(rc));
    return xaAirLReturn([sym("ok"), head(rb)], nth(0n, data), nth(1n, data), kstk, tail(rb));
  } else if (al_eq(tag, sym("call-ext"))) {
    const csym = nth(0n, data);
    const params = nth(1n, data);
    const rty = nth(2n, data);
    const inTail = nth(3n, data);
    const wantMv = nth(4n, data);
    const st0 = xaAirLEmitFfiSbGate(xaAirLStAddCap(st, 512n));
    const mr = xaAirLExtMarshalArgs(vnames, params, null, 0n, st0);
    const rawOps = nth(0n, mr);
    const cstrCnt = nth(1n, mr);
    const st1 = nth(2n, mr);
    const cargs = cons([sym("imm-sym"), csym], cons([sym("imm-i"), 0n], rawOps));
    const attrs = [["cap", "ffi"]];
    const cr = xaAirLExtEmitCall(rty, cargs, attrs, st1);
    const rawRet = head(cr);
    const st2 = xaAirLExtEmitCleanups(cstrCnt, tail(cr));
    const ur = xaAirLExtUnmarshalRet(rty, rawRet, st2);
    return xaAirLReturn([sym("ok"), head(ur)], inTail, wantMv, kstk, tail(ur));
  } else if (al_eq(tag, sym("prim-error"))) {
    if ((vnames === null)) {
      const rm = xaAirLEmitStrConst("error", st);
      const st1 = xaAirLCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "user"], [sym("var"), head(rm)]], null, null), tail(rm));
      return xaAirLCont([sym("term")], kstk, st1);
    } else {
      const st1 = xaAirLCloseBlk(xaAirMkTerm("trap", cons([sym("imm-sym"), "user"], xaAirLMapVars(vnames, null)), null, null), st);
      return xaAirLCont([sym("term")], kstk, st1);
    }
  } else if (al_eq(tag, sym("raw-f64-struct"))) {
    const r = xaAirLEmitRawF64Struct(nth(0n, data), vnames, st);
    return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
  } else if (al_eq(tag, sym("raw-i64-struct"))) {
    const r = xaAirLEmitRawI64Struct(nth(0n, data), vnames, st);
    return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
  } else if (al_eq(tag, sym("raw-f64-ref"))) {
    const ci = nth(0n, data);
    if (numberp(ci)) {
      const r = (
        al_truthy(nth(3n, data))
          ? xaAirLEmitRawKnownF64Ref(nth(0n, vnames), ci, st)
          : xaAirLEmitRawCheckedRef(120n, nth(0n, vnames), ci, st)
      );
      return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
    } else {
      const r = xaAirLEmit1("rr", "val", "call.rt", cons([sym("imm-sym"), "rt_b_vec_ref"], xaAirLMapVars(vnames, null)), st);
      return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("raw-i64-ref"))) {
    const ci = nth(0n, data);
    if (numberp(ci)) {
      const r = (
        al_truthy(nth(3n, data))
          ? xaAirLEmitRawKnownI64Ref(nth(0n, vnames), ci, st)
          : xaAirLEmitRawCheckedRef(152n, nth(0n, vnames), ci, st)
      );
      return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
    } else {
      const r = xaAirLEmit1("rr", "val", "call.rt", cons([sym("imm-sym"), "rt_b_vec_ref"], xaAirLMapVars(vnames, null)), st);
      return xaAirLReturn([sym("ok"), head(r)], nth(1n, data), nth(2n, data), kstk, tail(r));
    }
  } else if (al_eq(tag, sym("call-fn"))) {
    const fname = nth(0n, data);
    const retcnt = nth(1n, data);
    const fcaps = nth(2n, data);
    const inTail = nth(3n, data);
    const wantMv = nth(4n, data);
    const calleeRg = nth(5n, data);
    const rcc = nth(7n, data);
    const st00 = xaAirLStAddCap(st, fcaps);
    const effTail = (
      al_truthy(inTail)
        ? (al_bool((xaAirLStAdepth(st00) === 0n)) && al_bool((xaAirLStCstack(st00) === null)))
        : null
    );
    const hasRg = al_bool((!(al_truthy(xaAirLRetGuardsCoveredP(xaAirLStRetguards(st00), calleeRg)))));
    const selfTgt = xaAirLStSelftgt(st00);
    const selfP = (
      al_truthy(effTail)
        ? (al_equal(fname, xaAirLStFn(st00)) && al_bool((xaListLen(vnames) === xaAirLStArity(st00))))
        : null
    );
    const cvr = (
      ((rcc === null) || al_truthy(selfP))
        ? cons(xaAirLMapVars(vnames, null), st00)
        : xaAirLRccConvArgs(vnames, head(rcc), st00, null)
    );
    const vargs = head(cvr);
    const st0 = tail(cvr);
    const calleeRty = ((rcc === null) ? "val" : tail(rcc));
    const rtyOk = al_equal(calleeRty, xaAirLRccCurRty(st0));
    const tg = xaAirLTailRetguardKind(st0);
    if ((xaListLen(vnames) > 1030n)) {
      return xaAirLCont([sym("err"), "Too many call arguments (max 1030)"], kstk, st0);
    } else if ((retcnt > 8n)) {
      return xaAirLCont([sym("err"), ("air-lower: call exceeds max 8 return values calling " + fname)], kstk, st0);
    } else if (al_truthy(selfP)) {
      const pguards = xaAirLStPguards(st0);
      const pgr = ((pguards === null) ? cons(vnames, st0) : xaAirLApplyPguardsLoop(vnames, pguards, st0, null));
      const sr = (
        (rcc === null)
          ? cons(xaAirLMapVars(head(pgr), null), tail(pgr))
          : xaAirLRccConvArgs(head(pgr), head(rcc), tail(pgr), null)
      );
      const cvargs = head(sr);
      const __th_1 = tail(sr);
      const __th_2 = xaAirLStSetLoophdr(__th_1);
      const __th_3 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), selfTgt, cvargs]], null, null), __th_2);
      return xaAirLCont([sym("term")], kstk, __th_3);
    } else if ((al_truthy(effTail) &&
      (!al_truthy(hasRg)) &&
      al_truthy(rtyOk) &&
      ((retcnt === xaAirLStRetcnt(st0)) ||
        ((retcnt >= 0n) && ((xaAirLStRetcnt(st0) < 0n) || (retcnt <= xaAirLStRetcnt(st0))))))) {
      const st1 = xaAirLCloseBlk(xaAirMkTerm("tailcall", cons([sym("imm-sym"), fname], vargs), null, null), st0);
      return xaAirLCont([sym("term")], kstk, st1);
    } else if ((al_truthy(effTail) && stringp(tg) && al_truthy(rtyOk))) {
      const st1 = xaAirLCloseBlk(xaAirMkTerm("tailcall", cons([sym("imm-sym"), fname], vargs), null, [["ret-guard", tg]]), st0);
      return xaAirLCont([sym("term")], kstk, st1);
    } else if ((retcnt === 0n)) {
      const st1 = xaAirLEmit0("call", cons([sym("imm-sym"), fname], vargs), st0);
      return xaAirLReturn([sym("mv"), null], inTail, wantMv, kstk, st1);
    } else if (((retcnt === 1n) && al_equal(calleeRty, "f64"))) {
      const r = xaAirLEmit1("rf", "f64", "call", cons([sym("imm-sym"), fname], vargs), st0);
      const b = xaAirLEmit1Facts("r", "val", "h.f64.box", [[sym("var"), head(r)]], [["kind", "f64"]], tail(r));
      return xaAirLReturn([sym("ok"), head(b)], inTail, wantMv, kstk, tail(b));
    } else if ((retcnt === 1n)) {
      const rg0 = ((pairp(calleeRg) && (tail(calleeRg) === null)) ? head(calleeRg) : null);
      const rfact = (stringp(rg0) ? (al_equal(rg0, "fix") ? "fix" : (al_truthy(xaAirLGkIntP(rg0)) ? null : ((!(xaAirKindInfo(rg0) === null)) ? ["kind", rg0] : null))) : (pairp(rg0) ? ((al_eq(head(rg0), sym("tup")) ||
        al_eq(head(rg0), sym("struct")) ||
        al_eq(head(rg0), sym("adt")) ||
        al_eq(head(rg0), sym("pvec"))) ? ["kind", "vec"] : (al_eq(head(rg0), sym("tvec")) ? ["kind", nth(1n, rg0)] : (al_eq(head(rg0), sym("raw-f64-struct")) ? ["kind", "raw-f64-struct"] : (al_eq(head(rg0), sym("raw-i64-struct")) ? ["kind", "raw-i64-struct"] : null)))) : null));
      const r = (
        (rfact === null)
          ? xaAirLEmit1("r", "val", "call", cons([sym("imm-sym"), fname], vargs), st0)
          : xaAirLEmit1Facts("r", "val", "call", cons([sym("imm-sym"), fname], vargs), [rfact], st0)
      );
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else {
      const r = xaAirLEmitMv("r", xaAirLRetcntCapacity(retcnt), "call", cons([sym("imm-sym"), fname], vargs), ((al_truthy(nth(6n, data)) && (retcnt >= 2n)) ? [["mv-exact", true]] : null), st0);
      return xaAirLReturn([sym("mv"), head(r), null, ((retcnt < 0n) ? "call" : null)], inTail, wantMv, kstk, tail(r));
    }
  } else {
    const inTail = nth(0n, data);
    const wantMv = nth(1n, data);
    const pureOk = xaAirLPureCloOkP(st);
    const st0 = (al_truthy(pureOk) ? st : xaAirLStAddCap(st, 256n));
    const effTail = (
      al_truthy(inTail)
        ? (al_bool((xaAirLStAdepth(st0) === 0n)) && al_bool((xaAirLStCstack(st0) === null)))
        : null
    );
    const tg = xaAirLTailRetguardKind(st0);
    const vargs = xaAirLMapVars(vnames, null);
    const cattrs = xaAirLCloCallAttrs(st0);
    if ((pairp(vnames) && (xaListLen(tail(vnames)) > 1030n))) {
      return xaAirLCont([sym("err"), "Too many call arguments (max 1030)"], kstk, st0);
    } else if ((wantMv > 8n)) {
      return xaAirLCont([sym("err"), "air-lower: h.mv.call exceeds max 8 return values"], kstk, st0);
    } else if ((al_truthy(effTail) && ((tg === null) || stringp(tg)))) {
      const tattrs = (stringp(tg) ? cons(["ret-guard", tg], cattrs) : cattrs);
      const st1 = xaAirLCloseBlk(xaAirMkTerm("tailcall.clo", vargs, null, tattrs), st0);
      return xaAirLCont([sym("term")], kstk, st1);
    } else if ((wantMv > 1n)) {
      const r = xaAirLEmitMv("r", wantMv, "h.mv.call", vargs, cattrs, st0);
      return xaAirLReturn([sym("mv"), head(r), null, "call"], inTail, wantMv, kstk, tail(r));
    } else {
      const r = xaAirLEmit1Attrs("r", "val", "call.clo", vargs, cattrs, st0);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    }
  }
}

/**
 * Evaluate call argument expressions left-to-right via the continuation stack and append pre-evaluated
 * trailing values (used by `->>`).
 */
export function xaAirLEvalArgsLast(exprs: unknown, lastVs: unknown, env: unknown, tag: unknown, data: unknown, kstk: unknown, st: unknown): unknown {
  if ((exprs === null)) {
    return xaAirLFinishArgs(tag, data, lastVs, env, kstk, st);
  } else {
    return xaAirLEval(head(exprs), env, null, 1n, cons([sym("args-next"), tail(exprs), env, null, tag, data, lastVs], kstk), st);
  }
}

/** Evaluate call argument expressions left-to-right before dispatching to `xa-air-l-finish-args`. */
export function xaAirLEvalArgs(exprs: unknown, env: unknown, tag: unknown, data: unknown, kstk: unknown, st: unknown): unknown {
  return xaAirLEvalArgsLast(exprs, null, env, tag, data, kstk, st);
}

/**
 * Check whether a symbol passed as the callee to `apply`/`funcall` resolves to a statically known user
 * function or non-higher-order builtin whose exact capabilities are verified directly on `h.clo.new`.
 */
export function xaAirLDirectCalleeSymP(s: unknown, env: unknown, fnSigs: unknown): unknown {
  if (((!symbolp(s)) || al_eq(s, true))) {
    return null;
  } else {
    const raw = symbolToString(s);
    const isAlias = xaBiAliasP(raw);
    const nm = (al_truthy(isAlias) ? xaBiName(raw) : raw);
    if (al_truthy(isAlias)) {
      return (al_truthy(xaAirLBuiltinSymP(nm)) ? al_bool((xaFncapHoKind(nm) === null)) : null);
    } else if (al_truthy(xaSbHasP(nm, env))) {
      return null;
    } else if (al_truthy(xaSbHasP(nm, fnSigs))) {
      return true;
    } else if (al_truthy(xaAirLBuiltinSymP(nm))) {
      return al_bool((xaFncapHoKind(nm) === null));
    } else {
      return null;
    }
  }
}

/**
 * Check whether a `funcall`/`apply` callee expression is a statically known non-HO symbol or unshadowed inline
 * `lambda` whose capabilities are checked directly on its `h.clo.new`.
 */
export function xaAirLDirectCalleeP(s: unknown, env: unknown, fnSigs: unknown): unknown {
  return al_or(
    xaAirLDirectCalleeSymP(s, env, fnSigs),
    () => (
      pairp(s)
        ? (
          al_truthy(xaAirProperListP(s))
            ? (
              al_truthy(xaAirLSymEq(head(s), "lambda"))
                ? (pairp(tail(s)) ? xaAirLKwFreeP("lambda", env, fnSigs) : null)
                : null
            )
            : null
        )
        : null
    )
  );
}

/** Format a compile-time call arity mismatch error. */
export function xaAirLArityErr(name: unknown, lo: unknown, hi: unknown, argc: unknown): unknown {
  return xaAirErr(("Arity mismatch: " + (name + (" expects " + (((lo === hi) ? (numberToString(lo) + ((lo === 1n) ? " argument" : " arguments")) : ((hi < 0n) ? ("at least " + (numberToString(lo) + ((lo === 1n) ? " argument" : " arguments"))) : (numberToString(lo) + (" to " + (numberToString(hi) + " arguments"))))) + (", got " + numberToString(argc)))))));
}

/** Validate arity and select the AIR-H lowering plan (tag + metadata) for a builtin or runtime primitive call. */
export function xaAirLPlanBuiltinOpts(fnName: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, pureCloOk: unknown): unknown {
  if ((al_equal(fnName, "not") || al_equal(fnName, "null"))) {
    if ((!(argc === 1n))) {
      return xaAirLArityErr(fnName, 1n, 1n, argc);
    } else {
      return xaAirOk([sym("prim-null"), [inTail, wantMv]]);
    }
  } else if ((!(xaAirLPredKind(fnName) === null))) {
    if ((!(argc === 1n))) {
      return xaAirLArityErr(fnName, 1n, 1n, argc);
    } else {
      return xaAirOk([sym("prim-is"), [xaAirLPredKind(fnName), inTail, wantMv]]);
    }
  } else if ((!(xaAirLCmpOp(fnName) === null))) {
    if ((!(argc === 2n))) {
      return xaAirLArityErr(fnName, 2n, 2n, argc);
    } else {
      return xaAirOk([sym("val-cmp"), [xaAirLCmpOp(fnName), inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "+")) {
    return xaAirOk([sym("prim-add"), [inTail, wantMv]]);
  } else if (al_equal(fnName, "-")) {
    if ((argc === 0n)) {
      return xaAirLArityErr(fnName, 1n, -1n, argc);
    } else {
      return xaAirOk([sym("prim-sub"), [inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "*")) {
    return xaAirOk([sym("prim-mul"), [inTail, wantMv]]);
  } else if (al_equal(fnName, "/")) {
    if ((!(argc === 2n))) {
      return xaAirLArityErr(fnName, 2n, 2n, argc);
    } else {
      return xaAirOk([sym("prim-div"), [inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "fx-")) {
    if (((argc < 1n) || (argc > 2n))) {
      return xaAirLArityErr(fnName, 1n, 2n, argc);
    } else {
      return xaAirOk([sym("prim-fxsub"), [inTail, wantMv]]);
    }
  } else if ((!(xaAirLUnaryHOp(fnName) === null))) {
    if ((!(argc === 1n))) {
      return xaAirLArityErr(fnName, 1n, 1n, argc);
    } else {
      return xaAirOk([sym("prim-h"), [xaAirLUnaryHOp(fnName), inTail, wantMv]]);
    }
  } else if ((!(xaAirLCompoundPairOps(fnName) === null))) {
    if ((!(argc === 1n))) {
      return xaAirLArityErr(fnName, 1n, 1n, argc);
    } else {
      const ops = xaAirLCompoundPairOps(fnName);
      return xaAirOk([sym("prim-pair2"), [head(ops), tail(ops), inTail, wantMv]]);
    }
  } else if ((!(xaAirLBinaryHOp(fnName) === null))) {
    if ((!(argc === 2n))) {
      return xaAirLArityErr(fnName, 2n, 2n, argc);
    } else {
      return xaAirOk([sym("prim-h"), [xaAirLBinaryHOp(fnName), inTail, wantMv]]);
    }
  } else if ((!(xaAirLTernaryHOp(fnName) === null))) {
    if ((!(argc === 3n))) {
      return xaAirLArityErr(fnName, 3n, 3n, argc);
    } else {
      return xaAirOk([sym("prim-h"), [xaAirLTernaryHOp(fnName), inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "list")) {
    return xaAirOk([sym("prim-list"), [inTail, wantMv]]);
  } else if (al_equal(fnName, "vec")) {
    return xaAirOk([sym("prim-h"), ["h.vec.new", inTail, wantMv]]);
  } else if ((al_equal(fnName, "cat") || al_equal(fnName, "string-append"))) {
    return xaAirOk([sym("prim-cat"), [inTail, wantMv]]);
  } else if (al_equal(fnName, "map")) {
    if ((!(al_mod(argc, 2n) === 0n))) {
      return xaAirErr("air-lower: map literal requires even number of args");
    } else {
      return xaAirOk([sym("prim-map"), [inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "ffi-null-ptr")) {
    if ((!(argc === 0n))) {
      return xaAirLArityErr(fnName, 0n, 0n, argc);
    } else {
      return xaAirOk([sym("prim-ffi-null-ptr"), [inTail, wantMv]]);
    }
  } else if (al_equal(fnName, "ffi-ptr-null?")) {
    if ((!(argc === 1n))) {
      return xaAirLArityErr(fnName, 1n, 1n, argc);
    } else {
      return xaAirOk([sym("prim-ffi-ptr-null-p"), [inTail, wantMv]]);
    }
  } else if ((al_equal(fnName, "error") || al_equal(fnName, "__xa_contract_fail"))) {
    return xaAirOk([sym("prim-error"), null]);
  } else if ((!(xaAirLRtBuiltin(fnName) === null))) {
    const bi = xaAirLRtBuiltin(fnName);
    const mn = nth(0n, bi);
    const mx = nth(1n, bi);
    const rtn = nth(2n, bi);
    const cap0 = (al_truthy(xaOpStdioFdCallP(fnName, args)) ? "io" : nth(3n, bi));
    const cap = (
      (al_equal(cap0, "dyn") &&
        (al_truthy(pureCloOk) ||
          (pairp(args) && al_truthy(xaAirLDirectCalleeP(head(args), env, fnSigs)))))
        ? null
        : cap0
    );
    if (((argc < mn) || ((mx >= 0n) && (argc > mx)))) {
      return xaAirLArityErr(fnName, mn, mx, argc);
    } else if ((al_equal(rtn, "rt_b_funcall") && (al_wrap((argc - 1n)) > 1030n))) {
      return xaAirErr("Too many call arguments (max 1030)");
    } else {
      return xaAirOk([sym("prim-call-rt"), [rtn, cap, inTail, wantMv]]);
    }
  } else {
    if ((xaBuiltinInfo(fnName) === null)) {
      return xaAirErr(("Unbound variable: " + fnName));
    } else {
      return xaAirErr(("air-lower: unknown function " + fnName));
    }
  }
}

/** Plan a builtin call with `pure-clo-ok` disabled. */
export function xaAirLPlanBuiltin(fnName: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown): unknown {
  return xaAirLPlanBuiltinOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, null);
}

/**
 * Resolve a symbol call following Lisp-1 precedence: `__xa_b_` aliases, lexical bindings (closure call),
 * user functions, then builtins.
 */
export function xaAirLPlanCallOpts(fnName: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, pureCloOk: unknown): unknown {
  if (al_truthy(xaBiAliasP(fnName))) {
    return xaAirLPlanBuiltinOpts(xaBiName(fnName), argc, args, env, fnSigs, inTail, wantMv, pureCloOk);
  } else if (al_truthy(xaSbHasP(fnName, env))) {
    if ((argc > 1030n)) {
      return xaAirErr("Too many call arguments (max 1030)");
    } else {
      return xaAirOk([sym("call-clo-sym"), [inTail, wantMv]]);
    }
  } else if (al_truthy(xaSbHasP(fnName, fnSigs))) {
    const sig = xaSbGetVal(fnName, fnSigs);
    const arity = nth(0n, sig);
    const retcnt = nth(1n, sig);
    const fcaps = nth(2n, sig);
    if ((!(argc === arity))) {
      return xaAirLArityErr(fnName, arity, arity, argc);
    } else if (((xaListLen(sig) > 6n) && al_eq(nth(6n, sig), sym("extern-c")))) {
      return xaAirOk([sym("call-ext"), [nth(7n, sig), nth(8n, sig), nth(9n, sig), inTail, wantMv]]);
    } else if ((argc > 1030n)) {
      return xaAirErr("Too many call arguments (max 1030)");
    } else {
      return xaAirOk(
        [
          sym("call-fn"),
          [
            fnName,
            retcnt,
            fcaps,
            inTail,
            wantMv,
            nth(3n, sig),
            nth(4n, sig),
            ((xaListLen(sig) > 5n) ? nth(5n, sig) : null)
          ]
        ]
      );
    }
  } else if ((al_equal(fnName, "t") || al_equal(fnName, "nil"))) {
    if ((argc > 1030n)) {
      return xaAirErr("Too many call arguments (max 1030)");
    } else {
      return xaAirOk([sym("call-clo-sym"), [inTail, wantMv]]);
    }
  } else {
    return xaAirLPlanBuiltinOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, pureCloOk);
  }
}

/** Plan a symbol call with `pure-clo-ok` disabled. */
export function xaAirLPlanCall(fnName: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown): unknown {
  return xaAirLPlanCallOpts(fnName, argc, args, env, fnSigs, inTail, wantMv, null);
}

/**
 * Lower one `->>` pipeline step by planning the step callee with the threaded value appended as its
 * final argument.
 */
export function xaAirLEvalThreadStep(step: unknown, lastV: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  const hd = (symbolp(step) ? step : head(step));
  const explicitArgs = (symbolp(step) ? null : tail(step));
  const argc = al_wrap((xaListLen(explicitArgs) + 1n));
  if ((!symbolp(hd))) {
    return xaAirLEvalArgsLast(cons(hd, explicitArgs), [lastV], env, sym("call-clo"), [inTail, wantMv], kstk, st);
  } else {
    const fnName = symbolToString(hd);
    const pr = xaAirLPlanCallOpts(fnName, argc, explicitArgs, env, xaAirLStFnsigs(st), inTail, wantMv, xaAirLPureCloOkP(st));
    if (al_truthy(xaAirErrP(pr))) {
      return xaAirLCont([sym("err"), tail(pr)], kstk, st);
    } else {
      const plan = tail(pr);
      const tag = nth(0n, plan);
      const data = nth(1n, plan);
      if (al_eq(tag, sym("call-clo-sym"))) {
        return xaAirLEvalArgsLast(cons(hd, explicitArgs), [lastV], env, sym("call-clo"), data, kstk, st);
      } else {
        return xaAirLEvalArgsLast(explicitArgs, [lastV], env, tag, data, kstk, st);
      }
    }
  }
}

/**
 * Push all elements of a list onto an iterative AST scan worklist, optionally pairing each with an extra
 * tag/context.
 */
export function xaAirLPushListItems(xs: unknown, itemTag: unknown, extra: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirLPushListItems(tail(xs), itemTag, extra, cons(((itemTag === null) ? head(xs) : [head(xs), extra]), acc));
  }
}

/** Queue only potential assignment-containing children, preserving the scanner's visit order. */
// local
function xaAirLPushSetqForms(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const e = head(xs);
    return xaAirLPushSetqForms(tail(xs), (pairp(e) ? cons(e, acc) : acc));
  }
}

/** Queue all `cond` clause test and body forms onto the `__xa_setq` scanner worklist. */
export function xaAirLPushCondScan(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCondScan(tail(cls), acc);
    } else {
      return xaAirLPushCondScan(tail(cls), xaAirLPushSetqForms(cl, acc));
    }
  }
}

/** Queue all `case` clause body forms onto the `__xa_setq` scanner worklist. */
export function xaAirLPushCaseScan(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCaseScan(tail(cls), acc);
    } else {
      return xaAirLPushCaseScan(tail(cls), xaAirLPushSetqForms(tail(cl), acc));
    }
  }
}

/** Find `__xa_setq` targets without descending into quoted data or nested lambdas. */
export function xaAirLScanSetqLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!(pairp(e) && al_truthy(xaAirProperListP(e))))) {
      return xaAirLScanSetqLoop(rem, acc);
    } else if ((!symbolp(head(e)))) {
      return xaAirLScanSetqLoop(xaAirLPushSetqForms(e, rem), acc);
    } else {
      const hn = head(e);
      const args = tail(e);
      if ((al_eq(hn, sym("quote")) || al_eq(hn, sym("lambda")) || al_eq(hn, sym("__xa_vec_lit")))) {
        return xaAirLScanSetqLoop(rem, acc);
      } else if (al_eq(hn, sym("__xa_setq"))) {
        const nm = ((pairp(args) && symbolp(head(args))) ? symbolToString(head(args)) : null);
        const nacc = ((nm === null) ? acc : xaSbPut(nm, true, acc));
        const rhs = nth(1n, args);
        return xaAirLScanSetqLoop((pairp(rhs) ? cons(rhs, rem) : rem), nacc);
      } else if (al_eq(hn, sym("case"))) {
        const tail_2 = xaAirLPushCaseScan(tail(args), rem);
        return xaAirLScanSetqLoop((pairp(head(args)) ? cons(head(args), tail_2) : tail_2), acc);
      } else if (al_eq(hn, sym("cond"))) {
        return xaAirLScanSetqLoop(xaAirLPushCondScan(args, rem), acc);
      } else {
        return xaAirLScanSetqLoop(xaAirLPushSetqForms(args, rem), acc);
      }
    }
  }
}

/** Pre-scan a function or lambda body (which may be entirely immutable) for `__xa_setq` targets. */
export function xaAirLScanSetqNames(body: unknown): unknown {
  return xaAirLScanSetqLoop(body, null);
}

/** Push every expression in a list onto a scope-aware AST worklist paired with the current bound-names set. */
export function xaAirLPushBoundAll(xs: unknown, bnd: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirLPushBoundAll(tail(xs), bnd, cons([head(xs), bnd], acc));
  }
}

/**
 * Queue `let`/`let*` RHS expressions with their active bound-name set and return the extended sequential
 * binding set.
 */
export function xaAirLPushLetBnd(bs: unknown, seqP: unknown, bnd: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return cons(bnd, acc);
  } else {
    const bn = xaAirLLetBindName(head(bs));
    if ((bn === null)) {
      return xaAirLPushLetBnd(tail(bs), seqP, bnd, acc);
    } else {
      const s1 = cons([nth(1n, bn), bnd], acc);
      const nb = (al_truthy(seqP) ? xaSbPut(head(bn), true, bnd) : bnd);
      return xaAirLPushLetBnd(tail(bs), seqP, nb, s1);
    }
  }
}

/** Queue `cond` clause test and body forms paired with the current lexical bound-name set. */
export function xaAirLPushCondBnd(cls: unknown, bnd: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCondBnd(tail(cls), bnd, acc);
    } else {
      return xaAirLPushCondBnd(tail(cls), bnd, xaAirLPushBoundAll(tail(cl), bnd, cons([head(cl), bnd], acc)));
    }
  }
}

/** Queue `case` clause body forms paired with the current lexical bound-name set. */
export function xaAirLPushCaseBnd(cls: unknown, bnd: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirLPushCaseBnd(tail(cls), bnd, acc);
    } else {
      return xaAirLPushCaseBnd(tail(cls), bnd, xaAirLPushBoundAll(tail(cl), bnd, acc));
    }
  }
}

/** Walk expressions tracking lexical shadowing to find outer mutable-variable keys written by `__xa_setq`. */
export function xaAirLCollectMkeysLoop(stk: unknown, env: unknown, seen: unknown, accRev: unknown): unknown {
  if ((stk === null)) {
    return reverse(accRev);
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = nth(0n, it);
    const bnd = nth(1n, it);
    if ((!(pairp(e) && al_truthy(xaAirProperListP(e))))) {
      return xaAirLCollectMkeysLoop(rem, env, seen, accRev);
    } else if ((!symbolp(head(e)))) {
      return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(e, bnd, rem), env, seen, accRev);
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "lambda") || al_equal(hn, "__xa_vec_lit"))) {
        return xaAirLCollectMkeysLoop(rem, env, seen, accRev);
      } else if (al_equal(hn, "__xa_setq")) {
        const nm = ((pairp(args) && symbolp(head(args))) ? symbolToString(head(args)) : null);
        const vh = (((!(nm === null)) && (xaSbHasP(nm, bnd) === null)) ? xaSbGetVal(nm, env) : null);
        const mkey = ((pairp(vh) && al_eq(head(vh), sym("mut"))) ? nth(1n, vh) : null);
        const addP = (al_bool((!(mkey === null))) && al_bool((xaSbHasP(mkey, seen) === null)));
        const nseen = (al_truthy(addP) ? xaSbPut(mkey, true, seen) : seen);
        const nacc = (al_truthy(addP) ? cons(mkey, accRev) : accRev);
        const nstk = (pairp(tail(args)) ? cons([nth(1n, args), bnd], rem) : rem);
        return xaAirLCollectMkeysLoop(nstk, env, nseen, nacc);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLCollectMkeysLoop(rem, env, seen, accRev);
        } else {
          const seqP = al_equal(hn, "let*");
          const pr = xaAirLPushLetBnd(head(args), seqP, bnd, rem);
          const nbnd = (al_truthy(seqP) ? head(pr) : xaAirLBindLetNames(head(args), bnd));
          return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(tail(args), nbnd, tail(pr)), env, seen, accRev);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((args === null) || (tail(args) === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLCollectMkeysLoop(rem, env, seen, accRev);
        } else {
          const nbnd = xaAirLBindSymNames(head(args), bnd);
          const s1 = cons([nth(1n, args), bnd], rem);
          return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(tail(tail(args)), nbnd, s1), env, seen, accRev);
        }
      } else if (al_equal(hn, "case")) {
        const nstk = (pairp(args) ? cons([head(args), bnd], xaAirLPushCaseBnd(tail(args), bnd, rem)) : rem);
        return xaAirLCollectMkeysLoop(nstk, env, seen, accRev);
      } else if (al_equal(hn, "cond")) {
        return xaAirLCollectMkeysLoop(xaAirLPushCondBnd(args, bnd, rem), env, seen, accRev);
      } else {
        return xaAirLCollectMkeysLoop(xaAirLPushBoundAll(args, bnd, rem), env, seen, accRev);
      }
    }
  }
}

/** Deduplicate and append mutable-variable keys while preserving first-seen order. */
export function xaAirLUnionMkeysLoop(xs: unknown, seen: unknown, accRev: unknown): unknown {
  if ((xs === null)) {
    return reverse(accRev);
  } else {
    const k = head(xs);
    if (al_truthy(xaSbHasP(k, seen))) {
      return xaAirLUnionMkeysLoop(tail(xs), seen, accRev);
    } else {
      return xaAirLUnionMkeysLoop(tail(xs), xaSbPut(k, true, seen), cons(k, accRev));
    }
  }
}

/** Collect the ordered union of outer mutable-variable keys and any keys mutated within a list of expressions. */
export function xaAirLCollectSetqMkeys(exprs: unknown, env: unknown, outerMkeys: unknown): unknown {
  const initStk = xaAirLPushBoundAll(exprs, new Map(), null);
  const found = xaAirLCollectMkeysLoop(initStk, env, new Map(), null);
  return xaAirLUnionMkeysLoop(found, new Map(), reverse(xaAirLUnionMkeysLoop(outerMkeys, new Map(), null)));
}

/**
 * Queue `->>` step symbols and subexpressions paired with the current lexical bound-name set for
 * free-variable analysis.
 */
export function xaAirLPushThreadBnd(steps: unknown, bnd: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return acc;
  } else {
    const s = head(steps);
    const s1 = (symbolp(s) ? cons([s, bnd], acc) : ((pairp(s) && al_truthy(xaAirProperListP(s))) ? xaAirLPushBoundAll(s, bnd, acc) : acc));
    return xaAirLPushThreadBnd(tail(steps), bnd, s1);
  }
}

/** Compute the ordered list of captured `(name . outer-ssa)` free variables referenced inside a `lambda` body. */
export function xaAirLFreeVarsLoop(stk: unknown, env: unknown, st: unknown, seen: unknown, accRev: unknown): unknown {
  if ((stk === null)) {
    return reverse(accRev);
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = nth(0n, it);
    const bnd = nth(1n, it);
    if (symbolp(e)) {
      const nm = symbolToString(e);
      if (((!al_truthy(xaBiAliasP(nm))) && (xaSbHasP(nm, bnd) === null) && (xaSbHasP(nm, seen) === null))) {
        const ev = xaSbGetVal(nm, env);
        if ((!(ev === null))) {
          const ssa = xaAirLLookupVar(ev, st);
          return xaAirLFreeVarsLoop(rem, env, st, xaSbPut(nm, true, seen), cons(cons(nm, ssa), accRev));
        } else {
          return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
        }
      } else {
        return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
      }
    } else if ((!(pairp(e) && al_truthy(xaAirProperListP(e))))) {
      return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
    } else if ((!symbolp(head(e)))) {
      return xaAirLFreeVarsLoop(xaAirLPushBoundAll(e, bnd, rem), env, st, seen, accRev);
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
      } else if (al_equal(hn, "lambda")) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
        } else {
          const pr = xaAirLParseParamsFull(head(args));
          if (al_truthy(xaAirErrP(pr))) {
            return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
          } else {
            const rns = nth(2n, tail(pr));
            const nbnd = xaAirLSeedParamNamesSet(rns, bnd);
            return xaAirLFreeVarsLoop(xaAirLPushBoundAll(tail(args), nbnd, rem), env, st, seen, accRev);
          }
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if (((args === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
        } else {
          const seqP = al_equal(hn, "let*");
          const pr = xaAirLPushLetBnd(head(args), seqP, bnd, rem);
          const nbnd = (al_truthy(seqP) ? head(pr) : xaAirLBindLetNames(head(args), bnd));
          return xaAirLFreeVarsLoop(xaAirLPushBoundAll(tail(args), nbnd, tail(pr)), env, st, seen, accRev);
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((args === null) || (tail(args) === null) || (!al_truthy(xaAirProperListP(head(args)))))) {
          return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
        } else {
          const nbnd = xaAirLBindSymNames(head(args), bnd);
          const s1 = cons([nth(1n, args), bnd], rem);
          return xaAirLFreeVarsLoop(xaAirLPushBoundAll(tail(tail(args)), nbnd, s1), env, st, seen, accRev);
        }
      } else if (al_equal(hn, "case")) {
        const nstk = (pairp(args) ? cons([head(args), bnd], xaAirLPushCaseBnd(tail(args), bnd, rem)) : rem);
        return xaAirLFreeVarsLoop(nstk, env, st, seen, accRev);
      } else if (al_equal(hn, "cond")) {
        return xaAirLFreeVarsLoop(xaAirLPushCondBnd(args, bnd, rem), env, st, seen, accRev);
      } else if (al_equal(hn, "->>")) {
        if ((args === null)) {
          return xaAirLFreeVarsLoop(rem, env, st, seen, accRev);
        } else {
          return xaAirLFreeVarsLoop(cons([head(args), bnd], xaAirLPushThreadBnd(tail(args), bnd, rem)), env, st, seen, accRev);
        }
      } else if ((al_truthy(xaAirLSpecialFormP(hn)) || al_truthy(xaBiAliasP(hn)))) {
        return xaAirLFreeVarsLoop(xaAirLPushBoundAll(args, bnd, rem), env, st, seen, accRev);
      } else {
        return xaAirLFreeVarsLoop(xaAirLPushBoundAll(e, bnd, rem), env, st, seen, accRev);
      }
    }
  }
}

/**
 * Seed a function or lambda entry environment from parameters, allocating mutable slots for any
 * parameter mutated by `__xa_setq`.
 */
export function xaAirLSeedParamEnvMut(params: unknown, rawPnames: unknown, env: unknown, used: unknown, st: unknown): unknown {
  if ((params === null)) {
    return [env, used, st];
  } else {
    const ssaNm = nth(0n, head(params));
    const rawNm = (pairp(rawPnames) ? head(rawPnames) : ssaNm);
    const br = xaAirLBindLex(rawNm, ssaNm, env, st);
    return xaAirLSeedParamEnvMut(tail(params), (pairp(rawPnames) ? tail(rawPnames) : null), head(br), xaSbPut(ssaNm, true, used), tail(br));
  }
}

/**
 * Bind post-guard `body_0` SSA block parameters back to source parameter names, creating mutable slots
 * where needed.
 */
export function xaAirLBindBodyParamsMut(rawPnames: unknown, bnames: unknown, env: unknown, bparamsAcc: unknown, st: unknown): unknown {
  if ((rawPnames === null)) {
    return [env, reverse(bparamsAcc), st];
  } else {
    const rawNm = head(rawPnames);
    const bnm = head(bnames);
    const br = xaAirLBindLex(rawNm, bnm, env, st);
    return xaAirLBindBodyParamsMut(tail(rawPnames), tail(bnames), head(br), cons([bnm, "val", null], bparamsAcc), tail(br));
  }
}

/**
 * Emit `l.load` instructions at offsets `36 + 8*i` from `l.clo.self` to unpack captured closure
 * variables into the lambda entry environment.
 */
export function xaAirLEmitLamCapsLoop(caps: unknown, selfClo: unknown, idx: unknown, env: unknown, st: unknown): unknown {
  if ((caps === null)) {
    return cons(env, st);
  } else {
    const origNm = head(head(caps));
    const off = al_wrap((36n + al_wrap((8n * idx))));
    const lr = xaAirLEmit1("cap", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), selfClo], [sym("imm-i"), off]], st);
    const br = xaAirLBindLex(origNm, head(lr), env, tail(lr));
    return xaAirLEmitLamCapsLoop(tail(caps), selfClo, al_wrap((idx + 1n)), head(br), tail(br));
  }
}

/** Mint a unique lifted lambda function name `__air_lam_<root>_<id>` avoiding collisions with existing signatures. */
export function xaAirLFreshLamName(rootFn: unknown, lamId: unknown, fnSigs: unknown): unknown {
  const cand = xaCat4("__air_lam_", rootFn, "_", numberToString(lamId));
  if ((xaSbHasP(cand, fnSigs) === null)) {
    return cons(cand, al_wrap((lamId + 1n)));
  } else {
    return xaAirLFreshLamName(rootFn, al_wrap((lamId + 1n)), fnSigs);
  }
}

/** Extract `(var <ssa>)` operands for captured outer values to pass into `h.clo.new`. */
export function xaAirLCapVarsLoop(caps: unknown, acc: unknown): unknown {
  if ((caps === null)) {
    return reverse(acc);
  } else {
    return xaAirLCapVarsLoop(tail(caps), cons([sym("var"), tail(head(caps))], acc));
  }
}

/**
 * Extract a compiler-injected leading `(__xa_lam_ret "<kind>")` return-guard directive from a lambda body,
 * returning `(cons kind-str remaining-body)` or `(cons nil body0)` when absent.
 */
export function xaAirLExtractLamRet(body0: unknown): unknown {
  if ((pairp(body0) && pairp(tail(body0)))) {
    const hd = head(body0);
    if ((pairp(hd) &&
      al_truthy(xaAirProperListP(hd)) &&
      (xaListLen(hd) === 2n) &&
      al_truthy(xaAirLSymEq(head(hd), "__xa_lam_ret")) &&
      stringp(nth(1n, hd)))) {
      return cons(nth(1n, hd), tail(body0));
    } else {
      return cons(null, body0);
    }
  } else {
    return cons(null, body0);
  }
}

/**
 * Lambda-lift an anonymous `(lambda params body...)` into a top-level AIR function, record it in module
 * state, and emit `h.clo.new` with its captures.
 */
export function xaAirLLowerLambda(pforms: unknown, body0: unknown, env: unknown, st: unknown): unknown {
  if ((!al_truthy(xaAirProperListP(pforms)))) {
    return cons(xaAirErr("air-lower: lambda params must be proper list"), st);
  } else {
    const pr = xaAirLParseParamsFull(pforms);
    if (al_truthy(xaAirErrP(pr))) {
      return cons(pr, st);
    } else {
      const pinfo = tail(pr);
      const params = nth(0n, pinfo);
      const pguards = nth(1n, pinfo);
      const rawPnames = nth(2n, pinfo);
      const lret = xaAirLExtractLamRet(body0);
      const lamRetGk = head(lret);
      const body = xaAirLStripContracts(tail(lret));
      if ((xaListLen(params) > 1030n)) {
        return cons(xaAirErr("air-lower: Too many function parameters (max 1030)"), st);
      } else if ((body === null)) {
        return cons(xaAirErr("air-lower: empty lambda body"), st);
      } else {
        const bnd0 = xaAirLSeedParamNamesSet(rawPnames, new Map());
        const caps = xaAirLFreeVarsLoop(xaAirLPushBoundAll(body, bnd0, null), env, st, new Map(), null);
        const fnSigs0 = xaAirLStFnsigs(st);
        const root0 = (() => {
          const rf = xaAirLStRootfn(st);
          if ((stringp(rf) && (al_len(rf) > 0n))) {
            return rf;
          } else {
            const cf = xaAirLStFn(st);
            if (stringp(cf)) {
              return cf;
            } else {
              return "fn";
            }
          }
        })();
        const lnr = xaAirLFreshLamName(root0, xaAirLStLamid(st), fnSigs0);
        const lamName = head(lnr);
        const nlamId = tail(lnr);
        const retcnt = (
          (!(lamRetGk === null))
            ? 1n
            : xaAirLInferFnRetcnt(body, xaAppendFast(rawPnames, caps), cons(fnSigs0, true))
        );
        const rguards = (
          ((lamRetGk === null) || al_equal(lamRetGk, "any"))
            ? null
            : (() => {
              const gk = xaAirLGuardKindSym(lamRetGk);
              if ((gk === null)) {
                return null;
              } else {
                return [gk];
              }
            })()
        );
        if ((retcnt > 8n)) {
          return cons(xaAirErr("values: more than 8 return values not supported"), st);
        } else {
          const hasPguards = xaAirLHasNonnilP(pguards);
          const selfTgt = (al_truthy(hasPguards) ? "body_0" : "entry");
          const sq = xaAirLScanSetqNames(body);
          const eu = xaAirLSeedParamEnv(params, new Map(), new Map());
          const used0 = tail(eu);
          const stLam1 = xaAirLStMkLam(st, lamName, xaListLen(params), retcnt, fnSigs0, rguards, selfTgt, (al_truthy(hasPguards) ? pguards : null), nlamId, sq, root0, used0);
          const stEnt0 = xaAirLOpenBlk("entry", params, null, stLam1);
          const capRes = (
            (caps === null)
              ? cons(new Map(), stEnt0)
              : (() => {
                const scr = xaAirLEmit1("sclo", "val", "l.clo.self", null, stEnt0);
                return xaAirLEmitLamCapsLoop(caps, head(scr), 0n, new Map(), tail(scr));
              })()
          );
          const env1 = head(capRes);
          const stEnt1 = tail(capRes);
          const prep = (
            (!al_truthy(hasPguards))
              ? (() => {
                const se = xaAirLSeedParamEnvMut(params, rawPnames, env1, used0, stEnt1);
                return cons(nth(0n, se), nth(2n, se));
              })()
              : (() => {
                const gr = xaAirLEmitParamGuardsLoop(params, pguards, stEnt1, null);
                const gvars = head(gr);
                const st1 = xaAirLCloseBlk(xaAirLJumpTerm("body_0", gvars, tail(gr)), tail(gr));
                const bvr = xaAirLFreshValsLoop("bp_", xaListLen(params), st1, null);
                const bpnames = head(bvr);
                const bpSpecs = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(bpnames, null), null);
                const st2 = xaAirLOpenBlkMut("body_0", bpSpecs, null, tail(bvr));
                const bb = xaAirLBindBodyParamsMut(rawPnames, bpnames, env1, null, st2);
                return cons(nth(0n, bb), nth(2n, bb));
              })()
          );
          const res = xaAirLEvalSeq(body, head(prep), true, xaAirLRetcntCapacity(retcnt), null, tail(prep));
          const vres = head(res);
          const stEnd = tail(res);
          if (al_eq(head(vres), sym("err"))) {
            return cons(xaAirErr(nth(1n, vres)), st);
          } else {
            const rawBlks = reverse(xaAirLStFblks(stEnd));
            const bi = xaAirLBuildBlksLoop(rawBlks, 0n, xaAirLStLoophdr(stEnd), selfTgt, null, new Map(), null, 0n, new Map());
            const rets = xaAirLNVals(xaAirLRetcntCapacity(retcnt), null);
            const lamCaps = xaAirLStRcaps(stEnd);
            const lamFn = xaAirMkFn(
              lamName,
              params,
              rets,
              0n,
              lamCaps,
              xaAirListToVec(nth(0n, bi)),
              nth(1n, bi),
              nth(2n, bi),
              nth(3n, bi),
              ((retcnt < 0n) ? ["var-results"] : null)
            );
            const fnSigs1 = xaSbPut(lamName, [xaListLen(params), retcnt, lamCaps, rguards], xaAirLStFnsigs(stEnd));
            const nlifted = cons(lamFn, xaAirLStLifted(stEnd));
            const stBack = xaAirLStRestoreLam(st, stEnd, fnSigs1, nlifted);
            const cattrs = xaAirLCapsAttrs(lamCaps);
            const stCap = xaAirLStAddCap(stBack, lamCaps);
            const cloArgs = cons([sym("imm-sym"), lamName], xaAirLCapVarsLoop(caps, null));
            const cr = xaAirLEmit1Attrs("clo", "val", "h.clo.new", cloArgs, cattrs, stCap);
            return cons(xaAirOk(head(cr)), tail(cr));
          }
        }
      }
    }
  }
}

/**
 * Unbox raw-f64-struct constructor fields: an `h.check` of kind `f64` (trapping with `type` like a field type guard;
 * dropped when the field is proven f64) then `h.f64.unbox`, which reuses the raw register of a same-block f64 result
 * whose box H->L lowering then elides.
 */
export function xaAirLUnboxF64Loop(vnames: unknown, st: unknown, acc: unknown): unknown {
  if ((vnames === null)) {
    return cons(reverse(acc), st);
  } else {
    const v = head(vnames);
    const cr = xaAirLEmit1("fc", "val", "h.check", [[sym("imm-kind"), "f64"], [sym("var"), v]], st);
    const ur = xaAirLEmit1("fu", "f64", "h.f64.unbox", [[sym("var"), head(cr)]], tail(cr));
    return xaAirLUnboxF64Loop(tail(vnames), tail(ur), cons(head(ur), acc));
  }
}

/**
 * Store unboxed `f64` or `i64` field values sequentially at byte offsets `16 + 8*i` of a freshly
 * allocated raw struct.
 */
export function xaAirLStoreRawFields(mty: unknown, p: unknown, uvars: unknown, idx: unknown, st: unknown): unknown {
  if ((uvars === null)) {
    return st;
  } else {
    const st1 = xaAirLEmit0("l.store", [
      [sym("imm-type"), mty],
      [sym("var"), p],
      [sym("imm-i"), al_wrap((16n + al_wrap((idx * 8n))))],
      [sym("var"), head(uvars)]
    ], st);
    return xaAirLStoreRawFields(mty, p, tail(uvars), al_wrap((idx + 1n)), st1);
  }
}

/** Strip an outer `(quote sym)` wrapper from a raw-struct tag argument if present. */
export function xaAirLUnwrapTagSym(tagQ: unknown): unknown {
  if ((pairp(tagQ) &&
    al_truthy(xaAirProperListP(tagQ)) &&
    al_truthy(xaAirLSymEq(head(tagQ), "quote")) &&
    pairp(tail(tagQ)))) {
    return nth(1n, tagQ);
  } else {
    return tagQ;
  }
}

/**
 * Lower `__xa_raw_f64_struct`: unbox f64 fields, allocate a subtag-120 object, store its tag and unboxed
 * fields, and tag as pointer 5.
 */
export function xaAirLEmitRawF64Struct(tagQ: unknown, vnames: unknown, st: unknown): unknown {
  const ur = xaAirLUnboxF64Loop(vnames, st, null);
  const uvars = head(ur);
  const st1 = tail(ur);
  const tr = xaAirLQuoteEval(xaAirLUnwrapTagSym(tagQ), st1);
  const tagV = head(tr);
  const st2 = tail(tr);
  const k = xaListLen(uvars);
  const totb = al_wrap((16n + al_wrap((k * 8n))));
  const hdr = al_wrap((al_wrap((totb * 256n)) + 120n));
  const pr = xaAirLEmit1("rs", "ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st2);
  const p = head(pr);
  const __th_1 = xaAirLEmit0("l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8n], [sym("var"), tagV]], tail(pr));
  const __th_2 = xaAirLStoreRawFields("f64", p, uvars, 0n, __th_1);
  return xaAirLEmit1("rfs", "val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5n]], __th_2);
}

/**
 * Emit inline fixnum-shift fast paths plus bignum `rt_val_to_raw_i64` / `trap i64` slow paths to unbox
 * raw-i64-struct fields.
 */
export function xaAirLUnboxI64Loop(vnames: unknown, st: unknown, acc: unknown): unknown {
  if ((vnames === null)) {
    return cons(reverse(acc), st);
  } else {
    const v = head(vnames);
    const wr = xaAirLEmit1("iw", "i64", "l.val.bits", [[sym("var"), v]], st);
    const w = head(wr);
    const tgr = xaAirLEmit1("itg", "i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7n]], tail(wr));
    const isf = xaAirLEmit1("ifx", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0n]], tail(tgr));
    const bf = xaAirLFreshBlk("rif_", tail(isf));
    const bs = xaAirLFreshBlk("ris_", tail(bf));
    const bd = xaAirLFreshBlk("rid_", tail(bs));
    const bt = xaAirLFreshBlk("rit_", tail(bd));
    const bb = xaAirLFreshBlk("rib_", tail(bt));
    const st1 = xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(isf)], [sym("blk-ref"), head(bf), null], [sym("blk-ref"), head(bs), null]],
      null,
      null
    ), tail(bb));
    const st2 = xaAirLOpenBlk(head(bf), null, null, st1);
    const rfr = xaAirLEmit1("irf", "i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3n]], st2);
    const st3 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bd), [[sym("var"), head(rfr)]]]], null, null), tail(rfr));
    const st4 = xaAirLOpenBlk(head(bs), null, ["cold"], st3);
    const is6 = xaAirLEmit1("ib6", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 6n]], st4);
    const st4a = xaAirLCloseBlk(xaAirMkTerm(
      "br",
      [[sym("var"), head(is6)], [sym("blk-ref"), head(bb), null], [sym("blk-ref"), head(bt), null]],
      null,
      null
    ), tail(is6));
    const st4b = xaAirLOpenBlk(head(bt), null, ["cold"], st4a);
    const st4c = xaAirLCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "i64"], [sym("var"), v]], null, null), st4b);
    const st4d = xaAirLOpenBlk(head(bb), null, ["cold"], st4c);
    const rsr = xaAirLEmit1("irs", "i64", "call.rt", [[sym("imm-sym"), "rt_val_to_raw_i64"], [sym("var"), v]], st4d);
    const st5 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bd), [[sym("var"), head(rsr)]]]], null, null), tail(rsr));
    const rvr = xaAirLFreshVal("iru_", st5);
    const st6 = xaAirLOpenBlk(head(bd), [[head(rvr), "i64", null]], null, tail(rvr));
    return xaAirLUnboxI64Loop(tail(vnames), st6, cons(head(rvr), acc));
  }
}

/**
 * Lower `__xa_raw_i64_struct`: unbox i64 fields, allocate a subtag-152 object, store its tag and unboxed
 * fields, and tag as pointer 5.
 */
export function xaAirLEmitRawI64Struct(tagQ: unknown, vnames: unknown, st: unknown): unknown {
  const ur = xaAirLUnboxI64Loop(vnames, st, null);
  const rvars = head(ur);
  const st1 = tail(ur);
  const tr = xaAirLQuoteEval(xaAirLUnwrapTagSym(tagQ), st1);
  const tagV = head(tr);
  const st2 = tail(tr);
  const k = xaListLen(rvars);
  const totb = al_wrap((16n + al_wrap((k * 8n))));
  const hdr = al_wrap((al_wrap((totb * 256n)) + 152n));
  const pr = xaAirLEmit1("rs", "ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st2);
  const p = head(pr);
  const __th_1 = xaAirLEmit0("l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8n], [sym("var"), tagV]], tail(pr));
  const __th_2 = xaAirLStoreRawFields("i64", p, rvars, 0n, __th_1);
  return xaAirLEmit1("ris", "val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5n]], __th_2);
}

/**
 * Lower constant-index `__xa_raw_f64_ref` on a raw f64 struct known to hold field `ci`: load the field and box it with
 * `h.f64.box` (elided by H->L lowering when only same-block f64 consumers use it).
 */
export function xaAirLEmitRawKnownF64Ref(objV: unknown, ci: unknown, st: unknown): unknown {
  const fvr = xaAirLEmit1("rfv", "f64", "l.load", [
    [sym("imm-type"), "f64"],
    [sym("var"), objV],
    [sym("imm-i"), al_wrap((11n + al_wrap((al_wrap((ci - 1n)) * 8n))))]
  ], st);
  return xaAirLEmit1("rfb", "val", "h.f64.box", [[sym("var"), head(fvr)]], tail(fvr));
}

/**
 * Lower constant-index `__xa_raw_i64_ref` on a raw i64 struct known to hold field `ci`: load the field and box it as a
 * fixnum, or as a bignum through cold `rt_i64_to_val` when it does not fit.
 */
export function xaAirLEmitRawKnownI64Ref(objV: unknown, ci: unknown, st: unknown): unknown {
  const rvr = xaAirLEmit1("rrv", "i64", "l.load", [
    [sym("imm-type"), "i64"],
    [sym("var"), objV],
    [sym("imm-i"), al_wrap((11n + al_wrap((al_wrap((ci - 1n)) * 8n))))]
  ], st);
  const rv = head(rvr);
  const shr = xaAirLFreshVal("rsh_", tail(rvr));
  const ovfr = xaAirLFreshVal("rov_", tail(shr));
  const st1 = xaAirLEmitInst(xaAirMkInst(
    [[head(shr), "i64"], [head(ovfr), "b1"]],
    "l.mul.ovf",
    [[sym("var"), rv], [sym("imm-i"), 8n]],
    null,
    null,
    null
  ), tail(ovfr));
  const bo = xaAirLFreshBlk("rso_", st1);
  const bv = xaAirLFreshBlk("rsv_", tail(bo));
  const bj = xaAirLFreshBlk("rsj_", tail(bv));
  const st2 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(ovfr)], [sym("blk-ref"), head(bv), null], [sym("blk-ref"), head(bo), null]],
    null,
    null
  ), tail(bj));
  const fwr = xaAirLEmit1("rfx", "val", "l.fix.word", [[sym("var"), head(shr)]], xaAirLOpenBlk(head(bo), null, null, st2));
  const st3 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(fwr)]]]], null, null), tail(fwr));
  const bvr = xaAirLEmit1("rbg", "val", "call.rt", [[sym("imm-sym"), "rt_i64_to_val"], [sym("var"), rv]], xaAirLOpenBlk(head(bv), null, ["cold"], st3));
  const st4 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bvr)]]]], null, null), tail(bvr));
  const resr = xaAirLFreshVal("rr_", st4);
  return cons(head(resr), xaAirLOpenBlk(head(bj), [[head(resr), "val", null]], null, tail(resr)));
}

/**
 * Field count of the raw struct (subtag `sub`) that symbol `e` names in `env` when it is a struct parameter whose
 * guard dominates the whole body (or was elided as proven): the third table of the function's FBIP slot. Else nil.
 */
export function xaAirLKnownRawStructNf(sub: unknown, e: unknown, env: unknown, st: unknown): unknown {
  const fb = xaAirLStFbip(st);
  if (((!pairp(fb)) || (!pairp(tail(fb))) || (!pairp(tail(tail(fb)))) || (!symbolp(e)))) {
    return null;
  } else {
    const km = nth(2n, fb);
    const vh = xaSbGetVal(symbolToString(e), env);
    const hit = ((stringp(vh) && (!(km === null))) ? xaSbGetVal(vh, km) : null);
    if ((pairp(hit) && al_equal(head(hit), sub))) {
      return tail(hit);
    } else {
      return null;
    }
  }
}

/**
 * Map `(pname sub nf)` struct/tuple and `(pname 'opt kind)` optional parameter entries through the entry
 * environment to SSA name -> `(sub . nf)` or `('opt . kind)`.
 */
export function xaAirLKnownStructMap(kst: unknown, env: unknown, acc: unknown): unknown {
  if ((kst === null)) {
    return acc;
  } else {
    const it = head(kst);
    const vh = xaSbGetVal(nth(0n, it), env);
    const tag = nth(1n, it);
    return xaAirLKnownStructMap(tail(kst), env, (
      (stringp(vh) && (numberp(tag) || al_eq(tag, sym("opt"))))
        ? xaSbPut(vh, cons(tag, nth(2n, it)), acc)
        : acc
    ));
  }
}

/**
 * Map `(pname uniq base)` unique (`!T`) parameter entries through the entry environment to ownership entries at arena
 * depth 0 (the `__u:<param>` seeds).
 */
export function xaAirLUniqParamMap(kst: unknown, env: unknown, acc: unknown): unknown {
  if ((kst === null)) {
    return acc;
  } else {
    const vh = xaSbGetVal(nth(0n, head(kst)), env);
    return xaAirLUniqParamMap(tail(kst), env, (
      (stringp(vh) && al_eq(nth(1n, head(kst)), sym("uniq")))
        ? xaSbPut(xaAirLUniqKey(nth(0n, head(kst)), vh), cons(nth(2n, head(kst)), 0n), acc)
        : acc
    ));
  }
}

/**
 * Lower constant-index `__xa_raw_{f64,i64}_ref`: check tag/subtag via `h.is`, refine to the exact raw-struct kind
 * after the subtag check, verify header size, load and box the raw field (with overflow-to-bignum for i64), or
 * fall back to `rt_b_vec_ref`.
 */
export function xaAirLEmitRawCheckedRef(sub: unknown, objV: unknown, ci: unknown, st: unknown): unknown {
  const reqb = al_wrap((16n + al_wrap((ci * 8n))));
  const off = al_wrap((11n + al_wrap((al_wrap((ci - 1n)) * 8n))));
  const kstr = ((sub === 120n) ? "raw-f64-struct" : "raw-i64-struct");
  const kr = xaAirLEmit1("rsk", "b1", "h.is", [[sym("imm-kind"), kstr], [sym("var"), objV]], st);
  const bl = xaAirLFreshBlk("rsl_", tail(kr));
  const bf = xaAirLFreshBlk("rsf_", tail(bl));
  const bs = xaAirLFreshBlk("rss_", tail(bf));
  const bj = xaAirLFreshBlk("rsj_", tail(bs));
  const st1 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(kr)], [sym("blk-ref"), head(bl), null], [sym("blk-ref"), head(bs), null]],
    null,
    null
  ), tail(bj));
  const st2 = xaAirLOpenBlk(head(bl), null, null, st1);
  const vrv = xaAirLEmit1("rsr", "val", "h.refine", [[sym("var"), objV], [sym("imm-fact"), ["kind", kstr]]], st2);
  const rv = head(vrv);
  const hdrr = xaAirLEmit1("rhdr", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), rv], [sym("imm-i"), -5n]], tail(vrv));
  const szr = xaAirLEmit1("rsz", "i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8n]], tail(hdrr));
  const szok = xaAirLEmit1("rlen", "b1", "l.uge", [[sym("var"), head(szr)], [sym("imm-i"), reqb]], tail(szr));
  const st3 = xaAirLCloseBlk(xaAirMkTerm(
    "br",
    [[sym("var"), head(szok)], [sym("blk-ref"), head(bf), null], [sym("blk-ref"), head(bs), null]],
    null,
    null
  ), tail(szok));
  const st4 = xaAirLOpenBlk(head(bf), null, null, st3);
  const st5 = (
    (sub === 120n)
      ? (() => {
        const fvr = xaAirLEmit1("rfv", "f64", "l.load", [[sym("imm-type"), "f64"], [sym("var"), rv], [sym("imm-i"), off]], st4);
        const bpr = xaAirLEmit1("fbp", "ptr", "l.alloc", [[sym("imm-i"), 16n], [sym("imm-i"), 4312n]], tail(fvr));
        const st4a = xaAirLEmit0("l.store", [[sym("imm-type"), "f64"], [sym("var"), head(bpr)], [sym("imm-i"), 8n], [sym("var"), head(fvr)]], tail(bpr));
        const bxr = xaAirLEmit1("fbx", "val", "l.tag", [[sym("var"), head(bpr)], [sym("imm-i"), 5n]], st4a);
        return xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bxr)]]]], null, null), tail(bxr));
      })()
      : (() => {
        const rvr = xaAirLEmit1("rrv", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), rv], [sym("imm-i"), off]], st4);
        const iv = head(rvr);
        const shr = xaAirLFreshVal("rsh_", tail(rvr));
        const ovfr = xaAirLFreshVal("rov_", tail(shr));
        const st4a = xaAirLEmitInst(xaAirMkInst(
          [[head(shr), "i64"], [head(ovfr), "b1"]],
          "l.mul.ovf",
          [[sym("var"), iv], [sym("imm-i"), 8n]],
          null,
          null,
          null
        ), tail(ovfr));
        const bo = xaAirLFreshBlk("rso_", st4a);
        const bv = xaAirLFreshBlk("rsv_", tail(bo));
        const st4b = xaAirLCloseBlk(xaAirMkTerm(
          "br",
          [[sym("var"), head(ovfr)], [sym("blk-ref"), head(bv), null], [sym("blk-ref"), head(bo), null]],
          null,
          null
        ), tail(bv));
        const st4c = xaAirLOpenBlk(head(bo), null, null, st4b);
        const fwr = xaAirLEmit1("rfx", "val", "l.fix.word", [[sym("var"), head(shr)]], st4c);
        const st4d = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(fwr)]]]], null, null), tail(fwr));
        const st4e = xaAirLOpenBlk(head(bv), null, ["cold"], st4d);
        const bvr = xaAirLEmit1("rbg", "val", "call.rt", [[sym("imm-sym"), "rt_i64_to_val"], [sym("var"), iv]], st4e);
        return xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(bvr)]]]], null, null), tail(bvr));
      })()
  );
  const st6 = xaAirLOpenBlk(head(bs), null, ["cold"], st5);
  const cir = xaAirLEmitInt(ci, st6);
  const svr = xaAirLEmit1("rsv", "val", "call.rt", [[sym("imm-sym"), "rt_b_vec_ref"], [sym("var"), objV], [sym("var"), head(cir)]], tail(cir));
  const st7 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), head(bj), [[sym("var"), head(svr)]]]], null, null), tail(svr));
  const resr = xaAirLFreshVal("rr_", st7);
  const st8 = xaAirLOpenBlk(head(bj), [[head(resr), "val", null]], null, tail(resr));
  return cons(head(resr), st8);
}

/** Return true when every byte of `s` from index `i` through `n - 1` is 7-bit ASCII (< 128). */
export function xaAirLSymcaseAsciiP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) >= 128n)) {
    return null;
  } else {
    return xaAirLSymcaseAsciiP(s, al_wrap((i + 1n)), n);
  }
}

/** Sample one discriminating byte from a symbol name (`>= 0` fixed offset, `-1` last, `-2` mid, `<= -100` clamped). */
export function xaAirLSymcaseByteAt(s: unknown, sel: unknown): unknown {
  if ((sel >= 0n)) {
    return al_at(s, sel);
  } else if ((sel === -1n)) {
    return al_at(s, al_wrap((al_len(s) - 1n)));
  } else if ((sel <= -100n)) {
    const k = al_wrap((-100n - sel));
    const lst = al_wrap((al_len(s) - 1n));
    return al_at(s, ((k < lst) ? k : lst));
  } else {
    return al_at(s, (al_len(s) >> 1n));
  }
}

/** Pack symbol length and up to two sampled bytes into a compact hash pre-key. */
export function xaAirLSymcaseKey(s: unknown, sel1: unknown, sel2: unknown): unknown {
  const n = al_len(s);
  const b1 = ((sel1 === null) ? 0n : xaAirLSymcaseByteAt(s, sel1));
  const b2 = ((sel2 === null) ? 0n : xaAirLSymcaseByteAt(s, sel2));
  return al_wrap((al_wrap((n << 16n)) + al_wrap((al_wrap((b1 << 8n)) + b2))));
}

/** Combine symbol length and three sampled bytes via shifts and XOR when two bytes cannot disambiguate all keys. */
export function xaAirLSymcaseKey3(s: unknown, sel1: unknown, sel2: unknown, sel3: unknown): unknown {
  const n = al_len(s);
  const b1 = xaAirLSymcaseByteAt(s, sel1);
  const b2 = xaAirLSymcaseByteAt(s, sel2);
  const b3 = xaAirLSymcaseByteAt(s, sel3);
  return (((al_wrap((n << 18n)) ^ al_wrap((b1 << 11n))) ^ al_wrap((b2 << 5n))) ^ b3);
}

/** Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint). */
export function xaAirLSymcaseCandsLoop(cur: unknown, lim: unknown, acc: unknown): unknown {
  if ((cur >= lim)) {
    return reverse(cons(-2n, cons(-1n, acc)));
  } else {
    return xaAirLSymcaseCandsLoop(al_wrap((cur + 1n)), lim, cons(cur, acc));
  }
}

/** Build clamped byte-offset selectors `-100 - k` for offsets `k` in `cur..lim-1` to distinguish mixed-length names. */
export function xaAirLSymcaseClampCandsLoop(cur: unknown, lim: unknown, acc: unknown): unknown {
  if ((cur >= lim)) {
    return reverse(acc);
  } else {
    return xaAirLSymcaseClampCandsLoop(al_wrap((cur + 1n)), lim, cons(al_wrap((-100n - cur)), acc));
  }
}

/** Take at most `n` leading elements of `xs` to bound the 3-byte selector triple search. */
export function xaAirLSymcaseTake(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xaAirLSymcaseTake(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Test whether a 0-, 1-, or 2-byte selector tuple assigns a unique pre-key to every symbol entry. */
export function xaAirLSymcasePairKeys(syms: unknown, sel1: unknown, sel2: unknown, seen: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const it = head(syms);
    const k = xaAirLSymcaseKey(head(it), sel1, sel2);
    if (al_truthy(xaSbHasP(k, seen))) {
      return null;
    } else {
      return xaAirLSymcasePairKeys(tail(syms), sel1, sel2, xaSbPut(k, true, seen), cons(cons(k, it), acc));
    }
  }
}

/** Test whether a 3-byte selector triple assigns a unique pre-key to every symbol entry. */
export function xaAirLSymcasePairKeys3(syms: unknown, sel1: unknown, sel2: unknown, sel3: unknown, seen: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const it = head(syms);
    const k = xaAirLSymcaseKey3(head(it), sel1, sel2, sel3);
    if (al_truthy(xaSbHasP(k, seen))) {
      return null;
    } else {
      return xaAirLSymcasePairKeys3(tail(syms), sel1, sel2, sel3, xaSbPut(k, true, seen), cons(cons(k, it), acc));
    }
  }
}

/** Search pairs of byte-offset selectors for a collision-free symbol pre-key. */
export function xaAirLSymcaseFindSels2(syms: unknown, c1: unknown, rem2: unknown, allc: unknown): unknown {
  if ((c1 === null)) {
    return null;
  } else if ((rem2 === null)) {
    const nx = tail(c1);
    if (((nx === null) || (tail(nx) === null))) {
      return null;
    } else {
      return xaAirLSymcaseFindSels2(syms, nx, tail(nx), allc);
    }
  } else {
    const res = xaAirLSymcasePairKeys(syms, head(c1), head(rem2), null, null);
    if ((!(res === null))) {
      return [head(c1), head(rem2), res];
    } else {
      return xaAirLSymcaseFindSels2(syms, c1, tail(rem2), allc);
    }
  }
}

/** Try single byte-offset selectors first before falling back to 2-byte selector pairs. */
export function xaAirLSymcaseFindSels1(syms: unknown, cands: unknown, allc: unknown): unknown {
  if ((cands === null)) {
    return xaAirLSymcaseFindSels2(syms, allc, (pairp(allc) ? tail(allc) : null), allc);
  } else {
    const res = xaAirLSymcasePairKeys(syms, head(cands), null, null, null);
    if ((!(res === null))) {
      return [head(cands), null, res];
    } else {
      return xaAirLSymcaseFindSels1(syms, tail(cands), allc);
    }
  }
}

/** Search ordered selector triples from the candidate list for a collision-free 3-byte pre-key. */
export function xaAirLSymcaseFindSels3(syms: unknown, c1: unknown, c2: unknown, c3: unknown): unknown {
  if ((c1 === null)) {
    return null;
  } else if (((c2 === null) || (tail(c2) === null))) {
    if ((tail(c1) === null)) {
      return null;
    } else {
      const n2 = tail(tail(c1));
      return xaAirLSymcaseFindSels3(syms, tail(c1), n2, (pairp(n2) ? tail(n2) : null));
    }
  } else if ((c3 === null)) {
    return xaAirLSymcaseFindSels3(syms, c1, tail(c2), tail(tail(c2)));
  } else {
    const r = xaAirLSymcasePairKeys3(syms, head(c1), head(c2), head(c3), null, null);
    if ((!(r === null))) {
      return [head(c1), head(c2), head(c3), r];
    } else {
      return xaAirLSymcaseFindSels3(syms, c1, c2, tail(c3));
    }
  }
}

/** Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols. */
export function xaAirLSymcaseFindSels(syms: unknown, minlen: unknown, maxlen: unknown): unknown {
  const res0 = xaAirLSymcasePairKeys(syms, null, null, null, null);
  if ((!(res0 === null))) {
    return [null, null, null, res0];
  } else {
    const lim = ((minlen < 16n) ? minlen : 16n);
    const clim = ((maxlen < 16n) ? maxlen : 16n);
    const cands = xaAppendFast(xaAirLSymcaseCandsLoop(0n, lim, null), xaAirLSymcaseClampCandsLoop(lim, clim, null));
    const r12 = xaAirLSymcaseFindSels1(syms, cands, cands);
    if ((!(r12 === null))) {
      return [head(r12), nth(1n, r12), null, nth(2n, r12)];
    } else {
      const r3 = xaAirLSymcasePairKeys3(syms, 0n, -2n, -1n, null, null);
      if ((!(r3 === null))) {
        return [0n, -2n, -1n, r3];
      } else {
        const tc = xaAirLSymcaseTake(cands, 12n, null);
        return xaAirLSymcaseFindSels3(syms, tc, (pairp(tc) ? tail(tc) : null), ((pairp(tc) && pairp(tail(tc))) ? tail(tail(tc)) : null));
      }
    }
  }
}

/** Round a symbol count up to the next power of two (minimum `p`) for perfect-hash table sizing. */
export function xaAirLSymcaseNextPow2(n: unknown, p: unknown): unknown {
  if ((p >= n)) {
    return p;
  } else {
    return xaAirLSymcaseNextPow2(n, al_wrap((p * 2n)));
  }
}

/** Test whether `((key * mult) >> sh) & mask` maps every symbol pre-key to a distinct table slot. */
export function xaAirLSymcaseTrySlots(klist: unknown, mask: unknown, mult: unknown, sh: unknown, smap: unknown): unknown {
  if ((klist === null)) {
    return smap;
  } else {
    const it = head(klist);
    const key = head(it);
    const slot = ((al_wrap((key * mult)) >> (sh & 63n)) & mask);
    if (al_truthy(xaSbHasP(slot, smap))) {
      return null;
    } else {
      return xaAirLSymcaseTrySlots(tail(klist), mask, mult, sh, xaSbPut(slot, tail(it), smap));
    }
  }
}

/** Search candidate right-shift amounts for a collision-free multiplicative perfect hash. */
export function xaAirLSymcaseTryShifts(klist: unknown, mask: unknown, mult: unknown, shifts: unknown): unknown {
  if ((shifts === null)) {
    return null;
  } else {
    const sh = head(shifts);
    const hit = xaAirLSymcaseTrySlots(klist, mask, mult, sh, null);
    if ((!(hit === null))) {
      return cons(sh, hit);
    } else {
      return xaAirLSymcaseTryShifts(klist, mask, mult, tail(shifts));
    }
  }
}

/** Search candidate hash multipliers for a collision-free slot mapping. */
export function xaAirLSymcaseTryMults(klist: unknown, mask: unknown, mults: unknown, shifts: unknown): unknown {
  if ((mults === null)) {
    return null;
  } else {
    const mult = head(mults);
    const hit = xaAirLSymcaseTryShifts(klist, mask, mult, shifts);
    if ((!(hit === null))) {
      return cons(mult, hit);
    } else {
      return xaAirLSymcaseTryMults(klist, mask, tail(mults), shifts);
    }
  }
}

/** Search candidate power-of-two table sizes (up to 256) for a minimal collision-free perfect hash. */
export function xaAirLSymcaseTryMs(klist: unknown, ms: unknown, mults: unknown, shifts: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else {
    const m = head(ms);
    const hit = xaAirLSymcaseTryMults(klist, al_wrap((m - 1n)), mults, shifts);
    if ((!(hit === null))) {
      return [m, head(hit), head(tail(hit)), tail(tail(hit))];
    } else {
      return xaAirLSymcaseTryMs(klist, tail(ms), mults, shifts);
    }
  }
}

/** Solve an O(1) multiplicative perfect hash `(sel1 sel2 msz mult sh smap sel3)` for a symbol `case`, or nil. */
export function xaAirLSymcaseSolve(syms: unknown, cnt: unknown, minlen: unknown, maxlen: unknown): unknown {
  const sels = xaAirLSymcaseFindSels(syms, minlen, maxlen);
  if ((sels === null)) {
    return null;
  } else {
    const sel1 = head(sels);
    const sel2 = nth(1n, sels);
    const sel3 = nth(2n, sels);
    const klist = nth(3n, sels);
    const m0 = xaAirLSymcaseNextPow2(cnt, 4n);
    const m1 = ((al_wrap((m0 * 2n)) < 256n) ? al_wrap((m0 * 2n)) : 256n);
    const m2 = ((al_wrap((m0 * 4n)) < 256n) ? al_wrap((m0 * 4n)) : 256n);
    const ms = ((m0 > 256n) ? null : ((m0 === 256n) ? [256n] : ((m1 === m2) ? [m0, m1] : [m0, m1, m2])));
    const s1 = [16n, 8n, 0n, 12n, 4n, 20n, 24n, 28n, 22n, 18n, 14n, 10n, 6n, 2n, 26n, 30n, 32n, 34n, 36n];
    const h1 = xaAirLSymcaseTryMs(klist, ms, [1n], [0n, 8n, 16n, 1n, 2n, 4n, 12n, 20n]);
    const sol = (
      (!(h1 === null))
        ? h1
        : xaAirLSymcaseTryMs(klist, ms, [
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

/** Bucket canonical symbol names by first byte and length. Reject skewed tables rather than growing a linear search. */
export function xaAirLSymcasePrefixSlots(syms: unknown, mask: unknown, slots: unknown): unknown {
  if ((syms === null)) {
    return slots;
  } else {
    const it = head(syms);
    const s = head(it);
    const k = (al_wrap((al_at(s, 0n) + al_wrap((al_len(s) << 2n)))) & mask);
    const bucket = xaSbGetVal(k, slots);
    if ((pairp(bucket) && pairp(tail(bucket)) && pairp(tail(tail(bucket))))) {
      return null;
    } else {
      return xaAirLSymcasePrefixSlots(tail(syms), mask, xaSbPut(k, cons(tail(it), bucket), slots));
    }
  }
}

/** Prefer a cheap bounded prefix dispatch on medium-sized, well-distributed cases; keep the PHF for skewed names. */
export function xaAirLSymcasePrefix(syms: unknown, cnt: unknown): unknown {
  if (((cnt >= 12n) && (cnt <= 64n))) {
    const n = xaAirLSymcaseNextPow2(al_wrap((cnt * 2n)), 32n);
    const slots = xaAirLSymcasePrefixSlots(syms, al_wrap((n - 1n)), new Map());
    if ((slots === null)) {
      return null;
    } else {
      return [sym("prefix"), n, slots];
    }
  } else {
    return null;
  }
}

/** Classify and deduplicate one `case` clause's keys (nil, t, PHF/non-PHF symbol, fixnum, other), keeping first match. */
export function xaAirLCaseScanKeys(keys: unknown, armIdx: unknown, pst: unknown, keptP: unknown): unknown {
  if ((keys === null)) {
    return cons(keptP, pst);
  } else {
    const k = head(keys);
    const rem = tail(keys);
    const seenSym = nth(0n, pst);
    const seenFx = nth(1n, pst);
    const seenNil = nth(2n, pst);
    const tArm = nth(3n, pst);
    const pi = nth(4n, pst);
    const nonphf = nth(5n, pst);
    const fi = nth(6n, pst);
    const allRev = nth(7n, pst);
    if ((k === null)) {
      if (al_truthy(seenNil)) {
        return xaAirLCaseScanKeys(rem, armIdx, pst, keptP);
      } else {
        return xaAirLCaseScanKeys(rem, armIdx, [seenSym, seenFx, true, tArm, pi, nonphf, fi, cons([null, null, armIdx], allRev)], true);
      }
    } else if ((al_eq(k, true) || (symbolp(k) && al_equal(stringDowncase(symbolToString(k)), "t")))) {
      if ((!(tArm === null))) {
        return xaAirLCaseScanKeys(rem, armIdx, pst, keptP);
      } else {
        return xaAirLCaseScanKeys(rem, armIdx, [seenSym, seenFx, seenNil, armIdx, pi, nonphf, fi, cons([true, true, armIdx], allRev)], true);
      }
    } else if (symbolp(k)) {
      const orig = symbolToString(k);
      const low = stringDowncase(orig);
      if (al_truthy(xaSbHasP(low, seenSym))) {
        return xaAirLCaseScanKeys(rem, armIdx, pst, keptP);
      } else {
        const nsym = xaSbPut(low, true, seenSym);
        const slen = al_len(low);
        if (((slen >= 1n) && (slen < 256n) && al_truthy(xaAirLSymcaseAsciiP(low, 0n, slen)))) {
          const pc = nth(1n, pi);
          const nmin = ((pc === 0n) ? slen : ((slen < nth(2n, pi)) ? slen : nth(2n, pi)));
          const nmax = ((pc === 0n) ? slen : ((slen > nth(3n, pi)) ? slen : nth(3n, pi)));
          const npi = [cons([low, orig, armIdx], nth(0n, pi)), al_wrap((pc + 1n)), nmin, nmax];
          return xaAirLCaseScanKeys(rem, armIdx, [nsym, seenFx, seenNil, tArm, npi, nonphf, fi, cons([sym("phf-sym"), orig, armIdx], allRev)], true);
        } else {
          return xaAirLCaseScanKeys(rem, armIdx, [
            nsym,
            seenFx,
            seenNil,
            tArm,
            pi,
            cons([orig, armIdx], nonphf),
            fi,
            cons([sym("nonphf-sym"), orig, armIdx], allRev)
          ], true);
        }
      }
    } else if ((numberp(k) && (!f64p(k)) && al_truthy(xaAirLFixnumFits(k)))) {
      if (al_truthy(xaSbHasP(k, seenFx))) {
        return xaAirLCaseScanKeys(rem, armIdx, pst, keptP);
      } else {
        const nfx = xaSbPut(k, true, seenFx);
        const fc = nth(1n, fi);
        const nmin = ((fc === 0n) ? k : ((k < nth(2n, fi)) ? k : nth(2n, fi)));
        const nmax = ((fc === 0n) ? k : ((k > nth(3n, fi)) ? k : nth(3n, fi)));
        const nfi = [cons(cons(k, armIdx), nth(0n, fi)), al_wrap((fc + 1n)), nmin, nmax];
        return xaAirLCaseScanKeys(rem, armIdx, [seenSym, nfx, seenNil, tArm, pi, nonphf, nfi, cons([sym("fix"), k, armIdx], allRev)], true);
      }
    } else {
      return xaAirLCaseScanKeys(rem, armIdx, [seenSym, seenFx, seenNil, tArm, pi, nonphf, fi, cons([sym("other"), k, armIdx], allRev)], true);
    }
  }
}

/** Scan `case` clauses up to the first default clause; return `(pst arms def-body)` or nil on malformed syntax. */
export function xaAirLCaseScanClauses(cls: unknown, pst: unknown, armsRev: unknown, nextArm: unknown): unknown {
  if ((cls === null)) {
    return [pst, reverse(armsRev), null];
  } else {
    const cl = head(cls);
    const rem = tail(cls);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return null;
    } else {
      const hd = head(cl);
      const body = tail(cl);
      if (al_truthy(xaAirLIsCaseDefaultP(hd))) {
        return [pst, reverse(armsRev), body];
      } else if ((pairp(hd) && (!al_truthy(xaAirProperListP(hd))))) {
        return null;
      } else {
        const keys = ((hd === null) ? null : (pairp(hd) ? hd : [hd]));
        if ((keys === null)) {
          return xaAirLCaseScanClauses(rem, pst, armsRev, nextArm);
        } else {
          const kr = xaAirLCaseScanKeys(keys, nextArm, pst, null);
          if (al_truthy(head(kr))) {
            return xaAirLCaseScanClauses(rem, tail(kr), cons(cons(nextArm, body), armsRev), al_wrap((nextArm + 1n)));
          } else {
            return xaAirLCaseScanClauses(rem, tail(kr), armsRev, nextArm);
          }
        }
      }
    }
  }
}

/** Keep only keys that can still match in the fallback chain after tag-partitioned symbol PHF and/or fixnum dispatch. */
export function xaAirLCaseFilterRem(items: unknown, useSym: unknown, useFx: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    const kd = nth(0n, it);
    const rem = tail(items);
    if ((al_eq(kd, sym("phf-sym")) || al_eq(kd, sym("nonphf-sym")))) {
      if (al_truthy(useSym)) {
        return xaAirLCaseFilterRem(rem, useSym, useFx, acc);
      } else {
        return xaAirLCaseFilterRem(rem, useSym, useFx, cons([sym("sym"), nth(1n, it), nth(2n, it)], acc));
      }
    } else if (al_eq(kd, true)) {
      if (al_truthy(useSym)) {
        return xaAirLCaseFilterRem(rem, useSym, useFx, acc);
      } else {
        return xaAirLCaseFilterRem(rem, useSym, useFx, cons(it, acc));
      }
    } else if (al_eq(kd, sym("fix"))) {
      if (al_truthy(useFx)) {
        return xaAirLCaseFilterRem(rem, useSym, useFx, acc);
      } else {
        return xaAirLCaseFilterRem(rem, useSym, useFx, cons(it, acc));
      }
    } else {
      return xaAirLCaseFilterRem(rem, useSym, useFx, cons(it, acc));
    }
  }
}

/** Plan fast-path `case` lowering (symbol PHF and/or fixnum switch/BST plus remaining chain), or nil to use the linear chain. */
export function xaAirLCasePlan(cls: unknown): unknown {
  const initPst = [new Map(), new Map(), null, null, [null, 0n, 0n, 0n], null, [null, 0n, 0n, 0n], null];
  const sc = xaAirLCaseScanClauses(cls, initPst, null, 0n);
  if ((sc === null)) {
    return null;
  } else {
    const pst = nth(0n, sc);
    const arms = nth(1n, sc);
    const defBody = nth(2n, sc);
    const tArm = nth(3n, pst);
    const pi = nth(4n, pst);
    const phfSyms = reverse(nth(0n, pi));
    const phfCnt = nth(1n, pi);
    const phfMin = nth(2n, pi);
    const phfMax = nth(3n, pi);
    const nonphf = reverse(nth(5n, pst));
    const fi = nth(6n, pst);
    const fxItems = reverse(nth(0n, fi));
    const fxCnt = nth(1n, fi);
    const fxMin = nth(2n, fi);
    const fxMax = nth(3n, fi);
    const allItems = reverse(nth(7n, pst));
    const prefix = xaAirLSymcasePrefix(phfSyms, phfCnt);
    const sol = (al_truthy(prefix) ? prefix : (((phfCnt >= 4n) && (phfCnt <= 256n)) ? xaAirLSymcaseSolve(phfSyms, phfCnt, phfMin, phfMax) : null));
    const useSym = al_bool((!(sol === null)));
    const useFx = al_bool((fxCnt >= 4n));
    if (((!al_truthy(useSym)) && (!al_truthy(useFx)))) {
      return null;
    } else {
      const symSpec = (al_truthy(useSym) ? [sol, phfMin, phfMax, tArm, nonphf] : null);
      const fxSpec = (al_truthy(useFx) ? [fxItems, fxCnt, fxMin, fxMax] : null);
      const remItems = xaAirLCaseFilterRem(allItems, useSym, useFx, null);
      return [arms, defBody, symSpec, fxSpec, remItems];
    }
  }
}

/** Allocate one shared arm block per reachable `case` clause and return `(arm-blk-map arm-blks st)`. */
export function xaAirLCaseAllocArms(arms: unknown, abMap: unknown, abAcc: unknown, st: unknown): unknown {
  if ((arms === null)) {
    return [abMap, reverse(abAcc), st];
  } else {
    const a = head(arms);
    const br = xaAirLFreshBlk("csa_", st);
    const ab = head(br);
    return xaAirLCaseAllocArms(tail(arms), xaSbPut(head(a), ab, abMap), cons(cons(ab, tail(a)), abAcc), tail(br));
  }
}

/** Emit AIR-L instructions loading and zero-extending one discriminating byte from symbol name `nm` (length `ln`). */
export function xaAirLSymcaseEmitByte(nm: unknown, ln: unknown, lm1Opt: unknown, sel: unknown, st: unknown): unknown {
  if ((sel >= 0n)) {
    const rb = xaAirLEmit1("csb", "i8", "l.load", [[sym("imm-type"), "i8"], [sym("var"), nm], [sym("imm-i"), al_wrap((14n + sel))]], st);
    return xaAirLEmit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb));
  } else if ((sel === -1n)) {
    const ri = (
      (lm1Opt === null)
        ? xaAirLEmit1("csi", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), 1n]], st)
        : cons(lm1Opt, st)
    );
    const rb = xaAirLEmit1("csb", "i8", "l.loadx", [
      [sym("imm-type"), "i8"],
      [sym("var"), nm],
      [sym("var"), head(ri)],
      [sym("imm-i"), 1n],
      [sym("imm-i"), 14n]
    ], tail(ri));
    return xaAirLEmit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb));
  } else if ((sel <= -100n)) {
    const k = al_wrap((-100n - sel));
    const rl = (
      (lm1Opt === null)
        ? xaAirLEmit1("csl", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), 1n]], st)
        : cons(lm1Opt, st)
    );
    const rc = xaAirLEmit1("csc", "b1", "l.ult", [[sym("var"), head(rl)], [sym("imm-i"), k]], tail(rl));
    const ri = xaAirLEmit1("csi", "i64", "l.select", [[sym("var"), head(rc)], [sym("var"), head(rl)], [sym("imm-i"), k]], tail(rc));
    const rb = xaAirLEmit1("csb", "i8", "l.loadx", [
      [sym("imm-type"), "i8"],
      [sym("var"), nm],
      [sym("var"), head(ri)],
      [sym("imm-i"), 1n],
      [sym("imm-i"), 14n]
    ], tail(ri));
    return xaAirLEmit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb));
  } else {
    const ri = xaAirLEmit1("csi", "i64", "l.shr", [[sym("var"), ln], [sym("imm-i"), 1n]], st);
    const rb = xaAirLEmit1("csb", "i8", "l.loadx", [
      [sym("imm-type"), "i8"],
      [sym("var"), nm],
      [sym("var"), head(ri)],
      [sym("imm-i"), 1n],
      [sym("imm-i"), 14n]
    ], tail(ri));
    return xaAirLEmit1("csbz", "i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(rb)]], tail(rb));
  }
}

/** Emit AIR-L instructions computing the packed length+bytes hash pre-key matching `xa-air-l-symcase-key`/`key3`. */
export function xaAirLSymcaseEmitKey(nm: unknown, ln: unknown, lm1Opt: unknown, sel1: unknown, sel2: unknown, sel3: unknown, st: unknown): unknown {
  if ((!(sel3 === null))) {
    const k0 = xaAirLEmit1("csk", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 18n]], st);
    const b1 = xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel1, tail(k0));
    const s1 = xaAirLEmit1("css", "i64", "l.shl", [[sym("var"), head(b1)], [sym("imm-i"), 11n]], tail(b1));
    const k1 = xaAirLEmit1("csk", "i64", "l.xor", [[sym("var"), head(k0)], [sym("var"), head(s1)]], tail(s1));
    const b2 = xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel2, tail(k1));
    const s2 = xaAirLEmit1("css", "i64", "l.shl", [[sym("var"), head(b2)], [sym("imm-i"), 5n]], tail(b2));
    const k2 = xaAirLEmit1("csk", "i64", "l.xor", [[sym("var"), head(k1)], [sym("var"), head(s2)]], tail(s2));
    const b3 = xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel3, tail(k2));
    return xaAirLEmit1("csk", "i64", "l.xor", [[sym("var"), head(k2)], [sym("var"), head(b3)]], tail(b3));
  } else {
    const k0 = xaAirLEmit1("csk", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 16n]], st);
    const k1 = (
      (sel1 === null)
        ? k0
        : (() => {
          const b1 = xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel1, tail(k0));
          const s1 = xaAirLEmit1("css", "i64", "l.shl", [[sym("var"), head(b1)], [sym("imm-i"), 8n]], tail(b1));
          return xaAirLEmit1("csk", "i64", "l.or", [[sym("var"), head(k0)], [sym("var"), head(s1)]], tail(s1));
        })()
    );
    if ((sel2 === null)) {
      return k1;
    } else {
      const b2 = xaAirLSymcaseEmitByte(nm, ln, lm1Opt, sel2, tail(k1));
      return xaAirLEmit1("csk", "i64", "l.or", [[sym("var"), head(k1)], [sym("var"), head(b2)]], tail(b2));
    }
  }
}

/** Build dense `sw-arm` entries for all `0..lim-1` PHF slots, allocating a verification block for each occupied slot. */
export function xaAirLSymcaseBuildSlots(idx: unknown, lim: unknown, smap: unknown, abMap: unknown, missB: unknown, margs: unknown, swAcc: unknown, sbAcc: unknown, st: unknown): unknown {
  if ((idx >= lim)) {
    return [reverse(swAcc), reverse(sbAcc), st];
  } else {
    const hit = xaSbGetVal(idx, smap);
    if ((hit === null)) {
      return xaAirLSymcaseBuildSlots(al_wrap((idx + 1n)), lim, smap, abMap, missB, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), missB, margs]], swAcc), sbAcc, st);
    } else {
      const br = xaAirLFreshBlk("css_", st);
      const sb = head(br);
      const ab = xaSbGetVal(nth(2n, hit), abMap);
      return xaAirLSymcaseBuildSlots(al_wrap((idx + 1n)), lim, smap, abMap, missB, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), sb, margs]], swAcc), cons([sb, nth(1n, hit), ab], sbAcc), tail(br));
    }
  }
}

/** Emit exact `h.eq` symbol verification blocks for every occupied PHF slot. */
export function xaAirLSymcaseEmitSlotBlks(sblks: unknown, subj: unknown, missB: unknown, st: unknown): unknown {
  if ((sblks === null)) {
    return st;
  } else {
    const it = head(sblks);
    const sb = nth(0n, it);
    const orig = nth(1n, it);
    const ab = nth(2n, it);
    const st1 = xaAirLOpenBlkMut(sb, null, null, st);
    const sr = xaAirLEmitSym(orig, st1);
    const er = xaAirLEmit1("cse", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(sr)]], tail(sr));
    const st2 = xaAirLCloseBlk(xaAirLBrTerm(head(er), ab, missB, tail(er)), tail(er));
    return xaAirLSymcaseEmitSlotBlks(tail(sblks), subj, missB, st2);
  }
}

/** Emit the linear `h.eq` tail chain for excluded non-PHF symbol keys (empty, >= 256 bytes, or non-ASCII). */
export function xaAirLSymcaseEmitNonphf(items: unknown, subj: unknown, abMap: unknown, defB: unknown, st: unknown): unknown {
  const it = head(items);
  const rem = tail(items);
  const ab = xaSbGetVal(nth(1n, it), abMap);
  const sr = xaAirLEmitSym(nth(0n, it), st);
  const er = xaAirLEmit1("csne", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(sr)]], tail(sr));
  if ((rem === null)) {
    return xaAirLCloseBlk(xaAirLBrTerm(head(er), ab, defB, tail(er)), tail(er));
  } else {
    const br = xaAirLFreshBlk("csnt_", tail(er));
    const nb = head(br);
    const __th_1 = br;
    const __th_2 = tail(__th_1);
    const __th_3 = xaAirLCloseBlk(xaAirLBrTerm(head(er), ab, nb, tail(br)), __th_2);
    const __th_4 = xaAirLOpenBlkMut(nb, null, null, __th_3);
    return xaAirLSymcaseEmitNonphf(rem, subj, abMap, defB, __th_4);
  }
}

/** Build a dense switch with one exact-match chain per nonempty bucket; misses keep the non-PHF fallback. */
export function xaAirLSymcasePrefixArms(idx: unknown, n: unknown, slots: unknown, missB: unknown, margs: unknown, arms: unknown, checks: unknown, st: unknown): unknown {
  if ((idx >= n)) {
    return [reverse(arms), checks, st];
  } else {
    const bucket = xaSbGetVal(idx, slots);
    const b = ((bucket === null) ? cons(missB, st) : xaAirLFreshBlk("csp_", st));
    return xaAirLSymcasePrefixArms(al_wrap((idx + 1n)), n, slots, missB, margs, cons([sym("sw-arm"), idx, [sym("blk-ref"), head(b), margs]], arms), ((bucket === null) ? checks : cons(cons(head(b), bucket), checks)), tail(b));
  }
}

/** Compare the interned symbol, not just the hash, so an unlisted name can never select a case body. */
export function xaAirLSymcasePrefixChecks(checks: unknown, subj: unknown, abMap: unknown, missB: unknown, st: unknown): unknown {
  if ((checks === null)) {
    return st;
  } else {
    const entry = head(checks);
    const __th_1 = st;
    const __th_2 = xaAirLOpenBlkMut(head(entry), null, null, __th_1);
    const __th_3 = xaAirLSymcaseEmitNonphf(reverse(tail(entry)), subj, abMap, missB, __th_2);
    return xaAirLSymcasePrefixChecks(tail(checks), subj, abMap, missB, __th_3);
  }
}

/** Dispatch on a canonical name's first byte and length. Even an empty name has a NUL byte at offset zero. */
export function xaAirLSymcaseEmitPrefix(nm: unknown, ln: unknown, subj: unknown, sol: unknown, abMap: unknown, missB: unknown, st: unknown): unknown {
  const n = nth(1n, sol);
  const br = xaAirLSymcaseEmitByte(nm, ln, null, 0n, st);
  const lr = xaAirLEmit1("cspl", "i64", "l.shl", [[sym("var"), ln], [sym("imm-i"), 2n]], tail(br));
  const kr = xaAirLEmit1("cspk", "i64", "l.add", [[sym("var"), head(br)], [sym("var"), head(lr)]], tail(lr));
  const sr = xaAirLEmit1("csps", "i64", "l.and", [[sym("var"), head(kr)], [sym("imm-i"), al_wrap((n - 1n))]], tail(kr));
  const margs = xaAirLMutBlkArgs(tail(sr));
  const ar = xaAirLSymcasePrefixArms(0n, n, nth(2n, sol), missB, margs, null, null, tail(sr));
  const sw = xaAirMkTerm(
    "switch",
    cons([sym("var"), head(sr)], xaAppendFast(nth(0n, ar), [[sym("blk-ref"), missB, margs]])),
    null,
    null
  );
  const st1 = xaAirLCloseBlk(sw, nth(2n, ar));
  return xaAirLSymcasePrefixChecks(nth(1n, ar), subj, abMap, missB, st1);
}

/** Emit the O(1) symbol dispatch subgraph and check its candidate names by identity. */
export function xaAirLSymcaseEmit(symB: unknown, subj: unknown, symSpec: unknown, abMap: unknown, defB: unknown, st: unknown): unknown {
  const sol = nth(0n, symSpec);
  const tArm = nth(3n, symSpec);
  const nonphf = nth(4n, symSpec);
  const mr = ((nonphf === null) ? cons(defB, st) : xaAirLFreshBlk("csnp_", st));
  const missB = head(mr);
  const st0 = xaAirLOpenBlkMut(symB, null, null, tail(mr));
  const st1 = (
    (tArm === null)
      ? st0
      : (() => {
        const tab = xaSbGetVal(tArm, abMap);
        const tv = xaAirLEmitT(st0);
        const te = xaAirLEmit1("cst", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(tv)]], tail(tv));
        const bp = xaAirLFreshBlk("csph_", tail(te));
        const __th_1 = bp;
        const __th_2 = tail(__th_1);
        const __th_3 = xaAirLCloseBlk(xaAirLBrTerm(head(te), tab, head(bp), tail(bp)), __th_2);
        return xaAirLOpenBlkMut(head(bp), null, null, __th_3);
      })()
  );
  const subjr = xaAirLEmit1("cssr", "val", "h.refine", [[sym("var"), subj], [sym("imm-fact"), ["kind", "symbol"]]], st1);
  const nmr = xaAirLEmit1("csnm", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(subjr)], [sym("imm-i"), 5n]], tail(subjr));
  const nm = head(nmr);
  const lnr = xaAirLEmit1("csln", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), nm], [sym("imm-i"), 6n]], tail(nmr));
  const ln = head(lnr);
  const st2 = (
    al_eq(head(sol), sym("prefix"))
      ? xaAirLSymcaseEmitPrefix(nm, ln, subj, sol, abMap, missB, tail(lnr))
      : xaAirLSymcaseEmitPhf(nm, ln, subj, symSpec, abMap, missB, tail(lnr))
  );
  if ((nonphf === null)) {
    return st2;
  } else {
    return xaAirLSymcaseEmitNonphf(nonphf, subj, abMap, defB, xaAirLOpenBlkMut(missB, null, null, st2));
  }
}

/** Emit the multiplicative PHF when the bounded prefix buckets are unsuitable. */
export function xaAirLSymcaseEmitPhf(nm: unknown, ln: unknown, subj: unknown, symSpec: unknown, abMap: unknown, missB: unknown, st: unknown): unknown {
  const sol = nth(0n, symSpec);
  const minlen = nth(1n, symSpec);
  const maxlen = nth(2n, symSpec);
  const sel1 = nth(0n, sol);
  const sel2 = nth(1n, sol);
  const msz = nth(2n, sol);
  const mult = nth(3n, sol);
  const sh = nth(4n, sol);
  const smap = nth(5n, sol);
  const sel3 = nth(6n, sol);
  const lres = (
    (minlen === maxlen)
      ? (() => {
        const r = xaAirLEmit1("cslk", "b1", "l.eq", [[sym("var"), ln], [sym("imm-i"), minlen]], st);
        return [null, head(r), tail(r)];
      })()
      : (() => {
        const dr = xaAirLEmit1("csld", "i64", "l.sub", [[sym("var"), ln], [sym("imm-i"), minlen]], st);
        const r = xaAirLEmit1("cslk", "b1", "l.ule", [[sym("var"), head(dr)], [sym("imm-i"), al_wrap((maxlen - minlen))]], tail(dr));
        return [((minlen === 1n) ? head(dr) : null), head(r), tail(r)];
      })()
  );
  const lm1Opt = nth(0n, lres);
  const lokV = nth(1n, lres);
  const bh = xaAirLFreshBlk("csh_", nth(2n, lres));
  const st2 = (() => {
    const __th_1 = bh;
    const __th_2 = tail(__th_1);
    const __th_3 = xaAirLCloseBlk(xaAirLBrTerm(lokV, head(bh), missB, tail(bh)), __th_2);
    return xaAirLOpenBlkMut(head(bh), null, null, __th_3);
  })();
  const sr = (
    ((sel1 === null) && (sel2 === null) && (sel3 === null) && (mult === 1n) && (sh === 16n))
      ? cons(ln, st2)
      : (() => {
        const kr = xaAirLSymcaseEmitKey(nm, ln, lm1Opt, sel1, sel2, sel3, st2);
        const pr = (
          (mult === 1n)
            ? kr
            : xaAirLEmit1("csm", "i64", "l.mul", [[sym("var"), head(kr)], [sym("imm-i"), mult]], tail(kr))
        );
        if ((sh === 0n)) {
          return pr;
        } else {
          return xaAirLEmit1("csh", "i64", "l.shr", [[sym("var"), head(pr)], [sym("imm-i"), sh]], tail(pr));
        }
      })()
  );
  const slr = xaAirLEmit1("cssl", "i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), al_wrap((msz - 1n))]], tail(sr));
  const margs = xaAirLMutBlkArgs(tail(slr));
  const slb = xaAirLSymcaseBuildSlots(0n, msz, smap, abMap, missB, margs, null, null, tail(slr));
  const swArms = nth(0n, slb);
  const sblks = nth(1n, slb);
  const swTerm = xaAirMkTerm(
    "switch",
    cons([sym("var"), head(slr)], xaAppendFast(swArms, [[sym("blk-ref"), missB, margs]])),
    null,
    null
  );
  const st3 = xaAirLCloseBlk(swTerm, nth(2n, slb));
  return xaAirLSymcaseEmitSlotBlks(sblks, subj, missB, st3);
}

/** Wrap each `(key . arm-idx)` pair into a singleton sorted run for bottom-up tail-recursive merge sort. */
export function xaAirLCaseFxRuns(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirLCaseFxRuns(tail(xs), cons([head(xs)], acc));
  }
}

/** Merge two sorted lists of `(key . arm-idx)` pairs by ascending fixnum key. */
export function xaAirLCaseFxMerge(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(a)) < head(head(b)))) {
    return xaAirLCaseFxMerge(tail(a), b, cons(head(a), acc));
  } else {
    return xaAirLCaseFxMerge(a, tail(b), cons(head(b), acc));
  }
}

/** Perform one pairwise merge pass over a list of sorted fixnum-key runs. */
export function xaAirLCaseFxMergePass(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirLCaseFxMergePass(tail(tail(runs)), cons(xaAirLCaseFxMerge(head(runs), head(tail(runs)), null), acc));
  }
}

/** Sort `(key . arm-idx)` runs to a single ascending list using bottom-up merge sort. */
export function xaAirLCaseFxSortLoop(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirLCaseFxSortLoop(xaAirLCaseFxMergePass(runs, null));
  }
}

/** Build `sw-arm` operands mapping each fixnum `(key . arm-idx)` entry to its shared arm block. */
export function xaAirLCaseFxMkArms(items: unknown, abMap: unknown, margs: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const it = head(items);
    const ab = xaSbGetVal(tail(it), abMap);
    return xaAirLCaseFxMkArms(tail(items), abMap, margs, cons([sym("sw-arm"), head(it), [sym("blk-ref"), ab, margs]], acc));
  }
}

/** Emit a balanced binary search tree of `l.lt`/`l.eq` compares over sorted vector `arr` using an explicit worklist. */
export function xaAirLCaseFxEmitBst(work: unknown, arr: unknown, kv: unknown, abMap: unknown, defB: unknown, st: unknown): unknown {
  if ((work === null)) {
    return st;
  } else {
    const item = head(work);
    const rem = tail(work);
    const blk = nth(0n, item);
    const lo = nth(1n, item);
    const hi = nth(2n, item);
    const openP = nth(3n, item);
    const n = al_wrap((hi - lo));
    const st0 = (al_truthy(openP) ? st : xaAirLOpenBlkMut(blk, null, null, st));
    if ((n === 1n)) {
      const e0 = al_vec_ref(arr, lo);
      const ab0 = xaSbGetVal(tail(e0), abMap);
      const cr = xaAirLEmit1("csbe", "b1", "l.eq", [[sym("var"), kv], [sym("imm-i"), head(e0)]], st0);
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(cr), ab0, defB, tail(cr)), tail(cr));
      return xaAirLCaseFxEmitBst(rem, arr, kv, abMap, defB, st1);
    } else if ((n === 2n)) {
      const e0 = al_vec_ref(arr, lo);
      const ab0 = xaSbGetVal(tail(e0), abMap);
      const br1 = xaAirLFreshBlk("csb_", st0);
      const cr = xaAirLEmit1("csbe", "b1", "l.eq", [[sym("var"), kv], [sym("imm-i"), head(e0)]], tail(br1));
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(cr), ab0, head(br1), tail(cr)), tail(cr));
      return xaAirLCaseFxEmitBst(cons([head(br1), al_wrap((lo + 1n)), hi, null], rem), arr, kv, abMap, defB, st1);
    } else {
      const mid = al_wrap((lo + (n >> 1n)));
      const piv = head(al_vec_ref(arr, mid));
      const brl = xaAirLFreshBlk("csbl_", st0);
      const brr = xaAirLFreshBlk("csbr_", tail(brl));
      const cr = xaAirLEmit1("csbl", "b1", "l.lt", [[sym("var"), kv], [sym("imm-i"), piv]], tail(brr));
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(cr), head(brl), head(brr), tail(cr)), tail(cr));
      return xaAirLCaseFxEmitBst(cons([head(brl), lo, mid, null], cons([head(brr), mid, hi, null], rem)), arr, kv, abMap, defB, st1);
    }
  }
}

/** Emit fixnum `case` dispatch inside `int-b`: unbox `k`, then emit a dense/small `switch` or O(log n) balanced BST. */
export function xaAirLCaseFxEmit(intB: unknown, subj: unknown, bitsOpt: unknown, fxSpec: unknown, abMap: unknown, defB: unknown, st: unknown): unknown {
  const fxItems = nth(0n, fxSpec);
  const fxCnt = nth(1n, fxSpec);
  const fxMin = nth(2n, fxSpec);
  const fxMax = nth(3n, fxSpec);
  const span = ((fxMax - fxMin) + 1n);
  const denseP = (
    al_bool((span > 0n)) &&
    (al_bool((span <= 256n)) && al_bool((span <= (al_wrap((2n * fxCnt)) + 8n))))
  );
  const st0 = xaAirLOpenBlkMut(intB, null, null, st);
  const wr = (
    (bitsOpt === null)
      ? xaAirLEmit1("sww", "i64", "l.val.bits", [[sym("var"), subj]], st0)
      : cons(bitsOpt, st0)
  );
  const kr = xaAirLEmit1("swk", "i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], tail(wr));
  if ((al_truthy(denseP) || (fxCnt < 8n))) {
    const margs = xaAirLMutBlkArgs(tail(kr));
    const swArms = xaAirLCaseFxMkArms(fxItems, abMap, margs, null);
    const swTerm = xaAirMkTerm(
      "switch",
      cons([sym("var"), head(kr)], xaAppendFast(swArms, [[sym("blk-ref"), defB, margs]])),
      null,
      null
    );
    return xaAirLCloseBlk(swTerm, tail(kr));
  } else {
    const sorted = xaAirLCaseFxSortLoop(xaAirLCaseFxRuns(fxItems, null));
    const arr = xaAirListToVec(sorted);
    return xaAirLCaseFxEmitBst([[intB, 0n, fxCnt, true]], arr, head(kr), abMap, defB, tail(kr));
  }
}

/** Emit one condition check (`h.null?`, `h.eq`, or `h.equal`) for a fallback-chain `case` key item. */
export function xaAirLCaseEmitRemTest(it: unknown, subj: unknown, st: unknown): unknown {
  const kd = nth(0n, it);
  const k = nth(1n, it);
  if (al_eq(kd, null)) {
    return xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), subj]], st);
  } else if (al_eq(kd, true)) {
    const r0 = xaAirLEmitT(st);
    return xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
  } else if (al_eq(kd, sym("sym"))) {
    const r0 = xaAirLEmitSym(k, st);
    return xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
  } else if (al_eq(kd, sym("fix"))) {
    const r0 = xaAirLEmitInt(k, st);
    return xaAirLEmit1("c", "b1", "h.eq", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
  } else {
    const r0 = xaAirLQuoteEval(k, st);
    return xaAirLEmit1("c", "b1", "h.equal", [[sym("var"), subj], [sym("var"), head(r0)]], tail(r0));
  }
}

/** Emit the remaining linear chain over keys not handled by symbol PHF or fixnum dispatch, falling through to `def-b`. */
export function xaAirLCaseEmitRemChain(items: unknown, subj: unknown, abMap: unknown, defB: unknown, st: unknown): unknown {
  const it = head(items);
  const rem = tail(items);
  const ab = xaSbGetVal(nth(2n, it), abMap);
  const cr = xaAirLCaseEmitRemTest(it, subj, st);
  if ((rem === null)) {
    return xaAirLCloseBlk(xaAirLBrTerm(head(cr), ab, defB, tail(cr)), tail(cr));
  } else {
    const br = xaAirLFreshBlk("csr_", tail(cr));
    const nb = head(br);
    const __th_1 = br;
    const __th_2 = tail(__th_1);
    const __th_3 = xaAirLCloseBlk(xaAirLBrTerm(head(cr), ab, nb, tail(br)), __th_2);
    const __th_4 = xaAirLOpenBlkMut(nb, null, null, __th_3);
    return xaAirLCaseEmitRemChain(rem, subj, abMap, defB, __th_4);
  }
}

/** Lower each fast-path `case` arm block sequentially, finishing with the default block once all arms are emitted. */
export function xaAirLStepSwArm(armBlks: unknown, defB: unknown, defBody: unknown, env: unknown, inTail: unknown, wantMv: unknown, jblk: unknown, jcnt: unknown, kstk: unknown, st: unknown): unknown {
  if ((armBlks === null)) {
    const st1 = xaAirLOpenBlkMut(defB, null, null, st);
    if ((defBody === null)) {
      const nr = xaAirLEmitNil(st1);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), tail(nr));
    } else {
      return xaAirLEvalSeq(defBody, env, inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], kstk), st1);
    }
  } else {
    const arm = head(armBlks);
    const ab = head(arm);
    const body = tail(arm);
    const rem = tail(armBlks);
    const st1 = xaAirLOpenBlkMut(ab, null, null, st);
    if ((body === null)) {
      const nr = xaAirLEmitNil(st1);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, cons([sym("switch-after-arm"), rem, defB, defBody, env, inTail, wantMv, jblk, jcnt], kstk), tail(nr));
    } else {
      return xaAirLEvalSeq(body, env, inTail, wantMv, cons([sym("switch-after-arm"), rem, defB, defBody, env, inTail, wantMv, jblk, jcnt], kstk), st1);
    }
  }
}

/** Lower a planned fast-path `case`: partition by scrutinee tag into symbol PHF, fixnum switch/BST, and remaining chain. */
export function xaAirLEmitCasePlan(subj: unknown, plan: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  const arms = nth(0n, plan);
  const defBody = nth(1n, plan);
  const symSpec = nth(2n, plan);
  const fxSpec = nth(3n, plan);
  const remItems = nth(4n, plan);
  const hasSym = al_bool((!(symSpec === null)));
  const hasFx = al_bool((!(fxSpec === null)));
  const hasRem = al_bool((!(remItems === null)));
  const ar = xaAirLCaseAllocArms(arms, new Map(), null, st);
  const abMap = nth(0n, ar);
  const armBlks = nth(1n, ar);
  const brd = xaAirLFreshBlk("csd_", nth(2n, ar));
  const defB = head(brd);
  const brj = xaAirLFreshBlk("csj_", tail(brd));
  const jblk = head(brj);
  const brn = (al_truthy(hasRem) ? xaAirLFreshBlk("csn_", tail(brj)) : cons(defB, tail(brj)));
  const nextB = head(brn);
  const brs = (al_truthy(hasSym) ? xaAirLFreshBlk("cssy_", tail(brn)) : cons(null, tail(brn)));
  const symB = head(brs);
  const bri = (al_truthy(hasFx) ? xaAirLFreshBlk("csi_", tail(brs)) : cons(null, tail(brs)));
  const intB = head(bri);
  const st1 = tail(bri);
  const st2 = ((al_truthy(hasSym) && al_truthy(hasFx)) ? (() => {
    const brc = xaAirLFreshBlk("csci_", st1);
    const chkB = head(brc);
    const wr = xaAirLEmit1("csw", "i64", "l.val.bits", [[sym("var"), subj]], tail(brc));
    const tgr = xaAirLEmit1("cstg", "i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const iss = xaAirLEmit1("cssm", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 3n]], tail(tgr));
    const sa = xaAirLCloseBlk(xaAirLBrTerm(head(iss), symB, chkB, tail(iss)), tail(iss));
    const sb = xaAirLSymcaseEmit(symB, subj, symSpec, abMap, defB, sa);
    const sc = xaAirLOpenBlkMut(chkB, null, null, sb);
    const isf = xaAirLEmit1("csfx", "b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0n]], sc);
    const sd = xaAirLCloseBlk(xaAirLBrTerm(head(isf), intB, nextB, tail(isf)), tail(isf));
    return xaAirLCaseFxEmit(intB, subj, head(wr), fxSpec, abMap, defB, sd);
  })() : (al_truthy(hasSym) ? (() => {
    const iss = xaAirLEmit1("cssm", "b1", "h.is", [[sym("imm-kind"), "symbol"], [sym("var"), subj]], st1);
    const sa = xaAirLCloseBlk(xaAirLBrTerm(head(iss), symB, nextB, tail(iss)), tail(iss));
    return xaAirLSymcaseEmit(symB, subj, symSpec, abMap, defB, sa);
  })() : (() => {
    const isf = xaAirLEmit1("csfx", "b1", "h.is", [[sym("imm-kind"), "fix"], [sym("var"), subj]], st1);
    const sa = xaAirLCloseBlk(xaAirLBrTerm(head(isf), intB, nextB, tail(isf)), tail(isf));
    return xaAirLCaseFxEmit(intB, subj, null, fxSpec, abMap, defB, sa);
  })()));
  const st3 = (
    al_truthy(hasRem)
      ? xaAirLCaseEmitRemChain(remItems, subj, abMap, defB, xaAirLOpenBlkMut(nextB, null, null, st2))
      : st2
  );
  return xaAirLStepSwArm(armBlks, defB, defBody, env, inTail, wantMv, jblk, 0n, kstk, st3);
}

/** True when leading byte `c0` can begin a special form dispatched by `xa-air-l-eval-call`. */
export function xaAirLSpecialC0P(c0: unknown): unknown {
  return (
    al_bool((c0 === 45n)) ||
    (
      al_bool((c0 >= 95n)) &&
      (al_bool((c0 <= 119n)) && al_bool((((26174493n >> (al_wrap((c0 - 95n)) & 63n)) & 1n) === 1n)))
    )
  );
}

/**
 * Rewrite a closure call with more than 1030 arguments (past the register + 1024-qword call ABI) into
 * `(apply f (list a...))`, spelled with the shadow-proof `__xa_b_` builtin aliases.
 */
export function xaAirLWideCallForm(fexpr: unknown, args: unknown): unknown {
  return [stringToSymbol("__xa_b_apply"), fexpr, cons(stringToSymbol("__xa_b_list"), args)];
}

/** Lower list expressions, sending special forms and ordinary calls through separate dispatchers. */
export function xaAirLEvalCall(expr: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if ((!al_truthy(xaAirProperListP(expr)))) {
    return xaAirLCont([sym("err"), "air-lower: improper list in call"], kstk, st);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      if ((xaListLen(args) > 1030n)) {
        return xaAirLEval(xaAirLWideCallForm(hd, args), env, inTail, wantMv, kstk, st);
      } else {
        return xaAirLEvalArgs(cons(hd, args), env, sym("call-clo"), [inTail, wantMv], kstk, st);
      }
    } else {
      const hn = symbolToString(hd);
      const argc = xaListLen(args);
      const fnSigs = xaAirLStFnsigs(st);
      const c0 = ((al_len(hn) > 0n) ? al_at(hn, 0n) : 0n);
      if (al_truthy(xaAirLSpecialC0P(c0))) {
        return xaAirLEvalCallLiteral(expr, hd, hn, argc, c0, args, env, fnSigs, inTail, wantMv, kstk, st);
      } else {
        return xaAirLEvalCallPlanned(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st);
      }
    }
  }
}

/** Lower literals, lambdas and internal forms before dispatching surface control forms. */
export function xaAirLEvalCallLiteral(expr: unknown, hd: unknown, hn: unknown, argc: unknown, c0: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if (al_equal(hn, "quote")) {
    if ((!(argc === 1n))) {
      return xaAirLCont([sym("err"), "air-lower: quote expects 1 arg"], kstk, st);
    } else {
      const qr = xaAirLQuoteEval(head(args), st);
      return xaAirLReturn([sym("ok"), head(qr)], inTail, wantMv, kstk, tail(qr));
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_vec_lit"))) {
    const r = xaAirLEmitVecDataSrc(expr, xaAirListToVec(args), st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (((c0 === 95n) && al_equal(hn, "__xa_ffi_cb"))) {
    return xaAirLLowerFfiCb(expr, inTail, wantMv, kstk, st);
  } else if (((c0 === 95n) && al_equal(hn, "__xa_uniq"))) {
    if ((argc < 2n)) {
      return xaAirLCont([sym("err"), "air-lower: malformed __xa_uniq"], kstk, st);
    } else if ((al_truthy(inTail) || (!(al_equal(wantMv, 1n))) || (!stringp(head(args))))) {
      return xaAirLEval(nth(1n, args), env, inTail, wantMv, kstk, st);
    } else {
      return xaAirLEval(nth(1n, args), env, null, 1n, cons([sym("uniq-mark"), head(args)], kstk), st);
    }
  } else if (al_equal(hn, "lambda")) {
    if ((argc < 2n)) {
      return xaAirLCont([sym("err"), "air-lower: lambda requires params and body"], kstk, st);
    } else {
      const lr = xaAirLLowerLambda(head(args), tail(args), env, st);
      if (al_truthy(xaAirErrP(head(lr)))) {
        return xaAirLCont([sym("err"), tail(head(lr))], kstk, tail(lr));
      } else {
        return xaAirLReturn([sym("ok"), tail(head(lr))], inTail, wantMv, kstk, tail(lr));
      }
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_while"))) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: __xa_while requires condition"], kstk, st);
    } else {
      const brh = xaAirLFreshBlk("wh_", st);
      const hdrB = head(brh);
      const brb = xaAirLFreshBlk("wb_", tail(brh));
      const bodyB = head(brb);
      const brx = xaAirLFreshBlk("wx_", tail(brb));
      const exitB = head(brx);
      const st1 = tail(brx);
      const __th_1 = st1;
      const __th_2 = xaAirLCloseBlk(xaAirLJumpTerm(hdrB, null, st1), __th_1);
      const __th_3 = xaAirLOpenBlkMut(hdrB, null, ["loop-header"], __th_2);
      return xaAirLEvalCond(head(args), env, bodyB, exitB, true, true, cons([sym("while-after-cond"), bodyB, exitB, tail(args), env, inTail, wantMv, hdrB], kstk), __th_3);
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_setq"))) {
    if ((!((argc === 2n) && symbolp(head(args))))) {
      return xaAirLCont([sym("err"), "air-lower: __xa_setq requires var and expr"], kstk, st);
    } else {
      const nm = symbolToString(head(args));
      const vh = xaSbGetVal(nm, env);
      if ((!(pairp(vh) && al_eq(head(vh), sym("mut"))))) {
        return xaAirLCont([sym("err"), ("air-lower: __xa_setq on non-mutable or unbound var " + nm)], kstk, st);
      } else {
        return xaAirLEval(nth(1n, args), env, null, 1n, cons([sym("setq-val"), nth(1n, vh), inTail, wantMv], kstk), st);
      }
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_raw_f64_struct"))) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: __xa_raw_f64_struct expects tag"], kstk, st);
    } else {
      return xaAirLEvalArgs(tail(args), env, sym("raw-f64-struct"), [head(args), inTail, wantMv], kstk, st);
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_raw_i64_struct"))) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: __xa_raw_i64_struct expects tag"], kstk, st);
    } else {
      return xaAirLEvalArgs(tail(args), env, sym("raw-i64-struct"), [head(args), inTail, wantMv], kstk, st);
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_raw_f64_ref"))) {
    if ((!(argc === 2n))) {
      return xaAirLCont([sym("err"), "air-lower: __xa_raw_f64_ref expects 2 args"], kstk, st);
    } else {
      const idxE = nth(1n, args);
      const ci = ((numberp(idxE) && (idxE >= 1n) && (idxE <= 6n)) ? idxE : null);
      const knf = ((ci === null) ? null : xaAirLKnownRawStructNf(120n, head(args), env, st));
      const evalList = ((ci === null) ? args : [head(args)]);
      return xaAirLEvalArgs(evalList, env, sym("raw-f64-ref"), [ci, inTail, wantMv, (numberp(knf) && al_bool((ci <= knf)))], kstk, st);
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_raw_i64_ref"))) {
    if ((!(argc === 2n))) {
      return xaAirLCont([sym("err"), "air-lower: __xa_raw_i64_ref expects 2 args"], kstk, st);
    } else {
      const idxE = nth(1n, args);
      const ci = ((numberp(idxE) && (idxE >= 1n) && (idxE <= 6n)) ? idxE : null);
      const knf = ((ci === null) ? null : xaAirLKnownRawStructNf(152n, head(args), env, st));
      const evalList = ((ci === null) ? args : [head(args)]);
      return xaAirLEvalArgs(evalList, env, sym("raw-i64-ref"), [ci, inTail, wantMv, (numberp(knf) && al_bool((ci <= knf)))], kstk, st);
    }
  } else if (((c0 === 95n) && al_equal(hn, "__xa_lam_ret"))) {
    const nr = xaAirLEmitNil(st);
    return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
  } else if (((c0 === 95n) && al_equal(hn, "__xa_plain_vec_p"))) {
    if ((!(argc === 1n))) {
      return xaAirLCont([sym("err"), "air-lower: __xa_plain_vec_p expects 1 arg"], kstk, st);
    } else {
      return xaAirLEval(nth(0n, args), env, null, 1n, cons([sym("plain-vec-p"), inTail, wantMv], kstk), st);
    }
  } else if (((c0 === 95n) &&
    (al_equal(hn, "__xa_raw_f64_struct_p") || al_equal(hn, "__xa_raw_i64_struct_p")))) {
    const sub = (al_equal(hn, "__xa_raw_f64_struct_p") ? 120n : 152n);
    if ((!(argc === 3n))) {
      return xaAirLCont([sym("err"), ("air-lower: " + (hn + " expects 3 args"))], kstk, st);
    } else {
      const nf = nth(1n, args);
      const tagSym = xaAirLUnwrapTagSym(nth(2n, args));
      if (((!numberp(nf)) || f64p(nf) || (nf < 0n) || (!(al_truthy(xaAirLFixnumFits((nf + 1n))))))) {
        return xaAirLCont([sym("err"), ("air-lower: " + (hn + " expects valid field count"))], kstk, st);
      } else if ((!symbolp(tagSym))) {
        return xaAirLCont([sym("err"), ("air-lower: " + (hn + " expects quoted symbol tag"))], kstk, st);
      } else {
        return xaAirLEval(nth(0n, args), env, null, 1n, cons([sym("raw-struct-p"), sub, nf, tagSym, inTail, wantMv], kstk), st);
      }
    }
  } else {
    return xaAirLEvalCallControl(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st);
  }
}

/** Lower lexical bindings, branches, sequencing and multiple-value forms. */
export function xaAirLEvalCallControl(hd: unknown, hn: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if (al_equal(hn, "->>")) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: ->> requires at least 1 argument"], kstk, st);
    } else {
      const vr = xaAirLValidateThreadSteps(tail(args));
      if (al_truthy(xaAirErrP(vr))) {
        return xaAirLCont([sym("err"), tail(vr)], kstk, st);
      } else if ((tail(args) === null)) {
        return xaAirLEval(head(args), env, inTail, wantMv, kstk, st);
      } else {
        return xaAirLEval(head(args), env, null, 1n, cons([sym("thread-step"), tail(args), env, inTail, wantMv], kstk), st);
      }
    }
  } else if (al_equal(hn, "progn")) {
    return xaAirLEvalSeq(args, env, inTail, wantMv, kstk, st);
  } else if (al_equal(hn, "let")) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: let requires bindings"], kstk, st);
    } else if ((!al_truthy(xaAirProperListP(head(args))))) {
      return xaAirLCont([sym("err"), "air-lower: let bindings must be proper list"], kstk, st);
    } else {
      const cr = xaAirLCheckLetBinds(head(args), new Map());
      if (al_truthy(xaAirErrP(cr))) {
        return xaAirLCont([sym("err"), tail(cr)], kstk, st);
      } else if ((head(args) === null)) {
        return xaAirLEvalSeq(tail(args), env, inTail, wantMv, kstk, st);
      } else {
        const b0 = xaAirLLetBindName(head(head(args)));
        return xaAirLEval(nth(1n, b0), env, null, 1n, cons([sym("let-rhs"), head(b0), tail(head(args)), null, tail(args), env, inTail, wantMv], kstk), st);
      }
    }
  } else if (al_equal(hn, "let*")) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: let* requires bindings"], kstk, st);
    } else if ((!al_truthy(xaAirProperListP(head(args))))) {
      return xaAirLCont([sym("err"), "air-lower: let* bindings must be proper list"], kstk, st);
    } else if ((head(args) === null)) {
      return xaAirLEvalSeq(tail(args), env, inTail, wantMv, kstk, st);
    } else {
      const b0 = xaAirLLetBindName(head(head(args)));
      if ((b0 === null)) {
        return xaAirLCont([sym("err"), "air-lower: malformed let* binding"], kstk, st);
      } else {
        const k1 = (
          (xaAirLStSetqnames(st) === null)
            ? kstk
            : cons([sym("restore-mkeys"), xaAirLStMutkeys(st)], kstk)
        );
        return xaAirLEval(nth(1n, b0), env, null, 1n, cons([sym("letstar-rhs"), head(b0), tail(head(args)), tail(args), env, inTail, wantMv], k1), st);
      }
    }
  } else if (al_equal(hn, "if")) {
    if (((argc < 2n) || (argc > 3n))) {
      return xaAirLCont([sym("err"), "air-lower: if expects 2 or 3 arguments"], kstk, st);
    } else {
      const tst = nth(0n, args);
      const thn = nth(1n, args);
      const els = ((argc === 3n) ? nth(2n, args) : null);
      const brt = xaAirLFreshBlk("thn_", st);
      const thnB = head(brt);
      const bre = xaAirLFreshBlk("els_", tail(brt));
      const elsB = head(bre);
      const st1 = tail(bre);
      return xaAirLEvalCond(tst, env, thnB, elsB, true, true, cons([sym("if-after-test"), thnB, elsB, thn, els, env, inTail, wantMv], kstk), st1);
    }
  } else if (al_equal(hn, "cond")) {
    if ((args === null)) {
      const nr = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
    } else {
      const brj = xaAirLFreshBlk("cdj_", st);
      const jblk = head(brj);
      const st1 = tail(brj);
      return xaAirLStepCondClause(args, env, inTail, wantMv, jblk, 0n, kstk, st1);
    }
  } else if (al_equal(hn, "case")) {
    if ((argc < 1n)) {
      return xaAirLCont([sym("err"), "air-lower: case expects subject"], kstk, st);
    } else {
      return xaAirLEval(head(args), env, null, 1n, cons([sym("case-subj"), tail(args), env, inTail, wantMv], kstk), st);
    }
  } else if (al_equal(hn, "and")) {
    if ((args === null)) {
      const tr = xaAirLEmitT(st);
      return xaAirLReturn([sym("ok"), head(tr)], inTail, wantMv, kstk, tail(tr));
    } else if ((tail(args) === null)) {
      return xaAirLEval(head(args), env, inTail, wantMv, kstk, st);
    } else {
      const brj = xaAirLFreshBlk("anj_", st);
      const jblk = head(brj);
      const st1 = tail(brj);
      return xaAirLEval(head(args), env, null, 1n, cons([sym("and-next"), tail(args), env, inTail, wantMv, jblk, 0n], kstk), st1);
    }
  } else if (al_equal(hn, "or")) {
    if ((args === null)) {
      const nr = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
    } else if ((tail(args) === null)) {
      return xaAirLEval(head(args), env, inTail, wantMv, kstk, st);
    } else {
      const brj = xaAirLFreshBlk("orj_", st);
      const jblk = head(brj);
      const st1 = tail(brj);
      return xaAirLEval(head(args), env, null, 1n, cons([sym("or-next"), tail(args), env, inTail, wantMv, jblk, 0n], kstk), st1);
    }
  } else if (al_equal(hn, "values")) {
    if ((argc > 8n)) {
      return xaAirLCont([sym("err"), "values: more than 8 return values not supported"], kstk, st);
    } else {
      return xaAirLEvalArgs(args, env, sym("values"), [inTail, wantMv], kstk, st);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if (((argc < 2n) || (!al_truthy(xaAirProperListP(head(args)))))) {
      return xaAirLCont([sym("err"), "air-lower: mv-let requires var list and producer"], kstk, st);
    } else {
      const vars = head(args);
      const vr = xaAirLCheckMvVars(vars, new Map());
      if (al_truthy(xaAirErrP(vr))) {
        return xaAirLCont([sym("err"), tail(vr)], kstk, st);
      } else {
        const nv = xaListLen(vars);
        const prod = nth(1n, args);
        const body = tail(tail(args));
        return xaAirLEval(prod, env, null, ((nv > 8n) ? 8n : ((nv > 0n) ? nv : 1n)), cons([sym("mvlet-prod"), vars, nv, body, env, inTail, wantMv], kstk), st);
      }
    }
  } else {
    return xaAirLEvalCallRegion(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st);
  }
}

/** Lower regions and nonlocal returns, preserving ordinary call precedence when no special form matches. */
export function xaAirLEvalCallRegion(hd: unknown, hn: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if (al_equal(hn, "with-arena")) {
    if ((args === null)) {
      const nr = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
    } else {
      const oldAd = xaAirLStAdepth(st);
      const st1 = xaAirLEmit0("h.arena.enter", null, st);
      const st2 = xaAirLStSetAdepth(st1, al_wrap((oldAd + 1n)));
      const bmv = (al_truthy(inTail) ? xaAirLRetcntCapacity(xaAirLStRetcnt(st2)) : wantMv);
      return xaAirLEvalSeq(args, env, null, bmv, cons([sym("arena-end"), oldAd, inTail, wantMv], kstk), st2);
    }
  } else if (al_equal(hn, "catch-return")) {
    if ((args === null)) {
      const nr = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, kstk, tail(nr));
    } else {
      const bmv = (al_truthy(inTail) ? xaAirLRetcntCapacity(xaAirLStRetcnt(st)) : wantMv);
      if ((bmv > 8n)) {
        return xaAirLCont([sym("err"), "air-lower: catch-return exceeds max 8 values"], kstk, st);
      } else {
        const brh = xaAirLFreshBlk("ch_", st);
        const hblk = head(brh);
        const brj = xaAirLFreshBlk("cj_", tail(brh));
        const jblk = head(brj);
        const st1 = tail(brj);
        const oldCs = xaAirLStCstack(st1);
        const curAd = xaAirLStAdepth(st1);
        const catchMkeys = xaAirLStMutkeys(st1);
        const preMvals = xaAirLStMutvals(st1);
        const st2 = xaAirLEmit0("h.catch.enter", [[sym("blk-ref"), hblk, null]], st1);
        const handler = ((bmv > 1n) ? hblk : null);
        const st3 = xaAirLStSetCstack(st2, cons([jblk, curAd, bmv, catchMkeys, handler], oldCs));
        return xaAirLEvalSeq(args, env, null, bmv, cons([sym("catch-end"), hblk, jblk, bmv, oldCs, inTail, wantMv, catchMkeys, preMvals], kstk), st3);
      }
    }
  } else if (al_equal(hn, "return-val")) {
    const cs = xaAirLStCstack(st);
    if ((argc > 1n)) {
      return xaAirLCont([sym("err"), "air-lower: return-val expects at most 1 arg"], kstk, st);
    } else if ((args === null)) {
      const nr = xaAirLEmitNil(st);
      return xaAirLCont([sym("ok"), head(nr)], cons([sym("ret-val-done")], kstk), tail(nr));
    } else if ((!(cs === null))) {
      const cmv = nth(2n, head(cs));
      return xaAirLEval(head(args), env, null, cmv, cons([sym("ret-val-done")], kstk), st);
    } else {
      const rmv = xaAirLRetcntCapacity(xaAirLInferExprRetcnt(head(args), env, cons(fnSigs, true)));
      if ((rmv > 8n)) {
        return xaAirLCont([sym("err"), "air-lower: return-val exceeds max 8 return values"], kstk, st);
      } else {
        return xaAirLEval(head(args), env, null, rmv, cons([sym("ret-val-done")], kstk), st);
      }
    }
  } else {
    return xaAirLEvalCallPlanned(hd, hn, argc, args, env, fnSigs, inTail, wantMv, kstk, st);
  }
}

/** Plan and lower a non-special-form symbol-headed call (direct function, builtin, FBIP, or closure). */
export function xaAirLEvalCallPlanned(hd: unknown, hn: unknown, argc: unknown, args: unknown, env: unknown, fnSigs: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if (((argc > 1030n) && (!al_truthy(xaBiAliasP(hn))) && al_truthy(xaSbHasP(hn, env)))) {
    return xaAirLEval(xaAirLWideCallForm(hd, args), env, inTail, wantMv, kstk, st);
  } else if (((argc > 1031n) &&
    (al_equal(hn, "__xa_b_funcall") ||
      (al_equal(hn, "funcall") && (xaSbHasP(hn, env) === null) && (xaSbHasP(hn, fnSigs) === null))))) {
    return xaAirLEval(xaAirLWideCallForm(head(args), tail(args)), env, inTail, wantMv, kstk, st);
  } else {
    const pr = xaAirLPlanCallOpts(hn, argc, args, env, fnSigs, inTail, wantMv, xaAirLPureCloOkP(st));
    if (al_truthy(xaAirErrP(pr))) {
      return xaAirLCont([sym("err"), tail(pr)], kstk, st);
    } else {
      const plan = tail(pr);
      const tag = nth(0n, plan);
      const data = nth(1n, plan);
      if (al_eq(tag, sym("call-clo-sym"))) {
        return xaAirLEvalArgs(cons(hd, args), env, sym("call-clo"), data, kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(nth(0n, data), "rt_b_funcall") &&
        pairp(args) &&
        symbolp(head(args)) &&
        (!(head(args) === null)) &&
        (!(al_eq(head(args), true))) &&
        al_truthy((() => {
          const fnm = symbolToString(head(args));
          const sig = ((al_truthy(xaBiAliasP(fnm)) || al_truthy(xaSbHasP(fnm, env))) ? null : xaSbGetVal(fnm, fnSigs));
          return (al_bool((!(sig === null))) && al_bool((xaListLen(tail(args)) === nth(0n, sig))));
        })()))) {
        const fnm = symbolToString(head(args));
        const sig = xaSbGetVal(fnm, fnSigs);
        return xaAirLEvalArgs(tail(args), env, sym("call-fn"), [fnm, nth(1n, sig), nth(2n, sig), inTail, wantMv, nth(3n, sig), nth(4n, sig)], kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(nth(0n, data), "rt_b_apply") &&
        al_truthy(inTail) &&
        al_truthy(xaAirLApplySpreadP(args, env, fnSigs)))) {
        return xaAirLEval(cons(stringToSymbol("__xa_b_funcall"), xaAirLApplySpreadArgs(args, null)), env, inTail, wantMv, kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(hn, "apply") &&
        al_truthy(inTail) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xaAirProperListP(args)) &&
        (xaListLen(args) <= 7n) &&
        (xaAirLStAdepth(st) === 0n) &&
        (xaAirLStCstack(st) === null) &&
        (al_truthy(xaAirLPureCloOkP(st)) ||
          (!(nth(1n, data) === null)) ||
          al_truthy(xaAirLDirectCalleeSymP(head(args), env, fnSigs))) &&
        al_truthy((() => {
          const tg = xaAirLTailRetguardKind(st);
          return (al_bool((tg === null)) || stringp(tg));
        })()))) {
        return xaAirLEval(xaAirLApplyDispatch(args, env, fnSigs), env, inTail, wantMv, kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(nth(0n, data), "rt_b_f64") &&
        (argc === 1n) &&
        al_truthy((() => {
          const a0 = head(args);
          return (f64p(a0) ? true : (numberp(a0) ? xaAirLFixnumFits(a0) : null));
        })()))) {
        const a0 = head(args);
        const r = xaAirLEmitF64((f64p(a0) ? a0 : f64(a0)), st);
        return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
      } else if ((al_eq(tag, sym("prim-h")) &&
        (al_equal(nth(0n, data), "h.fx.shl") || al_equal(nth(0n, data), "h.fx.shr")) &&
        (argc === 2n) &&
        numberp(nth(1n, args)) &&
        (!(f64p(nth(1n, args)))) &&
        (!(al_equal(nth(1n, args), al_mod(nth(1n, args), 64n)))))) {
        return xaAirLEvalArgs([head(args), al_mod(nth(1n, args), 64n)], env, tag, data, kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(nth(0n, data), "rt_b_reverse") &&
        (argc === 1n) &&
        al_truthy(xaAirLFbipVarP(0n, head(args), env, st)))) {
        return xaAirLEvalArgs(args, env, sym("prim-call-rt"), ["rt_fbip_reverse", null, inTail, wantMv], kstk, st);
      } else if ((al_eq(tag, sym("prim-h")) &&
        al_equal(nth(0n, data), "h.map.put") &&
        (argc === 3n) &&
        al_truthy(xaAirLFbipVarP(1n, head(args), env, st)))) {
        return xaAirLEvalArgs(args, env, sym("prim-call-rt"), ["rt_fbip_map_put", null, inTail, wantMv], kstk, st);
      } else if (((argc === 1n) &&
        ((al_eq(tag, sym("prim-h")) && al_equal(nth(0n, data), "h.vec.len")) ||
          (al_eq(tag, sym("prim-call-rt")) && al_equal(nth(0n, data), "rt_b_len"))) &&
        numberp(xaAirLKnownRawStructNf(104n, head(args), env, st)))) {
        const r = xaAirLEmitInt(xaAirLKnownRawStructNf(104n, head(args), env, st), st);
        return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
      } else if (((argc === 2n) &&
        ((al_eq(tag, sym("prim-h")) && al_equal(nth(0n, data), "h.vec.ref")) ||
          (al_eq(tag, sym("prim-call-rt")) && al_equal(nth(0n, data), "rt_b_at"))) &&
        numberp(nth(1n, args)) &&
        (!(f64p(nth(1n, args)))) &&
        al_truthy((() => {
          const kn = xaAirLKnownRawStructNf(104n, head(args), env, st);
          const idx = nth(1n, args);
          const isAt = al_eq(tag, sym("prim-call-rt"));
          return (
            numberp(kn)
              ? (
                ((idx >= 0n) && (idx < kn))
                  ? true
                  : (al_truthy(isAt) ? (al_bool((idx < 0n)) && al_bool(((kn + idx) >= 0n))) : null)
              )
              : null
          );
        })()))) {
        const kn = xaAirLKnownRawStructNf(104n, head(args), env, st);
        const idx = nth(1n, args);
        const slot = ((idx < 0n) ? al_wrap((kn + idx)) : idx);
        const vn = xaSbGetVal(symbolToString(head(args)), env);
        const r = xaAirLEmit1("tv", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), vn], [sym("imm-i"), al_wrap((11n + al_wrap((8n * slot))))]], st);
        return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
      } else if (((al_eq(tag, sym("prim-h")) || al_eq(tag, sym("prim-call-rt"))) &&
        ((argc === 3n) || al_truthy(stringEqAt(xaBiName(hn), 0n, "strbuf-"))) &&
        (!(xaAirLFbipUpdLbl(hn, args, env, st) === null)))) {
        return xaAirLEvalArgs(args, env, sym("prim-call-rt"), [
          xaAirLFbipUpdLbl(hn, args, env, st),
          (al_eq(tag, sym("prim-call-rt")) ? nth(1n, data) : null),
          inTail,
          wantMv
        ], kstk, st);
      } else if ((al_eq(tag, sym("prim-call-rt")) &&
        al_equal(nth(0n, data), "rt_b_send") &&
        (argc === 2n) &&
        (!(xaAirLSendMoveKind(nth(1n, args), env, st) === null)))) {
        return xaAirLEvalArgs(args, env, sym("prim-call-rt"), [
          "rt_b_send",
          nth(1n, data),
          inTail,
          wantMv,
          [["send-move", xaAirLSendMoveKind(nth(1n, args), env, st)]]
        ], kstk, st);
      } else {
        return xaAirLEvalArgs(args, env, tag, data, kstk, st);
      }
    }
  }
}

/**
 * Packed vector kind ("i64-vec" or "f64-vec") of a uniquely owned `send` message, else nil. Only stock-inert
 * metadata: the `send-move` attr it yields is read solely by the opt-in ACR pass (`rt_acr_send_move`).
 */
export function xaAirLSendMoveKind(e: unknown, env: unknown, st: unknown): unknown {
  const ub = xaAirLUniqExprBase(e, env, st);
  if ((al_equal(ub, "i64-vec") || al_equal(ub, "f64-vec"))) {
    return ub;
  } else {
    return null;
  }
}

/**
 * Test whether symbol expression `arg-expr` resolves in `env` to an unshadowed FBIP linear-ownership parameter
 * in slot `kind-idx` (0=rlin, 1=mlin) of the current function's FBIP table.
 */
export function xaAirLFbipVarP(kindIdx: unknown, argExpr: unknown, env: unknown, st: unknown): unknown {
  const fb = xaAirLStFbip(st);
  if (((fb === null) || (!symbolp(argExpr)))) {
    return null;
  } else {
    const fm = nth(kindIdx, fb);
    if ((fm === null)) {
      return null;
    } else {
      const vh = xaSbGetVal(symbolToString(argExpr), env);
      return (stringp(vh) ? xaSbHasP(vh, fm) : null);
    }
  }
}

/** Element `i` of a list, or nil past its end. */
export function xaAirLNthOrNil(xs: unknown, i: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if ((i <= 0n)) {
    return head(xs);
  } else {
    return xaAirLNthOrNil(tail(xs), al_wrap((i - 1n)));
  }
}

/** The function's FBIP slot `(rlin-map mlin-map known-struct-map uniq-map uniq-pending)` with element `i` replaced. */
export function xaAirLStSetFbipAt(st: unknown, i: unknown, v: unknown): unknown {
  const fb = xaAirLStFbip(st);
  return xaAirLStSetFbip(st, [
    ((i === 0n) ? v : xaAirLNthOrNil(fb, 0n)),
    ((i === 1n) ? v : xaAirLNthOrNil(fb, 1n)),
    ((i === 2n) ? v : xaAirLNthOrNil(fb, 2n)),
    ((i === 3n) ? v : xaAirLNthOrNil(fb, 3n)),
    ((i === 4n) ? v : xaAirLNthOrNil(fb, 4n))
  ]);
}

/**
 * Key of a uniquely owned binding: the variable name and the SSA value it is bound to (so an alias under another
 * name, or a rebinding, never inherits the ownership).
 */
export function xaAirLUniqKey(nm: unknown, v: unknown): unknown {
  return (nm + (" " + v));
}

/**
 * Record that the `__xa_uniq` (`!T` let initializer) result `v` owns a container of `base` at the current arena
 * depth; the binding that receives it (`xa-air-l-uniq-bind`) claims the ownership.
 */
export function xaAirLUniqPend(st: unknown, v: unknown, base: unknown): unknown {
  const pm = xaAirLNthOrNil(xaAirLStFbip(st), 4n);
  return xaAirLStSetFbipAt(st, 4n, xaSbPut(v, cons(base, xaAirLStAdepth(st)), ((pm === null) ? new Map() : pm)));
}

/**
 * Track unique ownership through a lexical binding of `nm` to `v`, mirroring the `__u:` entries: binding a
 * pending `__xa_uniq` result makes `nm` its owner; any other binding of `nm` to `v` drops a stale ownership.
 */
export function xaAirLUniqBind(st: unknown, nm: unknown, v: unknown): unknown {
  const fb = xaAirLStFbip(st);
  const um = xaAirLNthOrNil(fb, 3n);
  const pm = xaAirLNthOrNil(fb, 4n);
  if ((!stringp(v))) {
    return st;
  } else if (((!(pm === null)) && al_truthy(xaSbHasP(v, pm)))) {
    return xaAirLStSetFbipAt(xaAirLStSetFbipAt(st, 4n, mapDel(pm, v)), 3n, xaSbPut(xaAirLUniqKey(nm, v), xaSbGetVal(v, pm), ((um === null) ? new Map() : um)));
  } else if (((!(um === null)) && al_truthy(xaSbHasP(xaAirLUniqKey(nm, v), um)))) {
    return xaAirLStSetFbipAt(st, 3n, mapDel(um, xaAirLUniqKey(nm, v)));
  } else {
    return st;
  }
}

/** Container kind owned by the immutable variable `e` names in `env`, when it was created at the current arena depth. */
export function xaAirLUniqSymBase(e: unknown, env: unknown, st: unknown): unknown {
  const um = xaAirLNthOrNil(xaAirLStFbip(st), 3n);
  if (((um === null) || (!symbolp(e)) || (e === null) || al_eq(e, true))) {
    return null;
  } else {
    const nm = symbolToString(e);
    const vh = xaSbGetVal(nm, env);
    const ent = (stringp(vh) ? xaSbGetVal(xaAirLUniqKey(nm, vh), um) : null);
    if ((pairp(ent) && al_equal(tail(ent), xaAirLStAdepth(st)))) {
      return head(ent);
    } else {
      return null;
    }
  }
}

/** Builtins always allocating a fresh container, mapped to its kind, else nil. */
export function xaAirLUniqFreshBase(bn: unknown, argc: unknown): unknown {
  if (((argc === 1n) && al_equal(bn, "strbuf-new"))) {
    return "strbuf";
  } else if (al_equal(bn, "vec")) {
    return "vec";
  } else if (((al_equal(bn, "make-map") || al_equal(bn, "map")) && (argc === 0n))) {
    return "map";
  } else if ((((argc === 2n) && (al_equal(bn, "i64-vec-make") || al_equal(bn, "ffi-read-i64-vec"))) ||
    ((argc === 1n) && al_equal(bn, "i64-vec-from-list")))) {
    return "i64-vec";
  } else if ((((argc === 1n) && al_equal(bn, "f64-vec-from-list")) ||
    ((argc === 2n) &&
      (al_equal(bn, "f64-vec-add") ||
        al_equal(bn, "f64-vec-mul") ||
        al_equal(bn, "f64-vec-scale") ||
        al_equal(bn, "ffi-read-f64-vec"))))) {
    return "f64-vec";
  } else if ((((argc === 1n) && al_equal(bn, "f32-vec-from-list")) ||
    ((argc === 2n) &&
      (al_equal(bn, "f32-vec-make") || al_equal(bn, "f32-vec-add") || al_equal(bn, "f32-vec-scale"))))) {
    return "f32-vec";
  } else if ((((argc === 1n) && al_equal(bn, "i32-vec-from-list")) ||
    ((argc === 2n) && (al_equal(bn, "i32-vec-make") || al_equal(bn, "i32-vec-add"))))) {
    return "i32-vec";
  } else if ((((argc === 1n) && al_equal(bn, "u8-vec-from-list")) ||
    ((argc === 2n) &&
      (al_equal(bn, "u8-vec-make") ||
        al_equal(bn, "ffi-read-bytes") ||
        al_equal(bn, "sys-fd-read-bytes"))))) {
    return "u8-vec";
  } else {
    return null;
  }
}

/** Argument index of the container an ownership-preserving update builtin returns, else -1. */
export function xaAirLUniqUpdIdx(bn: unknown, argc: unknown): unknown {
  if ((al_truthy(xaStrbufUpdateP(bn, argc)) || ((argc === 1n) && al_equal(bn, "strbuf-clear!")))) {
    return 0n;
  } else if (((argc === 3n) && al_equal(bn, "f64-vec-axpy"))) {
    return 2n;
  } else if (((argc === 3n) &&
    (al_equal(bn, "put") ||
      al_equal(bn, "vec-set") ||
      al_equal(bn, "i64-vec-set") ||
      al_equal(bn, "f64-vec-set") ||
      al_equal(bn, "f32-vec-set") ||
      al_equal(bn, "i32-vec-set") ||
      al_equal(bn, "u8-vec-set") ||
      al_equal(bn, "u8-vec-copy-str") ||
      al_equal(bn, "map-put") ||
      al_equal(bn, "ffi-read-f64-vec-into!")))) {
    return 0n;
  } else {
    return -1n;
  }
}

/**
 * Container kind of a uniquely owned value an expression yields: an owning variable,
 * a `__xa_uniq` initializer, a fresh-container builtin, or an update chain on one; else nil.
 */
export function xaAirLUniqExprBase(e: unknown, env: unknown, st: unknown): unknown {
  if (symbolp(e)) {
    return xaAirLUniqSymBase(e, env, st);
  } else if ((!(pairp(e) && symbolp(head(e)) && al_truthy(xaAirProperListP(e))))) {
    return null;
  } else {
    const hn = symbolToString(head(e));
    const args = tail(e);
    const argc = xaListLen(args);
    if (al_equal(hn, "__xa_uniq")) {
      if (pairp(tail(args))) {
        return xaAirLUniqExprBase(nth(1n, args), env, st);
      } else {
        return null;
      }
    } else if (((!al_truthy(xaBiAliasP(hn))) &&
      (al_truthy(xaSbHasP(hn, env)) || al_truthy(xaSbHasP(hn, xaAirLStFnsigs(st)))))) {
      return null;
    } else {
      const bn = xaBiName(hn);
      const fp = xaAirLUniqFreshBase(bn, argc);
      const ui = ((fp === null) ? xaAirLUniqUpdIdx(bn, argc) : -1n);
      if ((!(fp === null))) {
        return fp;
      } else if ((ui >= 0n)) {
        return xaAirLUniqExprBase(nth(ui, args), env, st);
      } else {
        return null;
      }
    }
  }
}

/** In-place `rt_fbip_*` routine for an update on a uniquely owned container, else nil. */
export function xaAirLFbipUpdLbl(hn: unknown, args: unknown, env: unknown, st: unknown): unknown {
  const bn = xaBiName(hn);
  if ((al_truthy(stringEqAt(bn, 0n, "strbuf-")) &&
    (al_truthy(xaStrbufUpdateP(bn, xaListLen(args))) ||
      (al_equal(bn, "strbuf-clear!") && (xaListLen(args) === 1n))))) {
    if (al_equal(xaAirLUniqExprBase(head(args), env, st), "strbuf")) {
      return ("rt_fbip" + al_sub((nth(1n, xaBuiltinInfo(bn))), 4n, al_len(nth(1n, xaBuiltinInfo(bn)))));
    } else {
      return null;
    }
  } else if (al_equal(bn, "put")) {
    const ub = xaAirLUniqExprBase(head(args), env, st);
    if (al_equal(ub, "map")) {
      return "rt_fbip_map_put";
    } else if (al_equal(ub, "i64-vec")) {
      return "rt_fbip_i64_vec_set";
    } else if (al_equal(ub, "f64-vec")) {
      return "rt_fbip_f64_vec_set";
    } else if (al_equal(ub, "f32-vec")) {
      return "rt_fbip_f32_vec_set";
    } else if (al_equal(ub, "i32-vec")) {
      return "rt_fbip_i32_vec_set";
    } else if (al_equal(ub, "u8-vec")) {
      return "rt_fbip_u8_vec_set";
    } else if (al_equal(ub, "vec")) {
      return "rt_fbip_vec_set";
    } else {
      return null;
    }
  } else if (al_equal(bn, "f64-vec-axpy")) {
    if ((xaAirLUniqExprBase(nth(2n, args), env, st) === null)) {
      return null;
    } else {
      return "rt_fbip_f64_vec_axpy";
    }
  } else if (al_equal(bn, "u8-vec-copy-str")) {
    if (al_equal(xaAirLUniqExprBase(head(args), env, st), "u8-vec")) {
      return "rt_fbip_u8_vec_copy_str";
    } else {
      return null;
    }
  } else if (al_equal(bn, "ffi-read-f64-vec-into!")) {
    if (al_equal(xaAirLUniqExprBase(head(args), env, st), "f64-vec")) {
      return "rt_fbip_ffi_read_f64_vec_into";
    } else {
      return null;
    }
  } else if ((!(al_equal(bn, "vec-set") ||
    al_equal(bn, "i64-vec-set") ||
    al_equal(bn, "f64-vec-set") ||
    al_equal(bn, "f32-vec-set") ||
    al_equal(bn, "i32-vec-set") ||
    al_equal(bn, "u8-vec-set") ||
    al_equal(bn, "map-put")))) {
    return null;
  } else if ((xaAirLUniqExprBase(head(args), env, st) === null)) {
    return null;
  } else if (al_equal(bn, "vec-set")) {
    return "rt_fbip_vec_set";
  } else if (al_equal(bn, "map-put")) {
    return "rt_fbip_map_put";
  } else {
    return ("rt_fbip_" + (al_sub(bn, 0n, al_wrap((al_len(bn) - 8n))) + "_vec_set"));
  }
}

/** Map a list of certified FBIP parameter names through the function's entry environment into SSA-name lookup maps. */
export function xaAirLFbipBindMap(pnames: unknown, env: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return acc;
  } else {
    const vh = xaSbGetVal(head(pnames), env);
    return xaAirLFbipBindMap(tail(pnames), env, (stringp(vh) ? xaSbPut(vh, true, acc) : acc));
  }
}

/** Collect certified FBIP linear-ownership parameter names `(rlin-names mlin-names)` for `fname` from `-O2` `lintbl`. */
export function xaAirLCmodFbipPnamesLoop(fname: unknown, pnames: unknown, cmod: unknown, rAcc: unknown, mAcc: unknown): unknown {
  if ((pnames === null)) {
    if (((rAcc === null) && (mAcc === null))) {
      return null;
    } else {
      return [rAcc, mAcc];
    }
  } else {
    const pn = head(pnames);
    return xaAirLCmodFbipPnamesLoop(fname, tail(pnames), cmod, (al_truthy(xaO2ParamRlinP(fname, pn, cmod)) ? cons(pn, rAcc) : rAcc), (al_truthy(xaO2ParamMlinP(fname, pn, cmod)) ? cons(pn, mAcc) : mAcc));
  }
}

/**
 * Desugar of a tail (apply f p1..pk L) with runtime list L. f/p/L are evaluated once, in order.
 * Synthesize a numbered temporary symbol (`pfx + i`) used in tail `apply` desugaring.
 */
export function xaAirLApSym(pfx: unknown, i: unknown): unknown {
  return stringToSymbol((pfx + numberToString(i)));
}

/** Generate a list of `n` numbered temporary parameter symbols for tail `apply` prefix arguments. */
export function xaAirLApNames(pfx: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirLApNames(pfx, al_wrap((i + 1n)), n, cons(xaAirLApSym(pfx, i), acc));
  }
}

/** Pair temporary symbols with prefix argument expressions into `let*` binding forms. */
export function xaAirLApBinds(names: unknown, exprs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaAirLApBinds(tail(names), tail(exprs), cons([head(names), head(exprs)], acc));
  }
}

/**
 * (cdr^i lv)
 * Build nested `__xa_b_cdr` calls indexing the i-th tail of a runtime `apply` argument list.
 */
export function xaAirLApTailExpr(lv: unknown, i: unknown): unknown {
  if ((i === 0n)) {
    return lv;
  } else {
    return xaAirLApTailExpr([stringToSymbol("__xa_b_cdr"), lv], al_wrap((i - 1n)));
  }
}

/** Build `(__xa_b_car (cdr^i lv))` extraction forms for elements `0..n-1` of a runtime `apply` list. */
export function xaAirLApElems(lv: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirLApElems(lv, al_wrap((i + 1n)), n, cons([stringToSymbol("__xa_b_car"), xaAirLApTailExpr(lv, i)], acc));
  }
}

/** Build `(__xa_b_pairp (cdr^i lv))` guards verifying a runtime `apply` list has at least `n` cons cells. */
export function xaAirLApPairs(lv: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirLApPairs(lv, al_wrap((i + 1n)), n, cons([stringToSymbol("__xa_b_pairp"), xaAirLApTailExpr(lv, i)], acc));
  }
}

/** Construct one `cond` branch matching an exact `n`-element runtime list and tail-calling via `__xa_b_funcall`. */
export function xaAirLApClause(fv: unknown, pnames: unknown, lv: unknown, n: unknown): unknown {
  return [
    cons(
      stringToSymbol("and"),
      append(xaAirLApPairs(lv, 0n, n, null), [[stringToSymbol("__xa_b_null"), xaAirLApTailExpr(lv, n)]])
    ),
    cons(stringToSymbol("__xa_b_funcall"), cons(fv, append(pnames, xaAirLApElems(lv, 0n, n, null))))
  ];
}

/** Generate `cond` dispatch clauses for runtime `apply` list lengths from `n` up to `max`. */
export function xaAirLApClauses(fv: unknown, pnames: unknown, lv: unknown, n: unknown, max_2: unknown, acc: unknown): unknown {
  if ((n > max_2)) {
    return reverse(acc);
  } else {
    return xaAirLApClauses(fv, pnames, lv, al_wrap((n + 1n)), max_2, cons(xaAirLApClause(fv, pnames, lv, n), acc));
  }
}

/**
 * Desugar a tail `(apply f p1..pk L)` into a `let*` + `cond` dispatching list lengths up to 6 total args
 * to guaranteed tail `__xa_b_funcall` calls.
 */
export function xaAirLApplyDispatch(args: unknown, env: unknown, fnSigs: unknown): unknown {
  const f = head(args);
  const k = al_wrap((xaListLen(args) - 2n));
  const ps = tail(reverse(tail(reverse(args))));
  const lexpr = head(reverse(args));
  const direct = xaAirLDirectCalleeSymP(f, env, fnSigs);
  const fsym = stringToSymbol("__xa_ap_f");
  const fv = (al_truthy(direct) ? f : fsym);
  const pnames = xaAirLApNames("__xa_ap_a", 0n, k, null);
  const lv = stringToSymbol("__xa_ap_l");
  const binds = append(
    (al_truthy(direct) ? null : [[fsym, f]]),
    append(xaAirLApBinds(pnames, ps, null), [[lv, lexpr]])
  );
  const clauses = xaAirLApClauses(fv, pnames, lv, 0n, al_wrap((6n - k)), null);
  const fallback = [1n, cons(stringToSymbol("__xa_b_apply"), cons(fv, append(pnames, [lv])))];
  return [stringToSymbol("let*"), binds, cons(stringToSymbol("cond"), append(clauses, [fallback]))];
}

/** (apply f p... (list e...)) whose last argument is a literal (list ...) call of the builtin list */
export function xaAirLApplySpreadP(args: unknown, env: unknown, fnSigs: unknown): unknown {
  return (
    pairp(args)
      ? (
        pairp(tail(args))
          ? (
            al_truthy(xaAirProperListP(args))
              ? (() => {
                const l = head(reverse(args));
                return (
                  pairp(l)
                    ? (
                      al_truthy(xaAirProperListP(l))
                        ? (
                          symbolp(head(l)) &&
                          (
                            al_equal(symbolToString(head(l)), "list") &&
                            (
                              al_bool((xaSbHasP("list", env) === null)) &&
                              (
                                al_bool((xaSbHasP("list", fnSigs) === null)) &&
                                al_bool((al_wrap((xaListLen(args) + xaListLen(tail(l)))) <= 1031n))
                              )
                            )
                          )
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

/** Splice the trailing literal `(list ...)` elements directly into the preceding `apply` argument list. */
export function xaAirLApplySpreadArgs(args: unknown, acc: unknown): unknown {
  if ((tail(args) === null)) {
    return append(reverse(acc), tail(head(args)));
  } else {
    return xaAirLApplySpreadArgs(tail(args), cons(head(args), acc));
  }
}

/** Populate a `name -> retcnt` map by iterating over all keys of the module function signature table. */
export function xaAirLFnsigsRetmapKeys(ks: unknown, fnSigs: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const k = head(ks);
    const sig = xaSbGetVal(k, fnSigs);
    return xaAirLFnsigsRetmapKeys(tail(ks), fnSigs, xaSbPut(k, nth(1n, sig), m));
  }
}

/** Project the module `fn-sigs` table down to a `name -> retcnt` map for return-arity inference. */
export function xaAirLFnsigsToRetmap(fnSigs: unknown): unknown {
  return xaAirLFnsigsRetmapKeys(mapKeys(fnSigs), fnSigs, new Map());
}

/**
 * Check whether a symbol name denotes any recognized builtin or primitive (used for first-class builtin
 * closure references and purity checks).
 */
export function xaAirLBuiltinSymP(hn: unknown): unknown {
  return (
    al_bool((!(xaAirLPredKind(hn) === null))) ||
    (
      al_bool((!(xaAirLCmpOp(hn) === null))) ||
      (
        al_bool((!(xaAirLUnaryHOp(hn) === null))) ||
        (
          al_bool((!(xaAirLCompoundPairOps(hn) === null))) ||
          (
            al_bool((!(xaAirLBinaryHOp(hn) === null))) ||
            (
              al_bool((!(xaAirLTernaryHOp(hn) === null))) ||
              (
                al_bool((!(xaAirLRtBuiltin(hn) === null))) ||
                (
                  al_equal(hn, "+") ||
                  (
                    al_equal(hn, "-") ||
                    (
                      al_equal(hn, "*") ||
                      (
                        al_equal(hn, "/") ||
                        (
                          al_equal(hn, "fx-") ||
                          (
                            al_equal(hn, "list") ||
                            (
                              al_equal(hn, "vec") ||
                              (
                                al_equal(hn, "map") ||
                                (
                                  al_equal(hn, "cat") ||
                                  (
                                    al_equal(hn, "string-append") ||
                                    (
                                      al_equal(hn, "not") ||
                                      (al_equal(hn, "null") || (al_equal(hn, "error") || al_equal(hn, "__xa_contract_fail")))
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

/**
 * Main AST expression lowering entry: emit constants, resolve variables/functions/builtins as values, or
 * dispatch list forms to `xa-air-l-eval-call`.
 */
export function xaAirLEval(expr: unknown, env: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if ((expr === null)) {
    const r = xaAirLEmitNil(st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if ((al_eq(expr, true) && (xaSbHasP("t", env) === null))) {
    const r = xaAirLEmitT(st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (numberp(expr)) {
    const r = xaAirLEmitInt(expr, st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (f64p(expr)) {
    const r = xaAirLEmitF64(expr, st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (stringp(expr)) {
    const r = xaAirLEmitStrConst(expr, st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (vecp(expr)) {
    const r = xaAirLEmitVecData(expr, st);
    return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
  } else if (symbolp(expr)) {
    const nm = symbolToString(expr);
    const isAlias = xaBiAliasP(nm);
    const bnm = (al_truthy(isAlias) ? xaBiName(nm) : nm);
    const vh = (al_truthy(isAlias) ? null : xaSbGetVal(nm, env));
    const fh = (al_truthy(isAlias) ? null : xaSbGetVal(nm, xaAirLStFnsigs(st)));
    if ((!(vh === null))) {
      return xaAirLReturn([sym("ok"), xaAirLLookupVar(vh, st)], inTail, wantMv, kstk, st);
    } else if ((!(fh === null))) {
      const fcaps = nth(2n, fh);
      const attrs = xaAirLCapsAttrs(fcaps);
      const st0 = xaAirLStAddCap(st, fcaps);
      const r = xaAirLEmit1Attrs("clo", "val", "h.clo.new", [[sym("imm-sym"), nm]], attrs, st0);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else if ((al_truthy(xaAirLBuiltinSymP(bnm)) && al_truthy(xaAirLInlineOnlyBuiltinP(bnm)))) {
      const lr = xaAirLLowerLambda([sym("__xa_fp_x")], [[stringToSymbol(("__xa_b_" + bnm)), sym("__xa_fp_x")]], null, st);
      if (al_truthy(xaAirErrP(head(lr)))) {
        return xaAirLCont([sym("err"), tail(head(lr))], kstk, tail(lr));
      } else {
        return xaAirLReturn([sym("ok"), tail(head(lr))], inTail, wantMv, kstk, tail(lr));
      }
    } else if (al_truthy(xaAirLBuiltinSymP(bnm))) {
      const bi = xaAirLRtBuiltin(bnm);
      const cap0 = ((bi === null) ? xaOpRequiredCap(bnm) : nth(3n, bi));
      const cap = ((al_equal(cap0, "dyn") && al_truthy(xaAirLPureCloOkP(st))) ? null : cap0);
      const attrs = ((cap === null) ? null : [["cap", cap]]);
      const st0 = ((cap === null) ? st : xaAirLStAddCap(st, xaAirCapBit(cap)));
      const r = xaAirLEmit1Attrs("clo", "val", "h.clo.new", [[sym("imm-sym"), nm]], attrs, st0);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else if (al_equal(nm, "t")) {
      const r = xaAirLEmitT(st);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else if (al_equal(nm, "nil")) {
      const r = xaAirLEmitNil(st);
      return xaAirLReturn([sym("ok"), head(r)], inTail, wantMv, kstk, tail(r));
    } else {
      return xaAirLCont([sym("err"), ("Unbound variable: " + nm)], kstk, st);
    }
  } else if (pairp(expr)) {
    return xaAirLEvalCall(expr, env, inTail, wantMv, kstk, st);
  } else {
    return xaAirLCont([sym("err"), "air-lower: unsupported expression form"], kstk, st);
  }
}

/**
 * Identify continuation frame tags that simply propagate an already-terminated (`term`) control-flow
 * result upward without emitting dead code.
 */
export function xaAirLContTermPassP(tag: unknown): unknown {
  return (
    al_eq(tag, sym("seq")) ||
    (
      al_eq(tag, sym("args-next")) ||
      (
        al_eq(tag, sym("thread-step")) ||
        (
          al_eq(tag, sym("let-rhs")) ||
          (
            al_eq(tag, sym("letstar-rhs")) ||
            (
              al_eq(tag, sym("mvlet-prod")) ||
              (
                al_eq(tag, sym("setq-val")) ||
                (
                  al_eq(tag, sym("cond-val")) ||
                  (
                    al_eq(tag, sym("cond-null")) ||
                    (
                      al_eq(tag, sym("cond-cmp-l")) ||
                      (
                        al_eq(tag, sym("cond-cmp-r")) ||
                        (
                          al_eq(tag, sym("cond-is")) ||
                          (
                            al_eq(tag, sym("cond-plain-vec-p")) ||
                            (
                              al_eq(tag, sym("cond-raw-struct-p")) ||
                              (
                                al_eq(tag, sym("cond-seq")) ||
                                (
                                  al_eq(tag, sym("cond-env-exit")) ||
                                  (
                                    al_eq(tag, sym("cond-let-rhs")) ||
                                    (
                                      al_eq(tag, sym("cond-letstar-rhs")) ||
                                      (
                                        al_eq(tag, sym("case-subj")) ||
                                        (
                                          al_eq(tag, sym("ret-val-done")) ||
                                          (
                                            al_eq(tag, sym("val-null")) ||
                                            (
                                              al_eq(tag, sym("val-is")) ||
                                              (
                                                al_eq(tag, sym("val-cmp")) ||
                                                (
                                                  al_eq(tag, sym("bin-with-val")) ||
                                                  (
                                                    al_eq(tag, sym("pair2")) ||
                                                    (al_eq(tag, sym("plain-vec-p")) || al_eq(tag, sym("raw-struct-p")))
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

/**
 * Lower `__xa_plain_vec_p`: return `t` iff `v` is a tag-5 boxed vector with subtag 104 (excluding raw structs
 * 120/152). The vec-family test uses `h.is` and the subtag read goes through an `h.refine (kind vec)` justified
 * by it, so the `-5` header offset stays inside a verified AIR-H kind window.
 */
export function xaAirLEmitPlainVecP(v: unknown, inTail: unknown, wantMv: unknown, rem: unknown, st: unknown): unknown {
  const kr = xaAirLEmit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), v]], st);
  const bh = xaAirLFreshBlk("pvh_", tail(kr));
  const bok = xaAirLFreshBlk("pvo_", tail(bh));
  const bf = xaAirLFreshBlk("pvf_", tail(bok));
  const bj = xaAirLFreshBlk("pvj_", tail(bf));
  const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(kr), head(bh), head(bf), tail(bj)), tail(bj));
  const st2 = xaAirLOpenBlkMut(head(bh), null, null, st1);
  const vvr = xaAirLEmit1("pvv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", "vec"]]], st2);
  const hdr = xaAirLEmit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5n]], tail(vvr));
  const subr = xaAirLEmit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248n]], tail(hdr));
  const i104 = xaAirLEmit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
  const st3 = xaAirLCloseBlk(xaAirLBrTerm(head(i104), head(bok), head(bf), tail(i104)), tail(i104));
  const st4 = xaAirLOpenBlkMut(head(bok), null, null, st3);
  const tvr = xaAirLEmitT(st4);
  const st5 = xaAirLCloseBlk(xaAirLJumpTerm(head(bj), [head(tvr)], tail(tvr)), tail(tvr));
  const st6 = xaAirLOpenBlkMut(head(bf), null, null, st5);
  const nvr = xaAirLEmitNil(st6);
  const st7 = xaAirLCloseBlk(xaAirLJumpTerm(head(bj), [head(nvr)], tail(nvr)), tail(nvr));
  const vr = xaAirLFreshValsLoop("mr_", 1n, st7, null);
  const pnames = head(vr);
  const jparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, null), null);
  const st8 = xaAirLOpenBlkMut(head(bj), jparams, null, tail(vr));
  return xaAirLReturn([sym("ok"), head(pnames)], inTail, wantMv, rem, st8);
}

/**
 * Lower `__xa_raw_{f64,i64}_struct_p`: emit short-circuiting kind (`h.is`, foldable by facts), exact header size
 * (`8 * (nf + 2)` bytes, i.e. `nf + 1` slots) and slot-0 tag checks, reading the object directly; returns `t` or `nil`.
 * The header and slot reads go through an `h.refine` justified by the kind test just branched on, so their negative
 * and positive offsets stay in bounds for `xa-air-verify-mod` even when `v` still carries a disjoint static kind.
 */
export function xaAirLEmitRawStructP(v: unknown, sub: unknown, nf: unknown, tagSym: unknown, inTail: unknown, wantMv: unknown, rem: unknown, st: unknown): unknown {
  const kindStr = ((sub === 120n) ? "raw-f64-struct" : "raw-i64-struct");
  const kr = xaAirLEmit1("rk", "b1", "h.is", [[sym("imm-kind"), kindStr], [sym("var"), v]], st);
  const bl = xaAirLFreshBlk("rsl_", tail(kr));
  const bt = xaAirLFreshBlk("rst_", tail(bl));
  const bok = xaAirLFreshBlk("rso_", tail(bt));
  const bf = xaAirLFreshBlk("rsf_", tail(bok));
  const bj = xaAirLFreshBlk("rsj_", tail(bf));
  const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(kr), head(bl), head(bf), tail(bj)), tail(bj));
  const st2 = xaAirLOpenBlkMut(head(bl), null, null, st1);
  const vvr = xaAirLEmit1("rsv", "val", "h.refine", [[sym("var"), v], [sym("imm-fact"), ["kind", kindStr]]], st2);
  const sv = head(vvr);
  const hdr = xaAirLEmit1("rhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5n]], tail(vvr));
  const szr = xaAirLEmit1("rsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8n]], tail(hdr));
  const lck = xaAirLEmit1("rlk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8n * al_wrap((nf + 2n))))]], tail(szr));
  const st3 = xaAirLCloseBlk(xaAirLBrTerm(head(lck), head(bt), head(bf), tail(lck)), tail(lck));
  const st4 = xaAirLOpenBlkMut(head(bt), null, null, st3);
  const t0r = xaAirLEmit1("rt0_", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), 3n]], st4);
  const tgr = xaAirLQuoteEval(tagSym, tail(t0r));
  const tck = xaAirLEmit1("rtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr));
  const st5 = xaAirLCloseBlk(xaAirLBrTerm(head(tck), head(bok), head(bf), tail(tck)), tail(tck));
  const st6 = xaAirLOpenBlkMut(head(bok), null, null, st5);
  const tvr = xaAirLEmitT(st6);
  const st7 = xaAirLCloseBlk(xaAirLJumpTerm(head(bj), [head(tvr)], tail(tvr)), tail(tvr));
  const st8 = xaAirLOpenBlkMut(head(bf), null, null, st7);
  const nvr = xaAirLEmitNil(st8);
  const st9 = xaAirLCloseBlk(xaAirLJumpTerm(head(bj), [head(nvr)], tail(nvr)), tail(nvr));
  const vr = xaAirLFreshValsLoop("mr_", 1n, st9, null);
  const pnames = head(vr);
  const jparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, null), null);
  const st10 = xaAirLOpenBlkMut(head(bj), jparams, null, tail(vr));
  return xaAirLReturn([sym("ok"), head(pnames)], inTail, wantMv, rem, st10);
}

/**
 * Tail-recursive continuation-machine dispatcher resuming every suspended lowering step
 * (`seq`, args, `->>`, bindings, `setq`, `while`, conditionals, `with-arena`, `catch-return`).
 */
export function xaAirLCont(vres: unknown, kstk: unknown, st: unknown): unknown {
  if ((kstk === null)) {
    return cons(vres, st);
  } else if (al_eq(head(vres), sym("err"))) {
    return cons(vres, st);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const tag = head(fr);
    if ((al_eq(head(vres), sym("term")) && al_truthy(xaAirLContTermPassP(tag)))) {
      return xaAirLCont(vres, rem, st);
    } else if (al_eq(tag, sym("restore-mkeys"))) {
      const st1 = xaAirLStSetMut(st, nth(1n, fr), xaAirLStMutvals(st), xaAirLStMutid(st));
      return xaAirLCont(vres, rem, st1);
    } else if (al_eq(tag, sym("uniq-mark"))) {
      return xaAirLCont(vres, rem, (
        (al_eq(head(vres), sym("ok")) && stringp(nth(1n, vres)))
          ? xaAirLUniqPend(st, nth(1n, vres), nth(1n, fr))
          : st
      ));
    } else if (al_eq(tag, sym("seq"))) {
      return xaAirLEvalSeq(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), rem, st);
    } else if (al_eq(tag, sym("args-next"))) {
      const todo = nth(1n, fr);
      const env = nth(2n, fr);
      const done = cons(nth(1n, vres), nth(3n, fr));
      const ctag = nth(4n, fr);
      const cdata = nth(5n, fr);
      const lastVs = nth(6n, fr);
      if ((todo === null)) {
        return xaAirLFinishArgs(ctag, cdata, xaAppendFast(reverse(done), lastVs), env, rem, st);
      } else {
        return xaAirLEval(head(todo), env, null, 1n, cons([sym("args-next"), tail(todo), env, done, ctag, cdata, lastVs], rem), st);
      }
    } else if (al_eq(tag, sym("thread-step"))) {
      const steps = nth(1n, fr);
      const env = nth(2n, fr);
      const inTail = nth(3n, fr);
      const wantMv = nth(4n, fr);
      const step = head(steps);
      const rsteps = tail(steps);
      if ((rsteps === null)) {
        return xaAirLEvalThreadStep(step, nth(1n, vres), env, inTail, wantMv, rem, st);
      } else {
        return xaAirLEvalThreadStep(step, nth(1n, vres), env, null, 1n, cons([sym("thread-step"), rsteps, env, inTail, wantMv], rem), st);
      }
    } else if (al_eq(tag, sym("let-rhs"))) {
      const nm = nth(1n, fr);
      const todo = nth(2n, fr);
      const done = cons(cons(nm, nth(1n, vres)), nth(3n, fr));
      const body = nth(4n, fr);
      const env = nth(5n, fr);
      const inTail = nth(6n, fr);
      const wantMv = nth(7n, fr);
      if ((todo === null)) {
        const oldMkeys = xaAirLStMutkeys(st);
        const br = xaAirLBindParallelEnvSt(reverse(done), env, st);
        const nenv = head(br);
        const st1 = tail(br);
        const rem1 = (
          (xaListLen(xaAirLStMutkeys(st1)) === xaListLen(oldMkeys))
            ? rem
            : cons([sym("restore-mkeys"), oldMkeys], rem)
        );
        return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem1, st1);
      } else {
        const bn = xaAirLLetBindName(head(todo));
        return xaAirLEval(nth(1n, bn), env, null, 1n, cons([sym("let-rhs"), head(bn), tail(todo), done, body, env, inTail, wantMv], rem), st);
      }
    } else if (al_eq(tag, sym("letstar-rhs"))) {
      const nm = nth(1n, fr);
      const todo = nth(2n, fr);
      const body = nth(3n, fr);
      const br = xaAirLBindLex(nm, nth(1n, vres), nth(4n, fr), st);
      const nenv = head(br);
      const st1 = tail(br);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      if ((todo === null)) {
        return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem, st1);
      } else {
        const bn = xaAirLLetBindName(head(todo));
        if ((bn === null)) {
          return xaAirLCont([sym("err"), "air-lower: malformed let* binding"], rem, st1);
        } else {
          return xaAirLEval(nth(1n, bn), nenv, null, 1n, cons([sym("letstar-rhs"), head(bn), tail(todo), body, nenv, inTail, wantMv], rem), st1);
        }
      }
    } else if (al_eq(tag, sym("mvlet-prod"))) {
      const vars = nth(1n, fr);
      const nv = nth(2n, fr);
      const body = nth(3n, fr);
      const env = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      const pr = xaAirLResToVars(vres, nv, st);
      const oldMkeys = xaAirLStMutkeys(tail(pr));
      const br = xaAirLBindMvEnvSt(vars, head(pr), env, tail(pr));
      const nenv = head(br);
      const st1 = tail(br);
      const rem1 = (
        (xaListLen(xaAirLStMutkeys(st1)) === xaListLen(oldMkeys))
          ? rem
          : cons([sym("restore-mkeys"), oldMkeys], rem)
      );
      return xaAirLEvalSeq(body, nenv, inTail, wantMv, rem1, st1);
    } else if (al_eq(tag, sym("setq-val"))) {
      const mkey = nth(1n, fr);
      const inTail = nth(2n, fr);
      const wantMv = nth(3n, fr);
      const v = nth(1n, vres);
      const st1 = xaAirLStSetMut(st, xaAirLStMutkeys(st), xaSbPut(mkey, v, xaAirLStMutvals(st)), xaAirLStMutid(st));
      return xaAirLReturn([sym("ok"), v], inTail, wantMv, rem, st1);
    } else if (al_eq(tag, sym("while-after-cond"))) {
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st);
      } else {
        const bodyB = nth(1n, fr);
        const exitB = nth(2n, fr);
        const body = nth(3n, fr);
        const inTail = nth(5n, fr);
        const wantMv = nth(6n, fr);
        const hdrB = nth(7n, fr);
        const rinfo = nth(1n, vres);
        const ht = nth(2n, vres);
        const hf = nth(3n, vres);
        const tenv = nth(4n, vres);
        const fenv = nth(5n, vres);
        if (al_truthy(ht)) {
          const st1 = xaAirLOpenBlkMut(bodyB, null, null, st);
          const ar = xaAirLApplyRefine(bodyB, rinfo, tenv, st1);
          return xaAirLEvalSeq(body, head(ar), null, 1n, cons([sym("while-after-body"), hdrB, exitB, hf, inTail, wantMv, fenv, rinfo], rem), tail(ar));
        } else if (al_truthy(hf)) {
          const st1 = xaAirLOpenBlkMut(exitB, null, null, st);
          const ar = xaAirLApplyRefine(exitB, rinfo, fenv, st1);
          const nr = xaAirLEmitNil(tail(ar));
          return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, rem, tail(nr));
        } else {
          return xaAirLCont([sym("term")], rem, st);
        }
      }
    } else if (al_eq(tag, sym("while-after-body"))) {
      const hdrB = nth(1n, fr);
      const exitB = nth(2n, fr);
      const hf = nth(3n, fr);
      const inTail = nth(4n, fr);
      const wantMv = nth(5n, fr);
      const st1 = (al_eq(head(vres), sym("term")) ? st : xaAirLCloseBlk(xaAirLJumpTerm(hdrB, null, st), st));
      if ((hf === null)) {
        return xaAirLCont([sym("term")], rem, st1);
      } else {
        const st2 = xaAirLOpenBlkMut(exitB, null, null, st1);
        const nr = xaAirLEmitNil(st2);
        return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, rem, tail(nr));
      }
    } else if (al_eq(tag, sym("cond-swap"))) {
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st);
      } else {
        return xaAirLCont([sym("cond-done"), nth(1n, vres), nth(3n, vres), nth(2n, vres), nth(5n, vres), nth(4n, vres)], rem, st);
      }
    } else if (al_eq(tag, sym("cond-val"))) {
      const tv = nth(1n, vres);
      const tb = nth(1n, fr);
      const fb = nth(2n, fr);
      const env = nth(3n, fr);
      const rsym = ((xaListLen(fr) > 4n) ? nth(4n, fr) : null);
      const okind = ((xaListLen(fr) > 5n) ? nth(5n, fr) : null);
      const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), tv]], st);
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), fb, tb, tail(rc)), tail(rc));
      const rinfo = (((!(rsym === null)) && (!(okind === null))) ? [tb, rsym, tv, okind] : null);
      return xaAirLCont([sym("cond-done"), rinfo, true, true, env, env], rem, st1);
    } else if (al_eq(tag, sym("cond-null"))) {
      const tv = nth(1n, vres);
      const tb = nth(1n, fr);
      const fb = nth(2n, fr);
      const env = nth(3n, fr);
      const rsym = ((xaListLen(fr) > 4n) ? nth(4n, fr) : null);
      const okind = ((xaListLen(fr) > 5n) ? nth(5n, fr) : null);
      const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), tv]], st);
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), tb, fb, tail(rc)), tail(rc));
      const rinfo = (((!(rsym === null)) && (!(okind === null))) ? [fb, rsym, tv, okind] : null);
      return xaAirLCont([sym("cond-done"), rinfo, true, true, env, env], rem, st1);
    } else if (al_eq(tag, sym("cond-plain-vec-p"))) {
      const refSym = nth(1n, fr);
      const tb = nth(2n, fr);
      const fb = nth(3n, fr);
      const env = nth(4n, fr);
      const va = nth(1n, vres);
      const kr = xaAirLEmit1("pvk", "b1", "h.is", [[sym("imm-kind"), "vec"], [sym("var"), va]], st);
      const bh = xaAirLFreshBlk("pvh_", tail(kr));
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(kr), head(bh), fb, tail(bh)), tail(bh));
      const st2 = xaAirLOpenBlkMut(head(bh), null, null, st1);
      const vvr = xaAirLEmit1("pvv", "val", "h.refine", [[sym("var"), va], [sym("imm-fact"), ["kind", "vec"]]], st2);
      const hdr = xaAirLEmit1("pvhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), head(vvr)], [sym("imm-i"), -5n]], tail(vvr));
      const subr = xaAirLEmit1("pvsb", "i64", "l.and", [[sym("var"), head(hdr)], [sym("imm-i"), 248n]], tail(hdr));
      const i104 = xaAirLEmit1("pv104", "b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
      const st3 = xaAirLCloseBlk(xaAirLBrTerm(head(i104), tb, fb, tail(i104)), tail(i104));
      const rinfo = ((refSym === null) ? null : [tb, refSym, va, "vec"]);
      return xaAirLCont([sym("cond-done"), rinfo, true, true, env, env], rem, st3);
    } else if (al_eq(tag, sym("cond-raw-struct-p"))) {
      const sub = nth(1n, fr);
      const nf = nth(2n, fr);
      const tagSym = nth(3n, fr);
      const refSym = nth(4n, fr);
      const tb = nth(5n, fr);
      const fb = nth(6n, fr);
      const env = nth(7n, fr);
      const va = nth(1n, vres);
      const kindStr = ((sub === 120n) ? "raw-f64-struct" : "raw-i64-struct");
      const kr = xaAirLEmit1("rk", "b1", "h.is", [[sym("imm-kind"), kindStr], [sym("var"), va]], st);
      const bl = xaAirLFreshBlk("rsl_", tail(kr));
      const bt = xaAirLFreshBlk("rst_", tail(bl));
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(kr), head(bl), fb, tail(bt)), tail(bt));
      const st2 = xaAirLOpenBlkMut(head(bl), null, null, st1);
      const vvr = xaAirLEmit1("rsv", "val", "h.refine", [[sym("var"), va], [sym("imm-fact"), ["kind", kindStr]]], st2);
      const sv = head(vvr);
      const hdr = xaAirLEmit1("rhd", "i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), sv], [sym("imm-i"), -5n]], tail(vvr));
      const szr = xaAirLEmit1("rsz", "i64", "l.shr", [[sym("var"), head(hdr)], [sym("imm-i"), 8n]], tail(hdr));
      const lck = xaAirLEmit1("rlk", "b1", "l.eq", [[sym("var"), head(szr)], [sym("imm-i"), al_wrap((8n * al_wrap((nf + 2n))))]], tail(szr));
      const st3 = xaAirLCloseBlk(xaAirLBrTerm(head(lck), head(bt), fb, tail(lck)), tail(lck));
      const st4 = xaAirLOpenBlkMut(head(bt), null, null, st3);
      const t0r = xaAirLEmit1("rt0_", "val", "l.load", [[sym("imm-type"), "val"], [sym("var"), sv], [sym("imm-i"), 3n]], st4);
      const tgr = xaAirLQuoteEval(tagSym, tail(t0r));
      const tck = xaAirLEmit1("rtk", "b1", "h.eq", [[sym("var"), head(t0r)], [sym("var"), head(tgr)]], tail(tgr));
      const st5 = xaAirLCloseBlk(xaAirLBrTerm(head(tck), tb, fb, tail(tck)), tail(tck));
      const rinfo = ((refSym === null) ? null : [tb, refSym, va, kindStr]);
      return xaAirLCont([sym("cond-done"), rinfo, true, true, env, env], rem, st5);
    } else if (al_eq(tag, sym("cond-cmp-l"))) {
      const cop = nth(1n, fr);
      const e2 = nth(2n, fr);
      const env = nth(3n, fr);
      const tb = nth(4n, fr);
      const fb = nth(5n, fr);
      return xaAirLEval(e2, env, null, 1n, cons([sym("cond-cmp-r"), cop, nth(1n, vres), tb, fb, env], rem), st);
    } else if (al_eq(tag, sym("cond-cmp-r"))) {
      const cop = nth(1n, fr);
      const v1 = nth(2n, fr);
      const v2 = nth(1n, vres);
      const tb = nth(3n, fr);
      const fb = nth(4n, fr);
      const env = nth(5n, fr);
      const rc = xaAirLEmit1("c", "b1", cop, [[sym("var"), v1], [sym("var"), v2]], st);
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), tb, fb, tail(rc)), tail(rc));
      return xaAirLCont([sym("cond-done"), null, true, true, env, env], rem, st1);
    } else if (al_eq(tag, sym("cond-is"))) {
      const pk = nth(1n, fr);
      const refSym = nth(2n, fr);
      const tb = nth(3n, fr);
      const fb = nth(4n, fr);
      const env = nth(5n, fr);
      const va = nth(1n, vres);
      const rc = xaAirLEmit1("c", "b1", "h.is", [[sym("imm-kind"), pk], [sym("var"), va]], st);
      const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), tb, fb, tail(rc)), tail(rc));
      const rinfo = ((refSym === null) ? null : [tb, refSym, va, pk]);
      return xaAirLCont([sym("cond-done"), rinfo, true, true, env, env], rem, st1);
    } else if (al_eq(tag, sym("cond-and-next"))) {
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st);
      } else if ((nth(2n, vres) === null)) {
        return xaAirLCont([sym("cond-done"), null, null, nth(3n, vres), nth(3n, fr), nth(3n, fr)], rem, st);
      } else {
        const nxt = nth(1n, fr);
        const args = nth(2n, fr);
        const env = nth(3n, fr);
        const tb = nth(4n, fr);
        const fb = nth(5n, fr);
        const at = nth(6n, fr);
        const af = nth(7n, fr);
        const rinfo = nth(1n, vres);
        const hadF = nth(3n, vres);
        const st1 = xaAirLOpenBlkMut(nxt, null, null, st);
        const ar = xaAirLApplyRefine(nxt, rinfo, nth(4n, vres), st1);
        const env1 = head(ar);
        const st2 = tail(ar);
        if ((tail(args) === null)) {
          return xaAirLEvalCond(head(args), env1, tb, fb, at, null, cons([sym("cond-join-hf"), hadF, env], rem), st2);
        } else {
          const br = xaAirLFreshBlk("and_", st2);
          const nxt2 = head(br);
          return xaAirLEvalCond(head(args), env1, nxt2, fb, true, null, cons(
            [sym("cond-and-next"), nxt2, tail(args), env1, tb, fb, at, af],
            cons([sym("cond-join-hf"), hadF, env], rem)
          ), tail(br));
        }
      }
    } else if (al_eq(tag, sym("cond-or-next"))) {
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st);
      } else if ((nth(3n, vres) === null)) {
        return xaAirLCont([sym("cond-done"), null, nth(2n, vres), null, nth(3n, fr), nth(3n, fr)], rem, st);
      } else {
        const nxt = nth(1n, fr);
        const args = nth(2n, fr);
        const env = nth(3n, fr);
        const tb = nth(4n, fr);
        const fb = nth(5n, fr);
        const at = nth(6n, fr);
        const af = nth(7n, fr);
        const rinfo = nth(1n, vres);
        const hadT = nth(2n, vres);
        const st1 = xaAirLOpenBlkMut(nxt, null, null, st);
        const ar = xaAirLApplyRefine(nxt, rinfo, nth(5n, vres), st1);
        const env1 = head(ar);
        const st2 = tail(ar);
        if ((tail(args) === null)) {
          return xaAirLEvalCond(head(args), env1, tb, fb, null, af, cons([sym("cond-join-ht"), hadT, env], rem), st2);
        } else {
          const br = xaAirLFreshBlk("or_", st2);
          const nxt2 = head(br);
          return xaAirLEvalCond(head(args), env1, tb, nxt2, null, true, cons(
            [sym("cond-or-next"), nxt2, tail(args), env1, tb, fb, at, af],
            cons([sym("cond-join-ht"), hadT, env], rem)
          ), tail(br));
        }
      }
    } else if (al_eq(tag, sym("cond-join-hf"))) {
      const hadF = nth(1n, fr);
      const origEnv = nth(2n, fr);
      if (al_eq(head(vres), sym("term"))) {
        if (al_truthy(hadF)) {
          return xaAirLCont([sym("cond-done"), null, null, true, origEnv, origEnv], rem, st);
        } else {
          return xaAirLCont(vres, rem, st);
        }
      } else {
        return xaAirLCont([
          sym("cond-done"),
          nth(1n, vres),
          nth(2n, vres),
          (al_truthy(hadF) ? hadF : nth(3n, vres)),
          nth(4n, vres),
          origEnv
        ], rem, st);
      }
    } else if (al_eq(tag, sym("cond-join-ht"))) {
      const hadT = nth(1n, fr);
      const origEnv = nth(2n, fr);
      if (al_eq(head(vres), sym("term"))) {
        if (al_truthy(hadT)) {
          return xaAirLCont([sym("cond-done"), null, true, null, origEnv, origEnv], rem, st);
        } else {
          return xaAirLCont(vres, rem, st);
        }
      } else {
        return xaAirLCont([
          sym("cond-done"),
          nth(1n, vres),
          (al_truthy(hadT) ? hadT : nth(2n, vres)),
          nth(3n, vres),
          origEnv,
          nth(5n, vres)
        ], rem, st);
      }
    } else if (al_eq(tag, sym("cond-seq"))) {
      return xaAirLEvalCondBody(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), nth(5n, fr), nth(6n, fr), nth(7n, fr), rem, st);
    } else if (al_eq(tag, sym("cond-env-exit"))) {
      return xaAirLCont([sym("cond-done"), null, nth(2n, vres), nth(3n, vres), nth(1n, fr), nth(1n, fr)], rem, st);
    } else if (al_eq(tag, sym("cond-let-rhs"))) {
      const todo = nth(2n, fr);
      const done = cons(cons(nth(1n, fr), nth(1n, vres)), nth(3n, fr));
      const env = nth(5n, fr);
      if ((todo === null)) {
        const br = xaAirLBindParallelEnvSt(reverse(done), env, st);
        return xaAirLEvalCondBody(nth(4n, fr), head(br), nth(6n, fr), nth(7n, fr), nth(8n, fr), nth(9n, fr), env, rem, tail(br));
      } else {
        const bn = xaAirLLetBindName(head(todo));
        return xaAirLEval(nth(1n, bn), env, null, 1n, cons(
          [
            sym("cond-let-rhs"),
            head(bn),
            tail(todo),
            done,
            nth(4n, fr),
            env,
            nth(6n, fr),
            nth(7n, fr),
            nth(8n, fr),
            nth(9n, fr)
          ],
          rem
        ), st);
      }
    } else if (al_eq(tag, sym("cond-letstar-rhs"))) {
      const todo = nth(2n, fr);
      const br = xaAirLBindLex(nth(1n, fr), nth(1n, vres), nth(4n, fr), st);
      const nenv = head(br);
      const st1 = tail(br);
      if ((todo === null)) {
        return xaAirLEvalCondBody(nth(3n, fr), nenv, nth(5n, fr), nth(6n, fr), nth(7n, fr), nth(8n, fr), nth(9n, fr), rem, st1);
      } else {
        const bn = xaAirLLetBindName(head(todo));
        return xaAirLEval(nth(1n, bn), nenv, null, 1n, cons(
          [
            sym("cond-letstar-rhs"),
            head(bn),
            tail(todo),
            nth(3n, fr),
            nenv,
            nth(5n, fr),
            nth(6n, fr),
            nth(7n, fr),
            nth(8n, fr),
            nth(9n, fr)
          ],
          rem
        ), st1);
      }
    } else if (al_eq(tag, sym("if-after-test"))) {
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st);
      } else {
        const thnB = nth(1n, fr);
        const elsB = nth(2n, fr);
        const thn = nth(3n, fr);
        const els = nth(4n, fr);
        const inTail = nth(6n, fr);
        const wantMv = nth(7n, fr);
        const rinfo = nth(1n, vres);
        const ht = nth(2n, vres);
        const hf = nth(3n, vres);
        const tenv = nth(4n, vres);
        const fenv = nth(5n, vres);
        if ((al_truthy(ht) && al_truthy(hf))) {
          const st1 = xaAirLOpenBlkMut(thnB, null, null, st);
          const ar = xaAirLApplyRefine(thnB, rinfo, tenv, st1);
          return xaAirLEval(thn, head(ar), inTail, wantMv, cons([sym("if-after-then"), elsB, els, fenv, rinfo, inTail, wantMv], rem), tail(ar));
        } else if (al_truthy(ht)) {
          const st1 = xaAirLOpenBlkMut(thnB, null, null, st);
          const ar = xaAirLApplyRefine(thnB, rinfo, tenv, st1);
          return xaAirLEval(thn, head(ar), inTail, wantMv, rem, tail(ar));
        } else if (al_truthy(hf)) {
          const st1 = xaAirLOpenBlkMut(elsB, null, null, st);
          const ar = xaAirLApplyRefine(elsB, rinfo, fenv, st1);
          return xaAirLEval(els, head(ar), inTail, wantMv, rem, tail(ar));
        } else {
          return xaAirLCont([sym("term")], rem, st);
        }
      }
    } else if (al_eq(tag, sym("if-after-then"))) {
      const elsB = nth(1n, fr);
      const els = nth(2n, fr);
      const env = nth(3n, fr);
      const rinfo = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      if ((al_truthy(inTail) || al_eq(head(vres), sym("term")))) {
        const st1 = xaAirLOpenBlkMut(elsB, null, null, st);
        const ar = xaAirLApplyRefine(elsB, rinfo, env, st1);
        return xaAirLEval(els, head(ar), inTail, wantMv, cons([sym("if-after-else"), null, null, wantMv], rem), tail(ar));
      } else {
        const brj = xaAirLFreshBlk("ifj_", st);
        const jblk = head(brj);
        const pr = xaAirLResToVars(vres, wantMv, tail(brj));
        const tvs = head(pr);
        const st1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, tvs, vres, wantMv, tail(pr)), tail(pr));
        const st2 = xaAirLOpenBlkMut(elsB, null, null, st1);
        const ar = xaAirLApplyRefine(elsB, rinfo, env, st2);
        return xaAirLEval(els, head(ar), null, wantMv, cons([sym("if-after-else"), jblk, true, wantMv], rem), tail(ar));
      }
    } else if (al_eq(tag, sym("if-after-else"))) {
      const jblk = nth(1n, fr);
      const thnJoined = nth(2n, fr);
      const wantMv = nth(3n, fr);
      if ((thnJoined === null)) {
        return xaAirLCont(vres, rem, st);
      } else if (al_eq(head(vres), sym("term"))) {
        return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st);
      } else {
        const pr = xaAirLResToVars(vres, wantMv, st);
        const evs = head(pr);
        const st1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, evs, vres, wantMv, tail(pr)), tail(pr));
        return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st1);
      }
    } else if (al_eq(tag, sym("cond-after-test"))) {
      if (al_eq(head(vres), sym("term"))) {
        const inTail = nth(6n, fr);
        const wantMv = nth(7n, fr);
        const jblk = nth(8n, fr);
        const jcnt = nth(9n, fr);
        if (((inTail === null) && (jcnt > 0n))) {
          return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st);
        } else {
          return xaAirLCont(vres, rem, st);
        }
      } else {
        const thnB = nth(1n, fr);
        const elsB = nth(2n, fr);
        const body = nth(3n, fr);
        const remcls = nth(4n, fr);
        const inTail = nth(6n, fr);
        const wantMv = nth(7n, fr);
        const jblk = nth(8n, fr);
        const jcnt = nth(9n, fr);
        const rinfo = nth(1n, vres);
        const ht = nth(2n, vres);
        const hf = nth(3n, vres);
        const tenv = nth(4n, vres);
        const fenv = nth(5n, vres);
        if ((al_truthy(ht) && al_truthy(hf))) {
          const st1 = xaAirLOpenBlkMut(thnB, null, null, st);
          const ar = xaAirLApplyRefine(thnB, rinfo, tenv, st1);
          return xaAirLEvalSeq(body, head(ar), inTail, wantMv, cons([sym("cond-after-body"), elsB, remcls, fenv, rinfo, inTail, wantMv, jblk, jcnt], rem), tail(ar));
        } else if (al_truthy(ht)) {
          const st1 = xaAirLOpenBlkMut(thnB, null, null, st);
          const ar = xaAirLApplyRefine(thnB, rinfo, tenv, st1);
          return xaAirLEvalSeq(body, head(ar), inTail, wantMv, cons([sym("cond-def-end"), inTail, wantMv, jblk, jcnt], rem), tail(ar));
        } else if (al_truthy(hf)) {
          const st1 = xaAirLOpenBlkMut(elsB, null, null, st);
          const ar = xaAirLApplyRefine(elsB, rinfo, fenv, st1);
          return xaAirLStepCondClause(remcls, head(ar), inTail, wantMv, jblk, jcnt, rem, tail(ar));
        } else {
          return xaAirLCont([sym("term")], rem, st);
        }
      }
    } else if (al_eq(tag, sym("cond-after-body"))) {
      const elsB = nth(1n, fr);
      const remcls = nth(2n, fr);
      const env = nth(3n, fr);
      const rinfo = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      const jblk = nth(7n, fr);
      const jcnt = nth(8n, fr);
      if ((al_truthy(inTail) || al_eq(head(vres), sym("term")))) {
        const st1 = xaAirLOpenBlkMut(elsB, null, null, st);
        const ar = xaAirLApplyRefine(elsB, rinfo, env, st1);
        return xaAirLStepCondClause(remcls, head(ar), inTail, wantMv, jblk, jcnt, rem, tail(ar));
      } else {
        const pr = xaAirLResToVars(vres, wantMv, st);
        const st1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), vres, wantMv, tail(pr)), tail(pr));
        const st2 = xaAirLOpenBlkMut(elsB, null, null, st1);
        const ar = xaAirLApplyRefine(elsB, rinfo, env, st2);
        return xaAirLStepCondClause(remcls, head(ar), null, wantMv, jblk, al_wrap((jcnt + 1n)), rem, tail(ar));
      }
    } else if (al_eq(tag, sym("cond-1test"))) {
      const remcls = nth(1n, fr);
      const env = nth(2n, fr);
      const inTail = nth(3n, fr);
      const wantMv = nth(4n, fr);
      const jblk = nth(5n, fr);
      const jcnt = nth(6n, fr);
      if (al_eq(head(vres), sym("term"))) {
        if (((inTail === null) && (jcnt > 0n))) {
          return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st);
        } else {
          return xaAirLCont(vres, rem, st);
        }
      } else {
        const tv = nth(1n, vres);
        const brh = xaAirLFreshBlk("ch1_", st);
        const hblk = head(brh);
        const brn = xaAirLFreshBlk("cn1_", tail(brh));
        const nblk = head(brn);
        const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), tv]], tail(brn));
        const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), nblk, hblk, tail(rc)), tail(rc));
        const st2 = xaAirLOpenBlkMut(hblk, null, null, st1);
        if (al_truthy(inTail)) {
          const __th_1 = st2;
          const __th_2 = xaAirLFinishVal([sym("ok"), tv], true, wantMv, __th_1);
          const __th_3 = tail(__th_2);
          const __th_4 = xaAirLOpenBlkMut(nblk, null, null, __th_3);
          return xaAirLStepCondClause(remcls, env, true, wantMv, jblk, jcnt, rem, __th_4);
        } else {
          const pr = xaAirLResToVars([sym("ok"), tv], wantMv, st2);
          const __th_1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), [sym("ok"), tv], wantMv, tail(pr)), tail(pr));
          const __th_2 = xaAirLOpenBlkMut(nblk, null, null, __th_1);
          return xaAirLStepCondClause(remcls, env, null, wantMv, jblk, al_wrap((jcnt + 1n)), rem, __th_2);
        }
      }
    } else if ((al_eq(tag, sym("cond-arm-end")) ||
      al_eq(tag, sym("cond-def-end")) ||
      al_eq(tag, sym("case-arm-end")))) {
      const inTail = (al_eq(tag, sym("cond-arm-end")) ? nth(3n, fr) : nth(1n, fr));
      const wantMv = (al_eq(tag, sym("cond-arm-end")) ? nth(4n, fr) : nth(2n, fr));
      const jblk = (al_eq(tag, sym("cond-arm-end")) ? nth(5n, fr) : nth(3n, fr));
      const jcnt = (al_eq(tag, sym("cond-arm-end")) ? nth(6n, fr) : nth(4n, fr));
      const res = (al_eq(tag, sym("cond-arm-end")) ? nth(1n, fr) : vres);
      if (al_eq(head(res), sym("term"))) {
        if ((jcnt === 0n)) {
          return xaAirLCont(res, rem, st);
        } else {
          return xaAirLOpenJoinReturn(jblk, wantMv, inTail, rem, st);
        }
      } else if ((jcnt === 0n)) {
        return xaAirLReturn(res, inTail, wantMv, rem, st);
      } else {
        const pr = xaAirLResToVars(res, wantMv, st);
        const st1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), res, wantMv, tail(pr)), tail(pr));
        return xaAirLOpenJoinReturn(jblk, wantMv, inTail, rem, st1);
      }
    } else if (al_eq(tag, sym("case-subj"))) {
      const cls = nth(1n, fr);
      const env = nth(2n, fr);
      const inTail = nth(3n, fr);
      const wantMv = nth(4n, fr);
      const subj = nth(1n, vres);
      if ((cls === null)) {
        const nr = xaAirLEmitNil(st);
        return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, rem, tail(nr));
      } else {
        const plan = xaAirLCasePlan(cls);
        if ((!(plan === null))) {
          return xaAirLEmitCasePlan(subj, plan, env, inTail, wantMv, rem, st);
        } else {
          const brj = xaAirLFreshBlk("csj_", st);
          return xaAirLStepCaseClause(cls, subj, env, inTail, wantMv, head(brj), 0n, rem, tail(brj));
        }
      }
    } else if (al_eq(tag, sym("switch-after-arm"))) {
      const remArms = nth(1n, fr);
      const defB = nth(2n, fr);
      const defBody = nth(3n, fr);
      const env = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      const jblk = nth(7n, fr);
      const jcnt = nth(8n, fr);
      if ((al_truthy(inTail) || al_eq(head(vres), sym("term")))) {
        return xaAirLStepSwArm(remArms, defB, defBody, env, inTail, wantMv, jblk, jcnt, rem, st);
      } else {
        const pr = xaAirLResToVars(vres, wantMv, st);
        const st1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), vres, wantMv, tail(pr)), tail(pr));
        return xaAirLStepSwArm(remArms, defB, defBody, env, null, wantMv, jblk, al_wrap((jcnt + 1n)), rem, st1);
      }
    } else if (al_eq(tag, sym("case-after-keys"))) {
      const hitB = nth(1n, fr);
      const nxtB = nth(2n, fr);
      const body = nth(3n, fr);
      const remcls = nth(4n, fr);
      const subj = nth(5n, fr);
      const env = nth(6n, fr);
      const inTail = nth(7n, fr);
      const wantMv = nth(8n, fr);
      const jblk = nth(9n, fr);
      const jcnt = nth(10n, fr);
      const st1 = xaAirLOpenBlkMut(hitB, null, null, st);
      if ((body === null)) {
        const nr = xaAirLEmitNil(st1);
        return xaAirLReturn([sym("ok"), head(nr)], inTail, wantMv, cons([sym("case-after-body"), nxtB, remcls, subj, env, inTail, wantMv, jblk, jcnt], rem), tail(nr));
      } else {
        return xaAirLEvalSeq(body, env, inTail, wantMv, cons([sym("case-after-body"), nxtB, remcls, subj, env, inTail, wantMv, jblk, jcnt], rem), st1);
      }
    } else if (al_eq(tag, sym("case-after-body"))) {
      const nxtB = nth(1n, fr);
      const remcls = nth(2n, fr);
      const subj = nth(3n, fr);
      const env = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      const jblk = nth(7n, fr);
      const jcnt = nth(8n, fr);
      if ((al_truthy(inTail) || al_eq(head(vres), sym("term")))) {
        const st1 = xaAirLOpenBlkMut(nxtB, null, null, st);
        return xaAirLStepCaseClause(remcls, subj, env, inTail, wantMv, jblk, jcnt, rem, st1);
      } else {
        const pr = xaAirLResToVars(vres, wantMv, st);
        const __th_1 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), vres, wantMv, tail(pr)), tail(pr));
        const __th_2 = xaAirLOpenBlkMut(nxtB, null, null, __th_1);
        return xaAirLStepCaseClause(remcls, subj, env, null, wantMv, jblk, al_wrap((jcnt + 1n)), rem, __th_2);
      }
    } else if (al_eq(tag, sym("and-next"))) {
      const todo = nth(1n, fr);
      const env = nth(2n, fr);
      const inTail = nth(3n, fr);
      const wantMv = nth(4n, fr);
      const jblk = nth(5n, fr);
      const jcnt = nth(6n, fr);
      if (al_eq(head(vres), sym("term"))) {
        if ((al_truthy(inTail) || (jcnt === 0n))) {
          return xaAirLCont(vres, rem, st);
        } else {
          return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st);
        }
      } else {
        const v = nth(1n, vres);
        const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), v]], st);
        const brf = xaAirLFreshBlk("af_", tail(rc));
        const fblk = head(brf);
        const brn = xaAirLFreshBlk("an_", tail(brf));
        const nblk = head(brn);
        const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), fblk, nblk, tail(brn)), tail(brn));
        const st2 = xaAirLOpenBlkMut(fblk, null, null, st1);
        if (al_truthy(inTail)) {
          const fr1 = xaAirLFinishVal([sym("ok"), v], true, wantMv, st2);
          const st3 = xaAirLOpenBlkMut(nblk, null, null, tail(fr1));
          if ((tail(todo) === null)) {
            return xaAirLEval(head(todo), env, true, wantMv, rem, st3);
          } else {
            return xaAirLEval(head(todo), env, null, 1n, cons([sym("and-next"), tail(todo), env, true, wantMv, jblk, jcnt], rem), st3);
          }
        } else {
          const pr = xaAirLResToVars([sym("ok"), v], wantMv, st2);
          const st3 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), [sym("ok"), v], wantMv, tail(pr)), tail(pr));
          const st4 = xaAirLOpenBlkMut(nblk, null, null, st3);
          if ((tail(todo) === null)) {
            return xaAirLEval(head(todo), env, null, wantMv, cons([sym("cond-def-end"), null, wantMv, jblk, al_wrap((jcnt + 1n))], rem), st4);
          } else {
            return xaAirLEval(head(todo), env, null, 1n, cons([sym("and-next"), tail(todo), env, null, wantMv, jblk, al_wrap((jcnt + 1n))], rem), st4);
          }
        }
      }
    } else if (al_eq(tag, sym("or-next"))) {
      const todo = nth(1n, fr);
      const env = nth(2n, fr);
      const inTail = nth(3n, fr);
      const wantMv = nth(4n, fr);
      const jblk = nth(5n, fr);
      const jcnt = nth(6n, fr);
      if (al_eq(head(vres), sym("term"))) {
        if ((al_truthy(inTail) || (jcnt === 0n))) {
          return xaAirLCont(vres, rem, st);
        } else {
          return xaAirLOpenJoinReturn(jblk, wantMv, null, rem, st);
        }
      } else {
        const v = nth(1n, vres);
        const rc = xaAirLEmit1("c", "b1", "h.null?", [[sym("var"), v]], st);
        const brh = xaAirLFreshBlk("oh_", tail(rc));
        const hblk = head(brh);
        const brn = xaAirLFreshBlk("on_", tail(brh));
        const nblk = head(brn);
        const st1 = xaAirLCloseBlk(xaAirLBrTerm(head(rc), nblk, hblk, tail(brn)), tail(brn));
        const st2 = xaAirLOpenBlkMut(hblk, null, null, st1);
        if (al_truthy(inTail)) {
          const fr1 = xaAirLFinishVal([sym("ok"), v], true, wantMv, st2);
          const st3 = xaAirLOpenBlkMut(nblk, null, null, tail(fr1));
          if ((tail(todo) === null)) {
            return xaAirLEval(head(todo), env, true, wantMv, rem, st3);
          } else {
            return xaAirLEval(head(todo), env, null, 1n, cons([sym("or-next"), tail(todo), env, true, wantMv, jblk, jcnt], rem), st3);
          }
        } else {
          const pr = xaAirLResToVars([sym("ok"), v], wantMv, st2);
          const st3 = xaAirLCloseBlk(xaAirLJumpResult(jblk, head(pr), [sym("ok"), v], wantMv, tail(pr)), tail(pr));
          const st4 = xaAirLOpenBlkMut(nblk, null, null, st3);
          if ((tail(todo) === null)) {
            return xaAirLEval(head(todo), env, null, wantMv, cons([sym("cond-def-end"), null, wantMv, jblk, al_wrap((jcnt + 1n))], rem), st4);
          } else {
            return xaAirLEval(head(todo), env, null, 1n, cons([sym("or-next"), tail(todo), env, null, wantMv, jblk, al_wrap((jcnt + 1n))], rem), st4);
          }
        }
      }
    } else if (al_eq(tag, sym("arena-end"))) {
      const oldAd = nth(1n, fr);
      const inTail = nth(2n, fr);
      const wantMv = nth(3n, fr);
      const st1 = xaAirLStSetAdepth(st, oldAd);
      if (al_eq(head(vres), sym("term"))) {
        return xaAirLCont(vres, rem, st1);
      } else {
        const vs = (al_eq(head(vres), sym("ok")) ? [nth(1n, vres)] : nth(1n, vres));
        const nvs = xaListLen(vs);
        if ((nvs === 0n)) {
          const nr = xaAirLEmitNil(st1);
          const er = xaAirLEmit1("ev", "val", "h.arena.exit", [[sym("var"), head(nr)]], tail(nr));
          return xaAirLReturn([sym("mv"), null], inTail, wantMv, rem, tail(er));
        } else {
          const attrs = ((nvs > 1n) ? [["catch-result-count", xaAirLResultCount(vres)]] : null);
          const er = xaAirLEmitMv("ev", nvs, "h.arena.exit", xaAirLMapVars(vs, null), attrs, st1);
          return xaAirLReturn(((nvs === 1n) ? [sym("ok"), head(head(er))] : [sym("mv"), head(er), null, "call"]), inTail, wantMv, rem, tail(er));
        }
      }
    } else if (al_eq(tag, sym("catch-end"))) {
      const hblk = nth(1n, fr);
      const jblk = nth(2n, fr);
      const bmv = nth(3n, fr);
      const oldCs = nth(4n, fr);
      const inTail = nth(5n, fr);
      const wantMv = nth(6n, fr);
      const catchMkeys = nth(7n, fr);
      const preMvals = nth(8n, fr);
      const st1 = xaAirLStSetCstack(st, oldCs);
      const st2 = (
        al_eq(head(vres), sym("term"))
          ? st1
          : (() => {
            const pr = xaAirLResToVars(vres, bmv, st1);
            const handler = ((bmv > 1n) ? hblk : null);
            const stEx = xaAirLEmitCatchExit(handler, vres, tail(pr));
            const vargs = xaAirLMapVars(head(pr), null);
            const margs = ((catchMkeys === null) ? null : xaAirLMutBlkArgsKeys(catchMkeys, xaAirLStMutvals(stEx), null));
            const jargs = ((margs === null) ? vargs : xaAppendFast(vargs, margs));
            return xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), jblk, jargs]], null, null), stEx);
          })()
      );
      const hvr = xaAirLFreshValsLoop("ch_", bmv, st2, null);
      const hpnames = head(hvr);
      const hparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(hpnames, null), null);
      const st3 = xaAirLOpenBlk(hblk, hparams, ["handler"], tail(hvr));
      const hvargs = xaAirLMapVars(hpnames, null);
      const hmargs = ((catchMkeys === null) ? null : xaAirLMutBlkArgsKeys(catchMkeys, preMvals, null));
      const hjargs = ((hmargs === null) ? hvargs : xaAppendFast(hvargs, hmargs));
      const st4 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), jblk, hjargs]], null, null), st3);
      const st4m = xaAirLStSetMut(st4, catchMkeys, xaAirLStMutvals(st4), xaAirLStMutid(st4));
      const vr = xaAirLFreshValsLoop("cr_", bmv, st4m, null);
      const pnames = head(vr);
      const jparams = xaAirLParamsAddNilFacts(xaAirLMkDstSpecs(pnames, null), null);
      const st5 = xaAirLOpenBlkMut(jblk, jparams, null, tail(vr));
      return xaAirLReturn((
        (bmv === 1n)
          ? [sym("ok"), head(pnames)]
          : [sym("mv"), pnames, [["catch-result-handler", hblk]], ["handler", hblk]]
      ), inTail, wantMv, rem, st5);
    } else if (al_eq(tag, sym("ret-val-done"))) {
      const cs = xaAirLStCstack(st);
      if ((cs === null)) {
        const vs = (al_eq(head(vres), sym("ok")) ? [nth(1n, vres)] : nth(1n, vres));
        if ((xaListLen(vs) > 8n)) {
          return xaAirLCont([sym("err"), "air-lower: h.catch-ret exceeds max 8 return values"], rem, st);
        } else {
          const st1 = xaAirLCloseBlk(xaAirMkTerm(
            "h.catch-ret",
            xaAirLMapVars(vs, null),
            null,
            ((nth(3n, vres) === null) ? null : [["catch-result-count", nth(3n, vres)]])
          ), st);
          return xaAirLCont([sym("term")], rem, st1);
        }
      } else {
        const cf = head(cs);
        const jblk = nth(0n, cf);
        const catchAd = nth(1n, cf);
        const catchMv = nth(2n, cf);
        const catchMkeys = nth(3n, cf);
        const curAd = xaAirLStAdepth(st);
        const unwindCnt = al_wrap((curAd - catchAd));
        const pr = xaAirLResToVars(vres, catchMv, st);
        const ur = xaAirLUnwindArenasLoop(unwindCnt, head(pr), tail(pr));
        const st1 = xaAirLEmitCatchExit(nth(4n, cf), vres, tail(ur));
        const vargs = xaAirLMapVars(head(ur), null);
        const margs = ((catchMkeys === null) ? null : xaAirLMutBlkArgsKeys(catchMkeys, xaAirLStMutvals(st1), null));
        const jargs = ((margs === null) ? vargs : xaAppendFast(vargs, margs));
        const st2 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), jblk, jargs]], null, null), st1);
        return xaAirLCont([sym("term")], rem, st2);
      }
    } else if (al_eq(tag, sym("plain-vec-p"))) {
      return xaAirLEmitPlainVecP(nth(1n, vres), nth(1n, fr), nth(2n, fr), rem, st);
    } else if (al_eq(tag, sym("raw-struct-p"))) {
      return xaAirLEmitRawStructP(nth(1n, vres), nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), nth(5n, fr), rem, st);
    } else {
      return xaAirLCont([sym("err"), "air-lower: unknown continuation frame"], rem, st);
    }
  }
}

/** Upgrade `(name type)` destination specs into `(name type nil)` block-parameter triples with empty fact lists. */
export function xaAirLParamsAddNilFacts(dsts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const d = head(dsts);
    return xaAirLParamsAddNilFacts(tail(dsts), cons([nth(0n, d), nth(1n, d), null], acc));
  }
}

/**
 * Register a basic block's SSA parameters into the function value table (`valtbl`) and definition-order
 * list (`valord`).
 */
export function xaAirLRegParamsVt(params: unknown, blkId: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((params === null)) {
    return [valtbl, valordRev, vid];
  } else {
    const p = head(params);
    const pname = nth(0n, p);
    const pty = nth(1n, p);
    const pfacts = nth(2n, p);
    return xaAirLRegParamsVt(tail(params), blkId, mapPut(valtbl, pname, [vid, pty, pfacts, blkId, -1n, "param"]), cons(pname, valordRev), al_wrap((vid + 1n)));
  }
}

/** Register an instruction's SSA destinations into the function value table and definition-order list. */
export function xaAirLRegDstsVt(dsts: unknown, op: unknown, facts: unknown, blkId: unknown, idx: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((dsts === null)) {
    return [valtbl, valordRev, vid];
  } else {
    const d = head(dsts);
    const dname = nth(0n, d);
    const dty = nth(1n, d);
    return xaAirLRegDstsVt(tail(dsts), op, facts, blkId, idx, mapPut(valtbl, dname, [vid, dty, facts, blkId, idx, op]), cons(dname, valordRev), al_wrap((vid + 1n)));
  }
}

/**
 * Iterate over a block's instruction vector to populate `valtbl` and `valord`, inlining the common 0-dst and
 * 1-dst cases directly without tuple allocation and walking the air-inst spine once for dsts, op and facts.
 */
export function xaAirLRegInstsVt(insts: unknown, i: unknown, n: unknown, blkId: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((i >= n)) {
    return [valtbl, valordRev, vid];
  } else {
    const ins = al_vec_ref(insts, i);
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts = (pairp(ia) ? head(ia) : null);
    if ((dsts === null)) {
      return xaAirLRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, valtbl, valordRev, vid);
    } else {
      const ib = (pairp(ia) ? tail(ia) : null);
      const op = (pairp(ib) ? head(ib) : null);
      const ic = (pairp(ib) ? tail(ib) : null);
      const id = (pairp(ic) ? tail(ic) : null);
      const facts = (pairp(id) ? head(id) : null);
      if ((tail(dsts) === null)) {
        const d = head(dsts);
        const dname = head(d);
        return xaAirLRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, mapPut(valtbl, dname, [vid, head(tail(d)), facts, blkId, i, op]), cons(dname, valordRev), al_wrap((vid + 1n)));
      } else {
        const st = xaAirLRegDstsVt(dsts, op, facts, blkId, i, valtbl, valordRev, vid);
        return xaAirLRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, nth(0n, st), nth(1n, st), nth(2n, st));
      }
    }
  }
}

/**
 * Finalize raw lowered blocks into indexed AIR block records, attaching `loop-header` where needed and
 * building `valtbl`, `valord`, and `blkidx`.
 */
export function xaAirLBuildBlksLoop(rawBlks: unknown, blkId: unknown, loophdr: unknown, selfTgt: unknown, blkAcc: unknown, valtbl: unknown, valordRev: unknown, vid: unknown, blkidx: unknown): unknown {
  if ((rawBlks === null)) {
    return [reverse(blkAcc), valtbl, reverse(valordRev), blkidx];
  } else {
    const rb = head(rawBlks);
    const r1 = (pairp(rb) ? tail(rb) : null);
    const r2 = (pairp(r1) ? tail(r1) : null);
    const r3 = (pairp(r2) ? tail(r2) : null);
    const r4 = (pairp(r3) ? tail(r3) : null);
    const bname = (pairp(rb) ? head(rb) : null);
    const bparams = (pairp(r1) ? head(r1) : null);
    const instsVec = xaAirListToVec((pairp(r2) ? head(r2) : null));
    const term = (pairp(r3) ? head(r3) : null);
    const battrs0 = head(r4);
    const battrs = ((al_truthy(loophdr) && al_equal(bname, selfTgt)) ? cons("loop-header", battrs0) : battrs0);
    const blk = xaAirMkBlk(blkId, bname, bparams, instsVec, term, battrs);
    const nblkidx = mapPut(blkidx, bname, blkId);
    const instN = al_len(instsVec);
    const sti = (
      (bparams === null)
        ? xaAirLRegInstsVt(instsVec, 0n, instN, blkId, valtbl, valordRev, vid)
        : (() => {
          const stp = xaAirLRegParamsVt(bparams, blkId, valtbl, valordRev, vid);
          return xaAirLRegInstsVt(instsVec, 0n, instN, blkId, head(stp), head(tail(stp)), nth(2n, stp));
        })()
    );
    return xaAirLBuildBlksLoop(tail(rawBlks), al_wrap((blkId + 1n)), loophdr, selfTgt, cons(blk, blkAcc), nth(0n, sti), nth(1n, sti), nth(2n, sti), nblkidx);
  }
}

/** Populate an identity lexical environment and reserved-name set from a function's SSA parameter specs. */
export function xaAirLSeedParamEnv(params: unknown, env: unknown, used: unknown): unknown {
  if ((params === null)) {
    return cons(env, used);
  } else {
    const nm = nth(0n, head(params));
    return xaAirLSeedParamEnv(tail(params), mapPut(env, nm, nm), mapPut(used, nm, true));
  }
}

/** Check whether a guard-kind list contains at least one non-nil runtime check. */
export function xaAirLHasNonnilP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((!(head(xs) === null))) {
    return true;
  } else {
    return xaAirLHasNonnilP(tail(xs));
  }
}

/**
 * Emit `h.check` instructions in the entry block for each typed parameter guard, passing checked SSA
 * values into `body_0`. A descriptor with no single AIR kind (the `int` union) lowers to the same
 * short-circuiting member chain a return guard uses, trapping `type` when no member accepts the value.
 */
export function xaAirLEmitParamGuardsLoop(params: unknown, pguards: unknown, st: unknown, argAcc: unknown): unknown {
  if ((params === null)) {
    return cons(reverse(argAcc), st);
  } else {
    const pnm = nth(0n, head(params));
    const gk = xaAirLGkExpand(head(pguards));
    if ((gk === null)) {
      return xaAirLEmitParamGuardsLoop(tail(params), tail(pguards), st, cons(pnm, argAcc));
    } else if (stringp(gk)) {
      const r = xaAirLEmit1((pnm + "_g"), "val", "h.check", [[sym("imm-kind"), gk], [sym("var"), pnm]], st);
      return xaAirLEmitParamGuardsLoop(tail(params), tail(pguards), tail(r), cons(head(r), argAcc));
    } else {
      const r = xaAirLEmitOneRetguardNonopt(pnm, gk, st);
      return xaAirLEmitParamGuardsLoop(tail(params), tail(pguards), tail(r), cons(head(r), argAcc));
    }
  }
}

/**
 * Map original parameter names to post-guard `body_0` SSA parameter names and construct `body_0`'s
 * block-parameter specs.
 */
export function xaAirLBindBodyParamsLoop(params: unknown, bnames: unknown, env: unknown, bparamsAcc: unknown): unknown {
  if ((params === null)) {
    return cons(env, reverse(bparamsAcc));
  } else {
    const pnm = nth(0n, head(params));
    const bnm = head(bnames);
    return xaAirLBindBodyParamsLoop(tail(params), tail(bnames), xaSbPut(pnm, bnm, env), cons([bnm, "val", null], bparamsAcc));
  }
}

/**
 * True when some parameter carries an imported `f64` fact (a closed-world elided guard); such a function keeps a
 * separate `body_0` self-tail-call header so the loop-carried f64 stays an unboxable block parameter.
 */
export function xaAirLParamsHaveFactsP(params: unknown): unknown {
  if ((params === null)) {
    return null;
  } else if (al_truthy(xaAirVInListP(["kind", "f64"], nth(2n, head(params))))) {
    return true;
  } else {
    return xaAirLParamsHaveFactsP(tail(params));
  }
}

/** Copy each function parameter's imported facts (closed-world elided guards) onto the matching `body_0` parameter. */
export function xaAirLCopyParamFacts(bparams: unknown, params: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return reverse(acc);
  } else {
    const bp = head(bparams);
    const pf = (pairp(params) ? nth(2n, head(params)) : null);
    return xaAirLCopyParamFacts(tail(bparams), (pairp(params) ? tail(params) : null), cons(((pf === null) ? bp : [nth(0n, bp), nth(1n, bp), pf]), acc));
  }
}

/** Parameter specs with each raw-`f64` position (per `ptys`) retyped `f64` (facts dropped: the value is raw). */
export function xaAirLRccParamSpecs(params: unknown, ptys: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const p = head(params);
    return xaAirLRccParamSpecs(tail(params), (pairp(ptys) ? tail(ptys) : null), cons(((pairp(ptys) && al_equal(head(ptys), "f64")) ? [nth(0n, p), "f64", null] : p), acc));
  }
}

/** `body_0` parameter specs under the original `bp_*` names (the bound names differ for raw positions). */
export function xaAirLRccBpSpecs(bpnames: unknown, bspecs: unknown, acc: unknown): unknown {
  if ((bpnames === null)) {
    return reverse(acc);
  } else {
    return xaAirLRccBpSpecs(tail(bpnames), (pairp(bspecs) ? tail(bspecs) : null), cons([head(bpnames), "val", (pairp(bspecs) ? nth(2n, head(bspecs)) : null)], acc));
  }
}

/**
 * Names the body binds to `body_0` parameters: a fresh `pb_*` box name for each raw-`f64` position, else the
 * parameter itself. Returns `(names . st)`.
 */
export function xaAirLRccBoxNames(bpnames: unknown, ptys: unknown, st: unknown, acc: unknown): unknown {
  if ((bpnames === null)) {
    return cons(reverse(acc), st);
  } else if ((pairp(ptys) && al_equal(head(ptys), "f64"))) {
    const r = xaAirLFreshVal("pb_", st);
    return xaAirLRccBoxNames(tail(bpnames), tail(ptys), tail(r), cons(head(r), acc));
  } else {
    return xaAirLRccBoxNames(tail(bpnames), (pairp(ptys) ? tail(ptys) : null), st, cons(head(bpnames), acc));
  }
}

/** Box each raw-`f64` `body_0` parameter into its bound name at the top of `body_0` (a known boxed f64). */
export function xaAirLRccEmitBoxes(bpnames: unknown, bxnames: unknown, ptys: unknown, st: unknown): unknown {
  if ((bpnames === null)) {
    return st;
  } else if ((pairp(ptys) && al_equal(head(ptys), "f64"))) {
    return xaAirLRccEmitBoxes(tail(bpnames), tail(bxnames), tail(ptys), xaAirLEmitInst(xaAirMkInst(
      [[head(bxnames), "val"]],
      "h.f64.box",
      [[sym("var"), head(bpnames)]],
      [["kind", "f64"]],
      null,
      null
    ), st));
  } else {
    return xaAirLRccEmitBoxes(tail(bpnames), tail(bxnames), (pairp(ptys) ? tail(ptys) : null), st);
  }
}

/**
 * Convert call arguments to a callee's representations: `h.f64.unbox` each raw-`f64` position. Returns
 * `(arg-operands . st)`.
 */
export function xaAirLRccConvArgs(vnames: unknown, ptys: unknown, st: unknown, acc: unknown): unknown {
  if ((vnames === null)) {
    return cons(reverse(acc), st);
  } else if ((pairp(ptys) && al_equal(head(ptys), "f64"))) {
    const r = xaAirLEmit1("ua", "f64", "h.f64.unbox", [[sym("var"), head(vnames)]], st);
    return xaAirLRccConvArgs(tail(vnames), tail(ptys), tail(r), cons([sym("var"), head(r)], acc));
  } else {
    return xaAirLRccConvArgs(tail(vnames), (pairp(ptys) ? tail(ptys) : null), st, cons([sym("var"), head(vnames)], acc));
  }
}

/** Return representation of the function being lowered ("f64" for a raw `f64` return, else "val"). */
export function xaAirLRccCurRty(st: unknown): unknown {
  const rcc = xaAirLRccOf(xaAirLStFn(st), xaAirLStFnsigs(st));
  if ((rcc === null)) {
    return "val";
  } else {
    return tail(rcc);
  }
}

/**
 * Lower one top-level function definition into a complete AIR-H function record, including parameter
 * guards, body lowering, and block finalization.
 */
export function xaAirLLowerDef(defItem: unknown, st: unknown): unknown {
  const fname = nth(0n, defItem);
  const params = nth(1n, defItem);
  const retcnt = nth(2n, defItem);
  const caps = nth(3n, defItem);
  const body = nth(4n, defItem);
  const isMain = nth(5n, defItem);
  const pguards = nth(6n, defItem);
  const rguards = nth(7n, defItem);
  const rawPnames = nth(9n, defItem);
  const fbipPnames = ((xaListLen(defItem) > 10n) ? nth(10n, defItem) : null);
  const kst = ((xaListLen(defItem) > 11n) ? nth(11n, defItem) : null);
  if ((xaListLen(params) > 1030n)) {
    return cons(xaAirErr(("air-lower: Too many function parameters (max 1030) in " + fname)), st);
  } else if ((retcnt > 8n)) {
    return cons(xaAirErr("values: more than 8 return values not supported"), st);
  } else {
    const rcc = xaAirLRccOf(fname, xaAirLStFnsigs(st));
    const ptys = ((rcc === null) ? null : head(rcc));
    const rawP = xaAirLRccAnyF64P(ptys);
    const eparams = (al_truthy(rawP) ? xaAirLRccParamSpecs(params, ptys, null) : params);
    const hasPguards = xaAirLHasNonnilP(pguards);
    const useBody0 = (al_truthy(hasPguards) ? hasPguards : (al_truthy(rawP) ? rawP : xaAirLParamsHaveFactsP(params)));
    const selfTgt = (al_truthy(useBody0) ? "body_0" : "entry");
    const sq = xaAirLScanSetqNames(body);
    const eu0 = xaAirLSeedParamEnv(params, new Map(), new Map());
    const used0 = tail(eu0);
    const st0 = xaAirLStResetFn(st, fname, xaListLen(params), retcnt, used0, caps, rguards, selfTgt, (al_truthy(hasPguards) ? pguards : null));
    const st0a = xaAirLStSetOpts(st0, xaAirLStPureclop(st0), isMain, sq, fname);
    const stEnt = xaAirLOpenBlk("entry", eparams, null, st0a);
    const prep = (
      (!al_truthy(useBody0))
        ? (() => {
          const eu = xaAirLSeedParamEnvMut(params, rawPnames, new Map(), used0, stEnt);
          return cons(nth(0n, eu), nth(2n, eu));
        })()
        : (() => {
          const gr = xaAirLEmitParamGuardsLoop(params, pguards, stEnt, null);
          const gvars = head(gr);
          const st1 = xaAirLCloseBlk(xaAirMkTerm("jump", [[sym("blk-ref"), "body_0", xaAirLMapVars(gvars, null)]], null, null), tail(gr));
          const bvr = xaAirLFreshValsLoop("bp_", xaListLen(params), st1, null);
          const bpnames = head(bvr);
          const bxr = (al_truthy(rawP) ? xaAirLRccBoxNames(bpnames, ptys, tail(bvr), null) : cons(bpnames, tail(bvr)));
          const st2 = tail(bxr);
          const bb = xaAirLBindBodyParamsMut(rawPnames, head(bxr), new Map(), null, st2);
          const bspecs = xaAirLCopyParamFacts(nth(1n, bb), params, null);
          const st3 = xaAirLOpenBlk("body_0", (
            al_truthy(rawP)
              ? xaAirLRccParamSpecs(xaAirLRccBpSpecs(bpnames, bspecs, null), ptys, null)
              : bspecs
          ), null, nth(2n, bb));
          const st4 = (al_truthy(rawP) ? xaAirLRccEmitBoxes(bpnames, head(bxr), ptys, st3) : st3);
          return cons(nth(0n, bb), st4);
        })()
    );
    const stBody = (
      ((fbipPnames === null) && (kst === null))
        ? tail(prep)
        : (() => {
          const env0 = head(prep);
          const rm = (
            (nth(0n, fbipPnames) === null)
              ? null
              : xaAirLFbipBindMap(nth(0n, fbipPnames), env0, new Map())
          );
          const mm = (
            (nth(1n, fbipPnames) === null)
              ? null
              : xaAirLFbipBindMap(nth(1n, fbipPnames), env0, new Map())
          );
          const km = ((kst === null) ? null : xaAirLKnownStructMap(kst, env0, new Map()));
          const um = ((kst === null) ? null : xaAirLUniqParamMap(kst, env0, new Map()));
          return xaAirLStSetFbip(tail(prep), [rm, mm, km, um, null]);
        })()
    );
    const res = xaAirLEvalSeq(body, head(prep), true, xaAirLRetcntCapacity(retcnt), null, stBody);
    const vres = head(res);
    const st2 = tail(res);
    if (al_eq(head(vres), sym("err"))) {
      return cons(xaAirErr(nth(1n, vres)), st2);
    } else {
      const rawBlks = reverse(xaAirLStFblks(st2));
      const bi = xaAirLBuildBlksLoop(rawBlks, 0n, xaAirLStLoophdr(st2), selfTgt, null, new Map(), null, 0n, new Map());
      const rets = (
        ((!(rcc === null)) && al_equal(tail(rcc), "f64"))
          ? ["f64"]
          : xaAirLNVals(xaAirLRetcntCapacity(retcnt), null)
      );
      const finalCaps = (al_truthy(isMain) ? xaAirLStRcaps(st2) : caps);
      const fn = xaAirMkFn(
        fname,
        eparams,
        rets,
        0n,
        finalCaps,
        xaAirListToVec(nth(0n, bi)),
        nth(1n, bi),
        nth(2n, bi),
        nth(3n, bi),
        ((retcnt < 0n) ? ["var-results"] : null)
      );
      return cons(xaAirOk(fn), st2);
    }
  }
}

/**
 * Lower all top-level module definitions in order, appending any lifted lambda functions and finalized
 * module data entries.
 */
export function xaAirLLowerDefsLoop(defs: unknown, st: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    const lifted = reverse(xaAirLStLifted(st));
    const allFns = xaAppendFast(reverse(acc), lifted);
    return xaAirOk(cons(allFns, reverse(xaAirLStDatarev(st))));
  } else {
    const r = xaAirLLowerDef(head(defs), st);
    const fres = head(r);
    const st1 = tail(r);
    if (al_truthy(xaAirErrP(fres))) {
      return fres;
    } else {
      return xaAirLLowerDefsLoop(tail(defs), st1, cons(tail(fres), acc));
    }
  }
}

/**
 * Accumulate the local effect bitmask of one AIR op/terminator (including non-tail call trap bit 32 and
 * self-recursion divergence bit 64) and record intra-module callees.
 * Read the effect attribute once: `call.rt`/`tailcall.rt` honor an explicit override only when
 * `priv-p` is true, matching `xa-air-v-check-op-caps-eff`.
 */
export function xaAirLOpLocalEff(op: unknown, args: unknown, attrs: unknown, fnName: unknown, fnMap: unknown, privP: unknown, accEff: unknown, callees: unknown): unknown {
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  const opEff = xaAirVOpEff(info);
  const ae = ((attrs === null) ? cons(null, 0n) : xaAirVAttrEffMask(attrs, 0n, null));
  const attrEff = tail(ae);
  const rgAttr = ((attrs === null) ? null : xaAirVGetAttr(attrs, "ret-guard"));
  const rgTrap = (((!(rgAttr === null)) && (!(al_equal(tail(rgAttr), "any")))) ? 32n : 0n);
  if (al_truthy(xaAirVCallOpP(opstr))) {
    const cname = xaAirVCalleeName(args);
    const isNontail = (al_equal(opstr, "call") || al_equal(opstr, "call.u"));
    const callTrap = ((al_truthy(isNontail) ? 32n : 0n) | rgTrap);
    const recDiv = (al_equal(cname, fnName) ? 64n : 0n);
    const ch = ((cname === null) ? null : xaSbHasP(cname, fnMap));
    if ((ch === null)) {
      return cons((((accEff | opEff) | attrEff) | callTrap), callees);
    } else {
      return cons((((accEff | attrEff) | callTrap) | recDiv), cons(cname, callees));
    }
  } else if ((al_equal(opstr, "call.rt") || al_equal(opstr, "tailcall.rt"))) {
    const callTrap = ((al_equal(opstr, "call.rt") ? 32n : 0n) | rgTrap);
    const useEff = ((al_truthy(privP) && al_truthy(head(ae))) ? attrEff : (opEff | attrEff));
    return cons(((accEff | useEff) | callTrap), callees);
  } else if ((al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"))) {
    return cons((((accEff | opEff) | attrEff) | 32n), callees);
  } else {
    return cons((((accEff | opEff) | attrEff) | rgTrap), callees);
  }
}

/** Scan a block's instruction vector to aggregate local effects and intra-module call targets. */
export function xaAirLScanInstsEff(insts: unknown, i: unknown, n: unknown, fnName: unknown, fnMap: unknown, privP: unknown, eff: unknown, callees: unknown): unknown {
  if ((i >= n)) {
    return cons(eff, callees);
  } else {
    const ins = al_vec_ref(insts, i);
    const r = xaAirLOpLocalEff(xaAirInstOp(ins), xaAirInstArgs(ins), xaAirInstAttrs(ins), fnName, fnMap, privP, eff, callees);
    return xaAirLScanInstsEff(insts, al_wrap((i + 1n)), n, fnName, fnMap, privP, head(r), tail(r));
  }
}

/** Scan all blocks and terminators of a function to collect its local effect bitmask and intra-module callee list. */
export function xaAirLScanBlksEff(blocks: unknown, b: unknown, nb: unknown, fnName: unknown, fnMap: unknown, privP: unknown, eff: unknown, callees: unknown): unknown {
  if ((b >= nb)) {
    return cons(eff, callees);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaAirLScanInstsEff(insts, 0n, al_len(insts), fnName, fnMap, privP, eff, callees);
    const term = xaAirBlkTerm(blk);
    const r2 = (
      (term === null)
        ? r1
        : xaAirLOpLocalEff(xaAirTermOp(term), xaAirTermArgs(term), xaAirTermAttrs(term), fnName, fnMap, privP, head(r1), tail(r1))
    );
    return xaAirLScanBlksEff(blocks, al_wrap((b + 1n)), nb, fnName, fnMap, privP, head(r2), tail(r2));
  }
}

/** Extract successor block indices referenced by `blk-ref` and `sw-arm` operands of a block terminator. */
export function xaAirLTermSuccs(args: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const a = head(args);
    const tag = xaAirVOpTag(a);
    if (al_eq(tag, sym("blk-ref"))) {
      const b = xaSbGetVal(xaAirVOpArg1(a), blkidx);
      return xaAirLTermSuccs(tail(args), blkidx, ((b === null) ? acc : cons(b, acc)));
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(a);
      if (al_eq(xaAirVOpTag(bref), sym("blk-ref"))) {
        const b = xaSbGetVal(xaAirVOpArg1(bref), blkidx);
        return xaAirLTermSuccs(tail(args), blkidx, ((b === null) ? acc : cons(b, acc)));
      } else {
        return xaAirLTermSuccs(tail(args), blkidx, acc);
      }
    } else {
      return xaAirLTermSuccs(tail(args), blkidx, acc);
    }
  }
}

/**
 * Extract exceptional CFG successors from `h.catch.enter` instructions in a block.
 * It is the only instruction that carries the catch-entry flag used by the opcode table.
 */
export function xaAirLCatchSuccs(insts: unknown, i: unknown, n: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const inst = al_vec_ref(insts, i);
    const op = xaAirInstOp(inst);
    if (al_equal((stringp(op) ? op : al_str(op)), "h.catch.enter")) {
      const args = xaAirInstArgs(inst);
      const a0 = (pairp(args) ? head(args) : null);
      const b = (
        ((!(a0 === null)) && al_eq(xaAirVOpTag(a0), sym("blk-ref")))
          ? xaSbGetVal(xaAirVOpArg1(a0), blkidx)
          : null
      );
      return xaAirLCatchSuccs(insts, al_wrap((i + 1n)), n, blkidx, ((b === null) ? acc : cons(b, acc)));
    } else {
      return xaAirLCatchSuccs(insts, al_wrap((i + 1n)), n, blkidx, acc);
    }
  }
}

/** Collect all CFG successor block indices of a block from both `h.catch.enter` handlers and its terminator. */
export function xaAirLBlkSuccs(blk: unknown, blkidx: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const term = xaAirBlkTerm(blk);
  const acc0 = xaAirLCatchSuccs(insts, 0n, al_len(insts), blkidx, null);
  if ((term === null)) {
    return acc0;
  } else {
    return xaAirLTermSuccs(xaAirTermArgs(term), blkidx, acc0);
  }
}

/** Iterative DFS over a function's CFG detecting any cycle/back-edge (which implies potential divergence). */
export function xaAirLHasBackEdgeDfs(stk: unknown, vis: unknown, onStk: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const top = head(stk);
    const b = head(top);
    const rem = tail(top);
    if ((rem === null)) {
      return xaAirLHasBackEdgeDfs(tail(stk), vis, mapDel(onStk, b), blocks, blkidx);
    } else {
      const s = head(rem);
      const nstk = cons(cons(b, tail(rem)), tail(stk));
      if (al_truthy(xaSbHasP(s, onStk))) {
        return true;
      } else if ((xaSbHasP(s, vis) === null)) {
        return xaAirLHasBackEdgeDfs(cons(cons(s, xaAirLBlkSuccs(al_vec_ref(blocks, s), blkidx)), nstk), xaSbPut(s, true, vis), xaSbPut(s, true, onStk), blocks, blkidx);
      } else {
        return xaAirLHasBackEdgeDfs(nstk, vis, onStk, blocks, blkidx);
      }
    }
  }
}

/** Test whether a function's CFG reachable from block 0 contains a loop back-edge. */
export function xaAirLHasBackEdgeFastP(blocks: unknown, blkidx: unknown): unknown {
  const s0 = xaAirLBlkSuccs(al_vec_ref(blocks, 0n), blkidx);
  if ((s0 === null)) {
    return null;
  } else {
    return xaAirLHasBackEdgeDfs([cons(0n, s0)], xaSbPut(0n, true, new Map()), xaSbPut(0n, true, new Map()), blocks, blkidx);
  }
}

/**
 * Compute `(fn-name local-eff callees)` for one AIR function, adding divergence bit 64 when its CFG has
 * a back-edge.
 */
export function xaAirLFnLocalInfo(fn: unknown, fnMap: unknown, privP: unknown): unknown {
  const fname = xaAirFnName(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const r = xaAirLScanBlksEff(blocks, 0n, nb, fname, fnMap, privP, 0n, null);
  const leff0 = head(r);
  const loopDiv = (((nb <= 0n) || (!((leff0 & 64n) === 0n))) ? 0n : (al_truthy(xaAirLHasBackEdgeFastP(blocks, blkidx)) ? 64n : 0n));
  return [fname, (leff0 | loopDiv), tail(r)];
}

/** Index all AIR functions in a module by name for intra-module call lookup during effect analysis. */
export function xaAirLBuildFnMap(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    const fn = head(fns);
    return xaAirLBuildFnMap(tail(fns), xaSbPut(xaAirFnName(fn), fn, m));
  }
}

/** Compute local effect masks and callee lists for every function in the module. */
export function xaAirLCollectLocalInfos(fns: unknown, fnMap: unknown, privP: unknown, infoAcc: unknown): unknown {
  if ((fns === null)) {
    return reverse(infoAcc);
  } else {
    return xaAirLCollectLocalInfos(tail(fns), fnMap, privP, cons(xaAirLFnLocalInfo(head(fns), fnMap, privP), infoAcc));
  }
}

/** Split per-function local info records into separate `name -> local-eff` and call-graph adjacency maps. */
export function xaAirLBuildLeffAdj(infos: unknown, leffM: unknown, adjM: unknown): unknown {
  if ((infos === null)) {
    return cons(leffM, adjM);
  } else {
    const info = head(infos);
    return xaAirLBuildLeffAdj(tail(infos), xaSbPut(nth(0n, info), nth(1n, info), leffM), xaSbPut(nth(0n, info), nth(2n, info), adjM));
  }
}

/** Linear membership test for a string in a callee list (used to detect direct self-recursion cycles). */
export function xaAirLHasStrP(xs: XaAirLStrList, target: string): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xaAirLHasStrP(tail(xs), target);
  }
}

/** Pop nodes off Tarjan's SCC stack down to the component root and remove them from the on-stack set. */
export function xaAirLTarjanPopScc(sccStk: XaAirLStrList, onScc: XaAirLStrSet, root: string, sccAcc: XaAirLStrList): readonly unknown[] {
  if ((sccStk === null)) {
    return [sccAcc, null, onScc];
  } else {
    const x = head(sccStk);
    const remStk = tail(sccStk);
    const on1 = mapDel(onScc, x);
    const acc1 = cons(x, sccAcc);
    if (al_equal(x, root)) {
      return [acc1, remStk, on1];
    } else {
      return xaAirLTarjanPopScc(remStk, on1, root, acc1);
    }
  }
}

/** Bitwise-OR the already-solved effect summaries of all outgoing callees from a node in an SCC. */
export function xaAirLSccCalleesEff(callees: XaAirLStrList, effM: XaAirLEffMap, acc: bigint): bigint {
  if ((callees === null)) {
    return acc;
  } else {
    const e = xaSbGetVal(head(callees), effM);
    return xaAirLSccCalleesEff(tail(callees), effM, ((e === null) ? acc : (acc | e)));
  }
}

/**
 * Compute the combined effect bitmask for an entire strongly connected component from its local effects
 * and outgoing callee summaries.
 */
export function xaAirLSccComputeEff(nodes: unknown, leffM: unknown, adjM: unknown, effM: unknown, acc: unknown): unknown {
  if ((nodes === null)) {
    return acc;
  } else {
    const u = head(nodes);
    const le = xaSbGetVal(u, leffM);
    const ah = xaSbGet(u, adjM);
    const acc1 = ((le === null) ? acc : (acc | le));
    const acc2 = ((ah === null) ? acc1 : xaAirLSccCalleesEff(tail(ah), effM, acc1));
    return xaAirLSccComputeEff(tail(nodes), leffM, adjM, effM, acc2);
  }
}

/** Record the solved SCC effect summary for every function belonging to the component. */
export function xaAirLSccStoreEff(nodes: unknown, sccEff: unknown, effM: unknown): unknown {
  if ((nodes === null)) {
    return effM;
  } else {
    return xaAirLSccStoreEff(tail(nodes), sccEff, xaSbPut(head(nodes), sccEff, effM));
  }
}

/**
 * Iterative Tarjan's SCC traversal over the call graph, solving effect summaries bottom-up and marking
 * cyclic SCCs with divergence bit 64.
 */
export function xaAirLTarjanDfs(dfsStk: unknown, leffM: unknown, adjM: unknown, idxM: unknown, lowM: unknown, nextIdx: unknown, sccStk: unknown, onScc: unknown, effM: unknown): unknown {
  if ((dfsStk === null)) {
    return [idxM, lowM, nextIdx, sccStk, onScc, effM];
  } else {
    const top = head(dfsStk);
    const u = nth(0n, top);
    const rem = nth(1n, top);
    if (pairp(rem)) {
      const v = head(rem);
      const dfs1 = cons([u, tail(rem)], tail(dfsStk));
      const vIdx = xaSbGetVal(v, idxM);
      if ((vIdx === null)) {
        const ah = xaSbGet(v, adjM);
        const vc = ((ah === null) ? null : tail(ah));
        return xaAirLTarjanDfs(cons([v, vc], dfs1), leffM, adjM, xaSbPut(v, nextIdx, idxM), xaSbPut(v, nextIdx, lowM), al_wrap((nextIdx + 1n)), cons(v, sccStk), xaSbPut(v, true, onScc), effM);
      } else if (al_truthy(xaSbHasP(v, onScc))) {
        const uLow = xaSbGetVal(u, lowM);
        const low1 = ((vIdx < uLow) ? xaSbPut(u, vIdx, lowM) : lowM);
        return xaAirLTarjanDfs(dfs1, leffM, adjM, idxM, low1, nextIdx, sccStk, onScc, effM);
      } else {
        return xaAirLTarjanDfs(dfs1, leffM, adjM, idxM, lowM, nextIdx, sccStk, onScc, effM);
      }
    } else {
      const remDfs = tail(dfsStk);
      const uIdx = xaSbGetVal(u, idxM);
      const uLow = xaSbGetVal(u, lowM);
      const low1 = (
        pairp(remDfs)
          ? (() => {
            const p = nth(0n, head(remDfs));
            const pLow = xaSbGetVal(p, lowM);
            if ((uLow < pLow)) {
              return xaSbPut(p, uLow, lowM);
            } else {
              return lowM;
            }
          })()
          : lowM
      );
      if ((!(uLow === uIdx))) {
        return xaAirLTarjanDfs(remDfs, leffM, adjM, idxM, low1, nextIdx, sccStk, onScc, effM);
      } else {
        const pr = xaAirLTarjanPopScc(sccStk, onScc, u, null);
        const nodes = nth(0n, pr);
        const sccStk1 = nth(1n, pr);
        const onScc1 = nth(2n, pr);
        const cycP = (
          pairp(tail(nodes))
            ? true
            : (() => {
              const ah = xaSbGet(u, adjM);
              return ((!(ah === null)) ? xaAirLHasStrP(tail(ah), u) : null);
            })()
        );
        const baseEff = (al_truthy(cycP) ? 64n : 0n);
        const sccEff = xaAirLSccComputeEff(nodes, leffM, adjM, effM, baseEff);
        const effM1 = xaAirLSccStoreEff(nodes, sccEff, effM);
        return xaAirLTarjanDfs(remDfs, leffM, adjM, idxM, low1, nextIdx, sccStk1, onScc1, effM1);
      }
    }
  }
}

/** Drive Tarjan's SCC effect propagation across all unvisited functions in the module. */
export function xaAirLTarjanOuter(infos: unknown, leffM: unknown, adjM: unknown, idxM: unknown, lowM: unknown, nextIdx: unknown, sccStk: unknown, onScc: unknown, effM: unknown): unknown {
  if ((infos === null)) {
    return effM;
  } else {
    const u = nth(0n, head(infos));
    if (al_truthy(xaSbHasP(u, idxM))) {
      return xaAirLTarjanOuter(tail(infos), leffM, adjM, idxM, lowM, nextIdx, sccStk, onScc, effM);
    } else {
      const ah = xaSbGet(u, adjM);
      const uc = ((ah === null) ? null : tail(ah));
      const st = xaAirLTarjanDfs([[u, uc]], leffM, adjM, xaSbPut(u, nextIdx, idxM), xaSbPut(u, nextIdx, lowM), al_wrap((nextIdx + 1n)), cons(u, sccStk), xaSbPut(u, true, onScc), effM);
      return xaAirLTarjanOuter(tail(infos), leffM, adjM, nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), nth(4n, st), nth(5n, st));
    }
  }
}

/** Rebuild each AIR function record with its converged interprocedural effect summary bitmask. */
export function xaAirLApplyEffs(fns: unknown, effM: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const fname = xaAirFnName(fn);
    const eff = xaSbGetVal(fname, effM);
    const nfn = xaAirMkFn(
      fname,
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      eff,
      xaAirFnCaps(fn),
      xaAirFnBlocks(fn),
      xaAirFnValtbl(fn),
      xaAirFnValord(fn),
      xaAirFnBlkidx(fn),
      xaAirFnAttrs(fn)
    );
    return xaAirLApplyEffs(tail(fns), effM, cons(nfn, acc));
  }
}

/** Run the call-graph SCC effect summary fixpoint pass with explicit privilege flag (`priv-p`). */
export function xaAirLFixEffectsOpts(fns: unknown, privP: unknown): unknown {
  const fnMap = xaAirLBuildFnMap(fns, new Map());
  const infos = xaAirLCollectLocalInfos(fns, fnMap, privP, null);
  const maps = xaAirLBuildLeffAdj(infos, new Map(), new Map());
  const effM = xaAirLTarjanOuter(infos, head(maps), tail(maps), new Map(), new Map(), 0n, null, new Map(), new Map());
  return xaAirLApplyEffs(fns, effM, null);
}

/** Run the call-graph SCC effect summary fixpoint pass (unprivileged default) and attach effect masks to all functions. */
export function xaAirLFixEffects(fns: unknown): unknown {
  return xaAirLFixEffectsOpts(fns, null);
}

/** Marshal one evaluated Alien `val` argument into its raw C-ABI AIR scalar for `call.ext`. */
export function xaAirLExtMarshalOne(v: unknown, ty: unknown, st: unknown): unknown {
  if (al_equal(ty, "i64")) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i64"], [sym("var"), v]], st);
  } else if ((al_equal(ty, "u64") || al_equal(ty, "c-ptr"))) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u64"], [sym("var"), v]], st);
  } else if (al_equal(ty, "i32")) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i32"], [sym("var"), v]], st);
  } else if (al_equal(ty, "u32")) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u32"], [sym("var"), v]], st);
  } else if (al_equal(ty, "f64")) {
    return xaAirLEmit1("fa", "f64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_f64"], [sym("var"), v]], st);
  } else if (al_equal(ty, "f32")) {
    return xaAirLEmit1("fa", "f32", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_f32"], [sym("var"), v]], st);
  } else if (al_equal(ty, "bool")) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_bool"], [sym("var"), v]], st);
  } else if (al_equal(ty, "c-str")) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_cstr_buf"], [sym("var"), v]], st);
  } else if (al_truthy(xaFfiCFnTyP(ty))) {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_u64"], [sym("var"), v]], st);
  } else {
    return xaAirLEmit1("fa", "i64", "call.rt", [[sym("imm-sym"), "rt_ffi_val_to_i64"], [sym("var"), v]], st);
  }
}

/**
 * Lower a canonical `(__xa_ffi_cb "afn" "names" "sig")` form, behind the Tier-1 gate, to the address of its static C-ABI
 * trampoline label (`l.sym.addr`, privileged) boxed as a `c-ptr` value; the label comes from the module callback table.
 */
export function xaAirLLowerFfiCb(expr: unknown, inTail: unknown, wantMv: unknown, kstk: unknown, st: unknown): unknown {
  if ((!al_truthy(xaFfiCbCanonP(expr)))) {
    return xaAirLCont([sym("err"), "air-lower: malformed internal ffi-callback form"], kstk, st);
  } else {
    const cb = xaFfiCbDecode(expr);
    const lbl = xaAirLStDatatbl(st).get(("CB:" + xaFfiCbSigKey(nth(1n, cb), nth(2n, cb), nth(3n, cb))));
    if ((!stringp(lbl))) {
      return xaAirLCont([sym("err"), ("air-lower: ffi-callback trampoline label not registered for " + nth(1n, cb))], kstk, st);
    } else {
      const st0 = xaAirLEmitFfiSbGate(xaAirLStAddCap(st, 512n));
      const ra = xaAirLEmit1("cba", "i64", "l.sym.addr", [[sym("imm-sym"), lbl]], st0);
      const rv = xaAirLEmit1("cbv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), head(ra)]], tail(ra));
      return xaAirLReturn([sym("ok"), head(rv)], inTail, wantMv, kstk, tail(rv));
    }
  }
}

/** Seed a lowering data table with `"CB:<sig-key>" -> "__alien_cb_<N>_<fn>"` entries from a callback key map. */
export function xaAirLSeedCbTbl(ks: unknown, cbMap: unknown, tbl: unknown): unknown {
  if ((ks === null)) {
    return tbl;
  } else {
    return xaAirLSeedCbTbl(tail(ks), cbMap, mapPut(tbl, ("CB:" + head(ks)), cbMap.get(head(ks))));
  }
}

/** Build the initial lowering data table holding the module's callback labels (empty map when there are none). */
export function xaAirLCbDataTbl(cbMap: unknown): unknown {
  if (((cbMap === null) || (al_len(cbMap) === 0n))) {
    return new Map();
  } else {
    return xaAirLSeedCbTbl(mapKeys(cbMap), cbMap, new Map());
  }
}

/** Tail-recursively marshal all evaluated Alien arguments of an `extern-c` call into raw AIR operands, counting `c-str` args. */
export function xaAirLExtMarshalArgs(vnames: unknown, params: unknown, acc: unknown, cstrCnt: unknown, st: unknown): unknown {
  if (((vnames === null) || (params === null))) {
    return [reverse(acc), cstrCnt, st];
  } else {
    const ty = tail(head(params));
    const r = xaAirLExtMarshalOne(head(vnames), ty, st);
    const nc = (al_equal(ty, "c-str") ? al_wrap((cstrCnt + 1n)) : cstrCnt);
    return xaAirLExtMarshalArgs(tail(vnames), tail(params), cons([sym("var"), head(r)], acc), nc, tail(r));
  }
}

/** Emit the `call.ext` instruction with raw return type matching `rty` (or 0 dsts for `"void"`). */
export function xaAirLExtEmitCall(rty: unknown, cargs: unknown, attrs: unknown, st: unknown): unknown {
  if (al_equal(rty, "void")) {
    return cons(null, xaAirLEmitInst(xaAirMkInst(null, "call.ext", cargs, null, null, attrs), st));
  } else if (al_equal(rty, "f64")) {
    return xaAirLEmit1Attrs("er", "f64", "call.ext", cargs, attrs, st);
  } else if (al_equal(rty, "f32")) {
    return xaAirLEmit1Attrs("er", "f32", "call.ext", cargs, attrs, st);
  } else {
    return xaAirLEmit1Attrs("er", "i64", "call.ext", cargs, attrs, st);
  }
}

/** Emit `cnt` calls to `rt_ffi_cleanup_pop_one` to unwind temporary `c-str` argument buffers after `call.ext`. */
export function xaAirLExtEmitCleanups(cnt: unknown, st: unknown): unknown {
  if ((cnt <= 0n)) {
    return st;
  } else {
    return xaAirLExtEmitCleanups(al_wrap((cnt - 1n)), xaAirLEmit0("call.rt", [[sym("imm-sym"), "rt_ffi_cleanup_pop_one"]], st));
  }
}

/**
 * Unmarshal the raw C-ABI return value of `call.ext` back into a tagged Alien `val` (a C `bool` keeps only its
 * ABI-defined low byte, so garbage above bit 7 in x0/rax never reads as true).
 */
export function xaAirLExtUnmarshalRet(rty: unknown, rawV: unknown, st: unknown): unknown {
  if (al_equal(rty, "void")) {
    return xaAirLEmitNil(st);
  } else if (al_equal(rty, "i64")) {
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_i64_to_val"], [sym("var"), rawV]], st);
  } else if ((al_equal(rty, "u64") || al_equal(rty, "c-ptr"))) {
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), rawV]], st);
  } else if (al_equal(rty, "i32")) {
    const r1 = xaAirLEmit1("s1", "i64", "l.shl", [[sym("var"), rawV], [sym("imm-i"), 32n]], st);
    const r2 = xaAirLEmit1("s2", "i64", "l.sar", [[sym("var"), head(r1)], [sym("imm-i"), 32n]], tail(r1));
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_i64_to_val"], [sym("var"), head(r2)]], tail(r2));
  } else if (al_equal(rty, "u32")) {
    const r1 = xaAirLEmit1("u1", "i64", "l.and", [[sym("var"), rawV], [sym("imm-i"), 4294967295n]], st);
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_u64_to_val"], [sym("var"), head(r1)]], tail(r1));
  } else if (al_equal(rty, "f64")) {
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_box_f64"], [sym("var"), rawV]], st);
  } else if (al_equal(rty, "f32")) {
    const r1 = xaAirLEmit1("fd", "f64", "l.cvt.f64.f32", [[sym("var"), rawV]], st);
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_box_f64"], [sym("var"), head(r1)]], tail(r1));
  } else if (al_equal(rty, "bool")) {
    const r1 = xaAirLEmit1("b8", "i64", "l.and", [[sym("var"), rawV], [sym("imm-i"), 255n]], st);
    return xaAirLEmit1("rv", "val", "call.rt", [[sym("imm-sym"), "rt_ffi_bool_to_val"], [sym("var"), head(r1)]], tail(r1));
  } else {
    return xaAirLEmitNil(st);
  }
}

/** Test whether any signature entry in `fn-sigs` represents an `(extern-c ...)` declaration. */
export function xaAirLHasExternCSigsLoop(ks: unknown, fnSigs: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const sig = xaSbGetVal(head(ks), fnSigs);
    if ((pairp(sig) && (xaListLen(sig) > 6n) && al_eq(nth(6n, sig), sym("extern-c")))) {
      return true;
    } else {
      return xaAirLHasExternCSigsLoop(tail(ks), fnSigs);
    }
  }
}

/** Return true when `fn-sigs` contains at least one `(extern-c ...)` declaration. */
export function xaAirLHasExternCSigsP(fnSigs: unknown): unknown {
  if ((fnSigs === null)) {
    return null;
  } else {
    return xaAirLHasExternCSigsLoop(mapKeys(fnSigs), fnSigs);
  }
}

/** Seed `fn-sigs` with `(extern-c ...)` declarations collected on `cmod`. */
export function xaAirLCmodAddExterns(exts: unknown, fnSigs: unknown): unknown {
  if ((exts === null)) {
    return fnSigs;
  } else {
    const d = head(exts);
    const anm = xaFfiExtAlienName(d);
    const csym = xaFfiExtCSym(d);
    const ps = xaFfiExtParams(d);
    const rty = xaFfiExtRet(d);
    return xaAirLCmodAddExterns(tail(exts), xaSbPut(anm, [xaFfiListLen(ps), 1n, 512n, null, null, null, sym("extern-c"), csym, ps, rty], fnSigs));
  }
}

/**
 * Lower a module's top-level S-expression forms into an AIR-H module, supporting custom entry name,
 * pure-closure flag, and external function signatures.
 */
export function xaAirLowerModFormsExt(modName: unknown, forms0: unknown, topFnName: unknown, pureCloVerified: unknown, extSigs: unknown): unknown {
  const mn = (() => {
    const s = xaAirIdentStr(modName);
    if (stringp(s)) {
      return s;
    } else {
      return "module";
    }
  })();
  const tfn = ((topFnName === null) ? "xa_main" : ((stringp(topFnName) && (al_len(topFnName) > 0n)) ? topFnName : (() => {
    const ts = xaAirIdentStr(topFnName);
    if (stringp(ts)) {
      return ts;
    } else {
      return "xa_main";
    }
  })()));
  if ((!al_truthy(xaAirProperListP(forms0)))) {
    return xaAirErr("air-lower: forms must be a proper list");
  } else {
    const forms = head(xaFfiCbRewriteBody(forms0));
    const cbMap = tail(xaFfiCollectCallbacksForms(forms));
    const sr = xaAirLScanTopLoop(forms, ((extSigs === null) ? new Map() : extSigs), null, null, tfn);
    if (al_truthy(xaAirErrP(sr))) {
      return sr;
    } else {
      const fnSigs = nth(0n, tail(sr));
      const defs = nth(1n, tail(sr));
      const hasExt = al_or(xaAirLHasExternCSigsP(fnSigs), () => al_bool((al_len(cbMap) > 0n)));
      const st0 = xaAirLMkSt(fnSigs, xaAirLCbDataTbl(cbMap), null, 0n);
      const st0a = xaAirLStSetOpts(st0, pureCloVerified, null, null, tfn);
      const lr = xaAirLLowerDefsLoop(defs, st0a, null);
      if (al_truthy(xaAirErrP(lr))) {
        return lr;
      } else {
        const fns0 = head(tail(lr));
        const data = tail(tail(lr));
        const fns = xaAirLFixEffectsOpts(fns0, hasExt);
        const mattrs = (al_truthy(hasExt) ? ["target-independent", "privileged"] : ["target-independent"]);
        return xaAirOk(xaAirMkMod(mn, data, fns, mattrs));
      }
    }
  }
}

/** Internal wrapper forwarding module-form lowering with no external signatures. */
export function xaAirLLowerModFormsOpts(modName: unknown, forms: unknown, topFnName: unknown, pureCloVerified: unknown): unknown {
  return xaAirLowerModFormsExt(modName, forms, topFnName, pureCloVerified, null);
}

/** Test whether a string appears in a list of strings (used for reserved-name and capability-list checks). */
export function xaAirLCmodInStrListP(s: string, xs: XaAirLStrList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaAirLCmodInStrListP(s, tail(xs));
  }
}

/** Convert a compiler-module `struct:<name>` type string into its runtime tag symbol name `__struct_<name>`. */
export function xaAirLCmodTagSymName(pt: string): string {
  const low = stringDowncase(pt);
  if (((al_len(low) >= 7n) && al_equal(al_sub(low, 0n, 7n), "struct:"))) {
    return ("__struct_" + al_sub(low, 7n, al_len(low)));
  } else {
    return ("__struct_" + low);
  }
}

/** Collapse a function body expression list into a single expression (wrapping multi-form bodies in `progn`). */
export function xaAirLCmodBodyExpr(body: readonly unknown[]): unknown {
  if ((body === null)) {
    return null;
  } else if ((tail(body) === null)) {
    return head(body);
  } else {
    return cons(sym("progn"), body);
  }
}

/** Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters. */
export function xaAirLParseUintLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaAirLParseUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    } else {
      return null;
    }
  }
}

/** Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal. */
export function xaAirLParseUint(s: unknown): unknown {
  if ((stringp(s) && (al_len(s) > 0n))) {
    return xaAirLParseUintLoop(s, 0n, al_len(s), 0n);
  } else {
    return null;
  }
}

/** Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string. */
export function xaAirLStripOptPfx(s: unknown): unknown {
  if ((stringp(s) && (al_len(s) >= 5n) && al_equal(al_sub(s, 0n, 4n), "opt:"))) {
    return xaAirLStripOptPfx(al_sub(s, 4n, al_len(s)));
  } else {
    return s;
  }
}

/** True when string `s` starts with prefix `p` and carries at least one byte after it. */
export function xaAirLVnPfxP(s: unknown, p: unknown): unknown {
  return (al_bool((al_len(s) > al_len(p))) && al_equal(al_sub(s, 0n, al_len(p)), p));
}

/**
 * Pair a length-indexed descriptor's AIR kind with the fixed length parsed from its `<N>` suffix, or nil
 * when the suffix is not a decimal count.
 */
export function xaAirLVnMk(kind: unknown, ns: unknown): unknown {
  if (al_truthy(xaVecnSymSuffixP(ns))) {
    return cons(kind, null);
  } else {
    const n = xaAirLParseUint(ns);
    if ((n === null)) {
      return null;
    } else {
      return cons(kind, n);
    }
  }
}

/**
 * Split a Wave-T9B length-indexed vector descriptor (`"vecn:4"`, `"f64vn:16"`, `"i64vn:15"`, `"f32vn:8"`,
 * `"i32vn:4"`, `"u8vn:16"`) into `(air-kind . N)`; nil for every other normalized type code. `"vecn:<N>"` is a
 * plain boxed vector (subtag 104) of exactly `N` elements, exactly the shape `"tup:<N>"` already describes.
 */
export function xaAirLVnSpec(pt: unknown): unknown {
  if ((!stringp(pt))) {
    return null;
  } else if (al_truthy(xaAirLVnPfxP(pt, "vecn:"))) {
    return xaAirLVnMk("vec", al_sub(pt, 5n, al_len(pt)));
  } else if (al_truthy(xaAirLVnPfxP(pt, "f64vn:"))) {
    return xaAirLVnMk("f64-vec", al_sub(pt, 6n, al_len(pt)));
  } else if (al_truthy(xaAirLVnPfxP(pt, "i64vn:"))) {
    return xaAirLVnMk("i64-vec", al_sub(pt, 6n, al_len(pt)));
  } else if (al_truthy(xaAirLVnPfxP(pt, "f32vn:"))) {
    return xaAirLVnMk("f32-vec", al_sub(pt, 6n, al_len(pt)));
  } else if (al_truthy(xaAirLVnPfxP(pt, "i32vn:"))) {
    return xaAirLVnMk("i32-vec", al_sub(pt, 6n, al_len(pt)));
  } else if (al_truthy(xaAirLVnPfxP(pt, "u8vn:"))) {
    return xaAirLVnMk("u8-vec", al_sub(pt, 5n, al_len(pt)));
  } else {
    return null;
  }
}

/** True for a typed (non plain-vector) length-indexed guard descriptor `(tvec <air-kind> N)`. */
export function xaAirLGkTvecP(gk: unknown): unknown {
  return (pairp(gk) && al_eq(head(gk), sym("tvec")));
}

/** Synthesize an inline primitive predicate expression for the inner type of an `"opt:<inner>"` guard. */
export function xaAirLCmodPrimGuardExpr(varSym: unknown, pt: unknown): unknown {
  if (al_equal(pt, "i64")) {
    return [sym("__xa_fixp"), varSym];
  } else if ((al_equal(pt, "int") || al_equal(pt, "integer"))) {
    return [sym("and"), [sym("__xa_b_numberp"), varSym], [sym("__xa_b_not"), [sym("__xa_b_f64p"), varSym]]];
  } else if ((al_equal(pt, "num") || al_equal(pt, "number"))) {
    return [sym("or"), [sym("__xa_b_numberp"), varSym], [sym("__xa_b_f64p"), varSym]];
  } else if (al_equal(pt, "f64")) {
    return [sym("__xa_b_f64p"), varSym];
  } else if (al_equal(pt, "str")) {
    return [sym("__xa_b_stringp"), varSym];
  } else if (al_equal(pt, "sym")) {
    return [sym("__xa_b_symbolp"), varSym];
  } else if (al_truthy(xaSymLitP(pt))) {
    return xaSymGuardAst(varSym, xaSymLitName(pt));
  } else if (al_equal(pt, "pair")) {
    return [sym("__xa_b_pairp"), varSym];
  } else if (al_equal(pt, "list")) {
    return [sym("or"), [sym("__xa_b_null"), varSym], [sym("__xa_b_pairp"), varSym]];
  } else if (al_equal(pt, "fn")) {
    return [sym("__xa_b_functionp"), varSym];
  } else if (al_equal(pt, "vec")) {
    return [sym("__xa_b_vecp"), varSym];
  } else if (al_equal(pt, "map")) {
    return [sym("__xa_b_mapp"), varSym];
  } else if (al_equal(pt, "slice")) {
    return [sym("__xa_b_slicep"), varSym];
  } else if (al_equal(pt, "strbuf")) {
    return [sym("__xa_b_strbufp"), varSym];
  } else if (al_equal(pt, "pid")) {
    return [sym("__xa_b_pidp"), varSym];
  } else if (al_equal(pt, "future")) {
    return [sym("__xa_b_futurep"), varSym];
  } else if (al_equal(pt, "i64-vec")) {
    return [sym("__xa_b_i64-vecp"), varSym];
  } else if (al_equal(pt, "f64-vec")) {
    return [sym("__xa_b_f64-vecp"), varSym];
  } else if (al_equal(pt, "f32-vec")) {
    return [sym("__xa_b_f32-vecp"), varSym];
  } else if (al_equal(pt, "i32-vec")) {
    return [sym("__xa_b_i32-vecp"), varSym];
  } else if (al_equal(pt, "u8-vec")) {
    return [sym("__xa_b_u8-vecp"), varSym];
  } else {
    return null;
  }
}

/**
 * Synthesize a source-level runtime guard expression for non-optional complex types (`pvec`, `tup:<N>`,
 * the Wave-T9B length-indexed vector descriptors, boxed/raw structs, and ADTs). `future` and `strbuf` use
 * scalar `h.check`, preserving the entry binding's ownership facts.
 */
export function xaAirLCmodStructGuardNonopt(varSym: unknown, pt: unknown, cmod: unknown): unknown {
  if ((!stringp(pt))) {
    return null;
  } else if (al_truthy(xaSymLitP(pt))) {
    return xaSymGuardAst(varSym, xaSymLitName(pt));
  } else if ((!(xaAirLVnSpec(pt) === null))) {
    const sp = xaAirLVnSpec(pt);
    if (al_equal(head(sp), "vec")) {
      return xaVecnGuardAndLen([sym("__xa_plain_vec_p"), varSym], [sym("__xa_b_vec-len"), varSym], tail(sp));
    } else {
      return xaVecnGuardAndLen(xaAirLCmodPrimGuardExpr(varSym, head(sp)), [sym("__xa_b_len"), varSym], tail(sp));
    }
  } else if (((al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "tup:"))) {
    const n = xaAirLParseUint(al_sub(pt, 4n, al_len(pt)));
    if ((n === null)) {
      return null;
    } else {
      return [
        sym("and"),
        [sym("__xa_plain_vec_p"), varSym],
        [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), varSym], n]
      ];
    }
  } else if (al_equal(pt, "pvec")) {
    return [
      sym("and"),
      [sym("__xa_plain_vec_p"), varSym],
      [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), varSym], 5n],
      [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), varSym, 0n], [sym("quote"), sym("__pvec")]],
      [
        sym("let"),
        [
          [sym("__air_pcnt"), [sym("__xa_b_vec-ref"), varSym, 1n]],
          [sym("__air_pshf"), [sym("__xa_b_vec-ref"), varSym, 2n]],
          [sym("__air_proot"), [sym("__xa_b_vec-ref"), varSym, 3n]],
          [sym("__air_ptail"), [sym("__xa_b_vec-ref"), varSym, 4n]]
        ],
        [
          sym("and"),
          [sym("__xa_b_numberp"), sym("__air_pcnt")],
          [sym("__xa_b_>="), sym("__air_pcnt"), 0n],
          [sym("__xa_b_<="), sym("__air_pcnt"), 1152921504606846975n],
          [sym("__xa_b_numberp"), sym("__air_pshf")],
          [sym("__xa_b_>="), sym("__air_pshf"), 5n],
          [sym("__xa_b_<="), sym("__air_pshf"), 60n],
          [
            sym("if"),
            [sym("__xa_b_fx="), sym("__air_pshf"), 60n],
            true,
            [
              sym("__xa_b_fx="),
              [sym("__xa_b_fxand"), [sym("__xa_b_fxshr"), 37191016277640224n, sym("__air_pshf")], 1n],
              1n
            ]
          ],
          [sym("__xa_b_vecp"), sym("__air_ptail")],
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__air_ptail")], 32n],
          [
            sym("or"),
            [sym("__xa_b_null"), sym("__air_proot")],
            [
              sym("and"),
              [sym("__xa_b_vecp"), sym("__air_proot")],
              [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__air_proot")], 32n]
            ]
          ]
        ]
      ]
    ];
  } else {
    const nf = xaTypStructNf(pt, cmod);
    if (numberp(nf)) {
      const tsym = stringToSymbol(xaAirLCmodTagSymName(pt));
      if ((al_truthy(xaTypStructAllF64P(pt, cmod)) && (nf >= 1n))) {
        return [sym("__xa_raw_f64_struct_p"), varSym, nf, [sym("quote"), tsym]];
      } else if ((al_truthy(xaTypStructAllI64P(pt, cmod)) && (nf >= 1n))) {
        return [sym("__xa_raw_i64_struct_p"), varSym, nf, [sym("quote"), tsym]];
      } else {
        return [
          sym("and"),
          [sym("__xa_plain_vec_p"), varSym],
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), varSym], (nf + 1n)],
          [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), varSym, 0n], [sym("quote"), tsym]]
        ];
      }
    } else if (((!(xaTypDataRec(pt, cmod) === null)) ||
      ((al_len(pt) >= 4n) && al_equal(al_sub(pt, 0n, 4n), "adt:")))) {
      const dpt = (
        ((al_len(pt) >= 4n) && al_equal(al_sub(pt, 0n, 4n), "adt:"))
          ? ("data:" + al_sub(pt, 4n, al_len(pt)))
          : pt
      );
      const drec = xaTypDataRec(dpt, cmod);
      if ((drec === null)) {
        return null;
      } else {
        const base = head(drec);
        const nvars = xaListLen(nth(1n, drec));
        return [
          sym("and"),
          [sym("__xa_plain_vec_p"), varSym],
          [sym("__xa_b_fx>="), [sym("__xa_b_vec-len"), varSym], 1n],
          [
            sym("let"),
            [[sym("__air_tag"), [sym("__xa_b_vec-ref"), varSym, 0n]]],
            [
              sym("or"),
              [
                sym("and"),
                [sym("__xa_fixp"), sym("__air_tag")],
                [sym("__xa_b_fx>="), sym("__air_tag"), base],
                [sym("__xa_b_fx<"), sym("__air_tag"), (base + nvars)]
              ],
              [
                sym("and"),
                [sym("__xa_b_numberp"), sym("__air_tag")],
                [sym("__xa_b_>="), sym("__air_tag"), base],
                [sym("__xa_b_<"), sym("__air_tag"), (base + nvars)]
              ]
            ]
          ]
        ];
      }
    } else {
      return null;
    }
  }
}

/** True for a normalized union type `(cons 'or members)`: a value satisfying any member satisfies the union. */
export function xaAirLTyOrP(pt: unknown): unknown {
  return (pairp(pt) && al_eq(head(pt), sym("or")));
}

/** True for a normalized nullable type `(cons 'opt inner)`. */
export function xaAirLTyOptP(pt: unknown): unknown {
  return (pairp(pt) && al_eq(head(pt), sym("opt")));
}

/**
 * Inner type of a normalized nullable type, accepting both the dotted `(cons 'opt inner)` spelling and the
 * `(list 'opt inner)` one.
 */
export function xaAirLTyOptInner(pt: unknown): unknown {
  const d = tail(pt);
  if ((!pairp(d))) {
    return d;
  } else if ((al_eq(head(d), sym("or")) || al_eq(head(d), sym("opt")))) {
    return d;
  } else if ((tail(d) === null)) {
    return head(d);
  } else {
    return d;
  }
}

/**
 * Worklist flattening of a normalized union or nullable type into `(nullable . member-types)`: nested
 * `(or ...)` members collapse into one list and every `(opt ...)` or `"opt:<inner>"` member contributes a
 * single `nil` short-circuit, so one guard chain covers the whole type.
 */
export function xaAirLTyFlattenLoop(stk: unknown, nullable: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return cons(nullable, reverse(acc));
  } else if (al_truthy(xaAirLTyOrP(head(stk)))) {
    const ms = tail(head(stk));
    if (al_truthy(xaAirProperListP(ms))) {
      return xaAirLTyFlattenLoop(xaAppendFast(ms, tail(stk)), nullable, acc);
    } else {
      return xaAirLTyFlattenLoop(tail(stk), nullable, cons(0n, acc));
    }
  } else if (al_truthy(xaAirLTyOptP(head(stk)))) {
    return xaAirLTyFlattenLoop(cons(xaAirLTyOptInner(head(stk)), tail(stk)), true, acc);
  } else if ((stringp(head(stk)) && (al_len(head(stk)) >= 5n) && al_equal(al_sub(head(stk), 0n, 4n), "opt:"))) {
    return xaAirLTyFlattenLoop(cons(xaAirLStripOptPfx(head(stk)), tail(stk)), true, acc);
  } else {
    return xaAirLTyFlattenLoop(tail(stk), nullable, cons(head(stk), acc));
  }
}

/** Flatten a normalized union or nullable type into `(nullable . member-types)`. */
export function xaAirLTyFlatten(pt: unknown): unknown {
  return xaAirLTyFlattenLoop([pt], null, null);
}

/**
 * Source-level guard expression for one flattened union member: `1` is a fixnum, a primitive type its own
 * predicate (a `!T` unique annotation guards as its base type), and anything else its struct, ADT, `pvec` or
 * tuple shape check (nil when it has no guard).
 */
export function xaAirLCmodMemberGuardExpr(varSym: unknown, m: unknown, cmod: unknown): unknown {
  if (al_equal(m, 1n)) {
    return [sym("__xa_fixp"), varSym];
  } else if ((!stringp(m))) {
    return null;
  } else {
    const b = (((al_len(m) > 1n) && (al_at(m, 0n) === 33n)) ? al_sub(m, 1n, al_len(m)) : m);
    return al_or(xaAirLCmodPrimGuardExpr(varSym, b), () => xaAirLCmodStructGuardNonopt(varSym, b, cmod));
  }
}

/**
 * Guard expressions of all union members in order, or nil as soon as one member has no synthesizable guard:
 * an unguardable member makes the union unconstrained, so no guard may be emitted for it at all.
 */
export function xaAirLCmodOrGuardLoop(varSym: unknown, ms: unknown, cmod: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const g = xaAirLCmodMemberGuardExpr(varSym, head(ms), cmod);
    if ((g === null)) {
      return null;
    } else {
      return xaAirLCmodOrGuardLoop(varSym, tail(ms), cmod, cons(g, acc));
    }
  }
}

/**
 * Synthesize a source-level runtime guard expression for a normalized string type code (`opt:<inner>`,
 * `tup:<N>`, `pvec`, struct or ADT).
 */
export function xaAirLCmodStrGuardExpr(varSym: unknown, pt: unknown, cmod: unknown): unknown {
  if (((al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "opt:"))) {
    const inner = xaAirLStripOptPfx(pt);
    const ig = al_or(
      xaAirLCmodPrimGuardExpr(varSym, inner),
      () => xaAirLCmodStructGuardNonopt(varSym, inner, cmod)
    );
    if ((ig === null)) {
      return null;
    } else {
      return [sym("or"), [sym("__xa_b_null"), varSym], ig];
    }
  } else {
    return xaAirLCmodStructGuardNonopt(varSym, pt, cmod);
  }
}

/**
 * Synthesize a source-level runtime guard expression validating a struct, ADT, `pvec`, `future`,
 * `tup:<N>`, `opt:<inner>`, `(or ...)` union, or `(opt ...)` nullable value.
 */
export function xaAirLCmodStructGuardExpr(varSym: unknown, pt: unknown, cmod: unknown): unknown {
  if (stringp(pt)) {
    return xaAirLCmodStrGuardExpr(varSym, pt, cmod);
  } else if ((al_truthy(xaAirLTyOrP(pt)) || al_truthy(xaAirLTyOptP(pt)))) {
    const fl = xaAirLTyFlatten(pt);
    const gs = xaAirLCmodOrGuardLoop(varSym, tail(fl), cmod, null);
    if ((gs === null)) {
      return null;
    } else if ((head(fl) === null)) {
      if ((tail(gs) === null)) {
        return head(gs);
      } else {
        return cons(sym("or"), gs);
      }
    } else {
      return cons(sym("or"), cons([sym("__xa_b_null"), varSym], gs));
    }
  } else {
    return null;
  }
}

/** Wrap a compiler-module function body in a `let` checking its struct/ADT return guard before returning. */
export function xaAirLCmodWrapRetGuard(body: unknown, rtype: unknown, cmod: unknown): unknown {
  const g = xaAirLCmodStructGuardExpr(sym("__air_ret"), rtype, cmod);
  if ((g === null)) {
    return body;
  } else {
    return [
      [
        sym("let"),
        [[sym("__air_ret"), xaAirLCmodBodyExpr(body)]],
        [sym("if"), g, sym("__air_ret"), [sym("__xa_b_error"), "Runtime type error\n"]]
      ]
    ];
  }
}

/**
 * Check whether any parameter in a compiler-module function signature requires a synthesized struct/ADT/union
 * runtime guard.
 */
export function xaAirLCmodHasStructParamP(ptypes: unknown, cmod: unknown): unknown {
  if ((ptypes === null)) {
    return null;
  } else {
    const pt = head(ptypes);
    if ((!(xaAirLCmodStructGuardExpr(sym("p"), pt, cmod) === null))) {
      return true;
    } else {
      return xaAirLCmodHasStructParamP(tail(ptypes), cmod);
    }
  }
}

/** Zip parameter symbols with their declared types in reverse order for inside-out guard wrapping. */
export function xaAirLCmodRevParamTypes(params: readonly unknown[], ptypes: readonly unknown[], pacc: readonly unknown[], tacc: readonly unknown[]): [readonly unknown[], readonly unknown[]] {
  if ((params === null)) {
    return cons(pacc, tacc);
  } else {
    const pt = (pairp(ptypes) ? head(ptypes) : 0n);
    const npt = (pairp(ptypes) ? tail(ptypes) : null);
    return xaAirLCmodRevParamTypes(tail(params), npt, cons(head(params), pacc), cons(pt, tacc));
  }
}

/** Wrap a function body in nested `if` runtime struct/ADT parameter guards preserving left-to-right check order. */
export function xaAirLCmodWrapParamGuardsRev(rparams: readonly unknown[], rptypes: readonly unknown[], body: readonly unknown[], cmod: unknown): readonly unknown[] {
  if (((rparams === null) || (rptypes === null))) {
    return body;
  } else {
    const p = head(rparams);
    const pt = head(rptypes);
    const g0 = xaAirLCmodStructGuardExpr(p, pt, cmod);
    const g = xaVecnJoinGuard(g0, xaVecnParamLenGuard(p, pt, tail(rparams), tail(rptypes)));
    const nbody = (
      (g === null)
        ? body
        : [[sym("if"), g, xaAirLCmodBodyExpr(body), [sym("__xa_b_error"), "Runtime type error\n"]]]
    );
    return xaAirLCmodWrapParamGuardsRev(tail(rparams), tail(rptypes), nbody, cmod);
  }
}

/**
 * The struct/ADT guards are emitted as source calls to `__xa_b_*` aliases and special forms (and bind
 * `__air_ret`/`__air_tag`). A user parameter with one of these names would capture them, so such params
 * are alpha-renamed first.
 */
export function xaAirLCmodGuardReservedNames(): XaAirLStrList {
  return [
    "__xa_b_vecp",
    "__xa_b_vec-len",
    "__xa_b_vec-ref",
    "__xa_b_eq",
    "__xa_b_fx=",
    "__xa_b_fx>=",
    "__xa_b_fx<",
    "__xa_fixp",
    "__xa_b_numberp",
    "__xa_b_>=",
    "__xa_b_<",
    "__xa_b_<=",
    "__xa_b_fxand",
    "__xa_b_fxshr",
    "__xa_b_null",
    "__xa_b_f64p",
    "__xa_b_stringp",
    "__xa_b_symbolp",
    "__xa_b_pairp",
    "__xa_b_not",
    "__xa_b_functionp",
    "__xa_b_mapp",
    "__xa_b_slicep",
    "__xa_b_strbufp",
    "__xa_b_pidp",
    "__xa_b_futurep",
    "__xa_b_i64-vecp",
    "__xa_b_f64-vecp",
    "__xa_b_f32-vecp",
    "__xa_b_i32-vecp",
    "__xa_b_u8-vecp",
    "__xa_b_len",
    "__xa_b_error",
    "and",
    "or",
    "if",
    "let",
    "quote",
    "__air_ret",
    "__air_tag",
    "__air_pcnt",
    "__air_pshf",
    "__air_proot",
    "__air_ptail",
    "__xa_plain_vec_p",
    "__xa_raw_f64_struct_p",
    "__xa_raw_i64_struct_p"
  ];
}

/**
 * Check whether any parameter name collides with the builtins/temporaries referenced by synthesized
 * struct/ADT guards.
 */
export function xaAirLCmodAnyReservedParamP(params: readonly unknown[]): boolean {
  if ((params === null)) {
    return null;
  } else if ((symbolp(head(params)) &&
    al_truthy(xaAirLCmodInStrListP(al_str(head(params)), xaAirLCmodGuardReservedNames())))) {
    return true;
  } else {
    return xaAirLCmodAnyReservedParamP(tail(params));
  }
}

/**
 * Generate fresh `__xa_gp<idx>` alpha-renamed parameter symbols so guard expressions cannot be shadowed
 * by user parameters.
 */
export function xaAirLCmodGuardFreshParams(params: readonly unknown[], idx: bigint, acc: XaAirLSymList): XaAirLSymList {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaAirLCmodGuardFreshParams(tail(params), (idx + 1n), cons(stringToSymbol(("__xa_gp" + al_str(idx))), acc));
  }
}

/**
 * Recognize a genuine pre-`-O2` generated `__xa_raw_i64_ref` field accessor (whose i64 result can be a bignum,
 * skipping a fixnum-only return guard).
 */
export function xaAirLCmodRawI64RefP(fname: string, body: readonly unknown[], cmod: unknown): boolean {
  const tt = xaCmodTyptbl(cmod);
  const st = ((tt === null) ? null : head(tail(tt)));
  return xaTypStypesHasRi64RefP(fname, body, st);
}

/**
 * Recognize a genuine pre-`-O2` generated raw-i64-struct constructor or single-field `vec-set` updater whose `i64`
 * parameters accept bignums within 64-bit range.
 */
export function xaAirLCmodRawI64CtorP(fname: string, rtype: unknown, body: unknown, cmod: unknown): unknown {
  if ((xaTypStructAllI64P(rtype, cmod) === null)) {
    return null;
  } else {
    const tt = xaCmodTyptbl(cmod);
    const st = ((tt === null) ? null : head(tail(tt)));
    return xaTypStypesHasRi64CtorP(fname, body, st);
  }
}

/**
 * Map a compiler-module type code (`1` -> `i64`, primitive type string) to a scalar AIR guard name,
 * excluding `any`/`bool`/struct/ADT/`pvec`/`tup:`/`opt:`/length-indexed types (`future` uses scalar `h.check`).
 */
export function xaAirLCmodTypeSymName(tc: unknown, allowbig: unknown): unknown {
  if ((al_truthy(allowbig) && al_equal(tc, 1n))) {
    return null;
  } else if (((tc === null) || al_equal(tc, 0n) || al_equal(tc, "bool") || al_equal(tc, "pvec"))) {
    return null;
  } else if (al_equal(tc, 1n)) {
    return "i64";
  } else if ((!(xaAirLVnSpec(tc) === null))) {
    return null;
  } else if (al_truthy(xaSymLitP(tc))) {
    return null;
  } else if (stringp(tc)) {
    if ((((al_len(tc) >= 7n) && al_equal(al_sub(tc, 0n, 7n), "struct:")) ||
      ((al_len(tc) >= 4n) && al_equal(al_sub(tc, 0n, 4n), "adt:")) ||
      ((al_len(tc) >= 5n) && al_equal(al_sub(tc, 0n, 4n), "tup:")) ||
      ((al_len(tc) >= 5n) && al_equal(al_sub(tc, 0n, 4n), "opt:")))) {
      return null;
    } else {
      return tc;
    }
  } else {
    return null;
  }
}

/** Map a type string (stripping any leading `!`) to its canonical AIR guard kind. */
export function xaAirLCmodGuardKindStr(s: unknown): unknown {
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    return xaAirLGuardKindSym(al_sub(s, 1n, al_len(s)));
  } else {
    return xaAirLGuardKindSym(s);
  }
}

/** Validate compiler-module function parameters and pair each name with its scalar AIR guard kind. */
export function xaAirLCmodCollectParams(ps: unknown, ptypes: unknown, allowbig: unknown, seen: unknown, rawsRev: unknown): unknown {
  if ((ps === null)) {
    return xaAirOk(cons(reverse(rawsRev), seen));
  } else {
    const p = head(ps);
    if ((!symbolp(p))) {
      return xaAirErr("air-lower: malformed parameter");
    } else {
      const nm = xaAirLVarSymStr(p);
      if ((nm === null)) {
        return xaAirErr("air-lower: invalid parameter name");
      } else if (al_truthy(xaSbHasP(nm, seen))) {
        return xaAirErr(("air-lower: duplicate parameter " + nm));
      } else {
        const pt = (pairp(ptypes) ? head(ptypes) : 0n);
        const npt = (pairp(ptypes) ? tail(ptypes) : null);
        const ts = xaAirLCmodTypeSymName(pt, allowbig);
        const gk = ((ts === null) ? null : xaAirLCmodGuardKindStr(ts));
        return xaAirLCmodCollectParams(tail(ps), npt, allowbig, xaSbPut(nm, true, seen), cons(cons(nm, gk), rawsRev));
      }
    }
  }
}

/** Convert a compiler-module function's list of declared capability strings into an AIR capability bitmask. */
export function xaAirLCmodCapsMask(dcaps: unknown, mask: unknown): unknown {
  if ((dcaps === null)) {
    return xaAirOk(mask);
  } else {
    const raw = head(dcaps);
    const low = stringDowncase(raw);
    const bit = xaAirCapBit(low);
    if (al_equal(low, "pure")) {
      return xaAirErr("air-lower: !pure is removed; functions are pure by default");
    } else if ((bit === 0n)) {
      return xaAirErr(("air-lower: unknown capability !" + raw));
    } else {
      return xaAirLCmodCapsMask(tail(dcaps), (mask | bit));
    }
  }
}

/**
 * Build a non-optional structured return-guard descriptor for structs, `pvec`, `future`, `tup:<N>`, the
 * Wave-T9B length-indexed vector descriptors, or ADTs.
 */
export function xaAirLCmodStructRetGuardNonopt(pt: unknown, cmod: unknown): unknown {
  if ((!stringp(pt))) {
    return null;
  } else if (al_equal(pt, "pvec")) {
    return [sym("pvec")];
  } else if (al_equal(pt, "future")) {
    return "future";
  } else if ((!(xaAirLVnSpec(pt) === null))) {
    const sp = xaAirLVnSpec(pt);
    if (al_equal(head(sp), "vec")) {
      return [sym("tup"), tail(sp)];
    } else if ((tail(sp) === null)) {
      return xaAirLCmodGuardKindStr(head(sp));
    } else {
      return [sym("tvec"), head(sp), tail(sp)];
    }
  } else if (((al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "tup:"))) {
    const n = xaAirLParseUint(al_sub(pt, 4n, al_len(pt)));
    if ((n === null)) {
      return null;
    } else {
      return [sym("tup"), n];
    }
  } else {
    const nf = xaTypStructNf(pt, cmod);
    if (numberp(nf)) {
      const tsym = xaAirLCmodTagSymName(pt);
      if ((al_truthy(xaTypStructAllF64P(pt, cmod)) && (nf >= 1n))) {
        return [sym("raw-f64-struct"), nf, tsym];
      } else if ((al_truthy(xaTypStructAllI64P(pt, cmod)) && (nf >= 1n))) {
        return [sym("raw-i64-struct"), nf, tsym];
      } else {
        return [sym("struct"), nf, tsym];
      }
    } else if (((!(xaTypDataRec(pt, cmod) === null)) ||
      ((al_len(pt) >= 4n) && al_equal(al_sub(pt, 0n, 4n), "adt:")))) {
      const dpt = (
        ((al_len(pt) >= 4n) && al_equal(al_sub(pt, 0n, 4n), "adt:"))
          ? ("data:" + al_sub(pt, 4n, al_len(pt)))
          : pt
      );
      const drec = xaTypDataRec(dpt, cmod);
      if ((drec === null)) {
        return null;
      } else {
        return [sym("adt"), head(drec), xaListLen(nth(1n, drec))];
      }
    } else {
      return null;
    }
  }
}

/**
 * Structured guard descriptor for one flattened union member: a scalar AIR kind name, or the composite
 * descriptor of a struct, ADT, `pvec` or tuple member (nil when the member has no runtime guard).
 */
export function xaAirLCmodMemberRetGuard(m: unknown, cmod: unknown): unknown {
  if (al_equal(m, 1n)) {
    return "fix";
  } else if ((!stringp(m))) {
    return null;
  } else {
    return al_or(xaAirLCmodStructRetGuardNonopt(m, cmod), () => xaAirLCmodGuardKindStr(m));
  }
}

/**
 * Member descriptors of a union in order, or nil as soon as one member has no guard (which leaves the union
 * unconstrained, so no guard may be emitted for it).
 */
export function xaAirLCmodOrRetGuardLoop(ms: unknown, cmod: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const d = xaAirLCmodMemberRetGuard(head(ms), cmod);
    if ((d === null)) {
      return null;
    } else {
      return xaAirLCmodOrRetGuardLoop(tail(ms), cmod, cons(d, acc));
    }
  }
}

/**
 * Build a structured return-guard descriptor for a struct, `pvec`, `future`, `tup:<N>`, `opt:<inner>`, ADT,
 * `(or ...)` union, or `(opt ...)` nullable return type.
 */
export function xaAirLCmodStructRetGuard(pt: unknown, cmod: unknown): unknown {
  if ((al_truthy(xaAirLTyOrP(pt)) || al_truthy(xaAirLTyOptP(pt)))) {
    const fl = xaAirLTyFlatten(pt);
    const ds = xaAirLCmodOrRetGuardLoop(tail(fl), cmod, null);
    if ((ds === null)) {
      return null;
    } else if ((head(fl) === null)) {
      if ((tail(ds) === null)) {
        return head(ds);
      } else {
        return cons(sym("or"), ds);
      }
    } else {
      return [sym("opt"), ((tail(ds) === null) ? head(ds) : cons(sym("or"), ds))];
    }
  } else if ((!stringp(pt))) {
    return null;
  } else if (((al_len(pt) >= 5n) && al_equal(al_sub(pt, 0n, 4n), "opt:"))) {
    const inner = xaAirLStripOptPfx(pt);
    const ig = al_or(xaAirLCmodStructRetGuardNonopt(inner, cmod), () => xaAirLGuardKindSym(inner));
    if ((ig === null)) {
      return null;
    } else {
      return [sym("opt"), ig];
    }
  } else {
    return xaAirLCmodStructRetGuardNonopt(pt, cmod);
  }
}

/**
 * Convert one compiled-module (`cmod`) function record into an AIR-lowerable def record with struct/ADT
 * guards, tracing, and caps.
 */
export function xaAirLCmodBuildDef(fname: unknown, frec: unknown, cmod: unknown, ftypes: unknown, fncaps: unknown, tfn: unknown): unknown {
  if (al_equal(fname, "xa-std-lparen")) {
    return xaAirOk(["xa-std-lparen", null, 1n, 0n, [xaStdLparen()], null, null, null, null, null]);
  } else if (al_equal(fname, "xa-std-rparen")) {
    return xaAirOk(["xa-std-rparen", null, 1n, 0n, [xaStdRparen()], null, null, null, null, null]);
  } else {
    const oparams0 = nth(2n, frec);
    const body0 = nth(3n, frec);
    const obody1 = ((body0 === null) ? [null] : body0);
    const fthit = ((ftypes === null) ? null : xaSbGet(fname, ftypes));
    const ptypes = ((fthit === null) ? null : head(tail(fthit)));
    const rtype = ((fthit === null) ? 0n : tail(tail(fthit)));
    const sguard = xaAirLCmodStructRetGuard(rtype, cmod);
    const symret = ((sguard === null) ? xaAirLCmodStructGuardExpr(sym("__air_ret"), rtype, cmod) : null);
    const guardP = ((!(symret === null)) ? true : xaAirLCmodHasStructParamP(ptypes, cmod));
    const renameP = (al_truthy(guardP) ? xaAirLCmodAnyReservedParamP(oparams0) : null);
    const params0 = (al_truthy(renameP) ? xaAirLCmodGuardFreshParams(oparams0, 0n, null) : oparams0);
    const body1 = (
      al_truthy(renameP)
        ? [cons(sym("let"), cons(xaTraceParamBnds(oparams0, params0, null), obody1))]
        : obody1
    );
    const tracedP = ((!(tfn === null)) ? xaTraceMatchesP(tfn, fname) : null);
    const tr = (al_truthy(tracedP) ? xaMaybeTraceFn(fname, params0, body1, cmod) : cons(params0, body1));
    const useParams = head(tr);
    const body3 = tail(tr);
    const body3r = xaVecnWrapRetGuards(body3, rtype, symret, useParams, ptypes, cmod);
    const body4 = (
      (!al_truthy(guardP))
        ? body3r
        : (() => {
          const rp = xaAirLCmodRevParamTypes(useParams, ptypes, null, null);
          return xaAirLCmodWrapParamGuardsRev(head(rp), tail(rp), body3r, cmod);
        })()
    );
    const body = xaAirLStripContracts(body4);
    const allowbig = xaAirLCmodRawI64CtorP(fname, rtype, obody1, cmod);
    const pr = xaAirLCmodCollectParams(useParams, ptypes, allowbig, new Map(), null);
    if (al_truthy(xaAirErrP(pr))) {
      return pr;
    } else if ((xaListLen(useParams) > 1030n)) {
      return xaAirErr(("air-lower: Too many function parameters (max 1030) in " + fname));
    } else if ((body === null)) {
      return xaAirErr(("air-lower: empty body in " + fname));
    } else {
      const chit = ((fncaps === null) ? null : xaSbGet(fname, fncaps));
      const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
      const dcaps0 = ((cspec === null) ? null : head(cspec));
      const needIo = (
        (!(tfn === null))
          ? (al_truthy(tracedP) ? tracedP : al_bool((!al_truthy(xaTraceStdHelperP(fname)))))
          : null
      );
      const dcaps = (
        (al_truthy(needIo) && (xaAirLCmodInStrListP("io", dcaps0) === null))
          ? cons("io", dcaps0)
          : dcaps0
      );
      const cr = ((dcaps === null) ? xaAirOk(0n) : xaAirLCmodCapsMask(dcaps, 0n));
      if (al_truthy(xaAirErrP(cr))) {
        return cr;
      } else {
        const pinfo = xaAirLFinalizeParamsLoop(head(tail(pr)), tail(tail(pr)), 0n, null, null, null);
        const rsymStr = ((!(sguard === null)) ? null : ((al_equal(rtype, 1n) && al_truthy(xaAirLCmodRawI64RefP(fname, obody1, cmod))) ? null : (((al_equal(rtype, 0n) ||
            al_equal(rtype, "bool") ||
            al_truthy(xaAirLTyOrP(rtype)) ||
            al_truthy(xaAirLTyOptP(rtype))) &&
          al_equal(xaCmodDeclaredRetcnt(fname, cmod), 1n)) ? "any" : xaAirLCmodTypeSymName(rtype, null))));
        const hasRet = (al_bool((!(sguard === null))) || al_bool((!(rsymStr === null))));
        const rgk = ((!(sguard === null)) ? sguard : (al_truthy(hasRet) ? xaAirLCmodGuardKindStr(rsymStr) : null));
        const rguards = ((rgk === null) ? null : [rgk]);
        const fbipPn = (
          al_truthy(xaCmodO2P(cmod))
            ? xaAirLCmodFbipPnamesLoop(fname, nth(2n, pinfo), cmod, null, null)
            : null
        );
        const kst = xaAppendFast(
          (al_truthy(guardP) ? xaAirLCmodRawStructParams(useParams, ptypes, cmod, null) : null),
          xaAirLCmodUniqParams(fname, useParams, cmod)
        );
        const sgi = (
          (al_truthy(guardP) && (!al_truthy(tracedP)))
            ? [body3r, useParams, ptypes, xaAirLCmodParamDescs(useParams, ptypes, cmod, null)]
            : null
        );
        return xaAirOk(
          [
            fname,
            nth(0n, pinfo),
            1n,
            tail(cr),
            body,
            null,
            nth(1n, pinfo),
            rguards,
            hasRet,
            nth(2n, pinfo),
            fbipPn,
            kst,
            sgi
          ]
        );
      }
    }
  }
}

/**
 * Unique (`!T`) parameters `(pname uniq base)` of a definition from the uniqueness table (whose checker guarantees
 * affine use), for in-place updates (`xa-air-l-fbip-upd-lbl`).
 */
export function xaAirLCmodUniqParams(fname: unknown, params: unknown, cmod: unknown): unknown {
  const uhit = xaUqUtblGet(fname, xaCmodUtbl(cmod));
  if (((uhit === null) || (!pairp(tail(uhit))))) {
    return null;
  } else {
    return xaAirLCmodUniqParamsLoop(params, head(tail(uhit)), null);
  }
}

/** Zip parameter names with their unique container kinds. */
export function xaAirLCmodUniqParamsLoop(params: unknown, puniqs: unknown, acc: unknown): unknown {
  if (((params === null) || (!pairp(puniqs)))) {
    return reverse(acc);
  } else {
    const pn = (symbolp(head(params)) ? symbolToString(head(params)) : head(params));
    return xaAirLCmodUniqParamsLoop(tail(params), tail(puniqs), ((stringp(pn) && stringp(head(puniqs))) ? cons([pn, sym("uniq"), head(puniqs)], acc) : acc));
  }
}

/** Struct guard descriptor (`xa-air-l-cmod-struct-ret-guard`) of each parameter's type, nil for the unguarded ones. */
export function xaAirLCmodParamDescs(params: unknown, ptypes: unknown, cmod: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaAirLCmodParamDescs(tail(params), (pairp(ptypes) ? tail(ptypes) : null), cmod, cons((pairp(ptypes) ? xaAirLCmodStructRetGuard(head(ptypes), cmod) : null), acc));
  }
}

/**
 * Raw f64/i64 struct parameters `(pname sub nf)` of a definition: each one's struct guard wraps the whole body, so its
 * fields can be read unchecked inside it (see `xa-air-l-known-raw-struct-nf`).
 */
export function xaAirLCmodRawStructParams(params: unknown, ptypes: unknown, cmod: unknown, acc: unknown): unknown {
  if (((params === null) || (!pairp(ptypes)))) {
    return reverse(acc);
  } else {
    const d = xaAirLCmodStructRetGuard(head(ptypes), cmod);
    const pn = (symbolp(head(params)) ? symbolToString(head(params)) : head(params));
    return xaAirLCmodRawStructParams(tail(params), tail(ptypes), cmod, ((!(pairp(d) && stringp(pn))) ? acc : (al_eq(head(d), sym("raw-f64-struct")) ? cons([pn, 120n, nth(1n, d)], acc) : (al_eq(head(d), sym("raw-i64-struct")) ? cons([pn, 152n, nth(1n, d)], acc) : acc))));
  }
}

/**
 * Iterate over a compiler module's ordered function names to build normalized AIR def records and
 * signature entries.
 */
export function xaAirLCmodScanDefsLoop(names: unknown, funs: unknown, cmod: unknown, ftypes: unknown, fncaps: unknown, tfn: unknown, fnSigs: unknown, defsRev: unknown): unknown {
  if ((names === null)) {
    return xaAirOk(cons(fnSigs, defsRev));
  } else {
    const fname = head(names);
    const fhit = xaSbGet(fname, funs);
    if ((fhit === null)) {
      return xaAirLCmodScanDefsLoop(tail(names), funs, cmod, ftypes, fncaps, tfn, fnSigs, defsRev);
    } else if (al_truthy(xaSbHasP(fname, fnSigs))) {
      return xaAirErr(("air-lower: duplicate function " + fname));
    } else {
      const dr = xaAirLCmodBuildDef(fname, tail(fhit), cmod, ftypes, fncaps, tfn);
      if (al_truthy(xaAirErrP(dr))) {
        return dr;
      } else {
        const d = tail(dr);
        const nsigs = xaSbPut(fname, [xaListLen(nth(1n, d)), nth(2n, d), nth(3n, d), nth(7n, d)], fnSigs);
        return xaAirLCmodScanDefsLoop(tail(names), funs, cmod, ftypes, fncaps, tfn, nsigs, cons(d, defsRev));
      }
    }
  }
}

/** Parse keyword-style `cmod` lowering options (`mod-name`, `pure-clo`, `ext-sigs`) from a property list. */
export function xaAirLCmodParsePlist(xs: unknown, mn: unknown, pc: unknown, es: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return [mn, pc, es];
  } else {
    const k = stringDowncase(al_str(head(xs)));
    const v = head(tail(xs));
    if ((al_equal(k, "mod-name") || al_equal(k, ":mod-name"))) {
      return xaAirLCmodParsePlist(tail(tail(xs)), (stringp(v) ? v : mn), pc, es);
    } else if ((al_equal(k, "pure-clo") ||
      al_equal(k, ":pure-clo") ||
      al_equal(k, "pure-clo-verified") ||
      al_equal(k, ":pure-clo-verified"))) {
      return xaAirLCmodParsePlist(tail(tail(xs)), mn, v, es);
    } else if ((al_equal(k, "ext-sigs") || al_equal(k, ":ext-sigs"))) {
      return xaAirLCmodParsePlist(tail(tail(xs)), mn, pc, v);
    } else {
      return xaAirLCmodParsePlist(tail(tail(xs)), mn, pc, es);
    }
  }
}

/**
 * Normalize flexible `cmod` lowering options (nil, bool, map, plist, or positional list) into `(mod-name
 * pure-clo ext-sigs)`.
 */
export function xaAirLCmodParseOpts(opts: unknown): unknown {
  if ((opts === null)) {
    return ["module", null, null];
  } else if (al_eq(opts, true)) {
    return ["module", true, null];
  } else if (mapp(opts)) {
    const mn = opts.get("mod-name");
    return [(stringp(mn) ? mn : "module"), opts.get("pure-clo"), opts.get("ext-sigs")];
  } else if (pairp(opts)) {
    if (symbolp(head(opts))) {
      return xaAirLCmodParsePlist(opts, "module", null, null);
    } else {
      const mn = nth(0n, opts);
      return [
        (stringp(mn) ? mn : "module"),
        (pairp(tail(opts)) ? nth(1n, opts) : null),
        ((pairp(tail(opts)) && pairp(tail(tail(opts)))) ? nth(2n, opts) : null)
      ];
    }
  } else {
    return ["module", al_bool((!(opts === null))), null];
  }
}

/** True for the kinds a `list` guard accepts (`pair`, `nil`, or the `list` union itself). */
export function xaAirLCwListKP(k: unknown): unknown {
  return (al_equal(k, "pair") || (al_equal(k, "nil") || al_equal(k, "list")));
}

/** True for the kinds a `number` guard accepts (fixnum, bigint, boxed `f64`, or the `number` union itself). */
export function xaAirLCwNumKP(k: unknown): unknown {
  return (al_equal(k, "fix") || (al_equal(k, "bigint") || (al_equal(k, "f64") || al_equal(k, "number"))));
}

/**
 * True for a struct/tuple kind: `(S . desc)` for a value passing guard descriptor `desc` (`(raw-f64-struct nf tag)`,
 * `(raw-i64-struct nf tag)`, `(struct nf tag)`, `(adt base nvars)`, `(pvec)`, or `(tup n)`), or `(R lo hi [len])`
 * for a plain vector whose slot 0 is a fixnum ADT tag in `[lo, hi]` with optional exact length `len`.
 */
export function xaAirLCwStP(k: unknown): unknown {
  return (pairp(k) && (al_eq(head(k), sym("s")) || al_eq(head(k), sym("r"))));
}

/** True for an optional nullable kind `(O . inner)`. */
export function xaAirLCwOptP(k: unknown): unknown {
  return (pairp(k) && al_eq(head(k), sym("o")));
}

/** Exact plain boxed vector (subtag 104) length of a struct/tuple kind, or nil when unknown or raw-struct. */
export function xaAirLCwStPlainLen(k: unknown): unknown {
  if ((!al_truthy(xaAirLCwStP(k)))) {
    return null;
  } else if (al_eq(head(k), sym("s"))) {
    const t1 = nth(1n, k);
    if (al_eq(t1, sym("tup"))) {
      return nth(2n, k);
    } else if (al_eq(t1, sym("struct"))) {
      return al_wrap((nth(2n, k) + 1n));
    } else if (al_eq(t1, sym("pvec"))) {
      return 5n;
    } else {
      return null;
    }
  } else if ((xaListLen(k) > 3n)) {
    return nth(3n, k);
  } else {
    return null;
  }
}

/**
 * AIR kind every value of struct/tuple kind `k` has: raw structs and length-indexed typed vectors keep their
 * own subtag kind, the others are plain vectors.
 */
export function xaAirLCwStBase(k: unknown): unknown {
  if ((al_eq(head(k), sym("s")) && al_eq(nth(1n, k), sym("raw-f64-struct")))) {
    return "raw-f64-struct";
  } else if ((al_eq(head(k), sym("s")) && al_eq(nth(1n, k), sym("raw-i64-struct")))) {
    return "raw-i64-struct";
  } else if ((al_eq(head(k), sym("s")) && al_eq(nth(1n, k), sym("tvec")))) {
    return nth(2n, k);
  } else {
    return "vec";
  }
}

/**
 * Closed-world kind of a non-optional structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`,
 * `tvec`), else `'none`. A `(or ...)` union admits values of several kinds at once, so it is deliberately
 * unknown here: no caller may read one concrete kind out of it, and no guard of it is ever proven redundant.
 */
export function xaAirLCwDescKindNonopt(d: unknown): unknown {
  if (stringp(d)) {
    return d;
  } else if (al_truthy(xaAirLGkOrP(d))) {
    return sym("none");
  } else if ((pairp(d) &&
    (al_eq(head(d), sym("raw-f64-struct")) ||
      al_eq(head(d), sym("raw-i64-struct")) ||
      al_eq(head(d), sym("struct")) ||
      al_eq(head(d), sym("adt")) ||
      al_eq(head(d), sym("pvec")) ||
      al_eq(head(d), sym("tup")) ||
      al_eq(head(d), sym("tvec"))))) {
    return cons(sym("s"), d);
  } else {
    return sym("none");
  }
}

/**
 * Closed-world kind of a structured guard descriptor (`struct`, `raw-*`, `adt`, `pvec`, `tup`, `tvec`, `opt`),
 * else `'none`.
 */
export function xaAirLCwDescKind(d: unknown): unknown {
  if ((pairp(d) && al_eq(head(d), sym("opt")))) {
    const ik = xaAirLCwDescKindNonopt(xaAirLGkOptInner(d));
    if ((al_eq(ik, sym("none")) || al_equal(ik, "nil"))) {
      return sym("none");
    } else {
      return cons(sym("o"), ik);
    }
  } else {
    return xaAirLCwDescKindNonopt(d);
  }
}

/**
 * True when every value of struct/tuple kind `k` passes the guard of struct/tuple kind `g`: equal kinds, an ADT tag
 * range inside `[base, base + nvars)`, or a plain-vec kind with exact length matching `(S tup n)`.
 */
export function xaAirLCwStSatP(k: unknown, g: unknown): unknown {
  if (al_equal(k, g)) {
    return true;
  } else if ((pairp(k) &&
    al_eq(head(k), sym("r")) &&
    al_eq(head(g), sym("s")) &&
    al_eq(nth(1n, g), sym("adt")))) {
    return (al_bool((nth(1n, k) >= nth(2n, g))) && al_bool((nth(2n, k) < (nth(2n, g) + nth(3n, g)))));
  } else if ((al_eq(head(g), sym("s")) && al_eq(nth(1n, g), sym("tup")))) {
    const kl = xaAirLCwStPlainLen(k);
    return (numberp(kl) && al_equal(kl, nth(2n, g)));
  } else {
    return null;
  }
}

/**
 * Join of two struct/tuple kinds: equal kind, hull of two ADT tag ranges (preserving equal length), ADT guard covering
 * a range, common exact plain-vec length `(S tup n)`, else join of their AIR kinds.
 */
export function xaAirLCwStJoin(a: unknown, b: unknown): unknown {
  if (al_equal(a, b)) {
    return a;
  } else if ((al_eq(head(a), sym("r")) && al_eq(head(b), sym("r")))) {
    const la = xaAirLCwStPlainLen(a);
    const lb = xaAirLCwStPlainLen(b);
    const lo = ((nth(1n, a) < nth(1n, b)) ? nth(1n, a) : nth(1n, b));
    const hi = ((nth(2n, a) > nth(2n, b)) ? nth(2n, a) : nth(2n, b));
    if ((numberp(la) && al_equal(la, lb))) {
      return [sym("r"), lo, hi, la];
    } else {
      return [sym("r"), lo, hi];
    }
  } else if ((al_eq(head(a), sym("r")) && al_eq(head(b), sym("s")) && al_truthy(xaAirLCwStSatP(a, b)))) {
    return b;
  } else if ((al_eq(head(b), sym("r")) && al_eq(head(a), sym("s")) && al_truthy(xaAirLCwStSatP(b, a)))) {
    return a;
  } else {
    const la = xaAirLCwStPlainLen(a);
    const lb = xaAirLCwStPlainLen(b);
    if ((numberp(la) && al_equal(la, lb))) {
      return [sym("s"), sym("tup"), la];
    } else {
      return xaAirLCwJoin(xaAirLCwStBase(a), xaAirLCwStBase(b));
    }
  }
}

/**
 * True for the members of the AIR `vec` family a `vec` guard accepts (plain vectors, raw f64/i64 structs and the
 * struct kinds). A length-indexed typed vector (`(S tvec "f64-vec" N)`) is NOT one: `f64-vec` .. `u8-vec` carry
 * their own header subtags and fail a plain `vec` check.
 */
export function xaAirLCwVecKP(k: unknown): unknown {
  return (
    al_equal(k, "vec")
      ? true
      : (
        al_equal(k, "raw-f64-struct")
          ? true
          : (
            al_equal(k, "raw-i64-struct")
              ? true
              : (
                al_truthy(xaAirLCwStP(k))
                  ? al_bool((!(al_eq(head(k), sym("s")) && al_eq(nth(1n, k), sym("tvec")))))
                  : null
              )
          )
      )
  );
}

/** True for a multiple-value kind `(mv k0 k1 ...)`. */
export function xaAirLCwMvP(k: unknown): unknown {
  return (pairp(k) && al_eq(head(k), sym("mv")));
}

/** Single-value view of a kind: slot 0 of a multiple-value kind (`nil` for zero values), else the kind itself. */
export function xaAirLCwK1(k: unknown): unknown {
  if ((!al_truthy(xaAirLCwMvP(k)))) {
    return k;
  } else if (pairp(tail(k))) {
    return nth(1n, k);
  } else {
    return "nil";
  }
}

/** Non-nil projection of a single-value kind (used for short-circuiting non-final `or` operands). */
export function xaAirLCwNonnil(k: unknown): unknown {
  const k1 = xaAirLCwK1(k);
  if (al_equal(k1, "nil")) {
    return sym("bot");
  } else if (al_truthy(xaAirLCwOptP(k1))) {
    return tail(k1);
  } else if (al_equal(k1, "list")) {
    return "pair";
  } else {
    return k1;
  }
}

/** Slotwise join of two multiple-value slot lists; a slot only one side has becomes `'none` (it may be padded). */
export function xaAirLCwJoinSlots(as: unknown, bs: unknown, acc: unknown): unknown {
  if (((as === null) && (bs === null))) {
    return cons(sym("mv"), reverse(acc));
  } else if (((as === null) || (bs === null))) {
    return xaAirLCwJoinSlots((pairp(as) ? tail(as) : null), (pairp(bs) ? tail(bs) : null), cons(sym("none"), acc));
  } else {
    return xaAirLCwJoinSlots(tail(as), tail(bs), cons(xaAirLCwJoin(head(as), head(bs)), acc));
  }
}

/** Wrap a non-nil joined kind into `(O . j)` unless it is already unknown, multi-value, `nil`, or `list`. */
export function xaAirLCwWrapOpt(j: unknown): unknown {
  if ((al_eq(j, sym("none")) || al_truthy(xaAirLCwMvP(j)))) {
    return sym("none");
  } else if (al_eq(j, sym("bot"))) {
    return "nil";
  } else if ((al_equal(j, "nil") || al_equal(j, "list") || al_truthy(xaAirLCwOptP(j)))) {
    return j;
  } else if (al_equal(j, "pair")) {
    return "list";
  } else {
    return cons(sym("o"), j);
  }
}

/** Least upper bound of two non-optional, non-nil, single-value closed-world kinds. */
export function xaAirLCwJoinNonopt(a: unknown, b: unknown): unknown {
  if (al_eq(a, sym("bot"))) {
    return b;
  } else if (al_eq(b, sym("bot"))) {
    return a;
  } else if ((al_eq(a, sym("none")) || al_eq(b, sym("none")))) {
    return sym("none");
  } else if (al_equal(a, b)) {
    return a;
  } else if ((al_truthy(xaAirLCwStP(a)) && al_truthy(xaAirLCwStP(b)))) {
    return xaAirLCwStJoin(a, b);
  } else if (al_truthy(xaAirLCwStP(a))) {
    if (stringp(b)) {
      return xaAirLCwJoinNonopt(xaAirLCwStBase(a), b);
    } else {
      return sym("none");
    }
  } else if (al_truthy(xaAirLCwStP(b))) {
    if (stringp(a)) {
      return xaAirLCwJoinNonopt(a, xaAirLCwStBase(b));
    } else {
      return sym("none");
    }
  } else if (((!stringp(a)) || (!stringp(b)))) {
    return sym("none");
  } else if ((al_truthy(xaAirLCwListKP(a)) && al_truthy(xaAirLCwListKP(b)))) {
    return "list";
  } else if ((al_truthy(xaAirLCwNumKP(a)) && al_truthy(xaAirLCwNumKP(b)))) {
    return "number";
  } else if ((al_truthy(xaAirLCwVecKP(a)) && al_truthy(xaAirLCwVecKP(b)))) {
    return "vec";
  } else {
    return sym("none");
  }
}

/**
 * Least upper bound of two closed-world kinds: `'bot` is the identity, `'none` absorbs, multiple-value kinds join
 * slotwise (a single value counting as one slot), `nil` joins with concrete kinds to `(O . k)` (or `list` for `pair`),
 * and mixed list, number or vec family kinds widen to their AIR union.
 */
export function xaAirLCwJoin(a: unknown, b: unknown): unknown {
  if (al_eq(a, sym("bot"))) {
    return b;
  } else if (al_eq(b, sym("bot"))) {
    return a;
  } else if ((al_eq(a, sym("none")) || al_eq(b, sym("none")))) {
    return sym("none");
  } else if ((al_truthy(xaAirLCwMvP(a)) || al_truthy(xaAirLCwMvP(b)))) {
    return xaAirLCwJoinSlots((al_truthy(xaAirLCwMvP(a)) ? tail(a) : [a]), (al_truthy(xaAirLCwMvP(b)) ? tail(b) : [b]), null);
  } else if (al_equal(a, b)) {
    return a;
  } else if (al_equal(a, "nil")) {
    return xaAirLCwWrapOpt(b);
  } else if (al_equal(b, "nil")) {
    return xaAirLCwWrapOpt(a);
  } else if ((al_truthy(xaAirLCwOptP(a)) && al_truthy(xaAirLCwOptP(b)))) {
    return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(tail(a), tail(b)));
  } else if (al_truthy(xaAirLCwOptP(a))) {
    return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(tail(a), b));
  } else if (al_truthy(xaAirLCwOptP(b))) {
    return xaAirLCwWrapOpt(xaAirLCwJoinNonopt(a, tail(b)));
  } else {
    return xaAirLCwJoinNonopt(a, b);
  }
}

/**
 * True when every value of kind `k` passes the runtime check of guard kind `g`: an `h.check` kind, a struct/tuple
 * guard kind, or an optional `(O . inner)` guard kind (`'bot` passes vacuously).
 */
export function xaAirLCwSatP(k: unknown, g: unknown): unknown {
  if (al_eq(k, sym("bot"))) {
    return true;
  } else if (al_truthy(xaAirLCwOptP(g))) {
    if (al_equal(k, "nil")) {
      return true;
    } else if (al_truthy(xaAirLCwOptP(k))) {
      return xaAirLCwSatP(tail(k), tail(g));
    } else {
      return xaAirLCwSatP(k, tail(g));
    }
  } else if (al_truthy(xaAirLCwOptP(k))) {
    return (al_equal(g, "list") ? xaAirLCwSatP(tail(k), "list") : null);
  } else if (al_truthy(xaAirLCwStP(g))) {
    return xaAirLCwStSatP(k, g);
  } else if ((al_truthy(xaAirLCwStP(k)) && stringp(g))) {
    return xaAirLCwSatP(xaAirLCwStBase(k), g);
  } else if (((!stringp(k)) || (!stringp(g)))) {
    return null;
  } else if (al_equal(k, g)) {
    return true;
  } else if (al_equal(g, "list")) {
    return xaAirLCwListKP(k);
  } else if (al_equal(g, "int")) {
    return xaAirLIntKindP(k);
  } else if (al_equal(g, "number")) {
    return xaAirLCwNumKP(k);
  } else if (al_equal(g, "vec")) {
    return xaAirLCwVecKP(k);
  } else {
    return null;
  }
}

/**
 * Runtime kind of a quoted or self-evaluating datum (quoted vectors are plain subtag-104 tuples of known length).
 * A quoted vector literal reaches the walk as the reader's `(__xa_vec_lit e ...)` marker list, never as a `vecp`,
 * so it must be classified as a tuple before the `pairp` arm (matching `xa-air-l-emit-quoted`); misreading it as
 * `"pair"` would elide a `pair` guard on a value that is really a boxed vector.
 */
export function xaAirLCwDatumKind(d: unknown): unknown {
  if ((d === null)) {
    return "nil";
  } else if (f64p(d)) {
    return "f64";
  } else if (numberp(d)) {
    if (al_truthy(xaAirLFixnumFits(d))) {
      return "fix";
    } else {
      return "bigint";
    }
  } else if (stringp(d)) {
    return "string";
  } else if (symbolp(d)) {
    return "symbol";
  } else if ((al_truthy(xaAirLVecLitHeadP(d)) && al_truthy(xaAirProperListP(d)))) {
    return [sym("s"), sym("tup"), xaListLen(tail(d))];
  } else if (pairp(d)) {
    return "pair";
  } else if (vecp(d)) {
    return [sym("s"), sym("tup"), al_len(d)];
  } else {
    return sym("none");
  }
}

/** Kind proven by an AIR result fact (`fix`, `(kind K)` or `(tag 7)`), else `'none`. */
export function xaAirLCwFactKind(f: unknown): unknown {
  if (al_equal(f, "fix")) {
    return "fix";
  } else if ((pairp(f) && al_equal(head(f), "kind") && pairp(tail(f)) && stringp(nth(1n, f)))) {
    return nth(1n, f);
  } else if ((pairp(f) && al_equal(head(f), "tag") && pairp(tail(f)) && al_equal(nth(1n, f), 7n))) {
    return "nil";
  } else {
    return sym("none");
  }
}

/**
 * Result kind of builtin `bn` applied to argument kinds `kinds` (`argc` of them): the AIR-H proven result fact of the
 * op or runtime routine `xa-air-l-plan-builtin-opts` lowers it to, refined for kind-preserving `put` and string `at`
 * (`'bot` for `error`, `'none` when unknown).
 */
export function xaAirLCwBiKind(bn: unknown, argc: unknown, kinds: unknown): unknown {
  const hop = ((!(xaAirLUnaryHOp(bn) === null)) ? xaAirLUnaryHOp(bn) : ((!(xaAirLBinaryHOp(bn) === null)) ? xaAirLBinaryHOp(bn) : ((!(xaAirLTernaryHOp(bn) === null)) ? xaAirLTernaryHOp(bn) : null)));
  if ((al_equal(bn, "error") || al_equal(bn, "__xa_contract_fail"))) {
    return sym("bot");
  } else if ((al_equal(bn, "not") ||
    al_equal(bn, "null") ||
    (!(xaAirLPredKind(bn) === null)) ||
    (!(xaAirLCmpOp(bn) === null)))) {
    return sym("none");
  } else if (al_equal(bn, "fx-")) {
    return "fix";
  } else if (al_equal(bn, "__xa_future")) {
    return "future";
  } else if (al_equal(bn, "vec-set")) {
    const k0 = (pairp(kinds) ? head(kinds) : sym("none"));
    const pl = xaAirLCwStPlainLen(k0);
    if (al_eq(k0, sym("bot"))) {
      return sym("bot");
    } else if (numberp(pl)) {
      return [sym("s"), sym("tup"), pl];
    } else {
      return "vec";
    }
  } else if ((!(hop === null))) {
    return xaAirLCwFactKind(xaAirOptHDefProvenFact(hop, null));
  } else if (al_equal(bn, "list")) {
    if ((argc === 0n)) {
      return "nil";
    } else {
      return "pair";
    }
  } else if (al_equal(bn, "vec")) {
    return [sym("s"), sym("tup"), argc];
  } else if ((al_equal(bn, "cat") || al_equal(bn, "string-append"))) {
    return "string";
  } else if (al_equal(bn, "map")) {
    return "map";
  } else if (al_equal(bn, "put")) {
    const k0 = (pairp(kinds) ? head(kinds) : sym("none"));
    if (al_eq(k0, sym("bot"))) {
      return sym("bot");
    } else if (numberp(xaAirLCwStPlainLen(k0))) {
      return [sym("s"), sym("tup"), xaAirLCwStPlainLen(k0)];
    } else if ((al_truthy(xaAirLCwStP(k0)) && al_eq(head(k0), sym("s")) && al_eq(nth(1n, k0), sym("tvec")))) {
      return k0;
    } else if (al_truthy(xaAirLCwVecKP(k0))) {
      return "vec";
    } else if ((al_equal(k0, "map") ||
      al_equal(k0, "i64-vec") ||
      al_equal(k0, "f64-vec") ||
      al_equal(k0, "f32-vec") ||
      al_equal(k0, "i32-vec") ||
      al_equal(k0, "u8-vec"))) {
      return k0;
    } else {
      return sym("none");
    }
  } else if (al_equal(bn, "at")) {
    if ((!pairp(kinds))) {
      return sym("none");
    } else if (al_eq(head(kinds), sym("bot"))) {
      return sym("bot");
    } else if (al_equal(head(kinds), "string")) {
      return "fix";
    } else {
      return sym("none");
    }
  } else {
    const bi = xaAirLRtBuiltin(bn);
    if ((bi === null)) {
      return sym("none");
    } else {
      return xaAirLCwFactKind(xaAirOptHRtProvenFact(nth(2n, bi)));
    }
  }
}

/**
 * Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
 * exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
 */
export function xaAirLCwRawCtorKind(f64P: unknown, args: unknown, argc: unknown): unknown {
  const tg = (pairp(args) ? xaAirLUnwrapTagSym(head(args)) : null);
  if ((symbolp(tg) && (!(tg === null)) && (argc >= 2n))) {
    return [
      sym("s"),
      (al_truthy(f64P) ? sym("raw-f64-struct") : sym("raw-i64-struct")),
      al_wrap((argc - 1n)),
      symbolToString(tg)
    ];
  } else if (al_truthy(f64P)) {
    return "raw-f64-struct";
  } else {
    return "raw-i64-struct";
  }
}

/**
 * Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
 * with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
 */
export function xaAirLCwVecLitKind(args: unknown, argc: unknown): unknown {
  const a0 = (pairp(args) ? head(args) : null);
  if ((argc < 1n)) {
    return [sym("s"), sym("tup"), 0n];
  } else if ((pairp(a0) &&
    al_truthy(xaAirProperListP(a0)) &&
    (xaListLen(a0) === 2n) &&
    al_truthy(xaAirLSymEq(head(a0), "quote")) &&
    symbolp(nth(1n, a0)) &&
    (!(nth(1n, a0) === null)))) {
    return [sym("s"), sym("struct"), al_wrap((argc - 1n)), symbolToString(nth(1n, a0))];
  } else if ((numberp(a0) && (!f64p(a0)) && al_truthy(xaAirLFixnumFits(a0)))) {
    return [sym("r"), a0, a0, argc];
  } else {
    return [sym("s"), sym("tup"), argc];
  }
}

/**
 * Result kind of a direct call to `nm`: the kind of a single-value scalar return guard (which the callee checks on
 * every value it returns), else the kind inferred for an unguarded body (`ret-kinds`), else unknown.
 */
export function xaAirLCwRetKind(nm: unknown, ctx: unknown): unknown {
  return xaAirLCwRetKindRk(xaSbGetVal(nm, al_vec_ref(ctx, 1n)), xaSbGetVal(nm, al_vec_ref(ctx, 4n)));
}

/**
 * xa-air-l-cw-ret-kind for a callee whose signature `sig` and `ret-kinds` entry `rk` (nil when absent) the call site
 * already read. Signatures are lists and inferred kinds are never nil, so each read decides membership too.
 */
export function xaAirLCwRetKindRk(sig: unknown, rk: unknown): unknown {
  const rg = (
    (pairp(sig) && pairp(tail(sig)) && pairp(tail(tail(sig))) && pairp(tail(tail(tail(sig)))))
      ? head(tail(tail(tail(sig))))
      : null
  );
  if (pairp(rg)) {
    if ((!((tail(rg) === null) && al_equal(nth(1n, sig), 1n)))) {
      return sym("none");
    } else if (stringp(head(rg))) {
      return head(rg);
    } else {
      return xaAirLCwDescKind(head(rg));
    }
  } else if ((rk === null)) {
    return sym("none");
  } else {
    return rk;
  }
}

/**
 * Replace slot `i` of the closed-world context `#(cands fn-sigs proofs escaped ret-kinds callers cur-fn log bi-kinds)`,
 * where `log` is nil or, while a fixpoint walk records its escape and call events, `('log . events-newest-first)`, and
 * `bi-kinds` memoizes the builtin result kinds that depend on the builtin's name alone (xa-air-l-cw-bi-memo).
 */
export function xaAirLCwCtxSet(ctx: unknown, i: unknown, v: unknown): unknown {
  return [
    ((i === 0n) ? v : al_vec_ref(ctx, 0n)),
    ((i === 1n) ? v : al_vec_ref(ctx, 1n)),
    ((i === 2n) ? v : al_vec_ref(ctx, 2n)),
    ((i === 3n) ? v : al_vec_ref(ctx, 3n)),
    ((i === 4n) ? v : al_vec_ref(ctx, 4n)),
    ((i === 5n) ? v : al_vec_ref(ctx, 5n)),
    ((i === 6n) ? v : al_vec_ref(ctx, 6n)),
    ((i === 7n) ? v : al_vec_ref(ctx, 7n)),
    ((i === 8n) ? v : al_vec_ref(ctx, 8n))
  ];
}

/**
 * Replace slot `i` (2 or 3) of the closed-world context with `v`, appending event `ev` to its event log when one is
 * being recorded.
 */
export function xaAirLCwCtxSetLogged(ctx: unknown, i: unknown, v: unknown, ev: unknown): unknown {
  const lg = al_vec_ref(ctx, 7n);
  return [
    al_vec_ref(ctx, 0n),
    al_vec_ref(ctx, 1n),
    ((i === 2n) ? v : al_vec_ref(ctx, 2n)),
    ((i === 3n) ? v : al_vec_ref(ctx, 3n)),
    al_vec_ref(ctx, 4n),
    al_vec_ref(ctx, 5n),
    al_vec_ref(ctx, 6n),
    ((lg === null) ? null : cons(sym("log"), cons(ev, tail(lg)))),
    al_vec_ref(ctx, 8n)
  ];
}

/** Mark candidate `nm` as escaped (used as a value, shadowed, or called with a mismatched arity). */
export function xaAirLCwEscape(nm: unknown, ctx: unknown): unknown {
  if (al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 0n)))) {
    return xaAirLCwCtxSetLogged(ctx, 3n, xaSbPut(nm, true, al_vec_ref(ctx, 3n)), cons(sym("esc"), nm));
  } else {
    return ctx;
  }
}

/**
 * While inferring return kinds (`cur-fn` set), remember that the current function calls `nm` so a change of `nm`'s
 * inferred kind re-queues it.
 */
export function xaAirLCwNoteCall(nm: unknown, ctx: unknown): unknown {
  return xaAirLCwNoteCallRk(nm, xaSbHasP(nm, al_vec_ref(ctx, 4n)), ctx);
}

/** xa-air-l-cw-note-call given whether `nm` has an inferred kind (`in-rk`). */
export function xaAirLCwNoteCallRk(nm: unknown, inRk: unknown, ctx: unknown): unknown {
  const cur = al_vec_ref(ctx, 6n);
  if (((!stringp(cur)) || (!al_truthy(inRk)))) {
    return ctx;
  } else {
    const cs = xaSbGetVal(nm, al_vec_ref(ctx, 5n));
    if (((!(cs === null)) && al_truthy(xaSbHasP(cur, cs)))) {
      return ctx;
    } else {
      return xaAirLCwCtxSet(ctx, 5n, xaSbPut(nm, xaSbPut(cur, true, ((cs === null) ? new Map() : cs)), al_vec_ref(ctx, 5n)));
    }
  }
}

/**
 * Bind `nm` to kind `k` in a closed-world scope `(vars . setq-set)` (unknown when the scope reassigns it); binding a
 * candidate's name shadows the function, so the candidate is conservatively escaped. Returns `(env . ctx)`.
 */
export function xaAirLCwBind(nm: unknown, k: unknown, env: unknown, ctx: unknown): unknown {
  const sq = tail(env);
  return cons(
    cons(
      xaSbPut(
        nm,
        (((!(sq === null)) && al_truthy(xaSbHasP(nm, sq))) ? sym("none") : xaAirLCwK1(k)),
        head(env)
      ),
      sq
    ),
    xaAirLCwEscape(nm, ctx)
  );
}

/** Bind a name list to a kind list in order (parallel `let`), returning `(env . ctx)`. */
export function xaAirLCwBindAll(names: unknown, kinds: unknown, env: unknown, ctx: unknown): unknown {
  if ((names === null)) {
    return cons(env, ctx);
  } else {
    const br = xaAirLCwBind(head(names), (pairp(kinds) ? head(kinds) : sym("none")), env, ctx);
    return xaAirLCwBindAll(tail(names), (pairp(kinds) ? tail(kinds) : null), head(br), tail(br));
  }
}

/** Bind `lambda` or `mv-let` names (bare symbols or typed `(x T)` forms) as unknown kinds, returning `(env . ctx)`. */
export function xaAirLCwBindUnknown(ps: unknown, env: unknown, ctx: unknown): unknown {
  if ((!pairp(ps))) {
    return cons(env, ctx);
  } else {
    const p = head(ps);
    const nm = (symbolp(p) ? symbolToString(p) : ((pairp(p) && symbolp(head(p))) ? symbolToString(head(p)) : null));
    if ((nm === null)) {
      return xaAirLCwBindUnknown(tail(ps), env, ctx);
    } else {
      const br = xaAirLCwBind(nm, sym("none"), env, ctx);
      return xaAirLCwBindUnknown(tail(ps), head(br), tail(br));
    }
  }
}

/**
 * Bind `mv-let`/`bind` names to the slots of producer kind `p`: per-slot kinds of a multiple-value kind, a single
 * value's kind for the first name, `'bot` for all when `p` yields nothing, and unknown otherwise. Returns `(env . ctx)`.
 */
export function xaAirLCwBindMv(vars: unknown, p: unknown, env: unknown, ctx: unknown): unknown {
  if ((!pairp(vars))) {
    return cons(env, ctx);
  } else {
    const v = head(vars);
    const nm = (symbolp(v) ? symbolToString(v) : null);
    const k = (al_eq(p, sym("bot")) ? sym("bot") : (al_truthy(xaAirLCwMvP(p)) ? (pairp(tail(p)) ? nth(1n, p) : sym("none")) : p));
    const np = (al_eq(p, sym("bot")) ? sym("bot") : (al_truthy(xaAirLCwMvP(p)) ? (pairp(tail(p)) ? cons(sym("mv"), tail(tail(p))) : sym("none")) : sym("none")));
    const br = ((nm === null) ? cons(env, ctx) : xaAirLCwBind(nm, k, env, ctx));
    return xaAirLCwBindMv(tail(vars), np, head(br), tail(br));
  }
}

/**
 * Make the bound names among `names` unknown (variables a `lambda` body reassigns; captures are by value, so every
 * other captured variable keeps its kind).
 */
export function xaAirLCwForget(names: unknown, vm: unknown): unknown {
  if ((names === null)) {
    return vm;
  } else if (al_truthy(xaSbHasP(head(names), vm))) {
    return xaAirLCwForget(tail(names), xaSbPut(head(names), sym("none"), vm));
  } else {
    return xaAirLCwForget(tail(names), vm);
  }
}

/**
 * Kind of a symbol reference resolved like `xa-air-l-eval`; a candidate used as a value escapes. Returns `(k . ctx)`.
 * Scope kinds are never nil, so one lookup both finds a bound name and reads its kind.
 */
export function xaAirLCwSymKind(e: unknown, env: unknown, ctx: unknown): unknown {
  const nm = symbolToString(e);
  const alias = xaBiAliasP(nm);
  const vk = (al_truthy(alias) ? null : xaSbGetVal(nm, head(env)));
  if (al_truthy(alias)) {
    return cons("closure", ctx);
  } else if ((!(vk === null))) {
    return cons(vk, ctx);
  } else if (al_eq(e, true)) {
    return cons("symbol", ctx);
  } else if (al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 0n)))) {
    return cons("closure", xaAirLCwEscape(nm, ctx));
  } else if (al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 1n)))) {
    return cons("closure", ctx);
  } else if (al_equal(nm, "nil")) {
    return cons("nil", ctx);
  } else if (al_equal(nm, "t")) {
    return cons("symbol", ctx);
  } else {
    return cons(sym("none"), ctx);
  }
}

/**
 * Prepend a lazy `(evs exprs . env)` frame evaluating `exprs` left to right (xa-air-l-cw-run evaluates the first and
 * re-queues the rest), leaving one kind per expression on the kind stack.
 */
export function xaAirLCwPushArgs(exprs: unknown, env: unknown, ks: unknown): unknown {
  if (pairp(exprs)) {
    return cons(cons(sym("evs"), cons(exprs, env)), ks);
  } else {
    return ks;
  }
}

/**
 * Prepend frames evaluating a body sequence (each non-final value popped) so only its last kind remains; an empty
 * body yields `nil`.
 */
export function xaAirLCwPushSeq(body: unknown, env: unknown, ks: unknown): unknown {
  if ((body === null)) {
    return cons([sym("push"), "nil"], ks);
  } else {
    return xaAirLCwPushSeqRev(reverse(body), env, ks, true);
  }
}

/** Prepend the frames of a reversed body sequence; `last-p` marks the final expression, whose kind is kept. */
export function xaAirLCwPushSeqRev(rbody: unknown, env: unknown, ks: unknown, lastP: unknown): unknown {
  if ((rbody === null)) {
    return ks;
  } else {
    return xaAirLCwPushSeqRev(tail(rbody), env, (
      al_truthy(lastP)
        ? cons([sym("ev"), head(rbody), env], ks)
        : cons([sym("ev"), head(rbody), env], cons([sym("pop")], ks))
    ), null);
  }
}

/** Pop `n` kinds, returning `(kinds-in-push-order . rest)`. */
export function xaAirLCwTake(vs: unknown, n: unknown, acc: unknown): unknown {
  if (((n <= 0n) || (vs === null))) {
    return cons(acc, vs);
  } else {
    return xaAirLCwTake(tail(vs), al_wrap((n - 1n)), cons(head(vs), acc));
  }
}

/** Drop `n` kinds from the kind stack. */
export function xaAirLCwDrop(vs: unknown, n: unknown): unknown {
  if (((n <= 0n) || (vs === null))) {
    return vs;
  } else {
    return xaAirLCwDrop(tail(vs), al_wrap((n - 1n)));
  }
}

/** Pop `n` kinds and push their join. */
export function xaAirLCwPopJoin(vs: unknown, n: unknown, acc: unknown): unknown {
  if (((n <= 0n) || (vs === null))) {
    return cons(acc, vs);
  } else {
    return xaAirLCwPopJoin(tail(vs), al_wrap((n - 1n)), xaAirLCwJoin(acc, head(vs)));
  }
}

/** Builtin a call head resolves to (an `__xa_b_` alias, else a name no local or user function shadows), or nil. */
export function xaAirLCwBiHead(hd: unknown, env: unknown, ctx: unknown): unknown {
  if (((hd === null) || (!symbolp(hd)))) {
    return null;
  } else {
    const hn = symbolToString(hd);
    if (al_truthy(xaBiAliasP(hn))) {
      return xaBiName(hn);
    } else if ((al_truthy(xaSbHasP(hn, head(env))) || al_truthy(xaSbHasP(hn, al_vec_ref(ctx, 1n))))) {
      return null;
    } else {
      return hn;
    }
  }
}

/**
 * Narrow variable `x` to kind `k` in a branch scope, keeping an already more precise kind and leaving reassigned
 * (`__xa_setq`) or unbound names alone.
 */
export function xaAirLCwNarrow(x: unknown, k: unknown, env: unknown): unknown {
  const nm = symbolToString(x);
  const vm = head(env);
  const sq = tail(env);
  if (((!(al_truthy(xaSbHasP(nm, vm)))) ||
    ((!(sq === null)) && al_truthy(xaSbHasP(nm, sq))) ||
    al_truthy(xaAirLCwSatP(xaSbGetVal(nm, vm), k)))) {
    return env;
  } else {
    return cons(xaSbPut(nm, k, vm), sq);
  }
}

/**
 * Branch scopes `(then-env . else-env)` of an atomic test: a builtin type predicate applied to a variable, or a bare
 * `list`-kinded variable (non-nil means `pair`); any other test refines nothing.
 */
export function xaAirLCwRefineAtom(tst: unknown, env: unknown, ctx: unknown): unknown {
  if ((pairp(tst) &&
    symbolp(head(tst)) &&
    al_truthy(xaAirProperListP(tst)) &&
    (xaListLen(tst) === 4n) &&
    (al_equal(al_str(head(tst)), "__xa_raw_f64_struct_p") ||
      al_equal(al_str(head(tst)), "__xa_raw_i64_struct_p")) &&
    symbolp(nth(1n, tst)) &&
    (!(nth(1n, tst) === null)) &&
    (!(al_eq(nth(1n, tst), true))) &&
    numberp(nth(2n, tst)) &&
    (!(f64p(nth(2n, tst)))) &&
    al_truthy(xaAirLFixnumFits(nth(2n, tst))) &&
    (nth(2n, tst) >= 1n) &&
    symbolp(xaAirLUnwrapTagSym(nth(3n, tst))) &&
    (!(xaAirLUnwrapTagSym(nth(3n, tst)) === null)))) {
    return cons(
      xaAirLCwNarrow(nth(1n, tst), [
        sym("s"),
        (
          al_equal(al_str(head(tst)), "__xa_raw_f64_struct_p")
            ? sym("raw-f64-struct")
            : sym("raw-i64-struct")
        ),
        nth(2n, tst),
        symbolToString(xaAirLUnwrapTagSym(nth(3n, tst)))
      ], env),
      env
    );
  } else if ((pairp(tst) &&
    symbolp(head(tst)) &&
    al_truthy(xaAirProperListP(tst)) &&
    (xaListLen(tst) === 2n) &&
    al_equal(al_str(head(tst)), "__xa_plain_vec_p") &&
    symbolp(nth(1n, tst)) &&
    (!(nth(1n, tst) === null)) &&
    (!(al_eq(nth(1n, tst), true))))) {
    return cons(xaAirLCwNarrow(nth(1n, tst), "vec", env), env);
  } else if ((symbolp(tst) &&
    (!(tst === null)) &&
    (!(al_eq(tst, true))) &&
    al_truthy((() => {
      const vk = xaSbGetVal(symbolToString(tst), head(env));
      return (al_equal(vk, "list") ? true : xaAirLCwOptP(vk));
    })()))) {
    const vk = xaSbGetVal(symbolToString(tst), head(env));
    if (al_equal(vk, "list")) {
      return cons(xaAirLCwNarrow(tst, "pair", env), xaAirLCwNarrow(tst, "nil", env));
    } else {
      return cons(xaAirLCwNarrow(tst, tail(vk), env), xaAirLCwNarrow(tst, "nil", env));
    }
  } else if ((pairp(tst) &&
    pairp(tail(tst)) &&
    (tail(tail(tst)) === null) &&
    symbolp(nth(1n, tst)) &&
    (!(nth(1n, tst) === null)) &&
    (!(al_eq(nth(1n, tst), true))))) {
    const bn = xaAirLCwBiHead(head(tst), env, ctx);
    const k = ((bn === null) ? null : xaAirLPredKind(bn));
    if ((k === null)) {
      return cons(env, env);
    } else {
      return cons(xaAirLCwNarrow(nth(1n, tst), k, env), env);
    }
  } else {
    return cons(env, env);
  }
}

/** Then-scope of an `and` of tests: each atomic conjunct narrows the scope seen by the rest. */
export function xaAirLCwRefineAnd(conj: unknown, env: unknown, ctx: unknown): unknown {
  if ((!pairp(conj))) {
    return env;
  } else {
    return xaAirLCwRefineAnd(tail(conj), head(xaAirLCwRefineAtom(head(conj), env, ctx)), ctx);
  }
}

/** Branch scopes of a test: an atomic test, its builtin `null`/`not` negation (scopes swapped), or an `and` form. */
export function xaAirLCwRefine(tst: unknown, env: unknown, ctx: unknown): unknown {
  const bn = ((pairp(tst) && al_truthy(xaAirProperListP(tst))) ? xaAirLCwBiHead(head(tst), env, ctx) : null);
  if (((al_equal(bn, "null") || al_equal(bn, "not")) &&
    pairp(tail(tst)) &&
    (tail(tail(tst)) === null))) {
    const r = xaAirLCwRefineAtom(nth(1n, tst), env, ctx);
    return cons(tail(r), head(r));
  } else if (al_equal(bn, "and")) {
    return cons(xaAirLCwRefineAnd(tail(tst), env, ctx), env);
  } else {
    return xaAirLCwRefineAtom(tst, env, ctx);
  }
}

/** Pair each `and` operand with its scope (narrowed by the atomic tests before it), in reverse order. */
export function xaAirLCwAndScopes(args: unknown, env: unknown, ctx: unknown, acc: unknown): unknown {
  if ((!pairp(args))) {
    return acc;
  } else {
    return xaAirLCwAndScopes(tail(args), head(xaAirLCwRefineAtom(head(args), env, ctx)), ctx, cons(cons(head(args), env), acc));
  }
}

/** Prepend frames for reversed `(expr . scope)` pairs, popping every value but the last. */
export function xaAirLCwPushScopedRev(rpairs: unknown, ks: unknown, lastP: unknown): unknown {
  if ((rpairs === null)) {
    return ks;
  } else {
    return xaAirLCwPushScopedRev(tail(rpairs), (
      al_truthy(lastP)
        ? cons([sym("ev"), head(head(rpairs)), tail(head(rpairs))], ks)
        : cons([sym("ev"), head(head(rpairs)), tail(head(rpairs))], cons([sym("pop")], ks))
    ), null);
  }
}

/** Prepend frames for reversed `or` operands, projecting each non-final result to its non-nil slot-0 kind. */
export function xaAirLCwPushOrRev(rargs: unknown, env: unknown, ks: unknown, lastP: unknown): unknown {
  if ((rargs === null)) {
    return ks;
  } else {
    return xaAirLCwPushOrRev(tail(rargs), env, cons([sym("ev"), head(rargs), env], (al_truthy(lastP) ? ks : cons([sym("one-nonnil")], ks))), null);
  }
}

/** True when some `cond` clause always matches (an unshadowed `t`/`else`/`otherwise` test, or a literal test with a body). */
export function xaAirLCwCondHasDef(cls: unknown, env: unknown, fnSigs: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else if ((pairp(head(cls)) &&
    al_truthy((() => {
      const tst = head(head(cls));
      return al_or(
        xaAirLIsCondDefaultP(tst, head(env), fnSigs),
        () => (pairp(tail(head(cls))) && (numberp(tst) || stringp(tst)))
      );
    })()))) {
    return true;
  } else {
    return xaAirLCwCondHasDef(tail(cls), env, fnSigs);
  }
}

/**
 * Prepend the frames of reversed `cond` clauses: a default yields its body (or `t`), a 1-element clause its test value,
 * any other clause its body (in the test's then-scope) after the popped test. Malformed clauses yield `'none`.
 */
export function xaAirLCwPushCondRev(rcls: unknown, env: unknown, ctx: unknown, ks: unknown): unknown {
  if ((rcls === null)) {
    return ks;
  } else {
    const cl = head(rcls);
    const fnSigs = al_vec_ref(ctx, 1n);
    return xaAirLCwPushCondRev(tail(rcls), env, ctx, (
      (!(pairp(cl) && al_truthy(xaAirProperListP(cl))))
        ? cons([sym("push"), sym("none")], ks)
        : (() => {
          const tst = head(cl);
          const body = tail(cl);
          const dflt = al_or(
            xaAirLIsCondDefaultP(tst, head(env), fnSigs),
            () => (al_bool((!(body === null))) && (numberp(tst) || stringp(tst)))
          );
          if ((al_truthy(dflt) && (body === null))) {
            return cons([sym("push"), "symbol"], ks);
          } else if (al_truthy(dflt)) {
            return xaAirLCwPushSeq(body, env, ks);
          } else if ((body === null)) {
            return cons([sym("ev"), tst, env], cons([sym("one")], ks));
          } else {
            return cons(
              [sym("ev"), tst, env],
              cons([sym("pop")], xaAirLCwPushSeq(body, head(xaAirLCwRefine(tst, env, ctx)), ks))
            );
          }
        })()
    ));
  }
}

/** Prepend the frames of reversed `case` clauses (keys are literal data; empty bodies yield `nil`). */
export function xaAirLCwPushCaseRev(rcls: unknown, env: unknown, ks: unknown): unknown {
  if ((rcls === null)) {
    return ks;
  } else {
    const cl = head(rcls);
    return xaAirLCwPushCaseRev(tail(rcls), env, (
      (!(pairp(cl) && al_truthy(xaAirProperListP(cl))))
        ? cons([sym("push"), sym("none")], ks)
        : xaAirLCwPushSeq(tail(cl), env, ks)
    ));
  }
}

/** True when some `case` clause is a `t`/`else` default. */
export function xaAirLCwCaseHasDef(cls: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else if ((pairp(head(cls)) && al_truthy(xaAirLIsCaseDefaultP(head(head(cls)))))) {
    return true;
  } else {
    return xaAirLCwCaseHasDef(tail(cls));
  }
}

/** Collect `(name rhs)` pairs of a `let` binding list via `xa-air-l-let-bind-name`, or `'bad` for a malformed binding. */
export function xaAirLCwLetPairs(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else if ((!pairp(bs))) {
    return sym("bad");
  } else {
    const b0 = xaAirLLetBindName(head(bs));
    if ((b0 === null)) {
      return sym("bad");
    } else {
      return xaAirLCwLetPairs(tail(bs), cons(b0, acc));
    }
  }
}

/** Project the names (`which` = 0) or right-hand sides (`which` = 1) of `(name rhs)` binding pairs. */
export function xaAirLCwPairCol(ps: unknown, which: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaAirLCwPairCol(tail(ps), which, cons(nth(which, head(ps)), acc));
  }
}

/** Evaluate the next `let*` binding's right-hand side (bound by a `lets` frame), or queue the body once all are bound. */
export function xaAirLCwLetsStep(bs: unknown, body: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  if ((bs === null)) {
    return xaAirLCwRun(xaAirLCwPushSeq(body, env, ks), vs, ctx);
  } else {
    const b0 = (pairp(bs) ? xaAirLLetBindName(head(bs)) : null);
    if ((b0 === null)) {
      return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
    } else {
      return xaAirLCwEv(nth(1n, b0), env, cons([sym("lets"), head(b0), tail(bs), body, env], ks), vs, ctx);
    }
  }
}

/**
 * Queue the next `->>` step as a call whose last argument is the threaded value already on the kind stack, resolving
 * the step head like `xa-air-l-eval-thread-step`.
 */
export function xaAirLCwThread(steps: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  if ((steps === null)) {
    return xaAirLCwRun(ks, vs, ctx);
  } else {
    const step = head(steps);
    if ((pairp(step) && (!al_truthy(xaAirProperListP(step))))) {
      return xaAirLCwRun(ks, cons(sym("none"), xaAirLCwDrop(vs, 1n)), ctx);
    } else {
      const hd = (pairp(step) ? head(step) : step);
      const eargs = (pairp(step) ? tail(step) : null);
      const argc = al_wrap((xaListLen(eargs) + 1n));
      const k1 = cons([sym("thread"), tail(steps), env], ks);
      if (((hd === null) || (!symbolp(hd)))) {
        return xaAirLCwRun(xaAirLCwPushArgs(cons(hd, eargs), env, cons([sym("popn"), al_wrap((argc + 1n)), sym("none")], k1)), vs, ctx);
      } else {
        const hn = symbolToString(hd);
        if (al_truthy(xaBiAliasP(hn))) {
          return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, cons([sym("bit"), xaBiName(hn), argc], k1)), vs, ctx);
        } else if (al_truthy(xaSbHasP(hn, head(env)))) {
          return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, cons([sym("popn"), argc, sym("none")], k1)), vs, ctx);
        } else if (al_truthy(xaSbHasP(hn, al_vec_ref(ctx, 1n)))) {
          if ((argc === nth(0n, xaSbGetVal(hn, al_vec_ref(ctx, 1n))))) {
            return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, cons([sym("callt"), hn, argc], k1)), vs, ctx);
          } else {
            return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, cons([sym("popn"), argc, sym("none")], k1)), vs, xaAirLCwEscape(hn, ctx));
          }
        } else {
          return xaAirLCwRun(xaAirLCwPushArgs(eargs, env, cons([sym("bit"), hn, argc], k1)), vs, ctx);
        }
      }
    }
  }
}

/**
 * Queue a call whose head symbol resolves like `xa-air-l-plan-call-opts`: `__xa_b_` alias, lexical closure, user
 * function (a direct call site, or an escape on an arity mismatch), then builtin.
 */
export function xaAirLCwEvCall(hn: unknown, args: unknown, argc: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  if (((al_equal(hn, "vec") || al_equal(hn, "__xa_b_vec")) &&
    (!(al_truthy(xaSbHasP(hn, head(env))))) &&
    (al_truthy(xaBiAliasP(hn)) || (!(al_truthy(xaSbHasP(hn, al_vec_ref(ctx, 1n)))))) &&
    (!(xaAirLCwVecLitKind(args, argc) === null)))) {
    return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, xaAirLCwVecLitKind(args, argc)], ks)), vs, ctx);
  } else if (al_truthy(xaBiAliasP(hn))) {
    return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("bi"), xaBiName(hn), argc], ks)), vs, ctx);
  } else if (al_truthy(xaSbHasP(hn, head(env)))) {
    return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx);
  } else {
    const sig = xaSbGetVal(hn, al_vec_ref(ctx, 1n));
    if ((sig === null)) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("bi"), hn, argc], ks)), vs, ctx);
    } else if ((argc === nth(0n, sig))) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("call"), hn, argc, sig], ks)), vs, ctx);
    } else {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, xaAirLCwEscape(hn, ctx));
    }
  }
}

/** True when leading byte `c0` can begin a special form dispatched by `xa-air-l-cw-ev-list`. */
export function xaAirLCwSpecialC0P(c0: unknown): unknown {
  return (
    al_bool((c0 === 45n)) ||
    (
      al_bool((c0 >= 95n)) &&
      (al_bool((c0 <= 119n)) && al_bool((((26174589n >> (al_wrap((c0 - 95n)) & 63n)) & 1n) === 1n)))
    )
  );
}

/** Element count of a proper list, or -1 for an improper one (xa-air-proper-list-p and xa-list-len in one pass). */
export function xaAirLCwPlen(xs: unknown, n: bigint): bigint {
  if ((xs === null)) {
    return n;
  } else if (pairp(xs)) {
    return xaAirLCwPlen(tail(xs), al_wrap((n + 1n)));
  } else {
    return -1n;
  }
}

/**
 * Dispatch a list form, mirroring the special forms of `xa-air-l-eval-call` (anything malformed yields `'none`, since
 * lowering rejects it anyway). `e` is a pair, so it is a proper list exactly when its argument list is.
 */
export function xaAirLCwEvList(e: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  return xaAirLCwEvForm(e, xaAirLCwPlen(tail(e), 0n), env, ks, vs, ctx);
}

/** xa-air-l-cw-ev-list for a form with argument count `argc` (-1 for an improper list). */
export function xaAirLCwEvForm(e: unknown, argc: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  if ((argc < 0n)) {
    return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
  } else {
    const hd = head(e);
    const args = tail(e);
    const hn = (symbolp(hd) ? symbolToString(hd) : "");
    const c0 = ((al_len(hn) > 0n) ? al_at(hn, 0n) : 0n);
    if ((!symbolp(hd))) {
      return xaAirLCwRun(xaAirLCwPushArgs(e, env, cons([sym("popn"), al_wrap((argc + 1n)), sym("none")], ks)), vs, ctx);
    } else if ((!al_truthy(xaAirLCwSpecialC0P(c0)))) {
      return xaAirLCwEvCall(hn, args, argc, env, ks, vs, ctx);
    } else if (al_equal(hn, "quote")) {
      return xaAirLCwRun(ks, cons(((argc === 1n) ? xaAirLCwDatumKind(head(args)) : sym("none")), vs), ctx);
    } else if (((c0 === 95n) && al_equal(hn, "__xa_vec_lit"))) {
      const k = (
        ((argc >= 1n) &&
          numberp(head(args)) &&
          (!f64p(head(args))) &&
          al_truthy(xaAirLFixnumFits(head(args))))
          ? [sym("r"), head(args), head(args), argc]
          : [sym("s"), sym("tup"), argc]
      );
      return xaAirLCwRun(ks, cons(k, vs), ctx);
    } else if (((c0 === 95n) && al_equal(hn, "__xa_uniq"))) {
      if ((argc >= 2n)) {
        return xaAirLCwEv(nth(1n, args), env, ks, vs, ctx);
      } else {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      }
    } else if (al_equal(hn, "lambda")) {
      if (((argc < 2n) || (!al_truthy(xaAirProperListP(head(args)))))) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        const lsq = xaAirLScanSetqNames(tail(args));
        const lvm = ((lsq === null) ? head(env) : xaAirLCwForget(mapKeys(lsq), head(env)));
        const br = xaAirLCwBindUnknown(head(args), cons(lvm, lsq), ctx);
        return xaAirLCwRun(xaAirLCwPushSeq(tail(args), head(br), cons([sym("popn"), 1n, "closure"], ks)), vs, tail(br));
      }
    } else if (((c0 === 95n) && al_equal(hn, "__xa_while"))) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx);
    } else if (al_equal(hn, "values")) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("values"), argc], ks)), vs, ctx);
    } else if (((c0 === 95n) && al_equal(hn, "__xa_setq"))) {
      if ((argc === 2n)) {
        return xaAirLCwEv(nth(1n, args), env, cons([sym("popn"), 1n, sym("none")], ks), vs, ctx);
      } else {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      }
    } else if (((c0 === 95n) && (al_equal(hn, "__xa_raw_f64_struct") || al_equal(hn, "__xa_raw_i64_struct")))) {
      if ((argc < 1n)) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        return xaAirLCwRun(xaAirLCwPushArgs(tail(args), env, cons(
          [
            sym("popn"),
            al_wrap((argc - 1n)),
            xaAirLCwRawCtorKind(al_equal(hn, "__xa_raw_f64_struct"), args, argc)
          ],
          ks
        )), vs, ctx);
      }
    } else if (((c0 === 95n) && al_equal(hn, "__xa_raw_f64_ref"))) {
      if ((argc === 2n)) {
        return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("rawref"), nth(1n, args)], ks)), vs, ctx);
      } else {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      }
    } else if (((c0 === 95n) &&
      (al_equal(hn, "__xa_raw_i64_ref") ||
        al_equal(hn, "__xa_plain_vec_p") ||
        al_equal(hn, "__xa_raw_f64_struct_p") ||
        al_equal(hn, "__xa_raw_i64_struct_p") ||
        al_equal(hn, "__xa_lam_ret")))) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, sym("none")], ks)), vs, ctx);
    } else if (al_equal(hn, "->>")) {
      if ((argc < 1n)) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        return xaAirLCwEv(head(args), env, cons([sym("thread"), tail(args), env], ks), vs, ctx);
      }
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
      return xaAirLCwRun(xaAirLCwPushSeq(args, env, ks), vs, ctx);
    } else if (al_equal(hn, "let")) {
      const ps = (
        (pairp(args) && al_truthy(xaAirProperListP(head(args))))
          ? xaAirLCwLetPairs(head(args), null)
          : sym("bad")
      );
      if (al_eq(ps, sym("bad"))) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        return xaAirLCwRun(xaAirLCwPushArgs(xaAirLCwPairCol(ps, 1n, null), env, cons([sym("letb"), xaAirLCwPairCol(ps, 0n, null), tail(args), env], ks)), vs, ctx);
      }
    } else if (al_equal(hn, "let*")) {
      if ((pairp(args) && al_truthy(xaAirProperListP(head(args))))) {
        return xaAirLCwLetsStep(head(args), tail(args), env, ks, vs, ctx);
      } else {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      }
    } else if (al_equal(hn, "if")) {
      if (((argc < 2n) || (argc > 3n))) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        const rf = xaAirLCwRefine(nth(0n, args), env, ctx);
        return xaAirLCwEv(nth(0n, args), env, cons(
          [sym("pop")],
          cons(
            [sym("ev"), nth(1n, args), head(rf)],
            cons(
              ((argc === 3n) ? [sym("ev"), nth(2n, args), tail(rf)] : [sym("push"), "nil"]),
              cons([sym("join"), 2n], ks)
            )
          )
        ), vs, ctx);
      }
    } else if (al_equal(hn, "cond")) {
      const hasdef = xaAirLCwCondHasDef(args, env, al_vec_ref(ctx, 1n));
      const tail_2 = (
        al_truthy(hasdef)
          ? cons([sym("join"), argc], ks)
          : cons([sym("push"), "nil"], cons([sym("join"), al_wrap((argc + 1n))], ks))
      );
      return xaAirLCwRun(xaAirLCwPushCondRev(reverse(args), env, ctx, tail_2), vs, ctx);
    } else if (al_equal(hn, "case")) {
      if ((argc < 1n)) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        const cls = tail(args);
        const ncl = xaListLen(cls);
        const tail_2 = (
          al_truthy(xaAirLCwCaseHasDef(cls))
            ? cons([sym("join"), ncl], ks)
            : cons([sym("push"), "nil"], cons([sym("join"), al_wrap((ncl + 1n))], ks))
        );
        return xaAirLCwEv(head(args), env, cons([sym("pop")], xaAirLCwPushCaseRev(reverse(cls), env, tail_2)), vs, ctx);
      }
    } else if (al_equal(hn, "and")) {
      if ((args === null)) {
        return xaAirLCwRun(ks, cons("symbol", vs), ctx);
      } else if ((tail(args) === null)) {
        return xaAirLCwEv(head(args), env, ks, vs, ctx);
      } else {
        return xaAirLCwRun(xaAirLCwPushScopedRev(xaAirLCwAndScopes(args, env, ctx, null), cons([sym("push"), "nil"], cons([sym("join"), 2n], ks)), true), vs, ctx);
      }
    } else if (al_equal(hn, "or")) {
      if ((args === null)) {
        return xaAirLCwRun(ks, cons("nil", vs), ctx);
      } else {
        return xaAirLCwRun(xaAirLCwPushOrRev(reverse(args), env, cons([sym("join"), argc], ks), true), vs, ctx);
      }
    } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
      if (((argc < 2n) || (!al_truthy(xaAirProperListP(head(args)))))) {
        return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
      } else {
        return xaAirLCwEv(nth(1n, args), env, cons([sym("mvbind"), head(args), tail(tail(args)), env], ks), vs, ctx);
      }
    } else if (al_equal(hn, "catch-return")) {
      return xaAirLCwRun(xaAirLCwPushSeq(args, env, cons([sym("popn"), 1n, sym("none")], ks)), vs, ctx);
    } else if (al_equal(hn, "return-val")) {
      return xaAirLCwRun(xaAirLCwPushArgs(args, env, cons([sym("popn"), argc, sym("bot")], ks)), vs, ctx);
    } else if ((al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "defun-local") ||
      al_equal(hn, "export"))) {
      return xaAirLCwRun(ks, cons(sym("none"), vs), ctx);
    } else {
      return xaAirLCwEvCall(hn, args, argc, env, ks, vs, ctx);
    }
  }
}

/** Evaluate one AST expression of the closed-world walk: push its kind, or the frames computing it, and resume. */
export function xaAirLCwEv(e: unknown, env: unknown, ks: unknown, vs: unknown, ctx: unknown): unknown {
  if ((e === null)) {
    return xaAirLCwRun(ks, cons("nil", vs), ctx);
  } else if (symbolp(e)) {
    const nm = symbolToString(e);
    const vk = (al_truthy(xaBiAliasP(nm)) ? null : xaSbGetVal(nm, head(env)));
    if ((!(vk === null))) {
      return xaAirLCwRun(ks, cons(vk, vs), ctx);
    } else {
      const r = xaAirLCwSymKind(e, env, ctx);
      return xaAirLCwRun(ks, cons(head(r), vs), tail(r));
    }
  } else if (pairp(e)) {
    return xaAirLCwEvList(e, env, ks, vs, ctx);
  } else {
    return xaAirLCwRun(ks, cons(xaAirLCwDatumKind(e), vs), ctx);
  }
}

/** Elementwise AND of a candidate's guard proofs with whether each argument kind satisfies its parameter's guard. */
export function xaAirLCwAndProofs(pg: unknown, kinds: unknown, old: unknown, acc: unknown): unknown {
  if ((pg === null)) {
    return reverse(acc);
  } else {
    const ok = (
      pairp(old)
        ? (
          al_truthy(head(old))
            ? (
              (head(pg) === null)
                ? true
                : xaAirLCwSatP((pairp(kinds) ? xaAirLCwK1(head(kinds)) : sym("none")), head(pg))
            )
            : null
        )
        : null
    );
    return xaAirLCwAndProofs(tail(pg), (pairp(kinds) ? tail(kinds) : null), (pairp(old) ? tail(old) : null), cons((al_truthy(ok) ? true : null), acc));
  }
}

/** Record one direct call of `nm` with argument kinds `kinds` (in order) against its guard proofs. */
export function xaAirLCwRecord(nm: unknown, kinds: unknown, ctx: unknown): unknown {
  const pg = xaSbGetVal(nm, al_vec_ref(ctx, 0n));
  if ((pg === null)) {
    return ctx;
  } else if (al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 3n)))) {
    if ((al_vec_ref(ctx, 7n) === null)) {
      return ctx;
    } else {
      return xaAirLCwCtxSetLogged(ctx, 2n, al_vec_ref(ctx, 2n), cons(sym("rec"), cons(nm, kinds)));
    }
  } else {
    return xaAirLCwCtxSetLogged(ctx, 2n, xaSbPut(
      nm,
      xaAirLCwAndProofs(pg, kinds, xaSbGetVal(nm, al_vec_ref(ctx, 2n)), null),
      al_vec_ref(ctx, 2n)
    ), cons(sym("rec"), cons(nm, kinds)));
  }
}

/** Single-value views of a kind list (builtin arguments). */
export function xaAirLCwK1All(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    return xaAirLCwK1All(tail(ks), cons(xaAirLCwK1(head(ks)), acc));
  }
}

/**
 * True for the builtins whose xa-air-l-cw-bi-kind result reads their argument kinds (`vec-set`, `put`, `at`) or count
 * (`list`, `vec`); every other builtin's result kind depends on its name alone.
 */
export function xaAirLCwBiDepP(bn: unknown): unknown {
  return (
    al_equal(bn, "put") ||
    (
      al_equal(bn, "at") ||
      (al_equal(bn, "list") || (al_equal(bn, "vec") || al_equal(bn, "vec-set")))
    )
  );
}

/**
 * Result kind of a builtin outside xa-air-l-cw-bi-dep-p through the context's per-module memo (result kinds are never
 * nil, so a nil read is a miss). Returns `(kind . ctx)`.
 */
export function xaAirLCwBiMemo(bn: unknown, ctx: unknown): unknown {
  const hit = xaSbGetVal(bn, al_vec_ref(ctx, 8n));
  if ((!(hit === null))) {
    return cons(hit, ctx);
  } else {
    const k = xaAirLCwBiKind(bn, 0n, null);
    return cons(k, xaAirLCwCtxSet(ctx, 8n, xaSbPut(bn, k, al_vec_ref(ctx, 8n))));
  }
}

/**
 * Frame interpreter of the closed-world walk over the continuation stack `ks` and kind stack `vs`, returning the final
 * `(vs . ctx)`; `ctx` is the closed-world context of xa-air-l-cw-ctx-set.
 */
export function xaAirLCwRun(ks: unknown, vs: unknown, ctx: unknown): unknown {
  if ((ks === null)) {
    return cons(vs, ctx);
  } else {
    const fr = head(ks);
    const rem = tail(ks);
    const tag = head(fr);
    if (al_eq(tag, sym("ev"))) {
      const d = tail(fr);
      return xaAirLCwEv(head(d), head(tail(d)), rem, vs, ctx);
    } else if (al_eq(tag, sym("evs"))) {
      const d = tail(fr);
      const xs = head(d);
      const env = tail(d);
      return xaAirLCwEv(head(xs), env, (pairp(tail(xs)) ? cons(cons(sym("evs"), cons(tail(xs), env)), rem) : rem), vs, ctx);
    } else if (al_eq(tag, sym("pop"))) {
      return xaAirLCwRun(rem, tail(vs), ctx);
    } else if (al_eq(tag, sym("push"))) {
      return xaAirLCwRun(rem, cons(head(tail(fr)), vs), ctx);
    } else if (al_eq(tag, sym("one"))) {
      return xaAirLCwRun(rem, cons(xaAirLCwK1(head(vs)), tail(vs)), ctx);
    } else if (al_eq(tag, sym("one-nonnil"))) {
      return xaAirLCwRun(rem, cons(xaAirLCwNonnil(head(vs)), tail(vs)), ctx);
    } else if (al_eq(tag, sym("popn"))) {
      const d = tail(fr);
      return xaAirLCwRun(rem, cons(head(tail(d)), xaAirLCwDrop(vs, head(d))), ctx);
    } else if (al_eq(tag, sym("join"))) {
      const pr = xaAirLCwPopJoin(vs, head(tail(fr)), sym("bot"));
      return xaAirLCwRun(rem, cons(head(pr), tail(pr)), ctx);
    } else if (al_eq(tag, sym("bi"))) {
      const d = tail(fr);
      const bn = head(d);
      const n = head(tail(d));
      if (al_truthy(xaAirLCwBiDepP(bn))) {
        const pr = xaAirLCwTake(vs, n, null);
        return xaAirLCwRun(rem, cons(xaAirLCwBiKind(bn, n, xaAirLCwK1All(head(pr), null)), tail(pr)), ctx);
      } else {
        const mk = xaAirLCwBiMemo(bn, ctx);
        return xaAirLCwRun(rem, cons(head(mk), xaAirLCwDrop(vs, n)), tail(mk));
      }
    } else if (al_eq(tag, sym("bit"))) {
      if (al_truthy(xaAirLCwBiDepP(nth(1n, fr)))) {
        const pr = xaAirLCwTake(vs, al_wrap((nth(2n, fr) - 1n)), null);
        const prev = (pairp(tail(pr)) ? head(tail(pr)) : sym("none"));
        return xaAirLCwRun(rem, cons(
          xaAirLCwBiKind(nth(1n, fr), nth(2n, fr), xaAirLCwK1All(xaAppendFast(head(pr), [prev]), null)),
          xaAirLCwDrop(tail(pr), 1n)
        ), ctx);
      } else {
        const mk = xaAirLCwBiMemo(nth(1n, fr), ctx);
        return xaAirLCwRun(rem, cons(head(mk), xaAirLCwDrop(vs, nth(2n, fr))), tail(mk));
      }
    } else if (al_eq(tag, sym("call"))) {
      const d = tail(fr);
      const nm = head(d);
      const pr = xaAirLCwTake(vs, head(tail(d)), null);
      const rk = xaSbGetVal(nm, al_vec_ref(ctx, 4n));
      return xaAirLCwRun(rem, cons(xaAirLCwRetKindRk(head(tail(tail(d))), rk), tail(pr)), xaAirLCwNoteCallRk(nm, al_bool((!(rk === null))), xaAirLCwRecord(nm, head(pr), ctx)));
    } else if (al_eq(tag, sym("callt"))) {
      const pr = xaAirLCwTake(vs, al_wrap((nth(2n, fr) - 1n)), null);
      const prev = (pairp(tail(pr)) ? head(tail(pr)) : sym("none"));
      return xaAirLCwRun(rem, cons(xaAirLCwRetKind(nth(1n, fr), ctx), xaAirLCwDrop(tail(pr), 1n)), xaAirLCwNoteCall(nth(1n, fr), xaAirLCwRecord(nth(1n, fr), xaAppendFast(head(pr), [prev]), ctx)));
    } else if (al_eq(tag, sym("values"))) {
      const pr = xaAirLCwTake(vs, nth(1n, fr), null);
      return xaAirLCwRun(rem, cons(cons(sym("mv"), xaAirLCwK1All(head(pr), null)), tail(pr)), ctx);
    } else if (al_eq(tag, sym("rawref"))) {
      const obj = xaAirLCwK1(nth(1n, vs));
      const idx = nth(1n, fr);
      return xaAirLCwRun(rem, cons(
        (al_eq(obj, sym("bot")) ? sym("bot") : ((!(numberp(idx) && (!f64p(idx)) && al_truthy(xaAirLFixnumFits(idx)) && (idx >= 1n))) ? sym("none") : ((al_equal(obj, "raw-f64-struct") ||
          (al_truthy(xaAirLCwStP(obj)) && al_equal(xaAirLCwStBase(obj), "raw-f64-struct"))) ? "f64" : sym("none")))),
        xaAirLCwDrop(vs, 2n)
      ), ctx);
    } else if (al_eq(tag, sym("letb"))) {
      const names = nth(1n, fr);
      const pr = xaAirLCwTake(vs, xaListLen(names), null);
      const br = xaAirLCwBindAll(names, head(pr), nth(3n, fr), ctx);
      return xaAirLCwRun(xaAirLCwPushSeq(nth(2n, fr), head(br), rem), tail(pr), tail(br));
    } else if (al_eq(tag, sym("lets"))) {
      const br = xaAirLCwBind(nth(1n, fr), head(vs), nth(4n, fr), ctx);
      return xaAirLCwLetsStep(nth(2n, fr), nth(3n, fr), head(br), rem, tail(vs), tail(br));
    } else if (al_eq(tag, sym("mvbind"))) {
      const br = xaAirLCwBindMv(nth(1n, fr), head(vs), nth(3n, fr), ctx);
      return xaAirLCwRun(xaAirLCwPushSeq(nth(2n, fr), head(br), rem), tail(vs), tail(br));
    } else if (al_eq(tag, sym("thread"))) {
      return xaAirLCwThread(nth(1n, fr), nth(2n, fr), rem, vs, ctx);
    } else {
      return xaAirLCwRun(rem, vs, ctx);
    }
  }
}

/** Map each parameter's source name to its runtime guard kind (unknown when unguarded or reassigned by `__xa_setq`). */
export function xaAirLCwParamEnv(rnames: unknown, pguards: unknown, sq: unknown, vm: unknown): unknown {
  if ((!pairp(rnames))) {
    return vm;
  } else {
    const nm = head(rnames);
    const g = (pairp(pguards) ? head(pguards) : null);
    const k = (((g === null) || ((!(sq === null)) && al_truthy(xaSbHasP(nm, sq)))) ? sym("none") : g);
    return xaAirLCwParamEnv(tail(rnames), (pairp(pguards) ? tail(pguards) : null), sq, xaSbPut(nm, k, vm));
  }
}

/** Mark candidates shadowed by a definition's parameter names as escaped. */
export function xaAirLCwMarkNames(rnames: unknown, ctx: unknown): unknown {
  if ((!pairp(rnames))) {
    return ctx;
  } else {
    return xaAirLCwMarkNames(tail(rnames), (stringp(head(rnames)) ? xaAirLCwEscape(head(rnames), ctx) : ctx));
  }
}

/**
 * Walk one definition body with its parameters' guard kinds in scope, returning `(body-kind . ctx)`. `sq` is the
 * body's `__xa_setq` name set (xa-air-l-scan-setq-names), computed once so repeated fixpoint walks reuse it.
 */
export function xaAirLCwWalkDefSq(d: unknown, sq: unknown, ctx: unknown): unknown {
  const body = nth(4n, d);
  const rnames = nth(9n, d);
  const env = cons(xaAirLCwParamEnv(rnames, xaAirLCwGuards(d), sq, new Map()), sq);
  const r = xaAirLCwRun(xaAirLCwPushSeq(body, env, null), null, xaAirLCwMarkNames(rnames, ctx));
  return cons((pairp(head(r)) ? head(head(r)) : sym("none")), tail(r));
}

/**
 * Record every definition's direct calls and escapes (the final pass, with converged return kinds); returns
 * `(ctx . body-kinds)` (a name defined twice gets the unknown kind). `sqs` lists each definition's setq name set.
 */
export function xaAirLCwScanDefs(defs: unknown, sqs: unknown, ctx: unknown, bks: unknown): unknown {
  if ((defs === null)) {
    return cons(ctx, bks);
  } else {
    const r = xaAirLCwWalkDefSq(head(defs), head(sqs), ctx);
    const nm = nth(0n, head(defs));
    return xaAirLCwScanDefs(tail(defs), tail(sqs), tail(r), ((!stringp(nm)) ? bks : (al_truthy(xaSbHasP(nm, bks)) ? xaSbPut(nm, sym("none"), bks) : xaSbPut(nm, head(r), bks))));
  }
}

/** The setq name set (xa-air-l-scan-setq-names) of every definition body, in definition order. */
export function xaAirLCwSetqSets(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    return xaAirLCwSetqSets(tail(defs), cons(xaAirLScanSetqNames(nth(4n, head(defs))), acc));
  }
}

/** Def records with optional field 12 (struct guard info, used only by this analysis) dropped. */
export function xaAirLCwStripDefs(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    return xaAirLCwStripDefs(tail(defs), cons(xaAirLCwFirstN(head(defs), 12n, null), acc));
  }
}

/**
 * Definitions whose call results are inferred from their bodies: neither the entry function nor return-guarded.
 * Maps each such name to `(def . setq-set)` (`sqs` lists the setq sets of `defs`).
 */
export function xaAirLCwInferDefs(defs: unknown, sqs: unknown, dm: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return cons(dm, reverse(acc));
  } else {
    const d = head(defs);
    if (((!(nth(5n, d) === null)) ||
      pairp(nth(7n, d)) ||
      (!(stringp(nth(0n, d)))) ||
      al_truthy(xaSbHasP(nth(0n, d), dm)))) {
      return xaAirLCwInferDefs(tail(defs), tail(sqs), dm, acc);
    } else {
      return xaAirLCwInferDefs(tail(defs), tail(sqs), xaSbPut(nth(0n, d), cons(d, head(sqs)), dm), cons(nth(0n, d), acc));
    }
  }
}

/** Seed every inferred definition's return kind to `'bot` (least fixpoint start). */
export function xaAirLCwBotKinds(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirLCwBotKinds(tail(names), xaSbPut(head(names), sym("bot"), acc));
  }
}

/**
 * Push the forms of a body sequence onto the tail-self worklist as `(form . tail-p)` items: the last proper element
 * with flag `tl`, every other element (an improper tail atom included) non-tail.
 */
export function xaAirLCwTselfSeq(forms: unknown, tl: unknown, stk: unknown): unknown {
  if ((forms === null)) {
    return stk;
  } else if ((!pairp(forms))) {
    return cons(cons(forms, null), stk);
  } else if ((tail(forms) === null)) {
    return cons(cons(head(forms), tl), stk);
  } else {
    return xaAirLCwTselfSeq(tail(forms), tl, cons(cons(head(forms), null), stk));
  }
}

/** Push every element of a (possibly improper) list onto the tail-self worklist as non-tail. */
export function xaAirLCwTselfAll(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if ((!pairp(xs))) {
    return cons(cons(xs, null), stk);
  } else {
    return xaAirLCwTselfAll(tail(xs), cons(cons(head(xs), null), stk));
  }
}

/** Push the clauses of a `cond` (test non-tail, body tail `tl`; a test-only or malformed clause wholly non-tail). */
export function xaAirLCwTselfCond(cls: unknown, tl: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return xaAirLCwTselfAll(cls, stk);
  } else {
    const cl = head(cls);
    return xaAirLCwTselfCond(tail(cls), tl, (
      (pairp(cl) && al_truthy(xaAirProperListP(cl)) && pairp(tail(cl)))
        ? cons(cons(head(cl), null), xaAirLCwTselfSeq(tail(cl), tl, stk))
        : cons(cons(cl, null), stk)
    ));
  }
}

/** Push the clauses of a `case` (literal keys skipped, body tail `tl`; a malformed clause wholly non-tail). */
export function xaAirLCwTselfCase(cls: unknown, tl: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return xaAirLCwTselfAll(cls, stk);
  } else {
    const cl = head(cls);
    return xaAirLCwTselfCase(tail(cls), tl, (
      (pairp(cl) && al_truthy(xaAirProperListP(cl)))
        ? xaAirLCwTselfSeq(tail(cl), tl, stk)
        : cons(cons(cl, null), stk)
    ));
  }
}

/**
 * Worklist of xa-air-l-cw-tail-self-p over `(form . tail-p)` items; nil at the first use of `self` that is not the head
 * of a tail-position call.
 */
export function xaAirLCwTselfLoop(stk: unknown, self: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const e = head(it);
    const tl = tail(it);
    const rem = tail(stk);
    if (al_eq(e, self)) {
      return null;
    } else if ((!pairp(e))) {
      return xaAirLCwTselfLoop(rem, self);
    } else if ((!al_truthy(xaAirProperListP(e)))) {
      return xaAirLCwTselfLoop(xaAirLCwTselfAll(e, rem), self);
    } else {
      const hd = head(e);
      const args = tail(e);
      const argc = xaListLen(tail(e));
      if (al_eq(hd, self)) {
        if (al_truthy(tl)) {
          return xaAirLCwTselfLoop(xaAirLCwTselfAll(args, rem), self);
        } else {
          return null;
        }
      } else if (al_eq(hd, sym("quote"))) {
        return xaAirLCwTselfLoop(rem, self);
      } else if ((al_eq(hd, sym("if")) && ((argc === 2n) || (argc === 3n)))) {
        return xaAirLCwTselfLoop(cons(cons(head(args), null), xaAirLCwTselfSeqAll(tail(args), tl, rem)), self);
      } else if (al_eq(hd, sym("cond"))) {
        return xaAirLCwTselfLoop(xaAirLCwTselfCond(args, tl, rem), self);
      } else if ((al_eq(hd, sym("case")) && (argc >= 1n))) {
        return xaAirLCwTselfLoop(cons(cons(head(args), null), xaAirLCwTselfCase(tail(args), tl, rem)), self);
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*"))) && (argc >= 1n))) {
        return xaAirLCwTselfLoop(xaAirLCwTselfBinds(head(args), xaAirLCwTselfSeq(tail(args), tl, rem)), self);
      } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && (argc >= 2n))) {
        return xaAirLCwTselfLoop(xaAirLCwTselfAll(head(args), cons(cons(nth(1n, args), null), xaAirLCwTselfSeq(tail(tail(args)), tl, rem))), self);
      } else if ((al_eq(hd, sym("progn")) ||
        al_eq(hd, sym("with-arena")) ||
        al_eq(hd, sym("and")) ||
        al_eq(hd, sym("or")))) {
        return xaAirLCwTselfLoop(xaAirLCwTselfSeq(args, tl, rem), self);
      } else {
        return xaAirLCwTselfLoop(xaAirLCwTselfAll(e, rem), self);
      }
    }
  }
}

/**
 * Push every element of each `let` binding (name, type and right-hand side alike) onto the tail-self worklist as
 * non-tail, so a binding is never mistaken for a form headed by its name.
 */
export function xaAirLCwTselfBinds(bs: unknown, stk: unknown): unknown {
  if ((!pairp(bs))) {
    if ((bs === null)) {
      return stk;
    } else {
      return cons(cons(bs, null), stk);
    }
  } else if (pairp(head(bs))) {
    return xaAirLCwTselfBinds(tail(bs), xaAirLCwTselfAll(head(bs), stk));
  } else {
    return xaAirLCwTselfBinds(tail(bs), cons(cons(head(bs), null), stk));
  }
}

/** Push every element of a list onto the tail-self worklist with flag `tl` (both `if` branches). */
export function xaAirLCwTselfSeqAll(xs: unknown, tl: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirLCwTselfSeqAll(tail(xs), tl, cons(cons(head(xs), tl), stk));
  } else {
    return stk;
  }
}

/**
 * True when every occurrence of definition `nm`'s name in its body heads a call in tail position. The walk then joins
 * the definition's own kind into the body kind and nowhere else (no argument, binding or test sees it), so when the
 * new kind `nk` is single-valued (every joined kind then is: an `mv` operand keeps a join `mv` unless `'none` absorbs
 * it) the semilattice laws give `F(nk) = F(old) = nk`: a re-walk caused only by that change logs the same body kind
 * and events and changes nothing, so xa-air-l-cw-fix skips it.
 */
export function xaAirLCwTailSelfP(nm: unknown, body: unknown): unknown {
  return xaAirLCwTselfLoop(xaAirLCwTselfSeq(body, true, null), stringToSymbol(nm));
}

/** Copy of a name list without `nm`. */
export function xaAirLCwDropName(names: unknown, nm: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else if (al_equal(head(names), nm)) {
    return xaAirLCwDropName(tail(names), nm, acc);
  } else {
    return xaAirLCwDropName(tail(names), nm, cons(head(names), acc));
  }
}

/** Queue each caller in a caller set that is not already queued; returns `(queue . queued-set)`. */
export function xaAirLCwEnqueue(names: unknown, q: unknown, qs: unknown): unknown {
  if ((names === null)) {
    return cons(q, qs);
  } else if (al_truthy(xaSbHasP(head(names), qs))) {
    return xaAirLCwEnqueue(tail(names), q, qs);
  } else {
    return xaAirLCwEnqueue(tail(names), cons(head(names), q), xaSbPut(head(names), true, qs));
  }
}

/**
 * Worklist least fixpoint of the inferred return kinds: re-walk a queued definition, join its body kind into its
 * return kind, and re-queue its callers when that grows. `fuel` bounds the walks; on exhaustion every inferred kind
 * becomes unknown (sound). Returns `(ctx . logs)`: `logs` maps each walked name to `(body-kind . events)` of its last
 * walk (escape and call events in walk order), or is nil when the fuel ran out.
 */
export function xaAirLCwFix(q: unknown, qs: unknown, dm: unknown, ctx: unknown, fuel: unknown, logs: unknown): unknown {
  if ((q === null)) {
    return cons(ctx, logs);
  } else if ((fuel <= 0n)) {
    return cons(
      xaAirLCwCtxSet(ctx, 4n, xaAirLCwNoneKinds(mapKeys(al_vec_ref(ctx, 4n)), al_vec_ref(ctx, 4n))),
      null
    );
  } else {
    const nm = head(q);
    const qs1 = mapDel(qs, nm);
    const de = xaSbGetVal(nm, dm);
    const r = xaAirLCwWalkDefSq(head(de), tail(de), xaAirLCwCtxSet(xaAirLCwCtxSet(ctx, 6n, nm), 7n, [sym("log")]));
    const ctx1 = xaAirLCwCtxSet(tail(r), 7n, null);
    const nlogs = xaSbPut(nm, cons(head(r), reverse(tail(al_vec_ref(tail(r), 7n)))), logs);
    const old = xaSbGetVal(nm, al_vec_ref(ctx1, 4n));
    const nk = xaAirLCwJoin(old, head(r));
    if (al_equal(nk, old)) {
      return xaAirLCwFix(tail(q), qs1, dm, ctx1, al_wrap((fuel - 1n)), nlogs);
    } else {
      const ctx2 = xaAirLCwCtxSet(ctx1, 4n, xaSbPut(nm, nk, al_vec_ref(ctx1, 4n)));
      const cs = xaSbGetVal(nm, al_vec_ref(ctx2, 5n));
      const ks = ((cs === null) ? null : mapKeys(cs));
      const eq1 = xaAirLCwEnqueue((
        (al_truthy(xaSbHasP(nm, cs)) &&
          (!al_truthy(xaAirLCwMvP(nk))) &&
          al_truthy(xaAirLCwTailSelfP(nm, nth(4n, head(de)))))
          ? xaAirLCwDropName(ks, nm, null)
          : ks
      ), tail(q), qs1);
      return xaAirLCwFix(head(eq1), tail(eq1), dm, ctx2, al_wrap((fuel - 1n)), nlogs);
    }
  }
}

/** Replays one walk's escape and call events (xa-air-l-cw-escape / xa-air-l-cw-record, in walk order) into `ctx`. */
export function xaAirLCwReplay(evs: unknown, ctx: unknown): unknown {
  if ((evs === null)) {
    return ctx;
  } else if (al_eq(head(head(evs)), sym("esc"))) {
    return xaAirLCwReplay(tail(evs), xaAirLCwEscape(tail(head(evs)), ctx));
  } else {
    return xaAirLCwReplay(tail(evs), xaAirLCwRecord(head(tail(head(evs))), tail(tail(head(evs))), ctx));
  }
}

/**
 * xa-air-l-cw-scan-defs reusing the fixpoint: when the worklist drains, the last walk of every inferred definition
 * already saw the final return kinds (any later change would have re-queued it), so its body kind and its escape and
 * call events equal those of a fresh walk, and replaying the events in definition order reproduces the scan. Other
 * definitions (entry, return-guarded, a repeated name) are walked as before.
 */
export function xaAirLCwScanLogged(defs: unknown, sqs: unknown, dm: unknown, logs: unknown, ctx: unknown, bks: unknown): unknown {
  if ((defs === null)) {
    return cons(ctx, bks);
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const lg = (stringp(nm) ? xaSbGetVal(nm, logs) : null);
    const de = ((lg === null) ? null : xaSbGetVal(nm, dm));
    const r = (
      (pairp(de) && al_eq(head(de), d))
        ? cons(head(lg), xaAirLCwReplay(tail(lg), ctx))
        : xaAirLCwWalkDefSq(d, head(sqs), ctx)
    );
    return xaAirLCwScanLogged(tail(defs), tail(sqs), dm, logs, tail(r), ((!stringp(nm)) ? bks : (al_truthy(xaSbHasP(nm, bks)) ? xaSbPut(nm, sym("none"), bks) : xaSbPut(nm, head(r), bks))));
  }
}

/** Map every inferred return kind to unknown. */
export function xaAirLCwNoneKinds(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirLCwNoneKinds(tail(names), xaSbPut(head(names), sym("none"), acc));
  }
}

/** Names the runtime or toolchain may invoke directly (stdlib hooks, `pvec` helpers, the CLI entry, `__xa_b_` aliases). */
export function xaAirLCwHookNameP(nm: string): boolean {
  return al_or(
    xaBiAliasP(nm),
    () => (
      (al_bool((al_len(nm) >= 7n)) && al_equal(al_sub(nm, 0n, 7n), "xa-std-")) ||
      (
        (al_bool((al_len(nm) >= 4n)) && al_equal(al_sub(nm, 0n, 4n), "pvec")) ||
        al_equal(nm, "xa-cli-main")
      )
    )
  );
}

/**
 * A definition's parameter guard kinds: scalar `h.check` kinds, plus struct kinds for parameters whose struct guard
 * wraps the body (def field 12, `(body3r use-params ptypes sdescs)`, present only for struct-guarded definitions).
 */
export function xaAirLCwGuards(d: unknown): unknown {
  const sg = ((xaListLen(d) > 12n) ? nth(12n, d) : null);
  if ((sg === null)) {
    return nth(6n, d);
  } else {
    return xaAirLCwGuardsLoop(nth(6n, d), nth(3n, sg), null);
  }
}

/** Zip scalar parameter guards with struct guard descriptors (a scalar guard wins; there is never both). */
export function xaAirLCwGuardsLoop(pg: unknown, sd: unknown, acc: unknown): unknown {
  if (((pg === null) && (sd === null))) {
    return reverse(acc);
  } else {
    const g = (pairp(pg) ? head(pg) : null);
    const d = (pairp(sd) ? head(sd) : null);
    const k = ((!(g === null)) ? g : ((d === null) ? null : (() => {
      const dk = xaAirLCwDescKind(d);
      if (al_eq(dk, sym("none"))) {
        return null;
      } else {
        return dk;
      }
    })()));
    return xaAirLCwGuardsLoop((pairp(pg) ? tail(pg) : null), (pairp(sd) ? tail(sd) : null), cons(k, acc));
  }
}

/**
 * Candidates: non-entry `def-` functions (never hook names, never named by an explicit `(export ...)`, which makes
 * them resolvable by `--call`) with at least one scalar or struct parameter guard, mapped to their guard kind lists.
 */
export function xaAirLCwCands(defs: unknown, locals: unknown, exports: unknown, tfn: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const localP = (stringp(nm) ? xaSbGetVal(nm, locals) : null);
    const keep = (
      al_truthy(localP)
        ? (
          al_bool((nth(5n, d) === null)) &&
          (
            al_bool((!(al_equal(nm, tfn)))) &&
            (
              al_bool((!al_truthy(xaAirLCwHookNameP(nm)))) &&
              (al_bool((!(al_truthy(xaSbHasP(nm, exports))))) && al_bool((!(al_truthy(xaSbHasP(nm, acc))))))
            )
          )
        )
        : null
    );
    const guards = (al_truthy(keep) ? xaAirLCwGuards(d) : null);
    return xaAirLCwCands(tail(defs), locals, exports, tfn, (
      (al_truthy(keep) && (al_truthy(xaAirLHasNonnilP(guards)) || pairp(nth(7n, d))))
        ? xaSbPut(nm, guards, acc)
        : acc
    ));
  }
}

/** Set of the explicitly exported function names (`(export ...)` entries, as strings). */
export function xaAirLCwExportSet(names: unknown, acc: unknown): unknown {
  if ((!pairp(names))) {
    return acc;
  } else if (stringp(head(names))) {
    return xaAirLCwExportSet(tail(names), xaSbPut(head(names), true, acc));
  } else if ((symbolp(head(names)) && (!(head(names) === null)))) {
    return xaAirLCwExportSet(tail(names), xaSbPut(symbolToString(head(names)), true, acc));
  } else {
    return xaAirLCwExportSet(tail(names), acc);
  }
}

/** Seed every candidate's guard proofs to all-true (one slot per parameter). */
export function xaAirLCwInitProofs(names: unknown, cands: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirLCwInitProofs(tail(names), cands, xaSbPut(head(names), xaAirLCwTrues(xaSbGetVal(head(names), cands), null), acc));
  }
}

/** One `t` per element of `xs`. */
export function xaAirLCwTrues(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirLCwTrues(tail(xs), cons(true, acc));
  }
}

/**
 * Imported fact for guard kind `g`: `fix`, `(kind K)` for a concrete AIR kind, or nil for the `int`/`list`/`number`
 * unions, whose values span several kinds (a fixnum-only `fix` fact on an `int` would let a BigInt be read as one).
 */
export function xaAirLCwKindFact(g: unknown): unknown {
  if (al_equal(g, "fix")) {
    return "fix";
  } else if (al_truthy(xaAirLGkIntP(g))) {
    return null;
  } else if ((!(xaAirKindInfo(g) === null))) {
    return ["kind", g];
  } else {
    return null;
  }
}

/**
 * Drop each proven guard of the guard kinds `cg` (a nil slot in the scalar guards `pg`; a struct/tuple/opt guard is
 * dropped by `xa-air-l-cw-rewrap-body`) and move its AIR kind onto the parameter spec as a fact (none for nullable `O`);
 * returns `(params . pguards)`.
 */
export function xaAirLCwRewriteParams(ps: unknown, cg: unknown, pg: unknown, proofs: unknown, pacc: unknown, gacc: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(pacc), reverse(gacc));
  } else {
    const p = head(ps);
    const g = (pairp(cg) ? head(cg) : null);
    const ok = ((!(g === null)) ? (pairp(proofs) ? head(proofs) : null) : null);
    const f = ((!al_truthy(ok)) ? null : (stringp(g) ? xaAirLCwKindFact(g) : (al_truthy(xaAirLCwOptP(g)) ? null : xaAirLCwKindFact(xaAirLCwStBase(g)))));
    return xaAirLCwRewriteParams(tail(ps), (pairp(cg) ? tail(cg) : null), (pairp(pg) ? tail(pg) : null), (pairp(proofs) ? tail(proofs) : null), cons(((f === null) ? p : [nth(0n, p), nth(1n, p), [f]]), pacc), cons(((al_truthy(ok) || (!pairp(pg))) ? null : head(pg)), gacc));
  }
}

/** Per-parameter flags: a struct/tuple/opt guard kind proven at every call site (its body-wrapping guard is dropped). */
export function xaAirLCwStDrops(cg: unknown, proofs: unknown, acc: unknown): unknown {
  if ((cg === null)) {
    return reverse(acc);
  } else {
    return xaAirLCwStDrops(tail(cg), (pairp(proofs) ? tail(proofs) : null), cons(
      (
        al_truthy(al_or(xaAirLCwStP(head(cg)), () => xaAirLCwOptP(head(cg))))
          ? (pairp(proofs) ? (al_truthy(head(proofs)) ? true : null) : null)
          : null
      ),
      acc
    ));
  }
}

/**
 * AIR refinement kind string for the inner type of a dropped `(O . inner)` parameter, or nil for unions
 * (the `int` union included: no single kind covers both a fixnum and a BigInt).
 */
export function xaAirLCwOptRefineKind(inner: unknown): unknown {
  if (al_equal(inner, "fix")) {
    return "fix";
  } else if (al_truthy(xaAirLGkIntP(inner))) {
    return null;
  } else if (stringp(inner)) {
    if ((!(xaAirKindInfo(inner) === null))) {
      return inner;
    } else {
      return null;
    }
  } else if (al_truthy(xaAirLCwStP(inner))) {
    return xaAirLCwStBase(inner);
  } else {
    return null;
  }
}

/** Build extra `kst` entries for CW-dropped plain-vec (`(pn 104 len)`) and optional (`(pn 'opt kind)`) parameters. */
export function xaAirLCwDroppedKst(rnames: unknown, cg: unknown, proofs: unknown, acc: unknown): unknown {
  if (((rnames === null) || (cg === null))) {
    return acc;
  } else {
    const pn = head(rnames);
    const g = head(cg);
    const ok = (stringp(pn) ? (pairp(proofs) ? head(proofs) : null) : null);
    const pl = (al_truthy(ok) ? xaAirLCwStPlainLen(g) : null);
    const oknd = ((al_truthy(ok) && al_truthy(xaAirLCwOptP(g))) ? xaAirLCwOptRefineKind(tail(g)) : null);
    const nacc = (numberp(pl) ? cons([pn, 104n, pl], acc) : ((!(oknd === null)) ? cons([pn, sym("opt"), oknd], acc) : acc));
    return xaAirLCwDroppedKst(tail(rnames), tail(cg), (pairp(proofs) ? tail(proofs) : null), nacc);
  }
}

/**
 * Rebuild a body from struct guard info `(body3r use-params ptypes sdescs)` exactly as `xa-air-l-cmod-build-def` does,
 * leaving out the struct guards of the dropped parameters.
 */
export function xaAirLCwRewrapBody(sgi: unknown, drops: unknown, cmod: unknown): unknown {
  const rp = xaAirLCmodRevParamTypes(nth(1n, sgi), xaVecnCwDropTypes(nth(2n, sgi), drops, null), null, null);
  return xaAirLStripContracts(xaAirLCmodWrapParamGuardsRev(head(rp), tail(rp), nth(0n, sgi), cmod));
}

/** True when single return guard list `rg` of a one-value definition is satisfied by its body kind `bk`. */
export function xaAirLCwRetProvenP(rg: unknown, rc: unknown, bk: unknown): unknown {
  return (
    pairp(rg)
      ? (
        (tail(rg) === null)
          ? (
            al_equal(rc, 1n)
              ? (
                (!(bk === null))
                  ? xaAirLCwSatP(bk, (stringp(head(rg)) ? head(rg) : xaAirLCwDescKind(head(rg))))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** First `n` elements of a list. */
export function xaAirLCwFirstN(xs: unknown, n: unknown, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xaAirLCwFirstN(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Append extra `kst` entries onto a 10..12-element def tail `(fbip-pn [kst])`. */
export function xaAirLCwAppendKst(tail_2: unknown, extra: unknown): unknown {
  if ((extra === null)) {
    return tail_2;
  } else if ((tail_2 === null)) {
    return [null, extra];
  } else if ((tail(tail_2) === null)) {
    return [head(tail_2), extra];
  } else {
    return [head(tail_2), xaAppendFast(nth(1n, tail_2), extra)];
  }
}

/**
 * Rewrite non-escaped `def-` candidates (eliding proven scalar/struct/tuple/opt parameter guards and adding dropped
 * plain-vec/opt `kst` hints) and elide proven single return guards on all non-entry definitions; drops field 12.
 */
export function xaAirLCwRewriteDefs(defs: unknown, ctx: unknown, bks: unknown, cmod: unknown, tfn: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const live = (
      al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 0n)))
        ? al_bool((!(al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 3n))))))
        : null
    );
    const pf = (al_truthy(live) ? xaSbGetVal(nm, al_vec_ref(ctx, 2n)) : null);
    const d12 = xaAirLCwFirstN(d, 12n, null);
    const rgElide = (
      (nth(5n, d) === null)
        ? (
          (!(al_equal(nm, tfn)))
            ? xaAirLCwRetProvenP(nth(7n, d), nth(2n, d), xaSbGetVal(nm, bks))
            : null
        )
        : null
    );
    const rg = (al_truthy(rgElide) ? null : nth(7n, d));
    const nd = (al_truthy(live) ? (() => {
      const cg = xaAirLCwGuards(d);
      const pr = xaAirLCwRewriteParams(nth(1n, d), cg, nth(6n, d), pf, null, null);
      const sgi = ((xaListLen(d) > 12n) ? nth(12n, d) : null);
      const drops = xaAirLCwStDrops(cg, pf, null);
      const body = (
        ((!(sgi === null)) && al_truthy(xaAirLHasNonnilP(drops)))
          ? xaAirLCwRewrapBody(sgi, drops, cmod)
          : nth(4n, d)
      );
      const ekst = xaAirLCwDroppedKst(nth(9n, d), cg, pf, null);
      return xaAppendFast(
        [
          nth(0n, d),
          head(pr),
          nth(2n, d),
          nth(3n, d),
          body,
          nth(5n, d),
          tail(pr),
          rg,
          nth(8n, d),
          nth(9n, d)
        ],
        xaAirLCwAppendKst(xaAirLDefTail(d12, 10n), ekst)
      );
    })() : (al_truthy(rgElide) ? xaAppendFast(
      [
        nth(0n, d),
        nth(1n, d),
        nth(2n, d),
        nth(3n, d),
        nth(4n, d),
        nth(5n, d),
        nth(6n, d),
        null,
        nth(8n, d),
        nth(9n, d)
      ],
      xaAirLDefTail(d12, 10n)
    ) : d12));
    return xaAirLCwRewriteDefs(tail(defs), ctx, bks, cmod, tfn, cons(nd, acc));
  }
}

/**
 * True when an AST body contains a form the raw-return lowering does not handle (`catch-return`, `return-val`,
 * `with-arena`, `__xa_setq`, `__xa_while`) anywhere (worklist walk).
 */
export function xaAirLRccBodyBadP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((!pairp(head(stk)))) {
    return xaAirLRccBodyBadP(tail(stk));
  } else {
    const e = head(stk);
    const hd = head(e);
    if ((symbolp(hd) &&
      al_truthy((() => {
        const hn = symbolToString(hd);
        return (
          al_equal(hn, "catch-return") ||
          (
            al_equal(hn, "return-val") ||
            (al_equal(hn, "with-arena") || (al_equal(hn, "__xa_setq") || al_equal(hn, "__xa_while")))
          )
        );
      })()))) {
      return true;
    } else {
      return xaAirLRccBodyBadP(xaAirLRccPushItems(e, tail(stk)));
    }
  }
}

/** Push the elements of a (possibly improper) list onto a worklist. */
export function xaAirLRccPushItems(e: unknown, stk: unknown): unknown {
  if (pairp(e)) {
    return xaAirLRccPushItems(tail(e), cons(head(e), stk));
  } else {
    return stk;
  }
}

/** Possibly-tail positions of an expression list body: push its last form. */
export function xaAirLRccPushLast(body: unknown, stk: unknown): unknown {
  if (pairp(body)) {
    return cons(head(reverse(body)), stk);
  } else {
    return stk;
  }
}

/** Push the last body form of each `cond`/`case` clause (clauses with a body only). */
export function xaAirLRccPushClauses(cls: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else if ((pairp(head(cls)) && pairp(tail(head(cls))))) {
    return xaAirLRccPushClauses(tail(cls), xaAirLRccPushLast(tail(head(cls)), stk));
  } else {
    return xaAirLRccPushClauses(tail(cls), stk);
  }
}

/**
 * Over-approximate the user functions an expression calls in tail position (`fn-sigs` names, shadowing ignored):
 * walks `if` branches, `cond`/`case` clause bodies, the last form of `let`/`let*`/`progn`/`bind`/`mv-let`/`and`/`or`/
 * `__xa_uniq`/`with-arena`/`catch-return` and the last `->>` step. Returns the name set.
 */
export function xaAirLRccTails(stk: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xaAirLRccTails(rem, fnSigs, acc);
    } else if ((!symbolp(head(e)))) {
      return xaAirLRccTails(rem, fnSigs, acc);
    } else {
      const hn = symbolToString(head(e));
      const args = tail(e);
      if (al_equal(hn, "if")) {
        return xaAirLRccTails((pairp(args) ? xaAirLRccPushItems(tail(args), rem) : rem), fnSigs, acc);
      } else if ((al_equal(hn, "cond") || al_equal(hn, "case"))) {
        return xaAirLRccTails(xaAirLRccPushClauses((al_equal(hn, "case") ? (pairp(args) ? tail(args) : null) : args), rem), fnSigs, acc);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
        return xaAirLRccTails((pairp(args) ? xaAirLRccPushLast(tail(args), rem) : rem), fnSigs, acc);
      } else if ((al_equal(hn, "progn") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "__xa_uniq"))) {
        return xaAirLRccTails(xaAirLRccPushLast(args, rem), fnSigs, acc);
      } else if (al_equal(hn, "->>")) {
        const ls = ((pairp(args) && pairp(tail(args))) ? head(reverse(args)) : null);
        const lh = (symbolp(ls) ? ls : ((pairp(ls) && symbolp(head(ls))) ? head(ls) : null));
        return xaAirLRccTails(rem, fnSigs, (
          ((!(lh === null)) && al_truthy(xaSbHasP(symbolToString(lh), fnSigs)))
            ? xaSbPut(symbolToString(lh), true, acc)
            : acc
        ));
      } else if (al_truthy(xaSbHasP(hn, fnSigs))) {
        return xaAirLRccTails(rem, fnSigs, xaSbPut(hn, true, acc));
      } else {
        return xaAirLRccTails(rem, fnSigs, acc);
      }
    }
  }
}

/** Every `lambda` form inside an AST (worklist walk), as a list. */
export function xaAirLRccLambdas(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if ((!pairp(head(stk)))) {
    return xaAirLRccLambdas(tail(stk), acc);
  } else {
    const e = head(stk);
    return xaAirLRccLambdas(xaAirLRccPushItems(e, tail(stk)), ((symbolp(head(e)) && al_equal(symbolToString(head(e)), "lambda")) ? cons(e, acc) : acc));
  }
}

/** Tail-call map `callee -> (caller-set)` over all definitions; lambda bodies count as the caller "" (never raw). */
export function xaAirLRccTailMap(defs: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const body = nth(4n, d);
    const t1 = xaAirLRccTails(xaAirLRccPushLast(body, null), fnSigs, new Map());
    const acc1 = xaAirLRccAddCallers(((t1 === null) ? null : mapKeys(t1)), (stringp(nm) ? nm : ""), acc);
    const lams = xaAirLRccLambdas([body], null);
    return xaAirLRccTailMap(tail(defs), fnSigs, xaAirLRccLamTails(lams, fnSigs, acc1));
  }
}

/** Record each lambda body's tail callees with caller "". */
export function xaAirLRccLamTails(lams: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((lams === null)) {
    return acc;
  } else {
    const lm = head(lams);
    const body = ((pairp(tail(lm)) && pairp(tail(tail(lm)))) ? tail(tail(lm)) : null);
    const t1 = xaAirLRccTails(xaAirLRccPushLast(body, null), fnSigs, new Map());
    return xaAirLRccLamTails(tail(lams), fnSigs, xaAirLRccAddCallers(((t1 === null) ? null : mapKeys(t1)), "", acc));
  }
}

/** Add `caller` to the caller set of every callee in `callees`. */
export function xaAirLRccAddCallers(callees: unknown, caller: unknown, acc: unknown): unknown {
  if ((callees === null)) {
    return acc;
  } else {
    const cs = xaSbGetVal(head(callees), acc);
    return xaAirLRccAddCallers(tail(callees), caller, xaSbPut(head(callees), xaSbPut(caller, true, ((cs === null) ? new Map() : cs)), acc));
  }
}

/** True when some caller in `callers` other than `self` is outside the raw-return set `rset`. */
export function xaAirLRccBadCallerP(callers: unknown, self: unknown, rset: unknown): unknown {
  if ((callers === null)) {
    return null;
  } else if (((!(al_equal(head(callers), self))) && (!(al_truthy(xaSbHasP(head(callers), rset)))))) {
    return true;
  } else {
    return xaAirLRccBadCallerP(tail(callers), self, rset);
  }
}

/** One pass removing raw-return functions tail-called from outside the set; returns `(rset . changed)`. */
export function xaAirLRccRetPass(names: unknown, tmap: unknown, rset: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(rset, changed);
  } else {
    const nm = head(names);
    const cs = xaSbGetVal(nm, tmap);
    if (((!(cs === null)) && al_truthy(xaAirLRccBadCallerP(mapKeys(cs), nm, rset)))) {
      return xaAirLRccRetPass(tail(names), tmap, mapDel(rset, nm), true);
    } else {
      return xaAirLRccRetPass(tail(names), tmap, rset, changed);
    }
  }
}

/** Greatest fixpoint of the raw-return set (bounded; on exhaustion no function returns raw). */
export function xaAirLRccRetFix(tmap: unknown, rset: unknown, iters: unknown): unknown {
  if ((al_len(rset) === 0n)) {
    return rset;
  } else if ((iters <= 0n)) {
    return new Map();
  } else {
    const r = xaAirLRccRetPass(mapKeys(rset), tmap, rset, null);
    if (al_truthy(tail(r))) {
      return xaAirLRccRetFix(tmap, head(r), al_wrap((iters - 1n)));
    } else {
      return head(r);
    }
  }
}

/**
 * Parameter representation list of a live candidate: "f64" where its `f64` guard is proven at every call site and
 * the body never reassigns the parameter, else "val".
 */
export function xaAirLRccPtys(cg: unknown, proofs: unknown, rnames: unknown, sq: unknown, acc: unknown): unknown {
  if ((cg === null)) {
    return reverse(acc);
  } else {
    const ok = (
      al_equal(head(cg), "f64")
        ? (
          pairp(proofs)
            ? (
              al_truthy(head(proofs))
                ? (
                  pairp(rnames) &&
                  (
                    stringp(head(rnames)) &&
                    al_bool((!((!(sq === null)) && al_truthy(xaSbHasP(head(rnames), sq)))))
                  )
                )
                : null
            )
            : null
        )
        : null
    );
    return xaAirLRccPtys(tail(cg), (pairp(proofs) ? tail(proofs) : null), (pairp(rnames) ? tail(rnames) : null), sq, cons((al_truthy(ok) ? "f64" : "val"), acc));
  }
}

/** True when a representation list holds an "f64". */
export function xaAirLRccAnyF64P(ptys: unknown): unknown {
  if ((ptys === null)) {
    return null;
  } else if (al_equal(head(ptys), "f64")) {
    return true;
  } else {
    return xaAirLRccAnyF64P(tail(ptys));
  }
}

/**
 * First pass over the original definitions: parameter representations of live candidates with at most six
 * parameters, and the raw-return seed set (single `f64` return guard, one result, a body the lowering supports).
 * Returns `(ptys-map . rset)`.
 */
export function xaAirLRccSeed(defs: unknown, ctx: unknown, pm: unknown, rset: unknown): unknown {
  if ((defs === null)) {
    return cons(pm, rset);
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const live = (
      stringp(nm)
        ? (
          al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 0n)))
            ? (
              al_bool((!(al_truthy(xaSbHasP(nm, al_vec_ref(ctx, 3n)))))) &&
              al_bool((xaListLen(nth(1n, d)) <= 6n))
            )
            : null
        )
        : null
    );
    const ptys = (
      al_truthy(live)
        ? xaAirLRccPtys(xaAirLCwGuards(d), xaSbGetVal(nm, al_vec_ref(ctx, 2n)), nth(9n, d), xaAirLScanSetqNames(nth(4n, d)), null)
        : null
    );
    const rg = nth(7n, d);
    const rraw = (
      al_truthy(live)
        ? (
          al_equal(nth(2n, d), 1n) &&
          (
            pairp(rg) &&
            (
              al_bool((tail(rg) === null)) &&
              (al_equal(head(rg), "f64") && al_bool((!(al_truthy(xaAirLRccBodyBadP(nth(4n, d)))))))
            )
          )
        )
        : null
    );
    return xaAirLRccSeed(tail(defs), ctx, ((al_truthy(live) && al_truthy(xaAirLRccAnyF64P(ptys))) ? xaSbPut(nm, ptys, pm) : pm), (al_truthy(rraw) ? xaSbPut(nm, true, rset) : rset));
  }
}

/** Canonical builtin name of a call head (`__xa_b_` alias prefix stripped), or nil when the head is not a symbol. */
export function xaAirLRccHead(e: unknown): unknown {
  if ((pairp(e) && symbolp(head(e)))) {
    return xaBiName(symbolToString(head(e)));
  } else {
    return null;
  }
}

/**
 * 2 for a binary f64 builtin H->L lowering consumes unboxed (arithmetic, comparison), 1 for a unary one
 * (`f64sqrt`, `f64->str`), else 0 (user functions shadow builtins).
 */
export function xaAirLRccF64OpClass(hn: unknown, fnSigs: unknown): unknown {
  if (al_truthy(xaSbHasP(hn, fnSigs))) {
    return 0n;
  } else if ((al_equal(hn, "f64+") ||
    al_equal(hn, "f64-") ||
    al_equal(hn, "f64*") ||
    al_equal(hn, "f64/") ||
    al_equal(hn, "f64<") ||
    al_equal(hn, "f64>") ||
    al_equal(hn, "f64="))) {
    return 2n;
  } else if ((al_equal(hn, "f64sqrt") || al_equal(hn, "f64->str"))) {
    return 1n;
  } else {
    return 0n;
  }
}

/**
 * True when an expression is statically an f64: a literal, a proven-f64 parameter (`fpar`), an f64 builtin result, or
 * a call to a function with a single `f64` return guard.
 */
export function xaAirLRccKnownF64P(e: unknown, fpar: unknown, fnSigs: unknown): unknown {
  if (f64p(e)) {
    return true;
  } else if (symbolp(e)) {
    return xaSbHasP(symbolToString(e), fpar);
  } else {
    const hn = xaAirLRccHead(e);
    if ((hn === null)) {
      return null;
    } else if (al_equal(hn, "quote")) {
      return (pairp(tail(e)) && f64p(head(tail(e))));
    } else if (al_truthy(xaSbHasP(hn, fnSigs))) {
      const rg = nth(3n, xaSbGetVal(hn, fnSigs));
      return (pairp(rg) && (al_bool((tail(rg) === null)) && al_equal(head(rg), "f64")));
    } else {
      return (
        al_equal(hn, "f64+") ||
        (
          al_equal(hn, "f64-") ||
          (
            al_equal(hn, "f64*") ||
            (al_equal(hn, "f64/") || (al_equal(hn, "f64sqrt") || al_equal(hn, "f64")))
          )
        )
      );
    }
  }
}

/** Push each form of a body: the last with context `ctx`, the others with 'none. */
export function xaAirLRccPushBody(forms: unknown, ctx: unknown, stk: unknown): unknown {
  if ((!pairp(forms))) {
    return stk;
  } else if ((!pairp(tail(forms)))) {
    return cons(cons(head(forms), ctx), stk);
  } else {
    return xaAirLRccPushBody(tail(forms), ctx, cons(cons(head(forms), sym("none")), stk));
  }
}

/** Push every element of a (possibly improper) list with context 'none. */
export function xaAirLRccPushNone(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirLRccPushNone(tail(xs), cons(cons(head(xs), sym("none")), stk));
  } else {
    return stk;
  }
}

/**
 * Push the bodies of `cond` clauses (tests 'none, bodies per `xa-air-l-rcc-push-body`), or of `case` clauses when
 * `case-p` (keys are data).
 */
export function xaAirLRccPushClausesCtx(cls: unknown, ctx: unknown, caseP: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else if ((!pairp(head(cls)))) {
    return xaAirLRccPushClausesCtx(tail(cls), ctx, caseP, stk);
  } else {
    const c = head(cls);
    const s1 = (al_truthy(caseP) ? stk : cons(cons(head(c), sym("none")), stk));
    return xaAirLRccPushClausesCtx(tail(cls), ctx, caseP, xaAirLRccPushBody(tail(c), ctx, s1));
  }
}

/**
 * Push the arguments of a binary/unary f64 builtin, skipping a `p` operand the builtin consumes unboxed (a binary
 * operand needs the other operand statically f64).
 */
export function xaAirLRccPushF64Args(args: unknown, p: unknown, cls: unknown, fpar: unknown, fnSigs: unknown, stk: unknown): unknown {
  if (((cls === 2n) && pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const a = head(args);
    const b = head(tail(args));
    const ap = (symbolp(a) && al_equal(symbolToString(a), p));
    const bp = (symbolp(b) && al_equal(symbolToString(b), p));
    const s1 = (
      (al_truthy(ap) && al_truthy(xaAirLRccKnownF64P(b, fpar, fnSigs)))
        ? stk
        : cons(cons(a, sym("none")), stk)
    );
    if ((al_truthy(bp) && al_truthy(xaAirLRccKnownF64P(a, fpar, fnSigs)))) {
      return s1;
    } else {
      return cons(cons(b, sym("none")), s1);
    }
  } else if (((cls === 1n) &&
    pairp(args) &&
    (tail(args) === null) &&
    symbolp(head(args)) &&
    al_equal(symbolToString(head(args)), p))) {
    return stk;
  } else {
    return xaAirLRccPushNone(args, stk);
  }
}

/** Push the arguments of a raw-convention call, skipping a `p` argument at a raw-`f64` position. */
export function xaAirLRccPushCallArgs(args: unknown, ptys: unknown, p: unknown, stk: unknown): unknown {
  if ((!pairp(args))) {
    return stk;
  } else {
    return xaAirLRccPushCallArgs(tail(args), (pairp(ptys) ? tail(ptys) : null), p, (
      (pairp(ptys) &&
        al_equal(head(ptys), "f64") &&
        symbolp(head(args)) &&
        al_equal(symbolToString(head(args)), p))
        ? stk
        : cons(cons(head(args), sym("none")), stk)
    ));
  }
}

/**
 * Profitability check for a raw `f64` parameter `p`: true when every occurrence in the body is consumed unboxed (an f64
 * builtin operand, a raw-position argument of a raw-convention call in `pm`, or a tail result of a raw-return
 * function when `rraw`), so the callee never needs to box it. Worklist items are `(expr . ctx)`, ctx 'tail or 'none.
 * Correctness does not depend on this (H->L lowering boxes whenever a use needs the box).
 */
export function xaAirLRccUsesOkP(stk: unknown, p: unknown, rraw: unknown, fpar: unknown, pm: unknown, fnSigs: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const e = head(it);
    const tl = tail(it);
    const rem = tail(stk);
    if (symbolp(e)) {
      if ((al_equal(symbolToString(e), p) && (!(al_truthy(rraw) && al_eq(tl, sym("tail")))))) {
        return null;
      } else {
        return xaAirLRccUsesOkP(rem, p, rraw, fpar, pm, fnSigs);
      }
    } else if ((!pairp(e))) {
      return xaAirLRccUsesOkP(rem, p, rraw, fpar, pm, fnSigs);
    } else if ((!symbolp(head(e)))) {
      return xaAirLRccUsesOkP(xaAirLRccPushNone(e, rem), p, rraw, fpar, pm, fnSigs);
    } else {
      const hn0 = symbolToString(head(e));
      const hn = xaBiName(hn0);
      const args = tail(e);
      const cls = xaAirLRccF64OpClass(hn, fnSigs);
      return xaAirLRccUsesOkP(((al_equal(hn0, "quote") || al_equal(hn0, "__xa_vec_lit")) ? rem : (al_equal(hn0, "if") ? (
        pairp(args)
          ? cons(cons(head(args), sym("none")), xaAirLRccPushNoneCtx(tail(args), tl, rem))
          : rem
      ) : (al_equal(hn0, "cond") ? xaAirLRccPushClausesCtx(args, tl, null, rem) : (al_equal(hn0, "case") ? (
        pairp(args)
          ? cons(cons(head(args), sym("none")), xaAirLRccPushClausesCtx(tail(args), tl, true, rem))
          : rem
      ) : ((al_equal(hn0, "let") ||
        al_equal(hn0, "let*") ||
        al_equal(hn0, "bind") ||
        al_equal(hn0, "mv-let")) ? (
        pairp(args)
          ? cons(cons(head(args), sym("none")), xaAirLRccPushBody(tail(args), tl, rem))
          : rem
      ) : ((al_equal(hn0, "progn") || al_equal(hn0, "and") || al_equal(hn0, "or")) ? xaAirLRccPushBody(args, tl, rem) : (al_equal(hn0, "lambda") ? xaAirLRccPushNone(args, rem) : ((cls > 0n) ? xaAirLRccPushF64Args(args, p, cls, fpar, fnSigs, rem) : (al_truthy(xaSbHasP(hn0, pm)) ? xaAirLRccPushCallArgs(args, xaSbGetVal(hn0, pm), p, rem) : xaAirLRccPushNone(args, rem)))))))))), p, rraw, fpar, pm, fnSigs);
    }
  }
}

/** Push every element of a list with context `ctx` (the branches of an `if`). */
export function xaAirLRccPushNoneCtx(xs: unknown, ctx: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirLRccPushNoneCtx(tail(xs), ctx, cons(cons(head(xs), ctx), stk));
  } else {
    return stk;
  }
}

/** Proven-f64 parameter names of a function: the source names at the `f64` positions of `ptys`. */
export function xaAirLRccFpar(names: unknown, ptys: unknown, acc: unknown): unknown {
  if (((names === null) || (ptys === null))) {
    return acc;
  } else {
    return xaAirLRccFpar(tail(names), tail(ptys), ((al_equal(head(ptys), "f64") && stringp(head(names))) ? xaSbPut(head(names), true, acc) : acc));
  }
}

/** Re-check each raw position of one function's representation list; returns the new list. */
export function xaAirLRccRecheck(names: unknown, ptys: unknown, body: unknown, rraw: unknown, fpar: unknown, pm: unknown, fnSigs: unknown, acc: unknown): unknown {
  if ((ptys === null)) {
    return reverse(acc);
  } else {
    const ok = (
      (!(al_equal(head(ptys), "f64")))
        ? true
        : xaAirLRccUsesOkP(xaAirLRccPushBody(body, sym("tail"), null), head(names), rraw, fpar, pm, fnSigs)
    );
    return xaAirLRccRecheck(tail(names), tail(ptys), body, rraw, fpar, pm, fnSigs, cons((al_truthy(ok) ? head(ptys) : "val"), acc));
  }
}

/** One pass of the raw-parameter profitability fixpoint over `defs`; returns `(pm . changed)`. */
export function xaAirLRccParamPass(defs: unknown, pm0: unknown, pm: unknown, rset: unknown, fpars: unknown, fnSigs: unknown, changed: unknown): unknown {
  if ((defs === null)) {
    return cons(pm, changed);
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const ptys = (stringp(nm) ? xaSbGetVal(nm, pm) : null);
    if ((ptys === null)) {
      return xaAirLRccParamPass(tail(defs), pm0, pm, rset, fpars, fnSigs, changed);
    } else {
      const np = xaAirLRccRecheck(nth(9n, d), ptys, nth(4n, d), xaSbHasP(nm, rset), xaSbGetVal(nm, fpars), pm, fnSigs, null);
      const same = al_equal(np, ptys);
      return xaAirLRccParamPass(tail(defs), pm0, (al_truthy(same) ? pm : (al_truthy(xaAirLRccAnyF64P(np)) ? xaSbPut(nm, np, pm) : mapDel(pm, nm))), rset, fpars, fnSigs, (al_truthy(changed) ? changed : al_bool((!al_truthy(same)))));
    }
  }
}

/** Greatest fixpoint of raw parameter positions (bounded; on exhaustion no parameter is raw). */
export function xaAirLRccParamFix(defs: unknown, pm: unknown, rset: unknown, fpars: unknown, fnSigs: unknown, iters: unknown): unknown {
  if ((al_len(pm) === 0n)) {
    return pm;
  } else if ((iters <= 0n)) {
    return new Map();
  } else {
    const r = xaAirLRccParamPass(defs, pm, pm, rset, fpars, fnSigs, null);
    if (al_truthy(tail(r))) {
      return xaAirLRccParamFix(defs, head(r), rset, fpars, fnSigs, al_wrap((iters - 1n)));
    } else {
      return head(r);
    }
  }
}

/** Proven-f64 parameter name sets of every function in `pm`. */
export function xaAirLRccFpars(defs: unknown, pm: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const nm = nth(0n, d);
    const ptys = (stringp(nm) ? xaSbGetVal(nm, pm) : null);
    return xaAirLRccFpars(tail(defs), pm, ((ptys === null) ? acc : xaSbPut(nm, xaAirLRccFpar(nth(9n, d), ptys, new Map()), acc)));
  }
}

/** Attach `(ptys . rty)` to the signature of every function with a raw parameter or a raw return. */
export function xaAirLRccAttach(names: unknown, pm: unknown, rset: unknown, arities: unknown, fnSigs: unknown): unknown {
  if ((names === null)) {
    return fnSigs;
  } else {
    const nm = head(names);
    const sig = xaSbGetVal(nm, fnSigs);
    const ptys0 = xaSbGetVal(nm, pm);
    const ptys = ((ptys0 === null) ? xaAirLNVals(xaSbGetVal(nm, arities), null) : ptys0);
    const rty = (al_truthy(xaSbHasP(nm, rset)) ? "f64" : "val");
    return xaAirLRccAttach(tail(names), pm, rset, arities, (
      ((!pairp(sig)) || (xaListLen(sig) < 5n))
        ? fnSigs
        : xaSbPut(
          nm,
          [nth(0n, sig), nth(1n, sig), nth(2n, sig), nth(3n, sig), nth(4n, sig), cons(ptys, rty)],
          fnSigs
        )
    ));
  }
}

/** Arity map of definitions. */
export function xaAirLRccArities(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    return xaAirLRccArities(tail(defs), (
      stringp(nth(0n, head(defs)))
        ? xaSbPut(nth(0n, head(defs)), xaListLen(nth(1n, head(defs))), acc)
        : acc
    ));
  }
}

/**
 * Choose the unboxed-f64 representations (original definitions `defs`, final closed-world context `ctx`) and return
 * the updated signature table.
 */
export function xaAirLRccApply(defs: unknown, ctx: unknown, fnSigs: unknown): unknown {
  const sr = xaAirLRccSeed(defs, ctx, new Map(), new Map());
  const pm0 = head(sr);
  const rset0 = tail(sr);
  const rset = (
    (al_len(rset0) === 0n)
      ? rset0
      : xaAirLRccRetFix(xaAirLRccTailMap(defs, fnSigs, new Map()), rset0, al_wrap((al_len(rset0) + 2n)))
  );
  const pm = (
    (al_len(pm0) === 0n)
      ? pm0
      : xaAirLRccParamFix(defs, pm0, rset, xaAirLRccFpars(defs, pm0, new Map()), fnSigs, al_wrap((al_len(pm0) + 8n)))
  );
  const names = xaAirLRccUnion(mapKeys(pm), rset);
  if ((names === null)) {
    return fnSigs;
  } else {
    return xaAirLRccAttach(names, pm, rset, xaAirLRccArities(defs, new Map()), fnSigs);
  }
}

/** Names of `xs` plus the keys of `m` not already in `xs`. */
export function xaAirLRccUnion(xs: unknown, m: unknown): unknown {
  return xaAirLRccUnionLoop(mapKeys(m), xaAirLRccNameSet(xs, new Map()), xs);
}

/** Set of names. */
export function xaAirLRccNameSet(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirLRccNameSet(tail(xs), xaSbPut(head(xs), true, acc));
  }
}

/** Append the names not in `seen`. */
export function xaAirLRccUnionLoop(ks: unknown, seen: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (al_truthy(xaSbHasP(head(ks), seen))) {
    return xaAirLRccUnionLoop(tail(ks), seen, acc);
  } else {
    return xaAirLRccUnionLoop(tail(ks), xaSbPut(head(ks), true, seen), cons(head(ks), acc));
  }
}

/** The `(ptys . rty)` representation of function `nm` in `fn-sigs`, or nil for the boxed convention. */
export function xaAirLRccOf(nm: unknown, fnSigs: unknown): unknown {
  const sig = (stringp(nm) ? xaSbGetVal(nm, fnSigs) : null);
  if ((pairp(sig) && (xaListLen(sig) > 5n))) {
    return nth(5n, sig);
  } else {
    return null;
  }
}

/** True when at least one non-entry definition carries a single-value return guard eligible for return-guard elision. */
export function xaAirLCwAnyRetguardP(defs: unknown, tfn: unknown): unknown {
  if ((defs === null)) {
    return null;
  } else if (al_truthy((() => {
    const d = head(defs);
    return (
      al_bool((nth(5n, d) === null)) &&
      (
        al_bool((!(al_equal(nth(0n, d), tfn)))) &&
        (al_equal(nth(2n, d), 1n) && (pairp(nth(7n, d)) && al_bool((tail(nth(7n, d)) === null))))
      )
    );
  })())) {
    return true;
  } else {
    return xaAirLCwAnyRetguardP(tail(defs), tfn);
  }
}

/** Closed-world guard elision over resolved `(fn-sigs defs)`: disabled under `--trace` and `--no-typecheck`. */
export function xaAirLCwApply(sd: unknown, cmod: unknown, tfn: unknown): unknown {
  const fnSigs = nth(0n, sd);
  const defs = nth(1n, sd);
  if (((!(xaCmodTraceFn(cmod) === null)) || al_truthy(xaCmodNoTypecheckP(cmod)))) {
    return [fnSigs, xaAirLCwStripDefs(defs, null)];
  } else {
    const cands = xaAirLCwCands(defs, xaCmodXcmlocals(cmod), xaAirLCwExportSet(xaCmodXcmexports(cmod), new Map()), tfn, new Map());
    if (((al_len(cands) === 0n) && (!(al_truthy(xaAirLCwAnyRetguardP(defs, tfn)))))) {
      return [fnSigs, xaAirLCwStripDefs(defs, null)];
    } else {
      const sqs = xaAirLCwSetqSets(defs, null);
      const ir = xaAirLCwInferDefs(defs, sqs, new Map(), null);
      const names = tail(ir);
      const bottoms = xaAirLCwBotKinds(names, new Map());
      const ctx0 = [cands, fnSigs, new Map(), new Map(), bottoms, new Map(), null, null, new Map()];
      const fx_2 = xaAirLCwFix(names, bottoms, head(ir), ctx0, al_wrap((al_wrap((8n * xaListLen(names))) + 64n)), new Map());
      const ctx1 = head(fx_2);
      const sctx = [
        cands,
        fnSigs,
        xaAirLCwInitProofs(mapKeys(cands), cands, new Map()),
        new Map(),
        al_vec_ref(ctx1, 4n),
        new Map(),
        null,
        null,
        al_vec_ref(ctx1, 8n)
      ];
      const sr = (
        (tail(fx_2) === null)
          ? xaAirLCwScanDefs(defs, sqs, sctx, new Map())
          : xaAirLCwScanLogged(defs, sqs, head(ir), tail(fx_2), sctx, new Map())
      );
      return [
        xaAirLRccApply(defs, head(sr), fnSigs),
        xaAirLCwRewriteDefs(defs, head(sr), tail(sr), cmod, tfn, null)
      ];
    }
  }
}

/**
 * Extract function definitions and top-level forms from a compiler module (`cmod`), append `xa_main`,
 * and resolve return arities.
 */
export function xaAirLScanCmod(cmod0: unknown, topFn: unknown, extSigs: unknown): unknown {
  const cmod = xaRstlLowerCmod(cmod0);
  const tfn = ((topFn === null) ? "xa_main" : ((stringp(topFn) && (al_len(topFn) > 0n)) ? topFn : (() => {
    const ts = xaAirIdentStr(topFn);
    if (stringp(ts)) {
      return ts;
    } else {
      return "xa_main";
    }
  })()));
  const tt = xaCmodTyptbl(cmod);
  const ftypes = ((tt === null) ? null : head(tt));
  const ffi = xaCmodFfi(cmod);
  const exts = (pairp(ffi) ? head(ffi) : null);
  const sigsSeed = xaAirLCmodAddExterns(exts, ((extSigs === null) ? new Map() : extSigs));
  const dr = xaAirLCmodScanDefsLoop(xaCmodXcmfunord(cmod), xaCmodXcmfuns(cmod), cmod, ftypes, xaCmodFncaps(cmod), xaCmodTraceFn(cmod), sigsSeed, null);
  if (al_truthy(xaAirErrP(dr))) {
    return dr;
  } else {
    const fnSigs0 = head(tail(dr));
    const defsRev = tail(tail(dr));
    const tops = xaCmodXcmtops(cmod);
    const sr = (
      (tops === null)
        ? xaAirOk(xaAirLResolveRetcnts(reverse(defsRev), fnSigs0))
        : xaAirLScanTopLoop(tops, fnSigs0, defsRev, null, tfn)
    );
    if (al_truthy(xaAirErrP(sr))) {
      return sr;
    } else {
      return xaAirOk(xaAirLCwApply(tail(sr), cmod, tfn));
    }
  }
}

/**
 * Determine module-wide `pureclop` for `cmod` lowering: true when requested because the capability
 * checker (`xa-check-fn-caps-mod`) already validated per-function `!dyn` requirements, so the
 * per-function declared-caps test in `xa-air-l-pure-clo-ok-p` is authoritative even when the
 * module has escaping effectful closures (`" ?xe " = 1`).
 */
export function xaAirLCmodPureCloP(cmod: unknown, pureCloVerified: unknown): unknown {
  return al_bool((!(pureCloVerified === null)));
}

/**
 * Lower an entire compiler module (`cmod`) into a target-independent AIR-H module with converged
 * interprocedural effects.
 */
export function xaAirLLowerModCmodOpts(cmod: unknown, topFn: unknown, opts: unknown): unknown {
  const op = xaAirLCmodParseOpts(opts);
  const modName = nth(0n, op);
  const pureCloVerified = xaAirLCmodPureCloP(cmod, nth(1n, op));
  const extSigs = nth(2n, op);
  const mn = (() => {
    const s = xaAirIdentStr(modName);
    if (stringp(s)) {
      return s;
    } else {
      return "module";
    }
  })();
  const tfn = ((topFn === null) ? "xa_main" : ((stringp(topFn) && (al_len(topFn) > 0n)) ? topFn : (() => {
    const ts = xaAirIdentStr(topFn);
    if (stringp(ts)) {
      return ts;
    } else {
      return "xa_main";
    }
  })()));
  const sr = xaAirLScanCmod(cmod, tfn, extSigs);
  if (al_truthy(xaAirErrP(sr))) {
    return sr;
  } else {
    const fnSigs = nth(0n, tail(sr));
    const defs = nth(1n, tail(sr));
    const cbMap = xaFfiCollectCallbackMap(cmod);
    const hasCb = (al_bool((!(cbMap === null))) && al_bool((al_len(cbMap) > 0n)));
    const hasExt = al_or(xaAirLHasExternCSigsP(fnSigs), () => hasCb);
    const st0 = xaAirLMkSt(fnSigs, xaAirLCbDataTbl(cbMap), null, 0n);
    const st0a = xaAirLStSetOpts(st0, pureCloVerified, null, null, tfn);
    const lr = xaAirLLowerDefsLoop(defs, st0a, null);
    if (al_truthy(xaAirErrP(lr))) {
      return lr;
    } else {
      const fns0 = head(tail(lr));
      const data = tail(tail(lr));
      const fns = xaAirLFixEffectsOpts(fns0, hasExt);
      const mattrs = (al_truthy(hasExt) ? ["target-independent", "privileged"] : ["target-independent"]);
      return xaAirOk(xaAirMkMod(mn, data, fns, mattrs));
    }
  }
}

/** Public API: lower module forms to AIR-H with a custom entry function name and pure-closure verification flag. */
export function xaAirLowerModFormsOpts(modName: unknown, forms: unknown, topFnName: unknown, pureCloVerified: unknown): unknown {
  return xaAirLowerModFormsExt(modName, forms, topFnName, pureCloVerified, null);
}

/** Public API: lower module forms to AIR-H with a custom entry function name. */
export function xaAirLowerModForms(modName: unknown, forms: unknown, topFnName: unknown): unknown {
  return xaAirLowerModFormsOpts(modName, forms, topFnName, null);
}

/** Public API: lower module forms to AIR-H using the default `xa_main` entry function name. */
export function xaAirLowerForms(modName: unknown, forms: unknown): unknown {
  return xaAirLowerModForms(modName, forms, "xa_main");
}

/** Public API: parse an ALIEN source string and lower it into an AIR-H module. */
export function xaAirLowerStr(modName: unknown, src: unknown): unknown {
  if ((!stringp(src))) {
    return xaAirErr("air-lower: expected string source");
  } else {
    const forms = xaStdParseLisp(src);
    return xaAirLowerForms(modName, forms);
  }
}

/** Public API: parse, lower to AIR-H, verify, and pretty-print the module as AIR text. */
export function xaAirLowerToText(modName: unknown, src: unknown): unknown {
  const lr = xaAirLowerStr(modName, src);
  if (al_truthy(xaAirErrP(lr))) {
    return lr;
  } else {
    const mod = tail(lr);
    const privP = xaAirVHasAttrP(xaAirModAttrs(mod), "privileged");
    const vr = xaAirVerifyModOpts(mod, privP);
    if ((head(vr) === null)) {
      return xaAirErr(xaAirLJoinErrs(nth(1n, vr), ""));
    } else {
      return xaAirOk(xaAirPrintMod(mod));
    }
  }
}

/**
 * State vector: 6-slot hot (vec vid insts-rev fblks-rev bid blk-hdr cold) + 11-slot cold
 * Hot slots:
 *  0: next-vid       1: cur-binsts-rev  2: fblks-rev       3: next-bid
 *  4: blk-hdr (nil or (vec bname bparams battrs))           5: cold (11 slots)
 * Cold slots:
 *  0: used-vals      1: used-blks       2: subst           3: cur-src
 *  4: kind-map       5: data-kind-map   6: f64-unbox-map   7: elide-box-set
 *  8: trap-type (nil or (cons bid src))
 *  9: vector shape facts (nil or 9-slot vec, see xa-air-h2l-vs-*)
 * 10: block-local `h.f64.unbox` results (used only in their defining block; renamed instead of copied)
 */
export function xaAirH2lMkSt(usedVals: unknown, usedBlks: unknown, subst: unknown): unknown {
  return [
    0n,
    null,
    null,
    0n,
    null,
    [usedVals, usedBlks, subst, null, new Map(), new Map(), new Map(), new Map(), null, null, null]
  ];
}

/** Read the next SSA value counter for fresh `l_*` AIR-L virtual registers. */
export function xaAirH2lStVid(st: unknown): unknown {
  return al_vec_ref(st, 0n);
}

/** Read the reversed instruction list accumulated in the currently open AIR-L block. */
export function xaAirH2lStInsts(st: unknown): unknown {
  return al_vec_ref(st, 1n);
}

/** Read the reversed list of finalized raw AIR-L basic blocks for the current function. */
export function xaAirH2lStFblks(st: unknown): unknown {
  return al_vec_ref(st, 2n);
}

/** Read the next basic-block counter for fresh `lb_*` AIR-L block labels. */
export function xaAirH2lStBid(st: unknown): unknown {
  return al_vec_ref(st, 3n);
}

/** Read the set of pre-existing SSA value names in the function that fresh `l_*` names must skip. */
export function xaAirH2lStUvals(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 0n);
}

/** Read the set of pre-existing basic-block labels in the function that fresh `lb_*` names must skip. */
export function xaAirH2lStUblks(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 1n);
}

/**
 * Read the variable substitution map collapsing eliminated `h.refine`/`h.check` results to their source
 * SSA values.
 */
export function xaAirH2lStSubst(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 2n);
}

/** Read the source-location metadata attached to the AIR-H instruction currently being lowered. */
export function xaAirH2lStSrc(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 3n);
}

/** Read the SSA value-to-kind map used to elide redundant tag checks during H->L lowering. */
export function xaAirH2lStKmap(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 4n);
}

/** Read the module data-label-to-kind map used to infer constant kinds from `imm-data` operands. */
export function xaAirH2lStDkmap(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 5n);
}

/** Read the per-block map from boxed `val` f64 destinations to their live unboxed `f64` SSA counterparts. */
export function xaAirH2lStF64map(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 6n);
}

/** Read the set of f64-producing SSA destinations whose heap box allocation can be elided safely. */
export function xaAirH2lStElidebox(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 7n);
}

/** Read the shared per-function trap-block alist `(kind bid . src)`, or `'no-share` inside arena/catch regions. */
export function xaAirH2lStTraptype(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 8n);
}

/** Rebuild the hot 6-slot H->L state vector with a replacement cold state vector. */
export function xaAirH2lStWithCold(st: unknown, ncold: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n),
    ncold
  ];
}

/** Advance the hot `l_*` SSA value counter in the H->L state. */
export function xaAirH2lStSetVid(st: unknown, vid: unknown): unknown {
  return [
    vid,
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n)
  ];
}

/** Atomically advance the `l_*` SSA value counter and prepend an emitted AIR-L instruction. */
export function xaAirH2lStSetVidInst(st: unknown, vid: unknown, ins: unknown): unknown {
  return [
    vid,
    cons(ins, al_vec_ref(st, 1n)),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n)
  ];
}

/** Prepend a lowered AIR-L instruction onto the currently open block's reversed instruction list. */
export function xaAirH2lStPushInst(st: unknown, ins: unknown): unknown {
  return vecSet(st, 1n, cons(ins, al_vec_ref(st, 1n)));
}

/** Update the next `lb_*` basic-block ID counter in the hot H->L state. */
export function xaAirH2lStSetBid(st: unknown, bid: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    bid,
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n)
  ];
}

/** Replace the currently open AIR-L block header and instruction list. */
export function xaAirH2lStSetBlk(st: unknown, bname: unknown, bparams: unknown, binsts: unknown, battrs: unknown): unknown {
  const hdr = (
    ((bname === null) && (bparams === null) && (battrs === null))
      ? null
      : [bname, bparams, battrs]
  );
  return [al_vec_ref(st, 0n), binsts, al_vec_ref(st, 2n), al_vec_ref(st, 3n), hdr, al_vec_ref(st, 5n)];
}

/** Append a closed raw AIR-L block to the finished list and clear the open block header and instructions. */
export function xaAirH2lStAddFblk(st: unknown, fblk: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    null,
    cons(fblk, al_vec_ref(st, 2n)),
    al_vec_ref(st, 3n),
    null,
    al_vec_ref(st, 5n)
  ];
}

/** Set the current source-location tag propagated to all AIR-L instructions emitted for the active H instruction. */
export function xaAirH2lStSetSrc(st: unknown, src: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  if (al_eq(al_vec_ref(c, 3n), src)) {
    return st;
  } else {
    return xaAirH2lStWithCold(st, vecSet(c, 3n, src));
  }
}

/** Install the precomputed SSA `kind-map` and module `data-kind-map` into the H->L state. */
export function xaAirH2lStSetKinds(st: unknown, kindMap: unknown, dataMap: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  return xaAirH2lStWithCold(st, [
    al_vec_ref(c, 0n),
    al_vec_ref(c, 1n),
    al_vec_ref(c, 2n),
    al_vec_ref(c, 3n),
    kindMap,
    dataMap,
    al_vec_ref(c, 6n),
    al_vec_ref(c, 7n),
    al_vec_ref(c, 8n),
    al_vec_ref(c, 9n),
    al_vec_ref(c, 10n)
  ]);
}

/** Replace the intra-block boxed-to-unboxed `f64` tracking map (reset at block boundaries). */
export function xaAirH2lStSetF64map(st: unknown, f64map: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  if (al_eq(al_vec_ref(c, 6n), f64map)) {
    return st;
  } else {
    return xaAirH2lStWithCold(st, vecSet(c, 6n, f64map));
  }
}

/** Install the precomputed set of f64 destinations whose heap boxing can be elided. */
export function xaAirH2lStSetElidebox(st: unknown, elidebox: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  return xaAirH2lStWithCold(st, vecSet(c, 7n, elidebox));
}

/** Update the shared trap-block registry (or set `'no-share` for functions containing regions). */
export function xaAirH2lStSetTraptype(st: unknown, tt: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  return xaAirH2lStWithCold(st, vecSet(c, 8n, tt));
}

/** Read the set of block-local `h.f64.unbox` results. */
export function xaAirH2lStLocalf(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 10n);
}

/** Install the set of block-local `h.f64.unbox` results. */
export function xaAirH2lStSetLocalf(st: unknown, m: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  return xaAirH2lStWithCold(st, vecSet(c, 10n, m));
}

/** Replace the substitution map (block-local renames are added and dropped around one block). */
export function xaAirH2lStSetSubst(st: unknown, subst: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  if (al_eq(al_vec_ref(c, 2n), subst)) {
    return st;
  } else {
    return xaAirH2lStWithCold(st, vecSet(c, 2n, subst));
  }
}

/** Read the per-function vector shape facts (`xa-air-h2l-vs-analyze`), or nil when disabled. */
export function xaAirH2lStVs(st: unknown): unknown {
  return al_vec_ref(al_vec_ref(st, 5n), 9n);
}

/** Replace the vector shape facts. */
export function xaAirH2lStSetVs(st: unknown, vs: unknown): unknown {
  const c = al_vec_ref(st, 5n);
  return xaAirH2lStWithCold(st, vecSet(c, 9n, vs));
}

/** Allocate a fresh `l_*` SSA variable name avoiding all pre-existing value names in the function. */
export function xaAirH2lFreshVal(st: unknown): unknown {
  const r = xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st));
  return cons(head(r), xaAirH2lStSetVid(st, tail(r)));
}

/** Allocate a fresh `lb_*` basic-block label avoiding all pre-existing block labels in the function. */
export function xaAirH2lFreshBlk(st: unknown): unknown {
  const r = xaAirLFreshValLoop("lb_", xaAirH2lStBid(st), xaAirH2lStUblks(st));
  return cons(head(r), xaAirH2lStSetBid(st, tail(r)));
}

/** Look up an existing shared trap block entry by trap kind in the function's trap alist. */
export function xaAirH2lTrapFind(kind: unknown, lst: unknown): unknown {
  if ((lst === null)) {
    return null;
  } else if (al_equal(head(head(lst)), kind)) {
    return head(lst);
  } else {
    return xaAirH2lTrapFind(kind, tail(lst));
  }
}

/** Shared per-function trap blocks, one per trap kind (an alist of (kind bid . src)); 'no-share inside regions. */
export function xaAirH2lEnsureTypeTrapBlk(kind: unknown, src: unknown, st: unknown): unknown {
  const cur = xaAirH2lStTraptype(st);
  const ent = (pairp(cur) ? xaAirH2lTrapFind(kind, cur) : null);
  if (pairp(ent)) {
    return cons(head(tail(ent)), st);
  } else if (al_eq(cur, sym("no-share"))) {
    return xaAirH2lFreshBlk(st);
  } else {
    const brt = xaAirH2lFreshBlk(st);
    const tblk = head(brt);
    return cons(tblk, xaAirH2lStSetTraptype(tail(brt), cons(cons(kind, cons(tblk, src)), cur)));
  }
}

/** Emit a local cold trap block immediately when trap-block sharing is disabled (`'no-share`); no-op when shared. */
export function xaAirH2lFinishLocalTrapBlk(kind: unknown, tblk: unknown, src: unknown, st: unknown): unknown {
  if (al_eq(xaAirH2lStTraptype(st), sym("no-share"))) {
    return xaAirH2lEmitTrapBlk(tblk, kind, src, st);
  } else {
    return st;
  }
}

/**
 * Trap block carrying the offending value (kind "i64": typed-i64 guard failure needs the value's type for the message).
 * Always emitted locally (the value is only in scope here), right after the branch that targets it.
 */
export function xaAirH2lEmitTrapBlkVal(bname: unknown, trapKind: unknown, vop: unknown, src: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaAirH2lOpenBlk(bname, null, ["cold"], __th_1);
  return xaAirH2lCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), trapKind], vop], src, null), __th_2);
}

/** Open an AIR-L basic block with empty instructions, explicit parameters, and attributes. */
export function xaAirH2lOpenBlk(bname: unknown, bparams: unknown, battrs: unknown, st: unknown): unknown {
  return xaAirH2lStSetBlk(st, bname, bparams, null, battrs);
}

/** Append a pre-constructed AIR-L instruction to the currently open block. */
export function xaAirH2lEmitInst(ins: unknown, st: unknown): unknown {
  return xaAirH2lStPushInst(st, ins);
}

/** Record a raw block in lowering order, unpacking the shared header only once. */
export function xaAirH2lCloseBlk(term: unknown, st: unknown): unknown {
  const hdr = al_vec_ref(st, 4n);
  const insts = reverse(xaAirH2lStInsts(st));
  const fblk = (
    (hdr === null)
      ? [null, null, insts, term, null]
      : [al_vec_ref(hdr, 0n), al_vec_ref(hdr, 1n), insts, term, al_vec_ref(hdr, 2n)]
  );
  return xaAirH2lStAddFblk(st, fblk);
}

/** Emit an AIR-L instruction carrying the current source location and empty fact list. */
export function xaAirH2lEmit(dsts: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  return xaAirH2lEmitInst(xaAirMkInst(dsts, op, args, null, xaAirH2lStSrc(st), attrs), st);
}

/** Emit an AIR-L instruction preserving explicit type/aliasing facts and attributes. */
export function xaAirH2lEmitFacts(dsts: unknown, op: unknown, args: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  return xaAirH2lEmitInst(xaAirMkInst(dsts, op, args, facts, xaAirH2lStSrc(st), attrs), st);
}

/** Emit a single-destination AIR-L instruction writing into an already-named SSA variable. */
export function xaAirH2lEmitDst(dname: unknown, ty: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  return xaAirH2lEmit([[dname, ty]], op, args, attrs, st);
}

/** Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with no attributes. */
export function xaAirH2lEmitFresh(ty: unknown, op: unknown, args: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st));
  const vn = head(vr);
  const ins = xaAirMkInst([[vn, ty]], op, args, null, xaAirH2lStSrc(st), null);
  return cons(vn, xaAirH2lStSetVidInst(st, tail(vr), ins));
}

/** Emit a single-destination AIR-L instruction into a fresh `l_*` SSA variable with explicit attributes. */
export function xaAirH2lEmitFreshAttrs(ty: unknown, op: unknown, args: unknown, attrs: unknown, st: unknown): unknown {
  const vr = xaAirLFreshValLoop("l_", xaAirH2lStVid(st), xaAirH2lStUvals(st));
  const vn = head(vr);
  const ins = xaAirMkInst([[vn, ty]], op, args, null, xaAirH2lStSrc(st), attrs);
  return cons(vn, xaAirH2lStSetVidInst(st, tail(vr), ins));
}

/** Construct an unconditional AIR-L `jump` terminator forwarding SSA variable arguments. */
export function xaAirH2lJumpTerm(target: unknown, argVars: unknown, src: unknown): unknown {
  return xaAirMkTerm("jump", [[sym("blk-ref"), target, xaAirLMapVars(argVars, null)]], src, null);
}

/** Construct a conditional AIR-L `br` terminator forwarding branch arguments to both target blocks. */
export function xaAirH2lBrTerm(condV: unknown, tBlk: unknown, tArgs: unknown, fBlk: unknown, fArgs: unknown, src: unknown): unknown {
  return xaAirMkTerm(
    "br",
    [
      [sym("var"), condV],
      [sym("blk-ref"), tBlk, xaAirLMapVars(tArgs, null)],
      [sym("blk-ref"), fBlk, xaAirLMapVars(fArgs, null)]
    ],
    src,
    null
  );
}

/** Emit a standalone cold basic block terminating immediately with `(trap <kind>)`. */
export function xaAirH2lEmitTrapBlk(bname: unknown, trapKind: unknown, src: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaAirH2lOpenBlk(bname, null, ["cold"], __th_1);
  return xaAirH2lCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), trapKind]], src, null), __th_2);
}

/**
 * Fact / kind helpers for H->L
 * Map each module data label to its runtime kind string (`string`, `f64`, `vec`, `pair`, `bigint`); a string
 * payload of at most 32 bytes is also kept under "$s:<label>" for `xa-air-h2l-short-str-const`.
 */
export function xaAirH2lBuildDataKinds(data: unknown, acc: unknown): unknown {
  if ((data === null)) {
    return acc;
  } else {
    const d = head(data);
    return xaAirH2lBuildDataKinds(tail(data), (
      (pairp(d) && pairp(tail(d)) && stringp(nth(0n, d)))
        ? (() => {
          const acc1 = xaSbPut(nth(0n, d), al_str(nth(1n, d)), acc);
          if ((al_equal(al_str(nth(1n, d)), "string") &&
            pairp(tail(tail(d))) &&
            stringp(nth(2n, d)) &&
            (al_len(nth(2n, d)) <= 32n))) {
            return xaSbPut(("$s:" + nth(0n, d)), nth(2n, d), acc1);
          } else {
            return acc1;
          }
        })()
        : acc
    ));
  }
}

/**
 * Extract the first recognized runtime kind name from an AIR fact list (`"pair"`, `("kind" "pair")`, or the
 * fixnum fact `"fix"`, which maps to kind "fix").
 */
export function xaAirH2lExtractFactKind(facts: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else {
    const f = head(facts);
    if (stringp(f)) {
      if ((al_equal(f, "fix") || (!(xaAirKindInfo(f) === null)))) {
        return f;
      } else {
        return xaAirH2lExtractFactKind(tail(facts));
      }
    } else if ((pairp(f) && al_equal(al_str(head(f)), "kind") && pairp(tail(f)))) {
      return al_str(nth(1n, f));
    } else {
      return xaAirH2lExtractFactKind(tail(facts));
    }
  }
}

/** Check whether a variable operand is recorded as having `target-kind` in the function's kind map. */
export function xaAirH2lOpIsKindP(origOp: unknown, kindMap: unknown, targetKind: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(origOp), sym("var")) &&
    al_equal(xaSbGetVal(xaAirVOpArg1(origOp), kindMap), targetKind)
  );
}

/** Normalize short kind aliases (`str`/`sym`/`clo`/`struct`) before kind-disjointness checks. */
export function xaAirH2lNormKind(k: unknown): unknown {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if (al_equal(k, "clo")) {
    return "closure";
  } else if (al_equal(k, "struct")) {
    return "vec";
  } else {
    return k;
  }
}

/** Return the known static kind string of a variable operand from `kind-map` or the verifier fact chain, else nil. */
export function xaAirH2lOpKnownKind(op: unknown, kindMap: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return null;
  } else {
    const vn = xaAirVOpArg1(op);
    const km = xaSbGetVal(vn, kindMap);
    if (stringp(km)) {
      return km;
    } else if (((valtbl === null) || (blocks === null))) {
      return null;
    } else {
      const kf = xaAirVChainGetFactLoop(vn, "kind", valtbl, blocks, new Map(), 0n);
      if ((kf === null)) {
        return null;
      } else {
        return al_str(tail(kf));
      }
    }
  }
}

/** Test whether a value statically known to have kind `known` (or nil if unknown) can possibly match `target`. */
export function xaAirH2lKindMayBeP(known: unknown, target: unknown): unknown {
  if ((known === null)) {
    return true;
  } else {
    const kk = xaAirH2lNormKind(known);
    const tk = xaAirH2lNormKind(target);
    if (al_equal(kk, tk)) {
      return true;
    } else if (al_equal(tk, "vec")) {
      return (al_equal(kk, "raw-f64-struct") || al_equal(kk, "raw-i64-struct"));
    } else if ((al_equal(tk, "raw-f64-struct") || al_equal(tk, "raw-i64-struct"))) {
      return al_equal(kk, "vec");
    } else if (al_equal(tk, "pair")) {
      return al_equal(kk, "list");
    } else if (al_equal(tk, "nil")) {
      return al_equal(kk, "list");
    } else if (al_equal(tk, "list")) {
      return (al_equal(kk, "pair") || al_equal(kk, "nil"));
    } else if (al_equal(tk, "number")) {
      return (al_equal(kk, "fix") || (al_equal(kk, "bigint") || al_equal(kk, "f64")));
    } else if ((al_equal(tk, "fix") || al_equal(tk, "bigint") || al_equal(tk, "f64"))) {
      return al_equal(kk, "number");
    } else {
      return null;
    }
  }
}

/** Test whether `op` can possibly have runtime kind `target`, avoiding dead tagged loads on conflicting `(kind ...)` facts. */
export function xaAirH2lOpMayBeKindP(op: unknown, kindMap: unknown, valtbl: unknown, blocks: unknown, target: unknown): unknown {
  return xaAirH2lKindMayBeP(xaAirH2lOpKnownKind(op, kindMap, valtbl, blocks), target);
}

/**
 * Infer the static runtime kind produced by an AIR-H instruction from its facts, opcode, constant
 * payload, or runtime callee.
 */
export function xaAirH2lInstKind(op: unknown, args: unknown, facts: unknown, kindMap: unknown, dataMap: unknown): unknown {
  const fk = xaAirH2lExtractFactKind(facts);
  if ((!(fk === null))) {
    return fk;
  } else if (al_equal(op, "h.const")) {
    if ((args === null)) {
      return null;
    } else {
      const tg = xaAirVOpTag(head(args));
      if (al_eq(tg, sym("imm-i"))) {
        return "fix";
      } else if (al_eq(tg, sym("imm-nil"))) {
        return "nil";
      } else if (al_eq(tg, sym("imm-sym"))) {
        return "symbol";
      } else if (al_eq(tg, sym("imm-str"))) {
        return "string";
      } else if (al_eq(tg, sym("imm-data"))) {
        return xaSbGetVal(al_str(xaAirVOpArg1(head(args))), dataMap);
      } else {
        return null;
      }
    }
  } else if (al_equal(op, "l.fix.word")) {
    return "fix";
  } else if (al_truthy(stringEqAt(op, 0n, "l."))) {
    return null;
  } else if (al_equal(op, "h.refine")) {
    const f1 = (pairp(tail(args)) ? xaAirVOpArg1(nth(1n, args)) : null);
    const rk = ((f1 === null) ? null : xaAirH2lExtractFactKind([f1]));
    if ((!(rk === null))) {
      return rk;
    } else if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var")))) {
      return xaSbGetVal(xaAirVOpArg1(head(args)), kindMap);
    } else {
      return null;
    }
  } else if (al_equal(op, "h.check")) {
    if (pairp(args)) {
      return al_str(xaAirVOpArg1(head(args)));
    } else {
      return null;
    }
  } else if (al_equal(op, "h.cons")) {
    return "pair";
  } else if (al_equal(op, "h.vec.new")) {
    return "vec";
  } else if (al_equal(op, "h.f64.box")) {
    return "f64";
  } else if ((al_equal(op, "h.map.put") || al_equal(op, "h.map.put.reuse"))) {
    return "map";
  } else if (((al_truthy(stringEqAt(op, 0n, "h.fx.")) &&
      ((!(xaAirH2lFxBinLOp(op) === null)) ||
        al_equal(op, "h.fx.mul") ||
        al_equal(op, "h.fx.shl") ||
        al_equal(op, "h.fx.shr") ||
        al_equal(op, "h.fx.div") ||
        al_equal(op, "h.fx.mod"))) ||
    al_equal(op, "h.vec.len") ||
    al_equal(op, "h.str.len") ||
    al_equal(op, "h.str.byte"))) {
    return "fix";
  } else if (al_equal(op, "call.rt")) {
    const rtn = (
      (pairp(args) && al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))
        ? al_str(xaAirVOpArg1(nth(0n, args)))
        : null
    );
    if ((al_equal(rtn, "rt_b_f64_add") ||
      al_equal(rtn, "rt_b_f64_sub") ||
      al_equal(rtn, "rt_b_f64_mul") ||
      al_equal(rtn, "rt_b_f64_div") ||
      al_equal(rtn, "rt_b_f64_sqrt") ||
      al_equal(rtn, "rt_b_f64"))) {
      return "f64";
    } else if ((al_equal(rtn, "rt_b_make_map") ||
      al_equal(rtn, "rt_b_map_put") ||
      al_equal(rtn, "rt_fbip_map_put") ||
      al_equal(rtn, "rt_b_map_from_pairs") ||
      al_equal(rtn, "rt_b_map_merge") ||
      al_equal(rtn, "rt_b_map_del"))) {
      return "map";
    } else if ((al_equal(rtn, "rt_b_sym") ||
      al_equal(rtn, "rt_b_string_to_symbol") ||
      al_equal(rtn, "rt_str_range_to_sym"))) {
      return "symbol";
    } else if ((al_equal(rtn, "rt_b_f64_to_str") ||
      al_equal(rtn, "rt_b_str") ||
      al_equal(rtn, "rt_str_append2") ||
      al_equal(rtn, "rt_b_string_append") ||
      al_equal(rtn, "rt_b_number_to_string") ||
      al_equal(rtn, "rt_b_symbol_to_string") ||
      al_equal(rtn, "rt_b_mmap_file") ||
      al_equal(rtn, "rt_b_read_file") ||
      al_equal(rtn, "rt_b_bytes_concat") ||
      al_equal(rtn, "rt_b_strbuf_to_str"))) {
      return "string";
    } else if ((al_equal(rtn, "rt_b_vec") || al_equal(rtn, "rt_b_vec_set") || al_equal(rtn, "rt_fbip_vec_set"))) {
      return "vec";
    } else if ((al_equal(rtn, "rt_b_f64_vec_ref") ||
      (al_equal(rtn, "rt_b_at") &&
        (xaListLen(args) === 3n) &&
        al_truthy(xaAirH2lOpIsKindP(nth(1n, args), kindMap, "f64-vec"))))) {
      return "f64";
    } else if (al_equal(rtn, "rt_b_future")) {
      return "future";
    } else if ((al_equal(rtn, "rt_b_len") ||
      al_equal(rtn, "rt_b_length") ||
      al_equal(rtn, "rt_b_i64_vec_len") ||
      al_equal(rtn, "rt_b_f64_vec_len") ||
      al_equal(rtn, "rt_b_vec_len") ||
      al_equal(rtn, "rt_b_string_length") ||
      al_equal(rtn, "rt_b_bytes_skip_ws") ||
      al_equal(rtn, "rt_b_bytes_scan_atom") ||
      al_equal(rtn, "rt_b_bytes_find_byte") ||
      al_equal(rtn, "rt_b_bytes_u32_at") ||
      al_equal(rtn, "rt_b_bytes_find_byte_in") ||
      al_equal(rtn, "rt_b_bytes_find_json_special") ||
      al_equal(rtn, "rt_b_bytes_skip_json_ws") ||
      al_equal(rtn, "rt_b_strbuf_len"))) {
      return "fix";
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True when an `h.refine` re-proves a heap kind contradicting the static kind its input already carries, so
 * collapsing the refinement into that input would strip the justification a guarded header or field read at a
 * negative offset needs to pass `xa-air-verify-mod` on the AIR-L module. Such a refinement is lowered as a
 * real AIR-L instruction (both backend kits emit it as a move) instead of being substituted away.
 */
export function xaAirH2lRefineNarrowsP(args: unknown, kindMap: unknown): unknown {
  if (((!pairp(args)) || (!pairp(tail(args))) || (!(al_eq(xaAirVOpTag(head(args)), sym("var")))))) {
    return null;
  } else {
    const f1 = xaAirVOpArg1(nth(1n, args));
    const rk = ((f1 === null) ? null : xaAirH2lExtractFactKind([f1]));
    const pk = xaSbGetVal(xaAirVOpArg1(head(args)), kindMap);
    return (al_bool((!(rk === null))) && (al_bool((!(pk === null))) && al_bool((!(al_equal(rk, pk))))));
  }
}

/** Seed the kind map from function and block parameter facts, in lowering order. */
// local
function xaAirH2lSeedParams(ps: unknown, kindMap: unknown): unknown {
  if ((ps === null)) {
    return kindMap;
  } else {
    const p = head(ps);
    const pk = xaAirH2lExtractFactKind(nth(2n, p));
    return xaAirH2lSeedParams(tail(ps), ((pk === null) ? kindMap : mapPut(kindMap, head(p), pk)));
  }
}

/** Keep function-signature names reserved even in parsed AIR where only block parameters are indexed. */
// local
function xaAirH2lReserveParams(ps: unknown, used: unknown): unknown {
  if ((ps === null)) {
    return used;
  } else {
    const name = head(head(ps));
    return xaAirH2lReserveParams(tail(ps), (used.has(name) ? used : xaSbPut(name, true, used)));
  }
}

/** Shortlist box producers before edge kind propagation. An immediate runtime callee cannot change under SSA substitution. */
// local
function xaAirH2lF64SiteP(op: unknown, args: unknown): unknown {
  return (
    al_equal(op, "h.f64.box")
      ? true
      : (
        al_equal(op, "call.rt")
          ? (
            pairp(args)
              ? (
                al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))
                  ? (() => {
                    const callee = al_str(xaAirVOpArg1(head(args)));
                    return (al_equal(callee, "rt_b_at") ? true : stringEqAt(callee, 0n, "rt_b_f64"));
                  })()
                  : null
              )
              : null
          )
          : null
      )
  );
}

/**
 * Seed a block's aliases and kinds, and collect only potential box producers and raw unbox definitions.
 * Candidate classification waits until edge kinds and vector-read substitutions are complete.
 */
// local
function xaAirH2lSeedInsts(insts: unknown, i: unknown, n: unknown, b: unknown, subst: unknown, kindMap: unknown, sites: unknown, localf: unknown, dataMap: unknown): unknown {
  if ((i >= n)) {
    return [subst, kindMap, sites, localf];
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    if (((dsts === null) || (!(tail(dsts) === null)))) {
      return xaAirH2lSeedInsts(insts, al_wrap((i + 1n)), n, b, subst, kindMap, sites, localf, dataMap);
    } else {
      const dnm = head(head(dsts));
      const op0 = xaAirInstOp(ins);
      const op = (stringp(op0) ? op0 : al_str(op0));
      const args = xaAirInstArgs(ins);
      const ns = ((al_equal(op, "h.refine") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var"))) ? (
        al_truthy(xaAirH2lRefineNarrowsP(args, kindMap))
          ? subst
          : mapPut(subst, dnm, xaAirVOpArg1(head(args)))
      ) : ((al_equal(op, "h.check") && pairp(tail(args)) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))) ? mapPut(subst, dnm, xaAirVOpArg1(nth(1n, args))) : subst));
      const ik = xaAirH2lInstKind(op, args, xaAirInstFacts(ins), kindMap, dataMap);
      const nkm = ((ik === null) ? kindMap : mapPut(kindMap, dnm, ik));
      const nl = (al_equal(op, "h.f64.unbox") ? mapPut(localf, dnm, b) : localf);
      const nsites = (al_truthy(xaAirH2lF64SiteP(op, args)) ? cons(cons(b, ins), sites) : sites);
      return xaAirH2lSeedInsts(insts, al_wrap((i + 1n)), n, b, ns, nkm, nsites, nl, dataMap);
    }
  }
}

/** Seed H-to-L metadata in block order, reusing the AIR function's existing name indices for fresh-name checks. */
// local
function xaAirH2lSeedBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, kindMap: unknown, sites: unknown, localf: unknown, dataMap: unknown): unknown {
  if ((b >= nb)) {
    return [subst, kindMap, sites, localf];
  } else {
    const blk = al_vec_ref(blocks, b);
    const km = xaAirH2lSeedParams(xaAirBlkParams(blk), kindMap);
    const insts = xaAirBlkInsts(blk);
    const r = xaAirH2lSeedInsts(insts, 0n, al_len(insts), b, subst, km, sites, localf, dataMap);
    return xaAirH2lSeedBlks(blocks, al_wrap((b + 1n)), nb, head(r), nth(1n, r), nth(2n, r), nth(3n, r), dataMap);
  }
}

/**
 * Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
 * arguments to target block parameters.
 */
export function xaAirH2lPropParamKinds(params: unknown, args: unknown, kindMap: unknown): unknown {
  if (((params === null) || (args === null))) {
    return kindMap;
  } else {
    const pnm = nth(0n, head(params));
    const a = head(args);
    const ak = (al_eq(xaAirVOpTag(a), sym("imm-i")) ? "fix" : (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), kindMap) : null));
    const nkm = (((!(ak === null)) && (xaSbHasP(pnm, kindMap) === null)) ? xaSbPut(pnm, ak, kindMap) : kindMap);
    return xaAirH2lPropParamKinds(tail(params), tail(args), nkm);
  }
}

/** Propagate kinds along a non-handler block's only forward edge. Instruction-level targets may have extra edges. */
// local
function xaAirH2lPropSinglePred(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, kindMap: unknown): unknown {
  if ((b >= nb)) {
    return kindMap;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ps = xaAirBlkParams(blk);
    const bname = xaAirBlkName(blk);
    const edges = (pairp(ps) ? emap.get(bname) : null);
    const edge = ((pairp(edges) && (tail(edges) === null)) ? head(edges) : null);
    const nkm = (
      (pairp(edge) &&
        (head(edge) < b) &&
        (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
        (!irefs.has(bname)) &&
        (xaListLen(ps) === xaListLen(tail(edge))))
        ? xaAirH2lPropParamKinds(ps, tail(edge), kindMap)
        : kindMap
    );
    return xaAirH2lPropSinglePred(blocks, al_wrap((b + 1n)), nb, emap, irefs, nkm);
  }
}

/** Record terminator edges as target -> list of (source index . arguments), including repeated switch targets. */
// local
function xaAirH2lRecEdgeArgs(ops: unknown, b: unknown, emap: unknown): unknown {
  if ((ops === null)) {
    return emap;
  } else {
    const opnd = head(ops);
    if (al_eq(xaAirVOpTag(opnd), sym("blk-ref"))) {
      const tname = nth(1n, opnd);
      return xaAirH2lRecEdgeArgs(tail(ops), b, mapPut(emap, tname, cons(cons(b, nth(2n, opnd)), emap.get(tname))));
    } else if ((pairp(opnd) && al_eq(head(opnd), sym("sw-arm")))) {
      return xaAirH2lRecEdgeArgs(cons(nth(2n, opnd), tail(ops)), b, emap);
    } else {
      return xaAirH2lRecEdgeArgs(tail(ops), b, emap);
    }
  }
}

/**
 * Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
 * handlers, h.case arms) to `acc`.
 */
export function xaAirH2lMarkInstBlkrefs(ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    const tag = (pairp(o) ? head(o) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirH2lMarkInstBlkrefs(tail(ops), xaSbPut(head(tail(o)), true, acc));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirH2lMarkInstBlkrefs(cons(nth(2n, o), tail(ops)), acc);
    } else {
      return xaAirH2lMarkInstBlkrefs(tail(ops), acc);
    }
  }
}

/**
 * Collect instruction-level edges, region barriers and vector-shape eligibility in one walk.
 * Once an instruction names a block or opens/closes a region, vector analysis is disabled.
 */
// local
function xaAirH2lScanInstMeta(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, blocks: unknown, irefs: unknown, region: unknown, cls: unknown): unknown {
  if ((i >= n)) {
    return [irefs, region, cls];
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    const nextRefs = xaAirH2lMarkInstBlkrefs(args, irefs);
    const nextRegion = (
      al_truthy(region)
        ? region
        : (
          al_equal(op, "h.arena.enter") ||
          (
            al_equal(op, "h.arena.exit") ||
            (al_equal(op, "h.catch.enter") || al_equal(op, "h.catch.exit"))
          )
        )
    );
    const nextCls = ((al_truthy(nextRegion) || (!(nextRefs === null))) ? sym("none") : (al_eq(cls, sym("fbip")) ? cls : (al_truthy(xaAirH2lVsFbipP(op, args)) ? sym("fbip") : ((al_eq(cls, sym("none")) && (!(xaAirH2lVsDesc(op, ins, subst, valtbl, blocks) === null))) ? sym("ok") : cls))));
    return xaAirH2lScanInstMeta(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, nextRefs, nextRegion, nextCls);
  }
}

/** Compute ((terminator edges . instruction edges) region? vector-class) for one AIR-H function. */
// local
function xaAirH2lScanMeta(blocks: unknown, b: unknown, nb: unknown, subst: unknown, valtbl: unknown, emap: unknown, irefs: unknown, region: unknown, cls: unknown): unknown {
  if ((b >= nb)) {
    return [cons(emap, ((irefs === null) ? new Map() : irefs)), region, cls];
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const insts = xaAirBlkInsts(blk);
    const nemap = ((term === null) ? emap : xaAirH2lRecEdgeArgs(xaAirTermArgs(term), b, emap));
    const meta = xaAirH2lScanInstMeta(insts, 0n, al_len(insts), subst, valtbl, blocks, irefs, (al_truthy(region) ? region : xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")), cls);
    return xaAirH2lScanMeta(blocks, al_wrap((b + 1n)), nb, subst, valtbl, nemap, head(meta), nth(1n, meta), nth(2n, meta));
  }
}

/** True iff every recorded edge passes exactly np arguments. */
export function xaAirH2lMpEdgesArityP(edges: unknown, np: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else if ((xaListLen(tail(head(edges))) === np)) {
    return xaAirH2lMpEdgesArityP(tail(edges), np);
  } else {
    return null;
  }
}

/**
 * Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
 * that no instruction operand names and whose recorded edges all pass one argument per param.
 */
export function xaAirH2lMpCands(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    const edges = xaSbGetVal(bname, emap);
    const ok = (
      pairp(ps)
        ? (
          pairp(edges)
            ? (
              (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"))))
                ? ((xaSbGetVal(bname, irefs) === null) ? xaAirH2lMpEdgesArityP(edges, xaListLen(ps)) : null)
                : null
            )
            : null
        )
        : null
    );
    return xaAirH2lMpCands(blocks, al_wrap((b + 1n)), nb, emap, irefs, (al_truthy(ok) ? cons([bname, ps, edges], acc) : acc));
  }
}

/** Add the val-typed params of one candidate block that have no kind yet to the candidate set. */
export function xaAirH2lMpCsetParams(ps: unknown, kindMap: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pnm = nth(0n, head(ps));
    return xaAirH2lMpCsetParams(tail(ps), kindMap, (
      (al_truthy(xaSbHasP(pnm, kindMap)) || (!(al_equal(al_str(nth(1n, head(ps))), "val"))))
        ? acc
        : xaSbPut(pnm, true, acc)
    ));
  }
}

/** Set of all not-yet-kinded params of the candidate blocks. */
export function xaAirH2lMpCset(cands: unknown, kindMap: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return acc;
  } else {
    return xaAirH2lMpCset(tail(cands), kindMap, xaAirH2lMpCsetParams(nth(1n, head(cands)), kindMap, acc));
  }
}

/**
 * Canonical name of a kind that edge-based param inference propagates (fixnums, the list family, the vector family,
 * strings, symbols, maps and typed vectors; the `str`/`sym` kind aliases of `h.check` canonicalize), else nil. Boxed
 * `f64` stays out: an `f64` param kind selects the unboxed-loop rewrite.
 */
export function xaAirH2lMpKind(k: unknown): unknown {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if ((al_equal(k, "fix") ||
    al_equal(k, "pair") ||
    al_equal(k, "nil") ||
    al_equal(k, "list") ||
    al_equal(k, "vec") ||
    al_equal(k, "struct") ||
    al_equal(k, "raw-f64-struct") ||
    al_equal(k, "raw-i64-struct") ||
    al_equal(k, "string") ||
    al_equal(k, "symbol") ||
    al_equal(k, "map") ||
    al_equal(k, "future") ||
    al_equal(k, "i64-vec") ||
    al_equal(k, "f64-vec") ||
    al_equal(k, "f32-vec") ||
    al_equal(k, "i32-vec") ||
    al_equal(k, "u8-vec"))) {
    return k;
  } else {
    return null;
  }
}

/** True for the members of the list family (`pair`, `nil`, `list`). */
export function xaAirH2lMpListFamP(k: unknown): unknown {
  return (al_equal(k, "pair") || (al_equal(k, "nil") || al_equal(k, "list")));
}

/** True for the members of the vector family (every one a tag-5 object with subtag 104, 120 or 152). */
export function xaAirH2lMpVecFamP(k: unknown): unknown {
  return (
    al_equal(k, "vec") ||
    (al_equal(k, "struct") || (al_equal(k, "raw-f64-struct") || al_equal(k, "raw-i64-struct")))
  );
}

/**
 * Kind of one edge argument under the current assumption: a propagated kind (`xa-air-h2l-mp-kind`; fixnum literals
 * count as "fix"), 'top (undecided candidate param) or 'none.
 */
export function xaAirH2lMpArgKind(a: unknown, kindMap: unknown, cset: unknown, pk: unknown): unknown {
  const tg = xaAirVOpTag(a);
  if (al_eq(tg, sym("imm-i"))) {
    if (al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a)))) {
      return "fix";
    } else {
      return sym("none");
    }
  } else if (al_eq(tg, sym("imm-nil"))) {
    return "nil";
  } else if (al_eq(tg, sym("var"))) {
    const vn = xaAirVOpArg1(a);
    const k = xaSbGetVal(vn, kindMap);
    if ((!(k === null))) {
      const ck = xaAirH2lMpKind(k);
      if ((ck === null)) {
        return sym("none");
      } else {
        return ck;
      }
    } else if (al_truthy(xaSbHasP(vn, pk))) {
      return xaSbGetVal(vn, pk);
    } else if (al_truthy(xaSbHasP(vn, cset))) {
      return sym("top");
    } else {
      return sym("none");
    }
  } else {
    return sym("none");
  }
}

/**
 * Lattice join of edge kinds: 'top is the identity, 'none absorbs, equal kinds stay, two members of the list or vector
 * family widen to `list` or `vec`, and any other pair is 'none.
 */
export function xaAirH2lMpMeet(acc: unknown, k: unknown): unknown {
  if (al_eq(k, sym("top"))) {
    return acc;
  } else if (al_eq(acc, sym("top"))) {
    return k;
  } else if ((al_eq(acc, sym("none")) || al_eq(k, sym("none")))) {
    return sym("none");
  } else if (al_equal(acc, k)) {
    return acc;
  } else if ((al_truthy(xaAirH2lMpListFamP(acc)) && al_truthy(xaAirH2lMpListFamP(k)))) {
    return "list";
  } else if ((al_truthy(xaAirH2lMpVecFamP(acc)) && al_truthy(xaAirH2lMpVecFamP(k)))) {
    return "vec";
  } else {
    return sym("none");
  }
}

/** Meet of argument j over every edge. */
export function xaAirH2lMpEdgesMeet(edges: unknown, j: unknown, kindMap: unknown, cset: unknown, pk: unknown, acc: unknown): unknown {
  if (((edges === null) || al_eq(acc, sym("none")))) {
    return acc;
  } else {
    return xaAirH2lMpEdgesMeet(tail(edges), j, kindMap, cset, pk, xaAirH2lMpMeet(acc, xaAirH2lMpArgKind(nth(j, tail(head(edges))), kindMap, cset, pk)));
  }
}

/**
 * Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> family
 * kind -> none).
 */
export function xaAirH2lMpUpdateParams(ps: unknown, j: unknown, edges: unknown, kindMap: unknown, cset: unknown, pk: unknown, changed: unknown): unknown {
  if ((ps === null)) {
    return cons(pk, changed);
  } else {
    const pnm = nth(0n, head(ps));
    if ((!(al_truthy(xaSbHasP(pnm, cset))))) {
      return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, pk, changed);
    } else {
      const cur = (al_truthy(xaSbHasP(pnm, pk)) ? xaSbGetVal(pnm, pk) : sym("top"));
      const nk = xaAirH2lMpEdgesMeet(edges, j, kindMap, cset, pk, sym("top"));
      if ((al_eq(nk, sym("top")) || al_equal(nk, cur))) {
        return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, pk, changed);
      } else {
        return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, xaSbPut(pnm, nk, pk), true);
      }
    }
  }
}

/** One pass over all candidate blocks; returns (pk . changed). */
export function xaAirH2lMpPass(cands: unknown, kindMap: unknown, cset: unknown, pk: unknown, changed: unknown): unknown {
  if ((cands === null)) {
    return cons(pk, changed);
  } else {
    const c = head(cands);
    const r = xaAirH2lMpUpdateParams(nth(1n, c), 0n, nth(2n, c), kindMap, cset, pk, changed);
    return xaAirH2lMpPass(tail(cands), kindMap, cset, head(r), tail(r));
  }
}

/** Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing. */
export function xaAirH2lMpFix(cands: unknown, kindMap: unknown, cset: unknown, pk: unknown, iters: unknown): unknown {
  const r = xaAirH2lMpPass(cands, kindMap, cset, pk, null);
  if ((tail(r) === null)) {
    return head(r);
  } else if ((iters <= 0n)) {
    return new Map();
  } else {
    return xaAirH2lMpFix(cands, kindMap, cset, head(r), al_wrap((iters - 1n)));
  }
}

/** Copy the params that settled on a concrete kind into the kind map. */
export function xaAirH2lMpMerge(ks: unknown, pk: unknown, kindMap: unknown): unknown {
  if ((ks === null)) {
    return kindMap;
  } else {
    const k = xaSbGetVal(head(ks), pk);
    return xaAirH2lMpMerge(tail(ks), pk, (stringp(k) ? xaSbPut(head(ks), k, kindMap) : kindMap));
  }
}

/**
 * Edge-based kinds for params of multi-predecessor blocks (loop headers, joins): a param gets the join of the kinds
 * every incoming terminator edge passes, with params passed around a cycle optimistically assumed to agree until some
 * edge disagrees (`sc` is the edge pair from xa-air-h2l-scan-meta). Lets h2l drop tag checks on loop-carried typed counters,
 * accumulators and lists (a `list` param tested non-nil is a pair).
 */
export function xaAirH2lPropMultiPred(blocks: unknown, nb: unknown, sc: unknown, kindMap: unknown): unknown {
  const cands = xaAirH2lMpCands(blocks, 1n, nb, head(sc), tail(sc), null);
  const cset = xaAirH2lMpCset(cands, kindMap, new Map());
  if ((al_len(cset) === 0n)) {
    return kindMap;
  } else {
    const pk = xaAirH2lMpFix(cands, kindMap, cset, new Map(), al_wrap((al_wrap((3n * al_len(cset))) + 3n)));
    return xaAirH2lMpMerge(mapKeys(pk), pk, kindMap);
  }
}

/** Chase the `h.refine`/`h.check` substitution map up to 64 hops to find the underlying SSA value name. */
export function xaAirH2lResolveVar(vn: unknown, subst: unknown, steps: unknown): unknown {
  if ((steps >= 64n)) {
    return vn;
  } else {
    const nv = xaSbGetVal(vn, subst);
    if ((nv === null)) {
      return vn;
    } else {
      return xaAirH2lResolveVar(nv, subst, al_wrap((steps + 1n)));
    }
  }
}

/** Rewrite SSA variable arguments inside a `blk-ref` operand through the substitution map. */
export function xaAirH2lSubstBlkref(opnd: unknown, subst: unknown): unknown {
  if ((pairp(opnd) && al_eq(head(opnd), sym("blk-ref")))) {
    const args = nth(2n, opnd);
    const next = xaAirH2lSubstOps(args, subst);
    if (al_eq(args, next)) {
      return opnd;
    } else {
      return [sym("blk-ref"), nth(1n, opnd), next];
    }
  } else {
    return opnd;
  }
}

/** Rewrite a single AIR operand, keeping the original record when an alias does not change it. */
export function xaAirH2lSubstOp(opnd: unknown, subst: unknown): unknown {
  if ((!pairp(opnd))) {
    return opnd;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("var"))) {
      const v = head(tail(opnd));
      const root = xaAirH2lResolveVar(v, subst, 0n);
      if (al_eq(v, root)) {
        return opnd;
      } else {
        return [sym("var"), root];
      }
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirH2lSubstBlkref(opnd, subst);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const ref = nth(2n, opnd);
      const next = xaAirH2lSubstBlkref(ref, subst);
      if (al_eq(ref, next)) {
        return opnd;
      } else {
        return [sym("sw-arm"), nth(1n, opnd), next];
      }
    } else {
      return opnd;
    }
  }
}

/** Copy the checked prefix only after finding a changed operand. */
// local
function xaAirH2lSubstPrefix(ops: unknown, stop: unknown, acc: unknown): unknown {
  if (al_eq(ops, stop)) {
    return acc;
  } else {
    return xaAirH2lSubstPrefix(tail(ops), stop, cons(head(ops), acc));
  }
}

/** Rewrite the suffix once the first alias is found. */
// local
function xaAirH2lSubstTail(ops: unknown, subst: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirH2lSubstTail(tail(ops), subst, cons(xaAirH2lSubstOp(head(ops), subst), acc));
  }
}

/** Find the first changed operand, returning the input list without allocation if nothing changes. */
// local
function xaAirH2lSubstScan(ops: unknown, orig: unknown, subst: unknown): unknown {
  if ((ops === null)) {
    return orig;
  } else {
    const next = xaAirH2lSubstOp(head(ops), subst);
    if (al_eq(next, head(ops))) {
      return xaAirH2lSubstScan(tail(ops), orig, subst);
    } else {
      return xaAirH2lSubstTail(tail(ops), subst, cons(next, xaAirH2lSubstPrefix(orig, ops, null)));
    }
  }
}

/** Reuse the original operand list unless the refine/check map actually rewrites it. */
export function xaAirH2lSubstOps(ops: unknown, subst: unknown): unknown {
  if (((ops === null) || (al_len(subst) === 0n))) {
    return ops;
  } else {
    return xaAirH2lSubstScan(ops, ops, subst);
  }
}

/**
 * Kind classification for h.is / h.check
 * Classify an AIR kind name into its low-level representation test: exact word (`nil`), 3-bit low tag,
 * heap header subtag list, `list`, or `number`.
 */
export function xaAirH2lKindSpec(k: unknown): unknown {
  if (al_equal(k, "nil")) {
    return cons(sym("word"), 7n);
  } else if (al_equal(k, "fix")) {
    return cons(sym("tag"), 0n);
  } else if (al_equal(k, "pair")) {
    return cons(sym("tag"), 1n);
  } else if ((al_equal(k, "string") || al_equal(k, "str"))) {
    return cons(sym("tag"), 2n);
  } else if ((al_equal(k, "symbol") || al_equal(k, "sym"))) {
    return cons(sym("tag"), 3n);
  } else if ((al_equal(k, "closure") || al_equal(k, "clo"))) {
    return cons(sym("tag"), 4n);
  } else if (al_equal(k, "bigint")) {
    return cons(sym("tag"), 6n);
  } else if (al_equal(k, "number")) {
    return cons(sym("number"), null);
  } else if (al_equal(k, "list")) {
    return cons(sym("list"), null);
  } else if (al_equal(k, "cell")) {
    return cons(sym("subtags"), [40n]);
  } else if (al_equal(k, "f64-vec")) {
    return cons(sym("subtags"), [56n]);
  } else if (al_equal(k, "pid")) {
    return cons(sym("subtags"), [72n]);
  } else if (al_equal(k, "f32-vec")) {
    return cons(sym("subtags"), [88n]);
  } else if ((al_equal(k, "vec") || al_equal(k, "struct"))) {
    return cons(sym("subtags"), [104n, 120n, 152n]);
  } else if (al_equal(k, "raw-f64-struct")) {
    return cons(sym("subtags"), [120n]);
  } else if (al_equal(k, "i64-vec")) {
    return cons(sym("subtags"), [136n]);
  } else if (al_equal(k, "raw-i64-struct")) {
    return cons(sym("subtags"), [152n]);
  } else if (al_equal(k, "map")) {
    return cons(sym("subtags"), [168n]);
  } else if (al_equal(k, "future")) {
    return cons(sym("subtags"), [176n]);
  } else if (al_equal(k, "i32-vec")) {
    return cons(sym("subtags"), [184n]);
  } else if (al_equal(k, "slice")) {
    return cons(sym("subtags"), [200n]);
  } else if (al_equal(k, "strbuf")) {
    return cons(sym("subtags"), [208n]);
  } else if (al_equal(k, "f64")) {
    return cons(sym("subtags"), [216n]);
  } else if (al_equal(k, "hnode")) {
    return cons(sym("subtags"), [232n]);
  } else if (al_equal(k, "u8-vec")) {
    return cons(sym("subtags"), [248n]);
  } else {
    return null;
  }
}

/**
 * Refine a value on the edge where its 3-bit pointer tag was just proven to be 5, so the header read at `-5`
 * stays inside the window `xa-air-verify-mod` checks even when the value still carries a disjoint static kind
 * fact. A union member guard reaches exactly that: `(or f64 str)` tests the `f64` subtag on a value the
 * compiler already knows is a string. Non-variable operands carry no facts and pass through unchanged.
 */
export function xaAirH2lRefineTag5(xOp: unknown, st: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(xOp), sym("var"))))) {
    return cons(xOp, st);
  } else {
    const rr = xaAirH2lEmitFresh("val", "h.refine", [xOp, [sym("imm-fact"), ["tag", 5n]]], st);
    return cons([sym("var"), head(rr)], tail(rr));
  }
}

/**
 * Emit a short-circuiting chain of `l.eq` branches checking an object's masked header subtag against one
 * or more valid subtag codes.
 */
export function xaAirH2lEmitSubtagLoop(subv: unknown, subtags: unknown, jblk: unknown, src: unknown, st: unknown): unknown {
  const st1 = head(subtags);
  const rem = tail(subtags);
  if ((rem === null)) {
    const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), st1]], st);
    const st2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(cr)], src), tail(cr));
    return st2;
  } else {
    const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), st1]], st);
    const brn = xaAirH2lFreshBlk(tail(cr));
    const nblk = head(brn);
    const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), jblk, [head(cr)], nblk, null, src), tail(brn));
    const __th_2 = xaAirH2lOpenBlk(nblk, null, null, __th_1);
    return xaAirH2lEmitSubtagLoop(subv, rem, jblk, src, __th_2);
  }
}

/**
 * Choose the destination `b1` SSA variable name for a multi-block `h.is` join block (reusing `dst-opt`
 * or allocating fresh).
 */
export function xaAirH2lEmitIsJoinRes(dstOpt: unknown, st: unknown): unknown {
  if ((dstOpt === null)) {
    return xaAirH2lFreshVal(st);
  } else {
    return cons(dstOpt, st);
  }
}

/** Lower an `h.is` / `h.check` runtime kind test into AIR-L low-tag, word, or tag-5 header subtag comparisons. */
export function xaAirH2lEmitIs(kind: unknown, xOp: unknown, dstOpt: unknown, st: unknown): unknown {
  const spec = xaAirH2lKindSpec(kind);
  const known = xaAirH2lOpKnownKind(xOp, xaAirH2lStKmap(st), null, null);
  const src = xaAirH2lStSrc(st);
  if (((spec === null) || (!(al_truthy(xaAirH2lKindMayBeP(known, kind)))))) {
    if ((dstOpt === null)) {
      return xaAirH2lEmitFresh("b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 1n]], st);
    } else {
      return cons(
        dstOpt,
        xaAirH2lEmitDst(dstOpt, "b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 1n]], null, st)
      );
    }
  } else if ((al_eq(head(spec), sym("number")) &&
    (al_equal(known, "fix") ||
      al_equal(known, "bigint") ||
      al_equal(known, "f64") ||
      al_equal(known, "number")))) {
    if ((dstOpt === null)) {
      return xaAirH2lEmitFresh("b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], st);
    } else {
      return cons(
        dstOpt,
        xaAirH2lEmitDst(dstOpt, "b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], null, st)
      );
    }
  } else {
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const wv = head(wr);
    const st1 = tail(wr);
    if (al_eq(head(spec), sym("word"))) {
      if ((dstOpt === null)) {
        return xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), tail(spec)]], st1);
      } else {
        return cons(
          dstOpt,
          xaAirH2lEmitDst(dstOpt, "b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), tail(spec)]], null, st1)
        );
      }
    } else if (al_eq(head(spec), sym("tag"))) {
      const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7n]], st1);
      const tv = head(tr);
      const st2 = tail(tr);
      if ((dstOpt === null)) {
        return xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tv], [sym("imm-i"), tail(spec)]], st2);
      } else {
        return cons(
          dstOpt,
          xaAirH2lEmitDst(dstOpt, "b1", "l.eq", [[sym("var"), tv], [sym("imm-i"), tail(spec)]], null, st2)
        );
      }
    } else if (al_eq(head(spec), sym("list"))) {
      const nr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), wv], [sym("imm-i"), 7n]], st1);
      const isNil = head(nr);
      const brp = xaAirH2lFreshBlk(tail(nr));
      const pblk = head(brp);
      const brj = xaAirH2lFreshBlk(tail(brp));
      const jblk = head(brj);
      const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(isNil, jblk, [isNil], pblk, null, src), tail(brj));
      const st3 = xaAirH2lOpenBlk(pblk, null, null, st2);
      const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7n]], st3);
      const pr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 1n]], tail(tr));
      const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(pr)], src), tail(pr));
      const rr = xaAirH2lEmitIsJoinRes(dstOpt, st4);
      const rv = head(rr);
      return cons(rv, xaAirH2lOpenBlk(jblk, [[rv, "b1", null]], null, tail(rr)));
    } else if (al_eq(head(spec), sym("subtags"))) {
      const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7n]], st1);
      const t5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 5n]], tail(tr));
      const isT5 = head(t5r);
      const brh = xaAirH2lFreshBlk(tail(t5r));
      const hblk = head(brh);
      const brj = xaAirH2lFreshBlk(tail(brh));
      const jblk = head(brj);
      const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(isT5, hblk, null, jblk, [isT5], src), tail(brj));
      const st3 = xaAirH2lOpenBlk(hblk, null, null, st2);
      const rfr = xaAirH2lRefineTag5(xOp, st3);
      const hr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], head(rfr), [sym("imm-i"), -5n]], tail(rfr));
      const sr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248n]], tail(hr));
      const st4 = xaAirH2lEmitSubtagLoop(head(sr), tail(spec), jblk, src, tail(sr));
      const rr = xaAirH2lEmitIsJoinRes(dstOpt, st4);
      const rv = head(rr);
      return cons(rv, xaAirH2lOpenBlk(jblk, [[rv, "b1", null]], null, tail(rr)));
    } else {
      const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), wv], [sym("imm-i"), 7n]], st1);
      const tg = head(tr);
      const fr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 0n]], tail(tr));
      const isFix = head(fr);
      const brb = xaAirH2lFreshBlk(tail(fr));
      const bblk = head(brb);
      const br5 = xaAirH2lFreshBlk(tail(brb));
      const t5blk = head(br5);
      const brh = xaAirH2lFreshBlk(tail(br5));
      const hblk = head(brh);
      const brj = xaAirH2lFreshBlk(tail(brh));
      const jblk = head(brj);
      const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(isFix, jblk, [isFix], bblk, null, src), tail(brj));
      const st3 = xaAirH2lOpenBlk(bblk, null, null, st2);
      const bir = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 6n]], st3);
      const st4 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bir), jblk, [head(bir)], t5blk, null, src), tail(bir));
      const st5 = xaAirH2lOpenBlk(t5blk, null, null, st4);
      const t5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 5n]], st5);
      const st6 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(t5r), hblk, null, jblk, [head(t5r)], src), tail(t5r));
      const st7 = xaAirH2lOpenBlk(hblk, null, null, st6);
      const rfr = xaAirH2lRefineTag5(xOp, st7);
      const hr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], head(rfr), [sym("imm-i"), -5n]], tail(rfr));
      const sr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248n]], tail(hr));
      const f64r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(sr)], [sym("imm-i"), 216n]], tail(sr));
      const st8 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(f64r)], src), tail(f64r));
      const rr = xaAirH2lEmitIsJoinRes(dstOpt, st8);
      const rv = head(rr);
      return cons(rv, xaAirH2lOpenBlk(jblk, [[rv, "b1", null]], null, tail(rr)));
    }
  }
}

/**
 * Constant fixnum, known-fixnum, and power-of-2 helpers
 * Resolve an SSA operand back to its compile-time 61-bit fixnum immediate `(t . n)` if defined by
 * `h.const`, else nil.
 */
export function xaAirH2lConstFixnum(opnd: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const ve = xaAirVValEntry(xaAirVOpArg1(opnd), valtbl);
    if ((ve === null)) {
      return null;
    } else {
      const defSite = tail(tail(tail(ve)));
      const defInst = tail(defSite);
      const op0 = head(tail(defInst));
      if ((!(al_equal((stringp(op0) ? op0 : al_str(op0)), "h.const")))) {
        return null;
      } else {
        const b = head(defSite);
        const i = head(defInst);
        if (((b >= 0n) && (i >= 0n))) {
          const blk = xaAirVBlkAt(blocks, b);
          const inst = xaAirVInstAt(xaAirBlkInsts(blk), i);
          const iargs = xaAirInstArgs(inst);
          if ((pairp(iargs) && al_eq(xaAirVOpTag(head(iargs)), sym("imm-i")))) {
            const n = xaAirVOpArg1(head(iargs));
            if ((numberp(n) && (!f64p(n)) && al_truthy(xaAirLFixnumFits(n)))) {
              return cons(true, n);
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
}

/**
 * Check whether an operand is statically known to hold a tagged fixnum via immediate, `fix` fact chain,
 * or `h.const`.
 */
export function xaAirH2lOpKnownFixP(opnd: unknown, valtbl: unknown, blocks: unknown): unknown {
  const tg = xaAirVOpTag(opnd);
  if (al_eq(tg, sym("imm-i"))) {
    return xaAirLFixnumFits(xaAirVOpArg1(opnd));
  } else if (al_eq(tg, sym("var"))) {
    const vn = xaAirVOpArg1(opnd);
    return al_or(
      xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, new Map(), 0n),
      () => al_bool((!(xaAirH2lConstFixnum(opnd, valtbl, blocks) === null)))
    );
  } else {
    return null;
  }
}

/**
 * Check whether an SSA operand is directly produced by `h.vec.new` (guaranteeing standard boxed vector
 * layout, subtag 104).
 */
export function xaAirH2lKnownVecNewP(opnd: unknown, valtbl: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(opnd), sym("var"))
      ? (() => {
        const ve = xaAirVValEntry(xaAirVOpArg1(opnd), valtbl);
        return (al_bool((!(ve === null))) && al_equal(al_str(nth(5n, ve)), "h.vec.new"));
      })()
      : null
  );
}

/** Repeatedly divide by 2 to find the exponent `k` (<= 59) of a power-of-two integer, or return -1. */
export function xaAirH2lPow2ExpLoop(n: unknown, k: bigint): bigint {
  if ((k > 59n)) {
    return -1n;
  } else if ((n === 1n)) {
    return k;
  } else if ((!(al_mod(n, 2n) === 0n))) {
    return -1n;
  } else {
    return xaAirH2lPow2ExpLoop(al_div(n, 2n), al_wrap((k + 1n)));
  }
}

/** Return `k >= 1` when `n` is a positive integer power of two (`2^k`), or -1 otherwise. */
export function xaAirH2lPow2Exp(n: unknown): bigint {
  if (((!numberp(n)) || f64p(n) || (n <= 1n))) {
    return -1n;
  } else {
    return xaAirH2lPow2ExpLoop(n, 0n);
  }
}

/** Compute `2^k` iteratively for building power-of-two modulo bitmasks. */
export function xaAirH2lPow2ValLoop(k: bigint, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirH2lPow2ValLoop(al_wrap((k - 1n)), (acc * 2n));
  }
}

/** Extract a tagged fixnum operand's 64-bit bit pattern (folded to `n * 8` when constant, or via `l.val.bits`). */
export function xaAirH2lFxUnbox(opnd: unknown, cnst: unknown, st: unknown): unknown {
  if ((!(cnst === null))) {
    return cons([sym("imm-i"), (tail(cnst) * 8n)], st);
  } else {
    const r = xaAirH2lEmitFresh("i64", "l.val.bits", [opnd], st);
    return cons([sym("var"), head(r)], tail(r));
  }
}

/** Emit the minimal low-3-bit tag-zero check covering only operands not statically proven to be fixnums. */
export function xaAirH2lFxTagCond(waOp: unknown, wbOp: unknown, aFix: unknown, bFix: unknown, st: unknown): unknown {
  if ((al_truthy(aFix) && al_truthy(bFix))) {
    return cons(null, st);
  } else if (al_truthy(aFix)) {
    const andr = xaAirH2lEmitFresh("i64", "l.and", [wbOp, [sym("imm-i"), 7n]], st);
    const okr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0n]], tail(andr));
    return cons(head(okr), tail(okr));
  } else if (al_truthy(bFix)) {
    const andr = xaAirH2lEmitFresh("i64", "l.and", [waOp, [sym("imm-i"), 7n]], st);
    const okr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0n]], tail(andr));
    return cons(head(okr), tail(okr));
  } else {
    const orr = xaAirH2lEmitFresh("i64", "l.or", [waOp, wbOp], st);
    const andr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(orr)], [sym("imm-i"), 7n]], tail(orr));
    const okr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0n]], tail(andr));
    return cons(head(okr), tail(okr));
  }
}

/**
 * Fixnum guard + op lowering for h.fx.*
 * Unbox two `h.fx.*` operands and emit a branch to an `int` type-trap block if either operand lacks a
 * static fixnum proof.
 */
export function xaAirH2lGuardFx2(aOp: unknown, bOp: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const ar = xaAirH2lFxUnbox(aOp, aConst, st);
  const waOp = head(ar);
  const br = xaAirH2lFxUnbox(bOp, bConst, tail(ar));
  const wbOp = head(br);
  const cr = xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, tail(br));
  const okV = head(cr);
  const st1 = tail(cr);
  if ((okV === null)) {
    return [waOp, wbOp, st1];
  } else {
    const bro = xaAirH2lFreshBlk(st1);
    const oblk = head(bro);
    const brt = xaAirH2lEnsureTypeTrapBlk("int", src, tail(bro));
    const tblk = head(brt);
    const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, oblk, null, tblk, null, src), tail(brt));
    const __th_2 = xaAirH2lFinishLocalTrapBlk("int", tblk, src, __th_1);
    const __th_3 = xaAirH2lOpenBlk(oblk, null, null, __th_2);
    return [waOp, wbOp, __th_3];
  }
}

/**
 * Map fixnum arithmetic/bitwise AIR-H opcodes whose tagged-word representations operate directly (`add`,
 * `sub`, `and`, `or`, `xor`) to AIR-L ops.
 */
export function xaAirH2lFxBinLOp(op: unknown): unknown {
  if (al_equal(op, "h.fx.add")) {
    return "l.add";
  } else if (al_equal(op, "h.fx.sub")) {
    return "l.sub";
  } else if (al_equal(op, "h.fx.and")) {
    return "l.and";
  } else if (al_equal(op, "h.fx.or")) {
    return "l.or";
  } else if (al_equal(op, "h.fx.xor")) {
    return "l.xor";
  } else {
    return null;
  }
}

/** Map fixnum comparison AIR-H opcodes (`h.fx.eq`/`lt`/`le`/`gt`/`ge`) to signed AIR-L integer comparisons. */
export function xaAirH2lFxCmpLOp(op: unknown): unknown {
  if (al_equal(op, "h.fx.eq")) {
    return "l.eq";
  } else if (al_equal(op, "h.fx.lt")) {
    return "l.lt";
  } else if (al_equal(op, "h.fx.le")) {
    return "l.le";
  } else if (al_equal(op, "h.fx.gt")) {
    return "l.gt";
  } else if (al_equal(op, "h.fx.ge")) {
    return "l.ge";
  } else {
    return null;
  }
}

/**
 * Emit strength-reduced floored division (`sar k` + mask `-8`) or modulo (`and (2^k - 1)*8`) on tagged
 * fixnum words for power-of-two divisors.
 */
export function xaAirH2lEmitPow2DivmodBody(isDiv: unknown, waOp: unknown, k: unknown, dstOpt: unknown, attrs: unknown, st: unknown): unknown {
  const rr = (
    al_truthy(isDiv)
      ? (() => {
        const sr = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), k]], st);
        return xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), -8n]], tail(sr));
      })()
      : (() => {
        const mask = ((xaAirH2lPow2ValLoop(k, 1n) - 1n) * 8n);
        return xaAirH2lEmitFresh("i64", "l.and", [waOp, [sym("imm-i"), mask]], st);
      })()
  );
  const fattrs = (al_truthy(xaAirVHasAttrP(attrs, "tag0")) ? attrs : cons(["tag0", true], attrs));
  if ((dstOpt === null)) {
    return xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(rr)]], fattrs, tail(rr));
  } else {
    return xaAirH2lEmitDst(dstOpt, "val", "l.fix.word", [[sym("var"), head(rr)]], fattrs, tail(rr));
  }
}

/**
 * Produce -1 when the truncated remainder must be adjusted for a variable divisor, else 0.
 * A fixnum remainder cannot be INT64_MIN: xor/sub can select rem or -rem before testing its sign.
 */
export function xaAirH2lFloorAdjustMask(rem: unknown, buOp: unknown, st: unknown): unknown {
  const sign = xaAirH2lEmitFresh("i64", "l.sar", [buOp, [sym("imm-i"), 63n]], st);
  const sop = [sym("var"), head(sign)];
  const flip = xaAirH2lEmitFresh("i64", "l.xor", [[sym("var"), rem], sop], tail(sign));
  const dir = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(flip)], sop], tail(flip));
  return xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(dir)], [sym("imm-i"), 63n]], tail(dir));
}

/**
 * Branch-free floor fix for a constant divisor d != 0: m = (d > 0 ? rem : -rem) >> 63 is -1 iff rem's sign opposes d
 * (|rem| < |d|, no overflow); the floored result is q + m or rem + (m & d). Returns (i64-var . st).
 */
export function xaAirH2lFloorAdjustConst(isDiv: unknown, q: unknown, rem: unknown, d: unknown, st: unknown): unknown {
  const tr = (
    (d > 0n)
      ? cons(rem, st)
      : xaAirH2lEmitFresh("i64", "l.sub", [[sym("imm-i"), 0n], [sym("var"), rem]], st)
  );
  const mr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(tr)], [sym("imm-i"), 63n]], tail(tr));
  if (al_truthy(isDiv)) {
    return xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), q], [sym("var"), head(mr)]], tail(mr));
  } else {
    const ar = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(mr)], [sym("imm-i"), d]], tail(mr));
    return xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), rem], [sym("var"), head(ar)]], tail(ar));
  }
}

/**
 * Lower general fixnum floored division or modulo using signed `l.sdiv`/`l.srem` with branchless
 * sign-mismatch floor adjustment.
 */
export function xaAirH2lEmitFlooredDivmodBody(isDiv: unknown, waOp: unknown, wbOp: unknown, aConst: unknown, bConst: unknown, dstOpt: unknown, attrs: unknown, st: unknown): unknown {
  const aur = (
    (!(aConst === null))
      ? cons([sym("imm-i"), tail(aConst)], st)
      : (() => {
        const r = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), 3n]], st);
        return cons([sym("var"), head(r)], tail(r));
      })()
  );
  const auOp = head(aur);
  const bur = (
    (!(bConst === null))
      ? cons([sym("imm-i"), tail(bConst)], tail(aur))
      : (() => {
        const r = xaAirH2lEmitFresh("i64", "l.sar", [wbOp, [sym("imm-i"), 3n]], tail(aur));
        return cons([sym("var"), head(r)], tail(r));
      })()
  );
  const buOp = head(bur);
  const qrr = (
    al_truthy(isDiv)
      ? (() => {
        const qr = xaAirH2lEmitFresh("i64", "l.sdiv", [auOp, buOp], tail(bur));
        const qv = head(qr);
        const pr = xaAirH2lEmitFresh("i64", "l.mul", [[sym("var"), qv], buOp], tail(qr));
        const rr = xaAirH2lEmitFresh("i64", "l.sub", [auOp, [sym("var"), head(pr)]], tail(pr));
        return [qv, head(rr), tail(rr)];
      })()
      : (() => {
        const rr = xaAirH2lEmitFresh("i64", "l.srem", [auOp, buOp], tail(bur));
        return [null, head(rr), tail(rr)];
      })()
  );
  const q = nth(0n, qrr);
  const rem = nth(1n, qrr);
  const selr = (
    ((!(bConst === null)) && (!(tail(bConst) === 0n)))
      ? xaAirH2lFloorAdjustConst(isDiv, q, rem, tail(bConst), nth(2n, qrr))
      : (() => {
        const mr = xaAirH2lFloorAdjustMask(rem, buOp, nth(2n, qrr));
        const mask = [sym("var"), head(mr)];
        if (al_truthy(isDiv)) {
          return xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), q], mask], tail(mr));
        } else {
          const ar = xaAirH2lEmitFresh("i64", "l.and", [mask, buOp], tail(mr));
          return xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), rem], [sym("var"), head(ar)]], tail(ar));
        }
      })()
  );
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(selr)], [sym("imm-i"), 3n]], tail(selr));
  const fattrs = (al_truthy(xaAirVHasAttrP(attrs, "tag0")) ? attrs : cons(["tag0", true], attrs));
  if ((dstOpt === null)) {
    return xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], fattrs, tail(shr));
  } else {
    return xaAirH2lEmitDst(dstOpt, "val", "l.fix.word", [[sym("var"), head(shr)]], fattrs, tail(shr));
  }
}

/**
 * Lower `h.fx.div`/`h.fx.mod` with a zero-divisor `div0` trap check (skipped for non-zero constants) and
 * power-of-two fast path.
 */
export function xaAirH2lEmitFxDivmod(isDiv: unknown, waOp: unknown, wbOp: unknown, aConst: unknown, bConst: unknown, dst: unknown, attrs: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const nb = ((bConst === null) ? null : tail(bConst));
  const p2k = ((nb === null) ? -1n : xaAirH2lPow2Exp(nb));
  const isPow2Fast = ((p2k >= 1n) ? (al_truthy(isDiv) ? isDiv : al_bool((p2k <= 28n))) : null);
  const stBody = (
    ((!(nb === null)) && (!(nb === 0n)))
      ? st
      : (() => {
        const nzr = xaAirH2lEmitFresh("b1", "l.ne", [wbOp, [sym("imm-i"), 0n]], st);
        const brd = xaAirH2lFreshBlk(tail(nzr));
        const dblk = head(brd);
        const br0 = xaAirH2lFreshBlk(tail(brd));
        const zblk = head(br0);
        const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nzr), dblk, null, zblk, null, src), tail(br0));
        const __th_2 = xaAirH2lEmitTrapBlk(zblk, "div0", src, __th_1);
        return xaAirH2lOpenBlk(dblk, null, null, __th_2);
      })()
  );
  if (al_truthy(isPow2Fast)) {
    return xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, dst, attrs, stBody);
  } else {
    return xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, dst, attrs, stBody);
  }
}

/** Split a positive integer into `(s . q)` with `n = 2^s * q` and `q` odd. */
export function xaAirH2lOddSplit(n: unknown, s: bigint): unknown {
  if ((al_mod(n, 2n) === 0n)) {
    return xaAirH2lOddSplit(al_div(n, 2n), al_wrap((s + 1n)));
  } else {
    return cons(s, n);
  }
}

/**
 * One Newton step `x * (2 - q*x) mod 2^64` per call (operands kept non-negative), doubling the correct low
 * bits of the inverse of odd `q`; the seed `q` is right to 3 bits, so 5 steps reach 64.
 */
export function xaAirH2lU64InvLoop(q: unknown, x: unknown, k: bigint): unknown {
  if ((k <= 0n)) {
    return x;
  } else {
    const w = 18446744073709551616n;
    const qx = al_mod((q * x), w);
    const f = al_mod(((w + 2n) - qx), w);
    return xaAirH2lU64InvLoop(q, al_mod((x * f), w), al_wrap((k - 1n)));
  }
}

/** The inverse of odd `q` modulo 2^64, in signed i64 form for an `imm-i` operand. */
export function xaAirH2lU64Inv(q: unknown): unknown {
  const x = xaAirH2lU64InvLoop(q, q, 5n);
  if ((x >= 9223372036854775808n)) {
    return (x - 18446744073709551616n);
  } else {
    return x;
  }
}

/**
 * `(x . d)` when operand `m` (unsubstituted, so it still names the dividend's `h.fx.mod`) is the result of
 * `(h.fx.mod x C)` for a variable dividend `x` (after substitution) and a constant C whose |C| = d has an odd
 * factor of at least 3 (powers of two keep their cheaper mask lowering), else nil.
 */
export function xaAirH2lFxmodDef(mOrig: unknown, mOp: unknown, valtbl: unknown, blocks: unknown, subst: unknown): unknown {
  if (((!(al_eq(xaAirVOpTag(mOrig), sym("var")))) || (!(al_equal(mOrig, mOp))))) {
    return null;
  } else {
    const ve = xaAirVValEntry(xaAirVOpArg1(mOrig), valtbl);
    if (((ve === null) ||
      (!(al_equal(al_str(nth(5n, ve)), "h.fx.mod"))) ||
      (nth(3n, ve) < 0n) ||
      (nth(4n, ve) < 0n))) {
      return null;
    } else {
      const iargs = xaAirInstArgs(xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3n, ve))), nth(4n, ve)));
      if ((!(pairp(iargs) && pairp(tail(iargs))))) {
        return null;
      } else {
        const c = xaAirH2lConstFixnum(head(tail(iargs)), valtbl, blocks);
        const cv = ((c === null) ? 0n : tail(c));
        const d = ((cv < 0n) ? (0n - cv) : cv);
        const x = head(xaAirH2lSubstOps([head(iargs)], subst));
        if (((d > 2n) && al_eq(xaAirVOpTag(x), sym("var")) && (tail(xaAirH2lOddSplit(d, 0n)) > 1n))) {
          return cons(x, d);
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * `(x . d)` when an `h.fx.eq` compares a qualifying `(h.fx.mod x C)` result (xa-air-h2l-fxmod-def) with the
 * constant 0, on either side, else nil.
 */
export function xaAirH2lFxEq0Mod(origArgs: unknown, args: unknown, aConst: unknown, bConst: unknown, valtbl: unknown, blocks: unknown, subst: unknown): unknown {
  if ((!(pairp(args) && pairp(tail(args)) && pairp(origArgs) && pairp(tail(origArgs))))) {
    return null;
  } else if (((!(bConst === null)) && (tail(bConst) === 0n) && (aConst === null))) {
    return xaAirH2lFxmodDef(head(origArgs), head(args), valtbl, blocks, subst);
  } else if (((!(aConst === null)) && (tail(aConst) === 0n) && (bConst === null))) {
    return xaAirH2lFxmodDef(head(tail(origArgs)), head(tail(args)), valtbl, blocks, subst);
  } else {
    return null;
  }
}

/**
 * Lower `(fx= (fxmod x C) 0)` to a multiply divisibility test on the dividend (the `h.fx.mod`, which dominates the
 * compare, already checked x's fixnum tag; its value goes dead when the compare was its only use). With |C| = d =
 * 2^s * q, q odd: x' = x + K*d (K*d = ceil(2^60/d)*d) is a non-negative u64 below 2^62 and d | x iff d | x', and
 * d | x' iff rotr64(x' * q^-1 mod 2^64, s) <=u floor((2^64 - 1) / d).
 */
export function xaAirH2lEmitFxDivisible(x: unknown, d: unknown, dst: unknown, st: unknown): unknown {
  const sq = xaAirH2lOddSplit(d, 0n);
  const s = head(sq);
  const kd = (al_div((1152921504606846975n + d), d) * d);
  const xb = xaAirH2lEmitFresh("i64", "l.val.bits", [x], st);
  const xu = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xb)], [sym("imm-i"), 3n]], tail(xb));
  const xp = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(xu)], [sym("imm-i"), kd]], tail(xu));
  const pr = xaAirH2lEmitFresh("i64", "l.mul", [[sym("var"), head(xp)], [sym("imm-i"), xaAirH2lU64Inv(tail(sq))]], tail(xp));
  const rr = (
    (s === 0n)
      ? pr
      : (() => {
        const lo = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), head(pr)], [sym("imm-i"), s]], tail(pr));
        const hi = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(pr)], [sym("imm-i"), al_wrap((64n - s))]], tail(lo));
        return xaAirH2lEmitFresh("i64", "l.or", [[sym("var"), head(lo)], [sym("var"), head(hi)]], tail(hi));
      })()
  );
  return xaAirH2lEmitDst(dst, "b1", "l.ule", [[sym("var"), head(rr)], [sym("imm-i"), al_div(18446744073709551615n, d)]], null, tail(rr));
}

/**
 * Lower any `h.fx.*` arithmetic, bitwise, shift, comparison, or divmod instruction into guarded AIR-L
 * integer operations.
 */
export function xaAirH2lEmitFx(op: unknown, aOp: unknown, bOp: unknown, dst: unknown, attrs: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, st: unknown): unknown {
  const gr = xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st);
  const waOp = nth(0n, gr);
  const wbOp = nth(1n, gr);
  const st1 = nth(2n, gr);
  const binop = xaAirH2lFxBinLOp(op);
  const cmpop = xaAirH2lFxCmpLOp(op);
  const t0Attrs = (al_truthy(xaAirVHasAttrP(attrs, "tag0")) ? attrs : cons(["tag0", true], attrs));
  if ((!(binop === null))) {
    const rr = xaAirH2lEmitFresh("i64", binop, [waOp, wbOp], st1);
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0Attrs, tail(rr));
  } else if ((!(cmpop === null))) {
    return xaAirH2lEmitDst(dst, "b1", cmpop, [waOp, wbOp], attrs, st1);
  } else if (al_equal(op, "h.fx.mul")) {
    const rr = ((!(aConst === null)) ? xaAirH2lEmitFresh("i64", "l.mul", [[sym("imm-i"), tail(aConst)], wbOp], st1) : ((!(bConst === null)) ? xaAirH2lEmitFresh("i64", "l.mul", [waOp, [sym("imm-i"), tail(bConst)]], st1) : (() => {
      const aur = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), 3n]], st1);
      return xaAirH2lEmitFresh("i64", "l.mul", [[sym("var"), head(aur)], wbOp], tail(aur));
    })()));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0Attrs, tail(rr));
  } else if (al_equal(op, "h.fx.shl")) {
    const sr = (
      (!(bConst === null))
        ? cons([sym("imm-i"), tail(bConst)], st1)
        : (() => {
          const r = xaAirH2lEmitFresh("i64", "l.sar", [wbOp, [sym("imm-i"), 3n]], st1);
          return cons([sym("var"), head(r)], tail(r));
        })()
    );
    const rr = xaAirH2lEmitFresh("i64", "l.shl", [waOp, head(sr)], tail(sr));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0Attrs, tail(rr));
  } else if (al_equal(op, "h.fx.shr")) {
    const aur = (
      (!(aConst === null))
        ? cons([sym("imm-i"), tail(aConst)], st1)
        : (() => {
          const r = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), 3n]], st1);
          return cons([sym("var"), head(r)], tail(r));
        })()
    );
    const sr = (
      (!(bConst === null))
        ? cons([sym("imm-i"), tail(bConst)], tail(aur))
        : (() => {
          const r = xaAirH2lEmitFresh("i64", "l.sar", [wbOp, [sym("imm-i"), 3n]], tail(aur));
          return cons([sym("var"), head(r)], tail(r));
        })()
    );
    const rur = xaAirH2lEmitFresh("i64", "l.sar", [head(aur), head(sr)], tail(sr));
    const rr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(rur)], [sym("imm-i"), 3n]], tail(rur));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(rr)]], t0Attrs, tail(rr));
  } else {
    return xaAirH2lEmitFxDivmod(al_equal(op, "h.fx.div"), waOp, wbOp, aConst, bConst, dst, attrs, st1);
  }
}

/**
 * Generic arithmetic (h.add / h.sub / h.mul) and comparisons (h.lt / h.le / h.gt / h.ge / h.num.eq)
 * Map generic `h.add`/`h.sub`/`h.mul` to `(overflow-l-op runtime-fallback is-mul)` descriptors.
 */
export function xaAirH2lGenArithInfo(op: unknown): unknown {
  if (al_equal(op, "h.add")) {
    return ["l.add.ovf", "rt_add2", null];
  } else if (al_equal(op, "h.sub")) {
    return ["l.sub.ovf", "rt_sub2", null];
  } else if (al_equal(op, "h.mul")) {
    return ["l.mul.ovf", "rt_mul2", true];
  } else {
    return null;
  }
}

/**
 * Like xa-air-h2l-gen-arith-info, but a later step of a direct n-ary fold (`(attr vfold t)`) falls back to the
 * rt_*2_fold routine, which raises the f64-fold diagnostic when the accumulator is f64 and the operand is not.
 */
export function xaAirH2lGenArithInfoAttrs(op: unknown, attrs: unknown): unknown {
  if ((!(al_truthy(xaAirVHasAttrP(attrs, "vfold"))))) {
    return xaAirH2lGenArithInfo(op);
  } else if (al_equal(op, "h.add")) {
    return ["l.add.ovf", "rt_add2_fold", null];
  } else if (al_equal(op, "h.sub")) {
    return ["l.sub.ovf", "rt_sub2_fold", null];
  } else if (al_equal(op, "h.mul")) {
    return ["l.mul.ovf", "rt_mul2_fold", true];
  } else {
    return null;
  }
}

/** Map generic numeric comparisons (`h.lt`/`le`/`gt`/`ge`/`h.num.eq`) to `(l-cmp-op runtime-fallback)` descriptors. */
export function xaAirH2lGenCmpInfo(op: unknown): unknown {
  if (al_equal(op, "h.lt")) {
    return ["l.lt", "rt_b_lt"];
  } else if (al_equal(op, "h.le")) {
    return ["l.le", "rt_b_le"];
  } else if (al_equal(op, "h.gt")) {
    return ["l.gt", "rt_b_gt"];
  } else if (al_equal(op, "h.ge")) {
    return ["l.ge", "rt_b_ge"];
  } else if (al_equal(op, "h.num.eq")) {
    return ["l.eq", "rt_b_num_eq"];
  } else {
    return null;
  }
}

/**
 * True when a generic `h.mul` fast path by fixnum constant `c` must untag its variable operand `w-op` first. The
 * tagged word times the untagged `c` is tag-correct only for a proven fixnum, and a fact-trusted operand (`trusted`:
 * no tag check was emitted, as for a typed call result or a closed-world `def-` parameter) carries no proof that
 * alien-ir-verify can see, so its product would be raw (R1) whenever it stays live across a GC call.
 */
export function xaAirH2lMulUntagP(wOp: unknown, c: unknown, trusted: unknown): unknown {
  return (
    al_truthy(trusted)
      ? (al_eq(head(wOp), sym("var")) && al_bool((!(al_mod(c, 8n) === 0n))))
      : null
  );
}

/**
 * Emit the fixnum fast-path overflow-checked arithmetic op (`l.add/sub/mul.ovf`) branching to the slow
 * path on signed overflow. A constant multiplier against a fact-trusted operand (xa-air-h2l-mul-untag-p) multiplies
 * `(w >> 3)` by the tagged constant `8c` like the variable-multiplier path: the same product and overflow flag for
 * every fixnum `w`, with the low 3 bits zero whatever `w` holds, so the result is a fixnum word by construction.
 */
export function xaAirH2lEmitGenArithBody(ovfOp: unknown, isMul: unknown, waOp: unknown, wbOp: unknown, aConst: unknown, bConst: unknown, trusted: unknown, oblk: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  const lr = ((!al_truthy(isMul)) ? [waOp, wbOp, st] : (((!(aConst === null)) && al_truthy(xaAirH2lMulUntagP(wbOp, tail(aConst), trusted))) ? (() => {
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [wbOp, [sym("imm-i"), 3n]], st);
    return [[sym("imm-i"), (tail(aConst) * 8n)], [sym("var"), head(sr)], tail(sr)];
  })() : ((!(aConst === null)) ? [[sym("imm-i"), tail(aConst)], wbOp, st] : (((!(bConst === null)) && al_truthy(xaAirH2lMulUntagP(waOp, tail(bConst), trusted))) ? (() => {
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), 3n]], st);
    return [[sym("var"), head(sr)], [sym("imm-i"), (tail(bConst) * 8n)], tail(sr)];
  })() : ((!(bConst === null)) ? [waOp, [sym("imm-i"), tail(bConst)], st] : (() => {
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [waOp, [sym("imm-i"), 3n]], st);
    return [[sym("var"), head(sr)], wbOp, tail(sr)];
  })())))));
  const lhs = nth(0n, lr);
  const rhs = nth(1n, lr);
  const st1 = nth(2n, lr);
  const rwr = xaAirH2lFreshVal(st1);
  const rw = head(rwr);
  const ovfr = xaAirH2lFreshVal(tail(rwr));
  const ovf = head(ovfr);
  const __th_1 = xaAirH2lEmit([[rw, "i64"], [ovf, "b1"]], ovfOp, [lhs, rhs], null, tail(ovfr));
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(ovf, sblk, null, oblk, null, src), __th_1);
  return cons(rw, __th_2);
}

/**
 * Lower generic `h.add`/`h.sub`/`h.mul` into an inline fixnum fast path with overflow check and cold
 * runtime fallback (`rt_add2`/`sub2`/`mul2`).
 */
export function xaAirH2lEmitGenArith(info: unknown, aOp: unknown, bOp: unknown, dst: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, st: unknown): unknown {
  const ovfOp = nth(0n, info);
  const rtLbl = nth(1n, info);
  const isMul = nth(2n, info);
  const src = xaAirH2lStSrc(st);
  const ar = xaAirH2lFxUnbox(aOp, aConst, st);
  const waOp = head(ar);
  const br = xaAirH2lFxUnbox(bOp, bConst, tail(ar));
  const wbOp = head(br);
  const cr = xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, tail(br));
  const okV = head(cr);
  const st1 = tail(cr);
  const bro = xaAirH2lFreshBlk(st1);
  const oblk = head(bro);
  const brs = xaAirH2lFreshBlk(tail(bro));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st2 = (
    (okV === null)
      ? tail(brj)
      : (() => {
        const brf = xaAirH2lFreshBlk(tail(brj));
        const fblk = head(brf);
        const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, null, sblk, null, src), tail(brf));
        return xaAirH2lOpenBlk(fblk, null, null, s0);
      })()
  );
  const bdr = xaAirH2lEmitGenArithBody(ovfOp, isMul, waOp, wbOp, aConst, bConst, al_bool((okV === null)), oblk, sblk, src, st2);
  const rw = head(bdr);
  const st5 = tail(bdr);
  const st6 = xaAirH2lOpenBlk(oblk, null, null, st5);
  const fvr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), rw]], [["tag0", true]], st6);
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fvr)], src), tail(fvr));
  const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtLbl], aOp, bOp], st8);
  const st9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st9);
}

/**
 * Lower generic numeric comparisons into an inline fixnum comparison fast path with cold runtime
 * fallback for bignums/f64.
 */
export function xaAirH2lEmitGenCmp(info: unknown, aOp: unknown, bOp: unknown, dst: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, st: unknown): unknown {
  const lcmp = nth(0n, info);
  const rtLbl = nth(1n, info);
  const src = xaAirH2lStSrc(st);
  const ar = xaAirH2lFxUnbox(aOp, aConst, st);
  const waOp = head(ar);
  const br = xaAirH2lFxUnbox(bOp, bConst, tail(ar));
  const wbOp = head(br);
  const cr = xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, tail(br));
  const okV = head(cr);
  const st1 = tail(cr);
  if ((okV === null)) {
    return xaAirH2lEmitDst(dst, "b1", lcmp, [waOp, wbOp], null, st1);
  } else {
    const brf = xaAirH2lFreshBlk(st1);
    const fblk = head(brf);
    const brs = xaAirH2lFreshBlk(tail(brf));
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, null, sblk, null, src), tail(brj));
    const st3 = xaAirH2lOpenBlk(fblk, null, null, st2);
    const fcr = xaAirH2lEmitFresh("b1", lcmp, [waOp, wbOp], st3);
    const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fcr)], src), tail(fcr));
    const st5 = xaAirH2lOpenBlk(sblk, null, ["cold"], st4);
    const srr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtLbl], aOp, bOp], st5);
    const swr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), head(srr)]], tail(srr));
    const scr = xaAirH2lEmitFresh("b1", "l.ne", [[sym("var"), head(swr)], [sym("imm-i"), 7n]], tail(swr));
    const st6 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(scr)], src), tail(scr));
    return xaAirH2lOpenBlk(jblk, [[dst, "b1", null]], null, st6);
  }
}

/**
 * Emit the chained fast-path guards (fixnum tags, non-zero divisor, and `INT_MIN / -1` overflow) routing
 * edge cases to the runtime fallback.
 */
export function xaAirH2lEmitGenDivmodGuards(waOp: unknown, wbOp: unknown, aFix: unknown, bFix: unknown, aConst: unknown, nb: unknown, needTag: unknown, needNz: unknown, needOvf: unknown, fblk: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  const st1 = (
    (!al_truthy(needTag))
      ? st
      : (() => {
        const cr = xaAirH2lFxTagCond(waOp, wbOp, aFix, bFix, st);
        const okV = head(cr);
        if ((al_truthy(needNz) || al_truthy(needOvf))) {
          const br = xaAirH2lFreshBlk(tail(cr));
          const nxblk = head(br);
          const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, nxblk, null, sblk, null, src), tail(br));
          return xaAirH2lOpenBlk(nxblk, null, null, s0);
        } else {
          return xaAirH2lCloseBlk(xaAirH2lBrTerm(okV, fblk, null, sblk, null, src), tail(cr));
        }
      })()
  );
  const st2 = (
    (!al_truthy(needNz))
      ? st1
      : (() => {
        const nzr = xaAirH2lEmitFresh("b1", "l.ne", [wbOp, [sym("imm-i"), 0n]], st1);
        if (al_truthy(needOvf)) {
          const br = xaAirH2lFreshBlk(tail(nzr));
          const ovblk = head(br);
          const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nzr), ovblk, null, sblk, null, src), tail(br));
          return xaAirH2lOpenBlk(ovblk, null, null, s0);
        } else {
          return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nzr), fblk, null, sblk, null, src), tail(nzr));
        }
      })()
  );
  if ((!al_truthy(needOvf))) {
    return st2;
  } else if (((!(nb === null)) && (nb === -1n))) {
    const nminr = xaAirH2lEmitFresh("b1", "l.ne", [waOp, [sym("imm-i"), -9223372036854775808n]], st2);
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nminr), fblk, null, sblk, null, src), tail(nminr));
  } else {
    const ism1r = xaAirH2lEmitFresh("b1", "l.eq", [wbOp, [sym("imm-i"), -8n]], st2);
    const brm = xaAirH2lFreshBlk(tail(ism1r));
    const m1blk = head(brm);
    const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ism1r), m1blk, null, fblk, null, src), tail(brm));
    const s1 = xaAirH2lOpenBlk(m1blk, null, ["cold"], s0);
    const nminr = xaAirH2lEmitFresh("b1", "l.ne", [waOp, [sym("imm-i"), -9223372036854775808n]], s1);
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nminr), fblk, null, sblk, null, src), tail(nminr));
  }
}

/**
 * Lower generic `h.div`/`h.mod` using power-of-two or floored fixnum fast paths with cold
 * `rt_div2`/`rt_mod2` fallback for bignums, zero, or overflow.
 */
export function xaAirH2lEmitGenDivmod(isDiv: unknown, aOp: unknown, bOp: unknown, dst: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const rtLbl = (al_truthy(isDiv) ? "rt_div2" : "rt_mod2");
  const nb = ((bConst === null) ? null : tail(bConst));
  const p2k = ((nb === null) ? -1n : xaAirH2lPow2Exp(nb));
  const isPow2Fast = ((p2k >= 1n) ? (al_truthy(isDiv) ? isDiv : al_bool((p2k <= 28n))) : null);
  if (((!(nb === null)) && (nb === 0n))) {
    return xaAirH2lEmitDst(dst, "val", "call.rt", [[sym("imm-sym"), rtLbl], aOp, bOp], null, st);
  } else if (al_truthy(isPow2Fast)) {
    const ar = xaAirH2lFxUnbox(aOp, aConst, st);
    const waOp = head(ar);
    const st1 = tail(ar);
    if (al_truthy(aFix)) {
      return xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, dst, null, st1);
    } else {
      const andr = xaAirH2lEmitFresh("i64", "l.and", [waOp, [sym("imm-i"), 7n]], st1);
      const fxr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(andr)], [sym("imm-i"), 0n]], tail(andr));
      const brf = xaAirH2lFreshBlk(tail(fxr));
      const fblk = head(brf);
      const brs = xaAirH2lFreshBlk(tail(brf));
      const sblk = head(brs);
      const brj = xaAirH2lFreshBlk(tail(brs));
      const jblk = head(brj);
      const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(fxr), fblk, null, sblk, null, src), tail(brj));
      const st3 = xaAirH2lOpenBlk(fblk, null, null, st2);
      const rr = xaAirH2lEmitPow2DivmodBody(isDiv, waOp, p2k, null, null, st3);
      const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rr)], src), tail(rr));
      const st5 = xaAirH2lOpenBlk(sblk, null, ["cold"], st4);
      const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtLbl], aOp, bOp], st5);
      const st6 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
      return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st6);
    }
  } else {
    const ar = xaAirH2lFxUnbox(aOp, aConst, st);
    const waOp = head(ar);
    const br = xaAirH2lFxUnbox(bOp, bConst, tail(ar));
    const wbOp = head(br);
    const st1 = tail(br);
    const needTag = al_bool((!(al_truthy(aFix) && al_truthy(bFix))));
    const needNz = al_bool((nb === null));
    const needOvf = (
      (al_bool((nb === null)) || al_bool((nb === -1n))) &&
      (al_bool((aConst === null)) || al_bool((tail(aConst) === -1152921504606846976n)))
    );
    if (((!al_truthy(needTag)) && (!al_truthy(needNz)) && (!al_truthy(needOvf)))) {
      return xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, dst, null, st1);
    } else {
      const brf = xaAirH2lFreshBlk(st1);
      const fblk = head(brf);
      const brs = xaAirH2lFreshBlk(tail(brf));
      const sblk = head(brs);
      const brj = xaAirH2lFreshBlk(tail(brs));
      const jblk = head(brj);
      const st2 = xaAirH2lEmitGenDivmodGuards(waOp, wbOp, aFix, bFix, aConst, nb, needTag, needNz, needOvf, fblk, sblk, src, tail(brj));
      const st3 = xaAirH2lOpenBlk(fblk, null, null, st2);
      const rr = xaAirH2lEmitFlooredDivmodBody(isDiv, waOp, wbOp, aConst, bConst, null, null, st3);
      const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rr)], src), tail(rr));
      const st5 = xaAirH2lOpenBlk(sblk, null, ["cold"], st4);
      const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtLbl], aOp, bOp], st5);
      const st6 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
      return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st6);
    }
  }
}

/** Direct runtime-mapped H ops (fallback for larger vec.new or ops without inline fast paths) */
export function xaAirH2lRtOpName(op: unknown, args: unknown): unknown {
  if (al_equal(op, "h.div")) {
    return "rt_div2";
  } else if (al_equal(op, "h.mod")) {
    return "rt_mod2";
  } else if (al_equal(op, "h.vec.len")) {
    return "rt_b_vec_len";
  } else if (al_equal(op, "h.vec.new")) {
    return "rt_b_vec";
  } else if (al_equal(op, "h.vec.ref")) {
    return "rt_b_vec_ref";
  } else if (al_equal(op, "h.vec.set")) {
    return "rt_b_vec_set";
  } else if (al_equal(op, "h.vec.set.reuse")) {
    return "rt_fbip_vec_set";
  } else if (al_equal(op, "h.str.len")) {
    return "rt_b_string_length";
  } else if (al_equal(op, "h.str.byte")) {
    return "rt_b_char_code_at";
  } else if (al_equal(op, "h.str.cat")) {
    if ((xaListLen(args) === 2n)) {
      return "rt_str_append2";
    } else {
      return "rt_b_string_append";
    }
  } else if (al_equal(op, "h.map.get")) {
    return "rt_b_map_get";
  } else if (al_equal(op, "h.map.put")) {
    return "rt_b_map_put";
  } else if (al_equal(op, "h.map.put.reuse")) {
    return "rt_fbip_map_put";
  } else if (al_equal(op, "h.rev.reuse")) {
    return "rt_fbip_reverse";
  } else if (al_equal(op, "h.f64.box")) {
    return "rt_f64_box";
  } else if (al_equal(op, "h.f64.unbox")) {
    return "rt_f64_unbox";
  } else if (al_equal(op, "h.fuel")) {
    return "rt_sandbox_tick";
  } else {
    return null;
  }
}

/**
 * Pair alloc / car / cdr
 * Lower `h.cons` into a 24-byte `l.alloc` (header 6152), car/cdr stores at offsets 8 and 16, and tag-1
 * pointer tagging.
 */
export function xaAirH2lEmitCons(aOp: unknown, bOp: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const pr = xaAirH2lEmitFresh("ptr", "l.alloc", [[sym("imm-i"), 24n], [sym("imm-i"), 6152n]], st);
  const p = head(pr);
  const __th_1 = xaAirH2lEmit(null, "l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 8n], aOp], null, tail(pr));
  const __th_2 = xaAirH2lEmit(null, "l.store", [[sym("imm-type"), "val"], [sym("var"), p], [sym("imm-i"), 16n], bOp], null, __th_1);
  return xaAirH2lEmitFacts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 1n]], facts, attrs, __th_2);
}

/**
 * Lower `h.car`/`h.cdr` into a direct `l.load` when known-pair, a tag-1 trap-pair check when proven
 * non-nil, otherwise check tag 1, return `nil` on `nil` (word 7), or trap `pair`.
 */
export function xaAirH2lEmitCarCdr(off: unknown, xOp: unknown, dst: unknown, knownPair: unknown, nonNilP: unknown, st: unknown): unknown {
  if (al_truthy(knownPair)) {
    return xaAirH2lEmitDst(dst, "val", "l.load", [[sym("imm-type"), "val"], xOp, [sym("imm-i"), off]], null, st);
  } else if (al_truthy(nonNilP)) {
    const src = xaAirH2lStSrc(st);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const ipr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1n]], tail(tgr));
    const brp = xaAirH2lFreshBlk(tail(ipr));
    const pblk = head(brp);
    const brt = xaAirH2lEnsureTypeTrapBlk("pair", src, tail(brp));
    const tblk = head(brt);
    const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ipr), pblk, null, tblk, null, src), tail(brt));
    const __th_2 = xaAirH2lFinishLocalTrapBlk("pair", tblk, src, __th_1);
    const __th_3 = xaAirH2lOpenBlk(pblk, null, null, __th_2);
    return xaAirH2lEmitDst(dst, "val", "l.load", [[sym("imm-type"), "val"], xOp, [sym("imm-i"), off]], null, __th_3);
  } else {
    const src = xaAirH2lStSrc(st);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const w = head(wr);
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7n]], tail(wr));
    const ipr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1n]], tail(tgr));
    const brp = xaAirH2lFreshBlk(tail(ipr));
    const pblk = head(brp);
    const brc = xaAirH2lFreshBlk(tail(brp));
    const cblk = head(brc);
    const brn = xaAirH2lFreshBlk(tail(brc));
    const nblk = head(brn);
    const brt = xaAirH2lEnsureTypeTrapBlk("pair", src, tail(brn));
    const tblk = head(brt);
    const brj = xaAirH2lFreshBlk(tail(brt));
    const jblk = head(brj);
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ipr), pblk, null, cblk, null, src), tail(brj));
    const st2 = xaAirH2lOpenBlk(pblk, null, null, st1);
    const lr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], xOp, [sym("imm-i"), off]], st2);
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(lr)], src), tail(lr));
    const st4 = xaAirH2lOpenBlk(cblk, null, ["cold"], st3);
    const inr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), w], [sym("imm-i"), 7n]], st4);
    const st5 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(inr), nblk, null, tblk, null, src), tail(inr));
    const st5b = xaAirH2lFinishLocalTrapBlk("pair", tblk, src, st5);
    const st6 = xaAirH2lOpenBlk(nblk, null, ["cold"], st5b);
    const rnr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st6);
    const __th_1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rnr)], src), tail(rnr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, __th_1);
  }
}

/** For a proven pair-or-nil, branch on nil alone and retain the nil result without touching memory. */
export function xaAirH2lEmitListField(off: unknown, xOp: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
  const nr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const p = xaAirH2lFreshBlk(tail(nr));
  const n = xaAirH2lFreshBlk(tail(p));
  const j = xaAirH2lFreshBlk(tail(n));
  const ps = (() => {
    const __th_1 = tail(j);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(nr), head(n), null, head(p), null, src), __th_1);
    return xaAirH2lOpenBlk(head(p), null, null, __th_2);
  })();
  const lr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], xOp, [sym("imm-i"), off]], ps);
  const ns = (() => {
    const __th_1 = tail(lr);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(j), [head(lr)], src), __th_1);
    return xaAirH2lOpenBlk(head(n), null, ["cold"], __th_2);
  })();
  const nv = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], ns);
  const __th_1 = tail(nv);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(j), [head(nv)], src), __th_1);
  return xaAirH2lOpenBlk(head(j), [[dst, "val", null]], null, __th_2);
}

/** Lower pair access without computing arithmetic metadata, selecting the weakest check needed by the operand facts. */
export function xaAirH2lLowerCarCdr(op: unknown, dsts: unknown, origArgs: unknown, args: unknown, attrs: unknown, valtbl: unknown, blocks: unknown, st: unknown): unknown {
  const x = head(args);
  const o = head(origArgs);
  const kmap = xaAirH2lStKmap(st);
  const k = xaAirVGetAttr(attrs, "k0");
  const nn = al_bool((!(xaAirVGetAttr(attrs, "non-nil") === null)));
  const dst = (pairp(dsts) ? head(head(dsts)) : null);
  const off = (al_equal(op, "h.car") ? 7n : 15n);
  const xk = xaAirH2lOpKnownKind(x, kmap, valtbl, blocks);
  const kp = (
    al_equal(tail(k), "pair")
      ? true
      : al_or(xaAirH2lOpIsKindP(o, kmap, "pair"), () => xaAirH2lOpIsKindP(x, kmap, "pair"))
  );
  const kl = (
    (!al_truthy(kp))
      ? (
        al_equal(tail(k), "list")
          ? true
          : al_or(xaAirH2lOpIsKindP(o, kmap, "list"), () => xaAirH2lOpIsKindP(x, kmap, "list"))
      )
      : null
  );
  if (((!al_truthy(kp)) && (!al_truthy(kl)) && (!(al_truthy(xaAirH2lKindMayBeP(xk, "pair")))))) {
    if (al_equal(xk, "nil")) {
      return xaAirH2lEmitDst(dst, "val", "h.const", [[sym("imm-nil")]], null, st);
    } else {
      return xaAirH2lEmitFacts(dsts, "call.rt", [[sym("imm-sym"), (al_equal(op, "h.car") ? "rt_b_car" : "rt_b_cdr")], x], null, attrs, st);
    }
  } else if ((al_truthy(kl) && (!al_truthy(nn)))) {
    return xaAirH2lEmitListField(off, x, dst, st);
  } else {
    return xaAirH2lEmitCarCdr(off, x, dst, (al_truthy(kp) ? kp : (al_truthy(kl) ? nn : null)), nn, st);
  }
}

/**
 * Lower `(at x i)` of unknown kind: a plain vector (tag 5, subtag 104) with a fixnum 0 <= i < len loads inline; any
 * other value or index takes a cold `rt_b_at` call, so results and errors are unchanged.
 */
export function xaAirH2lEmitAtFast(xOp: unknown, iOp: unknown, constK: unknown, knownFix: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], tail(brj));
  const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const i5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5n]], tail(tgr));
  const brh = xaAirH2lFreshBlk(tail(i5r));
  const st1 = (() => {
    const __th_1 = tail(brh);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i5r), head(brh), null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(head(brh), null, null, __th_2);
  })();
  const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), -5n]], st1);
  const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
  const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
  const brl = xaAirH2lFreshBlk(tail(isr));
  const st2 = (() => {
    const __th_1 = tail(brl);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), head(brl), null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(head(brl), null, null, __th_2);
  })();
  const st3 = (
    ((!(constK === null)) || al_truthy(knownFix))
      ? st2
      : (() => {
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st2);
        const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
        const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
        const bri = xaAirH2lFreshBlk(tail(ifr));
        const __th_1 = tail(bri);
        const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), head(bri), null, sblk, null, src), __th_1);
        return xaAirH2lOpenBlk(head(bri), null, null, __th_2);
      })()
  );
  const uir = (
    (!(constK === null))
      ? cons([sym("imm-i"), constK], st3)
      : (() => {
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st3);
        const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
        return cons([sym("var"), head(sr)], tail(sr));
      })()
  );
  const uiOp = head(uir);
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], tail(uir));
  const bndr = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
  const brf = xaAirH2lFreshBlk(tail(bndr));
  const st4 = (() => {
    const __th_1 = tail(brf);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), head(brf), null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(head(brf), null, null, __th_2);
  })();
  const er = (
    (!(constK === null))
      ? xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], xOp, [sym("imm-i"), (11n + (8n * constK))]], st4)
      : xaAirH2lEmitFresh("val", "l.loadx", [[sym("imm-type"), "val"], xOp, uiOp, [sym("imm-i"), 8n], [sym("imm-i"), 11n]], st4)
  );
  const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(er)], src), tail(er));
  const st6 = xaAirH2lOpenBlk(sblk, null, ["cold"], st5);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_at"], xOp, iOp], st6);
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st7);
}

/**
 * Emit the tag-5 and header-subtag `sub` checks on `x-op`, branching to `fail-blk` on a mismatch; returns the state
 * positioned in the block where both checks passed.
 */
export function xaAirH2lEmitSubtagGuard(xOp: unknown, sub: unknown, failBlk: unknown, src: unknown, st: unknown): unknown {
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
  const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const i5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5n]], tail(tgr));
  const brh = xaAirH2lFreshBlk(tail(i5r));
  const st1 = (() => {
    const __th_1 = tail(brh);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i5r), head(brh), null, failBlk, null, src), __th_1);
    return xaAirH2lOpenBlk(head(brh), null, null, __th_2);
  })();
  const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), -5n]], st1);
  const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
  const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), sub]], tail(subr));
  const brl = xaAirH2lFreshBlk(tail(isr));
  const __th_1 = tail(brl);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), head(brl), null, failBlk, null, src), __th_1);
  return xaAirH2lOpenBlk(head(brl), null, null, __th_2);
}

/**
 * Emit the fixnum-tag check on `i-op`, branching to `fail-blk` otherwise; returns the state positioned in the block
 * where it passed.
 */
export function xaAirH2lEmitFixGuard(iOp: unknown, failBlk: unknown, src: unknown, st: unknown): unknown {
  const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st);
  const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
  const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
  const bri = xaAirH2lFreshBlk(tail(ifr));
  const __th_1 = tail(bri);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), head(bri), null, failBlk, null, src), __th_1);
  return xaAirH2lOpenBlk(head(bri), null, null, __th_2);
}

/** Continue in a fresh block after a successful runtime guard, or branch to the shared fallback. */
// local
function xaAirH2lGuard(cmp: unknown, args: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const test = xaAirH2lEmitFresh("b1", cmp, args, st);
  const next = xaAirH2lFreshBlk(tail(test));
  const __th_1 = tail(next);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(test), head(next), null, fail, null, src), __th_1);
  return xaAirH2lOpenBlk(head(next), null, null, __th_2);
}

/**
 * Inline only already-certified affine packed setters. Non-nursery objects and unusual inputs use the full
 * FBIP routine, which owns the old-space, negative-index, large-value, and error cases.
 */
// local
function xaAirH2lEmitPackedSet(rtn: unknown, args: unknown, dst: unknown, st: unknown): unknown {
  const v = nth(1n, args);
  const idx = nth(2n, args);
  const x = nth(3n, args);
  const u8 = al_equal(rtn, "rt_fbip_u8_vec_set");
  const ty = (al_truthy(u8) ? "i8" : "i64");
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const sb = xaAirH2lEmitFresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(join));
  const s0 = xaAirH2lGuard("l.ne", [[sym("var"), head(sb)], [sym("imm-i"), 2n]], fail, src, tail(sb));
  const s1 = xaAirH2lEmitSubtagGuard(v, (al_truthy(u8) ? 248n : 136n), fail, src, s0);
  const vw = xaAirH2lEmitFresh("i64", "l.val.bits", [v], s1);
  const obj = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5n]], tail(vw));
  const owner = xaAirH2lEmitFresh("i64", "call.rt", [[sym("imm-sym"), "rt_w1d_in_nursery"], [sym("var"), head(obj)]], tail(obj));
  const s3 = xaAirH2lGuard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0n]], fail, src, tail(owner));
  const s4 = xaAirH2lEmitFixGuard(idx, fail, src, s3);
  const iw = xaAirH2lEmitFresh("i64", "l.val.bits", [idx], s4);
  const i = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3n]], tail(iw));
  const lenr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3n]], tail(i));
  const s5 = xaAirH2lGuard("l.ult", [[sym("var"), head(i)], [sym("var"), head(lenr)]], fail, src, tail(lenr));
  const s6 = xaAirH2lEmitFixGuard(x, fail, src, s5);
  const xw = xaAirH2lEmitFresh("i64", "l.val.bits", [x], s6);
  const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3n]], tail(xw));
  const lane = (
    al_truthy(u8)
      ? (() => {
        const ok = xaAirH2lGuard("l.ule", [[sym("var"), head(raw)], [sym("imm-i"), 255n]], fail, src, tail(raw));
        return xaAirH2lEmitFresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], ok);
      })()
      : raw
  );
  const s7 = xaAirH2lEmitFacts(null, "l.storex", [
    [sym("imm-type"), ty],
    v,
    [sym("var"), head(i)],
    [sym("imm-i"), (al_truthy(u8) ? 1n : 8n)],
    [sym("imm-i"), 11n],
    [sym("var"), head(lane)]
  ], null, null, tail(lane));
  const s8 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(v)], src), s7);
  const s9 = xaAirH2lOpenBlk(fail, null, ["cold"], s8);
  const ret = xaAirH2lEmitFresh("val", "call.rt", args, s9);
  const s10 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s10);
}

/**
 * Inline certified affine `strbuf-push-byte!` updates for nursery-resident builders with spare capacity.
 * Old-space, full, sandboxed, and ill-typed calls branch to the cold `rt_fbip_strbuf_push_byte` slow path.
 */
// local
function xaAirH2lEmitStrbufPushByte(args: unknown, kf: unknown, dst: unknown, st: unknown): unknown {
  const sbOp = nth(1n, args);
  const bOp = nth(2n, args);
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const sbm = xaAirH2lEmitFresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(join));
  const s0 = xaAirH2lGuard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2n]], fail, src, tail(sbm));
  const s1 = xaAirH2lEmitSubtagGuard(sbOp, 208n, fail, src, s0);
  const s2 = (al_truthy(kf) ? s1 : xaAirH2lEmitFixGuard(bOp, fail, src, s1));
  const vw = xaAirH2lEmitFresh("i64", "l.val.bits", [sbOp], s2);
  const obj = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5n]], tail(vw));
  const owner = xaAirH2lEmitFresh("i64", "call.rt", [[sym("imm-sym"), "rt_w1d_in_nursery"], [sym("var"), head(obj)]], tail(obj));
  const s3 = xaAirH2lGuard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0n]], fail, src, tail(owner));
  const nr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n]], s3);
  const capr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 11n]], tail(nr));
  const s4 = xaAirH2lGuard("l.ult", [[sym("var"), head(nr)], [sym("var"), head(capr)]], fail, src, tail(capr));
  const bw = xaAirH2lEmitFresh("i64", "l.val.bits", [bOp], s4);
  const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(bw)], [sym("imm-i"), 3n]], tail(bw));
  const b8 = xaAirH2lEmitFresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], tail(raw));
  const s5 = xaAirH2lEmitFacts(null, "l.storex", [
    [sym("imm-type"), "i8"],
    sbOp,
    [sym("var"), head(nr)],
    [sym("imm-i"), 1n],
    [sym("imm-i"), 19n],
    [sym("var"), head(b8)]
  ], null, null, tail(b8));
  const n1 = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(nr)], [sym("imm-i"), 1n]], s5);
  const s6 = xaAirH2lEmitFacts(null, "l.store", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n], [sym("var"), head(n1)]], null, null, tail(n1));
  const s7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(sbOp)], src), s6);
  const s8 = xaAirH2lOpenBlk(fail, null, ["cold"], s7);
  const ret = xaAirH2lEmitFresh("val", "call.rt", args, s8);
  const s9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s9);
}

/**
 * Lower a length read whose exact value a dominating fact proved (a `len == N` guard edge, or an
 * `h.vec.new` of `N` elements) as that fixnum constant: no header load at all. Alien vectors never change
 * length, so the fact holds for every later read of the same value.
 */
export function xaAirH2lEmitConstLen(nlen: unknown, dst: unknown, st: unknown): unknown {
  return xaAirH2lEmitDst(dst, "val", "h.const", [[sym("imm-i"), nlen]], null, st);
}

/**
 * Lower the length of a typed vector or map (`rt_b_len` on a known one, `rt_b_i64_vec_len`, `rt_b_f64_vec_len`) inline
 * as the element count at +3, the runtime's own formula. Unless `known`, the tag-5/subtag-`sub` check comes first and a
 * mismatch calls `rtn` (cold) for its result or error.
 */
export function xaAirH2lEmitTvecLen(xOp: unknown, sub: unknown, known: unknown, rtn: unknown, dst: unknown, st: unknown): unknown {
  if (al_truthy(known)) {
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], st);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const st1 = xaAirH2lEmitSubtagGuard(xOp, sub, sblk, src, tail(brj));
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], st1);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
    const st2 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st3 = xaAirH2lOpenBlk(sblk, null, ["cold"], st2);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp], st3);
    const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st4);
  }
}

/**
 * Lower an element read of an `f64-vec` (`ek` 'f64) or `i64-vec` ('i64) inline: fixnum index, unsigned bounds check
 * against the count at +3, raw element load at +11 (the runtime routines' fast path). Every other case calls `rtn`
 * (cold): an unproven kind (`known` nil) failing the subtag check, a negative or out-of-range index, and an i64 element
 * outside the fixnum range. An f64 element joins unboxed into `f64-unbox-map`, boxed unless the box is elided.
 * `inb` (a constant index the vector-shape pass proved below a dominating exact or minimum length, see
 * `xa-air-h2l-vs-inb-p`) drops the bounds check entirely; with a proven kind and an f64 element that leaves a
 * single raw load with no cold path at all.
 */
export function xaAirH2lEmitTvecRef(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if ((al_truthy(inb) && al_truthy(known) && (!(constK === null)) && al_eq(ek, sym("f64")))) {
    const er = xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], xOp, [sym("imm-i"), (11n + (8n * constK))]], st);
    return tail(xaAirH2lBoxF64To(head(er), dst, facts, attrs, tail(er)));
  } else {
    return xaAirH2lEmitTvecRefChk(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st);
  }
}

/**
 * Emit the checked form of a typed element read (see `xa-air-h2l-emit-tvec-ref`), skipping only the bounds
 * comparison when `inb` proves the constant index is inside the vector's length.
 */
export function xaAirH2lEmitTvecRefChk(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st1 = (
    al_truthy(known)
      ? tail(brj)
      : xaAirH2lEmitSubtagGuard(xOp, (al_eq(ek, sym("f64")) ? 56n : 136n), sblk, src, tail(brj))
  );
  const st2 = (
    ((!(constK === null)) || al_truthy(knownFix))
      ? st1
      : xaAirH2lEmitFixGuard(iOp, sblk, src, st1)
  );
  const uir = (
    (!(constK === null))
      ? cons([sym("imm-i"), constK], st2)
      : (() => {
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st2);
        const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
        return cons([sym("var"), head(sr)], tail(sr));
      })()
  );
  const uiOp = head(uir);
  const bce = (al_truthy(inb) ? al_bool((!(constK === null))) : null);
  const st3 = (
    al_truthy(bce)
      ? tail(uir)
      : (() => {
        const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], tail(uir));
        const bndr = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
        const brf = xaAirH2lFreshBlk(tail(bndr));
        const __th_1 = tail(brf);
        const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), head(brf), null, sblk, null, src), __th_1);
        return xaAirH2lOpenBlk(head(brf), null, null, __th_2);
      })()
  );
  const ety = (al_eq(ek, sym("f64")) ? "f64" : "i64");
  const er = (
    (!(constK === null))
      ? xaAirH2lEmitFresh(ety, "l.load", [[sym("imm-type"), ety], xOp, [sym("imm-i"), (11n + (8n * constK))]], st3)
      : xaAirH2lEmitFresh(ety, "l.loadx", [[sym("imm-type"), ety], xOp, uiOp, [sym("imm-i"), 8n], [sym("imm-i"), 11n]], st3)
  );
  if (al_eq(ek, sym("f64"))) {
    const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(er)], src), tail(er));
    const st5 = xaAirH2lOpenBlk(sblk, null, ["cold"], st4);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st5);
    const uvr = xaAirH2lEmitFresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]], tail(svr));
    const st6 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
    const fvr = xaAirH2lFreshVal(st6);
    const st7 = xaAirH2lOpenBlk(jblk, [[head(fvr), "f64", null]], null, tail(fvr));
    return tail(xaAirH2lBoxF64To(head(fvr), dst, facts, attrs, st7));
  } else {
    const sxr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(er)], [sym("imm-i"), 3n]], tail(er));
    const bxr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(sxr)], [sym("imm-i"), 3n]], tail(sxr));
    const okr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(bxr)], [sym("var"), head(er)]], tail(bxr));
    const bro = xaAirH2lFreshBlk(tail(okr));
    const st4 = (() => {
      const __th_1 = tail(bro);
      const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(okr), head(bro), null, sblk, null, src), __th_1);
      return xaAirH2lOpenBlk(head(bro), null, null, __th_2);
    })();
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sxr)]], [["tag0", true]], st4);
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st6 = xaAirH2lOpenBlk(sblk, null, ["cold"], st5);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st6);
    const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st7);
  }
}

/**
 * True when argument `j` of an instruction is known to have `kind`: its `kJ` attribute value `ak`, or the kind map
 * entry of the operand before or after substitution.
 */
export function xaAirH2lArgKindP(j: unknown, ak: unknown, origArgs: unknown, args: unknown, kmap: unknown, kind: unknown): unknown {
  return (
    al_equal(ak, kind)
      ? true
      : al_or(
        ((j < xaListLen(origArgs)) ? xaAirH2lOpIsKindP(nth(j, origArgs), kmap, kind) : null),
        () => ((j < xaListLen(args)) ? xaAirH2lOpIsKindP(nth(j, args), kmap, kind) : null)
      )
  );
}

/**
 * Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64 or 'i64 for an explicit `f64-vec-ref`/`i64-vec-ref`
 * or an `at` on a vector known to be an `f64-vec`/`i64-vec`, else nil. The f64 box-elision scan uses it too, so the
 * reads it lets join unboxed are exactly the ones lowered that way.
 */
export function xaAirH2lTvecRefKind(cname: unknown, args: unknown, origArgs: unknown, dsts: unknown, attrs: unknown, kmap: unknown, valtbl: unknown): unknown {
  if ((!((al_equal(cname, "rt_b_at") ||
      al_equal(cname, "rt_b_f64_vec_ref") ||
      al_equal(cname, "rt_b_i64_vec_ref")) &&
    (xaListLen(args) === 3n) &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    (!(nth(0n, head(dsts)) === null)) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
    al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
    al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")))) {
    return null;
  } else if (al_equal(cname, "rt_b_f64_vec_ref")) {
    return sym("f64");
  } else if (al_equal(cname, "rt_b_i64_vec_ref")) {
    return sym("i64");
  } else {
    const ak1h = xaAirVGetAttr(attrs, "k1");
    const ak1 = ((ak1h === null) ? null : tail(ak1h));
    if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "f64-vec"))) {
      return sym("f64");
    } else if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "i64-vec"))) {
      return sym("i64");
    } else {
      return null;
    }
  }
}

/** Header subtag of a typed vector or map kind whose length `rt_b_len` reads at +3, else nil. */
export function xaAirH2lTlenSubtag(k: unknown): unknown {
  if (al_equal(k, "i64-vec")) {
    return 136n;
  } else if (al_equal(k, "f64-vec")) {
    return 56n;
  } else if (al_equal(k, "f32-vec")) {
    return 88n;
  } else if (al_equal(k, "i32-vec")) {
    return 184n;
  } else if (al_equal(k, "u8-vec")) {
    return 248n;
  } else if (al_equal(k, "map")) {
    return 168n;
  } else {
    return null;
  }
}

/** Proven typed vector or map kind (`xa-air-h2l-tlen-subtag`) of argument `j`, else nil. */
export function xaAirH2lArgTlenKind(j: unknown, ak: unknown, origArgs: unknown, args: unknown, kmap: unknown): unknown {
  const oa = ((j < xaListLen(origArgs)) ? nth(j, origArgs) : null);
  const a = ((j < xaListLen(args)) ? nth(j, args) : null);
  const ko = (
    ((!(oa === null)) && al_eq(xaAirVOpTag(oa), sym("var")))
      ? xaSbGetVal(xaAirVOpArg1(oa), kmap)
      : null
  );
  const ka = (
    ((!(a === null)) && al_eq(xaAirVOpTag(a), sym("var")))
      ? xaSbGetVal(xaAirVOpArg1(a), kmap)
      : null
  );
  if ((!(xaAirH2lTlenSubtag(ak) === null))) {
    return ak;
  } else if ((!(xaAirH2lTlenSubtag(ko) === null))) {
    return ko;
  } else if ((!(xaAirH2lTlenSubtag(ka) === null))) {
    return ka;
  } else {
    return null;
  }
}

/**
 * Lower `(nth k lst)` for a constant 0 <= k <= 3 inline: k pair-guarded cdr steps then a pair-guarded car, any
 * non-pair yielding nil, exactly rt_b_nth's walk for a non-negative fixnum index; no allocation or call.
 */
export function xaAirH2lEmitNth(k: unknown, lstOp: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brn = xaAirH2lFreshBlk(st);
  const nblk = head(brn);
  const brj = xaAirH2lFreshBlk(tail(brn));
  const jblk = head(brj);
  const r = xaAirH2lNthSteps(k, lstOp, nblk, src, tail(brj));
  const lr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], head(r), [sym("imm-i"), 7n]], tail(r));
  const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(lr)], src), tail(lr));
  const st2 = xaAirH2lOpenBlk(nblk, null, null, st1);
  const rnr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st2);
  const __th_1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rnr)], src), tail(rnr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, __th_1);
}

/**
 * Emit the pair guard on `cur-op` (a non-pair jumps to `nblk`) and, while `k` > 0, a cdr step; returns the operand
 * known to be a pair, with the state positioned after its guard.
 */
export function xaAirH2lNthSteps(k: unknown, curOp: unknown, nblk: unknown, src: unknown, st: unknown): unknown {
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [curOp], st);
  const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const ipr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 1n]], tail(tgr));
  const brp = xaAirH2lFreshBlk(tail(ipr));
  const st1 = (() => {
    const __th_1 = tail(brp);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ipr), head(brp), null, nblk, null, src), __th_1);
    return xaAirH2lOpenBlk(head(brp), null, null, __th_2);
  })();
  if ((k === 0n)) {
    return cons(curOp, st1);
  } else {
    const dr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], curOp, [sym("imm-i"), 15n]], st1);
    return xaAirH2lNthSteps(al_wrap((k - 1n)), [sym("var"), head(dr)], nblk, src, tail(dr));
  }
}

/**
 * Inline vec.new / vec.len / vec.ref / str.len / str.byte
 * Emit sequential `l.store` instructions writing vector element operands at byte offsets `16 + 8*i`.
 */
export function xaAirH2lStoreVecElems(p: unknown, elems: unknown, idx: unknown, st: unknown): unknown {
  if ((elems === null)) {
    return st;
  } else {
    const st1 = xaAirH2lEmit(null, "l.store", [
      [sym("imm-type"), "val"],
      [sym("var"), p],
      [sym("imm-i"), al_wrap((16n + al_wrap((idx * 8n))))],
      head(elems)
    ], null, st);
    return xaAirH2lStoreVecElems(p, tail(elems), al_wrap((idx + 1n)), st1);
  }
}

/**
 * Lower small `h.vec.new` (<= 12 elems) inline via `l.alloc` (subtag 104), length store at offset 8,
 * element stores, and tag 5.
 */
export function xaAirH2lEmitVecNew(args: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const n = xaListLen(args);
  const totb = al_wrap((16n + al_wrap((n * 8n))));
  const hdr = al_wrap((al_wrap((totb * 256n)) + 104n));
  const pr = xaAirH2lEmitFresh("ptr", "l.alloc", [[sym("imm-i"), totb], [sym("imm-i"), hdr]], st);
  const p = head(pr);
  const __th_1 = xaAirH2lEmit(null, "l.store", [[sym("imm-type"), "i64"], [sym("var"), p], [sym("imm-i"), 8n], [sym("imm-i"), n]], null, tail(pr));
  const __th_2 = xaAirH2lStoreVecElems(p, args, 0n, __th_1);
  return xaAirH2lEmitFacts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 5n]], facts, attrs, __th_2);
}

/**
 * Lower `rt_b_numberp` inline as `(tag == 0 || tag == 6)` (fixnum or bigint, excluding f64) into a
 * boolean `val` via `l.select` so AIR-L jump-threading eliminates the select in branch positions.
 */
export function xaAirH2lEmitNumberp(xOp: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
  const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const tg = head(tr);
  const f0r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 0n]], tail(tr));
  const is0 = head(f0r);
  const br6 = xaAirH2lFreshBlk(tail(f0r));
  const b6 = head(br6);
  const brj = xaAirH2lFreshBlk(tail(br6));
  const jblk = head(brj);
  const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(is0, jblk, [is0], b6, null, src), tail(brj));
  const st2 = xaAirH2lOpenBlk(b6, null, null, st1);
  const f6r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), tg], [sym("imm-i"), 6n]], st2);
  const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(f6r)], src), tail(f6r));
  const vr = xaAirH2lFreshVal(st3);
  const rv = head(vr);
  const st4 = xaAirH2lOpenBlk(jblk, [[rv, "b1", null]], null, tail(vr));
  const tvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-t")]], st4);
  const nvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], tail(tvr));
  return xaAirH2lEmitDst(dst, "val", "l.select", [[sym("var"), rv], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], null, tail(nvr));
}

/**
 * Lower `h.vec.len` inline for known `h.vec.new` (direct load), known `vec` (subtag 104 vs raw-struct
 * 120/152 with zero runtime fallback), or general values falling back to `rt_b_vec_len`.
 */
export function xaAirH2lEmitVecLen(vOp: unknown, dst: unknown, knownVecNew: unknown, knownVec: unknown, st: unknown): unknown {
  if (al_truthy(knownVecNew)) {
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]], st);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  } else if (al_truthy(knownVec)) {
    const src = xaAirH2lStSrc(st);
    const hr = xaAirH2lVsHdr(vOp, st);
    const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(hr)], [sym("imm-i"), 104n]], tail(hr));
    const brf = xaAirH2lFreshBlk(tail(isr));
    const fblk = head(brf);
    const brrb = xaAirH2lFreshBlk(tail(brf));
    const rblk = head(brrb);
    const brj = xaAirH2lFreshBlk(tail(brrb));
    const jblk = head(brj);
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), fblk, null, rblk, null, src), tail(brj));
    const st2 = xaAirH2lOpenBlk(fblk, null, null, st1);
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]], st2);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st4 = xaAirH2lOpenBlk(rblk, null, ["cold"], st3);
    const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), -5n]], st4);
    const szr = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8n]], tail(hdrr));
    const sub8 = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(szr)], [sym("imm-i"), 8n]], tail(szr));
    const fwr0 = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sub8)]], [["tag0", true]], tail(sub8));
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr0)], src), tail(fwr0));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st5);
  } else {
    const src = xaAirH2lStSrc(st);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [vOp], st);
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5n]], tail(tgr));
    const brh = xaAirH2lFreshBlk(tail(i5r));
    const hblk = head(brh);
    const brr = xaAirH2lFreshBlk(tail(brh));
    const rcblk = head(brr);
    const brr2 = xaAirH2lFreshBlk(tail(brr));
    const rc2blk = head(brr2);
    const brrb = xaAirH2lFreshBlk(tail(brr2));
    const rblk = head(brrb);
    const brf = xaAirH2lFreshBlk(tail(brrb));
    const fblk = head(brf);
    const brs = xaAirH2lFreshBlk(tail(brf));
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i5r), hblk, null, sblk, null, src), tail(brj));
    const st2 = xaAirH2lOpenBlk(hblk, null, null, st1);
    const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), -5n]], st2);
    const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
    const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
    const st2a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), fblk, null, rcblk, null, src), tail(isr));
    const st2b = xaAirH2lOpenBlk(rcblk, null, null, st2a);
    const i120r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 120n]], st2b);
    const st2b2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i120r), rblk, null, rc2blk, null, src), tail(i120r));
    const st2b3 = xaAirH2lOpenBlk(rc2blk, null, null, st2b2);
    const i152r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 152n]], st2b3);
    const st2c = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i152r), rblk, null, sblk, null, src), tail(i152r));
    const st2d = xaAirH2lOpenBlk(rblk, null, null, st2c);
    const szr = xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), head(hdrr)], [sym("imm-i"), 8n]], st2d);
    const sub8 = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(szr)], [sym("imm-i"), 8n]], tail(szr));
    const fwr0 = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sub8)]], [["tag0", true]], tail(sub8));
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr0)], src), tail(fwr0));
    const st4 = xaAirH2lOpenBlk(fblk, null, null, st3);
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]], st4);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st6 = xaAirH2lOpenBlk(sblk, null, ["cold"], st5);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_vec_len"], vOp], st6);
    const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st7);
  }
}

/**
 * Re-box an unboxed `i64` index operand as a tagged fixnum `val` for slow-path runtime calls, clamping
 * overflowing indices out of bounds.
 */
export function xaAirH2lBoxI64Idx(idxOp: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(idxOp), sym("imm-i"))) {
    const n = xaAirVOpArg1(idxOp);
    const sn = ((numberp(n) && (!f64p(n)) && al_truthy(xaAirLFixnumFits(n))) ? n : 1152921504606846975n);
    const cr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-i"), sn]], st);
    return cons([sym("var"), head(cr)], tail(cr));
  } else {
    const shvr = xaAirH2lFreshVal(st);
    const ovvr = xaAirH2lFreshVal(tail(shvr));
    const st1 = xaAirH2lEmit([[head(shvr), "i64"], [head(ovvr), "b1"]], "l.mul.ovf", [idxOp, [sym("imm-i"), 8n]], null, tail(ovvr));
    const selr = xaAirH2lEmitFresh("i64", "l.select", [[sym("var"), head(ovvr)], [sym("imm-i"), 9223372036854775800n], [sym("var"), head(shvr)]], st1);
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(selr)]], [["tag0", true]], tail(selr));
    return cons([sym("var"), head(fwr)], tail(fwr));
  }
}

/**
 * Lower `h.vec.ref` into inline tag/subtag/bounds checks and `l.load`/`l.loadx` (emitting a single `l.load`
 * with zero extra blocks when known plain subtag-104 vec + proven in-bounds constant index, skipping tag-5
 * checks when `known-vec`, trapping `bounds` directly for known-nonneg constant OOB, and omitting cold
 * `rt_b_vec_ref` when unreachable).
 */
export function xaAirH2lEmitVecRef(vOp: unknown, idxOp: unknown, isI64Idx: unknown, knownFixIdx: unknown, knownVecNew: unknown, knownVec: unknown, constK: unknown, dst: unknown, st: unknown): unknown {
  const inb = ((!(constK === null)) ? xaAirH2lVsInbP(dst, st) : null);
  if ((al_truthy(knownVecNew) && al_truthy(inb))) {
    return xaAirH2lEmitDst(dst, "val", "l.load", [[sym("imm-type"), "val"], vOp, [sym("imm-i"), (11n + (8n * constK))]], null, st);
  } else {
    const src = xaAirH2lStSrc(st);
    const hasConstK = al_bool((!(constK === null)));
    const idxKnown = (al_truthy(isI64Idx) ? isI64Idx : (al_truthy(knownFixIdx) ? knownFixIdx : hasConstK));
    const noSblk = al_or(
      (al_truthy(knownVecNew) ? hasConstK : null),
      () => (al_truthy(knownVec) ? (al_truthy(hasConstK) ? al_bool((constK === 0n)) : null) : null)
    );
    const brf = xaAirH2lFreshBlk(st);
    const fblk = head(brf);
    const brs = (al_truthy(noSblk) ? cons(null, tail(brf)) : xaAirH2lFreshBlk(tail(brf)));
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const st1 = tail(brj);
    const st4 = (al_truthy(knownVecNew) ? (
      al_truthy(idxKnown)
        ? st1
        : (() => {
          const brl = xaAirH2lFreshBlk(st1);
          const lblk = head(brl);
          const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], tail(brl));
          const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
          const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
          const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
          return xaAirH2lOpenBlk(lblk, null, null, s0);
        })()
    ) : (al_truthy(knownVec) ? (() => {
      const brl = xaAirH2lFreshBlk(st1);
      const lblk = head(brl);
      const hr = xaAirH2lVsHdr(vOp, tail(brl));
      const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(hr)], [sym("imm-i"), 104n]], tail(hr));
      const s2 = ((al_truthy(hasConstK) && (constK === 0n)) ? (() => {
        const br0 = xaAirH2lFreshBlk(tail(isr));
        const r0blk = head(br0);
        const s2a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), lblk, null, r0blk, null, src), tail(br0));
        const s2d = xaAirH2lOpenBlk(r0blk, null, ["cold"], s2a);
        const er0 = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], vOp, [sym("imm-i"), 3n]], s2d);
        return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(er0)], src), tail(er0));
      })() : (al_truthy(idxKnown) ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), lblk, null, sblk, null, src), tail(isr)) : (() => {
        const brix = xaAirH2lFreshBlk(tail(isr));
        const ixblk = head(brix);
        const s2a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), ixblk, null, sblk, null, src), tail(brix));
        const s2b = xaAirH2lOpenBlk(ixblk, null, null, s2a);
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], s2b);
        const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
        const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
        return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
      })()));
      return xaAirH2lOpenBlk(lblk, null, null, s2);
    })() : (() => {
      const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [vOp], st1);
      const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
      const i5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5n]], tail(tgr));
      const brh = xaAirH2lFreshBlk(tail(i5r));
      const hblk = head(brh);
      const brl = xaAirH2lFreshBlk(tail(brh));
      const lblk = head(brl);
      const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i5r), hblk, null, sblk, null, src), tail(brl));
      const s1 = xaAirH2lOpenBlk(hblk, null, null, s0);
      const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), -5n]], s1);
      const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
      const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 104n]], tail(subr));
      const s2 = ((al_truthy(hasConstK) && (constK === 0n)) ? (() => {
        const brr = xaAirH2lFreshBlk(tail(isr));
        const rchkBlk = head(brr);
        const brr2 = xaAirH2lFreshBlk(tail(brr));
        const rchk2Blk = head(brr2);
        const br0 = xaAirH2lFreshBlk(tail(brr2));
        const r0blk = head(br0);
        const s2a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), lblk, null, rchkBlk, null, src), tail(br0));
        const s2b = xaAirH2lOpenBlk(rchkBlk, null, null, s2a);
        const i120r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 120n]], s2b);
        const s2b2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i120r), r0blk, null, rchk2Blk, null, src), tail(i120r));
        const s2b3 = xaAirH2lOpenBlk(rchk2Blk, null, null, s2b2);
        const i152r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 152n]], s2b3);
        const s2c = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i152r), r0blk, null, sblk, null, src), tail(i152r));
        const s2d = xaAirH2lOpenBlk(r0blk, null, null, s2c);
        const er0 = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], vOp, [sym("imm-i"), 3n]], s2d);
        return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(er0)], src), tail(er0));
      })() : (al_truthy(idxKnown) ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), lblk, null, sblk, null, src), tail(isr)) : (() => {
        const brix = xaAirH2lFreshBlk(tail(isr));
        const ixblk = head(brix);
        const s2a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), ixblk, null, sblk, null, src), tail(brix));
        const s2b = xaAirH2lOpenBlk(ixblk, null, null, s2a);
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], s2b);
        const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
        const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
        return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
      })()));
      return xaAirH2lOpenBlk(lblk, null, null, s2);
    })()));
    const uir = (al_truthy(hasConstK) ? cons([sym("imm-i"), constK], st4) : (al_truthy(isI64Idx) ? cons(idxOp, st4) : (() => {
      const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], st4);
      const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
      return cons([sym("var"), head(sr)], tail(sr));
    })()));
    const uiOp = head(uir);
    const st6 = (
      al_truthy(inb)
        ? tail(uir)
        : (() => {
          const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]], tail(uir));
          const bndr = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
          const st5 = (
            al_truthy(hasConstK)
              ? (() => {
                const brt = xaAirH2lEnsureTypeTrapBlk("bounds", src, tail(bndr));
                const tblk = head(brt);
                const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), fblk, null, tblk, null, src), tail(brt));
                return xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, __th_1);
              })()
              : xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), fblk, null, sblk, null, src), tail(bndr))
          );
          return xaAirH2lOpenBlk(fblk, null, null, st5);
        })()
    );
    const er = (
      al_truthy(hasConstK)
        ? xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], vOp, [sym("imm-i"), (11n + (8n * constK))]], st6)
        : xaAirH2lEmitFresh("val", "l.loadx", [[sym("imm-type"), "val"], vOp, uiOp, [sym("imm-i"), 8n], [sym("imm-i"), 11n]], st6)
    );
    const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(er)], src), tail(er));
    const st9 = (
      al_truthy(noSblk)
        ? st7
        : (() => {
          const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
          const boxr = (al_truthy(isI64Idx) ? xaAirH2lBoxI64Idx(idxOp, st8) : cons(idxOp, st8));
          const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_vec_ref"], vOp, head(boxr)], tail(boxr));
          return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
        })()
    );
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st9);
  }
}

/**
 * Lower `h.str.len` into a direct offset-6 length load shifted to fixnum when known-string, or tag-2
 * check with cold `rt_b_string_length` fallback.
 */
export function xaAirH2lEmitStrLen(sOp: unknown, dst: unknown, knownStr: unknown, st: unknown): unknown {
  if (al_truthy(knownStr)) {
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], st);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  } else {
    const src = xaAirH2lStSrc(st);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [sOp], st);
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i2r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2n]], tail(tgr));
    const brf = xaAirH2lFreshBlk(tail(i2r));
    const fblk = head(brf);
    const brs = xaAirH2lFreshBlk(tail(brf));
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), fblk, null, sblk, null, src), tail(brj));
    const st2 = xaAirH2lOpenBlk(fblk, null, null, st1);
    const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], st2);
    const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st4 = xaAirH2lOpenBlk(sblk, null, ["cold"], st3);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_string_length"], sOp], st4);
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st5);
  }
}

/** Inline a checked byte read, preserving char-code-at as the cold fallback. */
export function xaAirH2lEmitStrByte(sOp: unknown, idxOp: unknown, isI64Idx: unknown, knownStr: unknown, knownFixIdx: unknown, constK: unknown, dst: unknown, st: unknown): unknown {
  return xaAirH2lEmitStrWord(sOp, idxOp, isI64Idx, knownStr, knownFixIdx, constK, "i8", "rt_b_char_code_at", dst, st);
}

/** Share tag and index guards between byte reads and unaligned little-endian u32 reads. */
export function xaAirH2lEmitStrWord(sOp: unknown, idxOp: unknown, isI64Idx: unknown, knownStr: unknown, knownFixIdx: unknown, constK: unknown, ty: unknown, rtn: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const hasConstK = al_bool((!(constK === null)));
  const idxKnown = (al_truthy(isI64Idx) ? isI64Idx : (al_truthy(knownFixIdx) ? knownFixIdx : hasConstK));
  const brf = xaAirH2lFreshBlk(st);
  const fblk = head(brf);
  const brs = xaAirH2lFreshBlk(tail(brf));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st1 = tail(brj);
  const st4 = ((al_truthy(knownStr) && al_truthy(idxKnown)) ? st1 : (al_truthy(knownStr) ? (() => {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], tail(brl));
    const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
    const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
    const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  })() : (() => {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [sOp], tail(brl));
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i2r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2n]], tail(tgr));
    const s0 = (
      al_truthy(idxKnown)
        ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), lblk, null, sblk, null, src), tail(i2r))
        : (() => {
          const brix = xaAirH2lFreshBlk(tail(i2r));
          const ixblk = head(brix);
          const s0a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), ixblk, null, sblk, null, src), tail(brix));
          const s0b = xaAirH2lOpenBlk(ixblk, null, null, s0a);
          const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], s0b);
          const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
          const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
          return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
        })()
    );
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  })()));
  const uir = (al_truthy(hasConstK) ? cons([sym("imm-i"), constK], st4) : (al_truthy(isI64Idx) ? cons(idxOp, st4) : (() => {
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], st4);
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
    return cons([sym("var"), head(sr)], tail(sr));
  })()));
  const uiOp = head(uir);
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], tail(uir));
  const bndr = (
    al_equal(ty, "i8")
      ? xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr))
      : (() => {
        const first = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
        const more = xaAirH2lFreshBlk(tail(first));
        const sb = (() => {
          const __th_1 = tail(more);
          const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(first), head(more), null, sblk, null, src), __th_1);
          return xaAirH2lOpenBlk(head(more), null, null, __th_2);
        })();
        const last = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("imm-i"), 3n]], sb);
        return xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), head(lr)]], tail(last));
      })()
  );
  const st5 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), fblk, null, sblk, null, src), tail(bndr));
  const st6 = xaAirH2lOpenBlk(fblk, null, null, st5);
  const b8r = (
    al_truthy(hasConstK)
      ? xaAirH2lEmitFresh(ty, "l.load", [[sym("imm-type"), ty], sOp, [sym("imm-i"), (14n + constK)]], st6)
      : xaAirH2lEmitFresh(ty, "l.loadx", [[sym("imm-type"), ty], sOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 14n]], st6)
  );
  const zr = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(b8r)]], tail(b8r));
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3n]], tail(zr));
  const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
  const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
  const boxr = (al_truthy(isI64Idx) ? xaAirH2lBoxI64Idx(idxOp, st8) : cons(idxOp, st8));
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], sOp, head(boxr)], tail(boxr));
  const st9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st9);
}

/**
 * Tagged bits of an `h.const` fixnum or nil operand, or nil: `equal` against such a value is word identity, since
 * rt_equal_bool treats equal words as equal for these kinds and differing words (any tag) as unequal.
 */
export function xaAirH2lEqvImmBits(opnd: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const c = xaAirH2lConstFixnum(opnd, valtbl, blocks);
    if (pairp(c)) {
      return (tail(c) * 8n);
    } else {
      const ve = xaAirVValEntry(xaAirVOpArg1(opnd), valtbl);
      if (((ve === null) ||
        (!(al_equal(al_str(nth(5n, ve)), "h.const"))) ||
        (!(numberp(nth(3n, ve)))) ||
        (!(numberp(nth(4n, ve)))) ||
        (nth(3n, ve) < 0n) ||
        (nth(4n, ve) < 0n))) {
        return null;
      } else {
        const iargs = xaAirInstArgs(xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3n, ve))), nth(4n, ve)));
        if ((pairp(iargs) && al_eq(xaAirVOpTag(head(iargs)), sym("imm-nil")))) {
          return 7n;
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * The payload of a short ASCII string constant operand (a var defined by `h.const` of string data kept in the
 * data-kind map, see xa-air-h2l-build-data-kinds), or nil.
 */
export function xaAirH2lShortStrConst(opnd: unknown, valtbl: unknown, blocks: unknown, dkmap: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const ve = xaAirVValEntry(xaAirVOpArg1(opnd), valtbl);
    if (((ve === null) ||
      (!(al_equal(al_str(nth(5n, ve)), "h.const"))) ||
      (!(numberp(nth(3n, ve)))) ||
      (!(numberp(nth(4n, ve)))) ||
      (nth(3n, ve) < 0n) ||
      (nth(4n, ve) < 0n))) {
      return null;
    } else {
      const inst = xaAirVInstAt(xaAirBlkInsts(xaAirVBlkAt(blocks, nth(3n, ve))), nth(4n, ve));
      const iargs = xaAirInstArgs(inst);
      const s = (
        (pairp(iargs) && al_eq(xaAirVOpTag(head(iargs)), sym("imm-data")))
          ? xaSbGetVal(("$s:" + al_str(xaAirVOpArg1(head(iargs)))), dkmap)
          : null
      );
      if ((stringp(s) && al_truthy(xaAirH2lAsciiP(s, 0n, al_len(s))))) {
        return s;
      } else {
        return null;
      }
    }
  }
}

/** True when every byte of `s` from index `i` is 7-bit ASCII. */
export function xaAirH2lAsciiP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) >= 128n)) {
    return null;
  } else {
    return xaAirH2lAsciiP(s, al_wrap((i + 1n)), n);
  }
}

/**
 * Little-endian word of the bytes of `s` from `off` (at most 8, fewer at the end; `mul` = 256^k); ASCII keeps it
 * below 2^63.
 */
export function xaAirH2lStrWord(s: unknown, off: unknown, k: unknown, n: unknown, mul: unknown, acc: unknown): unknown {
  if (((k >= 8n) || (al_wrap((off + k)) >= n))) {
    return acc;
  } else {
    return xaAirH2lStrWord(s, off, al_wrap((k + 1n)), n, (mul * 256n), (acc + (al_at(s, al_wrap((off + k))) * mul)));
  }
}

/**
 * Lower `(equal x "lit")` (short ASCII literal) inline as rt_equal_bool's string case: tag 2, equal length, equal data
 * words (last one masked); each failing check passes its false condition to the join. No allocation or call.
 */
export function xaAirH2lEmitEqualStr(xOp: unknown, s: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brj = xaAirH2lFreshBlk(st);
  const jblk = head(brj);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], tail(brj));
  const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 2n]], tail(tr));
  const brl = xaAirH2lFreshBlk(tail(cr));
  const st1 = (() => {
    const __th_1 = tail(brl);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brl), null, jblk, [head(cr)], src), __th_1);
    return xaAirH2lOpenBlk(head(brl), null, null, __th_2);
  })();
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 6n]], st1);
  const n = al_len(s);
  const er = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(lr)], [sym("imm-i"), n]], tail(lr));
  const st2 = xaAirH2lEqualStrWords(xOp, s, 0n, n, head(er), jblk, src, tail(er));
  return xaAirH2lOpenBlk(jblk, [[dst, "b1", null]], null, st2);
}

/** Emit the word compares of xa-air-h2l-emit-equal-str from byte `off`; `cv` is the previous check's condition. */
export function xaAirH2lEqualStrWords(xOp: unknown, s: unknown, off: unknown, n: unknown, cv: unknown, jblk: unknown, src: unknown, st: unknown): unknown {
  if ((off >= n)) {
    return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [cv], src), st);
  } else {
    const brw = xaAirH2lFreshBlk(st);
    const st1 = (() => {
      const __th_1 = tail(brw);
      const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(cv, head(brw), null, jblk, [cv], src), __th_1);
      return xaAirH2lOpenBlk(head(brw), null, null, __th_2);
    })();
    const rem = al_wrap((n - off));
    const wr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), al_wrap((14n + off))]], st1);
    const mr = (
      (rem >= 8n)
        ? wr
        : xaAirH2lEmitFresh("i64", "l.and", [
          [sym("var"), head(wr)],
          [sym("imm-i"), al_wrap((al_wrap((1n << (al_wrap((8n * rem)) & 63n))) - 1n))]
        ], tail(wr))
    );
    const er = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(mr)], [sym("imm-i"), xaAirH2lStrWord(s, off, 0n, n, 1n, 0n)]], tail(mr));
    return xaAirH2lEqualStrWords(xOp, s, al_wrap((off + 8n)), n, head(er), jblk, src, tail(er));
  }
}

/**
 * Lower `bytes-skip-ws` inline for token boundaries (byte at idx > 32 -> idx; one space then > 32 -> idx + 1).
 * In sandbox mode 2 use the cold runtime call even at a token boundary; it accounts for fuel as well as scanning.
 */
export function xaAirH2lEmitSkipWs(sOp: unknown, iOp: unknown, knownStr: unknown, knownFix: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const iNm = xaAirVOpArg1(iOp);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const brf = xaAirH2lFreshBlk(tail(brj));
  const fblk = head(brf);
  const sbr = xaAirH2lEmitFresh("i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], tail(brf));
  const scr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(sbr)], [sym("imm-i"), 2n]], tail(sbr));
  const stf = (() => {
    const __th_1 = tail(scr);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(scr), sblk, null, fblk, null, src), __th_1);
    return xaAirH2lOpenBlk(fblk, null, null, __th_2);
  })();
  const st1 = (
    al_truthy(knownStr)
      ? stf
      : (() => {
        const brn = xaAirH2lFreshBlk(stf);
        const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [sOp], tail(brn));
        const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
        const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 2n]], tail(tr));
        const __th_1 = tail(cr);
        const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brn), null, sblk, null, src), __th_1);
        return xaAirH2lOpenBlk(head(brn), null, null, __th_2);
      })()
  );
  const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st1);
  const wiOp = [sym("var"), head(wir)];
  const st2 = (
    al_truthy(knownFix)
      ? tail(wir)
      : (() => {
        const brn = xaAirH2lFreshBlk(tail(wir));
        const tr = xaAirH2lEmitFresh("i64", "l.and", [wiOp, [sym("imm-i"), 7n]], tail(brn));
        const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 0n]], tail(tr));
        const __th_1 = tail(cr);
        const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brn), null, sblk, null, src), __th_1);
        return xaAirH2lOpenBlk(head(brn), null, null, __th_2);
      })()
  );
  const posr = xaAirH2lEmitFresh("i64", "l.sar", [wiOp, [sym("imm-i"), 3n]], st2);
  const posOp = [sym("var"), head(posr)];
  const lenr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], tail(posr));
  const lenOp = [sym("var"), head(lenr)];
  const in0r = xaAirH2lEmitFresh("b1", "l.ult", [posOp, lenOp], tail(lenr));
  const br0 = xaAirH2lFreshBlk(tail(in0r));
  const b0blk = head(br0);
  const st3 = (() => {
    const __th_1 = tail(br0);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(in0r), b0blk, null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(b0blk, null, null, __th_2);
  })();
  const c0r = xaAirH2lEmitFresh("i8", "l.loadx", [[sym("imm-type"), "i8"], sOp, posOp, [sym("imm-i"), 1n], [sym("imm-i"), 14n]], st3);
  const z0r = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(c0r)]], tail(c0r));
  const z0Op = [sym("var"), head(z0r)];
  const g0r = xaAirH2lEmitFresh("b1", "l.gt", [z0Op, [sym("imm-i"), 32n]], tail(z0r));
  const brsp = xaAirH2lFreshBlk(tail(g0r));
  const spblk = head(brsp);
  const st4 = (() => {
    const __th_1 = tail(brsp);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(g0r), jblk, [iNm], spblk, null, src), __th_1);
    return xaAirH2lOpenBlk(spblk, null, null, __th_2);
  })();
  const e0r = xaAirH2lEmitFresh("b1", "l.eq", [z0Op, [sym("imm-i"), 32n]], st4);
  const brn1 = xaAirH2lFreshBlk(tail(e0r));
  const n1blk = head(brn1);
  const st5 = (() => {
    const __th_1 = tail(brn1);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(e0r), n1blk, null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(n1blk, null, null, __th_2);
  })();
  const p1r = xaAirH2lEmitFresh("i64", "l.add", [posOp, [sym("imm-i"), 1n]], st5);
  const p1Op = [sym("var"), head(p1r)];
  const in1r = xaAirH2lEmitFresh("b1", "l.ult", [p1Op, lenOp], tail(p1r));
  const br1 = xaAirH2lFreshBlk(tail(in1r));
  const b1blk = head(br1);
  const st6 = (() => {
    const __th_1 = tail(br1);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(in1r), b1blk, null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(b1blk, null, null, __th_2);
  })();
  const c1r = xaAirH2lEmitFresh("i8", "l.loadx", [[sym("imm-type"), "i8"], sOp, p1Op, [sym("imm-i"), 1n], [sym("imm-i"), 14n]], st6);
  const z1r = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(c1r)]], tail(c1r));
  const g1r = xaAirH2lEmitFresh("b1", "l.gt", [[sym("var"), head(z1r)], [sym("imm-i"), 32n]], tail(z1r));
  const bra = xaAirH2lFreshBlk(tail(g1r));
  const ablk = head(bra);
  const st7 = (() => {
    const __th_1 = tail(bra);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(g1r), ablk, null, sblk, null, src), __th_1);
    return xaAirH2lOpenBlk(ablk, null, null, __th_2);
  })();
  const w8r = xaAirH2lEmitFresh("i64", "l.add", [wiOp, [sym("imm-i"), 8n]], st7);
  const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(w8r)]], [["tag0", true]], tail(w8r));
  const st8 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
  const st9 = xaAirH2lOpenBlk(sblk, null, ["cold"], st8);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_bytes_skip_ws"], sOp, iOp], st9);
  const st10 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st10);
}

/** Inline empty-root fast path for h.map.get when map kind is known and key is statically known non-symbol. */
export function xaAirH2lEmitMapGetRaw(mOp: unknown, kOp: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const bre = xaAirH2lFreshBlk(st);
  const eblk = head(bre);
  const brs = xaAirH2lFreshBlk(tail(bre));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const rootr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], mOp, [sym("imm-i"), 11n]], tail(brj));
  const rwr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), head(rootr)]], tail(rootr));
  const ier = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(rwr)], [sym("imm-i"), 7n]], tail(rwr));
  const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ier), eblk, null, sblk, null, src), tail(ier));
  const st2 = xaAirH2lOpenBlk(eblk, null, null, st1);
  const nilr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st2);
  const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(nilr)], src), tail(nilr));
  const st4 = xaAirH2lOpenBlk(sblk, null, null, st3);
  const rvr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_raw"], mOp, kOp], st4);
  const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rvr)], src), tail(rvr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st5);
}

/** Inline 1-level HAMT root lookup for h.map.get when map kind is known */
export function xaAirH2lEmitMapGet(mOp: unknown, kOp: unknown, knownSym: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const bre = xaAirH2lFreshBlk(st);
  const eblk = head(bre);
  const brh = xaAirH2lFreshBlk(tail(bre));
  const hblk = head(brh);
  const brm = xaAirH2lFreshBlk(tail(brh));
  const mblk = head(brm);
  const brsl = xaAirH2lFreshBlk(tail(brm));
  const slotblk = head(brsl);
  const brp = xaAirH2lFreshBlk(tail(brsl));
  const pairblk = head(brp);
  const brv = xaAirH2lFreshBlk(tail(brp));
  const valblk = head(brv);
  const brss = xaAirH2lFreshBlk(tail(brv));
  const sblkSym = head(brss);
  const brj = xaAirH2lFreshBlk(tail(brss));
  const jblk = head(brj);
  const rootr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], mOp, [sym("imm-i"), 11n]], tail(brj));
  const root = head(rootr);
  const rwr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), root]], tail(rootr));
  const ier = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(rwr)], [sym("imm-i"), 7n]], tail(rwr));
  const st1 = (
    al_truthy(knownSym)
      ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ier), eblk, null, hblk, null, src), tail(ier))
      : (() => {
        const brc = xaAirH2lFreshBlk(tail(ier));
        const cblk = head(brc);
        const brsr = xaAirH2lFreshBlk(tail(brc));
        const sblkRaw = head(brsr);
        const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ier), eblk, null, cblk, null, src), tail(brsr));
        const s1 = xaAirH2lOpenBlk(cblk, null, null, s0);
        const kwr = xaAirH2lEmitFresh("i64", "l.val.bits", [kOp], s1);
        const ktgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(kwr)], [sym("imm-i"), 7n]], tail(kwr));
        const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(ktgr)], [sym("imm-i"), 3n]], tail(ktgr));
        const s2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), hblk, null, sblkRaw, null, src), tail(isr));
        const s3 = xaAirH2lOpenBlk(sblkRaw, null, ["cold"], s2);
        const rvr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_raw"], mOp, kOp], s3);
        return xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(rvr)], src), tail(rvr));
      })()
  );
  const st2 = xaAirH2lOpenBlk(hblk, null, null, st1);
  const hr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], kOp, [sym("imm-i"), 13n]], st2);
  const bmr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], [sym("var"), root], [sym("imm-i"), 3n]], tail(hr));
  const colr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("imm-i"), 4294967296n]], tail(bmr));
  const ncr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(colr)], [sym("imm-i"), 0n]], tail(colr));
  const st3 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ncr), mblk, null, sblkSym, null, src), tail(ncr));
  const st4 = xaAirH2lOpenBlk(mblk, null, null, st3);
  const idx5r = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 31n]], st4);
  const bitr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("imm-i"), 1n], [sym("var"), head(idx5r)]], tail(idx5r));
  const presr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("var"), head(bitr)]], tail(bitr));
  const hasr = xaAirH2lEmitFresh("b1", "l.ne", [[sym("var"), head(presr)], [sym("imm-i"), 0n]], tail(presr));
  const st5 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(hasr), slotblk, null, eblk, null, src), tail(hasr));
  const st6 = xaAirH2lOpenBlk(slotblk, null, null, st5);
  const maskr = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(bitr)], [sym("imm-i"), 1n]], st6);
  const maskedr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(bmr)], [sym("var"), head(maskr)]], tail(maskr));
  const slotr = xaAirH2lEmitFresh("i64", "l.popcnt", [[sym("var"), head(maskedr)]], tail(maskedr));
  const entr = xaAirH2lEmitFresh("val", "l.loadx", [
    [sym("imm-type"), "val"],
    [sym("var"), root],
    [sym("var"), head(slotr)],
    [sym("imm-i"), 8n],
    [sym("imm-i"), 11n]
  ], tail(slotr));
  const ewr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), head(entr)]], tail(entr));
  const etgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(ewr)], [sym("imm-i"), 7n]], tail(ewr));
  const ispr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(etgr)], [sym("imm-i"), 1n]], tail(etgr));
  const st7 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ispr), pairblk, null, sblkSym, null, src), tail(ispr));
  const st8 = xaAirH2lOpenBlk(pairblk, null, null, st7);
  const ekr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(entr)], [sym("imm-i"), 7n]], st8);
  const ekwr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), head(ekr)]], tail(ekr));
  const kwr2 = xaAirH2lEmitFresh("i64", "l.val.bits", [kOp], tail(ekwr));
  const kmr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(ekwr)], [sym("var"), head(kwr2)]], tail(kwr2));
  const st9 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(kmr), valblk, null, eblk, null, src), tail(kmr));
  const st10 = xaAirH2lOpenBlk(valblk, null, null, st9);
  const vr = xaAirH2lEmitFresh("val", "l.load", [[sym("imm-type"), "val"], [sym("var"), head(entr)], [sym("imm-i"), 15n]], st10);
  const st11 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(vr)], src), tail(vr));
  const st12 = xaAirH2lOpenBlk(eblk, null, null, st11);
  const nilr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st12);
  const st13 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(nilr)], src), tail(nilr));
  const st14 = xaAirH2lOpenBlk(sblkSym, null, ["cold"], st13);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_map_get_sym_raw"], mOp, kOp], st14);
  const st15 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
  return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st15);
}

/**
 * Inline f64 math, comparisons & box/unbox
 * Map binary f64 runtime builtin names (`rt_b_f64_{add,sub,mul,div}`) to their AIR-L floating-point opcodes.
 */
export function xaAirH2lF64BinLop(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_f64_add")) {
    return "l.fadd";
  } else if (al_equal(rtn, "rt_b_f64_sub")) {
    return "l.fsub";
  } else if (al_equal(rtn, "rt_b_f64_mul")) {
    return "l.fmul";
  } else if (al_equal(rtn, "rt_b_f64_div")) {
    return "l.fdiv";
  } else {
    return null;
  }
}

/**
 * Map f64 comparison runtime builtin names (`rt_b_f64_{lt,gt,eq}`) to ordered `l.fcmp` predicates
 * (`olt`/`ogt`/`oeq`).
 */
export function xaAirH2lF64CmpPred(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_f64_lt")) {
    return "olt";
  } else if (al_equal(rtn, "rt_b_f64_gt")) {
    return "ogt";
  } else if (al_equal(rtn, "rt_b_f64_eq")) {
    return "oeq";
  } else {
    return null;
  }
}

/**
 * Look up whether a boxed `val` operand has an already-live unboxed `f64` SSA register in the current
 * block's `f64-unbox-map`.
 */
export function xaAirH2lLookupUnboxedF64(xOp: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(xOp), sym("var"))) {
    return xaSbGetVal(xaAirVOpArg1(xOp), xaAirH2lStF64map(st));
  } else {
    return null;
  }
}

/**
 * Obtain an unboxed `f64` SSA value by reusing `f64-unbox-map`, directly loading offset 3 if known-f64,
 * or checking tag 5 / subtag 216 before loading.
 */
export function xaAirH2lUnboxF64Chk(xOp: unknown, knownF64: unknown, failBlk: unknown, src: unknown, st: unknown): unknown {
  const uv = xaAirH2lLookupUnboxedF64(xOp, st);
  if ((!(uv === null))) {
    return cons(uv, st);
  } else if (al_truthy(knownF64)) {
    return xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], xOp, [sym("imm-i"), 3n]], st);
  } else {
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 5n]], tail(tgr));
    const brh = xaAirH2lFreshBlk(tail(i5r));
    const hblk = head(brh);
    const bro = xaAirH2lFreshBlk(tail(brh));
    const oblk = head(bro);
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i5r), hblk, null, failBlk, null, src), tail(bro));
    const st2 = xaAirH2lOpenBlk(hblk, null, null, st1);
    const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), -5n]], st2);
    const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
    const isr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(subr)], [sym("imm-i"), 216n]], tail(subr));
    const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(isr), oblk, null, failBlk, null, src), tail(isr));
    const __th_2 = xaAirH2lOpenBlk(oblk, null, null, __th_1);
    return xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], xOp, [sym("imm-i"), 3n]], __th_2);
  }
}

/**
 * Box an `f64` SSA value into a 16-byte tag-5/header-4312 heap object, recording it in `f64-unbox-map`
 * and skipping allocation when in `elide-box-set`.
 */
export function xaAirH2lBoxF64To(fvar: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if ((dst === null)) {
    const pr = xaAirH2lEmitFresh("ptr", "l.alloc", [[sym("imm-i"), 16n], [sym("imm-i"), 4312n]], st);
    const p = head(pr);
    const st1 = xaAirH2lEmit(null, "l.store", [[sym("imm-type"), "f64"], [sym("var"), p], [sym("imm-i"), 8n], [sym("var"), fvar]], null, tail(pr));
    return xaAirH2lEmitFresh("val", "l.tag", [[sym("var"), p], [sym("imm-i"), 5n]], st1);
  } else {
    const stRec = xaAirH2lStSetF64map(st, xaSbPut(dst, fvar, xaAirH2lStF64map(st)));
    if (al_truthy(xaSbHasP(dst, xaAirH2lStElidebox(stRec)))) {
      return cons(dst, stRec);
    } else {
      const pr = xaAirH2lEmitFresh("ptr", "l.alloc", [[sym("imm-i"), 16n], [sym("imm-i"), 4312n]], stRec);
      const p = head(pr);
      const st1 = xaAirH2lEmit(null, "l.store", [[sym("imm-type"), "f64"], [sym("var"), p], [sym("imm-i"), 8n], [sym("var"), fvar]], null, tail(pr));
      return cons(
        dst,
        xaAirH2lEmitFacts([[dst, "val"]], "l.tag", [[sym("var"), p], [sym("imm-i"), 5n]], facts, attrs, st1)
      );
    }
  }
}

/** Lower `(f64 x)` on a known fixnum via `l.cvt.f64.i64` followed by (potentially elided) f64 boxing. */
export function xaAirH2lEmitF64FromFix(xOp: unknown, aConst: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const fr = (
    (!(aConst === null))
      ? xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", [[sym("imm-i"), tail(aConst)]], st)
      : (() => {
        const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st);
        const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], tail(wr));
        return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr));
      })()
  );
  return tail(xaAirH2lBoxF64To(head(fr), dst, facts, attrs, tail(fr)));
}

/**
 * Lower an elided-box `(f64 x)` on a dynamic value directly into an unboxed `f64` join value (inline
 * fixnum convert or cold `rt_b_f64` + unbox).
 */
export function xaAirH2lEmitF64DynUnboxed(numOp: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [numOp], st);
  const w = head(wr);
  const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7n]], tail(wr));
  const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 0n]], tail(tgr));
  const brf = xaAirH2lFreshBlk(tail(ifr));
  const fblk = head(brf);
  const brs = xaAirH2lFreshBlk(tail(brf));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const fvr = xaAirH2lFreshVal(tail(brj));
  const f_res = head(fvr);
  const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), fblk, null, sblk, null, src), tail(fvr));
  const st2 = xaAirH2lOpenBlk(fblk, null, null, st1);
  const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), w], [sym("imm-i"), 3n]], st2);
  const cvr = xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr));
  const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(cvr)], src), tail(cvr));
  const st4 = xaAirH2lOpenBlk(sblk, null, ["cold"], st3);
  const bvr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64"], numOp], st4);
  const uvr = xaAirH2lEmitFresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(bvr)]], tail(bvr));
  const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
  const st6 = xaAirH2lOpenBlk(jblk, [[f_res, "f64", null]], null, st5);
  return xaAirH2lStSetF64map(st6, xaSbPut(dst, f_res, xaAirH2lStF64map(st6)));
}

/**
 * Lower `rt_b_f64_{add,sub,mul,div}` into inline unbox + `l.fadd/fsub/fmul/fdiv` + box (eliding
 * guards/boxing when proven safe), with cold runtime fallback.
 */
export function xaAirH2lEmitF64Bin(lop: unknown, rtn: unknown, aOp: unknown, bOp: unknown, ka: unknown, kb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const ka1 = (al_truthy(ka) ? ka : al_bool((!(xaAirH2lLookupUnboxedF64(aOp, st) === null))));
  const kb1 = (al_truthy(kb) ? kb : al_bool((!(xaAirH2lLookupUnboxedF64(bOp, st) === null))));
  if ((al_truthy(ka1) && al_truthy(kb1))) {
    const src = xaAirH2lStSrc(st);
    const ar = xaAirH2lUnboxF64Chk(aOp, true, null, src, st);
    const br = xaAirH2lUnboxF64Chk(bOp, true, null, src, tail(ar));
    const vr = xaAirH2lEmitFresh("f64", lop, [[sym("var"), head(ar)], [sym("var"), head(br)]], tail(br));
    return tail(xaAirH2lBoxF64To(head(vr), dst, facts, attrs, tail(vr)));
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const ar = xaAirH2lUnboxF64Chk(aOp, ka1, sblk, src, tail(brj));
    const br = xaAirH2lUnboxF64Chk(bOp, kb1, sblk, src, tail(ar));
    const vr = xaAirH2lEmitFresh("f64", lop, [[sym("var"), head(ar)], [sym("var"), head(br)]], tail(br));
    const bxr = xaAirH2lBoxF64To(head(vr), null, null, null, tail(vr));
    const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(bxr)], src), tail(bxr));
    const st2 = xaAirH2lOpenBlk(sblk, null, ["cold"], st1);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], aOp, bOp], st2);
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st3);
  }
}

/**
 * Lower `rt_b_f64_sqrt` into inline unbox + `l.fsqrt` + box, falling back to the runtime call if the
 * operand is not known f64.
 */
export function xaAirH2lEmitF64Sqrt(aOp: unknown, ka: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const ka1 = (al_truthy(ka) ? ka : al_bool((!(xaAirH2lLookupUnboxedF64(aOp, st) === null))));
  if (al_truthy(ka1)) {
    const ar = xaAirH2lUnboxF64Chk(aOp, true, null, xaAirH2lStSrc(st), st);
    const vr = xaAirH2lEmitFresh("f64", "l.fsqrt", [[sym("var"), head(ar)]], tail(ar));
    return tail(xaAirH2lBoxF64To(head(vr), dst, facts, attrs, tail(vr)));
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const ar = xaAirH2lUnboxF64Chk(aOp, null, sblk, src, tail(brj));
    const vr = xaAirH2lEmitFresh("f64", "l.fsqrt", [[sym("var"), head(ar)]], tail(ar));
    const bxr = xaAirH2lBoxF64To(head(vr), null, null, null, tail(vr));
    const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(bxr)], src), tail(bxr));
    const st2 = xaAirH2lOpenBlk(sblk, null, ["cold"], st1);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64_sqrt"], aOp], st2);
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st3);
  }
}

/**
 * Lower `rt_b_f64_{lt,gt,eq}` into inline unbox + `l.fcmp` + `l.select` of `t`/`nil`, with cold runtime
 * fallback on non-f64 inputs.
 */
export function xaAirH2lEmitF64Cmp(pred: unknown, rtn: unknown, aOp: unknown, bOp: unknown, ka: unknown, kb: unknown, dst: unknown, st: unknown): unknown {
  const ka1 = (al_truthy(ka) ? ka : al_bool((!(xaAirH2lLookupUnboxedF64(aOp, st) === null))));
  const kb1 = (al_truthy(kb) ? kb : al_bool((!(xaAirH2lLookupUnboxedF64(bOp, st) === null))));
  if ((al_truthy(ka1) && al_truthy(kb1))) {
    const src = xaAirH2lStSrc(st);
    const ar = xaAirH2lUnboxF64Chk(aOp, true, null, src, st);
    const br = xaAirH2lUnboxF64Chk(bOp, true, null, src, tail(ar));
    const cr = xaAirH2lEmitFresh("b1", "l.fcmp", [[sym("imm-sym"), pred], [sym("var"), head(ar)], [sym("var"), head(br)]], tail(br));
    const tvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-t")]], tail(cr));
    const nvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], tail(tvr));
    return xaAirH2lEmitDst(dst, "val", "l.select", [[sym("var"), head(cr)], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], null, tail(nvr));
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const ar = xaAirH2lUnboxF64Chk(aOp, ka1, sblk, src, tail(brj));
    const br = xaAirH2lUnboxF64Chk(bOp, kb1, sblk, src, tail(ar));
    const cr = xaAirH2lEmitFresh("b1", "l.fcmp", [[sym("imm-sym"), pred], [sym("var"), head(ar)], [sym("var"), head(br)]], tail(br));
    const tvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-t")]], tail(cr));
    const nvr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], tail(tvr));
    const selr = xaAirH2lEmitFresh("val", "l.select", [[sym("var"), head(cr)], [sym("var"), head(tvr)], [sym("var"), head(nvr)]], tail(nvr));
    const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(selr)], src), tail(selr));
    const st2 = xaAirH2lOpenBlk(sblk, null, ["cold"], st1);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], aOp, bOp], st2);
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st3);
  }
}

/**
 * Lower `h.f64.unbox` by forwarding a cached unboxed `f64`, loading offset 3 for known f64, or guarding
 * with cold `rt_f64_unbox` fallback.
 */
export function xaAirH2lEmitF64Unbox(xOp: unknown, knownF64: unknown, dst: unknown, st: unknown): unknown {
  const uv = xaAirH2lLookupUnboxedF64(xOp, st);
  if (((!(uv === null)) && (!(dst === null)) && al_truthy(xaSbHasP(dst, xaAirH2lStLocalf(st))))) {
    return xaAirH2lStSetSubst(st, xaSbPut(dst, uv, xaAirH2lStSubst(st)));
  } else if ((!(uv === null))) {
    return xaAirH2lEmitDst(dst, "f64", "l.fsub", [[sym("var"), uv], [sym("imm-f"), "0.0"]], null, st);
  } else if (al_truthy(knownF64)) {
    return xaAirH2lEmitDst(dst, "f64", "l.load", [[sym("imm-type"), "f64"], xOp, [sym("imm-i"), 3n]], null, st);
  } else {
    const src = xaAirH2lStSrc(st);
    const brs = xaAirH2lFreshBlk(st);
    const sblk = head(brs);
    const brj = xaAirH2lFreshBlk(tail(brs));
    const jblk = head(brj);
    const fr = xaAirH2lUnboxF64Chk(xOp, null, sblk, src, tail(brj));
    const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fr)], src), tail(fr));
    const st2 = xaAirH2lOpenBlk(sblk, null, ["cold"], st1);
    const svr = xaAirH2lEmitFresh("f64", "call.rt", [[sym("imm-sym"), "rt_f64_unbox"], xOp], st2);
    const st3 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "f64", null]], null, st3);
  }
}

/**
 * Re-box an `i64` index operand back to `val` before lowering container ops (`h.vec.ref`/`set`,
 * `h.str.byte`) to runtime fallback calls.
 */
export function xaAirH2lBoxI64IdxOp(op: unknown, args: unknown, valtbl: unknown, st: unknown): unknown {
  if (((al_equal(op, "h.vec.ref") ||
      al_equal(op, "h.vec.set") ||
      al_equal(op, "h.vec.set.reuse") ||
      al_equal(op, "h.str.byte")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_equal(xaAirVOpType(nth(1n, args), valtbl), "i64"))) {
    const br = xaAirH2lBoxI64Idx(nth(1n, args), st);
    const vop = head(br);
    const nargs = (
      pairp(tail(tail(args)))
        ? cons(nth(0n, args), cons(vop, tail(tail(args))))
        : [nth(0n, args), vop]
    );
    return cons(nargs, tail(br));
  } else {
    return cons(args, st);
  }
}

/** Ensure FBIP in-place reuse ops (`*.reuse`) retain a `("reuse" t)` attribute when lowered to `call.rt`. */
export function xaAirH2lReuseAttrs(op: unknown, attrs: unknown): unknown {
  if (((al_equal(op, "h.vec.set.reuse") ||
      al_equal(op, "h.map.put.reuse") ||
      al_equal(op, "h.rev.reuse")) &&
    (xaAirVGetAttr(attrs, "reuse") === null) &&
    (!(al_truthy(xaAirVInListP("reuse", attrs)))))) {
    return cons(["reuse", true], attrs);
  } else {
    return attrs;
  }
}

/**
 * Extract a compile-time non-negative index within `[0, max-k]` from an `i64` immediate or constant
 * fixnum for direct-offset loads.
 */
export function xaAirH2lConstNonnegIdx(idxOp: unknown, isI64: unknown, bConst: unknown, maxK: unknown): unknown {
  if (al_truthy(isI64)) {
    if (al_eq(xaAirVOpTag(idxOp), sym("imm-i"))) {
      const k = xaAirVOpArg1(idxOp);
      if ((numberp(k) && (!f64p(k)) && (k >= 0n) && (k <= maxK))) {
        return k;
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (((!(bConst === null)) && (tail(bConst) >= 0n) && (tail(bConst) <= maxK))) {
    return tail(bConst);
  } else {
    return null;
  }
}

/**
 * Lower `rt_b_f64_to_str` to `rt_f64_to_str_raw` when the input is an unboxed/known f64 or known fixnum,
 * avoiding intermediate boxing.
 */
export function xaAirH2lEmitF64ToStr(ins: unknown, args: unknown, origArgs: unknown, dsts: unknown, facts: unknown, attrs: unknown, kmap: unknown, kfix1: unknown, bConst: unknown, src: unknown, st: unknown): unknown {
  const a0 = nth(1n, args);
  const oa0 = ((pairp(origArgs) && pairp(tail(origArgs))) ? nth(1n, origArgs) : a0);
  const uv = xaAirH2lLookupUnboxedF64(a0, st);
  const kf = al_or(xaAirH2lOpIsKindP(oa0, kmap, "f64"), () => xaAirH2lOpIsKindP(a0, kmap, "f64"));
  if ((!(uv === null))) {
    return xaAirH2lEmitFacts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), uv]], facts, attrs, st);
  } else if (al_truthy(kf)) {
    const fr = xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], a0, [sym("imm-i"), 3n]], st);
    return xaAirH2lEmitFacts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), head(fr)]], facts, attrs, tail(fr));
  } else if (al_truthy(kfix1)) {
    const fr = (
      (!(bConst === null))
        ? xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", [[sym("imm-i"), tail(bConst)]], st)
        : (() => {
          const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [a0], st);
          const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3n]], tail(wr));
          return xaAirH2lEmitFresh("f64", "l.cvt.f64.i64", [[sym("var"), head(sr)]], tail(sr));
        })()
    );
    return xaAirH2lEmitFacts(dsts, "call.rt", [[sym("imm-sym"), "rt_f64_to_str_raw"], [sym("var"), head(fr)]], facts, attrs, tail(fr));
  } else {
    return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st);
  }
}

/**
 * Dispatch one AIR-H instruction. Walk the fixed record spine once, and do not unpack
 * facts or attributes when an unchanged instruction can be forwarded verbatim.
 */
export function xaAirH2lInst(ins: unknown, valtbl: unknown, blocks: unknown, st: unknown): unknown {
  const fields = tail(ins);
  const opArgs = tail(fields);
  const argMeta = tail(opArgs);
  const meta = tail(argMeta);
  const op0 = head(opArgs);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const dsts = head(fields);
  const src = head(tail(meta));
  const st0 = xaAirH2lStSetSrc(st, src);
  const action = xaAirH2lVsAction(dsts, xaAirH2lStVs(st0));
  if (al_eq(action, sym("skip"))) {
    return st0;
  } else if ((!(action === null))) {
    return xaAirH2lEmitDst(head(head(dsts)), "b1", "l.eq", [[sym("imm-i"), 0n], [sym("imm-i"), (al_eq(action, true) ? 0n : 1n)]], null, st0);
  } else {
    const origArgs = head(argMeta);
    const subst = xaAirH2lStSubst(st0);
    const args = (
      ((origArgs === null) || (al_len(subst) === 0n))
        ? origArgs
        : xaAirH2lSubstScan(origArgs, origArgs, subst)
    );
    if ((al_truthy(stringEqAt(op, 0n, "l.")) ||
      al_equal(op, "h.const") ||
      al_equal(op, "call") ||
      al_equal(op, "call.clo"))) {
      return xaAirH2lEmitInst((al_eq(args, origArgs) ? ins : xaAirMkInst(dsts, op0, args, head(meta), src, nth(2n, meta))), st0);
    } else {
      return xaAirH2lInstH(ins, op0, op, dsts, origArgs, args, head(meta), src, nth(2n, meta), subst, valtbl, blocks, st0);
    }
  }
}

/** Lower simple H-ops before handing arithmetic and runtime specializations to the slow dispatch. */
// local
function xaAirH2lInstH(ins: unknown, op0: unknown, op: unknown, dsts: unknown, origArgs: unknown, args: unknown, facts: unknown, src: unknown, attrs: unknown, subst: unknown, valtbl: unknown, blocks: unknown, st0: unknown): unknown {
  if (al_equal(op, "h.refine")) {
    const a0 = nth(0n, args);
    if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
      pairp(dsts) &&
      (xaSbGetVal(head(head(dsts)), subst) === null))) {
      return xaAirH2lEmitInst((al_eq(args, origArgs) ? ins : xaAirMkInst(dsts, op0, args, facts, src, attrs)), st0);
    } else if (al_eq(xaAirVOpTag(a0), sym("var"))) {
      return st0;
    } else {
      const d0ty = (pairp(dsts) ? xaAirVDstType(head(dsts)) : null);
      const ty = ((d0ty === null) ? "val" : d0ty);
      if (al_equal(ty, "i64")) {
        return xaAirH2lEmitFacts(dsts, "l.add", [a0, [sym("imm-i"), 0n]], facts, attrs, st0);
      } else {
        return xaAirH2lEmitFacts(dsts, "h.const", [a0], facts, attrs, st0);
      }
    }
  } else if (al_equal(op, "h.check")) {
    const kind = xaAirVOpArg1(nth(0n, args));
    const xOp = nth(1n, args);
    const isVar = al_eq(xaAirVOpTag(xOp), sym("var"));
    const imr = (al_truthy(isVar) ? cons(null, st0) : xaAirH2lEmitFresh("val", "h.const", [xOp], st0));
    const chkOp = (al_truthy(isVar) ? xOp : [sym("var"), head(imr)]);
    const ir = xaAirH2lEmitIs(kind, chkOp, null, tail(imr));
    const cvar = head(ir);
    const bro = xaAirH2lFreshBlk(tail(ir));
    const oblk = head(bro);
    const i64P = al_equal(kind, "fix");
    const brt = (
      al_truthy(i64P)
        ? xaAirH2lFreshBlk(tail(bro))
        : xaAirH2lEnsureTypeTrapBlk("type", src, tail(bro))
    );
    const tblk = head(brt);
    const st1 = (
      al_truthy(i64P)
        ? (() => {
          const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(cvar, oblk, null, tblk, null, src), tail(brt));
          const __th_2 = xaAirH2lEmitTrapBlkVal(tblk, "i64", chkOp, src, __th_1);
          return xaAirH2lOpenBlk(oblk, null, null, __th_2);
        })()
        : (() => {
          const __th_1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(cvar, oblk, null, tblk, null, src), tail(brt));
          const __th_2 = xaAirH2lFinishLocalTrapBlk("type", tblk, src, __th_1);
          return xaAirH2lOpenBlk(oblk, null, null, __th_2);
        })()
    );
    if (al_truthy(isVar)) {
      return st1;
    } else {
      return xaAirH2lEmitFacts(dsts, "h.const", [xOp], facts, attrs, st1);
    }
  } else if (al_equal(op, "h.null?")) {
    const dst = (pairp(dsts) ? nth(0n, head(dsts)) : null);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [nth(0n, args)], st0);
    return xaAirH2lEmitDst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], attrs, tail(wr));
  } else if ((al_equal(op, "h.eq") || al_equal(op, "h.ne"))) {
    const dst = (pairp(dsts) ? nth(0n, head(dsts)) : null);
    const lcmp = (al_equal(op, "h.eq") ? "l.eq" : "l.ne");
    const ar = xaAirH2lEmitFresh("i64", "l.val.bits", [nth(0n, args)], st0);
    const br = xaAirH2lEmitFresh("i64", "l.val.bits", [nth(1n, args)], tail(ar));
    return xaAirH2lEmitDst(dst, "b1", lcmp, [[sym("var"), head(ar)], [sym("var"), head(br)]], attrs, tail(br));
  } else if (al_equal(op, "h.is")) {
    const dst = (pairp(dsts) ? nth(0n, head(dsts)) : null);
    const kind = xaAirVOpArg1(nth(0n, args));
    const xOp = nth(1n, args);
    return tail(xaAirH2lEmitIs(kind, xOp, dst, st0));
  } else if (al_equal(op, "h.cons")) {
    return xaAirH2lEmitCons(nth(0n, args), nth(1n, args), (pairp(dsts) ? nth(0n, head(dsts)) : null), facts, attrs, st0);
  } else if (al_equal(op, "h.equal")) {
    const dst = (pairp(dsts) ? nth(0n, head(dsts)) : null);
    const hasA0 = pairp(args);
    const hasA1 = (al_truthy(hasA0) ? pairp(tail(args)) : null);
    const dkm = xaAirH2lStDkmap(st0);
    const kb1 = (al_truthy(hasA1) ? xaAirH2lEqvImmBits(nth(1n, args), valtbl, blocks) : null);
    const kb0 = (
      ((kb1 === null) && al_truthy(hasA0))
        ? xaAirH2lEqvImmBits(nth(0n, args), valtbl, blocks)
        : null
    );
    const s1 = (al_truthy(hasA1) ? xaAirH2lShortStrConst(nth(1n, args), valtbl, blocks, dkm) : null);
    const s0 = (
      ((s1 === null) && al_truthy(hasA0))
        ? xaAirH2lShortStrConst(nth(0n, args), valtbl, blocks, dkm)
        : null
    );
    if (((!(kb1 === null)) && al_truthy(hasA0) && al_eq(xaAirVOpTag(nth(0n, args)), sym("var")))) {
      const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [nth(0n, args)], st0);
      return xaAirH2lEmitDst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), kb1]], attrs, tail(wr));
    } else if (((!(kb0 === null)) && al_truthy(hasA1) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))) {
      const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [nth(1n, args)], st0);
      return xaAirH2lEmitDst(dst, "b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), kb0]], attrs, tail(wr));
    } else if (((!(s1 === null)) &&
      al_truthy(hasA0) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), xaAirH2lStKmap(st0), valtbl, blocks, "string")))) {
      return xaAirH2lEmitEqualStr(nth(0n, args), s1, dst, st0);
    } else if (((!(s0 === null)) &&
      al_truthy(hasA1) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), xaAirH2lStKmap(st0), valtbl, blocks, "string")))) {
      return xaAirH2lEmitEqualStr(nth(1n, args), s0, dst, st0);
    } else {
      const srr = xaAirH2lEmitFresh("val", "call.rt", cons([sym("imm-sym"), "rt_b_equal"], args), st0);
      const swr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), head(srr)]], tail(srr));
      return xaAirH2lEmitDst(dst, "b1", "l.ne", [[sym("var"), head(swr)], [sym("imm-i"), 7n]], attrs, tail(swr));
    }
  } else if ((al_equal(op, "h.car") || al_equal(op, "h.cdr"))) {
    return xaAirH2lLowerCarCdr(op, dsts, origArgs, args, attrs, valtbl, blocks, st0);
  } else if ((al_equal(op, "h.vec.new") && (xaListLen(args) <= 12n))) {
    return xaAirH2lEmitVecNew(args, (pairp(dsts) ? nth(0n, head(dsts)) : null), facts, attrs, st0);
  } else {
    return xaAirH2lInstSlow(ins, op, dsts, origArgs, args, facts, src, attrs, valtbl, blocks, st0);
  }
}

/** Check the kind attribute and the operand's aliases before looking up its defining AIR instruction. */
export function xaAirH2lArgFixP(j: unknown, ak: unknown, origArgs: unknown, args: unknown, kmap: unknown, valtbl: unknown, blocks: unknown): unknown {
  return (
    al_equal(ak, "fix")
      ? true
      : al_or(
        xaAirH2lOpIsKindP(nth(j, origArgs), kmap, "fix"),
        () => (() => {
          const a = nth(j, args);
          return al_or(xaAirH2lOpIsKindP(a, kmap, "fix"), () => xaAirH2lOpKnownFixP(a, valtbl, blocks));
        })()
      )
  );
}

/**
 * Lower arithmetic, comparison, container-access, f64, and `call.rt` AIR-H ops requiring kind/constant analysis.
 * Dispatches non-arithmetic ops (`h.car`/`h.cdr`, `h.vec.*`, `h.str.*`, `h.map.get`, `h.f64.*`, `call.rt`) before
 * computing fixnum-pair metadata needed only by arithmetic and comparison ops.
 */
export function xaAirH2lInstSlow(ins: unknown, op: unknown, dsts: unknown, origArgs: unknown, args: unknown, facts: unknown, src: unknown, attrs: unknown, valtbl: unknown, blocks: unknown, st0: unknown): unknown {
  const kmap = xaAirH2lStKmap(st0);
  const dst = (pairp(dsts) ? nth(0n, head(dsts)) : null);
  const d0ty = (pairp(dsts) ? xaAirVDstType(head(dsts)) : null);
  const hasA0 = pairp(args);
  const hasA1 = (al_truthy(hasA0) ? pairp(tail(args)) : null);
  const ak0 = ((attrs === null) ? null : tail(xaAirVGetAttr(attrs, "k0")));
  const ak1 = ((attrs === null) ? null : tail(xaAirVGetAttr(attrs, "k1")));
  const ak2 = ((attrs === null) ? null : tail(xaAirVGetAttr(attrs, "k2")));
  if ((al_equal(op, "h.vec.len") && (!(xaAirH2lVsLenKnown(dst, st0) === null)))) {
    return xaAirH2lEmitConstLen(xaAirH2lVsLenKnown(dst, st0), dst, st0);
  } else if ((al_equal(op, "h.vec.len") &&
    al_truthy(hasA0) &&
    al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), kmap, valtbl, blocks, "vec")))) {
    const kvn = al_or(xaAirH2lKnownVecNewP(nth(0n, args), valtbl), () => xaAirH2lVsPlainP(dst, st0));
    const kv = (
      al_truthy(kvn)
        ? kvn
        : (
          al_equal(ak0, "vec")
            ? true
            : al_or(
              (pairp(origArgs) ? xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "vec") : null),
              () => al_or(
                (al_truthy(hasA0) ? xaAirH2lOpIsKindP(nth(0n, args), kmap, "vec") : null),
                () => (al_truthy(hasA0) ? al_bool((!(xaAirH2lVsHdrGet(nth(0n, args), st0) === null))) : null)
              )
            )
        )
    );
    return xaAirH2lEmitVecLen(nth(0n, args), dst, kvn, kv, st0);
  } else if ((al_equal(op, "h.vec.ref") &&
    al_truthy(hasA0) &&
    al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), kmap, valtbl, blocks, "vec")))) {
    const isI64 = al_equal(xaAirVOpType(nth(1n, args), valtbl), "i64");
    const bConst = (al_truthy(isI64) ? null : xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks));
    const kfix1 = ((!(bConst === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks));
    const kvn = al_or(xaAirH2lKnownVecNewP(nth(0n, args), valtbl), () => xaAirH2lVsPlainP(dst, st0));
    const kv = (
      al_truthy(kvn)
        ? kvn
        : (
          al_equal(ak0, "vec")
            ? true
            : al_or(
              (pairp(origArgs) ? xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "vec") : null),
              () => al_or(
                (al_truthy(hasA0) ? xaAirH2lOpIsKindP(nth(0n, args), kmap, "vec") : null),
                () => (al_truthy(hasA0) ? al_bool((!(xaAirH2lVsHdrGet(nth(0n, args), st0) === null))) : null)
              )
            )
        )
    );
    const ck0 = xaAirH2lConstNonnegIdx(nth(1n, args), isI64, bConst, 268435454n);
    const ck = ((ck0 === null) ? xaAirH2lVsNegk(dst, st0) : ck0);
    return xaAirH2lEmitVecRef(nth(0n, args), nth(1n, args), isI64, kfix1, kvn, kv, ck, dst, st0);
  } else if ((al_equal(op, "h.str.len") &&
    al_truthy(hasA0) &&
    al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), kmap, valtbl, blocks, "string")))) {
    const ks = (
      al_equal(ak0, "string")
        ? true
        : al_or(
          (pairp(origArgs) ? xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "string") : null),
          () => (al_truthy(hasA0) ? xaAirH2lOpIsKindP(nth(0n, args), kmap, "string") : null)
        )
    );
    return xaAirH2lEmitStrLen(nth(0n, args), dst, ks, st0);
  } else if ((al_equal(op, "h.str.byte") &&
    al_truthy(hasA0) &&
    al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), kmap, valtbl, blocks, "string")))) {
    const ks = (
      al_equal(ak0, "string")
        ? true
        : al_or(
          (pairp(origArgs) ? xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "string") : null),
          () => (al_truthy(hasA0) ? xaAirH2lOpIsKindP(nth(0n, args), kmap, "string") : null)
        )
    );
    const isI64 = al_equal(xaAirVOpType(nth(1n, args), valtbl), "i64");
    const bConst = (al_truthy(isI64) ? null : xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks));
    const kfix1 = ((!(bConst === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks));
    const ck = xaAirH2lConstNonnegIdx(nth(1n, args), isI64, bConst, 2147483600n);
    return xaAirH2lEmitStrByte(nth(0n, args), nth(1n, args), isI64, ks, kfix1, ck, dst, st0);
  } else if ((al_equal(op, "h.map.get") &&
    (al_equal(ak0, "map") ||
      (pairp(origArgs) && al_truthy(xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "map"))) ||
      (al_truthy(hasA0) && al_truthy(xaAirH2lOpIsKindP(nth(0n, args), kmap, "map")))))) {
    const ksym = (
      al_equal(ak1, "symbol")
        ? true
        : al_or(
          (
            pairp(origArgs)
              ? (
                pairp(tail(origArgs))
                  ? al_or(
                    xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "symbol"),
                    () => xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "sym")
                  )
                  : null
              )
              : null
          ),
          () => (
            al_truthy(hasA1)
              ? al_or(
                xaAirH2lOpIsKindP(nth(1n, args), kmap, "symbol"),
                () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "sym")
              )
              : null
          )
        )
    );
    const maySym = (
      (!al_truthy(hasA1))
        ? true
        : xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, "symbol")
    );
    if ((al_truthy(ksym) || al_truthy(maySym))) {
      return xaAirH2lEmitMapGet(nth(0n, args), nth(1n, args), ksym, dst, st0);
    } else {
      return xaAirH2lEmitMapGetRaw(nth(0n, args), nth(1n, args), dst, st0);
    }
  } else if ((al_equal(op, "h.f64.box") &&
    (xaListLen(args) === 1n) &&
    al_equal(xaAirVOpType(nth(0n, args), valtbl), "f64") &&
    ((d0ty === null) || al_equal(d0ty, "val")))) {
    const fv = (al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) ? xaAirVOpArg1(nth(0n, args)) : null);
    if ((fv === null)) {
      return xaAirH2lEmitFacts(dsts, "call.rt", cons([sym("imm-sym"), "rt_f64_box"], args), facts, attrs, st0);
    } else {
      return tail(xaAirH2lBoxF64To(fv, dst, facts, attrs, st0));
    }
  } else if ((al_equal(op, "h.f64.unbox") &&
    (xaListLen(args) === 1n) &&
    al_equal(xaAirVOpType(nth(0n, args), valtbl), "val") &&
    al_equal(d0ty, "f64") &&
    al_truthy(xaAirH2lOpMayBeKindP(nth(0n, args), kmap, valtbl, blocks, "f64")))) {
    const kf = (
      al_equal(ak0, "f64")
        ? true
        : al_or(
          (pairp(origArgs) ? xaAirH2lOpIsKindP(nth(0n, origArgs), kmap, "f64") : null),
          () => (al_truthy(hasA0) ? xaAirH2lOpIsKindP(nth(0n, args), kmap, "f64") : null)
        )
    );
    return xaAirH2lEmitF64Unbox(nth(0n, args), kf, dst, st0);
  } else if ((al_equal(op, "call.rt") &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    ((d0ty === null) || al_equal(d0ty, "val")) &&
    (xaAirVGetAttr(attrs, "cap") === null) &&
    pairp(args) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
    const cname = al_str(xaAirVOpArg1(nth(0n, args)));
    const f64Name = stringEqAt(cname, 0n, "rt_b_f64_");
    const blop = (al_truthy(f64Name) ? xaAirH2lF64BinLop(cname) : null);
    const cpred = (al_truthy(f64Name) ? xaAirH2lF64CmpPred(cname) : null);
    const tvk0 = xaAirH2lTvecRefKind(cname, args, origArgs, dsts, attrs, kmap, valtbl);
    const tvk = (
      ((tvk0 === null) &&
        (!(dst === null)) &&
        (xaListLen(args) === 3n) &&
        (al_equal(cname, "rt_b_at") || al_equal(cname, "rt_b_f64_vec_ref")) &&
        al_truthy(xaSbHasP(dst, xaAirH2lStElidebox(st0))))
        ? sym("f64")
        : tvk0
    );
    if ((al_equal(cname, "rt_b_numberp") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      if (al_truthy(xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks))) {
        return xaAirH2lEmitDst(dst, "val", "h.const", [[sym("imm-t")]], null, st0);
      } else {
        return xaAirH2lEmitNumberp(nth(1n, args), dst, st0);
      }
    } else if (((!(dst === null)) &&
      (!(xaAirH2lVsLenKnown(dst, st0) === null)) &&
      (al_truthy(xaAirH2lVsTlenRtP(cname)) || al_equal(cname, "rt_b_len")) &&
      (xaListLen(args) === 2n))) {
      return xaAirH2lEmitConstLen(xaAirH2lVsLenKnown(dst, st0), dst, st0);
    } else if (((al_equal(cname, "rt_b_i64_vec_len") || al_equal(cname, "rt_b_f64_vec_len")) &&
      (xaListLen(args) === 2n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      (!(dst === null)) &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, (al_equal(cname, "rt_b_i64_vec_len") ? "i64-vec" : "f64-vec"))))) {
      const kd = (al_equal(cname, "rt_b_i64_vec_len") ? "i64-vec" : "f64-vec");
      return xaAirH2lEmitTvecLen(nth(1n, args), xaAirH2lTlenSubtag(kd), xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, kd), cname, dst, st0);
    } else if (((!(tvk === null)) &&
      (((!(dst === null)) && al_truthy(xaSbHasP(dst, xaAirH2lStElidebox(st0)))) ||
        al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, (al_eq(tvk, sym("f64")) ? "f64-vec" : "i64-vec")))))) {
      const a1 = nth(2n, args);
      const c2 = xaAirH2lConstFixnum(a1, valtbl, blocks);
      const kf2 = (
        al_equal(ak2, "fix")
          ? true
          : (
            (!(c2 === null))
              ? true
              : al_or(xaAirH2lOpIsKindP(a1, kmap, "fix"), () => xaAirH2lOpKnownFixP(a1, valtbl, blocks))
          )
      );
      const ck1 = xaAirH2lConstNonnegIdx(a1, null, c2, 268435454n);
      const ck = ((ck1 === null) ? xaAirH2lVsNegk(dst, st0) : ck1);
      const known = (
        al_equal(cname, "rt_b_at")
          ? al_bool((!(tvk0 === null)))
          : xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, (al_eq(tvk, sym("f64")) ? "f64-vec" : "i64-vec"))
      );
      const inb = ((!(ck === null)) ? xaAirH2lVsInbP(dst, st0) : null);
      return xaAirH2lEmitTvecRef(tvk, cname, nth(1n, args), a1, known, ck, kf2, inb, dst, facts, attrs, st0);
    } else if ((al_equal(cname, "rt_b_len") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      const a0 = nth(1n, args);
      const oa0 = ((pairp(origArgs) && pairp(tail(origArgs))) ? nth(1n, origArgs) : a0);
      const ks = (
        al_equal(ak1, "string")
          ? true
          : al_or(
            xaAirH2lOpIsKindP(oa0, kmap, "string"),
            () => al_or(
              xaAirH2lOpIsKindP(oa0, kmap, "str"),
              () => al_or(xaAirH2lOpIsKindP(a0, kmap, "string"), () => xaAirH2lOpIsKindP(a0, kmap, "str"))
            )
          )
      );
      const kvn = al_or(xaAirH2lKnownVecNewP(a0, valtbl), () => xaAirH2lVsPlainP(dst, st0));
      const kv = (
        al_truthy(kvn)
          ? kvn
          : (
            al_equal(ak1, "vec")
              ? true
              : al_or(
                xaAirH2lOpIsKindP(oa0, kmap, "vec"),
                () => al_or(
                  xaAirH2lOpIsKindP(a0, kmap, "vec"),
                  () => al_bool((!(xaAirH2lVsHdrGet(a0, st0) === null)))
                )
              )
          )
      );
      const tl = xaAirH2lArgTlenKind(1n, ak1, origArgs, args, kmap);
      if (al_truthy(ks)) {
        return xaAirH2lEmitStrLen(a0, dst, true, st0);
      } else if (al_truthy(kv)) {
        return xaAirH2lEmitVecLen(a0, dst, kvn, true, st0);
      } else if (((!(tl === null)) && (!(dst === null)))) {
        return xaAirH2lEmitTvecLen(a0, xaAirH2lTlenSubtag(tl), true, cname, dst, st0);
      } else {
        return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0);
      }
    } else if ((al_equal(cname, "rt_b_nth") &&
      (xaListLen(args) === 3n) &&
      al_eq(xaAirVOpTag(nth(2n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(2n, args), kmap, valtbl, blocks, "pair")) &&
      al_truthy((() => {
        const c = xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks);
        return (pairp(c) && (al_bool((tail(c) >= 0n)) && al_bool((tail(c) <= 3n))));
      })()))) {
      return xaAirH2lEmitNth(tail(xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks)), nth(2n, args), dst, st0);
    } else if ((al_equal(cname, "rt_b_at") &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
      const a0 = nth(1n, args);
      const a1 = nth(2n, args);
      const oa0 = ((pairp(origArgs) && pairp(tail(origArgs))) ? nth(1n, origArgs) : a0);
      const ks = (
        al_equal(ak1, "string")
          ? true
          : al_or(
            xaAirH2lOpIsKindP(oa0, kmap, "string"),
            () => al_or(
              xaAirH2lOpIsKindP(oa0, kmap, "str"),
              () => al_or(xaAirH2lOpIsKindP(a0, kmap, "string"), () => xaAirH2lOpIsKindP(a0, kmap, "str"))
            )
          )
      );
      const kvn = al_or(xaAirH2lKnownVecNewP(a0, valtbl), () => xaAirH2lVsPlainP(dst, st0));
      const kv = (
        al_truthy(kvn)
          ? kvn
          : (
            al_equal(ak1, "vec")
              ? true
              : al_or(
                xaAirH2lOpIsKindP(oa0, kmap, "vec"),
                () => al_or(
                  xaAirH2lOpIsKindP(a0, kmap, "vec"),
                  () => al_bool((!(xaAirH2lVsHdrGet(a0, st0) === null)))
                )
              )
          )
      );
      const c2 = xaAirH2lConstFixnum(a1, valtbl, blocks);
      const kf2 = (
        al_equal(ak2, "fix")
          ? true
          : (
            (!(c2 === null))
              ? true
              : al_or(xaAirH2lOpIsKindP(a1, kmap, "fix"), () => xaAirH2lOpKnownFixP(a1, valtbl, blocks))
          )
      );
      const ck = xaAirH2lConstNonnegIdx(a1, null, c2, 268435454n);
      if (al_truthy(ks)) {
        return xaAirH2lEmitStrByte(a0, a1, null, true, kf2, ck, dst, st0);
      } else if (al_truthy(kv)) {
        return xaAirH2lEmitVecRef(a0, a1, null, kf2, kvn, true, ck, dst, st0);
      } else if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
        al_eq(xaAirVOpTag(a1), sym("var")) &&
        (!(dst === null)) &&
        al_truthy(xaAirH2lOpMayBeKindP(a0, kmap, valtbl, blocks, "vec")))) {
        return xaAirH2lEmitAtFast(a0, a1, ck, kf2, dst, st0);
      } else {
        return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0);
      }
    } else if (((al_equal(cname, "rt_fbip_u8_vec_set") || al_equal(cname, "rt_fbip_i64_vec_set")) &&
      (xaListLen(args) === 4n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(3n, args), valtbl), "val"))) {
      return xaAirH2lEmitPackedSet(cname, args, dst, st0);
    } else if ((al_equal(cname, "rt_fbip_strbuf_push_byte") &&
      (!(dst === null)) &&
      (xaListLen(args) === 3n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
      const bOp = nth(2n, args);
      const kf = (
        al_equal(ak2, "fix")
          ? true
          : al_or(xaAirH2lOpIsKindP(bOp, kmap, "fix"), () => xaAirH2lOpKnownFixP(bOp, valtbl, blocks))
      );
      return xaAirH2lEmitStrbufPushByte(args, kf, dst, st0);
    } else if ((al_equal(cname, "rt_b_bytes_u32_at") &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "string")))) {
      const idx = nth(2n, args);
      const c = xaAirH2lConstFixnum(idx, valtbl, blocks);
      const ck = xaAirH2lConstNonnegIdx(idx, null, c, 268435450n);
      const kf = (al_equal(ak2, "fix") ? true : xaAirH2lOpKnownFixP(idx, valtbl, blocks));
      return xaAirH2lEmitStrWord(nth(1n, args), idx, null, true, kf, ck, "i32", cname, dst, st0);
    } else if ((al_equal(cname, "rt_b_bytes_skip_ws") &&
      (xaListLen(args) === 3n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, "string")))) {
      const a0 = nth(1n, args);
      const a1 = nth(2n, args);
      const oa0 = ((pairp(origArgs) && pairp(tail(origArgs))) ? nth(1n, origArgs) : a0);
      const oa1 = (
        (pairp(origArgs) && pairp(tail(origArgs)) && pairp(tail(tail(origArgs))))
          ? nth(2n, origArgs)
          : a1
      );
      const ks = (
        al_equal(ak1, "string")
          ? true
          : al_or(
            xaAirH2lOpIsKindP(oa0, kmap, "string"),
            () => al_or(
              xaAirH2lOpIsKindP(oa0, kmap, "str"),
              () => al_or(xaAirH2lOpIsKindP(a0, kmap, "string"), () => xaAirH2lOpIsKindP(a0, kmap, "str"))
            )
          )
      );
      const kf = (
        al_equal(ak2, "fix")
          ? true
          : al_or(
            xaAirH2lOpIsKindP(oa1, kmap, "fix"),
            () => al_or(xaAirH2lOpIsKindP(a1, kmap, "fix"), () => xaAirH2lOpKnownFixP(a1, valtbl, blocks))
          )
      );
      return xaAirH2lEmitSkipWs(a0, a1, ks, kf, dst, st0);
    } else if ((al_equal(cname, "rt_b_f64") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      const bConst = xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks);
      const kfix1 = ((!(bConst === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks));
      if (al_truthy(kfix1)) {
        return xaAirH2lEmitF64FromFix(nth(1n, args), bConst, dst, facts, attrs, st0);
      } else if (((!(dst === null)) && al_truthy(xaSbHasP(dst, xaAirH2lStElidebox(st0))))) {
        return xaAirH2lEmitF64DynUnboxed(nth(1n, args), dst, st0);
      } else {
        return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0);
      }
    } else if ((al_equal(cname, "rt_b_f64_to_str") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      const bConst = xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks);
      const kfix1 = ((!(bConst === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks));
      return xaAirH2lEmitF64ToStr(ins, args, origArgs, dsts, facts, attrs, kmap, kfix1, bConst, src, st0);
    } else if (((!(blop === null)) &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, "f64")) &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(2n, args), kmap, valtbl, blocks, "f64")))) {
      const ka = al_or(
        xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
        () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
      );
      const kb = al_or(
        xaAirH2lOpIsKindP(nth(2n, origArgs), kmap, "f64"),
        () => xaAirH2lOpIsKindP(nth(2n, args), kmap, "f64")
      );
      return xaAirH2lEmitF64Bin(blop, cname, nth(1n, args), nth(2n, args), ka, kb, dst, facts, attrs, st0);
    } else if ((al_equal(cname, "rt_b_f64_sqrt") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, "f64")))) {
      const ka = al_or(
        xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
        () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
      );
      return xaAirH2lEmitF64Sqrt(nth(1n, args), ka, dst, facts, attrs, st0);
    } else if (((!(cpred === null)) &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(1n, args), kmap, valtbl, blocks, "f64")) &&
      al_truthy(xaAirH2lOpMayBeKindP(nth(2n, args), kmap, valtbl, blocks, "f64")))) {
      const ka = al_or(
        xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
        () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
      );
      const kb = al_or(
        xaAirH2lOpIsKindP(nth(2n, origArgs), kmap, "f64"),
        () => xaAirH2lOpIsKindP(nth(2n, args), kmap, "f64")
      );
      return xaAirH2lEmitF64Cmp(cpred, cname, nth(1n, args), nth(2n, args), ka, kb, dst, st0);
    } else {
      return xaAirH2lEmitInst(xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs), st0);
    }
  } else {
    const fxP = stringEqAt(op, 0n, "h.fx.");
    const gai = (al_truthy(fxP) ? null : xaAirH2lGenArithInfoAttrs(op, attrs));
    const gci = (al_truthy(fxP) ? null : xaAirH2lGenCmpInfo(op));
    if (((al_truthy(fxP) &&
        ((!(xaAirH2lFxBinLOp(op) === null)) ||
          (!(xaAirH2lFxCmpLOp(op) === null)) ||
          al_equal(op, "h.fx.mul") ||
          al_equal(op, "h.fx.shl") ||
          al_equal(op, "h.fx.shr") ||
          al_equal(op, "h.fx.div") ||
          al_equal(op, "h.fx.mod"))) ||
      (!(gai === null)) ||
      (!(gci === null)) ||
      al_equal(op, "h.div") ||
      al_equal(op, "h.mod"))) {
      const aConst = (al_truthy(hasA0) ? xaAirH2lConstFixnum(nth(0n, args), valtbl, blocks) : null);
      const bConst = (al_truthy(hasA1) ? xaAirH2lConstFixnum(nth(1n, args), valtbl, blocks) : null);
      const kfix0 = ((!(aConst === null)) ? true : xaAirH2lArgFixP(0n, ak0, origArgs, args, kmap, valtbl, blocks));
      const kfix1 = ((!(bConst === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks));
      const dvp = (
        (al_equal(op, "h.fx.eq") && (!(dst === null)))
          ? xaAirH2lFxEq0Mod(origArgs, args, aConst, bConst, valtbl, blocks, xaAirH2lStSubst(st0))
          : null
      );
      if ((!(dvp === null))) {
        return xaAirH2lEmitFxDivisible(head(dvp), tail(dvp), dst, st0);
      } else if ((!(gai === null))) {
        return xaAirH2lEmitGenArith(gai, nth(0n, args), nth(1n, args), dst, kfix0, kfix1, aConst, bConst, st0);
      } else if ((!(gci === null))) {
        return xaAirH2lEmitGenCmp(gci, nth(0n, args), nth(1n, args), dst, kfix0, kfix1, aConst, bConst, st0);
      } else if ((al_equal(op, "h.div") || al_equal(op, "h.mod"))) {
        return xaAirH2lEmitGenDivmod(al_equal(op, "h.div"), nth(0n, args), nth(1n, args), dst, kfix0, kfix1, aConst, bConst, st0);
      } else {
        return xaAirH2lEmitFx(op, nth(0n, args), nth(1n, args), dst, attrs, kfix0, kfix1, aConst, bConst, st0);
      }
    } else {
      const rtn = xaAirH2lRtOpName(op, args);
      if ((rtn === null)) {
        return xaAirH2lEmitInst((al_eq(args, origArgs) ? ins : xaAirMkInst(dsts, xaAirInstOp(ins), args, facts, src, attrs)), st0);
      } else {
        const br = xaAirH2lBoxI64IdxOp(op, args, valtbl, st0);
        const rargs = head(br);
        const st1 = tail(br);
        const rattrs = xaAirH2lReuseAttrs(op, attrs);
        return xaAirH2lEmitFacts(dsts, "call.rt", cons([sym("imm-sym"), rtn], rargs), facts, rattrs, st1);
      }
    }
  }
}

/**
 * Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, or
 * `'bin`) that can read `f64-unbox-map` directly.
 */
export function xaAirH2lIsF64ConsumerOpP(op: unknown, args: unknown, dsts: unknown, attrs: unknown, valtbl: unknown): unknown {
  if ((al_equal(op, "h.f64.unbox") &&
    (xaListLen(args) === 1n) &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_equal(xaAirVOpType(nth(0n, args), valtbl), "val") &&
    al_equal(xaAirVDstType(head(dsts)), "f64"))) {
    return sym("unbox");
  } else if ((al_equal(op, "call.rt") &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_truthy((() => {
      const d0ty = xaAirVDstType(head(dsts));
      return (al_bool((d0ty === null)) || al_equal(d0ty, "val"));
    })()) &&
    (xaAirVGetAttr(attrs, "cap") === null) &&
    pairp(args) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
    const cname = al_str(xaAirVOpArg1(nth(0n, args)));
    if ((al_equal(cname, "rt_b_f64_sqrt") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      return sym("sqrt");
    } else if ((al_equal(cname, "rt_b_f64_to_str") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      return sym("f64-to-str");
    } else if ((((!(xaAirH2lF64BinLop(cname) === null)) || (!(xaAirH2lF64CmpPred(cname) === null))) &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
      return sym("bin");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, `rt_b_f64`, or a
 * typed `f64-vec` element read) eligible for box elision.
 */
export function xaAirH2lIsF64BoxCandP(op: unknown, args: unknown, origArgs: unknown, dsts: unknown, attrs: unknown, valtbl: unknown, blocks: unknown, kmap: unknown): unknown {
  if ((!(pairp(dsts) && (tail(dsts) === null)))) {
    return null;
  } else {
    const d0ty = xaAirVDstType(head(dsts));
    if ((al_equal(op, "h.f64.box") &&
      (xaListLen(args) === 1n) &&
      al_equal(xaAirVOpType(nth(0n, args), valtbl), "f64") &&
      ((d0ty === null) || al_equal(d0ty, "val")) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("var")))) {
      return true;
    } else if ((al_equal(op, "call.rt") &&
      ((d0ty === null) || al_equal(d0ty, "val")) &&
      (xaAirVGetAttr(attrs, "cap") === null) &&
      pairp(args) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
      const cname = al_str(xaAirVOpArg1(nth(0n, args)));
      if (((!(xaAirH2lF64BinLop(cname) === null)) &&
        (xaListLen(args) === 3n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
        al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
        return (
          al_truthy(al_or(
            xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
            () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
          ))
            ? al_or(
              xaAirH2lOpIsKindP(nth(2n, origArgs), kmap, "f64"),
              () => xaAirH2lOpIsKindP(nth(2n, args), kmap, "f64")
            )
            : null
        );
      } else if ((al_equal(cname, "rt_b_f64_sqrt") &&
        (xaListLen(args) === 2n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
        return al_or(
          xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
          () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
        );
      } else if ((al_equal(cname, "rt_b_f64") &&
        (xaListLen(args) === 2n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
        return true;
      } else if (al_eq(xaAirH2lTvecRefKind(cname, args, origArgs, dsts, attrs, kmap, valtbl), sym("f64"))) {
        return true;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Boxes of raw f64 parameters may unbox from their dominating parameter in every block. */
// local
function xaAirH2lPboxAdd(op: unknown, dst: unknown, args: unknown, valtbl: unknown, pbox: unknown): unknown {
  if ((al_equal(op, "h.f64.box") &&
    pairp(args) &&
    (tail(args) === null) &&
    al_eq(xaAirVOpTag(head(args)), sym("var")))) {
    const name = xaAirVOpArg1(head(args));
    const ve = xaAirVValEntry(name, valtbl);
    if (((!(ve === null)) &&
      al_equal(al_str(nth(1n, ve)), "f64") &&
      al_equal(al_str(nth(5n, ve)), "param"))) {
      return mapPut(pbox, dst, name);
    } else {
      return pbox;
    }
  } else {
    return pbox;
  }
}

/** Confirm post-propagation box-elision candidates and collect raw parameter boxes from the same shortlist. */
// local
function xaAirH2lF64Sites(sites: unknown, valtbl: unknown, blocks: unknown, subst: unknown, kmap: unknown, defBlk: unknown, cands: unknown, pbox: unknown): unknown {
  if ((sites === null)) {
    return [defBlk, cands, pbox];
  } else {
    const site = head(sites);
    const ins = tail(site);
    const dsts = xaAirInstDsts(ins);
    const dst = head(head(dsts));
    const op = al_str(xaAirInstOp(ins));
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const cand = xaAirH2lIsF64BoxCandP(op, args, origArgs, dsts, xaAirInstAttrs(ins), valtbl, blocks, kmap);
    return xaAirH2lF64Sites(tail(sites), valtbl, blocks, subst, kmap, (al_truthy(cand) ? mapPut(defBlk, dst, head(site)) : defBlk), (al_truthy(cand) ? cons(dst, cands) : cands), xaAirH2lPboxAdd(op, dst, origArgs, valtbl, pbox));
  }
}

/**
 * Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
 * requiring a boxed representation.
 */
export function xaAirH2lMarkVarsStk(stk: unknown, subst: unknown, mustBox: unknown): unknown {
  if ((stk === null)) {
    return mustBox;
  } else {
    const opnd = head(stk);
    const rem = tail(stk);
    if ((!pairp(opnd))) {
      return xaAirH2lMarkVarsStk(rem, subst, mustBox);
    } else {
      const tag = head(opnd);
      if (al_eq(tag, sym("var"))) {
        const vn = nth(1n, opnd);
        const rv = xaAirH2lResolveVar(vn, subst, 0n);
        const mb1 = xaSbPut(vn, true, mustBox);
        return xaAirH2lMarkVarsStk(rem, subst, (al_equal(rv, vn) ? mb1 : xaSbPut(rv, true, mb1)));
      } else if (al_eq(tag, sym("blk-ref"))) {
        return xaAirH2lMarkVarsStk(xaAppendFast(nth(2n, opnd), rem), subst, mustBox);
      } else if (al_eq(tag, sym("sw-arm"))) {
        return xaAirH2lMarkVarsStk(cons(nth(2n, opnd), rem), subst, mustBox);
      } else {
        return xaAirH2lMarkVarsStk(rem, subst, mustBox);
      }
    }
  }
}

/**
 * Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
 * substitution alias, or pairs with a non-f64 sibling.
 */
export function xaAirH2lMarkF64Arg(opnd: unknown, origOpnd: unknown, b: unknown, otherOp: unknown, otherOrigOp: unknown, isBin: unknown, defBlk: unknown, kmap: unknown, pbox: unknown, mustBox: unknown): unknown {
  const mb0 = (
    (al_eq(xaAirVOpTag(origOpnd), sym("var")) &&
      ((!(al_eq(xaAirVOpTag(opnd), sym("var")))) ||
        (!(al_equal(xaAirVOpArg1(origOpnd), xaAirVOpArg1(opnd))))))
      ? xaSbPut(xaAirVOpArg1(origOpnd), true, mustBox)
      : mustBox
  );
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return mb0;
  } else {
    const vn = xaAirVOpArg1(opnd);
    const db = xaSbGetVal(vn, defBlk);
    if ((((db === null) || (!(db === b))) && (!(al_truthy(xaSbHasP(vn, pbox)))))) {
      return xaSbPut(vn, true, mb0);
    } else if ((al_truthy(isBin) &&
      (!(al_truthy(xaAirH2lOpIsKindP(otherOrigOp, kmap, "f64")) ||
        al_truthy(xaAirH2lOpIsKindP(otherOp, kmap, "f64")))))) {
      return xaSbPut(vn, true, mb0);
    } else {
      return mb0;
    }
  }
}

/**
 * Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
 * as `must-box`.
 */
export function xaAirH2lScanF64UsesInsts(insts: unknown, i: unknown, n: unknown, b: unknown, valtbl: unknown, subst: unknown, defBlk: unknown, kmap: unknown, pbox: unknown, mustBox: unknown): unknown {
  if ((i >= n)) {
    return mustBox;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const dsts = xaAirInstDsts(ins);
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const ckind = xaAirH2lIsF64ConsumerOpP(op, args, dsts, xaAirInstAttrs(ins), valtbl);
    const nmb = (al_eq(ckind, sym("unbox")) ? xaAirH2lMarkF64Arg(nth(0n, args), nth(0n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("sqrt")) ? xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("f64-to-str")) ? xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("bin")) ? (() => {
      const mb1 = xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, nth(2n, args), nth(2n, origArgs), true, defBlk, kmap, pbox, mustBox);
      return xaAirH2lMarkF64Arg(nth(2n, args), nth(2n, origArgs), b, nth(1n, args), nth(1n, origArgs), true, defBlk, kmap, pbox, mb1);
    })() : xaAirH2lMarkVarsStk(origArgs, subst, mustBox)))));
    return xaAirH2lScanF64UsesInsts(insts, al_wrap((i + 1n)), n, b, valtbl, subst, defBlk, kmap, pbox, nmb);
  }
}

/**
 * Mark the edge arguments of one `blk-ref` as `must-box`, except an argument defined in this block `b` that flows into
 * an unboxed f64 parameter (`conv`): its raw value is still in the block's `f64-unbox-map` at the terminator.
 */
export function xaAirH2lFpMarkEdgeArgs(args: unknown, qs: unknown, b: unknown, subst: unknown, defBlk: unknown, conv: unknown, mustBox: unknown): unknown {
  if ((args === null)) {
    return mustBox;
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    const rv = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirH2lResolveVar(xaAirVOpArg1(a), subst, 0n) : null);
    const keep = (
      (!(rv === null))
        ? (
          pairp(q)
            ? (al_truthy(xaSbHasP(nth(0n, q), conv)) ? al_equal(xaSbGetVal(rv, defBlk), b) : null)
            : null
        )
        : null
    );
    return xaAirH2lFpMarkEdgeArgs(tail(args), (pairp(qs) ? tail(qs) : null), b, subst, defBlk, conv, (al_truthy(keep) ? mustBox : xaAirH2lMarkVarsStk([a], subst, mustBox)));
  }
}

/** Mark terminator operands as `must-box` (see `xa-air-h2l-fp-mark-edge-args` for edges into unboxed f64 params). */
export function xaAirH2lFpMarkTerm(ops: unknown, b: unknown, subst: unknown, defBlk: unknown, conv: unknown, bpm: unknown, mustBox: unknown): unknown {
  if ((ops === null)) {
    return mustBox;
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      return xaAirH2lFpMarkTerm(tail(ops), b, subst, defBlk, conv, bpm, xaAirH2lFpMarkEdgeArgs(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), b, subst, defBlk, conv, mustBox));
    } else if ((pairp(o) && al_eq(head(o), sym("sw-arm")))) {
      return xaAirH2lFpMarkTerm(cons(nth(2n, o), tail(ops)), b, subst, defBlk, conv, bpm, mustBox);
    } else {
      return xaAirH2lFpMarkTerm(tail(ops), b, subst, defBlk, conv, bpm, xaAirH2lMarkVarsStk([o], subst, mustBox));
    }
  }
}

/**
 * Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
 * box-elision analysis.
 */
export function xaAirH2lScanF64UsesBlks(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, subst: unknown, defBlk: unknown, kmap: unknown, conv: unknown, bpm: unknown, pbox: unknown, mustBox: unknown): unknown {
  if ((b >= nb)) {
    return mustBox;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const mb1 = xaAirH2lScanF64UsesInsts(insts, 0n, al_len(insts), b, valtbl, subst, defBlk, kmap, pbox, mustBox);
    const term = xaAirBlkTerm(blk);
    const mb2 = ((term === null) ? mb1 : ((al_len(conv) === 0n) ? xaAirH2lMarkVarsStk(xaAirTermArgs(term), subst, mb1) : xaAirH2lFpMarkTerm(xaAirTermArgs(term), b, subst, defBlk, conv, bpm, mb1)));
    return xaAirH2lScanF64UsesBlks(blocks, al_wrap((b + 1n)), nb, valtbl, subst, defBlk, kmap, conv, bpm, pbox, mb2);
  }
}

/** Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`. */
export function xaAirH2lBuildElideSet(cands: XaAirLStrList, mustBox: XaAirLStrSet, acc: XaAirLStrSet): XaAirLStrSet {
  if ((cands === null)) {
    return acc;
  } else {
    const v = head(cands);
    return xaAirH2lBuildElideSet(tail(cands), mustBox, (mustBox.has(v) ? acc : mapPut(acc, v, true)));
  }
}

/** For converted loop edges, preserve the same-block test even when substitution roots are not box candidates. */
// local
function xaAirH2lSingleDefBlocks(blocks: unknown, b: unknown, nb: unknown, insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i < n)) {
    const ds = xaAirInstDsts(al_vec_ref(insts, i));
    return xaAirH2lSingleDefBlocks(blocks, b, nb, insts, al_wrap((i + 1n)), n, ((pairp(ds) && (tail(ds) === null)) ? mapPut(acc, head(head(ds)), al_wrap((b - 1n))) : acc));
  } else if ((b >= nb)) {
    return acc;
  } else {
    const v = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirH2lSingleDefBlocks(blocks, al_wrap((b + 1n)), nb, v, 0n, al_len(v), acc);
  }
}

/** Compute the subset of box candidates whose uses can consume their unboxed representations. */
// local
function xaAirH2lF64ElideSet(blocks: unknown, nb: unknown, valtbl: unknown, subst: unknown, kmap: unknown, conv: unknown, bpm: unknown, info: unknown): unknown {
  const cands = nth(1n, info);
  if ((cands === null)) {
    return new Map();
  } else {
    const defs = (
      (al_len(conv) === 0n)
        ? head(info)
        : xaAirH2lSingleDefBlocks(blocks, 0n, nb, null, 0n, 0n, new Map())
    );
    const mb = xaAirH2lScanF64UsesBlks(blocks, 0n, nb, valtbl, subst, defs, kmap, conv, bpm, nth(2n, info), new Map());
    return xaAirH2lBuildElideSet(cands, mb, new Map());
  }
}

/** Drop candidates used by an instruction or terminator of another block. */
export function xaAirH2lLocalfPrune(blocks: unknown, b: unknown, nb: unknown, cands: unknown): unknown {
  if ((b >= nb)) {
    return cands;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const c1 = xaAirH2lLocalfPruneInsts(xaAirBlkInsts(blk), 0n, b, cands);
    return xaAirH2lLocalfPrune(blocks, al_wrap((b + 1n)), nb, ((term === null) ? c1 : xaAirH2lLocalfPruneOps(xaAirTermArgs(term), b, c1)));
  }
}

/** Prune over one block's instruction operands. */
export function xaAirH2lLocalfPruneInsts(insts: unknown, i: unknown, b: unknown, cands: unknown): unknown {
  if ((i >= al_len(insts))) {
    return cands;
  } else {
    return xaAirH2lLocalfPruneInsts(insts, al_wrap((i + 1n)), b, xaAirH2lLocalfPruneOps(xaAirInstArgs(al_vec_ref(insts, i)), b, cands));
  }
}

/** Prune over an operand list (nested `blk-ref`/`sw-arm` arguments included). */
export function xaAirH2lLocalfPruneOps(ops: unknown, b: unknown, cands: unknown): unknown {
  if ((ops === null)) {
    return cands;
  } else {
    const o = head(ops);
    if ((!pairp(o))) {
      return xaAirH2lLocalfPruneOps(tail(ops), b, cands);
    } else if (al_eq(head(o), sym("var"))) {
      const db = xaSbGetVal(nth(1n, o), cands);
      return xaAirH2lLocalfPruneOps(tail(ops), b, (((db === null) || (db === b)) ? cands : mapDel(cands, nth(1n, o))));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lLocalfPruneOps(xaAppendFast(nth(2n, o), tail(ops)), b, cands);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lLocalfPruneOps(cons(nth(2n, o), tail(ops)), b, cands);
    } else {
      return xaAirH2lLocalfPruneOps(tail(ops), b, cands);
    }
  }
}

/** Union of two `name -> raw` maps (entries of `b` win). */
export function xaAirH2lMergeMaps(ks: unknown, b: unknown, a: unknown): unknown {
  if ((ks === null)) {
    return a;
  } else {
    return xaAirH2lMergeMaps(tail(ks), b, xaSbPut(head(ks), xaSbGetVal(head(ks), b), a));
  }
}

/** Map block names to their AIR-H parameter lists (edge positions -> target parameters). */
export function xaAirH2lFpBparams(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    return xaAirH2lFpBparams(blocks, al_wrap((b + 1n)), nb, xaSbPut(xaAirBlkName(blk), xaAirBlkParams(blk), acc));
  }
}

/** True when an operand list holds only SSA variables. */
export function xaAirH2lFpAllVarsP(ops: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("var"))) {
    return xaAirH2lFpAllVarsP(tail(ops));
  } else {
    return null;
  }
}

/** Unbox only arguments of unconditional jumps; a load on a conditional edge could execute on its untaken path. */
// local
function xaAirH2lFpEdgesOkP(edges: unknown, nps: unknown, blocks: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else {
    const edge = head(edges);
    const args = tail(edge);
    const term = xaAirBlkTerm(al_vec_ref(blocks, head(edge)));
    return (
      al_equal(al_str(xaAirTermOp(term)), "jump")
        ? (
          (xaListLen(args) === nps)
            ? (al_truthy(xaAirH2lFpAllVarsP(args)) ? xaAirH2lFpEdgesOkP(tail(edges), nps, blocks) : null)
            : null
        )
        : null
    );
  }
}

/** Add a block's `val` parameters whose kind is `f64` to the candidate set. */
export function xaAirH2lFpCandParams(ps: unknown, kmap: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const p = head(ps);
    return xaAirH2lFpCandParams(tail(ps), kmap, (
      (al_equal(al_str(nth(1n, p)), "val") && al_equal(xaSbGetVal(nth(0n, p), kmap), "f64"))
        ? xaSbPut(nth(0n, p), true, acc)
        : acc
    ));
  }
}

/**
 * Candidate parameters of non-entry, non-handler `loop-header` blocks that no instruction operand names, that only
 * unconditional `jump`s enter, and whose incoming edges all pass one variable per parameter.
 */
// local
function xaAirH2lFpCands(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, kmap: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    const attrs = xaAirBlkAttrs(blk);
    const edges = xaSbGetVal(bname, emap);
    const ok = (
      pairp(ps)
        ? (
          pairp(edges)
            ? (
              al_truthy(xaAirVHasAttrP(attrs, "loop-header"))
                ? (
                  (!(al_truthy(xaAirVHasAttrP(attrs, "handler"))))
                    ? ((xaSbGetVal(bname, irefs) === null) ? xaAirH2lFpEdgesOkP(edges, xaListLen(ps), blocks) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xaAirH2lFpCands(blocks, al_wrap((b + 1n)), nb, emap, irefs, kmap, (al_truthy(ok) ? xaAirH2lFpCandParams(ps, kmap, acc) : acc));
  }
}

/** Mark every candidate variable occurring anywhere in an operand stack (nested `blk-ref`/`sw-arm` included) as bad. */
export function xaAirH2lFpBadOps(stk: unknown, cands: unknown, bad: unknown): unknown {
  if ((stk === null)) {
    return bad;
  } else {
    const o = head(stk);
    const rem = tail(stk);
    if ((!pairp(o))) {
      return xaAirH2lFpBadOps(rem, cands, bad);
    } else if (al_eq(head(o), sym("var"))) {
      return xaAirH2lFpBadOps(rem, cands, (al_truthy(xaSbHasP(nth(1n, o), cands)) ? xaSbPut(nth(1n, o), true, bad) : bad));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lFpBadOps(xaAppendFast(nth(2n, o), rem), cands, bad);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lFpBadOps(cons(nth(2n, o), rem), cands, bad);
    } else {
      return xaAirH2lFpBadOps(rem, cands, bad);
    }
  }
}

/**
 * A candidate operand of a binary f64 op stays raw only when the other operand is known f64 (else the op's cold
 * runtime fallback would need the box).
 */
export function xaAirH2lFpBinOpnd(opnd: unknown, other: unknown, otherOrig: unknown, cands: unknown, kmap: unknown, bad: unknown): unknown {
  if ((al_eq(xaAirVOpTag(opnd), sym("var")) &&
    al_truthy(xaSbHasP(xaAirVOpArg1(opnd), cands)) &&
    (!(al_truthy(xaAirH2lOpIsKindP(other, kmap, "f64")) ||
      al_truthy(xaAirH2lOpIsKindP(otherOrig, kmap, "f64")))))) {
    return xaSbPut(xaAirVOpArg1(opnd), true, bad);
  } else {
    return bad;
  }
}

/** Scan one block's instructions: candidates are fine as inline f64 consumer operands, bad anywhere else. */
export function xaAirH2lFpScanInsts(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, cands: unknown, kmap: unknown, bad: unknown): unknown {
  if ((i >= n)) {
    return bad;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const ck = (
      al_equal(op, "h.refine")
        ? sym("skip")
        : xaAirH2lIsF64ConsumerOpP(op, args, xaAirInstDsts(ins), xaAirInstAttrs(ins), valtbl)
    );
    const nbad = ((al_eq(ck, sym("skip")) ||
      al_eq(ck, sym("unbox")) ||
      al_eq(ck, sym("sqrt")) ||
      al_eq(ck, sym("f64-to-str"))) ? bad : (al_eq(ck, sym("bin")) ? xaAirH2lFpBinOpnd(nth(2n, args), nth(1n, args), nth(1n, origArgs), cands, kmap, xaAirH2lFpBinOpnd(nth(1n, args), nth(2n, args), nth(2n, origArgs), cands, kmap, bad)) : xaAirH2lFpBadOps(args, cands, bad)));
    return xaAirH2lFpScanInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, cands, kmap, nbad);
  }
}

/**
 * Record the edge uses of one `blk-ref`: a candidate passed to a candidate parameter depends on it, to anything
 * else it is bad. Returns `(bad . deps)`.
 */
export function xaAirH2lFpEdgeUses(args: unknown, qs: unknown, cands: unknown, bad: unknown, deps: unknown): unknown {
  if ((args === null)) {
    return cons(bad, deps);
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    const v = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirVOpArg1(a) : null);
    if (((v === null) || (!(al_truthy(xaSbHasP(v, cands)))))) {
      return xaAirH2lFpEdgeUses(tail(args), (pairp(qs) ? tail(qs) : null), cands, bad, deps);
    } else if ((pairp(q) && al_truthy(xaSbHasP(nth(0n, q), cands)))) {
      return xaAirH2lFpEdgeUses(tail(args), tail(qs), cands, bad, xaSbPut(v, cons(nth(0n, q), xaSbGetVal(v, deps)), deps));
    } else {
      return xaAirH2lFpEdgeUses(tail(args), (pairp(qs) ? tail(qs) : null), cands, xaSbPut(v, true, bad), deps);
    }
  }
}

/**
 * Scan terminator operands: edges via `xa-air-h2l-fp-edge-uses`, a lone candidate under `ret` is fine, anything else
 * bad. Returns `(bad . deps)`.
 */
export function xaAirH2lFpScanTerm(ops: unknown, cands: unknown, bpm: unknown, bad: unknown, deps: unknown): unknown {
  if ((ops === null)) {
    return cons(bad, deps);
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      const r = xaAirH2lFpEdgeUses(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), cands, bad, deps);
      return xaAirH2lFpScanTerm(tail(ops), cands, bpm, head(r), tail(r));
    } else if ((pairp(o) && al_eq(head(o), sym("sw-arm")))) {
      return xaAirH2lFpScanTerm(cons(nth(2n, o), tail(ops)), cands, bpm, bad, deps);
    } else {
      return xaAirH2lFpScanTerm(tail(ops), cands, bpm, xaAirH2lFpBadOps([o], cands, bad), deps);
    }
  }
}

/**
 * Scan every block for candidate uses, returning `((bad . deps) . rets)` where `rets` holds the candidates a
 * single-value `ret` returns.
 */
export function xaAirH2lFpScanBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, valtbl: unknown, cands: unknown, kmap: unknown, bpm: unknown, bad: unknown, deps: unknown, rets: unknown): unknown {
  if ((b >= nb)) {
    return cons(cons(bad, deps), rets);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const bad1 = xaAirH2lFpScanInsts(insts, 0n, al_len(insts), subst, valtbl, cands, kmap, bad);
    const term = xaAirBlkTerm(blk);
    const targs = ((term === null) ? null : xaAirH2lSubstOps(xaAirTermArgs(term), subst));
    const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    const ret1 = (
      al_equal(top, "ret") &&
      (
        pairp(targs) &&
        (al_bool((tail(targs) === null)) && al_eq(xaAirVOpTag(head(targs)), sym("var")))
      )
    );
    const r = ((term === null) ? cons(bad1, deps) : (al_truthy(ret1) ? cons(bad1, deps) : ((al_equal(top, "jump") || al_equal(top, "br") || al_equal(top, "switch")) ? xaAirH2lFpScanTerm(targs, cands, bpm, bad1, deps) : cons(xaAirH2lFpBadOps(targs, cands, bad1), deps))));
    return xaAirH2lFpScanBlks(blocks, al_wrap((b + 1n)), nb, subst, valtbl, cands, kmap, bpm, head(r), tail(r), (al_truthy(ret1) ? xaSbPut(xaAirVOpArg1(head(targs)), true, rets) : rets));
  }
}

/** Candidates that are neither bad nor (transitively) passed to a dropped candidate parameter. */
export function xaAirH2lFpKeep(names: unknown, bad: unknown, deps: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirH2lFpKeep(tail(names), bad, deps, (al_truthy(xaSbHasP(head(names), bad)) ? acc : xaSbPut(head(names), true, acc)));
  }
}

/** Drop every kept candidate with a dependency outside the kept set; returns `(set . changed)`. */
export function xaAirH2lFpPrune(names: unknown, deps: unknown, keep: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(keep, changed);
  } else {
    const v = head(names);
    const ds = xaSbGetVal(v, deps);
    const ok = xaAirH2lFpAllInP(ds, keep);
    if ((al_truthy(ok) || (!(al_truthy(xaSbHasP(v, keep)))))) {
      return xaAirH2lFpPrune(tail(names), deps, keep, changed);
    } else {
      return xaAirH2lFpPrune(tail(names), deps, mapDel(keep, v), true);
    }
  }
}

/** True when every name of a list is in set `m`. */
export function xaAirH2lFpAllInP(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaSbHasP(head(xs), m))) {
    return xaAirH2lFpAllInP(tail(xs), m);
  } else {
    return null;
  }
}

/** Iterate `xa-air-h2l-fp-prune` to its fixpoint (each pass removes at least one name, so it terminates). */
export function xaAirH2lFpPruneFix(deps: unknown, keep: unknown): unknown {
  const r = xaAirH2lFpPrune(mapKeys(keep), deps, keep, null);
  if (al_truthy(tail(r))) {
    return xaAirH2lFpPruneFix(deps, head(r));
  } else {
    return head(r);
  }
}

/** Selected parameters that need a memo: those returned by a `ret`, and (transitively) those passed to one that does. */
export function xaAirH2lFpMemoFix(names: unknown, deps: unknown, keep: unknown, memo: unknown): unknown {
  const r = xaAirH2lFpMemoPass(names, deps, keep, memo, null);
  if (al_truthy(tail(r))) {
    return xaAirH2lFpMemoFix(names, deps, keep, head(r));
  } else {
    return head(r);
  }
}

/** One propagation pass of `xa-air-h2l-fp-memo-fix`; returns `(memo . changed)`. */
export function xaAirH2lFpMemoPass(names: unknown, deps: unknown, keep: unknown, memo: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(memo, changed);
  } else {
    const v = head(names);
    if ((al_truthy(xaSbHasP(v, memo)) ||
      (!(al_truthy(xaSbHasP(v, keep)))) ||
      (!(al_truthy(xaAirH2lFpAnyInP(xaSbGetVal(v, deps), memo)))))) {
      return xaAirH2lFpMemoPass(tail(names), deps, keep, memo, changed);
    } else {
      return xaAirH2lFpMemoPass(tail(names), deps, keep, xaSbPut(v, true, memo), true);
    }
  }
}

/** True when some name of a list is in set `m`. */
export function xaAirH2lFpAnyInP(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaSbHasP(head(xs), m))) {
    return true;
  } else {
    return xaAirH2lFpAnyInP(tail(xs), m);
  }
}

/** Kept members of a candidate set. */
export function xaAirH2lFpOnlyKept(names: unknown, keep: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirH2lFpOnlyKept(tail(names), keep, (al_truthy(xaSbHasP(head(names), keep)) ? xaSbPut(head(names), true, acc) : acc));
  }
}

/**
 * The loop-carried f64 parameters to unbox and the subset needing a memo. Build the block-parameter index only
 * when at least one candidate needs edge-use analysis.
 */
// local
function xaAirH2lFpSelect(blocks: unknown, nb: unknown, escan: unknown, kmap: unknown, subst: unknown, valtbl: unknown): unknown {
  const cands = xaAirH2lFpCands(blocks, 1n, nb, head(escan), tail(escan), kmap, new Map());
  if ((al_len(cands) === 0n)) {
    return [cands, new Map(), null];
  } else {
    const bpm = xaAirH2lFpBparams(blocks, 0n, nb, new Map());
    const r = xaAirH2lFpScanBlks(blocks, 0n, nb, subst, valtbl, cands, kmap, bpm, new Map(), new Map(), new Map());
    const deps = tail(head(r));
    const keep = xaAirH2lFpPruneFix(deps, xaAirH2lFpKeep(mapKeys(cands), head(head(r)), deps, new Map()));
    const names = mapKeys(keep);
    return [
      keep,
      xaAirH2lFpMemoFix(names, deps, keep, xaAirH2lFpOnlyKept(mapKeys(tail(r)), keep, new Map())),
      bpm
    ];
  }
}

/**
 * Assign fresh raw `f64` names (and memo `val` names where `memo` asks) to each selected parameter: returns
 * `((conv . seed) . st)` with `conv`: name -> (raw . memo-or-nil) and `seed`: name -> raw (the `f64-unbox-map` every
 * block starts with).
 */
export function xaAirH2lFpNames(names: unknown, memo: unknown, conv: unknown, seed: unknown, st: unknown): unknown {
  if ((names === null)) {
    return cons(cons(conv, seed), st);
  } else {
    const rr = xaAirH2lFreshVal(st);
    const mr = (al_truthy(xaSbHasP(head(names), memo)) ? xaAirH2lFreshVal(tail(rr)) : cons(null, tail(rr)));
    return xaAirH2lFpNames(tail(names), memo, xaSbPut(head(names), cons(head(rr), head(mr)), conv), xaSbPut(head(names), head(rr), seed), tail(mr));
  }
}

/**
 * Rewrite a block's parameters: each selected one becomes its raw `f64` parameter, and the memo `val` parameters are
 * appended in order.
 */
export function xaAirH2lFpBlockParams(ps: unknown, conv: unknown, pacc: unknown, macc: unknown): unknown {
  if ((ps === null)) {
    return xaAppendFast(reverse(pacc), reverse(macc));
  } else {
    const p = head(ps);
    const c = xaSbGetVal(nth(0n, p), conv);
    if ((c === null)) {
      return xaAirH2lFpBlockParams(tail(ps), conv, cons(p, pacc), macc);
    } else {
      return xaAirH2lFpBlockParams(tail(ps), conv, cons([head(c), "f64", null], pacc), ((tail(c) === null) ? macc : cons([tail(c), "val", null], macc)));
    }
  }
}

/**
 * Raw f64 operand and (when `want-memo`) memo operand for edge argument `a` into a selected parameter: a selected
 * parameter forwards its own pair; a value with a live unboxed register passes it (memo `nil` when its box was elided,
 * else the box); any other (known f64) value is loaded. Returns `((raw . memo) . st)`.
 */
export function xaAirH2lFpEdgeArg(a: unknown, conv: unknown, wantMemo: unknown, st: unknown): unknown {
  const v = xaAirVOpArg1(a);
  const c = xaSbGetVal(v, conv);
  const uv = xaSbGetVal(v, xaAirH2lStF64map(st));
  if ((!(c === null))) {
    return cons(cons([sym("var"), head(c)], (al_truthy(wantMemo) ? [sym("var"), tail(c)] : null)), st);
  } else if (((!(uv === null)) && al_truthy(xaSbHasP(v, xaAirH2lStElidebox(st))))) {
    if (al_truthy(wantMemo)) {
      const nr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st);
      return cons(cons([sym("var"), uv], [sym("var"), head(nr)]), tail(nr));
    } else {
      return cons(cons([sym("var"), uv], null), st);
    }
  } else if ((!(uv === null))) {
    return cons(cons([sym("var"), uv], a), st);
  } else {
    const lr = xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], a, [sym("imm-i"), 3n]], st);
    return cons(cons([sym("var"), head(lr)], a), tail(lr));
  }
}

/**
 * Rewrite the arguments of one edge into a block with selected parameters (memo arguments appended in order).
 * Returns `(args . st)`.
 */
export function xaAirH2lFpEdgeArgs(args: unknown, qs: unknown, conv: unknown, racc: unknown, macc: unknown, st: unknown): unknown {
  if ((args === null)) {
    return cons(xaAppendFast(reverse(racc), reverse(macc)), st);
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    if ((pairp(q) && al_truthy(xaSbHasP(nth(0n, q), conv)))) {
      const wm = al_bool((!(tail(xaSbGetVal(nth(0n, q), conv)) === null)));
      const r = xaAirH2lFpEdgeArg(a, conv, wm, st);
      return xaAirH2lFpEdgeArgs(tail(args), tail(qs), conv, cons(head(head(r)), racc), (al_truthy(wm) ? cons(tail(head(r)), macc) : macc), tail(r));
    } else {
      return xaAirH2lFpEdgeArgs(tail(args), (pairp(qs) ? tail(qs) : null), conv, cons(a, racc), macc, st);
    }
  }
}

/** Rewrite the `blk-ref`/`sw-arm` operands of a terminator for targets with selected parameters. Returns `(ops . st)`. */
export function xaAirH2lFpTermOps(ops: unknown, conv: unknown, bpm: unknown, acc: unknown, st: unknown): unknown {
  if ((ops === null)) {
    return cons(reverse(acc), st);
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      const r = xaAirH2lFpEdgeArgs(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), conv, null, null, st);
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons([sym("blk-ref"), nth(1n, o), head(r)], acc), tail(r));
    } else if ((pairp(o) &&
      al_eq(head(o), sym("sw-arm")) &&
      pairp(nth(2n, o)) &&
      al_eq(head(nth(2n, o)), sym("blk-ref")))) {
      const b = nth(2n, o);
      const r = xaAirH2lFpEdgeArgs(nth(2n, b), xaSbGetVal(nth(1n, b), bpm), conv, null, null, st);
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons([sym("sw-arm"), nth(1n, o), [sym("blk-ref"), nth(1n, b), head(r)]], acc), tail(r));
    } else {
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons(o, acc), st);
    }
  }
}

/**
 * Close the current block with a (substituted) terminator, unboxing edges into selected parameters; a `ret` of a
 * selected parameter returns its memo box when present and boxes the raw value otherwise.
 */
export function xaAirH2lFpClose(term: unknown, conv: unknown, bpm: unknown, st: unknown): unknown {
  const top = al_str(xaAirTermOp(term));
  const targs = xaAirTermArgs(term);
  const src = xaAirTermSrc(term);
  const tattrs = xaAirTermAttrs(term);
  const c = (
    (al_equal(top, "ret") &&
      pairp(targs) &&
      (tail(targs) === null) &&
      al_eq(xaAirVOpTag(head(targs)), sym("var")))
      ? xaSbGetVal(xaAirVOpArg1(head(targs)), conv)
      : null
  );
  if ((!(c === null))) {
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), tail(c)]], st);
    const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const brb = xaAirH2lFreshBlk(tail(cr));
    const brr = xaAirH2lFreshBlk(tail(brb));
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brb), null, head(brr), null, src), tail(brr));
    const st2 = xaAirH2lCloseBlk(xaAirMkTerm("ret", [[sym("var"), tail(c)]], src, tattrs), xaAirH2lOpenBlk(head(brr), null, null, st1));
    const bxr = xaAirH2lBoxF64To(head(c), null, null, null, xaAirH2lOpenBlk(head(brb), null, null, st2));
    return xaAirH2lCloseBlk(xaAirMkTerm("ret", [[sym("var"), head(bxr)]], src, tattrs), tail(bxr));
  } else if ((al_equal(top, "jump") || al_equal(top, "br") || al_equal(top, "switch"))) {
    const r = xaAirH2lFpTermOps(targs, conv, bpm, null, st);
    return xaAirH2lCloseBlk(xaAirMkTerm(xaAirTermOp(term), head(r), src, tattrs), tail(r));
  } else {
    return xaAirH2lCloseBlk(term, st);
  }
}

/** Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L. */
export function xaAirH2lInstsLoop(insts: unknown, i: unknown, n: unknown, valtbl: unknown, blocks: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    return xaAirH2lInstsLoop(insts, al_wrap((i + 1n)), n, valtbl, blocks, xaAirH2lInst(al_vec_ref(insts, i), valtbl, blocks, st));
  }
}

/**
 * Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block (to the raw
 * registers of unboxed f64 parameters, `fp` = `(conv seed bpm)` or nil) and substituting terminator operands.
 */
export function xaAirH2lBlksLoop(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, fp: unknown, seed: unknown, st: unknown): unknown {
  if ((b >= nb)) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const bparams0 = xaAirBlkParams(blk);
    const bparams = ((fp === null) ? bparams0 : xaAirH2lFpBlockParams(bparams0, nth(0n, fp), null, null));
    const battrs = xaAirBlkAttrs(blk);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const st1 = xaAirH2lStSetF64map(xaAirH2lOpenBlk(bname, bparams, battrs, xaAirH2lVsEnter(b, st)), seed);
    const vs1 = xaAirH2lStVs(st1);
    const fz = ((vs1 === null) ? null : xaSbGetVal(b, al_vec_ref(vs1, 7n)));
    if ((!(fz === null))) {
      return xaAirH2lBlksLoop(blocks, al_wrap((b + 1n)), nb, valtbl, fp, seed, xaAirH2lStSetSubst(xaAirH2lEmitIsBr(fz, xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0n, al_wrap((al_len(insts) - 1n)), valtbl, blocks, st1))), xaAirH2lStSubst(st)));
    } else {
      return xaAirH2lBlksLoopTerm(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st);
    }
  }
}

/** Lower block `b`'s instructions and its own terminator (the unfused path of `xa-air-h2l-blks-loop`), then continue. */
export function xaAirH2lBlksLoopTerm(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, fp: unknown, seed: unknown, insts: unknown, term: unknown, st1: unknown, st: unknown): unknown {
  const st2 = xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0n, al_len(insts), valtbl, blocks, st1));
  const nterm = (
    (term === null)
      ? null
      : xaAirMkTerm(
        xaAirTermOp(term),
        xaAirH2lSubstOps(xaAirTermArgs(term), xaAirH2lStSubst(st2)),
        xaAirTermSrc(term),
        xaAirTermAttrs(term)
      )
  );
  return xaAirH2lBlksLoop(blocks, al_wrap((b + 1n)), nb, valtbl, fp, seed, xaAirH2lStSetSubst((
    ((fp === null) || (nterm === null))
      ? xaAirH2lCloseBlk(nterm, st2)
      : xaAirH2lFpClose(nterm, nth(0n, fp), nth(2n, fp), st2)
  ), xaAirH2lStSubst(st)));
}

/** Append all deferred per-function shared cold trap blocks at the end of the lowered function. */
export function xaAirH2lEmitSharedTrapBlks(ents: unknown, st: unknown): unknown {
  if ((ents === null)) {
    return st;
  } else {
    const e = head(ents);
    return xaAirH2lEmitSharedTrapBlks(tail(ents), xaAirH2lEmitTrapBlk(head(tail(e)), head(e), tail(tail(e)), st));
  }
}

/** Root SSA name of a `var` operand through the refine/check substitution map, else nil. */
export function xaAirH2lVsRoot(op: unknown, subst: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaAirH2lResolveVar(xaAirVOpArg1(op), subst, 0n);
  } else {
    return null;
  }
}

/** Constant non-negative index `k` of an element-read index operand (a raw `i64` immediate or a constant fixnum). */
export function xaAirH2lVsConstIdx(io: unknown, valtbl: unknown, blocks: unknown): unknown {
  const isI64 = al_equal(xaAirVOpType(io, valtbl), "i64");
  return xaAirH2lConstNonnegIdx(io, isI64, (al_truthy(isI64) ? null : xaAirH2lConstFixnum(io, valtbl, blocks)), 268435454n);
}

/**
 * True for the runtime length routines of a vector family whose result is the element count the header stores at
 * +3: exactly the quantity `vec-len`/`len` return and every element bounds check compares against.
 */
export function xaAirH2lVsTlenRtP(cn: unknown): unknown {
  return (
    al_equal(cn, "rt_b_vec_len") ||
    (
      al_equal(cn, "rt_b_f64_vec_len") ||
      (
        al_equal(cn, "rt_b_i64_vec_len") ||
        (
          al_equal(cn, "rt_b_f32_vec_len") ||
          (al_equal(cn, "rt_b_i32_vec_len") || al_equal(cn, "rt_b_u8_vec_len"))
        )
      )
    )
  );
}

/**
 * Kind a length routine verifies before returning the count, as the short tag the length keys carry: "gen" for
 * polymorphic `len` (which accepts strings, lists and maps and verifies no vector kind at all) and one tag per
 * vector family. Nil for anything that is not a length routine. Keys are partitioned by this tag so a length a
 * dominating read produced under one kind never stands in for a read that must still verify a different one.
 */
export function xaAirH2lVsLenKt(cn: unknown): unknown {
  if (al_equal(cn, "rt_b_len")) {
    return "gen";
  } else if (al_equal(cn, "rt_b_vec_len")) {
    return "vec";
  } else if (al_equal(cn, "rt_b_f64_vec_len")) {
    return "f64v";
  } else if (al_equal(cn, "rt_b_i64_vec_len")) {
    return "i64v";
  } else if (al_equal(cn, "rt_b_f32_vec_len")) {
    return "f32v";
  } else if (al_equal(cn, "rt_b_i32_vec_len")) {
    return "i32v";
  } else if (al_equal(cn, "rt_b_u8_vec_len")) {
    return "u8v";
  } else {
    return null;
  }
}

/**
 * Verified kind of a length-read descriptor tag, else nil for the element-read and `h.vec.new` tags. `h.vec.len`
 * ("L") verifies the plain vector kind exactly as `rt_b_vec_len` ("Nvec") does, so both carry "vec".
 */
export function xaAirH2lVsTagKt(tag: unknown): unknown {
  if (al_equal(tag, "L")) {
    return "vec";
  } else if (al_equal(tag, "Ngen")) {
    return "gen";
  } else if (al_equal(tag, "Nvec")) {
    return "vec";
  } else if (al_equal(tag, "Nf64v")) {
    return "f64v";
  } else if (al_equal(tag, "Ni64v")) {
    return "i64v";
  } else if (al_equal(tag, "Nf32v")) {
    return "f32v";
  } else if (al_equal(tag, "Ni32v")) {
    return "i32v";
  } else if (al_equal(tag, "Nu8v")) {
    return "u8v";
  } else {
    return null;
  }
}

/**
 * Kind tags of the typed length families, in key order: the facts a polymorphic `len` may soundly reuse, since
 * each one was established by a routine that proved its vector kind before returning the element count.
 */
export function xaAirH2lVsKindTags(): unknown {
  return ["vec", "f64v", "i64v", "f32v", "i32v", "u8v"];
}

/**
 * True for the runtime element-read routines of a typed vector: a completed read proves the stored count
 * exceeds the index (unlike `rt_b_at` on a list, which yields nil past the end).
 */
export function xaAirH2lVsTrefRtP(cn: unknown): unknown {
  return (
    al_equal(cn, "rt_b_f64_vec_ref") ||
    (
      al_equal(cn, "rt_b_i64_vec_ref") ||
      (
        al_equal(cn, "rt_b_f32_vec_ref") ||
        (al_equal(cn, "rt_b_i32_vec_ref") || al_equal(cn, "rt_b_u8_vec_ref"))
      )
    )
  );
}

/**
 * Constant negative index `k` (`-1` = last element) of an element-read index operand, else nil. Only `vec-ref`
 * and the typed `*-vec-ref` routines resolve a negative index against the length, so only they use this.
 */
export function xaAirH2lVsNegIdx(io: unknown, valtbl: unknown, blocks: unknown): unknown {
  const isI64 = al_equal(xaAirVOpType(io, valtbl), "i64");
  const k = ((al_truthy(isI64) && al_eq(xaAirVOpTag(io), sym("imm-i"))) ? xaAirVOpArg1(io) : (al_truthy(isI64) ? null : (() => {
    const c = xaAirH2lConstFixnum(io, valtbl, blocks);
    if (pairp(c)) {
      return tail(c);
    } else {
      return null;
    }
  })()));
  if ((numberp(k) && (f64p(k) === null) && (k < 0n) && (k > -268435454n))) {
    return k;
  } else {
    return null;
  }
}

/**
 * Vector-read descriptor `(tag root k)` of a single-destination AIR-H instruction: "L" `h.vec.len`, "N<kind>" a
 * length routine tagged with the kind it verifies ("Ngen" polymorphic `rt_b_len`, "Nvec", "Nf64v", "Ni64v",
 * "Nf32v", "Ni32v", "Nu8v"), "R" constant-index `h.vec.ref`, "A" constant-index `rt_b_at`, "T" constant-index
 * typed `rt_b_*_vec_ref`, "G" negative constant-index `vec-ref` / typed `*-vec-ref`, "V" `h.vec.new`
 * (root = its result, k = its length).
 */
export function xaAirH2lVsDesc(op: unknown, ins: unknown, subst: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_equal(op, "call.rt") || al_truthy(stringEqAt(op, 0n, "h.vec."))))) {
    return null;
  } else {
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    if (((!pairp(dsts)) || pairp(tail(dsts)) || (!(al_equal(xaAirVDstType(head(dsts)), "val"))))) {
      return null;
    } else if (al_equal(op, "h.vec.len")) {
      const r = (pairp(args) ? xaAirH2lVsRoot(head(args), subst) : null);
      if ((r === null)) {
        return null;
      } else {
        return ["L", r, null];
      }
    } else if (al_equal(op, "h.vec.ref")) {
      if ((pairp(args) && pairp(tail(args)))) {
        const r = xaAirH2lVsRoot(head(args), subst);
        const k = xaAirH2lVsConstIdx(nth(1n, args), valtbl, blocks);
        if ((r === null)) {
          return null;
        } else if ((!(k === null))) {
          return ["R", r, k];
        } else {
          const nk = xaAirH2lVsNegIdx(nth(1n, args), valtbl, blocks);
          if ((nk === null)) {
            return null;
          } else {
            return ["G", r, nk];
          }
        }
      } else {
        return null;
      }
    } else if (al_equal(op, "h.vec.new")) {
      return ["V", head(head(dsts)), xaListLen(args)];
    } else if ((al_equal(op, "call.rt") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      const cn = al_str(xaAirVOpArg1(head(args)));
      if (((!(xaAirH2lVsLenKt(cn) === null)) && (xaListLen(args) === 2n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        if ((r === null)) {
          return null;
        } else {
          return [("N" + xaAirH2lVsLenKt(cn)), r, null];
        }
      } else if ((al_equal(cn, "rt_b_at") && (xaListLen(args) === 3n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        const k = xaAirH2lVsConstIdx(nth(2n, args), valtbl, blocks);
        if (((r === null) || (k === null))) {
          return null;
        } else {
          return ["A", r, k];
        }
      } else if ((al_truthy(xaAirH2lVsTrefRtP(cn)) && (xaListLen(args) === 3n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        const k = xaAirH2lVsConstIdx(nth(2n, args), valtbl, blocks);
        if ((r === null)) {
          return null;
        } else if ((!(k === null))) {
          return ["T", r, k];
        } else {
          const nk = xaAirH2lVsNegIdx(nth(2n, args), valtbl, blocks);
          if ((nk === null)) {
            return null;
          } else {
            return ["G", r, nk];
          }
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** In-place FBIP updates disable vector read reuse, but not length facts or header-subtag checks. */
export function xaAirH2lVsFbipP(op: unknown, args: unknown): unknown {
  return al_or(
    ((al_len(op) >= 6n) ? stringEqAt(op, al_wrap((al_len(op) - 6n)), ".reuse") : null),
    () => (
      al_equal(op, "call.rt")
        ? (
          pairp(args)
            ? (
              al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))
                ? stringEqAt(al_str(xaAirVOpArg1(head(args))), 0n, "rt_fbip_")
                : null
            )
            : null
        )
        : null
    )
  );
}

/** Read-key string of descriptor tag `tag` on `root` (with constant index `k` for element reads). */
export function xaAirH2lVsKey(tag: unknown, root: unknown, k: unknown): unknown {
  if ((k === null)) {
    return xaCat3(tag, "|", root);
  } else {
    return xaCat5(tag, "|", root, "|", al_str(k));
  }
}

/** Defining AIR-H instruction of SSA value `vn` (via the value table), or nil for parameters and unknown values. */
export function xaAirH2lVsDefInst(vn: unknown, valtbl: unknown, blocks: unknown): unknown {
  const ve = xaAirVValEntry(vn, valtbl);
  const vb = (pairp(ve) ? nth(3n, ve) : null);
  const vi = (pairp(ve) ? head(tail(tail(tail(tail(ve))))) : null);
  if (((ve === null) ||
    (!numberp(vb)) ||
    (!numberp(vi)) ||
    (vb < 0n) ||
    (vi < 0n) ||
    (vb >= al_len(blocks)))) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, vb));
    if ((vi >= al_len(insts))) {
      return null;
    } else {
      return al_vec_ref(insts, vi);
    }
  }
}

/** Relation of a comparison opcode on fixnums as 'ge/'gt/'le/'lt/'eq, else nil. */
export function xaAirH2lVsRel(op: unknown): unknown {
  if ((al_equal(op, "h.fx.ge") || al_equal(op, "h.ge"))) {
    return sym("ge");
  } else if ((al_equal(op, "h.fx.gt") || al_equal(op, "h.gt"))) {
    return sym("gt");
  } else if ((al_equal(op, "h.fx.le") || al_equal(op, "h.le"))) {
    return sym("le");
  } else if ((al_equal(op, "h.fx.lt") || al_equal(op, "h.lt"))) {
    return sym("lt");
  } else if ((al_equal(op, "h.fx.eq") || al_equal(op, "h.num.eq") || al_equal(op, "h.eq"))) {
    return sym("eq");
  } else {
    return null;
  }
}

/** Relation with its operands swapped. */
export function xaAirH2lVsFlip(rel: unknown): unknown {
  if (al_eq(rel, sym("ge"))) {
    return sym("le");
  } else if (al_eq(rel, sym("gt"))) {
    return sym("lt");
  } else if (al_eq(rel, sym("le"))) {
    return sym("ge");
  } else if (al_eq(rel, sym("lt"))) {
    return sym("gt");
  } else {
    return rel;
  }
}

/** Raise the proven minimum length of `root` in `ml` to `n` (bounds below 1 prove nothing). */
export function xaAirH2lVsRaise(root: unknown, n: unknown, ml: unknown): unknown {
  const old = xaSbGetVal(root, ml);
  if (((n < 1n) || ((!(old === null)) && (old >= n)))) {
    return ml;
  } else {
    return xaSbPut(root, n, ml);
  }
}

/**
 * Key of the exact-length fact of `root` under verified kind `kt` in the length-fact map (`E|<kt>|<root>`): the
 * length read of `root` on this edge is exactly `N`, not merely at least `N`, and the routine that proved it
 * verified kind `kt`. Partitioning by kind keeps a fact a polymorphic `len` (or one vector family) established
 * from folding a read that must still verify a different kind. `P|` and `A|` (`at` reads) share the same map.
 */
export function xaAirH2lVsExactKey(root: unknown, kt: unknown): unknown {
  return xaCat4("E|", kt, "|", root);
}

/**
 * Record `length(root) == n` as verified under kind `kt` (a `len == N` branch edge, or the exact size of an
 * `h.vec.new`). A later contradictory fact of the same kind simply replaces this one: it dominates, and two
 * different exact lengths of one value make the code holding both unreachable.
 */
export function xaAirH2lVsSetExact(root: unknown, kt: unknown, n: unknown, ml: unknown): unknown {
  if (((root === null) || (kt === null) || (n < 0n))) {
    return ml;
  } else {
    return xaSbPut(xaAirH2lVsExactKey(root, kt), n, ml);
  }
}

/** Exact length proven for `root` under verified kind `kt`, else nil. */
export function xaAirH2lVsExactGet(root: unknown, kt: unknown, ml: unknown): unknown {
  if (((root === null) || (kt === null))) {
    return null;
  } else {
    return xaSbGetVal(xaAirH2lVsExactKey(root, kt), ml);
  }
}

/**
 * Exact length proven for `root` under any kind in `kts`, else nil. Only a read whose own verification is implied
 * by the fact's kind may use this: a fact of any vector family proves both the kind and the element count a
 * polymorphic `len` would return, and every negative constant index resolves against that same count once the
 * read's own kind check has passed.
 */
export function xaAirH2lVsExactAny(root: unknown, kts: unknown, ml: unknown): unknown {
  if (((root === null) || (kts === null))) {
    return null;
  } else {
    const v = xaAirH2lVsExactGet(root, head(kts), ml);
    if ((v === null)) {
      return xaAirH2lVsExactAny(root, tail(kts), ml);
    } else {
      return v;
    }
  }
}

/**
 * Exact length of `root` proven under any kind: the polymorphic fact first, then each vector family's. Only a read
 * whose own verification the fact's kind implies may use it: every family's fact proves both the kind and the
 * element count `len` returns, and a negative constant index resolves against that count once the read's own kind
 * check has passed.
 */
export function xaAirH2lVsExactAnyKind(root: unknown, ml: unknown): unknown {
  const g = xaAirH2lVsExactGet(root, "gen", ml);
  if ((g === null)) {
    return xaAirH2lVsExactAny(root, xaAirH2lVsKindTags(), ml);
  } else {
    return g;
  }
}

/** Minimum length implied by `len REL k` having truth value `truth` (nil when it bounds nothing from below). */
export function xaAirH2lVsBound(rel: unknown, truth: unknown, k: unknown): unknown {
  if ((al_truthy(truth) && (al_eq(rel, sym("ge")) || al_eq(rel, sym("eq"))))) {
    return k;
  } else if ((al_truthy(truth) && al_eq(rel, sym("gt")))) {
    return al_wrap((k + 1n));
  } else if (((!al_truthy(truth)) && al_eq(rel, sym("lt")))) {
    return k;
  } else if (((!al_truthy(truth)) && al_eq(rel, sym("le")))) {
    return al_wrap((k + 1n));
  } else {
    return null;
  }
}

/**
 * Add the length facts of branch condition `c-op` taking value `truth`: a comparison of a length read (`lenof` maps
 * length-read results to `(root . kind)`, the value read and the kind that read verified) with a fixnum constant
 * raises the minimum length, and a true `len == N` edge also pins the exact length under that kind (which folds
 * later length reads verifying the same kind, and proves constant indices in bounds).
 */
export function xaAirH2lVsCondFact(cOp: unknown, truth: unknown, valtbl: unknown, blocks: unknown, lenof: unknown, ml: unknown): unknown {
  const ins = (
    al_eq(xaAirVOpTag(cOp), sym("var"))
      ? xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks)
      : null
  );
  if ((ins === null)) {
    return ml;
  } else {
    const rel = xaAirH2lVsRel(al_str(xaAirInstOp(ins)));
    const args = xaAirInstArgs(ins);
    if (((rel === null) || (!(xaListLen(args) === 2n)))) {
      return ml;
    } else {
      const a = nth(0n, args);
      const b = nth(1n, args);
      const ra = (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), lenof) : null);
      const rb = (al_eq(xaAirVOpTag(b), sym("var")) ? xaSbGetVal(xaAirVOpArg1(b), lenof) : null);
      const kb = ((ra === null) ? null : xaAirH2lConstFixnum(b, valtbl, blocks));
      const ka = (((!(ra === null)) || (rb === null)) ? null : xaAirH2lConstFixnum(a, valtbl, blocks));
      const rp = ((kb === null) ? rb : ra);
      const root = ((rp === null) ? null : head(rp));
      const kt = ((rp === null) ? null : tail(rp));
      const rel2 = ((kb === null) ? xaAirH2lVsFlip(rel) : rel);
      const kc = ((kb === null) ? ka : kb);
      const k = ((kc === null) ? null : tail(kc));
      const n = ((k === null) ? null : xaAirH2lVsBound(rel2, truth, k));
      const ml1 = (((n === null) || (root === null)) ? ml : xaAirH2lVsRaise(root, n, ml));
      if ((al_truthy(truth) && al_eq(rel2, sym("eq")) && (!(k === null)) && (k >= 0n))) {
        return xaAirH2lVsSetExact(root, kt, k, ml1);
      } else {
        return ml1;
      }
    }
  }
}

/** Length facts on entry to block `b` from its single predecessor `p`'s `br` terminator. */
export function xaAirH2lVsEdgeFact(p: unknown, b: unknown, blocks: unknown, valtbl: unknown, lenof: unknown, ml: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(blocks, p));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)) ||
    (!(al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")))) ||
    (!(al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))))) {
    return ml;
  } else {
    const bname = xaAirBlkName(al_vec_ref(blocks, b));
    const tn = nth(1n, nth(1n, targs));
    const fname = nth(1n, nth(2n, targs));
    if ((al_equal(tn, bname) && (!(al_equal(fname, bname))))) {
      return xaAirH2lVsCondFact(nth(0n, targs), true, valtbl, blocks, lenof, ml);
    } else if ((al_equal(fname, bname) && (!(al_equal(tn, bname))))) {
      return xaAirH2lVsCondFact(nth(0n, targs), null, valtbl, blocks, lenof, ml);
    } else {
      return ml;
    }
  }
}

/**
 * Truth of comparison `ins` (a length read against a fixnum constant, either operand order) implied by the proven
 * minimum lengths `ml` (lengths are never negative): 't, 'f, or nil when undecided. Only plain `ml` keys count: the
 * `A|` keys that `at` reads raise do not bound list lengths (`at` past a list's end yields nil).
 */
export function xaAirH2lVsCmpTruth(op: unknown, ins: unknown, valtbl: unknown, blocks: unknown, lenof: unknown, ml: unknown): unknown {
  const rel = xaAirH2lVsRel(op);
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if (((rel === null) ||
    (!(xaListLen(args) === 2n)) ||
    (!pairp(dsts)) ||
    pairp(tail(dsts)) ||
    (!(al_equal(xaAirVDstType(head(dsts)), "b1"))))) {
    return null;
  } else {
    const a = nth(0n, args);
    const b = nth(1n, args);
    const ra = (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), lenof) : null);
    const rb = (
      ((ra === null) && al_eq(xaAirVOpTag(b), sym("var")))
        ? xaSbGetVal(xaAirVOpArg1(b), lenof)
        : null
    );
    const kc = ((!(ra === null)) ? xaAirH2lConstFixnum(b, valtbl, blocks) : ((!(rb === null)) ? xaAirH2lConstFixnum(a, valtbl, blocks) : null));
    if ((kc === null)) {
      return null;
    } else {
      const r = ((ra === null) ? xaAirH2lVsFlip(rel) : rel);
      const m0 = xaSbGetVal(head(((ra === null) ? rb : ra)), ml);
      const m = ((m0 === null) ? 0n : m0);
      const k = tail(kc);
      if ((al_eq(r, sym("ge")) && (m >= k))) {
        return true;
      } else if ((al_eq(r, sym("gt")) && (m > k))) {
        return true;
      } else if ((al_eq(r, sym("lt")) && (m >= k))) {
        return sym("f");
      } else if ((al_eq(r, sym("le")) && (m > k))) {
        return sym("f");
      } else if ((al_eq(r, sym("eq")) && (m > k))) {
        return sym("f");
      } else {
        return null;
      }
    }
  }
}

/**
 * Extract the `var` operand when `c-op` is `l.eq (l.and (l.load i64 v -5) 248) 104`, proving `v` is a plain
 * tag-5 boxed vector (subtag 104); returns its resolved root name or nil.
 */
export function xaAirH2lVsPlainCondRoot(cOp: unknown, subst: unknown, valtbl: unknown, blocks: unknown): unknown {
  const cins = (
    al_eq(xaAirVOpTag(cOp), sym("var"))
      ? xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks)
      : null
  );
  if (((cins === null) ||
    (!(al_equal(al_str(xaAirInstOp(cins)), "l.eq"))) ||
    (!(xaListLen(xaAirInstArgs(cins)) === 2n)))) {
    return null;
  } else {
    const ca = xaAirInstArgs(cins);
    const subOp = ((al_eq(xaAirVOpTag(nth(1n, ca)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, ca)), 104n)) ? nth(0n, ca) : ((al_eq(xaAirVOpTag(nth(0n, ca)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(0n, ca)), 104n)) ? nth(1n, ca) : null));
    const sins = (
      ((!(subOp === null)) && al_eq(xaAirVOpTag(subOp), sym("var")))
        ? xaAirH2lVsDefInst(xaAirVOpArg1(subOp), valtbl, blocks)
        : null
    );
    if (((sins === null) ||
      (!(al_equal(al_str(xaAirInstOp(sins)), "l.and"))) ||
      (!(xaListLen(xaAirInstArgs(sins)) === 2n)))) {
      return null;
    } else {
      const sa = xaAirInstArgs(sins);
      const hdrOp = ((al_eq(xaAirVOpTag(nth(1n, sa)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, sa)), 248n)) ? nth(0n, sa) : ((al_eq(xaAirVOpTag(nth(0n, sa)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(0n, sa)), 248n)) ? nth(1n, sa) : null));
      const hins = (
        ((!(hdrOp === null)) && al_eq(xaAirVOpTag(hdrOp), sym("var")))
          ? xaAirH2lVsDefInst(xaAirVOpArg1(hdrOp), valtbl, blocks)
          : null
      );
      if (((!(hins === null)) &&
        al_equal(al_str(xaAirInstOp(hins)), "l.load") &&
        (xaListLen(xaAirInstArgs(hins)) === 3n) &&
        al_truthy((() => {
          const ha = xaAirInstArgs(hins);
          return (
            al_eq(xaAirVOpTag(nth(0n, ha)), sym("imm-type")) &&
            (
              al_equal(al_str(xaAirVOpArg1(nth(0n, ha))), "i64") &&
              (al_eq(xaAirVOpTag(nth(2n, ha)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(2n, ha)), -5n))
            )
          );
        })()))) {
        return xaAirH2lVsRoot(nth(1n, xaAirInstArgs(hins)), subst);
      } else {
        return null;
      }
    }
  }
}

/** Plain-vector (`subtag 104`) edge facts on entry to block `b` from its single predecessor `p`'s `br` terminator. */
export function xaAirH2lVsEdgePlain(p: unknown, b: unknown, blocks: unknown, subst: unknown, valtbl: unknown, plain: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(blocks, p));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)) ||
    (!(al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")))) ||
    (!(al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))))) {
    return plain;
  } else {
    const bname = xaAirBlkName(al_vec_ref(blocks, b));
    const tn = nth(1n, nth(1n, targs));
    const fname = nth(1n, nth(2n, targs));
    if ((al_equal(tn, bname) && (!(al_equal(fname, bname))))) {
      const pr = xaAirH2lVsPlainCondRoot(nth(0n, targs), subst, valtbl, blocks);
      if ((pr === null)) {
        return plain;
      } else {
        return xaSbPut(pr, true, plain);
      }
    } else {
      return plain;
    }
  }
}

/** Extract vector root for dynamic-index `h.vec.ref` / `rt_b_at` (for recording plain-vec reads). */
export function xaAirH2lVsDynVecRoot(ins: unknown, subst: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if (((!pairp(dsts)) || pairp(tail(dsts)) || (!(al_equal(xaAirVDstType(head(dsts)), "val"))))) {
    return null;
  } else if ((al_equal(op, "h.vec.ref") && pairp(args))) {
    return xaAirH2lVsRoot(head(args), subst);
  } else if ((al_equal(op, "call.rt") &&
    (xaListLen(args) === 3n) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    al_equal(al_str(xaAirVOpArg1(head(args))), "rt_b_at"))) {
    return xaAirH2lVsRoot(nth(1n, args), subst);
  } else {
    return null;
  }
}

/** Collect resolved SSA variable names of `h.vec.new` arguments (<= 12 elements, all `'var`), or nil. */
export function xaAirH2lVsVnArgs(args: unknown, subst: unknown, cse: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return xaAirListToVec(reverse(acc));
  } else if ((!(al_eq(xaAirVOpTag(head(args)), sym("var"))))) {
    return null;
  } else {
    const r0 = xaAirH2lResolveVar(xaAirVOpArg1(head(args)), subst, 0n);
    const r1 = xaAirH2lResolveVar(r0, cse, 0n);
    return xaAirH2lVsVnArgs(tail(args), subst, cse, cons(r1, acc));
  }
}

/**
 * Recognize `(l.load (imm-type "val") v (imm-i off))` at a plain-vector element slot (`off = 11 + 8*k`, `k >= 0`),
 * returning `(root . k)` or nil.
 */
export function xaAirH2lVsVloadSlot(ins: unknown, subst: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const dsts = xaAirInstDsts(ins);
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "l.load") &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_equal(xaAirVDstType(head(dsts)), "val") &&
    (xaListLen(args) === 3n) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, args))), "val") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i")))) {
    const off = xaAirVOpArg1(nth(2n, args));
    if ((numberp(off) && (!f64p(off)) && (off >= 11n) && ((al_wrap((off - 11n)) & 7n) === 0n))) {
      return cons(xaAirH2lVsRoot(nth(1n, args), subst), (al_wrap((off - 11n)) >> 3n));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True when `ins` is a call or raw store that could potentially mutate a heap vector (all `call`/`call.clo`/`call.u`/
 * `h.mv.call`, `l.store*`, and `call.rt` other than pure read-only accessors), requiring `vne` forwarding to reset.
 */
export function xaAirH2lVsCallClobbersP(ins: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  if ((al_equal(op, "call") ||
    al_equal(op, "call.clo") ||
    al_equal(op, "call.u") ||
    al_equal(op, "h.mv.call") ||
    al_equal(op, "l.store") ||
    al_equal(op, "l.storex") ||
    al_equal(op, "l.store.rel") ||
    al_equal(op, "l.store.sc") ||
    al_equal(op, "l.store.wb"))) {
    return true;
  } else if (al_equal(op, "call.rt")) {
    const args = xaAirInstArgs(ins);
    const cn = (
      (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
        ? al_str(xaAirVOpArg1(head(args)))
        : ""
    );
    return al_bool((!(al_equal(cn, "rt_b_at") ||
      al_equal(cn, "rt_b_len") ||
      al_equal(cn, "rt_b_vec_len") ||
      al_equal(cn, "rt_b_vec_ref") ||
      al_equal(cn, "rt_b_string_length") ||
      al_equal(cn, "rt_b_char_code_at"))));
  } else {
    return null;
  }
}

/** Look up an intra-block forwarded element variable from `vne` (`root -> elem-vec`) for slot `k`, else nil. */
export function xaAirH2lVsVneGet(root: unknown, k: unknown, vne: unknown): unknown {
  if (((al_len(vne) === 0n) || (root === null) || (k === null) || (k < 0n))) {
    return null;
  } else {
    const ev = xaSbGetVal(root, vne);
    if (((!(ev === null)) && (k < al_len(ev)))) {
      return al_vec_ref(ev, k);
    } else {
      return null;
    }
  }
}

/**
 * Walk one block's instructions with the reads available (`avail`: key -> result), length bounds (`ml`),
 * proven plain-vector (`subtag 104`) set (`plain`), and intra-block `h.vec.new` elements (`vne`).
 * `acc` is `(vec cse inb lenof cmpk plain-insts)`. Returns `((list avail ml plain) . acc)`.
 * True when element read `tag` on `root` may stand in for a dominated identical read: never for `at` ("A": each read
 * of a packed float or wide i64 element boxes afresh), and for `h.vec.ref` ("R") only on a vector this function built
 * with `h.vec.new` (marked `P|root` in `ml`: its slots hold values, whereas a raw f64 struct field boxes afresh).
 */
export function xaAirH2lVsReuseP(tag: unknown, root: unknown, ml: unknown): unknown {
  return (al_equal(tag, "R") && al_bool((!(xaSbGetVal(("P|" + root), ml) === null))));
}

/**
 * Result of a dominating length read of `root` that a polymorphic `len` read may stand down for: any typed
 * family's read, which verified its kind and returned the same element count `len` would. The reverse never
 * holds, so a typed read only ever reuses its own kind's key.
 */
export function xaAirH2lVsGenPrev(root: unknown, kts: unknown, avail: unknown): unknown {
  if ((kts === null)) {
    return null;
  } else {
    const v = xaSbGetVal(xaAirH2lVsKey(("N" + head(kts)), root, null), avail);
    if ((v === null)) {
      return xaAirH2lVsGenPrev(root, tail(kts), avail);
    } else {
      return v;
    }
  }
}

export function xaAirH2lVsInsts(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, blocks: unknown, dataMap: unknown, cseOk: unknown, avail: unknown, ml: unknown, plain: unknown, vne: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons([avail, ml, plain], acc);
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const d = xaAirH2lVsDesc(op, ins, subst, valtbl, blocks);
    if ((d === null)) {
      const vl = ((al_truthy(cseOk) && (al_len(vne) > 0n)) ? xaAirH2lVsVloadSlot(ins, subst) : null);
      const fwd = ((vl === null) ? null : xaAirH2lVsVneGet(head(vl), tail(vl), vne));
      if ((!(fwd === null))) {
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [
          xaSbPut(head(head(xaAirInstDsts(ins))), fwd, al_vec_ref(acc, 0n)),
          al_vec_ref(acc, 1n),
          al_vec_ref(acc, 2n),
          al_vec_ref(acc, 3n),
          al_vec_ref(acc, 4n),
          al_vec_ref(acc, 5n),
          al_vec_ref(acc, 6n)
        ]);
      } else {
        const lenof = al_vec_ref(acc, 2n);
        const ct = ((al_len(lenof) === 0n) ? null : xaAirH2lVsCmpTruth(op, ins, valtbl, blocks, lenof, ml));
        const dsts = xaAirInstDsts(ins);
        const args = xaAirInstArgs(ins);
        const isConstVec = (
          al_equal(op, "h.const") &&
          (
            pairp(dsts) &&
            (
              al_bool((tail(dsts) === null)) &&
              (
                pairp(args) &&
                (
                  al_eq(xaAirVOpTag(head(args)), sym("imm-data")) &&
                  al_equal(xaSbGetVal(al_str(xaAirVOpArg1(head(args))), dataMap), "vec")
                )
              )
            )
          )
        );
        const nplain = (al_truthy(isConstVec) ? xaSbPut(head(head(dsts)), true, plain) : plain);
        const nvne = (((al_len(vne) > 0n) && al_truthy(xaAirH2lVsCallClobbersP(ins))) ? new Map() : vne);
        const dr = ((al_len(nplain) === 0n) ? null : xaAirH2lVsDynVecRoot(ins, subst));
        const pi = (
          ((!(dr === null)) && al_truthy(xaSbHasP(dr, nplain)))
            ? xaSbPut(head(head(dsts)), true, al_vec_ref(acc, 4n))
            : al_vec_ref(acc, 4n)
        );
        const nacc = (
          ((ct === null) && al_eq(pi, al_vec_ref(acc, 4n)))
            ? acc
            : [
              al_vec_ref(acc, 0n),
              al_vec_ref(acc, 1n),
              al_vec_ref(acc, 2n),
              ((ct === null) ? al_vec_ref(acc, 3n) : xaSbPut(head(head(dsts)), ct, al_vec_ref(acc, 3n))),
              pi,
              al_vec_ref(acc, 5n),
              al_vec_ref(acc, 6n)
            ]
        );
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, nplain, nvne, nacc);
      }
    } else {
      const tag = nth(0n, d);
      const root = nth(1n, d);
      const k = nth(2n, d);
      const kt = xaAirH2lVsTagKt(tag);
      const dst = head(head(xaAirInstDsts(ins)));
      const key = xaAirH2lVsKey(tag, root, k);
      const fwd = (
        (al_truthy(cseOk) && (al_equal(tag, "R") || al_equal(tag, "A")))
          ? xaAirH2lVsVneGet(root, k, vne)
          : null
      );
      const prev = ((!(fwd === null)) ? fwd : (((!al_truthy(cseOk)) ||
        al_equal(tag, "V") ||
        al_equal(tag, "A") ||
        al_equal(tag, "T") ||
        al_equal(tag, "G") ||
        (al_equal(tag, "R") && (!(al_truthy(xaAirH2lVsReuseP(tag, root, ml)))))) ? null : ((!(xaSbGetVal(key, avail) === null)) ? xaSbGetVal(key, avail) : (al_equal(tag, "Ngen") ? xaAirH2lVsGenPrev(root, xaAirH2lVsKindTags(), avail) : null))));
      const lenof = ((kt === null) ? al_vec_ref(acc, 2n) : xaSbPut(dst, cons(root, kt), al_vec_ref(acc, 2n)));
      const pi = (
        ((!(al_equal(tag, "V"))) && al_truthy(xaSbHasP(root, plain)))
          ? xaSbPut(dst, true, al_vec_ref(acc, 4n))
          : al_vec_ref(acc, 4n)
      );
      if (al_equal(tag, "V")) {
        const vargs = xaAirInstArgs(ins);
        const ev = (
          (al_truthy(cseOk) && (k <= 12n))
            ? xaAirH2lVsVnArgs(vargs, subst, al_vec_ref(acc, 0n), null)
            : null
        );
        const nvne = ((ev === null) ? vne : xaSbPut(root, ev, vne));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, xaSbPut(("P|" + root), 1n, xaAirH2lVsSetExact(root, "vec", k, xaAirH2lVsRaise(root, k, ml))), xaSbPut(root, true, plain), nvne, acc);
      } else if ((!(prev === null))) {
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [
          xaSbPut(dst, prev, al_vec_ref(acc, 0n)),
          al_vec_ref(acc, 1n),
          lenof,
          al_vec_ref(acc, 3n),
          pi,
          al_vec_ref(acc, 5n),
          al_vec_ref(acc, 6n)
        ]);
      } else if ((!(kt === null))) {
        const ex = (al_equal(kt, "gen") ? xaAirH2lVsExactAnyKind(root, ml) : xaAirH2lVsExactGet(root, kt, ml));
        const lenk = ((ex === null) ? al_vec_ref(acc, 5n) : xaSbPut(dst, ex, al_vec_ref(acc, 5n)));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, (al_truthy(cseOk) ? xaSbPut(key, dst, avail) : avail), ml, plain, vne, [
          al_vec_ref(acc, 0n),
          al_vec_ref(acc, 1n),
          lenof,
          al_vec_ref(acc, 3n),
          pi,
          lenk,
          al_vec_ref(acc, 6n)
        ]);
      } else if (al_equal(tag, "G")) {
        const ex = xaAirH2lVsExactAnyKind(root, ml);
        const nk = ((ex === null) ? null : al_wrap((ex + k)));
        const ok = (al_bool((!(nk === null))) && al_bool((nk >= 0n)));
        const inb = (al_truthy(ok) ? xaSbPut(dst, true, al_vec_ref(acc, 1n)) : al_vec_ref(acc, 1n));
        const negk = (al_truthy(ok) ? xaSbPut(dst, nk, al_vec_ref(acc, 6n)) : al_vec_ref(acc, 6n));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [al_vec_ref(acc, 0n), inb, lenof, al_vec_ref(acc, 3n), pi, al_vec_ref(acc, 5n), negk]);
      } else {
        const akey = ("A|" + root);
        const h0 = xaSbGetVal(root, ml);
        const h1 = xaSbGetVal(akey, ml);
        const have = ((h1 === null) ? h0 : ((h0 === null) ? h1 : ((h1 > h0) ? h1 : h0)));
        const inb = (
          ((!(have === null)) && (have > k))
            ? xaSbPut(dst, true, al_vec_ref(acc, 1n))
            : al_vec_ref(acc, 1n)
        );
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, (
          (al_truthy(cseOk) && al_truthy(xaAirH2lVsReuseP(tag, root, ml)))
            ? xaSbPut(key, dst, avail)
            : avail
        ), xaAirH2lVsRaise((al_equal(tag, "A") ? akey : root), al_wrap((k + 1n)), ml), plain, vne, [al_vec_ref(acc, 0n), inb, lenof, al_vec_ref(acc, 3n), pi, al_vec_ref(acc, 5n), al_vec_ref(acc, 6n)]);
      }
    }
  }
}

/**
 * Walk the reachable blocks in reverse postorder, starting each from the facts at the end of its immediate dominator
 * plus its single-predecessor edge facts (the entry block starts empty). Returns `acc`.
 */
export function xaAirH2lVsWalk(rpo: unknown, blocks: unknown, idom: unknown, predsM: unknown, subst: unknown, valtbl: unknown, dataMap: unknown, cseOk: unknown, ends: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    const b = head(rpo);
    const d = ((b === 0n) ? null : xaSbGetVal(b, idom));
    const base = ((d === null) ? null : xaSbGetVal(d, ends));
    const avail0 = ((base === null) ? new Map() : nth(0n, base));
    const ml0 = ((base === null) ? new Map() : nth(1n, base));
    const plain0 = ((base === null) ? new Map() : nth(2n, base));
    const ps = ((base === null) ? null : xaSbGetVal(b, predsM));
    const singleP = (pairp(ps) && (al_bool((tail(ps) === null)) && al_bool((head(ps) === d))));
    const ml1 = (al_truthy(singleP) ? xaAirH2lVsEdgeFact(d, b, blocks, valtbl, al_vec_ref(acc, 2n), ml0) : ml0);
    const plain1 = (al_truthy(singleP) ? xaAirH2lVsEdgePlain(d, b, blocks, subst, valtbl, plain0) : plain0);
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirH2lVsInsts(insts, 0n, al_len(insts), subst, valtbl, blocks, dataMap, cseOk, avail0, ml1, plain1, new Map(), acc);
    return xaAirH2lVsWalk(tail(rpo), blocks, idom, predsM, subst, valtbl, dataMap, cseOk, xaSbPut(b, head(r), ends), tail(r));
  }
}

/**
 * Vector shape facts of a region-free AIR-H function: `(cse . vs)` where `cse` maps each skipped read's result to the
 * reused one (merged into the substitution map) and `vs` is the 9-slot H->L state vector
 * `(vec skip inb hdr-cur hdr-ends idom cmpk edge-hdrs fuse plain-insts)`; nil when the function has no vector reads.
 */
export function xaAirH2lVsAnalyze(fn: unknown, subst: unknown, valtbl: unknown, dataMap: unknown, cls: unknown): unknown {
  if (al_eq(cls, sym("none"))) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const cr = xaAirOptBlksPri(blocks, xaAirFnBlkidx(fn));
    const predsM = nth(0n, cr);
    const idom = nth(2n, cr);
    const acc = xaAirH2lVsWalk(nth(1n, cr), blocks, idom, predsM, subst, valtbl, dataMap, al_eq(cls, sym("ok")), new Map(), [new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map()]);
    const cse = al_vec_ref(acc, 0n);
    return cons(
      cse,
      [
        cse,
        al_vec_ref(acc, 1n),
        new Map(),
        new Map(),
        idom,
        al_vec_ref(acc, 3n),
        new Map(),
        new Map(),
        al_vec_ref(acc, 4n),
        al_vec_ref(acc, 5n),
        al_vec_ref(acc, 6n)
      ]
    );
  }
}

/** True when vector read `dst` operates on a value proven to be a plain subtag-104 boxed vector. */
export function xaAirH2lVsPlainP(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  return ((!(vs === null)) ? ((!(dst === null)) ? xaSbHasP(dst, al_vec_ref(vs, 8n)) : null) : null);
}

/** Published header subtag of vector root `v-op` visible in the current block, or nil. */
export function xaAirH2lVsHdrGet(vOp: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (!(al_eq(xaAirVOpTag(vOp), sym("var")))))) {
    return null;
  } else {
    return xaSbGetVal(xaAirVOpArg1(vOp), al_vec_ref(vs, 2n));
  }
}

/**
 * Header subtag of known vector `v-op`: the published subtag, else a fresh header load and mask whose subtag is
 * published for the reads this one dominates (only the masked subtag, so the full header word never stays live
 * across later safepoints). Returns `(sub . st)`.
 */
export function xaAirH2lVsHdr(vOp: unknown, st: unknown): unknown {
  const hit = xaAirH2lVsHdrGet(vOp, st);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else {
    const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), -5n]], st);
    const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
    const vs = xaAirH2lStVs(tail(subr));
    return cons(
      head(subr),
      (
        ((vs === null) || (!(al_eq(xaAirVOpTag(vOp), sym("var")))))
          ? tail(subr)
          : xaAirH2lStSetVs(tail(subr), xaAirH2lVsWith(vs, 2n, xaSbPut(xaAirVOpArg1(vOp), head(subr), al_vec_ref(vs, 2n))))
      )
    );
  }
}

/**
 * Exact constant length a dominating fact proved for the vector whose length read produced `dst`, else nil:
 * the length folds to that constant instead of reloading the header count.
 */
export function xaAirH2lVsLenKnown(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (dst === null))) {
    return null;
  } else {
    return xaSbGetVal(dst, al_vec_ref(vs, 9n));
  }
}

/**
 * Non-negative index a negative constant index normalized to (`E + k` for a value of proven exact length
 * `E`), else nil: the read lowers as that constant index, with no runtime index resolution.
 */
export function xaAirH2lVsNegk(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (dst === null))) {
    return null;
  } else {
    return xaSbGetVal(dst, al_vec_ref(vs, 10n));
  }
}

/** True when element read `dst` was proven in bounds of the plain-vector length. */
export function xaAirH2lVsInbP(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  return ((!(vs === null)) ? ((!(dst === null)) ? xaSbHasP(dst, al_vec_ref(vs, 1n)) : null) : null);
}

/** Skip a read replaced by a dominating one, fold a decided length comparison ('t / 'f), or lower normally (nil). */
// local
function xaAirH2lVsAction(dsts: unknown, vs: unknown): unknown {
  if (((!(vs === null)) && pairp(dsts) && (tail(dsts) === null))) {
    const dst = head(head(dsts));
    if (al_truthy(xaSbHasP(dst, al_vec_ref(vs, 0n)))) {
      return sym("skip");
    } else {
      return xaSbGetVal(dst, al_vec_ref(vs, 5n));
    }
  } else {
    return null;
  }
}

/**
 * Start lowering block `b`: the published headers are those at the end of its immediate dominator when that block
 * was already lowered (blocks lower in index order), else none; plus the subtag a fused vector test published for its
 * true edge into `b` (`xa-air-h2l-emit-is-br`).
 */
export function xaAirH2lVsEnter(b: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if ((vs === null)) {
    return st;
  } else {
    const d = ((b === 0n) ? null : xaSbGetVal(b, al_vec_ref(vs, 4n)));
    const cur0 = ((d === null) ? null : xaSbGetVal(d, al_vec_ref(vs, 3n)));
    const cur1 = ((cur0 === null) ? new Map() : cur0);
    const eh = xaSbGetVal(b, al_vec_ref(vs, 6n));
    return xaAirH2lStSetVs(st, xaAirH2lVsWith(vs, 2n, ((eh === null) ? cur1 : xaSbPut(head(eh), tail(eh), cur1))));
  }
}

/**
 * Blocks whose `br` terminator only tests the vector-family `h.is` the block computes last: block index ->
 * `(cvar x-op subtags t-name f-name t-idx src)`. The test result has no other use, neither target takes arguments, and the
 * true target has no other predecessor (nor an instruction operand naming it), so the subtag the fused test loads
 * dominates that target (`xa-air-h2l-emit-is-br`).
 */
export function xaAirH2lFuseBlocks(blocks: unknown, nb: unknown, blkidx: unknown, emap: unknown, irefs: unknown): unknown {
  const cands = xaAirH2lFuseCands(blocks, 0n, nb, blkidx, emap, irefs, new Map());
  if ((al_len(cands) === 0n)) {
    return cands;
  } else {
    const ks = mapKeys(cands);
    const uses = xaAirH2lFuseUses(blocks, 0n, nb, xaAirH2lFuseCvars(ks, cands, new Map()), new Map());
    return xaAirH2lFuseKeep(ks, cands, uses, new Map());
  }
}

/** Collect `xa-air-h2l-fuse-cand` entries of blocks `b..nb-1` into `acc`. */
export function xaAirH2lFuseCands(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, emap: unknown, irefs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const c = xaAirH2lFuseCand(al_vec_ref(blocks, b), blkidx, emap, irefs);
    return xaAirH2lFuseCands(blocks, al_wrap((b + 1n)), nb, blkidx, emap, irefs, ((c === null) ? acc : xaSbPut(b, c, acc)));
  }
}

/** Fusion entry of one block (see `xa-air-h2l-fuse-blocks`; the single-use check comes later), else nil. */
export function xaAirH2lFuseCand(blk: unknown, blkidx: unknown, emap: unknown, irefs: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const insts = xaAirBlkInsts(blk);
  const n = al_len(insts);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (n === 0n) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)))) {
    return null;
  } else {
    const cop = nth(0n, targs);
    const tref = nth(1n, targs);
    const fref = nth(2n, targs);
    const ins = al_vec_ref(insts, al_wrap((n - 1n)));
    const dsts = xaAirInstDsts(ins);
    const iargs = xaAirInstArgs(ins);
    const kd = (
      ((xaListLen(iargs) === 2n) && al_eq(xaAirVOpTag(nth(0n, iargs)), sym("imm-kind")))
        ? al_str(xaAirVOpArg1(nth(0n, iargs)))
        : null
    );
    if ((al_eq(xaAirVOpTag(cop), sym("var")) &&
      al_eq(xaAirVOpTag(tref), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(fref), sym("blk-ref")) &&
      (nth(2n, tref) === null) &&
      (nth(2n, fref) === null) &&
      (!(al_equal(nth(1n, tref), nth(1n, fref)))) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(head(head(dsts)), xaAirVOpArg1(cop)) &&
      al_equal(al_str(xaAirInstOp(ins)), "h.is") &&
      (!(kd === null)) &&
      al_truthy(xaAirH2lMpVecFamP(kd)) &&
      al_eq(xaAirVOpTag(nth(1n, iargs)), sym("var")) &&
      al_truthy((() => {
        const edges = emap.get(nth(1n, tref));
        return (pairp(edges) && al_bool((tail(edges) === null)));
      })()) &&
      (xaSbGetVal(nth(1n, tref), irefs) === null) &&
      al_truthy(xaSbHasP(nth(1n, tref), blkidx)))) {
      return [
        xaAirVOpArg1(cop),
        nth(1n, iargs),
        tail(xaAirH2lKindSpec(kd)),
        nth(1n, tref),
        nth(1n, fref),
        xaSbGetVal(nth(1n, tref), blkidx),
        xaAirInstSrc(ins)
      ];
    } else {
      return null;
    }
  }
}

/** Set of the candidates' test result names. */
export function xaAirH2lFuseCvars(ks: unknown, cands: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirH2lFuseCvars(tail(ks), cands, xaSbPut(head(xaSbGetVal(head(ks), cands)), true, acc));
  }
}

/** Count the operand uses of the names in `cset` across every instruction and terminator of blocks `b..nb-1`. */
export function xaAirH2lFuseUses(blocks: unknown, b: unknown, nb: unknown, cset: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const a1 = xaAirH2lFuseUsesInsts(insts, 0n, al_len(insts), cset, acc);
    return xaAirH2lFuseUses(blocks, al_wrap((b + 1n)), nb, cset, ((term === null) ? a1 : xaAirH2lFuseCountOps(xaAirTermArgs(term), cset, a1)));
  }
}

/** Count candidate uses in the operands of instructions `i..n-1`. */
export function xaAirH2lFuseUsesInsts(insts: unknown, i: unknown, n: unknown, cset: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirH2lFuseUsesInsts(insts, al_wrap((i + 1n)), n, cset, xaAirH2lFuseCountOps(xaAirInstArgs(al_vec_ref(insts, i)), cset, acc));
  }
}

/** Count candidate `var` operands, including those inside `blk-ref` argument lists and `sw-arm` groups. */
export function xaAirH2lFuseCountOps(ops: unknown, cset: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    if ((!pairp(o))) {
      return xaAirH2lFuseCountOps(tail(ops), cset, acc);
    } else if (al_eq(head(o), sym("var"))) {
      const nm = nth(1n, o);
      return xaAirH2lFuseCountOps(tail(ops), cset, (
        al_truthy(xaSbHasP(nm, cset))
          ? xaSbPut(nm, al_wrap((1n + (al_truthy(xaSbHasP(nm, acc)) ? xaSbGetVal(nm, acc) : 0n))), acc)
          : acc
      ));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lFuseCountOps(xaAppendFast(nth(2n, o), tail(ops)), cset, acc);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lFuseCountOps(cons(nth(2n, o), tail(ops)), cset, acc);
    } else {
      return xaAirH2lFuseCountOps(tail(ops), cset, acc);
    }
  }
}

/** Keep the candidates whose test result is used exactly once (by their own `br`). */
export function xaAirH2lFuseKeep(ks: unknown, cands: unknown, uses: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const c = xaSbGetVal(head(ks), cands);
    return xaAirH2lFuseKeep(tail(ks), cands, uses, (al_equal(xaSbGetVal(head(c), uses), 1n) ? xaSbPut(head(ks), c, acc) : acc));
  }
}

/**
 * Lower a fused vector-family test and `br` (`xa-air-h2l-fuse-blocks` entry `fz`) into tag-5 and header-subtag
 * branches straight to the targets, publishing the loaded subtag for the true target, whose only predecessor this
 * test is: its first vector read reuses the subtag instead of reloading the header.
 */
export function xaAirH2lEmitIsBr(fz: unknown, st: unknown): unknown {
  const xOp = xaAirH2lSubstOp(nth(1n, fz), xaAirH2lStSubst(st));
  const subtags = nth(2n, fz);
  const tblk = nth(3n, fz);
  const fblk = nth(4n, fz);
  const src = nth(6n, fz);
  const st0 = xaAirH2lStSetSrc(st, src);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st0);
  const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const t5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 5n]], tail(tr));
  const brh = xaAirH2lFreshBlk(tail(t5r));
  const hblk = head(brh);
  const st1 = (() => {
    const __th_1 = tail(brh);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(t5r), hblk, null, fblk, null, src), __th_1);
    return xaAirH2lOpenBlk(hblk, null, null, __th_2);
  })();
  const hr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), -5n]], st1);
  const sr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248n]], tail(hr));
  const st2 = xaAirH2lEmitSubtagBr(head(sr), subtags, tblk, fblk, src, tail(sr));
  const vs = xaAirH2lStVs(st2);
  if (((vs === null) || (!(al_eq(xaAirVOpTag(xOp), sym("var")))))) {
    return st2;
  } else {
    return xaAirH2lStSetVs(st2, xaAirH2lVsWith(vs, 6n, xaSbPut(nth(5n, fz), cons(xaAirVOpArg1(xOp), head(sr)), al_vec_ref(vs, 6n))));
  }
}

/** Branch on masked subtag `subv`: each listed subtag jumps to `tblk`, and a mismatch of the last one to `fblk`. */
export function xaAirH2lEmitSubtagBr(subv: unknown, subtags: unknown, tblk: unknown, fblk: unknown, src: unknown, st: unknown): unknown {
  const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), head(subtags)]], st);
  if ((tail(subtags) === null)) {
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), tblk, null, fblk, null, src), tail(cr));
  } else {
    const brn = xaAirH2lFreshBlk(tail(cr));
    const __th_1 = tail(brn);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), tblk, null, head(brn), null, src), __th_1);
    const __th_3 = xaAirH2lOpenBlk(head(brn), null, null, __th_2);
    return xaAirH2lEmitSubtagBr(subv, tail(subtags), tblk, fblk, src, __th_3);
  }
}

/** Copy of the 9-slot vector shape state `vs` with slot `i` replaced by `v`. */
export function xaAirH2lVsWith(vs: unknown, i: unknown, v: unknown): unknown {
  return [
    ((i === 0n) ? v : al_vec_ref(vs, 0n)),
    ((i === 1n) ? v : al_vec_ref(vs, 1n)),
    ((i === 2n) ? v : al_vec_ref(vs, 2n)),
    ((i === 3n) ? v : al_vec_ref(vs, 3n)),
    ((i === 4n) ? v : al_vec_ref(vs, 4n)),
    ((i === 5n) ? v : al_vec_ref(vs, 5n)),
    ((i === 6n) ? v : al_vec_ref(vs, 6n)),
    ((i === 7n) ? v : al_vec_ref(vs, 7n)),
    ((i === 8n) ? v : al_vec_ref(vs, 8n)),
    ((i === 9n) ? v : al_vec_ref(vs, 9n)),
    ((i === 10n) ? v : al_vec_ref(vs, 10n))
  ];
}

/** Add each skipped read's `result -> reused result` pair to the refine/check substitution map. */
export function xaAirH2lVsMergeSubst(ks: unknown, cse: unknown, subst: unknown): unknown {
  if ((ks === null)) {
    return subst;
  } else {
    return xaAirH2lVsMergeSubst(tail(ks), cse, xaSbPut(head(ks), xaSbGetVal(head(ks), cse), subst));
  }
}

/** Finish lowering block `b`: remember its published headers for the blocks it dominates. */
export function xaAirH2lVsLeave(b: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if ((vs === null)) {
    return st;
  } else {
    return xaAirH2lStSetVs(st, xaAirH2lVsWith(vs, 3n, xaSbPut(b, al_vec_ref(vs, 2n), al_vec_ref(vs, 3n))));
  }
}

/**
 * Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
 * elision, lower all blocks, and rebuild indices.
 */
export function xaAirH2lFnWithData(fn: unknown, dataMap: unknown): unknown {
  const fparams = xaAirFnParams(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const sr = xaAirH2lSeedBlks(blocks, 0n, nb, new Map(), xaAirH2lSeedParams(fparams, new Map()), null, new Map(), dataMap);
  const meta = xaAirH2lScanMeta(blocks, 0n, nb, head(sr), valtbl, new Map(), null, null, sym("none"));
  const escan = head(meta);
  const kmap1 = xaAirH2lPropMultiPred(blocks, nb, escan, xaAirH2lPropSinglePred(blocks, 1n, nb, head(escan), tail(escan), nth(1n, sr)));
  const hasReg = nth(1n, meta);
  const vsr = (
    (al_truthy(hasReg) || (al_len(tail(escan)) > 0n))
      ? null
      : xaAirH2lVsAnalyze(fn, head(sr), valtbl, dataMap, nth(2n, meta))
  );
  const subst0 = ((vsr === null) ? head(sr) : xaAirH2lVsMergeSubst(mapKeys(head(vsr)), head(vsr), head(sr)));
  const fsel = (
    al_truthy(hasReg)
      ? [new Map(), new Map(), null]
      : xaAirH2lFpSelect(blocks, nb, escan, kmap1, subst0, valtbl)
  );
  const conv0 = head(fsel);
  const bpm = nth(2n, fsel);
  const finfo = xaAirH2lF64Sites(reverse(nth(2n, sr)), valtbl, blocks, subst0, kmap1, new Map(), null, new Map());
  const pbox = nth(2n, finfo);
  const elideM = xaAirH2lF64ElideSet(blocks, nb, valtbl, subst0, kmap1, conv0, bpm, finfo);
  const st0a = xaAirH2lStSetElidebox(xaAirH2lStSetKinds(xaAirH2lMkSt(xaAirH2lReserveParams(fparams, valtbl), blkidx, subst0), kmap1, dataMap), elideM);
  const lc = nth(3n, sr);
  const st0l = xaAirH2lStSetLocalf(st0a, ((al_len(lc) === 0n) ? lc : xaAirH2lLocalfPrune(blocks, 0n, nb, lc)));
  const st0v = (
    (vsr === null)
      ? st0l
      : xaAirH2lStSetVs(st0l, xaAirH2lVsWith(tail(vsr), 7n, xaAirH2lFuseBlocks(blocks, nb, blkidx, head(escan), tail(escan))))
  );
  const st0b = (al_truthy(hasReg) ? xaAirH2lStSetTraptype(st0v, sym("no-share")) : st0v);
  const fpn = (
    (al_len(conv0) === 0n)
      ? null
      : xaAirH2lFpNames(mapKeys(conv0), nth(1n, fsel), new Map(), new Map(), st0b)
  );
  const fp = ((fpn === null) ? null : [head(head(fpn)), tail(head(fpn)), bpm]);
  const st0 = ((fpn === null) ? st0b : tail(fpn));
  const seed = ((al_len(pbox) === 0n) ? ((fp === null) ? new Map() : nth(1n, fp)) : ((fp === null) ? pbox : xaAirH2lMergeMaps(mapKeys(pbox), pbox, nth(1n, fp))));
  const st1 = xaAirH2lBlksLoop(blocks, 0n, nb, valtbl, fp, seed, st0);
  const tt = xaAirH2lStTraptype(st1);
  const st2 = (pairp(tt) ? xaAirH2lEmitSharedTrapBlks(tt, st1) : st1);
  const rawBlks = reverse(xaAirH2lStFblks(st2));
  const bi = xaAirLBuildBlksLoop(rawBlks, 0n, null, null, null, new Map(), null, 0n, new Map());
  return xaAirMkFn(
    xaAirFnName(fn),
    fparams,
    xaAirFnRets(fn),
    xaAirFnEffects(fn),
    xaAirFnCaps(fn),
    xaAirListToVec(nth(0n, bi)),
    nth(1n, bi),
    nth(2n, bi),
    nth(3n, bi),
    xaAirFnAttrs(fn)
  );
}

/** Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map. */
export function xaAirH2lFn(fn: unknown): unknown {
  return xaAirH2lFnWithData(fn, new Map());
}

/** Legalize every function in a module from AIR-H to AIR-L in order. */
export function xaAirH2lFnsLoop(fns: unknown, dataMap: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirH2lFnsLoop(tail(fns), dataMap, cons(xaAirH2lFnWithData(head(fns), dataMap), acc));
  }
}

/**
 * Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
 * lowered functions.
 */
export function xaAirH2lMod(hmod: unknown): unknown {
  const dataMap = xaAirH2lBuildDataKinds(xaAirModData(hmod), new Map());
  const fns1 = xaAirH2lFnsLoop(xaAirModFuncs(hmod), dataMap, null);
  const privP = xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged");
  const fns = xaAirLFixEffectsOpts(fns1, privP);
  return xaAirOk(xaAirMkMod(xaAirModName(hmod), xaAirModData(hmod), fns, xaAirModAttrs(hmod)));
}

/** Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module. */
export function xaAirLowerToLModForms(modName: unknown, forms: unknown, topFnName: unknown): unknown {
  const hr = xaAirLowerModForms(modName, forms, topFnName);
  if (al_truthy(xaAirErrP(hr))) {
    return hr;
  } else {
    const hmod = tail(hr);
    const privP = xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged");
    const vr1 = xaAirVerifyModOpts(hmod, privP);
    if ((head(vr1) === null)) {
      return xaAirErr(xaAirLJoinErrs(nth(1n, vr1), ""));
    } else {
      const lr = xaAirH2lMod(hmod);
      if (al_truthy(xaAirErrP(lr))) {
        return lr;
      } else {
        const lmod = tail(lr);
        const vr2 = xaAirVerifyModOpts(lmod, privP);
        if ((head(vr2) === null)) {
          return xaAirErr(xaAirLJoinErrs(nth(1n, vr2), ""));
        } else {
          return xaAirOk(lmod);
        }
      }
    }
  }
}

/** Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name. */
export function xaAirLowerToLForms(modName: unknown, forms: unknown): unknown {
  return xaAirLowerToLModForms(modName, forms, "xa_main");
}

/** Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text. */
export function xaAirLowerToLText(modName: unknown, src: unknown): unknown {
  if ((!stringp(src))) {
    return xaAirErr("air-lower: expected string source");
  } else {
    const forms = xaStdParseLisp(src);
    const lr = xaAirLowerToLForms(modName, forms);
    if (al_truthy(xaAirErrP(lr))) {
      return lr;
    } else {
      return xaAirOk(xaAirPrintMod(tail(lr)));
    }
  }
}

/**
 * Test TC `sandbox` == 2, the Tier-1 mode in which AOT code runs for a host closure handed to `xa-jit-sandbox`;
 * no sandbox holds `ffi`, so foreign code must not run there. Returns `(b1-var . st)`.
 */
export function xaAirLEmitSb2Test(st: unknown): unknown {
  const sr = xaAirLEmit1("sbm", "i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], st);
  return xaAirLEmit1("sbc", "b1", "l.eq", [[sym("var"), head(sr)], [sym("imm-i"), 2n]], tail(sr));
}

/**
 * Emit the Tier-1 gate ahead of an `extern-c` call or an `ffi-callback` address: under a Tier-1 sandbox a cold block
 * traps "Capability violation" (trap kind `cap`). The normal path is one TC load, a compare and a not-taken branch;
 * returns the state positioned in the passing block.
 */
export function xaAirLEmitFfiSbGate(st: unknown): unknown {
  const cr = xaAirLEmitSb2Test(st);
  const bt = xaAirLFreshBlk("sbt_", tail(cr));
  const bo = xaAirLFreshBlk("sbo_", tail(bt));
  const __th_1 = tail(bo);
  const __th_2 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(cr), head(bt), head(bo)), __th_1);
  const __th_3 = xaAirLOpenBlk(head(bt), null, ["cold"], __th_2);
  const __th_4 = xaAirLCloseBlk(xaAirMkTerm("trap", [[sym("imm-sym"), "cap"]], null, null), __th_3);
  return xaAirLOpenBlk(head(bo), null, null, __th_4);
}

/**
 * Under a Tier-1 sandbox, branch to block `b-tier1` (an inline FFI op's cold `call.rt` path, whose runtime entry gate
 * raises "Capability violation"); returns the state positioned in a fresh fall-through block.
 */
export function xaAirLEmitSb2Br(bTier1: unknown, st: unknown): unknown {
  const cr = xaAirLEmitSb2Test(st);
  const bo = xaAirLFreshBlk("sbo_", tail(cr));
  const __th_1 = tail(bo);
  const __th_2 = xaAirLCloseBlk(xaAirLEmitBrPlain(head(cr), bTier1, head(bo)), __th_1);
  return xaAirLOpenBlk(head(bo), null, null, __th_2);
}

