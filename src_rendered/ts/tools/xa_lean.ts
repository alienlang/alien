// [Alien pure view (ts) | 857 fns, 0 structs | 60 effectful]
// effects: sys-exec=6, spawn=1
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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

/** Hygienic Result short-circuiting binders for (cons t val) / (cons nil err) */
// macro
export function xalLetOk(bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok"), tail(bnds), ...body]]]];
  }
}

/** Short-circuiting Result binder that maps the first error through err-fn before aborting. */
// macro
export function xalLetOkOr(errFn: unknown, bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [errFn, [sym("cdr"), sym("res#")]], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok-or"), errFn, tail(bnds), ...body]]]];
  }
}

/** Short-circuiting Result binder that collapses any error pair into nil for optional parsers. */
// macro
export function xalLetOkNil(bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], null, [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xal-let-ok-nil"), tail(bnds), ...body]]]];
  }
}

/**
 * Discovered pure macros (via alien-fmt --discover-macros)
 * Checks whether an AST/IR node pair starts with the given tag symbol.
 */
// macro
export function xalnTagP(node: unknown, tag: unknown): unknown {
  return [sym("eq"), [sym("car"), node], tag];
}

/** Emits a typed Lean binary-operator application when both operands match expected scalar types. */
// macro
export function xalnEmitBinop(e0: unknown, e1: unknown, t0: unknown, t1: unknown, retTy: unknown, pfx: unknown): unknown {
  return [sym("let*"), [[sym("v0#"), e0], [sym("v1#"), e1]], [sym("if"), [sym("and"), [sym("not"), [sym("null"), sym("v0#")]], [sym("not"), [sym("null"), sym("v1#")]], [sym("xaln-tag-p"), sym("v0#"), t0], [sym("xaln-tag-p"), sym("v1#"), t1]], [sym("cons"), retTy, [sym("cat"), pfx, [sym("cdr"), sym("v0#")], " ", [sym("cdr"), sym("v1#")], ")"]], null]];
}

/** Type aliases for common Alien-to-Lean extractor container, result, and predicate shapes. */
export type XalStrList = readonly string[];

export type XalSymList = readonly string[];

export type XalStrMap = ReadonlyMap<string, string>;

export type XalStrSet = ReadonlyMap<string, boolean>;

export type XalSymSet = ReadonlyMap<string, boolean>;

export type XalSymUSet = ReadonlyMap<string, boolean>;

export type XalSymIntUMap = ReadonlyMap<string, bigint>;

export type XalSymAnyUMap = ReadonlyMap<string, unknown>;

export type XalSymListUMap = ReadonlyMap<string, readonly string[]>;

export type XalStrPair = [string, string];

export type XalResPair = [boolean, unknown];

export type XalRes<A> = [boolean, A];

export type XalPred<A> = ((a0: A) => boolean);

/** Discards an error message and returns the empty failure sentinel (nil . nil). */
export function xalFailCons(_msg: unknown): [boolean, unknown] {
  return cons(null, null);
}

/** Packs an extraction failure message into a 3-slot result vector for callers expecting a triple. */
export function xalFailVec3(msg: string): readonly unknown[] {
  return [null, msg, null];
}

/** Writes a string to stdout, stripping a trailing newline because Alien's print appends one. */
/** @caps !io */
export function xalWriteStdout(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/** Writes diagnostics to stderr when /dev/stderr exists, falling back to stdout otherwise. */
/** @caps (!io !fs) */
export function xalWriteStderr(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((!(sysStat("/dev/stderr") === null))) {
    if ((al_at(s, -1n) === 10n)) {
      return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
    } else {
      return printErr(s);
    }
  } else {
    return xalWriteStdout(s);
  }
}

/** Prints a prefixed alien-lean error diagnostic to stderr and returns the specified exit status. */
/** @caps (!io !fs) */
export function xalErrCode(msg: string, code: bigint): bigint {
  xalWriteStderr(("alien-lean: error: " + msg + "\n"));
  return code;
}

/** Prints a prefixed alien-lean error diagnostic to stderr and returns exit code 1. */
/** @caps (!io !fs) */
export function xalErr(msg: string): bigint {
  return xalErrCode(msg, 1n);
}

/** Returns the smaller of two fixnums. */
export function xalMin2(a: bigint, b: bigint): bigint {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Tail-recursively prepends a reversed list onto a tail list without stack growth. */
export function xalRevAppend<A>(rxs: readonly A[], tail_2: readonly A[]): readonly A[] {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xalRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Concatenates two lists in linear time using tail-recursive reversal. */
export function xalAppendFast<A>(xs: readonly A[], ys: readonly A[]): readonly A[] {
  return xalRevAppend(reverse(xs), ys);
}

/** Tail-recursively checks that every element of a list satisfies a predicate function. */
export function xalListAllP<A>(pred: XalPred<A>, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xalListAllP(pred, tail(xs));
  } else {
    return null;
  }
}

/** Tail-recursively maps a function over a list into a reversed accumulator. */
export function xalListMapRev<A, B>(f: ((a0: A) => B), xs: readonly A[], acc: readonly B[]): readonly B[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalListMapRev(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Maps a pure function over a list in linear time preserving element order. */
export function xalListMap<A, B>(f: ((a0: A) => B), xs: readonly A[]): readonly B[] {
  return xalListMapRev(f, xs, null);
}

/** Tail-recursively counts elements of a proper list, returning -1 if an improper tail is encountered. */
export function xalProperListLenLoop(xs: unknown, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xalProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Returns the length of a proper list, or -1 for dotted/non-list values. */
export function xalProperListLen(xs: unknown): bigint {
  return xalProperListLenLoop(xs, 0n);
}

/** Tests whether a value is a nil-terminated proper list. */
export function xalProperListP(xs: unknown): boolean {
  return al_bool((xalProperListLen(xs) >= 0n));
}

/** Validates that a value is a proper list whose elements are all symbols (e.g. law binder lists). */
export function xalAllSymbolsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && symbolp(head(xs)))) {
    return xalAllSymbolsP(tail(xs));
  } else {
    return null;
  }
}

/** Checks the 5-element syntactic shape of law/bidi-law/verify-theorem forms before purity checking. */
export function xalLawFormValidP(f: unknown): unknown {
  return (
    (xalProperListLen(f) === 5n)
      ? (
        symbolp(head(tail(f)))
          ? (
            (!(head(tail(f)) === null))
              ? ((!(al_eq(head(tail(f)), true))) ? xalAllSymbolsP(nth(2n, f)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Builds a uniform error result for syntactically invalid law or verify-theorem declarations. */
export function xalMalformedLaw(f: unknown): unknown {
  return cons(null, ("Malformed " + String(head(f)) + ": expected (name (vars...) lhs rhs)"));
}

/** Computes non-negative elapsed milliseconds since a monotonic nanosecond timestamp. */
/** @caps !io */
export function xalMsSince(t0: unknown): unknown {
  const dt = (sysTimeNs() - t0);
  if ((dt < 0n)) {
    return 0n;
  } else {
    return al_div(dt, 1000000n);
  }
}

/** Formats a nanosecond duration as rounded milliseconds with one decimal digit for CLI timing logs. */
export function xalFormatMs(dtNs: unknown): unknown {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Checks via sys-stat that a path exists and is not a directory. */
/** @caps !fs-ro */
export function xalRegularFileP(path: string): boolean {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(al_truthy(nth(3n, st))))));
}

/** Checks that a path is a regular file with any POSIX execute permission bit (0o111) set. */
/** @caps !fs-ro */
export function xalExecutableP(path: string): boolean {
  const st = sysStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Scans backwards to strip trailing ASCII space, tab, CR, and LF bytes from a string. */
export function xalTrimWsRight(s: string, i: bigint): string {
  if ((i <= 0n)) {
    return "";
  } else {
    const c = al_at(s, al_wrap((i - 1n)));
    if (((c === 32n) || (c === 10n) || (c === 13n) || (c === 9n))) {
      return xalTrimWsRight(s, al_wrap((i - 1n)));
    } else {
      return al_sub(s, 0n, i);
    }
  }
}

/** Trims trailing ASCII whitespace from a string. */
export function xalTrimRight(s: string): string {
  return xalTrimWsRight(s, al_len(s));
}

/** Tail-recursively counts newline bytes in a string using fast byte-search scans. */
export function xalCountLinesLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
  const hit = bytesFindByte(s, i, 10n);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xalCountLinesLoop(s, al_wrap((hit + 1n)), n, al_wrap((acc + 1n)));
  }
}

/** Counts display lines in emitted Lean source, counting a non-newline-terminated final line. */
export function xalCountLines(s: string): bigint {
  const n = al_len(s);
  if ((n === 0n)) {
    return 0n;
  } else {
    const nls = xalCountLinesLoop(s, 0n, n, 0n);
    if ((al_at(s, al_wrap((n - 1n))) === 10n)) {
      return nls;
    } else {
      return al_wrap((nls + 1n));
    }
  }
}

/** Reports whether a string contains a literal byte substring. */
export function xalStrContainsP(hay: string, needle: string): boolean {
  return al_bool((stringFind(hay, needle, 0n) >= 0n));
}

/** Reports whether a string starts with a given literal byte prefix. */
export function xalStrStartsWithP(s: string, pfx: string): boolean {
  return stringEqAt(s, 0n, pfx);
}

/** Joins Lean source fragments in one allocation without building an interleaved list. */
export function xalJoin(items: XalStrList, sep: string): string {
  return stringJoin(items, sep);
}

/** Walks a vector backwards to construct its element list in original order. */
export function xalVecToListLoop<A>(v: readonly A[], i: bigint, acc: readonly A[]): readonly A[] {
  if ((i < 0n)) {
    return acc;
  } else {
    return xalVecToListLoop(v, al_wrap((i - 1n)), cons(al_at(v, i), acc));
  }
}

/** Converts a vector into a proper list for uniform AST traversal. */
export function xalVecToList<A>(v: readonly A[]): readonly A[] {
  return xalVecToListLoop(v, al_wrap((al_len(v) - 1n)), null);
}

/**
 * Source reader.  The extractor MUST read a program exactly as the compiler does, so it uses the builtin `parse-lisp`
 * (the compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, dotted tails,
 * ASCII case folding of symbols) instead of a private re-implementation; a re-implementation drifted (it did not know
 * `|"|`, so `(quote |"|)` read as two atoms and a one-argument `eq` was extracted).  Guarded parsing uses pure `try-parse-lisp`.
 * f64 values have no faithful Lean model (a Lean Float is not the runtime's IEEE double under every operation and the
 * printed form is only opaque), so a float literal anywhere in a program -- code or quoted data -- is rejected here
 * rather than modelled as exact.  (`|1.5|` is a symbol, not a float literal, and is accepted.)
 * Checks that every byte in a string slice is an ASCII decimal digit.
 */
export function xalAllDigits(s: string, idx: bigint, n: bigint): boolean {
  if ((idx >= n)) {
    return true;
  } else {
    const cc = al_at(s, idx);
    if (((cc < 48n) || (cc > 57n))) {
      return null;
    } else {
      return xalAllDigits(s, al_wrap((idx + 1n)), n);
    }
  }
}

/** Recognizes signed or unsigned base-10 integer spellings to distinguish exact ints from floats. */
export function xalIsIntStr(s: string): boolean {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else {
    const c0 = al_at(s, 0n);
    if (((c0 === 45n) && (n > 1n))) {
      return xalAllDigits(s, 1n, n);
    } else {
      return xalAllDigits(s, 0n, n);
    }
  }
}

/** Iteratively walks parsed S-expressions and vectors to detect any unmodelled f64 literal. */
export function xalHasF64P(stk: readonly unknown[]): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rest = tail(stk);
    if (f64p(x)) {
      return true;
    } else if (pairp(x)) {
      return xalHasF64P(cons(head(x), cons(tail(x), rest)));
    } else if (vecp(x)) {
      return xalHasF64P(xalRevAppend(reverse(xalVecToList(x)), rest));
    } else {
      return xalHasF64P(rest);
    }
  }
}

/** Parses Alien source via the compiler's own parse-lisp reader and fails closed on any f64 literal. */
export function xalParseLisp(src: string): XalResPair {
  const forms = parseLisp(src);
  if (al_truthy(xalHasF64P([forms]))) {
    return cons(
      null,
      "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
    );
  } else {
    return cons(true, forms);
  }
}

/** Parses Alien source with pure `try-parse-lisp`, returning `(t . forms)` or `(nil . msg)` without `!try`. */
export function xalParseLispGuarded(src: string): XalResPair {
  const r = tryParseLisp(src);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return cons(null, ("parse error: " + String(al_at(r, 1n))));
  } else if (al_truthy(xalHasF64P([al_at(r, 1n)]))) {
    return cons(
      null,
      "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
    );
  } else {
    return cons(true, al_at(r, 1n));
  }
}

/** Pushes right-hand-side expressions of let-style bindings onto a traversal worklist. */
export function xalPushBindVals(binds: unknown, stk: unknown): unknown {
  if ((binds === null)) {
    return stk;
  } else {
    const b = head(binds);
    if ((pairp(b) && pairp(tail(b)))) {
      return xalPushBindVals(tail(binds), cons(head(tail(b)), stk));
    } else {
      return xalPushBindVals(tail(binds), stk);
    }
  }
}

/** Pushes all test and body expressions from cond clauses onto a traversal worklist. */
export function xalPushCondClauses(clauses: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return stk;
  } else {
    const cl = head(clauses);
    if (pairp(cl)) {
      return xalPushCondClauses(tail(clauses), xalRevAppend(cl, stk));
    } else {
      return xalPushCondClauses(tail(clauses), stk);
    }
  }
}

/** Recognizes the case-insensitive :when guard keyword inside match clauses. */
export function xalWhenKwP(x: unknown): unknown {
  return (symbolp(x) && al_equal(stringDowncase(String(x)), ":when"));
}

/** Returns (vec ok pat has-guard guard body-list) */
export function xalSplitMatchClause(cl: unknown): unknown {
  if (((!pairp(cl)) || (!al_truthy(xalProperListP(cl))))) {
    return [null, null, null, null, null];
  } else {
    const pat = head(cl);
    const rest = tail(cl);
    if ((pairp(rest) && al_truthy(xalWhenKwP(head(rest))))) {
      if ((pairp(tail(rest)) && pairp(tail(tail(rest))))) {
        return [true, pat, true, nth(1n, rest), tail(tail(rest))];
      } else {
        return [null, null, null, null, null];
      }
    } else {
      return [true, pat, null, true, rest];
    }
  }
}

/** Pushes body expressions of case clauses (skipping datum key lists) onto a traversal worklist. */
export function xalPushCaseClauses(clauses: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return stk;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && pairp(tail(cl)))) {
      return xalPushCaseClauses(tail(clauses), xalRevAppend(tail(cl), stk));
    } else {
      return xalPushCaseClauses(tail(clauses), stk);
    }
  }
}

/** Validates match clause structure and pushes each arm's optional :when guard and body onto the stack. */
export function xalPushMatchClauses(clauses: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return cons(true, stk);
  } else {
    const sr = xalSplitMatchClause(head(clauses));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, null);
    } else {
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body = al_at(sr, 4n);
      const __th_1 = (al_truthy(hasg) ? cons(guard, stk) : stk);
      const __th_2 = xalRevAppend(body, __th_1);
      return xalPushMatchClauses(tail(clauses), __th_2);
    }
  }
}

/** Identifies stateful, I/O, actor, FFI, JIT, or unmodelled float-vector primitives forbidden in pure code. */
export function xalImpureOpP(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const raw = stringDowncase(String(sym_2));
    const s = (
      ((al_len(raw) > 7n) && al_equal(al_sub(raw, 0n, 7n), "__xa_b_"))
        ? al_sub(raw, 7n, al_len(raw))
        : raw
    );
    return (
      al_equal(s, "defvar") ||
      (
        al_equal(s, "setq") ||
        (
          al_equal(s, "while") ||
          (
            al_equal(s, "print") ||
            (
              al_equal(s, "print-err") ||
              (
                al_equal(s, "write-stdout") ||
                (
                  al_equal(s, "read-file") ||
                  (
                    al_equal(s, "write-file") ||
                    (
                      al_equal(s, "append-file") ||
                      (
                        al_equal(s, "bytes-write-file") ||
                        (
                          al_equal(s, "bytes-patch-u32") ||
                          (
                            al_equal(s, "read-line") ||
                            (
                              al_equal(s, "mmap-file") ||
                              (
                                al_equal(s, "cli-args") ||
                                (
                                  al_equal(s, "spawn") ||
                                  (
                                    al_equal(s, "pmap") ||
                                    (
                                      al_equal(s, "pmap-vec") ||
                                      (
                                        al_equal(s, "pfold") ||
                                        (
                                          al_equal(s, "future") ||
                                          (
                                            al_equal(s, "force") ||
                                            (
                                              al_equal(s, "futurep") ||
                                              (
                                                al_equal(s, "self") ||
                                                (
                                                  al_equal(s, "send") ||
                                                  (
                                                    al_equal(s, "recv") ||
                                                    (
                                                      al_equal(s, "recv-timeout") ||
                                                      (
                                                        al_equal(s, "monitor") ||
                                                        (
                                                          al_equal(s, "make-pid") ||
                                                          (
                                                            al_equal(s, "xa-write-elf-raw") ||
                                                            (
                                                              al_equal(s, "xa-try") ||
                                                              (
                                                                al_equal(s, "error") ||
                                                                (
                                                                  al_equal(s, "return-val") ||
                                                                  (
                                                                    al_equal(s, "catch-return") ||
                                                                    (
                                                                      al_equal(s, "apply") ||
                                                                      (
                                                                        al_equal(s, "funcall") ||
                                                                        (
                                                                          al_equal(s, "sys-argv") ||
                                                                          (
                                                                            al_equal(s, "sys-stat") ||
                                                                            (
                                                                              al_equal(s, "sys-lstat") ||
                                                                              (
                                                                                al_equal(s, "sys-readlink") ||
                                                                                (
                                                                                  al_equal(s, "sys-getcwd") ||
                                                                                  (
                                                                                    al_equal(s, "sys-mkdir") ||
                                                                                    (
                                                                                      al_equal(s, "sys-rename") ||
                                                                                      (
                                                                                        al_equal(s, "sys-unlink") ||
                                                                                        (
                                                                                          al_equal(s, "sys-time-ns") ||
                                                                                          (
                                                                                            al_equal(s, "sys-readdir") ||
                                                                                            (
                                                                                              al_equal(s, "sys-exec") ||
                                                                                              (
                                                                                                al_equal(s, "proc-spawn") ||
                                                                                                (
                                                                                                  al_equal(s, "proc-write") ||
                                                                                                  (
                                                                                                    al_equal(s, "proc-read-line") ||
                                                                                                    (
                                                                                                      al_equal(s, "proc-wait") ||
                                                                                                      (
                                                                                                        al_equal(s, "unix-listen") ||
                                                                                                        (
                                                                                                          al_equal(s, "unix-accept") ||
                                                                                                          (
                                                                                                            al_equal(s, "unix-connect") ||
                                                                                                            (
                                                                                                              al_equal(s, "unix-read-line") ||
                                                                                                              (
                                                                                                                al_equal(s, "unix-read-line-bounded") ||
                                                                                                                (
                                                                                                                  al_equal(s, "unix-write") ||
                                                                                                                  (
                                                                                                                    al_equal(s, "unix-write-bounded") ||
                                                                                                                    (
                                                                                                                      al_equal(s, "unix-close") ||
                                                                                                                      (
                                                                                                                        al_equal(s, "node-listen") ||
                                                                                                                        (
                                                                                                                          al_equal(s, "node-connect") ||
                                                                                                                          (
                                                                                                                            al_equal(s, "xa-jit-call") ||
                                                                                                                            (
                                                                                                                              al_equal(s, "xa-jit-sandbox") ||
                                                                                                                              (
                                                                                                                                al_equal(s, "xa-jit-sandbox-stats") ||
                                                                                                                                (
                                                                                                                                  al_equal(s, "xa-jit-sandbox-isolated") ||
                                                                                                                                  (
                                                                                                                                    al_equal(s, "f64-vec-make") ||
                                                                                                                                    (
                                                                                                                                      al_equal(s, "f64-vec-from-list") ||
                                                                                                                                      (
                                                                                                                                        al_equal(s, "f64-vec-len") ||
                                                                                                                                        (
                                                                                                                                          al_equal(s, "f64-vec-ref") ||
                                                                                                                                          (
                                                                                                                                            al_equal(s, "f64-vec-set") ||
                                                                                                                                            (
                                                                                                                                              al_equal(s, "f64-vec-add") ||
                                                                                                                                              (
                                                                                                                                                al_equal(s, "f64-vec-mul") ||
                                                                                                                                                (
                                                                                                                                                  al_equal(s, "f64-vec-scale") ||
                                                                                                                                                  (
                                                                                                                                                    al_equal(s, "f64-vec-axpy") ||
                                                                                                                                                    (
                                                                                                                                                      al_equal(s, "f64-vec-dot") ||
                                                                                                                                                      (al_equal(s, "f64-vec-sum") || (al_equal(s, "f32-vec-dot") || al_equal(s, "f32-vec-sum")))
                                                                                                                                                    )
                                                                                                                                                  )
                                                                                                                                                )
                                                                                                                                              )
                                                                                                                                            )
                                                                                                                                          )
                                                                                                                                        )
                                                                                                                                      )
                                                                                                                                    )
                                                                                                                                  )
                                                                                                                                )
                                                                                                                              )
                                                                                                                            )
                                                                                                                          )
                                                                                                                        )
                                                                                                                      )
                                                                                                                    )
                                                                                                                  )
                                                                                                                )
                                                                                                              )
                                                                                                            )
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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

/** Recognizes pure core special forms accepted by the Lean extractor. */
export function xalPureSpecialP(op: unknown): unknown {
  switch (op) {
    case sym("quote"):
    {
      return true;
    }
    case sym("if"):
    {
      return true;
    }
    case sym("let"):
    {
      return true;
    }
    case sym("par-let"):
    {
      return true;
    }
    case sym("let*"):
    {
      return true;
    }
    case sym("mv-let"):
    {
      return true;
    }
    case sym("bind"):
    {
      return true;
    }
    case sym("values"):
    {
      return true;
    }
    case sym("progn"):
    {
      return true;
    }
    case sym("with-arena"):
    {
      return true;
    }
    case sym("and"):
    {
      return true;
    }
    case sym("or"):
    {
      return true;
    }
    case sym("cond"):
    {
      return true;
    }
    case sym("case"):
    {
      return true;
    }
    case sym("match"):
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
 * Builtin argument-count ranges, mirrored from the compiler (xa-builtin-info / xa-builtin-arity-range in
 * src/xa_comp_analysis.aln): (min . max), max -1 = unbounded; nil = not checked here (+ * list append vec cat
 * string-append and map accept any count).
 */
export function xalBuiltinArityRange(op: unknown): unknown {
  switch (op) {
    case sym("/"):
    case sym("mod"):
    case sym("fx+"):
    case sym("fx*"):
    case sym("fx/"):
    case sym("fxmod"):
    case sym("fxand"):
    case sym("fxor"):
    case sym("fxxor"):
    case sym("fxshl"):
    case sym("fxshr"):
    case sym("<"):
    case sym(">"):
    case sym("<="):
    case sym(">="):
    case sym("="):
    case sym("fx<"):
    case sym("fx>"):
    case sym("fx<="):
    case sym("fx>="):
    case sym("fx="):
    case sym("eq"):
    case sym("equal"):
    case sym("cons"):
    case sym("nth"):
    case sym("assoc"):
    case sym("member"):
    case sym("vec-ref"):
    case sym("i64-vec-make"):
    case sym("i64-vec-ref"):
    case sym("f32-vec-make"):
    case sym("f32-vec-ref"):
    case sym("f32-vec-add"):
    case sym("f32-vec-scale"):
    case sym("i32-vec-make"):
    case sym("i32-vec-ref"):
    case sym("i32-vec-add"):
    case sym("i32-vec-dot"):
    case sym("u8-vec-make"):
    case sym("u8-vec-ref"):
    case sym("map-get"):
    case sym("map-has"):
    case sym("map-del"):
    case sym("get"):
    case sym("has"):
    case sym("del"):
    case sym("char-code-at"):
    case sym("byte"):
    case sym("at"):
    case sym("list-head-or"):
    {
      return cons(2n, 2n);
    }
    case sym("car"):
    case sym("cdr"):
    case sym("cadr"):
    case sym("cddr"):
    case sym("caar"):
    case sym("cdar"):
    case sym("reverse"):
    case sym("length"):
    case sym("null"):
    case sym("not"):
    case sym("pairp"):
    case sym("numberp"):
    case sym("symbolp"):
    case sym("stringp"):
    case sym("vecp"):
    case sym("mapp"):
    case sym("i64-vecp"):
    case sym("f64-vecp"):
    case sym("f32-vecp"):
    case sym("i32-vecp"):
    case sym("u8-vecp"):
    case sym("vec-len"):
    case sym("i64-vec-from-list"):
    case sym("i64-vec-len"):
    case sym("i64-vec-sum"):
    case sym("f32-vec-from-list"):
    case sym("f32-vec-len"):
    case sym("i32-vec-from-list"):
    case sym("i32-vec-len"):
    case sym("i32-vec-sum"):
    case sym("u8-vec-from-list"):
    case sym("u8-vec-len"):
    case sym("u8-vec-sum"):
    case sym("map-len"):
    case sym("string-length"):
    case sym("symbol-to-string"):
    case sym("string-to-symbol"):
    case sym("sym"):
    case sym("number-to-string"):
    case sym("str"):
    case sym("string-to-number"):
    case sym("int"):
    case sym("len"):
    {
      return cons(1n, 1n);
    }
    case sym("vec-set"):
    case sym("i64-vec-set"):
    case sym("f32-vec-set"):
    case sym("i32-vec-set"):
    case sym("u8-vec-set"):
    case sym("u8-vec-find"):
    case sym("map-put"):
    case sym("put"):
    case sym("substring"):
    case sym("sub"):
    case sym("map-get-or"):
    case sym("get-or"):
    case sym("vec-get-or"):
    {
      return cons(3n, 3n);
    }
    case sym("make-map"):
    {
      return cons(0n, 0n);
    }
    case sym("-"):
    {
      return cons(1n, -1n);
    }
    case sym("fx-"):
    {
      return cons(1n, 2n);
    }
    default:
    {
      return null;
    }
  }
}

/** Formats a compiler-compatible arity mismatch diagnostic from a builtin's (min . max) range. */
export function xalArityErrorText(name: string, rng: [bigint, bigint], argc: bigint): string {
  return ("Arity mismatch: " + name + " expects " + ((head(rng) === tail(rng)) ? (String(head(rng)) + ((head(rng) === 1n) ? " argument" : " arguments")) : ((tail(rng) < 0n) ? ("at least " + String(head(rng)) + ((head(rng) === 1n) ? " argument" : " arguments")) : (String(head(rng)) + " to " + String(tail(rng)) + " arguments"))) + ", got " + String(argc));
}

/** nil when the call is fine (or not a checked builtin), else the compiler's error text */
export function xalBuiltinArityProblem(hd: unknown, args: unknown): unknown {
  const rng = xalBuiltinArityRange(hd);
  if ((rng === null)) {
    return null;
  } else {
    const n = xalProperListLen(args);
    if (((n >= head(rng)) && ((tail(rng) < 0n) || (n <= tail(rng))))) {
      return null;
    } else {
      return xalArityErrorText(String(hd), rng, n);
    }
  }
}

/** Whitelists every pure Alien builtin that has a faithful definition in the Lean AVal prelude. */
export function xalPureBuiltinP(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return true;
    }
    case sym("-"):
    {
      return true;
    }
    case sym("*"):
    {
      return true;
    }
    case sym("/"):
    {
      return true;
    }
    case sym("mod"):
    {
      return true;
    }
    case sym("fx+"):
    {
      return true;
    }
    case sym("fx-"):
    {
      return true;
    }
    case sym("fx*"):
    {
      return true;
    }
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    case sym("fxand"):
    {
      return true;
    }
    case sym("fxor"):
    {
      return true;
    }
    case sym("fxxor"):
    {
      return true;
    }
    case sym("fxshl"):
    {
      return true;
    }
    case sym("fxshr"):
    {
      return true;
    }
    case sym("<"):
    {
      return true;
    }
    case sym(">"):
    {
      return true;
    }
    case sym("<="):
    {
      return true;
    }
    case sym(">="):
    {
      return true;
    }
    case sym("="):
    {
      return true;
    }
    case sym("fx<"):
    {
      return true;
    }
    case sym("fx>"):
    {
      return true;
    }
    case sym("fx<="):
    {
      return true;
    }
    case sym("fx>="):
    {
      return true;
    }
    case sym("fx="):
    {
      return true;
    }
    case sym("eq"):
    {
      return true;
    }
    case sym("equal"):
    {
      return true;
    }
    case sym("cons"):
    {
      return true;
    }
    case sym("car"):
    {
      return true;
    }
    case sym("cdr"):
    {
      return true;
    }
    case sym("cadr"):
    {
      return true;
    }
    case sym("cddr"):
    {
      return true;
    }
    case sym("caar"):
    {
      return true;
    }
    case sym("cdar"):
    {
      return true;
    }
    case sym("list"):
    {
      return true;
    }
    case sym("append"):
    {
      return true;
    }
    case sym("reverse"):
    {
      return true;
    }
    case sym("length"):
    {
      return true;
    }
    case sym("nth"):
    {
      return true;
    }
    case sym("assoc"):
    {
      return true;
    }
    case sym("member"):
    {
      return true;
    }
    case sym("list-head-or"):
    {
      return true;
    }
    case sym("null"):
    {
      return true;
    }
    case sym("not"):
    {
      return true;
    }
    case sym("pairp"):
    {
      return true;
    }
    case sym("numberp"):
    {
      return true;
    }
    case sym("symbolp"):
    {
      return true;
    }
    case sym("stringp"):
    {
      return true;
    }
    case sym("vecp"):
    {
      return true;
    }
    case sym("mapp"):
    {
      return true;
    }
    case sym("i64-vecp"):
    {
      return true;
    }
    case sym("f64-vecp"):
    {
      return true;
    }
    case sym("f32-vecp"):
    {
      return true;
    }
    case sym("i32-vecp"):
    {
      return true;
    }
    case sym("u8-vecp"):
    {
      return true;
    }
    case sym("vec"):
    {
      return true;
    }
    case sym("vec-ref"):
    {
      return true;
    }
    case sym("vec-set"):
    {
      return true;
    }
    case sym("vec-len"):
    {
      return true;
    }
    case sym("vec-get-or"):
    {
      return true;
    }
    case sym("i64-vec-make"):
    {
      return true;
    }
    case sym("i64-vec-from-list"):
    {
      return true;
    }
    case sym("i64-vec-len"):
    {
      return true;
    }
    case sym("i64-vec-ref"):
    {
      return true;
    }
    case sym("i64-vec-set"):
    {
      return true;
    }
    case sym("i64-vec-sum"):
    {
      return true;
    }
    case sym("f32-vec-make"):
    {
      return true;
    }
    case sym("f32-vec-from-list"):
    {
      return true;
    }
    case sym("f32-vec-len"):
    {
      return true;
    }
    case sym("f32-vec-ref"):
    {
      return true;
    }
    case sym("f32-vec-set"):
    {
      return true;
    }
    case sym("f32-vec-add"):
    {
      return true;
    }
    case sym("f32-vec-scale"):
    {
      return true;
    }
    case sym("i32-vec-make"):
    {
      return true;
    }
    case sym("i32-vec-from-list"):
    {
      return true;
    }
    case sym("i32-vec-len"):
    {
      return true;
    }
    case sym("i32-vec-ref"):
    {
      return true;
    }
    case sym("i32-vec-set"):
    {
      return true;
    }
    case sym("i32-vec-add"):
    {
      return true;
    }
    case sym("i32-vec-dot"):
    {
      return true;
    }
    case sym("i32-vec-sum"):
    {
      return true;
    }
    case sym("u8-vec-make"):
    {
      return true;
    }
    case sym("u8-vec-from-list"):
    {
      return true;
    }
    case sym("u8-vec-len"):
    {
      return true;
    }
    case sym("u8-vec-ref"):
    {
      return true;
    }
    case sym("u8-vec-set"):
    {
      return true;
    }
    case sym("u8-vec-find"):
    {
      return true;
    }
    case sym("u8-vec-sum"):
    {
      return true;
    }
    case sym("make-map"):
    {
      return true;
    }
    case sym("map"):
    {
      return true;
    }
    case sym("map-get"):
    {
      return true;
    }
    case sym("map-get-or"):
    {
      return true;
    }
    case sym("map-put"):
    {
      return true;
    }
    case sym("map-has"):
    {
      return true;
    }
    case sym("map-del"):
    {
      return true;
    }
    case sym("map-len"):
    {
      return true;
    }
    case sym("get"):
    {
      return true;
    }
    case sym("get-or"):
    {
      return true;
    }
    case sym("put"):
    {
      return true;
    }
    case sym("has"):
    {
      return true;
    }
    case sym("del"):
    {
      return true;
    }
    case sym("string-length"):
    {
      return true;
    }
    case sym("string-append"):
    {
      return true;
    }
    case sym("cat"):
    {
      return true;
    }
    case sym("substring"):
    {
      return true;
    }
    case sym("sub"):
    {
      return true;
    }
    case sym("char-code-at"):
    {
      return true;
    }
    case sym("byte"):
    {
      return true;
    }
    case sym("symbol-to-string"):
    {
      return true;
    }
    case sym("string-to-symbol"):
    {
      return true;
    }
    case sym("sym"):
    {
      return true;
    }
    case sym("number-to-string"):
    {
      return true;
    }
    case sym("str"):
    {
      return true;
    }
    case sym("string-to-number"):
    {
      return true;
    }
    case sym("int"):
    {
      return true;
    }
    case sym("len"):
    {
      return true;
    }
    case sym("at"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Parses a let binding target (either bare sym or typed (sym type)) while rejecting nil/t rebinding. */
export function xalLetLhsParts(lhs: unknown): unknown {
  if ((symbolp(lhs) && (!(lhs === null)) && (!(al_eq(lhs, true))))) {
    return cons(lhs, null);
  } else if ((pairp(lhs) &&
    (xalProperListLen(lhs) === 2n) &&
    symbolp(head(lhs)) &&
    (!(head(lhs) === null)) &&
    (!(al_truthy(xalnTagP(lhs, true)))))) {
    return cons(head(lhs), head(tail(lhs)));
  } else {
    return null;
  }
}

/** Extracts the bound variable symbol from a possibly type-annotated let binding target. */
export function xalLetLhsSym(lhs: unknown): unknown {
  const lp = xalLetLhsParts(lhs);
  if ((lp === null)) {
    return null;
  } else {
    return head(lp);
  }
}

/** Rejects duplicate binding names (case-insensitively) within parallel let/par-let headers. */
export function xalLetBindsNoDupP(binds: unknown, seen: unknown): unknown {
  if ((binds === null)) {
    return true;
  } else {
    const b = head(binds);
    const vs = ((pairp(b) && (xalProperListLen(b) === 2n)) ? xalLetLhsSym(head(b)) : null);
    if ((vs === null)) {
      return null;
    } else {
      const key = stringDowncase(String(vs));
      if (seen.has(key)) {
        return null;
      } else {
        return xalLetBindsNoDupP(tail(binds), mapPut(seen, key, true));
      }
    }
  }
}

/** Validates the shape and optional type annotations of all bindings in a let/let* /par-let form. */
export function xalValidLetBindsP(binds: unknown, tmap: unknown): unknown {
  if ((binds === null)) {
    return true;
  } else if ((!pairp(binds))) {
    return null;
  } else {
    const b = head(binds);
    if ((pairp(b) && (xalProperListLen(b) === 2n))) {
      const lp = xalLetLhsParts(head(b));
      if (((!(lp === null)) && ((tail(lp) === null) || al_truthy(xalTypeExprP(tail(lp), tmap))))) {
        return xalValidLetBindsP(tail(binds), tmap);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Ensures every clause in a cond form is a non-empty proper list. */
export function xalValidClausesP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else if ((!pairp(clauses))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)))) {
      return xalValidClausesP(tail(clauses));
    } else {
      return null;
    }
  }
}

/** Records a bindable symbol in the lexical-scope map while ignoring nil and t constants. */
export function xalPureAddSym(s: unknown, bnd: XalSymSet): XalSymSet {
  if ((symbolp(s) && (!(s === null)) && (!(al_eq(s, true))))) {
    return mapPut(bnd, s, true);
  } else {
    return bnd;
  }
}

/** Inserts a list of parameter or binder symbols into the purity checker's lexical environment. */
export function xalPureAddSyms(syms: readonly unknown[], bnd: XalSymSet): XalSymSet {
  if ((syms === null)) {
    return bnd;
  } else {
    return xalPureAddSyms(tail(syms), xalPureAddSym(head(syms), bnd));
  }
}

/** Extends the lexical environment with pattern variables from a list of match sub-patterns. */
export function xalPureAddPatVarsList(pats: unknown, bnd: unknown, vmap: unknown): unknown {
  if ((pats === null)) {
    return bnd;
  } else {
    return xalPureAddPatVarsList(tail(pats), xalPureAddPatVars(head(pats), bnd, vmap), vmap);
  }
}

/**
 * Adds variables bound by a match pattern (excluding wildcards, quotes, and nullary data ctors) to scope; patterns
 * are pre-normalized by `xal-mnorm-pat`, so any `else` left in a pattern is an ordinary binder.
 */
export function xalPureAddPatVars(pat: unknown, bnd: unknown, vmap: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return bnd;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) ||
      ((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return bnd;
    } else {
      return mapPut(bnd, pat, true);
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    if ((al_truthy(xalnTagP(pat, sym("quote"))) || al_eq(head(pat), sym("__xa_vec_lit")))) {
      return bnd;
    } else {
      return xalPureAddPatVarsList(tail(pat), bnd, vmap);
    }
  } else {
    return bnd;
  }
}

/** Pushes a list of expressions paired with a shared lexical environment onto the purity worklist. */
export function xalPurePush(exprs: unknown, bnd: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else {
    return xalPurePush(tail(exprs), bnd, cons(cons(head(exprs), bnd), stk));
  }
}

/**
 * The native comparator first checks object identity and raises on deep trees.
 * A bounded query with only exact scalar leaves is independent of either case.
 * Store a size bound in lexical bindings. Ordinary bindings carry the symbol t.
 * Sums bounded structural sizes across compound key constructor arguments, aborting if budget runs out.
 */
export function xalKeyPartsSize(args: unknown, bnd: unknown, budget: unknown): unknown {
  if ((args === null)) {
    return 0n;
  } else if (((budget <= 0n) || (!pairp(args)))) {
    return null;
  } else {
    const n = xalKeySize(head(args), bnd, budget);
    if ((n === null)) {
      return null;
    } else {
      const rest = xalKeyPartsSize(tail(args), bnd, al_wrap((budget - n)));
      if ((rest === null)) {
        return null;
      } else {
        return al_wrap((n + rest));
      }
    }
  }
}

/** Bounds the structural size of a map/member/assoc key expression to guarantee identity-independent equality. */
export function xalKeySize(expr: unknown, bnd: unknown, budget: unknown): unknown {
  if ((budget <= 0n)) {
    return null;
  } else if (((expr === null) || al_eq(expr, true) || stringp(expr))) {
    return 1n;
  } else if (numberp(expr)) {
    if (al_truthy(xalIsIntStr(String(expr)))) {
      return 1n;
    } else {
      return null;
    }
  } else if (symbolp(expr)) {
    const n = bnd.get(expr);
    if ((numberp(n) && (n <= budget))) {
      return n;
    } else {
      return null;
    }
  } else if ((!pairp(expr))) {
    return null;
  } else if ((al_truthy(xalnTagP(expr, sym("quote"))) &&
    (xalProperListLen(expr) === 2n) &&
    (symbolp(head(tail(expr))) || stringp(head(tail(expr))) || (head(tail(expr)) === null)))) {
    return 1n;
  } else if (((!bnd.has(head(expr))) &&
    al_truthy(member(head(expr), [sym("map"), sym("vec"), sym("list"), sym("cons")])))) {
    const n = xalKeyPartsSize(tail(expr), bnd, al_wrap((budget - 1n)));
    if ((n === null)) {
      return null;
    } else {
      return al_wrap((n + 1n));
    }
  } else {
    return null;
  }
}

/** Verifies that every key position in a (map k v ...) literal satisfies the bounded scalar-leaf key check. */
export function xalMapLiteralKeysOk(args: unknown, bnd: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    return (
      pairp(args)
        ? (
          pairp(tail(args))
            ? (
              al_truthy(xalKeySize(head(args), bnd, 64n))
                ? xalMapLiteralKeysOk(tail(tail(args)), bnd)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Enforces bounded, identity-independent keys on map, member, and assoc calls so Lean and runtime agree. */
export function xalVerifiedKeysP(expr: unknown, bnd: unknown): unknown {
  const hd = head(expr);
  if (al_eq(hd, sym("map"))) {
    return xalMapLiteralKeysOk(tail(expr), bnd);
  } else if (al_truthy(member(
    hd,
    [
      sym("get"),
      sym("map-get"),
      sym("get-or"),
      sym("map-get-or"),
      sym("put"),
      sym("map-put"),
      sym("has"),
      sym("map-has"),
      sym("del"),
      sym("map-del")
    ]
  ))) {
    return (pairp(tail(tail(expr))) ? xalKeySize(nth(2n, expr), bnd, 64n) : null);
  } else if (al_truthy(member(hd, [sym("member"), sym("assoc")]))) {
    return (pairp(tail(expr)) ? xalKeySize(head(tail(expr)), bnd, 64n) : null);
  } else {
    return true;
  }
}

/** Refines a lexical variable's key size to 1 in the then-branch of (symbolp x) or (stringp x) guards. */
export function xalKeyRefineThen(test: unknown, bnd: unknown): unknown {
  if ((pairp(test) &&
    (xalProperListLen(test) === 2n) &&
    al_truthy(member(head(test), [sym("symbolp"), sym("stringp")])) &&
    (!bnd.has(head(test))) &&
    symbolp(head(tail(test))) &&
    bnd.has(head(tail(test))))) {
    return mapPut(bnd, head(tail(test)), 1n);
  } else {
    return bnd;
  }
}

/** Queues let/let* initializer expressions and propagates bounded key sizes into the body scope. */
export function xalPurePushLetLoop(binds: unknown, evalBnd: unknown, bodyBnd: unknown, seqP: unknown, rvals: unknown): unknown {
  if ((binds === null)) {
    return cons(rvals, bodyBnd);
  } else {
    const b = head(binds);
    const vsym = xalLetLhsSym(head(b));
    const rvals1 = cons(cons(head(tail(b)), evalBnd), rvals);
    const size = xalKeySize(head(tail(b)), evalBnd, 64n);
    const bodyBnd1 = (
      (symbolp(vsym) && (!(vsym === null)) && (!(al_eq(vsym, true))))
        ? mapPut(bodyBnd, vsym, (al_truthy(size) ? size : true))
        : bodyBnd
    );
    return xalPurePushLetLoop(tail(binds), (al_truthy(seqP) ? bodyBnd1 : evalBnd), bodyBnd1, seqP, rvals1);
  }
}

/** Schedules let/let* /par-let initializers and body forms in evaluation order for the purity verifier. */
export function xalPurePushLet(binds: unknown, body: unknown, bnd: unknown, seqP: unknown, rem: unknown): unknown {
  const lr = xalPurePushLetLoop(binds, bnd, bnd, seqP, null);
  const rvals = head(lr);
  const bodyBnd = tail(lr);
  const stk1 = xalPurePush(reverse(body), bodyBnd, rem);
  return xalRevAppend(rvals, stk1);
}

/** Pushes reversed cond clauses onto the purity stack so clauses are checked left-to-right. */
export function xalPurePushCondClausesRev(rclauses: unknown, bnd: unknown, stk: unknown): unknown {
  if ((rclauses === null)) {
    return stk;
  } else {
    const cl = head(rclauses);
    return xalPurePushCondClausesRev(tail(rclauses), bnd, (pairp(cl) ? xalPurePush(reverse(cl), bnd, stk) : stk));
  }
}

/** Pushes reversed case clause bodies onto the purity stack without treating key datums as expressions. */
export function xalPurePushCaseClausesRev(rclauses: unknown, bnd: unknown, stk: unknown): unknown {
  if ((rclauses === null)) {
    return stk;
  } else {
    const cl = head(rclauses);
    return xalPurePushCaseClausesRev(tail(rclauses), bnd, ((pairp(cl) && pairp(tail(cl))) ? xalPurePush(reverse(tail(cl)), bnd, stk) : stk));
  }
}

/** Validates reversed match arms and queues each arm's :when guard and body under its pattern bindings. */
export function xalPurePushMatchClausesRev(rclauses: unknown, bnd: unknown, vmap: unknown, stk: unknown): unknown {
  if ((rclauses === null)) {
    return cons(true, stk);
  } else {
    const sr = xalSplitMatchClause(head(rclauses));
    if ((al_at(sr, 0n) === null)) {
      return cons(null, null);
    } else {
      const armBnd = xalPureAddPatVars(al_at(sr, 1n), bnd, vmap);
      const stk1 = xalPurePush(reverse(al_at(sr, 4n)), armBnd, stk);
      const stk2 = (al_truthy(al_at(sr, 2n)) ? cons(cons(al_at(sr, 3n), armBnd), stk1) : stk1);
      return xalPurePushMatchClausesRev(tail(rclauses), bnd, vmap, stk2);
    }
  }
}

/** Tail-recursive static purity, arity, key-safety, and model-coverage verifier over an expression worklist. */
export function xalCheckExprPureLoop(stk: unknown, ctx: unknown, allowed: unknown, effects: unknown, vmap: unknown, tmap: unknown): unknown {
  if ((stk === null)) {
    return cons(true, null);
  } else {
    const item = head(stk);
    const expr = head(item);
    const bnd = tail(item);
    const rem = tail(stk);
    if (vecp(expr)) {
      return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap);
    } else if ((!pairp(expr))) {
      if (((!symbolp(expr)) || (expr === null) || al_eq(expr, true) || bnd.has(expr))) {
        return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap);
      } else if (((!(vmap === null)) && vmap.has(expr) && (al_at(vmap.get(expr), 2n) === null))) {
        return cons(
          null,
          ("Lean verify error: bare nullary constructor " + String(expr) + " is a function value at runtime (write (" + String(expr) + ") to construct it)")
        );
      } else if ((al_truthy(xalImpureOpP(expr)) || ((!(effects === null)) && effects.has(expr)))) {
        return cons(null, ("Lean verify error: effectful op/function cannot be used as value: " + String(expr)));
      } else if (al_truthy(xalPureSpecialP(expr))) {
        return cons(null, ("Lean verify error: special form cannot be used as value: " + String(expr)));
      } else if (((((!(allowed === null)) && allowed.has(expr)) || al_truthy(xalPureBuiltinP(expr))) &&
        (!((!(vmap === null)) && vmap.has(expr) && (al_at(vmap.get(expr), 2n) === null))))) {
        return cons(null, ("Lean verify error: first-class function value is unsupported: " + String(expr)));
      } else if (al_truthy(xalKnownTypeSymP(expr))) {
        return cons(
          null,
          ("Lean verify error: unbound variable " + String(expr) + " in " + ctx + " (a type name used as a value, e.g. a return type written after the parameter list; the compiler rejects it with Unbound variable)")
        );
      } else {
        return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap);
      }
    } else {
      const hd = head(expr);
      if ((!symbolp(hd))) {
        return cons(null, ("purity violation in " + ctx + ": non-symbol call head"));
      } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
        return xalCheckExprPureLoop(rem, ctx, allowed, effects, vmap, tmap);
      } else if (al_truthy(xalImpureOpP(hd))) {
        return cons(null, ("purity violation in " + ctx + ": forbidden impure form (" + String(hd) + " ...)"));
      } else if ((al_eq(hd, sym("if")) && (xalProperListLen(expr) === 4n))) {
        const test = head(tail(expr));
        return xalCheckExprPureLoop(cons(
          cons(test, bnd),
          cons(cons(nth(2n, expr), xalKeyRefineThen(test, bnd)), cons(cons(nth(3n, expr), bnd), rem))
        ), ctx, allowed, effects, vmap, tmap);
      } else if ((al_eq(hd, sym("map")) &&
        (bnd.has(sym("make-map")) ||
          bnd.has(sym("map-put")) ||
          ((!(effects === null)) && effects.has(sym("make-map"))) ||
          ((!(effects === null)) && effects.has(sym("map-put")))))) {
        return cons(null, ("Lean verify error: shadowed map constructor in " + ctx));
      } else if ((!(al_truthy(xalVerifiedKeysP(expr, bnd))))) {
        return cons(
          null,
          ("Lean verify error: unbounded or identity-sensitive key in " + ctx + " (" + String(hd) + ")")
        );
      } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*")))) {
        if ((al_truthy(xalProperListP(expr)) &&
          (xalProperListLen(expr) >= 3n) &&
          al_truthy(xalValidLetBindsP(head(tail(expr)), tmap)) &&
          (al_eq(hd, sym("let*")) || al_truthy(xalLetBindsNoDupP(head(tail(expr)), new Map()))))) {
          return xalCheckExprPureLoop(xalPurePushLet(head(tail(expr)), tail(tail(expr)), bnd, al_eq(hd, sym("let*")), rem), ctx, allowed, effects, vmap, tmap);
        } else {
          return cons(null, ("purity violation in " + ctx + ": malformed or duplicate " + String(hd) + " bindings"));
        }
      } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind")))) {
        if ((al_truthy(xalProperListP(expr)) &&
          (xalProperListLen(expr) >= 4n) &&
          al_truthy(xalProperListP(head(tail(expr)))) &&
          al_truthy(xalAllSymbolsP(head(tail(expr)))) &&
          (!(al_truthy(member(null, head(tail(expr)))))) &&
          (!(al_truthy(member(true, head(tail(expr)))))))) {
          const prod = nth(2n, expr);
          const bodyBnd = xalPureAddSyms(head(tail(expr)), bnd);
          const stk1 = xalPurePush(reverse(tail(tail(tail(expr)))), bodyBnd, rem);
          const stk2 = (
            (pairp(prod) && al_truthy(xalnTagP(prod, sym("values"))) && al_truthy(xalProperListP(prod)))
              ? xalPurePush(reverse(tail(prod)), bnd, stk1)
              : cons(cons(prod, bnd), stk1)
          );
          return xalCheckExprPureLoop(stk2, ctx, allowed, effects, vmap, tmap);
        } else {
          return cons(null, ("purity violation in " + ctx + ": malformed " + String(hd) + " form"));
        }
      } else if ((al_eq(hd, sym("values")) && (!(xalProperListLen(tail(expr)) === 1n)))) {
        return cons(
          null,
          ("unsupported in verified model in " + ctx + ": (values ...) with " + String(xalProperListLen(tail(expr))) + " value(s) is only modelled as the direct producer of bind/mv-let (the runtime returns only the first value in every other context)")
        );
      } else if (al_eq(hd, sym("cond"))) {
        if ((al_truthy(xalProperListP(expr)) && al_truthy(xalValidClausesP(tail(expr))))) {
          return xalCheckExprPureLoop(xalPurePushCondClausesRev(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap);
        } else {
          return cons(null, ("purity violation in " + ctx + ": malformed cond clauses"));
        }
      } else if (al_eq(hd, sym("case"))) {
        if ((al_truthy(xalProperListP(expr)) &&
          (xalProperListLen(expr) >= 2n) &&
          al_truthy(xalValidCaseClausesP(tail(tail(expr)), null)))) {
          const scrut = head(tail(expr));
          const stk1 = xalPurePushCaseClausesRev(reverse(tail(tail(expr))), bnd, rem);
          return xalCheckExprPureLoop(cons(cons(scrut, bnd), stk1), ctx, allowed, effects, vmap, tmap);
        } else {
          return cons(null, ("purity violation in " + ctx + ": malformed case form"));
        }
      } else if (al_eq(hd, sym("match"))) {
        if ((al_truthy(xalProperListP(expr)) &&
          (xalProperListLen(expr) >= 2n) &&
          al_truthy(xalProperListP(tail(tail(expr)))))) {
          const scrut = head(tail(expr));
          const mr = xalPurePushMatchClausesRev(reverse(tail(tail(expr))), bnd, vmap, rem);
          if ((head(mr) === null)) {
            return cons(null, ("purity violation in " + ctx + ": malformed match clause (check :when guard and body)"));
          } else {
            return xalCheckExprPureLoop(cons(cons(scrut, bnd), tail(mr)), ctx, allowed, effects, vmap, tmap);
          }
        } else {
          return cons(null, ("purity violation in " + ctx + ": malformed match form"));
        }
      } else if (((!(effects === null)) && effects.has(hd))) {
        return cons(
          null,
          ("purity violation in " + ctx + ": pure code cannot call effectful function " + String(hd) + " (" + effects.get(hd) + ")")
        );
      } else if ((al_truthy(xalProperListP(tail(expr))) &&
        al_truthy(xalPureBuiltinP(hd)) &&
        (!bnd.has(hd)) &&
        (!((!(allowed === null)) && allowed.has(hd))) &&
        al_truthy(xalBuiltinArityProblem(hd, tail(expr))))) {
        return cons(null, xalBuiltinArityProblem(hd, tail(expr)));
      } else if ((al_truthy(xalPureSpecialP(hd)) ||
        al_truthy(xalPureBuiltinP(hd)) ||
        ((!(allowed === null)) && allowed.has(hd)))) {
        if (al_truthy(xalProperListP(tail(expr)))) {
          return xalCheckExprPureLoop(xalPurePush(reverse(tail(expr)), bnd, rem), ctx, allowed, effects, vmap, tmap);
        } else {
          return cons(null, ("purity violation in " + ctx + ": improper call form (" + String(hd) + " ...)"));
        }
      } else {
        return cons(null, ("purity violation in " + ctx + ": disallowed or unmodeled op (" + String(hd) + " ...)"));
      }
    }
  }
}

/** Lists collection type names that permit Alien's linear-ownership '!' prefix (e.g. !map, !vec). */
export function xalBangBaseP(s: unknown): unknown {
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

/** Lowercases a type name and strips a valid leading linear-ownership '!' sigil. */
export function xalUnbangTypeStr(sym_2: unknown): unknown {
  const s = stringDowncase((symbolp(sym_2) ? String(sym_2) : sym_2));
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    const base = al_sub(s, 1n, al_len(s));
    if (al_truthy(xalBangBaseP(base))) {
      return base;
    } else {
      return s;
    }
  } else {
    return s;
  }
}

/** Recognizes built-in Alien type keywords (scalars, vectors, maps, lists, pairs, pids). */
export function xalKnownTypeSymP(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = xalUnbangTypeStr(sym_2);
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
                                                    al_equal(s, "val") ||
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
    );
  }
}

/**
 * Typed-i64 guards of the AVal model (see the SOUNDNESS POLICY): the runtime checks every typed i64 parameter and
 * every `-> i64` return against the 61-bit fixnum range (type error for a non-integer, "i64 overflow" outside it).
 * Tests whether a type annotation denotes a 61-bit fixnum-checked integer (i64, int, or fixnum).
 */
export function xalI64TypeP(ty: unknown): unknown {
  if (((ty === null) || (!symbolp(ty)))) {
    return null;
  } else {
    const s = xalUnbangTypeStr(ty);
    return (al_equal(s, "i64") || (al_equal(s, "int") || al_equal(s, "fixnum")));
  }
}

/** Collects Lean `aIn61` guard conjuncts for every typed i64 parameter of a function. */
export function xalI64ParamConds(params: unknown, ptypes: unknown, acc: unknown): unknown {
  if (((params === null) || (!pairp(ptypes)))) {
    return reverse(acc);
  } else {
    return xalI64ParamConds(tail(params), tail(ptypes), (al_truthy(xalI64TypeP(head(ptypes))) ? cons(("aIn61 " + xalLeanVar(head(params))), acc) : acc));
  }
}

/** Wraps an emitted AVal function body with `aIn61` parameter checks and `aRet61` return check when typed i64. */
export function xalFnI64Guard(d: unknown, bstr: unknown): unknown {
  const conds = xalI64ParamConds(al_at(d, 1n), al_at(d, 3n), null);
  const body = (al_truthy(xalI64TypeP(al_at(d, 4n))) ? ("(aRet61 " + bstr + ")") : bstr);
  if ((conds === null)) {
    return body;
  } else {
    return ("(aGuard (" + xalJoin(conds, " && ") + ") " + body + ")");
  }
}

/**
 * Field guards of a constructor: raw (all-i64) structs accept the full 64-bit range, every other typed i64 field the 61-bit range.
 * Detects all-i64 ('raw') structs whose fields allow full signed 64-bit integers instead of 61-bit fixnums.
 */
export function xalAllI64TypesP(ftypes: readonly unknown[]): boolean {
  return xalListAllP(((ty) => {
    return xalI64TypeP(ty);
  }), ftypes);
}

/** Builds `aIn61` or `aIn64` guard predicates for all i64-typed fields of a struct or data constructor. */
export function xalFieldConds(ftypes: readonly unknown[], names: XalStrList, guardFn: string, acc: XalStrList): XalStrList {
  if (((names === null) || (!pairp(ftypes)))) {
    return reverse(acc);
  } else {
    return xalFieldConds(tail(ftypes), tail(names), guardFn, (al_truthy(xalI64TypeP(head(ftypes))) ? cons((guardFn + " " + head(names)), acc) : acc));
  }
}

/** data-constructor application: bind the already-emitted arguments so the guard and the value share one evaluation. */
export function xalDataCtorWrap(tag: string, ftypes: readonly unknown[], es: XalStrList): string {
  const names = xalDataCtorNames(xalProperListLen(es), 1n, null);
  const conds = xalFieldConds(ftypes, names, "aIn61", null);
  const elems = cons(("AVal.err " + xalLeanStr(tag)), names);
  const vecs = ("AVal.vec [" + xalJoin(elems, ", ") + "]");
  const inner = ((conds === null) ? vecs : ("aGuard (" + xalJoin(conds, " && ") + ") (" + vecs + ")"));
  return ("(" + xalDataCtorLets(names, es) + inner + ")");
}

/** Generates temporary Lean let-binder names (__xg1, __xg2, ...) to evaluate constructor args once. */
export function xalDataCtorNames(n: bigint, i: bigint, acc: XalStrList): XalStrList {
  if ((i > n)) {
    return reverse(acc);
  } else {
    return xalDataCtorNames(n, al_wrap((i + 1n)), cons(("__xg" + String(i)), acc));
  }
}

/** Formats chained Lean `let __xgN := expr;` bindings preceding a guarded data constructor vector. */
export function xalDataCtorLets(names: XalStrList, es: XalStrList): string {
  if ((names === null)) {
    return "";
  } else {
    return ("let " + head(names) + " := " + head(es) + "; " + xalDataCtorLets(tail(names), tail(es)));
  }
}

/** Tail-recursively parses bare, typed (x ty), and refined (x ty pred) parameter declarations. */
export function xalParseParamListLoop(ps: unknown, names: unknown, types: unknown, hasT: unknown, preqs: unknown): unknown {
  if ((ps === null)) {
    return cons(true, [reverse(names), reverse(types), hasT, reverse(preqs)]);
  } else if ((!pairp(ps))) {
    return cons(null, null);
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xalParseParamListLoop(tail(ps), cons(p, names), cons(null, types), hasT, preqs);
    } else if ((pairp(p) && (xalProperListLen(p) === 2n) && symbolp(head(p)) && (!(head(p) === null)))) {
      return xalParseParamListLoop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), true, preqs);
    } else if ((pairp(p) && (xalProperListLen(p) === 3n) && symbolp(head(p)) && (!(head(p) === null)))) {
      return xalParseParamListLoop(tail(ps), cons(head(p), names), cons(head(tail(p)), types), true, cons(nth(2n, p), preqs));
    } else {
      return cons(null, null);
    }
  }
}

/** Parses a function/struct/variant parameter list into names, type annotations, typed-flag, and preconditions. */
export function xalParseParamList(ps: unknown): unknown {
  return xalParseParamListLoop(ps, null, null, null, null);
}

/** Recognizes the `->` return-type delimiter symbol in function headers. */
export function xalArrowSymP(x: unknown): unknown {
  return (symbolp(x) && al_equal(String(x), "->"));
}

/** Checks whether a form is a symbol starting with `!`, identifying capability annotations. */
export function xalSymBangP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = String(x);
        return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Validates a normalized capability name against Alien's supported effect capabilities. */
export function xalCapNameValidP(low: unknown): unknown {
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

/** Tests whether a header token is a single `!cap` symbol or a `(!cap1 !cap2 ...)` capability list. */
export function xalCapFormP(c0: unknown): unknown {
  return al_or(xalSymBangP(c0), () => (pairp(c0) ? xalSymBangP(head(c0)) : null));
}

/** Parses and validates one `!cap` annotation, rejecting the deprecated `!pure` annotation. */
export function xalParseOneCap(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return cons(null, ("Unknown capability annotation: " + String(sym_2)));
  } else {
    const raw = String(sym_2);
    if (((al_len(raw) < 2n) || (!(al_at(raw, 0n) === 33n)))) {
      return cons(null, ("Unknown capability annotation: " + raw));
    } else {
      const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
      if (al_equal(low, "pure")) {
        return cons(null, "Capability error: functions are pure by default; !pure is removed");
      } else if (al_truthy(xalCapNameValidP(low))) {
        return cons(true, low);
      } else {
        return cons(null, ("Unknown capability annotation: " + raw));
      }
    }
  }
}

/** Validates every capability in a parenthesized capability list and formats the normalized spec string. */
export function xalParseCapListLoop(xs: unknown, hasother: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    if ((hasother === null)) {
      return cons(null, "Unknown capability annotation: empty capability list");
    } else {
      return cons(true, [sym("effect"), null, bytesConcat(reverse(cons(")", acc)))]);
    }
  } else if ((!pairp(xs))) {
    return cons(null, "Unknown capability annotation: invalid capability list");
  } else {
    return xalLetOk(pr(xalParseOneCap(head(xs)))(), (() => {
      const sep = ((tail(acc) === null) ? "" : " ");
      const nacc = cons(String(head(xs)), cons(sep, acc));
      return xalParseCapListLoop(tail(xs), true, nacc);
    })());
  }
}

/** Returns (vec cap-mode cap-err cap-spec) */
export function xalParseFnCapSpec(c0: unknown): unknown {
  if (symbolp(c0)) {
    const pr = xalParseOneCap(c0);
    if ((head(pr) === null)) {
      return [sym("effect"), tail(pr), String(c0)];
    } else {
      return [sym("effect"), null, String(c0)];
    }
  } else if ((pairp(c0) && al_truthy(xalProperListP(c0)))) {
    const res = xalParseCapListLoop(c0, null, ["("]);
    if ((head(res) === null)) {
      return [sym("effect"), tail(res), ""];
    } else {
      return tail(res);
    }
  } else {
    return [sym("effect"), "Unknown capability annotation: invalid capability spec", ""];
  }
}

/** Validates that every element of a type-argument list is a well-formed Alien type expression. */
export function xalTypeExprListP(xs: unknown, tmap: unknown, allowBang: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xalTypeExprPWith(head(xs), tmap, allowBang, true)))) {
    return xalTypeExprListP(tail(xs), tmap, allowBang);
  } else {
    return null;
  }
}

/** Recognizes valid built-in, parameterized, function, and user-declared Alien type expressions with `!` and type-arg rules. */
export function xalTypeExprPWith(expr: unknown, tmap: unknown, allowBang: unknown, inArg: unknown): unknown {
  if ((expr === null)) {
    return al_bool((inArg === null));
  } else if (symbolp(expr)) {
    if ((al_eq(expr, true) || al_eq(expr, sym("_")))) {
      return al_bool((inArg === null));
    } else if (al_truthy(xalSymBangP(expr))) {
      return (al_truthy(allowBang) ? xalKnownTypeSymP(expr) : null);
    } else {
      return al_or(
        xalKnownTypeSymP(expr),
        () => (al_bool((!(tmap === null))) && (al_bool(tmap.has(expr)) && al_bool((tmap.get(expr) === 0n))))
      );
    }
  } else if ((pairp(expr) &&
    al_truthy(xalProperListP(expr)) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_truthy(xalnTagP(expr, true)))))) {
    const hd = head(expr);
    const args = tail(expr);
    const hasBang = xalSymBangP(hd);
    const s = xalUnbangTypeStr(hd);
    const n = xalProperListLen(args);
    if (al_truthy(hasBang)) {
      return (
        al_truthy(allowBang)
          ? (al_equal(s, "vec") ? ((n === 1n) ? xalTypeExprPWith(head(args), tmap, null, true) : null) : (al_equal(s, "map") ? ((n === 2n) ? xalTypeExprListP(args, tmap, null) : null) : null))
          : null
      );
    } else if ((al_equal(s, "list") || al_equal(s, "vec") || al_equal(s, "pvec"))) {
      return ((n === 1n) ? xalTypeExprPWith(head(args), tmap, null, true) : null);
    } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
      return ((n === 2n) ? xalTypeExprListP(args, tmap, null) : null);
    } else if (al_equal(s, "values")) {
      return ((n >= 1n) ? xalTypeExprListP(args, tmap, null) : null);
    } else if (al_equal(s, "struct")) {
      return (
        (n === 1n)
          ? (
            symbolp(head(args))
              ? (
                (!(head(args) === null))
                  ? ((!(al_eq(head(args), true))) ? xalTypeExprPWith(head(args), tmap, null, true) : null)
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      return (
        (n === 2n)
          ? (
            al_truthy(xalProperListP(head(args)))
              ? (
                al_truthy(xalTypeExprListP(head(args), tmap, null))
                  ? xalTypeExprPWith(head(tail(args)), tmap, null, true)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      const nt = ((tmap === null) ? 0n : al_map_get_or(tmap, hd, 0n));
      return ((nt > 0n) ? ((n === nt) ? xalTypeExprListP(args, tmap, null) : null) : null);
    }
  } else {
    return null;
  }
}

/** Recognizes valid top-level Alien type expressions (allowing top-level `!` uniqueness annotations). */
export function xalTypeExprP(expr: unknown, tmap: unknown): unknown {
  return xalTypeExprPWith(expr, tmap, true, null);
}

/** Alias delegating type-expression recognition during signature parsing. */
export function xalTypeExprHeadP(expr: unknown, tmap: unknown): unknown {
  return xalTypeExprP(expr, tmap);
}

/**
 * Tail-recursive worklist mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` occur
 * anywhere in a return-refinement candidate, call heads included (V-03: the compiler splits on any mention)?
 */
export function xalRetMentionsResultLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      if (al_equal(stringDowncase(String(expr)), "result")) {
        return true;
      } else {
        return xalRetMentionsResultLoop(rem);
      }
    } else if (pairp(expr)) {
      const hd = head(expr);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(String(hd)), "quote") || al_equal(String(hd), "__xa_vec_lit")))) {
        return xalRetMentionsResultLoop(rem);
      } else {
        return xalRetMentionsResultLoop(cons(hd, cons(tail(expr), rem)));
      }
    } else {
      return xalRetMentionsResultLoop(rem);
    }
  }
}

/** Detects whether a candidate return refinement mentions `result` (skipping quoted datums). */
export function xalRetMentionsResultP(expr: unknown): unknown {
  return xalRetMentionsResultLoop([expr]);
}

/** Checks whether a 2-element return spec's second item starts with a known refinement predicate head. */
export function xalRetPredHeadP(p0: unknown): unknown {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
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
  );
}

/** Checks whether a list of type-parameter symbols contains a given lowercased name (e.g. `"result"`). */
export function xalTparamsHasNameP(tps: unknown, name: unknown): unknown {
  if ((tps === null)) {
    return null;
  } else if (al_equal(stringDowncase(String(head(tps))), name)) {
    return true;
  } else {
    return xalTparamsHasNameP(tail(tps), name);
  }
}

/**
 * Splits a return type `(ty pred)` into base type and postcondition exactly like the compiler's return splitter
 * (xa-split-ret-refinement-tp), so a refinement the compiler checks at runtime is never read as a type (V-03).
 */
export function xalSplitRetRefinementIn(rawret: unknown, tmap: unknown, resIsTp: unknown): unknown {
  if ((pairp(rawret) && (xalProperListLen(rawret) === 2n))) {
    const t0 = head(rawret);
    const p0 = nth(1n, rawret);
    const mres = ((!al_truthy(resIsTp)) ? xalRetMentionsResultP(p0) : null);
    if ((!pairp(p0))) {
      return cons(rawret, null);
    } else if ((!symbolp(t0))) {
      return cons(t0, p0);
    } else {
      const ts = stringDowncase(String(t0));
      const nt = (((tmap === null) || (!tmap.has(t0))) ? 0n : tmap.get(t0));
      if ((al_equal(ts, "values") || al_equal(ts, "fn") || al_equal(ts, "struct"))) {
        return cons(rawret, null);
      } else if ((nt > 0n)) {
        if (((nt === 1n) && (!al_truthy(mres)) && al_truthy(xalTypeExprPWith(p0, tmap, null, true)))) {
          return cons(rawret, null);
        } else if (al_truthy(mres)) {
          return cons(t0, p0);
        } else {
          return cons(rawret, null);
        }
      } else if ((al_equal(ts, "list") || al_equal(ts, "vec") || al_equal(ts, "pvec") || al_equal(ts, "!vec"))) {
        if ((al_truthy(mres) || al_truthy(xalRetPredHeadP(p0)))) {
          return cons(t0, p0);
        } else {
          return cons(rawret, null);
        }
      } else {
        return cons(t0, p0);
      }
    }
  } else {
    return cons(rawret, null);
  }
}

/** Splits a return type `(ty pred)` when `result` is not shadowed by a generic type parameter. */
export function xalSplitRetRefinementWith(rawret: unknown, tmap: unknown): unknown {
  return xalSplitRetRefinementIn(rawret, tmap, null);
}

/** Strips leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` clauses from a function body. */
export function xalSplitContractsLoop(forms: unknown, reqsRev: unknown, ensRev: unknown, decsRev: unknown): unknown {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hd = stringDowncase(String(head(head(forms))));
    if (al_equal(hd, "requires")) {
      return xalSplitContractsLoop(tail(forms), xalRevAppend(tail(head(forms)), reqsRev), ensRev, decsRev);
    } else if (al_equal(hd, "ensures")) {
      return xalSplitContractsLoop(tail(forms), reqsRev, xalRevAppend(tail(head(forms)), ensRev), decsRev);
    } else if (al_equal(hd, "decreases")) {
      return xalSplitContractsLoop(tail(forms), reqsRev, ensRev, xalRevAppend(tail(head(forms)), decsRev));
    } else {
      return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms];
    }
  } else {
    return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms];
  }
}

/** Recognizes reserved type/declaration names forbidden as generic type parameters or type alias names. */
export function xalReservedTypeNameP(sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = xalUnbangTypeStr(sym_2);
    return al_or(
      xalKnownTypeSymP(sym_2),
      () => (
        al_equal(s, "values") ||
        (
          al_equal(s, "struct") ||
          (
            al_equal(s, "data") ||
            (al_equal(s, "type") || (al_equal(s, "module") || al_equal(s, "import")))
          )
        )
      )
    );
  }
}

/** Validates a generic type parameter symbol, rejecting constants, wildcards, capabilities, slashes, and builtin types. */
export function xalTparamSymValidP(tp: unknown): unknown {
  return (
    symbolp(tp)
      ? (
        (!(tp === null))
          ? (
            (!(al_eq(tp, true)))
              ? (
                (!(al_eq(tp, sym("_"))))
                  ? (() => {
                    const s = stringDowncase(String(tp));
                    return (
                      al_bool((al_len(s) > 0n)) &&
                      (
                        al_bool((!(al_at(s, 0n) === 33n))) &&
                        (
                          al_bool((xalLastSlashLoop(s, 0n, -1n) < 0n)) &&
                          al_bool((!al_truthy(xalReservedTypeNameP(tp))))
                        )
                      )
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
}

/** Validates a list of generic type parameters, returning `(t . tps)` or `(nil . "Type error: ...")`. */
export function xalParseTparamsChecked(tps: unknown, nstr: unknown, seen: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return cons(true, reverse(acc));
  } else if ((!pairp(tps))) {
    return cons(null, ("Type error: malformed type parameter list in " + nstr));
  } else {
    const tp = head(tps);
    if ((!al_truthy(xalTparamSymValidP(tp)))) {
      return cons(null, ("Type error: invalid type parameter " + String(tp) + " in " + nstr));
    } else {
      const low = stringDowncase(String(tp));
      if (seen.has(low)) {
        return cons(null, ("Type error: duplicate type parameter " + low + " in " + nstr));
      } else {
        return xalParseTparamsChecked(tail(tps), nstr, mapPut(seen, low, true), cons(tp, acc));
      }
    }
  }
}

/** Parses a plain `name` or generic `(name tp1 tp2 ...)` function header into `(t . (name . tparams))` or `(nil . "Type error: ...")`. */
export function xalParseDefunHeaderChecked(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))))) {
    return cons(true, cons(hdr, null));
  } else if (pairp(hdr)) {
    if ((!al_truthy(xalProperListP(hdr)))) {
      return cons(null, ("Type error: malformed function header " + formatSexp(hdr)));
    } else {
      const fn = head(hdr);
      if (((!symbolp(fn)) || (fn === null) || al_eq(fn, true))) {
        return cons(null, ("Type error: invalid function name in header " + formatSexp(hdr)));
      } else if ((tail(hdr) === null)) {
        return cons(null, ("Type error: generic function " + String(fn) + " expects at least 1 type parameter"));
      } else {
        return xalLetOk((tps(xalParseTparamsChecked(tail(hdr), String(fn), new Map(), null)))(), cons(true, cons(fn, tps)));
      }
    }
  } else {
    return cons(null, ("Type error: invalid function name " + formatSexp(hdr)));
  }
}

/** Parses a plain `Alias` or generic `(Alias tp1 tp2 ...)` type alias header, rejecting reserved/builtin names and bad tparams. */
export function xalParseTypeAliasHeaderChecked(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))) && (!(al_eq(hdr, sym("_")))))) {
    const s = stringDowncase(String(hdr));
    if (((al_len(s) === 0n) || (al_at(s, 0n) === 33n) || al_truthy(xalReservedTypeNameP(hdr)))) {
      return cons(null, ("Type error: invalid type alias name " + String(hdr)));
    } else {
      return cons(true, cons(hdr, null));
    }
  } else if (pairp(hdr)) {
    if ((!al_truthy(xalProperListP(hdr)))) {
      return cons(null, ("Type error: malformed type alias header " + formatSexp(hdr)));
    } else {
      const nm = head(hdr);
      if (((!symbolp(nm)) ||
        (nm === null) ||
        al_eq(nm, true) ||
        al_eq(nm, sym("_")) ||
        al_truthy((() => {
          const s = stringDowncase(String(nm));
          return ((al_len(s) === 0n) ? true : ((al_at(s, 0n) === 33n) ? true : xalReservedTypeNameP(nm)));
        })()))) {
        return cons(null, ("Type error: invalid type alias name " + formatSexp(nm)));
      } else if ((tail(hdr) === null)) {
        return cons(null, ("Type error: generic type alias " + String(nm) + " expects at least 1 type parameter"));
      } else {
        return xalLetOk((tps(xalParseTparamsChecked(tail(hdr), String(nm), new Map(), null)))(), cons(true, cons(nm, tps)));
      }
    }
  } else {
    return cons(null, ("Type error: invalid type alias header " + formatSexp(hdr)));
  }
}

/** Returns nil or (vec nm params body ptypes ret-ty has-t reqs ens decs cap-mode cap-err cap-spec tparams) */
export function xalParseDefunFormWith(f: unknown, tmap: unknown): unknown {
  if ((pairp(f) &&
    (al_truthy(xalnTagP(f, sym("defun"))) ||
      al_truthy(xalnTagP(f, sym("defun-local"))) ||
      al_truthy(xalnTagP(f, sym("def"))) ||
      al_truthy(xalnTagP(f, sym("def-")))) &&
    (xalProperListLen(f) >= 4n))) {
    return xalLetOkNil(hdr(xalParseDefunHeaderChecked(head(tail(f))))(info(xalParseParamList(nth(2n, f)))), (() => {
      const fnm = head(hdr);
      const tparams = tail(hdr);
      const tmap2 = ((tparams === null) ? tmap : xalTmapWithTparams(((tmap === null) ? new Map() : tmap), tparams));
      const params = al_at(info, 0n);
      const ptypes = al_at(info, 1n);
      const hasPt = al_at(info, 2n);
      const preqs = al_at(info, 3n);
      const after = tail(tail(tail(f)));
      if ((pairp(after) && al_truthy(xalArrowSymP(head(after))))) {
        if ((xalProperListLen(after) >= 3n)) {
          const rr = xalSplitRetRefinementIn(head(tail(after)), tmap2, xalTparamsHasNameP(tparams, "result"));
          const retTy = head(rr);
          const retPred = tail(rr);
          const rest1 = tail(tail(after));
          const hascap = (pairp(rest1) ? xalCapFormP(head(rest1)) : null);
          if ((al_truthy(hascap) && (tail(rest1) === null))) {
            return null;
          } else {
            const cvec = (al_truthy(hascap) ? xalParseFnCapSpec(head(rest1)) : [sym("pure"), null, ""]);
            const bforms = (al_truthy(hascap) ? tail(rest1) : rest1);
            const cinfo = xalSplitContractsLoop(bforms, null, null, null);
            const reqs = xalAppendFast(preqs, al_at(cinfo, 0n));
            const ens = ((retPred === null) ? al_at(cinfo, 1n) : cons(retPred, al_at(cinfo, 1n)));
            return [
              fnm,
              params,
              al_at(cinfo, 3n),
              ptypes,
              retTy,
              true,
              reqs,
              ens,
              al_at(cinfo, 2n),
              al_at(cvec, 0n),
              al_at(cvec, 1n),
              al_at(cvec, 2n),
              tparams
            ];
          }
        } else {
          return null;
        }
      } else {
        const hascap = (pairp(after) ? xalCapFormP(head(after)) : null);
        if ((al_truthy(hascap) && (tail(after) === null))) {
          return null;
        } else {
          const cvec = (al_truthy(hascap) ? xalParseFnCapSpec(head(after)) : [sym("pure"), null, ""]);
          const bforms = (al_truthy(hascap) ? tail(after) : after);
          const cinfo = xalSplitContractsLoop(bforms, null, null, null);
          const reqs = xalAppendFast(preqs, al_at(cinfo, 0n));
          return [
            fnm,
            params,
            al_at(cinfo, 3n),
            ptypes,
            null,
            hasPt,
            reqs,
            al_at(cinfo, 1n),
            al_at(cinfo, 2n),
            al_at(cvec, 0n),
            al_at(cvec, 1n),
            al_at(cvec, 2n),
            tparams
          ];
        }
      }
    })());
  } else {
    return null;
  }
}

/** Parses a def/defun form without a user-defined type map (builtin types only). */
export function xalParseDefunForm(f: unknown): unknown {
  return xalParseDefunFormWith(f, null);
}

/** Ensures all generic type parameters on a struct/data declaration are valid and pairwise distinct. */
export function xalCheckTparamsLoop(tps: unknown, seen: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else {
    const tp = head(tps);
    if (al_truthy(xalTparamSymValidP(tp))) {
      const low = stringDowncase(String(tp));
      if ((!seen.has(low))) {
        return xalCheckTparamsLoop(tail(tps), mapPut(seen, low, true));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Parses a struct or data header (`Name` or `(Name T1 T2 ...)`) into (type-name . type-params). */
export function xalParseTypeHeader(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)) && (!(al_eq(hdr, true))))) {
    return cons(hdr, null);
  } else if ((pairp(hdr) &&
    al_truthy(xalProperListP(hdr)) &&
    (xalProperListLen(hdr) >= 2n) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    (!(al_truthy(xalnTagP(hdr, true)))) &&
    al_truthy(xalCheckTparamsLoop(tail(hdr), new Map())))) {
    return cons(head(hdr), tail(hdr));
  } else {
    return null;
  }
}

/** Pre-scans top-level struct/data forms to map each user type name to its generic arity. */
export function xalCollectTypeNamesLoop(forms: readonly unknown[], tmap: XalSymIntUMap): XalSymIntUMap {
  if ((forms === null)) {
    return tmap;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      (al_truthy(xalnTagP(f, sym("defstruct"))) ||
        al_truthy(xalnTagP(f, sym("struct"))) ||
        al_truthy(xalnTagP(f, sym("data")))) &&
      (xalProperListLen(f) >= 2n))) {
      const hdr = xalParseTypeHeader(head(tail(f)));
      if ((!(hdr === null))) {
        return xalCollectTypeNamesLoop(tail(forms), mapPut(tmap, head(hdr), xalProperListLen(tail(hdr))));
      } else {
        return xalCollectTypeNamesLoop(tail(forms), tmap);
      }
    } else {
      return xalCollectTypeNamesLoop(tail(forms), tmap);
    }
  }
}

/** Normalizes both parenthesized `((x i64) (y i64))` and flat `(x i64) (y i64)` defstruct field lists. */
export function xalDefstructRawFieldsWith(r2: unknown, tmap: unknown, tparams: unknown): unknown {
  if ((r2 === null)) {
    return null;
  } else if (((tail(r2) === null) && ((head(r2) === null) || pairp(head(r2))))) {
    const f0 = head(r2);
    if ((f0 === null)) {
      return null;
    } else if ((symbolp(head(f0)) &&
      pairp(tail(f0)) &&
      (tail(tail(f0)) === null) &&
      (al_truthy(xalKnownTypeSymP(head(tail(f0)))) ||
        pairp(head(tail(f0))) ||
        (symbolp(head(tail(f0))) && (xalLastSlashLoop(String(head(tail(f0))), 0n, -1n) >= 0n)) ||
        ((!(tparams === null)) && (!(member(head(tail(f0)), tparams) === null))) ||
        ((!(tmap === null)) && tmap.has(head(tail(f0))))))) {
      return [f0];
    } else {
      return f0;
    }
  } else {
    return r2;
  }
}

/** Returns nil or (vec sname fields ftypes has-t tparams) */
export function xalParseDefstructFormWith(f: unknown, tmap: unknown): unknown {
  if ((pairp(f) &&
    (al_truthy(xalnTagP(f, sym("defstruct"))) || al_truthy(xalnTagP(f, sym("struct")))) &&
    (xalProperListLen(f) >= 2n))) {
    const hdr = xalParseTypeHeader(head(tail(f)));
    if ((hdr === null)) {
      return null;
    } else {
      const sn = head(hdr);
      const tparams = tail(hdr);
      const r2 = tail(tail(f));
      const raw = xalDefstructRawFieldsWith(r2, tmap, tparams);
      const pres = xalParseParamList(raw);
      if (((head(pres) === null) || (!(al_at(tail(pres), 3n) === null)))) {
        return null;
      } else {
        const info = tail(pres);
        const hasT = al_or(al_at(info, 2n), () => al_bool((!(tparams === null))));
        return [sn, al_at(info, 0n), al_at(info, 1n), hasT, tparams];
      }
    }
  } else {
    return null;
  }
}

/** Parses a defstruct/struct declaration without an external user-type map. */
export function xalParseDefstructForm(f: unknown): unknown {
  return xalParseDefstructFormWith(f, null);
}

/** Returns nil or (vec vname fields ftypes) */
export function xalParseDataVariant(v: unknown): unknown {
  if ((symbolp(v) && (!(al_eq(v, true))))) {
    return [v, null, null];
  } else if ((pairp(v) && al_truthy(xalProperListP(v)) && symbolp(head(v)))) {
    const pres = xalParseParamList(tail(v));
    if (((head(pres) === null) || (!(al_at(tail(pres), 3n) === null)))) {
      return null;
    } else {
      const info = tail(pres);
      return [head(v), al_at(info, 0n), al_at(info, 1n)];
    }
  } else {
    return null;
  }
}

/** Parses all variant clauses of a `data` ADT declaration into variant descriptor vectors. */
export function xalParseDataVariantsLoop(vs: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return cons(true, reverse(acc));
  } else {
    const vr = xalParseDataVariant(head(vs));
    if ((vr === null)) {
      return cons(null, null);
    } else {
      return xalParseDataVariantsLoop(tail(vs), cons(vr, acc));
    }
  }
}

/** Returns nil or (vec tname variants tparams) where each variant is (vec vname fields ftypes) */
export function xalParseDataForm(f: unknown): unknown {
  if ((pairp(f) && al_truthy(xalnTagP(f, sym("data"))) && (xalProperListLen(f) >= 2n))) {
    const hdr = xalParseTypeHeader(head(tail(f)));
    if ((hdr === null)) {
      return null;
    } else {
      return xalLetOkNil((vres(xalParseDataVariantsLoop(tail(tail(f)), null)))(), [head(hdr), vres, tail(hdr)]);
    }
  } else {
    return null;
  }
}

/** Finds the index of the final `/` byte in a module-qualified identifier string. */
export function xalLastSlashLoop(s: string, i: bigint, last: bigint): bigint {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xalLastSlashLoop(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Splits 'mod/name -> (cons "mod/" "name"), 'name -> (cons "" "name") */
export function xalModSplitPrefix(sym_2: unknown): XalStrPair {
  const s = String(sym_2);
  const sl = xalLastSlashLoop(s, 0n, -1n);
  if ((sl < 0n)) {
    return cons("", s);
  } else {
    return cons(al_sub(s, 0n, al_wrap((sl + 1n))), al_sub(s, al_wrap((sl + 1n)), al_len(s)));
  }
}

/** Interns a freshly sliced copy of a string as a permanent symbol safe across arena lifetimes. */
export function xalSymPerm(s: string): string {
  return stringToSymbol(al_sub(s, 0n, al_len(s)));
}

/** Synthesizes the module-preserving constructor symbol `mod/make-Name` for a struct. */
export function xalStructOpSymMake(sn: unknown): unknown {
  const sp = xalModSplitPrefix(sn);
  return xalSymPerm((head(sp) + "make-" + tail(sp)));
}

/** Synthesizes the module-preserving predicate symbol `mod/Name-p` for a struct. */
export function xalStructOpSymPred(sn: unknown): unknown {
  const sp = xalModSplitPrefix(sn);
  return xalSymPerm((head(sp) + tail(sp) + "-p"));
}

/** Synthesizes the module-preserving field accessor symbol `mod/Name-field` for a struct. */
export function xalStructOpSymGet(sn: unknown, fn: unknown): unknown {
  const sp = xalModSplitPrefix(sn);
  return xalSymPerm((head(sp) + tail(sp) + "-" + String(fn)));
}

/** Synthesizes the module-preserving functional updater symbol `mod/Name-with-field` for a struct. */
export function xalStructOpSymSet(sn: unknown, fn: unknown): unknown {
  const sp = xalModSplitPrefix(sn);
  return xalSymPerm((head(sp) + tail(sp) + "-with-" + String(fn)));
}

/** Registers all generated field getter and `-with-` setter symbols of a struct as allowed pure ops. */
export function xalAllowStructFields(sn: unknown, fields: unknown, allowed: unknown): unknown {
  if ((fields === null)) {
    return allowed;
  } else {
    const fn = head(fields);
    const m1 = mapPut(allowed, xalStructOpSymGet(sn, fn), true);
    const m2 = mapPut(m1, xalStructOpSymSet(sn, fn), true);
    return xalAllowStructFields(sn, tail(fields), m2);
  }
}

/** Registers all constructor symbols of a `data` declaration as allowed pure ops. */
export function xalAllowDataVariants(vs: unknown, allowed: unknown): unknown {
  if ((vs === null)) {
    return allowed;
  } else {
    return xalAllowDataVariants(tail(vs), mapPut(allowed, al_at(head(vs), 0n), true));
  }
}

/** Partitions top-level declarations into pure callable symbols (functions/structs/variants) and effectful fns. */
export function xalCollectAllowedOpsLoop(forms: unknown, tmap: unknown, allowed: unknown, effects: unknown, parsed: unknown): unknown {
  if ((forms === null)) {
    return [allowed, effects, reverse(parsed)];
  } else {
    const f = head(forms);
    const drec = xalParseDefunFormWith(f, tmap);
    const srec = ((drec === null) ? xalParseDefstructFormWith(f, tmap) : null);
    const darec = (((drec === null) && (srec === null)) ? xalParseDataForm(f) : null);
    if ((!(drec === null))) {
      const pitem = [sym("defun"), f, drec];
      if (al_eq(al_at(drec, 9n), sym("effect"))) {
        return xalCollectAllowedOpsLoop(tail(forms), tmap, allowed, mapPut(effects, al_at(drec, 0n), al_at(drec, 11n)), cons(pitem, parsed));
      } else {
        return xalCollectAllowedOpsLoop(tail(forms), tmap, mapPut(allowed, al_at(drec, 0n), true), effects, cons(pitem, parsed));
      }
    } else if ((!(srec === null))) {
      const sn = al_at(srec, 0n);
      const m1 = mapPut(allowed, xalStructOpSymMake(sn), true);
      const m2 = mapPut(m1, xalStructOpSymPred(sn), true);
      const m3 = xalAllowStructFields(sn, al_at(srec, 1n), m2);
      return xalCollectAllowedOpsLoop(tail(forms), tmap, m3, effects, cons([sym("struct"), f, srec], parsed));
    } else if ((!(darec === null))) {
      return xalCollectAllowedOpsLoop(tail(forms), tmap, xalAllowDataVariants(al_at(darec, 1n), allowed), effects, cons([sym("data"), f, darec], parsed));
    } else {
      return xalCollectAllowedOpsLoop(tail(forms), tmap, allowed, effects, cons([sym("other"), f, null], parsed));
    }
  }
}

/** Populate the ADT variant-constructor map from already-parsed `'data` entries so purity checks recognize constructors without re-parsing. */
export function xalCollectVmapFromParsed(parsed: readonly unknown[], acc: XalSymAnyUMap): XalSymAnyUMap {
  if ((parsed === null)) {
    return acc;
  } else {
    const it = head(parsed);
    if (al_eq(al_at(it, 0n), sym("data"))) {
      const darec = al_at(it, 2n);
      return xalCollectVmapFromParsed(tail(parsed), xalRegVariantsLoop(al_at(darec, 0n), al_at(darec, 1n), al_at(darec, 2n), acc));
    } else {
      return xalCollectVmapFromParsed(tail(parsed), acc);
    }
  }
}

/** Extends a type-arity map with generic type parameter symbols bound at arity 0. */
export function xalTmapWithTparams(tmap: unknown, tps: unknown): unknown {
  if ((tps === null)) {
    return tmap;
  } else {
    return xalTmapWithTparams(mapPut(tmap, head(tps), 0n), tail(tps));
  }
}

/** Validates a list of optional type expressions with explicit control over top-level `!` uniqueness annotations. */
export function xalCheckOptTypesValidWithP(tys: unknown, tmap: unknown, allowBang: unknown): unknown {
  if ((tys === null)) {
    return true;
  } else if (((head(tys) === null) || al_truthy(xalTypeExprPWith(head(tys), tmap, allowBang, null)))) {
    return xalCheckOptTypesValidWithP(tail(tys), tmap, allowBang);
  } else {
    return null;
  }
}

/** Validates a list of optional type expressions (nil entries are untyped and accepted; top-level `!` allowed). */
export function xalCheckOptTypesValidP(tys: unknown, tmap: unknown): unknown {
  return xalCheckOptTypesValidWithP(tys, tmap, true);
}

/** Validates all field type annotations across every variant of a parsed data declaration (rejecting `!` fields). */
export function xalCheckVariantsTypesValidP(vs: unknown, tmap: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if (al_truthy(xalCheckOptTypesValidWithP(al_at(head(vs), 2n), tmap, null))) {
    return xalCheckVariantsTypesValidP(tail(vs), tmap);
  } else {
    return null;
  }
}

/** Collects all type parameters declared by generic structs and data types into tmap for defun signature validation. */
export function xalCollectAllTparamsTmap(parsed: unknown, tmap: unknown): unknown {
  if ((parsed === null)) {
    return tmap;
  } else {
    const it = head(parsed);
    const tag = al_at(it, 0n);
    if (al_eq(tag, sym("struct"))) {
      return xalCollectAllTparamsTmap(tail(parsed), xalTmapWithTparams(tmap, al_at(al_at(it, 2n), 4n)));
    } else if (al_eq(tag, sym("data"))) {
      return xalCollectAllTparamsTmap(tail(parsed), xalTmapWithTparams(tmap, al_at(al_at(it, 2n), 2n)));
    } else {
      return xalCollectAllTparamsTmap(tail(parsed), tmap);
    }
  }
}

/** Builds an identity substitution map `{tp -> tp}` so active generic type parameters shadow global aliases. */
export function xalTaIdSubst(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    return xalTaIdSubst(tail(tps), mapPut(acc, head(tps), head(tps)));
  }
}

/** Zips alias type parameters with expanded argument types into a substitution map for alias body instantiation. */
export function xalTaBindSubst(tps: unknown, args: unknown, acc: unknown): unknown {
  if (((tps === null) || (args === null))) {
    return acc;
  } else {
    return xalTaBindSubst(tail(tps), tail(args), mapPut(acc, head(tps), head(args)));
  }
}

/** Charges the node count of a substituted type tree against the expansion budget, returning -1 on exhaustion. */
export function xalTaChargeSize(stk: unknown, budget: unknown): unknown {
  if ((budget < 0n)) {
    return -1n;
  } else if ((stk === null)) {
    return budget;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      return xalTaChargeSize(cons(head(x), cons(tail(x), rem)), al_wrap((budget - 1n)));
    } else {
      return xalTaChargeSize(rem, al_wrap((budget - 1n)));
    }
  }
}

/** Expands type aliases across a list of type expressions while threading the remaining expansion budget. */
export function xalTaExpandTypeListBudget(xs: unknown, amap: unknown, subst: unknown, active: unknown, depth: unknown, budget: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, cons(reverse(acc), budget));
  } else {
    return xalLetOk((er(xalTaExpandTypeBudget(head(xs), amap, subst, active, depth, budget)))(), xalTaExpandTypeListBudget(tail(xs), amap, subst, active, depth, tail(er), cons(head(er), acc)));
  }
}

/** Expands type aliases in one type expression with a shared step/node budget, rejecting cycles, arity errors, and DoS blowups. */
export function xalTaExpandTypeBudget(ty: unknown, amap: unknown, subst: unknown, active: unknown, depth: unknown, budget: unknown): unknown {
  if ((budget <= 0n)) {
    return cons(null, "Type error: type alias expansion limit exceeded");
  } else if ((depth <= 0n)) {
    return cons(null, "Type error: type alias expansion depth exceeded");
  } else if ((ty === null)) {
    return cons(true, cons(null, al_wrap((budget - 1n))));
  } else if (symbolp(ty)) {
    const b1 = al_wrap((budget - 1n));
    if (((!(subst === null)) && subst.has(ty))) {
      const val = subst.get(ty);
      const b2 = xalTaChargeSize([val], b1);
      if ((b2 < 0n)) {
        return cons(null, "Type error: type alias expansion limit exceeded");
      } else {
        return cons(true, cons(val, b2));
      }
    } else if (((!(amap === null)) && amap.has(ty))) {
      const arec = amap.get(ty);
      const atps = al_at(arec, 1n);
      const atarget = al_at(arec, 2n);
      if ((!(atps === null))) {
        return cons(
          null,
          ("Type error: type alias " + String(ty) + " expects " + String(xalProperListLen(atps)) + " type arguments, got 0")
        );
      } else if (active.has(ty)) {
        return cons(null, ("Type error: cyclic type alias involving " + String(ty)));
      } else {
        return xalTaExpandTypeBudget(atarget, amap, new Map(), mapPut(active, ty, true), al_wrap((depth - 1n)), b1);
      }
    } else {
      return cons(true, cons(ty, b1));
    }
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    (!(al_truthy(xalnTagP(ty, true)))))) {
    const hd = head(ty);
    const args = tail(ty);
    const n = xalProperListLen(args);
    const s = xalUnbangTypeStr(hd);
    const b1 = al_wrap((budget - 1n));
    if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      if (((n === 2n) && al_truthy(xalProperListP(head(args))))) {
        return xalLetOk((ep(xalTaExpandTypeListBudget(head(args), amap, subst, active, depth, b1, null)))(er(xalTaExpandTypeBudget(head(tail(args)), amap, subst, active, depth, tail(ep)))), cons(true, cons([hd, head(ep), head(er)], tail(er))));
      } else {
        return cons(null, ("Type error: malformed function type " + formatSexp(ty)));
      }
    } else if (((!(subst === null)) && subst.has(hd))) {
      return cons(null, ("Type error: type parameter " + String(hd) + " cannot take type arguments"));
    } else if (((!(amap === null)) && amap.has(hd))) {
      const arec = amap.get(hd);
      const atps = al_at(arec, 1n);
      const atarget = al_at(arec, 2n);
      const expected = xalProperListLen(atps);
      if ((expected === 0n)) {
        return cons(null, ("Type error: type alias " + String(hd) + " takes no type arguments"));
      } else if ((!(n === expected))) {
        return cons(
          null,
          ("Type error: type alias " + String(hd) + " expects " + String(expected) + " type arguments, got " + String(n))
        );
      } else if (active.has(hd)) {
        return cons(null, ("Type error: cyclic type alias involving " + String(hd)));
      } else {
        return xalLetOk((eargs(xalTaExpandTypeListBudget(args, amap, subst, active, al_wrap((depth - 1n)), b1, null)))(), (() => {
          const subst2 = xalTaBindSubst(atps, head(eargs), new Map());
          return xalTaExpandTypeBudget(atarget, amap, subst2, mapPut(active, hd, true), al_wrap((depth - 1n)), tail(eargs));
        })());
      }
    } else {
      return xalLetOk((eargs(xalTaExpandTypeListBudget(args, amap, subst, active, depth, b1, null)))(), cons(true, cons(cons(hd, head(eargs)), tail(eargs))));
    }
  } else {
    return cons(true, cons(ty, al_wrap((budget - 1n))));
  }
}

/** Expands type aliases in one type expression under a fresh 4096-node expansion budget. */
export function xalTaExpandType(ty: unknown, amap: unknown, subst: unknown, active: unknown, depth: unknown): unknown {
  return xalLetOk((r(xalTaExpandTypeBudget(ty, amap, subst, active, depth, 4096n)))(), cons(true, head(r)));
}

/** Expands type aliases across parameter annotations and refinement predicates of a function or lambda header. */
export function xalTaExpandParams(ps: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return cons(true, reverse(acc));
  } else if ((!pairp(ps))) {
    return cons(true, xalAppendFast(reverse(acc), ps));
  } else {
    const p = head(ps);
    if ((pairp(p) && al_truthy(xalProperListP(p)) && (xalProperListLen(p) === 2n) && symbolp(head(p)))) {
      return xalLetOk((et(xalTaExpandType(head(tail(p)), amap, subst, new Map(), depth)))(), xalTaExpandParams(tail(ps), amap, subst, depth, cons([head(p), et], acc)));
    } else if ((pairp(p) && al_truthy(xalProperListP(p)) && (xalProperListLen(p) === 3n) && symbolp(head(p)))) {
      return xalLetOk((et(xalTaExpandType(head(tail(p)), amap, subst, new Map(), depth)))(ep(xalTaExpandExpr(nth(2n, p), amap, subst, depth))), xalTaExpandParams(tail(ps), amap, subst, depth, cons([head(p), et, ep], acc)));
    } else {
      return xalTaExpandParams(tail(ps), amap, subst, depth, cons(p, acc));
    }
  }
}

/** Expands type aliases inside typed `let`/`let*`/`par-let` bindings and their initializer expressions. */
export function xalTaExpandLetBinds(bnds: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return cons(true, reverse(acc));
  } else {
    const b = head(bnds);
    if ((pairp(b) && al_truthy(xalProperListP(b)) && (xalProperListLen(b) === 2n))) {
      const lhs = head(b);
      const rhs = head(tail(b));
      return xalLetOk((elhs(
        (
          (pairp(lhs) &&
            al_truthy(xalProperListP(lhs)) &&
            (xalProperListLen(lhs) === 2n) &&
            symbolp(head(lhs)))
            ? xalLetOk((et(xalTaExpandType(head(tail(lhs)), amap, subst, new Map(), depth)))(), cons(true, [head(lhs), et]))
            : cons(true, lhs)
        )
      ))(erhs(xalTaExpandExpr(rhs, amap, subst, depth))), xalTaExpandLetBinds(tail(bnds), amap, subst, depth, cons([elhs, erhs], acc)));
    } else {
      return xalTaExpandLetBinds(tail(bnds), amap, subst, depth, cons(b, acc));
    }
  }
}

/** Expands type annotations nested inside `cond` clause tests and bodies. */
export function xalTaExpandCondCls(cls: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)))) {
      return xalLetOk((ecl(xalTaExpandExprList(cl, amap, subst, depth, null)))(), xalTaExpandCondCls(tail(cls), amap, subst, depth, cons(ecl, acc)));
    } else {
      return xalTaExpandCondCls(tail(cls), amap, subst, depth, cons(cl, acc));
    }
  }
}

/** Expands type annotations nested inside `case` clause bodies while leaving datum keys intact. */
export function xalTaExpandCaseCls(cls: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)) && pairp(tail(cl)))) {
      return xalLetOk((eb(xalTaExpandExprList(tail(cl), amap, subst, depth, null)))(), xalTaExpandCaseCls(tail(cls), amap, subst, depth, cons(cons(head(cl), eb), acc)));
    } else {
      return xalTaExpandCaseCls(tail(cls), amap, subst, depth, cons(cl, acc));
    }
  }
}

/** Expands type annotations nested inside `match` `:when` guards and arm bodies while preserving patterns. */
export function xalTaExpandMatchCls(cls: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return cons(true, reverse(acc));
  } else {
    const cl = head(cls);
    const sr = xalSplitMatchClause(cl);
    if ((al_at(sr, 0n) === null)) {
      return xalTaExpandMatchCls(tail(cls), amap, subst, depth, cons(cl, acc));
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body = al_at(sr, 4n);
      return xalLetOk((eg((al_truthy(hasg) ? xalTaExpandExpr(guard, amap, subst, depth) : cons(true, null))))(eb(xalTaExpandExprList(body, amap, subst, depth, null))), (() => {
        const ncl = (al_truthy(hasg) ? cons(pat, cons(sym(":when"), cons(eg, eb))) : cons(pat, eb));
        return xalTaExpandMatchCls(tail(cls), amap, subst, depth, cons(ncl, acc));
      })());
    }
  }
}

/** Expands type aliases across a list of expressions. */
export function xalTaExpandExprList(xs: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xalLetOk((ex(xalTaExpandExpr(head(xs), amap, subst, depth)))(), xalTaExpandExprList(tail(xs), amap, subst, depth, cons(ex, acc)));
  }
}

/** Recursively expands type aliases inside typed `let`/`lambda` annotations within an expression without altering quoted datums. */
export function xalTaExpandExpr(expr: unknown, amap: unknown, subst: unknown, depth: unknown): unknown {
  if (((!pairp(expr)) || (!al_truthy(xalProperListP(expr))))) {
    return cons(true, expr);
  } else if ((!symbolp(head(expr)))) {
    return xalTaExpandExprList(expr, amap, subst, depth, null);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
      return cons(true, expr);
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) &&
      pairp(args) &&
      al_truthy(xalProperListP(head(args))))) {
      return xalLetOk((eb(xalTaExpandLetBinds(head(args), amap, subst, depth, null)))(ebd(xalTaExpandExprList(tail(args), amap, subst, depth, null))), cons(true, cons(hd, cons(eb, ebd))));
    } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(args) && pairp(tail(args)))) {
      return xalLetOk((ep(xalTaExpandExpr(head(tail(args)), amap, subst, depth)))(ebd(xalTaExpandExprList(tail(tail(args)), amap, subst, depth, null))), cons(true, cons(hd, cons(head(args), cons(ep, ebd)))));
    } else if ((al_eq(hd, sym("lambda")) && pairp(args) && al_truthy(xalProperListP(head(args))))) {
      return xalLetOk((ep(xalTaExpandParams(head(args), amap, subst, depth, null)))(ebd(xalTaExpandExprList(tail(args), amap, subst, depth, null))), cons(true, cons(hd, cons(ep, ebd))));
    } else if (al_eq(hd, sym("cond"))) {
      return xalLetOk((ec(xalTaExpandCondCls(args, amap, subst, depth, null)))(), cons(true, cons(hd, ec)));
    } else if ((al_eq(hd, sym("case")) && pairp(args))) {
      return xalLetOk((es(xalTaExpandExpr(head(args), amap, subst, depth)))(ec(xalTaExpandCaseCls(tail(args), amap, subst, depth, null))), cons(true, cons(hd, cons(es, ec))));
    } else if ((al_eq(hd, sym("match")) && pairp(args))) {
      return xalLetOk((es(xalTaExpandExpr(head(args), amap, subst, depth)))(ec(xalTaExpandMatchCls(tail(args), amap, subst, depth, null))), cons(true, cons(hd, cons(es, ec))));
    } else {
      return xalLetOk((ea(xalTaExpandExprList(args, amap, subst, depth, null)))(), cons(true, cons(hd, ea)));
    }
  }
}

/** Expands type aliases across field type annotations of a `struct` or `data` variant. */
export function xalTaExpandStructFields(fields: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return cons(true, reverse(acc));
  } else {
    const fld = head(fields);
    if ((pairp(fld) &&
      al_truthy(xalProperListP(fld)) &&
      (xalProperListLen(fld) === 2n) &&
      symbolp(head(fld)))) {
      return xalLetOk((et(xalTaExpandType(head(tail(fld)), amap, subst, new Map(), depth)))(), xalTaExpandStructFields(tail(fields), amap, subst, depth, cons([head(fld), et], acc)));
    } else {
      return xalTaExpandStructFields(tail(fields), amap, subst, depth, cons(fld, acc));
    }
  }
}

/** Expands type aliases across all variant field types of a `data` declaration. */
export function xalTaExpandDataVars(vs: unknown, amap: unknown, subst: unknown, depth: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return cons(true, reverse(acc));
  } else {
    const v = head(vs);
    if ((pairp(v) && al_truthy(xalProperListP(v)) && symbolp(head(v)))) {
      return xalLetOk((ef(xalTaExpandStructFields(tail(v), amap, subst, depth, null)))(), xalTaExpandDataVars(tail(vs), amap, subst, depth, cons(cons(head(v), ef), acc)));
    } else {
      return xalTaExpandDataVars(tail(vs), amap, subst, depth, cons(v, acc));
    }
  }
}

/** Pre-scans top-level forms to validate `def`/`type` headers and index type aliases, `struct`/`data` arities, and Wave 1 tparams. */
export function xalTaCollectLoop(forms: unknown, amap: unknown, aorder: unknown, baseTmap: unknown, allTmap: unknown, sdTparams: unknown): unknown {
  if ((forms === null)) {
    return cons(true, [amap, reverse(aorder), baseTmap, allTmap, xalTmapWithTparams(allTmap, sdTparams)]);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "type")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) === 3n)))) {
          return cons(
            null,
            "Type error: malformed type alias (expected (type Name Target) or (type (Name tp1 ...) Target))"
          );
        } else {
          return xalLetOk(hr(xalParseTypeAliasHeaderChecked(head(tail(f))))(), (() => {
            const aname = head(hr);
            const atps = tail(hr);
            const ar = xalProperListLen(atps);
            if (amap.has(aname)) {
              return cons(null, ("Type error: duplicate type alias " + String(aname)));
            } else if (baseTmap.has(aname)) {
              return cons(null, ("Type error: type alias " + String(aname) + " conflicts with type declaration"));
            } else {
              return xalTaCollectLoop(tail(forms), mapPut(amap, aname, [aname, atps, nth(2n, f)]), cons(aname, aorder), baseTmap, mapPut(allTmap, aname, ar), sdTparams);
            }
          })());
        }
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))) {
        if ((al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n))) {
          const hdr = xalParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams);
          } else {
            const tn = head(hdr);
            const tps = tail(hdr);
            const ar = xalProperListLen(tail(hdr));
            if (amap.has(tn)) {
              return cons(null, ("Type error: type alias " + String(tn) + " conflicts with type declaration"));
            } else {
              return xalTaCollectLoop(tail(forms), amap, aorder, mapPut(baseTmap, tn, ar), mapPut(allTmap, tn, ar), xalRevAppend(tps, sdTparams));
            }
          }
        } else {
          return xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams);
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if ((al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n))) {
          return xalLetOk(_hr(xalParseDefunHeaderChecked(head(tail(f))))(), xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams));
        } else {
          return xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams);
        }
      } else {
        return xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams);
      }
    } else {
      return xalTaCollectLoop(tail(forms), amap, aorder, baseTmap, allTmap, sdTparams);
    }
  }
}

/** Validates every declared type alias for direct/mutual cycles, arity errors, and well-formed expanded targets. */
export function xalTaValidateAll(aorder: unknown, amap: unknown, baseTmap: unknown): unknown {
  if ((aorder === null)) {
    return cons(true, null);
  } else {
    const aname = head(aorder);
    const arec = amap.get(aname);
    const atps = al_at(arec, 1n);
    const atarget = al_at(arec, 2n);
    const idSubst = xalTaIdSubst(atps, new Map());
    return xalLetOk((et(xalTaExpandType(atarget, amap, idSubst, mapPut(new Map(), aname, true), 64n)))(), (
      ((!(et === null)) &&
        (!(al_eq(et, true))) &&
        (!(al_eq(et, sym("_")))) &&
        al_truthy(xalTypeExprP(et, xalTmapWithTparams(baseTmap, atps))))
        ? xalTaValidateAll(tail(aorder), amap, baseTmap)
        : cons(null, ("Type error: invalid target type in type alias " + String(aname)))
    ));
  }
}

/** Rewrites all top-level declarations and expressions with type aliases expanded, dropping `(type ...)` forms. */
export function xalTaRwFormsLoop(forms: unknown, amap: unknown, allTmap: unknown, wave1Tmap: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xalProperListP(f)) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "type")) {
        return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, acc);
      } else if (al_equal(hn, "export")) {
        return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
        if ((hdr === null)) {
          return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
        } else {
          const tparams = tail(hdr);
          const subst = xalTaIdSubst(tparams, new Map());
          const fields = xalDefstructRawFieldsWith(tail(tail(f)), allTmap, tparams);
          return xalLetOk((ef(xalTaExpandStructFields(fields, amap, subst, 64n, null)))(), (() => {
            const nf = (
              (pairp(ef) && (tail(ef) === null) && pairp(head(ef)))
                ? [head(f), head(tail(f)), ef]
                : cons(head(f), cons(head(tail(f)), ef))
            );
            return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(nf, acc));
          })());
        }
      } else if (al_equal(hn, "data")) {
        const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
        if ((hdr === null)) {
          return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
        } else {
          const subst = xalTaIdSubst(tail(hdr), new Map());
          return xalLetOk((ev(xalTaExpandDataVars(tail(tail(f)), amap, subst, 64n, null)))(), xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(cons(sym("data"), cons(head(tail(f)), ev)), acc)));
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if (((xalProperListLen(f) < 4n) || (!(al_truthy(xalProperListP(nth(2n, f))))))) {
          return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
        } else {
          return xalLetOk(hr(xalParseDefunHeaderChecked(head(tail(f))))(), (() => {
            const tparams = tail(hr);
            const subst = xalTaIdSubst(tparams, new Map());
            const tmapFn = ((tparams === null) ? wave1Tmap : xalTmapWithTparams(allTmap, tparams));
            const resIsTp = xalTparamsHasNameP(tparams, "result");
            return xalLetOk((ep(xalTaExpandParams(nth(2n, f), amap, subst, 64n, null)))(), (() => {
              const sig = xalModSplitDefunSig(tail(tail(tail(f))));
              const hasret = al_at(sig, 0n);
              const hascap = al_at(sig, 2n);
              const rawcap = al_at(sig, 3n);
              return xalLetOk((er(
                (
                  al_truthy(hasret)
                    ? (() => {
                      const rr = xalSplitRetRefinementIn(al_at(sig, 1n), tmapFn, resIsTp);
                      const rt0 = head(rr);
                      const rp0 = tail(rr);
                      return xalLetOk((ert(xalTaExpandType(rt0, amap, subst, new Map(), 64n)))(), (
                        (rp0 === null)
                          ? cons(true, ert)
                          : xalLetOk((erp(xalTaExpandExpr(rp0, amap, subst, 64n)))(), cons(true, [ert, erp]))
                      ));
                    })()
                    : cons(true, null)
                )
              ))(eb(xalTaExpandExprList(al_at(sig, 4n), amap, subst, 64n, null))), (() => {
                const withcap = (al_truthy(hascap) ? cons(rawcap, eb) : eb);
                const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(er, withcap)) : withcap);
                const nf = cons(head(f), cons(head(tail(f)), cons(ep, nrest)));
                return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(nf, acc));
              })());
            })());
          })());
        }
      } else if ((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem"))) {
        if (al_truthy(xalLawFormValidP(f))) {
          return xalLetOk((el(xalTaExpandExpr(nth(3n, f), amap, new Map(), 64n)))(er(xalTaExpandExpr(nth(4n, f), amap, new Map(), 64n))), xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons([head(f), head(tail(f)), nth(2n, f), el, er], acc)));
        } else {
          return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
        }
      } else {
        return xalLetOk((ex(xalTaExpandExpr(f, amap, new Map(), 64n)))(), xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(ex, acc)));
      }
    } else {
      return xalTaRwFormsLoop(tail(forms), amap, allTmap, wave1Tmap, cons(f, acc));
    }
  }
}

/** Validates function type-parameter headers and expands all `(type ...)` aliases across a program before purity/type checks. */
export function xalExpandTypeAliases(forms: unknown): unknown {
  return xalLetOk((col(xalTaCollectLoop(forms, new Map(), null, new Map(), new Map(), null)))(), (() => {
    const amap = al_at(col, 0n);
    const aorder = al_at(col, 1n);
    const baseTmap = al_at(col, 2n);
    const allTmap = al_at(col, 3n);
    const wave1Tmap = al_at(col, 4n);
    if ((aorder === null)) {
      return cons(true, forms);
    } else {
      return xalLetOk((_ok(xalTaValidateAll(aorder, amap, baseTmap)))(), xalTaRwFormsLoop(forms, amap, allTmap, wave1Tmap, null));
    }
  })());
}

/** Enforce Lean-extraction purity and type-annotation validity across pre-parsed `defun`, `struct`, `data`, laws, and top-level forms. */
export function xalVerifyPurityWithParsed(parsed: unknown, tmap: unknown, fnTmap: unknown, allowed: unknown, effects: unknown, vmap: unknown): unknown {
  if ((parsed === null)) {
    return cons(true, null);
  } else {
    const it = head(parsed);
    const tag = al_at(it, 0n);
    const f = al_at(it, 1n);
    if (al_eq(tag, sym("defun"))) {
      const drec = al_at(it, 2n);
      const ftps = al_at(drec, 12n);
      const localFnTmap = ((ftps === null) ? fnTmap : xalTmapWithTparams(tmap, ftps));
      if ((!(al_at(drec, 10n) === null))) {
        return cons(null, al_at(drec, 10n));
      } else if ((!(al_truthy(xalCheckOptTypesValidP(al_at(drec, 3n), localFnTmap)) &&
        ((al_at(drec, 4n) === null) || al_truthy(xalTypeExprP(al_at(drec, 4n), localFnTmap)))))) {
        return cons(null, ("invalid type annotation in defun " + String(al_at(drec, 0n))));
      } else if (al_eq(al_at(drec, 9n), sym("effect"))) {
        return xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap);
      } else {
        const fname = String(al_at(drec, 0n));
        const bnd0 = xalPureAddSyms(al_at(drec, 1n), new Map());
        const ensBnd = mapPut(bnd0, sym("result"), true);
        const stk0 = xalPurePush(reverse(al_at(drec, 2n)), bnd0, null);
        const stk1 = xalPurePush(reverse(al_at(drec, 8n)), bnd0, stk0);
        const stk2 = xalPurePush(reverse(al_at(drec, 7n)), ensBnd, stk1);
        const stk3 = xalPurePush(reverse(al_at(drec, 6n)), bnd0, stk2);
        return xalLetOk((res(xalCheckExprPureLoop(stk3, ("defun " + fname), allowed, effects, vmap, localFnTmap)))(), xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap));
      }
    } else if (al_eq(tag, sym("struct"))) {
      const srec = al_at(it, 2n);
      const tm2 = xalTmapWithTparams(tmap, al_at(srec, 4n));
      if (al_truthy(xalCheckOptTypesValidWithP(al_at(srec, 2n), tm2, null))) {
        return xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap);
      } else {
        return cons(null, ("invalid type annotation in struct " + String(al_at(srec, 0n))));
      }
    } else if (al_eq(tag, sym("data"))) {
      const darec = al_at(it, 2n);
      const tm2 = xalTmapWithTparams(tmap, al_at(darec, 2n));
      if (al_truthy(xalCheckVariantsTypesValidP(al_at(darec, 1n), tm2))) {
        return xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap);
      } else {
        return cons(null, ("invalid type annotation in data " + String(al_at(darec, 0n))));
      }
    } else if ((!pairp(f))) {
      if ((vecp(f) || symbolp(f))) {
        return xalLetOk((res(xalCheckExprPureLoop([cons(f, new Map())], "top-level", allowed, effects, vmap, tmap)))(), xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap));
      } else {
        return xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap);
      }
    } else {
      const hd = head(f);
      if (al_truthy(xalImpureOpP(hd))) {
        return cons(null, ("purity violation at top level: forbidden impure form (" + String(hd) + " ...)"));
      } else if (al_eq(hd, sym("export"))) {
        return xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap);
      } else if ((al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law")) || al_eq(hd, sym("verify-theorem")))) {
        if (al_truthy(xalLawFormValidP(f))) {
          const lname = String(head(tail(f)));
          const lbnd = xalPureAddSyms(nth(2n, f), new Map());
          const stk0 = xalPurePush([nth(4n, f), nth(3n, f)], lbnd, null);
          return xalLetOk((res(xalCheckExprPureLoop(stk0, ("law " + lname), allowed, effects, vmap, tmap)))(), xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap));
        } else {
          return xalMalformedLaw(f);
        }
      } else {
        return xalLetOk((res(xalCheckExprPureLoop([cons(f, new Map())], "top-level", allowed, effects, vmap, tmap)))(), xalVerifyPurityWithParsed(tail(parsed), tmap, fnTmap, allowed, effects, vmap));
      }
    }
  }
}

/** Detects top-level declarations that shadow a modeled builtin or special form, which would break soundness. */
export function xalModeledNameConflict(names: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const name = head(names);
    if ((al_truthy(xalPureBuiltinP(name)) || al_truthy(xalPureSpecialP(name)))) {
      return name;
    } else {
      return xalModeledNameConflict(tail(names));
    }
  }
}

/** Single-pass purity gate and top-level parser that expands type aliases, rejects shadowed modeled operators, verifies purity in a scratch arena, and returns parsed records. */
export function xalVerifyPurityAndParse(forms0: unknown): unknown {
  return xalLetOk(forms(xalExpandTypeAliases(forms0))(), (() => {
    const tmap = xalCollectTypeNamesLoop(forms, new Map());
    const ae = xalCollectAllowedOpsLoop(forms, tmap, new Map(), new Map(), null);
    const allowed = al_at(ae, 0n);
    const effects = al_at(ae, 1n);
    const parsed = al_at(ae, 2n);
    const vmap = xalCollectVmapFromParsed(parsed, new Map());
    const fnTmap = xalCollectAllTparamsTmap(parsed, tmap);
    const conflict = al_or(xalModeledNameConflict(mapKeys(allowed)), () => xalModeledNameConflict(mapKeys(effects)));
    if ((conflict === null)) {
      const okR = xalVerifyPurityWithParsed(parsed, tmap, fnTmap, allowed, effects, vmap);
      if ((head(okR) === null)) {
        return okR;
      } else {
        return cons(true, cons(tmap, parsed));
      }
    } else {
      return cons(null, ("Lean verify error: declaration shadows modeled operator " + String(conflict)));
    }
  })());
}

/** Top-level purity-verification pass: collects type/op tables, rejects builtin shadowing, and checks all forms. */
export function xalVerifyPurityLoop(forms: unknown): unknown {
  const r = xalVerifyPurityAndParse(forms);
  if ((head(r) === null)) {
    return r;
  } else {
    return cons(true, null);
  }
}

/** Inserts each variant of a `data` declaration into the extractor's variant metadata map. */
export function xalRegVariantsLoop(tname: string, vs: readonly unknown[], tparams: XalSymList, vmap: XalSymAnyUMap): XalSymAnyUMap {
  if ((vs === null)) {
    return vmap;
  } else {
    const v = head(vs);
    const vname = al_at(v, 0n);
    const fields = al_at(v, 1n);
    const ftypes = al_at(v, 2n);
    return xalRegVariantsLoop(tname, tail(vs), tparams, mapPut(vmap, vname, [tname, vname, fields, ftypes, tparams]));
  }
}

/** Registers typed struct field getters and functional updaters in the struct-op dispatch table. */
export function xalRegStructOpsFields(sn: string, fields: XalSymList, ftypes: readonly unknown[], tparams: XalSymList, sopMap: XalSymAnyUMap): XalSymAnyUMap {
  if ((fields === null)) {
    return sopMap;
  } else {
    const fn = head(fields);
    const ft = al_list_head_or(ftypes, null);
    const gsym = xalStructOpSymGet(sn, fn);
    const ssym = xalStructOpSymSet(sn, fn);
    const m1: XalSymAnyUMap = mapPut(sopMap, gsym, [sym("get"), sn, fn, ft, tparams]);
    const m2: XalSymAnyUMap = mapPut(m1, ssym, [sym("set"), sn, fn, ft, tparams]);
    return xalRegStructOpsFields(sn, tail(fields), (pairp(ftypes) ? tail(ftypes) : null), tparams, m2);
  }
}

/** Registers constructor and field ops for typed structs so the typed Lean emitter can lower them directly. */
export function xalRegStructOps(srec: readonly unknown[], sopMap: XalSymAnyUMap): XalSymAnyUMap {
  if ((al_at(srec, 3n) === null)) {
    return sopMap;
  } else {
    const sn = al_at(srec, 0n);
    const fields = al_at(srec, 1n);
    const ftypes = al_at(srec, 2n);
    const tparams = al_at(srec, 4n);
    const mksym = xalStructOpSymMake(sn);
    const m1: XalSymAnyUMap = mapPut(sopMap, mksym, [sym("make"), sn, fields, ftypes, tparams]);
    return xalRegStructOpsFields(sn, fields, ftypes, tparams, m1);
  }
}

/** Partition pre-parsed top-level records into pure defuns, type declarations, laws, and other expressions while indexing def/struct/data/variant/struct-op maps. */
export function xalCollectParsedLoop(parsed: readonly unknown[], defuns: readonly unknown[], tdecls: readonly unknown[], laws: readonly unknown[], topOther: readonly unknown[], defMap: XalSymAnyUMap, structMap: XalSymAnyUMap, dataMap: XalSymAnyUMap, variantMap: XalSymAnyUMap, sopMap: XalSymAnyUMap): unknown {
  if ((parsed === null)) {
    return [reverse(defuns), reverse(tdecls), reverse(laws), defMap, [structMap, dataMap, variantMap, sopMap], reverse(topOther)];
  } else {
    const it = head(parsed);
    const tag = al_at(it, 0n);
    const f = al_at(it, 1n);
    if (al_eq(tag, sym("defun"))) {
      const drec = al_at(it, 2n);
      if (al_eq(al_at(drec, 9n), sym("effect"))) {
        return xalCollectParsedLoop(tail(parsed), defuns, tdecls, laws, topOther, defMap, structMap, dataMap, variantMap, sopMap);
      } else {
        const nm = al_at(drec, 0n);
        return xalCollectParsedLoop(tail(parsed), cons(drec, defuns), tdecls, laws, topOther, mapPut(defMap, nm, drec), structMap, dataMap, variantMap, sopMap);
      }
    } else if (al_eq(tag, sym("struct"))) {
      const srec = al_at(it, 2n);
      const sn = al_at(srec, 0n);
      return xalCollectParsedLoop(tail(parsed), defuns, cons(cons(sym("struct"), srec), tdecls), laws, topOther, defMap, mapPut(structMap, sn, srec), dataMap, variantMap, xalRegStructOps(srec, sopMap));
    } else if (al_eq(tag, sym("data"))) {
      const darec = al_at(it, 2n);
      const tn = al_at(darec, 0n);
      const vs = al_at(darec, 1n);
      const tps = al_at(darec, 2n);
      return xalCollectParsedLoop(tail(parsed), defuns, cons(cons(sym("data"), darec), tdecls), laws, topOther, defMap, structMap, mapPut(dataMap, tn, darec), xalRegVariantsLoop(tn, vs, tps, variantMap), sopMap);
    } else if ((pairp(f) &&
      (al_truthy(xalnTagP(f, sym("law"))) ||
        al_truthy(xalnTagP(f, sym("bidi-law"))) ||
        al_truthy(xalnTagP(f, sym("verify-theorem")))) &&
      (xalProperListLen(f) >= 5n) &&
      symbolp(head(tail(f))))) {
      return xalCollectParsedLoop(tail(parsed), defuns, tdecls, cons(f, laws), topOther, defMap, structMap, dataMap, variantMap, sopMap);
    } else if ((pairp(f) && al_truthy(xalnTagP(f, sym("export"))))) {
      return xalCollectParsedLoop(tail(parsed), defuns, tdecls, laws, topOther, defMap, structMap, dataMap, variantMap, sopMap);
    } else {
      return xalCollectParsedLoop(tail(parsed), defuns, tdecls, laws, cons(f, topOther), defMap, structMap, dataMap, variantMap, sopMap);
    }
  }
}

/** Prepends an element to a small list only if it is not already present. */
export function xalAddUniq<A>(x: A, xs: readonly A[]): readonly A[] {
  if (al_truthy(member(x, xs))) {
    return xs;
  } else {
    return cons(x, xs);
  }
}

/** Walks an expression worklist to collect all distinct user-defined functions called in a body. */
export function xalCollectCallsLoop(stk: unknown, defMap: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((!pairp(expr))) {
      return xalCollectCallsLoop(rem, defMap, acc);
    } else {
      const hd = head(expr);
      if ((!symbolp(hd))) {
        return xalCollectCallsLoop(xalRevAppend(expr, rem), defMap, acc);
      } else if (al_eq(hd, sym("quote"))) {
        return xalCollectCallsLoop(rem, defMap, acc);
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
        pairp(tail(expr)))) {
        const binds = head(tail(expr));
        const body = tail(tail(expr));
        const stk1 = xalRevAppend(body, rem);
        const stk2 = (al_truthy(xalProperListP(binds)) ? xalPushBindVals(binds, stk1) : stk1);
        return xalCollectCallsLoop(stk2, defMap, acc);
      } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
        pairp(tail(expr)) &&
        pairp(tail(tail(expr))))) {
        return xalCollectCallsLoop(xalRevAppend(tail(tail(expr)), rem), defMap, acc);
      } else if (al_eq(hd, sym("cond"))) {
        return xalCollectCallsLoop(xalPushCondClauses(tail(expr), rem), defMap, acc);
      } else if ((al_eq(hd, sym("case")) && pairp(tail(expr)))) {
        const scrut = head(tail(expr));
        const stk1 = xalPushCaseClauses(tail(tail(expr)), rem);
        return xalCollectCallsLoop(cons(scrut, stk1), defMap, acc);
      } else if ((al_eq(hd, sym("match")) && pairp(tail(expr)))) {
        const scrut = head(tail(expr));
        const mr = xalPushMatchClauses(tail(tail(expr)), rem);
        const stk1 = (al_truthy(head(mr)) ? tail(mr) : xalPushCaseClauses(tail(tail(expr)), rem));
        return xalCollectCallsLoop(cons(scrut, stk1), defMap, acc);
      } else {
        const acc1 = (defMap.has(hd) ? xalAddUniq(hd, acc) : acc);
        if (al_truthy(xalProperListP(tail(expr)))) {
          return xalCollectCallsLoop(xalRevAppend(tail(expr), rem), defMap, acc1);
        } else {
          return xalCollectCallsLoop(rem, defMap, acc1);
        }
      }
    }
  }
}

/** Omit functions without callees so the SCC pass can skip terminal edges. */
export function xalBuildCallgraphLoop(defuns: readonly unknown[], defMap: unknown, cg: XalSymListUMap): XalSymListUMap {
  if ((defuns === null)) {
    return cg;
  } else {
    const d = head(defuns);
    const nm = al_at(d, 0n);
    const body = al_at(d, 2n);
    const callees = xalCollectCallsLoop(body, defMap, null);
    return xalBuildCallgraphLoop(tail(defuns), defMap, ((callees === null) ? cg : mapPut(cg, nm, callees)));
  }
}

/** Strips direct self-edges from the call graph to isolate cross-function dependencies. */
export function xalBuildNoselfCgLoop(defuns: unknown, cg: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return acc;
  } else {
    const nm = al_at(head(defuns), 0n);
    const callees = xalRemoveSym(nm, cg.get(nm), null);
    return xalBuildNoselfCgLoop(tail(defuns), cg, mapPut(acc, nm, callees));
  }
}

/**
 * Gabow's SCC walk keeps pending edge lists and symbol finish markers on
 * the DFS stack. Active vertices retain their preorder until their component
 * closes. Candidates contains the possible roots in descending preorder.
 * Pops Gabow SCC root candidates with higher preorder numbers when a back-edge merges components.
 */
export function xalSccTrim(candidates: unknown, preorder: unknown): unknown {
  if ((cdar(candidates) > preorder)) {
    return xalSccTrim(tail(candidates), preorder);
  } else {
    return candidates;
  }
}

/** Pops vertices of a multi-node strongly connected component and marks every member as mutually recursive. */
export function xalSccClose(active: unknown, root: unknown, seen: unknown, cyclic: unknown): unknown {
  const fn = caar(active);
  const rest = tail(active);
  const seen1 = mapPut(seen, fn, sym("done"));
  const cyclic1 = mapPut(cyclic, fn, sym("mutual"));
  if (al_eq(fn, root)) {
    return [rest, seen1, cyclic1];
  } else {
    return xalSccClose(rest, root, seen1, cyclic1);
  }
}

/** Tail-recursive Gabow DFS pass over the call graph identifying self-recursive and mutually recursive fns. */
export function xalSccScan(stack: unknown, cg: unknown, seen: unknown, active: unknown, candidates: unknown, preorder: unknown, cyclic: unknown): unknown {
  const item = head(stack);
  const rest = tail(stack);
  if ((stack === null)) {
    return cons(seen, cyclic);
  } else if ((item === null)) {
    return xalSccScan(rest, cg, seen, active, candidates, preorder, cyclic);
  } else if (symbolp(item)) {
    if ((!(al_eq(item, caar(candidates))))) {
      return xalSccScan(rest, cg, seen, active, candidates, preorder, cyclic);
    } else if (al_eq(item, caar(active))) {
      return xalSccScan(rest, cg, mapPut(seen, item, sym("done")), tail(active), tail(candidates), preorder, (al_truthy(member(item, cg.get(item))) ? mapPut(cyclic, item, sym("self")) : cyclic));
    } else {
      const closed = xalSccClose(active, item, seen, cyclic);
      return xalSccScan(rest, cg, al_at(closed, 1n), al_at(closed, 0n), tail(candidates), preorder, al_at(closed, 2n));
    }
  } else {
    const fn = head(item);
    const pending = ((tail(item) === null) ? rest : cons(tail(item), rest));
    const index = seen.get(fn);
    if (numberp(index)) {
      return xalSccScan(pending, cg, seen, active, xalSccTrim(candidates, index), preorder, cyclic);
    } else if ((index === null)) {
      const outgoing = cg.get(fn);
      if ((outgoing === null)) {
        return xalSccScan(pending, cg, seen, active, candidates, preorder, cyclic);
      } else {
        const entry = cons(fn, preorder);
        return xalSccScan(cons(outgoing, cons(fn, pending)), cg, mapPut(seen, fn, preorder), cons(entry, active), cons(entry, candidates), al_wrap((preorder + 1n)), cyclic);
      }
    } else {
      return xalSccScan(pending, cg, seen, active, candidates, preorder, cyclic);
    }
  }
}

/** A root whose callees are all leaves cannot be in a component with a cycle. */
export function xalSccNonterminalEdgeP(edges: unknown, cg: unknown): unknown {
  return (
    (!(edges === null))
      ? (cg.has(head(edges)) ? true : xalSccNonterminalEdgeP(tail(edges), cg))
      : null
  );
}

/** Launches Gabow SCC scans from each unvisited function that has at least one non-leaf callee. */
export function xalFindCyclesLoop(defuns: unknown, cg: unknown, seen: unknown, cyclic: unknown): unknown {
  if ((defuns === null)) {
    return cyclic;
  } else {
    const fn = al_at(head(defuns), 0n);
    const outgoing = cg.get(fn);
    if (((!seen.has(fn)) && al_truthy(xalSccNonterminalEdgeP(outgoing, cg)))) {
      const entry = cons(fn, 1n);
      const scan = xalSccScan([outgoing, fn], cg, mapPut(seen, fn, 1n), [entry], [entry], 2n, cyclic);
      return xalFindCyclesLoop(tail(defuns), cg, head(scan), tail(scan));
    } else {
      return xalFindCyclesLoop(tail(defuns), cg, seen, cyclic);
    }
  }
}

/** Computes the map of all self-recursive and mutually recursive functions requiring termination fuel or wf. */
export function xalFindCycles(defuns: unknown, cg: unknown): unknown {
  return xalFindCyclesLoop(defuns, cg, new Map(), new Map());
}

/** Reports whether any key in a list is present in a map. */
export function xalAnyInMapP<K, V>(xs: readonly K[], m: ReadonlyMap<K, V>): boolean {
  if ((xs === null)) {
    return null;
  } else if (m.has(head(xs))) {
    return true;
  } else {
    return xalAnyInMapP(tail(xs), m);
  }
}

/** Propagate needs-fuel backwards: f needs fuel if f is in cyc-map or calls any needs-fuel fn */
export function xalPropFuelPass(defuns: unknown, cg: unknown, nf: unknown, chg: unknown): unknown {
  if ((defuns === null)) {
    return cons(chg, nf);
  } else {
    const nm = al_at(head(defuns), 0n);
    if (nf.has(nm)) {
      return xalPropFuelPass(tail(defuns), cg, nf, chg);
    } else if (al_truthy(xalAnyInMapP(cg.get(nm), nf))) {
      return xalPropFuelPass(tail(defuns), cg, mapPut(nf, nm, true), true);
    } else {
      return xalPropFuelPass(tail(defuns), cg, nf, chg);
    }
  }
}

/** Iterates backwards fuel propagation to a fixed point (bounded by function count). */
export function xalPropFuelLoop(defuns: unknown, cg: unknown, nf: unknown, lim: unknown): unknown {
  if ((lim <= 0n)) {
    return nf;
  } else {
    const res = xalPropFuelPass(defuns, cg, nf, null);
    if ((head(res) === null)) {
      return tail(res);
    } else {
      return xalPropFuelLoop(defuns, cg, tail(res), al_wrap((lim - 1n)));
    }
  }
}

/**
 * Partition defuns:
 *  1) pure-nonfuel: not in nf (emitted in topological order, NO fuel arg)
 *  2) mutual-fuel: in cyc-map OR (in nf and called by some mutual-fuel fn)
 *  3) wrapper-fuel: in nf and not in mutual-fuel (emitted after mutual block)
 * Propagates mutual-block membership to fuel-using callees invoked by functions already in the mutual block.
 */
export function xalMarkMutualPass(defuns: unknown, cg: unknown, mut: unknown, nf: unknown, chg: unknown): unknown {
  if ((defuns === null)) {
    return cons(chg, mut);
  } else {
    const nm = al_at(head(defuns), 0n);
    if (mut.has(nm)) {
      const callees = cg.get(nm);
      return xalMarkMutualCallees(callees, mut, nf, tail(defuns), cg, chg);
    } else {
      return xalMarkMutualPass(tail(defuns), cg, mut, nf, chg);
    }
  }
}

/** Helper for xal-mark-mutual-pass scanning a single function's callee list for fuel-needing targets. */
export function xalMarkMutualCallees(callees: unknown, mut: unknown, nf: unknown, restDefuns: unknown, cg: unknown, chg: unknown): unknown {
  if ((callees === null)) {
    return xalMarkMutualPass(restDefuns, cg, mut, nf, chg);
  } else {
    const c = head(callees);
    if ((nf.has(c) && (!mut.has(c)))) {
      return xalMarkMutualCallees(tail(callees), mapPut(mut, c, true), nf, restDefuns, cg, true);
    } else {
      return xalMarkMutualCallees(tail(callees), mut, nf, restDefuns, cg, chg);
    }
  }
}

/** Computes the closure of functions that must be emitted inside Lean's `mutual ... end` block. */
export function xalMarkMutualLoop(defuns: unknown, cg: unknown, mut: unknown, nf: unknown, lim: unknown): unknown {
  if ((lim <= 0n)) {
    return mut;
  } else {
    const res = xalMarkMutualPass(defuns, cg, mut, nf, null);
    if ((head(res) === null)) {
      return tail(res);
    } else {
      return xalMarkMutualLoop(defuns, cg, tail(res), nf, al_wrap((lim - 1n)));
    }
  }
}

/**
 * Topological sort for acyclic subsets of defuns
 * Checks whether all tracked dependencies of a function or type have already been emitted.
 */
export function xalDepsReadyP<K, V>(deps: readonly K[], allowed: ReadonlyMap<K, V>, emitted: ReadonlyMap<K, V>): boolean {
  if ((deps === null)) {
    return true;
  } else {
    const d = head(deps);
    if ((allowed.has(d) && (!emitted.has(d)))) {
      return null;
    } else {
      return xalDepsReadyP(tail(deps), allowed, emitted);
    }
  }
}

/** Selects the first remaining function whose in-subset callees are already emitted, preserving source order. */
export function xalTopoPick(rem: unknown, allowed: unknown, emitted: unknown, cg: unknown, skipped: unknown): unknown {
  if ((rem === null)) {
    return cons(null, reverse(skipped));
  } else {
    const d = head(rem);
    const nm = al_at(d, 0n);
    if (al_truthy(xalDepsReadyP(cg.get(nm), allowed, emitted))) {
      return cons(d, xalAppendFast(reverse(skipped), tail(rem)));
    } else {
      return xalTopoPick(tail(rem), allowed, emitted, cg, cons(d, skipped));
    }
  }
}

/** Repeatedly picks ready definitions to topologically sort an acyclic subset of functions. */
export function xalTopoSortLoop(rem: unknown, allowed: unknown, emitted: unknown, cg: unknown, acc: unknown): unknown {
  if ((rem === null)) {
    return reverse(acc);
  } else {
    const d0 = head(rem);
    const nm0 = al_at(d0, 0n);
    if (al_truthy(xalDepsReadyP(cg.get(nm0), allowed, emitted))) {
      return xalTopoSortLoop(tail(rem), allowed, mapPut(emitted, nm0, true), cg, cons(d0, acc));
    } else {
      const pick = xalTopoPick(tail(rem), allowed, emitted, cg, [d0]);
      if ((head(pick) === null)) {
        return xalAppendFast(reverse(acc), rem);
      } else {
        const d = head(pick);
        const nm = al_at(d, 0n);
        return xalTopoSortLoop(tail(pick), allowed, mapPut(emitted, nm, true), cg, cons(d, acc));
      }
    }
  }
}

/** Indexes the names of a defun subset into a fast membership map for topological sorting. */
export function xalBuildAllowedMap(defuns: readonly unknown[], m: XalSymUSet): XalSymUSet {
  if ((defuns === null)) {
    return m;
  } else {
    return xalBuildAllowedMap(tail(defuns), mapPut(m, al_at(head(defuns), 0n), true));
  }
}

/** Emits an acyclic list of functions in callee-before-caller order required by Lean 4. */
export function xalTopoSort(defuns: unknown, cg: unknown): unknown {
  return xalTopoSortLoop(defuns, xalBuildAllowedMap(defuns, new Map()), new Map(), cg, null);
}

/**
 * Type Declaration Validation (duplicate variant / type names) & Dependency Topo-Sort
 * Rejects duplicate constructor names across `data` declarations to prevent ambiguous tag/pattern lowering.
 */
export function xalCheckDupVariantsInVs(tname: unknown, vs: unknown, seen: unknown): unknown {
  if ((vs === null)) {
    return cons(true, seen);
  } else {
    const vn = al_at(head(vs), 0n);
    if (seen.has(vn)) {
      return cons(
        null,
        ("duplicate data variant '" + String(vn) + "' in data " + String(tname) + " (already declared in " + String(seen.get(vn)) + ")")
      );
    } else {
      return xalCheckDupVariantsInVs(tname, tail(vs), mapPut(seen, vn, tname));
    }
  }
}

/** Validates that all struct/data type names and ADT constructor names are globally unique. */
export function xalCheckDupTdeclsLoop(tdecls: unknown, seenTypes: unknown, seenVariants: unknown): unknown {
  if ((tdecls === null)) {
    return cons(true, null);
  } else {
    const td = head(tdecls);
    const kind = head(td);
    const rec = tail(td);
    const tname = al_at(rec, 0n);
    if (seenTypes.has(tname)) {
      return cons(null, ("duplicate type declaration: " + String(tname)));
    } else {
      const st2 = mapPut(seenTypes, tname, true);
      if (al_eq(kind, sym("data"))) {
        return xalLetOk((vr(xalCheckDupVariantsInVs(tname, al_at(rec, 1n), seenVariants)))(), xalCheckDupTdeclsLoop(tail(tdecls), st2, vr));
      } else {
        return xalCheckDupTdeclsLoop(tail(tdecls), st2, seenVariants);
      }
    }
  }
}

/** Extracts the declared type name from a tagged `(struct . rec)` or `(data . rec)` declaration. */
export function xalTdeclName(td: unknown): unknown {
  return al_at(tail(td), 0n);
}

/** Maps every declared struct/data type name to t for type-dependency resolution. */
export function xalBuildTdeclNameMap(tdecls: readonly unknown[], m: XalSymUSet): XalSymUSet {
  if ((tdecls === null)) {
    return m;
  } else {
    return xalBuildTdeclNameMap(tail(tdecls), mapPut(m, xalTdeclName(head(tdecls)), true));
  }
}

/** Collects non-self references to user-declared types inside a single type expression. */
export function xalCollectTyDeps(ty: unknown, selfName: unknown, tmap: unknown, acc: unknown): unknown {
  if (symbolp(ty)) {
    if (((!(al_eq(ty, selfName))) && tmap.has(ty))) {
      return xalAddUniq(ty, acc);
    } else {
      return acc;
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)))) {
    return xalCollectTylistDeps(ty, selfName, tmap, acc);
  } else {
    return acc;
  }
}

/** Collects user-type dependencies across a list of field or argument type expressions. */
export function xalCollectTylistDeps(tys: unknown, selfName: unknown, tmap: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return acc;
  } else {
    return xalCollectTylistDeps(tail(tys), selfName, tmap, xalCollectTyDeps(head(tys), selfName, tmap, acc));
  }
}

/** Collects user-type dependencies referenced across all variants of a `data` declaration. */
export function xalCollectVariantsDeps(vs: unknown, selfName: unknown, tmap: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return acc;
  } else {
    return xalCollectVariantsDeps(tail(vs), selfName, tmap, xalCollectTylistDeps(al_at(head(vs), 2n), selfName, tmap, acc));
  }
}

/** Constructs the dependency graph among user-declared struct and data types for emission ordering. */
export function xalBuildTdeclDeps(tdecls: readonly unknown[], tmap: XalSymSet, depmap: XalSymListUMap): XalSymListUMap {
  if ((tdecls === null)) {
    return depmap;
  } else {
    const td = head(tdecls);
    const kind = head(td);
    const rec = tail(td);
    const tn = al_at(rec, 0n);
    const deps = (
      al_eq(kind, sym("data"))
        ? xalCollectVariantsDeps(al_at(rec, 1n), tn, tmap, null)
        : xalCollectTylistDeps(al_at(rec, 2n), tn, tmap, null)
    );
    return xalBuildTdeclDeps(tail(tdecls), tmap, mapPut(depmap, tn, deps));
  }
}

/** Picks the next struct/data declaration whose referenced user types have already been emitted. */
export function xalTdeclTopoPick(rem: unknown, allowed: unknown, emitted: unknown, depmap: unknown, skipped: unknown): unknown {
  if ((rem === null)) {
    return cons(null, reverse(skipped));
  } else {
    const td = head(rem);
    const tn = xalTdeclName(td);
    if (al_truthy(xalDepsReadyP(depmap.get(tn), allowed, emitted))) {
      return cons(td, xalAppendFast(reverse(skipped), tail(rem)));
    } else {
      return xalTdeclTopoPick(tail(rem), allowed, emitted, depmap, cons(td, skipped));
    }
  }
}

/** Topologically sorts type declarations and fails closed on cyclic mutual type dependencies. */
export function xalTdeclTopoSortLoop(rem: unknown, allowed: unknown, emitted: unknown, depmap: unknown, acc: unknown): unknown {
  if ((rem === null)) {
    return cons(true, reverse(acc));
  } else {
    const pick = xalTdeclTopoPick(rem, allowed, emitted, depmap, null);
    if ((head(pick) === null)) {
      return cons(null, ("cyclic type dependency involving: " + String(xalTdeclName(head(rem)))));
    } else {
      const td = head(pick);
      const tn = xalTdeclName(td);
      return xalTdeclTopoSortLoop(tail(pick), allowed, mapPut(emitted, tn, true), depmap, cons(td, acc));
    }
  }
}

/** Orders struct and data declarations so Lean sees every referenced type before its dependents. */
export function xalTopoSortTdecls(tdecls: unknown): unknown {
  const tmap = xalBuildTdeclNameMap(tdecls, new Map());
  const depmap = xalBuildTdeclDeps(tdecls, tmap, new Map());
  return xalTdeclTopoSortLoop(tdecls, tmap, new Map(), depmap, null);
}

/**
 * Pure-Int Expression Detector (for optional unboxed Int -> Int sibling emission)
 * Returns the 61-bit fixnum wrap modulus 2^61 computed via bigints to avoid fixnum overflow.
 */
export function xalFxModConst(): unknown {
  return ((1048576n * 1048576n) * 2097152n);
}

/** Returns the signed 61-bit fixnum half-range 2^60. */
export function xalFxHalfConst(): unknown {
  return ((1048576n * 1048576n) * 1048576n);
}

/** Recognizes division and modulo operators that require nonzero divisors for total Int companions. */
export function xalDivOpP(op: unknown): unknown {
  switch (op) {
    case sym("/"):
    {
      return true;
    }
    case sym("mod"):
    {
      return true;
    }
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Distinguishes fixnum division/modulo (whose divisor wraps mod 2^61) from unbounded division. */
export function xalFxDivOpP(op: unknown): unknown {
  switch (op) {
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Tests whether a literal divisor evaluates to zero (including multiples of 2^61 for fixnum ops). */
export function xalZeroLitP(expr: unknown, isFx: unknown): unknown {
  return (
    numberp(expr)
      ? (al_truthy(isFx) ? al_bool((al_mod(expr, xalFxModConst()) === 0n)) : al_bool((expr === 0n)))
      : null
  );
}

/** Confirms a divisor is a compile-time nonzero integer literal so unboxed Int lowering cannot divide by zero. */
export function xalNonzeroLitP(expr: unknown, isFx: unknown): unknown {
  return (numberp(expr) && al_bool((!(al_truthy(xalZeroLitP(expr, isFx))))));
}

/** Recognizes integer arithmetic/bitwise operators that strictly accept two arguments. */
export function xalIntBinOnlyOpP(op: unknown): unknown {
  switch (op) {
    case sym("/"):
    {
      return true;
    }
    case sym("mod"):
    {
      return true;
    }
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    case sym("fxand"):
    {
      return true;
    }
    case sym("fxor"):
    {
      return true;
    }
    case sym("fxxor"):
    {
      return true;
    }
    case sym("fxshl"):
    {
      return true;
    }
    case sym("fxshr"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Recognizes integer arithmetic and bitwise operators eligible for unboxed Lean `Int` companion emission. */
export function xalIntArithOpP(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return true;
    }
    case sym("-"):
    {
      return true;
    }
    case sym("*"):
    {
      return true;
    }
    case sym("/"):
    {
      return true;
    }
    case sym("mod"):
    {
      return true;
    }
    case sym("fx+"):
    {
      return true;
    }
    case sym("fx-"):
    {
      return true;
    }
    case sym("fx*"):
    {
      return true;
    }
    case sym("fx/"):
    {
      return true;
    }
    case sym("fxmod"):
    {
      return true;
    }
    case sym("fxand"):
    {
      return true;
    }
    case sym("fxor"):
    {
      return true;
    }
    case sym("fxxor"):
    {
      return true;
    }
    case sym("fxshl"):
    {
      return true;
    }
    case sym("fxshr"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Recognizes numeric comparison operators eligible as conditions inside unboxed `Int` expressions. */
export function xalIntCmpOpP(op: unknown): unknown {
  switch (op) {
    case sym("<"):
    {
      return true;
    }
    case sym(">"):
    {
      return true;
    }
    case sym("<="):
    {
      return true;
    }
    case sym(">="):
    {
      return true;
    }
    case sym("="):
    {
      return true;
    }
    case sym("fx<"):
    {
      return true;
    }
    case sym("fx>"):
    {
      return true;
    }
    case sym("fx<="):
    {
      return true;
    }
    case sym("fx>="):
    {
      return true;
    }
    case sym("fx="):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Checks whether an `if` test is a binary integer comparison over pure-Int subexpressions. */
export function xalPureIntCondP(expr: unknown, vars: unknown): unknown {
  return (
    pairp(expr)
      ? (
        symbolp(head(expr))
          ? (
            al_truthy(xalIntCmpOpP(head(expr)))
              ? (
                (xalProperListLen(expr) === 3n)
                  ? (al_truthy(xalPureIntExprP(nth(1n, expr), vars)) ? xalPureIntExprP(nth(2n, expr), vars) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Verifies that every argument expression in an integer operator call is pure-Int. */
export function xalPureIntArgsP(args: unknown, vars: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xalPureIntExprP(head(args), vars))) {
    return xalPureIntArgsP(tail(args), vars);
  } else {
    return null;
  }
}

/** Checks that all let/let* bindings in a pure-Int function have integer-compatible types and values. */
export function xalPureIntBindsP(binds: unknown, vars: unknown, seqP: unknown): unknown {
  if ((binds === null)) {
    return cons(true, vars);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xalProperListLen(b) === 2n)) ? xalLetLhsParts(head(b)) : null);
    if (((!(lp === null)) &&
      ((tail(lp) === null) || al_eq(xalScalarKind(tail(lp)), sym("int"))) &&
      al_truthy(xalPureIntExprP(head(tail(b)), vars)))) {
      return xalPureIntBindsP(tail(binds), (al_truthy(seqP) ? cons(head(lp), vars) : vars), seqP);
    } else {
      return cons(null, null);
    }
  }
}

/** Extracts bound variable names from a let binding list to extend the pure-Int variable environment. */
export function xalBindNames(binds: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return acc;
  } else {
    const b = head(binds);
    const vsym = (pairp(b) ? xalLetLhsSym(head(b)) : null);
    return xalBindNames(tail(binds), ((vsym === null) ? acc : cons(vsym, acc)));
  }
}

/** Decides whether an expression stays strictly within total unboxed `Int` arithmetic for companion emission. */
export function xalPureIntExprP(expr: unknown, vars: unknown): unknown {
  if (numberp(expr)) {
    return true;
  } else if (symbolp(expr)) {
    return al_bool((!(member(expr, vars) === null)));
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else if ((!al_truthy(xalProperListP(expr)))) {
    return null;
  } else {
    const hd = head(expr);
    const len_2 = xalProperListLen(expr);
    if (al_truthy(xalDivOpP(hd))) {
      return (
        (len_2 === 3n)
          ? (
            al_truthy(xalNonzeroLitP(nth(2n, expr), xalFxDivOpP(hd)))
              ? xalPureIntExprP(nth(1n, expr), vars)
              : null
          )
          : null
      );
    } else if (al_truthy(xalIntBinOnlyOpP(hd))) {
      return ((len_2 === 3n) ? xalPureIntArgsP(tail(expr), vars) : null);
    } else if (al_truthy(xalIntArithOpP(hd))) {
      return ((len_2 >= 2n) ? xalPureIntArgsP(tail(expr), vars) : null);
    } else if ((al_eq(hd, sym("if")) && (len_2 === 4n))) {
      return (
        al_truthy(xalPureIntCondP(nth(1n, expr), vars))
          ? (al_truthy(xalPureIntExprP(nth(2n, expr), vars)) ? xalPureIntExprP(nth(3n, expr), vars) : null)
          : null
      );
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) &&
      (len_2 === 3n) &&
      al_truthy(xalProperListP(head(tail(expr)))))) {
      return (
        al_truthy(xalLetBindsNoDupP(head(tail(expr)), new Map()))
          ? (() => {
            const rb = xalPureIntBindsP(head(tail(expr)), vars, null);
            return (
              al_truthy(head(rb))
                ? xalPureIntExprP(nth(2n, expr), xalBindNames(head(tail(expr)), vars))
                : null
            );
          })()
          : null
      );
    } else if ((al_eq(hd, sym("let*")) && (len_2 === 3n) && al_truthy(xalProperListP(head(tail(expr)))))) {
      const rb = xalPureIntBindsP(head(tail(expr)), vars, true);
      return (al_truthy(head(rb)) ? xalPureIntExprP(nth(2n, expr), tail(rb)) : null);
    } else {
      return null;
    }
  }
}

/** Tests whether a function has a single-expression pure-Int body eligible for an unboxed `_int` sibling. */
export function xalDefunPureIntP(d: unknown): unknown {
  const params = al_at(d, 1n);
  const body = al_at(d, 2n);
  return ((xalProperListLen(body) === 1n) ? xalPureIntExprP(head(body), params) : null);
}

/** Identifies Lean 4 reserved words, tactics, and kernel axioms that must be suffixed when sanitizing names. */
export function xalLeanKeywordP(s: unknown): unknown {
  const n = al_len(s);
  if (((n < 2n) || (n > 13n))) {
    return null;
  } else {
    switch (al_at(s, 0n)) {
      case 97n:
      {
        return (
          al_equal(s, "abbrev") ||
          (al_equal(s, "axiom") || (al_equal(s, "at") || (al_equal(s, "as") || al_equal(s, "admit"))))
        );
      }
      case 98n:
      {
        return al_equal(s, "by");
      }
      case 99n:
      {
        return (al_equal(s, "class") || (al_equal(s, "calc") || al_equal(s, "casesOn")));
      }
      case 100n:
      {
        return (al_equal(s, "def") || (al_equal(s, "do") || al_equal(s, "deriving")));
      }
      case 101n:
      {
        return (
          al_equal(s, "end") ||
          (
            al_equal(s, "else") ||
            (
              al_equal(s, "example") ||
              (al_equal(s, "extends") || (al_equal(s, "exists") || al_equal(s, "export")))
            )
          )
        );
      }
      case 102n:
      {
        return (
          al_equal(s, "fun") ||
          (
            al_equal(s, "for") ||
            (
              al_equal(s, "from") ||
              (al_equal(s, "fuel") || (al_equal(s, "false") || al_equal(s, "forall")))
            )
          )
        );
      }
      case 104n:
      {
        return (al_equal(s, "have") || al_equal(s, "hiding"));
      }
      case 105n:
      {
        return (
          al_equal(s, "if") ||
          (
            al_equal(s, "in") ||
            (
              al_equal(s, "import") ||
              (al_equal(s, "inductive") || (al_equal(s, "instance") || al_equal(s, "is")))
            )
          )
        );
      }
      case 108n:
      {
        return (al_equal(s, "let") || al_equal(s, "lemma"));
      }
      case 109n:
      {
        return (al_equal(s, "match") || (al_equal(s, "mutual") || al_equal(s, "macro")));
      }
      case 110n:
      {
        return (al_equal(s, "namespace") || (al_equal(s, "noncomputable") || al_equal(s, "noConfusion")));
      }
      case 111n:
      {
        return (al_equal(s, "open") || (al_equal(s, "opaque") || al_equal(s, "of")));
      }
      case 112n:
      {
        return (
          al_equal(s, "partial") ||
          (al_equal(s, "private") || (al_equal(s, "protected") || al_equal(s, "prop")))
        );
      }
      case 114n:
      {
        return (al_equal(s, "return") || (al_equal(s, "rec") || al_equal(s, "renaming")));
      }
      case 115n:
      {
        return (
          al_equal(s, "structure") ||
          (
            al_equal(s, "section") ||
            (
              al_equal(s, "show") ||
              (
                al_equal(s, "syntax") ||
                (al_equal(s, "set_option") || (al_equal(s, "sorry") || al_equal(s, "sorryAx")))
              )
            )
          )
        );
      }
      case 116n:
      {
        return (
          al_equal(s, "then") ||
          (
            al_equal(s, "theorem") ||
            (al_equal(s, "try") || (al_equal(s, "true") || (al_equal(s, "type") || al_equal(s, "to"))))
          )
        );
      }
      case 117n:
      {
        return (al_equal(s, "universe") || al_equal(s, "using"));
      }
      case 118n:
      {
        return al_equal(s, "variable");
      }
      case 119n:
      {
        return (al_equal(s, "with") || al_equal(s, "where"));
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Checks whether a byte is an ASCII alphanumeric or underscore allowed directly in Lean identifiers. */
export function xalIsIdentChar(c: unknown): unknown {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 95n)))
    )
  );
}

/** Translates Alien punctuation characters (`-`, `?`, `!`, `+`, etc.) into readable Lean identifier fragments. */
export function xalSanChar(c: unknown): unknown {
  if ((c === 45n)) {
    return "_";
  } else if ((c === 46n)) {
    return "_";
  } else if ((c === 47n)) {
    return "_";
  } else if ((c === 63n)) {
    return "_p";
  } else if ((c === 33n)) {
    return "_bang";
  } else if ((c === 43n)) {
    return "_plus";
  } else if ((c === 42n)) {
    return "_star";
  } else if ((c === 61n)) {
    return "_eq";
  } else if ((c === 60n)) {
    return "_lt";
  } else if ((c === 62n)) {
    return "_gt";
  } else {
    return ("_c" + String(c) + "_");
  }
}

/** Sanitizes each byte of a symbol name into a Lean-safe identifier string. */
export function xalSanLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (start === 0n))) {
      return s;
    } else {
      const acc1 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return bytesConcat(reverse(acc1));
    }
  } else {
    const c = al_at(s, i);
    if (al_truthy(xalIsIdentChar(c))) {
      return xalSanLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else {
      const acc1 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
      return xalSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xalSanChar(c), acc1));
    }
  }
}

/** Maps an Alien top-level or type symbol to a Lean 4 identifier while avoiding keywords and reserved prefixes. */
export function xalLeanIdent(sym_2: unknown): unknown {
  const raw = (symbolp(sym_2) ? String(sym_2) : sym_2);
  const san = xalSanLoop(raw, 0n, al_len(raw), 0n, null);
  const san1 = ((al_len(san) === 0n) ? "v_empty" : san);
  const c0 = al_at(san1, 0n);
  const san2 = (((c0 >= 48n) && (c0 <= 57n)) ? ("v_" + san1) : san1);
  const san3 = (
    (al_at(san2, 0n) === 95n)
      ? (
        (al_truthy(xalStrStartsWithP(san2, "__xal_")) ||
          al_truthy(xalStrStartsWithP(san2, "_xa_result")) ||
          al_truthy(xalStrStartsWithP(san2, "_h_req")) ||
          al_equal(san2, "_h") ||
          al_equal(san2, "_"))
          ? ("u" + san2)
          : san2
      )
      : san2
  );
  if (al_truthy(xalLeanKeywordP(san3))) {
    return (san3 + "_v");
  } else {
    return san3;
  }
}

/**
 * Encode lexical identifiers injectively in a namespace reserved by
 * xal-lean-ident. A local cannot capture a different local or an emitted helper.
 */
export function xalVarEncodeLoop(raw: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (start === 0n))) {
      return raw;
    } else {
      const acc1 = ((start < n) ? cons(al_sub(raw, start, n), acc) : acc);
      return bytesConcat(reverse(acc1));
    }
  } else {
    const byte = al_at(raw, i);
    if ((al_truthy(xalIsIdentChar(byte)) && (!(byte === 95n)))) {
      return xalVarEncodeLoop(raw, al_wrap((i + 1n)), n, start, acc);
    } else {
      const acc1 = ((i > start) ? cons(al_sub(raw, start, i), acc) : acc);
      return xalVarEncodeLoop(raw, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(("_" + String(byte) + "_"), acc1));
    }
  }
}

/** Encodes a local variable name injectively into the `__xal_var_` namespace so locals cannot clash or shadow helpers. */
export function xalLeanVar(sym_2: unknown): unknown {
  const raw = String(sym_2);
  return ("__xal_var_" + xalVarEncodeLoop(raw, 0n, al_len(raw), 0n, null));
}

/** Escapes quotes, backslashes, and control characters for Lean 4 string literals. */
export function xalEscLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (start === 0n))) {
      return s;
    } else {
      const acc1 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return bytesConcat(reverse(acc1));
    }
  } else {
    const c = al_at(s, i);
    const esc = (() => {
      switch (c) {
        case 34n:
        {
          return "\\\"";
        }
        case 92n:
        {
          return "\\\\";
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
      return xalEscLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else {
      const acc1 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
      return xalEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(esc, acc1));
    }
  }
}

/** Wraps an Alien string in escaped double quotes for Lean 4 source emission. */
export function xalLeanStr(s: unknown): unknown {
  return ("\"" + xalEscLoop(s, 0n, al_len(s), 0n, null) + "\"");
}

/**
 * Injective model tag of a data variant: the length-prefixed type name fixes the type/variant boundary, so
 * (data a_b (c)) and (data a (b_c)) get distinct tags (__data_3:a_b:c vs __data_1:a:b_c).  Only this prefix ever
 * starts a tag; every other AVal.err message is a short fixed word (type, div0, not-fixnum, ...).
 */
export function xalDataTag(ty: unknown, variant: unknown): unknown {
  return ("__data_" + String(al_len(String(ty))) + ":" + String(ty) + ":" + String(variant));
}

/** Formats a Lean 4 integer literal, parenthesizing negative numbers to prevent application precedence bugs. */
export function xalLeanInt(n: unknown): unknown {
  if ((n < 0n)) {
    return ("(" + String(n) + ")");
  } else {
    return String(n);
  }
}

/** Lists wildcard patterns for every `AVal` constructor to auto-generate off-diagonal `decAVal` branches. */
export function xalAvalCtorPats(): unknown {
  return [
    ".nil",
    ".int _",
    ".float _",
    ".str _",
    ".sym _",
    ".pair _ _",
    ".vec _",
    ".i64vec _",
    ".f64vec _",
    ".f32vec _",
    ".i32vec _",
    ".u8vec _",
    ".map _",
    ".err _"
  ];
}

/** Prebuild the two fixed fragments of each disequality clause, sharing them across the matrix. */
export function xalDecavalFragments(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xalDecavalFragments(tail(ps), cons(cons(("  | " + p + ", "), (p + " => isFalse (by intro h; cases h)\n")), acc));
  }
}

/** Emit the off-diagonal clauses in constructor order, omitting the shared diagonal entry. */
export function xalDecavalOffdiagInner(p1: unknown, all: unknown, acc: unknown): unknown {
  if ((all === null)) {
    return acc;
  } else {
    const p2 = head(all);
    return xalDecavalOffdiagInner(p1, tail(all), (al_eq(p1, p2) ? acc : cons(tail(p2), cons(head(p1), acc))));
  }
}

/** Assemble the complete matrix in one final join to keep Lean branch order stable. */
export function xalDecavalOffdiagLoop(ps: unknown, all: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalDecavalOffdiagLoop(tail(ps), all, xalDecavalOffdiagInner(head(ps), all, acc));
  }
}

/** Generate every distinct constructor case so `DecidableEq AVal` needs no overlapping catch-all. */
export function xalEmitDecavalOffdiag(): unknown {
  const ps = xalDecavalFragments(xalAvalCtorPats(), null);
  return xalDecavalOffdiagLoop(ps, ps, null);
}

/** Emits the shared Lean 4 core prelude body (AVal, decidable equality, runtime helpers, and map lemmas) with zero sorry. */
export function xalEmitPreludeBody(): unknown {
  return bytesConcat(
    [
      "set_option linter.unusedVariables false\n\n",
      "inductive AVal where\n",
      "  | nil : AVal\n",
      "  | int : Int -> AVal\n",
      "  | float : UInt64 -> AVal\n",
      "  | str : String -> AVal\n",
      "  | sym : String -> AVal\n",
      "  | pair : AVal -> AVal -> AVal\n",
      "  | vec : List AVal -> AVal\n",
      "  | i64vec : List Int -> AVal\n",
      "  | f64vec : List UInt64 -> AVal\n",
      "  | f32vec : List UInt32 -> AVal\n",
      "  | i32vec : List Int -> AVal\n",
      "  | u8vec : List Int -> AVal\n",
      "  | map : List (AVal × AVal) -> AVal\n",
      "  | err : String -> AVal\n",
      "  deriving Repr, BEq\n\n",
      "mutual\n",
      "def decAVal : (a b : AVal) -> Decidable (a = b)\n",
      "  | .nil, .nil => isTrue rfl\n",
      "  | .int a, .int b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .float a, .float b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .str a, .str b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .sym a, .sym b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .pair a1 a2, .pair b1 b2 =>\n",
      "    match decAVal a1 b1, decAVal a2 b2 with\n",
      "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
      "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
      "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
      "  | .vec xs, .vec ys =>\n",
      "    match decAValList xs ys with\n",
      "    | isTrue h => isTrue (by subst h; rfl)\n",
      "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .i64vec xs, .i64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .f64vec xs, .f64vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .f32vec xs, .f32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .i32vec xs, .i32vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .u8vec xs, .u8vec ys => if h : xs = ys then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .map xs, .map ys =>\n",
      "    match decAValPairs xs ys with\n",
      "    | isTrue h => isTrue (by subst h; rfl)\n",
      "    | isFalse h => isFalse (by intro he; cases he; exact h rfl)\n",
      "  | .err a, .err b => if h : a = b then isTrue (by subst h; rfl) else isFalse (by intro he; cases he; exact h rfl)\n",
      xalEmitDecavalOffdiag(),
      "def decAValList : (xs ys : List AVal) -> Decidable (xs = ys)\n",
      "  | [], [] => isTrue rfl\n",
      "  | x :: xs, y :: ys =>\n",
      "    match decAVal x y, decAValList xs ys with\n",
      "    | isTrue h1, isTrue h2 => isTrue (by subst h1; subst h2; rfl)\n",
      "    | isFalse h1, _ => isFalse (by intro he; cases he; exact h1 rfl)\n",
      "    | _, isFalse h2 => isFalse (by intro he; cases he; exact h2 rfl)\n",
      "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
      "def decAValPairs : (xs ys : List (AVal × AVal)) -> Decidable (xs = ys)\n",
      "  | [], [] => isTrue rfl\n",
      "  | (k1, v1) :: xs, (k2, v2) :: ys =>\n",
      "    match decAVal k1 k2, decAVal v1 v2, decAValPairs xs ys with\n",
      "    | isTrue hk, isTrue hv, isTrue hr => isTrue (by subst hk; subst hv; subst hr; rfl)\n",
      "    | isFalse hk, _, _ => isFalse (by intro he; cases he; exact hk rfl)\n",
      "    | _, isFalse hv, _ => isFalse (by intro he; cases he; exact hv rfl)\n",
      "    | _, _, isFalse hr => isFalse (by intro he; cases he; exact hr rfl)\n",
      "  | [], _ :: _ | _ :: _, [] => isFalse (by intro h; cases h)\n",
      "end\n\n",
      "instance : DecidableEq AVal := decAVal\n\n",
      "instance : Inhabited AVal := ⟨AVal.nil⟩\n",
      "-- Kernel-opaque marker for results the model cannot represent faithfully (e.g. the runtime returns a\n",
      "-- byte string that is not valid UTF-8, or prints a float). The kernel cannot unfold it, so no theorem\n",
      "-- can depend on its value. NOTE: compiled #eval yields the Inhabited default (nil) for it -- never treat\n",
      "-- an #eval of an expression that reaches aUnmodelled as the program's value.\n",
      "opaque aUnmodelled (tag : String) (v : AVal) : AVal\n\n",
      "-- Typed-model result of + - * / mod over two UNVALIDATED ints (ADT payloads, container elements, generic\n",
      "-- fields): float op float does not trap at runtime (1.5 - 1.5 = 0.0, which no literal 0 matches), so no integer\n",
      "-- identity may hold. Built on the kernel-opaque aUnmodelled, the kernel cannot evaluate it.\n",
      "def aUtdInt (op : String) (a b : Int) : Int :=\n",
      "  match aUnmodelled op (AVal.pair (AVal.int a) (AVal.int b)) with\n",
      "  | AVal.int n => n\n",
      "  | _ => 0\n\n",
      "abbrev aTrue : AVal := AVal.sym \"t\"\n",
      "@[simp] def aBool (b : Bool) : AVal := if b then aTrue else AVal.nil\n",
      "@[simp] def aTruth : AVal -> Bool | AVal.nil => false | _ => true\n",
      "@[simp] def aIsErr : AVal -> Bool | AVal.err _ => true | _ => false\n",
      "@[simp] theorem aTruth_aBool (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl\n\n",
      "@[simp] def aAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a + b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a + Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
      "@[simp] def aSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a - b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a - Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
      "@[simp] def aMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => AVal.int (a * b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a * Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
      "@[simp] def aDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fdiv a b) | AVal.float a, AVal.float b => AVal.float (Float.ofBits a / Float.ofBits b).toBits | _, _ => AVal.err \"type\"\n",
      "@[simp] def aMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if b == 0 then AVal.err \"div0\" else AVal.int (Int.fmod a b) | _, _ => AVal.err \"type\"\n",
      "abbrev aFxModVal : Int := 2305843009213693952\n",
      "abbrev aFxHalf   : Int := 1152921504606846976\n",
      "@[simp] def aIsFix (n : Int) : Bool := decide (n >= -aFxHalf ∧ n < aFxHalf)\n",
      "@[simp] def aFxWrap (n : Int) : Int :=\n",
      "  let m := Int.emod n aFxModVal\n",
      "  if m >= aFxHalf then m - aFxModVal else m\n",
      "@[simp] def aFxAddInt (a b : Int) : Int := aFxWrap (aFxWrap a + aFxWrap b)\n",
      "@[simp] def aFxSubInt (a b : Int) : Int := aFxWrap (aFxWrap a - aFxWrap b)\n",
      "@[simp] def aFxMulInt (a b : Int) : Int := aFxWrap (aFxWrap a * aFxWrap b)\n",
      "@[simp] def aFxDivInt (a b : Int) : Int :=\n",
      "  let b' := aFxWrap b\n",
      "  if b' == 0 then 0 else aFxWrap (Int.fdiv (aFxWrap a) b')\n",
      "@[simp] def aFxModInt (a b : Int) : Int :=\n",
      "  let b' := aFxWrap b\n",
      "  if b' == 0 then 0 else aFxWrap (Int.fmod (aFxWrap a) b')\n",
      "@[simp] def aFxAndInt (a b : Int) : Int :=\n",
      "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat &&& (Int.emod b aFxModVal).toNat))\n",
      "@[simp] def aFxOrInt (a b : Int) : Int :=\n",
      "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ||| (Int.emod b aFxModVal).toNat))\n",
      "@[simp] def aFxXorInt (a b : Int) : Int :=\n",
      "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat ^^^ (Int.emod b aFxModVal).toNat))\n",
      "@[simp] def aFxShlInt (a b : Int) : Int :=\n",
      "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
      "  aFxWrap (Int.ofNat ((Int.emod a aFxModVal).toNat <<< s))\n",
      "@[simp] def aFxShrInt (a b : Int) : Int :=\n",
      "  let s := (Int.emod (aFxWrap b) 64).toNat\n",
      "  aFxWrap (Int.fdiv (aFxWrap a) ((2 : Int) ^ s))\n",
      "@[simp] def aFxAdd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAddInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxSub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxSubInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxMul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxMulInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxDiv : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fdiv a b)) | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxMod : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if !(aIsFix a && aIsFix b) then AVal.err \"not-fixnum\" else if b == 0 then AVal.err \"div0\" else AVal.int (aFxWrap (Int.fmod a b)) | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxAnd : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxAndInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxOr  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxOrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxXor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxXorInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxShl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShlInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxShr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then AVal.int (aFxShrInt a b) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxShlLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShlInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxShrLit : AVal -> Int -> AVal | AVal.int a, k => if aIsFix a then AVal.int (aFxShrInt a k) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a < b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a < Float.ofBits b) | _, _ => AVal.err \"type\"\n",
      "@[simp] def aGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a > b)) | AVal.float a, AVal.float b => aBool (Float.ofBits b < Float.ofBits a) | _, _ => AVal.err \"type\"\n",
      "@[simp] def aLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a <= b)) | _, _ => AVal.err \"type\"\n",
      "@[simp] def aGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a >= b)) | _, _ => AVal.err \"type\"\n",
      "@[simp] def aNumEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide (a = b)) | AVal.float a, AVal.float b => aBool (Float.ofBits a == Float.ofBits b) | _, _ => AVal.err \"type\"\n",
      "@[simp] def aFxLt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a < b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxGt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a > b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxLe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a <= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxGe : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a >= b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aFxEq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else AVal.err \"not-fixnum\" | _, _ => AVal.err \"not-fixnum\"\n",
      "@[simp] def aEq : AVal -> AVal -> AVal\n",
      "  | AVal.nil, AVal.nil => aTrue\n",
      "  | AVal.sym a, AVal.sym b => aBool (decide (a = b))\n",
      "  | AVal.int a, AVal.int b => if aIsFix a && aIsFix b then aBool (decide (a = b)) else if aIsFix a || aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
      "  | AVal.nil, _ | _, AVal.nil | AVal.sym _, _ | _, AVal.sym _ => AVal.nil\n",
      "  | AVal.int a, _ => if aIsFix a then AVal.nil else AVal.err \"eq-bigint\"\n",
      "  | _, AVal.int b => if aIsFix b then AVal.nil else AVal.err \"eq-bigint\"\n",
      "  | _, _ => AVal.err \"eq-heap\"\n",
      "@[simp] def aPairListAny (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
      "  | [] => false\n",
      "  | hd :: tl => p hd || aPairListAny p tl\n",
      "@[simp] def aPairListAll (p : AVal × AVal -> Bool) : List (AVal × AVal) -> Bool\n",
      "  | [] => true\n",
      "  | hd :: tl => p hd && aPairListAll p tl\n",
      "@[simp] def aF64ListEq : List UInt64 -> List UInt64 -> Bool\n",
      "  | [], [] => true\n",
      "  | x :: xs, y :: ys => (Float.ofBits x == Float.ofBits y) && aF64ListEq xs ys\n",
      "  | _, _ => false\n",
      "@[simp] def aF32ListEq : List UInt32 -> List UInt32 -> Bool\n",
      "  | [], [] => true\n",
      "  | x :: xs, y :: ys => ((Float32.ofBits x).toFloat == (Float32.ofBits y).toFloat) && aF32ListEq xs ys\n",
      "  | _, _ => false\n",
      "mutual\n",
      "@[simp] def aValEq : AVal -> AVal -> Bool\n",
      "  | .nil, .nil => true\n",
      "  | .int a, .int b => decide (a = b)\n",
      "  | .float a, .float b => Float.ofBits a == Float.ofBits b\n",
      "  | .str a, .str b => decide (a = b)\n",
      "  | .sym a, .sym b => decide (a = b)\n",
      "  | .pair a1 a2, .pair b1 b2 => aValEq a1 b1 && aValEq a2 b2\n",
      "  | .vec xs, .vec ys => aValListEq xs ys\n",
      "  | .i64vec xs, .i64vec ys => decide (xs = ys)\n",
      "  | .f64vec xs, .f64vec ys => aF64ListEq xs ys\n",
      "  | .f32vec xs, .f32vec ys => aF32ListEq xs ys\n",
      "  | .i32vec xs, .i32vec ys => decide (xs = ys)\n",
      "  | .u8vec xs, .u8vec ys => decide (xs = ys)\n",
      "  | .map xs, .map ys => aMapFwdEq xs ys && aPairListAll (fun q => aMapMemEq xs q.1 q.2) ys\n",
      "  | .err a, .err b => decide (a = b)\n",
      "  | _, _ => false\n",
      "@[simp] def aValListEq : List AVal -> List AVal -> Bool\n",
      "  | [], [] => true\n",
      "  | x :: xs, y :: ys => aValEq x y && aValListEq xs ys\n",
      "  | _, _ => false\n",
      "@[simp] def aMapFwdEq : List (AVal × AVal) -> List (AVal × AVal) -> Bool\n",
      "  | [], _ => true\n",
      "  | (k, v) :: rest, ys => aPairListAny (fun q => aValEq k q.1 && aValEq v q.2) ys && aMapFwdEq rest ys\n",
      "@[simp] def aMapMemEq : List (AVal × AVal) -> AVal -> AVal -> Bool\n",
      "  | [], _, _ => false\n",
      "  | (k, v) :: rest, k', v' => (aValEq k k' && aValEq v v') || aMapMemEq rest k' v'\n",
      "end\n",
      "@[simp] def aF64IsNaN (b : UInt64) : Bool :=\n",
      "  ((b &&& (0x7FF0000000000000 : UInt64)) == (0x7FF0000000000000 : UInt64)) &&\n",
      "  ((b &&& (0x000FFFFFFFFFFFFF : UInt64)) != (0 : UInt64))\n",
      "@[simp] def aF32IsNaN (b : UInt32) : Bool :=\n",
      "  ((b &&& (0x7F800000 : UInt32)) == (0x7F800000 : UInt32)) &&\n",
      "  ((b &&& (0x007FFFFF : UInt32)) != (0 : UInt32))\n",
      "@[simp] def aF64ListHasNaN : List UInt64 -> Bool\n",
      "  | [] => false\n",
      "  | x :: xs => aF64IsNaN x || aF64ListHasNaN xs\n",
      "@[simp] def aF32ListHasNaN : List UInt32 -> Bool\n",
      "  | [] => false\n",
      "  | x :: xs => aF32IsNaN x || aF32ListHasNaN xs\n",
      "mutual\n",
      "@[simp] def aHasNaN : AVal -> Bool\n",
      "  | .float b => aF64IsNaN b\n",
      "  | .f64vec xs => aF64ListHasNaN xs\n",
      "  | .f32vec xs => aF32ListHasNaN xs\n",
      "  | .pair a b => aHasNaN a || aHasNaN b\n",
      "  | .vec xs => aHasNaNList xs\n",
      "  | .map xs => aHasNaNPairs xs\n",
      "  | _ => false\n",
      "@[simp] def aHasNaNList : List AVal -> Bool\n",
      "  | [] => false\n",
      "  | x :: xs => aHasNaN x || aHasNaNList xs\n",
      "@[simp] def aHasNaNPairs : List (AVal × AVal) -> Bool\n",
      "  | [] => false\n",
      "  | (k, v) :: xs => aHasNaN k || aHasNaN v || aHasNaNPairs xs\n",
      "end\n",
      "@[simp] def aEqual (a b : AVal) : AVal :=\n",
      "  if aHasNaN a || aHasNaN b then aUnmodelled \"equal-nan\" (AVal.pair a b) else aBool (aValEq a b)\n",
      "@[simp] def aCaseHit (sc : AVal) (ks : List AVal) : AVal := aBool (ks.any (fun k => aValEq sc k))\n\n",
      "@[simp] def aCons (h t : AVal) : AVal := AVal.pair h t\n",
      "@[simp] def aCar : AVal -> AVal | AVal.pair h _ => h | _ => AVal.nil\n",
      "@[simp] def aListHeadOr : AVal -> AVal -> AVal | AVal.pair h _, _ => h | AVal.nil, d => d | _, _ => AVal.err \"list-head-or\"\n",
      "@[simp] def aCdr : AVal -> AVal | AVal.pair _ t => t | _ => AVal.nil\n",
      "@[simp] def aCadr (x : AVal) : AVal := aCar (aCdr x)\n",
      "@[simp] def aCddr (x : AVal) : AVal := aCdr (aCdr x)\n",
      "@[simp] def aCaar (x : AVal) : AVal := aCar (aCar x)\n",
      "@[simp] def aCdar (x : AVal) : AVal := aCdr (aCar x)\n",
      "@[simp] def aList : List AVal -> AVal | [] => AVal.nil | h :: t => AVal.pair h (aList t)\n",
      "@[simp] def aNull : AVal -> AVal | AVal.nil => aTrue | _ => AVal.nil\n",
      "@[simp] def aNot (x : AVal) : AVal := aBool (!aTruth x)\n",
      "@[simp] def aPairp : AVal -> AVal | AVal.pair _ _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aNumP : AVal -> AVal | AVal.int _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aSymP : AVal -> AVal | AVal.sym _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aStrP : AVal -> AVal | AVal.str _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aVecP : AVal -> AVal | AVal.vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aI64VecP : AVal -> AVal | AVal.i64vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aF64VecP : AVal -> AVal | AVal.f64vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aF32VecP : AVal -> AVal | AVal.f32vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aI32VecP : AVal -> AVal | AVal.i32vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aU8VecP : AVal -> AVal | AVal.u8vec _ => aTrue | _ => AVal.nil\n",
      "@[simp] def aMapP : AVal -> AVal | AVal.map _ => aTrue | _ => AVal.nil\n\n",
      "-- Keep common scalar keys reducible in kernel computations. Compound keys use native structural equality.\n",
      "@[simp] def aKeyEq : AVal -> AVal -> Bool\n",
      "  | .sym x, .sym y | .str x, .str y => decide (x = y)\n",
      "  | .int x, .int y => decide (x = y)\n",
      "  | .nil, .nil => true\n",
      "  | x, y => aValEq x y\n",
      "@[simp] def aMapEmpty : AVal := AVal.map []\n",
      "@[simp] def aMapGetList (k : AVal) : List (AVal × AVal) -> AVal\n",
      "  | [] => AVal.nil\n",
      "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetList k rest\n",
      "@[simp] def aMapGet : AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-get-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetList k kvs\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aMapGetOrList (k d : AVal) : List (AVal × AVal) -> AVal\n",
      "  | [] => d\n",
      "  | (k', v') :: rest => if aKeyEq k k' then v' else aMapGetOrList k d rest\n",
      "@[simp] def aMapGetOr : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k, d => if aHasNaN k then aUnmodelled \"map-get-or-nan\" (AVal.pair (AVal.map kvs) k) else aMapGetOrList k d kvs\n",
      "  | _, _, _ => AVal.err \"map-get-or\"\n",
      "@[simp] def aMapRemoveList (k : AVal) : List (AVal × AVal) -> List (AVal × AVal)\n",
      "  | [] => []\n",
      "  | (k', v') :: rest => if aKeyEq k k' then aMapRemoveList k rest else (k', v') :: aMapRemoveList k rest\n",
      "@[simp] def aMapPut : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair (AVal.map kvs) (AVal.pair k v)) else AVal.map ((k, v) :: aMapRemoveList k kvs)\n",
      "  | m, k, v => if aHasNaN k then aUnmodelled \"map-put-nan\" (AVal.pair m (AVal.pair k v)) else AVal.map [(k, v)]\n",
      "@[simp] def aMapHasList (k : AVal) : List (AVal × AVal) -> Bool\n",
      "  | [] => false\n",
      "  | (k', _) :: rest => if aKeyEq k k' then true else aMapHasList k rest\n",
      "@[simp] def aMapHas : AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-has-nan\" (AVal.pair (AVal.map kvs) k) else aBool (aMapHasList k kvs)\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aMapDel : AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k => if aHasNaN k then aUnmodelled \"map-del-nan\" (AVal.pair (AVal.map kvs) k) else AVal.map (aMapRemoveList k kvs)\n",
      "  | _, _ => AVal.map []\n",
      "@[simp] def aMapLen : AVal -> AVal | AVal.map kvs => AVal.int kvs.length | _ => AVal.nil\n",
      "-- Distinct key classes share no matching stored key.\n",
      "def aKeysDisjoint (k1 k2 : AVal) : Prop :=\n",
      "  aKeyEq k2 k1 = false ∧ ∀ key, aKeyEq k1 key = true → aKeyEq k2 key = false\n",
      "@[simp] theorem aMapGetList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
      "    aMapGetList k2 (aMapRemoveList k1 kvs) = aMapGetList k2 kvs := by\n",
      "  induction kvs with\n",
      "  | nil => rfl\n",
      "  | cons hd tl ih =>\n",
      "    obtain ⟨k, v⟩ := hd\n",
      "    cases hk : aKeyEq k1 k with\n",
      "    | false => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, ih]\n",
      "    | true => simp [-aKeyEq, aMapGetList, aMapRemoveList, hk, h.2 k hk, ih]\n",
      "@[simp] theorem aMapGetOrList_remove_ne (k1 k2 d : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
      "    aMapGetOrList k2 d (aMapRemoveList k1 kvs) = aMapGetOrList k2 d kvs := by\n",
      "  induction kvs with\n",
      "  | nil => rfl\n",
      "  | cons hd tl ih =>\n",
      "    obtain ⟨k, v⟩ := hd\n",
      "    cases hk : aKeyEq k1 k with\n",
      "    | false => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, ih]\n",
      "    | true => simp [-aKeyEq, aMapGetOrList, aMapRemoveList, hk, h.2 k hk, ih]\n",
      "@[simp] theorem aMapHasList_remove_ne (k1 k2 : AVal) (kvs : List (AVal × AVal)) (h : aKeysDisjoint k1 k2) :\n",
      "    aMapHasList k2 (aMapRemoveList k1 kvs) = aMapHasList k2 kvs := by\n",
      "  induction kvs with\n",
      "  | nil => rfl\n",
      "  | cons hd tl ih =>\n",
      "    obtain ⟨k, v⟩ := hd\n",
      "    cases hk : aKeyEq k1 k with\n",
      "    | false => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, ih]\n",
      "    | true => simp [-aKeyEq, aMapHasList, aMapRemoveList, hk, h.2 k hk, ih]\n",
      "-- aVecRaw: raw element read (used only by data-constructor tag tests). A data-constructor tag is a runtime-assigned\n",
      "-- numeric id (compilation dependent, printed as a number), modelled by the err marker `AVal.err tag`; aVecRef therefore\n",
      "-- returns the kernel-opaque aUnmodelled for any err element (a data tag, or the product of a trap).\n",
      "@[simp] def aVecRaw : AVal -> AVal -> AVal\n",
      "  | AVal.err e, _ => AVal.err e\n",
      "  | AVal.vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil else (xs[ridx.toNat]?.getD AVal.nil)\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aVecRef (v i : AVal) : AVal :=\n",
      "  match aVecRaw v i with\n",
      "  | AVal.err _ => aUnmodelled \"vec-ref-err\" (AVal.pair v i)\n",
      "  | x => x\n",
      "@[simp] def aVecGetOr (v i d : AVal) : AVal :=\n",
      "  match v, i with\n",
      "  | AVal.err _, _ => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
      "  | AVal.vec xs, AVal.int idx =>\n",
      "    let ridx := if idx < 0 then idx + Int.ofNat xs.length else idx\n",
      "    if ridx < 0 then d\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | none => d\n",
      "      | some (AVal.err _) => aUnmodelled \"vec-get-or-err\" (AVal.pair v i)\n",
      "      | some x => x\n",
      "  | AVal.vec _, _ => AVal.err \"vec-get-or-index\"\n",
      "  | _, _ => AVal.err \"vec-get-or-vec\"\n",
      "@[simp] def aVecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.vec xs, AVal.int i, v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.vec xs else AVal.vec (xs.set ridx.toNat v)\n",
      "  | x, _, _ => x\n",
      "@[simp] def aVecLen : AVal -> AVal | AVal.vec xs => AVal.int xs.length | _ => AVal.nil\n",
      "-- Typed i64 range guards (runtime: a typed i64 parameter / return / struct or data field outside the 61-bit fixnum range\n",
      "-- raises \"i64 overflow\"; all-i64 (raw) struct fields accept the full signed 64-bit range; a non-integer raises a type\n",
      "-- error).  A violated guard yields the unspecified-behaviour marker AVal.err.\n",
      "@[simp] def aIn61 : AVal -> Bool\n",
      "  | AVal.int n => decide (-1152921504606846976 <= n ∧ n <= 1152921504606846975)\n",
      "  | _ => false\n",
      "@[simp] def aIn64 : AVal -> Bool\n",
      "  | AVal.int n => decide (-9223372036854775808 <= n ∧ n <= 9223372036854775807)\n",
      "  | _ => false\n",
      "@[simp] def aGuard (ok : Bool) (v : AVal) : AVal := if ok then v else AVal.err \"i64-range\"\n",
      "@[simp] def aRet61 (v : AVal) : AVal := if aIn61 v then v else AVal.err \"i64-range\"\n",
      "@[simp] def aI64VecMake : AVal -> AVal -> AVal\n",
      "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i64vec (List.replicate n.toNat v)\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aPairListToInts : AVal -> List Int\n",
      "  | AVal.pair (AVal.int h) t => h :: aPairListToInts t\n",
      "  | AVal.pair _ t => 0 :: aPairListToInts t\n",
      "  | _ => []\n",
      "@[simp] def aI64VecFromList (xs : AVal) : AVal := AVal.i64vec (aPairListToInts xs)\n",
      "@[simp] def aI64VecLen : AVal -> AVal | AVal.i64vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
      "@[simp] def aI64VecRef : AVal -> AVal -> AVal\n",
      "  | AVal.i64vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | some v => AVal.int v\n",
      "      | none => AVal.nil\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aI64VecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.i64vec xs, AVal.int i, AVal.int v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.i64vec xs else AVal.i64vec (xs.set ridx.toNat v)\n",
      "  | x, _, _ => x\n",
      "@[simp] def aSumInts : List Int -> Int\n",
      "  | [] => 0\n",
      "  | n :: rest => n + aSumInts rest\n",
      "@[simp] def aI64VecSum : AVal -> AVal | AVal.i64vec xs => AVal.int (aSumInts xs) | _ => AVal.err \"type\"\n",
      "@[simp] def aI64VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
      "@[simp] def aI64VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat v\n",
      "@[simp] def aI64VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then 0 else (xs[ridx.toNat]?.getD 0)\n",
      "@[simp] def aI64VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then xs else xs.set ridx.toNat v\n",
      "@[simp] theorem aI64VecLenTyped_set (xs : List Int) (i v : Int) :\n",
      "    aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by\n",
      "  unfold aI64VecLenTyped aI64VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
      "@[simp] def aValToFloat : AVal -> Float\n",
      "  | AVal.float bits => Float.ofBits bits\n",
      "  | AVal.int n => Int.toFloat n\n",
      "  | _ => 0.0\n",
      "@[simp] def aValToF64Bits (v : AVal) : UInt64 := (aValToFloat v).toBits\n",
      "@[simp] def aF64VecRef : AVal -> AVal -> AVal\n",
      "  | AVal.f64vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | some b => AVal.float b\n",
      "      | none => AVal.nil\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aF64VecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.f64vec xs, AVal.int i, v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.f64vec xs else AVal.f64vec (xs.set ridx.toNat (aValToF64Bits v))\n",
      "  | x, _, _ => x\n",
      "-- Round an integer's magnitude directly to f32, using the significand's low bit for ties.\n",
      "@[simp] def aIntToF32Bits (n : Int) : UInt32 :=\n",
      "  let mag := n.natAbs\n",
      "  let e := mag.log2\n",
      "  let sign : Nat := if n < 0 then 2147483648 else 0\n",
      "  if mag = 0 then 0\n",
      "  else if e > 127 then UInt32.ofNat (sign + 2139095040)\n",
      "  else\n",
      "    let step := 2 ^ (e - 23)\n",
      "    let q := mag / step\n",
      "    let r := mag % step\n",
      "    let mant := if e < 23 then q * 2 ^ (23 - e)\n",
      "                else if 2 * r > step ∨ (2 * r = step ∧ q % 2 = 1) then q + 1 else q\n",
      "    UInt32.ofNat (sign + (e + 126) * 8388608 + mant)\n",
      "@[simp] def aIntToF32Float (n : Int) : Float := (Float32.ofBits (aIntToF32Bits n)).toFloat\n",
      "@[simp] def aValToF32Bits : AVal -> UInt32\n",
      "  | AVal.int n => aIntToF32Bits n\n",
      "  | v => (aValToFloat v).toFloat32.toBits\n",
      "@[simp] def aI32Wrap (n : Int) : Int :=\n",
      "  let m := n % 4294967296\n",
      "  if m >= 2147483648 then m - 4294967296 else m\n",
      "@[simp] def aU8Wrap (n : Int) : Int := n % 256\n",
      "@[simp] def aF32VecMake : AVal -> AVal -> AVal\n",
      "  | AVal.int n, v => if n < 0 then AVal.nil else AVal.f32vec (List.replicate n.toNat (aValToF32Bits v))\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aPairListToF32Bits : AVal -> List UInt32\n",
      "  | AVal.pair h t => aValToF32Bits h :: aPairListToF32Bits t\n",
      "  | _ => []\n",
      "@[simp] def aF32VecFromList (xs : AVal) : AVal := AVal.f32vec (aPairListToF32Bits xs)\n",
      "@[simp] def aF32VecLen : AVal -> AVal | AVal.f32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
      "@[simp] def aF32VecRef : AVal -> AVal -> AVal\n",
      "  | AVal.f32vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | some b => AVal.float (Float32.ofBits b).toFloat.toBits\n",
      "      | none => AVal.nil\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aF32VecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.f32vec xs, AVal.int i, v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.f32vec xs else AVal.f32vec (xs.set ridx.toNat (aValToF32Bits v))\n",
      "  | x, _, _ => x\n",
      "@[simp] def aF32VecAdd : AVal -> AVal -> AVal\n",
      "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
      "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
      "    else AVal.f32vec (List.zipWith (fun a b => (Float32.ofBits a + Float32.ofBits b).toBits) xs ys)\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aF32VecScale : AVal -> AVal -> AVal\n",
      "  | AVal.f32vec xs, s =>\n",
      "    let sb := aValToF32Bits s\n",
      "    AVal.f32vec (xs.map (fun a => (Float32.ofBits a * Float32.ofBits sb).toBits))\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aF32VecDot : AVal -> AVal -> AVal\n",
      "  | AVal.f32vec xs, AVal.f32vec ys =>\n",
      "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
      "    else AVal.float (List.foldl (fun acc p => acc + (Float32.ofBits p.1).toFloat * (Float32.ofBits p.2).toFloat) 0.0 (xs.zip ys)).toBits\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aF32VecSum : AVal -> AVal\n",
      "  | AVal.f32vec xs => AVal.float (xs.foldl (fun acc b => acc + (Float32.ofBits b).toFloat) 0.0).toBits\n",
      "  | _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecMake : AVal -> AVal -> AVal\n",
      "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.i32vec (List.replicate n.toNat (aI32Wrap v))\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aPairListToI32s : AVal -> List Int\n",
      "  | AVal.pair (AVal.int h) t => aI32Wrap h :: aPairListToI32s t\n",
      "  | AVal.pair _ t => 0 :: aPairListToI32s t\n",
      "  | _ => []\n",
      "@[simp] def aI32VecFromList (xs : AVal) : AVal := AVal.i32vec (aPairListToI32s xs)\n",
      "@[simp] def aI32VecLen : AVal -> AVal | AVal.i32vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecRef : AVal -> AVal -> AVal\n",
      "  | AVal.i32vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | some v => AVal.int (aI32Wrap v)\n",
      "      | none => AVal.nil\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.i32vec xs, AVal.int i, AVal.int v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.i32vec xs else AVal.i32vec (xs.set ridx.toNat (aI32Wrap v))\n",
      "  | x, _, _ => x\n",
      "@[simp] def aI32VecAdd : AVal -> AVal -> AVal\n",
      "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
      "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
      "    else AVal.i32vec (List.zipWith (fun a b => aI32Wrap (a + b)) xs ys)\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecDot : AVal -> AVal -> AVal\n",
      "  | AVal.i32vec xs, AVal.i32vec ys =>\n",
      "    if xs.length != ys.length then AVal.err \"pvec-len\"\n",
      "    else AVal.int (List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys))\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecSum : AVal -> AVal | AVal.i32vec xs => AVal.int (aSumInts (xs.map aI32Wrap)) | _ => AVal.err \"type\"\n",
      "@[simp] def aU8VecMake : AVal -> AVal -> AVal\n",
      "  | AVal.int n, AVal.int v => if n < 0 then AVal.nil else AVal.u8vec (List.replicate n.toNat (aU8Wrap v))\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aPairListToU8s : AVal -> List Int\n",
      "  | AVal.pair (AVal.int h) t => aU8Wrap h :: aPairListToU8s t\n",
      "  | AVal.pair _ t => 0 :: aPairListToU8s t\n",
      "  | _ => []\n",
      "@[simp] def aU8VecFromList (xs : AVal) : AVal := AVal.u8vec (aPairListToU8s xs)\n",
      "@[simp] def aU8VecLen : AVal -> AVal | AVal.u8vec xs => AVal.int xs.length | _ => AVal.err \"type\"\n",
      "@[simp] def aU8VecRef : AVal -> AVal -> AVal\n",
      "  | AVal.u8vec xs, AVal.int i =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else match xs[ridx.toNat]? with\n",
      "      | some v => AVal.int (aU8Wrap v)\n",
      "      | none => AVal.nil\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aU8VecSet : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.u8vec xs, AVal.int i, AVal.int v =>\n",
      "    let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "    if ridx < 0 then AVal.u8vec xs else AVal.u8vec (xs.set ridx.toNat (aU8Wrap v))\n",
      "  | x, _, _ => x\n",
      "@[simp] def aU8FindList (target : Int) (idx : Int) : List Int -> Int\n",
      "  | [] => -1\n",
      "  | x :: xs => if x == target then idx else aU8FindList target (idx + 1) xs\n",
      "@[simp] def aU8VecFind : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.u8vec xs, AVal.int ch, AVal.int start =>\n",
      "    if start < 0 || start > Int.ofNat xs.length then AVal.err \"oob\"\n",
      "    else AVal.int (aU8FindList (aU8Wrap ch) start (xs.drop start.toNat))\n",
      "  | _, _, _ => AVal.err \"type\"\n",
      "@[simp] def aU8VecSum : AVal -> AVal | AVal.u8vec xs => AVal.int (aSumInts (xs.map aU8Wrap)) | _ => AVal.err \"type\"\n",
      "@[simp] def aI32VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
      "@[simp] def aI32VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aI32Wrap v)\n",
      "@[simp] def aI32VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then 0 else aI32Wrap (xs[ridx.toNat]?.getD 0)\n",
      "@[simp] def aI32VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then xs else xs.set ridx.toNat (aI32Wrap v)\n",
      "@[simp] def aI32VecAddTyped (xs ys : List Int) : List Int := List.zipWith (fun a b => aI32Wrap (a + b)) xs ys\n",
      "@[simp] def aI32VecDotTyped (xs ys : List Int) : Int :=\n",
      "  List.foldl (fun acc p => acc + aI32Wrap p.1 * aI32Wrap p.2) 0 (xs.zip ys)\n",
      "@[simp] def aI32VecSumTyped (xs : List Int) : Int := aSumInts (xs.map aI32Wrap)\n",
      "@[simp] theorem aI32VecLenTyped_set (xs : List Int) (i v : Int) :\n",
      "    aI32VecLenTyped (aI32VecSetTyped xs i v) = aI32VecLenTyped xs := by\n",
      "  unfold aI32VecLenTyped aI32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
      "@[simp] def aU8VecLenTyped (xs : List Int) : Int := Int.ofNat xs.length\n",
      "@[simp] def aU8VecMakeTyped (n v : Int) : List Int := if n < 0 then [] else List.replicate n.toNat (aU8Wrap v)\n",
      "@[simp] def aU8VecRefTyped (xs : List Int) (i : Int) : Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then 0 else aU8Wrap (xs[ridx.toNat]?.getD 0)\n",
      "@[simp] def aU8VecSetTyped (xs : List Int) (i v : Int) : List Int :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then xs else xs.set ridx.toNat (aU8Wrap v)\n",
      "@[simp] theorem aU8VecLenTyped_set (xs : List Int) (i v : Int) :\n",
      "    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by\n",
      "  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
      "@[simp] def aU8VecFindTyped (xs : List Int) (ch start : Int) : Int :=\n",
      "  if start < 0 || start > Int.ofNat xs.length then -1\n",
      "  else aU8FindList (aU8Wrap ch) start (xs.drop start.toNat)\n",
      "@[simp] def aF32Cast (x : Float) : Float := x.toFloat32.toFloat\n",
      "@[simp] def aF32VecLenTyped (xs : List Float) : Int := Int.ofNat xs.length\n",
      "@[simp] def aF32VecMakeTyped (n : Int) (v : Float) : List Float := if n < 0 then [] else List.replicate n.toNat (aF32Cast v)\n",
      "@[simp] def aF32VecRefTyped (xs : List Float) (i : Int) : Float :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then 0.0 else aF32Cast (xs[ridx.toNat]?.getD 0.0)\n",
      "@[simp] def aF32VecSetTyped (xs : List Float) (i : Int) (v : Float) : List Float :=\n",
      "  let ridx := if i < 0 then i + Int.ofNat xs.length else i\n",
      "  if ridx < 0 then xs else xs.set ridx.toNat (aF32Cast v)\n",
      "@[simp] theorem aF32VecLenTyped_set (xs : List Float) (i : Int) (v : Float) :\n",
      "    aF32VecLenTyped (aF32VecSetTyped xs i v) = aF32VecLenTyped xs := by\n",
      "  unfold aF32VecLenTyped aF32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)\n",
      "@[simp] def aF32VecAddTyped (xs ys : List Float) : List Float :=\n",
      "  List.zipWith (fun a b => (a.toFloat32 + b.toFloat32).toFloat) xs ys\n",
      "@[simp] def aF32VecScaleTyped (xs : List Float) (s : Float) : List Float :=\n",
      "  let s32 := s.toFloat32\n",
      "  xs.map (fun a => (a.toFloat32 * s32).toFloat)\n",
      "@[simp] theorem aF32VecLenTyped_scale (xs : List Float) (s : Float) :\n",
      "    aF32VecLenTyped (aF32VecScaleTyped xs s) = aF32VecLenTyped xs := by\n",
      "  simp [aF32VecLenTyped, aF32VecScaleTyped]\n",
      "@[simp] def aF32VecDotTyped (xs ys : List Float) : Float :=\n",
      "  List.foldl (fun acc p => acc + (p.1.toFloat32.toFloat * p.2.toFloat32.toFloat)) 0.0 (xs.zip ys)\n",
      "@[simp] def aF32VecSumTyped (xs : List Float) : Float :=\n",
      "  xs.foldl (fun acc x => acc + x.toFloat32.toFloat) 0.0\n",
      "@[simp] def aAppend : AVal -> AVal -> AVal | AVal.pair h t, b => AVal.pair h (aAppend t b) | _, b => b\n",
      "@[simp] def aRevAcc : AVal -> AVal -> AVal | AVal.pair h t, acc => aRevAcc t (AVal.pair h acc) | _, acc => acc\n",
      "@[simp] def aReverse (xs : AVal) : AVal := aRevAcc xs AVal.nil\n",
      "@[simp] def aLenAcc : AVal -> Int -> Int | AVal.pair _ t, n => aLenAcc t (n + 1) | _, n => n\n",
      "-- runtime `length`: pair chain length; vector element count; string byte count; 0 for every other value (incl. typed vectors, maps, atoms)\n",
      "@[simp] def aLength : AVal -> AVal | AVal.vec xs => AVal.int xs.length | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | xs => AVal.int (aLenAcc xs 0)\n",
      "@[simp] def aNthNat : Nat -> AVal -> AVal\n",
      "  | 0, AVal.pair h _ => h\n",
      "  | n + 1, AVal.pair _ t => aNthNat n t\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aNth : AVal -> AVal -> AVal\n",
      "  | AVal.int i, xs => if i < 0 then AVal.nil else aNthNat i.toNat xs\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aAssocList (k : AVal) : AVal -> AVal\n",
      "  | AVal.pair (AVal.pair k' v') rest => if aKeyEq k k' then AVal.pair k' v' else aAssocList k rest\n",
      "  | AVal.pair _ rest => aAssocList k rest\n",
      "  | _ => AVal.nil\n",
      "@[simp] def aAssoc (k xs : AVal) : AVal :=\n",
      "  if aHasNaN k then aUnmodelled \"assoc-nan\" (AVal.pair k xs) else aAssocList k xs\n",
      "@[simp] def aMemberList (x : AVal) : AVal -> AVal\n",
      "  | AVal.pair h t => if aKeyEq x h then AVal.pair h t else aMemberList x t\n",
      "  | _ => AVal.nil\n",
      "@[simp] def aMember (x xs : AVal) : AVal :=\n",
      "  if aHasNaN x then aUnmodelled \"member-nan\" (AVal.pair x xs) else aMemberList x xs\n",
      "@[simp] def aStrLen : AVal -> AVal | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize) | _ => AVal.err \"not-str\"\n",
      "@[simp] def aStrAppend : AVal -> AVal -> AVal | AVal.str a, AVal.str b => AVal.str (a ++ b) | _, _ => AVal.err \"not-str\"\n",
      "-- Runtime interns symbols from strings with ASCII-only case folding (A-Z -> a-z; bytes >= 0x80 untouched).\n",
      "@[simp] def aFoldSym (s : String) : String := String.ofList (s.toList.map Char.toLower)\n",
      "@[simp] def aSymToStr : AVal -> AVal | AVal.sym s => AVal.str s | AVal.nil => AVal.str \"nil\" | _ => AVal.err \"not-sym\"\n",
      "@[simp] def aStrToSym : AVal -> AVal | AVal.str s => AVal.sym (aFoldSym s) | _ => AVal.err \"not-str\"\n",
      "@[simp] def aNumToStr : AVal -> AVal\n",
      "  | AVal.int n => AVal.str (toString n)\n",
      "  | AVal.float b => aUnmodelled \"number-to-string-float\" (AVal.float b)\n",
      "  | _ => AVal.err \"not-num\"\n",
      "@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.str s, AVal.int i, AVal.int j =>\n",
      "    let bs := s.toUTF8\n",
      "    let n := Int.ofNat bs.size\n",
      "    let s0 := if i < 0 then i + n else i\n",
      "    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
      "    let e0 := if j < 0 then j + n else j\n",
      "    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
      "    if e1 <= s1 then AVal.str \"\"\n",
      "    else match String.fromUTF8? (bs.extract s1.toNat e1.toNat) with\n",
      "      | some r => AVal.str r\n",
      "      | none => aUnmodelled \"non-utf8-sub\" (AVal.pair (AVal.str s) (AVal.pair (AVal.int i) (AVal.int j)))\n",
      "  | _, _, _ => AVal.nil\n",
      "@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
      "  | AVal.str s, AVal.int i =>\n",
      "    let bs := s.toUTF8\n",
      "    let ridx := if i < 0 then i + Int.ofNat bs.size else i\n",
      "    if ridx < 0 then AVal.nil\n",
      "    else if h : ridx.toNat < bs.size then AVal.int (Int.ofNat (bs.get ridx.toNat h).toNat)\n",
      "    else AVal.nil\n",
      "  | _, _ => AVal.nil\n",
      "@[simp] def aLen : AVal -> AVal\n",
      "  | AVal.str s => AVal.int (Int.ofNat s.utf8ByteSize)\n",
      "  | AVal.vec xs => AVal.int xs.length\n",
      "  | AVal.i64vec xs => AVal.int xs.length\n",
      "  | AVal.f64vec xs => AVal.int xs.length\n",
      "  | AVal.f32vec xs => AVal.int xs.length\n",
      "  | AVal.i32vec xs => AVal.int xs.length\n",
      "  | AVal.u8vec xs => AVal.int xs.length\n",
      "  | AVal.map kvs => AVal.int kvs.length\n",
      "  | AVal.pair h t => AVal.int (aLenAcc (AVal.pair h t) 0)\n",
      "  | AVal.nil => AVal.int 0\n",
      "  | _ => AVal.err \"type\"\n",
      "@[simp] def aAt : AVal -> AVal -> AVal\n",
      "  | AVal.vec xs, AVal.int i => aVecRef (AVal.vec xs) (AVal.int i)\n",
      "  | AVal.i64vec xs, AVal.int i => aI64VecRef (AVal.i64vec xs) (AVal.int i)\n",
      "  | AVal.f64vec xs, AVal.int i => aF64VecRef (AVal.f64vec xs) (AVal.int i)\n",
      "  | AVal.f32vec xs, AVal.int i => aF32VecRef (AVal.f32vec xs) (AVal.int i)\n",
      "  | AVal.i32vec xs, AVal.int i => aI32VecRef (AVal.i32vec xs) (AVal.int i)\n",
      "  | AVal.u8vec xs, AVal.int i => aU8VecRef (AVal.u8vec xs) (AVal.int i)\n",
      "  | AVal.str s, AVal.int i => aCharCodeAt (AVal.str s) (AVal.int i)\n",
      "  | AVal.pair h t, AVal.int i => aNth (AVal.int i) (AVal.pair h t)\n",
      "  | AVal.nil, AVal.int _ => AVal.nil\n",
      "-- Map indexing differs across runtimes. Preserve both operands in the opaque result.\n",
      "  | AVal.map kvs, k => aUnmodelled \"at-map\" (AVal.pair (AVal.map kvs) k)\n",
      "  | _, _ => AVal.err \"type\"\n",
      "@[simp] def aPut : AVal -> AVal -> AVal -> AVal\n",
      "  | AVal.map kvs, k, v => aMapPut (AVal.map kvs) k v\n",
      "  | AVal.vec xs, AVal.int i, v => aVecSet (AVal.vec xs) (AVal.int i) v\n",
      "  | AVal.i64vec xs, AVal.int i, v => aI64VecSet (AVal.i64vec xs) (AVal.int i) v\n",
      "  | AVal.f64vec xs, AVal.int i, v => aF64VecSet (AVal.f64vec xs) (AVal.int i) v\n",
      "  | AVal.f32vec xs, AVal.int i, v => aF32VecSet (AVal.f32vec xs) (AVal.int i) v\n",
      "  | AVal.i32vec xs, AVal.int i, v => aI32VecSet (AVal.i32vec xs) (AVal.int i) v\n",
      "  | AVal.u8vec xs, AVal.int i, v => aU8VecSet (AVal.u8vec xs) (AVal.int i) v\n",
      "  | _, k, v => AVal.map [(k, v)]\n",
      "-- Runtime printer (str of compound values). Escapes only \\t \\n \\r \" \\ inside strings; (quote x) prints as 'x;\n",
      "-- vectors nested deeper than 256 print as \"...\"; typed vectors / maps print as #<kind:N>.\n",
      "@[simp] def aEscList : List Char -> List Char\n",
      "  | [] => []\n",
      "  | c :: t => (if c = '\\n' then ['\\\\', 'n'] else if c = '\\t' then ['\\\\', 't'] else if c = '\\r' then ['\\\\', 'r'] else if c = '\"' then ['\\\\', '\"'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aEscList t\n",
      "@[simp] def aIsQuoteSym : AVal -> Bool | AVal.sym s => decide (s = \"quote\") | _ => false\n",
      "-- Symbols print as their name unless the plain name would not read back (empty, nil, integer-like, \".\", leading #, or any of whitespace ( ) ; ' \" ` , | \\): then |name| with | and \\ escaped.\n",
      "@[simp] def aSymBadChar (c : Char) : Bool := c = ' ' || c = '\\t' || c = '\\n' || c = '\\r' || c = '(' || c = ')' || c = ';' || c = '\\'' || c = '\"' || c = '`' || c = ',' || c = '|' || c = '\\\\'\n",
      "@[simp] def aAllDigits : List Char -> Bool\n",
      "  | [] => true\n",
      "  | c :: t => decide ('0' ≤ c) && decide (c ≤ '9') && aAllDigits t\n",
      "@[simp] def aIntLike : List Char -> Bool\n",
      "  | [] => false\n",
      "  | c :: t => if c = '-' then (!t.isEmpty && aAllDigits t) else aAllDigits (c :: t)\n",
      "-- f64-literal-like names ([+-]? D+ (. D+)? ([eE] [+-]? D+)? with a fraction or exponent) also print as |name|: the readers turn them into floats.\n",
      "@[simp] def aSpanDig : List Char -> Nat × List Char\n",
      "  | [] => (0, [])\n",
      "  | c :: t => if decide ('0' ≤ c) && decide (c ≤ '9') then ((aSpanDig t).1 + 1, (aSpanDig t).2) else (0, c :: t)\n",
      "@[simp] def aSkipSign : List Char -> List Char\n",
      "  | [] => []\n",
      "  | c :: t => if c = '-' || c = '+' then t else c :: t\n",
      "@[simp] def aFloatTail (hasFrac : Bool) : List Char -> Bool\n",
      "  | [] => hasFrac\n",
      "  | c :: t => if c = 'e' || c = 'E' then (decide (0 < (aSpanDig (aSkipSign t)).1) && (aSpanDig (aSkipSign t)).2.isEmpty) else false\n",
      "@[simp] def aFloatFrac : List Char -> Bool\n",
      "  | '.' :: t => decide (0 < (aSpanDig t).1) && aFloatTail true (aSpanDig t).2\n",
      "  | l => aFloatTail false l\n",
      "@[simp] def aFloatLike (l : List Char) : Bool := decide (0 < (aSpanDig (aSkipSign l)).1) && aFloatFrac (aSpanDig (aSkipSign l)).2\n",
      "@[simp] def aSymNeedsBar (s : String) : Bool := s.isEmpty || decide (s = \"nil\") || decide (s = \".\") || decide (s.toList.head? = some '#') || aIntLike s.toList || aFloatLike s.toList || s.toList.any aSymBadChar\n",
      "@[simp] def aBarEsc : List Char -> List Char\n",
      "  | [] => []\n",
      "  | c :: t => (if c = '|' then ['\\\\', '|'] else if c = '\\\\' then ['\\\\', '\\\\'] else [c]) ++ aBarEsc t\n",
      "@[simp] def aSymRepr (s : String) : String := if aSymNeedsBar s then \"|\" ++ String.ofList (aBarEsc s.toList) ++ \"|\" else s\n",
      "mutual\n",
      "@[simp] def aHasUnprintable : AVal -> Bool\n",
      "  | .float _ => true\n",
      "  | .err _ => true\n",
      "  | .pair a b => aHasUnprintable a || aHasUnprintable b\n",
      "  | .vec xs => aHasUnprintableList xs\n",
      "  | _ => false\n",
      "@[simp] def aHasUnprintableList : List AVal -> Bool\n",
      "  | [] => false\n",
      "  | x :: xs => aHasUnprintable x || aHasUnprintableList xs\n",
      "end\n",
      "mutual\n",
      "@[simp] def aPrint : AVal -> Nat -> String\n",
      "  | .nil, _ => \"nil\"\n",
      "  | .int n, _ => toString n\n",
      "  | .float _, _ => \"#<float>\"\n",
      "  | .str s, _ => \"\\\"\" ++ String.ofList (aEscList s.toList) ++ \"\\\"\"\n",
      "  | .sym s, _ => aSymRepr s\n",
      "  | .pair (.sym \"quote\") (.pair x .nil), d => \"'\" ++ aPrint x d\n",
      "  | .pair h t, d => \"(\" ++ aPrint h d ++ aPrintTail t d ++ \")\"\n",
      "  | .vec xs, d => if d >= 256 then \"...\" else \"#(\" ++ aPrintItems xs (d + 1) ++ \")\"\n",
      "  | .i64vec xs, _ => \"#<i64-vec:\" ++ toString xs.length ++ \">\"\n",
      "  | .f64vec xs, _ => \"#<f64-vec:\" ++ toString xs.length ++ \">\"\n",
      "  | .f32vec xs, _ => \"#<f32-vec:\" ++ toString xs.length ++ \">\"\n",
      "  | .i32vec xs, _ => \"#<i32-vec:\" ++ toString xs.length ++ \">\"\n",
      "  | .u8vec xs, _ => \"#<u8-vec:\" ++ toString xs.length ++ \">\"\n",
      "  | .map kvs, _ => \"#<map:\" ++ toString kvs.length ++ \">\"\n",
      "  | .err _, _ => \"#<err>\"\n",
      "@[simp] def aPrintTail : AVal -> Nat -> String\n",
      "  | .nil, _ => \"\"\n",
      "  | .pair h t, d => \" \" ++ aPrint h d ++ aPrintTail t d\n",
      "  | x, d => \" . \" ++ aPrint x d\n",
      "@[simp] def aPrintItems : List AVal -> Nat -> String\n",
      "  | [], _ => \"\"\n",
      "  | x :: xs, d => aPrint x d ++ aPrintItemsTail xs d\n",
      "@[simp] def aPrintItemsTail : List AVal -> Nat -> String\n",
      "  | [], _ => \"\"\n",
      "  | x :: xs, d => \" \" ++ aPrint x d ++ aPrintItemsTail xs d\n",
      "end\n",
      "@[simp] def aStr : AVal -> AVal\n",
      "  | AVal.str s => AVal.str s\n",
      "  | AVal.sym s => AVal.str s\n",
      "  | AVal.int n => AVal.str (toString n)\n",
      "  | AVal.nil => AVal.str \"nil\"\n",
      "  | v => if aHasUnprintable v then aUnmodelled \"str\" v else AVal.str (aPrint v 0)\n",
      "@[simp] def aSym : AVal -> AVal\n",
      "  | AVal.sym s => AVal.sym s\n",
      "  | AVal.str s => AVal.sym (aFoldSym s)\n",
      "  | _ => AVal.err \"type\"\n",
      "-- Runtime integer parse (int / string-to-number on strings): skip leading ASCII blanks (9 10 13 32 only),\n",
      "-- optional single '+'/'-', then the maximal run of ASCII digits (value 0 if none); trailing text ignored; arbitrary precision.\n",
      "@[simp] def aSkipWs : List Char -> List Char\n",
      "  | c :: t => if c = ' ' || c = '\\n' || c = '\\r' || c = '\\t' then aSkipWs t else c :: t\n",
      "  | [] => []\n",
      "@[simp] def aDigitsAcc : List Char -> Int -> Int\n",
      "  | c :: t, acc => if 48 <= c.toNat && c.toNat <= 57 then aDigitsAcc t (acc * 10 + Int.ofNat (c.toNat - 48)) else acc\n",
      "  | [], acc => acc\n",
      "@[simp] def aParseIntChars : List Char -> Int\n",
      "  | '-' :: t => - aDigitsAcc t 0\n",
      "  | '+' :: t => aDigitsAcc t 0\n",
      "  | t => aDigitsAcc t 0\n",
      "@[simp] def aInt : AVal -> AVal\n",
      "  | AVal.int n => AVal.int n\n",
      "  | AVal.str s => AVal.int (aParseIntChars (aSkipWs s.toList))\n",
      "  | AVal.float b => aUnmodelled \"int-float\" (AVal.float b)\n",
      "  | _ => AVal.err \"not-num\"\n",
      "\n"
    ]
  );
}

/** Alien's Minimal Formal Core Prelude (pure Lean 4 Init only, ZERO Mathlib, ZERO sorry, exact DecidableEq) */
export function xalEmitPrelude(modName: unknown): unknown {
  return bytesConcat(
    [
      "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
      "namespace ",
      modName,
      "\n\n",
      xalEmitPreludeBody()
    ]
  );
}

/** Returns the space-separated export list of all 239 AlienPrelude declarations re-exported into each self-test namespace. */
export function xalEmitPreludeExports(): unknown {
  return bytesConcat(
    [
      "AVal decAVal decAValList decAValPairs aUnmodelled aUtdInt aTrue aBool aTruth aIsErr aTruth_aBool ",
      "aAdd aSub aMul aDiv aMod aFxModVal aFxHalf aIsFix aFxWrap aFxAddInt ",
      "aFxSubInt aFxMulInt aFxDivInt aFxModInt aFxAndInt aFxOrInt aFxXorInt aFxShlInt aFxShrInt aFxAdd ",
      "aFxSub aFxMul aFxDiv aFxMod aFxAnd aFxOr aFxXor aFxShl aFxShr aFxShlLit ",
      "aFxShrLit aLt aGt aLe aGe aNumEq aFxLt aFxGt aFxLe aFxGe ",
      "aFxEq aEq aPairListAny aPairListAll aF64ListEq aF32ListEq aValEq aValListEq aMapFwdEq aMapMemEq ",
      "aF64IsNaN aF32IsNaN aF64ListHasNaN aF32ListHasNaN aHasNaN aHasNaNList aHasNaNPairs aEqual aCaseHit aCons ",
      "aCar aListHeadOr aCdr aCadr aCddr aCaar aCdar aList aNull aNot ",
      "aPairp aNumP aSymP aStrP aVecP aI64VecP aF64VecP aF32VecP aI32VecP aU8VecP ",
      "aMapP aKeyEq aMapEmpty aMapGetList aMapGet aMapGetOrList aMapGetOr aMapRemoveList aMapPut aMapHasList ",
      "aMapHas aMapDel aMapLen aKeysDisjoint aMapGetList_remove_ne aMapGetOrList_remove_ne aMapHasList_remove_ne aVecRaw aVecRef aVecGetOr ",
      "aVecSet aVecLen aIn61 aIn64 aGuard aRet61 aI64VecMake aPairListToInts aI64VecFromList aI64VecLen ",
      "aI64VecRef aI64VecSet aSumInts aI64VecSum aI64VecLenTyped aI64VecMakeTyped aI64VecRefTyped aI64VecSetTyped aI64VecLenTyped_set aValToFloat ",
      "aValToF64Bits aF64VecRef aF64VecSet aIntToF32Bits aIntToF32Float aValToF32Bits aI32Wrap aU8Wrap aF32VecMake aPairListToF32Bits ",
      "aF32VecFromList aF32VecLen aF32VecRef aF32VecSet aF32VecAdd aF32VecScale aF32VecDot aF32VecSum aI32VecMake aPairListToI32s ",
      "aI32VecFromList aI32VecLen aI32VecRef aI32VecSet aI32VecAdd aI32VecDot aI32VecSum aU8VecMake aPairListToU8s aU8VecFromList ",
      "aU8VecLen aU8VecRef aU8VecSet aU8FindList aU8VecFind aU8VecSum aI32VecLenTyped aI32VecMakeTyped aI32VecRefTyped aI32VecSetTyped ",
      "aI32VecAddTyped aI32VecDotTyped aI32VecSumTyped aI32VecLenTyped_set aU8VecLenTyped aU8VecMakeTyped aU8VecRefTyped aU8VecSetTyped aU8VecLenTyped_set aU8VecFindTyped ",
      "aF32Cast aF32VecLenTyped aF32VecMakeTyped aF32VecRefTyped aF32VecSetTyped aF32VecLenTyped_set aF32VecAddTyped aF32VecScaleTyped aF32VecLenTyped_scale aF32VecDotTyped ",
      "aF32VecSumTyped aAppend aRevAcc aReverse aLenAcc aLength aNthNat aNth aAssocList aAssoc ",
      "aMemberList aMember aStrLen aStrAppend aFoldSym aSymToStr aStrToSym aNumToStr aSubstring aCharCodeAt ",
      "aLen aAt aPut aEscList aIsQuoteSym aSymBadChar aAllDigits aIntLike aSpanDig aSkipSign ",
      "aFloatTail aFloatFrac aFloatLike aSymNeedsBar aBarEsc aSymRepr aHasUnprintable aHasUnprintableList aPrint aPrintTail ",
      "aPrintItems aPrintItemsTail aStr aSym aSkipWs aDigitsAcc aParseIntChars aInt"
    ]
  );
}

/** Emits a self-test header importing the precompiled AlienPrelude .olean and re-exporting all prelude names into mod-name. */
export function xalEmitPreludeImport(modName: unknown): unknown {
  return bytesConcat(
    [
      "-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)\n",
      "import AlienPrelude\n\n",
      "namespace ",
      modName,
      "\n\n",
      "set_option linter.unusedVariables false\n\n",
      "open AlienPrelude\n",
      "export AlienPrelude (",
      xalEmitPreludeExports(),
      ")\n",
      "namespace AVal\n",
      "export AlienPrelude.AVal (nil int float str sym pair vec i64vec f64vec f32vec i32vec u8vec map err)\n",
      "end AVal\n\n"
    ]
  );
}

/** Extracts the struct-declaration map from the translator's 4-slot type environment vector. */
export function xalTenvSmap(tenv: unknown): unknown {
  if ((tenv === null)) {
    return null;
  } else {
    return al_at(tenv, 0n);
  }
}

/** Extracts the `data` ADT declaration map from the translator's type environment vector. */
export function xalTenvDmap(tenv: unknown): unknown {
  if ((tenv === null)) {
    return null;
  } else {
    return al_at(tenv, 1n);
  }
}

/** Extracts the constructor-variant lookup map from the translator's type environment vector. */
export function xalTenvVmap(tenv: unknown): unknown {
  if ((tenv === null)) {
    return null;
  } else {
    return al_at(tenv, 2n);
  }
}

/** Extracts the typed struct-operation dispatch map from the translator's type environment vector. */
export function xalTenvSop(tenv: unknown): unknown {
  if ((tenv === null)) {
    return null;
  } else {
    return al_at(tenv, 3n);
  }
}

/** Emits a list of quoted S-expression elements as Lean `AVal` datum expressions. */
export function xalEmitDatumList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalEmitDatumList(tail(xs), cons(xalEmitDatum(head(xs)), acc));
  }
}

/** Translates a quoted Alien datum (scalar, symbol, vector literal, or pair tree) into a Lean `AVal` literal. */
export function xalEmitDatum(d: unknown): unknown {
  if ((d === null)) {
    return "AVal.nil";
  } else if (al_eq(d, true)) {
    return "aTrue";
  } else if (numberp(d)) {
    return ("(AVal.int " + xalLeanInt(d) + ")");
  } else if (stringp(d)) {
    return ("(AVal.str " + xalLeanStr(d) + ")");
  } else if (symbolp(d)) {
    return ("(AVal.sym " + xalLeanStr(String(d)) + ")");
  } else if (vecp(d)) {
    return ("(AVal.vec [" + xalJoin(xalEmitDatumList(xalVecToList(d), null), ", ") + "])");
  } else if ((pairp(d) && al_eq(head(d), sym("__xa_vec_lit")) && al_truthy(xalProperListP(tail(d))))) {
    return ("(AVal.vec [" + xalJoin(xalEmitDatumList(tail(d), null), ", ") + "])");
  } else if (pairp(d)) {
    return ("(AVal.pair " + xalEmitDatum(head(d)) + " " + xalEmitDatum(tail(d)) + ")");
  } else {
    return "AVal.nil";
  }
}

/** Translates a list of argument expressions into Lean `AVal` expressions in source order. */
export function xalEmitExprList(xs: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalEmitExprList(tail(xs), nf, intVars, tenv, bvars, cons(xalEmitExpr(head(xs), nf, intVars, tenv, bvars), acc));
  }
}

/** Left-folds a binary Lean function name over emitted argument strings for variadic operators. */
export function xalFoldLeft(op: unknown, items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xalFoldLeft(op, tail(items), ("(" + op + " " + acc + " " + head(items) + ")"));
  }
}

/** Right-folds a binary Lean function name (such as `aAppend`) over a reversed argument list. */
export function xalFoldRightRev(op: unknown, ritems: unknown, acc: unknown): unknown {
  if ((ritems === null)) {
    return acc;
  } else {
    return xalFoldRightRev(op, tail(ritems), ("(" + op + " " + head(ritems) + " " + acc + ")"));
  }
}

/** Emits sequential `progn`/`with-arena` expressions via chained Lean `let _ := ...;` bindings. */
export function xalEmitProgn(exprs: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((exprs === null)) {
    return "AVal.nil";
  } else if ((tail(exprs) === null)) {
    return xalEmitExpr(head(exprs), nf, intVars, tenv, bvars);
  } else {
    return ("(let _ := " + xalEmitExpr(head(exprs), nf, intVars, tenv, bvars) + "; " + xalEmitProgn(tail(exprs), nf, intVars, tenv, bvars) + ")");
  }
}

/** Emits short-circuiting `and` using `aTruth`, returning the final value or `AVal.nil`. */
export function xalEmitAnd(args: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((args === null)) {
    return "aTrue";
  } else if ((tail(args) === null)) {
    return xalEmitExpr(head(args), nf, intVars, tenv, bvars);
  } else {
    return ("(if aTruth " + xalEmitExpr(head(args), nf, intVars, tenv, bvars) + " then " + xalEmitAnd(tail(args), nf, intVars, tenv, bvars) + " else AVal.nil)");
  }
}

/** Emits short-circuiting `or`, binding each test to `__xal_or` so truthy operands evaluate once. */
export function xalEmitOr(args: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((args === null)) {
    return "AVal.nil";
  } else if ((tail(args) === null)) {
    return xalEmitExpr(head(args), nf, intVars, tenv, bvars);
  } else {
    return ("(let __xal_or := " + xalEmitExpr(head(args), nf, intVars, tenv, bvars) + "; if aTruth __xal_or then __xal_or else " + xalEmitOr(tail(args), nf, intVars, tenv, bvars) + ")");
  }
}

/** Recognizes an unshadowed `t` cond clause as an unconditional fallback branch. */
export function xalEmitCondDefaultP(test: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  return (
    al_eq(test, true) &&
    (al_bool((!(al_truthy(member(test, bvars))))) && al_bool((!(al_truthy(member(test, intVars))))))
  );
}

/** Translates `cond` clauses into nested Lean `if aTruth ... then ... else ...` expressions. */
export function xalEmitCond(clauses: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((clauses === null)) {
    return "AVal.nil";
  } else {
    const cl = head(clauses);
    const test = head(cl);
    const body = tail(cl);
    const isDef = xalEmitCondDefaultP(test, intVars, tenv, bvars);
    const bstr = ((body === null) ? (al_truthy(isDef) ? "aTrue" : xalEmitExpr(test, nf, intVars, tenv, bvars)) : xalEmitProgn(body, nf, intVars, tenv, bvars));
    if (al_truthy(isDef)) {
      return bstr;
    } else {
      return ("(if aTruth " + xalEmitExpr(test, nf, intVars, tenv, bvars) + " then " + bstr + " else " + xalEmitCond(tail(clauses), nf, intVars, tenv, bvars) + ")");
    }
  }
}

/** Validates `case` clauses, rejecting improper key lists and multiple `else`/`t` defaults. */
export function xalValidCaseClausesP(cls: unknown, seenDef: unknown): unknown {
  if ((cls === null)) {
    return true;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xalProperListP(cl)) && (xalProperListLen(cl) >= 2n)))) {
      return null;
    } else {
      const k = head(cl);
      if ((al_eq(k, sym("else")) || al_eq(k, true))) {
        if (al_truthy(seenDef)) {
          return null;
        } else {
          return xalValidCaseClausesP(tail(cls), true);
        }
      } else if ((pairp(k) && (!al_truthy(xalProperListP(k))))) {
        return null;
      } else {
        return xalValidCaseClausesP(tail(cls), seenDef);
      }
    }
  }
}

/**
 * Runtime `case` key semantics (observed): an atom key is one alternative, a list key is a set of
 * alternatives (each compared with `equal`), nil / () is the empty set (never matches).
 * Collects the alternative datums from a parenthesized `case` key list.
 */
export function xalCaseKeyList(xs: unknown, acc: unknown): unknown {
  if (pairp(xs)) {
    return xalCaseKeyList(tail(xs), cons(head(xs), acc));
  } else {
    return reverse(acc);
  }
}

/** Normalizes a `case` clause key into its list of `equal`-matched alternatives (empty for `nil`). */
export function xalCaseKeyAlts(key: unknown, acc: unknown): unknown {
  if ((key === null)) {
    return null;
  } else if (pairp(key)) {
    return xalCaseKeyList(key, acc);
  } else {
    return [key];
  }
}

/** Emits nested `aCaseHit __xal_sc [...]` checks for `case` arms, short-circuiting on `else`/`t`. */
export function xalEmitCaseClauses(clauses: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((clauses === null)) {
    return "AVal.nil";
  } else {
    const cl = head(clauses);
    const key = head(cl);
    const body = xalEmitProgn(tail(cl), nf, intVars, tenv, bvars);
    if ((al_eq(key, sym("else")) || al_eq(key, true))) {
      return body;
    } else {
      return ("(if aTruth (aCaseHit __xal_sc [" + xalJoin(xalEmitDatumList(xalCaseKeyAlts(key, null), null), ", ") + "])" + " then " + body + " else " + xalEmitCaseClauses(tail(clauses), nf, intVars, tenv, bvars) + ")");
    }
  }
}

/** Rebuilds a reversed `(list p1 p2 ...)` pattern into nested `(cons p1 (cons p2 nil))` patterns. */
export function xalDesugarListPatRev(rpats: unknown, acc: unknown): unknown {
  if ((rpats === null)) {
    return acc;
  } else {
    return xalDesugarListPatRev(tail(rpats), [sym("cons"), head(rpats), acc]);
  }
}

/** Desugars a `match` `(list ...)` pattern into nested `cons` patterns ending in `nil`. */
export function xalDesugarListPat(pats: unknown): unknown {
  return xalDesugarListPatRev(reverse(pats), null);
}

/** Accumulates element-wise `aVecRef` pattern-match conditions across vector/struct/variant fields. */
export function xalAvalPatVecConds(pats: unknown, sv: unknown, idx: unknown, vmap: unknown, smap: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    const acc1 = xalAvalPatConds(head(pats), ("(aVecRef " + sv + " (AVal.int " + String(idx) + "))"), vmap, smap, acc);
    return xalAvalPatVecConds(tail(pats), sv, al_wrap((idx + 1n)), vmap, smap, acc1);
  }
}

/** Disjunctively combines per-alternative Lean boolean predicates for an `(or ...)` match pattern. */
export function xalAvalOrConds(alts: unknown, sv: unknown, vmap: unknown, smap: unknown, acc: unknown): unknown {
  if ((alts === null)) {
    return reverse(acc);
  } else {
    const cs = reverse(xalAvalPatConds(head(alts), sv, vmap, smap, null));
    const cstr = ((cs === null) ? "true" : ("(" + xalJoin(cs, " && ") + ")"));
    return xalAvalOrConds(tail(alts), sv, vmap, smap, cons(cstr, acc));
  }
}

/** Compiles an Alien `match` pattern into Lean `Bool` predicates over the scrutinee (using `aVecRaw` for ADT tags). */
export function xalAvalPatConds(pat: unknown, sv: unknown, vmap: unknown, smap: unknown, acc: unknown): unknown {
  if ((pat === null)) {
    return cons(("decide (" + sv + " = AVal.nil)"), acc);
  } else if (al_eq(pat, true)) {
    return cons(("decide (" + sv + " = aTrue)"), acc);
  } else if ((numberp(pat) || stringp(pat))) {
    return cons(("decide (" + sv + " = " + xalEmitDatum(pat) + ")"), acc);
  } else if (symbolp(pat)) {
    if (al_eq(pat, sym("_"))) {
      return acc;
    } else if (((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
      const vi = vmap.get(pat);
      const tag = xalDataTag(al_at(vi, 0n), al_at(vi, 1n));
      const c0 = ("aTruth (aVecP " + sv + ")");
      const c1 = ("decide (aVecLen " + sv + " = AVal.int 1)");
      const c2 = ("decide (aVecRaw " + sv + " (AVal.int 0) = AVal.err " + xalLeanStr(tag) + ")");
      return cons(c2, cons(c1, cons(c0, acc)));
    } else {
      return acc;
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    const args = tail(pat);
    if ((al_eq(hd, sym("quote")) && (xalProperListLen(args) === 1n))) {
      return cons(("decide (" + sv + " = " + xalEmitDatum(head(args)) + ")"), acc);
    } else if (al_eq(hd, sym("or"))) {
      if ((args === null)) {
        return cons("false", acc);
      } else {
        const aconds = xalAvalOrConds(args, sv, vmap, smap, null);
        return cons(("(" + xalJoin(aconds, " || ") + ")"), acc);
      }
    } else if (al_eq(hd, sym("list"))) {
      return xalAvalPatConds(xalDesugarListPat(args), sv, vmap, smap, acc);
    } else if ((al_eq(hd, sym("cons")) && (xalProperListLen(args) === 2n))) {
      const __th_1 = acc;
      const __th_2 = cons(("aTruth (aPairp " + sv + ")"), __th_1);
      const __th_3 = xalAvalPatConds(nth(0n, args), ("(aCar " + sv + ")"), vmap, smap, __th_2);
      return xalAvalPatConds(nth(1n, args), ("(aCdr " + sv + ")"), vmap, smap, __th_3);
    } else if (al_eq(hd, sym("vec"))) {
      const k = xalProperListLen(args);
      const acc1 = cons(
        ("decide (aVecLen " + sv + " = AVal.int " + String(k) + ")"),
        cons(("aTruth (aVecP " + sv + ")"), acc)
      );
      return xalAvalPatVecConds(args, sv, 0n, vmap, smap, acc1);
    } else if (((!(vmap === null)) && vmap.has(hd))) {
      const vi = vmap.get(hd);
      const k = xalProperListLen(al_at(vi, 2n));
      if ((!(xalProperListLen(args) === k))) {
        return cons("false", acc);
      } else {
        const tag = xalDataTag(al_at(vi, 0n), al_at(vi, 1n));
        const c0 = ("aTruth (aVecP " + sv + ")");
        const c1 = ("decide (aVecLen " + sv + " = AVal.int " + String(al_wrap((k + 1n))) + ")");
        const c2 = ("decide (aVecRaw " + sv + " (AVal.int 0) = AVal.err " + xalLeanStr(tag) + ")");
        return xalAvalPatVecConds(args, sv, 1n, vmap, smap, cons(c2, cons(c1, cons(c0, acc))));
      }
    } else if (((!(smap === null)) && smap.has(hd))) {
      const sr = smap.get(hd);
      const k = xalProperListLen(al_at(sr, 1n));
      if ((!(xalProperListLen(args) === k))) {
        return cons("false", acc);
      } else {
        const tag = ("__struct_" + String(hd));
        const c0 = ("aTruth (aVecP " + sv + ")");
        const c1 = ("decide (aVecLen " + sv + " = AVal.int " + String(al_wrap((k + 1n))) + ")");
        const c2 = ("decide (aVecRef " + sv + " (AVal.int 0) = AVal.sym " + xalLeanStr(tag) + ")");
        return xalAvalPatVecConds(args, sv, 1n, vmap, smap, cons(c2, cons(c1, cons(c0, acc))));
      }
    } else {
      return cons("false", acc);
    }
  } else {
    return cons("false", acc);
  }
}

/** Accumulates `aVecRef` field bindings for sub-patterns of a vector, struct, or data-variant pattern. */
export function xalAvalPatVecBinds(pats: unknown, sv: unknown, idx: unknown, vmap: unknown, smap: unknown, bnds: unknown, bvs: unknown): unknown {
  if ((pats === null)) {
    return cons(bnds, bvs);
  } else {
    const res = xalAvalPatBinds(head(pats), ("(aVecRef " + sv + " (AVal.int " + String(idx) + "))"), vmap, smap, bnds, bvs);
    return xalAvalPatVecBinds(tail(pats), sv, al_wrap((idx + 1n)), vmap, smap, head(res), tail(res));
  }
}

/**
 * Extracts Lean `(var . scrutinee-projection)` bindings introduced by a `match` pattern (an `else` left after
 * `xal-mnorm-pat` binds like any variable).
 */
export function xalAvalPatBinds(pat: unknown, sv: unknown, vmap: unknown, smap: unknown, bnds: unknown, bvs: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return cons(bnds, bvs);
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) ||
      ((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return cons(bnds, bvs);
    } else {
      return cons(cons(cons(xalLeanVar(pat), sv), bnds), cons(pat, bvs));
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    const args = tail(pat);
    if (al_eq(hd, sym("quote"))) {
      return cons(bnds, bvs);
    } else if (al_eq(hd, sym("list"))) {
      return xalAvalPatBinds(xalDesugarListPat(args), sv, vmap, smap, bnds, bvs);
    } else if ((al_eq(hd, sym("cons")) && (xalProperListLen(args) === 2n))) {
      const r1 = xalAvalPatBinds(nth(0n, args), ("(aCar " + sv + ")"), vmap, smap, bnds, bvs);
      return xalAvalPatBinds(nth(1n, args), ("(aCdr " + sv + ")"), vmap, smap, head(r1), tail(r1));
    } else if (al_eq(hd, sym("vec"))) {
      return xalAvalPatVecBinds(args, sv, 0n, vmap, smap, bnds, bvs);
    } else if ((((!(vmap === null)) && vmap.has(hd)) || ((!(smap === null)) && smap.has(hd)))) {
      return xalAvalPatVecBinds(args, sv, 1n, vmap, smap, bnds, bvs);
    } else {
      return cons(bnds, bvs);
    }
  } else {
    return cons(bnds, bvs);
  }
}

/** Wraps an emitted match arm body in nested Lean `let` bindings for all pattern variables. */
export function xalAvalWrapBindsRev(rbnds: unknown, bstr: unknown): unknown {
  if ((rbnds === null)) {
    return bstr;
  } else {
    const b = head(rbnds);
    return xalAvalWrapBindsRev(tail(rbnds), ("(let " + head(b) + " := " + tail(b) + "; " + bstr + ")"));
  }
}

/** Reports whether any sub-pattern in an `(or ...)` list matches a declared `data` ADT constructor. */
export function xalPatListHasAdtP(pats: unknown, vmap: unknown): unknown {
  if ((pats === null)) {
    return null;
  } else if (al_truthy(xalPatHasAdtP(head(pats), vmap))) {
    return true;
  } else {
    return xalPatListHasAdtP(tail(pats), vmap);
  }
}

/** Checks whether a single pattern references a `data` variant constructor (including inside `or`). */
export function xalPatHasAdtP(pat: unknown, vmap: unknown): unknown {
  if ((symbolp(pat) &&
    (!(al_eq(pat, true))) &&
    (!(al_eq(pat, sym("else")))) &&
    (!(al_eq(pat, sym("_")))) &&
    vmap.has(pat))) {
    return true;
  } else if ((pairp(pat) &&
    symbolp(head(pat)) &&
    al_truthy(xalnTagP(pat, sym("or"))) &&
    al_truthy(xalProperListP(pat)))) {
    return xalPatListHasAdtP(tail(pat), vmap);
  } else if ((pairp(pat) && symbolp(head(pat)) && vmap.has(head(pat)))) {
    return true;
  } else {
    return null;
  }
}

/** Detects ADT matches so a bare `t` arm acts as a wildcard fallback matching compiler semantics. */
export function xalMatchHasAdtP(clauses: unknown, vmap: unknown): unknown {
  if (((clauses === null) || (vmap === null))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xalMatchHasAdtP(tail(clauses), vmap);
    } else if (al_truthy(xalPatHasAdtP(head(cl), vmap))) {
      return true;
    } else {
      return xalMatchHasAdtP(tail(clauses), vmap);
    }
  }
}

/**
 * Recognizes a bare `t` alternative of an `(or ...)` pattern: a literal `t`, never an ADT wildcard (an `else`
 * alternative is an ordinary binder).
 */
export function xalPatOrLitTP(pat: unknown): unknown {
  return al_eq(pat, true);
}

/** Tags each match clause with whether it originated from an expanded `(or ...)` pattern. */
export function xalTagMatchClauses(clauses: unknown, fromOr: unknown, acc: unknown): unknown {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    return xalTagMatchClauses(tail(clauses), fromOr, cons([head(clauses), fromOr], acc));
  }
}

/** Expands an `(or p1 p2 ...)` arm into individual tagged clauses so `t`/`else` inside `or` stays literal. */
export function xalMatchExpandOrTaggedRev(ralts: unknown, restCl: unknown, rest: unknown): unknown {
  if ((ralts === null)) {
    return rest;
  } else {
    return xalMatchExpandOrTaggedRev(tail(ralts), restCl, cons([cons(head(ralts), restCl), true], rest));
  }
}

/** Expands reversed `(or ...)` pattern alternatives into separate clauses sharing the same guard and body. */
export function xalMatchExpandOrClausesRev(ralts: unknown, restCl: unknown, rest: unknown): unknown {
  if ((ralts === null)) {
    return rest;
  } else {
    return xalMatchExpandOrClausesRev(tail(ralts), restCl, cons(cons(head(ralts), restCl), rest));
  }
}

/** Flattens nested top-level `(or ...)` alternatives in order, as the runtime does: `(or (or a b) c)` = `(or a b c)`. */
export function xalOrPatFlatAlts(pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return reverse(acc);
  } else if ((pairp(head(pats)) &&
    al_truthy(xalProperListP(head(pats))) &&
    al_truthy(xalnTagP(head(pats), sym("or"))))) {
    return xalOrPatFlatAlts(tail(pats), xalRevAppend(xalOrPatFlatAlts(cdar(pats), null), acc));
  } else {
    return xalOrPatFlatAlts(tail(pats), cons(head(pats), acc));
  }
}

/**
 * Lowers the alternatives of a guarded `(or ...)` clause (F2): a failed pattern tries the next alternative, but the
 * guard runs once, for the first matching alternative, and on failure calls `__xal_ofall` (the clauses after the
 * whole `or` clause) exactly like the runtime, instead of retrying the guard on later alternatives.
 */
export function xalEmitOrGuardAlts(alts: unknown, guard: unknown, body: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((alts === null)) {
    return "__xal_ofall ()";
  } else {
    const pat = head(alts);
    const vmap = xalTenvVmap(tenv);
    const smap = xalTenvSmap(tenv);
    const isWild = al_eq(pat, sym("_"));
    const conds = (al_truthy(isWild) ? null : reverse(xalAvalPatConds(pat, "__xal_m", vmap, smap, null)));
    const bres = (al_truthy(isWild) ? cons(null, null) : xalAvalPatBinds(pat, "__xal_m", vmap, smap, null, null));
    const newBvs = xalAppendFast(tail(bres), bvars);
    const iv2 = xalRemoveSyms(tail(bres), intVars);
    const arm = xalAvalWrapBindsRev(head(bres), ("(if aTruth " + xalEmitExpr(guard, nf, iv2, tenv, newBvs) + " then " + xalEmitProgn(body, nf, iv2, tenv, newBvs) + " else __xal_ofall ())"));
    if ((conds === null)) {
      return arm;
    } else {
      return ("(if (" + xalJoin(conds, " && ") + ") then " + arm + " else " + xalEmitOrGuardAlts(tail(alts), guard, body, nf, intVars, tenv, bvars) + ")");
    }
  }
}

/** Distributes nested `(or ...)` patterns inside constructor arguments into flat alternatives (bounded by `cap`). */
export function xalDistPatOr(pat: unknown, cap: unknown): unknown {
  if ((cap <= 0n)) {
    return [pat];
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && al_eq(head(pat), sym("or")))) {
    return xalDistPatOrAlts(tail(pat), cap, null);
  } else if ((pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    symbolp(head(pat)) &&
    (!(al_eq(head(pat), sym("quote")))) &&
    (!(al_eq(head(pat), sym("__xa_vec_lit")))))) {
    const argLists = xalDistPatArgs(tail(pat), cap);
    return xalWrapCtorArgLists(head(pat), argLists, null);
  } else {
    return [pat];
  }
}

/** Flattens alternatives of an `(or ...)` pattern during nested-`or` distribution. */
export function xalDistPatOrAlts(alts: unknown, cap: unknown, acc: unknown): unknown {
  if (((alts === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    const xs = xalDistPatOr(head(alts), cap);
    const n = xalProperListLen(xs);
    return xalDistPatOrAlts(tail(alts), al_wrap((cap - n)), xalRevAppend(xs, acc));
  }
}

/** Cartesian-expands constructor argument lists containing nested `(or ...)` patterns up to `cap`. */
export function xalDistPatArgs(args: unknown, cap: unknown): unknown {
  if ((args === null)) {
    return [null];
  } else {
    const heads = xalDistPatOr(head(args), cap);
    const tails = xalDistPatArgs(tail(args), cap);
    return xalCartConsPats(heads, tails, cap, null);
  }
}

/** Prepends each head pattern onto every tail pattern list up to `cap` total rows. */
export function xalCartConsPats(heads: unknown, tails: unknown, cap: unknown, acc: unknown): unknown {
  if (((heads === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    const row = xalConsEachTail(head(heads), tails, cap, null);
    const n = xalProperListLen(row);
    return xalCartConsPats(tail(heads), tails, al_wrap((cap - n)), xalRevAppend(row, acc));
  }
}

/** Prepends one head pattern onto each tail list up to `cap` entries. */
export function xalConsEachTail(h: unknown, tails: unknown, cap: unknown, acc: unknown): unknown {
  if (((tails === null) || (cap <= 0n))) {
    return reverse(acc);
  } else {
    return xalConsEachTail(h, tail(tails), al_wrap((cap - 1n)), cons(cons(h, head(tails)), acc));
  }
}

/** Wraps each distributed constructor argument list back with its constructor head symbol. */
export function xalWrapCtorArgLists(hd: unknown, argLists: unknown, acc: unknown): unknown {
  if ((argLists === null)) {
    return reverse(acc);
  } else {
    return xalWrapCtorArgLists(hd, tail(argLists), cons(cons(hd, head(argLists)), acc));
  }
}

/** Compiles `match` clauses (including `:when` guards and `or` patterns) into Lean conditionals with fallthrough thunks. */
export function xalEmitMatchClauses(clauses: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown, isAdt: unknown): unknown {
  if ((clauses === null)) {
    return "AVal.nil";
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const fromOr = (vecp(item) ? al_at(item, 1n) : null);
    const sr = xalSplitMatchClause(cl);
    if ((al_at(sr, 0n) === null)) {
      return xalEmitMatchClauses(tail(clauses), nf, intVars, tenv, bvars, isAdt);
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body0 = al_at(sr, 4n);
      const body = ((body0 === null) ? [null] : body0);
      const topOr = (pairp(pat) ? (al_truthy(xalProperListP(pat)) ? xalnTagP(pat, sym("or")) : null) : null);
      const nestedOr = ((!al_truthy(topOr)) ? xalPatHasOrP(pat) : null);
      if ((al_truthy(topOr) || al_truthy(nestedOr))) {
        const alts = (al_truthy(topOr) ? tail(pat) : xalDistPatOr(pat, 64n));
        if ((alts === null)) {
          return xalEmitMatchClauses(tail(clauses), nf, intVars, tenv, bvars, isAdt);
        } else if (al_truthy(hasg)) {
          return ("(let __xal_ofall := fun (_ : Unit) => " + xalEmitMatchClauses(tail(clauses), nf, intVars, tenv, bvars, isAdt) + "; " + xalEmitOrGuardAlts(xalOrPatFlatAlts(alts, null), guard, body, nf, intVars, tenv, bvars) + ")");
        } else {
          return xalEmitMatchClauses(xalMatchExpandOrTaggedRev(reverse(alts), tail(cl), tail(clauses)), nf, intVars, tenv, bvars, isAdt);
        }
      } else {
        const vmap = xalTenvVmap(tenv);
        const smap = xalTenvSmap(tenv);
        const isWild = (
          al_eq(pat, sym("_"))
            ? true
            : ((!al_truthy(fromOr)) ? (al_eq(pat, true) ? isAdt : null) : null)
        );
        const conds = (al_truthy(isWild) ? null : reverse(xalAvalPatConds(pat, "__xal_m", vmap, smap, null)));
        const bres = (al_truthy(isWild) ? cons(null, null) : xalAvalPatBinds(pat, "__xal_m", vmap, smap, null, null));
        const rbnds = head(bres);
        const newBvs = xalAppendFast(tail(bres), bvars);
        const iv2 = xalRemoveSyms(tail(bres), intVars);
        const rawBstr = xalEmitProgn(body, nf, iv2, tenv, newBvs);
        if (al_truthy(hasg)) {
          const gstr = xalEmitExpr(guard, nf, iv2, tenv, newBvs);
          const nextStr = xalEmitMatchClauses(tail(clauses), nf, intVars, tenv, bvars, isAdt);
          const gbody = xalAvalWrapBindsRev(rbnds, ("(if aTruth " + gstr + " then " + rawBstr + " else __xal_fall ())"));
          return ("(let __xal_fall := fun (_ : Unit) => " + nextStr + "; " + (
            (conds === null)
              ? gbody
              : ("if (" + xalJoin(conds, " && ") + ") then " + gbody + " else __xal_fall ()")
          ) + ")");
        } else {
          const bstr = xalAvalWrapBindsRev(rbnds, rawBstr);
          if ((conds === null)) {
            return bstr;
          } else {
            return ("(if (" + xalJoin(conds, " && ") + ") then " + bstr + " else " + xalEmitMatchClauses(tail(clauses), nf, intVars, tenv, bvars, isAdt) + ")");
          }
        }
      }
    }
  }
}

/** Translates a `match` form into Lean, propagating `AVal.err` scrutinees before testing pattern arms. */
export function xalEmitMatch(scrut: unknown, clauses: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  const isAdt = xalMatchHasAdtP(clauses, xalTenvVmap(tenv));
  return ("(let __xal_m := " + xalEmitExpr(scrut, nf, intVars, tenv, bvars) + "; if aIsErr __xal_m then __xal_m else " + xalEmitMatchClauses(xalTagMatchClauses(clauses, null, null), nf, intVars, tenv, bvars, isAdt) + ")");
}

/** Removes every occurrence of a shadowed symbol from a variable list (such as `int-vars`). */
export function xalRemoveSym(sym_2: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalRemoveSym(sym_2, tail(xs), (al_truthy(xalnTagP(xs, sym_2)) ? acc : cons(head(xs), acc)));
  }
}

/** Removes a list of newly bound symbols from an outer variable list to preserve lexical shadowing. */
export function xalRemoveSyms(syms: unknown, xs: unknown): unknown {
  if (((syms === null) || (xs === null))) {
    return xs;
  } else {
    return xalRemoveSyms(tail(syms), xalRemoveSym(head(syms), xs, null));
  }
}

/** Emits sequential `let*` bindings as nested Lean `let` expressions while tracking shadowed vars. */
export function xalEmitLetStar(binds: unknown, body: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((binds === null)) {
    return xalEmitProgn(body, nf, intVars, tenv, bvars);
  } else {
    const b = head(binds);
    const vsym = xalLetLhsSym(head(b));
    const vname = xalLeanVar(vsym);
    const vexpr = xalEmitExpr(head(tail(b)), nf, intVars, tenv, bvars);
    const iv2 = xalRemoveSym(vsym, intVars, null);
    return ("(let " + vname + " := " + vexpr + "; " + xalEmitLetStar(tail(binds), body, nf, iv2, tenv, cons(vsym, bvars)) + ")");
  }
}

/** Collects encoded Lean local parameter names for a parallel `let` binding header. */
export function xalLetParamNames(binds: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return reverse(acc);
  } else {
    return xalLetParamNames(tail(binds), cons(xalLeanVar(xalLetLhsSym(head(head(binds)))), acc));
  }
}

/** Emits all parallel `let` initializer expressions under the outer lexical environment. */
export function xalLetValExprs(binds: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return reverse(acc);
  } else {
    return xalLetValExprs(tail(binds), nf, intVars, tenv, bvars, cons(xalEmitExpr(head(tail(head(binds))), nf, intVars, tenv, bvars), acc));
  }
}

/** Translates parallel `let`/`par-let` as an immediately applied Lean lambda so bindings do not see each other. */
export function xalEmitLet(binds: unknown, body: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((binds === null)) {
    return xalEmitProgn(body, nf, intVars, tenv, bvars);
  } else if ((tail(binds) === null)) {
    return xalEmitLetStar(binds, body, nf, intVars, tenv, bvars);
  } else {
    const pnames = xalLetParamNames(binds, null);
    const vexprs = xalLetValExprs(binds, nf, intVars, tenv, bvars, null);
    const bns = xalBindNames(binds, null);
    const bvars2 = xalAppendFast(bns, bvars);
    const iv2 = xalRemoveSyms(bns, intVars);
    const bstr = xalEmitProgn(body, nf, iv2, tenv, bvars2);
    return ("((fun " + xalJoin(pnames, " ") + " => " + bstr + ") " + xalJoin(vexprs, " ") + ")");
  }
}

/** Emits `__xal_mvN` temporary `let` bindings for each produced value of a `mv-let`/`bind` form. */
export function xalEmitMvTmpBinds(es: unknown, idx: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xalEmitMvTmpBinds(tail(es), al_wrap((idx + 1n)), cons(("let __xal_mv" + String(idx) + " := " + head(es) + "; "), acc));
  }
}

/**
 * Runtime semantics (observed): the first variable gets the producer's first value, the remaining
 * variables get the remaining values of a literal (values ...) producer or nil; a producer that is not a
 * (values ...) form yields exactly one value.  Extra values are ignored, missing ones are nil.
 */
export function xalEmitMvVars(vars: unknown, idx: unknown, nvals: unknown, bstr: unknown): unknown {
  if ((vars === null)) {
    return bstr;
  } else {
    const v = xalLeanVar(head(vars));
    return ("(let " + v + " := " + ((idx < nvals) ? ("__xal_mv" + String(idx)) : "AVal.nil") + "; " + xalEmitMvVars(tail(vars), al_wrap((idx + 1n)), nvals, bstr) + ")");
  }
}

/** Translates `mv-let`/`bind`, binding multiple values from a direct `(values ...)` producer or padding with `AVal.nil`. */
export function xalEmitMvLet(vars: unknown, prod: unknown, body: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  const litVals = (pairp(prod) ? (al_truthy(xalnTagP(prod, sym("values"))) ? xalProperListP(prod) : null) : null);
  const pes = (
    al_truthy(litVals)
      ? xalEmitExprList(tail(prod), nf, intVars, tenv, bvars, null)
      : [xalEmitExpr(prod, nf, intVars, tenv, bvars)]
  );
  const bvars2 = xalAppendFast(vars, bvars);
  const iv2 = xalRemoveSyms(vars, intVars);
  const bstr = xalEmitProgn(body, nf, iv2, tenv, bvars2);
  const nvals = xalProperListLen(pes);
  return ("(" + xalJoin(xalEmitMvTmpBinds(pes, 0n, null), "") + xalEmitMvVars(vars, 0n, nvals, bstr) + ")");
}

/** Folds key-value pairs from a `(map k1 v1 ...)` literal into nested `aMapPut` calls over `aMapEmpty`. */
export function xalEmitMapLit(es: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else if ((tail(es) === null)) {
    return acc;
  } else {
    return xalEmitMapLit(tail(tail(es)), ("(aMapPut " + acc + " " + head(es) + " " + head(tail(es)) + ")"));
  }
}

/** Maps 1-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names. */
export function xalBuiltinUnary(op: unknown): unknown {
  switch (op) {
    case sym("car"):
    {
      return "aCar";
    }
    case sym("cdr"):
    {
      return "aCdr";
    }
    case sym("cadr"):
    {
      return "aCadr";
    }
    case sym("cddr"):
    {
      return "aCddr";
    }
    case sym("caar"):
    {
      return "aCaar";
    }
    case sym("cdar"):
    {
      return "aCdar";
    }
    case sym("null"):
    {
      return "aNull";
    }
    case sym("not"):
    {
      return "aNot";
    }
    case sym("pairp"):
    {
      return "aPairp";
    }
    case sym("numberp"):
    {
      return "aNumP";
    }
    case sym("symbolp"):
    {
      return "aSymP";
    }
    case sym("stringp"):
    {
      return "aStrP";
    }
    case sym("vecp"):
    {
      return "aVecP";
    }
    case sym("mapp"):
    {
      return "aMapP";
    }
    case sym("reverse"):
    {
      return "aReverse";
    }
    case sym("length"):
    {
      return "aLength";
    }
    case sym("vec-len"):
    {
      return "aVecLen";
    }
    case sym("map-len"):
    {
      return "aMapLen";
    }
    case sym("len"):
    {
      return "aLen";
    }
    case sym("string-length"):
    {
      return "aStrLen";
    }
    case sym("symbol-to-string"):
    {
      return "aSymToStr";
    }
    case sym("string-to-symbol"):
    {
      return "aStrToSym";
    }
    case sym("sym"):
    {
      return "aSym";
    }
    case sym("number-to-string"):
    {
      return "aNumToStr";
    }
    case sym("str"):
    {
      return "aStr";
    }
    case sym("string-to-number"):
    {
      return "aInt";
    }
    case sym("int"):
    {
      return "aInt";
    }
    case sym("i64-vec-from-list"):
    {
      return "aI64VecFromList";
    }
    case sym("i64-vec-len"):
    {
      return "aI64VecLen";
    }
    case sym("i64-vec-sum"):
    {
      return "aI64VecSum";
    }
    case sym("i64-vecp"):
    {
      return "aI64VecP";
    }
    case sym("f64-vecp"):
    {
      return "aF64VecP";
    }
    case sym("f32-vec-from-list"):
    {
      return "aF32VecFromList";
    }
    case sym("f32-vec-len"):
    {
      return "aF32VecLen";
    }
    case sym("f32-vec-sum"):
    {
      return "aF32VecSum";
    }
    case sym("f32-vecp"):
    {
      return "aF32VecP";
    }
    case sym("i32-vec-from-list"):
    {
      return "aI32VecFromList";
    }
    case sym("i32-vec-len"):
    {
      return "aI32VecLen";
    }
    case sym("i32-vec-sum"):
    {
      return "aI32VecSum";
    }
    case sym("i32-vecp"):
    {
      return "aI32VecP";
    }
    case sym("u8-vec-from-list"):
    {
      return "aU8VecFromList";
    }
    case sym("u8-vec-len"):
    {
      return "aU8VecLen";
    }
    case sym("u8-vec-sum"):
    {
      return "aU8VecSum";
    }
    case sym("u8-vecp"):
    {
      return "aU8VecP";
    }
    default:
    {
      return null;
    }
  }
}

/** Maps 2-argument pure Alien builtins to their corresponding Lean `AVal` prelude function names. */
export function xalBuiltinBinary(op: unknown): unknown {
  switch (op) {
    case sym("cons"):
    {
      return "aCons";
    }
    case sym("/"):
    {
      return "aDiv";
    }
    case sym("mod"):
    {
      return "aMod";
    }
    case sym("fx/"):
    {
      return "aFxDiv";
    }
    case sym("fxmod"):
    {
      return "aFxMod";
    }
    case sym("fxand"):
    {
      return "aFxAnd";
    }
    case sym("fxor"):
    {
      return "aFxOr";
    }
    case sym("fxxor"):
    {
      return "aFxXor";
    }
    case sym("fxshl"):
    {
      return "aFxShl";
    }
    case sym("fxshr"):
    {
      return "aFxShr";
    }
    case sym("<"):
    {
      return "aLt";
    }
    case sym(">"):
    {
      return "aGt";
    }
    case sym("<="):
    {
      return "aLe";
    }
    case sym(">="):
    {
      return "aGe";
    }
    case sym("="):
    {
      return "aNumEq";
    }
    case sym("fx<"):
    {
      return "aFxLt";
    }
    case sym("fx>"):
    {
      return "aFxGt";
    }
    case sym("fx<="):
    {
      return "aFxLe";
    }
    case sym("fx>="):
    {
      return "aFxGe";
    }
    case sym("fx="):
    {
      return "aFxEq";
    }
    case sym("eq"):
    {
      return "aEq";
    }
    case sym("equal"):
    {
      return "aEqual";
    }
    case sym("map-get"):
    {
      return "aMapGet";
    }
    case sym("get"):
    {
      return "aMapGet";
    }
    case sym("map-has"):
    {
      return "aMapHas";
    }
    case sym("has"):
    {
      return "aMapHas";
    }
    case sym("map-del"):
    {
      return "aMapDel";
    }
    case sym("del"):
    {
      return "aMapDel";
    }
    case sym("char-code-at"):
    {
      return "aCharCodeAt";
    }
    case sym("byte"):
    {
      return "aCharCodeAt";
    }
    case sym("vec-ref"):
    {
      return "aVecRef";
    }
    case sym("at"):
    {
      return "aAt";
    }
    case sym("nth"):
    {
      return "aNth";
    }
    case sym("assoc"):
    {
      return "aAssoc";
    }
    case sym("member"):
    {
      return "aMember";
    }
    case sym("list-head-or"):
    {
      return "aListHeadOr";
    }
    case sym("i64-vec-make"):
    {
      return "aI64VecMake";
    }
    case sym("i64-vec-ref"):
    {
      return "aI64VecRef";
    }
    case sym("f32-vec-make"):
    {
      return "aF32VecMake";
    }
    case sym("f32-vec-ref"):
    {
      return "aF32VecRef";
    }
    case sym("f32-vec-dot"):
    {
      return "aF32VecDot";
    }
    case sym("f32-vec-add"):
    {
      return "aF32VecAdd";
    }
    case sym("f32-vec-scale"):
    {
      return "aF32VecScale";
    }
    case sym("i32-vec-make"):
    {
      return "aI32VecMake";
    }
    case sym("i32-vec-ref"):
    {
      return "aI32VecRef";
    }
    case sym("i32-vec-add"):
    {
      return "aI32VecAdd";
    }
    case sym("i32-vec-dot"):
    {
      return "aI32VecDot";
    }
    case sym("u8-vec-make"):
    {
      return "aU8VecMake";
    }
    case sym("u8-vec-ref"):
    {
      return "aU8VecRef";
    }
    default:
    {
      return null;
    }
  }
}

/** Maps 3-argument typed-vector Alien builtins to their Lean `AVal` prelude function names. */
export function xalBuiltinTernary(op: unknown): unknown {
  switch (op) {
    case sym("map-get-or"):
    {
      return "aMapGetOr";
    }
    case sym("get-or"):
    {
      return "aMapGetOr";
    }
    case sym("vec-get-or"):
    {
      return "aVecGetOr";
    }
    case sym("f32-vec-set"):
    {
      return "aF32VecSet";
    }
    case sym("i32-vec-set"):
    {
      return "aI32VecSet";
    }
    case sym("u8-vec-set"):
    {
      return "aU8VecSet";
    }
    case sym("u8-vec-find"):
    {
      return "aU8VecFind";
    }
    default:
    {
      return null;
    }
  }
}

/** Core AST-to-Lean `AVal` expression translator handling special forms, builtins, ADT ctors, and fuel-passing calls. */
export function xalEmitExpr(expr: unknown, nf: unknown, intVars: unknown, tenv: unknown, bvars: unknown): unknown {
  if ((expr === null)) {
    return "AVal.nil";
  } else if (al_eq(expr, true)) {
    return "aTrue";
  } else if (numberp(expr)) {
    return ("(AVal.int " + xalLeanInt(expr) + ")");
  } else if (stringp(expr)) {
    return ("(AVal.str " + xalLeanStr(expr) + ")");
  } else if (symbolp(expr)) {
    if (((!(intVars === null)) && al_truthy(member(expr, intVars)))) {
      return ("(AVal.int " + xalLeanVar(expr) + ")");
    } else if (al_truthy(member(expr, bvars))) {
      return xalLeanVar(expr);
    } else {
      const vmap = xalTenvVmap(tenv);
      if (((!(vmap === null)) && vmap.has(expr) && (al_at(vmap.get(expr), 2n) === null))) {
        return "(aUnmodelled \"nullary-ctor-fn\" AVal.nil)";
      } else {
        return xalLeanIdent(expr);
      }
    }
  } else if (vecp(expr)) {
    return xalEmitDatum(expr);
  } else if ((!pairp(expr))) {
    return "AVal.nil";
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if (al_eq(hd, sym("quote"))) {
      return xalEmitDatum(head(args));
    } else if ((al_eq(hd, sym("__xa_vec_lit")) && al_truthy(xalProperListP(args)))) {
      return ("(AVal.vec [" + xalJoin(xalEmitDatumList(args, null), ", ") + "])");
    } else if (al_eq(hd, sym("if"))) {
      const c = xalEmitExpr(nth(0n, args), nf, intVars, tenv, bvars);
      const tbr = xalEmitExpr(nth(1n, args), nf, intVars, tenv, bvars);
      const fbr = (
        (xalProperListLen(args) >= 3n)
          ? xalEmitExpr(nth(2n, args), nf, intVars, tenv, bvars)
          : "AVal.nil"
      );
      return ("(if aTruth " + c + " then " + tbr + " else " + fbr + ")");
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")))) {
      return xalEmitLet(head(args), tail(args), nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("let*"))) {
      return xalEmitLetStar(head(args), tail(args), nf, intVars, tenv, bvars);
    } else if ((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind")))) {
      return xalEmitMvLet(head(args), head(tail(args)), tail(tail(args)), nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("values"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "AVal.nil";
      } else if ((tail(es) === null)) {
        return head(es);
      } else {
        return ("(aList [" + xalJoin(es, ", ") + "])");
      }
    } else if ((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena")))) {
      return xalEmitProgn(args, nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("and"))) {
      return xalEmitAnd(args, nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("or"))) {
      return xalEmitOr(args, nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("cond"))) {
      return xalEmitCond(args, nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("case"))) {
      return ("(let __xal_sc := " + xalEmitExpr(head(args), nf, intVars, tenv, bvars) + "; " + xalEmitCaseClauses(tail(args), nf, intVars, tenv, bvars) + ")");
    } else if (al_eq(hd, sym("match"))) {
      return xalEmitMatch(head(args), tail(args), nf, intVars, tenv, bvars);
    } else if (al_eq(hd, sym("+"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 0)";
      } else if ((tail(es) === null)) {
        return head(es);
      } else {
        return xalFoldLeft("aAdd", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("fx+"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 0)";
      } else if ((tail(es) === null)) {
        return ("(aFxAdd (AVal.int 0) " + head(es) + ")");
      } else {
        return xalFoldLeft("aFxAdd", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("*"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 1)";
      } else if ((tail(es) === null)) {
        return head(es);
      } else {
        return xalFoldLeft("aMul", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("fx*"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 1)";
      } else if ((tail(es) === null)) {
        return ("(aFxMul (AVal.int 1) " + head(es) + ")");
      } else {
        return xalFoldLeft("aFxMul", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("-"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 0)";
      } else if ((tail(es) === null)) {
        return ("(aSub (AVal.int 0) " + head(es) + ")");
      } else {
        return xalFoldLeft("aSub", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("fx-"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.int 0)";
      } else if ((tail(es) === null)) {
        return ("(aFxSub (AVal.int 0) " + head(es) + ")");
      } else {
        return xalFoldLeft("aFxSub", tail(es), head(es));
      }
    } else if (al_eq(hd, sym("list"))) {
      return ("(aList [" + xalJoin(xalEmitExprList(args, nf, intVars, tenv, bvars, null), ", ") + "])");
    } else if (al_eq(hd, sym("vec"))) {
      return ("(AVal.vec [" + xalJoin(xalEmitExprList(args, nf, intVars, tenv, bvars, null), ", ") + "])");
    } else if (al_eq(hd, sym("append"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "AVal.nil";
      } else if ((tail(es) === null)) {
        return head(es);
      } else {
        const rev = reverse(es);
        return xalFoldRightRev("aAppend", tail(rev), head(rev));
      }
    } else if ((al_eq(hd, sym("string-append")) || al_eq(hd, sym("cat")))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      if ((es === null)) {
        return "(AVal.str \"\")";
      } else if ((tail(es) === null)) {
        return head(es);
      } else {
        return xalFoldLeft("aStrAppend", tail(es), head(es));
      }
    } else if ((al_eq(hd, sym("substring")) || al_eq(hd, sym("sub")))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return ("(aSubstring " + xalJoin(es, " ") + ")");
    } else if (al_eq(hd, sym("make-map"))) {
      return "aMapEmpty";
    } else if (al_eq(hd, sym("map"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return xalEmitMapLit(es, "aMapEmpty");
    } else if (al_eq(hd, sym("map-put"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return ("(aMapPut " + xalJoin(es, " ") + ")");
    } else if (al_eq(hd, sym("put"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return ("(aPut " + xalJoin(es, " ") + ")");
    } else if (al_eq(hd, sym("vec-set"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return ("(aVecSet " + xalJoin(es, " ") + ")");
    } else if (al_eq(hd, sym("i64-vec-set"))) {
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return ("(aI64VecSet " + xalJoin(es, " ") + ")");
    } else if (((!(xalBuiltinUnary(hd) === null)) && (xalProperListLen(args) === 1n))) {
      return ("(" + xalBuiltinUnary(hd) + " " + xalEmitExpr(head(args), nf, intVars, tenv, bvars) + ")");
    } else if (((al_eq(hd, sym("fxshl")) || al_eq(hd, sym("fxshr"))) &&
      (xalProperListLen(args) === 2n) &&
      numberp(nth(1n, args)) &&
      (!(al_truthy(xalSafeConstForCmp(nth(1n, args), true)))))) {
      return ("(" + (al_eq(hd, sym("fxshl")) ? "aFxShlLit" : "aFxShrLit") + " " + xalEmitExpr(nth(0n, args), nf, intVars, tenv, bvars) + " " + xalLeanInt(nth(1n, args)) + ")");
    } else if (((!(xalBuiltinBinary(hd) === null)) && (xalProperListLen(args) === 2n))) {
      return ("(" + xalBuiltinBinary(hd) + " " + xalEmitExpr(nth(0n, args), nf, intVars, tenv, bvars) + " " + xalEmitExpr(nth(1n, args), nf, intVars, tenv, bvars) + ")");
    } else if (((!(xalBuiltinTernary(hd) === null)) && (xalProperListLen(args) === 3n))) {
      return ("(" + xalBuiltinTernary(hd) + " " + xalEmitExpr(nth(0n, args), nf, intVars, tenv, bvars) + " " + xalEmitExpr(nth(1n, args), nf, intVars, tenv, bvars) + " " + xalEmitExpr(nth(2n, args), nf, intVars, tenv, bvars) + ")");
    } else if (al_truthy((() => {
      const vmap = xalTenvVmap(tenv);
      return (
        al_bool((!(vmap === null))) &&
        (
          al_bool(vmap.has(hd)) &&
          al_bool((xalProperListLen(args) === xalProperListLen(al_at(vmap.get(hd), 2n))))
        )
      );
    })())) {
      const vi = xalTenvVmap(tenv).get(hd);
      const tag = xalDataTag(al_at(vi, 0n), al_at(vi, 1n));
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      return xalDataCtorWrap(tag, al_at(vi, 3n), es);
    } else {
      const lname = xalLeanIdent(hd);
      const es = xalEmitExprList(args, nf, intVars, tenv, bvars, null);
      const needF = al_bool(nf.has(hd));
      const allArgs = (al_truthy(needF) ? cons("fuel", es) : es);
      if ((allArgs === null)) {
        return lname;
      } else {
        return ("(" + lname + " " + xalJoin(allArgs, " ") + ")");
      }
    }
  }
}

/**
 * Direct unboxed Int expression emitter (for auto-detected pure integer functions)
 * Maps fixnum binary operators to their unboxed Lean `Int -> Int -> Int` wrapping helpers.
 */
export function xalFxBinIntFn(op: unknown): unknown {
  switch (op) {
    case sym("fx+"):
    {
      return "aFxAddInt";
    }
    case sym("fx-"):
    {
      return "aFxSubInt";
    }
    case sym("fx*"):
    {
      return "aFxMulInt";
    }
    case sym("fx/"):
    {
      return "aFxDivInt";
    }
    case sym("fxmod"):
    {
      return "aFxModInt";
    }
    case sym("fxand"):
    {
      return "aFxAndInt";
    }
    case sym("fxor"):
    {
      return "aFxOrInt";
    }
    case sym("fxxor"):
    {
      return "aFxXorInt";
    }
    case sym("fxshl"):
    {
      return "aFxShlInt";
    }
    case sym("fxshr"):
    {
      return "aFxShrInt";
    }
    default:
    {
      return null;
    }
  }
}

/** Identifies fixnum comparison operators whose unboxed `Int` operands must be wrapped with `aFxWrap`. */
export function xalFxCmpOpP(op: unknown): unknown {
  switch (op) {
    case sym("fx<"):
    {
      return true;
    }
    case sym("fx>"):
    {
      return true;
    }
    case sym("fx<="):
    {
      return true;
    }
    case sym("fx>="):
    {
      return true;
    }
    case sym("fx="):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Maps unbounded arithmetic and comparison operators to Lean infix operator tokens. */
export function xalIntOpStr(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return "+";
    }
    case sym("-"):
    {
      return "-";
    }
    case sym("*"):
    {
      return "*";
    }
    case sym("<"):
    {
      return "<";
    }
    case sym("fx<"):
    {
      return "<";
    }
    case sym(">"):
    {
      return ">";
    }
    case sym("fx>"):
    {
      return ">";
    }
    case sym("<="):
    {
      return "<=";
    }
    case sym("fx<="):
    {
      return "<=";
    }
    case sym(">="):
    {
      return ">=";
    }
    case sym("fx>="):
    {
      return ">=";
    }
    case sym("="):
    {
      return "=";
    }
    case sym("fx="):
    {
      return "=";
    }
    default:
    {
      return "+";
    }
  }
}

/** Translates a list of pure-Int argument expressions into unboxed Lean `Int` terms. */
export function xalEmitIntArgs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalEmitIntArgs(tail(xs), cons(xalEmitIntExpr(head(xs)), acc));
  }
}

/** Left-folds an infix Lean operator string across emitted `Int` operand strings. */
export function xalFoldInfix(op: unknown, items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xalFoldInfix(op, tail(items), ("(" + acc + " " + op + " " + head(items) + ")"));
  }
}

/** Emits sequential `let*` bindings inside unboxed `Int` companion functions. */
export function xalEmitIntLetStar(binds: unknown, body: unknown): unknown {
  if ((binds === null)) {
    return xalEmitIntExpr(body);
  } else {
    const b = head(binds);
    return ("(let " + xalLeanVar(xalLetLhsSym(head(b))) + " := " + xalEmitIntExpr(head(tail(b))) + "; " + xalEmitIntLetStar(tail(binds), body) + ")");
  }
}

/** Emits all initializer expressions of a parallel `let` inside an unboxed `Int` companion. */
export function xalIntLetValExprs(binds: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return reverse(acc);
  } else {
    return xalIntLetValExprs(tail(binds), cons(xalEmitIntExpr(head(tail(head(binds)))), acc));
  }
}

/** Emits parallel `let`/`par-let` as an immediately applied lambda in unboxed `Int` companions. */
export function xalEmitIntLet(binds: unknown, body: unknown): unknown {
  if ((binds === null)) {
    return xalEmitIntExpr(body);
  } else if ((tail(binds) === null)) {
    return xalEmitIntLetStar(binds, body);
  } else {
    const pnames = xalLetParamNames(binds, null);
    const vexprs = xalIntLetValExprs(binds, null);
    const bstr = xalEmitIntExpr(body);
    return ("((fun " + xalJoin(pnames, " ") + " => " + bstr + ") " + xalJoin(vexprs, " ") + ")");
  }
}

/** Translates a verified pure-Int expression directly into unboxed Lean `Int` arithmetic. */
export function xalEmitIntExpr(expr: unknown): unknown {
  if (numberp(expr)) {
    return xalLeanInt(expr);
  } else if (symbolp(expr)) {
    return xalLeanVar(expr);
  } else if (pairp(expr)) {
    const hd = head(expr);
    const args = tail(expr);
    if (al_eq(hd, sym("if"))) {
      const c = nth(0n, args);
      const cop = xalIntOpStr(head(c));
      const cl0 = xalEmitIntExpr(nth(1n, c));
      const cr0 = xalEmitIntExpr(nth(2n, c));
      const isFx = xalFxCmpOpP(head(c));
      const cl = (al_truthy(isFx) ? ("(aFxWrap " + cl0 + ")") : cl0);
      const cr = (al_truthy(isFx) ? ("(aFxWrap " + cr0 + ")") : cr0);
      return ("(if " + cl + " " + cop + " " + cr + " then " + xalEmitIntExpr(nth(1n, args)) + " else " + xalEmitIntExpr(nth(2n, args)) + ")");
    } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")))) {
      return xalEmitIntLet(head(args), head(tail(args)));
    } else if (al_eq(hd, sym("let*"))) {
      return xalEmitIntLetStar(head(args), head(tail(args)));
    } else if ((al_eq(hd, sym("-")) && (xalProperListLen(args) === 1n))) {
      return ("(0 - " + xalEmitIntExpr(head(args)) + ")");
    } else if ((al_eq(hd, sym("fx-")) && (xalProperListLen(args) === 1n))) {
      return ("(aFxSubInt 0 " + xalEmitIntExpr(head(args)) + ")");
    } else if (al_eq(hd, sym("/"))) {
      const es = xalEmitIntArgs(args, null);
      return ("(Int.fdiv " + nth(0n, es) + " " + nth(1n, es) + ")");
    } else if (al_eq(hd, sym("mod"))) {
      const es = xalEmitIntArgs(args, null);
      return ("(Int.fmod " + nth(0n, es) + " " + nth(1n, es) + ")");
    } else if ((!(xalFxBinIntFn(hd) === null))) {
      const es = xalEmitIntArgs(args, null);
      const fxop = xalFxBinIntFn(hd);
      if ((tail(es) === null)) {
        return ("(aFxWrap " + head(es) + ")");
      } else {
        return xalFoldLeft(fxop, tail(es), head(es));
      }
    } else {
      const es = xalEmitIntArgs(args, null);
      if ((tail(es) === null)) {
        return head(es);
      } else {
        return xalFoldInfix(xalIntOpStr(hd), tail(es), head(es));
      }
    }
  } else {
    return "0";
  }
}

/** Formats a parameter list as Lean typed binders `(__xal_var_x : Ty)` separated by spaces. */
export function xalFmtParamsLoop(params: unknown, ty: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return xalJoin(reverse(acc), " ");
  } else {
    return xalFmtParamsLoop(tail(params), ty, cons(("(" + xalLeanVar(head(params)) + " : " + ty + ")"), acc));
  }
}

/** Converts hyphen/underscore/slash-separated symbol bytes into a PascalCase Lean type identifier. */
export function xalLeanPascalLoop(s: unknown, i: unknown, n: unknown, cap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    const res = bytesConcat(reverse(acc));
    if ((al_len(res) === 0n)) {
      return "StructVal";
    } else {
      return res;
    }
  } else {
    const c = al_at(s, i);
    if (((c === 45n) || (c === 95n) || (c === 46n) || (c === 47n))) {
      return xalLeanPascalLoop(s, al_wrap((i + 1n)), n, true, acc);
    } else if ((al_truthy(cap) && (c >= 97n) && (c <= 122n))) {
      return xalLeanPascalLoop(s, al_wrap((i + 1n)), n, null, cons(bytesByte(al_wrap((c - 32n))), acc));
    } else if (al_truthy(xalIsIdentChar(c))) {
      return xalLeanPascalLoop(s, al_wrap((i + 1n)), n, null, cons(stringRef(s, i), acc));
    } else {
      return xalLeanPascalLoop(s, al_wrap((i + 1n)), n, null, cons(xalSanChar(c), acc));
    }
  }
}

/** Builds a PascalCase Lean identifier for structs/ADTs, prefixing `S` if it would start with a digit. */
export function xalLeanPascalIdent(sym_2: unknown): unknown {
  const raw = (symbolp(sym_2) ? String(sym_2) : sym_2);
  const p = xalLeanPascalLoop(raw, 0n, al_len(raw), true, null);
  const c0 = al_at(p, 0n);
  if (((c0 >= 48n) && (c0 <= 57n))) {
    return ("S" + p);
  } else {
    return p;
  }
}

/** Maps an Alien struct or data type name to a PascalCase Lean type name, avoiding Lean builtin type collisions. */
export function xalLeanTypeIdent(sym_2: unknown): unknown {
  const p = xalLeanPascalIdent(sym_2);
  if ((al_equal(p, "Type") ||
    al_equal(p, "Prop") ||
    al_equal(p, "Sort") ||
    al_equal(p, "Int") ||
    al_equal(p, "Bool") ||
    al_equal(p, "String") ||
    al_equal(p, "Float") ||
    al_equal(p, "Nat") ||
    al_equal(p, "List") ||
    al_equal(p, "Option") ||
    al_equal(p, "AVal") ||
    al_equal(p, "Unit") ||
    al_equal(p, "Char"))) {
    return (p + "Val");
  } else {
    return p;
  }
}

/** Sanitizes an ADT variant constructor name into a valid Lean inductive constructor identifier. */
export function xalLeanVariantIdent(sym_2: unknown): unknown {
  return xalLeanIdent(sym_2);
}

/** Maps scalar Alien type symbols (`i64`/`int`/`fixnum`, `f64`/`float`, `bool`, `str`/`string`) to internal kind tags. */
export function xalScalarKind(ty: unknown): unknown {
  if ((!symbolp(ty))) {
    return null;
  } else {
    const s = stringDowncase(String(ty));
    if ((al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum"))) {
      return sym("int");
    } else if ((al_equal(s, "f64") || al_equal(s, "float"))) {
      return sym("float");
    } else if (al_equal(s, "bool")) {
      return sym("bool");
    } else if ((al_equal(s, "str") || al_equal(s, "string"))) {
      return sym("str");
    } else {
      return null;
    }
  }
}

/** Tests whether an internal type-kind descriptor represents a homogeneous typed `(list T)`. */
export function xalListKindP(k: unknown): unknown {
  return (pairp(k) ? xalnTagP(k, sym("list")) : null);
}

/** Extracts instantiated type-argument kinds from a parameterized `(data ...)` or `(struct ...)` kind. */
export function xalKindTargs(k: unknown): unknown {
  if ((pairp(k) &&
    (al_truthy(xalnTagP(k, sym("data"))) || al_truthy(xalnTagP(k, sym("struct")))) &&
    pairp(tail(k)) &&
    pairp(tail(tail(k))))) {
    return nth(2n, k);
  } else {
    return null;
  }
}

/** Resolves a list of Alien type arguments into internal type-kind descriptors, failing on any unsupported arg. */
export function xalTypeKindList(tys: unknown, tpEnv: unknown, smap: unknown, dmap: unknown, allowAval: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return cons(true, reverse(acc));
  } else {
    const k = xalTypeKindIn(head(tys), tpEnv, smap, dmap, allowAval);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xalTypeKindList(tail(tys), tpEnv, smap, dmap, allowAval, cons(k, acc));
    }
  }
}

/** Resolves an Alien type expression under generic type-parameter bindings into an internal kind descriptor. */
export function xalTypeKindIn(ty: unknown, tpEnv: unknown, smap: unknown, dmap: unknown, allowAval: unknown): unknown {
  if ((ty === null)) {
    if (al_truthy(allowAval)) {
      return sym("aval");
    } else {
      return null;
    }
  } else if (symbolp(ty)) {
    if (((!(tpEnv === null)) && tpEnv.has(ty))) {
      return tpEnv.get(ty);
    } else {
      const sk = xalScalarKind(ty);
      if ((!(sk === null))) {
        return sk;
      } else {
        const s = xalUnbangTypeStr(ty);
        if (al_equal(s, "i64-vec")) {
          return sym("i64vec");
        } else if (al_equal(s, "f64-vec")) {
          return sym("f64vec");
        } else if (al_equal(s, "f32-vec")) {
          return sym("f32vec");
        } else if (al_equal(s, "i32-vec")) {
          return sym("i32vec");
        } else if (al_equal(s, "u8-vec")) {
          return sym("u8vec");
        } else if (al_equal(s, "list")) {
          return [sym("list"), sym("aval")];
        } else if (((!(dmap === null)) && dmap.has(ty) && (al_at(dmap.get(ty), 2n) === null))) {
          return [sym("data"), ty, null];
        } else if (((!(smap === null)) &&
          smap.has(ty) &&
          al_truthy(al_at(smap.get(ty), 3n)) &&
          (al_at(smap.get(ty), 4n) === null))) {
          return [sym("struct"), ty, null];
        } else {
          if (al_truthy(allowAval)) {
            return sym("aval");
          } else {
            return null;
          }
        }
      }
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const targs = tail(ty);
    const tlen = xalProperListLen(tail(ty));
    const hs = xalUnbangTypeStr(head(ty));
    if ((al_equal(stringDowncase(String(hd)), "list") && (tlen === 1n))) {
      const ik = xalTypeKindIn(head(targs), tpEnv, smap, dmap, true);
      return [sym("list"), ((ik === null) ? sym("aval") : ik)];
    } else if ((((al_equal(hs, "vec") || al_equal(hs, "pvec")) && (tlen === 1n)) ||
      ((al_equal(hs, "map") || al_equal(hs, "pair")) && (tlen === 2n)))) {
      if (al_truthy(allowAval)) {
        return sym("aval");
      } else {
        return null;
      }
    } else if (((!(dmap === null)) && dmap.has(hd))) {
      const tps = al_at(dmap.get(hd), 2n);
      if (((!(tps === null)) && (tlen === xalProperListLen(tps)))) {
        return xalLetOkNil((ksr(xalTypeKindList(targs, tpEnv, smap, dmap, allowAval, null)))(), [sym("data"), hd, ksr]);
      } else {
        return null;
      }
    } else if (((!(smap === null)) && smap.has(hd) && al_truthy(al_at(smap.get(hd), 3n)))) {
      const tps = al_at(smap.get(hd), 4n);
      if (((!(tps === null)) && (tlen === xalProperListLen(tps)))) {
        return xalLetOkNil((ksr(xalTypeKindList(targs, tpEnv, smap, dmap, allowAval, null)))(), [sym("struct"), hd, ksr]);
      } else {
        return null;
      }
    } else {
      if (al_truthy(allowAval)) {
        return sym("aval");
      } else {
        return null;
      }
    }
  } else {
    if (al_truthy(allowAval)) {
      return sym("aval");
    } else {
      return null;
    }
  }
}

/** Resolves a monomorphic Alien type expression into an internal kind descriptor (failing on unmodeled types). */
export function xalTypeKind(ty: unknown, smap: unknown, dmap: unknown): unknown {
  return xalTypeKindIn(ty, null, smap, dmap, null);
}

/** Resolves a struct or ADT field type into an internal kind, defaulting untyped or opaque fields to `'aval`. */
export function xalFieldTypeKindIn(ty: unknown, tpEnv: unknown, smap: unknown, dmap: unknown): unknown {
  if ((ty === null)) {
    return sym("aval");
  } else {
    const k = xalTypeKindIn(ty, tpEnv, smap, dmap, true);
    if ((k === null)) {
      return sym("aval");
    } else {
      return k;
    }
  }
}

/** Resolves a monomorphic struct/variant field type into an internal kind with `'aval` fallback. */
export function xalFieldTypeKind(ty: unknown, smap: unknown, dmap: unknown): unknown {
  return xalFieldTypeKindIn(ty, null, smap, dmap);
}

/** Renders a list of type-argument kinds as parenthesized Lean type argument strings. */
export function xalKindLeanArgs(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    return xalKindLeanArgs(tail(ks), cons(xalKindLeanTypeInner(head(ks), null), acc));
  }
}

/** Renders an internal type-kind descriptor to Lean 4 type syntax, parenthesizing compound types in arg position. */
export function xalKindLeanTypeInner(k: unknown, topP: unknown): unknown {
  if ((pairp(k) && al_truthy(xalnTagP(k, sym("utd"))))) {
    return xalKindLeanTypeInner(tail(k), topP);
  } else if (al_eq(k, sym("int"))) {
    return "Int";
  } else if (al_eq(k, sym("float"))) {
    return "Float";
  } else if ((al_eq(k, sym("bool")) || al_eq(k, sym("tbool")))) {
    return "Bool";
  } else if (al_eq(k, sym("str"))) {
    return "String";
  } else if (al_eq(k, sym("aval"))) {
    return "AVal";
  } else if ((al_eq(k, sym("i64vec")) || al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec")))) {
    if (al_truthy(topP)) {
      return "List Int";
    } else {
      return "(List Int)";
    }
  } else if ((al_eq(k, sym("f32vec")) || al_eq(k, sym("f64vec")))) {
    if (al_truthy(topP)) {
      return "List Float";
    } else {
      return "(List Float)";
    }
  } else if (al_truthy(xalListKindP(k))) {
    const inner = ("List " + xalKindLeanTypeInner(head(tail(k)), null));
    if (al_truthy(topP)) {
      return inner;
    } else {
      return ("(" + inner + ")");
    }
  } else if ((pairp(k) && (al_truthy(xalnTagP(k, sym("data"))) || al_truthy(xalnTagP(k, sym("struct")))))) {
    const base = xalLeanTypeIdent(head(tail(k)));
    const targs = xalKindTargs(k);
    if ((targs === null)) {
      return base;
    } else {
      const inner = (base + " " + xalJoin(xalKindLeanArgs(targs, null), " "));
      if (al_truthy(topP)) {
        return inner;
      } else {
        return ("(" + inner + ")");
      }
    }
  } else {
    return "AVal";
  }
}

/** Renders a top-level internal type-kind descriptor as a Lean 4 type string. */
export function xalKindLeanType(k: unknown): unknown {
  return xalKindLeanTypeInner(k, true);
}

/** Translates a list of Alien type expressions into non-top-level Lean type argument strings. */
export function xalTypeToLeanArgs(tys: unknown, tpset: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xalTypeToLeanArgs(tail(tys), tpset, smap, dmap, cons(xalTypeToLeanInner(head(tys), tpset, smap, dmap, null), acc));
  }
}

/** Translates an Alien type expression (with generic type variables in scope) into Lean 4 type syntax. */
export function xalTypeToLeanInner(ty: unknown, tpset: unknown, smap: unknown, dmap: unknown, topP: unknown): unknown {
  if ((ty === null)) {
    return "AVal";
  } else if (symbolp(ty)) {
    if (((!(tpset === null)) && (!(member(ty, tpset) === null)))) {
      return xalLeanIdent(ty);
    } else {
      const s = xalUnbangTypeStr(ty);
      if ((al_equal(s, "i64") || al_equal(s, "int") || al_equal(s, "fixnum"))) {
        return "Int";
      } else if (al_equal(s, "bool")) {
        return "Bool";
      } else if ((al_equal(s, "str") || al_equal(s, "string"))) {
        return "String";
      } else if ((al_equal(s, "f64") || al_equal(s, "float"))) {
        return "Float";
      } else if ((al_equal(s, "i64-vec") || al_equal(s, "i32-vec") || al_equal(s, "u8-vec"))) {
        if (al_truthy(topP)) {
          return "List Int";
        } else {
          return "(List Int)";
        }
      } else if ((al_equal(s, "f32-vec") || al_equal(s, "f64-vec"))) {
        if (al_truthy(topP)) {
          return "List Float";
        } else {
          return "(List Float)";
        }
      } else if (al_equal(s, "list")) {
        if (al_truthy(topP)) {
          return "List AVal";
        } else {
          return "(List AVal)";
        }
      } else if (((!(smap === null)) && smap.has(ty) && (al_at(smap.get(ty), 4n) === null))) {
        return xalLeanTypeIdent(ty);
      } else if (((!(dmap === null)) && dmap.has(ty) && (al_at(dmap.get(ty), 2n) === null))) {
        return xalLeanTypeIdent(ty);
      } else {
        return "AVal";
      }
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const targs = tail(ty);
    const tlen = xalProperListLen(tail(ty));
    const hs = xalUnbangTypeStr(head(ty));
    if ((al_equal(stringDowncase(String(hd)), "list") && (tlen === 1n))) {
      const inner = ("List " + xalTypeToLeanInner(head(targs), tpset, smap, dmap, null));
      if (al_truthy(topP)) {
        return inner;
      } else {
        return ("(" + inner + ")");
      }
    } else if ((((al_equal(hs, "vec") || al_equal(hs, "pvec")) && (tlen === 1n)) ||
      ((al_equal(hs, "map") || al_equal(hs, "pair")) && (tlen === 2n)))) {
      return "AVal";
    } else if ((((!(dmap === null)) && dmap.has(hd) && (tlen === xalProperListLen(al_at(dmap.get(hd), 2n)))) ||
      ((!(smap === null)) &&
        smap.has(hd) &&
        al_truthy(al_at(smap.get(hd), 3n)) &&
        (tlen === xalProperListLen(al_at(smap.get(hd), 4n)))))) {
      const base = xalLeanTypeIdent(hd);
      const astrs = xalTypeToLeanArgs(targs, tpset, smap, dmap, null);
      const inner = (base + " " + xalJoin(astrs, " "));
      if (al_truthy(topP)) {
        return inner;
      } else {
        return ("(" + inner + ")");
      }
    } else {
      return "AVal";
    }
  } else {
    return "AVal";
  }
}

/** Translates a monomorphic Alien type expression into a parenthesized Lean 4 argument-position type. */
export function xalTypeToLean(ty: unknown, smap: unknown, dmap: unknown): unknown {
  return xalTypeToLeanInner(ty, null, smap, dmap, null);
}

/** Translates a monomorphic Alien type expression into an unparenthesized top-level Lean 4 type. */
export function xalTypeToLeanTop(ty: unknown, smap: unknown, dmap: unknown): unknown {
  return xalTypeToLeanInner(ty, null, smap, dmap, true);
}

/** Check Lean `DecidableEq` eligibility, threading the memo through recursive declarations. */
export function xalTypeDecidableEqMemo(ty: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown, memo: unknown): unknown {
  if ((depth <= 0n)) {
    return [true, memo];
  } else if ((ty === null)) {
    return [true, memo];
  } else if (symbolp(ty)) {
    if (((!(tpset === null)) && (!(member(ty, tpset) === null)))) {
      return [true, memo];
    } else {
      const s = xalUnbangTypeStr(ty);
      if ((al_equal(s, "f64") || al_equal(s, "float") || al_equal(s, "f32-vec") || al_equal(s, "f64-vec"))) {
        return [null, memo];
      } else if (((!(smap === null)) &&
        smap.has(ty) &&
        al_truthy(al_at(smap.get(ty), 3n)) &&
        (al_at(smap.get(ty), 4n) === null))) {
        return xalDeclDecidableEqMemo(sym("struct"), smap.get(ty), smap, dmap, al_wrap((depth - 1n)), memo);
      } else if (((!(dmap === null)) && dmap.has(ty) && (al_at(dmap.get(ty), 2n) === null))) {
        return xalDeclDecidableEqMemo(sym("data"), dmap.get(ty), smap, dmap, al_wrap((depth - 1n)), memo);
      } else {
        return [true, memo];
      }
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const targs = tail(ty);
    const tlen = xalProperListLen(tail(ty));
    const hs = xalUnbangTypeStr(head(ty));
    if ((al_equal(stringDowncase(String(hd)), "list") && (tlen === 1n))) {
      return xalTypeDecidableEqMemo(head(targs), tpset, smap, dmap, al_wrap((depth - 1n)), memo);
    } else if ((((al_equal(hs, "vec") || al_equal(hs, "pvec")) && (tlen === 1n)) ||
      ((al_equal(hs, "map") || al_equal(hs, "pair")) && (tlen === 2n)))) {
      return [true, memo];
    } else if (((!(smap === null)) &&
      smap.has(hd) &&
      al_truthy(al_at(smap.get(hd), 3n)) &&
      (tlen === xalProperListLen(al_at(smap.get(hd), 4n))))) {
      const [ok, next] = xalDeclDecidableEqMemo(sym("struct"), smap.get(hd), smap, dmap, al_wrap((depth - 1n)), memo);
      if (al_truthy(ok)) {
        return xalAllDecidableEqMemo(targs, tpset, smap, dmap, al_wrap((depth - 1n)), next);
      } else {
        return [null, next];
      }
    } else if (((!(dmap === null)) && dmap.has(hd) && (tlen === xalProperListLen(al_at(dmap.get(hd), 2n))))) {
      const [ok, next] = xalDeclDecidableEqMemo(sym("data"), dmap.get(hd), smap, dmap, al_wrap((depth - 1n)), memo);
      if (al_truthy(ok)) {
        return xalAllDecidableEqMemo(targs, tpset, smap, dmap, al_wrap((depth - 1n)), next);
      } else {
        return [null, next];
      }
    } else {
      return [true, memo];
    }
  } else {
    return [true, memo];
  }
}

/**
 * Cache completed declaration checks only. Remaining depth preserves the original cycle cutoff.
 * Fields use the declaration's own type parameters; caller type arguments are checked separately.
 */
export function xalDeclDecidableEqMemo(tag: unknown, rec: unknown, smap: unknown, dmap: unknown, depth: unknown, memo: unknown): unknown {
  const key = [tag, al_at(rec, 0n), depth];
  const hit = memo.get(key);
  if ((hit === null)) {
    const [ok, next] = (
  al_eq(tag, sym("struct"))
    ? xalAllDecidableEqMemo(al_at(rec, 2n), al_at(rec, 4n), smap, dmap, depth, memo)
    : xalDataDecidableEqMemo(al_at(rec, 1n), al_at(rec, 2n), smap, dmap, depth, memo)
);
    return [ok, mapPut(next, key, (al_truthy(ok) ? sym("yes") : sym("no")))];
  } else {
    return [al_eq(hit, sym("yes")), memo];
  }
}

/** Check every field in order, keeping memo entries from earlier siblings. */
export function xalAllDecidableEqMemo(ftypes: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown, memo: unknown): unknown {
  if ((ftypes === null)) {
    return [true, memo];
  } else {
    const [ok, next] = xalTypeDecidableEqMemo(head(ftypes), tpset, smap, dmap, depth, memo);
    if (al_truthy(ok)) {
      return xalAllDecidableEqMemo(tail(ftypes), tpset, smap, dmap, depth, next);
    } else {
      return [null, next];
    }
  }
}

/** Check equality eligibility for the fields of a struct using a fresh memo. */
export function xalAllDecidableEqPWith(ftypes: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  const [ok, _memo] = xalAllDecidableEqMemo(ftypes, tpset, smap, dmap, depth, new Map());
  return ok;
}

/** Checks whether all instantiated type-argument kinds support faithful structural `DecidableEq` (excluding bool/float). */
export function xalKindListDecidableEqP(ks: unknown, smap: unknown, dmap: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((al_eq(head(ks), sym("bool")) || al_eq(head(ks), sym("tbool")))) {
    return null;
  } else if (al_truthy(xalKindDecidableEqP(head(ks), smap, dmap))) {
    return xalKindListDecidableEqP(tail(ks), smap, dmap);
  } else {
    return null;
  }
}

/**
 * Does a (struct/data) type expression mention `bool` anywhere (transitively)?  Stored bools may hold
 * any truthy value at runtime, so structural equality over them is not modelled by Lean Bool equality.
 */
export function xalTyexprHasBoolP(ty: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((depth <= 0n)) {
    return true;
  } else if ((ty === null)) {
    return null;
  } else if (symbolp(ty)) {
    const s = xalUnbangTypeStr(ty);
    if (al_equal(s, "bool")) {
      return true;
    } else if (((!(smap === null)) && smap.has(ty) && al_truthy(al_at(smap.get(ty), 3n)))) {
      return xalTyexprListHasBoolP(al_at(smap.get(ty), 2n), smap, dmap, al_wrap((depth - 1n)));
    } else if (((!(dmap === null)) && dmap.has(ty))) {
      return xalVariantsHaveBoolP(al_at(dmap.get(ty), 1n), smap, dmap, al_wrap((depth - 1n)));
    } else {
      return null;
    }
  } else if (pairp(ty)) {
    return al_or(
      xalTyexprHasBoolP(head(ty), smap, dmap, depth),
      () => xalTyexprHasBoolP(tail(ty), smap, dmap, depth)
    );
  } else {
    return null;
  }
}

/** Checks whether any type expression in a list transitively contains a `bool` field. */
export function xalTyexprListHasBoolP(tys: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((tys === null)) {
    return null;
  } else if (al_truthy(xalTyexprHasBoolP(head(tys), smap, dmap, depth))) {
    return true;
  } else {
    return xalTyexprListHasBoolP(tail(tys), smap, dmap, depth);
  }
}

/** Checks whether any variant of a `data` declaration transitively stores a `bool` field. */
export function xalVariantsHaveBoolP(vs: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((vs === null)) {
    return null;
  } else if (al_truthy(xalTyexprListHasBoolP(al_at(head(vs), 2n), smap, dmap, depth))) {
    return true;
  } else {
    return xalVariantsHaveBoolP(tail(vs), smap, dmap, depth);
  }
}

/** Determines whether an internal type kind has sound Lean structural equality matching runtime `equal`. */
export function xalKindDecidableEqP(k: unknown, smap: unknown, dmap: unknown): unknown {
  if ((al_eq(k, sym("float")) ||
    al_eq(k, sym("f32vec")) ||
    al_eq(k, sym("f64vec")) ||
    al_eq(k, sym("tbool")))) {
    return null;
  } else if (al_truthy(xalListKindP(k))) {
    return (
      (!(al_eq(head(tail(k)), sym("bool"))))
        ? (
          (!(al_eq(head(tail(k)), sym("tbool"))))
            ? xalKindDecidableEqP(head(tail(k)), smap, dmap)
            : null
        )
        : null
    );
  } else if ((pairp(k) && al_truthy(xalnTagP(k, sym("struct"))))) {
    const sn = head(tail(k));
    const targs = xalKindTargs(k);
    if (((!(smap === null)) && smap.has(sn))) {
      return (
        (!(al_truthy(xalTyexprListHasBoolP(al_at(smap.get(sn), 2n), smap, dmap, 16n))))
          ? (
            al_truthy(xalAllDecidableEqPWith(al_at(smap.get(sn), 2n), al_at(smap.get(sn), 4n), smap, dmap, 16n))
              ? xalKindListDecidableEqP(targs, smap, dmap)
              : null
          )
          : null
      );
    } else {
      return null;
    }
  } else if ((pairp(k) && al_truthy(xalnTagP(k, sym("data"))))) {
    const tn = head(tail(k));
    const targs = xalKindTargs(k);
    if (((!(dmap === null)) && dmap.has(tn))) {
      return (
        (!(al_truthy(xalVariantsHaveBoolP(al_at(dmap.get(tn), 1n), smap, dmap, 16n))))
          ? (
            al_truthy(xalDataDecidableEqPWith(al_at(dmap.get(tn), 1n), al_at(dmap.get(tn), 2n), smap, dmap, 16n))
              ? xalKindListDecidableEqP(targs, smap, dmap)
              : null
          )
          : null
      );
    } else {
      return null;
    }
  } else {
    return true;
  }
}

/** Formats parameter types into arrow-separated segments for Lean `/-- Alien type: ... -/` doc comments. */
export function xalFmtDocParamsLoop(params: XalSymList, ptypes: readonly unknown[], tpset: unknown, smap: unknown, dmap: unknown, acc: XalStrList): XalStrList {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const pn = xalLeanIdent(head(params));
    const pt = al_list_head_or(ptypes, null);
    const ptStr = xalTypeToLeanInner(pt, tpset, smap, dmap, true);
    const seg = ("(" + pn + " : " + ptStr + ") -> ");
    return xalFmtDocParamsLoop(tail(params), (pairp(ptypes) ? tail(ptypes) : null), tpset, smap, dmap, cons(seg, acc));
  }
}

/** Emits a Lean doc comment recording the original Alien type signature above typed `AVal` definitions. */
export function xalEmitDefunDoc(d: unknown, smap: unknown, dmap: unknown): unknown {
  if ((al_at(d, 5n) === null)) {
    return "";
  } else {
    const params = al_at(d, 1n);
    const ptypes = al_at(d, 3n);
    const retTy = al_at(d, 4n);
    const tpset = al_at(d, 12n);
    const psegs = xalFmtDocParamsLoop(params, ptypes, tpset, smap, dmap, null);
    const rstr = xalTypeToLeanInner(retTy, tpset, smap, dmap, true);
    return ("/-- Alien type: " + bytesConcat(psegs) + rstr + " -/\n");
  }
}

/**
 * Typed / Untyped Defstruct & Inductive Data ADT Emission
 * Formats generic type parameters as Lean `(T : Type)` declaration binders.
 */
export function xalFmtTparamBindersLoop(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalFmtTparamBindersLoop(tail(tps), cons((" (" + xalLeanIdent(head(tps)) + " : Type)"), acc));
  }
}

/** Formats generic type parameters as space-prefixed type arguments for inductive return signatures. */
export function xalFmtTparamAppLoop(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalFmtTparamAppLoop(tail(tps), cons((" " + xalLeanIdent(head(tps))), acc));
  }
}

/** Emits Lean `structure` field declarations (`field : LeanType`) for a typed `defstruct`. */
export function xalStructFieldLines(fields: XalSymList, ftypes: readonly unknown[], tpset: unknown, smap: unknown, dmap: unknown, acc: XalStrList): string {
  if ((fields === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const fn = xalLeanIdent(head(fields));
    const ft = al_list_head_or(ftypes, null);
    const lt = xalTypeToLeanInner(ft, tpset, smap, dmap, true);
    const ln = ("  " + fn + " : " + lt + "\n");
    return xalStructFieldLines(tail(fields), (pairp(ftypes) ? tail(ftypes) : null), tpset, smap, dmap, cons(ln, acc));
  }
}

/** Encodes struct field names as Lean parameter variables for the `AVal` vector constructor. */
export function xalStructMkElems(fields: XalSymList, acc: XalStrList): XalStrList {
  return xalRevAppend(acc, xalListMap(((f) => {
    return xalLeanVar(f);
  }), fields));
}

/** Emits `AVal` struct getter (`aVecRef`) and i64-range-guarded functional updater (`aVecSet`) definitions. */
export function xalStructAccFns(sn: unknown, tag: unknown, fields: unknown, ftypes: unknown, gfn: unknown, idx: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const aname = xalLeanIdent(xalStructOpSymGet(sn, head(fields)));
    const uname = xalLeanIdent(xalStructOpSymSet(sn, head(fields)));
    const istr = String(idx);
    const i64f = (pairp(ftypes) ? xalI64TypeP(head(ftypes)) : null);
    const adef = ("@[simp] def " + aname + " (v : AVal) : AVal := aVecRef v (AVal.int " + istr + ")\n");
    const setv = ("aVecSet v (AVal.int " + istr + ") nv");
    const udef = ("@[simp] def " + uname + " (v : AVal) (nv : AVal) : AVal := " + (al_truthy(i64f) ? ("aGuard (" + gfn + " nv) (" + setv + ")") : setv) + "\n");
    return xalStructAccFns(sn, tag, tail(fields), (pairp(ftypes) ? tail(ftypes) : null), gfn, al_wrap((idx + 1n)), cons(udef, cons(adef, acc)));
  }
}

/** Builds a list of `_` wildcard patterns matching the field arity of a struct type predicate. */
export function xalStructWilds(n: bigint, acc: XalStrList): XalStrList {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalStructWilds(al_wrap((n - 1n)), cons("_", acc));
  }
}

/** Emits a Lean `structure` (when typed) plus `AVal` constructor, predicate, getters, and `-with-` updaters. */
export function xalEmitStruct(srec: unknown, smap: unknown, dmap: unknown): unknown {
  const sn = al_at(srec, 0n);
  const pname = xalLeanTypeIdent(sn);
  const fields = al_at(srec, 1n);
  const ftypes = al_at(srec, 2n);
  const hasT = al_at(srec, 3n);
  const tparams = al_at(srec, 4n);
  const tpBind = xalFmtTparamBindersLoop(tparams, null);
  const tag = ("__struct_" + String(sn));
  const nf = xalProperListLen(fields);
  const sdef = (
    al_truthy(hasT)
      ? (() => {
        const der = (
          al_truthy(xalAllDecidableEqPWith(ftypes, tparams, smap, dmap, 16n))
            ? "deriving Repr, DecidableEq\n\n"
            : "deriving Repr\n\n"
        );
        return ("structure " + pname + tpBind + " where\n" + xalStructFieldLines(fields, ftypes, tparams, smap, dmap, null) + "  " + der);
      })()
      : ""
  );
  const mkLname = xalLeanIdent(xalStructOpSymMake(sn));
  const pLname = xalLeanIdent(xalStructOpSymPred(sn));
  const mkPstr = xalFmtParamsLoop(fields, "AVal", null);
  const mkElems = cons(("AVal.sym " + xalLeanStr(tag)), xalStructMkElems(fields, null));
  const gfn = ((al_truthy(hasT) && pairp(ftypes) && al_truthy(xalAllI64TypesP(ftypes))) ? "aIn64" : "aIn61");
  const fconds = xalFieldConds(ftypes, tail(mkElems), gfn, null);
  const mkVal = ("AVal.vec [" + xalJoin(mkElems, ", ") + "]");
  const mkBody = ((fconds === null) ? mkVal : ("aGuard (" + xalJoin(fconds, " && ") + ") (" + mkVal + ")"));
  const mkDef = (
    (al_len(mkPstr) === 0n)
      ? ("@[simp] def " + mkLname + " : AVal := " + mkBody + "\n")
      : ("@[simp] def " + mkLname + " " + mkPstr + " : AVal := " + mkBody + "\n")
  );
  const patElems = cons(("AVal.sym " + xalLeanStr(tag)), xalStructWilds(nf, null));
  const pDef = ("@[simp] def " + pLname + " : AVal -> AVal\n" + "  | AVal.vec [" + xalJoin(patElems, ", ") + "] => aTrue\n" + "  | _ => AVal.nil\n");
  const fdefs = xalStructAccFns(sn, tag, fields, ftypes, gfn, 1n, null);
  return (sdef + mkDef + pDef + fdefs + "\n");
}

/**
 * Formats an ADT variant's fields as Lean `(field : Type)` ctor params, renaming a binder that spells a type
 * parameter (it would capture it in the result type, e.g. `(Err (err err))`; fields are positional).
 */
export function xalDataCtorParams(fields: XalSymList, ftypes: readonly unknown[], tpset: unknown, smap: unknown, dmap: unknown, acc: XalStrList): XalStrList {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const fn0 = xalLeanIdent(head(fields));
    const fn = (al_truthy(xalTparamIdentClashP(fn0, tpset)) ? ("__xal_f_" + fn0) : fn0);
    const ft = al_list_head_or(ftypes, null);
    const lt = xalTypeToLeanInner(ft, tpset, smap, dmap, true);
    const seg = ("(" + fn + " : " + lt + ")");
    return xalDataCtorParams(tail(fields), (pairp(ftypes) ? tail(ftypes) : null), tpset, smap, dmap, cons(seg, acc));
  }
}

/** Does a Lean identifier coincide with the Lean name of one of a declaration's type parameters? */
export function xalTparamIdentClashP(ident: unknown, tps: unknown): unknown {
  if ((!pairp(tps))) {
    return null;
  } else if (al_equal(ident, xalLeanIdent(head(tps)))) {
    return true;
  } else {
    return xalTparamIdentClashP(ident, tail(tps));
  }
}

/** Emits all `| Ctor ... : TypeName` constructor lines of a Lean `inductive` ADT declaration. */
export function xalDataVariantLines(tretStr: unknown, vs: unknown, tpset: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  if ((vs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(vs);
    const vn = xalLeanVariantIdent(al_at(v, 0n));
    const fields = al_at(v, 1n);
    const ftypes = al_at(v, 2n);
    const pstrs = xalDataCtorParams(fields, ftypes, tpset, smap, dmap, null);
    const line = (
      (pstrs === null)
        ? ("  | " + vn + " : " + tretStr + "\n")
        : ("  | " + vn + " " + xalJoin(pstrs, " ") + " : " + tretStr + "\n")
    );
    return xalDataVariantLines(tretStr, tail(vs), tpset, smap, dmap, cons(line, acc));
  }
}

/** Check all variants, sharing completed type checks across their fields. */
export function xalDataDecidableEqMemo(vs: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown, memo: unknown): unknown {
  if ((vs === null)) {
    return [true, memo];
  } else {
    const [ok, next] = xalAllDecidableEqMemo(al_at(head(vs), 2n), tpset, smap, dmap, depth, memo);
    if (al_truthy(ok)) {
      return xalDataDecidableEqMemo(tail(vs), tpset, smap, dmap, depth, next);
    } else {
      return [null, next];
    }
  }
}

/** Check equality eligibility for an inductive type using a fresh memo. */
export function xalDataDecidableEqPWith(vs: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  const [ok, _memo] = xalDataDecidableEqMemo(vs, tpset, smap, dmap, depth, new Map());
  return ok;
}

/** Emits a Lean `inductive` declaration (with `Repr` and optional `DecidableEq`) for an Alien `data` type. */
export function xalEmitData(darec: unknown, smap: unknown, dmap: unknown): unknown {
  const tn = al_at(darec, 0n);
  const tnameStr = xalLeanTypeIdent(tn);
  const vs = al_at(darec, 1n);
  const tparams = al_at(darec, 2n);
  const tpBind = xalFmtTparamBindersLoop(tparams, null);
  const tretStr = (tnameStr + xalFmtTparamAppLoop(tparams, null));
  const der = (
    al_truthy(xalDataDecidableEqPWith(vs, tparams, smap, dmap, 16n))
      ? "  deriving Repr, DecidableEq\n\n"
      : "  deriving Repr\n\n"
  );
  return ("inductive " + tnameStr + tpBind + " where\n" + xalDataVariantLines(tretStr, vs, tparams, smap, dmap, null) + der);
}

/** Emits all topologically sorted struct and data declarations in dependency order. */
export function xalEmitTypeDeclsLoop(tdecls: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  if ((tdecls === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const td = head(tdecls);
    const s = (
      al_truthy(xalnTagP(td, sym("data")))
        ? xalEmitData(tail(td), smap, dmap)
        : xalEmitStruct(tail(td), smap, dmap)
    );
    return xalEmitTypeDeclsLoop(tail(tdecls), smap, dmap, cons(s, acc));
  }
}

/**
 * Non-zero divisor tracking inside vt (integer keys 0=nz-int, 1=nz-fx, disjoint from symbol keys)
 * Retrieves the map of symbols proven nonzero (either unbounded int or mod-2^61 fixnum) from the value-typing env.
 */
export function xalVtGetNzMap(vt: ReadonlyMap<unknown, unknown>, isFx: boolean): ReadonlyMap<unknown, unknown> {
  return al_map_get_or(vt, (al_truthy(isFx) ? 1n : 0n), new Map());
}

/** Tests whether a variable symbol is statically known to be nonzero in the current branch. */
export function xalVtIsNzP(vt: ReadonlyMap<unknown, unknown>, sym_2: unknown, isFx: boolean): boolean {
  return (symbolp(sym_2) && al_bool((xalVtGetNzMap(vt, isFx)).has(sym_2)));
}

/** Records that a variable symbol is proven nonzero under the current branch condition. */
export function xalVtMarkNz(vt: ReadonlyMap<unknown, unknown>, sym_2: unknown, isFx: boolean): ReadonlyMap<unknown, unknown> {
  const k = (al_truthy(isFx) ? 1n : 0n);
  return mapPut(vt, k, mapPut(xalVtGetNzMap(vt, isFx), sym_2, true));
}

/** Retrieves the map of variables proven to lie inside the 61-bit signed fixnum range from `vt`. */
export function xalVtGetFixMap(vt: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  return al_map_get_or(vt, 2n, new Map());
}

/** Tests whether a variable is statically known to be a valid 61-bit fixnum. */
export function xalVtIsFixP(vt: ReadonlyMap<unknown, unknown>, sym_2: unknown): boolean {
  return (symbolp(sym_2) && al_bool(xalVtGetFixMap(vt).has(sym_2)));
}

/** Records that a variable is proven to be within the 61-bit signed fixnum range. */
export function xalVtMarkFix(vt: ReadonlyMap<unknown, unknown>, sym_2: unknown): ReadonlyMap<unknown, unknown> {
  return mapPut(vt, 2n, mapPut(xalVtGetFixMap(vt), sym_2, true));
}

/**
 * Vector bounds & integer interval tracking inside vt (integer keys:
 * 3=nonneg, 4=cap-ok(i64vec), 5=lt-vlen/lt-sym alist, 6=vlen-min map,
 * 7=vlen-alias alist, 9=int-bounds map, 10=le-vlen/le-sym alist,
 * 11=vlen-exact map, 12=eq-vlen-pairs alist, 13=vlen-sym map)
 * Maximum safe element count (2^25) accepted for `i64-vec-make` without risking runtime allocation traps.
 */
export function xalI64vecMaxLen(): unknown {
  return 33554432n;
}

/** Maximum safe element count accepted for `i32-vec-make` in typed vector bounds tracking. */
export function xalI32vecMaxLen(): unknown {
  return 134217724n;
}

/** Maximum safe element count accepted for `f32-vec-make` in typed vector bounds tracking. */
export function xalF32vecMaxLen(): unknown {
  return 134217724n;
}

/** Maximum safe element count (2^28) accepted for `u8-vec-make` in typed vector bounds tracking. */
export function xalU8vecMaxLen(): unknown {
  return 268435456n;
}

/** Lowest packed i64 lane, used to bound writes and reads in the extractor. */
export function xalI64MinVal(): unknown {
  return -9223372036854775808n;
}

/** Highest packed i64 lane, used to bound writes and reads in the extractor. */
export function xalI64MaxVal(): unknown {
  return 9223372036854775807n;
}

/** Minimum signed 32-bit integer value (-2^31) used by i32 interval and wrapping checks. */
export function xalI32MinVal(): unknown {
  return (0n - 2147483648n);
}

/** Maximum signed 32-bit integer value (2^31 - 1) used by i32 interval and wrapping checks. */
export function xalI32MaxVal(): unknown {
  return 2147483647n;
}

/** Fetches a keyed sub-map from the `vt` refinement environment, defaulting to an empty map. */
export function xalVtGetMapK(vt: ReadonlyMap<unknown, unknown>, k: bigint): ReadonlyMap<unknown, unknown> {
  return al_map_get_or(vt, k, new Map());
}

/** Fetches a keyed association list (e.g. `<`/`<=` length relations) from the `vt` refinement environment. */
export function xalVtGetListK(vt: unknown, k: unknown): unknown {
  return vt.get(k);
}

/** Tests whether a variable is statically known to be non-negative in `vt`. */
export function xalVtIsNonnegP(vt: unknown, sym_2: unknown): unknown {
  return (symbolp(sym_2) && al_bool((xalVtGetMapK(vt, 3n)).has(sym_2)));
}

/** Records a non-negativity fact for a variable in `vt`. */
export function xalVtMarkNonneg(vt: unknown, sym_2: unknown): unknown {
  return mapPut(vt, 3n, mapPut(xalVtGetMapK(vt, 3n), sym_2, true));
}

/** Tests whether a variable is known to be within the safe `i64-vec` capacity cap. */
export function xalVtIsCapOkP(vt: unknown, sym_2: unknown): unknown {
  return (symbolp(sym_2) && al_bool((xalVtGetMapK(vt, 4n)).has(sym_2)));
}

/** Marks a variable as bounded below the `i64-vec` allocation limit. */
export function xalVtMarkCapOk(vt: unknown, sym_2: unknown): unknown {
  return mapPut(vt, 4n, mapPut(xalVtGetMapK(vt, 4n), sym_2, true));
}

/** Checks whether an `(a . b)` symbol pair appears in a relational fact list. */
export function xalAlistHasPairP(xs: unknown, a: unknown, b: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const p = head(xs);
    if ((al_truthy(xalnTagP(p, a)) && al_eq(tail(p), b))) {
      return true;
    } else {
      return xalAlistHasPairP(tail(xs), a, b);
    }
  }
}

/** Drops every relational pair mentioning a shadowed symbol from a `vt` association list. */
export function xalAlistDropSym(xs: unknown, sym_2: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const p = head(xs);
    if ((al_truthy(xalnTagP(p, sym_2)) || al_eq(tail(p), sym_2))) {
      return xalAlistDropSym(tail(xs), sym_2, acc);
    } else {
      return xalAlistDropSym(tail(xs), sym_2, cons(p, acc));
    }
  }
}

/** Looks up the target symbol associated with a key in a `vt` association list (e.g. vector length aliases). */
export function xalAlistGetSym(xs: unknown, sym_2: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xalnTagP(head(xs), sym_2))) {
    return tail(head(xs));
  } else {
    return xalAlistGetSym(tail(xs), sym_2);
  }
}

/** Records the strict inequality `isym < len(vsym)` (or `isym < sym`) in `vt` for vector bounds proofs. */
export function xalVtMarkLtVlen(vt: unknown, isym: unknown, vsym: unknown): unknown {
  const xs = xalVtGetListK(vt, 5n);
  if (al_truthy(xalAlistHasPairP(xs, isym, vsym))) {
    return vt;
  } else {
    return mapPut(vt, 5n, cons(cons(isym, vsym), xs));
  }
}

/** Queries whether `isym` is statically known to be strictly less than `vsym`'s length. */
export function xalVtIsLtVlenP(vt: unknown, isym: unknown, vsym: unknown): unknown {
  return (
    symbolp(isym)
      ? (symbolp(vsym) ? xalAlistHasPairP(xalVtGetListK(vt, 5n), isym, vsym) : null)
      : null
  );
}

/** Records the non-strict inequality `isym <= len(vsym)` (or `isym <= sym`) in `vt`. */
export function xalVtMarkLeVlen(vt: unknown, isym: unknown, vsym: unknown): unknown {
  const xs = xalVtGetListK(vt, 10n);
  if (al_truthy(xalAlistHasPairP(xs, isym, vsym))) {
    return vt;
  } else {
    return mapPut(vt, 10n, cons(cons(isym, vsym), xs));
  }
}

/** Queries whether `isym` is known to be `<=` (or `<`) `vsym`'s length. */
export function xalVtIsLeVlenP(vt: unknown, isym: unknown, vsym: unknown): unknown {
  return (
    symbolp(isym)
      ? (
        symbolp(vsym)
          ? al_or(
            xalAlistHasPairP(xalVtGetListK(vt, 10n), isym, vsym),
            () => xalAlistHasPairP(xalVtGetListK(vt, 5n), isym, vsym)
          )
          : null
      )
      : null
  );
}

/** Returns the statically known minimum length of a vector symbol, defaulting to 0. */
export function xalVtGetVlenMin(vt: unknown, vsym: unknown): unknown {
  if ((!symbolp(vsym))) {
    return 0n;
  } else {
    const v = (xalVtGetMapK(vt, 6n)).get(vsym);
    if ((v === null)) {
      return 0n;
    } else {
      return v;
    }
  }
}

/** Tightens the known minimum length of a vector symbol monotonically in `vt`. */
export function xalVtMarkVlenMin(vt: unknown, vsym: unknown, k: unknown): unknown {
  const m = xalVtGetMapK(vt, 6n);
  const cur = m.get(vsym);
  const best = (((!(cur === null)) && (cur >= k)) ? cur : k);
  return mapPut(vt, 6n, mapPut(m, vsym, best));
}

/** Returns the statically known exact length of a vector symbol, or nil if unknown. */
export function xalVtGetVlenExact(vt: unknown, vsym: unknown): unknown {
  if ((!symbolp(vsym))) {
    return null;
  } else {
    return (xalVtGetMapK(vt, 11n)).get(vsym);
  }
}

/** Records an exact known length for a vector symbol and updates its minimum-length bound. */
export function xalVtMarkVlenExact(vt: unknown, vsym: unknown, k: unknown): unknown {
  const vt1 = xalVtMarkVlenMin(vt, vsym, k);
  return mapPut(vt1, 11n, mapPut(xalVtGetMapK(vt1, 11n), vsym, k));
}

/** Records that a bound vector symbol shares the same length as an existing base vector symbol. */
export function xalVtMarkVlenAlias(vt: unknown, asym: unknown, tsym: unknown): unknown {
  const xs = xalVtGetListK(vt, 7n);
  return mapPut(vt, 7n, cons(cons(asym, tsym), xs));
}

/** Records that two vector symbols have equal length and propagates any known exact length between them. */
export function xalVtMarkEqVlen(vt: unknown, a: unknown, b: unknown): unknown {
  if (((!symbolp(a)) || (!symbolp(b)) || al_eq(a, b))) {
    return vt;
  } else {
    const xs = xalVtGetListK(vt, 12n);
    const vt1 = (
      (al_truthy(xalAlistHasPairP(xs, a, b)) || al_truthy(xalAlistHasPairP(xs, b, a)))
        ? vt
        : mapPut(vt, 12n, cons(cons(a, b), xs))
    );
    const ea = xalVtGetVlenExact(vt1, a);
    const eb = xalVtGetVlenExact(vt1, b);
    if ((!(ea === null))) {
      return xalVtMarkVlenExact(vt1, b, ea);
    } else if ((!(eb === null))) {
      return xalVtMarkVlenExact(vt1, a, eb);
    } else {
      return vt1;
    }
  }
}

/** Returns the integer variable symbol known to equal a vector's length, if any. */
export function xalVtGetVlenSym(vt: unknown, vsym: unknown): unknown {
  if ((!symbolp(vsym))) {
    return null;
  } else {
    return (xalVtGetMapK(vt, 13n)).get(vsym);
  }
}

/** Links a vector with every other vector bound to the same symbolic length variable via `eq-vlen`. */
export function xalVtLinkVlenSymLoop(keys: unknown, m: unknown, vsym: unknown, lsym: unknown, vt: unknown): unknown {
  if ((keys === null)) {
    return vt;
  } else {
    const k = head(keys);
    const vt1 = (((!(al_eq(k, vsym))) && al_eq(m.get(k), lsym)) ? xalVtMarkEqVlen(vt, vsym, k) : vt);
    return xalVtLinkVlenSymLoop(tail(keys), m, vsym, lsym, vt1);
  }
}

/** Associates a vector with its symbolic length variable and equates it with peer vectors sharing that variable. */
export function xalVtMarkVlenSym(vt: unknown, vsym: unknown, lsym: unknown): unknown {
  if (((!symbolp(vsym)) || (!symbolp(lsym)))) {
    return vt;
  } else {
    const m = xalVtGetMapK(vt, 13n);
    const m1 = mapPut(m, vsym, lsym);
    const vt1 = mapPut(vt, 13n, m1);
    return xalVtLinkVlenSymLoop(mapKeys(m1), m1, vsym, lsym, vt1);
  }
}

/** Returns the `(lo . hi)` integer interval for a symbol, incorporating nonneg and capacity flags. */
export function xalVtGetIbound(vt: unknown, sym_2: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return cons(null, null);
  } else {
    const b = (xalVtGetMapK(vt, 9n)).get(sym_2);
    const lo0 = ((b === null) ? null : head(b));
    const hi0 = ((b === null) ? null : tail(b));
    const lo1 = (((lo0 === null) && al_truthy(xalVtIsNonnegP(vt, sym_2))) ? 0n : lo0);
    const hi1 = (((hi0 === null) && al_truthy(xalVtIsCapOkP(vt, sym_2))) ? xalI64vecMaxLen() : hi0);
    return cons(lo1, hi1);
  }
}

/** Intersects a symbol's integer interval with `[nlo, nhi]` and updates derived nonneg and capacity flags. */
export function xalVtRefineIbound(vt: unknown, sym_2: unknown, nlo: unknown, nhi: unknown): unknown {
  if ((!symbolp(sym_2))) {
    return vt;
  } else {
    const cur = xalVtGetIbound(vt, sym_2);
    const clo = head(cur);
    const chi = tail(cur);
    const lo = ((nlo === null) ? clo : ((clo === null) ? nlo : ((clo >= nlo) ? clo : nlo)));
    const hi = ((nhi === null) ? chi : ((chi === null) ? nhi : ((chi <= nhi) ? chi : nhi)));
    const vt1 = mapPut(vt, 9n, mapPut(xalVtGetMapK(vt, 9n), sym_2, cons(lo, hi)));
    const vt2 = (((!(lo === null)) && (lo >= 0n)) ? xalVtMarkNonneg(vt1, sym_2) : vt1);
    if (((!(hi === null)) && (hi <= xalI64vecMaxLen()))) {
      return xalVtMarkCapOk(vt2, sym_2);
    } else {
      return vt2;
    }
  }
}

/** Removes any `vlen-sym` entry whose vector key or length-variable value is shadowed by a new binding. */
export function xalMapDropVlenSymVal(keys: unknown, m: unknown, sym_2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const v = m.get(k);
    if ((al_eq(k, sym_2) || al_eq(v, sym_2))) {
      return xalMapDropVlenSymVal(tail(keys), m, sym_2, acc);
    } else {
      return xalMapDropVlenSymVal(tail(keys), m, sym_2, mapPut(acc, k, v));
    }
  }
}

/** Invalidates all refinement facts (nonzero, fixnum, bounds, length aliases) mentioning a newly shadowed variable. */
export function xalVtClearNz(vt: unknown, sym_2: unknown): unknown {
  const m0 = xalVtGetNzMap(vt, null);
  const m1 = xalVtGetNzMap(vt, true);
  const m2 = xalVtGetFixMap(vt);
  const m3 = xalVtGetMapK(vt, 3n);
  const m4 = xalVtGetMapK(vt, 4n);
  const l5 = xalVtGetListK(vt, 5n);
  const m6 = xalVtGetMapK(vt, 6n);
  const l7 = xalVtGetListK(vt, 7n);
  const m9 = xalVtGetMapK(vt, 9n);
  const l10 = xalVtGetListK(vt, 10n);
  const m11 = xalVtGetMapK(vt, 11n);
  const l12 = xalVtGetListK(vt, 12n);
  const m13 = xalVtGetMapK(vt, 13n);
  const vt1 = (m0.has(sym_2) ? mapPut(vt, 0n, mapDel(m0, sym_2)) : vt);
  const vt2 = (m1.has(sym_2) ? mapPut(vt1, 1n, mapDel(m1, sym_2)) : vt1);
  const vt3 = (m2.has(sym_2) ? mapPut(vt2, 2n, mapDel(m2, sym_2)) : vt2);
  const vt4 = (m3.has(sym_2) ? mapPut(vt3, 3n, mapDel(m3, sym_2)) : vt3);
  const vt5 = (m4.has(sym_2) ? mapPut(vt4, 4n, mapDel(m4, sym_2)) : vt4);
  const vt6 = ((l5 === null) ? vt5 : mapPut(vt5, 5n, xalAlistDropSym(l5, sym_2, null)));
  const vt7 = (m6.has(sym_2) ? mapPut(vt6, 6n, mapDel(m6, sym_2)) : vt6);
  const vt8 = ((l7 === null) ? vt7 : mapPut(vt7, 7n, xalAlistDropSym(l7, sym_2, null)));
  const vt9 = (m9.has(sym_2) ? mapPut(vt8, 9n, mapDel(m9, sym_2)) : vt8);
  const vt10 = ((l10 === null) ? vt9 : mapPut(vt9, 10n, xalAlistDropSym(l10, sym_2, null)));
  const vt11 = (m11.has(sym_2) ? mapPut(vt10, 11n, mapDel(m11, sym_2)) : vt10);
  const vt12 = ((l12 === null) ? vt11 : mapPut(vt11, 12n, xalAlistDropSym(l12, sym_2, null)));
  const vt13 = (
    (mapKeys(m13) === null)
      ? vt12
      : mapPut(vt12, 13n, xalMapDropVlenSymVal(mapKeys(m13), m13, sym_2, new Map()))
  );
  if (vt13.has(sym_2)) {
    return mapDel(vt13, sym_2);
  } else {
    return vt13;
  }
}

/** Clears refinement facts for a list of newly bound symbols to keep lexical shadowing sound. */
export function xalVtClearSyms(vt: unknown, syms: unknown): unknown {
  if ((syms === null)) {
    return vt;
  } else {
    return xalVtClearSyms(xalVtClearNz(vt, head(syms)), tail(syms));
  }
}

/** Binds a variable to a type kind in `vt` after clearing stale refinement facts for that symbol. */
export function xalVtPutVar(vt: unknown, sym_2: unknown, kind: unknown): unknown {
  return mapPut(xalVtClearNz(vt, sym_2), sym_2, kind);
}

/** Returns the maximum runtime element capacity associated with a typed vector length primitive. */
export function xalVecLenOpMax(hd: unknown): unknown {
  if (al_eq(hd, sym("i64-vec-len"))) {
    return xalI64vecMaxLen();
  } else if ((al_eq(hd, sym("i32-vec-len")) || al_eq(hd, sym("f32-vec-len")))) {
    return xalI32vecMaxLen();
  } else if (al_eq(hd, sym("u8-vec-len"))) {
    return xalU8vecMaxLen();
  } else {
    return null;
  }
}

/** Traces length-preserving vector updates (`*-vec-set`, `*-vec-add`, `f32-vec-scale`) back to their base vector symbol. */
export function xalVecBaseSym(vexpr: unknown, vt: unknown): unknown {
  if (symbolp(vexpr)) {
    const al = xalAlistGetSym(xalVtGetListK(vt, 7n), vexpr);
    if ((al === null)) {
      return vexpr;
    } else {
      return al;
    }
  } else if ((pairp(vexpr) && al_truthy(xalProperListP(vexpr)))) {
    const hd = head(vexpr);
    const alen = xalProperListLen(vexpr);
    if ((((al_eq(hd, sym("i64-vec-set")) ||
          al_eq(hd, sym("i32-vec-set")) ||
          al_eq(hd, sym("u8-vec-set")) ||
          al_eq(hd, sym("f32-vec-set"))) &&
        (alen === 4n)) ||
      ((al_eq(hd, sym("i32-vec-add")) ||
          al_eq(hd, sym("f32-vec-add")) ||
          al_eq(hd, sym("f32-vec-scale"))) &&
        (alen === 3n)))) {
      return xalVecBaseSym(nth(1n, vexpr), vt);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Alias delegating base-vector symbol resolution to `xal-vec-base-sym`. */
export function xalI64vecBaseSym(vexpr: unknown, vt: unknown): unknown {
  return xalVecBaseSym(vexpr, vt);
}

/** Extracts the underlying vector symbol from a `(len v)` or `(*-vec-len v)` expression. */
export function xalVecLenExprSym(expr: unknown, vt: unknown): unknown {
  if ((pairp(expr) &&
    al_truthy(xalProperListP(expr)) &&
    (xalProperListLen(expr) === 2n) &&
    (al_truthy(xalnTagP(expr, sym("i64-vec-len"))) ||
      al_truthy(xalnTagP(expr, sym("i32-vec-len"))) ||
      al_truthy(xalnTagP(expr, sym("u8-vec-len"))) ||
      al_truthy(xalnTagP(expr, sym("f32-vec-len"))) ||
      al_truthy(xalnTagP(expr, sym("len")))))) {
    return xalVecBaseSym(nth(1n, expr), vt);
  } else {
    return null;
  }
}

/** Alias delegating length-expression vector symbol extraction to `xal-vec-len-expr-sym`. */
export function xalI64vecLenExprSym(expr: unknown, vt: unknown): unknown {
  return xalVecLenExprSym(expr, vt);
}

/** Extracts an integer constant value from a numeric literal or unary `(- n)` literal. */
export function xalConstIntVal(e: unknown): unknown {
  if (numberp(e)) {
    return e;
  } else if ((pairp(e) &&
    al_truthy(xalnTagP(e, sym("-"))) &&
    pairp(tail(e)) &&
    (tail(tail(e)) === null) &&
    numberp(head(tail(e))))) {
    return (0n - head(tail(e)));
  } else {
    return null;
  }
}

/** Ensures a constant used in fixnum comparison refinement lies within the 61-bit signed fixnum range. */
export function xalSafeConstForCmp(c: unknown, isFx: unknown): unknown {
  return (
    numberp(c)
      ? (
        al_truthy(isFx)
          ? (() => {
            const half = xalFxHalfConst();
            return (al_bool((c >= (0n - half))) && al_bool((c < half)));
          })()
          : true
      )
      : null
  );
}

/** Checks whether a non-nil interval endpoint can soundly refine a fixnum or unbounded integer comparison. */
export function xalSafeBoundForCmp(c: unknown, isFx: unknown): unknown {
  if ((c === null)) {
    return null;
  } else if (al_truthy(isFx)) {
    return xalSafeConstForCmp(c, true);
  } else {
    return true;
  }
}

/** Performs lightweight interval analysis over integer arithmetic, typed vector reads, lengths, and `if` branches. */
export function xalExprIbound(expr: unknown, vt: unknown): unknown {
  if (numberp(expr)) {
    return cons(expr, expr);
  } else if (symbolp(expr)) {
    return xalVtGetIbound(vt, expr);
  } else if ((pairp(expr) && al_truthy(xalProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const alen = xalProperListLen(expr);
    if ((al_eq(hd, sym("-")) && (alen === 2n))) {
      const b = xalExprIbound(nth(1n, expr), vt);
      return cons(((tail(b) === null) ? null : (0n - tail(b))), ((head(b) === null) ? null : (0n - head(b))));
    } else if ((al_eq(hd, sym("+")) && (alen === 3n))) {
      const ba = xalExprIbound(nth(1n, expr), vt);
      const bb = xalExprIbound(nth(2n, expr), vt);
      return cons(
        (((head(ba) === null) || (head(bb) === null)) ? null : (head(ba) + head(bb))),
        (((tail(ba) === null) || (tail(bb) === null)) ? null : (tail(ba) + tail(bb)))
      );
    } else if ((al_eq(hd, sym("-")) && (alen === 3n))) {
      const ba = xalExprIbound(nth(1n, expr), vt);
      const bb = xalExprIbound(nth(2n, expr), vt);
      return cons(
        (((head(ba) === null) || (tail(bb) === null)) ? null : (head(ba) - tail(bb))),
        (((tail(ba) === null) || (head(bb) === null)) ? null : (tail(ba) - head(bb)))
      );
    } else if ((al_eq(hd, sym("u8-vec-ref")) && (alen === 3n))) {
      return cons(0n, 255n);
    } else if ((al_eq(hd, sym("i64-vec-ref")) && (alen === 3n))) {
      return cons(xalI64MinVal(), xalI64MaxVal());
    } else if ((al_eq(hd, sym("i32-vec-ref")) && (alen === 3n))) {
      return cons(xalI32MinVal(), xalI32MaxVal());
    } else {
      const lmax = ((alen === 2n) ? xalVecLenOpMax(hd) : null);
      if ((!(lmax === null))) {
        const r = xalVecKnownLenRange(nth(1n, expr), vt);
        if ((!(tail(r) === null))) {
          return cons(tail(r), tail(r));
        } else {
          return cons(head(r), lmax);
        }
      } else if (((al_eq(hd, sym("len")) || al_eq(hd, sym("length")) || al_eq(hd, sym("string-length"))) &&
        (alen === 2n))) {
        return cons(0n, null);
      } else if ((al_eq(hd, sym("if")) && (alen === 4n))) {
        const bt = xalExprIbound(nth(2n, expr), xalVtAddNzFromPred(nth(1n, expr), vt));
        const bf = xalExprIbound(nth(3n, expr), xalVtAddNzFromPred([sym("not"), nth(1n, expr)], vt));
        const lo = (((head(bt) === null) || (head(bf) === null)) ? null : ((head(bt) <= head(bf)) ? head(bt) : head(bf)));
        const hi = (((tail(bt) === null) || (tail(bf) === null)) ? null : ((tail(bt) >= tail(bf)) ? tail(bt) : tail(bf)));
        return cons(lo, hi);
      } else {
        return cons(null, null);
      }
    }
  } else {
    return cons(null, null);
  }
}

/** Returns the maximum safe allocation length for a typed `*-vec-make` constructor. */
export function xalVecMakeMax(hd: unknown): unknown {
  if (al_eq(hd, sym("i64-vec-make"))) {
    return xalI64vecMaxLen();
  } else if ((al_eq(hd, sym("i32-vec-make")) || al_eq(hd, sym("f32-vec-make")))) {
    return xalI32vecMaxLen();
  } else if (al_eq(hd, sym("u8-vec-make"))) {
    return xalU8vecMaxLen();
  } else {
    return null;
  }
}

/** Extracts compile-time element expressions from a quoted list or `(list ...)` literal for `*-vec-from-list` checks. */
export function xalLiteralListElems(expr: unknown): unknown {
  if ((expr === null)) {
    return cons(true, null);
  } else if ((pairp(expr) && al_truthy(xalProperListP(expr)))) {
    const hd = head(expr);
    if ((al_eq(hd, sym("quote")) && pairp(tail(expr)) && (tail(tail(expr)) === null))) {
      const q = head(tail(expr));
      if (((q === null) || (pairp(q) && al_truthy(xalProperListP(q))))) {
        return cons(true, q);
      } else {
        return cons(null, null);
      }
    } else if (al_eq(hd, sym("list"))) {
      return cons(true, tail(expr));
    } else {
      return cons(null, null);
    }
  } else {
    return cons(null, null);
  }
}

/** Returns the maximum safe length accepted for a typed `*-vec-from-list` constructor. */
export function xalVecFromListMax(hd: unknown): unknown {
  if (al_eq(hd, sym("i64-vec-from-list"))) {
    return xalI64vecMaxLen();
  } else if ((al_eq(hd, sym("i32-vec-from-list")) || al_eq(hd, sym("f32-vec-from-list")))) {
    return xalI32vecMaxLen();
  } else if (al_eq(hd, sym("u8-vec-from-list"))) {
    return xalU8vecMaxLen();
  } else {
    return null;
  }
}

/** Computes `(min-len . exact-len)` for a typed vector expression across constructors, aliases, and length-preserving ops. */
export function xalVecKnownLenRange(vexpr: unknown, vt: unknown): unknown {
  if (symbolp(vexpr)) {
    const al0 = xalAlistGetSym(xalVtGetListK(vt, 7n), vexpr);
    const al = ((al0 === null) ? vexpr : al0);
    const d = xalVtGetVlenMin(vt, vexpr);
    const a = xalVtGetVlenMin(vt, al);
    const ml = ((d >= a) ? d : a);
    const ed = xalVtGetVlenExact(vt, vexpr);
    const ea = xalVtGetVlenExact(vt, al);
    const ex = ((!(ed === null)) ? ed : ea);
    const ml2 = (((!(ex === null)) && (ex > ml)) ? ex : ml);
    return cons(ml2, ex);
  } else if ((pairp(vexpr) && al_truthy(xalProperListP(vexpr)))) {
    const hd = head(vexpr);
    const alen = xalProperListLen(vexpr);
    const mmax = ((alen === 3n) ? xalVecMakeMax(hd) : null);
    if ((!(mmax === null))) {
      const nb = xalExprIbound(nth(1n, vexpr), vt);
      const lo = head(nb);
      const hi = tail(nb);
      if (((!(lo === null)) && (lo >= 0n) && (!(hi === null)) && (hi <= mmax))) {
        return cons(lo, ((lo === hi) ? lo : null));
      } else {
        return cons(0n, null);
      }
    } else {
      const flmax = ((alen === 2n) ? xalVecFromListMax(hd) : null);
      if ((!(flmax === null))) {
        const lr = xalLiteralListElems(nth(1n, vexpr));
        if (al_truthy(head(lr))) {
          const k = xalProperListLen(tail(lr));
          if (((k >= 0n) && (k <= flmax))) {
            return cons(k, k);
          } else {
            return cons(0n, null);
          }
        } else {
          return cons(0n, null);
        }
      } else if ((((al_eq(hd, sym("i64-vec-set")) ||
            al_eq(hd, sym("i32-vec-set")) ||
            al_eq(hd, sym("u8-vec-set")) ||
            al_eq(hd, sym("f32-vec-set"))) &&
          (alen === 4n)) ||
        (al_eq(hd, sym("f32-vec-scale")) && (alen === 3n)))) {
        return xalVecKnownLenRange(nth(1n, vexpr), vt);
      } else if (((al_eq(hd, sym("i32-vec-add")) || al_eq(hd, sym("f32-vec-add"))) && (alen === 3n))) {
        const ra = xalVecKnownLenRange(nth(1n, vexpr), vt);
        const rb = xalVecKnownLenRange(nth(2n, vexpr), vt);
        const ml = ((head(ra) >= head(rb)) ? head(ra) : head(rb));
        const ex = ((!(tail(ra) === null)) ? tail(ra) : tail(rb));
        return cons(ml, ex);
      } else {
        return cons(0n, null);
      }
    }
  } else {
    return cons(0n, null);
  }
}

/** Returns the statically guaranteed minimum length of a vector expression. */
export function xalI64vecKnownMinLen(vexpr: unknown, vt: unknown): unknown {
  return head(xalVecKnownLenRange(vexpr, vt));
}

/** Recovers a symbolic integer variable known to equal a vector expression's length. */
export function xalVecExprLenSym(vexpr: unknown, vt: unknown): unknown {
  const bs = xalVecBaseSym(vexpr, vt);
  const s1 = (symbolp(vexpr) ? xalVtGetVlenSym(vt, vexpr) : null);
  if ((!(s1 === null))) {
    return s1;
  } else {
    const s2 = ((!(bs === null)) ? xalVtGetVlenSym(vt, bs) : null);
    if ((!(s2 === null))) {
      return s2;
    } else if ((pairp(vexpr) && al_truthy(xalProperListP(vexpr)))) {
      const hd = head(vexpr);
      const alen = xalProperListLen(vexpr);
      if (((alen === 3n) && (!(xalVecMakeMax(hd) === null)) && symbolp(nth(1n, vexpr)))) {
        return nth(1n, vexpr);
      } else if ((((al_eq(hd, sym("i64-vec-set")) ||
            al_eq(hd, sym("i32-vec-set")) ||
            al_eq(hd, sym("u8-vec-set")) ||
            al_eq(hd, sym("f32-vec-set"))) &&
          (alen === 4n)) ||
        ((al_eq(hd, sym("i32-vec-add")) ||
            al_eq(hd, sym("f32-vec-add")) ||
            al_eq(hd, sym("f32-vec-scale"))) &&
          (alen === 3n)))) {
        return xalVecExprLenSym(nth(1n, vexpr), vt);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Runs BFS over equal-length vector pairs in `vt` to decide whether two vectors share equal length transitively. */
export function xalEqVlenReachLoop(work: unknown, visited: unknown, target: unknown, pairs: unknown): unknown {
  if ((work === null)) {
    return null;
  } else {
    const cur = head(work);
    const rem = tail(work);
    if (al_eq(cur, target)) {
      return true;
    } else if (visited.has(cur)) {
      return xalEqVlenReachLoop(rem, visited, target, pairs);
    } else {
      const next = xalEqVlenNeighbors(pairs, cur, rem);
      return xalEqVlenReachLoop(next, mapPut(visited, cur, true), target, pairs);
    }
  }
}

/** Collects direct undirected neighbors of a vector symbol in the `eq-vlen` pair graph. */
export function xalEqVlenNeighbors(pairs: unknown, cur: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    const a = head(p);
    const b = tail(p);
    const acc1 = (al_eq(a, cur) ? cons(b, acc) : (al_eq(b, cur) ? cons(a, acc) : acc));
    return xalEqVlenNeighbors(tail(pairs), cur, acc1);
  }
}

/** Proves that two typed vectors have identical length (by exact size, base alias, `eq-vlen` graph, or shared len var). */
export function xalVecSameLenP(va: unknown, vb: unknown, vt: unknown): unknown {
  const ra = xalVecKnownLenRange(va, vt);
  const rb = xalVecKnownLenRange(vb, vt);
  if (((!(tail(ra) === null)) && (!(tail(rb) === null)) && (tail(ra) === tail(rb)))) {
    return true;
  } else {
    const ba = xalVecBaseSym(va, vt);
    const bb = xalVecBaseSym(vb, vt);
    if (((!(ba === null)) &&
      (!(bb === null)) &&
      (al_eq(ba, bb) || al_truthy(xalEqVlenReachLoop([ba], new Map(), bb, xalVtGetListK(vt, 12n)))))) {
      return true;
    } else {
      const sa = xalVecExprLenSym(va, vt);
      const sb = xalVecExprLenSym(vb, vt);
      return (al_bool((!(sa === null))) && (al_bool((!(sb === null))) && al_eq(sa, sb)));
    }
  }
}

/** Transfers vector length ranges, aliases, length symbols, and integer intervals onto a newly bound `let`/`let*` variable. */
export function xalVtBindI64vecInfoIn(vt: unknown, sym_2: unknown, valExpr: unknown, evVt: unknown, boundSet: unknown): unknown {
  const rg = xalVecKnownLenRange(valExpr, evVt);
  const ml = head(rg);
  const ex = tail(rg);
  const bs = xalVecBaseSym(valExpr, evVt);
  const lsym = xalVecExprLenSym(valExpr, evVt);
  const vt1 = ((ml > 0n) ? xalVtMarkVlenMin(vt, sym_2, ml) : vt);
  const vt2 = ((!(ex === null)) ? xalVtMarkVlenExact(vt1, sym_2, ex) : vt1);
  const vt3 = (
    ((!(bs === null)) && (!(al_eq(bs, sym_2))) && ((boundSet === null) || (!boundSet.has(bs))))
      ? xalVtMarkVlenAlias(vt2, sym_2, bs)
      : vt2
  );
  const vt4 = (
    ((!(lsym === null)) &&
      (!(al_eq(lsym, sym_2))) &&
      ((boundSet === null) || (!boundSet.has(lsym))))
      ? xalVtMarkVlenSym(vt3, sym_2, lsym)
      : vt3
  );
  const vt5 = (
    (pairp(valExpr) &&
      al_truthy(xalProperListP(valExpr)) &&
      (xalProperListLen(valExpr) === 2n) &&
      (!(xalVecLenOpMax(head(valExpr)) === null)))
      ? (() => {
        const arg1 = nth(1n, valExpr);
        const varg = xalVecBaseSym(arg1, evVt);
        if (((!(varg === null)) &&
          (!(al_eq(varg, sym_2))) &&
          ((boundSet === null) || ((!boundSet.has(varg)) && (!(symbolp(arg1) && boundSet.has(arg1))))))) {
          return xalVtMarkVlenSym(vt4, varg, sym_2);
        } else {
          return vt4;
        }
      })()
      : vt4
  );
  const ib = xalExprIbound(valExpr, evVt);
  if (((bs === null) && ((!(head(ib) === null)) || (!(tail(ib) === null))))) {
    return xalVtRefineIbound(vt5, sym_2, head(ib), tail(ib));
  } else {
    return vt5;
  }
}

/** Convenience wrapper propagating vector/interval facts for a single sequential binding. */
export function xalVtBindI64vecInfo(vt: unknown, sym_2: unknown, valExpr: unknown, evVt: unknown): unknown {
  return xalVtBindI64vecInfoIn(vt, sym_2, valExpr, evVt, null);
}

/** Refines integer intervals, vector minimum/exact lengths, and `<`/`<=`/`=` vector relations from a comparison branch. */
export function xalVtAddCmpBounds(hd: unknown, a: unknown, b: unknown, isFx: unknown, vt: unknown): unknown {
  const al = xalVecLenExprSym(a, vt);
  const bl = xalVecLenExprSym(b, vt);
  const ba = xalExprIbound(a, vt);
  const bb = xalExprIbound(b, vt);
  const blo = (al_truthy(xalSafeBoundForCmp(head(bb), isFx)) ? head(bb) : null);
  const bhi = (al_truthy(xalSafeBoundForCmp(tail(bb), isFx)) ? tail(bb) : null);
  const alo = (al_truthy(xalSafeBoundForCmp(head(ba), isFx)) ? head(ba) : null);
  const ahi = (al_truthy(xalSafeBoundForCmp(tail(ba), isFx)) ? tail(ba) : null);
  if ((al_eq(hd, sym(">=")) || al_eq(hd, sym("fx>=")))) {
    const vt1 = ((symbolp(a) && (!(blo === null))) ? xalVtRefineIbound(vt, a, blo, null) : vt);
    const vt2 = ((symbolp(b) && (!(ahi === null))) ? xalVtRefineIbound(vt1, b, null, ahi) : vt1);
    const vt3 = (((!(al === null)) && (!(blo === null)) && (blo >= 1n)) ? xalVtMarkVlenMin(vt2, al, blo) : vt2);
    const vt4 = (((!(al === null)) && symbolp(b)) ? xalVtMarkLeVlen(vt3, b, al) : vt3);
    if ((symbolp(a) && symbolp(b))) {
      return xalVtMarkLeVlen(vt4, b, a);
    } else {
      return vt4;
    }
  } else if ((al_eq(hd, sym(">")) || al_eq(hd, sym("fx>")))) {
    const vt1 = ((symbolp(a) && (!(blo === null))) ? xalVtRefineIbound(vt, a, (blo + 1n), null) : vt);
    const vt2 = ((symbolp(b) && (!(ahi === null))) ? xalVtRefineIbound(vt1, b, null, (ahi - 1n)) : vt1);
    const vt3 = (((!(al === null)) && symbolp(b)) ? xalVtMarkLeVlen(xalVtMarkLtVlen(vt2, b, al), b, al) : vt2);
    const vt4 = ((symbolp(a) && symbolp(b)) ? xalVtMarkLeVlen(xalVtMarkLtVlen(vt3, b, a), b, a) : vt3);
    if (((!(al === null)) && (!(blo === null)) && (blo >= 0n))) {
      return xalVtMarkVlenMin(vt4, al, (blo + 1n));
    } else {
      return vt4;
    }
  } else if ((al_eq(hd, sym("<=")) || al_eq(hd, sym("fx<=")))) {
    return xalVtAddCmpBounds((al_truthy(isFx) ? sym("fx>=") : sym(">=")), b, a, isFx, vt);
  } else if ((al_eq(hd, sym("<")) || al_eq(hd, sym("fx<")))) {
    return xalVtAddCmpBounds((al_truthy(isFx) ? sym("fx>") : sym(">")), b, a, isFx, vt);
  } else if ((al_eq(hd, sym("=")) || al_eq(hd, sym("fx=")))) {
    const vt1 = xalVtAddCmpBounds((al_truthy(isFx) ? sym("fx>=") : sym(">=")), a, b, isFx, vt);
    const vt2 = xalVtAddCmpBounds((al_truthy(isFx) ? sym("fx>=") : sym(">=")), b, a, isFx, vt1);
    const vt3 = (((!(al === null)) && (!(bl === null))) ? xalVtMarkEqVlen(vt2, al, bl) : vt2);
    const vt4 = (((!(al === null)) && symbolp(b)) ? xalVtMarkVlenSym(vt3, al, b) : vt3);
    const vt5 = (((!(bl === null)) && symbolp(a)) ? xalVtMarkVlenSym(vt4, bl, a) : vt4);
    const vt6 = (
      ((!(al === null)) && (!(blo === null)) && (!(bhi === null)) && (blo === bhi) && (blo >= 0n))
        ? xalVtMarkVlenExact(vt5, al, blo)
        : vt5
    );
    if (((!(bl === null)) && (!(alo === null)) && (!(ahi === null)) && (alo === ahi) && (alo >= 0n))) {
      return xalVtMarkVlenExact(vt6, bl, alo);
    } else {
      return vt6;
    }
  } else {
    return vt;
  }
}

/** Checks that every operand in an argument list is statically proven to stay within the 61-bit fixnum range. */
export function xalFix61ExprListP(args: unknown, vt: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xalFix61ExprP(head(args), vt))) {
    return xalFix61ExprListP(tail(args), vt);
  } else {
    return null;
  }
}

/** Checks whether an expression is guaranteed to produce a 61-bit signed fixnum (preventing runtime trap mismatch). */
export function xalFix61ExprP(expr: unknown, vt: unknown): unknown {
  if (numberp(expr)) {
    return xalSafeConstForCmp(expr, true);
  } else if (symbolp(expr)) {
    return xalVtIsFixP(vt, expr);
  } else if ((pairp(expr) && al_truthy(xalProperListP(expr)) && symbolp(head(expr)))) {
    const hd = head(expr);
    const args = tail(expr);
    if ((!(xalFxBinIntFn(hd) === null))) {
      return xalFix61ExprListP(args, vt);
    } else if ((al_eq(hd, sym("if")) && (xalProperListLen(args) === 3n))) {
      return (al_truthy(xalFix61ExprP(nth(1n, args), vt)) ? xalFix61ExprP(nth(2n, args), vt) : null);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Applies De Morgan's law on `(not (or a b ...))` to record negated refinement facts for every disjunct. */
export function xalVtAddNzFromNotOr(args: unknown, vt: unknown): unknown {
  if ((args === null)) {
    return vt;
  } else {
    return xalVtAddNzFromNotOr(tail(args), xalVtAddNzFromPred([sym("not"), head(args)], vt));
  }
}

/** Folds a conjunction of predicate expressions into `vt` to refine nonzero, interval, and vector-length facts. */
export function xalVtAddNzFromPreds(preds: unknown, vt: unknown): unknown {
  if ((preds === null)) {
    return vt;
  } else {
    return xalVtAddNzFromPreds(tail(preds), xalVtAddNzFromPred(head(preds), vt));
  }
}

/** Extracts nonzero-divisor and comparison-bound refinements from a branch condition or `requires` predicate. */
export function xalVtAddNzFromPred(pred: unknown, vt: unknown): unknown {
  if ((!(pairp(pred) && al_truthy(xalProperListP(pred)) && symbolp(head(pred))))) {
    return vt;
  } else {
    const hd = head(pred);
    const args = tail(pred);
    const len_2 = xalProperListLen(args);
    if (al_eq(hd, sym("and"))) {
      return xalVtAddNzFromPreds(args, vt);
    } else if ((al_eq(hd, sym("not")) && (len_2 === 1n))) {
      const inner = head(args);
      if ((!(pairp(inner) && al_truthy(xalProperListP(inner)) && symbolp(head(inner))))) {
        return vt;
      } else {
        const ihd = head(inner);
        const iargs = tail(inner);
        const ilen = xalProperListLen(tail(inner));
        if ((al_eq(ihd, sym("not")) && (ilen === 1n))) {
          return xalVtAddNzFromPred(head(iargs), vt);
        } else if (al_eq(ihd, sym("or"))) {
          return xalVtAddNzFromNotOr(iargs, vt);
        } else if (((al_eq(ihd, sym("=")) || al_eq(ihd, sym("fx="))) && (ilen === 2n))) {
          const a = nth(0n, iargs);
          const b = nth(1n, iargs);
          const isFx = al_eq(ihd, sym("fx="));
          if ((symbolp(a) && al_truthy(xalZeroLitP(b, isFx)))) {
            return xalVtMarkNz(vt, a, isFx);
          } else if ((symbolp(b) && al_truthy(xalZeroLitP(a, isFx)))) {
            return xalVtMarkNz(vt, b, isFx);
          } else {
            return vt;
          }
        } else if ((al_eq(ihd, sym("<=")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym(">"), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym("fx<=")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("fx>"), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym(">=")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("<"), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym("fx>=")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("fx<"), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym("<")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym(">="), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym("fx<")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("fx>="), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym(">")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("<="), nth(0n, iargs), nth(1n, iargs)], vt);
        } else if ((al_eq(ihd, sym("fx>")) && (ilen === 2n))) {
          return xalVtAddNzFromPred([sym("fx<="), nth(0n, iargs), nth(1n, iargs)], vt);
        } else {
          return vt;
        }
      }
    } else if ((len_2 === 2n)) {
      const a = nth(0n, args);
      const b = nth(1n, args);
      const isFx = xalFxCmpOpP(hd);
      const vt1 = ((al_eq(hd, sym(">")) || al_eq(hd, sym("fx>"))) ? ((symbolp(a) && al_truthy(xalSafeConstForCmp(b, isFx)) && (b >= 0n)) ? xalVtMarkNz(vt, a, isFx) : ((symbolp(b) && al_truthy(xalSafeConstForCmp(a, isFx)) && (a <= 0n)) ? xalVtMarkNz(vt, b, isFx) : vt)) : ((al_eq(hd, sym("<")) || al_eq(hd, sym("fx<"))) ? ((symbolp(a) && al_truthy(xalSafeConstForCmp(b, isFx)) && (b <= 0n)) ? xalVtMarkNz(vt, a, isFx) : ((symbolp(b) && al_truthy(xalSafeConstForCmp(a, isFx)) && (a >= 0n)) ? xalVtMarkNz(vt, b, isFx) : vt)) : ((al_eq(hd, sym(">=")) || al_eq(hd, sym("fx>="))) ? ((symbolp(a) && al_truthy(xalSafeConstForCmp(b, isFx)) && (b >= 1n)) ? xalVtMarkNz(vt, a, isFx) : ((symbolp(b) && al_truthy(xalSafeConstForCmp(a, isFx)) && (a <= -1n)) ? xalVtMarkNz(vt, b, isFx) : vt)) : ((al_eq(hd, sym("<=")) || al_eq(hd, sym("fx<="))) ? ((symbolp(a) && al_truthy(xalSafeConstForCmp(b, isFx)) && (b <= -1n)) ? xalVtMarkNz(vt, a, isFx) : ((symbolp(b) && al_truthy(xalSafeConstForCmp(a, isFx)) && (a >= 1n)) ? xalVtMarkNz(vt, b, isFx) : vt)) : ((al_eq(hd, sym("=")) || al_eq(hd, sym("fx="))) ? ((symbolp(a) && al_truthy(xalNonzeroLitP(b, isFx))) ? xalVtMarkNz(vt, a, isFx) : ((symbolp(b) && al_truthy(xalNonzeroLitP(a, isFx))) ? xalVtMarkNz(vt, b, isFx) : vt)) : vt)))));
      return xalVtAddCmpBounds(hd, a, b, isFx, vt1);
    } else {
      return vt;
    }
  }
}

/** Verifies that a division/modulo divisor is statically known nonzero (unbounded or mod-2^61 for fixnum ops). */
export function xalDivDivisorSafeP(dexpr: unknown, vt: unknown, isFx: unknown): unknown {
  if (numberp(dexpr)) {
    return xalNonzeroLitP(dexpr, isFx);
  } else if (symbolp(dexpr)) {
    return xalVtIsNzP(vt, dexpr, isFx);
  } else {
    return null;
  }
}

/** Checks that a `*-vec-make` length argument is statically proven to lie in `[0, maxcap]`. */
export function xalVecLenArgSafeP(nexpr: unknown, maxcap: unknown, vt: unknown): unknown {
  const b = xalExprIbound(nexpr, vt);
  return (
    al_bool((!(head(b) === null))) &&
    (al_bool((head(b) >= 0n)) && (al_bool((!(tail(b) === null))) && al_bool((tail(b) <= maxcap))))
  );
}

/** Proves a packed lane is either a fixnum or an integer within the full signed 64-bit range. */
export function xalI64ValSafeP(vexpr: unknown, vt: unknown): unknown {
  return al_or(
    xalFix61ExprP(vexpr, vt),
    () => (() => {
      const b = xalExprIbound(vexpr, vt);
      return (
        al_bool((!(head(b) === null))) &&
        (
          al_bool((head(b) >= xalI64MinVal())) &&
          (al_bool((!(tail(b) === null))) && al_bool((tail(b) <= xalI64MaxVal())))
        )
      );
    })()
  );
}

/** Verifies that an integer expression's interval fits inside signed 32-bit `[-2^31, 2^31-1]` without wrapping mismatch. */
export function xalI32ValSafeP(vexpr: unknown, vt: unknown): unknown {
  const b = xalExprIbound(vexpr, vt);
  return (
    al_bool((!(head(b) === null))) &&
    (
      al_bool((head(b) >= xalI32MinVal())) &&
      (al_bool((!(tail(b) === null))) && al_bool((tail(b) <= xalI32MaxVal())))
    )
  );
}

/** Verifies that an integer expression's interval fits inside unsigned byte range `[0, 255]`. */
export function xalU8ValSafeP(vexpr: unknown, vt: unknown): unknown {
  const b = xalExprIbound(vexpr, vt);
  return (
    al_bool((!(head(b) === null))) &&
    (al_bool((head(b) >= 0n)) && (al_bool((!(tail(b) === null))) && al_bool((tail(b) <= 255n))))
  );
}

/** Verifies that every operand of an arithmetic expression can safely convert to a runtime float value. */
export function xalF32ArgsSafeP(args: unknown, vt: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xalF32ValSafeP(head(args), vt))) {
    return xalF32ArgsSafeP(tail(args), vt);
  } else {
    return null;
  }
}

/** Checks that an expression is statically known numeric and trap-free so f32 conversion matches the Lean model. */
export function xalF32ValSafeP(vexpr: unknown, vt: unknown): unknown {
  if (numberp(vexpr)) {
    return true;
  } else if (symbolp(vexpr)) {
    const k = vt.get(vexpr);
    return (
      al_eq(k, sym("float"))
        ? true
        : (
          al_eq(k, sym("int"))
            ? true
            : al_or(
              xalVtIsFixP(vt, vexpr),
              () => (
                al_bool((!(head(xalVtGetIbound(vt, vexpr)) === null))) ||
                al_bool((!(tail(xalVtGetIbound(vt, vexpr)) === null)))
              )
            )
        )
    );
  } else if ((pairp(vexpr) && al_truthy(xalProperListP(vexpr)) && symbolp(head(vexpr)))) {
    const hd = head(vexpr);
    const args = tail(vexpr);
    const alen = xalProperListLen(args);
    if ((al_eq(hd, sym("+")) || al_eq(hd, sym("*")))) {
      return xalF32ArgsSafeP(args, vt);
    } else if (al_eq(hd, sym("-"))) {
      return ((alen >= 1n) ? xalF32ArgsSafeP(args, vt) : null);
    } else if ((al_eq(hd, sym("/")) || al_eq(hd, sym("mod")))) {
      return (
        (alen === 2n)
          ? (
            al_truthy(xalF32ValSafeP(nth(0n, args), vt))
              ? (
                al_truthy(xalF32ValSafeP(nth(1n, args), vt))
                  ? xalDivDivisorSafeP(nth(1n, args), vt, null)
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_eq(hd, sym("f32-vec-ref")) ||
      al_eq(hd, sym("i32-vec-ref")) ||
      al_eq(hd, sym("u8-vec-ref")) ||
      al_eq(hd, sym("i64-vec-ref")) ||
      al_eq(hd, sym("i32-vec-dot")))) {
      return xalVecSafeP(hd, args, vt);
    } else if (((al_eq(hd, sym("i32-vec-sum")) || al_eq(hd, sym("i32-vec-len"))) && (alen === 1n))) {
      return (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("i32vec")));
    } else if (((al_eq(hd, sym("u8-vec-sum")) || al_eq(hd, sym("u8-vec-len"))) && (alen === 1n))) {
      return (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("u8vec")));
    } else if (((al_eq(hd, sym("i64-vec-sum")) || al_eq(hd, sym("i64-vec-len"))) && (alen === 1n))) {
      return (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("i64vec")));
    } else if ((al_eq(hd, sym("f32-vec-len")) && (alen === 1n))) {
      return (symbolp(head(args)) && al_eq(vt.get(head(args)), sym("f32vec")));
    } else if (((al_eq(hd, sym("len")) || al_eq(hd, sym("length"))) && (alen === 1n))) {
      return true;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Validates that every element in a literal list fits the target typed vector's element domain.
 * A quoted list is data, never code: its elements must be numeric literals (`(+ 1 2)` there traps at runtime).
 */
export function xalVecElemsSafeP(kind: unknown, xs: unknown, vt: unknown, quoted: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else {
    const x = head(xs);
    const litOk = (al_bool((quoted === null)) || (numberp(x) || (al_eq(kind, sym("f32")) && f64p(x))));
    const ok = (
      al_truthy(litOk)
        ? (al_eq(kind, sym("i64")) ? xalI64ValSafeP(x, vt) : (al_eq(kind, sym("i32")) ? xalI32ValSafeP(x, vt) : (al_eq(kind, sym("u8")) ? xalU8ValSafeP(x, vt) : xalF32ValSafeP(x, vt))))
        : null
    );
    if (al_truthy(ok)) {
      return xalVecElemsSafeP(kind, tail(xs), vt, quoted);
    } else {
      return null;
    }
  }
}

/** Proves a `*-vec-from-list` call uses a compile-time list within capacity whose elements cannot trap. */
export function xalVecFromListSafeP(kind: unknown, lexpr: unknown, maxcap: unknown, vt: unknown): unknown {
  return xalLetOkNil(elems(xalLiteralListElems(lexpr))(), (() => {
    const k = xalProperListLen(elems);
    return (
      (k >= 0n)
        ? ((k <= maxcap) ? xalVecElemsSafeP(kind, elems, vt, xalnTagP(lexpr, sym("quote"))) : null)
        : null
    );
  })());
}

/** Proves a vector index satisfies `0 <= idx < len(v)` via interval bounds or symbolic `< vlen` facts. */
export function xalVecIdxSafeP(vexpr: unknown, iexpr: unknown, vt: unknown): unknown {
  const ib = xalExprIbound(iexpr, vt);
  const rg = xalVecKnownLenRange(vexpr, vt);
  const ml = head(rg);
  if (((!(head(ib) === null)) && (head(ib) >= 0n) && (!(tail(ib) === null)) && (tail(ib) < ml))) {
    return true;
  } else if (symbolp(iexpr)) {
    const vsym = xalVecBaseSym(vexpr, vt);
    const lsym = xalVecExprLenSym(vexpr, vt);
    return (
      (!(head(ib) === null))
        ? (
          (head(ib) >= 0n)
            ? al_or(
              ((!(vsym === null)) ? xalVtIsLtVlenP(vt, iexpr, vsym) : null),
              () => ((!(lsym === null)) ? xalVtIsLtVlenP(vt, iexpr, lsym) : null)
            )
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Alias delegating typed vector index bounds checking to `xal-vec-idx-safe-p`. */
export function xalI64vecIdxSafeP(vexpr: unknown, iexpr: unknown, vt: unknown): unknown {
  return xalVecIdxSafeP(vexpr, iexpr, vt);
}

/** Proves a `u8-vec-find` start offset satisfies `0 <= start <= len(v)` so it cannot trigger an OOB trap. */
export function xalVecStartSafeP(vexpr: unknown, sexpr: unknown, vt: unknown): unknown {
  const sb = xalExprIbound(sexpr, vt);
  const rg = xalVecKnownLenRange(vexpr, vt);
  const ml = head(rg);
  if (((!(head(sb) === null)) && (head(sb) >= 0n) && (!(tail(sb) === null)) && (tail(sb) <= ml))) {
    return true;
  } else if (symbolp(sexpr)) {
    const vsym = xalVecBaseSym(vexpr, vt);
    const lsym = xalVecExprLenSym(vexpr, vt);
    return (
      (!(head(sb) === null))
        ? (
          (head(sb) >= 0n)
            ? al_or(
              ((!(vsym === null)) ? xalVtIsLeVlenP(vt, sexpr, vsym) : null),
              () => ((!(lsym === null)) ? xalVtIsLeVlenP(vt, sexpr, lsym) : null)
            )
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Lists typed-vector primitives that require static bounds, domain, or equal-length proofs before typed lowering. */
export function xalVecSafeOpP(hd: unknown): unknown {
  return (
    al_eq(hd, sym("i64-vec-make")) ||
    (
      al_eq(hd, sym("i64-vec-from-list")) ||
      (
        al_eq(hd, sym("i64-vec-ref")) ||
        (
          al_eq(hd, sym("i64-vec-set")) ||
          (
            al_eq(hd, sym("i32-vec-make")) ||
            (
              al_eq(hd, sym("i32-vec-from-list")) ||
              (
                al_eq(hd, sym("i32-vec-ref")) ||
                (
                  al_eq(hd, sym("i32-vec-set")) ||
                  (
                    al_eq(hd, sym("i32-vec-add")) ||
                    (
                      al_eq(hd, sym("i32-vec-dot")) ||
                      (
                        al_eq(hd, sym("u8-vec-make")) ||
                        (
                          al_eq(hd, sym("u8-vec-from-list")) ||
                          (
                            al_eq(hd, sym("u8-vec-ref")) ||
                            (
                              al_eq(hd, sym("u8-vec-set")) ||
                              (
                                al_eq(hd, sym("u8-vec-find")) ||
                                (
                                  al_eq(hd, sym("f32-vec-make")) ||
                                  (
                                    al_eq(hd, sym("f32-vec-from-list")) ||
                                    (
                                      al_eq(hd, sym("f32-vec-ref")) ||
                                      (
                                        al_eq(hd, sym("f32-vec-set")) ||
                                        (
                                          al_eq(hd, sym("f32-vec-add")) ||
                                          (al_eq(hd, sym("f32-vec-dot")) || al_eq(hd, sym("f32-vec-scale")))
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Dispatches static trap-freedom proofs (capacity, bounds, element domain, equal length) for typed-vector ops. */
export function xalVecSafeP(op: unknown, args: unknown, vt: unknown): unknown {
  const alen = xalProperListLen(args);
  if ((al_eq(op, sym("i64-vec-make")) && (alen === 2n))) {
    return (
      al_truthy(xalVecLenArgSafeP(nth(0n, args), xalI64vecMaxLen(), vt))
        ? xalI64ValSafeP(nth(1n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("i64-vec-from-list")) && (alen === 1n))) {
    return xalVecFromListSafeP(sym("i64"), nth(0n, args), xalI64vecMaxLen(), vt);
  } else if ((al_eq(op, sym("i64-vec-ref")) && (alen === 2n))) {
    return xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("i64-vec-set")) && (alen === 3n))) {
    return (
      al_truthy(xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt))
        ? xalI64ValSafeP(nth(2n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("i32-vec-make")) && (alen === 2n))) {
    return (
      al_truthy(xalVecLenArgSafeP(nth(0n, args), xalI32vecMaxLen(), vt))
        ? xalI32ValSafeP(nth(1n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("i32-vec-from-list")) && (alen === 1n))) {
    return xalVecFromListSafeP(sym("i32"), nth(0n, args), xalI32vecMaxLen(), vt);
  } else if ((al_eq(op, sym("i32-vec-ref")) && (alen === 2n))) {
    return xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("i32-vec-set")) && (alen === 3n))) {
    return (
      al_truthy(xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt))
        ? xalI32ValSafeP(nth(2n, args), vt)
        : null
    );
  } else if (((al_eq(op, sym("i32-vec-add")) || al_eq(op, sym("i32-vec-dot"))) && (alen === 2n))) {
    return xalVecSameLenP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("u8-vec-make")) && (alen === 2n))) {
    return (
      al_truthy(xalVecLenArgSafeP(nth(0n, args), xalU8vecMaxLen(), vt))
        ? xalU8ValSafeP(nth(1n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("u8-vec-from-list")) && (alen === 1n))) {
    return xalVecFromListSafeP(sym("u8"), nth(0n, args), xalU8vecMaxLen(), vt);
  } else if ((al_eq(op, sym("u8-vec-ref")) && (alen === 2n))) {
    return xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("u8-vec-set")) && (alen === 3n))) {
    return (
      al_truthy(xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt))
        ? xalU8ValSafeP(nth(2n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("u8-vec-find")) && (alen === 3n))) {
    return (
      al_truthy(xalU8ValSafeP(nth(1n, args), vt))
        ? xalVecStartSafeP(nth(0n, args), nth(2n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("f32-vec-make")) && (alen === 2n))) {
    return (
      al_truthy(xalVecLenArgSafeP(nth(0n, args), xalF32vecMaxLen(), vt))
        ? xalF32ValSafeP(nth(1n, args), vt)
        : null
    );
  } else if ((al_eq(op, sym("f32-vec-from-list")) && (alen === 1n))) {
    return xalVecFromListSafeP(sym("f32"), nth(0n, args), xalF32vecMaxLen(), vt);
  } else if ((al_eq(op, sym("f32-vec-ref")) && (alen === 2n))) {
    return xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("f32-vec-set")) && (alen === 3n))) {
    return (
      al_truthy(xalVecIdxSafeP(nth(0n, args), nth(1n, args), vt))
        ? xalF32ValSafeP(nth(2n, args), vt)
        : null
    );
  } else if (((al_eq(op, sym("f32-vec-add")) || al_eq(op, sym("f32-vec-dot"))) && (alen === 2n))) {
    return xalVecSameLenP(nth(0n, args), nth(1n, args), vt);
  } else if ((al_eq(op, sym("f32-vec-scale")) && (alen === 2n))) {
    return xalF32ValSafeP(nth(1n, args), vt);
  } else {
    return null;
  }
}

/** Alias delegating typed-vector safety checks to `xal-vec-safe-p`. */
export function xalI64vecSafeP(op: unknown, args: unknown, vt: unknown): unknown {
  return xalVecSafeP(op, args, vt);
}

/**
 * Typed Native Emitter (<name>_typed for pure scalar, struct & ADT functions)
 * Converts all declared parameter types of a function into internal kinds, failing if any parameter is untyped/opaque.
 */
export function xalTypedParamKinds(ptypes: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  if ((ptypes === null)) {
    return cons(true, reverse(acc));
  } else {
    const k = xalTypeKind(head(ptypes), smap, dmap);
    if ((k === null)) {
      return cons(null, null);
    } else {
      return xalTypedParamKinds(tail(ptypes), smap, dmap, cons(k, acc));
    }
  }
}

/** Zips generic type parameter names with instantiated kind arguments into a substitution map. */
export function xalMakeTpEnv(tps: unknown, ks: unknown, acc: unknown): unknown {
  if (((tps === null) || (ks === null))) {
    return acc;
  } else {
    return xalMakeTpEnv(tail(tps), tail(ks), mapPut(acc, head(tps), head(ks)));
  }
}

/** Resolves a list of field types under a generic type-parameter map into concrete internal kinds. */
export function xalFieldKindsListIn(ftypes: unknown, tpEnv: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  if ((ftypes === null)) {
    return reverse(acc);
  } else {
    return xalFieldKindsListIn(tail(ftypes), tpEnv, smap, dmap, cons(xalFieldTypeKindIn(head(ftypes), tpEnv, smap, dmap), acc));
  }
}

/** Monomorphic wrapper resolving a struct or variant's field types into internal kinds. */
export function xalFieldKindsList(ftypes: unknown, smap: unknown, dmap: unknown, acc: unknown): unknown {
  return xalFieldKindsListIn(ftypes, null, smap, dmap, acc);
}

/** Unifies parallel lists of generic field type templates and actual argument kinds to infer type parameters. */
export function xalUnifyTypelist(fts: unknown, aks: unknown, tps: unknown, tpEnv: unknown, smap: unknown, dmap: unknown): unknown {
  if (((fts === null) && (aks === null))) {
    return cons(true, tpEnv);
  } else if (((fts === null) || (aks === null))) {
    return cons(null, null);
  } else {
    return xalLetOk((r(xalUnifyTypeTerm(head(fts), head(aks), tps, tpEnv, smap, dmap)))(), xalUnifyTypelist(tail(fts), tail(aks), tps, r, smap, dmap));
  }
}

/** Unifies one generic type expression against an inferred argument kind, extending or checking `tp-env`. */
export function xalUnifyTypeTerm(ft: unknown, argK: unknown, tps: unknown, tpEnv: unknown, smap: unknown, dmap: unknown): unknown {
  if ((symbolp(ft) && (!(member(ft, tps) === null)))) {
    if (tpEnv.has(ft)) {
      if (al_equal(tpEnv.get(ft), argK)) {
        return cons(true, tpEnv);
      } else {
        return cons(null, null);
      }
    } else {
      return cons(true, mapPut(tpEnv, ft, argK));
    }
  } else if ((pairp(ft) && al_truthy(xalProperListP(ft)) && symbolp(head(ft)))) {
    const hs = stringDowncase(String(head(ft)));
    const fargs = tail(ft);
    if ((al_equal(hs, "list") && (xalProperListLen(fargs) === 1n) && al_truthy(xalListKindP(argK)))) {
      return xalUnifyTypeTerm(head(fargs), head(tail(argK)), tps, tpEnv, smap, dmap);
    } else if ((pairp(argK) &&
      (al_truthy(xalnTagP(argK, sym("data"))) || al_truthy(xalnTagP(argK, sym("struct")))) &&
      al_truthy(xalnTagP(ft, head(tail(argK)))) &&
      (xalProperListLen(fargs) === xalProperListLen(xalKindTargs(argK))))) {
      return xalUnifyTypelist(fargs, xalKindTargs(argK), tps, tpEnv, smap, dmap);
    } else {
      return cons(null, null);
    }
  } else {
    const fk = xalFieldTypeKindIn(ft, null, smap, dmap);
    if (al_equal(fk, argK)) {
      return cons(true, tpEnv);
    } else {
      return cons(null, null);
    }
  }
}

/** Materializes the ordered list of inferred type arguments once unification has bound every type parameter. */
export function xalResolveTargsFromMap(tps: unknown, tpEnv: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return cons(true, reverse(acc));
  } else if ((!tpEnv.has(head(tps)))) {
    return cons(null, null);
  } else {
    return xalResolveTargsFromMap(tail(tps), tpEnv, cons(tpEnv.get(head(tps)), acc));
  }
}

/**
 * Type-checks constructor arguments while unifying polymorphic type parameters left-to-right for typed emission
 * (an unvalidated argument unifies by its shape; generic payloads are read back as unvalidated).
 */
export function xalTypedInferCtorArgs(args: unknown, ftypes: unknown, tps: unknown, tpEnv: unknown, vt: unknown, tsigs: unknown, tenv: unknown, astrs: unknown): unknown {
  if (((args === null) && (ftypes === null))) {
    return cons(true, cons(tpEnv, reverse(astrs)));
  } else if (((args === null) || (ftypes === null))) {
    return cons(null, null);
  } else {
    const ft = head(ftypes);
    const ek = ((symbolp(ft) && al_truthy(member(ft, tps)) && tpEnv.has(ft)) ? tpEnv.get(ft) : null);
    const ar = xalTypedExpr(head(args), vt, tsigs, tenv, null, ek);
    if ((ar === null)) {
      return cons(null, null);
    } else {
      return xalLetOkOr(xalFailCons, (ur(xalUnifyTypeTerm(ft, xalStripUtd(head(ar)), tps, tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv))))(), xalTypedInferCtorArgs(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)));
    }
  }
}

/** Type-checks constructor arguments inside contract terms while unifying generic type parameters (by shape). */
export function xalContractInferCtorArgs(args: unknown, ftypes: unknown, tps: unknown, tpEnv: unknown, vt: unknown, tsigs: unknown, tenv: unknown, astrs: unknown): unknown {
  if (((args === null) && (ftypes === null))) {
    return cons(true, cons(tpEnv, reverse(astrs)));
  } else if (((args === null) || (ftypes === null))) {
    return cons(null, null);
  } else {
    const ft = head(ftypes);
    const ek = ((symbolp(ft) && al_truthy(member(ft, tps)) && tpEnv.has(ft)) ? tpEnv.get(ft) : null);
    const ar = xalContractTerm(head(args), vt, tsigs, tenv, ek);
    if ((ar === null)) {
      return cons(null, null);
    } else {
      return xalLetOkOr(xalFailCons, (ur(xalUnifyTypeTerm(ft, xalStripUtd(head(ar)), tps, tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv))))(), xalContractInferCtorArgs(tail(args), tail(ftypes), tps, ur, vt, tsigs, tenv, cons(tail(ar), astrs)));
    }
  }
}

/**
 * PROOF-1: the runtime never checks `bool` guards, so a bool-typed input (param, struct field,
 * data payload, list element) can hold ANY value; only its truthiness is meaningful.  Such values
 * get kind 'tbool (modelled as the Lean Bool "is truthy").  'tbool is accepted ONLY where a truth
 * test happens (if/cond/guard tests, and/or/not operands, contract props).  Every other use
 * (eq/equal, return, t/nil match patterns, stored results) fails the kind checks, i.e. fails closed.
 * Taints untrusted stored/input `bool` kinds into `'tbool` because the runtime does not enforce boolean tags.
 */
export function xalTaintKind(k: unknown): unknown {
  if (al_eq(k, sym("bool"))) {
    return sym("tbool");
  } else {
    return k;
  }
}

/** True for an unvalidated (utd . K) kind. */
export function xalUtdP(k: unknown): unknown {
  return (pairp(k) ? xalnTagP(k, sym("utd")) : null);
}

/** Strip a top-level unvalidated wrapper. */
export function xalStripUtd(k: unknown): unknown {
  if (al_truthy(xalUtdP(k))) {
    return tail(k);
  } else {
    return k;
  }
}

/** Kind of a value read from an unchecked position (`bool` keeps the truthiness-only 'tbool taint). */
export function xalUtdKind(k: unknown): unknown {
  if ((al_eq(k, sym("bool")) || al_eq(k, sym("tbool")))) {
    return sym("tbool");
  } else if (((k === null) || al_eq(k, sym("aval")) || al_truthy(xalUtdP(k)))) {
    return k;
  } else {
    return cons(sym("utd"), k);
  }
}

/** True for an unvalidated int. */
export function xalUtdIntP(k: unknown): unknown {
  return (al_truthy(xalUtdP(k)) ? al_eq(tail(k), sym("int")) : null);
}

/**
 * May a value of kind `actual` flow where `expected` is required at a re-validating boundary? Exact kinds, an
 * unvalidated value of the expected (non-bool) kind, or a truthiness-only bool where the receiver re-taints it.
 */
export function xalKindBoundaryOkP(actual: unknown, expected: unknown, allowTbool: unknown): unknown {
  return (
    al_equal(actual, expected)
      ? true
      : al_or(
        (
          al_truthy(xalUtdP(actual))
            ? (al_equal(tail(actual), expected) && al_bool((!(al_eq(expected, sym("bool"))))))
            : null
        ),
        () => (al_truthy(allowTbool) ? (al_eq(actual, sym("tbool")) && al_eq(expected, sym("bool"))) : null)
      )
  );
}

/** Join of two branch kinds at a control-flow merge: equal kinds, or K with (utd . K) -> (utd . K); nil otherwise. */
export function xalKindJoin(a: unknown, b: unknown): unknown {
  if (al_equal(a, b)) {
    return a;
  } else if ((al_truthy(xalUtdP(a)) && al_equal(tail(a), b))) {
    return a;
  } else if ((al_truthy(xalUtdP(b)) && al_equal(tail(b), a))) {
    return b;
  } else {
    return null;
  }
}

/**
 * Are two operand kinds admissible for an int arithmetic op or comparison? Both validated ints, or exactly one
 * unvalidated (non-fx only): the runtime raises "Expected integer" on a mixed int/float or non-number operand.
 */
export function xalIntOperandPairOkP(ka: unknown, kb: unknown, isFx: unknown): unknown {
  return (
    (al_eq(ka, sym("int")) && al_eq(kb, sym("int")))
      ? true
      : (
        (!al_truthy(isFx))
          ? al_or(
            (al_eq(ka, sym("int")) ? xalUtdIntP(kb) : null),
            () => (al_truthy(xalUtdIntP(ka)) ? al_eq(kb, sym("int")) : null)
          )
          : null
      )
  );
}

/**
 * Result kind of a non-fx int arithmetic op over operand kinds: a validated int when any operand is validated
 * (mixed int/float operands trap), else an unvalidated int (float + float does not trap).
 */
export function xalIntArithKind(ks: unknown): unknown {
  if ((member(sym("int"), ks) === null)) {
    return cons(sym("utd"), sym("int"));
  } else {
    return sym("int");
  }
}

/** Left fold of the opaque aUtdInt over translated operands (runtime evaluation order). */
export function xalUtdArithFold(aop: unknown, items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xalUtdArithFold(aop, tail(items), ("(aUtdInt " + xalLeanStr(aop) + " " + acc + " " + head(items) + ")"));
  }
}

/**
 * Lean term of an int arithmetic op over translated operands `rs` of kinds `ks`: exact Int arithmetic when any
 * operand is a validated int (a non-int operand traps there), else (F1) the opaque aUtdInt fold, since float op float
 * does not trap and an exact identity such as v - v = 0 would let a literal pattern or a proof see a wrong value.
 */
export function xalIntArithTerm(aop: unknown, ks: unknown, rs: unknown): unknown {
  if (al_truthy(xalUtdP(xalIntArithKind(ks)))) {
    return xalUtdArithFold(aop, tail(rs), head(rs));
  } else if ((al_equal(aop, "Int.fdiv") || al_equal(aop, "Int.fmod"))) {
    return ("(" + aop + " " + nth(0n, rs) + " " + nth(1n, rs) + ")");
  } else {
    return xalFoldInfix(aop, tail(rs), head(rs));
  }
}

/** Check that every operand kind is 'int or an unvalidated int. */
export function xalIntKindsLoop(ks: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((al_eq(head(ks), sym("int")) || al_truthy(xalUtdIntP(head(ks))))) {
    return xalIntKindsLoop(tail(ks));
  } else {
    return null;
  }
}

/** Checks whether a typed expression result carries either a trusted `'bool` or truthiness-only `'tbool` kind. */
export function xalBoolishP(r: unknown): unknown {
  return ((!(r === null)) ? al_or(xalnTagP(r, sym("bool")), () => xalnTagP(r, sym("tbool"))) : null);
}

/** Lists operators and typed user functions guaranteed to return canonical runtime booleans (`t`/`nil`). */
export function xalRealBoolHeadP(hd: unknown, tsigs: unknown): unknown {
  return (
    (al_bool((!(tsigs === null))) && al_bool(tsigs.has(hd))) ||
    al_bool((!(member(
      hd,
      [
        sym("eq"),
        sym("equal"),
        sym("not"),
        sym("null"),
        sym("pairp"),
        sym("and"),
        sym("or"),
        sym("if"),
        sym("cond"),
        sym("case"),
        sym("match"),
        sym("progn"),
        sym("with-arena"),
        sym("let"),
        sym("par-let"),
        sym("let*"),
        sym("->>"),
        sym("<"),
        sym("<="),
        sym(">"),
        sym(">="),
        sym("="),
        sym("fx<"),
        sym("fx<="),
        sym("fx>"),
        sym("fx>="),
        sym("fx=")
      ]
    ) === null)))
  );
}

/**
 * A bool-kind result of a call is only trusted (t/nil) for comparison/predicate/control forms and
 * calls to typed user functions; any other producer (accessor, list/vec getter, ...) is arbitrary.
 */
export function xalTaintResult(expr: unknown, tsigs: unknown, r: unknown): unknown {
  if (((!(r === null)) &&
    al_eq(head(r), sym("bool")) &&
    pairp(expr) &&
    symbolp(head(expr)) &&
    (!(al_truthy(xalRealBoolHeadP(head(expr), tsigs)))))) {
    return cons(sym("tbool"), tail(r));
  } else {
    return r;
  }
}

/** Tests whether every operand kind in a list is a trusted canonical `'bool` rather than `'tbool`. */
export function xalKindsAllRealP(ks: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (al_eq(head(ks), sym("bool"))) {
    return xalKindsAllRealP(tail(ks));
  } else {
    return null;
  }
}

/** Returns the last element of a non-empty list of operand kinds (used for `and` result typing). */
export function xalLastKind(ks: unknown): unknown {
  if ((tail(ks) === null)) {
    return head(ks);
  } else {
    return xalLastKind(tail(ks));
  }
}

/** and/or VALUE kind: (and ..) yields nil or its LAST operand; (or ..) yields its first truthy operand. */
export function xalAndorKind(hd: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return sym("bool");
  } else if (al_eq(hd, sym("and"))) {
    return xalLastKind(ks);
  } else if (al_truthy(xalKindsAllRealP(ks))) {
    return sym("bool");
  } else {
    return sym("tbool");
  }
}

/** Translates operands of `and`/`or` in typed mode, requiring every operand to be `'bool` or `'tbool`. */
export function xalTypedBoolOperands(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, ks: unknown, ss: unknown): unknown {
  if ((args === null)) {
    return cons(true, [reverse(ks), reverse(ss)]);
  } else {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
    if (al_truthy(xalBoolishP(r))) {
      return xalTypedBoolOperands(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss));
    } else {
      return cons(null, null);
    }
  }
}

/** Validates that every operand of a contract-level `and`/`or` is `'bool` or `'tbool`. */
export function xalContractBoolOperands(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, ks: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(ks));
  } else {
    const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("bool"));
    if (al_truthy(xalBoolishP(r))) {
      return xalContractBoolOperands(tail(args), vt, tsigs, tenv, cons(head(r), ks));
    } else {
      return cons(null, null);
    }
  }
}

/** Populates the initial `vt` map with parameter kinds (tainting `bool` -> `tbool` and marking `int` params fix61). */
export function xalTypedBindVars(params: unknown, kinds: unknown, vt: unknown, allowBig: unknown): unknown {
  if (((params === null) || (kinds === null))) {
    return vt;
  } else {
    const p = head(params);
    const k = xalTaintKind(head(kinds));
    const vt1 = mapPut(vt, p, k);
    const vt2 = ((al_eq(k, sym("int")) && (allowBig === null)) ? xalVtMarkFix(vt1, p) : vt1);
    return xalTypedBindVars(tail(params), tail(kinds), vt2, allowBig);
  }
}

/** Formats typed companion parameters as Lean `(__xal_var_x : LeanType)` binders. */
export function xalFmtTypedParamsLoop(params: unknown, kinds: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return xalJoin(reverse(acc), " ");
  } else {
    const tstr = xalKindLeanType(head(kinds));
    return xalFmtTypedParamsLoop(tail(params), tail(kinds), cons(("(" + xalLeanVar(head(params)) + " : " + tstr + ")"), acc));
  }
}

/** Maps integer arithmetic operators to Lean infix symbols or `Int.fdiv`/`Int.fmod` helpers. */
export function xalTypedArithOp(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return "+";
    }
    case sym("-"):
    {
      return "-";
    }
    case sym("*"):
    {
      return "*";
    }
    case sym("/"):
    {
      return "Int.fdiv";
    }
    case sym("mod"):
    {
      return "Int.fmod";
    }
    default:
    {
      return null;
    }
  }
}

/** Maps numeric and fixnum comparison operators to Lean comparison operators. */
export function xalTypedCmpOp(op: unknown): unknown {
  switch (op) {
    case sym("<"):
    {
      return "<";
    }
    case sym("fx<"):
    {
      return "<";
    }
    case sym("<="):
    {
      return "<=";
    }
    case sym("fx<="):
    {
      return "<=";
    }
    case sym(">"):
    {
      return ">";
    }
    case sym("fx>"):
    {
      return ">";
    }
    case sym(">="):
    {
      return ">=";
    }
    case sym("fx>="):
    {
      return ">=";
    }
    case sym("="):
    {
      return "=";
    }
    case sym("fx="):
    {
      return "=";
    }
    default:
    {
      return null;
    }
  }
}

/** Translates a list of expressions in typed mode, optionally enforcing a uniform expected kind. */
export function xalTypedExprList(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, expectedK);
    if (((r === null) || ((!(expectedK === null)) && (!(al_equal(head(r), expectedK)))))) {
      return cons(null, null);
    } else {
      return xalTypedExprList(tail(args), vt, tsigs, tenv, expectedK, cons(tail(r), acc));
    }
  }
}

/**
 * Translates int-operator operands in typed mode: each must be an int or an unvalidated int (the result kind is
 * xal-int-arith-kind of the returned kinds) -> (cons t (cons kinds lean-strs)) | (cons nil nil).
 */
export function xalIntArgsTyped(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, ks: unknown, ss: unknown): unknown {
  if ((args === null)) {
    return cons(true, cons(reverse(ks), reverse(ss)));
  } else {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("int"));
    if (((r === null) || (!(al_eq(head(r), sym("int")) || al_truthy(xalUtdIntP(head(r))))))) {
      return cons(null, null);
    } else {
      return xalIntArgsTyped(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss));
    }
  }
}

/**
 * Translates call arguments against a typed callee's parameter kinds: exact kinds, or an unvalidated value the
 * callee's entry guard (or a constructor's field check) re-validates (xal-kind-boundary-ok-p).
 */
export function xalTypedCallArgs(args: unknown, paramKinds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if (((args === null) && (paramKinds === null))) {
    return cons(true, reverse(acc));
  } else if (((args === null) || (paramKinds === null))) {
    return cons(null, null);
  } else {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, head(paramKinds));
    if (((r === null) || (!(al_truthy(xalKindBoundaryOkP(head(r), head(paramKinds), true)))))) {
      return cons(null, null);
    } else {
      return xalTypedCallArgs(tail(args), tail(paramKinds), vt, tsigs, tenv, cons(tail(r), acc));
    }
  }
}

/** Collects the set of symbols bound by a parallel `let` header so aliases do not capture shadowed names. */
export function xalCollectLetBoundSet(binds: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return acc;
  } else {
    const b = head(binds);
    if ((pairp(b) && (xalProperListLen(b) === 2n))) {
      const vs = (symbolp(head(b)) ? head(b) : ((pairp(head(b)) && symbolp(head(head(b)))) ? head(head(b)) : null));
      return xalCollectLetBoundSet(tail(binds), ((vs === null) ? acc : mapPut(acc, vs, true)));
    } else {
      return xalCollectLetBoundSet(tail(binds), acc);
    }
  }
}

/** Type-checks and translates `let`/`let*` bindings while propagating fix61, vector-length, and interval facts. */
export function xalTypedLetBindsIn(binds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, seqP: unknown, boundSet: unknown, pnames: unknown, vstrs: unknown, vtCur: unknown): unknown {
  if ((binds === null)) {
    return cons(true, [reverse(pnames), reverse(vstrs), vtCur]);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xalProperListLen(b) === 2n)) ? xalLetLhsParts(head(b)) : null);
    if ((!(lp === null))) {
      const vsym = head(lp);
      const vty = tail(lp);
      const ek = ((vty === null) ? null : xalTypeKind(vty, xalTenvSmap(tenv), xalTenvDmap(tenv)));
      if (((!(vty === null)) && (ek === null))) {
        return cons(null, null);
      } else {
        const evVt = (al_truthy(seqP) ? vtCur : vt);
        const r = xalTypedExpr(head(tail(b)), evVt, tsigs, tenv, null, ek);
        if (((r === null) || ((!(ek === null)) && (!(al_equal(head(r), ek)))))) {
          return cons(null, null);
        } else {
          const vt1 = xalVtPutVar(vtCur, vsym, head(r));
          const vt2a = (
            (al_truthy(xalnTagP(r, sym("int"))) && al_truthy(xalFix61ExprP(head(tail(b)), evVt)))
              ? xalVtMarkFix(vt1, vsym)
              : vt1
          );
          const vt2 = xalVtBindI64vecInfoIn(vt2a, vsym, head(tail(b)), evVt, boundSet);
          return xalTypedLetBindsIn(tail(binds), vt, tsigs, tenv, seqP, boundSet, cons(xalLeanVar(vsym), pnames), cons(tail(r), vstrs), vt2);
        }
      }
    } else {
      return cons(null, null);
    }
  }
}

/** Wrapper around `xal-typed-let-binds-in` computing the parallel bound-name set when not sequential. */
export function xalTypedLetBinds(binds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, seqP: unknown, pnames: unknown, vstrs: unknown, vtCur: unknown): unknown {
  const boundSet = (al_truthy(seqP) ? null : xalCollectLetBoundSet(binds, new Map()));
  return xalTypedLetBindsIn(binds, vt, tsigs, tenv, seqP, boundSet, pnames, vstrs, vtCur);
}

/** Emits sequential typed `let*` bindings as nested Lean `let` expressions. */
export function xalTypedLetStarEmit(pnames: unknown, vstrs: unknown, bstr: unknown): unknown {
  if ((pnames === null)) {
    return bstr;
  } else {
    return ("(let " + head(pnames) + " := " + head(vstrs) + "; " + xalTypedLetStarEmit(tail(pnames), tail(vstrs), bstr) + ")");
  }
}

/** Emits sequential typed `progn` expressions, discarding intermediate values with `let _ := ...;`. */
export function xalTypedProgn(exprs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if ((exprs === null)) {
    return null;
  } else if ((tail(exprs) === null)) {
    return xalTypedExpr(head(exprs), vt, tsigs, tenv, null, expectedK);
  } else {
    const r1 = xalTypedExpr(head(exprs), vt, tsigs, tenv, null, null);
    const r2 = xalTypedProgn(tail(exprs), vt, tsigs, tenv, expectedK);
    if (((r1 === null) || (r2 === null))) {
      return null;
    } else {
      return cons(head(r2), ("(let _ := " + tail(r1) + "; " + tail(r2) + ")"));
    }
  }
}

/** Recognizes an unshadowed `t` branch in typed `cond` as the unconditional fallback. */
export function xalTypedCondDefaultP(test: unknown, vt: unknown, tenv: unknown): unknown {
  return (al_eq(test, true) && al_bool((!vt.has(test))));
}

/** Translates typed `cond` into Lean dependent `if _h : ...` chains while propagating branch refinements. */
export function xalTypedCond(clauses: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if ((clauses === null)) {
    if (((!(expectedK === null)) && al_truthy(xalListKindP(expectedK)))) {
      return cons(expectedK, ("([] : " + xalKindLeanType(expectedK) + ")"));
    } else if (al_eq(expectedK, sym("bool"))) {
      return cons(sym("bool"), "false");
    } else {
      return null;
    }
  } else {
    const cl = head(clauses);
    if ((!(pairp(cl) && al_truthy(xalProperListP(cl))))) {
      return null;
    } else {
      const test = head(cl);
      const body = tail(cl);
      const isDefault = xalTypedCondDefaultP(test, vt, tenv);
      const vtThen = (al_truthy(isDefault) ? vt : xalVtAddNzFromPred(test, vt));
      const rb0 = (((body === null) && al_truthy(isDefault)) ? (((expectedK === null) || al_eq(expectedK, sym("bool"))) ? cons(sym("bool"), "true") : null) : ((body === null) ? xalTypedExpr(test, vt, tsigs, tenv, null, expectedK) : xalTypedProgn(body, vtThen, tsigs, tenv, expectedK)));
      if (al_truthy(isDefault)) {
        return rb0;
      } else {
        const rc = xalTypedExpr(test, vt, tsigs, tenv, true, sym("bool"));
        const vtElse = xalVtAddNzFromPred([sym("not"), test], vt);
        const expRest = ((!(expectedK === null)) ? expectedK : ((rb0 === null) ? null : head(rb0)));
        const rr = xalTypedCond(tail(clauses), vtElse, tsigs, tenv, expRest);
        const rb = (
          ((rb0 === null) && (!(rr === null)) && (expectedK === null))
            ? (
              (body === null)
                ? xalTypedExpr(test, vt, tsigs, tenv, null, head(rr))
                : xalTypedProgn(body, vtThen, tsigs, tenv, head(rr))
            )
            : rb0
        );
        if (((!(rc === null)) &&
          al_truthy(xalBoolishP(rc)) &&
          (!(rb === null)) &&
          (!(rr === null)) &&
          (!(xalKindJoin(head(rb), head(rr)) === null)))) {
          return cons(
            xalKindJoin(head(rb), head(rr)),
            ("(if _h : " + tail(rc) + " then " + tail(rb) + " else " + tail(rr) + ")")
          );
        } else {
          return null;
        }
      }
    }
  }
}

/** Translates one typed `case` datum literal against validated scalar scrutinee kind `sk` (`'int`, `'str`, or `'bool`). */
export function xalTypedCaseOneKey(k: unknown, svar: unknown, sk: unknown): unknown {
  if ((al_eq(sk, sym("int")) && numberp(k) && al_truthy(xalSafeConstForCmp(k, null)))) {
    return ("(" + svar + " = " + ((k < 0n) ? ("(" + String(k) + " : Int)") : ("(" + String(k) + " : Int)")) + ")");
  } else if ((al_eq(sk, sym("str")) && stringp(k))) {
    return ("(" + svar + " = " + xalLeanStr(k) + ")");
  } else if ((al_eq(sk, sym("bool")) && ((k === null) || al_eq(k, true)))) {
    return ("(" + svar + " = " + ((k === null) ? "false" : "true") + ")");
  } else {
    return null;
  }
}

/** Builds a Lean `∨`-disjunction matching `svar` against every datum in `ks` (or nil on type mismatch). */
export function xalTypedCaseKeysCond(ks: unknown, svar: unknown, sk: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    const xs = reverse(acc);
    if ((xs === null)) {
      return null;
    } else {
      return xalFoldInfix("∨", tail(xs), head(xs));
    }
  } else {
    const c = xalTypedCaseOneKey(head(ks), svar, sk);
    if ((c === null)) {
      return null;
    } else {
      return xalTypedCaseKeysCond(tail(ks), svar, sk, cons(c, acc));
    }
  }
}

/** Translates typed `case` clauses sequentially into Lean dependent `if _h : ...` chains with int refinements. */
export function xalTypedCaseClauses(clauses: unknown, svar: unknown, sref: unknown, sk: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if ((clauses === null)) {
    if (((!(expectedK === null)) && al_truthy(xalListKindP(expectedK)))) {
      return cons(expectedK, ("([] : " + xalKindLeanType(expectedK) + ")"));
    } else if (al_eq(expectedK, sym("bool"))) {
      return cons(sym("bool"), "false");
    } else {
      return null;
    }
  } else {
    const cl = head(clauses);
    const keys = head(cl);
    const body = tail(cl);
    if ((al_eq(keys, sym("else")) || al_eq(keys, true))) {
      return xalTypedProgn(body, vt, tsigs, tenv, expectedK);
    } else if ((keys === null)) {
      return xalTypedCaseClauses(tail(clauses), svar, sref, sk, vt, tsigs, tenv, expectedK);
    } else {
      const klist = ((pairp(keys) && al_truthy(xalProperListP(keys))) ? keys : [keys]);
      const cstr = xalTypedCaseKeysCond(klist, svar, sk, null);
      if ((cstr === null)) {
        return null;
      } else {
        const singleInt = (
          al_eq(sk, sym("int")) &&
          (symbolp(sref) && (al_bool((tail(klist) === null)) && numberp(head(klist))))
        );
        const vtThen = (al_truthy(singleInt) ? xalVtAddNzFromPred([sym("="), sref, head(klist)], vt) : vt);
        const vtElse = (
          al_truthy(singleInt)
            ? xalVtAddNzFromPred([sym("not"), [sym("="), sref, head(klist)]], vt)
            : vt
        );
        const rb0 = xalTypedProgn(body, vtThen, tsigs, tenv, expectedK);
        const expRest = ((!(expectedK === null)) ? expectedK : ((rb0 === null) ? null : head(rb0)));
        const rr = xalTypedCaseClauses(tail(clauses), svar, sref, sk, vtElse, tsigs, tenv, expRest);
        const rb = (
          ((rb0 === null) && (!(rr === null)) && (expectedK === null))
            ? xalTypedProgn(body, vtThen, tsigs, tenv, head(rr))
            : rb0
        );
        if (((!(rb === null)) && (!(rr === null)) && (!(xalKindJoin(head(rb), head(rr)) === null)))) {
          return cons(
            xalKindJoin(head(rb), head(rr)),
            ("(if _h : " + cstr + " then " + tail(rb) + " else " + tail(rr) + ")")
          );
        } else {
          return null;
        }
      }
    }
  }
}

/** Translates a typed `case` expression over a validated scalar scrutinee (`int`, `str`, or `bool`) into Lean. */
export function xalTypedCase(scrut: unknown, clauses: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if (((clauses === null) || (!(al_truthy(xalValidCaseClausesP(clauses, null)))))) {
    return null;
  } else {
    const rs = xalTypedExpr(scrut, vt, tsigs, tenv, null, null);
    if ((rs === null)) {
      return null;
    } else {
      const sk = head(rs);
      if ((!(al_eq(sk, sym("int")) || al_eq(sk, sym("str")) || al_eq(sk, sym("bool"))))) {
        return null;
      } else {
        const useLet = al_bool((!(symbolp(scrut) && vt.has(scrut))));
        const svar = (al_truthy(useLet) ? "__xal_tc" : tail(rs));
        const sref = (al_truthy(useLet) ? null : scrut);
        const res = xalTypedCaseClauses(clauses, svar, sref, sk, vt, tsigs, tenv, expectedK);
        if ((res === null)) {
          return null;
        } else if (al_truthy(useLet)) {
          return cons(head(res), ("(let __xal_tc := " + tail(rs) + "; " + tail(res) + ")"));
        } else {
          return res;
        }
      }
    }
  }
}

/** Checks whether every sub-pattern in a struct/constructor argument list is irrefutable. */
export function xalPatListIrrefutableP(pats: unknown, tenv: unknown): unknown {
  if ((pats === null)) {
    return true;
  } else if (al_truthy(xalPatIrrefutableP(head(pats), tenv))) {
    return xalPatListIrrefutableP(tail(pats), tenv);
  } else {
    return null;
  }
}

/**
 * Is a top-level match pattern a catch-all (`_`, `else`, `t`, or a variable binder rather than a nullary
 * constructor)? Used to fail closed on unvalidated ADT/struct scrutinees.
 */
export function xalPatCatchAllLikeP(pat: unknown, tenv: unknown): unknown {
  if ((al_eq(pat, sym("_")) || al_eq(pat, sym("else")) || al_eq(pat, true))) {
    return true;
  } else if ((symbolp(pat) && (!(pat === null)))) {
    const vmap = xalTenvVmap(tenv);
    return al_bool((!((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))));
  } else {
    return null;
  }
}

/** Determines whether a pattern always matches (wildcard, variable binder, or irrefutable single-ctor struct). */
export function xalPatIrrefutableP(pat: unknown, tenv: unknown): unknown {
  if (((pat === null) || al_eq(pat, true))) {
    return null;
  } else if (al_eq(pat, sym("_"))) {
    return true;
  } else if (symbolp(pat)) {
    const vmap = xalTenvVmap(tenv);
    if (((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
      return null;
    } else {
      return true;
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    const smap = xalTenvSmap(tenv);
    if (((!(smap === null)) && smap.has(head(pat)) && al_truthy(al_at(smap.get(head(pat)), 3n)))) {
      return xalPatListIrrefutableP(tail(pat), tenv);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Returns the ADT variant name exhaustively covered by a pattern whose sub-patterns are all irrefutable. */
export function xalPatTopCtorCovered(pat: unknown, tenv: unknown): unknown {
  const vmap = xalTenvVmap(tenv);
  if ((symbolp(pat) && (!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
    return al_at(vmap.get(pat), 1n);
  } else if ((pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    symbolp(head(pat)) &&
    (!(vmap === null)) &&
    vmap.has(head(pat)) &&
    al_truthy(xalPatListIrrefutableP(tail(pat), tenv)))) {
    return al_at(vmap.get(head(pat)), 1n);
  } else {
    return null;
  }
}

/** Checks whether a set of covered variant names includes every constructor of an ADT. */
export function xalAllVariantsCoveredP(vs: unknown, seenCtors: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if (seenCtors.has(al_at(head(vs), 0n))) {
    return xalAllVariantsCoveredP(tail(vs), seenCtors);
  } else {
    return null;
  }
}

/** Tests whether remaining match clauses contain an unguarded catch-all arm for exhaustiveness checking. */
export function xalClausesHaveFallbackP(clauses: unknown, tenv: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const fromOr = (vecp(item) ? al_at(item, 1n) : null);
    const sr = xalSplitMatchClause(cl);
    if (((!(al_at(sr, 0n) === null)) && (al_at(sr, 2n) === null))) {
      const p = al_at(sr, 1n);
      if (((!(al_truthy(fromOr) && al_truthy(xalPatOrLitTP(p)))) &&
        (al_truthy(xalPatIrrefutableP(p, tenv)) || (al_eq(p, true) && pairp(clauses))))) {
        return true;
      } else {
        return xalClausesHaveFallbackP(tail(clauses), tenv);
      }
    } else {
      return xalClausesHaveFallbackP(tail(clauses), tenv);
    }
  }
}

/** Collects all ADT constructor names exhaustively matched by unguarded arms in a clause list. */
export function xalClausesCollectTopCtors(clauses: unknown, tenv: unknown, m: unknown): unknown {
  if ((clauses === null)) {
    return m;
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const sr = xalSplitMatchClause(cl);
    if (((!(al_at(sr, 0n) === null)) && (al_at(sr, 2n) === null))) {
      const vn = xalPatTopCtorCovered(al_at(sr, 1n), tenv);
      return xalClausesCollectTopCtors(tail(clauses), tenv, ((vn === null) ? m : mapPut(m, vn, true)));
    } else {
      return xalClausesCollectTopCtors(tail(clauses), tenv, m);
    }
  }
}

/** Filters previously seen guarded-arm constructors to those not covered by any later unguarded arm. */
export function xalFilterMissingUnguarded(seen: unknown, remCtors: unknown, acc: unknown): unknown {
  if ((seen === null)) {
    return reverse(acc);
  } else {
    const item = head(seen);
    const vn = head(item);
    const cl = tail(item);
    return xalFilterMissingUnguarded(tail(seen), remCtors, (remCtors.has(vn) ? acc : cons(cl, acc)));
  }
}

/**
 * Translates constructor/struct pattern arguments into Lean patterns, parenthesizing nested applications. Field
 * binders are unvalidated (utd): `match` never checks payload or struct-pattern field types.
 */
export function xalTypedMatchSubpats(pats: unknown, ftypes: unknown, tpEnv: unknown, vt: unknown, tenv: unknown, acc: unknown): unknown {
  if (((pats === null) && (ftypes === null))) {
    return cons(true, [reverse(acc), vt]);
  } else if (((pats === null) || (ftypes === null))) {
    return cons(null, null);
  } else {
    const smap = xalTenvSmap(tenv);
    const dmap = xalTenvDmap(tenv);
    const fk = xalUtdKind(xalFieldTypeKindIn(head(ftypes), tpEnv, smap, dmap));
    return xalLetOkOr(xalFailCons, (pinfo(xalTypedMatchPat(head(pats), fk, vt, tenv, null, null)))(), (() => {
      const pstr = al_at(pinfo, 0n);
      const vt1 = al_at(pinfo, 1n);
      const seg = (al_truthy(xalStrContainsP(pstr, " ")) ? ("(" + pstr + ")") : pstr);
      return xalTypedMatchSubpats(tail(pats), tail(ftypes), tpEnv, vt1, tenv, cons(seg, acc));
    })());
  }
}

/**
 * Compiles a typed Alien `match` pattern into native Lean pattern syntax and extends `vt` with bound vars. An
 * unvalidated (utd) scrutinee is matched on its stripped kind while variable binders keep the utd kind.
 */
export function xalTypedMatchPat(pat: unknown, expectedK: unknown, vt: unknown, tenv: unknown, topP: unknown, isLast: unknown): unknown {
  return xalTypedMatchPatCore(pat, xalStripUtd(expectedK), expectedK, vt, tenv, topP, isLast);
}

/** Is `pat` a literal match pattern (number, string, t/nil or a quoted datum)? */
export function xalLiteralPatP(pat: unknown): unknown {
  return (
    (pat === null)
      ? true
      : (
        al_eq(pat, true)
          ? true
          : (
            numberp(pat)
              ? true
              : (stringp(pat) ? true : (pairp(pat) ? xalnTagP(pat, sym("quote")) : null))
          )
      )
  );
}

/**
 * Pattern compiler behind xal-typed-match-pat: `expected-k` drives the structural checks, `bind-k` is the kind a
 * variable pattern binds (the possibly-unvalidated scrutinee kind).
 */
export function xalTypedMatchPatCore(pat: unknown, expectedK: unknown, bindK: unknown, vt: unknown, tenv: unknown, topP: unknown, isLast: unknown): unknown {
  if ((al_truthy(topP) &&
    (al_eq(pat, sym("_")) ||
      (al_eq(pat, true) && pairp(expectedK) && al_truthy(xalnTagP(expectedK, sym("data"))))))) {
    return cons(true, ["_", vt]);
  } else if ((al_truthy(xalUtdP(bindK)) && al_truthy(xalLiteralPatP(pat)))) {
    return cons(null, null);
  } else if ((pat === null)) {
    if (al_equal(expectedK, sym("bool"))) {
      return cons(true, ["false", vt]);
    } else {
      return cons(null, null);
    }
  } else if (al_eq(pat, true)) {
    if (al_equal(expectedK, sym("bool"))) {
      return cons(true, ["true", vt]);
    } else {
      return cons(null, null);
    }
  } else if (numberp(pat)) {
    if (al_equal(expectedK, sym("int"))) {
      return cons(true, [xalLeanInt(pat), vt]);
    } else {
      return cons(null, null);
    }
  } else if (stringp(pat)) {
    if (al_equal(expectedK, sym("str"))) {
      return cons(true, [xalLeanStr(pat), vt]);
    } else {
      return cons(null, null);
    }
  } else if (symbolp(pat)) {
    const vmap = xalTenvVmap(tenv);
    if (al_eq(pat, sym("_"))) {
      return cons(true, ["_", vt]);
    } else if (((!(vmap === null)) &&
      vmap.has(pat) &&
      (al_at(vmap.get(pat), 2n) === null) &&
      pairp(expectedK) &&
      al_truthy(xalnTagP(expectedK, sym("data"))) &&
      al_eq(head(tail(expectedK)), al_at(vmap.get(pat), 0n)))) {
      const vi = vmap.get(pat);
      return cons(true, [("." + xalLeanVariantIdent(al_at(vi, 1n))), vt]);
    } else {
      return cons(true, [xalLeanVar(pat), xalVtPutVar(vt, pat, bindK)]);
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    const args = tail(pat);
    const vmap = xalTenvVmap(tenv);
    const smap = xalTenvSmap(tenv);
    if ((al_eq(hd, sym("quote")) && (xalProperListLen(args) === 1n))) {
      const q = head(args);
      if (((q === null) && al_equal(expectedK, sym("bool")))) {
        return cons(true, ["false", vt]);
      } else if ((al_eq(q, true) && al_equal(expectedK, sym("bool")))) {
        return cons(true, ["true", vt]);
      } else if ((numberp(q) && al_equal(expectedK, sym("int")))) {
        return cons(true, [xalLeanInt(q), vt]);
      } else if ((stringp(q) && al_equal(expectedK, sym("str")))) {
        return cons(true, [xalLeanStr(q), vt]);
      } else {
        return cons(null, null);
      }
    } else if (((!(vmap === null)) && vmap.has(hd))) {
      const vi = vmap.get(hd);
      const tname = al_at(vi, 0n);
      const vname = al_at(vi, 1n);
      const fields = al_at(vi, 2n);
      const ftypes = al_at(vi, 3n);
      const tps = al_at(vi, 4n);
      if ((!(pairp(expectedK) &&
        al_truthy(xalnTagP(expectedK, sym("data"))) &&
        al_eq(head(tail(expectedK)), tname) &&
        (xalProperListLen(args) === xalProperListLen(fields))))) {
        return cons(null, null);
      } else {
        const tpEnv = xalMakeTpEnv(tps, xalKindTargs(expectedK), new Map());
        return xalLetOkOr(xalFailCons, (sinfo(xalTypedMatchSubpats(args, ftypes, tpEnv, vt, tenv, null)))(), (() => {
          const pstrs = al_at(sinfo, 0n);
          const vt1 = al_at(sinfo, 1n);
          const vn = xalLeanVariantIdent(vname);
          const pstr = ((pstrs === null) ? ("." + vn) : ("." + vn + " " + xalJoin(pstrs, " ")));
          return cons(true, [pstr, vt1]);
        })());
      }
    } else if ((al_truthy(xalUtdP(bindK)) && (!(smap === null)) && smap.has(hd))) {
      return cons(null, null);
    } else if (((!(smap === null)) && smap.has(hd) && al_truthy(al_at(smap.get(hd), 3n)))) {
      const srec = smap.get(hd);
      const fields = al_at(srec, 1n);
      const ftypes = al_at(srec, 2n);
      const tps = al_at(srec, 4n);
      if ((!(pairp(expectedK) &&
        al_truthy(xalnTagP(expectedK, sym("struct"))) &&
        al_eq(head(tail(expectedK)), hd) &&
        (xalProperListLen(args) === xalProperListLen(fields))))) {
        return cons(null, null);
      } else {
        const tpEnv = xalMakeTpEnv(tps, xalKindTargs(expectedK), new Map());
        return xalLetOkOr(xalFailCons, (sinfo(xalTypedMatchSubpats(args, ftypes, tpEnv, vt, tenv, null)))(), (() => {
          const pstrs = al_at(sinfo, 0n);
          const vt1 = al_at(sinfo, 1n);
          return cons(true, [("⟨" + xalJoin(pstrs, ", ") + "⟩"), vt1]);
        })());
      }
    } else {
      return cons(null, null);
    }
  } else {
    return cons(null, null);
  }
}

/** Classifies a literal boolean pattern (`t`, `nil`, `'t`, `'nil`) for match exhaustiveness tracking. */
export function xalPatBoolLit(pat: unknown): unknown {
  if ((pat === null)) {
    return sym("bool_false");
  } else if (al_eq(pat, true)) {
    return sym("bool_true");
  } else if ((pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    al_truthy(xalnTagP(pat, sym("quote"))) &&
    (xalProperListLen(pat) === 2n))) {
    const q = head(tail(pat));
    if ((q === null)) {
      return sym("bool_false");
    } else if (al_eq(q, true)) {
      return sym("bool_true");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verifies that a typed `match` exhaustively covers its scrutinee (via wildcard, both bools, or all ADT variants). */
export function xalMatchCovCompleteP(sk: unknown, seenCtors: unknown, covWild: unknown, tenv: unknown): unknown {
  if (al_truthy(covWild)) {
    return true;
  } else if (al_eq(sk, sym("bool"))) {
    return (al_bool(seenCtors.has(sym("bool_true"))) && al_bool(seenCtors.has(sym("bool_false"))));
  } else if ((pairp(sk) && al_truthy(xalnTagP(sk, sym("data"))))) {
    const drec = xalTenvDmap(tenv).get(head(tail(sk)));
    return ((!(drec === null)) ? xalAllVariantsCoveredP(al_at(drec, 1n), seenCtors) : null);
  } else {
    return null;
  }
}

/** True iff pattern `p` is catch-all-like (including inside `(or ...)` alternatives) for V-05 nested-payload checks. */
export function xalPatWildOrP(p: unknown, tenv: unknown): unknown {
  if (al_truthy(xalPatCatchAllLikeP(p, tenv))) {
    return true;
  } else if ((pairp(p) && al_truthy(xalProperListP(p)) && al_truthy(xalnTagP(p, sym("or"))))) {
    return xalPatsAnyWildOrP(tail(p), tenv);
  } else {
    return null;
  }
}

/** True iff any pattern in `ps` satisfies `xal-pat-wild-or-p`. */
export function xalPatsAnyWildOrP(ps: unknown, tenv: unknown): unknown {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xalPatWildOrP(head(ps), tenv))) {
    return true;
  } else {
    return xalPatsAnyWildOrP(tail(ps), tenv);
  }
}

/** True iff pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`). */
export function xalPatCtorRefutP(p: unknown, tenv: unknown): unknown {
  const vmap = xalTenvVmap(tenv);
  const smap = xalTenvSmap(tenv);
  if ((symbolp(p) &&
    (!(p === null)) &&
    (!(vmap === null)) &&
    vmap.has(p) &&
    (al_at(vmap.get(p), 2n) === null))) {
    return true;
  } else if ((pairp(p) && al_truthy(xalProperListP(p)) && al_truthy(xalnTagP(p, sym("or"))))) {
    return xalPatsAnyCtorRefutP(tail(p), tenv);
  } else if ((pairp(p) &&
    al_truthy(xalProperListP(p)) &&
    symbolp(head(p)) &&
    (((!(vmap === null)) && vmap.has(head(p))) || ((!(smap === null)) && smap.has(head(p)))))) {
    return true;
  } else {
    return null;
  }
}

/** True iff any pattern in `ps` is a refutable ADT/struct constructor pattern. */
export function xalPatsAnyCtorRefutP(ps: unknown, tenv: unknown): unknown {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xalPatCtorRefutP(head(ps), tenv))) {
    return true;
  } else {
    return xalPatsAnyCtorRefutP(tail(ps), tenv);
  }
}

/** Pre-scan nested constructor sub-patterns inside `pat`, threading `marks` left-to-right across `(or ...)` alternatives. */
export function xalPrescanNestedPat(pat: unknown, tenv: unknown, marks: unknown): unknown {
  const vmap = xalTenvVmap(tenv);
  const smap = xalTenvSmap(tenv);
  if ((pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    symbolp(head(pat)) &&
    (((!(vmap === null)) && vmap.has(head(pat))) || ((!(smap === null)) && smap.has(head(pat)))))) {
    return xalPrescanCtorArgs(String(head(pat)), tail(pat), 0n, tenv, marks);
  } else {
    return cons(true, marks);
  }
}

/** Pre-scan one constructor argument at key `k = "ctor:idx"`, walking nested `(or ...)` alternatives sequentially. */
export function xalPrescanCtorArg(k: unknown, a: unknown, tenv: unknown, marks: unknown): unknown {
  if ((pairp(a) && al_truthy(xalProperListP(a)) && al_truthy(xalnTagP(a, sym("or"))))) {
    return xalPrescanArgOr(k, tail(a), tenv, marks);
  } else if ((marks.has(k) && al_truthy(xalPatWildOrP(a, tenv)))) {
    return cons(null, true);
  } else {
    const r = xalPrescanNestedPat(a, tenv, marks);
    if ((head(r) === null)) {
      return r;
    } else {
      return cons(true, (al_truthy(xalPatCtorRefutP(a, tenv)) ? mapPut(tail(r), k, true) : tail(r)));
    }
  }
}

/** Walk alternatives of a nested `(or ...)` inside a constructor argument, updating `marks` after each alternative. */
export function xalPrescanArgOr(k: unknown, alts: unknown, tenv: unknown, marks: unknown): unknown {
  if ((!pairp(alts))) {
    return cons(true, marks);
  } else {
    const r = xalPrescanCtorArg(k, head(alts), tenv, marks);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalPrescanArgOr(k, tail(alts), tenv, tail(r));
    }
  }
}

/** Walk constructor sub-patterns `args` left-to-right, rejecting marked catch-alls and updating `marks`. */
export function xalPrescanCtorArgs(cname: unknown, args: unknown, idx: unknown, tenv: unknown, marks: unknown): unknown {
  if ((!pairp(args))) {
    return cons(true, marks);
  } else {
    const k = (cname + (":" + String(idx)));
    const r = xalPrescanCtorArg(k, head(args), tenv, marks);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalPrescanCtorArgs(cname, tail(args), al_wrap((idx + 1n)), tenv, tail(r));
    }
  }
}

/** Pre-scan one top-level clause pattern, threading `marks` sequentially across top-level `(or ...)` alternatives. */
export function xalPrescanTopPat(pat: unknown, tenv: unknown, marks: unknown): unknown {
  if ((pairp(pat) && al_truthy(xalProperListP(pat)) && al_truthy(xalnTagP(pat, sym("or"))))) {
    return xalPrescanTopOr(tail(pat), tenv, marks);
  } else if (((al_len(marks) > 0n) && al_truthy(xalPatWildOrP(pat, tenv)))) {
    return cons(null, true);
  } else {
    return xalPrescanNestedPat(pat, tenv, marks);
  }
}

/** Walk top-level `(or ...)` alternatives sequentially so later catch-alls after refutable patterns fail closed. */
export function xalPrescanTopOr(alts: unknown, tenv: unknown, marks: unknown): unknown {
  if ((!pairp(alts))) {
    return cons(true, marks);
  } else {
    const r = xalPrescanTopPat(head(alts), tenv, marks);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalPrescanTopOr(tail(alts), tenv, tail(r));
    }
  }
}

/**
 * Return t iff a match clause list has a catch-all arm (outer, nested, or later inside an `(or ...)`) after a refutable
 * nested ADT/struct pattern over an unvalidated payload, which forged payloads can reach at runtime contrary to Lean.
 */
export function xalMatchHasUnsafeNestedCatchallP(clauses: unknown, tenv: unknown, marks: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const sr = xalSplitMatchClause(cl);
    if (((al_at(sr, 0n) === null) || (al_at(sr, 4n) === null))) {
      return null;
    } else {
      const r = xalPrescanTopPat(al_at(sr, 1n), tenv, marks);
      if ((head(r) === null)) {
        return true;
      } else {
        return xalMatchHasUnsafeNestedCatchallP(tail(clauses), tenv, tail(r));
      }
    }
  }
}

/** Resolve each constructor field type list under `tp-env` for eta-retyping compatibility checks. */
export function xalEtaFieldKinds(ftypes: unknown, tpEnv: unknown, tenv: unknown, acc: unknown): unknown {
  if ((ftypes === null)) {
    return cons(true, reverse(acc));
  } else {
    const fk = xalFieldTypeKindIn(head(ftypes), tpEnv, xalTenvSmap(tenv), xalTenvDmap(tenv));
    if ((fk === null)) {
      return cons(null, null);
    } else {
      return xalEtaFieldKinds(tail(ftypes), tpEnv, tenv, cons(fk, acc));
    }
  }
}

/**
 * Check that every constructor sub-pattern is `_` or a variable symbol (no nested constructors/literals), returning
 * Lean binder identifiers (generating `__xal_rc<idx>` for `_`).
 */
export function xalEtaFlatBinders(args: unknown, idx: unknown, vmap: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else {
    const a = head(args);
    if (al_eq(a, sym("_"))) {
      return xalEtaFlatBinders(tail(args), al_wrap((idx + 1n)), vmap, cons(("__xal_rc" + String(idx)), acc));
    } else if ((symbolp(a) &&
      (!(a === null)) &&
      (!(al_eq(a, true))) &&
      (!((!(vmap === null)) && vmap.has(a) && (al_at(vmap.get(a), 2n) === null))))) {
      return xalEtaFlatBinders(tail(args), al_wrap((idx + 1n)), vmap, cons(xalLeanVar(a), acc));
    } else {
      return cons(null, null);
    }
  }
}

/**
 * When a type-changing ADT match arm `((C p1..pk) scrut)` returns the scrutinee directly (e.g. hygienic `let-result`
 * / `let-some`) and `C`'s field types are identical under both `bk` and `ret-k`, emit the eta-equivalent Lean
 * constructor arm `(cons pstr bstr)` (`| .C b0.. => (D.C b0.. : D T1..Tn)`) so Lean 4 typechecks the retyping.
 */
export function xalTypedMatchCtorEta(pat: unknown, body: unknown, origScrut: unknown, bk: unknown, retK: unknown, tenv: unknown): unknown {
  if ((!(pairp(bk) &&
    al_truthy(xalnTagP(bk, sym("data"))) &&
    pairp(retK) &&
    al_truthy(xalnTagP(retK, sym("data"))) &&
    al_eq(head(tail(bk)), head(tail(retK))) &&
    (!(al_equal(bk, retK))) &&
    pairp(body) &&
    (tail(body) === null) &&
    symbolp(head(body)) &&
    symbolp(origScrut) &&
    al_eq(head(body), origScrut) &&
    (member(origScrut, xalCollectPatVars(pat, xalTenvVmap(tenv), null)) === null)))) {
    return null;
  } else {
    const vmap = xalTenvVmap(tenv);
    const hd = ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat))) ? head(pat) : ((symbolp(pat) && (!(pat === null))) ? pat : null));
    const args = (pairp(pat) ? tail(pat) : null);
    if (((hd === null) || (vmap === null) || (!vmap.has(hd)))) {
      return null;
    } else {
      const vi = vmap.get(hd);
      const tname = al_at(vi, 0n);
      const vname = al_at(vi, 1n);
      const fields = al_at(vi, 2n);
      const ftypes = al_at(vi, 3n);
      const tps = al_at(vi, 4n);
      if ((!(al_eq(tname, head(tail(bk))) && (xalProperListLen(args) === xalProperListLen(fields))))) {
        return null;
      } else {
        const tpB = xalMakeTpEnv(tps, xalKindTargs(bk), new Map());
        const tpR = xalMakeTpEnv(tps, xalKindTargs(retK), new Map());
        const fkb = xalEtaFieldKinds(ftypes, tpB, tenv, null);
        const fkr = xalEtaFieldKinds(ftypes, tpR, tenv, null);
        const bnds = xalEtaFlatBinders(args, 0n, vmap, null);
        if ((!(al_truthy(head(fkb)) &&
          al_truthy(head(fkr)) &&
          al_equal(tail(fkb), tail(fkr)) &&
          al_truthy(head(bnds))))) {
          return null;
        } else {
          const vn = xalLeanVariantIdent(vname);
          const tn = xalLeanTypeIdent(tname);
          const cname = (tn + "." + vn);
          const bs = tail(bnds);
          const pstr = ((bs === null) ? ("." + vn) : ("." + vn + " " + xalJoin(bs, " ")));
          const app = ((bs === null) ? cname : (cname + " " + xalJoin(bs, " ")));
          const bstr = ("(" + app + " : " + xalKindLeanType(retK) + ")");
          return cons(pstr, bstr);
        }
      }
    }
  }
}

/** Inserts every symbol in a list into a map for O(1) binder-shadowing checks. */
export function xalSymsToMap(syms: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    return xalSymsToMap(tail(syms), mapPut(acc, head(syms), true));
  }
}

/** Iteratively tests whether any expression in a worklist mentions a symbol present in `sym-set`. */
export function xalExprMentionsAnySymWork(work: unknown, symSet: unknown): unknown {
  if ((work === null)) {
    return null;
  } else {
    const cur = head(work);
    const rem = tail(work);
    if (symbolp(cur)) {
      if (symSet.has(cur)) {
        return true;
      } else {
        return xalExprMentionsAnySymWork(rem, symSet);
      }
    } else if (pairp(cur)) {
      return xalExprMentionsAnySymWork(cons(head(cur), cons(tail(cur), rem)), symSet);
    } else {
      return xalExprMentionsAnySymWork(rem, symSet);
    }
  }
}

/** Tests whether any clause in a tagged `match` clause list carries a `:when` guard. */
export function xalMatchClausesHaveGuardP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const sr = xalSplitMatchClause(cl);
    if (((!(al_at(sr, 0n) === null)) && (!(al_at(sr, 2n) === null)))) {
      return true;
    } else {
      return xalMatchClausesHaveGuardP(tail(clauses));
    }
  }
}

/** Tests whether any clause pattern in a tagged `match` clause list binds `sym` (shadowing a symbol scrutinee). */
export function xalMatchClausesBindSymP(clauses: unknown, sym_2: unknown, vmap: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const sr = xalSplitMatchClause(cl);
    if (((!(al_at(sr, 0n) === null)) &&
      (!(member(sym_2, xalCollectPatVars(al_at(sr, 1n), vmap, null)) === null)))) {
      return true;
    } else {
      return xalMatchClausesBindSymP(tail(clauses), sym_2, vmap);
    }
  }
}

/** Repeats pattern `x` `n` times for Maranget wildcard specialization rows. */
export function xalRepeatPat(n: unknown, x: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalRepeatPat(al_wrap((n - 1n)), x, cons(x, acc));
  }
}

/** Extracts the first pattern of every matrix row. */
export function xalMapCarPats(rows: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    return xalMapCarPats(tail(rows), cons(head(head(rows)), acc));
  }
}

/** Finds the first ADT type referenced in a column of patterns. */
export function xalFirstAdtInPats(pats: unknown, vmap: unknown): unknown {
  if ((pats === null)) {
    return null;
  } else {
    const a = xalPatAdtType(head(pats), vmap);
    if ((!(a === null))) {
      return a;
    } else {
      return xalFirstAdtInPats(tail(pats), vmap);
    }
  }
}

/** Checks whether any row in a pattern matrix has exclusively irrefutable field patterns. */
export function xalAnyAllIrrefRowP(rows: unknown, tenv: unknown): unknown {
  if ((rows === null)) {
    return null;
  } else if (al_truthy(xalPatListIrrefutableP(head(rows), tenv))) {
    return true;
  } else {
    return xalAnyAllIrrefRowP(tail(rows), tenv);
  }
}

/** Specializes a pattern matrix on column-0 ADT constructor `vn` of arity `nf`. */
export function xalSpecRowsCtor(vn: unknown, nf: unknown, rows: unknown, tenv: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    const p0 = head(row);
    const rest = tail(row);
    if (((nf === 0n) && al_eq(p0, vn))) {
      return xalSpecRowsCtor(vn, nf, tail(rows), tenv, cons(rest, acc));
    } else if ((pairp(p0) && al_eq(head(p0), vn) && (xalProperListLen(tail(p0)) === nf))) {
      return xalSpecRowsCtor(vn, nf, tail(rows), tenv, cons(xalAppendFast(tail(p0), rest), acc));
    } else if (al_truthy(xalPatIrrefutableP(p0, tenv))) {
      return xalSpecRowsCtor(vn, nf, tail(rows), tenv, cons(xalAppendFast(xalRepeatPat(nf, sym("_"), null), rest), acc));
    } else {
      return xalSpecRowsCtor(vn, nf, tail(rows), tenv, acc);
    }
  }
}

/** Filters matrix rows to those with an irrefutable column-0 pattern, dropping column 0. */
export function xalFilterIrrefCol0(rows: unknown, tenv: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const row = head(rows);
    if (al_truthy(xalPatIrrefutableP(head(row), tenv))) {
      return xalFilterIrrefCol0(tail(rows), tenv, cons(tail(row), acc));
    } else {
      return xalFilterIrrefCol0(tail(rows), tenv, acc);
    }
  }
}

/** Verifies that every variant of an ADT has an exhaustive specialized pattern matrix. */
export function xalAllVariantsRowsCovP(vlist: unknown, rows: unknown, tenv: unknown, depth: unknown): unknown {
  if ((vlist === null)) {
    return true;
  } else {
    const v = head(vlist);
    const vn = al_at(v, 0n);
    const nf = xalProperListLen(al_at(v, 1n));
    const srows = xalSpecRowsCtor(vn, nf, rows, tenv, null);
    if (al_truthy(xalSubpatRowsExhaustiveP(srows, tenv, al_wrap((depth + 1n))))) {
      return xalAllVariantsRowsCovP(tail(vlist), rows, tenv, depth);
    } else {
      return null;
    }
  }
}

/** Recursively checks whether a multi-column pattern matrix is exhaustive over nested ADTs (depth capped at 12). */
export function xalSubpatRowsExhaustiveP(rows: unknown, tenv: unknown, depth: unknown): unknown {
  if (((depth > 12n) || (rows === null))) {
    return null;
  } else if ((head(rows) === null)) {
    return true;
  } else if (al_truthy(xalAnyAllIrrefRowP(rows, tenv))) {
    return true;
  } else {
    const col0 = xalMapCarPats(rows, null);
    const dname = xalFirstAdtInPats(col0, xalTenvVmap(tenv));
    const dmap = xalTenvDmap(tenv);
    if (((!(dname === null)) && (!(dmap === null)) && dmap.has(dname))) {
      return xalAllVariantsRowsCovP(al_at(dmap.get(dname), 1n), rows, tenv, depth);
    } else {
      return xalSubpatRowsExhaustiveP(xalFilterIrrefCol0(rows, tenv, null), tenv, al_wrap((depth + 1n)));
    }
  }
}

/** Wraps a list of single-column patterns into 1-column matrix rows for `xal-subpat-rows-exhaustive-p`. */
export function xalPatsToRows(pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return reverse(acc);
  } else {
    return xalPatsToRows(tail(pats), cons([head(pats)], acc));
  }
}

/** Returns t iff a list of unguarded patterns exhausts ADT `dname` via nested constructor specialization. */
export function xalAdtPatsExhaustiveP(dname: unknown, pats: unknown, tenv: unknown): unknown {
  const dmap = xalTenvDmap(tenv);
  return (
    (!(dname === null))
      ? (
        (!(dmap === null))
          ? (
            dmap.has(dname)
              ? xalAllVariantsRowsCovP(al_at(dmap.get(dname), 1n), xalPatsToRows(pats, null), tenv, 0n)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Wraps any preceding unguarded arms `acc` around a guarded tail expression `gexpr`, omitting `| _ =>` when `acc`
 * already covers every value of `bk`.
 */
export function xalTypedMatchWrapAcc(acc: unknown, scrutStr: unknown, bk: unknown, synCtors: unknown, synWild: unknown, tenv: unknown, gexpr: unknown): unknown {
  if ((acc === null)) {
    return gexpr;
  } else if (al_truthy(xalMatchCovCompleteP(bk, synCtors, synWild, tenv))) {
    return ("(match " + scrutStr + " with " + xalJoin(reverse(acc), " ") + ")");
  } else {
    return ("(match " + scrutStr + " with " + xalJoin(reverse(cons(("| _ => " + gexpr), acc)), " ") + ")");
  }
}

/**
 * Lowers the pattern alternatives of a guarded `(or ...)` clause into nested Lean `match` arms whose guard-failure
 * and pattern-exhaustion paths both invoke hoisted `__xal_fall ()`.
 */
export function xalTypedMatchGuardAlts(alts: unknown, fromOr: unknown, guard: unknown, body: unknown, scrutStr: unknown, sk: unknown, bk: unknown, vt: unknown, tsigs: unknown, tenv: unknown, retK: unknown): unknown {
  if ((alts === null)) {
    if ((retK === null)) {
      return cons(null, null);
    } else {
      return cons(retK, "__xal_fall ()");
    }
  } else {
    const pat = head(alts);
    const isOrTElse = (al_truthy(fromOr) ? xalPatOrLitTP(pat) : null);
    if (((al_truthy(isOrTElse) && pairp(bk) && al_truthy(xalnTagP(bk, sym("data")))) ||
      (al_truthy(xalUtdP(sk)) &&
        pairp(bk) &&
        (al_truthy(xalnTagP(bk, sym("data"))) || al_truthy(xalnTagP(bk, sym("struct")))) &&
        al_truthy(xalPatCatchAllLikeP(pat, tenv))))) {
      return cons(null, null);
    } else {
      return xalLetOkOr(xalFailCons, (pinfo(xalTypedMatchPat(pat, sk, vt, tenv, al_bool((!al_truthy(fromOr))), null)))(), (() => {
        const pstr = al_at(pinfo, 0n);
        const vt1 = al_at(pinfo, 1n);
        const irref = (al_truthy(isOrTElse) ? null : xalPatIrrefutableP(pat, tenv));
        const gr = xalTypedExpr(guard, vt1, tsigs, tenv, true, sym("bool"));
        const vtBody = xalVtAddNzFromPred(guard, vt1);
        const br = xalTypedProgn(body, vtBody, tsigs, tenv, retK);
        const jk = ((br === null) ? null : ((retK === null) ? head(br) : xalKindJoin(retK, head(br))));
        if (((!al_truthy(xalBoolishP(gr))) || (jk === null))) {
          return cons(null, null);
        } else {
          const cv = (al_eq(bk, sym("bool")) ? xalPatBoolLit(pat) : ((al_eq(pat, true) && pairp(bk) && al_eq(head(bk), sym("data"))) ? null : xalPatTopCtorCovered(pat, tenv)));
          const isWildSyn = (
            al_truthy(irref)
              ? irref
              : (
                al_bool((!al_truthy(fromOr))) &&
                (al_eq(pat, true) && (pairp(bk) && al_eq(head(bk), sym("data"))))
              )
          );
          const singleCov = xalMatchCovCompleteP(bk, ((cv === null) ? new Map() : mapPut(new Map(), cv, true)), isWildSyn, tenv);
          const garm = ("| " + pstr + " => (if _h_wg : " + tail(gr) + " then " + tail(br) + " else __xal_fall ())");
          const restR = xalTypedMatchGuardAlts(tail(alts), fromOr, guard, body, scrutStr, sk, bk, vt, tsigs, tenv, jk);
          if ((head(restR) === null)) {
            return cons(null, null);
          } else if (al_truthy(singleCov)) {
            return cons(head(restR), ("(match " + scrutStr + " with " + garm + ")"));
          } else {
            return cons(head(restR), ("(match " + scrutStr + " with " + garm + " | _ => " + tail(restR) + ")"));
          }
        }
      })());
    }
  }
}

/**
 * Lowers the clauses a failed guarded arm continues with into an exhaustive Lean expression; for an ADT scrutinee
 * without a fallback, earlier unguarded constructor arms they miss are re-added so the nested match stays exhaustive.
 */
export function xalTypedMatchRemExpr(rem0: unknown, bk: unknown, seenUng: unknown, scrutStr: unknown, origScrut: unknown, sk: unknown, vt: unknown, tsigs: unknown, tenv: unknown, rk: unknown): unknown {
  const remCls = (
    (pairp(bk) &&
      al_eq(head(bk), sym("data")) &&
      (!(al_truthy(xalClausesHaveFallbackP(rem0, tenv)))))
      ? (() => {
        const rct = xalClausesCollectTopCtors(rem0, tenv, new Map());
        return xalAppendFast(xalFilterMissingUnguarded(reverse(seenUng), rct, null), rem0);
      })()
      : rem0
  );
  return xalTypedMatchClausesWith(remCls, scrutStr, origScrut, sk, vt, tsigs, tenv, rk, null, new Map(), null, null, new Map(), null, null);
}

/**
 * Lowers typed `match` clauses (including `:when` guards and `or` patterns) into an exhaustive Lean expression,
 * hoisting guarded-arm continuations outside pattern binders so failed guards never read shadowed variables.
 */
export function xalTypedMatchClausesWith(clauses: unknown, scrutStr: unknown, origScrut: unknown, sk: unknown, vt: unknown, tsigs: unknown, tenv: unknown, retK: unknown, acc: unknown, seenCtors: unknown, seenUng: unknown, covWild: unknown, synCtors: unknown, synWild: unknown, ungPats: unknown): unknown {
  const bk = xalStripUtd(sk);
  if ((clauses === null)) {
    const covOk = al_or(
      xalMatchCovCompleteP(bk, seenCtors, covWild, tenv),
      () => (
        pairp(bk)
          ? (
            al_truthy(xalnTagP(bk, sym("data")))
              ? xalAdtPatsExhaustiveP(head(tail(bk)), reverse(ungPats), tenv)
              : null
          )
          : null
      )
    );
    if (((retK === null) || (!al_truthy(covOk)))) {
      return cons(null, null);
    } else {
      return cons(retK, ("(match " + scrutStr + " with " + xalJoin(reverse(acc), " ") + ")"));
    }
  } else {
    const item = head(clauses);
    const cl = (vecp(item) ? al_at(item, 0n) : item);
    const fromOr = (vecp(item) ? al_at(item, 1n) : null);
    const isLast = al_bool((tail(clauses) === null));
    const sr = xalSplitMatchClause(cl);
    if (((al_at(sr, 0n) === null) || (al_at(sr, 4n) === null))) {
      return cons(null, null);
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body = al_at(sr, 4n);
      const topOr = (pairp(pat) ? (al_truthy(xalProperListP(pat)) ? xalnTagP(pat, sym("or")) : null) : null);
      const nestedOr = ((!al_truthy(topOr)) ? xalPatHasOrP(pat) : null);
      const isOrPat = (al_truthy(topOr) ? topOr : nestedOr);
      if ((al_truthy(isOrPat) && (hasg === null))) {
        const alts = (al_truthy(topOr) ? tail(pat) : xalDistPatOr(pat, 64n));
        if ((alts === null)) {
          return cons(null, null);
        } else {
          return xalTypedMatchClausesWith(xalMatchExpandOrTaggedRev(reverse(alts), tail(cl), tail(clauses)), scrutStr, origScrut, sk, vt, tsigs, tenv, retK, acc, seenCtors, seenUng, covWild, synCtors, synWild, ungPats);
        }
      } else if ((al_truthy(isOrPat) && (!(hasg === null)))) {
        const alts = (al_truthy(topOr) ? xalOrPatFlatAlts(tail(pat), null) : xalDistPatOr(pat, 64n));
        const rem0 = tail(clauses);
        if (((alts === null) || (rem0 === null))) {
          return cons(null, null);
        } else {
          const grRes = xalTypedMatchGuardAlts(alts, true, guard, body, scrutStr, sk, bk, vt, tsigs, tenv, retK);
          if ((head(grRes) === null)) {
            return cons(null, null);
          } else {
            const gk = head(grRes);
            const rr = xalTypedMatchRemExpr(rem0, bk, seenUng, scrutStr, origScrut, sk, vt, tsigs, tenv, gk);
            if ((head(rr) === null)) {
              return cons(null, null);
            } else {
              const kres = xalKindJoin(gk, head(rr));
              if ((kres === null)) {
                return cons(null, null);
              } else {
                const fallTy = xalKindLeanType(xalStripUtd(kres));
                const gexpr = ("(let __xal_fall : Unit → " + fallTy + " := fun (_ : Unit) => " + tail(rr) + "; " + tail(grRes) + ")");
                return cons(kres, xalTypedMatchWrapAcc(acc, scrutStr, bk, synCtors, synWild, tenv, gexpr));
              }
            }
          }
        }
      } else if ((!(hasg === null))) {
        const isOrTElse = (al_truthy(fromOr) ? xalPatOrLitTP(pat) : null);
        const rem0 = tail(clauses);
        if (((rem0 === null) ||
          (al_truthy(isOrTElse) && pairp(bk) && al_truthy(xalnTagP(bk, sym("data")))) ||
          (al_truthy(xalUtdP(sk)) &&
            pairp(bk) &&
            (al_truthy(xalnTagP(bk, sym("data"))) || al_truthy(xalnTagP(bk, sym("struct")))) &&
            al_truthy(xalPatCatchAllLikeP(pat, tenv))))) {
          return cons(null, null);
        } else {
          return xalLetOkOr(xalFailCons, (pinfo(xalTypedMatchPat(pat, sk, vt, tenv, al_bool((!al_truthy(fromOr))), null)))(), (() => {
            const pstr = al_at(pinfo, 0n);
            const vt1 = al_at(pinfo, 1n);
            const irref = (al_truthy(isOrTElse) ? null : xalPatIrrefutableP(pat, tenv));
            const gr = xalTypedExpr(guard, vt1, tsigs, tenv, true, sym("bool"));
            const vtBody = xalVtAddNzFromPred(guard, vt1);
            const br = xalTypedProgn(body, vtBody, tsigs, tenv, retK);
            const jk = ((br === null) ? null : ((retK === null) ? head(br) : xalKindJoin(retK, head(br))));
            if (((!al_truthy(xalBoolishP(gr))) || (jk === null))) {
              return cons(null, null);
            } else {
              const pvars = (al_truthy(irref) ? xalCollectPatVars(pat, xalTenvVmap(tenv), null) : null);
              const safeVtRem = (
                al_truthy(irref)
                  ? (
                    al_bool((pvars === null)) ||
                    al_bool((!(al_truthy(xalExprMentionsAnySymWork([guard], xalSymsToMap(pvars, new Map()))))))
                  )
                  : null
              );
              const vtRem = (al_truthy(safeVtRem) ? xalVtAddNzFromPred([sym("not"), guard], vt) : vt);
              const rr = xalTypedMatchRemExpr(rem0, bk, seenUng, scrutStr, origScrut, sk, vtRem, tsigs, tenv, jk);
              if ((head(rr) === null)) {
                return cons(null, null);
              } else {
                const kres = xalKindJoin(jk, head(rr));
                if ((kres === null)) {
                  return cons(null, null);
                } else {
                  const fallTy = xalKindLeanType(xalStripUtd(kres));
                  const garm = ("| " + pstr + " => (if _h_wg : " + tail(gr) + " then " + tail(br) + " else __xal_fall ())");
                  const cv = (al_eq(bk, sym("bool")) ? xalPatBoolLit(pat) : ((al_eq(pat, true) && pairp(bk) && al_eq(head(bk), sym("data"))) ? null : xalPatTopCtorCovered(pat, tenv)));
                  const isWildSyn = (
                    al_truthy(irref)
                      ? irref
                      : (
                        al_bool((!al_truthy(fromOr))) &&
                        (al_eq(pat, true) && (pairp(bk) && al_eq(head(bk), sym("data"))))
                      )
                  );
                  const prevAllSyn = ((!(acc === null)) ? xalMatchCovCompleteP(bk, synCtors, synWild, tenv) : null);
                  if (al_truthy(prevAllSyn)) {
                    return cons(kres, ("(match " + scrutStr + " with " + xalJoin(reverse(acc), " ") + ")"));
                  } else if (((!(cv === null)) && synCtors.has(cv))) {
                    const inner = ("(let __xal_fall : Unit → " + fallTy + " := fun (_ : Unit) => " + tail(rr) + "; (match " + scrutStr + " with " + garm + " | _ => __xal_fall ()))");
                    return cons(kres, xalTypedMatchWrapAcc(acc, scrutStr, bk, synCtors, synWild, tenv, inner));
                  } else {
                    const syc2 = ((cv === null) ? synCtors : mapPut(synCtors, cv, true));
                    const allSyn = xalMatchCovCompleteP(bk, syc2, (al_truthy(synWild) ? synWild : isWildSyn), tenv);
                    const arms = (
                      al_truthy(allSyn)
                        ? reverse(cons(garm, acc))
                        : reverse(cons("| _ => __xal_fall ()", cons(garm, acc)))
                    );
                    return cons(
                      kres,
                      ("(let __xal_fall : Unit → " + fallTy + " := fun (_ : Unit) => " + tail(rr) + "; (match " + scrutStr + " with " + xalJoin(arms, " ") + "))")
                    );
                  }
                }
              }
            }
          })());
        }
      } else {
        const isOrTElse = (al_truthy(fromOr) ? xalPatOrLitTP(pat) : null);
        if (((al_truthy(isOrTElse) && pairp(bk) && al_truthy(xalnTagP(bk, sym("data")))) ||
          (al_truthy(xalUtdP(sk)) &&
            pairp(bk) &&
            (al_truthy(xalnTagP(bk, sym("data"))) || al_truthy(xalnTagP(bk, sym("struct")))) &&
            al_truthy(xalPatCatchAllLikeP(pat, tenv))))) {
          return cons(null, null);
        } else {
          return xalLetOkOr(xalFailCons, (pinfo(xalTypedMatchPat(pat, sk, vt, tenv, al_bool((!al_truthy(fromOr))), isLast)))(), (() => {
            const pstr = al_at(pinfo, 0n);
            const vt1 = al_at(pinfo, 1n);
            const irref = (al_truthy(isOrTElse) ? null : xalPatIrrefutableP(pat, tenv));
            const eta = xalTypedMatchCtorEta(pat, body, origScrut, bk, retK, tenv);
            const pstrUse = ((eta === null) ? pstr : head(eta));
            const br = ((eta === null) ? xalTypedProgn(body, vt1, tsigs, tenv, retK) : cons(retK, tail(eta)));
            const jk = ((br === null) ? null : ((retK === null) ? head(br) : xalKindJoin(retK, head(br))));
            if ((jk === null)) {
              return cons(null, null);
            } else {
              const rk = jk;
              const arm = ("| " + pstrUse + " => " + tail(br));
              const isWildCov = (
                al_truthy(irref)
                  ? irref
                  : (
                    al_bool((!al_truthy(fromOr))) &&
                    (al_eq(pat, true) && (pairp(bk) && al_eq(head(bk), sym("data"))))
                  )
              );
              const cv = (al_eq(bk, sym("bool")) ? xalPatBoolLit(pat) : ((al_eq(pat, true) && pairp(bk) && al_eq(head(bk), sym("data"))) ? null : xalPatTopCtorCovered(pat, tenv)));
              const sc2 = ((cv === null) ? seenCtors : mapPut(seenCtors, cv, true));
              const syc2 = ((cv === null) ? synCtors : mapPut(synCtors, cv, true));
              const su2 = ((cv === null) ? seenUng : cons(cons(cv, item), seenUng));
              return xalTypedMatchClausesWith(tail(clauses), scrutStr, origScrut, sk, vt, tsigs, tenv, rk, cons(arm, acc), sc2, su2, (al_truthy(covWild) ? covWild : isWildCov), syc2, (al_truthy(synWild) ? synWild : isWildCov), cons(pat, ungPats));
            }
          })());
        }
      }
    }
  }
}

/** Translates a typed `match` expression into Lean `match`, binding non-symbol or shadowed guarded scrutinees in `__xal_tm`. */
export function xalTypedMatch(scrut: unknown, clauses: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if ((clauses === null)) {
    return null;
  } else {
    const rs = xalTypedExpr(scrut, vt, tsigs, tenv, null, null);
    if ((rs === null)) {
      return null;
    } else {
      const sstr = tail(rs);
      const tcls = xalTagMatchClauses(clauses, null, null);
      const useLet = (
        (!symbolp(scrut))
          ? true
          : (
            al_truthy(xalMatchClausesHaveGuardP(tcls))
              ? xalMatchClausesBindSymP(tcls, scrut, xalTenvVmap(tenv))
              : null
          )
      );
      const scId = (al_truthy(useLet) ? "__xal_tm" : sstr);
      const cr = (
        al_truthy(xalMatchHasUnsafeNestedCatchallP(tcls, tenv, new Map()))
          ? cons(null, null)
          : xalTypedMatchClausesWith(tcls, scId, scrut, head(rs), vt, tsigs, tenv, expectedK, null, new Map(), null, null, new Map(), null, null)
      );
      if ((head(cr) === null)) {
        return null;
      } else if (al_truthy(useLet)) {
        return cons(
          head(cr),
          ("(let __xal_tm : " + xalKindLeanType(head(rs)) + " := " + sstr + "; " + tail(cr) + ")")
        );
      } else {
        return cr;
      }
    }
  }
}

/** Identifies typed packed-vector kinds whose `(len v)` lowers to `Int.ofNat v.length`. */
export function xalTypedVecLenKindP(k: unknown): unknown {
  return (
    al_eq(k, sym("i64vec")) ||
    (
      al_eq(k, sym("f64vec")) ||
      (al_eq(k, sym("f32vec")) || (al_eq(k, sym("i32vec")) || al_eq(k, sym("u8vec"))))
    )
  );
}

/** Translates an f32 operation's input, rounding integers to f32 before widening for the typed model. */
export function xalTypedAsFloat(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  const r = xalTypedExpr(expr, vt, tsigs, tenv, null, sym("float"));
  if ((r === null)) {
    return null;
  } else if (al_truthy(xalnTagP(r, sym("float")))) {
    return tail(r);
  } else if (al_truthy(xalnTagP(r, sym("int")))) {
    return ("(aIntToF32Float " + tail(r) + ")");
  } else {
    return null;
  }
}

/** Translates literal `f32-vec-from-list` elements into Lean `Float` expressions rounded via `aF32Cast`. */
export function xalTypedFloatList(xs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const s = xalTypedAsFloat(head(xs), vt, tsigs, tenv);
    if ((s === null)) {
      return cons(null, null);
    } else {
      return xalTypedFloatList(tail(xs), vt, tsigs, tenv, cons(("(aF32Cast " + s + ")"), acc));
    }
  }
}

/** Translates literal `i32`/`u8`-vec-from-list elements into Lean `Int` terms optionally wrapped with a range helper. */
export function xalTypedIntList(xs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, wrapFn: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const r = xalTypedExpr(head(xs), vt, tsigs, tenv, null, sym("int"));
    if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
      return cons(null, null);
    } else {
      return xalTypedIntList(tail(xs), vt, tsigs, tenv, wrapFn, cons(((wrapFn === null) ? tail(r) : ("(" + wrapFn + " " + tail(r) + ")")), acc));
    }
  }
}

/** Detects calls to typed user functions inside `and`/`or` tails so short-circuiting uses dependent `if _h :`. */
export function xalExprHasTsigsCallP(work: unknown, tsigs: unknown): unknown {
  if ((work === null)) {
    return null;
  } else {
    const e = head(work);
    const rem = tail(work);
    if (vecp(e)) {
      return xalExprHasTsigsCallP(rem, tsigs);
    } else if ((!pairp(e))) {
      return xalExprHasTsigsCallP(rem, tsigs);
    } else {
      const hd = head(e);
      if ((symbolp(hd) && al_eq(hd, sym("quote")))) {
        return xalExprHasTsigsCallP(rem, tsigs);
      } else if ((symbolp(hd) && tsigs.has(hd))) {
        return true;
      } else {
        const next = (al_truthy(xalProperListP(e)) ? xalRevAppend(e, rem) : rem);
        return xalExprHasTsigsCallP(next, tsigs);
      }
    }
  }
}

/** Emits short-circuiting `and` via nested dependent `if _h :` expressions so later clauses receive earlier refinements. */
export function xalTypedAndDep(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if ((args === null)) {
    return cons(sym("bool"), "true");
  } else if ((tail(args) === null)) {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
    if (al_truthy(xalBoolishP(r))) {
      return r;
    } else {
      return null;
    }
  } else {
    const r1 = xalTypedExpr(head(args), vt, tsigs, tenv, true, sym("bool"));
    if ((!al_truthy(xalBoolishP(r1)))) {
      return null;
    } else {
      const vt1 = xalVtAddNzFromPred(head(args), vt);
      const r2 = xalTypedAndDep(tail(args), vt1, tsigs, tenv);
      if ((r2 === null)) {
        return null;
      } else {
        return cons(head(r2), ("(if _h : " + tail(r1) + " then " + tail(r2) + " else false)"));
      }
    }
  }
}

/** Emits short-circuiting `or` via nested dependent `if _h :` expressions, refining later clauses with negated tests. */
export function xalTypedOrDep(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if ((args === null)) {
    return cons(sym("bool"), "false");
  } else if ((tail(args) === null)) {
    const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
    if (al_truthy(xalBoolishP(r))) {
      return r;
    } else {
      return null;
    }
  } else {
    const r1 = xalTypedExpr(head(args), vt, tsigs, tenv, true, sym("bool"));
    if ((!al_truthy(xalBoolishP(r1)))) {
      return null;
    } else {
      const vt1 = xalVtAddNzFromPred([sym("not"), head(args)], vt);
      const r2 = xalTypedOrDep(tail(args), vt1, tsigs, tenv);
      if ((r2 === null)) {
        return null;
      } else {
        return cons(
          xalAndorKind(sym("or"), [head(r1), head(r2)]),
          ("(if _h : " + tail(r1) + " then true else " + tail(r2) + ")")
        );
      }
    }
  }
}

/** Rebinds parallel `let` variables from temporary `__xal_pb_N` names after all initializers have been evaluated. */
export function xalEmitParLetRebinds(pnames: unknown, tnames: unknown, bstr: unknown): unknown {
  if ((pnames === null)) {
    return bstr;
  } else {
    return ("(let " + head(pnames) + " := " + head(tnames) + "; " + xalEmitParLetRebinds(tail(pnames), tail(tnames), bstr) + ")");
  }
}

/** Evaluates parallel `let` initializers into sequential `__xal_pb_N` temps to preserve non-recursive scoping in Lean. */
export function xalEmitParLetTemps(pnames: unknown, vstrs: unknown, bstr: unknown, idx: unknown, tnames: unknown): unknown {
  if ((vstrs === null)) {
    return xalEmitParLetRebinds(pnames, reverse(tnames), bstr);
  } else {
    const tn = ("__xal_pb_" + String(idx));
    return ("(let " + tn + " := " + head(vstrs) + "; " + xalEmitParLetTemps(pnames, tail(vstrs), bstr, al_wrap((idx + 1n)), cons(tn, tnames)) + ")");
  }
}

/** Translates an expression into native Lean typed syntax and taints untrusted `bool` results into `'tbool`. */
export function xalTypedExpr(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown, propCtx: unknown, expectedK: unknown): unknown {
  return xalTaintResult(expr, tsigs, xalTypedExprCore(expr, vt, tsigs, tenv, propCtx, xalStripUtd(expectedK)));
}

/** Core native typed translator lowering scalars, structs, ADTs, typed vectors, and control flow to Lean terms. */
export function xalTypedExprCore(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown, propCtx: unknown, expectedK: unknown): unknown {
  if (numberp(expr)) {
    return cons(sym("int"), xalLeanInt(expr));
  } else if (al_eq(expr, true)) {
    return cons(sym("bool"), "true");
  } else if ((expr === null)) {
    return cons(sym("bool"), "false");
  } else if (stringp(expr)) {
    return cons(sym("str"), xalLeanStr(expr));
  } else if (symbolp(expr)) {
    const k = vt.get(expr);
    if ((!(k === null))) {
      return cons(k, xalLeanVar(expr));
    } else {
      const vmap = xalTenvVmap(tenv);
      if (((!(vmap === null)) && vmap.has(expr) && (al_at(vmap.get(expr), 2n) === null))) {
        const vi = vmap.get(expr);
        const tname = al_at(vi, 0n);
        const vname = al_at(vi, 1n);
        const tps = al_at(vi, 4n);
        const cname = (xalLeanTypeIdent(tname) + "." + xalLeanVariantIdent(vname));
        if ((tps === null)) {
          return cons([sym("data"), tname, null], cname);
        } else if ((pairp(expectedK) &&
          al_truthy(xalnTagP(expectedK, sym("data"))) &&
          al_eq(head(tail(expectedK)), tname))) {
          return cons(expectedK, ("(" + cname + " : " + xalKindLeanType(expectedK) + ")"));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else if ((!al_truthy(xalProperListP(expr)))) {
    return null;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const len_2 = xalProperListLen(args);
    const aop = xalTypedArithOp(hd);
    const fxop = xalFxBinIntFn(hd);
    const cop = xalTypedCmpOp(hd);
    const vmap = xalTenvVmap(tenv);
    const sop = xalTenvSop(tenv);
    const smap = xalTenvSmap(tenv);
    const dmap = xalTenvDmap(tenv);
    if ((!(aop === null))) {
      if ((al_equal(aop, "Int.fdiv") || al_equal(aop, "Int.fmod"))) {
        if (((!(len_2 === 2n)) || (!(al_truthy(xalDivDivisorSafeP(nth(1n, args), vt, null)))))) {
          return null;
        } else {
          return xalLetOkNil((ir(xalIntArgsTyped(args, vt, tsigs, tenv, null, null)))(), cons(xalIntArithKind(head(ir)), xalIntArithTerm(aop, head(ir), tail(ir))));
        }
      } else if ((len_2 === 0n)) {
        if (al_equal(aop, "+")) {
          return cons(sym("int"), "0");
        } else if (al_equal(aop, "*")) {
          return cons(sym("int"), "1");
        } else {
          return null;
        }
      } else if ((len_2 === 1n)) {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))) || al_truthy(xalUtdIntP(head(r))))))) {
          return null;
        } else if (al_equal(aop, "-")) {
          return cons(sym("int"), ("(0 - " + tail(r) + ")"));
        } else {
          return r;
        }
      } else {
        return xalLetOkNil((ir(xalIntArgsTyped(args, vt, tsigs, tenv, null, null)))(), cons(xalIntArithKind(head(ir)), xalIntArithTerm(aop, head(ir), tail(ir))));
      }
    } else if ((!(fxop === null))) {
      if ((!(al_truthy(xalFix61ExprListP(args, vt))))) {
        return null;
      } else if ((al_eq(hd, sym("fx-")) && (len_2 === 1n))) {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
          return null;
        } else {
          return cons(sym("int"), ("(aFxSubInt 0 " + tail(r) + ")"));
        }
      } else if (((al_eq(hd, sym("fx+")) || al_eq(hd, sym("fx*"))) && (len_2 === 1n))) {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
          return null;
        } else {
          return cons(sym("int"), ("(aFxWrap " + tail(r) + ")"));
        }
      } else if (al_truthy(xalFxDivOpP(hd))) {
        if (((!(len_2 === 2n)) || (!(al_truthy(xalDivDivisorSafeP(nth(1n, args), vt, true)))))) {
          return null;
        } else {
          return xalLetOkNil((rs(xalTypedExprList(args, vt, tsigs, tenv, sym("int"), null)))(), cons(sym("int"), xalFoldLeft(fxop, tail(rs), head(rs))));
        }
      } else if (al_truthy((al_truthy(xalIntBinOnlyOpP(hd)) ? al_bool((len_2 === 2n)) : al_bool((len_2 >= 2n))))) {
        return xalLetOkNil((rs(xalTypedExprList(args, vt, tsigs, tenv, sym("int"), null)))(), cons(sym("int"), xalFoldLeft(fxop, tail(rs), head(rs))));
      } else {
        return null;
      }
    } else if ((!(cop === null))) {
      if (((!(len_2 === 2n)) ||
        (al_truthy(xalFxCmpOpP(hd)) && (!(al_truthy(xalFix61ExprListP(args, vt))))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, null);
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, null);
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy(xalIntOperandPairOkP(head(r0), head(r1), xalFxCmpOpP(hd))))) {
          const isFx = xalFxCmpOpP(hd);
          const s0 = (al_truthy(isFx) ? ("(aFxWrap " + tail(r0) + ")") : tail(r0));
          const s1 = (al_truthy(isFx) ? ("(aFxWrap " + tail(r1) + ")") : tail(r1));
          const cmp = (s0 + " " + cop + " " + s1);
          return cons(sym("bool"), (al_truthy(propCtx) ? cmp : ("(decide (" + cmp + "))")));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("eq")) || al_eq(hd, sym("equal")))) {
      if ((!(len_2 === 2n))) {
        return null;
      } else {
        const r0a = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, null);
        const r1 = (
          (!(r0a === null))
            ? xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, head(r0a))
            : xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, null)
        );
        const r0 = (
          ((r0a === null) && (!(r1 === null)))
            ? xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, head(r1))
            : r0a
        );
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_equal(head(r0), head(r1)) &&
          al_truthy(xalComparisonKindP(hd, head(r0), tenv)))) {
          const cmp = (tail(r0) + " = " + tail(r1));
          return cons(sym("bool"), (al_truthy(propCtx) ? cmp : ("(decide (" + cmp + "))")));
        } else {
          return null;
        }
      }
    } else if (al_eq(hd, sym("not"))) {
      if ((!(len_2 === 1n))) {
        return null;
      } else {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
        if (al_truthy(xalBoolishP(r))) {
          return cons(sym("bool"), ("(!" + tail(r) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-len")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("i64vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i64vec"))))) {
        return cons(sym("int"), ("(aI64VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i64-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-make"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("int"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy(xalnTagP(r0, sym("int"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("i64vec"), ("(aI64VecMakeTyped " + tail(r0) + " " + tail(r1) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-ref"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i64vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy(xalnTagP(r0, sym("i64vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("int"), ("(aI64VecRefTyped " + tail(r0) + " " + tail(r1) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i64vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        const r2 = xalTypedExpr(nth(2n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("i64vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("i64vec"), ("(aI64VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-sum")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("i64vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i64vec"))))) {
        return cons(sym("int"), ("(aSumInts " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("f32-vec-len")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("f32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("f32vec"))))) {
        return cons(sym("int"), ("(aF32VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("f32-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-make"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("int"));
        const s1 = xalTypedAsFloat(nth(1n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) && al_truthy(xalnTagP(r0, sym("int"))) && (!(s1 === null)))) {
          return cons(sym("f32vec"), ("(aF32VecMakeTyped " + tail(r0) + " " + s1 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(fr(xalTypedFloatList(lr, vt, tsigs, tenv, null))), cons(sym("f32vec"), ("[" + xalJoin(fr, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("f32-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("f32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("f32vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        const s2 = xalTypedAsFloat(nth(2n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(s2 === null)) &&
          al_truthy(xalnTagP(r0, sym("f32vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("f32vec"), ("(aF32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + s2 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-add")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-add"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("f32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-scale")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-scale"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("f32vec"));
        const s1 = xalTypedAsFloat(nth(1n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) && al_truthy(xalnTagP(r0, sym("f32vec"))) && (!(s1 === null)))) {
          return cons(sym("f32vec"), ("(aF32VecScaleTyped " + tail(r0) + " " + s1 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-dot")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-dot"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("f32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-sum")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("f32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("f32vec"))))) {
        return cons(sym("float"), ("(aF32VecSumTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i32-vec-len")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("i32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i32vec"))))) {
        return cons(sym("int"), ("(aI32VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i32-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-make"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("int")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(ir(xalTypedIntList(lr, vt, tsigs, tenv, "aI32Wrap", null))), cons(sym("i32vec"), ("[" + xalJoin(ir, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("i32-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i32vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        const r2 = xalTypedExpr(nth(2n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("i32vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("i32vec"), ("(aI32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i32-vec-add")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-add"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-dot")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-dot"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("i32vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-sum")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("i32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i32vec"))))) {
        return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aI32Wrap))"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("u8-vec-len")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("u8vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("u8vec"))))) {
        return cons(sym("int"), ("(aU8VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("u8-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-make"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("int")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ");
      }
    } else if ((al_eq(hd, sym("u8-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(ir(xalTypedIntList(lr, vt, tsigs, tenv, "aU8Wrap", null))), cons(sym("u8vec"), ("[" + xalJoin(ir, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("u8-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("u8vec")), xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("u8-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("u8vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        const r2 = xalTypedExpr(nth(2n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("u8vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("u8vec"), ("(aU8VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("u8-vec-find")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-find"), args, vt))))) {
        return null;
      } else {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, sym("u8vec"));
        const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, sym("int"));
        const r2 = xalTypedExpr(nth(2n, args), vt, tsigs, tenv, null, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("u8vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("int"), ("(aU8VecFindTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("u8-vec-sum")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("u8vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("u8vec"))))) {
        return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aU8Wrap))"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("null")) && (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, null);
      if (((!(r === null)) && al_truthy(xalListKindP(head(r))))) {
        const em = ("(" + tail(r) + ").isEmpty");
        return cons(sym("bool"), (al_truthy(propCtx) ? (em + " = true") : em));
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("length")) || al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))) &&
      (len_2 === 1n))) {
      const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, null);
      if ((r === null)) {
        return null;
      } else if ((al_truthy(xalnTagP(r, sym("str"))) &&
        (al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))))) {
        return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").utf8ByteSize)"));
      } else if ((((al_eq(hd, sym("length")) || al_eq(hd, sym("len"))) && al_truthy(xalListKindP(head(r)))) ||
        (al_eq(hd, sym("len")) && al_truthy(xalTypedVecLenKindP(head(r)))))) {
        return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").length)"));
      } else {
        return null;
      }
    } else if (al_eq(hd, sym("and"))) {
      if ((len_2 === 0n)) {
        return cons(sym("bool"), "true");
      } else if ((len_2 === 1n)) {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
        if (al_truthy(xalBoolishP(r))) {
          return r;
        } else {
          return null;
        }
      } else if (al_truthy(xalExprHasTsigsCallP(tail(args), tsigs))) {
        return xalTypedAndDep(args, vt, tsigs, tenv);
      } else {
        const ro = xalTypedBoolOperands(args, vt, tsigs, tenv, null, null);
        if ((head(ro) === null)) {
          return null;
        } else {
          return cons(
            xalAndorKind(sym("and"), al_at(tail(ro), 0n)),
            xalFoldInfix("&&", tail(al_at(tail(ro), 1n)), head(al_at(tail(ro), 1n)))
          );
        }
      }
    } else if (al_eq(hd, sym("or"))) {
      if ((len_2 === 0n)) {
        return cons(sym("bool"), "false");
      } else if ((len_2 === 1n)) {
        const r = xalTypedExpr(head(args), vt, tsigs, tenv, null, sym("bool"));
        if (al_truthy(xalBoolishP(r))) {
          return r;
        } else {
          return null;
        }
      } else if (al_truthy(xalExprHasTsigsCallP(tail(args), tsigs))) {
        return xalTypedOrDep(args, vt, tsigs, tenv);
      } else {
        const ro = xalTypedBoolOperands(args, vt, tsigs, tenv, null, null);
        if ((head(ro) === null)) {
          return null;
        } else {
          return cons(
            xalAndorKind(sym("or"), al_at(tail(ro), 0n)),
            xalFoldInfix("||", tail(al_at(tail(ro), 1n)), head(al_at(tail(ro), 1n)))
          );
        }
      }
    } else if ((al_eq(hd, sym("if")) && (len_2 === 3n))) {
      const condE = nth(0n, args);
      const rc = xalTypedExpr(condE, vt, tsigs, tenv, true, sym("bool"));
      const vtT = xalVtAddNzFromPred(condE, vt);
      const vtF = xalVtAddNzFromPred([sym("not"), condE], vt);
      const rt0 = xalTypedExpr(nth(1n, args), vtT, tsigs, tenv, null, expectedK);
      const expB = ((!(expectedK === null)) ? expectedK : ((rt0 === null) ? null : head(rt0)));
      const rf = xalTypedExpr(nth(2n, args), vtF, tsigs, tenv, null, expB);
      const rt = (
        ((rt0 === null) && (!(rf === null)) && (expectedK === null))
          ? xalTypedExpr(nth(1n, args), vtT, tsigs, tenv, null, head(rf))
          : rt0
      );
      if (((!(rc === null)) &&
        (!(rt === null)) &&
        (!(rf === null)) &&
        al_truthy(xalBoolishP(rc)) &&
        (!(xalKindJoin(head(rt), head(rf)) === null)))) {
        return cons(
          xalKindJoin(head(rt), head(rf)),
          ("(if _h : " + tail(rc) + " then " + tail(rt) + " else " + tail(rf) + ")")
        );
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("progn")) || al_eq(hd, sym("with-arena")))) {
      return xalTypedProgn(args, vt, tsigs, tenv, expectedK);
    } else if (al_eq(hd, sym("cond"))) {
      return xalTypedCond(args, vt, tsigs, tenv, expectedK);
    } else if ((al_eq(hd, sym("case")) && (len_2 >= 2n))) {
      return xalTypedCase(head(args), tail(args), vt, tsigs, tenv, expectedK);
    } else if ((al_eq(hd, sym("match")) && (len_2 >= 2n))) {
      return xalTypedMatch(head(args), tail(args), vt, tsigs, tenv, expectedK);
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
      (len_2 >= 2n) &&
      al_truthy(xalProperListP(head(args))))) {
      const seqP = al_eq(hd, sym("let*"));
      return xalLetOkNil((info(xalTypedLetBinds(head(args), vt, tsigs, tenv, seqP, null, null, vt)))(), (() => {
        const pnames = al_at(info, 0n);
        const vstrs = al_at(info, 1n);
        const vt2 = al_at(info, 2n);
        const rbody = xalTypedProgn(tail(args), vt2, tsigs, tenv, expectedK);
        if ((rbody === null)) {
          return null;
        } else if ((al_truthy(seqP) || (pnames === null) || (tail(pnames) === null))) {
          return cons(head(rbody), xalTypedLetStarEmit(pnames, vstrs, tail(rbody)));
        } else {
          return cons(head(rbody), xalEmitParLetTemps(pnames, vstrs, tail(rbody), 0n, null));
        }
      })());
    } else if (((!(vmap === null)) && vmap.has(hd))) {
      const vi = vmap.get(hd);
      const tname = al_at(vi, 0n);
      const vname = al_at(vi, 1n);
      const ftypes = al_at(vi, 3n);
      const tps = al_at(vi, 4n);
      const cname = (xalLeanTypeIdent(tname) + "." + xalLeanVariantIdent(vname));
      if ((!(len_2 === xalProperListLen(ftypes)))) {
        return null;
      } else if ((tps === null)) {
        const fkinds = xalFieldKindsList(ftypes, smap, dmap, null);
        return xalLetOkNil((astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), cons(
          [sym("data"), tname, null],
          ((astrs === null) ? cname : ("(" + cname + " " + xalJoin(astrs, " ") + ")"))
        ));
      } else {
        const expTargs = (
          (pairp(expectedK) &&
            al_truthy(xalnTagP(expectedK, sym("data"))) &&
            al_eq(head(tail(expectedK)), tname))
            ? xalKindTargs(expectedK)
            : null
        );
        if ((!(expTargs === null))) {
          const tpEnv = xalMakeTpEnv(tps, expTargs, new Map());
          const fkinds = xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, null);
          return xalLetOkNil((astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), (() => {
            const app = ((astrs === null) ? cname : (cname + " " + xalJoin(astrs, " ")));
            return cons(expectedK, ("(" + app + " : " + xalKindLeanType(expectedK) + ")"));
          })());
        } else {
          const ir = xalTypedInferCtorArgs(args, ftypes, tps, new Map(), vt, tsigs, tenv, null);
          if ((head(ir) === null)) {
            return null;
          } else {
            const tpEnv = head(tail(ir));
            const astrs = tail(tail(ir));
            return xalLetOkNil((tr(xalResolveTargsFromMap(tps, tpEnv, null)))(), (() => {
              const rk = [sym("data"), tname, tr];
              const app = ((astrs === null) ? cname : (cname + " " + xalJoin(astrs, " ")));
              return cons(rk, ("(" + app + " : " + xalKindLeanType(rk) + ")"));
            })());
          }
        }
      }
    } else if (((!(sop === null)) && sop.has(hd))) {
      const opinfo = sop.get(hd);
      const okind = al_at(opinfo, 0n);
      const sn = al_at(opinfo, 1n);
      const tps = al_at(opinfo, 4n);
      if (al_eq(okind, sym("make"))) {
        const ftypes = al_at(opinfo, 3n);
        const mkname = (xalLeanTypeIdent(sn) + ".mk");
        if ((!(len_2 === xalProperListLen(ftypes)))) {
          return null;
        } else if ((tps === null)) {
          const fkinds = xalFieldKindsList(ftypes, smap, dmap, null);
          return xalLetOkNil((astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), cons(
            [sym("struct"), sn, null],
            ((astrs === null) ? mkname : ("(" + mkname + " " + xalJoin(astrs, " ") + ")"))
          ));
        } else {
          const expTargs = (
            (pairp(expectedK) &&
              al_truthy(xalnTagP(expectedK, sym("struct"))) &&
              al_eq(head(tail(expectedK)), sn))
              ? xalKindTargs(expectedK)
              : null
          );
          if ((!(expTargs === null))) {
            const tpEnv = xalMakeTpEnv(tps, expTargs, new Map());
            const fkinds = xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, null);
            return xalLetOkNil((astrs(xalTypedCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), (() => {
              const app = ((astrs === null) ? mkname : (mkname + " " + xalJoin(astrs, " ")));
              return cons(expectedK, ("(" + app + " : " + xalKindLeanType(expectedK) + ")"));
            })());
          } else {
            const ir = xalTypedInferCtorArgs(args, ftypes, tps, new Map(), vt, tsigs, tenv, null);
            if ((head(ir) === null)) {
              return null;
            } else {
              const tpEnv = head(tail(ir));
              const astrs = tail(tail(ir));
              return xalLetOkNil((tr(xalResolveTargsFromMap(tps, tpEnv, null)))(), (() => {
                const rk = [sym("struct"), sn, tr];
                const app = ((astrs === null) ? mkname : (mkname + " " + xalJoin(astrs, " ")));
                return cons(rk, ("(" + app + " : " + xalKindLeanType(rk) + ")"));
              })());
            }
          }
        }
      } else if ((al_eq(okind, sym("get")) && (len_2 === 1n))) {
        const r0 = xalTypedExpr(head(args), vt, tsigs, tenv, null, null);
        if (((r0 === null) ||
          (!pairp(xalStripUtd(head(r0)))) ||
          (!(al_truthy(xalnTagP(xalStripUtd(head(r0)), sym("struct"))))) ||
          (!(al_eq(head(tail(xalStripUtd(head(r0)))), sn))))) {
          return null;
        } else {
          const tpEnv = xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(head(r0))), new Map());
          const fk0 = xalFieldTypeKindIn(al_at(opinfo, 3n), tpEnv, smap, dmap);
          const fk = ((tps === null) ? fk0 : xalUtdKind(fk0));
          return cons(fk, (tail(r0) + "." + xalLeanIdent(al_at(opinfo, 2n))));
        }
      } else if ((al_eq(okind, sym("set")) && (len_2 === 2n))) {
        const r0 = xalTypedExpr(nth(0n, args), vt, tsigs, tenv, null, null);
        if (((r0 === null) ||
          (!pairp(xalStripUtd(head(r0)))) ||
          (!(al_truthy(xalnTagP(xalStripUtd(head(r0)), sym("struct"))))) ||
          (!(al_eq(head(tail(xalStripUtd(head(r0)))), sn))))) {
          return null;
        } else {
          const tpEnv = xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(head(r0))), new Map());
          const fk = xalFieldTypeKindIn(al_at(opinfo, 3n), tpEnv, smap, dmap);
          const r1 = xalTypedExpr(nth(1n, args), vt, tsigs, tenv, null, fk);
          if (((!(r1 === null)) && al_truthy(xalKindBoundaryOkP(head(r1), fk, true)))) {
            return cons(
              xalStripUtd(head(r0)),
              ("{ " + tail(r0) + " with " + xalLeanIdent(al_at(opinfo, 2n)) + " := " + tail(r1) + " }")
            );
          } else {
            return null;
          }
        }
      } else {
        return null;
      }
    } else if (tsigs.has(hd)) {
      const sig = tsigs.get(hd);
      const rk = head(sig);
      const pks = tail(sig);
      return xalLetOkNil((ra(xalTypedCallArgs(args, pks, vt, tsigs, tenv, null)))(), (() => {
        const cname = (xalLeanIdent(hd) + "_typed");
        const astrs = ra;
        return cons(rk, ((astrs === null) ? cname : ("(" + cname + " " + xalJoin(astrs, " ") + ")")));
      })());
    } else {
      return null;
    }
  }
}

/**
 * Contract Prop / Term Translator for <name>_spec theorem emission
 * Maps integer arithmetic operators in contract clauses to Lean infix operators or `Int.fdiv`/`Int.fmod`.
 */
export function xalContractArithOp(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return "+";
    }
    case sym("-"):
    {
      return "-";
    }
    case sym("*"):
    {
      return "*";
    }
    case sym("/"):
    {
      return "Int.fdiv";
    }
    case sym("mod"):
    {
      return "Int.fmod";
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Runtime `equal` compares maps order-insensitively and floats numerically, but Lean's derived structural `=` does not.
 * A typed `equal` may therefore be emitted as `=` only when the compared kind contains no AVal / float / generic
 * payload (those compare through aEqual/aValEq in the untyped path instead).
 * Checks whether a type expression contains no `AVal`, float, or generic payload so Lean `=` matches runtime `equal`.
 */
export function xalTypeAvalfreePWith(ty: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((depth <= 0n)) {
    return null;
  } else if ((ty === null)) {
    return null;
  } else if (symbolp(ty)) {
    if (((!(tpset === null)) && (!(member(ty, tpset) === null)))) {
      return null;
    } else {
      const s = xalUnbangTypeStr(ty);
      if ((al_equal(s, "i64") ||
        al_equal(s, "int") ||
        al_equal(s, "fixnum") ||
        al_equal(s, "bool") ||
        al_equal(s, "str") ||
        al_equal(s, "string") ||
        al_equal(s, "i64-vec") ||
        al_equal(s, "i32-vec") ||
        al_equal(s, "u8-vec"))) {
        return true;
      } else if (((!(smap === null)) &&
        smap.has(ty) &&
        al_truthy(al_at(smap.get(ty), 3n)) &&
        (al_at(smap.get(ty), 4n) === null))) {
        return xalAllAvalfreePWith(al_at(smap.get(ty), 2n), null, smap, dmap, al_wrap((depth - 1n)));
      } else if (((!(dmap === null)) && dmap.has(ty) && (al_at(dmap.get(ty), 2n) === null))) {
        return xalDataAvalfreePWith(al_at(dmap.get(ty), 1n), null, smap, dmap, al_wrap((depth - 1n)));
      } else {
        return null;
      }
    }
  } else if ((pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty)))) {
    const hd = head(ty);
    const targs = tail(ty);
    const tlen = xalProperListLen(tail(ty));
    const hs = xalUnbangTypeStr(head(ty));
    if ((al_equal(stringDowncase(String(hd)), "list") && (tlen === 1n))) {
      return xalTypeAvalfreePWith(head(targs), tpset, smap, dmap, al_wrap((depth - 1n)));
    } else if ((((al_equal(hs, "vec") || al_equal(hs, "pvec")) && (tlen === 1n)) ||
      ((al_equal(hs, "map") || al_equal(hs, "pair")) && (tlen === 2n)))) {
      return null;
    } else if (((!(smap === null)) &&
      smap.has(hd) &&
      al_truthy(al_at(smap.get(hd), 3n)) &&
      (tlen === xalProperListLen(al_at(smap.get(hd), 4n))))) {
      return (
        al_truthy(xalAllAvalfreePWith(al_at(smap.get(hd), 2n), al_at(smap.get(hd), 4n), smap, dmap, al_wrap((depth - 1n))))
          ? xalAllAvalfreePWith(targs, tpset, smap, dmap, al_wrap((depth - 1n)))
          : null
      );
    } else if (((!(dmap === null)) && dmap.has(hd) && (tlen === xalProperListLen(al_at(dmap.get(hd), 2n))))) {
      return (
        al_truthy(xalDataAvalfreePWith(al_at(dmap.get(hd), 1n), al_at(dmap.get(hd), 2n), smap, dmap, al_wrap((depth - 1n))))
          ? xalAllAvalfreePWith(targs, tpset, smap, dmap, al_wrap((depth - 1n)))
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verifies `AVal`/float-freedom across all field types of a struct or variant. */
export function xalAllAvalfreePWith(ftypes: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((ftypes === null)) {
    return true;
  } else if (al_truthy(xalTypeAvalfreePWith(head(ftypes), tpset, smap, dmap, depth))) {
    return xalAllAvalfreePWith(tail(ftypes), tpset, smap, dmap, depth);
  } else {
    return null;
  }
}

/** Verifies `AVal`/float-freedom across all variants of a `data` declaration. */
export function xalDataAvalfreePWith(vs: unknown, tpset: unknown, smap: unknown, dmap: unknown, depth: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if (al_truthy(xalAllAvalfreePWith(al_at(head(vs), 2n), tpset, smap, dmap, depth))) {
    return xalDataAvalfreePWith(tail(vs), tpset, smap, dmap, depth);
  } else {
    return null;
  }
}

/** Checks that every instantiated type-argument kind in a list is free of `AVal` and floats. */
export function xalKindListAvalfreeP(ks: unknown, smap: unknown, dmap: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (al_truthy(xalKindAvalfreeP(head(ks), smap, dmap))) {
    return xalKindListAvalfreeP(tail(ks), smap, dmap);
  } else {
    return null;
  }
}

/** Determines whether an internal type kind is free of `AVal`/float payloads for sound Lean `=` lowering. */
export function xalKindAvalfreeP(k: unknown, smap: unknown, dmap: unknown): unknown {
  if ((al_eq(k, sym("int")) ||
    al_eq(k, sym("bool")) ||
    al_eq(k, sym("str")) ||
    al_eq(k, sym("i64vec")) ||
    al_eq(k, sym("i32vec")) ||
    al_eq(k, sym("u8vec")))) {
    return true;
  } else if (al_truthy(xalListKindP(k))) {
    return xalKindAvalfreeP(head(tail(k)), smap, dmap);
  } else if ((pairp(k) && al_eq(head(k), sym("struct")))) {
    const sn = head(tail(k));
    const targs = xalKindTargs(k);
    if (((!(smap === null)) && smap.has(sn))) {
      return (
        al_truthy(xalAllAvalfreePWith(al_at(smap.get(sn), 2n), al_at(smap.get(sn), 4n), smap, dmap, 16n))
          ? xalKindListAvalfreeP(targs, smap, dmap)
          : null
      );
    } else {
      return null;
    }
  } else if ((pairp(k) && al_eq(head(k), sym("data")))) {
    const tn = head(tail(k));
    const targs = xalKindTargs(k);
    if (((!(dmap === null)) && dmap.has(tn))) {
      return (
        al_truthy(xalDataAvalfreePWith(al_at(dmap.get(tn), 1n), al_at(dmap.get(tn), 2n), smap, dmap, 16n))
          ? xalKindListAvalfreeP(targs, smap, dmap)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Checks whether `eq`, `equal` or a numeric comparison is faithfully modelled by Lean's relation on a kind; `equal`
 * on lists/structs/ADTs is excluded (unchecked elements and payloads can make it non-reflexive, V-01/V-05).
 */
export function xalComparisonKindP(op: unknown, kind: unknown, tenv: unknown): unknown {
  switch (op) {
    case sym("eq"):
    {
      return al_eq(kind, sym("bool"));
    }
    case sym("equal"):
    {
      return (
        (al_eq(kind, sym("int")) ||
          al_eq(kind, sym("str")) ||
          al_eq(kind, sym("bool")) ||
          al_eq(kind, sym("i64vec")) ||
          al_eq(kind, sym("i32vec")) ||
          al_eq(kind, sym("u8vec")))
          ? (
            al_truthy(xalKindDecidableEqP(kind, xalTenvSmap(tenv), xalTenvDmap(tenv)))
              ? xalKindAvalfreeP(kind, xalTenvSmap(tenv), xalTenvDmap(tenv))
              : null
          )
          : null
      );
    }
    default:
    {
      return al_eq(kind, sym("int"));
    }
  }
}

/** Maps Alien comparison and equality operators to Lean `Prop` relation symbols (`≤`, `<`, `≥`, `>`, `=`). */
export function xalContractCmpPropOp(op: unknown): unknown {
  switch (op) {
    case sym("<="):
    {
      return "≤";
    }
    case sym("fx<="):
    {
      return "≤";
    }
    case sym("<"):
    {
      return "<";
    }
    case sym("fx<"):
    {
      return "<";
    }
    case sym(">="):
    {
      return "≥";
    }
    case sym("fx>="):
    {
      return "≥";
    }
    case sym(">"):
    {
      return ">";
    }
    case sym("fx>"):
    {
      return ">";
    }
    case sym("="):
    {
      return "=";
    }
    case sym("fx="):
    {
      return "=";
    }
    case sym("eq"):
    {
      return "=";
    }
    case sym("equal"):
    {
      return "=";
    }
    default:
    {
      return null;
    }
  }
}

/** Translates a list of contract subterms, optionally checking each against an expected kind. */
export function xalContractTermList(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else {
    const r = xalContractTerm(head(args), vt, tsigs, tenv, expectedK);
    if (((r === null) || ((!(expectedK === null)) && (!(al_equal(head(r), expectedK)))))) {
      return cons(null, null);
    } else {
      return xalContractTermList(tail(args), vt, tsigs, tenv, expectedK, cons(tail(r), acc));
    }
  }
}

/** Translates int-operator operands inside a contract (same admissibility as xal-int-args-typed). */
export function xalIntArgsContract(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, ks: unknown, ss: unknown): unknown {
  if ((args === null)) {
    return cons(true, cons(reverse(ks), reverse(ss)));
  } else {
    const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("int"));
    if (((r === null) || (!(al_eq(head(r), sym("int")) || al_truthy(xalUtdIntP(head(r))))))) {
      return cons(null, null);
    } else {
      return xalIntArgsContract(tail(args), vt, tsigs, tenv, cons(head(r), ks), cons(tail(r), ss));
    }
  }
}

/** Translates function call arguments inside a contract against a typed callee's parameter kinds. */
export function xalContractCallArgs(args: unknown, paramKinds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if (((args === null) && (paramKinds === null))) {
    return cons(true, reverse(acc));
  } else if (((args === null) || (paramKinds === null))) {
    return cons(null, null);
  } else {
    const r = xalContractTerm(head(args), vt, tsigs, tenv, head(paramKinds));
    if (((r === null) || (!(al_truthy(xalKindBoundaryOkP(head(r), head(paramKinds), true)))))) {
      return cons(null, null);
    } else {
      return xalContractCallArgs(tail(args), tail(paramKinds), vt, tsigs, tenv, cons(tail(r), acc));
    }
  }
}

/** Translates `let`/`let*` bindings inside contracts, handling shadowing of the special `result` postcondition symbol. */
export function xalContractLetBindsIn(binds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, seqP: unknown, boundSet: unknown, pnames: unknown, vstrs: unknown, vtCur: unknown): unknown {
  if ((binds === null)) {
    return cons(true, [reverse(pnames), reverse(vstrs), vtCur]);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xalProperListLen(b) === 2n)) ? xalLetLhsParts(head(b)) : null);
    if ((!(lp === null))) {
      const vsym = head(lp);
      const vty = tail(lp);
      const ek = ((vty === null) ? null : xalTypeKind(vty, xalTenvSmap(tenv), xalTenvDmap(tenv)));
      if (((!(vty === null)) && (ek === null))) {
        return cons(null, null);
      } else {
        const evVt = (al_truthy(seqP) ? vtCur : vt);
        const r = xalContractTerm(head(tail(b)), evVt, tsigs, tenv, ek);
        if (((r === null) || ((!(ek === null)) && (!(al_equal(head(r), ek)))))) {
          return cons(null, null);
        } else {
          const vt1 = xalVtPutVar(vtCur, vsym, head(r));
          const vt1f = (
            (al_truthy(xalnTagP(r, sym("int"))) && al_truthy(xalFix61ExprP(head(tail(b)), evVt)))
              ? xalVtMarkFix(vt1, vsym)
              : vt1
          );
          const vt1v = xalVtBindI64vecInfoIn(vt1f, vsym, head(tail(b)), evVt, boundSet);
          const vt2 = (al_eq(vsym, sym("result")) ? mapPut(vt1v, 8n, xalLeanVar(vsym)) : vt1v);
          return xalContractLetBindsIn(tail(binds), vt, tsigs, tenv, seqP, boundSet, cons(xalLeanVar(vsym), pnames), cons(tail(r), vstrs), vt2);
        }
      }
    } else {
      return cons(null, null);
    }
  }
}

/** Evaluates a non-empty sequence of pure contract body expressions, returning the final term and discarding prefixes. */
export function xalContractPrognTerm(exprs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if ((exprs === null)) {
    return null;
  } else if ((tail(exprs) === null)) {
    return xalContractTerm(head(exprs), vt, tsigs, tenv, expectedK);
  } else {
    const r0 = xalContractTerm(head(exprs), vt, tsigs, tenv, null);
    if ((r0 === null)) {
      return null;
    } else {
      const rr = xalContractPrognTerm(tail(exprs), vt, tsigs, tenv, expectedK);
      if ((rr === null)) {
        return null;
      } else {
        return cons(head(rr), ("(let _ := " + tail(r0) + "; " + tail(rr) + ")"));
      }
    }
  }
}

/** Evaluates a non-empty sequence of pure contract body expressions, returning the final Prop and discarding prefixes. */
export function xalContractPrognProp(exprs: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if ((exprs === null)) {
    return null;
  } else if ((tail(exprs) === null)) {
    return xalContractProp(head(exprs), vt, tsigs, tenv);
  } else {
    const r0 = xalContractTerm(head(exprs), vt, tsigs, tenv, null);
    if ((r0 === null)) {
      return null;
    } else {
      const pr = xalContractPrognProp(tail(exprs), vt, tsigs, tenv);
      if ((pr === null)) {
        return null;
      } else {
        return ("(let _ := " + tail(r0) + "; " + pr + ")");
      }
    }
  }
}

/** Wrapper around `xal-contract-let-binds-in` collecting the bound-variable set for parallel `let` blocks. */
export function xalContractLetBinds(binds: unknown, vt: unknown, tsigs: unknown, tenv: unknown, seqP: unknown, pnames: unknown, vstrs: unknown, vtCur: unknown): unknown {
  const boundSet = (al_truthy(seqP) ? null : xalCollectLetBoundSet(binds, new Map()));
  return xalContractLetBindsIn(binds, vt, tsigs, tenv, seqP, boundSet, pnames, vstrs, vtCur);
}

/** Resolves a variable name in contract context, mapping `result` to the theorem's `_xa_result` binding unless shadowed. */
export function xalContractVar(sym_2: unknown, vt: unknown): unknown {
  const resultName = vt.get(8n);
  if ((al_eq(sym_2, sym("result")) && (!(resultName === null)))) {
    return resultName;
  } else {
    return xalLeanVar(sym_2);
  }
}

/** Translates a contract's f32 input using the same direct integer rounding as the runtime model. */
export function xalContractAsFloat(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  const r = xalContractTerm(expr, vt, tsigs, tenv, sym("float"));
  if ((r === null)) {
    return null;
  } else if (al_truthy(xalnTagP(r, sym("float")))) {
    return tail(r);
  } else if (al_truthy(xalnTagP(r, sym("int")))) {
    return ("(aIntToF32Float " + tail(r) + ")");
  } else {
    return null;
  }
}

/** Translates literal float-vector element terms inside contracts, rounding each with `aF32Cast`. */
export function xalContractFloatList(xs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const s = xalContractAsFloat(head(xs), vt, tsigs, tenv);
    if ((s === null)) {
      return cons(null, null);
    } else {
      return xalContractFloatList(tail(xs), vt, tsigs, tenv, cons(("(aF32Cast " + s + ")"), acc));
    }
  }
}

/** Translates literal `i32`/`u8` vector element terms inside contracts with optional width wrapping. */
export function xalContractIntList(xs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, wrapFn: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const r = xalContractTerm(head(xs), vt, tsigs, tenv, sym("int"));
    if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
      return cons(null, null);
    } else {
      return xalContractIntList(tail(xs), vt, tsigs, tenv, wrapFn, cons(((wrapFn === null) ? tail(r) : ("(" + wrapFn + " " + tail(r) + ")")), acc));
    }
  }
}

/** Translates an Alien expression inside a contract (`requires`/`ensures`/`decreases`) and taints untrusted bools. */
export function xalContractTerm(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  return xalTaintResult(expr, tsigs, xalContractTermCore(expr, vt, tsigs, tenv, xalStripUtd(expectedK)));
}

/** Core contract term translator lowering arithmetic, vectors, structs, ADTs, and typed calls into Lean terms. */
export function xalContractTermCore(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown, expectedK: unknown): unknown {
  if (numberp(expr)) {
    return cons(sym("int"), xalLeanInt(expr));
  } else if (al_eq(expr, true)) {
    return cons(sym("bool"), "true");
  } else if ((expr === null)) {
    return cons(sym("bool"), "false");
  } else if (stringp(expr)) {
    return cons(sym("str"), xalLeanStr(expr));
  } else if (symbolp(expr)) {
    const k = vt.get(expr);
    if ((!(k === null))) {
      return cons(k, xalContractVar(expr, vt));
    } else {
      const vmap = xalTenvVmap(tenv);
      if (((!(vmap === null)) && vmap.has(expr) && (al_at(vmap.get(expr), 2n) === null))) {
        const vi = vmap.get(expr);
        const tname = al_at(vi, 0n);
        const vname = al_at(vi, 1n);
        const tps = al_at(vi, 4n);
        const cname = (xalLeanTypeIdent(tname) + "." + xalLeanVariantIdent(vname));
        if ((tps === null)) {
          return cons([sym("data"), tname, null], cname);
        } else if ((pairp(expectedK) &&
          al_truthy(xalnTagP(expectedK, sym("data"))) &&
          al_eq(head(tail(expectedK)), tname))) {
          return cons(expectedK, ("(" + cname + " : " + xalKindLeanType(expectedK) + ")"));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else if ((!al_truthy(xalProperListP(expr)))) {
    return null;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const len_2 = xalProperListLen(args);
    const aop = xalContractArithOp(hd);
    const fxop = xalFxBinIntFn(hd);
    const cop = xalContractCmpPropOp(hd);
    const vmap = xalTenvVmap(tenv);
    const sop = xalTenvSop(tenv);
    const smap = xalTenvSmap(tenv);
    const dmap = xalTenvDmap(tenv);
    if ((!(aop === null))) {
      if ((al_equal(aop, "Int.fdiv") || al_equal(aop, "Int.fmod"))) {
        if (((!(len_2 === 2n)) || (!(al_truthy(xalDivDivisorSafeP(nth(1n, args), vt, null)))))) {
          return null;
        } else {
          return xalLetOkNil((ir(xalIntArgsContract(args, vt, tsigs, tenv, null, null)))(), cons(xalIntArithKind(head(ir)), xalIntArithTerm(aop, head(ir), tail(ir))));
        }
      } else if ((len_2 === 0n)) {
        if (al_equal(aop, "+")) {
          return cons(sym("int"), "0");
        } else if (al_equal(aop, "*")) {
          return cons(sym("int"), "1");
        } else {
          return null;
        }
      } else if ((len_2 === 1n)) {
        const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))) || al_truthy(xalUtdIntP(head(r))))))) {
          return null;
        } else if (al_equal(aop, "-")) {
          return cons(sym("int"), ("(0 - " + tail(r) + ")"));
        } else {
          return r;
        }
      } else {
        return xalLetOkNil((ir(xalIntArgsContract(args, vt, tsigs, tenv, null, null)))(), cons(xalIntArithKind(head(ir)), xalIntArithTerm(aop, head(ir), tail(ir))));
      }
    } else if ((!(fxop === null))) {
      if ((!(al_truthy(xalFix61ExprListP(args, vt))))) {
        return null;
      } else if ((al_eq(hd, sym("fx-")) && (len_2 === 1n))) {
        const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
          return null;
        } else {
          return cons(sym("int"), ("(aFxSubInt 0 " + tail(r) + ")"));
        }
      } else if (((al_eq(hd, sym("fx+")) || al_eq(hd, sym("fx*"))) && (len_2 === 1n))) {
        const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("int"));
        if (((r === null) || (!(al_truthy(xalnTagP(r, sym("int"))))))) {
          return null;
        } else {
          return cons(sym("int"), ("(aFxWrap " + tail(r) + ")"));
        }
      } else if (al_truthy(xalFxDivOpP(hd))) {
        if (((!(len_2 === 2n)) || (!(al_truthy(xalDivDivisorSafeP(nth(1n, args), vt, true)))))) {
          return null;
        } else {
          return xalLetOkNil((rs(xalContractTermList(args, vt, tsigs, tenv, sym("int"), null)))(), cons(sym("int"), xalFoldLeft(fxop, tail(rs), head(rs))));
        }
      } else if (al_truthy((al_truthy(xalIntBinOnlyOpP(hd)) ? al_bool((len_2 === 2n)) : al_bool((len_2 >= 2n))))) {
        return xalLetOkNil((rs(xalContractTermList(args, vt, tsigs, tenv, sym("int"), null)))(), cons(sym("int"), xalFoldLeft(fxop, tail(rs), head(rs))));
      } else {
        return null;
      }
    } else if ((!(cop === null))) {
      const p = xalContractProp(expr, vt, tsigs, tenv);
      if ((p === null)) {
        return null;
      } else {
        return cons(sym("bool"), ("(decide (" + p + "))"));
      }
    } else if ((al_eq(hd, sym("and")) || al_eq(hd, sym("or")) || al_eq(hd, sym("not")))) {
      const p = xalContractProp(expr, vt, tsigs, tenv);
      const ko = (
        al_eq(hd, sym("not"))
          ? cons(true, [sym("bool")])
          : xalContractBoolOperands(args, vt, tsigs, tenv, null)
      );
      if (((p === null) || (head(ko) === null))) {
        return null;
      } else {
        return cons((al_eq(hd, sym("not")) ? sym("bool") : xalAndorKind(hd, tail(ko))), ("(decide (" + p + "))"));
      }
    } else if ((al_eq(hd, sym("i64-vec-len")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("i64vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i64vec"))))) {
        return cons(sym("int"), ("(aI64VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i64-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-make"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("int"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy(xalnTagP(r0, sym("int"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("i64vec"), ("(aI64VecMakeTyped " + tail(r0) + " " + tail(r1) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-ref"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i64vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy(xalnTagP(r0, sym("i64vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("int"), ("(aI64VecRefTyped " + tail(r0) + " " + tail(r1) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalI64vecSafeP(sym("i64-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i64vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        const r2 = xalContractTerm(nth(2n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("i64vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("i64vec"), ("(aI64VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i64-vec-sum")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("i64vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i64vec"))))) {
        return cons(sym("int"), ("(aSumInts " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("f32-vec-len")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("f32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("f32vec"))))) {
        return cons(sym("int"), ("(aF32VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("f32-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-make"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("int"));
        const s1 = xalContractAsFloat(nth(1n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) && al_truthy(xalnTagP(r0, sym("int"))) && (!(s1 === null)))) {
          return cons(sym("f32vec"), ("(aF32VecMakeTyped " + tail(r0) + " " + s1 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(fr(xalContractFloatList(lr, vt, tsigs, tenv, null))), cons(sym("f32vec"), ("[" + xalJoin(fr, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("f32-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("f32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int")), sym("f32vec"), sym("int"), sym("float"), "(aF32VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("f32vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        const s2 = xalContractAsFloat(nth(2n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(s2 === null)) &&
          al_truthy(xalnTagP(r0, sym("f32vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))))) {
          return cons(sym("f32vec"), ("(aF32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + s2 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-add")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-add"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("f32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("f32vec"), "(aF32VecAddTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-scale")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-scale"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("f32vec"));
        const s1 = xalContractAsFloat(nth(1n, args), vt, tsigs, tenv);
        if (((!(r0 === null)) && al_truthy(xalnTagP(r0, sym("f32vec"))) && (!(s1 === null)))) {
          return cons(sym("f32vec"), ("(aF32VecScaleTyped " + tail(r0) + " " + s1 + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("f32-vec-dot")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("f32-vec-dot"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("f32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("f32vec")), sym("f32vec"), sym("f32vec"), sym("float"), "(aF32VecDotTyped ");
      }
    } else if ((al_eq(hd, sym("f32-vec-sum")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("f32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("f32vec"))))) {
        return cons(sym("float"), ("(aF32VecSumTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i32-vec-len")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("i32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i32vec"))))) {
        return cons(sym("int"), ("(aI32VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("i32-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-make"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("int")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("i32vec"), "(aI32VecMakeTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(ir(xalContractIntList(lr, vt, tsigs, tenv, "aI32Wrap", null))), cons(sym("i32vec"), ("[" + xalJoin(ir, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("i32-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int")), sym("i32vec"), sym("int"), sym("int"), "(aI32VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i32vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        const r2 = xalContractTerm(nth(2n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("i32vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("i32vec"), ("(aI32VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("i32-vec-add")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-add"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("i32vec"), "(aI32VecAddTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-dot")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("i32-vec-dot"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("i32vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("i32vec")), sym("i32vec"), sym("i32vec"), sym("int"), "(aI32VecDotTyped ");
      }
    } else if ((al_eq(hd, sym("i32-vec-sum")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("i32vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("i32vec"))))) {
        return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aI32Wrap))"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("u8-vec-len")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("u8vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("u8vec"))))) {
        return cons(sym("int"), ("(aU8VecLenTyped " + tail(r) + ")"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("u8-vec-make")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-make"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("int")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int")), sym("int"), sym("int"), sym("u8vec"), "(aU8VecMakeTyped ");
      }
    } else if ((al_eq(hd, sym("u8-vec-from-list")) && (len_2 === 1n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-from-list"), args, vt))))) {
        return null;
      } else {
        return xalLetOkNil(lr(xalLiteralListElems(head(args)))(ir(xalContractIntList(lr, vt, tsigs, tenv, "aU8Wrap", null))), cons(sym("u8vec"), ("[" + xalJoin(ir, ", ") + "]")));
      }
    } else if ((al_eq(hd, sym("u8-vec-ref")) && (len_2 === 2n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-ref"), args, vt))))) {
        return null;
      } else {
        return xalnEmitBinop(xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("u8vec")), xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int")), sym("u8vec"), sym("int"), sym("int"), "(aU8VecRefTyped ");
      }
    } else if ((al_eq(hd, sym("u8-vec-set")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-set"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("u8vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        const r2 = xalContractTerm(nth(2n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("u8vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("u8vec"), ("(aU8VecSetTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("u8-vec-find")) && (len_2 === 3n))) {
      if ((!(al_truthy(xalVecSafeP(sym("u8-vec-find"), args, vt))))) {
        return null;
      } else {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, sym("u8vec"));
        const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, sym("int"));
        const r2 = xalContractTerm(nth(2n, args), vt, tsigs, tenv, sym("int"));
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          (!(r2 === null)) &&
          al_truthy(xalnTagP(r0, sym("u8vec"))) &&
          al_truthy(xalnTagP(r1, sym("int"))) &&
          al_truthy(xalnTagP(r2, sym("int"))))) {
          return cons(sym("int"), ("(aU8VecFindTyped " + tail(r0) + " " + tail(r1) + " " + tail(r2) + ")"));
        } else {
          return null;
        }
      }
    } else if ((al_eq(hd, sym("u8-vec-sum")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, sym("u8vec"));
      if (((!(r === null)) && al_truthy(xalnTagP(r, sym("u8vec"))))) {
        return cons(sym("int"), ("(aSumInts ((" + tail(r) + ").map aU8Wrap))"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("null")) && (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, null);
      if (((!(r === null)) && al_truthy(xalListKindP(head(r))))) {
        return cons(sym("bool"), ("(" + tail(r) + ").isEmpty"));
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("length")) || al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))) &&
      (len_2 === 1n))) {
      const r = xalContractTerm(head(args), vt, tsigs, tenv, null);
      if ((r === null)) {
        return null;
      } else if ((al_truthy(xalnTagP(r, sym("str"))) &&
        (al_eq(hd, sym("len")) || al_eq(hd, sym("string-length"))))) {
        return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").utf8ByteSize)"));
      } else if ((((al_eq(hd, sym("length")) || al_eq(hd, sym("len"))) && al_truthy(xalListKindP(head(r)))) ||
        (al_eq(hd, sym("len")) && al_truthy(xalTypedVecLenKindP(head(r)))))) {
        return cons(sym("int"), ("(Int.ofNat (" + tail(r) + ").length)"));
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("if")) && (len_2 === 3n))) {
      const condE = nth(0n, args);
      const pc = xalContractProp(condE, vt, tsigs, tenv);
      const vtT = xalVtAddNzFromPred(condE, vt);
      const vtF = xalVtAddNzFromPred([sym("not"), condE], vt);
      const rt0 = xalContractTerm(nth(1n, args), vtT, tsigs, tenv, expectedK);
      const expB = ((!(expectedK === null)) ? expectedK : ((rt0 === null) ? null : head(rt0)));
      const rf = xalContractTerm(nth(2n, args), vtF, tsigs, tenv, expB);
      const rt = (
        ((rt0 === null) && (!(rf === null)) && (expectedK === null))
          ? xalContractTerm(nth(1n, args), vtT, tsigs, tenv, head(rf))
          : rt0
      );
      if (((!(pc === null)) &&
        (!(rt === null)) &&
        (!(rf === null)) &&
        (!(xalKindJoin(head(rt), head(rf)) === null)))) {
        return cons(
          xalKindJoin(head(rt), head(rf)),
          ("(if _h : " + pc + " then " + tail(rt) + " else " + tail(rf) + ")")
        );
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
      (len_2 >= 2n) &&
      al_truthy(xalProperListP(head(args))))) {
      const seqP = al_eq(hd, sym("let*"));
      return xalLetOkNil((info(xalContractLetBinds(head(args), vt, tsigs, tenv, seqP, null, null, vt)))(), (() => {
        const pnames = al_at(info, 0n);
        const vstrs = al_at(info, 1n);
        const vt2 = al_at(info, 2n);
        const rbody = xalContractPrognTerm(tail(args), vt2, tsigs, tenv, expectedK);
        if ((rbody === null)) {
          return null;
        } else if ((al_truthy(seqP) || (pnames === null) || (tail(pnames) === null))) {
          return cons(head(rbody), xalTypedLetStarEmit(pnames, vstrs, tail(rbody)));
        } else {
          return cons(head(rbody), xalEmitParLetTemps(pnames, vstrs, tail(rbody), 0n, null));
        }
      })());
    } else if (((!(vmap === null)) && vmap.has(hd))) {
      const vi = vmap.get(hd);
      const tname = al_at(vi, 0n);
      const vname = al_at(vi, 1n);
      const ftypes = al_at(vi, 3n);
      const tps = al_at(vi, 4n);
      const cname = (xalLeanTypeIdent(tname) + "." + xalLeanVariantIdent(vname));
      if ((!(len_2 === xalProperListLen(ftypes)))) {
        return null;
      } else if ((tps === null)) {
        const fkinds = xalFieldKindsList(ftypes, smap, dmap, null);
        return xalLetOkNil((astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), cons(
          [sym("data"), tname, null],
          ((astrs === null) ? cname : ("(" + cname + " " + xalJoin(astrs, " ") + ")"))
        ));
      } else {
        const expTargs = (
          (pairp(expectedK) &&
            al_truthy(xalnTagP(expectedK, sym("data"))) &&
            al_eq(head(tail(expectedK)), tname))
            ? xalKindTargs(expectedK)
            : null
        );
        if ((!(expTargs === null))) {
          const tpEnv = xalMakeTpEnv(tps, expTargs, new Map());
          const fkinds = xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, null);
          return xalLetOkNil((astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), (() => {
            const app = ((astrs === null) ? cname : (cname + " " + xalJoin(astrs, " ")));
            return cons(expectedK, ("(" + app + " : " + xalKindLeanType(expectedK) + ")"));
          })());
        } else {
          const ir = xalContractInferCtorArgs(args, ftypes, tps, new Map(), vt, tsigs, tenv, null);
          if ((head(ir) === null)) {
            return null;
          } else {
            const tpEnv = head(tail(ir));
            const astrs = tail(tail(ir));
            return xalLetOkNil((tr(xalResolveTargsFromMap(tps, tpEnv, null)))(), (() => {
              const rk = [sym("data"), tname, tr];
              const app = ((astrs === null) ? cname : (cname + " " + xalJoin(astrs, " ")));
              return cons(rk, ("(" + app + " : " + xalKindLeanType(rk) + ")"));
            })());
          }
        }
      }
    } else if (((!(sop === null)) && sop.has(hd))) {
      const opinfo = sop.get(hd);
      const okind = al_at(opinfo, 0n);
      const sn = al_at(opinfo, 1n);
      const tps = al_at(opinfo, 4n);
      if (al_eq(okind, sym("make"))) {
        const ftypes = al_at(opinfo, 3n);
        const mkname = (xalLeanTypeIdent(sn) + ".mk");
        if ((!(len_2 === xalProperListLen(ftypes)))) {
          return null;
        } else if ((tps === null)) {
          const fkinds = xalFieldKindsList(ftypes, smap, dmap, null);
          return xalLetOkNil((astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), cons(
            [sym("struct"), sn, null],
            ((astrs === null) ? mkname : ("(" + mkname + " " + xalJoin(astrs, " ") + ")"))
          ));
        } else {
          const expTargs = (
            (pairp(expectedK) &&
              al_truthy(xalnTagP(expectedK, sym("struct"))) &&
              al_eq(head(tail(expectedK)), sn))
              ? xalKindTargs(expectedK)
              : null
          );
          if ((!(expTargs === null))) {
            const tpEnv = xalMakeTpEnv(tps, expTargs, new Map());
            const fkinds = xalFieldKindsListIn(ftypes, tpEnv, smap, dmap, null);
            return xalLetOkNil((astrs(xalContractCallArgs(args, fkinds, vt, tsigs, tenv, null)))(), (() => {
              const app = ((astrs === null) ? mkname : (mkname + " " + xalJoin(astrs, " ")));
              return cons(expectedK, ("(" + app + " : " + xalKindLeanType(expectedK) + ")"));
            })());
          } else {
            const ir = xalContractInferCtorArgs(args, ftypes, tps, new Map(), vt, tsigs, tenv, null);
            if ((head(ir) === null)) {
              return null;
            } else {
              const tpEnv = head(tail(ir));
              const astrs = tail(tail(ir));
              return xalLetOkNil((tr(xalResolveTargsFromMap(tps, tpEnv, null)))(), (() => {
                const rk = [sym("struct"), sn, tr];
                const app = ((astrs === null) ? mkname : (mkname + " " + xalJoin(astrs, " ")));
                return cons(rk, ("(" + app + " : " + xalKindLeanType(rk) + ")"));
              })());
            }
          }
        }
      } else if ((al_eq(okind, sym("get")) && (len_2 === 1n))) {
        const r0 = xalContractTerm(head(args), vt, tsigs, tenv, null);
        if (((r0 === null) ||
          (!pairp(xalStripUtd(head(r0)))) ||
          (!(al_truthy(xalnTagP(xalStripUtd(head(r0)), sym("struct"))))) ||
          (!(al_eq(head(tail(xalStripUtd(head(r0)))), sn))))) {
          return null;
        } else {
          const tpEnv = xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(head(r0))), new Map());
          const fk0 = xalFieldTypeKindIn(al_at(opinfo, 3n), tpEnv, smap, dmap);
          const fk = ((tps === null) ? fk0 : xalUtdKind(fk0));
          return cons(fk, (tail(r0) + "." + xalLeanIdent(al_at(opinfo, 2n))));
        }
      } else if ((al_eq(okind, sym("set")) && (len_2 === 2n))) {
        const r0 = xalContractTerm(nth(0n, args), vt, tsigs, tenv, null);
        if (((r0 === null) ||
          (!pairp(xalStripUtd(head(r0)))) ||
          (!(al_truthy(xalnTagP(xalStripUtd(head(r0)), sym("struct"))))) ||
          (!(al_eq(head(tail(xalStripUtd(head(r0)))), sn))))) {
          return null;
        } else {
          const tpEnv = xalMakeTpEnv(tps, xalKindTargs(xalStripUtd(head(r0))), new Map());
          const fk = xalFieldTypeKindIn(al_at(opinfo, 3n), tpEnv, smap, dmap);
          const r1 = xalContractTerm(nth(1n, args), vt, tsigs, tenv, fk);
          if (((!(r1 === null)) && al_truthy(xalKindBoundaryOkP(head(r1), fk, true)))) {
            return cons(
              xalStripUtd(head(r0)),
              ("{ " + tail(r0) + " with " + xalLeanIdent(al_at(opinfo, 2n)) + " := " + tail(r1) + " }")
            );
          } else {
            return null;
          }
        }
      } else {
        return null;
      }
    } else if (tsigs.has(hd)) {
      const sig = tsigs.get(hd);
      const rk = head(sig);
      const pks = tail(sig);
      return xalLetOkNil((ra(xalContractCallArgs(args, pks, vt, tsigs, tenv, null)))(), (() => {
        const cname = (xalLeanIdent(hd) + "_typed");
        const astrs = ra;
        return cons(rk, ((astrs === null) ? cname : ("(" + cname + " " + xalJoin(astrs, " ") + ")")));
      })());
    } else {
      return null;
    }
  }
}

/** Translates a list of contract predicates into Lean `Prop` strings without threading refinements between siblings. */
export function xalContractPropList(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else {
    const p = xalContractProp(head(args), vt, tsigs, tenv);
    if ((p === null)) {
      return cons(null, null);
    } else {
      return xalContractPropList(tail(args), vt, tsigs, tenv, cons(p, acc));
    }
  }
}

/** Translates a conjunction of contract predicates left-to-right, threading earlier facts into `vt` for later conjuncts. */
export function xalContractPropAndList(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(true, reverse(acc));
  } else {
    const p = xalContractProp(head(args), vt, tsigs, tenv);
    if ((p === null)) {
      return cons(null, null);
    } else {
      return xalContractPropAndList(tail(args), xalVtAddNzFromPred(head(args), vt), tsigs, tenv, cons(p, acc));
    }
  }
}

/** Emits contract `and` via nested dependent `if _h : ... then ... else False` when later clauses call typed functions. */
export function xalContractPropAndDep(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if ((args === null)) {
    return "True";
  } else if ((tail(args) === null)) {
    return xalContractProp(head(args), vt, tsigs, tenv);
  } else {
    const p1 = xalContractProp(head(args), vt, tsigs, tenv);
    if ((p1 === null)) {
      return null;
    } else {
      const vt1 = xalVtAddNzFromPred(head(args), vt);
      const p2 = xalContractPropAndDep(tail(args), vt1, tsigs, tenv);
      if ((p2 === null)) {
        return null;
      } else {
        return ("(if _h : " + p1 + " then " + p2 + " else False)");
      }
    }
  }
}

/** Emits contract `or` via nested dependent `if _h : ... then True else ...` so negated earlier clauses refine later calls. */
export function xalContractPropOrDep(args: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if ((args === null)) {
    return "False";
  } else if ((tail(args) === null)) {
    return xalContractProp(head(args), vt, tsigs, tenv);
  } else {
    const p1 = xalContractProp(head(args), vt, tsigs, tenv);
    if ((p1 === null)) {
      return null;
    } else {
      const vt1 = xalVtAddNzFromPred([sym("not"), head(args)], vt);
      const p2 = xalContractPropOrDep(tail(args), vt1, tsigs, tenv);
      if ((p2 === null)) {
        return null;
      } else {
        return ("(if _h : " + p1 + " then True else " + p2 + ")");
      }
    }
  }
}

/** Translates a boolean contract formula (`requires`/`ensures`) into a Lean 4 `Prop` expression. */
export function xalContractProp(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  if (al_eq(expr, true)) {
    return "True";
  } else if ((expr === null)) {
    return "False";
  } else if (symbolp(expr)) {
    const k = vt.get(expr);
    if ((al_eq(k, sym("bool")) || al_eq(k, sym("tbool")))) {
      return (xalContractVar(expr, vt) + " = true");
    } else {
      return null;
    }
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else if ((!al_truthy(xalProperListP(expr)))) {
    return null;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    const len_2 = xalProperListLen(args);
    const cop = xalContractCmpPropOp(hd);
    if ((!(cop === null))) {
      if (((!(len_2 === 2n)) ||
        (al_truthy(xalFxCmpOpP(hd)) && (!(al_truthy(xalFix61ExprListP(args, vt))))))) {
        return null;
      } else {
        const r0a = xalContractTerm(nth(0n, args), vt, tsigs, tenv, null);
        const r1 = (
          (!(r0a === null))
            ? xalContractTerm(nth(1n, args), vt, tsigs, tenv, head(r0a))
            : xalContractTerm(nth(1n, args), vt, tsigs, tenv, null)
        );
        const r0 = (
          ((r0a === null) && (!(r1 === null)))
            ? xalContractTerm(nth(0n, args), vt, tsigs, tenv, head(r1))
            : r0a
        );
        if (((!(r0 === null)) &&
          (!(r1 === null)) &&
          al_truthy((
            (al_eq(hd, sym("eq")) || al_eq(hd, sym("equal")))
              ? (al_equal(head(r0), head(r1)) ? xalComparisonKindP(hd, head(r0), tenv) : null)
              : xalIntOperandPairOkP(head(r0), head(r1), xalFxCmpOpP(hd))
          )))) {
          const isFx = xalFxCmpOpP(hd);
          const s0 = (al_truthy(isFx) ? ("(aFxWrap " + tail(r0) + ")") : tail(r0));
          const s1 = (al_truthy(isFx) ? ("(aFxWrap " + tail(r1) + ")") : tail(r1));
          return (s0 + " " + cop + " " + s1);
        } else {
          return null;
        }
      }
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
      (len_2 >= 2n) &&
      al_truthy(xalProperListP(head(args))))) {
      const seqP = al_eq(hd, sym("let*"));
      return xalLetOkNil((info(xalContractLetBinds(head(args), vt, tsigs, tenv, seqP, null, null, vt)))(), (() => {
        const pnames = al_at(info, 0n);
        const vstrs = al_at(info, 1n);
        const vt2 = al_at(info, 2n);
        const pbody = xalContractPrognProp(tail(args), vt2, tsigs, tenv);
        if ((pbody === null)) {
          return null;
        } else if ((al_truthy(seqP) || (pnames === null) || (tail(pnames) === null))) {
          return xalTypedLetStarEmit(pnames, vstrs, pbody);
        } else {
          return xalEmitParLetTemps(pnames, vstrs, pbody, 0n, null);
        }
      })());
    } else if (al_eq(hd, sym("and"))) {
      if ((len_2 === 0n)) {
        return "True";
      } else if ((len_2 === 1n)) {
        return xalContractProp(head(args), vt, tsigs, tenv);
      } else if (al_truthy(xalExprHasTsigsCallP(tail(args), tsigs))) {
        return xalContractPropAndDep(args, vt, tsigs, tenv);
      } else {
        return xalLetOkNil((ps(xalContractPropAndList(args, vt, tsigs, tenv, null)))(), xalFoldInfix("∧", tail(ps), head(ps)));
      }
    } else if (al_eq(hd, sym("or"))) {
      if ((len_2 === 0n)) {
        return "False";
      } else if ((len_2 === 1n)) {
        return xalContractProp(head(args), vt, tsigs, tenv);
      } else if (al_truthy(xalExprHasTsigsCallP(tail(args), tsigs))) {
        return xalContractPropOrDep(args, vt, tsigs, tenv);
      } else {
        return xalLetOkNil((ps(xalContractPropList(args, vt, tsigs, tenv, null)))(), xalFoldInfix("∨", tail(ps), head(ps)));
      }
    } else if (al_eq(hd, sym("not"))) {
      if ((!(len_2 === 1n))) {
        return null;
      } else {
        const p = xalContractProp(head(args), vt, tsigs, tenv);
        if ((p === null)) {
          return null;
        } else {
          return ("(¬ (" + p + "))");
        }
      }
    } else if ((al_eq(hd, sym("if")) && (len_2 === 3n))) {
      const condE = nth(0n, args);
      const pc = xalContractProp(condE, vt, tsigs, tenv);
      const vtT = xalVtAddNzFromPred(condE, vt);
      const vtF = xalVtAddNzFromPred([sym("not"), condE], vt);
      const pt = xalContractProp(nth(1n, args), vtT, tsigs, tenv);
      const pf = xalContractProp(nth(2n, args), vtF, tsigs, tenv);
      if (((!(pc === null)) && (!(pt === null)) && (!(pf === null)))) {
        return ("(if _h : " + pc + " then " + pt + " else " + pf + ")");
      } else {
        return null;
      }
    } else {
      const rt = xalContractTerm(expr, vt, tsigs, tenv, sym("bool"));
      if (al_truthy(xalBoolishP(rt))) {
        return (tail(rt) + " = true");
      } else {
        return null;
      }
    }
  }
}

/** Emits `(_h_reqN : Prop)` hypothesis binders for a `<name>_spec` theorem while threading preconditions into `vt`. */
export function xalContractReqParams(reqs: unknown, idx: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((reqs === null)) {
    return cons(true, reverse(acc));
  } else {
    const p = xalContractProp(head(reqs), vt, tsigs, tenv);
    if ((p === null)) {
      return cons(null, null);
    } else {
      return xalContractReqParams(tail(reqs), al_wrap((idx + 1n)), xalVtAddNzFromPred(head(reqs), vt), tsigs, tenv, cons(("(_h_req" + String(idx) + " : " + p + ")"), acc));
    }
  }
}

/** Emits auto-discharged `(_h_reqN : Prop := by ...)` precondition binders on recursive/contracted `_typed` functions. */
export function xalRecReqBinders(reqs: unknown, idx: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((reqs === null)) {
    return cons(true, reverse(acc));
  } else {
    const p = xalContractProp(head(reqs), vt, tsigs, tenv);
    if ((p === null)) {
      return cons(null, null);
    } else {
      return xalRecReqBinders(tail(reqs), al_wrap((idx + 1n)), xalVtAddNzFromPred(head(reqs), vt), tsigs, tenv, cons(
        ("(_h_req" + String(idx) + " : " + p + " := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega))"),
        acc
      ));
    }
  }
}

/** Generates the ordered list of `_h_req0`, `_h_req1`, ... hypothesis names passed to a `_typed` call in its spec theorem. */
export function xalRecReqNames(reqs: unknown, idx: unknown, acc: unknown): unknown {
  if ((reqs === null)) {
    return reverse(acc);
  } else {
    return xalRecReqNames(tail(reqs), al_wrap((idx + 1n)), cons(("_h_req" + String(idx)), acc));
  }
}

/** Formats encoded Lean parameter variable names separated by spaces for function application. */
export function xalFmtParamNames(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return xalJoin(reverse(acc), " ");
  } else {
    return xalFmtParamNames(tail(params), cons(xalLeanVar(head(params)), acc));
  }
}

/** Iteratively checks whether any expression in a worklist mentions a target symbol (e.g. `result` in `ensures`). */
export function xalExprMentionsSymWork(work: unknown, target: unknown): unknown {
  if ((work === null)) {
    return null;
  } else {
    const cur = head(work);
    const rem = tail(work);
    if (symbolp(cur)) {
      if (al_eq(cur, target)) {
        return true;
      } else {
        return xalExprMentionsSymWork(rem, target);
      }
    } else if (pairp(cur)) {
      return xalExprMentionsSymWork(cons(head(cur), cons(tail(cur), rem)), target);
    } else {
      return xalExprMentionsSymWork(rem, target);
    }
  }
}

/** Collects transitive non-recursive `_typed` callees so non-recursive spec theorems can unfold them via `dsimp only`. */
export function xalCollectTypedCalleesLoop(work: unknown, cg: unknown, nf: unknown, tsigs: unknown, visited: unknown, acc: unknown): unknown {
  if ((work === null)) {
    return reverse(acc);
  } else {
    const cur = head(work);
    const rem = tail(work);
    if (visited.has(cur)) {
      return xalCollectTypedCalleesLoop(rem, cg, nf, tsigs, visited, acc);
    } else {
      const visited1 = mapPut(visited, cur, true);
      const callees = cg.get(cur);
      const work1 = xalAppendFast(callees, rem);
      const acc1 = ((tsigs.has(cur) && (!nf.has(cur))) ? cons((xalLeanIdent(cur) + "_typed"), acc) : acc);
      return xalCollectTypedCalleesLoop(work1, cg, nf, tsigs, visited1, acc1);
    }
  }
}

/** Emits a Lean `<name>_spec` theorem (plus `#print axioms`) proving a function's `ensures` contract under its `requires`. */
export function xalTryEmitSpecTheorem(lname: unknown, nm: unknown, params: unknown, pkinds: unknown, reqs: unknown, ens: unknown, retK: unknown, vt0: unknown, tsigs: unknown, tenv: unknown, cg: unknown, nf: unknown, isRec: unknown, hasReqs: unknown): unknown {
  if ((ens === null)) {
    return "";
  } else {
    const rparams = xalContractReqParams(reqs, 0n, vt0, tsigs, tenv, null);
    if ((head(rparams) === null)) {
      return "";
    } else {
      const resBinder = "__xal_result";
      const letBinder = (al_truthy(xalExprMentionsSymWork(ens, sym("result"))) ? resBinder : "_");
      const vtReq = xalVtAddNzFromPreds(reqs, vt0);
      const vtEns = mapPut(xalVtPutVar(vtReq, sym("result"), retK), 8n, resBinder);
      const epRes = xalContractPropList(ens, vtEns, tsigs, tenv, null);
      if ((head(epRes) === null)) {
        return "";
      } else {
        const eprops = tail(epRes);
        const ensProp = ((tail(eprops) === null) ? head(eprops) : xalFoldInfix("∧", tail(eprops), head(eprops)));
        const tpstr = xalFmtTypedParamsLoop(params, pkinds, null);
        const rstrs = tail(rparams);
        const allBinders = ((rstrs === null) ? tpstr : ((al_len(tpstr) === 0n) ? xalJoin(rstrs, " ") : (tpstr + " " + xalJoin(rstrs, " "))));
        const pnames = xalFmtParamNames(params, null);
        const rnames = (al_truthy(hasReqs) ? xalJoin(xalRecReqNames(reqs, 0n, null), " ") : "");
        const callArgs = (((al_len(pnames) === 0n) && (al_len(rnames) === 0n)) ? "" : ((al_len(pnames) === 0n) ? rnames : ((al_len(rnames) === 0n) ? pnames : (pnames + " " + rnames))));
        const callRhs = ((al_len(callArgs) === 0n) ? (lname + "_typed") : (lname + "_typed " + callArgs));
        const sigBinders = ((al_len(allBinders) === 0n) ? "" : (" " + allBinders));
        const unfoldCallees = (
          (al_truthy(isRec) || (cg === null))
            ? [(lname + "_typed")]
            : (() => {
              const cExtra = xalCollectCallsLoop(xalAppendFast(reqs, ens), tsigs, null);
              return xalCollectTypedCalleesLoop(xalAppendFast(cg.get(nm), cExtra), cg, nf, tsigs, mapPut(new Map(), nm, true), [(lname + "_typed")]);
            })()
        );
        const proofTac = (
          al_truthy(isRec)
            ? ("  fun_induction " + callRhs + " <;> (try simp_all +zetaDelta) <;>\n" + "    repeat (first | rfl | (split <;> try dsimp only) | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all +zetaDelta | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
            : ("  dsimp only [" + xalJoin(unfoldCallees, ", ") + "]; repeat (first | rfl | (split <;> try dsimp only) | apply And.intro | omega | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | simp_all | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega))\n")
        );
        return ("set_option linter.unusedSimpArgs false in\n" + "theorem " + lname + "_spec" + sigBinders + " :\n" + "    let " + letBinder + " := " + callRhs + "\n" + "    " + ensProp + " := by\n" + proofTac + "#print axioms " + lname + "_spec\n\n");
      }
    }
  }
}

/** Translates a single `decreases` expression into a Lean well-founded termination measure (`.toNat` or `sizeOf`). */
export function xalDecAtom(expr: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  const r = xalTypedExpr(expr, vt, tsigs, tenv, null, null);
  if ((r === null)) {
    return null;
  } else {
    const k = head(r);
    const s = tail(r);
    if (al_eq(k, sym("int"))) {
      if (numberp(expr)) {
        return ("Int.toNat " + s);
      } else {
        return (s + ".toNat");
      }
    } else if ((al_eq(k, sym("i64vec")) ||
      al_eq(k, sym("i32vec")) ||
      al_eq(k, sym("u8vec")) ||
      al_eq(k, sym("f32vec")) ||
      al_eq(k, sym("f64vec")) ||
      al_truthy(xalListKindP(k)) ||
      (pairp(k) && al_truthy(xalnTagP(k, sym("data")))))) {
      return ("sizeOf " + s);
    } else {
      return null;
    }
  }
}

/** `(>= m 0)` obligations for every int-kinded `decreases` measure (list/vector/ADT sizes are never negative). */
export function xalDecNonnegObligations(decs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((decs === null)) {
    return reverse(acc);
  } else {
    const r = xalTypedExpr(head(decs), vt, tsigs, tenv, null, null);
    return xalDecNonnegObligations(tail(decs), vt, tsigs, tenv, (((!(r === null)) && al_eq(head(r), sym("int"))) ? cons([sym(">="), head(decs), 0n], acc) : acc));
  }
}

/** Translates all expressions in a `(decreases ...)` clause into Lean termination measure components. */
export function xalDecList(decs: unknown, vt: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((decs === null)) {
    return cons(true, reverse(acc));
  } else {
    const a = xalDecAtom(head(decs), vt, tsigs, tenv);
    if ((a === null)) {
      return cons(null, null);
    } else {
      return xalDecList(tail(decs), vt, tsigs, tenv, cons(a, acc));
    }
  }
}

/** Emits Lean `termination_by` and `decreasing_by` clauses from a function's `decreases` measure expressions. */
export function xalEmitTerminationBy(decs: unknown, vt: unknown, tsigs: unknown, tenv: unknown): unknown {
  return xalLetOkNil((ms(xalDecList(decs, vt, tsigs, tenv, null)))(), (
    (ms === null)
      ? null
      : (() => {
        const meas = ((tail(ms) === null) ? head(ms) : ("(" + xalJoin(ms, ", ") + ")"));
        return ("\ntermination_by " + meas + "\ndecreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)");
      })()
  ));
}

/** Checks whether any parameter has an inductive `data` type, enabling structural recursion without `decreases`. */
export function xalHasDataParamP(pkinds: unknown): unknown {
  if ((pkinds === null)) {
    return null;
  } else {
    const k = head(pkinds);
    if ((pairp(k) && al_truthy(xalnTagP(k, sym("data"))))) {
      return true;
    } else {
      return xalHasDataParamP(tail(pkinds));
    }
  }
}

/** Removes a list of shadowed type-parameter symbols from a struct/data declaration map. */
export function xalMapDelSyms(m: unknown, syms: unknown): unknown {
  if (((syms === null) || (m === null))) {
    return m;
  } else {
    return xalMapDelSyms((m.has(head(syms)) ? mapDel(m, head(syms)) : m), tail(syms));
  }
}

/** Emits a native `<name>_typed` companion (and optional `<name>_spec` theorem); fails closed if a contracted fn cannot lower. */
export function xalTryEmitTypedDefun(d: unknown, tsigs: unknown, tenv: unknown, cg: unknown, nf: unknown, isRec: unknown, inMutual: unknown): unknown {
  const nm = al_at(d, 0n);
  const lname = xalLeanIdent(nm);
  const params = al_at(d, 1n);
  const body = al_at(d, 2n);
  const ptypes = al_at(d, 3n);
  const retTy = al_at(d, 4n);
  const reqs = al_at(d, 6n);
  const ens = al_at(d, 7n);
  const decs = al_at(d, 8n);
  const fnTparams = al_at(d, 12n);
  const hasEns = al_bool((!(ens === null)));
  const hasContract = ((!(reqs === null)) ? true : (al_truthy(hasEns) ? hasEns : al_bool((!(decs === null)))));
  const failMsg = ("Lean verify error: cannot extract contract for " + String(nm));
  const smap = xalMapDelSyms(xalTenvSmap(tenv), fnTparams);
  const dmap = xalMapDelSyms(xalTenvDmap(tenv), fnTparams);
  const tenv1 = ((fnTparams === null) ? tenv : [smap, dmap, xalTenvVmap(tenv), xalTenvSop(tenv)]);
  const retK = (((!(fnTparams === null)) && (!al_truthy(hasContract))) ? null : xalTypeKind(retTy, smap, dmap));
  if (((retK === null) || (body === null) || (al_truthy(isRec) && al_truthy(inMutual)))) {
    if (al_truthy(hasContract)) {
      return [null, failMsg, tsigs];
    } else {
      return [true, "", tsigs];
    }
  } else {
    const pksRes = xalTypedParamKinds(ptypes, smap, dmap, null);
    if ((head(pksRes) === null)) {
      if (al_truthy(hasContract)) {
        return [null, failMsg, tsigs];
      } else {
        return [true, "", tsigs];
      }
    } else {
      const pkinds = tail(pksRes);
      const recOk = ((!al_truthy(isRec)) ? true : ((!(decs === null)) ? true : xalHasDataParamP(pkinds)));
      if ((!al_truthy(recOk))) {
        if (al_truthy(hasContract)) {
          return [null, failMsg, tsigs];
        } else {
          return [true, "", tsigs];
        }
      } else {
        const allowBig = (pairp(retK) ? xalnTagP(retK, sym("struct")) : null);
        const vt0 = xalTypedBindVars(params, pkinds, new Map(), allowBig);
        const hasReqs = al_bool((!(reqs === null)));
        const rrRes = (al_truthy(hasReqs) ? xalRecReqBinders(reqs, 0n, vt0, tsigs, tenv1, null) : cons(true, null));
        if ((head(rrRes) === null)) {
          if (al_truthy(hasContract)) {
            return [null, failMsg, tsigs];
          } else {
            return [true, "", tsigs];
          }
        } else {
          const vt = xalVtAddNzFromPreds(reqs, vt0);
          const tsigsBody = mapPut(tsigs, nm, cons(retK, pkinds));
          const bres = xalTypedProgn(body, vt, tsigsBody, tenv1, retK);
          if (((bres === null) || (!(al_truthy(xalKindBoundaryOkP(head(bres), retK, null)))))) {
            if (al_truthy(hasContract)) {
              return [null, failMsg, tsigs];
            } else {
              return [true, "", tsigs];
            }
          } else {
            const measure = ((decs === null) ? "" : xalEmitTerminationBy(decs, vt, tsigsBody, tenv1));
            const termStr = (al_truthy(isRec) ? measure : "");
            if ((measure === null)) {
              if (al_truthy(hasContract)) {
                return [null, failMsg, tsigs];
              } else {
                return [true, "", tsigs];
              }
            } else {
              const tpstr = xalFmtTypedParamsLoop(params, pkinds, null);
              const rrstrs = tail(rrRes);
              const allPstr = ((rrstrs === null) ? tpstr : ((al_len(tpstr) === 0n) ? xalJoin(rrstrs, " ") : (tpstr + " " + xalJoin(rrstrs, " "))));
              const rstr = xalKindLeanType(retK);
              const emitBody = tail(bres);
              const tdef = (
                (al_len(allPstr) === 0n)
                  ? ("def " + lname + "_typed : " + rstr + " :=\n  " + emitBody + termStr + "\n\n")
                  : ("def " + lname + "_typed " + allPstr + " : " + rstr + " :=\n  " + emitBody + termStr + "\n\n")
              );
              const mens = xalDecNonnegObligations(decs, vt0, tsigsBody, tenv1, null);
              const specEns = xalAppendFast(ens, mens);
              const specThm = xalTryEmitSpecTheorem(lname, nm, params, pkinds, reqs, specEns, retK, vt0, tsigsBody, tenv1, cg, nf, isRec, hasReqs);
              if (((!(specEns === null)) && (al_len(specThm) === 0n))) {
                return [null, failMsg, tsigs];
              } else {
                return [true, (tdef + specThm), tsigsBody];
              }
            }
          }
        }
      }
    }
  }
}

/** Emits a non-recursive `AVal` function (with i64 guards) plus optional `_int`, `_typed`, and `_spec` companions. */
export function xalEmitNonfuelDefun(d: unknown, nf: unknown, tsigs: unknown, tenv: unknown, cg: unknown): unknown {
  const tres = xalTryEmitTypedDefun(d, tsigs, tenv, cg, nf, null, null);
  if ((al_at(tres, 0n) === null)) {
    return tres;
  } else {
    const nm = al_at(d, 0n);
    const lname = xalLeanIdent(nm);
    const params = al_at(d, 1n);
    const body = al_at(d, 2n);
    const smap = xalTenvSmap(tenv);
    const dmap = xalTenvDmap(tenv);
    const doc = xalEmitDefunDoc(d, smap, dmap);
    const pstr = xalFmtParamsLoop(params, "AVal", null);
    const bstr = xalFnI64Guard(d, xalEmitProgn(body, nf, null, tenv, params));
    const head_2 = (doc + (
      (al_len(pstr) === 0n)
        ? ("def " + lname + " : AVal :=\n  " + bstr + "\n\n")
        : ("def " + lname + " " + pstr + " : AVal :=\n  " + bstr + "\n\n")
    ));
    const ihead = (
      al_truthy(xalDefunPureIntP(d))
        ? (() => {
          const ipstr = xalFmtParamsLoop(params, "Int", null);
          const ibstr = xalEmitIntExpr(head(body));
          if ((al_len(ipstr) === 0n)) {
            return ("def " + lname + "_int : Int :=\n  " + ibstr + "\n\n");
          } else {
            return ("def " + lname + "_int " + ipstr + " : Int :=\n  " + ibstr + "\n\n");
          }
        })()
        : ""
    );
    return [true, (head_2 + ihead + al_at(tres, 1n)), al_at(tres, 2n)];
  }
}

/** Emits a fuel-indexed recursive `AVal` function matching `fuel` (`0 => AVal.nil | fuel + 1 => ...`) for a `mutual` block. */
export function xalEmitMutualDefun(d: unknown, nf: unknown, tenv: unknown): unknown {
  const nm = al_at(d, 0n);
  const lname = xalLeanIdent(nm);
  const params = al_at(d, 1n);
  const body = al_at(d, 2n);
  const smap = xalTenvSmap(tenv);
  const dmap = xalTenvDmap(tenv);
  const doc = xalEmitDefunDoc(d, smap, dmap);
  const pstr = xalFmtParamsLoop(params, "AVal", null);
  const bstr = xalFnI64Guard(d, xalEmitProgn(body, nf, null, tenv, params));
  const sig = ((al_len(pstr) === 0n) ? "(fuel : Nat)" : ("(fuel : Nat) " + pstr));
  return (doc + "def " + lname + " " + sig + " : AVal :=\n" + "  match fuel with\n" + "  | 0 => AVal.nil\n" + "  | fuel + 1 =>\n" + "    " + bstr + "\n\n");
}

/** Emits a non-cyclic `AVal` wrapper function that forwards `(fuel : Nat)` to recursive callees without decrementing it. */
export function xalEmitWrapperDefun(d: unknown, nf: unknown, tenv: unknown): unknown {
  const nm = al_at(d, 0n);
  const lname = xalLeanIdent(nm);
  const params = al_at(d, 1n);
  const body = al_at(d, 2n);
  const smap = xalTenvSmap(tenv);
  const dmap = xalTenvDmap(tenv);
  const doc = xalEmitDefunDoc(d, smap, dmap);
  const pstr = xalFmtParamsLoop(params, "AVal", null);
  const bstr = xalFnI64Guard(d, xalEmitProgn(body, nf, null, tenv, params));
  const sig = ((al_len(pstr) === 0n) ? "(fuel : Nat)" : ("(fuel : Nat) " + pstr));
  return (doc + "def " + lname + " " + sig + " : AVal :=\n  " + bstr + "\n\n");
}

/** Emit one non-fuel Lean definition inside a scratch arena and return its Lean text plus any newly registered typed signature entry. */
export function xalEmitNonfuelDefunArena(d: unknown, nf: unknown, tsigs: unknown, tenv: unknown, cg: unknown): unknown {
  {
    // with-arena
    const res = xalEmitNonfuelDefun(d, nf, tsigs, tenv, cg);
    if ((al_at(res, 0n) === null)) {
      return [null, al_at(res, 1n), null];
    } else {
      const nm = al_at(d, 0n);
      const ts2 = al_at(res, 2n);
      const sig = (((!(al_eq(ts2, tsigs))) && ts2.has(nm)) ? cons(nm, ts2.get(nm)) : null);
      return [true, al_at(res, 1n), sig];
    }
  }
}

/** Emits all acyclic non-fuel definitions in topological order while accumulating typed signatures in `tsigs`. */
export function xalEmitNonfuelDefunsLoop(defuns: unknown, nf: unknown, tsigs: unknown, tenv: unknown, cg: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return [true, bytesConcat(reverse(acc)), tsigs];
  } else {
    const res = xalEmitNonfuelDefunArena(head(defuns), nf, tsigs, tenv, cg);
    if ((al_at(res, 0n) === null)) {
      return [null, al_at(res, 1n), tsigs];
    } else {
      const sig = al_at(res, 2n);
      const tsigs2 = ((sig === null) ? tsigs : mapPut(tsigs, head(sig), tail(sig)));
      return xalEmitNonfuelDefunsLoop(tail(defuns), nf, tsigs2, tenv, cg, cons(al_at(res, 1n), acc));
    }
  }
}

/** Emits either a mutual-block (`kind=2`) or wrapper-block list of fuel-indexed `AVal` functions. */
export function xalEmitDefunsLoop(defuns: unknown, kind: unknown, nf: unknown, tenv: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = (() => {
      switch (kind) {
        case 2n:
        {
          return xalEmitMutualDefun(head(defuns), nf, tenv);
        }
        default:
        {
          return xalEmitWrapperDefun(head(defuns), nf, tenv);
        }
      }
    })();
    return xalEmitDefunsLoop(tail(defuns), kind, nf, tenv, cons(s, acc));
  }
}

/** Attempt typed Lean emission for a recursive or mutual function inside a scratch arena, returning its Lean text and newly registered signature if accepted. */
export function xalEmitRecTypedArena(d: unknown, cyc: unknown, cg: unknown, nf: unknown, tsigs: unknown, tenv: unknown): unknown {
  {
    // with-arena
    const nm = al_at(d, 0n);
    const isRec = al_bool(cyc.has(nm));
    const inMut = al_eq(cyc.get(nm), sym("mutual"));
    const res = xalTryEmitTypedDefun(d, tsigs, tenv, cg, nf, isRec, inMut);
    if ((al_at(res, 0n) === null)) {
      return [null, al_at(res, 1n), null];
    } else {
      const ts2 = al_at(res, 2n);
      const sig = (((!(al_eq(ts2, tsigs))) && ts2.has(nm)) ? cons(nm, ts2.get(nm)) : null);
      return [true, al_at(res, 1n), sig];
    }
  }
}

/** Attempts to emit native `_typed` companions and `_spec` theorems for fuel-indexed functions (via `decreases` or structural ADT). */
export function xalEmitRecTypedLoop(defuns: unknown, cyc: unknown, cg: unknown, nf: unknown, tsigs: unknown, tenv: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return [true, bytesConcat(reverse(acc)), tsigs];
  } else {
    const res = xalEmitRecTypedArena(head(defuns), cyc, cg, nf, tsigs, tenv);
    if ((al_at(res, 0n) === null)) {
      return [null, al_at(res, 1n), tsigs];
    } else {
      const sig = al_at(res, 2n);
      const tsigs2 = ((sig === null) ? tsigs : mapPut(tsigs, head(sig), tail(sig)));
      return xalEmitRecTypedLoop(tail(defuns), cyc, cg, nf, tsigs2, tenv, cons(al_at(res, 1n), acc));
    }
  }
}

/**
 * Law / verify-theorem emission
 * Checks whether both sides of a `law`/`verify-theorem` stay within pure-Int arithmetic to select `Int` vs `AVal` binders.
 */
export function xalLawIsIntP(vars: unknown, lhs: unknown, rhs: unknown): unknown {
  return (al_truthy(xalPureIntExprP(lhs, vars)) ? xalPureIntExprP(rhs, vars) : null);
}

/** Collects transitive non-fuel user-defined function names called by a law so Lean's `simp` can unfold them safely. */
export function xalLawCalleesBfs(work: unknown, cg: unknown, nf: unknown, seen: unknown, acc: unknown): unknown {
  if ((work === null)) {
    return reverse(acc);
  } else {
    const fn = head(work);
    const rem = tail(work);
    if ((seen.has(fn) || nf.has(fn))) {
      return xalLawCalleesBfs(rem, cg, nf, seen, acc);
    } else {
      const next = cg.get(fn);
      return xalLawCalleesBfs(xalRevAppend(next, rem), cg, nf, mapPut(seen, fn, true), cons(xalLeanIdent(fn), acc));
    }
  }
}

/** Emits a `theorem law_<name>` equality proof (with `#print axioms`) over either unboxed `Int` or `AVal` parameters. */
export function xalEmitLaw(form: unknown, nf: unknown, defMap: unknown, cg: unknown, tenv: unknown): unknown {
  const lname = xalLeanIdent(nth(1n, form));
  const vars = nth(2n, form);
  const lhs = nth(3n, form);
  const rhs = nth(4n, form);
  const isInt = (
    al_truthy(xalProperListP(vars))
      ? (al_truthy(xalAllSymbolsP(vars)) ? xalLawIsIntP(vars, lhs, rhs) : null)
      : null
  );
  if (al_truthy(isInt)) {
    const pstr = xalFmtParamsLoop(vars, "Int", null);
    const lstr = xalEmitExpr(lhs, nf, vars, tenv, vars);
    const rstr = xalEmitExpr(rhs, nf, vars, tenv, vars);
    return ("set_option linter.unusedSimpArgs false in\n" + "theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  first\n" + "  | simp [Int.mul_add, Int.add_mul, Int.add_assoc, Int.add_comm, Int.mul_comm, Int.mul_assoc]\n" + "  | (simp; omega)\n" + "#print axioms law_" + lname + "\n\n");
  } else {
    const pstr = xalFmtParamsLoop(vars, "AVal", null);
    const lstr = xalEmitExpr(lhs, nf, null, tenv, vars);
    const rstr = xalEmitExpr(rhs, nf, null, tenv, vars);
    const direct = xalCollectCallsLoop([lhs, rhs], defMap, null);
    const unfolds = ((direct === null) ? null : xalLawCalleesBfs(direct, cg, nf, new Map(), null));
    if ((unfolds === null)) {
      return ("theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  simp\n" + "#print axioms law_" + lname + "\n\n");
    } else {
      return ("set_option linter.unusedSimpArgs false in\n" + "theorem law_" + lname + " " + pstr + " :\n" + "    " + lstr + " = " + rstr + " := by\n" + "  simp [" + xalJoin(unfolds, ", ") + "]\n" + "#print axioms law_" + lname + "\n\n");
    }
  }
}

/** Emits Lean theorem blocks for all collected `law`, `bidi-law`, and `verify-theorem` declarations. */
export function xalEmitLawsLoop(laws: unknown, nf: unknown, defMap: unknown, cg: unknown, tenv: unknown, acc: unknown): unknown {
  if ((laws === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalEmitLawsLoop(tail(laws), nf, defMap, cg, tenv, cons(xalEmitLaw(head(laws), nf, defMap, cg, tenv), acc));
  }
}

/** Partitions functions into non-fuel, mutual-fuel, and wrapper-fuel buckets for Lean emission ordering. */
export function xalSplitDefunsLoop(defuns: unknown, nf: unknown, mut: unknown, nonf: unknown, mutf: unknown, wrapf: unknown): unknown {
  if ((defuns === null)) {
    return [reverse(nonf), reverse(mutf), reverse(wrapf)];
  } else {
    const d = head(defuns);
    const nm = al_at(d, 0n);
    if ((!nf.has(nm))) {
      return xalSplitDefunsLoop(tail(defuns), nf, mut, cons(d, nonf), mutf, wrapf);
    } else if (mut.has(nm)) {
      return xalSplitDefunsLoop(tail(defuns), nf, mut, nonf, cons(d, mutf), wrapf);
    } else {
      return xalSplitDefunsLoop(tail(defuns), nf, mut, nonf, mutf, cons(d, wrapf));
    }
  }
}

/**
 * F6 Audit Validation: Duplicate Match Pattern Vars & Post-Sanitization Identifier Collisions
 * Validates each arm of an `(or ...)` pattern independently against outer pattern variables for duplicates.
 */
export function xalCheckDupPvarsOr(arms: unknown, seen: unknown, vmap: unknown, smap: unknown): unknown {
  if ((arms === null)) {
    return cons(true, seen);
  } else {
    return xalLetOk((r(xalCheckDupPvarsPat(head(arms), seen, vmap, smap)))(), xalCheckDupPvarsOr(tail(arms), seen, vmap, smap));
  }
}

/**
 * Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative), mirroring
 * the compiler's binder-consistency rule.
 */
export function xalOrAltVars(pat: unknown, vmap: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) ||
      ((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return acc;
    } else {
      return mapPut(acc, pat, true);
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
      return acc;
    } else if (al_eq(head(pat), sym("or"))) {
      if (pairp(tail(pat))) {
        return xalOrAltVars(head(tail(pat)), vmap, acc);
      } else {
        return acc;
      }
    } else {
      return xalOrAltVarsList(tail(pat), vmap, acc);
    }
  } else {
    return acc;
  }
}

/** Folds `xal-or-alt-vars` over the sub-patterns of a compound pattern. */
export function xalOrAltVarsList(pats: unknown, vmap: unknown, acc: unknown): unknown {
  if (pairp(pats)) {
    return xalOrAltVarsList(tail(pats), vmap, xalOrAltVars(head(pats), vmap, acc));
  } else {
    return acc;
  }
}

/** Tests whether every key of a variable list is present in a variable map. */
export function xalKeysInP(ks: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (m.has(head(ks))) {
    return xalKeysInP(tail(ks), m);
  } else {
    return null;
  }
}

/**
 * Rejects an empty `(or)` and `or` alternatives that bind different variables (the compiler's compile errors), so
 * an alternative's body can never silently read an outer binding.
 */
export function xalCheckOrAltsSym(arms: unknown, vmap: unknown): unknown {
  if ((arms === null)) {
    return cons(null, "Match error: invalid or-pattern");
  } else {
    const ref = xalOrAltVars(head(arms), vmap, new Map());
    return xalCheckOrAltsSymLoop(tail(arms), vmap, ref);
  }
}

/** Compares each remaining `or` alternative's bound-variable set with the first alternative's. */
export function xalCheckOrAltsSymLoop(arms: unknown, vmap: unknown, ref: unknown): unknown {
  if ((arms === null)) {
    return cons(true, null);
  } else {
    const vs = xalOrAltVars(head(arms), vmap, new Map());
    if (((al_len(vs) === al_len(ref)) && al_truthy(xalKeysInP(mapKeys(vs), ref)))) {
      return xalCheckOrAltsSymLoop(tail(arms), vmap, ref);
    } else {
      return cons(null, "Match error: or-pattern alternatives must bind identical variables");
    }
  }
}

/** Checks a sequence of sub-patterns for duplicate variable bindings after Lean identifier sanitization. */
export function xalCheckDupPvarsList(pats: unknown, seen: unknown, vmap: unknown, smap: unknown): unknown {
  if ((pats === null)) {
    return cons(true, seen);
  } else {
    return xalLetOk((r(xalCheckDupPvarsPat(head(pats), seen, vmap, smap)))(), xalCheckDupPvarsList(tail(pats), r, vmap, smap));
  }
}

/** Rejects duplicate pattern variables (including post-sanitization Lean ident collisions) within a single `match` pattern. */
export function xalCheckDupPvarsPat(pat: unknown, seen: unknown, vmap: unknown, smap: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return cons(true, seen);
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) ||
      ((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return cons(true, seen);
    } else {
      const lid = xalLeanIdent(pat);
      if (seen.has(lid)) {
        return cons(
          null,
          ("Match error: duplicate pattern variable '" + String(pat) + "' (Lean ident '" + lid + "')")
        );
      } else {
        return cons(true, mapPut(seen, lid, String(pat)));
      }
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    const hd = head(pat);
    const args = tail(pat);
    if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
      return cons(true, seen);
    } else if (al_eq(hd, sym("or"))) {
      return xalLetOk((_sym(xalCheckOrAltsSym(args, vmap)))(), xalCheckDupPvarsOr(args, seen, vmap, smap));
    } else {
      return xalCheckDupPvarsList(args, seen, vmap, smap);
    }
  } else {
    return cons(true, seen);
  }
}

/** Flattens `(or ...)` patterns in `match` clauses into `(vec pat has-guard from-or)` entries for exhaustiveness checking. */
export function xalExpandMatchClausesChkWork(work: unknown, acc: unknown): unknown {
  if ((work === null)) {
    return cons(true, reverse(acc));
  } else {
    const item = head(work);
    const cl = al_at(item, 0n);
    const fromOr = al_at(item, 1n);
    const sr = xalSplitMatchClause(cl);
    if ((al_at(sr, 0n) === null)) {
      return cons(null, null);
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const topOr = (pairp(pat) ? (al_truthy(xalProperListP(pat)) ? xalnTagP(pat, sym("or")) : null) : null);
      const nestedOr = ((!al_truthy(topOr)) ? xalPatHasOrP(pat) : null);
      if ((al_truthy(topOr) || al_truthy(nestedOr))) {
        const alts = (al_truthy(topOr) ? tail(pat) : xalDistPatOr(pat, 64n));
        if ((alts === null)) {
          return cons(null, null);
        } else {
          return xalExpandMatchClausesChkWork(xalMatchExpandOrTaggedRev(reverse(alts), tail(cl), tail(work)), acc);
        }
      } else {
        return xalExpandMatchClausesChkWork(tail(work), cons([pat, hasg, fromOr], acc));
      }
    }
  }
}

/** Tags and expands raw `match` clauses before running the static exhaustiveness check. */
export function xalExpandMatchClausesChk(clauses: unknown, acc: unknown): unknown {
  return xalExpandMatchClausesChkWork(xalTagMatchClauses(clauses, null, null), acc);
}

/** Tests whether a pattern matches a literal boolean (`t`, `nil`, `'t`, or `'nil`). */
export function xalPatBoolLitP(pat: unknown): unknown {
  return (
    (pat === null)
      ? true
      : (
        al_eq(pat, true)
          ? true
          : (
            pairp(pat)
              ? (
                al_truthy(xalProperListP(pat))
                  ? (
                    al_truthy(xalnTagP(pat, sym("quote")))
                      ? (
                        al_bool((xalProperListLen(pat) === 2n)) &&
                        (al_bool((head(tail(pat)) === null)) || al_eq(head(tail(pat)), true))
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

/** Identifies the parent `data` type name if a pattern matches a declared ADT constructor. */
export function xalPatAdtType(pat: unknown, vmap: unknown): unknown {
  if ((symbolp(pat) && (!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
    return al_at(vmap.get(pat), 0n);
  } else if ((pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    symbolp(head(pat)) &&
    (!(vmap === null)) &&
    vmap.has(head(pat)))) {
    return al_at(vmap.get(head(pat)), 0n);
  } else {
    return null;
  }
}

/** Walks expanded `match` arms to enforce exhaustiveness for ADTs (including nested multi-field ADTs), booleans, and `:when`-guarded matches. */
export function xalMatchExhaustStep(cls: unknown, hasAdt: unknown, covWild: unknown, ungBt: unknown, ungBf: unknown, sawGuard: unknown, prevCov: unknown, adtType: unknown, mixedAdt: unknown, ungAdts: unknown, ungPats: unknown, onlyBool: unknown, tenv: unknown): unknown {
  if ((cls === null)) {
    const vmap = xalTenvVmap(tenv);
    const dmap = xalTenvDmap(tenv);
    const adtCov = (
      (!(adtType === null))
        ? (
          (!al_truthy(mixedAdt))
            ? (
              (!(dmap === null))
                ? (
                  dmap.has(adtType)
                    ? al_or(
                      xalAllVariantsCoveredP(al_at(dmap.get(adtType), 1n), ungAdts),
                      () => xalAdtPatsExhaustiveP(adtType, reverse(ungPats), tenv)
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    const boolCov = (al_truthy(onlyBool) ? (al_truthy(ungBt) ? ungBf : null) : null);
    if (al_truthy(sawGuard)) {
      if ((al_truthy(covWild) || al_truthy(adtCov) || al_truthy(boolCov))) {
        return cons(true, null);
      } else {
        return cons(null, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)");
      }
    } else if ((al_truthy(hasAdt) && (!al_truthy(covWild)) && (!al_truthy(adtCov)))) {
      return cons(null, "Lean verify error: non-exhaustive ADT match");
    } else if ((al_truthy(onlyBool) &&
      (al_truthy(ungBt) || al_truthy(ungBf)) &&
      (!al_truthy(covWild)) &&
      (!al_truthy(boolCov)))) {
      return cons(null, "Lean verify error: non-exhaustive Bool match");
    } else {
      return cons(true, null);
    }
  } else {
    const item = head(cls);
    const pat = al_at(item, 0n);
    const hasg = al_at(item, 1n);
    const fromOr = al_at(item, 2n);
    const isOrTElse = (al_truthy(fromOr) ? xalPatOrLitTP(pat) : null);
    if ((al_truthy(hasAdt) && al_truthy(isOrTElse))) {
      return cons(null, "Lean verify error: t inside (or ...) is not an ADT wildcard");
    } else {
      const isLast = al_bool((tail(cls) === null));
      const vmap = xalTenvVmap(tenv);
      const dmap = xalTenvDmap(tenv);
      const irref = (al_truthy(isOrTElse) ? null : xalPatIrrefutableP(pat, tenv));
      const atp = xalPatAdtType(pat, vmap);
      const nadt = ((adtType === null) ? atp : adtType);
      const nmixed = (
        al_truthy(mixedAdt)
          ? mixedAdt
          : (
            al_bool((!(adtType === null))) &&
            (al_bool((!(atp === null))) && al_bool((!(al_eq(adtType, atp)))))
          )
      );
      const adtDone = (
        (!(nadt === null))
          ? (
            (!al_truthy(nmixed))
              ? (
                (!(dmap === null))
                  ? (
                    dmap.has(nadt)
                      ? al_or(
                        xalAllVariantsCoveredP(al_at(dmap.get(nadt), 1n), ungAdts),
                        () => xalAdtPatsExhaustiveP(nadt, reverse(ungPats), tenv)
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      const nowPrev = (
        al_truthy(prevCov)
          ? prevCov
          : (
            al_truthy(covWild)
              ? covWild
              : (
                al_truthy(adtDone)
                  ? adtDone
                  : (al_truthy(onlyBool) ? (al_truthy(ungBt) ? ungBf : null) : null)
              )
          )
      );
      if (al_truthy(hasg)) {
        if ((al_truthy(isLast) && (!al_truthy(nowPrev)))) {
          return cons(null, "Lean verify error: non-exhaustive match (guarded arm requires unguarded fallback)");
        } else {
          const nb = (al_truthy(onlyBool) ? (al_truthy(irref) ? irref : xalPatBoolLitP(pat)) : null);
          return xalMatchExhaustStep(tail(cls), hasAdt, covWild, ungBt, ungBf, true, nowPrev, nadt, nmixed, ungAdts, ungPats, nb, tenv);
        }
      } else {
        const isWc = (
          al_truthy(irref)
            ? irref
            : (al_truthy(hasAdt) ? (al_bool((!al_truthy(fromOr))) && al_eq(pat, true)) : null)
        );
        const bl = xalPatBoolLit(pat);
        const nbt = (al_truthy(ungBt) ? ungBt : al_eq(bl, sym("bool_true")));
        const nbf = (al_truthy(ungBf) ? ungBf : al_eq(bl, sym("bool_false")));
        const cv = xalPatTopCtorCovered(pat, tenv);
        const nuadts = ((cv === null) ? ungAdts : mapPut(ungAdts, cv, true));
        const nb = (al_truthy(onlyBool) ? (al_truthy(isWc) ? isWc : al_bool((!(bl === null)))) : null);
        return xalMatchExhaustStep(tail(cls), hasAdt, (al_truthy(covWild) ? covWild : isWc), nbt, nbf, sawGuard, nowPrev, nadt, nmixed, nuadts, cons(pat, ungPats), nb, tenv);
      }
    }
  }
}

/**
 * Proves two patterns can never match the same value (different constructors, literals or vector arities at some
 * common position); nil means they may overlap.
 */
export function xalPatsDisjointP(p1: unknown, p2: unknown, vmap: unknown): unknown {
  const c1 = xalPatCtorName(p1, vmap);
  const c2 = xalPatCtorName(p2, vmap);
  if (((!(c1 === null)) && (!(c2 === null)))) {
    if (al_eq(c1, c2)) {
      return (pairp(p1) ? (pairp(p2) ? xalPatsDisjointListP(tail(p1), tail(p2), vmap) : null) : null);
    } else {
      return true;
    }
  } else if ((numberp(p1) && numberp(p2))) {
    return al_bool((!(al_equal(p1, p2))));
  } else if ((stringp(p1) && stringp(p2))) {
    return al_bool((!(al_equal(p1, p2))));
  } else if ((((p1 === null) && al_eq(p2, true)) || (al_eq(p1, true) && (p2 === null)))) {
    return true;
  } else if ((pairp(p1) &&
    pairp(p2) &&
    al_eq(head(p1), sym("cons")) &&
    al_eq(head(p2), sym("cons")) &&
    (xalProperListLen(p1) === 3n) &&
    (xalProperListLen(p2) === 3n))) {
    return xalPatsDisjointListP(tail(p1), tail(p2), vmap);
  } else if ((pairp(p1) &&
    pairp(p2) &&
    al_eq(head(p1), sym("vec")) &&
    al_eq(head(p2), sym("vec")) &&
    al_truthy(xalProperListP(p1)) &&
    al_truthy(xalProperListP(p2)))) {
    if ((xalProperListLen(p1) === xalProperListLen(p2))) {
      return xalPatsDisjointListP(tail(p1), tail(p2), vmap);
    } else {
      return true;
    }
  } else if ((pairp(p1) &&
    pairp(p2) &&
    al_eq(head(p1), sym("list")) &&
    al_eq(head(p2), sym("list")) &&
    al_truthy(xalProperListP(p1)) &&
    al_truthy(xalProperListP(p2)))) {
    if ((xalProperListLen(p1) === xalProperListLen(p2))) {
      return xalPatsDisjointListP(tail(p1), tail(p2), vmap);
    } else {
      return true;
    }
  } else if (((al_truthy(xalPatSeqKindP(p1, sym("list"))) && al_truthy(xalPatSeqKindP(p2, sym("vec")))) ||
    (al_truthy(xalPatSeqKindP(p1, sym("vec"))) && al_truthy(xalPatSeqKindP(p2, sym("list")))))) {
    return true;
  } else {
    return null;
  }
}

/** Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap. */
export function xalPatSeqKindP(p: unknown, kind: unknown): unknown {
  return (
    pairp(p)
      ? (
        symbolp(head(p))
          ? (
            al_eq(kind, sym("vec"))
              ? al_eq(head(p), sym("vec"))
              : (al_eq(head(p), sym("cons")) || al_eq(head(p), sym("list")))
          )
          : null
      )
      : null
  );
}

/** Tests whether some pair of corresponding sub-patterns is disjoint. */
export function xalPatsDisjointListP(ps1: unknown, ps2: unknown, vmap: unknown): unknown {
  if (((!pairp(ps1)) || (!pairp(ps2)))) {
    return null;
  } else if (al_truthy(xalPatsDisjointP(head(ps1), head(ps2), vmap))) {
    return true;
  } else {
    return xalPatsDisjointListP(tail(ps1), tail(ps2), vmap);
  }
}

/** Returns the ADT constructor a pattern requires (nullary symbol or constructor head), or nil. */
export function xalPatCtorName(pat: unknown, vmap: unknown): unknown {
  if ((vmap === null)) {
    return null;
  } else if ((symbolp(pat) && (!(pat === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))) {
    return pat;
  } else if ((pairp(pat) && symbolp(head(pat)) && vmap.has(head(pat)))) {
    return head(pat);
  } else {
    return null;
  }
}

/** Tests whether an alternative is disjoint from every alternative in a list. */
export function xalPatDisjointAllP(p: unknown, ps: unknown, vmap: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xalPatsDisjointP(p, head(ps), vmap))) {
    return xalPatDisjointAllP(p, tail(ps), vmap);
  } else {
    return null;
  }
}

/** Tests whether the alternatives of an `or` pattern are pairwise disjoint. */
export function xalOrAltsDisjointP(alts: unknown, vmap: unknown): unknown {
  if ((alts === null)) {
    return true;
  } else if (al_truthy(xalPatDisjointAllP(head(alts), tail(alts), vmap))) {
    return xalOrAltsDisjointP(tail(alts), vmap);
  } else {
    return null;
  }
}

/**
 * A guarded `or` arm tests its guard only with the first matching alternative (the per-alternative expansion would
 * retry later ones), so a variable-binding guarded `or` must have pairwise disjoint alternatives or fail closed.
 */
export function xalCheckGuardedOr(pat: unknown, hasg: unknown, vmap: unknown): unknown {
  if ((al_truthy(hasg) &&
    pairp(pat) &&
    al_truthy(xalProperListP(pat)) &&
    al_truthy(xalnTagP(pat, sym("or"))) &&
    (al_len(xalOrAltVars(pat, vmap, new Map())) > 0n) &&
    (!(al_truthy(xalOrAltsDisjointP(tail(pat), vmap)))))) {
    return cons(
      null,
      "Lean verify error: guarded or-pattern alternatives that bind variables must be disjoint"
    );
  } else {
    return cons(true, null);
  }
}

/** Checks every arm of a `match` for duplicate pattern variables and queues guards and bodies for nested match checks. */
export function xalCheckMatchDupsClauses(clauses: unknown, vmap: unknown, smap: unknown, stk: unknown, tenv: unknown): unknown {
  if ((clauses === null)) {
    return cons(true, stk);
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xalCheckMatchDupsClauses(tail(clauses), vmap, smap, stk, tenv);
    } else {
      const sr = xalSplitMatchClause(cl);
      const pat = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 1n) : head(cl));
      const hasg = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 2n) : null);
      const guard = al_at(sr, 3n);
      const body = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 4n) : tail(cl));
      return xalLetOk((pr(xalCheckDupPvarsPat(pat, new Map(), vmap, smap)))(), (() => {
        const stk0 = (al_truthy(hasg) ? cons(guard, stk) : stk);
        const stk1 = (al_truthy(xalProperListP(body)) ? xalRevAppend(body, stk0) : stk0);
        return xalCheckMatchDupsClauses(tail(clauses), vmap, smap, stk1, tenv);
      })());
    }
  }
}

/** Iteratively audits all `match` expressions in a worklist for exhaustiveness and duplicate pattern variables. */
export function xalCheckMatchDupsLoop(stk: unknown, tenv: unknown): unknown {
  if ((stk === null)) {
    return cons(true, null);
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((!pairp(expr))) {
      return xalCheckMatchDupsLoop(rem, tenv);
    } else {
      const hd = head(expr);
      const vmap = xalTenvVmap(tenv);
      const smap = xalTenvSmap(tenv);
      if ((!symbolp(hd))) {
        const stk1 = (al_truthy(xalProperListP(expr)) ? xalRevAppend(expr, rem) : rem);
        return xalCheckMatchDupsLoop(stk1, tenv);
      } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
        return xalCheckMatchDupsLoop(rem, tenv);
      } else if ((al_eq(hd, sym("match")) && al_truthy(xalProperListP(expr)) && pairp(tail(expr)))) {
        const cls = tail(tail(expr));
        const er = xalExpandMatchClausesChk(cls, null);
        if ((head(er) === null)) {
          return cons(null, "Lean verify error: malformed match clause");
        } else {
          return xalLetOk((exr(xalMatchExhaustStep(tail(er), xalMatchHasAdtP(cls, vmap), null, null, null, null, null, null, null, new Map(), null, true, tenv)))(), (() => {
            const stk1 = cons(head(tail(expr)), rem);
            return xalLetOk((cr(xalCheckMatchDupsClauses(cls, vmap, smap, stk1, tenv)))(), xalCheckMatchDupsLoop(cr, tenv));
          })());
        }
      } else {
        const stk1 = (al_truthy(xalProperListP(tail(expr))) ? xalRevAppend(tail(expr), rem) : rem);
        return xalCheckMatchDupsLoop(stk1, tenv);
      }
    }
  }
}

/** Collects all pure function bodies, contracts, law sides, and top-level expressions into a uniform audit worklist. */
export function xalCollectMatchStkLoop(forms: unknown, tmap: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const drec = xalParseDefunFormWith(f, tmap);
    if ((!(drec === null))) {
      if (al_eq(al_at(drec, 9n), sym("effect"))) {
        return xalCollectMatchStkLoop(tail(forms), tmap, acc);
      } else {
        const acc1 = xalRevAppend(al_at(drec, 6n), xalRevAppend(al_at(drec, 7n), xalRevAppend(al_at(drec, 8n), xalRevAppend(al_at(drec, 2n), acc))));
        return xalCollectMatchStkLoop(tail(forms), tmap, acc1);
      }
    } else if (((!(xalParseDefstructFormWith(f, tmap) === null)) ||
      (!(xalParseDataForm(f) === null)) ||
      (pairp(f) && (al_truthy(xalnTagP(f, sym("export"))) || al_truthy(xalnTagP(f, sym("type"))))))) {
      return xalCollectMatchStkLoop(tail(forms), tmap, acc);
    } else if ((pairp(f) &&
      (al_truthy(xalnTagP(f, sym("law"))) ||
        al_truthy(xalnTagP(f, sym("bidi-law"))) ||
        al_truthy(xalnTagP(f, sym("verify-theorem")))) &&
      (xalProperListLen(f) >= 5n) &&
      symbolp(head(tail(f))))) {
      return xalCollectMatchStkLoop(tail(forms), tmap, cons(nth(3n, f), cons(nth(4n, f), acc)));
    } else {
      return xalCollectMatchStkLoop(tail(forms), tmap, cons(f, acc));
    }
  }
}

/** Top-level entry running pattern-variable uniqueness and match-exhaustiveness audits across a whole program. */
export function xalCheckMatchDupsForms(forms: unknown, tmap: unknown, tenv: unknown): unknown {
  return xalCheckMatchDupsLoop(xalCollectMatchStkLoop(forms, tmap, null), tenv);
}

/** Ensures a list of parameter, field, or law variable symbols remains pairwise distinct after Lean identifier sanitization. */
export function xalCheckUniqueSanitizedSyms(syms: unknown, seen: unknown, ctx: unknown): unknown {
  if ((syms === null)) {
    return cons(true, null);
  } else {
    const s = head(syms);
    const lid = xalLeanIdent(s);
    if (seen.has(lid)) {
      return cons(
        null,
        ("Lean identifier collision in " + ctx + ": '" + String(s) + "' -> '" + lid + "' (conflicts with '" + String(seen.get(lid)) + "')")
      );
    } else {
      return xalCheckUniqueSanitizedSyms(tail(syms), mapPut(seen, lid, s), ctx);
    }
  }
}

/** Registers a sanitized top-level Lean name and rejects collisions with earlier top-level or generated sibling names. */
export function xalRegTopName(lid: unknown, desc: unknown, seenTop: unknown, seenSibs: unknown): unknown {
  if (seenTop.has(lid)) {
    return cons(
      null,
      ("Lean identifier collision: '" + lid + "' (" + desc + " conflicts with " + seenTop.get(lid) + ")")
    );
  } else if (((!(seenSibs === null)) && seenSibs.has(lid))) {
    return cons(
      null,
      ("Lean identifier collision: '" + lid + "' (" + desc + " conflicts with generated " + seenSibs.get(lid) + ")")
    );
  } else {
    return cons(true, mapPut(seenTop, lid, desc));
  }
}

/** Verifies that every generated struct getter and `-with-` updater sanitizes to a unique top-level Lean name. */
export function xalCheckStructOpNames(sn: unknown, fields: unknown, seenTop: unknown): unknown {
  if ((fields === null)) {
    return cons(true, seenTop);
  } else {
    const fn = head(fields);
    const an = xalLeanIdent(xalStructOpSymGet(sn, fn));
    const un = xalLeanIdent(xalStructOpSymSet(sn, fn));
    const sl = xalLeanIdent(sn);
    const fl = xalLeanIdent(fn);
    return xalLetOk((r1(xalRegTopName(an, ("struct accessor " + sl + "." + fl), seenTop, null)))(r2(xalRegTopName(un, ("struct updater " + sl + "." + fl), r1, null))), xalCheckStructOpNames(sn, tail(fields), r2));
  }
}

/** Checks that all ADT constructor names and their field names stay collision-free after Lean sanitization. */
export function xalCheckVariantsSanitized(tname: unknown, vs: unknown, seenVars: unknown): unknown {
  if ((vs === null)) {
    return cons(true, seenVars);
  } else {
    const v = head(vs);
    const vn = al_at(v, 0n);
    const lv = xalLeanVariantIdent(vn);
    if (seenVars.has(lv)) {
      const prev = seenVars.get(lv);
      return cons(
        null,
        ("Lean identifier collision for data variant '" + String(vn) + "' -> '" + lv + "' (conflicts with '" + String(tail(prev)) + "' in " + String(head(prev)) + ")")
      );
    } else {
      return xalLetOk((fr(xalCheckUniqueSanitizedSyms(al_at(v, 1n), new Map(), ("variant " + String(vn) + " field"))))(), xalCheckVariantsSanitized(tname, tail(vs), mapPut(seenVars, lv, cons(tname, vn))));
    }
  }
}

/** Audits all struct and data declarations for post-sanitization collisions among types, variants, fields, and struct ops. */
export function xalCheckTdeclsCollisions(tdecls: unknown, seenTypes: unknown, seenVars: unknown, seenTop: unknown): unknown {
  if ((tdecls === null)) {
    return [true, seenTop];
  } else {
    const td = head(tdecls);
    const kind = head(td);
    const rec = tail(td);
    const tn = al_at(rec, 0n);
    const lt = xalLeanTypeIdent(tn);
    if ((seenTypes.has(lt) || seenTop.has(lt))) {
      return [null, ("Lean identifier collision for type '" + String(tn) + "' -> '" + lt + "'"), null];
    } else {
      const st1 = mapPut(seenTypes, lt, tn);
      const top1 = mapPut(seenTop, lt, ("type " + String(tn)));
      if (al_eq(kind, sym("data"))) {
        return xalLetOkOr(xalFailVec3, (vr(xalCheckVariantsSanitized(tn, al_at(rec, 1n), seenVars)))(), xalCheckTdeclsCollisions(tail(tdecls), st1, vr, top1));
      } else {
        const fields = al_at(rec, 1n);
        return xalLetOkOr(xalFailVec3, (fr(xalCheckUniqueSanitizedSyms(fields, new Map(), ("struct " + String(tn) + " field"))))(), (() => {
          const mkLn = xalLeanIdent(xalStructOpSymMake(tn));
          const pLn = xalLeanIdent(xalStructOpSymPred(tn));
          return xalLetOkOr(xalFailVec3, (r1(xalRegTopName(mkLn, ("struct " + mkLn), top1, null)))(
            r2(xalRegTopName(pLn, ("struct " + pLn), r1, null)),
            r3(xalCheckStructOpNames(tn, fields, r2))
          ), xalCheckTdeclsCollisions(tail(tdecls), st1, seenVars, r3));
        })());
      }
    }
  }
}

/** Reserves a generated `_int`, `_typed`, or `_spec` sibling identifier and rejects clashes with any declaration. */
export function xalRegSiblingName(sib: unknown, desc: unknown, seenTop: unknown, seenSibs: unknown): unknown {
  if (seenTop.has(sib)) {
    return cons(
      null,
      ("Lean identifier collision: generated " + desc + " '" + sib + "' conflicts with " + seenTop.get(sib))
    );
  } else if (seenSibs.has(sib)) {
    return cons(
      null,
      ("Lean identifier collision: generated " + desc + " '" + sib + "' conflicts with " + seenSibs.get(sib))
    );
  } else {
    return cons(true, mapPut(seenSibs, sib, desc));
  }
}

/** Checks all functions for parameter shadowing of `t`, duplicate sanitized params, and top-level/sibling name clashes. */
export function xalCheckDefunsCollisions(defuns: unknown, seenTop: unknown, seenSibs: unknown): unknown {
  if ((defuns === null)) {
    return [true, seenTop, seenSibs];
  } else {
    const d = head(defuns);
    const nm = al_at(d, 0n);
    const lname = xalLeanIdent(nm);
    const params = al_at(d, 1n);
    return xalLetOkOr(xalFailVec3, (pr(
      (
        al_truthy(member(true, params))
          ? cons(null, ("Lean verify error: parameter shadows t in " + String(nm)))
          : xalCheckUniqueSanitizedSyms(params, new Map(), ("defun " + String(nm) + " parameter"))
      )
    ))(
      top1(xalRegTopName(lname, ("defun " + String(nm)), seenTop, seenSibs)),
      sib1(
        (
          al_truthy(xalDefunPureIntP(d))
            ? xalRegSiblingName((lname + "_int"), ("unboxed " + String(nm) + "_int"), top1, seenSibs)
            : cons(true, seenSibs)
        )
      ),
      sib2(
        (
          (((al_at(d, 12n) === null) ||
              (!(al_at(d, 6n) === null)) ||
              (!(al_at(d, 7n) === null)) ||
              (!(al_at(d, 8n) === null))) &&
            ((!(al_at(d, 4n) === null)) ||
              (!(al_at(d, 6n) === null)) ||
              (!(al_at(d, 7n) === null)) ||
              (!(al_at(d, 8n) === null))))
            ? xalRegSiblingName((lname + "_typed"), ("typed " + String(nm) + "_typed"), top1, sib1)
            : cons(true, sib1)
        )
      ),
      r3(
        (
          (!(al_at(d, 7n) === null))
            ? xalRegSiblingName((lname + "_spec"), ("spec theorem " + String(nm) + "_spec"), top1, sib2)
            : cons(true, sib2)
        )
      )
    ), xalCheckDefunsCollisions(tail(defuns), top1, r3));
  }
}

/** Checks all `law`/`verify-theorem` names (`law_<id>`) and binder lists for post-sanitization Lean collisions. */
export function xalCheckLawsCollisions(laws: unknown, seenTop: unknown, seenSibs: unknown): unknown {
  if ((laws === null)) {
    return cons(true, null);
  } else {
    const f = head(laws);
    const lnm = nth(1n, f);
    const vars = nth(2n, f);
    const lname = ("law_" + xalLeanIdent(lnm));
    const r0 = xalRegTopName(lname, ("law " + String(lnm)), seenTop, seenSibs);
    if ((head(r0) === null)) {
      return r0;
    } else if ((al_truthy(xalProperListP(vars)) && al_truthy(xalAllSymbolsP(vars)))) {
      return xalLetOk((vr(xalCheckUniqueSanitizedSyms(vars, new Map(), ("law " + String(lnm) + " variable"))))(), xalCheckLawsCollisions(tail(laws), tail(r0), seenSibs));
    } else {
      return xalCheckLawsCollisions(tail(laws), tail(r0), seenSibs);
    }
  }
}

/**
 * The extractor has a first-order model. Resolve lexical call heads before
 * recognizing operators so an indirect call cannot be modeled as a builtin.
 * Pushes a list of expressions paired with the active lexical variable list onto the first-order scope worklist.
 */
export function xalScopePush(exprs: unknown, vars: unknown, work: unknown): unknown {
  if ((exprs === null)) {
    return work;
  } else {
    return xalScopePush(tail(exprs), vars, cons(cons(head(exprs), vars), work));
  }
}

/** Queues `let`/`let*` initializer expressions for call-head scope checking, extending lexical vars sequentially for `let*`. */
export function xalScopeLet(binds: unknown, vars: unknown, sequential: unknown, work: unknown): unknown {
  if ((binds === null)) {
    return work;
  } else {
    const binding = head(binds);
    const vsym = (pairp(binding) ? xalLetLhsSym(head(binding)) : null);
    const nextVars = ((al_truthy(sequential) && (!(vsym === null))) ? cons(vsym, vars) : vars);
    return xalScopeLet(tail(binds), nextVars, sequential, cons(cons(head(tail(binding)), vars), work));
  }
}

/** Adds non-wildcard, non-nullary-ctor variables bound by a `match` pattern to the lexical variable list. */
export function xalScopePatternVars(pat: unknown, vars: unknown, vmap: unknown): unknown {
  if ((symbolp(pat) &&
    (!(pat === null)) &&
    (!(al_eq(pat, true))) &&
    (!(al_eq(pat, sym("_")))) &&
    (!(vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null))))) {
    return cons(pat, vars);
  } else if ((pairp(pat) && (!(al_truthy(xalnTagP(pat, sym("quote"))))) && al_truthy(xalProperListP(pat)))) {
    return xalScopePatternList(tail(pat), vars, vmap);
  } else {
    return vars;
  }
}

/** Extends a lexical variable list across a list of `match` sub-patterns. */
export function xalScopePatternList(pats: unknown, vars: unknown, vmap: unknown): unknown {
  if ((pats === null)) {
    return vars;
  } else {
    return xalScopePatternList(tail(pats), xalScopePatternVars(head(pats), vars, vmap), vmap);
  }
}

/** Queues `case` or `match` arm guards and bodies with their lexical pattern bindings for call-head checking. */
export function xalScopeClauses(clauses: unknown, kind: unknown, vars: unknown, vmap: unknown, work: unknown): unknown {
  if ((clauses === null)) {
    return work;
  } else {
    const clause = head(clauses);
    if (al_eq(kind, sym("match"))) {
      const sr = xalSplitMatchClause(clause);
      const pat = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 1n) : head(clause));
      const hasg = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 2n) : null);
      const guard = al_at(sr, 3n);
      const body = (al_truthy(al_at(sr, 0n)) ? al_at(sr, 4n) : tail(clause));
      const armVars = xalScopePatternVars(pat, vars, vmap);
      const w1 = (al_truthy(hasg) ? cons(cons(guard, armVars), work) : work);
      return xalScopeClauses(tail(clauses), kind, vars, vmap, xalScopePush(body, armVars, w1));
    } else {
      return xalScopeClauses(tail(clauses), kind, vars, vmap, xalScopePush(tail(clause), vars, work));
    }
  }
}

/** Queues `cond` clauses for scope checking and rejects unbound `else` (Alien `cond` uses `t` as default). */
export function xalScopeCondClauses(clauses: unknown, vars: unknown, work: unknown): unknown {
  if ((clauses === null)) {
    return cons(true, work);
  } else {
    const clause = head(clauses);
    const test = head(clause);
    if (al_eq(test, true)) {
      return cons(true, xalScopePush(tail(clause), vars, work));
    } else if ((al_eq(test, sym("else")) && (!(al_truthy(member(sym("else"), vars)))))) {
      return cons(null, "Lean verify error: cond requires a binding for else. Use t for the default clause");
    } else {
      return xalScopeCondClauses(tail(clauses), vars, xalScopePush(clause, vars, work));
    }
  }
}

/** Rejects indirect calls where a lexically bound variable appears in call-head position (unsupported in first-order model). */
export function xalCheckCallScopeLoop(work: unknown, vmap: unknown): unknown {
  if ((work === null)) {
    return cons(true, null);
  } else {
    const expr = head(head(work));
    const vars = tail(head(work));
    const rest = tail(work);
    if (vecp(expr)) {
      return xalCheckCallScopeLoop(rest, vmap);
    } else if ((!pairp(expr))) {
      return xalCheckCallScopeLoop(rest, vmap);
    } else {
      const op = head(expr);
      const args = tail(expr);
      if (al_eq(op, sym("quote"))) {
        return xalCheckCallScopeLoop(rest, vmap);
      } else if ((al_eq(op, sym("let")) || al_eq(op, sym("par-let")) || al_eq(op, sym("let*")))) {
        const binds = head(args);
        const rhs = xalScopeLet(binds, vars, al_eq(op, sym("let*")), rest);
        const next = xalScopePush(tail(args), xalBindNames(binds, vars), rhs);
        return xalCheckCallScopeLoop(next, vmap);
      } else if ((al_eq(op, sym("bind")) || al_eq(op, sym("mv-let")))) {
        return xalCheckCallScopeLoop(xalScopePush(tail(tail(args)), xalAppendFast(head(args), vars), cons(cons(head(tail(args)), vars), rest)), vmap);
      } else if (al_eq(op, sym("cond"))) {
        const res = xalScopeCondClauses(args, vars, rest);
        if (al_truthy(head(res))) {
          return xalCheckCallScopeLoop(tail(res), vmap);
        } else {
          return res;
        }
      } else if ((al_eq(op, sym("case")) || al_eq(op, sym("match")))) {
        return xalCheckCallScopeLoop(xalScopeClauses(tail(args), op, vars, vmap, cons(cons(head(args), vars), rest)), vmap);
      } else if ((al_truthy(member(op, vars)) && (!al_truthy(xalPureSpecialP(op))))) {
        return cons(null, ("Lean verify error: indirect call to local binding " + String(op)));
      } else {
        return xalCheckCallScopeLoop(xalScopePush(args, vars, rest), vmap);
      }
    }
  }
}

/** Runs first-order call-head scope auditing across every pure function's body and contracts. */
export function xalCheckDefunScopes(defuns: unknown, vmap: unknown): unknown {
  if ((defuns === null)) {
    return cons(true, null);
  } else {
    const d = head(defuns);
    const params = al_at(d, 1n);
    const work = xalScopePush(al_at(d, 2n), params, xalScopePush(al_at(d, 6n), params, xalScopePush(al_at(d, 7n), cons(sym("result"), params), xalScopePush(al_at(d, 8n), params, null))));
    return xalLetOk((res(xalCheckCallScopeLoop(work, vmap)))(), xalCheckDefunScopes(tail(defuns), vmap));
  }
}

/** Validates law variable lists and runs first-order call-head scope auditing across both sides of every law. */
export function xalCheckLawScopes(laws: unknown, vmap: unknown): unknown {
  if ((laws === null)) {
    return cons(true, null);
  } else {
    const f = head(laws);
    const vars = nth(2n, f);
    return xalLetOk((res(
      (
        (al_truthy(xalProperListP(vars)) && (!(al_truthy(member(true, vars)))))
          ? xalCheckCallScopeLoop(xalScopePush([nth(3n, f), nth(4n, f)], vars, null), vmap)
          : cons(null, "Lean verify error: invalid law variables")
      )
    ))(), xalCheckLawScopes(tail(laws), vmap));
  }
}

/** Master hygiene audit checking prelude/type/defun/sibling/law name collisions and lexical call-head shadowing. */
export function xalCheckLeanCollisions(tdecls: unknown, defuns: unknown, laws: unknown, tenv: unknown): unknown {
  const initTop = mapPut(mapPut(new Map(), "AVal", "prelude type AVal"), "aTrue", "prelude abbrev aTrue");
  const tr = xalCheckTdeclsCollisions(tdecls, new Map(), new Map(), initTop);
  if ((al_at(tr, 0n) === null)) {
    return cons(null, al_at(tr, 1n));
  } else {
    const dr = xalCheckDefunsCollisions(defuns, al_at(tr, 1n), new Map());
    if ((al_at(dr, 0n) === null)) {
      return cons(null, al_at(dr, 1n));
    } else {
      const lr = xalCheckLawsCollisions(laws, al_at(dr, 1n), al_at(dr, 2n));
      const vmap = xalTenvVmap(tenv);
      return xalLetOk((drScope(((head(lr) === null) ? lr : xalCheckDefunScopes(defuns, vmap))))(), xalCheckLawScopes(laws, vmap));
    }
  }
}

/** Checks whether an `eq` operand is a runtime immediate literal (nil, t, symbol, or 61-bit fixnum) with portable pointer identity. */
export function xalSafeEqImmP(e: unknown): unknown {
  return (
    (e === null)
      ? true
      : (
        al_eq(e, true)
          ? true
          : al_or(
            xalSafeConstForCmp(e, true),
            () => (
              pairp(e)
                ? (
                  al_truthy(xalnTagP(e, sym("quote")))
                    ? (
                      pairp(tail(e))
                        ? (
                          (tail(tail(e)) === null)
                            ? (() => {
                              const q = head(tail(e));
                              return ((q === null) ? true : (symbolp(q) ? true : xalSafeConstForCmp(q, true)));
                            })()
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
          )
      )
  );
}

/** Static literal division/mod by zero & non-immediate eq check across all expressions and contracts */
export function xalCheckDiv0Loop(stk: unknown): unknown {
  if ((stk === null)) {
    return cons(true, null);
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (vecp(expr)) {
      return xalCheckDiv0Loop(rem);
    } else if ((!pairp(expr))) {
      return xalCheckDiv0Loop(rem);
    } else {
      const hd = head(expr);
      if ((!symbolp(hd))) {
        const stk1 = (al_truthy(xalProperListP(expr)) ? xalRevAppend(expr, rem) : rem);
        return xalCheckDiv0Loop(stk1);
      } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
        return xalCheckDiv0Loop(rem);
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
        pairp(tail(expr)))) {
        const binds = head(tail(expr));
        const body = tail(tail(expr));
        const stk1 = (al_truthy(xalProperListP(body)) ? xalRevAppend(body, rem) : rem);
        const stk2 = (al_truthy(xalProperListP(binds)) ? xalPushBindVals(binds, stk1) : stk1);
        return xalCheckDiv0Loop(stk2);
      } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
        pairp(tail(expr)) &&
        pairp(tail(tail(expr))))) {
        const stk1 = (al_truthy(xalProperListP(tail(tail(expr)))) ? xalRevAppend(tail(tail(expr)), rem) : rem);
        return xalCheckDiv0Loop(stk1);
      } else if (al_eq(hd, sym("cond"))) {
        return xalCheckDiv0Loop(xalPushCondClauses(tail(expr), rem));
      } else if ((al_eq(hd, sym("case")) && pairp(tail(expr)))) {
        const scrut = head(tail(expr));
        const stk1 = xalPushCaseClauses(tail(tail(expr)), rem);
        return xalCheckDiv0Loop(cons(scrut, stk1));
      } else if ((al_eq(hd, sym("match")) && pairp(tail(expr)))) {
        const scrut = head(tail(expr));
        const mr = xalPushMatchClauses(tail(tail(expr)), rem);
        const stk1 = (al_truthy(head(mr)) ? tail(mr) : xalPushCaseClauses(tail(tail(expr)), rem));
        return xalCheckDiv0Loop(cons(scrut, stk1));
      } else if ((al_truthy(xalDivOpP(hd)) &&
        (xalProperListLen(expr) === 3n) &&
        al_truthy(xalZeroLitP(nth(2n, expr), xalFxDivOpP(hd))))) {
        return cons(null, "Lean verify error: division/mod by zero");
      } else if ((al_eq(hd, sym("eq")) &&
        (xalProperListLen(expr) === 3n) &&
        (!(al_truthy(xalSafeEqImmP(nth(1n, expr))) || al_truthy(xalSafeEqImmP(nth(2n, expr))))))) {
        return cons(
          null,
          "Lean verify error: eq requires at least one immediate literal (sym/nil/t/fixnum); use = or equal"
        );
      } else {
        const stk1 = (al_truthy(xalProperListP(tail(expr))) ? xalRevAppend(tail(expr), rem) : rem);
        return xalCheckDiv0Loop(stk1);
      }
    }
  }
}

/** Top-level entry running literal div-by-zero and immediate-`eq` checks across all pure forms and contracts. */
export function xalCheckDiv0Forms(forms: unknown, tmap: unknown): unknown {
  return xalCheckDiv0Loop(xalCollectMatchStkLoop(forms, tmap, null));
}

/**
 * Soundness audit for i64-vec-make / i64-vec-ref / i64-vec-set across BOTH typed & untyped defs
 * Seeds `vt` with known parameter types and 61-bit fixnum facts for the standalone typed-vector safety audit.
 */
export function xalBindI64ParamsOnly(params: XalSymList, ptypes: readonly unknown[], vt: ReadonlyMap<unknown, unknown>, smap: unknown, dmap: unknown, allowBig: boolean): ReadonlyMap<unknown, unknown> {
  if ((params === null)) {
    return vt;
  } else {
    const p = head(params);
    const pt = al_list_head_or(ptypes, null);
    const k = ((pt === null) ? null : xalTypeKind(pt, smap, dmap));
    const vt0 = ((k === null) ? vt : mapPut(vt, p, k));
    const vt1 = ((al_eq(k, sym("int")) && (allowBig === null)) ? xalVtMarkFix(vt0, p) : vt0);
    return xalBindI64ParamsOnly(tail(params), (pairp(ptypes) ? tail(ptypes) : null), vt1, smap, dmap, allowBig);
  }
}

/** Collects all bound variable symbols from a list of `match` sub-patterns so stale `vt` facts can be cleared. */
export function xalCollectPatVarsList(pats: unknown, vmap: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else {
    return xalCollectPatVarsList(tail(pats), vmap, xalCollectPatVars(head(pats), vmap, acc));
  }
}

/** Collects variable symbols introduced by a `match` pattern (skipping wildcards, quotes, and nullary constructors). */
export function xalCollectPatVars(pat: unknown, vmap: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    if ((al_eq(pat, sym("_")) ||
      ((!(vmap === null)) && vmap.has(pat) && (al_at(vmap.get(pat), 2n) === null)))) {
      return acc;
    } else {
      return cons(pat, acc);
    }
  } else if ((pairp(pat) && al_truthy(xalProperListP(pat)) && symbolp(head(pat)))) {
    if ((al_truthy(xalnTagP(pat, sym("quote"))) || al_eq(head(pat), sym("__xa_vec_lit")))) {
      return acc;
    } else {
      return xalCollectPatVarsList(tail(pat), vmap, acc);
    }
  } else {
    return acc;
  }
}

/** Extracts bare or type-annotated binder symbols from `mv-let`/`bind`/`lambda` parameter lists. */
export function xalExtractBindSyms(raw: unknown, acc: unknown): unknown {
  if ((raw === null)) {
    return acc;
  } else {
    const p = head(raw);
    if (symbolp(p)) {
      return xalExtractBindSyms(tail(raw), cons(p, acc));
    } else if ((pairp(p) && symbolp(head(p)))) {
      return xalExtractBindSyms(tail(raw), cons(head(p), acc));
    } else {
      return xalExtractBindSyms(tail(raw), acc);
    }
  }
}

/** Runs the typed-vector bounds and domain safety audit over a list of expressions. */
export function xalCheckI64vecList(exprs: unknown, vt: unknown, fnName: unknown, vmap: unknown): unknown {
  if ((exprs === null)) {
    return cons(true, null);
  } else {
    return xalLetOk((r(xalCheckI64vecExpr(head(exprs), vt, fnName, vmap)))(), xalCheckI64vecList(tail(exprs), vt, fnName, vmap));
  }
}

/** Infers lightweight `'int`/`'float` result kinds for untyped `let` bindings during the typed-vector safety audit. */
export function xalAuditInferValKind(rhs: unknown, vt: unknown): unknown {
  if (symbolp(rhs)) {
    return vt.get(rhs);
  } else if ((pairp(rhs) && al_truthy(xalProperListP(rhs)) && symbolp(head(rhs)))) {
    const hd = head(rhs);
    if ((al_eq(hd, sym("f32-vec-ref")) ||
      al_eq(hd, sym("f32-vec-dot")) ||
      al_eq(hd, sym("f32-vec-sum")))) {
      return sym("float");
    } else if ((al_eq(hd, sym("i32-vec-ref")) ||
      al_eq(hd, sym("i32-vec-dot")) ||
      al_eq(hd, sym("i32-vec-sum")) ||
      al_eq(hd, sym("u8-vec-ref")) ||
      al_eq(hd, sym("u8-vec-find")) ||
      al_eq(hd, sym("u8-vec-sum")) ||
      al_eq(hd, sym("i64-vec-ref")) ||
      al_eq(hd, sym("i64-vec-sum")) ||
      al_eq(hd, sym("i32-vec-len")) ||
      al_eq(hd, sym("u8-vec-len")) ||
      al_eq(hd, sym("f32-vec-len")) ||
      al_eq(hd, sym("i64-vec-len")) ||
      al_eq(hd, sym("+")) ||
      al_eq(hd, sym("-")) ||
      al_eq(hd, sym("*")) ||
      al_eq(hd, sym("/")) ||
      al_eq(hd, sym("mod")))) {
      return sym("int");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Audits `let`/`let*` initializers for safe typed-vector ops while propagating fix61, length, and interval facts. */
export function xalCheckI64vecLetBindsIn(binds: unknown, vt: unknown, vtCur: unknown, seqP: unknown, boundSet: unknown, fnName: unknown, vmap: unknown): unknown {
  if ((binds === null)) {
    return cons(true, vtCur);
  } else {
    const b = head(binds);
    if ((pairp(b) && (xalProperListLen(b) === 2n))) {
      const evVt = (al_truthy(seqP) ? vtCur : vt);
      const vs = (symbolp(head(b)) ? head(b) : ((pairp(head(b)) && symbolp(head(head(b)))) ? head(head(b)) : null));
      const rhs = head(tail(b));
      return xalLetOk((r(xalCheckI64vecExpr(rhs, evVt, fnName, vmap)))(), (() => {
        const vt1 = ((vs === null) ? vtCur : xalVtClearNz(vtCur, vs));
        const rk = ((vs === null) ? null : xalAuditInferValKind(rhs, evVt));
        const vt1b = ((rk === null) ? vt1 : mapPut(vt1, vs, rk));
        const vt2 = (((!(vs === null)) && al_truthy(xalFix61ExprP(rhs, evVt))) ? xalVtMarkFix(vt1b, vs) : vt1b);
        const vt3 = ((vs === null) ? vt2 : xalVtBindI64vecInfoIn(vt2, vs, rhs, evVt, boundSet));
        return xalCheckI64vecLetBindsIn(tail(binds), vt, vt3, seqP, boundSet, fnName, vmap);
      })());
    } else {
      return xalCheckI64vecLetBindsIn(tail(binds), vt, vtCur, seqP, boundSet, fnName, vmap);
    }
  }
}

/** Wrapper around `xal-check-i64vec-let-binds-in` computing the parallel bound-variable set for non-sequential `let`. */
export function xalCheckI64vecLetBinds(binds: unknown, vt: unknown, vtCur: unknown, seqP: unknown, fnName: unknown, vmap: unknown): unknown {
  const boundSet = (al_truthy(seqP) ? null : xalCollectLetBoundSet(binds, new Map()));
  return xalCheckI64vecLetBindsIn(binds, vt, vtCur, seqP, boundSet, fnName, vmap);
}

/** Audits `cond` clauses for typed-vector safety, refining `vt` with each branch predicate and its negation. */
export function xalCheckI64vecCond(clauses: unknown, vt: unknown, fnName: unknown, vmap: unknown): unknown {
  if ((clauses === null)) {
    return cons(true, null);
  } else {
    const cl = head(clauses);
    if ((!(pairp(cl) && al_truthy(xalProperListP(cl))))) {
      return xalCheckI64vecCond(tail(clauses), vt, fnName, vmap);
    } else {
      const test = head(cl);
      const body = tail(cl);
      const isElse = al_eq(test, true);
      return xalLetOk((rt((al_truthy(isElse) ? cons(true, null) : xalCheckI64vecExpr(test, vt, fnName, vmap))))(), (() => {
        const vtThen = (al_truthy(isElse) ? vt : xalVtAddNzFromPred(test, vt));
        const rb = xalCheckI64vecList(body, vtThen, fnName, vmap);
        if ((head(rb) === null)) {
          return rb;
        } else if (al_truthy(isElse)) {
          return cons(true, null);
        } else {
          return xalCheckI64vecCond(tail(clauses), xalVtAddNzFromPred([sym("not"), test], vt), fnName, vmap);
        }
      })());
    }
  }
}

/** Audits `case` and `match` arm guards and bodies for typed-vector safety while clearing shadowed pattern vars. */
export function xalCheckI64vecMatchClauses(clauses: unknown, vt: unknown, isMatch: unknown, fnName: unknown, vmap: unknown): unknown {
  if ((clauses === null)) {
    return cons(true, null);
  } else {
    const cl = head(clauses);
    if ((!(pairp(cl) && al_truthy(xalProperListP(cl))))) {
      return xalCheckI64vecMatchClauses(tail(clauses), vt, isMatch, fnName, vmap);
    } else if (al_truthy(isMatch)) {
      const sr = xalSplitMatchClause(cl);
      if ((al_at(sr, 0n) === null)) {
        return xalCheckI64vecMatchClauses(tail(clauses), vt, isMatch, fnName, vmap);
      } else {
        const pat = al_at(sr, 1n);
        const hasg = al_at(sr, 2n);
        const guard = al_at(sr, 3n);
        const body = al_at(sr, 4n);
        const vtArm = xalVtClearSyms(vt, xalCollectPatVars(pat, vmap, null));
        return xalLetOk((rg((al_truthy(hasg) ? xalCheckI64vecExpr(guard, vtArm, fnName, vmap) : cons(true, null))))(), (() => {
          const vtBody = (al_truthy(hasg) ? xalVtAddNzFromPred(guard, vtArm) : vtArm);
          return xalLetOk((rb(xalCheckI64vecList(body, vtBody, fnName, vmap)))(), xalCheckI64vecMatchClauses(tail(clauses), vt, isMatch, fnName, vmap));
        })());
      }
    } else {
      return xalLetOk((rb(xalCheckI64vecList(tail(cl), vt, fnName, vmap)))(), xalCheckI64vecMatchClauses(tail(clauses), vt, isMatch, fnName, vmap));
    }
  }
}

/** Recursively verifies that every typed-vector op (`i64`/`i32`/`u8`/`f32`) has provable bounds, ranges, or matching lengths. */
export function xalCheckI64vecExpr(expr: unknown, vt: unknown, fnName: unknown, vmap: unknown): unknown {
  if (vecp(expr)) {
    return cons(true, null);
  } else if ((!pairp(expr))) {
    return cons(true, null);
  } else {
    const hd = head(expr);
    if ((!symbolp(hd))) {
      if (al_truthy(xalProperListP(expr))) {
        return xalCheckI64vecList(expr, vt, fnName, vmap);
      } else {
        return cons(true, null);
      }
    } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
      return cons(true, null);
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let")) || al_eq(hd, sym("let*"))) &&
      pairp(tail(expr)) &&
      al_truthy(xalProperListP(head(tail(expr)))))) {
      return xalLetOk((rb(xalCheckI64vecLetBinds(head(tail(expr)), vt, vt, al_eq(hd, sym("let*")), fnName, vmap)))(), xalCheckI64vecList(tail(tail(expr)), rb, fnName, vmap));
    } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
      pairp(tail(expr)) &&
      pairp(tail(tail(expr))))) {
      return xalLetOk((rv(xalCheckI64vecExpr(nth(2n, expr), vt, fnName, vmap)))(), (() => {
        const vt1 = (
          al_truthy(xalProperListP(head(tail(expr))))
            ? xalVtClearSyms(vt, xalExtractBindSyms(head(tail(expr)), null))
            : vt
        );
        return xalCheckI64vecList(tail(tail(tail(expr))), vt1, fnName, vmap);
      })());
    } else if ((al_eq(hd, sym("lambda")) && pairp(tail(expr)))) {
      const vt1 = (
        al_truthy(xalProperListP(head(tail(expr))))
          ? xalVtClearSyms(vt, xalExtractBindSyms(head(tail(expr)), null))
          : vt
      );
      return xalCheckI64vecList(tail(tail(expr)), vt1, fnName, vmap);
    } else if ((al_eq(hd, sym("if")) &&
      al_truthy(xalProperListP(expr)) &&
      ((xalProperListLen(expr) === 3n) || (xalProperListLen(expr) === 4n)))) {
      const condE = nth(1n, expr);
      return xalLetOk((rc(xalCheckI64vecExpr(condE, vt, fnName, vmap)))(), (() => {
        const rt = xalCheckI64vecExpr(nth(2n, expr), xalVtAddNzFromPred(condE, vt), fnName, vmap);
        if ((head(rt) === null)) {
          return rt;
        } else if ((xalProperListLen(expr) === 4n)) {
          return xalCheckI64vecExpr(nth(3n, expr), xalVtAddNzFromPred([sym("not"), condE], vt), fnName, vmap);
        } else {
          return cons(true, null);
        }
      })());
    } else if (al_eq(hd, sym("cond"))) {
      return xalCheckI64vecCond(tail(expr), vt, fnName, vmap);
    } else if (((al_eq(hd, sym("match")) || al_eq(hd, sym("case"))) && pairp(tail(expr)))) {
      return xalLetOk((rs(xalCheckI64vecExpr(head(tail(expr)), vt, fnName, vmap)))(), xalCheckI64vecMatchClauses(tail(tail(expr)), vt, al_eq(hd, sym("match")), fnName, vmap));
    } else if (al_truthy(xalVecSafeOpP(hd))) {
      const args = tail(expr);
      const ra = (
        al_truthy(xalProperListP(args))
          ? xalCheckI64vecList(args, vt, fnName, vmap)
          : cons(true, null)
      );
      if ((head(ra) === null)) {
        return ra;
      } else if ((al_truthy(xalProperListP(args)) && al_truthy(xalVecSafeP(hd, args, vt)))) {
        return cons(true, null);
      } else {
        return cons(
          null,
          ("Lean verify error: unsafe " + String(hd) + " in " + fnName + " (missing provable bounds, range, or matching length guard)")
        );
      }
    } else {
      if (al_truthy(xalProperListP(tail(expr)))) {
        return xalCheckI64vecList(tail(expr), vt, fnName, vmap);
      } else {
        return cons(true, null);
      }
    }
  }
}

/** Audits `requires` clauses for typed-vector safety while accumulating their predicate facts into `vt`. */
export function xalCheckI64vecReqs(reqs: unknown, vt: unknown, fnName: unknown, vmap: unknown): unknown {
  if ((reqs === null)) {
    return cons(true, vt);
  } else {
    return xalLetOk((r(xalCheckI64vecExpr(head(reqs), vt, fnName, vmap)))(), xalCheckI64vecReqs(tail(reqs), xalVtAddNzFromPred(head(reqs), vt), fnName, vmap));
  }
}

/** Worklist scan checking whether any expression references a typed-vector safe op so top-level i64-vec checking can skip irrelevant forms. */
export function xalHasVecSafeOpLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (pairp(expr)) {
      const hd = head(expr);
      const tl = tail(expr);
      if (symbolp(hd)) {
        if (al_truthy(xalVecSafeOpP(hd))) {
          return true;
        } else {
          return xalHasVecSafeOpLoop(((tl === null) ? rem : cons(tl, rem)));
        }
      } else if (pairp(hd)) {
        return xalHasVecSafeOpLoop(((tl === null) ? cons(hd, rem) : cons(hd, cons(tl, rem))));
      } else {
        return xalHasVecSafeOpLoop(((tl === null) ? rem : cons(tl, rem)));
      }
    } else if (vecp(expr)) {
      return xalHasVecSafeOpLoop(rem);
    } else {
      return xalHasVecSafeOpLoop(rem);
    }
  }
}

/** Runs the typed-vector soundness audit across every pure function's preconditions, body, postconditions, and measures. */
export function xalCheckI64vecDefuns(defuns: unknown, smap: unknown, dmap: unknown, vmap: unknown): unknown {
  if ((defuns === null)) {
    return cons(true, null);
  } else {
    const d = head(defuns);
    const body = al_at(d, 2n);
    const reqs = al_at(d, 6n);
    const ens = al_at(d, 7n);
    const decs = al_at(d, 8n);
    const stk = xalRevAppend(reqs, xalRevAppend(ens, xalRevAppend(decs, body)));
    if ((!al_truthy(xalHasVecSafeOpLoop(stk)))) {
      return xalCheckI64vecDefuns(tail(defuns), smap, dmap, vmap);
    } else {
      const nm = String(al_at(d, 0n));
      const params = al_at(d, 1n);
      const ptypes = al_at(d, 3n);
      const retTy = al_at(d, 4n);
      const fnTparams = al_at(d, 12n);
      const smap1 = xalMapDelSyms(smap, fnTparams);
      const dmap1 = xalMapDelSyms(dmap, fnTparams);
      const retK = xalTypeKind(retTy, smap1, dmap1);
      const allowBig = (pairp(retK) ? xalnTagP(retK, sym("struct")) : null);
      const vt0 = xalBindI64ParamsOnly(params, ptypes, new Map(), smap1, dmap1, allowBig);
      return xalLetOk((vt(xalCheckI64vecReqs(reqs, vt0, nm, vmap)))(
        rb(xalCheckI64vecList(body, vt, nm, vmap)),
        re(xalCheckI64vecList(ens, vt, nm, vmap)),
        rd(xalCheckI64vecList(decs, vt, nm, vmap))
      ), xalCheckI64vecDefuns(tail(defuns), smap, dmap, vmap));
    }
  }
}

/** Verify typed-vector safety across both sides of every parsed `law`, `bidi-law`, or `verify-theorem`. */
export function xalCheckI64vecLaws(laws: unknown, vmap: unknown): unknown {
  if ((laws === null)) {
    return cons(true, null);
  } else {
    const f = head(laws);
    return xalLetOk((r(xalCheckI64vecList([nth(3n, f), nth(4n, f)], new Map(), ("law " + String(head(tail(f)))), vmap)))(), xalCheckI64vecLaws(tail(laws), vmap));
  }
}

/** Verify typed-vector safety for non-declaration top-level expressions when a vector-safe op is present. */
export function xalCheckI64vecTopOther(topOther: unknown, vmap: unknown): unknown {
  if ((topOther === null)) {
    return cons(true, null);
  } else {
    return xalLetOk((r(xalCheckI64vecExpr(head(topOther), new Map(), "top-level", vmap)))(), xalCheckI64vecTopOther(tail(topOther), vmap));
  }
}

/** Run typed-vector safety verification across pre-parsed defuns, laws, and (when vector-safe ops appear) other top-level expressions. */
export function xalCheckI64vecParsed(defuns: unknown, laws: unknown, topOther: unknown, tenv: unknown): unknown {
  const smap = xalTenvSmap(tenv);
  const dmap = xalTenvDmap(tenv);
  const vmap = xalTenvVmap(tenv);
  return xalLetOk((rd(xalCheckI64vecDefuns(defuns, smap, dmap, vmap)))(rl(((laws === null) ? cons(true, null) : xalCheckI64vecLaws(laws, vmap)))), (
    ((topOther === null) || (!al_truthy(xalHasVecSafeOpLoop(topOther))))
      ? cons(true, null)
      : xalCheckI64vecTopOther(topOther, vmap)
  ));
}

/** Runs the typed-vector soundness audit across law sides and top-level pure expressions. */
export function xalCheckI64vecTopNondefuns(forms: unknown, tmap: unknown, vmap: unknown): unknown {
  if ((forms === null)) {
    return cons(true, null);
  } else {
    const f = head(forms);
    if (((!(xalParseDefunFormWith(f, tmap) === null)) ||
      (!(xalParseDefstructFormWith(f, tmap) === null)) ||
      (!(xalParseDataForm(f) === null)) ||
      (pairp(f) && (al_truthy(xalnTagP(f, sym("export"))) || al_truthy(xalnTagP(f, sym("type"))))))) {
      return xalCheckI64vecTopNondefuns(tail(forms), tmap, vmap);
    } else if ((pairp(f) &&
      (al_truthy(xalnTagP(f, sym("law"))) ||
        al_truthy(xalnTagP(f, sym("bidi-law"))) ||
        al_truthy(xalnTagP(f, sym("verify-theorem")))) &&
      (xalProperListLen(f) >= 5n) &&
      symbolp(head(tail(f))))) {
      return xalLetOk((r(xalCheckI64vecList([nth(3n, f), nth(4n, f)], new Map(), ("law " + String(head(tail(f)))), vmap)))(), xalCheckI64vecTopNondefuns(tail(forms), tmap, vmap));
    } else {
      return xalLetOk((r(xalCheckI64vecExpr(f, new Map(), "top-level", vmap)))(), xalCheckI64vecTopNondefuns(tail(forms), tmap, vmap));
    }
  }
}

/** Top-level soundness gate ensuring no typed-vector operation can trap due to unprovable bounds or length mismatch. */
export function xalCheckI64vecForms(defuns: unknown, forms: unknown, tmap: unknown, tenv: unknown): unknown {
  const smap = xalTenvSmap(tenv);
  const dmap = xalTenvDmap(tenv);
  const vmap = xalTenvVmap(tenv);
  return xalLetOk((rd(xalCheckI64vecDefuns(defuns, smap, dmap, vmap)))(), xalCheckI64vecTopNondefuns(forms, tmap, vmap));
}

/** Checks whether a byte is an ASCII letter or underscore allowed to start a module path segment. */
export function xalModSegStartP(c: unknown): unknown {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Checks whether a byte is allowed inside a module path segment (alphanumeric, `_`, or `-`). */
export function xalModSegCharP(c: unknown): unknown {
  return al_or(
    xalModSegStartP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Verifies that every trailing character of a module segment satisfies `xal-mod-seg-char-p`. */
export function xalModValidSegLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xalModSegCharP(al_at(s, i)))) {
    return xalModValidSegLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Validates a single module alias or segment name (1–64 chars, valid start and body characters). */
export function xalModValidSegP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? (
            (al_len(s) <= 64n)
              ? (al_truthy(xalModSegStartP(al_at(s, 0n))) ? xalModValidSegLoop(s, 1n, al_len(s)) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Validates a dot-separated module path, enforcing non-empty segments and at most 8 segments. */
export function xalModValidNameLoop(s: unknown, i: unknown, n: unknown, segLen: unknown, segCnt: unknown): unknown {
  if ((i >= n)) {
    return (al_bool((segLen > 0n)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((segLen === 0n) || (segCnt >= 8n))) {
        return null;
      } else {
        return xalModValidNameLoop(s, al_wrap((i + 1n)), n, 0n, al_wrap((segCnt + 1n)));
      }
    } else if ((segLen === 0n)) {
      if (al_truthy(xalModSegStartP(c))) {
        return xalModValidNameLoop(s, al_wrap((i + 1n)), n, 1n, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xalModSegCharP(c))) {
      return xalModValidNameLoop(s, al_wrap((i + 1n)), n, al_wrap((segLen + 1n)), segCnt);
    } else {
      return null;
    }
  }
}

/** Validates a full dotted module name (1–64 chars, <= 8 segments) matching the compiler's module grammar. */
export function xalModValidNameP(s: unknown): unknown {
  return (
    stringp(s)
      ? (
        (al_len(s) >= 1n)
          ? ((al_len(s) <= 64n) ? xalModValidNameLoop(s, 0n, al_len(s), 0n, 1n) : null)
          : null
      )
      : null
  );
}

/** Fast pre-check detecting whether a file contains any top-level `(module ...)` or `(import ...)` forms. */
export function xalModHasFormsP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)) && (!(al_truthy(xalnTagP(f, true)))))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "module") || al_equal(hn, "import"))) {
        return true;
      } else {
        return xalModHasFormsP(tail(forms));
      }
    } else {
      return xalModHasFormsP(tail(forms));
    }
  }
}

/** Ensures a module-local declaration/export symbol contains no `/` and returns its lowercased name. */
export function xalModCheckNoSlashSym(sym_2: unknown, what: unknown): unknown {
  if (((!symbolp(sym_2)) || (sym_2 === null) || al_eq(sym_2, true))) {
    return cons(null, ("Module error: expected identifier for " + what));
  } else {
    const s = String(sym_2);
    if ((xalLastSlashLoop(s, 0n, -1n) >= 0n)) {
      return cons(null, ("Module error: identifier cannot contain '/': " + s));
    } else {
      return cons(true, stringDowncase(s));
    }
  }
}

/** Converts a list of symbols/strings into a lowercased membership map (e.g. generic type params). */
export function xalModStrListToMap(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xalModStrListToMap(tail(xs), mapPut(m, stringDowncase(String(head(xs))), true));
  }
}

/** Adds bare or `(name type)` parameter symbols into a lowercased lexical-scope map. */
export function xalModSymListToStrMap(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const nm = (pairp(head(xs)) ? head(head(xs)) : head(xs));
    return xalModSymListToStrMap(tail(xs), (symbolp(nm) ? mapPut(m, stringDowncase(String(nm)), true) : m));
  }
}

/** Copies key-value entries from a source map into a destination map. */
export function xalModMergeMaps(dst: unknown, srcKeys: unknown, src: unknown): unknown {
  if ((srcKeys === null)) {
    return dst;
  } else {
    return xalModMergeMaps(mapPut(dst, head(srcKeys), src.get(head(srcKeys))), tail(srcKeys), src);
  }
}

/** Pre-scans a module body for `struct`/`defstruct`/`data`/`type` declarations to map local type names to generic arity. */
export function xalModCollectBodyTnames(body: unknown, tmap: unknown): unknown {
  if ((body === null)) {
    return tmap;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)) && (xalProperListLen(f) >= 2n))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type"))) {
        const hdr = xalParseTypeHeader(head(tail(f)));
        if ((!(hdr === null))) {
          return xalModCollectBodyTnames(tail(body), mapPut(tmap, head(hdr), xalProperListLen(tail(hdr))));
        } else {
          return xalModCollectBodyTnames(tail(body), tmap);
        }
      } else {
        return xalModCollectBodyTnames(tail(body), tmap);
      }
    } else {
      return xalModCollectBodyTnames(tail(body), tmap);
    }
  }
}

/** Extracts the field name symbol from either a bare field or typed `(field type)` specifier. */
export function xalModFieldNameSym(spec: unknown): unknown {
  if (pairp(spec)) {
    return head(spec);
  } else {
    return spec;
  }
}

/** Registers a module struct's generated getter (`S-f`) and updater (`S-with-f`) names in the module defmap. */
export function xalModAddStructDefs(nstr: unknown, fields: unknown, defmap: unknown): unknown {
  if ((fields === null)) {
    return cons(true, defmap);
  } else {
    return xalLetOk((fnm(xalModCheckNoSlashSym(xalModFieldNameSym(head(fields)), ("field of struct " + nstr))))(), (() => {
      const d1 = mapPut(defmap, (nstr + "-" + fnm), true);
      const d2 = mapPut(d1, (nstr + "-with-" + fnm), true);
      return xalModAddStructDefs(nstr, tail(fields), d2);
    })());
  }
}

/** Registers a module ADT variant's generated field accessor names (`V-f`) in the module defmap. */
export function xalModAddDataVarDefs(vn: unknown, fspecs: unknown, defmap: unknown): unknown {
  if ((fspecs === null)) {
    return cons(true, defmap);
  } else {
    return xalLetOk((fr(xalModCheckNoSlashSym(xalModFieldNameSym(head(fspecs)), ("field of variant " + vn))))(), xalModAddDataVarDefs(vn, tail(fspecs), mapPut(defmap, (vn + "-" + fr), true)));
  }
}

/** Registers all variant constructors, predicates, field getters, and nullary/ctor tags for a module `data` form. */
export function xalModAddDataVars(tname: unknown, vars: unknown, defmap: unknown, adtset: unknown, mname: unknown): unknown {
  if ((vars === null)) {
    return cons(true, cons(defmap, adtset));
  } else {
    const v = head(vars);
    const vsym = (symbolp(v) ? v : (pairp(v) ? head(v) : null));
    return xalLetOk((vn(xalModCheckNoSlashSym(vsym, ("variant of " + tname))))(), (() => {
      const fspecs = (symbolp(v) ? null : (al_truthy(xalProperListP(tail(v))) ? tail(v) : null));
      const d1 = mapPut(mapPut(defmap, (vn + "-p"), true), vn, true);
      return xalLetOk((dr(xalModAddDataVarDefs(vn, fspecs, d1)))(), (() => {
        const a1 = mapPut(adtset, vn, ((fspecs === null) ? sym("nullary") : sym("ctor")));
        return xalModAddDataVars(tname, tail(vars), dr, a1, mname);
      })());
    })());
  }
}

/** Validates and collects exported symbol names from an `(export ...)` form inside a module. */
export function xalModAddExportsLoop(syms: unknown, mname: unknown, exps: unknown): unknown {
  if ((syms === null)) {
    return cons(true, exps);
  } else {
    return xalLetOk((sr(xalModCheckNoSlashSym(head(syms), ("export in module " + mname))))(), xalModAddExportsLoop(tail(syms), mname, cons(sr, exps)));
  }
}

/** Returns (cons t (vec (reverse exps) defmap typmap adtset (reverse imps))) or (cons nil err) */
export function xalModScanBody(body: unknown, mname: unknown, bodyTmap: unknown, exps: unknown, defmap: unknown, typmap: unknown, adtset: unknown, imps: unknown): unknown {
  if ((body === null)) {
    return cons(true, [reverse(exps), defmap, typmap, adtset, reverse(imps)]);
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        return cons(null, "Module error: nested modules are not allowed");
      } else if (al_equal(hn, "import")) {
        const imps1 = (
          (al_truthy(xalProperListP(f)) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            (!(head(tail(f)) === null)) &&
            (!(al_eq(head(tail(f)), true))))
            ? cons(stringDowncase(String(head(tail(f)))), imps)
            : imps
        );
        return xalModScanBody(tail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps1);
      } else if (al_equal(hn, "export")) {
        if ((!al_truthy(xalProperListP(f)))) {
          return cons(null, ("Module error: invalid export form in module " + mname));
        } else {
          return xalLetOk((er(xalModAddExportsLoop(tail(f), mname, exps)))(), xalModScanBody(tail(body), mname, bodyTmap, er, defmap, typmap, adtset, imps));
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n)))) {
          return cons(null, ("Module error: malformed " + hn + " in module " + mname));
        } else {
          return xalLetOk(hr(xalParseDefunHeaderChecked(head(tail(f))))(nr(xalModCheckNoSlashSym(head(hr), (hn + " in module " + mname)))), xalModScanBody(tail(body), mname, bodyTmap, exps, mapPut(defmap, nr, true), typmap, adtset, imps));
        }
      } else if (al_equal(hn, "defvar")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n)))) {
          return cons(null, ("Module error: malformed " + hn + " in module " + mname));
        } else {
          return xalLetOk((nr(xalModCheckNoSlashSym(head(tail(f)), (hn + " in module " + mname))))(), xalModScanBody(tail(body), mname, bodyTmap, exps, mapPut(defmap, nr, true), typmap, adtset, imps));
        }
      } else if (al_equal(hn, "type")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) === 3n)))) {
          return cons(null, ("Type error: malformed type alias in module " + mname));
        } else {
          return xalLetOk(hr(xalParseTypeAliasHeaderChecked(head(tail(f))))(aname(xalModCheckNoSlashSym(head(hr), ("type alias in module " + mname)))), xalModScanBody(tail(body), mname, bodyTmap, exps, mapPut(defmap, aname, true), mapPut(typmap, aname, xalProperListLen(tail(hr))), adtset, imps));
        }
      } else if ((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem"))) {
        if ((al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 5n))) {
          return xalLetOk((nr(xalModCheckNoSlashSym(head(tail(f)), (hn + " in module " + mname))))(), xalModScanBody(tail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps));
        } else {
          return xalModScanBody(tail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps);
        }
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        if ((!(al_truthy(xalProperListP(f)) && pairp(tail(f))))) {
          return cons(null, ("Module error: invalid struct in module " + mname));
        } else {
          const hdr = xalParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return cons(null, ("Module error: invalid struct header in module " + mname));
          } else {
            return xalLetOk((sname(xalModCheckNoSlashSym(head(hdr), ("struct in module " + mname))))(), (() => {
              const tparams = tail(hdr);
              const fields = xalDefstructRawFieldsWith(tail(tail(f)), bodyTmap, tparams);
              const pres = xalParseParamList(fields);
              if (((head(pres) === null) || (!(al_at(tail(pres), 3n) === null)))) {
                return cons(null, ("Module error: invalid struct fields in " + sname));
              } else {
                const d0 = mapPut(mapPut(mapPut(defmap, (sname + "-p"), true), ("make-" + sname), true), sname, true);
                return xalLetOk((dr(xalModAddStructDefs(sname, fields, d0)))(), xalModScanBody(tail(body), mname, bodyTmap, exps, dr, mapPut(typmap, sname, xalProperListLen(tparams)), adtset, imps));
              }
            })());
          }
        }
      } else if (al_equal(hn, "data")) {
        if ((!(al_truthy(xalProperListP(f)) && pairp(tail(f))))) {
          return cons(null, ("Module error: invalid data type in module " + mname));
        } else {
          const hdr = xalParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return cons(null, ("Module error: invalid data header in module " + mname));
          } else {
            return xalLetOk((tname(xalModCheckNoSlashSym(head(hdr), ("data type in module " + mname))))(), (() => {
              const tparams = tail(hdr);
              const d0 = mapPut(mapPut(defmap, (tname + "-p"), true), tname, true);
              return xalLetOk((vr(xalModAddDataVars(tname, tail(tail(f)), d0, adtset, mname)))(), xalModScanBody(tail(body), mname, bodyTmap, exps, head(vr), mapPut(typmap, tname, xalProperListLen(tparams)), tail(vr), imps));
            })());
          }
        }
      } else {
        return xalModScanBody(tail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps);
      }
    } else {
      return xalModScanBody(tail(body), mname, bodyTmap, exps, defmap, typmap, adtset, imps);
    }
  }
}

/** Verifies that every symbol listed in a module's `(export ...)` clauses is actually defined in that module. */
export function xalModVerifyExports(exps: unknown, defmap: unknown, mname: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return cons(true, acc);
  } else {
    const e = head(exps);
    if ((!defmap.has(e))) {
      return cons(null, ("Module error: exported symbol " + e + " is not defined in module " + mname));
    } else {
      return xalModVerifyExports(tail(exps), defmap, mname, mapPut(acc, e, true));
    }
  }
}

/** Module record in modmap: (vec expmap defmap typmap adtset imps) */
export function xalModCollectLoop(forms: unknown, topSymTmap: unknown, modmap: unknown, modOrder: unknown, topdefs: unknown, toptypes: unknown, topadt: unknown): unknown {
  if ((forms === null)) {
    return cons(true, [modmap, reverse(modOrder), topdefs, toptypes, topadt]);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        if (((!al_truthy(xalProperListP(f))) ||
          (!pairp(tail(f))) ||
          (!symbolp(head(tail(f)))) ||
          (head(tail(f)) === null) ||
          al_eq(head(tail(f)), true))) {
          return cons(null, "Module error: expected (module name ...)");
        } else {
          const mname = stringDowncase(String(head(tail(f))));
          if ((!al_truthy(xalModValidNameP(mname)))) {
            return cons(null, ("Module error: invalid module name " + String(head(tail(f)))));
          } else if (modmap.has(mname)) {
            return cons(null, ("Module error: duplicate module " + mname));
          } else {
            const body = tail(tail(f));
            const bodyTmap = xalModCollectBodyTnames(body, topSymTmap);
            return xalLetOk((sc(xalModScanBody(body, mname, bodyTmap, null, new Map(), new Map(), new Map(), null)))(), (() => {
              const exps = al_at(sc, 0n);
              const defmap = al_at(sc, 1n);
              const typmap = al_at(sc, 2n);
              const adtset = al_at(sc, 3n);
              const imps = al_at(sc, 4n);
              return xalLetOk((vr(xalModVerifyExports(exps, defmap, mname, new Map())))(), (() => {
                const mrec = [vr, defmap, typmap, adtset, imps];
                return xalModCollectLoop(tail(forms), topSymTmap, mapPut(modmap, mname, mrec), cons(mname, modOrder), topdefs, toptypes, topadt);
              })());
            })());
          }
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n)))) {
          return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
        } else {
          return xalLetOk(hr(xalParseDefunHeaderChecked(head(tail(f))))(nr(xalModCheckNoSlashSym(head(hr), hn))), xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, mapPut(topdefs, nr, true), toptypes, topadt));
        }
      } else if (al_equal(hn, "defvar")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) >= 2n)))) {
          return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
        } else {
          return xalLetOk((nr(xalModCheckNoSlashSym(head(tail(f)), hn)))(), xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, mapPut(topdefs, nr, true), toptypes, topadt));
        }
      } else if (al_equal(hn, "type")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) === 3n)))) {
          return cons(null, "Type error: malformed type alias");
        } else {
          return xalLetOk(hr(xalParseTypeAliasHeaderChecked(head(tail(f))))(aname(xalModCheckNoSlashSym(head(hr), "type alias"))), xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, mapPut(toptypes, aname, xalProperListLen(tail(hr))), topadt));
        }
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        if ((!(al_truthy(xalProperListP(f)) && pairp(tail(f))))) {
          return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
        } else {
          const hdr = xalParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
          } else {
            return xalLetOk((sr(xalModCheckNoSlashSym(head(hdr), "struct")))(), xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, mapPut(toptypes, sr, xalProperListLen(tail(hdr))), topadt));
          }
        }
      } else if (al_equal(hn, "data")) {
        if ((!(al_truthy(xalProperListP(f)) && pairp(tail(f))))) {
          return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
        } else {
          const hdr = xalParseTypeHeader(head(tail(f)));
          if ((hdr === null)) {
            return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
          } else {
            return xalLetOk((tr(xalModCheckNoSlashSym(head(hdr), "data")))(vr(xalModAddDataVars(tr, tail(tail(f)), topdefs, topadt, ""))), xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, head(vr), mapPut(toptypes, tr, xalProperListLen(tail(hdr))), tail(vr)));
          }
        }
      } else {
        return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
      }
    } else {
      return xalModCollectLoop(tail(forms), topSymTmap, modmap, modOrder, topdefs, toptypes, topadt);
    }
  }
}

/** Formats a circular module import path (`a -> b -> a`) from the DFS active stack for error reporting. */
export function xalModFmtCycleLoop(active: unknown, target: unknown, acc: unknown): unknown {
  if ((active === null)) {
    return xalJoin(cons(target, acc), " -> ");
  } else {
    const m = head(active);
    if (al_equal(m, target)) {
      return xalJoin(cons(m, acc), " -> ");
    } else {
      return xalModFmtCycleLoop(tail(active), target, cons(m, acc));
    }
  }
}

/** Pushes known imported module names onto the cycle-detection DFS stack. */
export function xalModPushCycleDeps(imps: unknown, modmap: unknown, stk: unknown): unknown {
  if ((imps === null)) {
    return stk;
  } else {
    const imp = head(imps);
    if (modmap.has(imp)) {
      return xalModPushCycleDeps(tail(imps), modmap, cons(cons(sym("visit"), imp), stk));
    } else {
      return xalModPushCycleDeps(tail(imps), modmap, stk);
    }
  }
}

/** Tail-recursive 3-color DFS over module imports that fails closed on circular module dependencies. */
export function xalModCycleDfsLoop(stk: unknown, visiting: unknown, active: unknown, visited: unknown, modmap: unknown): unknown {
  if ((stk === null)) {
    return cons(true, null);
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    const tag = head(fr);
    const mname = tail(fr);
    if (al_eq(tag, sym("finish"))) {
      return xalModCycleDfsLoop(rem, mapDel(visiting, mname), tail(active), mapPut(visited, mname, true), modmap);
    } else if (visited.has(mname)) {
      return xalModCycleDfsLoop(rem, visiting, active, visited, modmap);
    } else if (visiting.has(mname)) {
      return cons(
        null,
        ("Module error: circular import detected: " + xalModFmtCycleLoop(active, mname, [mname]))
      );
    } else {
      const imps = al_at(modmap.get(mname), 4n);
      const st1 = cons(cons(sym("finish"), mname), rem);
      const st2 = xalModPushCycleDeps(reverse(imps), modmap, st1);
      return xalModCycleDfsLoop(st2, mapPut(visiting, mname, true), cons(mname, active), visited, modmap);
    }
  }
}

/** Builds the initial DFS worklist of `(visit . mod-name)` frames in module declaration order. */
export function xalModInitCycleStk(modOrder: unknown, acc: unknown): unknown {
  if ((modOrder === null)) {
    return reverse(acc);
  } else {
    return xalModInitCycleStk(tail(modOrder), cons(cons(sym("visit"), head(modOrder)), acc));
  }
}

/** Checks the entire module dependency graph for circular imports before flattening. */
export function xalModCheckCycles(modOrder: unknown, modmap: unknown): unknown {
  return xalModCycleDfsLoop(xalModInitCycleStk(modOrder, null), new Map(), null, new Map(), modmap);
}

/** Validates every symbol in an `(import mod :only (...))` list against the target module's export map. */
export function xalModParseOnlyList(syms: unknown, tname: unknown, expmap: unknown, onlyset: unknown): unknown {
  if ((syms === null)) {
    return cons(true, onlyset);
  } else {
    return xalLetOk((s(xalModCheckNoSlashSym(head(syms), (":only import of " + tname))))(), (
      (!expmap.has(s))
        ? cons(null, ("Module error: symbol " + s + " is not exported by module " + tname))
        : xalModParseOnlyList(tail(syms), tname, expmap, mapPut(onlyset, s, true))
    ));
  }
}

/** Parses `:as` alias and `:only` filter options on an `(import ...)` declaration, rejecting duplicates/unknowns. */
export function xalModParseImpOpts(opts: unknown, tname: unknown, expmap: unknown, alias: unknown, onlyset: unknown, hasonly: unknown): unknown {
  if ((opts === null)) {
    return cons(true, [alias, onlyset, hasonly]);
  } else {
    const kw = head(opts);
    if ((!symbolp(kw))) {
      return cons(null, ("Module error: invalid import option in import of " + tname));
    } else {
      const ks = stringDowncase(String(kw));
      if (al_equal(ks, ":as")) {
        if ((!(alias === null))) {
          return cons(null, ("Module error: duplicate :as option in import of " + tname));
        } else if (((!pairp(tail(opts))) ||
          (!symbolp(head(tail(opts)))) ||
          (head(tail(opts)) === null) ||
          al_eq(head(tail(opts)), true))) {
          return cons(null, ("Module error: invalid :as option in import of " + tname));
        } else {
          const al = stringDowncase(String(head(tail(opts))));
          if ((!al_truthy(xalModValidSegP(al)))) {
            return cons(null, ("Module error: invalid import alias " + String(head(tail(opts)))));
          } else {
            return xalModParseImpOpts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly);
          }
        }
      } else if (al_equal(ks, ":only")) {
        if ((al_truthy(hasonly) || (!pairp(tail(opts))) || (!al_truthy(xalProperListP(head(tail(opts))))))) {
          return cons(null, ("Module error: invalid :only option in import of " + tname));
        } else {
          return xalLetOk((xalModParseOnlyList(head(tail(opts)), tname, expmap, new Map()))(), xalModParseImpOpts(tail(tail(opts)), tname, expmap, alias, or, true));
        }
      } else {
        return cons(null, ("Module error: unknown import option " + ks));
      }
    }
  }
}

/** Binds unqualified imported names in scope while rejecting conflicts with local defs or other imports. */
export function xalModBindUnqualKeys(keys: unknown, tname: unknown, curmod: unknown, localdefs: unknown, unqual: unknown): unknown {
  if ((keys === null)) {
    return cons(true, unqual);
  } else {
    const k = head(keys);
    if (((!(curmod === null)) && localdefs.has(k))) {
      return cons(
        null,
        ("Module error: ambiguous import of " + k + " conflicts with local definition in " + curmod)
      );
    } else {
      const prev = unqual.get(k);
      const nq = (tname + "/" + k);
      if (((!(prev === null)) && (!(al_equal(tail(prev), nq))))) {
        return cons(
          null,
          ("Module error: ambiguous unqualified import of " + k + " from " + head(prev) + " and " + tname)
        );
      } else {
        return xalModBindUnqualKeys(tail(keys), tname, curmod, localdefs, mapPut(unqual, k, cons(tname, nq)));
      }
    }
  }
}

/** Validates an `(import ...)` form (self-import, unknown module, alias clash) and updates unqualified/alias maps. */
export function xalModProcessImport(impform: unknown, curmod: unknown, localdefs: unknown, unqual: unknown, aliases: unknown, modmap: unknown): unknown {
  if (((!al_truthy(xalProperListP(impform))) ||
    (!pairp(tail(impform))) ||
    (!symbolp(head(tail(impform)))) ||
    (head(tail(impform)) === null) ||
    al_eq(head(tail(impform)), true))) {
    return cons(null, "Module error: invalid import declaration");
  } else {
    const tname = stringDowncase(String(head(tail(impform))));
    if ((!al_truthy(xalModValidNameP(tname)))) {
      return cons(null, ("Module error: invalid module name " + String(head(tail(impform)))));
    } else if (((!(curmod === null)) && al_equal(tname, curmod))) {
      return cons(null, ("Module error: module cannot import itself: " + curmod));
    } else if ((!modmap.has(tname))) {
      return cons(null, ("Module error: unknown module " + tname));
    } else {
      const mrec = modmap.get(tname);
      const expmap = al_at(mrec, 0n);
      return xalLetOk((op(xalModParseImpOpts(tail(tail(impform)), tname, expmap, null, new Map(), null)))(), (() => {
        const alias = al_at(op, 0n);
        const onlyset = al_at(op, 1n);
        const hasonly = al_at(op, 2n);
        const allowed = (al_truthy(hasonly) ? onlyset : expmap);
        const qallowed = ((alias === null) ? expmap : allowed);
        const apfx = ((alias === null) ? tname : alias);
        const aprev = aliases.get(apfx);
        if (((!(aprev === null)) && (!(al_equal(al_at(aprev, 0n), tname))))) {
          return cons(null, ("Module error: duplicate import alias " + apfx));
        } else {
          const naliases = mapPut(aliases, apfx, [tname, qallowed, expmap]);
          if ((alias === null)) {
            return xalLetOk((ur(xalModBindUnqualKeys(mapKeys(allowed), tname, curmod, localdefs, unqual)))(), cons(true, cons(ur, naliases)));
          } else {
            return cons(true, cons(unqual, naliases));
          }
        }
      })());
    }
  }
}

/**
 * env = (vec curmod defmap typmap adtset unqual aliases modmap tpset toptypes)
 * Returns the generic arity of an exported type in a target module, or nil if absent or unexported.
 */
export function xalModTypeArityInMod(tmod: unknown, nm: unknown, modmap: unknown): unknown {
  if ((!modmap.has(tmod))) {
    return null;
  } else {
    const mrec = modmap.get(tmod);
    const expmap = al_at(mrec, 0n);
    const typmap = al_at(mrec, 2n);
    if ((expmap.has(nm) && typmap.has(nm))) {
      return typmap.get(nm);
    } else {
      return null;
    }
  }
}

/** Tests whether a name is an exported `struct` or `data` type of a given module. */
export function xalModIsExportedTypeP(tmod: unknown, nm: unknown, modmap: unknown): unknown {
  return al_bool((!(xalModTypeArityInMod(tmod, nm, modmap) === null)));
}

/** Tests whether a symbol name is recorded as a nullary ADT constructor in an `adtset` map. */
export function xalModIsNullaryAdtP(nm: unknown, adtset: unknown): unknown {
  return (
    al_bool((!(adtset === null))) &&
    (al_bool(adtset.has(nm)) && al_eq(adtset.get(nm), sym("nullary")))
  );
}

/** Checks whether an unqualified match-pattern symbol resolves to a local or imported nullary ADT constructor. */
export function xalModIsAdtCtorP(nm: unknown, unqual: unknown, env: unknown): unknown {
  const curmod = al_at(env, 0n);
  const adtset = al_at(env, 3n);
  const modmap = al_at(env, 6n);
  if (((!(curmod === null)) && al_truthy(xalModIsNullaryAdtP(nm, adtset)))) {
    return true;
  } else if (((unqual === null) || (!unqual.has(nm)))) {
    return null;
  } else {
    const tmod = head(unqual.get(nm));
    if ((!modmap.has(tmod))) {
      return null;
    } else {
      const mrec = modmap.get(tmod);
      return ((al_at(mrec, 0n)).has(nm) ? xalModIsNullaryAdtP(nm, al_at(mrec, 3n)) : null);
    }
  }
}

/** Rewrites a value or type symbol to its canonical `mod/name` form, enforcing export/import visibility rules. */
export function xalModRwSym(s: unknown, lex: unknown, istype: unknown, env: unknown): unknown {
  if (((!symbolp(s)) || (s === null) || al_eq(s, true))) {
    return cons(true, s);
  } else {
    const nm = stringDowncase(String(s));
    if ((al_equal(nm, "/") || al_equal(nm, "fx/") || al_equal(nm, "f64/"))) {
      return cons(true, s);
    } else if (((!(lex === null)) && lex.has(nm))) {
      return cons(true, s);
    } else {
      const curmod = al_at(env, 0n);
      const defmap = al_at(env, 1n);
      const typmap = al_at(env, 2n);
      const unqual = al_at(env, 4n);
      const aliases = al_at(env, 5n);
      const modmap = al_at(env, 6n);
      const sl = xalLastSlashLoop(nm, 0n, -1n);
      if ((sl >= 0n)) {
        const pfx = al_sub(nm, 0n, sl);
        const mem = al_sub(nm, al_wrap((sl + 1n)), al_len(nm));
        if (((al_len(pfx) === 0n) || (al_len(mem) === 0n))) {
          return cons(null, ("Module error: invalid qualified symbol " + nm));
        } else if ((!aliases.has(pfx))) {
          if ((!modmap.has(pfx))) {
            return cons(null, ("Module error: undefined alias " + pfx + " in " + nm));
          } else {
            const expmap = al_at(modmap.get(pfx), 0n);
            if ((!expmap.has(mem))) {
              return cons(null, ("Module error: symbol " + mem + " is not exported by module " + pfx));
            } else {
              return cons(null, ("Module error: module " + pfx + " is not imported for " + nm));
            }
          }
        } else {
          const arec = aliases.get(pfx);
          const tm = al_at(arec, 0n);
          const impAllowed = al_at(arec, 1n);
          const expAllowed = al_at(arec, 2n);
          if ((!expAllowed.has(mem))) {
            return cons(null, ("Module error: symbol " + mem + " is not exported by module " + tm));
          } else if ((!impAllowed.has(mem))) {
            return cons(null, ("Module error: symbol " + mem + " is not imported from module " + tm));
          } else {
            return cons(true, stringToSymbol((tm + "/" + mem)));
          }
        }
      } else if (al_truthy(istype)) {
        if (((!(curmod === null)) && (!(typmap === null)) && typmap.has(nm))) {
          return cons(true, stringToSymbol((curmod + "/" + nm)));
        } else if (((!(unqual === null)) && unqual.has(nm))) {
          const uhit = unqual.get(nm);
          if (al_truthy(xalModIsExportedTypeP(head(uhit), nm, modmap))) {
            return cons(true, stringToSymbol(tail(uhit)));
          } else {
            return cons(true, s);
          }
        } else {
          return cons(true, s);
        }
      } else if (((!(curmod === null)) && (!(defmap === null)) && defmap.has(nm))) {
        return cons(true, stringToSymbol((curmod + "/" + nm)));
      } else if (((!(unqual === null)) && unqual.has(nm))) {
        return cons(true, stringToSymbol(tail(unqual.get(nm))));
      } else {
        return cons(true, s);
      }
    }
  }
}

/** Adds unqualified imported exported types and their generic arities to the active type-arity map. */
export function xalModCollectTypsUnqual(ks: unknown, unqual: unknown, modmap: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const tmod = head(unqual.get(k));
    const ar = xalModTypeArityInMod(tmod, k, modmap);
    return xalModCollectTypsUnqual(tail(ks), unqual, modmap, ((ar === null) ? acc : mapPut(acc, k, ar)));
  }
}

/** Combines top-level types, current-module types, and unqualified imported types into a unified type-arity map. */
export function xalModAllTypesEnv(env: unknown): unknown {
  const typmap = al_at(env, 2n);
  const unqual = al_at(env, 4n);
  const modmap = al_at(env, 6n);
  const toptypes = al_at(env, 8n);
  const base0 = ((toptypes === null) ? new Map() : toptypes);
  const base1 = ((typmap === null) ? base0 : xalModMergeMaps(base0, mapKeys(typmap), typmap));
  return xalModCollectTypsUnqual(((unqual === null) ? null : mapKeys(unqual)), unqual, modmap, base1);
}

/** Converts a string-keyed type-arity map into a symbol-keyed map for `xal-defstruct-raw-fields-with`. */
export function xalModToSymTmap(keys: unknown, m: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    return xalModToSymTmap(tail(keys), m, mapPut(acc, stringToSymbol(k), m.get(k)));
  }
}

/** Resolves the generic arity of a local, unqualified-imported, top-level, or alias-qualified type symbol. */
export function xalModTypeAritySym(t0: unknown, env: unknown): unknown {
  if (((!symbolp(t0)) || (t0 === null) || al_eq(t0, true))) {
    return null;
  } else {
    const nm = stringDowncase(String(t0));
    const sl = xalLastSlashLoop(nm, 0n, -1n);
    const modmap = al_at(env, 6n);
    if ((sl >= 0n)) {
      const pfx = al_sub(nm, 0n, sl);
      const mem = al_sub(nm, al_wrap((sl + 1n)), al_len(nm));
      const aliases = al_at(env, 5n);
      if (((al_len(pfx) > 0n) && (al_len(mem) > 0n) && (!(aliases === null)) && aliases.has(pfx))) {
        const arec = aliases.get(pfx);
        const tm = al_at(arec, 0n);
        if ((al_at(arec, 1n)).has(mem)) {
          return xalModTypeArityInMod(tm, mem, modmap);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      const tpset = al_at(env, 7n);
      const typmap = al_at(env, 2n);
      const unqual = al_at(env, 4n);
      const toptypes = al_at(env, 8n);
      if (((!(tpset === null)) && tpset.has(nm))) {
        return 0n;
      } else if (((!(typmap === null)) && typmap.has(nm))) {
        return typmap.get(nm);
      } else if (((!(unqual === null)) && unqual.has(nm))) {
        return xalModTypeArityInMod(head(unqual.get(nm)), nm, modmap);
      } else if (((!(toptypes === null)) && toptypes.has(nm))) {
        return toptypes.get(nm);
      } else {
        return null;
      }
    }
  }
}

/** Validates a list of type arguments against the module flattener's visibility environment. */
export function xalModTypeExprListP(xs: unknown, env: unknown, allowBang: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xalModTypeExprPWith(head(xs), env, allowBang, true)))) {
    return xalModTypeExprListP(tail(xs), env, allowBang);
  } else {
    return null;
  }
}

/** Recognizes built-in and module-visible user type expressions while enforcing `!` and type-arg placement rules. */
export function xalModTypeExprPWith(expr: unknown, env: unknown, allowBang: unknown, inArg: unknown): unknown {
  if ((expr === null)) {
    return al_bool((inArg === null));
  } else if (symbolp(expr)) {
    if ((al_eq(expr, true) || al_eq(expr, sym("_")))) {
      return al_bool((inArg === null));
    } else if (al_truthy(xalSymBangP(expr))) {
      return (al_truthy(allowBang) ? xalKnownTypeSymP(expr) : null);
    } else {
      const ar = xalModTypeAritySym(expr, env);
      return al_or(xalKnownTypeSymP(expr), () => (al_bool((!(ar === null))) && al_bool((ar === 0n))));
    }
  } else if ((pairp(expr) &&
    al_truthy(xalProperListP(expr)) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_truthy(xalnTagP(expr, true)))))) {
    const hd = head(expr);
    const args = tail(expr);
    const hasBang = xalSymBangP(hd);
    const s = xalUnbangTypeStr(hd);
    const n = xalProperListLen(args);
    if (al_truthy(hasBang)) {
      return (
        al_truthy(allowBang)
          ? (al_equal(s, "vec") ? ((n === 1n) ? xalModTypeExprPWith(head(args), env, null, true) : null) : (al_equal(s, "map") ? ((n === 2n) ? xalModTypeExprListP(args, env, null) : null) : null))
          : null
      );
    } else if ((al_equal(s, "list") || al_equal(s, "vec") || al_equal(s, "pvec"))) {
      return ((n === 1n) ? xalModTypeExprPWith(head(args), env, null, true) : null);
    } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
      return ((n === 2n) ? xalModTypeExprListP(args, env, null) : null);
    } else if (al_equal(s, "values")) {
      return ((n >= 1n) ? xalModTypeExprListP(args, env, null) : null);
    } else if (al_equal(s, "struct")) {
      return (
        (n === 1n)
          ? (
            symbolp(head(args))
              ? (
                (!(head(args) === null))
                  ? ((!(al_eq(head(args), true))) ? xalModTypeExprPWith(head(args), env, null, true) : null)
                  : null
              )
              : null
          )
          : null
      );
    } else if ((al_equal(s, "fn") || al_equal(s, "function"))) {
      return (
        (n === 2n)
          ? (
            al_truthy(xalProperListP(head(args)))
              ? (
                al_truthy(xalModTypeExprListP(head(args), env, null))
                  ? xalModTypeExprPWith(head(tail(args)), env, null, true)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      const ar = xalModTypeAritySym(hd, env);
      return (
        (!(ar === null))
          ? ((ar > 0n) ? ((n === ar) ? xalModTypeExprListP(args, env, null) : null) : null)
          : null
      );
    }
  } else {
    return null;
  }
}

/** Recognizes top-level built-in and module-visible user type expressions so return refinements split accurately. */
export function xalModTypeExprP(expr: unknown, env: unknown): unknown {
  return xalModTypeExprPWith(expr, env, true, null);
}

/** Alias delegating module-aware type-expression recognition to `xal-mod-type-expr-p`. */
export function xalModLooksLikeTypeP(expr: unknown, env: unknown): unknown {
  return xalModTypeExprP(expr, env);
}

/**
 * Tail-recursive type rewriter: returns (cons t new-type) or (cons nil err)
 * CPS helper initiating tail-recursive rewriting over a list of type-expression components.
 */
export function xalModRwTypeList(xs: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xalModRwTypeCont(cons(true, null), tpset, env, kstk);
  } else {
    return xalModRwTypeEval(head(xs), tpset, env, cons([null, tail(xs)], kstk));
  }
}

/** CPS evaluator rewriting type symbols in a type expression while leaving `!`-prefixed linear types intact. */
export function xalModRwTypeEval(texpr: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if (symbolp(texpr)) {
    if (((texpr === null) || al_eq(texpr, true))) {
      return xalModRwTypeCont(cons(true, texpr), tpset, env, kstk);
    } else {
      const s = String(texpr);
      if (((al_len(s) > 0n) && (al_at(s, 0n) === 33n))) {
        return xalModRwTypeCont(cons(true, texpr), tpset, env, kstk);
      } else {
        return xalModRwTypeCont(xalModRwSym(texpr, tpset, true, env), tpset, env, kstk);
      }
    }
  } else if ((pairp(texpr) && al_truthy(xalProperListP(texpr)))) {
    return xalModRwTypeList(texpr, tpset, env, kstk);
  } else {
    return xalModRwTypeCont(cons(true, texpr), tpset, env, kstk);
  }
}

/** CPS continuation reconstructing rewritten compound type lists without recursion depth limits. */
export function xalModRwTypeCont(res: unknown, tpset: unknown, env: unknown, kstk: unknown): unknown {
  if ((head(res) === null)) {
    return res;
  } else if ((kstk === null)) {
    return res;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const ndone = cons(tail(res), al_at(fr, 0n));
    const todo = al_at(fr, 1n);
    if ((todo === null)) {
      return xalModRwTypeCont(cons(true, reverse(ndone)), tpset, env, rem);
    } else {
      return xalModRwTypeEval(head(todo), tpset, env, cons([ndone, tail(todo)], rem));
    }
  }
}

/** Rewrites all module-local and imported type names inside a type expression into qualified `mod/type` symbols. */
export function xalModRwType(texpr: unknown, tpset: unknown, env: unknown): unknown {
  const effTp = ((tpset === null) ? al_at(env, 7n) : tpset);
  return xalModRwTypeEval(texpr, effTp, env, null);
}

/** Tail-recursive match-pattern rewriter: returns (cons t (cons new-pat pvars)) or (cons nil err) */
export function xalModPatEval(pat: unknown, headp: unknown, env: unknown, pvars: unknown, kstk: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return xalModPatCont(cons(true, pat), pvars, env, kstk);
  } else if (symbolp(pat)) {
    const sn = stringDowncase(String(pat));
    if (al_equal(sn, "_")) {
      return xalModPatCont(cons(true, pat), pvars, env, kstk);
    } else if (al_truthy(headp)) {
      return xalModPatCont(xalModRwSym(pat, null, null, env), pvars, env, kstk);
    } else if (((xalLastSlashLoop(sn, 0n, -1n) >= 0n) || al_truthy(xalModIsAdtCtorP(sn, al_at(env, 4n), env)))) {
      return xalModPatCont(xalModRwSym(pat, null, null, env), pvars, env, kstk);
    } else {
      return xalModPatCont(cons(true, pat), mapPut(pvars, sn, true), env, kstk);
    }
  } else if (((!pairp(pat)) || (!al_truthy(xalProperListP(pat))))) {
    return xalModPatCont(cons(true, pat), pvars, env, kstk);
  } else {
    const hd = head(pat);
    if (((!symbolp(hd)) || (hd === null) || al_eq(hd, true))) {
      return xalModPatCont(cons(true, pat), pvars, env, kstk);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xalModPatCont(cons(true, pat), pvars, env, kstk);
      } else {
        return xalLetOk((hdr(
          (
            (al_equal(hn, "cons") || al_equal(hn, "vec") || al_equal(hn, "list") || al_equal(hn, "or"))
              ? cons(true, hd)
              : xalModRwSym(hd, null, null, env)
          )
        ))(), xalModPatList(tail(pat), env, pvars, cons([0n, hdr, null], kstk)));
      }
    }
  }
}

/** CPS helper rewriting sub-patterns of a compound `match` pattern while collecting bound pattern vars. */
export function xalModPatList(xs: unknown, env: unknown, pvars: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xalModPatCont(cons(true, null), pvars, env, kstk);
  } else {
    return xalModPatEval(head(xs), null, env, pvars, cons([1n, null, tail(xs)], kstk));
  }
}

/** CPS continuation reassembling rewritten `match` patterns and threading collected pattern variables. */
export function xalModPatCont(res: unknown, pvars: unknown, env: unknown, kstk: unknown): unknown {
  if ((head(res) === null)) {
    return res;
  } else if ((kstk === null)) {
    return cons(true, cons(tail(res), pvars));
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const tag = al_at(fr, 0n);
    if ((tag === 0n)) {
      return xalModPatCont(cons(true, cons(al_at(fr, 1n), tail(res))), pvars, env, rem);
    } else {
      const ndone = cons(tail(res), al_at(fr, 1n));
      const todo = al_at(fr, 2n);
      if ((todo === null)) {
        return xalModPatCont(cons(true, reverse(ndone)), pvars, env, rem);
      } else {
        return xalModPatEval(head(todo), null, env, pvars, cons([1n, ndone, tail(todo)], rem));
      }
    }
  }
}

/** Rewrites any type annotation on a `let`/`let*` binding LHS `(x ty)` without qualifying the bound variable name. */
export function xalModRwBndPair(b: unknown, tpset: unknown, env: unknown): unknown {
  if ((!pairp(b))) {
    return cons(true, b);
  } else {
    const lhs = head(b);
    if ((pairp(lhs) && al_truthy(xalProperListP(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
      return xalLetOk((tr(xalModRwType(head(tail(lhs)), tpset, env)))(), cons(true, [head(lhs), tr]));
    } else {
      return cons(true, lhs);
    }
  }
}

/** Extracts the lowercased bound variable name from a bare or typed `let` binding LHS. */
export function xalModBndVarName(lhs: unknown): unknown {
  const s = (pairp(lhs) ? head(lhs) : lhs);
  if ((symbolp(s) && (!(s === null)) && (!(al_eq(s, true))))) {
    return stringDowncase(String(s));
  } else {
    return null;
  }
}

/** Adds all variable names from a parallel `let` binding list into the lexical-shadowing map. */
export function xalModAddBndsLex(bnds: unknown, lex: unknown): unknown {
  if ((bnds === null)) {
    return lex;
  } else {
    const b = head(bnds);
    const vn = (pairp(b) ? xalModBndVarName(head(b)) : null);
    return xalModAddBndsLex(tail(bnds), ((vn === null) ? lex : mapPut(lex, vn, true)));
  }
}

/** Rewrites parameter type annotations and refinement predicates in a function or lambda parameter list. */
export function xalModRwParamsLoop(ps: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return cons(true, cons(reverse(acc), lex));
  } else if ((!pairp(ps))) {
    return cons(null, "Module error: malformed parameter list");
  } else {
    const p = head(ps);
    if (symbolp(p)) {
      return xalModRwParamsLoop(tail(ps), lex, env, cons(p, acc));
    } else if ((pairp(p) && al_truthy(xalProperListP(p)) && (xalProperListLen(p) === 2n))) {
      return xalLetOk((tr(xalModRwType(head(tail(p)), null, env)))(), xalModRwParamsLoop(tail(ps), lex, env, cons([head(p), tr], acc)));
    } else if ((pairp(p) && al_truthy(xalProperListP(p)) && (xalProperListLen(p) === 3n))) {
      return xalLetOk((tr(xalModRwType(head(tail(p)), null, env)))(pr(xalModRwExprEval(nth(2n, p), lex, env, null))), xalModRwParamsLoop(tail(ps), lex, env, cons([head(p), tr, pr], acc)));
    } else {
      return xalModRwParamsLoop(tail(ps), lex, env, cons(p, acc));
    }
  }
}

/** Extends lexical scope with parameter names before rewriting their type annotations and refinement clauses. */
export function xalModRwParams(ps: unknown, lex: unknown, env: unknown): unknown {
  const nlex = (al_truthy(xalProperListP(ps)) ? xalModSymListToStrMap(ps, ((lex === null) ? new Map() : lex)) : ((lex === null) ? new Map() : lex));
  return xalModRwParamsLoop(ps, nlex, env, null);
}

/**
 * Tail-recursive expression rewriter: returns (cons t new-expr) or (cons nil err)
 * CPS helper rewriting a list of expressions under a shared lexical environment.
 */
export function xalModRwExprList(xs: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((xs === null)) {
    return xalModRwExprCont(cons(true, null), lex, env, kstk);
  } else {
    return xalModRwExprEval(head(xs), lex, env, cons([0n, null, tail(xs), lex], kstk));
  }
}

/** CPS helper rewriting each `cond` clause's test and body expressions in sequence. */
export function xalModRwCondStep(cls: unknown, ndone: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xalModRwExprCont(cons(true, reverse(ndone)), lex, env, kstk);
  } else {
    const cl0 = head(cls);
    if ((pairp(cl0) && al_truthy(xalProperListP(cl0)))) {
      return xalModRwExprList(cl0, lex, env, cons([5n, ndone, tail(cls), lex], kstk));
    } else {
      return cons(null, "Module error: malformed cond clause");
    }
  }
}

/** CPS helper rewriting `case` clause bodies while leaving quoted datum key lists untouched. */
export function xalModRwCaseStep(cls: unknown, ndone: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xalModRwExprCont(cons(true, reverse(ndone)), lex, env, kstk);
  } else {
    const cl0 = head(cls);
    if ((pairp(cl0) && al_truthy(xalProperListP(cl0)))) {
      return xalModRwExprList(tail(cl0), lex, env, cons([7n, ndone, tail(cls), head(cl0), lex], kstk));
    } else {
      return cons(null, "Module error: malformed case clause");
    }
  }
}

/** CPS helper rewriting `match` arm patterns, optional `:when` guards, and bodies under pattern-extended lexical scope. */
export function xalModRwMatchStep(cls: unknown, ndone: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((cls === null)) {
    return xalModRwExprCont(cons(true, reverse(ndone)), lex, env, kstk);
  } else {
    const cl0 = head(cls);
    const sr = xalSplitMatchClause(cl0);
    if ((al_at(sr, 0n) === null)) {
      return cons(null, "Module error: malformed match clause");
    } else {
      const pat = al_at(sr, 1n);
      const hasg = al_at(sr, 2n);
      const guard = al_at(sr, 3n);
      const body = al_at(sr, 4n);
      return xalLetOk((pr(xalModPatEval(pat, null, env, ((lex === null) ? new Map() : lex), null)))(), (() => {
        const npat = head(pr);
        const clex = tail(pr);
        if (al_truthy(hasg)) {
          return xalModRwExprEval(guard, clex, env, cons([9n, ndone, tail(cls), npat, body, clex, lex], kstk));
        } else {
          return xalModRwExprList(body, clex, env, cons([8n, ndone, tail(cls), npat, null, null, lex], kstk));
        }
      })());
    }
  }
}

/** CPS expression rewriter qualifying module/imported references while respecting lexical shadowing and special forms. */
export function xalModRwExprEval(expr: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if (vecp(expr)) {
    return xalModRwExprCont(cons(true, expr), lex, env, kstk);
  } else if ((!pairp(expr))) {
    if (symbolp(expr)) {
      return xalModRwExprCont(xalModRwSym(expr, lex, null, env), lex, env, kstk);
    } else {
      return xalModRwExprCont(cons(true, expr), lex, env, kstk);
    }
  } else if ((!al_truthy(xalProperListP(expr)))) {
    return xalModRwExprCont(cons(true, expr), lex, env, kstk);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if (((!symbolp(hd)) || (hd === null) || al_eq(hd, true))) {
      return xalModRwExprList(expr, lex, env, kstk);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xalModRwExprCont(cons(true, expr), lex, env, kstk);
      } else if (al_equal(hn, "module")) {
        return cons(null, "Module error: module must be at top level");
      } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
        if (((!pairp(args)) || (!al_truthy(xalProperListP(head(args)))))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          const bnds = head(args);
          const body = tail(args);
          if ((bnds === null)) {
            return xalModRwExprList(body, lex, env, cons([1n, [hd, null]], kstk));
          } else {
            const b0 = head(bnds);
            if ((!(pairp(b0) && al_truthy(xalProperListP(b0)) && (xalProperListLen(b0) === 2n)))) {
              return xalModRwExprCont(cons(true, expr), lex, env, kstk);
            } else {
              return xalLetOk((lr(xalModRwBndPair(b0, null, env)))(), xalModRwExprEval(head(tail(b0)), lex, env, cons([2n, hd, null, tail(bnds), body, lr, lex, al_equal(hn, "let*"), lex], kstk)));
            }
          }
        }
      } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
        if (((!pairp(args)) || (!pairp(tail(args))) || (!al_truthy(xalProperListP(head(args)))))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          const nlex = xalModSymListToStrMap(head(args), ((lex === null) ? new Map() : lex));
          return xalModRwExprEval(head(tail(args)), lex, env, cons([3n, hd, head(args), tail(tail(args)), nlex], kstk));
        }
      } else if (al_equal(hn, "lambda")) {
        if ((!pairp(args))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          return xalLetOk((pr(xalModRwParams(head(args), lex, env)))(), (() => {
            const nparams = head(pr);
            const nlex = tail(pr);
            return xalModRwExprList(tail(args), nlex, env, cons([1n, [hd, nparams]], kstk));
          })());
        }
      } else if (al_equal(hn, "case")) {
        if ((!pairp(args))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          return xalModRwExprEval(head(args), lex, env, cons([4n, hd, tail(args), lex], kstk));
        }
      } else if (al_equal(hn, "cond")) {
        return xalModRwCondStep(args, null, lex, env, cons([1n, [hd]], kstk));
      } else if (al_equal(hn, "match")) {
        if ((!pairp(args))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          return xalModRwExprEval(head(args), lex, env, cons([6n, hd, tail(args), lex], kstk));
        }
      } else if ((al_equal(hn, "if") ||
        al_equal(hn, "and") ||
        al_equal(hn, "or") ||
        al_equal(hn, "progn") ||
        al_equal(hn, "while") ||
        al_equal(hn, "with-arena") ||
        al_equal(hn, "values") ||
        al_equal(hn, "future") ||
        al_equal(hn, "->>"))) {
        return xalModRwExprList(args, lex, env, cons([1n, [hd]], kstk));
      } else if ((al_equal(hn, "setq") || al_equal(hn, "defvar"))) {
        if ((!pairp(args))) {
          return xalModRwExprCont(cons(true, expr), lex, env, kstk);
        } else {
          return xalLetOk((vr(xalModRwSym(head(args), lex, null, env)))(), xalModRwExprList(tail(args), lex, env, cons([1n, [hd, vr]], kstk)));
        }
      } else {
        return xalLetOk((hr(xalModRwSym(hd, lex, null, env)))(), xalModRwExprList(args, lex, env, cons([1n, [hr]], kstk)));
      }
    }
  }
}

/** CPS continuation machine reassembling rewritten expressions across list, `let`/`let*`, `bind`, `case`, `cond`, and `match` frames. */
export function xalModRwExprCont(res: unknown, lex: unknown, env: unknown, kstk: unknown): unknown {
  if ((head(res) === null)) {
    return res;
  } else if ((kstk === null)) {
    return res;
  } else {
    const val = tail(res);
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = al_at(fr, 0n);
    switch (kind) {
      case 0n:
      {
        const ndone = cons(val, al_at(fr, 1n));
        const todo = al_at(fr, 2n);
        const clex = al_at(fr, 3n);
        if ((todo === null)) {
          return xalModRwExprCont(cons(true, reverse(ndone)), lex, env, rem);
        } else {
          return xalModRwExprEval(head(todo), clex, env, cons([0n, ndone, tail(todo), clex], rem));
        }
      }
      case 1n:
      {
        return xalModRwExprCont(cons(true, xalAppendFast(al_at(fr, 1n), val)), lex, env, rem);
      }
      case 2n:
      {
        const hd = al_at(fr, 1n);
        const ndone = cons([al_at(fr, 5n), val], al_at(fr, 2n));
        const btodo = al_at(fr, 3n);
        const body = al_at(fr, 4n);
        const curlex = al_at(fr, 6n);
        const isstar = al_at(fr, 7n);
        const baselex = al_at(fr, 8n);
        const vn = xalModBndVarName(al_at(fr, 5n));
        const nextlex = (
          (al_truthy(isstar) && (!(vn === null)))
            ? mapPut(((curlex === null) ? new Map() : curlex), vn, true)
            : curlex
        );
        if ((btodo === null)) {
          const rbnds = reverse(ndone);
          const flex = (
            al_truthy(isstar)
              ? nextlex
              : xalModAddBndsLex(rbnds, ((baselex === null) ? new Map() : baselex))
          );
          return xalModRwExprList(body, flex, env, cons([1n, [hd, rbnds]], rem));
        } else {
          const bn = head(btodo);
          if ((!(pairp(bn) && al_truthy(xalProperListP(bn)) && (xalProperListLen(bn) === 2n)))) {
            return cons(null, "Module error: malformed let/let* binding");
          } else {
            return xalLetOk((lr(xalModRwBndPair(bn, null, env)))(), xalModRwExprEval(head(tail(bn)), nextlex, env, cons([2n, hd, ndone, tail(btodo), body, lr, nextlex, isstar, baselex], rem)));
          }
        }
      }
      case 3n:
      {
        return xalModRwExprList(al_at(fr, 3n), al_at(fr, 4n), env, cons([1n, [al_at(fr, 1n), al_at(fr, 2n), val]], rem));
      }
      case 4n:
      {
        return xalModRwCaseStep(al_at(fr, 2n), null, al_at(fr, 3n), env, cons([1n, [al_at(fr, 1n), val]], rem));
      }
      case 5n:
      {
        return xalModRwCondStep(al_at(fr, 2n), cons(val, al_at(fr, 1n)), al_at(fr, 3n), env, rem);
      }
      case 6n:
      {
        return xalModRwMatchStep(al_at(fr, 2n), null, al_at(fr, 3n), env, cons([1n, [al_at(fr, 1n), val]], rem));
      }
      case 7n:
      {
        const ncl = cons(al_at(fr, 3n), val);
        return xalModRwCaseStep(al_at(fr, 2n), cons(ncl, al_at(fr, 1n)), al_at(fr, 4n), env, rem);
      }
      case 8n:
      {
        const npat = al_at(fr, 3n);
        const hasg = al_at(fr, 4n);
        const gval = al_at(fr, 5n);
        const ncl = (al_truthy(hasg) ? cons(npat, cons(sym(":when"), cons(gval, val))) : cons(npat, val));
        return xalModRwMatchStep(al_at(fr, 2n), cons(ncl, al_at(fr, 1n)), al_at(fr, 6n), env, rem);
      }
      case 9n:
      {
        return xalModRwExprList(al_at(fr, 4n), al_at(fr, 5n), env, cons([8n, al_at(fr, 1n), al_at(fr, 2n), al_at(fr, 3n), true, val, al_at(fr, 6n)], rem));
      }
      default:
      {
        return xalModRwExprCont(cons(true, vec(...val)), lex, env, rem);
      }
    }
  }
}

/** Entry point rewriting all module-qualified and imported references inside a single expression. */
export function xalModRwExpr(expr: unknown, lex: unknown, env: unknown): unknown {
  return xalModRwExprEval(expr, lex, env, null);
}

/** Rewrites a list of top-level or contract expressions sequentially under a lexical environment. */
export function xalModRwExprsLoop(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    return xalLetOk((er(xalModRwExpr(head(xs), lex, env)))(), xalModRwExprsLoop(tail(xs), lex, env, cons(er, acc)));
  }
}

/** Decides whether a 2-element module return spec `(t0 p0)` is a return refinement `(ty pred)` vs a compound type. */
export function xalModRetIsRefinementP(rawret: unknown, env: unknown): unknown {
  const t0 = head(rawret);
  const p0 = head(tail(rawret));
  const tpset = al_at(env, 7n);
  const resIsTp = (al_bool((!(tpset === null))) && al_bool(tpset.has("result")));
  if ((al_eq(p0, sym("result")) &&
    (!al_truthy(resIsTp)) &&
    (!(al_truthy(xalModTypeExprPWith(p0, env, null, true)))))) {
    return true;
  } else if ((!pairp(p0))) {
    return null;
  } else if (symbolp(t0)) {
    const ts = stringDowncase(String(t0));
    const mres = ((!al_truthy(resIsTp)) ? xalRetMentionsResultP(p0) : null);
    if ((al_equal(ts, "values") ||
      al_equal(ts, "fn") ||
      al_equal(ts, "function") ||
      al_equal(ts, "struct"))) {
      return null;
    } else if ((al_equal(ts, "list") ||
      al_equal(ts, "vec") ||
      al_equal(ts, "pvec") ||
      al_equal(ts, "!vec") ||
      al_equal(ts, "map") ||
      al_equal(ts, "!map") ||
      al_equal(ts, "pair"))) {
      return (al_truthy(mres) ? mres : xalRetPredHeadP(p0));
    } else {
      const ar = xalModTypeAritySym(t0, env);
      if (((!(ar === null)) && (ar > 0n))) {
        if (((ar === 1n) && (!al_truthy(mres)) && al_truthy(xalModTypeExprPWith(p0, env, null, true)))) {
          return null;
        } else if (al_truthy(mres)) {
          return true;
        } else {
          return null;
        }
      } else {
        return true;
      }
    }
  } else {
    return true;
  }
}

/** Rewrites a function's return type and optional `(ty pred)` refinement predicate (with `result` in lexical scope). */
export function xalModRwRetSig(rawret: unknown, lex: unknown, env: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xalProperListP(rawret)) &&
    (xalProperListLen(rawret) === 2n) &&
    al_truthy(xalModRetIsRefinementP(rawret, env)))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    return xalLetOk((tr(xalModRwType(t0, null, env)))(), (() => {
      const elex = mapPut(((lex === null) ? new Map() : lex), "result", true);
      return xalLetOk((pr(xalModRwExpr(p0, elex, env)))(), cons(true, [tr, pr]));
    })());
  } else {
    return xalModRwType(rawret, null, env);
  }
}

/** Splits the tail of a `def`/`defun` after parameters into optional `-> ret`, optional `!cap`, and body forms. */
export function xalModSplitDefunSig(rest: unknown): unknown {
  const hasret = (
    pairp(rest)
      ? (al_truthy(xalArrowSymP(head(rest))) ? (pairp(tail(rest)) && pairp(tail(tail(rest)))) : null)
      : null
  );
  const rawret = (al_truthy(hasret) ? head(tail(rest)) : null);
  const afterret = (al_truthy(hasret) ? tail(tail(rest)) : rest);
  const hascap = (pairp(afterret) ? (pairp(tail(afterret)) ? xalCapFormP(head(afterret)) : null) : null);
  const rawcap = (al_truthy(hascap) ? head(afterret) : null);
  const bforms = (al_truthy(hascap) ? tail(afterret) : afterret);
  return [hasret, rawret, hascap, rawcap, bforms];
}

/** Rewrites leading `requires`/`ensures`/`decreases` clauses (adding `result` for `ensures`) followed by body expressions. */
export function xalModRwContractsBody(xs: unknown, lex: unknown, env: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(xs);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "ensures")) {
        const elex = mapPut(((lex === null) ? new Map() : lex), "result", true);
        return xalLetOk((er(xalModRwExprsLoop(tail(f), elex, env, null)))(), xalModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), er), acc)));
      } else if ((al_equal(hn, "requires") || al_equal(hn, "decreases"))) {
        return xalLetOk((er(xalModRwExprsLoop(tail(f), lex, env, null)))(), xalModRwContractsBody(tail(xs), lex, env, cons(cons(head(f), er), acc)));
      } else {
        return xalLetOk((er(xalModRwExprsLoop(xs, lex, env, null)))(), cons(true, xalAppendFast(reverse(acc), er)));
      }
    } else {
      return xalLetOk((er(xalModRwExprsLoop(xs, lex, env, null)))(), cons(true, xalAppendFast(reverse(acc), er)));
    }
  }
}

/** Rewrites field type annotations inside a `struct` or `data` variant definition under its generic type parameters. */
export function xalModRwStructFields(fields: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return cons(true, reverse(acc));
  } else {
    const sp = head(fields);
    if ((pairp(sp) && pairp(tail(sp)))) {
      return xalLetOk((tr(xalModRwType(head(tail(sp)), tpset, env)))(), xalModRwStructFields(tail(fields), tpset, env, cons([head(sp), tr], acc)));
    } else {
      return xalModRwStructFields(tail(fields), tpset, env, cons(sp, acc));
    }
  }
}

/** Qualifies every variant constructor name of a module `data` declaration and rewrites its field types. */
export function xalModRwDataVars(vars: unknown, curmod: unknown, tpset: unknown, env: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return cons(true, reverse(acc));
  } else {
    const v = head(vars);
    if (symbolp(v)) {
      const nv = ((curmod === null) ? v : stringToSymbol((curmod + "/" + stringDowncase(String(v)))));
      return xalModRwDataVars(tail(vars), curmod, tpset, env, cons(nv, acc));
    } else if (pairp(v)) {
      const vn = stringDowncase(String(head(v)));
      const nv = ((curmod === null) ? head(v) : stringToSymbol((curmod + "/" + vn)));
      return xalLetOk((fr(xalModRwStructFields(tail(v), tpset, env, null)))(), xalModRwDataVars(tail(vars), curmod, tpset, env, cons(cons(nv, fr), acc)));
    } else {
      return xalModRwDataVars(tail(vars), curmod, tpset, env, cons(v, acc));
    }
  }
}

/** Qualifies a `struct` or `data` header type name with `curmod/` while preserving generic type parameters. */
export function xalModRwTopHdr(hdr: unknown, curmod: unknown): unknown {
  if ((curmod === null)) {
    return hdr;
  } else if (symbolp(hdr)) {
    return stringToSymbol((curmod + "/" + stringDowncase(String(hdr))));
  } else {
    return cons(stringToSymbol((curmod + "/" + stringDowncase(String(head(hdr))))), tail(hdr));
  }
}

/** Qualifies a module `def`/`defun` name (preserving explicit type parameters) and rewrites its parameters, return signature, contracts, and body. */
export function xalModRwDefForm(f: unknown, env: unknown): unknown {
  if (((!al_truthy(xalProperListP(f))) || (xalProperListLen(f) < 4n))) {
    return cons(true, f);
  } else {
    return xalLetOk(hr(xalParseDefunHeaderChecked(head(tail(f))))(), (() => {
      const curmod = al_at(env, 0n);
      const fnm = head(hr);
      const tparams = tail(hr);
      const nfnm = ((curmod === null) ? fnm : stringToSymbol((curmod + "/" + stringDowncase(String(fnm)))));
      const nhdr = ((tparams === null) ? nfnm : cons(nfnm, tparams));
      const tpset = ((tparams === null) ? null : xalModStrListToMap(tparams, new Map()));
      const env2 = (
        (tpset === null)
          ? env
          : [
            al_at(env, 0n),
            al_at(env, 1n),
            al_at(env, 2n),
            al_at(env, 3n),
            al_at(env, 4n),
            al_at(env, 5n),
            al_at(env, 6n),
            tpset,
            al_at(env, 8n)
          ]
      );
      return xalLetOk((pr(xalModRwParams(nth(2n, f), null, env2)))(), (() => {
        const nparams = head(pr);
        const lex0 = tail(pr);
        const sig = xalModSplitDefunSig(tail(tail(tail(f))));
        const hasret = al_at(sig, 0n);
        return xalLetOk((rr((al_truthy(hasret) ? xalModRwRetSig(al_at(sig, 1n), lex0, env2) : cons(true, null))))(), (() => {
          const hascap = al_at(sig, 2n);
          const rawcap = al_at(sig, 3n);
          return xalLetOk((br(xalModRwContractsBody(al_at(sig, 4n), lex0, env2, null)))(), (() => {
            const withcap = (al_truthy(hascap) ? cons(rawcap, br) : br);
            const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(rr, withcap)) : withcap);
            return cons(true, cons(head(f), cons(nhdr, cons(nparams, nrest))));
          })());
        })());
      })());
    })());
  }
}

/** Qualifies a module `law`/`bidi-law`/`verify-theorem` name and rewrites its LHS/RHS under its quantified vars. */
export function xalModRwLawForm(f: unknown, env: unknown): unknown {
  if ((!al_truthy(xalLawFormValidP(f)))) {
    return xalMalformedLaw(f);
  } else {
    const curmod = al_at(env, 0n);
    const lnm = head(tail(f));
    const nlnm = ((curmod === null) ? lnm : stringToSymbol((curmod + "/" + stringDowncase(String(lnm)))));
    const vars = nth(2n, f);
    const lex = xalModSymListToStrMap(vars, new Map());
    return xalLetOk((lr(xalModRwExpr(nth(3n, f), lex, env)))(rr(xalModRwExpr(nth(4n, f), lex, env))), cons(true, [head(f), nlnm, vars, lr, rr]));
  }
}

/** Flattens `(module ...)` blocks and `(import ...)` forms into qualified top-level forms matching compiler semantics. */
export function xalModRwTopList(forms: unknown, env: unknown, stk: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if ((stk === null)) {
      return cons(true, reverse(acc));
    } else {
      const top = head(stk);
      return xalModRwTopList(tail(top), head(top), tail(stk), acc);
    }
  } else {
    const f = head(forms);
    const curmod = al_at(env, 0n);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "module")) {
        const mname = stringDowncase(String(head(tail(f))));
        const mrec = (al_at(env, 6n)).get(mname);
        const menv = [
          mname,
          al_at(mrec, 1n),
          al_at(mrec, 2n),
          al_at(mrec, 3n),
          new Map(),
          new Map(),
          al_at(env, 6n),
          null,
          al_at(env, 8n)
        ];
        return xalModRwTopList(tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc);
      } else if (al_equal(hn, "import")) {
        return xalLetOk((ir(xalModProcessImport(f, curmod, al_at(env, 1n), al_at(env, 4n), al_at(env, 5n), al_at(env, 6n))))(), (() => {
          const nenv = [
            curmod,
            al_at(env, 1n),
            al_at(env, 2n),
            al_at(env, 3n),
            head(ir),
            tail(ir),
            al_at(env, 6n),
            null,
            al_at(env, 8n)
          ];
          return xalModRwTopList(tail(forms), nenv, stk, acc);
        })());
      } else if (al_equal(hn, "export")) {
        if ((curmod === null)) {
          return xalModRwTopList(tail(forms), env, stk, cons(f, acc));
        } else {
          return xalModRwTopList(tail(forms), env, stk, acc);
        }
      } else if (al_equal(hn, "type")) {
        if ((!(al_truthy(xalProperListP(f)) && (xalProperListLen(f) === 3n)))) {
          return cons(null, "Type error: malformed type alias");
        } else {
          return xalLetOk(hr(xalParseTypeAliasHeaderChecked(head(tail(f))))(), (() => {
            const tpset = xalModStrListToMap(tail(hr), new Map());
            const nhdr = xalModRwTopHdr(head(tail(f)), curmod);
            return xalLetOk((tr(xalModRwType(nth(2n, f), tpset, env)))(), xalModRwTopList(tail(forms), env, stk, cons([sym("type"), nhdr, tr], acc)));
          })());
        }
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        return xalLetOk((dr(xalModRwDefForm(f, env)))(), xalModRwTopList(tail(forms), env, stk, cons(dr, acc)));
      } else if ((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem"))) {
        return xalLetOk((lr(xalModRwLawForm(f, env)))(), xalModRwTopList(tail(forms), env, stk, cons(lr, acc)));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
        if ((hdr === null)) {
          return cons(null, "Module error: invalid struct definition");
        } else {
          const tpset = xalModStrListToMap(tail(hdr), new Map());
          const allTm = xalModAllTypesEnv(env);
          const symTm = xalModToSymTmap(mapKeys(allTm), allTm, new Map());
          const fields = xalDefstructRawFieldsWith(tail(tail(f)), symTm, tail(hdr));
          const nhdr = xalModRwTopHdr(head(tail(f)), curmod);
          return xalLetOk((fr(xalModRwStructFields(fields, tpset, env, null)))(), xalModRwTopList(tail(forms), env, stk, cons(cons(head(f), cons(nhdr, fr)), acc)));
        }
      } else if (al_equal(hn, "data")) {
        const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
        if ((hdr === null)) {
          return cons(null, "Module error: invalid data definition");
        } else {
          const tpset = xalModStrListToMap(tail(hdr), new Map());
          const nhdr = xalModRwTopHdr(head(tail(f)), curmod);
          return xalLetOk((vr(xalModRwDataVars(tail(tail(f)), curmod, tpset, env, null)))(), xalModRwTopList(tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, vr)), acc)));
        }
      } else if (al_equal(hn, "defvar")) {
        if ((!(xalProperListLen(f) === 3n))) {
          return xalModRwTopList(tail(forms), env, stk, cons(f, acc));
        } else {
          const nv = (
            (curmod === null)
              ? head(tail(f))
              : stringToSymbol((curmod + "/" + stringDowncase(String(head(tail(f))))))
          );
          return xalLetOk((rr(xalModRwExpr(nth(2n, f), null, env)))(), xalModRwTopList(tail(forms), env, stk, cons([head(f), nv, rr], acc)));
        }
      } else {
        return xalLetOk((er(xalModRwExpr(f, null, env)))(), xalModRwTopList(tail(forms), env, stk, cons(er, acc)));
      }
    } else {
      return xalLetOk((er(xalModRwExpr(f, null, env)))(), xalModRwTopList(tail(forms), env, stk, cons(er, acc)));
    }
  }
}

/** Top-level module flattener: collects modules, checks import cycles, validates exports, and rewrites all forms. */
export function xalExpandModules(forms: unknown): unknown {
  if ((!al_truthy(xalModHasFormsP(forms)))) {
    return cons(true, forms);
  } else {
    const topSymTmap = xalModCollectBodyTnames(forms, new Map());
    return xalLetOk((col(xalModCollectLoop(forms, topSymTmap, new Map(), null, new Map(), new Map(), new Map())))(_cyc(xalModCheckCycles(al_at(col, 1n), al_at(col, 0n)))), (() => {
      const env0 = [
        null,
        al_at(col, 2n),
        al_at(col, 3n),
        al_at(col, 4n),
        new Map(),
        new Map(),
        al_at(col, 0n),
        null,
        al_at(col, 3n)
      ];
      return xalModRwTopList(forms, env0, null, null);
    })());
  }
}

/** Rejects special forms and declarations from being used as thread-last (`->>`) pipeline steps. */
export function xalThreadBadHeadP(hn: unknown): unknown {
  return (
    al_equal(hn, "quote") ||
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
                                                                    (
                                                                      al_equal(hn, "future") ||
                                                                      (
                                                                        al_equal(hn, "map") ||
                                                                        (
                                                                          al_equal(hn, "->>") ||
                                                                          (
                                                                            al_equal(hn, "quasiquote") ||
                                                                            (
                                                                              al_equal(hn, "unquote") ||
                                                                              (
                                                                                al_equal(hn, "unquote-splicing") ||
                                                                                (al_equal(hn, "defmacro") || (al_equal(hn, "nil") || al_equal(hn, "t")))
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Fast scan checking whether any form in the program mentions the `->>` threading macro. */
export function xalHasThreadLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (al_eq(e, sym("->>"))) {
      return true;
    } else if (pairp(e)) {
      return xalHasThreadLoop(cons(head(e), cons(tail(e), rem)));
    } else {
      return xalHasThreadLoop(rem);
    }
  }
}

/** Collects every symbol appearing in the program so fresh `->>` temp bindings (`__th_N`) cannot capture user vars. */
export function xalThreadUsedLoop(stk: unknown, used: unknown): unknown {
  if ((stk === null)) {
    return used;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xalThreadUsedLoop(rem, mapPut(used, stringDowncase(String(e)), true));
    } else if (pairp(e)) {
      return xalThreadUsedLoop(cons(head(e), cons(tail(e), rem)), used);
    } else {
      return xalThreadUsedLoop(rem, used);
    }
  }
}

/** Allocates the next hygienic `__th_N` temporary symbol not present in the program's used-symbol set. */
export function xalThreadFresh(n: unknown, used: unknown): unknown {
  const nm = ("__th_" + String(n));
  if (used.has(nm)) {
    return xalThreadFresh(al_wrap((n + 1n)), used);
  } else {
    return [stringToSymbol(nm), al_wrap((n + 1n)), mapPut(used, nm, true)];
  }
}

/** Appends the threaded temporary symbol as the last argument of one `->>` step (bare fn or call list). */
export function xalThreadApplyStep(st: unknown, tsym: unknown): unknown {
  if (symbolp(st)) {
    if (((st === null) || al_eq(st, true) || al_truthy(xalThreadBadHeadP(stringDowncase(String(st)))))) {
      return cons(null, ("Invalid ->> step: " + formatSexp(st)));
    } else {
      return cons(true, [st, tsym]);
    }
  } else if ((pairp(st) && al_truthy(xalProperListP(st)))) {
    const shd = head(st);
    if ((pairp(shd) ||
      (symbolp(shd) &&
        (!(shd === null)) &&
        (!(al_eq(shd, true))) &&
        (!al_truthy(xalThreadBadHeadP(stringDowncase(String(shd)))))))) {
      return cons(true, append(st, [tsym]));
    } else {
      return cons(null, ("Invalid ->> step: " + formatSexp(st)));
    }
  } else {
    return cons(null, ("Invalid ->> step: " + formatSexp(st)));
  }
}

/** Lowers a multi-step `->>` pipeline into a hygienic `let*` chain matching the compiler's `->>` expansion. */
export function xalThreadBuildLetstar(steps: unknown, prevSym: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  const ar = xalThreadApplyStep(head(steps), prevSym);
  if ((head(ar) === null)) {
    return [null, tail(ar), n, used];
  } else if ((tail(steps) === null)) {
    return [true, [sym("let*"), reverse(acc), tail(ar)], n, used];
  } else {
    const [nsym, n1, u1] = xalThreadFresh(n, used);
    return xalThreadBuildLetstar(tail(steps), nsym, n1, u1, cons([nsym, tail(ar)], acc));
  }
}

/** Expands `->>` forms across a list of argument or body expressions while threading the hygiene counter. */
export function xalThreadExpandList(xs: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const [ok, v, n1, u1] = xalThreadExpandExpr(head(xs), n, used);
    if ((ok === null)) {
      return [null, v, n1, u1];
    } else {
      return xalThreadExpandList(tail(xs), n1, u1, cons(v, acc));
    }
  }
}

/** Expands `->>` forms inside `let`/`let*`/`par-let` initializer expressions. */
export function xalThreadExpandBnds(bnds: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const b = head(bnds);
    if ((pairp(b) && al_truthy(xalProperListP(b)) && (xalProperListLen(b) === 2n))) {
      const [ok, rv, n1, u1] = xalThreadExpandExpr(head(tail(b)), n, used);
      if ((ok === null)) {
        return [null, rv, n1, u1];
      } else {
        return xalThreadExpandBnds(tail(bnds), n1, u1, cons([head(b), rv], acc));
      }
    } else {
      return xalThreadExpandBnds(tail(bnds), n, used, cons(b, acc));
    }
  }
}

/** Expands `->>` forms across all test and body expressions of `cond` clauses. */
export function xalThreadExpandCond(cls: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)))) {
      const [ok, cl2, n1, u1] = xalThreadExpandList(cl, n, used, null);
      if ((ok === null)) {
        return [null, cl2, n1, u1];
      } else {
        return xalThreadExpandCond(tail(cls), n1, u1, cons(cl2, acc));
      }
    } else {
      return xalThreadExpandCond(tail(cls), n, used, cons(cl, acc));
    }
  }
}

/** Expands `->>` forms inside `case` clause bodies without altering datum key lists. */
export function xalThreadExpandCase(cls: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)))) {
      const [ok, b2, n1, u1] = xalThreadExpandList(tail(cl), n, used, null);
      if ((ok === null)) {
        return [null, b2, n1, u1];
      } else {
        return xalThreadExpandCase(tail(cls), n1, u1, cons(cons(head(cl), b2), acc));
      }
    } else {
      return xalThreadExpandCase(tail(cls), n, used, cons(cl, acc));
    }
  }
}

/** Expands `->>` forms inside `match` `:when` guards and arm bodies while leaving patterns intact. */
export function xalThreadExpandMatch(cls: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xalProperListP(cl)) && pairp(tail(cl)))) {
      const pat = head(cl);
      const rest = tail(cl);
      if ((symbolp(head(rest)) &&
        al_equal(stringDowncase(String(head(rest))), ":when") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest))))) {
        const [ok, g2, n1, u1] = xalThreadExpandExpr(head(tail(rest)), n, used);
        if ((ok === null)) {
          return [null, g2, n1, u1];
        } else {
          const [ok2, b2, n2, u2] = xalThreadExpandList(tail(tail(rest)), n1, u1, null);
          if ((ok2 === null)) {
            return [null, b2, n2, u2];
          } else {
            return xalThreadExpandMatch(tail(cls), n2, u2, cons(cons(pat, cons(head(rest), cons(g2, b2))), acc));
          }
        }
      } else {
        const [ok, b2, n1, u1] = xalThreadExpandList(rest, n, used, null);
        if ((ok === null)) {
          return [null, b2, n1, u1];
        } else {
          return xalThreadExpandMatch(tail(cls), n1, u1, cons(cons(pat, b2), acc));
        }
      }
    } else {
      return xalThreadExpandMatch(tail(cls), n, used, cons(cl, acc));
    }
  }
}

/** Recursively expands every `->>` expression into hygienic `let*` chains while skipping quoted datums. */
export function xalThreadExpandExpr(expr: unknown, n: unknown, used: unknown): unknown {
  if ((!pairp(expr))) {
    return [true, expr, n, used];
  } else if ((!al_truthy(xalProperListP(expr)))) {
    if ((symbolp(head(expr)) && al_equal(stringDowncase(String(head(expr))), "->>"))) {
      return [null, "Malformed ->>: improper argument list", n, used];
    } else {
      return [true, expr, n, used];
    }
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xalThreadExpandList(expr, n, used, null);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return [true, expr, n, used];
      } else if (al_equal(hn, "->>")) {
        if ((args === null)) {
          return [null, "Syntax error: ->> requires at least 1 argument", n, used];
        } else if ((tail(args) === null)) {
          return xalThreadExpandExpr(head(args), n, used);
        } else {
          const [tsym, n1, u1] = xalThreadFresh(n, used);
          const [ok, built, n2, u2] = xalThreadBuildLetstar(tail(args), tsym, n1, u1, [[tsym, head(args)]]);
          if ((ok === null)) {
            return [null, built, n2, u2];
          } else {
            return xalThreadExpandExpr(built, n2, u2);
          }
        }
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        pairp(args) &&
        al_truthy(xalProperListP(head(args))))) {
        const [ok, b2, n1, u1] = xalThreadExpandBnds(head(args), n, used, null);
        if ((ok === null)) {
          return [null, b2, n1, u1];
        } else {
          const [ok2, bd2, n2, u2] = xalThreadExpandList(tail(args), n1, u1, null);
          if ((ok2 === null)) {
            return [null, bd2, n2, u2];
          } else {
            return [true, cons(hd, cons(b2, bd2)), n2, u2];
          }
        }
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(args) && pairp(tail(args)))) {
        const [ok, p2, n1, u1] = xalThreadExpandExpr(head(tail(args)), n, used);
        if ((ok === null)) {
          return [null, p2, n1, u1];
        } else {
          const [ok2, bd2, n2, u2] = xalThreadExpandList(tail(tail(args)), n1, u1, null);
          if ((ok2 === null)) {
            return [null, bd2, n2, u2];
          } else {
            return [true, cons(hd, cons(head(args), cons(p2, bd2))), n2, u2];
          }
        }
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const [ok, bd2, n1, u1] = xalThreadExpandList(tail(args), n, used, null);
        if ((ok === null)) {
          return [null, bd2, n1, u1];
        } else {
          return [true, cons(hd, cons(head(args), bd2)), n1, u1];
        }
      } else if (al_equal(hn, "cond")) {
        const [ok, c2, n1, u1] = xalThreadExpandCond(args, n, used, null);
        if ((ok === null)) {
          return [null, c2, n1, u1];
        } else {
          return [true, cons(hd, c2), n1, u1];
        }
      } else if ((al_equal(hn, "case") && pairp(args))) {
        const [ok, k2, n1, u1] = xalThreadExpandExpr(head(args), n, used);
        if ((ok === null)) {
          return [null, k2, n1, u1];
        } else {
          const [ok2, c2, n2, u2] = xalThreadExpandCase(tail(args), n1, u1, null);
          if ((ok2 === null)) {
            return [null, c2, n2, u2];
          } else {
            return [true, cons(hd, cons(k2, c2)), n2, u2];
          }
        }
      } else if ((al_equal(hn, "match") && pairp(args))) {
        const [ok, s2, n1, u1] = xalThreadExpandExpr(head(args), n, used);
        if ((ok === null)) {
          return [null, s2, n1, u1];
        } else {
          const [ok2, c2, n2, u2] = xalThreadExpandMatch(tail(args), n1, u1, null);
          if ((ok2 === null)) {
            return [null, c2, n2, u2];
          } else {
            return [true, cons(hd, cons(s2, c2)), n2, u2];
          }
        }
      } else {
        const [ok, a2, n1, u1] = xalThreadExpandList(args, n, used, null);
        if ((ok === null)) {
          return [null, a2, n1, u1];
        } else {
          return [true, cons(hd, a2), n1, u1];
        }
      }
    }
  }
}

/** Expands `->>` forms appearing inside parameter refinement predicates `(x ty pred)`. */
export function xalThreadExpandParams(ps: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return [true, reverse(acc), n, used];
  } else {
    const p = head(ps);
    if ((pairp(p) && al_truthy(xalProperListP(p)) && (xalProperListLen(p) === 3n))) {
      const [ok, pr2, n1, u1] = xalThreadExpandExpr(nth(2n, p), n, used);
      if ((ok === null)) {
        return [null, pr2, n1, u1];
      } else {
        return xalThreadExpandParams(tail(ps), n1, u1, cons([head(p), head(tail(p)), pr2], acc));
      }
    } else {
      return xalThreadExpandParams(tail(ps), n, used, cons(p, acc));
    }
  }
}

/** Expands `->>` forms across a function's return refinement, contracts, and body after its parameter list. */
export function xalThreadExpandRest(rest: unknown, n: unknown, used: unknown): unknown {
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    al_equal(stringDowncase(String(head(rest))), "->") &&
    pairp(tail(rest)) &&
    pairp(tail(tail(rest))))) {
    const rt = head(tail(rest));
    const after = tail(tail(rest));
    const [ok, rt2, n1, u1] = (
  (pairp(rt) &&
    al_truthy(xalProperListP(rt)) &&
    (xalProperListLen(rt) === 2n) &&
    pairp(head(tail(rt))))
    ? (() => {
      const [okp, pr2, np, up] = xalThreadExpandExpr(head(tail(rt)), n, used);
      if ((okp === null)) {
        return [null, pr2, np, up];
      } else {
        return [true, [head(rt), pr2], np, up];
      }
    })()
    : [true, rt, n, used]
);
    if ((ok === null)) {
      return [null, rt2, n1, u1];
    } else if ((pairp(after) && al_truthy(xalCapFormP(head(after))) && pairp(tail(after)))) {
      const [ok2, b2, n2, u2] = xalThreadExpandList(tail(after), n1, u1, null);
      if ((ok2 === null)) {
        return [null, b2, n2, u2];
      } else {
        return [true, cons(head(rest), cons(rt2, cons(head(after), b2))), n2, u2];
      }
    } else {
      const [ok2, b2, n2, u2] = xalThreadExpandList(after, n1, u1, null);
      if ((ok2 === null)) {
        return [null, b2, n2, u2];
      } else {
        return [true, cons(head(rest), cons(rt2, b2)), n2, u2];
      }
    }
  } else if ((pairp(rest) && al_truthy(xalCapFormP(head(rest))) && pairp(tail(rest)))) {
    const [ok, b2, n1, u1] = xalThreadExpandList(tail(rest), n, used, null);
    if ((ok === null)) {
      return [null, b2, n1, u1];
    } else {
      return [true, cons(head(rest), b2), n1, u1];
    }
  } else {
    return xalThreadExpandList(rest, n, used, null);
  }
}

/** Expands `->>` across all top-level functions, laws, and expressions while leaving type declarations untouched. */
export function xalThreadExpandTopLoop(forms: unknown, n: unknown, used: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(true, reverse(acc));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_truthy(xalProperListP(f)) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type") ||
        al_equal(hn, "export"))) {
        return xalThreadExpandTopLoop(tail(forms), n, used, cons(f, acc));
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        al_truthy(xalProperListP(nth(2n, f))))) {
        const [ok, ps2, n1, u1] = xalThreadExpandParams(nth(2n, f), n, used, null);
        if ((ok === null)) {
          return cons(null, ps2);
        } else {
          const [ok2, r2, n2, u2] = xalThreadExpandRest(tail(tail(tail(f))), n1, u1);
          if ((ok2 === null)) {
            return cons(null, r2);
          } else {
            return xalThreadExpandTopLoop(tail(forms), n2, u2, cons(cons(head(f), cons(head(tail(f)), cons(ps2, r2))), acc));
          }
        }
      } else if (((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem")) &&
        (xalProperListLen(f) >= 5n) &&
        symbolp(head(tail(f))) &&
        al_truthy(xalProperListP(nth(2n, f))))) {
        const [ok1, l2, n1, u1] = xalThreadExpandExpr(nth(3n, f), n, used);
        if ((ok1 === null)) {
          return cons(null, l2);
        } else {
          const [ok2, r2, n2, u2] = xalThreadExpandExpr(nth(4n, f), n1, u1);
          if ((ok2 === null)) {
            return cons(null, r2);
          } else {
            return xalThreadExpandTopLoop(tail(forms), n2, u2, cons(
              cons(
                head(f),
                cons(head(tail(f)), cons(nth(2n, f), cons(l2, cons(r2, tail(tail(tail(tail(tail(f)))))))))
              ),
              acc
            ));
          }
        }
      } else {
        const [ok, f2, n1, u1] = xalThreadExpandExpr(f, n, used);
        if ((ok === null)) {
          return cons(null, f2);
        } else {
          return xalThreadExpandTopLoop(tail(forms), n1, u1, cons(f2, acc));
        }
      }
    } else if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(String(head(f))), "->>"))) {
      return cons(null, "Malformed ->>: improper argument list");
    } else {
      return xalThreadExpandTopLoop(tail(forms), n, used, cons(f, acc));
    }
  }
}

/** Top-level `->>` expansion pass running after module flattening so extractor and compiler desugar identically. */
export function xalExpandThreadForms(forms: unknown): unknown {
  if ((!al_truthy(xalHasThreadLoop([forms])))) {
    return cons(true, forms);
  } else {
    const used = xalThreadUsedLoop([forms], new Map());
    return xalThreadExpandTopLoop(forms, 1n, used, null);
  }
}

/** Returns a 4-value failure tuple `(nil msg 0 0)` for `xal-translate-program`. */
export function xalFailMv4(msg: unknown): unknown {
  return [null, msg, 0n, 0n];
}

/** Tests whether a pattern contains an `or` sub-pattern outside quoted data. */
export function xalPatHasOrP(pat: unknown): unknown {
  if ((!pairp(pat))) {
    return null;
  } else if ((!al_truthy(xalProperListP(pat)))) {
    return null;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return null;
  } else if (al_eq(head(pat), sym("or"))) {
    return true;
  } else {
    return xalPatsHaveOrP(tail(pat));
  }
}

/** Tests whether any pattern in a list contains an `or` sub-pattern. */
export function xalPatsHaveOrP(pats: unknown): unknown {
  if ((!pairp(pats))) {
    return null;
  } else if (al_truthy(xalPatHasOrP(head(pats)))) {
    return true;
  } else {
    return xalPatsHaveOrP(tail(pats));
  }
}

/** Counts the or-free disjuncts of a pattern, saturating at 129 so huge products are never built. */
export function xalPatDisjCount(pat: unknown): unknown {
  if (((!pairp(pat)) ||
    (!al_truthy(xalProperListP(pat))) ||
    al_eq(head(pat), sym("quote")) ||
    al_eq(head(pat), sym("__xa_vec_lit")))) {
    return 1n;
  } else if (al_eq(head(pat), sym("or"))) {
    return xalPatDisjCountSum(tail(pat), 0n);
  } else {
    return xalPatDisjCountProd(tail(pat), 1n);
  }
}

/** Saturating sum of the disjunct counts of `or` alternatives. */
export function xalPatDisjCountSum(alts: unknown, acc: unknown): unknown {
  if ((acc > 128n)) {
    return 129n;
  } else if ((alts === null)) {
    return acc;
  } else {
    return xalPatDisjCountSum(tail(alts), al_wrap((acc + xalPatDisjCount(head(alts)))));
  }
}

/** Saturating product of the disjunct counts of compound-pattern arguments (0 when an argument is an empty `or`). */
export function xalPatDisjCountProd(args: unknown, acc: unknown): unknown {
  if ((acc === 0n)) {
    return 0n;
  } else if ((acc > 128n)) {
    return 129n;
  } else if ((args === null)) {
    return acc;
  } else {
    return xalPatDisjCountProd(tail(args), al_wrap((acc * xalPatDisjCount(head(args)))));
  }
}

/** Lists a pattern's or-free disjuncts, leftmost `or` varying slowest (the compiler's distribution order). */
export function xalPatDisjuncts(pat: unknown): unknown {
  if (((!pairp(pat)) ||
    (!al_truthy(xalProperListP(pat))) ||
    al_eq(head(pat), sym("quote")) ||
    al_eq(head(pat), sym("__xa_vec_lit")))) {
    return [pat];
  } else if (al_eq(head(pat), sym("or"))) {
    return xalPatDisjunctsAlts(tail(pat), null);
  } else {
    return xalConsEach(head(pat), xalPatCombos(tail(pat)));
  }
}

/** Concatenates the disjuncts of each `or` alternative in order. */
export function xalPatDisjunctsAlts(alts: unknown, racc: unknown): unknown {
  if ((alts === null)) {
    return reverse(racc);
  } else {
    return xalPatDisjunctsAlts(tail(alts), xalRevAppend(xalPatDisjuncts(head(alts)), racc));
  }
}

/** Cartesian product of the arguments' disjunct lists, leftmost argument varying slowest. */
export function xalPatCombos(args: unknown): unknown {
  if ((args === null)) {
    return [null];
  } else {
    const rest = xalPatCombos(tail(args));
    return xalPatCombosEach(xalPatDisjuncts(head(args)), rest, null);
  }
}

/** Prefixes every combination in `rest` with each disjunct of the current argument, in order. */
export function xalPatCombosEach(ds: unknown, rest: unknown, racc: unknown): unknown {
  if ((ds === null)) {
    return reverse(racc);
  } else {
    return xalPatCombosEach(tail(ds), rest, xalRevAppend(xalConsEach(head(ds), rest), racc));
  }
}

/** Conses `x` onto every list in `xss`. */
export function xalConsEach(x: unknown, xss: unknown): unknown {
  if ((xss === null)) {
    return null;
  } else {
    return cons(cons(x, head(xss)), xalConsEach(x, tail(xss)));
  }
}

/**
 * Normalizes one match clause pattern: bare `else` -> `_`; nested `or`s distributed (empty `or`s are left for the
 * validator to reject; more than 128 disjuncts fails closed like the compiler).
 */
export function xalMnormPat(pat: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
    return cons(true, sym("_"));
  } else if ((!al_truthy(xalPatHasOrP(pat)))) {
    return cons(true, pat);
  } else {
    const n = xalPatDisjCount(pat);
    if ((n === 0n)) {
      return cons(true, pat);
    } else if ((n > 128n)) {
      return cons(null, "Match error: or-pattern expansion exceeds 128 branches");
    } else {
      const ds = xalPatDisjuncts(pat);
      return cons(true, ((tail(ds) === null) ? head(ds) : cons(sym("or"), ds)));
    }
  }
}

/** Normalizes the pattern of every clause in a `match`/`recv-match` clause list (non-pattern entries kept). */
export function xalMnormClauses(cls: unknown, racc: unknown): unknown {
  if ((cls === null)) {
    return cons(true, reverse(racc));
  } else if ((!pairp(cls))) {
    return cons(true, xalRevAppend(racc, cls));
  } else if ((!pairp(head(cls)))) {
    return xalMnormClauses(tail(cls), cons(head(cls), racc));
  } else if ((pairp(head(head(cls))) &&
    symbolp(head(head(head(cls)))) &&
    al_equal(stringDowncase(String(head(head(head(cls))))), ":after"))) {
    return xalMnormClauses(tail(cls), cons(head(cls), racc));
  } else {
    return xalLetOk(np(xalMnormPat(head(head(cls))))(), xalMnormClauses(tail(cls), cons(cons(np, tail(head(cls))), racc)));
  }
}

/** Normalizes the clause patterns of one `match`/`recv-match` form. */
export function xalMnormMatchForm(e: unknown): unknown {
  if (al_eq(head(e), sym("recv-match"))) {
    return xalLetOk((ncls(xalMnormClauses(tail(e), null)))(), cons(true, cons(head(e), ncls)));
  } else if (pairp(tail(e))) {
    return xalLetOk((ncls(xalMnormClauses(tail(tail(e)), null)))(), cons(true, cons(head(e), cons(head(tail(e)), ncls))));
  } else {
    return cons(true, e);
  }
}

/**
 * Explicit-stack rewriter applying `xal-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
 * quoted data is left untouched. Returns `(t . expr)` or `(nil . err)`.
 */
export function xalMnormEval(e: unknown, kstk: unknown): unknown {
  if (((!pairp(e)) ||
    (!al_truthy(xalProperListP(e))) ||
    al_eq(head(e), sym("quote")) ||
    al_eq(head(e), sym("__xa_vec_lit")) ||
    al_eq(head(e), sym("quasiquote")))) {
    return xalMnormCont(cons(true, e), kstk);
  } else {
    const r = (
      (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match")))
        ? xalMnormMatchForm(e)
        : cons(true, e)
    );
    if ((head(r) === null)) {
      return r;
    } else {
      return xalMnormEval(head(tail(r)), cons([null, tail(tail(r))], kstk));
    }
  }
}

/** Continuation step of `xal-mnorm-eval` rebuilding normalized lists bottom-up. */
export function xalMnormCont(res: unknown, kstk: unknown): unknown {
  if ((head(res) === null)) {
    return res;
  } else if ((kstk === null)) {
    return res;
  } else {
    const fr = head(kstk);
    const done = cons(tail(res), al_at(fr, 0n));
    const todo = al_at(fr, 1n);
    if ((todo === null)) {
      return xalMnormCont(cons(true, reverse(done)), tail(kstk));
    } else {
      return xalMnormEval(head(todo), cons([done, tail(todo)], tail(kstk)));
    }
  }
}

/** Packs a 4-slot failure vector `(vec nil msg 0 0)` for arena-wrapped translation steps. */
export function xalFailVec4(msg: unknown): unknown {
  return [null, msg, 0n, 0n];
}

/** Push all defun bodies and `requires`/`ensures`/`decreases` clauses onto one flat worklist for shared static soundness gates. */
export function xalCollectStkFromDefuns(defuns: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return acc;
  } else {
    const drec = head(defuns);
    return xalCollectStkFromDefuns(tail(defuns), xalRevAppend(al_at(drec, 6n), xalRevAppend(al_at(drec, 7n), xalRevAppend(al_at(drec, 8n), xalRevAppend(al_at(drec, 2n), acc)))));
  }
}

/** Push both sides of every parsed law onto the shared static-validation expression worklist. */
export function xalCollectStkFromLaws(laws: unknown, acc: unknown): unknown {
  if ((laws === null)) {
    return acc;
  } else {
    const f = head(laws);
    return xalCollectStkFromLaws(tail(laws), cons(nth(3n, f), cons(nth(4n, f), acc)));
  }
}

/** Runs all static soundness and hygiene gates (duplicates, collisions, matches, div0, typed-vecs, type topo-sort). */
export function xalTranslateValidate(tdecls: unknown, defuns: unknown, laws: unknown, topOther: unknown, tenv: unknown): unknown {
  const stk0 = xalRevAppend(topOther, null);
  const stk1 = xalCollectStkFromLaws(laws, stk0);
  const stk2 = xalCollectStkFromDefuns(defuns, stk1);
  return xalLetOk((_dup(xalCheckDupTdeclsLoop(tdecls, new Map(), new Map())))(
    _col(xalCheckLeanCollisions(tdecls, defuns, laws, tenv)),
    _mat(xalCheckMatchDupsLoop(stk2, tenv)),
    _dz(xalCheckDiv0Loop(stk2)),
    _iv(xalCheckI64vecParsed(defuns, laws, topOther, tenv))
  ), xalTopoSortTdecls(tdecls));
}

/**
 * PROOF-2: a function with `requires` carries a proof obligation at every call site, which only the
 * typed extraction generates (_h_req).  An untyped function (extracted to the AVal model) that calls
 * or references such a function would silently skip the obligation, so fail closed (same rule as
 * alien-verify: "cannot call typed/contracted function ... from untyped function").
 * Collects the map of all functions carrying `requires` preconditions whose call sites must be statically checked.
 */
export function xalCollectReqNames(defuns: unknown, acc: unknown): unknown {
  if ((defuns === null)) {
    return acc;
  } else if ((!(al_at(head(defuns), 6n) === null))) {
    return xalCollectReqNames(tail(defuns), mapPut(acc, al_at(head(defuns), 0n), true));
  } else {
    return xalCollectReqNames(tail(defuns), acc);
  }
}

/** Scans an untyped function body for any call or reference to a precondition-bearing function. */
export function xalFindReqMention(stk: unknown, reqs: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if ((e === null)) {
      return xalFindReqMention(tail(stk), reqs);
    } else if (symbolp(e)) {
      if (reqs.has(e)) {
        return e;
      } else {
        return xalFindReqMention(tail(stk), reqs);
      }
    } else if (pairp(e)) {
      return xalFindReqMention(cons(head(e), cons(tail(e), tail(stk))), reqs);
    } else if (vecp(e)) {
      return xalFindReqMention(tail(stk), reqs);
    } else {
      return xalFindReqMention(tail(stk), reqs);
    }
  }
}

/** Enforces PROOF-2 by rejecting untyped functions that call or mention functions with unchecked `requires` contracts. */
export function xalCheckUntypedReqCalls(defuns: unknown, tsigs: unknown, reqs: unknown): unknown {
  if ((defuns === null)) {
    return cons(true, null);
  } else if (tsigs.has(al_at(head(defuns), 0n))) {
    return xalCheckUntypedReqCalls(tail(defuns), tsigs, reqs);
  } else {
    const hit = xalFindReqMention(al_at(head(defuns), 2n), reqs);
    if ((hit === null)) {
      return xalCheckUntypedReqCalls(tail(defuns), tsigs, reqs);
    } else {
      return cons(
        null,
        ("Lean verify error: untyped function '" + String(al_at(head(defuns), 0n)) + "' calls or references '" + String(hit) + "' which has requires; add type annotations to the caller so the precondition is checked")
      );
    }
  }
}

/** Runs call-graph/SCC/fuel analysis and emits the Lean 4 namespace with either inline prelude or AlienPrelude .olean import. */
export function xalTranslateEmitOpts(modName: unknown, defuns: unknown, tdeclsOrd: unknown, laws: unknown, defMap: unknown, tenv: unknown, usePre: unknown): unknown {
  const cg = xalBuildCallgraphLoop(defuns, defMap, new Map());
  const cyc = xalFindCycles(defuns, cg);
  const dcnt0 = xalProperListLen(defuns);
  const fpLim = ((dcnt0 > 256n) ? dcnt0 : 256n);
  const nf = ((al_len(cyc) === 0n) ? cyc : xalPropFuelLoop(defuns, cg, cyc, fpLim));
  const mut = ((al_len(cyc) === 0n) ? cyc : xalMarkMutualLoop(defuns, cg, cyc, nf, fpLim));
  const [nonf, mutf, wrapf] = xalSplitDefunsLoop(defuns, nf, mut, null, null, null);
  const nonfOrd = xalTopoSort(nonf, cg);
  const wrapfOrd = xalTopoSort(wrapf, cg);
  const cgNoself = xalBuildNoselfCgLoop(mutf, cg, new Map());
  const mutfOrd = xalTopoSort(mutf, cgNoself);
  const sPre = (al_truthy(usePre) ? xalEmitPreludeImport(modName) : xalEmitPrelude(modName));
  const sTypes = xalEmitTypeDeclsLoop(tdeclsOrd, xalTenvSmap(tenv), xalTenvDmap(tenv), null);
  const nonfRes = xalEmitNonfuelDefunsLoop(nonfOrd, nf, new Map(), tenv, cg, null);
  if ((al_at(nonfRes, 0n) === null)) {
    return [null, al_at(nonfRes, 1n), 0n, 0n];
  } else {
    const sNonf = al_at(nonfRes, 1n);
    const tsigs1 = al_at(nonfRes, 2n);
    const sMut = ((mutf === null) ? "" : ((tail(mutf) === null) ? xalEmitMutualDefun(head(mutf), nf, tenv) : ("mutual\n" + xalEmitDefunsLoop(mutf, 2n, nf, tenv, null) + "end\n\n")));
    const sWrap = xalEmitDefunsLoop(wrapfOrd, 3n, nf, tenv, null);
    const mutTRes = xalEmitRecTypedLoop(mutfOrd, cyc, cg, nf, tsigs1, tenv, null);
    if ((al_at(mutTRes, 0n) === null)) {
      return [null, al_at(mutTRes, 1n), 0n, 0n];
    } else {
      const wrapTRes = xalEmitRecTypedLoop(wrapfOrd, cyc, cg, nf, al_at(mutTRes, 2n), tenv, null);
      if ((al_at(wrapTRes, 0n) === null)) {
        return [null, al_at(wrapTRes, 1n), 0n, 0n];
      } else {
        const rq = xalCheckUntypedReqCalls(defuns, al_at(wrapTRes, 2n), xalCollectReqNames(defuns, new Map()));
        if ((head(rq) === null)) {
          return [null, tail(rq), 0n, 0n];
        } else {
          const sRecT = (al_at(mutTRes, 1n) + al_at(wrapTRes, 1n));
          const sLaws = xalEmitLawsLoop(laws, nf, defMap, cg, tenv, null);
          const out = bytesConcat([sPre, sTypes, sNonf, sMut, sWrap, sRecT, sLaws, "end ", modName, "\n"]);
          const dcnt = xalProperListLen(defuns);
          const lcnt = xalCountLines(out);
          return [true, out, dcnt, lcnt];
        }
      }
    }
  }
}

/** Runs call-graph/SCC/fuel analysis and emits the standalone Lean 4 namespace with inline prelude. */
export function xalTranslateEmit(modName: unknown, defuns: unknown, tdeclsOrd: unknown, laws: unknown, defMap: unknown, tenv: unknown): unknown {
  return xalTranslateEmitOpts(modName, defuns, tdeclsOrd, laws, defMap, tenv, null);
}

/** End-to-end AST-to-Lean 4 pipeline with optional precompiled AlienPrelude import (for --self-test). */
export function xalTranslateProgramOpts(forms0: unknown, modName: unknown, usePre: unknown): unknown {
  return xalLetOkOr(xalFailMv4, (nforms(xalMnormEval(forms0, null)))(
    mforms(xalExpandModules(nforms)),
    forms(xalExpandThreadForms(mforms)),
    pinfo(xalVerifyPurityAndParse(forms))
  ), (() => {
    const parsed = tail(pinfo);
    const [defuns, tdecls, laws, defMap, tenv, topOther] = xalCollectParsedLoop(parsed, null, null, null, null, new Map(), new Map(), new Map(), new Map(), new Map());
    const vres = xalTranslateValidate(tdecls, defuns, laws, topOther, tenv);
    if ((head(vres) === null)) {
      return [null, tail(vres), 0n, 0n];
    } else {
      const r = xalTranslateEmitOpts(modName, defuns, tail(vres), laws, defMap, tenv, usePre);
      return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
    }
  })());
}

/** End-to-end AST-to-Lean 4 pipeline: module expansion, `->>` desugaring, purity/soundness audits, and standalone emission. */
export function xalTranslateProgram(forms0: unknown, modName: unknown): unknown {
  return xalTranslateProgramOpts(forms0, modName, null);
}

/** Locates a trusted Lean 4 binary (explicit path, user-owned ~/.local|~/.elan dirs, PATH, or system bin). */
/** @caps (!fs-ro !exec) */
export function xalResolveLean(explicit: unknown): unknown {
  if (((!(explicit === null)) && al_truthy(xalExecutableP(explicit)))) {
    return explicit;
  } else {
    const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac";
    const ex = sysExec(["/bin/sh", "-c", shCmd], "");
    const found = ((nth(0n, ex) === 0n) ? xalTrimRight(nth(1n, ex)) : "");
    if (((al_len(found) > 0n) && al_truthy(xalExecutableP(found)))) {
      return found;
    } else if (al_truthy(xalExecutableP("/usr/local/bin/lean"))) {
      return "/usr/local/bin/lean";
    } else if (al_truthy(xalExecutableP("/usr/bin/lean"))) {
      return "/usr/bin/lean";
    } else {
      return null;
    }
  }
}

/** Executes the Lean 4 kernel on a generated self-test file with bounded worker threads and optional LEAN_PATH for precompiled AlienPrelude.olean. */
/** @caps !exec */
export function xalStRunLeanOpts(leanBin: unknown, tmpDir: unknown, path: unknown, threads: unknown, usePre: unknown): unknown {
  const tstr = String(threads);
  if (al_truthy(usePre)) {
    return sysExec(
      [
        "/bin/sh",
        "-c",
        "LEAN_PATH=\"$1\" exec -- \"$2\" -j \"$3\" \"--root=$4\" \"$5\"",
        "_",
        tmpDir,
        leanBin,
        tstr,
        tmpDir,
        path
      ],
      ""
    );
  } else {
    return sysExec([leanBin, "-j", tstr, ("--root=" + tmpDir), path], "");
  }
}

/** Executes the Lean 4 kernel on a generated self-test file rooted in a private temp directory. */
/** @caps !exec */
export function xalStRunLean(leanBin: unknown, tmpDir: unknown, path: unknown): unknown {
  return xalStRunLeanOpts(leanBin, tmpDir, path, 4n, null);
}

/** Precompiles the exact shared AlienPrelude body once into tmp-dir/AlienPrelude.olean with zero sorry and zero warnings. */
/** @caps (!io !fs !exec) */
export function xalStBuildPrelude(leanBin: unknown, tmpDir: unknown, threads: unknown): unknown {
  const preLean = (tmpDir + "/AlienPrelude.lean");
  const preOlean = (tmpDir + "/AlienPrelude.olean");
  const src = bytesConcat(
    [
      "-- Precompiled Alien Lean 4 Core Prelude (for --self-test)\n",
      "namespace AlienPrelude\n\n",
      xalEmitPreludeBody(),
      "end AlienPrelude\n"
    ]
  );
  const _w = writeFile(preLean, src);
  const ex = sysExec([leanBin, "-j", String(threads), ("--root=" + tmpDir), "-o", preOlean, preLean], "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  const noSorry = (
    al_bool((!(al_truthy(xalStrContainsP(src, "sorry"))))) &&
    (
      al_bool((!(al_truthy(xalStrContainsP(out, "sorryAx"))))) &&
      (
        al_bool((!(al_truthy(xalStrContainsP(err, "sorryAx"))))) &&
        (
          al_bool((!(al_truthy(xalStrContainsP(out, "uses 'sorry'"))))) &&
          (
            al_bool((!(al_truthy(xalStrContainsP(err, "uses 'sorry'"))))) &&
            (
              al_bool((!(al_truthy(xalStrContainsP(out, "uses `sorry`"))))) &&
              al_bool((!(al_truthy(xalStrContainsP(err, "uses `sorry`")))))
            )
          )
        )
      )
    )
  );
  const noWarn = (
    al_bool((!(al_truthy(xalStrContainsP(out, "warning:"))))) &&
    al_bool((!(al_truthy(xalStrContainsP(err, "warning:")))))
  );
  const hasOlean = xalRegularFileP(preOlean);
  const ok = ((rc === 0n) ? (al_truthy(noSorry) ? (al_truthy(noWarn) ? hasOlean : null) : null) : null);
  if (al_truthy(ok)) {
    return true;
  } else {
    print(("[FAIL] alien-prelude-olean -- rc=" + String(rc) + " olean=" + (al_truthy(hasOlean) ? "t" : "nil") + " no_sorry=" + (al_truthy(noSorry) ? "t" : "nil") + " no_warn=" + (al_truthy(noWarn) ? "t" : "nil") + " err=" + err + " out=" + out));
    return null;
  }
}

/** Prints a standardized `[PASS]` or `[FAIL]` self-test line with optional diagnostic detail. */
/** @caps !io */
export function xalStReport(name: unknown, ok: unknown, detail: unknown): unknown {
  print(((al_truthy(ok) ? "[PASS] " : "[FAIL] ") + name + ((al_len(detail) === 0n) ? "" : (" -- " + detail))));
  return ok;
}

/**
 * Optional-tool preflight: a Lean-kernel check without a lean binary is an explicit [SKIP]
 * (counted as neither PASS nor FAIL), never silently omitted.
 */
/** @caps !io */
export function xalStSkip(name: unknown): unknown {
  print(("[SKIP] " + name + ": lean not found"));
  return true;
}

/** Verifies that every negative test snippet in a list parses cleanly and is rejected by `xal-translate-program`. */
export function xalStAllRejectedP(srcs: unknown): unknown {
  if ((srcs === null)) {
    return true;
  } else {
    return xalLetOkNil(p(xalParseLisp(head(srcs)))(), (() => {
      const [ok, _msg, _dc, _lc] = xalTranslateProgram(p, "RejectTest");
      if ((ok === null)) {
        return xalStAllRejectedP(tail(srcs));
      } else {
        return null;
      }
    })());
  }
}

/** Verifies that every invalid-literal snippet (such as f64 floats) fails closed in `xal-parse-lisp`. */
export function xalStAllParseFailP(srcs: XalStrList): boolean {
  return xalListAllP(((s) => {
    return al_bool((head(xalParseLisp(s)) === null));
  }), srcs);
}

/** Self-test verifying rejection of impure ops, malformed bindings, builtin shadowing, arity errors, and f64 literals. */
/** @caps !io */
export function xalStPurityReject(): unknown {
  const badSrcs = [
    "(def bad-map (make-map) (map))",
    "(def map-put (m k v) !io (print k)) (def bad-map () (map 'a 1))",
    "(def bad-key (m k) (get m k))",
    "(def bad-nested-key (v) (let ((k (map 'slot v))) (member k (list k))))",
    "(def bad-shadow (m k other) (if (symbolp k) (let ((k other)) (has m k)) nil))",
    "(def empty () nil) (def bad-ref () (if empty 1 2))",
    "(defvar g 42) (defun f (x) (+ x g))",
    "(defun bad (x) (progn (setq x 1) x))",
    "(defun bad-w (x) (while (> x 0) x))",
    "(defun bad-io (x) (print x))",
    "(defun bad-err (x) (print-err x))",
    "(defun bad-rf (p) (read-file p))",
    "(defun bad-wf (p s) (write-file p s))",
    "(defun bad-bwf (p s n) (bytes-write-file p s n))",
    "(defun bad-rl () (read-line))",
    "(defun bad-mm (p) (mmap-file p))",
    "(defun bad-sys () (sys-time-ns))",
    "(defun bad-exec () (sys-exec '(\"/bin/true\") \"\"))",
    "(defun bad-ux (p) (unix-listen p))",
    "(defun bad-sp (f a) (spawn f a))",
    "(defun bad-pm (f xs) (pmap f xs))",
    "(defun bad-snd (p m) (send p m))",
    "(defun bad-rcv () (recv))",
    "(defun bad-rt () (recv-timeout 10))",
    "(defun bad-mon (p) (monitor p))",
    "(defun bad-nd () (node-listen \"127.0.0.1\" 9000))",
    "(defun bad-jit () (xa-jit-sandbox-stats))",
    "(defun bad-elf (p b) (xa-write-elf-raw p b))",
    "(defun bad-try (f) (xa-try f))",
    "(defun bad-e () (error \"boom\"))",
    "(defun bad-rv () (return-val 1))",
    "(defun bad-cr () (catch-return 1))",
    "(defun bad-f64v () (f64-vec-axpy nil nil nil))",
    "(data A (Dup)) (data B (Dup (x i64)))",
    "(defstruct CycA (b CycB)) (defstruct CycB (a CycA))",
    "(defun bad-let1 () (let ((x 1 2)) x))",
    "(defun bad-let2 () (let (x . 1) 0))",
    "(defun bad-let3 () (let ((x 1 (setq y 2))) x))",
    "(defun bad-let4 () (let* ((1 2)) 0))",
    "(defun bad-fut () (future 1))",
    "(defun bad-frc (x) (force x))",
    "(defun bad-futp (x) (futurep x))",
    "(defun bad-pmv (f v) (pmap-vec f v))",
    "(defun bad-pfold (f c i v) (pfold f c i v))",
    "(def bad-bare-let () let)",
    "(def bad-bare-parlet () par-let)",
    "(def f ((x i64)) i64 (+ x 1))",
    "(def g ((x f64)) f64 x)",
    "(def if (a b c) !io a)",
    "(def bad-ar1 ((x int)) -> int (fx+ x 2 3))",
    "(def bad-ar2 () (/ 100 5 2))",
    "(def bad-ar3 () (< 1 2 3))",
    "(def bad-ar4 (x) (car x x))",
    "(def bad-ar5 () (-))",
    "(def bad-ar6 (x) (fx- x 1 2))",
    "(def bad-ar7 (x) (put x 1))",
    "(def bad-ar8 () (make-map 1))",
    "(def bad-case-vec ((v i64-vec) (k symbol)) -> i64 (case k (quote (i64-vec-ref v 999)) (else 0)))",
    "(def bad-let-veclit ((v i64-vec)) -> i64 (let ((__xa_vec_lit (i64-vec-ref v 999))) __xa_vec_lit))",
    "(def bad-match-vec ((v i64-vec) (k symbol)) -> i64 (match k (quote (i64-vec-ref v 999))))",
    "(def bad-cond-vec ((v i64-vec) (quote bool)) -> i64 (cond (quote (i64-vec-ref v 999)) (t 0)))",
    "(let ((__xa_vec_lit (i64-vec-ref (i64-vec-make 1 0) 999))) __xa_vec_lit)",
    "(def bad-mgo-key (m k d) (map-get-or m k d))",
    "(def bad-go-key (m k d) (get-or m k d))",
    "(def bad-mgo-ar (m) (map-get-or m 'a))",
    "(def bad-vgo-ar (v) (vec-get-or v 0))",
    "(def bad-lho-ar (xs) (list-head-or xs))",
    "(def bad-pgo (p) (pvec-get-or p 0 -1))",
    "(def bad-tpl (s) (try-parse-lisp s))",
    "(def bad-ty-vec ((v (vec i64 str))) v)",
    "(def bad-ty-map ((m (map i64))) m)",
    "(def bad-ty-pvec ((p (pvec i64 str))) p)",
    "(def bad-ty-uvec ((v (!vec i64 str))) v)",
    "(def bad-ty-umap ((m (!map i64))) m)",
    "(def bad-ty-ulist ((xs (!list i64))) xs)",
    "(struct BadS (v (vec i64 str)))",
    "(data BadD (C (m (map i64))))"
  ];
  const allBadRej = xalStAllRejectedP(badSrcs);
  const p3 = xalParseLisp("(def ok-var (a) (list (+ a 1 2) (- a) (fx- a 1) (* a a a) (append a a a) (+) (list))) (def empty () nil) (def ok () (empty)) (def shadow (empty) empty) (defun ok-quote (op) (or (eq op 'defvar) (eq op 'setq))) (data (Opt a) (OEmpty) (OSome (v a))) (def unwrap-opt ((o (Opt a)) (d a)) -> a (match o ((OEmpty) d) ((OSome x) x))) (def ok-any ((x any) (v (vec any))) -> any x) (def ok-uniq ((v (!vec i64)) (m (!map str i64))) -> (!vec i64) v) (struct CBox (v (vec i64)) (m (map str i64)) (pv (pvec i64)) (pr (pair str i64)) (xs (list i64))) (def ok-ct ((v (!vec i64)) (m (!map str i64)) (pv (pvec i64)) (xs (list i64))) -> (pair str i64) (cons \"k\" (+ (map-get-or m \"a\" 0) (get-or m \"b\" 1) (vec-get-or v 0 2) (list-head-or xs 3))))");
  const r3 = (al_truthy(head(p3)) ? xalVerifyPurityLoop(tail(p3)) : cons(null, "parse"));
  const t3 = (
    (al_truthy(head(p3)) && al_truthy(head(r3)))
      ? (() => {
        const [ok, lc, _dc, _lc] = xalTranslateProgram(tail(p3), "ContainerParity");
        return (
          al_truthy(ok)
            ? (
              al_truthy(xalStrContainsP(lc, "aMapGetOr"))
                ? (
                  al_truthy(xalStrContainsP(lc, "aMapGetOrList_remove_ne"))
                    ? (al_truthy(xalStrContainsP(lc, "aVecGetOr")) ? xalStrContainsP(lc, "aListHeadOr") : null)
                    : null
                )
                : null
            )
            : null
        );
      })()
      : null
  );
  const flBad = [
    "(def bad-fl () 1.5)",
    "(def bad-fl () -0.0)",
    "(def bad-fl () '(a 1e5))",
    "(def bad-fl () (list 2E-3 +1.25 1.0e+22))"
  ];
  const flOk = xalParseLisp("(def ok-fl () (list 'a.b 'e5 '1e '1. '.5 '1.2.3 '1/2 '0x1f 12 -7))");
  const flRej = xalStAllParseFailP(flBad);
  const pass = (
    al_truthy(allBadRej)
      ? (
        (!(head(r3) === null))
          ? ((!(t3 === null)) ? (al_truthy(flRej) ? al_bool((!(head(flOk) === null))) : null) : null)
          : null
      )
      : null
  );
  return xalStReport("purity-refuses-defvar-setq", pass, (
    al_truthy(pass)
      ? ("rejected " + String(al_len(badSrcs)) + " impure or unmodeled cases + float literals (fail closed); accepted quoted symbols")
      : "FAILED strict purity/validation check"
  ));
}

/** Confirms Lean's `#print axioms` output contains no `sorryAx` dependency. */
export function xalStNoSorryAxP(out: unknown, err: unknown): unknown {
  return (
    al_bool((!(al_truthy(xalStrContainsP(out, "sorryAx"))))) &&
    al_bool((!(al_truthy(xalStrContainsP(err, "sorryAx")))))
  );
}

/** Confirms Lean kernel compilation produced zero `warning:` diagnostics on stdout or stderr. */
export function xalStNoWarnP(out: unknown, err: unknown): unknown {
  return (
    al_bool((!(al_truthy(xalStrContainsP(out, "warning:"))))) &&
    al_bool((!(al_truthy(xalStrContainsP(err, "warning:")))))
  );
}

/** Returns a precomputed Lean kernel result from the parallel pool map, or runs Lean serially with optional precompiled prelude. */
/** @caps !exec */
export function xalStGetLeanRes(leanBin: unknown, tmpDir: unknown, resMap: unknown, key: unknown, path: unknown, usePre: unknown): unknown {
  if (((!(resMap === null)) && resMap.has(key))) {
    return resMap.get(key);
  } else {
    return xalStRunLeanOpts(leanBin, tmpDir, path, 4n, usePre);
  }
}

/** Actor worker loop executing queued Lean kernel verification jobs under `xa-try` and replying to the pool coordinator. */
/** @caps (!actors !exec !try) */
export function xalStLeanWorker(parent: unknown, leanBin: unknown, tmpDir: unknown, threads: unknown, usePre: unknown): unknown {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    const key = head(job);
    const path = head(tail(job));
    const tr = xaTry(
      (() => {
        return xalStRunLeanOpts(leanBin, tmpDir, path, threads, usePre);
      })
    );
    const ex = (
      (vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))
        ? al_at(tr, 1n)
        : [-1n, "", ("lean worker exception: " + String(al_at(tr, 1n)))]
    );
    send(parent, [self(), key, ex]);
    return true;
  })();
  if (al_truthy(cont)) {
    return xalStLeanWorker(parent, leanBin, tmpDir, threads, usePre);
  } else {
    return null;
  }
}

/** Spawns and monitors a fixed pool of Lean kernel worker actors for parallel `--self-test` execution. */
/** @caps (!actors !exec !try) */
export function xalStSpawnLeanWorkers(parent: unknown, leanBin: unknown, tmpDir: unknown, threads: unknown, usePre: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xalStLeanWorker, [parent, leanBin, tmpDir, threads, usePre]);
    monitor(pid);
    return xalStSpawnLeanWorkers(parent, leanBin, tmpDir, threads, usePre, al_wrap((n - 1n)), cons(pid, acc));
  }
}

/** Deals the initial wave of Lean self-test jobs to worker actors, shutting down excess idle workers. */
/** @caps !actors */
export function xalStDispatchInit(pids: unknown, jobs: unknown, pending: unknown, active: unknown): unknown {
  if ((pids === null)) {
    return [jobs, pending, active];
  } else if ((jobs === null)) {
    send(head(pids), null);
    return xalStDispatchInit(tail(pids), null, pending, active);
  } else {
    const wpid = head(pids);
    const job = head(jobs);
    const jkey = head(job);
    send(wpid, job);
    return xalStDispatchInit(tail(pids), tail(jobs), al_wrap((pending + 1n)), mapPut(active, wpid, jkey));
  }
}

/** Marks remaining queued jobs as failed if all worker actors crash before the queue drains. */
export function xalStFailQueued(remJobs: unknown, reason: unknown, resMap: unknown): unknown {
  if ((remJobs === null)) {
    return resMap;
  } else {
    const jkey = head(head(remJobs));
    return xalStFailQueued(tail(remJobs), reason, mapPut(resMap, jkey, [-1n, "", ("lean worker crashed: " + String(reason))]));
  }
}

/** Builds the live-worker PID membership set used to filter monitor `down` notices in xal-st-pool-loop. */
export function xalStInitLive(pids: unknown, m: unknown): unknown {
  if ((pids === null)) {
    return m;
  } else {
    return xalStInitLive(tail(pids), mapPut(m, head(pids), true));
  }
}

/** Coordinator loop collecting Lean worker results, dispatching queued jobs, and draining monitored actor `down` notices before exit. */
/** @caps !actors */
export function xalStPoolLoop(remJobs: unknown, pending: unknown, alive: unknown, resMap: unknown, active: unknown, live: unknown): unknown {
  if (((pending <= 0n) && (alive <= 0n))) {
    return resMap;
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const wpid = nth(1n, msg);
      if ((!live.has(wpid))) {
        return xalStPoolLoop(remJobs, pending, alive, resMap, active, live);
      } else {
        const reason = nth(2n, msg);
        const jkey = active.get(wpid);
        const nlive = mapDel(live, wpid);
        const nalive = al_wrap((alive - 1n));
        if ((jkey === null)) {
          return xalStPoolLoop(remJobs, pending, nalive, resMap, active, nlive);
        } else {
          const nactive = (active.has(wpid) ? mapDel(active, wpid) : active);
          const nrmap = mapPut(resMap, jkey, [-1n, "", ("lean worker crashed: " + String(reason))]);
          const npend = al_wrap((pending - 1n));
          if (((npend <= 0n) && pairp(remJobs))) {
            return xalStPoolLoop(null, 0n, nalive, xalStFailQueued(remJobs, reason, nrmap), nactive, nlive);
          } else {
            return xalStPoolLoop(remJobs, npend, nalive, nrmap, nactive, nlive);
          }
        }
      }
    } else if ((pairp(msg) && live.has(nth(0n, msg)))) {
      const wpid = nth(0n, msg);
      const jkey = nth(1n, msg);
      const ex = nth(2n, msg);
      const nactive = (active.has(wpid) ? mapDel(active, wpid) : active);
      const nrmap = mapPut(resMap, jkey, ex);
      if ((remJobs === null)) {
        send(wpid, null);
        return xalStPoolLoop(null, al_wrap((pending - 1n)), alive, nrmap, nactive, live);
      } else {
        const njob = head(remJobs);
        const njkey = head(njob);
        send(wpid, njob);
        return xalStPoolLoop(tail(remJobs), pending, alive, nrmap, mapPut(nactive, wpid, njkey), live);
      }
    } else {
      return xalStPoolLoop(remJobs, pending, alive, resMap, active, live);
    }
  }
}

/** Runs a batch of Lean kernel check files in parallel across up to `max-jobs` monitored worker actors. */
/** @caps (!actors !exec !try) */
export function xalStRunLeanPool(leanBin: unknown, tmpDir: unknown, jobs: unknown, maxJobs: unknown, threads: unknown, usePre: unknown): unknown {
  if ((jobs === null)) {
    return new Map();
  } else {
    const nw = xalMin2(maxJobs, xalProperListLen(jobs));
    const pids = xalStSpawnLeanWorkers(self(), leanBin, tmpDir, threads, usePre, nw, null);
    const live0 = xalStInitLive(pids, new Map());
    const [rem, pend, active] = xalStDispatchInit(pids, jobs, 0n, new Map());
    return xalStPoolLoop(rem, pend, nw, new Map(), active, live0);
  }
}

/** Gathers all `(key path)` Lean execution jobs from prepared self-test suites tagged `'run`. */
export function xalStCollectJobs(preps: unknown, acc: unknown): unknown {
  if ((preps === null)) {
    return reverse(acc);
  } else {
    const p = head(preps);
    if (al_eq(al_at(p, 0n), sym("run"))) {
      return xalStCollectJobs(tail(preps), xalRevAppend(al_at(p, 1n), acc));
    } else {
      return xalStCollectJobs(tail(preps), acc);
    }
  }
}

/** Prepares the core live-kernel self-test covering maps, pure-Int companions, mutual recursion, and algebraic laws. */
/** @caps !fs */
export function xalStPrepLive(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(defun env-put (env k v) (if (symbolp k) (map-put env k v) env))\n" + "(defun env-get (env k) (if (symbolp k) (map-get env k) nil))\n" + "(defun poly-factored (a b c) (* a (+ b c)))\n" + "(defun poly-expanded (a b c) (+ (* a b) (* a c)))\n" + "(defun list-rev-acc (xs acc)\n" + "  (if (null xs) acc (list-rev-acc (cdr xs) (cons (car xs) acc))))\n" + "(defun list-rev (xs) (list-rev-acc xs nil))\n" + "(defun even-p (n) (if (<= n 0) t (odd-p (- n 1))))\n" + "(defun odd-p (n) (if (<= n 0) nil (even-p (- n 1))))\n" + "(bidi-law mul-distrib (x y z) (* x (+ y z)) (+ (* x y) (* x z)))\n" + "(law sub-add-cancel (x y) (- (+ x y) y) x)\n" + "(law car-cons (a b) (car (cons a b)) a)\n" + "(law cdr-cons (a b) (cdr (cons a b)) b)\n" + "(law append-nil-l (xs) (append nil xs) xs)\n" + "(law if-true (a b) (if t a b) a)\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "SelfTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/live.lean");
        const extraChecks = ("\n-- Live kernel theorem checks on extracted defs\n" + "theorem st_poly_eq (a b c : Int) : SelfTest.poly_expanded_int a b c = SelfTest.poly_factored_int a b c := by\n" + "  simp [SelfTest.poly_expanded_int, SelfTest.poly_factored_int, Int.mul_add]\n" + "theorem st_env_same (env v : SelfTest.AVal) (s : String) : SelfTest.env_get (SelfTest.env_put env (.sym s) v) (.sym s) = v := by\n" + "  cases env <;> simp [SelfTest.env_get, SelfTest.env_put]\n" + "theorem st_even_4 : SelfTest.even_p 10 (.int 4) = SelfTest.aTrue := by rfl\n" + "theorem st_rev_123 : SelfTest.list_rev 10 (SelfTest.aList [.int 1, .int 2, .int 3]) = SelfTest.aList [.int 3, .int 2, .int 1] := by rfl\n" + "#print axioms SelfTest.law_mul_distrib\n" + "#print axioms SelfTest.law_sub_add_cancel\n" + "#print axioms SelfTest.law_car_cons\n" + "#print axioms st_poly_eq\n" + "#print axioms st_env_same\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [sym("run"), [["live", lpath]], [lpath, dcnt, lcnt, noSorrySrc]];
      }
    }
  }
}

/** Evaluates the Lean kernel output of the core live self-test and reports zero-sorry verification status. */
/** @caps (!io !exec) */
export function xalStFinishLive(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("live-lean4-kernel");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("live-lean4-kernel", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const lcnt = al_at(st, 2n);
    const noSorrySrc = al_at(st, 3n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "live", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = ((rc === 0n) ? (al_truthy(noSorrySrc) ? noSorryAx : null) : null);
    return xalStReport("live-lean4-kernel", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 defuns=" + String(dcnt) + " lean_lines=" + String(lcnt) + " bin=" + leanBin)
        : ("rc=" + String(rc) + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the typed self-test covering structs, `fdiv`/`fmod`, fixnum wrapping, UTF-8 indexing, and map equality. */
/** @caps !fs */
export function xalStPrepTyped(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(defstruct tseg (a tfpt) (b tfpt))\n" + "(defstruct tfpt (x f64) (y f64))\n" + "(defstruct tpoint (x i64) (y i64))\n" + "(defstruct tbox (val i64))\n" + "(struct tpair (fst i64) (snd i64))\n" + "(def nested-keys ()\n" + "  (let* ((k (map 'a 1 'b 2)) (other (map 'b 2 'a 1))\n" + "         (m (map k 7)) (updated (put m other 8)))\n" + "    (list (get m other) (has m other) (len updated) (get updated k)\n" + "          (len (del m other)) (length (member other (list k)))\n" + "          (cdr (assoc other (list (cons k 7)))))))\n" + "(defun tadd ((x i64) (y i64)) -> i64 (+ x y))\n" + "(defun tdiv ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (/ a b))\n" + "(defun tmod ((a i64) (b i64)) -> i64 (requires (not (= b 0))) (mod a b))\n" + "(defun safe-div ((a i64) (b i64)) -> i64 (if (= b 0) 0 (/ a b)))\n" + "(defun tfxadd ((x i64) (y i64)) -> i64 (fx+ x y))\n" + "(defun tplet (x) (let ((x 1) (y x)) (+ x y)))\n" + "(defun tfpt-swap ((p tfpt)) -> tfpt (make-tfpt (tfpt-y p) (tfpt-x p)))\n" + "(defun tclamp ((x i64) (lo i64) (hi i64)) -> i64 (if (< x lo) lo (if (> x hi) hi x)))\n" + "(defun tin-range ((x i64) (lo i64) (hi i64)) -> bool (and (<= lo x) (<= x hi)))\n" + "(defun-local tpt-sum ((p tpoint)) -> i64 (tadd (tpoint-x p) (tpoint-y p)))\n" + "(def tpair-sum ((p tpair)) -> i64 (tadd (tpair-fst p) (tpair-snd p)))\n" + "(def- short-demo (s xs)\n" + "  (bind (a b) (values (len s) (byte s 0))\n" + "    (let* ((m0 (map \"k\" a))\n" + "           (m1 (put m0 \"b\" b))\n" + "           (m2 (del m1 \"b\"))\n" + "           (s1 (cat (sub s 0 2) (str (+ a (int 3))))))\n" + "      (if (has m2 \"k\")\n" + "        (list (get m2 \"k\") (at xs 0) (sym s1) (len (map)) (put xs 0 99))\n" + "        nil))))\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "TypedTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/typed.lean");
        const hasDoc = xalStrContainsP(leanCode, "/-- Alien type: (x : Int) -> (y : Int) -> Int -/");
        const hasStruct = xalStrContainsP(leanCode, "structure Tpoint where");
        const hasBox = xalStrContainsP(leanCode, "structure Tbox where");
        const hasPair = xalStrContainsP(leanCode, "structure Tpair where");
        const extraChecks = ("\n-- Typed native Lean 4 kernel checks\n" + "example : TypedTest.Tpoint := { x := 3, y := 4 }\n" + "example : TypedTest.Tbox := { val := 42 }\n" + "example : TypedTest.Tpair := { fst := 1, snd := 2 }\n" + "theorem st_tadd_comm (x y : Int) : TypedTest.tadd_typed x y = TypedTest.tadd_typed y x := by\n" + "  simp [TypedTest.tadd_typed]; omega\n" + "theorem st_tclamp_bounds (x lo hi : Int) (h : lo <= hi) :\n" + "    lo <= TypedTest.tclamp_typed x lo hi ∧ TypedTest.tclamp_typed x lo hi <= hi := by\n" + "  simp [TypedTest.tclamp_typed]; split <;> (try split) <;> omega\n" + "theorem st_tin_range (x lo hi : Int) : TypedTest.tin_range_typed x lo hi = true <-> (lo <= x ∧ x <= hi) := by\n" + "  simp [TypedTest.tin_range_typed]\n" + "theorem st_tpoint_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n" + "    TypedTest.tpt_sum (TypedTest.make_tpoint (.int a) (.int b)) = .int (a + b) := by\n" + "  have h1 : -9223372036854775808 ≤ a := by omega\n" + "  have h2 : a ≤ 9223372036854775807 := by omega\n" + "  have h3 : -9223372036854775808 ≤ b := by omega\n" + "  have h4 : b ≤ 9223372036854775807 := by omega\n" + "  simp [TypedTest.tpt_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n" + "theorem st_tpair_sum (a b : Int) (ha1 : -1152921504606846976 ≤ a) (ha2 : a ≤ 1152921504606846975) (hb1 : -1152921504606846976 ≤ b) (hb2 : b ≤ 1152921504606846975) (hs1 : -1152921504606846976 ≤ a + b) (hs2 : a + b ≤ 1152921504606846975) :\n" + "    TypedTest.tpair_sum (TypedTest.make_tpair (.int a) (.int b)) = .int (a + b) := by\n" + "  have h1 : -9223372036854775808 ≤ a := by omega\n" + "  have h2 : a ≤ 9223372036854775807 := by omega\n" + "  have h3 : -9223372036854775808 ≤ b := by omega\n" + "  have h4 : b ≤ 9223372036854775807 := by omega\n" + "  simp [TypedTest.tpair_sum, TypedTest.tadd, ha1, ha2, hb1, hb2, hs1, hs2, h1, h2, h3, h4]\n" + "theorem st_short_demo :\n" + "    TypedTest.short_demo (.str \"ABC\") (.vec [.int 7]) =\n" + "      TypedTest.aList [.int 3, .int 7, .sym \"ab6\", .int 0, .vec [.int 99]] := by\n" + "  decide\n" + "theorem st_fdiv_neg : TypedTest.tdiv_typed 7 (-2) = -4 ∧ TypedTest.tmod_typed 7 (-2) = -1 := by decide\n" + "theorem st_safe_div : TypedTest.safe_div_typed 7 (-2) = -4 ∧ TypedTest.safe_div_typed 7 0 = 0 := by decide\n" + "theorem st_div0_err : TypedTest.aDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aMod (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxDiv (.int 7) (.int 0) = .err \"div0\" ∧ TypedTest.aFxMod (.int 7) (.int 0) = .err \"div0\" := by decide\n" + "theorem st_i64vec_disjoint : TypedTest.aI64VecP (.vec [.str \"a\"]) = .nil ∧ TypedTest.aVecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = .nil ∧ TypedTest.aI64VecP (TypedTest.aI64VecMake (.int 2) (.int 0)) = TypedTest.aTrue := by decide\n" + "theorem st_neg_idx_set : TypedTest.aVecSet (.vec [.int 1, .int 2]) (.int (-1)) (.int 9) = .vec [.int 1, .int 9] ∧ TypedTest.aI64VecRef (TypedTest.aI64VecSet (TypedTest.aI64VecMake (.int 3) (.int 1)) (.int (-1)) (.int 7)) (.int (-1)) = .int 7 := by decide\n" + "theorem st_i64vec_sum_exact : TypedTest.aI64VecSum (TypedTest.aI64VecFromList (TypedTest.aList [.int 1152921504606846975, .int 1])) = .int 1152921504606846976 := by decide\n" + "open TypedTest in\n" + "theorem st_f32_int_single_round :\n" + "    aValToF32Bits (.int 9007199791611904) = 1509949440 ∧\n" + "    aValToF32Bits (.int (-9007199791611905)) = 3657433089 ∧\n" + "    aPut (aF32VecMake (.int 1) (.int 0)) (.int 0) (.int 9007199791611905) = .f32vec [1509949441] := by decide\n" + "theorem st_utf8_bytes : TypedTest.aLen (.str \"\\u00e9\") = .int 2 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 0) = .int 195 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int 1) = .int 169 ∧ TypedTest.aCharCodeAt (.str \"\\u00e9\") (.int (-1)) = .int 169 ∧ TypedTest.aSubstring (.str \"\\u00e9a\") (.int 0) (.int 2) = .str \"\\u00e9\" := by decide\n" + "theorem st_eq_heap_err : TypedTest.aEq (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = .err \"eq-heap\" ∧ TypedTest.aEq (.int 1152921504606846976) (.int 1152921504606846976) = .err \"eq-bigint\" ∧ TypedTest.aEqual (.pair (.int 1) (.int 2)) (.pair (.int 1) (.int 2)) = TypedTest.aTrue := by simp\n" + "theorem st_map_eq_order : TypedTest.aEqual (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"a\") (.int 1)) (.sym \"b\") (.int 2)) (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.sym \"b\") (.int 2)) (.sym \"a\") (.int 1)) = TypedTest.aTrue := by simp\n" + "open TypedTest in\n" + "theorem st_extracted_nested_keys : nested_keys = aList [.int 7, aTrue, .int 1, .int 8, .int 0, .int 1, .int 7] := by simp [nested_keys]\n" + "#print axioms st_extracted_nested_keys\n" + "theorem st_fx_bigint_err : TypedTest.aFxAdd (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" ∧ TypedTest.aFxLt (.int 1152921504606846976) (.int 0) = .err \"not-fixnum\" := by decide\n" + "theorem st_fx_wrap : TypedTest.tfxadd_typed 1152921504606846975 1 = -1152921504606846976 := by decide\n" + "theorem st_plet_par : TypedTest.tplet_int 10 = 11 := by rfl\n" + "theorem st_at_str_byte : TypedTest.aAt (.str \"ABC\") (.int 0) = .int 65 ∧ TypedTest.aAt (.str \"ABC\") (.int (-1)) = .int 67 := by decide\n" + "theorem st_map_overwrite_len : TypedTest.aMapLen (TypedTest.aMapPut (TypedTest.aMapPut TypedTest.aMapEmpty (.str \"k\") (.int 1)) (.str \"k\") (.int 2)) = .int 1 := by rfl\n" + "#print axioms st_tadd_comm\n" + "#print axioms st_tclamp_bounds\n" + "#print axioms st_tpoint_sum\n" + "#print axioms st_tpair_sum\n" + "#print axioms st_short_demo\n" + "#print axioms st_fdiv_neg\n" + "#print axioms st_safe_div\n" + "#print axioms st_div0_err\n" + "#print axioms st_i64vec_disjoint\n" + "#print axioms st_neg_idx_set\n" + "#print axioms st_i64vec_sum_exact\n" + "#print axioms st_f32_int_single_round\n" + "#print axioms st_utf8_bytes\n" + "#print axioms st_eq_heap_err\n" + "#print axioms st_map_eq_order\n" + "#print axioms st_fx_bigint_err\n" + "#print axioms st_fx_wrap\n" + "#print axioms st_plet_par\n" + "#print axioms st_at_str_byte\n" + "#print axioms st_map_overwrite_len\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [
          sym("run"),
          [["typed", lpath]],
          [lpath, dcnt, lcnt, hasDoc, hasStruct, hasBox, hasPair, noSorrySrc]
        ];
      }
    }
  }
}

/** Verifies Lean kernel acceptance, emitted doc/structure signatures, and zero-sorry status for the typed suite. */
/** @caps (!io !exec) */
export function xalStFinishTyped(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("typed-lean4-kernel");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("typed-lean4-kernel", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const lcnt = al_at(st, 2n);
    const hasDoc = al_at(st, 3n);
    const hasStruct = al_at(st, 4n);
    const hasBox = al_at(st, 5n);
    const hasPair = al_at(st, 6n);
    const noSorrySrc = al_at(st, 7n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "typed", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(hasDoc)
            ? (
              al_truthy(hasStruct)
                ? (
                  al_truthy(hasBox)
                    ? (al_truthy(hasPair) ? (al_truthy(noSorrySrc) ? noSorryAx : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xalStReport("typed-lean4-kernel", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 typed_defuns=" + String(dcnt) + " lean_lines=" + String(lcnt))
        : ("rc=" + String(rc) + " has_doc=" + (al_truthy(hasDoc) ? "t" : "nil") + " has_struct=" + (al_truthy(hasStruct) ? "t" : "nil") + " has_box=" + (al_truthy(hasBox) ? "t" : "nil") + " has_pair=" + (al_truthy(hasPair) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the contract auto-proof self-test covering 11 `requires`/`ensures` theorems over ints, lists, and `i64-vec`. */
/** @caps !fs */
export function xalStPrepContracts(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def abs-val ((x i64)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (if (< x 0) (- 0 x) x))\n" + "(def max2 ((a i64) (b i64)) -> i64\n" + "  (ensures (and (>= result a) (>= result b)))\n" + "  (if (>= a b) a b))\n" + "(def half-nonneg ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 0))\n" + "  (/ n 2))\n" + "(def plet-contract ((x i64)) -> i64\n" + "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n" + "  (let ((x 1) (y x)) (+ x y)))\n" + "(def sum-pos ((v i64-vec)) -> i64\n" + "  (ensures (>= (i64-vec-len v) 0))\n" + "  (i64-vec-sum v))\n" + "(def make-len ((n i64)) -> i64\n" + "  (requires (and (>= n 0) (<= n 33554432)))\n" + "  (ensures (= result n))\n" + "  (i64-vec-len (i64-vec-make n 7)))\n" + "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (i64-vec-len v))))\n" + "  (ensures (= result (i64-vec-len v)))\n" + "  (i64-vec-len (i64-vec-set v i x)))\n" + "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n" + "  (requires (> (i64-vec-len v) 0))\n" + "  (ensures (= result x))\n" + "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n" + "(def list-nonneg ((xs (list i64))) -> i64\n" + "  (ensures (>= result 0))\n" + "  (length xs))\n" + "(def list-empty-len ((xs (list i64))) -> i64\n" + "  (requires (null xs))\n" + "  (ensures (= result 0))\n" + "  (len xs))\n" + "(def vec-smoke ((xs i64-vec) (_fv f64-vec)) -> i64\n" + "  (+ (i64-vec-len xs) (i64-vec-sum xs)))\n" + "(def vec-ops-smoke ()\n" + "  (let* ((v0 (i64-vec-make 3 9223372036854775807))\n" + "         (v1 (i64-vec-set v0 1 -9223372036854775808))\n" + "         (v2 (i64-vec-from-list '(1 -9223372036854775808 9223372036854775807))))\n" + "    (list (i64-vecp v1) (i64-vec-ref v1 1) (i64-vec-sum v2))))\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "ContractsTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/contracts.lean");
        const hasClamp = xalStrContainsP(leanCode, "theorem clamp_spec");
        const hasAbs = xalStrContainsP(leanCode, "theorem abs_val_spec");
        const hasMax2 = xalStrContainsP(leanCode, "theorem max2_spec");
        const hasHalf = xalStrContainsP(leanCode, "theorem half_nonneg_spec");
        const hasPlet = xalStrContainsP(leanCode, "theorem plet_contract_spec");
        const hasSumpos = xalStrContainsP(leanCode, "theorem sum_pos_spec");
        const hasMakelen = xalStrContainsP(leanCode, "theorem make_len_spec");
        const hasSetlen = xalStrContainsP(leanCode, "theorem set_len_spec");
        const hasRefset = xalStrContainsP(leanCode, "theorem ref_set_same_spec");
        const hasListnn = xalStrContainsP(leanCode, "theorem list_nonneg_spec");
        const hasListemp = xalStrContainsP(leanCode, "theorem list_empty_len_spec");
        const hasAxioms = xalStrContainsP(leanCode, "#print axioms clamp_spec");
        const extraChecks = ("\n-- Contract auto-proof axiom verification\n" + "#print axioms ContractsTest.clamp_spec\n" + "#print axioms ContractsTest.abs_val_spec\n" + "#print axioms ContractsTest.max2_spec\n" + "#print axioms ContractsTest.half_nonneg_spec\n" + "#print axioms ContractsTest.plet_contract_spec\n" + "#print axioms ContractsTest.sum_pos_spec\n" + "#print axioms ContractsTest.make_len_spec\n" + "#print axioms ContractsTest.set_len_spec\n" + "#print axioms ContractsTest.ref_set_same_spec\n" + "#print axioms ContractsTest.list_nonneg_spec\n" + "#print axioms ContractsTest.list_empty_len_spec\n" + "theorem st_vec_smoke : ContractsTest.vec_smoke (ContractsTest.aI64VecFromList (ContractsTest.aList [.int 1, .int 2, .int 3])) .nil = .int 9 := by rfl\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [
          sym("run"),
          [["contracts", lpath]],
          [
            lpath,
            dcnt,
            lcnt,
            hasClamp,
            hasAbs,
            hasMax2,
            hasHalf,
            hasPlet,
            hasSumpos,
            hasMakelen,
            hasSetlen,
            hasRefset,
            hasListnn,
            hasListemp,
            hasAxioms,
            noSorrySrc
          ]
        ];
      }
    }
  }
}

/** Verifies all 11 auto-proved `_spec` theorems pass Lean with zero `sorryAx` and zero warnings. */
/** @caps (!io !exec) */
export function xalStFinishContracts(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("contracts-lean4-auto-proof");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("contracts-lean4-auto-proof", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const lcnt = al_at(st, 2n);
    const hasClamp = al_at(st, 3n);
    const hasAbs = al_at(st, 4n);
    const hasMax2 = al_at(st, 5n);
    const hasHalf = al_at(st, 6n);
    const hasPlet = al_at(st, 7n);
    const hasSumpos = al_at(st, 8n);
    const hasMakelen = al_at(st, 9n);
    const hasSetlen = al_at(st, 10n);
    const hasRefset = al_at(st, 11n);
    const hasListnn = al_at(st, 12n);
    const hasListemp = al_at(st, 13n);
    const hasAxioms = al_at(st, 14n);
    const noSorrySrc = al_at(st, 15n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "contracts", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(hasClamp)
            ? (
              al_truthy(hasAbs)
                ? (
                  al_truthy(hasMax2)
                    ? (
                      al_truthy(hasHalf)
                        ? (
                          al_truthy(hasPlet)
                            ? (
                              al_truthy(hasSumpos)
                                ? (
                                  al_truthy(hasMakelen)
                                    ? (
                                      al_truthy(hasSetlen)
                                        ? (
                                          al_truthy(hasRefset)
                                            ? (
                                              al_truthy(hasListnn)
                                                ? (
                                                  al_truthy(hasListemp)
                                                    ? (
                                                      al_truthy(hasAxioms)
                                                        ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? noWarn : null) : null)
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
    return xalStReport("contracts-lean4-auto-proof", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 theorems=11 defuns=" + String(dcnt) + " lean_lines=" + String(lcnt))
        : ("rc=" + String(rc) + " clamp=" + (al_truthy(hasClamp) ? "t" : "nil") + " abs=" + (al_truthy(hasAbs) ? "t" : "nil") + " max2=" + (al_truthy(hasMax2) ? "t" : "nil") + " half=" + (al_truthy(hasHalf) ? "t" : "nil") + " plet=" + (al_truthy(hasPlet) ? "t" : "nil") + " sumpos=" + (al_truthy(hasSumpos) ? "t" : "nil") + " makelen=" + (al_truthy(hasMakelen) ? "t" : "nil") + " setlen=" + (al_truthy(hasSetlen) ? "t" : "nil") + " refset=" + (al_truthy(hasRefset) ? "t" : "nil") + " listnn=" + (al_truthy(hasListnn) ? "t" : "nil") + " listemp=" + (al_truthy(hasListemp) ? "t" : "nil") + " axioms=" + (al_truthy(hasAxioms) ? "t" : "nil") + " no_sorry=" + (al_truthy(noSorrySrc) ? "t" : "nil") + " no_warn=" + (al_truthy(noWarn) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the inductive ADT self-test verifying `Expr` emission, structural recursion, `t`/`else` wildcards, and `_spec`. */
/** @caps !fs */
export function xalStPrepAdt(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def size-expr ((e Expr)) -> i64\n" + "  (ensures (>= result 1))\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    ((Add a b) (+ 1 (+ (size-expr a) (size-expr b))))))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "AdtTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/adt.lean");
        const hasInd = xalStrContainsP(leanCode, "inductive Expr");
        const hasEval = xalStrContainsP(leanCode, "def eval_expr_typed");
        const hasSpec = xalStrContainsP(leanCode, "theorem size_expr_spec");
        const extraChecks = ("\n-- Live ADT inductive + structural induction kernel checks\n" + "theorem st_eval_expr_typed : AdtTest.eval_expr_typed AdtTest.sample_expr_typed = 5 := by rfl\n" + "theorem st_eval_expr_aval : AdtTest.eval_expr 10 AdtTest.sample_expr = .int 5 := by rfl\n" + "theorem st_size_expr_typed : AdtTest.size_expr_typed (.add (.lit 1) (.add (.lit 2) (.lit 3))) = 5 := by rfl\n" + "theorem st_wild_t : AdtTest.is_lit_typed AdtTest.sample_expr_typed = 0 ∧ AdtTest.is_lit AdtTest.sample_expr = .int 0 := by decide\n" + "theorem st_wild_else : AdtTest.is_add_typed (.lit 9) = 0 ∧ AdtTest.is_add (.vec [.err \"__data_4:expr:lit\", .int 9]) = .int 0 := by decide\n" + "#print axioms AdtTest.size_expr_spec\n" + "#print axioms st_eval_expr_typed\n" + "#print axioms st_eval_expr_aval\n" + "#print axioms st_wild_t\n" + "#print axioms st_wild_else\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [sym("run"), [["adt", lpath]], [lpath, dcnt, lcnt, hasInd, hasEval, hasSpec, noSorrySrc]];
      }
    }
  }
}

/** Verifies Lean kernel acceptance and zero-sorry proofs for the inductive ADT self-test. */
/** @caps (!io !exec) */
export function xalStFinishAdt(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("adt-inductive-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("adt-inductive-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const lcnt = al_at(st, 2n);
    const hasInd = al_at(st, 3n);
    const hasEval = al_at(st, 4n);
    const hasSpec = al_at(st, 5n);
    const noSorrySrc = al_at(st, 6n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "adt", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(hasInd)
            ? (
              al_truthy(hasEval)
                ? (al_truthy(hasSpec) ? (al_truthy(noSorrySrc) ? noSorryAx : null) : null)
                : null
            )
            : null
        )
        : null
    );
    return xalStReport("adt-inductive-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 inductive=Expr defuns=" + String(dcnt) + " lean_lines=" + String(lcnt))
        : ("rc=" + String(rc) + " ind=" + (al_truthy(hasInd) ? "t" : "nil") + " eval=" + (al_truthy(hasEval) ? "t" : "nil") + " spec=" + (al_truthy(hasSpec) ? "t" : "nil") + " no_sorry=" + (al_truthy(noSorrySrc) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the `decreases` self-test with valid `termination_by`/`fun_induction` proofs plus a non-terminating negative. */
/** @caps !fs */
export function xalStPrepDecreases(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def double-down ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (= result (* 2 n)))\n" + "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n" + "(def fact ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 1))\n" + "  (if (<= n 0) 1 (* n (fact (- n 1)))))\n");
    const buggySrc = ("(def buggy-rec ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))\n");
    const pres = xalParseLisp(src);
    const bpres = xalParseLisp(buggySrc);
    if (((head(pres) === null) || (head(bpres) === null))) {
      return [sym("done"), null, ((head(pres) === null) ? tail(pres) : tail(bpres))];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "DecTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const [bok, bleanCode, _bdc, _blc] = xalTranslateProgramOpts(tail(bpres), "BuggyTest", usePre);
        if ((bok === null)) {
          return [sym("done"), null, bleanCode];
        } else {
          const lpath = (tmpDir + "/decreases.lean");
          const bpath = (tmpDir + "/decreases_invalid.lean");
          const hasTerm = xalStrContainsP(leanCode, "termination_by");
          const hasSum = xalStrContainsP(leanCode, "theorem sum_to_spec");
          const hasDbl = xalStrContainsP(leanCode, "theorem double_down_spec");
          const hasFact = xalStrContainsP(leanCode, "theorem fact_spec");
          const extraChecks = ("\n-- Live recursive termination_by + fun_induction kernel checks\n" + "theorem st_sum_to_5 : DecTest.sum_to_typed 5 = 15 := by simp [DecTest.sum_to_typed]\n" + "theorem st_double_down_4 : DecTest.double_down_typed 4 = 8 := by simp [DecTest.double_down_typed]\n" + "theorem st_fact_5 : DecTest.fact_typed 5 = 120 := by simp [DecTest.fact_typed]\n" + "#print axioms DecTest.sum_to_spec\n" + "#print axioms DecTest.double_down_spec\n" + "#print axioms DecTest.fact_spec\n");
          const fullLean = (leanCode + extraChecks);
          const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
          writeFile(lpath, fullLean);
          writeFile(bpath, bleanCode);
          return [
            sym("run"),
            [["decreases", lpath], ["decreases_invalid", bpath]],
            [lpath, bpath, dcnt, lcnt, hasTerm, hasSum, hasDbl, hasFact, noSorrySrc]
          ];
        }
      }
    }
  }
}

/** Verifies that valid `decreases` proofs pass Lean and that the non-terminating negative is rejected by the kernel. */
/** @caps (!io !exec) */
export function xalStFinishDecreases(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("recursive-decreases-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("recursive-decreases-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const bpath = al_at(st, 1n);
    const dcnt = al_at(st, 2n);
    const lcnt = al_at(st, 3n);
    const hasTerm = al_at(st, 4n);
    const hasSum = al_at(st, 5n);
    const hasDbl = al_at(st, 6n);
    const hasFact = al_at(st, 7n);
    const noSorrySrc = al_at(st, 8n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "decreases", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const bex = xalStGetLeanRes(leanBin, tmpDir, resMap, "decreases_invalid", bpath, usePre);
    const brc = nth(0n, bex);
    const buggyRejected = al_bool((!(brc === 0n)));
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(hasTerm)
            ? (
              al_truthy(hasSum)
                ? (
                  al_truthy(hasDbl)
                    ? (
                      al_truthy(hasFact)
                        ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? buggyRejected : null) : null)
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
    return xalStReport("recursive-decreases-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 theorems=3 buggy_rejected=t defuns=" + String(dcnt) + " lean_lines=" + String(lcnt))
        : ("rc=" + String(rc) + " brc=" + String(brc) + " term=" + (al_truthy(hasTerm) ? "t" : "nil") + " sum=" + (al_truthy(hasSum) ? "t" : "nil") + " dbl=" + (al_truthy(hasDbl) ? "t" : "nil") + " fact=" + (al_truthy(hasFact) ? "t" : "nil") + " no_sorry=" + (al_truthy(noSorrySrc) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the hardening self-test rejecting unsafe contracts/vectors/shadowing/collisions and proving hygiene positives. */
/** @caps !fs */
export function xalStPrepHardening(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const rejectSrcs = [
      "(defun bad-ens (x) (ensures (= result x)) x)",
      "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))",
      "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))",
      "(def bad-req-untyped (x) (requires (> x 0)) x)",
      "(def bad-bool-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)",
      "(def bad-bool-eqt ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))",
      "(def bad-bool-eqt2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-g ((x bool)) -> i64 (bad-bool-eqt2 x))",
      "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))",
      "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))",
      "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))",
      "(def bad-bool-and ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))",
      "(def bad-bool-or ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))",
      "(struct bcfg (flag bool)) (def bad-bool-structeq ((a bcfg) (b bcfg)) -> bool (ensures (not result)) (equal a b))",
      "(def need-pos ((x i64)) -> i64 (requires (and (>= x 0) (< x 100))) (ensures (>= result 1)) (+ x 1)) (def bad-untyped-caller () (need-pos -5))",
      "(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))",
      "(def mod0 ((x i64)) -> i64 (mod x 0))",
      "(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))",
      "(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))",
      "(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))",
      "(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))",
      "(def bad-compare ((s str)) -> str (ensures (= result s)) s)",
      "(def bad-order ((s str)) -> str (requires (<= s s)) s)",
      "(def bad-measure ((s str)) -> str (decreases s) s)",
      "(data bad-data (cons (a i64) (b i64)))",
      "(def bad-truth (t) t)",
      "(def bad-default () (cond (else 0)))",
      "(def + ((x i64) (y i64)) -> i64 x)",
      "(def local-call (+ x) (+ x 1))",
      "(def local-let (x) (let ((+ x)) (+ x 1)))",
      "(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))",
      "(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))",
      "(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))",
      "(defstruct My-Pt (x i64)) (defstruct My_Pt (y i64))",
      "(data Option (NoneV) (SomeV (x i64))) (data Option-Val (Ov))",
      "(data Foo (Var-A)) (data Bar (Var_A))",
      "(defun my-fn (x) x) (defun my_fn (y) y)",
      "(defun dup-p (a-b a_b) (+ a-b a_b))",
      "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))",
      "(defun match-san-dup (e) (match e ((cons a-b a_b) a-b) (_ 0)))",
      "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))",
      "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))",
      "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))",
      "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))",
      "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))",
      "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))",
      "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))",
      "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))",
      "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))",
      "(def bad-iv-list () (i64-vec-from-list '(-9223372036854775809)))",
      "(def bad-iv-quoted () (i64-vec-from-list '((+ 1 2))))",
      "(def bad-i32-quoted () -> i64 (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '((+ 1 2)))))",
      "(def bad-u8-quoted () -> i64 (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '((+ 1 2)))))",
      "(def bad-f32-quoted () -> i64 (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '((+ 1 2)))))",
      "(def bad-i32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (i32-vec-len (i32-vec-from-list '(x))))",
      "(def bad-u8-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (u8-vec-len (u8-vec-from-list '(x))))",
      "(def bad-f32-qsym ((x i64)) -> i64 (requires (and (>= x 0) (< x 10))) (ensures (= result 1)) (f32-vec-len (f32-vec-from-list '(x))))",
      "(def proc-wait ((x i64)) -> i64 x) (def use-pw () -> i64 (proc-wait 1))",
      "(def use-pr ((h i64)) (proc-read-line h))",
      "(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))",
      "(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))",
      "(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))",
      "(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))",
      "(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))",
      "(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))",
      "(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))",
      "(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))",
      "(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))",
      "(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))",
      "(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))",
      "(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))",
      "(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))",
      "(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))",
      "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))",
      "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))",
      "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))",
      "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))",
      "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
      "(def bad-parlet1b ((v i32-vec) (w i32-vec)) -> i64 (let ((v w) (m (i32-vec-len v))) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
      "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))",
      "(def bad-parlet2b ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (let ((i 0)) (if (< i m) (i32-vec-ref v i) 0))))",
      "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))",
      "(def bad-parlet1-par ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (par-let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))",
      "(def bad-parlet-typed ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x str) n)) 0))",
      "(def bad-parlet-unknown ((n i64)) -> i64 (ensures (= result 0)) (par-let (((x BogusTy) n)) 0))",
      "(def bad-parlet-dup ((n i64)) -> i64 (par-let ((x 1) (x 2)) x))",
      "(def bad-let-dup ((n i64)) -> i64 (let ((x 1) (x 2)) x))",
      "(def bad-parlet-bogus-untyped () (par-let (((x BogusTy) 123)) (+ x 1)))",
      "(def bad-parlet-bang-i64 ((n i64)) -> i64 (par-let (((x !i64) n)) x))",
      "(def bad-parlet-bang-i64-c ((n i64)) -> i64 (ensures (= result 1)) (par-let (((y !i64) 1)) y))",
      "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))",
      "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-t2 ((x Opt4)) -> i64 (match x ((or None4 t) 1) ((Some4 v) v)))",
      "(data Opt5 (None5) (Some5 (v i64))) (def bad-or-else ((x Opt5)) -> i64 (match x ((or None5 else) 1)))",
      "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))",
      "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))",
      "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((x 1)) (match v ((Wr8c (or (A8 x) (B8 y))) x) (_ 1))))",
      "(def bad-or-empty (p) (match p ((cons (or) y) y) (_ 0)))"
    ];
    const allRej = xalStAllRejectedP(rejectSrcs);
    const rejCnt = xalProperListLen(rejectSrcs);
    const goodSrc = ("(data Option (NoneV) (SomeV (x i64)))\n" + "(def unwrap-or ((o Option) (d i64)) -> i64\n" + "  (match o (NoneV d) ((SomeV v) v)))\n" + "(def nonrec-inc ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (ensures (>= result 1))\n" + "  (+ n 1))\n" + "(def call-nonrec ((x i64)) -> i64\n" + "  (if (>= x 0) (nonrec-inc x) 0))\n" + "(def mb ((x i64)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (match (< x 1) (nil 0) (t 1)))\n" + "(def mb-aval (b)\n" + "  (match b (t 1) (_ 0)))\n" + "(def match-or ((x i64)) -> i64\n" + "  (ensures (or (= result 10) (= result 0)))\n" + "  (match x ((or 1 2) 10) (_ 0)))\n" + "(def match-or-nested (p)\n" + "  (match p ((cons (or 1 2) y) y) (_ 0)))\n" + "(def hy-temp ((__xal_m i64)) -> i64\n" + "  (match __xal_m (1 (+ __xal_m 10)) (_ __xal_m)))\n" + "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n" + "(def cond-else ((else bool)) -> i64\n" + "  (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n" + "(data WrapE (WrapElse (item i64)))\n" + "(def else-pat ((w WrapE)) -> i64\n" + "  (let ((else 1)) (match w ((WrapElse else) else))))\n" + "(def else-pat-id ((n i64)) -> i64\n" + "  (ensures (= result n)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n" + "(def else-top ((n i64)) -> i64\n" + "  (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n" + "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n" + "(data Wr10 (Wr10c (w W10)))\n" + "(def or-nested-bind ((v Wr10)) -> i64\n" + "  (let ((x 1)) (match v ((Wr10c (or (A10 x) (B10 x))) x) (_ 0))))\n" + "(def or-direct-bind ((w W10)) -> i64\n" + "  (let ((x 1)) (match w ((or (A10 x) (B10 x)) x) (C10 0))))\n" + "(def guarded-or-disjoint ((e W10)) -> i64\n" + "  (match e ((or (A10 x) (B10 x)) :when (> x 0) x) (_ 0)))\n" + "(def hy-local ((x-y i64)) -> i64\n" + "  (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n" + "(def hy-contract ((a-b i64)) -> i64\n" + "  (ensures (let ((a_b 16)) (= result a-b))) a-b)\n" + "(def f-kw ((noncomputable i64) (exists i64) (forall i64)) -> i64\n" + "  (ensures (= result (+ noncomputable (+ exists forall))))\n" + "  (+ noncomputable (+ exists forall)))\n" + "(def res-inc ((result i64)) -> i64\n" + "  (requires (>= result 0))\n" + "  (ensures (>= result 1))\n" + "  (+ result 1))\n" + "(def proc-item ((x i64)) -> i64\n" + "  (requires (>= x 0))\n" + "  (ensures (>= result 1))\n" + "  (+ x 1))\n" + "(def call-proc-item ((x i64)) -> i64\n" + "  (if (>= x 0) (proc-item x) 1))\n" + "(def ok-i32-quoted () -> i64\n" + "  (ensures (= result 3)) (i32-vec-len (i32-vec-from-list '(1 2 3))))\n" + "(def ok-u8-quoted () -> i64\n" + "  (ensures (= result 2)) (u8-vec-len (u8-vec-from-list '(7 255))))\n");
    const pres = xalParseLisp(goodSrc);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "HardTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/hardening.lean");
        const hasOpt = xalStrContainsP(leanCode, "inductive OptionVal");
        const hasBoolTrue = xalStrContainsP(leanCode, "| true => 1");
        const hasResBinder = xalStrContainsP(leanCode, "let __xal_result := res_inc_typed __xal_var_result");
        const extraChecks = ("\n-- Hardening F1/F2/F5/F6/F7 + W4 checks\n" + "theorem st_neg_vec_ref : HardTest.aVecRef (.vec [.int 10, .int 20]) (.int (-1)) = .int 20 ∧ HardTest.aVecRef (.vec [.int 10]) (.int (-2)) = .nil := by decide\n" + "theorem st_mb_true : HardTest.mb_typed 0 = 1 ∧ HardTest.mb_typed 5 = 0 := by decide\n" + "theorem st_mb_aval_strict : HardTest.mb_aval (.int 5) = .int 0 ∧ HardTest.mb_aval HardTest.aTrue = .int 1 := by decide\n" + "theorem st_match_or : HardTest.match_or_typed 1 = 10 ∧ HardTest.match_or_typed 2 = 10 ∧ HardTest.match_or_typed 3 = 0 ∧ HardTest.match_or (.int 2) = .int 10 ∧ HardTest.match_or (.int 3) = .int 0 := by decide\n" + "theorem st_match_or_nested : HardTest.match_or_nested (.pair (.int 2) (.int 42)) = .int 42 ∧ HardTest.match_or_nested (.pair (.int 9) (.int 42)) = .int 0 := by decide\n" + "theorem st_hy_temp : HardTest.hy_temp_typed 1 = 11 ∧ HardTest.hy_temp (.int 1) = .int 11 := by decide\n" + "theorem st_hy_local : HardTest.hy_local_typed 7 = 7 ∧ HardTest.hy_local (.int 7) = .int 7 ∧ HardTest.hy_local_int 7 = 7 := by decide\n" + "#print axioms HardTest.hy_contract_spec\n" + "#print axioms HardTest.string_identity_spec\n" + "theorem st_cond_else : HardTest.cond_else_typed false = 0 ∧ HardTest.cond_else .nil = .int 0 := by decide\n" + "theorem st_else_pat : HardTest.else_pat_typed (.wrapelse 99) = 99 ∧ HardTest.else_pat (.vec [.err \"__data_5:wrape:wrapelse\", .int 99]) = .int 99 := by decide\n" + "#print axioms HardTest.else_pat_id_spec\n" + "#print axioms HardTest.else_top_spec\n" + "theorem st_or_nested_bind : HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:a10\", .int 5]]) = .int 5 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:b10\", .int 6]]) = .int 6 ∧ HardTest.or_nested_bind (.vec [.err \"__data_4:wr10:wr10c\", .vec [.err \"__data_3:w10:c10\"]]) = .int 0 := by decide\n" + "theorem st_or_direct_bind : HardTest.or_direct_bind_typed (.a10 5) = 5 ∧ HardTest.or_direct_bind_typed (.b10 6) = 6 ∧ HardTest.or_direct_bind_typed .c10 = 0 := by decide\n" + "theorem st_guarded_or_disjoint : HardTest.guarded_or_disjoint_typed (.a10 5) = 5 ∧ HardTest.guarded_or_disjoint_typed (.b10 (-2)) = 0 ∧ HardTest.guarded_or_disjoint_typed (.b10 3) = 3 := by decide\n" + "#print axioms HardTest.cond_else_spec\n" + "#print axioms HardTest.nonrec_inc_spec\n" + "#print axioms HardTest.mb_spec\n" + "#print axioms HardTest.match_or_spec\n" + "#print axioms HardTest.f_kw_spec\n" + "#print axioms HardTest.res_inc_spec\n" + "#print axioms HardTest.proc_item_spec\n" + "#print axioms HardTest.ok_i32_quoted_spec\n" + "#print axioms HardTest.ok_u8_quoted_spec\n" + "theorem st_proc_item : HardTest.call_proc_item_typed 4 = 5 ∧ HardTest.call_proc_item_typed (-3) = 1 := by decide\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [
          sym("run"),
          [["hardening", lpath]],
          [lpath, dcnt, allRej, rejCnt, hasOpt, hasBoolTrue, hasResBinder, noSorrySrc]
        ];
      }
    }
  }
}

/** Evaluates negative rejections and live Lean kernel proofs for the F1–F7/W4 hardening suite. */
/** @caps (!io !exec) */
export function xalStFinishHardening(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("hardening-f1-f7-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("hardening-f1-f7-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const allRej = al_at(st, 2n);
    const rejCnt = al_at(st, 3n);
    const hasOpt = al_at(st, 4n);
    const hasBoolTrue = al_at(st, 5n);
    const hasResBinder = al_at(st, 6n);
    const noSorrySrc = al_at(st, 7n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "hardening", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = (
      al_truthy(allRej)
        ? (
          (rc === 0n)
            ? (
              al_truthy(hasOpt)
                ? (
                  al_truthy(hasBoolTrue)
                    ? (al_truthy(hasResBinder) ? (al_truthy(noSorrySrc) ? noSorryAx : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xalStReport("hardening-f1-f7-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 rejected=" + String(rejCnt) + " defuns=" + String(dcnt))
        : ("rc=" + String(rc) + " rej=" + (al_truthy(allRej) ? "t" : "nil") + " opt=" + (al_truthy(hasOpt) ? "t" : "nil") + " btrue=" + (al_truthy(hasBoolTrue) ? "t" : "nil") + " resb=" + (al_truthy(hasResBinder) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Prepares the Sprint 2–4 parity self-test covering modules, capabilities, generics, `:when` guards, and packed vectors. */
/** @caps !fs */
export function xalStPrepSprint234(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const rejectSrcs = [
      "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)",
      "(def bad-dyn-caller ((x i64)) -> i64 (dyn-eff x)) (def dyn-eff ((x i64)) -> i64 !dyn (print x) x)",
      "(def bad-pure ((x i64)) -> i64 !pure x)",
      "(def bad-cap ((x i64)) -> i64 !bogus x)",
      "(def bad-mix ((x i64)) -> i64 (!pure !io) x)",
      "(def bad-when ((x i64)) -> i64 (match x (_ :when (> x 0)) (_ 0)))",
      "(def bad-dup-when ((p)) (match p ((cons x x) :when (> x 0) x) (_ 0)))",
      "(module ../evil (defun f (x) x))",
      "(module a (export ghost) (defun x () 1))",
      "(module a (import a) (defun x () 1))",
      "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))",
      "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))",
      "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))",
      "(module a (export f) (defun f () 1)) (def g () (a/f))",
      "(def bad-i32-oob ((v !i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 99))",
      "(def bad-u8-oob ((v !u8-vec)) -> i64 (u8-vec-ref v 0))",
      "(def bad-i32-add ((a !i32-vec) (b !i32-vec)) -> !i32-vec (i32-vec-add a b))",
      "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))",
      "(def bad-u8-find ((v !u8-vec)) -> i64 (u8-vec-find v 65 -1))",
      "(def eff (x) !io (print x)) (def leak-fn () eff)",
      "(def leak-bi () sys-exec)",
      "(def eff (x) !io (print x)) (def leak-let () (let ((eff 1)) eff) eff)",
      "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))",
      "(def eff (x) !io (print x)) (def leak-par2 () (par-let ((eff 1) (y eff)) y))",
      "(def bad-fut () (future 1))",
      "(def bad-frc (h) (force h))",
      "(def bad-futp (x) (futurep x))",
      "(def bad-pmv (f v) (pmap-vec f v))",
      "(def bad-pfold (f c i xs) (pfold f c i xs))",
      "(def leak-frc () force)",
      "(def leak-pmv () pmap-vec)"
    ];
    const allRej = xalStAllRejectedP(rejectSrcs);
    const rejCnt = xalProperListLen(rejectSrcs);
    const pureErrOk = (() => {
      const p1 = xalParseLisp("(def bad-pure ((x i64)) -> i64 !pure x)");
      const p2 = xalParseLisp("(def bad-mix ((x i64)) -> i64 (!pure !io) x)");
      return (
        al_truthy(head(p1))
          ? (
            al_truthy(head(p2))
              ? (() => {
                const [ok1, msg1, _dc1, _lc1] = xalTranslateProgram(tail(p1), "RejPure");
                const [ok2, msg2, _dc2, _lc2] = xalTranslateProgram(tail(p2), "RejMix");
                return (
                  (ok1 === null)
                    ? (
                      (ok2 === null)
                        ? (
                          al_truthy(xalStrContainsP(msg1, "!pure is removed"))
                            ? xalStrContainsP(msg2, "!pure is removed")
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
      );
    })();
    const valLeakOk = (() => {
      const p1 = xalParseLisp("(def eff (x) !io (print x)) (def leak-fn () eff)");
      const p2 = xalParseLisp("(def leak-bi () sys-exec)");
      const p3 = xalParseLisp(("(def eff (x) !io (print x))" + " (def ok-q () 'eff)" + " (def ok-vl () (__xa_vec_lit eff sys-exec))" + " (def ok-c (k) (case k (eff 1) (sys-exec 2) (else 0)))" + " (def ok-p (sys-exec) sys-exec)" + " (def ok-l () (let ((eff 1)) eff))" + " (def ok-ls () (let* ((eff 1) (y eff)) y))" + " (def ok-b () (bind (eff) (values 1) eff))" + " (def ok-m (v) (match v ((cons eff _) eff) (_ 0)))"));
      return (
        al_truthy(head(p1))
          ? (
            al_truthy(head(p2))
              ? (
                al_truthy(head(p3))
                  ? (() => {
                    const r1 = xalVerifyPurityLoop(tail(p1));
                    const r2 = xalVerifyPurityLoop(tail(p2));
                    const r3 = xalVerifyPurityLoop(tail(p3));
                    return (
                      (head(r1) === null)
                        ? (
                          (head(r2) === null)
                            ? (
                              (!(head(r3) === null))
                                ? (
                                  al_truthy(xalStrContainsP(tail(r1), "effectful op/function cannot be used as value"))
                                    ? xalStrContainsP(tail(r2), "effectful op/function cannot be used as value")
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
    })();
    const goodSrc = ("(module math\n" + "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n" + "  (struct (Box a) (val a))\n" + "  (def add-pos ((a i64 (> a 0)) (b i64 (> b 0))) -> (i64 (> result 0))\n" + "    (+ a b))\n" + "  (def box-id ((b (Box i64))) -> (Box i64)\n" + "    (make-Box (Box-val b)))\n" + "  (law add-zero (x) (+ x 0) x)\n" + "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n" + "(module app\n" + "  (import math :as m :only (add-pos))\n" + "  (export bumped)\n" + "  (def bumped ((x i64 (> x 0))) -> (i64 (>= result 2))\n" + "    (m/add-pos x 1)))\n" + "(import math)\n" + "(import app :only (bumped))\n" + "(def io-logger ((msg str)) -> i64 (!io !fs-ro)\n" + "  (print msg)\n" + "  0)\n" + "(def dyn-wrapper ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" + "  (match o\n" + "    (None d)\n" + "    ((Some n) :when (> n 0) n)\n" + "    ((Some _) 0)))\n" + "(def nested-res ((flag bool) (x i64)) -> (Option (Box i64))\n" + "  (if flag (Some (make-Box x)) (None)))\n" + "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n" + "  (match x\n" + "    (v :when (> v 10) (* v 2))\n" + "    (v :when (> v 0) v)\n" + "    (_ 0)))\n" + "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n" + "  (match x\n" + "    ((or 1 2) :when (> x 0) (+ x 10))\n" + "    (_ 1)))\n" + "(def arena-uniq-demo ((xs !i64-vec) (ys !i32-vec) (zs !u8-vec)) -> (i64 (>= result 0))\n" + "  (requires (= (i64-vec-len xs) 2) (> (i64-vec-ref xs 0) 0) (> (i64-vec-ref xs 1) 0))\n" + "  (with-arena\n" + "    (let* ((a (i64-vec-ref xs 0))\n" + "           (b (i64-vec-ref xs 1))\n" + "           (d (+ (i32-vec-len ys) (u8-vec-len zs))))\n" + "      (+ (+ a b) d))))\n" + "(def str-len-ok ((s str)) -> (i64 (>= result 0)) (len s))\n" + "(def box-str-len ((b (Box str))) -> (i64 (>= result 0))\n" + "  (str-len-ok (Box-val b)))\n" + "(def packed-aval-smoke (dummy)\n" + "  (let* ((fv0 (f32-vec-make 2 3))\n" + "         (fv1 (f32-vec-set fv0 1 4))\n" + "         (iv0 (i32-vec-make 2 10))\n" + "         (iv1 (i32-vec-add iv0 (i32-vec-from-list (list 5 7))))\n" + "         (uv0 (u8-vec-from-list (list 10 65 20 65))))\n" + "    (list (f32-vec-len fv1) (i32-vec-sum iv1) (u8-vec-find uv0 65 0) (u8-vec-sum uv0))))\n" + "(def uniq-aval-smoke ((xs !vec) (m !map) (f !f32-vec) (i !i32-vec) (u !u8-vec) (iv !i64-vec) (fv !f64-vec))\n" + "  (with-arena\n" + "    (list (vecp xs) (mapp m) (f32-vecp f) (i32-vecp i) (u8-vecp u) (i64-vecp iv) (f64-vecp fv) (len fv))))\n" + "(def f64v-len-nn ((fv f64-vec)) -> i64\n" + "  (ensures (>= result 0))\n" + "  (len fv))\n" + "(def caller-bumped ((n i64 (> n 0))) -> (i64 (>= result 2))\n" + "  (bumped n))\n" + "(struct Point (x i64) (y i64))\n" + "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0))\n" + "  (make-Point x 0))\n" + "(def list-ne ((xs list)) -> (list (not (null result)))\n" + "  (requires (not (null xs)))\n" + "  xs)\n" + "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n" + "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n" + "  (ensures (= result (i32-vec-len a)))\n" + "  (i32-vec-len (i32-vec-add a b)))\n" + "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n" + "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n" + "  (u8-vec-find v 65 s))\n" + "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n" + "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n" + "  (ensures (= result (f32-vec-len a)))\n" + "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n" + "(def req-pos ((x i64)) -> i64\n" + "  (requires (> x 0))\n" + "  (ensures (>= result 2))\n" + "  (+ x 1))\n" + "(def use-req-let ((a i64) (b i64)) -> i64\n" + "  (requires (and (> a 0) (> b 0)))\n" + "  (ensures (>= result 4))\n" + "  (let ((p (req-pos a)) (q (req-pos b)))\n" + "    (+ p q)))\n" + "(def use-req-contract ((a i64)) -> i64\n" + "  (ensures (= result (if (> a 0) (req-pos a) 1)))\n" + "  (if (> a 0) (req-pos a) 1))\n" + "(def par-let-shadow ((x i64) (y i64)) -> i64\n" + "  (ensures (= result (+ (+ x 10) (+ x y))))\n" + "  (par-let (((x i64) (+ x 10))\n" + "            (y (+ x y)))\n" + "    (+ x y)))\n" + "(def par-let-aval (x)\n" + "  (par-let ((x 10) (y x))\n" + "    (list x y)))\n");
    const pres = xalParseLisp(goodSrc);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "Sprint234Test", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/sprint234.lean");
        const skippedIo = al_bool((!(al_truthy(xalStrContainsP(leanCode, "io_logger")))));
        const skippedDyn = al_bool((!(al_truthy(xalStrContainsP(leanCode, "dyn_wrapper")))));
        const hasGenOpt = xalStrContainsP(leanCode, "inductive MathOption (a : Type)");
        const hasGenRes = xalStrContainsP(leanCode, "inductive MathResult (o : Type) (e : Type)");
        const hasGenBox = xalStrContainsP(leanCode, "structure MathBox (a : Type)");
        const hasAddSpec = xalStrContainsP(leanCode, "theorem math_add_pos_spec");
        const hasBumpSpec = xalStrContainsP(leanCode, "theorem app_bumped_spec");
        const hasOptSpec = xalStrContainsP(leanCode, "theorem opt_positive_or_spec");
        const hasWhenSpec = xalStrContainsP(leanCode, "theorem when_fallthrough_spec");
        const hasArenaSpec = xalStrContainsP(leanCode, "theorem arena_uniq_demo_spec");
        const extraChecks = ("\n-- Sprint 2-4 Parity Lean 4 Kernel Verification\n" + "#print axioms Sprint234Test.math_add_pos_spec\n" + "#print axioms Sprint234Test.app_bumped_spec\n" + "#print axioms Sprint234Test.caller_bumped_spec\n" + "#print axioms Sprint234Test.opt_positive_or_spec\n" + "#print axioms Sprint234Test.when_fallthrough_spec\n" + "#print axioms Sprint234Test.when_or_test_spec\n" + "#print axioms Sprint234Test.arena_uniq_demo_spec\n" + "#print axioms Sprint234Test.box_str_len_spec\n" + "#print axioms Sprint234Test.pt_pos_spec\n" + "#print axioms Sprint234Test.list_ne_spec\n" + "#print axioms Sprint234Test.i32_safe_add_len_spec\n" + "#print axioms Sprint234Test.f32_safe_add_len_spec\n" + "#print axioms Sprint234Test.req_pos_spec\n" + "#print axioms Sprint234Test.use_req_let_spec\n" + "#print axioms Sprint234Test.use_req_contract_spec\n" + "#print axioms Sprint234Test.par_let_shadow_spec\n" + "#print axioms Sprint234Test.law_math_add_zero\n" + "theorem st_nested_res : Sprint234Test.nested_res_typed true 42 = .math_some ⟨42⟩ ∧ Sprint234Test.nested_res_typed false 42 = .math_none := by decide\n" + "theorem st_when_fall : Sprint234Test.when_fallthrough_typed 12 = 24 ∧ Sprint234Test.when_fallthrough_typed 5 = 5 ∧ Sprint234Test.when_fallthrough_typed (-3) = 0 := by decide\n" + "theorem st_when_or : Sprint234Test.when_or_test_typed 2 = 12 ∧ Sprint234Test.when_or_test_typed 9 = 1 := by decide\n" + "theorem st_packed_smoke : Sprint234Test.packed_aval_smoke .nil = Sprint234Test.aList [.int 2, .int 32, .int 1, .int 160] := by decide\n" + "theorem st_box_str : Sprint234Test.box_str_len_typed ⟨\"abcd\"⟩ = 4 := by decide\n" + "theorem st_par_let_shadow : Sprint234Test.par_let_shadow_typed 5 3 = 23 ∧ Sprint234Test.par_let_shadow_int 5 3 = 23 := by decide\n" + "theorem st_par_let_aval : Sprint234Test.par_let_aval (.int 5) = Sprint234Test.aList [.int 10, .int 5] := by decide\n" + "#print axioms st_nested_res\n" + "#print axioms st_when_fall\n" + "#print axioms st_when_or\n" + "#print axioms st_packed_smoke\n" + "#print axioms st_box_str\n" + "#print axioms st_par_let_shadow\n" + "#print axioms st_par_let_aval\n");
        const fullLean = (leanCode + extraChecks);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [
          sym("run"),
          [["sprint234", lpath]],
          [
            lpath,
            dcnt,
            lcnt,
            rejCnt,
            allRej,
            pureErrOk,
            valLeakOk,
            skippedIo,
            skippedDyn,
            hasGenOpt,
            hasGenRes,
            hasGenBox,
            hasAddSpec,
            hasBumpSpec,
            hasOptSpec,
            hasWhenSpec,
            hasArenaSpec,
            noSorrySrc
          ]
        ];
      }
    }
  }
}

/** Evaluates rejections, capability skipping, generic ADT emission, and zero-warning Lean proofs for Sprint 2–4 parity. */
/** @caps (!io !exec) */
export function xalStFinishSprint234(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("sprint234-parity-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("sprint234-parity-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const lpath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const lcnt = al_at(st, 2n);
    const rejCnt = al_at(st, 3n);
    const allRej = al_at(st, 4n);
    const pureErrOk = al_at(st, 5n);
    const valLeakOk = al_at(st, 6n);
    const skippedIo = al_at(st, 7n);
    const skippedDyn = al_at(st, 8n);
    const hasGenOpt = al_at(st, 9n);
    const hasGenRes = al_at(st, 10n);
    const hasGenBox = al_at(st, 11n);
    const hasAddSpec = al_at(st, 12n);
    const hasBumpSpec = al_at(st, 13n);
    const hasOptSpec = al_at(st, 14n);
    const hasWhenSpec = al_at(st, 15n);
    const hasArenaSpec = al_at(st, 16n);
    const noSorrySrc = al_at(st, 17n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "sprint234", lpath, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const pass = (
      al_truthy(allRej)
        ? (
          al_truthy(pureErrOk)
            ? (
              al_truthy(valLeakOk)
                ? (
                  (rc === 0n)
                    ? (
                      al_truthy(skippedIo)
                        ? (
                          al_truthy(skippedDyn)
                            ? (
                              al_truthy(hasGenOpt)
                                ? (
                                  al_truthy(hasGenRes)
                                    ? (
                                      al_truthy(hasGenBox)
                                        ? (
                                          al_truthy(hasAddSpec)
                                            ? (
                                              al_truthy(hasBumpSpec)
                                                ? (
                                                  al_truthy(hasOptSpec)
                                                    ? (
                                                      al_truthy(hasWhenSpec)
                                                        ? (
                                                          al_truthy(hasArenaSpec)
                                                            ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? noWarn : null) : null)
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
    return xalStReport("sprint234-parity-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 warns=0 rejected=" + String(rejCnt) + " defuns=" + String(dcnt) + " lean_lines=" + String(lcnt))
        : ("rc=" + String(rc) + " rej=" + (al_truthy(allRej) ? "t" : "nil") + " pure_err=" + (al_truthy(pureErrOk) ? "t" : "nil") + " val_leak=" + (al_truthy(valLeakOk) ? "t" : "nil") + " skip_io=" + (al_truthy(skippedIo) ? "t" : "nil") + " skip_dyn=" + (al_truthy(skippedDyn) ? "t" : "nil") + " gen_opt=" + (al_truthy(hasGenOpt) ? "t" : "nil") + " gen_res=" + (al_truthy(hasGenRes) ? "t" : "nil") + " gen_box=" + (al_truthy(hasGenBox) ? "t" : "nil") + " add_spec=" + (al_truthy(hasAddSpec) ? "t" : "nil") + " bump_spec=" + (al_truthy(hasBumpSpec) ? "t" : "nil") + " opt_spec=" + (al_truthy(hasOptSpec) ? "t" : "nil") + " when_spec=" + (al_truthy(hasWhenSpec) ? "t" : "nil") + " arena_spec=" + (al_truthy(hasArenaSpec) ? "t" : "nil") + " no_warn=" + (al_truthy(noWarn) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/**
 * Model-fidelity regression: every expected value below was observed from the COMPILED runtime
 * (build/alien --run), then proven here by the kernel. The negative file asserts the OLD wrong model
 * values; the kernel must reject every one of them (and the opaque non-UTF-8 sub result).
 * Returns Lean kernel theorems pinning runtime-observed `sym`, `int`, `str`, UTF-8 `sub`, and compound map-key semantics.
 */
export function xalStFidPosChecks(): unknown {
  return ("\n-- Model-fidelity theorems (values observed from the compiled runtime)\n" + "theorem st_fid_sym_fold : FidTest.aSym (.str \"Hello World\") = .sym \"hello world\" ∧ FidTest.aEqual (FidTest.aSym (.str \"ABC\")) (.sym \"abc\") = FidTest.aTrue ∧ FidTest.aSymToStr (FidTest.aSym (.str \"ABC\")) = .str \"abc\" ∧ FidTest.aStrToSym (.str \"Zz@[`{\") = .sym \"zz@[`{\" ∧ FidTest.aSym (.str \"\\u00c9\") = .sym \"\\u00c9\" ∧ FidTest.aSymToStr .nil = .str \"nil\" ∧ FidTest.aSymToStr FidTest.aTrue = .str \"t\" := by decide +kernel\n" + "theorem st_fid_int_parse : FidTest.aInt (.str \"abc\") = .int 0 ∧ FidTest.aInt (.str \"\") = .int 0 ∧ FidTest.aInt (.str \"12abc\") = .int 12 ∧ FidTest.aInt (.str \" 12\") = .int 12 ∧ FidTest.aInt (.str \"-\") = .int 0 ∧ FidTest.aInt (.str \"1.5\") = .int 1 ∧ FidTest.aInt (.str \"+5\") = .int 5 ∧ FidTest.aInt (.str \"1e3\") = .int 1 ∧ FidTest.aInt (.str \"-007\") = .int (-7) ∧ FidTest.aInt (.str \"\\t\\n\\r  9\") = .int 9 ∧ FidTest.aInt (.str \"\\x0b5\") = .int 0 ∧ FidTest.aInt (.str \"- 5\") = .int 0 ∧ FidTest.aInt (.str \"--5\") = .int 0 ∧ FidTest.aInt (.str \"5-\") = .int 5 ∧ FidTest.aInt (.str \"99999999999999999999999\") = .int 99999999999999999999999 ∧ FidTest.aInt (.str \"-99999999999999999999999\") = .int (-99999999999999999999999) ∧ FidTest.aInt (.str \"0x10\") = .int 0 := by decide\n" + "theorem st_fid_str_print : FidTest.aStr (FidTest.aList [.int 1, .int 2]) = .str \"(1 2)\" ∧ FidTest.aStr (.pair (.int 1) (.int 2)) = .str \"(1 . 2)\" ∧ FidTest.aStr (.pair (.int 1) (.pair (.int 2) (.int 3))) = .str \"(1 2 . 3)\" ∧ FidTest.aStr (FidTest.aList [.int 1, FidTest.aList [.int 2, .int 3], .nil]) = .str \"(1 (2 3) nil)\" ∧ FidTest.aStr (FidTest.aList [.str \"a\\nb\\\"c\\\\\", .sym \"q\", .int (-5)]) = .str \"(\\\"a\\\\nb\\\\\\\"c\\\\\\\\\\\" q -5)\" ∧ FidTest.aStr (.vec [.int 1, .str \"a\", .sym \"b\", .vec []]) = .str \"#(1 \\\"a\\\" b #())\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .sym \"a\"]) = .str \"'a\" ∧ FidTest.aStr (FidTest.aList [.sym \"quote\", .int 1, .int 2]) = .str \"(quote 1 2)\" ∧ FidTest.aStr (.map []) = .str \"#<map:0>\" ∧ FidTest.aStr (FidTest.aI64VecMake (.int 3) (.int 0)) = .str \"#<i64-vec:3>\" ∧ FidTest.aStr (FidTest.aList [FidTest.aTrue, .nil, .int 100000000000000000000]) = .str \"(t nil 100000000000000000000)\" ∧ FidTest.aStr (.str \"raw\") = .str \"raw\" ∧ FidTest.aNumToStr (.int (-12)) = .str \"-12\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "theorem st_fid_sub_valid : FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 3) = .str \"h\\u00e9\" ∧ FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 1) (.int 3) = .str \"\\u00e9\" := by decide\n" + "theorem st_fid_sym_bar : FidTest.aStr (FidTest.aList [.sym \"a b\", .sym \"nil\", .sym \"12\", .sym \"\", .sym \"x|y\", .sym \"plain\"]) = .str \"(|a b| |nil| |12| || |x\\\\|y| plain)\" ∧ FidTest.aStr (FidTest.aList [.sym \"-3\", .sym \"-\", .sym \"#t\", .sym \"a.b\", .sym \"1.5\", .sym \"q)\"]) = .str \"(|-3| - |#t| a.b |1.5| |q)|)\" ∧ FidTest.aStr (.sym \"a b\") = .str \"a b\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "theorem st_fid_sym_float : FidTest.aStr (FidTest.aList [.sym \"1.5\", .sym \"-0.0\", .sym \"1e5\", .sym \"2E-3\", .sym \"+1.25\", .sym \"1.0e+22\", .sym \"1.\", .sym \".5\", .sym \"1e\", .sym \"e5\", .sym \"1e+\", .sym \"1.2.3\", .sym \"0x1f\", .sym \"1/2\", .sym \"inf\", .sym \"nan\"]) = .str \"(|1.5| |-0.0| |1e5| |2E-3| |+1.25| |1.0e+22| 1. .5 1e e5 1e+ 1.2.3 0x1f 1/2 inf nan)\" := by first | decide +kernel | (simp <;> decide +kernel)\n" + "#print axioms st_fid_sym_fold\n" + "#print axioms st_fid_sym_float\n" + "#print axioms st_fid_sym_bar\n" + "#print axioms st_fid_int_parse\n" + "#print axioms st_fid_str_print\n" + "theorem st_fid_map_key_get : FidTest.mkey = .sym \"found\" := by simp [FidTest.mkey]\n" + "theorem st_fid_map_key_len : FidTest.mlen = .int 1 := by simp [FidTest.mlen]\n" + "theorem st_fid_map_key_assoc : FidTest.masc = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.sym \"v\") := by simp [FidTest.masc]\n" + "theorem st_fid_map_key_has : FidTest.mhas = .sym \"yes\" := by simp [FidTest.mhas]\n" + "theorem st_fid_map_key_member : FidTest.mmem = .pair (.map [(.int 3, .int 4), (.int 1, .int 2)]) (.pair (.int 9) .nil) := by simp [FidTest.mmem]\n" + "theorem st_fid_map_key_del : FidTest.mdel = .int 0 := by simp [FidTest.mdel]\n" + "#print axioms st_fid_sub_valid\n" + "#print axioms st_fid_map_key_get\n" + "#print axioms st_fid_map_key_len\n" + "#print axioms st_fid_map_key_assoc\n" + "#print axioms st_fid_map_key_has\n" + "#print axioms st_fid_map_key_member\n" + "#print axioms st_fid_map_key_del\n");
}

/**
 * (The old `neg_f32_neg0_diff` -- aEqual of two f32 vectors = nil -- is intentionally NOT in the table: it needs Float.beq, which the
 * kernel cannot evaluate, so neither it nor its true counterpart can be decided; a negative that cannot be paired with a
 * provable counterpart would be vacuous.)
 * Negative fidelity table: one entry per OLD (wrong) model value.  Each entry is
 *   #(name lhs wrong-rhs right-rhs tactic)
 * and yields two theorems proved/refuted with the SAME tactic: `neg_<name>` (lhs = wrong) which the kernel must REFUSE
 * and `pos_<name>` (lhs = right) which it must ACCEPT.  The pair makes each negative non-vacuous: it can fail only
 * because the statement is false, not because the tactic is too weak for the term.
 * Shared Lean decision tactic used identically on paired positive and negative model-fidelity theorems.
 */
export function xalStFidTacDecide(): unknown {
  return "first | rfl | decide +kernel | (simp <;> decide +kernel)";
}

/** Constructs a paired positive/negative model-fidelity test entry comparing an old wrong value against the true value. */
export function xalStFidEntry(nm: unknown, lhs: unknown, wrong: unknown, right: unknown, tac: unknown): unknown {
  return [nm, lhs, wrong, right, tac, null];
}

/**
 * Entry whose TRUE counterpart is a custom proposition (`posfull`, text after "theorem pos_<name> : ") because the exact
 * right-hand value is not kernel-evaluable (Lean's Float arithmetic is irreducible): the counterpart states the
 * constructor shape instead, which is what refutes the old wrong value.
 */
export function xalStFidEntryShape(nm: unknown, lhs: unknown, wrong: unknown, posfull: unknown, tac: unknown): unknown {
  return [nm, lhs, wrong, null, tac, posfull];
}

/** Table of paired runtime-fidelity assertions proving current semantics and refuting old erroneous model outputs. */
export function xalStFidTable(): unknown {
  const td = xalStFidTacDecide();
  const subOk = "FidTest.aUnmodelled \"non-utf8-sub\" (.pair (.str \"h\\u00e9llo\") (.pair (.int 0) (.int 2)))";
  const subLhs = "FidTest.aSubstring (.str \"h\\u00e9llo\") (.int 0) (.int 2)";
  const mp = "(.map [(.int 3, .int 4), (.int 1, .int 2)])";
  return [
    xalStFidEntry("sym_nofold", "FidTest.aSym (.str \"ABC\")", ".sym \"ABC\"", ".sym \"abc\"", td),
    xalStFidEntry("int_nil", "FidTest.aInt (.str \"abc\")", ".nil", ".int 0", td),
    xalStFidEntry("int_lenient", "FidTest.aInt (.str \"12abc\")", ".nil", ".int 12", td),
    xalStFidEntry("sym_bar_raw", "FidTest.aStr (FidTest.aList [.sym \"a b\"])", ".str \"(a b)\"", ".str \"(|a b|)\"", td),
    xalStFidEntry("str_empty", "FidTest.aStr (FidTest.aList [.int 1, .int 2])", ".str \"\"", ".str \"(1 2)\"", td),
    xalStFidEntry("sub_err", subLhs, ".err \"non-utf8-sub\"", subOk, td),
    xalStFidEntry("sub_str", subLhs, ".str \"h\"", subOk, td),
    xalStFidEntry("symstr_nil", "FidTest.aSymToStr .nil", ".nil", ".str \"nil\"", td),
    xalStFidEntryShape("f32_add_nil", "FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0))", ".nil", "∃ b, FidTest.aAdd (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 1)) (.int 0)) (FidTest.aF32VecRef (FidTest.aF32VecMake (.int 1) (.int 2)) (.int 0)) = FidTest.AVal.float b := ⟨_, rfl⟩", td),
    xalStFidEntry("map_key_get", "FidTest.mkey", ".nil", ".sym \"found\"", "simp [FidTest.mkey]"),
    xalStFidEntry("map_key_len", "FidTest.mlen", ".int 2", ".int 1", "simp [FidTest.mlen]"),
    xalStFidEntry("map_key_assoc", "FidTest.masc", ".nil", (".pair " + mp + " (.sym \"v\")"), "simp [FidTest.masc]"),
    xalStFidEntry("map_key_has", "FidTest.mhas", ".sym \"no\"", ".sym \"yes\"", "simp [FidTest.mhas]"),
    xalStFidEntry("map_key_member", "FidTest.mmem", ".nil", (".pair " + mp + " (.pair (.int 9) .nil)"), "simp [FidTest.mmem]"),
    xalStFidEntry("map_key_del", "FidTest.mdel", ".int 1", ".int 0", "simp [FidTest.mdel]")
  ];
}

/** Renders positive `theorem pos_<name>` lines from a fidelity table to confirm tactics prove the true values. */
export function xalStFidPosLines(tab: unknown): unknown {
  if ((tab === null)) {
    return null;
  } else {
    const e = head(tab);
    return cons(
      (
        (al_at(e, 5n) === null)
          ? ("theorem pos_" + al_at(e, 0n) + " : " + al_at(e, 1n) + " = " + al_at(e, 3n) + " := by " + al_at(e, 4n))
          : ("theorem pos_" + al_at(e, 0n) + " : " + al_at(e, 5n))
      ),
      xalStFidPosLines(tail(tab))
    );
  }
}

/** Renders negative `theorem neg_<name>` lines from a fidelity table that the Lean kernel must refute. */
export function xalStFidNegLines(tab: unknown): unknown {
  if ((tab === null)) {
    return null;
  } else {
    const e = head(tab);
    return cons(
      ("theorem neg_" + al_at(e, 0n) + " : " + al_at(e, 1n) + " = " + al_at(e, 2n) + " := by " + al_at(e, 4n)),
      xalStFidNegLines(tail(tab))
    );
  }
}

/** Counts newline bytes in a string prefix to compute exact 1-based line numbers for negative theorem files. */
export function xalStCountNl(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  const j = bytesFindByte(s, i, 10n);
  if (((j < 0n) || (j >= n))) {
    return acc;
  } else {
    return xalStCountNl(s, al_wrap((j + 1n)), n, al_wrap((acc + 1n)));
  }
}

/**
 * Line numbers (1-based) of every Lean ": error" diagnostic in `out` ("<file>:<line>:<col>: error: ...").
 * Tests whether a byte is an ASCII decimal digit (`0`..`9`) while parsing Lean diagnostic line numbers.
 */
export function xalStDigitP(c: unknown): unknown {
  return (al_bool((c >= 48n)) && al_bool((c <= 57n)));
}

/** Scans backwards over contiguous ASCII digits to locate the start of a line or column number in Lean diagnostics. */
export function xalStDigitsBack(s: unknown, j: unknown): unknown {
  if (((j >= 0n) && al_truthy(xalStDigitP(al_at(s, j))))) {
    return xalStDigitsBack(s, al_wrap((j - 1n)));
  } else {
    return j;
  }
}

/** Parses every `<file>:<line>:<col>: error` diagnostic in Lean output into a list of 1-based error line numbers. */
export function xalStErrLinesLoop(out: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((al_wrap((i + 7n)) > n)) {
    return reverse(acc);
  } else if (al_equal(al_sub(out, i, al_wrap((i + 7n))), ": error")) {
    const cend = al_wrap((i - 1n));
    const cstart = xalStDigitsBack(out, cend);
    const lend = al_wrap((cstart - 1n));
    const lstart = xalStDigitsBack(out, lend);
    const ok = (
      al_bool((cstart < cend)) &&
      (
        al_bool((cstart >= 0n)) &&
        (
          al_bool((al_at(out, cstart) === 58n)) &&
          (al_bool((lstart < lend)) && (al_bool((lstart >= 0n)) && al_bool((al_at(out, lstart) === 58n))))
        )
      )
    );
    return xalStErrLinesLoop(out, al_wrap((i + 7n)), n, cons((al_truthy(ok) ? al_int(al_sub(out, al_wrap((lstart + 1n)), al_wrap((lend + 1n)))) : -1n), acc));
  } else {
    return xalStErrLinesLoop(out, al_wrap((i + 1n)), n, acc);
  }
}

/** Extracts all 1-based line numbers carrying `: error` diagnostics from Lean kernel output. */
export function xalStErrLines(out: unknown): unknown {
  return xalStErrLinesLoop(out, 0n, al_len(out), null);
}

/** Checks whether every element of `xs` occurs in `ys` (used to verify exact line-set equality on negative tests). */
export function xalStSublistP(xs: unknown, ys: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(member(head(xs), ys))) {
    return xalStSublistP(tail(xs), ys);
  } else {
    return null;
  }
}

/** Builds the consecutive list of expected 1-based line numbers for a block of one-line negative theorems. */
export function xalStSeqLines(start: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else {
    return xalStSeqLines(al_wrap((start + 1n)), al_wrap((n - 1n)), cons(start, acc));
  }
}

/**
 * LOW-3: a negative theorem only counts as REFUTED when Lean reports a refutation-kind error (decide proved the
 * proposition false / rfl failed / simp left an unsolved goal), never an elaboration error (unknown identifier or
 * constructor, parse error, failed instance, ill-typed statement) -- those would "refute" the old value vacuously.
 * Finds the byte offset of the next `: error` marker in Lean output to slice per-diagnostic chunks.
 */
export function xalStNextErr(out: unknown, i: unknown, n: unknown): unknown {
  if ((al_wrap((i + 7n)) > n)) {
    return n;
  } else if (al_equal(al_sub(out, i, al_wrap((i + 7n))), ": error")) {
    return i;
  } else {
    return xalStNextErr(out, al_wrap((i + 1n)), n);
  }
}

/** Reports whether a diagnostic chunk contains any substring from a list of error-pattern markers. */
export function xalStAnyContainsP(hay: unknown, needles: unknown): unknown {
  if ((needles === null)) {
    return null;
  } else if (al_truthy(xalStrContainsP(hay, head(needles)))) {
    return true;
  } else {
    return xalStAnyContainsP(hay, tail(needles));
  }
}

/** Ensures a Lean error is a genuine proof refutation rather than a vacuous parse, name, or type-elaboration failure. */
export function xalStRefutationKindP(chunk: unknown): unknown {
  return (
    (!(al_truthy(xalStAnyContainsP(chunk, [
      "nknown identifier",
      "nknown constant",
      "nknown constructor",
      "nknown namespace",
      "lean.unknown",
      "lean.invalid",
      "nexpected token",
      "failed to synthesize",
      "Invalid dotted",
      "Type mismatch",
      "application type mismatch"
    ]))))
      ? xalStAnyContainsP(chunk, [
        "proved that the proposition",
        "made no progress",
        "unsolved goals",
        "`rfl` failed",
        "rfl' failed",
        "decide` failed",
        "failed to reduce"
      ])
      : null
  );
}

/** Validates that every `: error` diagnostic chunk in Lean output satisfies `xal-st-refutation-kind-p`. */
export function xalStKindsLoop(out: unknown, i: unknown, n: unknown): unknown {
  const j = xalStNextErr(out, i, n);
  if ((j >= n)) {
    return true;
  } else {
    const k = xalStNextErr(out, al_wrap((j + 7n)), n);
    return (
      al_truthy(xalStRefutationKindP(al_sub(out, j, k)))
        ? xalStKindsLoop(out, al_wrap((j + 7n)), n)
        : null
    );
  }
}

/** Verifies that all errors reported on a negative fidelity file are genuine proof refutations. */
export function xalStErrKindsOk(out: unknown): unknown {
  return xalStKindsLoop(out, 0n, al_len(out));
}

/**
 * Prepares and writes the generated negative theorems (one per line, each starting at a known line)
 * and returns (vec neg-path want).
 */
/** @caps !fs */
export function xalStFidPrepNeg(tmpDir: unknown, name: unknown, leanCode: unknown, negLines: unknown): unknown {
  const prefix = (leanCode + "\n-- Old (wrong) model values: the kernel must refuse every one of these\n");
  const base = xalStCountNl(prefix, 0n, al_len(prefix), 0n);
  const negPath = (tmpDir + "/" + name + "_neg.lean");
  const txt = (prefix + xalJoin(negLines, "\n") + "\n");
  const want = xalStSeqLines(al_wrap((base + 1n)), xalProperListLen(negLines), null);
  writeFile(negPath, txt);
  return [negPath, want];
}

/**
 * Evaluates a negative theorem run result `nx` against expected error lines `want`,
 * returning (vec ok detail): ok iff the kernel reports an error on EVERY negative line and on NO other line.
 */
export function xalStFidEvalNeg(nx: unknown, want: unknown): unknown {
  const nout = (nth(1n, nx) + nth(2n, nx));
  const got = xalStErrLines(nout);
  const ok = (
    (!(head(nx) === 0n))
      ? (
        al_truthy(xalStSublistP(want, got))
          ? (al_truthy(xalStSublistP(got, want)) ? xalStErrKindsOk(nout) : null)
          : null
      )
      : null
  );
  return [
    ok,
    (
      al_truthy(ok)
        ? ("refused=" + String(xalProperListLen(want)))
        : ("neg_rc=" + String(head(nx)) + " expected_error_lines=" + String(want) + " got=" + String(got) + " neg_out=" + nout)
    )
  ];
}

/** Prepares the positive and paired-negative Lean files testing runtime-observed `sym`, `int`, `str`, `sub`, and map-key fidelity. */
/** @caps !fs */
export function xalStPrepModelFidelity(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(defun f-sym (s) (sym s))\n" + "(defun f-int (s) (int s))\n" + "(defun f-ston (s) (string-to-number s))\n" + "(defun f-str (x) (str x))\n" + "(defun f-sub (s i j) (sub s i j))\n" + "(defun f-sym-eq () (equal (sym \"ABC\") 'abc))\n" + "(defun f-symstr () (symbol-to-string (sym \"ABC\")))\n" + "(defun f-pr () (str (list 1 2)))\n" + "(def mkey () (map-get (map (map 1 2 3 4) 'found) (map 3 4 1 2)))\n" + "(def mlen () (map-len (map-put (map-put (map) (map 1 2 3 4) 'a) (map 3 4 1 2) 'b)))\n" + "(def masc () (assoc (map 3 4 1 2) (list (cons (map 1 2 3 4) 'v))))\n" + "(def mhas () (if (map-has (map (map 1 2 3 4) 1) (map 3 4 1 2)) 'yes 'no))\n" + "(def mmem () (member (map 3 4 1 2) (list 7 (map 1 2 3 4) 9)))\n" + "(def mdel () (map-len (map-del (map (map 1 2 3 4) 'a) (map 3 4 1 2))))\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, _dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "FidTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const tab = xalStFidTable();
        const posPath = (tmpDir + "/fid_pos.lean");
        const posLean = (leanCode + "\ntheorem st_fid_ext : FidTest.f_sym_eq = FidTest.aTrue ∧ FidTest.f_symstr = .str \"abc\" ∧ FidTest.f_pr = .str \"(1 2)\" := by first | decide +kernel | (simp [FidTest.f_sym_eq, FidTest.f_symstr, FidTest.f_pr] <;> decide +kernel)\n" + xalStFidPosChecks() + "\n-- TRUE counterparts of every negative below (same tactic): the negatives fail only because they are false\n" + xalJoin(xalStFidPosLines(tab), "\n") + "\n");
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(posLean, "sorry")))));
        const negPrep = xalStFidPrepNeg(tmpDir, "fid", leanCode, xalStFidNegLines(tab));
        const negPath = al_at(negPrep, 0n);
        const want = al_at(negPrep, 1n);
        writeFile(posPath, posLean);
        return [sym("run"), [["fid_pos", posPath], ["fid_neg", negPath]], [posPath, negPath, want, noSorrySrc]];
      }
    }
  }
}

/** Verifies positive fidelity proofs pass Lean and every old wrong assertion is refuted on its exact line. */
/** @caps (!io !exec) */
export function xalStFinishModelFidelity(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("model-fidelity-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("model-fidelity-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const posPath = al_at(st, 0n);
    const negPath = al_at(st, 1n);
    const want = al_at(st, 2n);
    const noSorrySrc = al_at(st, 3n);
    const px = xalStGetLeanRes(leanBin, tmpDir, resMap, "fid_pos", posPath, usePre);
    const nx = xalStGetLeanRes(leanBin, tmpDir, resMap, "fid_neg", negPath, usePre);
    const nr = xalStFidEvalNeg(nx, want);
    const prc = nth(0n, px);
    const pout = nth(1n, px);
    const perr = nth(2n, px);
    const noSorryAx = xalStNoSorryAxP(pout, perr);
    const noWarn = xalStNoWarnP(pout, perr);
    const pass = (
      (prc === 0n)
        ? (
          al_truthy(al_at(nr, 0n))
            ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? noWarn : null) : null)
            : null
        )
        : null
    );
    return xalStReport("model-fidelity-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 old_wrong_values_each_refused (true counterparts proved) " + al_at(nr, 1n))
        : ("pos_rc=" + String(prc) + " pos_err=" + perr + " pos_out=" + pout + " " + al_at(nr, 1n))
    ));
  }
}

/** t iff the program translates and the emitted Lean contains `needle` ("" = any). */
export function xalStTranslatesWithP(forms: unknown, mod: unknown, needle: unknown): unknown {
  const [ok, leanCode, dcnt, lcnt] = xalTranslateProgram(forms, mod);
  if ((ok === null)) {
    return null;
  } else {
    return xalStrContainsP(leanCode, needle);
  }
}

/**
 * Reader parity + fail-closed constructor forms (no lean needed).
 * Corpus of tricky Alien syntax (bar-escaped symbols, strings, dotted pairs, vectors, comments) for reader parity checks.
 */
export function xalStReaderCorpus(): unknown {
  return [
    "(eq (quote |\"|) (quote |\"|))",
    "'|a b| '|a\\|b| |Mixed Case|",
    "\"x\\qy\\n\" \"tab\\there\" \"\"",
    "(a . b) (a b . c) (a |.| b)",
    "#(1 2 #(3)) '#(a)",
    "; comment with |bar and \"quote\n (x) ; trailing",
    "ABC aBc 'XyZ",
    "'''x ''(a)",
    "-5 +5 007 - -x 1/2 1e 1. .5 0x1f a.b e5",
    "'|1.5| '|-0.0| '|nil| '|| (quote |t|)"
  ];
}

/** Corpus of float literals (bare, quoted, nested in vectors/pairs) that `xal-parse-lisp` must reject. */
export function xalStReaderFloatBad(): unknown {
  return ["1.5", "-0.0", "'(a 1e5)", "#(1 2.5e3)", "(f (list 2E-3 +1.25 1.0e+22))", "'(a . 1.5)"];
}

/** Verifies `xal-parse-lisp` returns ASTs `equal` to the compiler's builtin `parse-lisp` on every corpus snippet. */
export function xalStReaderAllAgreeP(srcs: XalStrList): boolean {
  return xalListAllP(((s) => {
    const r = xalParseLisp(s);
    return (al_truthy(head(r)) ? al_equal(tail(r), parseLisp(s)) : null);
  }), srcs);
}

/** Offline self-test verifying reader parity with `parse-lisp`, bar-escaped symbol extraction, and f64 literal rejection. */
/** @caps !io */
export function xalStReaderParity(): unknown {
  const agree = xalStReaderAllAgreeP(xalStReaderCorpus());
  const badRej = xalStAllParseFailP(xalStReaderFloatBad());
  const r1 = xalParseLisp("(eq (quote |\"|) (quote |\"|))");
  const eqForm = head(tail(r1));
  const twoArgs = al_bool((xalProperListLen(tail(eqForm)) === 2n));
  const qsym = head(tail(head(tail(eqForm))));
  const symOk = al_equal(String(qsym), "\"");
  const r2 = xalParseLisp("'|a\\|b|");
  const escOk = al_equal(String(head(tail(head(tail(r2))))), "a|b");
  const r3 = xalParseLisp("(def f (x) (if (eq (quote |\"|) (quote |\"|)) 111 222))");
  const leanOk = (
    al_truthy(head(r3))
      ? xalStTranslatesWithP(tail(r3), "RdrTest", "(aEq (AVal.sym \"\\\"\") (AVal.sym \"\\\"\"))")
      : null
  );
  const pass = (
    al_truthy(agree)
      ? (
        al_truthy(badRej)
          ? (al_truthy(twoArgs) ? (al_truthy(symOk) ? (al_truthy(escOk) ? leanOk : null) : null) : null)
          : null
      )
      : null
  );
  return xalStReport("reader-parity-parse-lisp", pass, (
    al_truthy(pass)
      ? ("corpus=" + String(xalProperListLen(xalStReaderCorpus())) + " agrees with builtin parse-lisp; |\"| and |a\\|b| symbols; float literals rejected")
      : ("agree=" + (al_truthy(agree) ? "t" : "nil") + " bad_rej=" + (al_truthy(badRej) ? "t" : "nil") + " two_args=" + (al_truthy(twoArgs) ? "t" : "nil") + " sym=" + (al_truthy(symOk) ? "t" : "nil") + " esc=" + (al_truthy(escOk) ? "t" : "nil") + " lean=" + (al_truthy(leanOk) ? "t" : "nil"))
  ));
}

/** Offline self-test confirming bare nullary ADT constructors fail closed in expression position while `(None)` works. */
/** @caps !io */
export function xalStBareCtorReject(): unknown {
  const bad = [
    "(data Opt (Some (v i64)) None) (def m () (str None))",
    "(data Opt (Some (v i64)) None) (def m () (match None ((Some z) z) (None 0)))",
    "(data Opt (Some (v i64)) None) (def m () (equal None None))",
    "(data Opt (Some (v i64)) None) (def m () (list None (Some 1)))"
  ];
  const good = xalParseLisp("(data Opt (Some (v i64)) None) (def m () (str (None))) (def n () (match (None) ((Some z) z) (None 0)))");
  const goodOk = (al_truthy(head(good)) ? xalStTranslatesWithP(tail(good), "BareTest", "") : null);
  const rej = xalStAllRejectedP(bad);
  const pass = (al_truthy(rej) ? goodOk : null);
  return xalStReport("bare-nullary-ctor-fail-closed", pass, (
    al_truthy(pass)
      ? "bare nullary constructor in expression position rejected (function value at runtime); (None) and the pattern None accepted"
      : ("rejected=" + (al_truthy(rej) ? "t" : "nil") + " good=" + (al_truthy(goodOk) ? "t" : "nil"))
  ));
}

/**
 * Findings HIGH-1 (data-constructor representation), HIGH-2 (typed i64 range), LOW (bare nullary constructor).
 * Every expected value was observed from the COMPILED runtime (build/alien --run); the runtime's numeric ADT tag ids
 * (printed as numbers, compilation dependent) are unmodelled, and out-of-range typed i64 values trap (-> AVal.err).
 * Paired fidelity table pinning opaque ADT tags, 61/64-bit typed i64 overflow guards, injective tags, and bigint literal shifts.
 */
export function xalStSound2Entries(): unknown {
  const td = xalStFidTacDecide();
  const tagv = "Fid2.AVal.vec [.err \"__data_3:opt:some\", .int 5]";
  const ovf = "Fid2.aUnmodelled \"vec-ref-err\" (.pair (.err \"i64-range\") (.int 1))";
  return [
    xalStFidEntry("data_str", "Fid2.dstr", ".str \"(#(__data_3:opt:some 5) #(__data_3:opt:none) #(__struct_pt 1 2))\"", ("Fid2.aUnmodelled \"str\" (Fid2.aList [" + tagv + ", .vec [.err \"__data_3:opt:none\"], .vec [.sym \"__struct_pt\", .int 1, .int 2]])"), td),
    xalStFidEntry("data_tag", "Fid2.dtag", ".sym \"__data_3:opt:some\"", ("Fid2.aUnmodelled \"vec-ref-err\" (.pair (" + tagv + ") (.int 0))"), td),
    xalStFidEntry("i64_ret_ovf", "Fid2.fovf", ".int 1152921504606846976", ".err \"i64-range\"", td),
    xalStFidEntry("i64_param_ovf", "Fid2.fnegovf", ".int (-1152921504606846977)", ".err \"i64-range\"", td),
    xalStFidEntry("raw_struct_ovf", "Fid2.prawovf", ".int 9223372036854775808", ovf, td),
    xalStFidEntry("mixed_struct_ovf", "Fid2.mixovf", ".int 1152921504606846976", ovf, td),
    xalStFidEntry("struct_with_ovf", "Fid2.mixwith", ".int 1152921504606846976", ovf, td),
    xalStFidEntry("data_ctor_ovf", "Fid2.optovf", ".int 0", ".err \"i64-range\"", td),
    xalStFidEntry("tag_collision_equal", "Fid2.tce", "Fid2.aTrue", ".nil", td),
    xalStFidEntry("tag_collision_match", "Fid2.tcm", ".int 1", ".int 0", td),
    xalStFidEntry("fxshl_big_equal", "Fid2.fsl", ".nil", "Fid2.aTrue", td),
    xalStFidEntry("fxshl_big_val", "Fid2.fsl2", ".err \"not-fixnum\"", ".int 2", td),
    xalStFidEntry("fxshr_big_val", "Fid2.fsr", ".err \"not-fixnum\"", ".int 4", td),
    xalStFidEntry("fxshl_negbig_val", "Fid2.fsn", ".err \"not-fixnum\"", ".int 0", td),
    xalStFidEntry("fxshl_big_if", "Fid2.fsb", ".int 8", ".int 7", td),
    xalStFidEntry("fxshl_big_null", "Fid2.fsnull", "Fid2.aTrue", ".nil", td),
    xalStFidEntry("match_fall_if", "(Fid2.mfall (.int 42))", ".int 100", ".int 200", td),
    xalStFidEntry("match_fall_null", "(Fid2.mfallnull (.int 42))", ".nil", "Fid2.aTrue", td),
    xalStFidEntry("equal_f64_nan", "(Fid2.aEqual (.float 0x7FF8000000000000) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.float 0x7FF8000000000000) (.float 0x7FF8000000000000)))", td),
    xalStFidEntry("equal_f32v_nan", "(Fid2.aEqual (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000]))", ".nil", "(Fid2.aUnmodelled \"equal-nan\" (.pair (.f32vec [0x7FC00000]) (.f32vec [0x7FC00000])))", td),
    xalStFidEntry("map_get_nan", "(Fid2.aMapGet (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-get-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
    xalStFidEntry("map_has_nan", "(Fid2.aMapHas (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000))", ".nil", "(Fid2.aUnmodelled \"map-has-nan\" (.pair (.map [(.float 0x7FF8000000000000, .int 1)]) (.float 0x7FF8000000000000)))", td),
    xalStFidEntry("assoc_nan", "(Fid2.aAssoc (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)]))", ".nil", "(Fid2.aUnmodelled \"assoc-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.pair (.float 0x7FF8000000000000) (.int 1)])))", td),
    xalStFidEntry("member_nan", "(Fid2.aMember (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000]))", ".nil", "(Fid2.aUnmodelled \"member-nan\" (.pair (.float 0x7FF8000000000000) (Fid2.aList [.float 0x7FF8000000000000])))", td),
    xalStFidEntry("vec_lit_quoted", "(Fid2.veclit (.int 5))", ".vec [.int 6, .int 2]", ".vec [Fid2.aList [.sym \"+\", .sym \"x\", .int 1], .int 2]", td)
  ];
}

/** Positive-only theorems confirming valid ADT equality/matching, in-range i64 values, raw structs, and `_` identifiers. */
export function xalStSound2Plain(): unknown {
  const td = xalStFidTacDecide();
  return [
    ["data_eq", "Fid2.deq", "Fid2.aTrue", td],
    ["data_ne", "Fid2.dne", ".nil", td],
    ["data_len", "Fid2.dlen", "Fid2.aList [.int 2, .int 1, Fid2.aTrue]", td],
    ["data_match", "Fid2.dmatch", ".int 5", td],
    ["data_match_none", "Fid2.dmatch2", ".int 0", td],
    ["i64_ok", "Fid2.fok", ".int 6", td],
    ["tag_collision_match2", "Fid2.tcm2", ".int 1", td],
    ["underscore_ident", "Fid2.usc", ".int 7", td],
    ["i64_min_ok", "Fid2.fmin", ".int (-1152921504606846975)", td],
    ["no_ret_annot_no_ret_check", "Fid2.gnr", ".int 1152921504606846976", td],
    ["raw_struct_2p60_ok", "Fid2.praw", ".int 1152921504606846976", td],
    ["raw_struct_with_i64max_ok", "Fid2.ptwith", ".int 9223372036854775807", td],
    ["reader_bar_quote", "Fid2.rdr", "Fid2.aTrue", td]
  ];
}

/** Renders `theorem pos2_<name>` lines from the plain soundness2 positive theorem table. */
export function xalStSound2PlainLines(items: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const e = head(items);
    return cons(
      ("theorem pos2_" + al_at(e, 0n) + " : " + al_at(e, 1n) + " = " + al_at(e, 2n) + " := by " + al_at(e, 3n)),
      xalStSound2PlainLines(tail(items))
    );
  }
}

/** Prepares the positive and negative Lean files testing ADT tag opacity, i64 range guards, and literal bigint shifts. */
/** @caps !fs */
export function xalStPrepSoundness2(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const src = ("(data Opt (Some (v i64)) None)\n" + "(struct pt (x i64) (y i64))\n" + "(struct mix (x i64) (s str))\n" + "(def f ((x i64)) -> i64 (+ x 1))\n" + "(def idf ((x i64)) -> i64 x)\n" + "(def g ((x i64)) (+ x 1))\n" + "(def dstr () (str (list (Some 5) (None) (make-pt 1 2))))\n" + "(def dtag () (vec-ref (Some 5) 0))\n" + "(def deq () (equal (Some 5) (Some 5)))\n" + "(def dne () (equal (Some 5) (None)))\n" + "(def dlen () (list (vec-len (Some 5)) (vec-len (None)) (vecp (Some 5))))\n" + "(def dmatch () (match (Some 5) ((Some z) z) ((None) 0)))\n" + "(def dmatch2 () (match (None) ((Some z) z) ((None) 0)))\n" + "(def fovf () (f 1152921504606846975))\n" + "(def fok () (f 5))\n" + "(def fmin () (f -1152921504606846976))\n" + "(def fnegovf () (idf -1152921504606846977))\n" + "(def gnr () (g 1152921504606846975))\n" + "(def praw () (pt-x (make-pt 1152921504606846976 1)))\n" + "(def prawovf () (pt-x (make-pt 9223372036854775808 1)))\n" + "(def mixovf () (mix-x (make-mix 1152921504606846976 \"a\")))\n" + "(def mixwith () (mix-x (mix-with-x (make-mix 1 \"a\") 1152921504606846976)))\n" + "(def ptwith () (pt-x (pt-with-x (make-pt 1 1) 9223372036854775807)))\n" + "(def optovf () (match (Some 1152921504606846976) ((Some z) z) ((None) 0)))\n" + "(def rdr () (eq (quote |\"|) (quote |\"|)))\n" + "(data a_b (c))\n(data a (b_c))\n" + "(def tce () (equal (c) (b_c)))\n(def isc (x) (match x ((c) 1) (_ 0)))\n(def tcm () (isc (b_c)))\n(def tcm2 () (isc (c)))\n" + "(def fsl () (equal (fxshl 1 1152921504606846977) 2))\n(def fsl2 () (fxshl 1 1152921504606846977))\n" + "(def fsr () (fxshr 8 1152921504606846977))\n(def fsn () (fxshl 1 -1152921504606846977))\n" + "(def fsb () (if (fxshl 1 1152921504606846977) 7 8))\n(def fsnull () (null (fxshl 1 1152921504606846977)))\n" + "(def _ (x) x)\n(def usc () (_ 7))\n" + "(def mfall (x) (if (match x (1 10)) 100 200))\n" + "(def mfallnull (x) (null (match x (1 10))))\n" + "(def veclit (x) #((+ x 1) 2))\n");
    const pres = xalParseLisp(src);
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, _dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "Fid2", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const tab = xalStSound2Entries();
        const posPath = (tmpDir + "/sound2_pos.lean");
        const posLean = (leanCode + "\n-- TRUE statements (runtime-observed values), same tactic as the negatives\n" + xalJoin(xalStSound2PlainLines(xalStSound2Plain()), "\n") + "\n" + xalJoin(xalStFidPosLines(tab), "\n") + "\n" + "#print axioms pos_data_str\n#print axioms pos_i64_ret_ovf\n#print axioms pos2_data_match\n");
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(posLean, "sorry")))));
        const negPrep = xalStFidPrepNeg(tmpDir, "sound2", leanCode, xalStFidNegLines(tab));
        const negPath = al_at(negPrep, 0n);
        const want = al_at(negPrep, 1n);
        writeFile(posPath, posLean);
        return [
          sym("run"),
          [["sound2_pos", posPath], ["sound2_neg", negPath]],
          [posPath, negPath, want, noSorrySrc]
        ];
      }
    }
  }
}

/** Evaluates the Lean kernel results for the soundness2 positive proofs and paired negative refutations. */
/** @caps (!io !exec) */
export function xalStFinishSoundness2(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("soundness-data-i64-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("soundness-data-i64-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const posPath = al_at(st, 0n);
    const negPath = al_at(st, 1n);
    const want = al_at(st, 2n);
    const noSorrySrc = al_at(st, 3n);
    const px = xalStGetLeanRes(leanBin, tmpDir, resMap, "sound2_pos", posPath, usePre);
    const nx = xalStGetLeanRes(leanBin, tmpDir, resMap, "sound2_neg", negPath, usePre);
    const nr = xalStFidEvalNeg(nx, want);
    const prc = nth(0n, px);
    const pout = nth(1n, px);
    const perr = nth(2n, px);
    const noSorryAx = xalStNoSorryAxP(pout, perr);
    const noWarn = xalStNoWarnP(pout, perr);
    const pass = (
      (prc === 0n)
        ? (
          al_truthy(al_at(nr, 0n))
            ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? noWarn : null) : null)
            : null
        )
        : null
    );
    return xalStReport("soundness-data-i64-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 true runtime values proved; old false statements each refused: " + al_at(nr, 1n))
        : ("pos_rc=" + String(prc) + " pos_err=" + perr + " pos_out=" + pout + " " + al_at(nr, 1n))
    ));
  }
}

/** Prepares offline `->>` rejection checks and a live Lean kernel test verifying `->>` expansion and `cond` semantics. */
/** @caps !fs */
export function xalStPrepThread(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const badOk = xalStAllRejectedP([
    "(def b1 () (->>))",
    "(def b2 () (->> 1 42))",
    "(def b3 () (->> 1 quote))",
    "(def b4 () (->> 1 (let ((x 2)) x)))",
    "(def b5 () (->> 1 (->> 2)))",
    "(def b6 () (->> 1 (nil 2)))",
    "(def b7 () (->> 1 (42 2)))",
    "(def b8 () (->> 1 (+ 2) . 3))",
    "(def b9 () (->> 1 t))",
    "(def b10 (x) (case x ((1 . 2) 1) (else 0)))"
  ]);
  const impRes = (() => {
    const pr = xalParseLisp("(def b8 () (->> 1 (+ 2) . 3))");
    if (al_truthy(head(pr))) {
      const [ok, msg, _d, _l] = xalTranslateProgram(tail(pr), "ImpTest");
      return ((ok === null) ? xalStrContainsP(msg, "Malformed ->>") : null);
    } else {
      return null;
    }
  })();
  const cqOk = (() => {
    const pr = xalParseLisp("(def cq (x) (case x (quote (->> 1 (+ 2))) (else 0)))");
    if (al_truthy(head(pr))) {
      const [ok, _lc, _d, _l] = xalTranslateProgram(tail(pr), "CaseQuoteThread");
      return al_bool((!(ok === null)));
    } else {
      return null;
    }
  })();
  const src = ("(module mt (export run)\n" + "  (def add1 ((n i64)) -> i64 (+ n 1))\n" + "  (def run ((n i64)) -> i64 (->> n add1 (* 2))))\n" + "(import mt)\n" + "(def sub-from ((a i64) (b i64)) -> i64 (- a b))\n" + "(def pipe-test ((x i64)) -> i64\n" + "  (->> (->> x (+ 2)) (sub-from 20) mt/run))\n" + "(def pipe-id ((x i64)) -> i64 (->> x))\n" + "(def cond-t ((x i64)) -> i64 (cond ((= x 1) 10) (t 20)))\n" + "(def cond-shadow-else () (let ((else nil)) (cond (else 1) (t 2))))\n");
  const pres = xalParseLisp(src);
  if (((badOk === null) || (impRes === null) || (cqOk === null) || (head(pres) === null))) {
    return [
      sym("done"),
      null,
      ((badOk === null) ? "malformed ->> accepted" : ((impRes === null) ? "improper ->> wrong error" : ((cqOk === null) ? "case-quote ->> expansion skipped" : tail(pres))))
    ];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "ThreadTest", usePre);
    if ((ok === null)) {
      return [sym("done"), null, leanCode];
    } else {
      const p = (tmpDir + "/thread_test.lean");
      const full = (leanCode + "\ntheorem st_thread_eval : ThreadTest.pipe_test_typed 5 = 28 ∧ ThreadTest.pipe_id_typed 42 = 42 ∧ ThreadTest.mt_run_typed 3 = 8 ∧ ThreadTest.cond_t_typed 2 = 20 ∧ ThreadTest.cond_shadow_else = .int 2 := by decide\n" + "#print axioms st_thread_eval\n");
      const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(full, "sorry")))));
      writeFile(p, full);
      return [sym("run"), [["thread_test", p]], [p, dcnt, noSorrySrc]];
    }
  }
}

/** Evaluates the Lean kernel result for the `->>` thread-last expansion self-test. */
/** @caps (!io !exec) */
export function xalStFinishThread(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("thread-last-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("thread-last-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const p = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const noSorrySrc = al_at(st, 2n);
    const rx = xalStGetLeanRes(leanBin, tmpDir, resMap, "thread_test", p, usePre);
    const rc = nth(0n, rx);
    const out = nth(1n, rx);
    const err = nth(2n, rx);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const pass = ((rc === 0n) ? (al_truthy(noSorrySrc) ? (al_truthy(noSorryAx) ? noWarn : null) : null) : null);
    return xalStReport("thread-last-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 bad_rejected=8 defuns=" + String(dcnt))
        : ("rc=" + String(rc) + " err=" + err + " out=" + out)
    ));
  }
}

/** Unit self-test verifying Gabow SCC cycle detection on diamonds, mutual recursion, and self-recursion in both orders. */
/** @caps !io */
export function xalStCallgraphCycles(): unknown {
  const diamond = [[sym("root")], [sym("left")], [sym("right")], [sym("leaf")]];
  const cg = mapPut(mapPut(mapPut(new Map(), sym("root"), [sym("left"), sym("right")]), sym("left"), [sym("leaf")]), sym("right"), [sym("leaf")]);
  const mixed = xalAppendFast(diamond, [[sym("wrapper")], [sym("first")], [sym("second")], [sym("self")]]);
  const mixedCg = mapPut(mapPut(mapPut(mapPut(cg, sym("wrapper"), [sym("first"), sym("leaf")]), sym("first"), [sym("second")]), sym("second"), [sym("first")]), sym("self"), [sym("self")]);
  const forward = xalFindCycles(mixed, mixedCg);
  const backward = xalFindCycles(reverse(mixed), mixedCg);
  const pass = (
    al_bool((al_len(xalFindCycles(diamond, cg)) === 0n)) &&
    (
      al_bool((al_len(xalFindCycles(reverse(diamond), cg)) === 0n)) &&
      (
        al_bool((al_len(forward) === 3n)) &&
        (
          al_eq(forward.get(sym("first")), sym("mutual")) &&
          (
            al_eq(forward.get(sym("second")), sym("mutual")) &&
            (
              al_eq(forward.get(sym("self")), sym("self")) &&
              (
                al_bool((forward.get(sym("wrapper")) === null)) &&
                (
                  al_bool((forward.get(sym("leaf")) === null)) &&
                  (
                    al_bool((al_len(backward) === 3n)) &&
                    (
                      al_eq(backward.get(sym("first")), sym("mutual")) &&
                      (
                        al_eq(backward.get(sym("second")), sym("mutual")) &&
                        (
                          al_eq(backward.get(sym("self")), sym("self")) &&
                          (
                            al_bool((backward.get(sym("wrapper")) === null)) &&
                            al_bool((backward.get(sym("leaf")) === null))
                          )
                        )
                      )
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
  return xalStReport("callgraph-cycles", pass, (
    al_truthy(pass)
      ? "diamond, mutual and self recursion in both declaration orders"
      : "incorrect cycle membership"
  ));
}

/** Regression suite covering R5 soundness fixes (match nil fallthrough, NaN equal/map guards, quoted #(...) vecs, and ->> parity). */
/** @caps !io */
export function xalStR5Soundness(): unknown {
  const src1 = "(def match-fall (x) (if (match x (1 10)) 100 200)) (def match-fall-null (x) (null (match x (1 10))))";
  const p1 = xalParseLisp(src1);
  const r1 = (
    al_truthy(head(p1))
      ? (() => {
        const [ok, lc, _dc, _lc] = xalTranslateProgram(tail(p1), "R5M");
        return (
          al_truthy(ok)
            ? (
              (!(al_truthy(xalStrContainsP(lc, "AVal.err \"match-failure\""))))
                ? xalStrContainsP(lc, "then (AVal.int 10) else AVal.nil")
                : null
            )
            : null
        );
      })()
      : null
  );
  const src2 = ("(def nan-eq-self () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z))) (equal nan nan)))\n" + "(def nan-f32v-eq () (let* ((z (f32-vec-ref (f32-vec-make 1 0) 0)) (nan (/ z z)) (v (f32-vec-from-list (list nan)))) (equal v v)))\n");
  const p2 = xalParseLisp(src2);
  const r2 = (
    al_truthy(head(p2))
      ? (() => {
        const [ok, lc, _dc, _lc] = xalTranslateProgram(tail(p2), "R5N");
        return (
          al_truthy(ok)
            ? (
              al_truthy(xalStrContainsP(lc, "aF64IsNaN"))
                ? (
                  al_truthy(xalStrContainsP(lc, "aF32IsNaN"))
                    ? (
                      al_truthy(xalStrContainsP(lc, "aHasNaN"))
                        ? (
                          al_truthy(xalStrContainsP(lc, "aUnmodelled \"equal-nan\""))
                            ? (
                              al_truthy(xalStrContainsP(lc, "aUnmodelled \"map-get-nan\""))
                                ? (
                                  al_truthy(xalStrContainsP(lc, "aUnmodelled \"map-put-nan\""))
                                    ? (
                                      al_truthy(xalStrContainsP(lc, "aUnmodelled \"map-has-nan\""))
                                        ? (
                                          al_truthy(xalStrContainsP(lc, "aUnmodelled \"map-del-nan\""))
                                            ? (
                                              al_truthy(xalStrContainsP(lc, "aUnmodelled \"assoc-nan\""))
                                                ? xalStrContainsP(lc, "aUnmodelled \"member-nan\"")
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
      })()
      : null
  );
  const src3 = "(def vec-eval-test (x) #((+ x 1) 2)) (def vec-div0 () #((/ 1 0))) (def vec-impure () #((print 1)))";
  const p3 = xalParseLisp(src3);
  const r3 = (
    al_truthy(head(p3))
      ? (() => {
        const [ok, lc, _dc, _lc] = xalTranslateProgram(tail(p3), "R5V");
        return (
          al_truthy(ok)
            ? (
              (!(al_truthy(xalStrContainsP(lc, "aAdd __xal_var_x"))))
                ? xalStrContainsP(lc, "(AVal.vec [(AVal.pair (AVal.sym \"+\") (AVal.pair (AVal.sym \"x\") (AVal.pair (AVal.int 1) AVal.nil))), (AVal.int 2)])")
                : null
            )
            : null
        );
      })()
      : null
  );
  const r4 = xalStAllRejectedP(["(def f (x) (->> x t))", "(def f (x) (->> x (defmacro a)))", "(def f (x) (->> x (quasiquote a)))"]);
  const pass = (al_truthy(r1) ? (al_truthy(r2) ? (al_truthy(r3) ? r4 : null) : null) : null);
  return xalStReport("r5-soundness-regression", pass, (
    al_truthy(pass)
      ? "R5-1 match nil fallthrough, R5-2 NaN equal aUnmodelled, R5-3 quoted #(...) vec, R4-13 ->> parity"
      : ("r1=" + (al_truthy(r1) ? "t" : "nil") + " r2=" + (al_truthy(r2) ? "t" : "nil") + " r3=" + (al_truthy(r3) ? "t" : "nil") + " r4=" + (al_truthy(r4) ? "t" : "nil"))
  ));
}

/** Verifies that every negative test snippet parses and fails translation with an error containing `needle`. */
export function xalStAllRejectedWithP(srcs: unknown, needle: unknown): unknown {
  if ((srcs === null)) {
    return true;
  } else {
    return xalLetOkNil(p(xalParseLisp(head(srcs)))(), (() => {
      const [ok, msg, _dc, _lc] = xalTranslateProgram(p, "RejectTest");
      if (((ok === null) && al_truthy(xalStrContainsP(msg, needle)))) {
        return xalStAllRejectedWithP(tail(srcs), needle);
      } else {
        return null;
      }
    })());
  }
}

/** Prepares offline Wave 2 negative checks and a live Lean 4.36.0 kernel suite for polymorphic defs, type aliases, and fn types. */
/** @caps !fs */
export function xalStPrepWave2(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const cycOk = xalStAllRejectedWithP([
    "(type A A) (def f ((x i64)) -> i64 x)",
    "(type A (list A)) (def f ((x i64)) -> i64 x)",
    "(type A B) (type B A) (def f ((x i64)) -> i64 x)",
    "(type (F a) (list (F a))) (def f ((x i64)) -> i64 x)",
    "(type (A x) (B x)) (type (B y) (list (A y))) (def f ((x i64)) -> i64 x)",
    "(type A (fn (A) i64)) (def f ((x i64)) -> i64 x)",
    "(module M (type A B) (type B A) (def f ((x i64)) -> i64 x))"
  ], "Type error: cyclic type alias");
  const dosOk = xalStAllRejectedWithP(["(type (D0 x) (pair x x)) (type (D1 x) (D0 (D0 x))) (type (D2 x) (D1 (D1 x))) (type (D3 x) (D2 (D2 x))) (type (D4 x) (D3 (D3 x))) (type (D5 x) (D4 (D4 x))) (def f ((x (D5 i64))) -> i64 0)"], "Type error: type alias expansion limit exceeded");
  const terrOk = xalStAllRejectedWithP([
    "(type (Table v) (map str v)) (def f ((x Table)) -> i64 0)",
    "(type (Table v) (map str v)) (def f ((x (Table i64 str))) -> i64 0)",
    "(type (Table v) (map str v)) (def f ((x (Table))) -> i64 0)",
    "(type Score i64) (def f ((x (Score i64))) -> i64 0)",
    "(type Score i64) (def f ((x (Score))) -> i64 0)",
    "(type Score) (def f ((x i64)) -> i64 x)",
    "(type Score i64 str) (def f ((x i64)) -> i64 x)",
    "(type (Bad) i64) (def f ((x i64)) -> i64 x)",
    "(type (Bad a a) (pair a a)) (def f ((x i64)) -> i64 x)",
    "(type i64 str) (def f ((x i64)) -> i64 x)",
    "(type Foo i64) (type Foo str) (def f ((x i64)) -> i64 x)",
    "(type Foo i64) (struct Foo (x i64))",
    "(type Bad UnknownType) (def f ((x i64)) -> i64 x)",
    "(type BadNil nil) (def f ((x i64)) -> i64 x)",
    "(type BadT t) (def f ((x i64)) -> i64 x)",
    "(type BadWc _) (def f ((x i64)) -> i64 x)",
    "(def (bad) ((x i64)) -> i64 x)",
    "(def (bad a a) ((x a)) -> a x)",
    "(def (bad i64) ((x i64)) -> i64 x)",
    "(def (bad !a) ((x i64)) -> i64 x)",
    "(def (bad a/b) ((x i64)) -> i64 x)",
    "(def (bad 123) ((x i64)) -> i64 x)",
    "(def (bad a . b) ((x a)) -> a x)",
    "(module M (def (bad) ((x i64)) -> i64 x))"
  ], "Type error:");
  const leakOk = xalStAllRejectedP([
    "(def (id q) ((x q)) -> q x) (def leaked ((x q)) -> q x)",
    "(def (id q) ((x q)) -> q x) (def leaked-let ((x i64)) -> i64 (let (((y q) x)) y))",
    "(type (Table v) (map str v)) (def leaked-tp ((x v)) -> v x)",
    "(def bad-fn1 ((f (fn i64 i64))) -> i64 0)",
    "(def bad-fn2 ((f (fn (i64)))) -> i64 0)",
    "(module M (export f) (type Secret i64) (def f ((x Secret)) -> Secret x)) (import M :as m) (def leak ((x m/Secret)) -> i64 x)",
    "(def bad-nb1 ((v (!vec (!map str i64)))) -> i64 0)",
    "(def bad-nb2 ((v (vec (!vec i64)))) -> i64 0)",
    "(def bad-nb3 ((v (vec !vec))) -> i64 0)",
    "(def bad-nb4 ((v (map str !map))) -> i64 0)",
    "(def bad-nb5 ((v (!list i64))) -> i64 0)",
    "(def bad-arg-nil ((v (vec nil))) -> i64 0)",
    "(def bad-arg-t ((v (list t))) -> i64 0)",
    "(def bad-arg-wc ((v (pair i64 _))) -> i64 0)",
    "(def bad-fn-nil ((f (fn (nil) i64))) -> i64 0)",
    "(struct BadBang1 (v (!vec i64)))",
    "(struct BadBang2 (m (!map str i64)))",
    "(struct BadBang3 (v !vec))",
    "(type UV (!vec i64)) (struct BadBangAlias (v UV))",
    "(struct Foo (a i64)) (def (id Foo) ((x Foo)) -> Foo (ensures (= (Foo-a result) (Foo-a x))) x)",
    "(data Foo (MkFoo (a i64))) (def (id Foo) ((x Foo)) -> Foo (ensures (equal result x)) x)",
    "(data BadDataBang1 (Mk (v (!vec i64))))",
    "(data BadDataBang2 (Mk (v !vec)))",
    "(type UV (!vec i64)) (data BadDataBangAlias (Mk (v UV)))",
    "(def bad-ret1 () -> (list (Bogus)) nil)",
    "(def bad-ret2 () -> (vec (Bogus)) (vec))",
    "(def bad-ret3 () -> (vec (!vec i64)) (vec))",
    "(def bad-ret4 () -> (map (Bogus)) (map))",
    "(type UV (!vec i64)) (def bad-ret5 () -> (vec UV) (vec))",
    "(module M (def bad-ret-mod () -> (vec (Bogus)) (vec)))",
    "(struct (Box a) (v a)) (def bad-ret6 () -> (Box (Bogus)) (make-Box 1))",
    "(def bad-val0 () -> (values) 0)",
    "(def bad-st1 ((x (struct (list i64)))) -> i64 0)",
    "(module M (def bad-val0-m () -> (values) 0))",
    "(module M (def bad-st1-m ((x (struct (list i64)))) -> i64 0))",
    "(data (Opt a) (OEmpty) (OSome (v a))) (def (f b) ((x a)) -> b x)"
  ]);
  const src = ("(type TopScore i64)\n" + "(module TopRefMod\n" + "  (export WrapTop make-WrapTop WrapTop-v get-top)\n" + "  (struct WrapTop (v TopScore))\n" + "  (def get-top ((w WrapTop)) -> TopScore (WrapTop-v w)))\n" + "(module ResMod\n" + "  (export mod-res-tp)\n" + "  (def (mod-res-tp result) ((xs (list result))) -> (list result) xs))\n" + "(module M\n" + "  (export MScore MTable mswap mbump)\n" + "  (type MScore i64)\n" + "  (type (MTable v) (map str v))\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def mbump ((s MScore (> s 0))) -> (MScore (> result 1))\n" + "    (+ s 1)))\n" + "(module N\n" + "  (import M :as mm)\n" + "  (export use-m MBox make-MBox MBox-v)\n" + "  (struct MBox (v mm/MScore))\n" + "  (def use-m ((s mm/MScore (> s 0))) -> (mm/MScore (> result 1))\n" + "    (mm/mbump s)))\n" + "(import M)\n" + "(import N :only (use-m))\n" + "(import TopRefMod :as tr)\n" + "(import ResMod :as rm)\n" + "(type Score i64)\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type ScoreTable (Table Score))\n" + "(type (Pair2 x) (pair x x))\n" + "(type (Quad x) (Pair2 (Pair2 x)))\n" + "(type Thunk (fn () Score))\n" + "(type BinOp (fn (Score Score) Score))\n" + "(struct Player (name str) (score Score) (bag (Table Score)))\n" + "(struct SingleScore (val Score))\n" + "(struct Hook (run (fn () i64)) (prio Score))\n" + "(struct ShadowT (a i64))\n" + "(data Outcome (Win (pts Score)) (Lose (env Env)))\n" + "(data (WOpt a) (WNone) (WSome (v a)))\n" + "(type (WWrap x) (WOpt x))\n" + "(def (id a) ((x a)) -> a x)\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n" + "(def (id-let a) ((x a)) -> a (let (((tmp a) x)) tmp))\n" + "(def- (local-second a b) ((x a) (y b)) -> b y)\n" + "(defun (dup a) ((x a)) -> (pair a a) (cons x x))\n" + "(defun-local (snd-pair a b) ((p (pair a b))) -> b (cdr p))\n" + "(def (quad-id a) ((q (Quad a))) -> (Quad a) q)\n" + "(def (id-res-tp result) ((xs (list result))) -> (list result) xs)\n" + "(def (len-shadow ShadowT) ((xs (list ShadowT))) -> (i64 (>= result 0)) (length xs))\n" + "(def wrap-wopt ((w (WWrap a))) -> (WWrap (WOpt a)) (WSome w))\n" + "(def is-nonempty ((xs list)) -> bool (not (null xs)))\n" + "(def list-ref-pred ((xs list)) -> (list (is-nonempty result))\n" + "  (requires (not (null xs)))\n" + "  xs)\n" + "(def add-scores ((a Score (> a 0)) (b Score (> b 0))) -> (Score (> result 0))\n" + "  (let (((s Score) (+ a b))) s))\n" + "(def outcome-pts ((o Outcome)) -> Score\n" + "  (match o ((Win p) p) ((Lose _) 0)))\n" + "(def env-get ((e Env)) -> Score (get-or e \"hp\" 0))\n" + "(def tbl-get ((tb ScoreTable)) -> Score (get-or tb \"k\" 0))\n" + "(def use-unqual ((s MScore) (tb (MTable MScore))) -> MScore (+ s (get-or tb \"x\" 0)))\n" + "(def keep-thunk ((f (fn () i64))) -> (fn () i64) f)\n" + "(def keep-binop ((f (fn (i64 i64) i64)) (x i64)) -> i64 (+ x 1))\n" + "(def keep-alias-fn ((f Thunk) (g BinOp)) -> (pair Thunk BinOp) (cons f g))\n" + "(def (keep-poly-fn a b) ((f (fn (a b) a))) -> (fn (a b) a) f)\n" + "(def dyn-binop ((f (fn (i64 i64) i64)) (a i64) (b i64)) -> i64 !dyn (funcall f a b))\n" + "(law id-self (x) (id x) x)\n" + "(law swap-involutive (x y) (swap (swap (cons x y))) (cons x y))\n" + "(law id-let-self (x) (id-let x) x)\n" + "(law dup-swap (x) (swap (dup x)) (dup x))\n" + "(law mod-swap-invol (x y) (mswap (mswap (cons x y))) (cons x y))\n");
  const pres = xalParseLisp(src);
  if (((cycOk === null) ||
    (dosOk === null) ||
    (terrOk === null) ||
    (leakOk === null) ||
    (head(pres) === null))) {
    return [
      sym("done"),
      null,
      ((cycOk === null) ? "cyclic type alias not rejected with expected error" : ((dosOk === null) ? "exponential type alias bomb not rejected with limit error" : ((terrOk === null) ? "arity mismatch or malformed header not rejected with Type error" : ((leakOk === null) ? "leaked type param, nested !, bad data !, bad ret, or malformed fn type not rejected" : tail(pres)))))
    ];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "Wave2Test", usePre);
    if ((ok === null)) {
      return [sym("done"), null, leanCode];
    } else {
      const p = (tmpDir + "/wave2_test.lean");
      const full = (leanCode + "\ntheorem st_wave2_eval :\n" + "    Wave2Test.id (.int 7) = .int 7 ∧\n" + "    Wave2Test.swap (.pair (.int 1) (.str \"a\")) = .pair (.str \"a\") (.int 1) ∧\n" + "    Wave2Test.add_scores_typed 3 4 (by omega) (by omega) = 7 ∧\n" + "    Wave2Test.outcome_pts_typed (Wave2Test.Outcome.win 99) = 99 ∧\n" + "    Wave2Test.m_mbump_typed 41 (by omega) = 42 ∧\n" + "    Wave2Test.n_use_m_typed 41 (by omega) = 42 ∧\n" + "    Wave2Test.toprefmod_get_top_typed (Wave2Test.ToprefmodWraptop.mk 77) = 77 ∧\n" + "    Wave2Test.len_shadow_typed [.int 1, .str \"b\"] = 2 ∧\n" + "    Wave2Test.m_mswap (.pair (.int 2) (.int 3)) = .pair (.int 3) (.int 2) ∧\n" + "    Wave2Test.keep_thunk (.int 5) = .int 5 ∧\n" + "    Wave2Test.keep_binop (.int 0) (.int 9) = .int 10 := by decide\n" + "#print axioms st_wave2_eval\n");
      const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(full, "sorry")))));
      const hasSpecs = (
        al_truthy(xalStrContainsP(leanCode, "theorem add_scores_spec"))
          ? (
            al_truthy(xalStrContainsP(leanCode, "theorem m_mbump_spec"))
              ? (
                al_truthy(xalStrContainsP(leanCode, "theorem n_use_m_spec"))
                  ? (
                    al_truthy(xalStrContainsP(leanCode, "theorem len_shadow_spec"))
                      ? (
                        al_truthy(xalStrContainsP(leanCode, "def len_shadow_typed (__xal_var_xs : List AVal) : Int"))
                          ? (
                            al_truthy(xalStrContainsP(leanCode, "theorem law_swap_involutive"))
                              ? xalStrContainsP(leanCode, "theorem law_mod_swap_invol")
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
      writeFile(p, full);
      return [sym("run"), [["wave2_test", p]], [p, dcnt, noSorrySrc, hasSpecs]];
    }
  }
}

/** Evaluates the Lean 4.36.0 kernel result for the Wave 2 Haskell-style typing parity self-test. */
/** @caps (!io !exec) */
export function xalStFinishWave2(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("wave2-typing-parity-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("wave2-typing-parity-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const p = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const noSorrySrc = al_at(st, 2n);
    const hasSpecs = al_at(st, 3n);
    const rx = xalStGetLeanRes(leanBin, tmpDir, resMap, "wave2_test", p, usePre);
    const rc = nth(0n, rx);
    const out = nth(1n, rx);
    const err = nth(2n, rx);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(noSorrySrc)
            ? (al_truthy(noSorryAx) ? (al_truthy(noWarn) ? hasSpecs : null) : null)
            : null
        )
        : null
    );
    return xalStReport("wave2-typing-parity-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 warns=0 neg_rejected=68 defuns=" + String(dcnt))
        : ("rc=" + String(rc) + " has_specs=" + (al_truthy(hasSpecs) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/**
 * Types-audit (V-01..V-10) sound positives: payload/field arithmetic with validated ints, guarded boundaries, bool
 * truthiness, explicit-ctor matches, non-negative decreases, inductive binder capture, double-paren structs.
 */
export function xalStTaPosSrc(): unknown {
  return ("(data (Opt a) (ONone) (OSome (val a)))\n" + "(struct (Bx a) (val a))\n" + "(data Lst (Empty) (Link (h i64) (tl Lst)))\n" + "(data Tk (TNum (n i64)) (TStr (s str)))\n" + "(data (Res ok err) (ROk (val ok)) (RErr (err err)))\n" + "(struct Pt2 ((x i64) (y i64)))\n" + "(type (Wrap a) (list a))\n" + "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n" + "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n" + "(def opt-add ((o (Opt i64)) (k i64 (and (>= k 0) (< k 10)))) -> (i64 (>= result 0))\n" + "  (match o ((ONone) k) ((OSome n) (if (< n 0) k (+ n k)))))\n" + "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (Bx-val b))) (if (< x 1) 1 x)))\n" + "(def str-len-ok2 ((s str)) -> (i64 (>= result 0)) (len s))\n" + "(def bx-str-len ((b (Bx str))) -> (i64 (>= result 0)) (str-len-ok2 (Bx-val b)))\n" + "(def b-truth ((b bool) (x i64 (and (>= x 0) (< x 1000)))) -> (i64 (>= result 0)) (if b x (+ x 1)))\n" + "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (+ 1 (lst-len tl)))))\n" + "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n" + "(def res-or ((r (Res i64 str))) -> (i64 (>= result 0)) (match r ((ROk v) (if (< v 0) 0 v)) ((RErr _) 0)))\n" + "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n" + "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n" + "(def pt2-x0 ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0)) (pt2-x p))\n" + "(def wrap-id ((xs (Wrap i64))) -> (Wrap i64) xs)\n" + "(data P2or (Pr2 (a i64) (b i64)))\n" + "(data Qor (QA (x i64) (y i64)) (QC))\n" + "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n" + "(def or-guard-multi () -> (i64 (= result 2))\n" + "  (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n" + "(def or-guard-g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0)))\n" + "(law or-guard-g-59 () (or-guard-g (list 5 9)) 0)\n" + "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n" + "(data T2g (A2g (h i64) (tt T2g)) (B2g (h i64) (tt T2g)) (E2g))\n" + "(def guard-shadow-pick ((o (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n" + "  (requires (and (>= n 2000) (< n 3000)))\n" + "  (match o ((OSome n) :when (> n 1000) 0) ((OSome _) n) ((ONone) 0)))\n" + "(def guard-shadow-ung-first ((o (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n" + "  (requires (and (>= n 2000) (< n 3000)))\n" + "  (match o ((ONone) 0) ((OSome n) :when (> n 1000) 0) ((OSome _) n)))\n" + "(def guard-shadow-scrut () -> (i64 (= result 3))\n" + "  (let ((l (Link 5 (Link 6 (Empty)))))\n" + "    (match l ((Link h l) :when (> h 100) 1) ((Link h l2) :when (> h 5) 2) (_ 3))))\n" + "(def guard-shadow-or () -> (i64 (= result 3))\n" + "  (let ((l (A2g 5 (B2g 6 (E2g)))))\n" + "    (match l ((or (A2g h l) (B2g h l)) :when (> h 100) 1) ((or (A2g h l2) (B2g h l2)) :when (> h 5) 2) (_ 3))))\n" + "(def guard-shadow-irref ((o i64) (n i64)) -> (i64 (or (= result 0) (= result n)))\n" + "  (requires (and (>= n 2000) (< n 3000)))\n" + "  (match o (n :when (> n 1000) 0) (_ n)))\n" + "(def guard-shadow-struct ((p Pt2) (x i64)) -> (i64 (or (= result 0) (= result x)))\n" + "  (requires (and (>= x 2000) (< x 3000)))\n" + "  (match p ((Pt2 x y) :when (> x 1000) 0) (_ x)))\n" + "(def guard-shadow-nested ((a (Opt i64)) (b (Opt i64)) (n i64)) -> (i64 (or (= result 0) (= result n)))\n" + "  (requires (and (>= n 2000) (< n 3000)))\n" + "  (match a ((OSome n) :when (match b ((OSome n) :when (> n 1000) t) (_ nil)) 0) ((OSome _) n) ((ONone) 0)))\n" + "(def guard-shadow-aval (o n) (match o (n :when (> n 1000) 0) (_ n)))\n" + "(law guard-shadow-aval-fall () (guard-shadow-aval 7 2500) 2500)\n" + "(law guard-shadow-aval-hit () (guard-shadow-aval 1500 2500) 0)\n" + "(def guard-shadow-aval-or (o n) (match o ((or (cons n _) (vec n _)) :when (> n 1000) 0) (_ n)))\n" + "(law guard-shadow-aval-or-fall () (guard-shadow-aval-or (cons 7 9) 2500) 2500)\n" + "(law guard-shadow-aval-or-hit () (guard-shadow-aval-or (cons 1500 9) 2500) 0)\n" + "(def guard-let-rhs ((x i64)) -> (i64 (>= result 20))\n" + "  (let ((v (match x (a :when (> a 100) 1) (_ 2)))) (if (= v 2) 20 30)))\n" + "(def guard-outer-scrut ((x i64)) -> (i64 (>= result 10))\n" + "  (match (match x (a :when (> a 100) 1) (_ 2)) (1 10) (_ 20)))\n" + "(def guard-take-pos ((xs Lst)) -> (i64 (>= result 0))\n" + "  (match xs ((Empty) 0) ((Link h tl) :when (> h 0) (+ 1 (guard-take-pos tl))) ((Link _ _) 0)))\n" + "(def guard-take-pos-rec ((xs Lst)) -> i64\n" + "  (match xs ((Empty) 0) ((Link h tl) :when (> h 0) (+ h (guard-take-pos-rec tl))) ((Link _ tl) (guard-take-pos-rec tl))))\n" + "(data Tree3g (Leaf3g) (NodeAg (v i64) (s Tree3g)) (NodeBg (s Tree3g)))\n" + "(def guard-count-a ((tr Tree3g)) -> (i64 (>= result 0))\n" + "  (match tr ((Leaf3g) 0) ((NodeAg v s) :when (> v 0) (+ 1 (guard-count-a s))) ((NodeAg _ _) 0) ((NodeBg _) 0)))\n" + "(def guard-count-a-rec ((tr Tree3g)) -> i64\n" + "  (match tr ((Leaf3g) 0) ((NodeAg v s) :when (> v 0) (+ 1 (guard-count-a-rec s))) ((NodeAg _ s) (guard-count-a-rec s)) ((NodeBg s) (guard-count-a-rec s))))\n" + "(def guard-cd ((m i64) (n i64)) -> (i64 (= result 0))\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (match m (k :when (> k 100) 0) (_ (if (> n 0) (guard-cd m (- n 1)) 0))))\n" + "(def u8-ref-set ((buf !u8-vec) (b i64)) -> i64 (requires (and (> (u8-vec-len buf) 0) (>= b 0) (<= b 255))) (ensures (= result b)) (u8-vec-ref (u8-vec-set buf 0 b) 0))\n" + "(def i32-ref-set ((buf !i32-vec) (v i64)) -> i64 (requires (and (> (i32-vec-len buf) 0) (>= v -2147483648) (<= v 2147483647))) (ensures (= result v)) (i32-vec-ref (i32-vec-set buf 0 v) 0))\n");
}

/**
 * Types-audit negatives refused at extraction: equal/eq and two-unvalidated arithmetic on payloads/fields/bools,
 * catch-all arms and `len` on unvalidated values, compiler-split refinements mentioning `result` (V-03), literal
 * patterns (F1) and struct patterns (F3) on unvalidated values.
 */
export function xalStTaExtractNegs(): unknown {
  return [
    "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))",
    "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))",
    "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))",
    "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match v (0 1) (_ 1)))))",
    "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))",
    "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))",
    "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))",
    "(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
    "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))",
    "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))",
    "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))",
    "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 1)) (if (equal (Bx-val b) (Bx-val b)) 1 0))",
    "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome n) (if (= n n) 1 0))))",
    "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64)) (p (Opt i64))) -> (i64 (= result 1)) (match o ((ONone) 1) ((OSome a) (match p ((ONone) 1) ((OSome b) (if (= (+ a b) (+ b a)) 1 0))))))",
    "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))",
    "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))",
    "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))",
    "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))",
    "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))",
    "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))",
    "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))",
    "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))",
    "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))",
    "(struct (Bx a) (val a)) (def f ((b (Bx str))) -> (i64 (>= result 0)) (len (Bx-val b)))",
    "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)",
    "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)",
    "(data (Result o e) (Ok (v o)) (Err (e e))) (data (Opt a) (ONone) (OSome (val a))) (def f ((x i64)) -> (Opt (Result i64 str)) (ONone))",
    "(def boom ((m i64) (n i64)) -> (i64 (= result result)) (match m (n :when (= n 0) 0) (_ (/ 10 n))))",
    "(struct Pt (x i64) (y i64)) (def boom2 ((p Pt) (x i64)) -> (i64 (= result result)) (match p ((Pt x y) :when (= x 0) 0) (_ (/ 10 x))))"
  ];
}

/**
 * Negatives that extract but whose spec theorem the Lean kernel must refute: no fix61 range on payloads or generic
 * fields (V-02/V-05), decreases measures that are not provably non-negative on entry (V-06), a guarded `or` clause
 * retried per alternative (F2, typed and AVal/law models), no integer identity on two unvalidated ints (F1), and
 * shadowed `:when` guard continuations in typed and AVal models (single arm, unguarded-first, irrefutable var/struct,
 * scrutinee shadowing, and guarded `(or ...)` groups).
 */
export function xalStTaKernelNegs(): unknown {
  return [
    "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))",
    "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))",
    "(def g (l) (match l ((or (cons x _) (cons _ (cons x _))) :when (> x 6) x) (_ 0))) (law g-59 () (g (list 5 9)) 9)",
    "(data (Opt a) (ONone) (OSome (val a))) (def pick ((o (Opt i64)) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o ((OSome n) :when (> n 1000) 0) ((OSome _) n) ((ONone) 0)))",
    "(data (Opt a) (ONone) (OSome (val a))) (def pick2 ((o (Opt i64)) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o ((ONone) 0) ((OSome n) :when (> n 1000) 0) ((OSome _) n)))",
    "(data Lst (Nl) (Cns (h i64) (tl Lst))) (def f () -> (i64 (= result 2)) (let ((l (Cns 5 (Cns 6 (Nl))))) (match l ((Cns h l) :when (> h 100) 1) ((Cns h l2) :when (> h 5) 2) (_ 3))))",
    "(data T2 (A2 (h i64) (tt T2)) (B2 (h i64) (tt T2)) (E2)) (def k () -> (i64 (= result 2)) (let ((l (A2 5 (B2 6 (E2))))) (match l ((or (A2 h l) (B2 h l)) :when (> h 100) 1) ((or (A2 h l2) (B2 h l2)) :when (> h 5) 2) (_ 3))))",
    "(def f ((o i64) (n i64)) -> (i64 (<= result 1000)) (requires (and (>= n 2000) (< n 3000))) (match o (n :when (> n 1000) 0) (_ n)))",
    "(struct Pt (x i64) (y i64)) (def spick ((p Pt) (x i64)) -> (i64 (<= result 1000)) (requires (and (>= x 2000) (< x 3000))) (match p ((Pt x y) :when (> x 1000) 0) (_ x)))",
    "(def k (o n) (match o (n :when (> n 1000) 0) (_ n))) (law k-capture () (k 7 2500) 7)",
    "(def ko (o n) (match o ((or (cons n _) (vec n _)) :when (> n 1000) 0) (_ n))) (law ko-capture () (ko (cons 7 9) 2500) 7)",
    "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))",
    "(data (Opt a) (ONone) (OSome (val a))) (def f ((o (Opt i64))) -> (i64 (= result 0)) (match o ((ONone) 0) ((OSome n) (if (> n 1152921504606846975) 1 0))))",
    "(struct (Bx a) (val a)) (def f ((b (Bx i64))) -> (i64 (= result 0)) (if (> (Bx-val b) 1152921504606846975) 1 0))",
    "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))",
    "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)",
    "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))",
    "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"
  ];
}

/**
 * Writes one Lean file per kernel negative -> (cons jobs keys); a key is nil when the source failed to extract
 * (the finish step requires every kernel negative to reach, and be refuted by, the kernel).
 */
/** @caps !fs */
export function xalStTaPrepNegs(srcs: unknown, tmpDir: unknown, idx: unknown, usePre: unknown, jobs: unknown, keys: unknown): unknown {
  if ((srcs === null)) {
    return cons(reverse(jobs), reverse(keys));
  } else {
    const pr = xalParseLisp(head(srcs));
    if ((head(pr) === null)) {
      return xalStTaPrepNegs(tail(srcs), tmpDir, al_wrap((idx + 1n)), usePre, jobs, cons(null, keys));
    } else {
      const [ok, code, _dc, _lc] = xalTranslateProgramOpts(tail(pr), ("TaNeg" + String(idx)), usePre);
      if ((ok === null)) {
        return xalStTaPrepNegs(tail(srcs), tmpDir, al_wrap((idx + 1n)), usePre, jobs, cons(null, keys));
      } else {
        const key = ("types_audit_neg" + String(idx));
        const path = (tmpDir + "/" + key + ".lean");
        writeFile(path, code);
        return xalStTaPrepNegs(tail(srcs), tmpDir, al_wrap((idx + 1n)), usePre, cons([key, path], jobs), cons(cons(key, path), keys));
      }
    }
  }
}

/** Did the kernel refute every kernel negative with a genuine proof failure (not a parse or elaboration error)? */
/** @caps !exec */
export function xalStTaNegsRefutedP(leanBin: unknown, tmpDir: unknown, resMap: unknown, keys: unknown, usePre: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else if ((head(keys) === null)) {
    return null;
  } else {
    const kp = head(keys);
    const rx = xalStGetLeanRes(leanBin, tmpDir, resMap, head(kp), tail(kp), usePre);
    const all = (nth(1n, rx) + "\n" + nth(2n, rx));
    return (
      (!(nth(0n, rx) === 0n))
        ? (
          al_truthy(xalStrContainsP(all, "error"))
            ? (
              al_truthy(xalStErrKindsOk(all))
                ? xalStTaNegsRefutedP(leanBin, tmpDir, resMap, tail(keys), usePre)
                : null
            )
            : null
        )
        : null
    );
  }
}

/**
 * Prepares the types-audit soundness suite: the positive Lean file, one file per kernel negative, and the
 * extraction-time rejection check.
 */
/** @caps !fs */
export function xalStPrepTypesAudit(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const exRej = xalStAllRejectedP(xalStTaExtractNegs());
    const pres = xalParseLisp(xalStTaPosSrc());
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "TypesAuditTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, ("positive suite failed to extract: " + leanCode)];
      } else {
        const ppath = (tmpDir + "/types_audit.lean");
        const hasSpecs = (
          al_truthy(xalStrContainsP(leanCode, "theorem opt_clamp_spec"))
            ? (
              al_truthy(xalStrContainsP(leanCode, "theorem nr_dec_spec"))
                ? (
                  al_truthy(xalStrContainsP(leanCode, "theorem down_spec"))
                    ? (
                      al_truthy(xalStrContainsP(leanCode, "theorem res_or_spec"))
                        ? (
                          al_truthy(xalStrContainsP(leanCode, "theorem pt2_x0_spec"))
                            ? (
                              al_truthy(xalStrContainsP(leanCode, "theorem or_guard_twin_spec"))
                                ? (
                                  al_truthy(xalStrContainsP(leanCode, "theorem u8_ref_set_spec"))
                                    ? (
                                      al_truthy(xalStrContainsP(leanCode, "theorem i32_ref_set_spec"))
                                        ? (
                                          al_truthy(xalStrContainsP(leanCode, "theorem or_guard_multi_spec"))
                                            ? (
                                              al_truthy(xalStrContainsP(leanCode, "theorem law_or_guard_g_59"))
                                                ? (
                                                  al_truthy(xalStrContainsP(leanCode, "theorem opt_diff_spec"))
                                                    ? (
                                                      al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_pick_spec"))
                                                        ? (
                                                          al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_ung_first_spec"))
                                                            ? (
                                                              al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_scrut_spec"))
                                                                ? (
                                                                  al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_or_spec"))
                                                                    ? (
                                                                      al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_irref_spec"))
                                                                        ? (
                                                                          al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_struct_spec"))
                                                                            ? (
                                                                              al_truthy(xalStrContainsP(leanCode, "theorem guard_shadow_nested_spec"))
                                                                                ? (
                                                                                  al_truthy(xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_fall"))
                                                                                    ? (
                                                                                      al_truthy(xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_hit"))
                                                                                        ? (
                                                                                          al_truthy(xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_or_fall"))
                                                                                            ? (
                                                                                              al_truthy(xalStrContainsP(leanCode, "theorem law_guard_shadow_aval_or_hit"))
                                                                                                ? (
                                                                                                  al_truthy(xalStrContainsP(leanCode, "theorem guard_let_rhs_spec"))
                                                                                                    ? (
                                                                                                      al_truthy(xalStrContainsP(leanCode, "theorem guard_outer_scrut_spec"))
                                                                                                        ? (
                                                                                                          al_truthy(xalStrContainsP(leanCode, "theorem guard_take_pos_spec"))
                                                                                                            ? (
                                                                                                              al_truthy(xalStrContainsP(leanCode, "def guard_take_pos_rec_typed"))
                                                                                                                ? (
                                                                                                                  al_truthy(xalStrContainsP(leanCode, "theorem guard_count_a_spec"))
                                                                                                                    ? (
                                                                                                                      al_truthy(xalStrContainsP(leanCode, "def guard_count_a_rec_typed"))
                                                                                                                        ? xalStrContainsP(leanCode, "theorem guard_cd_spec")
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
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(leanCode, "sorry")))));
        const nr = (() => {
          writeFile(ppath, leanCode);
          return xalStTaPrepNegs(xalStTaKernelNegs(), tmpDir, 0n, usePre, null, null);
        })();
        return [
          sym("run"),
          cons(["types_audit", ppath], head(nr)),
          [ppath, dcnt, noSorrySrc, hasSpecs, exRej, tail(nr)]
        ];
      }
    }
  }
}

/**
 * Checks the types-audit suite: positive specs kernel-proved without sorry, every extraction negative refused, and
 * every kernel negative refuted by the Lean kernel.
 */
/** @caps (!io !exec) */
export function xalStFinishTypesAudit(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("types-audit-v01-v10-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("types-audit-v01-v10-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ppath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const noSorrySrc = al_at(st, 2n);
    const hasSpecs = al_at(st, 3n);
    const exRej = al_at(st, 4n);
    const nkeys = al_at(st, 5n);
    const rx = xalStGetLeanRes(leanBin, tmpDir, resMap, "types_audit", ppath, usePre);
    const rc = nth(0n, rx);
    const out = nth(1n, rx);
    const err = nth(2n, rx);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const kernOk = xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(noSorrySrc)
            ? (
              al_truthy(noSorryAx)
                ? (al_truthy(hasSpecs) ? (al_truthy(exRej) ? kernOk : null) : null)
                : null
            )
            : null
        )
        : null
    );
    return xalStReport("types-audit-v01-v10-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 defuns=" + String(dcnt) + " extract_rejected=" + String(xalProperListLen(xalStTaExtractNegs())) + " kernel_refuted=" + String(xalProperListLen(nkeys)))
        : ("rc=" + String(rc) + " has_specs=" + (al_truthy(hasSpecs) ? "t" : "nil") + " extract_rejected=" + (al_truthy(exRej) ? "t" : "nil") + " kernel_refuted=" + (al_truthy(kernOk) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/**
 * Positive Alien source for the Round-6 Lean 4 regression suite: typed `case` (int/str/multi-key/empty-key/default),
 * multi-expression `let*` in `ensures`, `cond` bool fallthrough, `Node` ADT variant name, and nested multi-field `(or ...)`.
 */
export function xalStR6PosSrc(): unknown {
  return ("(data (TreeR6 a) (LeafR6 (v a)) (Node (l (TreeR6 a)) (r (TreeR6 a))))\n" + "(def tree-leaf-r6 ((t0 (TreeR6 i64))) -> i64\n" + "  (ensures (or (= result 0) (= result 1)))\n" + "  (match t0 ((LeafR6 _) 1) ((Node _ _) 0)))\n" + "(def case-int-r6 ((n i64)) -> i64\n" + "  (ensures (and (>= result 0) (<= result 3)))\n" + "  (case n (0 0) ((1 2) 1) (() 99) (3 2) (else 3)))\n" + "(def case-str-r6 ((s str)) -> i64\n" + "  (ensures (and (>= result 0) (<= result 2)))\n" + "  (case s (\"a\" 0) ((\"b\" \"c\") 1) (else 2)))\n" + "(def cond-bool-r6 ((x i64)) -> bool\n" + "  (ensures (or (equal result t) (equal result nil)))\n" + "  (cond ((> x 0) t)))\n" + "(def letstar-multi-r6 ((x i64)) -> i64\n" + "  (requires (and (>= x 0) (<= x 100)))\n" + "  (ensures (let* ((a (+ x 1))) a (= result a)))\n" + "  (+ x 1))\n" + "(data ColR6 (RedR6) (GreenR6) (BlueR6))\n" + "(data WrapR6 (WrR6 (c ColR6) (n i64)))\n" + "(def wrap-or-r6 ((w WrapR6)) -> i64\n" + "  (ensures (and (>= result 0) (<= result 2)))\n" + "  (match w\n" + "    ((WrR6 (or RedR6 GreenR6) n) :when (> n 0) 2)\n" + "    ((WrR6 (or RedR6 GreenR6) _) 1)\n" + "    ((WrR6 BlueR6 _) 0)))\n");
}

/** Extraction-time negative cases for Round-6 soundness & exhaustiveness checks. */
export function xalStR6ExtractNegs(): unknown {
  return [
    "(data ColE (RedE) (BlueE)) (data (QuadE a) (MkQE (c a) (d ColE) (u i64) (v i64))) (def evil ((q (QuadE ColE))) -> i64 (ensures (= result 1)) (match q ((MkQE c _ _ _) (match (MkQE c (RedE) 1 0) ((or (MkQE RedE RedE x _) (MkQE BlueE RedE x _) (MkQE _ _ _ x)) x)))))",
    "(data ColE (RedE) (BlueE)) (data (TrioE a) (MkTE (c a) (u i64) (v i64))) (def evil2 ((tr (TrioE ColE))) -> i64 (ensures (= result 1)) (match tr ((MkTE c _ _) (match (MkTE c 1 0) ((or (MkTE RedE x _) (MkTE BlueE x _) (MkTE _ _ x)) x)))))",
    "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil3 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((or (MkBE RedE) (MkBE BlueE) _) 1)))",
    "(data ColE (RedE) (BlueE)) (data (BoxE a) (MkBE (c a))) (def evil4 ((b (BoxE ColE))) -> i64 (ensures (= result 1)) (match b ((MkBE (or RedE BlueE _)) 1)))",
    "(data ColR6 (RedR6) (GreenR6) (BlueR6)) (data WrapR6 (WrR6 (c ColR6) (n i64))) (def bad-wrap ((w WrapR6)) -> i64 (match w ((WrR6 (or RedR6 GreenR6) _) 1)))"
  ];
}

/** Prepares the Round-6 Lean 4 soundness & regression suite (positive Lean file + extraction-time negatives). */
/** @caps !fs */
export function xalStPrepR6(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const exRej = xalStAllRejectedP(xalStR6ExtractNegs());
    const pres = xalParseLisp(xalStR6PosSrc());
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "R6AuditTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, ("R6 positive suite failed to extract: " + leanCode)];
      } else {
        const ppath = (tmpDir + "/r6_audit.lean");
        const hasSpecs = (
          al_truthy(xalStrContainsP(leanCode, "theorem tree_leaf_r6_spec"))
            ? (
              al_truthy(xalStrContainsP(leanCode, "theorem case_int_r6_spec"))
                ? (
                  al_truthy(xalStrContainsP(leanCode, "theorem case_str_r6_spec"))
                    ? (
                      al_truthy(xalStrContainsP(leanCode, "theorem cond_bool_r6_spec"))
                        ? (
                          al_truthy(xalStrContainsP(leanCode, "theorem letstar_multi_r6_spec"))
                            ? xalStrContainsP(leanCode, "theorem wrap_or_r6_spec")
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
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(leanCode, "sorry")))));
        writeFile(ppath, leanCode);
        return [sym("run"), [["r6_audit", ppath]], [ppath, dcnt, noSorrySrc, hasSpecs, exRej]];
      }
    }
  }
}

/** Checks the Round-6 Lean 4 suite: all positive theorems proved with 0 sorry and every extraction negative refused. */
/** @caps (!io !exec) */
export function xalStFinishR6(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("r6-soundness-and-regressions-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("r6-soundness-and-regressions-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ppath = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const noSorrySrc = al_at(st, 2n);
    const hasSpecs = al_at(st, 3n);
    const exRej = al_at(st, 4n);
    const rx = xalStGetLeanRes(leanBin, tmpDir, resMap, "r6_audit", ppath, usePre);
    const rc = nth(0n, rx);
    const out = nth(1n, rx);
    const err = nth(2n, rx);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(noSorrySrc)
            ? (al_truthy(noSorryAx) ? (al_truthy(hasSpecs) ? exRej : null) : null)
            : null
        )
        : null
    );
    return xalStReport("r6-soundness-and-regressions-lean4", pass, (
      al_truthy(pass)
        ? ("exit=0 sorry=0 defuns=" + String(dcnt) + " extract_rejected=" + String(xalProperListLen(xalStR6ExtractNegs())))
        : ("rc=" + String(rc) + " has_specs=" + (al_truthy(hasSpecs) ? "t" : "nil") + " extract_rejected=" + (al_truthy(exRej) ? "t" : "nil") + " err=" + err + " out=" + out)
    ));
  }
}

/** Runs all offline and Lean-kernel self-test suites sequentially using the precompiled AlienPrelude .olean (when Lean is present). */
/** @caps (!io !fs !exec) */
export function xalRunSelfTestSerial(leanBin: unknown, tmpDir: unknown): unknown {
  const preOk = ((leanBin === null) ? true : xalStBuildPrelude(leanBin, tmpDir, 4n));
  const usePre = ((!(leanBin === null)) ? preOk : null);
  if ((!al_truthy(preOk))) {
    return null;
  } else {
    const k1 = xalStPurityReject();
    const k2 = xalStFinishLive(leanBin, tmpDir, xalStPrepLive(leanBin, tmpDir, usePre), null, usePre);
    const k3 = xalStFinishTyped(leanBin, tmpDir, xalStPrepTyped(leanBin, tmpDir, usePre), null, usePre);
    const k4 = xalStFinishContracts(leanBin, tmpDir, xalStPrepContracts(leanBin, tmpDir, usePre), null, usePre);
    const k5 = xalStFinishAdt(leanBin, tmpDir, xalStPrepAdt(leanBin, tmpDir, usePre), null, usePre);
    const k6 = xalStFinishDecreases(leanBin, tmpDir, xalStPrepDecreases(leanBin, tmpDir, usePre), null, usePre);
    const k7 = xalStFinishHardening(leanBin, tmpDir, xalStPrepHardening(leanBin, tmpDir, usePre), null, usePre);
    const k8 = xalStFinishSprint234(leanBin, tmpDir, xalStPrepSprint234(leanBin, tmpDir, usePre), null, usePre);
    const k9 = xalStFinishModelFidelity(leanBin, tmpDir, xalStPrepModelFidelity(leanBin, tmpDir, usePre), null, usePre);
    const k10 = xalStReaderParity();
    const k11 = xalStBareCtorReject();
    const k12 = xalStFinishSoundness2(leanBin, tmpDir, xalStPrepSoundness2(leanBin, tmpDir, usePre), null, usePre);
    const k13 = xalStFinishThread(leanBin, tmpDir, xalStPrepThread(leanBin, tmpDir, usePre), null, usePre);
    const k14 = xalStR5Soundness();
    const k15 = xalStFinishWave2(leanBin, tmpDir, xalStPrepWave2(leanBin, tmpDir, usePre), null, usePre);
    const k16 = xalStFinishTypesAudit(leanBin, tmpDir, xalStPrepTypesAudit(leanBin, tmpDir, usePre), null, usePre);
    const k17 = xalStFinishR6(leanBin, tmpDir, xalStPrepR6(leanBin, tmpDir, usePre), null, usePre);
    return (
      al_truthy(xalStCallgraphCycles())
        ? (
          al_truthy(k1)
            ? (
              al_truthy(k2)
                ? (
                  al_truthy(k3)
                    ? (
                      al_truthy(k4)
                        ? (
                          al_truthy(k5)
                            ? (
                              al_truthy(k6)
                                ? (
                                  al_truthy(k7)
                                    ? (
                                      al_truthy(k8)
                                        ? (
                                          al_truthy(k9)
                                            ? (
                                              al_truthy(k10)
                                                ? (
                                                  al_truthy(k11)
                                                    ? (
                                                      al_truthy(k12)
                                                        ? (
                                                          al_truthy(k13)
                                                            ? (al_truthy(k14) ? (al_truthy(k15) ? (al_truthy(k16) ? k17 : null) : null) : null)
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
}

/** Precompiles AlienPrelude.olean once, prepares all Lean self-test files, verifies them concurrently via bounded-thread workers, and reports in order. */
/** @caps (!io !fs !exec !actors !try) */
export function xalRunSelfTestParallel(leanBin: unknown, tmpDir: unknown, njobs: unknown): unknown {
  const preOk = xalStBuildPrelude(leanBin, tmpDir, 4n);
  const wthreads = ((njobs <= 4n) ? 2n : 1n);
  if ((!al_truthy(preOk))) {
    return null;
  } else {
    const k1 = xalStPurityReject();
    const p2 = xalStPrepLive(leanBin, tmpDir, true);
    const p3 = xalStPrepTyped(leanBin, tmpDir, true);
    const p4 = xalStPrepContracts(leanBin, tmpDir, true);
    const p5 = xalStPrepAdt(leanBin, tmpDir, true);
    const p6 = xalStPrepDecreases(leanBin, tmpDir, true);
    const p7 = xalStPrepHardening(leanBin, tmpDir, true);
    const p8 = xalStPrepSprint234(leanBin, tmpDir, true);
    const p9 = xalStPrepModelFidelity(leanBin, tmpDir, true);
    const p12 = xalStPrepSoundness2(leanBin, tmpDir, true);
    const p13 = xalStPrepThread(leanBin, tmpDir, true);
    const p15 = xalStPrepWave2(leanBin, tmpDir, true);
    const p16 = xalStPrepTypesAudit(leanBin, tmpDir, true);
    const p17 = xalStPrepR6(leanBin, tmpDir, true);
    const allJobs = xalStCollectJobs([p8, p15, p9, p12, p3, p4, p7, p16, p6, p2, p5, p13, p17], null);
    const resMap = xalStRunLeanPool(leanBin, tmpDir, allJobs, njobs, wthreads, true);
    const k2 = xalStFinishLive(leanBin, tmpDir, p2, resMap, true);
    const k3 = xalStFinishTyped(leanBin, tmpDir, p3, resMap, true);
    const k4 = xalStFinishContracts(leanBin, tmpDir, p4, resMap, true);
    const k5 = xalStFinishAdt(leanBin, tmpDir, p5, resMap, true);
    const k6 = xalStFinishDecreases(leanBin, tmpDir, p6, resMap, true);
    const k7 = xalStFinishHardening(leanBin, tmpDir, p7, resMap, true);
    const k8 = xalStFinishSprint234(leanBin, tmpDir, p8, resMap, true);
    const k9 = xalStFinishModelFidelity(leanBin, tmpDir, p9, resMap, true);
    const k10 = xalStReaderParity();
    const k11 = xalStBareCtorReject();
    const k12 = xalStFinishSoundness2(leanBin, tmpDir, p12, resMap, true);
    const k13 = xalStFinishThread(leanBin, tmpDir, p13, resMap, true);
    const k14 = xalStR5Soundness();
    const k15 = xalStFinishWave2(leanBin, tmpDir, p15, resMap, true);
    const k16 = xalStFinishTypesAudit(leanBin, tmpDir, p16, resMap, true);
    const k17 = xalStFinishR6(leanBin, tmpDir, p17, resMap, true);
    return (
      al_truthy(xalStCallgraphCycles())
        ? (
          al_truthy(k1)
            ? (
              al_truthy(k2)
                ? (
                  al_truthy(k3)
                    ? (
                      al_truthy(k4)
                        ? (
                          al_truthy(k5)
                            ? (
                              al_truthy(k6)
                                ? (
                                  al_truthy(k7)
                                    ? (
                                      al_truthy(k8)
                                        ? (
                                          al_truthy(k9)
                                            ? (
                                              al_truthy(k10)
                                                ? (
                                                  al_truthy(k11)
                                                    ? (
                                                      al_truthy(k12)
                                                        ? (
                                                          al_truthy(k13)
                                                            ? (al_truthy(k14) ? (al_truthy(k15) ? (al_truthy(k16) ? k17 : null) : null) : null)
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
}

/** Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time. */
/** @caps (!io !fs !exec !actors !try) */
export function xalRunSelfTestIn(opts: ReadonlyMap<string, unknown>, tmpDir: string): bigint {
  const t0 = sysTimeNs();
  const leanBin = xalResolveLean(al_map_get_or(opts, "lean", null));
  const njobs = al_map_get_or(opts, "jobs", 6n);
  const allOk = (
    ((leanBin === null) || (njobs <= 1n))
      ? xalRunSelfTestSerial(leanBin, tmpDir)
      : xalRunSelfTestParallel(leanBin, tmpDir, njobs)
  );
  const ms = xalFormatMs((sysTimeNs() - t0));
  print(
    ("SELF-TEST " + (
      al_truthy(allOk)
        ? ((leanBin === null) ? "PASSED WITH 13 SKIPPED CHECKS (lean not found)" : "ALL PASSED")
        : "FAILED"
    ) + " in " + ms + " ms" + (
      (leanBin === null)
        ? " (13 lean-dependent checks SKIPPED: lean not found; they are NOT counted as PASS)"
        : ""
    ))
  );
  if (al_truthy(allOk)) {
    return 0n;
  } else {
    return 1n;
  }
}

/** Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally. */
/** @caps (!io !fs !exec !actors !try) */
export function xalRunSelfTest(opts: unknown): unknown {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
      "_",
      "/tmp/alien-lean-test.XXXXXXXX"
    ],
    ""
  );
  const tmpDir = xalTrimRight(nth(1n, ex));
  if (((!(head(ex) === 0n)) || (al_len(tmpDir) === 0n))) {
    return xalErr("could not create private Lean self-test directory");
  } else {
    const result = xaTry(
      (() => {
        return xalRunSelfTestIn(opts, tmpDir);
      })
    );
    const cleanup = sysExec(["/usr/bin/rm", "-rf", "--", tmpDir], "");
    if ((!(head(cleanup) === 0n))) {
      return xalErr("could not remove private Lean self-test directory");
    } else if (al_eq(al_at(result, 0n), sym("ok"))) {
      return al_at(result, 1n);
    } else {
      return xalErr(("Lean self-test failed: " + formatSexp(al_at(result, 1n))));
    }
  }
}

/** Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0. */
/** @caps !io */
export function xalPrintHelp(): unknown {
  print("Alien -> Lean 4 Mechanized Pure AST Extractor");
  print("");
  print("Usage: alien-lean [options]");
  print("  --file <in.aln>      Input pure Alien source file to translate");
  print("  --out <out.lean>     Output Lean 4 file path (default: stdout)");
  print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)");
  print("  --lean <path>        Explicit lean4 binary path for --self-test");
  print("  --jobs <N>           Parallel lean workers for --self-test (1..16, default: 6)");
  print("  --stats              Print LEAN stats line");
  print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)");
  print("  --help, -h           Show this help message");
  return 0n;
}

/** Builds the default CLI options map (`module="AlienExtracted"`, `jobs=6`). */
export function xalDefaultOpts(): ReadonlyMap<string, unknown> {
  return mapPut(mapPut(new Map(), "module", "AlienExtracted"), "jobs", 6n);
}

/** Consumes a required string argument following a CLI flag and resumes argument parsing. */
export function xalTakeStr(flag: string, rest: XalStrList, opts: ReadonlyMap<string, unknown>, key: string): XalResPair {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xalParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`. */
export function xalParseJobsStr(s: string): unknown {
  const n = al_len(s);
  if (((n === 0n) || (!(al_truthy(xalAllDigits(s, 0n, n)))))) {
    return null;
  } else {
    const v = al_int(s);
    if (((v >= 1n) && (v <= 16n))) {
      return al_wrap((0n + v));
    } else {
      return null;
    }
  }
}

/** Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values. */
export function xalTakeJobs(rest: XalStrList, opts: ReadonlyMap<string, unknown>): XalResPair {
  if ((rest === null)) {
    return cons(null, cons("missing value for --jobs", 2n));
  } else {
    const v = xalParseJobsStr(head(rest));
    if ((v === null)) {
      return cons(null, cons(("invalid --jobs value (expected integer 1..16): " + head(rest)), 2n));
    } else {
      return xalParseArgsLoop(tail(rest), mapPut(opts, "jobs", v));
    }
  }
}

/** Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic. */
export function xalParseArgsLoop(args: XalStrList, opts: ReadonlyMap<string, unknown>): XalResPair {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xalParseArgsLoop(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--file")) {
      return xalTakeStr(a, rest, opts, "file");
    } else if (al_equal(a, "--out")) {
      return xalTakeStr(a, rest, opts, "out");
    } else if (al_equal(a, "--module")) {
      return xalTakeStr(a, rest, opts, "module");
    } else if (al_equal(a, "--lean")) {
      return xalTakeStr(a, rest, opts, "lean");
    } else if (al_equal(a, "--jobs")) {
      return xalTakeJobs(rest, opts);
    } else if (al_equal(a, "--stats")) {
      return xalParseArgsLoop(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--self-test")) {
      return xalParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--")) {
      return cons(true, opts);
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`. */
export function xalFormatStats(dcnt: unknown, pureOk: unknown, lcnt: unknown, ms: unknown): unknown {
  return ("LEAN defuns=" + String(dcnt) + " pure_ok=" + (al_truthy(pureOk) ? "t" : "nil") + " lean_lines=" + String(lcnt) + " ms=" + String(ms));
}

/** Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats. */
/** @caps (!io !fs) */
export function xalRunExtractFile(opts: ReadonlyMap<string, unknown>): bigint {
  const inPath = al_map_get_or(opts, "file", null);
  if ((inPath === null)) {
    return xalErr("missing --file <in.aln> (or pass --self-test / --help)");
  } else if ((!al_truthy(xalRegularFileP(inPath)))) {
    return xalErr(("input file not found: " + inPath));
  } else {
    const t0 = sysTimeNs();
    const pres = xalParseLispGuarded(readFile(inPath));
    if ((head(pres) === null)) {
      return xalErr(("parse error in " + inPath + ": " + tail(pres)));
    } else {
      const modName = al_map_get_or(opts, "module", "AlienExtracted");
      const outPath = al_map_get_or(opts, "out", null);
      const wantStats = al_map_get_or(opts, "stats", null);
      const [ok, res, dcnt, lcnt] = xalTranslateProgram(tail(pres), modName);
      if ((ok === null)) {
        return xalErr(res);
      } else {
        const ms = xalMsSince(t0);
        const stLine = xalFormatStats(dcnt, true, lcnt, ms);
        if ((!(outPath === null))) {
          writeFile(outPath, res);
          if (al_truthy(wantStats)) {
            print(stLine);
          }
        } else {
          xalWriteStdout(res);
          if (al_truthy(wantStats)) {
            xalWriteStderr((stLine + "\n"));
          }
        }
        return 0n;
      }
    }
  }
}

/** Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, and single-file Lean 4 extraction. */
/** @caps (!io !fs !exec !actors !try) */
export function xaCliMain(): unknown {
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xalErr("no arguments given (use --help for usage)");
  } else {
    const pres = xalParseArgsLoop(args, xalDefaultOpts());
    if ((head(pres) === null)) {
      if (pairp(tail(pres))) {
        return xalErrCode(head(tail(pres)), tail(tail(pres)));
      } else {
        return xalErr(tail(pres));
      }
    } else {
      const opts = tail(pres);
      if (al_truthy(opts.get("help"))) {
        return xalPrintHelp();
      } else if (al_truthy(opts.get("self-test"))) {
        return xalRunSelfTest(opts);
      } else {
        return xalRunExtractFile(opts);
      }
    }
  }
}

