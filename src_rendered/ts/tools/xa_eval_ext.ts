// [Alien pure view (ts) | 813 fns, 0 structs | 140 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=3, pmap=1, io=9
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs: any, d: any): any { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

/** List of strings (escaped chunks, formatted lines, exports, CLI argv, suite names). */
export type XaeStrList = readonly string[];

/** List of symbols (builtin names, parameter lists, symbol key lists). */
export type XaeSymList = readonly string[];

/** Set of string keys (type params, alias DFS sets, module export/def sets, lexical shadow sets). */
export type XaeStrSet = ReadonlyMap<string, boolean>;

/** String-to-string lookup table (module privacy maps). */
export type XaeStrMap = ReadonlyMap<string, string>;

/** String-to-integer lookup table (module type-arity maps, macro gensym ownership maps). */
export type XaeStrIntMap = ReadonlyMap<string, bigint>;

/** Symbol-keyed table holding arbitrary evaluator values (global bindings, struct/type registry). */
export type XaeSymMap = ReadonlyMap<string, unknown>;

/** Pair of strings (module prefix and local name). */
export type XaeStrPair = [string, string];

/** Lexical environment association list mapping bound symbols to runtime values. */
export type XaeLenv = readonly [string, unknown][];

/** Token stream or iterative formatter work stack of tagged items (tag-code . payload). */
export type XaeTaggedList = readonly [bigint, unknown][];

/** Interpreted callable (closure, builtin, or future) represented as a 0-arg descriptor thunk. */
export type XaeCallable = (() => readonly unknown[]);

/** Result pair from high-level try helpers: (ok-bool . value-or-error-msg). */
export type XaeTryRes = [boolean, unknown];

/** Polymorphic predicate function type used by higher-order list helpers. */
export type XaePred<A> = ((a0: A) => boolean);

/** Unforgeable marker tagging normal return values inside catch-return envelopes. */
export function xaeOkSentinel(): unknown {
  return null;
}

/** Unforgeable marker tagging (return-val ...) unwind envelopes inside catch-return. */
export function xaeRetSentinel(): unknown {
  return null;
}

/** Unforgeable marker tagging raised runtime errors across catch-return boundaries. */
export function xaeErrSentinel(): unknown {
  return null;
}

/** Unforgeable cons-head marker distinguishing packed multi-values from ordinary lists. */
export function xaeMvSentinel(): unknown {
  return null;
}

/** Unforgeable vector-slot-0 marker identifying interpreted future thunks. */
export function xaeFutureSentinel(): unknown {
  return null;
}

/** Unwinds evaluation to the enclosing evaluator boundary with an error envelope. */
export function xaeRaise(msg: string): unknown {
  throw cons(xaeErrSentinel, msg);
}

/**
 * Errors the compiled runtime reports WITHOUT a trailing newline (user (error ...) and parse-lisp errors): xa-try must return
 * exactly the same string as compiled code, so these are carried as #(nonl msg) and unwrapped at the boundaries.
 */
export function xaeRaiseNonl(msg: string): unknown {
  throw cons(xaeErrSentinel, [sym("nonl"), msg]);
}

/** Unwraps the raw error string from either a plain message or a #(nonl msg) wrapper. */
export function xaeErrText(m: unknown): unknown {
  if (vecp(m)) {
    return al_at(m, 1n);
  } else {
    return m;
  }
}

/** Recognizes packed multi-value envelopes produced by (values ...) with 2+ results. */
export function xaeMvp(v: unknown): boolean {
  return (pairp(v) && al_eq(head(v), xaeMvSentinel));
}

/** Truncates a multi-value envelope to its primary (first) value for single-value contexts. */
export function xaeSingle(v: unknown): unknown {
  if ((pairp(v) && al_eq(head(v), xaeMvSentinel))) {
    return al_list_head_or(tail(v), null);
  } else {
    return v;
  }
}

/** Checks whether an integer fits in Alien's signed 61-bit tagged fixnum range. */
export function xaeFix61p(n: unknown): unknown {
  return (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n)));
}

/** Wraps an arbitrary-precision integer modulo 2^61 into signed 61-bit fixnum range. */
export function xaeToFix61(n: unknown): unknown {
  if (al_truthy(xaeFix61p(n))) {
    return n;
  } else {
    const m = al_mod(n, 2305843009213693952n);
    if ((m >= 1152921504606846976n)) {
      return (m - 2305843009213693952n);
    } else {
      return m;
    }
  }
}

/**
 * Interpreted closures and builtins are represented as native 0-arg pure closures
 * returning a descriptor vector, so native functionp/vecp/pairp/mapp/pidp/eq/equal
 * all behave with 100% exact parity without tag collisions or escaping effects.
 * Precomputes closure dispatch bitmask: bit0=has-contracts, bit1=has-ptypes, bit2=has-ret-type.
 */
export function xaeCloFlags(reqs: unknown, ens: unknown, decs: unknown, ptypes: unknown, rt: unknown): bigint {
  const f0 = (((!(reqs === null)) || (!(ens === null)) || (!(decs === null))) ? 1n : 0n);
  const f1 = ((!(ptypes === null)) ? (f0 | 2n) : f0);
  const hasRt = (
    al_bool((!(rt === null))) &&
    (al_equal(rt, "any") || (al_equal(rt, "bool") || al_bool((!al_truthy(xaePtTrivialP(rt))))))
  );
  if (al_truthy(hasRt)) {
    return (f1 | 4n);
  } else {
    return f1;
  }
}

/** Builds an interpreted closure carrying contracts plus parameter/return runtime type guards in a uniform 12-slot vector. */
export function xaeMakeCloT(params: unknown, body: unknown, lenv: XaeLenv, genv: readonly unknown[], name: unknown, reqs: unknown, ens: unknown, decs: unknown, ptypes: unknown, rt: unknown): XaeCallable {
  const desc = [
    sym("xae-clo"),
    params,
    body,
    lenv,
    genv,
    name,
    reqs,
    ens,
    decs,
    ptypes,
    rt,
    xaeCloFlags(reqs, ens, decs, ptypes, rt)
  ];
  return (() => {
    return desc;
  });
}

/** Builds an interpreted closure with requires, ensures, and decreases contracts (no runtime type guards). */
export function xaeMakeCloCd(params: unknown, body: unknown, lenv: XaeLenv, genv: readonly unknown[], name: unknown, reqs: unknown, ens: unknown, decs: unknown): XaeCallable {
  return xaeMakeCloT(params, body, lenv, genv, name, reqs, ens, decs, null, null);
}

/** Builds an interpreted closure with requires/ensures contracts and no decreases or type guards. */
export function xaeMakeCloC(params: unknown, body: unknown, lenv: XaeLenv, genv: readonly unknown[], name: unknown, reqs: unknown, ens: unknown): XaeCallable {
  return xaeMakeCloCd(params, body, lenv, genv, name, reqs, ens, null);
}

/** Builds a plain interpreted closure with no contracts or runtime type annotations. */
export function xaeMakeClo(params: unknown, body: unknown, lenv: XaeLenv, genv: readonly unknown[], name: unknown): XaeCallable {
  return xaeMakeCloC(params, body, lenv, genv, name, null, null);
}

/** Wraps a builtin name in a zero-arg descriptor closure for uniform functionp/eq parity. */
export function xaeMakeBuiltin(bname: string): XaeCallable {
  const desc = [sym("xae-builtin"), bname];
  return (() => {
    return desc;
  });
}

/** Wraps a thunk closure and memoization id in a future descriptor closure. */
export function xaeMakeFutureId(fid: bigint, val: unknown): XaeCallable {
  const desc = [xaeFutureSentinel, val, fid];
  return (() => {
    return desc;
  });
}

/** Wraps a restored or uncached thunk in a future descriptor closure with id -1. */
export function xaeMakeFuture(val: unknown): XaeCallable {
  return xaeMakeFutureId(-1n, val);
}

/** Recognizes interpreted future objects without misclassifying ordinary closures. */
export function xaeFuturep(v: unknown): boolean {
  return (
    al_truthy(functionp(v))
      ? (() => {
        const desc = v();
        return (vecp(desc) && (al_bool((al_len(desc) >= 2n)) && al_eq(al_at(desc, 0n), xaeFutureSentinel)));
      })()
      : null
  );
}

/**
 * genv = (vec bindings node peers crashed is-child structs stash env-id depth ctr chk fcache barrier try-depth nest-try)
 * Reads the global symbol-to-value binding map from evaluator state.
 */
export function xaeGenvBindings(genv: readonly unknown[]): XaeSymMap {
  return al_at(genv, 0n);
}

/** Reads the local distributed-actor node descriptor from evaluator state. */
export function xaeGenvNode(genv: readonly unknown[]): unknown {
  return al_at(genv, 1n);
}

/** Reads the map of connected remote actor peer nodes from evaluator state. */
export function xaeGenvPeers(genv: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  return al_at(genv, 2n);
}

/** Reads the set of child actor pids that reported internal crash tags. */
export function xaeGenvCrashed(genv: readonly unknown[]): ReadonlyMap<unknown, unknown> {
  return al_at(genv, 3n);
}

/** Returns whether this evaluator instance runs inside a spawned child actor thread. */
export function xaeGenvIsChild(genv: readonly unknown[]): boolean {
  return al_at(genv, 4n);
}

/** Reads the struct/ADT descriptor and type-declaration registry from evaluator state. */
export function xaeGenvStructs(genv: readonly unknown[]): XaeSymMap {
  return al_at(genv, 5n);
}

/** Reads the selective-receive mailbox stash of unmatched actor messages. */
export function xaeGenvStash(genv: readonly unknown[]): readonly unknown[] {
  return al_at(genv, 6n);
}

/** Reads the unique environment identity used to detect cross-environment closure calls. */
export function xaeGenvId(genv: readonly unknown[]): unknown {
  return al_at(genv, 7n);
}

/** Returns t iff genv is a sandboxed pure macro-expansion environment where effectful builtins are forbidden. */
export function xaeGenvPureP(genv: readonly unknown[]): boolean {
  const gid = xaeGenvId(genv);
  return (pairp(gid) && al_eq(head(gid), sym("pure-env")));
}

/** Reads the current non-tail evaluation nesting depth for recursion-limit enforcement. */
export function xaeGenvDepth(genv: readonly unknown[]): bigint {
  return al_at(genv, 8n);
}

/** Reads whether --check-contracts runtime contract checking is enabled. */
export function xaeGenvCtr(genv: readonly unknown[]): boolean {
  return al_at(genv, 9n);
}

/** Reads the (depth . pending-return-types) frame used for O(1)-stack typed tail calls. */
export function xaeGenvChk(genv: readonly unknown[]): unknown {
  return al_at(genv, 10n);
}

/** Reads the (next-id . results-map) future memoization cache from evaluator state. */
export function xaeGenvFcache(genv: readonly unknown[]): unknown {
  return al_at(genv, 11n);
}

/** 12: task barrier flag (t while evaluating a pmap/pmap-vec/pfold/force/par-let task body outside any catch-return of that body) */
export function xaeGenvBarrier(genv: readonly unknown[]): boolean {
  return al_at(genv, 12n);
}

/** Reads the current xa-try nesting depth from evaluator state (0 outside xa-try). */
export function xaeGenvTryDepth(genv: readonly unknown[]): bigint {
  return al_at(genv, 13n);
}

/** Reads the cached native xa-try nestability probe result (0 unchecked, 1 nestable, -1 not nestable). */
export function xaeGenvNestTry(genv: readonly unknown[]): bigint {
  return al_at(genv, 14n);
}

/** Reads the active with-arena nesting depth (capped at 64 for compiled-runtime parity). */
export function xaeGenvArenaDepth(genv: readonly unknown[]): bigint {
  return al_at(genv, 15n);
}

/** Returns non-zero once any hot pure builtin has been globally redefined, disabling direct fast paths. */
export function xaeGenvHotRedef(genv: readonly unknown[]): bigint {
  return al_at(genv, 16n);
}

/** Returns updated evaluator state with a replaced global binding map. */
export function xaeGenvWithBindings(genv: readonly unknown[], nb: XaeSymMap): readonly unknown[] {
  return mapPut(genv, 0n, nb);
}

/** Returns updated evaluator state with a replaced local distributed node descriptor. */
export function xaeGenvWithNode(genv: readonly unknown[], nn: unknown): readonly unknown[] {
  return mapPut(genv, 1n, nn);
}

/** Returns updated evaluator state with a replaced remote actor peer table. */
export function xaeGenvWithPeers(genv: readonly unknown[], np: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return mapPut(genv, 2n, np);
}

/** Returns updated evaluator state with a replaced crashed-child pid set. */
export function xaeGenvWithCrashed(genv: readonly unknown[], nc: ReadonlyMap<unknown, unknown>): readonly unknown[] {
  return mapPut(genv, 3n, nc);
}

/** Returns updated evaluator state with a replaced struct/ADT metadata registry. */
export function xaeGenvWithStructs(genv: readonly unknown[], ns: XaeSymMap): readonly unknown[] {
  return mapPut(genv, 5n, ns);
}

/** Returns updated evaluator state with a replaced selective-receive message stash. */
export function xaeGenvWithStash(genv: readonly unknown[], nst: readonly unknown[]): readonly unknown[] {
  return mapPut(genv, 6n, nst);
}

/** Returns updated evaluator state with a replaced non-tail recursion depth counter. */
export function xaeGenvWithDepth(genv: readonly unknown[], nd: bigint): readonly unknown[] {
  return mapPut(genv, 8n, nd);
}

/** Returns updated evaluator state with contract-checking mode toggled. */
export function xaeGenvWithCtr(genv: readonly unknown[], nc: boolean): readonly unknown[] {
  return mapPut(genv, 9n, nc);
}

/** Returns updated evaluator state with a replaced pending typed-return check frame. */
export function xaeGenvWithChk(genv: readonly unknown[], nck: unknown): readonly unknown[] {
  return mapPut(genv, 10n, nck);
}

/** Returns updated evaluator state with a replaced future memoization cache. */
export function xaeGenvWithFcache(genv: readonly unknown[], nfc: unknown): readonly unknown[] {
  return mapPut(genv, 11n, nfc);
}

/** Returns updated evaluator state with the parallel-task catch-return barrier flag updated. */
export function xaeGenvWithBarrier(genv: readonly unknown[], nb: boolean): readonly unknown[] {
  return mapPut(genv, 12n, nb);
}

/** Returns updated evaluator state with a replaced xa-try nesting depth. */
export function xaeGenvWithTryDepth(genv: readonly unknown[], td: bigint): readonly unknown[] {
  return mapPut(genv, 13n, td);
}

/** Returns updated evaluator state with a replaced native xa-try nestability cache flag. */
export function xaeGenvWithNestTry(genv: readonly unknown[], nt: bigint): readonly unknown[] {
  return mapPut(genv, 14n, nt);
}

/** Returns updated evaluator state with the active with-arena nesting depth updated. */
export function xaeGenvWithArenaDepth(genv: readonly unknown[], nad: bigint): readonly unknown[] {
  return mapPut(genv, 15n, nad);
}

/** Searches lexical bindings by symbol identity. Two entries per turn reduce loop overhead on misses. */
export function xaeLenvFind<K, V>(sym_2: K, lenv: readonly [K, V][]): unknown {
  if ((lenv === null)) {
    return null;
  } else {
    const ent = head(lenv);
    const rest = tail(lenv);
    if (al_eq(head(ent), sym_2)) {
      return ent;
    } else if ((rest === null)) {
      return null;
    } else {
      const next = head(rest);
      if (al_eq(head(next), sym_2)) {
        return next;
      } else {
        return xaeLenvFind(sym_2, tail(rest));
      }
    }
  }
}

/** Private missing-binding marker keeps bound nil distinct from an absent global. */
export function xaeUnboundSentinel(): unknown {
  return null;
}

/** Resolves lexical and global bindings before falling back to the unbound t/nil constants. */
export function xaeEnvLookup(sym_2: string, lenv: XaeLenv, genv: readonly unknown[]): unknown {
  const ent = xaeLenvFind(sym_2, lenv);
  if (al_truthy(ent)) {
    return tail(ent);
  } else {
    const v = al_map_get_or(xaeGenvBindings(genv), sym_2, xaeUnboundSentinel);
    if ((!(al_eq(v, xaeUnboundSentinel)))) {
      return v;
    } else if (al_eq(sym_2, true)) {
      return true;
    } else if (al_eq(sym_2, sym("nil"))) {
      return null;
    } else {
      return xaeRaise(("Unbound symbol: " + String(sym_2)));
    }
  }
}

/** Returns t iff sym is one of the hot pure builtins eligible for unshadowed direct dispatch in xae-eval-special-d. */
export function xaeHotBiP(sym_2: string): boolean {
  switch (sym_2) {
    case sym("="):
    case sym("-"):
    case sym("+"):
    case sym("*"):
    case sym("<"):
    case sym(">"):
    case sym("<="):
    case sym(">="):
    case sym("cons"):
    case sym("car"):
    case sym("cdr"):
    case sym("list"):
    case sym("apply"):
    case sym("funcall"):
    case sym("null"):
    case sym("not"):
    case sym("eq"):
    case sym("fx+"):
    case sym("fx-"):
    case sym("fx="):
    case sym("fx<"):
    case sym("fx>"):
    case sym("fx<="):
    case sym("fx>="):
    case sym("f64+"):
    case sym("f64-"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Inserts or overwrites a top-level symbol binding in the threaded global environment, invalidating hot-builtin fast paths if needed. */
export function xaeEnvDefineGlobal(sym_2: string, val: unknown, genv: readonly unknown[]): readonly unknown[] {
  const g1 = xaeGenvWithBindings(genv, mapPut(xaeGenvBindings(genv), sym_2, val));
  if (((xaeGenvHotRedef(g1) === 0n) && al_truthy(xaeHotBiP(sym_2)))) {
    return mapPut(g1, 16n, 1n);
  } else {
    return g1;
  }
}

/** Tests whether every element of a proper list satisfies a predicate (tail-recursive). */
export function xaeListAllP<A>(pred: XaePred<A>, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xaeListAllP(pred, tail(xs));
  } else {
    return null;
  }
}

/** Tests whether any element of a proper list satisfies a predicate (tail-recursive). */
export function xaeListAnyP<A>(pred: XaePred<A>, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(pred(head(xs)))) {
    return true;
  } else {
    return xaeListAnyP(pred, tail(xs));
  }
}

/** Maps a function over a proper list using an accumulator (tail-recursive). */
export function xaeListMapAcc<A, B>(f: ((a0: A) => B), xs: readonly A[], acc: readonly B[]): readonly B[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaeListMapAcc(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Counts elements of a proper list tail-recursively, returning -1 on improper/dotted tails. */
export function xaeProperListLenLoop(xs: unknown, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaeProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Verifies a value is a proper list and returns its length, raising a formatted error otherwise. */
export function xaeCheckProperList(xs: unknown, who: string): bigint {
  const n = xaeProperListLenLoop(xs, 0n);
  if ((n < 0n)) {
    return xaeRaise((who + ": expected proper list, got " + xaeFormatSexp(xs)));
  } else {
    return n;
  }
}

/** Maps a runtime value to the compiler-parity type name used in error diagnostics. */
export function xaeTypeName(v: unknown): string {
  if ((v === null)) {
    return "nil";
  } else if (numberp(v)) {
    return "integer";
  } else if (pairp(v)) {
    return "pair";
  } else if (stringp(v)) {
    return "string";
  } else if (symbolp(v)) {
    return "symbol";
  } else if (al_truthy(xaeFuturep(v))) {
    return "object";
  } else if (al_truthy(functionp(v))) {
    return "function";
  } else if (f64p(v)) {
    return "f64";
  } else if (vecp(v)) {
    return "vec";
  } else if (mapp(v)) {
    return "map";
  } else if (al_truthy(slicep(v))) {
    return "slice";
  } else if (al_truthy(pidp(v))) {
    return "pid";
  } else if (Array.isArray(v)) {
    return "i64-vec";
  } else if ((v instanceof Float64Array)) {
    return "f64-vec";
  } else if ((v instanceof Float32Array)) {
    return "f32-vec";
  } else if ((v instanceof Int32Array)) {
    return "i32-vec";
  } else if ((v instanceof Uint8Array)) {
    return "u8-vec";
  } else {
    return "object";
  }
}

/** Normalizes anonymous lambda/future/empty names to "function" for arity mismatch messages. */
export function xaeArityDisplayName(fnName: unknown): string {
  if (((fnName === null) ||
    al_equal(fnName, "") ||
    al_equal(fnName, "<lambda>") ||
    al_equal(fnName, "<future>"))) {
    return "function";
  } else {
    return fnName;
  }
}

/** Raises an exact-arity mismatch error matching the compiled runtime's diagnostic format. */
export function xaeRaiseArity(fnName: unknown, expected: bigint, got: bigint): unknown {
  return xaeRaise(("Arity mismatch: " + xaeArityDisplayName(fnName) + " expects " + String(expected) + ((expected === 1n) ? " argument, got " : " arguments, got ") + String(got)));
}

/** Raises a minimum-arity mismatch error for variadic callables like funcall and apply. */
export function xaeRaiseArityMin(fnName: unknown, minN: bigint, got: bigint): unknown {
  return xaeRaise(("Arity mismatch: " + xaeArityDisplayName(fnName) + " expects at least " + String(minN) + ((minN === 1n) ? " argument, got " : " arguments, got ") + String(got)));
}

/** Tests whether a list has strictly more than a threshold number of pairs without scanning the full tail. */
export function xaeLenGtP(xs: unknown, lim: bigint): boolean {
  if ((lim <= 0n)) {
    return pairp(xs);
  } else if (pairp(xs)) {
    return xaeLenGtP(tail(xs), al_wrap((lim - 1n)));
  } else {
    return null;
  }
}

/** Enforces zero-argument arity for nullary builtins. */
export function xaeArity0(args: unknown, name: unknown): unknown {
  if ((args === null)) {
    return null;
  } else {
    return xaeRaiseArity("function", 0n, xaeProperListLenLoop(args, 0n));
  }
}

/** Enforces unary arity and extracts the single argument for 1-arg builtins. */
export function xaeArity1(args: unknown, name: unknown): unknown {
  if ((pairp(args) && (tail(args) === null))) {
    return head(args);
  } else {
    return xaeRaiseArity("function", 1n, xaeProperListLenLoop(args, 0n));
  }
}

/** Enforces binary arity for 2-arg builtins. */
export function xaeArity2(args: unknown, name: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    return args;
  } else {
    return xaeRaiseArity("function", 2n, xaeProperListLenLoop(args, 0n));
  }
}

/** Enforces ternary arity for 3-arg builtins. */
export function xaeArity3(args: unknown, name: unknown): unknown {
  if ((pairp(args) &&
    pairp(tail(args)) &&
    pairp(tail(tail(args))) &&
    (tail(tail(tail(args))) === null))) {
    return args;
  } else {
    return xaeRaiseArity("function", 3n, xaeProperListLenLoop(args, 0n));
  }
}

/** Enforces 4-argument arity for 4-arg builtins. */
export function xaeArity4(args: unknown, name: unknown): unknown {
  if ((pairp(args) &&
    pairp(tail(args)) &&
    pairp(tail(tail(args))) &&
    pairp(tail(tail(tail(args)))) &&
    (tail(tail(tail(tail(args)))) === null))) {
    return args;
  } else {
    return xaeRaiseArity("function", 4n, xaeProperListLenLoop(args, 0n));
  }
}

/** Validates that a builtin argument is an integer (fixnum or BigInt). */
export function xaeExpectInt(v: unknown, name: unknown): unknown {
  if (numberp(v)) {
    return v;
  } else {
    return xaeRaise("Expected integer");
  }
}

/** Validates that an index argument is a 61-bit fixnum, rejecting BigInt indices for AOT parity. */
export function xaeExpectIdx(v: unknown, name: unknown): unknown {
  if ((numberp(v) && al_truthy(xaeFix61p(v)))) {
    return v;
  } else {
    return xaeRaise("Expected integer");
  }
}

/** Validates that a value is an integer within signed 64-bit raw i64 range, raising overflow or type error. */
export function xaeExpectI64(v: unknown, name: unknown): unknown {
  if (al_truthy(xaeFix64p(v))) {
    return v;
  } else if (numberp(v)) {
    return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
  } else {
    return xaeRaise(("Type error: expected i64, got " + xaeTypeName(v)));
  }
}

/** Validates that a builtin argument is a string. */
export function xaeExpectStr(v: unknown, name: unknown): unknown {
  if (stringp(v)) {
    return v;
  } else {
    return xaeRaise("Expected string");
  }
}

/** Validates that an argument is a vector, matching compiled runtime error messages per caller builtin. */
export function xaeExpectVec(v: unknown, name: unknown): unknown {
  if (vecp(v)) {
    return v;
  } else if ((al_equal(name, "vec-ref") || al_equal(name, "vec-set"))) {
    return xaeRaise((name + " expects vec, got " + xaeTypeName(v)));
  } else if (al_equal(name, "vec-len")) {
    return xaeRaise("Index out of bounds");
  } else if (al_equal(name, "pmap-vec")) {
    return xaeRaise("Runtime type error");
  } else {
    return xaeRaise("Expected vector");
  }
}

/** Validates that a builtin argument is a map. */
export function xaeExpectMap(v: unknown, name: unknown): unknown {
  if (mapp(v)) {
    return v;
  } else {
    return xaeRaise("Expected map");
  }
}

/** Validates that a builtin argument is an actor pid. */
export function xaeExpectPid(v: unknown, name: unknown): unknown {
  if (al_truthy(pidp(v))) {
    return v;
  } else {
    return xaeRaise("Expected pid");
  }
}

/** Validates that a builtin argument is a byte slice. */
export function xaeExpectSlice(v: unknown, name: unknown): unknown {
  if (al_truthy(slicep(v))) {
    return v;
  } else {
    return xaeRaise("Expected slice");
  }
}

/** Validates that an argument is numeric (f64 or integer) with caller-specific type error parity. */
export function xaeExpectF64num(v: unknown, name: unknown): unknown {
  if ((f64p(v) || numberp(v))) {
    return v;
  } else if ((al_equal(name, "f64-vec-from-list") || al_equal(name, "f64-vec-set"))) {
    return xaeRaise(("expected an f64 value, got " + xaeTypeName(v)));
  } else {
    return xaeRaise("Expected integer");
  }
}

/** Validates that a proper list contains only strings. */
export function xaeCheckStrList(xs: unknown, who: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    xaeExpectStr(head(xs), who);
    return xaeCheckStrList(tail(xs), who);
  } else {
    return xaeRaise((who + " expects proper list of strings"));
  }
}

/** Validates string elements for >1030-arg string-append calls with compiler-parity diagnostics. */
export function xaeCheckStrListLong(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (stringp(head(xs))) {
      return xaeCheckStrListLong(tail(xs));
    } else {
      return xaeRaise(("string-append expects strings, got " + xaeTypeName(head(xs))));
    }
  } else {
    return xaeRaise("Expected string");
  }
}

/** Validates that a proper list contains only symbols (used by export and macro forms). */
export function xaeCheckSymList(xs: unknown, who: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (symbolp(head(xs))) {
      return xaeCheckSymList(tail(xs), who);
    } else {
      return xaeRaise((who + " expects symbol, got " + xaeFormatSexp(head(xs))));
    }
  } else {
    return xaeRaise((who + " expects proper list of symbols"));
  }
}

/** Maps escapable ASCII control/quote/backslash byte codes to their Lisp string-literal escapes. */
export function xaeEscChar(cc: bigint, ch: string): string {
  switch (cc) {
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
    case 9n:
    {
      return "\\t";
    }
    case 13n:
    {
      return "\\r";
    }
    default:
    {
      return ch;
    }
  }
}

/** Tail-recursively scans string bytes and wraps the escaped text in double quotes. */
export function xaeEscLoop(s: string, idx: bigint, lim: bigint, acc: XaeStrList): string {
  if ((idx >= lim)) {
    return bytesConcat(reverse(cons("\"", acc)));
  } else {
    const cc = al_at(s, idx);
    const rep = (
      ((cc === 92n) || (cc === 34n) || (cc === 10n) || (cc === 9n) || (cc === 13n))
        ? xaeEscChar(cc, "")
        : stringRef(s, idx)
    );
    return xaeEscLoop(s, al_wrap((idx + 1n)), lim, cons(rep, acc));
  }
}

/** Formats a string as a double-quoted Lisp literal with standard backslash escapes. */
export function xaeEscapeStr(s: string): string {
  return xaeEscLoop(s, 0n, al_len(s), ["\""]);
}

/** Recognizes 2-element (quote x) lists so the formatter prints them using shorthand 'x syntax. */
export function xaeIsQuoteForm(v: unknown): boolean {
  return (
    pairp(v) &&
    (al_eq(head(v), sym("quote")) && (pairp(tail(v)) && al_bool((tail(tail(v)) === null))))
  );
}

/** Splits a pair chain into reversed proper elements and its final tail (nil or dotted cdr). */
export function xaeCollectList(cur: unknown, acc: readonly unknown[]): [readonly unknown[], unknown] {
  if (pairp(cur)) {
    return xaeCollectList(tail(cur), cons(head(cur), acc));
  } else {
    return cons(acc, cur);
  }
}

/** Pushes reversed list elements separated by spaces onto the iterative formatter work stack. */
export function xaePushRevElems(relems: readonly unknown[], stk: XaeTaggedList): XaeTaggedList {
  if ((relems === null)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, head(relems)), stk);
    const nxt = tail(relems);
    if ((nxt === null)) {
      return s1;
    } else {
      return xaePushRevElems(nxt, cons(cons(0n, " "), s1));
    }
  }
}

/** Pushes vector elements in index order separated by spaces onto the iterative formatter stack. */
export function xaePushVecElems(v: readonly unknown[], idx: bigint, stk: XaeTaggedList): XaeTaggedList {
  if ((idx < 0n)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, al_at(v, idx)), stk);
    if ((idx === 0n)) {
      return s1;
    } else {
      return xaePushVecElems(v, al_wrap((idx - 1n)), cons(cons(0n, " "), s1));
    }
  }
}

/** Stack-driven iterative S-expression serializer matching native format-sexp plus #<fn>/#<future>. */
export function xaeFmtLoop(stk: XaeTaggedList, out: XaeStrList): string {
  if ((stk === null)) {
    return bytesConcat(reverse(out));
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const item = tail(top);
    if ((tag === 0n)) {
      return xaeFmtLoop(rem, cons(item, out));
    } else if ((item === null)) {
      return xaeFmtLoop(rem, cons("nil", out));
    } else if (symbolp(item)) {
      return xaeFmtLoop(rem, cons(xaStdSymRepr(String(item)), out));
    } else if (numberp(item)) {
      return xaeFmtLoop(rem, cons(String(item), out));
    } else if (stringp(item)) {
      return xaeFmtLoop(rem, cons(xaeEscapeStr(item), out));
    } else if (vecp(item)) {
      const n = al_len(item);
      const s1 = cons(cons(0n, ")"), rem);
      const s2 = xaePushVecElems(item, al_wrap((n - 1n)), s1);
      return xaeFmtLoop(s2, cons("#(", out));
    } else if (mapp(item)) {
      return xaeFmtLoop(rem, cons(("#<map:" + String(al_len(item)) + ">"), out));
    } else if (al_truthy(pidp(item))) {
      return xaeFmtLoop(rem, cons(formatSexp(item), out));
    } else if (f64p(item)) {
      return xaeFmtLoop(rem, cons(String(item), out));
    } else if ((Array.isArray(item) ||
      (item instanceof Float64Array) ||
      (item instanceof Float32Array) ||
      (item instanceof Int32Array) ||
      (item instanceof Uint8Array))) {
      return xaeFmtLoop(rem, cons(formatSexp(item), out));
    } else if (al_truthy(slicep(item))) {
      return xaeFmtLoop(rem, cons(xaeEscapeStr(String(item)), out));
    } else if (al_truthy(functionp(item))) {
      return xaeFmtLoop(rem, cons((al_truthy(xaeFuturep(item)) ? "#<future>" : "#<fn>"), out));
    } else if (pairp(item)) {
      if (al_truthy(xaeIsQuoteForm(item))) {
        return xaeFmtLoop(cons(cons(1n, head(tail(item))), rem), cons("'", out));
      } else {
        const col = xaeCollectList(item, null);
        const relems = head(col);
        const tail_2 = tail(col);
        const s1 = cons(cons(0n, ")"), rem);
        const s2 = ((tail_2 === null) ? s1 : cons(cons(0n, " . "), cons(cons(1n, tail_2), s1)));
        const s3 = xaePushRevElems(relems, s2);
        return xaeFmtLoop(s3, cons("(", out));
      }
    } else {
      return xaeFmtLoop(rem, cons("#<obj>", out));
    }
  }
}

/** Formats any Alien runtime value into its canonical S-expression string representation. */
export function xaeFormatSexp(val: unknown): string {
  return xaeFmtLoop([cons(1n, val)], null);
}

/** Tail-recursively builds an indentation string using 8-space chunks to minimize consing. */
export function xaeSpacesLoop(n: bigint, acc: XaeStrList): string {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 8n)) {
    return xaeSpacesLoop(al_wrap((n - 8n)), cons("        ", acc));
  } else {
    return xaeSpacesLoop(al_wrap((n - 1n)), cons(" ", acc));
  }
}

/** Returns a string of n ASCII spaces for pretty-printer indentation. */
export function xaeSpaces(n: bigint): string {
  return xaeSpacesLoop(n, null);
}

/** Formats a list of values with xae-format-sexp joined by a fixed separator string. */
export function xaeFmtListSep(xs: readonly unknown[], sep: string, acc: XaeStrList): string {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = xaeFormatSexp(head(xs));
    const nxt = tail(xs);
    if ((nxt === null)) {
      return bytesConcat(reverse(cons(s, acc)));
    } else {
      return xaeFmtListSep(nxt, sep, cons(sep, cons(s, acc)));
    }
  }
}

/** Formats each sub-form with xae-format-pretty prefixed by a newline-plus-indent pad. */
export function xaeFmtPrettyItems(xs: readonly unknown[], ind: bigint, pad: string, acc: XaeStrList): string {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = (pad + xaeFormatPretty(head(xs), ind));
    return xaeFmtPrettyItems(tail(xs), ind, pad, cons(s, acc));
  }
}

/** 88-column pretty printer for def/let/par-let/if/progn forms matching native format-program. */
export function xaeFormatPretty(val: unknown, ind: bigint): string {
  if ((pairp(val) &&
    (al_eq(head(val), sym("defun")) ||
      al_eq(head(val), sym("defun-local")) ||
      al_eq(head(val), sym("def")) ||
      al_eq(head(val), sym("def-"))))) {
    const n = xaeProperListLenLoop(val, 0n);
    if ((n >= 4n)) {
      const kw = String(head(val));
      const nm = xaeFormatSexp(nth(1n, val));
      const ps = nth(2n, val);
      const pstr = xaeFormatSexp(ps);
      const body = tail(tail(tail(val)));
      const hdr = ("(" + kw + " " + nm + " " + pstr);
      const flat = (hdr + " " + xaeFmtListSep(body, " ", null) + ")");
      if ((al_wrap((al_len(flat) + ind)) <= 88n)) {
        return flat;
      } else {
        const nind = al_wrap((ind + 2n));
        const pad = ("\n" + xaeSpaces(nind));
        return (hdr + xaeFmtPrettyItems(body, nind, pad, null) + ")");
      }
    } else {
      return xaeFormatSexp(val);
    }
  } else {
    const flat = xaeFormatSexp(val);
    if (((al_wrap((al_len(flat) + ind)) <= 88n) || (!pairp(val)))) {
      return flat;
    } else {
      const n = xaeProperListLenLoop(val, 0n);
      if ((n < 0n)) {
        return flat;
      } else {
        const hd = head(val);
        const nind = al_wrap((ind + 2n));
        const pad = ("\n" + xaeSpaces(nind));
        if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && (n >= 3n) && pairp(nth(1n, val)))) {
          const kw = String(hd);
          const bnds = nth(1n, val);
          const bindind = al_wrap((ind + (al_eq(hd, sym("let")) ? 6n : 10n)));
          const bpad = ("\n" + xaeSpaces(bindind));
          const firstB = xaeFormatPretty(head(bnds), bindind);
          const restB = xaeFmtPrettyItems(tail(bnds), bindind, bpad, null);
          const body = tail(tail(val));
          return ("(" + kw + " (" + firstB + restB + ")" + xaeFmtPrettyItems(body, nind, pad, null) + ")");
        } else if ((al_eq(hd, sym("if")) && ((n === 3n) || (n === 4n)))) {
          const tst = xaeFormatPretty(nth(1n, val), al_wrap((ind + 4n)));
          const thn = xaeFormatPretty(nth(2n, val), nind);
          if ((n === 4n)) {
            return ("(if " + tst + pad + thn + pad + xaeFormatPretty(nth(3n, val), nind) + ")");
          } else {
            return ("(if " + tst + pad + thn + ")");
          }
        } else if ((al_eq(hd, sym("progn")) && (n >= 2n))) {
          return ("(progn" + xaeFmtPrettyItems(tail(val), nind, pad, null) + ")");
        } else {
          return flat;
        }
      }
    }
  }
}

/** Formats top-level forms separated by blank lines with a single trailing newline. */
export function xaeFormatProgramLoop(forms: readonly unknown[], acc: XaeStrList): string {
  if ((forms === null)) {
    return bytesConcat(reverse(cons("\n", acc)));
  } else {
    const s = xaeFormatPretty(head(forms), 0n);
    const nxt = tail(forms);
    if ((nxt === null)) {
      return xaeFormatProgramLoop(nxt, cons(s, acc));
    } else {
      return xaeFormatProgramLoop(nxt, cons("\n\n", cons(s, acc)));
    }
  }
}

/** Validates a proper list of forms and pretty-prints them as a complete Alien source file. */
export function xaeFormatProgram(forms: unknown): string {
  xaeCheckProperList(forms, "format-program");
  if ((forms === null)) {
    return "";
  } else {
    return xaeFormatProgramLoop(forms, null);
  }
}

/** Tests whether an ASCII byte code is S-expression whitespace (space, tab, LF, CR). */
export function xaeIsWs(cc: bigint): boolean {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Tests whether an ASCII byte code terminates an unquoted atom token. */
export function xaeIsDelim(cc: bigint): boolean {
  return al_or(
    xaeIsWs(cc),
    () => (
      al_bool((cc === 40n)) ||
      (
        al_bool((cc === 41n)) ||
        (
          al_bool((cc === 59n)) ||
          (
            al_bool((cc === 34n)) ||
            (al_bool((cc === 39n)) || (al_bool((cc === 44n)) || al_bool((cc === 96n))))
          )
        )
      )
    )
  );
}

/** Advances the scanner index past a semicolon line comment up to the terminating newline or EOF. */
export function xaeSkipComment(s: string, idx: bigint, n: bigint): bigint {
  if ((idx >= n)) {
    return idx;
  } else if ((al_at(s, idx) === 10n)) {
    return idx;
  } else {
    return xaeSkipComment(s, al_wrap((idx + 1n)), n);
  }
}

/** Advances the scanner index across an unquoted symbol or numeric atom until the next delimiter. */
export function xaeScanAtom(s: string, idx: bigint, n: bigint): bigint {
  if ((idx >= n)) {
    return idx;
  } else if (al_truthy(xaeIsDelim(al_at(s, idx)))) {
    return idx;
  } else {
    return xaeScanAtom(s, al_wrap((idx + 1n)), n);
  }
}

/** Translates backslash escape characters inside string and |symbol| literals. */
export function xaeUnescChar(cc: bigint, ch: string): string {
  switch (cc) {
    case 110n:
    {
      return "\n";
    }
    case 116n:
    {
      return "\t";
    }
    case 114n:
    {
      return "\r";
    }
    case 34n:
    {
      return "\"";
    }
    case 92n:
    {
      return "\\";
    }
    default:
    {
      return ch;
    }
  }
}

/** Scans a quoted string or |...| escaped symbol until its matching terminator, raising on EOF. */
export function xaeScanStr(s: string, idx: bigint, n: bigint, segStart: bigint, acc: XaeStrList, term: bigint): [bigint, string] {
  if ((idx >= n)) {
    return xaeRaise(((term === 34n) ? "Unterminated string literal" : "Unterminated |symbol|"));
  } else {
    const cc = al_at(s, idx);
    if ((cc === term)) {
      const acc2 = ((idx > segStart) ? cons(al_sub(s, segStart, idx), acc) : acc);
      return cons(al_wrap((idx + 1n)), bytesConcat(reverse(acc2)));
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      const acc2 = ((idx > segStart) ? cons(al_sub(s, segStart, idx), acc) : acc);
      const ncc = al_at(s, al_wrap((idx + 1n)));
      const rep = (
        ((ncc === 110n) || (ncc === 116n) || (ncc === 114n) || (ncc === 34n) || (ncc === 92n))
          ? xaeUnescChar(ncc, "")
          : stringRef(s, al_wrap((idx + 1n)))
      );
      return xaeScanStr(s, al_wrap((idx + 2n)), n, al_wrap((idx + 2n)), cons(rep, acc2), term);
    } else {
      return xaeScanStr(s, al_wrap((idx + 1n)), n, segStart, acc, term);
    }
  }
}

/**
 * Token kinds: 1=LPAREN, 2=RPAREN, 3=QUOTE, 4=STR, 5=ATOM, 6=HASH_LPAREN, 7=QUASIQUOTE, 8=UNQUOTE, 9=UNQUOTE_SPLICING, 10=|SYMBOL|
 * Lexes Alien source text into tagged tokens covering parens, #(...), quotes, strings, |syms|, and atoms.
 */
export function xaeTokLoop(s: string, idx: bigint, n: bigint, acc: XaeTaggedList): XaeTaggedList {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    const cc = al_at(s, idx);
    if (al_truthy(xaeIsWs(cc))) {
      return xaeTokLoop(s, al_wrap((idx + 1n)), n, acc);
    } else if ((cc === 59n)) {
      return xaeTokLoop(s, xaeSkipComment(s, al_wrap((idx + 1n)), n), n, acc);
    } else if (((cc === 35n) && (al_wrap((idx + 1n)) < n) && (al_at(s, al_wrap((idx + 1n))) === 40n))) {
      return xaeTokLoop(s, al_wrap((idx + 2n)), n, cons(cons(6n, null), acc));
    } else if ((cc === 40n)) {
      return xaeTokLoop(s, al_wrap((idx + 1n)), n, cons(cons(1n, null), acc));
    } else if ((cc === 41n)) {
      return xaeTokLoop(s, al_wrap((idx + 1n)), n, cons(cons(2n, null), acc));
    } else if ((cc === 39n)) {
      return xaeTokLoop(s, al_wrap((idx + 1n)), n, cons(cons(3n, null), acc));
    } else if ((cc === 96n)) {
      return xaeTokLoop(s, al_wrap((idx + 1n)), n, cons(cons(7n, null), acc));
    } else if ((cc === 44n)) {
      if (((al_wrap((idx + 1n)) < n) && (al_at(s, al_wrap((idx + 1n))) === 64n))) {
        return xaeTokLoop(s, al_wrap((idx + 2n)), n, cons(cons(9n, null), acc));
      } else {
        return xaeTokLoop(s, al_wrap((idx + 1n)), n, cons(cons(8n, null), acc));
      }
    } else if ((cc === 34n)) {
      const res = xaeScanStr(s, al_wrap((idx + 1n)), n, al_wrap((idx + 1n)), null, 34n);
      return xaeTokLoop(s, head(res), n, cons(cons(4n, tail(res)), acc));
    } else if ((cc === 124n)) {
      const res = xaeScanStr(s, al_wrap((idx + 1n)), n, al_wrap((idx + 1n)), null, 124n);
      return xaeTokLoop(s, head(res), n, cons(cons(10n, tail(res)), acc));
    } else {
      const end = xaeScanAtom(s, idx, n);
      return xaeTokLoop(s, end, n, cons(cons(5n, al_sub(s, idx, end)), acc));
    }
  }
}

/** Checks whether every byte in a string slice is an ASCII decimal digit. */
export function xaeAllDigits(s: string, idx: bigint, n: bigint): boolean {
  if ((idx >= n)) {
    return true;
  } else {
    const cc = al_at(s, idx);
    if (((cc < 48n) || (cc > 57n))) {
      return null;
    } else {
      return xaeAllDigits(s, al_wrap((idx + 1n)), n);
    }
  }
}

/** Recognizes optional-minus decimal integer literals for exact Fixnum/BigInt parsing. */
export function xaeIsIntStr(s: string): boolean {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else {
    const c0 = al_at(s, 0n);
    if (((c0 === 45n) && (n > 1n))) {
      return xaeAllDigits(s, 1n, n);
    } else {
      return xaeAllDigits(s, 0n, n);
    }
  }
}

/**
 * f64 literal token: [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent (1.5 -0.5 1e5 1.0e+22);
 * "1." ".5" "1e" "e5" "1.2.3" "0x1f" "a.b" stay symbols. Same grammar as the runtime reader / xa-std-fl-lit-p.
 * Advances past a run of ASCII decimal digits while matching the f64 literal grammar.
 */
export function xaeFlDigits(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaeFlDigits(s, (i + 1n), n);
    } else {
      return i;
    }
  }
}

/** Parses an optional [eE][+-]?D+ float exponent suffix, returning -1 if the exponent has no digits. */
export function xaeFlExpEnd(s: string, i: bigint, n: bigint): bigint {
  if (((i < n) && (al_equal(al_at(s, i), 101n) || al_equal(al_at(s, i), 69n)))) {
    const j = (
      (((i + 1n) < n) && (al_equal(al_at(s, (i + 1n)), 45n) || al_equal(al_at(s, (i + 1n)), 43n)))
        ? (i + 2n)
        : (i + 1n)
    );
    const k = xaeFlDigits(s, j, n);
    if (al_equal(k, j)) {
      return -1n;
    } else {
      return k;
    }
  } else {
    return i;
  }
}

/** Validates the runtime f64 literal grammar so invalid forms like 1. or .5 remain symbols. */
export function xaeFlLitP(s: string): boolean {
  const n = al_len(s);
  const c0 = ((n > 0n) ? al_at(s, 0n) : 0n);
  const i1 = ((al_equal(c0, 45n) || al_equal(c0, 43n)) ? 1n : 0n);
  const e1 = xaeFlDigits(s, i1, n);
  if (al_equal(e1, i1)) {
    return null;
  } else {
    const dot = (al_bool((e1 < n)) && al_equal(al_at(s, e1), 46n));
    const e2 = (al_truthy(dot) ? xaeFlDigits(s, (e1 + 1n), n) : e1);
    if ((al_truthy(dot) && al_equal(e2, (e1 + 1n)))) {
      return null;
    } else {
      const e3 = xaeFlExpEnd(s, e2, n);
      return (al_equal(e3, n) ? (al_truthy(dot) ? dot : al_bool((e3 > e2))) : null);
    }
  }
}

/** Converts a bare atom token into nil, t, Fixnum/BigInt, f64, dotted-pair sentinel, or symbol. */
export function xaeParseAtom(s: string): unknown {
  const low = stringDowncase(s);
  if (al_equal(low, "nil")) {
    return null;
  } else if (al_equal(low, "t")) {
    return true;
  } else if (al_truthy(xaeIsIntStr(s))) {
    return al_int(s);
  } else if (al_truthy(xaeFlLitP(s))) {
    return f64_2(s);
  } else if (al_equal(s, ".")) {
    return xaeDotMarker();
  } else {
    return stringToSymbol(s);
  }
}

/** Applies stacked prefix reader macros (', `, ,, ,@) around a parsed datum from innermost outward. */
export function xaeWrapQuotes(val: unknown, qs: readonly bigint[]): unknown {
  if ((qs === null)) {
    return val;
  } else {
    const q = head(qs);
    if ((q === 7n)) {
      return xaeWrapQuotes([sym("quasiquote"), val], tail(qs));
    } else if ((q === 8n)) {
      return xaeWrapQuotes([sym("unquote"), val], tail(qs));
    } else if ((q === 9n)) {
      return xaeWrapQuotes([sym("unquote-splicing"), val], tail(qs));
    } else {
      return xaeWrapQuotes([sym("quote"), val], tail(qs));
    }
  }
}

/**
 * A bare unescaped "." token is the dotted-pair marker (an f64 NaN: no token can produce one); the quoted tokens |.| and
 * (quote .) are ordinary symbols. A marker that is not the penultimate item of a list turns back into the symbol '.
 */
export function xaeDotMarker(): number {
  return (f64_2(0n) / f64_2(0n));
}

/** Detects the NaN dotted-pair sentinel produced exclusively by an unescaped bare "." token. */
export function xaeDotP(x: unknown): boolean {
  return (f64p(x) && al_bool((!(x === x))));
}

/** Converts a non-structural dotted-pair sentinel back into the ordinary symbol '. */
export function xaeUndot(x: unknown): unknown {
  if (al_truthy(xaeDotP(x))) {
    return sym(".");
  } else {
    return x;
  }
}

/** Reverses accumulated frame elements while restoring any non-structural dot sentinels to symbols. */
export function xaeFixDots(ritems: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((ritems === null)) {
    return acc;
  } else {
    return xaeFixDots(tail(ritems), cons(xaeUndot(head(ritems)), acc));
  }
}

/** Reverses elements before a penultimate dot onto the dotted tail cdr. */
export function xaeBuildDottedRev(ritems: readonly unknown[], acc: unknown): unknown {
  if ((ritems === null)) {
    return acc;
  } else {
    return xaeBuildDottedRev(tail(ritems), cons(xaeUndot(head(ritems)), acc));
  }
}

/** Checks whether a reversed frame ends with the valid dotted-pair pattern (a ... . b). */
export function xaeHasDotPenult(ritems: readonly unknown[]): boolean {
  return (
    pairp(ritems)
      ? (pairp(tail(ritems)) ? (pairp(tail(tail(ritems))) ? xaeDotP(head(tail(ritems))) : null) : null)
      : null
  );
}

/** Finalizes a closed list or #(...) vector frame, rejecting dotted pairs inside vector literals. */
export function xaeCloseFrame(fkind: bigint, ritems: readonly unknown[]): unknown {
  if ((fkind === 2n)) {
    if (al_truthy(xaeHasDotPenult(ritems))) {
      return xaeRaise("Dotted pair syntax not allowed inside vector literal");
    } else {
      return vec(...(xaeFixDots(ritems, null)));
    }
  } else if (al_truthy(xaeHasDotPenult(ritems))) {
    return xaeBuildDottedRev(tail(tail(ritems)), xaeUndot(head(ritems)));
  } else {
    return xaeFixDots(ritems, null);
  }
}

/** Wraps a completed datum in any pending prefix quotes and appends it to the active parser frame. */
export function xaeParseAttach(val: unknown, stk: readonly (readonly unknown[])[], kstk: readonly bigint[], qstk: readonly (readonly bigint[])[], toks: XaeTaggedList): readonly unknown[] {
  const qs = head(qstk);
  const w = xaeWrapQuotes(((!(qs === null)) ? xaeUndot(val) : val), qs);
  const nstk = cons(cons(w, head(stk)), tail(stk));
  const nqstk = cons(null, tail(qstk));
  return xaeParseLoop(toks, nstk, kstk, nqstk);
}

/**
 * kstk kinds: 0=TOP, 1=LIST, 2=VEC
 * Iterative shift-reduce S-expression parser enforcing balanced frames, quotes, and dotted-pair rules.
 */
export function xaeParseLoop(toks: XaeTaggedList, stk: readonly (readonly unknown[])[], kstk: readonly bigint[], qstk: readonly (readonly bigint[])[]): readonly unknown[] {
  if ((toks === null)) {
    if ((pairp(tail(stk)) || (!(head(qstk) === null)))) {
      return xaeRaise("Unclosed '(' or '#(' or dangling quote");
    } else {
      return xaeFixDots(head(stk), null);
    }
  } else {
    const tok = head(toks);
    const rem = tail(toks);
    const kind = head(tok);
    const val = tail(tok);
    switch (kind) {
      case 3n:
      {
        return xaeParseLoop(rem, stk, kstk, cons(cons(3n, head(qstk)), tail(qstk)));
      }
      case 7n:
      {
        return xaeParseLoop(rem, stk, kstk, cons(cons(7n, head(qstk)), tail(qstk)));
      }
      case 8n:
      {
        return xaeParseLoop(rem, stk, kstk, cons(cons(8n, head(qstk)), tail(qstk)));
      }
      case 9n:
      {
        return xaeParseLoop(rem, stk, kstk, cons(cons(9n, head(qstk)), tail(qstk)));
      }
      case 1n:
      {
        return xaeParseLoop(rem, cons(null, stk), cons(1n, kstk), cons(null, qstk));
      }
      case 6n:
      {
        return xaeParseLoop(rem, cons(null, stk), cons(2n, kstk), cons(null, qstk));
      }
      case 2n:
      {
        if ((tail(stk) === null)) {
          return xaeRaise("Unexpected ')'");
        } else if ((!(head(qstk) === null))) {
          return xaeRaise("Dangling quote before ')'");
        } else {
          const closed = xaeCloseFrame(head(kstk), head(stk));
          return xaeParseAttach(closed, tail(stk), tail(kstk), tail(qstk), rem);
        }
      }
      case 4n:
      {
        return xaeParseAttach(val, stk, kstk, qstk, rem);
      }
      case 10n:
      {
        return xaeParseAttach(stringToSymbol(val), stk, kstk, qstk, rem);
      }
      default:
      {
        return xaeParseAttach(xaeParseAtom(val), stk, kstk, qstk, rem);
      }
    }
  }
}

/**
 * The compiler merges identical string / BigInt literals into one constant, so
 * (eq "ab" "ab") is t in compiled code: intern literals per source text.
 */
export function xaeInternToks(toks: XaeTaggedList, m: ReadonlyMap<unknown, unknown>, acc: XaeTaggedList): XaeTaggedList {
  if ((toks === null)) {
    return reverse(acc);
  } else {
    const tok = head(toks);
    const kind = head(tok);
    const val = tail(tok);
    if ((kind === 4n)) {
      const hit = m.get(val);
      if ((hit === null)) {
        return xaeInternToks(tail(toks), mapPut(m, val, [val]), cons(tok, acc));
      } else {
        return xaeInternToks(tail(toks), m, cons(cons(4n, head(hit)), acc));
      }
    } else if (((kind === 5n) && (al_len(val) >= 19n) && al_truthy(xaeIsIntStr(val)))) {
      const n = al_int(val);
      const key = [sym("big"), val];
      const hit = m.get(key);
      if ((hit === null)) {
        return xaeInternToks(tail(toks), mapPut(m, key, [n]), cons(cons(4n, n), acc));
      } else {
        return xaeInternToks(tail(toks), m, cons(cons(4n, head(hit)), acc));
      }
    } else {
      return xaeInternToks(tail(toks), m, cons(tok, acc));
    }
  }
}

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
export function xaeSkipShebang(s: string, n: bigint): bigint {
  if (((n >= 2n) && (al_at(s, 0n) === 35n) && (al_at(s, 1n) === 33n))) {
    const nl = xaeSkipComment(s, 2n, n);
    if ((nl < n)) {
      return al_wrap((nl + 1n));
    } else {
      return n;
    }
  } else {
    return 0n;
  }
}

/** Tokenizes, interns string/BigInt literals for eq parity, and parses Alien source into a form list. */
export function xaeParseLisp(src: string): readonly unknown[] {
  const n = al_len(src);
  const start = xaeSkipShebang(src, n);
  const toks = xaeInternToks(xaeTokLoop(src, start, n, null), new Map(), null);
  return xaeParseLoop(toks, [null], [0n], [null]);
}

/** Pushes vector elements onto an iterative work stack. */
export function xaePushVecWork<A>(v: readonly A[], idx: bigint, stk: readonly A[]): readonly A[] {
  if ((idx < 0n)) {
    return stk;
  } else {
    return xaePushVecWork(v, al_wrap((idx - 1n)), cons(al_at(v, idx), stk));
  }
}

/** Pushes map keys and values onto an iterative work stack. */
export function xaePushMapWork<K, V>(m: ReadonlyMap<K, V>, ks: readonly K[], stk: readonly unknown[]): readonly unknown[] {
  if ((ks === null)) {
    return stk;
  } else {
    const k0 = head(ks);
    return xaePushMapWork(m, tail(ks), cons(k0, cons(m.get(k0), stk)));
  }
}

/** Iteratively verifies that a value graph contains only pure immutable data (no closures or futures). */
export function xaePureLoop(stk: readonly unknown[]): boolean {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    if (((item === null) ||
      numberp(item) ||
      stringp(item) ||
      symbolp(item) ||
      al_truthy(pidp(item)) ||
      f64p(item) ||
      al_truthy(slicep(item)) ||
      Array.isArray(item) ||
      (item instanceof Float64Array) ||
      (item instanceof Float32Array) ||
      (item instanceof Int32Array) ||
      (item instanceof Uint8Array))) {
      return xaePureLoop(rem);
    } else if (pairp(item)) {
      return xaePureLoop(cons(head(item), cons(tail(item), rem)));
    } else if (vecp(item)) {
      return xaePureLoop(xaePushVecWork(item, al_wrap((al_len(item) - 1n)), rem));
    } else if (mapp(item)) {
      return xaePureLoop(xaePushMapWork(item, mapKeys(item), rem));
    } else if (al_truthy(xaeFuturep(item))) {
      return null;
    } else {
      return null;
    }
  }
}

/** Returns true iff a value and all nested containers are pure immutable values safe to send across actors. */
export function xaeIsPureP(val: unknown): boolean {
  return xaePureLoop([val]);
}

/** Enforces pure immutability for actor message sends and spawn args, raising a descriptive error on failure. */
export function xaeCheckPure(val: unknown, who: string): unknown {
  if (al_truthy(xaeIsPureP(val))) {
    return val;
  } else {
    return xaeRaise((who + ": value is not pure immutable: " + xaeFormatSexp(val)));
  }
}

/** Extracts the numeric node id from a formatted #<pid node.local> value. */
export function xaePidNodeId(pid: Pid): bigint {
  const s = formatSexp(pid);
  const dot = stringFind(s, ".", 6n);
  return al_int(al_sub(s, 6n, dot));
}

/** Extracts the numeric local actor id from a formatted #<pid node.local> value. */
export function xaePidLocalId(pid: Pid): bigint {
  const s = formatSexp(pid);
  const dot = stringFind(s, ".", 6n);
  const n = al_len(s);
  return al_int(al_sub(s, al_wrap((dot + 1n)), al_wrap((n - 1n))));
}

/** Serializes an interpreted closure descriptor and its captured lexical snapshot into a pure vector for spawn. */
export function xaeSnapClo(desc: readonly unknown[], sub: XaeLenv): readonly unknown[] {
  return [
    sym("sc"),
    al_at(desc, 1n),
    al_at(desc, 2n),
    sub,
    al_at(desc, 5n),
    al_at(desc, 6n),
    al_at(desc, 7n),
    al_vec_get_or(desc, 9n, null),
    al_vec_get_or(desc, 10n, null)
  ];
}

/** Snapshots pure values, builtins, futures, and closures (up to bounded depth) from a lexical env for child actors. */
export function xaeSnapLenv(lenv: XaeLenv, depth: bigint, acc: XaeLenv): XaeLenv {
  if ((lenv === null)) {
    return reverse(acc);
  } else {
    const ent = head(lenv);
    const sym_2 = head(ent);
    const v = tail(ent);
    if (al_truthy(xaeFuturep(v))) {
      if ((depth > 0n)) {
        const tdesc = (al_at(v(), 1n))();
        const sub = xaeSnapLenv(al_at(tdesc, 3n), al_wrap((depth - 1n)), null);
        return xaeSnapLenv(tail(lenv), depth, cons(cons(sym_2, [sym("sfut"), xaeSnapClo(tdesc, sub)]), acc));
      } else {
        return xaeSnapLenv(tail(lenv), depth, acc);
      }
    } else if (al_truthy(xaeIsPureP(v))) {
      return xaeSnapLenv(tail(lenv), depth, cons(cons(sym_2, [sym("sv"), v]), acc));
    } else if (al_truthy(functionp(v))) {
      const desc = v();
      if (al_eq(al_at(desc, 0n), sym("xae-builtin"))) {
        return xaeSnapLenv(tail(lenv), depth, cons(cons(sym_2, [sym("sb"), al_at(desc, 1n)]), acc));
      } else if ((al_eq(al_at(desc, 0n), sym("xae-clo")) && (depth > 0n))) {
        const sub = xaeSnapLenv(al_at(desc, 3n), al_wrap((depth - 1n)), null);
        return xaeSnapLenv(tail(lenv), depth, cons(cons(sym_2, xaeSnapClo(desc, sub)), acc));
      } else {
        return xaeSnapLenv(tail(lenv), depth, acc);
      }
    } else {
      return xaeSnapLenv(tail(lenv), depth, acc);
    }
  }
}

/** Serializes a top-level builtin or closure value into a sendable snapshot vector for actor spawn. */
export function xaeSnapFn(fn: XaeCallable): readonly unknown[] {
  const desc = fn();
  if (al_eq(al_at(desc, 0n), sym("xae-builtin"))) {
    return [sym("sb"), al_at(desc, 1n)];
  } else {
    return xaeSnapClo(desc, xaeSnapLenv(al_at(desc, 3n), 4n, null));
  }
}

/** Serializes non-default global bindings into pure snapshot entries transferable across OS-thread actors. */
export function xaeSnapGenvLoop(m: XaeSymMap, ks: XaeSymList, acc: XaeSymMap): XaeSymMap {
  if ((ks === null)) {
    return acc;
  } else {
    const sym_2 = head(ks);
    const v = m.get(sym_2);
    if (al_truthy(functionp(v))) {
      const desc = v();
      if (al_eq(al_at(desc, 0n), xaeFutureSentinel)) {
        return xaeSnapGenvLoop(m, tail(ks), mapPut(acc, sym_2, [sym("sfut"), xaeSnapFn(al_at(desc, 1n))]));
      } else if (al_eq(al_at(desc, 0n), sym("xae-builtin"))) {
        if (al_eq(al_at(desc, 1n), sym_2)) {
          return xaeSnapGenvLoop(m, tail(ks), acc);
        } else {
          return xaeSnapGenvLoop(m, tail(ks), mapPut(acc, sym_2, [sym("sb"), al_at(desc, 1n)]));
        }
      } else {
        const sub = xaeSnapLenv(al_at(desc, 3n), 4n, null);
        return xaeSnapGenvLoop(m, tail(ks), mapPut(acc, sym_2, xaeSnapClo(desc, sub)));
      }
    } else if (al_truthy(xaeIsPureP(v))) {
      return xaeSnapGenvLoop(m, tail(ks), mapPut(acc, sym_2, [sym("sv"), v]));
    } else {
      return xaeSnapGenvLoop(m, tail(ks), acc);
    }
  }
}

/** Bundles global bindings, node/peer state, struct metadata, and contract mode for spawning a child actor. */
export function xaeSnapGenv(genv: readonly unknown[]): readonly unknown[] {
  const m = xaeGenvBindings(genv);
  return [
    xaeSnapGenvLoop(m, mapKeys(m), new Map()),
    xaeGenvNode(genv),
    xaeGenvPeers(genv),
    xaeGenvStructs(genv),
    xaeGenvCtr(genv)
  ];
}

/** Reconstructs a live lexical environment from a spawned actor's serialized closure snapshot. */
export function xaeRestoreLenv(entries: XaeLenv, genv: readonly unknown[], acc: XaeLenv): XaeLenv {
  if ((entries === null)) {
    return reverse(acc);
  } else {
    const ent = head(entries);
    const sym_2 = head(ent);
    const val = xaeRestoreVal(tail(ent), genv);
    return xaeRestoreLenv(tail(entries), genv, cons(cons(sym_2, val), acc));
  }
}

/** Materializes a serialized pure value, builtin, future, or closure snapshot inside a child actor's genv. */
export function xaeRestoreVal(sval: readonly unknown[], genv: readonly unknown[]): unknown {
  const tag = al_at(sval, 0n);
  if (al_eq(tag, sym("sv"))) {
    return al_at(sval, 1n);
  } else if (al_eq(tag, sym("sfut"))) {
    return xaeMakeFuture(xaeRestoreVal(al_at(sval, 1n), genv));
  } else if (al_eq(tag, sym("sb"))) {
    return xaeGenvBindings(genv).get(al_at(sval, 1n));
  } else {
    const rlenv = xaeRestoreLenv(al_at(sval, 3n), genv, null);
    const reqs = al_vec_get_or(sval, 5n, null);
    const ens = al_vec_get_or(sval, 6n, null);
    return xaeMakeCloT(al_at(sval, 1n), al_at(sval, 2n), rlenv, genv, al_at(sval, 4n), reqs, ens, null, al_vec_get_or(sval, 7n, null), al_vec_get_or(sval, 8n, null));
  }
}

/** Populates a newly spawned child actor's global environment from the parent's binding snapshot. */
export function xaeRestoreGenvLoop(snapMap: XaeSymMap, ks: XaeSymList, genv: readonly unknown[]): readonly unknown[] {
  if ((ks === null)) {
    return genv;
  } else {
    const sym_2 = head(ks);
    const val = xaeRestoreVal(snapMap.get(sym_2), genv);
    const ng = xaeEnvDefineGlobal(sym_2, val, genv);
    return xaeRestoreGenvLoop(snapMap, tail(ks), ng);
  }
}

/** Top-level zero-capture entry point invoked by native OS-thread (spawn ...) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeActorEntry(fnSnap: unknown, args: unknown, genvSnap: unknown, spawnerPid: unknown): unknown {
  const cg0 = xaeMakeEnvEx(true);
  const cg1 = xaeGenvWithNode(cg0, al_at(genvSnap, 1n));
  const cg2 = xaeGenvWithPeers(cg1, al_at(genvSnap, 2n));
  const cg3 = xaeGenvWithStructs(cg2, al_at(genvSnap, 3n));
  const cg4 = xaeGenvWithCtr(cg3, al_at(genvSnap, 4n));
  const smap = al_at(genvSnap, 0n);
  const cgenv = xaeRestoreGenvLoop(smap, mapKeys(smap), cg4);
  const fn = xaeRestoreVal(fnSnap, cgenv);
  const res = (() => {
    try {
      const [v, _ng] = xaeApplyTail(fn, args, cgenv);
      return cons(xaeOkSentinel, v);
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    null;
  } else {
    throw new Error("actor-crash");
  }
  return null;
}

/** Blocking mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox. */
/** @caps !actors */
export function xaeRecvRawBlocking(genv: unknown): unknown {
  return [recv(), genv];
}

/** Timed mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox. */
/** @caps !actors */
export function xaeRecvRawTimeout(ms: unknown, genv: unknown): unknown {
  return [recvTimeout(ms), genv];
}

/** Polls the actor mailbox until a monotonic nanosecond deadline (or indefinitely if negative) for recv-match. */
/** @caps (!io !actors) */
export function xaeRecvMboxUntil(deadline: unknown, genv: unknown): unknown {
  if ((deadline < 0n)) {
    return [cons(sym("ok"), recv()), genv];
  } else if ((deadline === 0n)) {
    return [recvTimeout(0n), genv];
  } else {
    const rem = (deadline - sysTimeNs());
    if ((rem <= 0n)) {
      return [null, genv];
    } else {
      const wms0 = al_div(rem, 1000000n);
      const wms = ((wms0 <= 0n) ? 1n : wms0);
      const hit = recvTimeout(wms);
      if ((hit === null)) {
        return xaeRecvMboxUntil(deadline, genv);
      } else {
        return [hit, genv];
      }
    }
  }
}

/** Serves (recv) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order. */
/** @caps !actors */
export function xaeRecvLoop(genv: unknown): unknown {
  return xaeRecvRawBlocking(genv);
}

/** Serves (recv-timeout) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order. */
/** @caps !actors */
export function xaeRecvTimeoutLoop(ms: unknown, genv: unknown): unknown {
  return xaeRecvRawTimeout(ms, genv);
}

/** Skip the actor-state lookup below both non-tail stack limits. */
export function xaeDepthLimitP(d: bigint, genv: readonly unknown[]): boolean {
  return ((d >= 2500n) ? ((d >= 12000n) ? true : al_at(genv, 4n)) : null);
}

/** Syncs unboxed depth `d` into genv slot 8 only when crossing from the fast `-d` evaluator into a cold helper. */
export function xaeSyncDepth(genv: readonly unknown[], d: bigint): readonly unknown[] {
  if ((d === xaeGenvDepth(genv))) {
    return genv;
  } else {
    return xaeGenvWithDepth(genv, d);
  }
}

/** Restores original genv slot 8 after a cold helper returns `(values v ng)` from a depth-synced call. */
export function xaeUnsyncDepth(genv: readonly unknown[], gSync: readonly unknown[], ng: readonly unknown[]): readonly unknown[] {
  if (al_eq(ng, gSync)) {
    return genv;
  } else {
    const d0 = xaeGenvDepth(genv);
    if ((d0 === xaeGenvDepth(ng))) {
      return ng;
    } else {
      return xaeGenvWithDepth(ng, d0);
    }
  }
}

/** Fast non-tail evaluation threading unboxed depth `d` without allocating a genv copy per subexpression. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalNtRawD(expr: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if (pairp(expr)) {
    if (al_truthy(xaeDepthLimitP(d, genv))) {
      return xaeRaise("Maximum recursion depth exceeded");
    } else {
      return xaeEvalRawD(expr, lenv, genv, al_wrap((d + 1n)));
    }
  } else {
    return xaeEvalRawD(expr, lenv, genv, d);
  }
}

/**
 * Non-tail evaluation: bounds native recursion depth (clean LispError instead of
 * SIGSEGV) and isolates pending typed-return checks of the enclosing tail chain.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalNtRaw(expr: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalNtRawD(expr, lenv, genv, xaeGenvDepth(genv));
}

/** Fast single-value non-tail evaluation threading unboxed depth `d` (bound variables never hold multi-value envelopes). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalNtD(expr: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if (symbolp(expr)) {
    return [xaeEnvLookup(expr, lenv, genv), genv];
  } else if (pairp(expr)) {
    if (al_truthy(xaeDepthLimitP(d, genv))) {
      return xaeRaise("Maximum recursion depth exceeded");
    } else {
      const [v, ng] = xaeEvalRawD(expr, lenv, genv, al_wrap((d + 1n)));
      return [xaeSingle(v), ng];
    }
  } else {
    return [expr, genv];
  }
}

/** Evaluates atoms directly and truncates any multi-value expression result to its first value. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalNt(expr: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalNtD(expr, lenv, genv, xaeGenvDepth(genv));
}

/** Non-tail closure application from a builtin (pmap, xa-try, ...). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeApplyNt(fn: unknown, args: unknown, genv: unknown): unknown {
  const d = xaeGenvDepth(genv);
  if (al_truthy(xaeDepthLimitP(d, genv))) {
    return xaeRaise("Maximum recursion depth exceeded");
  } else {
    const [v, ng] = xaeApplyTailD(fn, args, genv, al_wrap((d + 1n)));
    return [xaeSingle(v), ng];
  }
}

/**
 * Task boundary (pmap, pmap-vec, pfold, force, par-let): like the compiled runtime's task barrier a (return-val ...) inside a task body
 * cannot unwind into the caller's catch-return; it raises "return-val outside catch-return" (a plain error) instead. This is a flag in
 * the evaluator state (not a native catch-return record, so deep pmap recursion does not use up the catch-return table): set while a
 * task body runs, cleared inside a catch-return of that body, checked by return-val.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeApplyTask(fn: unknown, args: unknown, genv: unknown): unknown {
  const b0 = xaeGenvBarrier(genv);
  const [v, ng] = xaeApplyTail(fn, args, xaeGenvWithBarrier(genv, true));
  return [v, xaeGenvWithBarrier(ng, b0)];
}

/** Applies a parallel-task body in non-tail position under both the recursion-depth cap and task barrier. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeApplyTaskNt(fn: unknown, args: unknown, genv: unknown): unknown {
  const d = xaeGenvDepth(genv);
  if (al_truthy(xaeDepthLimitP(d, genv))) {
    return xaeRaise("Maximum recursion depth exceeded");
  } else {
    const [v, ng] = xaeApplyTask(fn, args, xaeGenvWithDepth(genv, al_wrap((d + 1n))));
    return [xaeSingle(v), xaeGenvWithDepth(ng, d)];
  }
}

/** Evaluates an implicit progn body sequentially with explicit unboxed depth `d`, preserving tail position on the last form. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSeqD(forms: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((forms === null)) {
    return [null, genv];
  } else if ((tail(forms) === null)) {
    return xaeEvalRawD(head(forms), lenv, genv, d);
  } else {
    const [_v, ng] = xaeEvalNtRawD(head(forms), lenv, genv, d);
    return xaeEvalSeqD(tail(forms), lenv, ng, d);
  }
}

/** Evaluates an implicit progn body sequentially, preserving tail position and multi-values for the last form. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSeq(forms: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalSeqD(forms, lenv, genv, xaeGenvDepth(genv));
}

/** Evaluates call arguments left-to-right in single-value non-tail context with unboxed depth `d`. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalArgsLoopD(exprs: unknown, lenv: unknown, genv: unknown, d: bigint, acc: unknown): unknown {
  if ((exprs === null)) {
    return [reverse(acc), genv];
  } else if (pairp(exprs)) {
    const [v, ng] = xaeEvalNtD(head(exprs), lenv, genv, d);
    return xaeEvalArgsLoopD(tail(exprs), lenv, ng, d, cons(v, acc));
  } else {
    return xaeRaise("Malformed argument list");
  }
}

/** Builds short (0..3) call argument lists directly with unboxed depth `d`, preserving left-to-right effects and errors. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalArgsD(exprs: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((exprs === null)) {
    return [null, genv];
  } else if (pairp(exprs)) {
    const [a, ng1] = xaeEvalNtD(head(exprs), lenv, genv, d);
    const r1 = tail(exprs);
    if ((r1 === null)) {
      return [[a], ng1];
    } else if (pairp(r1)) {
      const [b, ng2] = xaeEvalNtD(head(r1), lenv, ng1, d);
      const r2 = tail(r1);
      if ((r2 === null)) {
        return [[a, b], ng2];
      } else if (pairp(r2)) {
        const [c, ng3] = xaeEvalNtD(head(r2), lenv, ng2, d);
        const r3 = tail(r2);
        if ((r3 === null)) {
          return [[a, b, c], ng3];
        } else {
          return xaeEvalArgsLoopD(r3, lenv, ng3, d, [c, b, a]);
        }
      } else {
        return xaeRaise("Malformed argument list");
      }
    } else {
      return xaeRaise("Malformed argument list");
    }
  } else {
    return xaeRaise("Malformed argument list");
  }
}

/** Builds short call argument lists directly while preserving left-to-right effects and errors. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalArgs(exprs: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalArgsD(exprs, lenv, genv, xaeGenvDepth(genv));
}

/** Parses a let/let* binding LHS (bare symbol or typed pair), validating any ! uniqueness annotation. */
export function xaeExtractBindLhs(lhs: unknown): unknown {
  if (symbolp(lhs)) {
    return lhs;
  } else if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
    const _chk = xaeValidateTypeExprBangs(head(tail(lhs)));
    return head(lhs);
  } else {
    return null;
  }
}

/**
 * Bind parallel let initializers against the original lexical scope, while building
 * the body scope directly in reverse binding order. Duplicate names are case-insensitive.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalLetBndsD(bnds: unknown, lenv: unknown, genv: unknown, d: bigint, bodyEnv: XaeLenv, seen: unknown, who: unknown): unknown {
  if ((bnds === null)) {
    return [bodyEnv, genv];
  } else if (pairp(bnds)) {
    const b = head(bnds);
    const vsym = ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null)) ? xaeExtractBindLhs(head(b)) : null);
    if ((!(vsym === null))) {
      const key = stringDowncase(String(vsym));
      if ((al_truthy(seen) && seen.has(key))) {
        return xaeRaise(("Duplicate binding " + String(vsym) + " in " + who));
      } else {
        const [v, ng] = xaeEvalNtD(head(tail(b)), lenv, genv, d);
        const rest = tail(bnds);
        const nextEnv = cons(cons(vsym, v), bodyEnv);
        if ((rest === null)) {
          return [nextEnv, ng];
        } else {
          return xaeEvalLetBndsD(rest, lenv, ng, d, nextEnv, mapPut((al_truthy(seen) ? seen : new Map()), key, true), who);
        }
      }
    } else {
      return xaeRaise(("Invalid " + who + " binding: " + xaeFormatSexp(b)));
    }
  } else {
    return xaeRaise(("Malformed " + who + " bindings list"));
  }
}

/** Evaluates sequential let* bindings left-to-right, extending the lexical environment after each initializer. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalLetstarBndsD(bnds: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((bnds === null)) {
    return [lenv, genv];
  } else if (pairp(bnds)) {
    const b = head(bnds);
    const vsym = ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null)) ? xaeExtractBindLhs(head(b)) : null);
    if ((!(vsym === null))) {
      const [v, ng] = xaeEvalNtD(head(tail(b)), lenv, genv, d);
      return xaeEvalLetstarBndsD(tail(bnds), cons(cons(vsym, v), lenv), ng, d);
    } else {
      return xaeRaise(("Invalid let* binding: " + xaeFormatSexp(b)));
    }
  } else {
    return xaeRaise("Malformed let* bindings list");
  }
}

/** Binds mv-let/bind target variables to positional multi-values, padding missing values with nil. */
export function xaeBindMvVars(vars: XaeSymList, mvals: readonly unknown[], lenv: XaeLenv): XaeLenv {
  if ((vars === null)) {
    return lenv;
  } else {
    const v = al_list_head_or(mvals, null);
    const rm = (pairp(mvals) ? tail(mvals) : null);
    return xaeBindMvVars(tail(vars), rm, cons(cons(head(vars), v), lenv));
  }
}

/** Checks whether a case key equals any datum in a clause's datum list. */
export function xaeCaseMatchList(key: unknown, datums: unknown): unknown {
  if ((datums === null)) {
    return null;
  } else if (pairp(datums)) {
    if (al_equal(key, head(datums))) {
      return true;
    } else {
      return xaeCaseMatchList(key, tail(datums));
    }
  } else {
    return xaeRaise("Malformed case datum list");
  }
}

/** Validates that a case clause datum list is a proper list before matching. */
export function xaeCaseCheckDatums(ds: unknown): unknown {
  if (al_truthy(xaeCaseProperP(ds))) {
    return ds;
  } else {
    return xaeRaise("Malformed case datum list");
  }
}

/** Proper-list predicate specialized for validating case clause datum lists. */
export function xaeCaseProperP(ds: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if (pairp(ds)) {
    return xaeCaseProperP(tail(ds));
  } else {
    return null;
  }
}

/** Detects disallowed f64 literals in a case clause head or datum list for AOT compiler parity. */
export function xaeCaseFloatKeyP(chd: unknown): unknown {
  if (f64p(chd)) {
    return true;
  } else if (pairp(chd)) {
    if (f64p(head(chd))) {
      return true;
    } else {
      return xaeCaseFloatKeyP(tail(chd));
    }
  } else {
    return null;
  }
}

/** Recognizes unshadowed t, else, or otherwise cond tests so shadowed variables still evaluate normally. */
export function xaeCondDefaultP(tst: unknown, lenv: unknown, genv: unknown): unknown {
  if (al_eq(tst, true)) {
    return al_bool((xaeLenvFind(true, lenv) === null));
  } else if ((al_eq(tst, sym("else")) || al_eq(tst, sym("otherwise")))) {
    return (al_bool((xaeLenvFind(tst, lenv) === null)) && al_bool((!xaeGenvBindings(genv).has(tst))));
  } else {
    return null;
  }
}

/** Preserve the task barrier for par-let and use the same parallel lexical binding rules as let. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalParLetBndsD(bnds: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  const b0 = xaeGenvBarrier(genv);
  const [bodyEnv, ng] = xaeEvalLetBndsD(bnds, lenv, xaeGenvWithBarrier(genv, true), d, lenv, null, "par-let");
  return [bodyEnv, xaeGenvWithBarrier(ng, b0)];
}

/** Evaluates a catch-return block, clearing the task barrier inside and restoring depth/type-check/barrier/arena state on exit. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalCatch(body: unknown, lenv: unknown, genv: unknown): unknown {
  const d0 = xaeGenvDepth(genv);
  const c0 = xaeGenvChk(genv);
  const b0 = xaeGenvBarrier(genv);
  const a0 = xaeGenvArenaDepth(genv);
  const caught = (() => {
    try {
      const [v, ng] = xaeEvalNtRaw(cons(sym("progn"), body), lenv, xaeGenvWithBarrier(genv, null));
      return [xaeOkSentinel, v, ng];
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((vecp(caught) &&
    (al_len(caught) === 3n) &&
    (al_eq(al_at(caught, 0n), xaeOkSentinel) || al_eq(al_at(caught, 0n), xaeRetSentinel)))) {
    return [al_at(caught, 1n), xaeGenvWithArenaDepth(xaeGenvWithBarrier(xaeGenvWithChk(xaeGenvWithDepth(al_at(caught, 2n), d0), c0), b0), a0)];
  } else {
    throw caught;
  }
}

/** Evaluates a with-arena body non-tail with explicit depth `d`, enforcing the 64-level nesting limit and restoring depth on exit. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalWithArenaD(args: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  const ad = xaeGenvArenaDepth(genv);
  if ((ad >= 64n)) {
    return xaeRaiseNonl("with-arena nesting depth exceeded");
  } else {
    const deeper = xaeGenvWithArenaDepth(genv, al_wrap((ad + 1n)));
    const [v, ng] = xaeEvalSeqD(args, lenv, deeper, d);
    return [v, (al_eq(ng, deeper) ? genv : xaeGenvWithArenaDepth(ng, ad))];
  }
}

/** Evaluates a with-arena body non-tail while enforcing the 64-level nesting limit and restoring depth on exit. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalWithArena(args: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalWithArenaD(args, lenv, genv, xaeGenvDepth(genv));
}

/** Binds positional call arguments to parameter names while enforcing exact arity. */
export function xaeBindParamsLoop(params: XaeSymList, args: readonly unknown[], lenv: XaeLenv, fnName: unknown, nDone: bigint): XaeLenv {
  if ((params === null)) {
    if ((args === null)) {
      return lenv;
    } else {
      return xaeRaiseArity(fnName, nDone, al_wrap((nDone + xaeProperListLenLoop(args, 0n))));
    }
  } else if ((args === null)) {
    return xaeRaiseArity(fnName, al_wrap((nDone + xaeProperListLenLoop(params, 0n))), nDone);
  } else {
    return xaeBindParamsLoop(tail(params), tail(args), cons(cons(head(params), head(args)), lenv), fnName, al_wrap((nDone + 1n)));
  }
}

/** Entry helper binding a closure's formal parameters to its evaluated call arguments. */
export function xaeBindParams(params: XaeSymList, args: readonly unknown[], lenv: XaeLenv, fnName: unknown): XaeLenv {
  return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
}

/** Identifies variadic builtins (+, *, list, vec, append, string-append, cat) exempt from the 1030-arg apply cap. */
export function xaeLargeApplyBuiltinP(fn: unknown): boolean {
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return null;
  } else {
    const desc = fn();
    if (al_eq(al_at(desc, 0n), sym("xae-builtin"))) {
      const bn = al_at(desc, 1n);
      return (
        al_eq(bn, sym("+")) ||
        (
          al_eq(bn, sym("*")) ||
          (
            al_eq(bn, sym("list")) ||
            (
              al_eq(bn, sym("vec")) ||
              (al_eq(bn, sym("append")) || (al_eq(bn, sym("string-append")) || al_eq(bn, sym("cat"))))
            )
          )
        )
      );
    } else {
      return null;
    }
  }
}

/** Extracts the display name of an apply target for argument-limit mismatch diagnostics. */
export function xaeCalleeApplyName(fn: XaeCallable): string {
  const desc = fn();
  if (al_eq(al_at(desc, 0n), sym("xae-clo"))) {
    return xaeArityDisplayName(al_at(desc, 5n));
  } else {
    return "function";
  }
}

/** Raises the compiled-runtime-parity error when apply exceeds 1030 arguments on a non-exempt callable. */
export function xaeRaiseApplyLimit(fn: unknown): unknown {
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return xaeRaise("Not callable");
  } else {
    return xaeRaise(("Arity mismatch: apply of " + xaeCalleeApplyName(fn) + " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"));
  }
}

/** Validates the final apply list argument is proper, checking the 1030-arg cap lazily only if length reaches 1031. */
export function xaeWalkApplyTail(cur: unknown, cnt: bigint, fn: unknown): unknown {
  if ((cur === null)) {
    return cnt;
  } else if (pairp(cur)) {
    const ncnt = al_wrap((cnt + 1n));
    if ((ncnt === 1031n)) {
      if (al_truthy(xaeLargeApplyBuiltinP(fn))) {
        return xaeWalkApplyTailUnbounded(tail(cur), ncnt);
      } else {
        return xaeRaiseApplyLimit(fn);
      }
    } else {
      return xaeWalkApplyTail(tail(cur), ncnt, fn);
    }
  } else {
    return xaeRaise(("apply expects a proper list as its last argument, got " + xaeTypeName(cur)));
  }
}

/** Validates properness of an apply tail list beyond 1030 args for exempt variadic builtins. */
export function xaeWalkApplyTailUnbounded(cur: unknown, cnt: bigint): unknown {
  if ((cur === null)) {
    return cnt;
  } else if (pairp(cur)) {
    return xaeWalkApplyTailUnbounded(tail(cur), al_wrap((cnt + 1n)));
  } else {
    return xaeRaise(("apply expects a proper list as its last argument, got " + xaeTypeName(cur)));
  }
}

/** Flattens apply's prefix arguments with its validated final list, fast-pathing 0 and 1 prefix args. */
export function xaeFlattenApplyArgs(fn: unknown, xs: unknown, acc: unknown, npfx: bigint): unknown {
  if ((tail(xs) === null)) {
    const lastL = head(xs);
    const _chk0 = (((npfx > 1030n) && (!al_truthy(xaeLargeApplyBuiltinP(fn)))) ? xaeRaiseApplyLimit(fn) : null);
    const _tot = ((npfx > 1030n) ? xaeWalkApplyTailUnbounded(lastL, npfx) : xaeWalkApplyTail(lastL, npfx, fn));
    if ((acc === null)) {
      return lastL;
    } else if ((tail(acc) === null)) {
      return cons(head(acc), lastL);
    } else {
      return xaeRevAppend(acc, lastL);
    }
  } else {
    return xaeFlattenApplyArgs(fn, tail(xs), cons(head(xs), acc), al_wrap((npfx + 1n)));
  }
}

/** Evaluates requires or ensures contract predicates under --check-contracts, raising on any falsy clause. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeCheckContractList(exprs: unknown, lenv: unknown, genv: unknown, kind: unknown, cname: unknown): unknown {
  if ((exprs === null)) {
    return [true, genv];
  } else {
    const e = head(exprs);
    const [v, ng] = xaeEvalNt(e, lenv, genv);
    if (al_truthy(v)) {
      return xaeCheckContractList(tail(exprs), lenv, ng, kind, cname);
    } else {
      return xaeRaise(("Contract violation (" + kind + ") in " + cname + ": " + xaeFormatSexp(e)));
    }
  }
}

/** Evaluates decreases termination measures under --check-contracts, requiring non-negative integer values. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeCheckDecreasesList(exprs: unknown, lenv: unknown, genv: unknown, cname: unknown): unknown {
  if ((exprs === null)) {
    return [true, genv];
  } else {
    const e = head(exprs);
    const [v, ng] = xaeEvalNt(e, lenv, genv);
    if ((numberp(v) && (v >= 0n))) {
      return xaeCheckDecreasesList(tail(exprs), lenv, ng, cname);
    } else {
      return xaeRaise(("Contract violation (decreases) in " + cname + ": " + xaeFormatSexp(e)));
    }
  }
}

/** Fast-path parameter binder for 0, 1, 2, and 3 positional args before falling back to xae-bind-params-loop. */
export function xaeBindParamsFast(params: XaeSymList, args: readonly unknown[], lenv: XaeLenv, fnName: unknown): XaeLenv {
  if ((params === null)) {
    if ((args === null)) {
      return lenv;
    } else {
      return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
    }
  } else if ((args === null)) {
    return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
  } else if ((tail(params) === null)) {
    if ((tail(args) === null)) {
      return cons(cons(head(params), head(args)), lenv);
    } else {
      return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
    }
  } else if ((tail(args) === null)) {
    return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
  } else if ((tail(tail(params)) === null)) {
    if ((tail(tail(args)) === null)) {
      return cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv));
    } else {
      return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
    }
  } else if ((tail(tail(args)) === null)) {
    return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
  } else if ((tail(tail(tail(params))) === null)) {
    if ((tail(tail(tail(args))) === null)) {
      return cons(
        cons(head(tail(tail(params))), head(tail(tail(args)))),
        cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv))
      );
    } else {
      return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
    }
  } else {
    return xaeBindParamsLoop(params, args, lenv, fnName, 0n);
  }
}

/** Dispatches the hottest pure builtins directly without syncing depth into genv, falling back to xae-dispatch-builtin. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeDispatchBuiltinD(bname: string, argVals: unknown, genv: unknown, d: bigint): unknown {
  switch (bname) {
    case sym("="):
    {
      return [xaeBNumEq(argVals, genv), genv];
    }
    case sym("-"):
    {
      return [xaeBSub(argVals, genv), genv];
    }
    case sym("+"):
    {
      return [xaeBAdd(argVals, genv), genv];
    }
    case sym("*"):
    {
      return [xaeBMul(argVals, genv), genv];
    }
    case sym("cons"):
    {
      return [xaeBCons(argVals, genv), genv];
    }
    case sym("car"):
    {
      return [xaeBCar(argVals, genv), genv];
    }
    case sym("cdr"):
    {
      return [xaeBCdr(argVals, genv), genv];
    }
    case sym("list"):
    {
      return [xaeBList(argVals, genv), genv];
    }
    case sym("null"):
    {
      return [xaeBNull(argVals, genv), genv];
    }
    case sym("not"):
    {
      return [xaeBNot(argVals, genv), genv];
    }
    case sym("eq"):
    {
      return [xaeBEq(argVals, genv), genv];
    }
    case sym("<"):
    {
      return [xaeBLt(argVals, genv), genv];
    }
    case sym(">"):
    {
      return [xaeBGt(argVals, genv), genv];
    }
    case sym("<="):
    {
      return [xaeBLe(argVals, genv), genv];
    }
    case sym(">="):
    {
      return [xaeBGe(argVals, genv), genv];
    }
    case sym("fx+"):
    {
      return [xaeBFxAdd(argVals, genv), genv];
    }
    case sym("fx-"):
    {
      return [xaeBFxSub(argVals, genv), genv];
    }
    case sym("fx*"):
    {
      return [xaeBFxMul(argVals, genv), genv];
    }
    case sym("fx="):
    {
      return [xaeBFxEq(argVals, genv), genv];
    }
    case sym("fx<"):
    {
      return [xaeBFxLt(argVals, genv), genv];
    }
    case sym("fx>"):
    {
      return [xaeBFxGt(argVals, genv), genv];
    }
    case sym("fx<="):
    {
      return [xaeBFxLe(argVals, genv), genv];
    }
    case sym("fx>="):
    {
      return [xaeBFxGe(argVals, genv), genv];
    }
    case sym("pairp"):
    {
      return [xaeBPairp(argVals, genv), genv];
    }
    case sym("equal"):
    {
      return [xaeBEqual(argVals, genv), genv];
    }
    case sym("cadr"):
    {
      return [xaeBCadr(argVals, genv), genv];
    }
    case sym("cddr"):
    {
      return [xaeBCddr(argVals, genv), genv];
    }
    case sym("mod"):
    {
      return [xaeBMod(argVals, genv), genv];
    }
    case sym("get"):
    case sym("map-get"):
    {
      return [xaeBMapGet(argVals, genv), genv];
    }
    case sym("put"):
    {
      return [xaeBPut(argVals, genv), genv];
    }
    case sym("map-put"):
    {
      return [xaeBMapPut(argVals, genv), genv];
    }
    case sym("numberp"):
    {
      return [xaeBNumberp(argVals, genv), genv];
    }
    case sym("symbolp"):
    {
      return [xaeBSymbolp(argVals, genv), genv];
    }
    default:
    {
      const gSync = xaeSyncDepth(genv, d);
      const [v, ng] = xaeDispatchBuiltin(bname, argVals, gSync);
      return [v, xaeUnsyncDepth(genv, gSync, ng)];
    }
  }
}

/** Tail-applies builtins or interpreted closures with explicit unboxed depth `d` and single descriptor lookup. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeApplyTailD(fn: unknown, argVals: unknown, genv: unknown, d: bigint): unknown {
  if ((!al_truthy(functionp(fn)))) {
    return xaeRaise("Not callable");
  } else {
    const desc = fn();
    const kind = al_at(desc, 0n);
    if (al_eq(kind, sym("xae-clo"))) {
      const params = al_at(desc, 1n);
      const body = al_at(desc, 2n);
      const clenv = al_at(desc, 3n);
      const cgenv = al_at(desc, 4n);
      const cname = al_at(desc, 5n);
      const flags = al_at(desc, 11n);
      const sameEnv = al_eq(xaeGenvId(cgenv), xaeGenvId(genv));
      if (((flags === 0n) && al_truthy(sameEnv))) {
        return xaeEvalSeqD(body, xaeBindParamsFast(params, argVals, clenv, cname), genv, d);
      } else {
        const reqs = al_at(desc, 6n);
        const ens = al_at(desc, 7n);
        const decs = al_at(desc, 8n);
        const ptypes = al_at(desc, 9n);
        const rt = al_at(desc, 10n);
        const useGenv = (
          al_truthy(sameEnv)
            ? genv
            : xaeGenvWithArenaDepth(xaeGenvWithNestTry(xaeGenvWithTryDepth(xaeGenvWithBarrier(xaeGenvWithDepth(cgenv, d), xaeGenvBarrier(genv)), xaeGenvTryDepth(genv)), xaeGenvNestTry(genv)), xaeGenvArenaDepth(genv))
        );
        const chkCtr = xaeGenvCtr(useGenv);
        const hasRt = al_bool((!((flags & 4n) === 0n)));
        const callLenv = xaeBindParamsFast(params, argVals, clenv, cname);
        if ((!((flags & 2n) === 0n))) {
          xaeCheckPtypes(ptypes, argVals, xaeGenvStructs(useGenv), cname);
        }
        if ((((chkCtr === null) || ((flags & 1n) === 0n)) && al_truthy(sameEnv))) {
          if (al_truthy(hasRt)) {
            return xaeEvalSeqRtD(body, callLenv, useGenv, rt, cname, d);
          } else {
            return xaeEvalSeqD(body, callLenv, useGenv, d);
          }
        } else {
          const gSync = xaeSyncDepth(useGenv, d);
          const [_rq, ng1] = (
  ((reqs === null) || (chkCtr === null))
    ? [true, gSync]
    : xaeCheckContractList(reqs, callLenv, gSync, "requires", cname)
);
          const [_dc, ng2] = (
  ((decs === null) || (chkCtr === null))
    ? [true, ng1]
    : xaeCheckDecreasesList(decs, callLenv, ng1, cname)
);
          if (((ens === null) || (chkCtr === null))) {
            if (al_truthy(sameEnv)) {
              const ng2u = xaeUnsyncDepth(genv, gSync, ng2);
              if (al_truthy(hasRt)) {
                return xaeEvalSeqRtD(body, callLenv, ng2u, rt, cname, d);
              } else {
                return xaeEvalSeqD(body, callLenv, ng2u, d);
              }
            } else {
              const [res, _ng3] = (
  al_truthy(hasRt)
    ? xaeEvalSeqRtD(body, callLenv, ng2, rt, cname, d)
    : xaeEvalSeqD(body, callLenv, ng2, d)
);
              return [res, genv];
            }
          } else {
            const [res, ng3] = (
  al_truthy(hasRt)
    ? xaeEvalSeqRtD(body, callLenv, ng2, rt, cname, d)
    : xaeEvalSeqD(body, callLenv, ng2, d)
);
            const sres = xaeSingle(res);
            const ensLenv = cons(cons(sym("result"), sres), callLenv);
            const [_en, ng4] = xaeCheckContractList(ens, ensLenv, ng3, "ensures", cname);
            return [res, (al_truthy(sameEnv) ? xaeUnsyncDepth(genv, gSync, ng4) : genv)];
          }
        }
      }
    } else if (al_eq(kind, sym("xae-builtin"))) {
      const bname = al_at(desc, 1n);
      if (al_eq(bname, sym("funcall"))) {
        if ((argVals === null)) {
          return xaeRaiseArityMin("funcall", 1n, 0n);
        } else {
          return xaeApplyTailD(head(argVals), tail(argVals), genv, d);
        }
      } else if (al_eq(bname, sym("apply"))) {
        if (((argVals === null) || (tail(argVals) === null))) {
          return xaeRaiseArityMin("apply", 2n, xaeProperListLenLoop(argVals, 0n));
        } else {
          return xaeApplyTailD(head(argVals), xaeFlattenApplyArgs(head(argVals), tail(argVals), null, 0n), genv, d);
        }
      } else {
        return xaeDispatchBuiltinD(bname, argVals, genv, d);
      }
    } else {
      return xaeRaise("Not callable");
    }
  }
}

/** Tail-applies builtins or interpreted closures, enforcing arity, runtime type guards, contracts, and typed TCO. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeApplyTail(fn: unknown, argVals: unknown, genv: unknown): unknown {
  return xaeApplyTailD(fn, argVals, genv, xaeGenvDepth(genv));
}

/** Matches a fixed-length (list ...) pattern element-by-element against a runtime list value. */
export function xaeMatchListElems(pats: unknown, val: unknown, lenv: unknown, genv: unknown): unknown {
  if ((pats === null)) {
    if ((val === null)) {
      return cons(true, lenv);
    } else {
      return null;
    }
  } else if ((!pairp(val))) {
    return null;
  } else {
    const r1 = xaeMatchPat(head(pats), head(val), lenv, genv);
    if ((r1 === null)) {
      return null;
    } else {
      return xaeMatchListElems(tail(pats), tail(val), tail(r1), genv);
    }
  }
}

/** Matches positional sub-patterns against vector or struct/ADT payload slots starting at a given index. */
export function xaeMatchVecElems(pats: unknown, val: unknown, idx: unknown, n: unknown, lenv: unknown, genv: unknown): unknown {
  if ((idx >= n)) {
    return cons(true, lenv);
  } else {
    const r1 = xaeMatchPat(head(pats), al_at(val, idx), lenv, genv);
    if ((r1 === null)) {
      return null;
    } else {
      return xaeMatchVecElems(tail(pats), val, al_wrap((idx + 1n)), n, tail(r1), genv);
    }
  }
}

/** Evaluates an (or ...) pattern left-to-right, returning bindings from the first matching alternative. */
export function xaeMatchOrPats(pats: unknown, val: unknown, lenv: unknown, genv: unknown): unknown {
  if ((pats === null)) {
    return null;
  } else {
    const r1 = xaeMatchPat(head(pats), val, lenv, genv);
    if (al_truthy(r1)) {
      return r1;
    } else {
      return xaeMatchOrPats(tail(pats), val, lenv, genv);
    }
  }
}

/** Looks up a struct or ADT variant descriptor in the registry with case-insensitive symbol fallback. */
export function xaeStructLookup(s: unknown, smap: XaeSymMap): unknown {
  return al_or(
    smap.get(s),
    () => (symbolp(s) ? smap.get(stringToSymbol(stringDowncase(String(s)))) : null)
  );
}

/** Tests whether a symbol names a registered ADT variant (identified by an integer variant tag). */
export function xaeIsAdtVariantSymP(s: unknown, smap: XaeSymMap): boolean {
  if ((!symbolp(s))) {
    return null;
  } else {
    const st = xaeStructLookup(s, smap);
    return (al_bool((!(st === null))) && numberp(head(st)));
  }
}

/** Determines whether a match form targets an ADT so exhaustiveness, wildcard, and t/else rules match AOT. */
export function xaeIsAdtMatchP(cls: unknown, smap: XaeSymMap): boolean {
  if (((cls === null) || (!pairp(cls)))) {
    return null;
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeIsAdtMatchP(tail(cls), smap);
    } else {
      const pat = head(cl);
      if ((pairp(pat) && symbolp(head(pat)))) {
        if (al_truthy(xaeIsAdtVariantSymP(head(pat), smap))) {
          return true;
        } else {
          return xaeIsAdtMatchP(tail(cls), smap);
        }
      } else if (symbolp(pat)) {
        const sn = stringDowncase(String(pat));
        if ((al_equal(sn, "_") || al_equal(sn, "else") || al_equal(sn, "t") || al_equal(sn, "nil"))) {
          return xaeIsAdtMatchP(tail(cls), smap);
        } else if (al_truthy(xaeIsAdtVariantSymP(pat, smap))) {
          return true;
        } else {
          return xaeIsAdtMatchP(tail(cls), smap);
        }
      } else {
        return xaeIsAdtMatchP(tail(cls), smap);
      }
    }
  }
}

/**
 * Normalizes a bare top-level else clause head to the non-binding wildcard _ in every match and recv-match
 * (top-level t only in ADT matches), like the compiler; an else nested in a pattern is an ordinary variable.
 */
export function xaeNormTopPat(pat: unknown, isAdt: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
    return sym("_");
  } else if ((al_truthy(isAdt) && al_eq(pat, true))) {
    return sym("_");
  } else {
    return pat;
  }
}

/** Matches a single pattern (literal, variable, wildcard, list, cons, vec, or, struct, ADT variant) against a value. */
export function xaeMatchPat(pat: unknown, val: unknown, lenv: unknown, genv: unknown): unknown {
  if ((pat === null)) {
    if ((val === null)) {
      return cons(true, lenv);
    } else {
      return null;
    }
  } else if (al_eq(pat, true)) {
    if (al_eq(val, true)) {
      return cons(true, lenv);
    } else {
      return null;
    }
  } else if ((numberp(pat) || stringp(pat))) {
    if (al_equal(val, pat)) {
      return cons(true, lenv);
    } else {
      return null;
    }
  } else if (symbolp(pat)) {
    if (al_eq(pat, sym("_"))) {
      return cons(true, lenv);
    } else if (al_eq(pat, null)) {
      if ((val === null)) {
        return cons(true, lenv);
      } else {
        return null;
      }
    } else if (al_eq(pat, true)) {
      if (al_eq(val, true)) {
        return cons(true, lenv);
      } else {
        return null;
      }
    } else {
      const st = xaeStructLookup(pat, xaeGenvStructs(genv));
      if (((!(st === null)) && numberp(head(st)))) {
        const vtag = head(st);
        const nf = tail(st);
        if ((!(nf === 0n))) {
          return xaeRaise(("match: wrong arity for variant " + String(pat)));
        } else if ((vecp(val) && (al_len(val) === 1n) && numberp(al_at(val, 0n)) && (al_at(val, 0n) === vtag))) {
          return cons(true, lenv);
        } else {
          return null;
        }
      } else {
        return cons(true, cons(cons(pat, val), lenv));
      }
    }
  } else if ((!pairp(pat))) {
    if (al_equal(val, pat)) {
      return cons(true, lenv);
    } else {
      return null;
    }
  } else {
    const hd = head(pat);
    const pargs = tail(pat);
    if ((!symbolp(hd))) {
      return xaeRaise("match: invalid pattern");
    } else if (al_eq(hd, sym("quote"))) {
      if ((pairp(pargs) && al_equal(val, head(pargs)))) {
        return cons(true, lenv);
      } else {
        return null;
      }
    } else if (al_eq(hd, sym("__xa_vec_lit"))) {
      if (al_equal(val, vec(...pargs))) {
        return cons(true, lenv);
      } else {
        return null;
      }
    } else if (al_eq(hd, sym("list"))) {
      return xaeMatchListElems(pargs, val, lenv, genv);
    } else if (al_eq(hd, sym("cons"))) {
      if ((!(pairp(pargs) && pairp(tail(pargs)) && (tail(tail(pargs)) === null)))) {
        return xaeRaise("match: cons pattern expects 2 args");
      } else if ((!pairp(val))) {
        return null;
      } else {
        const r1 = xaeMatchPat(head(pargs), head(val), lenv, genv);
        if ((r1 === null)) {
          return null;
        } else {
          return xaeMatchPat(head(tail(pargs)), tail(val), tail(r1), genv);
        }
      }
    } else if (al_eq(hd, sym("vec"))) {
      const k = xaeProperListLenLoop(pargs, 0n);
      if ((vecp(val) && (al_len(val) === k))) {
        return xaeMatchVecElems(pargs, val, 0n, k, lenv, genv);
      } else {
        return null;
      }
    } else if (al_eq(hd, sym("or"))) {
      return xaeMatchOrPats(pargs, val, lenv, genv);
    } else {
      const st = xaeStructLookup(hd, xaeGenvStructs(genv));
      if ((st === null)) {
        return xaeRaise(("match: unknown pattern head: " + String(hd)));
      } else {
        const tag = head(st);
        const nf = tail(st);
        const np = xaeProperListLenLoop(pargs, 0n);
        if ((!(np === nf))) {
          return xaeRaise(("match: wrong arity for struct " + String(hd)));
        } else if ((vecp(val) && (al_len(val) === al_wrap((nf + 1n))) && al_equal(al_at(val, 0n), tag))) {
          return xaeMatchVecElems(pargs, val, 1n, al_wrap((nf + 1n)), lenv, genv);
        } else {
          return null;
        }
      }
    }
  }
}

/** Checks a sequence of sub-patterns for duplicate bound variable names. */
export function xaePatCheckDupsList(pats: unknown, genv: unknown, seen: unknown): unknown {
  if ((pats === null)) {
    return seen;
  } else if ((!pairp(pats))) {
    return xaeRaise("match: invalid pattern list");
  } else {
    return xaePatCheckDupsList(tail(pats), genv, xaePatCheckDups(head(pats), genv, seen));
  }
}

/** Checks duplicate variables within each (or ...) alternative against the shared outer seen set. */
export function xaePatCheckDupsOr(pats: unknown, genv: unknown, baseSeen: unknown, mergedSeen: unknown): unknown {
  if ((pats === null)) {
    return mergedSeen;
  } else if ((!pairp(pats))) {
    return xaeRaise("match: invalid or pattern");
  } else {
    const bseen = xaePatCheckDups(head(pats), genv, baseSeen);
    return xaePatCheckDupsOr(tail(pats), genv, baseSeen, mapMerge(mergedSeen, bseen));
  }
}

/** Rejects duplicate pattern variable bindings within a match arm for compiler parity. */
export function xaePatCheckDups(pat: unknown, genv: unknown, seen: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return seen;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) || al_eq(pat, null) || al_eq(pat, true))) {
      return seen;
    } else {
      const st = xaeStructLookup(pat, xaeGenvStructs(genv));
      if (((!(st === null)) && numberp(head(st)))) {
        return seen;
      } else if (seen.has(pat)) {
        return xaeRaise(("Match error: duplicate pattern variable " + String(pat)));
      } else {
        return mapPut(seen, pat, true);
      }
    }
  } else if ((!pairp(pat))) {
    return seen;
  } else {
    const hd = head(pat);
    const pargs = tail(pat);
    if ((!symbolp(hd))) {
      return xaeRaise("match: invalid pattern");
    } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
      if (al_truthy(xaeProperListP(pargs))) {
        return seen;
      } else {
        return xaeRaise("match: invalid pattern list");
      }
    } else if (al_eq(hd, sym("or"))) {
      return xaePatCheckDupsOr(pargs, genv, seen, seen);
    } else {
      return xaePatCheckDupsList(pargs, genv, seen);
    }
  }
}

/**
 * Collects the variables one or-pattern alternative binds (a nested or-pattern contributes its first
 * alternative), mirroring the compiler's binder-consistency rule.
 */
export function xaePatOrVars(pat: unknown, genv: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) || al_eq(pat, null) || al_eq(pat, true))) {
      return acc;
    } else {
      const st = xaeStructLookup(pat, xaeGenvStructs(genv));
      if (((!(st === null)) && numberp(head(st)))) {
        return acc;
      } else {
        return mapPut(acc, pat, true);
      }
    }
  } else if (((!pairp(pat)) || (!symbolp(head(pat))))) {
    return acc;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return acc;
  } else if (al_eq(head(pat), sym("or"))) {
    if (pairp(tail(pat))) {
      return xaePatOrVars(head(tail(pat)), genv, acc);
    } else {
      return acc;
    }
  } else {
    return xaePatOrVarsList(tail(pat), genv, acc);
  }
}

/** Folds xae-pat-or-vars over the sub-patterns of a compound pattern. */
export function xaePatOrVarsList(pats: unknown, genv: unknown, acc: unknown): unknown {
  if (pairp(pats)) {
    return xaePatOrVarsList(tail(pats), genv, xaePatOrVars(head(pats), genv, acc));
  } else {
    return acc;
  }
}

/** Tests whether every key of a variable list is present in a variable map. */
export function xaeVarKeysInP(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (m.has(head(ks))) {
    return xaeVarKeysInP(tail(ks), m);
  } else {
    return null;
  }
}

/** Rejects an or-pattern alternative whose bound variables differ from the first alternative's. */
export function xaePatCheckOrAlts(alts: unknown, genv: unknown, ref: unknown): unknown {
  if ((alts === null)) {
    return true;
  } else {
    const vs = xaePatOrVars(head(alts), genv, new Map());
    if (((al_len(vs) === al_len(ref)) && al_truthy(xaeVarKeysInP(mapKeys(vs), ref)))) {
      return xaePatCheckOrAlts(tail(alts), genv, ref);
    } else {
      return xaeRaise("Match error: or-pattern alternatives must bind identical variables");
    }
  }
}

/**
 * Validates every or-pattern nested anywhere in a match pattern (non-empty proper list, identical binders),
 * raising the compiler's diagnostics.
 */
export function xaePatCheckOrs(pat: unknown, genv: unknown): unknown {
  if (((!pairp(pat)) || (!symbolp(head(pat))))) {
    return true;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return true;
  } else {
    if (al_eq(head(pat), sym("or"))) {
      if (((tail(pat) === null) || (xaeProperListLenLoop(tail(pat), 0n) < 0n))) {
        xaeRaise("Match error: invalid or-pattern");
      } else {
        xaePatCheckOrAlts(tail(tail(pat)), genv, xaePatOrVars(head(tail(pat)), genv, new Map()));
      }
    } else {
      true;
    }
    return xaePatCheckOrsList(tail(pat), genv);
  }
}

/** Applies xae-pat-check-ors to each sub-pattern of a compound pattern. */
export function xaePatCheckOrsList(pats: unknown, genv: unknown): unknown {
  if (pairp(pats)) {
    xaePatCheckOrs(head(pats), genv);
    return xaePatCheckOrsList(tail(pats), genv);
  } else {
    return true;
  }
}

/** Parses a match clause into #(pat has-guard guard-expr body-forms), validating optional :when guards. */
export function xaeSplitMatchClause(cl: unknown): unknown {
  if (((!pairp(cl)) || (xaeProperListLenLoop(cl, 0n) < 0n))) {
    return xaeRaise("Match error: invalid match clause");
  } else {
    const pat = head(cl);
    const crest = tail(cl);
    if ((pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(String(head(crest))), ":when"))) {
      if ((!pairp(tail(crest)))) {
        return xaeRaise("Match error: :when expects guard expression");
      } else if ((!pairp(tail(tail(crest))))) {
        return xaeRaise("Match error: missing body after :when guard");
      } else {
        return [pat, true, head(tail(crest)), tail(tail(crest))];
      }
    } else {
      return [pat, null, true, crest];
    }
  }
}

/** Validates all match arms up front for syntax, duplicate binders, and unreachable arms after ADT wildcards. */
export function xaeValidateMatchClauses(cls: unknown, genv: unknown, isAdt: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else if ((!pairp(cls))) {
    return xaeRaise("Malformed match clauses");
  } else {
    const sc = xaeSplitMatchClause(head(cls));
    const pat = al_at(sc, 0n);
    const npat = xaeNormTopPat(pat, isAdt);
    xaePatCheckDups(npat, genv, new Map());
    xaePatCheckOrs(npat, genv);
    if ((al_truthy(isAdt) && (!(al_truthy(al_at(sc, 1n)))) && al_eq(npat, sym("_")) && pairp(tail(cls)))) {
      return xaeRaise("Match error: unreachable arm after wildcard");
    } else {
      return xaeValidateMatchClauses(tail(cls), genv, isAdt);
    }
  }
}

/** Evaluates match arms in order with explicit unboxed depth `d`, preserving tail-call optimization for arm bodies. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalMatchClausesD(scrut: unknown, cls: unknown, lenv: unknown, genv: unknown, isAdt: unknown, d: bigint): unknown {
  if ((cls === null)) {
    if (al_truthy(isAdt)) {
      return xaeRaise("Match failure");
    } else {
      return [null, genv];
    }
  } else if ((!pairp(cls))) {
    return xaeRaise("Malformed match clauses");
  } else {
    const sc = xaeSplitMatchClause(head(cls));
    const pat = al_at(sc, 0n);
    const hasg = al_at(sc, 1n);
    const guard = al_at(sc, 2n);
    const body = al_at(sc, 3n);
    const res = xaeMatchPat(xaeNormTopPat(pat, isAdt), scrut, lenv, genv);
    if ((res === null)) {
      return xaeEvalMatchClausesD(scrut, tail(cls), lenv, genv, isAdt, d);
    } else if ((!al_truthy(hasg))) {
      if ((body === null)) {
        return [null, genv];
      } else {
        return xaeEvalSeqD(body, tail(res), genv, d);
      }
    } else {
      const [gv, ng] = xaeEvalNtD(guard, tail(res), genv, d);
      if (al_truthy(gv)) {
        if ((body === null)) {
          return [null, ng];
        } else {
          return xaeEvalSeqD(body, tail(res), ng, d);
        }
      } else {
        return xaeEvalMatchClausesD(scrut, tail(cls), lenv, ng, isAdt, d);
      }
    }
  }
}

/** Evaluates match arms in order with optional :when guards, raising Match failure on unmatched ADT scrutinees. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalMatchClauses(scrut: unknown, cls: unknown, lenv: unknown, genv: unknown, isAdt: unknown): unknown {
  return xaeEvalMatchClausesD(scrut, cls, lenv, genv, isAdt, xaeGenvDepth(genv));
}

/** Recognizes built-in Alien type names and reserved keywords that cannot be used as generic type parameters. */
export function xaeKnownTypeSymP(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = stringDowncase(String(sym_2));
    return (
      al_equal(s, "i64") ||
      (
        al_equal(s, "int") ||
        (
          al_equal(s, "fixnum") ||
          (
            al_equal(s, "f64") ||
            (
              al_equal(s, "float") ||
              (
                al_equal(s, "bool") ||
                (
                  al_equal(s, "boolean") ||
                  (
                    al_equal(s, "str") ||
                    (
                      al_equal(s, "string") ||
                      (
                        al_equal(s, "sym") ||
                        (
                          al_equal(s, "symbol") ||
                          (
                            al_equal(s, "slice") ||
                            (
                              al_equal(s, "f64-vec") ||
                              (
                                al_equal(s, "i64-vec") ||
                                (
                                  al_equal(s, "f32-vec") ||
                                  (
                                    al_equal(s, "i32-vec") ||
                                    (
                                      al_equal(s, "u8-vec") ||
                                      (
                                        al_equal(s, "vec") ||
                                        (
                                          al_equal(s, "vector") ||
                                          (
                                            al_equal(s, "pvec") ||
                                            (
                                              al_equal(s, "map") ||
                                              (
                                                al_equal(s, "pid") ||
                                                (
                                                  al_equal(s, "any") ||
                                                  (
                                                    al_equal(s, "t") ||
                                                    (
                                                      al_equal(s, "nil") ||
                                                      (
                                                        al_equal(s, "_") ||
                                                        (
                                                          al_equal(s, "list") ||
                                                          (
                                                            al_equal(s, "pair") ||
                                                            (
                                                              al_equal(s, "fn") ||
                                                              (
                                                                al_equal(s, "function") ||
                                                                (
                                                                  al_equal(s, "values") ||
                                                                  (
                                                                    al_equal(s, "struct") ||
                                                                    (
                                                                      al_equal(s, "data") ||
                                                                      (al_equal(s, "type") || (al_equal(s, "module") || al_equal(s, "import")))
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
}

/** Recognizes built-in atomic type names valid bare in type positions (excluding declaration keywords). */
export function xaeAtomicTypeSymP(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = stringDowncase(String(sym_2));
    return (
      al_equal(s, "i64") ||
      (
        al_equal(s, "int") ||
        (
          al_equal(s, "fixnum") ||
          (
            al_equal(s, "f64") ||
            (
              al_equal(s, "float") ||
              (
                al_equal(s, "bool") ||
                (
                  al_equal(s, "boolean") ||
                  (
                    al_equal(s, "str") ||
                    (
                      al_equal(s, "string") ||
                      (
                        al_equal(s, "sym") ||
                        (
                          al_equal(s, "symbol") ||
                          (
                            al_equal(s, "slice") ||
                            (
                              al_equal(s, "f64-vec") ||
                              (
                                al_equal(s, "i64-vec") ||
                                (
                                  al_equal(s, "f32-vec") ||
                                  (
                                    al_equal(s, "i32-vec") ||
                                    (
                                      al_equal(s, "u8-vec") ||
                                      (
                                        al_equal(s, "vec") ||
                                        (
                                          al_equal(s, "vector") ||
                                          (
                                            al_equal(s, "pvec") ||
                                            (
                                              al_equal(s, "map") ||
                                              (
                                                al_equal(s, "pid") ||
                                                (
                                                  al_equal(s, "any") ||
                                                  (
                                                    al_equal(s, "t") ||
                                                    (
                                                      al_equal(s, "nil") ||
                                                      (
                                                        al_equal(s, "_") ||
                                                        (al_equal(s, "list") || (al_equal(s, "pair") || (al_equal(s, "fn") || al_equal(s, "function"))))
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
}

/** Lists the container base types eligible for ! uniqueness/FBIP annotations. */
export function xaeTypeFbipBaseP(s: unknown): unknown {
  return (
    al_equal(s, "vec") ||
    (
      al_equal(s, "map") ||
      (
        al_equal(s, "i64-vec") ||
        (
          al_equal(s, "f64-vec") ||
          (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
        )
      )
    )
  );
}

/** Tests whether a symbol starts with '!' (used for capability and uniqueness type annotations). */
export function xaeSymBangP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = String(x);
        return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Validates a !-prefixed uniqueness type annotation and returns its lowercase base container name. */
export function xaeCheckBangType(typ: unknown): unknown {
  const s = (stringp(typ) ? typ : String(typ));
  const base = ((al_len(s) > 1n) ? stringDowncase(al_sub(s, 1n, al_len(s))) : "");
  if (al_truthy(xaeTypeFbipBaseP(base))) {
    return base;
  } else {
    return xaeRaise("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec");
  }
}

/** Validates every type expression element in a proper type argument list with the given allow-bang policy. */
export function xaeValidateTypeExprList(xs: unknown, allowBang: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    xaeValidateTypeExprBangsIn(head(xs), allowBang);
    return xaeValidateTypeExprList(tail(xs), allowBang);
  } else {
    return xaeRaise("Type error: malformed type argument list");
  }
}

/** Validates !-uniqueness annotations (disallowing nested !), container arities, and non-type/reserved/wildcard args inside type expressions. */
export function xaeValidateTypeExprBangsIn(texpr: unknown, allowBang: unknown): unknown {
  if ((texpr === null)) {
    if (al_truthy(allowBang)) {
      return true;
    } else {
      return xaeRaise("Type error: invalid type argument nil");
    }
  } else if (symbolp(texpr)) {
    if (al_truthy(xaeSymBangP(texpr))) {
      if (al_truthy(allowBang)) {
        xaeCheckBangType(texpr);
        return true;
      } else {
        return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level");
      }
    } else if ((!al_truthy(allowBang))) {
      const s = stringDowncase(String(texpr));
      if ((al_equal(s, "values") ||
        al_equal(s, "struct") ||
        al_equal(s, "data") ||
        al_equal(s, "type") ||
        al_equal(s, "module") ||
        al_equal(s, "import") ||
        al_equal(s, "_") ||
        al_equal(s, "nil") ||
        al_equal(s, "t"))) {
        return xaeRaise(("Type error: invalid type argument " + s));
      } else {
        return true;
      }
    } else {
      return true;
    }
  } else if (pairp(texpr)) {
    if ((symbolp(head(texpr)) && (!(head(texpr) === null)) && (xaeProperListLenLoop(texpr, 0n) >= 0n))) {
      const hd = head(texpr);
      const args = tail(texpr);
      const isb = xaeSymBangP(hd);
      const s = (al_truthy(isb) ? xaeCheckBangType(hd) : stringDowncase(String(hd)));
      const n = xaeProperListLenLoop(args, 0n);
      if ((al_truthy(isb) && (!al_truthy(allowBang)))) {
        return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level");
      } else if ((al_truthy(isb) && al_equal(s, "vec"))) {
        if ((!(n === 1n))) {
          return xaeRaise("Type error: !vec expects 1 type argument");
        } else {
          return xaeValidateTypeExprList(args, null);
        }
      } else if ((al_truthy(isb) && al_equal(s, "map"))) {
        if ((!(n === 2n))) {
          return xaeRaise("Type error: !map expects 2 type arguments");
        } else {
          return xaeValidateTypeExprList(args, null);
        }
      } else if (al_truthy(isb)) {
        return xaeRaise(("Type error: uniqueness annotation !" + s + " cannot be parameterized"));
      } else if ((al_equal(s, "vec") || al_equal(s, "list") || al_equal(s, "pvec"))) {
        if ((!(n === 1n))) {
          return xaeRaise(("Type error: " + s + " expects 1 type argument"));
        } else {
          return xaeValidateTypeExprList(args, null);
        }
      } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
        if ((!(n === 2n))) {
          return xaeRaise(("Type error: " + s + " expects 2 type arguments"));
        } else {
          return xaeValidateTypeExprList(args, null);
        }
      } else if (al_equal(s, "values")) {
        if ((n < 1n)) {
          return xaeRaise("Type error: values expects at least 1 type argument");
        } else {
          return xaeValidateTypeExprList(args, null);
        }
      } else if (al_equal(s, "struct")) {
        if (((!(n === 1n)) || (!symbolp(head(args))) || (head(args) === null))) {
          return xaeRaise("Type error: invalid struct type specifier");
        } else {
          return true;
        }
      } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
        if (((!(n === 2n)) || (xaeProperListLenLoop(head(args), 0n) < 0n))) {
          return xaeRaise(("Type error: invalid " + s + " type specifier"));
        } else {
          xaeValidateTypeExprList(head(args), null);
          return xaeValidateTypeExprBangsIn(head(tail(args)), null);
        }
      } else {
        return xaeValidateTypeExprList(args, null);
      }
    } else {
      return xaeRaise(("Type error: invalid type expression " + xaeFormatSexp(texpr)));
    }
  } else {
    if (al_truthy(allowBang)) {
      return xaeRaise(("Type error: invalid type expression " + xaeFormatSexp(texpr)));
    } else {
      return xaeRaise(("Type error: invalid type argument " + xaeFormatSexp(texpr)));
    }
  }
}

/** Top-level entry validating !-uniqueness annotations and container type arguments inside a type expression. */
export function xaeValidateTypeExprBangs(texpr: unknown): unknown {
  return xaeValidateTypeExprBangsIn(texpr, true);
}

/** Recognizes built-in parameterized type constructors (vec, list, map, pair, values, fn, struct). */
export function xaeBuiltinTypeCtorP(s: unknown): unknown {
  return (
    al_equal(s, "vec") ||
    (
      al_equal(s, "pvec") ||
      (
        al_equal(s, "list") ||
        (
          al_equal(s, "map") ||
          (al_equal(s, "pair") || (al_equal(s, "values") || (al_equal(s, "fn") || al_equal(s, "struct"))))
        )
      )
    )
  );
}

/** Validates and lowercases generic type parameters, rejecting reserved names, slashes, !-prefixes, and duplicates. */
export function xaeParseTparamsLoop(ps: unknown, nstr: unknown, seen: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if ((!symbolp(p))) {
      return xaeRaise(("Type error: invalid type parameter " + String(p) + " in " + nstr));
    } else {
      const raw = String(p);
      const low = stringDowncase(raw);
      if (((al_len(raw) === 0n) ||
        (al_at(raw, 0n) === 33n) ||
        (stringFind(raw, "/", 0n) >= 0n) ||
        al_truthy(xaeKnownTypeSymP(p)))) {
        return xaeRaise(("Type error: invalid type parameter " + raw + " in " + nstr));
      } else if (seen.has(low)) {
        return xaeRaise(("Type error: duplicate type parameter " + low + " in " + nstr));
      } else {
        return xaeParseTparamsLoop(tail(ps), nstr, mapPut(seen, low, true), cons(low, acc));
      }
    }
  }
}

/** Parses a struct or data type header (bare name or generic (Name T ...)) into #(name arity tparams). */
export function xaeParseTypeHdr(hdr: unknown, errpfx: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return [stringDowncase(String(hdr)), 0n, null];
  } else if ((pairp(hdr) &&
    (xaeProperListLenLoop(hdr, 0n) >= 0n) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)))) {
    const nstr = stringDowncase(String(head(hdr)));
    if ((!pairp(tail(hdr)))) {
      return xaeRaise(("Type error: generic " + nstr + " expects at least 1 type parameter"));
    } else {
      const tps = xaeParseTparamsLoop(tail(hdr), nstr, new Map(), null);
      return [nstr, xaeProperListLenLoop(tps, 0n), tps];
    }
  } else {
    return xaeRaise((errpfx + ": expected type name"));
  }
}

/** Extracts the function or type name symbol from a plain symbol or generic (Name T ...) header, or nil if invalid. */
export function xaeDefHdrName(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return hdr;
  } else if ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null)))) {
    return head(hdr);
  } else {
    return null;
  }
}

/** Parses a def/def-/defun/defun-local header (name or (name tp1 ...)) into #(name-sym tparams tpset), rejecting invalid headers. */
export function xaeParseFnHdr(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return [hdr, null, new Map()];
  } else if (pairp(hdr)) {
    if ((xaeProperListLenLoop(hdr, 0n) < 0n)) {
      return xaeRaise("Type error: malformed generic function header");
    } else if (((!symbolp(head(hdr))) || (head(hdr) === null))) {
      return xaeRaise("Type error: invalid generic function header");
    } else if ((!pairp(tail(hdr)))) {
      return xaeRaise(("Type error: generic " + stringDowncase(String(head(hdr))) + " expects at least 1 type parameter"));
    } else {
      const nstr = stringDowncase(String(head(hdr)));
      const tps = xaeParseTparamsLoop(tail(hdr), nstr, new Map(), null);
      return [head(hdr), tps, xaeTparamSet(tps, new Map())];
    }
  } else {
    return xaeRaise("defun requires name, params, and body");
  }
}

/** Parses a (type Alias ...) or (type (Alias tp1 ...) ...) header into #(name arity tparams), rejecting reserved or invalid names. */
export function xaeParseTypeAliasHdr(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    const raw = String(hdr);
    const low = stringDowncase(raw);
    if (((al_len(raw) === 0n) || al_truthy(xaeSymBangP(hdr)) || al_truthy(xaeKnownTypeSymP(hdr)))) {
      return xaeRaise(("Type error: invalid type alias name " + raw));
    } else {
      return [low, 0n, null];
    }
  } else if (pairp(hdr)) {
    if ((xaeProperListLenLoop(hdr, 0n) < 0n)) {
      return xaeRaise("Type error: malformed type alias header");
    } else if (((!symbolp(head(hdr))) || (head(hdr) === null))) {
      return xaeRaise("Type error: invalid type alias header");
    } else {
      const raw = String(head(hdr));
      const low = stringDowncase(raw);
      if (((al_len(raw) === 0n) ||
        al_truthy(xaeSymBangP(head(hdr))) ||
        al_truthy(xaeKnownTypeSymP(head(hdr))))) {
        return xaeRaise(("Type error: invalid type alias name " + raw));
      } else if ((!pairp(tail(hdr)))) {
        return xaeRaise(("Type error: generic " + low + " expects at least 1 type parameter"));
      } else {
        const tps = xaeParseTparamsLoop(tail(hdr), low, new Map(), null);
        return [low, xaeProperListLenLoop(tps, 0n), tps];
      }
    }
  } else {
    return xaeRaise("Type error: invalid type alias header");
  }
}

/** Scans for the rightmost '/' in a qualified name to separate module prefix from local type name. */
export function xaeSplitModPrefixLoop(s: string, i: bigint, last: bigint): XaeStrPair {
  if ((i >= al_len(s))) {
    if ((last < 0n)) {
      return cons("", s);
    } else {
      return cons(al_sub(s, 0n, al_wrap((last + 1n))), al_sub(s, al_wrap((last + 1n)), al_len(s)));
    }
  } else {
    return xaeSplitModPrefixLoop(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Splits a possibly module-qualified type name into (prefix-with-slash . base-name). */
export function xaeSplitModPrefix(s: string): XaeStrPair {
  return xaeSplitModPrefixLoop(s, 0n, -1n);
}

/** Queries the registered generic type-parameter arity for a declared struct, data type, or type alias. */
export function xaeLookupTdeclArity(nm: string, smap: XaeSymMap): unknown {
  const hit = smap.get(stringToSymbol(("__typ_decl:" + nm)));
  if ((!(hit === null))) {
    return hit;
  } else {
    return null;
  }
}

/** Looks up a registered type alias record #(tparams rhs) by lowercase name, returning nil when absent. */
export function xaeLookupAlias(nm: string, smap: XaeSymMap): unknown {
  return smap.get(stringToSymbol(("__typ_alias:" + nm)));
}

/** Collects all alias names referenced across a list of type expressions for cycle detection. */
export function xaeAliasRefsList(xs: unknown, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList): XaeStrList {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xaeAliasRefsList(tail(xs), tpset, smap, xaeAliasRefsLoop(head(xs), tpset, smap, acc));
  }
}

/** Walks a type expression collecting every referenced type alias name while ignoring bound type parameters. */
export function xaeAliasRefsLoop(texpr: unknown, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList): XaeStrList {
  if ((texpr === null)) {
    return acc;
  } else if (symbolp(texpr)) {
    if (al_truthy(xaeSymBangP(texpr))) {
      return acc;
    } else {
      const s = stringDowncase(String(texpr));
      if ((tpset.has(s) || (xaeLookupAlias(s, smap) === null))) {
        return acc;
      } else {
        return cons(s, acc);
      }
    }
  } else if ((pairp(texpr) &&
    (xaeProperListLenLoop(texpr, 0n) >= 0n) &&
    symbolp(head(texpr)) &&
    (!(head(texpr) === null)))) {
    const hd = head(texpr);
    const hs = stringDowncase(String(hd));
    const args = tail(texpr);
    const acc1 = ((al_truthy(xaeSymBangP(hd)) || (xaeLookupAlias(hs, smap) === null)) ? acc : cons(hs, acc));
    if (((al_equal(hs, "fn") || al_equal(hs, "function")) &&
      pairp(args) &&
      pairp(tail(args)) &&
      (tail(tail(args)) === null))) {
      return xaeAliasRefsLoop(head(tail(args)), tpset, smap, xaeAliasRefsList(head(args), tpset, smap, acc1));
    } else {
      return xaeAliasRefsList(args, tpset, smap, acc1);
    }
  } else if (pairp(texpr)) {
    return xaeAliasRefsLoop(tail(texpr), tpset, smap, xaeAliasRefsLoop(head(texpr), tpset, smap, acc));
  } else {
    return acc;
  }
}

/** Runs DFS cycle detection over a list of alias dependency names, threading the completed-node set. */
export function xaeAliasCheckDfsList(refs: XaeStrList, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap): XaeStrSet {
  if ((refs === null)) {
    return done;
  } else {
    return xaeAliasCheckDfsList(tail(refs), visiting, xaeAliasCheckDfs(head(refs), visiting, done, smap), smap);
  }
}

/** Detects direct or mutual cycles in type alias definitions via DFS and raises a Type error on cycles. */
export function xaeAliasCheckDfs(nm: string, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap): XaeStrSet {
  if (visiting.has(nm)) {
    return xaeRaise(("Type error: cyclic type alias " + nm));
  } else if (done.has(nm)) {
    return done;
  } else {
    const arec = xaeLookupAlias(nm, smap);
    if ((arec === null)) {
      return mapPut(done, nm, true);
    } else {
      const tpset = xaeTparamSet(al_at(arec, 0n), new Map());
      const rhs = al_at(arec, 1n);
      const refs = xaeAliasRefsLoop(rhs, tpset, smap, null);
      const done1 = xaeAliasCheckDfsList(refs, mapPut(visiting, nm, true), done, smap);
      return mapPut(done1, nm, true);
    }
  }
}

/** Checks all registered type alias names in a batch for direct or mutual dependency cycles. */
export function xaeAliasCheckAll(names: XaeStrList, done: XaeStrSet, smap: XaeSymMap): XaeStrSet {
  if ((names === null)) {
    return done;
  } else {
    return xaeAliasCheckAll(tail(names), xaeAliasCheckDfs(head(names), new Map(), done, smap), smap);
  }
}

/** Validates every element of a type argument list against declared types, arities, and in-scope type parameters. */
export function xaeValidateTypeList(xs: unknown, smap: unknown, tpset: unknown, intarg: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    xaeValidateTypeExpr(head(xs), smap, tpset, intarg);
    return xaeValidateTypeList(tail(xs), smap, tpset, intarg);
  } else {
    return xaeRaise("Type error: malformed type argument list");
  }
}

/** Strictly validates a surface type expression: !-uniqueness, builtin/user/alias arities, fn types, and scoped type params. */
export function xaeValidateTypeExpr(texpr: unknown, smap: unknown, tpset: unknown, intarg: unknown): unknown {
  if ((texpr === null)) {
    if (al_truthy(intarg)) {
      return xaeRaise("Type error: invalid type argument nil");
    } else {
      return true;
    }
  } else if (symbolp(texpr)) {
    const s = stringDowncase(String(texpr));
    if (al_truthy(xaeSymBangP(texpr))) {
      if (al_truthy(intarg)) {
        return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level");
      } else {
        xaeCheckBangType(texpr);
        return true;
      }
    } else if (al_truthy(xaeAtomicTypeSymP(texpr))) {
      if ((al_truthy(intarg) && (al_equal(s, "t") || al_equal(s, "nil") || al_equal(s, "_")))) {
        return xaeRaise(("Type error: invalid type argument " + s));
      } else {
        return true;
      }
    } else if (al_truthy(xaeKnownTypeSymP(texpr))) {
      return xaeRaise(("Type error: invalid type expression " + s));
    } else if (tpset.has(s)) {
      return true;
    } else {
      const ar = xaeLookupTdeclArity(s, smap);
      if ((ar === null)) {
        return xaeRaise(("Type error: unknown type " + s));
      } else if ((ar === 0n)) {
        return true;
      } else {
        return xaeRaise(("Type error: type " + s + " expects " + String(ar) + ((ar === 1n) ? " type argument, got 0" : " type arguments, got 0")));
      }
    }
  } else if (pairp(texpr)) {
    if ((!((xaeProperListLenLoop(texpr, 0n) >= 0n) && symbolp(head(texpr)) && (!(head(texpr) === null))))) {
      return xaeRaise(("Type error: invalid type expression " + xaeFormatSexp(texpr)));
    } else {
      const hd = head(texpr);
      const args = tail(texpr);
      const isb = xaeSymBangP(hd);
      const s = (al_truthy(isb) ? xaeCheckBangType(hd) : stringDowncase(String(hd)));
      const n = xaeProperListLenLoop(args, 0n);
      if ((al_truthy(isb) && al_truthy(intarg))) {
        return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level");
      } else if ((al_truthy(isb) && al_equal(s, "vec"))) {
        if ((!(n === 1n))) {
          return xaeRaise("Type error: !vec expects 1 type argument");
        } else {
          return xaeValidateTypeExpr(head(args), smap, tpset, true);
        }
      } else if ((al_truthy(isb) && al_equal(s, "map"))) {
        if ((!(n === 2n))) {
          return xaeRaise("Type error: !map expects 2 type arguments");
        } else {
          return xaeValidateTypeList(args, smap, tpset, true);
        }
      } else if (al_truthy(isb)) {
        return xaeRaise(("Type error: uniqueness annotation !" + s + " cannot be parameterized"));
      } else if ((al_equal(s, "vec") || al_equal(s, "list") || al_equal(s, "pvec"))) {
        if ((!(n === 1n))) {
          return xaeRaise(("Type error: " + s + " expects 1 type argument"));
        } else {
          return xaeValidateTypeExpr(head(args), smap, tpset, true);
        }
      } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
        if ((!(n === 2n))) {
          return xaeRaise(("Type error: " + s + " expects 2 type arguments"));
        } else {
          return xaeValidateTypeList(args, smap, tpset, true);
        }
      } else if (al_equal(s, "values")) {
        if ((n < 1n)) {
          return xaeRaise("Type error: values expects at least 1 type argument");
        } else {
          return xaeValidateTypeList(args, smap, tpset, true);
        }
      } else if (al_equal(s, "struct")) {
        if (((!(n === 1n)) || (!symbolp(head(args))) || (head(args) === null))) {
          return xaeRaise("Type error: invalid struct type specifier");
        } else {
          return true;
        }
      } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
        if (((!(n === 2n)) || (xaeProperListLenLoop(head(args), 0n) < 0n))) {
          return xaeRaise(("Type error: invalid " + s + " type specifier"));
        } else {
          xaeValidateTypeList(head(args), smap, tpset, true);
          return xaeValidateTypeExpr(head(tail(args)), smap, tpset, true);
        }
      } else {
        const ar = xaeLookupTdeclArity(s, smap);
        if ((!(ar === null))) {
          if ((!(n === ar))) {
            return xaeRaise(("Type error: type " + s + " expects " + String(ar) + ((ar === 1n) ? " type argument, got " : " type arguments, got ") + String(n)));
          } else {
            return xaeValidateTypeList(args, smap, tpset, true);
          }
        } else if (al_truthy(xaeKnownTypeSymP(hd))) {
          return xaeRaise(("Type error: type " + s + " expects 0 type arguments, got " + String(n)));
        } else {
          return xaeRaise(("Type error: unknown parameterized type " + s));
        }
      }
    }
  } else {
    return xaeRaise(("Type error: invalid type expression " + xaeFormatSexp(texpr)));
  }
}

/** Builds a simultaneous type-parameter substitution map pairing each formal tparam string with (expanded-type . node-size). */
export function xaeBindTparamSub(tps: unknown, args: unknown, szs: unknown, acc: unknown): unknown {
  if (((tps === null) || (args === null))) {
    return acc;
  } else {
    return xaeBindTparamSub(tail(tps), tail(args), tail(szs), mapPut(acc, head(tps), cons(head(args), head(szs))));
  }
}

/** Expands all type aliases across a list of type expressions while threading expanded node sizes and the shared budget. */
export function xaeExpandTypeListIn(xs: unknown, smap: unknown, tpset: unknown, submap: unknown, visiting: unknown, budget: unknown, eacc: unknown, szacc: unknown, totSz: unknown): unknown {
  if ((xs === null)) {
    return [reverse(eacc), reverse(szacc), totSz, budget];
  } else {
    const [et, sz, b1] = xaeExpandTypeIn(head(xs), smap, tpset, submap, visiting, budget);
    return xaeExpandTypeListIn(tail(xs), smap, tpset, submap, visiting, b1, cons(et, eacc), cons(sz, szacc), al_wrap((totSz + sz)));
  }
}

/** Hygienically expands type aliases with simultaneous substitution, cycle detection, and a shared 4096-node budget. */
export function xaeExpandTypeIn(texpr: unknown, smap: unknown, tpset: unknown, submap: unknown, visiting: unknown, budget: unknown): unknown {
  if ((budget <= 0n)) {
    return xaeRaise("Type error: type alias expansion limit exceeded");
  } else {
    const b0 = al_wrap((budget - 1n));
    if ((texpr === null)) {
      return [null, 1n, b0];
    } else if (symbolp(texpr)) {
      if (al_truthy(xaeSymBangP(texpr))) {
        return [texpr, 1n, b0];
      } else {
        const s = stringDowncase(String(texpr));
        if (submap.has(s)) {
          const ent = submap.get(s);
          const sz = tail(ent);
          if ((budget < sz)) {
            return xaeRaise("Type error: type alias expansion limit exceeded");
          } else {
            return [head(ent), sz, al_wrap((budget - sz))];
          }
        } else if (tpset.has(s)) {
          return [texpr, 1n, b0];
        } else {
          const arec = xaeLookupAlias(s, smap);
          if ((arec === null)) {
            return [texpr, 1n, b0];
          } else {
            const tps = al_at(arec, 0n);
            const rhs = al_at(arec, 1n);
            if ((!(tps === null))) {
              const want = xaeProperListLenLoop(tps, 0n);
              return xaeRaise(("Type error: type " + s + " expects " + String(want) + ((want === 1n) ? " type argument, got 0" : " type arguments, got 0")));
            } else if (visiting.has(s)) {
              return xaeRaise(("Type error: cyclic type alias " + s));
            } else {
              return xaeExpandTypeIn(rhs, smap, new Map(), new Map(), mapPut(visiting, s, true), b0);
            }
          }
        }
      }
    } else if ((pairp(texpr) && symbolp(head(texpr)) && (!(head(texpr) === null)))) {
      const hd = head(texpr);
      const args = tail(texpr);
      const hs = stringDowncase(String(hd));
      if ((al_equal(hs, "fn") || al_equal(hs, "function"))) {
        if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
          const [eparams, _pszs, psz, b1] = xaeExpandTypeListIn(head(args), smap, tpset, submap, visiting, b0, null, null, 0n);
          const [eret, rsz, b2] = xaeExpandTypeIn(head(tail(args)), smap, tpset, submap, visiting, b1);
          return [[hd, eparams, eret], al_wrap((1n + al_wrap((psz + rsz)))), b2];
        } else {
          return [texpr, 1n, b0];
        }
      } else if (al_equal(hs, "struct")) {
        if ((pairp(args) && (tail(args) === null) && symbolp(head(args)))) {
          const [et, esz, b1] = xaeExpandTypeIn(head(args), smap, tpset, submap, visiting, b0);
          return [(symbolp(et) ? [hd, et] : et), al_wrap((1n + esz)), b1];
        } else {
          return [texpr, 1n, b0];
        }
      } else {
        const arec = (al_truthy(xaeSymBangP(hd)) ? null : xaeLookupAlias(hs, smap));
        if ((arec === null)) {
          const [eargs, _szs, asz, b1] = xaeExpandTypeListIn(args, smap, tpset, submap, visiting, b0, null, null, 0n);
          return [cons(hd, eargs), al_wrap((1n + asz)), b1];
        } else {
          const tps = al_at(arec, 0n);
          const rhs = al_at(arec, 1n);
          const want = xaeProperListLenLoop(tps, 0n);
          const got = xaeProperListLenLoop(args, 0n);
          if ((!(want === got))) {
            return xaeRaise(("Type error: type " + hs + " expects " + String(want) + ((want === 1n) ? " type argument, got " : " type arguments, got ") + String(got)));
          } else {
            const [eargs, eszs, _asz, b1] = xaeExpandTypeListIn(args, smap, tpset, submap, visiting, b0, null, null, 0n);
            if (visiting.has(hs)) {
              return xaeRaise(("Type error: cyclic type alias " + hs));
            } else {
              return xaeExpandTypeIn(rhs, smap, new Map(), xaeBindTparamSub(tps, eargs, eszs, new Map()), mapPut(visiting, hs, true), b1);
            }
          }
        }
      }
    } else {
      return [texpr, 1n, b0];
    }
  }
}

/** Entry point expanding all type aliases in a type expression under a bounded 4096-node expansion budget. */
export function xaeExpandType(texpr: unknown, smap: unknown, tpset: unknown, submap: unknown, visiting: unknown): unknown {
  const [et, _sz, _rem] = xaeExpandTypeIn(texpr, smap, tpset, submap, visiting, 4096n);
  return et;
}

/** Validates a surface type expression, expands all type aliases, and re-validates the expanded target type. */
export function xaeValidateAndExpandType(texpr: unknown, smap: unknown, tpset: unknown): unknown {
  xaeValidateTypeExpr(texpr, smap, tpset, null);
  const et = xaeExpandType(texpr, smap, tpset, new Map(), new Map());
  xaeValidateTypeExpr(et, smap, tpset, null);
  return et;
}

/** Walks elements of a quasiquoted vector literal to validate typed let annotations inside depth-0 unquote holes. */
export function xaeValidateQqVecTypes(v: unknown, i: unknown, n: unknown, depth: unknown, smap: unknown, tpset: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    xaeValidateQqTypes(al_at(v, i), depth, smap, tpset);
    return xaeValidateQqVecTypes(v, al_wrap((i + 1n)), n, depth, smap, tpset);
  }
}

/** Walks quasiquote templates (lists and vectors) to validate typed let annotations inside depth-0 unquote holes. */
export function xaeValidateQqTypes(form: unknown, depth: unknown, smap: unknown, tpset: unknown): unknown {
  if (vecp(form)) {
    return xaeValidateQqVecTypes(form, 0n, al_len(form), depth, smap, tpset);
  } else if ((!pairp(form))) {
    return true;
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) &&
      al_truthy((() => {
        const hn = stringDowncase(String(hd));
        return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
      })()) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if ((depth === 0n)) {
        return xaeValidateExprTypes(head(tl), smap, tpset);
      } else {
        return xaeValidateQqTypes(head(tl), al_wrap((depth - 1n)), smap, tpset);
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaeValidateQqTypes(head(tl), al_wrap((depth + 1n)), smap, tpset);
    } else {
      xaeValidateQqTypes(hd, depth, smap, tpset);
      return xaeValidateQqTypes(tl, depth, smap, tpset);
    }
  }
}

/** Validates typed let annotations across both test and body expressions of every cond clause. */
export function xaeValidateCondTypes(cls: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(cls))) {
    return true;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      xaeValidateExprsTypes(cl, smap, tpset);
    } else {
      xaeValidateExprTypes(cl, smap, tpset);
    }
    return xaeValidateCondTypes(tail(cls), smap, tpset);
  }
}

/** Validates type annotations and initializer expressions across a let/let* /par-let binding list. */
export function xaeValidateLetBndsTypes(bnds: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(bnds))) {
    return true;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      const lhs = head(b);
      if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
        xaeValidateAndExpandType(head(tail(lhs)), smap, tpset);
      } else {
        true;
      }
      xaeValidateExprTypes(head(tail(b)), smap, tpset);
    } else {
      true;
    }
    return xaeValidateLetBndsTypes(tail(bnds), smap, tpset);
  }
}

/** Validates typed let annotations inside case clause bodies while skipping literal datum keys. */
export function xaeValidateCaseTypes(cls: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(cls))) {
    return true;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      xaeValidateExprsTypes(tail(cl), smap, tpset);
    } else {
      true;
    }
    return xaeValidateCaseTypes(tail(cls), smap, tpset);
  }
}

/** Validates typed let annotations inside match/recv-match guards, bodies, and :after timeouts while skipping patterns. */
export function xaeValidateMatchTypes(cls: unknown, isrecv: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(cls))) {
    return true;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const pat = head(cl);
      const rem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(String(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        xaeValidateExprTypes(head(tail(pat)), smap, tpset);
        xaeValidateExprsTypes(rem, smap, tpset);
      } else if ((pairp(rem) &&
        symbolp(head(rem)) &&
        al_equal(stringDowncase(String(head(rem))), ":when") &&
        pairp(tail(rem)))) {
        xaeValidateExprsTypes(tail(rem), smap, tpset);
      } else {
        xaeValidateExprsTypes(rem, smap, tpset);
      }
    } else {
      true;
    }
    return xaeValidateMatchTypes(tail(cls), isrecv, smap, tpset);
  }
}

/** Recursively validates typed let annotations across a list of expressions under the active function tpset. */
export function xaeValidateExprsTypes(exprs: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(exprs))) {
    return true;
  } else {
    xaeValidateExprTypes(head(exprs), smap, tpset);
    return xaeValidateExprsTypes(tail(exprs), smap, tpset);
  }
}

/** Walks an expression tree to enforce scoped type-parameter and alias validation on all nested typed let forms. */
export function xaeValidateExprTypes(expr: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(expr))) {
    return true;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xaeValidateExprsTypes(expr, smap, tpset);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return true;
      } else if (al_equal(hn, "quasiquote")) {
        if ((pairp(args) && (tail(args) === null))) {
          return xaeValidateQqTypes(head(args), 0n, smap, tpset);
        } else {
          return true;
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
        if (pairp(args)) {
          xaeValidateLetBndsTypes(head(args), smap, tpset);
          return xaeValidateExprsTypes(tail(args), smap, tpset);
        } else {
          return true;
        }
      } else if ((al_equal(hn, "lambda") || al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (pairp(args)) {
          return xaeValidateExprsTypes(tail(args), smap, tpset);
        } else {
          return true;
        }
      } else if (al_equal(hn, "case")) {
        if (pairp(args)) {
          xaeValidateExprTypes(head(args), smap, tpset);
          return xaeValidateCaseTypes(tail(args), smap, tpset);
        } else {
          return true;
        }
      } else if (al_equal(hn, "cond")) {
        return xaeValidateCondTypes(args, smap, tpset);
      } else if (al_equal(hn, "match")) {
        if (pairp(args)) {
          xaeValidateExprTypes(head(args), smap, tpset);
          return xaeValidateMatchTypes(tail(args), null, smap, tpset);
        } else {
          return true;
        }
      } else if (al_equal(hn, "recv-match")) {
        return xaeValidateMatchTypes(args, true, smap, tpset);
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "export"))) {
        return true;
      } else {
        return xaeValidateExprsTypes(args, smap, tpset);
      }
    }
  }
}

/** Validates typed let annotations in top-level expressions (descending into top-level progn) using an empty tpset. */
export function xaeValidateTopTypes(forms: unknown, smap: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (!(head(f) === null)) &&
      al_equal(stringDowncase(String(head(f))), "progn") &&
      al_truthy(xaeProperListP(f)))) {
      xaeValidateTopTypes(tail(f), smap);
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      (!(head(f) === null)) &&
      al_equal(stringDowncase(String(head(f))), "type"))) {
      true;
    } else {
      xaeValidateExprTypes(f, smap, new Map());
    }
    return xaeValidateTopTypes(tail(forms), smap);
  }
}

/** Lowercases a type symbol and strips any leading '!' uniqueness sigil. */
export function xaeUnbangTypeStr(sym_2: unknown): unknown {
  const s = stringDowncase(String(sym_2));
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    return al_sub(s, 1n, al_len(s));
  } else {
    return s;
  }
}

/** Checks that every element of a list is a well-formed type expression. */
export function xaeTypeExprListP(xs: unknown, smap: unknown, tpset: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xaeTypeExprP(head(xs), smap, tpset)))) {
    return xaeTypeExprListP(tail(xs), smap, tpset);
  } else {
    return null;
  }
}

/** Recognizes valid type expressions so return-type refinements (T pred) are not confused with parameterized types. */
export function xaeTypeExprP(expr: unknown, smap: unknown, tpset: unknown): unknown {
  if (symbolp(expr)) {
    const s = xaeUnbangTypeStr(expr);
    return al_or(
      xaeKnownTypeSymP(expr),
      () => al_or(
        (al_truthy(xaeSymBangP(expr)) ? xaeTypeFbipBaseP(s) : null),
        () => (
          tpset.has(stringDowncase(String(expr)))
            ? true
            : (() => {
              const ar = xaeLookupTdeclArity(s, smap);
              return (al_bool((!(ar === null))) && al_bool((ar === 0n)));
            })()
        )
      )
    );
  } else if ((pairp(expr) &&
    (xaeProperListLenLoop(expr, 0n) >= 0n) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_eq(head(expr), true))))) {
    const hd = head(expr);
    const args = tail(expr);
    const rawS = stringDowncase(String(hd));
    const isBang = xaeSymBangP(hd);
    const s = xaeUnbangTypeStr(hd);
    const n = xaeProperListLenLoop(args, 0n);
    if ((al_truthy(isBang) && al_equal(s, "vec"))) {
      return ((n === 1n) ? xaeTypeExprP(head(args), smap, tpset) : null);
    } else if ((al_truthy(isBang) && al_equal(s, "map"))) {
      return ((n === 2n) ? xaeTypeExprListP(args, smap, tpset) : null);
    } else if (al_truthy(isBang)) {
      return null;
    } else if ((al_equal(s, "list") || al_equal(s, "vec") || al_equal(s, "pvec"))) {
      return ((n === 1n) ? xaeTypeExprP(head(args), smap, tpset) : null);
    } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
      return ((n === 2n) ? xaeTypeExprListP(args, smap, tpset) : null);
    } else if (al_equal(s, "values")) {
      return xaeTypeExprListP(args, smap, tpset);
    } else if (al_equal(s, "struct")) {
      return ((n === 1n) ? xaeTypeExprP(head(args), smap, tpset) : null);
    } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      return (
        (n === 2n)
          ? (
            (xaeProperListLenLoop(head(args), 0n) >= 0n)
              ? (
                al_truthy(xaeTypeExprListP(head(args), smap, tpset))
                  ? xaeTypeExprP(head(tail(args)), smap, tpset)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      const ar = xaeLookupTdeclArity(rawS, smap);
      return (
        (!(ar === null))
          ? ((ar > 0n) ? ((n === ar) ? xaeTypeExprListP(args, smap, tpset) : null) : null)
          : null
      );
    }
  } else {
    return null;
  }
}

/** Explicit-stack walk checking whether a return-annotation subform contains an unquoted reference to result. */
export function xaeRetMentionsResultLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((symbolp(expr) && (!(expr === null)))) {
      if (al_equal(stringDowncase(String(expr)), "result")) {
        return true;
      } else {
        return xaeRetMentionsResultLoop(rem);
      }
    } else if (pairp(expr)) {
      const hd = head(expr);
      if ((symbolp(hd) &&
        (!(hd === null)) &&
        al_truthy((() => {
          const hn = stringDowncase(String(hd));
          return (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"));
        })()))) {
        return xaeRetMentionsResultLoop(rem);
      } else {
        return xaeRetMentionsResultLoop(cons(hd, cons(tail(expr), rem)));
      }
    } else {
      return xaeRetMentionsResultLoop(rem);
    }
  }
}

/** Detects whether a return-annotation subform mentions result, distinguishing refinement predicates from type args. */
export function xaeRetMentionsResultP(expr: unknown): unknown {
  return xaeRetMentionsResultLoop([expr]);
}

/** Recognizes known refinement predicate head operators to distinguish (list (= x 999)) from invalid (vec (Bogus)). */
export function xaeRetPredHeadP(p0: unknown): unknown {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
          ? (
            (!(head(p0) === null))
              ? (() => {
                const s = stringDowncase(String(head(p0)));
                return (
                  al_equal(s, "=") ||
                  (
                    al_equal(s, "<") ||
                    (
                      al_equal(s, ">") ||
                      (
                        al_equal(s, "<=") ||
                        (
                          al_equal(s, ">=") ||
                          (
                            al_equal(s, "fx=") ||
                            (
                              al_equal(s, "fx<") ||
                              (
                                al_equal(s, "fx>") ||
                                (
                                  al_equal(s, "fx<=") ||
                                  (
                                    al_equal(s, "fx>=") ||
                                    (
                                      al_equal(s, "f64=") ||
                                      (
                                        al_equal(s, "f64<") ||
                                        (
                                          al_equal(s, "f64>") ||
                                          (
                                            al_equal(s, "f64<=") ||
                                            (
                                              al_equal(s, "f64>=") ||
                                              (
                                                al_equal(s, "and") ||
                                                (
                                                  al_equal(s, "or") ||
                                                  (
                                                    al_equal(s, "not") ||
                                                    (
                                                      al_equal(s, "eq") ||
                                                      (
                                                        al_equal(s, "equal") ||
                                                        (
                                                          al_equal(s, "null") ||
                                                          (
                                                            al_equal(s, "pairp") ||
                                                            (
                                                              al_equal(s, "vecp") ||
                                                              (
                                                                al_equal(s, "pvecp") ||
                                                                (
                                                                  al_equal(s, "mapp") ||
                                                                  (al_equal(s, "numberp") || (al_equal(s, "stringp") || al_equal(s, "symbolp")))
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
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Separates a declared return type from an optional refinement predicate (T pred) attached to -> annotations. */
export function xaeSplitRetRefinement(rawret: unknown, smap: unknown, tpset: unknown): unknown {
  if ((pairp(rawret) && (xaeProperListLenLoop(rawret, 0n) === 2n))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    const resTp = al_bool(tpset.has("result"));
    const hasRes = ((!al_truthy(resTp)) ? xaeRetMentionsResultP(p0) : null);
    if (((!al_truthy(resTp)) && al_eq(p0, sym("result")))) {
      return cons(t0, p0);
    } else if ((!pairp(p0))) {
      return cons(rawret, null);
    } else if ((symbolp(t0) && (!(t0 === null)))) {
      const ts = stringDowncase(String(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "function") ||
        al_equal(ts, "struct"))) {
        return cons(rawret, null);
      } else if ((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "map") ||
        al_equal(ts, "!map") ||
        al_equal(ts, "pair"))) {
        if ((al_truthy(hasRes) || al_truthy(xaeRetPredHeadP(p0)))) {
          return cons(t0, p0);
        } else {
          return cons(rawret, null);
        }
      } else {
        const ar = xaeLookupTdeclArity(ts, smap);
        if (((!(ar === null)) && (ar > 0n))) {
          if (((ar === 1n) && (!al_truthy(hasRes)) && al_truthy(xaeTypeExprP(p0, smap, tpset)))) {
            return cons(rawret, null);
          } else if (al_truthy(hasRes)) {
            return cons(t0, p0);
          } else {
            return cons(rawret, null);
          }
        } else if (al_truthy(xaeTypeExprP(rawret, smap, tpset))) {
          return cons(rawret, null);
        } else {
          return cons(t0, p0);
        }
      }
    } else {
      return cons(t0, p0);
    }
  } else {
    return cons(rawret, null);
  }
}

/** Validates lowercase capability names against Alien's supported capability set. */
export function xaeCapNameValidP(low: unknown): unknown {
  return (
    al_equal(low, "io") ||
    (
      al_equal(low, "fs-ro") ||
      (
        al_equal(low, "fs-rw") ||
        (
          al_equal(low, "fs") ||
          (
            al_equal(low, "net") ||
            (
              al_equal(low, "exec") ||
              (
                al_equal(low, "actors") ||
                (al_equal(low, "jit") || (al_equal(low, "try") || al_equal(low, "dyn")))
              )
            )
          )
        )
      )
    )
  );
}

/** Validates a single !cap annotation, explicitly rejecting the removed !pure annotation. */
export function xaeCheckOneCap(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return xaeRaise(("Unknown capability annotation: " + xaeFormatSexp(sym_2)));
  } else {
    const raw = String(sym_2);
    if (((al_len(raw) < 2n) || (!(al_at(raw, 0n) === 33n)))) {
      return xaeRaise(("Unknown capability annotation: " + raw));
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        return xaeRaise("Capability error: functions are pure by default; !pure is removed");
      } else if (al_truthy(xaeCapNameValidP(low))) {
        return low;
      } else {
        return xaeRaise(("Unknown capability annotation: " + raw));
      }
    }
  }
}

/** Validates every capability symbol inside a parenthesized (!cap1 !cap2 ...) capability list. */
export function xaeCheckCapListLoop(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return xaeRaise("Unknown capability annotation: invalid capability list");
  } else {
    xaeCheckOneCap(head(xs));
    return xaeCheckCapListLoop(tail(xs));
  }
}

/** Validates either a single capability symbol or a list of capability symbols on a function definition. */
export function xaeCheckCapSpec(c0: unknown): unknown {
  if (symbolp(c0)) {
    xaeCheckOneCap(c0);
    return true;
  } else if (pairp(c0)) {
    return xaeCheckCapListLoop(c0);
  } else {
    return xaeRaise("Unknown capability annotation: invalid capability spec");
  }
}

/** Consumes and validates an optional capability specification immediately before a function's contracts/body. */
export function xaeSplitDefunCap(rest: unknown): unknown {
  if ((pairp(rest) && pairp(tail(rest)))) {
    const c0 = head(rest);
    if ((al_truthy(xaeSymBangP(c0)) || (pairp(c0) && al_truthy(xaeSymBangP(head(c0)))))) {
      xaeCheckCapSpec(c0);
      return tail(rest);
    } else {
      return rest;
    }
  } else {
    return rest;
  }
}

/** Tail-recursively prepends reversed list elements onto a target list. */
export function xaeRevAppend<A>(rxs: readonly A[], tail_2: readonly A[]): readonly A[] {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xaeRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Peels leading (requires ...), (ensures ...), and (decreases ...) clauses off a function body. */
export function xaeSplitContractsLoop(forms: unknown, reqsRev: unknown, ensRev: unknown, decsRev: unknown): unknown {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hd = stringDowncase(String(head(head(forms))));
    if (al_equal(hd, "requires")) {
      return xaeSplitContractsLoop(tail(forms), xaeRevAppend(tail(head(forms)), reqsRev), ensRev, decsRev);
    } else if (al_equal(hd, "ensures")) {
      return xaeSplitContractsLoop(tail(forms), reqsRev, xaeRevAppend(tail(head(forms)), ensRev), decsRev);
    } else if (al_equal(hd, "decreases")) {
      return xaeSplitContractsLoop(tail(forms), reqsRev, ensRev, xaeRevAppend(tail(head(forms)), decsRev));
    } else {
      return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms];
    }
  } else {
    return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms];
  }
}

/** Strips type annotations from parameter or field declarations while validating and expanding types in scope. */
export function xaeStripParamTypesLoop(xs: unknown, who: string, smap: XaeSymMap, tpset: XaeStrSet, acc: XaeSymList): XaeSymList {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    const p = head(xs);
    if (symbolp(p)) {
      return xaeStripParamTypesLoop(tail(xs), who, smap, tpset, cons(p, acc));
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)) === null))) {
      xaeValidateAndExpandType(head(tail(p)), smap, tpset);
      return xaeStripParamTypesLoop(tail(xs), who, smap, tpset, cons(head(p), acc));
    } else {
      return xaeRaise((who + " expects symbol or (name type), got " + xaeFormatSexp(p)));
    }
  } else {
    return xaeRaise((who + " expects proper list"));
  }
}

/** Extracts bare parameter/field symbol names from an optionally typed declaration list. */
export function xaeStripParamTypes(xs: unknown, who: string, smap: XaeSymMap, tpset: XaeStrSet): XaeSymList {
  return xaeStripParamTypesLoop(xs, who, smap, tpset, null);
}

/** Parses def/lambda parameters of shape x, (x T), or refined (x T pred), validating types and collecting inline requires. */
export function xaeParseParamsWithReqsLoop(xs: unknown, who: unknown, smap: unknown, tpset: unknown, pacc: unknown, racc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(pacc), reverse(racc));
  } else if (pairp(xs)) {
    const p = head(xs);
    if (symbolp(p)) {
      return xaeParseParamsWithReqsLoop(tail(xs), who, smap, tpset, cons(p, pacc), racc);
    } else if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)) === null))) {
      xaeValidateAndExpandType(head(tail(p)), smap, tpset);
      return xaeParseParamsWithReqsLoop(tail(xs), who, smap, tpset, cons(head(p), pacc), racc);
    } else if ((pairp(p) &&
      symbolp(head(p)) &&
      pairp(tail(p)) &&
      pairp(tail(tail(p))) &&
      (tail(tail(tail(p))) === null))) {
      xaeValidateAndExpandType(head(tail(p)), smap, tpset);
      return xaeParseParamsWithReqsLoop(tail(xs), who, smap, tpset, cons(head(p), pacc), cons(nth(2n, p), racc));
    } else {
      return xaeRaise((who + " expects symbol, (name type), or (name type pred), got " + xaeFormatSexp(p)));
    }
  } else {
    return xaeRaise((who + " expects proper list"));
  }
}

/** Rejects typed parameter forms in lambda/mv-let/bind for parity with the AOT compiler. */
export function xaeRejectTypedBinders(ps: unknown): unknown {
  if (pairp(ps)) {
    if (pairp(head(ps))) {
      return xaeRaise("Malformed lambda form: typed parameters are not supported in lambda/bind");
    } else {
      return xaeRejectTypedBinders(tail(ps));
    }
  } else {
    return true;
  }
}

/** Extracts parameter names and any inline refinement predicates from a function parameter list. */
export function xaeParseParamsWithReqs(xs: unknown, who: unknown, smap: unknown, tpset: unknown): unknown {
  return xaeParseParamsWithReqsLoop(xs, who, smap, tpset, null, null);
}

/**
 * Runtime type descriptors (mirror of the compiler's normalised types):
 *   0 any / 1 i64 (fixnum) / "i64raw" (raw all-i64 struct field: any int64)
 *   "f64" "bool" "str" "sym" "slice" "f64-vec" "i64-vec" "f32-vec" "i32-vec"
 *   "u8-vec" "vec" "map" "pid" "pair" "list" "fn"
 *   (name-sym . dtype-key-sym)  struct / data type reference
 * Constructs the (name-sym . __dtype:name) runtime type descriptor pair for struct/ADT checks.
 */
export function xaeStructPt(s: string): [string, string] {
  return cons(stringToSymbol(s), stringToSymbol(("__dtype:" + s)));
}

/** Normalizes a lowercase atomic type name into the evaluator's compact runtime type descriptor. */
export function xaeNormSymType(s: unknown): unknown {
  if ((al_equal(s, "any") || al_equal(s, "t") || al_equal(s, "nil") || al_equal(s, "_"))) {
    return 0n;
  } else if ((al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum"))) {
    return 1n;
  } else if ((al_equal(s, "f64") || al_equal(s, "float"))) {
    return "f64";
  } else if ((al_equal(s, "bool") || al_equal(s, "boolean"))) {
    return "bool";
  } else if ((al_equal(s, "str") || al_equal(s, "string"))) {
    return "str";
  } else if ((al_equal(s, "sym") || al_equal(s, "symbol"))) {
    return "sym";
  } else if ((al_equal(s, "slice") ||
    al_equal(s, "f64-vec") ||
    al_equal(s, "i64-vec") ||
    al_equal(s, "f32-vec") ||
    al_equal(s, "i32-vec") ||
    al_equal(s, "u8-vec"))) {
    return s;
  } else if ((al_equal(s, "vec") || al_equal(s, "vector"))) {
    return "vec";
  } else if ((al_equal(s, "pvec") ||
    al_equal(s, "map") ||
    al_equal(s, "pid") ||
    al_equal(s, "pair") ||
    al_equal(s, "list"))) {
    return s;
  } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
    return "fn";
  } else {
    return xaeStructPt(s);
  }
}

/** Normalizes a surface type expression (expanding aliases, stripping !, and erasing generic type params) into a runtime descriptor. */
export function xaeNormType(typ0: unknown, tpset: unknown, smap: unknown): unknown {
  const typ = xaeExpandType(typ0, smap, tpset, new Map(), new Map());
  if ((typ === null)) {
    return 0n;
  } else if (symbolp(typ)) {
    const s = stringDowncase(String(typ));
    if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
      return xaeNormSymType(al_sub(s, 1n, al_len(s)));
    } else if (tpset.has(s)) {
      return 0n;
    } else {
      return xaeNormSymType(s);
    }
  } else if ((pairp(typ) && symbolp(head(typ)))) {
    const hs = xaeUnbangTypeStr(head(typ));
    if ((al_equal(hs, "vec") ||
      al_equal(hs, "pvec") ||
      al_equal(hs, "list") ||
      al_equal(hs, "map") ||
      al_equal(hs, "pair"))) {
      return hs;
    } else if ((al_equal(hs, "fn") || al_equal(hs, "function"))) {
      return "fn";
    } else if (al_equal(hs, "values")) {
      return 0n;
    } else if ((al_equal(hs, "struct") && pairp(tail(typ)) && symbolp(head(tail(typ))))) {
      return xaeStructPt(stringDowncase(String(head(tail(typ)))));
    } else {
      return xaeStructPt(hs);
    }
  } else {
    return 0n;
  }
}

/**
 * Return-type marker of a declared `-> T`: the normalised type, or "any" for a declared type that needs no check
 * (any/t/nil/bool-like) so the function still truncates its result to ONE value like the compiled modes do;
 * `-> (values ...)` declares multiple results and keeps them (marker nil).
 * Recognizes a (values ...) return-type annotation so multiple return values are not truncated.
 */
export function xaeValuesTypeP(typ: unknown): unknown {
  return (pairp(typ) && (symbolp(head(typ)) && al_equal(stringDowncase(String(head(typ))), "values")));
}

/** Produces the return-type check marker for a -> annotation, expanding aliases and preserving multi-values for -> (values ...). */
export function xaeRetMarker(typ0: unknown, tpset: unknown, smap: unknown): unknown {
  const typ = xaeExpandType(typ0, smap, tpset, new Map(), new Map());
  if (al_truthy(xaeValuesTypeP(typ))) {
    return null;
  } else {
    const nt = xaeNormType(typ, tpset, smap);
    if (al_equal(nt, 0n)) {
      return "any";
    } else {
      return nt;
    }
  }
}

/** Checks whether an integer fits in signed 64-bit two's-complement raw i64 range. */
export function xaeFix64p(v: unknown): unknown {
  return (numberp(v) && (al_bool((v >= -9223372036854775808n)) && al_bool((v <= 9223372036854775807n))));
}

/** Evaluates a normalized runtime type guard against a value, matching AOT struct, ADT, and fixnum/raw-i64 checks. */
export function xaeTypeOkP(pt: unknown, v: unknown, smap: unknown): unknown {
  if (al_equal(pt, 0n)) {
    return true;
  } else if (al_equal(pt, "any")) {
    return true;
  } else if (al_equal(pt, 1n)) {
    return (numberp(v) ? xaeFix61p(v) : null);
  } else if (pairp(pt)) {
    const st = smap.get(head(pt));
    if (((!(st === null)) && symbolp(head(st)))) {
      return (
        vecp(v) &&
        (al_bool((al_len(v) === al_wrap((tail(st) + 1n)))) && al_eq(al_at(v, 0n), head(st)))
      );
    } else {
      const dt = smap.get(tail(pt));
      if ((dt === null)) {
        return true;
      } else {
        return (
          vecp(v)
            ? (
              (al_len(v) >= 1n)
                ? (() => {
                  const tg = al_at(v, 0n);
                  return (
                    numberp(tg)
                      ? (
                        al_truthy(xaeFix61p(tg))
                          ? (al_bool((tg >= head(dt))) && al_bool((tg < al_wrap((head(dt) + tail(dt))))))
                          : null
                      )
                      : null
                  );
                })()
                : null
            )
            : null
        );
      }
    }
  } else if (al_equal(pt, "f64")) {
    return f64p(v);
  } else if (al_equal(pt, "str")) {
    return stringp(v);
  } else if (al_equal(pt, "sym")) {
    return symbolp(v);
  } else if (al_equal(pt, "bool")) {
    return true;
  } else if (al_equal(pt, "list")) {
    return (al_bool((v === null)) || pairp(v));
  } else if (al_equal(pt, "pair")) {
    return pairp(v);
  } else if (al_equal(pt, "fn")) {
    return (al_truthy(functionp(v)) ? al_bool((!al_truthy(xaeFuturep(v)))) : null);
  } else if (al_equal(pt, "vec")) {
    return vecp(v);
  } else if (al_equal(pt, "pvec")) {
    return pvecp(v);
  } else if (al_equal(pt, "map")) {
    return mapp(v);
  } else if (al_equal(pt, "slice")) {
    return slicep(v);
  } else if (al_equal(pt, "pid")) {
    return pidp(v);
  } else if (al_equal(pt, "i64-vec")) {
    return al_bool(Array.isArray(v));
  } else if (al_equal(pt, "f32-vec")) {
    return al_bool((v instanceof Float32Array));
  } else if (al_equal(pt, "i32-vec")) {
    return al_bool((v instanceof Int32Array));
  } else if (al_equal(pt, "u8-vec")) {
    return al_bool((v instanceof Uint8Array));
  } else if (al_equal(pt, "f64-vec")) {
    return al_bool((v instanceof Float64Array));
  } else if (al_equal(pt, "i64raw")) {
    return xaeFix64p(v);
  } else {
    return true;
  }
}

/** Checks all typed call arguments against parameter descriptors, raising compiler-parity overflow or type errors. */
export function xaeCheckPtypes(pts: unknown, vals: unknown, smap: unknown, cname: unknown): unknown {
  if (((pts === null) || (vals === null))) {
    return true;
  } else if (al_truthy(xaeTypeOkP(head(pts), head(vals), smap))) {
    return xaeCheckPtypes(tail(pts), tail(vals), smap, cname);
  } else if (al_equal(head(pts), 1n)) {
    if (numberp(head(vals))) {
      return xaeRaise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)");
    } else {
      return xaeRaise(("Type error: expected i64, got " + xaeTypeName(head(vals))));
    }
  } else if (al_equal(head(pts), "i64raw")) {
    if (numberp(head(vals))) {
      return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
    } else {
      return xaeRaise(("Type error: expected i64, got " + xaeTypeName(head(vals))));
    }
  } else {
    return xaeRaise("Runtime type error");
  }
}

/** Checks a function's return value against all accumulated tail-chain return-type descriptors. */
export function xaeCheckRets(pend: unknown, v: unknown, smap: unknown, cname: unknown): unknown {
  if ((pend === null)) {
    return true;
  } else if (al_truthy(xaeTypeOkP(head(pend), v, smap))) {
    return xaeCheckRets(tail(pend), v, smap, cname);
  } else if (al_equal(head(pend), 1n)) {
    if (numberp(v)) {
      return xaeRaise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)");
    } else {
      return xaeRaise(("Type error: expected i64, got " + xaeTypeName(v)));
    }
  } else if (al_equal(head(pend), "i64raw")) {
    if (numberp(v)) {
      return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)");
    } else {
      return xaeRaise(("Type error: expected i64, got " + xaeTypeName(v)));
    }
  } else {
    return xaeRaise("Runtime type error");
  }
}

/** Identifies type descriptors (nil, any/0, bool) that impose no runtime representation check. */
export function xaePtTrivialP(pt: unknown): boolean {
  return (al_bool((pt === null)) || (al_equal(pt, 0n) || al_equal(pt, "bool")));
}

/** Removes existing occurrences of `pt` from a tail frame's pending return-type list for move-to-front dedup. */
export function xaePtRemove(pt: unknown, xs: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(pt, head(xs))) {
    return xaePtRemove(pt, tail(xs), acc);
  } else {
    return xaePtRemove(pt, tail(xs), cons(head(xs), acc));
  }
}

/**
 * Typed return with tail-call preservation using explicit unboxed depth `d` so self-tail loops avoid genv copies,
 * moving each tail return type to the front (deduplicated) to preserve exact inner-to-outer error ordering.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSeqRtD(body: unknown, lenv: unknown, cgenv: unknown, rt: unknown, cname: unknown, d: bigint): unknown {
  const cur = xaeGenvChk(cgenv);
  if (((!(cur === null)) && (head(cur) === d))) {
    const ps = tail(cur);
    const g1 = (
      (pairp(ps) && al_equal(rt, head(ps)))
        ? cgenv
        : xaeGenvWithChk(cgenv, cons(d, cons(rt, xaePtRemove(rt, ps, null))))
    );
    return xaeEvalSeqD(body, lenv, g1, d);
  } else if (al_truthy(xaeDepthLimitP(d, cgenv))) {
    return xaeRaise("Maximum recursion depth exceeded");
  } else {
    const nd = al_wrap((d + 1n));
    const g1 = xaeGenvWithChk(cgenv, cons(nd, [rt]));
    const [res, ng] = xaeEvalSeqD(body, lenv, g1, nd);
    const pendPair = xaeGenvChk(ng);
    const pend = ((pairp(pendPair) && (head(pendPair) === nd)) ? tail(pendPair) : [rt]);
    const ng1 = (al_eq(ng, g1) ? cgenv : xaeGenvWithChk(ng, cur));
    xaeCheckRets(pend, xaeSingle(res), xaeGenvStructs(ng1), cname);
    return [xaeSingle(res), ng1];
  }
}

/** Typed return wrapper delegating to xae-eval-seq-rt-d at genv's stored depth. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSeqRt(body: unknown, lenv: unknown, cgenv: unknown, rt: unknown, cname: unknown): unknown {
  return xaeEvalSeqRtD(body, lenv, cgenv, rt, cname, xaeGenvDepth(cgenv));
}

/** Extracts normalized runtime type descriptors for each parameter in a function signature. */
export function xaeParamsPtypes(xs: unknown, tpset: unknown, smap: unknown): unknown {
  if (pairp(xs)) {
    return cons(
      (
        (pairp(head(xs)) && pairp(tail(head(xs))))
          ? xaeNormType(head(tail(head(xs))), tpset, smap)
          : 0n
      ),
      xaeParamsPtypes(tail(xs), tpset, smap)
    );
  } else {
    return null;
  }
}

/** Checks whether every parameter type descriptor is untyped (0) so call-time type checks can be skipped. */
export function xaeAllTrivialP(pts: readonly unknown[]): boolean {
  return xaeListAllP(((pt) => {
    return al_equal(pt, 0n);
  }), pts);
}

/** Heuristic distinguishing a single typed struct field (f T) from a list of untyped field names. */
export function xaeFieldTexprP(texpr: unknown, tpset: unknown, smap: unknown): unknown {
  if (al_truthy(xaeKnownTypeSymP(texpr))) {
    return true;
  } else if (al_truthy(xaeSymBangP(texpr))) {
    xaeCheckBangType(texpr);
    return true;
  } else if (symbolp(texpr)) {
    const low = stringDowncase(String(texpr));
    return (
      al_bool((stringFind(low, "/", 0n) >= 0n)) ||
      (
        al_bool(tpset.has(low)) ||
        (
          al_bool((!(smap.get(texpr) === null))) ||
          (
            al_bool((!(smap.get(stringToSymbol(low)) === null))) ||
            al_bool((!(smap.get(stringToSymbol(("__typ_decl:" + low))) === null)))
          )
        )
      )
    );
  } else if ((pairp(texpr) && (xaeProperListLenLoop(texpr, 0n) >= 0n) && symbolp(head(texpr)))) {
    return true;
  } else {
    return null;
  }
}

/** Normalizes both (struct S (f1 f2)) and (struct S f1 f2) field-list syntaxes into a uniform field list. */
export function xaeDefstructRawFields(r2: unknown, tpset: unknown, smap: unknown): unknown {
  if ((r2 === null)) {
    return null;
  } else if (((tail(r2) === null) && ((head(r2) === null) || pairp(head(r2))))) {
    const f0 = head(r2);
    if ((f0 === null)) {
      return null;
    } else if ((symbolp(head(f0)) &&
      pairp(tail(f0)) &&
      (tail(tail(f0)) === null) &&
      al_truthy(xaeFieldTexprP(head(tail(f0)), tpset, smap)))) {
      return [f0];
    } else {
      return f0;
    }
  } else {
    return r2;
  }
}

/** Extracts normalized runtime type descriptors for each declared struct or ADT variant field. */
export function xaeFieldPts(rawFields: unknown, tpset: unknown, smap: unknown): unknown {
  if (pairp(rawFields)) {
    return cons(
      (
        (pairp(head(rawFields)) && pairp(tail(head(rawFields))))
          ? xaeNormType(head(tail(head(rawFields))), tpset, smap)
          : 0n
      ),
      xaeFieldPts(tail(rawFields), tpset, smap)
    );
  } else {
    return null;
  }
}

/** Detects unboxed all-i64 structs (1..6 fields, non-generic) whose fields accept full 64-bit raw i64s in AOT. */
export function xaeAllI64PtsP(pts: readonly unknown[]): boolean {
  return xaeListAllP(((pt) => {
    return al_equal(pt, 1n);
  }), pts);
}

/** Replaces fixnum-i64 descriptors with "i64raw" descriptors for unboxed all-i64 struct constructors and updaters. */
export function xaeRawI64Pts(pts: readonly unknown[]): XaeStrList {
  return xaeListMapAcc(((_p) => {
    return "i64raw";
  }), pts, null);
}

/** Returns nil when all parameter descriptors are trivial so closures omit unnecessary runtime type checks. */
export function xaeOptPts(pts: readonly unknown[]): readonly unknown[] {
  if (al_truthy(xaeAllTrivialP(pts))) {
    return null;
  } else {
    return pts;
  }
}

/** Extracts lowercase symbol strings from a generic struct/data tparam list without raising on malformed items. */
export function xaeCollectSymStrs(xs: unknown, acc: XaeStrList): XaeStrList {
  if ((!pairp(xs))) {
    return acc;
  } else if ((symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xaeCollectSymStrs(tail(xs), cons(stringDowncase(String(head(xs))), acc));
  } else {
    return xaeCollectSymStrs(tail(xs), acc);
  }
}

/** Records generic struct/data type-parameter strings in smap under '__all_tparams (matching compiler legacy implicit scope). */
export function xaeSmapAddAllTparams(smap: XaeSymMap, tps: XaeStrList): XaeSymMap {
  if ((tps === null)) {
    return smap;
  } else {
    const cur = al_map_get_or(smap, sym("__all_tparams"), new Map());
    return mapPut(smap, sym("__all_tparams"), xaeTparamSet(tps, cur));
  }
}

/** Builds a lookup set map from a list of keys to erase generic type parameters during normalization. */
export function xaeTparamSet<K>(tps: readonly K[], acc: ReadonlyMap<K, boolean>): ReadonlyMap<K, boolean> {
  if ((tps === null)) {
    return acc;
  } else {
    return xaeTparamSet(tail(tps), mapPut(acc, head(tps), true));
  }
}

/** Rejects top-level definitions and struct/data-generated bindings that would hijack private stdlib twins. */
export function xaeChkReservedName(nm: string): boolean {
  switch (stringToSymbol(stringDowncase(String(nm)))) {
    case sym("xa-pvec-ok-p"):
    case sym("xa-pvec-len"):
    case sym("xa-pvec-ref"):
    case sym("xa-std-parse-lisp-try"):
    {
      return xaeRaise(("Reserved internal name: " + String(nm)));
    }
    default:
    {
      return true;
    }
  }
}

/** Defines typed struct-field accessor (S-f) and functional updater (S-with-f) closures in global scope. */
export function xaeDefstructFieldsLoop(nstr: unknown, fields: unknown, idx: unknown, genv: unknown, pts: unknown, cpts: unknown, rawi64: unknown): unknown {
  if ((fields === null)) {
    return genv;
  } else {
    const fstr = String(head(fields));
    const accsym = stringToSymbol((nstr + "-" + fstr));
    const updsym = stringToSymbol((nstr + "-with-" + fstr));
    const _ra = xaeChkReservedName(accsym);
    const _ru = xaeChkReservedName(updsym);
    const stpt = xaeStructPt(nstr);
    const g1 = xaeEnvDefineGlobal(accsym, xaeMakeCloT([sym("v")], [[sym("__xae_b_vec-ref"), sym("v"), idx]], null, genv, String(accsym), null, null, null, [stpt], (al_truthy(rawi64) ? "i64raw" : head(pts))), genv);
    const g2 = xaeEnvDefineGlobal(updsym, xaeMakeCloT([sym("v"), sym("nv")], [[sym("__xae_b_vec-set"), sym("v"), idx, sym("nv")]], null, g1, String(updsym), null, null, null, [stpt, head(cpts)], null), g1);
    return xaeDefstructFieldsLoop(nstr, tail(fields), al_wrap((idx + 1n)), g2, tail(pts), tail(cpts), rawi64);
  }
}

/**
 * Mirrors the compiler's xa-mac-validate-fields with identical messages: every struct/variant field spec is a bare
 * symbol or a 2-element proper (field type) list with a symbol name, and field names are unique case-insensitively.
 */
export function xaeValidateFields(fields: unknown, pfx: string, ctx: string, seen: XaeStrSet): boolean {
  if ((fields === null)) {
    return true;
  } else if ((!pairp(fields))) {
    return xaeRaise((pfx + ": malformed field list in " + ctx));
  } else {
    const sp = head(fields);
    if ((!(symbolp(sp) ||
      (pairp(sp) && symbolp(head(sp)) && pairp(tail(sp)) && (tail(tail(sp)) === null))))) {
      return xaeRaise((pfx + ": invalid field specification in " + ctx));
    } else {
      const fnm = stringDowncase(String((pairp(sp) ? head(sp) : sp)));
      if (seen.has(fnm)) {
        return xaeRaise((pfx + ": duplicate field name " + fnm + " in " + ctx));
      } else {
        return xaeValidateFields(tail(fields), pfx, ctx, mapPut(seen, fnm, true));
      }
    }
  }
}

/**
 * Mirrors the compiler's struct header checks: a struct may reuse neither an evaluated data type's name nor an earlier
 * struct's (the `__typ_decl:` prescan entries exist for every declaration, so evaluation-only markers are used).
 */
export function xaeChkStructRedecl(nstr: string, smap: unknown): boolean {
  if ((!(smap.get(stringToSymbol(("__dtype:" + nstr))) === null))) {
    return xaeRaise(("Struct error: type " + nstr + " conflicts with existing data type"));
  } else if ((!(smap.get(stringToSymbol(("__stype:" + nstr))) === null))) {
    return xaeRaise(("Struct error: duplicate struct type " + nstr));
  } else {
    return true;
  }
}

/** Evaluates (struct/defstruct ...), registering metadata and binding constructor, predicate, accessors, and updaters. */
export function xaeEvalDefstruct(args: unknown, genv: unknown): unknown {
  if ((!pairp(args))) {
    return xaeRaise("defstruct requires struct name");
  } else {
    const hinfo = xaeParseTypeHdr(head(args), "Struct error");
    const nstr = al_at(hinfo, 0n);
    const _dchk = xaeChkStructRedecl(nstr, xaeGenvStructs(genv));
    const _pchk = (al_truthy(xaeProperListP(args)) ? true : xaeRaise("Struct error: malformed struct form"));
    const ntparams = al_at(hinfo, 1n);
    const tparams = al_at(hinfo, 2n);
    const tpset = xaeTparamSet(tparams, new Map());
    const sname = stringToSymbol(nstr);
    const smap = xaeGenvStructs(genv);
    const smap0 = xaeSmapAddAllTparams(mapPut(smap, stringToSymbol(("__typ_decl:" + nstr)), ntparams), tparams);
    const r2 = tail(args);
    const rawFields = xaeDefstructRawFields(r2, tpset, smap0);
    const _fchk = xaeValidateFields(rawFields, "Struct error", nstr, new Map());
    const fields = xaeStripParamTypes(rawFields, "defstruct", smap0, tpset);
    const nf = xaeProperListLenLoop(fields, 0n);
    const pts = xaeFieldPts(rawFields, tpset, smap0);
    const rawi64 = ((ntparams === 0n) ? ((nf >= 1n) ? ((nf <= 6n) ? xaeAllI64PtsP(pts) : null) : null) : null);
    const cpts = (al_truthy(rawi64) ? xaeRawI64Pts(pts) : pts);
    const tag = stringToSymbol(("__struct_" + nstr));
    const mp = xaeSplitModPrefix(nstr);
    const mksym = stringToSymbol((head(mp) + "make-" + tail(mp)));
    const predsym = stringToSymbol((nstr + "-p"));
    const _rm = xaeChkReservedName(mksym);
    const _rp = xaeChkReservedName(predsym);
    const smap1 = mapPut(mapPut(smap0, sname, cons(tag, nf)), stringToSymbol(("__stype:" + nstr)), true);
    const g1 = xaeGenvWithStructs(genv, smap1);
    const g2 = xaeEnvDefineGlobal(mksym, xaeMakeCloT(fields, [cons(sym("__xae_b_vec"), cons([sym("quote"), tag], fields))], null, g1, String(mksym), null, null, null, xaeOptPts(cpts), null), g1);
    const g3 = xaeEnvDefineGlobal(predsym, xaeMakeClo([sym("v")], [
      [
        sym("and"),
        [sym("__xae_b_vecp"), sym("v")],
        [
          sym("and"),
          [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1n))],
          [sym("__xae_b_eq"), [sym("__xae_b_vec-ref"), sym("v"), 0n], [sym("quote"), tag]]
        ]
      ]
    ], null, g2, String(predsym)), g2);
    const g4 = xaeDefstructFieldsLoop(nstr, fields, 1n, g3, pts, cpts, rawi64);
    return [sname, g4];
  }
}

/** Computes the polynomial rolling hash over an ADT type name matching the compiler's variant tag base. */
export function xaeDataHashLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaeDataHashLoop(s, al_wrap((i + 1n)), n, al_mod(((acc * 31n) + al_at(s, i)), 100000n));
  }
}

/** Derives an ADT's deterministic integer base tag (1000 + hash*64) reserving a 64-tag slot per type. */
export function xaeDataBaseTag(tlow: unknown): unknown {
  const h = xaeDataHashLoop(tlow, 0n, al_len(tlow), 7n);
  return (1000n + (al_mod(h, 100000n) * 64n));
}

/** Defines variant-checked field accessor closures (V-f) for one ADT variant in global scope. */
export function xaeDataFieldsLoop(vlow: unknown, fields: unknown, idx: unknown, nf: unknown, vtag: unknown, genv: unknown, pts: unknown, tpt: unknown): unknown {
  if ((fields === null)) {
    return genv;
  } else {
    const fstr = stringDowncase(String(head(fields)));
    const accsym = stringToSymbol((vlow + "-" + fstr));
    const _ra = xaeChkReservedName(accsym);
    const chk = [
      sym("and"),
      [sym("__xae_b_vecp"), sym("v")],
      [
        sym("and"),
        [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1n))],
        [
          sym("and"),
          [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0n]],
          [sym("__xae_b_fx="), [sym("__xae_b_vec-ref"), sym("v"), 0n], vtag]
        ]
      ]
    ];
    const body = [
      sym("if"),
      chk,
      [sym("__xae_b_vec-ref"), sym("v"), idx],
      [sym("__xa_b_error"), (vlow + "-" + fstr + ": wrong variant")]
    ];
    const g1 = xaeEnvDefineGlobal(accsym, xaeMakeCloT([sym("v")], [body], null, genv, String(accsym), null, null, null, [tpt], head(pts)), genv);
    return xaeDataFieldsLoop(vlow, tail(fields), al_wrap((idx + 1n)), nf, vtag, g1, tail(pts), tpt);
  }
}

/**
 * Mirrors the compiler's per-variant `data` checks in declaration order (malformed variant list, 64-variant cap, variant
 * spec shape, reserved nil/t/_ names, field specs) with identical messages, before duplicate-variant checks.
 */
export function xaeDataPrecheckLoop(tstr: string, variants: unknown, k: bigint): boolean {
  if ((variants === null)) {
    return true;
  } else if ((!pairp(variants))) {
    return xaeRaise(("Data error: malformed data declaration in " + tstr));
  } else if ((k >= 64n)) {
    return xaeRaise(("Data error: too many variants (max 64) in " + tstr));
  } else {
    const v = head(variants);
    if ((!(symbolp(v) || (pairp(v) && al_truthy(xaeProperListP(v)) && symbolp(head(v)))))) {
      return xaeRaise(("Data error: invalid variant spec in " + tstr));
    } else {
      const vlow = stringDowncase(String((symbolp(v) ? v : head(v))));
      if ((al_equal(vlow, "nil") || al_equal(vlow, "t") || al_equal(vlow, "_"))) {
        return xaeRaise(("Data error: reserved variant name " + vlow));
      } else {
        xaeValidateFields((pairp(v) ? tail(v) : null), "Data error", (tstr + "/" + vlow), new Map());
        return xaeDataPrecheckLoop(tstr, tail(variants), al_wrap((k + 1n)));
      }
    }
  }
}

/** Validates ADT variant declarations up front (max 64 variants, unique names, valid field types) before mutating genv. */
export function xaeDataValidateLoop(tstr: unknown, variants: unknown, k: unknown, smap: unknown, seen: unknown, acc: unknown, tpset: unknown): unknown {
  if ((variants === null)) {
    return reverse(acc);
  } else if ((!pairp(variants))) {
    return xaeRaise("data: malformed variant list");
  } else if ((k >= 64n)) {
    return xaeRaise(("Data error: too many variants (max 64) in " + tstr));
  } else {
    const v = head(variants);
    if ((!(symbolp(v) || (pairp(v) && symbolp(head(v)))))) {
      return xaeRaise(("data: malformed variant " + xaeFormatSexp(v)));
    } else {
      const vsymRaw = (symbolp(v) ? v : head(v));
      const vlow = stringDowncase(String(vsymRaw));
      const vsym = stringToSymbol(vlow);
      if ((seen.has(vlow) || (!(smap.get(vsym) === null)))) {
        return xaeRaise(("Data error: duplicate variant name " + vlow));
      } else {
        const rawFields = (pairp(v) ? tail(v) : null);
        const fields = xaeStripParamTypes(rawFields, "data", smap, tpset);
        return xaeDataValidateLoop(tstr, tail(variants), al_wrap((k + 1n)), smap, mapPut(seen, vlow, true), cons([vsym, fields, xaeFieldPts(rawFields, tpset, smap)], acc), tpset);
      }
    }
  }
}

/** Registers each validated ADT variant tag and defines its constructor, variant predicate, and field accessors. */
export function xaeDataCommitLoop(vspecs: unknown, baseTag: unknown, k: unknown, genv: unknown, aritiesRev: unknown, tpt: unknown): unknown {
  if ((vspecs === null)) {
    return [reverse(aritiesRev), genv];
  } else {
    const spec = head(vspecs);
    const vsymRaw = al_at(spec, 0n);
    const vlow = stringDowncase(String(vsymRaw));
    const vsym = stringToSymbol(vlow);
    const fields = al_at(spec, 1n);
    const fpts = al_at(spec, 2n);
    const nf = xaeProperListLenLoop(fields, 0n);
    const vtag = (baseTag + k);
    const vpredsym = stringToSymbol((vlow + "-p"));
    const _rv = xaeChkReservedName(vsym);
    const _rp = xaeChkReservedName(vpredsym);
    const g1 = xaeGenvWithStructs(genv, mapPut(xaeGenvStructs(genv), vsym, cons(vtag, nf)));
    const g2 = xaeEnvDefineGlobal(vsym, xaeMakeCloT(fields, [cons(sym("__xae_b_vec"), cons(vtag, fields))], null, g1, vlow, null, null, null, xaeOptPts(fpts), null), g1);
    const g3 = xaeEnvDefineGlobal(vpredsym, xaeMakeClo([sym("v")], [
      [
        sym("and"),
        [sym("__xae_b_vecp"), sym("v")],
        [
          sym("and"),
          [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1n))],
          [
            sym("and"),
            [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0n]],
            [sym("__xae_b_fx="), [sym("__xae_b_vec-ref"), sym("v"), 0n], vtag]
          ]
        ]
      ]
    ], null, g2, String(vpredsym)), g2);
    const g4 = xaeDataFieldsLoop(vlow, fields, 1n, nf, vtag, g3, fpts, tpt);
    return xaeDataCommitLoop(tail(vspecs), baseTag, al_wrap((k + 1n)), g4, cons(nf, aritiesRev), tpt);
  }
}

/** Evaluates (data ...), checking duplicate/hash-collision tags and defining the type predicate plus all variants. */
export function xaeEvalData(args: unknown, genv: unknown): unknown {
  if ((!pairp(args))) {
    return xaeRaise("data requires type name");
  } else {
    const hinfo = xaeParseTypeHdr(head(args), "Data error");
    const tlow = al_at(hinfo, 0n);
    const ntparams = al_at(hinfo, 1n);
    const tname = stringToSymbol(tlow);
    const baseTag = xaeDataBaseTag(tlow);
    const bkey = stringToSymbol(("__data_base:" + String(baseTag)));
    const smap = xaeGenvStructs(genv);
    const bhit = smap.get(bkey);
    if ((!(bhit === null))) {
      if (al_equal(bhit, tlow)) {
        return xaeRaise(("Data error: duplicate data type " + tlow));
      } else {
        return xaeRaise(("Data error: tag hash collision for " + tlow));
      }
    } else {
      const _sclash = (
        (smap.get(stringToSymbol(("__stype:" + tlow))) === null)
          ? true
          : xaeRaise(("Data error: type " + tlow + " conflicts with existing struct type"))
      );
      const tpredsym = stringToSymbol((tlow + "-p"));
      const _rtp = xaeChkReservedName(tpredsym);
      const smap0 = xaeSmapAddAllTparams(mapPut(smap, stringToSymbol(("__typ_decl:" + tlow)), ntparams), al_at(hinfo, 2n));
      const _vchk = xaeDataPrecheckLoop(tlow, tail(args), 0n);
      const vspecs = xaeDataValidateLoop(tlow, tail(args), 0n, smap0, new Map(), null, xaeTparamSet(al_at(hinfo, 2n), new Map()));
      const g1 = xaeGenvWithStructs(genv, mapPut(mapPut(smap0, bkey, tlow), stringToSymbol(("__dtype:" + tlow)), cons(baseTag, xaeProperListLenLoop(vspecs, 0n))));
      const [arities, g2] = xaeDataCommitLoop(vspecs, baseTag, 0n, g1, null, xaeStructPt(tlow));
      const nv = xaeProperListLenLoop(arities, 0n);
      const g3 = (
        (nv === 0n)
          ? xaeEnvDefineGlobal(tpredsym, xaeMakeClo([sym("v")], [null], null, g2, String(tpredsym)), g2)
          : (() => {
            const avec = vec(...arities);
            return xaeEnvDefineGlobal(tpredsym, xaeMakeClo([sym("v")], [
              [
                sym("and"),
                [sym("__xae_b_vecp"), sym("v")],
                [
                  sym("and"),
                  [sym("__xae_b_fx>="), [sym("__xae_b_vec-len"), sym("v")], 1n],
                  [
                    sym("and"),
                    [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0n]],
                    [
                      sym("let"),
                      [[sym("idx"), [sym("__xae_b_fx-"), [sym("__xae_b_vec-ref"), sym("v"), 0n], baseTag]]],
                      [
                        sym("and"),
                        [sym("__xae_b_fx>="), sym("idx"), 0n],
                        [
                          sym("and"),
                          [sym("__xae_b_fx<"), sym("idx"), nv],
                          [
                            sym("__xae_b_fx="),
                            [sym("__xae_b_vec-len"), sym("v")],
                            [sym("__xae_b_fx+"), [sym("__xae_b_vec-ref"), [sym("quote"), avec], sym("idx")], 1n]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ], null, g2, String(tpredsym)), g2);
          })()
      );
      return [tname, g3];
    }
  }
}

/** Evaluates a (type Alias Target) or (type (Alias T ...) Target) declaration as a no-op returning nil after validation. */
export function xaeEvalType(args: unknown, genv: unknown): unknown {
  if ((!(xaeProperListLenLoop(args, 0n) === 2n))) {
    return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
  } else {
    const hinfo = xaeParseTypeAliasHdr(head(args));
    const aname = al_at(hinfo, 0n);
    const ntparams = al_at(hinfo, 1n);
    const tparams = al_at(hinfo, 2n);
    const rhs = head(tail(args));
    const smap = xaeGenvStructs(genv);
    const prev = xaeLookupAlias(aname, smap);
    const decl = xaeLookupTdeclArity(aname, smap);
    if (((!(prev === null)) && al_equal(al_at(prev, 0n), tparams) && al_equal(al_at(prev, 1n), rhs))) {
      return [null, genv];
    } else if ((!(prev === null))) {
      return xaeRaise(("Type error: duplicate type alias " + aname));
    } else if ((!(decl === null))) {
      return xaeRaise(("Type error: duplicate type definition " + aname));
    } else {
      const smap1 = mapPut(mapPut(smap, stringToSymbol(("__typ_decl:" + aname)), ntparams), stringToSymbol(("__typ_alias:" + aname)), [tparams, rhs]);
      const _cyc = xaeAliasCheckDfs(aname, new Map(), new Map(), smap1);
      const _val = xaeValidateAndExpandType(rhs, smap1, xaeTparamSet(tparams, new Map()));
      return [null, xaeGenvWithStructs(genv, smap1)];
    }
  }
}

/** Parses recv-match clauses and optional trailing ((:after ms) body...) timeout arm. */
export function xaeParseRecvClausesLoop(clauses: unknown, seenAfter: unknown, pcls: unknown, afterSpec: unknown): unknown {
  if ((clauses === null)) {
    if (((pcls === null) && (seenAfter === null))) {
      return xaeRaise("recv-match: expected at least one clause");
    } else {
      return [reverse(pcls), seenAfter, afterSpec];
    }
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xaeRaise("recv-match: invalid clause");
    } else if (al_truthy(seenAfter)) {
      return xaeRaise("recv-match: :after clause must be last");
    } else {
      const c0 = head(cl);
      if ((symbolp(c0) && al_equal(stringDowncase(String(c0)), ":after"))) {
        return xaeRaise("recv-match: :after clause must be ((:after timeout-ms) body...)");
      } else if ((pairp(c0) && symbolp(head(c0)) && al_equal(stringDowncase(String(head(c0))), ":after"))) {
        if (((!pairp(tail(c0))) || (!(tail(tail(c0)) === null)))) {
          return xaeRaise("recv-match: :after expects 1 timeout expression");
        } else {
          return xaeParseRecvClausesLoop(tail(clauses), true, pcls, cons(head(tail(c0)), tail(cl)));
        }
      } else {
        const sc = xaeSplitMatchClause(cl);
        return xaeParseRecvClausesLoop(tail(clauses), null, cons(sc, pcls), afterSpec);
      }
    }
  }
}

/** Detects whether any recv-match arm mentions an ADT variant to apply ADT pattern rules. */
export function xaeRecvMatchAdtP(pcls: unknown, smap: unknown): unknown {
  if ((pcls === null)) {
    return null;
  } else {
    const pat = al_at(head(pcls), 0n);
    if (al_truthy(xaeIsAdtMatchP([[pat]], smap))) {
      return true;
    } else {
      return xaeRecvMatchAdtP(tail(pcls), smap);
    }
  }
}

/** Checks all parsed recv-match clauses up front for duplicate pattern binders and asymmetric or-patterns. */
export function xaeRecvCheckPcls(pcls: unknown, genv: unknown, isAdt: unknown): unknown {
  if ((pcls === null)) {
    return true;
  } else {
    const npat = xaeNormTopPat(al_at(head(pcls), 0n), isAdt);
    xaePatCheckDups(npat, genv, new Map());
    xaePatCheckOrs(npat, genv);
    return xaeRecvCheckPcls(tail(pcls), genv, isAdt);
  }
}

/**
 * Walks the post-guard stash `cur` against the pre-guard FIFO envelopes `sf` (which end at the peeked envelope
 * `menv`) by envelope identity, returning `(sk-rev tail stolen)`: survivors of the skipped prefix stay tested.
 */
export function xaeRecvReconcilePrefix(sf: unknown, cur: unknown, menv: unknown, nsk: unknown): unknown {
  if ((pairp(cur) && (!(al_eq(head(sf), menv))))) {
    if (al_eq(head(cur), head(sf))) {
      return xaeRecvReconcilePrefix(tail(sf), tail(cur), menv, cons(head(cur), nsk));
    } else {
      return xaeRecvReconcilePrefix(tail(sf), cur, menv, nsk);
    }
  } else if ((pairp(cur) && al_eq(head(cur), menv))) {
    return [nsk, tail(cur), null];
  } else {
    return [nsk, cur, true];
  }
}

/**
 * Reconciles the post-guard host stash against the installed `saved` envelope list (O(1) when untouched), so
 * duplicate `eq`/`equal` messages are never confused across nested receives, rebuilds or unwinds.
 */
export function xaeRecvReconcile(post: unknown, saved: unknown, menv: unknown, skRev: unknown, q: unknown): unknown {
  if (al_eq(post, saved)) {
    return [skRev, q, null];
  } else {
    return xaeRecvReconcilePrefix(saved, post, menv, null);
  }
}

/**
 * Tries recv-match arms and their :when guards against one message (envelope `menv`) using unboxed depth `d`,
 * preserving the host TLS[65480] FIFO envelope stash across guard unwinds and threading genv updates.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRecvMatchFirstArmD(pcls: unknown, msg: unknown, menv: unknown, lenv: unknown, genv: unknown, isAdt: unknown, skRev: unknown, q: unknown, q0ok: unknown, d: bigint): unknown {
  if ((pcls === null)) {
    return [null, genv, skRev, q, null, q0ok];
  } else {
    const sc = head(pcls);
    const pat = al_at(sc, 0n);
    const hasg = al_at(sc, 1n);
    const guard = al_at(sc, 2n);
    const body = al_at(sc, 3n);
    const res = xaeMatchPat(xaeNormTopPat(pat, isAdt), msg, lenv, genv);
    if ((res === null)) {
      return xaeRecvMatchFirstArmD(tail(pcls), msg, menv, lenv, genv, isAdt, skRev, q, q0ok, d);
    } else if ((!al_truthy(hasg))) {
      return [cons(tail(res), body), genv, skRev, q, null, q0ok];
    } else {
      const saved = xaeRevAppend(skRev, cons(menv, q));
      __xa_recv_stash_put(saved);
      const [gv, ng] = xaeEvalNtD(guard, tail(res), genv, d);
      const post = __xa_recv_stash_take();
      const nq0ok = (al_eq(post, saved) ? q0ok : null);
      const [nsk, nq, stolen] = xaeRecvReconcile(post, saved, menv, skRev, q);
      if (al_truthy(gv)) {
        return [cons(tail(res), body), ng, nsk, nq, stolen, nq0ok];
      } else if (al_truthy(stolen)) {
        return [null, ng, nsk, nq, true, nq0ok];
      } else {
        return xaeRecvMatchFirstArmD(tail(pcls), msg, menv, lenv, ng, isAdt, nsk, nq, nq0ok, d);
      }
    }
  }
}

/**
 * Scans host TLS[65480] stashed envelopes, then newly arriving mailbox messages (enveloped on arrival), with depth
 * `d`, reusing the untouched incoming stash list on MPSC matches and keeping FIFO order across guard unwinds.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRecvMatchLoopD(pcls: unknown, isAdt: unknown, deadline: unknown, q: unknown, skRev: unknown, q0st: unknown, hasAfter: unknown, abody: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  const q0 = head(q0st);
  const q0ok = tail(q0st);
  if (pairp(q)) {
    const menv = head(q);
    const msg = head(menv);
    const nq = tail(q);
    const [hit, ng, nsk, nq2, stolen, nq0ok] = xaeRecvMatchFirstArmD(pcls, msg, menv, lenv, genv, isAdt, skRev, nq, q0ok, d);
    if (al_truthy(hit)) {
      __xa_recv_stash_put(xaeRevAppend(nsk, nq2));
      if ((tail(hit) === null)) {
        return [null, ng];
      } else {
        return xaeEvalSeqD(tail(hit), head(hit), ng, d);
      }
    } else {
      const nq0st = (al_eq(nq0ok, q0ok) ? q0st : cons(q0, nq0ok));
      return xaeRecvMatchLoopD(pcls, isAdt, deadline, nq2, (al_truthy(stolen) ? nsk : cons(menv, nsk)), nq0st, hasAfter, abody, lenv, ng, d);
    }
  } else {
    const [got, ng1] = xaeRecvMboxUntil(deadline, genv);
    if ((got === null)) {
      __xa_recv_stash_put((al_truthy(q0ok) ? q0 : ((skRev === null) ? null : reverse(skRev))));
      if ((abody === null)) {
        return [null, ng1];
      } else {
        return xaeEvalSeqD(abody, lenv, ng1, d);
      }
    } else {
      const msg = tail(got);
      const menv = cons(msg, null);
      const [hit, ng2, nsk, nq2, stolen, nq0ok] = xaeRecvMatchFirstArmD(pcls, msg, menv, lenv, ng1, isAdt, skRev, null, q0ok, d);
      if (al_truthy(hit)) {
        __xa_recv_stash_put((al_truthy(nq0ok) ? q0 : xaeRevAppend(nsk, nq2)));
        if ((tail(hit) === null)) {
          return [null, ng2];
        } else {
          return xaeEvalSeqD(tail(hit), head(hit), ng2, d);
        }
      } else {
        const nq0st = ((q0ok === null) ? q0st : cons(q0, null));
        return xaeRecvMatchLoopD(pcls, isAdt, deadline, nq2, (al_truthy(stolen) ? nsk : cons(menv, nsk)), nq0st, hasAfter, abody, lenv, ng2, d);
      }
    }
  }
}

/**
 * Evaluates selective actor receive (recv-match ...) with explicit depth `d`, host TLS[65480] stash
 * preservation across unwinds, fixnum :after timeout parity, and TCO for arm bodies.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalRecvMatchD(clauses: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  const parsed = xaeParseRecvClausesLoop(clauses, null, null, null);
  const pcls = al_at(parsed, 0n);
  const hasAfter = al_at(parsed, 1n);
  const aspec = al_at(parsed, 2n);
  const isAdt = xaeRecvMatchAdtP(pcls, xaeGenvStructs(genv));
  xaeRecvCheckPcls(pcls, genv, isAdt);
  const [ams, ng1] = (
  al_truthy(hasAfter)
    ? (() => {
      const [av, ng0] = xaeEvalNtD(head(aspec), lenv, genv, d);
      const iv = xaeExpectInt(av, "recv-match :after");
      if (al_truthy(xaeFix61p(iv))) {
        return [iv, ng0];
      } else {
        return xaeRaise("Expected integer");
      }
    })()
    : [-1n, genv]
);
  const deadline = ((!al_truthy(hasAfter)) ? -1n : ((ams <= 0n) ? 0n : (() => {
    const cms = ((ams > 1000000000n) ? 1000000000n : ams);
    return (sysTimeNs() + (cms * 1000000n));
  })()));
  const abody = (al_truthy(hasAfter) ? tail(aspec) : null);
  const q = __xa_recv_stash_take();
  return xaeRecvMatchLoopD(pcls, isAdt, deadline, q, null, cons(q, true), hasAfter, abody, lenv, ng1, d);
}

/** Evaluates selective actor receive (recv-match ...) with pattern guards, mailbox stashing, and bounded timeouts. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalRecvMatch(clauses: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalRecvMatchD(clauses, lenv, genv, xaeGenvDepth(genv));
}

/** Recognizes unshadowable control/effectful builtins that module macro templates shield via __xa_b_* aliases. */
export function xaeMtpShieldedBiP(nm: string): boolean {
  return (
    al_bool((stringFind(nm, "|", 0n) < 0n)) &&
    al_bool((stringFind(
      "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
      ("|" + (nm + "|")),
      0n
    ) >= 0n))
  );
}

/** Extracts the canonical builtin name from a shielded __xa_b_* alias string, or nil when not a shielded alias. */
export function xaeShieldedBiAliasName(s: string): unknown {
  if (((al_len(s) > 7n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) === 95n))) {
    const low = stringDowncase(s);
    if (al_equal(al_sub(low, 0n, 7n), "__xa_b_")) {
      const bn = al_sub(low, 7n, al_len(low));
      if (al_truthy(xaeMtpShieldedBiP(bn))) {
        return bn;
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

/** Standard symbol-head function call path (used when a hot builtin is shadowed, redefined, or called with non-fast arity). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalCallSlow(hd: unknown, args: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  const bn = xaeShieldedBiAliasName(String(hd));
  if (al_truthy(bn)) {
    if (((!(al_equal(bn, "error"))) && al_truthy(xaeGenvPureP(genv)))) {
      return xaeRaise(("Undefined variable: " + String(hd)));
    } else {
      const [argVals, ng1] = xaeEvalArgsD(args, lenv, genv, d);
      return xaeDispatchBuiltinD(stringToSymbol(bn), argVals, ng1, d);
    }
  } else {
    const fn = xaeEnvLookup(hd, lenv, genv);
    const [argVals, ng1] = xaeEvalArgsD(args, lenv, genv, d);
    return xaeApplyTailD(fn, argVals, ng1, d);
  }
}

/** Returns t iff hot builtin symbol hd has neither been globally redefined nor lexically shadowed in lenv. */
export function xaeHotUnshadowedP(hd: string, lenv: XaeLenv, genv: readonly unknown[]): boolean {
  return (al_bool((xaeGenvHotRedef(genv) === 0n)) && al_bool((xaeLenvFind(hd, lenv) === null)));
}

/** Dispatches Alien special forms via O(1) `case` with explicit unboxed depth `d`, preserving Wave 1+2 typing and direct unshadowed hot-builtin fast paths. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSpecialD(hd: unknown, args: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  switch (hd) {
    case sym("if"):
    {
      if (((!pairp(args)) ||
        (!pairp(tail(args))) ||
        (pairp(tail(tail(args))) && (!(tail(tail(tail(args))) === null))))) {
        return xaeRaise("Malformed if");
      } else {
        const [cv, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        if (al_truthy(cv)) {
          return xaeEvalRawD(head(tail(args)), lenv, ng1, d);
        } else {
          const rest2 = tail(tail(args));
          if (pairp(rest2)) {
            return xaeEvalRawD(head(rest2), lenv, ng1, d);
          } else {
            return [null, ng1];
          }
        }
      }
    }
    case sym("="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [al_bool((a === b)), ng2];
        } else {
          return [xaeBNumEq([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("-"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("-"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [(a - b), ng2];
        } else {
          return [xaeBSub([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("+"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("+"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [(a + b), ng2];
        } else {
          return [xaeBAdd([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("*"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("*"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [(a * b), ng2];
        } else {
          return [xaeBMul([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("<"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("<"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [al_bool((a < b)), ng2];
        } else {
          return [xaeBLt([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym(">"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym(">"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [al_bool((a > b)), ng2];
        } else {
          return [xaeBGt([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("<="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("<="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [al_bool((a <= b)), ng2];
        } else {
          return [xaeBLe([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym(">="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym(">="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && numberp(b))) {
          return [al_bool((a >= b)), ng2];
        } else {
          return [xaeBGe([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("cons"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("cons"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        return [cons(a, b), ng2];
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("car"):
    {
      if ((pairp(args) && (tail(args) === null) && al_truthy(xaeHotUnshadowedP(sym("car"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        return [xaeSafeCar(a, "car"), ng1];
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("cdr"):
    {
      if ((pairp(args) && (tail(args) === null) && al_truthy(xaeHotUnshadowedP(sym("cdr"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        return [xaeSafeCdr(a, "cdr"), ng1];
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("list"):
    {
      if (al_truthy(xaeHotUnshadowedP(sym("list"), lenv, genv))) {
        return xaeEvalArgsD(args, lenv, genv, d);
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("null"):
    case sym("not"):
    {
      if ((pairp(args) && (tail(args) === null) && al_truthy(xaeHotUnshadowedP(hd, lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        return [al_bool((a === null)), ng1];
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("eq"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("eq"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        return [al_eq(a, b), ng2];
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("funcall"):
    {
      if ((pairp(args) && al_truthy(xaeHotUnshadowedP(sym("funcall"), lenv, genv)))) {
        const [fn, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [avals, ng2] = xaeEvalArgsD(tail(args), lenv, ng1, d);
        return xaeApplyTailD(fn, avals, ng2, d);
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("apply"):
    {
      if ((pairp(args) && pairp(tail(args)) && al_truthy(xaeHotUnshadowedP(sym("apply"), lenv, genv)))) {
        if ((tail(tail(args)) === null)) {
          const [fn, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
          const [lastL, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
          const _tot = xaeWalkApplyTail(lastL, 0n, fn);
          return xaeApplyTailD(fn, lastL, ng2, d);
        } else {
          const [fn, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
          const [restVals, ng2] = xaeEvalArgsD(tail(args), lenv, ng1, d);
          return xaeApplyTailD(fn, xaeFlattenApplyArgs(fn, restVals, null, 0n), ng2, d);
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("f64+"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("f64+"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((f64p(a) && f64p(b))) {
          return [(a + b), ng2];
        } else {
          return [xaeBF64Add([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("f64-"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("f64-"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((f64p(a) && f64p(b))) {
          return [(a - b), ng2];
        } else {
          return [xaeBF64Sub([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx+"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx+"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_wrap((a + b)), ng2];
        } else {
          return [xaeBFxAdd([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx-"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx-"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_wrap((a - b)), ng2];
        } else {
          return [xaeBFxSub([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_bool((a === b)), ng2];
        } else {
          return [xaeBFxEq([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx<"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx<"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_bool((a < b)), ng2];
        } else {
          return [xaeBFxLt([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx>"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx>"), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_bool((a > b)), ng2];
        } else {
          return [xaeBFxGt([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx<="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx<="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_bool((a <= b)), ng2];
        } else {
          return [xaeBFxLe([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("fx>="):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        al_truthy(xaeHotUnshadowedP(sym("fx>="), lenv, genv)))) {
        const [a, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const [b, ng2] = xaeEvalNtD(head(tail(args)), lenv, ng1, d);
        if ((numberp(a) && al_truthy(xaeFix61p(a)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
          return [al_bool((a >= b)), ng2];
        } else {
          return [xaeBFxGe([a, b], ng2), ng2];
        }
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    case sym("quote"):
    {
      if ((pairp(args) && (tail(args) === null))) {
        return [head(args), genv];
      } else {
        return xaeRaise("quote expects 1 arg");
      }
    }
    case sym("let"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))))) {
        return xaeRaise("Malformed let");
      } else {
        const bnds = head(args);
        if ((pairp(bnds) &&
          (tail(bnds) === null) &&
          pairp(head(bnds)) &&
          symbolp(head(head(bnds))) &&
          pairp(tail(head(bnds))) &&
          (tail(tail(head(bnds))) === null))) {
          const b = head(bnds);
          const [v, ng1] = xaeEvalNtD(head(tail(b)), lenv, genv, d);
          return xaeEvalSeqD(tail(args), cons(cons(head(b), v), lenv), ng1, d);
        } else {
          const [bodyEnv, ng1] = xaeEvalLetBndsD(bnds, lenv, genv, d, lenv, null, "let");
          return xaeEvalSeqD(tail(args), bodyEnv, ng1, d);
        }
      }
    }
    case sym("par-let"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))))) {
        return xaeRaise("Malformed par-let");
      } else {
        const [bodyEnv, ng1] = xaeEvalParLetBndsD(head(args), lenv, genv, d);
        return xaeEvalSeqD(tail(args), bodyEnv, ng1, d);
      }
    }
    case sym("values"):
    {
      const [vals, ng1] = xaeEvalArgsD(args, lenv, genv, d);
      if ((vals === null)) {
        return [null, ng1];
      } else if ((tail(vals) === null)) {
        return [head(vals), ng1];
      } else {
        return [cons(xaeMvSentinel, vals), ng1];
      }
    }
    case sym("mv-let"):
    case sym("bind"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))) || (!pairp(tail(tail(args)))))) {
        return xaeRaise("mv-let requires vars, producer, and body");
      } else {
        const vars = (() => {
          xaeRejectTypedBinders(head(args));
          return xaeStripParamTypes(head(args), "mv-let", xaeGenvStructs(genv), new Map());
        })();
        const prodE = head(tail(args));
        const body = tail(tail(args));
        const [prod, ng1] = xaeEvalNtRawD(prodE, lenv, genv, d);
        const mvals = (al_truthy(xaeMvp(prod)) ? tail(prod) : [prod]);
        const nlenv = xaeBindMvVars(vars, mvals, lenv);
        return xaeEvalSeqD(body, nlenv, ng1, d);
      }
    }
    case sym("progn"):
    {
      return xaeEvalSeqD(args, lenv, genv, d);
    }
    case sym("with-arena"):
    {
      return xaeEvalWithArenaD(args, lenv, genv, d);
    }
    case sym("and"):
    {
      return xaeEvalAndD(args, lenv, genv, d);
    }
    case sym("or"):
    {
      return xaeEvalOrD(args, lenv, genv, d);
    }
    case sym("cond"):
    {
      return xaeEvalCondClausesD(args, lenv, genv, d);
    }
    case sym("case"):
    {
      if ((!pairp(args))) {
        return xaeRaise("case requires a key expression");
      } else {
        const [kv, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        return xaeEvalCaseClausesD(kv, tail(args), lenv, ng1, d);
      }
    }
    case sym("lambda"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))))) {
        return xaeRaise("lambda requires params and body");
      } else {
        const _tb = xaeRejectTypedBinders(head(args));
        const pinfo = xaeParseParamsWithReqs(head(args), "lambda", xaeGenvStructs(genv), new Map());
        const params = head(pinfo);
        const preqs = tail(pinfo);
        const body = tail(args);
        return [xaeMakeCloCd(params, body, lenv, genv, "<lambda>", preqs, null, null), genv];
      }
    }
    case sym("let*"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))))) {
        return xaeRaise("let* requires bindings and body");
      } else {
        const [nlenv, ng1] = xaeEvalLetstarBndsD(head(args), lenv, genv, d);
        return xaeEvalSeqD(tail(args), nlenv, ng1, d);
      }
    }
    case sym("future"):
    {
      if ((pairp(args) && (tail(args) === null))) {
        const fc = xaeGenvFcache(genv);
        const fid = head(fc);
        const ng = xaeGenvWithFcache(genv, cons(al_wrap((fid + 1n)), tail(fc)));
        return [xaeMakeFutureId(fid, xaeMakeClo(null, [head(args)], lenv, genv, "<future>")), ng];
      } else {
        return xaeRaise("future expects 1 arg");
      }
    }
    case sym("quasiquote"):
    {
      if ((pairp(args) && (tail(args) === null))) {
        const gSync = xaeSyncDepth(genv, d);
        const [v, ng1] = xaeEvalQq(head(args), 0n, lenv, gSync);
        return [v, xaeUnsyncDepth(genv, gSync, ng1)];
      } else {
        return xaeRaise("quasiquote expects 1 arg");
      }
    }
    case sym("unquote"):
    {
      return xaeRaise("unquote (,) outside quasiquote");
    }
    case sym("unquote-splicing"):
    {
      return xaeRaise("unquote-splicing (,@) outside quasiquote");
    }
    case sym("->>"):
    {
      if (((!pairp(args)) || (!al_truthy(xaeProperListP(args))))) {
        return xaeRaise("Syntax error: ->> requires at least 1 argument");
      } else if ((tail(args) === null)) {
        return xaeEvalRawD(head(args), lenv, genv, d);
      } else {
        const _chk = xaeThreadValidateSteps(tail(args));
        const [v0, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        return xaeEvalThreadStepsD(tail(args), v0, lenv, ng1, d);
      }
    }
    case sym("defvar"):
    case sym("setq"):
    case sym("while"):
    {
      return xaeRaise(("Pure error: Alien is strictly pure; " + String(hd) + " is not supported"));
    }
    case sym("catch-return"):
    {
      const gSync = xaeSyncDepth(genv, d);
      const [v, ng1] = xaeEvalCatch(args, lenv, gSync);
      return [v, xaeUnsyncDepth(genv, gSync, ng1)];
    }
    case sym("return-val"):
    {
      const gSync = xaeSyncDepth(genv, d);
      const [v, ng1] = (pairp(args) ? xaeEvalRaw(head(args), lenv, gSync) : [null, gSync]);
      if (al_truthy(xaeGenvBarrier(ng1))) {
        return xaeRaise("return-val outside catch-return");
      } else {
        throw [xaeRetSentinel, v, ng1];
      }
    }
    case sym("defun"):
    case sym("defun-local"):
    case sym("def"):
    case sym("def-"):
    {
      if (((!pairp(args)) || (!pairp(tail(args))) || (!pairp(tail(tail(args)))))) {
        return xaeRaise("defun requires name, params, and body");
      } else {
        const hinfo = xaeParseFnHdr(head(args));
        const fname = al_at(hinfo, 0n);
        const _reserved = xaeChkReservedName(fname);
        const smap = xaeGenvStructs(genv);
        const tpset = (
          (al_at(hinfo, 1n) === null)
            ? al_map_get_or(smap, sym("__all_tparams"), new Map())
            : al_at(hinfo, 2n)
        );
        const pinfo = xaeParseParamsWithReqs(head(tail(args)), "defun", smap, tpset);
        const params = head(pinfo);
        const preqs = tail(pinfo);
        const after = tail(tail(args));
        const hasRet = (pairp(after) && (symbolp(head(after)) && al_equal(stringDowncase(String(head(after))), "->")));
        const rawret = (
          al_truthy(hasRet)
            ? (
              (pairp(tail(after)) && pairp(tail(tail(after))))
                ? head(tail(after))
                : xaeRaise("defun -> requires return type and body")
            )
            : null
        );
        const rpair = (al_truthy(hasRet) ? xaeSplitRetRefinement(rawret, smap, tpset) : cons(null, null));
        const _retchk = (al_truthy(hasRet) ? xaeValidateAndExpandType(head(rpair), smap, tpset) : true);
        const rpred = tail(rpair);
        const after1 = (al_truthy(hasRet) ? tail(tail(after)) : after);
        const rem = xaeSplitDefunCap(after1);
        const cinfo = xaeSplitContractsLoop(rem, null, null, null);
        const reqs = append(preqs, al_at(cinfo, 0n));
        const ens0 = al_at(cinfo, 1n);
        const ens = ((rpred === null) ? ens0 : cons(rpred, ens0));
        const decs = al_at(cinfo, 2n);
        const body = al_at(cinfo, 3n);
        const _bchk = xaeValidateExprsTypes(body, smap, tpset);
        const _qchk = xaeValidateExprsTypes(reqs, smap, tpset);
        const _echk = xaeValidateExprsTypes(ens, smap, tpset);
        const _dchk = xaeValidateExprsTypes(decs, smap, tpset);
        const clo = xaeMakeCloT(params, body, lenv, genv, String(fname), reqs, ens, decs, xaeOptPts(xaeParamsPtypes(head(tail(args)), tpset, smap)), (al_truthy(hasRet) ? xaeRetMarker(head(rpair), tpset, smap) : null));
        const ng = xaeEnvDefineGlobal(fname, clo, genv);
        return [fname, ng];
      }
    }
    case sym("export"):
    {
      xaeCheckSymList(args, "export");
      return [null, genv];
    }
    case sym("defstruct"):
    case sym("struct"):
    {
      return xaeEvalDefstruct(args, genv);
    }
    case sym("data"):
    {
      return xaeEvalData(args, genv);
    }
    case sym("match"):
    {
      if ((!pairp(args))) {
        return xaeRaise("match requires a scrutinee expression");
      } else {
        const [scrut, ng1] = xaeEvalNtD(head(args), lenv, genv, d);
        const cls = tail(args);
        const isAdt = xaeIsAdtMatchP(cls, xaeGenvStructs(ng1));
        xaeValidateMatchClauses(cls, ng1, isAdt);
        return xaeEvalMatchClausesD(scrut, cls, lenv, ng1, isAdt, d);
      }
    }
    case sym("recv-match"):
    {
      return xaeEvalRecvMatchD(args, lenv, genv, d);
    }
    case sym("module"):
    {
      return xaeRaise("Module error: module must be at top level");
    }
    case sym("import"):
    {
      return xaeRaise("Module error: import must be at top level");
    }
    case sym("__xa_vec_lit"):
    {
      return [vec(...args), genv];
    }
    case sym("__xae_b_vec"):
    case sym("__xae_b_vecp"):
    case sym("__xae_b_vec-len"):
    case sym("__xae_b_vec-ref"):
    case sym("__xae_b_vec-set"):
    case sym("__xae_b_eq"):
    case sym("__xae_b_fx="):
    case sym("__xae_b_fx>="):
    case sym("__xae_b_fx<"):
    case sym("__xae_b_fx-"):
    case sym("__xae_b_fx+"):
    case sym("__xae_b_numberp"):
    {
      const [argVals, ng1] = xaeEvalArgsD(args, lenv, genv, d);
      const s = String(hd);
      return xaeDispatchBuiltinD(stringToSymbol(al_sub(s, 8n, al_len(s))), argVals, ng1, d);
    }
    case sym("fxshl"):
    case sym("fxshr"):
    {
      if ((pairp(args) &&
        pairp(tail(args)) &&
        (tail(tail(args)) === null) &&
        numberp(head(tail(args))) &&
        (!al_truthy(xaeFix61p(head(tail(args))))))) {
        return xaeEvalRawD([hd, head(args), al_mod(head(tail(args)), 64n)], lenv, genv, d);
      } else {
        return xaeEvalCallSlow(hd, args, lenv, genv, d);
      }
    }
    default:
    {
      return xaeEvalCallSlow(hd, args, lenv, genv, d);
    }
  }
}

/** Short-circuiting logical conjunction threading unboxed depth `d` and preserving tail position on the final form. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalAndD(args: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((args === null)) {
    return [true, genv];
  } else if ((tail(args) === null)) {
    return xaeEvalRawD(head(args), lenv, genv, d);
  } else {
    const [v, ng] = xaeEvalNtD(head(args), lenv, genv, d);
    if ((v === null)) {
      return [null, ng];
    } else {
      return xaeEvalAndD(tail(args), lenv, ng, d);
    }
  }
}

/** Short-circuiting logical disjunction threading unboxed depth `d` and preserving tail position on the final form. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalOrD(args: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((args === null)) {
    return [null, genv];
  } else if ((tail(args) === null)) {
    return xaeEvalRawD(head(args), lenv, genv, d);
  } else {
    const [v, ng] = xaeEvalNtD(head(args), lenv, genv, d);
    if (al_truthy(v)) {
      return [v, ng];
    } else {
      return xaeEvalOrD(tail(args), lenv, ng, d);
    }
  }
}

/** Evaluates cond clauses sequentially with explicit unboxed depth `d` and tail-position body evaluation. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalCondClausesD(cls: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((cls === null)) {
    return [null, genv];
  } else if (pairp(cls)) {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeRaise("Empty cond clause");
    } else {
      const tst = head(cl);
      const body = tail(cl);
      if (al_truthy(xaeCondDefaultP(tst, lenv, genv))) {
        if ((body === null)) {
          return [true, genv];
        } else {
          return xaeEvalSeqD(body, lenv, genv, d);
        }
      } else {
        const [cv, ng] = xaeEvalNtD(tst, lenv, genv, d);
        if (al_truthy(cv)) {
          if ((body === null)) {
            return [cv, ng];
          } else {
            return xaeEvalSeqD(body, lenv, ng, d);
          }
        } else {
          return xaeEvalCondClausesD(tail(cls), lenv, ng, d);
        }
      }
    }
  } else {
    return xaeRaise("Malformed cond clauses");
  }
}

/** Dispatches case clauses in order with explicit unboxed depth `d` and tail-position body evaluation. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalCaseClausesD(key: unknown, cls: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((cls === null)) {
    return [null, genv];
  } else if (pairp(cls)) {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeRaise("Empty or malformed case clause");
    } else {
      const chd = head(cl);
      const cbody = tail(cl);
      const hit = ((al_eq(chd, sym("else")) || al_eq(chd, true)) ? true : (al_truthy(xaeCaseFloatKeyP(chd)) ? xaeRaise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)") : (pairp(chd) ? xaeCaseMatchList(key, xaeCaseCheckDatums(chd)) : ((chd === null) ? null : al_equal(key, chd)))));
      if (al_truthy(hit)) {
        if ((cbody === null)) {
          return [null, genv];
        } else {
          return xaeEvalSeqD(cbody, lenv, genv, d);
        }
      } else {
        return xaeEvalCaseClausesD(key, tail(cls), lenv, genv, d);
      }
    }
  } else {
    return xaeRaise("Malformed case clauses");
  }
}

/** Dispatches all Alien special forms and falls back to symbol lookup plus tail-call application. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalSpecial(hd: unknown, args: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalSpecialD(hd, args, lenv, genv, xaeGenvDepth(genv));
}

/** Evaluates quasiquoted vector elements at nesting depth, handling ,@ splicing at depth 0. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalQqVecLoop(v: unknown, i: unknown, n: unknown, depth: unknown, lenv: unknown, genv: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return [vec(...reverse(acc)), genv];
  } else {
    const el = al_at(v, i);
    if (((depth === 0n) && pairp(el) && al_eq(head(el), sym("unquote-splicing")))) {
      if ((!(pairp(tail(el)) && (tail(tail(el)) === null)))) {
        return xaeRaise("Malformed unquote-splicing: expects 1 argument");
      } else {
        const [sp, ng1] = xaeEvalNt(head(tail(el)), lenv, genv);
        xaeCheckProperList(sp, "unquote-splicing");
        return xaeEvalQqVecLoop(v, al_wrap((i + 1n)), n, depth, lenv, ng1, append(reverse(sp), acc));
      }
    } else {
      const [ev, ng1] = xaeEvalQq(el, depth, lenv, genv);
      return xaeEvalQqVecLoop(v, al_wrap((i + 1n)), n, depth, lenv, ng1, cons(ev, acc));
    }
  }
}

/** Evaluates quasiquote templates tracking nesting depth for nested `, ,, and ,@ forms and vector literals. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalQq(form: unknown, depth: unknown, lenv: unknown, genv: unknown): unknown {
  if (vecp(form)) {
    return xaeEvalQqVecLoop(form, 0n, al_len(form), depth, lenv, genv, null);
  } else if ((!pairp(form))) {
    return [form, genv];
  } else {
    const hd = head(form);
    const tl = tail(form);
    if (((depth === 0n) && al_eq(hd, sym("__xa_vec_lit")))) {
      const [els, ng] = xaeEvalQq(tl, 0n, lenv, genv);
      xaeCheckProperList(els, "quasiquote vector");
      return [vec(...els), ng];
    } else if (al_eq(hd, sym("unquote"))) {
      if ((!(pairp(tl) && (tail(tl) === null)))) {
        return xaeRaise("Malformed unquote: expects 1 argument");
      } else if ((depth === 0n)) {
        return xaeEvalNt(head(tl), lenv, genv);
      } else {
        const [v, ng] = xaeEvalQq(head(tl), al_wrap((depth - 1n)), lenv, genv);
        return [[sym("unquote"), v], ng];
      }
    } else if (al_eq(hd, sym("unquote-splicing"))) {
      if ((!(pairp(tl) && (tail(tl) === null)))) {
        return xaeRaise("Malformed unquote-splicing: expects 1 argument");
      } else if ((depth === 0n)) {
        return xaeRaise("unquote-splicing (,@) only valid inside list quasiquote");
      } else {
        const [v, ng] = xaeEvalQq(head(tl), al_wrap((depth - 1n)), lenv, genv);
        return [[sym("unquote-splicing"), v], ng];
      }
    } else if (al_eq(hd, sym("quasiquote"))) {
      if ((!(pairp(tl) && (tail(tl) === null)))) {
        return xaeRaise("Malformed quasiquote: expects 1 argument");
      } else {
        const [v, ng] = xaeEvalQq(head(tl), al_wrap((depth + 1n)), lenv, genv);
        return [[sym("quasiquote"), v], ng];
      }
    } else if (((depth === 0n) && pairp(hd) && al_eq(head(hd), sym("unquote-splicing")))) {
      if ((!(pairp(tail(hd)) && (tail(tail(hd)) === null)))) {
        return xaeRaise("Malformed unquote-splicing: expects 1 argument");
      } else {
        const [sp, ng1] = xaeEvalNt(head(tail(hd)), lenv, genv);
        xaeCheckProperList(sp, "unquote-splicing");
        const [rest, ng2] = xaeEvalQq(tl, 0n, lenv, ng1);
        return [append(sp, rest), ng2];
      }
    } else {
      const [a, ng1] = xaeEvalQq(hd, depth, lenv, genv);
      const [d, ng2] = xaeEvalQq(tl, depth, lenv, ng1);
      return [cons(a, d), ng2];
    }
  }
}

/** Returns true iff a value is nil or a nil-terminated pair chain. */
export function xaeProperListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaeProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Rejects special forms and reserved keywords as ->> thread-last step heads for compiler parity. */
export function xaeThreadBadHeadP(hn: unknown): unknown {
  return (
    al_equal(hn, "quote") ||
    (
      al_equal(hn, "quasiquote") ||
      (
        al_equal(hn, "unquote") ||
        (
          al_equal(hn, "unquote-splicing") ||
          (
            al_equal(hn, "defmacro") ||
            (
              al_equal(hn, "__xa_vec_lit") ||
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
                                                    al_equal(hn, "struct") ||
                                                    (
                                                      al_equal(hn, "defstruct") ||
                                                      (
                                                        al_equal(hn, "data") ||
                                                        (
                                                          al_equal(hn, "module") ||
                                                          (
                                                            al_equal(hn, "import") ||
                                                            (
                                                              al_equal(hn, "export") ||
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
                                                                            (al_equal(hn, "future") || (al_equal(hn, "map") || al_equal(hn, "->>")))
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

/** Validates that a single ->> pipeline step is a callable symbol or proper list with an allowed head. */
export function xaeThreadValidateStep(step: unknown): unknown {
  if (symbolp(step)) {
    if (((step === null) || al_truthy(xaeThreadBadHeadP(stringDowncase(String(step)))))) {
      return xaeRaise(("Invalid ->> step: " + xaeFormatSexp(step)));
    } else {
      return true;
    }
  } else if ((pairp(step) && al_truthy(xaeProperListP(step)))) {
    const shd = head(step);
    if ((pairp(shd) || (symbolp(shd) && (!al_truthy(xaeThreadBadHeadP(stringDowncase(String(shd)))))))) {
      return true;
    } else {
      return xaeRaise(("Invalid ->> step: " + xaeFormatSexp(step)));
    }
  } else {
    return xaeRaise(("Invalid ->> step: " + xaeFormatSexp(step)));
  }
}

/** Validates every step in a ->> pipeline before evaluating its seed expression. */
export function xaeThreadValidateSteps(steps: unknown): unknown {
  if ((steps === null)) {
    return true;
  } else {
    xaeThreadValidateStep(head(steps));
    return xaeThreadValidateSteps(tail(steps));
  }
}

/** Rewrites one ->> step by appending the quoted prior result as its final argument. */
export function xaeThreadBuildStep(step: unknown, val: unknown): unknown {
  const _chk = xaeThreadValidateStep(step);
  const qval = [sym("quote"), val];
  if (symbolp(step)) {
    return [step, qval];
  } else {
    return append(step, [qval]);
  }
}

/** Evaluates a ->> pipeline step-by-step with explicit unboxed depth `d`, preserving tail position on the final step. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalThreadStepsD(steps: unknown, val: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if ((tail(steps) === null)) {
    return xaeEvalRawD(xaeThreadBuildStep(head(steps), val), lenv, genv, d);
  } else {
    const [nv, ng1] = xaeEvalNtD(xaeThreadBuildStep(head(steps), val), lenv, genv, d);
    return xaeEvalThreadStepsD(tail(steps), nv, lenv, ng1, d);
  }
}

/** Evaluates a ->> pipeline step-by-step while preserving tail position for the final step. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalThreadSteps(steps: unknown, val: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalThreadStepsD(steps, val, lenv, genv, xaeGenvDepth(genv));
}

/** Core tail-position expression evaluator threading unboxed depth `d` without per-subexpression genv copies. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalRawD(expr: unknown, lenv: unknown, genv: unknown, d: bigint): unknown {
  if (symbolp(expr)) {
    return [xaeEnvLookup(expr, lenv, genv), genv];
  } else if ((!pairp(expr))) {
    return [expr, genv];
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if (symbolp(hd)) {
      return xaeEvalSpecialD(hd, args, lenv, genv, d);
    } else {
      const [fn, ng1] = xaeEvalNtD(hd, lenv, genv, d);
      const [argVals, ng2] = xaeEvalArgsD(args, lenv, ng1, d);
      return xaeApplyTailD(fn, argVals, ng2, d);
    }
  }
}

/** Core tail-position expression evaluator returning raw values (including multi-value envelopes) and updated genv. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalRaw(expr: unknown, lenv: unknown, genv: unknown): unknown {
  return xaeEvalRawD(expr, lenv, genv, xaeGenvDepth(genv));
}

/** Evaluates a top-level progn body sequentially, dispatching nested top-level type declarations via xae-eval. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalTopProgn(forms: unknown, genv: unknown, last: unknown): unknown {
  if ((forms === null)) {
    return [last, genv];
  } else {
    const [v, ng] = xaeEval(head(forms), genv);
    return xaeEvalTopProgn(tail(forms), ng, v);
  }
}

/** Top-level single-value expression evaluator in an empty lexical environment, dispatching top-level type aliases. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEval(expr: unknown, genv: unknown): unknown {
  if ((pairp(expr) && symbolp(head(expr)) && al_eq(head(expr), sym("type")))) {
    return xaeEvalType(tail(expr), genv);
  } else if ((pairp(expr) &&
    symbolp(head(expr)) &&
    al_eq(head(expr), sym("progn")) &&
    al_truthy(xaeProperListP(expr)))) {
    return xaeEvalTopProgn(tail(expr), genv, null);
  } else {
    return xaeEvalNt(expr, null, genv);
  }
}

/** Wraps a generated builtin argument expression in the matching xae-expect-* runtime type guard. */
export function xaeBmacWrapArg(expr: unknown, kind: unknown, bname: unknown): unknown {
  switch (kind) {
    case sym("any"):
    {
      return expr;
    }
    case sym("str"):
    {
      return [sym("xae-expect-str"), expr, bname];
    }
    case sym("int"):
    {
      return [sym("xae-expect-int"), expr, bname];
    }
    case sym("idx"):
    {
      return [sym("xae-expect-idx"), expr, bname];
    }
    case sym("vec"):
    {
      return [sym("xae-expect-vec"), expr, bname];
    }
    case sym("map"):
    {
      return [sym("xae-expect-map"), expr, bname];
    }
    case sym("pid"):
    {
      return [sym("xae-expect-pid"), expr, bname];
    }
    case sym("slice"):
    {
      return [sym("xae-expect-slice"), expr, bname];
    }
    case sym("f64"):
    {
      return [sym("xae-expect-f64"), expr, bname];
    }
    case sym("f64num"):
    {
      return [sym("xae-expect-f64num"), expr, bname];
    }
    case sym("f64num-f64"):
    {
      return [sym("f64"), [sym("xae-expect-f64num"), expr, bname]];
    }
    case sym("f64vec"):
    {
      return [sym("xae-expect-f64vec"), expr, bname];
    }
    case sym("i64vec"):
    {
      return [sym("xae-expect-i64vec"), expr, bname];
    }
    case sym("f32vec"):
    {
      return [sym("xae-expect-f32vec"), expr, bname];
    }
    case sym("i32vec"):
    {
      return [sym("xae-expect-i32vec"), expr, bname];
    }
    case sym("u8vec"):
    {
      return [sym("xae-expect-u8vec"), expr, bname];
    }
    case sym("i32"):
    {
      return [sym("xae-expect-i32"), expr, bname];
    }
    case sym("u8"):
    {
      return [sym("xae-expect-u8"), expr, bname];
    }
    case sym("pvec"):
    {
      return [sym("xae-expect-pvec"), expr, bname];
    }
    default:
    {
      throw new Error(("Unknown xae-def-b arg kind: " + String(kind)));
    }
  }
}

/** Builds a 0-to-3-arg builtin handler def with arity checking, argument guards, and optional capability annotation. */
export function xaeBmacBuild(fname: unknown, bname: unknown, caps: unknown, op: unknown, kinds: unknown, asym: unknown, gsym: unknown): unknown {
  const body = ((kinds === null) ? [[sym("xae-arity0"), asym, bname], [op]] : ((tail(kinds) === null) ? [[op, xaeBmacWrapArg([sym("xae-arity1"), asym, bname], head(kinds), bname)]] : ((tail(tail(kinds)) === null) ? [
    [sym("xae-arity2"), asym, bname],
    [
      op,
      xaeBmacWrapArg([sym("car"), asym], head(kinds), bname),
      xaeBmacWrapArg([sym("cadr"), asym], head(tail(kinds)), bname)
    ]
  ] : ((tail(tail(tail(kinds))) === null) ? [
    [sym("xae-arity3"), asym, bname],
    [
      op,
      xaeBmacWrapArg([sym("car"), asym], head(kinds), bname),
      xaeBmacWrapArg([sym("cadr"), asym], head(tail(kinds)), bname),
      xaeBmacWrapArg([sym("nth"), 2n, asym], nth(2n, kinds), bname)
    ]
  ] : (() => { throw new Error(("Unsupported xae-def-b arity for " + bname)); })()))));
  if ((caps === null)) {
    return cons(sym("def"), cons(fname, cons([asym, gsym], body)));
  } else {
    return cons(sym("def"), cons(fname, cons([asym, gsym], cons(caps, body))));
  }
}

/** Defines a pure 0-to-3-arg builtin handler delegating to a native Alien primitive after arity/type checks. */
// macro
export function xaeDefB(fname: unknown, bname: unknown, op: unknown, ...kinds: readonly unknown[]): unknown {
  return xaeBmacBuild(fname, bname, null, op, kinds, sym("a#"), sym("g#"));
}

/** Defines a capability-annotated 0-to-3-arg builtin handler delegating to a native Alien primitive. */
// macro
export function xaeDefBCap(fname: unknown, bname: unknown, caps: unknown, op: unknown, ...kinds: readonly unknown[]): unknown {
  return xaeBmacBuild(fname, bname, caps, op, kinds, sym("a#"), sym("g#"));
}

/** Defines a 2-arg indexed-read builtin supporting negative indexing and caller-specific out-of-bounds errors. */
// macro
export function xaeDefBRef(fname: unknown, bname: unknown, ckind: unknown, ikind: unknown, lenFn: unknown, refFn: unknown): unknown {
  const asym = sym("a#");
  const gsym = sym("g#");
  const cExpr = xaeBmacWrapArg([sym("car"), asym], ckind, bname);
  const iExpr = xaeBmacWrapArg([sym("cadr"), asym], ikind, bname);
  const isPvec = al_equal(bname, "pvec-ref");
  const oobExpr = (
    al_truthy(isPvec)
      ? [sym("xae-raise-nonl"), "pvec-ref: index out of bounds"]
      : [sym("xae-raise"), "Index out of bounds"]
  );
  return [sym("def"), fname, [asym, gsym], [sym("xae-arity2"), asym, bname], [sym("let*"), [[sym("v#"), cExpr], [sym("idx#"), iExpr], [sym("n#"), [lenFn, sym("v#")]], [sym("ridx#"), [sym("if"), [sym("<"), sym("idx#"), 0n], [sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], [sym("if"), [sym("or"), [sym("<"), sym("ridx#"), 0n], [sym(">="), sym("ridx#"), sym("n#")]], oobExpr, [refFn, sym("v#"), sym("ridx#")]]]];
}

/** Defines a 3-arg indexed-write builtin supporting negative indexing and caller-specific out-of-bounds errors. */
// macro
export function xaeDefBSet(fname: unknown, bname: unknown, ckind: unknown, vkind: unknown, lenFn: unknown, setFn: unknown): unknown {
  const asym = sym("a#");
  const gsym = sym("g#");
  const cExpr = xaeBmacWrapArg([sym("car"), asym], ckind, bname);
  const iExpr = [sym("xae-expect-int"), [sym("cadr"), asym], bname];
  const vExpr = xaeBmacWrapArg([sym("nth"), 2n, asym], vkind, bname);
  const isPvec = al_equal(bname, "pvec-set");
  const oobExpr = (
    al_truthy(isPvec)
      ? [sym("xae-raise-nonl"), "pvec-set: index out of bounds"]
      : [sym("xae-raise"), "Index out of bounds"]
  );
  return [sym("def"), fname, [asym, gsym], [sym("xae-arity3"), asym, bname], [sym("let*"), [[sym("v#"), cExpr], [sym("idx#"), iExpr], [sym("val#"), vExpr], [sym("n#"), [lenFn, sym("v#")]], [sym("ridx#"), [sym("if"), [sym("<"), sym("idx#"), 0n], [sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], [sym("if"), [sym("or"), [sym("<"), sym("ridx#"), 0n], [sym(">="), sym("ridx#"), sym("n#")]], oobExpr, [setFn, sym("v#"), sym("ridx#"), sym("val#")]]]];
}

/** Defines a binary typed-vector builtin that checks equal vector lengths before delegating to the native op. */
// macro
export function xaeDefBVeclen2(fname: unknown, bname: unknown, vkind: unknown, lenFn: unknown, op: unknown): unknown {
  const asym = sym("a#");
  const gsym = sym("g#");
  const aExpr = xaeBmacWrapArg([sym("car"), asym], vkind, bname);
  const bExpr = xaeBmacWrapArg([sym("cadr"), asym], vkind, bname);
  const mm = (
    (al_equal(bname, "f32-vec-add") || al_equal(bname, "i32-vec-add"))
      ? (bname + " length mismatch")
      : "Index out of bounds"
  );
  return [sym("def"), fname, [asym, gsym], [sym("xae-arity2"), asym, bname], [sym("let"), [[sym("x#"), aExpr], [sym("y#"), bExpr]], [sym("if"), [sym("not"), [sym("fx="), [lenFn, sym("x#")], [lenFn, sym("y#")]]], [sym("xae-raise"), mm], [op, sym("x#"), sym("y#")]]]];
}

/** Defines a fixed-width binary byte-buffer reader checking offset + width bounds against string length. */
// macro
export function xaeDefBBytesAt(fname: unknown, bname: unknown, width: unknown, op: unknown): unknown {
  return [sym("def"), fname, [sym("a#"), sym("g#")], [sym("xae-arity2"), sym("a#"), bname], [sym("let*"), [[sym("s#"), [sym("xae-expect-str"), [sym("car"), sym("a#")], bname]], [sym("off#"), [sym("cadr"), sym("a#")]], [sym("n#"), [sym("len"), sym("s#")]]], [sym("if"), [sym("or"), [sym("not"), [sym("and"), [sym("numberp"), sym("off#")], [sym("xae-fix61p"), sym("off#")]]], [sym("<"), sym("off#"), 0n], [sym(">"), [sym("+"), sym("off#"), width], sym("n#")]], [sym("xae-raise"), "Index out of bounds"], [op, sym("s#"), sym("off#")]]]];
}

xaeDefB(xaeBCons, "cons", cons, any, any);

/** Implements nil-tolerant car matching compiled runtime semantics (nil -> nil, non-pair -> error). */
export function xaeSafeCar(x: unknown, who: unknown): unknown {
  if ((x === null)) {
    return null;
  } else if (pairp(x)) {
    return head(x);
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Implements nil-tolerant cdr matching compiled runtime semantics (nil -> nil, non-pair -> error). */
export function xaeSafeCdr(x: unknown, who: unknown): unknown {
  if ((x === null)) {
    return null;
  } else if (pairp(x)) {
    return tail(x);
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Builtin handler for car with nil-tolerance and non-pair error parity. */
export function xaeBCar(args: unknown, genv: unknown): unknown {
  return xaeSafeCar(xaeArity1(args, "car"), "car");
}

/** Builtin handler for cdr with nil-tolerance and non-pair error parity. */
export function xaeBCdr(args: unknown, genv: unknown): unknown {
  return xaeSafeCdr(xaeArity1(args, "cdr"), "cdr");
}

/** Builtin handler for cadr composing nil-tolerant cdr then car. */
export function xaeBCadr(args: unknown, genv: unknown): unknown {
  return xaeSafeCar(xaeSafeCdr(xaeArity1(args, "cadr"), "cadr"), "cadr");
}

/** Builtin handler for cddr composing two nil-tolerant cdr steps. */
export function xaeBCddr(args: unknown, genv: unknown): unknown {
  return xaeSafeCdr(xaeSafeCdr(xaeArity1(args, "cddr"), "cddr"), "cddr");
}

/** Builtin handler for caar composing two nil-tolerant car steps. */
export function xaeBCaar(args: unknown, genv: unknown): unknown {
  return xaeSafeCar(xaeSafeCar(xaeArity1(args, "caar"), "caar"), "caar");
}

/** Builtin handler for cdar composing nil-tolerant car then cdr. */
export function xaeBCdar(args: unknown, genv: unknown): unknown {
  return xaeSafeCdr(xaeSafeCar(xaeArity1(args, "cdar"), "cdar"), "cdar");
}

/** Builtin handler for list returning its evaluated argument list directly. */
export function xaeBList(args: unknown, genv: unknown): unknown {
  return args;
}

xaeDefB(xaeBNull, "null", null_, any);

xaeDefB(xaeBNot, "not", not, any);

xaeDefB(xaeBPairp, "pairp", pairp, any);

xaeDefB(xaeBSymbolp, "symbolp", symbolp, any);

xaeDefB(xaeBStringp, "stringp", stringp, any);

xaeDefB(xaeBNumberp, "numberp", numberp, any);

/** Builtin handler for functionp that excludes interpreted futures from matching as functions. */
export function xaeBFunctionp(args: unknown, genv: unknown): unknown {
  const v = xaeArity1(args, "functionp");
  return (al_truthy(functionp(v)) ? al_bool((!al_truthy(xaeFuturep(v)))) : null);
}

xaeDefB(xaeBEq, "eq", eq, any, any);

xaeDefB(xaeBEqual, "equal", equal, any, any);

/** Validates that all non-final arguments to append are proper lists. */
export function xaeAppendCheckPrefix(xs: unknown): unknown {
  if ((tail(xs) === null)) {
    return true;
  } else {
    xaeCheckProperList(head(xs), "append");
    return xaeAppendCheckPrefix(tail(xs));
  }
}

/** Checks prefix arguments for >1030-arg append calls with compiled-runtime type error parity. */
export function xaeAppendChkLongRev(rxs: unknown): unknown {
  if ((rxs === null)) {
    return true;
  } else {
    const a = head(rxs);
    if (((a === null) || pairp(a))) {
      return xaeAppendChkLongRev(tail(rxs));
    } else {
      return xaeRaise(("append expects lists, got " + xaeTypeName(a)));
    }
  }
}

/** Builtin handler for append matching compiled non-list tolerance for <=1030 args and strict checks above. */
export function xaeBAppend(args: unknown, genv: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if (al_truthy(xaeLenGtP(args, 1030n))) {
    xaeAppendChkLongRev(tail(reverse(args)));
    return append(...args);
  } else {
    return append(...args);
  }
}

xaeDefB(xaeBReverse, "reverse", reverse, any);

xaeDefB(xaeBLength, "length", length, any);

/** Walks a list up to index idx, tolerating non-list tails by returning nil for out-of-range positions. */
export function xaeNthWalk(idx: unknown, cur: unknown): unknown {
  if (((idx <= 0n) || (!pairp(cur)))) {
    if (((idx === 0n) && pairp(cur))) {
      return head(cur);
    } else {
      return null;
    }
  } else {
    return xaeNthWalk((idx - 1n), tail(cur));
  }
}

/** Builtin handler for nth rejecting BigInt indices and returning nil for negative or out-of-bounds indices. */
export function xaeBNth(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "nth");
  const idx = xaeExpectIdx(head(args), "nth");
  const lst = head(tail(args));
  if ((idx < 0n)) {
    return null;
  } else {
    return xaeNthWalk(idx, lst);
  }
}

/** Builtin handler for polymorphic sequence indexing across vectors, strings (with negative index), and lists. */
export function xaeBElt(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "elt");
  const seq = head(args);
  const idx = xaeExpectIdx(head(tail(args)), "elt");
  if (vecp(seq)) {
    return xaeBVecRef(args, genv);
  } else if (stringp(seq)) {
    const n = al_len(seq);
    const ridx = ((idx < 0n) ? (idx + n) : idx);
    if (((ridx < 0n) || (ridx >= n))) {
      return xaeRaise("Index out of bounds");
    } else {
      return stringRef(seq, ridx);
    }
  } else {
    if ((idx < 0n)) {
      return null;
    } else {
      return xaeNthWalk(idx, seq);
    }
  }
}

xaeDefB(xaeBAssoc, "assoc", assoc, any, any);

xaeDefB(xaeBMember, "member", member, any, any);

/** Validates that a value is an f64 float, raising a descriptive type error otherwise. */
export function xaeExpectF64(v: unknown, name: unknown): unknown {
  if (f64p(v)) {
    return v;
  } else {
    return xaeRaise(("expected an f64 value, got " + xaeTypeName(v)));
  }
}

/** Accumulates variadic integer addition while type-checking each operand. */
export function xaeAddLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeAddLoop(tail(xs), (acc + xaeExpectInt(head(xs), "+")));
  }
}

/** Accumulates variadic f64 addition after binary float dispatch. */
export function xaeF64AddLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeF64AddLoop(tail(xs), (acc + xaeExpectF64(head(xs), "+")));
  }
}

/** Builtin handler for + supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 addition. */
export function xaeBAdd(args: unknown, genv: unknown): unknown {
  if ((args === null)) {
    return 0n;
  } else if ((tail(args) === null)) {
    return xaeExpectInt(head(args), "+");
  } else if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return xaeF64AddLoop(tail(tail(args)), (head(args) + head(tail(args))));
  } else {
    return xaeAddLoop(args, 0n);
  }
}

/** Accumulates variadic integer subtraction while type-checking each operand. */
export function xaeSubLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeSubLoop(tail(xs), (acc - xaeExpectInt(head(xs), "-")));
  }
}

/** Accumulates variadic f64 subtraction after binary float dispatch. */
export function xaeF64SubLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeF64SubLoop(tail(xs), (acc - xaeExpectF64(head(xs), "-")));
  }
}

/** Builtin handler for - supporting unary integer negation and variadic integer or f64 subtraction. */
export function xaeBSub(args: unknown, genv: unknown): unknown {
  if ((args === null)) {
    return xaeRaise("Arity mismatch");
  } else {
    const a0 = head(args);
    if ((tail(args) === null)) {
      return (0n - xaeExpectInt(a0, "-"));
    } else if ((f64p(a0) && f64p(head(tail(args))))) {
      return xaeF64SubLoop(tail(tail(args)), (a0 - head(tail(args))));
    } else {
      return xaeSubLoop(tail(args), xaeExpectInt(a0, "-"));
    }
  }
}

/** Accumulates variadic integer multiplication while type-checking each operand. */
export function xaeMulLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeMulLoop(tail(xs), (acc * xaeExpectInt(head(xs), "*")));
  }
}

/** Accumulates variadic f64 multiplication after binary float dispatch. */
export function xaeF64MulLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeF64MulLoop(tail(xs), (acc * xaeExpectF64(head(xs), "*")));
  }
}

/** Builtin handler for * supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 products. */
export function xaeBMul(args: unknown, genv: unknown): unknown {
  if ((args === null)) {
    return 1n;
  } else if ((tail(args) === null)) {
    return xaeExpectInt(head(args), "*");
  } else if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return xaeF64MulLoop(tail(tail(args)), (head(args) * head(tail(args))));
  } else {
    return xaeMulLoop(args, 1n);
  }
}

/** Builtin handler for / dispatching f64 division vs exact integer division with zero-divisor error. */
export function xaeBDiv(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "/");
  if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return (head(args) / head(tail(args)));
  } else {
    const a = xaeExpectInt(head(args), "/");
    const b = xaeExpectInt(head(tail(args)), "/");
    if ((b === 0n)) {
      return xaeRaise("Division by zero");
    } else {
      return al_div(a, b);
    }
  }
}

/** Builtin handler for mod enforcing integer operands and raising Division by zero on 0 divisor. */
export function xaeBMod(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "mod");
  const a = xaeExpectInt(head(args), "mod");
  const b = xaeExpectInt(head(tail(args)), "mod");
  if ((b === 0n)) {
    return xaeRaise("Division by zero");
  } else {
    return al_mod(a, b);
  }
}

/** Builtin handler for < dispatching f64 comparison when both operands are f64, else integer comparison. */
export function xaeBLt(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "<");
  if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return al_bool((head(args) < head(tail(args))));
  } else {
    return al_bool((xaeExpectInt(head(args), "<") < xaeExpectInt(head(tail(args)), "<")));
  }
}

/** Builtin handler for > dispatching f64 comparison when both operands are f64, else integer comparison. */
export function xaeBGt(args: unknown, genv: unknown): unknown {
  xaeArity2(args, ">");
  if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return al_bool((head(args) > head(tail(args))));
  } else {
    return al_bool((xaeExpectInt(head(args), ">") > xaeExpectInt(head(tail(args)), ">")));
  }
}

xaeDefB(xaeBLe, "<=", LtEq, int, int);

xaeDefB(xaeBGe, ">=", GtEq, int, int);

/** Builtin handler for = dispatching IEEE f64= when both operands are f64, else integer equality. */
export function xaeBNumEq(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "=");
  if ((f64p(head(args)) && f64p(head(tail(args))))) {
    return al_bool((head(args) === head(tail(args))));
  } else {
    return al_bool((xaeExpectInt(head(args), "=") === xaeExpectInt(head(tail(args)), "=")));
  }
}

xaeDefB(xaeBStringLength, "string-length", len, str);

xaeDefBRef(xaeBStringRef, "string-ref", str, idx, len, stringRef);

xaeDefB(xaeBSubstring, "substring", sub, str, idx, idx);

/** Builtin handler for string-append using compiler-parity >1030-arg diagnostics and bytes-concat. */
export function xaeBStringAppend(args: unknown, genv: unknown): unknown {
  if (al_truthy(xaeLenGtP(args, 1030n))) {
    xaeCheckStrListLong(args);
  } else {
    xaeCheckStrList(args, "string-append");
  }
  return bytesConcat(args);
}

xaeDefB(xaeBSha256, "sha256", sha256, str);

xaeDefB(xaeBHmacSha256, "hmac-sha256", hmacSha256, str, str);

xaeDefB(xaeBStringDowncase, "string-downcase", stringDowncase, str);

xaeDefB(xaeBCharCode, "char-code", charCode, str);

xaeDefB(xaeBStringToSymbol, "string-to-symbol", sym, str);

/** Builtin handler for symbol-to-string mapping nil to "nil" and rejecting non-symbols with Runtime type error. */
export function xaeBSymbolToString(args: unknown, genv: unknown): unknown {
  const x = xaeArity1(args, "symbol-to-string");
  if ((x === null)) {
    return "nil";
  } else if (symbolp(x)) {
    return String(x);
  } else {
    return xaeRaise("Runtime type error");
  }
}

xaeDefB(xaeBStringToNumber, "string-to-number", int, str);

xaeDefB(xaeBNumberToString, "number-to-string", str, int);

xaeDefBRef(xaeBCharCodeAt, "char-code-at", str, idx, len, at);

/** Builtin handler for string-eq-at returning nil for negative or BigInt offsets instead of trapping. */
export function xaeBStringEqAt(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "string-eq-at");
  const s = xaeExpectStr(head(args), "string-eq-at");
  const off = xaeExpectInt(head(tail(args)), "string-eq-at");
  const pat = xaeExpectStr(nth(2n, args), "string-eq-at");
  if (((off < 0n) || (!al_truthy(xaeFix61p(off))))) {
    return null;
  } else {
    return stringEqAt(s, off, pat);
  }
}

/** Builtin handler for string-find rejecting BigInt start indices and clamping negative starts to 0. */
export function xaeBStringFind(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "string-find");
  const s = xaeExpectStr(head(args), "string-find");
  const pat = xaeExpectStr(head(tail(args)), "string-find");
  const st = xaeExpectIdx(nth(2n, args), "string-find");
  const rst = ((st < 0n) ? 0n : st);
  return stringFind(s, pat, rst);
}

/** Validates a proper list of strings for string-join and bytes-concat with compiler-parity errors. */
export function xaeCheckJoinList(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (stringp(head(xs))) {
      return xaeCheckJoinList(tail(xs));
    } else {
      return xaeRaise("Expected string");
    }
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Builtin handler for string-join checking separator and string-list types before delegating natively. */
export function xaeBStringJoin(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "string-join");
  const xs = head(args);
  const sep = head(tail(args));
  if ((!stringp(sep))) {
    return xaeRaise("Expected string");
  } else {
    xaeCheckJoinList(xs);
    return stringJoin(xs, sep);
  }
}

/** Builtin handler for funcall enforcing >=1 argument and tail-applying the target callable. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBFuncall(args: unknown, genv: unknown): unknown {
  if ((args === null)) {
    return xaeRaiseArityMin("funcall", 1n, 0n);
  } else {
    return xaeApplyTail(head(args), tail(args), genv);
  }
}

/** Builtin handler for apply flattening prefix args with the final list under the 1030-arg limit. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBApply(args: unknown, genv: unknown): unknown {
  if (((args === null) || (tail(args) === null))) {
    return xaeRaiseArityMin("apply", 2n, xaeProperListLenLoop(args, 0n));
  } else {
    return xaeApplyTail(head(args), xaeFlattenApplyArgs(head(args), tail(args), null, 0n), genv);
  }
}

/** Builtin handler for read-file verifying file existence via sys-stat before reading bytes. */
/** @caps !fs-ro */
export function xaeBReadFile(args: unknown, genv: unknown): unknown {
  const p = xaeExpectStr(xaeArity1(args, "read-file"), "read-file");
  if ((sysStat(p) === null)) {
    return xaeRaise(("read-file failed: " + p));
  } else {
    return readFile(p);
  }
}

xaeDefBCap(xaeBWriteFile, "write-file", Bangfs, writeFile, str, str);

xaeDefBCap(xaeBWriteStdout, "write-stdout", Bangio, writeStdout, str);

xaeDefBCap(xaeBAppendFile, "append-file", Bangfs, appendFile, str, str);

xaeDefBCap(xaeBReadLine, "read-line", Bangio, readLine);

xaeDefBCap(xaeBCliArgs, "cli-args", Bangio, cliArgs);

xaeDefB(xaeBFormatSexp, "format-sexp", xaeFormatSexp, any);

xaeDefB(xaeBFormatProgram, "format-program", xaeFormatProgram, any);

/** Builtin handler for parse-lisp wrapping reader errors via xae-raise-nonl for compiled xa-try parity. */
export function xaeBParseLisp(args: unknown, genv: unknown): unknown {
  const src = xaeExpectStr(xaeArity1(args, "parse-lisp"), "parse-lisp");
  const res = (() => {
    try {
      return cons(xaeOkSentinel, xaeParseLisp(src));
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return tail(res);
  } else {
    return xaeRaiseNonl(xaeErrText(tail(res)));
  }
}

/** Builtin handler for pure try-parse-lisp returning #(ok forms) or #(err msg) without !try. */
export function xaeBTryParseLisp(args: unknown, genv: unknown): unknown {
  const src = xaeExpectStr(xaeArity1(args, "try-parse-lisp"), "try-parse-lisp");
  const res = (() => {
    try {
      return cons(xaeOkSentinel, xaeParseLisp(src));
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return [sym("ok"), tail(res)];
  } else {
    return [sym("err"), xaeErrText(tail(res))];
  }
}

/** Private stdlib twin of `try-parse-lisp` (reserved by the compiler; lib/result.aln's parse-lisp-result calls it). */
export function xaeBXaStdParseLispTry(args: unknown, genv: unknown): unknown {
  return xaeBTryParseLisp(args, genv);
}

/** Formats print/print-err/error arguments space-separated (strings unquoted) and tracks the last value. */
export function xaeFmtPrintItems(args: unknown, acc: unknown, last: unknown): unknown {
  if ((args === null)) {
    return cons(stringJoin(reverse(acc), " "), last);
  } else {
    const x = head(args);
    const s = (stringp(x) ? x : xaeFormatSexp(x));
    return xaeFmtPrintItems(tail(args), cons(s, acc), x);
  }
}

/** Builtin handler for print writing space-separated formatted args to stdout and returning the last value. */
/** @caps !io */
export function xaeBPrint(args: unknown, genv: unknown): unknown {
  const res = xaeFmtPrintItems(args, null, null);
  print(head(res));
  return tail(res);
}

/** Builtin handler for print-err writing space-separated formatted args to stderr and returning the last value. */
/** @caps !io */
export function xaeBPrintErr(args: unknown, genv: unknown): unknown {
  const res = xaeFmtPrintItems(args, null, null);
  printErr(head(res));
  return tail(res);
}

/** Builtin handler for user (error ...) raising a no-trailing-newline error matching compiled runtime output. */
export function xaeBError(args: unknown, genv: unknown): unknown {
  const res = xaeFmtPrintItems(args, null, null);
  return xaeRaiseNonl(head(res));
}

/** Builtin handler for vec constructing an immutable vector from arbitrary evaluated arguments. */
export function xaeBVec(args: unknown, genv: unknown): unknown {
  return vec(...args);
}

xaeDefBRef(xaeBVecRef, "vec-ref", vec, int, len, at);

xaeDefBSet(xaeBVecSet, "vec-set", vec, any, len, put);

xaeDefB(xaeBVecLen, "vec-len", len, vec);

xaeDefB(xaeBVecp, "vecp", vecp, any);

xaeDefB(xaeBMakeMap, "make-map", map);

xaeDefB(xaeBMapGet, "map-get", get, map, any);

xaeDefB(xaeBMapPut, "map-put", put, map, any, any);

xaeDefB(xaeBMapDel, "map-del", del, map, any);

xaeDefB(xaeBMapHas, "map-has", has, map, any);

xaeDefB(xaeBMapLen, "map-len", len, map);

xaeDefB(xaeBMapKeys, "map-keys", mapKeys, map);

xaeDefB(xaeBMapp, "mapp", mapp, any);

xaeDefB(xaeBBytesByte, "bytes-byte", bytesByte, int);

xaeDefB(xaeBBytesU32, "bytes-u32", bytesU32, int);

xaeDefB(xaeBBytesU64, "bytes-u64", bytesU64, int);

/** Builtin handler for bytes-concat validating a proper list of byte strings before concatenating. */
export function xaeBBytesConcat(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "bytes-concat");
  xaeCheckJoinList(xs);
  return bytesConcat(xs);
}

/** Check byte offsets before inspecting the patch value, matching native type and bounds errors. */
export function xaeBBytesPatchU32(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "bytes-patch-u32");
  const s = xaeExpectStr(head(args), "bytes-patch-u32");
  const off = head(tail(args));
  if (((!(numberp(off) && al_truthy(xaeFix61p(off)))) || (off < 0n) || ((off + 4n) > al_len(s)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return bytesPatchU32(s, off, al_mod(xaeExpectInt(nth(2n, args), "bytes-patch-u32"), 4294967296n));
  }
}

xaeDefBCap(xaeBBytesWriteFile, "bytes-write-file", Bangfs, bytesWriteFile, str, str, idx);

xaeDefBBytesAt(xaeBBytesU32At, "bytes-u32-at", 4n, bytesU32At);

xaeDefBBytesAt(xaeBBytesU64At, "bytes-u64-at", 8n, bytesU64At);

xaeDefB(xaeBFxAdd, "fx+", fxPlus, idx, idx);

/** Builtin handler for fx- supporting both unary negation and binary 61-bit fixnum subtraction. */
export function xaeBFxSub(args: unknown, genv: unknown): unknown {
  if ((pairp(args) && (tail(args) === null))) {
    return al_wrap((-(xaeExpectIdx(head(args), "fx-"))));
  } else if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    return al_wrap((xaeExpectIdx(head(args), "fx-") - xaeExpectIdx(head(tail(args)), "fx-")));
  } else {
    return xaeRaise("Arity mismatch");
  }
}

xaeDefB(xaeBFxMul, "fx*", fxStar, idx, idx);

/** Builtin handler for fx/ enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor. */
export function xaeBFxDiv(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "fx/");
  const a = xaeExpectIdx(head(args), "fx/");
  const b = xaeExpectIdx(head(tail(args)), "fx/");
  if ((b === 0n)) {
    return xaeRaise("Division by zero");
  } else {
    return al_wrap(al_div(a, b));
  }
}

/** Builtin handler for fxmod enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor. */
export function xaeBFxMod(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "fxmod");
  const a = xaeExpectIdx(head(args), "fxmod");
  const b = xaeExpectIdx(head(tail(args)), "fxmod");
  if ((b === 0n)) {
    return xaeRaise("Division by zero");
  } else {
    return al_mod(a, b);
  }
}

xaeDefB(xaeBFxLt, "fx<", fxLt, idx, idx);

xaeDefB(xaeBFxGt, "fx>", fxGt, idx, idx);

xaeDefB(xaeBFxLe, "fx<=", fxLtEq, idx, idx);

xaeDefB(xaeBFxGe, "fx>=", fxGtEq, idx, idx);

xaeDefB(xaeBFxEq, "fx=", fxEq, idx, idx);

xaeDefB(xaeBFxand, "fxand", fxand, idx, idx);

xaeDefB(xaeBFxor, "fxor", fxor, idx, idx);

xaeDefB(xaeBFxxor, "fxxor", fxxor, idx, idx);

xaeDefB(xaeBFxshl, "fxshl", fxshl, idx, idx);

xaeDefB(xaeBFxshr, "fxshr", fxshr, idx, idx);

/** Raises spawn's argument-list error with the improper tail's type, as both compiled runtimes report it (like apply). */
export function xaeCheckSpawnArgs(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (pairp(xs)) {
    return xaeCheckSpawnArgs(tail(xs));
  } else {
    return xaeRaise(("spawn: expected proper list, got " + xaeTypeName(xs)));
  }
}

/** Builtin handler for spawn snapshotting callable and genv to launch a real OS-thread actor running xae-actor-entry. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBSpawn(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "spawn");
  const fn = head(args);
  const aList = head(tail(args));
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return xaeRaise("Not callable");
  } else {
    xaeCheckSpawnArgs(aList);
    xaeCheckPure(aList, "spawn");
    const fnSnap = xaeSnapFn(fn);
    const genvSnap = xaeSnapGenv(genv);
    return spawn(xaeActorEntry, [fnSnap, aList, genvSnap, self()]);
  }
}

xaeDefBCap(xaeBSelf, "self", Bangactors, self);

xaeDefB(xaeBPidp, "pidp", pidp, any);

/** Builtin handler for make-pid validating unsigned 32-bit node and local actor ids before constructing a pid. */
/** @caps !net */
export function xaeBMakePid(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "make-pid");
  const nid = head(args);
  const lid = head(tail(args));
  if (((!numberp(nid)) ||
    (!numberp(lid)) ||
    (nid < 0n) ||
    (lid < 0n) ||
    (nid > 4294967295n) ||
    (lid > 4294967295n))) {
    return xaeRaise("make-pid expects node and local ids in 0..4294967295");
  } else {
    return makePid(nid, lid);
  }
}

/** Builtin handler for send enforcing pure payload immutability and connected-peer checks for remote nodes. */
/** @caps !actors */
export function xaeBSend(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "send");
  const pid = xaeExpectPid(head(args), "send");
  const msg = head(tail(args));
  xaeCheckPure(msg, "send");
  if ((!al_truthy(xaeGenvIsChild(genv)))) {
    const tnid = xaePidNodeId(pid);
    const lnid = xaePidNodeId(self());
    if (((!(tnid === lnid)) && (!xaeGenvPeers(genv).has(tnid)))) {
      xaeRaise(("send: remote node " + String(tnid) + " is not connected"));
    }
  }
  return send(pid, msg);
}

/** Builtin handler for recv pulling from the selective-receive stash or blocking on the actor mailbox. */
/** @caps !actors */
export function xaeBRecv(args: unknown, genv: unknown): unknown {
  xaeArity0(args, "recv");
  return xaeRecvLoop(genv);
}

/** Builtin handler for recv-timeout rejecting BigInt timeouts and draining the stash before waiting. */
/** @caps !actors */
export function xaeBRecvTimeout(args: unknown, genv: unknown): unknown {
  const ms = xaeExpectInt(xaeArity1(args, "recv-timeout"), "recv-timeout");
  if (al_truthy(xaeFix61p(ms))) {
    return xaeRecvTimeoutLoop(ms, genv);
  } else {
    return xaeRaise("Expected integer");
  }
}

xaeDefBCap(xaeBMonitor, "monitor", Bangactors, monitor, pid);

/**
 * Security: the interpreter delegates to the host runtime's node-listen / node-connect, so it speaks the identical
 * authenticated transport: 127.0.0.1-only bind (opt-in ALIEN_NODE_BIND), mandatory env ALIEN_NODE_COOKIE (>= 16 bytes)
 * and the mutual HMAC-SHA256 challenge-response handshake (the cookie never crosses the wire) before any frame
 * (see src/xa_rt_actors.aln, rt_nsec_*); sha256 / hmac-sha256 are the same host builtins.
 */
/** @caps !net */
export function xaeBNodeListen(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "node-listen");
  const nid = xaeExpectInt(head(args), "node-listen");
  const port = xaeExpectInt(head(tail(args)), "node-listen");
  if (((nid < 0n) || (port < 0n) || (port > 65535n))) {
    return xaeRaise("node-listen expects valid node-id and port 0..65535");
  } else {
    const r = nodeListen(nid, port);
    return [r, xaeGenvWithNode(genv, nid)];
  }
}

/** Builtin handler for node-connect validating peer id/port, opening authenticated TCP link, and recording peer in genv. */
/** @caps !net */
export function xaeBNodeConnect(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "node-connect");
  const peer = xaeExpectInt(head(args), "node-connect");
  const host = xaeExpectStr(head(tail(args)), "node-connect");
  const port = xaeExpectInt(nth(2n, args), "node-connect");
  if (((peer < 0n) || (port <= 0n) || (port > 65535n))) {
    return xaeRaise("node-connect expects valid peer-node-id and port 1..65535");
  } else {
    const r = nodeConnect(peer, host, port);
    return [r, xaeGenvWithPeers(genv, mapPut(xaeGenvPeers(genv), peer, true))];
  }
}

/** Checks whether an ASCII byte code is a valid leading identifier character (A-Z, a-z, _). */
export function xaeModAlphaP(c: unknown): unknown {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Checks whether an ASCII byte code is valid inside a module/alias segment (alphanumeric, _, -). */
export function xaeModRestP(c: unknown): unknown {
  return al_or(
    xaeModAlphaP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Scans remaining bytes of a module alias segment to ensure all match xae-mod-rest-p. */
export function xaeModValidSegLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaeModRestP(al_at(s, i)))) {
    return xaeModValidSegLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Validates a single 1..64 char module alias identifier starting with an ASCII letter or underscore. */
export function xaeModValidSegP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? (
            (al_len(s) <= 64n)
              ? (al_truthy(xaeModAlphaP(al_at(s, 0n))) ? xaeModValidSegLoop(s, 1n, al_len(s)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Validates dot-separated module path segments (at most 8 segments, each starting with alpha/_). */
export function xaeModValidNameLoop(s: unknown, i: unknown, n: unknown, dotstart: unknown, segCnt: unknown): unknown {
  if ((i >= n)) {
    return (al_bool((i > dotstart)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((i === dotstart) || (segCnt >= 8n))) {
        return null;
      } else {
        return xaeModValidNameLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), al_wrap((segCnt + 1n)));
      }
    } else if ((i === dotstart)) {
      if (al_truthy(xaeModAlphaP(c))) {
        return xaeModValidNameLoop(s, al_wrap((i + 1n)), n, dotstart, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xaeModRestP(c))) {
      return xaeModValidNameLoop(s, al_wrap((i + 1n)), n, dotstart, segCnt);
    } else {
      return null;
    }
  }
}

/** Validates a dotted module name (1..64 bytes, 1..8 valid segments) for AOT module parity. */
export function xaeModValidNameP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? ((al_len(s) <= 64n) ? xaeModValidNameLoop(s, 0n, al_len(s), 0n, 1n) : null)
          : null
      )
      : null
  );
}

/** Finds the byte index of the rightmost '/' in a string, or -1 if unqualified. */
export function xaeModLastSlash(s: string, i: bigint, last: bigint): bigint {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xaeModLastSlash(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Fast-path check testing whether a top-level form list contains any module or import declarations. */
export function xaeModHasFormsP(forms: readonly unknown[]): boolean {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "module") || al_equal(hn, "import"))) {
        return true;
      } else {
        return xaeModHasFormsP(tail(forms));
      }
    } else {
      return xaeModHasFormsP(tail(forms));
    }
  }
}

/** Validates a module-local identifier symbol, rejecting any '/' character and returning lowercase text. */
export function xaeModCheckNoSlashSym(sym_2: unknown, what: string): string {
  if ((!symbolp(sym_2))) {
    return xaeRaise(("Module error: expected identifier for " + what));
  } else {
    const s = String(sym_2);
    if ((stringFind(s, "/", 0n) >= 0n)) {
      return xaeRaise(("Module error: identifier cannot contain '/': " + s));
    } else {
      return stringDowncase(s);
    }
  }
}

/**
 * Registers generated struct field accessors (S-f) and updaters (S-with-f) in a module's local def table, stopping at
 * an improper tail so the expanded struct's field validator reports it (as the compiler does).
 */
export function xaeModAddStructDefs(nstr: string, fields: unknown, defmap: XaeStrSet): XaeStrSet {
  if ((!pairp(fields))) {
    return defmap;
  } else {
    const f0 = head(fields);
    const fsym = (pairp(f0) ? head(f0) : f0);
    const fnm = stringDowncase(String(fsym));
    const d1 = mapPut(defmap, (nstr + "-" + fnm), true);
    const d2 = mapPut(d1, (nstr + "-with-" + fnm), true);
    return xaeModAddStructDefs(nstr, tail(fields), d2);
  }
}

/**
 * Registers generated ADT variant field accessors (V-f) in a module's local def table, stopping at an improper tail
 * so the expanded `data` validator reports it (as the compiler does).
 */
export function xaeModAddDataVarDefs(vname: string, fspecs: unknown, defmap: XaeStrSet): XaeStrSet {
  if ((!pairp(fspecs))) {
    return defmap;
  } else {
    const f0 = head(fspecs);
    const fsym = (pairp(f0) ? head(f0) : f0);
    const fnm = stringDowncase(String(fsym));
    return xaeModAddDataVarDefs(vname, tail(fspecs), mapPut(defmap, (vname + "-" + fnm), true));
  }
}

/**
 * Registers ADT variant constructors, predicates, accessors, and nullary/ctor tags for a module's data decl (an
 * improper variant list or field list is left to the expanded `data` validator, matching the compiler).
 */
export function xaeModAddDataVars(tname: string, vars: unknown, defmap: XaeStrSet, adtset: ReadonlyMap<string, string>): [XaeStrSet, ReadonlyMap<string, string>] {
  if ((!pairp(vars))) {
    return cons(defmap, adtset);
  } else {
    const v = head(vars);
    const vsym = (symbolp(v) ? v : (pairp(v) ? head(v) : null));
    const vn = xaeModCheckNoSlashSym(vsym, ("variant of " + tname));
    const fspecs = (symbolp(v) ? null : tail(v));
    const d1 = mapPut(mapPut(defmap, vn, true), (vn + "-p"), true);
    const d2 = xaeModAddDataVarDefs(vn, fspecs, d1);
    const a1 = mapPut(adtset, vn, ((fspecs === null) ? sym("nullary") : sym("ctor")));
    return xaeModAddDataVars(tname, tail(vars), d2, a1);
  }
}

/** Collects validated lowercase symbol names from an (export ...) form inside a module body. */
export function xaeModAddExportsLoop(syms: readonly unknown[], mname: string, exps: XaeStrList): XaeStrList {
  if ((syms === null)) {
    return exps;
  } else {
    const nm = xaeModCheckNoSlashSym(head(syms), ("export in module " + mname));
    return xaeModAddExportsLoop(tail(syms), mname, cons(nm, exps));
  }
}

/** Module-pass heuristic distinguishing a typed struct field (f T) from an untyped field name list. */
export function xaeModFieldTexprP(texpr: unknown, tpset: XaeStrSet, typmap: XaeStrIntMap): boolean {
  if (al_truthy(xaeKnownTypeSymP(texpr))) {
    return true;
  } else if (al_truthy(xaeSymBangP(texpr))) {
    xaeCheckBangType(texpr);
    return true;
  } else if (symbolp(texpr)) {
    const low = stringDowncase(String(texpr));
    return (
      al_bool((stringFind(low, "/", 0n) >= 0n)) ||
      (al_bool(tpset.has(low)) || al_bool(typmap.has(low)))
    );
  } else if ((pairp(texpr) && (xaeProperListLenLoop(texpr, 0n) >= 0n) && symbolp(head(texpr)))) {
    return true;
  } else {
    return null;
  }
}

/** Normalizes parenthesized vs flat struct field lists during module definition scanning. */
export function xaeModRawStructFields(r2: unknown, tpset: unknown, typmap: unknown): unknown {
  if ((r2 === null)) {
    return null;
  } else if (((tail(r2) === null) && ((head(r2) === null) || pairp(head(r2))))) {
    const f0 = head(r2);
    if ((f0 === null)) {
      return null;
    } else if ((symbolp(head(f0)) &&
      pairp(tail(f0)) &&
      (tail(tail(f0)) === null) &&
      al_truthy(xaeModFieldTexprP(head(tail(f0)), tpset, typmap)))) {
      return [f0];
    } else {
      return f0;
    }
  } else {
    return r2;
  }
}

/** Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise. */
export function xaeModSymListLen(xs: unknown, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else if ((pairp(xs) && symbolp(head(xs)) && (!(head(xs) === null)) && (!(al_eq(head(xs), true))))) {
    return xaeModSymListLen(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil. */
export function xaeModTryTypeHdr(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))))) {
    return cons(stringDowncase(String(hdr)), 0n);
  } else if ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null)) && (!(al_eq(head(hdr), true))))) {
    const n = xaeModSymListLen(tail(hdr), 0n);
    if ((n >= 0n)) {
      return cons(stringDowncase(String(head(hdr))), n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints. */
export function xaeModPrescanTypesSafe(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        const hi = xaeModTryTypeHdr(head(tail(f)));
        if ((hi === null)) {
          return xaeModPrescanTypesSafe(tail(body), acc);
        } else {
          return xaeModPrescanTypesSafe(tail(body), mapPut(acc, head(hi), tail(hi)));
        }
      } else {
        return xaeModPrescanTypesSafe(tail(body), acc);
      }
    } else {
      return xaeModPrescanTypesSafe(tail(body), acc);
    }
  }
}

/** Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items. */
export function xaeModPrescanExpSyms(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else if ((pairp(syms) && symbolp(head(syms)))) {
    return xaeModPrescanExpSyms(tail(syms), mapPut(acc, stringDowncase(String(head(syms))), true));
  } else if (pairp(syms)) {
    return xaeModPrescanExpSyms(tail(syms), acc);
  } else {
    return acc;
  }
}

/** Walks a module body collecting all declared export names into a map set. */
export function xaeModPrescanModExports(body: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(String(head(f))), "export"))) {
      return xaeModPrescanModExports(tail(body), xaeModPrescanExpSyms(tail(f), acc));
    } else {
      return xaeModPrescanModExports(tail(body), acc);
    }
  }
}

/** Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses. */
export function xaeModFilterExpTypes(ks: unknown, typmap: unknown, expset: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (expset.has(k)) {
      return xaeModFilterExpTypes(tail(ks), typmap, expset, mapPut(acc, k, typmap.get(k)));
    } else {
      return xaeModFilterExpTypes(tail(ks), typmap, expset, acc);
    }
  }
}

/** Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs. */
export function xaeModPrescanModExptyps(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "module") &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      al_truthy(xaeProperListP(f)))) {
      const mname = stringDowncase(String(head(tail(f))));
      if ((al_truthy(xaeModValidNameP(mname)) && (!acc.has(mname)))) {
        const body = tail(tail(f));
        const typs = xaeModPrescanTypesSafe(body, new Map());
        const exps = xaeModPrescanModExports(body, new Map());
        const exptyps = xaeModFilterExpTypes(mapKeys(typs), typs, exps, new Map());
        return xaeModPrescanModExptyps(tail(forms), mapPut(acc, mname, exptyps));
      } else {
        return xaeModPrescanModExptyps(tail(forms), acc);
      }
    } else {
      return xaeModPrescanModExptyps(tail(forms), acc);
    }
  }
}

/** Non-throwing option scan for `(import mod ...)` returning `#(has-as has-only onlyset)` for field-type hints. */
export function xaeModScanImpOpts(opts: unknown, hasas: unknown, hasonly: unknown, onlyset: unknown): unknown {
  if ((!pairp(opts))) {
    return [hasas, hasonly, onlyset];
  } else {
    const kw = head(opts);
    if ((!symbolp(kw))) {
      return [true, null, new Map()];
    } else {
      const ks = stringDowncase(String(kw));
      if (al_equal(ks, ":as")) {
        if (pairp(tail(opts))) {
          return xaeModScanImpOpts(tail(tail(opts)), true, hasonly, onlyset);
        } else {
          return [true, null, new Map()];
        }
      } else if (al_equal(ks, ":only")) {
        if ((pairp(tail(opts)) && al_truthy(xaeProperListP(head(tail(opts)))))) {
          return xaeModScanImpOpts(tail(tail(opts)), hasas, true, xaeModPrescanExpSyms(head(tail(opts)), onlyset));
        } else {
          return [true, null, new Map()];
        }
      } else {
        return [true, null, new Map()];
      }
    }
  }
}

/** Merges exported types from an unqualified imported module (filtered by `:only` if present) into `acc`. */
export function xaeModPutImpTypes(ks: unknown, exptyps: unknown, hasonly: unknown, onlyset: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if ((al_truthy(hasonly) && (!onlyset.has(k)))) {
      return xaeModPutImpTypes(tail(ks), exptyps, hasonly, onlyset, acc);
    } else {
      return xaeModPutImpTypes(tail(ks), exptyps, hasonly, onlyset, mapPut(acc, k, exptyps.get(k)));
    }
  }
}

/** Updates a module body's field-type map when an unqualified `(import mod ...)` brings exported types in scope. */
export function xaeModScanImpTypes(impform: unknown, modExptyps: unknown, fieldTypes: unknown): unknown {
  if ((al_truthy(xaeProperListP(impform)) && pairp(tail(impform)) && symbolp(head(tail(impform))))) {
    const tname = stringDowncase(String(head(tail(impform))));
    if ((!modExptyps.has(tname))) {
      return fieldTypes;
    } else {
      const opts = xaeModScanImpOpts(tail(tail(impform)), null, null, new Map());
      const hasas = al_at(opts, 0n);
      const hasonly = al_at(opts, 1n);
      const onlyset = al_at(opts, 2n);
      const exptyps = modExptyps.get(tname);
      if (al_truthy(hasas)) {
        return fieldTypes;
      } else {
        return xaeModPutImpTypes(mapKeys(exptyps), exptyps, hasonly, onlyset, fieldTypes);
      }
    }
  } else {
    return fieldTypes;
  }
}

/** Prescans type headers so forward declarations and outer types disambiguate one-field structs. */
export function xaeModPrescanTypes(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const hn = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? stringDowncase(String(head(f))) : "");
    if (al_equal(hn, "type")) {
      const hinfo = xaeParseTypeAliasHdr(head(tail(f)));
      return xaeModPrescanTypes(tail(forms), mapPut(acc, al_at(hinfo, 0n), al_at(hinfo, 1n)));
    } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
      const hinfo = xaeParseTypeHdr(head(tail(f)), "Type error");
      return xaeModPrescanTypes(tail(forms), mapPut(acc, al_at(hinfo, 0n), al_at(hinfo, 1n)));
    } else {
      return xaeModPrescanTypes(tail(forms), acc);
    }
  }
}

/** Scans a module body to collect exports, local definitions, type arities, and ADT constructors, rejecting nested modules/defvar. */
export function xaeModScanBody(fieldTypes: unknown, modExptyps: unknown, body: unknown, mname: unknown, exps: unknown, defmap: unknown, typmap: unknown, adtset: unknown): unknown {
  if ((body === null)) {
    return [reverse(exps), defmap, typmap, adtset];
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        return xaeRaise("Module error: nested modules are not allowed");
      } else if (al_equal(hn, "import")) {
        return xaeModScanBody(xaeModScanImpTypes(f, modExptyps, fieldTypes), modExptyps, tail(body), mname, exps, defmap, typmap, adtset);
      } else if (al_equal(hn, "export")) {
        if ((xaeProperListLenLoop(f, 0n) < 0n)) {
          return xaeRaise(("Module error: invalid export form in module " + mname));
        } else {
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, xaeModAddExportsLoop(tail(f), mname, exps), defmap, typmap, adtset);
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if ((!pairp(tail(f)))) {
          return xaeRaise(("Module error: malformed definition in module " + mname));
        } else {
          const hinfo = xaeParseFnHdr(head(tail(f)));
          const nm = xaeModCheckNoSlashSym(al_at(hinfo, 0n), (hn + " in module " + mname));
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, mapPut(defmap, nm, true), typmap, adtset);
        }
      } else if (al_equal(hn, "defmacro")) {
        if ((!pairp(tail(f)))) {
          return xaeRaise(("Module error: malformed definition in module " + mname));
        } else {
          const nm = xaeModCheckNoSlashSym(head(tail(f)), (hn + " in module " + mname));
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, mapPut(defmap, nm, true), typmap, adtset);
        }
      } else if (al_equal(hn, "type")) {
        if ((!(xaeProperListLenLoop(f, 0n) === 3n))) {
          return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
        } else {
          const hinfo = xaeParseTypeAliasHdr(head(tail(f)));
          const aname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(aname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: type alias name cannot contain '/': " + aname))
              : true
          );
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, mapPut(defmap, aname, true), mapPut(typmap, aname, ntparams), adtset);
        }
      } else if (al_equal(hn, "defvar")) {
        return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported");
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        if ((!pairp(tail(f)))) {
          return xaeRaise(("Module error: invalid struct in module " + mname));
        } else {
          const hinfo = xaeParseTypeHdr(head(tail(f)), "Struct error");
          const sname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(sname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: struct name cannot contain '/': " + sname))
              : true
          );
          const _pchk = (al_truthy(xaeProperListP(f)) ? true : xaeRaise("Struct error: malformed struct form"));
          const tpset = xaeTparamSet(al_at(hinfo, 2n), new Map());
          const fields = xaeModRawStructFields(tail(tail(f)), tpset, mapMerge(fieldTypes, typmap));
          const d0 = mapPut(mapPut(mapPut(defmap, sname, true), ("make-" + sname), true), (sname + "-p"), true);
          const d1 = xaeModAddStructDefs(sname, fields, d0);
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, d1, mapPut(typmap, sname, ntparams), adtset);
        }
      } else if (al_equal(hn, "data")) {
        if ((!pairp(tail(f)))) {
          return xaeRaise(("Module error: invalid data type in module " + mname));
        } else {
          const hinfo = xaeParseTypeHdr(head(tail(f)), "Data error");
          const tname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(tname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: data name cannot contain '/': " + tname))
              : true
          );
          const d0 = mapPut(mapPut(defmap, tname, true), (tname + "-p"), true);
          const res = xaeModAddDataVars(tname, tail(tail(f)), d0, adtset);
          return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, head(res), mapPut(typmap, tname, ntparams), tail(res));
        }
      } else {
        return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, defmap, typmap, adtset);
      }
    } else {
      return xaeModScanBody(fieldTypes, modExptyps, tail(body), mname, exps, defmap, typmap, adtset);
    }
  }
}

/** Verifies every symbol named in (export ...) is actually defined in the module and builds the export map. */
export function xaeModVerifyExports(exps: XaeStrList, defmap: XaeStrSet, mname: string, acc: XaeStrSet): XaeStrSet {
  if ((exps === null)) {
    return acc;
  } else {
    const e = head(exps);
    if ((!defmap.has(e))) {
      return xaeRaise(("Module error: exported symbol " + e + " is not defined in module " + mname));
    } else {
      return xaeModVerifyExports(tail(exps), defmap, mname, mapPut(acc, e, true));
    }
  }
}

/** Collects lowercase names of all defmacro definitions inside a module body for import conflict checks. */
export function xaeModMacroNames(body: unknown, acc: XaeStrSet): XaeStrSet {
  if ((!pairp(body))) {
    return acc;
  } else {
    const f = head(body);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(stringDowncase(String(head(f))), "defmacro") &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      return xaeModMacroNames(tail(body), mapPut(acc, stringDowncase(String(head(tail(f)))), true));
    } else {
      return xaeModMacroNames(tail(body), acc);
    }
  }
}

/** First pass over a program indexing all modules and top-level definitions/types/ADTs before rewriting. */
export function xaeModCollectLoop(outerTypes: unknown, modExptyps: unknown, forms: unknown, modmap: unknown, topdefs: unknown, toptypes: unknown, topadt: unknown): unknown {
  if ((forms === null)) {
    return [modmap, topdefs, toptypes, topadt];
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        if (((xaeProperListLenLoop(f, 0n) < 0n) || (!pairp(tail(f))) || (!symbolp(head(tail(f)))))) {
          return xaeRaise("Module error: expected (module name ...)");
        } else {
          const mname = stringDowncase(String(head(tail(f))));
          if ((!al_truthy(xaeModValidNameP(mname)))) {
            return xaeRaise(("Module error: invalid module name " + String(head(tail(f)))));
          } else if (modmap.has(mname)) {
            return xaeRaise(("Module error: duplicate module " + mname));
          } else {
            const localTypes = xaeModPrescanTypes(tail(tail(f)), new Map());
            const sc = xaeModScanBody(outerTypes, modExptyps, tail(tail(f)), mname, null, new Map(), localTypes, new Map());
            const expmap = xaeModVerifyExports(al_at(sc, 0n), al_at(sc, 1n), mname, new Map());
            const mrec = [expmap, al_at(sc, 1n), al_at(sc, 2n), al_at(sc, 3n), xaeModMacroNames(tail(tail(f)), new Map())];
            return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), mapPut(modmap, mname, mrec), topdefs, toptypes, topadt);
          }
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if (pairp(tail(f))) {
          const hinfo = xaeParseFnHdr(head(tail(f)));
          const nm = xaeModCheckNoSlashSym(al_at(hinfo, 0n), hn);
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, mapPut(topdefs, nm, true), toptypes, topadt);
        } else {
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, toptypes, topadt);
        }
      } else if (al_equal(hn, "defmacro")) {
        if (pairp(tail(f))) {
          const nm = xaeModCheckNoSlashSym(head(tail(f)), hn);
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, mapPut(topdefs, nm, true), toptypes, topadt);
        } else {
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, toptypes, topadt);
        }
      } else if (al_equal(hn, "type")) {
        if ((!(xaeProperListLenLoop(f, 0n) === 3n))) {
          return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
        } else {
          const hinfo = xaeParseTypeAliasHdr(head(tail(f)));
          const aname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(aname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: identifier cannot contain '/': " + aname))
              : true
          );
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, mapPut(toptypes, aname, ntparams), topadt);
        }
      } else if (al_equal(hn, "defvar")) {
        return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported");
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        if ((!pairp(tail(f)))) {
          return xaeRaise("Struct error: invalid struct form");
        } else {
          const hinfo = xaeParseTypeHdr(head(tail(f)), "Struct error");
          const sname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(sname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: identifier cannot contain '/': " + sname))
              : true
          );
          const _pchk = (al_truthy(xaeProperListP(f)) ? true : xaeRaise("Struct error: malformed struct form"));
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, mapPut(toptypes, sname, ntparams), topadt);
        }
      } else if (al_equal(hn, "data")) {
        if ((!pairp(tail(f)))) {
          return xaeRaise("Data error: invalid data form");
        } else {
          const hinfo = xaeParseTypeHdr(head(tail(f)), "Data error");
          const tname = al_at(hinfo, 0n);
          const ntparams = al_at(hinfo, 1n);
          const _chk = (
            (stringFind(tname, "/", 0n) >= 0n)
              ? xaeRaise(("Module error: identifier cannot contain '/': " + tname))
              : true
          );
          const res = xaeModAddDataVars(tname, tail(tail(f)), topdefs, topadt);
          return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, head(res), mapPut(toptypes, tname, ntparams), tail(res));
        }
      } else {
        return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, toptypes, topadt);
      }
    } else {
      return xaeModCollectLoop(outerTypes, modExptyps, tail(forms), modmap, topdefs, toptypes, topadt);
    }
  }
}

/** Validates every symbol in an import's :only (...) list against the target module's exports. */
export function xaeModParseOnlyList(syms: readonly unknown[], tname: string, expmap: XaeStrSet, onlyset: XaeStrSet): XaeStrSet {
  if ((syms === null)) {
    return onlyset;
  } else {
    const s = xaeModCheckNoSlashSym(head(syms), (":only import of " + tname));
    if ((!expmap.has(s))) {
      return xaeRaise(("Module error: symbol " + s + " is not exported by module " + tname));
    } else {
      return xaeModParseOnlyList(tail(syms), tname, expmap, mapPut(onlyset, s, true));
    }
  }
}

/** Parses optional :as alias and :only (...) modifiers on an (import ...) form, rejecting duplicates or unknown keys. */
export function xaeModParseImpOpts(opts: unknown, tname: unknown, expmap: unknown, alias: unknown, onlyset: unknown, hasonly: unknown): unknown {
  if ((opts === null)) {
    return [alias, onlyset, hasonly];
  } else {
    const kw = head(opts);
    if ((!symbolp(kw))) {
      return xaeRaise(("Module error: invalid import option in import of " + tname));
    } else {
      const ks = stringDowncase(String(kw));
      if (al_equal(ks, ":as")) {
        if ((!(alias === null))) {
          return xaeRaise(("Module error: duplicate :as option in import of " + tname));
        } else if (((!pairp(tail(opts))) || (!symbolp(head(tail(opts)))))) {
          return xaeRaise(("Module error: invalid :as option in import of " + tname));
        } else {
          const al = stringDowncase(String(head(tail(opts))));
          if ((!al_truthy(xaeModValidSegP(al)))) {
            return xaeRaise(("Module error: invalid import alias " + String(head(tail(opts)))));
          } else {
            return xaeModParseImpOpts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly);
          }
        }
      } else if (al_equal(ks, ":only")) {
        if ((al_truthy(hasonly) ||
          (!pairp(tail(opts))) ||
          (xaeProperListLenLoop(head(tail(opts)), 0n) < 0n))) {
          return xaeRaise(("Module error: invalid :only option in import of " + tname));
        } else {
          const os = xaeModParseOnlyList(head(tail(opts)), tname, expmap, new Map());
          return xaeModParseImpOpts(tail(tail(opts)), tname, expmap, alias, os, true);
        }
      } else {
        return xaeRaise(("Module error: unknown import option " + ks));
      }
    }
  }
}

/** Binds unqualified imported names while rejecting conflicts with local defs, top-level defs, top-level macros, or other imports. */
export function xaeModBindUnqualKeys(keys: XaeStrList, tname: string, curmod: unknown, localdefs: XaeStrSet, unqual: ReadonlyMap<string, XaeStrPair>, macset: XaeStrSet): ReadonlyMap<string, XaeStrPair> {
  if ((keys === null)) {
    return unqual;
  } else {
    const k = head(keys);
    if (((!(curmod === null)) && localdefs.has(k))) {
      return xaeRaise(("Module error: ambiguous import of " + k + " conflicts with local definition in " + curmod));
    } else {
      const prev = unqual.get(k);
      const nq = (tname + "/" + k);
      if (((curmod === null) && localdefs.has(k))) {
        if (macset.has(k)) {
          xaeRaise(("Module error: local definition of " + k + " conflicts with imported macro " + nq));
        } else {
          xaeRaise(("Module error: top-level definition of " + k + " conflicts with imported " + nq));
        }
      }
      if (((!(prev === null)) && (!(al_equal(tail(prev), nq))))) {
        return xaeRaise(("Module error: ambiguous unqualified import of " + k + " from " + head(prev) + " and " + tname));
      } else {
        return xaeModBindUnqualKeys(tail(keys), tname, curmod, localdefs, mapPut(unqual, k, cons(tname, nq)), macset);
      }
    }
  }
}

/** Validates an (import ...) declaration against modmap and updates unqualified bindings and alias tables. */
export function xaeModProcessImport(impform: unknown, curmod: unknown, localdefs: unknown, unqual: unknown, aliases: unknown, modmap: unknown): unknown {
  if (((xaeProperListLenLoop(impform, 0n) < 0n) ||
    (!pairp(tail(impform))) ||
    (!symbolp(head(tail(impform)))))) {
    return xaeRaise("Module error: invalid import declaration");
  } else {
    const tname = stringDowncase(String(head(tail(impform))));
    if ((!al_truthy(xaeModValidNameP(tname)))) {
      return xaeRaise(("Module error: invalid module name " + String(head(tail(impform)))));
    } else if (((!(curmod === null)) && al_equal(tname, curmod))) {
      return xaeRaise(("Module error: module cannot import itself: " + curmod));
    } else {
      const mrec = modmap.get(tname);
      if ((mrec === null)) {
        return xaeRaise(("Module error: unknown module " + tname));
      } else {
        const expmap = al_at(mrec, 0n);
        const opts = xaeModParseImpOpts(tail(tail(impform)), tname, expmap, null, new Map(), null);
        const alias = al_at(opts, 0n);
        const onlyset = al_at(opts, 1n);
        const hasonly = al_at(opts, 2n);
        const allowed = (al_truthy(hasonly) ? onlyset : expmap);
        const qallowed = ((alias === null) ? expmap : allowed);
        const apfx = ((alias === null) ? tname : alias);
        const aprev = aliases.get(apfx);
        if (((!(aprev === null)) && (!(al_equal(al_at(aprev, 0n), tname))))) {
          return xaeRaise(("Module error: duplicate import alias " + apfx));
        } else {
          const naliases = mapPut(aliases, apfx, [tname, qallowed, expmap]);
          if ((alias === null)) {
            const nunqual = xaeModBindUnqualKeys(mapKeys(allowed), tname, curmod, localdefs, unqual, al_at(mrec, 4n));
            return cons(nunqual, naliases);
          } else {
            return cons(unqual, naliases);
          }
        }
      }
    }
  }
}

/** Checks whether a symbol is both exported and declared as a struct/data type by a given module. */
export function xaeModIsExportedTypeP(tmod: string, nm: string, modmap: ReadonlyMap<string, readonly unknown[]>): boolean {
  const mrec = modmap.get(tmod);
  if ((mrec === null)) {
    return null;
  } else {
    return (al_bool((al_at(mrec, 0n)).has(nm)) && al_bool((al_at(mrec, 2n)).has(nm)));
  }
}

/** Checks whether an unqualified name resolves to a local or imported nullary ADT variant constructor. */
export function xaeModIsAdtCtorP(nm: unknown, unqual: unknown, env: unknown): unknown {
  const curmod = al_at(env, 0n);
  const adtset = al_at(env, 3n);
  const modmap = al_at(env, 6n);
  if (((!(curmod === null)) && al_eq(adtset.get(nm), sym("nullary")))) {
    return true;
  } else {
    const uhit = unqual.get(nm);
    if ((uhit === null)) {
      return null;
    } else {
      const mrec = modmap.get(head(uhit));
      if ((mrec === null)) {
        return null;
      } else {
        return (al_bool((al_at(mrec, 0n)).has(nm)) && al_eq((al_at(mrec, 3n)).get(nm), sym("nullary")));
      }
    }
  }
}

/** Qualifies a free symbol reference using lexical shadowing, alias/module lookup, and export visibility rules. */
export function xaeModRwSym(s: unknown, lex: unknown, istype: unknown, env: unknown): unknown {
  if ((!symbolp(s))) {
    return s;
  } else {
    const nm = stringDowncase(String(s));
    if ((al_equal(nm, "/") || al_equal(nm, "fx/") || al_equal(nm, "f64/") || lex.has(nm))) {
      return s;
    } else {
      const curmod = al_at(env, 0n);
      const defmap = al_at(env, 1n);
      const typmap = al_at(env, 2n);
      const unqual = al_at(env, 4n);
      const aliases = al_at(env, 5n);
      const modmap = al_at(env, 6n);
      const sl = xaeModLastSlash(nm, 0n, -1n);
      if ((sl >= 0n)) {
        const pfx = al_sub(nm, 0n, sl);
        const mem = al_sub(nm, al_wrap((sl + 1n)), al_len(nm));
        if (((al_len(pfx) === 0n) || (al_len(mem) === 0n))) {
          return xaeRaise(("Module error: invalid qualified symbol " + nm));
        } else {
          const ahit = aliases.get(pfx);
          if ((ahit === null)) {
            const mrec = modmap.get(pfx);
            if ((mrec === null)) {
              return xaeRaise(("Module error: undefined alias " + pfx + " in " + nm));
            } else if ((!(al_at(mrec, 0n)).has(mem))) {
              return xaeRaise(("Module error: symbol " + mem + " is not exported by module " + pfx));
            } else {
              return xaeRaise(("Module error: module " + pfx + " is not imported for " + nm));
            }
          } else {
            const tm = al_at(ahit, 0n);
            if ((!(al_at(ahit, 2n)).has(mem))) {
              return xaeRaise(("Module error: symbol " + mem + " is not exported by module " + tm));
            } else if ((!(al_at(ahit, 1n)).has(mem))) {
              return xaeRaise(("Module error: symbol " + mem + " is not imported from module " + tm));
            } else {
              return stringToSymbol((tm + "/" + mem));
            }
          }
        }
      } else if (al_truthy(istype)) {
        if (((!(curmod === null)) && typmap.has(nm))) {
          return stringToSymbol((curmod + "/" + nm));
        } else {
          const uhit = unqual.get(nm);
          if (((!(uhit === null)) && al_truthy(xaeModIsExportedTypeP(head(uhit), nm, modmap)))) {
            return stringToSymbol(tail(uhit));
          } else {
            return s;
          }
        }
      } else if (((!(curmod === null)) && defmap.has(nm))) {
        return stringToSymbol((curmod + "/" + nm));
      } else {
        const uhit = unqual.get(nm);
        if ((!(uhit === null))) {
          return stringToSymbol(tail(uhit));
        } else {
          return s;
        }
      }
    }
  }
}

/** Reads the active function type-parameter set stored on slot 11 of a module rewrite env, or an empty map. */
export function xaeModEnvTpset(env: readonly unknown[]): XaeStrSet {
  return al_vec_get_or(env, 11n, new Map());
}

/** Returns a copy of a module rewrite env with its active function type-parameter set replaced on slot 11. */
export function xaeModEnvWithTpset(env: readonly unknown[], tpset: XaeStrSet): readonly unknown[] {
  return [
    al_at(env, 0n),
    al_at(env, 1n),
    al_at(env, 2n),
    al_at(env, 3n),
    al_at(env, 4n),
    al_at(env, 5n),
    al_at(env, 6n),
    al_at(env, 7n),
    al_at(env, 8n),
    al_at(env, 9n),
    al_at(env, 10n),
    tpset
  ];
}

/** Qualifies user-defined struct/data/alias type names inside a type expression while leaving ! types and generics intact. */
export function xaeModRwType(texpr: unknown, tpset: unknown, env: unknown): unknown {
  if ((texpr === null)) {
    return null;
  } else if (symbolp(texpr)) {
    const s = String(texpr);
    if (((al_len(s) > 0n) && (al_at(s, 0n) === 33n))) {
      return texpr;
    } else {
      return xaeModRwSym(texpr, tpset, true, env);
    }
  } else if ((pairp(texpr) && (xaeProperListLenLoop(texpr, 0n) >= 0n))) {
    return xaeModRwTypeList(texpr, tpset, env, null);
  } else {
    return texpr;
  }
}

/** Maps xae-mod-rw-type across argument type expressions inside a compound type form. */
export function xaeModRwTypeList(xs: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaeModRwTypeList(tail(xs), tpset, env, cons(xaeModRwType(head(xs), tpset, env), acc));
  }
}

/**
 * Rewrites pattern constructor heads/nullary ADT variants to qualified names while collecting pattern-bound variables
 * (a bare top-level else clause head binds nothing; an else nested in a pattern is a variable, like the compiler).
 */
export function xaeModPatEval(pat: unknown, headp: unknown, env: unknown, pvars: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
    return cons(pat, pvars);
  } else {
    return xaeModSubpatEval(pat, headp, env, pvars);
  }
}

/** Rewrites one (sub-)pattern for xae-mod-pat-eval, collecting every bound variable (else included). */
export function xaeModSubpatEval(pat: unknown, headp: unknown, env: unknown, pvars: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return cons(pat, pvars);
  } else if (symbolp(pat)) {
    const sn = stringDowncase(String(pat));
    if ((al_equal(sn, "_") || al_equal(sn, "nil") || al_equal(sn, "t"))) {
      return cons(pat, pvars);
    } else if (al_truthy(headp)) {
      return cons(xaeModRwSym(pat, new Map(), null, env), pvars);
    } else if (((xaeModLastSlash(sn, 0n, -1n) >= 0n) || al_truthy(xaeModIsAdtCtorP(sn, al_at(env, 4n), env)))) {
      return cons(xaeModRwSym(pat, new Map(), null, env), pvars);
    } else {
      return cons(pat, mapPut(pvars, sn, true));
    }
  } else if ((!pairp(pat))) {
    return cons(pat, pvars);
  } else {
    const hd = head(pat);
    if ((!symbolp(hd))) {
      return cons(pat, pvars);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return cons(pat, pvars);
      } else if ((!al_truthy(xaeProperListP(tail(pat))))) {
        return xaeRaise((al_equal(hn, "or") ? "match: invalid or pattern" : "match: invalid pattern list"));
      } else {
        const nhd = (
          (al_equal(hn, "cons") || al_equal(hn, "vec") || al_equal(hn, "list") || al_equal(hn, "or"))
            ? hd
            : xaeModRwSym(hd, new Map(), null, env)
        );
        const res = xaeModPatList(tail(pat), env, pvars, null);
        return cons(cons(nhd, head(res)), tail(res));
      }
    }
  }
}

/** Rewrites a list of sub-patterns left-to-right, threading accumulated pattern variable bindings. */
export function xaeModPatList(xs: unknown, env: unknown, pvars: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), pvars);
  } else {
    const r1 = xaeModSubpatEval(head(xs), null, env, pvars);
    return xaeModPatList(tail(xs), env, tail(r1), cons(head(r1), acc));
  }
}

/** Adds parameter or binding variable names (bare or typed pairs) into a lexical shadowing map. */
export function xaeModAddSymsLex(xs: readonly unknown[], lex: XaeStrSet): XaeStrSet {
  if ((xs === null)) {
    return lex;
  } else {
    const x = head(xs);
    const s = (pairp(x) ? head(x) : x);
    const nlex = (symbolp(s) ? mapPut(lex, stringDowncase(String(s)), true) : lex);
    return xaeModAddSymsLex(tail(xs), nlex);
  }
}

/** Rewrites the optional type annotation on a let/let* binding LHS without renaming the bound variable. */
export function xaeModRwBndPair(b: unknown, lex: unknown, env: unknown): unknown {
  if (pairp(b)) {
    const lhs = head(b);
    if (pairp(lhs)) {
      return [head(lhs), xaeModRwType(head(tail(lhs)), xaeModEnvTpset(env), env)];
    } else {
      return lhs;
    }
  } else {
    return b;
  }
}

/** Extracts the variable symbols from a reversed list of rewritten let binding pairs. */
export function xaeModRwBndNames(rbnds: unknown, acc: unknown): unknown {
  if ((rbnds === null)) {
    return reverse(acc);
  } else {
    const lhs = head(head(rbnds));
    const s = (pairp(lhs) ? head(lhs) : lhs);
    return xaeModRwBndNames(tail(rbnds), cons(s, acc));
  }
}

/** Rewrites let/par-let/let* binding initializers and returns rewritten bindings plus the extended lexical map. */
export function xaeModRwLetBnds(bnds: unknown, lex: unknown, baselex: unknown, isstar: unknown, env: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    const rbnds = reverse(acc);
    return cons(rbnds, (al_truthy(isstar) ? lex : xaeModAddSymsLex(xaeModRwBndNames(rbnds, null), baselex)));
  } else {
    const b = head(bnds);
    const nlhs = xaeModRwBndPair(b, lex, env);
    const nrhs = xaeModRwExpr(head(tail(b)), lex, env);
    const vname = stringDowncase(String((pairp(nlhs) ? head(nlhs) : nlhs)));
    const nlex = (al_truthy(isstar) ? mapPut(lex, vname, true) : lex);
    return xaeModRwLetBnds(tail(bnds), nlex, baselex, isstar, env, cons([nlhs, nrhs], acc));
  }
}

/** Rewrites test and body expressions across every clause of a cond form. */
export function xaeModRwCondCls(cls: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    return xaeModRwCondCls(tail(cls), lex, env, cons(xaeModRwExprs(head(cls), lex, env), acc));
  }
}

/** Rewrites case clause bodies while leaving literal datum keys untouched. */
export function xaeModRwCaseCls(cls: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    const cl = head(cls);
    return xaeModRwCaseCls(tail(cls), lex, env, cons(cons(head(cl), xaeModRwExprs(tail(cl), lex, env)), acc));
  }
}

/** Rewrites match and recv-match clauses (including :after timeouts) with per-arm pattern-bound lexical scopes. */
export function xaeModRwMatchCls(cls: unknown, isrecv: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    const cl = head(cls);
    if ((al_truthy(isrecv) &&
      pairp(head(cl)) &&
      symbolp(head(head(cl))) &&
      al_equal(stringDowncase(String(head(head(cl)))), ":after"))) {
      const a0 = head(cl);
      const nt = xaeModRwExpr(head(tail(a0)), lex, env);
      const nb = xaeModRwExprs(tail(cl), lex, env);
      return xaeModRwMatchCls(tail(cls), isrecv, lex, env, cons(cons([sym(":after"), nt], nb), acc));
    } else {
      const pr = xaeModPatEval(head(cl), null, env, lex);
      const npat = head(pr);
      const clex = tail(pr);
      const nb = xaeModRwExprs(tail(cl), clex, env);
      return xaeModRwMatchCls(tail(cls), isrecv, lex, env, cons(cons(npat, nb), acc));
    }
  }
}

/** Extends lexical scope with function parameter names and rewrites parameter type/refinement expressions. */
export function xaeModRwParams(ps: unknown, lex: unknown, env: unknown): unknown {
  const nlex = xaeModAddSymsLex(ps, lex);
  return cons(xaeModRwParamsLoop(ps, nlex, env, null), nlex);
}

/** Rewrites parameter type annotations and optional refinement predicates for each parameter entry. */
export function xaeModRwParamsLoop(ps: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if (pairp(p)) {
      const nt = xaeModRwType(head(tail(p)), xaeModEnvTpset(env), env);
      if ((pairp(tail(p)) && pairp(tail(tail(p))))) {
        const np = xaeModRwExpr(nth(2n, p), lex, env);
        return xaeModRwParamsLoop(tail(ps), lex, env, cons([head(p), nt, np], acc));
      } else {
        return xaeModRwParamsLoop(tail(ps), lex, env, cons([head(p), nt], acc));
      }
    } else {
      return xaeModRwParamsLoop(tail(ps), lex, env, cons(p, acc));
    }
  }
}

/**
 * ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
 * whose result reaches a macro result) can become part of an expansion ----
 * fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
 * not positively know to be consumed as data). The only constructs that stop the flow are listed in
 * xae-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
 * the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
 * templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
 * set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
 * Identifies data-consuming primitives (comparisons, predicates, math, string builders) that halt template flow.
 */
export function xaeMflConsumeP(hn: unknown): unknown {
  return (
    al_equal(hn, "equal") ||
    (
      al_equal(hn, "eq") ||
      (
        al_equal(hn, "null") ||
        (
          al_equal(hn, "not") ||
          (
            al_equal(hn, "pairp") ||
            (
              al_equal(hn, "symbolp") ||
              (
                al_equal(hn, "numberp") ||
                (
                  al_equal(hn, "stringp") ||
                  (
                    al_equal(hn, "atom") ||
                    (
                      al_equal(hn, "length") ||
                      (
                        al_equal(hn, "len") ||
                        (
                          al_equal(hn, "has") ||
                          (
                            al_equal(hn, "map-has") ||
                            (
                              al_equal(hn, "str") ||
                              (
                                al_equal(hn, "cat") ||
                                (
                                  al_equal(hn, "format-sexp") ||
                                  (
                                    al_equal(hn, "error") ||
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
                                                al_equal(hn, "+") ||
                                                (
                                                  al_equal(hn, "-") ||
                                                  (
                                                    al_equal(hn, "*") ||
                                                    (
                                                      al_equal(hn, "/") ||
                                                      (
                                                        al_equal(hn, "mod") ||
                                                        (
                                                          al_equal(hn, "fx=") ||
                                                          (
                                                            al_equal(hn, "fx<") ||
                                                            (
                                                              al_equal(hn, "fx>") ||
                                                              (al_equal(hn, "fx<=") || (al_equal(hn, "fx>=") || (al_equal(hn, "fx+") || al_equal(hn, "fx-"))))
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

/** results are (parts of) their arguments: the arguments flow when the call's value does */
export function xaeMflDeriveP(hn: unknown): unknown {
  return (
    al_equal(hn, "car") ||
    (
      al_equal(hn, "cdr") ||
      (
        al_equal(hn, "cadr") ||
        (
          al_equal(hn, "cddr") ||
          (
            al_equal(hn, "caar") ||
            (
              al_equal(hn, "nth") ||
              (
                al_equal(hn, "first") ||
                (
                  al_equal(hn, "second") ||
                  (al_equal(hn, "third") || (al_equal(hn, "rest") || al_equal(hn, "last")))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Recognizes lookup primitives (assoc, member, map-get, get) whose quoted probe keys are data, not templates. */
export function xaeMflLookupP(hn: unknown): unknown {
  return (
    al_equal(hn, "assoc") ||
    (al_equal(hn, "member") || (al_equal(hn, "map-get") || al_equal(hn, "get")))
  );
}

/** Pointer-identity membership test used to recognize flow-tagged AST template nodes without structural equality. */
export function xaeMflMemq<A>(x: A, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_eq(x, head(xs))) {
    return true;
  } else {
    return xaeMflMemq(x, tail(xs));
  }
}

/** Checks whether a symbol's lowercase name is in the set of flowing variable/helper names. */
export function xaeMflNameInP(v: unknown, fv: unknown): unknown {
  return (
    symbolp(v) &&
    (al_bool((!(v === null))) && al_bool((!(fv.get(stringDowncase(String(v))) === null))))
  );
}

/** Checks whether any variable in a bind/mv-let target list is in the flowing-names set. */
export function xaeMflNamesInP(vs: unknown, fv: unknown): unknown {
  if ((pairp(vs) === null)) {
    return null;
  } else if (al_truthy(xaeMflNameInP(head(vs), fv))) {
    return true;
  } else {
    return xaeMflNamesInP(tail(vs), fv);
  }
}

/** Recognizes (quote ...) AST nodes during macro template flow analysis. */
export function xaeMflQuoteFormP(x: unknown): unknown {
  return (
    pairp(x) &&
    (symbolp(head(x)) && (al_equal(stringDowncase(String(head(x))), "quote") && pairp(tail(x))))
  );
}

/** Recognizes quoted def/defun/def-/defun-local/defmacro keywords so emitted definition names stay use-site local. */
export function xaeMflDefinerQuoteP(x: unknown): unknown {
  return (
    al_truthy(xaeMflQuoteFormP(x))
      ? (
        symbolp(nth(1n, x))
          ? (() => {
            const s = stringDowncase(String(nth(1n, x)));
            return (
              al_equal(s, "def") ||
              (
                al_equal(s, "defun") ||
                (al_equal(s, "def-") || (al_equal(s, "defun-local") || al_equal(s, "defmacro")))
              )
            );
          })()
          : null
      )
      : null
  );
}

/** Mutual-recursion helper dispatching sub-expression flow analysis to xae-mfl-expr. */
export function xaeMflSub(e: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  return xaeMflExpr(e, fl, fv, acc);
}

/** Runs flow analysis across every expression in a list with a uniform flowing flag. */
export function xaeMflList(xs: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xaeMflList(tail(xs), fl, fv, xaeMflSub(head(xs), fl, fv, acc));
  } else {
    return acc;
  }
}

/**
 * lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
 * a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
 * plain probe, so it is not a template and the helpers building it keep their run-time values
 * Recognizes non-quote call expressions when detecting computed lookup tables probed by quoted keys.
 */
export function xaeMflCallFormP(x: unknown): unknown {
  return (pairp(x) && (symbolp(head(x)) && al_bool((!al_truthy(xaeMflQuoteFormP(x))))));
}

/** Checks whether any argument to a lookup call is a quoted probe literal. */
export function xaeMflAnyQuoteP(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaeMflQuoteFormP(head(xs)))) {
    return true;
  } else {
    return xaeMflAnyQuoteP(tail(xs));
  }
}

/** Analyzes lookup arguments so quoted probes and computed tables probed by quoted keys do not flow as templates. */
export function xaeMflLookupArgsIn(xs: unknown, fl: unknown, qp: unknown, fv: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xaeMflLookupArgsIn(tail(xs), fl, qp, fv, xaeMflSub(head(xs), (
      al_truthy(fl)
        ? (
          al_bool((!al_truthy(xaeMflQuoteFormP(head(xs))))) &&
          al_bool((!(al_truthy(qp) && al_truthy(xaeMflCallFormP(head(xs))))))
        )
        : null
    ), fv, acc));
  } else {
    return acc;
  }
}

/** Entry wrapper analyzing assoc/member/map-get/get arguments for data-vs-template flow. */
export function xaeMflLookupArgs(xs: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  return xaeMflLookupArgsIn(xs, fl, xaeMflAnyQuoteP(xs), fv, acc);
}

/** (list 'def 'name ...) builds a definition: the quoted name belongs to the use site */
export function xaeMflListArgs(xs: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(xs) && al_truthy(xaeMflDefinerQuoteP(head(xs))) && pairp(tail(xs)))) {
    return xaeMflList(tail(tail(xs)), true, fv, xaeMflSub(nth(1n, xs), al_bool((!(al_truthy(xaeMflQuoteFormP(nth(1n, xs)))))), fv, acc));
  } else {
    return xaeMflList(xs, true, fv, acc);
  }
}

/** Iterative quasiquote walker that propagates flow into depth-0 unquote holes except under quoted holes ',x. */
export function xaeMflQqLoop(stk: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const top = head(stk);
    const q = head(top);
    const depth = tail(top);
    const rem = tail(stk);
    if ((pairp(q) === null)) {
      return xaeMflQqLoop(rem, fl, fv, acc);
    } else {
      const hd = head(q);
      const tl = tail(q);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(String(hd)), "unquote") ||
          al_equal(stringDowncase(String(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if (al_equal(depth, 0n)) {
          return xaeMflQqLoop(rem, fl, fv, xaeMflSub(head(tl), fl, fv, acc));
        } else {
          return xaeMflQqLoop(cons(cons(head(tl), (depth - 1n)), rem), fl, fv, acc);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(String(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xaeMflQqLoop(cons(cons(head(tl), (depth + 1n)), rem), fl, fv, acc);
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(String(hd)), "quote") &&
        al_equal(depth, 0n) &&
        pairp(tl) &&
        (tail(tl) === null) &&
        al_truthy(xaeMtpHoleP(head(tl))))) {
        return xaeMflQqLoop(rem, fl, fv, xaeMflSub(nth(1n, head(tl)), null, fv, acc));
      } else {
        return xaeMflQqLoop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc);
      }
    }
  }
}

/** Analyzes cond clauses treating tests as non-flowing conditions and trailing bodies as flowing with the cond. */
export function xaeMflClauses(cls: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else {
    const cl = head(cls);
    return xaeMflClauses(tail(cls), fl, fv, ((pairp(cl) === null) ? acc : ((pairp(tail(cl)) === null) ? xaeMflSub(head(cl), fl, fv, acc) : xaeMflList(tail(cl), fl, fv, xaeMflSub(head(cl), null, fv, acc)))));
  }
}

/** Analyzes case/match/recv-match arm bodies while ignoring pattern/key heads. */
export function xaeMflBodyClauses(cls: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return acc;
  } else {
    const cl = head(cls);
    return xaeMflBodyClauses(tail(cls), fl, fv, (pairp(cl) ? xaeMflList(tail(cl), fl, fv, acc) : acc));
  }
}

/** Propagates flow to a let binding's initializer only if the bound variable itself is in the flowing-names set. */
export function xaeMflLetBnds(bnds: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return acc;
  } else {
    const b = head(bnds);
    return xaeMflLetBnds(tail(bnds), fv, (
      (pairp(b) && pairp(tail(b)))
        ? xaeMflSub(nth(1n, b), xaeMflNameInP((pairp(head(b)) ? head(head(b)) : head(b)), fv), fv, acc)
        : acc
    ));
  }
}

/** Records flowing call nodes/callee names and routes argument flow according to consume/derive/lookup/list rules. */
export function xaeMflCall(e: unknown, hd: unknown, hn: unknown, tl: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  const acc1 = ((al_truthy(fl) && (!(hd === null))) ? cons(e, cons(hn, acc)) : acc);
  if (al_truthy(xaeMflConsumeP(hn))) {
    return xaeMflList(tl, null, fv, acc1);
  } else if (al_truthy(xaeMflDeriveP(hn))) {
    return xaeMflList(tl, fl, fv, acc1);
  } else if (al_truthy(xaeMflLookupP(hn))) {
    return xaeMflLookupArgs(tl, fl, fv, acc1);
  } else if ((al_equal(hn, "map-get-or") || al_equal(hn, "get-or"))) {
    if ((pairp(tl) && pairp(tail(tl)))) {
      const acc2 = xaeMflLookupArgs([head(tl), head(tail(tl))], fl, fv, acc1);
      return xaeMflList(tail(tail(tl)), fl, fv, acc2);
    } else {
      return xaeMflList(tl, fl, fv, acc1);
    }
  } else if (al_equal(hn, "list")) {
    return xaeMflListArgs(tl, fv, acc1);
  } else {
    return xaeMflList(tl, true, fv, acc1);
  }
}

/** Core flow-analysis visitor collecting quasiquote/quoted-symbol template nodes and flowing variable/helper names. */
export function xaeMflExpr(e: unknown, fl: unknown, fv: unknown, acc: unknown): unknown {
  if (symbolp(e)) {
    if ((al_truthy(fl) && (!(e === null)))) {
      return cons(stringDowncase(String(e)), acc);
    } else {
      return acc;
    }
  } else if ((pairp(e) === null)) {
    return acc;
  } else {
    const hd = head(e);
    const tl = tail(e);
    if ((symbolp(hd) === null)) {
      return xaeMflList(e, true, fv, acc);
    } else {
      const hn = stringDowncase(String(hd));
      if (al_equal(hn, "__xa_vec_lit")) {
        return acc;
      } else if (al_equal(hn, "quote")) {
        if ((al_truthy(fl) && pairp(tl) && symbolp(head(tl)) && (!(head(tl) === null)))) {
          return cons(e, acc);
        } else {
          return acc;
        }
      } else if (al_equal(hn, "quasiquote")) {
        if ((pairp(tl) && (tail(tl) === null))) {
          return xaeMflQqLoop([cons(head(tl), 0n)], fl, fv, (al_truthy(fl) ? cons(e, acc) : acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "if")) {
        if (pairp(tl)) {
          return xaeMflList(tail(tl), fl, fv, xaeMflSub(head(tl), null, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "cond")) {
        return xaeMflClauses(tl, fl, fv, acc);
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
        if (pairp(tl)) {
          return xaeMflList(tail(tl), fl, fv, xaeMflLetBnds(head(tl), fv, acc));
        } else {
          return acc;
        }
      } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
        if ((pairp(tl) && pairp(tail(tl)))) {
          return xaeMflList(tail(tail(tl)), fl, fv, xaeMflSub(nth(1n, tl), xaeMflNamesInP(head(tl), fv), fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(tl)) {
          return xaeMflList(tail(tl), fl, fv, acc);
        } else {
          return acc;
        }
      } else if (al_equal(hn, "case")) {
        if (pairp(tl)) {
          return xaeMflBodyClauses(tail(tl), fl, fv, xaeMflSub(head(tl), null, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "match")) {
        if (pairp(tl)) {
          return xaeMflBodyClauses(tail(tl), fl, fv, xaeMflSub(head(tl), true, fv, acc));
        } else {
          return acc;
        }
      } else if (al_equal(hn, "recv-match")) {
        return xaeMflBodyClauses(tl, fl, fv, acc);
      } else if ((al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "progn") ||
        al_equal(hn, "values") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "future") ||
        al_equal(hn, "->>"))) {
        return xaeMflList(tl, fl, fv, acc);
      } else {
        return xaeMflCall(e, hd, hn, tl, fl, fv, acc);
      }
    }
  }
}

/** Analyzes a function/macro body so only the final tail expression flows into its return value. */
export function xaeMflBodyLoop(xs: unknown, fv: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return acc;
  } else if ((pairp(tail(xs)) === null)) {
    return xaeMflSub(head(xs), true, fv, acc);
  } else {
    return xaeMflBodyLoop(tail(xs), fv, xaeMflSub(head(xs), null, fv, acc));
  }
}

/** body forms of a (def name params [-> ret] [!caps] body...) form */
export function xaeMflDefBody(f: unknown): unknown {
  const after = tail(tail(tail(f)));
  const hasret = (pairp(after) && (symbolp(head(after)) && al_equal(stringDowncase(String(head(after))), "->")));
  const after1 = (al_truthy(hasret) ? tail(tail(after)) : after);
  const hascap = (
    pairp(after1)
      ? (
        pairp(tail(after1))
          ? al_or(
            xaeSymBangP(head(after1)),
            () => (pairp(head(after1)) ? xaeSymBangP(head(head(after1))) : null)
          )
          : null
      )
      : null
  );
  if (al_truthy(hascap)) {
    return tail(after1);
  } else {
    return after1;
  }
}

/**
 * the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
 * helper functions only when some flowing position names them (name in fv)
 */
export function xaeMflSpecs(forms: unknown, acc: unknown): unknown {
  if ((pairp(forms) === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xaeMflSpecs(tail(forms), (
      (pairp(f) && symbolp(head(f)) && pairp(tail(f)) && pairp(tail(tail(f))))
        ? (() => {
          const hn = stringDowncase(String(head(f)));
          if ((al_equal(hn, "defmacro") && symbolp(nth(1n, f)))) {
            return cons([true, "", tail(tail(tail(f)))], acc);
          } else if (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            (!(xaeDefHdrName(nth(1n, f)) === null)))) {
            return cons([null, stringDowncase(String(xaeDefHdrName(nth(1n, f)))), xaeMflDefBody(f)], acc);
          } else {
            return acc;
          }
        })()
        : acc
    ));
  }
}

/** Checks whether a module defines at least one defmacro so hygiene flow analysis can be skipped otherwise. */
export function xaeMflHasMacroP(specs: unknown): unknown {
  if ((specs === null)) {
    return null;
  } else if (al_truthy(head(head(specs)))) {
    return true;
  } else {
    return xaeMflHasMacroP(tail(specs));
  }
}

/** Runs one flow-analysis pass over all module macros and any helper functions currently marked flowing. */
export function xaeMflPass(specs: unknown, fv: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return acc;
  } else {
    const sp = head(specs);
    return xaeMflPass(tail(specs), fv, (
      (al_truthy(nth(0n, sp)) || (!(fv.get(nth(1n, sp)) === null)))
        ? xaeMflBodyLoop(nth(2n, sp), fv, acc)
        : acc
    ));
  }
}

/** Adds newly discovered flowing variable and helper names into the fixpoint set fv. */
export function xaeMflGrow(acc: unknown, fv: unknown): unknown {
  if ((acc === null)) {
    return fv;
  } else if ((stringp(head(acc)) && (fv.get(head(acc)) === null))) {
    return xaeMflGrow(tail(acc), mapPut(fv, head(acc), true));
  } else {
    return xaeMflGrow(tail(acc), fv);
  }
}

/** Filters collected flow-analysis entries down to the pair AST nodes representing hygienic templates. */
export function xaeMflNodes(acc: unknown, out: unknown): unknown {
  if ((acc === null)) {
    return out;
  } else if (pairp(head(acc))) {
    return xaeMflNodes(tail(acc), cons(head(acc), out));
  } else {
    return xaeMflNodes(tail(acc), out);
  }
}

/** Iterates flow-analysis passes until the flowing-names set reaches a fixpoint, returning (fv . template-nodes). */
export function xaeMflFix(specs: unknown, fv: unknown): unknown {
  const acc = xaeMflPass(specs, fv, null);
  const nf = xaeMflGrow(acc, fv);
  if (al_eq(nf, fv)) {
    return cons(fv, xaeMflNodes(acc, null));
  } else {
    return xaeMflFix(specs, nf);
  }
}

/** (flowing-names . template-nodes) of a module body (list of forms) */
export function xaeMflModule(forms: unknown): unknown {
  const specs = xaeMflSpecs(forms, null);
  if (al_truthy(xaeMflHasMacroP(specs))) {
    return xaeMflFix(specs, new Map());
  } else {
    return cons(new Map(), null);
  }
}

/**
 * ---- scope-aware template walker ----
 * Recognizes unary (unquote ...) and (unquote-splicing ...) holes inside a quasiquote template.
 */
export function xaeMtpHoleP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        symbolp(head(x))
          ? (
            pairp(tail(x))
              ? (
                (tail(tail(x)) === null)
                  ? (() => {
                    const hn = stringDowncase(String(head(x)));
                    return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
                  })()
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Rewrites the expression inside an unquote/unquote-splicing hole using the macro's own lexical scope. */
export function xaeMtpHole(x: unknown, mlex: unknown, env: unknown): unknown {
  return [head(x), xaeModRwExpr(nth(1n, x), mlex, env)];
}

/** template data / unsupported shapes: nothing is renamed, only unquote holes are processed */
export function xaeMtpOpaque(f: unknown, mlex: unknown, env: unknown): unknown {
  return xaeModRwQq(f, 0n, mlex, env);
}

/** Qualifies a free template symbol in the defining module, leaving unknown-prefix slash symbols untouched. */
export function xaeMtpSym(s: unknown, sc: unknown, env: unknown): unknown {
  const nm = stringDowncase(String(s));
  const sl = xaeModLastSlash(nm, 0n, -1n);
  if (((sl >= 0n) && ((sl <= 0n) || ((al_at(env, 5n)).get(al_sub(nm, 0n, sl)) === null)))) {
    return s;
  } else {
    return xaeModRwSym(s, sc, null, env);
  }
}

/** Records a template-introduced binder (skipping &rest and unquote holes) into the template lexical scope. */
export function xaeMtpBind(x: unknown, sc: unknown): unknown {
  const s = ((pairp(x) && (xaeMtpHoleP(x) === null)) ? head(x) : x);
  if ((symbolp(s) && (!(s === null)) && (!(al_equal(stringDowncase(String(s)), "&rest"))))) {
    return mapPut(sc, stringDowncase(String(s)), true);
  } else {
    return sc;
  }
}

/** Reverses accumulated template elements onto a possibly dotted tail without losing improper-list shape. */
export function xaeMtpRevOnto(acc: unknown, tail_2: unknown): unknown {
  if ((acc === null)) {
    return tail_2;
  } else {
    return xaeMtpRevOnto(tail(acc), cons(head(acc), tail_2));
  }
}

/** Mutual-recursion helper dispatching template sub-form rewriting to xae-mtp-expr. */
export function xaeMtpSub(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  return xaeMtpExpr(f, sc, mlex, env);
}

/** Rewrites a sequence of template expressions while preserving dotted tails and tail unquote holes. */
export function xaeMtpListLoop(xs: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaeMtpRevOnto(acc, xs);
  } else if (al_truthy(xaeMtpHoleP(xs))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(xs, mlex, env));
  } else {
    return xaeMtpListLoop(tail(xs), sc, mlex, env, cons(xaeMtpSub(head(xs), sc, mlex, env), acc));
  }
}

/** Rewrites a list of template sub-expressions under the current template and macro lexical scopes. */
export function xaeMtpList(xs: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  return xaeMtpListLoop(xs, sc, mlex, env, null);
}

/**
 * names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
 * typed pairs (name type [default]) and unquote holes
 */
export function xaeMtpParamsOk(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if (al_truthy(xaeMtpHoleP(ps))) {
    return true;
  } else {
    const p = head(ps);
    if ((symbolp(p) ||
      al_truthy(xaeMtpHoleP(p)) ||
      (pairp(p) &&
        symbolp(head(p)) &&
        pairp(tail(p)) &&
        al_truthy(xaeProperListP(p)) &&
        (xaeProperListLenLoop(p, 0n) <= 3n)))) {
      return xaeMtpParamsOk(tail(ps));
    } else {
      return null;
    }
  }
}

/** Maps xae-mtp-rw-type across compound type arguments inside a hygienic macro template. */
export function xaeMtpRwTypeList(xs: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaeMtpRwTypeList(tail(xs), mlex, env, cons(xaeMtpRwType(head(xs), mlex, env), acc));
  }
}

/** Rewrites a type expression inside a macro template, honoring unquote holes and active generic tparams. */
export function xaeMtpRwType(texpr: unknown, mlex: unknown, env: unknown): unknown {
  if ((texpr === null)) {
    return null;
  } else if (al_truthy(xaeMtpHoleP(texpr))) {
    return xaeMtpHole(texpr, mlex, env);
  } else if (symbolp(texpr)) {
    return xaeModRwType(texpr, xaeModEnvTpset(env), env);
  } else if ((pairp(texpr) && al_truthy(xaeProperListP(texpr)))) {
    return xaeMtpRwTypeList(texpr, mlex, env, null);
  } else {
    return xaeMtpOpaque(texpr, mlex, env);
  }
}

/** Checks that every type parameter entry in a template generic def header is a non-nil symbol or unquote hole. */
export function xaeMtpHdrTpsOk(tps: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else if ((pairp(tps) === null)) {
    return null;
  } else if (((symbolp(head(tps)) && (!(head(tps) === null))) || al_truthy(xaeMtpHoleP(head(tps))))) {
    return xaeMtpHdrTpsOk(tail(tps));
  } else {
    return null;
  }
}

/** Checks whether a template def header is a valid plain name, unquote hole, or generic (name tp1 ...) list. */
export function xaeMtpHdrOk(hdr: unknown): unknown {
  return (
    (symbolp(hdr) && (!(hdr === null)))
      ? true
      : al_or(
        xaeMtpHoleP(hdr),
        () => (
          pairp(hdr)
            ? (
              al_truthy(xaeProperListP(hdr))
                ? (
                  pairp(tail(hdr))
                    ? (
                      al_truthy(((symbolp(head(hdr)) && (!(head(hdr) === null))) ? true : xaeMtpHoleP(head(hdr))))
                        ? xaeMtpHdrTpsOk(tail(hdr))
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
      )
  );
}

/** Collects literal type-parameter names from a template generic def header into a tpset map. */
export function xaeMtpHdrTpset(tps: unknown, acc: XaeStrSet): XaeStrSet {
  if ((pairp(tps) === null)) {
    return acc;
  } else if ((symbolp(head(tps)) && (!(head(tps) === null)))) {
    return xaeMtpHdrTpset(tail(tps), mapPut(acc, stringDowncase(String(head(tps))), true));
  } else {
    return xaeMtpHdrTpset(tail(tps), acc);
  }
}

/** Rewrites unquote holes inside a generic template def header while leaving literal name and tparams intact. */
export function xaeMtpRwHdrList(xs: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    return xaeMtpRwHdrList(tail(xs), mlex, env, cons((al_truthy(xaeMtpHoleP(x)) ? xaeMtpHole(x, mlex, env) : x), acc));
  }
}

/** Rewrites a plain or generic template def header, processing only unquote holes. */
export function xaeMtpRwHdr(hdr: unknown, mlex: unknown, env: unknown): unknown {
  if (al_truthy(xaeMtpHoleP(hdr))) {
    return xaeMtpHole(hdr, mlex, env);
  } else if (pairp(hdr)) {
    return xaeMtpRwHdrList(hdr, mlex, env, null);
  } else {
    return hdr;
  }
}

/** Rewrites a template def's -> return type or (T pred) refinement hygienically under the def's tpset and scope. */
export function xaeMtpRwRet(rawret: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  if (al_truthy(xaeMtpHoleP(rawret))) {
    return xaeMtpHole(rawret, mlex, env);
  } else {
    const typs = xaeModAllTypesMap(env);
    const aliases = al_at(env, 5n);
    const modmap = al_at(env, 6n);
    const tpset = xaeModEnvTpset(env);
    if ((pairp(rawret) && (xaeProperListLenLoop(rawret, 0n) === 2n))) {
      const t0 = head(rawret);
      const p0 = head(tail(rawret));
      const resTp = al_bool(tpset.has("result"));
      const hasRes = ((!al_truthy(resTp)) ? xaeRetMentionsResultP(p0) : null);
      if (al_truthy(xaeMtpHoleP(p0))) {
        return xaeMtpRwType(rawret, mlex, env);
      } else if (((!al_truthy(resTp)) && al_eq(p0, sym("result")))) {
        return [xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)];
      } else if ((!pairp(p0))) {
        return xaeMtpRwType(rawret, mlex, env);
      } else if ((symbolp(t0) && (!(t0 === null)))) {
        const ts = stringDowncase(String(t0));
        if ((al_equal(ts, "values") ||
          al_equal(ts, "fn") ||
          al_equal(ts, "function") ||
          al_equal(ts, "struct"))) {
          return xaeMtpRwType(rawret, mlex, env);
        } else if ((al_equal(ts, "list") ||
          al_equal(ts, "vec") ||
          al_equal(ts, "pvec") ||
          al_equal(ts, "!vec") ||
          al_equal(ts, "map") ||
          al_equal(ts, "!map") ||
          al_equal(ts, "pair"))) {
          if ((al_truthy(hasRes) || al_truthy(xaeRetPredHeadP(p0)))) {
            return [xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)];
          } else {
            return xaeMtpRwType(rawret, mlex, env);
          }
        } else {
          const ar = xaeModLookupTypeArity(ts, typs, aliases, modmap);
          if (((!(ar === null)) && (ar > 0n))) {
            if (((ar === 1n) &&
              (!al_truthy(hasRes)) &&
              al_truthy(xaeModTypeExprP(p0, typs, aliases, modmap, tpset)))) {
              return xaeMtpRwType(rawret, mlex, env);
            } else if (al_truthy(hasRes)) {
              return [xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)];
            } else {
              return xaeMtpRwType(rawret, mlex, env);
            }
          } else if (al_truthy(xaeModTypeExprP(rawret, typs, aliases, modmap, tpset))) {
            return xaeMtpRwType(rawret, mlex, env);
          } else {
            return [xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)];
          }
        }
      } else {
        return [xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)];
      }
    } else {
      return xaeMtpRwType(rawret, mlex, env);
    }
  }
}

/** Collects literal parameter names before rewriting refinements, leaving unquote holes opaque. */
export function xaeMtpParamsScope(ps: unknown, sc: unknown): unknown {
  if (((pairp(ps) === null) || al_truthy(xaeMtpHoleP(ps)))) {
    return sc;
  } else {
    return xaeMtpParamsScope(tail(ps), xaeMtpBind(head(ps), sc));
  }
}

/** Rewrites template parameter types, in-scope refinements, and unquote holes. */
export function xaeMtpParamsLoop(ps: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaeMtpRevOnto(acc, ps);
  } else if (al_truthy(xaeMtpHoleP(ps))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(ps, mlex, env));
  } else {
    const p = head(ps);
    return xaeMtpParamsLoop(tail(ps), sc, mlex, env, cons(
      (al_truthy(xaeMtpHoleP(p)) ? xaeMtpHole(p, mlex, env) : (pairp(p) ? (
        pairp(tail(tail(p)))
          ? [head(p), xaeMtpRwType(nth(1n, p), mlex, env), xaeMtpSub(nth(2n, p), sc, mlex, env)]
          : [head(p), xaeMtpRwType(nth(1n, p), mlex, env)]
      ) : p)),
      acc
    ));
  }
}

/** Returns rewritten template parameters and their scope for the surrounding body and contracts. */
export function xaeMtpParams(ps: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  const psc = xaeMtpParamsScope(ps, sc);
  return cons(xaeMtpParamsLoop(ps, psc, mlex, env, null), psc);
}

/** Scope-aware template rewriter for (lambda params body...), falling back to opaque on non-standard shapes. */
export function xaeMtpLambda(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  if ((pairp(tail(f)) && al_truthy(xaeMtpParamsOk(nth(1n, f))))) {
    const pr = xaeMtpParams(nth(1n, f), sc, mlex, env);
    return cons(head(f), cons(head(pr), xaeMtpList(tail(tail(f)), tail(pr), mlex, env)));
  } else {
    return xaeMtpOpaque(f, mlex, env);
  }
}

/** Rewrites leading requires/ensures/decreases clauses of a template def body, scoping result only inside ensures. */
export function xaeMtpContractsBody(xs: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaeMtpRevOnto(acc, xs);
  } else if (al_truthy(xaeMtpHoleP(xs))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(xs, mlex, env));
  } else {
    const f = head(xs);
    if (al_truthy(xaeMtpHoleP(f))) {
      return xaeMtpContractsBody(tail(xs), sc, mlex, env, cons(xaeMtpHole(f, mlex, env), acc));
    } else if (((!(tail(xs) === null)) && pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "ensures")) {
        return xaeMtpContractsBody(tail(xs), sc, mlex, env, cons(cons(head(f), xaeMtpList(tail(f), mapPut(sc, "result", true), mlex, env)), acc));
      } else if ((al_equal(hn, "requires") || al_equal(hn, "decreases"))) {
        return xaeMtpContractsBody(tail(xs), sc, mlex, env, cons(cons(head(f), xaeMtpList(tail(f), sc, mlex, env)), acc));
      } else {
        return xaeMtpListLoop(xs, sc, mlex, env, acc);
      }
    } else {
      return xaeMtpListLoop(xs, sc, mlex, env, acc);
    }
  }
}

/** (def name|(name tp1 ...) params [-> ret] [!caps] body...) emitted by a template: name/tparams belong to use site; params scope contracts/body (`result` only in return refinements and `ensures`). */
export function xaeMtpDef(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const after = ((pairp(tail(f)) && pairp(tail(tail(f)))) ? tail(tail(tail(f))) : null);
  const isdm = al_equal(stringDowncase(String(head(f))), "defmacro");
  if ((pairp(tail(f)) &&
    pairp(tail(tail(f))) &&
    al_truthy(xaeMtpHdrOk(hdr)) &&
    (symbolp(hdr) || al_truthy(xaeMtpHoleP(hdr)) || (!al_truthy(isdm))) &&
    al_truthy(xaeMtpParamsOk(nth(2n, f))))) {
    const hasret = (
      al_bool((!al_truthy(isdm))) &&
      (pairp(after) && (symbolp(head(after)) && al_equal(stringDowncase(String(head(after))), "->")))
    );
    const retok = (al_bool((!al_truthy(hasret))) || (pairp(tail(after)) && pairp(tail(tail(after)))));
    if ((!al_truthy(retok))) {
      return xaeMtpOpaque(f, mlex, env);
    } else {
      const tpset = (
        (pairp(hdr) && (!al_truthy(xaeMtpHoleP(hdr))))
          ? xaeMtpHdrTpset(tail(hdr), new Map())
          : new Map()
      );
      const env1 = xaeModEnvWithTpset(env, tpset);
      const pr = xaeMtpParams(nth(2n, f), sc, mlex, env1);
      const bsc = tail(pr);
      const nhdr = xaeMtpRwHdr(hdr, mlex, env);
      const nret = (
        al_truthy(hasret)
          ? xaeMtpRwRet(head(tail(after)), mapPut(bsc, "result", true), mlex, env1)
          : null
      );
      const after1 = (al_truthy(hasret) ? tail(tail(after)) : after);
      const hascap = (
        (!al_truthy(isdm))
          ? (
            pairp(after1)
              ? (
                pairp(tail(after1))
                  ? al_or(
                    xaeSymBangP(head(after1)),
                    () => (pairp(head(after1)) ? xaeSymBangP(head(head(after1))) : null)
                  )
                  : null
              )
              : null
          )
          : null
      );
      const rem = (al_truthy(hascap) ? tail(after1) : after1);
      const nbody = (
        al_truthy(isdm)
          ? xaeMtpList(rem, bsc, mlex, env1)
          : xaeMtpContractsBody(rem, bsc, mlex, env1, null)
      );
      const wcap = (al_truthy(hascap) ? cons(head(after1), nbody) : nbody);
      const nrest = (al_truthy(hasret) ? cons(head(after), cons(nret, wcap)) : wcap);
      return cons(head(f), cons(nhdr, cons(head(pr), nrest)));
    }
  } else {
    return xaeMtpOpaque(f, mlex, env);
  }
}

/** Validates that a template let/let* binding list has standard symbol, hole, or (lhs init) entries. */
export function xaeMtpBndsOk(bnds: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    return null;
  } else {
    const b = head(bnds);
    if (((symbolp(b) && (!(b === null))) ||
      al_truthy(xaeMtpHoleP(b)) ||
      (pairp(b) &&
        al_truthy(xaeProperListP(b)) &&
        pairp(tail(b)) &&
        (tail(tail(b)) === null) &&
        (symbolp(head(b)) ||
          al_truthy(xaeMtpHoleP(head(b))) ||
          (pairp(head(b)) &&
            symbolp(head(head(b))) &&
            pairp(tail(head(b))) &&
            (tail(tail(head(b))) === null)))))) {
      return xaeMtpBndsOk(tail(bnds));
    } else {
      return null;
    }
  }
}

/** rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body) */
export function xaeMtpBndsLoop(bnds: unknown, sc: unknown, isstar: unknown, nsc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(reverse(acc), nsc);
  } else {
    const b = head(bnds);
    if (al_truthy(xaeMtpHoleP(b))) {
      return xaeMtpBndsLoop(tail(bnds), sc, isstar, nsc, mlex, env, cons(xaeMtpHole(b, mlex, env), acc));
    } else if (pairp(b)) {
      const lhs = head(b);
      const init = xaeMtpSub(nth(1n, b), (al_truthy(isstar) ? nsc : sc), mlex, env);
      const nlhs = (al_truthy(xaeMtpHoleP(lhs)) ? xaeMtpHole(lhs, mlex, env) : (pairp(lhs) ? [head(lhs), xaeMtpRwType(nth(1n, lhs), mlex, env)] : lhs));
      return xaeMtpBndsLoop(tail(bnds), sc, isstar, xaeMtpBind(lhs, nsc), mlex, env, cons([nlhs, init], acc));
    } else {
      return xaeMtpBndsLoop(tail(bnds), sc, isstar, xaeMtpBind(b, nsc), mlex, env, cons(b, acc));
    }
  }
}

/** Scope-aware template rewriter for let/let* /par-let, propagating sequential vs parallel binder scopes. */
export function xaeMtpLet(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  const bnds = nth(1n, f);
  if ((pairp(tail(f)) === null)) {
    return xaeMtpOpaque(f, mlex, env);
  } else if (al_truthy(xaeMtpHoleP(bnds))) {
    return cons(head(f), cons(xaeMtpHole(bnds, mlex, env), xaeMtpList(tail(tail(f)), sc, mlex, env)));
  } else if (al_truthy(xaeMtpBndsOk(bnds))) {
    const isstar = al_equal(stringDowncase(String(head(f))), "let*");
    const br = xaeMtpBndsLoop(bnds, sc, isstar, sc, mlex, env, null);
    return cons(head(f), cons(head(br), xaeMtpList(tail(tail(f)), tail(br), mlex, env)));
  } else {
    return xaeMtpOpaque(f, mlex, env);
  }
}

/** Scope-aware template rewriter for (bind/mv-let vars producer body...), scoping vars only over body. */
export function xaeMtpBindForm(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  if ((pairp(tail(f)) && pairp(tail(tail(f))) && al_truthy(xaeMtpParamsOk(nth(1n, f))))) {
    const pr = xaeMtpParams(nth(1n, f), sc, mlex, env);
    return cons(
      head(f),
      cons(
        head(pr),
        cons(xaeMtpSub(nth(2n, f), sc, mlex, env), xaeMtpList(tail(tail(tail(f))), tail(pr), mlex, env))
      )
    );
  } else {
    return xaeMtpOpaque(f, mlex, env);
  }
}

/** Rewrites template cond clauses while preserving unquote holes and dotted tails. */
export function xaeMtpCondCls(cls: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaeMtpRevOnto(acc, cls);
  } else if (al_truthy(xaeMtpHoleP(cls))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaeMtpCondCls(tail(cls), sc, mlex, env, cons((al_truthy(xaeMtpHoleP(cl)) ? xaeMtpHole(cl, mlex, env) : xaeMtpList(cl, sc, mlex, env)), acc));
  }
}

/** Rewrites template case clauses keeping datum keys opaque (holes only) and rewriting arm bodies. */
export function xaeMtpCaseCls(cls: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaeMtpRevOnto(acc, cls);
  } else if (al_truthy(xaeMtpHoleP(cls))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaeMtpCaseCls(tail(cls), sc, mlex, env, cons(
      (al_truthy(xaeMtpHoleP(cl)) ? xaeMtpHole(cl, mlex, env) : (pairp(cl) ? cons(xaeMtpOpaque(head(cl), mlex, env), xaeMtpList(tail(cl), sc, mlex, env)) : cl)),
      acc
    ));
  }
}

/** Iteratively detects whether a match pattern contains any unquote/unquote-splicing hole. */
export function xaeMtpPatHasHole(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (al_truthy(xaeMtpHoleP(head(stk)))) {
    return true;
  } else if (pairp(head(stk))) {
    return xaeMtpPatHasHole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))));
  } else {
    return xaeMtpPatHasHole(tail(stk));
  }
}

/** variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t */
export function xaeMtpPatSyms(stk: unknown, sc: unknown): unknown {
  if ((stk === null)) {
    return sc;
  } else if (symbolp(head(stk))) {
    const s = stringDowncase(String(head(stk)));
    if (((head(stk) === null) || al_equal(s, "_") || al_equal(s, "t"))) {
      return xaeMtpPatSyms(tail(stk), sc);
    } else {
      return xaeMtpPatSyms(tail(stk), mapPut(sc, s, true));
    }
  } else if (pairp(head(stk))) {
    const p = head(stk);
    if ((symbolp(head(p)) &&
      (al_equal(stringDowncase(String(head(p))), "quote") ||
        al_equal(stringDowncase(String(head(p))), "__xa_vec_lit")))) {
      return xaeMtpPatSyms(tail(stk), sc);
    } else {
      return xaeMtpPatSyms(cons((symbolp(head(p)) ? tail(p) : head(p)), cons((symbolp(head(p)) ? null : tail(p)), tail(stk))), sc);
    }
  } else {
    return xaeMtpPatSyms(tail(stk), sc);
  }
}

/** Rewrites template match/recv-match clauses (including :after and hole-carrying patterns) with per-arm scopes. */
export function xaeMtpMatchCls(cls: unknown, isrecv: unknown, sc: unknown, mlex: unknown, env: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else if ((pairp(cls) === null)) {
    return xaeMtpRevOnto(acc, cls);
  } else if (al_truthy(xaeMtpHoleP(cls))) {
    return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env));
  } else {
    const cl = head(cls);
    return xaeMtpMatchCls(tail(cls), isrecv, sc, mlex, env, cons(
      (al_truthy(xaeMtpHoleP(cl)) ? xaeMtpHole(cl, mlex, env) : ((pairp(cl) === null) ? cl : ((al_truthy(isrecv) &&
        pairp(head(cl)) &&
        symbolp(head(head(cl))) &&
        al_equal(stringDowncase(String(head(head(cl)))), ":after") &&
        pairp(tail(head(cl)))) ? cons(
        [head(head(cl)), xaeMtpSub(nth(1n, head(cl)), sc, mlex, env)],
        xaeMtpList(tail(cl), sc, mlex, env)
      ) : (al_truthy(xaeMtpPatHasHole([head(cl)])) ? cons(
        xaeMtpOpaque(head(cl), mlex, env),
        xaeMtpList(tail(cl), xaeMtpPatSyms([head(cl)], sc), mlex, env)
      ) : (() => {
        const pr = xaeModPatEval(head(cl), null, env, sc);
        return cons(head(pr), xaeMtpList(tail(cl), tail(pr), mlex, env));
      })())))),
      acc
    ));
  }
}

/** Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable __xa_b_* aliases. */
export function xaeMtpCallHead(s: unknown, sc: unknown, env: unknown): unknown {
  const r = xaeMtpSym(s, sc, env);
  if ((symbolp(r) && al_eq(r, s) && (!(s === null)))) {
    const nm = stringDowncase(String(s));
    if (((al_bool(sc.has(nm)) === null) && al_truthy(xaeMtpShieldedBiP(nm)))) {
      return stringToSymbol(("__xa_b_" + nm));
    } else {
      return r;
    }
  } else {
    return r;
  }
}

/** Main scope-aware quasiquote template rewriter qualifying free module symbols without capturing template binders. */
export function xaeMtpExpr(f: unknown, sc: unknown, mlex: unknown, env: unknown): unknown {
  if (vecp(f)) {
    return xaeMtpOpaque(f, mlex, env);
  } else if ((pairp(f) === null)) {
    if ((symbolp(f) && (!(f === null)))) {
      return xaeMtpSym(f, sc, env);
    } else {
      return f;
    }
  } else if (al_truthy(xaeMtpHoleP(f))) {
    return xaeMtpHole(f, mlex, env);
  } else if ((xaeProperListP(f) === null)) {
    return xaeMtpOpaque(f, mlex, env);
  } else if ((symbolp(head(f)) === null)) {
    return xaeMtpList(f, sc, mlex, env);
  } else {
    const hn = stringDowncase(String(head(f)));
    if ((al_equal(hn, "quote") ||
      al_equal(hn, "__xa_vec_lit") ||
      al_equal(hn, "quasiquote") ||
      al_equal(hn, "unquote") ||
      al_equal(hn, "unquote-splicing") ||
      al_equal(hn, "struct") ||
      al_equal(hn, "defstruct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type") ||
      al_equal(hn, "module") ||
      al_equal(hn, "import") ||
      al_equal(hn, "export"))) {
      return xaeMtpOpaque(f, mlex, env);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
      return xaeMtpLet(f, sc, mlex, env);
    } else if (al_equal(hn, "lambda")) {
      return xaeMtpLambda(f, sc, mlex, env);
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
      return xaeMtpBindForm(f, sc, mlex, env);
    } else if ((al_equal(hn, "def") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local") ||
      al_equal(hn, "defmacro"))) {
      return xaeMtpDef(f, sc, mlex, env);
    } else if (al_equal(hn, "cond")) {
      return cons(head(f), xaeMtpCondCls(tail(f), sc, mlex, env, null));
    } else if (al_equal(hn, "case")) {
      if (pairp(tail(f))) {
        return cons(
          head(f),
          cons(xaeMtpSub(nth(1n, f), sc, mlex, env), xaeMtpCaseCls(tail(tail(f)), sc, mlex, env, null))
        );
      } else {
        return f;
      }
    } else if (al_equal(hn, "match")) {
      if (pairp(tail(f))) {
        return cons(
          head(f),
          cons(xaeMtpSub(nth(1n, f), sc, mlex, env), xaeMtpMatchCls(tail(tail(f)), null, sc, mlex, env, null))
        );
      } else {
        return f;
      }
    } else if (al_equal(hn, "recv-match")) {
      return cons(head(f), xaeMtpMatchCls(tail(f), true, sc, mlex, env, null));
    } else if ((al_equal(hn, "if") ||
      al_equal(hn, "and") ||
      al_equal(hn, "or") ||
      al_equal(hn, "progn") ||
      al_equal(hn, "__xa_while") ||
      al_equal(hn, "catch-return") ||
      al_equal(hn, "return-val") ||
      al_equal(hn, "values") ||
      al_equal(hn, "with-arena") ||
      al_equal(hn, "future") ||
      al_equal(hn, "->>"))) {
      return cons(head(f), xaeMtpList(tail(f), sc, mlex, env));
    } else {
      return cons(xaeMtpCallHead(head(f), sc, env), xaeMtpList(tail(f), sc, mlex, env));
    }
  }
}

/** names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site */
export function xaeMtpDefNames(stk: unknown, sc: unknown): unknown {
  if ((stk === null)) {
    return sc;
  } else if ((pairp(head(stk)) === null)) {
    return xaeMtpDefNames(tail(stk), sc);
  } else {
    const x = head(stk);
    const hd = head(x);
    const hn = (symbolp(hd) ? stringDowncase(String(hd)) : "");
    const dnm = (
      ((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")) &&
        pairp(tail(x)))
        ? xaeDefHdrName(nth(1n, x))
        : null
    );
    const sc2 = ((!(dnm === null)) ? mapPut(sc, stringDowncase(String(dnm)), true) : sc);
    return xaeMtpDefNames(cons(head(x), cons(tail(x), tail(stk))), sc2);
  }
}

/** Entry point for hygienic module template rewriting, pre-seeding scope with use-site def names in the template. */
export function xaeModTplRoot(form: unknown, mlex: unknown, env: unknown): unknown {
  return xaeMtpExpr(form, xaeMtpDefNames([form], new Map()), mlex, env);
}

/** Rewrites expressions inside unquote holes within a quasiquoted vector literal. */
export function xaeModRwQqVec(v: unknown, i: unknown, n: unknown, depth: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return vec(...reverse(acc));
  } else {
    return xaeModRwQqVec(v, al_wrap((i + 1n)), n, depth, lex, env, cons(xaeModRwQq(al_at(v, i), depth, lex, env), acc));
  }
}

/** Non-template quasiquote rewriter that leaves template data untouched and rewrites only depth-0 unquote holes. */
export function xaeModRwQq(form: unknown, depth: unknown, lex: unknown, env: unknown): unknown {
  if (vecp(form)) {
    return xaeModRwQqVec(form, 0n, al_len(form), depth, lex, env, null);
  } else if ((!pairp(form))) {
    return form;
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) &&
      (al_equal(stringDowncase(String(hd)), "unquote") ||
        al_equal(stringDowncase(String(hd)), "unquote-splicing")) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if ((depth === 0n)) {
        return [hd, xaeModRwExpr(head(tl), lex, env)];
      } else {
        return [hd, xaeModRwQq(head(tl), al_wrap((depth - 1n)), lex, env)];
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return [hd, xaeModRwQq(head(tl), al_wrap((depth + 1n)), lex, env)];
    } else {
      return cons(xaeModRwQq(hd, depth, lex, env), xaeModRwQq(tl, depth, lex, env));
    }
  }
}

/**
 * macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
 * macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
 */
export function xaeModRwCsym(s: unknown, lex: unknown, env: unknown, callp: unknown): unknown {
  const r = xaeModRwSym(s, lex, null, env);
  if ((al_truthy(callp) &&
    (al_len(env) > 10n) &&
    (!(al_at(env, 7n) === null)) &&
    (!(al_at(env, 0n) === null)) &&
    symbolp(s) &&
    (!(s === null)))) {
    const nm = stringDowncase(String(s));
    if (((!lex.has(nm)) &&
      (al_at(env, 10n)).has(nm) &&
      al_equal(stringDowncase(String(r)), (al_at(env, 0n) + "/" + nm)))) {
      return stringToSymbol((al_at(env, 0n) + "/__xa_mh_" + nm));
    } else {
      return r;
    }
  } else {
    return r;
  }
}

/** A let-shaped datum is rewritten as a binding form only if every entry is (lhs rhs). */
export function xaeModBndsPairListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else {
    const b = head(xs);
    return (
      pairp(b)
        ? (pairp(tail(b)) ? ((tail(tail(b)) === null) ? xaeModBndsPairListP(tail(xs)) : null) : null)
        : null
    );
  }
}

/** Clause walkers require a proper list of nonempty proper clauses, not raw macro data. */
export function xaeModAllProperPairsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((pairp(head(xs)) && al_truthy(xaeProperListP(head(xs))))) {
    return xaeModAllProperPairsP(tail(xs));
  } else {
    return null;
  }
}

/** Rewrites module expressions without applying special-form walkers to opaque macro arguments. */
export function xaeModRwExpr(expr: unknown, lex: unknown, env: unknown): unknown {
  if ((!pairp(expr))) {
    if (symbolp(expr)) {
      return xaeModRwCsym(expr, lex, env, true);
    } else {
      return expr;
    }
  } else if ((!al_truthy(xaeProperListP(tail(expr))))) {
    return expr;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xaeModRwExprs(expr, lex, env);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        if ((al_equal(hn, "quote") &&
          (al_len(env) > 7n) &&
          (!(al_at(env, 7n) === null)) &&
          pairp(args) &&
          al_truthy(xaeMflMemq(expr, al_at(env, 8n))))) {
          return [hd, xaeMtpSym(head(args), new Map(), env)];
        } else {
          return expr;
        }
      } else if (al_equal(hn, "quasiquote")) {
        if ((!(pairp(args) && (tail(args) === null)))) {
          return xaeRaise("Malformed quasiquote: expects 1 argument");
        } else {
          return [
            hd,
            (
              ((al_len(env) > 7n) &&
                (!(al_at(env, 7n) === null)) &&
                al_truthy(xaeMflMemq(expr, al_at(env, 8n))))
                ? xaeModTplRoot(head(args), lex, env)
                : xaeModRwQq(head(args), 0n, lex, env)
            )
          ];
        }
      } else if (al_equal(hn, "module")) {
        return xaeRaise("Module error: module must be at top level");
      } else if (al_equal(hn, "import")) {
        return xaeRaise("Module error: import must be at top level");
      } else if (((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*")) &&
        pairp(args) &&
        al_truthy(xaeModBndsPairListP(head(args))))) {
        const br = xaeModRwLetBnds(head(args), lex, lex, al_equal(hn, "let*"), env, null);
        const rbnds = head(br);
        const blex = tail(br);
        return cons(hd, cons(rbnds, xaeModRwExprs(tail(args), blex, env)));
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xaeProperListP(head(args))))) {
        const nlex = xaeModAddSymsLex(head(args), lex);
        return cons(
          hd,
          cons(
            head(args),
            cons(xaeModRwExpr(head(tail(args)), lex, env), xaeModRwExprs(tail(tail(args)), nlex, env))
          )
        );
      } else if ((al_equal(hn, "lambda") && pairp(args) && al_truthy(xaeProperListP(head(args))))) {
        const pr = xaeModRwParams(head(args), lex, env);
        return cons(hd, cons(head(pr), xaeModRwExprs(tail(args), tail(pr), env)));
      } else if ((al_equal(hn, "case") && pairp(args) && al_truthy(xaeModAllProperPairsP(tail(args))))) {
        return cons(hd, cons(xaeModRwExpr(head(args), lex, env), xaeModRwCaseCls(tail(args), lex, env, null)));
      } else if ((al_equal(hn, "cond") && al_truthy(xaeModAllProperPairsP(args)))) {
        return cons(hd, xaeModRwCondCls(args, lex, env, null));
      } else if ((al_equal(hn, "match") && pairp(args) && al_truthy(xaeModAllProperPairsP(tail(args))))) {
        return cons(
          hd,
          cons(xaeModRwExpr(head(args), lex, env), xaeModRwMatchCls(tail(args), null, lex, env, null))
        );
      } else if ((al_equal(hn, "recv-match") && al_truthy(xaeModAllProperPairsP(args)))) {
        return cons(hd, xaeModRwMatchCls(args, true, lex, env, null));
      } else if ((al_equal(hn, "if") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "progn") ||
        al_equal(hn, "catch-return") ||
        al_equal(hn, "return-val") ||
        al_equal(hn, "values") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "future") ||
        al_equal(hn, "->>") ||
        al_equal(hn, "let") ||
        al_equal(hn, "let*") ||
        al_equal(hn, "par-let") ||
        al_equal(hn, "mv-let") ||
        al_equal(hn, "bind") ||
        al_equal(hn, "lambda") ||
        al_equal(hn, "case") ||
        al_equal(hn, "cond") ||
        al_equal(hn, "match") ||
        al_equal(hn, "recv-match"))) {
        return cons(hd, xaeModRwExprs(args, lex, env));
      } else if ((al_equal(hn, "setq") || al_equal(hn, "defvar") || al_equal(hn, "while"))) {
        return xaeRaise(("Pure error: Alien is strictly pure; " + hn + " is not supported"));
      } else {
        const nhd = xaeModRwCsym(hd, lex, env, xaeMflMemq(expr, al_at(env, 8n)));
        return cons(nhd, xaeModRwExprs(args, lex, env));
      }
    }
  }
}

/** Tail-recursively applies xae-mod-rw-expr across a list of expressions. */
export function xaeModRwExprsLoop(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaeModRwExprsLoop(tail(xs), lex, env, cons(xaeModRwExpr(head(xs), lex, env), acc));
  }
}

/** Rewrites a list of module expressions under the current lexical shadowing map. */
export function xaeModRwExprs(xs: unknown, lex: unknown, env: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    return xaeModRwExprsLoop(xs, lex, env, null);
  }
}

/** Merges local module type arities with exported types brought in via unqualified imports. */
export function xaeModAllTypesMap(env: readonly unknown[]): XaeStrIntMap {
  const typmap = al_at(env, 2n);
  const unqual = al_at(env, 4n);
  const modmap = al_at(env, 6n);
  return xaeModCollectTypsUnqual(mapKeys(unqual), unqual, modmap, typmap);
}

/** Populates a type-arity map with every unqualified-imported symbol that names an exported struct or data type. */
export function xaeModCollectTypsUnqual(ks: XaeStrList, unqual: ReadonlyMap<string, XaeStrPair>, modmap: ReadonlyMap<string, readonly unknown[]>, acc: XaeStrIntMap): XaeStrIntMap {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const tmod = head(unqual.get(k));
    if (al_truthy(xaeModIsExportedTypeP(tmod, k, modmap))) {
      const mrec = modmap.get(tmod);
      const ar0 = ((mrec === null) ? 0n : (al_at(mrec, 2n)).get(k));
      const ar = (numberp(ar0) ? ar0 : 0n);
      return xaeModCollectTypsUnqual(tail(ks), unqual, modmap, mapPut(acc, k, ar));
    } else {
      return xaeModCollectTypsUnqual(tail(ks), unqual, modmap, acc);
    }
  }
}

/** Resolves the generic parameter arity of a local or alias/module-qualified type name. */
export function xaeModLookupTypeArity(hs: unknown, typs: unknown, aliases: unknown, modmap: unknown): unknown {
  const sl = xaeModLastSlash(hs, 0n, -1n);
  if (((sl > 0n) && (al_wrap((sl + 1n)) < al_len(hs)))) {
    const pfx = al_sub(hs, 0n, sl);
    const mem = al_sub(hs, al_wrap((sl + 1n)), al_len(hs));
    const ah = ((aliases === null) ? null : aliases.get(pfx));
    const tm = ((ah === null) ? pfx : al_at(ah, 0n));
    const mrec = ((modmap === null) ? null : modmap.get(tm));
    if ((mrec === null)) {
      return null;
    } else {
      return (al_at(mrec, 2n)).get(mem);
    }
  } else {
    return typs.get(hs);
  }
}

/** Checks that every argument in a module-level compound type expression is a valid type expression. */
export function xaeModTypeExprListP(xs: unknown, typs: unknown, aliases: unknown, modmap: unknown, tpset: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xaeModTypeExprP(head(xs), typs, aliases, modmap, tpset)))) {
    return xaeModTypeExprListP(tail(xs), typs, aliases, modmap, tpset);
  } else {
    return null;
  }
}

/** Module-pass predicate distinguishing valid type expressions from return-type refinement pairs (T pred). */
export function xaeModTypeExprP(expr: unknown, typs: unknown, aliases: unknown, modmap: unknown, tpset: unknown): unknown {
  if (symbolp(expr)) {
    const ls = xaeUnbangTypeStr(expr);
    return al_or(
      xaeKnownTypeSymP(expr),
      () => al_or(
        (al_truthy(xaeSymBangP(expr)) ? xaeTypeFbipBaseP(ls) : null),
        () => (
          tpset.has(stringDowncase(String(expr)))
            ? true
            : (() => {
              const ar = xaeModLookupTypeArity(ls, typs, aliases, modmap);
              return (al_bool((!(ar === null))) && al_bool((ar === 0n)));
            })()
        )
      )
    );
  } else if ((pairp(expr) &&
    (xaeProperListLenLoop(expr, 0n) >= 0n) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_eq(head(expr), true))))) {
    const hd = head(expr);
    const args = tail(expr);
    const rawS = stringDowncase(String(hd));
    const isBang = xaeSymBangP(hd);
    const s = xaeUnbangTypeStr(hd);
    const n = xaeProperListLenLoop(args, 0n);
    if ((al_truthy(isBang) && al_equal(s, "vec"))) {
      return ((n === 1n) ? xaeModTypeExprP(head(args), typs, aliases, modmap, tpset) : null);
    } else if ((al_truthy(isBang) && al_equal(s, "map"))) {
      return ((n === 2n) ? xaeModTypeExprListP(args, typs, aliases, modmap, tpset) : null);
    } else if (al_truthy(isBang)) {
      return null;
    } else if ((al_equal(s, "list") || al_equal(s, "vec") || al_equal(s, "pvec"))) {
      return ((n === 1n) ? xaeModTypeExprP(head(args), typs, aliases, modmap, tpset) : null);
    } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
      return ((n === 2n) ? xaeModTypeExprListP(args, typs, aliases, modmap, tpset) : null);
    } else if (al_equal(s, "values")) {
      return xaeModTypeExprListP(args, typs, aliases, modmap, tpset);
    } else if (al_equal(s, "struct")) {
      return ((n === 1n) ? xaeModTypeExprP(head(args), typs, aliases, modmap, tpset) : null);
    } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      return (
        (n === 2n)
          ? (
            (xaeProperListLenLoop(head(args), 0n) >= 0n)
              ? (
                al_truthy(xaeModTypeExprListP(head(args), typs, aliases, modmap, tpset))
                  ? xaeModTypeExprP(head(tail(args)), typs, aliases, modmap, tpset)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      const ar = xaeModLookupTypeArity(rawS, typs, aliases, modmap);
      return (
        (!(ar === null))
          ? (
            (ar > 0n)
              ? ((n === ar) ? xaeModTypeExprListP(args, typs, aliases, modmap, tpset) : null)
              : null
          )
          : null
      );
    }
  } else {
    return null;
  }
}

/** Rewrites a function's -> return type and optional refinement predicate (binding result in scope). */
export function xaeModRwRetSig(rawret: unknown, lex: unknown, env: unknown): unknown {
  const typs = xaeModAllTypesMap(env);
  const aliases = al_at(env, 5n);
  const modmap = al_at(env, 6n);
  const tpset = xaeModEnvTpset(env);
  if ((pairp(rawret) && (xaeProperListLenLoop(rawret, 0n) === 2n))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    const resTp = al_bool(tpset.has("result"));
    const hasRes = ((!al_truthy(resTp)) ? xaeRetMentionsResultP(p0) : null);
    if (((!al_truthy(resTp)) && al_eq(p0, sym("result")))) {
      return [xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, mapPut(lex, "result", true), env)];
    } else if ((!pairp(p0))) {
      return xaeModRwType(rawret, tpset, env);
    } else if ((symbolp(t0) && (!(t0 === null)))) {
      const ts = stringDowncase(String(t0));
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "function") ||
        al_equal(ts, "struct"))) {
        return xaeModRwType(rawret, tpset, env);
      } else if ((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "map") ||
        al_equal(ts, "!map") ||
        al_equal(ts, "pair"))) {
        if ((al_truthy(hasRes) || al_truthy(xaeRetPredHeadP(p0)))) {
          return [xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, mapPut(lex, "result", true), env)];
        } else {
          return xaeModRwType(rawret, tpset, env);
        }
      } else {
        const ar = xaeModLookupTypeArity(ts, typs, aliases, modmap);
        if (((!(ar === null)) && (ar > 0n))) {
          if (((ar === 1n) &&
            (!al_truthy(hasRes)) &&
            al_truthy(xaeModTypeExprP(p0, typs, aliases, modmap, tpset)))) {
            return xaeModRwType(rawret, tpset, env);
          } else if (al_truthy(hasRes)) {
            return [xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, mapPut(lex, "result", true), env)];
          } else {
            return xaeModRwType(rawret, tpset, env);
          }
        } else if (al_truthy(xaeModTypeExprP(rawret, typs, aliases, modmap, tpset))) {
          return xaeModRwType(rawret, tpset, env);
        } else {
          return [xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, mapPut(lex, "result", true), env)];
        }
      }
    } else {
      return [xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, mapPut(lex, "result", true), env)];
    }
  } else {
    return xaeModRwType(rawret, tpset, env);
  }
}

/** Rewrites leading requires/decreases/ensures contract clauses (binding result in ensures) followed by body forms. */
export function xaeModRwContractsBody(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const f = head(xs);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "ensures")) {
        return xaeModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), xaeModRwExprs(tail(f), mapPut(lex, "result", true), env)), acc));
      } else if ((al_equal(hn, "requires") || al_equal(hn, "decreases"))) {
        return xaeModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), xaeModRwExprs(tail(f), lex, env)), acc));
      } else {
        return append(reverse(acc), xaeModRwExprs(xs, lex, env));
      }
    } else {
      return append(reverse(acc), xaeModRwExprs(xs, lex, env));
    }
  }
}

/** the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies */
export function xaeModEnvMt(env: unknown): unknown {
  return [
    al_at(env, 0n),
    al_at(env, 1n),
    al_at(env, 2n),
    al_at(env, 3n),
    al_at(env, 4n),
    al_at(env, 5n),
    al_at(env, 6n),
    true,
    al_at(env, 8n),
    al_at(env, 9n),
    al_at(env, 10n),
    xaeModEnvTpset(env)
  ];
}

/** names of the module's function definitions that some flowing position names (they get a macro-time copy) */
export function xaeMflCopyset(forms: unknown, fv: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    return xaeMflCopyset(tail(forms), fv, (() => {
      const dnm = (
        (pairp(f) &&
          symbolp(head(f)) &&
          pairp(tail(f)) &&
          pairp(tail(tail(f))) &&
          al_truthy((() => {
            const hn = stringDowncase(String(head(f)));
            return (
              al_equal(hn, "def") ||
              (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
            );
          })()))
          ? xaeDefHdrName(head(tail(f)))
          : null
      );
      if (((!(dnm === null)) && fv.has(stringDowncase(String(dnm))))) {
        return mapPut(acc, stringDowncase(String(dnm)), true);
      } else {
        return acc;
      }
    })());
  }
}

/** Rewrites a def/defun/def-/defun-local definition, qualifying its name, params, return sig, contracts, and body. */
export function xaeModRwDefForm(f: unknown, env: unknown): unknown {
  const curmod = al_at(env, 0n);
  const hdr = head(tail(f));
  const hinfo = xaeParseFnHdr(hdr);
  const fnm = al_at(hinfo, 0n);
  const tparams = al_at(hinfo, 1n);
  const tpset = al_at(hinfo, 2n);
  const nfnm = ((curmod === null) ? fnm : stringToSymbol((curmod + "/" + stringDowncase(String(fnm)))));
  const nhdr = ((tparams === null) ? nfnm : cons(nfnm, tail(hdr)));
  const env1 = xaeModEnvWithTpset(env, tpset);
  const pr = xaeModRwParams(nth(2n, f), new Map(), env1);
  const nparams = head(pr);
  const lex0 = tail(pr);
  const after = tail(tail(tail(f)));
  const hasret = (pairp(after) && (symbolp(head(after)) && al_equal(stringDowncase(String(head(after))), "->")));
  const nret = (al_truthy(hasret) ? xaeModRwRetSig(head(tail(after)), lex0, env1) : null);
  const after1 = (al_truthy(hasret) ? tail(tail(after)) : after);
  const hascap = (
    pairp(after1)
      ? (
        pairp(tail(after1))
          ? al_or(
            xaeSymBangP(head(after1)),
            () => (pairp(head(after1)) ? xaeSymBangP(head(head(after1))) : null)
          )
          : null
      )
      : null
  );
  const rawcap = (al_truthy(hascap) ? head(after1) : null);
  const rem = (al_truthy(hascap) ? tail(after1) : after1);
  const nbody = xaeModRwContractsBody(rem, lex0, env1, null);
  const withcap = (al_truthy(hascap) ? cons(rawcap, nbody) : nbody);
  const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(nret, withcap)) : withcap);
  return cons(head(f), cons(nhdr, cons(nparams, nrest)));
}

/**
 * Rewrites field type annotations inside a module struct or ADT variant declaration, keeping extra spec elements and an
 * improper tail verbatim so the expanded declaration is still rejected exactly as it would be at top level.
 */
export function xaeModRwStructFields(fields: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else if ((!pairp(fields))) {
    return xaeRevOnto(acc, fields);
  } else {
    const sp = head(fields);
    if ((pairp(sp) && pairp(tail(sp)))) {
      return xaeModRwStructFields(tail(fields), tpset, env, cons(cons(head(sp), cons(xaeModRwType(head(tail(sp)), tpset, env), tail(tail(sp)))), acc));
    } else {
      return xaeModRwStructFields(tail(fields), tpset, env, cons(sp, acc));
    }
  }
}

/** Prepends the reversed accumulator onto tail (restoring source order before an improper tail). */
export function xaeRevOnto(acc: unknown, tail_2: unknown): unknown {
  if (pairp(acc)) {
    return xaeRevOnto(tail(acc), cons(head(acc), tail_2));
  } else {
    return tail_2;
  }
}

/**
 * Rewrites ADT variant constructors and field types, qualifying variant names with the enclosing module and keeping
 * malformed variants and an improper variant tail verbatim for the expanded `data` validator.
 */
export function xaeModRwDataVars(vars: unknown, curmod: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return reverse(acc);
  } else if ((!pairp(vars))) {
    return xaeRevOnto(acc, vars);
  } else {
    const v = head(vars);
    if (symbolp(v)) {
      const vn = stringDowncase(String(v));
      const nv = ((curmod === null) ? v : stringToSymbol((curmod + "/" + vn)));
      return xaeModRwDataVars(tail(vars), curmod, tpset, env, cons(nv, acc));
    } else if (pairp(v)) {
      const vn = stringDowncase(String(head(v)));
      const nv = ((curmod === null) ? head(v) : stringToSymbol((curmod + "/" + vn)));
      const rfs = xaeModRwStructFields(tail(v), tpset, env, null);
      return xaeModRwDataVars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc));
    } else {
      return xaeModRwDataVars(tail(vars), curmod, tpset, env, cons(v, acc));
    }
  }
}

/** Qualifies a bare or generic struct/data header type name with the enclosing module prefix. */
export function xaeModRwTopHdr(hdr: unknown, curmod: unknown): unknown {
  if ((curmod === null)) {
    return hdr;
  } else if (symbolp(hdr)) {
    return stringToSymbol((curmod + "/" + stringDowncase(String(hdr))));
  } else {
    return cons(stringToSymbol((curmod + "/" + stringDowncase(String(head(hdr))))), tail(hdr));
  }
}

/** the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name */
export function xaeModRwDefCopy(f: unknown, env: unknown): unknown {
  const curmod = al_at(env, 0n);
  const hdr = head(tail(f));
  const fnm = xaeDefHdrName(hdr);
  const lowfn = ((fnm === null) ? "" : stringDowncase(String(fnm)));
  if (((!(curmod === null)) &&
    (!(fnm === null)) &&
    (al_len(env) > 10n) &&
    (al_at(env, 10n)).has(lowfn))) {
    const mhsym = stringToSymbol(("__xa_mh_" + lowfn));
    const mhhdr = (pairp(hdr) ? cons(mhsym, tail(hdr)) : mhsym);
    const cf = xaeModRwDefForm(cons(head(f), cons(mhhdr, tail(tail(f)))), xaeModEnvMt(env));
    return cons(sym("defun-local"), tail(cf));
  } else {
    return null;
  }
}

/** Flattens modules and imports into top-level qualified forms, emitting macro-time helper copies and __xa_mod_top wrappers. */
export function xaeModRwTopList(outerTypes: unknown, forms: unknown, env: unknown, stk: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if ((stk === null)) {
      return reverse(acc);
    } else {
      const top = head(stk);
      return xaeModRwTopList(outerTypes, tail(top), head(top), tail(stk), acc);
    }
  } else {
    const f = head(forms);
    const curmod = al_at(env, 0n);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        const mname = stringDowncase(String(head(tail(f))));
        const mrec = (al_at(env, 6n)).get(mname);
        const mfl = xaeMflModule(tail(tail(f)));
        const menv = [
          mname,
          al_at(mrec, 1n),
          al_at(mrec, 2n),
          al_at(mrec, 3n),
          new Map(),
          new Map(),
          al_at(env, 6n),
          null,
          tail(mfl),
          head(mfl),
          ((al_len(head(mfl)) === 0n) ? new Map() : xaeMflCopyset(tail(tail(f)), head(mfl), new Map()))
        ];
        return xaeModRwTopList(outerTypes, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc);
      } else if (al_equal(hn, "import")) {
        const res = xaeModProcessImport(f, curmod, al_at(env, 1n), al_at(env, 4n), al_at(env, 5n), al_at(env, 6n));
        const nenv = [
          curmod,
          al_at(env, 1n),
          al_at(env, 2n),
          al_at(env, 3n),
          head(res),
          tail(res),
          al_at(env, 6n),
          null,
          al_at(env, 8n),
          al_at(env, 9n),
          al_at(env, 10n)
        ];
        return xaeModRwTopList(outerTypes, tail(forms), nenv, stk, acc);
      } else if (al_equal(hn, "export")) {
        if ((curmod === null)) {
          return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(f, acc));
        } else {
          return xaeModRwTopList(outerTypes, tail(forms), env, stk, acc);
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const cp = xaeModRwDefCopy(f, env);
        return xaeModRwTopList(outerTypes, tail(forms), env, stk, (
          (cp === null)
            ? cons(xaeModRwDefForm(f, env), acc)
            : cons(cp, cons(xaeModRwDefForm(f, env), acc))
        ));
      } else if (al_equal(hn, "defmacro")) {
        if (((!al_truthy(xaeProperListP(f))) ||
          (xaeProperListLenLoop(f, 0n) < 4n) ||
          (!symbolp(head(tail(f)))))) {
          return xaeRaise("Malformed defmacro");
        } else {
          const fnm = head(tail(f));
          const nfnm = ((curmod === null) ? fnm : stringToSymbol((curmod + "/" + stringDowncase(String(fnm)))));
          const ps = nth(2n, f);
          const mlex = xaeMacBindPs(ps, new Map());
          const menv2 = (
            ((curmod === null) && (al_len(al_at(env, 4n)) === 0n) && (al_len(al_at(env, 5n)) === 0n))
              ? env
              : xaeModEnvMt(env)
          );
          const nbody = xaeModRwExprs(tail(tail(tail(f))), mlex, menv2);
          return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(cons(sym("defmacro"), cons(nfnm, cons(ps, nbody))), acc));
        }
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaeParseTypeHdr(head(tail(f)), "Struct error");
        const _pchk = (al_truthy(xaeProperListP(f)) ? true : xaeRaise("Struct error: malformed struct form"));
        const tpset = xaeTparamSet(al_at(hinfo, 2n), new Map());
        const typs = mapMerge(outerTypes, xaeModAllTypesMap(env));
        const fields = xaeModRawStructFields(tail(tail(f)), tpset, typs);
        const qname = ((curmod === null) ? al_at(hinfo, 0n) : (curmod + "/" + al_at(hinfo, 0n)));
        const _fchk = xaeValidateFields(fields, "Struct error", qname, new Map());
        const nhdr = xaeModRwTopHdr(head(tail(f)), curmod);
        const nfs = xaeModRwStructFields(fields, tpset, env, null);
        return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc));
      } else if (al_equal(hn, "data")) {
        const hinfo = xaeParseTypeHdr(head(tail(f)), "Data error");
        const tpset = xaeTparamSet(al_at(hinfo, 2n), new Map());
        const nhdr = xaeModRwTopHdr(head(tail(f)), curmod);
        const nvs = xaeModRwDataVars(tail(tail(f)), curmod, tpset, env, null);
        return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc));
      } else if (al_equal(hn, "type")) {
        if ((!(xaeProperListLenLoop(f, 0n) === 3n))) {
          return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
        } else {
          const hinfo = xaeParseTypeAliasHdr(head(tail(f)));
          const tpset = xaeTparamSet(al_at(hinfo, 2n), new Map());
          const nhdr = xaeModRwTopHdr(head(tail(f)), curmod);
          const nrhs = xaeModRwType(nth(2n, f), tpset, env);
          return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons([sym("type"), nhdr, nrhs], acc));
        }
      } else if (al_equal(hn, "defvar")) {
        return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported");
      } else {
        const rw = xaeModRwExpr(f, new Map(), env);
        const outf = ((curmod === null) ? rw : [sym("__xa_mod_top"), curmod, rw]);
        return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(outf, acc));
      }
    } else {
      const rw = xaeModRwExpr(f, new Map(), env);
      const outf = ((curmod === null) ? rw : [sym("__xa_mod_top"), curmod, rw]);
      return xaeModRwTopList(outerTypes, tail(forms), env, stk, cons(outf, acc));
    }
  }
}

/** Records all non-exported module definitions as qualified private keys mapped to their owning module. */
export function xaeModAddPrivsFor(mname: string, ks: XaeStrList, expmap: XaeStrSet, acc: XaeStrMap): XaeStrMap {
  if ((ks === null)) {
    return acc;
  } else {
    const d = head(ks);
    if (expmap.has(d)) {
      return xaeModAddPrivsFor(mname, tail(ks), expmap, acc);
    } else {
      return xaeModAddPrivsFor(mname, tail(ks), expmap, mapPut(acc, (mname + "/" + d), mname));
    }
  }
}

/** Builds the global map of private qualified module symbols used to enforce encapsulation after macro expansion. */
export function xaeModBuildPrivmapLoop(mns: XaeStrList, modmap: ReadonlyMap<string, readonly unknown[]>, acc: XaeStrMap): XaeStrMap {
  if ((mns === null)) {
    return acc;
  } else {
    const mn = head(mns);
    const mrec = modmap.get(mn);
    const expmap = al_at(mrec, 0n);
    const defmap = al_at(mrec, 1n);
    return xaeModBuildPrivmapLoop(tail(mns), modmap, xaeModAddPrivsFor(mn, mapKeys(defmap), expmap, acc));
  }
}

/** Extracts the owning module prefix from a qualified function name, or nil for top-level definitions. */
export function xaeModPrivOfFn(fnm: string): unknown {
  const low = stringDowncase(fnm);
  const sl = xaeModLastSlash(low, 0n, -1n);
  if ((sl < 0n)) {
    return null;
  } else {
    return al_sub(low, 0n, sl);
  }
}

/** Iteratively scans an AST tree and raises a Module error if any private symbol is referenced outside its owning module. */
export function xaeModChkPrivStk(stk: readonly unknown[], privmap: XaeStrMap, ownmod: unknown): boolean {
  if (((al_len(privmap) === 0n) || (stk === null))) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const low = stringDowncase(String(x));
      const pmod = privmap.get(low);
      if (((!(pmod === null)) && ((ownmod === null) || (!(al_equal(pmod, ownmod)))))) {
        const sl = xaeModLastSlash(low, 0n, -1n);
        const mem = ((sl < 0n) ? low : al_sub(low, al_wrap((sl + 1n)), al_len(low)));
        return xaeRaise(("Module error: symbol " + mem + " is not exported by module " + pmod));
      } else {
        return xaeModChkPrivStk(rem, privmap, ownmod);
      }
    } else if (pairp(x)) {
      return xaeModChkPrivStk(cons(head(x), cons(tail(x), rem)), privmap, ownmod);
    } else if (vecp(x)) {
      return xaeModChkPrivStk(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), privmap, ownmod);
    } else {
      return xaeModChkPrivStk(rem, privmap, ownmod);
    }
  }
}

/** Enforces module privacy across all top-level forms and unwraps internal __xa_mod_top ownership markers. */
export function xaeModEnforcePrivsLoop(forms: readonly unknown[], privmap: XaeStrMap, acc: readonly unknown[]): readonly unknown[] {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "__xa_mod_top") &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        (tail(tail(tail(f))) === null))) {
        const own = head(tail(f));
        const inn = nth(2n, f);
        const _ok = xaeModChkPrivStk([inn], privmap, own);
        return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(inn, acc));
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(f)) &&
        (!(xaeDefHdrName(head(tail(f))) === null)))) {
        const own = xaeModPrivOfFn(String(xaeDefHdrName(head(tail(f)))));
        const _ok = xaeModChkPrivStk(tail(tail(f)), privmap, own);
        return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(f, acc));
      } else if ((al_equal(hn, "type") && pairp(tail(f)) && (!(xaeDefHdrName(head(tail(f))) === null)))) {
        const own = xaeModPrivOfFn(String(xaeDefHdrName(head(tail(f)))));
        const _ok = xaeModChkPrivStk(tail(tail(f)), privmap, own);
        return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(f, acc));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
        return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(f, acc));
      } else {
        const _ok = xaeModChkPrivStk([f], privmap, null);
        return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(f, acc));
      }
    } else {
      const _ok = xaeModChkPrivStk([f], privmap, null);
      return xaeModEnforcePrivsLoop(tail(forms), privmap, cons(f, acc));
    }
  }
}

/** Collects lowercase symbol names from a top-level import's :only list without raising on malformed input. */
export function xaeModImpOnlySet(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return cons(true, acc);
  } else if ((pairp(syms) && symbolp(head(syms)) && (!(head(syms) === null)))) {
    return xaeModImpOnlySet(tail(syms), mapPut(acc, stringDowncase(String(head(syms))), true));
  } else {
    return null;
  }
}

/** Parses top-level import options to detect unqualified imports (:as absent) and any :only filter without raising. */
export function xaeModImpUnqualOpts(opts: unknown, hasonly: unknown, onlyset: unknown): unknown {
  if ((opts === null)) {
    return [true, hasonly, onlyset];
  } else if ((!symbolp(head(opts)))) {
    return null;
  } else {
    const ks = stringDowncase(String(head(opts)));
    if (al_equal(ks, ":as")) {
      return null;
    } else if (al_equal(ks, ":only")) {
      if ((al_truthy(hasonly) || (!pairp(tail(opts))) || (!al_truthy(xaeProperListP(head(tail(opts))))))) {
        return null;
      } else {
        const os = xaeModImpOnlySet(head(tail(opts)), new Map());
        if ((os === null)) {
          return null;
        } else {
          return xaeModImpUnqualOpts(tail(tail(opts)), true, tail(os));
        }
      }
    } else {
      return null;
    }
  }
}

/** Adds unqualified-imported exported type arities from one module into the top-level type map for struct parsing. */
export function xaeModImpAddTypes(ks: unknown, expmap: unknown, typmap: unknown, hasonly: unknown, onlyset: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if ((expmap.has(k) && ((hasonly === null) || onlyset.has(k)))) {
      const ar0 = typmap.get(k);
      const ar = (numberp(ar0) ? ar0 : 0n);
      return xaeModImpAddTypes(tail(ks), expmap, typmap, hasonly, onlyset, mapPut(acc, k, ar));
    } else {
      return xaeModImpAddTypes(tail(ks), expmap, typmap, hasonly, onlyset, acc);
    }
  }
}

/** Extends top-level type arities with exported types brought into scope by an unqualified top-level (import ...). */
export function xaeModImpTypesStep(impform: unknown, modmap: unknown, typs: unknown): unknown {
  if (((!al_truthy(xaeProperListP(impform))) ||
    (!pairp(tail(impform))) ||
    (!symbolp(head(tail(impform)))))) {
    return typs;
  } else {
    const mrec = modmap.get(stringDowncase(String(head(tail(impform)))));
    if ((mrec === null)) {
      return typs;
    } else {
      const opts = xaeModImpUnqualOpts(tail(tail(impform)), null, new Map());
      if ((opts === null)) {
        return typs;
      } else {
        const typmap = al_at(mrec, 2n);
        return xaeModImpAddTypes(mapKeys(typmap), al_at(mrec, 0n), typmap, al_at(opts, 1n), al_at(opts, 2n), typs);
      }
    }
  }
}

/**
 * Adds the names a top-level struct/data/type declaration defines (type name, constructor, predicate, accessors,
 * updaters) to the top-level definition set, tracking unqualified imported types in source order so single-field
 * structs referencing imported types parse accurately before collision checks.
 */
export function xaeModTopDeclDefs(forms: unknown, modmap: unknown, toptypes: unknown, defs: unknown): unknown {
  if ((forms === null)) {
    return defs;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "import")) {
        return xaeModTopDeclDefs(tail(forms), modmap, xaeModImpTypesStep(f, modmap, toptypes), defs);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hinfo = xaeParseTypeHdr(head(tail(f)), "Struct error");
        const sname = al_at(hinfo, 0n);
        const d0 = mapPut(mapPut(mapPut(defs, sname, true), ("make-" + sname), true), (sname + "-p"), true);
        const d1 = (
          al_truthy(xaeProperListP(f))
            ? (() => {
              const fields = xaeModRawStructFields(tail(tail(f)), xaeTparamSet(al_at(hinfo, 2n), new Map()), toptypes);
              if (al_truthy(xaeProperListP(fields))) {
                return xaeModAddStructDefs(sname, fields, d0);
              } else {
                return d0;
              }
            })()
            : d0
        );
        return xaeModTopDeclDefs(tail(forms), modmap, toptypes, d1);
      } else if (al_equal(hn, "data")) {
        const tname = al_at(xaeParseTypeHdr(head(tail(f)), "Data error"), 0n);
        return xaeModTopDeclDefs(tail(forms), modmap, toptypes, mapPut(mapPut(defs, tname, true), (tname + "-p"), true));
      } else if (al_equal(hn, "type")) {
        const aname = al_at(xaeParseTypeAliasHdr(head(tail(f))), 0n);
        return xaeModTopDeclDefs(tail(forms), modmap, toptypes, mapPut(defs, aname, true));
      } else {
        return xaeModTopDeclDefs(tail(forms), modmap, toptypes, defs);
      }
    } else {
      return xaeModTopDeclDefs(tail(forms), modmap, toptypes, defs);
    }
  }
}

/** Runs module collection, rewriting, and privacy-map construction, returning (rewritten-forms . privmap). */
export function xaeExpandModulesWithPrivs(forms: unknown): unknown {
  const outerTypes = xaeModPrescanTypes(forms, new Map());
  const modExptyps = xaeModPrescanModExptyps(forms, new Map());
  const col = xaeModCollectLoop(outerTypes, modExptyps, forms, new Map(), new Map(), new Map(), new Map());
  const modmap = al_at(col, 0n);
  const privmap = xaeModBuildPrivmapLoop(mapKeys(modmap), modmap, new Map());
  const topdefs = xaeModTopDeclDefs(forms, modmap, al_at(col, 2n), al_at(col, 1n));
  const topmfl = ((al_len(modmap) === 0n) ? cons(new Map(), null) : xaeMflModule(forms));
  const env0 = [
    null,
    topdefs,
    al_at(col, 2n),
    al_at(col, 3n),
    new Map(),
    new Map(),
    modmap,
    null,
    tail(topmfl),
    head(topmfl),
    new Map()
  ];
  const rewritten = xaeModRwTopList(outerTypes, forms, env0, null, null);
  return cons(rewritten, privmap);
}

/** Expands all module/import forms and immediately enforces module export privacy. */
export function xaeExpandModules(forms: unknown): unknown {
  const pr = xaeExpandModulesWithPrivs(forms);
  return xaeModEnforcePrivsLoop(head(pr), tail(pr), null);
}

/** Pass 1 of type prescanning: indexes struct, data, and type alias arities/bodies while rejecting alias name collisions. */
export function xaePrescanCollectLoop(forms: unknown, smap: unknown, sdSeen: unknown, alSeen: unknown, alNames: unknown): unknown {
  if ((forms === null)) {
    return cons(smap, reverse(alNames));
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "progn") && al_truthy(xaeProperListP(f)))) {
        return xaePrescanCollectLoop(append(tail(f), tail(forms)), smap, sdSeen, alSeen, alNames);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
        const hdr = head(tail(f));
        if ((symbolp(hdr) && (!(hdr === null)))) {
          const nm = stringDowncase(String(hdr));
          if (alSeen.has(nm)) {
            return xaeRaise(("Type error: duplicate type definition " + nm));
          } else {
            return xaePrescanCollectLoop(tail(forms), mapPut(smap, stringToSymbol(("__typ_decl:" + nm)), 0n), mapPut(sdSeen, nm, true), alSeen, alNames);
          }
        } else if ((pairp(hdr) &&
          symbolp(head(hdr)) &&
          (!(head(hdr) === null)) &&
          (xaeProperListLenLoop(tail(hdr), 0n) > 0n))) {
          const nm = stringDowncase(String(head(hdr)));
          const ar = xaeProperListLenLoop(tail(hdr), 0n);
          const tps = xaeCollectSymStrs(tail(hdr), null);
          if (alSeen.has(nm)) {
            return xaeRaise(("Type error: duplicate type definition " + nm));
          } else {
            return xaePrescanCollectLoop(tail(forms), xaeSmapAddAllTparams(mapPut(smap, stringToSymbol(("__typ_decl:" + nm)), ar), tps), mapPut(sdSeen, nm, true), alSeen, alNames);
          }
        } else {
          return xaePrescanCollectLoop(tail(forms), smap, sdSeen, alSeen, alNames);
        }
      } else if (al_equal(hn, "type")) {
        if ((!(xaeProperListLenLoop(f, 0n) === 3n))) {
          return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
        } else {
          const hinfo = xaeParseTypeAliasHdr(head(tail(f)));
          const nm = al_at(hinfo, 0n);
          const ar = al_at(hinfo, 1n);
          const tps = al_at(hinfo, 2n);
          const rhs = nth(2n, f);
          if (alSeen.has(nm)) {
            return xaeRaise(("Type error: duplicate type alias " + nm));
          } else if (sdSeen.has(nm)) {
            return xaeRaise(("Type error: duplicate type definition " + nm));
          } else {
            const sm1 = mapPut(mapPut(smap, stringToSymbol(("__typ_decl:" + nm)), ar), stringToSymbol(("__typ_alias:" + nm)), [tps, rhs]);
            return xaePrescanCollectLoop(tail(forms), sm1, sdSeen, mapPut(alSeen, nm, true), cons(nm, alNames));
          }
        }
      } else {
        return xaePrescanCollectLoop(tail(forms), smap, sdSeen, alSeen, alNames);
      }
    } else {
      return xaePrescanCollectLoop(tail(forms), smap, sdSeen, alSeen, alNames);
    }
  }
}

/** Pass 2 of type prescanning: validates every collected type alias RHS for boundness, arities, and expanded validity. */
export function xaePrescanValidateAliases(alNames: unknown, smap: unknown): unknown {
  if ((alNames === null)) {
    return true;
  } else {
    const arec = xaeLookupAlias(head(alNames), smap);
    if ((!(arec === null))) {
      xaeValidateAndExpandType(al_at(arec, 1n), smap, xaeTparamSet(al_at(arec, 0n), new Map()));
    } else {
      true;
    }
    return xaePrescanValidateAliases(tail(alNames), smap);
  }
}

/** Lenient type prescan for intermediate macro-expansion waves where macro-emitted types may not yet be expanded. */
export function xaePrescanTypeDeclsSoft(forms: unknown, smap: unknown): unknown {
  const res = (() => {
    try {
      return cons(xaeOkSentinel, head(xaePrescanCollectLoop(forms, smap, new Map(), new Map(), null)));
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return tail(res);
  } else {
    return smap;
  }
}

/** Pre-populates struct, data, and type alias declarations into smap and verifies alias acyclicity and well-formedness. */
export function xaePrescanTypeDeclsLoop(forms: unknown, smap: unknown): unknown {
  const res = xaePrescanCollectLoop(forms, smap, new Map(), new Map(), null);
  const sm1 = head(res);
  const alNames = tail(res);
  if ((!(alNames === null))) {
    xaeAliasCheckAll(alNames, new Map(), sm1);
    xaePrescanValidateAliases(alNames, sm1);
  } else {
    true;
  }
  return sm1;
}

/**
 * Up-front program validation (parity with the compiler's xa-check-no-internal-ops): the whole program is walked
 * before anything runs, so malformed special-form shapes (let/case/cond/lambda/... anywhere in a body, reachable or not),
 * duplicate else clauses and forbidden internal compiler names are rejected exactly like the compilers do.
 * Returns proper list length or -1 for improper tails during up-front AST validation.
 */
export function xaePvPlen(xs: unknown, n: unknown): unknown {
  if (pairp(xs)) {
    return xaePvPlen(tail(xs), (n + 1n));
  } else if ((xs === null)) {
    return n;
  } else {
    return -1n;
  }
}

/** String-equality membership check over small fixed keyword and internal-op lists. */
export function xaePvMember(s: string, names: XaeStrList): boolean {
  return xaeListAnyP(((nm) => {
    return al_equal(s, nm);
  }), names);
}

/** Recognizes compiler-internal __xa_* operator names forbidden in user code. */
export function xaePvInternalOpP(hn: unknown): unknown {
  return xaePvMember(hn, [
    "__xa_raw_f64_struct",
    "__xa_raw_f64_ref",
    "__xa_raw_i64_struct",
    "__xa_raw_i64_ref",
    "__xa_recv_stash_take",
    "__xa_recv_stash_put",
    "__xa_recv_deadline",
    "__xa_recv_mbox_raw",
    "__xa_uniq",
    "__xa_while",
    "__xa_setq",
    "__xa_str_range_to_sym",
    "__xa_map_get_str_range",
    "__xa_mod_priv_meta",
    "__xa_mod_top",
    "__xa_contract_fail",
    "__xa_contract_nonnegative",
    "__xa_str_range_eq",
    "__xa_str_range_to_str",
    "__xa_slice_chk",
    "__xa_struct_meta",
    "__xa_data_meta",
    "__xa_par_run",
    "__xa_future",
    "__xa_par_vec",
    "__xa_par_ref"
  ]);
}

/** Checks whether a symbol name carries the reserved __xa_ compiler prefix. */
export function xaePvXaPfxP(s: unknown): unknown {
  return (al_bool((al_len(s) >= 5n)) && al_equal(al_sub(stringDowncase(s), 0n, 5n), "__xa_"));
}

/** Checks whether a symbol name carries the __xa_licm_ loop-invariant code motion prefix allowed in let/setq. */
export function xaePvLicmPfxP(s: unknown): unknown {
  return (al_bool((al_len(s) >= 10n)) && al_equal(al_sub(stringDowncase(s), 0n, 10n), "__xa_licm_"));
}

/** Rejects forbidden internal names (__xa_*, __xam_*, quote, __xa_vec_lit) in binder positions. */
export function xaePvBadBindP(s: unknown, allowLicm: unknown): unknown {
  const low = stringDowncase(s);
  if ((al_equal(low, "quote") || al_equal(low, "__xa_vec_lit"))) {
    return true;
  } else if (al_truthy(xaePvInternalOpP(low))) {
    return true;
  } else if (al_truthy(xaeMacXamPfxP(low))) {
    return true;
  } else if (al_truthy(xaePvXaPfxP(low))) {
    if (al_truthy(allowLicm)) {
      return al_bool((xaePvLicmPfxP(low) === null));
    } else {
      return true;
    }
  } else {
    return null;
  }
}

/** Rejects forbidden internal compiler symbols appearing in expression value positions. */
export function xaePvBadValSymP(s: unknown): unknown {
  const low = stringDowncase(s);
  return (
    al_equal(low, "__xa_vec_lit")
      ? true
      : al_or(
        xaePvInternalOpP(low),
        () => al_or(
          xaeMacXamPfxP(low),
          () => (al_truthy(xaePvXaPfxP(low)) ? al_bool((xaePvLicmPfxP(low) === null)) : null)
        )
      )
  );
}

/** Rejects forbidden internal compiler symbols in call-head position (permitting __xa_vec_lit and shielded hygienic builtin aliases). */
export function xaePvBadOpHeadP(s: unknown): unknown {
  const low = stringDowncase(s);
  return al_or(
    xaePvInternalOpP(low),
    () => al_or(
      xaeMacXamPfxP(low),
      () => (
        ((al_len(low) >= 8n) && al_equal(al_sub(low, 0n, 8n), "__xae_b_"))
          ? true
          : (
            al_truthy(xaePvXaPfxP(low))
              ? (al_bool((!(al_equal(low, "__xa_vec_lit")))) && al_bool((xaeShieldedBiAliasName(low) === null)))
              : null
          )
      )
    )
  );
}

/** Raises the compiler-parity error for forbidden internal compiler operators in user code. */
export function xaePvForbid(s: unknown): unknown {
  return xaeRaise(("Forbidden internal compiler op in user code: " + s));
}

/** Recognizes case default clause heads else and t for duplicate-else detection. */
export function xaePvCaseElseP(hd: unknown): unknown {
  if ((symbolp(hd) === null)) {
    return null;
  } else {
    const nm = String(hd);
    return (al_equal(nm, "else") || al_equal(nm, "t"));
  }
}

/** Identifies special forms whose argument list shape is validated up front before execution. */
export function xaePvShapeSpecialP(hn: unknown): unknown {
  return xaePvMember(hn, [
    "if",
    "let",
    "par-let",
    "let*",
    "quote",
    "setq",
    "while",
    "lambda",
    "bind",
    "mv-let",
    "case",
    "cond",
    "defvar",
    "match",
    "def",
    "defun",
    "def-",
    "defun-local",
    "return-val",
    "progn",
    "and",
    "or",
    "with-arena",
    "catch-return",
    "values",
    "future",
    "->>"
  ]);
}

/** Validates that every let/par-let/let* binding entry is a proper 2-element (lhs init) pair. */
export function xaePvShapeLetBnds(bnds: unknown, hn: unknown): unknown {
  if ((bnds === null)) {
    return true;
  } else if ((pairp(bnds) === null)) {
    return xaeRaise(("Malformed " + hn + " bindings list"));
  } else {
    const b = head(bnds);
    const n = (pairp(b) ? xaePvPlen(b, 0n) : -1n);
    if ((al_equal(n, 2n) &&
      (al_bool((head(b) === null)) === null) &&
      (symbolp(head(b)) || (pairp(head(b)) && symbolp(head(head(b))))))) {
      return xaePvShapeLetBnds(tail(bnds), hn);
    } else {
      return xaeRaise(("Invalid " + hn + " binding: " + xaeFormatSexp(b)));
    }
  }
}

/** Validates that a parameter/binder list is a proper list of non-nil symbols or (name ...) pairs. */
export function xaePvShapeParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return xaeRaise("Malformed argument list");
  } else {
    const p = head(ps);
    if (((symbolp(p) && (al_bool((p === null)) === null)) || (pairp(p) && symbolp(head(p))))) {
      return xaePvShapeParams(tail(ps));
    } else {
      return xaeRaise("Malformed argument list");
    }
  }
}

/** Validates case clause shapes, proper datum lists, and rejects duplicate else/t clauses. */
export function xaePvShapeCaseCls(cls: unknown, seen: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaeRaise("Malformed case clauses");
    } else if ((xaePvPlen(cl, 0n) < 1n)) {
      return xaeRaise("Malformed case clauses");
    } else if ((pairp(head(cl)) && (xaePvPlen(head(cl), 0n) < 0n))) {
      return xaeRaise("Malformed case datum list");
    } else if (al_truthy(xaePvCaseElseP(head(cl)))) {
      if (al_truthy(seen)) {
        return xaeRaise("Duplicate else clause in case");
      } else {
        return xaePvShapeCaseCls(tail(cls), true);
      }
    } else {
      return xaePvShapeCaseCls(tail(cls), seen);
    }
  }
}

/** Validates that every cond clause is a non-empty proper list. */
export function xaePvShapeCondCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((cl === null)) {
      return xaeRaise("Empty cond clause");
    } else if ((xaePvPlen(cl, 0n) < 1n)) {
      return xaeRaise("Malformed cond clauses");
    } else {
      return xaePvShapeCondCls(tail(cls));
    }
  }
}

/** Validates that every match clause is a non-empty proper list. */
export function xaePvShapeMatchCls(cls: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else if ((xaePvPlen(head(cls), 0n) < 1n)) {
    return xaeRaise("Malformed match clauses");
  } else {
    return xaePvShapeMatchCls(tail(cls));
  }
}

/** Validates arity and sub-clause structure for case, cond, defvar, match, def*, return-val, future, and ->>. */
export function xaePvShapeFormB(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "case")) {
    if ((n < 1n)) {
      return xaeRaise("case requires a key expression");
    } else {
      return xaePvShapeCaseCls(tail(args), null);
    }
  } else if (al_equal(hn, "cond")) {
    return xaePvShapeCondCls(args);
  } else if (al_equal(hn, "defvar")) {
    if ((al_equal(n, 2n) && symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      return xaeRaise("defvar requires name and value");
    }
  } else if (al_equal(hn, "match")) {
    if ((n < 1n)) {
      return xaeRaise("match requires a scrutinee expression");
    } else {
      return xaePvShapeMatchCls(tail(args));
    }
  } else if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    if ((n < 3n)) {
      return xaeRaise("defun requires name, params, and body");
    } else {
      const _h = xaeParseFnHdr(head(args));
      return xaePvShapeParams(nth(1n, args));
    }
  } else if (al_equal(hn, "return-val")) {
    if ((n > 1n)) {
      return xaeRaise("return-val expects at most 1 arg");
    } else {
      return true;
    }
  } else if (al_equal(hn, "future")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      return xaeRaise("future expects 1 arg");
    }
  } else if (al_equal(hn, "->>")) {
    if ((n < 1n)) {
      return xaeRaise("Syntax error: ->> requires at least 1 argument");
    } else {
      return xaeThreadValidateSteps(tail(args));
    }
  } else {
    return true;
  }
}

/** Validates arity and binder structure for if, let*, quote, setq, while, lambda, and bind/mv-let. */
export function xaePvShapeFormA(hn: unknown, args: unknown, n: unknown): unknown {
  if (al_equal(hn, "if")) {
    if (((n < 2n) || (n > 3n))) {
      return xaeRaise("Malformed if");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if ((n < 2n)) {
      return xaeRaise(("Malformed " + hn));
    } else {
      return xaePvShapeLetBnds(head(args), hn);
    }
  } else if (al_equal(hn, "quote")) {
    if (al_equal(n, 1n)) {
      return true;
    } else {
      return xaeRaise("quote expects 1 arg");
    }
  } else if (al_equal(hn, "setq")) {
    if ((al_equal(n, 2n) === null)) {
      return xaeRaise("Malformed setq");
    } else if ((symbolp(head(args)) && (al_bool((head(args) === null)) === null))) {
      return true;
    } else {
      return xaeRaise(("setq target must be symbol: " + xaeFormatSexp(head(args))));
    }
  } else if (al_equal(hn, "while")) {
    if ((n < 1n)) {
      return xaeRaise("Malformed while");
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if ((n < 2n)) {
      return xaeRaise("lambda requires params and body");
    } else {
      const _r = xaeRejectTypedBinders(head(args));
      return xaePvShapeParams(head(args));
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if ((n < 3n)) {
      return xaeRaise("mv-let requires vars, producer, and body");
    } else {
      const _r = xaeRejectTypedBinders(head(args));
      return xaePvShapeParams(head(args));
    }
  } else {
    return xaePvShapeFormB(hn, args, n);
  }
}

/** Rejects impure setq/while/defvar up front and delegates remaining special-form shape checks. */
export function xaePvShapeForm(hn: unknown, args: unknown): unknown {
  if ((al_equal(hn, "setq") || al_equal(hn, "while") || al_equal(hn, "defvar"))) {
    return xaeRaise(("Pure error: Alien is strictly pure; " + hn + " is not supported"));
  } else {
    return xaePvShapeFormC(hn, args);
  }
}

/** Verifies proper argument lists on recognized special forms before dispatching shape validation. */
export function xaePvShapeFormC(hn: unknown, args: unknown): unknown {
  if (al_truthy(xaePvShapeSpecialP(hn))) {
    const n = xaePvPlen(args, 0n);
    if ((n < 0n)) {
      return xaeRaise(("Malformed " + hn + ": improper argument list"));
    } else {
      return xaePvShapeFormA(hn, args, n);
    }
  } else {
    return true;
  }
}

/** declarations (type names, binder heads): every symbol is checked as a binder name */
export function xaePvDecl(d: unknown): unknown {
  if (symbolp(d)) {
    if (al_truthy(xaePvBadBindP(String(d), null))) {
      return xaePvForbid(String(d));
    } else {
      return true;
    }
  } else if (pairp(d)) {
    return xaePvDeclList(d);
  } else {
    return true;
  }
}

/** Walks a declaration list or dotted pair validating every symbol with xae-pv-decl. */
export function xaePvDeclList(d: unknown): unknown {
  if (pairp(d)) {
    const _a = xaePvDecl(head(d));
    return xaePvDeclList(tail(d));
  } else if ((d === null)) {
    return true;
  } else {
    return xaePvDecl(d);
  }
}

/** Recursively runs up-front program validation over every expression in a list. */
export function xaePvExprs(xs: unknown, istop: unknown): unknown {
  if (pairp(xs)) {
    const _a = xaePvExpr(head(xs), istop);
    return xaePvExprs(tail(xs), istop);
  } else if ((xs === null)) {
    return true;
  } else {
    return xaePvExpr(xs, istop);
  }
}

/** Validates only the body expressions of case/match clauses (skipping literal keys/patterns). */
export function xaePvClausesBodies(cls: unknown): unknown {
  if (pairp(cls)) {
    const cl = head(cls);
    const _a = (pairp(cl) ? xaePvExprs(tail(cl), null) : xaePvExpr(cl, null));
    return xaePvClausesBodies(tail(cls));
  } else {
    return true;
  }
}

/** Validates both test and body expressions of every cond clause. */
export function xaePvClausesAll(cls: unknown): unknown {
  if (pairp(cls)) {
    const cl = head(cls);
    const _a = (pairp(cl) ? xaePvExprs(cl, null) : xaePvExpr(cl, null));
    return xaePvClausesAll(tail(cls));
  } else {
    return true;
  }
}

/** Validates recv-match clause timeouts (:after), guards (:when), and bodies while skipping pattern heads. */
export function xaePvRecvClauses(cls: unknown): unknown {
  if (pairp(cls)) {
    const cl = head(cls);
    const _a = (
      (pairp(cl) === null)
        ? xaePvExpr(cl, null)
        : (() => {
          const pat = head(cl);
          if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(String(head(pat))), ":after"))) {
            const _b = xaePvExprs(tail(pat), null);
            return xaePvExprs(tail(cl), null);
          } else {
            const rest = tail(cl);
            return xaePvExprs((
              (pairp(rest) && symbolp(head(rest)) && al_equal(stringDowncase(String(head(rest))), ":when"))
                ? tail(rest)
                : rest
            ), null);
          }
        })()
    );
    return xaePvRecvClauses(tail(cls));
  } else {
    return true;
  }
}

/** Validates let/par-let/let* binding names against forbidden internal symbols and checks initializer expressions. */
export function xaePvLetBnds(bnds: unknown): unknown {
  if (pairp(bnds)) {
    const b = head(bnds);
    const _a = (pairp(b) ? (() => {
      const v = head(b);
      const _n = (symbolp(v) ? (al_truthy(xaePvBadBindP(String(v), true)) ? xaePvForbid(String(v)) : true) : ((pairp(v) && symbolp(head(v))) ? (() => {
        const _h = (al_truthy(xaePvBadBindP(String(head(v)), true)) ? xaePvForbid(String(head(v))) : true);
        return xaePvDeclList(tail(v));
      })() : (pairp(v) ? xaePvDecl(v) : true)));
      return xaePvExprs(tail(b), null);
    })() : ((symbolp(b) && al_truthy(xaePvBadBindP(String(b), true))) ? xaePvForbid(String(b)) : true));
    return xaePvLetBnds(tail(bnds));
  } else {
    return true;
  }
}

/** Validates lambda/mv-let/bind/export binder lists against forbidden internal symbols. */
export function xaePvSymsOrExprs(xs: unknown, allowLicm: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) === null)) {
    if (symbolp(xs)) {
      if (al_truthy(xaePvBadBindP(String(xs), allowLicm))) {
        return xaePvForbid(String(xs));
      } else {
        return true;
      }
    } else {
      return xaePvExpr(xs, null);
    }
  } else {
    const x = head(xs);
    const _a = (
      symbolp(x)
        ? (al_truthy(xaePvBadBindP(String(x), allowLicm)) ? xaePvForbid(String(x)) : true)
        : xaePvExpr(x, null)
    );
    return xaePvSymsOrExprs(tail(xs), allowLicm);
  }
}

/** Validates def/defun typed parameter lists (plain, (name type), or (name type pred)) against forbidden internal names. */
export function xaePvTypedParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    if ((symbolp(ps) && al_truthy(xaePvBadBindP(String(ps), null)))) {
      return xaePvForbid(String(ps));
    } else {
      return true;
    }
  } else {
    const p = head(ps);
    const _a = (symbolp(p) ? (al_truthy(xaePvBadBindP(String(p), null)) ? xaePvForbid(String(p)) : true) : ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))) && (tail(tail(tail(p))) === null)) ? (() => {
      const _n = (
        symbolp(head(p))
          ? (al_truthy(xaePvBadBindP(String(head(p)), null)) ? xaePvForbid(String(head(p))) : true)
          : xaePvDecl(head(p))
      );
      const _t = xaePvDecl(head(tail(p)));
      return xaePvExpr(nth(2n, p), null);
    })() : (pairp(p) ? xaePvDecl(p) : true)));
    return xaePvTypedParams(tail(ps));
  }
}

/** Checks whether a def parameter list has valid bare-symbol, (name type), or (name type pred) entries. */
export function xaePvParamListP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((symbolp(p) ||
      (pairp(p) && symbolp(head(p)) && pairp(tail(p)) && (tail(tail(p)) === null)) ||
      (pairp(p) &&
        symbolp(head(p)) &&
        pairp(tail(p)) &&
        pairp(tail(tail(p))) &&
        (tail(tail(tail(p))) === null)))) {
      return xaePvParamListP(tail(ps));
    } else {
      return null;
    }
  }
}

/** Validates a top-level def/defun name (or generic header), parameter list, optional -> return type, and body expressions. */
export function xaePvDefForm(args: unknown): unknown {
  const fn = (pairp(args) ? xaeDefHdrName(head(args)) : null);
  if (((!(fn === null)) && pairp(tail(args)) && al_truthy(xaePvParamListP(nth(1n, args))))) {
    const _f = (al_truthy(xaePvBadBindP(String(fn), null)) ? xaePvForbid(String(fn)) : true);
    const _tp = (pairp(head(args)) ? xaePvDeclList(tail(head(args))) : true);
    const _p = xaePvTypedParams(nth(1n, args));
    const rest = tail(tail(args));
    if ((pairp(rest) && symbolp(head(rest)) && al_equal(String(head(rest)), "->") && pairp(tail(rest)))) {
      const _r = xaePvDecl(nth(1n, rest));
      return xaePvExprs(tail(tail(rest)), null);
    } else {
      return xaePvExprs(rest, null);
    }
  } else {
    return xaePvExprs(args, null);
  }
}

/** Dispatches AST validation for lambda, bind, setq/defvar, top-level defs, struct/data/type, export, and module forms. */
export function xaePvFormB(hn: unknown, args: unknown, istop: unknown): unknown {
  if ((al_equal(hn, "lambda") || al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    if (pairp(args)) {
      const _a = xaePvSymsOrExprs(head(args), null);
      return xaePvExprs(tail(args), null);
    } else {
      return xaePvExprs(args, null);
    }
  } else if ((al_equal(hn, "setq") || al_equal(hn, "defvar"))) {
    if ((pairp(args) && symbolp(head(args)))) {
      if (al_truthy(xaePvBadBindP(String(head(args)), al_equal(hn, "setq")))) {
        return xaePvForbid(String(head(args)));
      } else {
        return xaePvExprs(tail(args), null);
      }
    } else {
      return xaePvExprs(args, null);
    }
  } else if ((al_truthy(istop) && al_equal(hn, "progn"))) {
    return xaePvExprs(args, true);
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defun") ||
      al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local")))) {
    return xaePvDefForm(args);
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defstruct") || al_equal(hn, "struct") || al_equal(hn, "data")))) {
    return xaePvDeclList(args);
  } else if ((al_truthy(istop) && al_equal(hn, "type"))) {
    const n = xaePvPlen(args, 0n);
    if ((!(al_equal(n, 2n)))) {
      return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))");
    } else {
      const _h = xaeParseTypeAliasHdr(head(args));
      return xaePvDeclList(args);
    }
  } else if ((al_truthy(istop) && al_equal(hn, "export"))) {
    return xaePvSymsOrExprs(args, null);
  } else if ((al_truthy(istop) && al_equal(hn, "module"))) {
    return xaePvExprs((pairp(args) ? tail(args) : args), true);
  } else {
    return xaePvExprs(args, null);
  }
}

/** Walks elements of a quasiquote list during up-front program validation. */
export function xaePvQqList(xs: unknown, depth: unknown): unknown {
  if (pairp(xs)) {
    const _a = xaePvQqWalk(head(xs), depth);
    return xaePvQqList(tail(xs), depth);
  } else if ((xs === null)) {
    return true;
  } else {
    return xaePvQqWalk(xs, depth);
  }
}

/** Walks elements of a quasiquote vector during up-front program validation. */
export function xaePvQqVec(v: unknown, i: unknown, n: unknown, depth: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const _a = xaePvQqWalk(al_at(v, i), depth);
    return xaePvQqVec(v, al_wrap((i + 1n)), n, depth);
  }
}

/** Tracks quasiquote nesting depth so only depth-0 unquote/unquote-splicing holes are validated as code. */
export function xaePvQqWalk(e: unknown, depth: unknown): unknown {
  if (vecp(e)) {
    return xaePvQqVec(e, 0n, al_len(e), depth);
  } else if ((pairp(e) === null)) {
    return true;
  } else {
    const hd = head(e);
    const tl = tail(e);
    if (symbolp(hd)) {
      const hn = stringDowncase(String(hd));
      if (((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if ((depth === 0n)) {
          return xaePvExpr(head(tl), null);
        } else {
          return xaePvQqWalk(head(tl), al_wrap((depth - 1n)));
        }
      } else if ((al_equal(hn, "quasiquote") && pairp(tl) && (tail(tl) === null))) {
        return xaePvQqWalk(head(tl), al_wrap((depth + 1n)));
      } else {
        const _a = xaePvQqWalk(hd, depth);
        return xaePvQqList(tl, depth);
      }
    } else {
      const _a = xaePvQqWalk(hd, depth);
      return xaePvQqList(tl, depth);
    }
  }
}

/**
 * Duplicate binder / case-key checks (mirror of the compiler's xa-chk-dup-form; same messages)
 * Extracts the bare symbol name from a plain or (name ...) binder form for duplicate-binder checking.
 */
export function xaePvBinderName(b: unknown): unknown {
  if (symbolp(b)) {
    return b;
  } else if ((pairp(b) && symbolp(head(b)))) {
    return head(b);
  } else {
    return null;
  }
}

/** Rejects case-insensitive duplicate parameter or variable names in def/lambda/bind/mv-let forms. */
export function xaePvDupBinders(xs: unknown, seen: unknown, what: unknown, ctx: unknown): unknown {
  if ((pairp(xs) === null)) {
    return true;
  } else {
    const nm = xaePvBinderName(head(xs));
    if ((nm === null)) {
      return xaePvDupBinders(tail(xs), seen, what, ctx);
    } else {
      const key = stringDowncase(String(nm));
      if (seen.has(key)) {
        return xaeRaise(("Duplicate " + what + " " + String(nm) + " in " + ctx));
      } else {
        return xaePvDupBinders(tail(xs), mapPut(seen, key, true), what, ctx);
      }
    }
  }
}

/** Rejects case-insensitive duplicate binding names in let and par-let forms. */
export function xaePvDupLetBnds(bnds: unknown, seen: unknown, hn: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return true;
  } else {
    const b = head(bnds);
    const nm = (pairp(b) ? xaePvBinderName(head(b)) : xaePvBinderName(b));
    if ((nm === null)) {
      return xaePvDupLetBnds(tail(bnds), seen, hn);
    } else {
      const key = stringDowncase(String(nm));
      if (seen.has(key)) {
        return xaeRaise(("Duplicate binding " + String(nm) + " in " + hn));
      } else {
        return xaePvDupLetBnds(tail(bnds), mapPut(seen, key, true), hn);
      }
    }
  }
}

/** Encodes a case datum with a type prefix (y:/n:/s:/o:) so distinct types with matching string forms do not collide. */
export function xaePvCaseKeyTag(k: unknown): unknown {
  if ((k === null)) {
    return "o:nil";
  } else if (symbolp(k)) {
    return ("y:" + stringDowncase(String(k)));
  } else if (numberp(k)) {
    return ("n:" + String(k));
  } else if (stringp(k)) {
    return ("s:" + k);
  } else {
    return ("o:" + String(k));
  }
}

/** Checks a clause's case keys against already-seen tags, raising on duplicate case keys. */
export function xaePvCaseKeys(ks: unknown, seen: unknown): unknown {
  if ((pairp(ks) === null)) {
    return seen;
  } else {
    const tag = xaePvCaseKeyTag(head(ks));
    if (seen.has(tag)) {
      return xaeRaise(("Duplicate case key " + ((head(ks) === null) ? "nil" : String(head(ks)))));
    } else {
      return xaePvCaseKeys(tail(ks), mapPut(seen, tag, true));
    }
  }
}

/** Scans all non-else clauses of a case form to reject duplicate datum keys across arms. */
export function xaePvCaseDups(cls: unknown, seen: unknown): unknown {
  if ((pairp(cls) === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && (xaePvCaseElseP(head(cl)) === null))) {
      const hd = head(cl);
      return xaePvCaseDups(tail(cls), xaePvCaseKeys((pairp(hd) ? hd : ((hd === null) ? null : [hd])), seen));
    } else {
      return xaePvCaseDups(tail(cls), seen);
    }
  }
}

/** Dispatches up-front duplicate binder and duplicate case-key checks for binding and case forms. */
export function xaePvDupForm(hn: unknown, args: unknown): unknown {
  if ((al_equal(hn, "def") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun-local"))) {
    const fn = (pairp(args) ? xaeDefHdrName(head(args)) : null);
    if (((!(fn === null)) && pairp(tail(args)))) {
      return xaePvDupBinders(nth(1n, args), new Map(), "parameter", String(fn));
    } else {
      return true;
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xaePvDupBinders(head(args), new Map(), "parameter", "lambda");
    } else {
      return true;
    }
  } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
    if (pairp(args)) {
      return xaePvDupBinders(head(args), new Map(), "variable", hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let"))) {
    if (pairp(args)) {
      return xaePvDupLetBnds(head(args), new Map(), hn);
    } else {
      return true;
    }
  } else if ((al_equal(hn, "case") && pairp(args))) {
    return xaePvCaseDups(tail(args), new Map());
  } else {
    return true;
  }
}

/** Validates one special form or call expression for shape, duplicates, forbidden ops, and sub-expressions. */
export function xaePvForm(hd: unknown, hn: unknown, args: unknown, istop: unknown): unknown {
  const _shape = xaePvShapeForm(hn, args);
  const _dup = (al_equal(hn, "quote") ? true : xaePvDupForm(hn, args));
  if (al_equal(hn, "quote")) {
    return true;
  } else if (al_equal(hn, "quasiquote")) {
    if ((pairp(args) && (tail(args) === null))) {
      return xaePvQqWalk(head(args), 0n);
    } else {
      return xaeRaise("quasiquote expects 1 arg");
    }
  } else if (al_equal(hn, "__xa_vec_lit")) {
    if ((xaePvPlen(args, 0n) < 0n)) {
      return xaeRaise("Malformed vector literal: improper argument list");
    } else {
      return true;
    }
  } else if (al_truthy(xaePvBadOpHeadP(hn))) {
    return xaePvForbid(String(hd));
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if (pairp(args)) {
      const _a = xaePvLetBnds(head(args));
      return xaePvExprs(tail(args), null);
    } else {
      return xaePvExprs(args, null);
    }
  } else if (al_equal(hn, "cond")) {
    return xaePvClausesAll(args);
  } else if ((al_equal(hn, "case") || al_equal(hn, "match"))) {
    if (pairp(args)) {
      const _a = xaePvExpr(head(args), null);
      return xaePvClausesBodies(tail(args));
    } else {
      return xaePvExprs(args, null);
    }
  } else if (al_equal(hn, "recv-match")) {
    return xaePvRecvClauses(args);
  } else {
    return xaePvFormB(hn, args, istop);
  }
}

/** Recursively validates a single expression node for forbidden symbols and malformed special forms. */
export function xaePvExpr(e: unknown, istop: unknown): unknown {
  if (symbolp(e)) {
    if (((al_bool((e === null)) === null) && al_truthy(xaePvBadValSymP(String(e))))) {
      return xaePvForbid(String(e));
    } else {
      return true;
    }
  } else if ((pairp(e) === null)) {
    return true;
  } else if (symbolp(head(e))) {
    return xaePvForm(head(e), stringDowncase(String(head(e))), tail(e), istop);
  } else {
    return xaePvExprs(e, null);
  }
}

/** Entry point running full up-front compiler-parity program validation across top-level forms. */
export function xaePrevalidate(forms: unknown): unknown {
  return xaePvExprs(forms, true);
}

/**
 * Pre-macro internal-op scan (runs even when defmacro is present so unexpanded
 * defmacro bodies, discarded macro args, and def/def- __xam_* names are checked).
 * Walks a quasiquote list during the pre-macro internal-op scan.
 */
export function xaePviQqList(xs: unknown, depth: unknown): unknown {
  if (pairp(xs)) {
    const _a = xaePviQqWalk(head(xs), depth);
    return xaePviQqList(tail(xs), depth);
  } else if ((xs === null)) {
    return true;
  } else {
    return xaePviQqWalk(xs, depth);
  }
}

/** Walks a quasiquote vector during the pre-macro internal-op scan. */
export function xaePviQqVec(v: unknown, i: unknown, n: unknown, depth: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const _a = xaePviQqWalk(al_at(v, i), depth);
    return xaePviQqVec(v, al_wrap((i + 1n)), n, depth);
  }
}

/** Tracks quasiquote nesting depth during the pre-macro scan to check depth-0 unquote holes for forbidden ops. */
export function xaePviQqWalk(e: unknown, depth: unknown): unknown {
  if (vecp(e)) {
    return xaePviQqVec(e, 0n, al_len(e), depth);
  } else if ((pairp(e) === null)) {
    return true;
  } else {
    const hd = head(e);
    const tl = tail(e);
    if (symbolp(hd)) {
      const hn = stringDowncase(String(hd));
      if (((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if ((depth === 0n)) {
          return xaePviExpr(head(tl));
        } else {
          return xaePviQqWalk(head(tl), al_wrap((depth - 1n)));
        }
      } else if ((al_equal(hn, "quasiquote") && pairp(tl) && (tail(tl) === null))) {
        return xaePviQqWalk(head(tl), al_wrap((depth + 1n)));
      } else {
        const _a = xaePviQqWalk(hd, depth);
        return xaePviQqList(tl, depth);
      }
    } else {
      const _a = xaePviQqWalk(hd, depth);
      return xaePviQqList(tl, depth);
    }
  }
}

/** Checks let/par-let/let* bindings for forbidden __xa_/__xam_ symbols before macro expansion runs. */
export function xaePviLetBnds(bnds: unknown): unknown {
  if (pairp(bnds)) {
    const b = head(bnds);
    const _a = (pairp(b) ? (() => {
      const v = head(b);
      const _n = (symbolp(v) ? (al_truthy(xaePvBadBindP(String(v), true)) ? xaePvForbid(String(v)) : true) : ((pairp(v) && symbolp(head(v))) ? (() => {
        const _h = (al_truthy(xaePvBadBindP(String(head(v)), true)) ? xaePvForbid(String(head(v))) : true);
        return xaePvDeclList(tail(v));
      })() : (pairp(v) ? xaePvDecl(v) : true)));
      return xaePviList(tail(b));
    })() : ((symbolp(b) && al_truthy(xaePvBadBindP(String(b), true))) ? xaePvForbid(String(b)) : true));
    return xaePviLetBnds(tail(bnds));
  } else {
    return true;
  }
}

/** Runs the pre-macro internal-op scan across every form in a list. */
export function xaePviList(xs: unknown): unknown {
  if (pairp(xs)) {
    const _a = xaePviExpr(head(xs));
    return xaePviList(tail(xs));
  } else if ((xs === null)) {
    return true;
  } else {
    return xaePviExpr(xs);
  }
}

/** Rejects forbidden internal prefixes in defmacro parameter lists before macro registration. */
export function xaePviMacParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (symbolp(ps)) {
    const low = stringDowncase(String(ps));
    if ((al_truthy(xaePvXaPfxP(low)) ||
      al_truthy(xaeMacXamPfxP(low)) ||
      al_truthy(xaePvInternalOpP(low)))) {
      return xaePvForbid(String(ps));
    } else {
      return true;
    }
  } else if (pairp(ps)) {
    const _a = xaePviMacParams(head(ps));
    return xaePviMacParams(tail(ps));
  } else {
    return true;
  }
}

/** Rejects forbidden internal prefixes in def/defun parameter names, types, and refinement predicates pre-macro. */
export function xaePviDefParams(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (symbolp(ps)) {
    if (al_truthy(xaePvBadBindP(String(ps), null))) {
      return xaePvForbid(String(ps));
    } else {
      return true;
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const _a = (symbolp(p) ? (al_truthy(xaePvBadBindP(String(p), null)) ? xaePvForbid(String(p)) : true) : ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) ? (() => {
      const _n = (
        symbolp(head(p))
          ? (al_truthy(xaePvBadBindP(String(head(p)), null)) ? xaePvForbid(String(head(p))) : true)
          : xaePvDecl(head(p))
      );
      const _t = xaePvDecl(head(tail(p)));
      return xaePviList(tail(tail(p)));
    })() : (pairp(p) ? xaePvDecl(p) : true)));
    return xaePviDefParams(tail(ps));
  } else {
    return true;
  }
}

/** Pre-macro AST walker rejecting forbidden internal ops and malformed quote/quasiquote/vector literals even in unexpanded code. */
export function xaePviExpr(e: unknown): unknown {
  if (symbolp(e)) {
    if (((!(e === null)) && al_truthy(xaePvBadValSymP(String(e))))) {
      return xaePvForbid(String(e));
    } else {
      return true;
    }
  } else if ((!pairp(e))) {
    return true;
  } else if (symbolp(head(e))) {
    const hd = head(e);
    const hn = stringDowncase(String(hd));
    const tl = tail(e);
    if (al_equal(hn, "quote")) {
      if ((pairp(tl) && (tail(tl) === null))) {
        return true;
      } else {
        return xaeRaise("Malformed quote: expects 1 argument");
      }
    } else if (al_equal(hn, "__xa_vec_lit")) {
      if ((xaePvPlen(tl, 0n) < 0n)) {
        return xaeRaise("Malformed vector literal: improper argument list");
      } else {
        return true;
      }
    } else if (al_equal(hn, "quasiquote")) {
      if ((pairp(tl) && (tail(tl) === null))) {
        return xaePviQqWalk(head(tl), 0n);
      } else {
        return xaeRaise("quasiquote expects 1 arg");
      }
    } else if (al_truthy(xaePvBadOpHeadP(hn))) {
      return xaePvForbid(String(hd));
    } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
      if (pairp(tl)) {
        const _a = xaePviLetBnds(head(tl));
        return xaePviList(tail(tl));
      } else {
        return xaePviList(tl);
      }
    } else if (al_equal(hn, "defmacro")) {
      const _n = (
        (pairp(tl) && symbolp(head(tl)) && al_truthy(xaePvBadBindP(String(head(tl)), null)))
          ? xaePvForbid(String(head(tl)))
          : true
      );
      if ((pairp(tl) && pairp(tail(tl)))) {
        const _p = xaePviMacParams(head(tail(tl)));
        return xaePviList(tail(tail(tl)));
      } else {
        return xaePviList((pairp(tl) ? tail(tl) : tl));
      }
    } else if ((al_equal(hn, "def") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun-local"))) {
      const fn = (pairp(tl) ? xaeDefHdrName(head(tl)) : null);
      const _n = (
        ((!(fn === null)) && al_truthy(xaePvBadBindP(String(fn), null)))
          ? xaePvForbid(String(fn))
          : true
      );
      const _tp = ((pairp(tl) && pairp(head(tl))) ? xaePvDeclList(tail(head(tl))) : true);
      if ((pairp(tl) && pairp(tail(tl)))) {
        const _p = xaePviDefParams(head(tail(tl)));
        return xaePviList(tail(tail(tl)));
      } else {
        return xaePviList((pairp(tl) ? tail(tl) : tl));
      }
    } else {
      return xaePviList(tl);
    }
  } else {
    return xaePviList(e);
  }
}

/** Pre-macro internal-op scan for one top-level form, treating only top-level/module/progn `(type ...)` as declarations. */
export function xaePviTop(e: unknown): unknown {
  if ((pairp(e) && symbolp(head(e)))) {
    const hn = stringDowncase(String(head(e)));
    const tl = tail(e);
    if (al_equal(hn, "type")) {
      return xaePvDeclList(tl);
    } else if (al_equal(hn, "progn")) {
      return xaePviTopList(tl);
    } else if ((al_equal(hn, "module") && pairp(tl))) {
      return xaePviTopList(tail(tl));
    } else {
      return xaePviExpr(e);
    }
  } else {
    return xaePviExpr(e);
  }
}

/** Runs the top-level pre-macro internal-op scan across a sequence of top-level forms. */
export function xaePviTopList(xs: unknown): unknown {
  if (pairp(xs)) {
    const _a = xaePviTop(head(xs));
    return xaePviTopList(tail(xs));
  } else if ((xs === null)) {
    return true;
  } else {
    return xaePviExpr(xs);
  }
}

/** Entry point running the pre-macro internal-op scan over a raw program before defmacro expansion. */
export function xaePviForms(forms: unknown): unknown {
  return xaePviTopList(forms);
}

/** Evaluates a sequence of top-level forms in order, threading genv and returning the final form's value. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalFormsLoop(forms: unknown, genv: unknown, last: unknown): unknown {
  if ((forms === null)) {
    return [last, genv];
  } else {
    const [v, ng] = xaeEval(head(forms), genv);
    return xaeEvalFormsLoop(tail(forms), ng, v);
  }
}

/** Adds one non-&rest parameter or binding symbol into a macro-shadowing lexical map. */
export function xaeMacBindOne(p: unknown, lex: unknown): unknown {
  const s = (pairp(p) ? head(p) : p);
  if ((symbolp(s) && (!(s === null)) && (!(al_eq(s, sym("&rest")))))) {
    return mapPut(lex, stringDowncase(String(s)), true);
  } else {
    return lex;
  }
}

/** Adds a proper or dotted parameter list into a macro-shadowing lexical map. */
export function xaeMacBindPs(ps: unknown, lex: unknown): unknown {
  if ((ps === null)) {
    return lex;
  } else if (pairp(ps)) {
    return xaeMacBindPs(tail(ps), xaeMacBindOne(head(ps), lex));
  } else {
    return xaeMacBindOne(ps, lex);
  }
}

/** Fast-path check testing whether a program (including inside modules) defines any defmacro. */
export function xaeHasDefmacroP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hn = stringDowncase(String(head(head(forms))));
    if (al_equal(hn, "defmacro")) {
      return true;
    } else if ((al_equal(hn, "module") && pairp(tail(head(forms))) && pairp(tail(tail(head(forms)))))) {
      return al_or(xaeHasDefmacroP(tail(tail(head(forms)))), () => xaeHasDefmacroP(tail(forms)));
    } else {
      return xaeHasDefmacroP(tail(forms));
    }
  } else {
    return xaeHasDefmacroP(tail(forms));
  }
}

/** Detects !cap annotations on defmacro bodies so impure macros can be rejected. */
export function xaeMacCapSpecP(x: unknown): unknown {
  return al_or(xaeSymBangP(x), () => (pairp(x) ? xaeSymBangP(head(x)) : null));
}

/** Checks whether a symbol carries the reserved __xam_ internal macro-expander prefix. */
export function xaeMacXamPfxP(s: unknown): unknown {
  const low = stringDowncase(s);
  return (al_bool((al_len(low) >= 6n)) && al_equal(al_sub(low, 0n, 6n), "__xam_"));
}

/** Lists special forms, contract/proof keywords, and reserved prefixes that cannot be named by defmacro. */
export function xaeMacReservedP(hn: unknown): unknown {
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

/** Parses the numeric expansion id out of a __mg_<id>_... gensym name, returning -1 if malformed. */
export function xaeMacMgidLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if ((c === 95n)) {
      if ((i > 5n)) {
        return acc;
      } else {
        return -1n;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaeMacMgidLoop(s, al_wrap((i + 1n)), n, ((acc * 10n) + al_wrap((c - 48n))));
    } else {
      return -1n;
    }
  }
}

/** Collects all __mg_<id>_... gensym symbols passed into a macro via its arguments as legitimate pass-throughs. */
export function xaeMacMgCollect(stk: readonly unknown[], am: XaeStrSet): XaeStrSet {
  if ((stk === null)) {
    return am;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const s = stringDowncase(String(x));
      if (((al_len(s) >= 7n) &&
        al_equal(al_sub(s, 0n, 5n), "__mg_") &&
        (xaeMacMgidLoop(s, 5n, al_len(s), 0n) >= 0n))) {
        return xaeMacMgCollect(rem, mapPut(am, s, true));
      } else {
        return xaeMacMgCollect(rem, am);
      }
    } else if (pairp(x)) {
      return xaeMacMgCollect(cons(head(x), cons(tail(x), rem)), am);
    } else if (vecp(x)) {
      return xaeMacMgCollect(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), am);
    } else {
      return xaeMacMgCollect(rem, am);
    }
  }
}

/**
 * Macro output may only contain gensym-prefixed (__mg_<id>_...) symbols that this expansion generated itself
 * (id == its own expansion id) or that were handed to it in its arguments; anything else is a forged name.
 * Inserts a list of allowed keys into a membership set map.
 */
export function xaeMacIdsPut<K>(ids: readonly K[], am: ReadonlyMap<K, boolean>): ReadonlyMap<K, boolean> {
  if ((ids === null)) {
    return am;
  } else {
    return xaeMacIdsPut(tail(ids), mapPut(am, head(ids), true));
  }
}

/** a name derived from a received/defined gensym: the full name followed by a suffix whose first character is not alphanumeric */
export function xaeMacDerivedP(s: string, am: XaeStrSet, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const c = al_at(s, i);
    return al_bool((!(((c >= 48n) && (c <= 57n)) || ((c >= 97n) && (c <= 122n)) || ((c >= 65n) && (c <= 90n)))));
  })())) {
    if (am.has(al_sub(s, 0n, i))) {
      return true;
    } else {
      return xaeMacDerivedP(s, am, al_wrap((i + 1n)), n);
    }
  } else {
    return xaeMacDerivedP(s, am, al_wrap((i + 1n)), n);
  }
}

/** Audits macro expansion output, rejecting emitted __xa_/__xam_ internals and forged/colliding __mg_ gensyms; returns updated global gensym map. */
export function xaeMacChkOutLoop(stk: readonly unknown[], args: unknown, mid: unknown, am: unknown, dids: XaeStrList, gm: ReadonlyMap<string, unknown>): ReadonlyMap<string, unknown> {
  if ((stk === null)) {
    return gm;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const s = stringDowncase(String(x));
      if ((((al_len(s) >= 5n) && al_equal(al_sub(s, 0n, 5n), "__xa_")) ||
        ((al_len(s) >= 6n) && al_equal(al_sub(s, 0n, 6n), "__xam_")))) {
        return xaeRaise(("Macro output cannot emit internal symbol " + String(x)));
      } else if (((al_len(s) >= 7n) && al_equal(al_sub(s, 0n, 5n), "__mg_"))) {
        const id = xaeMacMgidLoop(s, 5n, al_len(s), 0n);
        if ((id < 0n)) {
          return xaeMacChkOutLoop(rem, args, mid, am, dids, gm);
        } else if ((id === mid)) {
          return xaeMacChkOutLoop(rem, args, mid, am, dids, mapPut(gm, s, mid));
        } else {
          const am2 = (numberp(am) ? xaeMacIdsPut(dids, xaeMacMgCollect([args], new Map())) : am);
          if (am2.has(s)) {
            return xaeMacChkOutLoop(rem, args, mid, am2, dids, gm);
          } else if ((al_truthy(xaeMacDerivedP(s, am2, 7n, al_len(s))) &&
            al_truthy((() => {
              const ow = gm.get(s);
              return (al_bool((ow === null)) || al_equal(ow, mid));
            })()))) {
            return xaeMacChkOutLoop(rem, args, mid, am2, dids, mapPut(gm, s, mid));
          } else {
            return xaeRaise(("Macro output cannot emit reserved gensym symbol " + String(x)));
          }
        }
      } else {
        return xaeMacChkOutLoop(rem, args, mid, am, dids, gm);
      }
    } else if (pairp(x)) {
      if ((symbolp(head(x)) &&
        al_truthy((() => {
          const sh = stringDowncase(String(head(x)));
          return (al_equal(sh, "__xa_vec_lit") || al_bool((!(xaeShieldedBiAliasName(sh) === null))));
        })()))) {
        return xaeMacChkOutLoop(cons(tail(x), rem), args, mid, am, dids, gm);
      } else {
        return xaeMacChkOutLoop(cons(head(x), cons(tail(x), rem)), args, mid, am, dids, gm);
      }
    } else if (vecp(x)) {
      return xaeMacChkOutLoop(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), args, mid, am, dids, gm);
    } else {
      return xaeMacChkOutLoop(rem, args, mid, am, dids, gm);
    }
  }
}

/** Verifies user source code contains no forbidden __xam_ internal macro symbols. */
export function xaeMacChkNoXam(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (al_truthy(xaeMacXamPfxP(String(x)))) {
        return xaeRaise(("Forbidden internal macro symbol in user code: " + String(x)));
      } else {
        return xaeMacChkNoXam(rem);
      }
    } else if (pairp(x)) {
      return xaeMacChkNoXam(cons(head(x), cons(tail(x), rem)));
    } else if (vecp(x)) {
      return xaeMacChkNoXam(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem));
    } else {
      return xaeMacChkNoXam(rem);
    }
  }
}

/** Parses defmacro fixed and &rest/dotted parameters, rejecting reserved, internal, and duplicate names. */
export function xaeMacParseParams(ps: unknown, seen: unknown, fixed: unknown, mname: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(fixed), null);
  } else if (symbolp(ps)) {
    const pn = stringDowncase(String(ps));
    if ((al_equal(pn, "nil") ||
      al_equal(pn, "t") ||
      al_equal(pn, "&rest") ||
      al_truthy(xaeMacXamPfxP(pn)) ||
      al_truthy(xaePvBadBindP(pn, null)))) {
      return xaeRaise(("Invalid defmacro rest parameter in " + mname));
    } else if (seen.has(pn)) {
      return xaeRaise(("Duplicate defmacro parameter " + pn + " in " + mname));
    } else {
      return cons(reverse(fixed), ps);
    }
  } else if (pairp(ps)) {
    const p = head(ps);
    const tl = tail(ps);
    if (((symbolp(p) === null) || (p === null) || al_eq(p, true))) {
      return xaeRaise(("Invalid defmacro parameter in " + mname));
    } else {
      const pn = stringDowncase(String(p));
      if (al_equal(pn, "&rest")) {
        if (((!pairp(tl)) ||
          (!(tail(tl) === null)) ||
          (!symbolp(head(tl))) ||
          (head(tl) === null) ||
          al_eq(head(tl), true))) {
          return xaeRaise(("Malformed &rest parameter in defmacro " + mname));
        } else {
          const rn = stringDowncase(String(head(tl)));
          if ((al_equal(rn, "&rest") || al_truthy(xaeMacXamPfxP(rn)) || al_truthy(xaePvBadBindP(rn, null)))) {
            return xaeRaise(("Invalid &rest parameter name in defmacro " + mname));
          } else if (seen.has(rn)) {
            return xaeRaise(("Duplicate defmacro parameter " + rn + " in " + mname));
          } else {
            return cons(reverse(fixed), head(tl));
          }
        }
      } else if ((al_truthy(xaeMacXamPfxP(pn)) || al_truthy(xaePvBadBindP(pn, null)))) {
        return xaeRaise(("Invalid defmacro parameter " + pn + " in " + mname));
      } else if (seen.has(pn)) {
        return xaeRaise(("Duplicate defmacro parameter " + pn + " in " + mname));
      } else {
        return xaeMacParseParams(tl, mapPut(seen, pn, true), cons(p, fixed), mname);
      }
    }
  } else {
    return xaeRaise(("Malformed parameter list in defmacro " + mname));
  }
}

/** Rewrites auto-gensym foo# symbols inside quasiquoted vectors within a defmacro body. */
export function xaeMacRwGsVec(v: unknown, i: unknown, n: unknown, depth: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return vec(...reverse(acc));
  } else {
    return xaeMacRwGsVec(v, al_wrap((i + 1n)), n, depth, cons(xaeMacRwGs(al_at(v, i), true, depth), acc));
  }
}

/** Rewrites depth-0 quasiquoted foo# symbols into ,(sym (cat "__mg_" (str __xam_mid) "_foo")) hygiene forms. */
export function xaeMacRwGs(form: unknown, inQq: unknown, depth: unknown): unknown {
  if (symbolp(form)) {
    if ((al_truthy(inQq) && (depth === 0n))) {
      const st = String(form);
      const n = al_len(st);
      if (((n >= 2n) && (al_at(st, al_wrap((n - 1n))) === 35n))) {
        return [
          sym("unquote"),
          [
            sym("sym"),
            [sym("cat"), "__mg_", [sym("str"), sym("__xam_mid")], ("_" + al_sub(st, 0n, al_wrap((n - 1n))))]
          ]
        ];
      } else {
        return form;
      }
    } else {
      return form;
    }
  } else if (vecp(form)) {
    if (al_truthy(inQq)) {
      return xaeMacRwGsVec(form, 0n, al_len(form), depth, null);
    } else {
      return form;
    }
  } else if ((!pairp(form))) {
    return form;
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((!al_truthy(inQq))) {
      if ((symbolp(hd) &&
        al_truthy((() => {
          const hn = stringDowncase(String(hd));
          return (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"));
        })()))) {
        return form;
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(String(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return [hd, xaeMacRwGs(head(tl), true, 0n)];
      } else {
        return cons(xaeMacRwGs(hd, null, 0n), xaeMacRwGs(tl, null, 0n));
      }
    } else if ((symbolp(hd) &&
      al_truthy((() => {
        const hn = stringDowncase(String(hd));
        return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
      })()) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if ((depth === 0n)) {
        return [hd, xaeMacRwGs(head(tl), null, 0n)];
      } else {
        return [hd, xaeMacRwGs(head(tl), true, al_wrap((depth - 1n)))];
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return [hd, xaeMacRwGs(head(tl), true, al_wrap((depth + 1n)))];
    } else {
      return cons(xaeMacRwGs(hd, true, depth), xaeMacRwGs(tl, true, depth));
    }
  }
}

/** Parses the numeric expansion id from a __mg_<id>_... symbol while scanning macro definitions and inputs. */
export function xaeMacParseMgId(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if ((c === 95n)) {
      if ((i > 5n)) {
        return acc;
      } else {
        return -1n;
      }
    } else if (((c >= 48n) && (c <= 57n))) {
      return xaeMacParseMgId(s, al_wrap((i + 1n)), n, ((acc * 10n) + al_wrap((c - 48n))));
    } else {
      return -1n;
    }
  }
}

/** Collects all pre-existing __mg_<id>_... symbol names embedded in a defmacro's own definition body. */
export function xaeMacMgIds(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const s = stringDowncase(String(x));
      const n = al_len(s);
      const v = (((n > 6n) && al_equal(al_sub(s, 0n, 5n), "__mg_")) ? xaeMacParseMgId(s, 5n, n, 0n) : -1n);
      return xaeMacMgIds(rem, ((v >= 0n) ? cons(s, acc) : acc));
    } else if (pairp(x)) {
      return xaeMacMgIds(cons(head(x), cons(tail(x), rem)), acc);
    } else if (vecp(x)) {
      return xaeMacMgIds(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), acc);
    } else {
      return xaeMacMgIds(rem, acc);
    }
  }
}

/** Finds the highest __mg_<id>_... expansion id already present in source so fresh gensym ids never collide. */
export function xaeMacMaxMg(stk: unknown, best: unknown): unknown {
  if ((stk === null)) {
    return best;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const s = stringDowncase(String(x));
      const n = al_len(s);
      if (((n > 6n) && al_equal(al_sub(s, 0n, 5n), "__mg_"))) {
        const v = xaeMacParseMgId(s, 5n, n, 0n);
        return xaeMacMaxMg(rem, ((v > best) ? v : best));
      } else {
        return xaeMacMaxMg(rem, best);
      }
    } else if (pairp(x)) {
      return xaeMacMaxMg(cons(head(x), cons(tail(x), rem)), best);
    } else if (vecp(x)) {
      return xaeMacMaxMg(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), best);
    } else {
      return xaeMacMaxMg(rem, best);
    }
  }
}

/** Checks whether any depth-0 unquote hole inside a quasiquoted vector references a macro in mset. */
export function xaeMacUsesCodeQqVec(v: unknown, i: unknown, n: unknown, depth: unknown, mset: unknown, lex: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaeMacUsesCodeQq(al_at(v, i), depth, mset, lex))) {
    return true;
  } else {
    return xaeMacUsesCodeQqVec(v, al_wrap((i + 1n)), n, depth, mset, lex);
  }
}

/** Walks a quasiquote template to detect unshadowed macro references inside evaluated unquote holes. */
export function xaeMacUsesCodeQq(form: unknown, depth: unknown, mset: unknown, lex: unknown): unknown {
  if (vecp(form)) {
    return xaeMacUsesCodeQqVec(form, 0n, al_len(form), depth, mset, lex);
  } else if ((!pairp(form))) {
    return null;
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) &&
      al_truthy((() => {
        const hn = stringDowncase(String(hd));
        return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
      })()) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if ((depth === 0n)) {
        return xaeMacUsesCode([cons(head(tl), lex)], mset);
      } else {
        return xaeMacUsesCodeQq(head(tl), al_wrap((depth - 1n)), mset, lex);
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      return xaeMacUsesCodeQq(head(tl), al_wrap((depth + 1n)), mset, lex);
    } else {
      return al_or(xaeMacUsesCodeQq(hd, depth, mset, lex), () => xaeMacUsesCodeQq(tl, depth, mset, lex));
    }
  }
}

/** Pushes each sub-expression paired with the current lexical map onto the macro-usage search work stack. */
export function xaeMacPushLex(xs: unknown, lex: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaeMacPushLex(tail(xs), lex, cons(cons(head(xs), lex), stk));
  } else {
    return cons(cons(xs, lex), stk);
  }
}

/** Pushes let/let* /par-let initializers with appropriate shadowing maps onto the macro-usage work stack. */
export function xaeMacUsesLetBnds(bnds: unknown, lex: unknown, blex: unknown, isStar: unknown, stk: unknown): unknown {
  if ((!pairp(bnds))) {
    return cons(stk, blex);
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      return xaeMacUsesLetBnds(tail(bnds), lex, xaeMacBindOne(head(b), blex), isStar, cons(cons(head(tail(b)), (al_truthy(isStar) ? blex : lex)), stk));
    } else {
      const nb = (pairp(b) ? xaeMacBindOne(head(b), blex) : xaeMacBindOne(b, blex));
      return xaeMacUsesLetBnds(tail(bnds), lex, nb, isStar, stk);
    }
  }
}

/** Pushes case clause bodies (skipping literal keys) onto the macro-usage work stack. */
export function xaeMacUsesCaseCls(cls: unknown, lex: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xaeMacUsesCaseCls(tail(cls), lex, (pairp(cl) ? xaeMacPushLex(tail(cl), lex, stk) : stk));
  }
}

/** Pushes match/recv-match arm bodies (and :after timeouts) with pattern-bound shadowing onto the work stack. */
export function xaeMacUsesMatchCls(cls: unknown, isrecv: unknown, lex: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeMacUsesMatchCls(tail(cls), isrecv, lex, stk);
    } else {
      const pat = head(cl);
      const crem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(String(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        return xaeMacUsesMatchCls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xaeMacPushLex(crem, lex, stk)));
      } else {
        const nlex = xaeMacClausePatLex(pat, lex);
        return xaeMacUsesMatchCls(tail(cls), isrecv, lex, xaeMacPushLex(crem, nlex, stk));
      }
    }
  }
}

/** Scope-aware check testing whether an AST contains any unshadowed reference to a macro in mset. */
export function xaeMacUsesCode(stk: unknown, mset: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const x = head(it);
    const lex = tail(it);
    if (symbolp(x)) {
      const sn = stringDowncase(String(x));
      if ((mset.has(sn) && (!lex.has(sn)))) {
        return true;
      } else {
        return xaeMacUsesCode(rem, mset);
      }
    } else if ((!pairp(x))) {
      return xaeMacUsesCode(rem, mset);
    } else if ((!symbolp(head(x)))) {
      return xaeMacUsesCode(xaeMacPushLex(x, lex, rem), mset);
    } else {
      const hd = head(x);
      const tl = tail(x);
      const hn = stringDowncase(String(head(x)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaeMacUsesCode(rem, mset);
      } else if ((al_equal(hn, "quasiquote") && pairp(tl) && (tail(tl) === null))) {
        if (al_truthy(xaeMacUsesCodeQq(head(tl), 0n, mset, lex))) {
          return true;
        } else {
          return xaeMacUsesCode(rem, mset);
        }
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(tl))) {
        const pr = xaeMacUsesLetBnds(head(tl), lex, lex, al_equal(hn, "let*"), rem);
        return xaeMacUsesCode(xaeMacPushLex(tail(tl), tail(pr), head(pr)), mset);
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(tl) && pairp(tail(tl)))) {
        const nlex = xaeMacBindPs(head(tl), lex);
        return xaeMacUsesCode(cons(cons(head(tail(tl)), lex), xaeMacPushLex(tail(tail(tl)), nlex, rem)), mset);
      } else if ((al_equal(hn, "lambda") && pairp(tl))) {
        return xaeMacUsesCode(xaeMacPushLex(tail(tl), xaeMacBindPs(head(tl), lex), rem), mset);
      } else if ((al_equal(hn, "case") && pairp(tl))) {
        return xaeMacUsesCode(cons(cons(head(tl), lex), xaeMacUsesCaseCls(tail(tl), lex, rem)), mset);
      } else if ((al_equal(hn, "match") && pairp(tl))) {
        return xaeMacUsesCode(cons(cons(head(tl), lex), xaeMacUsesMatchCls(tail(tl), null, lex, rem)), mset);
      } else if (al_equal(hn, "recv-match")) {
        return xaeMacUsesCode(xaeMacUsesMatchCls(tl, true, lex, rem), mset);
      } else {
        return xaeMacUsesCode(cons(cons(hd, lex), xaeMacPushLex(tl, lex, rem)), mset);
      }
    }
  }
}

/** Fast syntactic pre-check testing whether any symbol in an AST matches a registered macro name. */
export function xaeMacUsesAny(stk: readonly unknown[], mset: XaeStrSet): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (mset.has(stringDowncase(String(x)))) {
        return true;
      } else {
        return xaeMacUsesAny(rem, mset);
      }
    } else if (pairp(x)) {
      return xaeMacUsesAny(cons(head(x), cons(tail(x), rem)), mset);
    } else if (vecp(x)) {
      return xaeMacUsesAny(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), rem), mset);
    } else {
      return xaeMacUsesAny(rem, mset);
    }
  }
}

/** Pre-scans top-level defmacro forms to validate names, purity, uniqueness, and parameters before expansion. */
export function xaeMacCollectSet(forms: readonly unknown[], acc: XaeStrSet): XaeStrSet {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(String(head(f))), "defmacro"))) {
      if (((!al_truthy(xaeProperListP(f))) ||
        (xaeProperListLenLoop(f, 0n) < 4n) ||
        (!symbolp(head(tail(f)))))) {
        return xaeRaise("Malformed defmacro");
      } else {
        const mn = stringDowncase(String(head(tail(f))));
        const body = tail(tail(tail(f)));
        if (al_truthy(xaeMacReservedP(mn))) {
          return xaeRaise(("Cannot define defmacro with reserved name: " + mn));
        } else if (acc.has(mn)) {
          return xaeRaise(("Duplicate defmacro: " + mn));
        } else if ((pairp(tail(body)) && al_truthy(xaeMacCapSpecP(head(body))))) {
          return xaeRaise(("defmacro must be pure; capability annotations are not allowed on " + mn));
        } else {
          const _p = xaeMacParseParams(nth(2n, f), new Map(), null, mn);
          return xaeMacCollectSet(tail(forms), mapPut(acc, mn, true));
        }
      }
    } else {
      return xaeMacCollectSet(tail(forms), acc);
    }
  }
}

/** Binds macro call arguments to fixed parameters and an optional &rest parameter, raising on arity mismatch. */
export function xaeMacBindArgs(fixed: unknown, restSym: unknown, args: unknown, lenv: unknown, mname: unknown): unknown {
  if ((fixed === null)) {
    if ((restSym === null)) {
      if ((args === null)) {
        return lenv;
      } else {
        return xaeRaise(("Macro " + mname + " arity mismatch"));
      }
    } else {
      return cons(cons(restSym, args), lenv);
    }
  } else if ((!pairp(args))) {
    return xaeRaise(("Macro " + mname + " expects more arguments"));
  } else {
    return xaeMacBindArgs(tail(fixed), restSym, tail(args), cons(cons(head(fixed), head(args)), lenv), mname);
  }
}

/** Executes one defmacro invocation in the sandboxed macro env with a fresh __xam_mid and audits its output against gm. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacApply(mrec: unknown, args: unknown, mid: unknown, menv: unknown, gm: unknown): unknown {
  const mname = al_at(mrec, 0n);
  const fixed = al_at(mrec, 1n);
  const restSym = al_at(mrec, 2n);
  const body = al_at(mrec, 3n);
  const lenv0 = [cons(sym("__xam_mid"), mid)];
  const nargs = xaeProperListLenLoop(args, 0n);
  const nfix = xaeProperListLenLoop(fixed, 0n);
  const _arity = ((nargs < 0n) ? true : (((restSym === null) && (!(nargs === nfix))) ? xaeRaise(("Macro " + mname + " expects " + String(nfix) + " arg(s)")) : (((!(restSym === null)) && (nargs < nfix)) ? xaeRaise(("Macro " + mname + " expects at least " + String(nfix) + " arg(s)")) : true)));
  const lenv = xaeMacBindArgs(fixed, restSym, args, lenv0, mname);
  const [res, _ng] = xaeEvalNt(body, lenv, menv);
  const gm2 = xaeMacChkOutLoop([res], args, mid, 0n, al_vec_get_or(mrec, 4n, null), gm);
  return [res, gm2];
}

/** Macro-expands a list of expressions left-to-right, threading the gensym counter and total expansion budget. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpList(xs: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), mid, tot];
  } else {
    const [v, m1, t1] = xaeMacExpExpr(head(xs), mmap, lex, 0n, mid, tot, menv);
    return xaeMacExpList(tail(xs), mmap, lex, m1, t1, menv, cons(v, acc));
  }
}

/** Macro-expands unquote holes inside a quasiquoted vector literal. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpQqVec(v: unknown, i: unknown, n: unknown, depth: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return [vec(...reverse(acc)), mid, tot];
  } else {
    const [ev, m1, t1] = xaeMacExpQq(al_at(v, i), depth, mmap, lex, mid, tot, menv);
    return xaeMacExpQqVec(v, al_wrap((i + 1n)), n, depth, mmap, lex, m1, t1, menv, cons(ev, acc));
  }
}

/** Macro-expands only depth-0 unquote/unquote-splicing holes inside quasiquote templates. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpQq(form: unknown, depth: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown): unknown {
  if (vecp(form)) {
    return xaeMacExpQqVec(form, 0n, al_len(form), depth, mmap, lex, mid, tot, menv, null);
  } else if ((!pairp(form))) {
    return [form, mid, tot];
  } else {
    const hd = head(form);
    const tl = tail(form);
    if ((symbolp(hd) &&
      al_truthy((() => {
        const hn = stringDowncase(String(hd));
        return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
      })()) &&
      pairp(tl) &&
      (tail(tl) === null))) {
      if ((depth === 0n)) {
        const [v, m1, t1] = xaeMacExpExpr(head(tl), mmap, lex, 0n, mid, tot, menv);
        return [[hd, v], m1, t1];
      } else {
        const [v, m1, t1] = xaeMacExpQq(head(tl), al_wrap((depth - 1n)), mmap, lex, mid, tot, menv);
        return [[hd, v], m1, t1];
      }
    } else if ((symbolp(hd) &&
      al_equal(stringDowncase(String(hd)), "quasiquote") &&
      pairp(tl) &&
      (tail(tl) === null))) {
      const [v, m1, t1] = xaeMacExpQq(head(tl), al_wrap((depth + 1n)), mmap, lex, mid, tot, menv);
      return [[hd, v], m1, t1];
    } else {
      const [a, m1, t1] = xaeMacExpQq(hd, depth, mmap, lex, mid, tot, menv);
      const [d, m2, t2] = xaeMacExpQq(tl, depth, mmap, lex, m1, t1, menv);
      return [cons(a, d), m2, t2];
    }
  }
}

/** Macro-expands let/let* /par-let initializers while tracking sequential vs parallel lexical shadowing of macros. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpLetBnds(bnds: unknown, mmap: unknown, lex: unknown, blex: unknown, isStar: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(bnds))) {
    return [reverse(acc), blex, mid, tot];
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      const [v, m1, t1] = xaeMacExpExpr(head(tail(b)), mmap, (al_truthy(isStar) ? blex : lex), 0n, mid, tot, menv);
      return xaeMacExpLetBnds(tail(bnds), mmap, lex, xaeMacBindOne(head(b), blex), isStar, m1, t1, menv, cons([head(b), v], acc));
    } else if ((pairp(b) && (tail(b) === null))) {
      return xaeMacExpLetBnds(tail(bnds), mmap, lex, xaeMacBindOne(head(b), blex), isStar, mid, tot, menv, cons(b, acc));
    } else if (symbolp(b)) {
      return xaeMacExpLetBnds(tail(bnds), mmap, lex, xaeMacBindOne(b, blex), isStar, mid, tot, menv, cons(b, acc));
    } else {
      return xaeMacExpLetBnds(tail(bnds), mmap, lex, blex, isStar, mid, tot, menv, cons(b, acc));
    }
  }
}

/** Macro-expands test and body forms across all clauses of a cond expression. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpCond(cls: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(cls))) {
    return [reverse(acc), mid, tot];
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const [ncl, m1, t1] = xaeMacExpList(cl, mmap, lex, mid, tot, menv, null);
      return xaeMacExpCond(tail(cls), mmap, lex, m1, t1, menv, cons(ncl, acc));
    } else {
      return xaeMacExpCond(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc));
    }
  }
}

/** Macro-expands body expressions of case clauses while leaving datum keys unexpanded. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpCase(cls: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(cls))) {
    return [reverse(acc), mid, tot];
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      const [nb, m1, t1] = xaeMacExpList(tail(cl), mmap, lex, mid, tot, menv, null);
      return xaeMacExpCase(tail(cls), mmap, lex, m1, t1, menv, cons(cons(head(cl), nb), acc));
    } else {
      return xaeMacExpCase(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc));
    }
  }
}

/** Pushes all elements (and dotted tail) of a pattern list onto the pattern-binder extraction stack. */
export function xaeMacPushAny(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaeMacPushAny(tail(xs), cons(head(xs), stk));
  } else {
    return cons(xs, stk);
  }
}

/**
 * Extracts pattern-bound variable names into the lexical map so macro calls shadowed by match vars are skipped; a
 * nested `else` binds like any name (a bare top-level `else` head is handled by `xae-mac-clause-pat-lex`).
 */
export function xaeMacPatLex(stk: unknown, lex: unknown): unknown {
  if ((stk === null)) {
    return lex;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || al_eq(p, true) || numberp(p) || stringp(p))) {
      return xaeMacPatLex(rem, lex);
    } else if (symbolp(p)) {
      const s = stringDowncase(String(p));
      if (al_equal(s, "_")) {
        return xaeMacPatLex(rem, lex);
      } else {
        return xaeMacPatLex(rem, mapPut(lex, s, true));
      }
    } else if (pairp(p)) {
      if ((symbolp(head(p)) && (al_eq(head(p), sym("quote")) || al_eq(head(p), sym("__xa_vec_lit"))))) {
        return xaeMacPatLex(rem, lex);
      } else {
        return xaeMacPatLex(xaeMacPushAny(tail(p), rem), lex);
      }
    } else {
      return xaeMacPatLex(rem, lex);
    }
  }
}

/** Shadowing scope of one clause pattern: a bare top-level `else` catch-all binds nothing, mirroring the compiler. */
export function xaeMacClausePatLex(pat: unknown, lex: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
    return lex;
  } else {
    return xaeMacPatLex([pat], lex);
  }
}

/** Macro-expands match/recv-match guards, bodies, and :after timeouts under per-arm pattern-bound scopes. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpMatch(cls: unknown, isrecv: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(cls))) {
    return [reverse(acc), mid, tot];
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && pairp(tail(cl))))) {
      return xaeMacExpMatch(tail(cls), isrecv, mmap, lex, mid, tot, menv, cons(cl, acc));
    } else {
      const pat = head(cl);
      const crem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(String(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        const [nt, m1, t1] = xaeMacExpExpr(head(tail(pat)), mmap, lex, 0n, mid, tot, menv);
        const [nb, m2, t2] = xaeMacExpList(crem, mmap, lex, m1, t1, menv, null);
        return xaeMacExpMatch(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons([head(pat), nt], nb), acc));
      } else {
        const nlex = xaeMacClausePatLex(pat, lex);
        if ((symbolp(head(crem)) &&
          al_equal(stringDowncase(String(head(crem))), ":when") &&
          pairp(tail(crem)) &&
          pairp(tail(tail(crem))))) {
          const [ng, m1, t1] = xaeMacExpExpr(head(tail(crem)), mmap, nlex, 0n, mid, tot, menv);
          const [nb, m2, t2] = xaeMacExpList(tail(tail(crem)), mmap, nlex, m1, t1, menv, null);
          return xaeMacExpMatch(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons(pat, cons(head(crem), cons(ng, nb))), acc));
        } else {
          const [nb, m1, t1] = xaeMacExpList(crem, mmap, nlex, mid, tot, menv, null);
          return xaeMacExpMatch(tail(cls), isrecv, mmap, lex, m1, t1, menv, cons(cons(pat, nb), acc));
        }
      }
    }
  }
}

/** Macro-expands ->> pipeline steps: expands arguments for symbol-headed steps and head+arguments for compound-headed steps. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpTsteps(sts: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(sts))) {
    return [reverse(acc), mid, tot];
  } else {
    const st = head(sts);
    if ((pairp(st) && symbolp(head(st)))) {
      const [na, m1, t1] = xaeMacExpList(tail(st), mmap, lex, mid, tot, menv, null);
      return xaeMacExpTsteps(tail(sts), mmap, lex, m1, t1, menv, cons(cons(head(st), na), acc));
    } else if ((pairp(st) && pairp(head(st)) && al_truthy(xaeProperListP(st)))) {
      const [ns, m1, t1] = xaeMacExpList(st, mmap, lex, mid, tot, menv, null);
      return xaeMacExpTsteps(tail(sts), mmap, lex, m1, t1, menv, cons(ns, acc));
    } else {
      return xaeMacExpTsteps(tail(sts), mmap, lex, mid, tot, menv, cons(st, acc));
    }
  }
}

/** Core recursive macro expander enforcing lexical shadowing, depth limit (256), and total count limit (200,000). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpExpr(expr: unknown, mmap: unknown, lex: unknown, step: unknown, mid: unknown, tot: unknown, menv: unknown): unknown {
  if ((!pairp(expr))) {
    return [expr, mid, tot];
  } else if (((step === 0n) && (!(al_truthy(xaeMacUsesAny([expr], mmap)))))) {
    return [expr, mid, tot];
  } else if ((!al_truthy(xaeProperListP(expr)))) {
    if ((symbolp(head(expr)) &&
      al_truthy((() => {
        const hn = stringDowncase(String(head(expr)));
        return (al_bool(mmap.has(hn)) && al_bool((!lex.has(hn))));
      })()))) {
      return xaeRaise(("Malformed macro call: improper argument list in " + String(head(expr))));
    } else {
      return [expr, mid, tot];
    }
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xaeMacExpList(expr, mmap, lex, mid, tot, menv, null);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return [expr, mid, tot];
      } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
        const [v, m1, t1] = xaeMacExpQq(head(args), 0n, mmap, lex, mid, tot, menv);
        return [[hd, v], m1, t1];
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(args))) {
        const [nb, blex, m1, t1] = xaeMacExpLetBnds(head(args), mmap, lex, lex, al_equal(hn, "let*"), mid, tot, menv, null);
        const [nbody, m2, t2] = xaeMacExpList(tail(args), mmap, blex, m1, t1, menv, null);
        return [cons(hd, cons(nb, nbody)), m2, t2];
      } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(args) && pairp(tail(args)))) {
        const [np, m1, t1] = xaeMacExpExpr(head(tail(args)), mmap, lex, 0n, mid, tot, menv);
        const [nbody, m2, t2] = xaeMacExpList(tail(tail(args)), mmap, xaeMacBindPs(head(args), lex), m1, t1, menv, null);
        return [cons(hd, cons(head(args), cons(np, nbody))), m2, t2];
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const [nbody, m1, t1] = xaeMacExpList(tail(args), mmap, xaeMacBindPs(head(args), lex), mid, tot, menv, null);
        return [cons(hd, cons(head(args), nbody)), m1, t1];
      } else if (al_equal(hn, "cond")) {
        const [ncls, m1, t1] = xaeMacExpCond(args, mmap, lex, mid, tot, menv, null);
        return [cons(hd, ncls), m1, t1];
      } else if ((al_equal(hn, "case") && pairp(args))) {
        const [nk, m1, t1] = xaeMacExpExpr(head(args), mmap, lex, 0n, mid, tot, menv);
        const [ncls, m2, t2] = xaeMacExpCase(tail(args), mmap, lex, m1, t1, menv, null);
        return [cons(hd, cons(nk, ncls)), m2, t2];
      } else if ((al_equal(hn, "match") && pairp(args))) {
        const [ns, m1, t1] = xaeMacExpExpr(head(args), mmap, lex, 0n, mid, tot, menv);
        const [ncls, m2, t2] = xaeMacExpMatch(tail(args), null, mmap, lex, m1, t1, menv, null);
        return [cons(hd, cons(ns, ncls)), m2, t2];
      } else if (al_equal(hn, "recv-match")) {
        const [ncls, m1, t1] = xaeMacExpMatch(args, true, mmap, lex, mid, tot, menv, null);
        return [cons(hd, ncls), m1, t1];
      } else if ((al_equal(hn, "->>") && pairp(args))) {
        const [nf, m1, t1] = xaeMacExpExpr(head(args), mmap, lex, 0n, mid, tot, menv);
        const [nsts, m2, t2] = xaeMacExpTsteps(tail(args), mmap, lex, m1, t1, menv, null);
        return [cons(hd, cons(nf, nsts)), m2, t2];
      } else if ((mmap.has(hn) && (!lex.has(hn)))) {
        if ((step >= 256n)) {
          return xaeRaise(("Macro expansion depth limit exceeded in " + hn));
        } else if ((head(tot) >= 200000n)) {
          return xaeRaise("Macro expansion count limit exceeded");
        } else {
          const [ex, gm2] = xaeMacApply(mmap.get(hn), args, mid, menv, tail(tot));
          return xaeMacExpExpr(ex, mmap, lex, al_wrap((step + 1n)), (mid + 1n), cons(al_wrap((head(tot) + 1n)), gm2), menv);
        }
      } else {
        const [na, m1, t1] = xaeMacExpList(args, mmap, lex, mid, tot, menv, null);
        return [cons(hd, na), m1, t1];
      }
    }
  }
}

/** Repeatedly expands a top-level macro call until its head is no longer a macro, enforcing depth/count limits. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpTopMac(f: unknown, mmap: unknown, step: unknown, mid: unknown, tot: unknown, menv: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)) && mmap.has(stringDowncase(String(head(f)))))) {
    const hn = stringDowncase(String(head(f)));
    if ((!al_truthy(xaeProperListP(f)))) {
      return xaeRaise(("Malformed macro call in " + hn));
    } else if ((step >= 256n)) {
      return xaeRaise(("Macro expansion depth limit exceeded in " + hn));
    } else if ((head(tot) >= 200000n)) {
      return xaeRaise("Macro expansion count limit exceeded");
    } else {
      const [ex, gm2] = xaeMacApply(mmap.get(hn), tail(f), mid, menv, tail(tot));
      return xaeMacExpTopMac(ex, mmap, al_wrap((step + 1n)), (mid + 1n), cons(al_wrap((head(tot) + 1n)), gm2), menv);
    }
  } else {
    return [f, mid, tot];
  }
}

/** Macro-expands inline refinement predicates on typed (name type pred) parameters. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpParams(ps: unknown, mmap: unknown, lex: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return [reverse(acc), mid, tot];
  } else {
    const p = head(ps);
    if ((pairp(p) && (xaeProperListLenLoop(p, 0n) === 3n))) {
      const [np, m1, t1] = xaeMacExpExpr(nth(2n, p), mmap, lex, 0n, mid, tot, menv);
      return xaeMacExpParams(tail(ps), mmap, lex, m1, t1, menv, cons([head(p), head(tail(p)), np], acc));
    } else {
      return xaeMacExpParams(tail(ps), mmap, lex, mid, tot, menv, cons(p, acc));
    }
  }
}

/** Re-wraps macro-expanded forms emitted inside a module body with __xa_mod_top ownership tags. */
export function xaeMacWrapMtopOnto(own: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaeMacWrapMtopOnto(own, tail(xs), cons([sym("__xa_mod_top"), own, head(xs)], acc));
  }
}

/** Expands top-level forms (splicing progn outputs, rejecting emitted modules, and expanding defs/laws). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacExpTopLoop(todo: unknown, mmap: unknown, mid: unknown, tot: unknown, menv: unknown, acc: unknown): unknown {
  if ((todo === null)) {
    return [reverse(acc), mid, tot];
  } else {
    const f = head(todo);
    const rem = tail(todo);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        return xaeRaise("Macro expansion cannot emit (module ...) declarations");
      } else if (al_equal(hn, "defmacro")) {
        if ((pairp(tail(f)) && symbolp(head(tail(f))) && mmap.has(stringDowncase(String(head(tail(f))))))) {
          return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, acc);
        } else if ((al_truthy(xaeMacUsesAny([f], mmap)) && (xaeProperListLenLoop(f, 0n) >= 4n))) {
          const mlex = xaeMacBindPs(nth(2n, f), new Map());
          const [nb, m1, t1] = xaeMacExpList(tail(tail(tail(f))), mmap, mlex, mid, tot, menv, null);
          return xaeMacExpTopLoop(rem, mmap, m1, t1, menv, cons(cons(head(f), cons(head(tail(f)), cons(nth(2n, f), nb))), acc));
        } else {
          return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, cons(f, acc));
        }
      } else if (mmap.has(hn)) {
        const [ef, m1, t1] = xaeMacExpTopMac(f, mmap, 0n, mid, tot, menv);
        if ((pairp(ef) &&
          symbolp(head(ef)) &&
          al_equal(stringDowncase(String(head(ef))), "progn") &&
          al_truthy(xaeProperListP(ef)))) {
          return xaeMacExpTopLoop(append(tail(ef), rem), mmap, m1, t1, menv, acc);
        } else {
          return xaeMacExpTopLoop(cons(ef, rem), mmap, m1, t1, menv, acc);
        }
      } else if ((al_equal(hn, "progn") && al_truthy(xaeProperListP(f)))) {
        return xaeMacExpTopLoop(append(tail(f), rem), mmap, mid, tot, menv, acc);
      } else if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type") ||
        al_equal(hn, "export"))) {
        return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, cons(f, acc));
      } else if ((!(al_truthy(xaeMacUsesAny([f], mmap))))) {
        return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, cons(f, acc));
      } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) === 3n))) {
        const own = head(tail(f));
        const inn = nth(2n, f);
        const [eout, m1, t1] = xaeMacExpTopLoop([inn], mmap, mid, tot, menv, null);
        return xaeMacExpTopLoop(rem, mmap, m1, t1, menv, xaeMacWrapMtopOnto(own, eout, acc));
      } else if (((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem")) &&
        (xaeProperListLenLoop(f, 0n) === 5n))) {
        const lex = xaeMacBindPs(nth(2n, f), new Map());
        const [e1, m1, t1] = xaeMacExpExpr(nth(3n, f), mmap, lex, 0n, mid, tot, menv);
        const [e2, m2, t2] = xaeMacExpExpr(nth(4n, f), mmap, lex, 0n, m1, t1, menv);
        return xaeMacExpTopLoop(rem, mmap, m2, t2, menv, cons([head(f), head(tail(f)), nth(2n, f), e1, e2], acc));
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        pairp(tail(tail(tail(f)))))) {
        const ps = nth(2n, f);
        const lex = xaeMacBindPs(ps, new Map());
        const after = tail(tail(tail(f)));
        const hasRet = (
          pairp(after) &&
          (
            symbolp(head(after)) &&
            (
              al_equal(stringDowncase(String(head(after))), "->") &&
              (pairp(tail(after)) && pairp(tail(tail(after))))
            )
          )
        );
        const after1 = (al_truthy(hasRet) ? tail(tail(after)) : after);
        const hasCap = (pairp(after1) ? (pairp(tail(after1)) ? xaeMacCapSpecP(head(after1)) : null) : null);
        const body = (al_truthy(hasCap) ? tail(after1) : after1);
        const [nps, m0, t0] = xaeMacExpParams(ps, mmap, lex, mid, tot, menv, null);
        const [nret, m1, t1] = (
  (al_truthy(hasRet) &&
    pairp(head(tail(after))) &&
    (xaeProperListLenLoop(head(tail(after)), 0n) === 2n) &&
    pairp(head(tail(head(tail(after))))))
    ? (() => {
      const [rp, mr, tr] = xaeMacExpExpr(head(tail(head(tail(after)))), mmap, mapPut(lex, "result", true), 0n, m0, t0, menv);
      return [[head(head(tail(after))), rp], mr, tr];
    })()
    : [(al_truthy(hasRet) ? head(tail(after)) : null), m0, t0]
);
        const [nb, m2, t2] = xaeMacExpList(body, mmap, lex, m1, t1, menv, null);
        const wcap = (al_truthy(hasCap) ? cons(head(after1), nb) : nb);
        const wret = (al_truthy(hasRet) ? cons(head(after), cons(nret, wcap)) : wcap);
        const nf = cons(head(f), cons(head(tail(f)), cons(nps, wret)));
        return xaeMacExpTopLoop(rem, mmap, m2, t2, menv, cons(nf, acc));
      } else {
        const [ef, m1, t1] = xaeMacExpExpr(f, mmap, new Map(), 0n, mid, tot, menv);
        return xaeMacExpTopLoop(rem, mmap, m1, t1, menv, cons(ef, acc));
      }
    } else {
      return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, cons(f, acc));
    }
  }
}

/** Checks whether a def/defun carries a capability annotation so impure helpers are excluded from the macro env. */
export function xaeMacDefHasCapP(f: unknown): unknown {
  const after = tail(tail(tail(f)));
  const hasRet = (
    pairp(after) &&
    (
      symbolp(head(after)) &&
      (
        al_equal(stringDowncase(String(head(after))), "->") &&
        (pairp(tail(after)) && pairp(tail(tail(after))))
      )
    )
  );
  const after1 = (al_truthy(hasRet) ? tail(tail(after)) : after);
  return (pairp(after1) ? (pairp(tail(after1)) ? xaeMacCapSpecP(head(after1)) : null) : null);
}

/** Single pass marking helper functions as blocked if they reference any currently blocked macro or helper. */
export function xaeMacBlockedPass(forms: unknown, blocked: unknown, changed: unknown): unknown {
  if ((forms === null)) {
    return cons(blocked, changed);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)) && (!(xaeDefHdrName(head(tail(f))) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(tail(f))) &&
        pairp(tail(tail(tail(f)))))) {
        const nm = stringDowncase(String(xaeDefHdrName(head(tail(f)))));
        const hlex = xaeMacBindPs(nth(2n, f), new Map());
        if (((!blocked.has(nm)) &&
          al_truthy(xaeMacUsesCode(xaeMacPushLex(tail(tail(tail(f))), hlex, null), blocked)))) {
          return xaeMacBlockedPass(tail(forms), mapPut(blocked, nm, true), true);
        } else {
          return xaeMacBlockedPass(tail(forms), blocked, changed);
        }
      } else {
        return xaeMacBlockedPass(tail(forms), blocked, changed);
      }
    } else {
      return xaeMacBlockedPass(tail(forms), blocked, changed);
    }
  }
}

/** Computes the transitive closure of definitions depending on active macros so wave expansion orders dependencies. */
export function xaeMacBlockedClosure(forms: unknown, blocked: unknown): unknown {
  const r = xaeMacBlockedPass(forms, blocked, null);
  if (al_truthy(tail(r))) {
    return xaeMacBlockedClosure(forms, head(r));
  } else {
    return head(r);
  }
}

/** Evaluates a pure helper or type form into the sandboxed macro env, skipping forms that depend on unexpanded macro types. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacTryEval(f: unknown, menv: unknown): unknown {
  const res = (() => {
    try {
      const [_v, ng] = xaeEval(f, menv);
      return cons(xaeOkSentinel, ng);
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return tail(res);
  } else {
    return menv;
  }
}

/** Registers unblocked defmacros and evaluates unblocked pure helpers/types into the sandboxed macro environment. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacPrepWave(forms: unknown, blocked: unknown, menv: unknown, mmap: unknown): unknown {
  if ((forms === null)) {
    return [menv, mmap];
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "defmacro")) {
        const mname = stringDowncase(String(head(tail(f))));
        const rawBody = tail(tail(tail(f)));
        const body0 = ((tail(rawBody) === null) ? head(rawBody) : cons(sym("progn"), rawBody));
        const mlex = xaeMacBindPs(nth(2n, f), new Map());
        if (al_truthy(xaeMacUsesCode([cons(body0, mlex)], blocked))) {
          return xaeMacPrepWave(tail(forms), blocked, menv, mmap);
        } else {
          const _nx = xaeMacChkNoXam([f]);
          const ps = xaeMacParseParams(nth(2n, f), new Map(), null, mname);
          const body1 = xaeMacRwGs(body0, null, 0n);
          return xaeMacPrepWave(tail(forms), blocked, menv, mapPut(mmap, mname, [mname, head(ps), tail(ps), body1, xaeMacMgIds([body0], null)]));
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun-local"))) {
        const fnm = (pairp(tail(f)) ? xaeDefHdrName(head(tail(f))) : null);
        const nm = ((!(fnm === null)) ? stringDowncase(String(fnm)) : "");
        if ((al_truthy(xaeMacXamPfxP(nm)) ||
          al_truthy(xaeMacDefHasCapP(f)) ||
          (pairp(tail(tail(f))) &&
            pairp(tail(tail(tail(f)))) &&
            al_truthy(xaeMacUsesCode(xaeMacPushLex(tail(tail(tail(f))), xaeMacBindPs(nth(2n, f), new Map()), null), blocked))))) {
          return xaeMacPrepWave(tail(forms), blocked, menv, mmap);
        } else {
          return xaeMacPrepWave(tail(forms), blocked, xaeMacTryEval(f, menv), mmap);
        }
      } else if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        if (al_truthy(xaeMacUsesCode([cons(f, new Map())], blocked))) {
          return xaeMacPrepWave(tail(forms), blocked, menv, mmap);
        } else {
          return xaeMacPrepWave(tail(forms), blocked, xaeMacTryEval(f, menv), mmap);
        }
      } else {
        return xaeMacPrepWave(tail(forms), blocked, menv, mmap);
      }
    } else {
      return xaeMacPrepWave(tail(forms), blocked, menv, mmap);
    }
  }
}

/** Rejects programs that define the same symbol as both a function and a defmacro. */
export function xaeMacChkFnClash(forms: unknown, mset: unknown): unknown {
  if ((!pairp(forms))) {
    return true;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)) && (!(xaeDefHdrName(head(tail(f))) === null)))) {
      const hn = stringDowncase(String(head(f)));
      const nm = stringDowncase(String(xaeDefHdrName(head(tail(f)))));
      if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        mset.has(nm))) {
        return xaeRaise(("Name defined as both a function and a macro: " + nm));
      } else {
        return xaeMacChkFnClash(tail(forms), mset);
      }
    } else {
      return xaeMacChkFnClash(tail(forms), mset);
    }
  }
}

/** Iterates multi-wave macro expansion (up to 16 meta-passes) until no defmacro forms remain or a cycle is detected. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeMacRunWaves(forms: unknown, startId: unknown, passNum: unknown): unknown {
  if ((!al_truthy(xaeHasDefmacroP(forms)))) {
    return forms;
  } else if ((passNum >= 16n)) {
    return xaeRaise("Macro expansion meta-pass limit exceeded (max 16)");
  } else {
    const allMset = xaeMacCollectSet(forms, new Map());
    const _clash = xaeMacChkFnClash(forms, allMset);
    const blocked = xaeMacBlockedClosure(forms, allMset);
    const menv0 = xaeMakePureEnv();
    const menv1 = xaeGenvWithStructs(menv0, xaePrescanTypeDeclsSoft(forms, xaeGenvStructs(menv0)));
    const [menv, mmap] = xaeMacPrepWave(forms, blocked, menv1, new Map());
    if ((al_len(mmap) === 0n)) {
      return xaeRaise("Macro dependency cycle: no defmacro can expand without another active defmacro");
    } else {
      const [nforms, nid, _tot] = xaeMacExpTopLoop(forms, mmap, startId, cons(0n, xaeMacMgCollect([forms], new Map())), menv, null);
      return xaeMacRunWaves(nforms, nid, al_wrap((passNum + 1n)));
    }
  }
}

/** Pre-macro privacy audit checking that no form (including defmacro bodies) references another module's private symbols. */
export function xaeModChkAllPrivsPre(forms: unknown, privmap: unknown): unknown {
  if (((al_len(privmap) === 0n) || (forms === null))) {
    return true;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "__xa_mod_top") &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        (tail(tail(tail(f))) === null))) {
        xaeModChkPrivStk([nth(2n, f)], privmap, head(tail(f)));
        return xaeModChkAllPrivsPre(tail(forms), privmap);
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")) &&
        pairp(tail(f)) &&
        (!(xaeDefHdrName(head(tail(f))) === null)))) {
        xaeModChkPrivStk(tail(tail(f)), privmap, xaeModPrivOfFn(String(xaeDefHdrName(head(tail(f))))));
        return xaeModChkAllPrivsPre(tail(forms), privmap);
      } else if ((al_equal(hn, "type") && pairp(tail(f)) && (!(xaeDefHdrName(head(tail(f))) === null)))) {
        xaeModChkPrivStk(tail(tail(f)), privmap, xaeModPrivOfFn(String(xaeDefHdrName(head(tail(f))))));
        return xaeModChkAllPrivsPre(tail(forms), privmap);
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
        return xaeModChkAllPrivsPre(tail(forms), privmap);
      } else {
        xaeModChkPrivStk([f], privmap, null);
        return xaeModChkAllPrivsPre(tail(forms), privmap);
      }
    } else {
      xaeModChkPrivStk([f], privmap, null);
      return xaeModChkAllPrivsPre(tail(forms), privmap);
    }
  }
}

/**
 * Normalize f64 literals in code position -> (quote <f64>) before macro expansion
 * (matching the compiler's xa-norm-vec-lits AST view while keeping vecp as vecp).
 * Iteratively scans an AST to check whether any f64 literal is present before running normalization.
 */
export function xaeNflHasF64(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xaeNflHasF64(cons(head(x), cons(tail(x), tail(stk))));
    } else if (vecp(x)) {
      return xaeNflHasF64(xaePushVecWork(x, al_wrap((al_len(x) - 1n)), tail(stk)));
    } else if (f64p(x)) {
      return true;
    } else {
      return xaeNflHasF64(tail(stk));
    }
  }
}

/** Pushes vector elements in index order paired with their normalization mode onto the iterative f64-literal stack. */
export function xaeNflPushVecElems(v: unknown, i: unknown, mode: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaeNflPushVecElems(v, al_wrap((i - 1n)), mode, cons(cons(mode, al_at(v, i)), acc));
  }
}

/** Collects pair-chain elements in reverse order for iterative f64-literal AST traversal. */
export function xaeNflRevKids(x: unknown, acc: unknown): unknown {
  if (pairp(x)) {
    return xaeNflRevKids(tail(x), cons(head(x), acc));
  } else {
    return acc;
  }
}

/** Pushes reversed list children onto the f64-literal normalization stack with distinct modes for positions 0, 1, and >=2. */
export function xaeNflPk3(rev: unknown, i: unknown, ma: unknown, mb: unknown, mc: unknown, stk: unknown): unknown {
  if ((rev === null)) {
    return stk;
  } else {
    return xaeNflPk3(tail(rev), al_wrap((i - 1n)), ma, mb, mc, cons(cons(((i === 0n) ? ma : ((i === 1n) ? mb : mc)), head(rev)), stk));
  }
}

/** Counts cons cells along the spine of a possibly improper list for iterative f64-literal reconstruction. */
export function xaeNflListLen(x: unknown, n: unknown): unknown {
  if (pairp(x)) {
    return xaeNflListLen(tail(x), al_wrap((n + 1n)));
  } else {
    return n;
  }
}

/** Returns the terminating tail (nil or dotted cdr) of a pair chain for f64-literal reconstruction. */
export function xaeNflListTail(x: unknown): unknown {
  if (pairp(x)) {
    return xaeNflListTail(tail(x));
  } else {
    return x;
  }
}

/** Pops n reconstructed child values from a value stack onto a target tail (list or dotted atom). */
export function xaeNflPopN(n: bigint, vals: readonly unknown[], acc: unknown): [unknown, unknown] {
  if ((n === 0n)) {
    return cons(acc, vals);
  } else {
    return xaeNflPopN(al_wrap((n - 1n)), tail(vals), cons(head(vals), acc));
  }
}

/** Wraps an f64 literal as (quote x) in code position, leaves it bare in quoted data, and rejects it as a case key. */
export function xaeNflF64Atom(kind: unknown, x: unknown): unknown {
  if ((kind === 4n)) {
    return x;
  } else if ((kind === 6n)) {
    return xaeRaise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
  } else {
    return [sym("quote"), x];
  }
}

/** Keeps case-key rejection mode inside vectors while treating all other vector contents as quoted data. */
export function xaeNflVecMode(kind: unknown): unknown {
  if ((kind === 6n)) {
    return kind;
  } else {
    return 4n;
  }
}

/** Selects child traversal modes (code, quoted data, case clause, case key) based on parent mode and head symbol. */
export function xaeNflModes(kind: unknown, hn: unknown): unknown {
  if ((kind === 4n)) {
    return [4n, 4n, 4n];
  } else if ((kind === 6n)) {
    return [6n, 6n, 6n];
  } else if ((kind === 5n)) {
    return [6n, 1n, 1n];
  } else if (al_equal(hn, "quote")) {
    return [1n, 4n, 4n];
  } else if (al_equal(hn, "case")) {
    return [1n, 1n, 5n];
  } else if (al_equal(hn, "__xa_vec_lit")) {
    return [4n, 4n, 4n];
  } else {
    return [1n, 1n, 1n];
  }
}

/** Expands a pair node into child work items and a reconstruction frame on the iterative f64-literal normalizer stack. */
export function xaeNflVisitPair(kind: unknown, x: unknown, stk: unknown, vals: unknown): unknown {
  const n = xaeNflListLen(x, 0n);
  const tl = xaeNflListTail(x);
  const hn = (symbolp(head(x)) ? stringDowncase(String(head(x))) : "");
  const md = xaeNflModes(kind, hn);
  const stk1 = (
    ((!(tl === null)) && ((kind === 4n) || ((kind === 6n) && f64p(tl))))
      ? cons(cons(nth(2n, md), tl), cons(cons(7n, n), stk))
      : cons(cons(2n, cons(n, tl)), stk)
  );
  return xaeNflLoop(xaeNflPk3(xaeNflRevKids(x, null), al_wrap((n - 1n)), head(md), nth(1n, md), nth(2n, md), stk1), vals);
}

/** Dispatches a single node (pair, vector, f64, or other atom) during iterative f64-literal normalization. */
export function xaeNflVisit(kind: unknown, x: unknown, stk: unknown, vals: unknown): unknown {
  if (pairp(x)) {
    return xaeNflVisitPair(kind, x, stk, vals);
  } else if (vecp(x)) {
    const n = al_len(x);
    return xaeNflLoop(xaeNflPushVecElems(x, al_wrap((n - 1n)), xaeNflVecMode(kind), cons(cons(3n, n), stk)), vals);
  } else if (f64p(x)) {
    return xaeNflLoop(stk, cons(xaeNflF64Atom(kind, x), vals));
  } else {
    return xaeNflLoop(stk, cons(x, vals));
  }
}

/** Iterative stack machine normalizing code-position f64 literals to (quote <f64>) and rejecting float case keys. */
export function xaeNflLoop(stk: unknown, vals: unknown): unknown {
  if ((stk === null)) {
    return head(vals);
  } else {
    const fr = head(stk);
    const kind = head(fr);
    const x = tail(fr);
    if ((kind === 2n)) {
      const pr = xaeNflPopN(head(x), vals, tail(x));
      return xaeNflLoop(tail(stk), cons(head(pr), tail(pr)));
    } else if ((kind === 3n)) {
      const pr = xaeNflPopN(x, vals, null);
      return xaeNflLoop(tail(stk), cons(vec(...head(pr)), tail(pr)));
    } else if ((kind === 7n)) {
      const pr = xaeNflPopN(x, tail(vals), head(vals));
      return xaeNflLoop(tail(stk), cons(head(pr), tail(pr)));
    } else {
      return xaeNflVisit(kind, x, tail(stk), vals);
    }
  }
}

/** Fast-path entry normalizing code-position f64 literals only when the program actually contains an f64 value. */
export function xaeNormF64Lits(forms: unknown): unknown {
  if (al_truthy(xaeNflHasF64([forms]))) {
    return xaeNflLoop([cons(1n, forms)], null);
  } else {
    return forms;
  }
}

/** macro-time helper copies only serve the macro expansion: drop them from the expanded program */
export function xaeMhCopyFormP(f: unknown): unknown {
  const fnm = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaeDefHdrName(head(tail(f))) : null);
  return (
    (!(fnm === null))
      ? (
        al_truthy((() => {
          const hn = stringDowncase(String(head(f)));
          return (
            al_equal(hn, "def") ||
            (al_equal(hn, "defun") || (al_equal(hn, "def-") || al_equal(hn, "defun-local")))
          );
        })())
          ? al_bool((stringFind(stringDowncase(String(fnm)), "/__xa_mh_", 0n) >= 0n))
          : null
      )
      : null
  );
}

/** Strips temporary /__xa_mh_* macro-time helper copies out of the form list after macro expansion completes. */
export function xaeMhStripLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else if (al_truthy(xaeMhCopyFormP(head(forms)))) {
    return xaeMhStripLoop(tail(forms), acc);
  } else {
    return xaeMhStripLoop(tail(forms), cons(head(forms), acc));
  }
}

/** Full program pipeline: normalize f64 lits, prevalidate, expand modules & macros, enforce privacy, prescan types, and eval. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeEvalProgram(forms0: unknown, genv: unknown): unknown {
  const forms = xaeNormF64Lits(forms0);
  const _nxam = (al_truthy(xaeHasDefmacroP(forms)) ? xaeMacChkNoXam(forms) : true);
  const hasmac = xaeHasDefmacroP(forms);
  const _pv0 = (al_truthy(hasmac) ? xaePviForms(forms) : xaePrevalidate(forms));
  const hasm = xaeModHasFormsP(forms);
  const mpr = (al_truthy(hasm) ? xaeExpandModulesWithPrivs(forms) : cons(forms, new Map()));
  const expanded0 = head(mpr);
  const privmap = tail(mpr);
  const _pchk0 = (al_truthy(hasm) ? xaeModChkAllPrivsPre(expanded0, privmap) : true);
  const expanded1 = (
    al_truthy(xaeHasDefmacroP(expanded0))
      ? xaeMacRunWaves(expanded0, (xaeMacMaxMg([expanded0], 0n) + 1n), 0n)
      : expanded0
  );
  const expanded = (
    al_truthy(hasm)
      ? xaeModEnforcePrivsLoop(xaeMhStripLoop(expanded1, null), privmap, null)
      : expanded1
  );
  const _pv1 = (al_truthy(hasmac) ? xaePrevalidate(expanded) : true);
  const smap1 = xaePrescanTypeDeclsLoop(expanded, xaeGenvStructs(genv));
  const _tchk = xaeValidateTopTypes(expanded, smap1);
  const g1 = xaeGenvWithStructs(genv, smap1);
  return xaeEvalFormsLoop(expanded, g1, null);
}

/** Builtin handler for xa-jit-call evaluating forms in a fresh isolated env and invoking only a newly defined user closure. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBXaJitCall(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "xa-jit-call");
  const forms = head(args);
  const fnName = xaeExpectStr(head(tail(args)), "xa-jit-call");
  const callArgs = nth(2n, args);
  xaeCheckProperList(forms, "xa-jit-call");
  xaeCheckProperList(callArgs, "xa-jit-call");
  const jitEnv0 = xaeGenvWithNestTry(xaeGenvWithTryDepth(xaeMakeEnv(), xaeGenvTryDepth(genv)), xaeGenvNestTry(genv));
  const fnSym = stringToSymbol(fnName);
  const bm0 = xaeGenvBindings(jitEnv0);
  const preVal = al_map_get_or(bm0, fnSym, xaeOkSentinel);
  const [_res, jitEnv1] = xaeEvalProgram(forms, jitEnv0);
  const bm1 = xaeGenvBindings(jitEnv1);
  if ((!bm1.has(fnSym))) {
    return xaeRaise(("Unknown user function in xa-jit-call: " + fnName));
  } else {
    const fn = bm1.get(fnSym);
    if ((al_eq(fn, preVal) ||
      (!al_truthy(functionp(fn))) ||
      (!(al_eq(al_at(fn(), 0n), sym("xae-clo")))))) {
      return xaeRaise(("Unknown user function in xa-jit-call: " + fnName));
    } else {
      const [cres, _jitEnv2] = xaeApplyTail(fn, callArgs, jitEnv1);
      return xaeSingle(cres);
    }
  }
}

xaeDefBCap(xaeBSysArgv, "sys-argv", Bangio, sysArgv);

xaeDefBCap(xaeBSysStat, "sys-stat", BangfsRo, sysStat, str);

xaeDefBCap(xaeBSysLstat, "sys-lstat", BangfsRo, sysLstat, str);

xaeDefBCap(xaeBSysReadlink, "sys-readlink", BangfsRo, sysReadlink, str);

xaeDefBCap(xaeBSysGetcwd, "sys-getcwd", BangfsRo, sysGetcwd);

xaeDefBCap(xaeBSysMkdir, "sys-mkdir", Bangfs, sysMkdir, str);

xaeDefBCap(xaeBSysRename, "sys-rename", Bangfs, sysRename, str, str);

xaeDefBCap(xaeBSysUnlink, "sys-unlink", Bangfs, sysUnlink, str);

xaeDefBCap(xaeBSysTimeNs, "sys-time-ns", Bangio, sysTimeNs);

xaeDefBCap(xaeBSysReaddir, "sys-readdir", BangfsRo, sysReaddir, str);

/** Builtin handler for sys-exec validating a non-empty string argv list and string stdin before executing. */
/** @caps !exec */
export function xaeBSysExec(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "sys-exec");
  const argv = head(args);
  const stdinS = xaeExpectStr(head(tail(args)), "sys-exec");
  if ((!pairp(argv))) {
    return xaeRaise("sys-exec expects non-empty argv list");
  } else {
    xaeCheckStrList(argv, "sys-exec");
    return sysExec(argv, stdinS);
  }
}

/**
 * Builtin handler for proc-spawn delegating argv validation to the host runtime so every error message (Expected pair,
 * Expected string, NUL byte, >256 args) is byte-identical to the compiled backends.
 */
/** @caps !exec */
export function xaeBProcSpawn(args: unknown, genv: unknown): unknown {
  return procSpawn(xaeArity1(args, "proc-spawn"));
}

/**
 * Builtin handler for proc-write delegating to the host runtime, which validates the handle before the data argument
 * exactly like the compiled backends (binary-safe string write, or nil to close the child's stdin).
 */
/** @caps !exec */
export function xaeBProcWrite(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "proc-write");
  return procWrite(head(args), head(tail(args)));
}

/** Builtin handler for proc-read-line reading one dynamic newline-delimited line from child stdout. */
/** @caps !exec */
export function xaeBProcReadLine(args: unknown, genv: unknown): unknown {
  const h = xaeArity1(args, "proc-read-line");
  return procReadLine(h);
}

/** Builtin handler for proc-wait closing stdin, draining stdout to EOF, reaping the child, and returning normalized exit status. */
/** @caps !exec */
export function xaeBProcWait(args: unknown, genv: unknown): unknown {
  const h = xaeArity1(args, "proc-wait");
  return procWait(h);
}

/** Sequentially evaluates pmap over a proper list under the non-tail task barrier, preserving compiled error parity. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePmapLoop(fn: unknown, xs: unknown, genv: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), genv];
  } else if (pairp(xs)) {
    const [v, ng] = xaeApplyTaskNt(fn, [head(xs)], genv);
    return xaePmapLoop(fn, tail(xs), ng, cons(v, acc));
  } else {
    return xaeRaise("pmap expects proper list");
  }
}

/** Builtin handler for pmap validating a callable function (excluding futures) and mapping over a proper list. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBPmap(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "pmap");
  const fn = head(args);
  const xs = head(tail(args));
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return xaeRaise("Not callable");
  } else {
    return xaePmapLoop(fn, xs, genv, null);
  }
}

/** Builtin handler for force evaluating a future thunk under the task barrier and memoizing the result by future id. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBForce(args: unknown, genv: unknown): unknown {
  const f = xaeArity1(args, "force");
  if (al_truthy(xaeFuturep(f))) {
    const desc = f();
    const thunk = al_at(desc, 1n);
    const fid = al_vec_get_or(desc, 2n, -1n);
    const fc = xaeGenvFcache(genv);
    const cmap = tail(fc);
    if (((fid >= 0n) && cmap.has(fid))) {
      return [cmap.get(fid), genv];
    } else {
      const [v, ng] = xaeApplyTask(thunk, null, genv);
      const sv = xaeSingle(v);
      const fc2 = xaeGenvFcache(ng);
      const ng2 = ((fid >= 0n) ? xaeGenvWithFcache(ng, cons(head(fc2), mapPut(tail(fc2), fid, sv))) : ng);
      return [sv, ng2];
    }
  } else {
    return xaeRaise(("force expects future, got " + xaeFormatSexp(f)));
  }
}

xaeDefB(xaeBFuturep, "futurep", xaeFuturep, any);

/** Maps a callable across vector elements under the task barrier, returning a new immutable vector. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePmapVecLoop(fn: unknown, v: unknown, i: unknown, n: unknown, genv: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return [vec(...reverse(acc)), genv];
  } else {
    const [val, ng] = xaeApplyTask(fn, [al_at(v, i)], genv);
    return xaePmapVecLoop(fn, v, al_wrap((i + 1n)), n, ng, cons(xaeSingle(val), acc));
  }
}

/** Builtin handler for pmap-vec validating callable and vector arguments before running task-isolated mapping. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBPmapVec(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "pmap-vec");
  const fn = head(args);
  const v = xaeExpectVec(head(tail(args)), "pmap-vec");
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return xaeRaise("Not callable");
  } else {
    return xaePmapVecLoop(fn, v, 0n, al_len(v), genv, null);
  }
}

/** Evaluates one pfold element by applying fn then combine under the task barrier. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePfoldStep(fn: unknown, combine: unknown, el: unknown, acc: unknown, genv: unknown): unknown {
  const [mapped, ng1] = xaeApplyTask(fn, [el], genv);
  const [nacc, ng2] = xaeApplyTask(combine, [acc, xaeSingle(mapped)], ng1);
  return [xaeSingle(nacc), ng2];
}

/** Folds a proper list left-to-right with xae-pfold-step under the task barrier. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePfoldListLoop(fn: unknown, combine: unknown, xs: unknown, acc: unknown, genv: unknown): unknown {
  if ((xs === null)) {
    return [acc, genv];
  } else if (pairp(xs)) {
    const [nacc, ng] = xaePfoldStep(fn, combine, head(xs), acc, genv);
    return xaePfoldListLoop(fn, combine, tail(xs), nacc, ng);
  } else {
    return xaeRaise("pfold expects proper list");
  }
}

/** Reads element i from a generic or packed typed vector (vec, i64, f64, f32, i32, u8) for pfold. */
export function xaePfoldElem(coll: unknown, kind: unknown, i: unknown): unknown {
  switch (kind) {
    case sym("vec"):
    {
      return al_at(coll, i);
    }
    case sym("i64"):
    {
      return al_vec_ref(coll, i);
    }
    case sym("f64"):
    {
      return al_vec_ref(coll, i);
    }
    case sym("f32"):
    {
      return al_vec_ref(coll, i);
    }
    case sym("i32"):
    {
      return al_vec_ref(coll, i);
    }
    default:
    {
      return al_vec_ref(coll, i);
    }
  }
}

/** Folds a contiguous chunk [i, n) of an indexed collection using xae-pfold-step. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePfoldIdxLoop(fn: unknown, combine: unknown, coll: unknown, kind: unknown, i: unknown, n: unknown, acc: unknown, genv: unknown): unknown {
  if ((i >= n)) {
    return [acc, genv];
  } else {
    const [nacc, ng] = xaePfoldStep(fn, combine, xaePfoldElem(coll, kind, i), acc, genv);
    return xaePfoldIdxLoop(fn, combine, coll, kind, al_wrap((i + 1n)), n, nacc, ng);
  }
}

/** Computes the chunk count floor(n/32) clamped to [1, 4096], matching the compiled runtime's pfold reduction tree. */
export function xaePfoldK(n: unknown): unknown {
  const k = al_div(n, 32n);
  if ((k < 1n)) {
    return 1n;
  } else if ((k > 4096n)) {
    return 4096n;
  } else {
    return k;
  }
}

/** Reduces chunks independently from init and merges chunk totals with combine to mirror compiled pfold associativity. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePfoldChunks(fn: unknown, combine: unknown, init: unknown, coll: unknown, kind: unknown, n: unknown, k: unknown, j: unknown, lo: unknown, total: unknown, genv: unknown): unknown {
  if ((j >= k)) {
    return [total, genv];
  } else {
    const hi = al_div(((j + 1n) * n), k);
    const [r, g1] = xaePfoldIdxLoop(fn, combine, coll, kind, lo, hi, init, genv);
    if ((j === 0n)) {
      return xaePfoldChunks(fn, combine, init, coll, kind, n, k, (j + 1n), hi, r, g1);
    } else {
      const [nt, g2] = xaeApplyTask(combine, [total, xaeSingle(r)], g1);
      return xaePfoldChunks(fn, combine, init, coll, kind, n, k, (j + 1n), hi, xaeSingle(nt), g2);
    }
  }
}

/** Dispatches chunked pfold reduction over an indexed collection, returning init directly when empty. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaePfoldRun(fn: unknown, combine: unknown, init: unknown, coll: unknown, kind: unknown, n: unknown, genv: unknown): unknown {
  if ((n <= 0n)) {
    return [init, genv];
  } else {
    return xaePfoldChunks(fn, combine, init, coll, kind, n, xaePfoldK(n), 0n, 0n, null, genv);
  }
}

/** Builtin handler for pfold validating callables and dispatching across vec, packed vectors, and proper lists. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBPfold(args: unknown, genv: unknown): unknown {
  xaeArity4(args, "pfold");
  const fn = head(args);
  const combine = head(tail(args));
  const init = nth(2n, args);
  const coll = nth(3n, args);
  if (((!al_truthy(functionp(fn))) || al_truthy(xaeFuturep(fn)))) {
    return xaeRaise("Not callable");
  } else if (((!al_truthy(functionp(combine))) || al_truthy(xaeFuturep(combine)))) {
    return xaeRaise("Not callable");
  } else if (vecp(coll)) {
    return xaePfoldRun(fn, combine, init, coll, sym("vec"), al_len(coll), genv);
  } else if (Array.isArray(coll)) {
    return xaePfoldRun(fn, combine, init, coll, sym("i64"), al_len(coll), genv);
  } else if ((coll instanceof Float32Array)) {
    return xaePfoldRun(fn, combine, init, coll, sym("f32"), al_len(coll), genv);
  } else if ((coll instanceof Int32Array)) {
    return xaePfoldRun(fn, combine, init, coll, sym("i32"), al_len(coll), genv);
  } else if ((coll instanceof Uint8Array)) {
    return xaePfoldRun(fn, combine, init, coll, sym("u8"), al_len(coll), genv);
  } else if ((coll instanceof Float64Array)) {
    return xaePfoldRun(fn, combine, init, coll, sym("f64"), al_len(coll), genv);
  } else if (((coll === null) || pairp(coll))) {
    xaeCheckProperList(coll, "pfold");
    return xaePfoldRun(fn, combine, init, vec(...coll), sym("vec"), al_len(coll), genv);
  } else {
    return xaeRaise(("pfold expects vec, packed vec, or proper list, got " + xaeFormatSexp(coll)));
  }
}

/** Scan only after native-style fixnum checks (scanner positions are clamped, not bounds-checked). */
export function xaeBByteScan(args: unknown, name: unknown, op: unknown): unknown {
  xaeArity2(args, name);
  const s = xaeExpectStr(head(args), name);
  const i = head(tail(args));
  if ((numberp(i) && al_truthy(xaeFix61p(i)))) {
    return op(s, i);
  } else {
    return xaeRaise("Index out of bounds");
  }
}

/** Dispatch the ASCII-whitespace scanner with native offset errors. */
export function xaeBBytesSkipWs(args: unknown, genv: unknown): unknown {
  return xaeBByteScan(args, "bytes-skip-ws", bytesSkipWs);
}

/** Dispatch the atom-delimiter scanner with native offset errors. */
export function xaeBBytesScanAtom(args: unknown, genv: unknown): unknown {
  return xaeBByteScan(args, "bytes-scan-atom", bytesScanAtom);
}

/** Check both fixnum arguments before searching; a valid fixnum needle is masked to a byte. */
export function xaeBBytesFindByte(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "bytes-find-byte");
  const s = xaeExpectStr(head(args), "bytes-find-byte");
  const i = head(tail(args));
  const b = nth(2n, args);
  if ((numberp(i) && al_truthy(xaeFix61p(i)) && numberp(b) && al_truthy(xaeFix61p(b)))) {
    return bytesFindByte(s, i, b);
  } else {
    return xaeRaise("Index out of bounds");
  }
}

xaeDefBBytesAt(xaeBBytesI64At, "bytes-i64-at", 8n, bytesI64At);

/** Builtin handler for slice validating string/slice bounds (0 <= start <= end <= len) before creating a sub-slice. */
export function xaeBSlice(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "slice");
  const src = head(args);
  const n = (stringp(src) ? al_len(src) : (al_truthy(slicep(src)) ? al_len(src) : xaeRaise("Expected string")));
  const st = xaeExpectInt(head(tail(args)), "slice");
  const en = xaeExpectInt(nth(2n, args), "slice");
  if (((st < 0n) || (st > en) || (en > n))) {
    return xaeRaise("Index out of bounds");
  } else {
    return al_sub(src, st, en);
  }
}

xaeDefB(xaeBSlicep, "slicep", slicep, any);

xaeDefB(xaeBSliceLen, "slice-len", len, slice);

xaeDefBRef(xaeBSliceRef, "slice-ref", slice, int, len, at);

xaeDefB(xaeBSliceToString, "slice-to-string", str, slice);

xaeDefB(xaeBSliceToSymbol, "slice-to-symbol", sym, slice);

/** Builtin handler for slice-eq comparing byte contents of any combination of strings and slices. */
export function xaeBSliceEq(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "slice-eq");
  const a = head(args);
  const b = head(tail(args));
  if (((stringp(a) || al_truthy(slicep(a))) && (stringp(b) || al_truthy(slicep(b))))) {
    return sliceEq(a, b);
  } else {
    return xaeRaise("Expected string");
  }
}

/** Validates that a value is a proper list of cons pairs for map-from-pairs. */
export function xaeCheckAlist(xs: unknown, who: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && pairp(head(xs)))) {
    return xaeCheckAlist(tail(xs), who);
  } else {
    return xaeRaise((who + ": expected proper list of pairs"));
  }
}

/** Builtin handler for map-from-pairs returning an empty map for non-list inputs and validating alists otherwise. */
export function xaeBMapFromPairs(args: unknown, genv: unknown): unknown {
  const ps = xaeArity1(args, "map-from-pairs");
  if (((ps === null) || pairp(ps))) {
    xaeCheckAlist(ps, "map-from-pairs");
    return mapFromPairs(ps);
  } else {
    return new Map();
  }
}

xaeDefB(xaeBMapMerge, "map-merge", mapMerge, map, map);

/** Validates a proper list of f64 or integer values for f64-vec-from-list. */
export function xaeCheckF64numList(xs: unknown, who: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    xaeExpectF64num(head(xs), who);
    return xaeCheckF64numList(tail(xs), who);
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Validates that a builtin argument is a packed f64-vec. */
export function xaeExpectF64vec(v: unknown, name: unknown): unknown {
  if ((v instanceof Float64Array)) {
    return v;
  } else {
    return xaeRaise(("f64-vec operation expects an f64-vec, got " + xaeTypeName(v)));
  }
}

xaeDefB(xaeBF64Vecp, "f64-vecp", f64Vecp, any);

/** Builtin handler for f64-vec-from-list checking numeric list elements before constructing a packed f64-vec. */
export function xaeBF64VecFromList(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "f64-vec-from-list");
  xaeCheckF64numList(xs, "f64-vec-from-list");
  return Float64Array.from(xs, Number);
}

xaeDefB(xaeBF64VecLen, "f64-vec-len", f64VecLen, f64vec);

xaeDefBRef(xaeBF64VecRef, "f64-vec-ref", f64vec, idx, f64VecLen, f64VecRef);

xaeDefBSet(xaeBF64VecSet, "f64-vec-set", f64vec, f64numF64, f64VecLen, f64VecSet);

xaeDefBVeclen2(xaeBF64VecDot, "f64-vec-dot", f64vec, f64VecLen, f64VecDot);

xaeDefBVeclen2(xaeBF64VecAdd, "f64-vec-add", f64vec, f64VecLen, f64VecAdd);

xaeDefBVeclen2(xaeBF64VecMul, "f64-vec-mul", f64vec, f64VecLen, f64VecMul);

xaeDefB(xaeBF64VecScale, "f64-vec-scale", f64VecScale, f64vec, f64_2);

xaeDefB(xaeBF64VecSum, "f64-vec-sum", f64VecSum, f64vec);

/** Builtin handler for f64-vec-axpy verifying scalar f64 and matching vector lengths before computing a*x + y. */
export function xaeBF64VecAxpy(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "f64-vec-axpy");
  const a = xaeExpectF64(head(args), "f64-vec-axpy");
  const x = xaeExpectF64vec(head(tail(args)), "f64-vec-axpy");
  const y = xaeExpectF64vec(head(tail(tail(args))), "f64-vec-axpy");
  if ((!(al_len(x) === al_len(y)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return f64VecAxpy(a, x, y);
  }
}

/** Validates that a builtin argument is a packed i64-vec. */
export function xaeExpectI64vec(v: unknown, name: unknown): unknown {
  if (Array.isArray(v)) {
    return v;
  } else {
    return xaeRaise(("i64-vec operation expects an i64-vec, got " + xaeTypeName(v)));
  }
}

/** Checks a packed i64 lane before calling the native builtin, preserving its integer error. */
export function xaeExpectI64Elem(v: unknown): unknown {
  if (al_truthy(xaeFix64p(v))) {
    return v;
  } else {
    return xaeRaise("Expected integer");
  }
}

/** Validates a proper list of signed 64-bit integers for i64-vec-from-list. */
export function xaeCheckI64List(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    xaeExpectI64Elem(head(xs));
    return xaeCheckI64List(tail(xs));
  } else {
    return xaeRaise("Expected pair");
  }
}

xaeDefB(xaeBI64Vecp, "i64-vecp", i64Vecp, any);

xaeDefB(xaeBI64VecLen, "i64-vec-len", i64VecLen, i64vec);

/** Builtin handler for i64-vec-make enforcing size 0..33554432 and a signed 64-bit fill value. */
export function xaeBI64VecMake(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "i64-vec-make");
  const n = xaeExpectIdx(head(args), "i64-vec-make");
  if (((n < 0n) || (n > 33554432n))) {
    return xaeRaise("Vector size out of range (valid sizes are 0 to 33554432 elements)");
  } else {
    const fill = xaeExpectI64Elem(head(tail(args)));
    return new Array(al_idx(n)).fill(fill);
  }
}

/** Builtin handler for i64-vec-from-list checking signed 64-bit elements before constructing a packed i64-vec. */
export function xaeBI64VecFromList(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "i64-vec-from-list");
  xaeCheckI64List(xs);
  return [...xs];
}

xaeDefBRef(xaeBI64VecRef, "i64-vec-ref", i64vec, int, i64VecLen, i64VecRef);

/** Builtin handler for i64-vec-set supporting negative fixnum indices and signed 64-bit elements. */
export function xaeBI64VecSet(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "i64-vec-set");
  const v = xaeExpectI64vec(head(args), "i64-vec-set");
  const idx = xaeExpectIdx(head(tail(args)), "i64-vec-set");
  const n = al_len(v);
  const ridx = ((idx < 0n) ? (idx + n) : idx);
  if (((ridx < 0n) || (ridx >= n))) {
    return xaeRaise("Index out of bounds");
  } else {
    const val = xaeExpectI64Elem(nth(2n, args));
    return i64VecSet(v, ridx, val);
  }
}

xaeDefB(xaeBI64VecSum, "i64-vec-sum", i64VecSum, i64vec);

/** Validates that a builtin argument is a packed f32-vec. */
export function xaeExpectF32vec(v: unknown, name: unknown): unknown {
  if ((v instanceof Float32Array)) {
    return v;
  } else {
    return xaeRaise(("f32-vec operation expects an f32-vec, got " + xaeTypeName(v)));
  }
}

/** Validates that a builtin argument is a packed i32-vec. */
export function xaeExpectI32vec(v: unknown, name: unknown): unknown {
  if ((v instanceof Int32Array)) {
    return v;
  } else {
    return xaeRaise(("i32-vec operation expects an i32-vec, got " + xaeTypeName(v)));
  }
}

/** Validates that a builtin argument is a packed u8-vec. */
export function xaeExpectU8vec(v: unknown, name: unknown): unknown {
  if ((v instanceof Uint8Array)) {
    return v;
  } else {
    return xaeRaise(("u8-vec operation expects a u8-vec, got " + xaeTypeName(v)));
  }
}

/** Validates that a value is an integer within signed 32-bit range (-2^31..2^31-1). */
export function xaeExpectI32(v: unknown, name: unknown): unknown {
  const n = xaeExpectInt(v, name);
  if (((n >= -2147483648n) && (n <= 2147483647n))) {
    return n;
  } else {
    return xaeRaise("i32 element out of range (expected -2147483648..2147483647)");
  }
}

/** Validates that a value is an integer within unsigned byte range (0..255). */
export function xaeExpectU8(v: unknown, name: unknown): unknown {
  const n = xaeExpectInt(v, name);
  if (((n >= 0n) && (n <= 255n))) {
    return n;
  } else {
    return xaeRaise("u8 element out of range (expected 0..255)");
  }
}

/** Validates a proper list of i32 elements within the 134,217,724-element i32-vec cap. */
export function xaeCheckI32List(xs: unknown, who: unknown, cnt: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if ((cnt >= 134217724n)) {
      return xaeRaise((who + ": list exceeds max i32-vec length"));
    } else {
      xaeExpectI32(head(xs), who);
      return xaeCheckI32List(tail(xs), who, (cnt + 1n));
    }
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Validates a proper list of u8 bytes within the 268,435,456-element u8-vec cap. */
export function xaeCheckU8List(xs: unknown, who: unknown, cnt: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if ((cnt >= 268435456n)) {
      return xaeRaise((who + ": list exceeds max u8-vec length"));
    } else {
      xaeExpectU8(head(xs), who);
      return xaeCheckU8List(tail(xs), who, (cnt + 1n));
    }
  } else {
    return xaeRaise("Expected pair");
  }
}

/** Validates a proper list of numeric f32 elements within the 134,217,724-element f32-vec cap. */
export function xaeCheckF32List(xs: unknown, who: unknown, cnt: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if ((cnt >= 134217724n)) {
      return xaeRaise((who + ": list exceeds max f32-vec length"));
    } else {
      xaeExpectF64num(head(xs), who);
      return xaeCheckF32List(tail(xs), who, (cnt + 1n));
    }
  } else {
    return xaeRaise("Expected pair");
  }
}

xaeDefB(xaeBF32Vecp, "f32-vecp", f32Vecp, any);

xaeDefB(xaeBF32VecLen, "f32-vec-len", f32VecLen, f32vec);

/** Builtin handler for f32-vec-make enforcing size 0..134217724 and numeric fill value. */
export function xaeBF32VecMake(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "f32-vec-make");
  const n = xaeExpectIdx(head(args), "f32-vec-make");
  if (((n < 0n) || (n > 134217724n))) {
    return xaeRaise("Vector size out of range (valid sizes are 0 to 134217724 elements)");
  } else {
    const fill = xaeExpectF64num(head(tail(args)), "f32-vec-make");
    return new Float32Array(al_idx(n)).fill(fill);
  }
}

/** Builtin handler for f32-vec-from-list checking list length and element types before building an f32-vec. */
export function xaeBF32VecFromList(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "f32-vec-from-list");
  xaeCheckF32List(xs, "f32-vec-from-list", 0n);
  return new Float32Array(xs);
}

xaeDefBRef(xaeBF32VecRef, "f32-vec-ref", f32vec, int, f32VecLen, f32VecRef);

xaeDefBSet(xaeBF32VecSet, "f32-vec-set", f32vec, f64num, f32VecLen, f32VecSet);

xaeDefBVeclen2(xaeBF32VecDot, "f32-vec-dot", f32vec, f32VecLen, f32VecDot);

xaeDefBVeclen2(xaeBF32VecAdd, "f32-vec-add", f32vec, f32VecLen, f32VecAdd);

xaeDefB(xaeBF32VecScale, "f32-vec-scale", f32VecScale, f32vec, f64num);

xaeDefB(xaeBF32VecSum, "f32-vec-sum", f32VecSum, f32vec);

xaeDefB(xaeBI32Vecp, "i32-vecp", i32Vecp, any);

xaeDefB(xaeBI32VecLen, "i32-vec-len", i32VecLen, i32vec);

/** Builtin handler for i32-vec-make enforcing size 0..134217724 and signed 32-bit fill value. */
export function xaeBI32VecMake(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "i32-vec-make");
  const n = xaeExpectIdx(head(args), "i32-vec-make");
  if (((n < 0n) || (n > 134217724n))) {
    return xaeRaise("Vector size out of range (valid sizes are 0 to 134217724 elements)");
  } else {
    const fill = xaeExpectI32(head(tail(args)), "i32-vec-make");
    return new Int32Array(al_idx(n)).fill(Number(fill));
  }
}

/** Builtin handler for i32-vec-from-list checking list length and i32 element range before building an i32-vec. */
export function xaeBI32VecFromList(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "i32-vec-from-list");
  xaeCheckI32List(xs, "i32-vec-from-list", 0n);
  return Int32Array.from(xs, Number);
}

xaeDefBRef(xaeBI32VecRef, "i32-vec-ref", i32vec, int, i32VecLen, i32VecRef);

xaeDefBSet(xaeBI32VecSet, "i32-vec-set", i32vec, i32, i32VecLen, i32VecSet);

xaeDefBVeclen2(xaeBI32VecAdd, "i32-vec-add", i32vec, i32VecLen, i32VecAdd);

/** i32-vec-dot is exact (mathematical integer, BigInt when needed). */
export function xaeI32DotLoop(a: unknown, b: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaeI32DotLoop(a, b, al_wrap((i + 1n)), n, (acc + (al_vec_ref(a, i) * al_vec_ref(b, i))));
  }
}

/** Builtin handler for i32-vec-dot checking equal lengths and computing an exact arbitrary-precision dot product. */
export function xaeBI32VecDot(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "i32-vec-dot");
  const a = xaeExpectI32vec(head(args), "i32-vec-dot");
  const b = xaeExpectI32vec(head(tail(args)), "i32-vec-dot");
  if ((!(al_len(a) === al_len(b)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return xaeI32DotLoop(a, b, 0n, al_len(a), 0n);
  }
}

xaeDefB(xaeBI32VecSum, "i32-vec-sum", i32VecSum, i32vec);

xaeDefB(xaeBU8Vecp, "u8-vecp", u8Vecp, any);

xaeDefB(xaeBU8VecLen, "u8-vec-len", u8VecLen, u8vec);

/** Builtin handler for u8-vec-make enforcing size 0..268435456 and byte fill value in 0..255. */
export function xaeBU8VecMake(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "u8-vec-make");
  const n = xaeExpectIdx(head(args), "u8-vec-make");
  if (((n < 0n) || (n > 268435456n))) {
    return xaeRaise("Vector size out of range (valid sizes are 0 to 268435456 elements)");
  } else {
    const fill = xaeExpectU8(head(tail(args)), "u8-vec-make");
    return new Uint8Array(al_idx(n)).fill(Number(fill));
  }
}

/** Builtin handler for u8-vec-from-list checking list length and byte element range before building a u8-vec. */
export function xaeBU8VecFromList(args: unknown, genv: unknown): unknown {
  const xs = xaeArity1(args, "u8-vec-from-list");
  xaeCheckU8List(xs, "u8-vec-from-list", 0n);
  return Uint8Array.from(xs, Number);
}

xaeDefBRef(xaeBU8VecRef, "u8-vec-ref", u8vec, int, u8VecLen, u8VecRef);

xaeDefBSet(xaeBU8VecSet, "u8-vec-set", u8vec, u8, u8VecLen, u8VecSet);

/** Builtin handler for u8-vec-find checking target byte range and start offset in 0..len before scanning. */
export function xaeBU8VecFind(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "u8-vec-find");
  const v = xaeExpectU8vec(head(args), "u8-vec-find");
  const b = xaeExpectU8(head(tail(args)), "u8-vec-find");
  const st = xaeExpectInt(nth(2n, args), "u8-vec-find");
  const n = al_len(v);
  if (((st < 0n) || (st > n))) {
    return xaeRaise("Index out of bounds");
  } else {
    return u8VecFind(v, b, st);
  }
}

xaeDefB(xaeBU8VecSum, "u8-vec-sum", u8VecSum, u8vec);

/** Builtin handler for f64 converting an integer, f64, or numeric string into an IEEE-754 f64. */
export function xaeBF64(args: unknown, genv: unknown): unknown {
  const v = xaeArity1(args, "f64");
  if ((numberp(v) || f64p(v) || stringp(v))) {
    return f64_2(v);
  } else {
    return xaeRaise("Expected integer");
  }
}

xaeDefB(xaeBF64ToInt, "f64->int", f64ToInt, f64num);

xaeDefB(xaeBF64ToStr, "f64->str", f64ToStr, f64num);

xaeDefB(xaeBF64p, "f64p", f64p, any);

xaeDefB(xaeBF64Add, "f64+", f64Plus, f64num, f64num);

xaeDefB(xaeBF64Sub, "f64-", f64, f64num, f64num);

xaeDefB(xaeBF64Mul, "f64*", f64Star, f64num, f64num);

xaeDefB(xaeBF64Div, "f64/", f64Div, f64num, f64num);

xaeDefB(xaeBF64sqrt, "f64sqrt", f64sqrt, f64num);

xaeDefB(xaeBF64Lt, "f64<", f64Lt, f64num, f64num);

xaeDefB(xaeBF64Gt, "f64>", f64Gt, f64num, f64num);

xaeDefB(xaeBF64Eq, "f64=", f64Eq, f64num, f64num);

/** Validates that a builtin argument is a persistent vector (pvec), raising a nonl error matching AOT. */
export function xaeExpectPvec(v: unknown, name: unknown): unknown {
  if (al_truthy(pvecp(v))) {
    return v;
  } else {
    return xaeRaiseNonl((name + ": expected pvec"));
  }
}

xaeDefB(xaeBPvecEmpty, "pvec-empty", pvecEmpty);

xaeDefB(xaeBPvecp, "pvecp", pvecp, any);

xaeDefB(xaeBPvecLen, "pvec-len", pvecLen, pvec);

xaeDefBRef(xaeBPvecRef, "pvec-ref", pvec, int, pvecLen, pvecRef);

xaeDefBSet(xaeBPvecSet, "pvec-set", pvec, any, pvecLen, pvecSet);

xaeDefB(xaeBPvecPush, "pvec-push", pvecPush, pvec, any);

/** Private stdlib twin of `pvecp` (reserved by the compiler; lib/result.aln calls it so user overrides cannot hijack it). */
export function xaeBXaPvecOkP(args: unknown, genv: unknown): unknown {
  return xaeBPvecp(args, genv);
}

/** Private stdlib twin of `pvec-len` used by lib/result.aln (same checks and messages as the public builtin). */
export function xaeBXaPvecLen(args: unknown, genv: unknown): unknown {
  return xaeBPvecLen(args, genv);
}

/** Private stdlib twin of `pvec-ref` used by lib/result.aln (same checks and messages as the public builtin). */
export function xaeBXaPvecRef(args: unknown, genv: unknown): unknown {
  return xaeBPvecRef(args, genv);
}

/** Builds a persistent map from flat alternating key/value arguments, raising on odd argument counts. */
export function xaeMapKvLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if ((tail(xs) === null)) {
    return xaeRaise("map expects even number of key/value arguments");
  } else {
    return xaeMapKvLoop(tail(tail(xs)), mapPut(acc, head(xs), head(tail(xs))));
  }
}

/** Builtin handler for variadic (map k1 v1 ...) map construction. */
export function xaeBMap(args: unknown, genv: unknown): unknown {
  return xaeMapKvLoop(args, new Map());
}

/** Builtin handler for polymorphic len across nil, strings, vecs, packed vecs, maps, slices, pvecs, and lists. */
export function xaeBLen(args: unknown, genv: unknown): unknown {
  const x = xaeArity1(args, "len");
  if ((x === null)) {
    return 0n;
  } else if (stringp(x)) {
    return al_len(x);
  } else if (vecp(x)) {
    return al_len(x);
  } else if (Array.isArray(x)) {
    return al_len(x);
  } else if ((x instanceof Float64Array)) {
    return al_len(x);
  } else if ((x instanceof Float32Array)) {
    return al_len(x);
  } else if ((x instanceof Int32Array)) {
    return al_len(x);
  } else if ((x instanceof Uint8Array)) {
    return al_len(x);
  } else if (mapp(x)) {
    return al_len(x);
  } else if (al_truthy(slicep(x))) {
    return al_len(x);
  } else if (al_truthy(pvecp(x))) {
    return pvecLen(x);
  } else if (pairp(x)) {
    return al_len(x);
  } else {
    return xaeRaise(("len expects str, vec, map, slice, or list, got " + xaeTypeName(x)));
  }
}

/** Builtin handler for polymorphic at dispatching indexed access across vecs, packed vecs, pvecs, slices, strings, and lists. */
export function xaeBAt(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "at");
  const seq = head(args);
  if (vecp(seq)) {
    return xaeBVecRef(args, genv);
  } else if (Array.isArray(seq)) {
    return xaeBI64VecRef(args, genv);
  } else if ((seq instanceof Float64Array)) {
    return xaeBF64VecRef(args, genv);
  } else if ((seq instanceof Float32Array)) {
    return xaeBF32VecRef(args, genv);
  } else if ((seq instanceof Int32Array)) {
    return xaeBI32VecRef(args, genv);
  } else if ((seq instanceof Uint8Array)) {
    return xaeBU8VecRef(args, genv);
  } else if (al_truthy(pvecp(seq))) {
    return xaeBPvecRef(args, genv);
  } else if (al_truthy(slicep(seq))) {
    return xaeBSliceRef(args, genv);
  } else if (stringp(seq)) {
    return xaeBCharCodeAt(args, genv);
  } else if ((pairp(seq) || (seq === null))) {
    const idx = xaeExpectIdx(head(tail(args)), "at");
    if ((idx < 0n)) {
      return null;
    } else {
      return xaeNthWalk(idx, seq);
    }
  } else {
    return xaeRaise(("at expects str, list, vec, typed vec, or slice, got " + xaeTypeName(seq)));
  }
}

/** Builtin handler for polymorphic put dispatching functional update across maps, vecs, packed vecs, and pvecs. */
export function xaeBPut(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "put");
  const col = head(args);
  if (mapp(col)) {
    return mapPut(col, head(tail(args)), nth(2n, args));
  } else if (vecp(col)) {
    return xaeBVecSet(args, genv);
  } else if (Array.isArray(col)) {
    return xaeBI64VecSet(args, genv);
  } else if ((col instanceof Float32Array)) {
    return xaeBF32VecSet(args, genv);
  } else if ((col instanceof Int32Array)) {
    return xaeBI32VecSet(args, genv);
  } else if ((col instanceof Uint8Array)) {
    return xaeBU8VecSet(args, genv);
  } else if (al_truthy(pvecp(col))) {
    return xaeBPvecSet(args, genv);
  } else if ((col instanceof Float64Array)) {
    return xaeBF64VecSet(args, genv);
  } else {
    return xaeRaise(("put expects vec, typed vec, f64-vec, or map, got " + xaeTypeName(col)));
  }
}

/** Builtin handler for polymorphic str converting atoms directly and falling back to xae-format-sexp for containers. */
export function xaeBStr(args: unknown, genv: unknown): unknown {
  const x = xaeArity1(args, "str");
  if (stringp(x)) {
    return x;
  } else if ((x === null)) {
    return "nil";
  } else if (al_eq(x, true)) {
    return "t";
  } else if (symbolp(x)) {
    return String(x);
  } else if (numberp(x)) {
    return String(x);
  } else if (f64p(x)) {
    return String(x);
  } else if (al_truthy(slicep(x))) {
    return String(x);
  } else {
    return xaeFormatSexp(x);
  }
}

/** Builtin handler for sym interning a symbol from a symbol, string, or byte slice. */
export function xaeBSym(args: unknown, genv: unknown): unknown {
  const x = xaeArity1(args, "sym");
  if (symbolp(x)) {
    return x;
  } else if (stringp(x)) {
    return stringToSymbol(x);
  } else if (al_truthy(slicep(x))) {
    return stringToSymbol(x);
  } else {
    return xaeRaise(("sym expects str, sym, or slice, got " + xaeTypeName(x)));
  }
}

/** Builtin handler for int converting integers, f64s, or lenient decimal strings into integers. */
export function xaeBInt(args: unknown, genv: unknown): unknown {
  const x = xaeArity1(args, "int");
  if (numberp(x)) {
    return x;
  } else if (f64p(x)) {
    return al_int(x);
  } else if (stringp(x)) {
    return al_int(x);
  } else {
    return xaeRaise(("int expects integer, str, or f64, got " + xaeTypeName(x)));
  }
}

/** Builtin handler for byte aliasing 2-arg char-code-at string byte indexing. */
export function xaeBByte(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "byte");
  return xaeBCharCodeAt(args, genv);
}

/** Builtin handler for 3-arg map-get-or / get-or returning the stored value (including nil) when present or default otherwise. */
export function xaeBMapGetOr(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "map-get-or");
  const m = head(args);
  const k = head(tail(args));
  const default_ = nth(2n, args);
  if ((!mapp(m))) {
    return xaeRaiseNonl("map-get-or: expected map");
  } else {
    return al_map_get_or(m, k, default_);
  }
}

/** Builtin handler for 3-arg vec-get-or supporting negative indices and returning default when out of bounds. */
export function xaeBVecGetOr(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "vec-get-or");
  const v = head(args);
  const i = head(tail(args));
  const default_ = nth(2n, args);
  if ((!vecp(v))) {
    return xaeRaiseNonl("vec-get-or: expected vec");
  } else if ((!numberp(i))) {
    return xaeRaiseNonl("vec-get-or: expected integer index");
  } else {
    return al_vec_get_or(v, i, default_);
  }
}

/** Builtin handler for 3-arg pvec-get-or supporting negative indices and returning default when out of bounds. */
export function xaeBPvecGetOr(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "pvec-get-or");
  const v = head(args);
  const i = head(tail(args));
  const default_ = nth(2n, args);
  if ((!al_truthy(pvecp(v)))) {
    return xaeRaiseNonl("pvec-get-or: expected pvec");
  } else if ((!numberp(i))) {
    return xaeRaiseNonl("pvec-get-or: expected integer index");
  } else {
    return al_vec_get_or(v, i, default_);
  }
}

/** Builtin handler for 2-arg list-head-or returning car on pairs, default on nil, or raising on non-lists. */
export function xaeBListHeadOr(args: unknown, genv: unknown): unknown {
  xaeArity2(args, "list-head-or");
  const xs = head(args);
  const default_ = head(tail(args));
  if (pairp(xs)) {
    return head(xs);
  } else if ((xs === null)) {
    return default_;
  } else {
    return xaeRaiseNonl("list-head-or: expected list");
  }
}

/** Probes once whether the host compiled runtime supports native nested xa-try (1 yes, -1 no). */
/** @caps !try */
export function xaeProbeNativeNestTry(): unknown {
  const p = xaTry(
    (() => {
      return xaTry(
        (() => {
          return true;
        })
      );
    })
  );
  if ((vecp(p) &&
    al_eq(al_at(p, 0n), sym("ok")) &&
    vecp(al_at(p, 1n)) &&
    al_eq(al_at(al_at(p, 1n), 0n), sym("ok")))) {
    return 1n;
  } else {
    return -1n;
  }
}

/**
 * (xa-try thunk) -> #(ok v) | #(err msg); catches evaluator errors and native
 * runtime errors alike (used for batch differential testing). Nestable both
 * before and after native nestable xa-try lands.
 * Translates native xa-try + catch-return envelopes into #(ok v) or #(err msg) with AOT newline parity and state restoration.
 */
export function xaeTryUnwrap(r: unknown, genv: unknown): unknown {
  const d0 = xaeGenvDepth(genv);
  const c0 = xaeGenvChk(genv);
  const b0 = xaeGenvBarrier(genv);
  const td0 = xaeGenvTryDepth(genv);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    const res = al_at(r, 1n);
    if ((vecp(res) && (al_len(res) === 3n) && al_eq(al_at(res, 0n), xaeOkSentinel))) {
      return [[sym("ok"), al_at(res, 1n)], xaeGenvWithTryDepth(xaeGenvWithBarrier(xaeGenvWithChk(xaeGenvWithDepth(al_at(res, 2n), d0), c0), b0), td0)];
    } else if ((pairp(res) && al_eq(head(res), xaeErrSentinel))) {
      return [[sym("err"), (vecp(tail(res)) ? al_at(tail(res), 1n) : (tail(res) + "\n"))], genv];
    } else if ((vecp(res) && (al_len(res) === 3n) && al_eq(al_at(res, 0n), xaeRetSentinel))) {
      return [[sym("err"), "return-val outside catch-return\n"], genv];
    } else {
      throw res;
    }
  } else {
    return [r, genv];
  }
}

/** Builtin handler for nestable xa-try catching both evaluator-raised and native runtime errors into #(ok v) or #(err msg). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeBXaTry(args: unknown, genv: unknown): unknown {
  const f = xaeArity1(args, "xa-try");
  if (((!al_truthy(functionp(f))) || al_truthy(xaeFuturep(f)))) {
    return xaeRaise("xa-try expects a 0-arg function");
  } else {
    const td = xaeGenvTryDepth(genv);
    const nc0 = xaeGenvNestTry(genv);
    const nc = (((td === 0n) && (nc0 === 0n)) ? xaeProbeNativeNestTry() : nc0);
    const g0 = ((nc === nc0) ? genv : xaeGenvWithNestTry(genv, nc));
    const igenv = xaeGenvWithTryDepth(xaeGenvWithBarrier(g0, null), al_wrap((td + 1n)));
    if (((td > 0n) && (!(nc === 1n)))) {
      return xaeTryUnwrap([
        sym("ok"),
        (() => {
          try {
            const [v, ng] = xaeApplyNt(f, null, igenv);
            return [xaeOkSentinel, v, ng];
          } catch (_rv) {
            return _rv;
          }
        })()
      ], g0);
    } else {
      return xaeTryUnwrap(xaTry(
        (() => {
          try {
            const [v, ng] = xaeApplyNt(f, null, igenv);
            return [xaeOkSentinel, v, ng];
          } catch (_rv) {
            return _rv;
          }
        })
      ), g0);
    }
  }
}

/** Second-stage pure builtin case dispatcher covering fixnum ops, slices, packed vectors, f64, pvec, and 1-token aliases. */
export function xaeDispatchPure2(bname: unknown, argVals: unknown, genv: unknown): unknown {
  switch (bname) {
    case sym("fx+"):
    {
      return xaeBFxAdd(argVals, genv);
    }
    case sym("fx-"):
    {
      return xaeBFxSub(argVals, genv);
    }
    case sym("fx*"):
    {
      return xaeBFxMul(argVals, genv);
    }
    case sym("fx/"):
    {
      return xaeBFxDiv(argVals, genv);
    }
    case sym("fxmod"):
    {
      return xaeBFxMod(argVals, genv);
    }
    case sym("fx<"):
    {
      return xaeBFxLt(argVals, genv);
    }
    case sym("fx>"):
    {
      return xaeBFxGt(argVals, genv);
    }
    case sym("fx<="):
    {
      return xaeBFxLe(argVals, genv);
    }
    case sym("fx>="):
    {
      return xaeBFxGe(argVals, genv);
    }
    case sym("fx="):
    {
      return xaeBFxEq(argVals, genv);
    }
    case sym("fxand"):
    {
      return xaeBFxand(argVals, genv);
    }
    case sym("fxor"):
    {
      return xaeBFxor(argVals, genv);
    }
    case sym("fxxor"):
    {
      return xaeBFxxor(argVals, genv);
    }
    case sym("fxshl"):
    {
      return xaeBFxshl(argVals, genv);
    }
    case sym("fxshr"):
    {
      return xaeBFxshr(argVals, genv);
    }
    case sym("bytes-skip-ws"):
    {
      return xaeBBytesSkipWs(argVals, genv);
    }
    case sym("bytes-scan-atom"):
    {
      return xaeBBytesScanAtom(argVals, genv);
    }
    case sym("bytes-find-byte"):
    {
      return xaeBBytesFindByte(argVals, genv);
    }
    case sym("bytes-i64-at"):
    {
      return xaeBBytesI64At(argVals, genv);
    }
    case sym("slice"):
    {
      return xaeBSlice(argVals, genv);
    }
    case sym("slicep"):
    {
      return xaeBSlicep(argVals, genv);
    }
    case sym("slice-len"):
    {
      return xaeBSliceLen(argVals, genv);
    }
    case sym("slice-ref"):
    {
      return xaeBSliceRef(argVals, genv);
    }
    case sym("slice-to-string"):
    {
      return xaeBSliceToString(argVals, genv);
    }
    case sym("slice-to-symbol"):
    {
      return xaeBSliceToSymbol(argVals, genv);
    }
    case sym("slice-eq"):
    {
      return xaeBSliceEq(argVals, genv);
    }
    case sym("map-from-pairs"):
    {
      return xaeBMapFromPairs(argVals, genv);
    }
    case sym("map-merge"):
    {
      return xaeBMapMerge(argVals, genv);
    }
    case sym("f64-vec-from-list"):
    {
      return xaeBF64VecFromList(argVals, genv);
    }
    case sym("f64-vec-len"):
    {
      return xaeBF64VecLen(argVals, genv);
    }
    case sym("f64-vec-ref"):
    {
      return xaeBF64VecRef(argVals, genv);
    }
    case sym("f64-vec-set"):
    {
      return xaeBF64VecSet(argVals, genv);
    }
    case sym("f64-vec-dot"):
    {
      return xaeBF64VecDot(argVals, genv);
    }
    case sym("f64-vec-add"):
    {
      return xaeBF64VecAdd(argVals, genv);
    }
    case sym("f64-vec-mul"):
    {
      return xaeBF64VecMul(argVals, genv);
    }
    case sym("f64-vec-scale"):
    {
      return xaeBF64VecScale(argVals, genv);
    }
    case sym("f64-vec-sum"):
    {
      return xaeBF64VecSum(argVals, genv);
    }
    case sym("f64-vecp"):
    {
      return xaeBF64Vecp(argVals, genv);
    }
    case sym("f64-vec-axpy"):
    {
      return xaeBF64VecAxpy(argVals, genv);
    }
    case sym("i64-vec-make"):
    {
      return xaeBI64VecMake(argVals, genv);
    }
    case sym("i64-vec-from-list"):
    {
      return xaeBI64VecFromList(argVals, genv);
    }
    case sym("i64-vec-len"):
    {
      return xaeBI64VecLen(argVals, genv);
    }
    case sym("i64-vec-ref"):
    {
      return xaeBI64VecRef(argVals, genv);
    }
    case sym("i64-vec-set"):
    {
      return xaeBI64VecSet(argVals, genv);
    }
    case sym("i64-vec-sum"):
    {
      return xaeBI64VecSum(argVals, genv);
    }
    case sym("i64-vecp"):
    {
      return xaeBI64Vecp(argVals, genv);
    }
    case sym("f32-vec-make"):
    {
      return xaeBF32VecMake(argVals, genv);
    }
    case sym("f32-vec-from-list"):
    {
      return xaeBF32VecFromList(argVals, genv);
    }
    case sym("f32-vecp"):
    {
      return xaeBF32Vecp(argVals, genv);
    }
    case sym("f32-vec-len"):
    {
      return xaeBF32VecLen(argVals, genv);
    }
    case sym("f32-vec-ref"):
    {
      return xaeBF32VecRef(argVals, genv);
    }
    case sym("f32-vec-set"):
    {
      return xaeBF32VecSet(argVals, genv);
    }
    case sym("f32-vec-dot"):
    {
      return xaeBF32VecDot(argVals, genv);
    }
    case sym("f32-vec-add"):
    {
      return xaeBF32VecAdd(argVals, genv);
    }
    case sym("f32-vec-scale"):
    {
      return xaeBF32VecScale(argVals, genv);
    }
    case sym("f32-vec-sum"):
    {
      return xaeBF32VecSum(argVals, genv);
    }
    case sym("i32-vec-make"):
    {
      return xaeBI32VecMake(argVals, genv);
    }
    case sym("i32-vec-from-list"):
    {
      return xaeBI32VecFromList(argVals, genv);
    }
    case sym("i32-vecp"):
    {
      return xaeBI32Vecp(argVals, genv);
    }
    case sym("i32-vec-len"):
    {
      return xaeBI32VecLen(argVals, genv);
    }
    case sym("i32-vec-ref"):
    {
      return xaeBI32VecRef(argVals, genv);
    }
    case sym("i32-vec-set"):
    {
      return xaeBI32VecSet(argVals, genv);
    }
    case sym("i32-vec-add"):
    {
      return xaeBI32VecAdd(argVals, genv);
    }
    case sym("i32-vec-dot"):
    {
      return xaeBI32VecDot(argVals, genv);
    }
    case sym("i32-vec-sum"):
    {
      return xaeBI32VecSum(argVals, genv);
    }
    case sym("u8-vec-make"):
    {
      return xaeBU8VecMake(argVals, genv);
    }
    case sym("u8-vec-from-list"):
    {
      return xaeBU8VecFromList(argVals, genv);
    }
    case sym("u8-vecp"):
    {
      return xaeBU8Vecp(argVals, genv);
    }
    case sym("u8-vec-len"):
    {
      return xaeBU8VecLen(argVals, genv);
    }
    case sym("u8-vec-ref"):
    {
      return xaeBU8VecRef(argVals, genv);
    }
    case sym("u8-vec-set"):
    {
      return xaeBU8VecSet(argVals, genv);
    }
    case sym("u8-vec-find"):
    {
      return xaeBU8VecFind(argVals, genv);
    }
    case sym("u8-vec-sum"):
    {
      return xaeBU8VecSum(argVals, genv);
    }
    case sym("f64"):
    {
      return xaeBF64(argVals, genv);
    }
    case sym("f64->int"):
    {
      return xaeBF64ToInt(argVals, genv);
    }
    case sym("f64->str"):
    {
      return xaeBF64ToStr(argVals, genv);
    }
    case sym("f64p"):
    {
      return xaeBF64p(argVals, genv);
    }
    case sym("f64+"):
    {
      return xaeBF64Add(argVals, genv);
    }
    case sym("f64-"):
    {
      return xaeBF64Sub(argVals, genv);
    }
    case sym("f64*"):
    {
      return xaeBF64Mul(argVals, genv);
    }
    case sym("f64/"):
    {
      return xaeBF64Div(argVals, genv);
    }
    case sym("f64sqrt"):
    {
      return xaeBF64sqrt(argVals, genv);
    }
    case sym("f64<"):
    {
      return xaeBF64Lt(argVals, genv);
    }
    case sym("f64>"):
    {
      return xaeBF64Gt(argVals, genv);
    }
    case sym("f64="):
    {
      return xaeBF64Eq(argVals, genv);
    }
    case sym("pvec-empty"):
    {
      return xaeBPvecEmpty(argVals, genv);
    }
    case sym("pvecp"):
    {
      return xaeBPvecp(argVals, genv);
    }
    case sym("pvec-len"):
    {
      return xaeBPvecLen(argVals, genv);
    }
    case sym("pvec-ref"):
    {
      return xaeBPvecRef(argVals, genv);
    }
    case sym("pvec-set"):
    {
      return xaeBPvecSet(argVals, genv);
    }
    case sym("pvec-push"):
    {
      return xaeBPvecPush(argVals, genv);
    }
    case sym("xa-pvec-ok-p"):
    {
      return xaeBXaPvecOkP(argVals, genv);
    }
    case sym("xa-pvec-len"):
    {
      return xaeBXaPvecLen(argVals, genv);
    }
    case sym("xa-pvec-ref"):
    {
      return xaeBXaPvecRef(argVals, genv);
    }
    case sym("map"):
    {
      return xaeBMap(argVals, genv);
    }
    case sym("len"):
    {
      return xaeBLen(argVals, genv);
    }
    case sym("at"):
    {
      return xaeBAt(argVals, genv);
    }
    case sym("put"):
    {
      return xaeBPut(argVals, genv);
    }
    case sym("str"):
    {
      return xaeBStr(argVals, genv);
    }
    case sym("sym"):
    {
      return xaeBSym(argVals, genv);
    }
    case sym("int"):
    {
      return xaeBInt(argVals, genv);
    }
    case sym("cat"):
    {
      return xaeBStringAppend(argVals, genv);
    }
    case sym("sub"):
    {
      return xaeBSubstring(argVals, genv);
    }
    case sym("byte"):
    {
      return xaeBByte(argVals, genv);
    }
    case sym("get"):
    {
      return xaeBMapGet(argVals, genv);
    }
    case sym("has"):
    {
      return xaeBMapHas(argVals, genv);
    }
    case sym("del"):
    {
      return xaeBMapDel(argVals, genv);
    }
    case sym("map-get-or"):
    {
      return xaeBMapGetOr(argVals, genv);
    }
    case sym("get-or"):
    {
      return xaeBMapGetOr(argVals, genv);
    }
    case sym("vec-get-or"):
    {
      return xaeBVecGetOr(argVals, genv);
    }
    case sym("pvec-get-or"):
    {
      return xaeBPvecGetOr(argVals, genv);
    }
    case sym("list-head-or"):
    {
      return xaeBListHeadOr(argVals, genv);
    }
    case sym("try-parse-lisp"):
    {
      return xaeBTryParseLisp(argVals, genv);
    }
    case sym("xa-std-parse-lisp-try"):
    {
      return xaeBXaStdParseLispTry(argVals, genv);
    }
    case sym("futurep"):
    {
      return xaeBFuturep(argVals, genv);
    }
    default:
    {
      return xaeRaise(("Unknown builtin: " + String(bname)));
    }
  }
}

/** First-stage pure builtin case dispatcher covering pairs, arithmetic, strings, vecs, maps, bytes, and formatting. */
export function xaeDispatchPure1(bname: unknown, argVals: unknown, genv: unknown): unknown {
  switch (bname) {
    case sym("cons"):
    {
      return xaeBCons(argVals, genv);
    }
    case sym("car"):
    {
      return xaeBCar(argVals, genv);
    }
    case sym("cdr"):
    {
      return xaeBCdr(argVals, genv);
    }
    case sym("cadr"):
    {
      return xaeBCadr(argVals, genv);
    }
    case sym("cddr"):
    {
      return xaeBCddr(argVals, genv);
    }
    case sym("caar"):
    {
      return xaeBCaar(argVals, genv);
    }
    case sym("cdar"):
    {
      return xaeBCdar(argVals, genv);
    }
    case sym("list"):
    {
      return xaeBList(argVals, genv);
    }
    case sym("null"):
    {
      return xaeBNull(argVals, genv);
    }
    case sym("not"):
    {
      return xaeBNot(argVals, genv);
    }
    case sym("pairp"):
    {
      return xaeBPairp(argVals, genv);
    }
    case sym("symbolp"):
    {
      return xaeBSymbolp(argVals, genv);
    }
    case sym("stringp"):
    {
      return xaeBStringp(argVals, genv);
    }
    case sym("numberp"):
    {
      return xaeBNumberp(argVals, genv);
    }
    case sym("functionp"):
    {
      return xaeBFunctionp(argVals, genv);
    }
    case sym("eq"):
    {
      return xaeBEq(argVals, genv);
    }
    case sym("equal"):
    {
      return xaeBEqual(argVals, genv);
    }
    case sym("append"):
    {
      return xaeBAppend(argVals, genv);
    }
    case sym("reverse"):
    {
      return xaeBReverse(argVals, genv);
    }
    case sym("length"):
    {
      return xaeBLength(argVals, genv);
    }
    case sym("nth"):
    {
      return xaeBNth(argVals, genv);
    }
    case sym("elt"):
    {
      return xaeBElt(argVals, genv);
    }
    case sym("assoc"):
    {
      return xaeBAssoc(argVals, genv);
    }
    case sym("member"):
    {
      return xaeBMember(argVals, genv);
    }
    case sym("+"):
    {
      return xaeBAdd(argVals, genv);
    }
    case sym("-"):
    {
      return xaeBSub(argVals, genv);
    }
    case sym("*"):
    {
      return xaeBMul(argVals, genv);
    }
    case sym("/"):
    {
      return xaeBDiv(argVals, genv);
    }
    case sym("mod"):
    {
      return xaeBMod(argVals, genv);
    }
    case sym("<"):
    {
      return xaeBLt(argVals, genv);
    }
    case sym(">"):
    {
      return xaeBGt(argVals, genv);
    }
    case sym("<="):
    {
      return xaeBLe(argVals, genv);
    }
    case sym(">="):
    {
      return xaeBGe(argVals, genv);
    }
    case sym("="):
    {
      return xaeBNumEq(argVals, genv);
    }
    case sym("string-length"):
    {
      return xaeBStringLength(argVals, genv);
    }
    case sym("string-ref"):
    {
      return xaeBStringRef(argVals, genv);
    }
    case sym("substring"):
    {
      return xaeBSubstring(argVals, genv);
    }
    case sym("string-append"):
    {
      return xaeBStringAppend(argVals, genv);
    }
    case sym("string-downcase"):
    {
      return xaeBStringDowncase(argVals, genv);
    }
    case sym("sha256"):
    {
      return xaeBSha256(argVals, genv);
    }
    case sym("hmac-sha256"):
    {
      return xaeBHmacSha256(argVals, genv);
    }
    case sym("char-code"):
    {
      return xaeBCharCode(argVals, genv);
    }
    case sym("string-to-symbol"):
    {
      return xaeBStringToSymbol(argVals, genv);
    }
    case sym("symbol-to-string"):
    {
      return xaeBSymbolToString(argVals, genv);
    }
    case sym("string-to-number"):
    {
      return xaeBStringToNumber(argVals, genv);
    }
    case sym("number-to-string"):
    {
      return xaeBNumberToString(argVals, genv);
    }
    case sym("format-sexp"):
    {
      return xaeBFormatSexp(argVals, genv);
    }
    case sym("format-program"):
    {
      return xaeBFormatProgram(argVals, genv);
    }
    case sym("parse-lisp"):
    {
      return xaeBParseLisp(argVals, genv);
    }
    case sym("error"):
    {
      return xaeBError(argVals, genv);
    }
    case sym("vec"):
    {
      return xaeBVec(argVals, genv);
    }
    case sym("vec-ref"):
    {
      return xaeBVecRef(argVals, genv);
    }
    case sym("vec-set"):
    {
      return xaeBVecSet(argVals, genv);
    }
    case sym("vec-len"):
    {
      return xaeBVecLen(argVals, genv);
    }
    case sym("vecp"):
    {
      return xaeBVecp(argVals, genv);
    }
    case sym("make-map"):
    {
      return xaeBMakeMap(argVals, genv);
    }
    case sym("map-get"):
    {
      return xaeBMapGet(argVals, genv);
    }
    case sym("map-put"):
    {
      return xaeBMapPut(argVals, genv);
    }
    case sym("map-del"):
    {
      return xaeBMapDel(argVals, genv);
    }
    case sym("map-has"):
    {
      return xaeBMapHas(argVals, genv);
    }
    case sym("map-len"):
    {
      return xaeBMapLen(argVals, genv);
    }
    case sym("map-keys"):
    {
      return xaeBMapKeys(argVals, genv);
    }
    case sym("mapp"):
    {
      return xaeBMapp(argVals, genv);
    }
    case sym("bytes-byte"):
    {
      return xaeBBytesByte(argVals, genv);
    }
    case sym("bytes-u32"):
    {
      return xaeBBytesU32(argVals, genv);
    }
    case sym("bytes-u64"):
    {
      return xaeBBytesU64(argVals, genv);
    }
    case sym("bytes-concat"):
    {
      return xaeBBytesConcat(argVals, genv);
    }
    case sym("bytes-patch-u32"):
    {
      return xaeBBytesPatchU32(argVals, genv);
    }
    case sym("bytes-u32-at"):
    {
      return xaeBBytesU32At(argVals, genv);
    }
    case sym("bytes-u64-at"):
    {
      return xaeBBytesU64At(argVals, genv);
    }
    case sym("char-code-at"):
    {
      return xaeBCharCodeAt(argVals, genv);
    }
    case sym("string-eq-at"):
    {
      return xaeBStringEqAt(argVals, genv);
    }
    case sym("string-find"):
    {
      return xaeBStringFind(argVals, genv);
    }
    case sym("string-join"):
    {
      return xaeBStringJoin(argVals, genv);
    }
    case sym("pidp"):
    {
      return xaeBPidp(argVals, genv);
    }
    default:
    {
      return xaeDispatchPure2(bname, argVals, genv);
    }
  }
}

/** Top-level builtin dispatcher handling effectful, state-threading, and higher-order builtins before pure fallback. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeDispatchBuiltin(bname: unknown, argVals: unknown, genv: unknown): unknown {
  switch (bname) {
    case sym("funcall"):
    {
      return xaeBFuncall(argVals, genv);
    }
    case sym("apply"):
    {
      return xaeBApply(argVals, genv);
    }
    case sym("read-file"):
    {
      return [xaeBReadFile(argVals, genv), genv];
    }
    case sym("mmap-file"):
    {
      return [xaeBReadFile(argVals, genv), genv];
    }
    case sym("write-file"):
    {
      return [xaeBWriteFile(argVals, genv), genv];
    }
    case sym("write-stdout"):
    {
      return [xaeBWriteStdout(argVals, genv), genv];
    }
    case sym("append-file"):
    {
      return [xaeBAppendFile(argVals, genv), genv];
    }
    case sym("read-line"):
    {
      return [xaeBReadLine(argVals, genv), genv];
    }
    case sym("cli-args"):
    {
      return [xaeBCliArgs(argVals, genv), genv];
    }
    case sym("print"):
    {
      return [xaeBPrint(argVals, genv), genv];
    }
    case sym("print-err"):
    {
      return [xaeBPrintErr(argVals, genv), genv];
    }
    case sym("bytes-write-file"):
    {
      return [xaeBBytesWriteFile(argVals, genv), genv];
    }
    case sym("spawn"):
    {
      return [xaeBSpawn(argVals, genv), genv];
    }
    case sym("self"):
    {
      return [xaeBSelf(argVals, genv), genv];
    }
    case sym("make-pid"):
    {
      return [xaeBMakePid(argVals, genv), genv];
    }
    case sym("send"):
    {
      return [xaeBSend(argVals, genv), genv];
    }
    case sym("recv"):
    {
      return xaeBRecv(argVals, genv);
    }
    case sym("recv-timeout"):
    {
      return xaeBRecvTimeout(argVals, genv);
    }
    case sym("monitor"):
    {
      return [xaeBMonitor(argVals, genv), genv];
    }
    case sym("node-listen"):
    {
      return xaeBNodeListen(argVals, genv);
    }
    case sym("node-connect"):
    {
      return xaeBNodeConnect(argVals, genv);
    }
    case sym("xa-jit-call"):
    {
      return [xaeBXaJitCall(argVals, genv), genv];
    }
    case sym("sys-argv"):
    {
      return [xaeBSysArgv(argVals, genv), genv];
    }
    case sym("sys-stat"):
    {
      return [xaeBSysStat(argVals, genv), genv];
    }
    case sym("sys-lstat"):
    {
      return [xaeBSysLstat(argVals, genv), genv];
    }
    case sym("sys-readlink"):
    {
      return [xaeBSysReadlink(argVals, genv), genv];
    }
    case sym("sys-getcwd"):
    {
      return [xaeBSysGetcwd(argVals, genv), genv];
    }
    case sym("sys-mkdir"):
    {
      return [xaeBSysMkdir(argVals, genv), genv];
    }
    case sym("sys-rename"):
    {
      return [xaeBSysRename(argVals, genv), genv];
    }
    case sym("sys-unlink"):
    {
      return [xaeBSysUnlink(argVals, genv), genv];
    }
    case sym("sys-time-ns"):
    {
      return [xaeBSysTimeNs(argVals, genv), genv];
    }
    case sym("sys-readdir"):
    {
      return [xaeBSysReaddir(argVals, genv), genv];
    }
    case sym("sys-exec"):
    {
      return [xaeBSysExec(argVals, genv), genv];
    }
    case sym("proc-spawn"):
    {
      return [xaeBProcSpawn(argVals, genv), genv];
    }
    case sym("proc-write"):
    {
      return [xaeBProcWrite(argVals, genv), genv];
    }
    case sym("proc-read-line"):
    {
      return [xaeBProcReadLine(argVals, genv), genv];
    }
    case sym("proc-wait"):
    {
      return [xaeBProcWait(argVals, genv), genv];
    }
    case sym("pmap"):
    {
      return xaeBPmap(argVals, genv);
    }
    case sym("xa-try"):
    {
      return xaeBXaTry(argVals, genv);
    }
    case sym("pmap-vec"):
    {
      return xaeBPmapVec(argVals, genv);
    }
    case sym("pfold"):
    {
      return xaeBPfold(argVals, genv);
    }
    case sym("force"):
    {
      return xaeBForce(argVals, genv);
    }
    default:
    {
      return [xaeDispatchPure1(bname, argVals, genv), genv];
    }
  }
}

/** Registers a list of builtin symbol names as descriptor closures in the global binding map. */
export function xaeRegBuiltins(m: XaeSymMap, specs: XaeSymList): XaeSymMap {
  if ((specs === null)) {
    return m;
  } else {
    const sym_2 = head(specs);
    return xaeRegBuiltins(mapPut(m, sym_2, xaeMakeBuiltin(sym_2)), tail(specs));
  }
}

/** Constructs a fresh full evaluator genv populated with all 115+ builtins and child-actor flag. */
export function xaeMakeEnvEx(isChild: boolean): readonly unknown[] {
  const m0 = new Map();
  const m1 = xaeRegBuiltins(m0, [
    sym("cons"),
    sym("car"),
    sym("cdr"),
    sym("cadr"),
    sym("cddr"),
    sym("caar"),
    sym("cdar"),
    sym("list"),
    sym("null"),
    sym("not"),
    sym("pairp"),
    sym("symbolp"),
    sym("stringp"),
    sym("numberp"),
    sym("functionp"),
    sym("eq"),
    sym("equal"),
    sym("append"),
    sym("reverse"),
    sym("length"),
    sym("nth"),
    sym("elt"),
    sym("assoc"),
    sym("member"),
    sym("+"),
    sym("-"),
    sym("*"),
    sym("/"),
    sym("mod"),
    sym("<"),
    sym(">"),
    sym("<="),
    sym(">="),
    sym("="),
    sym("string-length"),
    sym("string-ref"),
    sym("substring"),
    sym("string-append"),
    sym("string-downcase"),
    sym("sha256"),
    sym("hmac-sha256"),
    sym("char-code"),
    sym("string-to-symbol"),
    sym("symbol-to-string"),
    sym("string-to-number"),
    sym("number-to-string"),
    sym("funcall"),
    sym("apply"),
    sym("read-file"),
    sym("mmap-file"),
    sym("write-file"),
    sym("write-stdout"),
    sym("append-file"),
    sym("read-line"),
    sym("cli-args"),
    sym("format-sexp"),
    sym("format-program"),
    sym("parse-lisp"),
    sym("print"),
    sym("print-err"),
    sym("error")
  ]);
  const m2 = xaeRegBuiltins(m1, [
    sym("vec"),
    sym("vec-ref"),
    sym("vec-set"),
    sym("vec-len"),
    sym("vecp"),
    sym("make-map"),
    sym("map-get"),
    sym("map-put"),
    sym("map-del"),
    sym("map-has"),
    sym("map-len"),
    sym("map-keys"),
    sym("mapp"),
    sym("bytes-byte"),
    sym("bytes-u32"),
    sym("bytes-u64"),
    sym("bytes-concat"),
    sym("bytes-patch-u32"),
    sym("bytes-write-file"),
    sym("bytes-u32-at"),
    sym("bytes-u64-at"),
    sym("char-code-at"),
    sym("string-eq-at"),
    sym("string-find"),
    sym("string-join"),
    sym("fx+"),
    sym("fx-"),
    sym("fx*"),
    sym("fx/"),
    sym("fxmod"),
    sym("fx<"),
    sym("fx>"),
    sym("fx<="),
    sym("fx>="),
    sym("fx="),
    sym("fxand"),
    sym("fxor"),
    sym("fxxor"),
    sym("fxshl"),
    sym("fxshr"),
    sym("spawn"),
    sym("self"),
    sym("pidp"),
    sym("make-pid"),
    sym("send"),
    sym("recv"),
    sym("recv-timeout"),
    sym("monitor"),
    sym("node-listen"),
    sym("node-connect"),
    sym("xa-jit-call"),
    sym("sys-argv"),
    sym("sys-stat"),
    sym("sys-lstat"),
    sym("sys-readlink"),
    sym("sys-getcwd"),
    sym("sys-mkdir"),
    sym("sys-rename"),
    sym("sys-unlink"),
    sym("sys-time-ns"),
    sym("sys-readdir"),
    sym("sys-exec"),
    sym("proc-spawn"),
    sym("proc-write"),
    sym("proc-read-line"),
    sym("proc-wait"),
    sym("pmap"),
    sym("pmap-vec"),
    sym("pfold"),
    sym("force"),
    sym("futurep"),
    sym("bytes-skip-ws"),
    sym("bytes-scan-atom"),
    sym("bytes-find-byte"),
    sym("bytes-i64-at"),
    sym("slice"),
    sym("slicep"),
    sym("slice-len"),
    sym("slice-ref"),
    sym("slice-to-string"),
    sym("slice-to-symbol"),
    sym("slice-eq"),
    sym("map-from-pairs"),
    sym("map-merge"),
    sym("f64-vec-from-list"),
    sym("f64-vec-len"),
    sym("f64-vec-ref"),
    sym("f64-vec-set"),
    sym("f64-vec-dot"),
    sym("f64-vec-add"),
    sym("f64-vec-mul"),
    sym("f64-vec-scale"),
    sym("f64-vec-sum"),
    sym("f64-vecp"),
    sym("f64-vec-axpy"),
    sym("i64-vec-make"),
    sym("i64-vec-from-list"),
    sym("i64-vec-len"),
    sym("i64-vec-ref"),
    sym("i64-vec-set"),
    sym("i64-vec-sum"),
    sym("i64-vecp"),
    sym("f32-vec-make"),
    sym("f32-vec-from-list"),
    sym("f32-vecp"),
    sym("f32-vec-len"),
    sym("f32-vec-ref"),
    sym("f32-vec-set"),
    sym("f32-vec-dot"),
    sym("f32-vec-add"),
    sym("f32-vec-scale"),
    sym("f32-vec-sum"),
    sym("i32-vec-make"),
    sym("i32-vec-from-list"),
    sym("i32-vecp"),
    sym("i32-vec-len"),
    sym("i32-vec-ref"),
    sym("i32-vec-set"),
    sym("i32-vec-add"),
    sym("i32-vec-dot"),
    sym("i32-vec-sum"),
    sym("u8-vec-make"),
    sym("u8-vec-from-list"),
    sym("u8-vecp"),
    sym("u8-vec-len"),
    sym("u8-vec-ref"),
    sym("u8-vec-set"),
    sym("u8-vec-find"),
    sym("u8-vec-sum"),
    sym("f64"),
    sym("f64->int"),
    sym("f64->str"),
    sym("f64p"),
    sym("f64+"),
    sym("f64-"),
    sym("f64*"),
    sym("f64/"),
    sym("f64sqrt"),
    sym("f64<"),
    sym("f64>"),
    sym("f64="),
    sym("pvec-empty"),
    sym("pvecp"),
    sym("pvec-len"),
    sym("pvec-ref"),
    sym("pvec-set"),
    sym("pvec-push"),
    sym("xa-pvec-ok-p"),
    sym("xa-pvec-len"),
    sym("xa-pvec-ref"),
    sym("xa-std-parse-lisp-try"),
    sym("map"),
    sym("len"),
    sym("at"),
    sym("put"),
    sym("str"),
    sym("sym"),
    sym("int"),
    sym("cat"),
    sym("sub"),
    sym("byte"),
    sym("xa-try"),
    sym("get"),
    sym("has"),
    sym("del"),
    sym("map-get-or"),
    sym("get-or"),
    sym("vec-get-or"),
    sym("pvec-get-or"),
    sym("list-head-or"),
    sym("try-parse-lisp")
  ]);
  return [
    m2,
    0n,
    new Map(),
    new Map(),
    isChild,
    new Map(),
    null,
    cons(sym("env-id"), isChild),
    0n,
    null,
    null,
    cons(0n, new Map()),
    null,
    0n,
    0n,
    0n,
    0n
  ];
}

/** Removes a list of keys from a map (used to strip impure builtins from macro environments). */
export function xaeDelSyms<K, V>(m: ReadonlyMap<K, V>, syms: readonly K[]): ReadonlyMap<K, V> {
  if ((syms === null)) {
    return m;
  } else {
    return xaeDelSyms(mapDel(m, head(syms)), tail(syms));
  }
}

/** Constructs a sandboxed pure evaluator environment for macro expansion by stripping all IO/FS/net/actor/JIT builtins. */
export function xaeMakePureEnv(): readonly unknown[] {
  const env = xaeMakeEnvEx(null);
  const bm = xaeDelSyms(xaeGenvBindings(env), [
    sym("read-file"),
    sym("mmap-file"),
    sym("write-file"),
    sym("write-stdout"),
    sym("append-file"),
    sym("read-line"),
    sym("cli-args"),
    sym("print"),
    sym("print-err"),
    sym("bytes-write-file"),
    sym("spawn"),
    sym("self"),
    sym("make-pid"),
    sym("send"),
    sym("recv"),
    sym("recv-timeout"),
    sym("monitor"),
    sym("node-listen"),
    sym("node-connect"),
    sym("xa-jit-call"),
    sym("sys-argv"),
    sym("sys-stat"),
    sym("sys-lstat"),
    sym("sys-readlink"),
    sym("sys-getcwd"),
    sym("sys-mkdir"),
    sym("sys-rename"),
    sym("sys-unlink"),
    sym("sys-time-ns"),
    sym("sys-readdir"),
    sym("sys-exec"),
    sym("proc-spawn"),
    sym("proc-write"),
    sym("proc-read-line"),
    sym("proc-wait"),
    sym("xa-try")
  ]);
  return mapPut(xaeGenvWithBindings(env, bm), 7n, cons(sym("pure-env"), null));
}

/** Constructs a fresh top-level evaluator environment with default (non-contract-checking) settings. */
export function xaeMakeEnv(): readonly unknown[] {
  return xaeMakeEnvEx(null);
}

/**
 * Contracts (requires/ensures/decreases/refinements) are only checked when
 * enabled (CLI --check-contracts), matching the compiled default.
 */
export function xaeMakeEnvCt(): readonly unknown[] {
  return xaeGenvWithCtr(xaeMakeEnvEx(null), true);
}

/** Returns (values ok-p val-or-err new-genv). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTryRunEx(src: string, genv: readonly unknown[]): unknown {
  const res = (() => {
    try {
      const forms = xaeParseLisp(src);
      const [v, ng] = xaeEvalProgram(forms, genv);
      return [xaeOkSentinel, v, ng];
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((vecp(res) && (al_len(res) === 3n) && al_eq(al_at(res, 0n), xaeOkSentinel))) {
    return [true, al_at(res, 1n), al_at(res, 2n)];
  } else if ((pairp(res) && al_eq(head(res), xaeErrSentinel))) {
    return [null, xaeErrText(tail(res)), genv];
  } else {
    return [null, "Uncaught return-val outside catch-return", genv];
  }
}

/** Returns (cons t value) on success, or (cons nil err-msg) on interpreter error. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTryRun(src: string, genv: readonly unknown[]): XaeTryRes {
  const [ok, v, _ng] = xaeTryRunEx(src, genv);
  return cons(ok, v);
}

/** Invokes a named global function with pre-parsed args inside catch-return, returning (t . val) or (nil . err). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTryCall(genv: readonly unknown[], fnName: string, callArgs: readonly unknown[]): XaeTryRes {
  const res = (() => {
    try {
      const fn = xaeEnvLookup(stringToSymbol(fnName), null, genv);
      const [v, _ng] = xaeApplyTail(fn, callArgs, genv);
      return cons(xaeOkSentinel, xaeSingle(v));
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return cons(true, tail(res));
  } else if ((pairp(res) && al_eq(head(res), xaeErrSentinel))) {
    return cons(null, xaeErrText(tail(res)));
  } else {
    return cons(null, "Uncaught return-val outside catch-return");
  }
}

/** Parses the CLI --args string and validates it is a single proper list S-expression. */
export function xaeTryParseArgs(argsStr: string): XaeTryRes {
  const res = (() => {
    try {
      const forms = xaeParseLisp(argsStr);
      if ((pairp(forms) && (tail(forms) === null))) {
        const al = head(forms);
        xaeCheckProperList(al, "cli --args");
        return cons(xaeOkSentinel, al);
      } else {
        return xaeRaise("--args must be a single proper list S-expression");
      }
    } catch (_rv) {
      return _rv;
    }
  })();
  if ((pairp(res) && al_eq(head(res), xaeOkSentinel))) {
    return cons(true, tail(res));
  } else {
    return cons(null, xaeErrText(tail(res)));
  }
}

/** Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch. */
/** @caps !io */
export function xaeAssertOk(label: unknown, got: unknown, exp: unknown): unknown {
  if (al_equal(got, exp)) {
    return true;
  } else {
    print("FAIL", label, "GOT:", xaeFormatSexp(got), "EXP:", xaeFormatSexp(exp));
    return null;
  }
}

/** Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeAssertRunEx(label: unknown, src: unknown, exp: unknown, genv: unknown): unknown {
  const [ok, v, ng] = xaeTryRunEx(src, genv);
  if (al_truthy(ok)) {
    return [xaeAssertOk(label, v, exp), ng];
  } else {
    print("FAIL", label, "UNEXPECTED ERROR:", v);
    return [null, ng];
  }
}

/** Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeAssertRun(label: unknown, src: unknown, exp: unknown, genv: unknown): unknown {
  const [ok, _ng] = xaeAssertRunEx(label, src, exp, genv);
  return ok;
}

/** Self-test helper asserting that evaluating Alien source raises an interpreter error. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeAssertErr(label: unknown, src: unknown, genv: unknown): unknown {
  const r = xaeTryRun(src, genv);
  if ((head(r) === null)) {
    return true;
  } else {
    print("FAIL", label, "EXPECTED ERROR, GOT:", xaeFormatSexp(tail(r)));
    return null;
  }
}

/** Suite 1: Flat Immutable Vectors (vec) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestVec(): unknown {
  const env = xaeMakeEnv();
  return (
    al_truthy(xaeAssertRun("vec-main", "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))", [
      true,
      true,
      null,
      null,
      sym("truthy"),
      0n,
      3n,
      3n,
      2n,
      3n,
      1n,
      3n,
      3n,
      1n,
      99n,
      2n,
      77n,
      3n,
      true,
      null,
      true,
      true,
      true,
      "#()",
      "#(1 2 3)",
      "#(1 (a #(2 3)) \"hi\")",
      "(#() #(1 2 3))",
      "(#(1 2 3) . #())",
      sym("found"),
      true
    ], env))
      ? (
        al_truthy(xaeAssertErr("generated builtin is not source syntax", "(__xae_b_vec-set (vec 1) 0 9)", env))
          ? (
            al_truthy(xaeAssertErr("macro cannot emit a generated builtin", "(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)", env))
              ? (
                al_truthy(xaeAssertOk("vec-quote-fmt", xaeFormatSexp(head(xaeParseLisp("'#(1 2 #(3))"))), "'#(1 2 #(3))"))
                  ? (
                    al_truthy(xaeAssertRun("vec-quote-eval", "'#(1 2 #(3))", [1n, 2n, [3n]], xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErr("vec-oob-pos", "(vec-ref #(1 2) 2)", xaeMakeEnv()))
                          ? (
                            al_truthy(xaeAssertErr("vec-oob-neg", "(vec-ref #(1 2) -3)", xaeMakeEnv()))
                              ? (
                                al_truthy(xaeAssertErr("vec-nonvec", "(vec-ref '(1 2) 0)", xaeMakeEnv()))
                                  ? (
                                    al_truthy(xaeAssertErr("vec-set-empty", "(vec-set #() 0 1)", xaeMakeEnv()))
                                      ? (
                                        al_truthy(xaeAssertErr("vec-len-nonvec", "(vec-len '(1 2))", xaeMakeEnv()))
                                          ? (
                                            al_truthy(xaeAssertErr("vec-dotted", "#(1 . 2)", xaeMakeEnv()))
                                              ? xaeAssertErr("vec-unclosed", "#(1 2", xaeMakeEnv())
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
}

/** Suite 2: Multiple Return Values (mv) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestMv(): unknown {
  const env = xaeMakeEnv();
  const [ok1, env1] = xaeAssertRunEx("mv-main", "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))", [
  [3n, 2n],
  [10n, 11n, 12n, 13n],
  [null, null],
  [42n, null, null],
  [10n, 11n],
  [2n, 1n, null, null, null],
  [99n, null],
  sym("discarded"),
  13n,
  3n,
  sym("good"),
  sym("good"),
  88n,
  2n,
  7n,
  [5n, 0n, 5n],
  [-1n, -2n, -3n],
  [4n, 8n, 12n],
  [3n, 5n],
  [11n, 22n, 33n],
  [44n, 55n, 66n],
  [0n, 200010000n, 200010001n],
  [2n, 1n],
  [2n, 2n],
  [2n, 1n]
], env);
  return (
    al_truthy(ok1)
      ? (
        al_truthy(xaeAssertRun("mv-top", "(values 101 202 303)", 101n, xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertRun("mv-empty", "(values)", null, xaeMakeEnv()))
              ? (() => {
                const c = xaeTryCall(env1, "divmod", [17n, 5n]);
                return (al_truthy(head(c)) ? xaeAssertOk("mv-call", tail(c), 3n) : null);
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 3: 61-Bit Signed Fixnum & Bitwise (fx) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestFx(): unknown {
  const max61 = 1152921504606846975n;
  const min61 = -1152921504606846976n;
  return (
    al_truthy(xaeAssertRun("fx-main", "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))", [
      35n,
      min61,
      max61,
      -42n,
      min61,
      -2n,
      -4n,
      1n,
      -4n,
      -1n,
      true,
      null,
      true,
      null,
      true,
      null,
      true,
      null,
      true,
      null,
      255n,
      8n,
      14n,
      6n,
      -1n,
      min61,
      0n,
      1n,
      -4n,
      -1n,
      -1n,
      1n,
      -19n,
      12n
    ], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErr("fx-div0", "(fx/ 1 0)", xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErr("fx-mod0", "(fxmod 1 0)", xaeMakeEnv()))
              ? xaeAssertErr("fx-badtype", "(fx+ \"a\" 1)", xaeMakeEnv())
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 4: Dispatch Special Form (case) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestCase(): unknown {
  return xaeAssertRun("case-main", "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))", [
    1n,
    sym("two-or-three"),
    2n,
    20n,
    sym("fallback-else"),
    sym("fallback-t"),
    null,
    sym("vec-hit"),
    sym("matched-t-sym"),
    [10n, 20n],
    sym("matched-nil"),
    sym("single-zero")
  ], xaeMakeEnv());
}

/** Suite 5: Pure Immutable Persistent Maps (pmap) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestPmap(): unknown {
  return (
    al_truthy(xaeAssertRun("pmap-main", "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))", [
      true,
      null,
      null,
      sym("truthy"),
      "#<map:0>",
      "#<map:6>",
      "(#<map:5>)",
      0n,
      null,
      1n,
      null,
      sym("pair-val"),
      sym("pair-val-2"),
      sym("a"),
      sym("b"),
      null,
      "forty-two",
      100n,
      sym("vec-val"),
      true,
      null,
      null,
      null,
      6n,
      5n,
      5n,
      true,
      null,
      5n,
      true,
      true,
      null,
      sym("found-map-key"),
      sym("pid-val")
    ], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertRun("pmap-stress", "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))", [500n, 250n, 0n, null, 248004n, null, 249001n, 249001n, 250n], xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErr("pmap-badtype", "(map-get '(1) 'a)", xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErr("pmap-no-tbl", "(make-tbl)", xaeMakeEnv()))
                  ? xaeAssertErr("pmap-no-tblp", "(tblp nil)", xaeMakeEnv())
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 6: Pure Immutable Byte Operations (bytes) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestBytes(): unknown {
  const tmp = ("/tmp/xae_bytes_" + String(sysTimeNs()) + ".bin");
  const code = ("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"" + tmp + "\" 493))\n                         (st (sys-stat \"" + tmp + "\"))\n                         (raw (read-file \"" + tmp + "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))");
  const ok = (
    al_truthy(xaeAssertRun("bytes-main", code, [
      16n,
      16n,
      0n,
      0n,
      255n,
      255n,
      null,
      0n,
      4294967295n,
      72623859790382856n,
      true,
      493n,
      4n,
      72n,
      195n,
      2n,
      195n,
      169n,
      "",
      true
    ], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErr("bytes-patch-short", "(bytes-patch-u32 \"abc\" 0 1)", xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErr("bytes-patch-neg", "(bytes-patch-u32 \"abcd\" -1 1)", xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErr("bytes-patch-oob", "(bytes-patch-u32 \"abcd\" 1 1)", xaeMakeEnv()))
                  ? (
                    al_truthy(xaeAssertErr("bytes-u32at-oob", "(bytes-u32-at \"abc\" 0)", xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErr("bytes-u64at-oob", "(bytes-u64-at \"abcdefg\" 0)", xaeMakeEnv()))
                          ? (
                            al_truthy(xaeAssertErr("bytes-no-buf", "(make-buf)", xaeMakeEnv()))
                              ? xaeAssertErr("bytes-no-bufp", "(bufp nil)", xaeMakeEnv())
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
  sysUnlink(tmp);
  return ok;
}

/** Suite 7: Zero-Alloc String Builtins (str) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestStr(): unknown {
  return (
    al_truthy(xaeAssertRun("str-main", "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))", [65n, 67n, 67n, 65n, true, true, null, null, true, null, 0n, 7n, 0n, -1n, -1n, "a-b-c", "solo", ""], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErr("str-oob-pos", "(char-code-at \"ab\" 2)", xaeMakeEnv()))
          ? xaeAssertErr("str-oob-neg", "(char-code-at \"ab\" -3)", xaeMakeEnv())
          : null
      )
      : null
  );
}

/** Suite 8: Visibility Special Forms (vis) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestVis(): unknown {
  const env = xaeMakeEnv();
  const [ok1, env1] = xaeAssertRunEx("vis-main", "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))", [null, 114n, 105n], env);
  return (
    al_truthy(ok1)
      ? (() => {
        const c1 = xaeTryCall(env1, "public-fn", [10n]);
        const c2 = xaeTryCall(env1, "secret-helper", [10n]);
        return (
          al_truthy(head(c1))
            ? (
              al_truthy(xaeAssertOk("vis-c1", tail(c1), 120n))
                ? (al_truthy(head(c2)) ? xaeAssertOk("vis-c2", tail(c2), 110n) : null)
                : null
            )
            : null
        );
      })()
      : null
  );
}

/**
 * Suite 9: In-Process JIT Builtin (jit)
 * Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeAssertErrMsg(label: unknown, src: unknown, substr: unknown, genv: unknown): unknown {
  const r = xaeTryRun(src, genv);
  if (((head(r) === null) && stringp(tail(r)) && (stringFind(tail(r), substr, 0n) >= 0n))) {
    return true;
  } else {
    print("FAIL", label, "EXPECTED ERR CONTAINING:", substr, "GOT:", xaeFormatSexp(r));
    return null;
  }
}

/** Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestJit(): unknown {
  return (
    al_truthy(xaeAssertRun("jit-main", "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))", [[10n, 25n, 1n, 35n], 999n, 81n, sym("hello")], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErrMsg("jit-no-host-sys-exec", "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Unknown user function in xa-jit-call", xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErrMsg("jit-no-host-read-file", "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))", "Unknown user function in xa-jit-call", xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErrMsg("jit-no-host-write-file", "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))", "Unknown user function in xa-jit-call", xaeMakeEnv()))
                  ? (
                    al_truthy(xaeAssertErrMsg("jit-no-defvar", "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Pure error", xaeMakeEnv()))
                      ? xaeAssertErrMsg("jit-unknown-user-fn", "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))", "Unknown user function in xa-jit-call", xaeMakeEnv())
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

/** Suite 10: Erlang-Style Multicore Actors (actor) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestActor(): unknown {
  const env = xaeMakeEnv();
  return (
    al_truthy(xaeAssertRun("actor-main", "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))", [
      true,
      null,
      sym("truthy"),
      true,
      null,
      "#<pid:0.1>",
      "#<pid:3.42>",
      sym("ping"),
      sym("ping"),
      null,
      cons(sym("ok"), null),
      123n,
      cons(sym("ok"), 123n),
      "(ok . 123)",
      null,
      9n,
      16n,
      25n,
      36n,
      true,
      true,
      cons(sym("done"), sym("go")),
      true,
      true,
      true,
      true,
      true,
      true,
      true,
      true
    ], env))
      ? (
        al_truthy(xaeAssertErr("actor-send-clo", "(send (self) (lambda (x) x))", env))
          ? (
            al_truthy(xaeAssertErr("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", env))
              ? (
                al_truthy(xaeAssertErr("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", env))
                  ? (
                    al_truthy(xaeAssertErr("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", env))
                      ? xaeAssertErr("actor-spawn-bad", "(spawn 123 nil)", env)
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

/**
 * Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
 * Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
 * Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRunDistNode2(p1Str: unknown, p2Str: unknown, elidStr: unknown): unknown {
  const env2 = xaeMakeEnv();
  const code = ("(let* ((ok-l (node-listen 2 " + p2Str + "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" " + p1Str + "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 " + elidStr + ")))\n                    (send target-main (list 'ready-n2 (self) " + p2Str + "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))");
  const r = xaeTryRun(code, env2);
  const errUnconn = xaeTryRun("(send (make-pid 99 1) 'nope)", env2);
  if ((al_truthy(head(r)) &&
    (head(errUnconn) === null) &&
    al_equal(tail(r), [true, true, "#<pid:2.1>", sym("ok"), sym("ok"), sym("echo-from"), true, 6n, 195n, 169n]))) {
    print("DIST_NODE2_PASS");
    return 0n;
  } else {
    print("DIST_NODE2_FAIL", xaeFormatSexp(r), xaeFormatSexp(errUnconn));
    return 1n;
  }
}

/** Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent. */
/** @caps (!exec !actors) */
export function xaeDistChildRunner(parent: unknown, exe: unknown, p1S: unknown, p2S: unknown, elidS: unknown): unknown {
  const res = sysExec([exe, "--dist-node2", p1S, p2S, elidS], "");
  return send(parent, cons(sym("child-done"), res));
}

/**
 * Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
 * connections cannot steal them; a bind collision is retried on a fresh port pair.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestDist(): unknown {
  return xaeTestDistTry(3n);
}

/** Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestDistTry(left: unknown): unknown {
  if (al_truthy(xaeTestDistAt(al_wrap((19000n + al_mod((sysTimeNs() >> 7n), 990n)))))) {
    return true;
  } else if ((left > 1n)) {
    return xaeTestDistTry(al_wrap((left - 1n)));
  } else {
    return null;
  }
}

/** Executes one 2-process loopback TCP actor round-trip test using ports base and base+1. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestDistAt(base: unknown): unknown {
  const exe = head(sysArgv());
  const p1 = base;
  const p2 = al_wrap((base + 1n));
  const p1S = String(p1);
  const p2S = String(p2);
  const env1 = xaeMakeEnv();
  const [initOk, initVal, env2] = xaeTryRunEx(("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 " + p1S + "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"), env1);
  if ((!al_truthy(initOk))) {
    print("FAIL dist-init", initVal);
    return null;
  } else {
    const okL = nth(0n, initVal);
    const me1S = nth(1n, initVal);
    const echoPid = nth(2n, initVal);
    const elidS = String(xaePidLocalId(echoPid));
    const driver = spawn(xaeDistChildRunner, [self(), exe, p1S, p2S, elidS]);
    const [n2Ok, n2Val, env3] = xaeTryRunEx("(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))", env2);
    const childMsg = recvTimeout(5000n);
    const cOk = (pairp(childMsg) && (pairp(tail(childMsg)) && al_eq(head(tail(childMsg)), sym("child-done"))));
    const cRes = (al_truthy(cOk) ? tail(tail(childMsg)) : null);
    const cRc = (al_truthy(cOk) ? nth(0n, cRes) : -1n);
    const cOut = (al_truthy(cOk) ? nth(1n, cRes) : "");
    return (
      al_truthy(xaeAssertOk("dist-ok-l", okL, true))
        ? (
          al_truthy(xaeAssertOk("dist-me1", me1S, "#<pid:1.1>"))
            ? (
              al_truthy(xaeAssertOk("dist-n1-rx", (al_truthy(n2Ok) ? n2Val : null), [true, cons(sym("ok"), [sym("direct-hi"), makePid(2n, 1n), 777n])]))
                ? (
                  al_truthy(xaeAssertOk("dist-child-rc", cRc, 0n))
                    ? (
                      al_truthy(xaeAssertOk("dist-child-out", al_bool((stringFind(cOut, "DIST_NODE2_PASS", 0n) >= 0n)), true))
                        ? xaeAssertErr("dist-unconn", "(send (make-pid 99 1) 'nope)", env3)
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

/** Suite 12: OS Builtins (sys) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestSys(): unknown {
  const dir = ("/tmp/xae_sys_" + String(sysTimeNs()));
  const f1 = (dir + "/alpha.txt");
  const f2 = (dir + "/beta.txt");
  const code = ("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (mk (sys-mkdir \"" + dir + "\"))\n                         (st-d (sys-stat \"" + dir + "\"))\n                         (wf (write-file \"" + f1 + "\" \"hello-sys\"))\n                         (st-f (sys-stat \"" + f1 + "\"))\n                         (rd1 (sys-readdir \"" + dir + "\"))\n                         (rn (sys-rename \"" + f1 + "\" \"" + f2 + "\"))\n                         (st-old (sys-stat \"" + f1 + "\"))\n                         (st-new (sys-stat \"" + f2 + "\"))\n                         (rd2 (sys-readdir \"" + dir + "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"" + f2 + "\"))\n                         (st-gone (sys-stat \"" + f2 + "\"))\n                         (t1 (sys-time-ns)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)))");
  const ok = xaeAssertRun("sys-main", code, [
    true,
    true,
    true,
    true,
    9n,
    null,
    true,
    true,
    null,
    9n,
    true,
    [0n, "pipe-ok", ""],
    true,
    null,
    true
  ], xaeMakeEnv());
  sysUnlink(f1);
  sysUnlink(f2);
  sysExec(["/bin/rmdir", dir], "");
  return ok;
}

/** Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestV2(): unknown {
  return (
    al_truthy(xaeAssertRun("v2-main", "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))", [
      3n,
      3n,
      2n,
      -1n,
      -7n,
      true,
      3n,
      114n,
      "Bar",
      sym("bar"),
      true,
      1n,
      9n,
      3n,
      true,
      3n,
      "1.5",
      "2.0",
      true,
      true,
      true,
      2n,
      "1.5",
      "16.0",
      true,
      2n,
      10n,
      99n,
      20n,
      [1n, 4n, 9n, 16n],
      true,
      7n,
      true,
      6n,
      true,
      42n,
      true,
      9n,
      30n,
      15n,
      7n,
      15n
    ], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertRun("v2-short-syntax", "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))", [
          true,
          9n,
          15n,
          12n,
          0n,
          2n,
          10n,
          true,
          30n,
          null,
          99n,
          3n,
          5n,
          4n,
          2n,
          0n,
          3n,
          101n,
          111n,
          20n,
          101n,
          "42",
          "1.5",
          "abc",
          "hi",
          "ell",
          sym("foo"),
          sym("ell"),
          sym("bar"),
          42n,
          3n,
          7n,
          "abcd",
          "bcd",
          66n,
          67n,
          "4.0",
          "3.5",
          "-2.5",
          "7.0",
          "3.5",
          true,
          true,
          true
        ], xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertRun("v2-contracts-and-wave1", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))", [
              5n,
              1n,
              10n,
              7n,
              4n,
              true,
              null,
              3n,
              25n,
              10n,
              4n,
              10n,
              45n,
              4n,
              3n,
              99n,
              "10.0",
              "13.0",
              "8.0",
              "6.5",
              "9.0"
            ], xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErr("v2-contract-requires-err", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)", xaeMakeEnvCt()))
                  ? (
                    al_truthy(xaeAssertRun("v2-contract-off-by-default", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))", [10n, -1n, -4n], xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErr("v2-contract-ensures-err", "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)", xaeMakeEnvCt()))
                          ? (
                            al_truthy(xaeAssertRun("v2-data-decreases-axpy", "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))", [true, true, null, true, null, true, 7n, 10n, 42n, 15n, "14.0", ""], xaeMakeEnv()))
                              ? (
                                al_truthy(xaeAssertErr("v2-contract-decreases-err", "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)", xaeMakeEnvCt()))
                                  ? (
                                    al_truthy(xaeAssertRun("v2-adt-0field-match", "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))", [42n, 77n], xaeMakeEnv()))
                                      ? (
                                        al_truthy(xaeAssertErr("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))", xaeMakeEnv()))
                                          ? (
                                            al_truthy(xaeAssertErr("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))", xaeMakeEnv()))
                                              ? (
                                                al_truthy(xaeAssertRun("v2-match-valid-or-pvar", "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))", 7n, xaeMakeEnv()))
                                                  ? (
                                                    al_truthy(xaeAssertErr("v2-data-dup-variant", "(data Dup (A) (A))", xaeMakeEnv()))
                                                      ? (
                                                        al_truthy(xaeAssertErr("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))", xaeMakeEnv()))
                                                          ? (
                                                            al_truthy(xaeAssertErr("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))", xaeMakeEnv()))
                                                              ? (
                                                                al_truthy(xaeAssertRun("v2-adt-top-t-wildcard-vs-nested", "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))", [2n, 2n, 1n, 2n], xaeMakeEnv()))
                                                                  ? (
                                                                    al_truthy(xaeAssertErr("v2-data-hash-collision", "(data aaaa (V1)) (data dlbz (V2))", xaeMakeEnv()))
                                                                      ? xaeAssertErr("v2-data-over-64-variants", "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)", xaeMakeEnv())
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

/** Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import) */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestSprint234(): unknown {
  return (
    al_truthy(xaeAssertRun("sp234-packed-vecs", "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))", [
      true,
      null,
      3n,
      "1.5",
      "4.0",
      "-1.0",
      "14.25",
      "14.0",
      "9.0",
      true,
      2n,
      -2147483648n,
      -2147483647n,
      -5n,
      4294967294n,
      4294976562n,
      true,
      5n,
      255n,
      0n,
      1n,
      3n,
      -1n,
      595n,
      3n,
      2n,
      5n,
      "3.5",
      -5n,
      200n,
      77n,
      123n,
      true,
      null,
      true,
      [true, 3n, 595n]
    ], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErr("sp234-u8-find-neg", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)", xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErr("sp234-u8-find-oob", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)", xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErr("sp234-u8-oob-val", "(u8-vec-make 2 256)", xaeMakeEnv()))
                  ? (
                    al_truthy(xaeAssertErr("sp234-i32-oob-val", "(i32-vec-from-list '(2147483648))", xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErr("sp234-f32-len-mis", "(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))", xaeMakeEnv()))
                          ? (
                            al_truthy(xaeAssertRun("sp234-arena-caps-gen-ref-when", "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))", [5n, 12n, 12n, 103n, -1n, 14n, 0n, true, true, true, 6n], xaeMakeEnv()))
                              ? (
                                al_truthy(xaeAssertErr("sp234-bad-param-ref", "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)", xaeMakeEnvCt()))
                                  ? (
                                    al_truthy(xaeAssertErr("sp234-bad-ret-ref", "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)", xaeMakeEnvCt()))
                                      ? (
                                        al_truthy(xaeAssertErr("sp234-bad-cap", "(def f (x) (!pure !io) x)", xaeMakeEnv()))
                                          ? (
                                            al_truthy(xaeAssertErr("sp234-reject-pure-cap", "(def f (x) !pure x)", xaeMakeEnv()))
                                              ? (
                                                al_truthy(xaeAssertErr("sp234-reject-defvar", "(defvar g 1)", xaeMakeEnv()))
                                                  ? (
                                                    al_truthy(xaeAssertErr("sp234-reject-setq", "(let ((x 1)) (setq x 2))", xaeMakeEnv()))
                                                      ? (
                                                        al_truthy(xaeAssertErr("sp234-reject-while", "(while nil 1)", xaeMakeEnv()))
                                                          ? (
                                                            al_truthy(xaeAssertRun("sp234-accept-dyn-cap", "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)", 42n, xaeMakeEnv()))
                                                              ? (
                                                                al_truthy(xaeAssertErr("sp234-bad-bang", "(def f ((x !i64)) x)", xaeMakeEnv()))
                                                                  ? (
                                                                    al_truthy(xaeAssertRun("sp234-bigint-str-idx-and-arena-depth", "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))", [
                                                                      [sym("err"), "Expected integer\n"],
                                                                      [sym("err"), "Expected integer\n"],
                                                                      7n,
                                                                      [sym("err"), "with-arena nesting depth exceeded"],
                                                                      9n,
                                                                      7n
                                                                    ], xaeMakeEnv()))
                                                                      ? (
                                                                        al_truthy(xaeAssertRun("sp234-recv-match", "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))", [20n, sym("empty"), 10n, cons(sym("ok"), 3n), 42n, "hi"], xaeMakeEnv()))
                                                                          ? (
                                                                            al_truthy(xaeAssertRun("sp234-module-import", "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))", [7n, 0n], xaeMakeEnv()))
                                                                              ? (
                                                                                al_truthy(xaeAssertErr("sp234-mod-unexported", "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))", xaeMakeEnv()))
                                                                                  ? (
                                                                                    al_truthy(xaeAssertRun("sp234-parlet-future-pmapvec-pfold", "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))", [
                                                                                      42n,
                                                                                      [
                                                                                        20n,
                                                                                        true,
                                                                                        true,
                                                                                        null,
                                                                                        null,
                                                                                        null,
                                                                                        "#<future>",
                                                                                        true,
                                                                                        null,
                                                                                        20n,
                                                                                        20n,
                                                                                        [3n, 2n, 1n],
                                                                                        15n,
                                                                                        40n,
                                                                                        9n,
                                                                                        6n,
                                                                                        "4.0",
                                                                                        "4.0"
                                                                                      ]
                                                                                    ], xaeMakeEnv()))
                                                                                      ? (
                                                                                        al_truthy(xaeAssertErr("sp234-force-non-future", "(force 42)", xaeMakeEnv()))
                                                                                          ? (
                                                                                            al_truthy(xaeAssertErr("sp234-force-lazy-err", "(let ((f (future (/ 1 0)))) (force f))", xaeMakeEnv()))
                                                                                              ? (
                                                                                                al_truthy(xaeAssertErr("sp234-call-future", "((future 1))", xaeMakeEnv()))
                                                                                                  ? (
                                                                                                    al_truthy(xaeAssertErr("sp234-pmapvec-non-vec", "(pmap-vec (lambda (x) x) '(1 2))", xaeMakeEnv()))
                                                                                                      ? (
                                                                                                        al_truthy(xaeAssertErr("sp234-pfold-dotted", "(pfold (lambda (x) x) + 0 '(1 . 2))", xaeMakeEnv()))
                                                                                                          ? (
                                                                                                            al_truthy(xaeAssertRun("sp234-future-memo", "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))", true, xaeMakeEnv()))
                                                                                                              ? (
                                                                                                                al_truthy(xaeAssertErr("sp234-future-send-reject", "(send (self) (future 42))", xaeMakeEnv()))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaeAssertRun("sp234-future-spawn-capture", "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))", 42n, xaeMakeEnv()))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaeAssertErr("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)", xaeMakeEnv()))
                                                                                                                          ? xaeAssertErr("sp234-let-dup", "(let ((x 1) (x 2)) x)", xaeMakeEnv())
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

/** Dispatches a single built-in self-test suite by short name across all 15 verification suites. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRunSuiteByName(nm: unknown): unknown {
  if (al_equal(nm, "vec")) {
    return xaeTestVec();
  } else if (al_equal(nm, "mv")) {
    return xaeTestMv();
  } else if (al_equal(nm, "fx")) {
    return xaeTestFx();
  } else if (al_equal(nm, "case")) {
    return xaeTestCase();
  } else if (al_equal(nm, "pmap")) {
    return xaeTestPmap();
  } else if (al_equal(nm, "bytes")) {
    return xaeTestBytes();
  } else if (al_equal(nm, "str")) {
    return xaeTestStr();
  } else if (al_equal(nm, "vis")) {
    return xaeTestVis();
  } else if (al_equal(nm, "jit")) {
    return xaeTestJit();
  } else if (al_equal(nm, "actor")) {
    return xaeTestActor();
  } else if (al_equal(nm, "dist")) {
    return xaeTestDist();
  } else if (al_equal(nm, "sys")) {
    return xaeTestSys();
  } else if (al_equal(nm, "v2")) {
    return xaeTestV2();
  } else if (al_equal(nm, "sprint234")) {
    return xaeTestSprint234();
  } else if (al_equal(nm, "parity")) {
    return xaeTestParity();
  } else {
    return null;
  }
}

/**
 * An error (or return-val unwinding) must not leave stale recursion-depth /
 * pending-return-check state behind in a reused environment.
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeParityStateReuse(): unknown {
  const [ok, _v, env] = xaeTryRunEx("(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (def tt ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (tt (- n 1)))))", xaeMakeEnv());
  return (
    al_truthy(ok)
      ? (
        al_truthy(xaeAssertErr("par-state-1", "(deep 1000000)", env))
          ? (
            al_truthy(xaeAssertErr("par-state-2", "(tt 1000000)", env))
              ? (
                al_truthy(xaeAssertErr("par-state-3", "(tt \"x\")", env))
                  ? xaeAssertRun("par-state-4", "(list (deep 3000) (tt 3000) (catch-return (+ 1 (return-val 5))))", [3000n, 3000n, 5n], env)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Suite 15: compiled-runtime parity regressions (reference evaluator must agree with AOT)
 * Error-message wording parity with the compiled runtime (DF-7 / DF-11 / apply limit / arity / string-append).
 */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeParityErrorWording(): unknown {
  return xaeAssertRun("par-err-wording", "(def id (x) x)\n     (def two (a b) (+ a b))\n     (def ti ((x i64)) (+ x 1))\n     (def il (n acc) (if (<= n 0) acc (il (- n 1) (cons n acc))))\n     (def rt-msg (e) (if (and (vecp e) (eq (at e 0) 'err)) (at e 1) e))\n     (list\n       (rt-msg (xa-try (lambda () (parse-lisp (id nil)))))\n       (rt-msg (xa-try (lambda () (apply two (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (lambda (x) x) 1 (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (id car) (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply string-append (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply cat (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply append (il 1 nil) (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (string-append (id 5) \"a\"))))\n       (rt-msg (xa-try (lambda () (cat (id 5)))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1 2 3))))\n       (rt-msg (xa-try (lambda () (funcall (lambda (a) a)))))\n       (rt-msg (xa-try (lambda () ((id (lambda (a) a)) 1 2))))\n       (rt-msg (xa-try (lambda () (apply (id two) (cons 1 2)))))\n       (rt-msg (xa-try (lambda () ((id 5) 1))))\n       (rt-msg (xa-try (lambda () (ti (id \"s\")))))\n       (rt-msg (xa-try (lambda () (vec-ref (vec 1 2) (id 5)))))\n       (rt-msg (xa-try (lambda () (+ 1 (id \"a\")))))\n       (rt-msg (xa-try (lambda () (map-get (id 5) 1))))\n       (rt-msg (xa-try (lambda () (i64-vec-make (id -1) 0))))\n       (rt-msg (xa-try (lambda () (u8-vec-make (id 999999999) 0))))\n       (rt-msg (xa-try (lambda () (i64-vec-ref (id (vec 1)) 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-sum (id 5)))))\n       (rt-msg (xa-try (lambda () (u8-vec-ref (id \"s\") 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-scale (f64-vec-from-list (list 1.5)) (id 2)))))\n       (rt-msg (xa-try (lambda () (f64-vec-axpy (id \"s\") (f64-vec-from-list (list 1.5)) (f64-vec-from-list (list 1.5))))))\n       (rt-msg (xa-try (lambda () (len (id 5)))))\n       (rt-msg (xa-try (lambda () (error \"user boom\")))))", [
    "Expected string\n",
    "Arity mismatch: apply of two with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
    "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
    "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
    "string-append expects strings, got integer\n",
    "string-append expects strings, got integer\n",
    "append expects lists, got integer\n",
    "Expected string\n",
    "Expected string\n",
    "Arity mismatch: two expects 2 arguments, got 1\n",
    "Arity mismatch: two expects 2 arguments, got 3\n",
    "Arity mismatch: function expects 1 argument, got 0\n",
    "Arity mismatch: function expects 1 argument, got 2\n",
    "apply expects a proper list as its last argument, got integer\n",
    "Not callable\n",
    "Type error: expected i64, got string\n",
    "Index out of bounds\n",
    "Expected integer\n",
    "Expected map\n",
    "Vector size out of range (valid sizes are 0 to 33554432 elements)\n",
    "Vector size out of range (valid sizes are 0 to 268435456 elements)\n",
    "i64-vec operation expects an i64-vec, got vec\n",
    "f64-vec operation expects an f64-vec, got integer\n",
    "u8-vec operation expects a u8-vec, got string\n",
    "expected an f64 value, got integer\n",
    "expected an f64 value, got string\n",
    "len expects str, vec, map, slice, or list, got integer\n",
    "user boom"
  ], xaeMakeEnv());
}

/** Protect the runtime twins across def/struct/data/defmacro spellings, including mixed-case generic headers. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestReservedTwins(): unknown {
  const env = xaeMakeEnv();
  return (
    al_truthy(xaeAssertErrMsg("reserved-pvec-p", "(def xa-pvec-ok-p (x) nil)", "Reserved internal name: xa-pvec-ok-p", env))
      ? (
        al_truthy(xaeAssertErrMsg("reserved-pvec-len", "(defun xa-pvec-len (x) nil)", "Reserved internal name: xa-pvec-len", env))
          ? (
            al_truthy(xaeAssertErrMsg("reserved-pvec-ref", "(def- xa-pvec-ref (x i) nil)", "Reserved internal name: xa-pvec-ref", env))
              ? (
                al_truthy(xaeAssertErrMsg("reserved-parse", "(defun-local (|XA-Std-Parse-Lisp-Try| a) ((x a)) x)", "Reserved internal name:", env))
                  ? (
                    al_truthy(xaeAssertErrMsg("reserved-data-parse", "(data Fake (xa-std-parse-lisp-try (x any)))", "Reserved internal name: xa-std-parse-lisp-try", env))
                      ? (
                        al_truthy(xaeAssertErrMsg("reserved-data-pvec-len", "(data Fake (xa-pvec-len (x any)))", "Reserved internal name: xa-pvec-len", env))
                          ? (
                            al_truthy(xaeAssertErrMsg("reserved-data-pvec-pred", "(data xa-pvec-ok (V))", "Reserved internal name: xa-pvec-ok-p", env))
                              ? (
                                al_truthy(xaeAssertErrMsg("reserved-data-var-pred", "(data Fake (xa-pvec-ok (x any)))", "Reserved internal name: xa-pvec-ok-p", env))
                                  ? (
                                    al_truthy(xaeAssertErrMsg("reserved-data-field-acc", "(data Fake (xa-pvec (ref any)))", "Reserved internal name: xa-pvec-ref", env))
                                      ? (
                                        al_truthy(xaeAssertErrMsg("reserved-struct-pred", "(struct xa-pvec-ok (v i64))", "Reserved internal name: xa-pvec-ok-p", env))
                                          ? (
                                            al_truthy(xaeAssertErrMsg("reserved-struct-pvec-acc", "(struct xa-pvec (len i64) (ref i64))", "Reserved internal name: xa-pvec-len", env))
                                              ? (
                                                al_truthy(xaeAssertErrMsg("reserved-struct-parse-acc", "(struct xa-std-parse-lisp (try i64))", "Reserved internal name: xa-std-parse-lisp-try", env))
                                                  ? (
                                                    al_truthy(xaeAssertErrMsg("reserved-defmacro-pvec", "(defmacro xa-pvec-len (x) 999) (xa-pvec-len (pvec-empty))", "reserved name", env))
                                                      ? xaeAssertRun("public-pvec-override", "(def pvec-len (pv) 987) (list (pvec-len (pvec-empty)) (xa-pvec-len (pvec-empty)))", [987n, 0n], env)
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
      )
      : null
  );
}

/** Suite 15 self-test covering compiled-runtime parity: non-list tolerance, lenient int, BigInt indices, typed guards, TCO, macros, and error wording. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestParity(): unknown {
  return (
    al_truthy(xaeTestReservedTwins())
      ? (
        al_truthy(xaeAssertRun("par-seq-nonlist", "(list (at \"abc\" 0) (at \"abc\" -1) (at (list 1 2 3) -1) (at (list 1 2 3) 1) (length (cons 1 2)) (length 5) (length \"abc\") (length nil) (append 1 (list 2)) (append (cons 1 2) (list 3)) (reverse (cons 1 2)) (reverse 5) (char-code \"\") (char-code \"A\") (len (cons 1 2)))", [97n, 99n, null, 2n, 1n, 0n, 3n, 0n, [2n], [1n, 3n], [1n], null, 0n, 65n, 1n], xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertRun("par-int-lenient", "(list (int \"12\") (int \"abc\") (int \"\") (int \"12abc\") (int \" 12\") (int \"-\") (int \"1.5\") (int \"+5\") (int \"-0\") (int \"00012\") (int \"--5\") (int \"99999999999999999999999\") (int \"-123456789012345678901234567890x\") (string-to-number \"12\") (string-to-number \"abc\") (string-to-number \"-5\") (string-to-number \"+5\") (string-to-number \"1e3\") (string-to-number \"\"))", [
              12n,
              0n,
              0n,
              12n,
              12n,
              0n,
              1n,
              5n,
              0n,
              12n,
              0n,
              99999999999999999999999n,
              -123456789012345678901234567890n,
              12n,
              0n,
              -5n,
              5n,
              1n,
              0n
            ], xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertRun("par-lenient-lists", "(list (f64->str 1) (f64->int 7) (f64-vec-ref (f64-vec-from-list (list 1 2 3)) -1) (mapp (map-from-pairs 5)) (eq \"ab\" \"ab\") (eq 100000000000000000000 100000000000000000000) (eq (cat \"a\" \"b\") \"ab\"))", ["1.0", 7n, f64_2("3.0"), true, true, true, null], xaeMakeEnv()))
                  ? (
                    al_truthy(xaeAssertErr("par-df10-bytes-concat-nonlist", "(bytes-concat 5)", xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErr("par-df10-bytes-concat-improper", "(bytes-concat (cons \"a\" 5))", xaeMakeEnv()))
                          ? (
                            al_truthy(xaeAssertErr("par-df10-string-join-nonlist", "(string-join 5 \",\")", xaeMakeEnv()))
                              ? (
                                al_truthy(xaeAssertErr("par-df10-string-join-improper", "(string-join (cons \"a\" 5) \",\")", xaeMakeEnv()))
                                  ? (
                                    al_truthy(xaeAssertErr("par-df10-slice-eq-nonstring-a", "(slice-eq 1 \"a\")", xaeMakeEnv()))
                                      ? (
                                        al_truthy(xaeAssertErr("par-df10-slice-eq-nonstring-b", "(slice-eq \"a\" 1)", xaeMakeEnv()))
                                          ? (
                                            al_truthy(xaeAssertErr("par-bigidx-nth", "(nth 100000000000000000000 (list 1 2))", xaeMakeEnv()))
                                              ? (
                                                al_truthy(xaeAssertErr("par-bigidx-sub", "(sub \"hello\" 0 100000000000000000000)", xaeMakeEnv()))
                                                  ? (
                                                    al_truthy(xaeAssertErr("par-bigidx-substring", "(substring \"hello\" 100000000000000000000 2)", xaeMakeEnv()))
                                                      ? (
                                                        al_truthy(xaeAssertErr("par-bigidx-string-find", "(string-find \"hello\" \"l\" 100000000000000000000)", xaeMakeEnv()))
                                                          ? (
                                                            al_truthy(xaeAssertErr("par-bigidx-elt", "(elt (list 1) 100000000000000000000)", xaeMakeEnv()))
                                                              ? (
                                                                al_truthy(xaeAssertErr("par-bigidx-at", "(at (list 1) 100000000000000000000)", xaeMakeEnv()))
                                                                  ? (
                                                                    al_truthy(xaeAssertErr("par-bigidx-fx+", "(fx+ 1 100000000000000000000)", xaeMakeEnv()))
                                                                      ? (
                                                                        al_truthy(xaeAssertErr("par-bigidx-fxshl-dynamic", "(let ((n 100000000000000000000)) (fxshl 1 n))", xaeMakeEnv()))
                                                                          ? (
                                                                            al_truthy(xaeAssertRun("par-bigidx-fxshl-literal-masked", "(fxshl 1 100000000000000000003)", 8n, xaeMakeEnv()))
                                                                              ? (
                                                                                al_truthy(xaeAssertRun("par-bigidx-fxshr-literal-neg-masked", "(fxshr -1024 -100000000000000000001)", -1n, xaeMakeEnv()))
                                                                                  ? (
                                                                                    al_truthy(xaeAssertErr("par-bigidx-fx<", "(fx< 0 100000000000000000000)", xaeMakeEnv()))
                                                                                      ? (
                                                                                        al_truthy(xaeAssertErr("par-bigidx-bytes-find-byte", "(bytes-find-byte \"hello\" 100000000000000000000 1)", xaeMakeEnv()))
                                                                                          ? (
                                                                                            al_truthy(xaeAssertErr("par-bigidx-bytes-skip-ws", "(bytes-skip-ws \"hello\" 100000000000000000000)", xaeMakeEnv()))
                                                                                              ? (
                                                                                                al_truthy(xaeAssertErr("par-f64-vec-scale-int", "(f64-vec-scale (f64-vec-from-list (list (f64 1))) 5)", xaeMakeEnv()))
                                                                                                  ? (
                                                                                                    al_truthy(xaeAssertErr("par-f64-vec-axpy-int", "(f64-vec-axpy 1 (f64-vec-from-list (list (f64 1))) (f64-vec-from-list (list (f64 1))))", xaeMakeEnv()))
                                                                                                      ? (
                                                                                                        al_truthy(xaeAssertRun("par-i32-dot-exact", "(list (i32-vec-dot (i32-vec-from-list (list 2147483647 2147483647 2147483647)) (i32-vec-from-list (list 2147483647 2147483647 2147483647))) (i32-vec-dot (i32-vec-from-list (list -2147483648 -2147483648)) (i32-vec-from-list (list -2147483648 -2147483648))))", [13835058042397261827n, 9223372036854775808n], xaeMakeEnv()))
                                                                                                          ? (
                                                                                                            al_truthy(xaeAssertRun("par-typed-ok", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (lit-n (Lit 5)) (lit-n (add-l (Add (Lit 1) (Lit 2)))) (nm-s (Nm \"a\")) (fl-f (Fl (f64 2))) (ls-x (Ls nil)) (ls-x (Ls (list 1))) (pt-x (make-pt 3 \"a\")) (pt-s (pt-with-s (make-pt 3 \"a\") \"b\")) (iq-a (make-iq 1152921504606846976)) (fv-v (make-fv (f64-vec-from-list nil))) (zero-p (Zero)))", [
                                                                                                              5n,
                                                                                                              1n,
                                                                                                              "a",
                                                                                                              f64_2("2.0"),
                                                                                                              null,
                                                                                                              [1n],
                                                                                                              3n,
                                                                                                              "b",
                                                                                                              1152921504606846976n,
                                                                                                              Float64Array.from(null, Number),
                                                                                                              true
                                                                                                            ], xaeMakeEnv()))
                                                                                                              ? (
                                                                                                                al_truthy(xaeAssertErr("par-typed-data-ctor-str", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id \"s\"))", xaeMakeEnv()))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaeAssertErr("par-typed-data-ctor-nil", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id nil))", xaeMakeEnv()))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaeAssertErr("par-typed-data-ctor-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id 1152921504606846976))", xaeMakeEnv()))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaeAssertErr("par-typed-data-ctor-nested", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Add (Lit 1) (id 2))", xaeMakeEnv()))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaeAssertErr("par-typed-data-ctor-str-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Nm (id 5))", xaeMakeEnv()))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaeAssertErr("par-typed-data-ctor-f64", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Fl (id 5))", xaeMakeEnv()))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaeAssertErr("par-typed-data-ctor-list", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Ls (id 1))", xaeMakeEnv()))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaeAssertErr("par-typed-struct-ctor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt (id \"x\") \"a\")", xaeMakeEnv()))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaeAssertErr("par-typed-struct-ctor2", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt 1 (id 2))", xaeMakeEnv()))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaeAssertErr("par-typed-struct-with", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-with-x (make-pt 1 \"a\") (id \"z\"))", xaeMakeEnv()))
                                                                                                                                                      ? (
                                                                                                                                                        al_truthy(xaeAssertErr("par-typed-raw-i64-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-iq (id 100000000000000000000))", xaeMakeEnv()))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaeAssertErr("par-typed-f64vec-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-fv (id \"hello\"))", xaeMakeEnv()))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaeAssertErr("par-typed-forged-accessor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id (vec-set (Lit 5) 1 \"evil\")))", xaeMakeEnv()))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaeAssertErr("par-typed-forged-add", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (add-l (id (vec-set (Add (Lit 1) (Lit 2)) 1 5)))", xaeMakeEnv()))
                                                                                                                                                                      ? (
                                                                                                                                                                        al_truthy(xaeAssertErr("par-typed-forged-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (vec-set (make-pt 1 \"a\") 1 \"evil\")))", xaeMakeEnv()))
                                                                                                                                                                          ? (
                                                                                                                                                                            al_truthy(xaeAssertErr("par-typed-wrong-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (Lit 1)))", xaeMakeEnv()))
                                                                                                                                                                              ? (
                                                                                                                                                                                al_truthy(xaeAssertErr("par-typed-wrong-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id 5))", xaeMakeEnv()))
                                                                                                                                                                                  ? (
                                                                                                                                                                                    al_truthy(xaeAssertErr("par-typed-param", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f1 ((x i64)) x) (f1 (id \"a\"))", xaeMakeEnv()))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        al_truthy(xaeAssertErr("par-typed-param-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f2 ((p Pt)) 1) (f2 (id (Lit 1)))", xaeMakeEnv()))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            al_truthy(xaeAssertErr("par-typed-param-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f3 ((e Expr)) 1) (f3 (id nil))", xaeMakeEnv()))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_truthy(xaeAssertErr("par-typed-return", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f4 (x) -> i64 x) (f4 (id \"a\"))", xaeMakeEnv()))
                                                                                                                                                                                                  ? (
                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-typed-return-tail", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f5 (x) -> i64 (f6 x)) (def f6 (x) -> str x) (f5 (id 5))", xaeMakeEnv()))
                                                                                                                                                                                                      ? (
                                                                                                                                                                                                        al_truthy(xaeAssertRun("par-typed-match-unchecked", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (match (id (vec-set (Lit 5) 1 \"evil\")) ((Lit n) n) (_ 0)) (let ((p (id 7))) p))", ["evil", 7n], xaeMakeEnv()))
                                                                                                                                                                                                          ? (
                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-typed-tco", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def lp ((n i64) (acc i64)) -> i64 (if (= n 0) acc (lp (- n 1) (+ acc 1)))) (def ev1 ((n i64)) -> i64 (if (= n 0) 0 (od1 (- n 1)))) (def od1 ((n i64)) -> i64 (if (= n 0) 1 (ev1 (- n 1)))) (list (lp 300000 0) (ev1 300001))", [300000n, 1n], xaeMakeEnv()))
                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                al_truthy(xaeAssertRun("par-deep-ok", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 3000)", 3000n, xaeMakeEnv()))
                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-deep-overflow", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xaeMakeEnv()))
                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-unary-sub-f64", "(- (f64 \"1.5\"))", xaeMakeEnv()))
                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-if-extra-args", "(if t 1 2 3)", xaeMakeEnv()))
                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-deep-overflow-let", "(def deep (n) (if (= n 0) 0 (let ((r (deep (- n 1)))) (+ r 1)))) (deep 1000000)", xaeMakeEnv()))
                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-deep-overflow-typed", "(def deep ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xaeMakeEnv()))
                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-deep-overflow-pmap", "(def deep (n) (if (= n 0) 0 (+ 1 (car (pmap deep (list (- n 1))))))) (deep 1000000)", xaeMakeEnv()))
                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-deep-recovers", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (list (vec-ref (xa-try (lambda () (deep 1000000))) 0) (deep 100))", [sym("err"), 100n], xaeMakeEnv()))
                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("par-xa-try", "(list (vec-ref (xa-try (lambda () (car 5))) 0) (xa-try (lambda () 7)) (vec-ref (xa-try (lambda () (vec-ref (vec 1) 5))) 0) (vec-ref (xa-try (lambda () (nth 100000000000000000000 (list 1)))) 0))", [sym("err"), [sym("ok"), 7n], sym("err"), sym("err")], xaeMakeEnv()))
                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-mod-9seg", "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))", xaeMakeEnv()))
                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-mac-vec-out-mtop", "(defmacro bad () (vec (sym \"__xa_mod_top\"))) (bad)", xaeMakeEnv()))
                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-mac-vec-out-vlit", "(defmacro bad2 () (vec (sym \"__xa_vec_lit\"))) (bad2)", xaeMakeEnv()))
                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("par-mac-vec-rw-gs", "(defmacro m (v) `(let ((a# 10)) (list #(a# ,v) a#))) (let ((r (m 20))) (list (vecp (car r)) (symbolp (vec-ref (car r) 0)) (not (equal (vec-ref (car r) 0) 'a#)) (vec-ref (car r) 1) (cadr r)))", [true, true, true, 20n, 10n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                    al_truthy(xaeAssertRun("par-mac-max-mg-bigint", "(defmacro m () `(let ((a# 99)) (list 'a# a#))) (let ((__mg_1000000000000000_a 42) (v #(__mg_1000000000000000_a)) (r (m))) (list __mg_1000000000000000_a (not (eq (car r) (vec-ref v 0))) (cadr r)))", [42n, true, 99n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("par-mac-uses-code-qq-vec", "(defmacro m1 (x) `(+ ,x 1)) (defmacro m2 (y) `#(,(m1 y))) (m2 41)", [42n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-mac-uses-any-vec", "(defmacro inc (x) `(+ ,x 1)) `#(1 ,(inc 41) ,@(list (inc 2)))", [1n, 42n, 3n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("par-mod-rw-qq-vec", "(module m (export f) (def- h () 42) (def f () `#(,(h)))) (import m) (m/f)", [42n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-preval-unused-mac", "(defmacro unused () __xa_raw_i64_ref) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-preval-drop-mac", "(defmacro drop (x) 42) (drop __xa_raw_i64_ref)", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-preval-qq-vec", "(defmacro id (x) x) `#(,__xa_raw_i64_ref)", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-preval-def-xam", "(def __xam_bad () 1) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-preval-defminus-xam", "(def- __xam_bad () 1) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-preval-vec-xam", "(defmacro id (x) x) #(__xam_bad)", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-mac-param-quote", "(defmacro m (quote) 1) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-mac-param-rest-quote", "(defmacro m (&rest quote) 1) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-mac-param-dot-quote", "(defmacro m (a . quote) 1) 42", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("par-mac-f64-ast", "(defmacro m (x) (f64p x)) (list (m 2.0) (m '2.0))", [null, null], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-qq-f64", "(list (f64p (car `(2.0))) (f64p (car `(,2.0))) (f64p (vec-ref `#(2.0) 0)))", [null, true, true], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("par-stdlib-get-or", "(let ((m (map 'a 1 'b nil)) (v #(10 20 30)) (pv (pvec-push (pvec-push (pvec-empty) 7) 8)))\n         (list\n           (map-get-or m 'a 99)\n           (map-get-or m 'b 99)\n           (map-get-or m 'c 99)\n           (get-or m 'a 99)\n           (get-or m 'b 99)\n           (get-or m 'c 99)\n           (vec-get-or v 0 -1)\n           (vec-get-or v -1 -1)\n           (vec-get-or v 3 -1)\n           (vec-get-or v -4 -1)\n           (vec-get-or v 100000000000000000000 -1)\n           (vec-get-or #() 0 -1)\n           (pvec-get-or pv 0 -1)\n           (pvec-get-or pv -1 -1)\n           (pvec-get-or pv 2 -1)\n           (pvec-get-or pv -3 -1)\n           (pvec-get-or (pvec-empty) 0 -1)\n           (list-head-or '(5 6) -1)\n           (list-head-or nil -1)\n           (list-head-or (cons 9 10) -1)\n           (try-parse-lisp \"(+ 1 2) 3\")\n           (vec-ref (try-parse-lisp \"(1 2\") 0)))", [
                                                                                                                                                                                                                                                                                                                                  1n,
                                                                                                                                                                                                                                                                                                                                  null,
                                                                                                                                                                                                                                                                                                                                  99n,
                                                                                                                                                                                                                                                                                                                                  1n,
                                                                                                                                                                                                                                                                                                                                  null,
                                                                                                                                                                                                                                                                                                                                  99n,
                                                                                                                                                                                                                                                                                                                                  10n,
                                                                                                                                                                                                                                                                                                                                  30n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  7n,
                                                                                                                                                                                                                                                                                                                                  8n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  5n,
                                                                                                                                                                                                                                                                                                                                  -1n,
                                                                                                                                                                                                                                                                                                                                  9n,
                                                                                                                                                                                                                                                                                                                                  [sym("ok"), [[sym("+"), 1n, 2n], 3n]],
                                                                                                                                                                                                                                                                                                                                  sym("err")
                                                                                                                                                                                                                                                                                                                                ], xaeMakePureEnv()))
                                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertRun("par-stdlib-get-or-errs", "(list\n         (xa-try (lambda () (map-get-or 5 'a 0)))\n         (xa-try (lambda () (get-or 5 'a 0)))\n         (xa-try (lambda () (vec-get-or '(1) 0 0)))\n         (xa-try (lambda () (vec-get-or #(1) \"x\" 0)))\n         (xa-try (lambda () (pvec-get-or #(1) 0 0)))\n         (xa-try (lambda () (pvec-get-or (pvec-empty) \"x\" 0)))\n         (xa-try (lambda () (list-head-or 42 0)))\n         (xa-try (lambda () (try-parse-lisp 123)))\n         (equal (vec-ref (try-parse-lisp \"(a b\") 1)\n                (vec-ref (xa-try (lambda () (parse-lisp \"(a b\"))) 1)))", [
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "vec-get-or: expected vec"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "vec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "pvec-get-or: expected pvec"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "pvec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "list-head-or: expected list"],
                                                                                                                                                                                                                                                                                                                                      [sym("err"), "Expected string\n"],
                                                                                                                                                                                                                                                                                                                                      true
                                                                                                                                                                                                                                                                                                                                    ], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("par-xa-try-nested", "(list\n         (xa-try (lambda () (xa-try (lambda () (error \"inner\")))))\n         (xa-try (lambda () (xa-try (lambda () (xa-try (lambda () 42))))))\n         (xa-try (lambda ()\n                   (let ((r1 (xa-try (lambda () (error \"e1\"))))\n                         (r2 (xa-try (lambda () 7))))\n                     (list r1 r2))))\n         (xa-try (lambda ()\n                   (let ((_ (xa-try (lambda () 1))))\n                     (error \"outer\"))))\n         (catch-return\n           (xa-try (lambda ()\n                     (xa-try (lambda () (return-val 99)))))))", [
                                                                                                                                                                                                                                                                                                                                          [sym("ok"), [sym("err"), "inner"]],
                                                                                                                                                                                                                                                                                                                                          [sym("ok"), [sym("ok"), [sym("ok"), 42n]]],
                                                                                                                                                                                                                                                                                                                                          [sym("ok"), [[sym("err"), "e1"], [sym("ok"), 7n]]],
                                                                                                                                                                                                                                                                                                                                          [sym("err"), "outer"],
                                                                                                                                                                                                                                                                                                                                          [sym("ok"), [sym("err"), "return-val outside catch-return\n"]]
                                                                                                                                                                                                                                                                                                                                        ], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-param-containers", "(struct Box (vs (vec i64)) (pv (pvec i64)) (mp (map str i64)) (pr (pair str i64)) (ls (list i64)))\n       (data Cont (CV (v (!vec i64))) (CM (m (!map str i64))) (CP (pv (pvec i64))))\n       (def f-uv ((v (!vec i64))) -> (!vec i64) (vec-set v 0 99))\n       (def f-um ((m (!map str i64))) -> (!map str i64) (map-put m \"k\" 7))\n       (def f-pv ((p (pvec i64))) -> (pvec i64) (pvec-push p 5))\n       (def f-ls ((xs (list i64)) (pr (pair str i64))) -> (pair str i64) (cons (car pr) (list-head-or xs 0)))\n       (let* (((v (!vec i64)) #(1 2))\n              ((m (!map str i64)) (map \"a\" 1))\n              ((p (pvec i64)) (pvec-push (pvec-empty) 3))\n              (b (make-box v p m (cons \"x\" 4) '(10 20))))\n         (list (vec-ref (f-uv v) 0)\n               (map-get (f-um m) \"k\")\n               (pvec-len (f-pv p))\n               (f-ls (box-ls b) (box-pr b))\n               (cv-p (CV v))\n               (cm-p (CM m))\n               (cp-p (CP p))))", [99n, 7n, 2n, cons("x", 10n), true, true, true], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-param-container-bad-uv", "(def f ((v (!vec i64))) -> (!vec i64) v) (f '(1 2))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-param-container-bad-um", "(def f ((m (!map str i64))) -> (!map str i64) m) (f #(1))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-param-container-bad-pv", "(def f ((p (pvec i64))) -> (pvec i64) p) (f #(1 2))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-param-container-bad-bang-list", "(def f ((xs (!list i64))) xs) (f '(1))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-param-container-bad-arity-uvec", "(def f ((v (!vec i64 str))) v) (f #(1 2))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-param-container-bad-arity-umap", "(def f ((m (!map i64))) m) (f (map 'a 1))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErr("par-param-container-bad-bang-i64vec", "(def f ((v (!i64-vec i64))) v) (f \"bad\")", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("par-param-container-bad-arity-vec", "(def f ((v (vec i64 str))) v) (f #(1 2))", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("par-param-container-bad-arity-map", "(struct S (m (map i64))) 1", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErr("par-param-function-type-check", "(def f ((g (function (i64) i64))) g) (f 123)", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("par-mod-mac-map-get-or-default", "(module M\n         (def helper (x) (+ x 10))\n         (def- mk (x) `(helper ,x))\n         (defmacro m1 (x) (map-get-or (map 'a 1) 'missing `(helper ,x)))\n         (defmacro m2 (x) (get-or (map 'a 1) 'missing (mk x)))\n         (export helper m1 m2))\n       (import M :only (m1 m2))\n       (list (m1 5) (m2 7))", [15n, 17n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("par-xa-try-nested-jit-call", "(xa-try (lambda ()\n         (xa-jit-call '((def f () !try (xa-try (lambda () (error \"inner\"))))) \"f\" nil)))", [sym("ok"), [sym("err"), "inner"]], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                                                                                al_truthy(xaeParityStateReuse())
                                                                                                                                                                                                                                                                                                                                                                                                  ? (al_truthy(xaeParityErrorWording()) ? xaeParityWave2Typing() : null)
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
}

/** Verifies Wave 2 Haskell-style typing parity: generic fn tparams, scoped tparams, type aliases, cycles, modules, and fn types. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeParityWave2Typing(): unknown {
  return (
    al_truthy(xaeAssertRun("w2-generic-defs", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n         (let (((fst a) (car p))\n               ((snd b) (cdr p)))\n           (cons snd fst)))\n       (def- (id a) ((x a)) -> a x)\n       (defun (wrap-pair a b) ((x a) (y b)) -> (pair a b) (cons x y))\n       (defun-local (second-of a b) ((p (pair a b))) -> b (cdr p))\n       (list\n         (swap (cons 1 \"hi\"))\n         (id 42)\n         (id \"ok\")\n         (wrap-pair 'k 9)\n         (second-of (cons \"a\" 7)))", [cons("hi", 1n), 42n, "ok", cons(sym("k"), 9n), 7n], xaeMakeEnv()))
      ? (
        al_truthy(xaeAssertErr("w2-generic-swap-param-guard", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n       (swap 42)", xaeMakeEnv()))
          ? (
            al_truthy(xaeAssertErrMsg("w2-tparam-no-leak-param", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 ((x a)) -> a x)\n       (fn2 1)", "Type error:", xaeMakeEnv()))
              ? (
                al_truthy(xaeAssertErrMsg("w2-tparam-no-leak-ret", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 (x) -> a x)\n       (fn2 1)", "Type error:", xaeMakeEnv()))
                  ? (
                    al_truthy(xaeAssertErrMsg("w2-tparam-no-leak-body-let", "(def (fn1 a) ((x a)) -> a (let (((y a) x)) y))\n       (def fn2 (x) (let (((y a) x)) y))\n       (fn1 1)", "Type error:", xaeMakeEnv()))
                      ? (
                        al_truthy(xaeAssertErrMsg("w2-tparam-unbound-in-own-let", "(def (fn1 a) ((x a)) -> a (let (((y b) x)) y))\n       (fn1 1)", "Type error:", xaeMakeEnv()))
                          ? (
                            al_truthy(xaeAssertErrMsg("w2-tparam-no-leak-top-let", "(def (fn1 a) ((x a)) -> a x)\n       (let (((y a) 1)) y)", "Type error:", xaeMakeEnv()))
                              ? (
                                al_truthy(xaeAssertErrMsg("w2-bad-hdr-empty", "(def (f) (x) x)", "Type error:", xaeMakeEnv()))
                                  ? (
                                    al_truthy(xaeAssertErrMsg("w2-bad-hdr-dup", "(def (f a a) ((x a)) x)", "Type error:", xaeMakeEnv()))
                                      ? (
                                        al_truthy(xaeAssertErrMsg("w2-bad-hdr-dup-case", "(def (f a A) ((x a)) x)", "Type error:", xaeMakeEnv()))
                                          ? (
                                            al_truthy(xaeAssertErrMsg("w2-bad-hdr-builtin-i64", "(def (f i64) ((x i64)) x)", "Type error:", xaeMakeEnv()))
                                              ? (
                                                al_truthy(xaeAssertErrMsg("w2-bad-hdr-builtin-type", "(def (f type) ((x type)) x)", "Type error:", xaeMakeEnv()))
                                                  ? (
                                                    al_truthy(xaeAssertErrMsg("w2-bad-hdr-bang", "(def (f !vec) (x) x)", "Type error:", xaeMakeEnv()))
                                                      ? (
                                                        al_truthy(xaeAssertErrMsg("w2-bad-hdr-slash", "(def (f m/a) (x) x)", "Type error:", xaeMakeEnv()))
                                                          ? (
                                                            al_truthy(xaeAssertErrMsg("w2-bad-hdr-nonsym", "(def (f 123) (x) x)", "Type error:", xaeMakeEnv()))
                                                              ? (
                                                                al_truthy(xaeAssertErrMsg("w2-bad-hdr-improper", "(def (f a . b) (x) x)", "Type error:", xaeMakeEnv()))
                                                                  ? (
                                                                    al_truthy(xaeAssertRun("w2-type-alias-noop", "(type Score i64)", null, xaeMakeEnv()))
                                                                      ? (
                                                                        al_truthy(xaeAssertRun("w2-type-aliases-core", "(type Score i64)\n       (type Env (map str Score))\n       (type (Table v) (map str v))\n       (type (Pair2 a) (pair a a))\n       (type Quad (Pair2 (Pair2 Score)))\n       (type (Multi a b) (values a b))\n       (struct Record (hi Score) (env Env))\n       (data Entry (EScore (s Score)) (EEmpty))\n       (def add-score ((a Score) (b Score)) -> Score (+ a b))\n       (def (tbl-get v) ((t (Table v)) (k str)) -> v (map-get t k))\n       (def (mk-pair2 a) ((x a)) -> (Pair2 a) (cons x x))\n       (def (dup2 a) ((x a)) -> (Multi a a) (values x x))\n       (let* (((e Env) (map \"x\" 10))\n              ((q Quad) (cons (cons 1 2) (cons 3 4)))\n              (r (make-record 99 e))\n              (en (EScore 7)))\n         (bind (u v) (dup2 5)\n           (list (add-score 3 4)\n                 (tbl-get e \"x\")\n                 (mk-pair2 8)\n                 (car (car q))\n                 (record-hi r)\n                 (escore-s en)\n                 (+ u v))))", [7n, 10n, cons(8n, 8n), 1n, 99n, 7n, 10n], xaeMakeEnv()))
                                                                          ? (
                                                                            al_truthy(xaeAssertErrMsg("w2-alias-param-guard", "(type Score i64)\n       (def inc-score ((s Score)) -> Score (+ s 1))\n       (inc-score \"bad\")", "Type error: expected i64", xaeMakeEnv()))
                                                                              ? (
                                                                                al_truthy(xaeAssertErrMsg("w2-alias-ret-guard", "(type Score i64)\n       (def bad-ret (x) -> Score x)\n       (bad-ret \"nope\")", "Type error: expected i64", xaeMakeEnv()))
                                                                                  ? (
                                                                                    al_truthy(xaeAssertErr("w2-alias-env-param-guard", "(type Env (map str i64))\n       (def f ((e Env)) -> Env e)\n       (f '(1 2))", xaeMakeEnv()))
                                                                                      ? (
                                                                                        al_truthy(xaeAssertErrMsg("w2-alias-struct-field-guard", "(type Score i64)\n       (struct S (x Score))\n       (make-s \"bad\")", "Type error: expected i64", xaeMakeEnv()))
                                                                                          ? (
                                                                                            al_truthy(xaeAssertErrMsg("w2-alias-data-field-guard", "(type Score i64)\n       (data D (DS (x Score)))\n       (DS \"bad\")", "Type error: expected i64", xaeMakeEnv()))
                                                                                              ? (
                                                                                                al_truthy(xaeAssertErrMsg("w2-alias-cycle-direct", "(type Loop (list Loop))\n       1", "Type error: cyclic type alias", xaeMakeEnv()))
                                                                                                  ? (
                                                                                                    al_truthy(xaeAssertErrMsg("w2-alias-cycle-self", "(type A A)\n       1", "Type error: cyclic type alias", xaeMakeEnv()))
                                                                                                      ? (
                                                                                                        al_truthy(xaeAssertErrMsg("w2-alias-cycle-mutual", "(type A (vec B))\n       (type B (map str A))\n       1", "Type error: cyclic type alias", xaeMakeEnv()))
                                                                                                          ? (
                                                                                                            al_truthy(xaeAssertErrMsg("w2-alias-cycle-param", "(type (F a) (G a))\n       (type (G b) (pair b (F b)))\n       1", "Type error: cyclic type alias", xaeMakeEnv()))
                                                                                                              ? (
                                                                                                                al_truthy(xaeAssertErrMsg("w2-alias-arity-too-many", "(type (Table v) (map str v))\n       (def f ((t (Table i64 str))) t)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaeAssertErrMsg("w2-alias-arity-bare", "(type (Table v) (map str v))\n       (def f ((t Table)) t)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaeAssertErrMsg("w2-alias-arity-on-zero", "(type Score i64)\n       (def f ((s (Score i64))) s)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaeAssertErrMsg("w2-alias-unbound-rhs", "(type (Bad a) (pair a b))\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaeAssertErrMsg("w2-alias-malformed-arity", "(type OnlyName)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-alias-empty-tparams", "(type (Bad) i64)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-alias-builtin-name", "(type i64 str)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaeAssertRun("w2-module-aliases-and-generic-defs", "(module M\n         (export Env Table Score swap put-tbl bump)\n         (type PrivInt i64)\n         (type Score PrivInt)\n         (type Env (map str Score))\n         (type (Table v) (map str v))\n         (def (swap a b) ((p (pair a b))) -> (pair b a)\n           (cons (cdr p) (car p)))\n         (def (put-tbl v) ((t (Table v)) (k str) (x v)) -> (Table v)\n           (map-put t k x))\n         (def bump ((s PrivInt)) -> Score (+ s 1)))\n       (import M :as m)\n       (import M :only (Env swap))\n       (def read-env ((e m/Env) (k str)) -> m/Score (map-get e k))\n       (let* (((e Env) (m/put-tbl (map) \"a\" 10))\n              (sw1 (m/swap (cons 1 \"x\")))\n              (sw2 (swap (cons \"y\" 2))))\n         (list (read-env e \"a\") (m/bump 41) sw1 sw2))", [10n, 42n, cons("x", 1n), cons(2n, "y")], xaeMakeEnv()))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-module-alias-guard", "(module M\n         (export Score bump)\n         (type Score i64)\n         (def bump ((s Score)) -> Score (+ s 1)))\n       (import M :as m)\n       (m/bump \"bad\")", "Type error: expected i64", xaeMakeEnv()))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-module-private-alias-blocked", "(module M\n         (export pub)\n         (type Priv i64)\n         (def pub () 1))\n       (import M :as m)\n       (def f ((x m/Priv)) x)\n       1", "Module error:", xaeMakeEnv()))
                                                                                                                                                      ? (
                                                                                                                                                        al_truthy(xaeAssertRun("w2-fn-types-with-tparams-and-aliases", "(type Score i64)\n       (type (Mapper a b) (fn (a) b))\n       (type (Thunk a) (fn () a))\n       (def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (def (apply-mapper a b) ((f (Mapper a b)) (x a)) -> b (f x))\n       (def (run-thunk a) ((f (fn () a))) -> a (f))\n       (def (run-thunk-alias a) ((f (Thunk a))) -> a (f))\n       (def (combine a b c) ((f (fn (a b) c)) (x a) (y b)) -> c (f x y))\n       (def apply-nested ((f (fn ((pair Score str)) (list Score))) (p (pair Score str))) -> (list Score)\n         (f p))\n       (list\n         (apply-fn (lambda (n) (+ n 1)) 41)\n         (apply-mapper (lambda (s) (len s)) \"hello\")\n         (run-thunk (lambda () 99))\n         (run-thunk-alias (lambda () \"ok\"))\n         (combine (lambda (x y) (cons y x)) 1 \"a\")\n         (apply-nested (lambda (p) (list (car p) (+ (car p) 1))) (cons 10 \"k\")))", [42n, 5n, 99n, "ok", cons("a", 1n), [10n, 11n]], xaeMakeEnv()))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaeAssertErr("w2-fn-type-param-guard", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (apply-fn 123 1)", xaeMakeEnv()))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaeAssertErr("w2-fn-thunk-param-guard", "(def (run-thunk a) ((f (fn () a))) -> a (f))\n       (run-thunk 123)", xaeMakeEnv()))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-fn-type-malformed-noparen", "(def f ((g (fn i64 i64))) g)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                      ? (
                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-fn-type-malformed-arity", "(def f ((g (fn (i64)))) g)\n       1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                          ? (
                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m5-nested-bang-uvec-umap", "(def f ((v (!vec (!map str i64)))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                              ? (
                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m5-nested-bang-vec-uvec", "(def f ((v (vec (!vec i64)))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                  ? (
                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m5-nested-bang-vec-bare", "(def f ((v (vec !vec))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m5-nested-bang-let", "(let (((v (vec !vec)) #(1))) v)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m5-nested-bang-via-alias", "(type UVec (!vec i64)) (def f ((xs (list UVec))) xs) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m5-container-arg-int", "(def f ((v (vec 1))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                  ? (
                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m5-container-arg-str", "(def f ((xs (list \"foo\"))) xs) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                      ? (
                                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m5-container-arg-values", "(def f ((v (vec values))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                          ? (
                                                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m5-container-arg-wild", "(def f ((xs (list _))) xs) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m5-container-arg-nil", "(def f ((p (pair nil i64))) p) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m5-container-arg-t", "(def f ((v (vec t))) v) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m5-ret-vec-bogus", "(def f () -> (vec (Bogus)) #(1)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m5-ret-vec-bad-arity", "(def f () -> (vec (vec i64 str)) #(1)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m5-ret-pvec-bogus", "(def f () -> (pvec (Bogus)) (pvec-empty)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m5-ret-uvec-bogus", "(def f () -> (!vec (Bogus)) #(1)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m5-mod-ret-vec-bogus", "(module M (export f) (def f () -> (vec (Bogus)) #(1))) (import M) (M/f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("w2-m5-ret-refinement-still-works", "(def f ((x i64)) -> (list (= x 5)) (list x))\n       (def g () -> (vec (> (vec-len result) 0)) #(1 2))\n       (list (f 5) (vec-len (g)))", [[5n], 2n], xaeMakeEnvCt()))
                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                al_truthy(xaeAssertErr("w2-m5-ret-refinement-enforced", "(def f ((x i64)) -> (list (= x 5)) (list x)) (f 6)", xaeMakeEnvCt()))
                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                    al_truthy(xaeAssertRun("w2-macro-emitted-alias", "(defmacro mk-alias (n ty) `(type ,n ,ty))\n       (mk-alias Score i64)\n       (def (id a) ((x a)) -> a x)\n       (def f ((s Score)) -> Score (+ (id s) 1))\n       (f 41)", 42n, xaeMakeEnv()))
                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("w2-h1-tparam-named-result", "(struct (Box a) (val a))\n       (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n       (def (g result) ((x (list result))) -> (list result) x)\n       (list (vec-ref (box-val (f (make-box #(10 20)))) 1) (car (g '(7 8))))", [20n, 7n], xaeMakeEnvCt()))
                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("w2-h1-mod-tparam-named-result", "(module M\n         (export Box make-box box-val f g)\n         (struct (Box a) (val a))\n         (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n         (def (g result) ((x (list result))) -> (list result) x))\n       (import M)\n       (list (vec-ref (box-val (f (make-box #(3 4)))) 0) (cadr (g '(5 6))))", [3n, 6n], xaeMakeEnvCt()))
                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("w2-h2-mod-macro-generic-def-hygiene", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (type a str)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (let (((fst a) (car p))\n                    ((snd b) (cdr p))\n                    ((n Score) (helper s)))\n                (cons snd n)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 99 \"ok\") 41)", cons("ok", 42n), xaeMakeEnv()))
                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-h2-mod-macro-generic-def-alias-guard", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (cons (cdr p) (helper s)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 1 \"ok\") \"bad\")", "Type error: expected i64", xaeMakeEnv()))
                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m1-ret-map-bogus", "(def f () -> (map (Bogus)) (map)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m1-ret-pair-bogus", "(def f () -> (pair (Bogus)) (cons 1 2)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m1-ret-umap-bogus", "(def f () -> (!map (Bogus)) (map)) (f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m1-mod-ret-map-bogus", "(module M (export f) (def f () -> (map (Bogus)) (map))) (import M) (M/f)", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("w2-m1-ret-map-refinement-ok", "(def f () -> (map (> (len result) 0)) (map \"k\" 1)) (map-get (f) \"k\")", 1n, xaeMakeEnvCt()))
                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("w2-m1-ret-map-refinement-enforced", "(def f () -> (map (> (len result) 0)) (map)) (f)", xaeMakeEnvCt()))
                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m2-nontop-type-in-def", "(def f () (type Bad i64) 1) (f)", "Unbound symbol: type", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m2-nontop-type-in-let", "(let ((x 1)) (type Bad i64) x)", "Unbound symbol: type", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertErrMsg("w2-m2-nontop-type-in-mod-def", "(module M (export f) (def f () (type Bad i64) 1)) (import M) (M/f)", "Unbound symbol: type", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertRun("w2-m2-def-and-shadow-type-ok", "(type Score i64)\n       (def type ((x Score)) -> Score (+ x 1))\n       (def f () -> (list i64)\n         (list (type 10)\n               (->> 10 type)\n               (let ((type (lambda (a b) (+ a b)))) (type 10 20))))\n       (f)", [11n, 11n, 30n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertRun("w2-m2-mod-def-type-ok", "(module M\n         (export type call-t)\n         (def type ((x i64)) -> i64 (+ x 1))\n         (def call-t () -> i64 (type 10)))\n       (import M)\n       (+ (M/call-t) (M/type 20))", 32n, xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertErrMsg("w2-m2-progn-struct-type-collision", "(progn (struct Foo (x i64)) (type Foo str)) 1", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("w2-m2-progn-top-type-ok", "(progn (type Score i64) (let (((x Score) 42)) x))", 42n, xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErrMsg("w2-m3-cond-def-clause-type", "(let ((def t)) (cond (def (let (((y UnknownType) 1)) y))))", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-m3-qq-vec-unquote-type", "`#(,(let (((y UnknownType) 1)) y))", "Type error:", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                  ? (
                                                                                                                                                                                                                                                                                                                                    al_truthy(xaeAssertRun("w2-m3-qq-vec-generic-tparam-ok", "(def (f a) ((x a)) `#(,(let (((y a) x)) y))) (f 7)", [7n], xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                      ? (
                                                                                                                                                                                                                                                                                                                                        al_truthy(xaeAssertRun("w2-l1-ret-pred-f64-le-ge", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f64>= (a b) (or (f64> a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 1) (f64 2))) '(1))\n       (def g () -> (list (f64>= (f64 2) (f64 1))) '(2))\n       (list (car (f)) (car (g)))", [1n, 2n], xaeMakeEnvCt()))
                                                                                                                                                                                                                                                                                                                                          ? (
                                                                                                                                                                                                                                                                                                                                            al_truthy(xaeAssertErr("w2-l1-ret-pred-f64-le-enforced", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 3) (f64 2))) '(1))\n       (f)", xaeMakeEnvCt()))
                                                                                                                                                                                                                                                                                                                                              ? (
                                                                                                                                                                                                                                                                                                                                                al_truthy(xaeAssertErrMsg("w2-alias-exp-blowup-budget", "(type (D0 a) (pair a a))\n       (type (D1 a) (D0 (D0 a)))\n       (type (D2 a) (D1 (D1 a)))\n       (type (D3 a) (D2 (D2 a)))\n       (type (D4 a) (D3 (D3 a)))\n       (type (D5 a) (D4 (D4 a)))\n       (def f ((x (D5 i64))) x)\n       1", "Type error: type alias expansion limit exceeded", xaeMakeEnv()))
                                                                                                                                                                                                                                                                                                                                                  ? xaeAssertRun("thread-compound-head-macro-parity", "(defmacro add10 (x) `(+ ,x 10))\n       (defmacro get-adder (k) `(lambda (x) (+ ,k x)))\n       (list\n         (->> 1 ((lambda (a b) (add10 (+ a b))) (add10 2)))\n         (->> 10 ((get-adder 5))))", [23n, 15n], xaeMakeEnv())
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
}

/** Runs the list of self-test suite names, tallying passes and failures and printing the aggregate summary. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRunAllSuites(suites: XaeStrList, passed: XaeStrList, failed: XaeStrList): bigint {
  if ((suites === null)) {
    if ((failed === null)) {
      print(("xa_eval_ext self-test PASS (15/15 suites: " + stringJoin(reverse(passed), ", ") + ")"));
      return 0n;
    } else {
      print(("xa_eval_ext self-test FAIL (failed: " + stringJoin(reverse(failed), ", ") + ")"));
      return 1n;
    }
  } else {
    const nm = head(suites);
    const ok = xaeRunSuiteByName(nm);
    if (al_truthy(ok)) {
      return xaeRunAllSuites(tail(suites), cons(nm, passed), failed);
    } else {
      return xaeRunAllSuites(tail(suites), passed, cons(nm, failed));
    }
  }
}

/** Runs all 15 built-in reference-evaluator verification suites for CLI --self-test. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeRunSelfTest(): bigint {
  return xaeRunAllSuites([
    "vec",
    "mv",
    "fx",
    "case",
    "pmap",
    "bytes",
    "str",
    "vis",
    "jit",
    "actor",
    "dist",
    "sys",
    "v2",
    "sprint234",
    "parity"
  ], null, null);
}

/** Parse flags once so a path or argument that spells --check-contracts stays data. */
export function xaeCliParse(argv: XaeStrList, mode: unknown, evalFile: unknown, callFn: unknown, argsStr: unknown, rawFlag: boolean, evalExpr: unknown, distArgs: unknown, contracts: boolean): readonly unknown[] {
  if ((argv === null)) {
    return [mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts];
  } else {
    const a = head(argv);
    const rem = tail(argv);
    if (al_equal(a, "--")) {
      return [mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts];
    } else if ((al_equal(a, "--gc-size") || al_equal(a, "--gc-thresh"))) {
      if (pairp(rem)) {
        return xaeCliParse(tail(rem), mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts);
      } else {
        return [sym("err"), ("Missing value for " + a)];
      }
    } else if ((al_equal(a, "--gc-stats") || al_equal(a, "--profile"))) {
      return xaeCliParse(rem, mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts);
    } else if (al_equal(a, "--check-contracts")) {
      return xaeCliParse(rem, mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, true);
    } else if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return [sym("help")];
    } else if (al_equal(a, "--self-test")) {
      return xaeCliParse(rem, sym("self-test"), evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts);
    } else if (al_equal(a, "--raw")) {
      return xaeCliParse(rem, mode, evalFile, callFn, argsStr, true, evalExpr, distArgs, contracts);
    } else if (al_equal(a, "--eval-file")) {
      if (pairp(rem)) {
        return xaeCliParse(tail(rem), sym("eval-file"), head(rem), callFn, argsStr, rawFlag, evalExpr, distArgs, contracts);
      } else {
        return [sym("err"), "Missing path for --eval-file"];
      }
    } else if (al_equal(a, "--call")) {
      if (pairp(rem)) {
        return xaeCliParse(tail(rem), mode, evalFile, head(rem), argsStr, rawFlag, evalExpr, distArgs, contracts);
      } else {
        return [sym("err"), "Missing fn for --call"];
      }
    } else if (al_equal(a, "--args")) {
      if (pairp(rem)) {
        return xaeCliParse(tail(rem), mode, evalFile, callFn, head(rem), rawFlag, evalExpr, distArgs, contracts);
      } else {
        return [sym("err"), "Missing sexp for --args"];
      }
    } else if (al_equal(a, "--eval")) {
      if (pairp(rem)) {
        return xaeCliParse(tail(rem), sym("eval-expr"), evalFile, callFn, argsStr, rawFlag, head(rem), distArgs, contracts);
      } else {
        return [sym("err"), "Missing expr for --eval"];
      }
    } else if (al_equal(a, "--dist-node2")) {
      if ((pairp(rem) && pairp(tail(rem)) && pairp(tail(tail(rem))))) {
        return xaeCliParse(tail(tail(tail(rem))), sym("dist-node2"), evalFile, callFn, argsStr, rawFlag, evalExpr, [head(rem), head(tail(rem)), nth(2n, rem)], contracts);
      } else {
        return [sym("err"), "Missing args for --dist-node2"];
      }
    } else {
      return [sym("err"), ("Unknown CLI option: " + a)];
    }
  }
}

/** Prints an evaluation result either raw (for strings under --raw) or formatted via xae-format-sexp. */
/** @caps !io */
export function xaePrintResult(val: unknown, rawFlag: unknown): unknown {
  if ((al_truthy(rawFlag) && stringp(val))) {
    return print(val);
  } else {
    return print(xaeFormatSexp(val));
  }
}

/** Loads and evaluates a source file from disk, optionally invoking --call with parsed --args, and returns a process exit code. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeCliEvalFile(path: unknown, callFn: unknown, argsStr: unknown, rawFlag: unknown, contracts: boolean): unknown {
  if ((sysStat(path) === null)) {
    print("Error: file not found:", path);
    return 1n;
  } else {
    const src = readFile(path);
    const env = (al_truthy(contracts) ? xaeMakeEnvCt() : xaeMakeEnv());
    const [loadOk, loadVal, env1] = xaeTryRunEx(src, env);
    if ((!al_truthy(loadOk))) {
      print("LispError:", loadVal);
      return 1n;
    } else if ((callFn === null)) {
      xaePrintResult(loadVal, rawFlag);
      return 0n;
    } else {
      const parsedA = ((argsStr === null) ? cons(true, null) : xaeTryParseArgs(argsStr));
      if ((!al_truthy(head(parsedA)))) {
        print("LispError:", tail(parsedA));
        return 1n;
      } else {
        const callR = xaeTryCall(env1, callFn, tail(parsedA));
        if ((!al_truthy(head(callR)))) {
          print("LispError:", tail(callR));
          return 1n;
        } else {
          xaePrintResult(tail(callR), rawFlag);
          return 0n;
        }
      }
    }
  }
}

/** Evaluates an inline --eval expression string (honoring --check-contracts and --raw) and returns a process exit code. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeCliEvalExpr(src: unknown, rawFlag: unknown, contracts: boolean): unknown {
  const env = (al_truthy(contracts) ? xaeMakeEnvCt() : xaeMakeEnv());
  const r = xaeTryRun(src, env);
  if (al_truthy(head(r))) {
    xaePrintResult(tail(r), rawFlag);
    return 0n;
  } else {
    print("LispError:", tail(r));
    return 1n;
  }
}

/** Returns the canonical CLI usage line for alien-eval. */
export function xaeUsageLine(): string {
  return "Usage: alien-eval --self-test | --eval-file <path> [--call <fn>] [--args <sexp>] [--raw] [--check-contracts] | --eval <expr> [--raw] [--check-contracts] | --help";
}

/** Standalone CLI entry point for alien-eval dispatching self-test, file/expr evaluation, distributed test worker, and help. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaCliMain(): unknown {
  const cfg = xaeCliParse(tail(sysArgv()), null, null, null, null, null, null, null, null);
  const mode = al_at(cfg, 0n);
  if (al_eq(mode, sym("self-test"))) {
    return xaeRunSelfTest();
  } else if (al_eq(mode, sym("eval-file"))) {
    return xaeCliEvalFile(al_at(cfg, 1n), al_at(cfg, 2n), al_at(cfg, 3n), al_at(cfg, 4n), al_at(cfg, 7n));
  } else if (al_eq(mode, sym("eval-expr"))) {
    return xaeCliEvalExpr(al_at(cfg, 5n), al_at(cfg, 4n), al_at(cfg, 7n));
  } else if (al_eq(mode, sym("dist-node2"))) {
    const da = al_at(cfg, 6n);
    return xaeRunDistNode2(nth(0n, da), nth(1n, da), nth(2n, da));
  } else if (al_eq(mode, sym("err"))) {
    print("Error:", al_at(cfg, 1n));
    return 1n;
  } else if (al_eq(mode, sym("help"))) {
    print(xaeUsageLine());
    return 0n;
  } else {
    print(xaeUsageLine());
    return 1n;
  }
}

