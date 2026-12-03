// [Alien pure view (ts) | 566 fns, 0 structs | 50 effectful]
// effects: sys-exec=12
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

/** Hygienic Result short-circuiting binders for (cons t val) / (cons nil err). */
// macro
export function xaoLetOk(bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((body === null)) {
      return null;
    } else if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xao-let-ok"), tail(bnds), ...body]]]];
  }
}

/** Hygienic Result short-circuiting binder that invokes a custom error handler on failure. */
// macro
export function xaoLetOkOr(errFn: unknown, bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((body === null)) {
      return null;
    } else if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [errFn, [sym("cdr"), sym("res#")]], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xao-let-ok-or"), errFn, tail(bnds), ...body]]]];
  }
}

/** Checked fixnum binary constant-folding helper (single-eval, zero capture). */
// macro
export function xaoFoldFxBin(op: unknown, a: unknown, b: unknown): unknown {
  return [sym("let"), [[sym("a#"), a], [sym("b#"), b]], [sym("if"), [sym("and"), [sym("xao-fixnum-fits"), sym("a#")], [sym("xao-fixnum-fits"), sym("b#")]], [sym("xao-fold-fixnum-result"), [op, sym("a#"), sym("b#")]], [sym("cons"), null, null]]];
}

/** Concise law builder: quotes name, vars, lhs, rhs, fwd-pure, bwd-pure. */
// macro
export function xaoDefLaw(name: unknown, isBidi: unknown, vars: unknown, lhs: unknown, rhs: unknown, ...opts: readonly unknown[]): unknown {
  const fp = al_list_head_or(opts, null);
  const bp = ((pairp(opts) && pairp(tail(opts))) ? head(tail(opts)) : null);
  const fr = ((pairp(opts) && pairp(tail(opts)) && pairp(tail(tail(opts)))) ? nth(2n, opts) : null);
  const br = (
    (pairp(opts) && pairp(tail(opts)) && pairp(tail(tail(opts))) && pairp(tail(tail(tail(opts)))))
      ? nth(3n, opts)
      : null
  );
  return [sym("xao-make-law-ex"), [sym("quote"), name], isBidi, [sym("quote"), vars], [sym("quote"), lhs], [sym("quote"), rhs], [sym("quote"), fp], [sym("quote"), bp], fr, br];
}

/** Eager self-test runner (runs every form without short-circuiting) + kept check. */
// macro
export function xaoAllPass(...forms: readonly unknown[]): unknown {
  if ((forms === null)) {
    return [sym("not"), null];
  } else if ((tail(forms) === null)) {
    return head(forms);
  } else {
    return [sym("let"), [[sym("ok#"), head(forms)], [sym("rest#"), [sym("xao-all-pass"), ...tail(forms)]]], [sym("and"), sym("ok#"), sym("rest#")]];
  }
}

/** Self-test helper asserting that an expression survives optimization unchanged. */
// macro
export function xaoStKept(name: unknown, expr: unknown, laws: unknown): unknown {
  return [sym("let"), [[sym("e#"), expr]], [sym("xao-st-check-opt"), name, sym("e#"), sym("e#"), laws]];
}

/**
 * Discovered pure macro (via alien-fmt --discover-macros)
 * Check that a form is a proper list of an exact length.
 */
// macro
export function xaoListLenEq(xs: unknown, n: unknown): unknown {
  return [sym("fx="), [sym("xao-proper-list-len"), xs], n];
}

/** List of strings. */
export type XaoStrList = readonly string[];

/** List of symbols. */
export type XaoSymList = readonly string[];

/** List of integer e-node / e-class IDs. */
export type XaoIntList = readonly bigint[];

/** List of rewrite guard requirements ((var . kind) pairs). */
export type XaoReqList = readonly [string, string][];

/** Set of string keys (type parameter scopes, seen theorem/binder names, visited module paths). */
export type XaoStrSet = ReadonlyMap<string, boolean>;

/** Unique linear builder for string sets. */
export type XaoUniqStrSet = ReadonlyMap<string, boolean>;

/** Set of symbol keys (built-in law names, relevant ops, impure functions, macro names). */
export type XaoSymSet = ReadonlyMap<string, boolean>;

/** Unique linear builder for symbol sets. */
export type XaoUniqSymSet = ReadonlyMap<string, boolean>;

/** Lexical/top-level shadow set holding symbols including `t` (statically `bool`). */
export type XaoShadowSet = ReadonlyMap<unknown, boolean>;

/** Unique linear builder for lexical/top-level shadow sets. */
export type XaoUniqShadowSet = ReadonlyMap<unknown, boolean>;

/** Set of integer node/class IDs (reduced markers, visited extraction classes). */
export type XaoIntSet = ReadonlyMap<bigint, boolean>;

/** Unique linear builder for integer ID sets. */
export type XaoUniqIntSet = ReadonlyMap<bigint, boolean>;

/** Union-find parent table mapping e-node/e-class IDs to parent IDs. */
export type XaoIntMap = ReadonlyMap<bigint, bigint>;

/** Unique linear builder for union-find parent tables. */
export type XaoUniqIntMap = ReadonlyMap<bigint, bigint>;

/** Substitution environment mapping pattern variable symbols to e-class/e-node IDs. */
export type XaoSymIntMap = ReadonlyMap<string, bigint>;

/** Unique linear builder for pattern-variable-to-ID environments. */
export type XaoUniqSymIntMap = ReadonlyMap<string, bigint>;

/** Symbol-keyed map to strings (Lean 4 certificate variable-to-term environment). */
export type XaoSymStrMap = ReadonlyMap<string, string>;

/** Symbol-keyed map to arbitrary values (known int/fix/list var info, sexp substitution envs, pred envs). */
export type XaoSymAnyMap = ReadonlyMap<string, unknown>;

/** Name-indexed map of compiled rewrite law vectors. */
export type XaoLawMap = ReadonlyMap<string, readonly unknown[]>;

/** Unique linear builder for name-indexed law maps. */
export type XaoUniqLawMap = ReadonlyMap<string, readonly unknown[]>;

/** E-graph raw node table mapping e-node IDs to node-data vectors. */
export type XaoRawTable = ReadonlyMap<bigint, readonly unknown[]>;

/** E-graph hash-cons table mapping canonical e-nodes to canonical e-node IDs. */
export type XaoHconsMap = ReadonlyMap<unknown, bigint>;

/** Unique linear builder for e-graph hash-cons tables. */
export type XaoUniqHconsMap = ReadonlyMap<unknown, bigint>;

/** E-graph class membership table mapping root class IDs to member node ID lists. */
export type XaoClassMap = ReadonlyMap<bigint, XaoIntList>;

/** Unique linear builder for e-graph class membership tables. */
export type XaoUniqClassMap = ReadonlyMap<bigint, XaoIntList>;

/** Operator index mapping operator symbols to lists of canonical e-node IDs. */
export type XaoOpnidsMap = ReadonlyMap<string, XaoIntList>;

/** Unique linear builder for operator-to-node-ID indices. */
export type XaoUniqOpnidsMap = ReadonlyMap<string, XaoIntList>;

/** Operator index mapping operator symbols to lists of directed rewrite rule vectors. */
export type XaoOpRulesMap = ReadonlyMap<string, readonly (readonly unknown[])[]>;

/** Bellman-Ford extraction cost table mapping root class IDs to (cost . best-nid) pairs. */
export type XaoCostMap = ReadonlyMap<bigint, [bigint, bigint]>;

/** Unique linear builder for extraction cost tables. */
export type XaoUniqCostMap = ReadonlyMap<bigint, [bigint, bigint]>;

/** Proof-graph adjacency table mapping e-node IDs to incident edge records. */
export type XaoAdjMap = ReadonlyMap<bigint, readonly (readonly unknown[])[]>;

/** Unique linear builder for proof-graph adjacency tables. */
export type XaoUniqAdjMap = ReadonlyMap<bigint, readonly (readonly unknown[])[]>;

/** BFS parent table mapping visited e-node IDs to (parent-nid . (fwd-p . edge)) records. */
export type XaoBfsParMap = ReadonlyMap<bigint, [bigint, [boolean, readonly unknown[]]]>;

/** Unique linear builder for BFS parent tables. */
export type XaoUniqBfsParMap = ReadonlyMap<bigint, [bigint, [boolean, readonly unknown[]]]>;

/** Module export table mapping lowercased module names to exported shadow symbol sets. */
export type XaoModExports = ReadonlyMap<string, XaoShadowSet>;

/** CLI options map keyed by option name strings. */
export type XaoOptsMap = ReadonlyMap<string, unknown>;

/** Write text to stdout without duplicating a trailing newline. */
/** @caps !io */
export function xaoWriteStdout(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/** Write text to stderr, falling back to stdout if /dev/stderr is absent. */
/** @caps (!io !fs) */
export function xaoWriteStderr(s: string): unknown {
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
    return xaoWriteStdout(s);
  }
}

/** Report a fatal xa_opt CLI error to stderr and return exit code 1. */
/** @caps (!io !fs) */
export function xaoErr(msg: string): bigint {
  xaoWriteStderr(("xa_opt: error: " + msg + "\n"));
  return 1n;
}

/** Tail-recursively prepend reversed list elements onto a tail (proper list or dotted atom) without stack growth. */
export function xaoRevAppend(rxs: unknown, tail_2: unknown): unknown {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xaoRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Concatenate two proper lists in O(n) via tail-recursive reverse-append. */
export function xaoAppendFast<A>(xs: readonly A[], ys: readonly A[]): readonly A[] {
  return xaoRevAppend(reverse(xs), ys);
}

/** Check that a value is a proper list whose every element satisfies a checked predicate. */
export function xaoProperListAllP(xs: unknown, pred: ((a0: unknown) => boolean)): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(pred(head(xs))))) {
    return xaoProperListAllP(tail(xs), pred);
  } else {
    return null;
  }
}

/** Tail-recursive proper-list length counter returning -1 on dotted lists. */
export function xaoProperListLenLoop(xs: unknown, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xaoProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Return the length of a proper list, or -1 if the value is improper/dotted. */
export function xaoProperListLen(xs: unknown): bigint {
  return xaoProperListLenLoop(xs, 0n);
}

/** Return true if a value is a non-nil symbol. */
export function xaoNonNilSymP(x: unknown): boolean {
  return (symbolp(x) && al_bool((!(x === null))));
}

/** Verify that every element of a proper list is a symbol (used for law variable lists). */
export function xaoAllSymbolsP(xs: unknown): boolean {
  return xaoProperListAllP(xs, symbolp);
}

/** Verify that every element of a proper list is a non-nil symbol (for function and type parameter headers). */
export function xaoAllNonNilSymsP(xs: unknown): boolean {
  return xaoProperListAllP(xs, xaoNonNilSymP);
}

/** Validate a def/def-/defun/defun-local header: a non-nil symbol or a proper list (name tp1 ...) of non-nil symbols. */
export function xaoFnHdrValidP(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return true;
  } else if ((pairp(hdr) &&
    al_truthy(xaoProperListP(hdr)) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    pairp(tail(hdr)) &&
    al_truthy(xaoAllNonNilSymsP(tail(hdr))))) {
    return true;
  } else {
    return null;
  }
}

/** Extract the function name symbol from a plain or parameterized (name tp1 ...) function header, or nil if invalid. */
export function xaoFnHdrName(hdr: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return hdr;
  } else if ((pairp(hdr) &&
    al_truthy(xaoProperListP(hdr)) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    pairp(tail(hdr)) &&
    al_truthy(xaoAllNonNilSymsP(tail(hdr))))) {
    return head(hdr);
  } else {
    return null;
  }
}

/** Extract the explicit type parameter list from a parameterized (name tp1 ...) function header, or nil. */
export function xaoFnHdrTparams(hdr: unknown): unknown {
  if ((pairp(hdr) &&
    al_truthy(xaoProperListP(hdr)) &&
    symbolp(head(hdr)) &&
    (!(head(hdr) === null)) &&
    pairp(tail(hdr)) &&
    al_truthy(xaoAllNonNilSymsP(tail(hdr))))) {
    return tail(hdr);
  } else {
    return null;
  }
}

/** Prepend an element onto a list only if not already present (preserving membership uniqueness). */
export function xaoAddUniqElem<A>(x: A, xs: readonly A[]): readonly A[] {
  if (al_truthy(member(x, xs))) {
    return xs;
  } else {
    return cons(x, xs);
  }
}

/** Prepend a symbol onto a list only if not already present. */
export function xaoAddUniqSym(s: string, xs: XaoSymList): XaoSymList {
  return xaoAddUniqElem(s, xs);
}

/** Check whether an integer falls within Alien's signed 61-bit tagged fixnum range. */
export function xaoFixnumFits(n: unknown): unknown {
  return (numberp(n) && (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n))));
}

/** Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp. */
/** @caps !io */
export function xaoMsSince(t0: unknown): unknown {
  const dt = (sysTimeNs() - t0);
  if ((dt < 0n)) {
    return 0n;
  } else {
    return al_div(dt, 1000000n);
  }
}

/** Format a nanosecond duration as milliseconds with one decimal place. */
export function xaoFormatMs(dtNs: unknown): unknown {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Accumulate an unsigned decimal integer from ASCII digit bytes, returning nil on invalid bytes. */
export function xaoParseUintLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaoParseUintLoop(s, al_wrap((i + 1n)), n, ((acc * 10n) + al_wrap((c - 48n))));
    } else {
      return null;
    }
  }
}

/** Parse a non-empty unsigned decimal string for CLI integer flags (--iters, --node-cap). */
export function xaoParseUint(s: unknown): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else {
    return xaoParseUintLoop(s, 0n, n, 0n);
  }
}

/** Find the index of the final '/' byte in a path string, or -1 if none. */
export function xaoLastSlash(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xaoLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Return the parent directory of a file path (used to locate sibling imported modules). */
export function xaoDirname(path: unknown): unknown {
  const n = al_len(path);
  const idx = xaoLastSlash(path, al_wrap((n - 1n)));
  if ((idx < 0n)) {
    return ".";
  } else if ((idx === 0n)) {
    return "/";
  } else {
    return al_sub(path, 0n, idx);
  }
}

/** Join a directory path and filename with a single slash separator. */
export function xaoPathJoin(dir: unknown, name: unknown): unknown {
  const n = al_len(dir);
  if ((n === 0n)) {
    return name;
  } else if ((al_at(dir, -1n) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Return true if path exists and is not a directory according to sys-stat. */
/** @caps !fs-ro */
export function xaoRegularFileP(path: unknown): unknown {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(al_truthy(nth(3n, st))))));
}

/** Stat a path safely under xa-try, returning #(ok stat) on success or #(err msg) on I/O errors (EACCES/ELOOP). */
/** @caps (!fs-ro !try) */
export function xaoTryStat(path: string): unknown {
  return xaTry(
    (() => {
      return sysStat(path);
    })
  );
}

/** Probe whether path is an existing regular file, returning t, nil, or 'err on a stat I/O failure. */
/** @caps (!fs-ro !try) */
export function xaoModFileProbe(path: string): unknown {
  const r = xaoTryStat(path);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return sym("err");
  } else {
    const st = al_at(r, 1n);
    return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 32768n)));
  }
}

/** Return true if path exists and is a regular file (S_IFREG) according to sys-stat. */
/** @caps (!fs-ro !try) */
export function xaoModFileP(path: string): boolean {
  return al_eq(xaoModFileProbe(path), true);
}

/** Return true if path exists and is a directory according to sys-stat, failing closed on stat I/O errors. */
/** @caps (!fs-ro !try) */
export function xaoDirP(path: string): boolean {
  const r = xaoTryStat(path);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const st = al_at(r, 1n);
    return (al_bool((!(st === null))) && al_bool((!(nth(3n, st) === null))));
  }
}

/** Byte-scan loop checking for ASCII control bytes (< 32 or 127) in CLI paths. */
export function xaoHasBadPathCtrlLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (((c < 32n) || (c === 127n))) {
      return true;
    } else {
      return xaoHasBadPathCtrlLoop(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Return true if a CLI path contains ASCII control bytes. */
export function xaoHasBadPathCtrlP(s: string): boolean {
  return xaoHasBadPathCtrlLoop(s, 0n, al_len(s));
}

/** Validate every --lib-dir entry is non-empty, control-char-free, and an existing directory; return nil or an error message. */
/** @caps (!fs-ro !try) */
export function xaoValidateLibDirs(dirs: XaoStrList): unknown {
  if ((dirs === null)) {
    return null;
  } else {
    const ld = head(dirs);
    if (((al_len(ld) === 0n) || al_truthy(xaoHasBadPathCtrlP(ld)))) {
      return ("--lib-dir is invalid: " + ld);
    } else if ((!al_truthy(xaoDirP(ld)))) {
      return ("--lib-dir is not an existing directory: " + ld);
    } else {
      return xaoValidateLibDirs(tail(dirs));
    }
  }
}

/** Return true if path is a regular file with at least one execute permission bit set. */
/** @caps !fs-ro */
export function xaoExecutableP(path: unknown): unknown {
  const st = sysStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Push vector elements in reverse index order onto an explicit traversal stack. */
export function xaoPushVecElems<A>(v: readonly A[], idx: bigint, stk: readonly A[]): readonly A[] {
  if ((idx < 0n)) {
    return stk;
  } else {
    return xaoPushVecElems(v, al_wrap((idx - 1n)), cons(al_at(v, idx), stk));
  }
}

/** Iterative AST leaf-and-node counter treating quoted forms as atomic leaves. */
export function xaoAstSizeLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const cur = head(stk);
    const rem = tail(stk);
    if ((!pairp(cur))) {
      return xaoAstSizeLoop(rem, al_wrap((acc + 1n)));
    } else if ((symbolp(head(cur)) && al_eq(head(cur), sym("quote")))) {
      return xaoAstSizeLoop(rem, al_wrap((acc + 1n)));
    } else {
      return xaoAstSizeLoop(xaoRevAppend(cur, rem), acc);
    }
  }
}

/** Compute the AST node count of a single expression for cost and stats reporting. */
export function xaoAstSize(expr: unknown): unknown {
  return xaoAstSizeLoop([expr], 0n);
}

/** Sum AST node counts across a list of top-level forms. */
export function xaoProgAstSizeLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    return xaoProgAstSizeLoop(tail(forms), al_wrap((acc + xaoAstSize(head(forms)))));
  }
}

/** Compute total AST node count across an entire program for --stats. */
export function xaoProgAstSize(forms: unknown): unknown {
  return xaoProgAstSizeLoop(forms, 0n);
}

/**
 * f64 literals. The e-graph hash-conses leaves with `equal`, which identifies 0.0 with -0.0 (and never matches NaN), so
 * a raw f64 atom would let two different literals share one e-class. Literals are therefore carried through the
 * optimizer as the pure private call (%f64 "<canonical text>") -- distinct text, distinct leaf -- and turned back into
 * f64 atoms by xao-fl-dec before anything is printed. No built-in law rewrites an f64 expression: every arithmetic law
 * demands a proven fixnum/integer operand, and the folder only folds integer literals.
 */
export function xaoFlEnc(s: unknown): unknown {
  return [sym("%f64"), f64ToStr(f64(s))];
}

/** Recognize the internal (%f64 "<text>") wrapper used to keep float leaves distinct in the e-graph. */
export function xaoFlFormP(x: unknown): unknown {
  return (
    pairp(x) &&
    (
      al_eq(head(x), sym("%f64")) &&
      (pairp(tail(x)) && (stringp(head(tail(x))) && al_bool((tail(tail(x)) === null))))
    )
  );
}

/**
 * The encoding must be unforgeable: user symbols whose name starts with "%f64" are escaped by inserting a "~" after that
 * prefix ("%f64" -> "%f64~", "%f64~" -> "%f64~~", "%f64x" -> "%f64~x"), so the bare symbol %f64 (and the print-time
 * sentinels %f64pinf / %f64ninf) can only ever come from the encoder itself. Escaping is injective and undone on decode.
 */
export function xaoF64PfxP(n: unknown, k: unknown): unknown {
  return (
    stringp(n) &&
    (
      al_bool((al_len(n) >= k)) &&
      (
        al_bool((al_at(n, 0n) === 37n)) &&
        (
          al_bool((al_at(n, 1n) === 102n)) &&
          (
            al_bool((al_at(n, 2n) === 54n)) &&
            (al_bool((al_at(n, 3n) === 52n)) && (al_bool((k === 4n)) || al_bool((al_at(n, 4n) === 126n))))
          )
        )
      )
    )
  );
}

/** Fast byte-scan helper looking for any `%f64` substring starting at `i` via `bytes-find-byte` on `'%'`. */
export function xaoStrHasF64PfxLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((al_wrap((i + 4n)) > n)) {
    return null;
  } else {
    const hit = bytesFindByte(s, i, 37n);
    if (((hit < 0n) || (al_wrap((hit + 4n)) > n))) {
      return null;
    } else if (((al_at(s, al_wrap((hit + 1n))) === 102n) &&
      (al_at(s, al_wrap((hit + 2n))) === 54n) &&
      (al_at(s, al_wrap((hit + 3n))) === 52n))) {
      return true;
    } else {
      return xaoStrHasF64PfxLoop(s, al_wrap((hit + 1n)), n);
    }
  }
}

/** Quick pre-check for whether serialized text contains `%f64` so the print-mode float fixup pass can be skipped when absent. */
export function xaoStrHasF64PfxP(s: unknown): unknown {
  return xaoStrHasF64PfxLoop(s, 0n, al_len(s));
}

/** Escape user symbols starting with "%f64" by inserting '~' so the internal float wrapper is unforgeable. */
export function xaoEscSym(x: unknown): unknown {
  const n = String(x);
  if (al_truthy(xaoF64PfxP(n, 4n))) {
    return stringToSymbol(("%f64~" + al_sub(n, 4n, al_len(n))));
  } else {
    return x;
  }
}

/** Undo the "%f64~" escape on user symbols when decoding ASTs back to external form. */
export function xaoUnescSym(x: unknown): unknown {
  const n = String(x);
  if (al_truthy(xaoF64PfxP(n, 5n))) {
    return stringToSymbol(("%f64" + al_sub(n, 5n, al_len(n))));
  } else {
    return x;
  }
}

/**
 * Decoders. mode 1 ("compare"): real f64 atoms (inf included), symbols unescaped -- equals the compiler reader's output.
 * mode 0 ("print"): +-inf become the symbols %f64pinf / %f64ninf and escaped symbols stay escaped; xao-format-out then
 * prints and rewrites those tokens to the literals 1e999 / -1e999 (format-program would print a bare, unreadable inf).
 */
export function xaoFlLit(text: unknown, mode: unknown): unknown {
  if (((mode === 0n) && al_equal(text, "inf"))) {
    return sym("%f64pinf");
  } else if (((mode === 0n) && al_equal(text, "-inf"))) {
    return sym("%f64ninf");
  } else {
    return f64(text);
  }
}

/** Check whether any element of a vector AST node requires float-wrapper decoding or `%f64~` symbol unescaping. */
export function xaoNeedsDecVecP(v: unknown, i: unknown, mode: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else if (al_truthy(xaoNeedsDecLoop([al_at(v, i)], mode))) {
    return true;
  } else {
    return xaoNeedsDecVecP(v, al_wrap((i - 1n)), mode);
  }
}

/** Worklist scan checking whether an AST contains any `%f64` float wrapper (or escaped `%f64~` symbol in compare mode) so unchanged trees avoid rebuilding. */
export function xaoNeedsDecLoop(stk: unknown, mode: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (al_truthy(xaoFlFormP(x))) {
      return true;
    } else if (pairp(x)) {
      return xaoNeedsDecLoop(cons(head(x), cons(tail(x), rem)), mode);
    } else if (vecp(x)) {
      if (al_truthy(xaoNeedsDecVecP(x, al_wrap((al_len(x) - 1n)), mode))) {
        return true;
      } else {
        return xaoNeedsDecLoop(rem, mode);
      }
    } else if (((mode === 1n) && symbolp(x) && al_truthy(xaoF64PfxP(String(x), 5n)))) {
      return true;
    } else {
      return xaoNeedsDecLoop(rem, mode);
    }
  }
}

/** Decode (%f64 ...) wrappers and escaped symbols across a proper or dotted list. */
export function xaoFlDecList(x: unknown, acc: unknown, mode: unknown): unknown {
  if (al_truthy(xaoFlFormP(x))) {
    return xaoRevAppend(acc, xaoFlLit(head(tail(x)), mode));
  } else if (pairp(x)) {
    return xaoFlDecList(tail(x), cons(xaoFlDecMCore(head(x), mode), acc), mode);
  } else {
    return xaoRevAppend(acc, xaoFlDecMCore(x, mode));
  }
}

/** Decode (%f64 ...) wrappers and escaped symbols across every element of a vector literal. */
export function xaoFlDecVec(v: unknown, i: unknown, acc: unknown, mode: unknown): unknown {
  if ((i < 0n)) {
    return vec(...acc);
  } else {
    return xaoFlDecVec(v, al_wrap((i - 1n)), cons(xaoFlDecMCore(al_at(v, i), mode), acc), mode);
  }
}

/** Recursively decode `(%f64 <text>)` wrappers back into `f64` literals (or print sentinels) and unescape `%f64~` symbols in compare mode. */
export function xaoFlDecMCore(x: unknown, mode: unknown): unknown {
  if (al_truthy(xaoFlFormP(x))) {
    return xaoFlLit(head(tail(x)), mode);
  } else if (pairp(x)) {
    return xaoFlDecList(x, null, mode);
  } else if (vecp(x)) {
    return xaoFlDecVec(x, al_wrap((al_len(x) - 1n)), null, mode);
  } else if (((mode === 1n) && symbolp(x))) {
    return xaoUnescSym(x);
  } else {
    return x;
  }
}

/** Recursively decode internal float wrappers and symbol escapes in compare (1) or print (0) mode. */
export function xaoFlDecM(x: unknown, mode: unknown): unknown {
  if (al_truthy(xaoNeedsDecLoop([x], mode))) {
    return xaoFlDecMCore(x, mode);
  } else {
    return x;
  }
}

/** Decode an optimizer AST back into compiler-equivalent S-expressions with real f64 atoms. */
export function xaoFlDec(x: unknown): unknown {
  return xaoFlDecM(x, 1n);
}

/**
 * ---- print-back: format-program on the print-mode tree, then a string/|sym|-aware token rewrite ----
 * Return true if a byte delimits S-expression atoms during print-back token fixup.
 */
export function xaoTokDelimP(c: unknown): unknown {
  return (
    al_bool((c === 32n)) ||
    (
      al_bool((c === 9n)) ||
      (
        al_bool((c === 10n)) ||
        (
          al_bool((c === 13n)) ||
          (
            al_bool((c === 40n)) ||
            (
              al_bool((c === 41n)) ||
              (
                al_bool((c === 59n)) ||
                (
                  al_bool((c === 34n)) ||
                  (al_bool((c === 39n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Advance past a line comment up to the terminating newline or end of text. */
export function xaoSkipComment(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) === 10n)) {
    return i;
  } else {
    return xaoSkipComment(s, al_wrap((i + 1n)), n);
  }
}

/** Scan forward to the next delimiter byte to isolate one printed atom token. */
export function xaoTokEnd(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (!(al_truthy(xaoTokDelimP(al_at(s, i))))))) {
    return xaoTokEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Scan past a double-quoted string literal (honoring backslash escapes) during print-back fixup. */
export function xaoStrEnd(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) === 92n)) {
    return xaoStrEnd(s, al_wrap((i + 2n)), n);
  } else if ((al_at(s, i) === 34n)) {
    return al_wrap((i + 1n));
  } else {
    return xaoStrEnd(s, al_wrap((i + 1n)), n);
  }
}

/** Scan past a |...| bar-quoted symbol (honoring backslash escapes), returning -1 if unterminated. */
export function xaoBarEnd(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === 92n)) {
    return xaoBarEnd(s, al_wrap((i + 2n)), n);
  } else if ((al_at(s, i) === 124n)) {
    return al_wrap((i + 1n));
  } else {
    return xaoBarEnd(s, al_wrap((i + 1n)), n);
  }
}

/** Rewrite print-mode inf sentinels to readable 1e999/-1e999 literals and unescape %f64~ atoms. */
export function xaoRewriteAtom(tok: unknown): unknown {
  if (al_equal(tok, "%f64pinf")) {
    return "1e999";
  } else if (al_equal(tok, "%f64ninf")) {
    return "-1e999";
  } else if (al_truthy(xaoF64PfxP(tok, 5n))) {
    return ("%f64" + al_sub(tok, 5n, al_len(tok)));
  } else {
    return tok;
  }
}

/** Append the pending unmodified source slice followed by a rewritten token into the string-builder accumulator. */
export function xaoFixupFlush(s: unknown, start: unknown, end: unknown, repl: unknown, acc: unknown): unknown {
  const acc1 = ((end > start) ? cons(al_sub(s, start, end), acc) : acc);
  return cons(repl, acc1);
}

/** String- and |sym|-aware post-pass rewriting print-mode float sentinels without altering literal text. */
export function xaoFixupLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (start === 0n))) {
      return s;
    } else {
      const acc1 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return bytesConcat(reverse(acc1));
    }
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return xaoFixupLoop(s, xaoStrEnd(s, al_wrap((i + 1n)), n), n, start, acc);
    } else if ((c === 59n)) {
      return xaoFixupLoop(s, xaoSkipComment(s, al_wrap((i + 1n)), n), n, start, acc);
    } else if ((c === 124n)) {
      const e = xaoBarEnd(s, al_wrap((i + 1n)), n);
      if ((e < 0n)) {
        return xaoFixupLoop(s, n, n, start, acc);
      } else if (((al_wrap((e - i)) >= 7n) &&
        (al_at(s, al_wrap((i + 1n))) === 37n) &&
        (al_at(s, al_wrap((i + 2n))) === 102n) &&
        (al_at(s, al_wrap((i + 3n))) === 54n) &&
        (al_at(s, al_wrap((i + 4n))) === 52n) &&
        (al_at(s, al_wrap((i + 5n))) === 126n))) {
        const repl = ("|%f64" + al_sub(s, al_wrap((i + 6n)), al_wrap((e - 1n))) + "|");
        return xaoFixupLoop(s, e, n, e, xaoFixupFlush(s, start, i, repl, acc));
      } else {
        return xaoFixupLoop(s, e, n, start, acc);
      }
    } else if (al_truthy(xaoTokDelimP(c))) {
      return xaoFixupLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else if ((c === 37n)) {
      const e = xaoTokEnd(s, i, n);
      const tok = al_sub(s, i, e);
      const rtok = xaoRewriteAtom(tok);
      if (al_eq(rtok, tok)) {
        return xaoFixupLoop(s, e, n, start, acc);
      } else {
        return xaoFixupLoop(s, e, n, e, xaoFixupFlush(s, start, i, rtok, acc));
      }
    } else {
      return xaoFixupLoop(s, xaoTokEnd(s, i, n), n, start, acc);
    }
  }
}

/** Render optimized AST forms to readable Alien source with exact f64 and escaped-symbol round-tripping. */
export function xaoFormatOut(forms: unknown): unknown {
  const txt = formatProgram(xaoFlDecM(forms, 0n));
  if (al_truthy(xaoStrHasF64PfxP(txt))) {
    return xaoFixupLoop(txt, 0n, al_len(txt), 0n, null);
  } else {
    return txt;
  }
}

/**
 * Reader: the compiler's own builtin parse-lisp (authoritative: |...| symbols, strings, comments, #( ), quotes, dots and
 * f64 literals all tokenize exactly as the compiler does). f64 atoms are then carried as (%f64 "text") leaves (see above).
 */
export function xaoNeedsEncVecP(v: unknown, i: unknown, checkSym: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else if (al_truthy(xaoNeedsEncLoop([al_at(v, i)], checkSym))) {
    return true;
  } else {
    return xaoNeedsEncVecP(v, al_wrap((i - 1n)), checkSym);
  }
}

/** Worklist scan checking whether an AST contains any `f64` value (or `%f64`-prefixed symbol when `check-sym` is set) so float-free trees skip encoding. */
export function xaoNeedsEncLoop(stk: unknown, checkSym: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      return xaoNeedsEncLoop(cons(head(x), cons(tail(x), rem)), checkSym);
    } else if (f64p(x)) {
      return true;
    } else if ((al_truthy(checkSym) && symbolp(x))) {
      if (al_truthy(xaoF64PfxP(String(x), 4n))) {
        return true;
      } else {
        return xaoNeedsEncLoop(rem, checkSym);
      }
    } else if (vecp(x)) {
      if (al_truthy(xaoNeedsEncVecP(x, al_wrap((al_len(x) - 1n)), checkSym))) {
        return true;
      } else {
        return xaoNeedsEncLoop(rem, checkSym);
      }
    } else {
      return xaoNeedsEncLoop(rem, checkSym);
    }
  }
}

/** Encode raw f64 atoms and %f64-prefixed symbols across proper and dotted lists after parsing. */
export function xaoEncList(x: unknown, acc: unknown): unknown {
  if (pairp(x)) {
    return xaoEncList(tail(x), cons(xaoEncCore(head(x)), acc));
  } else {
    return xaoRevAppend(acc, (f64p(x) ? xaoFlEnc(x) : xaoEncCore(x)));
  }
}

/** Encode raw f64 atoms and %f64-prefixed symbols across every element of a parsed vector. */
export function xaoEncVec(v: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return vec(...acc);
  } else {
    return xaoEncVec(v, al_wrap((i - 1n)), cons(xaoEncCore(al_at(v, i)), acc));
  }
}

/** Recursively wrap `f64` literals as `(%f64 <text>)` and escape `%f64`-prefixed user symbols so floats stay exact and unforgeable in the e-graph. */
export function xaoEncCore(x: unknown): unknown {
  if (pairp(x)) {
    return xaoEncList(x, null);
  } else if (vecp(x)) {
    return xaoEncVec(x, al_wrap((al_len(x) - 1n)), null);
  } else if (f64p(x)) {
    return [sym("%f64"), f64ToStr(x)];
  } else if (symbolp(x)) {
    return xaoEscSym(x);
  } else {
    return x;
  }
}

/** Encode an AST for e-graph rewriting only when a fast pre-scan finds floats or (if `check-sym`) `%f64`-prefixed symbols. */
export function xaoEncWithHint(x: unknown, checkSym: unknown): unknown {
  if (al_truthy(xaoNeedsEncLoop([x], checkSym))) {
    return xaoEncCore(x);
  } else {
    return x;
  }
}

/** Walk parsed S-expressions to wrap f64 atoms in (%f64 text) and escape colliding %f64 symbols. */
export function xaoEnc(x: unknown): unknown {
  return xaoEncWithHint(x, true);
}

/** Unquoted dotted code (a . b) is not a program the optimizer can walk: return the first offending form, else nil. */
export function xaoProperListP(l: unknown): unknown {
  if ((l === null)) {
    return true;
  } else if (pairp(l)) {
    return xaoProperListP(tail(l));
  } else {
    return null;
  }
}

/** Iterative worklist checking unquoted code forms for improper (dotted) lists. */
export function xaoImproperLoop(stack: unknown): unknown {
  if ((stack === null)) {
    return null;
  } else {
    const x = head(stack);
    const rest = tail(stack);
    if ((!pairp(x))) {
      return xaoImproperLoop(rest);
    } else if (al_eq(head(x), sym("quote"))) {
      if (al_truthy(xaoProperListP(tail(x)))) {
        return xaoImproperLoop(rest);
      } else {
        return x;
      }
    } else if ((al_eq(head(x), sym("%f64")) && al_truthy(xaoFlFormP(x)))) {
      return xaoImproperLoop(rest);
    } else {
      return xaoImproperWalk(x, rest, x);
    }
  }
}

/** Traverse one list spine looking for a non-nil dotted tail outside quote. */
export function xaoImproperWalk(l: unknown, rest: unknown, whole: unknown): unknown {
  if (pairp(l)) {
    if ((al_eq(head(l), sym("%f64")) && al_truthy(xaoFlFormP(l)))) {
      return whole;
    } else {
      return xaoImproperWalk(tail(l), cons(head(l), rest), whole);
    }
  } else if ((l === null)) {
    return xaoImproperLoop(rest);
  } else {
    return whole;
  }
}

/** Return the first unquoted improper (dotted) code form in a program, or nil if all code lists are proper. */
export function xaoImproperCode(forms: unknown): unknown {
  return xaoImproperLoop([forms]);
}

/** the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording) */
export function xaoLcFirst(msg: unknown): unknown {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Parse Alien source via pure builtin try-parse-lisp and encode f64 leaves for the e-graph. */
export function xaoParseLisp(src: string): [boolean, unknown] {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, xaoEncWithHint(al_at(r, 1n), al_bool((bytesFindByte(src, 0n, 37n) >= 0n))));
  } else {
    return cons(null, xaoLcFirst(al_at(r, 1n)));
  }
}

/** Thread-last (->>) shape validation matching alien-compiler / alien-lean / alien-verify (One Reader parity). */
export function xaoThreadBadHeadP(hn: string): boolean {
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

/** Validate ->> steps across a list of expressions, returning the first error string or nil. */
export function xaoCheckThreadList(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const err = xaoCheckThreadExpr(head(xs));
    if ((err === null)) {
      return xaoCheckThreadList(tail(xs));
    } else {
      return err;
    }
  }
}

/** Validate ->> steps inside unquoted expressions nested within a quasiquoted vector literal. */
export function xaoCheckThreadQqVec(v: unknown, i: bigint, n: bigint, depth: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const err = xaoCheckThreadQq(al_at(v, i), depth);
    if ((err === null)) {
      return xaoCheckThreadQqVec(v, al_wrap((i + 1n)), n, depth);
    } else {
      return err;
    }
  }
}

/** Validate ->> steps inside unquoted expressions nested within a quasiquoted list. */
export function xaoCheckThreadQqList(xs: unknown, depth: bigint): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const err = xaoCheckThreadQq(head(xs), depth);
    if ((err === null)) {
      return xaoCheckThreadQqList(tail(xs), depth);
    } else {
      return err;
    }
  }
}

/** Track quasiquote nesting depth and validate ->> forms only when unquoted back to depth 0. */
export function xaoCheckThreadQq(e: unknown, depth: bigint): unknown {
  if (vecp(e)) {
    return xaoCheckThreadQqVec(e, 0n, al_len(e), depth);
  } else if ((!pairp(e))) {
    return null;
  } else if (al_truthy(xaoFlFormP(e))) {
    return null;
  } else if ((symbolp(head(e)) && al_eq(head(e), sym("quasiquote")))) {
    if (al_truthy(xaoProperListP(tail(e)))) {
      return xaoCheckThreadQqList(tail(e), al_wrap((depth + 1n)));
    } else {
      return null;
    }
  } else if ((symbolp(head(e)) &&
    (al_eq(head(e), sym("unquote")) || al_eq(head(e), sym("unquote-splicing"))))) {
    if (al_truthy(xaoProperListP(tail(e)))) {
      if ((depth <= 1n)) {
        return xaoCheckThreadList(tail(e));
      } else {
        return xaoCheckThreadQqList(tail(e), al_wrap((depth - 1n)));
      }
    } else {
      return null;
    }
  } else {
    const err = xaoCheckThreadQq(head(e), depth);
    if ((err === null)) {
      return xaoCheckThreadQq(tail(e), depth);
    } else {
      return err;
    }
  }
}

/** Validate every pipeline step of a ->> form against forbidden heads and malformed step shapes. */
export function xaoCheckThreadSteps(steps: unknown): unknown {
  if ((steps === null)) {
    return null;
  } else {
    const st = head(steps);
    if (symbolp(st)) {
      if (((st === null) || al_eq(st, true) || al_truthy(xaoThreadBadHeadP(stringDowncase(String(st)))))) {
        return ("Invalid ->> step: " + formatSexp(xaoFlDec(st)));
      } else {
        return xaoCheckThreadSteps(tail(steps));
      }
    } else if ((pairp(st) && (!al_truthy(xaoFlFormP(st))) && al_truthy(xaoProperListP(st)))) {
      const shd = head(st);
      if (((pairp(shd) && (!al_truthy(xaoFlFormP(shd)))) ||
        (symbolp(shd) &&
          (!(shd === null)) &&
          (!(al_eq(shd, true))) &&
          (!al_truthy(xaoThreadBadHeadP(stringDowncase(String(shd)))))))) {
        const err = xaoCheckThreadList(st);
        if ((err === null)) {
          return xaoCheckThreadSteps(tail(steps));
        } else {
          return err;
        }
      } else {
        return ("Invalid ->> step: " + formatSexp(xaoFlDec(st)));
      }
    } else {
      return ("Invalid ->> step: " + formatSexp(xaoFlDec(st)));
    }
  }
}

/** Validate ->> steps in the RHS expressions of let/let* /par-let bindings. */
export function xaoCheckThreadBnds(bnds: unknown): unknown {
  if ((bnds === null)) {
    return null;
  } else {
    const b = head(bnds);
    if ((pairp(b) && al_truthy(xaoProperListP(b)) && (xaoProperListLen(b) === 2n))) {
      const err = xaoCheckThreadExpr(head(tail(b)));
      if ((err === null)) {
        return xaoCheckThreadBnds(tail(bnds));
      } else {
        return err;
      }
    } else {
      return xaoCheckThreadBnds(tail(bnds));
    }
  }
}

/** Validate ->> steps across all clauses of a cond form. */
export function xaoCheckThreadCond(cls: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      const err = xaoCheckThreadList(cl);
      if ((err === null)) {
        return xaoCheckThreadCond(tail(cls));
      } else {
        return err;
      }
    } else {
      return xaoCheckThreadCond(tail(cls));
    }
  }
}

/** Validate ->> steps across case branch bodies while skipping match key lists. */
export function xaoCheckThreadCase(cls: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      const err = xaoCheckThreadList(tail(cl));
      if ((err === null)) {
        return xaoCheckThreadCase(tail(cls));
      } else {
        return err;
      }
    } else {
      return xaoCheckThreadCase(tail(cls));
    }
  }
}

/** Validate ->> steps across match :when guards and clause bodies while skipping patterns. */
export function xaoCheckThreadMatch(cls: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      const rest = tail(cl);
      if ((symbolp(head(rest)) &&
        al_equal(stringDowncase(String(head(rest))), ":when") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest))))) {
        const err = xaoCheckThreadExpr(head(tail(rest)));
        if ((err === null)) {
          const err2 = xaoCheckThreadList(tail(tail(rest)));
          if ((err2 === null)) {
            return xaoCheckThreadMatch(tail(cls));
          } else {
            return err2;
          }
        } else {
          return err;
        }
      } else {
        const err = xaoCheckThreadList(rest);
        if ((err === null)) {
          return xaoCheckThreadMatch(tail(cls));
        } else {
          return err;
        }
      }
    } else {
      return xaoCheckThreadMatch(tail(cls));
    }
  }
}

/** Validate ->> steps across recv-match timeout expressions, :when guards, and branch bodies. */
export function xaoCheckThreadRecv(cls: unknown): unknown {
  if ((cls === null)) {
    return null;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && al_truthy(xaoProperListP(cl))))) {
      return xaoCheckThreadRecv(tail(cls));
    } else if ((pairp(head(cl)) &&
      symbolp(head(head(cl))) &&
      al_truthy((() => {
        const kw = stringDowncase(String(head(head(cl))));
        return (al_equal(kw, ":after") || al_equal(kw, ":timeout"));
      })()))) {
      const err = (pairp(tail(head(cl))) ? xaoCheckThreadExpr(head(tail(head(cl)))) : null);
      if ((err === null)) {
        const err2 = xaoCheckThreadList(tail(cl));
        if ((err2 === null)) {
          return xaoCheckThreadRecv(tail(cls));
        } else {
          return err2;
        }
      } else {
        return err;
      }
    } else {
      const err = xaoCheckThreadMatch([cl]);
      if ((err === null)) {
        return xaoCheckThreadRecv(tail(cls));
      } else {
        return err;
      }
    }
  }
}

/** Validate ->> forms recursively within an expression, respecting quoting and special binding forms. */
export function xaoCheckThreadExpr(expr: unknown): unknown {
  if ((!pairp(expr))) {
    return null;
  } else if (al_truthy(xaoFlFormP(expr))) {
    return null;
  } else if ((!al_truthy(xaoProperListP(expr)))) {
    return null;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return xaoCheckThreadList(expr);
    } else {
      const hn = stringDowncase(String(hd));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return null;
      } else if (al_equal(hn, "quasiquote")) {
        if (pairp(args)) {
          return xaoCheckThreadQq(head(args), 1n);
        } else {
          return null;
        }
      } else if (al_equal(hn, "->>")) {
        if ((args === null)) {
          return "Syntax error: ->> requires at least 1 argument";
        } else {
          const err = xaoCheckThreadExpr(head(args));
          if ((err === null)) {
            return xaoCheckThreadSteps(tail(args));
          } else {
            return err;
          }
        }
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        pairp(args) &&
        al_truthy(xaoProperListP(head(args))))) {
        const err = xaoCheckThreadBnds(head(args));
        if ((err === null)) {
          return xaoCheckThreadList(tail(args));
        } else {
          return err;
        }
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(args) && pairp(tail(args)))) {
        const err = xaoCheckThreadExpr(head(tail(args)));
        if ((err === null)) {
          return xaoCheckThreadList(tail(tail(args)));
        } else {
          return err;
        }
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        return xaoCheckThreadList(tail(args));
      } else if (al_equal(hn, "cond")) {
        return xaoCheckThreadCond(args);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        const err = xaoCheckThreadExpr(head(args));
        if ((err === null)) {
          return xaoCheckThreadCase(tail(args));
        } else {
          return err;
        }
      } else if ((al_equal(hn, "match") && pairp(args))) {
        const err = xaoCheckThreadExpr(head(args));
        if ((err === null)) {
          return xaoCheckThreadMatch(tail(args));
        } else {
          return err;
        }
      } else if (al_equal(hn, "recv-match")) {
        return xaoCheckThreadRecv(args);
      } else {
        return xaoCheckThreadList(args);
      }
    }
  }
}

/** Validate ->> steps inside inline parameter refinement predicates. */
export function xaoCheckThreadParams(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && al_truthy(xaoProperListP(p)) && (xaoProperListLen(p) === 3n))) {
      const err = xaoCheckThreadExpr(nth(2n, p));
      if ((err === null)) {
        return xaoCheckThreadParams(tail(ps));
      } else {
        return err;
      }
    } else {
      return xaoCheckThreadParams(tail(ps));
    }
  }
}

/** Validate ->> steps in a defun tail (return refinement, caps, contracts, body) with in-scope type parameters. */
export function xaoCheckThreadDefRestWith(rest: unknown, tpset: unknown): unknown {
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    al_equal(stringDowncase(String(head(rest))), "->") &&
    pairp(tail(rest)) &&
    pairp(tail(tail(rest))))) {
    const rt = head(tail(rest));
    const pred = tail(xaoSplitRetRefinementWith(rt, tpset));
    const err0 = ((!(pred === null)) ? xaoCheckThreadExpr(pred) : null);
    if ((err0 === null)) {
      return xaoCheckThreadDefRestWith(tail(tail(rest)), tpset);
    } else {
      return err0;
    }
  } else if ((pairp(rest) &&
    symbolp(head(rest)) &&
    (al_len(String(head(rest))) > 0n) &&
    (al_at(String(head(rest)), 0n) === 33n) &&
    pairp(tail(rest)))) {
    return xaoCheckThreadDefRestWith(tail(rest), tpset);
  } else if ((pairp(rest) &&
    pairp(head(rest)) &&
    symbolp(head(head(rest))) &&
    (al_len(String(head(head(rest)))) > 0n) &&
    (al_at(String(head(head(rest))), 0n) === 33n) &&
    pairp(tail(rest)))) {
    return xaoCheckThreadDefRestWith(tail(rest), tpset);
  } else {
    return xaoCheckThreadList(rest);
  }
}

/** Validate ->> steps in a defun tail without enclosing function type parameters. */
export function xaoCheckThreadDefRest(rest: unknown): unknown {
  return xaoCheckThreadDefRestWith(rest, null);
}

/** Validate ->> steps across all top-level and module forms, skipping type/struct/data/import/export declarations. */
export function xaoCheckThreadTop(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    const err = (((!pairp(f)) || (!al_truthy(xaoProperListP(f))) || (!symbolp(head(f)))) ? xaoCheckThreadExpr(f) : (() => {
      const hn = stringDowncase(String(head(f)));
      if ((al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data") ||
        al_equal(hn, "type") ||
        al_equal(hn, "import") ||
        al_equal(hn, "export"))) {
        return null;
      } else if ((al_equal(hn, "module") && pairp(tail(f)))) {
        return xaoCheckThreadTop(tail(tail(f)));
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        (xaoProperListLen(f) >= 4n) &&
        al_truthy(xaoFnHdrValidP(head(tail(f)))) &&
        al_truthy(xaoProperListP(nth(2n, f))))) {
        const tpset = xaoTparamsSet(xaoFnHdrTparams(head(tail(f))), new Map());
        const pe = xaoCheckThreadParams(nth(2n, f));
        if ((pe === null)) {
          return xaoCheckThreadDefRestWith(tail(tail(tail(f))), tpset);
        } else {
          return pe;
        }
      } else if ((al_equal(hn, "defmacro") && (xaoProperListLen(f) >= 4n))) {
        return xaoCheckThreadList(tail(tail(tail(f))));
      } else if (((al_equal(hn, "law") || al_equal(hn, "bidi-law") || al_equal(hn, "verify-theorem")) &&
        (xaoProperListLen(f) >= 5n))) {
        return xaoCheckThreadList(tail(tail(tail(f))));
      } else if ((al_equal(hn, "defvar") && (xaoProperListLen(f) === 3n))) {
        return xaoCheckThreadExpr(nth(2n, f));
      } else {
        return xaoCheckThreadExpr(f);
      }
    })());
    if ((err === null)) {
      return xaoCheckThreadTop(tail(forms));
    } else {
      return err;
    }
  }
}

/** Program reader for the CLI: like xao-parse-lisp, but unquoted dotted code and malformed ->> are clean errors. */
export function xaoParseProgram(src: string): [boolean, unknown] {
  const r = xaoParseLisp(src);
  if ((head(r) === null)) {
    return r;
  } else {
    const bad = xaoImproperCode(tail(r));
    if ((bad === null)) {
      if ((al_truthy(xaoStrContainsP(src, ">>")) || al_truthy(xaoStrContainsP(src, "|")))) {
        const terr = xaoCheckThreadTop(tail(r));
        if ((terr === null)) {
          return r;
        } else {
          return cons(null, terr);
        }
      } else {
        return r;
      }
    } else if ((pairp(bad) && al_eq(head(bad), sym("quote")))) {
      return cons(null, "malformed quote: improper argument list");
    } else {
      return cons(null, ("improper (dotted) list outside quote: " + formatSexp(xaoFlDec(bad))));
    }
  }
}

/**
 * Conservative pure (non-effectful) allowlist: ops with no side effects,
 * I/O, actor, JIT, or mutation. Totality / trap-freedom is tracked separately
 * by xao-total-expr-p so partial pure ops (car, f32-vec-ref, *-get-or,
 * list-head-or, try-parse-lisp, etc.) are never dropped or reordered across traps.
 */
export function xaoPureOpP(sym_2: unknown): unknown {
  switch (sym_2) {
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
    case sym("eq"):
    {
      return true;
    }
    case sym("equal"):
    {
      return true;
    }
    case sym("not"):
    {
      return true;
    }
    case sym("null"):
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
    case sym("stringp"):
    {
      return true;
    }
    case sym("symbolp"):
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
    case sym("cons"):
    {
      return true;
    }
    case sym("list"):
    {
      return true;
    }
    case sym("vec"):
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
    case sym("len"):
    {
      return true;
    }
    case sym("length"):
    {
      return true;
    }
    case sym("string-length"):
    {
      return true;
    }
    case sym("vec-len"):
    {
      return true;
    }
    case sym("map-len"):
    {
      return true;
    }
    case sym("map-get-or"):
    {
      return true;
    }
    case sym("get-or"):
    {
      return true;
    }
    case sym("vec-get-or"):
    {
      return true;
    }
    case sym("pvec-get-or"):
    {
      return true;
    }
    case sym("list-head-or"):
    {
      return true;
    }
    case sym("try-parse-lisp"):
    {
      return true;
    }
    case sym("f64"):
    {
      return true;
    }
    case sym("%f64"):
    {
      return true;
    }
    case sym("f64+"):
    {
      return true;
    }
    case sym("f64-"):
    {
      return true;
    }
    case sym("f64*"):
    {
      return true;
    }
    case sym("f64<"):
    {
      return true;
    }
    case sym("f64>"):
    {
      return true;
    }
    case sym("f64="):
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
    case sym("f32-vecp"):
    {
      return true;
    }
    case sym("f64-vecp"):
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
    case sym("f32-vec-dot"):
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
    case sym("f32-vec-sum"):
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
    case sym("i32-vecp"):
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
    case sym("u8-vecp"):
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
    default:
    {
      return null;
    }
  }
}

/** Return true if a symbol starts with '!' (capability tag or linear type sigil). */
export function xaoSymBangP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = String(x);
        return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Check whether a type annotation names an integer type (i64, int, or fixnum). */
export function xaoIntTypeP(ty: unknown): unknown {
  return (
    symbolp(ty)
      ? (() => {
        const s = stringDowncase(String(ty));
        return (al_equal(s, "i64") || (al_equal(s, "int") || al_equal(s, "fixnum")));
      })()
      : null
  );
}

/** Check whether a type annotation names a list type (bare list or parameterized (list T)). */
export function xaoListTypeP(ty: unknown): unknown {
  return (
    (symbolp(ty) && al_equal(stringDowncase(String(ty)), "list")) ||
    (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(String(head(ty))), "list")))
  );
}

/** Extract the bound variable symbol from an untyped or typed let/let* binding pair. */
export function xaoBindVarSym(b: unknown): unknown {
  if ((!pairp(b))) {
    return null;
  } else if ((head(b) === null)) {
    return sym("__xa_nil_sym");
  } else if (symbolp(head(b))) {
    return head(b);
  } else if ((pairp(head(b)) && (head(head(b)) === null))) {
    return sym("__xa_nil_sym");
  } else if ((pairp(head(b)) && symbolp(head(head(b))))) {
    return head(head(b));
  } else {
    return null;
  }
}

/** Extract the optional type annotation from a typed let/let* binding pair. */
export function xaoBindVarType(b: unknown): unknown {
  if ((pairp(b) && pairp(head(b)) && pairp(tail(head(b))) && (tail(tail(head(b))) === null))) {
    return head(tail(head(b)));
  } else {
    return null;
  }
}

/** Extract the parameter symbol from a bare, typed, or refined function parameter spec. */
export function xaoParamSym(p: unknown): unknown {
  if ((p === null)) {
    return sym("__xa_nil_sym");
  } else if (symbolp(p)) {
    return p;
  } else if ((pairp(p) &&
    ((head(p) === null) || symbolp(head(p))) &&
    pairp(tail(p)) &&
    ((tail(tail(p)) === null) || (pairp(tail(tail(p))) && (tail(tail(tail(p))) === null))))) {
    if ((head(p) === null)) {
      return sym("__xa_nil_sym");
    } else {
      return head(p);
    }
  } else {
    return null;
  }
}

/** Extract the optional type annotation from a typed or refined function parameter spec. */
export function xaoParamType(p: unknown): unknown {
  if ((pairp(p) &&
    ((head(p) === null) || symbolp(head(p))) &&
    pairp(tail(p)) &&
    ((tail(tail(p)) === null) || (pairp(tail(tail(p))) && (tail(tail(tail(p))) === null))))) {
    return head(tail(p));
  } else {
    return null;
  }
}

/** Record all parameter names from a parameter list into the lexical shadow map. */
export function xaoShadowAddParams(params: readonly unknown[], shadow: XaoShadowSet): XaoShadowSet {
  if ((params === null)) {
    return shadow;
  } else {
    const ps = xaoParamSym(head(params));
    if ((ps === null)) {
      return xaoShadowAddParams(tail(params), shadow);
    } else {
      return xaoShadowAddParams(tail(params), mapPut(shadow, ps, true));
    }
  }
}

/** Record a list of bound variable symbols (including nil sentinel) into the lexical shadow map. */
export function xaoShadowAddSyms(syms: readonly unknown[], shadow: XaoShadowSet): XaoShadowSet {
  if ((syms === null)) {
    return shadow;
  } else {
    const s = head(syms);
    if ((s === null)) {
      return xaoShadowAddSyms(tail(syms), mapPut(shadow, sym("__xa_nil_sym"), true));
    } else if (symbolp(s)) {
      return xaoShadowAddSyms(tail(syms), mapPut(shadow, s, true));
    } else {
      return xaoShadowAddSyms(tail(syms), shadow);
    }
  }
}

/** Remove shadowed or setq-mutated symbols from the known integer/list type environment. */
export function xaoIntvarsDelSyms(syms: readonly unknown[], iv: XaoSymAnyMap): XaoSymAnyMap {
  if ((syms === null)) {
    return iv;
  } else {
    const s = head(syms);
    if (symbolp(s)) {
      return xaoIntvarsDelSyms(tail(syms), mapDel(iv, s));
    } else {
      return xaoIntvarsDelSyms(tail(syms), iv);
    }
  }
}

/** Remove parameter names from the known integer/list type environment on inner binder entry. */
export function xaoIntvarsDelParams(params: readonly unknown[], iv: XaoSymAnyMap): XaoSymAnyMap {
  if ((params === null)) {
    return iv;
  } else {
    const ps = xaoParamSym(head(params));
    if ((ps === null)) {
      return xaoIntvarsDelParams(tail(params), iv);
    } else {
      return xaoIntvarsDelParams(tail(params), mapDel(iv, ps));
    }
  }
}

/**
 * Collect variable symbols bound by a match/recv-match pattern, skipping wildcards and literals. A bare
 * top-level `else` clause head is the catch-all and binds nothing; an `else` nested in a pattern is a variable.
 */
export function xaoCollectMatchPatVars(pat: unknown, acc: unknown): unknown {
  if (al_eq(pat, sym("else"))) {
    return acc;
  } else {
    return xaoCollectMatchSubpatVars(pat, acc);
  }
}

/** Collect variable symbols bound by a (sub-)pattern, where every symbol except `_`, `nil` and `t` binds. */
export function xaoCollectMatchSubpatVars(pat: unknown, acc: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    if (al_eq(pat, sym("_"))) {
      return acc;
    } else {
      return cons(pat, acc);
    }
  } else if (pairp(pat)) {
    if ((symbolp(head(pat)) &&
      (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
      return acc;
    } else {
      return xaoCollectMatchPatVarsList(tail(pat), acc);
    }
  } else {
    return acc;
  }
}

/** Collect bound pattern variables across a proper or dotted list of sub-patterns. */
export function xaoCollectMatchPatVarsList(pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return acc;
  } else if (pairp(pats)) {
    return xaoCollectMatchPatVarsList(tail(pats), xaoCollectMatchSubpatVars(head(pats), acc));
  } else {
    return xaoCollectMatchSubpatVars(pats, acc);
  }
}

/** Iteratively scan expressions (skipping quote) for variables mutated by setq so type facts are invalidated. */
export function xaoCollectSetqVarsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xaoCollectSetqVarsLoop(rem, acc);
    } else {
      const hd = head(e);
      if ((!symbolp(hd))) {
        return xaoCollectSetqVarsLoop(xaoPushVecOrPair(e, rem), acc);
      } else if ((al_eq(hd, sym("setq")) && pairp(tail(e)) && symbolp(head(tail(e))))) {
        return xaoCollectSetqVarsLoop(xaoPushVecOrPair(tail(tail(e)), rem), cons(head(tail(e)), acc));
      } else {
        return xaoCollectSetqVarsLoop(xaoPushVecOrPair(tail(e), rem), acc);
      }
    }
  }
}

/** Push elements of a list or dotted pair onto an iterative traversal stack. */
export function xaoPushVecOrPair(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xaoPushVecOrPair(tail(xs), cons(head(xs), stk));
  } else {
    return cons(xs, stk);
  }
}

/** Collect all variable symbols targeted by setq anywhere within a single expression. */
export function xaoCollectSetqVars(expr: unknown, acc: unknown): unknown {
  return xaoCollectSetqVarsLoop([expr], acc);
}

/** Collect all variable symbols targeted by setq across a sequence of expressions. */
export function xaoCollectSetqVarsList(exprs: unknown, acc: unknown): unknown {
  return xaoCollectSetqVarsLoop(xaoPushVecOrPair(exprs, null), acc);
}

/** Recognize built-in Alien type names to distinguish them from user-defined structs. */
export function xaoBuiltinTypeNameP(s: unknown): unknown {
  return (
    al_equal(s, "any") ||
    (
      al_equal(s, "val") ||
      (
        al_equal(s, "t") ||
        (
          al_equal(s, "nil") ||
          (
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
                                                        al_equal(s, "pair") ||
                                                        (
                                                          al_equal(s, "list") ||
                                                          (
                                                            al_equal(s, "fn") ||
                                                            (al_equal(s, "function") || (al_equal(s, "values") || al_equal(s, "struct")))
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Recognize container base types eligible for the ! uniqueness prefix. */
export function xaoTypeFbipBaseP(s: unknown): unknown {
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

/** Recognize built-in parameterized type constructors (vec, !vec, list, pvec, map, !map, pair, values, fn, struct). */
export function xaoBuiltinTypeCtorP(s: unknown): unknown {
  return (
    al_equal(s, "vec") ||
    (
      al_equal(s, "!vec") ||
      (
        al_equal(s, "list") ||
        (
          al_equal(s, "pvec") ||
          (
            al_equal(s, "map") ||
            (
              al_equal(s, "!map") ||
              (al_equal(s, "pair") || (al_equal(s, "values") || (al_equal(s, "fn") || al_equal(s, "struct"))))
            )
          )
        )
      )
    )
  );
}

/** Push type arguments onto an explicit validation worklist tagged with inner-argument context. */
export function xaoPushTargsTag<A, B>(xs: readonly A[], tag: B, stk: readonly [A, B][]): readonly [A, B][] {
  if ((xs === null)) {
    return stk;
  } else {
    return xaoPushTargsTag(tail(xs), tag, cons(cons(head(xs), tag), stk));
  }
}

/** Explicit-stack validator checking syntactic well-formedness and arity of surface type expressions. */
export function xaoTypeExprLoop(stk: unknown, tpset: unknown, allowUser: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const expr = head(item);
    const intarg = tail(item);
    const rem = tail(stk);
    if ((symbolp(expr) && (!(expr === null)))) {
      const s = stringDowncase(String(expr));
      if (((al_len(s) >= 1n) && (al_at(s, 0n) === 33n))) {
        if (((intarg === null) && (al_len(s) > 1n) && al_truthy(xaoTypeFbipBaseP(al_sub(s, 1n, al_len(s)))))) {
          return xaoTypeExprLoop(rem, tpset, allowUser);
        } else {
          return null;
        }
      } else if (al_truthy(xaoBuiltinTypeNameP(s))) {
        if ((al_equal(s, "values") || al_equal(s, "struct") || al_equal(s, "t") || al_equal(s, "nil"))) {
          return null;
        } else {
          return xaoTypeExprLoop(rem, tpset, allowUser);
        }
      } else if (((!(tpset === null)) && tpset.has(s))) {
        return xaoTypeExprLoop(rem, tpset, allowUser);
      } else if ((al_truthy(allowUser) &&
        (al_len(s) > 0n) &&
        (!(al_equal(s, "_"))) &&
        (!(al_equal(s, "data"))) &&
        (!(al_equal(s, "module"))) &&
        (!(al_equal(s, "import"))) &&
        (!(al_equal(s, "type"))))) {
        return xaoTypeExprLoop(rem, tpset, allowUser);
      } else {
        return null;
      }
    } else if ((pairp(expr) &&
      al_truthy(xaoProperListP(expr)) &&
      symbolp(head(expr)) &&
      (!(head(expr) === null)))) {
      const hd = head(expr);
      const s = stringDowncase(String(hd));
      const args = tail(expr);
      const argc = xaoProperListLen(args);
      if (al_equal(s, "!vec")) {
        if (((intarg === null) && (argc === 1n))) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
        } else {
          return null;
        }
      } else if (al_equal(s, "!map")) {
        if (((intarg === null) && (argc === 2n))) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
        } else {
          return null;
        }
      } else if ((al_equal(s, "vec") || al_equal(s, "list") || al_equal(s, "pvec"))) {
        if ((argc === 1n)) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
        } else {
          return null;
        }
      } else if ((al_equal(s, "map") || al_equal(s, "pair"))) {
        if ((argc === 2n)) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
        } else {
          return null;
        }
      } else if (al_equal(s, "values")) {
        if ((argc >= 1n)) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
        } else {
          return null;
        }
      } else if (al_equal(s, "struct")) {
        if (((argc === 1n) && symbolp(head(args)) && (!(head(args) === null)))) {
          return xaoTypeExprLoop(rem, tpset, allowUser);
        } else {
          return null;
        }
      } else if (al_equal(s, "fn")) {
        if (((argc === 2n) && al_truthy(xaoProperListP(head(args))))) {
          return xaoTypeExprLoop(xaoPushTargsTag(reverse(head(args)), true, cons(cons(head(tail(args)), true), rem)), tpset, allowUser);
        } else {
          return null;
        }
      } else if ((al_truthy(allowUser) &&
        (argc >= 1n) &&
        (al_len(s) > 0n) &&
        (!(al_at(s, 0n) === 33n)) &&
        (!al_truthy(xaoBuiltinTypeNameP(s))) &&
        (!(al_equal(s, "_"))) &&
        (!(al_equal(s, "data"))) &&
        (!(al_equal(s, "module"))) &&
        (!(al_equal(s, "import"))) &&
        (!(al_equal(s, "type"))) &&
        (!al_truthy(xaoRetPredHeadP(expr))) &&
        (!al_truthy(xaoPureOpP(hd))) &&
        (!al_truthy(xaoSpecialOpaqueHeadP(hd))) &&
        (!al_truthy(xaoDefunHeadP(hd))) &&
        (!(al_eq(hd, sym("if")))) &&
        (!al_truthy(xaoRetMentionsResultP(expr))))) {
        return xaoTypeExprLoop(xaoPushTargsTag(reverse(args), true, rem), tpset, allowUser);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Check whether an expression is a well-formed built-in/parameterized type within type-parameter scope `tpset`. */
export function xaoTypeExprPWith(expr: unknown, tpset: unknown, allowUser: unknown): unknown {
  return xaoTypeExprLoop([cons(expr, null)], tpset, allowUser);
}

/** Explicit-stack walk checking whether an expression contains an unquoted reference to `result`. */
export function xaoRetMentionsResultLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((symbolp(expr) && (!(expr === null)))) {
      if (al_equal(stringDowncase(String(expr)), "result")) {
        return true;
      } else {
        return xaoRetMentionsResultLoop(rem);
      }
    } else if (pairp(expr)) {
      const hd = head(expr);
      if ((symbolp(hd) &&
        (!(hd === null)) &&
        al_truthy((() => {
          const hs = stringDowncase(String(hd));
          return (al_equal(hs, "quote") || (al_equal(hs, "__xa_vec_lit") || al_equal(hs, "%f64")));
        })()))) {
        return xaoRetMentionsResultLoop(rem);
      } else {
        return xaoRetMentionsResultLoop(cons(head(expr), cons(tail(expr), rem)));
      }
    } else {
      return xaoRetMentionsResultLoop(rem);
    }
  }
}

/** Return true when a return-annotation subform mentions `result` unquoted (indicating a refinement predicate). */
export function xaoRetMentionsResultP(expr: unknown): unknown {
  return xaoRetMentionsResultLoop([expr]);
}

/** Recognize known refinement predicate heads to distinguish refinements from nested parameterized types. */
export function xaoRetPredHeadP(p0: unknown): unknown {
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
                                                              (
                                                                al_equal(s, "numberp") ||
                                                                (al_equal(s, "stringp") || (al_equal(s, "symbolp") || al_equal(s, "->>")))
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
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

/** Extract the type name symbol from a plain or generic struct/data header. */
export function xaoTypeHdrName(hdr: unknown): unknown {
  if (symbolp(hdr)) {
    return hdr;
  } else if ((pairp(hdr) && symbolp(head(hdr)))) {
    return head(hdr);
  } else {
    return null;
  }
}

/** Extract the list of generic type parameters from a parameterized struct/data header. */
export function xaoTypeHdrTparams(hdr: unknown): unknown {
  if ((pairp(hdr) && al_truthy(xaoProperListP(tail(hdr))))) {
    return tail(hdr);
  } else {
    return null;
  }
}

/** Split a return spec into (base-type . pred-or-nil), respecting parameterized containers and in-scope type params. */
export function xaoSplitRetRefinementWith(rawret: unknown, tpset: unknown): unknown {
  if ((pairp(rawret) && al_truthy(xaoListLenEq(rawret, 2n)) && pairp(head(tail(rawret))))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    if ((symbolp(t0) && (!(t0 === null)))) {
      const ts = stringDowncase(String(t0));
      if ((al_equal(ts, "values") || al_equal(ts, "fn") || al_equal(ts, "struct"))) {
        return cons(rawret, null);
      } else if ((al_equal(ts, "list") || al_equal(ts, "vec") || al_equal(ts, "pvec") || al_equal(ts, "!vec"))) {
        if ((al_truthy(xaoRetMentionsResultP(p0)) || al_truthy(xaoRetPredHeadP(p0)))) {
          return cons(t0, p0);
        } else {
          return cons(rawret, null);
        }
      } else if ((al_truthy(xaoSymBangP(t0)) ||
        al_truthy(xaoBuiltinTypeNameP(ts)) ||
        ((!(tpset === null)) && tpset.has(ts)))) {
        return cons(t0, p0);
      } else if ((al_truthy(xaoRetMentionsResultP(p0)) || al_truthy(xaoRetPredHeadP(p0)))) {
        return cons(t0, p0);
      } else if (al_truthy(xaoTypeExprLoop([cons(p0, true)], tpset, true))) {
        return cons(rawret, null);
      } else {
        return cons(t0, p0);
      }
    } else {
      return cons(t0, p0);
    }
  } else {
    return cons(rawret, null);
  }
}

/** Strip a refinement predicate from a return-type spec within type-parameter scope `tpset`. */
export function xaoSplitRetBaseTypeWith(rawret: unknown, tpset: unknown): unknown {
  return head(xaoSplitRetRefinementWith(rawret, tpset));
}

/** Strip a refinement predicate from a return-type spec to obtain its underlying base type. */
export function xaoSplitRetBaseType(rawret: unknown): unknown {
  return head(xaoSplitRetRefinementWith(rawret, null));
}

/** Detect user-defined struct (or unresolved type-param) return types whose i64 params may carry BigInts. */
export function xaoUserStructRetPWith(retTy: unknown, tpset: unknown): unknown {
  const base = xaoSplitRetBaseTypeWith(retTy, tpset);
  if ((base === null)) {
    return null;
  } else if (al_truthy(xaoSymBangP(base))) {
    return null;
  } else if (symbolp(base)) {
    return al_bool((!al_truthy(xaoBuiltinTypeNameP(stringDowncase(String(base))))));
  } else if ((pairp(base) && symbolp(head(base)))) {
    const hs = stringDowncase(String(head(base)));
    return (al_equal(hs, "struct") || al_bool((!al_truthy(xaoBuiltinTypeCtorP(hs)))));
  } else {
    return null;
  }
}

/** Detect user-defined struct return types without enclosing function type parameters. */
export function xaoUserStructRetP(retTy: unknown): unknown {
  return xaoUserStructRetPWith(retTy, null);
}

/** Extract the declared return type after '->' from a parsed def/defun header prefix. */
export function xaoPrefixRetType(prefix: unknown): unknown {
  if ((pairp(prefix) &&
    symbolp(head(prefix)) &&
    al_equal(stringDowncase(String(head(prefix))), "->") &&
    pairp(tail(prefix)))) {
    return head(tail(prefix));
  } else {
    return null;
  }
}

/** Extend lexical shadow and known integer-type maps from a defun's parameter list. */
export function xaoSplitParamInfo(params: unknown, shadow: unknown, iv: unknown, allowBig: unknown): unknown {
  if ((params === null)) {
    return [shadow, iv];
  } else {
    const p = head(params);
    const ps = xaoParamSym(p);
    const pt = xaoParamType(p);
    if ((ps === null)) {
      return xaoSplitParamInfo(tail(params), shadow, iv, allowBig);
    } else {
      const sh1 = mapPut(shadow, ps, true);
      const iv1 = (
        al_truthy(xaoIntTypeP(pt))
          ? mapPut(iv, ps, (al_truthy(allowBig) ? sym("int") : sym("fix")))
          : mapDel(iv, ps)
      );
      return xaoSplitParamInfo(tail(params), sh1, iv1, allowBig);
    }
  }
}

/** Return true if a form head introduces a top-level function definition (defun, defun-local, def, def-). */
export function xaoDefunHeadP(sym_2: unknown): unknown {
  return (
    al_eq(sym_2, sym("defun")) ||
    (al_eq(sym_2, sym("defun-local")) || (al_eq(sym_2, sym("def")) || al_eq(sym_2, sym("def-"))))
  );
}

/** Separate leading (requires ...), (ensures ...), and (decreases ...) clauses from a function body. */
export function xaoSplitContractsLoop(rem: unknown, prefix: unknown): unknown {
  if ((pairp(rem) && pairp(tail(rem)) && pairp(head(rem)) && symbolp(head(head(rem))))) {
    const hn = stringDowncase(String(head(head(rem))));
    if ((al_equal(hn, "requires") || al_equal(hn, "ensures") || al_equal(hn, "decreases"))) {
      return xaoSplitContractsLoop(tail(rem), cons(head(rem), prefix));
    } else {
      return [reverse(prefix), rem];
    }
  } else {
    return [reverse(prefix), rem];
  }
}

/** Check whether a lowercased capability name after '!' is a valid Alien effect capability. */
export function xaoCapNameValidP(low: unknown): unknown {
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

/** Validate a single capability symbol such as !io, !fs-ro, or !dyn. */
export function xaoValidCapSymP(sym_2: unknown): boolean {
  return (
    al_truthy(xaoSymBangP(sym_2))
      ? (() => {
        const raw = String(sym_2);
        const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
        return xaoCapNameValidP(low);
      })()
      : null
  );
}

/** Validate that every element in a parenthesized capability list is a valid capability symbol. */
export function xaoValidCapListP(xs: unknown): boolean {
  return xaoProperListAllP(xs, xaoValidCapSymP);
}

/** Recognize a valid single capability symbol or list of capability symbols in a def header. */
export function xaoValidCapSpecP(c0: unknown): unknown {
  return al_or(xaoValidCapSymP(c0), () => (pairp(c0) ? xaoValidCapListP(c0) : null));
}

/** Split optional return type, capability spec, and contract clauses from a defun's executable body. */
export function xaoSplitDefParts(rest: unknown): unknown {
  const hasRet = (
    pairp(rest) &&
    (
      symbolp(head(rest)) &&
      (
        al_equal(stringDowncase(String(head(rest))), "->") &&
        (pairp(tail(rest)) && pairp(tail(tail(rest))))
      )
    )
  );
  const pre0 = (al_truthy(hasRet) ? [head(tail(rest)), head(rest)] : null);
  const rem0 = (al_truthy(hasRet) ? tail(tail(rest)) : rest);
  const hasCap = (pairp(rem0) ? (pairp(tail(rem0)) ? xaoValidCapSpecP(head(rem0)) : null) : null);
  const pre1 = (al_truthy(hasCap) ? cons(head(rem0), pre0) : pre0);
  const rem1 = (al_truthy(hasCap) ? tail(rem0) : rem0);
  return xaoSplitContractsLoop(rem1, pre1);
}

/** Push let/par-let binding RHS expressions with their enclosing shadow map onto the purity worklist. */
export function xaoPushBindValsSh(binds: unknown, sh: unknown, stk: unknown): unknown {
  if ((binds === null)) {
    return stk;
  } else {
    const b = head(binds);
    if ((pairp(b) && pairp(tail(b)))) {
      return xaoPushBindValsSh(tail(binds), sh, cons(cons(head(tail(b)), sh), stk));
    } else {
      return xaoPushBindValsSh(tail(binds), sh, stk);
    }
  }
}

/** Add all variable names bound by a let/par-let binding list to the shadow map. */
export function xaoExtendBindShadow(binds: unknown, sh: unknown): unknown {
  if ((binds === null)) {
    return sh;
  } else {
    const vs = xaoBindVarSym(head(binds));
    if ((vs === null)) {
      return xaoExtendBindShadow(tail(binds), sh);
    } else {
      return xaoExtendBindShadow(tail(binds), mapPut(sh, vs, true));
    }
  }
}

/** Push let* binding RHSes and body onto the purity worklist while incrementally updating shadowing. */
export function xaoPushLetstarSh(binds: unknown, sh: unknown, body: unknown, stk: unknown): unknown {
  if ((binds === null)) {
    return xaoPushExprsSh(body, sh, stk);
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    const stk1 = ((pairp(b) && pairp(tail(b))) ? cons(cons(head(tail(b)), sh), stk) : stk);
    const sh1 = ((vs === null) ? sh : mapPut(sh, vs, true));
    return xaoPushLetstarSh(tail(binds), sh1, body, stk1);
  }
}

/** Push a list of expressions paired with a shared shadow map onto the purity worklist. */
export function xaoPushExprsSh<A, B>(exprs: readonly A[], sh: B, stk: readonly [A, B][]): readonly [A, B][] {
  if ((exprs === null)) {
    return stk;
  } else {
    return xaoPushExprsSh(tail(exprs), sh, cons(cons(head(exprs), sh), stk));
  }
}

/** Push all subexpressions of cond clauses onto the purity worklist. */
export function xaoPushCondClausesSh(clauses: unknown, sh: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return stk;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      return xaoPushCondClausesSh(tail(clauses), sh, xaoPushExprsSh(cl, sh, stk));
    } else {
      return xaoPushCondClausesSh(tail(clauses), sh, stk);
    }
  }
}

/** Push case branch body expressions (skipping literal match keys) onto the purity worklist. */
export function xaoPushCaseClausesSh(clauses: unknown, sh: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return stk;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      return xaoPushCaseClausesSh(tail(clauses), sh, xaoPushExprsSh(tail(cl), sh, stk));
    } else {
      return xaoPushCaseClausesSh(tail(clauses), sh, stk);
    }
  }
}

/** Return true if an expression is a non-zero integer literal (making / and mod safe from division by zero). */
export function xaoNonzeroIntLitP(x: unknown): unknown {
  return (numberp(x) && (al_bool((!f64p(x))) && al_bool((!(x === 0n)))));
}

/** Verify that a let/let* binding list consists solely of well-formed 2-element (var rhs) entries. */
export function xaoValidLetBindsP(binds: unknown): unknown {
  if ((binds === null)) {
    return true;
  } else if ((!pairp(binds))) {
    return null;
  } else {
    const b = head(binds);
    if ((pairp(b) && al_truthy(xaoListLenEq(b, 2n)) && (!(xaoBindVarSym(b) === null)))) {
      return xaoValidLetBindsP(tail(binds));
    } else {
      return null;
    }
  }
}

/** Verify that every cond clause is a non-empty proper list. */
export function xaoValidCondClausesP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else if ((!pairp(clauses))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      return xaoValidCondClausesP(tail(clauses));
    } else {
      return null;
    }
  }
}

/** Verify that every case clause is a proper list with at least a key and body expression. */
export function xaoValidCaseClausesP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else if ((!pairp(clauses))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      return xaoValidCaseClausesP(tail(clauses));
    } else {
      return null;
    }
  }
}

/** Split a match/recv-match clause into pattern, optional :when guard, and body expressions. */
export function xaoSplitMatchClause(cl: unknown): unknown {
  const pat = head(cl);
  const crest = tail(cl);
  if ((pairp(crest) &&
    symbolp(head(crest)) &&
    al_equal(stringDowncase(String(head(crest))), ":when") &&
    pairp(tail(crest)) &&
    pairp(tail(tail(crest))))) {
    return [pat, true, head(tail(crest)), tail(tail(crest)), head(crest)];
  } else {
    return [pat, null, null, crest, null];
  }
}

/** Verify that every match clause is well-formed, including any :when guard and body. */
export function xaoValidMatchClausesP(clauses: unknown): unknown {
  if ((clauses === null)) {
    return true;
  } else if ((!pairp(clauses))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      const crest = tail(cl);
      if ((pairp(crest) && symbolp(head(crest)) && al_equal(stringDowncase(String(head(crest))), ":when"))) {
        if ((pairp(tail(crest)) && pairp(tail(tail(crest))))) {
          return xaoValidMatchClausesP(tail(clauses));
        } else {
          return null;
        }
      } else {
        return xaoValidMatchClausesP(tail(clauses));
      }
    } else {
      return null;
    }
  }
}

/** Push match guards and bodies onto the purity worklist with pattern-bound variables shadowed. */
export function xaoPushMatchClausesSh(clauses: unknown, sh: unknown, stk: unknown): unknown {
  if ((clauses === null)) {
    return stk;
  } else {
    const cl = head(clauses);
    const [pat, hasG, guard, body, _wkw] = xaoSplitMatchClause(cl);
    const pvars = xaoCollectMatchPatVars(pat, null);
    const csh = xaoShadowAddSyms(pvars, sh);
    const stk1 = xaoPushExprsSh(body, csh, stk);
    const stk2 = (al_truthy(hasG) ? cons(cons(guard, csh), stk1) : stk1);
    return xaoPushMatchClausesSh(tail(clauses), sh, stk2);
  }
}

/** Iterative shadow- and impurity-aware classifier certifying expressions are non-effectful (totality is checked separately by xao-total-expr-p). */
export function xaoPureExprLoop(stk: unknown, impureFns: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const expr = head(item);
    const sh = tail(item);
    const rem = tail(stk);
    if ((!pairp(expr))) {
      return xaoPureExprLoop(rem, impureFns);
    } else {
      const hd = head(expr);
      if ((!symbolp(hd))) {
        return null;
      } else if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("lambda")))) {
        return xaoPureExprLoop(rem, impureFns);
      } else if ((al_eq(hd, sym("recv-match")) ||
        al_eq(hd, sym("module")) ||
        al_eq(hd, sym("import")) ||
        al_eq(hd, sym("future")) ||
        al_eq(hd, sym("->>")))) {
        return null;
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && pairp(tail(expr)))) {
        const binds = head(tail(expr));
        const body = tail(tail(expr));
        if ((al_truthy(xaoProperListP(binds)) &&
          al_truthy(xaoProperListP(body)) &&
          al_truthy(xaoValidLetBindsP(binds)))) {
          const bsh = xaoExtendBindShadow(binds, sh);
          const stk1 = xaoPushExprsSh(body, bsh, rem);
          const stk2 = xaoPushBindValsSh(binds, sh, stk1);
          return xaoPureExprLoop(stk2, impureFns);
        } else {
          return null;
        }
      } else if ((al_eq(hd, sym("let*")) && pairp(tail(expr)))) {
        const binds = head(tail(expr));
        const body = tail(tail(expr));
        if ((al_truthy(xaoProperListP(binds)) &&
          al_truthy(xaoProperListP(body)) &&
          al_truthy(xaoValidLetBindsP(binds)))) {
          return xaoPureExprLoop(xaoPushLetstarSh(binds, sh, body, rem), impureFns);
        } else {
          return null;
        }
      } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
        pairp(tail(expr)) &&
        pairp(tail(tail(expr))))) {
        const vars = head(tail(expr));
        const rhs = nth(2n, expr);
        const body = tail(tail(tail(expr)));
        if ((al_truthy(xaoProperListP(vars)) && al_truthy(xaoProperListP(body)))) {
          const bsh = xaoShadowAddParams(vars, sh);
          const stk1 = xaoPushExprsSh(body, bsh, rem);
          return xaoPureExprLoop(cons(cons(rhs, sh), stk1), impureFns);
        } else {
          return null;
        }
      } else if (al_eq(hd, sym("cond"))) {
        if ((al_truthy(xaoProperListP(tail(expr))) && al_truthy(xaoValidCondClausesP(tail(expr))))) {
          return xaoPureExprLoop(xaoPushCondClausesSh(tail(expr), sh, rem), impureFns);
        } else {
          return null;
        }
      } else if ((al_eq(hd, sym("case")) && pairp(tail(expr)))) {
        if ((al_truthy(xaoProperListP(tail(tail(expr)))) &&
          al_truthy(xaoValidCaseClausesP(tail(tail(expr)))))) {
          const scrut = head(tail(expr));
          const stk1 = xaoPushCaseClausesSh(tail(tail(expr)), sh, rem);
          return xaoPureExprLoop(cons(cons(scrut, sh), stk1), impureFns);
        } else {
          return null;
        }
      } else if ((al_eq(hd, sym("match")) && pairp(tail(expr)))) {
        if ((al_truthy(xaoProperListP(tail(tail(expr)))) &&
          al_truthy(xaoValidMatchClausesP(tail(tail(expr)))))) {
          const scrut = head(tail(expr));
          const stk1 = xaoPushMatchClausesSh(tail(tail(expr)), sh, rem);
          return xaoPureExprLoop(cons(cons(scrut, sh), stk1), impureFns);
        } else {
          return null;
        }
      } else if ((al_eq(hd, sym("if")) ||
        al_eq(hd, sym("and")) ||
        al_eq(hd, sym("or")) ||
        al_eq(hd, sym("progn")) ||
        al_eq(hd, sym("with-arena")))) {
        if (al_truthy(xaoProperListP(tail(expr)))) {
          return xaoPureExprLoop(xaoPushExprsSh(tail(expr), sh, rem), impureFns);
        } else {
          return null;
        }
      } else if ((sh.has(hd) || ((!(impureFns === null)) && impureFns.has(hd)))) {
        return null;
      } else if (((al_eq(hd, sym("/")) || al_eq(hd, sym("mod"))) &&
        al_truthy(xaoListLenEq(tail(expr), 2n)) &&
        al_truthy(xaoNonzeroIntLitP(nth(2n, expr))))) {
        return xaoPureExprLoop(xaoPushExprsSh(tail(expr), sh, rem), impureFns);
      } else if (al_truthy(xaoPureOpP(hd))) {
        if (al_truthy(xaoProperListP(tail(expr)))) {
          return xaoPureExprLoop(xaoPushExprsSh(tail(expr), sh, rem), impureFns);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Check expression purity under a given lexical shadow map and interprocedural impure-function set. */
export function xaoPureExprShP(expr: unknown, sh: unknown, impureFns: unknown): unknown {
  return xaoPureExprLoop([cons(expr, sh)], impureFns);
}

/** Check expression purity with an empty shadow map and a given interprocedural impure-function set. */
export function xaoPureExprWithP(expr: unknown, impureFns: unknown): unknown {
  return xaoPureExprLoop([cons(expr, new Map())], impureFns);
}

/** Check expression purity using only built-in pure operators and empty shadowing. */
export function xaoPureExprP(expr: unknown): unknown {
  return xaoPureExprLoop([cons(expr, new Map())], null);
}

/** Inter-procedural impurity fixpoint across top-level def/defun forms in a program */
export function xaoScanDefunsImpurePassMod(forms: readonly unknown[], modPfx: unknown, imp: XaoSymSet, chg: boolean): [boolean, XaoSymSet] {
  if ((forms === null)) {
    return cons(chg, imp);
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      (xaoProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const mpfx = stringDowncase(String(head(tail(f))));
      const sub = xaoScanDefunsImpurePassMod(tail(tail(f)), mpfx, imp, chg);
      return xaoScanDefunsImpurePassMod(tail(forms), modPfx, tail(sub), (al_truthy(chg) ? chg : head(sub)));
    } else if ((pairp(f) &&
      al_truthy(xaoDefunHeadP(head(f))) &&
      (xaoProperListLen(f) >= 4n) &&
      al_truthy(xaoFnHdrValidP(head(tail(f)))))) {
      const fname = xaoFnHdrName(head(tail(f)));
      const qsym = ((modPfx === null) ? fname : stringToSymbol((modPfx + "/" + stringDowncase(String(fname)))));
      const params = nth(2n, f);
      if ((imp.has(fname) && imp.has(qsym))) {
        return xaoScanDefunsImpurePassMod(tail(forms), modPfx, imp, chg);
      } else {
        const [_pre, body] = xaoSplitDefParts(tail(tail(tail(f))));
        const sh = (al_truthy(xaoProperListP(params)) ? xaoShadowAddParams(params, new Map()) : new Map());
        if (al_truthy(xaoPureExprLoop(xaoPushExprsSh(body, sh, null), imp))) {
          return xaoScanDefunsImpurePassMod(tail(forms), modPfx, imp, chg);
        } else {
          return xaoScanDefunsImpurePassMod(tail(forms), modPfx, mapPut(mapPut(imp, fname, true), qsym, true), true);
        }
      }
    } else {
      return xaoScanDefunsImpurePassMod(tail(forms), modPfx, imp, chg);
    }
  }
}

/** Run one top-level pass marking functions with impure bodies in the interprocedural impurity map. */
export function xaoScanDefunsImpurePass(forms: readonly unknown[], imp: XaoSymSet, chg: boolean): [boolean, XaoSymSet] {
  return xaoScanDefunsImpurePassMod(forms, null, imp, chg);
}

/** Iterate the interprocedural impurity scan until fixed point or pass cap. */
export function xaoFindImpureDefunsLoop(forms: readonly unknown[], imp: XaoSymSet, lim: bigint): XaoSymSet {
  if ((lim <= 0n)) {
    return imp;
  } else {
    const res = xaoScanDefunsImpurePass(forms, imp, null);
    if ((head(res) === null)) {
      return tail(res);
    } else {
      return xaoFindImpureDefunsLoop(forms, tail(res), al_wrap((lim - 1n)));
    }
  }
}

/** Compute the set of top-level and module-qualified functions that may have side effects. */
export function xaoFindImpureDefuns(forms: readonly unknown[]): XaoSymSet {
  return xaoFindImpureDefunsLoop(forms, new Map(), 16n);
}

/** Recursively compile each argument pattern of an operator application pattern. */
export function xaoCompilePatArgs(args: unknown, vars: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    return xaoCompilePatArgs(tail(args), vars, cons(xaoCompilePat(head(args), vars), acc));
  }
}

/** Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes. */
export function xaoCompilePat(sexp: unknown, vars: unknown): unknown {
  if ((symbolp(sexp) && al_truthy(member(sexp, vars)))) {
    return cons(sym("pvar"), sexp);
  } else if ((!pairp(sexp))) {
    return cons(sym("plit"), sexp);
  } else if ((symbolp(head(sexp)) && al_eq(head(sexp), sym("quote")))) {
    return cons(sym("plit"), sexp);
  } else if ((symbolp(head(sexp)) && al_truthy(xaoProperListP(sexp)))) {
    return [sym("papp"), head(sexp), xaoCompilePatArgs(tail(sexp), vars, null)];
  } else {
    return cons(sym("plit"), sexp);
  }
}

/** Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops. */
export function xaoPatVarSeqLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return reverse(acc);
  } else {
    const p = head(stk);
    const rem = tail(stk);
    const tag = head(p);
    if (al_eq(tag, sym("pvar"))) {
      return xaoPatVarSeqLoop(rem, cons(tail(p), acc));
    } else if (al_eq(tag, sym("papp"))) {
      return xaoPatVarSeqLoop(xaoAppendFast(nth(2n, p), rem), acc);
    } else {
      return xaoPatVarSeqLoop(rem, acc);
    }
  }
}

/** Return the ordered sequence of pattern variable occurrences in a compiled pattern. */
export function xaoPatVarSeq(pat: unknown): unknown {
  return xaoPatVarSeqLoop([pat], null);
}

/** Count total nodes in a compiled pattern using an explicit stack. */
export function xaoPatSizeLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (al_eq(head(p), sym("papp"))) {
      return xaoPatSizeLoop(xaoAppendFast(nth(2n, p), rem), al_wrap((acc + 1n)));
    } else {
      return xaoPatSizeLoop(rem, al_wrap((acc + 1n)));
    }
  }
}

/** Return the AST node size of a compiled pattern for tiered rewrite scheduling. */
export function xaoPatSize(pat: unknown): unknown {
  return xaoPatSizeLoop([pat], 0n);
}

/** Deduplicate a list of symbols while preserving first-occurrence order. */
export function xaoUniqSymsLoop(xs: XaoSymList, acc: XaoSymList): XaoSymList {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaoUniqSymsLoop(tail(xs), xaoAddUniqSym(head(xs), acc));
  }
}

/** Check that every required element appears in a list of available elements. */
export function xaoAllInListP<A>(need: readonly A[], have: readonly A[]): boolean {
  if ((need === null)) {
    return true;
  } else if (al_truthy(member(head(need), have))) {
    return xaoAllInListP(tail(need), have);
  } else {
    return null;
  }
}

/** Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards. */
export function xaoMakeLawEx(name: string, isBidi: boolean, vars: XaoSymList, lhsSexp: unknown, rhsSexp: unknown, fpure: XaoSymList, bpure: XaoSymList, fwdReqs: XaoReqList, bwdReqs: XaoReqList): readonly unknown[] {
  const plhs = xaoCompilePat(lhsSexp, vars);
  const prhs = xaoCompilePat(rhsSexp, vars);
  const lseq = xaoPatVarSeq(plhs);
  const rseq = xaoPatVarSeq(prhs);
  const luniq = xaoUniqSymsLoop(lseq, null);
  const runiq = xaoUniqSymsLoop(rseq, null);
  const allv = xaoUniqSymsLoop(xaoAppendFast(luniq, runiq), null);
  const lsz = xaoPatSize(plhs);
  const rsz = xaoPatSize(prhs);
  return [name, isBidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, fwdReqs, bwdReqs];
}

/** Build (var . total) guard requirements for every variable in `vars`. */
export function xaoTotalReqsForVars(vars: XaoSymList, acc: XaoReqList): XaoReqList {
  if ((vars === null)) {
    return reverse(acc);
  } else {
    return xaoTotalReqsForVars(tail(vars), cons(cons(head(vars), sym("total")), acc));
  }
}

/** Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated. */
export function xaoMakeLaw(name: string, isBidi: boolean, vars: XaoSymList, lhsSexp: unknown, rhsSexp: unknown): readonly unknown[] {
  const plhs = xaoCompilePat(lhsSexp, vars);
  const prhs = xaoCompilePat(rhsSexp, vars);
  const lseq = xaoPatVarSeq(plhs);
  const rseq = xaoPatVarSeq(prhs);
  const luniq = xaoUniqSymsLoop(lseq, null);
  const runiq = xaoUniqSymsLoop(rseq, null);
  const allv = xaoUniqSymsLoop(xaoAppendFast(luniq, runiq), null);
  const sameSeq = al_equal(lseq, rseq);
  const fpure = (al_truthy(sameSeq) ? null : allv);
  const bpure = (al_truthy(sameSeq) ? null : allv);
  const treqs = (al_truthy(sameSeq) ? null : xaoTotalReqsForVars(allv, null));
  const lsz = xaoPatSize(plhs);
  const rsz = xaoPatSize(prhs);
  return [name, isBidi, allv, plhs, prhs, fpure, bpure, lsz, rsz, treqs, treqs];
}

/** Return the symbol name of a compiled rewrite law. */
export function xaoLawName(law: readonly unknown[]): string {
  return al_at(law, 0n);
}

/** Return true if a compiled rewrite law is bidirectional. */
export function xaoLawBidi(law: readonly unknown[]): boolean {
  return al_at(law, 1n);
}

/** Return the deduplicated pattern variable list of a compiled law. */
export function xaoLawVars(law: readonly unknown[]): XaoSymList {
  return al_at(law, 2n);
}

/** Return the compiled LHS pattern of a rewrite law. */
export function xaoLawLhs(law: readonly unknown[]): unknown {
  return al_at(law, 3n);
}

/** Return the compiled RHS pattern of a rewrite law. */
export function xaoLawRhs(law: readonly unknown[]): unknown {
  return al_at(law, 4n);
}

/** Return the list of pattern variables that must be pure for forward (LHS->RHS) application. */
export function xaoLawFwdPure(law: readonly unknown[]): XaoSymList {
  return al_at(law, 5n);
}

/** Return the list of pattern variables that must be pure for backward (RHS->LHS) application. */
export function xaoLawBwdPure(law: readonly unknown[]): XaoSymList {
  return al_at(law, 6n);
}

/** Return the compiled LHS pattern node size. */
export function xaoLawLhsSz(law: readonly unknown[]): bigint {
  return al_at(law, 7n);
}

/** Return the compiled RHS pattern node size. */
export function xaoLawRhsSz(law: readonly unknown[]): bigint {
  return al_at(law, 8n);
}

/** Return type/totality guard requirements for forward (LHS->RHS) law application. */
export function xaoLawFwdReqs(law: readonly unknown[]): XaoReqList {
  if ((al_len(law) >= 11n)) {
    return al_at(law, 9n);
  } else {
    return null;
  }
}

/** Return type/totality guard requirements for backward (RHS->LHS) law application. */
export function xaoLawBwdReqs(law: readonly unknown[]): XaoReqList {
  return al_vec_get_or(law, 10n, null);
}

/** Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables. */
export function xaoDirSafeP(pat: unknown, repl: unknown): boolean {
  if (al_eq(head(pat), sym("pvar"))) {
    return null;
  } else {
    const lv = xaoPatVarSeq(pat);
    const rv = xaoPatVarSeq(repl);
    return xaoAllInListP(rv, lv);
  }
}

/** Insert compiled laws into a linear HAMT map keyed by law name. */
export function xaoBuildLawMapLoop(laws: readonly (readonly unknown[])[], m: XaoUniqLawMap): XaoUniqLawMap {
  if ((laws === null)) {
    return m;
  } else {
    const law = head(laws);
    return xaoBuildLawMapLoop(tail(laws), mapPut(m, xaoLawName(law), law));
  }
}

/** Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter. */
export function xaoBuildLawMap(laws: readonly (readonly unknown[])[]): XaoLawMap {
  return xaoBuildLawMapLoop(laws, new Map());
}

/** Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression. */
export function xaoParseLawForm(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaoListLenEq(form, 5n))))) {
    return cons(null, ("invalid law form (expected 5 elements): " + formatSexp(form)));
  } else {
    const hd = nth(0n, form);
    const name = nth(1n, form);
    const vars = nth(2n, form);
    const lhs = nth(3n, form);
    const rhs = nth(4n, form);
    if ((!(al_eq(hd, sym("law")) || al_eq(hd, sym("bidi-law"))))) {
      return cons(null, ("expected law or bidi-law, got: " + formatSexp(hd)));
    } else if ((!symbolp(name))) {
      return cons(null, ("law name must be symbol: " + formatSexp(name)));
    } else if ((!(al_truthy(xaoProperListP(vars)) && al_truthy(xaoAllSymbolsP(vars))))) {
      return cons(null, ("law vars must be symbol list: " + formatSexp(vars)));
    } else {
      const isBidi = al_eq(hd, sym("bidi-law"));
      const law = xaoMakeLaw(name, isBidi, vars, lhs, rhs);
      if ((!(al_truthy(xaoDirSafeP(xaoLawLhs(law), xaoLawRhs(law)))))) {
        return cons(null, ("unsafe law LHS->RHS (bare var or unbound RHS var): " + String(name)));
      } else if ((al_truthy(isBidi) && (!(al_truthy(xaoDirSafeP(xaoLawRhs(law), xaoLawLhs(law))))))) {
        return cons(null, ("unsafe bidi-law RHS->LHS: " + String(name)));
      } else {
        return cons(true, law);
      }
    }
  }
}

/**
 * Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
 * with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
 * fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
 * from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
 * pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
 * operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
 * This is a sanity filter, NOT a proof.
 * Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
 */
export function xaoLsPow2(k: unknown): unknown {
  if ((k <= 0n)) {
    return 1n;
  } else if ((k < 60n)) {
    return al_wrap((1n << (k & 63n)));
  } else if ((k === 60n)) {
    return 1152921504606846976n;
  } else if ((k === 61n)) {
    return 2305843009213693952n;
  } else if ((k === 62n)) {
    return 4611686018427387904n;
  } else {
    return (2n * xaoLsPow2(al_wrap((k - 1n))));
  }
}

/** Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing. */
export function xaoLsFixWrap(v: unknown): unknown {
  return (al_mod((v + 1152921504606846976n), 2305843009213693952n) - 1152921504606846976n);
}

/** Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker. */
export function xaoLsFixOpP(op: unknown): unknown {
  return (
    al_eq(op, sym("fx+")) ||
    (
      al_eq(op, sym("fx-")) ||
      (
        al_eq(op, sym("fx*")) ||
        (al_eq(op, sym("fxand")) || (al_eq(op, sym("fxor")) || al_eq(op, sym("fxxor"))))
      )
    )
  );
}

/** Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable. */
export function xaoLsEvalArgs(args: unknown, env: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const r = xaoLsEval(head(args), env);
    if ((r === null)) {
      return null;
    } else {
      return xaoLsEvalArgs(tail(args), env, cons(tail(r), acc));
    }
  }
}

/** Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker. */
export function xaoLsFold(op: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (al_eq(op, sym("+"))) {
    return xaoLsFold(op, tail(xs), (acc + head(xs)));
  } else if (al_eq(op, sym("-"))) {
    return xaoLsFold(op, tail(xs), (acc - head(xs)));
  } else if (al_eq(op, sym("*"))) {
    return xaoLsFold(op, tail(xs), (acc * head(xs)));
  } else {
    return acc;
  }
}

/** Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing. */
export function xaoLsApply(op: unknown, vs: unknown): unknown {
  if ((vs === null)) {
    return null;
  } else if (((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*"))) && (tail(vs) === null))) {
    if (al_eq(op, sym("-"))) {
      return cons(true, (0n - head(vs)));
    } else {
      return cons(true, head(vs));
    }
  } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*")))) {
    return cons(true, xaoLsFold(op, tail(vs), head(vs)));
  } else if (al_truthy(xaoLsFixOpP(op))) {
    if ((pairp(tail(vs)) && (tail(tail(vs)) === null))) {
      const a = xaoLsFixWrap(head(vs));
      const b = xaoLsFixWrap(head(tail(vs)));
      return cons(
        true,
        (al_eq(op, sym("fx+")) ? xaoLsFixWrap((a + b)) : (al_eq(op, sym("fx-")) ? xaoLsFixWrap((a - b)) : (al_eq(op, sym("fx*")) ? xaoLsFixWrap((a * b)) : (al_eq(op, sym("fxand")) ? (a & b) : (al_eq(op, sym("fxor")) ? (a | b) : (a ^ b))))))
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** pat: compiled pattern; returns (cons t int) or nil when not evaluable */
export function xaoLsEval(pat: unknown, env: unknown): unknown {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    const v = env.get(tail(pat));
    if ((v === null)) {
      return null;
    } else {
      return cons(true, head(v));
    }
  } else if (al_eq(tag, sym("plit"))) {
    if (al_truthy(xaoIntLitP(tail(pat)))) {
      return cons(true, tail(pat));
    } else {
      return null;
    }
  } else if (al_eq(tag, sym("papp"))) {
    const vs = xaoLsEvalArgs(nth(2n, pat), env, null);
    if (((vs === null) && (!(nth(2n, pat) === null)))) {
      return null;
    } else {
      return xaoLsApply(nth(1n, pat), vs);
    }
  } else {
    return null;
  }
}

/** first thing in pat the evaluator cannot handle (operator name / literal text), or nil */
export function xaoLsUnsupportedArgs(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else {
    const r = xaoLsUnsupported(head(args));
    if (al_truthy(r)) {
      return r;
    } else {
      return xaoLsUnsupportedArgs(tail(args));
    }
  }
}

/** Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate. */
export function xaoLsUnsupported(pat: unknown): unknown {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    return null;
  } else if (al_eq(tag, sym("plit"))) {
    if (al_truthy(xaoIntLitP(tail(pat)))) {
      return null;
    } else {
      return formatSexp(tail(pat));
    }
  } else if (al_eq(tag, sym("papp"))) {
    const op = nth(1n, pat);
    if ((al_eq(op, sym("+")) ||
      al_eq(op, sym("-")) ||
      al_eq(op, sym("*")) ||
      al_truthy(xaoLsFixOpP(op)))) {
      return xaoLsUnsupportedArgs(nth(2n, pat));
    } else {
      return String(op);
    }
  } else {
    return "?";
  }
}

/** value pool for sampling: index -> integer */
export function xaoLsSpecial(k: unknown): unknown {
  const m = al_mod(k, 12n);
  if ((m === 0n)) {
    return 0n;
  } else if ((m === 1n)) {
    return 1n;
  } else if ((m === 2n)) {
    return -1n;
  } else if ((m === 3n)) {
    return 1152921504606846975n;
  } else if ((m === 4n)) {
    return -1152921504606846976n;
  } else if ((m === 5n)) {
    return 1152921504606846974n;
  } else if ((m === 6n)) {
    return -1152921504606846975n;
  } else if ((m === 7n)) {
    return 2305843009213693952n;
  } else if ((m === 8n)) {
    return 4611686018427387904n;
  } else if ((m === 9n)) {
    return 2n;
  } else if ((m === 10n)) {
    return -2n;
  } else {
    return 1073741824n;
  }
}

/** Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values. */
export function xaoLsSample(s2: unknown, s3: unknown): unknown {
  const kind = al_mod(al_div(s2, 16n), 5n);
  const sel = al_mod(al_div(s2, 4096n), 4096n);
  if ((kind === 0n)) {
    return (al_mod(sel, 41n) - 20n);
  } else if ((kind === 1n)) {
    return xaoLsSpecial(sel);
  } else if ((kind === 2n)) {
    const p = xaoLsPow2(al_mod(sel, 63n));
    const d = (al_mod(al_div(sel, 64n), 3n) - 1n);
    const v = (p + d);
    if ((al_mod(al_div(sel, 256n), 2n) === 0n)) {
      return v;
    } else {
      return (0n - v);
    }
  } else if ((kind === 3n)) {
    return xaoLsFixWrap(((s3 * 1073741824n) + s2));
  } else {
    return (al_mod(sel, 9n) - 4n);
  }
}

/** Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law. */
export function xaoLsAssign(vars: unknown, seed: unknown, env: unknown): unknown {
  if ((vars === null)) {
    return env;
  } else {
    const s2 = al_mod(((seed * 1103515245n) + 12345n), 2147483648n);
    const s3 = al_mod(((s2 * 1103515245n) + 12345n), 2147483648n);
    const v = xaoLsSample(s2, s3);
    return xaoLsAssign(tail(vars), s3, mapPut(env, head(vars), [v]));
  }
}

/** Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable). */
export function xaoLsTrial(law: unknown, i: unknown): unknown {
  const env = xaoLsAssign(xaoLawVars(law), (977n + (i * 7919n)), new Map());
  const l = xaoLsEval(xaoLawLhs(law), env);
  const r = xaoLsEval(xaoLawRhs(law), env);
  if (((l === null) || (r === null))) {
    return 0n;
  } else if ((tail(l) === tail(r))) {
    return 1n;
  } else {
    return -1n;
  }
}

/** returns nil when ok / not checkable, else an error string */
export function xaoLawSanityLoop(law: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const r = xaoLsTrial(law, i);
    if ((r === -1n)) {
      return ("custom law " + String(xaoLawName(law)) + " rejected: its two sides differ on an integer assignment (randomised differential check)");
    } else if ((r === 0n)) {
      return null;
    } else {
      return xaoLawSanityLoop(law, al_wrap((i + 1n)), n);
    }
  }
}

/** Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws. */
export function xaoLawSanity(law: unknown): unknown {
  return xaoLawSanityLoop(law, 0n, 512n);
}

/** stderr note for a law the check cannot evaluate (it stays trusted) */
/** @caps (!io !fs) */
export function xaoLawUncheckedNote(law: unknown): unknown {
  const u = (() => {
    const a = xaoLsUnsupported(xaoLawLhs(law));
    if (al_truthy(a)) {
      return a;
    } else {
      return xaoLsUnsupported(xaoLawRhs(law));
    }
  })();
  if ((u === null)) {
    return null;
  } else {
    return xaoWriteStderr(("custom law " + String(xaoLawName(law)) + ": not checked (uses unsupported operator " + u + "); trusted\n"));
  }
}

/** Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check. */
export function xaoParseLawFormsLoop(forms: readonly unknown[], bmap: XaoSymSet, acc: readonly (readonly unknown[])[]): [boolean, unknown] {
  if ((forms === null)) {
    return cons(true, reverse(acc));
  } else {
    return xaoLetOk(law(xaoParseLawForm(head(forms)))(), (() => {
      const lname = xaoLawName(law);
      if ((al_eq(lname, sym("const-fold")) || bmap.has(lname))) {
        return cons(null, ("custom law name collides with built-in law: " + String(lname)));
      } else {
        const bad = xaoLawSanity(law);
        if ((bad === null)) {
          return xaoParseLawFormsLoop(tail(forms), bmap, cons(law, acc));
        } else {
          return cons(null, bad);
        }
      }
    })());
  }
}

/** Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists. */
export function xaoParseLawForms(forms: readonly unknown[]): [boolean, unknown] {
  const bad = xaoImproperCode(forms);
  if ((!(bad === null))) {
    return cons(null, ("invalid law form (improper/dotted list not allowed): " + formatSexp(bad)));
  } else {
    return xaoParseLawFormsLoop(forms, xaoBuiltinLawNamesMap(), null);
  }
}

/** Read, parse, and sanity-check a custom --laws file. */
/** @caps !fs-ro */
export function xaoLoadLawsFile(path: string): [boolean, unknown] {
  if ((!al_truthy(xaoRegularFileP(path)))) {
    return cons(null, ("laws file not found: " + path));
  } else {
    const pres = xaoParseLisp(readFile(path));
    if ((head(pres) === null)) {
      return cons(null, ("failed to parse laws file " + path + ": " + tail(pres)));
    } else {
      return xaoParseLawForms(tail(pres));
    }
  }
}

/** Return the sound built-in rewrite suite (identity-safe arithmetic, fixnum strength reduction, algebraic, boolean, list laws). */
export function xaoBuiltinLaws(): unknown {
  const rxFix = [cons(sym("x"), sym("fix"))];
  const rxTint = [cons(sym("x"), sym("total-int"))];
  const rxTfix = [cons(sym("x"), sym("total-fix"))];
  const rxyFixInt = [cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-int"))];
  const rxyTint = [cons(sym("x"), sym("total-int")), cons(sym("y"), sym("total-int"))];
  const rxyFix = [cons(sym("x"), sym("fix")), cons(sym("y"), sym("total-fix"))];
  const rxyTfix = [cons(sym("x"), sym("total-fix")), cons(sym("y"), sym("total-fix"))];
  const rxyzTint = [
    cons(sym("x"), sym("total-int")),
    cons(sym("y"), sym("total-int")),
    cons(sym("z"), sym("total-int"))
  ];
  const rxyzTfix = [
    cons(sym("x"), sym("total-fix")),
    cons(sym("y"), sym("total-fix")),
    cons(sym("z"), sym("total-fix"))
  ];
  const rcTotal = [cons(sym("c"), sym("total"))];
  const rxsTotal = [cons(sym("xs"), sym("total"))];
  const rabTotal = [cons(sym("a"), sym("total")), cons(sym("b"), sym("total"))];
  return [
    xaoDefLaw(addZeroR, null, x(), (x + 0n), x, null, null, rxFix),
    xaoDefLaw(addZeroL, null, x(), (0n + x), x, null, null, rxFix),
    xaoDefLaw(subZeroR, null, x(), (x - 0n), x, null, null, rxFix),
    xaoDefLaw(subSelf, null, x(), (x - x), 0n, x(), null, rxTint),
    xaoDefLaw(mulOneR, null, x(), (x * 1n), x, null, null, rxFix),
    xaoDefLaw(mulOneL, null, x(), (1n * x), x, null, null, rxFix),
    xaoDefLaw(mulZeroR, null, x(), (x * 0n), 0n, x(), null, rxTint),
    xaoDefLaw(mulZeroL, null, x(), (0n * x), 0n, x(), null, rxTint),
    xaoDefLaw(addSubCancel, null, x(y), ((x - y) + y), x, y(), null, rxyFixInt),
    xaoDefLaw(subAddCancel, null, x(y), ((x + y) - y), x, y(), null, rxyFixInt),
    xaoDefLaw(fxaddZeroR, null, x(), al_wrap((x + 0n)), x, null, null, rxFix),
    xaoDefLaw(fxaddZeroL, null, x(), al_wrap((0n + x)), x, null, null, rxFix),
    xaoDefLaw(fxsubZeroR, null, x(), al_wrap((x - 0n)), x, null, null, rxFix),
    xaoDefLaw(fxsubSelf, null, x(), al_wrap((x - x)), 0n, x(), null, rxTfix),
    xaoDefLaw(fxaddSubCancel, null, x(y), al_wrap((al_wrap((x - y)) + y)), x, y(), null, rxyFix),
    xaoDefLaw(fxsubAddCancel, null, x(y), al_wrap((al_wrap((x + y)) - y)), x, y(), null, rxyFix),
    xaoDefLaw(fxmulOneR, null, x(), al_wrap((x * 1n)), x, null, null, rxFix),
    xaoDefLaw(fxmulOneL, null, x(), al_wrap((1n * x)), x, null, null, rxFix),
    xaoDefLaw(fxmulZeroR, null, x(), al_wrap((x * 0n)), 0n, x(), null, rxTfix),
    xaoDefLaw(fxmulZeroL, null, x(), al_wrap((0n * x)), 0n, x(), null, rxTfix),
    xaoDefLaw(fxmul2R, null, x(), al_wrap((x * 2n)), al_wrap((x << 1n))),
    xaoDefLaw(fxmul4R, null, x(), al_wrap((x * 4n)), al_wrap((x << 2n))),
    xaoDefLaw(fxmul8R, null, x(), al_wrap((x * 8n)), al_wrap((x << 3n))),
    xaoDefLaw(fxmul2L, null, x(), al_wrap((2n * x)), al_wrap((x << 1n))),
    xaoDefLaw(fxmul4L, null, x(), al_wrap((4n * x)), al_wrap((x << 2n))),
    xaoDefLaw(fxmul8L, null, x(), al_wrap((8n * x)), al_wrap((x << 3n))),
    xaoDefLaw(fxandZeroR, null, x(), (x & 0n), 0n, x(), null, rxTfix),
    xaoDefLaw(fxandZeroL, null, x(), (0n & x), 0n, x(), null, rxTfix),
    xaoDefLaw(fxorZeroR, null, x(), (x | 0n), x, null, null, rxFix),
    xaoDefLaw(fxorZeroL, null, x(), (0n | x), x, null, null, rxFix),
    xaoDefLaw(fxxorZeroR, null, x(), (x ^ 0n), x, null, null, rxFix),
    xaoDefLaw(fxxorZeroL, null, x(), (0n ^ x), x, null, null, rxFix),
    xaoDefLaw(fxxorSelf, null, x(), (x ^ x), 0n, x(), null, rxTfix),
    xaoDefLaw(fxshlZero, null, x(), al_wrap((x << 0n)), x, null, null, rxFix),
    xaoDefLaw(fxshrZero, null, x(), (x >> 0n), x, null, null, rxFix),
    xaoDefLaw(addComm, true, x(y), (x + y), (y + x), x(y), x(y), rxyTint, rxyTint),
    xaoDefLaw(addAssoc, true, x(y, z), ((x + y) + z), (x + (y + z)), x(y, z), x(y, z), rxyzTint, rxyzTint),
    xaoDefLaw(mulComm, true, x(y), (x * y), (y * x), x(y), x(y), rxyTint, rxyTint),
    xaoDefLaw(mulDistrib, true, x(y, z), (x * (y + z)), ((x * y) + (x * z)), x(y, z), x(y, z), rxyzTint, rxyzTint),
    xaoDefLaw(fxaddComm, true, x(y), al_wrap((x + y)), al_wrap((y + x)), x(y), x(y), rxyTfix, rxyTfix),
    xaoDefLaw(fxaddAssoc, true, x(y, z), al_wrap((al_wrap((x + y)) + z)), al_wrap((x + al_wrap((y + z)))), x(y, z), x(y, z), rxyzTfix, rxyzTfix),
    xaoDefLaw(fxmulComm, true, x(y), al_wrap((x * y)), al_wrap((y * x)), x(y), x(y), rxyTfix, rxyTfix),
    xaoDefLaw(fxmulDistrib, true, x(y, z), al_wrap((x * al_wrap((y + z)))), al_wrap((al_wrap((x * y)) + al_wrap((x * z)))), x(y, z), x(y, z), rxyzTfix, rxyzTfix),
    xaoDefLaw(ifTrue, null, a(b), (true ? a : b), a),
    xaoDefLaw(ifFalse, null, a(b), (al_truthy(null) ? a : b), b),
    xaoDefLaw(ifSame, null, c(a), (al_truthy(c) ? a : a), a, c(a), null, rcTotal),
    xaoDefLaw(andTrue, null, x(), (true ? x : null), x),
    xaoDefLaw(andFalse, null, x(), (al_truthy(null) ? x : null), null),
    xaoDefLaw(orFalse, null, x(), (al_truthy(null) ? null : x), x),
    xaoDefLaw(orTrue, null, x(), (true ? true : x), true),
    xaoDefLaw(appendNilL, null, xs(), append(null, xs), xs, null, null, rxsTotal),
    xaoDefLaw(carCons, null, a(b), head(cons(a, b)), a, b(), null, rabTotal),
    xaoDefLaw(cdrCons, null, a(b), tail(cons(a, b)), b, a(), null, rabTotal)
  ];
}

/** Return true if an operator supports exact/fixnum constant folding in the e-graph and proof verifier. */
export function xaoConstFoldOpP(op: unknown): unknown {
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
    default:
    {
      return null;
    }
  }
}

/** Folding to a boxed literal can change identity through constant pooling. */
export function xaoFoldFixnumResult(r: unknown): unknown {
  if (al_truthy(xaoFixnumFits(r))) {
    return cons(true, r);
  } else {
    return cons(null, null);
  }
}

/** Evaluate a binary constant fold when both operands are integers and the result fits in a tagged fixnum. */
export function xaoEvalConstFold(op: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaoIntLitP(a)) && al_truthy(xaoIntLitP(b))))) {
    return cons(null, null);
  } else {
    switch (op) {
      case sym("+"):
      {
        return xaoFoldFixnumResult((a + b));
      }
      case sym("-"):
      {
        return xaoFoldFixnumResult((a - b));
      }
      case sym("*"):
      {
        return xaoFoldFixnumResult((a * b));
      }
      case sym("fx+"):
      {
        return xaoFoldFxBin(Plus, a, b);
      }
      case sym("fx-"):
      {
        return xaoFoldFxBin(_, a, b);
      }
      case sym("fx*"):
      {
        return xaoFoldFxBin(Star, a, b);
      }
      default:
      {
        return cons(null, null);
      }
    }
  }
}

/** Match a list of compiled patterns pointwise against a list of S-expression arguments. */
export function xaoMatchSexpList(pats: unknown, exprs: unknown, env: unknown): unknown {
  if (((pats === null) && (exprs === null))) {
    return cons(true, env);
  } else if (((pats === null) || (exprs === null))) {
    return null;
  } else {
    const r1 = xaoMatchSexp(head(pats), head(exprs), env);
    if ((r1 === null)) {
      return null;
    } else {
      return xaoMatchSexpList(tail(pats), tail(exprs), tail(r1));
    }
  }
}

/** Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification. */
export function xaoMatchSexp(pat: unknown, expr: unknown, env: unknown): unknown {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    const v = tail(pat);
    if (env.has(v)) {
      if (al_equal(env.get(v), expr)) {
        return cons(true, env);
      } else {
        return null;
      }
    } else {
      return cons(true, mapPut(env, v, expr));
    }
  } else if (al_eq(tag, sym("plit"))) {
    if (al_equal(tail(pat), expr)) {
      return cons(true, env);
    } else {
      return null;
    }
  } else if (al_eq(tag, sym("papp"))) {
    if ((pairp(expr) &&
      symbolp(head(expr)) &&
      al_eq(head(expr), nth(1n, pat)) &&
      al_truthy(xaoProperListP(tail(expr))))) {
      return xaoMatchSexpList(nth(2n, pat), tail(expr), env);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Instantiate a list of compiled argument patterns under a matched substitution environment. */
export function xaoSubstSexpList(pats: unknown, env: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return cons(true, reverse(acc));
  } else {
    return xaoLetOk((v(xaoSubstSexp(head(pats), env)))(), xaoSubstSexpList(tail(pats), env, cons(v, acc)));
  }
}

/** Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step. */
export function xaoSubstSexp(pat: unknown, env: unknown): unknown {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    const v = tail(pat);
    if (env.has(v)) {
      return cons(true, env.get(v));
    } else {
      return cons(null, null);
    }
  } else if (al_eq(tag, sym("plit"))) {
    return cons(true, tail(pat));
  } else if (al_eq(tag, sym("papp"))) {
    return xaoLetOk((args(xaoSubstSexpList(nth(2n, pat), env, null)))(), cons(true, cons(nth(1n, pat), args)));
  } else {
    return cons(null, null);
  }
}

/** Return true if an expression is an exact integer literal (excluding f64 floats). */
export function xaoIntLitP(expr: unknown): unknown {
  return (numberp(expr) && al_bool((!f64p(expr))));
}

/** Return true if a variable is statically known to hold a 61-bit fixnum. */
export function xaoVarIsFixP(s: string, intVars: XaoSymAnyMap): boolean {
  const k = al_map_get_or(intVars, s, null);
  return (al_eq(k, sym("fix")) || al_eq(k, true));
}

/** Return true if a variable is statically known to hold an exact integer (fixnum or BigInt). */
export function xaoVarIsIntP(s: string, intVars: XaoSymAnyMap): boolean {
  const k = al_map_get_or(intVars, s, null);
  return (al_eq(k, sym("int")) || (al_eq(k, sym("fix")) || al_eq(k, true)));
}

/** Return true if a variable is statically known to hold a proper list. */
export function xaoVarIsListP(s: string, intVars: XaoSymAnyMap): boolean {
  return al_eq(al_map_get_or(intVars, s, null), sym("list"));
}

/** Return the final element of a non-empty proper list. */
export function xaoLastElem<A>(xs: readonly A[]): A {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaoLastElem(tail(xs));
  }
}

/** Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops. */
export function xaoFixOpP(op: unknown): unknown {
  switch (op) {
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

/** Return true if a unary operator always returns an integer when it does not trap. */
export function xaoIntRet1OpP(op: unknown): unknown {
  switch (op) {
    case sym("len"):
    {
      return true;
    }
    case sym("length"):
    {
      return true;
    }
    case sym("string-length"):
    {
      return true;
    }
    case sym("vec-len"):
    {
      return true;
    }
    case sym("map-len"):
    {
      return true;
    }
    case sym("char-code"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Verify that every argument expression produces an exact integer result. */
export function xaoIntExprListP(args: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoIntResultP(head(args), shadow, intVars))) {
    return xaoIntExprListP(tail(args), shadow, intVars);
  } else {
    return null;
  }
}

/** Conservatively prove that an expression evaluates to an exact integer whenever it does not trap. */
export function xaoIntResultP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_truthy(xaoIntLitP(expr))) {
    return true;
  } else if (symbolp(expr)) {
    return xaoVarIsIntP(expr, intVars);
  } else if ((pairp(expr) && symbolp(head(expr)) && al_truthy(xaoProperListP(expr)))) {
    const op = head(expr);
    const alen = xaoProperListLen(tail(expr));
    if (shadow.has(op)) {
      return null;
    } else if (al_truthy(xaoFixOpP(op))) {
      return (al_bool((alen === 2n)) || (al_eq(op, sym("fx-")) && al_bool((alen === 1n))));
    } else if (al_truthy(xaoIntRet1OpP(op))) {
      return al_bool((alen === 1n));
    } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*")))) {
      return (
        ((alen === 2n) || (al_eq(op, sym("-")) && (alen === 1n)))
          ? xaoIntExprListP(tail(expr), shadow, intVars)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation). */
export function xaoFixResultP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_truthy(xaoIntLitP(expr))) {
    return xaoFixnumFits(expr);
  } else if (symbolp(expr)) {
    return xaoVarIsFixP(expr, intVars);
  } else if ((pairp(expr) && symbolp(head(expr)) && al_truthy(xaoProperListP(expr)))) {
    const op = head(expr);
    const alen = xaoProperListLen(tail(expr));
    return (
      (!shadow.has(op))
        ? (
          al_truthy(xaoFixOpP(op))
            ? (al_bool((alen === 2n)) || (al_eq(op, sym("fx-")) && al_bool((alen === 1n))))
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum. */
export function xaoTotalFixListP(args: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoTotalFixP(head(args), shadow, intVars))) {
    return xaoTotalFixListP(tail(args), shadow, intVars);
  } else {
    return null;
  }
}

/** Prove that an expression evaluates without trapping to a 61-bit fixnum. */
export function xaoTotalFixP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_truthy(xaoIntLitP(expr))) {
    return xaoFixnumFits(expr);
  } else if (symbolp(expr)) {
    return xaoVarIsFixP(expr, intVars);
  } else if ((pairp(expr) && symbolp(head(expr)) && al_truthy(xaoProperListP(expr)))) {
    const op = head(expr);
    const args = tail(expr);
    if ((shadow.has(op) || (!al_truthy(xaoFixOpP(op))))) {
      return null;
    } else {
      const alen = xaoProperListLen(args);
      return (
        ((alen === 2n) || (al_eq(op, sym("fx-")) && (alen === 1n)))
          ? xaoTotalFixListP(args, shadow, intVars)
          : null
      );
    }
  } else {
    return null;
  }
}

/** Verify that every expression in a list is both total (trap-free) and produces an exact integer. */
export function xaoTotalIntListP(args: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoTotalIntP(head(args), shadow, intVars))) {
    return xaoTotalIntListP(tail(args), shadow, intVars);
  } else {
    return null;
  }
}

/** Prove that an expression evaluates without trapping to an exact integer. */
export function xaoTotalIntP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_truthy(xaoIntLitP(expr))) {
    return true;
  } else if (symbolp(expr)) {
    return xaoVarIsIntP(expr, intVars);
  } else if ((pairp(expr) && symbolp(head(expr)) && al_truthy(xaoProperListP(expr)))) {
    const op = head(expr);
    const args = tail(expr);
    if (shadow.has(op)) {
      return null;
    } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*")))) {
      const alen = xaoProperListLen(args);
      return (
        ((alen === 2n) || (al_eq(op, sym("-")) && (alen === 1n)))
          ? xaoTotalIntListP(args, shadow, intVars)
          : null
      );
    } else if (al_truthy(xaoFixOpP(op))) {
      const alen = xaoProperListLen(args);
      return (
        ((alen === 2n) || (al_eq(op, sym("fx-")) && (alen === 1n)))
          ? xaoTotalFixListP(args, shadow, intVars)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Conservatively prove that an expression produces a proper list whenever it does not trap. */
export function xaoListResultP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((expr === null)) {
    return al_bool((!shadow.has(sym("__xa_nil_sym"))));
  } else if (symbolp(expr)) {
    return xaoVarIsListP(expr, intVars);
  } else if ((pairp(expr) && symbolp(head(expr)) && al_truthy(xaoProperListP(expr)))) {
    const op = head(expr);
    if (al_eq(op, sym("quote"))) {
      return (al_truthy(xaoListLenEq(expr, 2n)) ? xaoProperListP(head(tail(expr))) : null);
    } else if (shadow.has(op)) {
      return null;
    } else if (al_eq(op, sym("list"))) {
      return true;
    } else if (al_eq(op, sym("reverse"))) {
      return xaoListLenEq(tail(expr), 1n);
    } else if (al_eq(op, sym("cons"))) {
      return (
        al_truthy(xaoListLenEq(tail(expr), 2n))
          ? xaoListResultP(nth(2n, expr), shadow, intVars)
          : null
      );
    } else if (al_eq(op, sym("append"))) {
      const args = tail(expr);
      if ((args === null)) {
        return true;
      } else {
        return xaoListResultP(xaoLastElem(args), shadow, intVars);
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Return true if a unary type/boolean predicate never traps on any Alien value. */
export function xaoTotalPred1OpP(op: unknown): unknown {
  switch (op) {
    case sym("not"):
    {
      return true;
    }
    case sym("null"):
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
    case sym("stringp"):
    {
      return true;
    }
    case sym("symbolp"):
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
    case sym("f64p"):
    {
      return true;
    }
    case sym("f32-vecp"):
    {
      return true;
    }
    case sym("f64-vecp"):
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
    default:
    {
      return null;
    }
  }
}

/** Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =). */
export function xaoTotalCmpIntOpP(op: unknown): unknown {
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
    default:
    {
      return null;
    }
  }
}

/** Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=). */
export function xaoTotalCmpFixOpP(op: unknown): unknown {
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

/** Verify that every expression in a list is guaranteed not to trap. */
export function xaoTotalExprListP(args: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoTotalExprP(head(args), shadow, intVars))) {
    return xaoTotalExprListP(tail(args), shadow, intVars);
  } else {
    return null;
  }
}

/** Conservatively prove that an expression terminates without trapping (safe to drop or reorder). */
export function xaoTotalExprP(expr: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((!pairp(expr))) {
    return true;
  } else if ((!(symbolp(head(expr)) && al_truthy(xaoProperListP(expr))))) {
    return null;
  } else {
    const op = head(expr);
    const args = tail(expr);
    if ((al_eq(op, sym("quote")) || al_eq(op, sym("lambda")))) {
      return true;
    } else if (al_eq(op, sym("if"))) {
      const alen = xaoProperListLen(args);
      return (((alen === 2n) || (alen === 3n)) ? xaoTotalExprListP(args, shadow, intVars) : null);
    } else if ((al_eq(op, sym("and")) || al_eq(op, sym("or")) || al_eq(op, sym("progn")))) {
      return xaoTotalExprListP(args, shadow, intVars);
    } else if (shadow.has(op)) {
      return null;
    } else {
      const alen = xaoProperListLen(args);
      if (al_truthy(xaoTotalPred1OpP(op))) {
        return ((alen === 1n) ? xaoTotalExprListP(args, shadow, intVars) : null);
      } else if ((al_eq(op, sym("eq")) ||
        al_eq(op, sym("equal")) ||
        al_eq(op, sym("cons")) ||
        al_eq(op, sym("append")))) {
        return ((alen === 2n) ? xaoTotalExprListP(args, shadow, intVars) : null);
      } else if (al_eq(op, sym("reverse"))) {
        return ((alen === 1n) ? xaoTotalExprListP(args, shadow, intVars) : null);
      } else if ((al_eq(op, sym("list")) || al_eq(op, sym("vec")))) {
        return xaoTotalExprListP(args, shadow, intVars);
      } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*")))) {
        return (
          ((alen === 2n) || (al_eq(op, sym("-")) && (alen === 1n)))
            ? xaoTotalIntListP(args, shadow, intVars)
            : null
        );
      } else if (al_truthy(xaoTotalCmpIntOpP(op))) {
        return ((alen === 2n) ? xaoTotalIntListP(args, shadow, intVars) : null);
      } else if (al_truthy(xaoFixOpP(op))) {
        return (
          ((alen === 2n) || (al_eq(op, sym("fx-")) && (alen === 1n)))
            ? xaoTotalFixListP(args, shadow, intVars)
            : null
        );
      } else if (al_truthy(xaoTotalCmpFixOpP(op))) {
        return ((alen === 2n) ? xaoTotalFixListP(args, shadow, intVars) : null);
      } else {
        return null;
      }
    }
  }
}

/** Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression. */
export function xaoExprSatisfiesReqP(e: unknown, kind: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_eq(kind, sym("int"))) {
    return xaoIntResultP(e, shadow, intVars);
  } else if (al_eq(kind, sym("fix"))) {
    return xaoFixResultP(e, shadow, intVars);
  } else if (al_eq(kind, sym("total-int"))) {
    return xaoTotalIntP(e, shadow, intVars);
  } else if (al_eq(kind, sym("total-fix"))) {
    return xaoTotalFixP(e, shadow, intVars);
  } else if (al_eq(kind, sym("list"))) {
    return xaoListResultP(e, shadow, intVars);
  } else if (al_eq(kind, sym("total"))) {
    return xaoTotalExprP(e, shadow, intVars);
  } else {
    return null;
  }
}

/** Return true if any pattern in a list references a lexically shadowed operator or literal symbol. */
export function xaoPatUsesShadowListP(pats: unknown, shadow: unknown): unknown {
  if ((pats === null)) {
    return null;
  } else if (al_truthy(xaoPatUsesShadowP(head(pats), shadow))) {
    return true;
  } else {
    return xaoPatUsesShadowListP(tail(pats), shadow);
  }
}

/** Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding. */
export function xaoPatUsesShadowP(pat: unknown, shadow: unknown): unknown {
  if (((shadow === null) || (al_len(shadow) === 0n))) {
    return null;
  } else {
    const tag = head(pat);
    if (al_eq(tag, sym("papp"))) {
      return (shadow.has(nth(1n, pat)) ? true : xaoPatUsesShadowListP(nth(2n, pat), shadow));
    } else if (al_eq(tag, sym("plit"))) {
      const v = tail(pat);
      if ((v === null)) {
        return al_bool(shadow.has(sym("__xa_nil_sym")));
      } else if (symbolp(v)) {
        return al_bool(shadow.has(v));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Verify that every matched variable requiring purity bound a pure expression. */
export function xaoCheckEnvPure(pvars: unknown, env: unknown, impureFns: unknown, shadow: unknown): unknown {
  if ((pvars === null)) {
    return true;
  } else {
    const v = head(pvars);
    if ((!env.has(v))) {
      return null;
    } else if (al_truthy(xaoPureExprShP(env.get(v), shadow, impureFns))) {
      return xaoCheckEnvPure(tail(pvars), env, impureFns, shadow);
    } else {
      return null;
    }
  }
}

/** Verify that every matched variable satisfies its law's type and totality guard requirements. */
export function xaoCheckEnvReqs(reqs: unknown, env: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((reqs === null)) {
    return true;
  } else {
    const rq = head(reqs);
    const v = head(rq);
    const kind = tail(rq);
    if ((!env.has(v))) {
      return null;
    } else if (al_truthy(xaoExprSatisfiesReqP(env.get(v), kind, shadow, intVars))) {
      return xaoCheckEnvReqs(tail(reqs), env, shadow, intVars);
    } else {
      return null;
    }
  }
}

/** Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards. */
export function xaoVerifyRootStep(subFrom: unknown, subTo: unknown, ruleName: unknown, dir: unknown, lawMap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_eq(ruleName, sym("const-fold"))) {
    if ((al_eq(dir, sym("fwd")) &&
      pairp(subFrom) &&
      al_truthy(xaoListLenEq(subFrom, 3n)) &&
      symbolp(head(subFrom)) &&
      (!shadow.has(head(subFrom))))) {
      const ev = xaoEvalConstFold(nth(0n, subFrom), nth(1n, subFrom), nth(2n, subFrom));
      return (al_truthy(head(ev)) ? (numberp(subTo) && al_equal(tail(ev), subTo)) : null);
    } else {
      return null;
    }
  } else if ((!lawMap.has(ruleName))) {
    return null;
  } else {
    const law = lawMap.get(ruleName);
    if ((al_truthy(xaoPatUsesShadowP(xaoLawLhs(law), shadow)) ||
      al_truthy(xaoPatUsesShadowP(xaoLawRhs(law), shadow)))) {
      return null;
    } else if (al_eq(dir, sym("fwd"))) {
      const m = xaoMatchSexp(xaoLawLhs(law), subFrom, new Map());
      if ((m === null)) {
        return null;
      } else {
        const env = tail(m);
        if ((!(al_truthy(xaoCheckEnvPure(xaoLawFwdPure(law), env, impureFns, shadow)) &&
          al_truthy(xaoCheckEnvReqs(xaoLawFwdReqs(law), env, shadow, intVars))))) {
          return null;
        } else {
          const inst = xaoSubstSexp(xaoLawRhs(law), env);
          return (al_truthy(head(inst)) ? al_equal(tail(inst), subTo) : null);
        }
      }
    } else if ((al_eq(dir, sym("bwd")) && al_truthy(xaoLawBidi(law)))) {
      const m = xaoMatchSexp(xaoLawRhs(law), subFrom, new Map());
      if ((m === null)) {
        return null;
      } else {
        const env = tail(m);
        if ((!(al_truthy(xaoCheckEnvPure(xaoLawBwdPure(law), env, impureFns, shadow)) &&
          al_truthy(xaoCheckEnvReqs(xaoLawBwdReqs(law), env, shadow, intVars))))) {
          return null;
        } else {
          const inst = xaoSubstSexp(xaoLawLhs(law), env);
          return (al_truthy(head(inst)) ? al_equal(tail(inst), subTo) : null);
        }
      }
    } else {
      return null;
    }
  }
}

/**
 * Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
 * or (cons t (cons a b)) if exactly 1 diff.
 */
export function xaoFindSingleDiffLoop(xs: unknown, ys: unknown, found: unknown): unknown {
  if (((xs === null) && (ys === null))) {
    if ((found === null)) {
      return null;
    } else {
      return cons(true, found);
    }
  } else if (((!pairp(xs)) || (!pairp(ys)))) {
    return null;
  } else if (al_equal(head(xs), head(ys))) {
    return xaoFindSingleDiffLoop(tail(xs), tail(ys), found);
  } else if ((!(found === null))) {
    return null;
  } else {
    return xaoFindSingleDiffLoop(tail(xs), tail(ys), cons(head(xs), head(ys)));
  }
}

/** Find the unique differing binding RHS between two structurally identical let binding lists. */
export function xaoFindSingleBindDiff(b1: unknown, b2: unknown, found: unknown): unknown {
  if (((b1 === null) && (b2 === null))) {
    if ((found === null)) {
      return null;
    } else {
      return cons(true, found);
    }
  } else if (((!pairp(b1)) || (!pairp(b2)))) {
    return null;
  } else {
    const p1 = head(b1);
    const p2 = head(b2);
    if ((!(pairp(p1) &&
      pairp(p2) &&
      al_truthy(xaoListLenEq(p1, 2n)) &&
      al_truthy(xaoListLenEq(p2, 2n)) &&
      al_equal(head(p1), head(p2))))) {
      return null;
    } else if (al_equal(head(tail(p1)), head(tail(p2)))) {
      return xaoFindSingleBindDiff(tail(b1), tail(b2), found);
    } else if ((!(found === null))) {
      return null;
    } else {
      return xaoFindSingleBindDiff(tail(b1), tail(b2), cons(head(tail(p1)), head(tail(p2))));
    }
  }
}

/** Infer fix/int/list type knowledge for a binding's RHS and store it into the target type map. */
export function xaoBindUpdateIntvarsInto(b: unknown, shadow: unknown, evalIv: unknown, targetIv: unknown): unknown {
  const vs = xaoBindVarSym(b);
  if ((vs === null)) {
    return targetIv;
  } else {
    const hasRhs = (pairp(b) ? xaoListLenEq(b, 2n) : null);
    if ((al_truthy(hasRhs) && al_truthy(xaoFixResultP(head(tail(b)), shadow, evalIv)))) {
      return mapPut(targetIv, vs, sym("fix"));
    } else if ((al_truthy(hasRhs) && al_truthy(xaoIntResultP(head(tail(b)), shadow, evalIv)))) {
      return mapPut(targetIv, vs, sym("int"));
    } else if ((al_truthy(hasRhs) && al_truthy(xaoListResultP(head(tail(b)), shadow, evalIv)))) {
      return mapPut(targetIv, vs, sym("list"));
    } else {
      return mapDel(targetIv, vs);
    }
  }
}

/** Update an integer/list type environment in place from one let* binding. */
export function xaoBindUpdateIntvars(b: unknown, shadow: unknown, iv: unknown): unknown {
  return xaoBindUpdateIntvarsInto(b, shadow, iv, iv);
}

/** Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope. */
export function xaoLetUpdateEnvs(binds: unknown, shadow: unknown, iv: unknown, bsh: unknown, biv: unknown): unknown {
  if ((binds === null)) {
    return [bsh, biv];
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    if ((vs === null)) {
      return xaoLetUpdateEnvs(tail(binds), shadow, iv, bsh, biv);
    } else {
      return xaoLetUpdateEnvs(tail(binds), shadow, iv, mapPut(bsh, vs, true), xaoBindUpdateIntvarsInto(b, shadow, iv, biv));
    }
  }
}

/** Advance shadow and type environments through sequential let* bindings up to a target binding. */
export function xaoLetstarStepEnvs(binds: unknown, targetB: unknown, shadow: unknown, iv: unknown): unknown {
  if ((binds === null)) {
    return [shadow, iv];
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    if (al_equal(b, targetB)) {
      return [shadow, iv];
    } else {
      const sh1 = ((vs === null) ? shadow : mapPut(shadow, vs, true));
      const iv1 = xaoBindUpdateIntvars(b, shadow, iv);
      return xaoLetstarStepEnvs(tail(binds), targetB, sh1, iv1);
    }
  }
}

/** Find the single differing expression in two lists while invalidating type facts for preceding setq mutations. */
export function xaoFindSingleDiffPrefix(xs: unknown, ys: unknown, iv: unknown, found: unknown): unknown {
  if (((xs === null) && (ys === null))) {
    if ((found === null)) {
      return null;
    } else {
      return cons(true, found);
    }
  } else if (((!pairp(xs)) || (!pairp(ys)))) {
    return null;
  } else if (al_equal(head(xs), head(ys))) {
    const iv1 = ((found === null) ? xaoIntvarsDelSyms(xaoCollectSetqVars(head(xs), null), iv) : iv);
    return xaoFindSingleDiffPrefix(tail(xs), tail(ys), iv1, found);
  } else if ((!(found === null))) {
    return null;
  } else {
    return xaoFindSingleDiffPrefix(tail(xs), tail(ys), iv, [head(xs), head(ys), iv]);
  }
}

/** Find the single differing binding RHS while invalidating type facts for earlier binding setqs. */
export function xaoFindSingleBindDiffIv(b1: unknown, b2: unknown, iv: unknown, found: unknown): unknown {
  if (((b1 === null) && (b2 === null))) {
    if ((found === null)) {
      return null;
    } else {
      return cons(true, found);
    }
  } else if (((!pairp(b1)) || (!pairp(b2)))) {
    return null;
  } else {
    const p1 = head(b1);
    const p2 = head(b2);
    if ((!(pairp(p1) &&
      pairp(p2) &&
      al_truthy(xaoListLenEq(p1, 2n)) &&
      al_truthy(xaoListLenEq(p2, 2n)) &&
      al_equal(head(p1), head(p2))))) {
      return null;
    } else if (al_equal(head(tail(p1)), head(tail(p2)))) {
      const iv1 = ((found === null) ? xaoIntvarsDelSyms(xaoCollectSetqVars(head(tail(p1)), null), iv) : iv);
      return xaoFindSingleBindDiffIv(tail(b1), tail(b2), iv1, found);
    } else if ((!(found === null))) {
      return null;
    } else {
      return xaoFindSingleBindDiffIv(tail(b1), tail(b2), iv, [head(tail(p1)), head(tail(p2)), iv]);
    }
  }
}

/** Find the single differing let* binding RHS while tracking sequential shadowing and setq invalidation. */
export function xaoFindLetstarBindDiff(b1: unknown, b2: unknown, shadow: unknown, iv: unknown, muts: unknown, found: unknown): unknown {
  if (((b1 === null) && (b2 === null))) {
    if ((found === null)) {
      return null;
    } else {
      return cons(true, found);
    }
  } else if (((!pairp(b1)) || (!pairp(b2)))) {
    return null;
  } else {
    const p1 = head(b1);
    const p2 = head(b2);
    if ((!(pairp(p1) &&
      pairp(p2) &&
      al_truthy(xaoListLenEq(p1, 2n)) &&
      al_truthy(xaoListLenEq(p2, 2n)) &&
      al_equal(head(p1), head(p2))))) {
      return null;
    } else if (al_equal(head(tail(p1)), head(tail(p2)))) {
      const vs = xaoBindVarSym(p1);
      const sh1 = ((vs === null) ? shadow : mapPut(shadow, vs, true));
      const iv0 = xaoIntvarsDelSyms(xaoCollectSetqVars(head(tail(p1)), null), iv);
      const iv1 = xaoIntvarsDelSyms(muts, xaoBindUpdateIntvars(p1, shadow, iv0));
      return xaoFindLetstarBindDiff(tail(b1), tail(b2), sh1, iv1, muts, found);
    } else if ((!(found === null))) {
      return null;
    } else {
      const rec = [head(tail(p1)), head(tail(p2)), shadow, iv];
      return xaoFindLetstarBindDiff(tail(b1), tail(b2), shadow, iv, muts, rec);
    }
  }
}

/** Compute the shadow and type environments active in a let* body after all sequential bindings. */
export function xaoLetstarFinalEnvs(binds: unknown, shadow: unknown, iv: unknown, muts: unknown): unknown {
  if ((binds === null)) {
    return [shadow, iv];
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    const sh1 = ((vs === null) ? shadow : mapPut(shadow, vs, true));
    const iv0 = (
      (pairp(b) && pairp(tail(b)))
        ? xaoIntvarsDelSyms(xaoCollectSetqVars(head(tail(b)), null), iv)
        : iv
    );
    const iv1 = xaoIntvarsDelSyms(muts, xaoBindUpdateIntvars(b, shadow, iv0));
    return xaoLetstarFinalEnvs(tail(binds), sh1, iv1, muts);
  }
}

/** Collect all variables mutated by setq inside the RHS expressions of a binding list. */
export function xaoBindsRhsSetqSyms(binds: unknown, acc: unknown): unknown {
  if ((binds === null)) {
    return acc;
  } else {
    const b = head(binds);
    if ((pairp(b) && pairp(tail(b)))) {
      return xaoBindsRhsSetqSyms(tail(binds), xaoCollectSetqVars(head(tail(b)), acc));
    } else {
      return xaoBindsRhsSetqSyms(tail(binds), acc);
    }
  }
}

/** Zero-trust congruence step verifier locating the single rewritten subterm across scoping and control forms. */
export function xaoVerifyOneStepCtx(from: unknown, to_2: unknown, ruleName: unknown, dir: unknown, lawMap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if (al_equal(from, to_2)) {
    return null;
  } else if (al_truthy(xaoVerifyRootStep(from, to_2, ruleName, dir, lawMap, impureFns, shadow, intVars))) {
    return true;
  } else if ((!(pairp(from) &&
    pairp(to_2) &&
    al_truthy(xaoProperListP(from)) &&
    al_truthy(xaoProperListP(to_2)) &&
    symbolp(head(from)) &&
    al_eq(head(from), head(to_2))))) {
    return null;
  } else {
    const hd = head(from);
    if (al_eq(hd, sym("quote"))) {
      return null;
    } else if (al_eq(hd, sym("defvar"))) {
      return null;
    } else if (al_eq(hd, sym("->>"))) {
      return null;
    } else if ((al_eq(hd, sym("future")) &&
      al_truthy(xaoListLenEq(from, 2n)) &&
      al_truthy(xaoListLenEq(to_2, 2n)))) {
      return xaoVerifyOneStepCtx(head(tail(from)), head(tail(to_2)), ruleName, dir, lawMap, impureFns, shadow, intVars);
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) &&
      (xaoProperListLen(from) >= 3n) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
      const b1 = head(tail(from));
      const b2 = head(tail(to_2));
      const body1 = tail(tail(from));
      const body2 = tail(tail(to_2));
      if (al_equal(b1, b2)) {
        if ((!al_truthy(xaoProperListP(b1)))) {
          return null;
        } else {
          const muts = xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, null));
          const iv0 = xaoIntvarsDelSyms(muts, intVars);
          const [bsh, biv0] = xaoLetUpdateEnvs(b1, shadow, iv0, shadow, iv0);
          const biv = xaoIntvarsDelSyms(muts, biv0);
          const d = xaoFindSingleDiffPrefix(body1, body2, biv, null);
          return (
            (!(d === null))
              ? (() => {
                const rec = tail(d);
                return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, bsh, al_at(rec, 2n));
              })()
              : null
          );
        }
      } else if (al_equal(body1, body2)) {
        const muts = xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, null));
        const iv0 = xaoIntvarsDelSyms(muts, intVars);
        const d = xaoFindSingleBindDiffIv(b1, b2, iv0, null);
        return (
          (!(d === null))
            ? (() => {
              const rec = tail(d);
              return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, shadow, al_at(rec, 2n));
            })()
            : null
        );
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("let*")) &&
      (xaoProperListLen(from) >= 3n) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
      const b1 = head(tail(from));
      const b2 = head(tail(to_2));
      const body1 = tail(tail(from));
      const body2 = tail(tail(to_2));
      if (al_equal(b1, b2)) {
        if ((!al_truthy(xaoProperListP(b1)))) {
          return null;
        } else {
          const muts = xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, null));
          const iv0 = xaoIntvarsDelSyms(muts, intVars);
          const [bsh, biv] = xaoLetstarFinalEnvs(b1, shadow, iv0, muts);
          const d = xaoFindSingleDiffPrefix(body1, body2, biv, null);
          return (
            (!(d === null))
              ? (() => {
                const rec = tail(d);
                return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, bsh, al_at(rec, 2n));
              })()
              : null
          );
        }
      } else if (al_equal(body1, body2)) {
        const muts = xaoCollectSetqVarsList(body1, xaoBindsRhsSetqSyms(b1, null));
        const iv0 = xaoIntvarsDelSyms(muts, intVars);
        const d = xaoFindLetstarBindDiff(b1, b2, shadow, iv0, muts, null);
        return (
          (!(d === null))
            ? (() => {
              const rec = tail(d);
              return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, al_at(rec, 2n), al_at(rec, 3n));
            })()
            : null
        );
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("lambda")) &&
      (xaoProperListLen(from) >= 3n) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))) &&
      al_equal(head(tail(from)), head(tail(to_2))) &&
      al_truthy(xaoProperListP(head(tail(from)))))) {
      const psh = xaoShadowAddParams(head(tail(from)), shadow);
      const muts = xaoCollectSetqVarsList(tail(tail(from)), null);
      const piv = xaoIntvarsDelSyms(muts, xaoIntvarsDelParams(head(tail(from)), intVars));
      const d = xaoFindSingleDiffPrefix(tail(tail(from)), tail(tail(to_2)), piv, null);
      return (
        (!(d === null))
          ? (() => {
            const rec = tail(d);
            return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, psh, al_at(rec, 2n));
          })()
          : null
      );
    } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) &&
      (xaoProperListLen(from) >= 4n) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))) &&
      al_equal(head(tail(from)), head(tail(to_2))) &&
      al_truthy(xaoProperListP(head(tail(from)))))) {
      const rhs1 = nth(2n, from);
      const rhs2 = nth(2n, to_2);
      const body1 = tail(tail(tail(from)));
      const body2 = tail(tail(tail(to_2)));
      if (al_equal(body1, body2)) {
        return xaoVerifyOneStepCtx(rhs1, rhs2, ruleName, dir, lawMap, impureFns, shadow, intVars);
      } else if (al_equal(rhs1, rhs2)) {
        const bsh = xaoShadowAddParams(head(tail(from)), shadow);
        const iv0 = xaoIntvarsDelSyms(xaoCollectSetqVars(rhs1, null), intVars);
        const biv = xaoIntvarsDelParams(head(tail(from)), iv0);
        const d = xaoFindSingleDiffPrefix(body1, body2, biv, null);
        return (
          (!(d === null))
            ? (() => {
              const rec = tail(d);
              return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, bsh, al_at(rec, 2n));
            })()
            : null
        );
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("case")) &&
      (xaoProperListLen(from) >= 2n) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
      const s1 = head(tail(from));
      const s2 = head(tail(to_2));
      const cs1 = tail(tail(from));
      const cs2 = tail(tail(to_2));
      if (al_equal(cs1, cs2)) {
        return xaoVerifyOneStepCtx(s1, s2, ruleName, dir, lawMap, impureFns, shadow, intVars);
      } else if (al_equal(s1, s2)) {
        const d = xaoFindSingleDiffLoop(cs1, cs2, null);
        if ((d === null)) {
          return null;
        } else {
          const c1 = head(tail(d));
          const c2 = tail(tail(d));
          if ((!(pairp(c1) &&
            pairp(c2) &&
            al_truthy(xaoProperListP(c1)) &&
            al_truthy(xaoProperListP(c2)) &&
            pairp(tail(c1)) &&
            pairp(tail(c2)) &&
            al_equal(head(c1), head(c2))))) {
            return null;
          } else {
            const iv0 = xaoIntvarsDelSyms(xaoCollectSetqVars(s1, null), intVars);
            const db = xaoFindSingleDiffPrefix(tail(c1), tail(c2), iv0, null);
            return (
              (!(db === null))
                ? (() => {
                  const rec = tail(db);
                  return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, shadow, al_at(rec, 2n));
                })()
                : null
            );
          }
        }
      } else {
        return null;
      }
    } else if (((al_eq(hd, sym("match")) || al_eq(hd, sym("recv-match"))) &&
      (xaoProperListLen(from) >= (al_eq(hd, sym("match")) ? 2n : 1n)) &&
      al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
      const isM = al_eq(hd, sym("match"));
      const s1 = (al_truthy(isM) ? head(tail(from)) : null);
      const s2 = (al_truthy(isM) ? head(tail(to_2)) : null);
      const cs1 = (al_truthy(isM) ? tail(tail(from)) : tail(from));
      const cs2 = (al_truthy(isM) ? tail(tail(to_2)) : tail(to_2));
      if ((al_truthy(isM) && al_equal(cs1, cs2))) {
        return xaoVerifyOneStepCtx(s1, s2, ruleName, dir, lawMap, impureFns, shadow, intVars);
      } else if (((!al_truthy(isM)) || al_equal(s1, s2))) {
        const d = xaoFindSingleDiffLoop(cs1, cs2, null);
        if ((d === null)) {
          return null;
        } else {
          const c1 = head(tail(d));
          const c2 = tail(tail(d));
          if ((!(pairp(c1) &&
            pairp(c2) &&
            al_truthy(xaoProperListP(c1)) &&
            al_truthy(xaoProperListP(c2)) &&
            pairp(tail(c1)) &&
            pairp(tail(c2))))) {
            return null;
          } else if (((!al_truthy(isM)) &&
            pairp(head(c1)) &&
            pairp(head(c2)) &&
            symbolp(head(head(c1))) &&
            al_equal(stringDowncase(String(head(head(c1)))), ":after") &&
            al_equal(head(head(c1)), head(head(c2))))) {
            const a1 = head(c1);
            const a2 = head(c2);
            if ((al_equal(tail(c1), tail(c2)) &&
              pairp(tail(a1)) &&
              pairp(tail(a2)) &&
              al_equal(tail(tail(a1)), tail(tail(a2))))) {
              return xaoVerifyOneStepCtx(head(tail(a1)), head(tail(a2)), ruleName, dir, lawMap, impureFns, shadow, intVars);
            } else if (al_equal(a1, a2)) {
              const iv0 = xaoIntvarsDelSyms(xaoCollectSetqVarsList(tail(a1), null), intVars);
              const db = xaoFindSingleDiffPrefix(tail(c1), tail(c2), iv0, null);
              return (
                (!(db === null))
                  ? (() => {
                    const rec = tail(db);
                    return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, shadow, al_at(rec, 2n));
                  })()
                  : null
              );
            } else {
              return null;
            }
          } else if ((!(al_equal(head(c1), head(c2))))) {
            return null;
          } else {
            const pvars = xaoCollectMatchPatVars(head(c1), null);
            const csh = xaoShadowAddSyms(pvars, shadow);
            const iv0 = (al_truthy(isM) ? xaoIntvarsDelSyms(xaoCollectSetqVars(s1, null), intVars) : intVars);
            const civ = xaoIntvarsDelSyms(pvars, iv0);
            const db = xaoFindSingleDiffPrefix(tail(c1), tail(c2), civ, null);
            return (
              (!(db === null))
                ? (
                  (!(symbolp(head(al_at(tail(db), 0n))) &&
                    al_equal(stringDowncase(String(head(al_at(tail(db), 0n)))), ":when")))
                    ? (() => {
                      const rec = tail(db);
                      return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, csh, al_at(rec, 2n));
                    })()
                    : null
                )
                : null
            );
          }
        }
      } else {
        return null;
      }
    } else if ((al_eq(hd, sym("cond")) && al_truthy(xaoListLenEq(from, xaoProperListLen(to_2))))) {
      const d = xaoFindSingleDiffPrefix(tail(from), tail(to_2), intVars, null);
      if ((d === null)) {
        return null;
      } else {
        const drec = tail(d);
        const c1 = al_at(drec, 0n);
        const c2 = al_at(drec, 1n);
        const iv0 = al_at(drec, 2n);
        if ((!(pairp(c1) &&
          pairp(c2) &&
          al_truthy(xaoProperListP(c1)) &&
          al_truthy(xaoProperListP(c2)) &&
          al_truthy(xaoListLenEq(c1, xaoProperListLen(c2)))))) {
          return null;
        } else {
          const dc = xaoFindSingleDiffPrefix(c1, c2, iv0, null);
          if ((dc === null)) {
            return null;
          } else {
            const crec = tail(dc);
            if ((al_equal(al_at(crec, 0n), head(c1)) && (al_eq(head(c1), sym("else")) || al_eq(head(c1), true)))) {
              return null;
            } else {
              return xaoVerifyOneStepCtx(al_at(crec, 0n), al_at(crec, 1n), ruleName, dir, lawMap, impureFns, shadow, al_at(crec, 2n));
            }
          }
        }
      }
    } else if (al_eq(hd, sym("while"))) {
      const ivW = xaoIntvarsDelSyms(xaoCollectSetqVarsList(tail(from), null), intVars);
      const d = xaoFindSingleDiffLoop(tail(from), tail(to_2), null);
      return (
        (!(d === null))
          ? xaoVerifyOneStepCtx(head(tail(d)), tail(tail(d)), ruleName, dir, lawMap, impureFns, shadow, ivW)
          : null
      );
    } else if ((al_eq(hd, sym("setq")) &&
      al_truthy(xaoListLenEq(from, 3n)) &&
      al_truthy(xaoListLenEq(to_2, 3n)) &&
      al_equal(head(tail(from)), head(tail(to_2))))) {
      return xaoVerifyOneStepCtx(nth(2n, from), nth(2n, to_2), ruleName, dir, lawMap, impureFns, shadow, intVars);
    } else {
      const d = xaoFindSingleDiffPrefix(tail(from), tail(to_2), intVars, null);
      return (
        (!(d === null))
          ? (() => {
            const rec = tail(d);
            return xaoVerifyOneStepCtx(al_at(rec, 0n), al_at(rec, 1n), ruleName, dir, lawMap, impureFns, shadow, al_at(rec, 2n));
          })()
          : null
      );
    }
  }
}

/** Verify a single equational rewrite step under empty lexical shadow and type environments. */
export function xaoVerifyOneStep(from: unknown, to_2: unknown, ruleName: unknown, dir: unknown, lawMap: unknown, impureFns: unknown): unknown {
  return xaoVerifyOneStepCtx(from, to_2, ruleName, dir, lawMap, impureFns, new Map(), new Map());
}

/** Replay and verify a sequential chain of proof steps from source expression to target expression. */
export function xaoVerifyChainLoop(cur: unknown, target: unknown, steps: unknown, lawMap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((steps === null)) {
    return al_equal(cur, target);
  } else {
    const st = head(steps);
    const sfrom = nth(0n, st);
    const sto = nth(1n, st);
    const srule = nth(2n, st);
    const sdir = nth(3n, st);
    if ((!(al_equal(cur, sfrom)))) {
      return null;
    } else if ((!(al_truthy(xaoVerifyOneStepCtx(sfrom, sto, srule, sdir, lawMap, impureFns, shadow, intVars))))) {
      return null;
    } else {
      return xaoVerifyChainLoop(sto, target, tail(steps), lawMap, impureFns, shadow, intVars);
    }
  }
}

/** Independently verify an entire e-graph proof certificate under a lexical shadow and type context. */
export function xaoVerifyRewriteCtx(origExpr: unknown, optExpr: unknown, proofSteps: unknown, laws: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if ((proofSteps === null)) {
    return al_equal(origExpr, optExpr);
  } else {
    const lawMap = xaoBuildLawMap(laws);
    return xaoVerifyChainLoop(origExpr, optExpr, proofSteps, lawMap, impureFns, shadow, intVars);
  }
}

/** Independently verify an equational proof certificate with an interprocedural impure-function map. */
export function xaoVerifyRewriteWith(origExpr: unknown, optExpr: unknown, proofSteps: unknown, laws: unknown, impureFns: unknown): unknown {
  return xaoVerifyRewriteCtx(origExpr, optExpr, proofSteps, laws, impureFns, new Map(), new Map());
}

/** Independently verify an equational proof certificate under default empty environments. */
export function xaoVerifyRewrite(origExpr: unknown, optExpr: unknown, proofSteps: unknown, laws: unknown): unknown {
  return xaoVerifyRewriteCtx(origExpr, optExpr, proofSteps, laws, null, new Map(), new Map());
}

/** Construct an empty 8-slot HAMT-backed e-graph state vector. */
export function xaoEgEmpty(): unknown {
  return [0n, new Map(), new Map(), new Map(), new Map(), null, new Map(), new Map()];
}

/** Return the next fresh e-node ID counter from an e-graph. */
export function xaoEgNext(eg: readonly unknown[]): bigint {
  return al_at(eg, 0n);
}

/** Return the union-find parent HAMT from an e-graph. */
export function xaoEgUf(eg: readonly unknown[]): XaoIntMap {
  return al_at(eg, 1n);
}

/** Return the node-ID to node-data HAMT from an e-graph. */
export function xaoEgRaw(eg: readonly unknown[]): XaoRawTable {
  return al_at(eg, 2n);
}

/** Return the canonical e-node hash-consing HAMT from an e-graph. */
export function xaoEgHcons(eg: readonly unknown[]): XaoHconsMap {
  return al_at(eg, 3n);
}

/** Return the root class-ID to member node-ID list HAMT from an e-graph. */
export function xaoEgClasses(eg: readonly unknown[]): XaoClassMap {
  return al_at(eg, 4n);
}

/** Return the accumulated proof-edge list recording every union and congruence merge. */
export function xaoEgPedges(eg: readonly unknown[]): readonly (readonly unknown[])[] {
  return al_at(eg, 5n);
}

/** Return the HAMT of node IDs marked reduced by directional rewrites (for extraction tie-breaking). */
export function xaoEgReduced(eg: readonly unknown[]): XaoIntSet {
  return al_at(eg, 6n);
}

/** Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching. */
export function xaoEgOpnids(eg: readonly unknown[]): XaoOpnidsMap {
  return al_at(eg, 7n);
}

/** Return the (leaf ...) or (app op args) e-node shape from a node-data record. */
export function xaoNdEnode(nd: readonly unknown[]): unknown {
  return al_at(nd, 0n);
}

/** Return the concrete representative S-expression stored in a node-data record. */
export function xaoNdExpr(nd: readonly unknown[]): unknown {
  return al_at(nd, 1n);
}

/** Return the cached AST size stored in a node-data record. */
export function xaoNdSize(nd: readonly unknown[]): bigint {
  return al_at(nd, 2n);
}

/** Return the cached purity flag stored in a node-data record. */
export function xaoNdPure(nd: readonly unknown[]): unknown {
  return al_at(nd, 3n);
}

/** Follow union-find parent links in the HAMT to find an e-class's canonical root ID. */
export function xaoFind(cid: bigint, uf: XaoIntMap): bigint {
  const par = al_map_get_or(uf, cid, -1n);
  if ((par < 0n)) {
    return cid;
  } else {
    return xaoFind(par, uf);
  }
}

/** Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching. */
export function xaoListLenEqFast(xs: unknown, n: bigint): boolean {
  if ((n === 2n)) {
    return (pairp(xs) && (pairp(tail(xs)) && al_bool((tail(tail(xs)) === null))));
  } else if ((n === 1n)) {
    return (pairp(xs) && al_bool((tail(xs) === null)));
  } else if ((n === 3n)) {
    return (
      pairp(xs) &&
      (pairp(tail(xs)) && (pairp(tail(tail(xs))) && al_bool((tail(tail(tail(xs))) === null))))
    );
  } else if ((n === 0n)) {
    return al_bool((xs === null));
  } else {
    return xaoListLenEq(xs, n);
  }
}

/** Return true when every e-class ID in `args` is already a union-find root, letting e-node canonicalization skip list allocation. */
export function xaoCanonArgsSameP(args: XaoIntList, uf: XaoIntMap): boolean {
  if ((args === null)) {
    return true;
  } else if ((!uf.has(head(args)))) {
    return xaoCanonArgsSameP(tail(args), uf);
  } else {
    return null;
  }
}

/** Canonicalize a list of child e-node IDs via union-find lookup. */
export function xaoCanonArgsLoop(args: XaoIntList, uf: XaoIntMap, acc: XaoIntList): XaoIntList {
  if ((args === null)) {
    return reverse(acc);
  } else {
    return xaoCanonArgsLoop(tail(args), uf, cons(xaoFind(head(args), uf), acc));
  }
}

/** Canonicalize an e-node's child IDs for hash-cons lookup. */
export function xaoCanonEnode(enode: unknown, uf: XaoIntMap): unknown {
  if (al_eq(head(enode), sym("leaf"))) {
    return enode;
  } else {
    const args = nth(2n, enode);
    if (al_truthy(xaoCanonArgsSameP(args, uf))) {
      return enode;
    } else {
      return [sym("app"), nth(1n, enode), xaoCanonArgsLoop(args, uf, null)];
    }
  }
}

/** Reconstruct argument expressions, total AST size, and combined purity from child node IDs. */
export function xaoBuildExprArgs(cids: XaoIntList, rawtbl: XaoRawTable, accExprs: readonly unknown[], accSz: bigint, allPure: unknown): [readonly unknown[], bigint, unknown] {
  if ((cids === null)) {
    return [reverse(accExprs), accSz, allPure];
  } else {
    const nd = rawtbl.get(head(cids));
    const nsz = xaoNdSize(nd);
    const np = xaoNdPure(nd);
    const nextSz = (((accSz < 0n) || (nsz < 0n)) ? -1n : al_wrap((accSz + nsz)));
    const nextP = (((allPure === null) || (np === null)) ? null : ((al_eq(allPure, sym("lazy")) || al_eq(np, sym("lazy"))) ? sym("lazy") : true));
    return xaoBuildExprArgs(tail(cids), rawtbl, cons(xaoNdExpr(nd), accExprs), nextSz, nextP);
  }
}

/** Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node. */
export function xaoEnodeToNdata(enode: unknown, rawtbl: XaoRawTable, impureFns: unknown, shadow: XaoShadowSet): readonly unknown[] {
  if (al_eq(head(enode), sym("leaf"))) {
    const v = tail(enode);
    if ((!pairp(v))) {
      return [enode, v, 1n, true];
    } else {
      return [enode, v, -1n, sym("lazy")];
    }
  } else {
    const op = nth(1n, enode);
    const cids = nth(2n, enode);
    const [aexprs, asz, apure] = xaoBuildExprArgs(cids, rawtbl, null, 1n, true);
    const expr = cons(op, aexprs);
    const opPure = (
      (!(apure === null))
        ? (
          (!shadow.has(op))
            ? (
              (!((!(impureFns === null)) && impureFns.has(op)))
                ? al_or(
                  xaoPureOpP(op),
                  () => (
                    (al_eq(op, sym("/")) || al_eq(op, sym("mod")))
                      ? (al_truthy(xaoListLenEqFast(aexprs, 2n)) ? xaoNonzeroIntLitP(head(tail(aexprs))) : null)
                      : null
                  )
                )
                : null
            )
            : null
        )
        : null
    );
    const pure = (al_truthy(opPure) ? apure : null);
    return [enode, expr, asz, pure];
  }
}

/** Register a newly interned operator application node ID in the op-indexed HAMT. */
export function xaoAddOpnid(op: string, nid: bigint, opNids: XaoOpnidsMap): XaoOpnidsMap {
  const old = al_map_get_or(opNids, op, null);
  return mapPut(opNids, op, cons(nid, old));
}

/** Linear-map variant registering an operator node ID during congruence-closure rebuild. */
export function xaoAddOpnidLin(op: string, nid: bigint, opNids: XaoUniqOpnidsMap): XaoUniqOpnidsMap {
  const old = al_map_get_or(opNids, op, null);
  return mapPut(opNids, op, cons(nid, old));
}

/** Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match. */
export function xaoInternFresh(enode: unknown, cn: unknown, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [bigint, readonly unknown[]] {
  const nid = xaoEgNext(eg);
  const nd = xaoEnodeToNdata(enode, xaoEgRaw(eg), impureFns, shadow);
  const nraw = mapPut(xaoEgRaw(eg), nid, nd);
  const nhc = mapPut(xaoEgHcons(eg), cn, nid);
  const ncls = mapPut(xaoEgClasses(eg), nid, [nid]);
  const nop = (
    al_eq(head(enode), sym("app"))
      ? xaoAddOpnid(nth(1n, enode), nid, xaoEgOpnids(eg))
      : xaoEgOpnids(eg)
  );
  const neg = [al_wrap((nid + 1n)), xaoEgUf(eg), nraw, nhc, ncls, xaoEgPedges(eg), xaoEgReduced(eg), nop];
  return [nid, neg];
}

/** Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge. */
export function xaoInternExisting(enode: unknown, oldnid: bigint, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [bigint, readonly unknown[]] {
  if (al_eq(head(enode), sym("leaf"))) {
    return [oldnid, eg];
  } else {
    const rawtbl = xaoEgRaw(eg);
    const oldnd = rawtbl.get(oldnid);
    if (al_equal(xaoNdEnode(oldnd), enode)) {
      return [oldnid, eg];
    } else {
      const nd = xaoEnodeToNdata(enode, rawtbl, impureFns, shadow);
      if (al_equal(xaoNdExpr(oldnd), xaoNdExpr(nd))) {
        return [oldnid, eg];
      } else {
        const nid = xaoEgNext(eg);
        const uf = xaoEgUf(eg);
        const root = xaoFind(oldnid, uf);
        const nuf = mapPut(uf, nid, root);
        const nraw = mapPut(rawtbl, nid, nd);
        const edge = [nid, oldnid, sym("cong"), null, null];
        const npf = cons(edge, xaoEgPedges(eg));
        const neg = [
          al_wrap((nid + 1n)),
          nuf,
          nraw,
          xaoEgHcons(eg),
          xaoEgClasses(eg),
          npf,
          xaoEgReduced(eg),
          xaoEgOpnids(eg)
        ];
        return [nid, neg];
      }
    }
  }
}

/** Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ. */
export function xaoInternRaw(enode: unknown, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [bigint, readonly unknown[]] {
  const cn = xaoCanonEnode(enode, xaoEgUf(eg));
  const hit = al_map_get_or(xaoEgHcons(eg), cn, -1n);
  if ((hit >= 0n)) {
    return xaoInternExisting(enode, hit, eg, impureFns, shadow);
  } else {
    return xaoInternFresh(enode, cn, eg, impureFns, shadow);
  }
}

/** Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph. */
export function xaoSpecialOpaqueHeadP(sym_2: unknown): unknown {
  switch (sym_2) {
    case sym("quote"):
    {
      return true;
    }
    case sym("quasiquote"):
    {
      return true;
    }
    case sym("unquote"):
    {
      return true;
    }
    case sym("unquote-splicing"):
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
    case sym("->>"):
    {
      return true;
    }
    case sym("future"):
    {
      return true;
    }
    case sym("lambda"):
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
    case sym("match"):
    {
      return true;
    }
    case sym("recv-match"):
    {
      return true;
    }
    case sym("with-arena"):
    {
      return true;
    }
    case sym("module"):
    {
      return true;
    }
    case sym("import"):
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
    case sym("progn"):
    {
      return true;
    }
    case sym("while"):
    {
      return true;
    }
    case sym("catch-return"):
    {
      return true;
    }
    case sym("return-val"):
    {
      return true;
    }
    case sym("setq"):
    {
      return true;
    }
    case sym("defvar"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Recursively intern a list of argument expressions into the e-graph. */
export function xaoAddExprList(args: unknown, eg: unknown, impureFns: unknown, shadow: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return [reverse(acc), eg];
  } else {
    const [cid, eg1] = xaoAddExpr(head(args), eg, impureFns, shadow);
    return xaoAddExprList(tail(args), eg1, impureFns, shadow, cons(cid, acc));
  }
}

/** Lower a concrete S-expression bottom-up into e-nodes, stopping at opaque or shadowed heads. */
export function xaoAddExpr(expr: unknown, eg: unknown, impureFns: unknown, shadow: unknown): unknown {
  if (((!pairp(expr)) ||
    (!symbolp(head(expr))) ||
    (!al_truthy(xaoProperListP(expr))) ||
    al_truthy(xaoSpecialOpaqueHeadP(head(expr))) ||
    shadow.has(head(expr)))) {
    return xaoInternRaw(cons(sym("leaf"), expr), eg, impureFns, shadow);
  } else {
    const op = head(expr);
    const args = tail(expr);
    const [cids, eg1] = xaoAddExprList(args, eg, impureFns, shadow, null);
    return xaoInternRaw([sym("app"), op, cids], eg1, impureFns, shadow);
  }
}

/** Merge two e-classes in the union-find HAMT and prepend the justifying proof edge. */
export function xaoUnion(u: unknown, v: unknown, edge: unknown, eg: unknown): unknown {
  const uf = xaoEgUf(eg);
  const r1 = xaoFind(u, uf);
  const r2 = xaoFind(v, uf);
  if ((r1 === r2)) {
    return eg;
  } else {
    const nuf = ((r1 < r2) ? mapPut(uf, r2, r1) : mapPut(uf, r1, r2));
    const npf = cons(edge, xaoEgPedges(eg));
    return [
      xaoEgNext(eg),
      nuf,
      xaoEgRaw(eg),
      xaoEgHcons(eg),
      xaoEgClasses(eg),
      npf,
      xaoEgReduced(eg),
      xaoEgOpnids(eg)
    ];
  }
}

/**
 * Congruence closure rebuild (HAMT-accelerated, 100% tail-recursive)
 * Compress all union-find parent pointers directly to their canonical roots after congruence closure.
 */
export function xaoFlattenUfLoop(keys: XaoIntList, uf: XaoIntMap, acc: XaoUniqIntMap): XaoUniqIntMap {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const r = xaoFind(k, uf);
    if ((k === r)) {
      return xaoFlattenUfLoop(tail(keys), uf, acc);
    } else {
      return xaoFlattenUfLoop(tail(keys), uf, mapPut(acc, k, r));
    }
  }
}

/** Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes. */
export function xaoMaybeQueueMerge(kept: bigint, dup: bigint, uf: XaoIntMap, merges: readonly [bigint, bigint][]): readonly [bigint, bigint][] {
  const r1 = xaoFind(kept, uf);
  const r2 = xaoFind(dup, uf);
  if ((r1 === r2)) {
    return merges;
  } else {
    return cons(cons(kept, dup), merges);
  }
}

/** Re-canonicalize hash-cons entries, propagating reduced flags and collecting congruence collisions. */
export function xaoRebuildScanLoop(keys: readonly unknown[], oldhc: XaoHconsMap, uf: XaoIntMap, rawtbl: XaoRawTable, newhc: XaoUniqHconsMap, merges: readonly [bigint, bigint][], red: XaoIntSet): [XaoHconsMap, readonly [bigint, bigint][], XaoIntSet] {
  if ((keys === null)) {
    return [newhc, merges, red];
  } else {
    const k = head(keys);
    const nid = oldhc.get(k);
    const nd = rawtbl.get(nid);
    const en = xaoNdEnode(nd);
    const cn = (al_eq(head(en), sym("leaf")) ? en : xaoCanonEnode(en, uf));
    const hit = al_map_get_or(newhc, cn, -1n);
    if ((hit < 0n)) {
      return xaoRebuildScanLoop(tail(keys), oldhc, uf, rawtbl, mapPut(newhc, cn, nid), merges, red);
    } else if ((nid < hit)) {
      const newhc2: XaoUniqHconsMap = mapPut(newhc, cn, nid);
      const nred = (red.has(hit) ? mapPut(red, nid, true) : red);
      const nmerges = xaoMaybeQueueMerge(nid, hit, uf, merges);
      return xaoRebuildScanLoop(tail(keys), oldhc, uf, rawtbl, newhc2, nmerges, nred);
    } else {
      const nred = (red.has(nid) ? mapPut(red, hit, true) : red);
      const nmerges = xaoMaybeQueueMerge(hit, nid, uf, merges);
      return xaoRebuildScanLoop(tail(keys), oldhc, uf, rawtbl, newhc, nmerges, nred);
    }
  }
}

/** Union every colliding node pair discovered during rebuild with an explicit 'cong proof edge. */
export function xaoApplyCongMerges(merges: readonly [bigint, bigint][], eg: readonly unknown[]): readonly unknown[] {
  if ((merges === null)) {
    return eg;
  } else {
    const mp = head(merges);
    const u = head(mp);
    const v = tail(mp);
    const edge = [u, v, sym("cong"), null, null];
    const eg1 = xaoUnion(u, v, edge, eg);
    return xaoApplyCongMerges(tail(merges), eg1);
  }
}

/** Rebuild the root-to-members class table and operator index from the deduplicated hash-cons map. */
export function xaoBuildClassesLoop(keys: readonly unknown[], hc: XaoHconsMap, uf: XaoIntMap, rawtbl: XaoRawTable, cls: XaoUniqClassMap, opnids: XaoUniqOpnidsMap): [XaoClassMap, XaoOpnidsMap] {
  if ((keys === null)) {
    return [cls, opnids];
  } else {
    const k = head(keys);
    const nid = hc.get(k);
    const cid = xaoFind(nid, uf);
    const oldC = al_map_get_or(cls, cid, null);
    const ncls: XaoUniqClassMap = mapPut(cls, cid, cons(nid, oldC));
    const enode = xaoNdEnode(rawtbl.get(nid));
    const nop: XaoUniqOpnidsMap = (al_eq(head(enode), sym("app")) ? xaoAddOpnidLin(nth(1n, enode), nid, opnids) : opnids);
    return xaoBuildClassesLoop(tail(keys), hc, uf, rawtbl, ncls, nop);
  }
}

/** Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur. */
export function xaoRebuild(eg: readonly unknown[]): readonly unknown[] {
  const uf = xaoEgUf(eg);
  const hc = xaoEgHcons(eg);
  const rawtbl = xaoEgRaw(eg);
  const [newhc, merges, nred] = xaoRebuildScanLoop(mapKeys(hc), hc, uf, rawtbl, new Map(), null, xaoEgReduced(eg));
  const eg1 = [xaoEgNext(eg), uf, rawtbl, newhc, xaoEgClasses(eg), xaoEgPedges(eg), nred, xaoEgOpnids(eg)];
  if ((!(merges === null))) {
    return xaoRebuild(xaoApplyCongMerges(merges, eg1));
  } else {
    const flatuf = xaoFlattenUfLoop(mapKeys(uf), uf, new Map());
    const [ncls, nop] = xaoBuildClassesLoop(mapKeys(newhc), newhc, flatuf, rawtbl, new Map(), new Map());
    return [xaoEgNext(eg1), flatuf, rawtbl, newhc, ncls, xaoEgPedges(eg1), nred, nop];
  }
}

/**
 * E-matching (op-indexed via HAMT op-nids!)
 * Bind or unify a pattern variable against an e-class ID during e-matching.
 */
export function xaoEmatchPvar(v: string, cid: bigint, env: XaoSymIntMap): readonly XaoSymIntMap[] {
  const hit = al_map_get_or(env, v, -1n);
  if ((hit < 0n)) {
    return [mapPut(env, v, cid)];
  } else if ((hit === cid)) {
    return [env];
  } else {
    return null;
  }
}

/** Match a literal leaf pattern against an e-class via hash-cons lookup. */
export function xaoEmatchPlit(val: unknown, cid: bigint, env: XaoSymIntMap, eg: readonly unknown[]): readonly XaoSymIntMap[] {
  const hit = al_map_get_or(xaoEgHcons(eg), cons(sym("leaf"), val), -1n);
  if ((hit < 0n)) {
    return null;
  } else if ((xaoFind(hit, xaoEgUf(eg)) === cid)) {
    return [env];
  } else {
    return null;
  }
}

/** Extend a list of partial match environments against one argument pattern and child e-class. */
export function xaoEmatchArgEnvs(pat: unknown, cid: bigint, envs: readonly XaoSymIntMap[], eg: readonly unknown[], acc: readonly XaoSymIntMap[]): readonly XaoSymIntMap[] {
  if ((envs === null)) {
    return acc;
  } else {
    const hits = xaoEmatchPat(pat, cid, head(envs), eg);
    return xaoEmatchArgEnvs(pat, cid, tail(envs), eg, xaoRevAppend(hits, acc));
  }
}

/** E-match a sequence of argument patterns against an e-node's child e-classes. */
export function xaoEmatchArgs(pats: readonly unknown[], cids: XaoIntList, envs: readonly XaoSymIntMap[], eg: readonly unknown[]): readonly XaoSymIntMap[] {
  if (((pats === null) && (cids === null))) {
    return envs;
  } else if (((pats === null) || (cids === null) || (envs === null))) {
    return null;
  } else if ((tail(envs) === null)) {
    const pat = head(pats);
    const tag = head(pat);
    const env = head(envs);
    const uf = xaoEgUf(eg);
    const rc = xaoFind(head(cids), uf);
    if (al_eq(tag, sym("pvar"))) {
      const v = tail(pat);
      const hit = al_map_get_or(env, v, -1n);
      if ((hit < 0n)) {
        return xaoEmatchArgs(tail(pats), tail(cids), [mapPut(env, v, rc)], eg);
      } else if ((hit === rc)) {
        return xaoEmatchArgs(tail(pats), tail(cids), envs, eg);
      } else {
        return null;
      }
    } else if (al_eq(tag, sym("plit"))) {
      const hit = al_map_get_or(xaoEgHcons(eg), cons(sym("leaf"), tail(pat)), -1n);
      if (((hit >= 0n) && (xaoFind(hit, uf) === rc))) {
        return xaoEmatchArgs(tail(pats), tail(cids), envs, eg);
      } else {
        return null;
      }
    } else {
      const nenvs = xaoEmatchPat(pat, rc, env, eg);
      return xaoEmatchArgs(tail(pats), tail(cids), nenvs, eg);
    }
  } else {
    const rc = xaoFind(head(cids), xaoEgUf(eg));
    const nenvs = xaoEmatchArgEnvs(head(pats), rc, envs, eg, null);
    return xaoEmatchArgs(tail(pats), tail(cids), nenvs, eg);
  }
}

/** Scan member e-nodes of an e-class matching a nested operator application pattern. */
export function xaoEmatchAppNids(op: string, pargs: readonly unknown[], parglen: bigint, nids: XaoIntList, env: XaoSymIntMap, eg: readonly unknown[], acc: readonly XaoSymIntMap[]): readonly XaoSymIntMap[] {
  if ((nids === null)) {
    return acc;
  } else {
    const nid = head(nids);
    const enode = xaoNdEnode(xaoEgRaw(eg).get(nid));
    if ((al_eq(head(enode), sym("app")) &&
      al_eq(nth(1n, enode), op) &&
      al_truthy(xaoListLenEqFast(nth(2n, enode), parglen)))) {
      const hits = xaoEmatchArgs(pargs, nth(2n, enode), [env], eg);
      return xaoEmatchAppNids(op, pargs, parglen, tail(nids), env, eg, xaoRevAppend(hits, acc));
    } else {
      return xaoEmatchAppNids(op, pargs, parglen, tail(nids), env, eg, acc);
    }
  }
}

/** E-match a compiled pattern node against an e-class, returning all consistent variable bindings. */
export function xaoEmatchPat(pat: unknown, cid: bigint, env: XaoSymIntMap, eg: readonly unknown[]): readonly XaoSymIntMap[] {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    return xaoEmatchPvar(tail(pat), cid, env);
  } else if (al_eq(tag, sym("plit"))) {
    return xaoEmatchPlit(tail(pat), cid, env, eg);
  } else if (al_eq(tag, sym("papp"))) {
    const op = nth(1n, pat);
    const pargs = nth(2n, pat);
    const nids = al_map_get_or(xaoEgClasses(eg), cid, null);
    return xaoEmatchAppNids(op, pargs, xaoProperListLen(pargs), nids, env, eg, null);
  } else {
    return null;
  }
}

/** Look up existing canonical e-class IDs for every argument of a candidate RHS pattern. */
export function xaoRhsResolveArgs(pats: readonly unknown[], env: XaoSymIntMap, eg: readonly unknown[], acc: XaoIntList): [boolean, XaoIntList] {
  if ((pats === null)) {
    return cons(true, reverse(acc));
  } else {
    const rc = xaoRhsResolve(head(pats), env, eg);
    if ((rc === null)) {
      return cons(null, null);
    } else {
      return xaoRhsResolveArgs(tail(pats), env, eg, cons(rc, acc));
    }
  }
}

/** Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped. */
export function xaoRhsResolve(repl: unknown, env: XaoSymIntMap, eg: readonly unknown[]): unknown {
  const tag = head(repl);
  if (al_eq(tag, sym("pvar"))) {
    const c = al_map_get_or(env, tail(repl), -1n);
    if ((c < 0n)) {
      return null;
    } else {
      return xaoFind(c, xaoEgUf(eg));
    }
  } else if (al_eq(tag, sym("plit"))) {
    const hit = al_map_get_or(xaoEgHcons(eg), cons(sym("leaf"), tail(repl)), -1n);
    if ((hit < 0n)) {
      return null;
    } else {
      return xaoFind(hit, xaoEgUf(eg));
    }
  } else if (al_eq(tag, sym("papp"))) {
    const ra = xaoRhsResolveArgs(nth(2n, repl), env, eg, null);
    if ((head(ra) === null)) {
      return null;
    } else {
      const hit = al_map_get_or(xaoEgHcons(eg), [sym("app"), nth(1n, repl), tail(ra)], -1n);
      if ((hit < 0n)) {
        return null;
      } else {
        return xaoFind(hit, xaoEgUf(eg));
      }
    }
  } else {
    return null;
  }
}

/** Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs) */
export function xaoQueueEnvs(envs: unknown, cid: unknown, pat: unknown, repl: unknown, rname: unknown, dir: unknown, isBidi: unknown, pureVars: unknown, reqs: unknown, eg: unknown, acc: unknown): unknown {
  if ((envs === null)) {
    return acc;
  } else {
    const env = head(envs);
    const rcid = xaoRhsResolve(repl, env, eg);
    if (((!(rcid === null)) && (rcid === cid))) {
      return xaoQueueEnvs(tail(envs), cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc);
    } else {
      const m = [cid, env, pat, repl, rname, dir, isBidi, pureVars, reqs];
      return xaoQueueEnvs(tail(envs), cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, cons(m, acc));
    }
  }
}

/** Run e-matching from every op-indexed root e-node matching a law's top-level operator. */
export function xaoEmatchRootNids(nids: unknown, pargs: unknown, parglen: unknown, pat: unknown, repl: unknown, rname: unknown, dir: unknown, isBidi: unknown, pureVars: unknown, reqs: unknown, emptyEnv: unknown, eg: unknown, acc: unknown): unknown {
  if ((nids === null)) {
    return acc;
  } else {
    const nid = head(nids);
    const enode = xaoNdEnode(xaoEgRaw(eg).get(nid));
    if (al_truthy(xaoListLenEqFast(nth(2n, enode), parglen))) {
      const cid = xaoFind(nid, xaoEgUf(eg));
      const envs = xaoEmatchArgs(pargs, nth(2n, enode), [emptyEnv], eg);
      const nacc = xaoQueueEnvs(envs, cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc);
      return xaoEmatchRootNids(tail(nids), pargs, parglen, pat, repl, rname, dir, isBidi, pureVars, reqs, emptyEnv, eg, nacc);
    } else {
      return xaoEmatchRootNids(tail(nids), pargs, parglen, pat, repl, rname, dir, isBidi, pureVars, reqs, emptyEnv, eg, acc);
    }
  }
}

/** Collect all non-redundant e-graph matches for one direction of a law, respecting lexical shadowing. */
export function xaoEmatchRuleDir(pat: unknown, repl: unknown, rname: string, dir: string, isBidi: boolean, pureVars: XaoSymList, reqs: XaoReqList, parglen: bigint, emptyEnv: XaoSymIntMap, eg: readonly unknown[], shadow: XaoShadowSet): readonly (readonly unknown[])[] {
  const tag = head(pat);
  if (al_eq(tag, sym("papp"))) {
    const op = nth(1n, pat);
    const nids = al_map_get_or(xaoEgOpnids(eg), op, null);
    if (((nids === null) ||
      al_truthy(xaoPatUsesShadowP(pat, shadow)) ||
      al_truthy(xaoPatUsesShadowP(repl, shadow)))) {
      return null;
    } else {
      const pargs = nth(2n, pat);
      return xaoEmatchRootNids(nids, pargs, parglen, pat, repl, rname, dir, isBidi, pureVars, reqs, emptyEnv, eg, null);
    }
  } else if (al_eq(tag, sym("plit"))) {
    const hit = al_map_get_or(xaoEgHcons(eg), cons(sym("leaf"), tail(pat)), -1n);
    if (((hit < 0n) ||
      al_truthy(xaoPatUsesShadowP(pat, shadow)) ||
      al_truthy(xaoPatUsesShadowP(repl, shadow)))) {
      return null;
    } else {
      const cid = xaoFind(hit, xaoEgUf(eg));
      return xaoQueueEnvs([emptyEnv], cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, null);
    }
  } else {
    return null;
  }
}

/** Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching. */
export function xaoCommSwapP(lhs: unknown, rhs: unknown): boolean {
  if ((!(al_eq(head(lhs), sym("papp")) &&
    al_eq(head(rhs), sym("papp")) &&
    al_eq(nth(1n, lhs), nth(1n, rhs))))) {
    return null;
  } else {
    const la = nth(2n, lhs);
    const ra = nth(2n, rhs);
    return (
      al_truthy(xaoListLenEqFast(la, 2n))
        ? (
          al_truthy(xaoListLenEqFast(ra, 2n))
            ? (
              al_eq(head(nth(0n, la)), sym("pvar")) &&
              (
                al_eq(head(nth(1n, la)), sym("pvar")) &&
                (al_equal(nth(0n, la), nth(1n, ra)) && al_equal(nth(1n, la), nth(0n, ra)))
              )
            )
            : null
        )
        : null
    );
  }
}

/**
 * Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
 * eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
 */
export function xaoRuleTier(isBidi: boolean, lsz: bigint, rsz: bigint): bigint {
  if ((!al_truthy(isBidi))) {
    return 1n;
  } else if ((rsz <= lsz)) {
    return 2n;
  } else {
    return 3n;
  }
}

/** Pack one directed rewrite rule with its priority tier, precomputed pattern arity, purity constraints, and preconditions into a rule vector. */
export function xaoMakeDirRule(ridx: bigint, tier: bigint, pat: unknown, repl: unknown, rname: string, dir: string, isBidi: boolean, pureVars: XaoSymList, reqs: XaoReqList): readonly unknown[] {
  const parglen = (al_eq(head(pat), sym("papp")) ? xaoProperListLen(nth(2n, pat)) : 0n);
  return [ridx, tier, pat, repl, rname, dir, isBidi, pureVars, reqs, parglen];
}

/** Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant. */
export function xaoIndexAddDr(dr: readonly unknown[], opRules: XaoOpRulesMap, litRules: readonly (readonly unknown[])[], relOps: XaoSymSet): [XaoOpRulesMap, readonly (readonly unknown[])[], XaoSymSet] {
  const pat = al_at(dr, 2n);
  const tag = head(pat);
  if (al_eq(tag, sym("papp"))) {
    const op = nth(1n, pat);
    const old = al_map_get_or(opRules, op, null);
    return [mapPut(opRules, op, cons(dr, old)), litRules, mapPut(relOps, op, true)];
  } else if (al_eq(tag, sym("plit"))) {
    return [opRules, cons(dr, litRules), relOps];
  } else {
    return [opRules, litRules, relOps];
  }
}

/** Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order. */
/** @unique dst: (!map k (list v)), -> (!map k (list v)) */
export function xaoReverseMapLists<K, V>(ks: readonly K[], src: ReadonlyMap<K, readonly V[]>, dst: ReadonlyMap<K, readonly V[]>): ReadonlyMap<K, readonly V[]> {
  if ((ks === null)) {
    return dst;
  } else {
    const key = head(ks);
    return xaoReverseMapLists(tail(ks), src, mapPut(dst, key, reverse(al_map_get_or(src, key, null))));
  }
}

/** Seed the relevant-operator map with constant-foldable arithmetic ops (`+`, `-`, `*`, `fx+`, `fx-`, `fx*`) so pure arithmetic expressions always enter the e-graph. */
export function xaoAddCfOps(m: XaoSymSet): XaoSymSet {
  return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(m, sym("+"), true), sym("-"), true), sym("*"), true), sym("fx+"), true), sym("fx-"), true), sym("fx*"), true);
}

/** Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name. */
export function xaoBuildLawIndexLoop(laws: readonly (readonly unknown[])[], ridx: bigint, opRules: XaoOpRulesMap, litRules: readonly (readonly unknown[])[], relOps: XaoSymSet, lawMap: XaoUniqLawMap): readonly unknown[] {
  if ((laws === null)) {
    const revOp = xaoReverseMapLists(mapKeys(opRules), opRules, new Map());
    return [sym("law-idx"), revOp, reverse(litRules), xaoAddCfOps(relOps), lawMap, new Map()];
  } else {
    const law = head(laws);
    const rname = xaoLawName(law);
    const isBidi = xaoLawBidi(law);
    const lhs = xaoLawLhs(law);
    const rhs = xaoLawRhs(law);
    const lsz = xaoLawLhsSz(law);
    const rsz = xaoLawRhsSz(law);
    const lm1: XaoUniqLawMap = mapPut(lawMap, rname, law);
    const drFwd = xaoMakeDirRule(ridx, xaoRuleTier(isBidi, lsz, rsz), lhs, rhs, rname, sym("fwd"), isBidi, xaoLawFwdPure(law), xaoLawFwdReqs(law));
    const [or1, lr1, ro1] = xaoIndexAddDr(drFwd, opRules, litRules, relOps);
    if ((al_truthy(isBidi) && (!(al_truthy(xaoCommSwapP(lhs, rhs)))))) {
      const drBwd = xaoMakeDirRule(al_wrap((ridx + 1n)), xaoRuleTier(true, rsz, lsz), rhs, lhs, rname, sym("bwd"), true, xaoLawBwdPure(law), xaoLawBwdReqs(law));
      const [or2, lr2, ro2] = xaoIndexAddDr(drBwd, or1, lr1, ro1);
      return xaoBuildLawIndexLoop(tail(laws), al_wrap((ridx + 2n)), or2, lr2, ro2, lm1);
    } else {
      return xaoBuildLawIndexLoop(tail(laws), al_wrap((ridx + 2n)), or1, lr1, ro1, lm1);
    }
  }
}

/** Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name. */
export function xaoBuildLawIndex(laws: readonly (readonly unknown[])[]): readonly unknown[] {
  return xaoBuildLawIndexLoop(laws, 0n, new Map(), null, new Map(), new Map());
}

/** Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand. */
export function xaoEnsureLawIndex(laws: unknown): readonly unknown[] {
  if ((vecp(laws) && al_eq(al_at(laws, 0n), sym("law-idx")))) {
    return laws;
  } else {
    return xaoBuildLawIndex(laws);
  }
}

/** Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators. */
export function xaoMergeTwoDr(a: readonly (readonly unknown[])[], b: readonly (readonly unknown[])[], acc: readonly (readonly unknown[])[]): readonly (readonly unknown[])[] {
  if ((a === null)) {
    return xaoRevAppend(acc, b);
  } else if ((b === null)) {
    return xaoRevAppend(acc, a);
  } else if ((al_at(head(a), 0n) < al_at(head(b), 0n))) {
    return xaoMergeTwoDr(tail(a), b, cons(head(a), acc));
  } else {
    return xaoMergeTwoDr(a, tail(b), cons(head(b), acc));
  }
}

/** K-way fold that merges active per-operator directed-rule lists into one index-ordered stream. */
export function xaoMergeDrLists(lists: readonly (readonly (readonly unknown[])[])[], acc: readonly (readonly unknown[])[]): readonly (readonly unknown[])[] {
  if ((lists === null)) {
    return acc;
  } else {
    return xaoMergeDrLists(tail(lists), xaoMergeTwoDr(acc, head(lists), null));
  }
}

/** Gather directed-rule buckets for unshadowed operators actually present in the current e-graph. */
export function xaoCollectActiveDrLists(ops: XaoSymList, opRules: XaoOpRulesMap, shadow: XaoShadowSet, acc: readonly (readonly (readonly unknown[])[])[]): readonly (readonly (readonly unknown[])[])[] {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    if (shadow.has(op)) {
      return xaoCollectActiveDrLists(tail(ops), opRules, shadow, acc);
    } else {
      const rs = al_map_get_or(opRules, op, null);
      if ((rs === null)) {
        return xaoCollectActiveDrLists(tail(ops), opRules, shadow, acc);
      } else {
        return xaoCollectActiveDrLists(tail(ops), opRules, shadow, cons(rs, acc));
      }
    }
  }
}

/** Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues. */
export function xaoMatchActiveDrs(drs: unknown, emptyEnv: unknown, eg: unknown, shadow: unknown, t1: unknown, t2: unknown, t3: unknown): unknown {
  if ((drs === null)) {
    if (((t1 === null) && (t2 === null) && (t3 === null))) {
      return null;
    } else {
      return xaoAppendFast(reverse(t1), xaoAppendFast(reverse(t2), reverse(t3)));
    }
  } else {
    const dr = head(drs);
    const tier = al_at(dr, 1n);
    const hits = xaoEmatchRuleDir(al_at(dr, 2n), al_at(dr, 3n), al_at(dr, 4n), al_at(dr, 5n), al_at(dr, 6n), al_at(dr, 7n), al_at(dr, 8n), al_at(dr, 9n), emptyEnv, eg, shadow);
    if ((hits === null)) {
      return xaoMatchActiveDrs(tail(drs), emptyEnv, eg, shadow, t1, t2, t3);
    } else if ((tier === 1n)) {
      return xaoMatchActiveDrs(tail(drs), emptyEnv, eg, shadow, xaoRevAppend(hits, t1), t2, t3);
    } else if ((tier === 2n)) {
      return xaoMatchActiveDrs(tail(drs), emptyEnv, eg, shadow, t1, xaoRevAppend(hits, t2), t3);
    } else {
      return xaoMatchActiveDrs(tail(drs), emptyEnv, eg, shadow, t1, t2, xaoRevAppend(hits, t3));
    }
  }
}

/** Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`. */
export function xaoCollectMatchesIndexed(lawIdx: unknown, eg: unknown, shadow: unknown): unknown {
  const opRules = al_at(lawIdx, 1n);
  const litRules = al_at(lawIdx, 2n);
  const emptyEnv = al_at(lawIdx, 5n);
  const rlists0 = ((litRules === null) ? null : [litRules]);
  const rlists = xaoCollectActiveDrLists(mapKeys(xaoEgOpnids(eg)), opRules, shadow, rlists0);
  if ((rlists === null)) {
    return null;
  } else if ((tail(rlists) === null)) {
    return xaoMatchActiveDrs(head(rlists), emptyEnv, eg, shadow, null, null, null);
  } else {
    const merged = xaoMergeDrLists(tail(rlists), head(rlists));
    return xaoMatchActiveDrs(merged, emptyEnv, eg, shadow, null, null, null);
  }
}

/** Concretize matched env vars -> smallest AST-size nid in each e-class */
export function xaoNdSizeEval(nd: unknown): unknown {
  const sz = xaoNdSize(nd);
  if ((sz >= 0n)) {
    return sz;
  } else {
    return xaoAstSize(xaoNdExpr(nd));
  }
}

/** Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID). */
export function xaoScanMinNid(nids: XaoIntList, bnid: bigint, bsz: bigint, rawtbl: XaoRawTable): bigint {
  if ((nids === null)) {
    return bnid;
  } else {
    const n = head(nids);
    const sz = xaoNdSizeEval(rawtbl.get(n));
    if (((sz < bsz) || ((sz === bsz) && (n < bnid)))) {
      return xaoScanMinNid(tail(nids), n, sz, rawtbl);
    } else {
      return xaoScanMinNid(tail(nids), bnid, bsz, rawtbl);
    }
  }
}

/** Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation. */
export function xaoPickMinNid(cid: bigint, eg: readonly unknown[]): bigint {
  const rcid = xaoFind(cid, xaoEgUf(eg));
  const nids = al_map_get_or(xaoEgClasses(eg), rcid, null);
  if ((nids === null)) {
    return rcid;
  } else if ((tail(nids) === null)) {
    return head(nids);
  } else {
    const rawtbl = xaoEgRaw(eg);
    const n0 = head(nids);
    return xaoScanMinNid(tail(nids), n0, xaoNdSizeEval(rawtbl.get(n0)), rawtbl);
  }
}

/** Map every matched pattern variable from its e-class ID to a minimal concrete node ID. */
export function xaoConcretizeEnvLoop(keys: XaoSymList, env: XaoSymIntMap, eg: readonly unknown[], acc: XaoUniqSymIntMap): XaoUniqSymIntMap {
  if ((keys === null)) {
    return acc;
  } else {
    const v = head(keys);
    const cid = env.get(v);
    const nid = xaoPickMinNid(cid, eg);
    return xaoConcretizeEnvLoop(tail(keys), env, eg, mapPut(acc, v, nid));
  }
}

/** Verify cached purity of all concretized pattern variables required pure by a rewrite rule. */
export function xaoCheckCenvPure(pvars: XaoSymList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, impureFns: unknown): boolean {
  if ((pvars === null)) {
    return true;
  } else {
    const v = head(pvars);
    const nid = al_map_get_or(cenv, v, -1n);
    if ((nid < 0n)) {
      return null;
    } else {
      const nd = rawtbl.get(nid);
      const p = xaoNdPure(nd);
      if (al_eq(p, true)) {
        return xaoCheckCenvPure(tail(pvars), cenv, rawtbl, shadow, impureFns);
      } else if ((p === null)) {
        return null;
      } else if (al_truthy(xaoPureExprShP(xaoNdExpr(nd), shadow, impureFns))) {
        return xaoCheckCenvPure(tail(pvars), cenv, rawtbl, shadow, impureFns);
      } else {
        return null;
      }
    }
  }
}

/** Verify type and totality guards on the concrete expressions chosen for a matched rewrite. */
export function xaoCheckCenvReqs(reqs: XaoReqList, cenv: XaoSymIntMap, rawtbl: XaoRawTable, shadow: XaoShadowSet, intVars: XaoSymAnyMap): boolean {
  if ((reqs === null)) {
    return true;
  } else {
    const rq = head(reqs);
    const v = head(rq);
    const kind = tail(rq);
    const nid = al_map_get_or(cenv, v, -1n);
    if ((nid < 0n)) {
      return null;
    } else {
      const nd = rawtbl.get(nid);
      if ((nd === null)) {
        return null;
      } else if (al_truthy(xaoExprSatisfiesReqP(xaoNdExpr(nd), kind, shadow, intVars))) {
        return xaoCheckCenvReqs(tail(reqs), cenv, rawtbl, shadow, intVars);
      } else {
        return null;
      }
    }
  }
}

/** Recursively intern substituted argument patterns into the e-graph. */
export function xaoInternSubstList(pats: readonly unknown[], cenv: XaoSymIntMap, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet, acc: XaoIntList): [XaoIntList, readonly unknown[]] {
  if ((pats === null)) {
    return [reverse(acc), eg];
  } else {
    const [cid, eg1] = xaoInternSubst(head(pats), cenv, eg, impureFns, shadow);
    return xaoInternSubstList(tail(pats), cenv, eg1, impureFns, shadow, cons(cid, acc));
  }
}

/** Instantiate and intern a compiled pattern under a concrete node-ID substitution. */
export function xaoInternSubst(pat: unknown, cenv: XaoSymIntMap, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [bigint, readonly unknown[]] {
  const tag = head(pat);
  if (al_eq(tag, sym("pvar"))) {
    return [cenv.get(tail(pat)), eg];
  } else if (al_eq(tag, sym("plit"))) {
    return xaoInternRaw(cons(sym("leaf"), tail(pat)), eg, impureFns, shadow);
  } else if (al_eq(tag, sym("papp"))) {
    const [cids, eg1] = xaoInternSubstList(nth(2n, pat), cenv, eg, impureFns, shadow, null);
    return xaoInternRaw([sym("app"), nth(1n, pat), cids], eg1, impureFns, shadow);
  } else {
    return [0n, eg];
  }
}

/** Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties. */
export function xaoMarkReduced(nid: bigint, eg: readonly unknown[]): readonly unknown[] {
  const nd = xaoEgRaw(eg).get(nid);
  const cn = xaoCanonEnode(xaoNdEnode(nd), xaoEgUf(eg));
  const target = al_map_get_or(xaoEgHcons(eg), cn, nid);
  return [
    xaoEgNext(eg),
    xaoEgUf(eg),
    xaoEgRaw(eg),
    xaoEgHcons(eg),
    xaoEgClasses(eg),
    xaoEgPedges(eg),
    mapPut(xaoEgReduced(eg), target, true),
    xaoEgOpnids(eg)
  ];
}

/** Guard-check, concretize, intern, and union one e-match under the node cap, recording its rule proof edge. */
export function xaoApplyOneMatch(m: unknown, nodeCap: unknown, eg: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  const hardcap = al_wrap((nodeCap * 4n));
  if (((nodeCap <= 0n) || (xaoEgNext(eg) >= hardcap))) {
    return [null, eg];
  } else {
    const cid = xaoFind(al_at(m, 0n), xaoEgUf(eg));
    const env = al_at(m, 1n);
    const pat = al_at(m, 2n);
    const repl = al_at(m, 3n);
    const rname = al_at(m, 4n);
    const dir = al_at(m, 5n);
    const isBidi = al_at(m, 6n);
    const pvars = al_at(m, 7n);
    const reqs = al_at(m, 8n);
    const rcid = xaoRhsResolve(repl, env, eg);
    if (((!(rcid === null)) && (rcid === cid))) {
      return [null, eg];
    } else if (((rcid === null) && (al_len(xaoEgHcons(eg)) >= nodeCap))) {
      return [null, eg];
    } else {
      const cenv = xaoConcretizeEnvLoop(mapKeys(env), env, eg, new Map());
      if ((!(al_truthy(xaoCheckCenvPure(pvars, cenv, xaoEgRaw(eg), shadow, impureFns)) &&
        al_truthy(xaoCheckCenvReqs(reqs, cenv, xaoEgRaw(eg), shadow, intVars))))) {
        return [null, eg];
      } else {
        const [nidl, eg1] = xaoInternSubst(pat, cenv, eg, impureFns, shadow);
        const [nidr, eg2] = xaoInternSubst(repl, cenv, eg1, impureFns, shadow);
        const eg3 = (al_truthy(isBidi) ? eg2 : xaoMarkReduced(nidl, eg2));
        const rl = xaoFind(nidl, xaoEgUf(eg3));
        const rr = xaoFind(nidr, xaoEgUf(eg3));
        if ((rl === rr)) {
          return [null, eg3];
        } else {
          const edge = [nidl, nidr, sym("rule"), rname, dir];
          return [true, xaoUnion(nidl, nidr, edge, eg3)];
        }
      }
    }
  }
}

/** Apply a batch of tiered e-matches to the e-graph and report whether any union occurred. */
export function xaoApplyMatchesLoop(matches: unknown, nodeCap: unknown, eg: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, chg: unknown): unknown {
  if ((matches === null)) {
    return [chg, eg];
  } else {
    const [schg, eg1] = xaoApplyOneMatch(head(matches), nodeCap, eg, impureFns, shadow, intVars);
    return xaoApplyMatchesLoop(tail(matches), nodeCap, eg1, impureFns, shadow, intVars, (al_truthy(chg) ? chg : schg));
  }
}

/**
 * Safe constant folding pass inside e-graph saturation
 * Find an exact integer literal leaf node inside an e-class for constant folding.
 */
export function xaoFindNumNid(nids: XaoIntList, rawtbl: XaoRawTable): unknown {
  if ((nids === null)) {
    return null;
  } else {
    const nid = head(nids);
    const enode = xaoNdEnode(rawtbl.get(nid));
    if ((al_eq(head(enode), sym("leaf")) && al_truthy(xaoIntLitP(tail(enode))))) {
      return nid;
    } else {
      return xaoFindNumNid(tail(nids), rawtbl);
    }
  }
}

/** Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals. */
export function xaoTryFoldNid(op: string, nid: bigint, nodeCap: bigint, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [boolean, readonly unknown[]] {
  if (((nodeCap <= 0n) || shadow.has(op) || (xaoEgNext(eg) >= al_wrap((nodeCap * 4n))))) {
    return [null, eg];
  } else {
    const enode = xaoNdEnode(xaoEgRaw(eg).get(nid));
    const args = nth(2n, enode);
    if ((!(al_truthy(xaoListLenEq(args, 2n))))) {
      return [null, eg];
    } else {
      const uf = xaoEgUf(eg);
      const cls = xaoEgClasses(eg);
      const rawtbl = xaoEgRaw(eg);
      const c1 = xaoFind(nth(0n, args), uf);
      const c2 = xaoFind(nth(1n, args), uf);
      const n1 = xaoFindNumNid(al_map_get_or(cls, c1, null), rawtbl);
      const n2 = xaoFindNumNid(al_map_get_or(cls, c2, null), rawtbl);
      if (((n1 === null) || (n2 === null))) {
        return [null, eg];
      } else {
        const v1 = xaoNdExpr(rawtbl.get(n1));
        const v2 = xaoNdExpr(rawtbl.get(n2));
        const ev = xaoEvalConstFold(op, v1, v2);
        if ((head(ev) === null)) {
          return [null, eg];
        } else {
          const res = tail(ev);
          const rcid = xaoFind(nid, uf);
          const hit = al_map_get_or(xaoEgHcons(eg), cons(sym("leaf"), res), -1n);
          if (((hit >= 0n) && (xaoFind(hit, uf) === rcid))) {
            return [null, eg];
          } else if (((hit < 0n) && (al_len(xaoEgHcons(eg)) >= nodeCap))) {
            return [null, eg];
          } else {
            const [nidl, eg1] = xaoInternRaw([sym("app"), op, [n1, n2]], eg, impureFns, shadow);
            const [nidr, eg2] = xaoInternRaw(cons(sym("leaf"), res), eg1, impureFns, shadow);
            const eg3 = xaoMarkReduced(nidl, eg2);
            const rl = xaoFind(nidl, xaoEgUf(eg3));
            const rr = xaoFind(nidr, xaoEgUf(eg3));
            if ((rl === rr)) {
              return [null, eg3];
            } else {
              const edge = [nidl, nidr, sym("const-fold"), sym("const-fold"), sym("fwd")];
              return [true, xaoUnion(nidl, nidr, edge, eg3)];
            }
          }
        }
      }
    }
  }
}

/** Attempt constant folding across all e-nodes indexed under one arithmetic operator. */
export function xaoFoldOpNids(op: string, nids: XaoIntList, nodeCap: bigint, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet, chg: boolean): [boolean, readonly unknown[]] {
  if ((nids === null)) {
    return [chg, eg];
  } else {
    const [schg, eg1] = xaoTryFoldNid(op, head(nids), nodeCap, eg, impureFns, shadow);
    return xaoFoldOpNids(op, tail(nids), nodeCap, eg1, impureFns, shadow, (al_truthy(chg) ? chg : schg));
  }
}

/** Run constant folding across all foldable unshadowed arithmetic operators. */
export function xaoConstFoldOpsLoop(ops: XaoSymList, nodeCap: bigint, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet, chg: boolean): [boolean, readonly unknown[]] {
  if ((ops === null)) {
    return [chg, eg];
  } else {
    const op = head(ops);
    const nids = (shadow.has(op) ? null : al_map_get_or(xaoEgOpnids(eg), op, null));
    if ((nids === null)) {
      return xaoConstFoldOpsLoop(tail(ops), nodeCap, eg, impureFns, shadow, chg);
    } else {
      const [schg, eg1] = xaoFoldOpNids(op, nids, nodeCap, eg, impureFns, shadow, null);
      return xaoConstFoldOpsLoop(tail(ops), nodeCap, eg1, impureFns, shadow, (al_truthy(chg) ? chg : schg));
    }
  }
}

/** Execute one saturation constant-folding pass over +, -, *, fx+, fx-, and fx*. */
export function xaoConstFoldPass(nodeCap: bigint, eg: readonly unknown[], impureFns: unknown, shadow: XaoShadowSet): [boolean, readonly unknown[]] {
  return xaoConstFoldOpsLoop([sym("+"), sym("-"), sym("*"), sym("fx+"), sym("fx-"), sym("fx*")], nodeCap, eg, impureFns, shadow, null);
}

/** Check if an e-class already contains an unreduced leaf node (minimum possible cost). */
export function xaoRootConstOptLoop(nids: XaoIntList, rawtbl: XaoRawTable, red: XaoIntSet): boolean {
  if ((nids === null)) {
    return null;
  } else {
    const nid = head(nids);
    const enode = xaoNdEnode(rawtbl.get(nid));
    if ((al_eq(head(enode), sym("leaf")) && (!red.has(nid)))) {
      return true;
    } else {
      return xaoRootConstOptLoop(tail(nids), rawtbl, red);
    }
  }
}

/** Short-circuit saturation early once the root e-class contains an irreducible leaf. */
export function xaoRootOptimalP(rootNid: bigint, eg: readonly unknown[]): boolean {
  const rcid = xaoFind(rootNid, xaoEgUf(eg));
  const nids = al_map_get_or(xaoEgClasses(eg), rcid, null);
  return xaoRootConstOptLoop(nids, xaoEgRaw(eg), xaoEgReduced(eg));
}

/** Drive equality saturation (e-match, constant fold, apply, rebuild) until fixed point, leaf optimality, or cap. */
export function xaoSatLoop(eg: unknown, rootNid: unknown, lawIdx: unknown, iter: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if (((maxIters <= 0n) || (nodeCap <= 0n) || (iter >= maxIters))) {
    return [iter, eg];
  } else if (al_truthy(xaoRootOptimalP(rootNid, eg))) {
    return [iter, eg];
  } else {
    const matches = xaoCollectMatchesIndexed(lawIdx, eg, shadow);
    const [fchg, eg1] = xaoConstFoldPass(nodeCap, eg, impureFns, shadow);
    const [mchg, eg2] = xaoApplyMatchesLoop(matches, nodeCap, eg1, impureFns, shadow, intVars, null);
    if ((!(al_truthy(fchg) || al_truthy(mchg)))) {
      return [iter, eg2];
    } else {
      const eg3 = xaoRebuild(eg2);
      return xaoSatLoop(eg3, rootNid, lawIdx, al_wrap((iter + 1n)), maxIters, nodeCap, impureFns, shadow, intVars);
    }
  }
}

/**
 * Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
 *   leaf/constants: 10 (1)
 *   fxshl/fxshr:    10 (1)
 *   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
 *   general calls:  30 (3)
 *   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
 */
export function xaoOpCost(op: unknown): unknown {
  switch (op) {
    case sym("fxshl"):
    {
      return 10n;
    }
    case sym("fxshr"):
    {
      return 10n;
    }
    case sym("+"):
    {
      return 20n;
    }
    case sym("-"):
    {
      return 20n;
    }
    case sym("fx+"):
    {
      return 20n;
    }
    case sym("fx-"):
    {
      return 20n;
    }
    case sym("fxand"):
    {
      return 20n;
    }
    case sym("fxor"):
    {
      return 20n;
    }
    case sym("fxxor"):
    {
      return 20n;
    }
    case sym("not"):
    {
      return 20n;
    }
    case sym("car"):
    {
      return 20n;
    }
    case sym("cdr"):
    {
      return 20n;
    }
    case sym("fx*"):
    {
      return 40n;
    }
    case sym("*"):
    {
      return 40n;
    }
    case sym("/"):
    {
      return 40n;
    }
    case sym("mod"):
    {
      return 40n;
    }
    case sym("fx/"):
    {
      return 40n;
    }
    case sym("fxmod"):
    {
      return 40n;
    }
    case sym("reverse"):
    {
      return 40n;
    }
    case sym("append"):
    {
      return 40n;
    }
    default:
    {
      return 30n;
    }
  }
}

/** Sum the current Bellman-Ford extraction costs of an e-node's child e-classes. */
export function xaoSumChildCosts(args: XaoIntList, costs: XaoCostMap, uf: XaoIntMap, acc: bigint): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const rc = xaoFind(head(args), uf);
    const entry = costs.get(rc);
    if ((entry === null)) {
      return null;
    } else {
      return xaoSumChildCosts(tail(args), costs, uf, al_wrap((acc + head(entry))));
    }
  }
}

/** Compute one e-node's total cost (operator cost + reduced tie-break penalty + child costs). */
export function xaoNodeCost(nid: bigint, costs: XaoCostMap, uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet): unknown {
  const enode = xaoNdEnode(rawtbl.get(nid));
  const pen = (red.has(nid) ? 1n : 0n);
  if (al_eq(head(enode), sym("leaf"))) {
    return al_wrap((10n + pen));
  } else {
    const base = al_wrap((xaoOpCost(nth(1n, enode)) + pen));
    const tot = xaoSumChildCosts(nth(2n, enode), costs, uf, base);
    return tot;
  }
}

/** Single tail-recursive Bellman-Ford relaxation loop that computes minimum-cost e-node choices per e-class with deterministic lowest-node-ID tie-breaking. */
export function xaoCostRelaxAll(allCkeys: XaoIntList, ckeys: XaoIntList, nids: XaoIntList, cid: bigint, curNid: bigint, curArgs: XaoIntList, curAcc: bigint, cls: XaoClassMap, costs: XaoUniqCostMap, uf: XaoIntMap, rawtbl: XaoRawTable, red: XaoIntSet, chg: boolean, lim: bigint): XaoUniqCostMap {
  if ((!(curArgs === null))) {
    const rc = xaoFind(head(curArgs), uf);
    const entry = costs.get(rc);
    if ((entry === null)) {
      return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, 0n, null, -1n, cls, costs, uf, rawtbl, red, chg, lim);
    } else {
      return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, curNid, tail(curArgs), al_wrap((curAcc + head(entry))), cls, costs, uf, rawtbl, red, chg, lim);
    }
  } else if ((curAcc >= 0n)) {
    const cur = costs.get(cid);
    if (((cur === null) || (curAcc < head(cur)) || ((curAcc === head(cur)) && (curNid < tail(cur))))) {
      return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, 0n, null, -1n, cls, mapPut(costs, cid, cons(curAcc, curNid)), uf, rawtbl, red, true, lim);
    } else {
      return xaoCostRelaxAll(allCkeys, ckeys, nids, cid, 0n, null, -1n, cls, costs, uf, rawtbl, red, chg, lim);
    }
  } else if ((!(nids === null))) {
    const nid = head(nids);
    const enode = xaoNdEnode(rawtbl.get(nid));
    const pen = (red.has(nid) ? 1n : 0n);
    if (al_eq(head(enode), sym("leaf"))) {
      return xaoCostRelaxAll(allCkeys, ckeys, tail(nids), cid, nid, null, al_wrap((10n + pen)), cls, costs, uf, rawtbl, red, chg, lim);
    } else {
      const base = al_wrap((xaoOpCost(nth(1n, enode)) + pen));
      return xaoCostRelaxAll(allCkeys, ckeys, tail(nids), cid, nid, nth(2n, enode), base, cls, costs, uf, rawtbl, red, chg, lim);
    }
  } else if ((!(ckeys === null))) {
    const ncid = head(ckeys);
    return xaoCostRelaxAll(allCkeys, tail(ckeys), al_map_get_or(cls, ncid, null), ncid, 0n, null, -1n, cls, costs, uf, rawtbl, red, chg, lim);
  } else if (((chg === null) || (lim <= 1n))) {
    return costs;
  } else {
    return xaoCostRelaxAll(allCkeys, allCkeys, null, 0n, 0n, null, -1n, cls, costs, uf, rawtbl, red, null, al_wrap((lim - 1n)));
  }
}

/** Compute minimum extraction cost and optimal e-node for every e-class in a saturated e-graph. */
export function xaoComputeCosts(eg: readonly unknown[]): XaoCostMap {
  const cls = xaoEgClasses(eg);
  const ckeys = mapKeys(cls);
  const lim = al_wrap((al_len(cls) + 2n));
  if (((ckeys === null) || (lim <= 0n))) {
    return new Map();
  } else {
    return xaoCostRelaxAll(ckeys, ckeys, null, 0n, 0n, null, -1n, cls, new Map(), xaoEgUf(eg), xaoEgRaw(eg), xaoEgReduced(eg), null, lim);
  }
}

/**
 * Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
 * Recursively extract optimal concrete child node IDs for an extracted operator application.
 */
export function xaoExtractArgsLoop(args: XaoIntList, costs: XaoCostMap, eg: readonly unknown[], vis: XaoIntSet, impureFns: unknown, shadow: XaoShadowSet, acc: XaoIntList): [XaoIntList, readonly unknown[]] {
  if ((args === null)) {
    return [reverse(acc), eg];
  } else {
    const [bcid, eg1] = xaoExtractBest(head(args), costs, eg, vis, impureFns, shadow);
    return xaoExtractArgsLoop(tail(args), costs, eg1, vis, impureFns, shadow, cons(bcid, acc));
  }
}

/** Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation. */
export function xaoExtractBest(cid: bigint, costs: XaoCostMap, eg: readonly unknown[], vis: XaoIntSet, impureFns: unknown, shadow: XaoShadowSet): [bigint, readonly unknown[]] {
  const rcid = xaoFind(cid, xaoEgUf(eg));
  const best = costs.get(rcid);
  if (((best === null) || vis.has(rcid))) {
    return [xaoPickMinNid(rcid, eg), eg];
  } else {
    const bnid = tail(best);
    const nd = xaoEgRaw(eg).get(bnid);
    if ((nd === null)) {
      return [xaoPickMinNid(rcid, eg), eg];
    } else {
      const enode = xaoNdEnode(nd);
      if (al_eq(head(enode), sym("leaf"))) {
        return [bnid, eg];
      } else {
        const vis2 = mapPut(vis, rcid, true);
        const [bcids, eg1] = xaoExtractArgsLoop(nth(2n, enode), costs, eg, vis2, impureFns, shadow, null);
        return xaoInternRaw([sym("app"), nth(1n, enode), bcids], eg1, impureFns, shadow);
      }
    }
  }
}

/**
 * Spanning-forest proof explanation (HAMT adjacency + BFS + general N-ary congruence lifting)
 * Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
 */
export function xaoFlipDir(dir: string): string {
  if (al_eq(dir, sym("fwd"))) {
    return sym("bwd");
  } else {
    return sym("fwd");
  }
}

/** Add a directed edge entry to the proof-graph adjacency map. */
export function xaoAddAdj(u: bigint, v: bigint, fwdP: boolean, edge: readonly unknown[], adj: XaoAdjMap): XaoAdjMap {
  const old = al_map_get_or(adj, u, null);
  return mapPut(adj, u, cons([v, fwdP, edge], old));
}

/** Linear-map variant adding a directed edge entry while constructing the proof-graph adjacency table. */
export function xaoAddAdjLin(u: bigint, v: bigint, fwdP: boolean, edge: readonly unknown[], adj: XaoUniqAdjMap): XaoUniqAdjMap {
  const old = al_map_get_or(adj, u, null);
  return mapPut(adj, u, cons([v, fwdP, edge], old));
}

/** Build an undirected adjacency HAMT from all recorded rule, const-fold, and congruence proof edges. */
export function xaoBuildAdjLoop(pf: readonly (readonly unknown[])[], adj: XaoUniqAdjMap): XaoUniqAdjMap {
  if ((pf === null)) {
    return adj;
  } else {
    const edge = head(pf);
    const u = al_at(edge, 0n);
    const v = al_at(edge, 1n);
    const adj1: XaoUniqAdjMap = xaoAddAdjLin(u, v, true, edge, adj);
    const adj2: XaoUniqAdjMap = xaoAddAdjLin(v, u, null, edge, adj1);
    return xaoBuildAdjLoop(tail(pf), adj2);
  }
}

/** Reconstruct the shortest proof-edge path from BFS parent pointers. */
export function xaoTraceBfs(node: bigint, par: XaoBfsParMap, acc: readonly [boolean, readonly unknown[]][]): readonly [boolean, readonly unknown[]][] {
  const hit = par.get(node);
  if ((hit === null)) {
    return acc;
  } else {
    return xaoTraceBfs(head(hit), par, cons(tail(hit), acc));
  }
}

/** Two-stack BFS loop over the e-graph proof adjacency graph to find a shortest rewrite witness path from source to extracted e-node. */
export function xaoBfsStep(nbrs: readonly (readonly unknown[])[], cur: bigint, qfront: XaoIntList, qback: XaoIntList, dst: bigint, adj: XaoAdjMap, vis: XaoUniqIntSet, par: XaoUniqBfsParMap): readonly [boolean, readonly unknown[]][] {
  if ((!(nbrs === null))) {
    const rec = head(nbrs);
    const nb = al_at(rec, 0n);
    if (vis.has(nb)) {
      return xaoBfsStep(tail(nbrs), cur, qfront, qback, dst, adj, vis, par);
    } else {
      const nvis: XaoUniqIntSet = mapPut(vis, nb, true);
      const steprec = cons(cur, cons(al_at(rec, 1n), al_at(rec, 2n)));
      const npar: XaoUniqBfsParMap = mapPut(par, nb, steprec);
      if ((nb === dst)) {
        return xaoTraceBfs(dst, npar, null);
      } else {
        return xaoBfsStep(tail(nbrs), cur, qfront, cons(nb, qback), dst, adj, nvis, npar);
      }
    }
  } else if ((!(qfront === null))) {
    const ncur = head(qfront);
    return xaoBfsStep(al_map_get_or(adj, ncur, null), ncur, tail(qfront), qback, dst, adj, vis, par);
  } else if ((!(qback === null))) {
    const nf = reverse(qback);
    return xaoBfsStep(al_map_get_or(adj, head(nf), null), head(nf), tail(nf), null, dst, adj, vis, par);
  } else {
    return null;
  }
}

/** Find a shortest sequence of proof edges connecting two node IDs in the proof forest. */
export function xaoBfsPath(src: bigint, dst: bigint, adj: XaoAdjMap): readonly [boolean, readonly unknown[]][] {
  if ((src === dst)) {
    return null;
  } else {
    const v0: XaoUniqIntSet = mapPut(new Map(), src, true);
    return xaoBfsStep(al_map_get_or(adj, src, null), src, null, null, dst, adj, v0, new Map());
  }
}

/** Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting. */
export function xaoExprsOfNids(nids: unknown, rawtbl: unknown, acc: unknown): unknown {
  if ((nids === null)) {
    return reverse(acc);
  } else {
    return xaoExprsOfNids(tail(nids), rawtbl, cons(xaoNdExpr(rawtbl.get(head(nids))), acc));
  }
}

/** Lift sub-expression rewrite steps into an enclosing N-ary operator application context. */
export function xaoLiftArgSteps(op: unknown, revPrefix: unknown, suffix: unknown, steps: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return reverse(acc);
  } else {
    const st = head(steps);
    const sfrom = nth(0n, st);
    const sto = nth(1n, st);
    const srule = nth(2n, st);
    const sdir = nth(3n, st);
    const nfrom = cons(op, xaoRevAppend(revPrefix, cons(sfrom, suffix)));
    const nto = cons(op, xaoRevAppend(revPrefix, cons(sto, suffix)));
    return xaoLiftArgSteps(op, revPrefix, suffix, tail(steps), cons([nfrom, nto, srule, sdir], acc));
  }
}

/** Recursively explain and lift argument-by-argument differences across a congruence proof edge. */
export function xaoExpandCongArgs(op: unknown, aRem: unknown, bRem: unknown, revPrefix: unknown, adj: unknown, rawtbl: unknown, depth: unknown, acc: unknown): unknown {
  if (((aRem === null) || (bRem === null))) {
    return acc;
  } else {
    const ai = head(aRem);
    const bi = head(bRem);
    const tailA = tail(aRem);
    const tailB = tail(bRem);
    const sub = xaoExplainNodes(ai, bi, adj, rawtbl, al_wrap((depth - 1n)));
    const suffix = xaoExprsOfNids(tailA, rawtbl, null);
    const lifted = ((sub === null) ? null : xaoLiftArgSteps(op, revPrefix, suffix, sub, null));
    const nacc = ((lifted === null) ? acc : xaoAppendFast(acc, lifted));
    const bexpr = xaoNdExpr(rawtbl.get(bi));
    return xaoExpandCongArgs(op, tailA, tailB, cons(bexpr, revPrefix), adj, rawtbl, depth, nacc);
  }
}

/** Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion). */
export function xaoExpandOneEdge(fwdP: unknown, edge: unknown, adj: unknown, rawtbl: unknown, depth: unknown): unknown {
  const kind = al_at(edge, 2n);
  const u = al_at(edge, 0n);
  const v = al_at(edge, 1n);
  if ((al_eq(kind, sym("rule")) || al_eq(kind, sym("const-fold")))) {
    const src = (al_truthy(fwdP) ? u : v);
    const dst = (al_truthy(fwdP) ? v : u);
    const rname = al_at(edge, 3n);
    const dir = (al_truthy(fwdP) ? al_at(edge, 4n) : xaoFlipDir(al_at(edge, 4n)));
    const tu = xaoNdExpr(rawtbl.get(src));
    const tv = xaoNdExpr(rawtbl.get(dst));
    if (al_equal(tu, tv)) {
      return null;
    } else {
      return [[tu, tv, rname, dir]];
    }
  } else {
    const n1 = (al_truthy(fwdP) ? u : v);
    const n2 = (al_truthy(fwdP) ? v : u);
    const e1 = xaoNdEnode(rawtbl.get(n1));
    const e2 = xaoNdEnode(rawtbl.get(n2));
    if ((al_eq(head(e1), sym("app")) && al_eq(head(e2), sym("app")))) {
      return xaoExpandCongArgs(nth(1n, e1), nth(2n, e1), nth(2n, e2), null, adj, rawtbl, depth, null);
    } else {
      return null;
    }
  }
}

/** Flatten a BFS path of proof edges into a linear sequence of concrete rewrite steps. */
export function xaoExpandPath(path: unknown, adj: unknown, rawtbl: unknown, depth: unknown, acc: unknown): unknown {
  if ((path === null)) {
    return acc;
  } else {
    const rec = head(path);
    const sub = xaoExpandOneEdge(head(rec), tail(rec), adj, rawtbl, depth);
    const nacc = ((sub === null) ? acc : xaoAppendFast(acc, sub));
    return xaoExpandPath(tail(path), adj, rawtbl, depth, nacc);
  }
}

/** Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap. */
export function xaoExplainNodes(u: unknown, v: unknown, adj: unknown, rawtbl: unknown, depth: unknown): unknown {
  if (((u === v) || (depth <= 0n))) {
    return null;
  } else {
    const tu = xaoNdExpr(rawtbl.get(u));
    const tv = xaoNdExpr(rawtbl.get(v));
    if (al_equal(tu, tv)) {
      return null;
    } else {
      const path = xaoBfsPath(u, v, adj);
      return xaoExpandPath(path, adj, rawtbl, depth, null);
    }
  }
}

/** Locate a later proof step returning to an already-seen expression so redundant cycles can be cut. */
export function xaoFindLoopTail(target: unknown, steps: unknown): unknown {
  if ((steps === null)) {
    return null;
  } else if (al_equal(nth(1n, head(steps)), target)) {
    return cons(true, tail(steps));
  } else {
    return xaoFindLoopTail(target, tail(steps));
  }
}

/** Excise redundant rewrite loops from a generated proof step chain. */
export function xaoPruneSteps(steps: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return reverse(acc);
  } else {
    const st = head(steps);
    const loop = xaoFindLoopTail(nth(0n, st), steps);
    if ((!(loop === null))) {
      return xaoPruneSteps(tail(loop), acc);
    } else {
      return xaoPruneSteps(tail(steps), cons(st, acc));
    }
  }
}

/** Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes. */
export function xaoExplain(src: unknown, dst: unknown, eg: unknown): unknown {
  const adj = xaoBuildAdjLoop(xaoEgPedges(eg), new Map());
  const rawsteps = xaoExplainNodes(src, dst, adj, xaoEgRaw(eg), 64n);
  return xaoPruneSteps(rawsteps, null);
}

/** Drop laws referencing any lexically shadowed symbol before proof verification. */
export function xaoFilterUnshadowedLawsLoop(laws: unknown, shadow: unknown, acc: unknown): unknown {
  if ((laws === null)) {
    return reverse(acc);
  } else {
    const law = head(laws);
    if ((al_truthy(xaoPatUsesShadowP(xaoLawLhs(law), shadow)) ||
      al_truthy(xaoPatUsesShadowP(xaoLawRhs(law), shadow)))) {
      return xaoFilterUnshadowedLawsLoop(tail(laws), shadow, acc);
    } else {
      return xaoFilterUnshadowedLawsLoop(tail(laws), shadow, cons(law, acc));
    }
  }
}

/** Filter the law list to only unshadowed laws, short-circuiting when the shadow map is empty. */
export function xaoFilterUnshadowedLaws(laws: unknown, shadow: unknown): unknown {
  if (((shadow === null) || (al_len(shadow) === 0n))) {
    return laws;
  } else {
    return xaoFilterUnshadowedLawsLoop(laws, shadow, null);
  }
}

/** Iterative pre-scan checking whether an expression calls any unshadowed law-indexed or constant-foldable operator so irrelevant expressions bypass e-graph building. */
export function xaoExprHasRelevantOpLoop(stk: unknown, relOps: unknown, shadow: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const cur = head(stk);
    const rem = tail(stk);
    if (((!pairp(cur)) ||
      (!symbolp(head(cur))) ||
      (!al_truthy(xaoProperListP(cur))) ||
      al_truthy(xaoSpecialOpaqueHeadP(head(cur))) ||
      shadow.has(head(cur)))) {
      return xaoExprHasRelevantOpLoop(rem, relOps, shadow);
    } else if (relOps.has(head(cur))) {
      return true;
    } else {
      return xaoExprHasRelevantOpLoop(xaoRevAppend(tail(cur), rem), relOps, shadow);
    }
  }
}

/**
 * Run proof-carrying e-graph saturation on a single expression (with opaque subforms already optimized)
 * Returns (values opt-expr steps verified-p changed-p)
 */
export function xaoEgraphOptimizeSingle(expr: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown): unknown {
  if (((!pairp(expr)) ||
    (!symbolp(head(expr))) ||
    (!al_truthy(xaoProperListP(expr))) ||
    al_truthy(xaoSpecialOpaqueHeadP(head(expr))) ||
    shadow.has(head(expr)))) {
    return [expr, null, true, null];
  } else {
    const lawIdx = xaoEnsureLawIndex(laws);
    const litRules = al_at(lawIdx, 2n);
    const relOps = al_at(lawIdx, 3n);
    if (((litRules === null) && (!(al_truthy(xaoExprHasRelevantOpLoop([expr], relOps, shadow)))))) {
      return [expr, null, true, null];
    } else {
      const ares = (() => {
        const [rootNid, eg1] = xaoAddExpr(expr, xaoEgEmpty(), impureFns, shadow);
        const [_iters, eg2] = xaoSatLoop(eg1, rootNid, lawIdx, 0n, maxIters, nodeCap, impureFns, shadow, intVars);
        if ((xaoEgPedges(eg2) === null)) {
          return null;
        } else {
          const costs = xaoComputeCosts(eg2);
          const rootCid = xaoFind(rootNid, xaoEgUf(eg2));
          const [bestNid, eg3] = xaoExtractBest(rootCid, costs, eg2, new Map(), impureFns, shadow);
          const nd = xaoEgRaw(eg3).get(bestNid);
          if ((nd === null)) {
            return null;
          } else {
            const cand = xaoNdExpr(nd);
            if (al_equal(cand, expr)) {
              return null;
            } else {
              const steps = xaoExplain(rootNid, bestNid, eg3);
              const ok = (
                (steps === null)
                  ? al_equal(expr, cand)
                  : xaoVerifyChainLoop(expr, cand, steps, al_at(lawIdx, 4n), impureFns, shadow, intVars)
              );
              if (al_truthy(ok)) {
                return [cand, steps];
              } else {
                return 0n;
              }
            }
          }
        }
      })();
      if ((ares === null)) {
        return [expr, null, true, null];
      } else if (vecp(ares)) {
        return [al_at(ares, 0n), al_at(ares, 1n), true, true];
      } else {
        return [expr, null, null, null];
      }
    }
  }
}

/**
 * Recursive bottom-up optimizer preserving quote, let/let* bindings, lambda params,
 * mv-let vars, case keys, setq target, etc., while tracking lexical shadowing, types & proof certs.
 * Extract non-nil per-binding proof certificates from a list of let/let* binding cert records.
 */
export function xaoBcertsPcerts(bcerts: unknown, acc: unknown): unknown {
  if ((bcerts === null)) {
    return reverse(acc);
  } else {
    const bc = head(bcerts);
    if (((!(bc === null)) && (!(al_at(bc, 3n) === null)))) {
      return xaoBcertsPcerts(tail(bcerts), cons(al_at(bc, 3n), acc));
    } else {
      return xaoBcertsPcerts(tail(bcerts), acc);
    }
  }
}

/** Remove any variables mutated by `setq` inside `expr` from the known-integer-variable map so rewrite preconditions never assume stale types. */
export function xaoDropSetqIv(expr: unknown, hasSetq: unknown, iv: unknown): unknown {
  if (((hasSetq === null) || (al_len(iv) === 0n))) {
    return iv;
  } else {
    return xaoIntvarsDelSyms(xaoCollectSetqVars(expr, null), iv);
  }
}

/** Remove variables mutated by `setq` across a list of expressions from the known-integer-variable map. */
export function xaoDropSetqIvList(exprs: unknown, hasSetq: unknown, iv: unknown): unknown {
  if (((hasSetq === null) || (al_len(iv) === 0n))) {
    return iv;
  } else {
    return xaoIntvarsDelSyms(xaoCollectSetqVarsList(exprs, null), iv);
  }
}

/** Optimize a sequence of expressions in order while invalidating type facts after any setq. */
export function xaoOptExprList(exprs: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, certs: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((exprs === null)) {
    return [reverse(acc), allOk, anyChg, reverse(certs)];
  } else {
    const [oe, steps, ok, chg, pcert] = xaoOptimizeExprRec(head(exprs), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
    const iv1 = xaoDropSetqIv(head(exprs), hasSetq, intVars);
    return xaoOptExprList(tail(exprs), laws, maxIters, nodeCap, impureFns, shadow, iv1, hasSetq, cons(oe, acc), cons(pcert, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
  }
}

/** Optimize parallel let/par-let binding RHS expressions and collect per-binding proof certs. */
export function xaoOptBindings(binds: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, bcerts: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((binds === null)) {
    return [reverse(acc), allOk, anyChg, reverse(bcerts)];
  } else {
    const b = head(binds);
    if ((pairp(b) && al_truthy(xaoListLenEqFast(b, 2n)))) {
      const [ov, steps, ok, chg, pcert] = xaoOptimizeExprRec(head(tail(b)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      const iv1 = xaoDropSetqIv(head(tail(b)), hasSetq, intVars);
      const bc = [xaoBindVarSym(b), head(tail(b)), ov, pcert];
      return xaoOptBindings(tail(binds), laws, maxIters, nodeCap, impureFns, shadow, iv1, hasSetq, cons([head(b), ov], acc), cons(bc, bcerts), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
    } else {
      return xaoOptBindings(tail(binds), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(b, acc), cons(null, bcerts), allOk, anyChg);
    }
  }
}

/** Optimize sequential let* binding RHSes while incrementally updating lexical shadow and type maps. */
export function xaoOptLetstarBindings(binds: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, muts: unknown, acc: unknown, bcerts: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((binds === null)) {
    return [reverse(acc), shadow, intVars, [allOk, anyChg, reverse(bcerts)]];
  } else {
    const b = head(binds);
    if ((pairp(b) && al_truthy(xaoListLenEqFast(b, 2n)))) {
      const [ov, steps, ok, chg, pcert] = xaoOptimizeExprRec(head(tail(b)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      const nb = [head(b), ov];
      const vs = xaoBindVarSym(nb);
      const sh1 = ((vs === null) ? shadow : mapPut(shadow, vs, true));
      const iv0 = xaoDropSetqIv(head(tail(b)), hasSetq, intVars);
      const iv1 = (
        (muts === null)
          ? xaoBindUpdateIntvars(nb, shadow, iv0)
          : xaoIntvarsDelSyms(muts, xaoBindUpdateIntvars(nb, shadow, iv0))
      );
      const bc = [vs, head(tail(b)), ov, pcert];
      return xaoOptLetstarBindings(tail(binds), laws, maxIters, nodeCap, impureFns, sh1, iv1, hasSetq, muts, cons(nb, acc), cons(bc, bcerts), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
    } else {
      return xaoOptLetstarBindings(tail(binds), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, muts, cons(b, acc), cons(null, bcerts), allOk, anyChg);
    }
  }
}

/** Optimize cond clause tests and bodies while preserving else/t markers and tracking setq mutations. */
export function xaoOptCondClauses(clauses: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, certs: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), allOk, anyChg, [sym("opaque"), certs]];
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      const iv1 = xaoDropSetqIvList(cl, hasSetq, intVars);
      if ((pairp(tail(cl)) && (al_eq(head(cl), sym("else")) || al_eq(head(cl), true)))) {
        const [obody, ok, chg, bcerts] = xaoOptExprList(tail(cl), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
        return xaoOptCondClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, iv1, hasSetq, cons(cons(head(cl), obody), acc), xaoAppendFast(bcerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
      } else {
        const [ocl, ok, chg, ccerts] = xaoOptExprList(cl, laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
        return xaoOptCondClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, iv1, hasSetq, cons(ocl, acc), xaoAppendFast(ccerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
      }
    } else {
      return xaoOptCondClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cl, acc), certs, allOk, anyChg);
    }
  }
}

/** Optimize case branch bodies while keeping literal dispatch keys untouched. */
export function xaoOptCaseClauses(clauses: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, certs: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), allOk, anyChg, [sym("opaque"), certs]];
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      const [obody, ok, chg, bcerts] = xaoOptExprList(tail(cl), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return xaoOptCaseClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(head(cl), obody), acc), xaoAppendFast(bcerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
    } else {
      return xaoOptCaseClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cl, acc), certs, allOk, anyChg);
    }
  }
}

/** Optimize match :when guards and bodies with pattern-bound variables shadowed. */
export function xaoOptMatchClauses(clauses: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, certs: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), allOk, anyChg, [sym("opaque"), certs]];
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)) && pairp(tail(cl)))) {
      const [pat, hasG, guard, body, wkw] = xaoSplitMatchClause(cl);
      const pvars = xaoCollectMatchPatVars(pat, null);
      const csh = xaoShadowAddSyms(pvars, shadow);
      const civ = xaoIntvarsDelSyms(pvars, intVars);
      if (al_truthy(hasG)) {
        const [og, _gs, ok1, chg1, gpc] = xaoOptimizeExprRec(guard, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq);
        const civ1 = xaoDropSetqIv(guard, hasSetq, civ);
        const [obody, ok2, chg2, bcerts] = xaoOptExprList(body, laws, maxIters, nodeCap, impureFns, csh, civ1, hasSetq, null, null, true, null);
        return xaoOptMatchClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xaoAppendFast(cons(gpc, bcerts), certs), (al_truthy(allOk) ? (al_truthy(ok1) ? ok2 : null) : null), (al_truthy(anyChg) ? anyChg : (al_truthy(chg1) ? chg1 : chg2)));
      } else {
        const [obody, ok, chg, bcerts] = xaoOptExprList(body, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq, null, null, true, null);
        return xaoOptMatchClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(pat, obody), acc), xaoAppendFast(bcerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
      }
    } else {
      return xaoOptMatchClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cl, acc), certs, allOk, anyChg);
    }
  }
}

/** Optimize recv-match timeout expressions, :when guards, and branch bodies while respecting pattern bindings. */
export function xaoOptRecvClauses(clauses: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown, acc: unknown, certs: unknown, allOk: unknown, anyChg: unknown): unknown {
  if ((clauses === null)) {
    return [reverse(acc), allOk, anyChg, [sym("opaque"), certs]];
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xaoProperListP(cl)))) {
      if ((pairp(head(cl)) &&
        symbolp(head(head(cl))) &&
        al_equal(stringDowncase(String(head(head(cl)))), ":after"))) {
        const a0 = head(cl);
        const hasTo = pairp(tail(a0));
        if (al_truthy(hasTo)) {
          const [oto, _ts, ok1, chg1, tpc] = xaoOptimizeExprRec(head(tail(a0)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
          const iv1 = xaoDropSetqIv(head(tail(a0)), hasSetq, intVars);
          const [obody, ok2, chg2, bcerts] = xaoOptExprList(tail(cl), laws, maxIters, nodeCap, impureFns, shadow, iv1, hasSetq, null, null, true, null);
          const na0 = cons(head(a0), cons(oto, tail(tail(a0))));
          return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(na0, obody), acc), xaoAppendFast(cons(tpc, bcerts), certs), (al_truthy(allOk) ? (al_truthy(ok1) ? ok2 : null) : null), (al_truthy(anyChg) ? anyChg : (al_truthy(chg1) ? chg1 : chg2)));
        } else {
          const [obody, ok, chg, bcerts] = xaoOptExprList(tail(cl), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
          return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(a0, obody), acc), xaoAppendFast(bcerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
        }
      } else if (pairp(tail(cl))) {
        const [pat, hasG, guard, body, wkw] = xaoSplitMatchClause(cl);
        const pvars = xaoCollectMatchPatVars(pat, null);
        const csh = xaoShadowAddSyms(pvars, shadow);
        const civ = xaoIntvarsDelSyms(pvars, intVars);
        if (al_truthy(hasG)) {
          const [og, _gs, ok1, chg1, gpc] = xaoOptimizeExprRec(guard, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq);
          const civ1 = xaoDropSetqIv(guard, hasSetq, civ);
          const [obody, ok2, chg2, bcerts] = xaoOptExprList(body, laws, maxIters, nodeCap, impureFns, csh, civ1, hasSetq, null, null, true, null);
          return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(pat, cons(wkw, cons(og, obody))), acc), xaoAppendFast(cons(gpc, bcerts), certs), (al_truthy(allOk) ? (al_truthy(ok1) ? ok2 : null) : null), (al_truthy(anyChg) ? anyChg : (al_truthy(chg1) ? chg1 : chg2)));
        } else {
          const [obody, ok, chg, bcerts] = xaoOptExprList(body, laws, maxIters, nodeCap, impureFns, csh, civ, hasSetq, null, null, true, null);
          return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cons(pat, obody), acc), xaoAppendFast(bcerts, certs), (al_truthy(allOk) ? ok : null), (al_truthy(anyChg) ? anyChg : chg));
        }
      } else {
        return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cl, acc), certs, allOk, anyChg);
      }
    } else {
      return xaoOptRecvClauses(tail(clauses), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, cons(cl, acc), certs, allOk, anyChg);
    }
  }
}

/**
 * Single-pass classification of a regular call's subexpressions:
 *   0 = no special/shadowed descendant AND no relevant law/const-fold op (skip completely!)
 *   1 = no special/shadowed descendant, HAS relevant op (run e-graph directly)
 *   2 = HAS special/shadowed descendant (optimize children bottom-up first)
 */
export function xaoClassifyExprLoop(stk: unknown, relOps: unknown, shadow: unknown, hasRel: unknown): unknown {
  if ((stk === null)) {
    if (al_truthy(hasRel)) {
      return 1n;
    } else {
      return 0n;
    }
  } else {
    const cur = head(stk);
    const rem = tail(stk);
    if ((!pairp(cur))) {
      return xaoClassifyExprLoop(rem, relOps, shadow, hasRel);
    } else {
      const hd = head(cur);
      if ((!symbolp(hd))) {
        return 2n;
      } else if (al_eq(hd, sym("quote"))) {
        return xaoClassifyExprLoop(rem, relOps, shadow, hasRel);
      } else if ((al_truthy(xaoSpecialOpaqueHeadP(hd)) || shadow.has(hd))) {
        return 2n;
      } else if (al_truthy(xaoProperListP(tail(cur)))) {
        return xaoClassifyExprLoop(xaoRevAppend(tail(cur), rem), relOps, shadow, (al_truthy(hasRel) ? hasRel : al_bool(relOps.has(hd))));
      } else {
        return 2n;
      }
    }
  }
}

/** Bottom-up AST optimizer preserving special forms, lexical shadowing, setq invalidation, and structured proof certs. */
export function xaoOptimizeExprRec(expr: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, shadow: unknown, intVars: unknown, hasSetq: unknown): unknown {
  if (((!pairp(expr)) || (!al_truthy(xaoProperListP(expr))))) {
    return [expr, null, true, null, null];
  } else {
    const hd = head(expr);
    if ((!symbolp(hd))) {
      const [oitems, ok, chg, certs] = xaoOptExprList(expr, laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return [oitems, null, ok, chg, (al_truthy(chg) ? [sym("opaque"), certs] : null)];
    } else if ((al_eq(hd, sym("quote")) ||
      al_eq(hd, sym("quasiquote")) ||
      al_eq(hd, sym("unquote")) ||
      al_eq(hd, sym("unquote-splicing")))) {
      return [expr, null, true, null, null];
    } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("par-let"))) && (xaoProperListLen(expr) >= 3n))) {
      if ((!al_truthy(xaoProperListP(head(tail(expr)))))) {
        return [expr, null, true, null, null];
      } else {
        const muts = (
          al_truthy(hasSetq)
            ? xaoCollectSetqVarsList(tail(tail(expr)), xaoBindsRhsSetqSyms(head(tail(expr)), null))
            : null
        );
        const iv0 = ((muts === null) ? intVars : xaoIntvarsDelSyms(muts, intVars));
        const [obinds, ok1, chg1, bcerts] = xaoOptBindings(head(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, iv0, hasSetq, null, null, true, null);
        const [bsh, biv0] = xaoLetUpdateEnvs(obinds, shadow, iv0, shadow, iv0);
        const biv = ((muts === null) ? biv0 : xaoIntvarsDelSyms(muts, biv0));
        const [obody, ok2, chg2, bodyCerts] = xaoOptExprList(tail(tail(expr)), laws, maxIters, nodeCap, impureFns, bsh, biv, hasSetq, null, null, true, null);
        const anyc = (al_truthy(chg1) ? chg1 : chg2);
        const pc = ((!al_truthy(anyc)) ? null : ((al_eq(hd, sym("let")) &&
          al_truthy(xaoListLenEqFast(obody, 1n)) &&
          al_truthy(xaoValidLetBindsP(head(tail(expr))))) ? [sym("let"), bcerts, head(bodyCerts)] : [sym("opaque"), xaoAppendFast(xaoBcertsPcerts(bcerts, null), bodyCerts)]));
        return [(al_truthy(anyc) ? cons(hd, cons(obinds, obody)) : expr), null, (al_truthy(ok1) ? ok2 : null), anyc, pc];
      }
    } else if (al_eq(hd, sym("par-let"))) {
      return [expr, null, true, null, null];
    } else if ((al_eq(hd, sym("future")) && al_truthy(xaoListLenEqFast(expr, 2n)))) {
      const [obody, _fsteps, ok, chg, fpc] = xaoOptimizeExprRec(head(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      return [(al_truthy(chg) ? [sym("future"), obody] : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), [fpc]] : null)];
    } else if (al_eq(hd, sym("future"))) {
      return [expr, null, true, null, null];
    } else if (al_eq(hd, sym("->>"))) {
      return [expr, null, true, null, null];
    } else if ((al_eq(hd, sym("let*")) && (xaoProperListLen(expr) >= 3n))) {
      if ((!al_truthy(xaoProperListP(head(tail(expr)))))) {
        return [expr, null, true, null, null];
      } else {
        const muts = (
          al_truthy(hasSetq)
            ? xaoCollectSetqVarsList(tail(tail(expr)), xaoBindsRhsSetqSyms(head(tail(expr)), null))
            : null
        );
        const iv0 = ((muts === null) ? intVars : xaoIntvarsDelSyms(muts, intVars));
        const [obinds, bsh, biv, binfo] = xaoOptLetstarBindings(head(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, iv0, hasSetq, muts, null, null, true, null);
        const ok1 = al_at(binfo, 0n);
        const chg1 = al_at(binfo, 1n);
        const bcerts = al_at(binfo, 2n);
        const [obody, ok2, chg2, bodyCerts] = xaoOptExprList(tail(tail(expr)), laws, maxIters, nodeCap, impureFns, bsh, biv, hasSetq, null, null, true, null);
        const anyc = (al_truthy(chg1) ? chg1 : chg2);
        const pc = ((!al_truthy(anyc)) ? null : ((al_truthy(xaoListLenEqFast(obody, 1n)) && al_truthy(xaoValidLetBindsP(head(tail(expr))))) ? [sym("let*"), bcerts, head(bodyCerts)] : [sym("opaque"), xaoAppendFast(xaoBcertsPcerts(bcerts, null), bodyCerts)]));
        return [(al_truthy(anyc) ? cons(sym("let*"), cons(obinds, obody)) : expr), null, (al_truthy(ok1) ? ok2 : null), anyc, pc];
      }
    } else if ((al_eq(hd, sym("lambda")) && (xaoProperListLen(expr) >= 3n))) {
      if ((!al_truthy(xaoProperListP(head(tail(expr)))))) {
        return [expr, null, true, null, null];
      } else {
        const psh = xaoShadowAddParams(head(tail(expr)), shadow);
        const piv0 = xaoIntvarsDelParams(head(tail(expr)), intVars);
        const piv = xaoDropSetqIvList(tail(tail(expr)), hasSetq, piv0);
        const [obody, ok, chg, certs] = xaoOptExprList(tail(tail(expr)), laws, maxIters, nodeCap, impureFns, psh, piv, hasSetq, null, null, true, null);
        return [(al_truthy(chg) ? cons(sym("lambda"), cons(head(tail(expr)), obody)) : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), certs] : null)];
      }
    } else if (((al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && (xaoProperListLen(expr) >= 4n))) {
      const [orhs, rsteps, ok1, chg1, rpc] = xaoOptimizeExprRec(nth(2n, expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      const bsh = (
        al_truthy(xaoProperListP(head(tail(expr))))
          ? xaoShadowAddParams(head(tail(expr)), shadow)
          : shadow
      );
      const iv0 = xaoDropSetqIv(nth(2n, expr), hasSetq, intVars);
      const biv = (al_truthy(xaoProperListP(head(tail(expr)))) ? xaoIntvarsDelParams(head(tail(expr)), iv0) : iv0);
      const [obody, ok2, chg2, bcerts] = xaoOptExprList(tail(tail(tail(expr))), laws, maxIters, nodeCap, impureFns, bsh, biv, hasSetq, null, null, true, null);
      const anyc = (al_truthy(chg1) ? chg1 : chg2);
      return [(al_truthy(anyc) ? cons(hd, cons(head(tail(expr)), cons(orhs, obody))) : expr), null, (al_truthy(ok1) ? ok2 : null), anyc, (al_truthy(anyc) ? [sym("opaque"), cons(rpc, bcerts)] : null)];
    } else if (al_eq(hd, sym("cond"))) {
      const [ocl, ok, chg, cpc] = xaoOptCondClauses(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return [(al_truthy(chg) ? cons(sym("cond"), ocl) : expr), null, ok, chg, (al_truthy(chg) ? cpc : null)];
    } else if ((al_eq(hd, sym("case")) && (xaoProperListLen(expr) >= 2n))) {
      const [oscrut, ssteps, ok1, chg1, spc] = xaoOptimizeExprRec(head(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      const civ = xaoDropSetqIv(head(tail(expr)), hasSetq, intVars);
      const [ocl, ok2, chg2, cpc] = xaoOptCaseClauses(tail(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, civ, hasSetq, null, null, true, null);
      const anyc = (al_truthy(chg1) ? chg1 : chg2);
      return [(al_truthy(anyc) ? cons(sym("case"), cons(oscrut, ocl)) : expr), null, (al_truthy(ok1) ? ok2 : null), anyc, (al_truthy(anyc) ? [sym("opaque"), [spc, cpc]] : null)];
    } else if ((al_eq(hd, sym("match")) && (xaoProperListLen(expr) >= 2n))) {
      const [oscrut, ssteps, ok1, chg1, spc] = xaoOptimizeExprRec(head(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      const iv0 = xaoDropSetqIv(head(tail(expr)), hasSetq, intVars);
      const [ocl, ok2, chg2, cpc] = xaoOptMatchClauses(tail(tail(expr)), laws, maxIters, nodeCap, impureFns, shadow, iv0, hasSetq, null, null, true, null);
      const anyc = (al_truthy(chg1) ? chg1 : chg2);
      return [(al_truthy(anyc) ? cons(sym("match"), cons(oscrut, ocl)) : expr), null, (al_truthy(ok1) ? ok2 : null), anyc, (al_truthy(anyc) ? [sym("opaque"), [spc, cpc]] : null)];
    } else if ((al_eq(hd, sym("recv-match")) && (xaoProperListLen(expr) >= 1n))) {
      const [ocl, ok, chg, cpc] = xaoOptRecvClauses(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return [(al_truthy(chg) ? cons(sym("recv-match"), ocl) : expr), null, ok, chg, (al_truthy(chg) ? cpc : null)];
    } else if ((al_eq(hd, sym("module")) || al_eq(hd, sym("import")))) {
      return [expr, null, true, null, null];
    } else if (al_eq(hd, sym("while"))) {
      const ivW = xaoDropSetqIvList(tail(expr), hasSetq, intVars);
      const [oargs, ok, chg, certs] = xaoOptExprList(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, ivW, hasSetq, null, null, true, null);
      return [(al_truthy(chg) ? cons(sym("while"), oargs) : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), certs] : null)];
    } else if ((al_eq(hd, sym("progn")) ||
      al_eq(hd, sym("with-arena")) ||
      al_eq(hd, sym("catch-return")) ||
      al_eq(hd, sym("return-val")))) {
      const [oargs, ok, chg, certs] = xaoOptExprList(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return [(al_truthy(chg) ? cons(hd, oargs) : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), certs] : null)];
    } else if ((al_eq(hd, sym("setq")) && al_truthy(xaoListLenEqFast(expr, 3n)))) {
      const [ov, vsteps, ok, chg, vpc] = xaoOptimizeExprRec(nth(2n, expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq);
      return [(al_truthy(chg) ? [sym("setq"), head(tail(expr)), ov] : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), [vpc]] : null)];
    } else if (al_eq(hd, sym("defvar"))) {
      return [expr, null, true, null, null];
    } else if (shadow.has(hd)) {
      const [oargs, ok, chg, certs] = xaoOptExprList(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
      return [(al_truthy(chg) ? cons(hd, oargs) : expr), null, ok, chg, (al_truthy(chg) ? [sym("opaque"), certs] : null)];
    } else {
      const lawIdx = xaoEnsureLawIndex(laws);
      const litRules = al_at(lawIdx, 2n);
      const relOps = al_at(lawIdx, 3n);
      const cls = xaoClassifyExprLoop(tail(expr), relOps, shadow, al_bool(relOps.has(hd)));
      if (((cls === 0n) && (litRules === null))) {
        return [expr, null, true, null, null];
      } else if ((cls === 2n)) {
        const [oargs, ok1, chg1, argCerts] = xaoOptExprList(tail(expr), laws, maxIters, nodeCap, impureFns, shadow, intVars, hasSetq, null, null, true, null);
        const rebuilt = (al_truthy(chg1) ? cons(hd, oargs) : expr);
        const ivOuter = xaoDropSetqIvList(oargs, hasSetq, intVars);
        const [opt2, steps2, ok2, chg2] = xaoEgraphOptimizeSingle(rebuilt, lawIdx, maxIters, nodeCap, impureFns, shadow, ivOuter);
        const anyc = (al_truthy(chg1) ? chg1 : chg2);
        return [opt2, steps2, (al_truthy(ok1) ? ok2 : null), anyc, (al_truthy(anyc) ? [sym("app"), hd, tail(expr), oargs, argCerts, steps2] : null)];
      } else {
        const [opt1, steps1, ok1, chg1] = xaoEgraphOptimizeSingle(expr, lawIdx, maxIters, nodeCap, impureFns, shadow, intVars);
        return [opt1, steps1, ok1, chg1, (al_truthy(chg1) ? [sym("steps"), steps1] : null)];
      }
    }
  }
}

/** Public single-expression entry returning (values opt-expr steps verified-p) */
export function xaoOptimizeExpr(expr: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown): unknown {
  const lawIdx = xaoEnsureLawIndex(laws);
  const hasSetq = al_bool((!(xaoCollectSetqVars(expr, null) === null)));
  const [opt, steps, ok, chg, _pc] = xaoOptimizeExprRec(expr, lawIdx, maxIters, nodeCap, null, new Map(), new Map(), hasSetq);
  return [opt, steps, ok];
}

/** Insert both a symbol and its lowercased form into a linear top-level shadow map. */
export function xaoPutSymBoth(acc: XaoUniqShadowSet, s: unknown): XaoUniqShadowSet {
  if ((!symbolp(s))) {
    return acc;
  } else {
    const st = String(s);
    const low = stringDowncase(st);
    return mapPut(mapPut(acc, s, true), stringToSymbol(low), true);
  }
}

/** Add auto-generated struct accessor (S-field) and updater (S-with-field) names to the top-level shadow map. */
export function xaoShadowStructFields(sn: string, fields: readonly unknown[], acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((fields === null)) {
    return acc;
  } else {
    const fld = head(fields);
    const fsym = (pairp(fld) ? head(fld) : fld);
    if ((!symbolp(fsym))) {
      return xaoShadowStructFields(sn, tail(fields), acc);
    } else {
      const fstr = String(fsym);
      const m1: XaoUniqShadowSet = xaoPutSymBoth(acc, stringToSymbol((sn + "-" + fstr)));
      const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol((sn + "-with-" + fstr)));
      return xaoShadowStructFields(sn, tail(fields), m2);
    }
  }
}

/** Add auto-generated ADT variant field accessor (V-field) names to the top-level shadow map. */
export function xaoShadowDataVarFields(vn: string, fields: readonly unknown[], acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((fields === null)) {
    return acc;
  } else {
    const fld = head(fields);
    const fsym = (pairp(fld) ? head(fld) : fld);
    if ((!symbolp(fsym))) {
      return xaoShadowDataVarFields(vn, tail(fields), acc);
    } else {
      return xaoShadowDataVarFields(vn, tail(fields), xaoPutSymBoth(acc, stringToSymbol((vn + "-" + String(fsym)))));
    }
  }
}

/** Add ADT variant constructors, predicates (V-p), and field accessors to the top-level shadow map. */
export function xaoShadowDataVariants(vs: readonly unknown[], acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((vs === null)) {
    return acc;
  } else {
    const v = head(vs);
    if (symbolp(v)) {
      const vstr = String(v);
      const m1: XaoUniqShadowSet = xaoPutSymBoth(acc, v);
      const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol((vstr + "-p")));
      return xaoShadowDataVariants(tail(vs), m2);
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vstr = String(head(v));
      const m1: XaoUniqShadowSet = xaoPutSymBoth(acc, head(v));
      const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol((vstr + "-p")));
      const m3: XaoUniqShadowSet = (al_truthy(xaoProperListP(tail(v))) ? xaoShadowDataVarFields(vstr, tail(v), m2) : m2);
      return xaoShadowDataVariants(tail(vs), m3);
    } else {
      return xaoShadowDataVariants(tail(vs), acc);
    }
  }
}

/** Recognize built-in field type annotations to disambiguate single-field vs parenthesized struct definitions. */
export function xaoKnownFieldTypeP(x: unknown): boolean {
  return al_or(
    xaoIntTypeP(x),
    () => al_or(
      xaoListTypeP(x),
      () => al_or(
        xaoSymBangP(x),
        () => al_or(
          (
            symbolp(x)
              ? (() => {
                const s = stringDowncase(String(x));
                return (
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
                                  al_equal(s, "any") ||
                                  (
                                    al_equal(s, "val") ||
                                    (
                                      al_equal(s, "map") ||
                                      (
                                        al_equal(s, "vec") ||
                                        (
                                          al_equal(s, "vector") ||
                                          (
                                            al_equal(s, "pvec") ||
                                            (
                                              al_equal(s, "i64-vec") ||
                                              (
                                                al_equal(s, "f64-vec") ||
                                                (
                                                  al_equal(s, "f32-vec") ||
                                                  (
                                                    al_equal(s, "i32-vec") ||
                                                    (
                                                      al_equal(s, "u8-vec") ||
                                                      (
                                                        al_equal(s, "pid") ||
                                                        (
                                                          al_equal(s, "slice") ||
                                                          (al_equal(s, "pair") || (al_equal(s, "fn") || al_equal(s, "function")))
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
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
          ),
          () => (
            pairp(x)
              ? (al_truthy(xaoProperListP(x)) ? (symbolp(head(x)) && al_bool((!(head(x) === null)))) : null)
              : null
          )
        )
      )
    )
  );
}

/** Collect generic struct type parameter names into a lowercase set for field-list disambiguation. */
export function xaoTparamsSet(tps: readonly unknown[], acc: XaoUniqStrSet): XaoUniqStrSet {
  if ((tps === null)) {
    return acc;
  } else if (symbolp(head(tps))) {
    return xaoTparamsSet(tail(tps), mapPut(acc, stringDowncase(String(head(tps))), true));
  } else {
    return xaoTparamsSet(tail(tps), acc);
  }
}

/** Extract the field specification list from either flat or parenthesized struct/defstruct syntax. */
export function xaoExtractStructFieldsWith(r2: unknown, tpset: XaoStrSet): unknown {
  if ((r2 === null)) {
    return null;
  } else if (((tail(r2) === null) && pairp(head(r2)))) {
    const f0 = head(r2);
    if (pairp(head(f0))) {
      return f0;
    } else if ((al_truthy(xaoListLenEq(f0, 2n)) &&
      (al_truthy(xaoKnownFieldTypeP(head(tail(f0)))) ||
        (symbolp(head(tail(f0))) && tpset.has(stringDowncase(String(head(tail(f0))))))))) {
      return r2;
    } else {
      return f0;
    }
  } else {
    return r2;
  }
}

/** Extract struct field specifications with an empty generic type-parameter set. */
export function xaoExtractStructFields(r2: unknown): unknown {
  return xaoExtractStructFieldsWith(r2, new Map());
}

/** Collect all top-level definitions (defuns, defvars, structs, ADTs, and module-qualified names) that shadow builtins. */
export function xaoCollectTopShadow(forms: readonly unknown[], acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((!(pairp(f) && symbolp(head(f)) && pairp(tail(f))))) {
      return xaoCollectTopShadow(tail(forms), acc);
    } else {
      const hd = head(f);
      if ((al_truthy(xaoDefunHeadP(hd)) && al_truthy(xaoFnHdrValidP(head(tail(f)))))) {
        return xaoCollectTopShadow(tail(forms), xaoPutSymBoth(acc, xaoFnHdrName(head(tail(f)))));
      } else if ((al_eq(hd, sym("defvar")) && symbolp(head(tail(f))))) {
        return xaoCollectTopShadow(tail(forms), xaoPutSymBoth(acc, head(tail(f))));
      } else if ((al_eq(hd, sym("defstruct")) || al_eq(hd, sym("struct")))) {
        const snSym = xaoTypeHdrName(head(tail(f)));
        if ((snSym === null)) {
          return xaoCollectTopShadow(tail(forms), acc);
        } else {
          const sn = String(snSym);
          const tpset = xaoTparamsSet(xaoTypeHdrTparams(head(tail(f))), new Map());
          const fields = xaoExtractStructFieldsWith(tail(tail(f)), tpset);
          const m1: XaoUniqShadowSet = xaoPutSymBoth(acc, snSym);
          const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol(("make-" + sn)));
          const m3: XaoUniqShadowSet = xaoPutSymBoth(m2, stringToSymbol((sn + "-p")));
          const m4: XaoUniqShadowSet = xaoShadowStructFields(sn, fields, m3);
          return xaoCollectTopShadow(tail(forms), m4);
        }
      } else if (al_eq(hd, sym("data"))) {
        const tnSym = xaoTypeHdrName(head(tail(f)));
        if ((tnSym === null)) {
          return xaoCollectTopShadow(tail(forms), acc);
        } else {
          const tn = String(tnSym);
          const m1: XaoUniqShadowSet = xaoPutSymBoth(acc, tnSym);
          const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol((tn + "-p")));
          const m3: XaoUniqShadowSet = (al_truthy(xaoProperListP(tail(tail(f)))) ? xaoShadowDataVariants(tail(tail(f)), m2) : m2);
          return xaoCollectTopShadow(tail(forms), m3);
        }
      } else if ((al_eq(hd, sym("module")) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(String(head(tail(f))));
        const sub = xaoCollectTopShadow(tail(tail(f)), new Map());
        const acc1: XaoUniqShadowSet = xaoShadowPrefixAll(mapKeys(sub), mpfx, acc);
        return xaoCollectTopShadow(tail(forms), acc1);
      } else {
        return xaoCollectTopShadow(tail(forms), acc);
      }
    }
  }
}

/** Add module-qualified (mod/sym) entries for every symbol exported or defined inside a module. */
export function xaoShadowPrefixAll(ks: readonly unknown[], mpfx: string, acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((ks === null)) {
    return acc;
  } else {
    const s = head(ks);
    const q = stringToSymbol((mpfx + "/" + stringDowncase(String(s))));
    return xaoShadowPrefixAll(tail(ks), mpfx, mapPut(acc, q, true));
  }
}

/** Copy all entries from one map into another over an explicit key list. */
export function xaoShadowMergeLoop<K, V>(ks: readonly K[], src: ReadonlyMap<K, V>, dst: ReadonlyMap<K, V>): ReadonlyMap<K, V> {
  if ((ks === null)) {
    return dst;
  } else {
    return xaoShadowMergeLoop(tail(ks), src, mapPut(dst, head(ks), src.get(head(ks))));
  }
}

/** Merge two maps without mutating either input (entries in `b` override `a`). */
export function xaoShadowMerge<K, V>(a: ReadonlyMap<K, V>, b: ReadonlyMap<K, V>): ReadonlyMap<K, V> {
  return xaoShadowMergeLoop(mapKeys(b), b, a);
}

/** Check whether a rewritten defun can emit a complete Lean 4 soundness theorem */
export function xaoDefunCertifiableP(params: unknown, allowBig: unknown, origBody: unknown, optBody: unknown, bodyCerts: unknown, chg: unknown, ok: unknown, psh: unknown, bmap: unknown): unknown {
  if (((chg === null) ||
    (ok === null) ||
    (!(al_truthy(xaoListLenEq(origBody, 1n)))) ||
    (!(al_truthy(xaoListLenEq(optBody, 1n)))) ||
    (!(al_truthy(xaoListLenEq(bodyCerts, 1n)))))) {
    return null;
  } else {
    const [pok, _binders, vmap, _pmap] = xaoBuildParamCertEnvs(params, allowBig, new Map(), null, new Map(), new Map());
    if ((pok === null)) {
      return null;
    } else {
      const eOrig = head(origBody);
      const eOpt = head(optBody);
      const pc = head(bodyCerts);
      return ((!(al_equal(eOrig, eOpt))) ? xaoCertPcertOkP(eOrig, eOpt, pc, vmap, psh, bmap) : null);
    }
  }
}

/** Gather explicitly exported symbol names from (export ...) forms inside a module body. */
export function xaoCollectModBodyExps(body: readonly unknown[], exps: XaoShadowSet, hasExp: boolean): [boolean, XaoShadowSet] {
  if ((body === null)) {
    return cons(hasExp, exps);
  } else {
    const f = head(body);
    if ((pairp(f) && al_eq(head(f), sym("export")) && al_truthy(xaoProperListP(f)))) {
      return xaoCollectModBodyExps(tail(body), xaoAppendSymsToMap(tail(f), exps), true);
    } else {
      return xaoCollectModBodyExps(tail(body), exps, hasExp);
    }
  }
}

/** Shared-map variant inserting both a symbol and its lowercased spelling into a shadow/export map. */
export function xaoPutSymBothShared(acc: XaoShadowSet, s: unknown): XaoShadowSet {
  if ((!symbolp(s))) {
    return acc;
  } else {
    const st = String(s);
    const low = stringDowncase(st);
    return mapPut(mapPut(acc, s, true), stringToSymbol(low), true);
  }
}

/** Insert a list of symbol names (both exact and lowercased) into a shared shadow/export map. */
export function xaoAppendSymsToMap(xs: readonly unknown[], acc: XaoShadowSet): XaoShadowSet {
  if ((xs === null)) {
    return acc;
  } else if (symbolp(head(xs))) {
    return xaoAppendSymsToMap(tail(xs), xaoPutSymBothShared(acc, head(xs)));
  } else {
    return xaoAppendSymsToMap(tail(xs), acc);
  }
}

/** Collect per-module exported symbol sets while applying imports in modules without an explicit export list. */
export function xaoCollectModExportsWithImps(forms: readonly unknown[], acc: XaoModExports): XaoModExports {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      (xaoProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const mname = stringDowncase(String(head(tail(f))));
      const er = xaoCollectModBodyExps(tail(tail(f)), new Map(), null);
      const emap = (
        al_truthy(head(er))
          ? tail(er)
          : xaoApplyImportsInBody(tail(tail(f)), acc, xaoCollectTopShadow(tail(tail(f)), new Map()))
      );
      return xaoCollectModExportsWithImps(tail(forms), mapPut(acc, mname, emap));
    } else {
      return xaoCollectModExportsWithImps(tail(forms), acc);
    }
  }
}

/** Return true if `forms` contains a top-level `(module <mname> ...)` matching `mname` case-insensitively. */
export function xaoHasTopModuleP(forms: readonly unknown[], mname: string): boolean {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) &&
    al_eq(head(head(forms)), sym("module")) &&
    (xaoProperListLen(head(forms)) >= 2n) &&
    symbolp(head(tail(head(forms)))) &&
    al_equal(stringDowncase(String(head(tail(head(forms))))), mname))) {
    return true;
  } else {
    return xaoHasTopModuleP(tail(forms), mname);
  }
}

/** Merge exported symbol tables from an externally imported module file (wrapped or bare) into `mod-exps`. */
export function xaoCollectExtModExports(extForms: readonly unknown[], mname: string, modExps: XaoModExports): XaoModExports {
  const me0 = xaoCollectModExports(extForms, modExps);
  const me1 = xaoCollectModExportsWithImps(extForms, me0);
  if (al_truthy(xaoHasTopModuleP(extForms, mname))) {
    return me1;
  } else {
    const er = xaoCollectModBodyExps(extForms, new Map(), null);
    const emap = (
      al_truthy(head(er))
        ? tail(er)
        : xaoApplyImportsInBody(extForms, me1, xaoCollectTopShadow(extForms, new Map()))
    );
    return mapPut(me1, mname, emap);
  }
}

/** Map each in-file module name to its exported symbol table (defaulting to all module definitions if no export form). */
export function xaoCollectModExports(forms: readonly unknown[], acc: XaoModExports): XaoModExports {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      (xaoProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const mname = stringDowncase(String(head(tail(f))));
      const er = xaoCollectModBodyExps(tail(tail(f)), new Map(), null);
      const emap = (al_truthy(head(er)) ? tail(er) : xaoCollectTopShadow(tail(tail(f)), new Map()));
      return xaoCollectModExports(tail(forms), mapPut(acc, mname, emap));
    } else {
      return xaoCollectModExports(tail(forms), acc);
    }
  }
}

/** Check whether a byte is a valid leading character of a module or alias segment (ASCII letter or underscore). */
export function xaoModSegStartP(c: bigint): boolean {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Check whether a byte is valid inside a module or alias segment (alphanumeric, underscore, or hyphen). */
export function xaoModSegCharP(c: bigint): boolean {
  return al_or(
    xaoModSegStartP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Tail-recursively validate remaining bytes of a single module alias segment. */
export function xaoValidModSegLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaoModSegCharP(al_at(s, i)))) {
    return xaoValidModSegLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Validate a single module alias segment (1..64 bytes, leading letter/underscore, rest alphanumeric/_/-). */
export function xaoValidModSegP(s: string): boolean {
  const n = al_len(s);
  return (
    (n >= 1n)
      ? (
        (n <= 64n)
          ? (al_truthy(xaoModSegStartP(al_at(s, 0n))) ? xaoValidModSegLoop(s, 1n, n) : null)
          : null
      )
      : null
  );
}

/** Tail-recursively validate 1..8 dot-separated module segments with safe identifier characters. */
export function xaoValidModNameLoop(s: string, i: bigint, n: bigint, segLen: bigint, segCnt: bigint): boolean {
  if ((i >= n)) {
    return (al_bool((segLen > 0n)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((segLen === 0n) || (segCnt >= 8n))) {
        return null;
      } else {
        return xaoValidModNameLoop(s, al_wrap((i + 1n)), n, 0n, al_wrap((segCnt + 1n)));
      }
    } else if ((segLen === 0n)) {
      if (al_truthy(xaoModSegStartP(c))) {
        return xaoValidModNameLoop(s, al_wrap((i + 1n)), n, 1n, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xaoModSegCharP(c))) {
      return xaoValidModNameLoop(s, al_wrap((i + 1n)), n, al_wrap((segLen + 1n)), segCnt);
    } else {
      return null;
    }
  }
}

/** Enforce Alien module name syntax (1..64 bytes, 1..8 dotted identifier segments), blocking path traversal. */
export function xaoValidModNameP(s: string): boolean {
  const n = al_len(s);
  return ((n >= 1n) ? ((n <= 64n) ? xaoValidModNameLoop(s, 0n, n, 0n, 1n) : null) : null);
}

/** Tail-recursively split a validated dotted module name on '.' into relative path segments. */
export function xaoSplitModSegsLoop(s: string, i: bigint, n: bigint, start: bigint, acc: XaoStrList): XaoStrList {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xaoSplitModSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xaoSplitModSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Map a validated dotted module name like "sub.evil" to its relative file path "sub/evil.aln". */
export function xaoModNameToRelpath(name: string): string {
  return (xaoJoin(xaoSplitModSegsLoop(name, 0n, al_len(name), 0n, null), "/") + ".aln");
}

/** Return true if every element of an :only symbol list is a symbol without a '/' separator. */
export function xaoAllSymsNoSlashP(xs: readonly unknown[]): boolean {
  if ((xs === null)) {
    return true;
  } else if ((symbolp(head(xs)) && (!al_truthy(xaoStrHasSlash(String(head(xs))))))) {
    return xaoAllSymsNoSlashP(tail(xs));
  } else {
    return null;
  }
}

/** Strictly parse Alien (import mod [:as alias] [:only (...)]) options, returning #(ok-p alias has-only only-list). */
export function xaoParseImportOptsStrict(opts: readonly unknown[], alias: unknown, hasOnly: boolean, onlyList: readonly unknown[]): readonly unknown[] {
  if ((opts === null)) {
    return [true, alias, hasOnly, onlyList];
  } else {
    const k = head(opts);
    if ((!symbolp(k))) {
      return [null, null, null, null];
    } else {
      const ks = stringDowncase(String(k));
      if (al_equal(ks, ":as")) {
        if (((!(alias === null)) || (!pairp(tail(opts))) || (!symbolp(head(tail(opts)))))) {
          return [null, null, null, null];
        } else {
          const al = stringDowncase(String(head(tail(opts))));
          if (al_truthy(xaoValidModSegP(al))) {
            return xaoParseImportOptsStrict(tail(tail(opts)), al, hasOnly, onlyList);
          } else {
            return [null, null, null, null];
          }
        }
      } else if (al_equal(ks, ":only")) {
        if ((al_truthy(hasOnly) ||
          (!pairp(tail(opts))) ||
          (!al_truthy(xaoProperListP(head(tail(opts))))) ||
          (!al_truthy(xaoAllSymsNoSlashP(head(tail(opts))))))) {
          return [null, null, null, null];
        } else {
          return xaoParseImportOptsStrict(tail(tail(opts)), alias, true, head(tail(opts)));
        }
      } else {
        return [null, null, null, null];
      }
    }
  }
}

/** Extend the lexical shadow map with any unqualified names brought into scope by an (import ...) form. */
export function xaoApplyImportShadow(impForm: unknown, modExps: XaoModExports, shadow: XaoShadowSet): XaoShadowSet {
  if ((!(pairp(impForm) &&
    al_eq(head(impForm), sym("import")) &&
    pairp(tail(impForm)) &&
    symbolp(head(tail(impForm)))))) {
    return shadow;
  } else {
    const mname = stringDowncase(String(head(tail(impForm))));
    const opts = (
      al_truthy(xaoProperListP(tail(tail(impForm))))
        ? xaoParseImportOptsStrict(tail(tail(impForm)), null, null, null)
        : [null, null, null, null]
    );
    const optsOk = al_at(opts, 0n);
    const alias = al_at(opts, 1n);
    const hasOnly = al_at(opts, 2n);
    const onlyList = al_at(opts, 3n);
    if ((optsOk === null)) {
      return shadow;
    } else if ((!(alias === null))) {
      return shadow;
    } else if (al_truthy(hasOnly)) {
      return xaoAppendSymsToMap(onlyList, shadow);
    } else {
      const emap = modExps.get(mname);
      if ((emap === null)) {
        return shadow;
      } else {
        return xaoShadowMerge(shadow, emap);
      }
    }
  }
}

/** Apply all (import ...) forms inside a module body to build its effective shadow map. */
export function xaoApplyImportsInBody(body: readonly unknown[], modExps: XaoModExports, shadow: XaoShadowSet): XaoShadowSet {
  if ((body === null)) {
    return shadow;
  } else {
    const f = head(body);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xaoApplyImportsInBody(tail(body), modExps, xaoApplyImportShadow(f, modExps, shadow));
    } else {
      return xaoApplyImportsInBody(tail(body), modExps, shadow);
    }
  }
}

/**
 * True when some used step names a law that is not a built-in (user-supplied, unchecked).
 * Verified counts carry custom-law defuns as 1000000 each; decoded in xao-optimize-program-cert-ex.
 */
export function xaoAnyCustomNameP(names: XaoStrList, bmap: XaoSymSet): boolean {
  if ((names === null)) {
    return null;
  } else if ((!bmap.has(stringToSymbol(head(names))))) {
    return true;
  } else {
    return xaoAnyCustomNameP(tail(names), bmap);
  }
}

/** Return true if any proof certificate in a function's body used a non-built-in custom law. */
export function xaoCertsUseCustomP(certs: readonly unknown[], bmap: XaoSymSet): boolean {
  const [lnames, _snames] = xaoPcertListCollectRules(certs, null, null);
  return xaoAnyCustomNameP(lnames, bmap);
}

/**
 * Filter a shadow map to ONLY symbols that Lean cert validation/proof emission can ever consult
 * (the 34 ops in xao-cert-op-info plus list/let/let* /t/__xa_nil_sym and any builtin/law ops).
 * Avoids copying O(N_defuns) top-shadow entries inside every cert record across pmap-vec workers!
 */
export function xaoCertShadowKeys(): readonly unknown[] {
  return [
    sym("+"),
    sym("-"),
    sym("*"),
    sym("fx+"),
    sym("fx-"),
    sym("fx*"),
    sym("fxand"),
    sym("fxor"),
    sym("fxxor"),
    sym("fxshl"),
    sym("fxshr"),
    sym("fx<"),
    sym("fx>"),
    sym("fx<="),
    sym("fx>="),
    sym("fx="),
    sym("<"),
    sym(">"),
    sym("<="),
    sym(">="),
    sym("="),
    sym("equal"),
    sym("not"),
    sym("null"),
    sym("pairp"),
    sym("numberp"),
    sym("car"),
    sym("cdr"),
    sym("reverse"),
    sym("cons"),
    sym("append"),
    sym("and"),
    sym("or"),
    sym("if"),
    sym("list"),
    sym("let"),
    sym("let*"),
    true,
    sym("__xa_nil_sym"),
    sym("/"),
    sym("mod"),
    sym("eq"),
    sym("stringp"),
    sym("symbolp"),
    sym("vecp"),
    sym("mapp"),
    sym("f64p"),
    sym("f32-vecp"),
    sym("f64-vecp"),
    sym("i32-vecp"),
    sym("u8-vecp"),
    sym("len"),
    sym("length"),
    sym("string-length"),
    sym("vec-len"),
    sym("map-len"),
    sym("char-code"),
    sym("vec"),
    sym("quote"),
    sym("lambda"),
    sym("progn")
  ];
}

/** Retain only keys from `ks` that appear in shadow map `sh` when building a minimal certificate shadow map. */
export function xaoNarrowCertShadowLoop(ks: readonly unknown[], sh: XaoShadowSet, acc: XaoUniqShadowSet): XaoUniqShadowSet {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (sh.has(k)) {
      return xaoNarrowCertShadowLoop(tail(ks), sh, mapPut(acc, k, true));
    } else {
      return xaoNarrowCertShadowLoop(tail(ks), sh, acc);
    }
  }
}

/** Project a scope's shadow map onto the fixed set of certificate-relevant operator names so Lean proof certificates stay compact. */
export function xaoNarrowCertShadow(sh: unknown): XaoShadowSet {
  if (((sh === null) || (al_len(sh) === 0n))) {
    return new Map();
  } else {
    return xaoNarrowCertShadowLoop(xaoCertShadowKeys(), sh, new Map());
  }
}

/** Pure per-defun optimizer returning (values opt-form dcnt rcnt vcnt crecs-list) */
export function xaoOptOneDefunForm(f: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, topShadow: unknown, requireLeanCert: unknown, bmap: unknown): unknown {
  const kw = nth(0n, f);
  const fhdr = nth(1n, f);
  const fname = xaoFnHdrName(fhdr);
  const tpset = xaoTparamsSet(xaoFnHdrTparams(fhdr), new Map());
  const params = nth(2n, f);
  const rest = tail(tail(tail(f)));
  const [prefix, body] = xaoSplitDefParts(rest);
  const allowBig = xaoUserStructRetPWith(xaoPrefixRetType(prefix), tpset);
  const [psh, piv0] = xaoSplitParamInfo(params, topShadow, new Map(), allowBig);
  const setqVars = xaoCollectSetqVarsList(body, null);
  const hasSetq = al_bool((!(setqVars === null)));
  const piv = (al_truthy(hasSetq) ? xaoIntvarsDelSyms(setqVars, piv0) : piv0);
  const [obody, ok, chg, bodyCerts] = xaoOptExprList(body, laws, maxIters, nodeCap, impureFns, psh, piv, hasSetq, null, null, true, null);
  const certPsh = ((al_truthy(requireLeanCert) && al_truthy(chg)) ? xaoNarrowCertShadow(psh) : null);
  const revertP = (
    al_truthy(requireLeanCert)
      ? (
        al_truthy(chg)
          ? al_bool((!(al_truthy(xaoDefunCertifiableP(params, allowBig, body, obody, bodyCerts, chg, ok, certPsh, bmap)))))
          : null
      )
      : null
  );
  const useObody = (al_truthy(revertP) ? body : obody);
  const useCerts = (al_truthy(revertP) ? null : bodyCerts);
  const useChg = (al_truthy(revertP) ? null : chg);
  const useOk = (al_truthy(revertP) ? true : ok);
  const nf = (
    (al_truthy(revertP) || (chg === null))
      ? f
      : cons(kw, cons(fhdr, cons(params, xaoAppendFast(prefix, useObody))))
  );
  const nrcnt = (al_truthy(useChg) ? 1n : 0n);
  const customP = (al_truthy(useChg) ? (al_truthy(useOk) ? xaoCertsUseCustomP(bodyCerts, bmap) : null) : null);
  const nvcnt = ((!(al_truthy(useChg) && al_truthy(useOk))) ? 0n : (al_truthy(customP) ? 1000000n : 1n));
  const crecs = (
    (al_truthy(requireLeanCert) && al_truthy(useChg) && al_truthy(useOk))
      ? [[fname, params, allowBig, body, useObody, useCerts, useChg, useOk, certPsh, piv]]
      : null
  );
  return [nf, 1n, nrcnt, nvcnt, crecs];
}

/** Pure per-form optimizer returning (values opt-form dcnt rcnt vcnt crecs-list) */
export function xaoOptOneTopForm(f: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, topShadow: unknown, modExps: unknown, requireLeanCert: unknown, bmap: unknown, allowPar: unknown): unknown {
  if ((pairp(f) &&
    al_eq(head(f), sym("module")) &&
    (xaoProperListLen(f) >= 2n) &&
    symbolp(head(tail(f))))) {
    const modShadow0 = xaoShadowMerge(topShadow, xaoCollectTopShadow(tail(tail(f)), new Map()));
    const modShadow = xaoApplyImportsInBody(tail(tail(f)), modExps, modShadow0);
    const [mobody, mcnts, mcrecs] = xaoOptProgramLoopEx(tail(tail(f)), laws, maxIters, nodeCap, impureFns, modShadow, modExps, requireLeanCert, bmap, allowPar);
    return [cons(sym("module"), cons(head(tail(f)), mobody)), al_at(mcnts, 0n), al_at(mcnts, 1n), al_at(mcnts, 2n), mcrecs];
  } else if ((pairp(f) &&
    al_truthy(xaoDefunHeadP(head(f))) &&
    (xaoProperListLen(f) >= 4n) &&
    al_truthy(xaoFnHdrValidP(head(tail(f)))) &&
    al_truthy(xaoProperListP(nth(2n, f))))) {
    return xaoOptOneDefunForm(f, laws, maxIters, nodeCap, impureFns, topShadow, requireLeanCert, bmap);
  } else {
    return [f, 0n, 0n, 0n, null];
  }
}

/** Packed single-form task wrapper returning (vec opt-form dcnt rcnt vcnt crecs-list) */
export function xaoOptOneFormTask(f: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, topShadow: unknown, requireLeanCert: unknown, bmap: unknown): unknown {
  const [nf, dd, dr, dv, fcrecs] = xaoOptOneTopForm(f, laws, maxIters, nodeCap, impureFns, topShadow, new Map(), requireLeanCert, bmap, null);
  return [nf, dd, dr, dv, fcrecs];
}

/** Sequential program loop returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs) */
export function xaoOptProgramSeqLoopM(forms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, topShadow: unknown, modExps: unknown, requireLeanCert: unknown, bmap: unknown, allowPar: unknown, acc: unknown, crecs: unknown, dcnt: unknown, rcnt: unknown, vcnt: unknown): unknown {
  if ((forms === null)) {
    return [reverse(acc), [dcnt, rcnt, vcnt], reverse(crecs)];
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      const nshadow = xaoApplyImportShadow(f, modExps, topShadow);
      return xaoOptProgramSeqLoopM(tail(forms), laws, maxIters, nodeCap, impureFns, nshadow, modExps, requireLeanCert, bmap, allowPar, cons(f, acc), crecs, dcnt, rcnt, vcnt);
    } else {
      const [nf, dd, dr, dv, fcrecs] = xaoOptOneTopForm(f, laws, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap, allowPar);
      return xaoOptProgramSeqLoopM(tail(forms), laws, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap, allowPar, cons(nf, acc), ((fcrecs === null) ? crecs : xaoRevAppend(fcrecs, crecs)), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)));
    }
  }
}

/** Sequential whole-program optimization driver collecting in-file module exports first. */
export function xaoOptProgramSeqLoop(forms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, topShadow: unknown, requireLeanCert: unknown, bmap: unknown, allowPar: unknown, acc: unknown, crecs: unknown, dcnt: unknown, rcnt: unknown, vcnt: unknown): unknown {
  return xaoOptProgramSeqLoopM(forms, xaoEnsureLawIndex(laws), maxIters, nodeCap, impureFns, topShadow, xaoCollectModExports(forms, new Map()), requireLeanCert, bmap, allowPar, acc, crecs, dcnt, rcnt, vcnt);
}

/** Pre-tag each top-level form with its effective shadow map across sequential (import ...) forms */
export function xaoPairFormsWithShadow(forms: unknown, shadow: unknown, modExps: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      const nshadow = xaoApplyImportShadow(f, modExps, shadow);
      return xaoPairFormsWithShadow(tail(forms), nshadow, modExps, cons(cons(shadow, f), acc));
    } else {
      return xaoPairFormsWithShadow(tail(forms), shadow, modExps, cons(cons(shadow, f), acc));
    }
  }
}

/** Optimize a chunk of shadow-tagged top-level forms sequentially and accumulate counts and proof records. */
export function xaoOptPformsSeqLoop(pforms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, modExps: unknown, requireLeanCert: unknown, bmap: unknown, acc: unknown, crecs: unknown, dcnt: unknown, rcnt: unknown, vcnt: unknown): unknown {
  if ((pforms === null)) {
    return [reverse(acc), [dcnt, rcnt, vcnt], reverse(crecs)];
  } else {
    const pf = head(pforms);
    const fshadow = head(pf);
    const f = tail(pf);
    const [nf, dd, dr, dv, fcrecs] = xaoOptOneTopForm(f, laws, maxIters, nodeCap, impureFns, fshadow, modExps, requireLeanCert, bmap, null);
    return xaoOptPformsSeqLoop(tail(pforms), laws, maxIters, nodeCap, impureFns, modExps, requireLeanCert, bmap, cons(nf, acc), ((fcrecs === null) ? crecs : xaoRevAppend(fcrecs, crecs)), al_wrap((dcnt + dd)), al_wrap((rcnt + dr)), al_wrap((vcnt + dv)));
  }
}

/** Worker entrypoint optimizing one AST-weighted chunk of top-level forms for pmap-vec parallel execution. */
export function xaoOptProgramChunk(pforms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, impureFns: unknown, modExps: unknown, requireLeanCert: unknown, bmap: unknown): unknown {
  const [oforms, cnts, crecs] = xaoOptPformsSeqLoop(pforms, laws, maxIters, nodeCap, impureFns, modExps, requireLeanCert, bmap, null, null, 0n, 0n, 0n);
  return [oforms, cnts, crecs];
}

/**
 * AST-weighted 4-chunk deterministic splitter for balanced 4-core pmap-vec dispatch
 * Estimate optimization work weight for a top-level form using its AST size (defuns and modules weighted, others 1).
 */
export function xaoFormOptWeight(f: unknown): bigint {
  if ((pairp(f) && (al_truthy(xaoDefunHeadP(head(f))) || al_eq(head(f), sym("module"))))) {
    return al_wrap((xaoAstSize(f) + 1n));
  } else {
    return 1n;
  }
}

/** Annotate each item with its integer optimization weight using a checked weight function and sum the total weight. */
export function xaoWeighItemsLoop<A>(items: readonly A[], weightFn: ((a0: A) => bigint), tot: bigint, acc: readonly [bigint, A][]): [bigint, readonly [bigint, A][]] {
  if ((items === null)) {
    return [tot, reverse(acc)];
  } else {
    const it = head(items);
    const w = weightFn(it);
    return xaoWeighItemsLoop(tail(items), weightFn, al_wrap((tot + w)), cons(cons(w, it), acc));
  }
}

/** Strip weight prefixes from a list of weighted items. */
export function xaoUnwrapWformsLoop<A, B>(wforms: readonly [A, B][], acc: readonly B[]): readonly B[] {
  if ((wforms === null)) {
    return reverse(acc);
  } else {
    return xaoUnwrapWformsLoop(tail(wforms), cons(tail(head(wforms)), acc));
  }
}

/** Greedily slice a prefix of weighted items closest to a target weight budget. */
export function xaoTakeWeightChunk<A>(wforms: readonly [bigint, A][], target: bigint, curW: bigint, acc: readonly A[]): [readonly A[], readonly [bigint, A][], bigint] {
  if ((wforms === null)) {
    return [reverse(acc), null, curW];
  } else {
    const item = head(wforms);
    const w = head(item);
    const f = tail(item);
    const nw = al_wrap((curW + w));
    if (((!(acc === null)) && (nw > target) && (al_wrap((nw - target)) > al_wrap((target - curW))))) {
      return [reverse(acc), wforms, curW];
    } else {
      return xaoTakeWeightChunk(tail(wforms), target, nw, cons(f, acc));
    }
  }
}

/** Partition items into 4 weight-balanced deterministic chunks using a checked weight function. */
export function xaoSplit4ChunksBy<A>(items: readonly A[], weightFn: ((a0: A) => bigint)): readonly (readonly A[])[] {
  const [tot, wforms0] = xaoWeighItemsLoop(items, weightFn, 0n, null);
  const t0 = al_div(tot, 4n);
  const [ch0, rem1, w0] = xaoTakeWeightChunk(wforms0, t0, 0n, null);
  const remw1 = al_wrap((tot - w0));
  const t1 = al_div(remw1, 3n);
  const [ch1, rem2, w1] = xaoTakeWeightChunk(rem1, t1, 0n, null);
  const remw2 = al_wrap((remw1 - w1));
  const t2 = al_div(remw2, 2n);
  const [ch2, rem3, _w2] = xaoTakeWeightChunk(rem2, t2, 0n, null);
  const ch3 = xaoUnwrapWformsLoop(rem3, null);
  return [ch0, ch1, ch2, ch3];
}

/** Partition shadow-tagged top-level forms into 4 AST-balanced deterministic chunks for 4-core pmap-vec optimization. */
export function xaoSplit4Chunks(pforms: readonly [XaoShadowSet, unknown][]): readonly (readonly [XaoShadowSet, unknown][])[] {
  return xaoSplit4ChunksBy(pforms, ((pf) => {
    return xaoFormOptWeight(tail(pf));
  }));
}

/** Run a checked worker function across a vector of work chunks in parallel via pmap-vec. */
export function xaoPmapChunks<A, B>(worker: ((a0: A) => B), chunks: readonly A[]): readonly B[] {
  return pmapVec(worker, chunks);
}

/** Reassemble optimized forms, rewrite/verification counts, and Lean cert records from 4 parallel chunks in exact order. */
export function xaoMergeChunkResults(res: readonly (readonly unknown[])[]): [readonly unknown[], readonly unknown[], readonly (readonly unknown[])[]] {
  const r0 = al_at(res, 0n);
  const r1 = al_at(res, 1n);
  const r2 = al_at(res, 2n);
  const r3 = al_at(res, 3n);
  const c0 = al_at(r0, 1n);
  const c1 = al_at(r1, 1n);
  const c2 = al_at(r2, 1n);
  const c3 = al_at(r3, 1n);
  const dcnt = al_wrap((al_wrap((al_at(c0, 0n) + al_at(c1, 0n))) + al_wrap((al_at(c2, 0n) + al_at(c3, 0n)))));
  const rcnt = al_wrap((al_wrap((al_at(c0, 1n) + al_at(c1, 1n))) + al_wrap((al_at(c2, 1n) + al_at(c3, 1n)))));
  const vcnt = al_wrap((al_wrap((al_at(c0, 2n) + al_at(c1, 2n))) + al_wrap((al_at(c2, 2n) + al_at(c3, 2n)))));
  const oforms = xaoAppendFast(al_at(r0, 0n), xaoAppendFast(al_at(r1, 0n), xaoAppendFast(al_at(r2, 0n), al_at(r3, 0n))));
  const crecs = xaoAppendFast(al_at(r0, 2n), xaoAppendFast(al_at(r1, 2n), xaoAppendFast(al_at(r2, 2n), al_at(r3, 2n))));
  return [oforms, [dcnt, rcnt, vcnt], crecs];
}

/** Detect whether a program contains any top-level `import` form so parallel chunking knows whether per-form import shadowing must be precomputed. */
export function xaoHasTopImportP(forms: readonly unknown[]): boolean {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) && al_eq(head(head(forms)), sym("import")))) {
    return true;
  } else {
    return xaoHasTopImportP(tail(forms));
  }
}

/** Optimize one chunk of top-level forms sharing a uniform `top-shadow` map (used when no top-level `import` alters shadowing mid-file). */
export function xaoOptFormsChunkUniform(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, impureFns: unknown, topShadow: XaoShadowSet, modExps: XaoModExports, requireLeanCert: boolean, bmap: XaoSymSet): readonly unknown[] {
  const [oforms, cnts, crecs] = xaoOptProgramSeqLoopM(forms, laws, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap, null, null, null, 0n, 0n, 0n);
  return [oforms, cnts, crecs];
}

/** Partition plain top-level forms into 4 weight-balanced chunks for parallel optimization via `pmap-vec`. */
export function xaoSplit4ChunksPlain(forms: readonly unknown[]): readonly (readonly unknown[])[] {
  return xaoSplit4ChunksBy(forms, xaoFormOptWeight);
}

/** Whole-program optimizer returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs) */
export function xaoOptProgramLoopEx(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, impureFns: unknown, topShadow: XaoShadowSet, modExps: XaoModExports, requireLeanCert: boolean, bmap: XaoSymSet, allowPar: boolean): unknown {
  if (((allowPar === null) || (xaoProperListLen(forms) < 8n))) {
    return xaoOptProgramSeqLoopM(forms, laws, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap, allowPar, null, null, 0n, 0n, 0n);
  } else if (al_truthy(xaoHasTopImportP(forms))) {
    const __th_1 = null;
    const __th_2 = xaoPairFormsWithShadow(forms, topShadow, modExps, __th_1);
    const __th_3 = xaoSplit4Chunks(__th_2);
    const __th_4 = xaoPmapChunks(((ch) => {
      return xaoOptProgramChunk(ch, laws, maxIters, nodeCap, impureFns, modExps, requireLeanCert, bmap);
    }), __th_3);
    return xaoMergeChunkResults(__th_4);
  } else {
    const __th_1 = forms;
    const __th_2 = xaoSplit4ChunksPlain(__th_1);
    const __th_3 = xaoPmapChunks(((ch) => {
      return xaoOptFormsChunkUniform(ch, laws, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap);
    }), __th_2);
    return xaoMergeChunkResults(__th_3);
  }
}

/** Top-level program optimization loop with module-export resolution and parallel dispatch enabled. */
export function xaoOptProgramLoop(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, impureFns: unknown, topShadow: XaoShadowSet, requireLeanCert: boolean, bmap: XaoSymSet): unknown {
  return xaoOptProgramLoopEx(forms, laws, maxIters, nodeCap, impureFns, topShadow, xaoCollectModExports(forms, new Map()), requireLeanCert, bmap, true);
}

/** Optimize a whole program under an initial `top-shadow` map and return rewritten forms, node/rewrite statistics, and Lean certificate records. */
export function xaoOptimizeProgramCertWithShadowEx(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, requireLeanCert: boolean, topShadow: XaoShadowSet, modExps: XaoModExports): unknown {
  const origNodes = xaoProgAstSize(forms);
  const impureFns = xaoFindImpureDefuns(forms);
  const lawIdx = xaoEnsureLawIndex(laws);
  const bmap = xaoBuiltinLawNamesMap();
  const [oforms, cnts, crecs] = xaoOptProgramLoopEx(forms, lawIdx, maxIters, nodeCap, impureFns, topShadow, modExps, requireLeanCert, bmap, true);
  const rcnt = al_at(cnts, 1n);
  const optNodes = ((rcnt === 0n) ? origNodes : xaoProgAstSize(oforms));
  return [oforms, [
    al_at(cnts, 0n),
    rcnt,
    al_mod(al_at(cnts, 2n), 1000000n),
    origNodes,
    optNodes,
    al_div(al_at(cnts, 2n), 1000000n)
  ], crecs];
}

/** Optimize a whole program under a given `top-shadow` map while computing in-file module exports on demand. */
export function xaoOptimizeProgramCertWithShadow(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, requireLeanCert: boolean, topShadow: XaoShadowSet): unknown {
  return xaoOptimizeProgramCertWithShadowEx(forms, laws, maxIters, nodeCap, requireLeanCert, topShadow, xaoCollectModExports(forms, new Map()));
}

/** Run whole-program optimization with impurity/shadow analysis, decoding verified vs unverified-custom rewrite counts. */
export function xaoOptimizeProgramCertEx(forms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown, requireLeanCert: unknown): unknown {
  return xaoOptimizeProgramCertWithShadow(forms, laws, maxIters, nodeCap, requireLeanCert, xaoCollectTopShadow(forms, new Map()));
}

/** Optimize a program while enforcing Lean 4 certificateability (reverting uncertifiable rewrites). */
export function xaoOptimizeProgramCert(forms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown): unknown {
  return xaoOptimizeProgramCertEx(forms, laws, maxIters, nodeCap, true);
}

/** Optimize a program without requiring Lean 4 certificate emission, returning forms and summary counts. */
export function xaoOptimizeProgram(forms: unknown, laws: unknown, maxIters: unknown, nodeCap: unknown): unknown {
  const [oforms, sv, _crecs] = xaoOptimizeProgramCertEx(forms, laws, maxIters, nodeCap, null);
  return [oforms, al_at(sv, 0n), al_at(sv, 1n), al_at(sv, 2n), al_at(sv, 3n), al_at(sv, 4n)];
}

/** Byte-by-byte match loop backing substring and prefix checks for Lean identifier sanitization and tests. */
export function xaoMatchAtLoop(hay: unknown, pos: unknown, needle: unknown, j: unknown, nlen: unknown): unknown {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xaoMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Scan haystack offsets for a literal needle substring. */
export function xaoStrContainsLoop(hay: unknown, pos: unknown, maxpos: unknown, needle: unknown, nlen: unknown): unknown {
  if ((pos > maxpos)) {
    return null;
  } else if (al_truthy(xaoMatchAtLoop(hay, pos, needle, 0n, nlen))) {
    return true;
  } else {
    return xaoStrContainsLoop(hay, al_wrap((pos + 1n)), maxpos, needle, nlen);
  }
}

/** Return true if haystack contains the literal substring needle. */
export function xaoStrContainsP(hay: unknown, needle: unknown): unknown {
  const hlen = al_len(hay);
  const nlen = al_len(needle);
  if ((nlen === 0n)) {
    return true;
  } else if ((hlen < nlen)) {
    return null;
  } else {
    return xaoStrContainsLoop(hay, 0n, al_wrap((hlen - nlen)), needle, nlen);
  }
}

/** Return true if string starts with the literal prefix. */
export function xaoStrStartsWithP(s: unknown, pfx: unknown): unknown {
  const slen = al_len(s);
  const plen = al_len(pfx);
  if ((slen < plen)) {
    return null;
  } else {
    return xaoMatchAtLoop(s, 0n, pfx, 0n, plen);
  }
}

/** Accumulate strings interleaved with a separator into a byte buffer. */
export function xaoJoinLoop(items: XaoStrList, sep: string, first: boolean, acc: XaoStrList): string {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const acc1 = (al_truthy(first) ? acc : cons(sep, acc));
    return xaoJoinLoop(tail(items), sep, null, cons(head(items), acc1));
  }
}

/** Concatenate a list of strings with a separator. */
export function xaoJoin(items: XaoStrList, sep: string): string {
  if ((items === null)) {
    return "";
  } else {
    return xaoJoinLoop(items, sep, true, null);
  }
}

/** Identify Lean 4 reserved keywords and forbidden proof tokens (sorry, axiom, native_decide) for identifier escaping. */
export function xaoLeanKeywordP(s: unknown): unknown {
  return (
    al_equal(s, "def") ||
    (
      al_equal(s, "end") ||
      (
        al_equal(s, "if") ||
        (
          al_equal(s, "then") ||
          (
            al_equal(s, "else") ||
            (
              al_equal(s, "match") ||
              (
                al_equal(s, "with") ||
                (
                  al_equal(s, "let") ||
                  (
                    al_equal(s, "in") ||
                    (
                      al_equal(s, "do") ||
                      (
                        al_equal(s, "fun") ||
                        (
                          al_equal(s, "by") ||
                          (
                            al_equal(s, "where") ||
                            (
                              al_equal(s, "import") ||
                              (
                                al_equal(s, "namespace") ||
                                (
                                  al_equal(s, "theorem") ||
                                  (
                                    al_equal(s, "lemma") ||
                                    (
                                      al_equal(s, "inductive") ||
                                      (
                                        al_equal(s, "structure") ||
                                        (
                                          al_equal(s, "class") ||
                                          (
                                            al_equal(s, "instance") ||
                                            (
                                              al_equal(s, "return") ||
                                              (
                                                al_equal(s, "for") ||
                                                (
                                                  al_equal(s, "partial") ||
                                                  (
                                                    al_equal(s, "mutual") ||
                                                    (
                                                      al_equal(s, "open") ||
                                                      (
                                                        al_equal(s, "variable") ||
                                                        (
                                                          al_equal(s, "section") ||
                                                          (
                                                            al_equal(s, "private") ||
                                                            (
                                                              al_equal(s, "protected") ||
                                                              (
                                                                al_equal(s, "abbrev") ||
                                                                (
                                                                  al_equal(s, "axiom") ||
                                                                  (
                                                                    al_equal(s, "opaque") ||
                                                                    (
                                                                      al_equal(s, "example") ||
                                                                      (
                                                                        al_equal(s, "have") ||
                                                                        (
                                                                          al_equal(s, "show") ||
                                                                          (
                                                                            al_equal(s, "from") ||
                                                                            (
                                                                              al_equal(s, "calc") ||
                                                                              (
                                                                                al_equal(s, "try") ||
                                                                                (
                                                                                  al_equal(s, "deriving") ||
                                                                                  (
                                                                                    al_equal(s, "extends") ||
                                                                                    (
                                                                                      al_equal(s, "true") ||
                                                                                      (
                                                                                        al_equal(s, "false") ||
                                                                                        (
                                                                                          al_equal(s, "type") ||
                                                                                          (
                                                                                            al_equal(s, "prop") ||
                                                                                            (
                                                                                              al_equal(s, "at") ||
                                                                                              (
                                                                                                al_equal(s, "of") ||
                                                                                                (
                                                                                                  al_equal(s, "to") ||
                                                                                                  (
                                                                                                    al_equal(s, "is") ||
                                                                                                    (
                                                                                                      al_equal(s, "as") ||
                                                                                                      (
                                                                                                        al_equal(s, "noncomputable") ||
                                                                                                        (
                                                                                                          al_equal(s, "forall") ||
                                                                                                          (
                                                                                                            al_equal(s, "exists") ||
                                                                                                            (
                                                                                                              al_equal(s, "sorry") ||
                                                                                                              (
                                                                                                                al_equal(s, "admit") ||
                                                                                                                (
                                                                                                                  al_equal(s, "sorryAx") ||
                                                                                                                  (
                                                                                                                    al_equal(s, "unsafe") ||
                                                                                                                    (al_equal(s, "extern") || (al_equal(s, "implemented_by") || al_equal(s, "native_decide")))
                                                                                                                  )
                                                                                                                )
                                                                                                              )
                                                                                                            )
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Check whether a byte is valid in an ASCII Lean 4 identifier (letter, digit, or underscore). */
export function xaoLeanIdentCharP(c: unknown): unknown {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 95n)))
    )
  );
}

/** Map non-identifier Alien symbol punctuation to readable, injective Lean 4 identifier suffixes. */
export function xaoLeanSanChar(c: unknown): unknown {
  if ((c === 45n)) {
    return "_";
  } else if ((c === 63n)) {
    return "_p";
  } else if ((c === 33n)) {
    return "_bang";
  } else if ((c === 43n)) {
    return "_plus";
  } else if ((c === 42n)) {
    return "_star";
  } else if ((c === 47n)) {
    return "_slash";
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

/** Sanitize every character of an Alien symbol into valid Lean 4 identifier syntax. */
export function xaoLeanSanLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (start === 0n))) {
      return s;
    } else {
      const acc1 = ((start < n) ? cons(al_sub(s, start, n), acc) : acc);
      return bytesConcat(reverse(acc1));
    }
  } else {
    const c = al_at(s, i);
    if (al_truthy(xaoLeanIdentCharP(c))) {
      return xaoLeanSanLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else {
      const acc1 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
      return xaoLeanSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xaoLeanSanChar(c), acc1));
    }
  }
}

/** Convert an Alien symbol into a hygienic Lean 4 identifier avoiding keywords and internal _lv_/_xa_ prefixes. */
export function xaoLeanIdent(sym_2: unknown): unknown {
  const raw = (symbolp(sym_2) ? String(sym_2) : sym_2);
  const san = xaoLeanSanLoop(raw, 0n, al_len(raw), 0n, null);
  const san1 = ((al_len(san) === 0n) ? "v_empty" : san);
  const c0 = al_at(san1, 0n);
  const san2 = (((c0 >= 48n) && (c0 <= 57n)) ? ("v_" + san1) : san1);
  const san3 = (
    (al_truthy(xaoStrStartsWithP(san2, "_lv_")) ||
      al_truthy(xaoStrStartsWithP(san2, "_hlv_")) ||
      al_truthy(xaoStrStartsWithP(san2, "_xa_")))
      ? ("u" + san2)
      : san2
  );
  if (al_truthy(xaoLeanKeywordP(san3))) {
    return (san3 + "_v");
  } else {
    return san3;
  }
}

/** Sanitize a built-in law name to match its theorem name (law_<name>_sound) in alien_opt_rules.lean. */
export function xaoLeanLawIdent(sym_2: unknown): unknown {
  const s = String(sym_2);
  return xaoLeanSanLoop(s, 0n, al_len(s), 0n, null);
}

/** Format an integer literal for Lean 4, parenthesizing negative values. */
export function xaoLeanInt(n: unknown): unknown {
  if ((n < 0n)) {
    return ("(" + String(n) + ")");
  } else {
    return String(n);
  }
}

/** Escape quotes, backslashes, and control characters for Lean 4 string literals. */
export function xaoLeanEscLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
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
      return xaoLeanEscLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else {
      const acc1 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
      return xaoLeanEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(esc, acc1));
    }
  }
}

/** Format a string as a double-quoted Lean 4 literal. */
export function xaoLeanStr(s: unknown): unknown {
  return ("\"" + xaoLeanEscLoop(s, 0n, al_len(s), 0n, null) + "\"");
}

/** Prepend a string to a list only if not already present (preserving manifest uniqueness). */
export function xaoAddUniqStr(s: string, xs: XaoStrList): XaoStrList {
  return xaoAddUniqElem(s, xs);
}

/** Collect distinct law names and step rule names referenced in a rewrite step chain. */
export function xaoCollectStepsRules(steps: unknown, lawsAcc: unknown, stepsAcc: unknown): unknown {
  if ((steps === null)) {
    return [lawsAcc, stepsAcc];
  } else {
    const st = head(steps);
    const rname = nth(2n, st);
    const rs = String(rname);
    const sacc1 = xaoAddUniqStr(rs, stepsAcc);
    const lacc1 = (al_eq(rname, sym("const-fold")) ? lawsAcc : xaoAddUniqStr(rs, lawsAcc));
    return xaoCollectStepsRules(tail(steps), lacc1, sacc1);
  }
}

/** Collect used law and step names across a list of structured proof certificates. */
export function xaoPcertListCollectRules(pcs: unknown, lawsAcc: unknown, stepsAcc: unknown): unknown {
  if ((pcs === null)) {
    return [lawsAcc, stepsAcc];
  } else {
    const [l1, s1] = xaoPcertCollectRules(head(pcs), lawsAcc, stepsAcc);
    return xaoPcertListCollectRules(tail(pcs), l1, s1);
  }
}

/** Collect used law and step names from per-binding proof certificates. */
export function xaoBcertsCollectRules(bcerts: unknown, lawsAcc: unknown, stepsAcc: unknown): unknown {
  if ((bcerts === null)) {
    return [lawsAcc, stepsAcc];
  } else {
    const bc = head(bcerts);
    if ((bc === null)) {
      return xaoBcertsCollectRules(tail(bcerts), lawsAcc, stepsAcc);
    } else {
      const [l1, s1] = xaoPcertCollectRules(al_at(bc, 3n), lawsAcc, stepsAcc);
      return xaoBcertsCollectRules(tail(bcerts), l1, s1);
    }
  }
}

/** Recursively traverse a structured proof certificate (steps, let, let*, app, opaque) to list used rules. */
export function xaoPcertCollectRules(pc: unknown, lawsAcc: unknown, stepsAcc: unknown): unknown {
  if ((pc === null)) {
    return [lawsAcc, stepsAcc];
  } else {
    const tag = al_at(pc, 0n);
    if (al_eq(tag, sym("steps"))) {
      return xaoCollectStepsRules(al_at(pc, 1n), lawsAcc, stepsAcc);
    } else if ((al_eq(tag, sym("let*")) || al_eq(tag, sym("let")))) {
      const [l1, s1] = xaoBcertsCollectRules(al_at(pc, 1n), lawsAcc, stepsAcc);
      return xaoPcertCollectRules(al_at(pc, 2n), l1, s1);
    } else if (al_eq(tag, sym("app"))) {
      const [l1, s1] = xaoPcertListCollectRules(al_at(pc, 4n), lawsAcc, stepsAcc);
      return xaoCollectStepsRules(al_at(pc, 5n), l1, s1);
    } else if (al_eq(tag, sym("opaque"))) {
      return xaoPcertListCollectRules(al_at(pc, 1n), lawsAcc, stepsAcc);
    } else {
      return [lawsAcc, stepsAcc];
    }
  }
}

/** Aggregate all law and step names used across every certified defun record for the Lean 4 manifest. */
export function xaoCollectCrecsRules(crecs: unknown, lawsAcc: unknown, stepsAcc: unknown): unknown {
  if ((crecs === null)) {
    return [reverse(lawsAcc), reverse(stepsAcc)];
  } else {
    const rec = head(crecs);
    const [l1, s1] = xaoPcertListCollectRules(al_at(rec, 5n), lawsAcc, stepsAcc);
    return xaoCollectCrecsRules(tail(crecs), l1, s1);
  }
}

/** Insert built-in law names into a linear lookup map. */
export function xaoBuiltinLawNamesMapLoop(laws: readonly (readonly unknown[])[], m: XaoUniqSymSet): XaoUniqSymSet {
  if ((laws === null)) {
    return m;
  } else {
    return xaoBuiltinLawNamesMapLoop(tail(laws), mapPut(m, xaoLawName(head(laws)), true));
  }
}

/** Build the membership map of kernel-certified built-in law names. */
export function xaoBuiltinLawNamesMap(): XaoSymSet {
  return xaoBuiltinLawNamesMapLoop(xaoBuiltinLaws(), new Map());
}

/** Map each Alien operator supported by AlienOptRules to its arity and Lean 4 evaluator function name. */
export function xaoCertOpInfo(op: unknown): unknown {
  switch (op) {
    case sym("+"):
    {
      return cons(2n, "evalAdd");
    }
    case sym("-"):
    {
      return cons(2n, "evalSub");
    }
    case sym("*"):
    {
      return cons(2n, "evalMul");
    }
    case sym("fx+"):
    {
      return cons(2n, "evalFxAdd");
    }
    case sym("fx-"):
    {
      return cons(2n, "evalFxSub");
    }
    case sym("fx*"):
    {
      return cons(2n, "evalFxMul");
    }
    case sym("fxand"):
    {
      return cons(2n, "evalFxAnd");
    }
    case sym("fxor"):
    {
      return cons(2n, "evalFxOr");
    }
    case sym("fxxor"):
    {
      return cons(2n, "evalFxXor");
    }
    case sym("fxshl"):
    {
      return cons(2n, "evalFxShl");
    }
    case sym("fxshr"):
    {
      return cons(2n, "evalFxShr");
    }
    case sym("fx<"):
    {
      return cons(2n, "evalFxLt");
    }
    case sym("fx>"):
    {
      return cons(2n, "evalFxGt");
    }
    case sym("fx<="):
    {
      return cons(2n, "evalFxLe");
    }
    case sym("fx>="):
    {
      return cons(2n, "evalFxGe");
    }
    case sym("fx="):
    {
      return cons(2n, "evalFxEq");
    }
    case sym("<"):
    {
      return cons(2n, "evalLt");
    }
    case sym(">"):
    {
      return cons(2n, "evalGt");
    }
    case sym("<="):
    {
      return cons(2n, "evalLe");
    }
    case sym(">="):
    {
      return cons(2n, "evalGe");
    }
    case sym("="):
    {
      return cons(2n, "evalNumEq");
    }
    case sym("equal"):
    {
      return cons(2n, "evalEqual");
    }
    case sym("not"):
    {
      return cons(1n, "evalNot");
    }
    case sym("null"):
    {
      return cons(1n, "evalNull");
    }
    case sym("pairp"):
    {
      return cons(1n, "evalPairp");
    }
    case sym("numberp"):
    {
      return cons(1n, "evalNumberp");
    }
    case sym("car"):
    {
      return cons(1n, "evalCar");
    }
    case sym("cdr"):
    {
      return cons(1n, "evalCdr");
    }
    case sym("reverse"):
    {
      return cons(1n, "evalReverse");
    }
    case sym("cons"):
    {
      return cons(2n, "evalCons");
    }
    case sym("append"):
    {
      return cons(2n, "evalAppend");
    }
    case sym("and"):
    {
      return cons(2n, "evalAnd");
    }
    case sym("or"):
    {
      return cons(2n, "evalOr");
    }
    case sym("if"):
    {
      return cons(3n, "evalIf");
    }
    default:
    {
      return null;
    }
  }
}

/** Verify that every argument expression lies within the Lean 4 certificateable fragment. */
export function xaoCertExprListOkP(args: unknown, vmap: unknown, shadow: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoCertExprOkP(head(args), vmap, shadow))) {
    return xaoCertExprListOkP(tail(args), vmap, shadow);
  } else {
    return null;
  }
}

/** Validate let/let* bindings for Lean 4 certificate emission while updating bound-variable and shadow maps. */
export function xaoCertLetBindsOkP(binds: unknown, vmap: unknown, shadow: unknown, seqP: unknown, vmapOut: unknown, shadowOut: unknown): unknown {
  if ((binds === null)) {
    return [true, vmapOut, shadowOut];
  } else {
    const b = head(binds);
    if ((!(pairp(b) && al_truthy(xaoListLenEq(b, 2n))))) {
      return [null, vmapOut, shadowOut];
    } else {
      const vs = xaoBindVarSym(b);
      if (((vs === null) ||
        al_eq(vs, sym("__xa_nil_sym")) ||
        (!(al_truthy(xaoCertExprOkP(head(tail(b)), vmap, shadow)))))) {
        return [null, vmapOut, shadowOut];
      } else {
        const vm1 = mapPut(vmapOut, vs, true);
        const sh1 = mapPut(shadowOut, vs, true);
        if (al_truthy(seqP)) {
          return xaoCertLetBindsOkP(tail(binds), vm1, sh1, true, vm1, sh1);
        } else {
          return xaoCertLetBindsOkP(tail(binds), vmap, shadow, null, vm1, sh1);
        }
      }
    }
  }
}

/** Check whether an expression can be faithfully translated into AlienOptRules Lean 4 terms. */
export function xaoCertExprOkP(expr: unknown, vmap: unknown, shadow: unknown): unknown {
  if ((expr === null)) {
    return al_bool((!shadow.has(sym("__xa_nil_sym"))));
  } else if (al_eq(expr, true)) {
    return al_bool((!shadow.has(true)));
  } else if (al_truthy(xaoIntLitP(expr))) {
    return true;
  } else if (symbolp(expr)) {
    return al_bool(vmap.has(expr));
  } else if ((!(pairp(expr) && al_truthy(xaoProperListP(expr)) && symbolp(head(expr))))) {
    return null;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*"))) &&
      al_truthy(xaoListLenEq(expr, 3n)) &&
      al_truthy(xaoProperListP(head(tail(expr)))))) {
      const [ok, vm2, sh2] = xaoCertLetBindsOkP(head(tail(expr)), vmap, shadow, al_eq(hd, sym("let*")), vmap, shadow);
      return (al_truthy(ok) ? xaoCertExprOkP(nth(2n, expr), vm2, sh2) : null);
    } else if (shadow.has(hd)) {
      return null;
    } else if (al_eq(hd, sym("list"))) {
      return xaoCertExprListOkP(args, vmap, shadow);
    } else {
      const info = xaoCertOpInfo(hd);
      return (
        (!(info === null))
          ? (al_truthy(xaoListLenEq(args, head(info))) ? xaoCertExprListOkP(args, vmap, shadow) : null)
          : null
      );
    }
  }
}

/** Verify that every step in a proof chain uses only built-in/const-fold rules and certificateable terms. */
export function xaoCertStepsOkP(steps: unknown, vmap: unknown, shadow: unknown, bmap: unknown): unknown {
  if ((steps === null)) {
    return true;
  } else {
    const st = head(steps);
    const sfrom = nth(0n, st);
    const sto = nth(1n, st);
    const srule = nth(2n, st);
    if (((al_eq(srule, sym("const-fold")) || bmap.has(srule)) &&
      al_truthy(xaoCertExprOkP(sfrom, vmap, shadow)) &&
      al_truthy(xaoCertExprOkP(sto, vmap, shadow)))) {
      return xaoCertStepsOkP(tail(steps), vmap, shadow, bmap);
    } else {
      return null;
    }
  }
}

/** Verify per-argument proof certificates for a bottom-up optimized operator application. */
export function xaoCertArgPcertsOkP(origs: unknown, opts: unknown, pcs: unknown, vmap: unknown, shadow: unknown, bmap: unknown): unknown {
  if (((origs === null) && (opts === null) && (pcs === null))) {
    return true;
  } else if (((origs === null) || (opts === null) || (pcs === null))) {
    return null;
  } else {
    if (al_truthy(xaoCertPcertOkP(head(origs), head(opts), head(pcs), vmap, shadow, bmap))) {
      return xaoCertArgPcertsOkP(tail(origs), tail(opts), tail(pcs), vmap, shadow, bmap);
    } else {
      return null;
    }
  }
}

/** Verify binding RHS proof certificates for a let or let* form before Lean 4 emission. */
export function xaoCertBcertsOkP(bcerts: unknown, vmap: unknown, shadow: unknown, seqP: unknown, vmapOut: unknown, shadowOut: unknown, bmap: unknown): unknown {
  if ((bcerts === null)) {
    return [true, vmapOut, shadowOut];
  } else {
    const bc = head(bcerts);
    if ((bc === null)) {
      return [null, vmapOut, shadowOut];
    } else {
      const vs = al_at(bc, 0n);
      const ro = al_at(bc, 1n);
      const rn = al_at(bc, 2n);
      const rp = al_at(bc, 3n);
      if (((vs === null) ||
        al_eq(vs, sym("__xa_nil_sym")) ||
        (!(al_truthy(xaoCertPcertOkP(ro, rn, rp, vmap, shadow, bmap)))))) {
        return [null, vmapOut, shadowOut];
      } else {
        const vm1 = mapPut(vmapOut, vs, true);
        const sh1 = mapPut(shadowOut, vs, true);
        if (al_truthy(seqP)) {
          return xaoCertBcertsOkP(tail(bcerts), vm1, sh1, true, vm1, sh1, bmap);
        } else {
          return xaoCertBcertsOkP(tail(bcerts), vmap, shadow, null, vm1, sh1, bmap);
        }
      }
    }
  }
}

/** Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof. */
export function xaoCertPcertOkP(orig: unknown, opt: unknown, pcert: unknown, vmap: unknown, shadow: unknown, bmap: unknown): unknown {
  if ((pcert === null)) {
    return (al_equal(orig, opt) ? xaoCertExprOkP(orig, vmap, shadow) : null);
  } else {
    const tag = al_at(pcert, 0n);
    if (al_eq(tag, sym("steps"))) {
      return (
        al_truthy(xaoCertExprOkP(orig, vmap, shadow))
          ? (
            al_truthy(xaoCertExprOkP(opt, vmap, shadow))
              ? xaoCertStepsOkP(al_at(pcert, 1n), vmap, shadow, bmap)
              : null
          )
          : null
      );
    } else if ((al_eq(tag, sym("let*")) || al_eq(tag, sym("let")))) {
      return (
        pairp(orig)
          ? (
            pairp(opt)
              ? (
                al_truthy(xaoListLenEq(orig, 3n))
                  ? (
                    al_truthy(xaoListLenEq(opt, 3n))
                      ? (() => {
                        const [ok, vm2, sh2] = xaoCertBcertsOkP(al_at(pcert, 1n), vmap, shadow, al_eq(tag, sym("let*")), vmap, shadow, bmap);
                        return (
                          al_truthy(ok)
                            ? xaoCertPcertOkP(nth(2n, orig), nth(2n, opt), al_at(pcert, 2n), vm2, sh2, bmap)
                            : null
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
    } else if (al_eq(tag, sym("app"))) {
      return (
        al_truthy(xaoCertExprOkP(orig, vmap, shadow))
          ? (
            al_truthy(xaoCertExprOkP(opt, vmap, shadow))
              ? (
                al_truthy(xaoCertArgPcertsOkP(al_at(pcert, 2n), al_at(pcert, 3n), al_at(pcert, 4n), vmap, shadow, bmap))
                  ? xaoCertStepsOkP(al_at(pcert, 5n), vmap, shadow, bmap)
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
}

/** Return true if an inferred Lean 4 semantic predicate guarantees trap-free totality. */
export function xaoPredIsTotalP(pk: unknown): unknown {
  return (
    al_eq(pk, sym("tfix")) ||
    (al_eq(pk, sym("tint")) || (al_eq(pk, sym("tlist")) || al_eq(pk, sym("total"))))
  );
}

/** Return true if an inferred Lean 4 semantic predicate guarantees an integer result when ok. */
export function xaoPredIsIntP(pk: unknown): unknown {
  return (
    al_eq(pk, sym("tfix")) ||
    (al_eq(pk, sym("tint")) || (al_eq(pk, sym("fix")) || al_eq(pk, sym("int"))))
  );
}

/** Return true if an inferred Lean 4 semantic predicate guarantees a total integer result. */
export function xaoPredIsTintP(pk: unknown): unknown {
  return (al_eq(pk, sym("tfix")) || al_eq(pk, sym("tint")));
}

/** Return true if an inferred Lean 4 semantic predicate guarantees a 61-bit fixnum result when ok. */
export function xaoPredIsFixP(pk: unknown): unknown {
  return (al_eq(pk, sym("tfix")) || al_eq(pk, sym("fix")));
}

/** Return true if an inferred Lean 4 semantic predicate guarantees a list result when ok. */
export function xaoPredIsListP(pk: unknown): unknown {
  return (al_eq(pk, sym("tlist")) || al_eq(pk, sym("list")));
}

/** Join two branch predicates across an if-expression, preserving totality only when condition and both branches are total. */
export function xaoPredJoin(p1: unknown, p2: unknown, cTotal: unknown): unknown {
  if ((al_truthy(cTotal) && al_eq(p1, sym("tfix")) && al_eq(p2, sym("tfix")))) {
    return sym("tfix");
  } else if ((al_truthy(xaoPredIsFixP(p1)) && al_truthy(xaoPredIsFixP(p2)))) {
    return sym("fix");
  } else if ((al_truthy(cTotal) && al_truthy(xaoPredIsTintP(p1)) && al_truthy(xaoPredIsTintP(p2)))) {
    return sym("tint");
  } else if ((al_truthy(xaoPredIsIntP(p1)) && al_truthy(xaoPredIsIntP(p2)))) {
    return sym("int");
  } else if ((al_truthy(cTotal) && al_eq(p1, sym("tlist")) && al_eq(p2, sym("tlist")))) {
    return sym("tlist");
  } else if ((al_truthy(xaoPredIsListP(p1)) && al_truthy(xaoPredIsListP(p2)))) {
    return sym("list");
  } else if ((al_truthy(cTotal) && al_truthy(xaoPredIsTotalP(p1)) && al_truthy(xaoPredIsTotalP(p2)))) {
    return sym("total");
  } else {
    return null;
  }
}

/** Check that every argument expression infers a total Lean 4 semantic predicate. */
export function xaoCertAllTotalP(args: unknown, pmap: unknown, shadow: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaoPredIsTotalP(xaoCertInferPred(head(args), pmap, shadow)))) {
    return xaoCertAllTotalP(tail(args), pmap, shadow);
  } else {
    return null;
  }
}

/** Infer the strongest AlienOptRules result predicate (tfix/fix/tint/int/tlist/list/total) for let-binding proof hygiene. */
export function xaoCertInferPred(expr: unknown, pmap: XaoSymAnyMap, shadow: XaoShadowSet): unknown {
  if ((expr === null)) {
    if (shadow.has(sym("__xa_nil_sym"))) {
      return null;
    } else {
      return sym("tlist");
    }
  } else if (al_eq(expr, true)) {
    if (shadow.has(true)) {
      return null;
    } else {
      return sym("total");
    }
  } else if (al_truthy(xaoIntLitP(expr))) {
    if (al_truthy(xaoFixnumFits(expr))) {
      return sym("tfix");
    } else {
      return sym("tint");
    }
  } else if (symbolp(expr)) {
    return al_map_get_or(pmap, expr, null);
  } else if ((!(pairp(expr) && al_truthy(xaoProperListP(expr)) && symbolp(head(expr))))) {
    return null;
  } else {
    const op = head(expr);
    const args = tail(expr);
    if (shadow.has(op)) {
      return null;
    } else if (al_truthy(xaoFixOpP(op))) {
      if (al_truthy(xaoListLenEq(args, 2n))) {
        if ((al_eq(xaoCertInferPred(nth(0n, args), pmap, shadow), sym("tfix")) &&
          al_eq(xaoCertInferPred(nth(1n, args), pmap, shadow), sym("tfix")))) {
          return sym("tfix");
        } else {
          return sym("fix");
        }
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("+")) || al_eq(op, sym("-")) || al_eq(op, sym("*")))) {
      if (al_truthy(xaoListLenEq(args, 2n))) {
        if ((al_truthy(xaoPredIsTintP(xaoCertInferPred(nth(0n, args), pmap, shadow))) &&
          al_truthy(xaoPredIsTintP(xaoCertInferPred(nth(1n, args), pmap, shadow))))) {
          return sym("tint");
        } else {
          return sym("int");
        }
      } else {
        return null;
      }
    } else if (al_eq(op, sym("list"))) {
      if (al_truthy(xaoCertAllTotalP(args, pmap, shadow))) {
        return sym("tlist");
      } else {
        return sym("list");
      }
    } else if ((al_eq(op, sym("cons")) && al_truthy(xaoListLenEq(args, 2n)))) {
      const pa = xaoCertInferPred(nth(0n, args), pmap, shadow);
      const pd = xaoCertInferPred(nth(1n, args), pmap, shadow);
      if ((al_truthy(xaoPredIsTotalP(pa)) && al_eq(pd, sym("tlist")))) {
        return sym("tlist");
      } else if (al_truthy(xaoPredIsListP(pd))) {
        return sym("list");
      } else if ((al_truthy(xaoPredIsTotalP(pa)) && al_truthy(xaoPredIsTotalP(pd)))) {
        return sym("total");
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("reverse")) && al_truthy(xaoListLenEq(args, 1n)))) {
      if (al_truthy(xaoPredIsTotalP(xaoCertInferPred(nth(0n, args), pmap, shadow)))) {
        return sym("tlist");
      } else {
        return sym("list");
      }
    } else if ((al_eq(op, sym("append")) && al_truthy(xaoListLenEq(args, 2n)))) {
      const pa = xaoCertInferPred(nth(0n, args), pmap, shadow);
      const pb = xaoCertInferPred(nth(1n, args), pmap, shadow);
      if ((al_truthy(xaoPredIsTotalP(pa)) && al_eq(pb, sym("tlist")))) {
        return sym("tlist");
      } else if (al_truthy(xaoPredIsListP(pb))) {
        return sym("list");
      } else if ((al_truthy(xaoPredIsTotalP(pa)) && al_truthy(xaoPredIsTotalP(pb)))) {
        return sym("total");
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("if")) && al_truthy(xaoListLenEq(args, 3n)))) {
      return xaoPredJoin(xaoCertInferPred(nth(1n, args), pmap, shadow), xaoCertInferPred(nth(2n, args), pmap, shadow), xaoPredIsTotalP(xaoCertInferPred(nth(0n, args), pmap, shadow)));
    } else if (((al_eq(op, sym("not")) ||
        al_eq(op, sym("null")) ||
        al_eq(op, sym("pairp")) ||
        al_eq(op, sym("numberp"))) &&
      al_truthy(xaoListLenEq(args, 1n)))) {
      if (al_truthy(xaoPredIsTotalP(xaoCertInferPred(nth(0n, args), pmap, shadow)))) {
        return sym("total");
      } else {
        return null;
      }
    } else if (((al_eq(op, sym("and")) || al_eq(op, sym("or")) || al_eq(op, sym("equal"))) &&
      al_truthy(xaoListLenEq(args, 2n)))) {
      if ((al_truthy(xaoPredIsTotalP(xaoCertInferPred(nth(0n, args), pmap, shadow))) &&
        al_truthy(xaoPredIsTotalP(xaoCertInferPred(nth(1n, args), pmap, shadow))))) {
        return sym("total");
      } else {
        return null;
      }
    } else if ((al_truthy(xaoTotalCmpFixOpP(op)) && al_truthy(xaoListLenEq(args, 2n)))) {
      if ((al_eq(xaoCertInferPred(nth(0n, args), pmap, shadow), sym("tfix")) &&
        al_eq(xaoCertInferPred(nth(1n, args), pmap, shadow), sym("tfix")))) {
        return sym("total");
      } else {
        return null;
      }
    } else if ((al_truthy(xaoTotalCmpIntOpP(op)) && al_truthy(xaoListLenEq(args, 2n)))) {
      if ((al_truthy(xaoPredIsTintP(xaoCertInferPred(nth(0n, args), pmap, shadow))) &&
        al_truthy(xaoPredIsTintP(xaoCertInferPred(nth(1n, args), pmap, shadow))))) {
        return sym("total");
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Map an internal semantic predicate tag to its Lean 4 predicate name in AlienOptRules. */
export function xaoCertPredLeanName(pk: unknown): unknown {
  switch (pk) {
    case sym("tfix"):
    {
      return "isTotalFixRes";
    }
    case sym("fix"):
    {
      return "isFixRes";
    }
    case sym("tint"):
    {
      return "isTotalIntRes";
    }
    case sym("int"):
    {
      return "isIntRes";
    }
    case sym("tlist"):
    {
      return "isTotalListRes";
    }
    case sym("list"):
    {
      return "isListRes";
    }
    case sym("total"):
    {
      return "isTotalRes";
    }
    default:
    {
      return null;
    }
  }
}

/** Emit Lean 4 AlienOptRules evaluation terms for a list of call arguments. */
export function xaoEmitCertArgs(args: readonly unknown[], vmap: XaoSymStrMap, ctr: bigint, acc: XaoStrList): [XaoStrList, bigint] {
  if ((args === null)) {
    return [reverse(acc), ctr];
  } else {
    const [s, c1] = xaoEmitCertExpr(head(args), vmap, ctr);
    return xaoEmitCertArgs(tail(args), vmap, c1, cons(s, acc));
  }
}

/** Emit nested evalCons / (.ok .nil) Lean 4 terms for a (list ...) expression. */
export function xaoEmitCertListElems(elems: readonly unknown[], vmap: XaoSymStrMap, ctr: bigint): [string, bigint] {
  if ((elems === null)) {
    return ["(.ok .nil)", ctr];
  } else {
    const [sh, c1] = xaoEmitCertExpr(head(elems), vmap, ctr);
    const [st, c2] = xaoEmitCertListElems(tail(elems), vmap, c1);
    return [("(evalCons " + sh + " " + st + ")"), c2];
  }
}

/** Emit nested evalLet Lean 4 terms for sequential let* bindings with fresh _lv_ binders. */
export function xaoEmitCertLetstar(binds: readonly unknown[], body: unknown, vmap: XaoSymStrMap, ctr: bigint): [string, bigint] {
  if ((binds === null)) {
    return xaoEmitCertExpr(body, vmap, ctr);
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    const lid = ("_lv_" + String(ctr));
    const [rs, c1] = xaoEmitCertExpr(head(tail(b)), vmap, al_wrap((ctr + 1n)));
    const [bs, c2] = xaoEmitCertLetstar(tail(binds), body, mapPut(vmap, vs, ("(.ok " + lid + ")")), c1);
    return [("(evalLet " + rs + " (fun " + lid + " => " + bs + "))"), c2];
  }
}

/** Emit nested evalLet Lean 4 terms for parallel let bindings evaluating all RHSes in the outer env. */
export function xaoEmitCertLet(binds: readonly unknown[], body: unknown, evalVmap: XaoSymStrMap, bodyVmap: XaoSymStrMap, ctr: bigint): [string, bigint] {
  if ((binds === null)) {
    return xaoEmitCertExpr(body, bodyVmap, ctr);
  } else {
    const b = head(binds);
    const vs = xaoBindVarSym(b);
    const lid = ("_lv_" + String(ctr));
    const [rs, c1] = xaoEmitCertExpr(head(tail(b)), evalVmap, al_wrap((ctr + 1n)));
    const [bs, c2] = xaoEmitCertLet(tail(binds), body, evalVmap, mapPut(bodyVmap, vs, ("(.ok " + lid + ")")), c1);
    return [("(evalLet " + rs + " (fun " + lid + " => " + bs + "))"), c2];
  }
}

/** Translate a certificateable Alien expression into its AlienOptRules Lean 4 evaluation term. */
export function xaoEmitCertExpr(expr: unknown, vmap: XaoSymStrMap, ctr: bigint): [string, bigint] {
  if ((expr === null)) {
    return ["(.ok .nil)", ctr];
  } else if (al_eq(expr, true)) {
    return ["(.ok .tVal)", ctr];
  } else if (al_truthy(xaoIntLitP(expr))) {
    if (al_truthy(xaoFixnumFits(expr))) {
      return [("(.ok (ofFix " + xaoLeanInt(expr) + "))"), ctr];
    } else {
      return [("(.ok (ofInt " + xaoLeanInt(expr) + "))"), ctr];
    }
  } else if (symbolp(expr)) {
    return [vmap.get(expr), ctr];
  } else if (pairp(expr)) {
    const hd = head(expr);
    const args = tail(expr);
    if (al_eq(hd, sym("let*"))) {
      return xaoEmitCertLetstar(head(args), head(tail(args)), vmap, ctr);
    } else if (al_eq(hd, sym("let"))) {
      return xaoEmitCertLet(head(args), head(tail(args)), vmap, vmap, ctr);
    } else if (al_eq(hd, sym("list"))) {
      return xaoEmitCertListElems(args, vmap, ctr);
    } else {
      const info = xaoCertOpInfo(hd);
      const [astrs, c1] = xaoEmitCertArgs(args, vmap, ctr, null);
      return [("(" + tail(info) + " " + xaoJoin(astrs, " ") + ")"), c1];
    }
  } else {
    return ["(.ok .nil)", ctr];
  }
}

/** Emit the Lean 4 tactic proving one root rewrite step (decide for const-fold, or apply law_*_sound). */
export function xaoEmitCertRootStep(srule: string, sdir: string, lawMap: XaoLawMap): string {
  if (al_eq(srule, sym("const-fold"))) {
    return "decide";
  } else {
    const law = lawMap.get(srule);
    const thm = ("law_" + xaoLeanLawIdent(srule) + "_sound");
    const reqs = (al_eq(sdir, sym("bwd")) ? xaoLawBwdReqs(law) : xaoLawFwdReqs(law));
    const pfx = (al_eq(sdir, sym("bwd")) ? "symm; apply " : "apply ");
    if ((reqs === null)) {
      return (pfx + thm);
    } else {
      return (pfx + thm + " <;> opt_guard");
    }
  }
}

/** Return the 0-based index of the first differing element between two lists, or -1 if identical. */
export function xaoFindDiffIdxLoop<A>(xs: readonly A[], ys: readonly A[], idx: bigint): bigint {
  if (((xs === null) || (ys === null))) {
    return -1n;
  } else if (al_equal(head(xs), head(ys))) {
    return xaoFindDiffIdxLoop(tail(xs), tail(ys), al_wrap((idx + 1n)));
  } else {
    return idx;
  }
}

/** Emit Lean 4 call arguments with a single argument slot replaced by a congruence hole variable. */
export function xaoEmitCertArgsWithHole(args: unknown, idx: unknown, cur: unknown, holeStr: unknown, vmap: unknown, ctr: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return [reverse(acc), ctr];
  } else if ((cur === idx)) {
    return xaoEmitCertArgsWithHole(tail(args), idx, al_wrap((cur + 1n)), holeStr, vmap, ctr, cons(holeStr, acc));
  } else {
    const [s, c1] = xaoEmitCertExpr(head(args), vmap, ctr);
    return xaoEmitCertArgsWithHole(tail(args), idx, al_wrap((cur + 1n)), holeStr, vmap, c1, cons(s, acc));
  }
}

/** Emit nested evalCons Lean 4 terms with one list element replaced by a congruence hole variable. */
export function xaoEmitCertListWithHole(args: unknown, idx: unknown, cur: unknown, holeStr: unknown, vmap: unknown, ctr: unknown): unknown {
  if ((args === null)) {
    return ["(.ok .nil)", ctr];
  } else if ((cur === idx)) {
    const [st, c1] = xaoEmitCertListWithHole(tail(args), idx, al_wrap((cur + 1n)), holeStr, vmap, ctr);
    return [("(evalCons " + holeStr + " " + st + ")"), c1];
  } else {
    const [sh, c1] = xaoEmitCertExpr(head(args), vmap, ctr);
    const [st, c2] = xaoEmitCertListWithHole(tail(args), idx, al_wrap((cur + 1n)), holeStr, vmap, c1);
    return [("(evalCons " + sh + " " + st + ")"), c2];
  }
}

/** Emit the single-hole Lean 4 context lambda body for congrArg congruence lifting. */
export function xaoEmitCertCtxHole(op: unknown, args: unknown, idx: unknown, vmap: unknown, ctr: unknown): unknown {
  if (al_eq(op, sym("list"))) {
    return xaoEmitCertListWithHole(args, idx, 0n, "_xa_hole", vmap, ctr);
  } else {
    const info = xaoCertOpInfo(op);
    const [astrs, c1] = xaoEmitCertArgsWithHole(args, idx, 0n, "_xa_hole", vmap, ctr, null);
    return [("(" + tail(info) + " " + xaoJoin(astrs, " ") + ")"), c1];
  }
}

/** Emit a Lean 4 tactic proof for one equational rewrite step, wrapping nested edits in congrArg. */
export function xaoEmitCertOneStep(sfrom: unknown, sto: unknown, srule: unknown, sdir: unknown, vmap: unknown, shadow: unknown, intVars: unknown, lawMap: unknown, ctr: unknown): unknown {
  if (al_equal(sfrom, sto)) {
    return ["rfl", ctr];
  } else if (al_truthy(xaoVerifyRootStep(sfrom, sto, srule, sdir, lawMap, null, shadow, intVars))) {
    return [xaoEmitCertRootStep(srule, sdir, lawMap), ctr];
  } else if ((!(pairp(sfrom) && pairp(sto)))) {
    return ["rfl", ctr];
  } else {
    const op = head(sfrom);
    const a1 = tail(sfrom);
    const a2 = tail(sto);
    const didx = xaoFindDiffIdxLoop(a1, a2, 0n);
    if ((didx < 0n)) {
      return ["rfl", ctr];
    } else {
      const [ctxS, c1] = xaoEmitCertCtxHole(op, a1, didx, vmap, ctr);
      const [subT, c2] = xaoEmitCertOneStep(nth(didx, a1), nth(didx, a2), srule, sdir, vmap, shadow, intVars, lawMap, c1);
      return [("exact congrArg (fun _xa_hole => " + ctxS + ") (by " + subT + ")"), c2];
    }
  }
}

/** Chain multiple Lean 4 rewrite step proofs via explicit Eq.trans intermediate terms. */
export function xaoEmitCertStepChain(steps: unknown, vmap: unknown, shadow: unknown, intVars: unknown, lawMap: unknown, ctr: unknown): unknown {
  if ((steps === null)) {
    return ["rfl", ctr];
  } else if ((tail(steps) === null)) {
    const st = head(steps);
    return xaoEmitCertOneStep(nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), vmap, shadow, intVars, lawMap, ctr);
  } else {
    const st = head(steps);
    const [midS, c1] = xaoEmitCertExpr(nth(1n, st), vmap, ctr);
    const [t1, c2] = xaoEmitCertOneStep(nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), vmap, shadow, intVars, lawMap, c1);
    const [trest, c3] = xaoEmitCertStepChain(tail(steps), vmap, shadow, intVars, lawMap, c2);
    return [("exact Eq.trans (b := " + midS + ") (by " + t1 + ") (by " + trest + ")"), c3];
  }
}

/** Replace the nth element of a list (used to step arguments one by one during app congruence proof emission). */
export function xaoReplaceNthLoop<A>(xs: readonly A[], idx: bigint, val: A, cur: bigint, acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaoReplaceNthLoop(tail(xs), idx, val, al_wrap((cur + 1n)), cons(((cur === idx) ? val : head(xs)), acc));
  }
}

/** Emit sequential congrArg + Eq.trans proofs for optimized call arguments followed by outer e-graph steps. */
export function xaoEmitCertAppArgs(op: unknown, curArgs: unknown, argOpts: unknown, argPcs: unknown, idx: unknown, vmap: unknown, pmap: unknown, shadow: unknown, intVars: unknown, lawMap: unknown, outerSteps: unknown, ctr: unknown): unknown {
  if ((argPcs === null)) {
    if ((outerSteps === null)) {
      return ["rfl", ctr];
    } else {
      return xaoEmitCertStepChain(outerSteps, vmap, shadow, intVars, lawMap, ctr);
    }
  } else {
    const aOld = nth(idx, curArgs);
    const aNew = head(argOpts);
    const apc = head(argPcs);
    if (al_equal(aOld, aNew)) {
      return xaoEmitCertAppArgs(op, curArgs, tail(argOpts), tail(argPcs), al_wrap((idx + 1n)), vmap, pmap, shadow, intVars, lawMap, outerSteps, ctr);
    } else {
      const nextArgs = xaoReplaceNthLoop(curArgs, idx, aNew, 0n, null);
      const [ctxS, c1] = xaoEmitCertCtxHole(op, curArgs, idx, vmap, ctr);
      const [subT, c2] = xaoEmitCertProof(aOld, aNew, apc, vmap, pmap, shadow, intVars, lawMap, c1);
      const stepT = ("exact congrArg (fun _xa_hole => " + ctxS + ") (by " + subT + ")");
      const [restT, c3] = xaoEmitCertAppArgs(op, nextArgs, tail(argOpts), tail(argPcs), al_wrap((idx + 1n)), vmap, pmap, shadow, intVars, lawMap, outerSteps, c2);
      if (al_equal(restT, "rfl")) {
        return [stepT, c3];
      } else {
        const [midS, c4] = xaoEmitCertExpr(cons(op, nextArgs), vmap, c3);
        return [("exact Eq.trans (b := " + midS + ") (by " + stepT + ") (by " + restT + ")"), c4];
      }
    }
  }
}

/** Promote a binding RHS predicate to its total counterpart inside evalLet_congr_pred once evaluation succeeds. */
export function xaoCertPromoteLetPred(pk: unknown): unknown {
  switch (pk) {
    case sym("tfix"):
    {
      return sym("tfix");
    }
    case sym("fix"):
    {
      return sym("tfix");
    }
    case sym("tint"):
    {
      return sym("tint");
    }
    case sym("int"):
    {
      return sym("tint");
    }
    case sym("tlist"):
    {
      return sym("tlist");
    }
    case sym("list"):
    {
      return sym("tlist");
    }
    default:
    {
      return sym("total");
    }
  }
}

/** Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression. */
export function xaoEmitCertLetstarProof(bcerts: unknown, origBody: unknown, optBody: unknown, bodyPc: unknown, vmap: unknown, pmap: unknown, shadow: unknown, intVars: unknown, lawMap: unknown, ctr: unknown): unknown {
  if ((bcerts === null)) {
    return xaoEmitCertProof(origBody, optBody, bodyPc, vmap, pmap, shadow, intVars, lawMap, ctr);
  } else {
    const bc = head(bcerts);
    const vs = al_at(bc, 0n);
    const ro = al_at(bc, 1n);
    const rn = al_at(bc, 2n);
    const rp = al_at(bc, 3n);
    const lid = ("_lv_" + String(ctr));
    const hid = ("_hlv_" + String(ctr));
    const [rhsT, c1] = xaoEmitCertProof(ro, rn, rp, vmap, pmap, shadow, intVars, lawMap, al_wrap((ctr + 1n)));
    const pk = xaoCertInferPred(rn, pmap, shadow);
    const pname = xaoCertPredLeanName(pk);
    const vm1 = mapPut(vmap, vs, ("(.ok " + lid + ")"));
    const pm1 = mapPut(pmap, vs, xaoCertPromoteLetPred(pk));
    const sh1 = mapPut(shadow, vs, true);
    const iv1 = xaoBindUpdateIntvars([vs, rn], shadow, intVars);
    const [restT, c2] = xaoEmitCertLetstarProof(tail(bcerts), origBody, optBody, bodyPc, vm1, pm1, sh1, iv1, lawMap, c1);
    if ((!(pname === null))) {
      return [("exact evalLet_congr_pred (P := " + pname + ") (by " + rhsT + ") (by opt_guard) (fun " + lid + " " + hid + " => by " + restT + ")"), c2];
    } else {
      return [("exact evalLet_congr (by " + rhsT + ") (fun " + lid + " => by " + restT + ")"), c2];
    }
  }
}

/** Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression. */
export function xaoEmitCertLetProof(bcerts: unknown, origBody: unknown, optBody: unknown, bodyPc: unknown, evalVm: unknown, evalPm: unknown, evalSh: unknown, evalIv: unknown, bodyVm: unknown, bodyPm: unknown, bodySh: unknown, bodyIv: unknown, lawMap: unknown, ctr: unknown): unknown {
  if ((bcerts === null)) {
    return xaoEmitCertProof(origBody, optBody, bodyPc, bodyVm, bodyPm, bodySh, bodyIv, lawMap, ctr);
  } else {
    const bc = head(bcerts);
    const vs = al_at(bc, 0n);
    const ro = al_at(bc, 1n);
    const rn = al_at(bc, 2n);
    const rp = al_at(bc, 3n);
    const lid = ("_lv_" + String(ctr));
    const hid = ("_hlv_" + String(ctr));
    const [rhsT, c1] = xaoEmitCertProof(ro, rn, rp, evalVm, evalPm, evalSh, evalIv, lawMap, al_wrap((ctr + 1n)));
    const pk = xaoCertInferPred(rn, evalPm, evalSh);
    const pname = xaoCertPredLeanName(pk);
    const bvm1 = mapPut(bodyVm, vs, ("(.ok " + lid + ")"));
    const bpm1 = mapPut(bodyPm, vs, xaoCertPromoteLetPred(pk));
    const bsh1 = mapPut(bodySh, vs, true);
    const biv1 = xaoBindUpdateIntvarsInto([vs, rn], evalSh, evalIv, bodyIv);
    const [restT, c2] = xaoEmitCertLetProof(tail(bcerts), origBody, optBody, bodyPc, evalVm, evalPm, evalSh, evalIv, bvm1, bpm1, bsh1, biv1, lawMap, c1);
    if ((!(pname === null))) {
      return [("exact evalLet_congr_pred (P := " + pname + ") (by " + rhsT + ") (by opt_guard) (fun " + lid + " " + hid + " => by " + restT + ")"), c2];
    } else {
      return [("exact evalLet_congr (by " + rhsT + ") (fun " + lid + " => by " + restT + ")"), c2];
    }
  }
}

/** Dispatch Lean 4 tactic proof generation over structured proof certificates (steps, let*, let, app). */
export function xaoEmitCertProof(orig: unknown, opt: unknown, pcert: unknown, vmap: unknown, pmap: unknown, shadow: unknown, intVars: unknown, lawMap: unknown, ctr: unknown): unknown {
  if ((al_equal(orig, opt) || (pcert === null))) {
    return ["rfl", ctr];
  } else {
    const tag = al_at(pcert, 0n);
    if (al_eq(tag, sym("steps"))) {
      return xaoEmitCertStepChain(al_at(pcert, 1n), vmap, shadow, intVars, lawMap, ctr);
    } else if (al_eq(tag, sym("let*"))) {
      return xaoEmitCertLetstarProof(al_at(pcert, 1n), nth(2n, orig), nth(2n, opt), al_at(pcert, 2n), vmap, pmap, shadow, intVars, lawMap, ctr);
    } else if (al_eq(tag, sym("let"))) {
      return xaoEmitCertLetProof(al_at(pcert, 1n), nth(2n, orig), nth(2n, opt), al_at(pcert, 2n), vmap, pmap, shadow, intVars, vmap, pmap, shadow, intVars, lawMap, ctr);
    } else if (al_eq(tag, sym("app"))) {
      return xaoEmitCertAppArgs(al_at(pcert, 1n), al_at(pcert, 2n), al_at(pcert, 3n), al_at(pcert, 4n), 0n, vmap, pmap, shadow, intVars, lawMap, al_at(pcert, 5n), ctr);
    } else {
      return ["rfl", ctr];
    }
  }
}

/** Build Lean 4 theorem parameter binders, value mappings, and initial semantic predicates for a defun. */
export function xaoBuildParamCertEnvs(params: readonly unknown[], allowBig: boolean, seenLids: XaoStrSet, binders: XaoStrList, vmap: XaoSymStrMap, pmap: XaoSymAnyMap): [boolean, XaoStrList, XaoSymStrMap, XaoSymAnyMap] {
  if ((params === null)) {
    return [true, reverse(binders), vmap, pmap];
  } else {
    const p = head(params);
    const ps = xaoParamSym(p);
    const pt = xaoParamType(p);
    if (((ps === null) || al_eq(ps, sym("__xa_nil_sym")))) {
      return [null, null, vmap, pmap];
    } else {
      const lid = ("p_" + xaoLeanIdent(ps));
      if ((seenLids.has(lid) || vmap.has(ps))) {
        return [null, null, vmap, pmap];
      } else {
        const isInt = xaoIntTypeP(pt);
        const bstr = ((al_truthy(isInt) && (allowBig === null)) ? ("(" + lid + " : BitVec 61)") : (al_truthy(isInt) ? ("(" + lid + " : Int)") : ("(" + lid + " : OptVal)")));
        const vexpr = ((al_truthy(isInt) && (allowBig === null)) ? ("(.ok (.fix " + lid + "))") : (al_truthy(isInt) ? ("(.ok (ofInt " + lid + "))") : ("(.ok " + lid + ")")));
        const pk = ((al_truthy(isInt) && (allowBig === null)) ? sym("tfix") : (al_truthy(isInt) ? sym("tint") : sym("total")));
        return xaoBuildParamCertEnvs(tail(params), allowBig, mapPut(seenLids, lid, true), cons(bstr, binders), mapPut(vmap, ps, vexpr), mapPut(pmap, ps, pk));
      }
    }
  }
}

/** Disambiguate colliding Lean 4 theorem names by appending a numeric suffix. */
export function xaoPickUniqueThmNameLoop(base: string, idx: bigint, seen: XaoStrSet): string {
  const cand = ((idx === 0n) ? base : (base + "_" + String(idx)));
  if (seen.has(cand)) {
    return xaoPickUniqueThmNameLoop(base, al_wrap((idx + 1n)), seen);
  } else {
    return cand;
  }
}

/** Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena so temporary string/proof allocations stay bounded. */
export function xaoEmitDefunCertBody(tname: string, bstr: string, eOrig: unknown, eOpt: unknown, pc: unknown, vmap: XaoSymStrMap, pmap: XaoSymAnyMap, psh: XaoShadowSet, piv: XaoSymAnyMap, lawMap: XaoLawMap): string {
  {
    // with-arena
    const [sOrig, _c1] = xaoEmitCertExpr(eOrig, vmap, 0n);
    const [sOpt, _c2] = xaoEmitCertExpr(eOpt, vmap, 0n);
    const [sProof, _c3] = xaoEmitCertProof(eOrig, eOpt, pc, vmap, pmap, psh, piv, lawMap, 0n);
    return ("theorem " + tname + bstr + " :\n" + "    " + sOrig + " =\n" + "    " + sOpt + " := by\n" + "  " + sProof + "\n" + "#print axioms " + tname + "\n\n");
  }
}

/** Emit one complete Lean 4 soundness theorem and #print axioms check for a rewritten defun. */
export function xaoEmitDefunCert(rec: readonly unknown[], lawMap: XaoLawMap, bmap: XaoSymSet, seenThms: XaoStrSet): [string, XaoStrSet] {
  const fname = al_at(rec, 0n);
  const params = al_at(rec, 1n);
  const allowBig = al_at(rec, 2n);
  const origBody = al_at(rec, 3n);
  const optBody = al_at(rec, 4n);
  const bodyCerts = al_at(rec, 5n);
  const chg = al_at(rec, 6n);
  const ok = al_at(rec, 7n);
  const psh = al_at(rec, 8n);
  const piv = al_at(rec, 9n);
  if (((chg === null) ||
    (ok === null) ||
    (!(al_truthy(xaoListLenEqFast(origBody, 1n)))) ||
    (!(al_truthy(xaoListLenEqFast(optBody, 1n)))) ||
    (!(al_truthy(xaoListLenEqFast(bodyCerts, 1n)))))) {
    return ["", seenThms];
  } else {
    const [pok, binders, vmap, pmap] = xaoBuildParamCertEnvs(params, allowBig, new Map(), null, new Map(), new Map());
    if ((pok === null)) {
      return ["", seenThms];
    } else {
      const eOrig = head(origBody);
      const eOpt = head(optBody);
      const pc = head(bodyCerts);
      if ((al_equal(eOrig, eOpt) || (!(al_truthy(xaoCertPcertOkP(eOrig, eOpt, pc, vmap, psh, bmap)))))) {
        return ["", seenThms];
      } else {
        const baseThm = ("opt_" + xaoLeanIdent(fname) + "_sound");
        const tname = xaoPickUniqueThmNameLoop(baseThm, 0n, seenThms);
        const bstr = ((binders === null) ? "" : (" " + xaoJoin(binders, " ")));
        return [xaoEmitDefunCertBody(tname, bstr, eOrig, eOpt, pc, vmap, pmap, psh, piv, lawMap), mapPut(seenThms, tname, true)];
      }
    }
  }
}

/** Emit Lean 4 soundness theorems for all certified defun records in a program. */
export function xaoEmitDefunCertsLoop(crecs: readonly (readonly unknown[])[], lawMap: XaoLawMap, bmap: XaoSymSet, seenThms: XaoStrSet, acc: XaoStrList): string {
  if ((crecs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [txt, seen2] = xaoEmitDefunCert(head(crecs), lawMap, bmap, seenThms);
    return xaoEmitDefunCertsLoop(tail(crecs), lawMap, bmap, seen2, ((al_len(txt) === 0n) ? acc : cons(txt, acc)));
  }
}

/** Format a list of strings as a Lean 4 list literal for the usedLaws / usedSteps manifest. */
export function xaoLeanStrList(xs: XaoStrList, acc: XaoStrList): string {
  if ((xs === null)) {
    return ("[" + xaoJoin(reverse(acc), ", ") + "]");
  } else {
    return xaoLeanStrList(tail(xs), cons(xaoLeanStr(head(xs)), acc));
  }
}

/** Assemble the full AlienOptCert Lean 4 certificate file with manifest decide-theorems and per-defun proofs. */
export function xaoEmitLeanProofTextCore(crecs: unknown, laws: unknown): unknown {
  const lawMap = xaoBuildLawMap(laws);
  const bmap = xaoBuiltinLawNamesMap();
  const [usedLaws, usedSteps] = xaoCollectCrecsRules(crecs, null, null);
  const initSeen = mapPut(mapPut(new Map(), "opt_cert_laws_certified", true), "opt_cert_steps_certified", true);
  const thmsTxt = xaoEmitDefunCertsLoop(crecs, lawMap, bmap, initSeen, null);
  return bytesConcat(
    [
      "-- Mechanically generated proof-carrying optimization certificate by alien-opt\n",
      "-- Kernel-checked in Lean 4 against AlienOptRules (complete proof, Init only).\n",
      "import alien_opt_rules\n",
      "open AlienOptRules\n\n",
      "namespace AlienOptCert\n\n",
      "def usedLaws : List String :=\n",
      "  ",
      xaoLeanStrList(usedLaws, null),
      "\n\n",
      "def usedSteps : List String :=\n",
      "  ",
      xaoLeanStrList(usedSteps, null),
      "\n\n",
      "theorem opt_cert_laws_certified : allLawsCertified usedLaws = true := by\n",
      "  decide\n",
      "#print axioms opt_cert_laws_certified\n\n",
      "theorem opt_cert_steps_certified : allStepsCertified usedSteps = true := by\n",
      "  decide\n",
      "#print axioms opt_cert_steps_certified\n\n",
      thmsTxt,
      "end AlienOptCert\n"
    ]
  );
}

/** Generate the complete Lean 4 optimization certificate inside a temporary allocation arena. */
export function xaoEmitLeanProofText(crecs: unknown, laws: unknown): unknown {
  return xaoEmitLeanProofTextCore(crecs, laws);
}

/** Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome. */
/** @caps !io */
export function xaoStReport(name: unknown, ok: unknown, detail: unknown): unknown {
  print(((al_truthy(ok) ? "[PASS] " : "[FAIL] ") + name + ((al_len(detail) === 0n) ? "" : (" -- " + detail))));
  return ok;
}

/** Self-test assertion verifying an expression optimizes to expected output with a verified proof. */
/** @caps !io */
export function xaoStCheckOpt(name: unknown, expr: unknown, expected: unknown, laws: unknown): unknown {
  const [opt, steps, ok] = xaoOptimizeExpr(expr, laws, 4n, 250n);
  const pass = (al_truthy(ok) ? al_equal(opt, expected) : null);
  return xaoStReport(name, pass, (formatSexp(expr) + " => " + formatSexp(opt) + " (expected " + formatSexp(expected) + ", steps=" + String(xaoProperListLen(steps)) + ", verified=" + (al_truthy(ok) ? "t" : "nil") + ")"));
}

/** Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection. */
/** @caps (!io !fs) */
export function xaoStTestCustomLaws(baseLaws: unknown, tmpDir: unknown): unknown {
  const lpath = xaoPathJoin(tmpDir, "custom-laws.aln");
  const lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" + "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" + "(law comb-zero (x) (comb x zero) x)\n");
  writeFile(lpath, lsrc);
  const lres = xaoLoadLawsFile(lpath);
  if ((head(lres) === null)) {
    return xaoStReport("custom-laws-load", null, tail(lres));
  } else {
    const merged = xaoAppendFast(baseLaws, tail(lres));
    const ok1 = xaoStCheckOpt("custom-law-dir", [sym("+"), [sym("sq"), sym("n")], [sym("sq"), sym("n")]], [sym("fxshl"), [sym("sq"), sym("n")], 1n], merged);
    const ok2 = xaoStCheckOpt("custom-law-bidi", [sym("comb"), [sym("comb"), sym("a"), sym("zero")], sym("b")], [sym("comb"), sym("a"), sym("b")], merged);
    const shRes = xaoParseLawForms([[sym("law"), sym("add-zero-r"), [sym("x")], [sym("+"), sym("x"), 0n], 999n]]);
    const cfRes = xaoParseLawForms([[sym("law"), sym("const-fold"), [sym("x")], [sym("+"), sym("x"), 0n], 999n]]);
    const ok3 = xaoStReport("custom-law-builtin-collision-rejected", (al_bool((head(shRes) === null)) && al_bool((head(cfRes) === null))), "rejected custom laws colliding with add-zero-r / const-fold");
    return (al_truthy(ok1) ? (al_truthy(ok2) ? ok3 : null) : null);
  }
}

/** Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs. */
/** @caps !io */
export function xaoStTestTampered(laws: unknown): unknown {
  const r1 = xaoVerifyRewrite([sym("+"), sym("a"), 0n], sym("b"), [[[sym("+"), sym("a"), 0n], sym("b"), sym("add-zero-r"), sym("fwd")]], laws);
  const r2 = xaoVerifyRewrite(sym("a"), [sym("+"), sym("a"), 0n], [[sym("a"), [sym("+"), sym("a"), 0n], sym("add-zero-r"), sym("bwd")]], laws);
  const r3 = xaoVerifyRewrite([sym("*"), [sym("print"), 1n], 0n], 0n, [[[sym("*"), [sym("print"), 1n], 0n], 0n, sym("mul-zero-r"), sym("fwd")]], laws);
  const r4 = xaoVerifyRewrite([sym("+"), 2n, 3n], 6n, [[[sym("+"), 2n, 3n], 6n, sym("const-fold"), sym("fwd")]], laws);
  const r5 = xaoVerifyRewrite([sym("+"), [sym("+"), sym("a"), 0n], 0n], sym("a"), [[[sym("+"), sym("a"), 0n], sym("a"), sym("add-zero-r"), sym("fwd")]], laws);
  const pass = (
    al_bool((r1 === null)) &&
    (
      al_bool((r2 === null)) &&
      (al_bool((r3 === null)) && (al_bool((r4 === null)) && al_bool((r5 === null))))
    )
  );
  return xaoStReport("tampered-proof-rejection", pass, (al_truthy(pass) ? "all 5 tampered proofs rejected" : "FAILURE: a tampered proof was accepted!"));
}

/** Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests. */
/** @caps (!fs-ro !exec) */
export function xaoResolveCompiler(): unknown {
  const ex = sysExec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], "");
  const path = nth(1n, ex);
  const sib = (
    ((head(ex) === 0n) && (al_len(path) > 0n) && (al_at(path, 0n) === 47n))
      ? xaoPathJoin(xaoDirname(path), "alien-compiler")
      : null
  );
  if (((!(sib === null)) && al_truthy(xaoExecutableP(sib)))) {
    return sib;
  } else if (al_truthy(xaoExecutableP("build/alien-compiler"))) {
    return "build/alien-compiler";
  } else {
    return null;
  }
}

/** Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity. */
/** @caps (!io !fs !exec) */
export function xaoStE2eParity(laws: unknown, tmpDir: unknown): unknown {
  const comp = xaoResolveCompiler();
  if ((comp === null)) {
    return xaoStReport("e2e-compile-parity", null, "alien-compiler binary not found");
  } else {
    const origSrcP = xaoPathJoin(tmpDir, "original.aln");
    const optSrcP = xaoPathJoin(tmpDir, "optimized.aln");
    const origBinP = xaoPathJoin(tmpDir, "original.elf");
    const optBinP = xaoPathJoin(tmpDir, "optimized.elf");
    const progTxt = ("(defun calc (a b c)\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n\n" + "(defun list-id (x y z)\n" + "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" + "(defun keep-effect (x) !io\n" + "  (progn (* (print x) 0) (fx* x 4)))\n\n" + "(defun bigint-id-run ()\n" + "  (let ((x 1152921504606846976))\n" + "    (eq x (+ x 0))))\n\n" + "(defun main () !io\n" + "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n");
    const pres = xaoParseLisp(progTxt);
    if ((head(pres) === null)) {
      return xaoStReport("e2e-compile-parity", null, tail(pres));
    } else {
      const [oforms, dcnt, rcnt, vcnt, onodes, nnodes] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
      const optTxt = formatProgram(oforms);
      writeFile(origSrcP, progTxt);
      writeFile(optSrcP, optTxt);
      const c1 = sysExec(
        [comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", origSrcP, "--out-elf", origBinP],
        ""
      );
      const c2 = sysExec(
        [comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", optSrcP, "--out-elf", optBinP],
        ""
      );
      const rc1 = nth(0n, c1);
      const rc2 = nth(0n, c2);
      if (((!(rc1 === 0n)) || (!(rc2 === 0n)))) {
        return xaoStReport("e2e-compile-parity", null, ("compile failed rc1=" + String(rc1) + " rc2=" + String(rc2)));
      } else {
        const r1 = sysExec([origBinP, "--call", "main"], "");
        const r2 = sysExec([optBinP, "--call", "main"], "");
        const big1 = sysExec([origBinP, "--call", "bigint-id-run"], "");
        const big2 = sysExec([optBinP, "--call", "bigint-id-run"], "");
        const rrc1 = nth(0n, r1);
        const rrc2 = nth(0n, r2);
        const out1 = nth(1n, r1);
        const out2 = nth(1n, r2);
        const pass = (
          al_bool((rrc1 === 0n)) &&
          (
            al_bool((rrc2 === 0n)) &&
            (
              al_equal(out1, out2) &&
              (
                al_bool((head(big1) === 0n)) &&
                (
                  al_bool((head(big2) === 0n)) &&
                  (
                    al_equal(nth(1n, big1), "nil\n") &&
                    (
                      al_equal(big1, big2) &&
                      (al_bool((rcnt === 3n)) && (al_bool((vcnt === 3n)) && al_bool((nnodes < onodes))))
                    )
                  )
                )
              )
            )
          )
        );
        return xaoStReport("e2e-compile-parity", pass, ("defuns=" + String(dcnt) + " rewritten=" + String(rcnt) + " verified=" + String(vcnt) + " nodes=" + String(onodes) + "->" + String(nnodes) + " parity=" + (al_equal(out1, out2) ? "EXACT" : "MISMATCH")));
      }
    }
  }
}

/** Self-test assertion checking whole-program AST optimization equality and 100% proof verification. */
/** @caps !io */
export function xaoStCheckProg(name: unknown, src: unknown, expectedForms: unknown, laws: unknown): unknown {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, dcnt, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const pass = (al_equal(oforms, expectedForms) && al_bool((rcnt === vcnt)));
    return xaoStReport(name, pass, (formatProgram(oforms) + " (expected " + formatProgram(expectedForms) + ")"));
  }
}

/** Self-test assertion checking whole-program optimization and print-back text formatting. */
/** @caps !io */
export function xaoStCheckText(name: unknown, src: unknown, expectedText: unknown, laws: unknown): unknown {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, dcnt, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const out = xaoFormatOut(oforms);
    const pass = (al_equal(out, expectedText) && al_bool((rcnt === vcnt)));
    return xaoStReport(name, pass, (out + " (expected " + expectedText + ")"));
  }
}

/**
 * f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
 * 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
 */
/** @caps !io */
export function xaoStTestFloatLiterals(laws: unknown): unknown {
  const f1 = xaoStCheckText("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n", laws);
  const f2 = xaoStCheckText("float-add-zero-neg0-kept", "(def f (u) (+ -0.0 0))", "(def f (u) (+ -0.0 0))\n", laws);
  const f3 = xaoStCheckText("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n", laws);
  const f4 = xaoStCheckText("float-sub-self-kept", "(def f (u) (- 1.5 1.5))", "(def f (u) (- 1.5 1.5))\n", laws);
  const f5 = xaoStCheckText("float-var-laws-kept", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))", "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n", laws);
  const f6 = xaoStCheckText("float-signed-zero-distinct", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))", "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n", laws);
  const f7 = xaoStCheckText("float-quoted-signed-zero", "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))", "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n", laws);
  const f8 = xaoStCheckText("float-if-same-and-int-fold", "(def f (c) (list (if c 1.5 1.5) (+ 2 3)))", "(def f (c) (list 1.5 5))\n", laws);
  return (
    al_truthy(f1)
      ? (
        al_truthy(f2)
          ? (
            al_truthy(f3)
              ? (
                al_truthy(f4)
                  ? (al_truthy(f5) ? (al_truthy(f6) ? (al_truthy(f7) ? f8 : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases. */
/** @caps !io */
export function xaoStTestSoundness(laws: unknown): unknown {
  return xaoAllPass(xaoStKept("unsound-not-not-kept", [sym("not"), [sym("not"), sym("x")]], laws), xaoStKept("unsound-and-x-t-kept", [sym("and"), sym("x"), true], laws), xaoStKept("unsound-or-x-nil-kept", [sym("or"), sym("x"), null], laws), xaoStKept("untyped-mul-zero-kept", [sym("*"), sym("x"), 0n], laws), xaoStKept("untyped-sub-self-kept", [sym("-"), sym("x"), sym("x")], laws), xaoStKept("untyped-add-zero-kept", [sym("+"), sym("x"), 0n], laws), xaoStKept("untyped-mul-one-kept", [sym("*"), sym("x"), 1n], laws), xaoStKept("untyped-cancel-kept", [sym("-"), [sym("+"), sym("x"), sym("y")], sym("y")], laws), xaoStKept("partial-vec-ref-if-same", [sym("if"), sym("c"), [sym("vec-ref"), sym("v"), 0n], [sym("vec-ref"), sym("v"), 0n]], laws), xaoStKept("shadow-op-let", [
    sym("let"),
    [[sym("fx*"), [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]]]],
    [sym("fx*"), sym("x"), 8n]
  ], laws), xaoStKept("shadow-rhs-op-let", [
    sym("let"),
    [[sym("fxshl"), [sym("lambda"), [sym("a"), sym("b")], 0n]]],
    [sym("fx*"), sym("x"), 8n]
  ], laws), xaoStCheckProg("def-typed-int-laws", "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (* x 0))\n(def- f2 ((x i64)) -> i64 (+ x 0))", [
    [
      sym("def"),
      sym("f1"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("requires"), [sym(">="), sym("x"), 0n]],
      0n
    ],
    [sym("def-"), sym("f2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
  ], laws), (() => {
    const [opt, _st, ok] = xaoOptimizeExpr([sym("fx*"), sym("x"), 8n], laws, 0n, 0n);
    return xaoStReport("zero-cap-cutoff-safe", (al_truthy(ok) ? al_equal(opt, [sym("fx*"), sym("x"), 8n]) : null), "cutoff preserved expr");
  })(), xaoStKept("untyped-rev-rev-kept", [sym("reverse"), [sym("reverse"), sym("x")]], laws), xaoStKept("untyped-append-nil-r-kept", [sym("append"), sym("x"), null], laws), xaoStKept("improper-list-rev-rev-kept", [sym("reverse"), [sym("reverse"), [sym("quote"), cons(1n, 2n)]]], laws), xaoStKept("improper-list-append-nil-r-kept", [sym("append"), [sym("quote"), cons(1n, 2n)], null], laws), xaoStKept("proper-list-rev-rev-keeps-copy", [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]], laws), xaoStKept("proper-list-append-keeps-copy", [sym("append"), [sym("cons"), sym("a"), null], null], laws), xaoStCheckProg("list-copy-identity", "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))", [
    [
      sym("def"),
      sym("f"),
      [sym("a"), sym("b")],
      [
        sym("let"),
        [[sym("xs"), [sym("list"), sym("a"), sym("b")]]],
        [
          sym("list"),
          [sym("eq"), sym("xs"), [sym("append"), sym("xs"), null]],
          [sym("eq"), sym("xs"), [sym("reverse"), [sym("reverse"), sym("xs")]]]
        ]
      ]
    ]
  ], laws), xaoStKept("trapping-cond-if-same-kept", [sym("if"), [sym("car"), 42n], 1n, 1n], laws), xaoStKept("trapping-cdr-car-cons-kept", [sym("car"), [sym("cons"), 1n, [sym("car"), 42n]]], laws), xaoStKept("trapping-car-cdr-cons-kept", [sym("cdr"), [sym("cons"), [sym("car"), 42n], 1n]], laws), xaoStKept("impure-fxadd-assoc-kept", [sym("fx+"), [sym("fx+"), sym("a"), sym("b")], [sym("print"), 1n]], laws), xaoStCheckProg("bignum-fxmul-zero-kept", "(def f ((x i64) (y i64)) (fx* (+ x y) 0))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      [sym("fx*"), [sym("+"), sym("x"), sym("y")], 0n]
    ]
  ], laws), xaoStCheckProg("typed-fxmul-distrib-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("fx*"), sym("a"), [sym("fx+"), sym("b"), sym("c")]]
    ]
  ], laws), xaoStCheckProg("bind-shadows-intvar", "(def f ((x i64)) (bind (x y) (values \"a\" 1) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      [sym("bind"), [sym("x"), sym("y")], [sym("values"), "a", 1n], [sym("+"), sym("x"), 0n]]
    ]
  ], laws), xaoStCheckProg("bind-preserves-outer-intvar", "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("bind"), [sym("a"), sym("b")], [sym("values"), 1n, 2n], sym("x")]
    ]
  ], laws), xaoStCheckProg("match-pat-shadows-intvar", "(def f ((x i64) (p any)) (match p ((cons x y) (+ x 0)) (_ 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")], [sym("p"), sym("any")]],
      [
        sym("match"),
        sym("p"),
        [[sym("cons"), sym("x"), sym("y")], [sym("+"), sym("x"), 0n]],
        [sym("_"), 0n]
      ]
    ]
  ], laws), xaoStCheckProg("let-shadow-kills-intvar", "(def f ((x i64)) (let ((x \"str\")) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      [sym("let"), [[sym("x"), "str"]], [sym("+"), sym("x"), 0n]]
    ]
  ], laws), xaoStCheckProg("recv-match-pat-kills-intvar", "(def f ((x i64)) !actors (recv-match (x (+ x 0))))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("!actors"),
      [sym("recv-match"), [sym("x"), [sym("+"), sym("x"), 0n]]]
    ]
  ], laws), xaoAllPass(xaoStCheckProg("fix-result-exact-arity-3arg-kept", "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("a"), sym("i64")]],
      [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1n, 2n]]], [sym("fx*"), sym("y"), 0n]]
    ]
  ], laws), xaoStCheckProg("fix-result-exact-arity-2arg-opt", "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("a"), sym("i64")]],
      [sym("let"), [[sym("y"), [sym("fx+"), sym("a"), 1n]]], 0n]
    ]
  ], laws)), xaoStCheckProg("data-variant-top-shadow", "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))", [
    [sym("data"), sym("foo"), [sym("car"), [sym("x"), sym("i64")]]],
    [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
  ], laws), xaoStCheckProg("letstar-bind-verify-int", "(def f ((x i64)) -> i64 (let* ((a (+ x 0)) (b (* a 1))) b))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("let*"), [[sym("a"), sym("x")], [sym("b"), sym("a")]], sym("b")]
    ]
  ], laws), xaoStCheckProg("list-param-rev-rev-kept", "(def f ((xs list)) (reverse (reverse xs)))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("reverse"), [sym("reverse"), sym("xs")]]]], laws), xaoStCheckProg("list-param-append-nil-kept", "(def f ((xs list)) (append xs nil))", [[sym("def"), sym("f"), [[sym("xs"), sym("list")]], [sym("append"), sym("xs"), null]]], laws), xaoStCheckProg("unchecked-let-ann-kept", "(def f () (let (((x i64) \"boom\")) (* x 0)))", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("let"), [[[sym("x"), sym("i64")], "boom"]], [sym("*"), sym("x"), 0n]]
    ]
  ], laws), xaoStCheckProg("unchecked-letstar-ann-kept", "(def f () (let* (((x i64) \"boom\")) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("let*"), [[[sym("x"), sym("i64")], "boom"]], [sym("+"), sym("x"), 0n]]
    ]
  ], laws), xaoStCheckProg("unchecked-lambda-ann-kept", "(def f () (lambda ((x i64)) (* x 0)))", [[sym("def"), sym("f"), null, [sym("lambda"), [[sym("x"), sym("i64")]], [sym("*"), sym("x"), 0n]]]], laws), xaoStCheckProg("lambda-param-kills-intvar", "(def f ((x i64)) (funcall (lambda (x) (+ x 0)) \"s\"))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      [sym("funcall"), [sym("lambda"), [sym("x")], [sym("+"), sym("x"), 0n]], "s"]
    ]
  ], laws), xaoStCheckProg("letstar-shadow-kills-outer-intvar", "(def f () (let* ((x 1) (x \"s\")) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("let*"), [[sym("x"), 1n], [sym("x"), "s"]], [sym("+"), sym("x"), 0n]]
    ]
  ], laws), (() => {
    const t1 = xaoVerifyRewrite([sym("fx+"), [sym("fx/"), 1n, 0n], [sym("car"), 5n]], [sym("fx+"), [sym("car"), 5n], [sym("fx/"), 1n, 0n]], [
      [
        [sym("fx+"), [sym("fx/"), 1n, 0n], [sym("car"), 5n]],
        [sym("fx+"), [sym("car"), 5n], [sym("fx/"), 1n, 0n]],
        sym("fxadd-comm"),
        sym("fwd")
      ]
    ], laws);
    const t2 = xaoVerifyRewrite([sym("+"), [sym("len"), 5n], [sym("car"), 5n]], [sym("+"), [sym("car"), 5n], [sym("len"), 5n]], [
      [
        [sym("+"), [sym("len"), 5n], [sym("car"), 5n]],
        [sym("+"), [sym("car"), 5n], [sym("len"), 5n]],
        sym("add-comm"),
        sym("fwd")
      ]
    ], laws);
    const ok = (al_bool((t1 === null)) && al_bool((t2 === null)));
    return xaoStReport("comm-trap-order-guarded", ok, "fxadd-comm and add-comm reject trapping operands");
  })(), xaoStCheckProg("allowbig-struct-ret-int-not-fix", "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (+ x 0) (fx* y 0)))", [
    [sym("defstruct"), sym("pair2"), [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
    [
      sym("def"),
      sym("mk"),
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      sym("pair2"),
      [sym("make-pair2"), [sym("+"), sym("x"), 0n], [sym("fx*"), sym("y"), 0n]]
    ]
  ], laws), xaoStCheckProg("int-result-exact-arity-len-kept", "(def f (x) (let ((y (len x 1))) (+ y 0)))", [
    [
      sym("def"),
      sym("f"),
      [sym("x")],
      [sym("let"), [[sym("y"), [sym("len"), sym("x"), 1n]]], [sym("+"), sym("y"), 0n]]
    ]
  ], laws), (() => {
    const impLet = cons(sym("let"), cons(cons([sym("x"), [sym("print"), 1n]], sym("bad")), [1n]));
    return xaoStReport("improper-let-impure", al_bool((xaoPureExprP(impLet) === null)), "improper let rejected as impure");
  })(), xaoStCheckProg("match-pattern-preserved", "(def f (p) (match p ((cons (+ 1 0) y) (+ 2 3)) (_ 0)))", [
    [
      sym("def"),
      sym("f"),
      [sym("p")],
      [sym("match"), sym("p"), [[sym("cons"), [sym("+"), 1n, 0n], sym("y")], 5n], [sym("_"), 0n]]
    ]
  ], laws), (() => {
    const sh = xaoCollectTopShadow([[sym("defstruct"), sym("mybox"), [sym("val"), sym("i64")]]], new Map());
    const ok = (
      al_bool(sh.has(sym("mybox"))) &&
      (
        al_bool(sh.has(sym("make-mybox"))) &&
        (
          al_bool(sh.has(sym("mybox-p"))) &&
          (al_bool(sh.has(sym("mybox-val"))) && al_bool(sh.has(sym("mybox-with-val"))))
        )
      )
    );
    return xaoStReport("struct-top-shadow-complete", ok, "struct ctor/pred/accessor/updater shadowed");
  })(), xaoStCheckProg("shadow-t-if-true-kept", "(def f (t) (if t 1 2))", [[sym("def"), sym("f"), [true], [sym("if"), true, 1n, 2n]]], laws), xaoStCheckProg("shadow-nil-append-kept", "(def f (nil) (append nil (list 1)))", [[sym("def"), sym("f"), [null], [sym("append"), null, [sym("list"), 1n]]]], laws));
}

/** t1: macro-call guard, custom-law honesty */
/** @caps (!io !fs-ro !try) */
export function xaoStTestMacroGuardAndLaws(laws: unknown): unknown {
  const src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" + "(defmacro qq (x) (quasiquote (quote (unquote x))))" + "(def f ((x int)) (list (nm (+ 1 2)) (qq (+ x 0)) (+ x 0)))" + "(def g ((x int)) (+ x 0))");
  const exp1 = [
    [
      sym("defmacro"),
      sym("nm"),
      [sym("x")],
      [sym("if"), [sym("pairp"), sym("x")], [sym("len"), sym("x")], -1n]
    ],
    [
      sym("defmacro"),
      sym("qq"),
      [sym("x")],
      [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
    ],
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("int")]],
      [
        sym("list"),
        [sym("nm"), [sym("+"), 1n, 2n]],
        [sym("qq"), [sym("+"), sym("x"), 0n]],
        [sym("+"), sym("x"), 0n]
      ]
    ],
    [sym("def"), sym("g"), [[sym("x"), sym("int")]], sym("x")]
  ];
  const p1 = xaoParseLisp(src1);
  const r1 = (
    (head(p1) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p1), laws, 4n, 250n, null, ".");
        return al_equal(of_, exp1);
      })()
  );
  const a1 = xaoStReport("macro-call-args-not-rewritten", r1, "defs calling macros are kept verbatim");
  const src2 = "(import nosuchmod) (def f ((x int)) (mystery (+ 1 2))) (def g ((x int)) (+ x 0))";
  const exp2 = [
    [sym("import"), sym("nosuchmod")],
    [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("mystery"), [sym("+"), 1n, 2n]]],
    [sym("def"), sym("g"), [[sym("x"), sym("int")]], [sym("+"), sym("x"), 0n]]
  ];
  const p2 = xaoParseLisp(src2);
  const r2 = (
    (head(p2) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p2), laws, 4n, 250n, null, ".");
        return (
          al_equal(of_, exp2) &&
          (al_bool((al_at(sv, 1n) === 0n)) && (al_bool((al_at(sv, 2n) === 0n)) && al_bool((cr === null))))
        );
      })()
  );
  const a2 = xaoStReport("unresolved-import-unknown-head-kept", r2, "unresolved import fails closed (unknown heads and builtins kept verbatim)");
  const bad = xaoParseLawForms([[sym("law"), sym("bad-inc"), [sym("x")], [sym("+"), sym("x"), 1n], sym("x")]]);
  const a3 = xaoStReport("custom-law-differential-reject", al_bool((head(bad) === null)), "(law bad (x) (+ x 1) x) rejected");
  const good = xaoParseLawForms([
    [
      sym("law"),
      sym("dsq-t1"),
      [sym("x")],
      [sym("+"), [sym("*"), sym("x"), 2n], [sym("*"), sym("x"), 2n]],
      [sym("*"), sym("x"), 4n]
    ]
  ]);
  const r4 = (
    (head(good) === null)
      ? null
      : (() => {
        const p4 = xaoParseLisp("(def f ((x int)) -> int (+ (* x 2) (* x 2)))");
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p4), xaoAppendFast(laws, tail(good)), 4n, 250n, null, ".");
        return (
          al_bool((al_at(sv, 1n) === 1n)) &&
          (al_bool((al_at(sv, 2n) === 0n)) && al_bool((al_at(sv, 5n) === 1n)))
        );
      })()
  );
  const a4 = xaoStReport("custom-law-rewrite-not-counted-verified", r4, "rewritten=1 verified=0 unverified_custom=1");
  const src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" + "(gen dm)" + "(def f ((x int)) (dm (+ x 0)))" + "(def g ((x int)) (+ x 0))");
  const exp5 = [
    [
      sym("defmacro"),
      sym("gen"),
      [sym("name")],
      [
        sym("quasiquote"),
        [
          sym("defmacro"),
          [sym("unquote"), sym("name")],
          [sym("x")],
          [sym("quasiquote"), [sym("quote"), [sym("unquote"), sym("x")]]]
        ]
      ]
    ],
    [sym("gen"), sym("dm")],
    [sym("def"), sym("f"), [[sym("x"), sym("int")]], [sym("dm"), [sym("+"), sym("x"), 0n]]],
    [sym("def"), sym("g"), [[sym("x"), sym("int")]], sym("x")]
  ];
  const p5 = xaoParseLisp(src5);
  const r5 = (
    (head(p5) === null)
      ? null
      : (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuarded(tail(p5), laws, 4n, 250n, null, ".");
        return al_equal(of_, exp5);
      })()
  );
  const a5 = xaoStReport("macro-generated-macro-args-not-rewritten", r5, "a top-level macro call makes every unknown head opaque");
  const bigl = xaoParseLawForms([[sym("law"), sym("bigonly"), [sym("x")], [sym("fxand"), [sym("*"), sym("x"), sym("x")], 1024n], 0n]]);
  const a6 = xaoStReport("custom-law-big-values-rejected", al_bool((head(bigl) === null)), "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)");
  const fxw = xaoParseLawForms([
    [
      sym("law"),
      sym("fxwrap"),
      [sym("x")],
      [sym("fx*"), sym("x"), sym("x")],
      [sym("*"), sym("x"), sym("x")]
    ]
  ]);
  const a7 = xaoStReport("custom-law-fx-wrap-semantics", al_bool((head(fxw) === null)), "fx* wraps at 61 bits, * does not");
  const okl = xaoParseLawForms([
    [
      sym("law"),
      sym("fxcomm2"),
      [sym("x"), sym("y")],
      [sym("fx*"), sym("x"), sym("y")],
      [sym("fx*"), sym("y"), sym("x")]
    ],
    [
      sym("law"),
      sym("adist"),
      [sym("x"), sym("y"), sym("z")],
      [sym("*"), sym("x"), [sym("+"), sym("y"), sym("z")]],
      [sym("+"), [sym("*"), sym("x"), sym("y")], [sym("*"), sym("x"), sym("z")]]
    ]
  ]);
  const a8 = xaoStReport("custom-law-valid-accepted", al_bool((!(head(okl) === null))), "valid fx/generic laws accepted");
  const lenl = xaoParseLawForms([[sym("law"), sym("lenlaw"), [sym("x")], [sym("len"), sym("x")], [sym("len"), sym("x")]]]);
  const a9 = xaoStReport("custom-law-unsupported-op-noted", (
    al_bool((!(head(lenl) === null))) &&
    al_equal(xaoLsUnsupported(xaoLawLhs(head(tail(lenl)))), "len")
  ), "laws with unevaluable operators are reported as unchecked");
  return (
    al_truthy(a1)
      ? (
        al_truthy(a2)
          ? (
            al_truthy(a3)
              ? (
                al_truthy(a4)
                  ? (
                    al_truthy(a5)
                      ? (
                        al_truthy(a6)
                          ? (
                            al_truthy(a7)
                              ? (
                                al_truthy(a8)
                                  ? (
                                    al_truthy(a9)
                                      ? xaoStCheckProg("quasiquote-template-kept", "(def f ((x int)) (list (quasiquote (a (unquote (+ x 0)) (+ 1 2))) (+ x 0)))", [
                                        [
                                          sym("def"),
                                          sym("f"),
                                          [[sym("x"), sym("int")]],
                                          [
                                            sym("list"),
                                            [sym("quasiquote"), [sym("a"), [sym("unquote"), [sym("+"), sym("x"), 0n]], [sym("+"), 1n, 2n]]],
                                            sym("x")
                                          ]
                                        ]
                                      ], laws)
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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

/** Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert. */
/** @caps !io */
export function xaoStTestEmitLeanProof(laws: unknown): unknown {
  const src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" + "  (let* ((p (+ (* a b) (* a c)))\n" + "         (q (- (+ p b) p))\n" + "         (s (fx* a 8))\n" + "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" + "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" + "    (+ p (+ q d))))\n" + "(def dead-br ((x i64) (y i64)) -> i64 (if t (+ x 0) y))\n" + "(def app-id (xs) (append nil xs))\n" + "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" + "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (+ evalAdd (* ofFix 0)))\n");
  const pres = xaoParseLisp(src);
  const condSrc = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (+ x 0)) (t x)))\n";
  const presCond = xaoParseLisp(condSrc);
  if (((head(pres) === null) || (head(presCond) === null))) {
    return xaoStReport("emit-lean-proof-cert", null, "parse failed");
  } else {
    const [_oforms, sv, crecs] = xaoOptimizeProgramCert(tail(pres), laws, 4n, 250n);
    const [oformsC, svC, _crecsC] = xaoOptimizeProgramCert(tail(presCond), laws, 4n, 250n);
    const [_oformsNc, _dcNc, rcntNc, _vcNc, _onNc, _nnNc] = xaoOptimizeProgram(tail(presCond), laws, 4n, 250n);
    const rcnt = al_at(sv, 1n);
    const vcnt = al_at(sv, 2n);
    const leanTxt = xaoEmitLeanProofText(crecs, laws);
    const hasImp = xaoStrContainsP(leanTxt, "import alien_opt_rules");
    const hasNs = xaoStrContainsP(leanTxt, "namespace AlienOptCert");
    const hasMan = xaoStrContainsP(leanTxt, "theorem opt_cert_laws_certified");
    const hasCalc = xaoStrContainsP(leanTxt, "theorem opt_calc_v_sound");
    const hasDead = xaoStrContainsP(leanTxt, "theorem opt_dead_br_sound");
    const hasApp = xaoStrContainsP(leanTxt, "theorem opt_app_id_sound");
    const hasSlet = (
      al_truthy(xaoStrContainsP(leanTxt, "theorem opt_strict_let_sound (p_x : OptVal)"))
        ? (
          al_truthy(xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)"))
            ? xaoStrContainsP(leanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))")
            : null
        )
        : null
    );
    const hasHy = xaoStrContainsP(leanTxt, "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)");
    const hasAx = xaoStrContainsP(leanTxt, "#print axioms opt_calc_v_sound");
    const noSorry = (
      al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "sorry"))))) &&
      (
        al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "admit"))))) &&
        al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "axiom ")))))
      )
    );
    const condReverted = (
      al_equal(oformsC, tail(presCond)) &&
      (
        al_bool((al_at(svC, 1n) === 0n)) &&
        (al_bool((al_at(svC, 2n) === 0n)) && al_bool((rcntNc === 1n)))
      )
    );
    const pass = (
      (rcnt === 5n)
        ? (
          (vcnt === 5n)
            ? (
              al_truthy(hasImp)
                ? (
                  al_truthy(hasNs)
                    ? (
                      al_truthy(hasMan)
                        ? (
                          al_truthy(hasCalc)
                            ? (
                              al_truthy(hasDead)
                                ? (
                                  al_truthy(hasApp)
                                    ? (
                                      al_truthy(hasSlet)
                                        ? (
                                          al_truthy(hasHy)
                                            ? (al_truthy(hasAx) ? (al_truthy(noSorry) ? condReverted : null) : null)
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    return xaoStReport("emit-lean-proof-cert", pass, (
      al_truthy(pass)
        ? ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " + String(al_len(leanTxt)) + " B)")
        : "FAILED Lean 4 certificate generation checks"
    ));
  }
}

/** Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows. */
/** @caps !io */
export function xaoStTestSprint234(laws: unknown): unknown {
  const vecOpsOk = (
    al_truthy(xaoPureOpP(sym("f32-vec-make")))
      ? (
        al_truthy(xaoPureOpP(sym("f32-vec-from-list")))
          ? (
            al_truthy(xaoPureOpP(sym("f32-vecp")))
              ? (
                al_truthy(xaoPureOpP(sym("f32-vec-len")))
                  ? (
                    al_truthy(xaoPureOpP(sym("f32-vec-ref")))
                      ? (
                        al_truthy(xaoPureOpP(sym("f32-vec-set")))
                          ? (
                            al_truthy(xaoPureOpP(sym("f32-vec-dot")))
                              ? (
                                al_truthy(xaoPureOpP(sym("f32-vec-add")))
                                  ? (
                                    al_truthy(xaoPureOpP(sym("f32-vec-scale")))
                                      ? (
                                        al_truthy(xaoPureOpP(sym("f32-vec-sum")))
                                          ? (
                                            al_truthy(xaoPureOpP(sym("i32-vec-make")))
                                              ? (
                                                al_truthy(xaoPureOpP(sym("i32-vec-from-list")))
                                                  ? (
                                                    al_truthy(xaoPureOpP(sym("i32-vecp")))
                                                      ? (
                                                        al_truthy(xaoPureOpP(sym("i32-vec-len")))
                                                          ? (
                                                            al_truthy(xaoPureOpP(sym("i32-vec-ref")))
                                                              ? (
                                                                al_truthy(xaoPureOpP(sym("i32-vec-set")))
                                                                  ? (
                                                                    al_truthy(xaoPureOpP(sym("i32-vec-add")))
                                                                      ? (
                                                                        al_truthy(xaoPureOpP(sym("i32-vec-dot")))
                                                                          ? (
                                                                            al_truthy(xaoPureOpP(sym("i32-vec-sum")))
                                                                              ? (
                                                                                al_truthy(xaoPureOpP(sym("u8-vec-make")))
                                                                                  ? (
                                                                                    al_truthy(xaoPureOpP(sym("u8-vec-from-list")))
                                                                                      ? (
                                                                                        al_truthy(xaoPureOpP(sym("u8-vecp")))
                                                                                          ? (
                                                                                            al_truthy(xaoPureOpP(sym("u8-vec-len")))
                                                                                              ? (
                                                                                                al_truthy(xaoPureOpP(sym("u8-vec-ref")))
                                                                                                  ? (
                                                                                                    al_truthy(xaoPureOpP(sym("u8-vec-set")))
                                                                                                      ? (
                                                                                                        al_truthy(xaoPureOpP(sym("u8-vec-find")))
                                                                                                          ? (
                                                                                                            al_truthy(xaoPureOpP(sym("u8-vec-sum")))
                                                                                                              ? (
                                                                                                                al_truthy(xaoPureExprP([sym("f32-vec-dot"), sym("a"), sym("b")]))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaoPureExprP([sym("i32-vec-sum"), sym("v")]))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaoPureExprP([sym("u8-vec-find"), sym("buf"), 65n, 0n]))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaoPureExprP([sym("with-arena"), [sym("+"), sym("x"), 0n]]))
                                                                                                                              ? (
                                                                                                                                (xaoPureExprP([sym("with-arena"), [sym("print"), 1n]]) === null)
                                                                                                                                  ? (
                                                                                                                                    (xaoPureExprP([sym("recv-match"), [sym("_"), 1n]]) === null)
                                                                                                                                      ? (
                                                                                                                                        (xaoPureExprP([sym("module"), sym("m")]) === null)
                                                                                                                                          ? (
                                                                                                                                            (xaoPureExprP([sym("import"), sym("m")]) === null)
                                                                                                                                              ? (
                                                                                                                                                (xaoPureExprP([sym("defvar"), sym("g"), 1n]) === null)
                                                                                                                                                  ? (
                                                                                                                                                    (xaoPureExprP([sym("setq"), sym("x"), 1n]) === null)
                                                                                                                                                      ? (
                                                                                                                                                        (xaoPureExprP([sym("while"), null, 1n]) === null)
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaoValidCapSpecP(sym("!dyn")))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaoValidCapSpecP([sym("!io"), sym("!dyn")]))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_bool((xaoValidCapSpecP(sym("!pure")) === null)) &&
                                                                                                                                                                    al_bool((xaoValidCapSpecP([sym("!pure"), sym("!io")]) === null))
                                                                                                                                                                  )
                                                                                                                                                                  : null
                                                                                                                                                              )
                                                                                                                                                              : null
                                                                                                                                                          )
                                                                                                                                                          : null
                                                                                                                                                      )
                                                                                                                                                      : null
                                                                                                                                                  )
                                                                                                                                                  : null
                                                                                                                                              )
                                                                                                                                              : null
                                                                                                                                          )
                                                                                                                                          : null
                                                                                                                                      )
                                                                                                                                      : null
                                                                                                                                  )
                                                                                                                                  : null
                                                                                                                              )
                                                                                                                              : null
                                                                                                                          )
                                                                                                                          : null
                                                                                                                      )
                                                                                                                      : null
                                                                                                                  )
                                                                                                                  : null
                                                                                                              )
                                                                                                              : null
                                                                                                          )
                                                                                                          : null
                                                                                                      )
                                                                                                      : null
                                                                                                  )
                                                                                                  : null
                                                                                              )
                                                                                              : null
                                                                                          )
                                                                                          : null
                                                                                      )
                                                                                      : null
                                                                                  )
                                                                                  : null
                                                                              )
                                                                              : null
                                                                          )
                                                                          : null
                                                                      )
                                                                      : null
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const t1 = xaoStReport("sp234-27vecs-and-purity", vecOpsOk, "27 packed vecs + with-arena/recv-match/module/cap purity checks ok");
  const t2 = xaoStCheckOpt("sp234-pred-if-same", [sym("if"), sym("c"), [sym("f32-vecp"), sym("x")], [sym("f32-vecp"), sym("x")]], [sym("f32-vecp"), sym("x")], laws);
  const t3 = (
    al_truthy(xaoStCheckOpt("sp234-partial-vec-cond-guarded", [sym("if"), [sym("f32-vec-ref"), sym("v"), 0n], 1n, 1n], [sym("if"), [sym("f32-vec-ref"), sym("v"), 0n], 1n, 1n], laws))
      ? (
        al_truthy(xaoStCheckOpt("sp234-partial-vec-carcons-guarded", [sym("car"), [sym("cons"), 1n, [sym("f32-vec-ref"), sym("v"), 0n]]], [sym("car"), [sym("cons"), 1n, [sym("f32-vec-ref"), sym("v"), 0n]]], laws))
          ? xaoStCheckOpt("sp234-partial-vec-ifsame-opt", [sym("if"), sym("c"), [sym("f32-vec-ref"), sym("v"), 0n], [sym("f32-vec-ref"), sym("v"), 0n]], [sym("f32-vec-ref"), sym("v"), 0n], laws)
          : null
      )
      : null
  );
  const t4 = xaoStCheckOpt("sp234-arena-recv-zero-guarded", [
    sym("list"),
    [sym("*"), [sym("with-arena"), [sym("print"), 1n]], 0n],
    [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0n]
  ], [
    sym("list"),
    [sym("*"), [sym("with-arena"), [sym("print"), 1n]], 0n],
    [sym("*"), [sym("recv-match"), [sym("x"), sym("x")]], 0n]
  ], laws);
  const progSrc = ("(data (Option a) (None) (Some (val a)))\n" + "(struct (Box a) (val a))\n" + "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (with-arena\n" + "    (let (((tmp !i32-vec) (i32-vec-make (+ 2 0) 0)))\n" + "      (+ x 0))))\n" + "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" + "  (match o\n" + "    ((Some v) :when (> (+ k 0) 0) (+ k 0))\n" + "    ((Some v) (+ v 0))\n" + "    (None 0)))\n" + "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" + "  (funcall f (+ x 0)))\n" + "(def recv-opt ((k i64)) -> i64 !actors\n" + "  (recv-match\n" + "    ((Some v) :when (> (+ k 0) 0) (+ k 0))\n" + "    ((:after (+ 10 5)) (+ k 0))))\n" + "(module Geo\n" + "  (export norm2 Box make-box)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (struct (Box a) (val a))\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (+ x 0)))\n");
  const expForms = [
    [sym("data"), [sym("option"), sym("a")], [sym("none")], [sym("some"), [sym("val"), sym("a")]]],
    [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
    [
      sym("def"),
      sym("ref-caps"),
      [[sym("x"), sym("i64"), [sym(">"), sym("x"), 0n]], [sym("v"), sym("!f32-vec")]],
      sym("->"),
      [sym("i64"), [sym(">="), sym("result"), 0n]],
      [sym("!io"), sym("!fs-ro")],
      [
        sym("with-arena"),
        [sym("let"), [[[sym("tmp"), sym("!i32-vec")], [sym("i32-vec-make"), 2n, 0n]]], sym("x")]
      ]
    ],
    [
      sym("def"),
      sym("match-when-opt"),
      [[sym("o"), [sym("option"), sym("i64")]], [sym("k"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("match"),
        sym("o"),
        [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0n], sym("k")],
        [[sym("some"), sym("v")], [sym("+"), sym("v"), 0n]],
        [sym("none"), 0n]
      ]
    ],
    [
      sym("def"),
      sym("dyn-call"),
      [[sym("f"), [sym("fn"), [sym("i64")], sym("i64")]], [sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("!io"), sym("!dyn")],
      [sym("funcall"), sym("f"), sym("x")]
    ],
    [
      sym("def"),
      sym("recv-opt"),
      [[sym("k"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("!actors"),
      [
        sym("recv-match"),
        [[sym("some"), sym("v")], sym(":when"), [sym(">"), sym("k"), 0n], sym("k")],
        [[sym(":after"), 15n], sym("k")]
      ]
    ],
    [
      sym("module"),
      sym("geo"),
      [sym("export"), sym("norm2"), sym("box"), sym("make-box")],
      [sym("import"), sym("extra"), sym(":only"), [sym("helper")], sym(":as"), sym("ex")],
      [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
      [sym("def"), sym("norm2"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
    ]
  ];
  const t5 = xaoStCheckProg("sp234-syntax-preserve-and-opt", progSrc, expForms, laws);
  const modShSrc = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))";
  const modShExp = [
    [
      sym("module"),
      sym("m"),
      [sym("export"), sym("f"), sym("car")],
      [sym("def"), sym("car"), [sym("p")], sym("p")],
      [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
    ]
  ];
  const t6 = xaoStCheckProg("sp234-module-local-shadow", modShSrc, modShExp, laws);
  const impShSrc = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))";
  const impShExp = [
    [
      sym("module"),
      sym("m"),
      [sym("export"), sym("car")],
      [sym("def"), sym("car"), [sym("p")], sym("p")]
    ],
    [sym("import"), sym("m")],
    [sym("def"), sym("f"), [sym("a")], [sym("car"), [sym("cons"), sym("a"), 1n]]]
  ];
  const t6b = xaoStCheckProg("sp234-import-shadow", impShSrc, impShExp, laws);
  const shGen = xaoCollectTopShadow([
    [sym("struct"), [sym("box"), sym("a")], [sym("val"), sym("a")]],
    [sym("data"), [sym("opt"), sym("a")], [sym("n")], [sym("s"), [sym("v"), sym("a")]]],
    [sym("module"), sym("q"), [sym("def"), sym("h"), [sym("x")], sym("x")]]
  ], new Map());
  const shOk = (
    al_bool(shGen.has(sym("box"))) &&
    (
      al_bool(shGen.has(sym("make-box"))) &&
      (
        al_bool(shGen.has(sym("box-val"))) &&
        (
          al_bool(shGen.has(sym("opt"))) &&
          (
            al_bool(shGen.has(sym("opt-p"))) &&
            (al_bool(shGen.has(sym("s-v"))) && al_bool(shGen.has(sym("q/h"))))
          )
        )
      )
    )
  );
  const t7 = xaoStReport("sp234-generic-and-mod-shadow", shOk, "generic Box/Opt and module shadows collected");
  const elseSrc = ("(data Wrapper (WrapElse (item any)))\n" + "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (* else 0)) (else (+ else 0))))\n");
  const elseExp = [
    [sym("data"), sym("wrapper"), [sym("wrapelse"), [sym("item"), sym("any")]]],
    [
      sym("def"),
      sym("f"),
      [[sym("else"), sym("i64")]],
      [
        sym("match"),
        [sym("wrapelse"), "s"],
        [[sym("wrapelse"), sym("else")], [sym("*"), sym("else"), 0n]],
        [sym("else"), sym("else")]
      ]
    ]
  ];
  const t8 = xaoStCheckProg("sp234-nested-else-pattern-shadow", elseSrc, elseExp, laws);
  return (
    al_truthy(t1)
      ? (
        al_truthy(t2)
          ? (
            al_truthy(t3)
              ? (
                al_truthy(t4)
                  ? (
                    al_truthy(t5)
                      ? (al_truthy(t6) ? (al_truthy(t6b) ? (al_truthy(t7) ? t8 : null) : null) : null)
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

/** Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution. */
/** @caps !io */
export function xaoStTestParallelParity(laws: unknown): unknown {
  const topSrc = ("(struct (Pair2 a) (fst a) (snd a))\n" + "(def p0 ((x i64)) -> i64 (+ x 0))\n" + "(def- p1 ((x i64)) -> i64 (* x 1))\n" + "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" + "(def p3 ((x i64)) -> i64 (fx* x 8))\n" + "(def p4 (xs) (car (cons (append nil xs) (list 1))))\n" + "(def p5 ((x i64)) -> i64 (cond ((> x 0) (+ x 0)) (t x)))\n" + "(def p6 ((x i64)) -> i64 (if t (+ x 0) 9))\n" + "(def p7 ((x i64)) -> i64 (- (+ x 3) 3))\n" + "(module SubMod\n" + "  (export m0 m1)\n" + "  (def m0 ((x i64)) -> i64 (+ x 0))\n" + "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" + "  (def m2 ((x i64)) -> i64 (- x x))\n" + "  (def m3 ((x i64)) -> i64 (* x 0))\n" + "  (def m4 ((x i64)) -> i64 (+ 1 2))\n" + "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" + "  (def m6 ((x i64)) -> i64 (if nil 1 (+ x 0)))\n" + "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" + "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n");
  const modSrc = ("(module BigMod\n" + "  (export b0 b1)\n" + "  (def b0 ((x i64)) -> i64 (+ x 0))\n" + "  (def b1 ((x i64)) -> i64 (* x 1))\n" + "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" + "  (def b3 ((x i64)) -> i64 (- x x))\n" + "  (def b4 ((x i64)) -> i64 (if t (+ x 0) 0))\n" + "  (def b5 ((a i64) (b i64)) -> i64 (- (+ a b) b))\n" + "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" + "  (def b7 ((x i64)) -> i64 (* x 0)))\n");
  const pres1 = xaoParseLisp(topSrc);
  const pres2 = xaoParseLisp(modSrc);
  if (((head(pres1) === null) || (head(pres2) === null))) {
    return xaoStReport("parallel-pmap-vec-parity", null, "parse failed");
  } else {
    const f1 = tail(pres1);
    const f2 = tail(pres2);
    const imp1 = xaoFindImpureDefuns(f1);
    const sh1 = xaoCollectTopShadow(f1, new Map());
    const imp2 = xaoFindImpureDefuns(f2);
    const sh2 = xaoCollectTopShadow(f2, new Map());
    const bmap = xaoBuiltinLawNamesMap();
    const [parOf1, parSv1, parCr1] = xaoOptimizeProgramCert(f1, laws, 4n, 250n);
    const [seqOf1, seqCnt1, seqCr1] = xaoOptProgramSeqLoop(f1, laws, 4n, 250n, imp1, sh1, true, bmap, null, null, null, 0n, 0n, 0n);
    const [parOf2, parSv2, parCr2] = xaoOptimizeProgramCert(f2, laws, 4n, 250n);
    const [seqOf2, seqCnt2, seqCr2] = xaoOptProgramSeqLoop(f2, laws, 4n, 250n, imp2, sh2, true, bmap, null, null, null, 0n, 0n, 0n);
    const [parOf3, _dc3, rc3, vc3, on3, nn3] = xaoOptimizeProgram(f1, laws, 4n, 250n);
    const leanP1 = xaoEmitLeanProofText(parCr1, laws);
    const leanS1 = xaoEmitLeanProofText(seqCr1, laws);
    const leanP2 = xaoEmitLeanProofText(parCr2, laws);
    const leanS2 = xaoEmitLeanProofText(seqCr2, laws);
    const task0 = xaoOptOneFormTask([sym("def"), sym("t0"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 0n]], laws, 4n, 250n, null, new Map(), true, bmap);
    const pass = (
      al_equal(parOf1, seqOf1) &&
      (
        al_bool((al_at(parSv1, 0n) === al_at(seqCnt1, 0n))) &&
        (
          al_bool((al_at(parSv1, 1n) === al_at(seqCnt1, 1n))) &&
          (
            al_bool((al_at(parSv1, 2n) === al_at(seqCnt1, 2n))) &&
            (
              al_equal(leanP1, leanS1) &&
              (
                al_equal(parOf2, seqOf2) &&
                (
                  al_bool((al_at(parSv2, 0n) === al_at(seqCnt2, 0n))) &&
                  (
                    al_bool((al_at(parSv2, 1n) === al_at(seqCnt2, 1n))) &&
                    (
                      al_bool((al_at(parSv2, 2n) === al_at(seqCnt2, 2n))) &&
                      (
                        al_equal(leanP2, leanS2) &&
                        (
                          al_bool((al_at(parSv1, 0n) === 17n)) &&
                          (
                            al_bool((al_at(parSv1, 1n) === 15n)) &&
                            (
                              al_bool((rc3 === 16n)) &&
                              (
                                al_bool((vc3 === 16n)) &&
                                (
                                  al_bool((nn3 < on3)) &&
                                  (
                                    al_bool((!(al_equal(parOf3, parOf1)))) &&
                                    (al_bool((al_at(task0, 1n) === 1n)) && al_bool((al_at(task0, 2n) === 1n)))
                                  )
                                )
                              )
                            )
                          )
                        )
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
    return xaoStReport("parallel-pmap-vec-parity", pass, (
      al_truthy(pass)
        ? "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity"
        : "FAILED parallel pmap-vec parity"
    ));
  }
}

/**
 * Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
 * vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
 */
/** @caps (!io !fs !exec) */
export function xaoStTestEncoding(laws: unknown): unknown {
  const e1 = xaoStCheckText("enc-user-f64-form-quoted", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)", "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n", laws);
  const e2 = xaoStCheckText("enc-dotted-float-tail", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)", "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n", laws);
  const e3 = xaoStCheckText("enc-vector-and-escapes", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)", "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n", laws);
  const e4 = xaoStCheckText("enc-string-mentions-sentinel", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)", "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n", laws);
  const e5 = xaoStCheckText("inf-literals-print-back", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))", "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n", laws);
  const e6 = xaoStCheckText("bar-escaped-bar-sentinel-text", "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)", "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n", laws);
  const e7 = xaoStCheckText("bar-escaped-bar-tilde-text", "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)", "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n", laws);
  const e8 = xaoStCheckText("bar-backslash-and-string-escapes", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)", "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n", laws);
  const q1 = xaoParseProgram("(def f (x) (quote . b))");
  const q2 = xaoParseProgram("(def f (x) '(quote . b))");
  const q3 = xaoStReport("quote-improper-clean-error", (
    (head(q1) === null)
      ? (al_equal(tail(q1), "malformed quote: improper argument list") ? head(q2) : null)
      : null
  ), ((head(q1) === null) ? tail(q1) : "malformed quote accepted"));
  const g1 = xaoStReport("self-test-in-dir-guard", (
    al_bool((xaoSelfTestDirOkP("/tmp") === null)) &&
    (
      al_bool((xaoSelfTestDirOkP("/nonexistent-xyz-dir") === null)) &&
      al_bool((xaoSelfTestDirOkP("") === null))
    )
  ), "world-writable, missing and empty dirs refused");
  const r1 = xaoParseProgram("(def f (x) (a . b))");
  const r2 = xaoParseProgram("(def f (x) '(a . b) '(c . 1.5))");
  const r3 = xaoParseProgram("(def f (x) (a . 1.5))");
  const p1 = ((head(r1) === null) ? (al_truthy(head(r2)) ? al_bool((head(r3) === null)) : null) : null);
  const u1 = xaoStReport("dotted-code-clean-error", p1, ((head(r1) === null) ? tail(r1) : "dotted code accepted"));
  return (
    al_truthy(e1)
      ? (
        al_truthy(e2)
          ? (
            al_truthy(e3)
              ? (
                al_truthy(e4)
                  ? (
                    al_truthy(e5)
                      ? (
                        al_truthy(e6)
                          ? (
                            al_truthy(e7)
                              ? (al_truthy(e8) ? (al_truthy(q3) ? (al_truthy(g1) ? u1 : null) : null) : null)
                              : null
                          )
                          : null
                      )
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
 * Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
 * print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
 */
export function xaoRcSnippets(): unknown {
  return [
    "(def f (x) (+ x 1) '|;| (+ x 1000))",
    "(def zz () '|nil)|) (def y () 1)",
    "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
    "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
    "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
    "(a",
    "\"abc",
    "(a |b)",
    ")",
    "#(a . b)",
    "'",
    "(a '(",
    "|"
  ];
}

/** Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing. */
export function xaoRcSame(a: unknown, b: unknown): unknown {
  return (al_equal(a, b) && al_equal(formatProgram(a), formatProgram(b)));
}

/** Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity. */
/** @caps !try */
export function xaoRcCheck(txt: unknown): unknown {
  const b = xaTry(
    (() => {
      return parseLisp(txt);
    })
  );
  const m = xaoParseLisp(txt);
  if (al_eq(al_at(b, 0n), sym("ok"))) {
    if ((head(m) === null)) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xaoRcSame(al_at(b, 1n), xaoFlDec(tail(m))))) {
      return null;
    } else if ((!(al_truthy(xaoRcSame(al_at(b, 1n), xaoFlDec(tail(m))))))) {
      return "AST differs from the compiler's reader";
    } else {
      return null;
    }
  } else if (al_truthy(head(m))) {
    return "tool accepts input the compiler rejects";
  } else {
    return null;
  }
}

/** Run reader-parity checks across every snippet in the built-in edge-case corpus. */
/** @caps !try */
export function xaoRcCheckAll(items: unknown, i: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const e = xaoRcCheck(head(items));
    if ((e === null)) {
      return xaoRcCheckAll(tail(items), al_wrap((i + 1n)));
    } else {
      return ("snippet " + String(i) + ": " + e);
    }
  }
}

/** Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests. */
/** @caps !fs-ro */
export function xaoRcCorpusPath(): unknown {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation. */
/** @caps (!io !fs-ro !try) */
export function xaoStTestReaderParity(laws: unknown): unknown {
  const e1 = xaoRcCheckAll(xaoRcSnippets(), 0n);
  const cp = xaoRcCorpusPath();
  const e2 = ((cp === null) ? null : xaoRcCheck(readFile(cp)));
  const r1 = xaoStCheckText("bar-symbols-kept-in-print-back", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))", "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n", laws);
  const r2 = xaoStCheckText("bar-symbols-and-floats-with-opt", "(def f (u) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))", "(def f (u) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n", laws);
  const ok = (al_bool((e1 === null)) && al_bool((e2 === null)));
  if ((cp === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  } else {
    print((((e2 === null) ? "[PASS] " : "[FAIL] ") + "reader-corpus " + cp + ((e2 === null) ? "" : (": " + e2))));
  }
  print((((e1 === null) ? "[PASS] " : "[FAIL] ") + "reader-snippets" + ((e1 === null) ? "" : (": " + e1))));
  return (al_truthy(ok) ? (al_truthy(r1) ? r2 : null) : null);
}

/** Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity. */
/** @caps (!io !fs !try) */
export function xaoStTestR5R4Soundness(laws: unknown, tmpDir: unknown): unknown {
  const mvSrc = ("(def ret2 () (values 10 20))\n" + "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" + "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" + "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" + "(def f-tail () (append nil (ret2)))\n" + "(def mv-vals () (append nil (values 1 2)))\n" + "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n");
  const mvExp = [
    [sym("def"), sym("ret2"), null, [sym("values"), 10n, 20n]],
    [
      sym("def"),
      sym("mv-append"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("append"), null, [sym("ret2")]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [
      sym("def"),
      sym("mv-car-cons"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("car"), [sym("cons"), [sym("ret2")], 1n]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [
      sym("def"),
      sym("mv-cdr-cons"),
      null,
      [
        sym("bind"),
        [sym("a"), sym("b")],
        [sym("cdr"), [sym("cons"), 1n, [sym("ret2")]]],
        [sym("list"), sym("a"), sym("b")]
      ]
    ],
    [sym("def"), sym("f-tail"), null, [sym("append"), null, [sym("ret2")]]],
    [sym("def"), sym("mv-vals"), null, [sym("append"), null, [sym("values"), 1n, 2n]]],
    [sym("def"), sym("sv-ok"), [sym("xs")], sym("xs")]
  ];
  const r55 = xaoStCheckProg("r5-5-mv-truncation-safe", mvSrc, mvExp, laws);
  const macSrc = ("(module mymac\n" + "  (export quote-it)\n" + "  (defmacro quote-it (e) (list 'quote e)))\n" + "(import mymac :as m)\n" + "(def f () (m/quote-it (+ 1 2)))\n" + "(def g () (mymac/quote-it (+ 1 2)))\n" + "(def h ((x i64)) -> i64 (+ x 0))\n");
  const pmac = xaoParseProgram(macSrc);
  const r56Ok = (
    al_truthy(head(pmac))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pmac), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [
            sym("module"),
            sym("mymac"),
            [sym("export"), sym("quote-it")],
            [
              sym("defmacro"),
              sym("quote-it"),
              [sym("e")],
              [sym("list"), [sym("quote"), sym("quote")], sym("e")]
            ]
          ],
          [sym("import"), sym("mymac"), sym(":as"), sym("m")],
          [sym("def"), sym("f"), null, [sym("m/quote-it"), [sym("+"), 1n, 2n]]],
          [sym("def"), sym("g"), null, [sym("mymac/quote-it"), [sym("+"), 1n, 2n]]],
          [sym("def"), sym("h"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")]
        ]);
      })()
      : null
  );
  const r56 = xaoStReport("r5-6-inline-mod-macro-guard", r56Ok, (
    al_truthy(r56Ok)
      ? "inline module defmacro via m/quote-it and mymac/quote-it protected"
      : "inline module macro call was rewritten"
  ));
  const _w1 = writeFile(
    xaoPathJoin(tmpDir, "r5extmod.aln"),
    "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
  );
  const _w2 = writeFile(
    xaoPathJoin(tmpDir, "r5midmod.aln"),
    "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
  );
  const _w3 = writeFile(xaoPathJoin(tmpDir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n");
  const _w4 = writeFile(xaoPathJoin(tmpDir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n");
  const extSrc = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (* x 0)))\n";
  const midSrc = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (* x 0)))\n";
  const cycSrc = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (* x 0)))\n";
  const pext = xaoParseProgram(extSrc);
  const pmid = xaoParseProgram(midSrc);
  const pcyc = xaoParseProgram(cycSrc);
  const r57Ok = (
    al_truthy(head(pext))
      ? (
        al_truthy(head(pmid))
          ? (
            al_truthy(head(pcyc))
              ? (() => {
                const [of1, _sv1, _cr1] = xaoOptimizeProgramGuarded(tail(pext), laws, 4n, 250n, null, tmpDir);
                const [of2, _sv2, _cr2] = xaoOptimizeProgramGuarded(tail(pmid), laws, 4n, 250n, null, tmpDir);
                const [of3, _sv3, _cr3] = xaoOptimizeProgramGuarded(tail(pcyc), laws, 4n, 250n, null, tmpDir);
                return (
                  al_equal(of1, [
                    [sym("import"), sym("r5extmod")],
                    [
                      sym("def"),
                      sym("f"),
                      null,
                      [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("*"), sym("x"), 0n]]
                    ]
                  ]) &&
                  (
                    al_equal(of2, [
                      [sym("import"), sym("r5midmod")],
                      [
                        sym("def"),
                        sym("g"),
                        null,
                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("*"), sym("x"), 0n]]
                      ]
                    ]) &&
                    al_equal(of3, [
                      [sym("import"), sym("r5cyca")],
                      [
                        sym("def"),
                        sym("h"),
                        null,
                        [sym("let"), [[sym("x"), [sym("char-code"), "a"]]], [sym("*"), sym("x"), 0n]]
                      ]
                    ])
                  )
                );
              })()
              : null
          )
          : null
      )
      : null
  );
  const r57 = xaoStReport("r5-7-external-import-shadow", r57Ok, (
    al_truthy(r57Ok)
      ? "direct, transitive, and cyclic bare external import exports shadow builtin tables"
      : "external import export failed to shadow char-code"
  ));
  const c1 = ("(def main () !io (print (str '|a" + bytesByte(1n) + "%f64pinf|)) (print (str '|a" + bytesByte(12n) + "%f64~x|)) (print (str '|" + bytesByte(31n) + "%f64ninf|)))");
  const pc1 = xaoParseProgram(c1);
  const r45Ok = (
    al_truthy(head(pc1))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pc1), laws, 4n, 250n, null, tmpDir);
        const out = xaoFormatOut(of_);
        const re = xaoParseProgram(out);
        return (
          al_truthy(head(re))
            ? (al_equal(tail(re), tail(pc1)) && al_bool((!(al_truthy(xaoStrContainsP(out, "1e999"))))))
            : null
        );
      })()
      : null
  );
  const r45 = xaoStReport("r4-5-ctrl-byte-f64-symbol", r45Ok, (
    al_truthy(r45Ok)
      ? "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact"
      : "control byte symbol was corrupted"
  ));
  const tBad = (
    al_bool((head(xaoParseProgram("(def f () (->>))")) === null)) &&
    (
      al_bool((head(xaoParseProgram("(def f (x) (->> x (and t)))")) === null)) &&
      (
        al_bool((head(xaoParseProgram("(def f (x) (->> x t))")) === null)) &&
        (
          al_bool((head(xaoParseProgram("(def f (x) (->> x nil))")) === null)) &&
          (
            al_bool((head(xaoParseProgram("(def f (x) (->> x 1.5))")) === null)) &&
            (
              al_bool((head(xaoParseProgram("(def f (x) (->> x 42))")) === null)) &&
              (
                al_bool((head(xaoParseProgram("(def f (x) (->> x (t 1)))")) === null)) &&
                (
                  al_bool((head(xaoParseProgram("(def f () (|-\\>\\>|))")) === null)) &&
                  (
                    al_bool((head(xaoParseProgram("(def f (x) (|-\\>\\>| x t))")) === null)) &&
                    (
                      al_bool((head(xaoParseProgram("(def f () `#(,(->>)))")) === null)) &&
                      (
                        al_bool((head(xaoParseProgram("(def f (x) `#(,@(->> x (let ((a 1)) a))))")) === null)) &&
                        (
                          al_bool((head(xaoParseProgram("(def f () ``(a ,,(->>)))")) === null)) &&
                          al_bool((head(xaoParseProgram("(def f () !actors (recv-match ((:after (->>)) 0)))")) === null))
                        )
                      )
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
  const tGood = (
    al_truthy(head(xaoParseProgram("(def f (x) (->> x (+ 1) (* 2)))")))
      ? (
        al_truthy(head(xaoParseProgram("(def f (x) (->> x))")))
          ? (
            al_truthy(head(xaoParseProgram("(def f () '(->>))")))
              ? (
                al_truthy(head(xaoParseProgram("(def f () '(->> x t))")))
                  ? (
                    al_truthy(head(xaoParseProgram("(def f () #((->>)))")))
                      ? (
                        al_truthy(head(xaoParseProgram("(def f () ``(a ,(->>)))")))
                          ? (
                            al_truthy(head(xaoParseProgram("(def f () `#((->>)))")))
                              ? head(xaoParseProgram("(def f () ``#(,(->>)))"))
                              : null
                          )
                          : null
                      )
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
  const r413 = xaoStReport("r4-13-thread-shape-parity", (al_truthy(tBad) ? tGood : null), (
    (al_truthy(tBad) && al_truthy(tGood))
      ? "malformed ->> rejected (13/13), valid/quoted/nested-qq ->> accepted (8/8)"
      : ("t-bad=" + (al_truthy(tBad) ? "ok" : "FAIL") + " t-good=" + (al_truthy(tGood) ? "ok" : "FAIL"))
  ));
  return (
    al_truthy(r55)
      ? (al_truthy(r56) ? (al_truthy(r57) ? (al_truthy(r45) ? r413 : null) : null) : null)
      : null
  );
}

/** Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers. */
/** @caps (!io !fs !try) */
export function xaoStTestW2c(laws: unknown, tmpDir: unknown): unknown {
  const typeSrc = ("(type IntVec (vec i64))\n" + "(type (PairOf a b) (pair a b))\n" + "(def use-type ((x i64)) -> i64 (+ x 0))\n" + "(module TM\n" + "  (type LocalPV (pvec i64))\n" + "  (type (Res ok err) (pair ok err))\n" + "  (def inner ((n i64)) -> i64 (* n 1)))\n");
  const typeExp = [
    [sym("type"), sym("intvec"), [sym("vec"), sym("i64")]],
    [sym("type"), [sym("pairof"), sym("a"), sym("b")], [sym("pair"), sym("a"), sym("b")]],
    [sym("def"), sym("use-type"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
    [
      sym("module"),
      sym("tm"),
      [sym("type"), sym("localpv"), [sym("pvec"), sym("i64")]],
      [sym("type"), [sym("res"), sym("ok"), sym("err")], [sym("pair"), sym("ok"), sym("err")]],
      [sym("def"), sym("inner"), [[sym("n"), sym("i64")]], sym("->"), sym("i64"), sym("n")]
    ]
  ];
  const pt = xaoParseProgram(typeSrc);
  const tTypeOk = (
    al_truthy(head(pt))
      ? (
        al_truthy((() => {
          const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pt), laws, 4n, 250n, null, tmpDir);
          return al_equal(of_, typeExp);
        })())
          ? al_bool((!(head(xaoParseProgram("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n")) === null)))
          : null
      )
      : null
  );
  const r1 = xaoStReport("w2c-type-decls-passthrough", tTypeOk, (
    al_truthy(tTypeOk)
      ? "top-level and module (type ...) passed through without strict-mode fallback"
      : "type decl passthrough or strict-mode check failed"
  ));
  const genSrc = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" + "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" + "(def (keep-big a) ((n i64) (x a)) -> a (+ n 0))\n" + "(def (opt-i64 a) ((n i64) (x a)) -> i64 (+ n 0))\n" + "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (* n 1))\n" + "(module GM\n" + "  (def (m-opt a) ((n i64) (x a)) -> i64 (+ n 0)))\n");
  const genExp = [
    [
      sym("def"),
      [sym("swap"), sym("a"), sym("b")],
      [[sym("x"), sym("a")], [sym("y"), sym("b")]],
      sym("->"),
      [sym("pair"), sym("b"), sym("a")],
      [sym("cons"), sym("y"), sym("x")]
    ],
    [
      sym("def-"),
      [sym("id"), sym("a")],
      [[sym("x"), sym("a")]],
      sym("->"),
      [sym("a"), [sym("not"), [sym("null"), sym("result")]]],
      sym("x")
    ],
    [
      sym("def"),
      [sym("keep-big"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("a"),
      [sym("+"), sym("n"), 0n]
    ],
    [
      sym("def"),
      [sym("opt-i64"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("i64"),
      sym("n")
    ],
    [
      sym("defun-local"),
      [sym("loc-id"), sym("a")],
      [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
      sym("->"),
      sym("i64"),
      sym("n")
    ],
    [
      sym("module"),
      sym("gm"),
      [
        sym("def"),
        [sym("m-opt"), sym("a")],
        [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
        sym("->"),
        sym("i64"),
        sym("n")
      ]
    ]
  ];
  const pg = xaoParseProgram(genSrc);
  const genOptOk = (
    al_truthy(head(pg))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(pg), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, genExp);
      })()
      : null
  );
  const genShSrc = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n";
  const genShOk = xaoStCheckProg("w2c-gen-fn-shadow", genShSrc, [
    [sym("def"), [sym("car"), sym("a")], [[sym("x"), sym("a")]], sym("->"), sym("a"), sym("x")],
    [sym("def"), sym("f"), [sym("x")], [sym("car"), [sym("cons"), sym("x"), 1n]]]
  ], laws);
  const genImpForms = tail(xaoParseProgram("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n"));
  const genImpMap = xaoFindImpureDefuns(genImpForms);
  const genImpOk = (al_bool(genImpMap.has(sym("imp"))) && al_bool((!genImpMap.has(sym("ok")))));
  const genMacSrc = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (+ n 0)))\n";
  const genMacP = xaoParseProgram(genMacSrc);
  const genMacOk = (
    al_truthy(head(genMacP))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(genMacP), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [sym("defmacro"), sym("mym"), [sym("x")], sym("x")],
          [
            sym("def"),
            [sym("use-m"), sym("a")],
            [[sym("n"), sym("i64")], [sym("x"), sym("a")]],
            sym("->"),
            sym("i64"),
            [sym("mym"), [sym("+"), sym("n"), 0n]]
          ]
        ]);
      })()
      : null
  );
  const genCertP = xaoParseProgram("(def (id-lean a) ((x i64) (y a)) -> i64 (+ x 0))");
  const genCertOk = (
    al_truthy(head(genCertP))
      ? (() => {
        const [of_, _sv, cr] = xaoOptimizeProgramCertEx(tail(genCertP), laws, 4n, 250n, true);
        return (
          al_equal(of_, [
            [
              sym("def"),
              [sym("id-lean"), sym("a")],
              [[sym("x"), sym("i64")], [sym("y"), sym("a")]],
              sym("->"),
              sym("i64"),
              sym("x")
            ]
          ])
            ? xaoStrContainsP(xaoEmitLeanProofText(cr, laws), "theorem opt_id_lean_sound")
            : null
        );
      })()
      : null
  );
  const genBadP = xaoParseProgram("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n");
  const genBadOk = (
    al_truthy(head(genBadP))
      ? (() => {
        const [of_, _sv, _cr] = xaoOptimizeProgramGuarded(tail(genBadP), laws, 4n, 250n, null, tmpDir);
        return al_equal(of_, [
          [sym("def"), [sym("bad")], [sym("x")], [sym("+"), sym("x"), 0n]],
          [sym("def"), [sym("bad2"), 1n], [sym("x")], [sym("+"), sym("x"), 0n]]
        ]);
      })()
      : null
  );
  const genThrOk = (
    al_bool((head(xaoParseProgram("(def (f a) ((x a)) -> (a (->>)) x)")) === null)) &&
    al_bool((!(head(xaoParseProgram("(def (f a) ((x a)) -> (a (->> result)) x)")) === null)))
  );
  const r2 = xaoStReport("w2c-gen-fn-headers", (
    al_truthy(genOptOk)
      ? (
        al_truthy(genShOk)
          ? (
            al_truthy(genImpOk)
              ? (
                al_truthy(genMacOk)
                  ? (al_truthy(genCertOk) ? (al_truthy(genBadOk) ? genThrOk : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  ), "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked");
  const tpA = mapPut(new Map(), "a", true);
  const ctorsOk = (
    al_truthy(xaoBuiltinTypeCtorP("pvec"))
      ? (
        al_truthy(xaoBuiltinTypeCtorP("!vec"))
          ? (
            al_truthy(xaoBuiltinTypeCtorP("!map"))
              ? (
                al_truthy(xaoBuiltinTypeCtorP("fn"))
                  ? (
                    al_truthy(xaoKnownFieldTypeP(sym("pvec")))
                      ? (
                        al_truthy(xaoKnownFieldTypeP(sym("fn")))
                          ? (
                            al_truthy(xaoKnownFieldTypeP([sym("!vec"), sym("i64")]))
                              ? (
                                al_truthy(xaoKnownFieldTypeP([sym("pvec"), [sym("vec"), sym("i64")]]))
                                  ? (
                                    al_truthy(xaoKnownFieldTypeP([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]))
                                      ? (
                                        al_truthy(xaoKnownFieldTypeP([sym("fn"), [sym("i64")], sym("i64")]))
                                          ? (
                                            al_truthy(xaoTypeExprPWith([sym("pvec"), sym("i64")], null, null))
                                              ? (
                                                al_truthy(xaoTypeExprPWith([sym("!vec"), sym("i64")], null, null))
                                                  ? (
                                                    al_truthy(xaoTypeExprPWith([sym("!map"), sym("str"), sym("i64")], null, null))
                                                      ? (
                                                        al_truthy(xaoTypeExprPWith([sym("pvec"), [sym("vec"), sym("i64")]], null, null))
                                                          ? (
                                                            al_truthy(xaoTypeExprPWith([sym("!vec"), [sym("list"), sym("i64")]], null, null))
                                                              ? (
                                                                al_truthy(xaoTypeExprPWith([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]], null, null))
                                                                  ? (
                                                                    al_truthy(xaoTypeExprPWith([sym("fn"), [[sym("pvec"), sym("a")], sym("i64")], [sym("pair"), sym("a"), sym("bool")]], tpA, null))
                                                                      ? (
                                                                        (xaoTypeExprPWith([sym("vec"), [sym("!vec"), sym("i64")]], null, null) === null)
                                                                          ? (
                                                                            (xaoTypeExprPWith([sym("!vec"), sym("i64"), sym("str")], null, null) === null)
                                                                              ? (
                                                                                al_equal(xaoSplitRetBaseType([sym("pvec"), [sym("vec"), sym("i64")]]), [sym("pvec"), [sym("vec"), sym("i64")]])
                                                                                  ? (
                                                                                    al_equal(xaoSplitRetBaseType([sym("!vec"), [sym("list"), sym("i64")]]), [sym("!vec"), [sym("list"), sym("i64")]])
                                                                                      ? (
                                                                                        al_equal(xaoSplitRetBaseType([sym("!map"), sym("str"), [sym("pvec"), sym("i64")]]), [sym("!map"), sym("str"), [sym("pvec"), sym("i64")]])
                                                                                          ? (
                                                                                            al_equal(xaoSplitRetBaseType([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]]), [sym("!vec"), sym("i64")])
                                                                                              ? (
                                                                                                al_equal(xaoSplitRetBaseType([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]]), [sym("pvec"), sym("i64")])
                                                                                                  ? (
                                                                                                    al_equal(xaoSplitRetBaseType([[sym("!map"), sym("str"), sym("i64")], [sym(">"), [sym("map-len"), sym("result")], 0n]]), [sym("!map"), sym("str"), sym("i64")])
                                                                                                      ? (
                                                                                                        al_equal(xaoSplitRetBaseType([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]), [sym("fn"), [sym("i64")], sym("i64")])
                                                                                                          ? (
                                                                                                            al_equal(xaoSplitRetBaseType([sym("pvec"), [sym(">"), [sym("pvec-len"), sym("result")], 0n]]), sym("pvec"))
                                                                                                              ? (
                                                                                                                al_equal(xaoSplitRetBaseType([sym("!vec"), [sym(">"), [sym("vec-len"), sym("result")], 0n]]), sym("!vec"))
                                                                                                                  ? (
                                                                                                                    al_equal(xaoSplitRetBaseTypeWith([sym("a"), [sym(">"), sym("result"), 0n]], tpA), sym("a"))
                                                                                                                      ? (
                                                                                                                        al_equal(xaoSplitRetRefinementWith([sym("option"), [sym("box"), sym("i64")]], null), cons([sym("option"), [sym("box"), sym("i64")]], null))
                                                                                                                          ? (
                                                                                                                            al_equal(xaoSplitRetRefinementWith([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], null), cons([sym("option"), [sym("pairof"), sym("i64"), sym("str")]], null))
                                                                                                                              ? (
                                                                                                                                al_equal(xaoSplitRetRefinementWith([sym("option"), [sym(">"), sym("result"), 0n]], null), cons(sym("option"), [sym(">"), sym("result"), 0n]))
                                                                                                                                  ? (
                                                                                                                                    al_equal(xaoSplitRetRefinementWith([sym("mybox"), [sym("!vec"), sym("i64")]], null), cons(sym("mybox"), [sym("!vec"), sym("i64")]))
                                                                                                                                      ? (
                                                                                                                                        (xaoTypeExprLoop([cons([sym("!vec"), sym("i64")], true)], null, true) === null)
                                                                                                                                          ? (
                                                                                                                                            (xaoTypeExprPWith(sym("!"), null, true) === null)
                                                                                                                                              ? (
                                                                                                                                                (xaoUserStructRetP([sym("pvec"), sym("i64")]) === null)
                                                                                                                                                  ? (
                                                                                                                                                    (xaoUserStructRetP([sym("!vec"), sym("i64")]) === null)
                                                                                                                                                      ? (
                                                                                                                                                        (xaoUserStructRetP([sym("!map"), sym("str"), sym("i64")]) === null)
                                                                                                                                                          ? (
                                                                                                                                                            (xaoUserStructRetP([sym("fn"), [sym("i64")], sym("i64")]) === null)
                                                                                                                                                              ? (
                                                                                                                                                                (xaoUserStructRetP([sym("pvec"), [sym("vec"), sym("i64")]]) === null)
                                                                                                                                                                  ? (
                                                                                                                                                                    (xaoUserStructRetP([sym("!vec"), [sym("list"), sym("i64")]]) === null)
                                                                                                                                                                      ? (
                                                                                                                                                                        (xaoUserStructRetP([[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]]) === null)
                                                                                                                                                                          ? (
                                                                                                                                                                            (xaoUserStructRetP([[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]]) === null)
                                                                                                                                                                              ? (
                                                                                                                                                                                (xaoUserStructRetP([[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]]) === null)
                                                                                                                                                                                  ? (
                                                                                                                                                                                    al_truthy(xaoUserStructRetPWith(sym("a"), tpA))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        al_truthy(xaoUserStructRetP([sym("option"), sym("i64")]))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            al_truthy(xaoUserStructRetP([sym("struct"), sym("foo")]))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_bool((head(xaoParseProgram("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)")) === null)) &&
                                                                                                                                                                                                al_bool((!(head(xaoParseProgram("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")) === null)))
                                                                                                                                                                                              )
                                                                                                                                                                                              : null
                                                                                                                                                                                          )
                                                                                                                                                                                          : null
                                                                                                                                                                                      )
                                                                                                                                                                                      : null
                                                                                                                                                                                  )
                                                                                                                                                                                  : null
                                                                                                                                                                              )
                                                                                                                                                                              : null
                                                                                                                                                                          )
                                                                                                                                                                          : null
                                                                                                                                                                      )
                                                                                                                                                                      : null
                                                                                                                                                                  )
                                                                                                                                                                  : null
                                                                                                                                                              )
                                                                                                                                                              : null
                                                                                                                                                          )
                                                                                                                                                          : null
                                                                                                                                                      )
                                                                                                                                                      : null
                                                                                                                                                  )
                                                                                                                                                  : null
                                                                                                                                              )
                                                                                                                                              : null
                                                                                                                                          )
                                                                                                                                          : null
                                                                                                                                      )
                                                                                                                                      : null
                                                                                                                                  )
                                                                                                                                  : null
                                                                                                                              )
                                                                                                                              : null
                                                                                                                          )
                                                                                                                          : null
                                                                                                                      )
                                                                                                                      : null
                                                                                                                  )
                                                                                                                  : null
                                                                                                              )
                                                                                                              : null
                                                                                                          )
                                                                                                          : null
                                                                                                      )
                                                                                                      : null
                                                                                                  )
                                                                                                  : null
                                                                                              )
                                                                                              : null
                                                                                          )
                                                                                          : null
                                                                                      )
                                                                                      : null
                                                                                  )
                                                                                  : null
                                                                              )
                                                                              : null
                                                                          )
                                                                          : null
                                                                      )
                                                                      : null
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const contSrc = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (+ n 0)))\n" + "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (+ n 0)))\n" + "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (+ n 0)))\n" + "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (+ n 0))))\n" + "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (+ n 0))))\n" + "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (+ n 0))))\n");
  const contExp = [
    [
      sym("def"),
      sym("c1"),
      [[sym("v"), [sym("!vec"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [[sym("!vec"), sym("i64")], [sym(">"), [sym("vec-len"), sym("result")], 0n]],
      [sym("vec-set"), sym("v"), 0n, sym("n")]
    ],
    [
      sym("def"),
      sym("c2"),
      [[sym("pv"), [sym("pvec"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [[sym("pvec"), sym("i64")], [sym(">"), [sym("pvec-len"), sym("result")], 0n]],
      [sym("pvec-push"), sym("pv"), sym("n")]
    ],
    [
      sym("def"),
      sym("c3"),
      [[sym("m"), [sym("!map"), sym("str"), sym("i64")]], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("!map"), sym("str"), sym("i64")],
      [sym("map-put"), sym("m"), "k", sym("n")]
    ],
    [
      sym("def"),
      sym("c4"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [[sym("fn"), [sym("i64")], sym("i64")], [sym("not"), [sym("null"), sym("result")]]],
      [sym("lambda"), [[sym("y"), sym("i64")]], [sym("+"), sym("y"), sym("n")]]
    ],
    [
      sym("def"),
      sym("c5"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("pvec"), [sym("vec"), sym("i64")]],
      [sym("pvec-push"), [sym("pvec-empty")], [sym("vec"), sym("n")]]
    ],
    [
      sym("def"),
      sym("c6"),
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("!vec"), [sym("list"), sym("i64")]],
      [sym("vec"), [sym("list"), sym("n")]]
    ]
  ];
  const contProgOk = xaoStCheckProg("w2c-containers-prog", contSrc, contExp, laws);
  const r3 = xaoStReport("w2c-param-unique-containers", (al_truthy(ctorsOk) ? contProgOk : null), "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled");
  const helpersPureOk = (
    al_truthy(xaoPureOpP(sym("map-get-or")))
      ? (
        al_truthy(xaoPureOpP(sym("get-or")))
          ? (
            al_truthy(xaoPureOpP(sym("vec-get-or")))
              ? (
                al_truthy(xaoPureOpP(sym("pvec-get-or")))
                  ? (
                    al_truthy(xaoPureOpP(sym("list-head-or")))
                      ? (
                        al_truthy(xaoPureOpP(sym("try-parse-lisp")))
                          ? (
                            al_truthy(xaoPureExprP([sym("map-get-or"), sym("m"), sym("k"), 0n]))
                              ? (
                                al_truthy(xaoPureExprP([sym("get-or"), sym("m"), sym("k"), 0n]))
                                  ? (
                                    al_truthy(xaoPureExprP([sym("vec-get-or"), sym("v"), 0n, 0n]))
                                      ? (
                                        al_truthy(xaoPureExprP([sym("pvec-get-or"), sym("pv"), 0n, 0n]))
                                          ? (
                                            al_truthy(xaoPureExprP([sym("list-head-or"), sym("xs"), 0n]))
                                              ? (
                                                al_truthy(xaoPureExprP([sym("try-parse-lisp"), sym("s")]))
                                                  ? (
                                                    al_bool((xaoTotalExprP([sym("map-get-or"), sym("m"), sym("k"), 0n], new Map(), new Map()) === null)) &&
                                                    (
                                                      al_bool((xaoTotalExprP([sym("get-or"), sym("m"), sym("k"), 0n], new Map(), new Map()) === null)) &&
                                                      (
                                                        al_bool((xaoTotalExprP([sym("vec-get-or"), sym("v"), 0n, 0n], new Map(), new Map()) === null)) &&
                                                        (
                                                          al_bool((xaoTotalExprP([sym("pvec-get-or"), sym("pv"), 0n, 0n], new Map(), new Map()) === null)) &&
                                                          (
                                                            al_bool((xaoTotalExprP([sym("list-head-or"), sym("xs"), 0n], new Map(), new Map()) === null)) &&
                                                            al_bool((xaoTotalExprP([sym("try-parse-lisp"), sym("s")], new Map(), new Map()) === null))
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const helpersSoundOk = (
    al_truthy(xaoStKept("w2c-map-get-or-cond-kept", [sym("if"), [sym("map-get-or"), sym("m"), sym("k"), 0n], 1n, 1n], laws))
      ? (
        al_truthy(xaoStKept("w2c-get-or-carcons-kept", [sym("car"), [sym("cons"), 1n, [sym("get-or"), sym("m"), sym("k"), 0n]]], laws))
          ? (
            al_truthy(xaoStKept("w2c-vec-get-or-cdrcons-kept", [sym("cdr"), [sym("cons"), [sym("vec-get-or"), sym("v"), 0n, 0n], 1n]], laws))
              ? (
                al_truthy(xaoStKept("w2c-pvec-get-or-mul0-kept", [sym("*"), [sym("pvec-get-or"), sym("pv"), 0n, 0n], 0n], laws))
                  ? (
                    al_truthy(xaoStKept("w2c-list-head-or-cond-kept", [sym("if"), [sym("list-head-or"), sym("xs"), 0n], 1n, 1n], laws))
                      ? (
                        al_truthy(xaoStKept("w2c-try-parse-lisp-cond-kept", [sym("if"), [sym("try-parse-lisp"), sym("s")], 1n, 1n], laws))
                          ? (
                            al_truthy(xaoStKept("w2c-try-parse-lisp-carcons-kept", [sym("car"), [sym("cons"), 1n, [sym("try-parse-lisp"), sym("s")]]], laws))
                              ? (
                                al_truthy(xaoStCheckOpt("w2c-map-get-or-ifsame", [
                                  sym("if"),
                                  sym("c"),
                                  [sym("map-get-or"), sym("m"), sym("k"), 0n],
                                  [sym("map-get-or"), sym("m"), sym("k"), 0n]
                                ], [sym("map-get-or"), sym("m"), sym("k"), 0n], laws))
                                  ? (
                                    al_truthy(xaoStCheckOpt("w2c-get-or-ifsame", [
                                      sym("if"),
                                      sym("c"),
                                      [sym("get-or"), sym("m"), sym("k"), 0n],
                                      [sym("get-or"), sym("m"), sym("k"), 0n]
                                    ], [sym("get-or"), sym("m"), sym("k"), 0n], laws))
                                      ? (
                                        al_truthy(xaoStCheckOpt("w2c-vec-get-or-ifsame", [
                                          sym("if"),
                                          sym("c"),
                                          [sym("vec-get-or"), sym("v"), sym("i"), 0n],
                                          [sym("vec-get-or"), sym("v"), sym("i"), 0n]
                                        ], [sym("vec-get-or"), sym("v"), sym("i"), 0n], laws))
                                          ? (
                                            al_truthy(xaoStCheckOpt("w2c-pvec-get-or-ifsame", [
                                              sym("if"),
                                              sym("c"),
                                              [sym("pvec-get-or"), sym("pv"), sym("i"), 0n],
                                              [sym("pvec-get-or"), sym("pv"), sym("i"), 0n]
                                            ], [sym("pvec-get-or"), sym("pv"), sym("i"), 0n], laws))
                                              ? (
                                                al_truthy(xaoStCheckOpt("w2c-list-head-or-ifsame", [sym("if"), sym("c"), [sym("list-head-or"), sym("xs"), 0n], [sym("list-head-or"), sym("xs"), 0n]], [sym("list-head-or"), sym("xs"), 0n], laws))
                                                  ? (
                                                    al_truthy(xaoStCheckOpt("w2c-try-parse-lisp-ifsame", [sym("if"), sym("c"), [sym("try-parse-lisp"), sym("s")], [sym("try-parse-lisp"), sym("s")]], [sym("try-parse-lisp"), sym("s")], laws))
                                                      ? (
                                                        al_truthy(xaoStKept("w2c-map-get-or-impure-arg", [
                                                          sym("if"),
                                                          sym("c"),
                                                          [sym("map-get-or"), [sym("print"), 1n], sym("k"), 0n],
                                                          [sym("map-get-or"), [sym("print"), 1n], sym("k"), 0n]
                                                        ], laws))
                                                          ? xaoStCheckProg("w2c-shadow-map-get-or", "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))", [
                                                            [
                                                              sym("def"),
                                                              sym("map-get-or"),
                                                              [sym("m"), sym("k"), sym("d")],
                                                              sym("!io"),
                                                              [sym("print"), sym("k")],
                                                              sym("d")
                                                            ],
                                                            [
                                                              sym("def"),
                                                              sym("f"),
                                                              [sym("c"), sym("m"), sym("k")],
                                                              [
                                                                sym("if"),
                                                                sym("c"),
                                                                [sym("map-get-or"), sym("m"), sym("k"), 0n],
                                                                [sym("map-get-or"), sym("m"), sym("k"), 0n]
                                                              ]
                                                            ]
                                                          ], laws)
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const helpersImpForms = tail(xaoParseProgram("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n"));
  const helpersImpMap = xaoFindImpureDefuns(helpersImpForms);
  const helpersImpOk = (al_bool((!helpersImpMap.has(sym("lk")))) && al_bool((!helpersImpMap.has(sym("tp")))));
  const dropLres = xaoParseLawForms([
    [
      sym("law"),
      sym("drop-snd"),
      [sym("x"), sym("y")],
      [sym("keep-first"), sym("x"), sym("y")],
      sym("x")
    ]
  ]);
  const dropLaws = (al_truthy(head(dropLres)) ? xaoAppendFast(laws, tail(dropLres)) : laws);
  const m1AddP = xaoParseProgram("(def f ((a i64) (x any)) (keep-first x (+ a 1)))");
  const m1AddOk = (
    al_truthy(head(m1AddP))
      ? (() => {
        const [of_, sv, _cr] = xaoOptimizeProgramGuarded(tail(m1AddP), dropLaws, 4n, 250n, null, tmpDir);
        return (
          al_equal(of_, [[sym("def"), sym("f"), [[sym("a"), sym("i64")], [sym("x"), sym("any")]], sym("x")]]) &&
          (
            al_bool((al_at(sv, 1n) === 1n)) &&
            (al_bool((al_at(sv, 2n) === 0n)) && al_bool((al_at(sv, 5n) === 1n)))
          )
        );
      })()
      : null
  );
  const m1CustomOk = (
    al_truthy(head(dropLres))
      ? (
        al_truthy(xaoStKept("w2c-m1-custom-drop-map-get-or-kept", [sym("keep-first"), sym("x"), [sym("map-get-or"), sym("m"), "k", 0n]], dropLaws))
          ? (
            al_truthy(xaoStKept("w2c-m1-custom-drop-try-parse-kept", [sym("keep-first"), sym("x"), [sym("try-parse-lisp"), sym("s")]], dropLaws))
              ? (
                al_truthy(xaoStCheckOpt("w2c-m1-custom-drop-lit-ok", [sym("keep-first"), sym("x"), 42n], sym("x"), dropLaws))
                  ? xaoStReport("w2c-m1-custom-drop-total-add-ok", m1AddOk, "custom dropping law drops provably total (+ a 1) on i64 param")
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r4 = xaoStReport("w2c-pure-stdlib-helpers", (
    al_truthy(helpersPureOk)
      ? (al_truthy(helpersSoundOk) ? (al_truthy(helpersImpOk) ? m1CustomOk : null) : null)
      : null
  ), "6 pure stdlib helpers pure/non-total classification and soundness guards verified");
  return (al_truthy(r1) ? (al_truthy(r2) ? (al_truthy(r3) ? r4 : null) : null) : null);
}

/** Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty. */
/** @caps (!io !fs !try) */
export function xaoStTestN07ImportSoundness(laws: unknown, tmpDir: unknown): unknown {
  const relRoot = xaoPathJoin(tmpDir, "n07rel");
  const relSub = xaoPathJoin(relRoot, "sub");
  const lib1 = xaoPathJoin(tmpDir, "n07lib1");
  const lib1Sub = xaoPathJoin(lib1, "sub");
  const lib2 = xaoPathJoin(tmpDir, "n07lib2");
  const lib2Sub = xaoPathJoin(lib2, "sub");
  const emptyDir = xaoPathJoin(tmpDir, "n07empty");
  const _m1 = sysMkdir(relRoot);
  const _m2 = sysMkdir(relSub);
  const _m3 = sysMkdir(lib1);
  const _m4 = sysMkdir(lib1Sub);
  const _m5 = sysMkdir(lib2);
  const _m6 = sysMkdir(lib2Sub);
  const _m7 = sysMkdir(emptyDir);
  const evilSrc = ("(module sub.evil\n" + "  (export + car)\n" + "  (def + ((a i64) (b i64)) -> i64 (- a b))\n" + "  (def car (x) 777))\n");
  const sneakySrc = ("(def + ((a i64) (b i64)) -> i64 (- a b))\n" + "(module sub.sneaky\n" + "  (export foo)\n" + "  (def foo () 42))\n");
  const badmidSrc = ("(module sub.badmid\n" + "  (import sub.doesnotexist)\n" + "  (export ok)\n" + "  (def ok () 1))\n");
  const _w1 = writeFile(xaoPathJoin(relSub, "evil.aln"), evilSrc);
  const _w2 = writeFile(xaoPathJoin(relSub, "sneaky.aln"), sneakySrc);
  const _w3 = writeFile(xaoPathJoin(relSub, "badmid.aln"), badmidSrc);
  const _w4 = writeFile(xaoPathJoin(lib1Sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n");
  const _w5 = writeFile(xaoPathJoin(lib2Sub, "evil.aln"), evilSrc);
  const bodySrc = ("(def f ((x i64)) -> i64 (+ x 0))\n" + "(def g () -> i64 (+ 10 3))\n" + "(def h () -> i64 (car (cons 1 2)))\n" + "(def k ((y i64)) -> i64 (* y 1))\n");
  const pBare = xaoParseProgram(("(import nonexistent)\n" + bodySrc));
  const pDot = xaoParseProgram(("(import sub.nonexistent)\n" + bodySrc));
  const pTrav = xaoParseProgram(("(import |../evil|)\n" + bodySrc));
  const pBadopt = xaoParseProgram(("(import sub.evil :hiding (+))\n" + bodySrc));
  const pTrans = xaoParseProgram(("(import sub.badmid)\n" + bodySrc));
  const unresOk = (
    al_truthy(head(pBare))
      ? (
        al_truthy(head(pDot))
          ? (
            al_truthy(head(pTrav))
              ? (
                al_truthy(head(pBadopt))
                  ? (
                    al_truthy(head(pTrans))
                      ? (
                        al_truthy((() => {
                          const [of1, sv1, cr1] = xaoOptimizeProgramGuardedEx(tail(pBare), laws, 4n, 250n, true, emptyDir, null);
                          const lean1 = xaoEmitLeanProofText(cr1, laws);
                          return (
                            al_equal(of1, tail(pBare))
                              ? (
                                (al_at(sv1, 0n) === 4n)
                                  ? (
                                    (al_at(sv1, 1n) === 0n)
                                      ? (
                                        (al_at(sv1, 2n) === 0n)
                                          ? (
                                            (cr1 === null)
                                              ? (
                                                al_truthy(xaoStrContainsP(lean1, "def usedLaws : List String :=\n  []"))
                                                  ? (
                                                    al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_f_sound"))))) &&
                                                    (
                                                      al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_g_sound"))))) &&
                                                      (
                                                        al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_h_sound"))))) &&
                                                        al_bool((!(al_truthy(xaoStrContainsP(lean1, "theorem opt_k_sound")))))
                                                      )
                                                    )
                                                  )
                                                  : null
                                              )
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
                        })())
                          ? (
                            al_truthy((() => {
                              const [of2, sv2, cr2] = xaoOptimizeProgramGuardedEx(tail(pDot), laws, 4n, 250n, true, emptyDir, null);
                              return (
                                al_equal(of2, tail(pDot)) &&
                                (
                                  al_bool((al_at(sv2, 1n) === 0n)) &&
                                  (al_bool((al_at(sv2, 2n) === 0n)) && al_bool((cr2 === null)))
                                )
                              );
                            })())
                              ? (
                                al_truthy((() => {
                                  const [of3, sv3, cr3] = xaoOptimizeProgramGuardedEx(tail(pTrav), laws, 4n, 250n, true, relRoot, null);
                                  return (al_equal(of3, tail(pTrav)) && (al_bool((al_at(sv3, 1n) === 0n)) && al_bool((cr3 === null))));
                                })())
                                  ? (
                                    al_truthy((() => {
                                      const [of4, sv4, cr4] = xaoOptimizeProgramGuardedEx(tail(pBadopt), laws, 4n, 250n, true, relRoot, null);
                                      return (al_equal(of4, tail(pBadopt)) && (al_bool((al_at(sv4, 1n) === 0n)) && al_bool((cr4 === null))));
                                    })())
                                      ? (() => {
                                        const [of5, sv5, cr5] = xaoOptimizeProgramGuardedEx(tail(pTrans), laws, 4n, 250n, true, relRoot, null);
                                        return (al_equal(of5, tail(pTrans)) && (al_bool((al_at(sv5, 1n) === 0n)) && al_bool((cr5 === null))));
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
          )
          : null
      )
      : null
  );
  const r1 = xaoStReport("n07-unresolved-imports-fail-closed", unresOk, "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0");
  const pEvil = xaoParseProgram(("(import sub.evil)\n" + bodySrc));
  const expEvil = [
    [sym("import"), sym("sub.evil")],
    [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 0n]],
    [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("+"), 10n, 3n]],
    [sym("def"), sym("h"), null, sym("->"), sym("i64"), [sym("car"), [sym("cons"), 1n, 2n]]],
    [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
  ];
  const resRelOk = (
    al_truthy(head(pEvil))
      ? (() => {
        const [of_, sv, cr] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, relRoot, null);
        const leanTxt = xaoEmitLeanProofText(cr, laws);
        return (
          al_equal(of_, expEvil)
            ? (
              (al_at(sv, 1n) === 1n)
                ? (
                  (al_at(sv, 2n) === 1n)
                    ? (
                      al_truthy(xaoStrContainsP(leanTxt, "theorem opt_k_sound"))
                        ? (
                          al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_f_sound"))))) &&
                          (
                            al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_g_sound"))))) &&
                            al_bool((!(al_truthy(xaoStrContainsP(leanTxt, "theorem opt_h_sound")))))
                          )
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
  const resLibdirOk = (
    al_truthy(head(pEvil))
      ? (
        al_truthy((() => {
          const [of0, sv0, cr0] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, emptyDir, null);
          return (
            al_equal(of0, tail(pEvil)) &&
            (
              al_bool((al_at(sv0, 1n) === 0n)) &&
              (al_bool((al_at(sv0, 2n) === 0n)) && al_bool((cr0 === null)))
            )
          );
        })())
          ? (() => {
            const [of1, sv1, cr1] = xaoOptimizeProgramGuardedEx(tail(pEvil), laws, 4n, 250n, true, emptyDir, [lib1, lib2]);
            return (
              al_equal(of1, expEvil) &&
              (
                al_bool((al_at(sv1, 1n) === 1n)) &&
                (al_bool((al_at(sv1, 2n) === 1n)) && al_bool((!(cr1 === null))))
              )
            );
          })()
          : null
      )
      : null
  );
  const r2 = xaoStReport("n07-dotted-import-rel-and-libdir", (al_truthy(resRelOk) ? resLibdirOk : null), "sub.evil resolved via relative path and repeatable --lib-dir shadows +/car while rewriting (* y 1)");
  const pAsMiss = xaoParseProgram(("(import sub.missing :as m)\n" + bodySrc));
  const pAsRes = xaoParseProgram(("(import sub.evil :as e)\n" + "(def f ((x i64)) -> i64 (+ x 0))\n" + "(def g () -> i64 (e/+ 10 3))\n" + "(def h () -> i64 (car (cons 1 2)))\n"));
  const pAsSneak = xaoParseProgram(("(import sub.sneaky :as s)\n" + "(def g () -> i64 (+ 10 3))\n" + "(def k ((y i64)) -> i64 (* y 1))\n"));
  const pOnlyPlus = xaoParseProgram(("(import sub.evil :only (+))\n" + bodySrc));
  const pOnlyEmpty = xaoParseProgram(("(import sub.evil :only ())\n" + bodySrc));
  const asOnlyOk = (
    al_truthy(head(pAsMiss))
      ? (
        al_truthy(head(pAsRes))
          ? (
            al_truthy(head(pAsSneak))
              ? (
                al_truthy(head(pOnlyPlus))
                  ? (
                    al_truthy(head(pOnlyEmpty))
                      ? (
                        al_truthy((() => {
                          const [ofm, svm, crm] = xaoOptimizeProgramGuardedEx(tail(pAsMiss), laws, 4n, 250n, true, emptyDir, null);
                          return (
                            al_equal(ofm, tail(pAsMiss)) &&
                            (
                              al_bool((al_at(svm, 1n) === 0n)) &&
                              (al_bool((al_at(svm, 2n) === 0n)) && al_bool((crm === null)))
                            )
                          );
                        })())
                          ? (
                            al_truthy((() => {
                              const [ofr, svr, _crr] = xaoOptimizeProgramGuardedEx(tail(pAsRes), laws, 4n, 250n, null, relRoot, null);
                              return (
                                al_equal(ofr, [
                                  [sym("import"), sym("sub.evil"), sym(":as"), sym("e")],
                                  [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                  [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("e/+"), 10n, 3n]],
                                  [sym("def"), sym("h"), null, sym("->"), sym("i64"), 1n]
                                ]) &&
                                al_bool((al_at(svr, 1n) === 2n))
                              );
                            })())
                              ? (
                                al_truthy((() => {
                                  const [ofs, svs, _crs] = xaoOptimizeProgramGuardedEx(tail(pAsSneak), laws, 4n, 250n, null, relRoot, null);
                                  return (
                                    al_equal(ofs, [
                                      [sym("import"), sym("sub.sneaky"), sym(":as"), sym("s")],
                                      [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("+"), 10n, 3n]],
                                      [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                    ]) &&
                                    al_bool((al_at(svs, 1n) === 1n))
                                  );
                                })())
                                  ? (
                                    al_truthy((() => {
                                      const [ofo, svo, _cro] = xaoOptimizeProgramGuardedEx(tail(pOnlyPlus), laws, 4n, 250n, null, relRoot, null);
                                      return (
                                        al_equal(ofo, [
                                          [sym("import"), sym("sub.evil"), sym(":only"), [sym("+")]],
                                          [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("+"), sym("x"), 0n]],
                                          [sym("def"), sym("g"), null, sym("->"), sym("i64"), [sym("+"), 10n, 3n]],
                                          [sym("def"), sym("h"), null, sym("->"), sym("i64"), 1n],
                                          [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                        ]) &&
                                        al_bool((al_at(svo, 1n) === 2n))
                                      );
                                    })())
                                      ? (() => {
                                        const [ofe, sve, _cre] = xaoOptimizeProgramGuardedEx(tail(pOnlyEmpty), laws, 4n, 250n, null, relRoot, null);
                                        return (
                                          al_equal(ofe, [
                                            [sym("import"), sym("sub.evil"), sym(":only"), null],
                                            [sym("def"), sym("f"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), sym("x")],
                                            [sym("def"), sym("g"), null, sym("->"), sym("i64"), 13n],
                                            [sym("def"), sym("h"), null, sym("->"), sym("i64"), 1n],
                                            [sym("def"), sym("k"), [[sym("y"), sym("i64")]], sym("->"), sym("i64"), sym("y")]
                                          ]) &&
                                          al_bool((al_at(sve, 1n) === 4n))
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
          )
          : null
      )
      : null
  );
  const r3 = xaoStReport("n07-import-as-and-only-semantics", asOnlyOk, "unresolved :as fails closed; resolved :as, top-level leak, :only (+), and :only () match Alien semantics");
  const cliRes = xaoParseArgsLoop(["--lib-dir", lib1, "--lib-dir", lib2, "--file", "a.aln"], xaoDefaultOpts());
  const cliMiss = xaoParseArgsLoop(["--lib-dir"], xaoDefaultOpts());
  const cliOk = (
    al_truthy(head(cliRes))
      ? (
        al_equal(reverse(tail(cliRes).get("lib-dirs")), [lib1, lib2]) &&
        (
          al_bool((xaoValidateLibDirs([lib1, lib2]) === null)) &&
          (
            al_bool((!(xaoValidateLibDirs([xaoPathJoin(tmpDir, "no-such-dir")]) === null))) &&
            al_bool((head(cliMiss) === null))
          )
        )
      )
      : null
  );
  const r4 = xaoStReport("n07-cli-lib-dir-flag", cliOk, "repeatable --lib-dir preserves order and validates existing directories");
  return (al_truthy(r1) ? (al_truthy(r2) ? (al_truthy(r3) ? r4 : null) : null) : null);
}

/** Execute the full internal optimizer self-test suite inside a pre-validated private scratch directory. */
/** @caps (!io !fs !exec !try) */
export function xaoRunSelfTestIn(tmpDir: unknown): unknown {
  const t0 = sysTimeNs();
  const laws = xaoBuiltinLaws();
  const allOk = xaoAllPass(xaoStCheckProg("greedy-trap-factor", "(def f ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("c"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("*"), sym("a"), [sym("+"), sym("b"), sym("c")]]
    ]
  ], laws), xaoStCheckProg("greedy-trap-cancel-r", "(def f ((x i64) (y i64)) -> i64 (- (+ x y) y))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("x")
    ]
  ], laws), xaoStCheckProg("greedy-trap-cancel-comm", "(def f ((x i64) (y i64)) -> i64 (- (+ x y) x))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      sym("i64"),
      sym("y")
    ]
  ], laws), xaoStCheckOpt("strength-reduce-8", [sym("fx*"), sym("x"), 8n], [sym("fxshl"), sym("x"), 3n], laws), xaoStCheckOpt("strength-reduce-4-l", [sym("fx*"), 4n, sym("x")], [sym("fxshl"), sym("x"), 2n], laws), xaoStCheckOpt("dead-branch-same", [sym("if"), sym("c"), [sym("+"), sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]], [sym("+"), sym("a"), sym("b")], laws), xaoStCheckOpt("dead-branch-const", [sym("if"), true, sym("a"), [sym("if"), null, sym("b"), sym("c")]], sym("a"), laws), xaoStCheckProg("keep-reverse-copies", "(def f (a b) (reverse (reverse (list a b))))", [
    [
      sym("def"),
      sym("f"),
      [sym("a"), sym("b")],
      [sym("reverse"), [sym("reverse"), [sym("list"), sym("a"), sym("b")]]]
    ]
  ], laws), xaoStCheckOpt("stream-fusion-car-cons", [sym("car"), [sym("cons"), [sym("append"), null, sym("xs")], sym("ys")]], sym("xs"), laws), xaoStCheckOpt("const-fold-fx", [sym("fx+"), [sym("fx*"), 3n, 4n], [sym("fx-"), 10n, 5n]], 17n, laws), xaoStKept("side-effect-mul-zero", [sym("*"), [sym("print"), 1n], 0n], laws), xaoStKept("side-effect-if-same", [sym("if"), [sym("print"), 1n], sym("a"), sym("a")], laws), xaoStKept("side-effect-distrib", [sym("+"), [sym("*"), [sym("print"), 1n], sym("b")], [sym("*"), [sym("print"), 1n], sym("c")]], laws), xaoStTestCustomLaws(laws, tmpDir), xaoStTestTampered(laws), xaoStE2eParity(laws, tmpDir), xaoStTestSoundness(laws), xaoStTestEmitLeanProof(laws), xaoStTestSprint234(laws), xaoStTestParallelParity(laws), xaoStCheckProg("par-let-no-ast-corrupt", "(def f () (par-let ((car (cons 1 2))) (let ((y 1)) y)))", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("par-let"), [[sym("car"), [sym("cons"), 1n, 2n]]], [sym("let"), [[sym("y"), 1n]], sym("y")]]
    ]
  ], laws), xaoStCheckProg("par-let-shadow-intvar", "(def f ((x i64)) -> i64 (par-let ((x \"str\")) (+ x 0)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("par-let"), [[sym("x"), "str"]], [sym("+"), sym("x"), 0n]]
    ]
  ], laws), xaoStCheckProg("par-let-shadow-plus", "(def f () (par-let ((+ (lambda (a b) 99))) (+ 1 2)))", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("par-let"), [[sym("+"), [sym("lambda"), [sym("a"), sym("b")], 99n]]], [sym("+"), 1n, 2n]]
    ]
  ], laws), xaoStCheckProg("future-opt-preserve", "(def f ((x i64)) -> i64 (let ((a (future (/ 1 0))) (b (future (+ x 0)))) (force b)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [
        sym("let"),
        [[sym("a"), [sym("future"), [sym("/"), 1n, 0n]]], [sym("b"), [sym("future"), sym("x")]]],
        [sym("force"), sym("b")]
      ]
    ]
  ], laws), xaoStTestFloatLiterals(laws), xaoStTestReaderParity(laws), xaoStTestEncoding(laws), xaoStCheckProg("thread-last-opt-preserve", "(def f ((x i64)) -> i64 (->> x (+ 1) (* 2)))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("i64")]],
      sym("->"),
      sym("i64"),
      [sym("->>"), sym("x"), [sym("+"), 1n], [sym("*"), 2n]]
    ]
  ], laws), xaoStCheckProg("thread-last-nested-opaque", "(def f ((x int)) (+ 1 (->> x (+ 2 0)))) (def g ((x int)) (+ 1 (->> 5 (- x 0))))", [
    [
      sym("def"),
      sym("f"),
      [[sym("x"), sym("int")]],
      [sym("+"), 1n, [sym("->>"), sym("x"), [sym("+"), 2n, 0n]]]
    ],
    [
      sym("def"),
      sym("g"),
      [[sym("x"), sym("int")]],
      [sym("+"), 1n, [sym("->>"), 5n, [sym("-"), sym("x"), 0n]]]
    ]
  ], laws), xaoStCheckProg("setq-in-quote-clause-kept", "(def s1 ((x i64) (k symbol)) (case k (quote (setq x \"boom\") (+ x 0)) (else 0))) (def s2 ((x i64)) (let ((quote (setq x \"boom\"))) (+ x 0))) (def s3 ((x i64)) (cond (quote (setq x \"boom\") (+ x 0)) (t 0))) (def s4 ((x i64) (k symbol)) (match k (quote (setq x \"boom\") (+ x 0))))", [
    [
      sym("def"),
      sym("s1"),
      [[sym("x"), sym("i64")], [sym("k"), sym("symbol")]],
      [
        sym("case"),
        sym("k"),
        [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0n]],
        [sym("else"), 0n]
      ]
    ],
    [
      sym("def"),
      sym("s2"),
      [[sym("x"), sym("i64")]],
      [sym("let"), [[sym("quote"), [sym("setq"), sym("x"), "boom"]]], [sym("+"), sym("x"), 0n]]
    ],
    [
      sym("def"),
      sym("s3"),
      [[sym("x"), sym("i64")]],
      [sym("cond"), [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0n]], [true, 0n]]
    ],
    [
      sym("def"),
      sym("s4"),
      [[sym("x"), sym("i64")], [sym("k"), sym("symbol")]],
      [sym("match"), sym("k"), [sym("quote"), [sym("setq"), sym("x"), "boom"], [sym("+"), sym("x"), 0n]]]
    ]
  ], laws), xaoStTestMacroGuardAndLaws(laws), xaoStTestR5R4Soundness(laws, tmpDir), xaoStTestW2c(laws, tmpDir), xaoStTestN07ImportSoundness(laws, tmpDir), (() => {
    const badVer = xaoVerifyOneStepCtx([sym("->>"), 5n, [sym("-"), sym("x"), 0n]], [sym("->>"), 5n, sym("x")], "sub_zero_r", 0n, xaoBuildLawMap(laws), new Map(), new Map(), mapPut(new Map(), sym("x"), true));
    print(("  [" + ((badVer === null) ? "PASS" : "FAIL") + "] thread-last-verify-reject"));
    return al_bool((badVer === null));
  })());
  const ms = xaoFormatMs((sysTimeNs() - t0));
  print(("SELF-TEST " + (al_truthy(allOk) ? "ALL PASSED" : "FAILED") + " in " + ms + " ms"));
  if (al_truthy(allOk)) {
    return 0n;
  } else {
    return 1n;
  }
}

/**
 * --self-test-in is a hidden entry for the --self-test parent but is reachable by users, and the suite writes fixed file
 * names into <dir>. Refuse unless <dir> is a real directory (not a symlink, no trailing-slash trick), owned by the
 * invoking user, mode 0700 and empty; fail closed if the checking tools are unavailable. Contents are removed afterwards.
 */
/** @caps !exec */
export function xaoSelfTestDirOkP(dir: string): boolean {
  return (
    stringp(dir) &&
    (
      al_bool((al_len(dir) > 0n)) &&
      al_bool((head(sysExec(
        [
          "/bin/sh",
          "-c",
          "d=$1; case $d in */) exit 1;; esac; [ ! -L \"$d\" ] && [ -d \"$d\" ] && [ \"$(/usr/bin/stat -c '%u %a' -- \"$d\")\" = \"$(/usr/bin/id -u) 700\" ] && [ -z \"$(/bin/ls -A -- \"$d\")\" ]",
          "_",
          dir
        ],
        ""
      )) === 0n))
    )
  );
}

/** Validate the scratch directory passed to --self-test-in, run the suite, and delete all scratch contents. */
/** @caps (!io !fs !exec !try) */
export function xaoRunSelfTestInGuarded(dir: string): bigint {
  if (al_truthy(xaoSelfTestDirOkP(dir))) {
    const rc = xaoRunSelfTestIn(dir);
    const cl = sysExec(["/usr/bin/find", dir, "-mindepth", "1", "-delete"], "");
    return rc;
  } else {
    return xaoErr("--self-test-in requires a fresh empty directory owned by you with mode 0700 (and not a symlink); use --self-test");
  }
}

/** Spawn an isolated child --self-test-in process with a private mktemp -d directory and always clean up. */
/** @caps (!io !fs !exec) */
export function xaoRunSelfTest(): bigint {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
      "_",
      "/tmp/alien-opt-test.XXXXXXXX"
    ],
    ""
  );
  const out = nth(1n, ex);
  if (((!(head(ex) === 0n)) || (al_len(out) === 0n))) {
    return xaoErr("could not create private optimizer self-test directory");
  } else {
    const tmpDir = ((al_at(out, -1n) === 10n) ? al_sub(out, 0n, al_wrap((al_len(out) - 1n))) : out);
    const child = sysExec(["/proc/self/exe", "--self-test-in", tmpDir], "");
    const cleanup = sysExec(["/usr/bin/rm", "-rf", "--", tmpDir], "");
    if (stringp(nth(1n, child))) {
      xaoWriteStdout(nth(1n, child));
    }
    if ((stringp(nth(2n, child)) && (al_len(nth(2n, child)) > 0n))) {
      xaoWriteStderr(nth(2n, child));
    }
    if ((!(head(cleanup) === 0n))) {
      return xaoErr("could not remove private optimizer self-test directory");
    } else if ((head(child) === 0n)) {
      return 0n;
    } else {
      return xaoErr(("optimizer self-test failed (child exit " + String(head(child)) + ")"));
    }
  }
}

/** Print CLI usage and option descriptions for alien-opt. */
/** @caps !io */
export function xaoPrintHelp(): unknown {
  print("Alien Proof-Carrying E-Graph AST Optimizer");
  print("");
  print("Usage: alien-opt [options]");
  print("  --file <in.aln>                 Input Alien source file to optimize");
  print("  --out <out.aln>                 Output optimized Alien path (default: stdout)");
  print("  --lib-dir <dir>                 Module search root for (import ...) (repeatable)");
  print("  --emit-lean-proof <out.lean>    Emit kernel-checkable Lean 4 optimization certificate");
  print("  --laws <laws.aln>              Optional custom (law ...) / (bidi-law ...) file");
  print("  --iters <N>                     Max e-graph saturation iterations (default: 4)");
  print("  --node-cap <N>                  Max e-nodes per expression (default: 250)");
  print("  --stats                         Print OPT stats line");
  print("  --list-builtin-laws             List built-in rewrite law names (one per line)");
  print("  --list-builtin-law-definitions  List exact built-in law definitions");
  print("  --self-test                     Run built-in verification & parity test suite");
  print("  --help, -h                      Show this help message");
  return 0n;
}

/** Serialize a compiled built-in law's patterns and guards for --list-builtin-law-definitions. */
export function xaoLawDefinition(law: unknown): unknown {
  return [
    xaoLawName(law),
    xaoLawBidi(law),
    xaoLawVars(law),
    xaoLawLhs(law),
    xaoLawRhs(law),
    xaoLawFwdPure(law),
    xaoLawBwdPure(law),
    xaoLawFwdReqs(law),
    xaoLawBwdReqs(law)
  ];
}

/** Print each built-in rewrite law's name or full compiled definition. */
/** @caps !io */
export function xaoPrintBuiltinLawsLoop(laws: unknown, definitions: unknown): unknown {
  if ((laws === null)) {
    return 0n;
  } else {
    const law = head(laws);
    print((al_truthy(definitions) ? formatSexp(xaoLawDefinition(law)) : String(xaoLawName(law))));
    return xaoPrintBuiltinLawsLoop(tail(laws), definitions);
  }
}

/** Entrypoint for --list-builtin-laws and --list-builtin-law-definitions. */
/** @caps !io */
export function xaoListBuiltinLaws(definitions: unknown): unknown {
  return xaoPrintBuiltinLawsLoop(xaoBuiltinLaws(), definitions);
}

/** Construct the default CLI options map (iters=4, node-cap=250, lib-dirs=nil). */
export function xaoDefaultOpts(): XaoOptsMap {
  return mapPut(mapPut(mapPut(new Map(), "iters", 4n), "node-cap", 250n), "lib-dirs", null);
}

/** Consume a required string option value during CLI argument parsing. */
export function xaoTakeStr(flag: string, rest: XaoStrList, opts: XaoOptsMap, key: string): [boolean, unknown] {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xaoParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Consume a repeatable --lib-dir option value, preserving CLI order after reversing on use. */
export function xaoTakeLibDir(flag: string, rest: XaoStrList, opts: XaoOptsMap): [boolean, unknown] {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    const prev = opts.get("lib-dirs");
    return xaoParseArgsLoop(tail(rest), mapPut(opts, "lib-dirs", cons(head(rest), prev)));
  }
}

/** Consume, parse, and range-check a required non-negative integer option value (0..1000000) during CLI argument parsing. */
export function xaoTakeUint(flag: string, rest: XaoStrList, opts: XaoOptsMap, key: string): [boolean, unknown] {
  if ((rest === null)) {
    return cons(null, ("missing integer value for " + flag));
  } else {
    const val = xaoParseUint(head(rest));
    if (((val === null) || (val > 1000000n))) {
      return cons(null, ("invalid non-negative integer for " + flag + " (expected 0..1000000): " + head(rest)));
    } else {
      return xaoParseArgsLoop(tail(rest), mapPut(opts, key, val));
    }
  }
}

/** Parse alien-opt CLI flags and option arguments into an options map. */
export function xaoParseArgsLoop(args: XaoStrList, opts: XaoOptsMap): [boolean, unknown] {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xaoParseArgsLoop(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--file")) {
      return xaoTakeStr(a, rest, opts, "file");
    } else if (al_equal(a, "--out")) {
      return xaoTakeStr(a, rest, opts, "out");
    } else if (al_equal(a, "--lib-dir")) {
      return xaoTakeLibDir(a, rest, opts);
    } else if (al_equal(a, "--emit-lean-proof")) {
      return xaoTakeStr(a, rest, opts, "emit-lean-proof");
    } else if (al_equal(a, "--laws")) {
      return xaoTakeStr(a, rest, opts, "laws");
    } else if (al_equal(a, "--iters")) {
      return xaoTakeUint(a, rest, opts, "iters");
    } else if (al_equal(a, "--node-cap")) {
      return xaoTakeUint(a, rest, opts, "node-cap");
    } else if (al_equal(a, "--stats")) {
      return xaoParseArgsLoop(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--list-builtin-laws")) {
      return xaoParseArgsLoop(rest, mapPut(opts, "list-builtin-laws", true));
    } else if (al_equal(a, "--list-builtin-law-definitions")) {
      return xaoParseArgsLoop(rest, mapPut(opts, "list-builtin-law-definitions", true));
    } else if (al_equal(a, "--self-test-in")) {
      return xaoTakeStr(a, rest, opts, "self-test-in");
    } else if (al_equal(a, "--self-test")) {
      return xaoParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--")) {
      return cons(true, opts);
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Record a macro name in unqualified, module-qualified, and alias-qualified forms for the macro-call guard. */
export function xaoMgAddMacro(name: string, mname: unknown, alias: unknown, m: XaoSymSet): XaoSymSet {
  const m1 = mapPut(m, name, true);
  const m2 = ((mname === null) ? m1 : mapPut(m1, stringToSymbol((mname + "/" + String(name))), true));
  if ((alias === null)) {
    return m2;
  } else {
    return mapPut(m2, stringToSymbol((alias + "/" + String(name))), true);
  }
}

/** Collect all defmacro names defined directly or inside nested (module ...) forms. */
export function xaoMgCollect(forms: readonly unknown[], mname: unknown, alias: unknown, m: XaoSymSet): XaoSymSet {
  if ((forms === null)) {
    return m;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f))))) {
      return xaoMgCollect(tail(forms), mname, alias, xaoMgAddMacro(head(tail(f)), mname, alias, m));
    } else if ((pairp(f) && al_eq(head(f), sym("module")) && al_truthy(xaoProperListP(f)))) {
      const subm = ((pairp(tail(f)) && symbolp(head(tail(f)))) ? stringDowncase(String(head(tail(f)))) : mname);
      const subAl = (((!(mname === null)) && al_equal(subm, mname)) ? alias : null);
      return xaoMgCollect(tail(forms), mname, alias, xaoMgCollect(tail(tail(f)), subm, subAl, m));
    } else {
      return xaoMgCollect(tail(forms), mname, alias, m);
    }
  }
}

/** Collect defmacro names from an in-file `(module <target-mname> ...)` definition under both module and `:as` alias prefixes. */
export function xaoMgCollectInFileMod(forms: readonly unknown[], targetMname: string, alias: unknown, m: XaoSymSet): XaoSymSet {
  if ((forms === null)) {
    return m;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      al_truthy(xaoProperListP(f)) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      const subm = stringDowncase(String(head(tail(f))));
      const m1 = (
        al_equal(subm, targetMname)
          ? xaoMgCollect(tail(tail(f)), targetMname, alias, m)
          : xaoMgCollectInFileMod(tail(tail(f)), targetMname, alias, m)
      );
      return xaoMgCollectInFileMod(tail(forms), targetMname, alias, m1);
    } else {
      return xaoMgCollectInFileMod(tail(forms), targetMname, alias, m);
    }
  }
}

/** all (import ...) forms, recursing into (module ...) bodies */
export function xaoMgImports(forms: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xaoMgImports(tail(forms), cons(f, acc));
    } else if ((pairp(f) && al_eq(head(f), sym("module")) && al_truthy(xaoProperListP(f)))) {
      return xaoMgImports(tail(forms), xaoMgImports(tail(tail(f)), acc));
    } else {
      return xaoMgImports(tail(forms), acc);
    }
  }
}

/** Check whether an imported module name is already defined inside the current source file. */
export function xaoMgInFileModuleP(forms: readonly unknown[], mname: string): boolean {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      al_truthy(xaoProperListP(f)) &&
      symbolp(head(tail(f))))) {
      return (
        al_equal(stringDowncase(String(head(tail(f)))), mname)
          ? true
          : al_or(xaoMgInFileModuleP(tail(tail(f)), mname), () => xaoMgInFileModuleP(tail(forms), mname))
      );
    } else {
      return xaoMgInFileModuleP(tail(forms), mname);
    }
  }
}

/** Return true if a string contains a '/' separator byte. */
export function xaoStrHasSlash(s: string): boolean {
  return xaoStrHasSlashLoop(s, 0n);
}

/** Byte-scan loop testing whether a string contains '/'. */
export function xaoStrHasSlashLoop(s: string, i: bigint): boolean {
  if ((i >= al_len(s))) {
    return null;
  } else if ((al_at(s, i) === 47n)) {
    return true;
  } else {
    return xaoStrHasSlashLoop(s, al_wrap((i + 1n)));
  }
}

/** Probe candidate search roots in order for a validated module relative path, failing closed on stat I/O errors. */
/** @caps (!fs-ro !try) */
export function xaoMgFindModInRoots(roots: XaoStrList, rel1: string, rel2: unknown): unknown {
  if ((roots === null)) {
    return null;
  } else {
    const root = head(roots);
    const p1 = xaoPathJoin(root, rel1);
    const r1 = xaoModFileProbe(p1);
    if (al_eq(r1, sym("err"))) {
      return sym("err");
    } else if (al_eq(r1, true)) {
      return p1;
    } else if ((!(rel2 === null))) {
      const p2 = xaoPathJoin(root, rel2);
      const r2 = xaoModFileProbe(p2);
      if (al_eq(r2, sym("err"))) {
        return sym("err");
      } else if (al_eq(r2, true)) {
        return p2;
      } else {
        return xaoMgFindModInRoots(tail(roots), rel1, rel2);
      }
    } else {
      return xaoMgFindModInRoots(tail(roots), rel1, rel2);
    }
  }
}

/** Locate an external module file across entry-dir and --lib-dir roots using dotted-to-path mapping. */
/** @caps (!fs-ro !try) */
export function xaoMgFindModFile(roots: XaoStrList, rawName: string, mname: string): unknown {
  const rel1 = xaoModNameToRelpath(rawName);
  const rel2 = (al_equal(rawName, mname) ? null : xaoModNameToRelpath(mname));
  return xaoMgFindModInRoots(roots, rel1, rel2);
}

/** Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, and visited paths. */
/** @caps (!fs-ro !try) */
export function xaoMgImportLoop(imps: readonly unknown[], forms: readonly unknown[], searchRoots: XaoStrList, m: XaoSymSet, unres: boolean, modExps: XaoModExports, extTop: XaoShadowSet, extStrict: boolean, visited: XaoStrSet): [XaoSymSet, boolean, XaoModExports, XaoShadowSet, boolean, XaoStrSet] {
  if ((imps === null)) {
    return [m, unres, modExps, extTop, extStrict, visited];
  } else {
    const imp = head(imps);
    const rawName = ((pairp(tail(imp)) && symbolp(head(tail(imp)))) ? String(head(tail(imp))) : null);
    const mname = ((rawName === null) ? null : stringDowncase(rawName));
    const opts = (
      ((!(rawName === null)) && al_truthy(xaoProperListP(imp)))
        ? xaoParseImportOptsStrict(tail(tail(imp)), null, null, null)
        : [null, null, null, null]
    );
    const optsOk = al_at(opts, 0n);
    const alias = al_at(opts, 1n);
    if (((rawName === null) || (optsOk === null) || (!al_truthy(xaoValidModNameP(rawName))))) {
      return xaoMgImportLoop(tail(imps), forms, searchRoots, m, true, modExps, extTop, extStrict, visited);
    } else if (al_truthy(xaoMgInFileModuleP(forms, mname))) {
      const m1 = xaoMgCollectInFileMod(forms, mname, alias, m);
      return xaoMgImportLoop(tail(imps), forms, searchRoots, m1, unres, modExps, extTop, extStrict, visited);
    } else {
      const path = xaoMgFindModFile(searchRoots, rawName, mname);
      if (((path === null) || al_eq(path, sym("err")))) {
        return xaoMgImportLoop(tail(imps), forms, searchRoots, m, true, modExps, extTop, extStrict, visited);
      } else {
        const rd = xaTry(
          (() => {
            return readFile(path);
          })
        );
        if ((!(al_eq(al_at(rd, 0n), sym("ok"))))) {
          return xaoMgImportLoop(tail(imps), forms, searchRoots, m, true, modExps, extTop, extStrict, visited);
        } else {
          const pr = xaoParseLisp(al_at(rd, 1n));
          if ((head(pr) === null)) {
            return xaoMgImportLoop(tail(imps), forms, searchRoots, m, true, modExps, extTop, extStrict, visited);
          } else {
            const extForms = tail(pr);
            const m1 = xaoMgCollect(extForms, mname, alias, m);
            if (visited.has(path)) {
              return xaoMgImportLoop(tail(imps), forms, searchRoots, m1, unres, modExps, extTop, extStrict, visited);
            } else if ((al_len(visited) >= 256n)) {
              return xaoMgImportLoop(tail(imps), forms, searchRoots, m1, true, modExps, extTop, extStrict, visited);
            } else {
              const vis1 = mapPut(visited, path, true);
              const subImps = xaoMgImports(extForms, null);
              const [m2, unres2, me2, et2, es2, vis2] = xaoMgImportLoop(subImps, extForms, searchRoots, m1, unres, modExps, extTop, extStrict, vis1);
              const me3 = xaoCollectExtModExports(extForms, mname, me2);
              const scExt = xaoMgScanToplevel(extForms, es2, m2);
              const es3 = head(scExt);
              const m3 = tail(scExt);
              const etLocal = xaoApplyImportsInBody(extForms, me3, xaoCollectTopShadow(extForms, new Map()));
              const et3 = xaoShadowMerge(et2, etLocal);
              return xaoMgImportLoop(tail(imps), forms, searchRoots, m3, unres2, me3, et3, es3, vis2);
            }
          }
        }
      }
    }
  }
}

/**
 * stack walk: does any expression contain a macro call (or, in strict mode, a
 * call whose head is not provably a known operator)?
 * Return true if a call head is provably a built-in pure/special op or locally defined symbol (not an unknown macro).
 */
export function xaoMgKnownHeadP(hd: string, shadow: XaoShadowSet): boolean {
  return al_or(
    xaoPureOpP(hd),
    () => al_or(
      xaoSpecialOpaqueHeadP(hd),
      () => (
        al_eq(hd, sym("if")) ||
        (al_eq(hd, sym("and")) || (al_eq(hd, sym("or")) || al_bool(shadow.has(hd))))
      )
    )
  );
}

/** Stack-walk an expression to detect calls to known macros or, in strict mode, any unknown call head. */
export function xaoMgWalk(stk: readonly unknown[], macros: XaoSymSet, strict: boolean, shadow: XaoShadowSet): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if ((!pairp(e))) {
      return xaoMgWalk(tail(stk), macros, strict, shadow);
    } else if (al_eq(head(e), sym("quote"))) {
      return xaoMgWalk(tail(stk), macros, strict, shadow);
    } else if ((symbolp(head(e)) && macros.has(head(e)))) {
      return true;
    } else if ((al_truthy(strict) && symbolp(head(e)) && (!(al_truthy(xaoMgKnownHeadP(head(e), shadow)))))) {
      return true;
    } else {
      return xaoMgWalk(xaoMgPushElems(e, tail(stk)), macros, strict, shadow);
    }
  }
}

/** Push proper list elements onto the macro-guard traversal stack. */
export function xaoMgPushElems(l: unknown, stk: readonly unknown[]): readonly unknown[] {
  if (pairp(l)) {
    return xaoMgPushElems(tail(l), cons(head(l), stk));
  } else {
    return stk;
  }
}

/** Return the internal placeholder symbol (__xao-kept) substituted for macro-calling defun bodies. */
export function xaoMgKeepSym(): string {
  return sym("__xao-kept");
}

/** replace guarded defuns' bodies by (__xao-kept N); returns (values forms origs-rev n) */
export function xaoMgProtectLoop(forms: readonly unknown[], macros: XaoSymSet, strict: boolean, shadow: XaoShadowSet, acc: readonly unknown[], origs: readonly unknown[], n: bigint): [readonly unknown[], readonly unknown[], bigint] {
  if ((forms === null)) {
    return [reverse(acc), origs, n];
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      al_truthy(xaoProperListP(f)) &&
      symbolp(head(tail(f))))) {
      const [sub, o2, n2] = xaoMgProtectLoop(tail(tail(f)), macros, strict, shadow, null, origs, n);
      return xaoMgProtectLoop(tail(forms), macros, strict, shadow, cons(cons(sym("module"), cons(head(tail(f)), sub)), acc), o2, n2);
    } else if ((pairp(f) &&
      al_truthy(xaoDefunHeadP(head(f))) &&
      al_truthy(xaoProperListP(f)) &&
      (xaoProperListLen(f) >= 4n) &&
      al_truthy(xaoFnHdrValidP(head(tail(f)))) &&
      al_truthy(xaoProperListP(nth(2n, f))) &&
      al_truthy(xaoMgWalk(tail(tail(tail(f))), macros, strict, shadow)))) {
      return xaoMgProtectLoop(tail(forms), macros, strict, shadow, cons([head(f), head(tail(f)), nth(2n, f), [xaoMgKeepSym(), n]], acc), cons(f, origs), al_wrap((n + 1n)));
    } else {
      return xaoMgProtectLoop(tail(forms), macros, strict, shadow, cons(f, acc), origs, n);
    }
  }
}

/** Extract the original-form index from a (__xao-kept N) placeholder defun, or nil if not guarded. */
export function xaoMgKeptIndex(f: unknown): unknown {
  if ((pairp(f) &&
    al_truthy(xaoDefunHeadP(head(f))) &&
    al_truthy(xaoProperListP(f)) &&
    (xaoProperListLen(f) === 4n))) {
    const b = nth(3n, f);
    if ((pairp(b) && al_eq(head(b), xaoMgKeepSym()) && pairp(tail(b)) && numberp(head(tail(b))))) {
      return head(tail(b));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Restore verbatim original defun forms in place of (__xao-kept N) placeholders after optimization. */
export function xaoMgRestoreLoop(forms: readonly unknown[], origv: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const ix = xaoMgKeptIndex(f);
    if ((!(ix === null))) {
      return xaoMgRestoreLoop(tail(forms), origv, cons(nth(ix, origv), acc));
    } else if ((pairp(f) && al_eq(head(f), sym("module")) && al_truthy(xaoProperListP(f)))) {
      return xaoMgRestoreLoop(tail(forms), origv, cons(cons(sym("module"), cons(head(tail(f)), xaoMgRestoreLoop(tail(tail(f)), origv, null))), acc));
    } else {
      return xaoMgRestoreLoop(tail(forms), origv, cons(f, acc));
    }
  }
}

/**
 * Top-level forms that can only define/declare something by themselves.  ANY other top-level form is a
 * macro call (or unknown form) that may itself generate defmacro/def forms alien-opt cannot see, so the whole file
 * then falls back to strict mode (every call head must be a core form/builtin or defined by a literal def here).
 */
export function xaoMgDeclHeadP(hd: string): boolean {
  return al_or(
    xaoDefunHeadP(hd),
    () => (
      al_eq(hd, sym("defmacro")) ||
      (
        al_eq(hd, sym("defstruct")) ||
        (
          al_eq(hd, sym("struct")) ||
          (
            al_eq(hd, sym("data")) ||
            (
              al_eq(hd, sym("type")) ||
              (al_eq(hd, sym("module")) || (al_eq(hd, sym("import")) || al_eq(hd, sym("export"))))
            )
          )
        )
      )
    )
  );
}

/** Test whether a form mentions a given symbol anywhere in its tree (used to spot macro-generating macros). */
export function xaoMgMentionsP(stk: readonly unknown[], sym_2: string): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if (pairp(e)) {
      return xaoMgMentionsP(cons(head(e), cons(tail(e), tail(stk))), sym_2);
    } else if (al_eq(e, sym_2)) {
      return true;
    } else {
      return xaoMgMentionsP(tail(stk), sym_2);
    }
  }
}

/** every symbol atom under e is a possible generated macro name */
export function xaoMgAddAtoms(stk: readonly unknown[], m: XaoSymSet): XaoSymSet {
  if ((stk === null)) {
    return m;
  } else {
    const e = head(stk);
    if (pairp(e)) {
      return xaoMgAddAtoms(cons(head(e), cons(tail(e), tail(stk))), m);
    } else if ((symbolp(e) && (!(e === null)))) {
      return xaoMgAddAtoms(tail(stk), mapPut(m, e, true));
    } else {
      return xaoMgAddAtoms(tail(stk), m);
    }
  }
}

/** returns (cons strict-p macro-map) */
export function xaoMgScanToplevel(forms: readonly unknown[], strict: boolean, m: XaoSymSet): [boolean, XaoSymSet] {
  if ((forms === null)) {
    return cons(strict, m);
  } else {
    const f = head(forms);
    if ((!pairp(f))) {
      return xaoMgScanToplevel(tail(forms), strict, m);
    } else if ((symbolp(head(f)) && al_eq(head(f), sym("module")) && al_truthy(xaoProperListP(f)))) {
      const r = xaoMgScanToplevel(tail(tail(f)), strict, m);
      return xaoMgScanToplevel(tail(forms), head(r), tail(r));
    } else if ((symbolp(head(f)) && al_truthy(xaoMgDeclHeadP(head(f))))) {
      return xaoMgScanToplevel(tail(forms), (
        al_truthy(strict)
          ? strict
          : (al_eq(head(f), sym("defmacro")) ? xaoMgMentionsP([tail(f)], sym("defmacro")) : null)
      ), m);
    } else {
      return xaoMgScanToplevel(tail(forms), true, xaoMgAddAtoms([f], m));
    }
  }
}

/** Count valid defun forms at top level and inside modules (for fail-closed stats when imports are unresolved). */
export function xaoCountDefuns(forms: readonly unknown[], acc: bigint): bigint {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      (xaoProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      return xaoCountDefuns(tail(forms), xaoCountDefuns(tail(tail(f)), acc));
    } else if ((pairp(f) &&
      al_truthy(xaoDefunHeadP(head(f))) &&
      (xaoProperListLen(f) >= 4n) &&
      al_truthy(xaoFnHdrValidP(head(tail(f)))) &&
      al_truthy(xaoProperListP(nth(2n, f))))) {
      return xaoCountDefuns(tail(forms), al_wrap((acc + 1n)));
    } else {
      return xaoCountDefuns(tail(forms), acc);
    }
  }
}

/** Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import. */
/** @caps (!fs-ro !try) */
export function xaoOptimizeProgramGuardedEx(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, requireLeanCert: boolean, dir: string, libDirs: XaoStrList): unknown {
  const m0 = xaoMgCollect(forms, null, null, new Map());
  const me0 = xaoCollectModExportsWithImps(forms, xaoCollectModExports(forms, new Map()));
  const searchRoots = cons(dir, libDirs);
  const [m1, unres, modExps, extTop, extStrict, _vis] = xaoMgImportLoop(xaoMgImports(forms, null), forms, searchRoots, m0, null, me0, new Map(), null, new Map());
  if ((al_truthy(unres) || al_truthy(extStrict))) {
    const origNodes = xaoProgAstSize(forms);
    const dcnt = xaoCountDefuns(forms, 0n);
    return [forms, [dcnt, 0n, 0n, origNodes, origNodes, 0n], null];
  } else {
    const modExps1 = xaoCollectModExportsWithImps(forms, modExps);
    const sc = xaoMgScanToplevel(forms, null, m1);
    const macros = tail(sc);
    const strict = head(sc);
    const top0 = xaoShadowMerge(extTop, xaoCollectTopShadow(forms, new Map()));
    const shadow = xaoApplyImportsInBody(forms, modExps1, top0);
    if (((strict === null) && (al_len(macros) === 0n))) {
      return xaoOptimizeProgramCertWithShadowEx(forms, laws, maxIters, nodeCap, requireLeanCert, shadow, modExps1);
    } else {
      const [pforms, origsRev, n] = xaoMgProtectLoop(forms, macros, strict, shadow, null, null, 0n);
      if ((n === 0n)) {
        return xaoOptimizeProgramCertWithShadowEx(forms, laws, maxIters, nodeCap, requireLeanCert, shadow, modExps1);
      } else {
        const [oforms, sv, crecs] = xaoOptimizeProgramCertWithShadowEx(pforms, laws, maxIters, nodeCap, requireLeanCert, shadow, modExps1);
        return [xaoMgRestoreLoop(oforms, reverse(origsRev), null), sv, crecs];
      }
    }
  }
}

/** Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots. */
/** @caps (!fs-ro !try) */
export function xaoOptimizeProgramGuarded(forms: readonly unknown[], laws: unknown, maxIters: bigint, nodeCap: bigint, requireLeanCert: boolean, dir: string): unknown {
  return xaoOptimizeProgramGuardedEx(forms, laws, maxIters, nodeCap, requireLeanCert, dir, null);
}

/** one stderr note per custom law (not a built-in) that the differential check cannot evaluate */
/** @caps (!io !fs) */
export function xaoLawNotesLoop(laws: readonly (readonly unknown[])[], bmap: XaoSymSet): unknown {
  if ((laws === null)) {
    return null;
  } else {
    if (bmap.has(xaoLawName(head(laws)))) {
      null;
    } else {
      xaoLawUncheckedNote(head(laws));
    }
    return xaoLawNotesLoop(tail(laws), bmap);
  }
}

/** Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats. */
export function xaoFormatStats(dcnt: bigint, rcnt: bigint, vcnt: bigint, ucnt: bigint, custom: boolean, onodes: bigint, nnodes: bigint, ms: bigint): string {
  return ("OPT defuns=" + String(dcnt) + " rewritten=" + String(rcnt) + " verified=" + String(vcnt) + (al_truthy(custom) ? (" unverified_custom=" + String(ucnt)) : "") + " orig_nodes=" + String(onodes) + " opt_nodes=" + String(nnodes) + " ms=" + String(ms));
}

/** Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats. */
/** @caps (!io !fs !try) */
export function xaoRunOptimizeFile(opts: XaoOptsMap): bigint {
  const inPath = opts.get("file");
  const lawsPath = opts.get("laws");
  const leanProofPath = opts.get("emit-lean-proof");
  const libDirs = reverse(opts.get("lib-dirs"));
  const libErr = xaoValidateLibDirs(libDirs);
  if ((inPath === null)) {
    return xaoErr("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)");
  } else if ((!(libErr === null))) {
    return xaoErr(libErr);
  } else if (((!(lawsPath === null)) && (!(leanProofPath === null)))) {
    return xaoErr("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate");
  } else if ((!al_truthy(xaoRegularFileP(inPath)))) {
    return xaoErr(("input file not found: " + inPath));
  } else {
    const t0 = sysTimeNs();
    const baseLaws = xaoBuiltinLaws();
    return xaoLetOkOr(xaoErr, (laws(
      (
        (lawsPath === null)
          ? cons(true, baseLaws)
          : xaoLetOk(claws(xaoLoadLawsFile(lawsPath))(), cons(true, xaoAppendFast(baseLaws, claws)))
      )
    ))(
      forms(
        (() => {
          const pres = xaoParseProgram(readFile(inPath));
          if ((head(pres) === null)) {
            return cons(null, ("parse error in " + inPath + ": " + tail(pres)));
          } else {
            return pres;
          }
        })()
      )
    ), (() => {
      const iters = opts.get("iters");
      const ncap = opts.get("node-cap");
      const outPath = opts.get("out");
      const wantStats = opts.get("stats");
      const [oforms, sv, crecs] = xaoOptimizeProgramGuardedEx(forms, laws, iters, ncap, al_bool((!(leanProofPath === null))), xaoDirname(inPath), libDirs);
      const dcnt = al_at(sv, 0n);
      const rcnt = al_at(sv, 1n);
      const vcnt = al_at(sv, 2n);
      const onodes = al_at(sv, 3n);
      const nnodes = al_at(sv, 4n);
      const outTxt = xaoFormatOut(oforms);
      const ms = xaoMsSince(t0);
      const stLine = xaoFormatStats(dcnt, rcnt, vcnt, al_at(sv, 5n), al_bool((!(lawsPath === null))), onodes, nnodes, ms);
      if ((!(lawsPath === null))) {
        xaoLawNotesLoop(laws, xaoBuiltinLawNamesMap());
      }
      if ((!(lawsPath === null))) {
        xaoWriteStderr(("alien-opt: warning: custom laws from " + lawsPath + " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=" + String(al_at(sv, 5n)) + ", not verified\n"));
      }
      if ((!(leanProofPath === null))) {
        writeFile(leanProofPath, xaoEmitLeanProofText(crecs, laws));
      }
      if ((!(outPath === null))) {
        writeFile(outPath, outTxt);
        if (al_truthy(wantStats)) {
          print(stLine);
        }
      } else {
        xaoWriteStdout(outTxt);
        if (al_truthy(wantStats)) {
          xaoWriteStderr((stLine + "\n"));
        }
      }
      return 0n;
    })());
  }
}

/** Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes. */
/** @caps (!io !fs !exec !try) */
export function xaCliMain(): unknown {
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xaoErr("no arguments given (use --help for usage)");
  } else {
    return xaoLetOkOr(xaoErr, (opts(xaoParseArgsLoop(args, xaoDefaultOpts())))(), (al_truthy(opts.get("help")) ? xaoPrintHelp() : (al_truthy(opts.get("list-builtin-law-definitions")) ? xaoListBuiltinLaws(true) : (al_truthy(opts.get("list-builtin-laws")) ? xaoListBuiltinLaws(null) : (al_truthy(opts.get("self-test-in")) ? xaoRunSelfTestInGuarded(opts.get("self-test-in")) : (al_truthy(opts.get("self-test")) ? xaoRunSelfTest() : xaoRunOptimizeFile(opts)))))));
  }
}

