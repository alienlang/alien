// [Alien pure view (ts) | 666 fns, 0 structs | 246 effectful]
// effects: sys-exec=66, io=3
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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

/** Short-circuiting Result binder: (cons t val) binds val, (cons nil err) returns early. */
// macro
export function xacLetOk(bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-ok"), tail(bnds), ...body]]]];
  }
}

/** Result binder with custom error handler (err-var err-expr) on (cons nil err). */
// macro
export function xacLetOkWith(errSpec: unknown, bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    const evar = head(errSpec);
    const ebody = head(tail(errSpec));
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-ok-with"), errSpec, tail(bnds), ...body]]]];
  }
}

/** Tagged-error binder with custom error handler (err-var err-expr) on ('err . msg). */
// macro
export function xacLetErrWith(errSpec: unknown, bnds: unknown, ...body: readonly unknown[]): unknown {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    const evar = head(errSpec);
    const ebody = head(tail(errSpec));
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xac-let-err-with"), errSpec, tail(bnds), ...body]]]];
  }
}

/** Tagged-pair binder for ('err . msg) | (pair-tag . (pair . val)) | (_ . val). */
// macro
export function xacLetTagged(errSpec: unknown, pairTag: unknown, valVar: unknown, pairVar: unknown, expr: unknown, ...body: readonly unknown[]): unknown {
  const evar = head(errSpec);
  const ebody = head(tail(errSpec));
  const bforms = ((body === null) ? [null] : body);
  return [sym("let"), [[sym("res#"), expr]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let*"), [[sym("ptag#"), pairTag], [sym("hit#"), [sym("eq"), [sym("car"), sym("res#")], sym("ptag#")]], [valVar, [sym("if"), sym("hit#"), [sym("cdr"), [sym("cdr"), sym("res#")]], [sym("cdr"), sym("res#")]]], [pairVar, [sym("if"), sym("hit#"), [sym("cdr"), sym("res#")], null]]], ...bforms]]];
}

/** List of string tokens, paths, or lines. */
export type XacStrList = readonly string[];

/** CLI options map keyed by option name. */
export type XacOpts = ReadonlyMap<string, unknown>;

/** String set represented as a map from key to boolean presence. */
export type XacStrSet = ReadonlyMap<string, boolean>;

/** Symbol set represented as a map from symbol to boolean presence. */
export type XacSymSet = ReadonlyMap<string, boolean>;

/** String-to-integer map (e.g., declared type arity table). */
export type XacStrIntMap = ReadonlyMap<string, bigint>;

/** String-to-string map. */
export type XacStrMap = ReadonlyMap<string, string>;

/** Per-module exported type sets indexed by lowercased module name. */
export type XacModTypeMap = ReadonlyMap<string, XacStrSet>;

/** Duplicate-definition tracker mapping symbol name to (first-path . public-path-or-nil). */
export type XacDupSeenMap = ReadonlyMap<string, [string, unknown]>;

/** Pair of strings (e.g., (tmpdir . filepath) or (path . source)). */
export type XacStrPair = [string, string];

/** Standard (ok-flag . value-or-error) result pair. */
export type XacResult<A> = [boolean, A];

/** Tagged (tag . payload) result pair (e.g., 'ok/'err/'sec/'direct/'bundled/'expanded). */
export type XacTagged<A> = [string, A];

/** Write non-empty text to stdout without duplicating a trailing newline. */
/** @caps !io */
export function xacWriteStdout(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/**
 * print-err writes to fd 2 without truncating/seeking (unlike write-file on
 * /dev/stderr) and appends one newline; drop a trailing newline so the text
 * is emitted exactly once.
 */
/** @caps !io */
export function xacPrintErrRaw(s: string, n: bigint): unknown {
  if ((al_at(s, -1n) === 10n)) {
    return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return printErr(s);
  }
}

/** Write text to stderr when /dev/stderr is present, falling back to stdout otherwise. */
/** @caps (!io !fs) */
export function xacWriteStderr(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((!(sysStat("/dev/stderr") === null))) {
    return xacPrintErrRaw(s, n);
  } else {
    return xacWriteStdout(s);
  }
}

/** Print a formatted xa_cli error line to stderr and return exit code 1. */
/** @caps (!io !fs) */
export function xacErr(msg: string): bigint {
  xacWriteStderr(("xa_cli: error: " + msg + "\n"));
  return 1n;
}

/** Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes. */
export function xacNormRc(rc: bigint): bigint {
  if ((rc < 0n)) {
    return al_wrap((128n + al_wrap((0n - rc))));
  } else {
    return rc;
  }
}

/** Relay captured child stdout and stderr verbatim to the CLI's own streams. */
/** @caps (!io !fs) */
export function xacForwardIo(out: string, err: string): unknown {
  xacWriteStdout(out);
  xacWriteStderr(err);
  return null;
}

/** Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte. */
export function xacHexNibble(v: bigint): string {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Escape a single special or invalid byte into its JSON string escape sequence. */
export function xacJsonEscChar(cc: bigint): string {
  if ((cc === 92n)) {
    return "\\\\";
  } else if ((cc === 34n)) {
    return "\\\"";
  } else if ((cc === 10n)) {
    return "\\n";
  } else if ((cc === 13n)) {
    return "\\r";
  } else if ((cc === 9n)) {
    return "\\t";
  } else {
    return ("\\u00" + xacHexNibble(((cc >> 4n) & 15n)) + xacHexNibble((cc & 15n)));
  }
}

/** Check whether the byte at index i is in bounds and within the UTF-8 continuation range [lo, hi]. */
export function xacContAtP(s: string, i: bigint, n: bigint, lo: bigint, hi: bigint): boolean {
  return (al_bool((i < n)) && (al_bool((al_at(s, i) >= lo)) && al_bool((al_at(s, i) <= hi))));
}

/**
 * Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
 * byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
 * surrogate, > U+10FFFF, truncated, lone continuation).
 */
export function xacUtf8Len(s: string, i: bigint, n: bigint): bigint {
  const c = al_at(s, i);
  if (((c >= 194n) && (c <= 223n))) {
    if (al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 128n, 191n))) {
      return 2n;
    } else {
      return 0n;
    }
  } else if ((c === 224n)) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 160n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 237n)) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 128n, 159n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if (((c >= 225n) && (c <= 239n))) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 240n)) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 144n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if ((c === 244n)) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 128n, 143n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if (((c >= 241n) && (c <= 243n))) {
    if ((al_truthy(xacContAtP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xacContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/**
 * Valid UTF-8 passes through unchanged; every byte of an invalid sequence
 * becomes \u00XX; quote, backslash and controls are escaped.
 */
export function xacJsonEscLoop(s: string, i: bigint, n: bigint, seg: bigint, acc: XacStrList): string {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(reverse(acc2));
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      if (((cc === 34n) || (cc === 92n) || (cc < 32n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xacJsonEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xacJsonEscChar(cc), acc2));
      } else {
        return xacJsonEscLoop(s, al_wrap((i + 1n)), n, seg, acc);
      }
    } else {
      const ul = xacUtf8Len(s, i, n);
      if ((ul > 0n)) {
        return xacJsonEscLoop(s, al_wrap((i + ul)), n, seg, acc);
      } else {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xacJsonEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xacJsonEscChar(cc), acc2));
      }
    }
  }
}

/** Escape an arbitrary byte string for safe inclusion inside a JSON string literal. */
export function xacJsonEsc(s: unknown): string {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    if ((n === 0n)) {
      return "";
    } else {
      return xacJsonEscLoop(s, 0n, n, 0n, null);
    }
  }
}

/** Wrap a JSON-escaped string in double quotes. */
export function xacJsonStr(s: unknown): string {
  return ("\"" + xacJsonEsc(s) + "\"");
}

/** Identify unsafe ASCII control bytes (NUL..US except tab/LF/CR, plus DEL) rejected in IPC/CLI inputs. */
export function xacBadCtrlByteP(cc: bigint): boolean {
  return (
    al_bool((cc === 127n)) ||
    (al_bool((cc < 32n)) && al_bool((!((cc === 9n) || (cc === 10n) || (cc === 13n)))))
  );
}

/** Tail-recursively scan a string for disallowed ASCII control bytes. */
export function xacHasBadCtrlLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xacBadCtrlByteP(al_at(s, i)))) {
    return true;
  } else {
    return xacHasBadCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a string contains any unsafe control byte that could corrupt IPC or generated code. */
export function xacHasBadCtrlP(s: unknown): boolean {
  if ((s === null)) {
    return null;
  } else {
    return xacHasBadCtrlLoop(s, 0n, al_len(s));
  }
}

/** Identify any ASCII control byte (NUL..US including tab/LF/CR, plus DEL) forbidden in filesystem paths. */
export function xacBadPathCtrlByteP(cc: bigint): boolean {
  return (al_bool((cc < 32n)) || al_bool((cc === 127n)));
}

/** Tail-recursively scan a path string for disallowed ASCII control bytes (including tab/LF/CR). */
export function xacHasBadPathCtrlLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xacBadPathCtrlByteP(al_at(s, i)))) {
    return true;
  } else {
    return xacHasBadPathCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a filesystem path contains any ASCII control byte (NUL..US or DEL). */
export function xacHasBadPathCtrlP(s: unknown): boolean {
  if ((s === null)) {
    return null;
  } else {
    return xacHasBadPathCtrlLoop(s, 0n, al_len(s));
  }
}

/** Map a special byte to its Alien string literal escape sequence, dropping raw control bytes. */
export function xacLispEscChar(cc: bigint): string {
  if ((cc === 92n)) {
    return "\\\\";
  } else if ((cc === 34n)) {
    return "\\\"";
  } else if ((cc === 10n)) {
    return "\\n";
  } else if ((cc === 13n)) {
    return "\\r";
  } else if ((cc === 9n)) {
    return "\\t";
  } else {
    return "";
  }
}

/** Tail-recursively accumulate escaped chunks for an Alien string literal. */
export function xacLispEscLoop(s: string, i: bigint, n: bigint, seg: bigint, acc: XacStrList): string {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(reverse(acc2));
  } else {
    const cc = al_at(s, i);
    if (((cc === 34n) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      const rep = xacLispEscChar(cc);
      const acc3 = ((al_len(rep) > 0n) ? cons(rep, acc2) : acc2);
      return xacLispEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc3);
    } else {
      return xacLispEscLoop(s, al_wrap((i + 1n)), n, seg, acc);
    }
  }
}

/** Escape quotes, backslashes, and control bytes for embedding a string inside generated Alien source. */
export function xacLispEsc(s: unknown): string {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    if ((n === 0n)) {
      return "";
    } else {
      return xacLispEscLoop(s, 0n, n, 0n, null);
    }
  }
}

/** Format a string as a double-quoted Alien string literal. */
export function xacLispStr(s: unknown): string {
  return ("\"" + xacLispEsc(s) + "\"");
}

/** Tail-recursively escape embedded single quotes for POSIX single-quoted shell strings. */
export function xacShQuoteLoop(s: string, i: bigint, n: bigint, seg: bigint, acc: XacStrList): string {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(reverse(acc2));
  } else if ((al_at(s, i) === 39n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return xacShQuoteLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("'\\''", acc2));
  } else {
    return xacShQuoteLoop(s, al_wrap((i + 1n)), n, seg, acc);
  }
}

/** Safely wrap a string in POSIX single quotes for shell commands and git textconv config. */
export function xacShQuote(s: unknown): string {
  if ((s === null)) {
    return "''";
  } else {
    return ("'" + xacShQuoteLoop(s, 0n, al_len(s), 0n, null) + "'");
  }
}

/** Test list membership by structural equality. */
export function xacListContainsP<A>(xs: readonly A[], target: A): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xacListContainsP(tail(xs), target);
  }
}

/** Check whether a byte code is ASCII whitespace (space, tab, LF, CR). */
export function xacWsByteP(cc: bigint): boolean {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Advance past leading ASCII whitespace to find the first non-blank index. */
export function xacTrimLeft(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else if (al_truthy(xacWsByteP(al_at(s, i)))) {
    return xacTrimLeft(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Retreat past trailing ASCII whitespace to find the trimmed exclusive end index. */
export function xacTrimRight(s: string, lo: bigint, hi: bigint): bigint {
  if ((hi <= lo)) {
    return lo;
  } else if (al_truthy(xacWsByteP(al_at(s, al_wrap((hi - 1n)))))) {
    return xacTrimRight(s, lo, al_wrap((hi - 1n)));
  } else {
    return hi;
  }
}

/** Strip leading and trailing ASCII whitespace, returning empty string for nil. */
export function xacTrim(s: unknown): string {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    const lo = xacTrimLeft(s, 0n, n);
    const hi = xacTrimRight(s, lo, n);
    return al_sub(s, lo, hi);
  }
}

/** Check whether a string begins with the given prefix. */
export function xacStartsWithP(s: unknown, pfx: unknown): boolean {
  if (((s === null) || (pfx === null))) {
    return null;
  } else {
    const sn = al_len(s);
    const pn = al_len(pfx);
    return (al_bool((sn >= pn)) && al_equal(al_sub(s, 0n, pn), pfx));
  }
}

/** Compare needle bytes against haystack starting at pos. */
export function xacMatchAtLoop(hay: string, pos: bigint, needle: string, j: bigint, nlen: bigint): boolean {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xacMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Linearly scan haystack positions for the first occurrence of needle. */
export function xacStrFindLoop(hay: string, pos: bigint, maxpos: bigint, needle: string, nlen: bigint): bigint {
  if ((pos > maxpos)) {
    return -1n;
  } else if (al_truthy(xacMatchAtLoop(hay, pos, needle, 0n, nlen))) {
    return pos;
  } else {
    return xacStrFindLoop(hay, al_wrap((pos + 1n)), maxpos, needle, nlen);
  }
}

/** Find the first index of needle in hay at or after start, returning -1 if absent. */
export function xacStrFindFrom(hay: unknown, needle: unknown, start: bigint): bigint {
  if (((hay === null) || (needle === null))) {
    return -1n;
  } else {
    const hlen = al_len(hay);
    const nlen = al_len(needle);
    if ((nlen === 0n)) {
      return start;
    } else if (((start < 0n) || (al_wrap((start + nlen)) > hlen))) {
      return -1n;
    } else {
      return xacStrFindLoop(hay, start, al_wrap((hlen - nlen)), needle, nlen);
    }
  }
}

/** Return true if needle occurs anywhere in hay. */
export function xacStrContainsP(hay: unknown, needle: unknown): boolean {
  return al_bool((xacStrFindFrom(hay, needle, 0n) >= 0n));
}

/** Scan forward to the next LF or CR line break, or end of string. */
export function xacFindNl(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else {
    const cc = al_at(s, i);
    if (((cc === 10n) || (cc === 13n))) {
      return i;
    } else {
      return xacFindNl(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Advance past leading whitespace and blank lines before extracting an error summary. */
export function xacSkipWsNl(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else if (al_truthy(xacWsByteP(al_at(s, i)))) {
    return xacSkipWsNl(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Extract the headline diagnostic line before any Backtrace section, stripping a leading LispError prefix. */
export function xacFirstErrLine(s: unknown): string {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    const st = xacSkipWsNl(s, 0n, n);
    const s1 = al_sub(s, st, n);
    const bt = xacStrFindFrom(s1, "\nBacktrace:", 0n);
    const s2 = ((bt >= 0n) ? al_sub(s1, 0n, bt) : s1);
    const nl = xacFindNl(s2, 0n, al_len(s2));
    const line = al_sub(s2, 0n, nl);
    const ln = al_len(line);
    if (((ln >= 11n) && al_equal(al_sub(line, 0n, 11n), "LispError: "))) {
      return al_sub(line, 11n, ln);
    } else {
      return line;
    }
  }
}

/** Map a compiler or runtime error message to a structured JSON diagnostic error kind. */
export function xacClassifyErr(msg: string): string {
  if (al_truthy(xacStrContainsP(msg, "Security error"))) {
    return "security_error";
  } else if (al_truthy(xacStrContainsP(msg, "Module error"))) {
    return "module_error";
  } else if ((al_truthy(xacStrContainsP(msg, "Type error")) ||
    al_truthy(xacStrContainsP(msg, "Strict type error")) ||
    al_truthy(xacStrContainsP(msg, "type error")))) {
    return "type_error";
  } else if (al_truthy(xacStrContainsP(msg, "Capability error"))) {
    return "capability_error";
  } else if ((al_truthy(xacStrContainsP(msg, "Pure error")) ||
    al_truthy(xacStrContainsP(msg, "Pure mode forbids")))) {
    return "pure_error";
  } else if (al_truthy(xacStrContainsP(msg, "Contract violation"))) {
    return "contract_violation";
  } else if ((al_truthy(xacStrContainsP(msg, "Non-exhaustive match")) ||
    al_truthy(xacStrContainsP(msg, "Match error")))) {
    return "match_error";
  } else if ((al_truthy(xacStrContainsP(msg, "parse error")) ||
    al_truthy(xacStrContainsP(msg, "Parse error")))) {
    return "parse_error";
  } else if ((al_truthy(xacStrContainsP(msg, "Unbound variable")) ||
    al_truthy(xacStrContainsP(msg, "Unbound function")) ||
    al_truthy(xacStrContainsP(msg, "Undefined function")))) {
    return "name_error";
  } else {
    return "runtime_error";
  }
}

/** Scan forward to the delimiter ending a function name inside an error diagnostic. */
export function xacFnEndLoop(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else {
    const cc = al_at(s, i);
    if (((cc === 58n) ||
      (cc === 32n) ||
      (cc === 9n) ||
      (cc === 10n) ||
      (cc === 13n) ||
      (cc === 41n) ||
      (cc === 44n))) {
      return i;
    } else {
      return xacFnEndLoop(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Parse the failing function name following 'in ' in a compiler or runtime error headline. */
export function xacExtractErrFn(msg: unknown): string {
  if ((msg === null)) {
    return "";
  } else {
    const p0 = xacStrFindFrom(msg, " in ", 0n);
    const start = ((p0 >= 0n) ? al_wrap((p0 + 4n)) : (al_truthy(xacStartsWithP(msg, "in ")) ? 3n : -1n));
    if ((start < 0n)) {
      return "";
    } else {
      const end = xacFnEndLoop(msg, start, al_len(msg));
      if ((end > start)) {
        return al_sub(msg, start, end);
      } else {
        return "";
      }
    }
  }
}

/** Print a single-line JSON error envelope with stage, kind, function name, exit code, and elapsed ms. */
/** @caps !io */
export function xacEmitJsonErrFn(stage: string, msg: string, defaultFn: string, rc: bigint, t0: bigint): bigint {
  const core = xacFirstErrLine(msg);
  const kind = (al_equal(stage, "cli") ? "cli_error" : xacClassifyErr(core));
  const efn = xacExtractErrFn(core);
  const fn = ((al_len(efn) > 0n) ? efn : defaultFn);
  const ms = xacFormatMs((sysTimeNs() - t0));
  print(
    bytesConcat(
      [
        "{\"ok\":false,\"stage\":",
        xacJsonStr(stage),
        ",\"kind\":",
        xacJsonStr(kind),
        ",\"fn\":",
        xacJsonStr(fn),
        ",\"error\":",
        xacJsonStr(core),
        ",\"rc\":",
        al_str(rc),
        ",\"ms\":",
        ms,
        "}"
      ]
    )
  );
  return rc;
}

/** Emit a JSON error envelope without a default function name. */
/** @caps !io */
export function xacEmitJsonErr(stage: string, msg: string, rc: bigint, t0: bigint): bigint {
  return xacEmitJsonErrFn(stage, msg, "", rc, t0);
}

/** Report a CLI error as structured JSON when --json is set, or as a stderr message otherwise. */
/** @caps (!io !fs) */
export function xacErrOpts(opts: XacOpts, stage: string, msg: string, rc: bigint, t0: bigint): bigint {
  if (al_truthy(opts.get("json"))) {
    return xacEmitJsonErr(stage, msg, rc, t0);
  } else {
    xacWriteStderr(("xa_cli: error: " + msg + "\n"));
    return rc;
  }
}

/** Choose the best available failure message, preferring non-empty stderr, then stdout, then a fallback. */
export function xacPickErrMsg(out: string, err: string, fallback: string): string {
  const te = xacTrim(err);
  if ((al_len(te) > 0n)) {
    return err;
  } else {
    const to_2 = xacTrim(out);
    if ((al_len(to_2) > 0n)) {
      return out;
    } else {
      return fallback;
    }
  }
}

/** Scan newline-separated output for the first line matching a Lean diagnostic needle (`: error:`, `: warning:`, `sorryAx`). */
export function xacFindLineWith(s: string, pos: bigint, n: bigint, needle: string): unknown {
  if ((pos >= n)) {
    return null;
  } else {
    const nl = xacFindNl(s, pos, n);
    const line = xacTrim(al_sub(s, pos, nl));
    const nxt = ((nl < n) ? al_wrap((nl + 1n)) : n);
    if (((al_len(line) > 0n) && al_truthy(xacStrContainsP(line, needle)))) {
      return line;
    } else {
      return xacFindLineWith(s, nxt, n, needle);
    }
  }
}

/** Pick the actual Lean 4 error/warning diagnostic line ahead of informational `#print axioms` stdout lines. */
export function xacPickLeanErrMsg(out: string, err: string, fallback: string): string {
  const full = (err + "\n" + out);
  return al_or(
    xacFindLineWith(full, 0n, al_len(full), ": error:"),
    () => al_or(
      xacFindLineWith(full, 0n, al_len(full), "error:"),
      () => al_or(
        xacFindLineWith(full, 0n, al_len(full), "sorryAx"),
        () => al_or(
          xacFindLineWith(full, 0n, al_len(full), ": warning:"),
          () => xacPickErrMsg(out, err, fallback)
        )
      )
    )
  );
}

/** Format a nanosecond duration as milliseconds rounded to one decimal place. */
export function xacFormatMs(dtNs: bigint): string {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (al_str(whole) + "." + al_str(frac));
}

/** Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits. */
export function xacParseUintLoop(s: string, i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xacParseUintLoop(s, al_wrap((i + 1n)), n, ((acc * 10n) + al_wrap((c - 48n))));
    } else {
      return null;
    }
  }
}

/** Parse a non-empty unsigned decimal integer string for numeric CLI flags and PIDs. */
export function xacParseUint(s: unknown): unknown {
  if (((s === null) || (!stringp(s)))) {
    return null;
  } else {
    const n = al_len(s);
    if ((n === 0n)) {
      return null;
    } else {
      return xacParseUintLoop(s, 0n, n, 0n);
    }
  }
}

/** Scan backward to find the last '/' separator in a path, or -1 if none. */
export function xacLastSlash(s: string, i: bigint): bigint {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xacLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Return the parent directory portion of a POSIX path. */
export function xacDirname(path: string): string {
  const n = al_len(path);
  const idx = xacLastSlash(path, al_wrap((n - 1n)));
  if ((idx < 0n)) {
    return ".";
  } else if ((idx === 0n)) {
    return "/";
  } else {
    return al_sub(path, 0n, idx);
  }
}

/** Join a directory and filename with a single slash separator. */
export function xacPathJoin(dir: string, name: string): string {
  const n = al_len(dir);
  if ((n === 0n)) {
    return name;
  } else if ((al_at(dir, -1n) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Test whether a CLI token starts with '-', indicating an option flag. */
export function xacStartsWithDash(s: string): boolean {
  return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 45n)));
}

/** Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so CLI file checks emit diagnostics. */
/** @caps (!fs-ro !try) */
export function xacTryStat(path: string): unknown {
  const r = xaTry(
    (() => {
      return sysStat(path);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Probe sys-lstat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so symlink/path checks fail closed. */
/** @caps (!fs-ro !try) */
export function xacTryLstat(path: string): unknown {
  const r = xaTry(
    (() => {
      return sysLstat(path);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Check via sys-stat that a path exists and is a regular file (S_IFREG). */
/** @caps (!fs-ro !try) */
export function xacRegularFileP(path: string): boolean {
  const st = xacTryStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool(((nth(2n, st) & 61440n) === 32768n)))
  );
}

/** Check via sys-stat that a non-directory path has at least one execute permission bit. */
/** @caps (!fs-ro !try) */
export function xacExecutableP(path: string): boolean {
  const st = xacTryStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Return a file's byte length from sys-stat, or 0 if stat fails. */
/** @caps (!fs-ro !try) */
export function xacFileSize(path: string): bigint {
  return al_list_head_or(xacTryStat(path), 0n);
}

/** Check whether a path is non-empty and starts with '/'. */
export function xacAbsPathP(p: unknown): boolean {
  return (al_bool((!(p === null))) && (al_bool((al_len(p) > 0n)) && al_bool((al_at(p, 0n) === 47n))));
}

/** Check via a precomputed sys-stat tuple whether a path is a regular file (S_IFREG). */
// local
function xacStatRegularP(st: unknown): boolean {
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool(((nth(2n, st) & 61440n) === 32768n)))
  );
}

/** Check via a precomputed sys-stat tuple whether a path is an executable regular file (S_IFREG + x-bit). */
// local
function xacStatRegularExecP(st: unknown): boolean {
  return (
    (!(st === null))
      ? (
        (!(al_truthy(nth(3n, st))))
          ? (() => {
            const mode = nth(2n, st);
            return (al_bool(((mode & 61440n) === 32768n)) && al_bool((!((mode & 73n) === 0n))));
          })()
          : null
      )
      : null
  );
}

/** Check via a single sys-stat that a path exists, is a regular file (S_IFREG), and has an execute bit. */
/** @caps (!fs-ro !try) */
export function xacRegularExecP(path: string): boolean {
  return xacStatRegularExecP(xacTryStat(path));
}

/** Return (path . stat-tuple) for the first absolute, regular, executable path from a candidate list, or nil. */
// local
/** @caps (!fs-ro !try) */
function xacProbeExecSt(paths: XacStrList): unknown {
  if ((paths === null)) {
    return null;
  } else {
    const p = head(paths);
    if (al_truthy(xacAbsPathP(p))) {
      const st = xacTryStat(p);
      if (al_truthy(xacStatRegularExecP(st))) {
        return cons(p, st);
      } else {
        return xacProbeExecSt(tail(paths));
      }
    } else {
      return xacProbeExecSt(tail(paths));
    }
  }
}

/** Return the first absolute, regular, executable path from a candidate list. */
/** @caps (!fs-ro !try) */
export function xacProbeExec(paths: XacStrList): unknown {
  const hit = xacProbeExecSt(paths);
  if ((hit === null)) {
    return null;
  } else {
    return head(hit);
  }
}

/**
 * Security: only absolute $PATH entries without "."/".." segments are searched (never `command -v`, which in bash's
 * POSIX mode turns an empty or "." entry into "$PWD/./tool"), so a CWD-relative or repo-planted tool is never run.
 */
/** @caps (!fs-ro !exec !try) */
export function xacWhich(name: string): unknown {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "set -f; unset -f printf test 2>/dev/null; case \"$1\" in ''|*/*) exit 1;; esac; IFS=:; for _d in $PATH; do case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ]; then printf %s \"$_p\"; exit 0; fi; done; exit 1",
      "_",
      name
    ],
    ""
  );
  const rc = nth(0n, ex);
  const out = xacTrim(nth(1n, ex));
  if (((rc === 0n) && al_truthy(xacAbsPathP(out)) && al_truthy(xacExecutableP(out)))) {
    return out;
  } else {
    return null;
  }
}

/**
 * POSIX shell trust predicates for tool discovery (the lib/exp/sh.aln policy): same-named shell functions are unset
 * and external tools run with PATH pinned; upg_ok/chk/anc_ok vet ownership and writability of every ancestor up to /,
 * chk_hit vets a hit and its readlink -f target, and path_hit prints the first vetted absolute-$PATH match.
 */
export function xacShTrustFns(): string {
  return "set -f; unset -f ls id getent readlink printf test 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_ww() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; esac; return 0; }; under_home() { case \"$HOME\" in /*) ;; *) return 1;; esac; h=\"$HOME\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || true); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || true); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_ww \"$hd\" && no_ww \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_ww \"$rhd\" && no_ww \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _ifs=\"$IFS\"; IFS=:; set -f; for _d in $PATH; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; _p=\"$_d/$1\"; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )";
}

/** Strip trailing '/' characters from a non-root path so lstat inspects the link itself. */
export function xacStripTrailingSlashesLoop(p: string, hi: bigint): string {
  if (((hi > 1n) && (al_at(p, al_wrap((hi - 1n))) === 47n))) {
    return xacStripTrailingSlashesLoop(p, al_wrap((hi - 1n)));
  } else {
    return al_sub(p, 0n, hi);
  }
}

/** Return path with any redundant trailing slashes removed while preserving root "/". */
export function xacStripTrailingSlashes(p: string): string {
  const n = al_len(p);
  if ((n <= 1n)) {
    return p;
  } else {
    return xacStripTrailingSlashesLoop(p, n);
  }
}

/** Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK = 0120000). */
/** @caps (!fs-ro !try) */
export function xacLstatSymlinkP(p: string): boolean {
  const st = xacTryLstat(p);
  return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)));
}

/** Check via sys-lstat whether a path entry itself is a non-symlink regular file (S_IFREG = 0100000). */
/** @caps (!fs-ro !try) */
export function xacLstatRegularP(p: string): boolean {
  const st = xacTryLstat(p);
  return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 32768n)));
}

/** Tail-recursively split a path string on '/' into non-empty path segments. */
export function xacSplitPathSegsLoop(s: string, i: bigint, n: bigint, start: bigint, acc: XacStrList): XacStrList {
  if ((i >= n)) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if ((al_at(s, i) === 47n)) {
    const acc2 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
    return xacSplitPathSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc2);
  } else {
    return xacSplitPathSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a POSIX path into its non-empty '/' delimited segments. */
export function xacSplitPathSegs(s: string): XacStrList {
  return xacSplitPathSegsLoop(s, 0n, al_len(s), 0n, null);
}

/** Pop the last component of a canonical absolute path, clamping at root "/". */
export function xacPathParent(cur: string): string {
  const n = al_len(cur);
  if ((n <= 1n)) {
    return "/";
  } else {
    const idx = xacLastSlash(cur, al_wrap((n - 1n)));
    if ((idx <= 0n)) {
      return "/";
    } else {
      return al_sub(cur, 0n, idx);
    }
  }
}

/** Walk canonical path segments via sys-lstat and sys-readlink (capped at 40 hops), matching readlink -f or -m. */
/** @caps (!fs-ro !try) */
export function xacRealpathLoop(cur: string, segs: XacStrList, hops: bigint, allowMissing: boolean, trail: boolean): unknown {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    if (((!al_truthy(allowMissing)) && al_truthy(trail) && (!(al_equal(cur, "/"))))) {
      const st = xacTryLstat(cur);
      if (((!(st === null)) && (nth(3n, st) === null))) {
        return null;
      } else {
        return cur;
      }
    } else {
      return cur;
    }
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xacRealpathLoop(cur, rem, hops, allowMissing, trail);
    } else if (al_equal(seg, "..")) {
      return xacRealpathLoop(xacPathParent(cur), rem, hops, allowMissing, trail);
    } else {
      const nextP = (al_equal(cur, "/") ? ("/" + seg) : (cur + "/" + seg));
      const st = xacTryLstat(nextP);
      if (((!(st === null)) && ((nth(2n, st) & 61440n) === 40960n))) {
        const target = sysReadlink(nextP);
        if (((target === null) || (al_len(target) === 0n) || al_truthy(xacHasBadCtrlP(target)))) {
          return null;
        } else {
          const ttrail = (al_bool((al_len(target) > 1n)) && al_bool((al_at(target, -1n) === 47n)));
          const tsegs = xacSplitPathSegs(target);
          const ntrail = ((rem === null) ? (al_truthy(trail) ? trail : ttrail) : trail);
          const base = (al_truthy(xacAbsPathP(target)) ? "/" : cur);
          return xacRealpathLoop(base, append(tsegs, rem), al_wrap((hops + 1n)), allowMissing, ntrail);
        }
      } else if (al_truthy(allowMissing)) {
        return xacRealpathLoop(nextP, rem, hops, true, trail);
      } else if ((rem === null)) {
        return xacRealpathLoop(nextP, null, hops, null, trail);
      } else if (((!(st === null)) && (!(nth(3n, st) === null)))) {
        return xacRealpathLoop(nextP, rem, hops, null, trail);
      } else {
        return null;
      }
    }
  }
}

/** Canonicalize path using native syscalls without forking; allow-missing selects readlink -m vs -f rules. */
/** @caps (!fs-ro !try) */
export function xacRealpathCore(path: unknown, allowMissing: boolean): unknown {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xacHasBadCtrlP(path)))) {
    return null;
  } else {
    const trail = (al_bool((al_len(path) > 1n)) && al_bool((al_at(path, -1n) === 47n)));
    const absP = (
      al_truthy(xacAbsPathP(path))
        ? path
        : (() => {
          const cwd = xacCurrentDir();
          if ((cwd === null)) {
            return null;
          } else {
            return xacPathJoin(cwd, path);
          }
        })()
    );
    if ((absP === null)) {
      return null;
    } else {
      return xacRealpathLoop("/", xacSplitPathSegs(absP), 0n, allowMissing, trail);
    }
  }
}

/** Canonical absolute path of PATH (symlinks resolved, matching readlink -f) or nil. */
/** @caps (!fs-ro !try) */
export function xacRealpath(path: unknown): unknown {
  return xacRealpathCore(path, null);
}

/** Canonical absolute path of PATH allowing missing components (matching readlink -m) or nil. */
/** @caps (!fs-ro !try) */
export function xacRealpathMissing(path: unknown): unknown {
  return xacRealpathCore(path, true);
}

/**
 * Directory of the running binary, read from /proc/self/exe without forking (Linux, never argv[0]/CWD); without
 * /proc (macOS) an absolute argv[0], or a relative one containing '/' (`build/alien`) canonicalized against the CWD.
 */
/** @caps (!fs-ro !try) */
export function xacRealSelfDir(argv0: string): string {
  const out = sysReadlink("/proc/self/exe");
  if (((!(out === null)) && (al_len(out) > 1n) && al_truthy(xacAbsPathP(out)))) {
    return xacDirname(out);
  } else if (al_truthy(xacAbsPathP(argv0))) {
    return xacDirname(argv0);
  } else if (((al_len(argv0) > 0n) && (stringFind(argv0, "/", 0n) >= 0n))) {
    const rp = xacRealpath(argv0);
    if ((stringp(rp) && al_truthy(xacAbsPathP(rp)))) {
      return xacDirname(rp);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/**
 * Zero-fork macOS host probe for the BSD userland and Apple OS symlink rules: no /proc and the SystemVersion.plist
 * every macOS install ships is a regular file, so every Linux code path stays unchanged.
 */
/** @caps (!fs-ro !try) */
export function xacHostIsMacosP(): boolean {
  return (
    (xacTryLstat("/proc/self") === null)
      ? xacRegularFileP("/System/Library/CoreServices/SystemVersion.plist")
      : null
  );
}

/**
 * Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
 * on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
 */
/** @caps (!fs-ro !try) */
export function xacAppleOsSymlinkTarget(p: string): unknown {
  if (((al_equal(p, "/tmp") || al_equal(p, "/var")) && al_truthy(xacHostIsMacosP()))) {
    const r = xaTry(
      (() => {
        return sysReadlink(p);
      })
    );
    const tg = (al_eq(al_at(r, 0n), sym("ok")) ? al_at(r, 1n) : null);
    const phys = ("/private" + p);
    if ((stringp(tg) &&
      (al_equal(tg, ("private" + p)) || al_equal(tg, phys)) &&
      (!al_truthy(xacLstatSymlinkP("/private"))) &&
      (!al_truthy(xacLstatSymlinkP(phys))) &&
      al_truthy(xacDirP(phys)))) {
      return phys;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * POSIX shell prelude for macOS-reachable scripts (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
 * runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %Y %Z %s %f %A), `cm_d` applies a directory mode
 * clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
 * mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
 */
export function xacShPortableFns(): string {
  return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ";
}

/** Join a candidate binary name onto dir only when dir is an absolute path. */
export function xacAbsJoin(dir: string, name: string): string {
  if (al_truthy(xacAbsPathP(dir))) {
    return xacPathJoin(dir, name);
  } else {
    return "";
  }
}

/** Tail-recursively join candidate tool binary names onto an absolute directory path. */
export function xacJoinAllLoop(dir: string, names: XacStrList, acc: XacStrList): XacStrList {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xacJoinAllLoop(dir, tail(names), cons(xacAbsJoin(dir, head(names)), acc));
  }
}

/**
 * NOTE: the "self-dir" parameter threaded through the CLI is really argv[0]; the
 * real directory of the running binary is computed lazily via /proc/$PPID/exe.
 * Map candidate tool binary names onto an absolute directory path for sibling probing.
 */
export function xacJoinAll(dir: string, names: XacStrList): XacStrList {
  return xacJoinAllLoop(dir, names, null);
}

/**
 * The real executable (kernel view, symlinks resolved) is always consulted first;
 * argv0 is only a fallback when /proc is unavailable.  Never trust a dir next to a symlink.
 * Returns (path . stat-tuple-or-nil), or nil if no tool is found.
 */
// local
/** @caps (!fs-ro !exec !try) */
function xacFindToolSt(argv0: string, names: XacStrList): unknown {
  const d = xacRealSelfDir(argv0);
  const hit = xacProbeExecSt(xacJoinAll(d, names));
  if ((!(hit === null))) {
    return hit;
  } else {
    const w = xacWhichFirst(names);
    if ((w === null)) {
      return null;
    } else {
      return cons(w, null);
    }
  }
}

/** Resolve a sibling tool next to the running binary or via trusted PATH lookup. */
/** @caps (!fs-ro !exec !try) */
export function xacFindTool(argv0: string, names: XacStrList): unknown {
  const hit = xacFindToolSt(argv0, names);
  if ((hit === null)) {
    return null;
  } else {
    return head(hit);
  }
}

/** Resolve the first candidate tool name available via trusted absolute PATH lookup. */
/** @caps (!fs-ro !exec !try) */
export function xacWhichFirst(names: XacStrList): unknown {
  if ((names === null)) {
    return null;
  } else {
    const hit = xacWhich(head(names));
    if ((!(hit === null))) {
      return hit;
    } else {
      return xacWhichFirst(tail(names));
    }
  }
}

/** Read $TMPDIR without forking via /proc/self/environ, defaulting to /tmp when unset or empty. */
// local
/** @caps (!fs-ro !exec !try) */
function xacTmpBase(): string {
  const td = xacGetenv("TMPDIR");
  if ((stringp(td) && (al_len(td) > 0n))) {
    return td;
  } else {
    return "/tmp";
  }
}

/** Create a mode-0700 private temporary directory under $TMPDIR or /tmp using a single mktemp exec when possible. */
/** @caps (!fs-ro !exec !try) */
export function xacMktempDir(pfx: string): XacResult<string> {
  const template = xacPathJoin(xacTmpBase(), (pfx + ".XXXXXX"));
  const ex = sysExec(["mktemp", "-d", "--", template], "");
  const rc = nth(0n, ex);
  const out = xacTrim(nth(1n, ex));
  if (((rc === 0n) && (al_len(out) > 0n))) {
    const st = xacTryLstat(out);
    if (((!(st === null)) && ((nth(2n, st) & 4095n) === 448n))) {
      return cons(true, out);
    } else {
      const ch0 = sysExec(["chmod", "--", "00700", out], "");
      const ch = ((nth(0n, ch0) === 0n) ? ch0 : sysExec(["chmod", "--", "0700", out], ""));
      if ((nth(0n, ch) === 0n)) {
        return cons(true, out);
      } else {
        xacRmTempDir(out);
        return cons(null, "failed to create private temporary directory");
      }
    }
  } else {
    return cons(null, "failed to create private temporary directory");
  }
}

/** Recursively delete a temporary directory created by the CLI. */
/** @caps !exec */
export function xacRmTempDir(dir: unknown): unknown {
  if (((!(dir === null)) && (al_len(dir) > 0n))) {
    const _ = sysExec(["/bin/rm", "-rf", "--", dir], "");
    return null;
  } else {
    return null;
  }
}

/** Return true when every byte of s is an ASCII hex digit or '-'. */
// local
function xacUuidCharsP(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if ((((c >= 48n) && (c <= 57n)) ||
      ((c >= 97n) && (c <= 102n)) ||
      ((c >= 65n) && (c <= 70n)) ||
      (c === 45n))) {
      return xacUuidCharsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Read a 36-byte kernel CSPRNG UUID from /proc/sys/kernel/random/uuid without forking, or nil if unavailable. */
// local
/** @caps (!fs-ro !try) */
function xacReadProcUuid(): unknown {
  const r = xaTry(
    (() => {
      return readFile("/proc/sys/kernel/random/uuid");
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const s = xacTrim(al_at(r, 1n));
    const n = al_len(s);
    if (((n >= 36n) && (n <= 64n) && al_truthy(xacUuidCharsP(s, 0n, n)))) {
      return s;
    } else {
      return null;
    }
  }
}

/** Read the effective UID from procfs, or return nil if it cannot be established without a fork. */
// local
/** @caps (!fs-ro !try) */
function xacProcEuid(): unknown {
  const r = xaTry(
    (() => {
      return readFile("/proc/self/status");
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const txt = al_at(r, 1n);
    const n = al_len(txt);
    const pos = stringFind(txt, "\nUid:\t", 0n);
    if ((pos < 0n)) {
      return null;
    } else {
      const p0 = al_wrap((pos + 6n));
      const t1 = bytesFindByte(txt, p0, 9n);
      if (((t1 < 0n) || (al_wrap((t1 + 1n)) >= n))) {
        return null;
      } else {
        const p1 = al_wrap((t1 + 1n));
        const t2 = bytesFindByte(txt, p1, 9n);
        const euid = ((t2 > p1) ? al_sub(txt, p1, t2) : "");
        if (((al_len(euid) > 0n) && al_truthy(xacAllDigitsP(euid)))) {
          return euid;
        } else {
          return null;
        }
      }
    }
  }
}

/** Restrict the pre-created staging-file path to callers proven not to be root. */
// local
/** @caps (!fs-ro !try) */
function xacProcEuidNonzeroP(): boolean {
  const euid = xacProcEuid();
  return (al_truthy(euid) ? al_bool((!(al_equal(euid, "0")))) : null);
}

/** Check whether Linux kernel fs.protected_symlinks is enabled ("1") via /proc without forking. */
// local
/** @caps (!fs-ro !try) */
function xacProtectedSymlinksP(): boolean {
  const r = xaTry(
    (() => {
      return readFile("/proc/sys/fs/protected_symlinks");
    })
  );
  return (al_eq(al_at(r, 0n), sym("ok")) && al_equal(xacTrim(al_at(r, 1n)), "1"));
}

/**
 * Verify dir is safe for a pre-created mode-0600 CSPRNG staging file without a staging subdirectory:
 * standard root-owned sticky temp dirs (/tmp, /var/tmp, /dev/shm) verified via lstat (non-symlink + sticky bit)
 * under a non-root EUID with kernel protected_symlinks enabled, or a non-group/world-writable dir under a non-root EUID.
 */
// local
/** @caps (!fs-ro !try) */
function xacStagingDirSafeForFileP(dir: string): boolean {
  if ((al_equal(dir, "/tmp") || al_equal(dir, "/var/tmp") || al_equal(dir, "/dev/shm"))) {
    const st = xacTryLstat(dir);
    return (
      (!(st === null))
        ? (
          (!(nth(3n, st) === null))
            ? (() => {
              const mode = nth(2n, st);
              return (
                ((mode & 61440n) === 16384n)
                  ? (
                    (!((mode & 512n) === 0n))
                      ? (al_truthy(xacProcEuidNonzeroP()) ? xacProtectedSymlinksP() : null)
                      : null
                  )
                  : null
              );
            })()
            : null
        )
        : null
    );
  } else {
    const st = xacTryStat(dir);
    return (
      (!(st === null))
        ? (
          (!(nth(3n, st) === null))
            ? (() => {
              const mode = nth(2n, st);
              return (((mode & 61440n) === 16384n) ? (((mode & 18n) === 0n) ? xacProcEuidNonzeroP() : null) : null);
            })()
            : null
        )
        : null
    );
  }
}

/** Write a private mode-0600 staging file with a kernel CSPRNG name, or return nil for directory staging. */
// local
/** @caps (!fs !try) */
function xacAllocStagingFile(dir: string, body: string): unknown {
  if (((al_len(dir) === 0n) || (!al_truthy(xacStagingDirSafeForFileP(dir))))) {
    return null;
  } else {
    const uuid = xacReadProcUuid();
    if ((uuid === null)) {
      return null;
    } else {
      const path = xacPathJoin(dir, (".alien-build." + uuid));
      if ((!(xacTryLstat(path) === null))) {
        return null;
      } else {
        const w = xaTry(
          (() => {
            return bytesWriteFile(body, path, 384n);
          })
        );
        if ((!(al_eq(al_at(w, 0n), sym("ok"))))) {
          const stFail = xacTryLstat(path);
          if (((!(stFail === null)) && (nth(3n, stFail) === null) && ((nth(2n, stFail) & 61440n) === 32768n))) {
            const _ = xaTry(
              (() => {
                return sysUnlink(path);
              })
            );
            return null;
          } else {
            return null;
          }
        } else {
          const st = xacTryLstat(path);
          if (((!(st === null)) &&
            (nth(3n, st) === null) &&
            ((nth(2n, st) & 61440n) === 32768n) &&
            (nth(0n, st) === al_len(body)) &&
            ((nth(2n, st) & 511n) === 384n))) {
            return cons(sym("file"), path);
          } else {
            if (((!(st === null)) && (nth(3n, st) === null) && ((nth(2n, st) & 61440n) === 32768n))) {
              const _ = xaTry(
                (() => {
                  return sysUnlink(path);
                })
              );
              null;
            }
            return null;
          }
        }
      }
    }
  }
}

/**
 * An explicit tool path without a slash is taken relative to the CWD ("./name"): the
 * runtime never execs a bare name from the CWD, so make the intent explicit.
 */
export function xacExplicitPath(p: unknown): unknown {
  if (((p === null) || (al_len(p) === 0n) || (xacLastSlash(p, al_wrap((al_len(p) - 1n))) >= 0n))) {
    return p;
  } else {
    return ("./" + p);
  }
}

/** Verify via kernel eaccess (test -x) that the current user can execute path, respecting noexec mounts and POSIX ACLs. */
/** @caps (!fs-ro !exec !try) */
export function xacExecOkP(path: string): boolean {
  const st = xacTryStat(path);
  if (((st === null) ||
    al_truthy(nth(3n, st)) ||
    (!((nth(2n, st) & 61440n) === 32768n)) ||
    ((nth(2n, st) & 73n) === 0n))) {
    return null;
  } else {
    const rc = nth(0n, sysExec(["test", "-x", path], ""));
    if ((rc === 127n)) {
      return al_bool((nth(0n, sysExec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")) === 0n));
    } else {
      return al_bool((rc === 0n));
    }
  }
}

/** Resolve a helper tool binary from an explicit CLI override, sibling executable dir, or trusted PATH. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveTool(opts: XacOpts, key: string, selfDir: string, names: XacStrList, label: string, flag: string): XacResult<string> {
  const explicit = xacExplicitPath(opts.get(key));
  if ((!(explicit === null))) {
    if ((al_len(explicit) === 0n)) {
      return cons(null, (label + " binary path cannot be empty"));
    } else if ((!al_truthy(xacRegularFileP(explicit)))) {
      return cons(null, (label + " binary not found: " + explicit));
    } else if ((!(al_truthy(xacExecutableP(explicit)) && al_truthy(xacExecOkP(explicit))))) {
      return cons(null, (label + " binary is not executable: " + explicit));
    } else {
      return cons(true, explicit);
    }
  } else {
    const hit = xacFindTool(selfDir, names);
    if ((!(hit === null))) {
      return cons(true, hit);
    } else {
      return cons(null, ("no native " + head(names) + " found (pass " + flag + " <path> or run 'make all')"));
    }
  }
}

/** Resolve the native Alien compiler binary along with its cached stat tuple (when probed), avoiding redundant stats. */
// local
/** @caps (!fs-ro !exec !try) */
function xacResolveCompilerSt(opts: XacOpts, selfDir: string): XacResult<unknown> {
  const explicit = xacExplicitPath(opts.get("compiler"));
  if ((!(explicit === null))) {
    if ((al_len(explicit) === 0n)) {
      return cons(null, "compiler binary path cannot be empty");
    } else {
      const st = xacTryStat(explicit);
      if ((!al_truthy(xacStatRegularP(st)))) {
        return cons(null, ("compiler binary not found: " + explicit));
      } else if ((!(al_truthy(xacStatRegularExecP(st)) && al_truthy(xacExecOkP(explicit))))) {
        return cons(null, ("compiler binary is not executable: " + explicit));
      } else {
        return cons(true, cons(explicit, st));
      }
    }
  } else {
    const hit = xacFindToolSt(selfDir, ["alien-compiler", "xa_stage2"]);
    if ((!(hit === null))) {
      return cons(true, hit);
    } else {
      return cons(null, "no native compiler found (pass --compiler <path> or run 'make all')");
    }
  }
}

/** Resolve the native Alien compiler binary (alien-compiler or xa_stage2) from --compiler, sibling dir, or PATH. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveCompiler(opts: XacOpts, selfDir: string): XacResult<string> {
  const r = xacResolveCompilerSt(opts, selfDir);
  if (al_truthy(head(r))) {
    return cons(true, head(tail(r)));
  } else {
    return r;
  }
}

/** Resolve the native incremental XAO linker binary (alien-link or xa_xao_linker). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveXaoLinker(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "xao-linker", selfDir, ["alien-link", "xa_xao_linker"], "xao linker", "--xao-linker");
}

/** Resolve the native E-Graph optimizer binary (alien-opt). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveOptBin(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "opt-bin", selfDir, ["alien-opt"], "optimizer", "--opt-bin");
}

/** Resolve the native Lean 4 extractor binary (alien-lean). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveLeanBin(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "lean-bin", selfDir, ["alien-lean"], "lean extractor", "--lean-bin");
}

/** Resolve the native zero-dependency certifying verifier binary (alien-verify). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveVerifyBin(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "verify-bin", selfDir, ["alien-verify"], "native verifier", "--verify-bin");
}

/** Resolve the native Alien source renderer binary (alien-render). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveRenderBin(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "render-bin", selfDir, ["alien-render"], "render", "--render-bin");
}

/** Resolve the native Alien formatter binary (alien-fmt). */
/** @caps (!fs-ro !exec !try) */
export function xacResolveFmtBin(opts: XacOpts, selfDir: string): XacResult<string> {
  return xacResolveTool(opts, "fmt-bin", selfDir, ["alien-fmt"], "formatter", "--fmt-bin");
}

/** Reverse-append a reversed prefix list onto a tail list in O(n) tail-recursive steps. */
export function xacRevAppend<A>(rxs: readonly A[], tail_2: readonly A[]): readonly A[] {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xacRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Unlink a path only if it exists as a regular file. */
/** @caps (!fs !try) */
export function xacSafeUnlink(path: unknown): unknown {
  if (((!(path === null)) && al_truthy(xacRegularFileP(path)))) {
    return sysUnlink(path);
  } else {
    return null;
  }
}

/** Print complete CLI usage, mode flags, backend options, and execution flags. */
/** @caps !io */
export function xacPrintHelp(): bigint {
  print(" .-- --.   Alien -- Agent Language: Immutable, Effect-safe, Native");
  print("(  \\ /  )  Pure-by-Default Native x86-64 / AArch64 / ELF64 Compiler CLI");
  print(" \\     /");
  print("  `- -'");
  print("");
  print("Usage: alien [options]");
  print("");
  print("Modes:");
  print(("  --assemble [dir]          Assemble " + al_str(al_len(xacCompilerModules())) + " compiler .aln modules -> <dir>/xa_compiler_all.aln"));
  print("  --file <path>             Input .aln source file to compile or extract");
  print("  --aln-manifest <path>     Manifest file listing .aln sources to compile");
  print("  --jit-aln <path>          Run in-process W^X JIT directly via native compiler");
  print("  --no-macro-cache          Bypass the private macro expansion cache");
  print("  --sandbox                 Run --jit-aln in Tier 1 hardened in-process sandbox");
  print("  --safe-jit                Run --jit-aln in Tier 2 OS-isolated seccomp-bpf sandbox (--caps none)");
  print("  --compile-daemon          Invoke native compiler --compile-daemon");
  print("  --daemon-input <file>     Batch stdin file for --compile-daemon");
  print("  --daemon-start            Start persistent background compile daemon in --daemon-dir");
  print("  --daemon-stop             Stop persistent background compile daemon");
  print("  --daemon-status           Report persistent compile daemon status");
  print("  --daemon-dir <dir>        Daemon socket/PID directory (default: private per-user 0700 dir)");
  print("  --eval-fast <code-str>    Evaluate Lisp snippet in warm daemon sandbox (with --run <fn>)");
  print("  --reader-self-test        Check the source readers against the compiler reader (tests/reader_corpus.aln)");
  print("  --verify                  Verify pure compilation + Lean 4 extraction + Lean 4 kernel");
  print("  --verify-native           Verify pure compilation + zero-dep native certifying verifier (alien-verify)");
  print("  --native                  Use native verifier backend with --verify (alias for --verify-native)");
  print("  --lean                    Extract pure Alien --file to Lean 4 via alien-lean");
  print("  --render <py|js|ts|rust|go|erl|cpp|compact>");
  print("                            Render Alien --file to human-readable or compact Alien syntax via alien-render");
  print("  --fmt                     Format/flatten Alien --file (let->let*, ->>, cond, and/or) via alien-fmt");
  print("  --fmt-in-place, -i        Format --file in place (implies --fmt; requires regular file)");
  print("  --fmt-check               Check if --file needs formatting (implies --fmt; exits non-zero on diff)");
  print("  --expand-macros           Expand pure defmacro forms in --file via native sandbox (stdout or --out <path>)");
  print("  --macroexpand             Alias for --expand-macros");
  print("  --emit-air                Emit verified AIR-H IR for --file (stdout or --out <path>)");
  print("  --emit-air-l              Emit verified AIR-L IR for --file (stdout or --out <path>)");
  print("  --setup-git-diff <py|js|ts|rust|go|erl>");
  print("                            Configure git diff.alien.textconv + .gitattributes for Alien files");
  print("");
  print("Target & Output:");
  print("  --acr                     Opt-in ACR M:N preemptive green-actor runtime (zero stock overhead)");
  print("  --runtime <stock|acr>     Actor runtime: stock (default) or acr (alias for --acr)");
  print("  --acr-coop                Cooperative ACR mode without preemption checkpoints (with --acr)");
  print("  --acr-rt-qos              Opt-in soft-real-time QoS build: stamps lib/acr_qos.aln enabled (with --acr)");
  print("  --acr-workers <N>         ACR worker thread count 1..64 (sets ALIEN_ACR_WORKERS=<N>)");
  print("  --no-actor-fastpath       Disable automatic stock delegation for actor-free programs under --acr");
  print("  --target <triple>         Target OS/arch (default: x86-64-linux; aarch64-apple-darwin on a macOS arm64 host)");
  print("  --a64-lse                 Enable ARMv8.1-A LSE atomics on Linux/Android AArch64 (auto-ON on Apple Silicon)");
  print("                            Supported: x86-64-linux (x86_64-linux, x86-64), aarch64-linux (arm64-linux, aarch64),");
  print("                            aarch64-apple-darwin (arm64-apple-darwin, arm64-macos),");
  print("                            aarch64-apple-ios (arm64-ios), aarch64-apple-ios-sim (arm64-ios-sim),");
  print("                            aarch64-linux-android (arm64-android, android-arm64),");
  print("                            x86-64-linux-android (x86_64-linux-android, android-x64),");
  print("                            x86-64-pc-windows-msvc (x86_64-pc-windows-msvc, x86-64-windows, win64),");
  print("                            wasm32-unknown-unknown (wasm32, wasm32-web), wasm32-wasi (wasm32-wasip1)");
  print("  --bin, --out-elf <path>   Output ELF64 path (x86-64-linux/aarch64-linux; a clang-linked Mach-O on a macOS host;");
  print("                            default: temp file cleaned up after run)");
  print("  --out-obj <path>          Emit a relocatable object: ELF64 .o (Linux/Android), Mach-O .o (Apple),");
  print("                            COFF .obj (Windows) or a .wasm module (wasm32); zero external tools");
  print("  --lib                     Library mode (valid with --out-obj/--link-*; required on iOS targets, implied there)");
  print("  --lib-prefix <ident>      ASCII C identifier prefix for the 5 library lifecycle exports");
  print("  --emit-header <path>      Emit deterministic C99/C++ header for exported C-ABI symbols");
  print("  --emit-modulemap <path>   Emit a Clang/Swift module.modulemap for the --emit-header header");
  print("  --android-api <N>         Android API level 21..99 for NDK linking (default: 26)");
  print("  --minos <ver>             Apple LC_BUILD_VERSION minos (major.minor[.patch], Apple targets only)");
  print("  --sdk-version <ver>       Apple LC_BUILD_VERSION sdk (major.minor[.patch], Apple targets only)");
  print("  --link-exe <path>         Emit temp .o and link native executable via host cc");
  print("  --link-shared <path>      Emit temp .o (--lib) and link shared library (.so/.dylib) via host cc");
  print("                            Android: <arch>-linux-android<N>-clang (NDK); Windows: lld-link or link.exe");
  print("                            with kernel32.lib ws2_32.lib bcrypt.lib; wasm32 has no link step (.wasm is final)");
  print("  --link-staticlib <path>   Emit temp .o (--lib) and archive static library (.a/.lib) via host ar");
  print("                            Apple: llvm-ar rcsD --format=darwin ($LLVM_AR or PATH; host ar only on macOS)");
  print("  --link-lib <name>         Repeatable library name (-l<name>) for --link-exe/--link-shared");
  print("  --link-dir <dir>          Repeatable library search dir (-L<dir>) for --link-exe/--link-shared");
  print("  --check-contracts         Enable runtime requires/ensures contract checks");
  print("  --no-typecheck            Skip offline static type checking for fast scripting/JIT iteration");
  print("                            (preserves runtime type/memory safety guards and capability checks)");
  print("  --strict-types            Require explicit type annotations on all top-level defs and reject implicit any");
  print("  --caps <list>             Restrict static capabilities: none, all, or a comma list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi");
  print("                            Valid names: io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi (unknown names are an error)");
  print("  --                        End of options; arguments after -- are rejected (use --args for function arguments)");
  print("  --fast                    Use warm background compile daemon when eligible (x86-64; falls back to cold)");
  print("  --json                    Emit machine-readable single-line JSON output and diagnostics");
  print("  --dry-run                 Preview --setup-git-diff changes without writing config or files");
  print("  --opt                     Run proof-carrying E-Graph AST optimizer (alien-opt) before compile");
  print("  --opt-laws <path>         Custom agent rewrite laws file for --opt");
  print("  --opt-stats               Pass --stats to alien-opt and print OPT summary before compile");
  print("  --opt-bin <path>          Path to native alien-opt binary");
  print("  --out, --lean-out, --render-out <path>");
  print("                            Output path for --lean, --render, --expand-macros, --emit-air* (default: stdout)");
  print("  --module, --lean-module <Name>");
  print("                            Lean 4 namespace name for --lean (default: AlienExtracted)");
  print("  --stats                   Print stats summary in --lean or --render mode");
  print("  --lean-bin <path>         Path to native alien-lean binary");
  print("  --verify-bin <path>       Path to native alien-verify binary");
  print("  --annotate                Include original Alien signature comments in --render output");
  print("  --render-bin <path>       Path to native alien-render binary");
  print("  --fmt-bin <path>          Path to native alien-fmt binary");
  print("  --no-letstar              Disable nested let -> let* in --fmt mode");
  print("  --no-thread               Disable linear let* -> ->> in --fmt mode");
  print("  --no-cond                 Disable else-if -> cond in --fmt mode");
  print("  --no-and                  Disable then-guard/and/or flattening in --fmt mode");
  print("  --shake                   Dead-code elimination (tree-shaken ELF64; the default)");
  print("  --no-shake                Disable dead-code elimination");
  print("  -O1, --O1                 Default fast optimization tier (~45 ms cold compile)");
  print("  -O2, --O2                 Release optimization tier (leaf loops, peel inline, escape, FBIP, O2 peephole)");
  print("  --profile                 Compile instrumented ELF64 and pass --profile on run");
  print("  --profile-json            Compile instrumented ELF64 and pass --profile-json on run");
  print("  --trace <fn>              Trace function calls (or \"*\") during compiled execution");
  print("  --max-bytes <N>           Sandbox heap limit in bytes (--eval-fast: 1048576, --sandbox/--safe-jit: 4194304)");
  print("  --max-steps <N>           Sandbox step limit (default: 1000000)");
  print("  --timeout-ms <N>          Wall-clock timeout in ms for --safe-jit (default: 5000)");
  print("  --xao-cache <dir>         Incremental .xao object cache via native alien-link (xa_xao_linker)");
  print("  --auto-xao                Auto incremental .xao cache in <entry_dir>/.alien_xao_cache");
  print("  --lib-dir <dir>           Additional trusted search root for (import ...) modules");
  print("  --xao-linker <path>       Path to native alien-link (xa_xao_linker) binary");
  print("  --workers <N>             Parallel compile workers for --xao-cache");
  print("  --compiler, --native-compiler <path>");
  print("                            Native stage-2 compiler binary (auto-probes alien-compiler, xa_stage2)");
  print("");
  print("Execution (--run / --call / --jit-aln):");
  print("  --run, --call <fn>        Exported function to invoke on compiled binary or JIT");
  print("  --args <sexp>             S-expression argument list for --run/--call");
  print("  --file-arg <path>         Pass file contents as string arg to --run/--call");
  print("  --aln-file-arg <path>     Pass parsed Alien forms from file as arg to --run/--call");
  print("  --raw                     Print raw string return value");
  print("  --format-program          Format returned Lisp forms as program");
  print("  --bench <N>               Run benchmark loop N iterations");
  print("  --gc-stats                Print GC statistics");
  print("  --gc-size <bytes>         Override the GC nursery size (1..4294967296 bytes; clamped to 64 KiB..1 GiB)");
  print("  --help, -h                Show this help message");
  return 0n;
}

/** Construct the initial (empty) CLI options map. */
export function xacDefaultOpts(): XacOpts {
  return new Map();
}

/** Consume a required string flag argument and continue parsing CLI options. */
export function xacTakeStr(flag: string, rest: XacStrList, opts: XacOpts, key: string): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xacParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Validates one proper argument list, preserving its spelling and treating whitespace or comments as no arguments. */
export function xacValidateArgs(raw: unknown): XacResult<unknown> {
  if ((raw === null)) {
    return cons(true, null);
  } else {
    const parsed = xacParseLisp(raw);
    const forms = tail(parsed);
    if ((head(parsed) === null)) {
      return cons(null, ("invalid --args: " + forms));
    } else if ((forms === null)) {
      return cons(true, null);
    } else if ((pairp(forms) && (tail(forms) === null) && (xacProperListLenLoop(head(forms), 0n) >= 0n))) {
      return cons(true, raw);
    } else {
      return cons(null, "invalid --args: expected exactly one proper list");
    }
  }
}

/** Consume and validate a non-negative decimal integer flag argument and continue parsing. */
export function xacTakeUint(flag: string, rest: XacStrList, opts: XacOpts, key: string): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing integer value for " + flag));
  } else {
    const raw = head(rest);
    const val = xacParseUint(raw);
    if ((val === null)) {
      return cons(null, ("invalid non-negative integer for " + flag + ": " + raw));
    } else {
      return xacParseArgsLoop(tail(rest), mapPut(opts, key, raw));
    }
  }
}

/**
 * Consume --gc-size: a positive byte count up to 4294967296, forwarded unchanged to every build and run mode, each
 * of which clamps it to the runtime's 64 KiB..1 GiB nursery range. 0 is rejected (it used to mean the default heap for
 * --file / --jit-aln runs but a 64 KiB nursery for --out-obj objects).
 */
export function xacTakeGcSize(flag: string, rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing integer value for " + flag));
  } else {
    const raw = head(rest);
    const val = xacParseUint(raw);
    if (((val === null) || (val < 1n) || (val > 4294967296n))) {
      return cons(null, ("invalid " + flag + " (expected a byte count from 1 to 4294967296): " + raw));
    } else {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "gc-size", raw));
    }
  }
}

/** Validate and store a --runtime value ("stock" or "acr") into opts. */
export function xacSetRuntime(val: string, rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if (al_equal(val, "acr")) {
    return xacParseArgsLoop(rest, mapPut(mapPut(opts, "acr", true), "runtime-set", true));
  } else if (al_equal(val, "stock")) {
    return xacParseArgsLoop(rest, mapPut(mapPut(opts, "acr", null), "runtime-set", true));
  } else {
    return cons(null, ("invalid --runtime value: " + val + " (expected stock or acr)"));
  }
}

/** Consume and validate the --runtime <stock|acr> flag. */
export function xacTakeRuntime(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --runtime (expected stock or acr)");
  } else {
    return xacSetRuntime(head(rest), tail(rest), opts);
  }
}

/** Validate and store an --acr-workers integer in 1..64 into opts. */
export function xacSetAcrWorkers(raw: string, rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  const val = xacParseUint(raw);
  if (((val === null) || (val < 1n) || (val > 64n))) {
    return cons(null, ("invalid --acr-workers value: " + raw + " (expected integer 1..64)"));
  } else {
    return xacParseArgsLoop(rest, mapPut(opts, "acr-workers", al_str(val)));
  }
}

/** Consume and validate the --acr-workers <1..64> flag. */
export function xacTakeAcrWorkers(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing integer value for --acr-workers (expected 1..64)");
  } else {
    return xacSetAcrWorkers(head(rest), tail(rest), opts);
  }
}

/** Return the canonical target triple selected in opts (defaulting to x86-64-linux). */
export function xacTargetName(opts: XacOpts): string {
  return al_map_get_or(opts, "target", "x86-64-linux");
}

/** Check whether the parsed CLI options target aarch64-linux. */
export function xacA64TargetP(opts: XacOpts): boolean {
  return al_equal(opts.get("target"), "aarch64-linux");
}

/** Check whether the parsed CLI options target aarch64-apple-darwin. */
export function xacDarwinTargetP(opts: XacOpts): boolean {
  return al_equal(opts.get("target"), "aarch64-apple-darwin");
}

/** Check whether the parsed CLI options target iOS or iOS Simulator. */
export function xacIosTargetP(opts: XacOpts): boolean {
  return (
    al_equal(opts.get("target"), "aarch64-apple-ios") ||
    al_equal(opts.get("target"), "aarch64-apple-ios-sim")
  );
}

/** Check whether the parsed CLI options target any Apple Silicon platform (Darwin, iOS, or iOS Simulator). */
export function xacAppleTargetP(opts: XacOpts): boolean {
  return al_or(xacDarwinTargetP(opts), () => xacIosTargetP(opts));
}

/** Check whether the parsed CLI options explicitly select a non-x86-64-linux target. */
export function xacNonX64TargetP(opts: XacOpts): boolean {
  const tgt = opts.get("target");
  return (al_bool((!(tgt === null))) && al_bool((!(al_equal(tgt, "x86-64-linux")))));
}

/**
 * Check whether any object-emission or host-linking output flag is active (including the native macOS temporary
 * link `darwin-tmp-link`).
 */
export function xacObjModeP(opts: XacOpts): boolean {
  return (
    (!(opts.get("out-obj") === null))
      ? true
      : al_or(
        opts.get("darwin-tmp-link"),
        () => (
          al_bool((!(opts.get("link-exe") === null))) ||
          (
            al_bool((!(opts.get("link-shared") === null))) ||
            al_bool((!(opts.get("link-staticlib") === null)))
          )
        )
      )
  );
}

/** Check whether library mode is active (explicit --lib, iOS target, or --link-shared/--link-staticlib). */
export function xacEffectiveLibP(opts: XacOpts): boolean {
  return (
    (!(opts.get("lib") === null))
      ? true
      : al_or(
        xacIosTargetP(opts),
        () => (
          al_bool((!(opts.get("link-shared") === null))) ||
          al_bool((!(opts.get("link-staticlib") === null)))
        )
      )
  );
}

/** Canonical --target triples paired with their accepted aliases (mirrors the compiler's xa-tgt-lookup table). */
export function xacTargetTable(): unknown {
  return [
    ["x86-64-linux", "x86_64-linux", "x86-64"],
    ["aarch64-linux", "arm64-linux", "aarch64"],
    ["aarch64-apple-darwin", "arm64-apple-darwin", "arm64-macos"],
    ["aarch64-apple-ios", "arm64-ios"],
    ["aarch64-apple-ios-sim", "arm64-ios-sim"],
    ["aarch64-linux-android", "arm64-android", "android-arm64"],
    ["x86-64-linux-android", "x86_64-linux-android", "android-x64"],
    ["x86-64-pc-windows-msvc", "x86_64-pc-windows-msvc", "x86-64-windows", "win64"],
    ["wasm32-unknown-unknown", "wasm32", "wasm32-web"],
    ["wasm32-wasi", "wasm32-wasip1"]
  ];
}

/** Scan the target table for a row whose canonical name or alias equals tgt, returning the canonical triple or nil. */
export function xacNormalizeTargetLoop(rows: unknown, tgt: string): unknown {
  if ((rows === null)) {
    return null;
  } else if (al_truthy(xacListContainsP(head(rows), tgt))) {
    return head(head(rows));
  } else {
    return xacNormalizeTargetLoop(tail(rows), tgt);
  }
}

/** Normalize a --target triple or accepted alias to its canonical triple, or nil if unsupported. */
export function xacNormalizeTarget(tgt: string): unknown {
  return xacNormalizeTargetLoop(xacTargetTable(), tgt);
}

/** Human-readable list of the 10 canonical --target triples for diagnostics. */
export function xacTargetExpectedMsg(): string {
  return "expected x86-64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, aarch64-linux-android, x86-64-linux-android, x86-64-pc-windows-msvc, wasm32-unknown-unknown, or wasm32-wasi";
}

/** Consume and normalize the --target flag against all supported canonical triples and aliases. */
export function xacTakeTarget(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing value for --target (" + xacTargetExpectedMsg() + ")"));
  } else {
    const tgt = head(rest);
    const canon = xacNormalizeTarget(tgt);
    if ((canon === null)) {
      return cons(null, ("invalid --target value: " + tgt + " (" + xacTargetExpectedMsg() + ")"));
    } else {
      return xacParseArgsLoop(tail(rest), mapPut(mapPut(opts, "target", canon), "target-set", true));
    }
  }
}

/** Consume and validate --android-api <N> (Android API level 21..99; 64-bit NDK targets start at API 21). */
export function xacTakeAndroidApi(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --android-api (expected an integer API level 21..99)");
  } else {
    const n = xacParseUint(head(rest));
    if (((!(n === null)) && (n >= 21n) && (n <= 99n) && (al_len(head(rest)) <= 2n))) {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "android-api", head(rest)));
    } else {
      return cons(
        null,
        ("invalid --android-api value: " + head(rest) + " (expected an integer API level 21..99)")
      );
    }
  }
}

/** Return the selected Android API level string (default 26, Android 8.0). */
export function xacAndroidApi(opts: XacOpts): string {
  return al_map_get_or(opts, "android-api", "26");
}

/** Check whether the parsed CLI options target Android (aarch64-linux-android or x86-64-linux-android). */
export function xacAndroidTargetP(opts: XacOpts): boolean {
  return (
    al_equal(opts.get("target"), "aarch64-linux-android") ||
    al_equal(opts.get("target"), "x86-64-linux-android")
  );
}

/** Check whether the parsed CLI options target Windows x64 (x86-64-pc-windows-msvc). */
export function xacWindowsTargetP(opts: XacOpts): boolean {
  return al_equal(opts.get("target"), "x86-64-pc-windows-msvc");
}

/** Check whether the parsed CLI options target WebAssembly (wasm32-unknown-unknown or wasm32-wasi). */
export function xacWasmTargetP(opts: XacOpts): boolean {
  return (
    al_equal(opts.get("target"), "wasm32-unknown-unknown") ||
    al_equal(opts.get("target"), "wasm32-wasi")
  );
}

/** Check whether the selected target can build a static --out-elf executable directly (Linux glibc-free ELF only). */
export function xacElfExeTargetP(opts: XacOpts): boolean {
  const tgt = xacTargetName(opts);
  return (al_equal(tgt, "x86-64-linux") || al_equal(tgt, "aarch64-linux"));
}

/** Return the object-only artifact hint used when a target cannot emit --out-elf executables. */
export function xacObjOnlyHint(opts: XacOpts): string {
  if (al_truthy(xacWasmTargetP(opts))) {
    return "use --out-obj <path.wasm>";
  } else if (al_truthy(xacWindowsTargetP(opts))) {
    return "use --out-obj <path.obj>, --link-exe, --link-shared, or --link-staticlib";
  } else if (al_truthy(xacAndroidTargetP(opts))) {
    return "use --out-obj <path.o>, --link-shared, --link-exe, or --link-staticlib";
  } else {
    return "use --out-obj <path.o>";
  }
}

/** Return true if byte cc is an ASCII letter or underscore ([A-Za-z_]). */
export function xacCIdentHeadP(cc: bigint): boolean {
  return (
    (al_bool((cc >= 65n)) && al_bool((cc <= 90n))) ||
    ((al_bool((cc >= 97n)) && al_bool((cc <= 122n))) || al_bool((cc === 95n)))
  );
}

/** Return true if byte cc is an ASCII alphanumeric or underscore ([A-Za-z0-9_]). */
export function xacCIdentBodyP(cc: bigint): boolean {
  return al_or(xacCIdentHeadP(cc), () => (al_bool((cc >= 48n)) && al_bool((cc <= 57n))));
}

/** Tail-recursively verify all remaining bytes in a C identifier satisfy [A-Za-z0-9_]. */
export function xacCIdentLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xacCIdentBodyP(al_at(s, i)))) {
    return xacCIdentLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Return true iff s matches the strict ASCII C identifier grammar ^[A-Za-z_][A-Za-z0-9_]*$. */
export function xacCIdentP(s: string): boolean {
  const n = al_len(s);
  return ((n > 0n) ? (al_truthy(xacCIdentHeadP(al_at(s, 0n))) ? xacCIdentLoop(s, 1n, n) : null) : null);
}

/** Consume and validate --lib-prefix <ident> against ^[A-Za-z_][A-Za-z0-9_]*$. */
export function xacTakeLibPrefix(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --lib-prefix");
  } else {
    const pfx = head(rest);
    if (al_truthy(xacCIdentP(pfx))) {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "lib-prefix", pfx));
    } else {
      return cons(null, ("invalid --lib-prefix value: " + pfx + " (must match ^[A-Za-z_][A-Za-z0-9_]*$)"));
    }
  }
}

/** Split a dot-separated Apple version string into raw component strings without empty-segment loss. */
export function xacSplitDotsLoop(s: string, i: bigint, n: bigint, start: bigint, acc: XacStrList): XacStrList {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xacSplitDotsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xacSplitDotsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Parse a numeric Apple version component and check that it lies within [0, maxv]. */
export function xacAppleVerPartOkP(part: string, maxv: bigint): boolean {
  const v = xacParseUint(part);
  return (al_bool((!(v === null))) && (al_bool((v >= 0n)) && al_bool((v <= maxv))));
}

/** Validate an Apple version string major.minor[.patch] against Mach-O LC_BUILD_VERSION ranges. */
export function xacValidAppleVerP(s: string): boolean {
  if (((al_len(s) === 0n) || al_truthy(xacHasBadPathCtrlP(s)))) {
    return null;
  } else {
    const parts = xacSplitDotsLoop(s, 0n, al_len(s), 0n, null);
    const cnt = al_len(parts);
    if ((cnt === 2n)) {
      return (
        al_truthy(xacAppleVerPartOkP(nth(0n, parts), 65535n))
          ? xacAppleVerPartOkP(nth(1n, parts), 255n)
          : null
      );
    } else if ((cnt === 3n)) {
      return (
        al_truthy(xacAppleVerPartOkP(nth(0n, parts), 65535n))
          ? (
            al_truthy(xacAppleVerPartOkP(nth(1n, parts), 255n))
              ? xacAppleVerPartOkP(nth(2n, parts), 255n)
              : null
          )
          : null
      );
    } else {
      return null;
    }
  }
}

/** Consume and validate --minos or --sdk-version as major.minor[.patch]. */
export function xacTakeAppleVer(flag: string, rest: XacStrList, opts: XacOpts, key: string): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag + " (expected major.minor[.patch])"));
  } else {
    const ver = head(rest);
    if (al_truthy(xacValidAppleVerP(ver))) {
      return xacParseArgsLoop(tail(rest), mapPut(opts, key, ver));
    } else {
      return cons(null, ("invalid " + flag + " value: " + ver + " (expected numeric major.minor[.patch])"));
    }
  }
}

/** Consume and validate repeatable --link-lib / --link-dir arguments, rejecting empty, control-char, or leading-dash values. */
export function xacTakeLinkArg(flag: string, rest: XacStrList, opts: XacOpts, key: string): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    const val = head(rest);
    if (((al_len(val) === 0n) || al_truthy(xacHasBadPathCtrlP(val)))) {
      return cons(null, ("invalid " + flag + " value (empty or contains control characters)"));
    } else if ((al_at(val, 0n) === 45n)) {
      return cons(null, ("invalid " + flag + " value: " + val + " (leading '-' is forbidden)"));
    } else {
      const prev = al_map_get_or(opts, key, null);
      return xacParseArgsLoop(tail(rest), mapPut(opts, key, cons(val, prev)));
    }
  }
}

/** Validate a --render target language alias (py, js, ts, rust, go, erl, cpp/c++/cxx, compact/alien). */
export function xacValidRenderLangP(raw: string): boolean {
  const low = stringDowncase(raw);
  return (
    al_equal(low, "py") ||
    (
      al_equal(low, "python") ||
      (
        al_equal(low, "js") ||
        (
          al_equal(low, "javascript") ||
          (
            al_equal(low, "ts") ||
            (
              al_equal(low, "typescript") ||
              (
                al_equal(low, "rust") ||
                (
                  al_equal(low, "rs") ||
                  (
                    al_equal(low, "go") ||
                    (
                      al_equal(low, "golang") ||
                      (
                        al_equal(low, "erl") ||
                        (
                          al_equal(low, "erlang") ||
                          (
                            al_equal(low, "cpp") ||
                            (
                              al_equal(low, "c++") ||
                              (al_equal(low, "cxx") || (al_equal(low, "compact") || al_equal(low, "alien")))
                            )
                          )
                        )
                      )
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

/** Consume and validate the --render language option. */
export function xacTakeRender(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --render (expected py, js, ts, rust, go, erl, cpp, or compact)");
  } else {
    const lang = head(rest);
    if (al_truthy(xacValidRenderLangP(lang))) {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "render", lang));
    } else {
      return cons(
        null,
        ("invalid --render value: " + lang + " (expected py, js, ts, rust, go, erl, cpp, or compact)")
      );
    }
  }
}

/** Normalize a --setup-git-diff language alias to its canonical short name (py, js, ts, rust, go, erl). */
export function xacNormalizeGitDiffLang(raw: string): unknown {
  const low = stringDowncase(raw);
  if ((al_equal(low, "py") || al_equal(low, "python"))) {
    return "py";
  } else if ((al_equal(low, "js") || al_equal(low, "javascript"))) {
    return "js";
  } else if ((al_equal(low, "ts") || al_equal(low, "typescript"))) {
    return "ts";
  } else if ((al_equal(low, "rust") || al_equal(low, "rs"))) {
    return "rust";
  } else if ((al_equal(low, "go") || al_equal(low, "golang"))) {
    return "go";
  } else if ((al_equal(low, "erl") || al_equal(low, "erlang"))) {
    return "erl";
  } else {
    return null;
  }
}

/** Consume and validate the --setup-git-diff language option. */
export function xacTakeGitDiff(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --setup-git-diff (expected py, js, ts, rust, go, or erl)");
  } else {
    const raw = head(rest);
    const norm = xacNormalizeGitDiffLang(raw);
    if ((norm === null)) {
      return cons(null, ("invalid --setup-git-diff value: " + raw + " (expected py, js, ts, rust, go, or erl)"));
    } else {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "setup-git-diff", norm));
    }
  }
}

/** Check whether a single capability token is one of the 10 supported static capability names. */
export function xacCapsFlagNameOkP(s: string): boolean {
  return (
    al_equal(s, "io") ||
    (
      al_equal(s, "fs-ro") ||
      (
        al_equal(s, "fs-rw") ||
        (
          al_equal(s, "fs") ||
          (
            al_equal(s, "net") ||
            (
              al_equal(s, "exec") ||
              (al_equal(s, "actors") || (al_equal(s, "jit") || (al_equal(s, "try") || al_equal(s, "ffi"))))
            )
          )
        )
      )
    )
  );
}

/** Validate each comma-separated capability name in a --caps list. */
export function xacCapsPartsValidLoop(s: string, n: bigint, start: bigint, i: bigint): boolean {
  if ((i >= n)) {
    return xacCapsFlagNameOkP(al_sub(s, start, n));
  } else if ((al_at(s, i) === 44n)) {
    return (
      al_truthy(xacCapsFlagNameOkP(al_sub(s, start, i)))
        ? xacCapsPartsValidLoop(s, n, al_wrap((i + 1n)), al_wrap((i + 1n)))
        : null
    );
  } else {
    return xacCapsPartsValidLoop(s, n, start, al_wrap((i + 1n)));
  }
}

/** "none" / "all" / "*" / "" stand alone; otherwise every comma-separated name must be a known capability. */
export function xacCapsValidP(s: string): boolean {
  return (
    al_equal(s, "")
      ? true
      : (
        al_equal(s, "none")
          ? true
          : (
            al_equal(s, "all")
              ? true
              : (al_equal(s, "*") ? true : xacCapsPartsValidLoop(s, al_len(s), 0n, 0n))
          )
      )
  );
}

/** Consume, lowercase, and validate the --caps static capability specification. */
export function xacTakeCaps(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((rest === null)) {
    return cons(null, "missing value for --caps");
  } else {
    const v = stringDowncase(head(rest));
    if (al_truthy(xacCapsValidP(v))) {
      return xacParseArgsLoop(tail(rest), mapPut(opts, "caps", v));
    } else {
      return cons(
        null,
        ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, ffi)")
      );
    }
  }
}

/** Consume the --assemble flag and its optional directory argument (defaulting to '.'). */
export function xacTakeAssemble(rest: XacStrList, opts: XacOpts): XacResult<unknown> {
  if (((!(rest === null)) && (!al_truthy(xacStartsWithDash(head(rest)))))) {
    return xacParseArgsLoop(tail(rest), mapPut(opts, "assemble", head(rest)));
  } else {
    return xacParseArgsLoop(rest, mapPut(opts, "assemble", "."));
  }
}

/** Parse all CLI argv tokens into a HAMT options map, rejecting unknown flags and post-'--' args. */
export function xacParseArgsLoop(args: XacStrList, opts: XacOpts): XacResult<unknown> {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xacParseArgsLoop(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--assemble")) {
      return xacTakeAssemble(rest, opts);
    } else if (al_equal(a, "--file")) {
      return xacTakeStr(a, rest, opts, "file");
    } else if (al_equal(a, "--aln-manifest")) {
      return xacTakeStr(a, rest, opts, "manifest");
    } else if (al_equal(a, "--jit-aln")) {
      return xacTakeStr(a, rest, opts, "jit-aln");
    } else if (al_equal(a, "--no-macro-cache")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-macro-cache", true));
    } else if (al_equal(a, "--reader-self-test")) {
      return xacParseArgsLoop(rest, mapPut(opts, "reader-self-test", true));
    } else if (al_equal(a, "--sandbox")) {
      return xacParseArgsLoop(rest, mapPut(opts, "sandbox", true));
    } else if (al_equal(a, "--safe-jit")) {
      return xacParseArgsLoop(rest, mapPut(opts, "safe-jit", true));
    } else if (al_equal(a, "--timeout-ms")) {
      return xacTakeUint(a, rest, opts, "timeout-ms");
    } else if (al_equal(a, "--compile-daemon")) {
      return xacParseArgsLoop(rest, mapPut(opts, "compile-daemon", true));
    } else if (al_equal(a, "--daemon-input")) {
      return xacTakeStr(a, rest, opts, "daemon-input");
    } else if (al_equal(a, "--daemon-start")) {
      return xacParseArgsLoop(rest, mapPut(opts, "daemon-start", true));
    } else if (al_equal(a, "--daemon-stop")) {
      return xacParseArgsLoop(rest, mapPut(opts, "daemon-stop", true));
    } else if (al_equal(a, "--daemon-status")) {
      return xacParseArgsLoop(rest, mapPut(opts, "daemon-status", true));
    } else if (al_equal(a, "--daemon-dir")) {
      return xacTakeStr(a, rest, opts, "daemon-dir");
    } else if (al_equal(a, "--fast")) {
      return xacParseArgsLoop(rest, mapPut(opts, "fast", true));
    } else if (al_equal(a, "--eval-fast")) {
      return xacTakeStr(a, rest, opts, "eval-fast");
    } else if (al_equal(a, "--max-bytes")) {
      return xacTakeUint(a, rest, opts, "max-bytes");
    } else if (al_equal(a, "--max-steps")) {
      return xacTakeUint(a, rest, opts, "max-steps");
    } else if (al_equal(a, "--verify")) {
      return xacParseArgsLoop(rest, mapPut(opts, "verify", true));
    } else if (al_equal(a, "--verify-native")) {
      return xacParseArgsLoop(rest, mapPut(opts, "verify-native", true));
    } else if ((al_equal(a, "--expand-macros") || al_equal(a, "--macroexpand"))) {
      return xacParseArgsLoop(rest, mapPut(opts, "expand-macros", true));
    } else if (al_equal(a, "--emit-air")) {
      return xacParseArgsLoop(rest, mapPut(opts, "emit-air", true));
    } else if (al_equal(a, "--emit-air-l")) {
      return xacParseArgsLoop(rest, mapPut(opts, "emit-air-l", true));
    } else if (al_equal(a, "--native")) {
      return xacParseArgsLoop(rest, mapPut(opts, "native", true));
    } else if (al_equal(a, "--verify-bin")) {
      return xacTakeStr(a, rest, opts, "verify-bin");
    } else if (al_equal(a, "--trace")) {
      return xacTakeStr(a, rest, opts, "trace");
    } else if (al_equal(a, "--json")) {
      return xacParseArgsLoop(rest, mapPut(opts, "json", true));
    } else if (al_equal(a, "--setup-git-diff")) {
      return xacTakeGitDiff(rest, opts);
    } else if (al_equal(a, "--dry-run")) {
      return xacParseArgsLoop(rest, mapPut(opts, "dry-run", true));
    } else if (al_equal(a, "--check-contracts")) {
      return xacParseArgsLoop(rest, mapPut(opts, "check-contracts", true));
    } else if (al_equal(a, "--no-typecheck")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-typecheck", true));
    } else if (al_equal(a, "--strict-types")) {
      return xacParseArgsLoop(rest, mapPut(opts, "strict-types", true));
    } else if (al_equal(a, "--caps")) {
      return xacTakeCaps(rest, opts);
    } else if (al_equal(a, "--acr")) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "acr", true), "runtime-set", true));
    } else if (al_equal(a, "--runtime")) {
      return xacTakeRuntime(rest, opts);
    } else if (al_truthy(xacStartsWithP(a, "--runtime="))) {
      return xacSetRuntime(al_sub(a, 10n, al_len(a)), rest, opts);
    } else if (al_equal(a, "--acr-coop")) {
      return xacParseArgsLoop(rest, mapPut(opts, "acr-coop", true));
    } else if (al_equal(a, "--acr-rt-qos")) {
      return xacParseArgsLoop(rest, mapPut(opts, "acr-rt-qos", true));
    } else if (al_equal(a, "--acr-workers")) {
      return xacTakeAcrWorkers(rest, opts);
    } else if (al_truthy(xacStartsWithP(a, "--acr-workers="))) {
      return xacSetAcrWorkers(al_sub(a, 14n, al_len(a)), rest, opts);
    } else if (al_equal(a, "--no-actor-fastpath")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-actor-fastpath", true));
    } else if (al_equal(a, "--target")) {
      return xacTakeTarget(rest, opts);
    } else if (al_equal(a, "--a64-lse")) {
      return xacParseArgsLoop(rest, mapPut(opts, "a64-lse", true));
    } else if ((al_equal(a, "--bin") || al_equal(a, "--out-elf"))) {
      return xacTakeStr(a, rest, opts, "bin");
    } else if (al_equal(a, "--out-obj")) {
      return xacTakeStr(a, rest, opts, "out-obj");
    } else if (al_equal(a, "--lib")) {
      return xacParseArgsLoop(rest, mapPut(opts, "lib", true));
    } else if (al_equal(a, "--lib-prefix")) {
      return xacTakeLibPrefix(rest, opts);
    } else if (al_equal(a, "--emit-header")) {
      return xacTakeStr(a, rest, opts, "emit-header");
    } else if (al_equal(a, "--emit-modulemap")) {
      return xacTakeStr(a, rest, opts, "emit-modulemap");
    } else if (al_equal(a, "--android-api")) {
      return xacTakeAndroidApi(rest, opts);
    } else if (al_equal(a, "--minos")) {
      return xacTakeAppleVer(a, rest, opts, "minos");
    } else if (al_equal(a, "--sdk-version")) {
      return xacTakeAppleVer(a, rest, opts, "sdk-version");
    } else if (al_equal(a, "--link-exe")) {
      return xacTakeStr(a, rest, opts, "link-exe");
    } else if (al_equal(a, "--link-shared")) {
      return xacTakeStr(a, rest, opts, "link-shared");
    } else if (al_equal(a, "--link-staticlib")) {
      return xacTakeStr(a, rest, opts, "link-staticlib");
    } else if (al_equal(a, "--link-lib")) {
      return xacTakeLinkArg(a, rest, opts, "link-libs-rev");
    } else if (al_equal(a, "--link-dir")) {
      return xacTakeLinkArg(a, rest, opts, "link-dirs-rev");
    } else if ((al_equal(a, "--native-compiler") || al_equal(a, "--compiler"))) {
      return xacTakeStr(a, rest, opts, "compiler");
    } else if (al_equal(a, "--xao-cache")) {
      return xacTakeStr(a, rest, opts, "xao-cache");
    } else if (al_equal(a, "--auto-xao")) {
      return xacParseArgsLoop(rest, mapPut(opts, "auto-xao", true));
    } else if (al_equal(a, "--lib-dir")) {
      return xacTakeStr(a, rest, opts, "lib-dir");
    } else if (al_equal(a, "--xao-linker")) {
      return xacTakeStr(a, rest, opts, "xao-linker");
    } else if (al_equal(a, "--workers")) {
      return xacTakeUint(a, rest, opts, "workers");
    } else if ((al_equal(a, "--run") || al_equal(a, "--call"))) {
      return xacTakeStr(a, rest, opts, "run");
    } else if (al_equal(a, "--args")) {
      return xacTakeStr(a, rest, opts, "args");
    } else if (al_equal(a, "--file-arg")) {
      return xacTakeStr(a, rest, opts, "file-arg");
    } else if (al_equal(a, "--aln-file-arg")) {
      return xacTakeStr(a, rest, opts, "aln-file-arg");
    } else if (al_equal(a, "--raw")) {
      return xacParseArgsLoop(rest, mapPut(opts, "raw", true));
    } else if (al_equal(a, "--format-program")) {
      return xacParseArgsLoop(rest, mapPut(opts, "format-program", true));
    } else if (al_equal(a, "--bench")) {
      return xacTakeUint(a, rest, opts, "bench");
    } else if (al_equal(a, "--gc-stats")) {
      return xacParseArgsLoop(rest, mapPut(opts, "gc-stats", true));
    } else if (al_equal(a, "--gc-size")) {
      return xacTakeGcSize(a, rest, opts);
    } else if (al_equal(a, "--opt")) {
      return xacParseArgsLoop(rest, mapPut(opts, "opt", true));
    } else if (al_equal(a, "--opt-laws")) {
      return xacTakeStr(a, rest, opts, "opt-laws");
    } else if (al_equal(a, "--opt-stats")) {
      return xacParseArgsLoop(rest, mapPut(opts, "opt-stats", true));
    } else if (al_equal(a, "--opt-bin")) {
      return xacTakeStr(a, rest, opts, "opt-bin");
    } else if (al_equal(a, "--lean")) {
      return xacParseArgsLoop(rest, mapPut(opts, "lean", true));
    } else if ((al_equal(a, "--lean-out") || al_equal(a, "--out"))) {
      return xacTakeStr(a, rest, mapPut(opts, "lean-out-flag", a), "lean-out");
    } else if ((al_equal(a, "--lean-module") || al_equal(a, "--module"))) {
      return xacTakeStr(a, rest, opts, "lean-module");
    } else if (al_equal(a, "--lean-bin")) {
      return xacTakeStr(a, rest, opts, "lean-bin");
    } else if (al_equal(a, "--render")) {
      return xacTakeRender(rest, opts);
    } else if (al_equal(a, "--render-bin")) {
      return xacTakeStr(a, rest, opts, "render-bin");
    } else if (al_equal(a, "--annotate")) {
      return xacParseArgsLoop(rest, mapPut(opts, "annotate", true));
    } else if (al_equal(a, "--render-out")) {
      return xacTakeStr(a, rest, mapPut(opts, "lean-out-flag", a), "lean-out");
    } else if (al_equal(a, "--fmt")) {
      return xacParseArgsLoop(rest, mapPut(opts, "fmt", true));
    } else if ((al_equal(a, "--fmt-in-place") || al_equal(a, "-i"))) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "fmt", true), "fmt-in-place", true));
    } else if (al_equal(a, "--fmt-check")) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "fmt", true), "fmt-check", true));
    } else if (al_equal(a, "--fmt-bin")) {
      return xacTakeStr(a, rest, opts, "fmt-bin");
    } else if (al_equal(a, "--no-letstar")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-letstar", true));
    } else if (al_equal(a, "--no-thread")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-thread", true));
    } else if (al_equal(a, "--no-cond")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-cond", true));
    } else if (al_equal(a, "--no-and")) {
      return xacParseArgsLoop(rest, mapPut(opts, "no-and", true));
    } else if (al_equal(a, "--stats")) {
      return xacParseArgsLoop(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--shake")) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "shake", true), "no-shake", null));
    } else if (al_equal(a, "--no-shake")) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "shake", null), "no-shake", true));
    } else if ((al_equal(a, "-O2") || al_equal(a, "--O2"))) {
      return xacParseArgsLoop(rest, mapPut(opts, "o2", true));
    } else if ((al_equal(a, "-O1") || al_equal(a, "--O1"))) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "o2", null), "o1-set", true));
    } else if (al_equal(a, "--profile")) {
      return xacParseArgsLoop(rest, mapPut(opts, "profile", true));
    } else if (al_equal(a, "--profile-json")) {
      return xacParseArgsLoop(rest, mapPut(mapPut(opts, "profile", true), "profile-json", true));
    } else if (al_equal(a, "--")) {
      if ((rest === null)) {
        return cons(true, opts);
      } else {
        return cons(
          null,
          ("arguments after -- are not supported (they would be silently ignored): " + head(rest) + " (use --args for function arguments)")
        );
      }
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Return true when a numeric option string parses to a strictly positive integer. */
export function xacPosUintStr(s: unknown): boolean {
  if ((s === null)) {
    return null;
  } else {
    const v = xacParseUint(s);
    return (al_bool((!(v === null))) && al_bool((v > 0n)));
  }
}

/** Prepend a flag/value pair onto a reversed argv accumulator when val is non-nil. */
export function xacPushOptKv(rev: XacStrList, flag: string, val: unknown): XacStrList {
  if ((val === null)) {
    return rev;
  } else {
    return cons(val, cons(flag, rev));
  }
}

/** Prepend a boolean flag onto a reversed argv accumulator when enabled. */
export function xacPushOptFlag(rev: XacStrList, flag: string, on: unknown): XacStrList {
  if ((on === null)) {
    return rev;
  } else {
    return cons(flag, rev);
  }
}

/** Append execution-time flags (--args, --file-arg, --bench, GC, profiling) to a compiled binary command. */
export function xacAppendRunFlags(baseCmd: XacStrList, opts: XacOpts): XacStrList {
  const r0 = reverse(baseCmd);
  const r1 = xacPushOptKv(r0, "--args", opts.get("args"));
  const r2 = xacPushOptKv(r1, "--file-arg", opts.get("file-arg"));
  const r3 = xacPushOptKv(r2, "--aln-file-arg", opts.get("aln-file-arg"));
  const r4 = xacPushOptFlag(r3, "--raw", opts.get("raw"));
  const r5 = xacPushOptFlag(r4, "--format-program", opts.get("format-program"));
  const benchS = opts.get("bench");
  const r6 = (al_truthy(xacPosUintStr(benchS)) ? xacPushOptKv(r5, "--bench", benchS) : r5);
  const r7 = xacPushOptFlag(r6, "--gc-stats", opts.get("gc-stats"));
  const gcszS = opts.get("gc-size");
  const r8 = (al_truthy(xacPosUintStr(gcszS)) ? xacPushOptKv(r7, "--gc-size", gcszS) : r7);
  const r9 = (al_truthy(opts.get("profile-json")) ? xacPushOptFlag(r8, "--profile-json", true) : (al_truthy(opts.get("profile")) ? xacPushOptFlag(r8, "--profile", true) : r8));
  return reverse(r9);
}

/** Return the compiler module names in Makefile COMPILER_MODULES order for --assemble. */
export function xacCompilerModules(): XacStrList {
  return [
    "xa_ir_asm.aln",
    "xa_ir_asm_enc.aln",
    "xa_obj_elf.aln",
    "xa_obj_macho.aln",
    "xa_obj_coff.aln",
    "xa_obj_wasm.aln",
    "xa_stdlib.aln",
    "xa_stdlib_embed.aln",
    "xa_air.aln",
    "xa_air_fmt.aln",
    "xa_air_verify.aln",
    "xa_air_selftest.aln",
    "xa_air_lower.aln",
    "xa_ffi_abi.aln",
    "xa_air_rt.aln",
    "xa_air_rt_expand.aln",
    "xa_air_rt_core.aln",
    "xa_air_rt_core_str.aln",
    "xa_air_rt_link.aln",
    "xa_air_rt_pal.aln",
    "xa_air_rt_pal_ffi.aln",
    "xa_air_rt_pal_lib.aln",
    "xa_air_rt_pal_win.aln",
    "xa_air_rt_w1_num.aln",
    "xa_air_rt_w1_num_big.aln",
    "xa_air_rt_w1_data.aln",
    "xa_air_rt_w1_data_hamt_a.aln",
    "xa_air_rt_w1_data_hamt_b.aln",
    "xa_air_rt_w1_data_str.aln",
    "xa_air_rt_w1_data_pvec.aln",
    "xa_air_rt_w1_data_bytes.aln",
    "xa_air_rt_w1_data_poly.aln",
    "xa_air_rt_w1_sys.aln",
    "xa_air_rt_w1_fd.aln",
    "xa_air_rt_w2_sb.aln",
    "xa_air_rt_w2_sb_iso.aln",
    "xa_air_rt_w2_par.aln",
    "xa_air_rt_w2_par_lock.aln",
    "xa_air_rt_w2_par_pool.aln",
    "xa_air_rt_w2_par_tcp.aln",
    "xa_air_rt_x64_tmpl.aln",
    "xa_air_rt_x64_tmpl_core.aln",
    "xa_air_rt_x64_tmpl_num.aln",
    "xa_air_rt_x64_tmpl_data.aln",
    "xa_air_rt_x64_tmpl_sys.aln",
    "xa_air_rt_x64_tmpl_sb.aln",
    "xa_air_rt_x64_tmpl_par.aln",
    "xa_air_rt_x64_tmpl_pal.aln",
    "xa_air_opt.aln",
    "xa_air_opt_airh.aln",
    "xa_air_opt_airl_a.aln",
    "xa_air_opt_airl_b.aln",
    "xa_air_opt_selftest.aln",
    "xa_air_ra.aln",
    "xa_air_ra_live.aln",
    "xa_air_ra_alloc.aln",
    "xa_air_ra_emit.aln",
    "xa_be_x64.aln",
    "xa_be_a64.aln",
    "xa_be_a64_asm_a.aln",
    "xa_be_a64_asm_b.aln",
    "xa_be_a64_elf.aln",
    "xa_be_a64_abi.aln",
    "xa_be_a64_isel_a.aln",
    "xa_be_a64_isel_b.aln",
    "xa_be_a64_term.aln",
    "xa_be_a64_api_a.aln",
    "xa_be_a64_api_b.aln",
    "xa_be_a64_prog_a.aln",
    "xa_be_a64_prog_b.aln",
    "xa_be_a64_selftest_a.aln",
    "xa_be_a64_selftest_b.aln",
    "xa_be_wasm.aln",
    "xa_be_wasm_isel.aln",
    "xa_comp_mac.aln",
    "xa_comp_traits.aln",
    "xa_comp_types.aln",
    "xa_comp_o2.aln",
    "xa_comp_o2_rewrite.aln",
    "xa_comp_o2_fbip.aln",
    "xa_comp_o2_noalloc.aln",
    "xa_comp_caps.aln",
    "xa_comp_mod.aln",
    "xa_comp_modscope.aln",
    "xa_acr_driver.aln",
    "xa_acr_x64_switch.aln",
    "xa_acr_a64_switch.aln",
    "xa_acr_links.aln",
    "xa_acr_runtime.aln",
    "xa_acr_runtime_core.aln",
    "xa_acr_runtime_sched.aln",
    "xa_acr_dirty_io.aln",
    "xa_acr_dirty_io_pool.aln",
    "xa_acr_reactor.aln",
    "xa_acr_par.aln",
    "xa_acr_pass.aln",
    "xa_acr_compile.aln",
    "xa_acr_compile_a64.aln"
  ];
}

/** Read all compiler module files in order, inserting newline separators and verifying each exists. */
/** @caps (!fs-ro !try) */
export function xacReadModulesLoop(dir: string, mods: XacStrList, first: boolean, accRev: XacStrList): XacResult<unknown> {
  if ((mods === null)) {
    return cons(true, reverse(accRev));
  } else {
    const mfile = head(mods);
    const mpath = xacPathJoin(dir, mfile);
    if ((!al_truthy(xacRegularFileP(mpath)))) {
      return cons(null, ("missing compiler module: " + mpath));
    } else {
      const txt = readFile(mpath);
      const acc1 = (al_truthy(first) ? accRev : cons("\n", accRev));
      const acc2 = cons(txt, acc1);
      const rem = tail(mods);
      if ((rem === null)) {
        const n = al_len(txt);
        const acc3 = (((n > 0n) && (al_at(txt, -1n) === 10n)) ? acc2 : cons("\n", acc2));
        return cons(true, reverse(acc3));
      } else {
        return xacReadModulesLoop(dir, rem, null, acc2);
      }
    }
  }
}

/** Concatenate modular compiler sources and atomically publish xa_compiler_all.aln via temp-file rename. */
/** @caps (!io !fs !exec !try) */
export function xacDoAssemble(dir: string, opts: XacOpts, emitOk: boolean, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "assemble", e, 1n, t0)), (parts(xacReadModulesLoop(dir, xacCompilerModules(), true, null)))(), (() => {
    const prog = bytesConcat(parts);
    const outPath = xacPathJoin(dir, "xa_compiler_all.aln");
    const script = ("set -eu; PATH=/usr/bin:/bin; " + xacShPortableFns() + "t=$(mktemp -- \"$1/.xa_compiler_all.XXXXXXXX\"); " + "trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; chmod -- 644 \"$t\"; " + "mv_t \"$t\" \"$2\"");
    const run = sysExec(["/bin/sh", "-c", script, "_", dir, outPath], prog);
    if ((!(head(run) === 0n))) {
      return xacErrOpts(opts, "assemble", "failed to publish assembled compiler source", 1n, t0);
    } else {
      if (al_truthy(emitOk)) {
        const t1 = sysTimeNs();
        const ms = xacFormatMs((t1 - t0));
        if (al_truthy(opts.get("json"))) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"assemble\",\"out\":",
                xacJsonStr(outPath),
                ",\"bytes\":",
                al_str(al_len(prog)),
                ",\"ms\":",
                ms,
                "}"
              ]
            )
          );
        } else {
          print(("Assembled " + al_str(al_len(xacCompilerModules())) + " modules -> " + outPath + " (" + al_str(al_len(prog)) + " B) in " + ms + " ms"));
        }
      }
      return 0n;
    }
  })());
}

/** Resolve and ownership/mode-verify (0700, non-symlink) the background compile daemon directory. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveDaemonDir(opts: XacOpts, createP: boolean): XacResult<string> {
  const d = opts.get("daemon-dir");
  const xdg = ((d === null) ? xacGetenv("XDG_RUNTIME_DIR") : null);
  const xdgNe = (al_bool((!(xdg === null))) && al_bool((al_len(xdg) > 0n)));
  if (((!(d === null)) && ((al_len(d) === 0n) || al_truthy(xacHasBadPathCtrlP(d))))) {
    return cons(null, "invalid --daemon-dir path");
  } else if (((!(d === null)) && (!(xacPathSymlinkHit(d) === null)))) {
    return cons(null, ("Security error: refusing symlinked --daemon-dir path: " + xacPathSymlinkHit(d)));
  } else if ((al_truthy(xdgNe) && al_truthy(xacHasBadPathCtrlP(xdg)))) {
    return cons(null, "invalid XDG_RUNTIME_DIR path");
  } else if ((al_truthy(xdgNe) && (!(xacPathSymlinkHit(xdg) === null)))) {
    return cons(
      null,
      ("Security error: refusing symlinked daemon runtime directory: " + xacPathSymlinkHit(xdg))
    );
  } else {
    const shPfx = (xacShPortableFns() + "chk_pfx() { p=\"$1\"; " + "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " + "while [ \"${#d}\" -gt 1 ]; do case \"$d\" in */) d=\"${d%/}\";; *) break;; esac; done; " + "chk_pfx \"$d\" || exit 1; ");
    const shDef = "PATH=/usr/bin:/bin; d=\"${XDG_RUNTIME_DIR:-/tmp}/alien_daemon_$(id -u)\"";
    const shChk = (
      al_truthy(createP)
        ? (shPfx + "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; [ \"$ow\" = \"$me\" ] || exit 1; else (umask 077 && mkdir -p -- \"$d\") || exit 1; chk_pfx \"$d\" || exit 1; [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; fi; cm_d 0700 \"$d\" || exit 1; [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$(id -u):700\" ] || exit 1; printf %s \"$d\"")
        : (shPfx + "if [ -e \"$d\" ] || [ -L \"$d\" ]; then [ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 1; me=$(id -u); [ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; fi; printf %s \"$d\"")
    );
    const ex = (
      (d === null)
        ? sysExec(["/bin/sh", "-c", (shDef + "; " + shChk)], "")
        : sysExec(
          ["/bin/sh", "-c", ("PATH=/usr/bin:/bin; d=\"$1\"; [ -n \"$d\" ] || exit 1; " + shChk), "_", d],
          ""
        )
    );
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    if (((rc === 0n) && (al_len(out) > 0n))) {
      const cwd = (al_truthy(xacAbsPathP(out)) ? null : xacCurrentDir());
      if ((al_truthy(xacAbsPathP(out)) || al_truthy(cwd))) {
        return cons(true, xacCallerPath(cwd, out));
      } else {
        return cons(null, "could not resolve daemon directory");
      }
    } else {
      return cons(null, "untrusted or inaccessible daemon directory");
    }
  }
}

/** Classify the daemon AF_UNIX socket path as ok, missing, or untrusted based on owner and non-symlink checks. */
/** @caps !exec */
export function xacCheckDaemonSock(ddir: string, sock: string): string {
  const shCmd = ("PATH=/usr/bin:/bin; " + xacShPortableFns() + "if [ -e \"$2\" ] || [ -L \"$2\" ]; then [ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -S \"$2\" ] && [ ! -L \"$2\" ] || exit 2; me=$(id -u); owners=$(st '%u' -- \"$1\" \"$2\" 2>/dev/null) || exit 2; [ \"$owners\" = \"$me\n$me\" ] || exit 2; exit 0; fi; exit 1");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", ddir, sock], "");
  const rc = nth(0n, ex);
  if ((rc === 0n)) {
    return "ok";
  } else if ((rc === 1n)) {
    return "missing";
  } else {
    return "untrusted";
  }
}

/** Resolve the client endpoint without a shell, keeping the managed start/stop path separate. */
// local
/** @caps (!fs-ro !exec !try) */
function xacDaemonClientDir(opts: XacOpts, uid: string): XacResult<string> {
  const explicit = opts.get("daemon-dir");
  const xdg = (al_truthy(explicit) ? null : xacGetenv("XDG_RUNTIME_DIR"));
  const runtime = ((al_truthy(xdg) && (al_len(xdg) > 0n)) ? xdg : null);
  const raw = (
    al_truthy(explicit)
      ? explicit
      : xacPathJoin((al_truthy(runtime) ? runtime : "/tmp"), ("alien_daemon_" + uid))
  );
  if ((al_truthy(explicit) && ((al_len(explicit) === 0n) || al_truthy(xacHasBadPathCtrlP(explicit))))) {
    return cons(null, "invalid --daemon-dir path");
  } else if ((al_truthy(runtime) && al_truthy(xacHasBadPathCtrlP(runtime)))) {
    return cons(null, "invalid XDG_RUNTIME_DIR path");
  } else {
    const xdgLink = (al_truthy(runtime) ? xacPathSymlinkHit(runtime) : null);
    const link = (al_truthy(xdgLink) ? null : xacPathSymlinkHit(raw));
    const cwd = (al_truthy(xacAbsPathP(raw)) ? null : xacCurrentDir());
    if (al_truthy(xdgLink)) {
      return cons(null, ("Security error: refusing symlinked daemon runtime directory: " + xdgLink));
    } else if (al_truthy(link)) {
      return cons(
        null,
        (
          al_truthy(explicit)
            ? ("Security error: refusing symlinked --daemon-dir path: " + link)
            : "untrusted or inaccessible daemon directory"
        )
      );
    } else if ((al_truthy(cwd) || al_truthy(xacAbsPathP(raw)))) {
      return cons(true, xacCallerPath(cwd, xacStripTrailingSlashes(raw)));
    } else {
      return cons(null, "could not resolve daemon directory");
    }
  }
}

/**
 * Fetch ownership, socket mode and the compiler identity in one no-follow stat batch.
 * sys-lstat lacks uid/dev/ino; canonicalize only the compiler, never the endpoint entries.
 */
// local
/** @caps (!fs-ro !exec !try) */
function xacDaemonClientEndpoint(opts: XacOpts, compiler: unknown): XacResult<unknown> {
  const uid = al_or(
    xacProcEuid(),
    () => (() => {
      const r = sysExec(["/usr/bin/id", "-u"], "");
      if ((head(r) === 0n)) {
        return xacTrim(head(tail(r)));
      } else {
        return null;
      }
    })()
  );
  const comp = (al_truthy(compiler) ? xacRealpath(compiler) : null);
  if (((uid === null) || (al_truthy(compiler) && (comp === null)))) {
    return cons(null, "could not determine daemon client identity");
  } else {
    return xacLetOk((dir(xacDaemonClientDir(opts, uid)))(), (() => {
      const sock = xacPathJoin(dir, "alien.sock");
      const paths = (al_truthy(comp) ? [dir, sock, comp] : [dir, sock]);
      const res = sysExec(append(["/usr/bin/stat", "-c", "%u:%f:%d:%i:%s:%Y", "--"], paths), "");
      const out = head(tail(res));
      const nl1 = bytesFindByte(out, 0n, 10n);
      const nl2 = ((nl1 < 0n) ? -1n : bytesFindByte(out, al_wrap((nl1 + 1n)), 10n));
      if (((nl1 < 0n) || (!(al_truthy(stringEqAt(out, 0n, (uid + ":41c0:"))))))) {
        return cons(
          null,
          (
            (xacTryLstat(dir) === null)
              ? "daemon not running"
              : "untrusted or inaccessible daemon directory"
          )
        );
      } else if (((nl2 < 0n) || (!(al_truthy(stringEqAt(out, al_wrap((nl1 + 1n)), (uid + ":c180:"))))))) {
        return cons(
          null,
          (
            (xacTryLstat(sock) === null)
              ? "daemon not running"
              : "untrusted daemon socket ownership or symlink"
          )
        );
      } else if ((!(head(res) === 0n))) {
        return cons(null, "could not fingerprint compiler");
      } else if ((comp === null)) {
        return cons(true, cons(sock, null));
      } else {
        const ownerEnd = bytesFindByte(out, al_wrap((nl2 + 1n)), 58n);
        const modeEnd = ((ownerEnd < 0n) ? -1n : bytesFindByte(out, al_wrap((ownerEnd + 1n)), 58n));
        const end = al_wrap((al_len(out) - 1n));
        if (((ownerEnd >= 0n) &&
          (modeEnd >= 0n) &&
          (al_wrap((modeEnd + 1n)) < end) &&
          (al_at(out, end) === 10n))) {
          return cons(true, cons(sock, al_sub(out, al_wrap((modeEnd + 1n)), end)));
        } else {
          return cons(null, "could not fingerprint compiler");
        }
      }
    })());
  }
}

/** Read a numeric daemon PID only from a regular, non-symlink, user-owned pidfile. */
/** @caps !exec */
export function xacReadTrustedPid(pidfile: string): string {
  const shCmd = ("PATH=/usr/bin:/bin; " + xacShPortableFns() + "[ -f \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u' \"$1\" 2>/dev/null)\" = \"$(id -u)\" ] && cat \"$1\"");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", pidfile], "");
  const rc = nth(0n, ex);
  const raw = xacTrim(nth(1n, ex));
  const pv = xacParseUint(raw);
  if (((rc === 0n) && (!(pv === null)))) {
    return raw;
  } else {
    return "0";
  }
}

/** Invoke the native compiler's one-shot --compile-daemon mode with optional --daemon-input batch stdin. */
/** @caps (!io !fs !exec !try) */
export function xacDoDaemon(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "compile-daemon", e, 1n, t0)), (compiler(xacResolveCompiler(opts, selfDir)))(), (() => {
    const dinPath = opts.get("daemon-input");
    if (((!(dinPath === null)) && (!al_truthy(xacRegularFileP(dinPath))))) {
      return xacErrOpts(opts, "compile-daemon", ("daemon input file not found: " + dinPath), 1n, t0);
    } else {
      const inStr = ((dinPath === null) ? "" : readFile(dinPath));
      const r0 = ["--compile-daemon", compiler];
      const r1 = xacPushOptFlag(r0, "--gc-stats", opts.get("gc-stats"));
      const gcszS = opts.get("gc-size");
      const r2 = (al_truthy(xacPosUintStr(gcszS)) ? xacPushOptKv(r1, "--gc-size", gcszS) : r1);
      const r3 = xacPushOptFlag(r2, "--no-typecheck", opts.get("no-typecheck"));
      const r4 = xacPushOptFlag(r3, "--strict-types", opts.get("strict-types"));
      const cmd = reverse(r4);
      const ex = sysExec(cmd, inStr);
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      const nrc = xacNormRc(rc);
      if (al_truthy(opts.get("json"))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"compile-daemon\",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
          return 0n;
        } else {
          return xacEmitJsonErr("compile-daemon", xacPickErrMsg(out, err, "compile-daemon failed"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
        if (((dinPath === null) && (rc === 0n) && (al_len(out) === 0n))) {
          xacWriteStderr("Note: --compile-daemon invoked with empty stdin; pass --daemon-input <file> for batch requests.\n");
        }
        return nrc;
      }
    }
  })());
}

/** Read the private pipe in chunks, avoiding one syscall per byte of RPC frame. */
// local
/** @caps (!io !fs-ro !try) */
function xacUxRpcReadRequest(pipeP: boolean): unknown {
  if (al_truthy(pipeP)) {
    const r = xaTry(
      (() => {
        return readFile("/proc/self/fd/0");
      })
    );
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      const frame = al_at(r, 1n);
      const n = al_len(frame);
      if (((n > 0n) && (n <= 65536n) && (bytesFindByte(frame, 0n, 10n) === al_wrap((n - 1n))))) {
        return frame;
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return (readLine() + "\n");
  }
}

/**
 * The watchdog covers connect, send and receive together. A full accept queue
 * can block unix-connect even before the bounded read and write operations.
 */
/** @caps (!io !fs-ro !net !try) */
export function xacUxRpcWorker(sock: string, waitMs: bigint, pipeP: boolean): bigint {
  const frame = xacUxRpcReadRequest(pipeP);
  const fd = (al_truthy(frame) ? unixConnect(sock) : null);
  if ((fd === null)) {
    return 2n;
  } else {
    const sent = unixWriteBounded(fd, frame, waitMs);
    const reply = (al_truthy(sent) ? unixReadLineBounded(fd, 262144n, waitMs) : null);
    unixClose(fd);
    if ((reply === null)) {
      return 3n;
    } else {
      print(reply);
      return 0n;
    }
  }
}

/** Keep the watchdog and the running executable, resolving its procfs path without a shell when possible. */
/** @caps (!fs-ro !exec) */
export function xacUxRpc(sock: string, reqStr: string, deadline: string, waitMs: string): XacResult<string> {
  if ((al_truthy(xacHasBadCtrlP(reqStr)) ||
    al_truthy(xacStrContainsP(reqStr, "\n")) ||
    al_truthy(xacStrContainsP(reqStr, "\r")))) {
    return cons(null, "unsafe control character in daemon request");
  } else if ((al_len(reqStr) > 65535n)) {
    return cons(null, "daemon request too large");
  } else {
    const self = sysReadlink("/proc/self");
    const ex = sysExec(
      (
        (al_truthy(self) && al_truthy(xacPosUintStr(self)))
          ? [
            "/usr/bin/timeout",
            "--kill-after=0.1s",
            deadline,
            ("/proc/" + self + "/exe"),
            "--internal-daemon-rpc",
            sock,
            waitMs,
            "pipe"
          ]
          : [
            "/bin/sh",
            "-c",
            "exec /usr/bin/timeout --kill-after=0.1s \"$1\" \"/proc/$PPID/exe\" --internal-daemon-rpc \"$2\" \"$3\"",
            "_",
            deadline,
            sock,
            waitMs
          ]
      ),
      (reqStr + "\n")
    );
    const rc = head(ex);
    if ((rc === 0n)) {
      const out = head(tail(ex));
      return cons(true, al_sub(out, 0n, al_wrap((al_len(out) - 1n))));
    } else if ((rc === 2n)) {
      return cons(null, "daemon not running");
    } else if (((rc === 124n) || (rc === 137n))) {
      return cons(null, "daemon RPC deadline exceeded");
    } else {
      return cons(null, "daemon closed connection or timed out");
    }
  }
}

/** Send a short-timeout (0.5s) daemon control RPC such as (ping), (identity), or (quit). */
/** @caps (!fs-ro !exec) */
export function xacUxRpcControl(sock: string, req: string): XacResult<string> {
  return xacUxRpc(sock, req, "0.5s", "500");
}

/** Fingerprint a compiler binary via stat device/inode/size/mtime to detect stale daemons. */
/** @caps !exec */
export function xacCompilerFingerprint(compiler: string): unknown {
  const ex = sysExec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%Y", "--", compiler], "");
  const fingerprint = xacTrim(head(tail(ex)));
  if (((head(ex) === 0n) && (al_len(fingerprint) > 0n))) {
    return fingerprint;
  } else {
    return null;
  }
}

/** Compare an identity RPC reply with the selected compiler fingerprint. */
export function xacDaemonIdentityMatchesP(reply: XacResult<string>, fingerprint: string): boolean {
  return (al_truthy(head(reply)) ? al_equal(tail(reply), ("PONG " + fingerprint)) : null);
}

/** Confirm the selected compiler fingerprint before sending a build request. */
/** @caps (!fs-ro !exec) */
export function xacDaemonMatchesP(sock: string, fingerprint: string): boolean {
  return xacDaemonIdentityMatchesP(xacUxRpcControl(sock, "(identity)"), fingerprint);
}

/** Poll briefly until a newly spawned compile daemon binds, listens, and reports the expected compiler identity. */
/** @caps (!fs-ro !exec) */
export function xacWaitDaemonLoop(ddir: string, sock: string, fingerprint: string, tries: bigint): boolean {
  const st = xacCheckDaemonSock(ddir, sock);
  if (al_equal(st, "ok")) {
    return al_or(
      xacDaemonMatchesP(sock, fingerprint),
      () => (() => {
        sysExec(["/bin/sleep", "0.02"], "");
        return xacDaemonMatchesP(sock, fingerprint);
      })()
    );
  } else if ((al_equal(st, "untrusted") || (tries <= 0n))) {
    return null;
  } else {
    sysExec(["/bin/sleep", "0.02"], "");
    return xacWaitDaemonLoop(ddir, sock, fingerprint, al_wrap((tries - 1n)));
  }
}

/** Print the --daemon-start success summary in either JSON or human-readable format. */
/** @caps !io */
export function xacEmitDaemonStartOk(opts: XacOpts, pidVal: string, sock: string, ddir: string, t0: bigint): bigint {
  const ms = xacFormatMs((sysTimeNs() - t0));
  if (al_truthy(opts.get("json"))) {
    print(
      bytesConcat(
        [
          "{\"ok\":true,\"stage\":\"daemon-start\",\"pid\":",
          pidVal,
          ",\"sock\":",
          xacJsonStr(sock),
          ",\"dir\":",
          xacJsonStr(ddir),
          ",\"ms\":",
          ms,
          "}"
        ]
      )
    );
  } else {
    print(("Daemon started (pid=" + pidVal + ", sock=" + sock + ", dir=" + ddir + ") in " + ms + " ms"));
  }
  return 0n;
}

/** Acquire an atomic mkdir lock directory for daemon start/stop, reaping locks stale for >= 10 seconds. */
/** @caps !exec */
export function xacAcquireStartLock(lockdir: string, tries: bigint): boolean {
  const ex = sysExec(["/bin/mkdir", lockdir], "");
  const rc = nth(0n, ex);
  if ((rc === 0n)) {
    return true;
  } else if ((tries <= 0n)) {
    const shStale = ("PATH=/usr/bin:/bin; " + xacShPortableFns() + "if [ -d \"$1\" ] && [ ! -L \"$1\" ]; then mt=$(st '%Y' \"$1\" 2>/dev/null || echo 0); now=$(date +%s 2>/dev/null || echo 0); if [ \"$((now - mt))\" -ge 10 ]; then rmdir \"$1\" 2>/dev/null || true; fi; fi; mkdir \"$1\" 2>/dev/null");
    const ex2 = sysExec(["/bin/sh", "-c", shStale, "_", lockdir], "");
    return al_bool((nth(0n, ex2) === 0n));
  } else {
    const _ = sysExec(["/bin/sleep", "0.02"], "");
    return xacAcquireStartLock(lockdir, al_wrap((tries - 1n)));
  }
}

/** Release the daemon start/stop mkdir lock directory. */
/** @caps !exec */
export function xacReleaseStartLock(lockdir: string): unknown {
  const _ = sysExec(["/bin/rmdir", lockdir], "");
  return null;
}

/** Compiler entry `--daemon-start` launches: the warm AIR x86-64 compile daemon. */
export function xacDaemonEntry(): string {
  return "xa-unix-daemon-serve-air";
}

/** Start the compile daemon (`xac-daemon-entry`) detached in the background, record its PID, and await identity readiness. */
/** @caps (!fs !exec) */
export function xacLaunchDaemon(ddir: string, sock: string, pidfile: string, compiler: string, fingerprint: string): XacResult<unknown> {
  const shCmd = "\"$1\" --call \"$4\" --arg \"$2\" </dev/null >/dev/null 2>&1 & pid=$!; /bin/rm -f -- \"$3\" && printf '%s\\n' \"$pid\" > \"$3\"";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", compiler, sock, pidfile, xacDaemonEntry()], "");
  if ((!(head(ex) === 0n))) {
    return cons(null, xacPickErrMsg(head(tail(ex)), nth(2n, ex), "failed to launch compile daemon"));
  } else if (al_truthy(xacWaitDaemonLoop(ddir, sock, fingerprint, 40n))) {
    return cons(true, null);
  } else {
    return cons(null, "compile daemon failed to report its compiler identity");
  }
}

/** The start lock serializes CLI writers. Recheck the socket inode before unlinking it. */
/** @caps !exec */
export function xacDaemonSocketId(sock: string): unknown {
  const r = sysExec(
    [
      "/bin/sh",
      "-c",
      ("PATH=/usr/bin:/bin; " + xacShPortableFns() + "st '%d:%i:%u:%f' -- \"$1\""),
      "_",
      sock
    ],
    ""
  );
  if ((head(r) === 0n)) {
    return head(tail(r));
  } else {
    return null;
  }
}

/**
 * A failed unix-connect conflates several errors. Also require the trusted inode to have no
 * bound socket in the kernel table (including a daemon that has bound but not called listen).
 */
/** @caps !exec */
export function xacReapStaleDaemonSock(sock: string, socketId: string): boolean {
  const cmd = ("set -eu; PATH=/usr/bin:/bin; " + xacShPortableFns() + "[ -S \"$1\" ] && [ ! -L \"$1\" ] && [ -w \"$1\" ] || exit 1; " + "[ \"$(st '%u' -- \"$1\")\" = \"$(id -u)\" ] || exit 1; " + "paths=$(awk 'NR>1 && index($0,\"alien.sock\") && NF>=8 {for(i=0;i<7;i++) sub(/^[^[:space:]]+[[:space:]]+/,\"\"); print}' /proc/net/unix) || exit 1; " + "while IFS= read -r p; do case \"$p\" in " + "/*) if [ \"$p\" = \"$1\" ] || [ \"$p\" -ef \"$1\" ]; then exit 1; fi ;; " + "alien.sock|*/alien.sock) exit 1 ;; esac; done <<EOF\n$paths\nEOF\n" + "[ \"$(st '%d:%i:%u:%f' -- \"$1\")\" = \"$2\" ] && [ ! -L \"$1\" ] && [ -S \"$1\" ] && rm -- \"$1\"");
  const ex = sysExec(["/bin/sh", "-c", cmd, "_", sock, xacTrim(socketId)], "");
  return al_bool((head(ex) === 0n));
}

/** Under the start lock, reuse a matching daemon or replace only a confirmed stale socket. */
/** @caps (!fs !exec) */
export function xacDaemonStartLocked(ddir: string, sock: string, pidfile: string, compiler: string, fingerprint: string): XacResult<unknown> {
  const sockSt = xacCheckDaemonSock(ddir, sock);
  if (al_equal(sockSt, "untrusted")) {
    return cons(null, "untrusted daemon socket ownership or symlink");
  } else if (al_equal(sockSt, "missing")) {
    return xacLaunchDaemon(ddir, sock, pidfile, compiler, fingerprint);
  } else {
    const socketId = xacDaemonSocketId(sock);
    const reply = xacUxRpcControl(sock, "(identity)");
    if (al_truthy(xacDaemonIdentityMatchesP(reply, fingerprint))) {
      return cons(true, null);
    } else if (((head(reply) === null) &&
      al_equal(tail(reply), "daemon not running") &&
      al_truthy(socketId) &&
      al_truthy(xacReapStaleDaemonSock(sock, socketId)))) {
      return xacLaunchDaemon(ddir, sock, pidfile, compiler, fingerprint);
    } else {
      return cons(null, "daemon identity mismatch or daemon unresponsive (use --daemon-stop before retrying)");
    }
  }
}

/** Handle --daemon-start: validate AF_UNIX sun_path length, acquire start lock, launch daemon, and report status. */
/** @caps (!io !fs !exec !try) */
export function xacDoDaemonStart(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "daemon-start", e, 1n, t0)), (compiler(xacResolveCompiler(opts, selfDir)))(ddir(xacResolveDaemonDir(opts, true))), (() => {
    const fingerprint = xacCompilerFingerprint(compiler);
    const sock = xacPathJoin(ddir, "alien.sock");
    const pidfile = xacPathJoin(ddir, "daemon.pid");
    const lockdir = xacPathJoin(ddir, "start.lock");
    if ((al_len(sock) > 107n)) {
      return xacErrOpts(opts, "daemon-start", ("daemon socket path is " + al_str(al_len(sock)) + " bytes, over the 107-byte AF_UNIX sun_path limit: " + sock + " -- pass a shorter --daemon-dir or a shorter XDG_RUNTIME_DIR"), 1n, t0);
    } else if ((fingerprint === null)) {
      return xacErrOpts(opts, "daemon-start", "could not fingerprint compiler", 1n, t0);
    } else if ((!(al_truthy(xacAcquireStartLock(lockdir, 100n))))) {
      return xacErrOpts(opts, "daemon-start", "timeout waiting for daemon start lock", 1n, t0);
    } else {
      const res = xacDaemonStartLocked(ddir, sock, pidfile, compiler, fingerprint);
      xacReleaseStartLock(lockdir);
      if (al_truthy(head(res))) {
        return xacEmitDaemonStartOk(opts, xacReadTrustedPid(pidfile), sock, ddir, t0);
      } else {
        return xacErrOpts(opts, "daemon-start", tail(res), 1n, t0);
      }
    }
  })());
}

/** Confirm /proc/<pid>/cmdline is the managed daemon on this socket before waiting for exit or sending SIGTERM. */
/** @caps !exec */
export function xacStopManagedDaemon(pidStr: string, sock: string): boolean {
  const pid = xacParseUint(pidStr);
  return (
    al_truthy(pid)
      ? (
        (pid > 1n)
          ? (() => {
            const shCmd = ("PATH=/usr/bin:/bin; " + "is_daemon() { ALIEN_DAEMON_SOCKET=\"$2\" awk 'BEGIN {RS=\"\\0\"} " + "NR==2 {a=$0} NR==3 {b=$0} NR==4 {c=$0} NR==5 {d=$0} " + "END {exit !(NR==5 && a==\"--call\" && b==\"xa-unix-daemon-serve-air\" && c==\"--arg\" && d==ENVIRON[\"ALIEN_DAEMON_SOCKET\"])}' \"/proc/$1/cmdline\" 2>/dev/null; }; " + "wait_daemon() { i=0; while is_daemon \"$1\" \"$2\"; do " + "[ \"$i\" -lt 15 ] || return 1; sleep 0.02; i=$((i+1)); done; }; " + "is_daemon \"$1\" \"$2\" || exit 1; " + "wait_daemon \"$1\" \"$2\" || { is_daemon \"$1\" \"$2\" && kill \"$1\" 2>/dev/null; wait_daemon \"$1\" \"$2\"; }");
            const ex = sysExec(["/bin/sh", "-c", shCmd, "_", pidStr, sock], "");
            return al_bool((head(ex) === 0n));
          })()
          : null
      )
      : null
  );
}

/** Under the start lock, send (quit), stop any managed daemon process, and unlink pidfile and socket. */
/** @caps (!fs !exec) */
export function xacDaemonStopLocked(ddir: string, sock: string, pidfile: string): XacResult<unknown> {
  const sockSt = xacCheckDaemonSock(ddir, sock);
  if (al_equal(sockSt, "untrusted")) {
    return cons(null, "untrusted daemon socket ownership or symlink");
  } else {
    const pid = xacReadTrustedPid(pidfile);
    const reply = (al_equal(sockSt, "ok") ? xacUxRpcControl(sock, "(quit)") : null);
    const managedStopped = xacStopManagedDaemon(pid, sock);
    if ((al_truthy(managedStopped) ||
      al_equal(xacCheckDaemonSock(ddir, sock), "missing") ||
      (al_truthy(reply) && (head(reply) === null) && al_equal(tail(reply), "daemon not running")))) {
      sysUnlink(pidfile);
      sysUnlink(sock);
      return cons(true, null);
    } else {
      return cons(null, "daemon did not stop before the RPC deadline");
    }
  }
}

/** Handle --daemon-stop: lock the daemon directory, shut down the managed daemon cleanly, and report result. */
/** @caps (!io !fs !exec !try) */
export function xacDoDaemonStop(opts: XacOpts, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "daemon-stop", e, 1n, t0)), (ddir(xacResolveDaemonDir(opts, null)))(), (() => {
    const sock = xacPathJoin(ddir, "alien.sock");
    const pidfile = xacPathJoin(ddir, "daemon.pid");
    const lockdir = xacPathJoin(ddir, "start.lock");
    const locked = (al_truthy(xacTryStat(ddir)) ? xacAcquireStartLock(lockdir, 100n) : null);
    const res = (al_truthy(locked) ? xacDaemonStopLocked(ddir, sock, pidfile) : ((xacTryStat(ddir) === null) ? cons(true, null) : cons(null, "timeout waiting for daemon start lock")));
    const ms = xacFormatMs((sysTimeNs() - t0));
    if (al_truthy(locked)) {
      xacReleaseStartLock(lockdir);
    }
    if ((head(res) === null)) {
      return xacErrOpts(opts, "daemon-stop", tail(res), 1n, t0);
    } else {
      if (al_truthy(opts.get("json"))) {
        print(bytesConcat(["{\"ok\":true,\"stage\":\"daemon-stop\",\"dir\":", xacJsonStr(ddir), ",\"ms\":", ms, "}"]));
      } else {
        print(("Daemon stopped (dir=" + ddir + ") in " + ms + " ms"));
      }
      return 0n;
    }
  })());
}

/** Handle --daemon-status: verify socket ownership, probe (ping), and report running/stopped status. */
/** @caps (!io !fs !net !exec !try) */
export function xacDoDaemonStatus(opts: XacOpts, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "daemon-status", e, 1n, t0)), (ddir(xacResolveDaemonDir(opts, null)))(), (() => {
    const sock = xacPathJoin(ddir, "alien.sock");
    const sockSt = xacCheckDaemonSock(ddir, sock);
    if (al_equal(sockSt, "untrusted")) {
      return xacErrOpts(opts, "daemon-status", "untrusted daemon socket ownership or symlink", 1n, t0);
    } else {
      const r = (al_equal(sockSt, "ok") ? xacUxRpcControl(sock, "(ping)") : cons(null, "missing"));
      const running = (al_truthy(head(r)) ? al_equal(tail(r), "PONG") : null);
      if (al_truthy(opts.get("json"))) {
        print(
          bytesConcat(
            [
              "{\"ok\":true,\"stage\":\"daemon-status\",\"running\":",
              (al_truthy(running) ? "true" : "false"),
              ",\"sock\":",
              xacJsonStr(sock),
              ",\"dir\":",
              xacJsonStr(ddir),
              "}"
            ]
          )
        );
      } else if (al_truthy(running)) {
        print(("Daemon running (sock=" + sock + ", dir=" + ddir + ")"));
      } else {
        print(("Daemon stopped (dir=" + ddir + ")"));
      }
      return 0n;
    }
  })());
}

/** True when .gitattributes exists via lstat but is a symlink or not a regular file. */
/** @caps (!fs-ro !try) */
export function xacGitattributesUnsafeP(): boolean {
  const st = xacTryLstat(".gitattributes");
  return (al_bool((!(st === null))) && al_bool((!((nth(2n, st) & 61440n) === 32768n))));
}

/**
 * The new content is built in a fresh O_EXCL temp file (mktemp) in the same directory and
 * rename(2)d over .gitattributes, so a symlink/hardlink swapped in at .gitattributes is
 * replaced, never written through.  Preserves the original mode; refuses a read-only file.
 * Returns the sys-exec result (rc out err); rc 0 = success.
 */
/** @caps !exec */
export function xacEnsureGitattributes(attrLine: string): readonly unknown[] {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      ("PATH=/usr/bin:/bin; " + xacShPortableFns() + "if [ -L .gitattributes ]; then exit 1; fi; if [ -e .gitattributes ] && grep -qxF -- \"$1\" .gitattributes 2>/dev/null; then exit 0; fi; if [ -e .gitattributes ] && [ ! -w .gitattributes ]; then echo \".gitattributes is not writable\" >&2; exit 1; fi; t=$(mktemp ./.gitattributes.XXXXXX) || exit 1; if [ -f .gitattributes ]; then cat .gitattributes > \"$t\" || { rm -f \"$t\"; exit 1; }; if [ -s \"$t\" ] && [ \"$(tail -c 1 \"$t\" | od -An -tx1 | tr -d ' ')\" != 0a ]; then printf '\\n' >> \"$t\"; fi; fi; printf '%s\\n' \"$1\" >> \"$t\" && { if [ -f .gitattributes ]; then cp_mode .gitattributes \"$t\"; else chmod -- 644 \"$t\"; fi; } && mv_t \"$t\" .gitattributes || { rm -f \"$t\"; exit 1; }"),
      "_",
      attrLine
    ],
    ""
  );
  return ex;
}

/** Check whether the current working directory is inside a Git work tree. */
/** @caps !exec */
export function xacInGitWorkTreeP(): boolean {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; [ \"$(git rev-parse --is-inside-work-tree 2>/dev/null)\" = true ]"
    ],
    ""
  );
  return al_bool((nth(0n, ex) === 0n));
}

/** Handle --setup-git-diff: configure diff.alien.textconv with a canonical render path and safely update .gitattributes. */
/** @caps (!io !fs !exec !try) */
export function xacDoSetupGitDiff(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "setup-git-diff", e, 1n, t0)), (renderBin0(xacResolveRenderBin(opts, selfDir)))(), (() => {
    const renderBin = xacRealpath(renderBin0);
    const lang = opts.get("setup-git-diff");
    const textconv = (xacShQuote(renderBin) + " --lang " + xacShQuote(lang) + " --file");
    const attrLine = "*.aln diff=alien";
    const dry = al_bool((!(opts.get("dry-run") === null)));
    if (((renderBin === null) || (!al_truthy(xacAbsPathP(renderBin))))) {
      return xacErrOpts(opts, "setup-git-diff", ("refusing to store a non-absolute render path in git config: " + renderBin0), 1n, t0);
    } else if (al_truthy(xacGitattributesUnsafeP())) {
      return xacErrOpts(opts, "setup-git-diff", ".gitattributes is a symlink or not a regular file; refusing to modify it", 1n, t0);
    } else if (((!al_truthy(dry)) && (!al_truthy(xacInGitWorkTreeP())))) {
      return xacErrOpts(opts, "setup-git-diff", "not inside a git work tree (run --setup-git-diff from within a git repository); nothing was written", 1n, t0);
    } else if (al_truthy(dry)) {
      const ms = xacFormatMs((sysTimeNs() - t0));
      if (al_truthy(opts.get("json"))) {
        print(
          bytesConcat(
            [
              "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":true,\"lang\":",
              xacJsonStr(lang),
              ",\"config_key\":\"diff.alien.textconv\"",
              ",\"textconv\":",
              xacJsonStr(textconv),
              ",\"attr\":",
              xacJsonStr(attrLine),
              ",\"ms\":",
              ms,
              "}"
            ]
          )
        );
      } else {
        print(("Would run: git config diff.alien.textconv \"" + textconv + "\""));
        print(("Would ensure .gitattributes contains: " + attrLine));
      }
      return 0n;
    } else {
      const ga = xacEnsureGitattributes(attrLine);
      if ((!(nth(0n, ga) === 0n))) {
        return xacErrOpts(opts, "setup-git-diff", xacPickErrMsg(nth(1n, ga), nth(2n, ga), "failed to update .gitattributes"), 1n, t0);
      } else {
        const ex = sysExec(["git", "config", "diff.alien.textconv", textconv], "");
        const rc = nth(0n, ex);
        const out = nth(1n, ex);
        const err = nth(2n, ex);
        if ((!(rc === 0n))) {
          return xacErrOpts(opts, "setup-git-diff", xacPickErrMsg(out, err, "git config diff.alien.textconv failed"), xacNormRc(rc), t0);
        } else {
          const ms = xacFormatMs((sysTimeNs() - t0));
          if (al_truthy(opts.get("json"))) {
            print(
              bytesConcat(
                [
                  "{\"ok\":true,\"stage\":\"setup-git-diff\",\"dry_run\":false,\"lang\":",
                  xacJsonStr(lang),
                  ",\"config_key\":\"diff.alien.textconv\"",
                  ",\"textconv\":",
                  xacJsonStr(textconv),
                  ",\"attr\":",
                  xacJsonStr(attrLine),
                  ",\"ms\":",
                  ms,
                  "}"
                ]
              )
            );
          } else {
            print(("Configured git diff.alien.textconv -> " + textconv));
            print(("Ensured .gitattributes contains: " + attrLine));
          }
          return 0n;
        }
      }
    }
  })());
}

/** Reject --caps and --check-contracts when invoked in a mode that does not enforce them. */
export function xacUnsupportedSecFlagsErr(opts: XacOpts, mode: string): unknown {
  if ((!(opts.get("caps") === null))) {
    return (mode + " does not support --caps");
  } else if (al_truthy(opts.get("check-contracts"))) {
    return (mode + " does not support --check-contracts");
  } else {
    return null;
  }
}

/**
 * Reject compiler flags (--caps, --check-contracts, --no-typecheck, -O2, --shake, --profile, --trace) unsupported by
 * XAO linker mode (AIR XAO7 objects for x86-64 or aarch64-linux).
 */
export function xacUnsupportedXaoFlagsErr(opts: XacOpts, mode: string): unknown {
  const secErr = xacUnsupportedSecFlagsErr(opts, mode);
  if ((!(secErr === null))) {
    return secErr;
  } else if (al_truthy(opts.get("no-typecheck"))) {
    return (mode + " does not support --no-typecheck");
  } else if (al_truthy(opts.get("strict-types"))) {
    return (mode + " does not support --strict-types");
  } else if (al_truthy(opts.get("o2"))) {
    return (mode + " does not support -O2");
  } else if (al_truthy(opts.get("shake"))) {
    return (mode + " does not support --shake");
  } else if (al_truthy(opts.get("profile"))) {
    return (mode + " does not support --profile / --profile-json");
  } else if ((!(opts.get("trace") === null))) {
    return (mode + " does not support --trace");
  } else {
    return null;
  }
}

/** Build the Alien expression that unpacks validated --args and appends optional --file-arg/--aln-file-arg values. */
export function xacSjitArgsExpr(fargSnap: unknown, hasLfarg: boolean): string {
  const e0 = "(if (and (pairp raw-args) (null (cdr raw-args)) (let ((a0 (car raw-args))) (or (null a0) (and (pairp a0) (xac-proper-list-p a0))))) (car raw-args) (error \"invalid --args: expected single proper list\"))";
  const e1 = (
    (fargSnap === null)
      ? e0
      : ("(append " + e0 + " (list (read-file " + xacLispStr(fargSnap) + ")))")
  );
  const e2 = ((hasLfarg === null) ? e1 : ("(append " + e1 + " (list lfval))"));
  return e2;
}

/** Generate the temporary Alien driver module invoking xa-jit-sandbox or xa-jit-sandbox-isolated (Tier-2 seccomp). */
export function xacSjitDriverSrc(fargSnap: unknown, hasLfarg: boolean, fnName: string, capsStr: string, maxBytes: string, maxSteps: string, timeoutMs: string, safeJit: boolean): string {
  const argsExpr = xacSjitArgsExpr(fargSnap, hasLfarg);
  const hdr = ((al_truthy(safeJit) && al_truthy(hasLfarg)) ? "(xac-safe-jit-run b c r)" : (al_truthy(safeJit) ? "(xac-safe-jit-run b r)" : (al_truthy(hasLfarg) ? "(xac-safe-jit-run a b c r)" : "(xac-safe-jit-run a b r)")));
  const progParam = (al_truthy(safeJit) ? "(src-str str)" : "(forms (list a))");
  const params = (
    al_truthy(hasLfarg)
      ? ("(" + progParam + " (raw-args (list (list b))) (lfval (list c)))")
      : ("(" + progParam + " (raw-args (list (list b))))")
  );
  const capsAnn = ((fargSnap === null) ? "!jit" : "(!jit !fs-ro)");
  const sbCall = (
    al_truthy(safeJit)
      ? ("(xa-jit-sandbox-isolated src-str " + xacLispStr(fnName) + " args \"none\" " + maxBytes + " " + maxSteps + " " + timeoutMs + ")")
      : ("(xa-jit-sandbox forms " + xacLispStr(fnName) + " args " + xacLispStr(capsStr) + " " + maxBytes + " " + maxSteps + ")")
  );
  return bytesConcat(
    [
      "(def (xac-proper-list-p a) ((xs (list a))) -> bool\n",
      "  (if (null xs) t (let ((tl (cdr xs))) (if (null tl) t (if (pairp tl) (xac-proper-list-p tl) nil)))))\n",
      "(def ",
      hdr,
      " ",
      params,
      " -> r ",
      capsAnn,
      "\n",
      "  (let* ((args ",
      argsExpr,
      ")\n",
      "         (res ",
      sbCall,
      "))\n",
      "    (if (and (vecp res) (fx>= (len res) 2) (eq (at res 0) 'ok))\n",
      "      (at res 1)\n",
      "      (let ((emsg (if (and (vecp res) (fx>= (len res) 2)) (at res 1) \"sandbox execution failed\")))\n",
      "        (error (if (stringp emsg) emsg (format-sexp emsg)))))))\n"
    ]
  );
}

/** Report whether the host kernel runs natively on AArch64 (`uname -m` is aarch64 or arm64). */
/** @caps !exec */
export function xacJitHostA64P(): boolean {
  const ex = sysExec(["uname", "-m"], "");
  const m = ((nth(0n, ex) === 0n) ? xacTrim(nth(1n, ex)) : "");
  return (al_equal(m, "aarch64") || al_equal(m, "arm64"));
}

/** Report whether the host OS kernel is Darwin (`uname -s` is Darwin). */
/** @caps !exec */
export function xacHostDarwinP(): boolean {
  const ex = sysExec(["uname", "-s"], "");
  const s = ((nth(0n, ex) === 0n) ? xacTrim(nth(1n, ex)) : "");
  return al_equal(s, "Darwin");
}

/**
 * Report whether this CLI runs on a macOS Apple Silicon host: a zero-fork stat of the macOS SystemVersion.plist
 * gates the `uname -sm` check, so a Linux host only pays one failed stat and never forks.
 */
/** @caps (!fs-ro !exec !try) */
export function xacHostMacosArm64P(): boolean {
  return (
    al_truthy(xacRegularFileP("/System/Library/CoreServices/SystemVersion.plist"))
      ? (() => {
        const ex = sysExec(["uname", "-sm"], "");
        return (al_bool((nth(0n, ex) === 0n)) && al_equal(xacTrim(nth(1n, ex)), "Darwin arm64"));
      })()
      : null
  );
}

/**
 * True when opts describe a source build (a --file/--aln-manifest input with no non-compile mode such as --fmt,
 * --lean, --verify, --emit-air or --jit-aln), the only invocations whose default target follows the host.
 */
// local
function xacSourceBuildP(opts: XacOpts): boolean {
  return (
    (al_bool((!(opts.get("file") === null))) || al_bool((!(opts.get("manifest") === null)))) &&
    (al_bool((opts.get("help") === null)) && al_bool((xacActiveNonCompileFlag(opts) === null)))
  );
}

/**
 * Native macOS Apple Silicon host defaults: a source build without --target targets aarch64-apple-darwin, and an
 * aarch64-apple-darwin build links through host clang: --bin/--out-elf <path> becomes --link-exe <path>, and a build
 * without any output flag links a private temporary executable (`darwin-tmp-link`; run under --run or --acr, then
 * removed). Linux hosts and explicit non-Darwin targets keep their options unchanged.
 */
/** @caps (!fs-ro !exec !try) */
export function xacHostDarwinOpts(opts: XacOpts): XacOpts {
  const tgt = opts.get("target");
  if (((!al_truthy(xacSourceBuildP(opts))) ||
    (!((tgt === null) || al_equal(tgt, "aarch64-apple-darwin"))) ||
    (!al_truthy(xacHostMacosArm64P())))) {
    return opts;
  } else {
    const o1 = ((tgt === null) ? mapPut(opts, "target", "aarch64-apple-darwin") : opts);
    if (al_truthy(o1.get("lib"))) {
      return o1;
    } else if (((!(o1.get("bin") === null)) && (xacOutputModeCount(o1) === 1n))) {
      return mapPut(mapDel(o1, "bin"), "link-exe", o1.get("bin"));
    } else if ((xacOutputModeCount(o1) === 0n)) {
      return mapPut(o1, "darwin-tmp-link", true);
    } else {
      return o1;
    }
  }
}

/** Apply `xac-host-darwin-opts` to a successful option parse, passing parse errors through unchanged. */
/** @caps (!fs-ro !exec !try) */
export function xacHostDarwinResult(r: XacResult<unknown>): XacResult<unknown> {
  if (al_truthy(head(r))) {
    return cons(true, xacHostDarwinOpts(tail(r)));
  } else {
    return r;
  }
}

/**
 * Validate a PATH-discovered helper before exec: absolute, regular, executable and free of control characters, then
 * `chk_hit`: neither it nor its directory is world-writable, every ancestor of the path and of its readlink -f target
 * passes `anc_ok`, and entries under $HOME are owned by the current user.
 */
/** @caps (!fs-ro !exec !try) */
export function xacJitSafeExecP(path: unknown): boolean {
  if (((!stringp(path)) ||
    (!al_truthy(xacAbsPathP(path))) ||
    (!al_truthy(xacRegularFileP(path))) ||
    (!al_truthy(xacExecutableP(path))) ||
    al_truthy(xacHasBadPathCtrlP(path)))) {
    return null;
  } else {
    return al_bool((nth(0n, sysExec(["/bin/sh", "-c", (xacShTrustFns() + "; chk_hit \"$1\""), "_", path], "")) === 0n));
  }
}

/**
 * Locate one qemu binary: a system bin dir or verified ~/.local/bin first, else the first vetted absolute-$PATH hit
 * (`path_hit`) that also passes `xac-jit-safe-exec-p`; nil when absent or unsafe.
 */
/** @caps (!fs-ro !exec !try) */
export function xacJitFindQemuOne(name: string): unknown {
  const q1 = xacResolveExtBin(name);
  if ((al_truthy(xacAbsPathP(q1)) && al_truthy(xacRegularFileP(q1)) && al_truthy(xacExecutableP(q1)))) {
    return q1;
  } else {
    const ex = sysExec(["/bin/sh", "-c", (xacShTrustFns() + "; path_hit \"$1\""), "_", name], "");
    const q2 = ((nth(0n, ex) === 0n) ? nth(1n, ex) : null);
    if (al_truthy(xacJitSafeExecP(q2))) {
      return q2;
    } else {
      return null;
    }
  }
}

/** Locate qemu-aarch64 (or qemu-aarch64-static) used to run AArch64 compiler binaries on non-AArch64 hosts. */
/** @caps (!fs-ro !exec !try) */
export function xacJitFindQemu(): unknown {
  const q1 = xacJitFindQemuOne("qemu-aarch64");
  if ((!(q1 === null))) {
    return q1;
  } else {
    return xacJitFindQemuOne("qemu-aarch64-static");
  }
}

/** Read a little-endian u16 at `off` of a raw byte string. */
export function xacJitU16At(raw: unknown, off: bigint): bigint {
  return (al_at(raw, off) | al_wrap((al_at(raw, al_wrap((off + 1n))) << 8n)));
}

/** Read a little-endian u64 at `off`, returning -1 for values >= 2^60 (never valid ELF offsets or sizes here). */
export function xacJitU64At(raw: unknown, off: bigint): bigint {
  const lo = bytesU32At(raw, off);
  const hi = bytesU32At(raw, al_wrap((off + 4n)));
  if ((hi < 268435456n)) {
    return al_wrap((lo + al_wrap((hi << 32n))));
  } else {
    return -1n;
  }
}

/** Round a note field size up to the ELF 4-byte note alignment. */
export function xacJitAlign4(n: bigint): bigint {
  const r = (n & 3n);
  if ((r === 0n)) {
    return n;
  } else {
    return al_wrap((n + al_wrap((4n - r))));
  }
}

/**
 * Collect `(file-start . file-end)` ranges of non-empty PT_LOAD segments, or 'invalid when any PT_LOAD lies
 * outside the file or has memsz < filesz.
 */
export function xacJitCollectLoads(raw: unknown, flen: bigint, phoff: bigint, i: bigint, phnum: bigint, acc: unknown): unknown {
  if ((i >= phnum)) {
    return acc;
  } else {
    const ph = al_wrap((phoff + al_wrap((i * 56n))));
    const pty = bytesU32At(raw, ph);
    if ((pty === 1n)) {
      const poff = xacJitU64At(raw, al_wrap((ph + 8n)));
      const pfsz = xacJitU64At(raw, al_wrap((ph + 32n)));
      const pmsz = xacJitU64At(raw, al_wrap((ph + 40n)));
      if (((poff < 0n) ||
        (pfsz < 0n) ||
        (pmsz < pfsz) ||
        (poff > flen) ||
        (pfsz > al_wrap((flen - poff))))) {
        return sym("invalid");
      } else {
        return xacJitCollectLoads(raw, flen, phoff, al_wrap((i + 1n)), phnum, ((pfsz > 0n) ? cons(cons(poff, al_wrap((poff + pfsz))), acc) : acc));
      }
    } else {
      return xacJitCollectLoads(raw, flen, phoff, al_wrap((i + 1n)), phnum, acc);
    }
  }
}

/** True iff the file range [lo, hi) lies entirely inside one collected PT_LOAD range. */
export function xacJitInLoadsP(lo: bigint, hi: bigint, loads: unknown): boolean {
  if ((loads === null)) {
    return null;
  } else if (((lo >= head(head(loads))) && (hi <= tail(head(loads))))) {
    return true;
  } else {
    return xacJitInLoadsP(lo, hi, tail(loads));
  }
}

/**
 * Walk the ELF notes in [pos, end) for the `ALIEN_AIR_1` JIT capability note (type 0x41495201) whose descriptor
 * matches the ELF machine: 'm4b-x64-jit (EM_X86_64) or 'a64-air-jit (EM_AARCH64); nil if none is present.
 */
export function xacJitScanNoteEntries(raw: unknown, pos: bigint, end: bigint, emach: bigint): unknown {
  if ((al_wrap((pos + 12n)) > end)) {
    return null;
  } else {
    const nsz = bytesU32At(raw, pos);
    const dsz = bytesU32At(raw, al_wrap((pos + 4n)));
    const nty = bytesU32At(raw, al_wrap((pos + 8n)));
    if (((nsz > 1024n) || (dsz > 4096n))) {
      return null;
    } else {
      const npad = xacJitAlign4(nsz);
      const dpad = xacJitAlign4(dsz);
      const nxt = al_wrap((al_wrap((pos + 12n)) + al_wrap((npad + dpad))));
      if (((nxt <= pos) || (nxt > end))) {
        return null;
      } else if (((nty === 1095324161n) &&
        (nsz === 12n) &&
        (dsz === 16n) &&
        al_equal(al_sub(raw, al_wrap((pos + 12n)), al_wrap((pos + 24n))), ("ALIEN_" + "AIR_1" + bytesByte(0n))))) {
        const desc = al_sub(raw, al_wrap((pos + 24n)), al_wrap((pos + 40n)));
        if (((emach === 62n) && al_equal(desc, ("M4B_X64_" + "JIT_V01" + bytesByte(0n))))) {
          return sym("m4b-x64-jit");
        } else if (((emach === 183n) && al_equal(desc, ("A64_AIR_" + "JIT_V01" + bytesByte(0n))))) {
          return sym("a64-air-jit");
        } else {
          return xacJitScanNoteEntries(raw, nxt, end, emach);
        }
      } else {
        return xacJitScanNoteEntries(raw, nxt, end, emach);
      }
    }
  }
}

/** Scan every PT_NOTE program header lying inside a PT_LOAD segment for the AIR JIT capability note. */
export function xacJitScanNotePhdrs(raw: unknown, flen: bigint, phoff: bigint, i: bigint, phnum: bigint, loads: unknown, emach: bigint): unknown {
  if ((i >= phnum)) {
    return null;
  } else {
    const ph = al_wrap((phoff + al_wrap((i * 56n))));
    const pty = bytesU32At(raw, ph);
    if ((pty === 4n)) {
      const poff = xacJitU64At(raw, al_wrap((ph + 8n)));
      const pfsz = xacJitU64At(raw, al_wrap((ph + 32n)));
      const pmsz = xacJitU64At(raw, al_wrap((ph + 40n)));
      const hit = (
        ((poff >= 64n) &&
          (pfsz >= 12n) &&
          (pfsz <= 65536n) &&
          (pmsz >= pfsz) &&
          (poff <= flen) &&
          (pfsz <= al_wrap((flen - poff))) &&
          al_truthy(xacJitInLoadsP(poff, al_wrap((poff + pfsz)), loads)))
          ? xacJitScanNoteEntries(raw, poff, al_wrap((poff + pfsz)), emach)
          : null
      );
      if ((!(hit === null))) {
        return hit;
      } else {
        return xacJitScanNotePhdrs(raw, flen, phoff, al_wrap((i + 1n)), phnum, loads, emach);
      }
    } else {
      return xacJitScanNotePhdrs(raw, flen, phoff, al_wrap((i + 1n)), phnum, loads, emach);
    }
  }
}

/**
 * Structurally inspect a static ELF64 LE executable (ET_EXEC, EV_CURRENT, 64-byte header) and return (e_machine .
 * note-kind) where note-kind is the AIR JIT capability found via PT_NOTE (or nil); (0 . nil) for unreadable, non-ELF
 * or malformed files. Marker bytes appended to a file or stored in user data never count: only a bounded PT_NOTE
 * inside a PT_LOAD does.
 */
/** @caps (!fs-ro !try) */
export function xacJitInspectBin(path: string): [bigint, unknown] {
  if (((!al_truthy(xacRegularFileP(path))) || (xacFileSize(path) > 268435456n))) {
    return cons(0n, null);
  } else {
    const tr = xaTry(
      (() => {
        return mmapFile(path);
      })
    );
    if ((vecp(tr) && (al_len(tr) >= 2n) && al_eq(al_at(tr, 0n), sym("ok")))) {
      const raw = al_at(tr, 1n);
      const flen = (stringp(raw) ? al_len(raw) : 0n);
      if (((flen >= 64n) &&
        (al_at(raw, 0n) === 127n) &&
        (al_at(raw, 1n) === 69n) &&
        (al_at(raw, 2n) === 76n) &&
        (al_at(raw, 3n) === 70n) &&
        (al_at(raw, 4n) === 2n) &&
        (al_at(raw, 5n) === 1n) &&
        (al_at(raw, 6n) === 1n))) {
        const etype = xacJitU16At(raw, 16n);
        const emach = xacJitU16At(raw, 18n);
        const phoff = xacJitU64At(raw, 32n);
        const phent = xacJitU16At(raw, 54n);
        const phnum = xacJitU16At(raw, 56n);
        if (((etype === 2n) &&
          (bytesU32At(raw, 20n) === 1n) &&
          (xacJitU16At(raw, 52n) === 64n) &&
          (phent === 56n) &&
          (phnum >= 1n) &&
          (phnum <= 128n) &&
          (phoff >= 64n) &&
          (phoff <= flen) &&
          (al_wrap((phnum * 56n)) <= al_wrap((flen - phoff))))) {
          const loads = xacJitCollectLoads(raw, flen, phoff, 0n, phnum, null);
          if ((al_eq(loads, sym("invalid")) || (loads === null))) {
            return cons(0n, null);
          } else {
            return cons(emach, xacJitScanNotePhdrs(raw, flen, phoff, 0n, phnum, loads, emach));
          }
        } else {
          return cons(0n, null);
        }
      } else {
        return cons(0n, null);
      }
    } else {
      return cons(0n, null);
    }
  }
}

/**
 * Resolve the JIT compiler: an explicit --compiler wins; otherwise prefer an `alt-name` build (e.g.
 * alien-compiler-a64) next to the CLI's real executable, or on an absolute $PATH entry when it passes
 * `xac-jit-safe-exec-p`, before the default alien-compiler.
 */
/** @caps (!fs-ro !exec !try) */
export function xacJitResolveCompFor(opts: XacOpts, selfDir: string, altName: unknown): XacResult<string> {
  if (((opts.get("compiler") === null) && stringp(altName))) {
    const sib = xacProbeExec(xacJoinAll(xacRealSelfDir(selfDir), [altName]));
    const hit = (
      (sib === null)
        ? (() => {
          const ph = xacWhich(altName);
          if (al_truthy(xacJitSafeExecP(ph))) {
            return ph;
          } else {
            return null;
          }
        })()
        : sib
    );
    if ((hit === null)) {
      return xacResolveCompiler(opts, selfDir);
    } else {
      return cons(true, hit);
    }
  } else {
    return xacResolveCompiler(opts, selfDir);
  }
}

/**
 * Absolute, symlink-resolved form of a compiler path for running it under qemu-aarch64, whose option parser would
 * otherwise take a relative path such as `-x/comp` for a flag; the path itself when it cannot be resolved.
 */
/** @caps (!fs-ro !try) */
export function xacJitAbsComp(comp: string): string {
  const rp = xacRealpath(comp);
  if ((stringp(rp) && al_truthy(xacAbsPathP(rp)))) {
    return rp;
  } else {
    return comp;
  }
}

/**
 * Resolve how to run a --jit-aln compiler as (exec-prefix . compiler): AArch64 targets need an AArch64 AIR binary
 * carrying the A64 JIT note (through qemu-aarch64 off-host); x86-64 needs a compiler carrying the M4B x86-64 JIT note.
 */
/** @caps (!fs-ro !exec !try) */
export function xacJitResolveRunner(opts: XacOpts, selfDir: string): XacResult<unknown> {
  if (al_truthy(xacA64TargetP(opts))) {
    const hostA64 = xacJitHostA64P();
    const qbin = (al_truthy(hostA64) ? null : xacJitFindQemu());
    if (((!al_truthy(hostA64)) && (qbin === null))) {
      return cons(null, "--jit-aln --target aarch64-linux requires qemu-aarch64 on this host (not found)");
    } else {
      const cr = xacJitResolveCompFor(opts, selfDir, "alien-compiler-a64");
      if ((head(cr) === null)) {
        return cr;
      } else {
        const comp = tail(cr);
        const info = xacJitInspectBin(comp);
        if (al_eq(tail(info), sym("a64-air-jit"))) {
          if ((qbin === null)) {
            return cons(true, cons(null, comp));
          } else {
            return cons(true, cons([qbin], xacJitAbsComp(comp)));
          }
        } else if ((head(info) === 183n)) {
          return cons(
            null,
            ("--jit-aln --target aarch64-linux requires a JIT-capable AArch64 AIR compiler binary (missing A64 AIR JIT ELF note in: " + comp + ")")
          );
        } else {
          return cons(
            null,
            ("--jit-aln --target aarch64-linux requires an AArch64 AIR compiler binary (pass --compiler <aarch64-compiler>; got non-AArch64 binary: " + comp + ")")
          );
        }
      }
    }
  } else {
    const cr = xacResolveCompiler(opts, selfDir);
    if ((head(cr) === null)) {
      return cr;
    } else {
      const comp = tail(cr);
      if (al_eq(tail(xacJitInspectBin(comp)), sym("m4b-x64-jit"))) {
        return cons(true, cons(null, comp));
      } else {
        return cons(
          null,
          ("--jit-aln requires a JIT-capable x86-64 compiler binary (missing M4B x86-64 JIT ELF note in: " + comp + ")")
        );
      }
    }
  }
}

/**
 * Snapshot inputs into a private temp dir, execute the generated Tier-1/Tier-2 JIT sandbox driver (behind `exec-pfx`,
 * e.g. qemu-aarch64, when non-nil), and format output.
 */
/** @caps (!io !fs !exec !try) */
export function xacSjitRunDriver(opts: XacOpts, execPfx: XacStrList, compiler: string, jitPath: string, ioPack: readonly unknown[], fnName: string, capsStr: string, maxBytes: string, maxSteps: string, timeoutMs: string, safeJit: boolean, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "jit", e, 1n, t0)), tmpDir(xacMktempDir("xa_cli_sjit"))(), (() => {
    const inputPath = xacPathJoin(tmpDir, "input.aln");
    const driverPath = xacPathJoin(tmpDir, "driver.aln");
    const src = nth(0n, ioPack);
    const argsSrc = nth(1n, ioPack);
    const argsBody = (
      al_truthy(argsSrc)
        ? (() => {
          const sb = xacSkipShebang(argsSrc, al_len(argsSrc));
          if ((sb > 0n)) {
            return al_sub(argsSrc, sb, al_len(argsSrc));
          } else {
            return argsSrc;
          }
        })()
        : null
    );
    const fargData = nth(2n, ioPack);
    const lfargData = nth(3n, ioPack);
    const wrappedArgs = (al_truthy(argsBody) ? ("((" + argsBody + "\n))") : "((nil))");
    const hasFarg = al_bool((!(fargData === null)));
    const hasLfarg = al_bool((!(lfargData === null)));
    const fargSnap = (al_truthy(hasFarg) ? xacPathJoin(tmpDir, "file_arg.dat") : null);
    const lfargSnap = (al_truthy(hasLfarg) ? xacPathJoin(tmpDir, "aln_file_arg.aln") : null);
    const _w1 = writeFile(inputPath, src);
    const _w1b = (al_truthy(hasFarg) ? writeFile(fargSnap, fargData) : null);
    const _w1c = (al_truthy(hasLfarg) ? writeFile(lfargSnap, lfargData) : null);
    const drv = xacSjitDriverSrc(fargSnap, hasLfarg, fnName, capsStr, maxBytes, maxSteps, timeoutMs, safeJit);
    const _w3 = writeFile(driverPath, drv);
    const inFlag = (al_truthy(safeJit) ? "--file-arg" : "--aln-file-arg");
    const r0 = reverse(
      append(
        execPfx,
        [
          compiler,
          "--jit-aln",
          driverPath,
          "--call",
          "xac-safe-jit-run",
          inFlag,
          inputPath,
          "--args",
          wrappedArgs
        ]
      )
    );
    const r0b = (al_truthy(hasLfarg) ? xacPushOptKv(r0, "--aln-file-arg", lfargSnap) : r0);
    const r1 = xacPushOptFlag(r0b, "--raw", opts.get("raw"));
    const r2 = xacPushOptFlag(r1, "--format-program", opts.get("format-program"));
    const r3 = xacPushOptFlag(r2, "--gc-stats", opts.get("gc-stats"));
    const gcszS = opts.get("gc-size");
    const r4 = (al_truthy(xacPosUintStr(gcszS)) ? xacPushOptKv(r3, "--gc-size", gcszS) : r3);
    const r5 = xacPushOptFlag(r4, "--no-typecheck", opts.get("no-typecheck"));
    const r6 = xacPushOptFlag(r5, "--strict-types", opts.get("strict-types"));
    const cmd = reverse(r6);
    const ex = sysExec(cmd, "");
    const _rm = xacRmTempDir(tmpDir);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const nrc = xacNormRc(rc);
    const modeS = (al_truthy(safeJit) ? "safe-jit" : "sandbox");
    if (al_truthy(opts.get("json"))) {
      if ((rc === 0n)) {
        print(
          bytesConcat(
            [
              "{\"ok\":true,\"stage\":\"jit\",\"mode\":",
              xacJsonStr(modeS),
              ",\"file\":",
              xacJsonStr(jitPath),
              ",\"fn\":",
              xacJsonStr(fnName),
              ",\"stdout\":",
              xacJsonStr(out),
              ",\"stderr\":",
              xacJsonStr(err),
              ",\"rc\":0,\"ms\":",
              xacFormatMs((sysTimeNs() - t0)),
              "}"
            ]
          )
        );
        return 0n;
      } else {
        return xacEmitJsonErrFn("jit", xacPickErrMsg(out, err, "JIT sandbox execution failed"), fnName, nrc, t0);
      }
    } else {
      xacForwardIo(out, err);
      return nrc;
    }
  })());
}

/** Handle --jit-aln with --sandbox or --safe-jit: enforce size/limit/caps guards, read inputs, and launch the sandbox driver. */
/** @caps (!io !fs !exec !try) */
export function xacDoJitSandboxed(opts: XacOpts, selfDir: string, safeJit: boolean, t0: bigint): bigint {
  const capsStr = al_map_get_or(opts, "caps", "none");
  const maxBytes = al_map_get_or(opts, "max-bytes", "4194304");
  const maxSteps = al_map_get_or(opts, "max-steps", "1000000");
  const timeoutMs = al_map_get_or(opts, "timeout-ms", "5000");
  const fnName = al_map_get_or(opts, "run", "main");
  const jitPath = opts.get("jit-aln");
  const argsRaw = opts.get("args");
  const farg = opts.get("file-arg");
  const lfarg = opts.get("aln-file-arg");
  if (al_truthy(opts.get("check-contracts"))) {
    return xacErrOpts(opts, "jit", "--jit-aln --sandbox/--safe-jit does not support --check-contracts", 1n, t0);
  } else if ((al_truthy(safeJit) && (!(al_equal(capsStr, "none"))))) {
    return xacErrOpts(opts, "jit", "--safe-jit requires --caps none (fail closed)", 1n, t0);
  } else if ((!(al_truthy(xacEvalLimitOkP(maxBytes)) &&
    al_truthy(xacEvalLimitOkP(maxSteps)) &&
    al_truthy(xacEvalLimitOkP(timeoutMs))))) {
    return xacErrOpts(opts, "jit", "--max-bytes, --max-steps, and --timeout-ms must be positive decimal integers (at most 18 digits)", 1n, t0);
  } else if (((al_len(fnName) === 0n) ||
    al_truthy(xacHasBadCtrlP(fnName)) ||
    al_truthy(xacHasBadCtrlP(capsStr)) ||
    al_truthy(xacHasBadCtrlP(jitPath)) ||
    al_truthy(xacHasBadCtrlP(argsRaw)) ||
    al_truthy(xacHasBadCtrlP(farg)) ||
    al_truthy(xacHasBadCtrlP(lfarg)))) {
    return xacErrOpts(opts, "jit", "unsafe control character or empty function name in safe-jit input", 1n, t0);
  } else if (((!(argsRaw === null)) && (al_len(argsRaw) > 1048576n))) {
    return xacErrOpts(opts, "jit", "--args exceeds 1048576 byte limit", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(jitPath)))) {
    return xacErrOpts(opts, "jit", ("JIT input file not found: " + jitPath), 1n, t0);
  } else if ((xacFileSize(jitPath) > 1048576n)) {
    return xacErrOpts(opts, "jit", ("JIT input file exceeds 1048576 byte limit: " + jitPath), 1n, t0);
  } else if (((!(farg === null)) && ((!al_truthy(xacRegularFileP(farg))) || (xacFileSize(farg) > 1048576n)))) {
    return xacErrOpts(opts, "jit", ("--file-arg missing or exceeds 1048576 byte limit: " + farg), 1n, t0);
  } else if (((!(lfarg === null)) &&
    ((!al_truthy(xacRegularFileP(lfarg))) || (xacFileSize(lfarg) > 1048576n)))) {
    return xacErrOpts(opts, "jit", ("--aln-file-arg missing or exceeds 1048576 byte limit: " + lfarg), 1n, t0);
  } else {
    return xacLetOkWith(e(xacErrOpts(opts, "jit", e, 1n, t0)), argsSrc(xacValidateArgs(argsRaw))(runner(xacJitResolveRunner(opts, selfDir))), (() => {
      const src = readFile(jitPath);
      const fargData = ((farg === null) ? null : readFile(farg));
      const lfargData = ((lfarg === null) ? null : readFile(lfarg));
      if ((al_len(src) > 1048576n)) {
        return xacErrOpts(opts, "jit", ("JIT input file exceeds 1048576 byte limit: " + jitPath), 1n, t0);
      } else if (((!(fargData === null)) && (al_len(fargData) > 1048576n))) {
        return xacErrOpts(opts, "jit", ("--file-arg exceeds 1048576 byte limit: " + farg), 1n, t0);
      } else if (((!(lfargData === null)) && (al_len(lfargData) > 1048576n))) {
        return xacErrOpts(opts, "jit", ("--aln-file-arg exceeds 1048576 byte limit: " + lfarg), 1n, t0);
      } else {
        return xacSjitRunDriver(opts, head(runner), tail(runner), jitPath, [src, argsSrc, fargData, lfargData], fnName, capsStr, maxBytes, maxSteps, timeoutMs, safeJit, t0);
      }
    })());
  }
}

/**
 * Handle --jit-aln: validate the target (x86-64, or aarch64-linux through qemu off-host), then route
 * --sandbox/--safe-jit to the sandboxed driver or bundle imports and invoke direct in-process JIT.
 */
/** @caps (!io !fs !exec !try) */
export function xacDoJit(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const safeJit = al_bool((!(opts.get("safe-jit") === null)));
  const sandbox = al_bool((!(opts.get("sandbox") === null)));
  const a64 = xacA64TargetP(opts);
  if ((!(opts.get("bench") === null))) {
    return xacErrOpts(opts, "jit", "--jit-aln does not support --bench", 1n, t0);
  } else if (al_truthy(opts.get("profile"))) {
    return xacErrOpts(opts, "jit", "--jit-aln does not support --profile / --profile-json", 1n, t0);
  } else if ((!(opts.get("trace") === null))) {
    return xacErrOpts(opts, "jit", "--jit-aln does not support --trace", 1n, t0);
  } else if (al_truthy(opts.get("format-program"))) {
    return xacErrOpts(opts, "jit", "--jit-aln does not support --format-program", 1n, t0);
  } else if ((al_truthy(a64) && al_truthy(safeJit) && (!al_truthy(xacJitHostA64P())))) {
    return xacErrOpts(opts, "jit", "--jit-aln --target aarch64-linux --safe-jit requires a native aarch64 host (seccomp-bpf is unsupported under qemu-aarch64; use --sandbox for Tier-1 in-process sandboxing)", 1n, t0);
  } else if ((al_truthy(safeJit) || al_truthy(sandbox))) {
    return xacDoJitSandboxed(opts, selfDir, safeJit, t0);
  } else {
    const secErr = xacUnsupportedSecFlagsErr(opts, "--jit-aln");
    if ((!(secErr === null))) {
      return xacErrOpts(opts, "jit", secErr, 1n, t0);
    } else {
      const jitPath = opts.get("jit-aln");
      if ((!al_truthy(xacRegularFileP(jitPath)))) {
        return xacErrOpts(opts, "jit", ("JIT input file not found: " + jitPath), 1n, t0);
      } else {
        return xacLetOkWith(e(xacErrOpts(opts, "jit", e, 1n, t0)), (runner(xacJitResolveRunner(opts, selfDir)))(), xacLetTagged(e(xacErrOpts(opts, "jit", e, 1n, t0)), sym("bundled"), bundledPath, bpair, xacPrepareBundledFileEx(opts, jitPath, null, selfDir, runner), (() => {
          const mac = xacMacroCompileInput(opts, runner, bundledPath, bpair);
          const mpair = (al_eq(head(mac), sym("expanded")) ? tail(mac) : null);
          const workPath = (al_truthy(mpair) ? tail(mpair) : bundledPath);
          const compiler = tail(runner);
          const runFn = opts.get("run");
          const base0 = append(
            head(runner),
            (al_truthy(opts.get("no-typecheck")) ? [compiler, "--no-typecheck", "--jit-aln", workPath] : (al_truthy(opts.get("strict-types")) ? [compiler, "--strict-types", "--jit-aln", workPath] : [compiler, "--jit-aln", workPath]))
          );
          const base1 = ((runFn === null) ? base0 : append(base0, ["--call", runFn]));
          const cmd = xacAppendRunFlags(base1, opts);
          const ex = sysExec(cmd, "");
          const rc = nth(0n, ex);
          const out = nth(1n, ex);
          const err = nth(2n, ex);
          const nrc = xacNormRc(rc);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          if (al_truthy(opts.get("json"))) {
            if ((rc === 0n)) {
              print(
                bytesConcat(
                  [
                    "{\"ok\":true,\"stage\":\"jit\",\"file\":",
                    xacJsonStr(jitPath),
                    ",\"stdout\":",
                    xacJsonStr(out),
                    ",\"stderr\":",
                    xacJsonStr(err),
                    ",\"rc\":0,\"ms\":",
                    xacFormatMs((sysTimeNs() - t0)),
                    "}"
                  ]
                )
              );
              return 0n;
            } else {
              return xacEmitJsonErr("jit", xacPickErrMsg(out, err, "JIT execution failed"), nrc, t0);
            }
          } else {
            xacForwardIo(out, err);
            return nrc;
          }
        })()));
      }
    }
  }
}

/** Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg. */
export function xacInputFlags(opts: XacOpts): XacStrList {
  const man = opts.get("manifest");
  if ((!(man === null))) {
    return ["--aln-manifest", man];
  } else {
    return ["--aln-file-arg", opts.get("file")];
  }
}

/** Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output. */
// local
/** @caps (!io !fs-ro !try) */
function xacBuildSummarySized(opts: XacOpts, binPath: string, backend: string, t0: bigint, knownSz: bigint): unknown {
  const t1 = sysTimeNs();
  const sz = ((knownSz >= 0n) ? knownSz : xacFileSize(binPath));
  const ms = xacFormatMs((t1 - t0));
  const desc = (al_truthy(xacNonX64TargetP(opts)) ? ("target=" + opts.get("target")) : ("backend=" + backend));
  return print(("Built " + binPath + " (" + al_str(sz) + " B, " + desc + ") in " + ms + " ms"));
}

/** Print the human-readable build summary line with output size, backend/target, and elapsed ms. */
/** @caps (!io !fs-ro !try) */
export function xacBuildSummary(opts: XacOpts, binPath: string, backend: string, t0: bigint): unknown {
  return xacBuildSummarySized(opts, binPath, backend, t0, -1n);
}

/** Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0. */
// local
/** @caps (!io !fs !try) */
function xacEmitBuildOkSized(opts: XacOpts, binPath: string, backend: string, err: string, t0: bigint, knownSz: bigint): unknown {
  if (al_truthy(opts.get("json"))) {
    const t1 = sysTimeNs();
    const sz = ((knownSz >= 0n) ? knownSz : xacFileSize(binPath));
    const ms = xacFormatMs((t1 - t0));
    const tgtJson = (al_truthy(xacNonX64TargetP(opts)) ? (",\"target\":" + xacJsonStr(opts.get("target"))) : "");
    return print(
      bytesConcat(
        [
          "{\"ok\":true,\"stage\":\"compile\",\"bin\":",
          xacJsonStr(binPath),
          ",\"bytes\":",
          al_str(sz),
          ",\"backend\":",
          xacJsonStr(backend),
          tgtJson,
          ",\"ms\":",
          ms,
          "}"
        ]
      )
    );
  } else {
    xacWriteStderr(err);
    return xacBuildSummarySized(opts, binPath, backend, t0, knownSz);
  }
}

/** Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary. */
/** @caps (!io !fs !try) */
export function xacEmitBuildOk(opts: XacOpts, binPath: string, backend: string, err: string, t0: bigint): unknown {
  return xacEmitBuildOkSized(opts, binPath, backend, err, t0, -1n);
}

/** Build next to the destination so publication is a same-filesystem rename. */
/** @caps (!fs-ro !exec !try) */
export function xacBuildStagingDir(destination: unknown): XacResult<string> {
  if ((destination === null)) {
    return xacMktempDir("xa_cli_bin");
  } else {
    const template = xacPathJoin(xacDirname(destination), ".alien-build.XXXXXX");
    const ex = sysExec(["mktemp", "-d", "--", template], "");
    const out = head(tail(ex));
    if (((head(ex) === 0n) && (al_len(out) > 1n))) {
      return cons(true, al_sub(out, 0n, al_wrap((al_len(out) - 1n))));
    } else {
      return cons(null, "failed to create private staging directory next to output");
    }
  }
}

/** Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size. */
// local
/** @caps (!io !fs !try) */
function xacFinishBuildSized(opts: XacOpts, staged: string, backend: string, err: string, t0: bigint, emitOk: boolean, knownSz: bigint): bigint {
  const destination = opts.get("bin");
  if ((al_truthy(destination) && (!(al_truthy(sysRename(staged, destination)))))) {
    return xacErrOpts(opts, "compile", ("could not publish output: " + destination), 1n, t0);
  } else {
    if (al_truthy(emitOk)) {
      xacEmitBuildOkSized(opts, (al_truthy(destination) ? destination : staged), backend, err, t0, knownSz);
    }
    return 0n;
  }
}

/** Atomically rename a staged binary into the requested --bin destination and emit build success output. */
/** @caps (!io !fs !try) */
export function xacFinishBuild(opts: XacOpts, staged: string, backend: string, err: string, t0: bigint, emitOk: boolean): bigint {
  return xacFinishBuildSized(opts, staged, backend, err, t0, emitOk, -1n);
}

/** Report a compile-stage failure via structured JSON or forwarded child stdout/stderr. */
/** @caps (!io !fs) */
export function xacEmitBuildFail(opts: XacOpts, out: string, err: string, rc: bigint, fallback: string, t0: bigint): bigint {
  const nrc = xacNormRc(rc);
  if (al_truthy(opts.get("json"))) {
    return xacEmitJsonErr("compile", xacPickErrMsg(out, err, fallback), nrc, t0);
  } else {
    xacForwardIo(out, err);
    return nrc;
  }
}

/** Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files. */
/** @caps (!io !fs !exec !try) */
export function xacBuildXao(opts: XacOpts, compiler: string, selfDir: string, binPath: string, t0: bigint, emitOk: boolean): bigint {
  const secErr = xacUnsupportedXaoFlagsErr(opts, "--xao-cache");
  const xaoDir = opts.get("xao-cache");
  const badXao = ((!(xaoDir === null)) ? ((al_len(xaoDir) === 0n) ? true : xacHasBadPathCtrlP(xaoDir)) : null);
  const xaoHit = (
    ((!(secErr === null)) || (xaoDir === null) || al_truthy(badXao))
      ? null
      : xacPathSymlinkHit(xaoDir)
  );
  if ((!(secErr === null))) {
    return xacErrOpts(opts, "compile", secErr, 1n, t0);
  } else if (al_truthy(badXao)) {
    return xacErrOpts(opts, "compile", "invalid --xao-cache path", 1n, t0);
  } else if ((!(xaoHit === null))) {
    return xacErrOpts(opts, "compile", ("Security error: refusing symlinked --xao-cache path: " + xaoHit), 1n, t0);
  } else {
    return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), (linker(xacResolveXaoLinker(opts, selfDir)))(), (
      al_truthy(xacOutputAliasP(binPath, linker))
        ? xacErrOpts(opts, "compile", "output aliases the XAO linker", 1n, t0)
        : (() => {
          const manOpt = opts.get("manifest");
          return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), (tmpDir(((manOpt === null) ? xacMktempDir("xa_cli_man") : cons(true, null))))(), (() => {
            const tmpMan = ((manOpt === null) ? xacPathJoin(tmpDir, "tmp.manifest") : null);
            const manPath = ((manOpt === null) ? tmpMan : manOpt);
            if ((!(tmpMan === null))) {
              const xfiles = opts.get("xao-files");
              const mtxt = ((xfiles === null) ? (opts.get("file") + "\n") : (stringJoin(xfiles, "\n") + "\n"));
              writeFile(tmpMan, mtxt);
            }
            const workersS = opts.get("workers");
            const r0 = reverse([linker, "--manifest", manPath, "--out-elf", binPath, "--compiler", compiler, "--cache-dir", xaoDir]);
            const r1 = (al_truthy(xacPosUintStr(workersS)) ? xacPushOptKv(r0, "--workers", workersS) : r0);
            const r2 = (al_truthy(xacA64TargetP(opts)) ? xacPushOptKv(r1, "--target", "aarch64-linux") : r1);
            const cmd = reverse(r2);
            const ex = sysExec(cmd, "");
            const rc = nth(0n, ex);
            const out = nth(1n, ex);
            const err = nth(2n, ex);
            xacRmTempDir(tmpDir);
            if (((!(rc === 0n)) &&
              al_truthy(opts.get("xao-nan-fallback")) &&
              (manOpt === null) &&
              (stringFind((out + err), "Cannot serialize f64 NaN as Alien source", 0n) >= 0n))) {
              return -2n;
            } else if ((!(rc === 0n))) {
              return xacEmitBuildFail(opts, out, err, rc, "xao linker failed", t0);
            } else if ((!al_truthy(xacRegularFileP(binPath)))) {
              if (al_truthy(opts.get("json"))) {
                return xacEmitJsonErr("compile", xacPickErrMsg(out, err, ("xao linker produced no output: " + binPath)), 1n, t0);
              } else {
                xacForwardIo(out, err);
                return xacErr(("xao linker produced no output: " + binPath));
              }
            } else {
              if (al_truthy(emitOk)) {
                xacEmitBuildOk(opts, binPath, "xao", err, t0);
              }
              return 0n;
            }
          })());
        })()
    ));
  }
}

/**
 * Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
 * `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
 */
export function xacAirFullProfArgs(opts: XacOpts): string {
  const traceRaw = opts.get("trace");
  const traceEnc = ((traceRaw === null) ? "nil" : xacLispStr(traceRaw));
  return ("(" + xacLispStr(al_map_get_or(opts, "caps", "all")) + " " + (al_truthy(opts.get("no-shake")) ? "nil " : "t ") + (al_truthy(opts.get("profile")) ? "t " : "nil ") + "t " + (al_truthy(opts.get("o2")) ? "t " : "nil ") + (al_truthy(opts.get("check-contracts")) ? "t " : "nil ") + traceEnc + ")");
}

/**
 * Dispatch ELF compilation to the AIR x86-64 or AArch64 compiler entrypoint: the packed entry for default flags, else
 * the `*-full-prof` entry with the flag argument list.
 */
/** @caps !exec */
export function xacRunElfCompile(opts: XacOpts, compiler: string, binPath: string): readonly unknown[] {
  if ((al_truthy(xacHasBadCtrlP(opts.get("caps"))) || al_truthy(xacHasBadCtrlP(opts.get("trace"))))) {
    return [1n, "", "unsafe control character in compiler option"];
  } else {
    const isA64 = xacA64TargetP(opts);
    const useFull = al_or(
      opts.get("profile"),
      () => (
        (!(opts.get("caps") === null))
          ? true
          : (
            (!(opts.get("check-contracts") === null))
              ? true
              : ((!(opts.get("trace") === null)) ? true : opts.get("no-shake"))
          )
      )
    );
    const inFlags = xacInputFlags(opts);
    const gcszS = opts.get("gc-size");
    const tail0 = (
      al_truthy(xacPosUintStr(gcszS))
        ? ["--out-elf", binPath, "--gc-size", gcszS]
        : ["--out-elf", binPath]
    );
    const tail1 = (al_truthy(opts.get("no-typecheck")) ? append(tail0, ["--no-typecheck"]) : (al_truthy(opts.get("strict-types")) ? append(tail0, ["--strict-types"]) : tail0));
    const tail_2 = (
      (al_truthy(isA64) && al_truthy(opts.get("a64-lse")))
        ? append(tail1, ["--", "--a64-lse"])
        : tail1
    );
    const cmd = ((al_truthy(opts.get("acr")) && (opts.get("acr-fastpath") === null)) ? (() => {
      const coop = opts.get("acr-coop");
      const o2 = opts.get("o2");
      const base = ((al_truthy(isA64) && al_truthy(coop)) ? "xa-acr-compile-a64-elf-coop-packed" : ((al_truthy(isA64) && al_truthy(o2)) ? "xa-acr-compile-a64-elf-o2-packed" : (al_truthy(isA64) ? "xa-acr-compile-a64-elf-packed" : (al_truthy(coop) ? "xa-acr-compile-elf-coop-packed" : (al_truthy(o2) ? "xa-acr-compile-elf-o2-packed" : "xa-acr-compile-elf-packed")))));
      const entry = (al_truthy(opts.get("acr-rt-qos")) ? xacAcrRtQosEntry(base) : base);
      return append([compiler, "--call", entry], inFlags, tail_2);
    })() : (al_truthy(useFull) ? append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-full-prof" : "xa-compile-air-m4b-elf-full-prof")
      ],
      inFlags,
      ["--args", xacAirFullProfArgs(opts)],
      tail_2
    ) : (al_truthy(opts.get("o2")) ? append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-o2" : "xa-compile-air-m4b-elf-o2")
      ],
      inFlags,
      tail_2
    ) : append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-packed" : "xa-compile-air-m4b-elf-packed")
      ],
      inFlags,
      tail_2
    ))));
    return sysExec(cmd, "");
  }
}

/** Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size. */
/** @caps (!io !fs !exec !try) */
export function xacBuildElfAs(opts: XacOpts, compiler: string, binPath: string, bname: string, t0: bigint, emitOk: boolean): bigint {
  const ex = xacRunElfCompile(opts, compiler, binPath);
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  if ((!(rc === 0n))) {
    return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0);
  } else {
    const st = xacTryLstat(binPath);
    if (((st === null) ||
      al_truthy(nth(3n, st)) ||
      (!((nth(2n, st) & 61440n) === 32768n)) ||
      (nth(0n, st) <= 0n))) {
      if (al_truthy(opts.get("json"))) {
        return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no output"), 1n, t0);
      } else {
        xacForwardIo(out, err);
        return xacErr("compiler produced no output");
      }
    } else {
      return xacFinishBuildSized(opts, binPath, bname, err, t0, emitOk, nth(0n, st));
    }
  }
}

/** Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label. */
/** @caps (!io !fs !exec !try) */
export function xacBuildElf(opts: XacOpts, compiler: string, binPath: string, t0: bigint, emitOk: boolean): bigint {
  return xacBuildElfAs(opts, compiler, binPath, "x86-64", t0, emitOk);
}

/**
 * Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
 * (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
 */
export function xacFastEligibleP(opts: XacOpts): boolean {
  return (
    al_bool((!(opts.get("fast") === null))) &&
    (
      al_bool((!al_truthy(xacNonX64TargetP(opts)))) &&
      (
        al_bool((!al_truthy(xacObjModeP(opts)))) &&
        (
          al_bool((opts.get("emit-air") === null)) &&
          (
            al_bool((opts.get("emit-air-l") === null)) &&
            (
              al_bool((opts.get("xao-cache") === null)) &&
              (al_bool((opts.get("gc-size") === null)) && al_bool((opts.get("profile") === null)))
            )
          )
        )
      )
    )
  );
}

/** Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure. */
/** @caps (!fs-ro !try) */
export function xacCurrentDir(): unknown {
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) && al_truthy(xacAbsPathP(al_at(r, 1n))))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Absolutize a relative path against the caller's working directory for daemon IPC requests. */
export function xacCallerPath(cwd: unknown, path: string): string {
  if (al_truthy(xacAbsPathP(path))) {
    return path;
  } else {
    return xacPathJoin(cwd, path);
  }
}

/**
 * Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
 * Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
 * `xa-compile-air-m4b-*` entries.
 */
/** @caps (!fs !exec !try) */
export function xacTryBuildFast(opts: XacOpts, compiler: string, binPath: string): boolean {
  const man = opts.get("manifest");
  const src = (al_truthy(man) ? man : opts.get("file"));
  const cwd = xacCurrentDir();
  const caps = al_map_get_or(opts, "caps", "all");
  const trace = opts.get("trace");
  if (((cwd === null) ||
    al_truthy(xacHasBadCtrlP(src)) ||
    al_truthy(xacHasBadCtrlP(cwd)) ||
    al_truthy(xacHasBadCtrlP(binPath)) ||
    al_truthy(xacHasBadCtrlP(caps)) ||
    al_truthy(xacHasBadCtrlP(trace)))) {
    return null;
  } else {
    const endpoint = xacDaemonClientEndpoint(opts, compiler);
    if ((head(endpoint) === null)) {
      return null;
    } else {
      const sock = head(tail(endpoint));
      const fingerprint = tail(tail(endpoint));
      if ((!(al_truthy(xacDaemonMatchesP(sock, fingerprint))))) {
        return null;
      } else {
        const noTcPart = (al_truthy(opts.get("no-typecheck")) ? " t" : (al_truthy(opts.get("strict-types")) ? " strict" : " nil"));
        const shk = al_bool((opts.get("no-shake") === null));
        const req = bytesConcat(
          [
            "(compile-v2 ",
            xacLispStr(xacCallerPath(cwd, src)),
            " ",
            xacLispStr(xacCallerPath(cwd, binPath)),
            " ",
            xacLispStr(caps),
            " ",
            (al_truthy(shk) ? "t" : "nil"),
            " t ",
            (al_truthy(opts.get("o2")) ? "t" : "nil"),
            " ",
            (al_truthy(opts.get("check-contracts")) ? "t" : "nil"),
            " ",
            (al_truthy(trace) ? xacLispStr(trace) : "nil"),
            " ",
            (al_truthy(man) ? "t" : "nil"),
            " nil ",
            xacLispStr(fingerprint),
            " ",
            xacLispStr(cwd),
            noTcPart,
            ")"
          ]
        );
        const res = xacUxRpc(sock, req, "30s", "30000");
        return (
          al_truthy(head(res))
            ? (al_truthy(xacStartsWithP(tail(res), "OK ")) ? xacRegularFileP(binPath) : null)
            : null
        );
      }
    }
  }
}

/**
 * Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
 * ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
 */
/** @caps !exec */
export function xacResolveExtBin(name: string): string {
  const shCmd = (xacShTrustFns() + "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
  const p = ((head(ex) === 0n) ? head(tail(ex)) : "");
  if ((al_len(p) > 0n)) {
    return p;
  } else {
    return name;
  }
}

/**
 * Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
 * applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
 */
/** @caps (!io !fs !exec !try) */
export function xacRunBuilt(opts: XacOpts, binPath: string, tmpBin: boolean, usedBackend: string, t0: bigint): bigint {
  const runFn = opts.get("run");
  const acrAutoRun = (al_truthy(opts.get("acr")) ? (al_truthy(tmpBin) ? al_bool((runFn === null)) : null) : null);
  if (((runFn === null) && (!al_truthy(acrAutoRun)))) {
    if (al_truthy(tmpBin)) {
      xacSafeUnlink(binPath);
    }
    return 0n;
  } else {
    const needQemu = (
      al_truthy(opts.get("acr"))
        ? (al_truthy(xacA64TargetP(opts)) ? al_bool((!al_truthy(xacJitHostA64P()))) : null)
        : null
    );
    const qbin = (al_truthy(needQemu) ? xacJitFindQemu() : null);
    if ((al_truthy(needQemu) && (qbin === null))) {
      if (al_truthy(tmpBin)) {
        xacSafeUnlink(binPath);
      }
      return xacErrOpts(opts, "run", "--acr --target aarch64-linux execution requires qemu-aarch64 (not found)", 1n, t0);
    } else {
      const exePath = (al_truthy(needQemu) ? xacJitAbsComp(binPath) : xacExplicitPath(binPath));
      const baseCmd = ((runFn === null) ? [exePath] : [exePath, "--call", runFn]);
      const cmd0 = xacAppendRunFlags(baseCmd, opts);
      const cmd1 = (al_truthy(needQemu) ? cons(qbin, cmd0) : cmd0);
      const acrW = opts.get("acr-workers");
      const cmd = (
        (!(acrW === null))
          ? cons(
            "/bin/sh",
            cons(
              "-c",
              cons(
                "ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"",
                cons("alien-acr", cons(acrW, cmd1))
              )
            )
          )
          : cmd1
      );
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      const nrc = xacNormRc(rc);
      if (al_truthy(opts.get("json"))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"run\",\"bin\":",
                xacJsonStr((al_truthy(tmpBin) ? "" : binPath)),
                ",\"backend\":",
                xacJsonStr(usedBackend),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
        } else {
          xacEmitJsonErr("run", xacPickErrMsg(out, err, "program exited with non-zero status"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
      }
      if (al_truthy(tmpBin)) {
        xacSafeUnlink(binPath);
      }
      return nrc;
    }
  }
}

/** Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64. */
export function xacAcrObjTargetP(opts: XacOpts): boolean {
  return al_or(
    xacAppleTargetP(opts),
    () => al_or(
      xacAndroidTargetP(opts),
      () => (
        al_truthy(xacEffectiveLibP(opts))
          ? (al_equal(xacTargetName(opts), "x86-64-linux") ? true : xacA64TargetP(opts))
          : null
      )
    )
  );
}

/** Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android). */
export function xacAcrObjKind(opts: XacOpts): string {
  if (al_truthy(xacAppleTargetP(opts))) {
    return "a Mach-O";
  } else {
    return "an ELF64";
  }
}

/**
 * Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
 * Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
 * object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
 */
export function xacAppleAcrObjArgv(opts: XacOpts, compiler: string, objPath: string): XacStrList {
  const entry = (
    (al_equal(xacTargetName(opts), "x86-64-linux-android") ||
      al_equal(xacTargetName(opts), "x86-64-linux"))
      ? "xa-acr-compile-x64-obj-cli"
      : "xa-acr-compile-a64-obj-cli"
  );
  const r0 = reverse([compiler, "--call", entry, "--", "--target", xacTargetName(opts), "--out-obj", objPath]);
  const r1 = xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts));
  const r2 = xacPushOptKv(r1, "--lib-prefix", opts.get("lib-prefix"));
  const r2a = xacPushOptKv(r2, "--gc-size", opts.get("gc-size"));
  const r2b = xacPushOptKv(r2a, "--emit-header", opts.get("emit-header"));
  const r2c = xacPushOptKv(r2b, "--emit-modulemap", opts.get("emit-modulemap"));
  const r3 = cons((al_truthy(opts.get("o2")) ? "-O2" : "-O1"), r2c);
  const r4 = xacPushOptKv(r3, "--file", opts.get("file"));
  return reverse(r4);
}

/** Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission). */
export function xacObjCompileArgv(opts: XacOpts, compiler: string, objPath: string): XacStrList {
  if ((al_truthy(opts.get("acr")) && al_truthy(xacAcrObjTargetP(opts)))) {
    return xacAppleAcrObjArgv(opts, compiler, objPath);
  } else {
    return xacStockObjCompileArgv(opts, compiler, objPath);
  }
}

/** Build the stock-runtime compiler argv for --out-obj compilation. */
export function xacStockObjCompileArgv(opts: XacOpts, compiler: string, objPath: string): XacStrList {
  const r0 = reverse(
    [
      compiler,
      "--call",
      "xa-compile-air-obj-cli",
      "--",
      "--target",
      xacTargetName(opts),
      "--out-obj",
      objPath
    ]
  );
  const r1 = xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts));
  const r2 = xacPushOptKv(r1, "--lib-prefix", opts.get("lib-prefix"));
  const r3a = xacPushOptKv(r2, "--emit-header", opts.get("emit-header"));
  const r3 = xacPushOptKv(r3a, "--emit-modulemap", opts.get("emit-modulemap"));
  const r4 = xacPushOptKv(r3, "--minos", opts.get("minos"));
  const r5 = xacPushOptKv(r4, "--sdk-version", opts.get("sdk-version"));
  const r5a = xacPushOptKv(r5, "--gc-size", opts.get("gc-size"));
  const r6 = cons((al_truthy(opts.get("o2")) ? "-O2" : "-O1"), r5a);
  const r7 = xacPushOptKv(r6, "--caps", opts.get("caps"));
  const r8 = (al_truthy(opts.get("no-typecheck")) ? cons("--no-typecheck", r7) : (al_truthy(opts.get("strict-types")) ? cons("--strict-types", r7) : r7));
  const r9 = cons((al_truthy(opts.get("no-shake")) ? "--no-shake" : "--shake"), r8);
  const r10 = xacPushOptFlag(r9, "--check-contracts", opts.get("check-contracts"));
  const r10a = xacPushOptFlag(r10, "--a64-lse", al_bool((!(opts.get("a64-lse") === null))));
  const man = opts.get("manifest");
  const r11 = (
    (!(man === null))
      ? xacPushOptKv(r10a, "--aln-manifest", man)
      : xacPushOptKv(r10a, "--file", opts.get("file"))
  );
  return reverse(r11);
}

/** Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l"). */
export function xacPrefixLinkArgsLoop(items: XacStrList, pfx: string, acc: XacStrList): XacStrList {
  if ((items === null)) {
    return acc;
  } else {
    return xacPrefixLinkArgsLoop(tail(items), pfx, cons((pfx + head(items)), acc));
  }
}

/** Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil. */
/** @caps (!fs-ro !exec !try) */
export function xacFindHostBin(name: string): unknown {
  return xacJitFindQemuOne(name);
}

/** Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang). */
export function xacAndroidClangName(opts: XacOpts): string {
  const arch = (al_equal(opts.get("target"), "x86-64-linux-android") ? "x86_64" : "aarch64");
  return (arch + "-linux-android" + xacAndroidApi(opts) + "-clang");
}

/** Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil. */
/** @caps (!fs-ro !exec !try) */
export function xacNdkEnvProbe(var_: string, name: string): unknown {
  const root = xacGetenv(var_);
  if (((root === null) || (al_len(root) === 0n) || (!al_truthy(xacAbsPathP(root))))) {
    return null;
  } else {
    const p = xacPathJoin(root, ("toolchains/llvm/prebuilt/linux-x86_64/bin/" + name));
    if ((al_truthy(xacRegularFileP(p)) && al_truthy(xacExecutableP(p)))) {
      return p;
    } else {
      return null;
    }
  }
}

/** Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs. */
/** @caps (!fs-ro !exec !try) */
export function xacFindAndroidClang(opts: XacOpts): unknown {
  const name = xacAndroidClangName(opts);
  const p1 = xacNdkEnvProbe("ANDROID_NDK_HOME", name);
  const p2 = ((p1 === null) ? xacNdkEnvProbe("ANDROID_NDK_ROOT", name) : p1);
  const p3 = ((p2 === null) ? xacNdkEnvProbe("ANDROID_NDK", name) : p2);
  if ((p3 === null)) {
    return xacFindHostBin(name);
  } else {
    return p3;
  }
}

/** Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil. */
/** @caps (!fs-ro !exec !try) */
export function xacFindWinLinker(): unknown {
  const l1 = xacFindHostBin("lld-link");
  if ((l1 === null)) {
    return xacFindHostBin("link.exe");
  } else {
    return l1;
  }
}

/** Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table). */
export function xacLlvmArPathP(p: string): boolean {
  return al_bool((stringFind(p, "llvm-ar", 0n) >= 0n));
}

/**
 * Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
 * llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
 */
/** @caps (!fs-ro !exec !try) */
export function xacFindAppleAr(): unknown {
  const ev = xacGetenv("LLVM_AR");
  const p1 = (
    (stringp(ev) &&
      al_truthy(xacAbsPathP(ev)) &&
      al_truthy(xacLlvmArPathP(ev)) &&
      al_truthy(xacRegularFileP(ev)) &&
      al_truthy(xacExecutableP(ev)))
      ? ev
      : null
  );
  const p2 = ((p1 === null) ? xacFindHostBin("llvm-ar") : p1);
  if (((p2 === null) && al_truthy(xacHostDarwinP()))) {
    return xacFindHostBin("ar");
  } else {
    return p2;
  }
}

/** Return the active link mode label (link-staticlib, link-shared, link-exe) or nil. */
export function xacLinkMode(opts: XacOpts): unknown {
  if ((!(opts.get("link-staticlib") === null))) {
    return "link-staticlib";
  } else if ((!(opts.get("link-shared") === null))) {
    return "link-shared";
  } else if ((!(opts.get("link-exe") === null))) {
    return "link-exe";
  } else {
    return null;
  }
}

/** Shell-quote each argv entry in order for a copy-pasteable diagnostic command line. */
export function xacArgvQuoteLoop(argv: XacStrList, acc: XacStrList): XacStrList {
  if ((argv === null)) {
    return reverse(acc);
  } else {
    return xacArgvQuoteLoop(tail(argv), cons(xacShQuote(head(argv)), acc));
  }
}

/** Render an argv list as a single shell-quoted command line for diagnostics. */
export function xacArgvToCmdline(argv: XacStrList): string {
  return stringJoin(xacArgvQuoteLoop(argv, null), " ");
}

/**
 * Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
 * Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
 */
/** @caps (!fs-ro !exec !try) */
export function xacPreflightLinkTool(opts: XacOpts): XacResult<unknown> {
  const mode = xacLinkMode(opts);
  const tgt = xacTargetName(opts);
  const dest = al_or(
    opts.get("link-exe"),
    () => al_or(opts.get("link-shared"), () => opts.get("link-staticlib"))
  );
  if ((mode === null)) {
    return cons(true, null);
  } else if ((al_equal(mode, "link-staticlib") && al_truthy(xacAppleTargetP(opts)))) {
    const ar = xacFindAppleAr();
    if ((ar === null)) {
      return cons(
        null,
        ("--link-staticlib for " + tgt + " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):" + " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, "llvm-ar", "<staged>/out.o", dest)))
      );
    } else {
      return cons(true, ar);
    }
  } else if (al_equal(mode, "link-staticlib")) {
    const ar = xacFindHostBin("ar");
    if ((ar === null)) {
      return cons(null, "--link-staticlib requires host archiver 'ar' (not found on PATH)");
    } else {
      return cons(true, ar);
    }
  } else if (al_truthy(xacAndroidTargetP(opts))) {
    const name = xacAndroidClangName(opts);
    const cl = xacFindAndroidClang(opts);
    if ((cl === null)) {
      return cons(
        null,
        ("--" + mode + " for " + tgt + " requires Android NDK clang '" + name + "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);" + " exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, name, "<staged>/out.o", dest)))
      );
    } else {
      return cons(true, cl);
    }
  } else if (al_truthy(xacWindowsTargetP(opts))) {
    const ln = xacFindWinLinker();
    if ((ln === null)) {
      return cons(
        null,
        ("--" + mode + " for " + tgt + " requires lld-link or link.exe (not found on PATH);" + " exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, "lld-link", "<staged>/out.obj", dest)))
      );
    } else {
      return cons(true, ln);
    }
  } else {
    const cc = (al_truthy(xacAppleTargetP(opts)) ? xacFindAppleCc() : xacFindHostBin("cc"));
    if ((cc === null)) {
      return cons(null, ("--" + mode + " requires host C compiler 'cc' (not found on PATH)"));
    } else {
      return cons(true, cc);
    }
  }
}

/**
 * Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
 * `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
 */
// local
/** @caps (!fs-ro !exec !try) */
function xacFindAppleCc(): unknown {
  const ev = xacGetenv("CC");
  const hit = (((ev === null) || (al_len(ev) === 0n) || al_truthy(xacHasBadPathCtrlP(ev))) ? null : (al_truthy(xacAbsPathP(ev)) ? (al_truthy(xacJitSafeExecP(ev)) ? ev : null) : ((stringFind(ev, "/", 0n) >= 0n) ? null : xacFindHostBin(ev))));
  if ((hit === null)) {
    return xacFindHostBin("cc");
  } else {
    return hit;
  }
}

/** Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib). */
export function xacWrapLinkArgsLoop(items: XacStrList, pfx: string, sfx: string, acc: XacStrList): XacStrList {
  if ((items === null)) {
    return acc;
  } else {
    return xacWrapLinkArgsLoop(tail(items), pfx, sfx, cons((pfx + head(items) + sfx), acc));
  }
}

/** Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object. */
export function xacBuildWinLinkArgv(opts: XacOpts, tool: string, objPath: string, outPath: string): XacStrList {
  const dirArgs = xacWrapLinkArgsLoop(al_map_get_or(opts, "link-dirs-rev", null), "/libpath:", "", null);
  const libArgs = xacWrapLinkArgsLoop(al_map_get_or(opts, "link-libs-rev", null), "", ".lib", null);
  const sysLibs = ["kernel32.lib", "ws2_32.lib", "bcrypt.lib"];
  const head_2 = (
    (!(opts.get("link-shared") === null))
      ? [tool, "/nologo", "/dll", "/noentry", ("/out:" + outPath), objPath]
      : [tool, "/nologo", "/subsystem:console", ("/out:" + outPath), objPath]
  );
  return append(
    head_2,
    dirArgs,
    libArgs,
    sysLibs,
    ((!(opts.get("link-shared") === null)) ? null : ["libcmt.lib"])
  );
}

/**
 * Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
 * (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
 */
export function xacBuildHostLinkArgv(opts: XacOpts, tool: string, objPath: string, outPath: string): XacStrList {
  const dirArgs = xacPrefixLinkArgsLoop(al_map_get_or(opts, "link-dirs-rev", null), "-L", null);
  const libArgs = xacPrefixLinkArgsLoop(al_map_get_or(opts, "link-libs-rev", null), "-l", null);
  const apple = xacAppleTargetP(opts);
  const android = xacAndroidTargetP(opts);
  if (((!(opts.get("link-staticlib") === null)) &&
    al_truthy(apple) &&
    al_truthy(xacLlvmArPathP(tool)))) {
    return [tool, "rcsD", "--format=darwin", outPath, objPath];
  } else if ((!(opts.get("link-staticlib") === null))) {
    return [tool, "rcs", outPath, objPath];
  } else if (al_truthy(xacWindowsTargetP(opts))) {
    return xacBuildWinLinkArgv(opts, tool, objPath, outPath);
  } else if ((!(opts.get("link-shared") === null))) {
    const head_2 = (al_truthy(apple) ? append([tool, "-dynamiclib"], xacDarwinLinkArchArgs(opts), [objPath]) : (al_truthy(android) ? [tool, "-shared", objPath] : [tool, "-shared", objPath, "-pthread"]));
    return append(head_2, dirArgs, libArgs, (al_truthy(android) ? ["-llog", "-o", outPath] : ["-o", outPath]));
  } else {
    const head_2 = (al_truthy(apple) ? append([tool], xacDarwinLinkArchArgs(opts), [objPath]) : (al_truthy(android) ? [tool, objPath] : [tool, objPath, "-pthread"]));
    return append(
      head_2,
      dirArgs,
      libArgs,
      ["-o", outPath],
      (al_truthy(xacDarwinTargetP(opts)) ? ["-lpthread", "-lm"] : null)
    );
  }
}

/**
 * clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
 * ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
 */
// local
function xacDarwinLinkArchArgs(opts: XacOpts): XacStrList {
  if (al_truthy(xacDarwinTargetP(opts))) {
    return ["-arch", "arm64", ("-mmacosx-version-min=" + al_map_get_or(opts, "minos", "14.0"))];
  } else {
    return null;
  }
}

/** Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm). */
export function xacStagedObjName(opts: XacOpts): string {
  if (al_truthy(xacWindowsTargetP(opts))) {
    return "out.obj";
  } else if (al_truthy(xacWasmTargetP(opts))) {
    return "out.wasm";
  } else {
    return "out.o";
  }
}

/** Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json). */
/** @caps (!io !fs) */
export function xacEchoCrossLinkCmd(opts: XacOpts, argv: XacStrList): unknown {
  if (((opts.get("json") === null) &&
    (opts.get("link-staticlib") === null) &&
    (al_truthy(xacAndroidTargetP(opts)) || al_truthy(xacWindowsTargetP(opts))))) {
    return xacWriteStderr(("xa_cli: link: " + xacArgvToCmdline(argv) + "\n"));
  } else {
    return null;
  }
}

/**
 * Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
 * A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
 */
/** @caps (!io !fs !exec !try) */
export function xacDoCompileObj(opts: XacOpts, compiler: string, t0: bigint): bigint {
  if (al_truthy(opts.get("darwin-tmp-link"))) {
    return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), dir(xacMktempDir("xa_cli_bin"))(), (() => {
      const rc = xacDoCompileObjAt(mapPut(opts, "link-exe", xacPathJoin(dir, "a.out")), compiler, t0);
      xacRmTempDir(dir);
      return rc;
    })());
  } else {
    return xacDoCompileObjAt(opts, compiler, t0);
  }
}

/**
 * `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
 * Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
 */
// local
/** @caps (!io !fs !exec !try) */
function xacDoCompileObjAt(opts: XacOpts, compiler: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), linkTool(xacPreflightLinkTool(opts))(), (() => {
    const outObj = opts.get("out-obj");
    const linkExe = opts.get("link-exe");
    const linkShared = opts.get("link-shared");
    const linkStatic = opts.get("link-staticlib");
    const dest = (
      al_truthy(outObj)
        ? outObj
        : (al_truthy(linkExe) ? linkExe : (al_truthy(linkShared) ? linkShared : linkStatic))
    );
    const tmpLink = al_bool((!(opts.get("darwin-tmp-link") === null)));
    const willRun = (
      (!(linkExe === null))
        ? (
          (!(opts.get("run") === null))
            ? true
            : (al_truthy(tmpLink) ? al_bool((!(opts.get("acr") === null))) : null)
        )
        : null
    );
    const emitOk = (al_truthy(opts.get("json")) ? al_bool((!al_truthy(willRun))) : (al_truthy(tmpLink) ? null : true));
    return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), tmpDir(xacBuildStagingDir(dest))(), (() => {
      const stagedObj = xacPathJoin(tmpDir, xacStagedObjName(opts));
      const cmd = xacObjCompileArgv(opts, compiler, stagedObj);
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      if ((!(rc === 0n))) {
        xacRmTempDir(tmpDir);
        return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0);
      } else if ((!al_truthy(xacRegularFileP(stagedObj)))) {
        xacRmTempDir(tmpDir);
        if (al_truthy(opts.get("json"))) {
          return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no object output"), 1n, t0);
        } else {
          xacForwardIo(out, err);
          return xacErr("compiler produced no object output");
        }
      } else if ((!(outObj === null))) {
        const pubOk = sysRename(stagedObj, outObj);
        xacRmTempDir(tmpDir);
        if ((!al_truthy(pubOk))) {
          return xacErrOpts(opts, "compile", ("could not publish output: " + outObj), 1n, t0);
        } else {
          if (al_truthy(emitOk)) {
            xacEmitBuildOk(opts, outObj, "obj", err, t0);
          }
          return 0n;
        }
      } else {
        const stagedLink = xacPathJoin(tmpDir, "out_linked");
        const lcmd = xacBuildHostLinkArgv(opts, linkTool, stagedObj, stagedLink);
        const _echo = xacEchoCrossLinkCmd(opts, lcmd);
        const lex = sysExec(lcmd, "");
        const lrc = nth(0n, lex);
        const lout = nth(1n, lex);
        const lerr = nth(2n, lex);
        const bname = ((!(linkStatic === null)) ? "link-staticlib" : ((!(linkShared === null)) ? "link-shared" : "link-exe"));
        xacSafeUnlink(stagedObj);
        if ((!(lrc === 0n))) {
          xacRmTempDir(tmpDir);
          return xacEmitBuildFail(opts, lout, lerr, lrc, (bname + " failed"), t0);
        } else if ((!al_truthy(xacRegularFileP(stagedLink)))) {
          xacRmTempDir(tmpDir);
          if (al_truthy(opts.get("json"))) {
            return xacEmitJsonErr("compile", xacPickErrMsg(lout, lerr, (bname + " produced no output")), 1n, t0);
          } else {
            xacForwardIo(lout, lerr);
            return xacErr((bname + " produced no output"));
          }
        } else if ((!(al_truthy(sysRename(stagedLink, dest))))) {
          xacRmTempDir(tmpDir);
          return xacErrOpts(opts, "compile", ("could not publish output: " + dest), 1n, t0);
        } else {
          xacRmTempDir(tmpDir);
          if (al_truthy(emitOk)) {
            xacEmitBuildOk(opts, dest, bname, lerr, t0);
          }
          if (al_truthy(willRun)) {
            return xacRunBuilt(opts, dest, tmpLink, bname, t0);
          } else {
            return 0n;
          }
        }
      }
    })());
  })());
}

/** Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err). */
// local
/** @caps (!fs !exec !try) */
function xacAllocBuildStage(opts: XacOpts, destination: unknown, xaoDestination: unknown): XacResult<unknown> {
  if (al_truthy(xaoDestination)) {
    return cons(true, [null, null]);
  } else if (((!(destination === null)) &&
    (opts.get("xao-cache") === null) &&
    (!al_truthy(xacFastEligibleP(opts))))) {
    const stageDir = xacDirname(destination);
    const sf = xacAllocStagingFile(stageDir, "");
    if ((pairp(sf) && al_eq(head(sf), sym("file")))) {
      return cons(true, [null, tail(sf)]);
    } else {
      const dr = xacBuildStagingDir(destination);
      if (al_truthy(head(dr))) {
        return cons(true, [tail(dr), null]);
      } else {
        return dr;
      }
    }
  } else {
    const dr = xacBuildStagingDir(destination);
    if (al_truthy(head(dr))) {
      return cons(true, [tail(dr), null]);
    } else {
      return dr;
    }
  }
}

/** Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it. */
/** @caps (!io !fs !net !exec !try) */
export function xacDoCompileWith(opts: XacOpts, compiler: string, selfDir: string, t0: bigint): bigint {
  if (al_truthy(xacObjModeP(opts))) {
    return xacDoCompileObj(opts, compiler, t0);
  } else {
    const destination = opts.get("bin");
    const xaoDestination = (al_truthy(opts.get("xao-cache")) ? destination : null);
    return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), (stage(xacAllocBuildStage(opts, destination, xaoDestination)))(), (() => {
      const tmpDir = al_at(stage, 0n);
      const stagedFile = al_at(stage, 1n);
      const staged = (
        al_truthy(xaoDestination)
          ? xaoDestination
          : (al_truthy(stagedFile) ? stagedFile : xacPathJoin(tmpDir, "out_bin"))
      );
      const fastStaged = (al_truthy(tmpDir) ? xacPathJoin(tmpDir, "out_fast") : null);
      const willRun = (
        (!(opts.get("run") === null))
          ? true
          : (al_truthy(opts.get("acr")) ? al_bool((destination === null)) : null)
      );
      const emitOk = (al_truthy(opts.get("json")) ? al_bool((!al_truthy(willRun))) : ((al_truthy(opts.get("acr")) && (destination === null)) ? null : true));
      const res = ((al_truthy(opts.get("acr")) && (opts.get("acr-fastpath") === null)) ? (() => {
        const bname = (al_truthy(xacA64TargetP(opts)) ? "acr-a64" : "acr");
        return cons(xacBuildElfAs(opts, compiler, staged, bname, t0, emitOk), bname);
      })() : (al_truthy(opts.get("xao-cache")) ? cons(xacBuildXao(opts, compiler, selfDir, staged, t0, emitOk), "xao") : (al_truthy(xacA64TargetP(opts)) ? cons(xacBuildElfAs(opts, compiler, staged, "aarch64", t0, emitOk), "aarch64") : ((al_truthy(xacFastEligibleP(opts)) && al_truthy(xacTryBuildFast(opts, compiler, fastStaged))) ? cons(xacFinishBuild(opts, fastStaged, "daemon", "", t0, emitOk), "daemon") : cons(xacBuildElf(opts, compiler, staged, t0, emitOk), "x86-64")))));
      const brc = head(res);
      const usedBackend = tail(res);
      if ((brc === -2n)) {
        const xfiles = opts.get("xao-files");
        const fbFile = (pairp(xfiles) ? head(xfiles) : opts.get("file"));
        const fbOpts = mapPut(mapDel(mapDel(mapDel(mapDel(opts, "xao-cache"), "auto-xao"), "xao-files"), "xao-nan-fallback"), "file", fbFile);
        if ((!(tmpDir === null))) {
          xacRmTempDir(tmpDir);
        } else if ((!(stagedFile === null))) {
          const _ = xaTry(
            (() => {
              return sysUnlink(stagedFile);
            })
          );
          null;
        }
        return xacDoCompileWith(fbOpts, compiler, selfDir, t0);
      } else {
        const runPath = (al_truthy(destination) ? destination : (al_equal(usedBackend, "daemon") ? fastStaged : staged));
        const rc = (
          (brc === 0n)
            ? xacRunBuilt(opts, runPath, al_bool((destination === null)), usedBackend, t0)
            : brc
        );
        if ((!(tmpDir === null))) {
          xacRmTempDir(tmpDir);
        } else if (((!(stagedFile === null)) && (!(brc === 0n)))) {
          const _ = xaTry(
            (() => {
              return sysUnlink(stagedFile);
            })
          );
          null;
        }
        return rc;
      }
    })());
  }
}

/** Remove the temporary optimized source file and temp directory produced by alien-opt. */
/** @caps (!fs !exec !try) */
export function xacCleanupOptPair(optPair: unknown): unknown {
  if ((!(optPair === null))) {
    xacSafeUnlink(tail(optPair));
    return xacRmTempDir(head(optPair));
  } else {
    return null;
  }
}

/** Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction. */
/** @caps (!io !fs !exec !try) */
export function xacRunEgraphOpt(opts: XacOpts, selfDir: string, srcPath: string): XacResult<unknown> {
  return xacLetOk((optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_opt"))), (() => {
    const tmpOpt = xacPathJoin(tmpDir, "opt.aln");
    const lawsP = opts.get("opt-laws");
    const wantStats = opts.get("opt-stats");
    const r0 = reverse([optBin, "--file", srcPath, "--out", tmpOpt]);
    const r1 = ((wantStats === null) ? r0 : xacPushOptFlag(r0, "--stats", true));
    const r2 = ((lawsP === null) ? r1 : xacPushOptKv(r1, "--laws", lawsP));
    const cmd = reverse(r2);
    const ex = sysExec(cmd, "");
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    if ((!(rc === 0n))) {
      xacRmTempDir(tmpDir);
      if ((opts.get("json") === null)) {
        xacForwardIo(out, err);
      }
      return cons(
        null,
        (al_truthy(opts.get("json")) ? xacPickErrMsg(out, err, "alien-opt failed") : "alien-opt failed")
      );
    } else {
      if ((opts.get("json") === null)) {
        if (al_truthy(wantStats)) {
          xacWriteStdout(out);
        }
        xacWriteStderr(err);
      }
      return cons(true, cons(tmpDir, tmpOpt));
    }
  })());
}

/** Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags. */
/** @caps (!io !fs !exec !try) */
export function xacRunLeanOn(opts: XacOpts, selfDir: string, srcPath: string, origPath: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "lean", e, 1n, t0)), (leanBin(xacResolveLeanBin(opts, selfDir)))(), (() => {
    const outP = opts.get("lean-out");
    const modP = opts.get("lean-module");
    const statsP = opts.get("stats");
    const r0 = reverse([leanBin, "--file", srcPath]);
    const r1 = ((outP === null) ? r0 : xacPushOptKv(r0, "--out", outP));
    const r2 = ((modP === null) ? r1 : xacPushOptKv(r1, "--module", modP));
    const r3 = ((statsP === null) ? r2 : xacPushOptFlag(r2, "--stats", true));
    const cmd = reverse(r3);
    const ex = sysExec(cmd, "");
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const nrc = xacNormRc(rc);
    if (al_truthy(opts.get("json"))) {
      if ((rc === 0n)) {
        print(
          bytesConcat(
            [
              "{\"ok\":true,\"stage\":\"lean\",\"file\":",
              xacJsonStr(origPath),
              ",\"stdout\":",
              xacJsonStr(out),
              ",\"stderr\":",
              xacJsonStr(err),
              ",\"rc\":0,\"ms\":",
              xacFormatMs((sysTimeNs() - t0)),
              "}"
            ]
          )
        );
        return 0n;
      } else {
        return xacEmitJsonErr("lean", xacPickErrMsg(out, err, "alien-lean failed"), nrc, t0);
      }
    } else {
      xacForwardIo(out, err);
      return nrc;
    }
  })());
}

/** Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4. */
/** @caps (!io !fs !exec !try) */
export function xacDoLean(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fileP = opts.get("file");
  if (al_truthy(opts.get("no-typecheck"))) {
    return xacErrOpts(opts, "lean", "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)", 1n, t0);
  } else if (al_truthy(xacNonX64TargetP(opts))) {
    return xacErrOpts(opts, "lean", ("--lean does not support --target " + opts.get("target")), 1n, t0);
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "lean", "--lean requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "lean", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(e(xacErrOpts(opts, "lean", e, 1n, t0)), sym("bundled"), workPath0, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetTagged(e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "lean", e, 1n, t0);
      })()
    ), sym("expanded"), workPath, mpair, xacMaybeExpandMacros(opts, selfDir, workPath0, bpair), (
      al_truthy(opts.get("opt"))
        ? xacLetOkWith(e(
          (() => {
            xacCleanupMac(mpair);
            xacCleanupBundle(bpair);
            return xacErrOpts(opts, "opt", e, 1n, t0);
          })()
        ), (optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(), (() => {
          const rc = xacRunLeanOn(opts, selfDir, tail(optPair), fileP, t0);
          xacCleanupOptPair(optPair);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return rc;
        })())
        : (() => {
          const rc = xacRunLeanOn(opts, selfDir, workPath, fileP, t0);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return rc;
        })()
    )));
  }
}

/** Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax. */
/** @caps (!io !fs !exec !try) */
export function xacRunRenderOn(opts: XacOpts, selfDir: string, srcPath: string, origPath: string, t0: bigint): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "render", e, 1n, t0)), (renderBin(xacResolveRenderBin(opts, selfDir)))(), (() => {
    const langP = opts.get("render");
    const outP = opts.get("lean-out");
    const annP = opts.get("annotate");
    const statsP = opts.get("stats");
    const r0 = reverse([renderBin, "--file", srcPath, "--lang", langP]);
    const r1 = ((outP === null) ? r0 : xacPushOptKv(r0, "--out", outP));
    const r2 = ((annP === null) ? r1 : xacPushOptFlag(r1, "--annotate", true));
    const r3 = ((statsP === null) ? r2 : xacPushOptFlag(r2, "--stats", true));
    const cmd = reverse(r3);
    const ex = sysExec(cmd, "");
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const nrc = xacNormRc(rc);
    if (al_truthy(opts.get("json"))) {
      if ((rc === 0n)) {
        print(
          bytesConcat(
            [
              "{\"ok\":true,\"stage\":\"render\",\"file\":",
              xacJsonStr(origPath),
              ",\"lang\":",
              xacJsonStr(langP),
              ",\"stdout\":",
              xacJsonStr(out),
              ",\"stderr\":",
              xacJsonStr(err),
              ",\"rc\":0,\"ms\":",
              xacFormatMs((sysTimeNs() - t0)),
              "}"
            ]
          )
        );
        return 0n;
      } else {
        return xacEmitJsonErr("render", xacPickErrMsg(out, err, "alien-render failed"), nrc, t0);
      }
    } else {
      xacForwardIo(out, err);
      return nrc;
    }
  })());
}

/** Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax. */
/** @caps (!io !fs !exec !try) */
export function xacDoRender(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fileP = opts.get("file");
  if (al_truthy(xacNonX64TargetP(opts))) {
    return xacErrOpts(opts, "render", ("--render does not support --target " + opts.get("target")), 1n, t0);
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "render", "--render requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "render", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(e(xacErrOpts(opts, "render", e, 1n, t0)), sym("bundled"), workPath0, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetTagged(e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "render", e, 1n, t0);
      })()
    ), sym("expanded"), workPath, mpair, xacMaybeExpandMacros(opts, selfDir, workPath0, bpair), (
      al_truthy(opts.get("opt"))
        ? xacLetOkWith(e(
          (() => {
            xacCleanupMac(mpair);
            xacCleanupBundle(bpair);
            return xacErrOpts(opts, "opt", e, 1n, t0);
          })()
        ), (optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(), (() => {
          const rc = xacRunRenderOn(opts, selfDir, tail(optPair), fileP, t0);
          xacCleanupOptPair(optPair);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return rc;
        })())
        : (() => {
          const rc = xacRunRenderOn(opts, selfDir, workPath, fileP, t0);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return rc;
        })()
    )));
  }
}

/** Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking). */
/** @caps (!fs-ro !try) */
export function xacPathNotRegularP(path: unknown): boolean {
  return (
    (path === null)
      ? true
      : (
        (al_len(path) === 0n)
          ? true
          : al_or(xacHasBadCtrlP(path), () => al_bool((!al_truthy(xacLstatRegularP(path)))))
      )
  );
}

/** Tail-recursively replace every occurrence of needle in text with repl. */
export function xacReplaceAllLoop(text: string, needle: string, repl: string, pos: bigint, acc: XacStrList): string {
  const hit = stringFind(text, needle, pos);
  if ((hit < 0n)) {
    return bytesConcat(reverse(cons(al_sub(text, pos, al_len(text)), acc)));
  } else {
    return xacReplaceAllLoop(text, needle, repl, al_wrap((hit + al_len(needle))), cons(repl, cons(al_sub(text, pos, hit), acc)));
  }
}

/** Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics. */
export function xacReplaceAll(text: string, needle: string, repl: string): string {
  if (((al_len(needle) === 0n) || al_equal(needle, repl))) {
    return text;
  } else {
    return xacReplaceAllLoop(text, needle, repl, 0n, null);
  }
}

/** Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles. */
/** @caps (!io !fs !exec !try) */
export function xacDoFmt(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fileP = opts.get("file");
  const origP = xacOrigLabel(opts, "file");
  const inPlace = opts.get("fmt-in-place");
  const checkOnly = opts.get("fmt-check");
  if ((fileP === null)) {
    return xacErrOpts(opts, "fmt", "--fmt requires --file <path>", 1n, t0);
  } else if ((al_truthy(inPlace) && al_truthy(checkOnly))) {
    return xacErrOpts(opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1n, t0);
  } else if ((al_truthy(inPlace) && (!(opts.get("orig-file") === null)))) {
    return xacErrOpts(opts, "fmt", "--fmt-in-place requires a regular file path (not a pipe/fd stream)", 1n, t0);
  } else if ((al_truthy(inPlace) && al_truthy(xacPathNotRegularP(fileP)))) {
    return xacErrOpts(opts, "fmt", ("--fmt-in-place refuses to overwrite symlink or non-regular file: " + origP), 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "fmt", ("input file not found: " + origP), 1n, t0);
  } else {
    const fres = xacResolveFmtBin(opts, selfDir);
    if ((head(fres) === null)) {
      return xacErrOpts(opts, "fmt", tail(fres), 1n, t0);
    } else {
      const fmtBin = tail(fres);
      const r0 = [fmtBin];
      const r1 = (al_truthy(inPlace) ? cons("-i", r0) : r0);
      const r2 = (al_truthy(checkOnly) ? cons("--check", r1) : r1);
      const r3 = (al_truthy(opts.get("no-letstar")) ? cons("--no-letstar", r2) : r2);
      const r4 = (al_truthy(opts.get("no-thread")) ? cons("--no-thread", r3) : r3);
      const r5 = (al_truthy(opts.get("no-cond")) ? cons("--no-cond", r4) : r4);
      const r6 = (al_truthy(opts.get("no-and")) ? cons("--no-and", r5) : r5);
      const cmd = reverse(cons(fileP, cons("--", r6)));
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = xacReplaceAll(nth(1n, ex), fileP, origP);
      const err = xacReplaceAll(nth(2n, ex), fileP, origP);
      const nrc = xacNormRc(rc);
      if (al_truthy(opts.get("json"))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"fmt\",\"file\":",
                xacJsonStr(origP),
                ",\"in_place\":",
                (al_truthy(inPlace) ? "true" : "false"),
                ",\"check\":",
                (al_truthy(checkOnly) ? "true" : "false"),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
          return 0n;
        } else {
          return xacEmitJsonErr("fmt", xacPickErrMsg(out, err, "alien-fmt failed"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
        return nrc;
      }
    }
  }
}

/** Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects). */
/** @caps (!fs-ro !exec !try) */
export function xacEnsureBundleCached(xaoDir: unknown, bundleSrc: string): XacResult<string> {
  if (((xaoDir === null) || (al_len(xaoDir) === 0n) || al_truthy(xacHasBadPathCtrlP(xaoDir)))) {
    return cons(null, "invalid --xao-cache path");
  } else {
    const shit = xacPathSymlinkHit(xaoDir);
    if ((!(shit === null))) {
      return cons(null, ("Security error: refusing symlinked --xao-cache path: " + shit));
    } else {
      const script = ("set -eu; PATH=/usr/bin:/bin; umask 077; " + xacShPortableFns() + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); " + "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " + "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " + "parent=$directory; while :; do " + "if [ -e \"$parent\" ]; then " + "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " + "mode=$(st %a -- \"$parent\"); " + "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; " + "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " + "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; " + "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; " + "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; " + "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; " + "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\"");
      const phys = xacRealpathMissing(xaoDir);
      const ex = (
        stringp(phys)
          ? sysExec(["/bin/sh", "-c", script, "_", xaoDir, phys], bundleSrc)
          : [1n, "", ""]
      );
      if ((head(ex) === 0n)) {
        return cons(true, head(tail(ex)));
      } else {
        return cons(null, ("Cannot prepare source bundle in private XAO cache: " + xaoDir));
      }
    }
  }
}

/** Return true iff source text src contains none of the conservative actor/import/socket needles. */
export function xacAcrNoNeedlesP(src: string, needles: XacStrList): boolean {
  if ((needles === null)) {
    return true;
  } else if ((stringFind(src, head(needles), 0n) >= 0n)) {
    return null;
  } else {
    return xacAcrNoNeedlesP(src, tail(needles));
  }
}

/**
 * Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
 * The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
 * lowercase needles are matched against an ASCII-lowercased copy of the source.
 */
/** @caps (!fs-ro !try) */
export function xacAcrSourceActorFreeP(path: string): boolean {
  const r = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    return xacAcrNoNeedlesP(stringDowncase(al_at(r, 1n)), [
      "import",
      "load",
      "include",
      "require",
      "defmacro",
      "spawn",
      "self",
      "send",
      "recv",
      "receive",
      "monitor",
      "!actors",
      "supervisor",
      "link",
      "unlink",
      "trap-exit",
      "exit-actor",
      "epoll",
      "__acr",
      "acr-",
      "acr_",
      "unix-",
      "node-",
      "future",
      "pmap",
      "pfold",
      "par-run",
      "par-let",
      "proc-",
      "sys-exec",
      "read-line",
      "mmap-file",
      "xa-jit"
    ]);
  }
}

/** Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes. */
// local
/** @caps (!io !fs !net !exec !try) */
function xacDoCompileFileEx(opts: XacOpts, fileP: string, compiler: string, selfDir: string, t0: bigint, libOk: boolean): bigint {
  const acrFp = (
    al_truthy(opts.get("acr"))
      ? (
        (opts.get("acr-coop") === null)
          ? (
            (opts.get("acr-rt-qos") === null)
              ? (
                (opts.get("acr-workers") === null)
                  ? (
                    (opts.get("no-actor-fastpath") === null)
                      ? (
                        (!al_truthy(xacA64TargetP(opts)))
                          ? ((!al_truthy(xacAppleTargetP(opts))) ? xacAcrSourceActorFreeP(fileP) : null)
                          : null
                      )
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
  const opts0 = (al_truthy(acrFp) ? mapPut(opts, "acr-fastpath", true) : opts);
  const effOpts = (
    (al_truthy(opts0.get("auto-xao")) && (opts0.get("xao-cache") === null))
      ? mapPut(opts0, "xao-cache", xacPathJoin(xacDirname(fileP), ".alien_xao_cache"))
      : opts0
  );
  const xaoDir = effOpts.get("xao-cache");
  const useXao = (al_bool((!(xaoDir === null))) && al_bool((effOpts.get("opt") === null)));
  if (al_truthy(useXao)) {
    const secErr = xacUnsupportedXaoFlagsErr(effOpts, (al_truthy(effOpts.get("auto-xao")) ? "--auto-xao" : "--xao-cache"));
    if ((!(secErr === null))) {
      return xacErrOpts(effOpts, "compile", secErr, 1n, t0);
    } else {
      const dres = xacResolveEntryDepsEx(effOpts, fileP, libOk);
      if (al_eq(head(dres), sym("err"))) {
        return xacErrOpts(effOpts, "compile", tail(dres), 1n, t0);
      } else if (al_eq(head(dres), sym("direct"))) {
        return xacDoCompileWith(mapPut(mapPut(effOpts, "xao-files", [fileP]), "xao-nan-fallback", true), compiler, selfDir, t0);
      } else {
        const bsrc = xacConcatPairContentsLoop(tail(dres), null);
        return xacLetOkWith(e(xacErrOpts(effOpts, "compile", e, 1n, t0)), (cached(xacEnsureBundleCached(xaoDir, bsrc)))(), xacDoCompileWith(mapPut(mapPut(mapPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "xao-files", [cached]), "xao-nan-fallback", true), compiler, selfDir, t0));
      }
    }
  } else {
    return xacLetTagged(e(xacErrOpts(effOpts, "compile", e, 1n, t0)), sym("bundled"), workPath, bpair, xacPrepareBundledFileEx(effOpts, fileP, libOk, selfDir, cons(null, compiler)), (() => {
      const optsW = mapPut(mapPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "file", workPath);
      if (al_truthy(optsW.get("opt"))) {
        return xacLetTagged(e(
          (() => {
            xacCleanupBundle(bpair);
            return xacErrOpts(optsW, "opt", e, 1n, t0);
          })()
        ), sym("expanded"), macPath, mpair, xacMacroSourceInput(optsW, cons(null, compiler), workPath, bpair, true), xacLetOkWith(e(
          (() => {
            xacCleanupMac(mpair);
            xacCleanupBundle(bpair);
            return xacErrOpts(optsW, "opt", e, 1n, t0);
          })()
        ), (optPair(xacRunEgraphOpt(optsW, selfDir, macPath)))(), (() => {
          const rc = xacDoCompileWith(mapPut(optsW, "file", tail(optPair)), compiler, selfDir, t0);
          xacCleanupOptPair(optPair);
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return rc;
        })()));
      } else {
        const mac = xacMacroCompileInput(optsW, cons(null, compiler), workPath, bpair);
        const mpair = (al_eq(head(mac), sym("expanded")) ? tail(mac) : null);
        const runOpts = (al_truthy(mpair) ? mapPut(optsW, "file", tail(mpair)) : optsW);
        const rc = xacDoCompileWith(runOpts, compiler, selfDir, t0);
        xacCleanupMac(mpair);
        xacCleanupBundle(bpair);
        return rc;
      }
    })());
  }
}

/** Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes. */
/** @caps (!io !fs !net !exec !try) */
export function xacDoCompileFile(opts: XacOpts, fileP: string, compiler: string, selfDir: string, t0: bigint): bigint {
  return xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, null);
}

/** Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match. */
// local
/** @caps (!fs-ro !exec !try) */
function xacOutputAliasStsP(output: unknown, outSt: unknown, input: unknown, inSt: unknown): boolean {
  if (((output === null) || (outSt === null) || (input === null) || (inSt === null))) {
    return null;
  } else if (((!(al_equal(nth(0n, outSt), nth(0n, inSt)))) ||
    (!(al_equal(nth(1n, outSt), nth(1n, inSt)))) ||
    (!(nth(2n, outSt) === nth(2n, inSt))))) {
    return null;
  } else {
    const ro = xacRealpath(output);
    const ri = xacRealpath(input);
    if ((al_truthy(ro) && al_truthy(ri) && al_equal(ro, ri))) {
      return true;
    } else {
      return al_bool((head(sysExec(["/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", output, input], "")) === 0n));
    }
  }
}

/** Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links). */
/** @caps (!fs-ro !exec !try) */
export function xacOutputAliasStP(output: unknown, outSt: unknown, input: unknown): boolean {
  if (((output === null) || (outSt === null) || (input === null))) {
    return null;
  } else {
    return xacOutputAliasStsP(output, outSt, input, xacTryStat(input));
  }
}

/** Check whether two existing paths refer to the same file without forking in the common non-hardlink case. */
/** @caps (!fs-ro !exec !try) */
export function xacOutputAliasP(output: unknown, input: unknown): boolean {
  if (((output === null) || (input === null))) {
    return null;
  } else {
    return xacOutputAliasStP(output, xacTryStat(output), input);
  }
}

/** Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file. */
/** @caps (!exec !fs-ro !try) */
export function xacManifestOutputAliasLoop(text: string, pos: bigint, output: string, outSt: unknown, manDir: unknown): boolean {
  if ((pos >= al_len(text))) {
    return null;
  } else {
    const nl = stringFind(text, "\n", pos);
    const end = ((nl < 0n) ? al_len(text) : nl);
    const entry = xacTrim(al_sub(text, pos, end));
    if (((al_len(entry) > 0n) &&
      (!(al_at(entry, 0n) === 35n)) &&
      al_truthy(xacOutputAliasStP(output, outSt, (
        (al_truthy(manDir) && (!al_truthy(xacAbsPathP(entry))) && (!al_truthy(xacRegularFileP(entry))))
          ? xacPathJoin(manDir, entry)
          : entry
      ))))) {
      return true;
    } else {
      return xacManifestOutputAliasLoop(text, al_wrap((end + 1n)), output, outSt, manDir);
    }
  }
}

/** Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples. */
// local
/** @caps (!exec !fs-ro !try) */
function xacBuildOutputAliasWithStP(opts: XacOpts, output: unknown, compiler: string, compSt: unknown, fileSt: unknown): boolean {
  if ((output === null)) {
    return null;
  } else {
    const outSt = xacTryStat(output);
    if ((outSt === null)) {
      return null;
    } else {
      const manifest = opts.get("manifest");
      const fileP = opts.get("file");
      return al_or(
        (
          (compSt === null)
            ? xacOutputAliasStP(output, outSt, compiler)
            : xacOutputAliasStsP(output, outSt, compiler, compSt)
        ),
        () => al_or(
          ((fileP === null) ? null : ((fileSt === null) ? xacOutputAliasStP(output, outSt, fileP) : xacOutputAliasStsP(output, outSt, fileP, fileSt))),
          () => al_or(
            xacOutputAliasStP(output, outSt, manifest),
            () => (
              al_truthy(manifest)
                ? xacManifestOutputAliasLoop(readFile(manifest), 0n, output, outSt, (al_truthy(opts.get("xao-cache")) ? xacDirname(manifest) : null))
                : null
            )
          )
        )
      );
    }
  }
}

/** Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member. */
/** @caps (!exec !fs-ro !try) */
export function xacBuildOutputAliasP(opts: XacOpts, output: unknown, compiler: string): boolean {
  return xacBuildOutputAliasWithStP(opts, output, compiler, null, null);
}

/**
 * Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
 * `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
 * their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
 * `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
 * own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
 * two PUBLIC definitions of one name in different files are an error there.
 * Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
 */
export function xacDupDefName(f: unknown): unknown {
  if ((pairp(f) &&
    pairp(tail(f)) &&
    symbolp(head(f)) &&
    (al_equal(al_str(head(f)), "def") ||
      al_equal(al_str(head(f)), "defun") ||
      al_equal(al_str(head(f)), "def-") ||
      al_equal(al_str(head(f)), "defun-local")))) {
    const hdr = nth(1n, f);
    const nm = (symbolp(hdr) ? hdr : ((pairp(hdr) && symbolp(head(hdr))) ? head(hdr) : null));
    if (al_truthy(nm)) {
      return cons(al_str(nm), (al_equal(al_str(head(f)), "def") || al_equal(al_str(head(f)), "defun")));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules. */
export function xacDupScanForms(forms: readonly unknown[], path: string, seen: XacDupSeenMap, strict: boolean): unknown {
  if ((forms === null)) {
    return seen;
  } else {
    const d = xacDupDefName(head(forms));
    const nm = (al_truthy(d) ? head(d) : null);
    const prev = (al_truthy(nm) ? seen.get(nm) : null);
    const pubPath = (al_truthy(prev) ? tail(prev) : null);
    if ((nm === null)) {
      return xacDupScanForms(tail(forms), path, seen, strict);
    } else if ((al_truthy(strict) && al_truthy(prev) && (!(al_equal(head(prev), path))))) {
      return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")");
    } else if ((al_truthy(tail(d)) && al_truthy(pubPath) && (!(al_equal(pubPath, path))))) {
      return ("Duplicate definition of " + nm + " (in " + pubPath + " and " + path + ")");
    } else {
      return xacDupScanForms(tail(forms), path, mapPut(seen, nm, cons(
        (al_truthy(prev) ? head(prev) : path),
        (al_truthy(tail(d)) ? (al_truthy(pubPath) ? pubPath : path) : pubPath)
      )), strict);
    }
  }
}

/** Parse and check a list of manifest files for duplicate top-level definitions across files. */
/** @caps !fs-ro */
export function xacDupScanFiles(paths: XacStrList, seen: XacDupSeenMap, strict: boolean): unknown {
  if ((paths === null)) {
    return null;
  } else {
    const pr = xacParseLisp(readFile(head(paths)));
    const r = (al_truthy(head(pr)) ? xacDupScanForms(tail(pr), head(paths), seen, strict) : seen);
    if (stringp(r)) {
      return r;
    } else {
      return xacDupScanFiles(tail(paths), r, strict);
    }
  }
}

/** Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking. */
/** @caps (!fs-ro !try) */
export function xacManifestDupPaths(text: string, pos: bigint, manDir: string, acc: XacStrList): XacStrList {
  if ((pos >= al_len(text))) {
    return reverse(acc);
  } else {
    const nl = stringFind(text, "\n", pos);
    const end = ((nl < 0n) ? al_len(text) : nl);
    const entry = xacTrim(al_sub(text, pos, end));
    const p = (
      ((!al_truthy(xacAbsPathP(entry))) && (!al_truthy(xacRegularFileP(entry))))
        ? xacPathJoin(manDir, entry)
        : entry
    );
    return xacManifestDupPaths(text, al_wrap((end + 1n)), manDir, (
      ((al_len(entry) > 0n) && (!(al_at(entry, 0n) === 35n)) && al_truthy(xacRegularFileP(p)))
        ? cons(p, acc)
        : acc
    ));
  }
}

/** Run cross-file duplicate definition validation over all files referenced by a manifest. */
/** @caps (!fs-ro !try) */
export function xacManifestDupErr(manifest: string, strict: boolean): unknown {
  return xacDupScanFiles(xacManifestDupPaths(readFile(manifest), 0n, xacDirname(manifest), null), new Map(), strict);
}

/** Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil. */
export function xacTopDefName(f: unknown): unknown {
  if ((pairp(f) &&
    symbolp(head(f)) &&
    pairp(tail(f)) &&
    al_truthy(xacStrListContainsP(["def", "defun", "def-", "defun-local"], al_str(head(f)))))) {
    const nm = nth(1n, f);
    if (symbolp(nm)) {
      return al_str(nm);
    } else if ((pairp(nm) && symbolp(head(nm)) && pairp(tail(nm)))) {
      return al_str(head(nm));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when a top-level `(export ...)` form's symbol list names `nm`. */
export function xacExportNamesP(syms: unknown, nm: string): boolean {
  if ((!pairp(syms))) {
    return null;
  } else if ((symbolp(head(syms)) && al_equal(al_str(head(syms)), nm))) {
    return true;
  } else {
    return xacExportNamesP(tail(syms), nm);
  }
}

/** Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`. */
export function xacRunShadowScan(forms: unknown, fn: string, acc: readonly unknown[]): readonly unknown[] {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hd = ((pairp(f) && symbolp(head(f))) ? al_str(head(f)) : "");
    const nm = xacTopDefName(f);
    return xacRunShadowScan(tail(forms), fn, (al_equal(hd, "export") ? [
      al_at(acc, 0n),
      al_at(acc, 1n),
      true,
      al_or(al_at(acc, 3n), () => xacExportNamesP(tail(f), "xa-cli-main"))
    ] : ((nm === null) ? acc : [
      al_or(
        al_at(acc, 0n),
        () => (al_equal(nm, "xa-cli-main") && (al_equal(hd, "def") || al_equal(hd, "defun")))
      ),
      al_or(al_at(acc, 1n), () => al_equal(nm, fn)),
      al_at(acc, 2n),
      al_at(acc, 3n)
    ])));
  }
}

/**
 * A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
 * top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
 */
/** @caps (!fs-ro !try) */
export function xacRunShadowedP(path: string, fn: unknown): boolean {
  if (((!stringp(fn)) || al_equal(stringDowncase(fn), "xa-cli-main"))) {
    return null;
  } else {
    const r = xaTry(
      (() => {
        return readFile(path);
      })
    );
    const txt = (al_eq(al_at(r, 0n), sym("ok")) ? al_at(r, 1n) : "");
    if ((stringFind(stringDowncase(txt), "xa-cli-main", 0n) < 0n)) {
      return null;
    } else {
      const pr = tryParseLisp(txt);
      if ((!(al_eq(al_at(pr, 0n), sym("ok"))))) {
        return null;
      } else {
        const acc = xacRunShadowScan(al_at(pr, 1n), stringDowncase(fn), [null, null, null, null]);
        return (
          al_truthy(al_at(acc, 0n))
            ? (al_truthy(al_at(acc, 1n)) ? ((!(al_truthy(al_at(acc, 2n)))) ? true : al_at(acc, 3n)) : null)
            : null
        );
      }
    }
  }
}

/** Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories. */
/** @caps (!fs-ro !exec !try) */
export function xacValidateOutPath(opts: XacOpts, flag: string, outP: unknown, compiler: string): unknown {
  if ((outP === null)) {
    return null;
  } else if (((al_len(outP) === 0n) || al_truthy(xacHasBadPathCtrlP(outP)))) {
    return ("invalid " + flag + " path: " + outP);
  } else {
    const shit = xacPathSymlinkHit(outP);
    if ((!(shit === null))) {
      return ("Security error: refusing symlinked " + flag + " path: " + shit);
    } else if (al_truthy(xacBuildOutputAliasP(opts, outP, compiler))) {
      return (flag + " aliases a compiler input");
    } else if (al_truthy((() => {
      const st = xacTryStat(outP);
      return (al_truthy(st) ? nth(3n, st) : null);
    })())) {
      return (flag + " path is a directory: " + outP);
    } else {
      return null;
    }
  }
}

/** Validate all active object/link/header output paths and check for output-to-header aliasing. */
/** @caps (!fs-ro !exec !try) */
export function xacValidateObjOutputs(opts: XacOpts, compiler: string): unknown {
  const outObj = opts.get("out-obj");
  const linkExe = opts.get("link-exe");
  const linkShared = opts.get("link-shared");
  const linkStatic = opts.get("link-staticlib");
  const hdr = opts.get("emit-header");
  const primary = (
    al_truthy(outObj)
      ? outObj
      : (al_truthy(linkExe) ? linkExe : (al_truthy(linkShared) ? linkShared : linkStatic))
  );
  const e1 = xacValidateOutPath(opts, "--out-obj", outObj, compiler);
  const e2 = (al_truthy(e1) ? e1 : xacValidateOutPath(opts, "--link-exe", linkExe, compiler));
  const e3 = (al_truthy(e2) ? e2 : xacValidateOutPath(opts, "--link-shared", linkShared, compiler));
  const e4 = (al_truthy(e3) ? e3 : xacValidateOutPath(opts, "--link-staticlib", linkStatic, compiler));
  const mm = opts.get("emit-modulemap");
  const e5 = (al_truthy(e4) ? e4 : xacValidateOutPath(opts, "--emit-header", hdr, compiler));
  const e6 = (al_truthy(e5) ? e5 : xacValidateOutPath(opts, "--emit-modulemap", mm, compiler));
  if ((!(e6 === null))) {
    return e6;
  } else if (((!(hdr === null)) &&
    (!(primary === null)) &&
    (al_equal(hdr, primary) || al_truthy(xacOutputAliasP(hdr, primary))))) {
    return "--emit-header path aliases the primary build output";
  } else if (((!(mm === null)) &&
    (!(primary === null)) &&
    (al_equal(mm, primary) || al_truthy(xacOutputAliasP(mm, primary))))) {
    return "--emit-modulemap path aliases the primary build output";
  } else if (((!(mm === null)) &&
    (!(hdr === null)) &&
    (al_equal(mm, hdr) || al_truthy(xacOutputAliasP(mm, hdr))))) {
    return "--emit-modulemap path aliases the --emit-header path";
  } else {
    return null;
  }
}

/** Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file. */
// local
/** @caps (!io !fs !net !exec !try) */
function xacDoCompileSt(opts: XacOpts, selfDir: string, t0: bigint, cachedFileSt: unknown): bigint {
  const fileP = opts.get("file");
  const manP = opts.get("manifest");
  const fileSt = ((fileP === null) ? null : (al_truthy(cachedFileSt) ? cachedFileSt : xacTryStat(fileP)));
  if ((al_truthy(opts.get("sandbox")) || al_truthy(opts.get("safe-jit")))) {
    return xacErrOpts(opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1n, t0);
  } else if (((fileP === null) && (manP === null))) {
    return xacErrOpts(opts, "cli", "provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>", 1n, t0);
  } else if (((!(fileP === null)) && (!al_truthy(xacStatRegularP(fileSt))))) {
    return xacErrOpts(opts, "cli", ("input file not found: " + fileP), 1n, t0);
  } else if (((!(manP === null)) && (!al_truthy(xacRegularFileP(manP))))) {
    return xacErrOpts(opts, "cli", ("manifest file not found: " + manP), 1n, t0);
  } else if (((!(fileP === null)) && al_truthy(xacRunShadowedP(fileP, opts.get("run"))))) {
    return xacErrOpts(opts, "run", ("--run " + opts.get("run") + " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv" + " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call " + opts.get("run") + ")"), 1n, t0);
  } else {
    const dupErr = ((manP === null) ? null : xacManifestDupErr(manP, al_bool((opts.get("xao-cache") === null))));
    if (stringp(dupErr)) {
      return xacErrOpts(opts, "compile", dupErr, 1n, t0);
    } else {
      const libErr = xacValidateLibDir(opts);
      if ((!(libErr === null))) {
        return xacErrOpts(opts, "cli", libErr, 1n, t0);
      } else {
        return xacLetOkWith(e(xacErrOpts(opts, "compile", e, 1n, t0)), (compPair(xacResolveCompilerSt(opts, selfDir)))(), (() => {
          const compiler = head(compPair);
          const compSt = tail(compPair);
          const binary = opts.get("bin");
          const objErr = xacValidateObjOutputs(opts, head(compPair));
          if ((!(objErr === null))) {
            return xacErrOpts(opts, "compile", objErr, 1n, t0);
          } else if (al_truthy(xacBuildOutputAliasWithStP(opts, binary, compiler, compSt, fileSt))) {
            return xacErrOpts(opts, "compile", "output aliases a compiler input", 1n, t0);
          } else if (al_truthy(fileP)) {
            return xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, true);
          } else {
            return xacDoCompileWith(opts, compiler, selfDir, t0);
          }
        })());
      }
    }
  }
}

/** Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building. */
/** @caps (!io !fs !net !exec !try) */
export function xacDoCompile(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacDoCompileSt(opts, selfDir, t0, null);
}

/** The limits are spliced unquoted into the daemon request: digits only, positive, no bignums. */
export function xacEvalLimitOkP(s: unknown): boolean {
  return (al_truthy(xacPosUintStr(s)) ? al_bool((al_len(s) <= 18n)) : null);
}

/**
 * Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
 * sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
 * (`--fast` builds cold in that case).
 */
// local
/** @caps (!fs-ro !exec !try) */
function xacEvalRpc(opts: XacOpts, compiler: string, req: string): XacResult<string> {
  return xacLetOk((endpoint(xacDaemonClientEndpoint(opts, compiler)))(), (() => {
    const sock = head(endpoint);
    const idr = xacUxRpc(sock, "(identity)", "7s", "7000");
    if ((head(idr) === null)) {
      return idr;
    } else if (al_truthy(xacDaemonIdentityMatchesP(idr, tail(endpoint)))) {
      return xacUxRpc(sock, req, "7s", "7000");
    } else {
      return cons(
        null,
        "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)"
      );
    }
  })());
}

/**
 * Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
 * eval RPC over AF_UNIX.
 */
/** @caps (!io !fs !net !exec !try) */
export function xacDoEvalFast(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fnName = opts.get("run");
  if ((fnName === null)) {
    return xacErrOpts(opts, "eval-fast", "--eval-fast requires --run <fn>", 1n, t0);
  } else {
    const codeStr = opts.get("eval-fast");
    const argsStr = al_map_get_or(opts, "args", "()");
    const capsStr = al_map_get_or(opts, "caps", "none");
    const maxBytes = al_map_get_or(opts, "max-bytes", "1048576");
    const maxSteps = al_map_get_or(opts, "max-steps", "1000000");
    if ((al_len(codeStr) > 1048576n)) {
      return xacErrOpts(opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1n, t0);
    } else if ((al_len(argsStr) > 1048576n)) {
      return xacErrOpts(opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1n, t0);
    } else if ((!(al_truthy(xacEvalLimitOkP(maxBytes)) && al_truthy(xacEvalLimitOkP(maxSteps))))) {
      return xacErrOpts(opts, "eval-fast", "--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)", 1n, t0);
    } else if ((al_truthy(xacHasBadCtrlP(codeStr)) ||
      al_truthy(xacHasBadCtrlP(fnName)) ||
      al_truthy(xacHasBadCtrlP(argsStr)) ||
      al_truthy(xacHasBadCtrlP(capsStr)))) {
      return xacErrOpts(opts, "eval-fast", "unsafe control character in eval-fast input", 1n, t0);
    } else {
      return xacLetOkWith(e(xacErrOpts(opts, "eval-fast", ("parse error: " + e), 1n, t0)), _pchk(xacParseLisp(codeStr))(), (() => {
        const noTcPart = (al_truthy(opts.get("no-typecheck")) ? " t" : (al_truthy(opts.get("strict-types")) ? " strict" : ""));
        const req = bytesConcat(
          [
            "(eval ",
            xacLispStr(codeStr),
            " ",
            xacLispStr(fnName),
            " ",
            xacLispStr(argsStr),
            " ",
            xacLispStr(capsStr),
            " ",
            maxBytes,
            " ",
            maxSteps,
            noTcPart,
            ")"
          ]
        );
        return xacLetOkWith(e(
          xacErrOpts(opts, "eval-fast", (
            al_equal(e, "daemon not running")
              ? "eval-fast requires a running daemon (run --daemon-start first)"
              : e
          ), 1n, t0)
        ), (compiler(xacResolveCompiler(opts, selfDir)))(rep(xacEvalRpc(opts, compiler, req))), (al_truthy(xacStartsWithP(rep, "OK ")) ? (() => {
          const valS = al_sub(rep, 3n, al_len(rep));
          const ms = xacFormatMs((sysTimeNs() - t0));
          if (al_truthy(opts.get("json"))) {
            print(
              bytesConcat(
                [
                  "{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
                  xacJsonStr(fnName),
                  ",\"result\":",
                  xacJsonStr(valS),
                  ",\"ms\":",
                  ms,
                  "}"
                ]
              )
            );
          } else {
            print(valS);
          }
          return 0n;
        })() : (al_truthy(xacStartsWithP(rep, "ERR ")) ? (() => {
          const emsg = al_sub(rep, 4n, al_len(rep));
          if (al_truthy(opts.get("json"))) {
            return xacEmitJsonErrFn("eval-fast", emsg, fnName, 1n, t0);
          } else {
            xacWriteStderr(("xa_cli: error: " + emsg + "\n"));
            return 1n;
          }
        })() : xacErrOpts(opts, "eval-fast", ("unexpected daemon reply: " + rep), 1n, t0))));
      })());
    }
  }
}

/** Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories. */
/** @caps (!fs-ro !exec !try) */
export function xacProbeLeanExe(): unknown {
  const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi";
  const ex = sysExec(["/bin/sh", "-c", shCmd], "");
  const out = xacTrim(nth(1n, ex));
  if (((al_len(out) > 0n) && al_truthy(xacExecutableP(out)))) {
    return out;
  } else {
    return null;
  }
}

/** Tail-recursively count occurrences of a single byte value in text using bytes-find-byte. */
export function xacCountByteLoop(text: string, b: bigint, pos: bigint, acc: bigint): bigint {
  const hit = bytesFindByte(text, pos, b);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xacCountByteLoop(text, b, al_wrap((hit + 1n)), al_wrap((acc + 1n)));
  }
}

/** Tail-recursively count non-overlapping occurrences of a multi-byte substring. */
export function xacCountSubstrLoop(text: string, needle: string, pos: bigint, nlen: bigint, acc: bigint): bigint {
  const hit = stringFind(text, needle, pos);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xacCountSubstrLoop(text, needle, (hit + nlen), nlen, (acc + 1n));
  }
}

/** Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner. */
export function xacCountSubstr(text: unknown, needle: unknown): bigint {
  if (((text === null) || (needle === null) || (al_len(needle) === 0n))) {
    return 0n;
  } else if ((al_len(needle) === 1n)) {
    return xacCountByteLoop(text, al_at(needle, 0n), 0n, 0n);
  } else {
    return xacCountSubstrLoop(text, needle, 0n, al_len(needle), 0n);
  }
}

/** Count lines in a text buffer for verification summary metrics. */
export function xacCountLines(text: unknown): bigint {
  if (((text === null) || (al_len(text) === 0n))) {
    return 0n;
  } else {
    const nls = xacCountSubstr(text, "\n");
    if ((al_at(text, -1n) === 10n)) {
      return nls;
    } else {
      return (nls + 1n);
    }
  }
}

/** Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore). */
export function xacLeanIdentStartP(c: bigint): boolean {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || al_bool((c === 95n)))
  );
}

/** Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime). */
export function xacLeanIdentCharP(c: bigint): boolean {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c === 95n)) || al_bool((c === 39n))))
    )
  );
}

/** Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source. */
export function xacLeanSkipChar(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c === 39n) || (c === 10n) || (c === 13n))) {
      return i;
    } else if ((c === 92n)) {
      if ((al_wrap((i + 1n)) >= n)) {
        return i;
      } else {
        const e1 = al_at(s, al_wrap((i + 1n)));
        const closePos = ((e1 === 120n) ? al_wrap((i + 4n)) : ((e1 === 117n) ? al_wrap((i + 6n)) : ((e1 === 85n) ? al_wrap((i + 10n)) : al_wrap((i + 2n)))));
        if (((closePos < n) && (al_at(s, closePos) === 39n))) {
          return al_wrap((closePos + 1n));
        } else {
          return i;
        }
      }
    } else {
      const w = ((c < 128n) ? 1n : (((c >= 192n) && (c < 224n)) ? 2n : (((c >= 224n) && (c < 240n)) ? 3n : ((c >= 240n) ? 4n : 1n))));
      const closePos = al_wrap((i + w));
      if (((closePos < n) && (al_at(s, closePos) === 39n))) {
        return al_wrap((closePos + 1n));
      } else {
        return i;
      }
    }
  }
}

/**
 * Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
 * Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
 */
export function xacLeanForbiddenTokP(tok: string): boolean {
  return (
    al_equal(tok, "sorry") ||
    (
      al_equal(tok, "admit") ||
      (
        al_equal(tok, "sorryAx") ||
        (
          al_equal(tok, "axiom") ||
          (
            al_equal(tok, "opaque") ||
            (
              al_equal(tok, "unsafe") ||
              (
                al_equal(tok, "implemented_by") ||
                (al_equal(tok, "extern") || (al_equal(tok, "partial") || al_equal(tok, "native_decide")))
              )
            )
          )
        )
      )
    )
  );
}

/** Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic. */
export function xacHasLeanWarningLoop(text: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const nl = xacFindNl(text, i, n);
    const line = stringDowncase(al_sub(text, i, nl));
    const nxt = ((nl < n) ? al_wrap((nl + 1n)) : n);
    if (al_truthy(xacStrContainsP(line, "warning:"))) {
      return true;
    } else {
      return xacHasLeanWarningLoop(text, nxt, n);
    }
  }
}

/** Return true if Lean 4 kernel output contains any warning line. */
export function xacHasLeanWarningP(text: unknown): boolean {
  if ((text === null)) {
    return null;
  } else {
    return xacHasLeanWarningLoop(text, 0n, al_len(text));
  }
}

/** Skip from '--' through the end of the current line in Lean 4 source. */
export function xacLeanSkipLineComment(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) === 10n)) {
    return al_wrap((i + 1n));
  } else {
    return xacLeanSkipLineComment(s, al_wrap((i + 1n)), n);
  }
}

/** Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth. */
export function xacLeanSkipBlockComment(s: string, i: bigint, n: bigint, depth: bigint): bigint {
  if (((i >= n) || (depth <= 0n))) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c === 47n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 45n))) {
      return xacLeanSkipBlockComment(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)));
    } else if (((c === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 47n))) {
      return xacLeanSkipBlockComment(s, al_wrap((i + 2n)), n, al_wrap((depth - 1n)));
    } else {
      return xacLeanSkipBlockComment(s, al_wrap((i + 1n)), n, depth);
    }
  }
}

/** Skip a double-quoted Lean 4 string literal, respecting backslash escapes. */
export function xacLeanSkipStr(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      return xacLeanSkipStr(s, al_wrap((i + 2n)), n);
    } else {
      return xacLeanSkipStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression. */
export function xacLeanSkipInterpStr(s: string, i: bigint, n: bigint): [boolean, bigint] {
  if ((i >= n)) {
    return cons(null, n);
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return cons(null, al_wrap((i + 1n)));
    } else if ((c === 92n)) {
      return xacLeanSkipInterpStr(s, al_wrap((i + 2n)), n);
    } else if ((c === 123n)) {
      return cons(true, al_wrap((i + 1n)));
    } else {
      return xacLeanSkipInterpStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#. */
export function xacLeanCountHashes(s: string, i: bigint, n: bigint, cnt: bigint): [bigint, bigint] {
  if (((i < n) && (al_at(s, i) === 35n))) {
    return xacLeanCountHashes(s, al_wrap((i + 1n)), n, al_wrap((cnt + 1n)));
  } else {
    return cons(cnt, i);
  }
}

/** Check whether the exact closing count of '#' characters immediately follows a raw string quote. */
export function xacLeanMatchHashesP(s: string, i: bigint, n: bigint, rem: bigint): boolean {
  if ((rem <= 0n)) {
    return true;
  } else if ((i >= n)) {
    return null;
  } else if ((al_at(s, i) === 35n)) {
    return xacLeanMatchHashesP(s, al_wrap((i + 1n)), n, al_wrap((rem - 1n)));
  } else {
    return null;
  }
}

/** Advance past a Lean 4 raw string literal matching its opening '#' count. */
export function xacLeanSkipRawStr(s: string, i: bigint, n: bigint, hashes: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else if (((al_at(s, i) === 34n) && al_truthy(xacLeanMatchHashesP(s, al_wrap((i + 1n)), n, hashes)))) {
    return al_wrap((al_wrap((i + 1n)) + hashes));
  } else {
    return xacLeanSkipRawStr(s, al_wrap((i + 1n)), n, hashes);
  }
}

/** Scan to the end of a Lean 4 identifier token starting at index i. */
export function xacLeanScanIdentEnd(s: string, i: bigint, n: bigint): bigint {
  if (((i < n) && al_truthy(xacLeanIdentCharP(al_at(s, i))))) {
    return xacLeanScanIdentEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/**
 * Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
 * to the (ok-flag . forms-or-message) convention used here.
 * the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
 */
export function xacLcFirst(msg: unknown): unknown {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try. */
export function xacParseLisp(src: string): XacResult<unknown> {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, al_at(r, 1n));
  } else {
    return cons(null, xacLcFirst(al_at(r, 1n)));
  }
}

/** Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR). */
export function xacIsWs(cc: bigint): boolean {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote). */
export function xacIsDelim(cc: bigint): boolean {
  return al_or(
    xacIsWs(cc),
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

/** Skip an Alien ';' line comment up to the next LF byte or end of buffer. */
export function xacSkipComment(s: string, idx: bigint, n: bigint): bigint {
  const nl = bytesFindByte(s, idx, 10n);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Skip an Alien double-quoted string literal, honoring backslash escapes. */
export function xacSkipStrBytes(s: string, idx: bigint, n: bigint): bigint {
  if ((idx >= n)) {
    return n;
  } else {
    const cc = al_at(s, idx);
    if ((cc === 34n)) {
      return al_wrap((idx + 1n));
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      return xacSkipStrBytes(s, al_wrap((idx + 2n)), n);
    } else {
      return xacSkipStrBytes(s, al_wrap((idx + 1n)), n);
    }
  }
}

/** Fold an ASCII uppercase byte (A-Z) to lowercase (a-z). */
export function xacAsciiTolower(c: bigint): bigint {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Test whether index i begins a case-insensitive delimiter-terminated 'defmacro' token. */
export function xacMatchDefmacroAtP(s: string, i: bigint, n: bigint): boolean {
  return (
    (al_wrap((i + 8n)) <= n)
      ? (
        (xacAsciiTolower(al_at(s, i)) === 100n)
          ? (
            (xacAsciiTolower(al_at(s, al_wrap((i + 1n)))) === 101n)
              ? (
                (xacAsciiTolower(al_at(s, al_wrap((i + 2n)))) === 102n)
                  ? (
                    (xacAsciiTolower(al_at(s, al_wrap((i + 3n)))) === 109n)
                      ? (
                        (xacAsciiTolower(al_at(s, al_wrap((i + 4n)))) === 97n)
                          ? (
                            (xacAsciiTolower(al_at(s, al_wrap((i + 5n)))) === 99n)
                              ? (
                                (xacAsciiTolower(al_at(s, al_wrap((i + 6n)))) === 114n)
                                  ? (
                                    (xacAsciiTolower(al_at(s, al_wrap((i + 7n)))) === 111n)
                                      ? ((al_wrap((i + 8n)) === n) ? true : xacIsDelim(al_at(s, al_wrap((i + 8n)))))
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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

/** Decode a backslash escape character inside a '|...|' escaped Alien symbol. */
export function xacBarUnescChar(c: bigint): bigint {
  if ((c === 110n)) {
    return 10n;
  } else if ((c === 116n)) {
    return 9n;
  } else if ((c === 114n)) {
    return 13n;
  } else if ((c === 34n)) {
    return 34n;
  } else if ((c === 92n)) {
    return 92n;
  } else {
    return c;
  }
}

/** Return the expected lowercase ASCII byte at position pos of the keyword 'defmacro'. */
export function xacDefmacroByte(pos: bigint): bigint {
  if ((pos === 0n)) {
    return 100n;
  } else if ((pos === 1n)) {
    return 101n;
  } else if ((pos === 2n)) {
    return 102n;
  } else if ((pos === 3n)) {
    return 109n;
  } else if ((pos === 4n)) {
    return 97n;
  } else if ((pos === 5n)) {
    return 99n;
  } else if ((pos === 6n)) {
    return 114n;
  } else if ((pos === 7n)) {
    return 111n;
  } else {
    return -1n;
  }
}

/** Scan a '|...|' escaped symbol to check whether its unescaped spelling is 'defmacro'. */
export function xacScanBarDefmacro(s: string, idx: bigint, n: bigint, pos: bigint, ok: boolean): [boolean, bigint] {
  if ((idx >= n)) {
    return cons(null, n);
  } else {
    const cc = al_at(s, idx);
    if ((cc === 124n)) {
      return cons((al_truthy(ok) ? al_bool((pos === 8n)) : null), al_wrap((idx + 1n)));
    } else if ((cc === 92n)) {
      if ((al_wrap((idx + 1n)) >= n)) {
        return cons(null, n);
      } else {
        const uc = xacBarUnescChar(al_at(s, al_wrap((idx + 1n))));
        const nok = (
          al_truthy(ok)
            ? (al_bool((pos < 8n)) && al_bool((xacAsciiTolower(uc) === xacDefmacroByte(pos))))
            : null
        );
        return xacScanBarDefmacro(s, al_wrap((idx + 2n)), n, al_wrap((pos + 1n)), nok);
      }
    } else {
      const nok = (
        al_truthy(ok)
          ? (al_bool((pos < 8n)) && al_bool((xacAsciiTolower(cc) === xacDefmacroByte(pos))))
          : null
      );
      return xacScanBarDefmacro(s, al_wrap((idx + 1n)), n, al_wrap((pos + 1n)), nok);
    }
  }
}

/** Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro token. */
export function xacMayHaveDefmacroLoop(s: string, i: bigint, n: bigint, prevDelim: boolean): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const cc = al_at(s, i);
    if ((cc === 59n)) {
      return xacMayHaveDefmacroLoop(s, xacSkipComment(s, al_wrap((i + 1n)), n), n, true);
    } else if ((cc === 34n)) {
      return xacMayHaveDefmacroLoop(s, xacSkipStrBytes(s, al_wrap((i + 1n)), n), n, true);
    } else if ((al_truthy(prevDelim) && (cc === 124n))) {
      const res = xacScanBarDefmacro(s, al_wrap((i + 1n)), n, 0n, true);
      if (al_truthy(head(res))) {
        return true;
      } else {
        return xacMayHaveDefmacroLoop(s, tail(res), n, true);
      }
    } else if (al_truthy(xacIsDelim(cc))) {
      return xacMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, true);
    } else if ((al_truthy(prevDelim) && al_truthy(xacMatchDefmacroAtP(s, i, n)))) {
      return true;
    } else {
      return xacMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, null);
    }
  }
}

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
export function xacSkipShebang(s: string, n: bigint): bigint {
  if (((n >= 2n) && (al_at(s, 0n) === 35n) && (al_at(s, 1n) === 33n))) {
    const nl = bytesFindByte(s, 2n, 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return al_wrap((nl + 1n));
    }
  } else {
    return 0n;
  }
}

/** Conservative fast check determining whether a source file may contain a defmacro form needing expansion. */
export function xacMayHaveDefmacroP(s: unknown): boolean {
  if ((s === null)) {
    return null;
  } else {
    const n = al_len(s);
    return xacMayHaveDefmacroLoop(s, xacSkipShebang(s, n), n, true);
  }
}

/** Check the CLI and environment bypasses before looking at the cache filesystem. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroCacheEnabledP(opts: XacOpts): boolean {
  return (
    al_bool((!al_truthy(opts.get("no-macro-cache")))) &&
    (
      al_bool((!(al_equal(xacGetenv("ALIEN_NO_MACRO_CACHE"), "1")))) &&
      (
        al_bool((!(al_equal(xacGetenv("ALIEN_NO_DERIVED_CACHE"), "1")))) &&
        al_bool((!(al_equal(xacGetenv("ALIEN_SCRIPT_NO_CACHE"), "1"))))
      )
    )
  );
}

/** Treat an empty override as unset so cache directory precedence is unambiguous. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroCacheEnv(name: string): unknown {
  const value = xacGetenv(name);
  if ((al_truthy(value) && (al_len(value) > 0n))) {
    return value;
  } else {
    return null;
  }
}

/** Select an absolute cache path and whether its managed immediate parent may be created. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroCacheRoot(): unknown {
  const direct = xacMacroCacheEnv("ALIEN_MACRO_CACHE");
  if (al_truthy(direct)) {
    if (al_truthy(xacAbsPathP(direct))) {
      return cons(direct, null);
    } else {
      return null;
    }
  } else {
    const derived = xacMacroCacheEnv("ALIEN_DERIVED_CACHE");
    if (al_truthy(derived)) {
      if (al_truthy(xacAbsPathP(derived))) {
        return cons(xacPathJoin(derived, "macros"), true);
      } else {
        return null;
      }
    } else {
      const xdg = xacMacroCacheEnv("XDG_CACHE_HOME");
      if (al_truthy(xacAbsPathP(xdg))) {
        return cons(xacPathJoin(xdg, "alien-macros"), null);
      } else {
        const home = xacMacroCacheEnv("HOME");
        if (al_truthy(xacAbsPathP(home))) {
          return cons(xacPathJoin(home, ".cache/alien-macros"), true);
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Linux only exposes mode through sys-lstat. Without DAC bypass, successful search of
 * a mode-0700 directory proves ownership (POSIX ACL masks also exclude group/named users).
 */
// local
/** @caps (!fs-ro !try) */
function xacMacroCacheDacP(): boolean {
  const r = xaTry(
    (() => {
      return readFile("/proc/self/status");
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    const s = al_at(r, 1n);
    const i = stringFind(s, "\nCapEff:\t", 0n);
    const end = ((i < 0n) ? -1n : bytesFindByte(s, al_wrap((i + 9n)), 10n));
    return (
      (end === al_wrap((i + 25n)))
        ? (
          (i >= 0n)
            ? (() => {
              const c = al_at(s, al_wrap((end - 1n)));
              return (
                al_bool((c === 48n)) ||
                (al_bool((c === 49n)) || (al_bool((c === 56n)) || al_bool((c === 57n))))
              );
            })()
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * Verify every directory component, returning the first missing path if safe to create.
 * A standard sticky temp directory must be followed by a private, searchable directory.
 */
// local
/** @caps (!fs-ro !try) */
function xacMacroDirState(parent: string, segs: XacStrList, sticky: boolean): unknown {
  const dir = xacPathJoin(parent, head(segs));
  const st = xacTryLstat(dir);
  if ((st === null)) {
    return dir;
  } else {
    const mode = nth(2n, st);
    if ((!(al_truthy(nth(3n, st))))) {
      return sym("unsafe");
    } else if (((al_truthy(sticky) || (tail(segs) === null)) &&
      (!(((mode & 4095n) === 448n) && al_truthy(xacTryLstat((dir + "/."))))))) {
      return sym("unsafe");
    } else if ((tail(segs) === null)) {
      return sym("ready");
    } else if (((mode & 18n) === 0n)) {
      return xacMacroDirState(dir, tail(segs), null);
    } else if (((al_equal(dir, "/tmp") || al_equal(dir, "/var/tmp") || al_equal(dir, "/dev/shm")) &&
      (!((mode & 512n) === 0n)) &&
      al_truthy(xacProtectedSymlinksP()))) {
      return xacMacroDirState(dir, tail(segs), true);
    } else {
      return sym("unsafe");
    }
  }
}

/** Create one component at a time; never chmod or mark an existing user directory. */
// local
/** @caps !exec */
function xacMacroCreateDir(dir: string, leaf: boolean): unknown {
  return sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin:/usr/local/bin; unset -f mkdir chmod printf 2>/dev/null; umask 077; if mkdir -- \"$1\"; then chmod -- 00700 \"$1\" 2>/dev/null || chmod -- 0700 \"$1\" || exit; if [ \"$2\" = yes ]; then printf '%s\\n' 'Alien macro cache' > \"$1/.alien-cache-marker\"; fi; fi",
      "_",
      dir,
      (al_truthy(leaf) ? "yes" : "no")
    ],
    ""
  );
}

/** Only create the leaf and, for a managed path, its immediate parent. Recheck after each creation. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroEnsureDir(dir: string, segs: XacStrList, makeParent: boolean): unknown {
  const state = xacMacroDirState("/", segs, null);
  if (al_eq(state, sym("ready"))) {
    return dir;
  } else if (al_equal(state, dir)) {
    xaTry(
      (() => {
        return xacMacroCreateDir(dir, true);
      })
    );
    if (al_eq(xacMacroDirState("/", segs, null), sym("ready"))) {
      return dir;
    } else {
      return null;
    }
  } else if ((al_truthy(makeParent) && al_equal(state, xacPathParent(dir)))) {
    xaTry(
      (() => {
        return xacMacroCreateDir(state, null);
      })
    );
    return xacMacroEnsureDir(dir, segs, null);
  } else {
    return null;
  }
}

/** Return a private, searchable cache directory or nil. Unsafe and unsupported hosts miss silently. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroCacheDir(opts: XacOpts): unknown {
  if ((!al_truthy(xacMacroCacheEnabledP(opts)))) {
    return null;
  } else {
    const root = xacMacroCacheRoot();
    const abs_2 = (al_truthy(root) ? head(root) : null);
    const segs = (al_truthy(abs_2) ? xacSplitPathSegs(abs_2) : null);
    if ((al_truthy(segs) &&
      (!al_truthy(xacHasBadPathCtrlP(abs_2))) &&
      (!al_truthy(xacHasDotSegP(segs))) &&
      al_truthy(xacMacroCacheDacP()))) {
      return xacMacroEnsureDir(("/" + stringJoin(segs, "/")), segs, tail(root));
    } else {
      return null;
    }
  }
}

/** Encode a raw SHA-256 digest as 64 lowercase hexadecimal bytes for filenames and sidecars. */
// local
function xacMacroHexLoop(raw: string, i: bigint, acc: XacStrList): string {
  if ((i === 32n)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = al_at(raw, i);
    return xacMacroHexLoop(raw, al_wrap((i + 1n)), cons(xacHexNibble((b & 15n)), cons(xacHexNibble((b >> 4n)), acc)));
  }
}

/** Format the SHA-256 of source bytes without delegating to a subprocess. */
// local
function xacMacroDigest(src: string): string {
  return xacMacroHexLoop(sha256(src), 0n, null);
}

/** Test whether `s` is exactly 64 lowercase hexadecimal digits (`0-9a-f`). */
// local
function xacMacroHex64Loop(s: string, i: bigint): boolean {
  if ((i === 64n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if ((((c >= 48n) && (c <= 57n)) || ((c >= 97n) && (c <= 102n)))) {
      return xacMacroHex64Loop(s, al_wrap((i + 1n)));
    } else {
      return null;
    }
  }
}

/** Stat metadata for large (>256 KiB) compiler binaries capturing device, inode, size, mtime/ctime (ns on Linux), and mode. */
// local
/** @caps (!fs-ro !exec !try) */
function xacMacroCompilerStatFp(path: string): unknown {
  const ex = (
    al_truthy(xacHostIsMacosP())
      ? sysExec(["/usr/bin/stat", "-L", "-f", "%d:%i:%z:%m:%c:%Xp", "--", path], "")
      : sysExec(["/usr/bin/stat", "-Lc", "%d:%i:%s:%y:%z:%f", "--", path], "")
  );
  const fp = xacTrim(nth(1n, ex));
  if (((head(ex) === 0n) && (al_len(fp) > 0n))) {
    return fp;
  } else {
    return null;
  }
}

/** Read a verified private 64-hex cached compiler SHA-256 sidecar, or nil on miss/corruption. */
// local
/** @caps (!fs-ro !try) */
function xacMacroReadCompSha(cf: string): unknown {
  const st = xacTryLstat(cf);
  if ((al_truthy(st) && (nth(2n, st) === 33152n) && (head(st) === 64n))) {
    const r = xaTry(
      (() => {
        return readFile(cf);
      })
    );
    if ((al_eq(al_at(r, 0n), sym("ok")) &&
      stringp(al_at(r, 1n)) &&
      (al_len(al_at(r, 1n)) === 64n) &&
      al_truthy(xacMacroHex64Loop(al_at(r, 1n), 0n)))) {
      return al_at(r, 1n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Collect `comp_<64hex>.sha256` sidecar filenames in the macro cache dir for bounded pruning. */
// local
function xacMacroCompFiles(names: XacStrList, acc: XacStrList): XacStrList {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const ok = (
      (al_len(name) === 76n)
        ? (
          al_truthy(xacStartsWithP(name, "comp_"))
            ? (
              al_truthy(xacStrEndsWithP(name, ".sha256"))
                ? xacMacroHex64Loop(al_sub(name, 5n, 69n), 0n)
                : null
            )
            : null
        )
        : null
    );
    return xacMacroCompFiles(tail(names), (al_truthy(ok) ? cons(name, acc) : acc));
  }
}

/** Unlink excess `comp_*.sha256` sidecars beyond the small per-directory cap, never removing `keep`. */
// local
/** @caps !fs */
function xacMacroPruneCompLoop(dir: string, files: XacStrList, keep: string, excess: bigint): unknown {
  if (((files === null) || (excess <= 0n))) {
    return null;
  } else {
    const p = xacPathJoin(dir, head(files));
    const rm = (al_equal(p, keep) ? 0n : (al_truthy(sysUnlink(p)) ? 1n : 0n));
    return xacMacroPruneCompLoop(dir, tail(files), keep, al_wrap((excess - rm)));
  }
}

/** Atomically publish a cached compiler SHA-256 sidecar (mode 0600) and cap total `comp_*.sha256` files at 16. */
// local
/** @caps (!fs !try) */
function xacMacroPublishCompSha(dir: string, cf: string, digest: string): unknown {
  const id = xacReadProcUuid();
  if (al_truthy(id)) {
    const tmp = xacPathJoin(dir, (".tmp." + id + ".sha256"));
    const _ = xaTry(
      (() => {
        if ((al_truthy(bytesWriteFile(digest, tmp, 384n)) && al_truthy(sysRename(tmp, cf)))) {
          const cfs = xacMacroCompFiles(sysReaddir(dir), null);
          const n = al_len(cfs);
          if ((n > 16n)) {
            return xacMacroPruneCompLoop(dir, cfs, cf, al_wrap((n - 16n)));
          } else {
            return null;
          }
        } else {
          return null;
        }
      })
    );
    sysUnlink(tmp);
    return null;
  } else {
    return null;
  }
}

/**
 * Hash small compilers/wrappers (<=256 KiB) directly in-process with zero forks; cache full SHA-256 of larger
 * binaries (<=64 MiB) in a private `comp_*.sha256` sidecar keyed by `(path, dev:ino:size:mtime_ns:ctime_ns:mode)`.
 */
// local
/** @caps (!fs !exec !try) */
function xacMacroCompilerDigest(dir: string, path: string, size: bigint): unknown {
  const r = xaTry(
    (() => {
      if ((size <= 262144n)) {
        const body = readFile(path);
        if ((al_len(body) === size)) {
          return xacMacroDigest(body);
        } else {
          return null;
        }
      } else {
        const sfp = xacMacroCompilerStatFp(path);
        if ((sfp === null)) {
          return null;
        } else if ((size > 67108864n)) {
          return ("stat:" + sfp);
        } else {
          const cf = xacPathJoin(dir, ("comp_" + xacMacroDigest(("comp-sha-v1\n" + path + "\n" + sfp)) + ".sha256"));
          const hit = xacMacroReadCompSha(cf);
          if (stringp(hit)) {
            return hit;
          } else {
            const body = readFile(path);
            if (((al_len(body) === size) && al_equal(sfp, xacMacroCompilerStatFp(path)))) {
              const h = xacMacroDigest(body);
              xacMacroPublishCompSha(dir, cf, h);
              return h;
            } else {
              return null;
            }
          }
        }
      }
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Bind both tiers to the resolved compiler's stat tuple and full content fingerprint. Failed probes bypass caching. */
// local
/** @caps (!fs !exec !try) */
function xacMacroContext(opts: XacOpts, compiler: string): unknown {
  const dir = xacMacroCacheDir(opts);
  const path = (al_truthy(dir) ? xacRealpath(compiler) : null);
  const st = (al_truthy(path) ? xacTryStat(path) : null);
  const digest = (al_truthy(xacStatRegularP(st)) ? xacMacroCompilerDigest(dir, path, head(st)) : null);
  if ((al_truthy(digest) && al_equal(st, xacTryStat(path)))) {
    return cons(dir, formatSexp([path, st, digest]));
  } else {
    return null;
  }
}

/** Invalidate pre-fix cache entries while keeping whole-program and private-module namespaces distinct. */
// local
function xacMacroKey(ctx: unknown, kind: string, src: string): string {
  return xacMacroDigest(((al_equal(kind, "prog") ? "alien-macro-cache-v4\n" : "alien-macro-cache-v5\n") + kind + "\n" + tail(ctx) + "\n" + src));
}

/** Give an entry's payload and sidecar the same basename. */
// local
function xacMacroEntry(ctx: unknown, kind: string, key: string): string {
  return xacPathJoin(head(ctx), (kind + "_" + key));
}

/** Verify a private regular payload and its exact digest; return bytes, never an unchecked path. */
// local
/** @caps (!fs-ro !try) */
function xacMacroRead(entry: string): unknown {
  const src = (entry + ".aln");
  const sum_2 = (entry + ".sha256");
  const ss = xacTryLstat(sum_2);
  const ps = ((al_truthy(ss) && (nth(2n, ss) === 33152n) && (head(ss) === 64n)) ? xacTryLstat(src) : null);
  if ((al_truthy(ps) && (nth(2n, ps) === 33152n) && (head(ps) <= 33554432n))) {
    const r = xaTry(
      (() => {
        const body = readFile(src);
        if (al_equal(readFile(sum_2), xacMacroDigest(body))) {
          return body;
        } else {
          return null;
        }
      })
    );
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return al_at(r, 1n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Identify only entries in this cache's namespace for best-effort bounded pruning. */
// local
function xacMacroPruneStems(names: XacStrList, acc: XacStrList): XacStrList {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const n = al_len(name);
    const suffix = (al_truthy(xacStrEndsWithP(name, ".aln")) ? 4n : (al_truthy(xacStrEndsWithP(name, ".sha256")) ? 7n : 0n));
    const stem = al_sub(name, 0n, al_wrap((n - suffix)));
    const valid = (
      (suffix > 0n)
        ? (
          al_truthy(al_or(
            ((al_len(stem) === 68n) ? xacStartsWithP(stem, "mod_") : null),
            () => (
              (al_len(stem) === 69n)
                ? al_or(xacStartsWithP(stem, "skip_"), () => xacStartsWithP(stem, "prog_"))
                : null
            )
          ))
            ? xacUuidCharsP(stem, al_wrap((al_len(stem) - 64n)), al_len(stem))
            : null
        )
        : null
    );
    return xacMacroPruneStems(tail(names), (al_truthy(valid) ? cons(stem, acc) : acc));
  }
}

/** Remove cache pairs when the number of artifact files exceeds twice the entry budget. */
// local
/** @caps !fs */
function xacMacroPruneLoop(dir: string, stems: XacStrList, keep: string, excess: bigint): unknown {
  if (((stems === null) || (excess <= 0n))) {
    return null;
  } else {
    const entry = xacPathJoin(dir, head(stems));
    const removed = (
      al_equal(entry, keep)
        ? 0n
        : al_wrap(((al_truthy(sysUnlink((entry + ".aln"))) ? 1n : 0n) + (al_truthy(sysUnlink((entry + ".sha256"))) ? 1n : 0n)))
    );
    return xacMacroPruneLoop(dir, tail(stems), keep, al_wrap((excess - removed)));
  }
}

/** Reap only regular staging files in our namespace that predate this publication by at least a day. */
// local
/** @caps (!fs !try) */
function xacMacroPruneTemps(dir: string, names: XacStrList, cutoff: bigint): unknown {
  if ((names === null)) {
    return null;
  } else {
    const name = head(names);
    const n = al_len(name);
    const end = (al_truthy(xacStrEndsWithP(name, ".aln")) ? al_wrap((n - 4n)) : (al_truthy(xacStrEndsWithP(name, ".sha256")) ? al_wrap((n - 7n)) : 0n));
    if (((end >= 41n) &&
      (end <= 69n) &&
      al_truthy(xacStartsWithP(name, ".tmp.")) &&
      al_truthy(xacUuidCharsP(name, 5n, end)))) {
      const path = xacPathJoin(dir, name);
      const st = xacTryLstat(path);
      if ((al_truthy(xacStatRegularP(st)) && (nth(1n, st) < cutoff))) {
        sysUnlink(path);
      }
    }
    return xacMacroPruneTemps(dir, tail(names), cutoff);
  }
}

/** Publish checked pairs atomically. A corrupt pair is replaced, not unlinked by racing readers. */
// local
/** @caps (!fs !try) */
function xacMacroPublish(ctx: unknown, entry: string, body: string): unknown {
  const id = ((al_len(body) <= 33554432n) ? xacReadProcUuid() : null);
  if (al_truthy(id)) {
    const dir = head(ctx);
    const tmp = xacPathJoin(dir, (".tmp." + id));
    const s = (tmp + ".sha256");
    const p = (tmp + ".aln");
    const _ = xaTry(
      (() => {
        if ((al_truthy(bytesWriteFile(xacMacroDigest(body), s, 384n)) &&
          al_truthy(bytesWriteFile(body, p, 384n)) &&
          al_truthy(sysRename(s, (entry + ".sha256"))) &&
          al_truthy(sysRename(p, (entry + ".aln"))))) {
          const names = sysReaddir(dir);
          const published = xacTryLstat((entry + ".aln"));
          const stems = xacMacroPruneStems(names, null);
          const n = al_len(stems);
          if (al_truthy(published)) {
            xacMacroPruneTemps(dir, names, (nth(1n, published) - 86400n));
          }
          if ((n > 1024n)) {
            return xacMacroPruneLoop(dir, stems, entry, al_wrap((n - 1024n)));
          } else {
            return null;
          }
        } else {
          return null;
        }
      })
    );
    sysUnlink(s);
    sysUnlink(p);
    return null;
  } else {
    return null;
  }
}

/** Delete only private staging files or directories. Cache entries are never passed to cleanup. */
// local
/** @caps (!fs !exec !try) */
function xacCleanupSourceStage(pair: unknown): unknown {
  if (al_truthy(pair)) {
    const tok = head(pair);
    if (al_eq(tok, sym("file"))) {
      const _ = xaTry(
        (() => {
          return sysUnlink(tail(pair));
        })
      );
      return null;
    } else {
      return xacRmTempDir(tok);
    }
  } else {
    return null;
  }
}

/** Snapshot source in private staging so a later cache replacement or prune cannot change compiler input. */
// local
/** @caps (!fs !exec !try) */
function xacStageSource(src: string): XacResult<unknown> {
  const sf = xacAllocStagingFile(xacTmpBase(), src);
  if (al_truthy(sf)) {
    return cons(true, sf);
  } else {
    return xacLetOkWith(e(cons(null, e)), dir(xacMktempDir("xa_cli_src"))(), (() => {
      const path = xacPathJoin(dir, "source.aln");
      const r = xaTry(
        (() => {
          return bytesWriteFile(src, path, 384n);
        })
      );
      if (al_eq(al_at(r, 0n), sym("ok"))) {
        return cons(true, cons(dir, path));
      } else {
        xacRmTempDir(dir);
        return cons(null, "cannot write temporary source");
      }
    })());
  }
}

/** Run the native pure macro expander, preserving the subprocess's status and diagnostics. */
// local
/** @caps !exec */
function xacMacroRun(runner: unknown, entry: string, path: string): unknown {
  return sysExec(append(head(runner), [tail(runner), "--call", entry, "--aln-file-arg", path, "--raw"]), "");
}

/** Expand the exact bytes used as the cache key, not an input path that may have changed. */
// local
/** @caps (!fs !exec !try) */
function xacMacroRunSnapshot(runner: unknown, entry: string, src: string): unknown {
  const st = xacStageSource(src);
  if (al_truthy(head(st))) {
    const pair = tail(st);
    const r = xaTry(
      (() => {
        return xacMacroRun(runner, entry, tail(pair));
      })
    );
    xacCleanupSourceStage(pair);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return al_at(r, 1n);
    } else {
      return [1n, "", formatSexp(al_at(r, 1n))];
    }
  } else {
    return [1n, "", tail(st)];
  }
}

/**
 * Return the cached whole-program expansion or expand/publish an exact snapshot on a miss. An expansion the
 * compiler marked non-cacheable (a module program whose flattened text drops module privacy) is never published,
 * so a later build compiles the original source instead of reusing privacy-losing text.
 */
// local
/** @caps (!fs !exec !try) */
function xacMacroProgram(runner: unknown, ctx: unknown, path: string, src: string): unknown {
  if ((ctx === null)) {
    return xacMacroRun(runner, "xa-expand-program-source", path);
  } else {
    const entry = xacMacroEntry(ctx, "prog", xacMacroKey(ctx, "prog", src));
    const hit = xacMacroRead(entry);
    if (stringp(hit)) {
      return [0n, hit, ""];
    } else {
      const r = xacMacroRunSnapshot(runner, "xa-expand-program-source", src);
      if (((nth(0n, r) === 0n) && (!(al_truthy(xacMacroNocacheP(nth(1n, r))))))) {
        xacMacroPublish(ctx, entry, nth(1n, r));
      }
      return r;
    }
  }
}

/** Whether an expansion carries the compiler's non-cacheable marker line. */
// local
function xacMacroNocacheP(txt: string): boolean {
  return stringEqAt(txt, 0n, ";; xa-mod-flat:");
}

/** Release the staging snapshot of an expansion. It never points at a cache entry. */
/** @caps (!fs !exec !try) */
export function xacCleanupMac(mpair: unknown): unknown {
  return xacCleanupSourceStage(mpair);
}

/** Check whether any top-level form in `forms` is a surviving `(defmacro ...)`. */
// local
function xacFormsHaveDefmacroP(forms: unknown): boolean {
  if ((!pairp(forms))) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "defmacro"))) {
      return true;
    } else {
      return xacFormsHaveDefmacroP(tail(forms));
    }
  }
}

/** Detect surviving top-level `defmacro` forms in an expanded payload so compile/JIT never runs a spurious second pass. */
// local
function xacExpandedHasDefmacroP(txt: string): boolean {
  return (
    al_truthy(xacMayHaveDefmacroP(txt))
      ? (() => {
        const r = xacParseLisp(txt);
        if (al_truthy(head(r))) {
          return xacFormsHaveDefmacroP(tail(r));
        } else {
          return true;
        }
      })()
      : null
  );
}

/** For compile/JIT, only split out expansion when caching is available. Tooling must expand even without it. */
// local
/** @caps (!fs !exec !try) */
function xacExpandMacroInput(opts: XacOpts, runner: unknown, srcPath: string, src: string, bundle: unknown, required: boolean): XacTagged<unknown> {
  const ctx = (al_truthy(bundle) ? al_at(head(bundle), 1n) : xacMacroContext(opts, tail(runner)));
  if ((al_truthy(ctx) || al_truthy(required))) {
    const r = xacMacroProgram(runner, ctx, srcPath, src);
    if ((nth(0n, r) === 0n)) {
      if (((!al_truthy(required)) &&
        (al_truthy(xacExpandedHasDefmacroP(nth(1n, r))) || al_truthy(xacMacroNocacheP(nth(1n, r)))))) {
        return cons(sym("direct"), srcPath);
      } else {
        return xacLetOkWith(e((al_truthy(required) ? cons(sym("err"), e) : cons(sym("direct"), srcPath))), (stage(xacStageSource(nth(1n, r))))(), cons(sym("expanded"), stage));
      }
    } else if (al_truthy(required)) {
      return cons(sym("err"), xacPickErrMsg(nth(1n, r), nth(2n, r), "macro expansion failed"));
    } else {
      return cons(sym("direct"), srcPath);
    }
  } else {
    return cons(sym("direct"), srcPath);
  }
}

/** Reuse the validated compiler when the bundler already resolved it for Tier 1. */
// local
/** @caps (!fs-ro !exec !try) */
function xacBundleCompiler(opts: XacOpts, selfDir: string, bundle: unknown): XacResult<string> {
  const runner = (al_truthy(bundle) ? al_at(head(bundle), 2n) : null);
  if (al_truthy(runner)) {
    return cons(true, tail(runner));
  } else {
    return xacResolveCompiler(opts, selfDir);
  }
}

/** Expand likely macro sources for tooling; return tagged read failures for the caller's bundle cleanup. */
/** @caps (!fs !exec !try) */
export function xacMaybeExpandMacros(opts: XacOpts, selfDir: string, srcPath: string, bundle: unknown): XacTagged<unknown> {
  const r = xaTry(
    (() => {
      return readFile(srcPath);
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return cons(sym("err"), formatSexp(al_at(r, 1n)));
  } else if ((!(al_truthy(xacMayHaveDefmacroP(al_at(r, 1n)))))) {
    return cons(sym("direct"), srcPath);
  } else {
    return xacLetOkWith(e(cons(sym("err"), e)), (compiler(xacBundleCompiler(opts, selfDir, bundle)))(), xacExpandMacroInput(opts, cons(null, compiler), srcPath, al_at(r, 1n), bundle, true));
  }
}

/** Skip expansion when the source has no macro token. Report required reads as tagged errors so callers can clean up. */
// local
/** @caps (!fs !exec !try) */
function xacMacroSourceInput(opts: XacOpts, runner: unknown, srcPath: string, bundle: unknown, required: boolean): XacTagged<unknown> {
  const r = xaTry(
    (() => {
      return readFile(srcPath);
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    if (al_truthy(required)) {
      return cons(sym("err"), formatSexp(al_at(r, 1n)));
    } else {
      return cons(sym("direct"), srcPath);
    }
  } else if (al_truthy(xacMayHaveDefmacroP(al_at(r, 1n)))) {
    return xacExpandMacroInput(opts, runner, srcPath, al_at(r, 1n), bundle, required);
  } else {
    return cons(sym("direct"), srcPath);
  }
}

/** Opportunistically expand for compile/JIT, falling back to the original compiler path after a failed cache probe. */
// local
/** @caps (!fs !exec !try) */
function xacMacroCompileInput(opts: XacOpts, runner: unknown, srcPath: string, bundle: unknown): XacTagged<unknown> {
  if (al_truthy(xacMacroCacheEnabledP(opts))) {
    const r = xaTry(
      (() => {
        return xacMacroSourceInput(opts, runner, srcPath, bundle, null);
      })
    );
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return al_at(r, 1n);
    } else {
      return cons(sym("direct"), srcPath);
    }
  } else {
    return cons(sym("direct"), srcPath);
  }
}

/** Find the first active CLI option key in ks rejected by a mode's allowed-key predicate. */
export function xacFindBadOptKey(ks: XacStrList, opts: XacOpts, allowedP: ((a0: string) => boolean)): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const k = head(ks);
    if (((!(opts.get(k) === null)) && (!al_truthy(allowedP(k))))) {
      return k;
    } else {
      return xacFindBadOptKey(tail(ks), opts, allowedP);
    }
  }
}

/** Whitelist option keys permitted alongside --expand-macros. */
export function xacExpandMacrosAllowedKeyP(k: string): boolean {
  return (
    al_equal(k, "lean-out-flag") ||
    (
      al_equal(k, "expand-macros") ||
      (
        al_equal(k, "file") ||
        (
          al_equal(k, "orig-file") ||
          (
            al_equal(k, "lean-out") ||
            (
              al_equal(k, "compiler") ||
              (
                al_equal(k, "lib-dir") ||
                (al_equal(k, "no-macro-cache") || (al_equal(k, "json") || al_equal(k, "assemble")))
              )
            )
          )
        )
      )
    )
  );
}

/** Find the first active CLI option key incompatible with --expand-macros. */
export function xacExpandMacrosBadKey(ks: XacStrList, opts: XacOpts): unknown {
  return xacFindBadOptKey(ks, opts, xacExpandMacrosAllowedKeyP);
}

/** Validate that --expand-macros is not combined with conflicting flags. */
export function xacExpandMacrosConflictErr(opts: XacOpts): unknown {
  const badk = xacExpandMacrosBadKey(mapKeys(opts), opts);
  if ((badk === null)) {
    return null;
  } else {
    return ("--expand-macros cannot be combined with " + xacFlagForKey(opts, badk));
  }
}

/** Guard --out for --expand-macros/--emit-air against control chars, symlinks, input aliasing, and directories. */
/** @caps (!fs-ro !exec !try) */
export function xacValidateExpandOut(opts: XacOpts, outP: unknown, compiler: string): unknown {
  if ((outP === null)) {
    return null;
  } else if (((al_len(outP) === 0n) || al_truthy(xacHasBadPathCtrlP(outP)))) {
    return ("invalid --out path: " + outP);
  } else {
    const shit = xacPathSymlinkHit(outP);
    if ((!(shit === null))) {
      return ("Security error: refusing symlinked --out path: " + shit);
    } else if (al_truthy(xacBuildOutputAliasP(opts, outP, compiler))) {
      return "output aliases a compiler input";
    } else if (al_truthy((() => {
      const st = xacTryStat(outP);
      return (al_truthy(st) ? nth(3n, st) : null);
    })())) {
      return ("--out path is a directory: " + outP);
    } else {
      return null;
    }
  }
}

/** Handle --expand-macros: bundle imports, run xa-expand-program-source in the compiler, and emit to stdout or --out. */
/** @caps (!io !fs !exec !try) */
export function xacDoExpandMacros(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fileP = opts.get("file");
  const confErr = xacExpandMacrosConflictErr(opts);
  if ((!(confErr === null))) {
    return xacErrOpts(opts, "expand-macros", confErr, 1n, t0);
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "expand-macros", "--expand-macros requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "expand-macros", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(e(xacErrOpts(opts, "expand-macros", e, 1n, t0)), sym("bundled"), workPath, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetOkWith(e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "expand-macros", e, 1n, t0);
      })()
    ), (compiler(xacBundleCompiler(opts, selfDir, bpair)))(), (() => {
      const outP = opts.get("lean-out");
      const oerr = xacValidateExpandOut(opts, outP, compiler);
      if ((!(oerr === null))) {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "expand-macros", oerr, 1n, t0);
      } else {
        const probe = xaTry(
          (() => {
            const src = readFile(workPath);
            const ctx = (
              al_truthy(bpair)
                ? al_at(head(bpair), 1n)
                : (al_truthy(xacMayHaveDefmacroP(src)) ? xacMacroContext(opts, compiler) : null)
            );
            return xacMacroProgram(cons(null, compiler), ctx, workPath, src);
          })
        );
        const ex = (al_eq(al_at(probe, 0n), sym("ok")) ? al_at(probe, 1n) : [1n, "", formatSexp(al_at(probe, 1n))]);
        const rc = nth(0n, ex);
        const out = nth(1n, ex);
        const err = nth(2n, ex);
        const nrc = xacNormRc(rc);
        xacCleanupBundle(bpair);
        if ((!(rc === 0n))) {
          if (al_truthy(opts.get("json"))) {
            return xacEmitJsonErr("expand-macros", xacPickErrMsg(out, err, "macro expansion failed"), nrc, t0);
          } else {
            xacForwardIo(out, err);
            return nrc;
          }
        } else {
          const outTxt = (((al_len(out) > 0n) && (!(al_at(out, -1n) === 10n))) ? (out + "\n") : out);
          const wres = (
            (outP === null)
              ? [sym("ok"), null]
              : xaTry(
                (() => {
                  return writeFile(outP, outTxt);
                })
              )
          );
          if ((!(al_eq(al_at(wres, 0n), sym("ok"))))) {
            return xacErrOpts(opts, "expand-macros", ("cannot write --out file " + outP + ": " + (stringp(al_at(wres, 1n)) ? al_at(wres, 1n) : formatSexp(al_at(wres, 1n)))), 1n, t0);
          } else if (al_truthy(opts.get("json"))) {
            print(
              bytesConcat(
                [
                  "{\"ok\":true,\"stage\":\"expand-macros\",\"file\":",
                  xacJsonStr(xacOrigLabel(opts, "file")),
                  ((outP === null) ? (",\"stdout\":" + xacJsonStr(out)) : (",\"out\":" + xacJsonStr(outP))),
                  ",\"rc\":0,\"ms\":",
                  xacFormatMs((sysTimeNs() - t0)),
                  "}"
                ]
              )
            );
            return 0n;
          } else {
            if ((outP === null)) {
              xacForwardIo(out, err);
            }
            return 0n;
          }
        }
      }
    })()));
  }
}

/** Whitelist option keys permitted alongside --emit-air / --emit-air-l. */
export function xacEmitAirAllowedKeyP(k: string): boolean {
  return (
    al_equal(k, "lean-out-flag") ||
    (
      al_equal(k, "lean-out") ||
      (
        al_equal(k, "emit-air") ||
        (
          al_equal(k, "emit-air-l") ||
          (
            al_equal(k, "no-macro-cache") ||
            (
              al_equal(k, "file") ||
              (
                al_equal(k, "orig-file") ||
                (
                  al_equal(k, "compiler") ||
                  (
                    al_equal(k, "lib-dir") ||
                    (
                      al_equal(k, "caps") ||
                      (
                        al_equal(k, "shake") ||
                        (
                          al_equal(k, "no-shake") ||
                          (
                            al_equal(k, "o2") ||
                            (
                              al_equal(k, "o1-set") ||
                              (al_equal(k, "strict-types") || (al_equal(k, "json") || al_equal(k, "assemble")))
                            )
                          )
                        )
                      )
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

/** Find the first active CLI option key incompatible with --emit-air / --emit-air-l. */
export function xacEmitAirBadKey(ks: XacStrList, opts: XacOpts): unknown {
  return xacFindBadOptKey(ks, opts, xacEmitAirAllowedKeyP);
}

/** Reject mutually exclusive or unsupported flag combinations with --emit-air / --emit-air-l. */
export function xacEmitAirConflictErr(opts: XacOpts): unknown {
  if ((al_truthy(opts.get("emit-air")) && al_truthy(opts.get("emit-air-l")))) {
    return "--emit-air and --emit-air-l are mutually exclusive";
  } else if ((!(opts.get("manifest") === null))) {
    return "--emit-air/--emit-air-l does not support --aln-manifest (use --file <path>)";
  } else if (al_truthy(xacHasBadCtrlP(opts.get("caps")))) {
    return "unsafe control character in --caps";
  } else {
    const badk = xacEmitAirBadKey(mapKeys(opts), opts);
    if ((badk === null)) {
      return null;
    } else {
      return ((al_truthy(opts.get("emit-air-l")) ? "--emit-air-l" : "--emit-air") + " cannot be combined with " + xacFlagForKey(opts, badk));
    }
  }
}

/** Serialize caps, shake, and O2 options into the S-expression arg list for AIR text emission. */
export function xacEmitAirArgsStr(opts: XacOpts): string {
  const capsStr = al_map_get_or(opts, "caps", "all");
  return ("(" + xacLispStr(capsStr) + " " + (al_truthy(opts.get("shake")) ? "t " : "nil ") + (al_truthy(opts.get("o2")) ? "t)" : "nil)"));
}

/** Handle --emit-air and --emit-air-l: bundle imports, invoke the compiler's AIR text emitter, and write stdout or --out. */
/** @caps (!io !fs !exec !try) */
export function xacDoEmitAir(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const isL = opts.get("emit-air-l");
  const stage = (al_truthy(isL) ? "emit-air-l" : "emit-air");
  const fileP = opts.get("file");
  const confErr = xacEmitAirConflictErr(opts);
  if ((!(confErr === null))) {
    return xacErrOpts(opts, stage, confErr, 1n, t0);
  } else if ((fileP === null)) {
    return xacErrOpts(opts, stage, ("--" + stage + " requires --file <path>"), 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, stage, ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(e(xacErrOpts(opts, stage, e, 1n, t0)), sym("bundled"), workPath, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetOkWith(e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, stage, e, 1n, t0);
      })()
    ), (compiler(xacBundleCompiler(opts, selfDir, bpair)))(), (() => {
      const outP = opts.get("lean-out");
      const oerr = xacValidateExpandOut(opts, outP, compiler);
      if ((!(oerr === null))) {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, stage, oerr, 1n, t0);
      } else {
        const entry = (al_truthy(isL) ? "xa-emit-air-l-text" : "xa-emit-air-text");
        const cmd0 = [compiler, "--call", entry, "--aln-file-arg", workPath, "--args", xacEmitAirArgsStr(opts), "--raw"];
        const cmd = (al_truthy(opts.get("strict-types")) ? append(cmd0, ["--strict-types"]) : cmd0);
        const ex = sysExec(cmd, "");
        const rc = nth(0n, ex);
        const out = nth(1n, ex);
        const err = nth(2n, ex);
        const nrc = xacNormRc(rc);
        xacCleanupBundle(bpair);
        if ((!(rc === 0n))) {
          if (al_truthy(opts.get("json"))) {
            return xacEmitJsonErr(stage, xacPickErrMsg(out, err, "AIR emission failed"), nrc, t0);
          } else {
            xacForwardIo(out, err);
            return nrc;
          }
        } else {
          const outTxt = (((al_len(out) > 0n) && (!(al_at(out, -1n) === 10n))) ? (out + "\n") : out);
          const wres = (
            (outP === null)
              ? [sym("ok"), null]
              : xaTry(
                (() => {
                  return writeFile(outP, outTxt);
                })
              )
          );
          if ((!(al_eq(al_at(wres, 0n), sym("ok"))))) {
            return xacErrOpts(opts, stage, ("cannot write --out file " + outP + ": " + (stringp(al_at(wres, 1n)) ? al_at(wres, 1n) : formatSexp(al_at(wres, 1n)))), 1n, t0);
          } else if (al_truthy(opts.get("json"))) {
            print(
              bytesConcat(
                [
                  "{\"ok\":true,\"stage\":",
                  xacJsonStr(stage),
                  ",\"file\":",
                  xacJsonStr(xacOrigLabel(opts, "file")),
                  ((outP === null) ? (",\"stdout\":" + xacJsonStr(outTxt)) : (",\"out\":" + xacJsonStr(outP))),
                  ",\"rc\":0,\"ms\":",
                  xacFormatMs((sysTimeNs() - t0)),
                  "}"
                ]
              )
            );
            return 0n;
          } else {
            if ((outP === null)) {
              xacForwardIo(outTxt, err);
            }
            return 0n;
          }
        }
      }
    })()));
  }
}

/** Return the smaller non-negative position of a and b, or -1 when both are negative. */
// local
function xacMinPos(a: bigint, b: bigint): bigint {
  if (((a >= 0n) && (b >= 0n))) {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  } else if ((a >= 0n)) {
    return a;
  } else {
    return b;
  }
}

/**
 * Find earliest index >= start where s[st..st+5] matches ASCII case-insensitive "import",
 * scanning on the rarer 'p'/'P' byte at offset +2 to minimize candidate probes.
 */
// local
function xacFindImportCiFrom(s: string, i: bigint, last: bigint, pLo: bigint, pHi: bigint): bigint {
  const p1 = (((pLo === -2n) || ((pLo >= 0n) && (pLo < i))) ? bytesFindByte(s, i, 112n) : pLo);
  const p2 = (((pHi === -2n) || ((pHi >= 0n) && (pHi < i))) ? bytesFindByte(s, i, 80n) : pHi);
  const hit = xacMinPos(p1, p2);
  if (((hit < 0n) || (hit > last))) {
    return -1n;
  } else {
    const st = al_wrap((hit - 2n));
    if ((((bytesU32At(s, st) & 3755991007n) === 1330662729n) &&
      ((bytesU32At(s, hit) & 3755991007n) === 1414680400n))) {
      return st;
    } else {
      return xacFindImportCiFrom(s, al_wrap((hit + 1n)), last, p1, p2);
    }
  }
}

/** Return earliest index >= start where case-insensitive "import" occurs in s, or -1. */
// local
function xacFindImportPos(s: string, start: bigint, n: bigint): bigint {
  if ((al_wrap((start + 6n)) > n)) {
    return -1n;
  } else {
    return xacFindImportCiFrom(s, al_wrap((start + 2n)), al_wrap((n - 4n)), -2n, -2n);
  }
}

/** Search only at a candidate i/I. Folding bit 5 matches ASCII case pairs without copying the source. */
export function xacFindImportCase(s: string, i: bigint, last: bigint, lead: bigint): boolean {
  const p = bytesFindByte(s, i, lead);
  return (
    (p >= 0n)
      ? (
        (p <= last)
          ? (
            (((bytesU32At(s, p) & 3755991007n) === 1330662729n) &&
              ((bytesU32At(s, al_wrap((p + 2n))) & 3755991007n) === 1414680400n))
              ? true
              : xacFindImportCase(s, al_wrap((p + 1n)), last, lead)
          )
          : null
      )
      : null
  );
}

/** Strictly O(n) string-body skipper retaining the next '"' position across non-quote escapes (\n, \\, etc.). */
// local
function xacSkipStrBodyQ(s: string, i: bigint, n: bigint, q: bigint): bigint {
  if ((i >= n)) {
    return -1n;
  } else {
    const q1 = (((q === -2n) || ((q >= 0n) && (q < i))) ? bytesFindByte(s, i, 34n) : q);
    if ((q1 < 0n)) {
      return -1n;
    } else {
      const bs = bytesFindByte(s, i, 92n);
      if (((bs < 0n) || (bs > q1))) {
        return al_wrap((q1 + 1n));
      } else if ((al_wrap((bs + 1n)) >= n)) {
        return -1n;
      } else {
        return xacSkipStrBodyQ(s, al_wrap((bs + 2n)), n, q1);
      }
    }
  }
}

/** Advance past a double-quoted string literal body starting at i in O(n) time, returning index after closing '"' or -1 on EOF. */
export function xacSkipStrBody(s: string, i: bigint, n: bigint): bigint {
  return xacSkipStrBodyQ(s, i, n, -2n);
}

/** Jump-scan outside strings and ';' comments for '|' or case-insensitive "import" using cached native byte-search cursors. */
// local
function xacScanCodeImportFast(s: string, i: bigint, n: bigint, nq: bigint, ns: bigint, nb: bigint, ni: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const b1 = (((nb === -2n) || ((nb >= 0n) && (nb < i))) ? bytesFindByte(s, i, 124n) : nb);
    const i1 = (((ni === -2n) || ((ni >= 0n) && (ni < i))) ? xacFindImportPos(s, i, n) : ni);
    const hit = xacMinPos(b1, i1);
    if ((hit < 0n)) {
      return null;
    } else {
      const q1 = (((nq === -2n) || ((nq >= 0n) && (nq < i))) ? bytesFindByte(s, i, 34n) : nq);
      const s1 = (((ns === -2n) || ((ns >= 0n) && (ns < i))) ? bytesFindByte(s, i, 59n) : ns);
      const delim = xacMinPos(q1, s1);
      if (((delim < 0n) || (hit < delim))) {
        return true;
      } else if ((delim === q1)) {
        const nxt = xacSkipStrBody(s, al_wrap((delim + 1n)), n);
        if ((nxt < 0n)) {
          return true;
        } else {
          return xacScanCodeImportFast(s, nxt, n, -2n, s1, b1, i1);
        }
      } else {
        const nl = bytesFindByte(s, al_wrap((delim + 1n)), 10n);
        if ((nl < 0n)) {
          return null;
        } else {
          return xacScanCodeImportFast(s, al_wrap((nl + 1n)), n, q1, -2n, b1, i1);
        }
      }
    }
  }
}

/** Return nil when no '|' or case-insensitive "import" occurs outside strings and comments, skipping full AST parse. */
export function xacSrcMayHaveImportCodeP(s: string): boolean {
  const n = al_len(s);
  const st = xacSkipShebang(s, n);
  return xacScanCodeImportFast(s, st, n, -2n, -2n, -2n, -2n);
}

/** Preserve the conservative reader gate: import text anywhere, bars, or backslashes trigger the full parse. */
export function xacMayHaveImportP(s: unknown): boolean {
  return (
    al_bool((!(s === null))) &&
    (
      al_bool((bytesFindByte(s, 0n, 124n) >= 0n)) ||
      (
        al_bool((bytesFindByte(s, 0n, 92n) >= 0n)) ||
        al_bool((xacFindImportPos(s, 0n, al_len(s)) >= 0n))
      )
    )
  );
}

/** Check whether a byte is a valid leading character of a dotted module path segment (letter or underscore). */
export function xacModSegStartP(c: bigint): boolean {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Check whether a byte is valid inside a module path segment (alphanumeric, underscore, or hyphen). */
export function xacModSegCharP(c: bigint): boolean {
  return al_or(
    xacModSegStartP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
}

/** Validate dot-separated module segments (at most 8 segments, no empty segments, safe identifier charset). */
export function xacValidModNameLoop(s: string, i: bigint, n: bigint, segLen: bigint, segCnt: bigint): boolean {
  if ((i >= n)) {
    return (al_bool((segLen > 0n)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((segLen === 0n) || (segCnt >= 8n))) {
        return null;
      } else {
        return xacValidModNameLoop(s, al_wrap((i + 1n)), n, 0n, al_wrap((segCnt + 1n)));
      }
    } else if ((segLen === 0n)) {
      if (al_truthy(xacModSegStartP(c))) {
        return xacValidModNameLoop(s, al_wrap((i + 1n)), n, 1n, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xacModSegCharP(c))) {
      return xacValidModNameLoop(s, al_wrap((i + 1n)), n, al_wrap((segLen + 1n)), segCnt);
    } else {
      return null;
    }
  }
}

/** Enforce module name syntax (1..64 bytes, safe dotted segments) to block path traversal in (import ...). */
export function xacValidModNameP(name: unknown): boolean {
  if (((name === null) || (!stringp(name)))) {
    return null;
  } else {
    const n = al_len(name);
    if (((n === 0n) || (n > 64n))) {
      return null;
    } else {
      return xacValidModNameLoop(name, 0n, n, 0n, 1n);
    }
  }
}

/** Tail-recursively split a validated dotted module name on '.' into path segments. */
export function xacSplitModSegsLoop(s: string, i: bigint, n: bigint, start: bigint, acc: XacStrList): XacStrList {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xacSplitModSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xacSplitModSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a module name like 'a.b.c' into relative directory/file segments. */
export function xacSplitModSegs(name: string): XacStrList {
  return xacSplitModSegsLoop(name, 0n, al_len(name), 0n, null);
}

/** Test via sys-lstat whether a path (with trailing slashes stripped) is itself a symbolic link. */
/** @caps (!fs-ro !try) */
export function xacSymlinkP(path: unknown): boolean {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xacHasBadPathCtrlP(path)))) {
    return null;
  } else {
    return xacLstatSymlinkP(xacStripTrailingSlashes(path));
  }
}

/** Check via sys-stat that a path exists and is a directory. */
/** @caps (!fs-ro !try) */
export function xacDirP(p: string): boolean {
  const st = xacTryStat(p);
  return (al_bool((!(st === null))) && al_bool((!(nth(3n, st) === null))));
}

/** Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match. */
export function xacProcEnvFindLoop(buf: string, pos: bigint, n: bigint, name: string, nlen: bigint): unknown {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const elen = al_wrap((end - pos));
    if (((elen > nlen) &&
      (al_at(buf, al_wrap((pos + nlen))) === 61n) &&
      al_truthy(xacMatchAtLoop(buf, pos, name, 0n, nlen)))) {
      return cons(true, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1n)))), end));
    } else {
      return xacProcEnvFindLoop(buf, al_wrap((end + 1n)), n, name, nlen);
    }
  }
}

/** Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent. */
/** @caps (!fs-ro !exec !try) */
export function xacGetenv(name: string): unknown {
  const pr = xaTry(
    (() => {
      return readFile("/proc/self/environ");
    })
  );
  if (al_eq(al_at(pr, 0n), sym("ok"))) {
    const buf = al_at(pr, 1n);
    const hit = xacProcEnvFindLoop(buf, 0n, al_len(buf), name, al_len(name));
    if ((hit === null)) {
      return null;
    } else {
      return tail(hit);
    }
  } else {
    const shCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
    if ((nth(0n, ex) === 0n)) {
      return nth(1n, ex);
    } else {
      return null;
    }
  }
}

/** Check whether a segment list contains "." or ".." traversal components. */
export function xacHasDotSegP(segs: XacStrList): boolean {
  if ((segs === null)) {
    return null;
  } else if ((al_equal(head(segs), ".") || al_equal(head(segs), ".."))) {
    return true;
  } else {
    return xacHasDotSegP(tail(segs));
  }
}

/** Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else sys-getcwd) or nil on error. */
/** @caps (!fs-ro !exec !try) */
export function xacLogicalCwd(): unknown {
  const phys = xacCurrentDir();
  if ((phys === null)) {
    return null;
  } else {
    const pwdRaw = xacGetenv("PWD");
    if (((!(pwdRaw === null)) &&
      al_truthy(xacAbsPathP(pwdRaw)) &&
      (!al_truthy(xacHasBadPathCtrlP(pwdRaw))))) {
      const pwdClean = xacStripTrailingSlashes(pwdRaw);
      if (((!al_truthy(xacHasDotSegP(xacSplitPathSegs(pwdClean)))) &&
        al_truthy(xacDirP(pwdClean)) &&
        al_equal(xacRealpath(pwdClean), phys))) {
        return pwdClean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/** Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it. */
/** @caps (!fs-ro !try) */
export function xacWalkAbsSymlinkStack(segs: XacStrList, stk: XacStrList): unknown {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xacWalkAbsSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xacWalkAbsSymlinkStack(rem, ((stk === null) ? null : tail(stk)));
    } else {
      const nextP = ((stk === null) ? ("/" + seg) : (head(stk) + "/" + seg));
      if (al_truthy(xacLstatSymlinkP(nextP))) {
        const os = ((stk === null) ? xacAppleOsSymlinkTarget(nextP) : null);
        if ((os === null)) {
          return nextP;
        } else {
          return xacWalkAbsSymlinkStack(rem, [os, "/private"]);
        }
      } else {
        return xacWalkAbsSymlinkStack(rem, cons(nextP, stk));
      }
    }
  }
}

/** Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it. */
/** @caps (!fs-ro !try) */
export function xacWalkRelSymlinkStack(segs: XacStrList, stk: unknown): unknown {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xacWalkRelSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      if (((!(stk === null)) && (!(al_equal(head(head(stk)), ".."))))) {
        return xacWalkRelSymlinkStack(rem, tail(stk));
      } else {
        const nextP = ((stk === null) ? ".." : (tail(head(stk)) + "/.."));
        return xacWalkRelSymlinkStack(rem, cons(cons("..", nextP), stk));
      }
    } else {
      const nextP = ((stk === null) ? seg : (tail(head(stk)) + "/" + seg));
      if (al_truthy(xacLstatSymlinkP(nextP))) {
        return nextP;
      } else {
        return xacWalkRelSymlinkStack(rem, cons(cons(seg, nextP), stk));
      }
    }
  }
}

/** Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards. */
/** @caps (!fs-ro !try) */
export function xacCheckAbsSymlinkHit(absPath: string): unknown {
  return xacWalkAbsSymlinkStack(xacSplitPathSegs(absPath), null);
}

/** Check every incrementally-pushed prefix of a relative path without prepending $PWD. */
/** @caps (!fs-ro !try) */
export function xacCheckRelSymlinkHit(relPath: string): unknown {
  return xacWalkRelSymlinkStack(xacSplitPathSegs(relPath), null);
}

/** Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths. */
/** @caps (!fs-ro !try) */
export function xacModPathSymlinkHit(path: unknown): unknown {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xacHasBadPathCtrlP(path))) {
    return path;
  } else {
    const p = xacStripTrailingSlashes(path);
    if (al_truthy(xacAbsPathP(p))) {
      return xacCheckAbsSymlinkHit(p);
    } else {
      return xacCheckRelSymlinkHit(p);
    }
  }
}

/** Walk every prefix component of a writable path (expanding logical $PWD for relative paths and incrementally checking every segment) via sys-lstat. */
/** @caps (!fs-ro !exec !try) */
export function xacPathSymlinkHit(path: unknown): unknown {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xacHasBadPathCtrlP(path))) {
    return path;
  } else {
    const p = xacStripTrailingSlashes(path);
    if (al_truthy(xacAbsPathP(p))) {
      return xacCheckAbsSymlinkHit(p);
    } else {
      const lcwd = xacLogicalCwd();
      if ((lcwd === null)) {
        return path;
      } else {
        return xacCheckAbsSymlinkHit(xacPathJoin(lcwd, p));
      }
    }
  }
}

/** Validate that --lib-dir has no control chars, contains no symlinks along its path, and is an existing directory. */
/** @caps (!fs-ro !try) */
export function xacValidateLibDir(opts: XacOpts): unknown {
  const ld = opts.get("lib-dir");
  if ((ld === null)) {
    return null;
  } else if (((al_len(ld) === 0n) || al_truthy(xacHasBadPathCtrlP(ld)))) {
    return ("--lib-dir is invalid: " + ld);
  } else {
    const shit = xacModPathSymlinkHit(ld);
    if ((!(shit === null))) {
      return ("Security error: refusing symlinked --lib-dir path: " + shit);
    } else {
      const st = xacTryStat(ld);
      if (((st === null) || (nth(3n, st) === null))) {
        return ("--lib-dir is not an existing directory: " + ld);
      } else {
        return null;
      }
    }
  }
}

/** Walk module segments under a verified root via sys-lstat, refusing symlinks and non-regular leaf files. */
/** @caps (!fs-ro !try) */
export function xacProbeModSegsLoop(cur: string, segs: XacStrList): XacTagged<unknown> {
  if ((segs === null)) {
    return cons(sym("missing"), null);
  } else {
    const lastP = al_bool((tail(segs) === null));
    const seg = (al_truthy(lastP) ? (head(segs) + ".aln") : head(segs));
    const nextP = ((al_at(cur, -1n) === 47n) ? (cur + seg) : (cur + "/" + seg));
    const st = xacTryLstat(nextP);
    if ((st === null)) {
      return cons(sym("missing"), null);
    } else if (((nth(2n, st) & 61440n) === 40960n)) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + nextP));
    } else if (al_truthy(lastP)) {
      if (((nth(2n, st) & 61440n) === 32768n)) {
        return cons(sym("ok"), nextP);
      } else {
        return cons(sym("sec"), ("Security error: module path is not a regular file: " + nextP));
      }
    } else if ((nth(3n, st) === null)) {
      return cons(sym("missing"), null);
    } else {
      return xacProbeModSegsLoop(nextP, tail(segs));
    }
  }
}

/** Safely resolve a module under a trusted root via native sys-lstat, refusing symlinks at any ancestor or leaf and requiring a regular file. */
/** @caps (!fs-ro !try) */
export function xacProbeModInRoot(root: string, segs: XacStrList): XacTagged<unknown> {
  if (al_truthy(xacHasBadPathCtrlP(root))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + root));
  } else {
    const r = xacStripTrailingSlashes(root);
    if ((al_len(r) === 0n)) {
      return cons(sym("missing"), null);
    } else {
      const shit = xacModPathSymlinkHit(r);
      if ((!(shit === null))) {
        return cons(sym("sec"), ("Security error: refusing symlinked module path: " + shit));
      } else {
        const rst = xacTryLstat(r);
        if (((rst === null) || (nth(3n, rst) === null))) {
          return cons(sym("missing"), null);
        } else {
          return xacProbeModSegsLoop(r, segs);
        }
      }
    }
  }
}

/** Locate an imported module file by probing the entry directory first and optional --lib-dir second. */
/** @caps (!fs-ro !try) */
export function xacFindModFile(modName: string, entryDir: string, libDir: unknown): XacTagged<string> {
  if ((!al_truthy(xacValidModNameP(modName)))) {
    return cons(sym("err"), ("Security error: invalid module name: " + modName));
  } else {
    const segs = xacSplitModSegs(modName);
    const r1 = xacProbeModInRoot(entryDir, segs);
    if (al_eq(head(r1), sym("ok"))) {
      return r1;
    } else if (al_eq(head(r1), sym("sec"))) {
      return cons(sym("err"), tail(r1));
    } else if ((!(libDir === null))) {
      const r2 = xacProbeModInRoot(libDir, segs);
      if (al_eq(head(r2), sym("ok"))) {
        return r2;
      } else if (al_eq(head(r2), sym("sec"))) {
        return cons(sym("err"), tail(r2));
      } else {
        return cons(
          sym("err"),
          ("Module error: module '" + modName + "' not found in " + entryDir + " or " + libDir)
        );
      }
    } else {
      return cons(sym("err"), ("Module error: module '" + modName + "' not found in " + entryDir));
    }
  }
}

/** Format a non-symbol (import ...) argument for security error reporting. */
export function xacFormatBadModArg(arg: unknown): string {
  if (stringp(arg)) {
    return arg;
  } else if ((arg === null)) {
    return "nil";
  } else if (al_eq(arg, true)) {
    return "t";
  } else if (symbolp(arg)) {
    return al_str(arg);
  } else {
    return formatSexp(arg);
  }
}

/** Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating seen imports. */
export function xacCheckImportForm(form: [unknown, unknown], curMod: unknown, seenImps: XacStrSet, impsRev: XacStrList): XacResult<unknown> {
  if ((!pairp(tail(form)))) {
    return cons(null, "Security error: invalid module name: ");
  } else {
    const arg = head(tail(form));
    if ((!symbolp(arg))) {
      return cons(null, ("Security error: invalid module name: " + xacFormatBadModArg(arg)));
    } else {
      const nm = al_str(arg);
      if ((!al_truthy(xacValidModNameP(nm)))) {
        return cons(null, ("Security error: invalid module name: " + nm));
      } else if (((!(curMod === null)) && al_equal(nm, curMod))) {
        return cons(null, ("Module error: circular import detected: " + curMod + " -> " + curMod));
      } else if (seenImps.has(nm)) {
        return cons(true, cons(seenImps, impsRev));
      } else {
        return cons(true, cons(mapPut(seenImps, nm, true), cons(nm, impsRev)));
      }
    }
  }
}

/** Scan direct child forms inside a (module ...) block to collect and validate its (import ...) declarations. */
export function xacScanModChildren(forms: unknown, curMod: unknown, seenImps: XacStrSet, impsRev: XacStrList): XacResult<unknown> {
  if ((!pairp(forms))) {
    return cons(true, cons(seenImps, impsRev));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xacLetOk((ir(xacCheckImportForm(f, curMod, seenImps, impsRev)))(), xacScanModChildren(tail(forms), curMod, head(ir), tail(ir)));
    } else {
      return xacScanModChildren(tail(forms), curMod, seenImps, impsRev);
    }
  }
}

/** Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) dependencies. */
export function xacScanAstModsLoop(forms: unknown, inlines: XacStrSet, seenImps: XacStrSet, impsRev: XacStrList): XacResult<unknown> {
  if ((!pairp(forms))) {
    return cons(true, [inlines, reverse(impsRev)]);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("module")))) {
      const mname = ((pairp(tail(f)) && symbolp(head(tail(f)))) ? al_str(head(tail(f))) : null);
      const in2 = ((!(mname === null)) ? mapPut(inlines, mname, true) : inlines);
      return xacLetOk((cr(
        (
          pairp(tail(f))
            ? xacScanModChildren(tail(tail(f)), mname, seenImps, impsRev)
            : cons(true, cons(seenImps, impsRev))
        )
      ))(), xacScanAstModsLoop(tail(forms), in2, head(cr), tail(cr)));
    } else if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xacLetOk((ir(xacCheckImportForm(f, null, seenImps, impsRev)))(), xacScanAstModsLoop(tail(forms), inlines, head(ir), tail(ir)));
    } else {
      return xacScanAstModsLoop(tail(forms), inlines, seenImps, impsRev);
    }
  }
}

/** Scan a parsed file's top-level forms for inline module declarations and imported module names. */
export function xacScanAstModsImports(forms: unknown): XacResult<unknown> {
  return xacScanAstModsLoop(forms, new Map(), new Map(), null);
}

/** Filter out inline-defined modules from an import list, retaining only external file dependencies. */
export function xacFilterExtImportsLoop(imps: XacStrList, inlines: XacStrSet, acc: XacStrList): XacStrList {
  if ((imps === null)) {
    return reverse(acc);
  } else {
    const m = head(imps);
    if (inlines.has(m)) {
      return xacFilterExtImportsLoop(tail(imps), inlines, acc);
    } else {
      return xacFilterExtImportsLoop(tail(imps), inlines, cons(m, acc));
    }
  }
}

/** Format a circular (import ...) chain from the active DFS stack for module error diagnostics. */
export function xacFormatCycleLoop(active: XacStrList, target: string, acc: XacStrList): string {
  if ((active === null)) {
    return stringJoin(cons(target, acc), " -> ");
  } else {
    const m = head(active);
    if (al_equal(m, target)) {
      return stringJoin(cons(m, acc), " -> ");
    } else {
      return xacFormatCycleLoop(tail(active), target, cons(m, acc));
    }
  }
}

/** Push pending ('visit mod depth) frames onto the explicit iterative DFS stack. */
export function xacPushVisitFrames(imps: XacStrList, depth: bigint, stack: readonly unknown[]): readonly unknown[] {
  if ((imps === null)) {
    return stack;
  } else {
    return xacPushVisitFrames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack));
  }
}

/** Parse an Alien source file and extract its inline module names and external import list. */
export function xacScanFileImports(path: string, txt: string): XacResult<unknown> {
  return xacLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xacParseLisp(txt))(), xacLetOk(info(xacScanAstModsImports(forms))(), cons(
    true,
    [
      al_at(info, 0n),
      al_at(info, 1n),
      (
        pairp(forms) &&
        (
          al_bool((tail(forms) === null)) &&
          (pairp(head(forms)) && al_eq(head(head(forms)), sym("module")))
        )
      )
    ]
  )));
}

/** Resolve dependencies in topological order, retaining each file's name, imports and single-module flag for Tier 1. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveDfsLoop(stack: readonly unknown[], visiting: XacStrSet, active: XacStrList, visited: XacStrSet, cnt: bigint, orderedRev: readonly unknown[], entryDir: string, libDir: unknown): XacResult<unknown> {
  if ((stack === null)) {
    return cons(true, reverse(orderedRev));
  } else {
    const fr = head(stack);
    const rem = tail(stack);
    const tag = head(fr);
    const mname = nth(1n, fr);
    if (al_eq(tag, sym("finish"))) {
      return xacResolveDfsLoop(rem, mapDel(visiting, mname), tail(active), mapPut(visited, mname, true), cnt, cons(nth(2n, fr), orderedRev), entryDir, libDir);
    } else {
      const depth = nth(2n, fr);
      if (visited.has(mname)) {
        return xacResolveDfsLoop(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir);
      } else if (visiting.has(mname)) {
        return cons(
          null,
          ("Module error: circular import detected: " + xacFormatCycleLoop(active, mname, [mname]))
        );
      } else if ((depth > 64n)) {
        return cons(null, "Module error: import recursion depth exceeds limit (64)");
      } else if ((cnt >= 256n)) {
        return cons(null, "Module error: resolved module count exceeds limit (256)");
      } else {
        return xacLetErrWith(e(cons(null, e)), (mpath(xacFindModFile(mname, entryDir, libDir)))(), (() => {
          const mtxt = readFile(mpath);
          return xacLetOk((info(xacScanFileImports(mpath, mtxt)))(), (() => {
            const inlines = al_at(info, 0n);
            const imps = al_at(info, 1n);
            if ((!inlines.has(mname))) {
              return cons(null, ("Module error: file " + mpath + " must declare (module " + mname + " ...)"));
            } else if (al_truthy(xacStrListContainsP(imps, mname))) {
              return cons(null, ("Module error: circular import detected: " + mname + " -> " + mname));
            } else {
              const extImps = xacFilterExtImportsLoop(imps, inlines, null);
              const part = [cons(mpath, mtxt), mname, extImps, al_at(info, 2n)];
              const st1 = cons([sym("finish"), mname, part], rem);
              const st2 = xacPushVisitFrames(reverse(extImps), al_wrap((depth + 1n)), st1);
              return xacResolveDfsLoop(st2, mapPut(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1n)), orderedRev, entryDir, libDir);
            }
          })());
        })());
      }
    }
  }
}

/** Tail-recursively check whether output (with precomputed sys-stat tuple out-st) aliases any resolved module path. */
/** @caps (!fs-ro !exec !try) */
export function xacModuleOutputAliasLoop(output: unknown, outSt: unknown, modules: unknown): unknown {
  if ((modules === null)) {
    return null;
  } else {
    return al_or(
      xacOutputAliasStP(output, outSt, head(head(modules))),
      () => xacModuleOutputAliasLoop(output, outSt, tail(modules))
    );
  }
}

/** Check whether a build output path aliases any resolved imported module file. */
/** @caps (!fs-ro !exec !try) */
export function xacModuleOutputAliasP(output: unknown, modules: readonly XacStrPair[]): boolean {
  if (((output === null) || (modules === null))) {
    return null;
  } else {
    const outSt = xacTryStat(output);
    if ((outSt === null)) {
      return null;
    } else {
      return xacModuleOutputAliasLoop(output, outSt, modules);
    }
  }
}

/** Project resolved records back to source pairs for bundling and output-alias checks. */
// local
function xacDepSourcePairs(parts: readonly unknown[], acc: readonly XacStrPair[]): readonly XacStrPair[] {
  if ((parts === null)) {
    return reverse(acc);
  } else {
    return xacDepSourcePairs(tail(parts), cons(al_at(head(parts), 0n), acc));
  }
}

/** Resolve transitive imports and retain their metadata for macro expansion, with the entry record last. */
// local
/** @caps (!fs-ro !exec !try) */
function xacResolveEntryDepsInfo(opts: XacOpts, entryPath: string, libOk: boolean): XacTagged<unknown> {
  const libErr = (al_truthy(libOk) ? null : xacValidateLibDir(opts));
  if ((!(libErr === null))) {
    return cons(sym("err"), libErr);
  } else {
    const src = readFile(entryPath);
    if ((!al_truthy(xacSrcMayHaveImportCodeP(src)))) {
      return cons(sym("direct"), cons(entryPath, src));
    } else {
      return xacLetOkWith(e(cons(sym("err"), e)), (info(xacScanFileImports(entryPath, src)))(), (() => {
        const inlines = al_at(info, 0n);
        const imps = al_at(info, 1n);
        const extImps = xacFilterExtImportsLoop(imps, inlines, null);
        if ((extImps === null)) {
          return cons(sym("direct"), cons(entryPath, src));
        } else {
          const entryDir = xacDirname(entryPath);
          const libDir = opts.get("lib-dir");
          const initSt = xacPushVisitFrames(reverse(extImps), 1n, null);
          return xacLetOkWith(e(cons(sym("err"), e)), (mods(xacResolveDfsLoop(initSt, new Map(), null, new Map(), 0n, null, entryDir, libDir)))(), (() => {
            const pairs = xacDepSourcePairs(mods, null);
            if ((al_truthy(xacModuleOutputAliasP(opts.get("bin"), pairs)) ||
              (al_truthy(opts.get("expand-macros")) &&
                al_truthy(xacModuleOutputAliasP(opts.get("lean-out"), pairs))))) {
              return cons(sym("err"), "output aliases an imported source");
            } else {
              return cons(sym("mods"), append(mods, [[cons(entryPath, src), null, null, null]]));
            }
          })());
        }
      })());
    }
  }
}

/** Return the original source pairs to callers that do not need Tier 1 dependency metadata. */
// local
/** @caps (!fs-ro !exec !try) */
function xacResolveEntryDepsEx(opts: XacOpts, entryPath: string, libOk: boolean): XacTagged<unknown> {
  const r = xacResolveEntryDepsInfo(opts, entryPath, libOk);
  if (al_eq(head(r), sym("mods"))) {
    return cons(sym("mods"), xacDepSourcePairs(tail(r), null));
  } else {
    return r;
  }
}

/** Resolve transitive external imports for an entry file, guarding --lib-dir and output aliasing. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveEntryDeps(opts: XacOpts, entryPath: string): XacTagged<unknown> {
  return xacResolveEntryDepsEx(opts, entryPath, null);
}

/**
 * Concatenate ordered (path . source) module pairs with trailing newlines into a single bundle string,
 * stripping any byte-0 `#!` shebang from each file (replacing with LF so line 2 cannot become a shebang).
 */
export function xacConcatPairContentsLoop(pairs: readonly XacStrPair[], acc: XacStrList): string {
  if ((pairs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const raw = tail(head(pairs));
    const n = al_len(raw);
    const sb = xacSkipShebang(raw, n);
    const txt = ((sb > 0n) ? ("\n" + al_sub(raw, sb, n)) : raw);
    const tn = al_len(txt);
    const acc1 = cons(txt, acc);
    const acc2 = (((tn > 0n) && (al_at(txt, -1n) === 10n)) ? acc1 : cons("\n", acc1));
    return xacConcatPairContentsLoop(tail(pairs), acc2);
  }
}

/** Check raw bundle parts so macro-free builds never resolve or hash a compiler for the cache. */
// local
function xacMacroPairsP(pairs: readonly XacStrPair[]): boolean {
  return (
    al_truthy(pairs)
      ? al_or(xacMayHaveDefmacroP(tail(head(pairs))), () => xacMacroPairsP(tail(pairs)))
      : null
  );
}

/** Extract the lowercased declared name from a bare symbol or generic `(name ...)` header, or nil if invalid. */
// local
function xacMacroHdrName(hdr: unknown): unknown {
  const s = (pairp(hdr) ? head(hdr) : hdr);
  if ((symbolp(s) && (!(s === null)))) {
    return stringDowncase(al_str(s));
  } else {
    return null;
  }
}

/** Record a lowercased ambient top-level name unless it is missing or collides with reserved `__mg_` gensyms. */
// local
function xacMacroAddName(nm: unknown, names: XacStrSet): unknown {
  if ((stringp(nm) && (al_len(nm) > 0n) && (!(al_truthy(xacStartsWithP(nm, "__mg_")))))) {
    return mapPut(names, nm, true);
  } else {
    return null;
  }
}

/** Record conservative `<struct>-<sym>` and `<struct>-with-<sym>` names for every symbol in a struct's field specs. */
// local
function xacMacroAddStructFields(sname: string, stk: readonly unknown[], names: XacStrSet): unknown {
  if ((stk === null)) {
    return names;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xacMacroAddStructFields(sname, rem, names);
    } else if (symbolp(x)) {
      const fn = stringDowncase(al_str(x));
      const a = xacMacroAddName((sname + "-" + fn), names);
      const b = (al_truthy(a) ? xacMacroAddName((sname + "-with-" + fn), a) : null);
      if (al_truthy(b)) {
        return xacMacroAddStructFields(sname, rem, b);
      } else {
        return null;
      }
    } else if (pairp(x)) {
      return xacMacroAddStructFields(sname, cons(head(x), cons(tail(x), rem)), names);
    } else {
      return xacMacroAddStructFields(sname, rem, names);
    }
  }
}

/** Record `<variant>-<field>` accessor names for a top-level `data` variant's field list. */
// local
function xacMacroAddDataFields(vname: string, fields: unknown, names: XacStrSet): unknown {
  if ((fields === null)) {
    return names;
  } else if ((!pairp(fields))) {
    return null;
  } else {
    const fl = head(fields);
    const fs = (pairp(fl) ? head(fl) : fl);
    const n1 = (
      (symbolp(fs) && (!(fs === null)))
        ? xacMacroAddName((vname + "-" + stringDowncase(al_str(fs))), names)
        : names
    );
    if (al_truthy(n1)) {
      return xacMacroAddDataFields(vname, tail(fields), n1);
    } else {
      return null;
    }
  }
}

/** Record constructor, predicate, field-accessor, and nullary variant names for every variant of a top-level `data` form. */
// local
function xacMacroAddDataVarsEx(vars: unknown, names: XacStrSet, nulls: XacStrSet): unknown {
  if ((vars === null)) {
    return cons(names, nulls);
  } else if ((!pairp(vars))) {
    return null;
  } else {
    const v = head(vars);
    const vs = (pairp(v) ? head(v) : v);
    const vn = ((symbolp(vs) && (!(vs === null))) ? stringDowncase(al_str(vs)) : null);
    const n1 = (al_truthy(vn) ? xacMacroAddName(vn, names) : null);
    const n2 = (al_truthy(n1) ? xacMacroAddName((vn + "-p"), n1) : null);
    const n3 = ((al_truthy(n2) && pairp(v)) ? xacMacroAddDataFields(vn, tail(v), n2) : n2);
    const isNullary = (symbolp(v) || (pairp(v) && al_bool((tail(v) === null))));
    const nu1 = ((al_truthy(n3) && al_truthy(isNullary) && al_truthy(vn)) ? mapPut(nulls, vn, true) : nulls);
    if (al_truthy(n3)) {
      return xacMacroAddDataVarsEx(tail(vars), n3, nu1);
    } else {
      return null;
    }
  }
}

/** Record method names declared by a top-level `trait` form. */
// local
function xacMacroAddTraitMethods(ms: unknown, names: XacStrSet): unknown {
  if ((ms === null)) {
    return names;
  } else if ((!pairp(ms))) {
    return null;
  } else {
    const m = head(ms);
    const mn = (
      (pairp(m) && symbolp(head(m)) && (!(head(m) === null)))
        ? stringDowncase(al_str(head(m)))
        : null
    );
    const n1 = (al_truthy(mn) ? xacMacroAddName(mn, names) : null);
    if (al_truthy(n1)) {
      return xacMacroAddTraitMethods(tail(ms), n1);
    } else {
      return null;
    }
  }
}

/**
 * Collect top-level `(vec all-names type-names nullary-variants)` outside `(module ...)` blocks; return nil on
 * top-level `defmacro`, `progn`, bare expressions, or malformed forms.
 */
// local
function xacMacroAmbientForms(forms: unknown, names: XacStrSet, typs: XacStrSet, nulls: XacStrSet): unknown {
  if ((forms === null)) {
    return [names, typs, nulls];
  } else if ((!pairp(forms))) {
    return null;
  } else {
    const f = head(forms);
    if (((!pairp(f)) || (!symbolp(head(f))) || (head(f) === null) || (xacProperListLenLoop(f, 0n) < 2n))) {
      return null;
    } else {
      const hn = stringDowncase(al_str(head(f)));
      const st = ((al_equal(hn, "module") ||
        al_equal(hn, "import") ||
        al_equal(hn, "export") ||
        al_equal(hn, "impl") ||
        al_equal(hn, "export-c")) ? [names, typs, nulls] : ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "defvar") ||
        al_equal(hn, "extern-c")) ? (() => {
        const n1 = xacMacroAddName(xacMacroHdrName(head(tail(f))), names);
        if (al_truthy(n1)) {
          return [n1, typs, nulls];
        } else {
          return null;
        }
      })() : (al_equal(hn, "type") ? (() => {
        const tn = xacMacroHdrName(head(tail(f)));
        const n1 = (al_truthy(tn) ? xacMacroAddName(tn, names) : null);
        if (al_truthy(n1)) {
          return [n1, mapPut(typs, tn, true), nulls];
        } else {
          return null;
        }
      })() : ((al_equal(hn, "struct") || al_equal(hn, "defstruct")) ? (() => {
        const sn = xacMacroHdrName(head(tail(f)));
        const a = (al_truthy(sn) ? xacMacroAddName(sn, names) : null);
        const b = (al_truthy(a) ? xacMacroAddName(("make-" + sn), a) : null);
        const c = (al_truthy(b) ? xacMacroAddName((sn + "-p"), b) : null);
        const d = (al_truthy(c) ? xacMacroAddStructFields(sn, tail(tail(f)), c) : null);
        if (al_truthy(d)) {
          return [d, mapPut(typs, sn, true), nulls];
        } else {
          return null;
        }
      })() : (al_equal(hn, "data") ? (() => {
        const dn = xacMacroHdrName(head(tail(f)));
        const a = (al_truthy(dn) ? xacMacroAddName(dn, names) : null);
        const b = (al_truthy(a) ? xacMacroAddName((dn + "-p"), a) : null);
        const pr = (al_truthy(b) ? xacMacroAddDataVarsEx(tail(tail(f)), b, nulls) : null);
        if (al_truthy(pr)) {
          return [head(pr), mapPut(typs, dn, true), tail(pr)];
        } else {
          return null;
        }
      })() : (al_equal(hn, "trait") ? (() => {
        const tn = xacMacroHdrName(head(tail(f)));
        const a = (al_truthy(tn) ? xacMacroAddName(tn, names) : null);
        const b = (al_truthy(a) ? xacMacroAddTraitMethods(tail(tail(f)), a) : null);
        if (al_truthy(b)) {
          return [b, typs, nulls];
        } else {
          return null;
        }
      })() : null))))));
      if (al_truthy(st)) {
        return xacMacroAmbientForms(tail(forms), al_at(st, 0n), al_at(st, 1n), al_at(st, 2n));
      } else {
        return null;
      }
    }
  }
}

/**
 * Scan all non-single-module bundle parts (entry file and multi-form files) for ambient top-level names;
 * return `(vec amb-all amb-types amb-nullaries)` or nil if any part is unparseable or holds a top-level macro/progn/expr.
 */
// local
function xacMacroAmbientScope(parts: readonly unknown[], names: XacStrSet, typs: XacStrSet, nulls: XacStrSet): unknown {
  if ((parts === null)) {
    return [names, typs, nulls];
  } else {
    const part = head(parts);
    if (al_truthy(al_at(part, 3n))) {
      return xacMacroAmbientScope(tail(parts), names, typs, nulls);
    } else {
      const r = xacParseLisp(tail(al_at(part, 0n)));
      if (al_truthy(head(r))) {
        const st = xacMacroAmbientForms(tail(r), names, typs, nulls);
        if (al_truthy(st)) {
          return xacMacroAmbientScope(tail(parts), al_at(st, 0n), al_at(st, 1n), al_at(st, 2n));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Push vector elements onto an iterative AST worklist. */
// local
function xacMacroPushVec(v: unknown, i: bigint, n: bigint, stk: readonly unknown[]): readonly unknown[] {
  if ((i >= n)) {
    return stk;
  } else {
    return xacMacroPushVec(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), stk));
  }
}

/** Collect all lowercased symbol names appearing anywhere in an AST worklist. */
// local
function xacMacAllSyms(stk: readonly unknown[], out: XacStrList): XacStrList {
  if ((stk === null)) {
    return out;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      return xacMacAllSyms(rem, cons(stringDowncase(al_str(x)), out));
    } else if (pairp(x)) {
      return xacMacAllSyms(cons(head(x), cons(tail(x), rem)), out);
    } else if (vecp(x)) {
      return xacMacAllSyms(xacMacroPushVec(x, 0n, al_len(x), rem), out);
    } else {
      return xacMacAllSyms(rem, out);
    }
  }
}

/** Add one parameter or binder name (ignoring `&rest`) into a lexical-shadowing set. */
// local
function xacMacBindOne(p: unknown, lex: XacStrSet): XacStrSet {
  const s = (pairp(p) ? head(p) : p);
  if ((symbolp(s) && (!(s === null)))) {
    const sn = stringDowncase(al_str(s));
    if (al_equal(sn, "&rest")) {
      return lex;
    } else {
      return mapPut(lex, sn, true);
    }
  } else {
    return lex;
  }
}

/** Add all parameter names from a proper or dotted parameter list into a lexical-shadowing set. */
// local
function xacMacBindPs(ps: unknown, lex: XacStrSet): XacStrSet {
  if ((ps === null)) {
    return lex;
  } else if (pairp(ps)) {
    return xacMacBindPs(tail(ps), xacMacBindOne(head(ps), lex));
  } else {
    return xacMacBindOne(ps, lex);
  }
}

/** Push proper or dotted list elements paired with lexical set `lex` onto the eval-symbol worklist. */
// local
function xacMacPushLex(xs: unknown, lex: XacStrSet, stk: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xacMacPushLex(tail(xs), lex, cons(cons(head(xs), lex), stk));
  } else {
    return cons(cons(xs, lex), stk);
  }
}

/** Push all elements (including dotted tail) onto a plain AST worklist. */
// local
function xacMacPushAny(xs: unknown, stk: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xacMacPushAny(tail(xs), cons(head(xs), stk));
  } else {
    return cons(xs, stk);
  }
}

/** Push vector elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack. */
// local
function xacMacPushQqVec(v: unknown, i: bigint, n: bigint, d: bigint, stk: readonly unknown[]): readonly unknown[] {
  if ((i >= n)) {
    return stk;
  } else {
    return xacMacPushQqVec(v, al_wrap((i + 1n)), n, d, cons(cons(al_vec_ref(v, i), d), stk));
  }
}

/** Push list elements paired with quasiquote depth `d` onto the quasiquote unquote-scanner stack. */
// local
function xacMacPushQqList(xs: unknown, d: bigint, stk: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xacMacPushQqList(tail(xs), d, cons(cons(head(xs), d), stk));
  } else {
    return cons(cons(xs, d), stk);
  }
}

/** Walk a quasiquote template (including `#(...)` vectors) and enqueue only depth-0 `unquote`/`unquote-splicing` expressions. */
// local
function xacMacPushQqUnq(stk: readonly unknown[], lex: XacStrSet, out: readonly unknown[]): readonly unknown[] {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const d = tail(it);
    if (vecp(e)) {
      return xacMacPushQqUnq(xacMacPushQqVec(e, 0n, al_len(e), d, rem), lex, out);
    } else if ((!pairp(e))) {
      return xacMacPushQqUnq(rem, lex, out);
    } else {
      const hd = head(e);
      const tl = tail(e);
      if ((symbolp(hd) && al_equal(stringDowncase(al_str(hd)), "__xa_vec_lit"))) {
        return xacMacPushQqUnq(xacMacPushQqList(tl, d, rem), lex, out);
      } else if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "unquote") ||
          al_equal(stringDowncase(al_str(hd)), "unquote-splicing")) &&
        pairp(tl) &&
        (tail(tl) === null))) {
        if ((d === 0n)) {
          return xacMacPushQqUnq(rem, lex, cons(cons(head(tl), lex), out));
        } else {
          return xacMacPushQqUnq(cons(cons(head(tl), al_wrap((d - 1n))), rem), lex, out);
        }
      } else if ((symbolp(hd) &&
        al_equal(stringDowncase(al_str(hd)), "quasiquote") &&
        pairp(tl) &&
        (tail(tl) === null))) {
        return xacMacPushQqUnq(cons(cons(head(tl), al_wrap((d + 1n))), rem), lex, out);
      } else {
        return xacMacPushQqUnq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out);
      }
    }
  }
}

/** Collect pattern-bound variable names (excluding `_`) from a `match`/`recv-match` pattern. */
// local
function xacMacPatLex(stk: readonly unknown[], lex: XacStrSet): XacStrSet {
  if ((stk === null)) {
    return lex;
  } else {
    const p = head(stk);
    const rem = tail(stk);
    if (((p === null) || al_eq(p, true) || numberp(p) || f64p(p) || stringp(p))) {
      return xacMacPatLex(rem, lex);
    } else if (symbolp(p)) {
      const sn = stringDowncase(al_str(p));
      if (al_equal(sn, "_")) {
        return xacMacPatLex(rem, lex);
      } else {
        return xacMacPatLex(rem, mapPut(lex, sn, true));
      }
    } else if (pairp(p)) {
      if ((symbolp(head(p)) &&
        (al_equal(stringDowncase(al_str(head(p))), "quote") ||
          al_equal(stringDowncase(al_str(head(p))), "__xa_vec_lit")))) {
        return xacMacPatLex(rem, lex);
      } else {
        return xacMacPatLex(xacMacPushAny(tail(p), rem), lex);
      }
    } else {
      return xacMacPatLex(rem, lex);
    }
  }
}

/** Shadowing set of one `match` clause pattern (bare top-level `else` binds nothing). */
// local
function xacMacClausePatLex(pat: unknown, lex: XacStrSet): XacStrSet {
  if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(al_str(pat)), "else"))) {
    return lex;
  } else {
    return xacMacPatLex([pat], lex);
  }
}

/** Enqueue constructor heads appearing inside `match` patterns so top-level/module ADTs are tracked. */
// local
function xacMacPushPatCtors(pstk: readonly unknown[], lex: XacStrSet, stk: readonly unknown[]): readonly unknown[] {
  if ((pstk === null)) {
    return stk;
  } else {
    const p = head(pstk);
    const rem = tail(pstk);
    if ((!pairp(p))) {
      return xacMacPushPatCtors(rem, lex, stk);
    } else {
      const hd = head(p);
      if ((!symbolp(hd))) {
        return xacMacPushPatCtors(rem, lex, stk);
      } else {
        const hn = stringDowncase(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xacMacPushPatCtors(rem, lex, stk);
        } else if ((al_equal(hn, "or") ||
          al_equal(hn, "cons") ||
          al_equal(hn, "list") ||
          al_equal(hn, "vec") ||
          al_equal(hn, "and") ||
          al_equal(hn, "as"))) {
          return xacMacPushPatCtors(xacMacPushAny(tail(p), rem), lex, stk);
        } else {
          return xacMacPushPatCtors(xacMacPushAny(tail(p), rem), lex, cons(cons(hd, lex), stk));
        }
      }
    }
  }
}

/** Enqueue `let`/`let*`/`par-let` binding RHSs and typed-binder type annotations, returning `(vec stk blex out)`. */
// local
function xacMacScanLetBnds(bnds: unknown, lex: XacStrSet, blex: XacStrSet, isSt: boolean, stk: readonly unknown[], out: XacStrList): unknown {
  if ((!pairp(bnds))) {
    return [stk, blex, out];
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)) && (tail(tail(b)) === null))) {
      const lhs = head(b);
      const s1 = cons(cons(head(tail(b)), (al_truthy(isSt) ? blex : lex)), stk);
      const nb = xacMacBindOne(lhs, blex);
      const out1 = ((pairp(lhs) && pairp(tail(lhs))) ? xacMacAllSyms([tail(lhs)], out) : out);
      return xacMacScanLetBnds(tail(bnds), lex, nb, isSt, s1, out1);
    } else {
      const nb = xacMacBindOne((pairp(b) ? head(b) : b), blex);
      return xacMacScanLetBnds(tail(bnds), lex, nb, isSt, stk, out);
    }
  }
}

/** Enqueue parameter type annotations and refinement predicates of a `def*` or `lambda` parameter list. */
// local
function xacMacScanParamMeta(ps: unknown, lex: XacStrSet, stk: readonly unknown[], out: XacStrList): [readonly unknown[], XacStrList] {
  if ((!pairp(ps))) {
    return cons(stk, out);
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)))) {
      const out1 = xacMacAllSyms([head(tail(p))], out);
      const stk1 = (pairp(tail(tail(p))) ? cons(cons(nth(2n, p), lex), stk) : stk);
      return xacMacScanParamMeta(tail(ps), lex, stk1, out1);
    } else {
      return xacMacScanParamMeta(tail(ps), lex, stk, out);
    }
  }
}

/** Enqueue `case` clause bodies (skipping datum keys) for free-symbol scanning. */
// local
function xacMacScanCaseCls(cls: unknown, lex: XacStrSet, stk: readonly unknown[]): readonly unknown[] {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xacMacScanCaseCls(tail(cls), lex, xacMacPushLex(tail(cl), lex, stk));
    } else {
      return xacMacScanCaseCls(tail(cls), lex, stk);
    }
  }
}

/** Enqueue `match`/`recv-match` pattern constructors, `:after` timeouts, and arm bodies with pattern vars shadowed. */
// local
function xacMacScanMatchCls(cls: unknown, isrecv: boolean, lex: XacStrSet, stk: readonly unknown[]): readonly unknown[] {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xacMacScanMatchCls(tail(cls), isrecv, lex, stk);
    } else {
      const pat = head(cl);
      const crem = tail(cl);
      if ((al_truthy(isrecv) &&
        pairp(pat) &&
        symbolp(head(pat)) &&
        al_equal(stringDowncase(al_str(head(pat))), ":after") &&
        pairp(tail(pat)))) {
        return xacMacScanMatchCls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xacMacPushLex(crem, lex, stk)));
      } else {
        const nlex = xacMacClausePatLex(pat, lex);
        const stk1 = xacMacPushPatCtors([pat], lex, xacMacPushLex(crem, nlex, stk));
        return xacMacScanMatchCls(tail(cls), isrecv, lex, stk1);
      }
    }
  }
}

/** Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`, `case`). */
// local
function xacMacScanEvalSyms(stk: readonly unknown[], out: XacStrList): XacStrList {
  if ((stk === null)) {
    return out;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const lex = tail(it);
    if (symbolp(e)) {
      const sn = stringDowncase(al_str(e));
      if (lex.has(sn)) {
        return xacMacScanEvalSyms(rem, out);
      } else {
        return xacMacScanEvalSyms(rem, cons(sn, out));
      }
    } else if ((!pairp(e))) {
      return xacMacScanEvalSyms(rem, out);
    } else if ((!symbolp(head(e)))) {
      return xacMacScanEvalSyms(xacMacPushLex(e, lex, rem), out);
    } else {
      const hd = head(e);
      const args = tail(e);
      const hn = stringDowncase(al_str(head(e)));
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xacMacScanEvalSyms(rem, out);
      } else if ((al_equal(hn, "quasiquote") && pairp(args) && (tail(args) === null))) {
        return xacMacScanEvalSyms(xacMacPushQqUnq([cons(head(args), 0n)], lex, rem), out);
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) && pairp(args))) {
        const pr = xacMacScanLetBnds(head(args), lex, lex, al_equal(hn, "let*"), rem, out);
        return xacMacScanEvalSyms(xacMacPushLex(tail(args), al_at(pr, 1n), al_at(pr, 0n)), al_at(pr, 2n));
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) && pairp(args) && pairp(tail(args)))) {
        const nlex = xacMacBindPs(head(args), lex);
        return xacMacScanEvalSyms(cons(cons(head(tail(args)), lex), xacMacPushLex(tail(tail(args)), nlex, rem)), out);
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const nlex = xacMacBindPs(head(args), lex);
        const pm = xacMacScanParamMeta(head(args), nlex, rem, out);
        const aft0 = tail(args);
        const hasRet = (pairp(aft0) ? (al_truthy(xacArrowSymP(head(aft0))) ? pairp(tail(aft0)) : null) : null);
        const out1 = (al_truthy(hasRet) ? xacMacAllSyms([head(tail(aft0))], tail(pm)) : tail(pm));
        const stk1 = (
          (al_truthy(hasRet) && pairp(head(tail(aft0))) && pairp(tail(head(tail(aft0)))))
            ? cons(cons(head(tail(head(tail(aft0)))), mapPut(nlex, "result", true)), head(pm))
            : head(pm)
        );
        const aft1 = (al_truthy(hasRet) ? tail(tail(aft0)) : aft0);
        const body = xacSkipCapSpec(aft1);
        return xacMacScanEvalSyms(xacMacPushLex(body, nlex, stk1), out1);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return xacMacScanEvalSyms(cons(cons(head(args), lex), xacMacScanCaseCls(tail(args), lex, rem)), out);
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return xacMacScanEvalSyms(cons(cons(head(args), lex), xacMacScanMatchCls(tail(args), null, lex, rem)), out);
      } else if (al_equal(hn, "recv-match")) {
        return xacMacScanEvalSyms(xacMacScanMatchCls(args, true, lex, rem), out);
      } else {
        return xacMacScanEvalSyms(cons(cons(hd, lex), xacMacPushLex(args, lex, rem)), out);
      }
    }
  }
}

/** Add lowercased symbols from an `(export ...)` or `:only (...)` list into an `xac-StrSet`. */
// local
function xacMacAddSymList(xs: unknown, acc: XacStrSet): XacStrSet {
  if ((!pairp(xs))) {
    return acc;
  } else {
    const s = head(xs);
    return xacMacAddSymList(tail(xs), ((symbolp(s) && (!(s === null))) ? mapPut(acc, stringDowncase(al_str(s)), true) : acc));
  }
}

/** Collect all names defined inside one module body (used for local def sets and `(export *)` resolution). */
// local
function xacMacModDefSet(body: unknown, defs: XacStrSet, typs: XacStrSet): [XacStrSet, XacStrSet] {
  if ((!pairp(body))) {
    return cons(defs, typs);
  } else {
    const f = head(body);
    if (((!pairp(f)) || (!symbolp(head(f))) || (!pairp(tail(f))))) {
      return xacMacModDefSet(tail(body), defs, typs);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "defmacro"))) {
        const nm = xacMacroHdrName(head(tail(f)));
        return xacMacModDefSet(tail(body), (al_truthy(nm) ? mapPut(defs, nm, true) : defs), typs);
      } else if (al_equal(hn, "type")) {
        const tn = xacMacroHdrName(head(tail(f)));
        return xacMacModDefSet(tail(body), (al_truthy(tn) ? mapPut(defs, tn, true) : defs), (al_truthy(tn) ? mapPut(typs, tn, true) : typs));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const sn = xacMacroHdrName(head(tail(f)));
        const d1 = (
          al_truthy(sn)
            ? mapPut(mapPut(mapPut(defs, sn, true), ("make-" + sn), true), (sn + "-p"), true)
            : defs
        );
        const d2 = (al_truthy(sn) ? al_or(xacMacroAddStructFields(sn, tail(tail(f)), d1), () => d1) : d1);
        return xacMacModDefSet(tail(body), d2, (al_truthy(sn) ? mapPut(typs, sn, true) : typs));
      } else if (al_equal(hn, "data")) {
        const dn = xacMacroHdrName(head(tail(f)));
        const d1 = (al_truthy(dn) ? mapPut(mapPut(defs, dn, true), (dn + "-p"), true) : defs);
        const pr = (al_truthy(dn) ? xacMacroAddDataVarsEx(tail(tail(f)), d1, new Map()) : null);
        const d2 = (al_truthy(pr) ? head(pr) : d1);
        return xacMacModDefSet(tail(body), d2, (al_truthy(dn) ? mapPut(typs, dn, true) : typs));
      } else if (al_equal(hn, "trait")) {
        const tn = xacMacroHdrName(head(tail(f)));
        const d1 = (al_truthy(tn) ? mapPut(defs, tn, true) : defs);
        const d2 = (al_truthy(tn) ? al_or(xacMacroAddTraitMethods(tail(tail(f)), d1), () => d1) : d1);
        return xacMacModDefSet(tail(body), d2, typs);
      } else {
        return xacMacModDefSet(tail(body), defs, typs);
      }
    }
  }
}

/** Collect exported names of a dependency `(module dname ...)` form into an `xac-StrSet`. */
// local
function xacMacModExports(body: unknown, allDefs: XacStrSet, exps: XacStrSet): XacStrSet {
  if ((!pairp(body))) {
    return exps;
  } else {
    const f = head(body);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "export"))) {
      const syms = tail(f);
      if ((pairp(syms) && symbolp(head(syms)) && al_equal(al_str(head(syms)), "*"))) {
        return allDefs;
      } else {
        return xacMacModExports(tail(body), allDefs, xacMacAddSymList(syms, exps));
      }
    } else {
      return xacMacModExports(tail(body), allDefs, exps);
    }
  }
}

/** Check whether an `(import mod ...)` clause is unqualified (no `:as`), returning `(cons t only-list-or-nil)` or `nil`. */
// local
function xacMacUnqualImpOpts(opts: unknown, only: unknown): unknown {
  if ((opts === null)) {
    return cons(true, only);
  } else if ((!pairp(opts))) {
    return null;
  } else if ((!symbolp(head(opts)))) {
    return null;
  } else {
    const k = stringDowncase(al_str(head(opts)));
    if (al_equal(k, ":as")) {
      return null;
    } else if ((al_equal(k, ":only") && pairp(tail(opts)))) {
      return xacMacUnqualImpOpts(tail(tail(opts)), head(tail(opts)));
    } else {
      return null;
    }
  }
}

/** Put every key from `src` into `dst`. */
// local
function xacMacUnionSet(ks: XacStrList, dst: XacStrSet): XacStrSet {
  if ((ks === null)) {
    return dst;
  } else {
    return xacMacUnionSet(tail(ks), mapPut(dst, head(ks), true));
  }
}

/** Index struct generated accessors/updaters into `vmap` pointing to the defining `struct` form. */
// local
function xacMacPutStructVmap(sname: string, stk: readonly unknown[], f: unknown, vmap: ReadonlyMap<string, unknown>): ReadonlyMap<string, unknown> {
  if ((stk === null)) {
    return vmap;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xacMacPutStructVmap(sname, rem, f, vmap);
    } else if (symbolp(x)) {
      const fn = stringDowncase(al_str(x));
      return xacMacPutStructVmap(sname, rem, f, mapPut(mapPut(vmap, (sname + "-" + fn), f), (sname + "-with-" + fn), f));
    } else if (pairp(x)) {
      return xacMacPutStructVmap(sname, cons(head(x), cons(tail(x), rem)), f, vmap);
    } else {
      return xacMacPutStructVmap(sname, rem, f, vmap);
    }
  }
}

/** Index data variant constructors/predicates into `vmap` pointing to the defining `data` form. */
// local
function xacMacPutDataVmap(vars: unknown, f: unknown, vmap: ReadonlyMap<string, unknown>): ReadonlyMap<string, unknown> {
  if ((!pairp(vars))) {
    return vmap;
  } else {
    const v = head(vars);
    const vs = (pairp(v) ? head(v) : v);
    const v1 = (
      (symbolp(vs) && (!(vs === null)))
        ? (() => {
          const vn = stringDowncase(al_str(vs));
          return mapPut(mapPut(vmap, vn, f), (vn + "-p"), f);
        })()
        : vmap
    );
    return xacMacPutDataVmap(tail(vars), f, v1);
  }
}

/** Index target module macros, local+imported defs, pure helper value map, and type map in one body pass. */
// local
function xacMacIndexTarget(body: unknown, depExps: ReadonlyMap<string, XacStrSet>, macs: readonly unknown[], mset: XacStrSet, defs: XacStrSet, vmap: ReadonlyMap<string, unknown>, tmap: ReadonlyMap<string, unknown>): unknown {
  if ((!pairp(body))) {
    return [reverse(macs), mset, defs, vmap, tmap];
  } else {
    const f = head(body);
    if (((!pairp(f)) || (!symbolp(head(f))) || (!pairp(tail(f))))) {
      return xacMacIndexTarget(tail(body), depExps, macs, mset, defs, vmap, tmap);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "defmacro")) {
        const mn = xacMacroHdrName(head(tail(f)));
        return xacMacIndexTarget(tail(body), depExps, cons(f, macs), (al_truthy(mn) ? mapPut(mset, mn, true) : mset), (al_truthy(mn) ? mapPut(defs, mn, true) : defs), vmap, tmap);
      } else if (al_equal(hn, "import")) {
        const dn = (symbolp(head(tail(f))) ? stringDowncase(al_str(head(tail(f)))) : null);
        const uo = (al_truthy(dn) ? xacMacUnqualImpOpts(tail(tail(f)), null) : null);
        const defs1 = ((uo === null) ? defs : ((!(tail(uo) === null)) ? xacMacAddSymList(tail(uo), defs) : ((al_truthy(dn) && depExps.has(dn)) ? xacMacUnionSet(mapKeys(depExps.get(dn)), defs) : defs)));
        return xacMacIndexTarget(tail(body), depExps, macs, mset, defs1, vmap, tmap);
      } else if ((al_equal(hn, "def") ||
        al_equal(hn, "def-") ||
        al_equal(hn, "defun") ||
        al_equal(hn, "defun-local"))) {
        const nm = xacMacroHdrName(head(tail(f)));
        return xacMacIndexTarget(tail(body), depExps, macs, mset, (al_truthy(nm) ? mapPut(defs, nm, true) : defs), ((al_truthy(nm) && (xacProperListLenLoop(f, 0n) >= 4n)) ? mapPut(vmap, nm, f) : vmap), tmap);
      } else if (al_equal(hn, "type")) {
        const tn = xacMacroHdrName(head(tail(f)));
        return xacMacIndexTarget(tail(body), depExps, macs, mset, (al_truthy(tn) ? mapPut(defs, tn, true) : defs), vmap, (al_truthy(tn) ? mapPut(tmap, tn, f) : tmap));
      } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
        const sn = xacMacroHdrName(head(tail(f)));
        const d1 = (
          al_truthy(sn)
            ? mapPut(mapPut(mapPut(defs, sn, true), ("make-" + sn), true), (sn + "-p"), true)
            : defs
        );
        const d2 = (al_truthy(sn) ? al_or(xacMacroAddStructFields(sn, tail(tail(f)), d1), () => d1) : d1);
        const v1 = (
          al_truthy(sn)
            ? xacMacPutStructVmap(sn, tail(tail(f)), f, mapPut(mapPut(vmap, ("make-" + sn), f), (sn + "-p"), f))
            : vmap
        );
        return xacMacIndexTarget(tail(body), depExps, macs, mset, d2, v1, (al_truthy(sn) ? mapPut(tmap, sn, f) : tmap));
      } else if (al_equal(hn, "data")) {
        const dn = xacMacroHdrName(head(tail(f)));
        const d1 = (al_truthy(dn) ? mapPut(mapPut(defs, dn, true), (dn + "-p"), true) : defs);
        const pr = (al_truthy(dn) ? xacMacroAddDataVarsEx(tail(tail(f)), d1, new Map()) : null);
        const d2 = (al_truthy(pr) ? head(pr) : d1);
        const v1 = (al_truthy(dn) ? xacMacPutDataVmap(tail(tail(f)), f, mapPut(vmap, (dn + "-p"), f)) : vmap);
        return xacMacIndexTarget(tail(body), depExps, macs, mset, d2, v1, (al_truthy(dn) ? mapPut(tmap, dn, f) : tmap));
      } else if (al_equal(hn, "trait")) {
        const tn = xacMacroHdrName(head(tail(f)));
        const d1 = (al_truthy(tn) ? mapPut(defs, tn, true) : defs);
        const d2 = (al_truthy(tn) ? al_or(xacMacroAddTraitMethods(tail(tail(f)), d1), () => d1) : d1);
        return xacMacIndexTarget(tail(body), depExps, macs, mset, d2, vmap, tmap);
      } else {
        return xacMacIndexTarget(tail(body), depExps, macs, mset, defs, vmap, tmap);
      }
    }
  }
}

/** Collect symbols from `all-s` that appear in `vmap` (ADT constructors) or `tmap` (local types). */
// local
function xacMacFilterLocalRefs(allS: XacStrList, vmap: ReadonlyMap<string, unknown>, tmap: ReadonlyMap<string, unknown>, acc: XacStrList): XacStrList {
  if ((allS === null)) {
    return acc;
  } else {
    const nm = head(allS);
    if ((tmap.has(nm) ||
      (vmap.has(nm) &&
        al_truthy((() => {
          const hf = vmap.get(nm);
          return (pairp(hf) && (symbolp(head(hf)) && al_equal(stringDowncase(al_str(head(hf))), "data")));
        })())))) {
      return xacMacFilterLocalRefs(tail(allS), vmap, tmap, cons(nm, acc));
    } else {
      return xacMacFilterLocalRefs(tail(allS), vmap, tmap, acc);
    }
  }
}

/** Test whether any symbol in `xs` is present in `sset`. */
// local
function xacMacAnyInSetP(xs: XacStrList, sset: XacStrSet): boolean {
  if ((xs === null)) {
    return null;
  } else if (sset.has(head(xs))) {
    return true;
  } else {
    return xacMacAnyInSetP(tail(xs), sset);
  }
}

/** Check whether any `defmacro` in `macs` is multi-wave (evaluates another module macro or mentions `defmacro`). */
// local
function xacMacAnyMultiWaveP(macs: readonly unknown[], mset: XacStrSet): boolean {
  if ((macs === null)) {
    return null;
  } else {
    const mf = head(macs);
    if ((xacProperListLenLoop(mf, 0n) < 4n)) {
      return true;
    } else {
      const ps = nth(2n, mf);
      const body = tail(tail(tail(mf)));
      const mlex = xacMacBindPs(ps, new Map());
      const esyms = xacMacScanEvalSyms(xacMacPushLex(body, mlex, null), null);
      const allS = xacMacAllSyms([body], null);
      if ((al_truthy(xacMacAnyInSetP(esyms, mset)) || al_truthy(xacStrListContainsP(allS, "defmacro")))) {
        return true;
      } else {
        return xacMacAnyMultiWaveP(tail(macs), mset);
      }
    }
  }
}

/**
 * Extract all compile-time referenced symbols (evaluated body, param/return types & refinements) of a module helper form.
 * When `multi-wave` is true, include all symbols in the helper body so quoted Wave-2 code cannot bypass conflict checks.
 */
// local
function xacMacHelperSyms(hf: unknown, vmap: ReadonlyMap<string, unknown>, tmap: ReadonlyMap<string, unknown>, multiWave: boolean): XacStrList {
  const hhd = stringDowncase(al_str(head(hf)));
  if ((al_equal(hhd, "struct") ||
    al_equal(hhd, "defstruct") ||
    al_equal(hhd, "data") ||
    al_equal(hhd, "type"))) {
    return xacMacAllSyms([tail(tail(hf))], null);
  } else if (((al_equal(hhd, "def") ||
      al_equal(hhd, "defun") ||
      al_equal(hhd, "def-") ||
      al_equal(hhd, "defun-local")) &&
    (xacProperListLenLoop(hf, 0n) >= 4n))) {
    const ps = nth(2n, hf);
    const hlex = xacMacBindPs(ps, new Map());
    const pm = xacMacScanParamMeta(ps, hlex, null, null);
    const rest0 = tail(tail(tail(hf)));
    const hasRet = (pairp(rest0) ? (al_truthy(xacArrowSymP(head(rest0))) ? pairp(tail(rest0)) : null) : null);
    const out1 = (al_truthy(hasRet) ? xacMacAllSyms([head(tail(rest0))], tail(pm)) : tail(pm));
    const stk1 = (
      (al_truthy(hasRet) && pairp(head(tail(rest0))) && pairp(tail(head(tail(rest0)))))
        ? cons(cons(head(tail(head(tail(rest0)))), mapPut(hlex, "result", true)), head(pm))
        : head(pm)
    );
    const rest1 = (al_truthy(hasRet) ? tail(tail(rest0)) : rest0);
    const hbody = xacSkipCapSpec(rest1);
    const es = xacMacScanEvalSyms(xacMacPushLex(hbody, hlex, stk1), out1);
    const allB = xacMacAllSyms([hbody], null);
    if (al_truthy(multiWave)) {
      return append(allB, es);
    } else {
      return xacMacFilterLocalRefs(allB, vmap, tmap, es);
    }
  } else {
    return null;
  }
}

/** Collect initial compile-time symbol roots from all `defmacro` bodies in `macs`. */
// local
function xacMacMacroRoots(macs: readonly unknown[], vmap: ReadonlyMap<string, unknown>, tmap: ReadonlyMap<string, unknown>, multiWave: boolean, acc: XacStrList): XacStrList {
  if ((macs === null)) {
    return acc;
  } else {
    const mf = head(macs);
    if ((xacProperListLenLoop(mf, 0n) < 4n)) {
      return xacMacMacroRoots(tail(macs), vmap, tmap, multiWave, xacMacAllSyms([mf], acc));
    } else {
      const ps = nth(2n, mf);
      const body = tail(tail(tail(mf)));
      const mlex = xacMacBindPs(ps, new Map());
      const esyms = xacMacScanEvalSyms(xacMacPushLex(body, mlex, null), null);
      const allS = xacMacAllSyms([body], null);
      const acc1 = (
        al_truthy(multiWave)
          ? append(allS, acc)
          : xacMacFilterLocalRefs(allS, vmap, tmap, append(esyms, acc))
      );
      return xacMacMacroRoots(tail(macs), vmap, tmap, multiWave, acc1);
    }
  }
}

/**
 * Follow reachable module-internal macro helpers and return true iff any genuinely free compile-time symbol hits
 * `amb-all`; if a reachable helper calls another module macro (indirect multi-wave), restart conservatively.
 */
// local
function xacMacReachConflictLoop(todo: XacStrList, macs: readonly unknown[], mset: XacStrSet, mDefs: XacStrSet, vmap: ReadonlyMap<string, unknown>, tmap: ReadonlyMap<string, unknown>, ambAll: XacStrSet, multiWave: boolean, seen: XacStrSet): boolean {
  if ((todo === null)) {
    return null;
  } else {
    const nm = head(todo);
    const rem = tail(todo);
    if (((stringFind(nm, "/", 0n) >= 0n) || seen.has(nm))) {
      return xacMacReachConflictLoop(rem, macs, mset, mDefs, vmap, tmap, ambAll, multiWave, seen);
    } else if (((!al_truthy(multiWave)) && mset.has(nm))) {
      return xacMacReachConflictLoop(xacMacMacroRoots(macs, vmap, tmap, true, null), macs, mset, mDefs, vmap, tmap, ambAll, true, new Map());
    } else if ((!mDefs.has(nm))) {
      if (ambAll.has(nm)) {
        return true;
      } else {
        return xacMacReachConflictLoop(rem, macs, mset, mDefs, vmap, tmap, ambAll, multiWave, mapPut(seen, nm, true));
      }
    } else {
      const s1 = mapPut(seen, nm, true);
      const t1 = (vmap.has(nm) ? append(xacMacHelperSyms(vmap.get(nm), vmap, tmap, multiWave), rem) : rem);
      const t2 = (tmap.has(nm) ? append(xacMacHelperSyms(tmap.get(nm), vmap, tmap, multiWave), t1) : t1);
      return xacMacReachConflictLoop(t2, macs, mset, mDefs, vmap, tmap, ambAll, multiWave, s1);
    }
  }
}

/** Check whether any `(struct ...)`/`(defstruct ...)` field spec in `body` references an ambient type not defined locally. */
// local
function xacMacStructTypeConflictP(body: unknown, localTyps: XacStrSet, ambTyps: XacStrSet): boolean {
  if ((!pairp(body))) {
    return null;
  } else {
    const f = head(body);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_truthy((() => {
        const hn = stringDowncase(al_str(head(f)));
        return (al_equal(hn, "struct") || al_equal(hn, "defstruct"));
      })()) &&
      pairp(tail(f)))) {
      const syms = xacMacAllSyms([tail(tail(f))], null);
      if (al_truthy(xacMacAnyOutsideP(syms, localTyps, ambTyps))) {
        return true;
      } else {
        return xacMacStructTypeConflictP(tail(body), localTyps, ambTyps);
      }
    } else {
      return xacMacStructTypeConflictP(tail(body), localTyps, ambTyps);
    }
  }
}

/** Return true iff any symbol in `syms` is in `target` and NOT in `local`. */
// local
function xacMacAnyOutsideP(syms: XacStrList, local: XacStrSet, target: XacStrSet): boolean {
  if ((syms === null)) {
    return null;
  } else {
    const s = head(syms);
    if ((target.has(s) && (!local.has(s)))) {
      return true;
    } else {
      return xacMacAnyOutsideP(tail(syms), local, target);
    }
  }
}

/** Check whether any `match`/`recv-match` pattern in `stk` mentions an ambient nullary ADT variant not defined in `m-defs`. */
// local
function xacMacMatchNullaryConflictP(stk: readonly unknown[], mDefs: XacStrSet, ambNulls: XacStrSet): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((!pairp(x))) {
      return xacMacMatchNullaryConflictP(rem, mDefs, ambNulls);
    } else {
      const hd = head(x);
      if ((symbolp(hd) &&
        al_truthy((() => {
          const hn = stringDowncase(al_str(hd));
          return (al_equal(hn, "match") || al_equal(hn, "recv-match"));
        })()))) {
        const cls = (
          al_equal(stringDowncase(al_str(hd)), "match")
            ? (pairp(tail(x)) ? tail(tail(x)) : null)
            : tail(x)
        );
        if (al_truthy(xacMacMatchClsNullaryP(cls, mDefs, ambNulls))) {
          return true;
        } else {
          return xacMacMatchNullaryConflictP(xacMacPushAny(tail(x), rem), mDefs, ambNulls);
        }
      } else {
        return xacMacMatchNullaryConflictP(cons(hd, cons(tail(x), rem)), mDefs, ambNulls);
      }
    }
  }
}

/** Check clause heads of one `match`/`recv-match` against `amb-nulls` (ignoring local defs). */
// local
function xacMacMatchClsNullaryP(cls: unknown, mDefs: XacStrSet, ambNulls: XacStrSet): boolean {
  if ((!pairp(cls))) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xacMacAnyOutsideP(xacMacAllSyms([head(cl)], null), mDefs, ambNulls)))) {
      return true;
    } else {
      return xacMacMatchClsNullaryP(tail(cls), mDefs, ambNulls);
    }
  }
}

/** Validate `(dep_1 ... dep_k target)`, check ambient type conflicts on deps, and collect `dep-exps`; returns `(cons target dep-exps)` or `nil`. */
// local
function xacMacScanInputMods(forms: unknown, ambTyps: XacStrSet, depExps: ReadonlyMap<string, XacStrSet>): unknown {
  if ((!pairp(forms))) {
    return null;
  } else {
    const m = head(forms);
    const rest = tail(forms);
    if (((!pairp(m)) ||
      (!symbolp(head(m))) ||
      (!(al_equal(stringDowncase(al_str(head(m))), "module"))) ||
      (!pairp(tail(m))) ||
      (!symbolp(head(tail(m)))))) {
      return null;
    } else {
      const body = tail(tail(m));
      const dt = xacMacModDefSet(body, new Map(), new Map());
      if (((al_len(ambTyps) > 0n) && al_truthy(xacMacStructTypeConflictP(body, tail(dt), ambTyps)))) {
        return null;
      } else if ((rest === null)) {
        return cons(m, depExps);
      } else {
        const dname = stringDowncase(al_str(head(tail(m))));
        const exps = xacMacModExports(body, head(dt), new Map());
        return xacMacScanInputMods(rest, ambTyps, mapPut(depExps, dname, exps));
      }
    }
  }
}

/**
 * Return true if `input` fails to parse or its compile-time macro scope, struct field types, or match patterns
 * can observe any ambient top-level declaration in `amb = (vec amb-all amb-types amb-nullaries)`.
 */
// local
function xacMacroInputConflictsP(input: string, amb: unknown): boolean {
  const ambAll = al_at(amb, 0n);
  const ambTyps = al_at(amb, 1n);
  const ambNulls = al_at(amb, 2n);
  if ((al_len(ambAll) === 0n)) {
    return null;
  } else {
    const r = xacParseLisp(input);
    if ((!al_truthy(head(r)))) {
      return true;
    } else {
      const scanned = xacMacScanInputMods(tail(r), ambTyps, new Map());
      if ((scanned === null)) {
        return true;
      } else {
        const target = head(scanned);
        const depExps = tail(scanned);
        const body = tail(tail(target));
        const idx = xacMacIndexTarget(body, depExps, null, new Map(), new Map(), new Map(), new Map());
        const macs = al_at(idx, 0n);
        const mset = al_at(idx, 1n);
        const mDefs = al_at(idx, 2n);
        const vmap = al_at(idx, 3n);
        const tmap = al_at(idx, 4n);
        return al_or(
          ((al_len(ambNulls) > 0n) ? xacMacMatchNullaryConflictP(body, mDefs, ambNulls) : null),
          () => (() => {
            const mw = xacMacAnyMultiWaveP(macs, mset);
            const roots = xacMacMacroRoots(macs, vmap, tmap, mw, null);
            return xacMacReachConflictLoop(roots, macs, mset, mDefs, vmap, tmap, ambAll, mw, new Map());
          })()
        );
      }
    }
  }
}

/**
 * Order a target's clean dependency closure by its own imports, independent of the caller's DFS order.
 * Pending names visit dependencies; pending source pairs finish visits. Ambient-bypassed deps return `'conflict`.
 */
// local
function xacMacroDepsLoop(pending: readonly unknown[], cleanDeps: ReadonlyMap<string, unknown>, conflictDeps: XacStrSet, seen: XacStrSet, acc: readonly XacStrPair[]): XacTagged<unknown> {
  if ((pending === null)) {
    return cons(sym("ok"), reverse(acc));
  } else {
    const item = head(pending);
    const rest = tail(pending);
    if (pairp(item)) {
      return xacMacroDepsLoop(rest, cleanDeps, conflictDeps, seen, cons(item, acc));
    } else if (seen.has(item)) {
      return xacMacroDepsLoop(rest, cleanDeps, conflictDeps, seen, acc);
    } else if (conflictDeps.has(item)) {
      return cons(sym("conflict"), null);
    } else if (cleanDeps.has(item)) {
      const dep = cleanDeps.get(item);
      return xacMacroDepsLoop(append(al_at(dep, 1n), cons(al_at(dep, 0n), rest)), cleanDeps, conflictDeps, mapPut(seen, item, true), acc);
    } else {
      return cons(sym("miss"), null);
    }
  }
}

/** Build the exact compiler input, return `'conflict` if a dependency was bypassed for caller shadowing, or `nil` if uncached. */
// local
function xacMacroModuleInput(part: unknown, cleanDeps: ReadonlyMap<string, unknown>, conflictDeps: XacStrSet): unknown {
  if (al_truthy(al_at(part, 3n))) {
    const imports = al_at(part, 2n);
    const pair = al_at(part, 0n);
    if ((imports === null)) {
      return tail(pair);
    } else {
      const deps = xacMacroDepsLoop(imports, cleanDeps, conflictDeps, new Map(), null);
      if (al_eq(head(deps), sym("ok"))) {
        return xacConcatPairContentsLoop(append(tail(deps), [pair]), null);
      } else if (al_eq(head(deps), sym("conflict"))) {
        return sym("conflict");
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Only a single macro-free module with the target name can replace one source pair in the bundle. */
// local
function xacMacroModuleOutputP(out: string, name: string): boolean {
  return (
    (!al_truthy(xacMayHaveDefmacroP(out)))
      ? (() => {
        const r = xacParseLisp(out);
        const forms = tail(r);
        const form = (pairp(forms) ? head(forms) : null);
        return (
          al_truthy(head(r))
            ? (
              pairp(form) &&
              (
                al_bool((tail(forms) === null)) &&
                (
                  al_eq(head(form), sym("module")) &&
                  (
                    pairp(tail(form)) &&
                    (
                      symbolp(head(tail(form))) &&
                      (al_equal(al_str(head(tail(form))), name) && al_bool((xacProperListLenLoop(form, 0n) >= 2n)))
                    )
                  )
                )
              )
            )
            : null
        );
      })()
      : null
  );
}

/** Cache only the expanded target. Keep its raw text when the closure is incomplete or expansion is rejected. */
// local
/** @caps (!fs !exec !try) */
function xacMacroModule(runner: unknown, ctx: unknown, src: string, input: unknown, name: string): string {
  const entry = (al_truthy(input) ? xacMacroEntry(ctx, "mod", xacMacroKey(ctx, "mod", input)) : null);
  const hit = (al_truthy(entry) ? xacMacroRead(entry) : null);
  if (stringp(hit)) {
    return hit;
  } else {
    const skip = xacMacroEntry(ctx, "skip", xacMacroKey(ctx, "skip", (al_truthy(input) ? input : src)));
    if (al_equal(xacMacroRead(skip), "skip")) {
      return src;
    } else if ((input === null)) {
      xacMacroPublish(ctx, skip, "skip");
      return src;
    } else {
      const r = xacMacroRunSnapshot(runner, "xa-expand-module-private-macros-source", input);
      const rc = nth(0n, r);
      const out = nth(1n, r);
      if (((rc === 0n) && al_truthy(xacMacroModuleOutputP(out, name)))) {
        xacMacroPublish(ctx, entry, out);
        return out;
      } else {
        const msg = (out + nth(2n, r));
        if (((rc === 0n) ||
          (stringFind(msg, "NOT_PRIVATE_MODULE:", 0n) >= 0n) ||
          (stringFind(msg, "Unknown exported function", 0n) >= 0n))) {
          xacMacroPublish(ctx, skip, "skip");
        }
        return src;
      }
    }
  }
}

/**
 * Preserve bundle order and index preceding macro-free modules, bypassing Tier 1 without publishing `skip_` when
 * caller top-level names overlap free compile-time references of the target's macros or its type/pattern scopes.
 */
// local
/** @caps (!fs !exec !try) */
function xacMacroModulesLoop(runner: unknown, ctx: unknown, parts: readonly unknown[], amb: unknown, cleanDeps: ReadonlyMap<string, unknown>, conflictDeps: XacStrSet, acc: readonly XacStrPair[]): readonly XacStrPair[] {
  const part = head(parts);
  const item = al_at(part, 0n);
  if ((tail(parts) === null)) {
    return reverse(cons(item, acc));
  } else {
    const src = tail(item);
    const hasMac = xacMayHaveDefmacroP(src);
    const input = (al_truthy(hasMac) ? xacMacroModuleInput(part, cleanDeps, conflictDeps) : null);
    const conflict = (
      al_truthy(hasMac)
        ? (
          al_eq(input, sym("conflict"))
            ? true
            : (stringp(input) ? xacMacroInputConflictsP(input, amb) : null)
        )
        : null
    );
    const next = ((!al_truthy(hasMac)) ? item : (al_truthy(conflict) ? item : cons(head(item), xacMacroModule(runner, ctx, src, input, al_at(part, 1n)))));
    const cdeps = (
      (al_truthy(conflict) && stringp(al_at(part, 1n)))
        ? mapPut(conflictDeps, al_at(part, 1n), true)
        : conflictDeps
    );
    const clean = (
      (al_truthy(al_at(part, 3n)) && (xacMayHaveDefmacroP(tail(next)) === null))
        ? mapPut(cleanDeps, al_at(part, 1n), [next, al_at(part, 2n)])
        : cleanDeps
    );
    return xacMacroModulesLoop(runner, ctx, tail(parts), amb, clean, cdeps, cons(next, acc));
  }
}

/** Materialize imports and carry one cache context through both expansion tiers. */
// local
/** @caps (!fs !exec !try) */
function xacPrepareBundledFileEx(opts: XacOpts, entryPath: string, libOk: boolean, selfDir: string, runner: unknown): XacTagged<unknown> {
  const dres = xacResolveEntryDepsInfo(opts, entryPath, libOk);
  if (al_eq(head(dres), sym("err"))) {
    return dres;
  } else if (al_eq(head(dres), sym("direct"))) {
    return cons(sym("direct"), entryPath);
  } else {
    const resolved = tail(dres);
    const pairs = xacDepSourcePairs(resolved, null);
    const macRunner = (
      (al_truthy(xacMacroCacheEnabledP(opts)) && al_truthy(xacMacroPairsP(pairs)))
        ? (
          al_truthy(runner)
            ? runner
            : (() => {
              const r = xacResolveCompiler(opts, selfDir);
              if (al_truthy(head(r))) {
                return cons(null, tail(r));
              } else {
                return null;
              }
            })()
        )
        : null
    );
    const ctx = (al_truthy(macRunner) ? xacMacroContext(opts, tail(macRunner)) : null);
    const amb = (al_truthy(ctx) ? xacMacroAmbientScope(resolved, new Map(), new Map(), new Map()) : null);
    const parts = (
      al_truthy(amb)
        ? xacMacroModulesLoop(macRunner, ctx, resolved, amb, new Map(), new Map(), null)
        : pairs
    );
    const src = xacConcatPairContentsLoop(parts, null);
    return xacLetOkWith(e(cons(sym("err"), e)), stage(xacStageSource(src))(), cons(sym("bundled"), cons([stage, ctx, macRunner], tail(stage))));
  }
}

/** Return a self-contained entry directly or snapshot resolved imports for source tooling. */
/** @caps (!fs !exec !try) */
export function xacPrepareBundledFile(opts: XacOpts, entryPath: string, selfDir: string): XacTagged<unknown> {
  return xacPrepareBundledFileEx(opts, entryPath, null, selfDir, null);
}

/** Release only the staging snapshot, not the cache context or any of its entries. */
/** @caps (!fs !exec !try) */
export function xacCleanupBundle(bpair: unknown): unknown {
  if (al_truthy(bpair)) {
    return xacCleanupSourceStage(al_at(head(bpair), 0n));
  } else {
    return null;
  }
}

/** Return the length of a proper list, or -1 if the list is dotted/improper. */
export function xacProperListLenLoop(xs: unknown, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xacProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Test whether an AST node is a symbol beginning with '!' (capability annotation). */
export function xacBangSymP(x: unknown): boolean {
  return (
    symbolp(x)
      ? (() => {
        const s = al_str(x);
        return (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Lowercase a symbol name and strip a leading '!' if present. */
export function xacUnbangStr(sym_2: string): string {
  const s = stringDowncase(al_str(sym_2));
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    return al_sub(s, 1n, al_len(s));
  } else {
    return s;
  }
}

/** Test whether an AST node is the return-type arrow symbol '->'. */
export function xacArrowSymP(x: unknown): boolean {
  return (symbolp(x) && al_equal(stringDowncase(al_str(x)), "->"));
}

/** Check whether a lowercased capability name (including 'dyn') is recognized in function signatures. */
export function xacValidCapNameP(low: string): boolean {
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

/** Check whether an AST node is a valid '!cap' capability symbol. */
export function xacValidCapSymP(x: unknown): boolean {
  return (al_truthy(xacBangSymP(x)) ? xacValidCapNameP(xacUnbangStr(x)) : null);
}

/** Check whether an AST node is a non-empty proper list of valid '!cap' capability symbols. */
export function xacValidCapListP(xs: unknown): boolean {
  if (((xs === null) || (!pairp(xs)))) {
    return null;
  } else if ((tail(xs) === null)) {
    return xacValidCapSymP(head(xs));
  } else {
    return (al_truthy(xacValidCapSymP(head(xs))) ? xacValidCapListP(tail(xs)) : null);
  }
}

/** Test whether an AST node is a valid capability annotation (single '!cap' or list of them). */
export function xacCapFormP(x: unknown): boolean {
  return al_or(xacValidCapSymP(x), () => xacValidCapListP(x));
}

/** Skip an optional leading capability annotation before a function's contract/body forms. */
export function xacSkipCapSpec(forms: unknown): unknown {
  if ((pairp(forms) && al_truthy(xacCapFormP(head(forms))) && pairp(tail(forms)))) {
    return tail(forms);
  } else {
    return forms;
  }
}

/** Check whether a symbol names a built-in primitive or container type in contract/refinement scanning. */
export function xacKnownPrimTypeP(sym_2: unknown): boolean {
  if ((!symbolp(sym_2))) {
    return null;
  } else {
    const s = xacUnbangStr(sym_2);
    return (
      al_equal(s, "i64") ||
      (
        al_equal(s, "int") ||
        (
          al_equal(s, "integer") ||
          (
            al_equal(s, "fixnum") ||
            (
              al_equal(s, "num") ||
              (
                al_equal(s, "number") ||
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
                                                          (
                                                            al_equal(s, "list") ||
                                                            (
                                                              al_equal(s, "pair") ||
                                                              (
                                                                al_equal(s, "fn") ||
                                                                (
                                                                  al_equal(s, "function") ||
                                                                  (al_equal(s, "values") || (al_equal(s, "struct") || al_equal(s, "future")))
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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

/** Count the number of type parameters declared on a struct or ADT header form. */
export function xacTparamCnt(hdr: unknown): bigint {
  if (symbolp(hdr)) {
    return 0n;
  } else if ((pairp(hdr) && symbolp(head(hdr)) && pairp(tail(hdr)))) {
    const n = xacProperListLenLoop(tail(hdr), 0n);
    if ((n > 0n)) {
      return n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Extract the lowercased type name from a struct/data header symbol or parameterized list. */
export function xacTypeHdrName(hdr: unknown): unknown {
  if (symbolp(hdr)) {
    return stringDowncase(al_str(hdr));
  } else if ((pairp(hdr) && symbolp(head(hdr)))) {
    return stringDowncase(al_str(head(hdr)));
  } else {
    return null;
  }
}

/** Find the index of the final '/' byte in a string, scanning forward. */
export function xacLastSlashIdx(s: string, i: bigint, last: bigint): bigint {
  if ((i >= al_len(s))) {
    return last;
  } else {
    return xacLastSlashIdx(s, al_wrap((i + 1n)), ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Parse optional :as alias and :only symbol-list clauses from an (import ...) form. */
export function xacParseImpAliasOnly(opts: unknown, alias: unknown, onlys: readonly unknown[], hasOnly: boolean): readonly unknown[] {
  if ((opts === null)) {
    return [alias, onlys, hasOnly];
  } else if ((!pairp(opts))) {
    return [alias, onlys, hasOnly];
  } else {
    const kw = head(opts);
    if ((symbolp(kw) && pairp(tail(opts)))) {
      const ks = stringDowncase(al_str(kw));
      if (al_equal(ks, ":as")) {
        const al = (symbolp(head(tail(opts))) ? stringDowncase(al_str(head(tail(opts)))) : alias);
        return xacParseImpAliasOnly(tail(tail(opts)), al, onlys, hasOnly);
      } else if (al_equal(ks, ":only")) {
        const ol = ((xacProperListLenLoop(head(tail(opts)), 0n) >= 0n) ? head(tail(opts)) : onlys);
        return xacParseImpAliasOnly(tail(tail(opts)), alias, ol, true);
      } else {
        return [alias, onlys, hasOnly];
      }
    } else {
      return [alias, onlys, hasOnly];
    }
  }
}

/** Bind imported module type arities into the active type map under qualified and/or unqualified names. */
export function xacBindImportedTkeys(keys: XacStrList, tm: string, pfx: unknown, unqual: boolean, tmap: XacStrIntMap): XacStrIntMap {
  if ((keys === null)) {
    return tmap;
  } else {
    const k = head(keys);
    const ar = tmap.get((tm + "/" + k));
    if ((ar === null)) {
      return xacBindImportedTkeys(tail(keys), tm, pfx, unqual, tmap);
    } else {
      const t1 = ((!(pfx === null)) ? mapPut(tmap, (pfx + "/" + k), ar) : tmap);
      const t2 = (al_truthy(unqual) ? mapPut(t1, k, ar) : t1);
      return xacBindImportedTkeys(tail(keys), tm, pfx, unqual, t2);
    }
  }
}

/** Collect lowercased string names from a list of symbol AST nodes. */
export function xacSymNamesLoop(xs: readonly unknown[], acc: XacStrList): XacStrList {
  if ((xs === null)) {
    return reverse(acc);
  } else if (symbolp(head(xs))) {
    return xacSymNamesLoop(tail(xs), cons(stringDowncase(al_str(head(xs))), acc));
  } else {
    return xacSymNamesLoop(tail(xs), acc);
  }
}

/** Apply an (import ...) form's exported type declarations into the current scope's type map. */
export function xacApplyImpTypes(f: [unknown, unknown], curMod: unknown, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap): XacStrIntMap {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return tmap;
  } else {
    const tm = stringDowncase(al_str(head(tail(f))));
    const parsed = xacParseImpAliasOnly(tail(tail(f)), null, null, null);
    const al = al_at(parsed, 0n);
    const onlys = al_at(parsed, 1n);
    const hason = al_at(parsed, 2n);
    const allkeys = (() => {
      const mt = mtyps.get(tm);
      if ((mt === null)) {
        return null;
      } else {
        return mapKeys(mt);
      }
    })();
    const keys = (al_truthy(hason) ? xacSymNamesLoop(onlys, null) : allkeys);
    const pfx = ((al === null) ? tm : al);
    const t1 = xacBindImportedTkeys(allkeys, tm, pfx, null, tmap);
    if ((al === null)) {
      return xacBindImportedTkeys(keys, tm, null, true, t1);
    } else {
      return t1;
    }
  }
}

/** Collect struct/data/type-alias arities and imported type bindings across top-level and module forms. */
export function xacCollectTdeclsLoop(forms: readonly unknown[], curMod: unknown, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap): XacStrIntMap {
  if ((forms === null)) {
    return tmap;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mname = stringDowncase(al_str(head(tail(f))));
        const inTmap = xacCollectTdeclsLoop(tail(tail(f)), mname, tmap, mexps, mtyps);
        return xacCollectTdeclsLoop(rem, curMod, inTmap, mexps, mtyps);
      } else if (((al_equal(hn, "struct") ||
          al_equal(hn, "defstruct") ||
          al_equal(hn, "data") ||
          al_equal(hn, "type")) &&
        pairp(tail(f)))) {
        const nm = xacTypeHdrName(head(tail(f)));
        if ((nm === null)) {
          return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps);
        } else {
          const ar = xacTparamCnt(head(tail(f)));
          const t1 = ((curMod === null) ? mapPut(tmap, nm, ar) : mapPut(tmap, (curMod + "/" + nm), ar));
          const mt1 = (
            (curMod === null)
              ? mtyps
              : mapPut(mtyps, curMod, mapPut(al_map_get_or(mtyps, curMod, new Map()), nm, true))
          );
          return xacCollectTdeclsLoop(rem, curMod, t1, mexps, mt1);
        }
      } else if (al_equal(hn, "import")) {
        return xacCollectTdeclsLoop(rem, curMod, xacApplyImpTypes(f, curMod, tmap, mexps, mtyps), mexps, mtyps);
      } else {
        return xacCollectTdeclsLoop(rem, curMod, tmap, mexps, mtyps);
      }
    }
  }
}

/** Apply top-level (import ...) type bindings to build the effective type map for a scope. */
export function xacResolveImpTmapLoop(forms: readonly unknown[], curMod: unknown, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap): XacStrIntMap {
  if ((forms === null)) {
    return tmap;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mname = stringDowncase(al_str(head(tail(f))));
        const mt = mtyps.get(mname);
        const modT = ((mt === null) ? tmap : xacBindImportedTkeys(mapKeys(mt), mname, null, true, tmap));
        const _sub = xacResolveImpTmapLoop(tail(tail(f)), mname, modT, mexps, mtyps);
        return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps);
      } else if (al_equal(hn, "import")) {
        return xacResolveImpTmapLoop(rem, curMod, xacApplyImpTypes(f, curMod, tmap, mexps, mtyps), mexps, mtyps);
      } else {
        return xacResolveImpTmapLoop(rem, curMod, tmap, mexps, mtyps);
      }
    }
  }
}

/** Check whether every element of a list is a well-formed Alien type expression under tmap. */
export function xacTypeExprListP(xs: unknown, tmap: XacStrIntMap): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xacTypeExprP(head(xs), tmap)))) {
    return xacTypeExprListP(tail(xs), tmap);
  } else {
    return null;
  }
}

/** Check closed-union members, where the nullable `nil` member is legal beside ordinary type expressions. */
export function xacUnionMemberListP(xs: unknown, tmap: XacStrIntMap): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && ((head(xs) === null) || al_truthy(xacTypeExprP(head(xs), tmap))))) {
    return xacUnionMemberListP(tail(xs), tmap);
  } else {
    return null;
  }
}

/** Recognize a well-formed closed union so `(list (or i64 str))` is read as a type, never as a refinement predicate. */
export function xacOrTypeExprP(p0: unknown, tmap: XacStrIntMap): boolean {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
          ? (
            (!(head(p0) === null))
              ? (al_equal(stringDowncase(al_str(head(p0))), "or") ? xacTypeExprP(p0, tmap) : null)
              : null
          )
          : null
      )
      : null
  );
}

/** Check whether an AST node is a syntactically valid `!cap` or `!e` effect symbol inside a 3-arg `fn` type. */
export function xacFnEffSymP(x: unknown, allowPure: boolean): boolean {
  if ((!symbolp(x))) {
    return null;
  } else {
    const raw = al_str(x);
    return (
      (al_len(raw) > 1n)
        ? (
          (al_at(raw, 0n) === 33n)
            ? (
              (bytesFindByte(raw, 0n, 47n) < 0n)
                ? (() => {
                  const low = stringDowncase(al_sub(raw, 1n, al_len(raw)));
                  return (
                    al_truthy((al_truthy(allowPure) ? allowPure : al_bool((!(al_equal(low, "pure"))))))
                      ? (
                        al_equal(low, "pure")
                          ? true
                          : al_or(
                            xacValidCapNameP(low),
                            () => al_bool((!(al_equal(low, "vec") ||
                              al_equal(low, "map") ||
                              al_equal(low, "i64-vec") ||
                              al_equal(low, "f64-vec") ||
                              al_equal(low, "f32-vec") ||
                              al_equal(low, "i32-vec") ||
                              al_equal(low, "u8-vec"))))
                          )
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
}

/** Check whether a non-empty proper list contains only valid `!cap`/`!e` effect symbols (excluding `!pure`). */
export function xacFnEffListP(xs: unknown): boolean {
  if (((xs === null) || (!pairp(xs)))) {
    return null;
  } else if ((tail(xs) === null)) {
    return xacFnEffSymP(head(xs), null);
  } else {
    return (al_truthy(xacFnEffSymP(head(xs), null)) ? xacFnEffListP(tail(xs)) : null);
  }
}

/** Check whether the 3rd argument of `(fn (A ...) R eff)` is a valid effect annotation (`()`, `!pure`, `!cap`/`!e`, or list). */
export function xacFnEffSyntaxP(eff: unknown): boolean {
  if ((eff === null)) {
    return true;
  } else if (symbolp(eff)) {
    return xacFnEffSymP(eff, true);
  } else if (pairp(eff)) {
    return xacFnEffListP(eff);
  } else {
    return null;
  }
}

/** Largest element count a length-indexed vector type may declare, matching the compiler's static bound. */
export function xacVecLenMax(): bigint {
  return 1048576n;
}

/** Check whether an AST node is a usable length index of `(vec T N)` / `(f64-vec N)`: an integer in `0..1048576`. */
export function xacVecLenOkP(x: unknown): boolean {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= 0n)) && al_bool((x <= xacVecLenMax())))));
}

/** Recognize the five unboxed typed-array heads that accept a length index, e.g. `(f64-vec 4)`. */
export function xacTypedVecHeadP(s: string): boolean {
  return (
    al_equal(s, "f64-vec") ||
    (
      al_equal(s, "i64-vec") ||
      (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
    )
  );
}

/**
 * Check whether every argument of a user-declared parameterized type parses, allowing effect arguments
 * (`(Router !io)`, `(Router !pure)`, `(Router !e)`, `(Handler ())`, `(Handler (!io !fs))`) where bound.
 */
export function xacTargListP(xs: unknown, tmap: XacStrIntMap): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && (al_truthy(xacFnEffSyntaxP(head(xs))) || al_truthy(xacTypeExprP(head(xs), tmap))))) {
    return xacTargListP(tail(xs), tmap);
  } else {
    return null;
  }
}

/** Validate whether an AST form is a recognized primitive, compound, or declared user type expression. */
export function xacTypeExprP(expr: unknown, tmap: XacStrIntMap): boolean {
  if (symbolp(expr)) {
    const ls = stringDowncase(al_str(expr));
    return al_or(xacKnownPrimTypeP(expr), () => al_bool((al_map_get_or(tmap, ls, -1n) === 0n)));
  } else if ((pairp(expr) &&
    (xacProperListLenLoop(expr, 0n) >= 0n) &&
    symbolp(head(expr)) &&
    (!(head(expr) === null)) &&
    (!(al_eq(head(expr), true))))) {
    const hd = head(expr);
    const args = tail(expr);
    const hs = stringDowncase(al_str(hd));
    const s = xacUnbangStr(hd);
    const n = xacProperListLenLoop(args, 0n);
    if (al_equal(s, "vec")) {
      return (
        al_truthy(((n === 1n) ? true : ((n === 2n) ? xacVecLenOkP(head(tail(args))) : null)))
          ? xacTypeExprP(head(args), tmap)
          : null
      );
    } else if (al_truthy(xacTypedVecHeadP(s))) {
      return ((n === 1n) ? xacVecLenOkP(head(args)) : null);
    } else if ((al_equal(hs, "list") || al_equal(hs, "pvec") || al_equal(hs, "?") || al_equal(hs, "future"))) {
      return ((n === 1n) ? xacTypeExprP(head(args), tmap) : null);
    } else if ((al_equal(hs, "pair") || al_equal(s, "map"))) {
      return ((n === 2n) ? xacTypeExprListP(args, tmap) : null);
    } else if (al_equal(hs, "pid")) {
      return ((n === 1n) ? xacTypeExprP(head(args), tmap) : null);
    } else if (al_equal(hs, "or")) {
      return ((n >= 2n) ? xacUnionMemberListP(args, tmap) : null);
    } else if (al_equal(hs, "values")) {
      return xacTypeExprListP(args, tmap);
    } else if (al_equal(hs, "tuple")) {
      return ((n >= 1n) ? xacTypeExprListP(args, tmap) : null);
    } else if (al_equal(hs, "struct")) {
      return ((n === 1n) ? xacTypeExprP(head(args), tmap) : null);
    } else if ((al_equal(hs, "fn") || al_equal(hs, "function"))) {
      return (
        al_truthy(((n === 2n) ? true : ((n === 3n) ? xacFnEffSyntaxP(nth(2n, args)) : null)))
          ? (
            (xacProperListLenLoop(head(args), 0n) >= 0n)
              ? (al_truthy(xacTypeExprListP(head(args), tmap)) ? xacTypeExprP(head(tail(args)), tmap) : null)
              : null
          )
          : null
      );
    } else {
      const nt = al_map_get_or(tmap, hs, 0n);
      return ((nt > 0n) ? ((n === nt) ? xacTargListP(args, tmap) : null) : null);
    }
  } else {
    return null;
  }
}

/**
 * Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: true when an unquoted `result`
 * symbol occurs anywhere in a form, call heads included (skips quote and __xa_vec_lit subforms).
 */
export function xacRetMentionsResultLoop(stk: readonly unknown[]): boolean {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      if (al_equal(stringDowncase(al_str(e)), "result")) {
        return true;
      } else {
        return xacRetMentionsResultLoop(rem);
      }
    } else if (pairp(e)) {
      const hd = head(e);
      if ((symbolp(hd) &&
        (al_equal(stringDowncase(al_str(hd)), "quote") || al_equal(al_str(hd), "__xa_vec_lit")))) {
        return xacRetMentionsResultLoop(rem);
      } else {
        return xacRetMentionsResultLoop(cons(head(e), cons(tail(e), rem)));
      }
    } else {
      return xacRetMentionsResultLoop(rem);
    }
  }
}

/** Mirror of the compiler's xa-ret-pred-head-p: does a return spec's second item start with a refinement predicate? */
export function xacRetPredHeadP(p0: unknown): boolean {
  return (
    pairp(p0)
      ? (
        symbolp(head(p0))
          ? (() => {
            const s = stringDowncase(al_str(head(p0)));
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
                                                            (al_equal(s, "stringp") || (al_equal(s, "symbolp") || al_equal(s, "futurep")))
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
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

/**
 * Mirror the compiler's return splitter (xa-split-ret-refinement-tp): is a 2-element return spec `(T0 P0)` a
 * refinement (runtime ensures P0)? Keeps the anti-skip contract count >= the contracts the compiler emits.
 */
export function xacRetHasRefinementP(rawret: unknown, tmap: XacStrIntMap, resIsTp: boolean): boolean {
  if ((pairp(rawret) && (xacProperListLenLoop(rawret, 0n) === 2n))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    const ment = ((!al_truthy(resIsTp)) ? xacRetMentionsResultLoop([p0]) : null);
    if ((!pairp(p0))) {
      return null;
    } else if ((!symbolp(t0))) {
      return true;
    } else {
      const ts = stringDowncase(al_str(t0));
      const ar = al_map_get_or(tmap, ts, -1n);
      if ((al_equal(ts, "values") ||
        al_equal(ts, "fn") ||
        al_equal(ts, "struct") ||
        al_equal(ts, "?") ||
        al_equal(ts, "tuple"))) {
        return null;
      } else if ((al_equal(ts, "or") || al_equal(ts, "pid"))) {
        return al_bool((!(al_truthy(xacTypeExprP(rawret, tmap)))));
      } else if ((ar > 0n)) {
        return ment;
      } else if ((al_equal(ts, "list") ||
        al_equal(ts, "vec") ||
        al_equal(ts, "pvec") ||
        al_equal(ts, "!vec") ||
        al_equal(ts, "future"))) {
        return (
          al_truthy(ment)
            ? ment
            : (al_truthy(xacRetPredHeadP(p0)) ? al_bool((!(al_truthy(xacOrTypeExprP(p0, tmap))))) : null)
        );
      } else {
        return true;
      }
    }
  } else {
    return null;
  }
}

/** Return true when a function header's type-parameter list declares a parameter named `result` (case-insensitive). */
export function xacHdrResultTparamP(hdr: unknown): boolean {
  return (pairp(hdr) ? xacSymListHasResultP(tail(hdr)) : null);
}

/**
 * Scan a (possibly improper) list for a symbol spelled `result` in any letter case, looking inside Wave-T9C
 * `(a Trait ...)` constraint entries so a constrained type parameter named `result` is still seen.
 */
export function xacSymListHasResultP(xs: unknown): boolean {
  if ((!pairp(xs))) {
    return null;
  } else if ((symbolp(head(xs)) && al_equal(stringDowncase(al_str(head(xs))), "result"))) {
    return true;
  } else if ((pairp(head(xs)) &&
    symbolp(head(head(xs))) &&
    al_equal(stringDowncase(al_str(head(head(xs)))), "result"))) {
    return true;
  } else {
    return xacSymListHasResultP(tail(xs));
  }
}

/** Accept a plain `name` or polymorphic `(name tp ...)` function header (the compiler emits contracts for both). */
export function xacDefHeaderP(hdr: unknown): boolean {
  return (symbolp(hdr) || (pairp(hdr) && symbolp(head(hdr))));
}

/** Scan leading requires/ensures/decreases contract clauses to check if any non-empty ensures clause is present. */
export function xacSplitContractsHasEnsP(forms: unknown, hasEns: boolean): boolean {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hd = stringDowncase(al_str(head(head(forms))));
    if (al_equal(hd, "ensures")) {
      return xacSplitContractsHasEnsP(tail(forms), (al_truthy(hasEns) ? hasEns : pairp(tail(head(forms)))));
    } else if ((al_equal(hd, "requires") || al_equal(hd, "decreases"))) {
      return xacSplitContractsHasEnsP(tail(forms), hasEns);
    } else {
      return hasEns;
    }
  } else {
    return hasEns;
  }
}

/** Determine whether a top-level function definition (plain or polymorphic header) declares a return refinement or ensures postcondition. */
export function xacDefunHasEnsuresWith(f: unknown, tmap: XacStrIntMap): boolean {
  if ((pairp(f) &&
    (al_eq(head(f), sym("defun")) ||
      al_eq(head(f), sym("defun-local")) ||
      al_eq(head(f), sym("def")) ||
      al_eq(head(f), sym("def-"))) &&
    (xacProperListLenLoop(f, 0n) >= 4n) &&
    al_truthy(xacDefHeaderP(head(tail(f)))))) {
    const after = tail(tail(tail(f)));
    const resTp = xacHdrResultTparamP(head(tail(f)));
    if ((pairp(after) && al_truthy(xacArrowSymP(head(after))))) {
      if ((xacProperListLenLoop(after, 0n) >= 3n)) {
        const rawret = head(tail(after));
        if (al_truthy(xacRetHasRefinementP(rawret, tmap, resTp))) {
          return true;
        } else {
          return xacSplitContractsHasEnsP(xacSkipCapSpec(tail(tail(after))), null);
        }
      } else {
        return null;
      }
    } else {
      return xacSplitContractsHasEnsP(xacSkipCapSpec(after), null);
    }
  } else {
    return null;
  }
}

/** Check whether a function definition declares an ensures contract using no extra user type map. */
export function xacDefunHasEnsuresP(f: unknown): boolean {
  return xacDefunHasEnsuresWith(f, new Map());
}

/**
 * Test whether a top-level form is a Wave-T9C `(impl (Trait Type) (def m ...) ...)` declaration whose method
 * clauses hold ordinary def bodies the contract and spec scanners must still see.
 */
export function xacIsImplFormP(f: unknown): boolean {
  return (
    pairp(f) &&
    (
      symbolp(head(f)) &&
      (al_equal(stringDowncase(al_str(head(f))), "impl") && (pairp(tail(f)) && pairp(head(tail(f)))))
    )
  );
}

/**
 * Test whether an impl declaration is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
 * whose first form is a constraint list (its head is itself a pair) rather than the `(Trait Type)` header.
 */
export function xacImplConstrainedP(f: unknown): boolean {
  return (al_truthy(xacIsImplFormP(f)) ? pairp(head(head(tail(f)))) : null);
}

/**
 * Method clauses of an impl declaration (its def forms), skipping a Wave-T11 leading constraint list, or nil
 * for any other form.
 */
export function xacImplClauses(f: unknown): unknown {
  if ((!al_truthy(xacIsImplFormP(f)))) {
    return null;
  } else if (al_truthy(xacImplConstrainedP(f))) {
    if (pairp(tail(tail(f)))) {
      return tail(tail(tail(f)));
    } else {
      return null;
    }
  } else {
    return tail(tail(f));
  }
}

/**
 * Test whether a form introduces a trait default method: the `def` and `defun` heads a `(trait ...)` body may
 * use. The private `def-` and `defun-local` heads are not among them (`xa-tr-trait-def-head-p` in
 * `src/xa_comp_traits.aln` is the compiler's own answer), so a trait entry written with one is never scanned
 * here as a default method the compiler then rejects.
 */
export function xacDefClauseP(m: unknown): boolean {
  return (
    pairp(m)
      ? (
        symbolp(head(m))
          ? (() => {
            const h = stringDowncase(al_str(head(m)));
            return (al_equal(h, "def") || al_equal(h, "defun"));
          })()
          : null
      )
      : null
  );
}

/** Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification. */
export function xacSuperKwP(x: unknown): boolean {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(stringDowncase(al_str(x)), ":super")));
}

/**
 * Test whether a top-level form is a `(trait (Ord a) ...)` declaration, whose Wave-T11 body may carry default
 * `(def ...)` methods the contract and spec scanners must still see.
 */
export function xacIsTraitFormP(f: unknown): boolean {
  return (
    pairp(f) &&
    (symbolp(head(f)) && (al_equal(stringDowncase(al_str(head(f))), "trait") && pairp(tail(f))))
  );
}

/**
 * Collect the default `(def ...)` methods of a trait body, skipping bare method signatures and every
 * `:super <spec>` pair.
 */
export function xacTraitDefsLoop(ms: unknown, acc: unknown): unknown {
  if ((!pairp(ms))) {
    return reverse(acc);
  } else if (al_truthy(xacSuperKwP(head(ms)))) {
    return xacTraitDefsLoop((pairp(tail(ms)) ? tail(tail(ms)) : null), acc);
  } else if (al_truthy(xacDefClauseP(head(ms)))) {
    return xacTraitDefsLoop(tail(ms), cons(head(ms), acc));
  } else {
    return xacTraitDefsLoop(tail(ms), acc);
  }
}

/** Default method clauses of a trait declaration, or nil for any other form. */
export function xacTraitClauses(f: unknown): unknown {
  if (al_truthy(xacIsTraitFormP(f))) {
    return xacTraitDefsLoop(tail(tail(f)), null);
  } else {
    return null;
  }
}

/** Count functions with ensures/refinement contracts across top-level and module forms to guard against silent proof skipping. */
export function xacCountContractsLoop(forms: readonly unknown[], acc: bigint, curMod: unknown, baseTmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap): bigint {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      pairp(tail(tail(f))))) {
      const mname = stringDowncase(al_str(head(tail(f))));
      const mt = mtyps.get(mname);
      const modT = ((mt === null) ? baseTmap : xacBindImportedTkeys(mapKeys(mt), mname, null, true, baseTmap));
      const subCnt = xacCountContractsLoop(tail(tail(f)), 0n, mname, modT, modT, mexps, mtyps);
      return xacCountContractsLoop(rem, (acc + subCnt), curMod, baseTmap, tmap, mexps, mtyps);
    } else if ((pairp(f) && al_eq(head(f), sym("import")))) {
      const nt = xacApplyImpTypes(f, curMod, tmap, mexps, mtyps);
      return xacCountContractsLoop(rem, acc, curMod, baseTmap, nt, mexps, mtyps);
    } else if (al_truthy(xacIsImplFormP(f))) {
      const subCnt = xacCountContractsLoop(xacImplClauses(f), 0n, curMod, baseTmap, tmap, mexps, mtyps);
      return xacCountContractsLoop(rem, (acc + subCnt), curMod, baseTmap, tmap, mexps, mtyps);
    } else if (al_truthy(xacIsTraitFormP(f))) {
      const subCnt = xacCountContractsLoop(xacTraitClauses(f), 0n, curMod, baseTmap, tmap, mexps, mtyps);
      return xacCountContractsLoop(rem, (acc + subCnt), curMod, baseTmap, tmap, mexps, mtyps);
    } else {
      return xacCountContractsLoop(rem, (al_truthy(xacDefunHasEnsuresWith(f, tmap)) ? (acc + 1n) : acc), curMod, baseTmap, tmap, mexps, mtyps);
    }
  }
}

/** Collect all declared struct/data/type-alias arities and per-module type sets across a parsed program. */
export function xacCollectModTdeclsState(forms: readonly unknown[], curMod: unknown, tmap: XacStrIntMap, mtyps: XacModTypeMap): [XacStrIntMap, XacModTypeMap] {
  if ((forms === null)) {
    return cons(tmap, mtyps);
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xacCollectModTdeclsState(rem, curMod, tmap, mtyps);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mname = stringDowncase(al_str(head(tail(f))));
        const sub = xacCollectModTdeclsState(tail(tail(f)), mname, tmap, mtyps);
        return xacCollectModTdeclsState(rem, curMod, head(sub), tail(sub));
      } else if (((al_equal(hn, "struct") ||
          al_equal(hn, "defstruct") ||
          al_equal(hn, "data") ||
          al_equal(hn, "type")) &&
        pairp(tail(f)))) {
        const nm = xacTypeHdrName(head(tail(f)));
        if ((nm === null)) {
          return xacCollectModTdeclsState(rem, curMod, tmap, mtyps);
        } else {
          const ar = xacTparamCnt(head(tail(f)));
          const t1 = ((curMod === null) ? mapPut(tmap, nm, ar) : mapPut(tmap, (curMod + "/" + nm), ar));
          const mt1 = (
            (curMod === null)
              ? mtyps
              : mapPut(mtyps, curMod, mapPut(al_map_get_or(mtyps, curMod, new Map()), nm, true))
          );
          return xacCollectModTdeclsState(rem, curMod, t1, mt1);
        }
      } else {
        return xacCollectModTdeclsState(rem, curMod, tmap, mtyps);
      }
    }
  }
}

/** Parse a source file and count its declared postcondition contracts for --verify completeness checking. */
/** @caps !fs-ro */
export function xacCountContractsFile(path: string): XacResult<unknown> {
  return xacLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xacParseLisp(readFile(path)))(), (() => {
    const st = xacCollectModTdeclsState(forms, null, new Map(), new Map());
    const baseT = head(st);
    const mtyps = tail(st);
    return cons(true, xacCountContractsLoop(forms, 0n, null, baseT, baseT, new Map(), mtyps));
  })());
}

/** Check whether any parameter binding in a function signature carries a refinement predicate. */
export function xacParamsHaveRefinementP(params: unknown): boolean {
  if ((!pairp(params))) {
    return null;
  } else {
    const p = head(params);
    if ((pairp(p) && (xacProperListLenLoop(p, 0n) >= 3n))) {
      return true;
    } else {
      return xacParamsHaveRefinementP(tail(params));
    }
  }
}

/** Scan leading contract clauses to check if any requires, ensures, or decreases specification is present. */
export function xacSplitContractsHasAnyP(forms: unknown, hasC: boolean): boolean {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hd = stringDowncase(al_str(head(head(forms))));
    if ((al_equal(hd, "ensures") || al_equal(hd, "requires") || al_equal(hd, "decreases"))) {
      return xacSplitContractsHasAnyP(tail(forms), (al_truthy(hasC) ? hasC : pairp(tail(head(forms)))));
    } else {
      return hasC;
    }
  } else {
    return hasC;
  }
}

/** Determine whether a function definition (plain or polymorphic header) carries any parameter/return refinement or contract clause. */
export function xacDefunHasAnyContractWith(f: unknown, tmap: XacStrIntMap): boolean {
  if ((pairp(f) &&
    (al_eq(head(f), sym("defun")) ||
      al_eq(head(f), sym("defun-local")) ||
      al_eq(head(f), sym("def")) ||
      al_eq(head(f), sym("def-"))) &&
    (xacProperListLenLoop(f, 0n) >= 4n) &&
    al_truthy(xacDefHeaderP(head(tail(f)))))) {
    const params = nth(2n, f);
    const after = tail(tail(tail(f)));
    const resTp = xacHdrResultTparamP(head(tail(f)));
    if (al_truthy(xacParamsHaveRefinementP(params))) {
      return true;
    } else if ((pairp(after) && al_truthy(xacArrowSymP(head(after))))) {
      if ((xacProperListLenLoop(after, 0n) >= 3n)) {
        const rawret = head(tail(after));
        if (al_truthy(xacRetHasRefinementP(rawret, tmap, resTp))) {
          return true;
        } else {
          return xacSplitContractsHasAnyP(xacSkipCapSpec(tail(tail(after))), null);
        }
      } else {
        return null;
      }
    } else {
      return xacSplitContractsHasAnyP(xacSkipCapSpec(after), null);
    }
  } else {
    return null;
  }
}

/** Test whether an AST form is a proof law declaration (law, bidi-law, or verify-theorem). */
export function xacIsLawFormP(f: unknown): boolean {
  return (
    pairp(f) &&
    (
      symbolp(head(f)) &&
      (
        al_eq(head(f), sym("law")) ||
        (al_eq(head(f), sym("bidi-law")) || al_eq(head(f), sym("verify-theorem")))
      )
    )
  );
}

/** Validate that a law declaration's bound variable list consists of distinct non-boolean symbols. */
export function xacLawBindersValidP(vars: unknown, seen: XacSymSet): boolean {
  if ((vars === null)) {
    return true;
  } else {
    return (
      pairp(vars)
        ? (() => {
          const v = head(vars);
          return (
            symbolp(v)
              ? (
                (!(v === null))
                  ? (
                    (!(al_eq(v, true)))
                      ? ((!seen.has(v)) ? xacLawBindersValidP(tail(vars), mapPut(seen, v, true)) : null)
                      : null
                  )
                  : null
              )
              : null
          );
        })()
        : null
    );
  }
}

/** Validate the 5-element shape, name, and distinct binder list of a law/bidi-law/verify-theorem form. */
export function xacLawFormValidP(f: unknown): boolean {
  return (
    (xacProperListLenLoop(f, 0n) === 5n)
      ? (
        symbolp(head(tail(f)))
          ? (
            (!(head(tail(f)) === null))
              ? ((!(al_eq(head(tail(f)), true))) ? xacLawBindersValidP(nth(2n, f), new Map()) : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Only verification treats top-level laws as proof declarations. Keep the
 * original source for the extractor, optimizer and source fingerprint.
 */
export function xacVerifyProjectForms(forms: readonly unknown[], acc: readonly unknown[], laws: bigint, seen: XacSymSet): XacResult<unknown> {
  if ((forms === null)) {
    return cons(true, cons(reverse(acc), laws));
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (al_truthy(xacIsLawFormP(f))) {
      if ((!al_truthy(xacLawFormValidP(f)))) {
        return cons(
          null,
          ("Malformed " + al_str(head(f)) + ": expected (name (vars...) lhs rhs) with valid, distinct variables")
        );
      } else if (seen.has(head(tail(f)))) {
        return cons(null, ("Duplicate law name '" + al_str(head(tail(f))) + "'"));
      } else {
        return xacVerifyProjectForms(rem, acc, al_wrap((laws + 1n)), mapPut(seen, head(tail(f)), true));
      }
    } else if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      (xacProperListLenLoop(f, 0n) >= 2n) &&
      symbolp(head(tail(f))))) {
      return xacLetOk((projected(xacVerifyProjectForms(tail(tail(f)), null, 0n, new Map())))(), xacVerifyProjectForms(rem, cons(cons(head(f), cons(head(tail(f)), head(projected))), acc), al_wrap((laws + tail(projected))), seen));
    } else {
      return xacVerifyProjectForms(rem, cons(f, acc), laws, seen);
    }
  }
}

/** Lowercased base name of a symbol after its last '/' module qualifier. */
export function xacSymBaseName(s: unknown): string {
  const low = stringDowncase(al_str(s));
  const i = xacLastSlashIdx(low, 0n, -1n);
  if ((i < 0n)) {
    return low;
  } else {
    return al_sub(low, al_wrap((i + 1n)), al_len(low));
  }
}

/** Push every element of a vector literal onto an explicit scan stack. */
export function xacPushVecElems(v: unknown, i: bigint, stk: readonly unknown[]): readonly unknown[] {
  if ((i < 0n)) {
    return stk;
  } else {
    return xacPushVecElems(v, al_wrap((i - 1n)), cons(al_at(v, i), stk));
  }
}

/** Add the base name of every symbol occurring in a form (quoted data included, conservatively) to a set. */
export function xacPruneScanSyms(stk: readonly unknown[], acc: XacStrSet): XacStrSet {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xacPruneScanSyms(rem, mapPut(acc, xacSymBaseName(e), true));
    } else if (pairp(e)) {
      return xacPruneScanSyms(cons(head(e), cons(tail(e), rem)), acc);
    } else if (vecp(e)) {
      return xacPruneScanSyms(xacPushVecElems(e, al_wrap((al_len(e) - 1n)), rem), acc);
    } else {
      return xacPruneScanSyms(rem, acc);
    }
  }
}

/** Base name of a def/def-/defun/defun-local form's (plain or polymorphic) header, or nil for other forms. */
export function xacPruneDefName(f: unknown): unknown {
  if ((pairp(f) &&
    (al_eq(head(f), sym("def")) ||
      al_eq(head(f), sym("def-")) ||
      al_eq(head(f), sym("defun")) ||
      al_eq(head(f), sym("defun-local"))) &&
    (xacProperListLenLoop(f, 0n) >= 4n))) {
    const hdr = head(tail(f));
    if (symbolp(hdr)) {
      return xacSymBaseName(hdr);
    } else if ((pairp(hdr) && symbolp(head(hdr)))) {
      return xacSymBaseName(head(hdr));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Conservative test: could a def carry any contract (parameter refinement, return refinement, or a
 * requires/ensures/decreases clause)? Such defs are never pruned. The return check deliberately consults no user
 * type map: the compiler's splitter treats a `(type ...)` alias head, or a type its scope cannot see, as a
 * refinement head, so only builtin heads like `(? (list i64))` or `(tuple ...)` are ever judged contract-free.
 */
export function xacPruneMaybeContractP(f: unknown): boolean {
  const after = tail(tail(tail(f)));
  const resTp = xacHdrResultTparamP(head(tail(f)));
  return al_or(
    xacParamsHaveRefinementP(nth(2n, f)),
    () => al_or(
      (
        pairp(after)
          ? (
            al_truthy(xacArrowSymP(head(after)))
              ? (pairp(tail(after)) ? xacRetHasRefinementP(head(tail(after)), new Map(), resTp) : null)
              : null
          )
          : null
      ),
      () => xacSplitContractsHasAnyP(xacSkipCapSpec((
        (pairp(after) && al_truthy(xacArrowSymP(head(after))) && pairp(tail(after)))
          ? tail(tail(after))
          : after
      )), null)
    )
  );
}

/** Is a module-body form a prunable candidate (a contract-free def)? */
export function xacPruneCandidateP(f: unknown): boolean {
  return (al_bool((!(xacPruneDefName(f) === null))) && al_bool((!al_truthy(xacPruneMaybeContractP(f)))));
}

/**
 * Split top-level forms into (candidates . roots): candidates are contract-free defs directly inside
 * (module ...) forms; roots are every other form (module export lists excluded).
 */
export function xacPruneSplitLoop(forms: readonly unknown[], cands: readonly unknown[], roots: readonly unknown[]): [readonly unknown[], readonly unknown[]] {
  if ((forms === null)) {
    return cons(cands, roots);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      const sub = xacPruneSplitBody(tail(tail(f)), cands, roots);
      return xacPruneSplitLoop(tail(forms), head(sub), tail(sub));
    } else {
      return xacPruneSplitLoop(tail(forms), cands, cons(f, roots));
    }
  }
}

/** Classify the forms of one module body for xac-prune-split-loop. */
export function xacPruneSplitBody(body: unknown, cands: readonly unknown[], roots: readonly unknown[]): [readonly unknown[], readonly unknown[]] {
  if ((!pairp(body))) {
    return cons(cands, roots);
  } else if (al_truthy(xacPruneCandidateP(head(body)))) {
    return xacPruneSplitBody(tail(body), cons(head(body), cands), roots);
  } else if ((pairp(head(body)) && al_eq(head(head(body)), sym("export")))) {
    return xacPruneSplitBody(tail(body), cands, roots);
  } else {
    return xacPruneSplitBody(tail(body), cands, cons(head(body), roots));
  }
}

/**
 * One pass of the reachability fixpoint over indexed candidates: keep (and scan) every candidate whose base
 * name is referenced. Returns (changed kept-ids names).
 */
export function xacPrunePass(cands: readonly unknown[], idx: bigint, keptIds: ReadonlyMap<bigint, boolean>, names: XacStrSet, changed: boolean): readonly unknown[] {
  if ((cands === null)) {
    return [changed, keptIds, names];
  } else {
    const f = head(cands);
    const nm = xacPruneDefName(f);
    if ((keptIds.has(idx) || (!names.has(nm)))) {
      return xacPrunePass(tail(cands), al_wrap((idx + 1n)), keptIds, names, changed);
    } else {
      return xacPrunePass(tail(cands), al_wrap((idx + 1n)), mapPut(keptIds, idx, true), xacPruneScanSyms([f], names), true);
    }
  }
}

/**
 * Iterate xac-prune-pass to a fixpoint; returns the final referenced-name set (kept candidates are exactly
 * those whose base name it contains).
 */
export function xacPruneFix(cands: readonly unknown[], keptIds: ReadonlyMap<bigint, boolean>, names: XacStrSet): XacStrSet {
  const r = xacPrunePass(cands, 0n, keptIds, names, null);
  if (al_truthy(al_at(r, 0n))) {
    return xacPruneFix(cands, al_at(r, 1n), al_at(r, 2n));
  } else {
    return al_at(r, 2n);
  }
}

/** Base names of all candidates (kept or not) for export-list filtering. */
export function xacPruneCandNames(cands: readonly unknown[], acc: XacStrSet): XacStrSet {
  if ((cands === null)) {
    return acc;
  } else {
    return xacPruneCandNames(tail(cands), mapPut(acc, xacPruneDefName(head(cands)), true));
  }
}

/** Drop exported names that only refer to pruned defs. */
export function xacPruneExportSyms(xs: unknown, dropped: XacStrSet, acc: readonly unknown[]): readonly unknown[] {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else if ((symbolp(head(xs)) && dropped.has(xacSymBaseName(head(xs))))) {
    return xacPruneExportSyms(tail(xs), dropped, acc);
  } else {
    return xacPruneExportSyms(tail(xs), dropped, cons(head(xs), acc));
  }
}

/** Rewrite one module body, dropping pruned candidate defs and their export entries. */
export function xacPruneBody(body: unknown, kept: XacStrSet, dropped: XacStrSet, acc: readonly unknown[]): readonly unknown[] {
  if ((!pairp(body))) {
    return reverse(acc);
  } else if ((al_truthy(xacPruneCandidateP(head(body))) && (!kept.has(xacPruneDefName(head(body)))))) {
    return xacPruneBody(tail(body), kept, dropped, acc);
  } else if ((pairp(head(body)) && al_eq(head(head(body)), sym("export")))) {
    return xacPruneBody(tail(body), kept, dropped, cons(cons(sym("export"), xacPruneExportSyms(tail(head(body)), dropped, null)), acc));
  } else {
    return xacPruneBody(tail(body), kept, dropped, cons(head(body), acc));
  }
}

/** Rewrite top-level forms with every module body pruned. */
export function xacPruneFormsLoop(forms: readonly unknown[], kept: XacStrSet, dropped: XacStrSet, acc: readonly unknown[]): readonly unknown[] {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    return xacPruneFormsLoop(tail(forms), kept, dropped, cons(
      (
        (pairp(f) && al_eq(head(f), sym("module")) && pairp(tail(f)))
          ? cons(sym("module"), cons(head(tail(f)), xacPruneBody(tail(tail(f)), kept, dropped, null)))
          : f
      ),
      acc
    ));
  }
}

/** Names of pruned (unreachable) candidates that no kept candidate shares a base name with. */
export function xacPruneDropped(names: readonly string[], kept: XacStrSet, acc: XacStrSet): XacStrSet {
  if ((names === null)) {
    return acc;
  } else if (kept.has(head(names))) {
    return xacPruneDropped(tail(names), kept, acc);
  } else {
    return xacPruneDropped(tail(names), kept, mapPut(acc, head(names), true));
  }
}

/** Prune a parsed program: returns (cons pruned-forms dropped-count). */
export function xacPruneVerifyForms(forms: readonly unknown[]): [readonly unknown[], bigint] {
  const sp = xacPruneSplitLoop(forms, null, null);
  const cands = head(sp);
  const names0 = xacPruneScanSyms(tail(sp), new Map());
  const kept = xacPruneFix(cands, new Map(), names0);
  const dropped = xacPruneDropped(mapKeys(xacPruneCandNames(cands, new Map())), kept, new Map());
  if ((mapKeys(dropped) === null)) {
    return cons(forms, 0n);
  } else {
    return cons(xacPruneFormsLoop(forms, kept, dropped, null), al_len(mapKeys(dropped)));
  }
}

/**
 * Write the pruned extractor input next to `src` (or return `src` unchanged when nothing is pruned),
 * failing closed unless the pruned program round-trips through the reader.
 */
/** @caps !fs */
export function xacPruneVerifyFile(src: string, dir: string, tag: string): XacResult<unknown> {
  return xacLetOkWith(e(cons(null, ("parse error in " + src + ": " + e))), forms(xacParseLisp(readFile(src)))(), (() => {
    const pr = xacPruneVerifyForms(forms);
    if ((tail(pr) === 0n)) {
      return cons(true, src);
    } else {
      const text = formatProgram(head(pr));
      const dest = xacPathJoin(dir, (tag + "_pruned.aln"));
      return xacLetOk(roundtrip(xacParseLisp(text))(), (
        al_equal(roundtrip, head(pr))
          ? (() => {
            writeFile(dest, text);
            return cons(true, dest);
          })()
          : cons(null, "pruned verification source changed a kept form")
      ));
    }
  })());
}

/** Strip top-level proof law declarations into a verified round-trippable runtime source file for pure compilation. */
/** @caps !fs */
export function xacVerifyRuntimeSource(source: string, dir: string): XacResult<unknown> {
  return xacLetOkWith(e(cons(null, ("parse error in " + source + ": " + e))), forms(xacParseLisp(readFile(source)))(), xacLetOk((projected(xacVerifyProjectForms(forms, null, 0n, new Map())))(), (() => {
    const laws = tail(projected);
    if ((laws === 0n)) {
      return cons(true, cons(source, laws));
    } else {
      const runtimeSrc = xacPathJoin(dir, "runtime.aln");
      const runtimeForms = head(projected);
      const runtimeText = formatProgram(runtimeForms);
      return xacLetOk(roundtrip(xacParseLisp(runtimeText))(), (
        al_equal(roundtrip, runtimeForms)
          ? (() => {
            writeFile(runtimeSrc, runtimeText);
            return cons(true, cons(runtimeSrc, laws));
          })()
          : cons(null, "runtime source projection changed an executable form")
      ));
    }
  })()));
}

/** Count functions with any contract/refinement and top-level law declarations across a parsed program. */
export function xacCountNativeLoop(forms: readonly unknown[], sAcc: bigint, lAcc: bigint, curMod: unknown, baseTmap: XacStrIntMap, tmap: XacStrIntMap, mexps: XacOpts, mtyps: XacModTypeMap): [bigint, bigint] {
  if ((forms === null)) {
    return cons(sAcc, lAcc);
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      al_eq(head(f), sym("module")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      pairp(tail(tail(f))))) {
      const mname = stringDowncase(al_str(head(tail(f))));
      const mt = mtyps.get(mname);
      const modT0 = ((mt === null) ? baseTmap : xacBindImportedTkeys(mapKeys(mt), mname, null, true, baseTmap));
      const modT = xacResolveImpTmapLoop(tail(tail(f)), mname, modT0, mexps, mtyps);
      const sub = xacCountNativeLoop(tail(tail(f)), 0n, 0n, mname, modT, modT, mexps, mtyps);
      return xacCountNativeLoop(rem, (sAcc + head(sub)), (lAcc + tail(sub)), curMod, baseTmap, tmap, mexps, mtyps);
    } else if ((pairp(f) && al_eq(head(f), sym("import")))) {
      const nt = xacApplyImpTypes(f, curMod, tmap, mexps, mtyps);
      return xacCountNativeLoop(rem, sAcc, lAcc, curMod, baseTmap, nt, mexps, mtyps);
    } else if (al_truthy(xacIsLawFormP(f))) {
      return xacCountNativeLoop(rem, sAcc, (lAcc + 1n), curMod, baseTmap, tmap, mexps, mtyps);
    } else if (al_truthy(xacIsImplFormP(f))) {
      const sub = xacCountNativeLoop(xacImplClauses(f), 0n, 0n, curMod, baseTmap, tmap, mexps, mtyps);
      return xacCountNativeLoop(rem, (sAcc + head(sub)), (lAcc + tail(sub)), curMod, baseTmap, tmap, mexps, mtyps);
    } else if (al_truthy(xacIsTraitFormP(f))) {
      const sub = xacCountNativeLoop(xacTraitClauses(f), 0n, 0n, curMod, baseTmap, tmap, mexps, mtyps);
      return xacCountNativeLoop(rem, (sAcc + head(sub)), (lAcc + tail(sub)), curMod, baseTmap, tmap, mexps, mtyps);
    } else {
      return xacCountNativeLoop(rem, (al_truthy(xacDefunHasAnyContractWith(f, tmap)) ? (sAcc + 1n) : sAcc), lAcc, curMod, baseTmap, tmap, mexps, mtyps);
    }
  }
}

/** Parse a source file and count declared specs and laws for --verify-native completeness checks. */
/** @caps !fs-ro */
export function xacCountNativeSpecsAndLawsFile(path: string): XacResult<unknown> {
  return xacLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xacParseLisp(readFile(path)))(), (() => {
    const st = xacCollectModTdeclsState(forms, null, new Map(), new Map());
    const baseT = head(st);
    const mtyps = tail(st);
    const topT = xacResolveImpTmapLoop(forms, null, baseT, new Map(), mtyps);
    return cons(true, xacCountNativeLoop(forms, 0n, 0n, null, baseT, topT, new Map(), mtyps));
  })());
}

/** Advance past consecutive ASCII decimal digits starting at index i. */
export function xacScanDigitsEnd(s: string, i: bigint, n: bigint): bigint {
  if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xacScanDigitsEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Find the first whitespace-delimited key=<uint> metric in tool output. */
export function xacExtractStatUintLoop(text: string, key: string, klen: bigint, start: bigint): unknown {
  const hit = xacStrFindFrom(text, key, start);
  if ((hit < 0n)) {
    return null;
  } else {
    const okBnd = ((hit === 0n) ? true : xacWsByteP(al_at(text, al_wrap((hit - 1n)))));
    const dstart = al_wrap((hit + klen));
    if (al_truthy(okBnd)) {
      const dend = xacScanDigitsEnd(text, dstart, al_len(text));
      const numS = al_sub(text, dstart, dend);
      if (((dend > dstart) && ((dend === al_len(text)) || al_truthy(xacWsByteP(al_at(text, dend)))))) {
        return xacParseUint(numS);
      } else {
        return xacExtractStatUintLoop(text, key, klen, dstart);
      }
    } else {
      return xacExtractStatUintLoop(text, key, klen, dstart);
    }
  }
}

/** Extract the first unsigned integer metric matching key from verifier or optimizer stats output. */
export function xacExtractStatUint(text: string, key: string): unknown {
  return xacExtractStatUintLoop(text, key, al_len(key), 0n);
}

/** Scan tool output for the last whitespace-delimited key=<uint> metric to resist forged earlier lines. */
export function xacExtractStatUintLastLoop(text: string, key: string, klen: bigint, start: bigint, lastV: unknown): unknown {
  const hit = xacStrFindFrom(text, key, start);
  if ((hit < 0n)) {
    return lastV;
  } else {
    const okBnd = ((hit === 0n) ? true : xacWsByteP(al_at(text, al_wrap((hit - 1n)))));
    const dstart = al_wrap((hit + klen));
    if (al_truthy(okBnd)) {
      const dend = xacScanDigitsEnd(text, dstart, al_len(text));
      const numS = al_sub(text, dstart, dend);
      const v = (
        ((dend > dstart) && ((dend === al_len(text)) || al_truthy(xacWsByteP(al_at(text, dend)))))
          ? xacParseUint(numS)
          : null
      );
      return xacExtractStatUintLastLoop(text, key, klen, ((v === null) ? dstart : dend), ((v === null) ? lastV : v));
    } else {
      return xacExtractStatUintLastLoop(text, key, klen, dstart, lastV);
    }
  }
}

/** Extract the final unsigned integer metric matching key from verifier or optimizer stats output. */
export function xacExtractStatUintLast(text: string, key: string): unknown {
  return xacExtractStatUintLastLoop(text, key, al_len(key), 0n, null);
}

/** Return the first existing regular file path from a candidate list. */
/** @caps (!fs-ro !try) */
export function xacProbeRegular(paths: XacStrList): unknown {
  if ((paths === null)) {
    return null;
  } else if (al_truthy(xacRegularFileP(head(paths)))) {
    return head(paths);
  } else {
    return xacProbeRegular(tail(paths));
  }
}

/** Locate bench/verify/alien_opt_rules.lean relative to the running binary for --verify --opt certification. */
/** @caps (!fs-ro !exec !try) */
export function xacResolveOptRulesLean(selfDir: string): unknown {
  const d = xacRealSelfDir(selfDir);
  if (al_truthy(xacAbsPathP(d))) {
    return xacProbeRegular([
      xacPathJoin(d, "../bench/verify/alien_opt_rules.lean"),
      xacPathJoin(d, "bench/verify/alien_opt_rules.lean")
    ]);
  } else {
    return null;
  }
}

/** Check whether a list of strings contains an exact match for needle. */
export function xacStrListContainsP(xs: XacStrList, needle: string): boolean {
  return xacListContainsP(xs, needle);
}

/** Check whether string s ends with suffix suf. */
export function xacStrEndsWithP(s: string, suf: string): boolean {
  const slen = al_len(s);
  const suflen = al_len(suf);
  return (al_bool((slen >= suflen)) && al_equal(al_sub(s, al_wrap((slen - suflen)), slen), suf));
}

/** Check whether string s starts with prefix pfx. */
export function xacStrStartsWithP(s: string, pfx: string): boolean {
  const slen = al_len(s);
  const plen = al_len(pfx);
  return (al_bool((slen >= plen)) && al_equal(al_sub(s, 0n, plen), pfx));
}

/** Tail-recursively count elements of a list matching a pure predicate. */
export function xacListCountP<A>(xs: readonly A[], pred: ((a0: A) => boolean), acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else {
    return xacListCountP(tail(xs), pred, (al_truthy(pred(head(xs))) ? (acc + 1n) : acc));
  }
}

/** Count optimizer soundness theorems matching the opt_*_sound naming convention. */
export function xacCountOptSoundThms(thmNames: XacStrList, acc: bigint): bigint {
  return xacListCountP(thmNames, ((nm) => {
    return (al_truthy(xacStrStartsWithP(nm, "opt_")) ? xacStrEndsWithP(nm, "_sound") : null);
  }), acc);
}

/** Run alien-opt with --emit-lean-proof for --verify --opt, asserting rewritten == verified and disallowing --opt-laws. */
/** @caps (!io !fs !exec !try) */
export function xacRunOptForVerify(opts: XacOpts, selfDir: string, srcPath: string): XacResult<unknown> {
  if ((!(opts.get("opt-laws") === null))) {
    return cons(
      null,
      "--verify --opt does not allow --opt-laws (custom uncertified rewrite laws cannot be kernel-certified)"
    );
  } else {
    return xacLetOk((optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_opt"))), (() => {
      const tmpOpt = xacPathJoin(tmpDir, "opt.aln");
      const tmpCert = xacPathJoin(tmpDir, "opt_cert.lean");
      const wantStats = opts.get("opt-stats");
      const cmd = [optBin, "--file", srcPath, "--out", tmpOpt, "--emit-lean-proof", tmpCert, "--stats"];
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      if (((!(rc === 0n)) ||
        (!al_truthy(xacRegularFileP(tmpOpt))) ||
        (!al_truthy(xacRegularFileP(tmpCert))))) {
        xacRmTempDir(tmpDir);
        if ((opts.get("json") === null)) {
          xacForwardIo(out, err);
        }
        return cons(
          null,
          (
            al_truthy(opts.get("json"))
              ? xacPickErrMsg(out, err, "alien-opt proof-carrying optimization failed")
              : "alien-opt proof-carrying optimization failed"
          )
        );
      } else {
        const combined = (out + "\n" + err);
        const rw = xacExtractStatUint(combined, "rewritten=");
        const vf = xacExtractStatUint(combined, "verified=");
        if (((rw === null) || (vf === null) || (!(rw === vf)))) {
          xacSafeUnlink(tmpOpt);
          xacSafeUnlink(tmpCert);
          xacRmTempDir(tmpDir);
          return cons(
            null,
            ("alien-opt rewrite verification failed (rewritten=" + ((rw === null) ? "missing" : al_str(rw)) + ", verified=" + ((vf === null) ? "missing" : al_str(vf)) + ")")
          );
        } else {
          if ((al_truthy(wantStats) && (opts.get("json") === null))) {
            xacWriteStdout(out);
            xacWriteStderr(err);
          }
          return cons(true, [cons(tmpDir, tmpOpt), rw]);
        }
      }
    })());
  }
}

/** Lex Lean 4 source (handling comments, raw/interpolated strings, and guillemets) to collect public theorems, namespace, and forbidden tokens. */
export function xacLeanScanLoop(s: string, i: bigint, n: bigint, thm: bigint, thmNames: XacStrList, forb: XacStrList, modName: string, expect: bigint, istk: readonly bigint[]): readonly unknown[] {
  if ((i >= n)) {
    return [thm, reverse(thmNames), reverse(forb), ((al_len(modName) === 0n) ? "AlienExtracted" : modName)];
  } else {
    const c = al_at(s, i);
    if (((c === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 45n))) {
      return xacLeanScanLoop(s, xacLeanSkipLineComment(s, al_wrap((i + 2n)), n), n, thm, thmNames, forb, modName, expect, istk);
    } else if (((c === 47n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 45n))) {
      return xacLeanScanLoop(s, xacLeanSkipBlockComment(s, al_wrap((i + 2n)), n, 1n), n, thm, thmNames, forb, modName, expect, istk);
    } else if (((c === 194n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 171n))) {
      return xacLeanScanLoop(s, al_wrap((i + 2n)), n, thm, thmNames, forb, modName, expect, istk);
    } else if (((c === 194n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 187n))) {
      return xacLeanScanLoop(s, al_wrap((i + 2n)), n, thm, thmNames, forb, modName, 0n, istk);
    } else if (((c === 123n) && (!(istk === null)))) {
      return xacLeanScanLoop(s, al_wrap((i + 1n)), n, thm, thmNames, forb, modName, 0n, cons(al_wrap((head(istk) + 1n)), tail(istk)));
    } else if (((c === 125n) && (!(istk === null)))) {
      if ((head(istk) === 0n)) {
        const ir = xacLeanSkipInterpStr(s, al_wrap((i + 1n)), n);
        if (al_truthy(head(ir))) {
          return xacLeanScanLoop(s, tail(ir), n, thm, thmNames, forb, modName, 0n, istk);
        } else {
          return xacLeanScanLoop(s, tail(ir), n, thm, thmNames, forb, modName, 0n, tail(istk));
        }
      } else {
        return xacLeanScanLoop(s, al_wrap((i + 1n)), n, thm, thmNames, forb, modName, 0n, cons(al_wrap((head(istk) - 1n)), tail(istk)));
      }
    } else if (((c === 33n) &&
      (al_wrap((i + 1n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 34n) &&
      (i > 0n) &&
      al_truthy(xacLeanIdentCharP(al_at(s, al_wrap((i - 1n))))))) {
      const ir = xacLeanSkipInterpStr(s, al_wrap((i + 2n)), n);
      if (al_truthy(head(ir))) {
        return xacLeanScanLoop(s, tail(ir), n, thm, thmNames, forb, modName, 0n, cons(0n, istk));
      } else {
        return xacLeanScanLoop(s, tail(ir), n, thm, thmNames, forb, modName, 0n, istk);
      }
    } else if (((c === 114n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 35n))) {
      const hr = xacLeanCountHashes(s, al_wrap((i + 1n)), n, 0n);
      const hashes = head(hr);
      const qpos = tail(hr);
      if (((hashes > 0n) && (qpos < n) && (al_at(s, qpos) === 34n))) {
        return xacLeanScanLoop(s, xacLeanSkipRawStr(s, al_wrap((qpos + 1n)), n, hashes), n, thm, thmNames, forb, modName, 0n, istk);
      } else {
        const end = xacLeanScanIdentEnd(s, al_wrap((i + 1n)), n);
        const tok = al_sub(s, i, end);
        const nforb = (al_truthy(xacLeanForbiddenTokP(tok)) ? cons(tok, forb) : forb);
        if ((expect === 1n)) {
          return xacLeanScanLoop(s, end, n, (thm + 1n), cons(tok, thmNames), nforb, modName, 0n, istk);
        } else if ((expect === 2n)) {
          const mn = ((al_len(modName) === 0n) ? tok : modName);
          return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, mn, 0n, istk);
        } else {
          return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 0n, istk);
        }
      }
    } else if ((c === 34n)) {
      return xacLeanScanLoop(s, xacLeanSkipStr(s, al_wrap((i + 1n)), n), n, thm, thmNames, forb, modName, 0n, istk);
    } else if ((c === 39n)) {
      return xacLeanScanLoop(s, xacLeanSkipChar(s, al_wrap((i + 1n)), n), n, thm, thmNames, forb, modName, 0n, istk);
    } else if (al_truthy(xacLeanIdentStartP(c))) {
      const end = xacLeanScanIdentEnd(s, al_wrap((i + 1n)), n);
      const tok = al_sub(s, i, end);
      const nforb = (al_truthy(xacLeanForbiddenTokP(tok)) ? cons(tok, forb) : forb);
      if ((expect === 1n)) {
        return xacLeanScanLoop(s, end, n, (thm + 1n), cons(tok, thmNames), nforb, modName, 0n, istk);
      } else if ((expect === 2n)) {
        const mn = ((al_len(modName) === 0n) ? tok : modName);
        return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, mn, 0n, istk);
      } else if (al_equal(tok, "private")) {
        return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 3n, istk);
      } else if (al_equal(tok, "theorem")) {
        return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, ((expect === 3n) ? 0n : 1n), istk);
      } else if (al_equal(tok, "namespace")) {
        return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 2n, istk);
      } else {
        return xacLeanScanLoop(s, end, n, thm, thmNames, nforb, modName, 0n, istk);
      }
    } else if (al_truthy(xacWsByteP(c))) {
      return xacLeanScanLoop(s, al_wrap((i + 1n)), n, thm, thmNames, forb, modName, expect, istk);
    } else {
      return xacLeanScanLoop(s, al_wrap((i + 1n)), n, thm, thmNames, forb, modName, 0n, istk);
    }
  }
}

/**
 * A `<fn>_spec` theorem name: the extracted proof of a declared user contract. Such a theorem is never a
 * synthetic helper, whatever namespace its function lives in.
 */
export function xacSpecSuffixP(tname: string): boolean {
  return ((al_len(tname) >= 6n) ? xacStrEndsWithP(tname, "_spec") : null);
}

/**
 * Identify built-in extracted Lean 4 prelude helper theorems, and the synthetic Wave-T9C `__xat_*`
 * monomorphized trait helpers, excluded from user theorem counts. A `*_spec` theorem is excluded from that
 * exclusion: `__xat_impl_<trait>_<ty>_<method>_spec` proves a contract the user declared on a trait impl
 * method, so dropping it would let the proof-count gate pass a program whose contract was never proved.
 */
export function xacPreludeThmP(tname: string): boolean {
  return (
    al_equal(tname, "aTruth_aBool")
      ? true
      : (
        al_equal(tname, "aTruth_if_true_nil")
          ? true
          : al_or(
            xacStrStartsWithP(tname, "__xal_vlen_"),
            () => al_or(
              (
                al_truthy(xacStrStartsWithP(tname, "__xat_"))
                  ? al_bool((!al_truthy(xacSpecSuffixP(tname))))
                  : null
              ),
              () => (
                al_equal(tname, "aMapGetList_remove_ne") ||
                (
                  al_equal(tname, "aMapGetOrList_remove_ne") ||
                  (
                    al_equal(tname, "aMapAnyDataTagCmp_sym") ||
                    (
                      al_equal(tname, "aMapAnyDataTagCmp_str") ||
                      (
                        al_equal(tname, "aMapAnyDataTagCmp_nil") ||
                        (
                          al_equal(tname, "aMapHasList_put_eq") ||
                          (
                            al_equal(tname, "aMapHasList_put_ne") ||
                            (
                              al_equal(tname, "aMapHasList_remove_eq") ||
                              (
                                al_equal(tname, "aMapHasList_remove_ne") ||
                                (
                                  al_equal(tname, "aI64VecLenTyped_set") ||
                                  (
                                    al_equal(tname, "aI32VecLenTyped_set") ||
                                    (
                                      al_equal(tname, "aU8VecLenTyped_set") ||
                                      (al_equal(tname, "aF32VecLenTyped_set") || al_equal(tname, "aF32VecLenTyped_scale"))
                                    )
                                  )
                                )
                              )
                            )
                          )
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

/** Identify non-prelude extracted Lean 4 contract specification theorems ending in '_spec'. */
export function xacSpecThmP(tname: string): boolean {
  return (al_truthy(xacSpecSuffixP(tname)) ? al_bool((!al_truthy(xacPreludeThmP(tname)))) : null);
}

/** Count extracted user *_spec contract theorems in a scanned Lean 4 file. */
export function xacCountSpecThms(thmNames: XacStrList, acc: bigint): bigint {
  return xacListCountP(thmNames, xacSpecThmP, acc);
}

/** Count non-prelude theorems in a scanned Lean 4 file. */
export function xacCountUserThms(thmNames: XacStrList, acc: bigint): bigint {
  return xacListCountP(thmNames, ((nm) => {
    return al_bool((!al_truthy(xacPreludeThmP(nm))));
  }), acc);
}

/** Count extracted law_* theorems in a scanned Lean 4 file. */
export function xacCountLawThms(thmNames: XacStrList, acc: bigint): bigint {
  return xacListCountP(thmNames, ((nm) => {
    return xacStrStartsWithP(nm, "law_");
  }), acc);
}

/**
 * Count theorems that are contract specs or laws, each ONCE (F4): a law named `foo-spec` (theorem `law_foo_spec`)
 * must not satisfy both counts and so mask a contract whose spec theorem the extractor dropped.
 */
export function xacCountSpecOrLawThms(thmNames: XacStrList, acc: bigint): bigint {
  return xacListCountP(thmNames, ((nm) => {
    return al_or(xacSpecThmP(nm), () => xacStrStartsWithP(nm, "law_"));
  }), acc);
}

/** Scan a Lean 4 source buffer inside a fresh arena and return theorem list, forbidden tokens, and namespace. */
export function xacLeanScanTokens(s: unknown): readonly unknown[] {
  if ((s === null)) {
    return [0n, null, null, "AlienExtracted"];
  } else {
    {
      // with-arena
      return xacLeanScanLoop(s, 0n, al_len(s), 0n, null, null, "", 0n, null);
    }
  }
}

/** Generate '#print axioms <mod>.<thm>' lines for every theorem to be checked by the Lean 4 kernel. */
export function xacBuildPrintAxiomsLoop(modName: string, thmNames: XacStrList, acc: XacStrList): string {
  if ((thmNames === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xacBuildPrintAxiomsLoop(modName, tail(thmNames), cons(("#print axioms " + modName + "." + head(thmNames) + "\n"), acc));
  }
}

/** Whitelist the three standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound). */
export function xacAllowedAxiomP(ax: string): boolean {
  return (al_equal(ax, "propext") || (al_equal(ax, "Classical.choice") || al_equal(ax, "Quot.sound")));
}

/** Advance past LF, CR, or CRLF at nl to the start index of the following line. */
// local
function xacNextLinePos(s: string, nl: bigint, n: bigint): bigint {
  if ((nl >= n)) {
    return n;
  } else if (((al_at(s, nl) === 13n) && (al_wrap((nl + 1n)) < n) && (al_at(s, al_wrap((nl + 1n))) === 10n))) {
    return al_wrap((nl + 2n));
  } else {
    return al_wrap((nl + 1n));
  }
}

/** Verify every byte in a reported Lean theorem name is printable non-whitespace without brackets or double quotes. */
// local
function xacAxiomThmNameOkLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c <= 32n) || (c === 127n) || (c === 91n) || (c === 93n) || (c === 34n))) {
      return null;
    } else {
      return xacAxiomThmNameOkLoop(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Check whether a continuation line starts with horizontal whitespace and holds non-whitespace content. */
// local
function xacAxiomContLineP(line: string): boolean {
  return (
    al_bool((al_len(line) > 0n)) &&
    (
      (al_bool((al_at(line, 0n) === 32n)) || al_bool((al_at(line, 0n) === 9n))) &&
      al_bool((al_len(xacTrim(line)) > 0n))
    )
  );
}

/** Join bounded indented continuation lines from the opening '[' tail through the closing ']', failing closed on malformed wraps. */
// local
function xacCollectAxiomBody(text: string, seg: string, pos: bigint, n: bigint, contRem: bigint, tname: string, acc: XacStrList): XacResult<unknown> {
  const nestedLb = xacStrFindFrom(seg, "[", 0n);
  const rb = xacStrFindFrom(seg, "]", 0n);
  if ((nestedLb >= 0n)) {
    return cons(null, ("malformed Lean axiom report: nested '[' in " + tname));
  } else if ((rb >= 0n)) {
    if ((!(al_wrap((rb + 1n)) === al_len(seg)))) {
      return cons(null, ("malformed Lean axiom report: trailing text after ']' in " + tname));
    } else {
      const body = bytesConcat(reverse(cons(al_sub(seg, 0n, rb), acc)));
      return cons(true, cons(body, pos));
    }
  } else if ((contRem <= 0n)) {
    return cons(null, ("malformed Lean axiom report: too many continuation lines in " + tname));
  } else if ((pos >= n)) {
    return cons(null, ("malformed Lean axiom report: unclosed '[' in " + tname));
  } else {
    const nl2 = xacFindNl(text, pos, n);
    const cln = al_sub(text, pos, nl2);
    const nxt2 = xacNextLinePos(text, nl2, n);
    if ((!al_truthy(xacAxiomContLineP(cln)))) {
      return cons(null, ("malformed Lean axiom report: unclosed '[' in " + tname));
    } else {
      return xacCollectAxiomBody(text, cln, nxt2, n, al_wrap((contRem - 1n)), tname, cons("\n", cons(seg, acc)));
    }
  }
}

/** Check whether a trimmed axiom token contains embedded ASCII whitespace (e.g. a missing comma). */
// local
function xacHasWsLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xacWsByteP(al_at(s, i)))) {
    return true;
  } else {
    return xacHasWsLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Parse and validate a non-empty comma-separated Lean 4 axiom list against the allowed axiom whitelist. */
export function xacSplitCheckAxiomsLoop(s: string, i: bigint, n: bigint, accOk: boolean): unknown {
  if ((i > n)) {
    return accOk;
  } else {
    const comma = xacStrFindFrom(s, ",", i);
    const end = ((comma < 0n) ? n : comma);
    const item = xacTrim(al_sub(s, i, end));
    const nxt = ((comma < 0n) ? al_wrap((n + 1n)) : al_wrap((comma + 1n)));
    if ((al_len(item) === 0n)) {
      return cons(null, "");
    } else if (al_truthy(xacHasWsLoop(item, 0n, al_len(item)))) {
      return cons(null, " ");
    } else if (al_truthy(xacAllowedAxiomP(item))) {
      return xacSplitCheckAxiomsLoop(s, nxt, n, true);
    } else {
      return cons(null, item);
    }
  }
}

/** Extract the column-0 single-quoted theorem name ending at pos from a Lean 4 '#print axioms' output line. */
export function xacExtractQuotedThm(line: string, pos: bigint): unknown {
  if (((pos <= 1n) ||
    (pos >= al_len(line)) ||
    (!(al_at(line, 0n) === 39n)) ||
    (!(al_at(line, pos) === 39n)))) {
    return null;
  } else {
    const tname = al_sub(line, 1n, pos);
    if (al_truthy(xacAxiomThmNameOkLoop(tname, 0n, al_len(tname)))) {
      return tname;
    } else {
      return null;
    }
  }
}

/** Parse all '#print axioms' lines (including bounded multi-line wrapped lists) from Lean 4 output, rejecting malformed reports or forbidden axioms. */
export function xacScanAxiomLines(text: string, i: bigint, n: bigint, reported: XacStrSet): XacResult<unknown> {
  if ((i >= n)) {
    return cons(true, reported);
  } else {
    const nl = xacFindNl(text, i, n);
    const line = al_sub(text, i, nl);
    const nxt = xacNextLinePos(text, nl, n);
    const depPos = xacStrFindFrom(line, "' depends on axioms: [", 0n);
    const noaxPos = xacStrFindFrom(line, "' does not depend on any axioms", 0n);
    if ((al_len(xacTrim(line)) === 0n)) {
      return xacScanAxiomLines(text, nxt, n, reported);
    } else if ((depPos >= 0n)) {
      const tname = xacExtractQuotedThm(line, depPos);
      if ((tname === null)) {
        return cons(null, ("malformed Lean axiom report: " + line));
      } else {
        return xacLetOk((collected(xacCollectAxiomBody(text, al_sub(line, al_wrap((depPos + 22n)), al_len(line)), nxt, n, 8n, tname, null)))(), (() => {
          const axBody = head(collected);
          const nextI = tail(collected);
          const chk = xacSplitCheckAxiomsLoop(axBody, 0n, al_len(axBody), null);
          if ((!(al_eq(chk, true)))) {
            if ((pairp(chk) && (al_len(tail(chk)) === 0n))) {
              return cons(null, ("malformed Lean axiom report: empty axiom entry in " + tname));
            } else if ((pairp(chk) && al_equal(tail(chk), " "))) {
              return cons(null, ("malformed Lean axiom report: missing comma in " + tname));
            } else {
              return cons(null, ("forbidden Lean axiom in " + tname + ": " + (pairp(chk) ? tail(chk) : axBody)));
            }
          } else {
            return xacScanAxiomLines(text, nextI, n, mapPut(reported, tname, true));
          }
        })());
      }
    } else if ((noaxPos >= 0n)) {
      const tname = xacExtractQuotedThm(line, noaxPos);
      if (((tname === null) || (!(al_wrap((noaxPos + 31n)) === al_len(line))))) {
        return cons(null, ("malformed Lean axiom report: " + line));
      } else {
        return xacScanAxiomLines(text, nxt, n, mapPut(reported, tname, true));
      }
    } else {
      return cons(null, ("malformed Lean axiom report: " + line));
    }
  }
}

/** Verify that every expected theorem in mod-name appeared in Lean 4's '#print axioms' output. */
export function xacCheckAllThmsReported(modName: string, thmNames: XacStrList, reported: XacStrSet): XacResult<unknown> {
  if ((thmNames === null)) {
    return cons(true, null);
  } else {
    const full = (modName + "." + head(thmNames));
    if (reported.has(full)) {
      return xacCheckAllThmsReported(modName, tail(thmNames), reported);
    } else {
      return cons(null, ("missing Lean #print axioms verification for " + full));
    }
  }
}

/** Confirm Lean 4 reported axioms for every theorem and depended only on whitelisted kernel axioms. */
export function xacVerifyAxiomsOutput(fullK: string, modName: string, thmNames: XacStrList): XacResult<unknown> {
  return xacLetOk((reported(xacScanAxiomLines(fullK, 0n, al_len(fullK), new Map())))(), xacCheckAllThmsReported(modName, thmNames, reported));
}

/** Kernel-check alien_opt_rules.lean and the emitted AlienOptCert Lean certificate with zero sorry/warnings/forbidden axioms. */
/** @caps (!fs-ro !exec !try) */
export function xacVerifyOptCert(leanExe: string, optDir: string, selfDir: string, expectedRw: bigint): XacResult<unknown> {
  const certPath = xacPathJoin(optDir, "opt_cert.lean");
  if ((!al_truthy(xacRegularFileP(certPath)))) {
    return cons(null, "alien-opt did not emit Lean proof certificate");
  } else {
    const certTxt = readFile(certPath);
    const toks = xacLeanScanTokens(certTxt);
    const thmNames = al_at(toks, 1n);
    const thmCnt = xacProperListLenLoop(thmNames, 0n);
    const soundCnt = xacCountOptSoundThms(thmNames, 0n);
    const forb = al_at(toks, 2n);
    const modName = al_at(toks, 3n);
    if ((!(forb === null))) {
      return cons(null, ("alien-opt Lean certificate contains forbidden token (" + head(forb) + ")"));
    } else if ((!(al_equal(modName, "AlienOptCert")))) {
      return cons(null, ("alien-opt Lean certificate has unexpected namespace: " + modName));
    } else if (((!(al_truthy(xacStrListContainsP(thmNames, "opt_cert_laws_certified")))) ||
      (!(al_truthy(xacStrListContainsP(thmNames, "opt_cert_steps_certified")))))) {
      return cons(null, "alien-opt Lean certificate missing opt_cert_laws_certified / opt_cert_steps_certified");
    } else if (((thmCnt < (2n + expectedRw)) || (soundCnt < expectedRw))) {
      return cons(
        null,
        ("alien-opt Lean certificate incomplete: opt_theorems=" + al_str(thmCnt) + " (opt_*_sound=" + al_str(soundCnt) + "), required >= " + al_str((2n + expectedRw)) + " for rewritten=" + al_str(expectedRw))
      );
    } else {
      const rulesPath = xacResolveOptRulesLean(selfDir);
      if ((rulesPath === null)) {
        return cons(null, "bench/verify/alien_opt_rules.lean not found (required for --verify --opt)");
      } else {
        const rulesToks = xacLeanScanTokens(readFile(rulesPath));
        const rulesThms = al_at(rulesToks, 1n);
        const rulesForb = al_at(rulesToks, 2n);
        const rulesMod = al_at(rulesToks, 3n);
        if ((!(rulesForb === null))) {
          return cons(null, ("alien_opt_rules.lean contains forbidden token (" + head(rulesForb) + ")"));
        } else if (((!(al_equal(rulesMod, "AlienOptRules"))) || (rulesThms === null))) {
          return cons(null, ("alien_opt_rules.lean missing AlienOptRules theorems (mod=" + rulesMod + ")"));
        } else {
          const rulesDir = xacDirname(rulesPath);
          const oleanPath = xacPathJoin(optDir, "alien_opt_rules.olean");
          const exR = sysExec([leanExe, "-R", rulesDir, "-o", oleanPath, rulesPath], "");
          const rcR = nth(0n, exR);
          const outR = nth(1n, exR);
          const errR = nth(2n, exR);
          const fullR = (outR + "\n" + errR);
          const btSorry = ("uses " + bytesByte(96n) + "sorry" + bytesByte(96n));
          if (((!(rcR === 0n)) || (!al_truthy(xacRegularFileP(oleanPath))))) {
            return cons(null, xacPickLeanErrMsg(outR, errR, "Lean 4 compilation of alien_opt_rules.lean failed"));
          } else if ((al_truthy(xacStrContainsP(fullR, "sorryAx")) ||
            al_truthy(xacStrContainsP(fullR, "uses 'sorry'")) ||
            al_truthy(xacStrContainsP(fullR, btSorry)))) {
            return cons(null, "alien_opt_rules.lean output references sorryAx/sorry");
          } else if (al_truthy(xacHasLeanWarningP(fullR))) {
            return cons(null, xacPickLeanErrMsg(outR, errR, "alien_opt_rules.lean emitted a Lean 4 warning"));
          } else {
            return xacLetOkWith(e(cons(null, ("alien_opt_rules.lean axiom check failed: " + e))), (_rules(xacVerifyAxiomsOutput(fullR, rulesMod, rulesThms)))(), (() => {
              const exC = sysExec(["/usr/bin/env", ("LEAN_PATH=" + optDir), leanExe, certPath], "");
              const rcC = nth(0n, exC);
              const outC = nth(1n, exC);
              const errC = nth(2n, exC);
              const fullC = (outC + "\n" + errC);
              if ((!(rcC === 0n))) {
                return cons(
                  null,
                  xacPickLeanErrMsg(outC, errC, "Lean 4 kernel verification of alien-opt certificate failed")
                );
              } else if ((al_truthy(xacStrContainsP(fullC, "sorryAx")) ||
                al_truthy(xacStrContainsP(fullC, "uses 'sorry'")) ||
                al_truthy(xacStrContainsP(fullC, btSorry)))) {
                return cons(null, "alien-opt Lean certificate output references sorryAx/sorry");
              } else if (al_truthy(xacHasLeanWarningP(fullC))) {
                return cons(null, xacPickLeanErrMsg(outC, errC, "alien-opt Lean certificate emitted a Lean 4 warning"));
              } else {
                return xacLetOkWith(e(cons(null, ("alien-opt certificate axiom check failed: " + e))), (_ax(xacVerifyAxiomsOutput(fullC, modName, thmNames)))(), cons(true, thmCnt));
              }
            })());
          }
        }
      }
    }
  }
}

/** Fingerprint the verified source with SHA-256 and print the --verify success report in JSON or text format. */
/** @caps (!io !fs !exec) */
export function xacEmitVerifyOk(opts: XacOpts, path: string, source: string, contracts: bigint, theorems: bigint, optThms: bigint, leanLines: bigint, t0: bigint): bigint {
  const hashLine = xacMacroDigest(readFile(source));
  const ms = xacFormatMs((sysTimeNs() - t0));
  if ((al_len(hashLine) < 64n)) {
    return xacErrOpts(opts, "verify", "could not fingerprint checked source", 1n, t0);
  } else {
    const digest = al_sub(hashLine, 0n, 64n);
    if (al_truthy(opts.get("json"))) {
      print(
        bytesConcat(
          [
            "{\"ok\":true,\"stage\":\"verify\",\"file\":",
            xacJsonStr(path),
            ",\"source_sha256\":",
            xacJsonStr(digest),
            ",\"optimized_contracts_checked\":",
            (al_truthy(opts.get("opt")) ? "true" : "false"),
            ",\"pure\":true,\"caps\":\"none\",\"lean_exit\":0,\"contracts\":",
            al_str(contracts),
            ",\"theorems\":",
            al_str(theorems),
            ((optThms > 0n) ? (",\"opt_theorems\":" + al_str(optThms)) : ""),
            ",\"sorry\":0,\"lean_lines\":",
            al_str(leanLines),
            ",\"ms\":",
            ms,
            "}"
          ]
        )
      );
    } else {
      print(("[VERIFIED] " + path + " (SHA-256 " + digest + ")" + ": pure --caps none OK, Lean 4 kernel exit=0" + ", contracts=" + al_str(contracts) + ", theorems=" + al_str(theorems) + ((optThms > 0n) ? (", opt_theorems=" + al_str(optThms)) : "") + ", sorry=0 (" + al_str(leanLines) + " lines) in " + ms + " ms"));
    }
    return 0n;
  }
}

/** Extract the (module-helper-pruned) source via alien-lean, check forbidden tokens and theorem counts, append #print axioms, and run the Lean 4 kernel. */
/** @caps (!io !fs !exec !try) */
export function xacVerifyLeanKernel(opts: XacOpts, fileP: string, leanBin: string, leanExe: string, workSrc: string, contractsCnt: bigint, lawsCnt: bigint, optThms: bigint, t0: bigint, emitOk: boolean): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "verify", e, 1n, t0)), leanDir(xacMktempDir("xa_ver_lean"))(), (() => {
    const tmpLean = xacPathJoin(leanDir, "verify.lean");
    const pr = xacPruneVerifyFile(workSrc, leanDir, "lean_input");
    const exGen = (
      al_truthy(head(pr))
        ? sysExec([leanBin, "--file", tail(pr), "--out", tmpLean, "--stats"], "")
        : [1n, "", tail(pr)]
    );
    const rcGen = nth(0n, exGen);
    const outGen = nth(1n, exGen);
    const errGen = nth(2n, exGen);
    if (((!(rcGen === 0n)) || (!al_truthy(xacRegularFileP(tmpLean))))) {
      xacRmTempDir(leanDir);
      return xacErrOpts(opts, "verify", xacPickErrMsg(outGen, errGen, "alien-lean failed"), ((rcGen === 0n) ? 1n : xacNormRc(rcGen)), t0);
    } else {
      const leanTxt = readFile(tmpLean);
      const toks = xacLeanScanTokens(leanTxt);
      const thmNames = al_at(toks, 1n);
      const theorems = xacCountUserThms(thmNames, 0n);
      const specTheorems = xacCountSpecThms(thmNames, 0n);
      const lawTheorems = xacCountLawThms(thmNames, 0n);
      const specLawTheorems = xacCountSpecOrLawThms(thmNames, 0n);
      const forb = al_at(toks, 2n);
      const modName = al_at(toks, 3n);
      const leanLines = xacCountLines(leanTxt);
      if ((!(forb === null))) {
        xacRmTempDir(leanDir);
        return xacErrOpts(opts, "verify", ("Lean proof contains forbidden construct (" + head(forb) + "): sorry/admit/sorryAx/axiom/opaque/unsafe/implemented_by/extern/partial/native_decide are disallowed"), 1n, t0);
      } else if ((specTheorems < contractsCnt)) {
        xacRmTempDir(leanDir);
        return xacErrOpts(opts, "verify", ("Lean proof count (" + al_str(specTheorems) + ") < declared contracts (" + al_str(contractsCnt) + ")"), 1n, t0);
      } else if ((lawTheorems < lawsCnt)) {
        xacRmTempDir(leanDir);
        return xacErrOpts(opts, "verify", ("Lean law proof count (" + al_str(lawTheorems) + ") < declared laws (" + al_str(lawsCnt) + ")"), 1n, t0);
      } else if ((specLawTheorems < (contractsCnt + lawsCnt))) {
        xacRmTempDir(leanDir);
        return xacErrOpts(opts, "verify", ("Lean spec+law proof count (" + al_str(specLawTheorems) + ") < declared contracts + laws (" + al_str((contractsCnt + lawsCnt)) + ")"), 1n, t0);
      } else {
        if ((!(thmNames === null))) {
          const axCmds = xacBuildPrintAxiomsLoop(modName, thmNames, null);
          writeFile(tmpLean, (leanTxt + "\n" + axCmds));
        }
        const exK = sysExec([leanExe, tmpLean], "");
        const rcK = nth(0n, exK);
        const outK = nth(1n, exK);
        const errK = nth(2n, exK);
        xacRmTempDir(leanDir);
        if ((!(rcK === 0n))) {
          return xacErrOpts(opts, "verify", xacPickLeanErrMsg(outK, errK, "Lean 4 kernel verification failed"), xacNormRc(rcK), t0);
        } else {
          const btSorry = ("uses " + bytesByte(96n) + "sorry" + bytesByte(96n));
          const fullK = (outK + "\n" + errK);
          if ((al_truthy(xacStrContainsP(fullK, "sorryAx")) ||
            al_truthy(xacStrContainsP(fullK, "uses 'sorry'")) ||
            al_truthy(xacStrContainsP(fullK, btSorry)))) {
            return xacErrOpts(opts, "verify", "Lean 4 verification output references sorryAx/sorry", 1n, t0);
          } else if (al_truthy(xacHasLeanWarningP(fullK))) {
            return xacErrOpts(opts, "verify", xacPickLeanErrMsg(outK, errK, "Lean 4 verification emitted a warning"), 1n, t0);
          } else {
            return xacLetOkWith(e(xacErrOpts(opts, "verify", e, 1n, t0)), (_ax(xacVerifyAxiomsOutput(fullK, modName, thmNames)))(), (
              al_truthy(emitOk)
                ? xacEmitVerifyOk(opts, fileP, workSrc, contractsCnt, theorems, optThms, leanLines, t0)
                : 0n
            ));
          }
        }
      }
    }
  })());
}

/** Project out proof laws, pure-compile with --caps none, and run Lean 4 kernel verification on a snapshot. */
/** @caps (!io !fs !exec !try) */
export function xacVerifyFile(opts: XacOpts, compiler: string, leanBin: string, leanExe: string, source: string, label: string, dir: string, contractsCnt: bigint, optThms: bigint, t0: bigint, emitOk: boolean): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "verify", e, 1n, t0)), (runtimeSource(xacVerifyRuntimeSource(source, dir)))(), (() => {
    const tmpBin = xacPathJoin(dir, "verify_bin");
    const optsPure = mapDel(mapPut(mapPut(opts, "caps", "none"), "file", head(runtimeSource)), "manifest");
    const _ = xacSafeUnlink(tmpBin);
    const ex = xacRunElfCompile(optsPure, compiler, tmpBin);
    const rc = head(ex);
    if (((!(rc === 0n)) || (!al_truthy(xacRegularFileP(tmpBin))))) {
      return xacErrOpts(opts, "verify", xacPickErrMsg(head(tail(ex)), nth(2n, ex), "pure compilation failed"), ((rc === 0n) ? 1n : xacNormRc(rc)), t0);
    } else {
      return xacVerifyLeanKernel(opts, label, leanBin, leanExe, source, contractsCnt, tail(runtimeSource), optThms, t0, emitOk);
    }
  })());
}

/** Snapshot input source, count contracts, and run --verify (certifying alien-opt + both optimized and original snapshots if --opt). */
/** @caps (!io !fs !exec !try) */
export function xacVerifySnapshot(opts: XacOpts, selfDir: string, compiler: string, leanBin: string, leanExe: string, srcFile: string, origLabel: string, dir: string, t0: bigint): bigint {
  const source = xacPathJoin(dir, "source.aln");
  const _ = writeFile(source, readFile(srcFile));
  return xacLetOkWith(e(xacErrOpts(opts, "verify", e, 1n, t0)), contractsCnt(xacCountContractsFile(source))(), (
    (opts.get("opt") === null)
      ? xacVerifyFile(opts, compiler, leanBin, leanExe, source, origLabel, dir, contractsCnt, 0n, t0, true)
      : xacLetOkWith(e(xacErrOpts(opts, "verify", e, 1n, t0)), (optInfo(xacRunOptForVerify(opts, selfDir, source)))(), (() => {
        const optPair = al_at(optInfo, 0n);
        const optRw = al_at(optInfo, 1n);
        return xacLetOkWith(e(
          (() => {
            xacCleanupOptPair(optPair);
            return xacErrOpts(opts, "verify", e, 1n, t0);
          })()
        ), (optThms(xacVerifyOptCert(leanExe, head(optPair), selfDir, optRw)))(), (() => {
          const rc = xacVerifyFile(opts, compiler, leanBin, leanExe, tail(optPair), origLabel, dir, contractsCnt, optThms, t0, null);
          xacCleanupOptPair(optPair);
          if ((rc === 0n)) {
            return xacVerifyFile(opts, compiler, leanBin, leanExe, source, origLabel, dir, contractsCnt, optThms, t0, true);
          } else {
            return rc;
          }
        })());
      })())
  ));
}

/** Run alien-opt for --verify-native --opt and independently prove equivalence via alien-verify --equiv-orig. */
/** @caps (!io !fs !exec !try) */
export function xacRunOptForVerifyNative(opts: XacOpts, selfDir: string, verifyBin: string, srcPath: string): XacResult<unknown> {
  if ((!(opts.get("opt-laws") === null))) {
    return cons(
      null,
      "--verify-native --opt does not allow --opt-laws (custom uncertified rewrite laws are disallowed)"
    );
  } else {
    return xacLetOk((optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_optn"))), (() => {
      const tmpOpt = xacPathJoin(tmpDir, "opt.aln");
      const snapOpt = xacPathJoin(tmpDir, "opt_snap.aln");
      const wantStats = opts.get("opt-stats");
      const cmd = [optBin, "--file", srcPath, "--out", tmpOpt, "--stats"];
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      if (((!(rc === 0n)) || (!al_truthy(xacRegularFileP(tmpOpt))) || al_truthy(xacSymlinkP(tmpOpt)))) {
        xacRmTempDir(tmpDir);
        if ((opts.get("json") === null)) {
          xacForwardIo(out, err);
        }
        return cons(
          null,
          (
            al_truthy(opts.get("json"))
              ? xacPickErrMsg(out, err, "alien-opt proof-carrying optimization failed")
              : "alien-opt proof-carrying optimization failed"
          )
        );
      } else {
        const _snap = writeFile(snapOpt, readFile(tmpOpt));
        const _unlk = xacSafeUnlink(tmpOpt);
        const combined = (out + "\n" + err);
        const rw = xacExtractStatUintLast(combined, "rewritten=");
        const vf = xacExtractStatUintLast(combined, "verified=");
        if (((rw === null) || (vf === null) || (!(rw === vf)))) {
          xacRmTempDir(tmpDir);
          return cons(
            null,
            ("alien-opt rewrite verification failed (rewritten=" + ((rw === null) ? "missing" : al_str(rw)) + ", verified=" + ((vf === null) ? "missing" : al_str(vf)) + ")")
          );
        } else {
          const exEq = sysExec([verifyBin, "--equiv-orig", srcPath, "--file", snapOpt, "--stats"], "");
          const rcEq = nth(0n, exEq);
          const outEq = nth(1n, exEq);
          const errEq = nth(2n, exEq);
          const combEq = (outEq + "\n" + errEq);
          const eqRw = xacExtractStatUintLast(combEq, "rewritten=");
          const eqCerts = xacExtractStatUintLast(combEq, "kernel_certs=");
          if (((!(rcEq === 0n)) || (eqRw === null) || (eqCerts === null))) {
            xacRmTempDir(tmpDir);
            return cons(null, xacPickErrMsg(outEq, errEq, "alien-verify optimizer equivalence proof failed"));
          } else if ((!(rw === eqRw))) {
            xacRmTempDir(tmpDir);
            return cons(
              null,
              ("alien-opt rewrite count mismatch (opt reported rewritten=" + al_str(rw) + ", verifier observed rewritten=" + al_str(eqRw) + ")")
            );
          } else if (((eqRw > 0n) && (eqCerts === 0n))) {
            xacRmTempDir(tmpDir);
            return cons(null, "alien-verify optimizer equivalence produced 0 kernel certificates for rewritten defuns");
          } else {
            if ((al_truthy(wantStats) && (opts.get("json") === null))) {
              xacWriteStdout(out);
              xacWriteStderr(err);
            }
            return cons(true, [cons(tmpDir, snapOpt), eqRw, eqCerts]);
          }
        }
      }
    })());
  }
}

/** Fingerprint the verified source with SHA-256 and print the --verify-native success report in JSON or text format. */
/** @caps (!io !fs !exec) */
export function xacEmitVerifyNativeOk(opts: XacOpts, path: string, source: string, contracts: bigint, specs: bigint, laws: bigint, vcs: bigint, certs: bigint, optRw: bigint, optCerts: bigint, t0: bigint): bigint {
  const hashLine = xacMacroDigest(readFile(source));
  const ms = xacFormatMs((sysTimeNs() - t0));
  if ((al_len(hashLine) < 64n)) {
    return xacErrOpts(opts, "verify-native", "could not fingerprint checked source", 1n, t0);
  } else {
    const digest = al_sub(hashLine, 0n, 64n);
    if (al_truthy(opts.get("json"))) {
      print(
        bytesConcat(
          [
            "{\"ok\":true,\"stage\":\"verify-native\",\"backend\":\"native\",\"file\":",
            xacJsonStr(path),
            ",\"source_sha256\":",
            xacJsonStr(digest),
            ",\"optimized_contracts_checked\":",
            (al_truthy(opts.get("opt")) ? "true" : "false"),
            ",\"pure\":true,\"caps\":\"none\",\"contracts\":",
            al_str(contracts),
            ",\"specs\":",
            al_str(specs),
            ",\"laws\":",
            al_str(laws),
            ",\"vcs\":",
            al_str(vcs),
            ",\"kernel_certs\":",
            al_str(certs),
            ((optRw > 0n) ? (",\"opt_rewrites_verified\":" + al_str(optRw)) : ""),
            (
              al_truthy(opts.get("opt"))
                ? (",\"opt_equiv_verified\":true,\"opt_equiv_certs\":" + al_str(optCerts))
                : ""
            ),
            ",\"ms\":",
            ms,
            "}"
          ]
        )
      );
    } else {
      print(("[VERIFIED-NATIVE] " + path + " (SHA-256 " + digest + ")" + ": pure --caps none OK, native kernel exit=0" + ", contracts=" + al_str(contracts) + ", specs=" + al_str(specs) + ", laws=" + al_str(laws) + ", vcs=" + al_str(vcs) + ", kernel_certs=" + al_str(certs) + ((optRw > 0n) ? (", opt_verified=" + al_str(optRw)) : "") + (al_truthy(opts.get("opt")) ? (", opt_equiv_certs=" + al_str(optCerts)) : "") + " in " + ms + " ms"));
    }
    return 0n;
  }
}

/** Pure-compile projected runtime source with --caps none and invoke alien-verify on the module-helper-pruned source, checking spec/law/VC/cert counts. */
/** @caps (!io !fs !exec !try) */
export function xacVerifyNativeFile(opts: XacOpts, compiler: string, verifyBin: string, source: string, label: string, dir: string, contractsCnt: bigint, lawsCnt: bigint, optRw: bigint, optCerts: bigint, t0: bigint, emitOk: boolean): bigint {
  return xacLetOkWith(e(xacErrOpts(opts, "verify-native", e, 1n, t0)), (runtimeSource(xacVerifyRuntimeSource(source, dir)))(), (() => {
    const tmpBin = xacPathJoin(dir, "verify_native_bin");
    const optsPure = mapDel(mapPut(mapPut(opts, "caps", "none"), "file", head(runtimeSource)), "manifest");
    const _ = xacSafeUnlink(tmpBin);
    const ex = xacRunElfCompile(optsPure, compiler, tmpBin);
    const rc = head(ex);
    if (((!(rc === 0n)) || (!al_truthy(xacRegularFileP(tmpBin))))) {
      return xacErrOpts(opts, "verify-native", xacPickErrMsg(head(tail(ex)), nth(2n, ex), "pure compilation failed"), ((rc === 0n) ? 1n : xacNormRc(rc)), t0);
    } else {
      const pr = xacPruneVerifyFile(source, dir, "native_input");
      const exV = (
        al_truthy(head(pr))
          ? sysExec([verifyBin, "--file", tail(pr), "--stats"], "")
          : [1n, "", tail(pr)]
      );
      const rcV = nth(0n, exV);
      const outV = nth(1n, exV);
      const errV = nth(2n, exV);
      if ((!(rcV === 0n))) {
        return xacErrOpts(opts, "verify-native", xacPickErrMsg(outV, errV, "alien-verify failed"), xacNormRc(rcV), t0);
      } else {
        const combined = (outV + "\n" + errV);
        const specs = xacExtractStatUint(combined, "specs=");
        const laws = xacExtractStatUint(combined, "laws=");
        const vcs = xacExtractStatUint(combined, "vcs=");
        const certs = xacExtractStatUint(combined, "kernel_certs=");
        if (((specs === null) || (laws === null) || (vcs === null) || (certs === null))) {
          return xacErrOpts(opts, "verify-native", "alien-verify did not emit verifiable stats", 1n, t0);
        } else if ((specs < contractsCnt)) {
          return xacErrOpts(opts, "verify-native", ("native verifier spec count (" + al_str(specs) + ") < declared contracts (" + al_str(contractsCnt) + ")"), 1n, t0);
        } else if ((laws < lawsCnt)) {
          return xacErrOpts(opts, "verify-native", ("native verifier law count (" + al_str(laws) + ") < declared laws (" + al_str(lawsCnt) + ")"), 1n, t0);
        } else if (al_truthy(emitOk)) {
          return xacEmitVerifyNativeOk(opts, label, source, contractsCnt, specs, laws, vcs, certs, optRw, optCerts, t0);
        } else {
          return 0n;
        }
      }
    }
  })());
}

/** Snapshot input source, count specs/laws, and run native certification (verifying both optimized and original when --opt is set). */
/** @caps (!io !fs !exec !try) */
export function xacVerifyNativeSnapshot(opts: XacOpts, selfDir: string, compiler: string, verifyBin: string, srcFile: string, origLabel: string, dir: string, t0: bigint): bigint {
  const source = xacPathJoin(dir, "source.aln");
  const _ = writeFile(source, readFile(srcFile));
  return xacLetOkWith(e(xacErrOpts(opts, "verify-native", e, 1n, t0)), counts(xacCountNativeSpecsAndLawsFile(source))(), (() => {
    const contractsCnt = head(counts);
    const lawsCnt = tail(counts);
    if ((opts.get("opt") === null)) {
      return xacVerifyNativeFile(opts, compiler, verifyBin, source, origLabel, dir, contractsCnt, lawsCnt, 0n, 0n, t0, true);
    } else {
      return xacLetOkWith(e(xacErrOpts(opts, "verify-native", e, 1n, t0)), (optInfo(xacRunOptForVerifyNative(opts, selfDir, verifyBin, source)))(), (() => {
        const optPair = al_at(optInfo, 0n);
        const optRw = al_at(optInfo, 1n);
        const optCerts = al_at(optInfo, 2n);
        const rc = xacVerifyNativeFile(opts, compiler, verifyBin, tail(optPair), origLabel, dir, contractsCnt, lawsCnt, optRw, optCerts, t0, null);
        xacCleanupOptPair(optPair);
        if ((rc === 0n)) {
          return xacVerifyNativeFile(opts, compiler, verifyBin, source, origLabel, dir, contractsCnt, lawsCnt, optRw, optCerts, t0, true);
        } else {
          return rc;
        }
      })());
    }
  })());
}

/** Whitelist option keys permitted alongside --verify-native. */
export function xacVerifyNativeAllowedKeyP(k: string): boolean {
  return (
    al_equal(k, "lean-out-flag") ||
    (
      al_equal(k, "verify-native") ||
      (
        al_equal(k, "verify") ||
        (
          al_equal(k, "native") ||
          (
            al_equal(k, "file") ||
            (
              al_equal(k, "orig-file") ||
              (
                al_equal(k, "caps") ||
                (
                  al_equal(k, "opt") ||
                  (
                    al_equal(k, "opt-bin") ||
                    (
                      al_equal(k, "opt-stats") ||
                      (
                        al_equal(k, "verify-bin") ||
                        (
                          al_equal(k, "compiler") ||
                          (
                            al_equal(k, "lib-dir") ||
                            (
                              al_equal(k, "no-macro-cache") ||
                              (
                                al_equal(k, "json") ||
                                (al_equal(k, "o2") || (al_equal(k, "o1-set") || al_equal(k, "strict-types")))
                              )
                            )
                          )
                        )
                      )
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

/** Find the first active CLI option key incompatible with --verify-native. */
export function xacVerifyNativeBadKey(ks: XacStrList, opts: XacOpts): unknown {
  return xacFindBadOptKey(ks, opts, xacVerifyNativeAllowedKeyP);
}

/** Validate that --verify-native is not combined with disallowed laws, manifests, capabilities, or flags. */
export function xacVerifyNativeConflictErr(opts: XacOpts): unknown {
  if (al_truthy(opts.get("no-typecheck"))) {
    return "--verify-native cannot be combined with --no-typecheck (formal verification requires full static type checking)";
  } else if (al_truthy(opts.get("opt-laws"))) {
    return "--verify-native requires built-in optimizer laws";
  } else if ((!(opts.get("manifest") === null))) {
    return "--verify-native does not support --aln-manifest (use --file <path>)";
  } else if (((!(opts.get("caps") === null)) && (!(al_equal(opts.get("caps"), "none"))))) {
    return "--verify-native requires --caps none (or omit --caps)";
  } else if (((opts.get("opt") === null) &&
    ((!(opts.get("opt-bin") === null)) || al_truthy(opts.get("opt-stats"))))) {
    return "--verify-native: --opt-bin and --opt-stats require --opt";
  } else {
    const badk = xacVerifyNativeBadKey(mapKeys(opts), opts);
    if ((badk === null)) {
      return null;
    } else {
      return ("--verify-native cannot be combined with " + xacFlagForKey(opts, badk));
    }
  }
}

/** Handle --verify-native / --verify --native: bundle imports, expand macros, resolve tools, and verify in a temp dir. */
/** @caps (!io !fs !exec !try) */
export function xacDoVerifyNative(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  const fileP = opts.get("file");
  const confErr = xacVerifyNativeConflictErr(opts);
  if ((!(confErr === null))) {
    return xacErrOpts(opts, "verify-native", confErr, 1n, t0);
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "verify-native", "--verify-native requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "verify-native", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(e(xacErrOpts(opts, "verify-native", e, 1n, t0)), sym("bundled"), workSrc0, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetTagged(e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "verify-native", e, 1n, t0);
      })()
    ), sym("expanded"), workSrc, mpair, xacMaybeExpandMacros(opts, selfDir, workSrc0, bpair), xacLetOkWith(e(
      (() => {
        xacCleanupMac(mpair);
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "verify-native", e, 1n, t0);
      })()
    ), (compiler(xacResolveCompiler(opts, selfDir)))(
      verifyBin(xacResolveVerifyBin(opts, selfDir)),
      td(xacMktempDir("xa_verify_nat"))
    ), (() => {
      const rc = xacVerifyNativeSnapshot(opts, selfDir, compiler, verifyBin, workSrc, xacOrigLabel(opts, "file"), td, t0);
      xacRmTempDir(td);
      xacCleanupMac(mpair);
      xacCleanupBundle(bpair);
      return rc;
    })())));
  }
}

/** Handle --verify: route --native to alien-verify, otherwise validate flags, locate Lean 4, and run full Lean kernel verification. */
/** @caps (!io !fs !exec !try) */
export function xacDoVerify(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  if (al_truthy(opts.get("native"))) {
    return xacDoVerifyNative(opts, selfDir, t0);
  } else {
    const fileP = opts.get("file");
    if (al_truthy(opts.get("no-typecheck"))) {
      return xacErrOpts(opts, "verify", "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)", 1n, t0);
    } else if ((!(opts.get("manifest") === null))) {
      return xacErrOpts(opts, "verify", "--verify does not support --aln-manifest (use --file <path>)", 1n, t0);
    } else if ((fileP === null)) {
      return xacErrOpts(opts, "verify", "--verify requires --file <path>", 1n, t0);
    } else if ((!al_truthy(xacRegularFileP(fileP)))) {
      return xacErrOpts(opts, "verify", ("input file not found: " + fileP), 1n, t0);
    } else if (al_truthy(xacNonX64TargetP(opts))) {
      return xacErrOpts(opts, "verify", ("--verify does not support --target " + opts.get("target")), 1n, t0);
    } else if ((!(opts.get("xao-cache") === null))) {
      return xacErrOpts(opts, "verify", "--verify does not support --xao-cache", 1n, t0);
    } else if (((!(opts.get("caps") === null)) && (!(al_equal(opts.get("caps"), "none"))))) {
      return xacErrOpts(opts, "verify", "--verify requires --caps none (or omit --caps)", 1n, t0);
    } else if (al_truthy(opts.get("opt-laws"))) {
      return xacErrOpts(opts, "verify", "--verify requires built-in optimizer laws", 1n, t0);
    } else {
      return xacLetTagged(e(xacErrOpts(opts, "verify", e, 1n, t0)), sym("bundled"), workSrc0, bpair, xacPrepareBundledFile(opts, fileP, selfDir), xacLetTagged(e(
        (() => {
          xacCleanupBundle(bpair);
          return xacErrOpts(opts, "verify", e, 1n, t0);
        })()
      ), sym("expanded"), workSrc, mpair, xacMaybeExpandMacros(opts, selfDir, workSrc0, bpair), xacLetOkWith(e(
        (() => {
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return xacErrOpts(opts, "verify", e, 1n, t0);
        })()
      ), (compiler(xacResolveCompiler(opts, selfDir)))(leanBin(xacResolveLeanBin(opts, selfDir))), (() => {
        const leanExe = xacProbeLeanExe();
        if ((leanExe === null)) {
          xacCleanupMac(mpair);
          xacCleanupBundle(bpair);
          return xacErrOpts(opts, "verify", "Lean 4 binary not found on PATH or $HOME/.local/lean4/bin/lean", 1n, t0);
        } else {
          return xacLetOkWith(e(
            (() => {
              xacCleanupMac(mpair);
              xacCleanupBundle(bpair);
              return xacErrOpts(opts, "verify", e, 1n, t0);
            })()
          ), td(xacMktempDir("xa_verify"))(), (() => {
            const rc = xacVerifySnapshot(opts, selfDir, compiler, leanBin, leanExe, workSrc, xacOrigLabel(opts, "file"), td, t0);
            xacRmTempDir(td);
            xacCleanupMac(mpair);
            xacCleanupBundle(bpair);
            return rc;
          })());
        }
      })())));
    }
  }
}

/** Return the 16 MiB cap enforced when snapshotting non-regular stream inputs (pipes, FIFOs, /dev/fd). */
export function xacInputCap(): bigint {
  return 16777216n;
}

/** Check whether a string is a 1..9-digit ASCII decimal file descriptor number. */
export function xacAllDigitsP(s: string): boolean {
  return ((al_len(s) > 0n) ? ((al_len(s) <= 9n) ? xacAllDigitsLoop(s, 0n, al_len(s)) : null) : null);
}

/** Tail-recursively verify every byte in a string is an ASCII digit ('0'..'9'). */
export function xacAllDigitsLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xacAllDigitsLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Test whether string s starts with literal prefix pfx. */
export function xacHasPrefixP(s: string, pfx: string): boolean {
  return (al_bool((al_len(s) >= al_len(pfx))) && al_equal(al_sub(s, 0n, al_len(pfx)), pfx));
}

/** Return (fd-or-nil . stat-or-nil) for p so callers can reuse the sys-stat tuple on ordinary regular files. */
// local
/** @caps (!fs-ro !try) */
function xacStreamFdWithStat(p: string): [unknown, unknown] {
  if (al_equal(p, "/dev/stdin")) {
    return cons("0", null);
  } else if ((al_truthy(xacHasPrefixP(p, "/dev/fd/")) && al_truthy(xacAllDigitsP(al_sub(p, 8n, al_len(p)))))) {
    return cons(al_sub(p, 8n, al_len(p)), null);
  } else if ((al_truthy(xacHasPrefixP(p, "/proc/self/fd/")) &&
    al_truthy(xacAllDigitsP(al_sub(p, 14n, al_len(p)))))) {
    return cons(al_sub(p, 14n, al_len(p)), null);
  } else {
    const st = xacTryStat(p);
    if (((!(st === null)) &&
      (!(al_truthy(nth(3n, st)))) &&
      al_truthy((() => {
        const ty = (nth(2n, st) & 61440n);
        return (al_bool((ty === 4096n)) || (al_bool((ty === 8192n)) || al_bool((ty === 49152n))));
      })()))) {
      return cons("", st);
    } else {
      return cons(null, st);
    }
  }
}

/**
 * Returns the fd number string for fd-style paths, "" for other stream
 * paths (FIFO, char device, socket), nil for ordinary paths.
 */
/** @caps (!fs-ro !try) */
export function xacStreamFd(p: string): unknown {
  return head(xacStreamFdWithStat(p));
}

/**
 * fd paths are read through /proc/<our pid>/fd/N (the child sees its own fds
 * on /dev/fd), everything is capped with head -c.
 */
/** @caps !exec */
export function xacReadStream(p: string, fdn: string): XacResult<string> {
  const cap = xacInputCap();
  const script = (
    (al_len(fdn) > 0n)
      ? "exec /usr/bin/head -c \"$1\" \"/proc/$PPID/fd/$2\""
      : "exec /usr/bin/head -c \"$1\" -- \"$2\""
  );
  const ex = sysExec(
    ["/bin/sh", "-c", script, "_", al_str(al_wrap((cap + 1n))), ((al_len(fdn) > 0n) ? fdn : p)],
    ""
  );
  const out = nth(1n, ex);
  if ((!(nth(0n, ex) === 0n))) {
    return cons(null, ("cannot read input " + p + ": " + xacTrim(nth(2n, ex))));
  } else if ((al_len(out) > cap)) {
    return cons(null, ("input " + p + " exceeds " + al_str(cap) + " byte limit"));
  } else {
    return cons(true, out);
  }
}

/**
 * -> (ok . #(opts tmpdir file-st)) | (nil . (msg . tmpdir))
 * Snapshot any non-regular stream inputs referenced by the listed CLI option keys into private temp files,
 * returning any cached stat tuple for ordinary --file paths separately so opts stays pure CLI flags.
 */
/** @caps (!fs !exec !try) */
export function xacMatKeys(keys: XacStrList, opts: XacOpts, td: unknown): XacResult<unknown> {
  return xacMatKeysSeen(keys, opts, td, new Map(), null);
}

/**
 * seen: map from normalized stream key to snapshot path so each distinct stream is read once
 * and shared by every option that names it (a pipe cannot be read twice).
 */
/** @caps (!fs !exec !try) */
export function xacMatKeysSeen(keys: XacStrList, opts: XacOpts, td: unknown, seen: XacStrMap, fileSt: unknown): XacResult<unknown> {
  if ((keys === null)) {
    return cons(true, [opts, td, fileSt]);
  } else {
    const k = head(keys);
    const p = opts.get(k);
    const sres = (
      ((!(p === null)) && stringp(p) && (al_len(p) > 0n))
        ? xacStreamFdWithStat(p)
        : cons(null, null)
    );
    const fdn = head(sres);
    const st = tail(sres);
    if ((fdn === null)) {
      const fst1 = ((al_equal(k, "file") && (!(st === null))) ? st : fileSt);
      return xacMatKeysSeen(tail(keys), opts, td, seen, fst1);
    } else if (seen.has(xacSeenKey(p, fdn))) {
      return xacMatKeysSeen(tail(keys), xacMatNote(k, p, mapPut(opts, k, seen.get(xacSeenKey(p, fdn)))), td, seen, fileSt);
    } else {
      return xacLetOkWith(e(cons(null, cons(e, td))), (bytes(xacReadStream(p, fdn)))(dir(((td === null) ? xacMktempDir("xa_cli_in") : cons(true, td)))), (() => {
        const dest = xacPathJoin(dir, (k + ".in"));
        const w = xaTry(
          (() => {
            return bytesWriteFile(bytes, dest, 384n);
          })
        );
        if (al_eq(al_at(w, 0n), sym("ok"))) {
          return xacMatKeysSeen(tail(keys), xacMatNote(k, p, mapPut(opts, k, dest)), dir, mapPut(seen, xacSeenKey(p, fdn), dest), fileSt);
        } else {
          return cons(null, cons(("cannot snapshot input " + p), dir));
        }
      })());
    }
  }
}

/**
 * Remember the path the user typed (snapshot paths are temp files).
 * Normalize a stream path or numeric fd into a deduplication key so pipes are never read twice.
 */
export function xacSeenKey(p: string, fdn: string): string {
  if ((al_len(fdn) > 0n)) {
    return ("fd:" + fdn);
  } else {
    return p;
  }
}

/** Record the original user-supplied path under 'orig-<key>' before replacing it with a temp snapshot path. */
export function xacMatNote(k: string, p: string, opts: XacOpts): XacOpts {
  return mapPut(opts, ("orig-" + k), p);
}

/** Return the user's original path label for an option key, falling back to its current value. */
export function xacOrigLabel(opts: XacOpts, k: string): unknown {
  return al_map_get_or(opts, ("orig-" + k), opts.get(k));
}

/** Whitelist option keys permitted alongside --fmt / --fmt-in-place / --fmt-check. */
export function xacFmtAllowedKeyP(k: string): boolean {
  return (
    al_equal(k, "lean-out-flag") ||
    (
      al_equal(k, "fmt") ||
      (
        al_equal(k, "fmt-in-place") ||
        (
          al_equal(k, "fmt-check") ||
          (
            al_equal(k, "fmt-bin") ||
            (
              al_equal(k, "no-letstar") ||
              (
                al_equal(k, "no-thread") ||
                (
                  al_equal(k, "no-cond") ||
                  (
                    al_equal(k, "no-and") ||
                    (al_equal(k, "file") || (al_equal(k, "orig-file") || al_equal(k, "json")))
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

/** Convert an internal options map key back into its user-facing '--flag' spelling for error messages. */
export function xacFlagForKey(opts: XacOpts, k: string): string {
  if (al_equal(k, "lean-out")) {
    return al_map_get_or(opts, "lean-out-flag", "--lean-out");
  } else if (al_equal(k, "aln-manifest")) {
    return "--aln-manifest";
  } else if (al_equal(k, "link-libs-rev")) {
    return "--link-lib";
  } else if (al_equal(k, "link-dirs-rev")) {
    return "--link-dir";
  } else {
    return ("--" + k);
  }
}

/** Find the first active CLI option key incompatible with --fmt mode. */
export function xacFmtBadKey(ks: XacStrList, opts: XacOpts): unknown {
  return xacFindBadOptKey(ks, opts, xacFmtAllowedKeyP);
}

/** Reject formatter-only flags (--fmt-bin, --no-letstar/thread/cond/and) when --fmt is not enabled. */
export function xacFmtOnlyOptErr(opts: XacOpts): unknown {
  if (al_truthy(opts.get("fmt"))) {
    return null;
  } else if ((!(opts.get("fmt-bin") === null))) {
    return "--fmt-bin is only valid with --fmt/--fmt-in-place/--fmt-check";
  } else if (al_truthy(opts.get("no-letstar"))) {
    return "--no-letstar is only valid with --fmt/--fmt-in-place/--fmt-check";
  } else if (al_truthy(opts.get("no-thread"))) {
    return "--no-thread is only valid with --fmt/--fmt-in-place/--fmt-check";
  } else if (al_truthy(opts.get("no-cond"))) {
    return "--no-cond is only valid with --fmt/--fmt-in-place/--fmt-check";
  } else if (al_truthy(opts.get("no-and"))) {
    return "--no-and is only valid with --fmt/--fmt-in-place/--fmt-check";
  } else {
    return null;
  }
}

/** Reject mutually exclusive or incompatible flag combinations with --fmt mode. */
export function xacFmtConflictErr(opts: XacOpts): unknown {
  if ((al_truthy(opts.get("fmt-in-place")) && al_truthy(opts.get("fmt-check")))) {
    return "--fmt-in-place and --fmt-check are mutually exclusive";
  } else if (al_truthy(opts.get("o1-set"))) {
    return "--fmt cannot be combined with -O1";
  } else if ((!(opts.get("manifest") === null))) {
    return "--fmt cannot be combined with --aln-manifest (use --file <path>)";
  } else {
    const badk = xacFmtBadKey(mapKeys(opts), opts);
    if ((badk === null)) {
      return null;
    } else {
      return ("--fmt cannot be combined with " + xacFlagForKey(opts, badk));
    }
  }
}

/** Check for tool modes that bypass AOT compilation, even if a source input is present. */
export function xacNonCompileModeP(opts: XacOpts): boolean {
  return al_or(
    opts.get("reader-self-test"),
    () => al_or(
      opts.get("verify"),
      () => al_or(
        opts.get("verify-native"),
        () => al_or(
          opts.get("compile-daemon"),
          () => al_or(
            opts.get("daemon-start"),
            () => al_or(
              opts.get("daemon-stop"),
              () => al_or(
                opts.get("daemon-status"),
                () => al_or(
                  opts.get("eval-fast"),
                  () => al_or(
                    opts.get("setup-git-diff"),
                    () => al_or(
                      opts.get("jit-aln"),
                      () => al_or(
                        opts.get("lean"),
                        () => al_or(
                          opts.get("expand-macros"),
                          () => al_or(
                            opts.get("emit-air"),
                            () => al_or(opts.get("emit-air-l"), () => al_or(opts.get("render"), () => opts.get("fmt")))
                          )
                        )
                      )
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

/** Check whether assembly can chain into another mode or an AOT compile. */
export function xacHasActionAfterAssemble(opts: XacOpts): boolean {
  return al_or(xacNonCompileModeP(opts), () => al_or(opts.get("file"), () => opts.get("manifest")));
}

/** Reject incompatible source inputs before dispatch, stream reads, or other side effects. */
export function xacSourceOutputConflictErr(opts: XacOpts): unknown {
  const fileP = opts.get("file");
  const manP = opts.get("manifest");
  const autoXao = opts.get("auto-xao");
  if ((al_truthy(fileP) && al_truthy(manP))) {
    return "--file and --aln-manifest are mutually exclusive";
  } else if ((al_truthy(opts.get("jit-aln")) && (al_truthy(fileP) || al_truthy(manP)))) {
    return "--jit-aln is mutually exclusive with --file and --aln-manifest";
  } else if ((al_truthy(autoXao) && al_truthy(manP))) {
    return "--auto-xao cannot be combined with --aln-manifest (use --file <path>)";
  } else {
    return null;
  }
}

/** Top-level mode dispatcher with optional cached sys-stat tuple for --file. */
// local
/** @caps (!io !fs !net !exec !try) */
function xacDispatchSt(opts: XacOpts, selfDir: string, t0: bigint, fileSt: unknown): bigint {
  if (al_truthy(opts.get("help"))) {
    return xacPrintHelp();
  } else if ((al_truthy(opts.get("native")) &&
    (opts.get("verify") === null) &&
    (opts.get("verify-native") === null))) {
    return xacErrOpts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1n, t0);
  } else if ((al_truthy(opts.get("verify-native")) ||
    (al_truthy(opts.get("verify")) && al_truthy(opts.get("native"))))) {
    return xacDoVerifyNative(opts, selfDir, t0);
  } else {
    const asmDir = opts.get("assemble");
    if ((!(asmDir === null))) {
      const hasNext = xacHasActionAfterAssemble(opts);
      const emitAsm = (al_bool((opts.get("json") === null)) || al_bool((!al_truthy(hasNext))));
      const arc = xacDoAssemble(asmDir, opts, emitAsm, t0);
      if (((!(arc === 0n)) || (!al_truthy(hasNext)))) {
        return arc;
      } else {
        return xacDispatchBuildSt(opts, selfDir, t0, null);
      }
    } else {
      return xacDispatchBuildSt(opts, selfDir, t0, fileSt);
    }
  }
}

/** Top-level mode dispatcher handling --help, --verify-native, optional chained --assemble, and build/tool modes. */
/** @caps (!io !fs !net !exec !try) */
export function xacDispatch(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacDispatchSt(opts, selfDir, t0, null);
}

/** Dispatch parsed CLI options with optional cached sys-stat tuple for --file. */
// local
/** @caps (!io !fs !net !exec !try) */
function xacDispatchBuildSt(opts: XacOpts, selfDir: string, t0: bigint, fileSt: unknown): bigint {
  if (al_truthy(opts.get("reader-self-test"))) {
    return xacReaderSelfTest();
  } else if ((al_truthy(opts.get("native")) &&
    (opts.get("verify") === null) &&
    (opts.get("verify-native") === null))) {
    return xacErrOpts(opts, "cli", "--native is only valid with --verify (use --verify --native or --verify-native)", 1n, t0);
  } else if (al_truthy(opts.get("verify-native"))) {
    return xacDoVerifyNative(opts, selfDir, t0);
  } else if (al_truthy(opts.get("verify"))) {
    return xacDoVerify(opts, selfDir, t0);
  } else if (al_truthy(opts.get("compile-daemon"))) {
    return xacDoDaemon(opts, selfDir, t0);
  } else if (al_truthy(opts.get("daemon-start"))) {
    return xacDoDaemonStart(opts, selfDir, t0);
  } else if (al_truthy(opts.get("daemon-stop"))) {
    return xacDoDaemonStop(opts, t0);
  } else if (al_truthy(opts.get("daemon-status"))) {
    return xacDoDaemonStatus(opts, t0);
  } else if ((!(opts.get("eval-fast") === null))) {
    return xacDoEvalFast(opts, selfDir, t0);
  } else if ((!(opts.get("setup-git-diff") === null))) {
    return xacDoSetupGitDiff(opts, selfDir, t0);
  } else if ((!(opts.get("jit-aln") === null))) {
    return xacDoJit(opts, selfDir, t0);
  } else if (al_truthy(opts.get("lean"))) {
    return xacDoLean(opts, selfDir, t0);
  } else if (al_truthy(opts.get("expand-macros"))) {
    return xacDoExpandMacros(opts, selfDir, t0);
  } else if ((al_truthy(opts.get("emit-air")) || al_truthy(opts.get("emit-air-l")))) {
    return xacDoEmitAir(opts, selfDir, t0);
  } else if ((!(opts.get("render") === null))) {
    return xacDoRender(opts, selfDir, t0);
  } else if (al_truthy(opts.get("fmt"))) {
    return xacDoFmt(opts, selfDir, t0);
  } else {
    return xacDoCompileSt(opts, selfDir, t0, fileSt);
  }
}

/** Dispatch parsed CLI options to the active tool, daemon, verification, JIT, formatting, or compilation handler. */
/** @caps (!io !fs !net !exec !try) */
export function xacDispatchBuild(opts: XacOpts, selfDir: string, t0: bigint): bigint {
  return xacDispatchBuildSt(opts, selfDir, t0, null);
}

/** Return embedded reader edge-case snippets (|...| escapes, quasiquote, BOM/NBSP/CR comments, shebang, malformed forms) for --reader-self-test. */
export function xacRcSnippets(): XacStrList {
  return [
    "(def f (x) (+ x 1) '|;| (+ x 1000))",
    "(def zz () '|nil)|) (def y () 1)",
    "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
    "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
    "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
    "; only a comment |\n",
    "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
    "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
    "#!/usr/bin/env alien-run\n(+ 1 2)",
    "#!/bin/sh",
    "#!/bin/sh\n; comment\n(list 1 2)",
    "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
    " #!/bin/sh\n(a)",
    "(a)\n#!/bin/sh",
    (bytesByte(239n) + bytesByte(187n) + bytesByte(191n) + "#!/bin/sh\n(a)"),
    " #!/bin/sh (\n1",
    "(a)\n#!/bin/sh (\n",
    ("(a" + bytesByte(12n) + "b" + bytesByte(11n) + "c " + bytesByte(194n) + bytesByte(160n) + "d " + bytesByte(239n) + bytesByte(187n) + bytesByte(191n) + "e)"),
    (bytesByte(239n) + bytesByte(187n) + bytesByte(191n) + "(a) (b)"),
    ("(a) ; c" + bytesByte(13n) + "(b)" + bytesByte(10n) + "(d)"),
    ("(a) ; c" + bytesByte(12n) + "(b)" + bytesByte(11n) + "(c)" + bytesByte(10n) + "(d)"),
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

/**
 * Agreed behaviour (readers review): these must be ACCEPTED by the native reader (agreement alone would also
 * pass if every reader rejected them).  \f, \v, NBSP and the BOM are ordinary symbol bytes; `;` comments end only at \n;
 * `#!` at byte offset 0 skips to `\n` or EOF.
 */
/** @caps !try */
export function xacRcMustParseP(): boolean {
  return xacRcMustParseLoop([
    "`(a ,x ,@xs) `(a `(b ,(c ,d)))",
    "'(a,b a`b a,@b ,,c `,d ,@e x# y#z)",
    "#!/usr/bin/env alien-run\n(+ 1 2)",
    "#!/bin/sh",
    "#!/bin/sh\n; comment\n(list 1 2)",
    "#!/bin/sh (unclosed \"quote\n(+ 3 4)",
    ("(a" + bytesByte(12n) + "b" + bytesByte(11n) + "c)"),
    ("(" + bytesByte(194n) + bytesByte(160n) + "d)"),
    (bytesByte(239n) + bytesByte(187n) + bytesByte(191n) + "(a) (b)"),
    ("(a) ; c" + bytesByte(13n) + "(b)" + bytesByte(10n) + "(d)")
  ]);
}

/** Verify every snippet in the required-acceptance list parses cleanly under builtin parse-lisp. */
/** @caps !try */
export function xacRcMustParseLoop(items: XacStrList): boolean {
  if ((items === null)) {
    return true;
  } else if (al_eq(al_at(xaTry(
    (() => {
      return parseLisp(head(items));
    })
  ), 0n), sym("ok"))) {
    return xacRcMustParseLoop(tail(items));
  } else {
    return null;
  }
}

/** Assert exact parsed form counts for form-feed, CR-in-comment, comma-in-quoted-list, and line-0-only shebang edge cases. */
/** @caps !try */
export function xacRcFormCountOkP(): boolean {
  const a = xaTry(
    (() => {
      return parseLisp(("(a" + bytesByte(12n) + "b)"));
    })
  );
  const c = xaTry(
    (() => {
      return parseLisp(("(a) ; c" + bytesByte(13n) + "(b)" + bytesByte(10n) + "(d)"));
    })
  );
  const q = xaTry(
    (() => {
      return parseLisp("'(a,b)");
    })
  );
  const sb1 = xaTry(
    (() => {
      return parseLisp("#!/usr/bin/env alien-run\n(+ 1 2)");
    })
  );
  const sb0 = xaTry(
    (() => {
      return parseLisp("#!/bin/sh");
    })
  );
  const sbs = xaTry(
    (() => {
      return parseLisp(" #!/bin/sh\n(a)");
    })
  );
  const sb2 = xaTry(
    (() => {
      return parseLisp("(a)\n#!/bin/sh");
    })
  );
  const sbb = xaTry(
    (() => {
      return parseLisp((bytesByte(239n) + bytesByte(187n) + bytesByte(191n) + "#!/bin/sh\n(a)"));
    })
  );
  const sbe1 = xaTry(
    (() => {
      return parseLisp(" #!/bin/sh (\n1");
    })
  );
  const sbe2 = xaTry(
    (() => {
      return parseLisp("(a)\n#!/bin/sh (\n");
    })
  );
  return (
    al_eq(al_at(a, 0n), sym("ok")) &&
    (
      al_eq(al_at(c, 0n), sym("ok")) &&
      (
        al_eq(al_at(q, 0n), sym("ok")) &&
        (
          al_eq(al_at(sb1, 0n), sym("ok")) &&
          (
            al_eq(al_at(sb0, 0n), sym("ok")) &&
            (
              al_eq(al_at(sbs, 0n), sym("ok")) &&
              (
                al_eq(al_at(sb2, 0n), sym("ok")) &&
                (
                  al_eq(al_at(sbb, 0n), sym("ok")) &&
                  (
                    al_bool((!(al_eq(al_at(sbe1, 0n), sym("ok"))))) &&
                    (
                      al_bool((!(al_eq(al_at(sbe2, 0n), sym("ok"))))) &&
                      (
                        al_bool((al_len(head(al_at(a, 1n))) === 1n)) &&
                        (
                          al_bool((al_len(al_at(c, 1n)) === 2n)) &&
                          (
                            al_bool((al_len(head(tail(head(al_at(q, 1n))))) === 2n)) &&
                            (
                              al_bool((al_len(al_at(sb1, 1n)) === 1n)) &&
                              (
                                al_equal(head(al_at(sb1, 1n)), [sym("+"), 1n, 2n]) &&
                                (
                                  al_bool((al_at(sb0, 1n) === null)) &&
                                  (
                                    al_bool((al_len(al_at(sbs, 1n)) === 2n)) &&
                                    (al_bool((al_len(al_at(sb2, 1n)) === 2n)) && al_bool((al_len(al_at(sbb, 1n)) === 2n)))
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Check that two parsed ASTs are structurally equal and format identically via format-program. */
export function xacRcSame(a: unknown, b: unknown): boolean {
  return (al_equal(a, b) && al_equal(formatProgram(a), formatProgram(b)));
}

/** Compare xac-parse-lisp against builtin parse-lisp on one input, requiring matching accept/reject and AST. */
/** @caps !try */
export function xacRcCheck(txt: string): unknown {
  const b = xaTry(
    (() => {
      return parseLisp(txt);
    })
  );
  const m = xacParseLisp(txt);
  if (al_eq(al_at(b, 0n), sym("ok"))) {
    if ((head(m) === null)) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xacRcSame(al_at(b, 1n), tail(m)))) {
      return null;
    } else {
      return "AST differs from the compiler's reader";
    }
  } else if (al_truthy(head(m))) {
    return "tool accepts input the compiler rejects";
  } else {
    return null;
  }
}

/** Run reader-parity checks over every embedded snippet, returning the first failure message or nil. */
/** @caps !try */
export function xacRcCheckAll(items: XacStrList, i: bigint): unknown {
  if ((items === null)) {
    return null;
  } else {
    const e = xacRcCheck(head(items));
    if ((e === null)) {
      return xacRcCheckAll(tail(items), al_wrap((i + 1n)));
    } else {
      return ("snippet " + al_str(i) + ": " + e);
    }
  }
}

/** Locate tests/reader_corpus.aln from the repo root or one directory below. */
/** @caps (!fs-ro !try) */
export function xacRcCorpusPath(): unknown {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** Handle --reader-self-test: verify CLI reader parity and import prescan against the compiler's builtin reader. */
/** @caps (!io !fs-ro !try) */
export function xacReaderSelfTest(): bigint {
  const e1 = xacRcCheckAll(xacRcSnippets(), 0n);
  const impOk = (
    al_truthy(xacMayHaveImportP("(def a () '|\"|) (import m)"))
      ? (
        al_truthy(xacMayHaveImportP("(def a () '|;|) (IMPORT m)"))
          ? (
            al_truthy(xacMayHaveImportP("(ImPoRt m)"))
              ? (
                al_truthy(xacMayHaveImportP("(|i\\mport| m)"))
                  ? (
                    al_truthy(xacMayHaveImportP("\\"))
                      ? al_bool((!(al_truthy(xacMayHaveImportP("(def a () 1)")))))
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
  const argsOk = (
    al_truthy(head(xacValidateArgs("")))
      ? (
        al_truthy(head(xacValidateArgs("  ")))
          ? (
            al_truthy(head(xacValidateArgs("; comment")))
              ? (
                al_truthy(head(xacValidateArgs("()")))
                  ? (
                    al_truthy(head(xacValidateArgs("(|a b| 2.5) ; comment")))
                      ? (
                        al_bool((head(xacValidateArgs("(42) (43)")) === null)) &&
                        (
                          al_bool((head(xacValidateArgs("(42) tail")) === null)) &&
                          al_bool((head(xacValidateArgs("(42 . 43)")) === null))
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
  );
  const cp = xacRcCorpusPath();
  const e2 = ((cp === null) ? null : xacRcCheck(readFile(cp)));
  const e3 = (
    (al_truthy(xacRcMustParseP()) && al_truthy(xacRcFormCountOkP()))
      ? null
      : "agreed reader syntax or whitespace bytes not accepted"
  );
  const bOk = (() => {
    const b1 = xacConcatPairContentsLoop([
      cons("a.aln", "(module a (export f) (def f () 1))"),
      cons("b.aln", "#!/usr/bin/env alien\n(import a)\n(def main () (a/f))")
    ], null);
    const p1 = xaTry(
      (() => {
        return parseLisp(b1);
      })
    );
    const b2 = xacConcatPairContentsLoop([cons("a.aln", "#!/bin/sh\n#!/not-a-shebang\n(a)")], null);
    const p2 = xaTry(
      (() => {
        return parseLisp(b2);
      })
    );
    return (
      al_eq(al_at(p1, 0n), sym("ok")) &&
      (
        al_bool((al_len(al_at(p1, 1n)) === 3n)) &&
        (al_eq(al_at(p2, 0n), sym("ok")) && al_bool((al_len(al_at(p2, 1n)) === 2n)))
      )
    );
  })();
  const dupOk = (() => {
    const f1 = tail(xacParseLisp("(def (gid a) ((x a)) -> a x)"));
    const f2 = tail(xacParseLisp("(def (gid a) ((x a)) -> a x)"));
    const s1 = xacDupScanForms(f1, "a.aln", new Map(), null);
    const r2 = (mapp(s1) ? xacDupScanForms(f2, "b.aln", s1, null) : "");
    return (stringp(r2) && al_bool((stringFind(r2, "Duplicate definition of gid", 0n) >= 0n)));
  })();
  if ((cp === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  } else {
    print((((e2 === null) ? "[PASS] " : "[FAIL] ") + "reader-corpus " + cp + ((e2 === null) ? "" : (": " + e2))));
  }
  print((((e1 === null) ? "[PASS] " : "[FAIL] ") + "reader-snippets" + ((e1 === null) ? "" : (": " + e1))));
  print((((e3 === null) ? "[PASS] " : "[FAIL] ") + "reader-agreed-syntax" + ((e3 === null) ? "" : (": " + e3))));
  print(((al_truthy(impOk) ? "[PASS] " : "[FAIL] ") + "import-prescan sees import after |...| tokens"));
  print(((al_truthy(bOk) ? "[PASS] " : "[FAIL] ") + "bundle-concat strips per-file byte-0 shebangs safely"));
  print(((al_truthy(argsOk) ? "[PASS] " : "[FAIL] ") + "--args accepts one proper list"));
  print(((al_truthy(dupOk) ? "[PASS] " : "[FAIL] ") + "dup-scan detects cross-file generic (def (f a) ...) duplicates"));
  if (((e1 === null) &&
    (e2 === null) &&
    (e3 === null) &&
    al_truthy(impOk) &&
    al_truthy(bOk) &&
    al_truthy(argsOk) &&
    al_truthy(dupOk))) {
    return 0n;
  } else {
    return 1n;
  }
}

/** Reject --strict-types when combined with --no-typecheck or with non-compiling modes. */
export function xacStrictTypesConflictErr(opts: XacOpts): unknown {
  if ((opts.get("strict-types") === null)) {
    return null;
  } else if (al_truthy(opts.get("no-typecheck"))) {
    return cons("cli", "--strict-types cannot be combined with --no-typecheck");
  } else if (al_truthy(opts.get("lean"))) {
    return cons("lean", "--lean cannot be combined with --strict-types");
  } else if ((!(opts.get("render") === null))) {
    return cons("render", "--render cannot be combined with --strict-types");
  } else if (al_truthy(opts.get("daemon-start"))) {
    return cons(
      "daemon-start",
      "--daemon-start cannot be combined with --strict-types (pass --strict-types per request on --fast or --eval-fast)"
    );
  } else if (al_truthy(opts.get("daemon-stop"))) {
    return cons("daemon-stop", "--daemon-stop cannot be combined with --strict-types");
  } else if (al_truthy(opts.get("daemon-status"))) {
    return cons("daemon-status", "--daemon-status cannot be combined with --strict-types");
  } else if ((!(opts.get("setup-git-diff") === null))) {
    return cons("setup-git-diff", "--setup-git-diff cannot be combined with --strict-types");
  } else if (al_truthy(opts.get("reader-self-test"))) {
    return cons("cli", "--reader-self-test cannot be combined with --strict-types");
  } else if (((!(opts.get("assemble") === null)) && (!al_truthy(xacHasActionAfterAssemble(opts))))) {
    return cons("assemble", "--assemble cannot be combined with --strict-types");
  } else {
    return null;
  }
}

/**
 * Map a stock ACR compile entry onto its `--acr-rt-qos` variant (mirrors xa-acr-rt-qos-entry in
 * src/xa_acr_driver.aln), so the flag swaps exactly the compiler `--call` target and nothing else.
 */
export function xacAcrRtQosEntry(base: string): string {
  if (al_equal(base, "xa-acr-compile-elf-packed")) {
    return "xa-acr-compile-elf-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-elf-o2-packed")) {
    return "xa-acr-compile-elf-o2-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-elf-coop-packed")) {
    return "xa-acr-compile-elf-coop-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-packed")) {
    return "xa-acr-compile-a64-elf-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-o2-packed")) {
    return "xa-acr-compile-a64-elf-o2-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-coop-packed")) {
    return "xa-acr-compile-a64-elf-coop-rt-qos-packed";
  } else {
    throw new Error(("--acr-rt-qos: no rt-qos variant of " + base));
  }
}

/** Reject invalid --acr option combinations and ACR-only flags used without --acr. */
export function xacAcrConflictErr(opts: XacOpts): unknown {
  if ((opts.get("acr") === null)) {
    if (al_truthy(opts.get("acr-coop"))) {
      return cons("cli", "--acr-coop requires --acr (or --runtime acr)");
    } else if (al_truthy(opts.get("acr-rt-qos"))) {
      return cons("cli", "--acr-rt-qos requires --acr (or --runtime acr)");
    } else if ((!(opts.get("acr-workers") === null))) {
      return cons("cli", "--acr-workers requires --acr (or --runtime acr)");
    } else if (al_truthy(opts.get("no-actor-fastpath"))) {
      return cons("cli", "--no-actor-fastpath requires --acr (or --runtime acr)");
    } else {
      return null;
    }
  } else if ((al_truthy(xacAcrObjTargetP(opts)) && (!al_truthy(xacObjModeP(opts))))) {
    return cons(
      "compile",
      ("--acr on " + opts.get("target") + " builds " + xacAcrObjKind(opts) + " object: use --out-obj (or --link-*)")
    );
  } else if ((al_truthy(xacAcrObjTargetP(opts)) &&
    (al_truthy(opts.get("acr-coop")) || al_truthy(opts.get("acr-rt-qos"))))) {
    return cons(
      "compile",
      ("--acr-coop and --acr-rt-qos are not supported for " + opts.get("target") + " ACR objects")
    );
  } else if ((al_truthy(xacAcrObjTargetP(opts)) &&
    ((!(opts.get("acr-workers") === null)) || al_truthy(opts.get("no-actor-fastpath"))))) {
    return cons(
      "cli",
      "--acr-workers / --no-actor-fastpath apply to --acr runs; set ALIEN_ACR_WORKERS in the host process"
    );
  } else if ((al_truthy(xacAcrObjTargetP(opts)) &&
    ((!(opts.get("manifest") === null)) ||
      (!(opts.get("minos") === null)) ||
      (!(opts.get("sdk-version") === null))))) {
    return cons(
      "compile",
      ("--acr on " + opts.get("target") + " supports only --file, --lib, --lib-prefix, --emit-header, --emit-modulemap, --gc-size and" + " -O2")
    );
  } else if ((al_truthy(xacAcrObjTargetP(opts)) &&
    (al_truthy(opts.get("strict-types")) || al_truthy(opts.get("no-typecheck"))))) {
    return cons(
      "compile",
      ("--acr on " + opts.get("target") + " does not support --strict-types or --no-typecheck")
    );
  } else if (((!al_truthy(xacAcrObjTargetP(opts))) && (!al_truthy(xacElfExeTargetP(opts))))) {
    return cons(
      "compile",
      ("--acr is not supported on " + opts.get("target") + " (ACR targets: x86-64-linux, aarch64-linux, and Apple / Android --out-obj objects)")
    );
  } else if (((!al_truthy(xacAcrObjTargetP(opts))) &&
    (al_truthy(xacObjModeP(opts)) || al_truthy(opts.get("lib"))))) {
    return cons("compile", "--acr can only be used with ELF compilation (--file or --aln-manifest)");
  } else if ((al_truthy(opts.get("acr-coop")) && al_truthy(opts.get("o2")))) {
    return cons("compile", "--acr-coop cannot be combined with -O2");
  } else if ((!(opts.get("jit-aln") === null))) {
    return cons("cli", "--acr cannot be combined with --jit-aln");
  } else if ((al_truthy(opts.get("sandbox")) || al_truthy(opts.get("safe-jit")))) {
    return cons("cli", "--acr cannot be combined with --sandbox or --safe-jit");
  } else if (al_truthy(opts.get("fast"))) {
    return cons("compile", "--acr cannot be combined with --fast");
  } else if ((al_truthy(opts.get("xao-cache")) || al_truthy(opts.get("auto-xao")))) {
    return cons("compile", "--acr cannot be combined with --xao-cache or --auto-xao");
  } else if ((!(opts.get("eval-fast") === null))) {
    return cons("cli", "--acr cannot be combined with --eval-fast");
  } else if ((al_truthy(opts.get("compile-daemon")) ||
    al_truthy(opts.get("daemon-start")) ||
    al_truthy(opts.get("daemon-stop")) ||
    al_truthy(opts.get("daemon-status")))) {
    return cons("cli", "--acr cannot be combined with daemon modes");
  } else if ((al_truthy(opts.get("verify")) ||
    al_truthy(opts.get("verify-native")) ||
    al_truthy(opts.get("lean")) ||
    (!(opts.get("render") === null)) ||
    al_truthy(opts.get("fmt")) ||
    al_truthy(opts.get("expand-macros")) ||
    al_truthy(opts.get("emit-air")) ||
    al_truthy(opts.get("emit-air-l")) ||
    (!(opts.get("setup-git-diff") === null)) ||
    al_truthy(opts.get("reader-self-test")))) {
    return cons("cli", "--acr can only be used with ELF compilation (--file or --aln-manifest)");
  } else if (((!(opts.get("caps") === null)) && (!(al_equal(opts.get("caps"), "all"))))) {
    return cons(
      "compile",
      ("--acr does not support --caps " + opts.get("caps") + " (ACR builds are not capability-restricted; omit --caps or use --caps all)")
    );
  } else if (al_truthy(opts.get("check-contracts"))) {
    return cons("compile", "--acr does not support --check-contracts");
  } else if ((!(opts.get("trace") === null))) {
    return cons("compile", "--acr does not support --trace");
  } else if (al_truthy(opts.get("profile"))) {
    return cons(
      "compile",
      (
        al_truthy(opts.get("profile-json"))
          ? "--acr does not support --profile-json"
          : "--acr does not support --profile"
      )
    );
  } else {
    return null;
  }
}

/** Name the batch-compile, daemon-control or warm-eval mode selected in opts (the CLI stage label), or nil. */
export function xacDaemonLikeMode(opts: XacOpts): unknown {
  if (al_truthy(opts.get("compile-daemon"))) {
    return "compile-daemon";
  } else if (al_truthy(opts.get("daemon-start"))) {
    return "daemon-start";
  } else if (al_truthy(opts.get("daemon-stop"))) {
    return "daemon-stop";
  } else if (al_truthy(opts.get("daemon-status"))) {
    return "daemon-status";
  } else if ((!(opts.get("eval-fast") === null))) {
    return "eval-fast";
  } else {
    return null;
  }
}

/**
 * First per-build flag in opts that mode cannot honor, as it would be spelled on the command line, or nil:
 * `--compile-daemon` serves every batch request with the default packed x86-64 `-O1` shaken build and all capabilities,
 * the daemon controls build nothing, and `--eval-fast` runs in the daemon's sandboxed eval worker (which validates
 * `--caps` itself).
 */
export function xacDaemonDroppedFlag(opts: XacOpts, mode: string): unknown {
  const caps = opts.get("caps");
  if (((!(caps === null)) && (!(al_equal(mode, "eval-fast"))) && (!(al_equal(caps, "all"))))) {
    return ("--caps " + caps);
  } else if (al_truthy(opts.get("check-contracts"))) {
    return "--check-contracts";
  } else if ((!(opts.get("trace") === null))) {
    return "--trace";
  } else if (al_truthy(opts.get("profile"))) {
    if (al_truthy(opts.get("profile-json"))) {
      return "--profile-json";
    } else {
      return "--profile";
    }
  } else if (al_truthy(opts.get("o2"))) {
    return "-O2";
  } else if (al_truthy(xacNonX64TargetP(opts))) {
    return ("--target " + opts.get("target"));
  } else if (al_truthy(opts.get("no-shake"))) {
    return "--no-shake";
  } else if ((al_truthy(opts.get("shake")) && (!(al_equal(mode, "compile-daemon"))))) {
    return "--shake";
  } else {
    return null;
  }
}

/**
 * Fail closed instead of silently dropping a capability restriction, contract checks, tracing, profiling, -O2, an
 * AArch64 target or a shake setting that the batch compile daemon, the daemon controls or `--eval-fast` cannot apply.
 */
export function xacDaemonFlagsConflictErr(opts: XacOpts): unknown {
  const mode = xacDaemonLikeMode(opts);
  const bad = ((mode === null) ? null : xacDaemonDroppedFlag(opts, mode));
  if ((bad === null)) {
    return null;
  } else if (al_equal(mode, "compile-daemon")) {
    return cons(
      mode,
      ("--compile-daemon does not support " + bad + " (batch requests always build the default x86-64 -O1 binary with all capabilities)")
    );
  } else if (al_equal(mode, "eval-fast")) {
    return cons(mode, ("--eval-fast does not support " + bad));
  } else {
    return cons(mode, ("--" + mode + " does not support " + bad + " (pass build flags per request on --fast)"));
  }
}

/** Reject --no-typecheck in verification, extraction, rendering, daemon-control, and non-compiling modes. */
export function xacNoTypecheckConflictErr(opts: XacOpts): unknown {
  if ((opts.get("no-typecheck") === null)) {
    return null;
  } else if (al_truthy(opts.get("verify"))) {
    return cons(
      "verify",
      "--verify cannot be combined with --no-typecheck (formal verification requires full static type checking)"
    );
  } else if (al_truthy(opts.get("lean"))) {
    return cons(
      "lean",
      "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)"
    );
  } else if ((!(opts.get("render") === null))) {
    return cons("render", "--render cannot be combined with --no-typecheck");
  } else if (al_truthy(opts.get("daemon-start"))) {
    return cons(
      "daemon-start",
      "--daemon-start cannot be combined with --no-typecheck (pass --no-typecheck per request on --fast or --eval-fast)"
    );
  } else if (al_truthy(opts.get("daemon-stop"))) {
    return cons("daemon-stop", "--daemon-stop cannot be combined with --no-typecheck");
  } else if (al_truthy(opts.get("daemon-status"))) {
    return cons("daemon-status", "--daemon-status cannot be combined with --no-typecheck");
  } else if ((!(opts.get("setup-git-diff") === null))) {
    return cons("setup-git-diff", "--setup-git-diff cannot be combined with --no-typecheck");
  } else if (al_truthy(opts.get("reader-self-test"))) {
    return cons("cli", "--reader-self-test cannot be combined with --no-typecheck");
  } else if (((!(opts.get("assemble") === null)) && (!al_truthy(xacHasActionAfterAssemble(opts))))) {
    return cons("assemble", "--assemble cannot be combined with --no-typecheck");
  } else {
    return null;
  }
}

/** Count how many mutually exclusive primary build output flags are set in opts. */
export function xacOutputModeCount(opts: XacOpts): bigint {
  return al_wrap((((!(opts.get("bin") === null)) ? 1n : 0n) + al_wrap((((!(opts.get("out-obj") === null)) ? 1n : 0n) + al_wrap((((!(opts.get("link-exe") === null)) ? 1n : 0n) + al_wrap((((!(opts.get("link-shared") === null)) ? 1n : 0n) + ((!(opts.get("link-staticlib") === null)) ? 1n : 0n)))))))));
}

/** Return the first active multi-target/object/link flag name in opts, or nil if none is set. */
export function xacFirstMtFlag(opts: XacOpts): unknown {
  if ((!(opts.get("out-obj") === null))) {
    return "--out-obj";
  } else if ((!(opts.get("link-exe") === null))) {
    return "--link-exe";
  } else if ((!(opts.get("link-shared") === null))) {
    return "--link-shared";
  } else if ((!(opts.get("link-staticlib") === null))) {
    return "--link-staticlib";
  } else if (al_truthy(opts.get("lib"))) {
    return "--lib";
  } else if ((!(opts.get("lib-prefix") === null))) {
    return "--lib-prefix";
  } else if ((!(opts.get("emit-header") === null))) {
    return "--emit-header";
  } else if ((!(opts.get("emit-modulemap") === null))) {
    return "--emit-modulemap";
  } else if ((!(opts.get("android-api") === null))) {
    return "--android-api";
  } else if ((!(opts.get("minos") === null))) {
    return "--minos";
  } else if ((!(opts.get("sdk-version") === null))) {
    return "--sdk-version";
  } else if ((!(opts.get("link-libs-rev") === null))) {
    return "--link-lib";
  } else if ((!(opts.get("link-dirs-rev") === null))) {
    return "--link-dir";
  } else {
    return null;
  }
}

/** Return the active non-compile mode flag name for conflict diagnostics, or nil. */
export function xacActiveNonCompileFlag(opts: XacOpts): unknown {
  if (al_truthy(opts.get("emit-air"))) {
    return "--emit-air";
  } else if (al_truthy(opts.get("emit-air-l"))) {
    return "--emit-air-l";
  } else if (al_truthy(opts.get("lean"))) {
    return "--lean";
  } else if ((!(opts.get("render") === null))) {
    return "--render";
  } else if (al_truthy(opts.get("fmt"))) {
    return "--fmt";
  } else if (al_truthy(opts.get("verify"))) {
    return "--verify";
  } else if (al_truthy(opts.get("verify-native"))) {
    return "--verify-native";
  } else if (al_truthy(opts.get("expand-macros"))) {
    return "--expand-macros";
  } else if ((!(opts.get("jit-aln") === null))) {
    return "--jit-aln";
  } else if (al_truthy(opts.get("compile-daemon"))) {
    return "--compile-daemon";
  } else if (al_truthy(opts.get("daemon-start"))) {
    return "--daemon-start";
  } else if (al_truthy(opts.get("daemon-stop"))) {
    return "--daemon-stop";
  } else if (al_truthy(opts.get("daemon-status"))) {
    return "--daemon-status";
  } else if ((!(opts.get("eval-fast") === null))) {
    return "--eval-fast";
  } else if ((!(opts.get("setup-git-diff") === null))) {
    return "--setup-git-diff";
  } else if (al_truthy(opts.get("reader-self-test"))) {
    return "--reader-self-test";
  } else {
    return null;
  }
}

/** Validate multi-target, --out-obj, --lib, Apple version, and --link-* flag combinations fail-closed. */
/** @caps !exec */
export function xacMtConflictErr(opts: XacOpts): unknown {
  const apple = xacAppleTargetP(opts);
  const ios = xacIosTargetP(opts);
  const tgt = xacTargetName(opts);
  const ncFlag = xacActiveNonCompileFlag(opts);
  const mtFlag = xacFirstMtFlag(opts);
  const wasm = xacWasmTargetP(opts);
  const xtgt = al_or(xacAndroidTargetP(opts), () => al_or(xacWindowsTargetP(opts), () => wasm));
  if ((al_truthy(apple) && al_truthy(opts.get("safe-jit")))) {
    return cons("jit", ("--safe-jit is not supported on " + tgt));
  } else if ((al_truthy(apple) && al_truthy(opts.get("sandbox")))) {
    return cons("jit", ("--sandbox is not supported on " + tgt));
  } else if ((al_truthy(apple) && (!(opts.get("jit-aln") === null)))) {
    return cons("jit", ("--jit-aln is not supported on " + tgt));
  } else if ((al_truthy(xtgt) && al_truthy(opts.get("safe-jit")))) {
    return cons("jit", ("--safe-jit is not supported on " + tgt));
  } else if ((al_truthy(xtgt) && al_truthy(opts.get("sandbox")))) {
    return cons("jit", ("--sandbox is not supported on " + tgt));
  } else if ((al_truthy(xtgt) && (!(opts.get("jit-aln") === null)))) {
    return cons("jit", ("--jit-aln is not supported on " + tgt));
  } else if (((!(ncFlag === null)) && (!(mtFlag === null)))) {
    return cons("cli", (mtFlag + " cannot be combined with " + ncFlag));
  } else if (((!al_truthy(xacElfExeTargetP(opts))) && (!(opts.get("bin") === null)))) {
    return cons("compile", ("--out-elf is not supported on " + tgt + " (" + xacObjOnlyHint(opts) + ")"));
  } else if ((al_truthy(wasm) && (!(xacLinkMode(opts) === null)))) {
    return cons(
      "compile",
      ("--" + xacLinkMode(opts) + " is not supported on " + tgt + " (wasm32 has no native link step; the --out-obj <path.wasm> module is the final artifact)")
    );
  } else if ((al_truthy(xtgt) && (!al_truthy(ios)) && (!(opts.get("run") === null)))) {
    return cons(
      "run",
      ("--run is not supported on " + tgt + " (cross-compiled artifact; run it on the target host)")
    );
  } else if (((!(opts.get("android-api") === null)) && (!al_truthy(xacAndroidTargetP(opts))))) {
    return cons(
      "cli",
      ("--android-api is only supported on Android targets (aarch64-linux-android, x86-64-linux-android); got " + tgt)
    );
  } else if (((!(opts.get("emit-modulemap") === null)) && (opts.get("emit-header") === null))) {
    return cons("cli", "--emit-modulemap requires --emit-header <path>");
  } else if ((al_truthy(ios) && (!(opts.get("link-exe") === null)))) {
    return cons(
      "compile",
      ("--link-exe is not supported on " + tgt + " (iOS targets are library-only; use --out-obj or --link-staticlib)")
    );
  } else if ((al_truthy(ios) && (!(opts.get("run") === null)))) {
    return cons("run", ("--run is not supported on " + tgt + " (iOS targets are library-only)"));
  } else if ((al_truthy(xacDarwinTargetP(opts)) &&
    (!(opts.get("run") === null)) &&
    (!al_truthy(xacHostDarwinP())))) {
    return cons("run", "--run on aarch64-apple-darwin is not supported on a non-Darwin host");
  } else if (((!(opts.get("minos") === null)) && (!al_truthy(apple)))) {
    return cons(
      "cli",
      ("--minos is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " + tgt)
    );
  } else if (((!(opts.get("sdk-version") === null)) && (!al_truthy(apple)))) {
    return cons(
      "cli",
      ("--sdk-version is only supported on Apple targets (aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim); got " + tgt)
    );
  } else if (((!(opts.get("out-obj") === null)) && (!(opts.get("bin") === null)))) {
    return cons("cli", "--out-obj cannot be combined with --out-elf/--bin");
  } else if ((xacOutputModeCount(opts) > 1n)) {
    return cons(
      "cli",
      "--out-elf/--bin, --out-obj, --link-exe, --link-shared, and --link-staticlib are mutually exclusive"
    );
  } else if ((al_truthy(opts.get("lib")) && (!(opts.get("bin") === null)))) {
    return cons(
      "cli",
      "--lib cannot be combined with --out-elf (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
    );
  } else if ((al_truthy(opts.get("lib")) && (!(opts.get("link-exe") === null)))) {
    return cons(
      "cli",
      "--lib cannot be combined with --link-exe (use --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>)"
    );
  } else if ((al_truthy(opts.get("lib")) && (!al_truthy(xacObjModeP(opts))))) {
    return cons("cli", "--lib requires --out-obj <path.o>, --link-shared <path>, or --link-staticlib <path>");
  } else if (((!(opts.get("lib-prefix") === null)) && (!al_truthy(xacEffectiveLibP(opts))))) {
    return cons("cli", "--lib-prefix requires --lib (or --link-shared/--link-staticlib, or an iOS target)");
  } else if (((!(opts.get("emit-header") === null)) && (!al_truthy(xacObjModeP(opts))))) {
    return cons("cli", "--emit-header requires --out-obj, --link-exe, --link-shared, or --link-staticlib");
  } else if ((((!(opts.get("link-libs-rev") === null)) || (!(opts.get("link-dirs-rev") === null))) &&
    (opts.get("link-exe") === null) &&
    (opts.get("link-shared") === null))) {
    return cons("cli", "--link-lib and --link-dir require --link-exe or --link-shared");
  } else if (((!(opts.get("run") === null)) &&
    ((!(opts.get("out-obj") === null)) ||
      (!(opts.get("link-shared") === null)) ||
      (!(opts.get("link-staticlib") === null)) ||
      al_truthy(opts.get("lib"))))) {
    return cons("cli", "--run cannot be combined with --out-obj, --lib, --link-shared, or --link-staticlib");
  } else if ((((!(opts.get("xao-cache") === null)) || al_truthy(opts.get("auto-xao"))) &&
    (al_truthy(xacObjModeP(opts)) || (!al_truthy(xacElfExeTargetP(opts)))))) {
    return cons(
      "compile",
      "--xao-cache/--auto-xao only supports Linux ELF builds (not --out-obj, --link-*, or Apple/Android/Windows/wasm32 targets)"
    );
  } else if (((!al_truthy(xacElfExeTargetP(opts))) &&
    (ncFlag === null) &&
    (!al_truthy(xacObjModeP(opts))) &&
    ((!(opts.get("file") === null)) || (!(opts.get("manifest") === null))))) {
    return cons("compile", ("--out-elf is not supported on " + tgt + " (" + xacObjOnlyHint(opts) + ")"));
  } else {
    return null;
  }
}

/** Exported standalone xa_cli entrypoint: handle internal daemon RPC worker, parse/validate args, snapshot streams, and dispatch. */
/** @caps (!io !fs !net !exec !try) */
export function xaCliMain(): bigint {
  const t0 = sysTimeNs();
  const argv = sysArgv();
  const argv0 = al_list_head_or(argv, "");
  const args = ((argv === null) ? null : tail(argv));
  const selfDir = argv0;
  if (al_equal(head(args), "--internal-daemon-rpc")) {
    const ms = xacParseUint(nth(2n, args));
    if (((!(head(tail(args)) === null)) && al_truthy(ms) && (ms >= 1n) && (ms <= 60000n))) {
      return xacUxRpcWorker(head(tail(args)), ms, al_equal(al_list_head_or(tail(tail(tail(args))), null), "pipe"));
    } else {
      return 1n;
    }
  } else if ((args === null)) {
    return xacErr("no arguments given (use --help for usage)");
  } else {
    return xacLetOkWith(e((al_truthy(xacListContainsP(args, "--json")) ? xacEmitJsonErr("cli", e, 1n, t0) : xacErr(e))), (opts00(xacHostDarwinResult(xacParseArgsLoop(args, xacDefaultOpts()))))(_args(xacValidateArgs(opts00.get("args")))), (() => {
      const opts0 = (
        ((opts00.get("a64-lse") === null) && al_equal(xacGetenv("ALIEN_A64_LSE"), "1"))
          ? mapPut(opts00, "a64-lse", true)
          : opts00
      );
      const sourceOutputErr = xacSourceOutputConflictErr(opts0);
      const preErr = (al_truthy(opts0.get("help")) ? null : ((al_truthy(opts0.get("strict-types")) && al_truthy(opts0.get("no-typecheck"))) ? cons("cli", "--strict-types cannot be combined with --no-typecheck") : (al_truthy(sourceOutputErr) ? cons("cli", sourceOutputErr) : ((al_truthy(opts0.get("native")) &&
        (opts0.get("verify") === null) &&
        (opts0.get("verify-native") === null)) ? cons("cli", "--native is only valid with --verify (use --verify --native or --verify-native)") : ((al_truthy(opts0.get("verify-native")) ||
        (al_truthy(opts0.get("verify")) && al_truthy(opts0.get("native")))) ? (() => {
        const ce = xacVerifyNativeConflictErr(opts0);
        if ((ce === null)) {
          return null;
        } else {
          return cons("verify-native", ce);
        }
      })() : ((!(xacStrictTypesConflictErr(opts0) === null)) ? xacStrictTypesConflictErr(opts0) : ((!(xacAcrConflictErr(opts0) === null)) ? xacAcrConflictErr(opts0) : ((!(xacDaemonFlagsConflictErr(opts0) === null)) ? xacDaemonFlagsConflictErr(opts0) : ((!(xacNoTypecheckConflictErr(opts0) === null)) ? xacNoTypecheckConflictErr(opts0) : ((!(xacFmtOnlyOptErr(opts0) === null)) ? cons("cli", xacFmtOnlyOptErr(opts0)) : (al_truthy(opts0.get("fmt")) ? (() => {
        const ce = xacFmtConflictErr(opts0);
        if ((ce === null)) {
          return null;
        } else {
          return cons("fmt", ce);
        }
      })() : (al_truthy(opts0.get("expand-macros")) ? (() => {
        const ce = xacExpandMacrosConflictErr(opts0);
        if ((ce === null)) {
          return null;
        } else {
          return cons("expand-macros", ce);
        }
      })() : ((al_truthy(opts0.get("emit-air")) || al_truthy(opts0.get("emit-air-l"))) ? (() => {
        const ce = xacEmitAirConflictErr(opts0);
        if ((ce === null)) {
          return null;
        } else {
          return cons((al_truthy(opts0.get("emit-air-l")) ? "emit-air-l" : "emit-air"), ce);
        }
      })() : ((!(xacMtConflictErr(opts0) === null)) ? xacMtConflictErr(opts0) : null))))))))))))));
      if ((!(preErr === null))) {
        return xacErrOpts(opts0, head(preErr), tail(preErr), 1n, t0);
      } else {
        const mres = xacMatKeys((
          al_truthy(opts0.get("fmt-in-place"))
            ? ["file-arg", "aln-file-arg", "jit-aln"]
            : ["file", "file-arg", "aln-file-arg", "jit-aln"]
        ), opts0, null);
        if ((head(mres) === null)) {
          const rc = xacErrOpts(opts0, "cli", head(tail(mres)), 1n, t0);
          xacRmTempDir(tail(tail(mres)));
          return rc;
        } else {
          const mp = tail(mres);
          const rc = xacDispatchSt(al_at(mp, 0n), selfDir, t0, al_at(mp, 2n));
          xacRmTempDir(al_at(mp, 1n));
          return rc;
        }
      }
    })());
  }
}

