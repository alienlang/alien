// [Alien pure view (ts) | 531 fns, 0 structs | 6 effectful]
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

/** Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust. */
// macro
export function xarLangCase(lang: unknown, pyExpr: unknown, jsExpr: unknown, rsExpr: unknown): unknown {
  return [sym("let"), [[sym("lang#"), lang]], [sym("if"), [sym("equal"), sym("lang#"), "py"], pyExpr, [sym("if"), [sym("or"), [sym("equal"), sym("lang#"), "js"], [sym("equal"), sym("lang#"), "ts"]], jsExpr, rsExpr]]];
}

/**
 * Discovered pure macro (via alien-fmt --discover-macros)
 * Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
 */
// macro
export function xarStrEq2(x: unknown, a: unknown, b: unknown): unknown {
  return [sym("or"), [sym("equal"), x, a], [sym("equal"), x, b]];
}

/** Flush the pending source span [seg, i) of a byte-slicing scanner onto its reversed output list. */
// macro
export function xarCoreMFlush(s: unknown, seg: unknown, i: unknown, acc: unknown): unknown {
  return [sym("if"), [sym("fx>"), i, seg], [sym("cons"), [sym("sub"), s, seg, i], acc], acc];
}

/** Hygienic multi-substring assertion helper (evaluates hay once). */
// macro
export function xarHasAllIn(h: unknown, ...needles: readonly unknown[]): unknown {
  if ((needles === null)) {
    return [sym("not"), null];
  } else if ((tail(needles) === null)) {
    return [sym("xar-str-contains-p"), h, head(needles)];
  } else {
    return [sym("and"), [sym("xar-str-contains-p"), h, head(needles)], [sym("xar-has-all-in"), h, ...tail(needles)]];
  }
}

/** Evaluate the haystack once and assert that every listed substring appears in it. */
// macro
export function xarHasAll(hay: unknown, ...needles: readonly unknown[]): unknown {
  if ((needles === null)) {
    return [sym("progn"), hay, [sym("not"), null]];
  } else {
    return [sym("let"), [[sym("h#"), hay]], [sym("xar-has-all-in"), sym("h#"), ...needles]];
  }
}

/** Self-test parse-and-report wrapper (single-eval, 0-body safe). */
// macro
export function xarWithParsed(label: unknown, formsVar: unknown, srcExpr: unknown, ...body: readonly unknown[]): unknown {
  const bforms = ((body === null) ? [null] : body);
  return [sym("let"), [[sym("lbl#"), label], [sym("pres#"), [sym("xar-parse-lisp"), srcExpr]]], [sym("if"), [sym("null"), [sym("car"), sym("pres#")]], [sym("xar-st-report"), sym("lbl#"), null, [sym("cdr"), sym("pres#")]], [sym("let"), [[formsVar, [sym("cdr"), sym("pres#")]]], ...bforms]]];
}

/** Write rendered py/js to temp dir, validate with python3/node, unlink, run body. */
// macro
export function xarWithPyJsCheck(td: unknown, stem: unknown, pyOut: unknown, jsOut: unknown, pyOk: unknown, pyErr: unknown, jsOk: unknown, jsErr: unknown, ...body: readonly unknown[]): unknown {
  const bforms = ((body === null) ? [null] : body);
  return [sym("let*"), [[sym("td#"), td], [sym("stem#"), stem], [sym("pyo#"), pyOut], [sym("jso#"), jsOut], [sym("pyp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".py"]]], [sym("jsp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".js"]]]], [sym("progn"), [sym("write-file"), sym("pyp#"), sym("pyo#")], [sym("write-file"), sym("jsp#"), sym("jso#")], [sym("bind"), [pyOk, pyErr], [sym("xar-validate-py"), sym("pyp#")], [sym("bind"), [jsOk, jsErr], [sym("xar-validate-js"), sym("jsp#")], [sym("progn"), [sym("xar-safe-unlink"), sym("pyp#")], [sym("xar-safe-unlink"), sym("jsp#")], ...bforms]]]]];
}

/** Shared type aliases for common renderer containers and pure higher-order callbacks. */
export type XarStrList = readonly string[];

export type XarStrSet = ReadonlyMap<string, boolean>;

export type XarStrMap = ReadonlyMap<string, string>;

export type XarParseRes = [boolean, unknown];

export type XarMapFn<A, B> = ((a0: A) => B);

export type XarPred<A> = ((a0: A) => boolean);

/** Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline. */
/** @caps !io */
export function xarWriteStdout(s: string): unknown {
  if ((al_len(s) === 0n)) {
    return null;
  } else {
    return writeStdout(s);
  }
}

/** Write a diagnostic directly to stderr (fd 2), never falling back to stdout. */
/** @caps !io */
export function xarWriteStderr(s: string): unknown {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return printErr(s);
  }
}

/** Emit a prefixed `alien-render: error:` message to stderr and return CLI exit code 1. */
/** @caps (!io !fs) */
export function xarErr(msg: string): bigint {
  xarWriteStderr(("alien-render: error: " + msg + "\n"));
  return 1n;
}

/**
 * Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
 * growth.
 */
export function xarRevAppend<A>(rxs: readonly A[], tail_2: unknown): unknown {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xarRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety. */
export function xarAppendFast<A>(xs: readonly A[], ys: readonly A[]): readonly A[] {
  return xarRevAppend(reverse(xs), ys);
}

/** Tail-recursively apply a pure transform function to every element of a list. */
export function xarMapListLoop<A, B>(xs: readonly A[], f: XarMapFn<A, B>, acc: readonly B[]): readonly B[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarMapListLoop(tail(xs), f, cons(f(head(xs)), acc));
  }
}

/** Map a pure checked function over a list preserving element order. */
export function xarMapList<A, B>(xs: readonly A[], f: XarMapFn<A, B>): readonly B[] {
  return xarMapListLoop(xs, f, null);
}

/** Check whether a pure predicate holds for every element of a list. */
export function xarAllP<A>(xs: readonly A[], pred: XarPred<A>): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xarAllP(tail(xs), pred);
  } else {
    return null;
  }
}

/** Tail-recursive accumulator keeping only the list elements a pure predicate accepts. */
export function xarFilterLoop<A>(xs: readonly A[], pred: XarPred<A>, acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarFilterLoop(tail(xs), pred, (al_truthy(pred(head(xs))) ? cons(head(xs), acc) : acc));
  } else {
    return reverse(acc);
  }
}

/** Keep the elements of a list a pure predicate accepts, preserving order and tolerating a dotted tail. */
export function xarFilter<A>(xs: readonly A[], pred: XarPred<A>): readonly A[] {
  return xarFilterLoop(xs, pred, null);
}

/**
 * Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
 * encountered.
 */
export function xarProperListLenLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xarProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Return the length of a proper list, or -1 for improper/dotted lists. */
export function xarProperListLen(xs: unknown): unknown {
  return xarProperListLenLoop(xs, 0n);
}

/** Predicate checking that a value is nil or a nil-terminated proper list. */
export function xarProperListP(xs: unknown): unknown {
  return al_bool((xarProperListLen(xs) >= 0n));
}

/** Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp. */
/** @caps !io */
export function xarMsSince(t0: unknown): unknown {
  const dt = (sysTimeNs() - t0);
  if ((dt < 0n)) {
    return 0n;
  } else {
    return al_div(dt, 1000000n);
  }
}

/** Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`). */
export function xarFormatMs(dtNs: unknown): unknown {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (al_str(whole) + "." + al_str(frac));
}

/** Return true if a path exists on disk and is not a directory. */
/** @caps !fs-ro */
export function xarRegularFileP(path: unknown): unknown {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(al_truthy(nth(3n, st))))));
}

/** Unlink a temporary file only if the path is non-nil and refers to an existing regular file. */
/** @caps !fs */
export function xarSafeUnlink(path: unknown): unknown {
  if (((!(path === null)) && al_truthy(xarRegularFileP(path)))) {
    return sysUnlink(path);
  } else {
    return null;
  }
}

/** Join a directory prefix and child path with `/`, avoiding duplicate slashes. */
export function xarPathJoin(dir: string, name: string): string {
  if ((al_len(dir) === 0n)) {
    return name;
  } else if ((al_at(dir, al_wrap((al_len(dir) - 1n))) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`. */
export function xarCountLinesLoop(s: string, i: bigint, n: bigint, acc: bigint): bigint {
  const hit = bytesFindByte(s, i, 10n);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xarCountLinesLoop(s, al_wrap((hit + 1n)), n, al_wrap((acc + 1n)));
  }
}

/** Count logical lines in a rendered source string, counting a final unterminated line as one. */
export function xarCountLines(s: string): bigint {
  const n = al_len(s);
  if ((n === 0n)) {
    return 0n;
  } else {
    const nls = xarCountLinesLoop(s, 0n, n, 0n);
    if ((al_at(s, al_wrap((n - 1n))) === 10n)) {
      return nls;
    } else {
      return al_wrap((nls + 1n));
    }
  }
}

/** Return true if a haystack byte string contains the given substring. */
export function xarStrContainsP(hay: string, needle: string): boolean {
  if ((al_len(needle) === 0n)) {
    return true;
  } else {
    return al_bool((stringFind(hay, needle, 0n) >= 0n));
  }
}

/** Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache. */
export function xarSpacesLoop(n: bigint, acc: XarStrList): string {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 8n)) {
    return xarSpacesLoop(al_wrap((n - 8n)), cons("        ", acc));
  } else {
    return xarSpacesLoop(al_wrap((n - 1n)), cons(" ", acc));
  }
}

/** Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6. */
export function xarIndent(lvl: bigint): string {
  switch (lvl) {
    case 0n:
    {
      return "";
    }
    case 1n:
    {
      return "    ";
    }
    case 2n:
    {
      return "        ";
    }
    case 3n:
    {
      return "            ";
    }
    case 4n:
    {
      return "                ";
    }
    case 5n:
    {
      return "                    ";
    }
    case 6n:
    {
      return "                        ";
    }
    default:
    {
      return xarSpacesLoop(al_wrap((lvl * 4n)), null);
    }
  }
}

/** Return 2-space indentation for JS/TS output, fast-pathing nesting depths 0..6. */
export function xarIndent2(lvl: bigint): string {
  switch (lvl) {
    case 0n:
    {
      return "";
    }
    case 1n:
    {
      return "  ";
    }
    case 2n:
    {
      return "    ";
    }
    case 3n:
    {
      return "      ";
    }
    case 4n:
    {
      return "        ";
    }
    case 5n:
    {
      return "          ";
    }
    case 6n:
    {
      return "            ";
    }
    default:
    {
      return xarSpacesLoop(al_wrap((lvl * 2n)), null);
    }
  }
}

/** Select 2-space indentation for JS/TS and 4-space indentation for Python/Rust. */
export function xarLangIndent(lang: string, lvl: bigint): string {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarIndent2(lvl);
  } else {
    return xarIndent(lvl);
  }
}

/** Return one indentation step string for any supported human target language. */
export function xarLangUnit(lang: string): string {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return "  ";
  } else if (al_equal(lang, "go")) {
    return "\t";
  } else {
    return "    ";
  }
}

/** Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline. */
export function xarIndentContLoop(s: string, i: bigint, n: bigint, pad: string, seg: bigint, acc: XarStrList): string {
  const pos = stringFind(s, "\n", i);
  if ((pos < 0n)) {
    return bytesConcat(reverse(xarCoreMFlush(s, seg, n, acc)));
  } else {
    const nxt = al_wrap((pos + 1n));
    if (((nxt >= n) || (al_at(s, nxt) === 10n))) {
      return xarIndentContLoop(s, nxt, n, pad, nxt, cons(al_sub(s, seg, nxt), acc));
    } else {
      return xarIndentContLoop(s, nxt, n, pad, nxt, cons(pad, cons(al_sub(s, seg, nxt), acc)));
    }
  }
}

/** Align continuation lines (lines 2..N) of a multi-line expression string S to indent prefix PAD. */
export function xarIndentCont(s: string, pad: string): string {
  if (((al_len(pad) === 0n) || (stringFind(s, "\n", 0n) < 0n))) {
    return s;
  } else {
    return xarIndentContLoop(s, 0n, al_len(s), pad, 0n, null);
  }
}

/** Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line. */
export function xarListNeedsWrapP(items: XarStrList, total: bigint, limit: bigint): boolean {
  if ((items === null)) {
    return al_bool((total > limit));
  } else {
    const it = head(items);
    if ((stringFind(it, "\n", 0n) >= 0n)) {
      return true;
    } else {
      const nextTot = al_wrap((total + al_wrap((al_len(it) + ((tail(items) === null) ? 0n : 2n)))));
      if ((nextTot > limit)) {
        return true;
      } else {
        return xarListNeedsWrapP(tail(items), nextTot, limit);
      }
    }
  }
}

/** Render wrapped delimited items one per indented line, optionally omitting the trailing comma on the last item. */
export function xarFmtDelimItemsLoop(items: XarStrList, unit: string, trail: boolean, acc: XarStrList): string {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = xarIndentCont(head(items), unit);
    const rem = tail(items);
    const endS = (((!(rem === null)) || al_truthy(trail)) ? ",\n" : "\n");
    return xarFmtDelimItemsLoop(rem, unit, trail, cons((unit + it + endS), acc));
  }
}

/** Format OPEN + ITEMS + CLOSE inline when short and single-line, or wrapped across indented lines when long. */
export function xarFmtDelim(open: string, close: string, items: XarStrList, unit: string, trail: boolean, limit: bigint): string {
  if ((items === null)) {
    return (open + close);
  } else if (((tail(items) === null) && (stringFind(head(items), "\n", 0n) < 0n))) {
    return (open + head(items) + close);
  } else if (al_truthy(xarListNeedsWrapP(items, al_wrap((al_len(open) + al_len(close))), limit))) {
    return (open + "\n" + xarFmtDelimItemsLoop(items, unit, trail, null) + close);
  } else {
    return (open + stringJoin(items, ", ") + close);
  }
}

/** Render wrapped binary-operator operands with trailing OP and no newline before `)` so Go ASI, JS/TS, Rust, Python, and Erlang all parse cleanly. */
export function xarFmtBinChainLoop(parts: XarStrList, op: string, unit: string, first: boolean, acc: XarStrList): string {
  if ((parts === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = xarIndentCont(head(parts), unit);
    const rem = tail(parts);
    const pfx = (al_truthy(first) ? "(" : unit);
    const endS = ((rem === null) ? ")" : (" " + op + "\n"));
    return xarFmtBinChainLoop(rem, op, unit, null, cons((pfx + it + endS), acc));
  }
}

/** Format an n-ary logical operator chain inline when short, or wrapped inside parens with trailing operators when long. */
export function xarFmtBinChain(parts: XarStrList, op: string, unit: string, limit: bigint): string {
  const sep = (" " + op + " ");
  const np = xarProperListLen(parts);
  const gaps = ((np > 1n) ? al_wrap((np - 1n)) : 0n);
  if ((!(al_truthy(xarListNeedsWrapP(parts, al_wrap((2n + al_wrap((al_len(op) * gaps)))), limit))))) {
    return ("(" + stringJoin(parts, sep) + ")");
  } else {
    return xarFmtBinChainLoop(parts, op, unit, true, null);
  }
}

/** Scan string S for any newline occurring at delimiter depth 0 outside quoted string literals. */
export function xarHasDepth0NlLoop(s: string, i: bigint, n: bigint, depth: bigint, inStr: bigint, esc: boolean): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const cc = al_at(s, i);
    if ((!(inStr === 0n))) {
      if (al_truthy(esc)) {
        return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, inStr, null);
      } else if ((cc === 92n)) {
        return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, inStr, true);
      } else if ((cc === inStr)) {
        return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, 0n, null);
      } else {
        return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, inStr, null);
      }
    } else if (((cc === 34n) || (cc === 39n))) {
      return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, cc, null);
    } else if (((cc === 40n) || (cc === 91n) || (cc === 123n))) {
      return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 0n, null);
    } else if (((cc === 41n) || (cc === 93n) || (cc === 125n))) {
      return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, ((depth > 0n) ? al_wrap((depth - 1n)) : 0n), 0n, null);
    } else if (((cc === 10n) && (depth === 0n))) {
      return true;
    } else {
      return xarHasDepth0NlLoop(s, al_wrap((i + 1n)), n, depth, 0n, null);
    }
  }
}

/** Parenthesize a multi-line Python condition whenever a newline occurs at delimiter depth 0 so `if`/`elif`/`case` headers stay syntax-valid. */
export function xarWrapPyCond(c: string): string {
  if ((stringFind(c, "\n", 0n) < 0n)) {
    return c;
  } else if (al_truthy(xarHasDepth0NlLoop(c, 0n, al_len(c), 0n, 0n, null))) {
    return ("(\n    " + xarIndentCont(c, "    ") + "\n)");
  } else {
    return c;
  }
}

/** Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte. */
export function xarHexNibble(v: bigint): string {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals. */
export function xarEscapeCtrl(cc: bigint): string {
  switch (cc) {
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
    case 34n:
    {
      return "\\\"";
    }
    case 92n:
    {
      return "\\\\";
    }
    default:
    {
      return ("\\x" + xarHexNibble(((cc >> 4n) & 15n)) + xarHexNibble((cc & 15n)));
    }
  }
}

/** Tail-recursively slice and escape a byte string into a double-quoted host string literal. */
export function xarEscapeStrLoop(s: string, i: bigint, n: bigint, seg: bigint, acc: XarStrList): string {
  if ((i >= n)) {
    const acc2 = xarCoreMFlush(s, seg, i, acc);
    return bytesConcat(cons("\"", reverse(cons("\"", acc2))));
  } else {
    const cc = al_at(s, i);
    if (((cc === 34n) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xarEscapeCtrl(cc), acc2));
    } else {
      return xarEscapeStrLoop(s, al_wrap((i + 1n)), n, seg, acc);
    }
  }
}

/**
 * Render an Alien string as a double-quoted literal with standard escapes for quotes, backslashes,
 * and control bytes.
 */
export function xarEscapeStr(s: string): string {
  return xarEscapeStrLoop(s, 0n, al_len(s), 0n, null);
}

/**
 * ---- non-UTF-8 string bytes -------------------------------------------------------------------------------------
 * Alien strings are byte strings. Python/JS/TS/Rust source must be valid UTF-8, so every byte of the rendered text that
 * is not part of a well-formed UTF-8 sequence is written as an escape: Python/JS/TS use the surrogateescape convention
 * the views' al_* helpers already assume (byte 0xB -> U+DC<B>, `\udcXX`); Rust (str literals cannot hold raw bytes)
 * uses U+FFFD (`\u{FFFD}`), a documented lossy view. Well-formed sequences pass through untouched.
 * Verify that a byte at the given index is in bounds and within an inclusive UTF-8 byte range.
 */
export function xarContP(s: unknown, i: unknown, n: unknown, lo: unknown, hi: unknown): unknown {
  return (al_bool((i < n)) && (al_bool((al_at(s, i) >= lo)) && al_bool((al_at(s, i) <= hi))));
}

/**
 * Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
 * ill-formed/surrogate/overlong bytes.
 */
export function xarUtf8SeqLen(s: unknown, i: unknown, n: unknown): unknown {
  const c = al_at(s, i);
  if ((c < 128n)) {
    return 1n;
  } else if (((c >= 194n) && (c <= 223n))) {
    if (al_truthy(xarContP(s, al_wrap((i + 1n)), n, 128n, 191n))) {
      return 2n;
    } else {
      return 0n;
    }
  } else if ((c === 224n)) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 160n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 237n)) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 128n, 159n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if (((c >= 225n) && (c <= 239n))) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 240n)) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 144n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if (((c >= 241n) && (c <= 243n))) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if ((c === 244n)) {
    if ((al_truthy(xarContP(s, al_wrap((i + 1n)), n, 128n, 143n)) &&
      al_truthy(xarContP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xarContP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Format an isolated non-UTF-8 byte as `\udcXX` surrogateescape (Py/JS/TS) or `\u{FFFD}` (Rust). */
export function xarBadByteEsc(c: unknown, lang: unknown): unknown {
  if (al_equal(lang, "rust")) {
    return "\\u{FFFD}";
  } else {
    return ("\\udc" + xarHexNibble(((c >> 4n) & 15n)) + xarHexNibble((c & 15n)));
  }
}

/** SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals. */
export function xarAsciiScan4(s: unknown, i: unknown, lim: unknown): unknown {
  if ((i > lim)) {
    return i;
  } else if (((bytesU32At(s, i) & 2155905152n) === 0n)) {
    return xarAsciiScan4(s, al_wrap((i + 4n)), lim);
  } else {
    return i;
  }
}

/** Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan. */
export function xarFindNonAscii(s: unknown, i: unknown, n: unknown): unknown {
  const i0 = xarAsciiScan4(s, i, al_wrap((n - 4n)));
  return xarFindNonAsciiTail(s, i0, n);
}

/** Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes. */
export function xarFindNonAsciiTail(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) >= 128n)) {
    return i;
  } else {
    return xarFindNonAsciiTail(s, al_wrap((i + 1n)), n);
  }
}

/** Find the next NUL once per span; n is the sentinel when no more remain. */
// local
function xarFindNul(s: string, i: bigint, n: bigint): bigint {
  const p = bytesFindByte(s, i, 0n);
  if ((p < 0n)) {
    return n;
  } else {
    return p;
  }
}

/** Preserve valid UTF-8, escaping malformed bytes and replacing raw NULs without rescanning the suffix. */
// local
function xarFixBytesLoop(s: string, i: bigint, n: bigint, seg: bigint, nul: bigint, lang: string, acc: XarStrList): string {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(xarCoreMFlush(s, seg, n, acc)));
    }
  } else {
    const c = al_at(s, i);
    if ((c === 0n)) {
      const next = al_wrap((i + 1n));
      return xarFixBytesLoop(s, next, n, next, xarFindNul(s, next, n), lang, cons("?", xarCoreMFlush(s, seg, i, acc)));
    } else if ((c < 128n)) {
      return xarFixBytesLoop(s, xarFindNonAscii(s, al_wrap((i + 1n)), nul), n, seg, nul, lang, acc);
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarFixBytesLoop(s, al_wrap((i + k)), n, seg, nul, lang, acc);
      } else {
        return xarFixBytesLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), nul, lang, cons(xarBadByteEsc(c, lang), xarCoreMFlush(s, seg, i, acc)));
      }
    }
  }
}

/**
 * Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence and
 * zero raw NUL bytes remain.
 */
export function xarFixBytes(s: string, lang: string): string {
  const n = al_len(s);
  const nul = xarFindNul(s, 0n, n);
  const p = xarFindNonAscii(s, 0n, nul);
  if ((p >= n)) {
    return s;
  } else {
    return xarFixBytesLoop(s, p, n, 0n, nul, lang, null);
  }
}

/** Tail-recursively populate a unique map-backed membership set from a list of keys. */
/** @unique m: (!map a bool), -> (!map a bool) */
export function xarListToSetLoop<A>(xs: readonly A[], m: ReadonlyMap<A, boolean>): ReadonlyMap<A, boolean> {
  if ((xs === null)) {
    return m;
  } else {
    return xarListToSetLoop(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Convert a list of keys into an O(1)-lookup map set. */
export function xarListToSet<A>(xs: readonly A[]): ReadonlyMap<A, boolean> {
  return xarListToSetLoop(xs, new Map());
}

/** Tail-recursively copy vector elements from back to front into a cons list. */
export function xarVecToListLoop<A>(v: readonly A[], i: bigint, acc: readonly A[]): readonly A[] {
  if ((i < 0n)) {
    return acc;
  } else {
    return xarVecToListLoop(v, al_wrap((i - 1n)), cons(al_at(v, i), acc));
  }
}

/** Convert a vector into a proper list preserving element order. */
export function xarVecToList<A>(v: readonly A[]): readonly A[] {
  return xarVecToListLoop(v, al_wrap((al_len(v) - 1n)), null);
}

/** Detect the 3-byte UTF-8 U+2028/U+2029 line/paragraph separators (E2 80 A8/A9) that start at byte I. */
// local
function xarCoreMLsPsP(s: unknown, i: unknown, n: unknown, cc: unknown): boolean {
  return (
    al_bool((cc === 226n)) &&
    (
      al_bool((al_wrap((i + 2n)) < n)) &&
      (
        al_bool((al_at(s, al_wrap((i + 1n))) === 128n)) &&
        (
          al_bool((al_at(s, al_wrap((i + 2n))) === 168n)) ||
          al_bool((al_at(s, al_wrap((i + 2n))) === 169n))
        )
      )
    )
  );
}

/**
 * Collapse whitespace (including UTF-8 U+2028/U+2029), replace NUL and ill-formed UTF-8 bytes, and
 * truncate to 120 bytes for `--annotate` comments.
 */
export function xarCompactStrLoop(s: unknown, i: unknown, n: unknown, seg: unknown, acc: unknown, lastWs: unknown): unknown {
  if (((i >= n) || (i >= 120n))) {
    const acc2 = xarCoreMFlush(s, seg, i, acc);
    const out = (((acc === null) && (seg === 0n) && (i >= n)) ? s : bytesConcat(reverse(acc2)));
    if ((i < n)) {
      return (out + "...");
    } else {
      return out;
    }
  } else {
    const cc = al_at(s, i);
    if ((cc === 0n)) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarCompactStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("?", acc2), null);
    } else if (al_truthy(xarCoreMLsPsP(s, i, n, cc))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarCompactStrLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), (al_truthy(lastWs) ? acc2 : cons(" ", acc2)), true);
    } else if (((cc === 10n) || (cc === 13n) || (cc === 9n) || (cc === 32n))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarCompactStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), (al_truthy(lastWs) ? acc2 : cons(" ", acc2)), true);
    } else if ((cc >= 128n)) {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarCompactStrLoop(s, al_wrap((i + k)), n, seg, acc, null);
      } else {
        const acc2 = xarCoreMFlush(s, seg, i, acc);
        return xarCompactStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("?", acc2), null);
      }
    } else {
      return xarCompactStrLoop(s, al_wrap((i + 1n)), n, seg, acc, null);
    }
  }
}

/**
 * Strip line breaks (including U+2028/U+2029), NUL bytes, and ill-formed UTF-8 bytes, and break `* /`
 * inside block comments so rendered comments stay syntactically safe across all targets.
 */
export function xarSanitizeCommentLoop(s: unknown, i: unknown, n: unknown, seg: unknown, isBlock: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(xarCoreMFlush(s, seg, i, acc)));
    }
  } else {
    const cc = al_at(s, i);
    if ((cc === 0n)) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons("?", acc2));
    } else if (((cc === 10n) || (cc === 13n))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons(" ", acc2));
    } else if (al_truthy(xarCoreMLsPsP(s, i, n, cc))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), isBlock, cons(" ", acc2));
    } else if ((al_truthy(isBlock) &&
      (cc === 42n) &&
      (al_wrap((i + 1n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 47n))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), isBlock, cons("* /", acc2));
    } else if ((cc >= 128n)) {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarSanitizeCommentLoop(s, al_wrap((i + k)), n, seg, isBlock, acc);
      } else {
        const acc2 = xarCoreMFlush(s, seg, i, acc);
        return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons("?", acc2));
      }
    } else {
      return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, seg, isBlock, acc);
    }
  }
}

/** Make arbitrary text safe to embed inside a single-line or block comment in any target language. */
export function xarSanitizeComment(s: unknown, isBlock: unknown): unknown {
  return xarSanitizeCommentLoop(s, 0n, al_len(s), 0n, isBlock, null);
}

/**
 * Format a single-line source annotation comment showing the original Alien S-expression for
 * `--annotate`.
 */
export function xarAnnotateLine(form: unknown, lang: unknown): unknown {
  if (al_truthy(xarT11SynthDefP(form))) {
    return "";
  } else {
    const pfx = (al_equal(lang, "py") ? "# Alien: " : (al_equal(lang, "erl") ? "% Alien: " : (al_equal(lang, "compact") ? "; Alien: " : "// Alien: ")));
    const raw = formatSexp(xarT11SrcView(form));
    const cmp = xarCompactStrLoop(raw, 0n, al_len(raw), 0n, null, null);
    return (pfx + cmp + "\n");
  }
}

/**
 * True for a shared default function the Wave-T11 desugaring synthesized (a `def-` whose name has the
 * `-default-` stem), which `--annotate` must never present as user source.
 */
export function xarT11SynthDefP(form: unknown): boolean {
  return (
    pairp(form)
      ? (
        symbolp(head(form))
          ? (
            al_equal(al_str(head(form)), "def-")
              ? (
                pairp(tail(form))
                  ? (() => {
                    const h = head(tail(form));
                    return al_bool((stringFind(stringDowncase(al_str((pairp(h) ? head(h) : h))), "-default-", 0n) >= 0n));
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

/**
 * Source view of a prepared form for `--annotate`: drop internal markers and synthesized default
 * stubs, and spell checked numeric helper calls back as the arithmetic they stand for.
 */
export function xarT11SrcView(form: unknown): unknown {
  if ((!pairp(form))) {
    return form;
  } else if ((al_truthy(xarImplFormP(form)) && (!(xarImplDefaultStubLows(form) === null)))) {
    return xarT11SrcViewList(xarFilter(form, ((d) => {
      return al_bool((!(al_truthy(xarT11MarkerP(d)) ||
        (pairp(d) && al_truthy(xarNpDefP(d)) && al_truthy(xarImplMemberStubP(form, d))))));
    })), null);
  } else if ((symbolp(head(form)) && al_truthy(xarT11HelperOp(al_str(head(form)))))) {
    const op = xarT11HelperOp(al_str(head(form)));
    const args = xarT11SrcViewList(tail(form), null);
    if (al_equal(op, "from")) {
      return head(args);
    } else if ((pairp(args) &&
      pairp(head(args)) &&
      symbolp(head(head(args))) &&
      al_equal(al_str(head(head(args))), op) &&
      al_truthy(xarStrInListP(op, ["+", "-", "*"])))) {
      return cons(head(head(args)), xarAppendFast(tail(head(args)), tail(args)));
    } else {
      return cons(stringToSymbol(op), args);
    }
  } else {
    return xarT11SrcViewList(xarFilter(form, ((d) => {
      return al_bool((!al_truthy(xarT11MarkerP(d))));
    })), null);
  }
}

/** Map `xar-t11-src-view` over a proper list. */
// local
function xarT11SrcViewList(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return xarRevAppend(acc, xs);
  } else {
    return xarT11SrcViewList(tail(xs), cons(xarT11SrcView(head(xs)), acc));
  }
}

/** Source operator of a checked numeric helper name (`al-int-add` -> `+`), or `nil`. */
// local
function xarT11HelperOp(nm: string): unknown {
  if (al_truthy(xarStrEq2(nm, "al-int-add", "al-num-add"))) {
    return "+";
  } else if (al_truthy(xarStrEq2(nm, "al-int-sub", "al-num-sub"))) {
    return "-";
  } else if (al_truthy(xarStrEq2(nm, "al-int-mul", "al-num-mul"))) {
    return "*";
  } else if (al_equal(nm, "al-num-from")) {
    return "from";
  } else if (al_equal(nm, "al-num-lt")) {
    return "<";
  } else if (al_equal(nm, "al-num-gt")) {
    return ">";
  } else if (al_equal(nm, "al-num-le")) {
    return "<=";
  } else if (al_equal(nm, "al-num-ge")) {
    return ">=";
  } else {
    return null;
  }
}

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
export function xarSkipShebang(s: unknown, n: unknown): unknown {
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

/** Advance past ASCII whitespace and `;`-to-newline comments during raw-source scanning. */
export function xarSkipWs(s: unknown, idx: unknown, n: unknown): unknown {
  const p = bytesSkipWs(s, idx);
  if ((p >= n)) {
    return n;
  } else if ((al_at(s, p) === 59n)) {
    const nl = bytesFindByte(s, al_wrap((p + 1n)), 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return xarSkipWs(s, al_wrap((nl + 1n)), n);
    }
  } else {
    return p;
  }
}

/**
 * Locate the first backslash before a closing quote, or return -1 when the string needs no
 * unescaping.
 */
export function xarFindBsBefore(s: unknown, idx: unknown, end: unknown): unknown {
  if ((idx >= end)) {
    return -1n;
  } else if ((al_at(s, idx) === 92n)) {
    return idx;
  } else {
    return xarFindBsBefore(s, al_wrap((idx + 1n)), end);
  }
}

/**
 * |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
 * unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
 */
export function xarBarEnd(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 92n)) {
      return xarBarEnd(s, al_wrap((i + 2n)), n);
    } else if ((c === 124n)) {
      return al_wrap((i + 1n));
    } else {
      return xarBarEnd(s, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Return the end offset of an atom token, matching `|...|` escaped symbols identically to the
 * compiler reader.
 */
export function xarAtomEnd(s: unknown, i: unknown, n: unknown, from: unknown): unknown {
  if ((al_at(s, i) === 124n)) {
    return xarBarEnd(s, al_wrap((i + 1n)), n);
  } else {
    return bytesScanAtom(s, from);
  }
}

/** Skip a balanced S-expression body (starting with `depth >= 1` inside `(`) using native scanners. */
// local
function xarFastSkipSexpr(src: string, idx: bigint, n: bigint, depth: bigint): bigint {
  const p = bytesSkipWs(src, idx);
  if ((p >= n)) {
    return n;
  } else {
    const cc = al_at(src, p);
    if ((cc === 41n)) {
      if ((depth <= 1n)) {
        return al_wrap((p + 1n));
      } else {
        return xarFastSkipSexpr(src, al_wrap((p + 1n)), n, al_wrap((depth - 1n)));
      }
    } else if ((cc === 40n)) {
      return xarFastSkipSexpr(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)));
    } else if ((cc === 59n)) {
      const nl = bytesFindByte(src, al_wrap((p + 1n)), 10n);
      if ((nl < 0n)) {
        return n;
      } else {
        return xarFastSkipSexpr(src, al_wrap((nl + 1n)), n, depth);
      }
    } else if ((cc === 34n)) {
      return xarFastSkipSexpr(src, xarCsSkipStr(src, al_wrap((p + 1n)), n), n, depth);
    } else if ((cc === 124n)) {
      return xarFastSkipSexpr(src, xarBarEnd(src, al_wrap((p + 1n)), n), n, depth);
    } else if (((cc === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      return xarFastSkipSexpr(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)));
    } else if (((cc === 39n) || (cc === 96n))) {
      return xarFastSkipSexpr(src, al_wrap((p + 1n)), n, depth);
    } else if ((cc === 44n)) {
      const step = (((al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      return xarFastSkipSexpr(src, al_wrap((p + step)), n, depth);
    } else {
      const end = bytesScanAtom(src, al_wrap((p + 1n)));
      return xarFastSkipSexpr(src, ((end <= p) ? al_wrap((p + 1n)) : end), n, depth);
    }
  }
}

/**
 * Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
 * vector literals: #(a b) is carried as (__xa_vec_lit a b).
 * Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
 * `(__xa_vec_lit ...)` forms.
 */
export function xarVlList(x: unknown, acc: unknown): unknown {
  if (pairp(x)) {
    return xarVlList(tail(x), cons(xarVl(head(x)), acc));
  } else {
    return xarRevAppend(acc, xarVl(x));
  }
}

/** Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation. */
export function xarVlVec(v: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return cons(sym("__xa_vec_lit"), acc);
  } else {
    return xarVlVec(v, al_wrap((i - 1n)), cons(xarVl(al_at(v, i)), acc));
  }
}

/**
 * Recursively adapt `parse-lisp` output by converting vector literals into `(__xa_vec_lit ...)` AST
 * nodes.
 */
export function xarVl(x: unknown): unknown {
  if (pairp(x)) {
    return xarVlList(x, null);
  } else if (vecp(x)) {
    return xarVlVec(x, al_wrap((al_len(x) - 1n)), null);
  } else {
    return x;
  }
}

/** the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording) */
export function xarLcFirst(msg: unknown): unknown {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Zero-allocation check: does parsed AST contain any vector literal #( ... )? */
export function xarHasVecLoop(x: unknown): unknown {
  if (pairp(x)) {
    const a = head(x);
    if ((vecp(a) || (pairp(a) && al_truthy(xarHasVecLoop(a))))) {
      return true;
    } else {
      return xarHasVecLoop(tail(x));
    }
  } else if (vecp(x)) {
    return true;
  } else {
    return null;
  }
}

/**
 * Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
 * lower-casing error text.
 */
export function xarParseLisp(src: string): XarParseRes {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    const ast = al_at(r, 1n);
    return cons(
      true,
      (((stringFind(src, "#(", 0n) < 0n) || (!al_truthy(xarHasVecLoop(ast)))) ? ast : xarVl(ast))
    );
  } else {
    return cons(null, xarLcFirst(al_at(r, 1n)));
  }
}

/**
 * Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
 * as bare identifiers.
 */
export function xarKwPy(): ReadonlyMap<unknown, unknown> {
  return xarListToSet([
    "False",
    "None",
    "True",
    "and",
    "as",
    "assert",
    "async",
    "await",
    "break",
    "class",
    "continue",
    "def",
    "del",
    "elif",
    "else",
    "except",
    "finally",
    "for",
    "from",
    "global",
    "if",
    "import",
    "in",
    "is",
    "lambda",
    "nonlocal",
    "not",
    "or",
    "pass",
    "raise",
    "return",
    "try",
    "while",
    "with",
    "yield",
    "match",
    "case",
    "type"
  ]);
}

/** Reserved JavaScript/TypeScript keywords and strict-mode forbidden identifiers. */
export function xarKwJs(): ReadonlyMap<unknown, unknown> {
  return xarListToSet([
    "var",
    "let",
    "const",
    "function",
    "return",
    "class",
    "new",
    "delete",
    "in",
    "of",
    "default",
    "switch",
    "case",
    "break",
    "continue",
    "try",
    "catch",
    "finally",
    "throw",
    "typeof",
    "void",
    "this",
    "super",
    "import",
    "export",
    "null",
    "true",
    "false",
    "do",
    "while",
    "for",
    "if",
    "else",
    "with",
    "yield",
    "await",
    "async",
    "enum",
    "interface",
    "package",
    "private",
    "protected",
    "public",
    "static",
    "implements",
    "debugger",
    "arguments",
    "eval",
    "extends",
    "instanceof"
  ]);
}

/** Reserved Rust keywords (including strict and reserved-for-future keywords). */
export function xarKwRust(): ReadonlyMap<unknown, unknown> {
  return xarListToSet([
    "fn",
    "let",
    "mut",
    "match",
    "if",
    "else",
    "loop",
    "while",
    "for",
    "in",
    "return",
    "struct",
    "enum",
    "impl",
    "trait",
    "pub",
    "use",
    "mod",
    "type",
    "const",
    "static",
    "ref",
    "move",
    "self",
    "Self",
    "super",
    "crate",
    "where",
    "as",
    "break",
    "continue",
    "true",
    "false",
    "async",
    "await",
    "dyn",
    "box",
    "extern",
    "unsafe",
    "abstract",
    "become",
    "do",
    "final",
    "macro",
    "override",
    "priv",
    "try",
    "typeof",
    "unsized",
    "virtual",
    "yield"
  ]);
}

/** Return the reserved-keyword map for the selected target language. */
export function xarKwMap(lang: string): ReadonlyMap<unknown, unknown> {
  if (al_equal(lang, "py")) {
    return xarKwPy();
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarKwJs();
  } else {
    return xarKwRust();
  }
}

/** Test whether an ASCII byte is alphanumeric or an underscore. */
export function xarIsAlnumOrUnder(cc: unknown): unknown {
  return (
    (al_bool((cc >= 97n)) && al_bool((cc <= 122n))) ||
    (
      (al_bool((cc >= 65n)) && al_bool((cc <= 90n))) ||
      ((al_bool((cc >= 48n)) && al_bool((cc <= 57n))) || al_bool((cc === 95n)))
    )
  );
}

/** Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged. */
export function xarCapCc(cc: unknown): unknown {
  if (((cc >= 97n) && (cc <= 122n))) {
    return bytesByte(al_wrap((cc - 32n)));
  } else {
    return bytesByte(cc);
  }
}

/** Return true for targets that use camelCase identifier sanitization (JS and TS). */
export function xarIsCamel(lang: unknown): unknown {
  return xarStrEq2(lang, "js", "ts");
}

/**
 * Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
 * camelCase identifier tokens.
 */
export function xarSanSpecial(cc: unknown, camel: unknown, hasOut: unknown): unknown {
  switch (cc) {
    case 63n:
    {
      if (al_truthy(camel)) {
        return "P";
      } else {
        return "_p";
      }
    }
    case 33n:
    {
      if (al_truthy(camel)) {
        return "Bang";
      } else {
        return "_bang";
      }
    }
    case 43n:
    {
      if (al_truthy(camel)) {
        return "Plus";
      } else {
        return "_plus_";
      }
    }
    case 42n:
    {
      if (al_truthy(camel)) {
        return "Star";
      } else {
        return "_star_";
      }
    }
    case 47n:
    {
      if (al_truthy(camel)) {
        return "Div";
      } else {
        return "_div_";
      }
    }
    case 60n:
    {
      if (al_truthy(camel)) {
        return "Lt";
      } else {
        return "_lt_";
      }
    }
    case 62n:
    {
      if (al_truthy(camel)) {
        return "Gt";
      } else {
        return "_gt_";
      }
    }
    case 61n:
    {
      if (al_truthy(camel)) {
        return "Eq";
      } else {
        return "_eq_";
      }
    }
    case 46n:
    {
      if (al_truthy(camel)) {
        return "Dot";
      } else {
        return "_dot_";
      }
    }
    case 58n:
    {
      return "_";
    }
    default:
    {
      if (al_truthy(hasOut)) {
        return "_";
      } else {
        return "_";
      }
    }
  }
}

/**
 * Tail-recursively sanitize an Alien symbol into a valid snake_case or camelCase identifier, turning
 * `->` into `to`/`_to_`.
 */
export function xarSanLoop(s: unknown, i: unknown, n: unknown, seg: unknown, camel: unknown, capNext: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(xarCoreMFlush(s, seg, i, acc)));
    }
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      const tok = (al_truthy(camel) ? ((acc2 === null) ? "to" : "To") : "_to_");
      return xarSanLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), camel, camel, cons(tok, acc2));
    } else if ((cc === 45n)) {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      if (al_truthy(camel)) {
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, al_bool((!(acc2 === null))), ((acc2 === null) ? cons("_", acc2) : acc2));
      } else {
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons("_", acc2));
      }
    } else if (al_truthy(xarIsAlnumOrUnder(cc))) {
      if ((al_truthy(capNext) && (cc >= 97n) && (cc <= 122n))) {
        const acc2 = xarCoreMFlush(s, seg, i, acc);
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons(xarCapCc(cc), acc2));
      } else {
        return xarSanLoop(s, al_wrap((i + 1n)), n, seg, camel, null, acc);
      }
    } else {
      const acc2 = xarCoreMFlush(s, seg, i, acc);
      const tok = xarSanSpecial(cc, camel, al_bool((!(acc2 === null))));
      return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons(tok, acc2));
    }
  }
}

/**
 * Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
 * a target keyword.
 */
export function xarFixIdentHead(s: unknown, kw: unknown): unknown {
  const s1 = ((al_len(s) === 0n) ? "_" : s);
  const c0 = al_at(s1, 0n);
  const s2 = (((c0 >= 48n) && (c0 <= 57n)) ? ("_" + s1) : s1);
  if (kw.has(s2)) {
    return (s2 + "_");
  } else {
    return s2;
  }
}

/** Find the byte index of the last `/` in a symbol name, or -1 if none exists. */
export function xarLastSlashLoop(s: unknown, i: unknown, n: unknown, last: unknown): unknown {
  if ((i >= n)) {
    return last;
  } else {
    return xarLastSlashLoop(s, al_wrap((i + 1n)), n, ((al_at(s, i) === 47n) ? i : last));
  }
}

/**
 * Return the `mod/member` split index of a symbol name (its last `/`), or -1 for slash-free names and
 * the division operators `/`, `fx/` and `f64/`.
 */
// local
function xarCoreMSymSlash(raw: unknown, n: unknown): unknown {
  if ((al_equal(raw, "/") ||
    al_equal(raw, "fx/") ||
    al_equal(raw, "f64/") ||
    (bytesFindByte(raw, 0n, 47n) < 0n))) {
    return -1n;
  } else {
    return xarLastSlashLoop(raw, 0n, n, -1n);
  }
}

/** Split a dotted module path (e.g. `a.b.c`) into its component segment strings. */
export function xarSplitDotLoop(s: string, i: bigint, n: bigint, start: bigint, acc: XarStrList): XarStrList {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xarSplitDotLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xarSplitDotLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Sanitize each segment of a dotted module path into a target-valid identifier. */
export function xarFmtModSegs(segs: XarStrList, lang: string, kw: ReadonlyMap<unknown, unknown>, acc: XarStrList): XarStrList {
  if ((acc === null)) {
    return xarMapList(segs, ((seg) => {
      return xarSanitizeIdent(seg, lang, kw);
    }));
  } else {
    return xarAppendFast(reverse(acc), xarMapList(segs, ((seg) => {
      return xarSanitizeIdent(seg, lang, kw);
    })));
  }
}

/** Render a dotted Alien module path using `::` in Rust and `.` in Python/JS/TS. */
export function xarFmtModPath(modraw: string, lang: string, kw: ReadonlyMap<unknown, unknown>): string {
  const sep = (al_equal(lang, "rust") ? "::" : ".");
  const segs = xarSplitDotLoop(modraw, 0n, al_len(modraw), 0n, null);
  const fsegs = xarFmtModSegs(segs, lang, kw, null);
  return stringJoin(fsegs, sep);
}

/** Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map. */
export function xarKwLangFromMap(kw: unknown): unknown {
  if (kw.has("mut")) {
    return "rust";
  } else if (kw.has("elif")) {
    return "py";
  } else {
    return "ts";
  }
}

/**
 * Sanitize a raw symbol using the precomputed injective mangling override (`mg:`) when available,
 * preserving `_`.
 */
export function xarSanitizeIdent(raw: unknown, lang: unknown, kw: unknown): unknown {
  if (al_equal(raw, "_")) {
    return "_";
  } else {
    const sc = kw.get(sym("scache"));
    const hit = ((sc === null) ? null : sc.get(raw));
    if ((!(hit === null))) {
      return hit;
    } else {
      const mg = kw.get(("mg: " + raw));
      if ((!(mg === null))) {
        return mg;
      } else {
        return xarSanitizeIdentBase(raw, lang, kw);
      }
    }
  }
}

/**
 * `p/m` is a module-qualified reference only when p names a module or import alias declared by the program
 * (the keyword map built by xar-build-mangle carries "qm: <lowercase name>") and the whole symbol is not itself
 * a top-level declaration or one of its helpers ("tl: <lowercase name>", e.g. accessor `|m/s-x|` of struct `|m/s|`).
 * Any other name containing `/` (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized
 * like every other special char, never turned into `a.b` / `a::b`. Without a mangling table the legacy rule applies.
 */
export function xarQualPrefixOk(raw: unknown, pfx: unknown, kw: unknown): unknown {
  return (
    al_bool((!(al_truthy(xarTopSlashSymP(raw, kw))))) &&
    (al_bool((!kw.has("qm-on"))) || al_bool(kw.has(("qm: " + stringDowncase(pfx)))))
  );
}

/**
 * Test whether a whole symbol was marked as a top-level slash-bearing declaration (or a derived
 * helper of one), so splitting it at the slash would resolve it to the wrong entity.
 */
export function xarTopSlashSymP(raw: unknown, kw: unknown): unknown {
  return (al_bool((!(kw === null))) && al_bool(kw.has(("tl: " + stringDowncase(raw)))));
}

/**
 * Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
 * Lisp names.
 */
export function xarSanitizeIdentBase(raw: unknown, lang: unknown, kw: unknown): unknown {
  if (al_equal(raw, "_")) {
    return "_";
  } else {
    const n = al_len(raw);
    const sl = xarCoreMSymSlash(raw, n);
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < n) &&
      al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const sep = (al_equal(lang, "rust") ? "::" : ".");
      return (xarFmtModPath(pfx, lang, kw) + sep + xarSanitizeIdent(mem, lang, kw));
    } else {
      const camel = xarIsCamel(lang);
      const base = xarSanLoop(raw, 0n, n, 0n, camel, null, null);
      const fixed = xarFixIdentHead(base, kw);
      if ((al_equal(lang, "rust") && al_equal(fixed, "_"))) {
        return "_wild";
      } else {
        return fixed;
      }
    }
  }
}

/** Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`. */
export function xarPascalLoop(s: unknown, i: unknown, n: unknown, capNext: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xarPascalLoop(s, al_wrap((i + 2n)), n, true, cons("To", acc));
    } else if (((cc === 45n) || (cc === 95n))) {
      return xarPascalLoop(s, al_wrap((i + 1n)), n, true, acc);
    } else if (al_truthy(xarIsAlnumOrUnder(cc))) {
      const ch = (al_truthy(capNext) ? xarCapCc(cc) : bytesByte(cc));
      return xarPascalLoop(s, al_wrap((i + 1n)), n, null, cons(ch, acc));
    } else {
      const tok = xarSanSpecial(cc, true, al_bool((!(acc === null))));
      return xarPascalLoop(s, al_wrap((i + 1n)), n, true, cons(tok, acc));
    }
  }
}

/** Sanitize a raw type or variant name into a keyword-safe PascalCase identifier. */
export function xarPascalIdent(raw: unknown, kw: unknown): unknown {
  const base = xarPascalLoop(raw, 0n, al_len(raw), true, null);
  return xarFixIdentHead(base, kw);
}

/** Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes. */
export function xarModFlatSegsLoop(segs: XarStrList, lang: string, kw: ReadonlyMap<unknown, unknown>, acc: XarStrList): string {
  if ((segs === null)) {
    return stringJoin(reverse(acc), "_");
  } else {
    return xarModFlatSegsLoop(tail(segs), lang, kw, cons(xarSanitizeIdent(head(segs), lang, kw), acc));
  }
}

/**
 * Convert dotted module segments into concatenated PascalCase tokens for flattened Py/JS type
 * prefixes.
 */
export function xarModPascalSegsLoop(segs: XarStrList, kw: ReadonlyMap<unknown, unknown>, acc: XarStrList): string {
  if ((segs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = xarPascalLoop(head(segs), 0n, al_len(head(segs)), true, null);
    return xarModPascalSegsLoop(tail(segs), kw, cons(xarFixIdentHead(p, kw), acc));
  }
}

/**
 * Build the flattened `mod_sub` value prefix used when lowering inline modules into top-level Py/JS
 * code.
 */
export function xarModFlatPfx(mlow: string, lang: string, kw: ReadonlyMap<unknown, unknown>): string {
  const segs = xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null);
  return xarModFlatSegsLoop(segs, lang, kw, null);
}

/** Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS. */
export function xarModPascalPfx(mlow: string, kw: ReadonlyMap<unknown, unknown>): string {
  const segs = xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null);
  return xarModPascalSegsLoop(segs, kw, null);
}

/** Check whether a lowercased module name was declared inline in the current file's symbol table. */
export function xarInlineModP(mlow: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(stbl === null))) &&
    (al_bool((!(mlow === null))) && al_bool(stbl.has(("__inline_mod_" + mlow))))
  );
}

/** Check whether a lowercased alias name collides with the root namespace segment of any inline module. */
export function xarInlineModRootP(alow: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(stbl === null))) &&
    (al_bool((!(alow === null))) && al_bool(stbl.has(("__inline_mod_root_" + alow))))
  );
}

/**
 * Resolve a TypeScript qualified `alias/member` reference to its effective prefix (`alias` rename for
 * disambiguated external ES imports, or full `a.b` namespace path when an inline alias collides with
 * an inline module root).
 */
export function xarTsResolveAliasPfx(raw: unknown, env: unknown, stbl: unknown): unknown {
  if (((env === null) || (stbl === null))) {
    return [null, null];
  } else {
    const n = al_len(raw);
    const sl = xarCoreMSymSlash(raw, n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && (!(al_truthy(xarTopSlashSymP(raw, xarEnvKw(env))))))) {
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const al = xarEnvAliases(env);
      const tsAl = ((al === null) ? null : al.get(("__ts_alias_" + pfx)));
      if ((!(tsAl === null))) {
        return [tsAl, mem];
      } else {
        const tm = ((al === null) ? null : al.get(pfx));
        if (((!(tm === null)) &&
          al_truthy(xarInlineModP(tm, stbl)) &&
          al_truthy(xarInlineModRootP(pfx, stbl)))) {
          return [xarFmtModPath(tm, "ts", xarEnvKw(env)), mem];
        } else {
          return [null, null];
        }
      }
    } else {
      return [null, null];
    }
  }
}

/** Check whether an inline module defines a given value/function/accessor symbol. */
export function xarModHasDefP(mlow: unknown, syml: unknown, stbl: unknown): unknown {
  return (
    (!(stbl === null))
      ? (
        (!(mlow === null))
          ? (() => {
            const md = stbl.get(("__mod_defs_" + mlow));
            return (al_bool((!(md === null))) && al_bool(md.has(syml)));
          })()
          : null
      )
      : null
  );
}

/** Check whether an inline module declares a given struct, type alias, or algebraic data type/variant. */
export function xarModHasTypeP(mlow: unknown, syml: unknown, stbl: unknown): unknown {
  return (
    al_bool((!(stbl === null))) &&
    (al_bool((!(mlow === null))) && al_bool(stbl.has(("__mod_type_" + mlow + "/" + syml))))
  );
}

/** Return true when a raw type/variant name was declared directly at top level (never a module member). */
export function xarTopTypeP(raw: unknown, stbl: unknown): unknown {
  return (al_bool((!(stbl === null))) && al_bool(stbl.has(("__top_type_" + stringDowncase(raw)))));
}

/**
 * Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
 * bare member name.
 */
export function xarResolveModSym(raw: unknown, isType: unknown, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return [null, null];
  } else {
    const low = stringDowncase(raw);
    const cm = xarEnvCurmod(env);
    if ((al_truthy(isType) && al_truthy(xarModHasTypeP(cm, low, stbl)))) {
      return [cm, raw];
    } else {
      const n = al_len(raw);
      const sl = xarCoreMSymSlash(raw, n);
      if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
        const pfx = stringDowncase(al_sub(raw, 0n, sl));
        const mem = al_sub(raw, al_wrap((sl + 1n)), n);
        const al = xarEnvAliases(env);
        const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
        if ((al_truthy(xarInlineModP(tm, stbl)) &&
          (!(al_truthy(xarTopSlashSymP(raw, xarEnvKw(env))))) &&
          (!(al_truthy(isType) &&
            (!(al_truthy(xarModHasTypeP(tm, stringDowncase(mem), stbl)))) &&
            al_truthy(xarTopTypeP(raw, stbl)))))) {
          return [tm, mem];
        } else {
          return [null, null];
        }
      } else {
        const hitCm = (al_truthy(isType) ? xarModHasTypeP(cm, low, stbl) : xarModHasDefP(cm, low, stbl));
        if (al_truthy(hitCm)) {
          return [cm, raw];
        } else {
          const uq = xarEnvUnqual(env);
          const tm = ((uq === null) ? null : uq.get(low));
          if (al_truthy(xarInlineModP(tm, stbl))) {
            return [tm, raw];
          } else {
            return [null, null];
          }
        }
      }
    }
  }
}

/**
 * Return the collision-resolved `__pascal_<key>` base recorded by the pre-scan, or NAME's plain
 * PascalCase spelling when the symbol table has no entry.
 */
// local
function xarCoreMPascalBase(stbl: unknown, key: unknown, name: unknown): unknown {
  const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + key)));
  if ((hit === null)) {
    return xarPascalLoop(name, 0n, al_len(name), true, null);
  } else {
    return hit;
  }
}

/**
 * Look up the PascalCase base the enclosing inline module declared for a type name, or nil outside a
 * module or when the module declares no such type.
 */
// local
function xarCoreMCurmodPascal(raw: unknown, env: unknown, stbl: unknown): unknown {
  const cm = ((env === null) ? null : xarEnvCurmod(env));
  if (((!(cm === null)) && (!(stbl === null)))) {
    return stbl.get(("__pascal_" + cm + "/" + stringDowncase(raw)));
  } else {
    return null;
  }
}

/**
 * Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
 * types in Py/JS and honoring module-local declaration casing and colliding TS namespace aliases.
 */
export function xarLookupPascalIn(raw: unknown, env: unknown, stbl: unknown, kw: unknown, lang: unknown): unknown {
  if (al_truthy(xarStrEq2(lang, "py", "js"))) {
    const [tmod, mem] = xarResolveModSym(raw, true, env, stbl);
    if ((!(tmod === null))) {
      const mbase = xarCoreMPascalBase(stbl, (tmod + "/" + stringDowncase(mem)), mem);
      return xarFixIdentHead((xarModPascalPfx(tmod, kw) + "__" + mbase), kw);
    } else {
      return xarLookupPascal(raw, stbl, kw);
    }
  } else if (al_equal(lang, "ts")) {
    const hitCm = xarCoreMCurmodPascal(raw, env, stbl);
    if ((!(hitCm === null))) {
      return xarFixIdentHead(hitCm, kw);
    } else if (al_truthy(xarTopTypeP(raw, stbl))) {
      return xarLookupPascal(raw, stbl, kw);
    } else {
      const [tpfx, mem] = xarTsResolveAliasPfx(raw, env, stbl);
      if ((!(tpfx === null))) {
        const al = xarEnvAliases(env);
        const sl = xarLastSlashLoop(raw, 0n, al_len(raw), -1n);
        const pfxLow = stringDowncase(al_sub(raw, 0n, sl));
        const tm = ((al === null) ? null : al.get(pfxLow));
        const qlow = ((tm === null) ? stringDowncase(mem) : (tm + "/" + stringDowncase(mem)));
        const mbase = xarCoreMPascalBase(stbl, qlow, mem);
        return (tpfx + "." + xarFixIdentHead(mbase, kw));
      } else {
        return xarLookupPascal(raw, stbl, kw);
      }
    }
  } else {
    const hitCm = xarCoreMCurmodPascal(raw, env, stbl);
    if ((!(hitCm === null))) {
      return xarFixIdentHead(hitCm, kw);
    } else {
      return xarLookupPascal(raw, stbl, kw);
    }
  }
}

/**
 * Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
 * `mod/Type` paths only when the prefix is a declared module/alias and the name is not a top-level bare type.
 */
export function xarLookupPascal(raw: unknown, stbl: unknown, kw: unknown): unknown {
  const n = al_len(raw);
  const sl = xarCoreMSymSlash(raw, n);
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < n) &&
    al_truthy(xarQualPrefixOk(raw, al_sub(raw, 0n, sl), kw)) &&
    (!(al_truthy(xarTopTypeP(raw, stbl)))))) {
    const pfx = al_sub(raw, 0n, sl);
    const mem = al_sub(raw, al_wrap((sl + 1n)), n);
    const lang = xarKwLangFromMap(kw);
    const sep = (al_equal(lang, "rust") ? "::" : ".");
    const mbase = xarCoreMPascalBase(stbl, stringDowncase(raw), mem);
    return (xarFmtModPath(pfx, lang, kw) + sep + xarFixIdentHead(mbase, kw));
  } else {
    return xarFixIdentHead(xarCoreMPascalBase(stbl, stringDowncase(raw), raw), kw);
  }
}

/**
 * Scope env: (vec rmap used kw curmod aliases unqual)
 * Create a fresh scope environment initialized with the target language's plain keyword map.
 */
export function xarEnvEmpty(lang: unknown): unknown {
  return [new Map(), new Map(), xarKwMap(lang), null, new Map(), new Map()];
}

/**
 * Create a fresh scope environment initialized with the program's injective-mangled keyword map from
 * the symbol table.
 */
export function xarEnvEmptyS(lang: unknown, stbl: unknown): unknown {
  return [new Map(), new Map(), xarStblKw(stbl, lang), null, new Map(), new Map()];
}

/** Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector. */
export function xarEnvRmap(env: readonly unknown[]): unknown {
  return al_at(env, 0n);
}

/** Read the set of rendered identifiers already bound in the current lexical scope. */
export function xarEnvUsed(env: readonly unknown[]): unknown {
  return al_at(env, 1n);
}

/** Read the keyword and injective-mangling table from a scope environment vector. */
export function xarEnvKw(env: readonly unknown[]): unknown {
  return al_at(env, 2n);
}

/** Read the enclosing inline module name (or nil at top level) from a scope environment. */
export function xarEnvCurmod(env: readonly unknown[]): unknown {
  return al_vec_get_or(env, 3n, null);
}

/** Read the import-alias map (`alias -> module`) from a scope environment. */
export function xarEnvAliases(env: readonly unknown[]): unknown {
  return al_vec_get_or(env, 4n, null);
}

/** Read the unqualified-import map (`member -> module`) from a scope environment. */
export function xarEnvUnqual(env: readonly unknown[]): unknown {
  return al_vec_get_or(env, 5n, null);
}

/**
 * Return a copy of the scope environment updated with a new module context, import aliases, and
 * unqualified imports.
 */
export function xarEnvWithMod(env: readonly unknown[], curmod: unknown, aliases: unknown, unqual: unknown): readonly unknown[] {
  return [xarEnvRmap(env), xarEnvUsed(env), xarEnvKw(env), curmod, aliases, unqual];
}

/** Return a copy of the scope environment with an updated set of used rendered names. */
export function xarEnvWithUsed(env: readonly unknown[], used: unknown): readonly unknown[] {
  return [xarEnvRmap(env), used, xarEnvKw(env), xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions. */
export function xarMergeUsedLoop(ks: XarStrList, dst: XarStrSet): XarStrSet {
  if ((ks === null)) {
    return dst;
  } else {
    return xarMergeUsedLoop(tail(ks), mapPut(dst, head(ks), true));
  }
}

/**
 * Pick the lowest unused `base_N` suffix that collides with neither local bindings nor program-wide
 * mangled names.
 */
export function xarEnvFreshLoop(base: unknown, k: unknown, used: unknown, kw: unknown): unknown {
  const cand = (base + "_" + al_str(k));
  if ((used.has(cand) || kw.has(("out: " + cand)))) {
    return xarEnvFreshLoop(base, al_wrap((k + 1n)), used, kw);
  } else {
    return cand;
  }
}

/**
 * Allocate a lexical binder in the scope environment, deduplicating shadows and renaming away from
 * renderer-internal names.
 */
export function xarEnvAlloc(rawSym: unknown, env: unknown, lang: unknown, dedupAlways: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_v");
  const kw = xarEnvKw(env);
  const base = xarSanitizeIdent(raw, lang, kw);
  const rmap = xarEnvRmap(env);
  const used = xarEnvUsed(env);
  const needFresh = al_or(
    (al_truthy(al_or(xarIsCamel(lang), () => dedupAlways)) ? al_bool(used.has(base)) : null),
    () => al_or(
      (al_truthy(dedupAlways) ? al_bool(used.has(base)) : null),
      () => al_bool(kw.has(("int: " + base)))
    )
  );
  const chosen = (al_truthy(needFresh) ? xarEnvFreshLoop(base, 2n, used, kw) : base);
  const nrmap = mapPut(rmap, raw, chosen);
  const nused = mapPut(mapPut(used, chosen, true), ("__xar_loc_" + raw), true);
  return [chosen, [nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)]];
}

/**
 * Collect the `__xar_loc_*` shadow markers from a `used` map so a rebuilt body scope keeps knowing
 * which raw names a binder masks.
 */
export function xarEnvLocMarksLoop(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (((al_len(head(ks)) >= 10n) && al_equal(al_sub(head(ks), 0n, 10n), "__xar_loc_"))) {
    return xarEnvLocMarksLoop(tail(ks), cons(head(ks), acc));
  } else {
    return xarEnvLocMarksLoop(tail(ks), acc);
  }
}

/** Return the `__xar_loc_*` marker keys of a `used` map. */
export function xarEnvLocMarks(used: unknown): unknown {
  if ((used === null)) {
    return null;
  } else {
    return xarEnvLocMarksLoop(mapKeys(used), null);
  }
}

/**
 * Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
 * forced.
 */
export function xarEnvAllocWild(rawSym: unknown, env: unknown, lang: unknown, dedupAlways: unknown): unknown {
  const raw = (symbolp(rawSym) ? al_str(rawSym) : "_");
  if ((al_equal(raw, "_") && (!al_truthy(dedupAlways)))) {
    return ["_", env];
  } else {
    return xarEnvAlloc(rawSym, env, lang, dedupAlways);
  }
}

/**
 * Resolve a symbol reference through lexical renames and module scoping, optionally qualifying a
 * bare Rust trait method with an unambiguous bound in scope.
 */
export function xarEnvLookupInOpt(raw: unknown, env: unknown, stbl: unknown, lang: unknown, qualBound: boolean): unknown {
  const hit = xarEnvRmap(env).get(raw);
  if ((al_truthy(hit) && (!(al_equal(lang, "rust") && al_equal(hit, "_"))))) {
    return hit;
  } else if (al_truthy(xarStrEq2(lang, "py", "js"))) {
    const [tmod, mem] = xarResolveModSym(raw, null, env, stbl);
    if ((!(tmod === null))) {
      const kw = xarEnvKw(env);
      return xarFixIdentHead((xarModFlatPfx(tmod, lang, kw) + "__" + xarSanitizeIdent(mem, lang, kw)), kw);
    } else {
      return xarSanitizeIdent(raw, lang, xarEnvKw(env));
    }
  } else if (al_equal(lang, "ts")) {
    const [tpfx, mem] = xarTsResolveAliasPfx(raw, env, stbl);
    if ((!(tpfx === null))) {
      const kw = xarEnvKw(env);
      return (tpfx + "." + xarSanitizeIdent(mem, "ts", kw));
    } else {
      const kw = xarEnvKw(env);
      const low = stringDowncase(raw);
      const cm = xarEnvCurmod(env);
      const uq = xarEnvUnqual(env);
      const hasTr = (al_bool((!(stbl === null))) && al_bool(stbl.has("__has_traits")));
      const tm = (((uq === null) || (!al_truthy(hasTr))) ? null : uq.get(low));
      const cmTkey = ((al_truthy(hasTr) && (!(cm === null))) ? xarMethodTrait((cm + "/" + low), stbl) : null);
      const cmExtFwd = (
        (!(cmTkey === null))
          ? (() => {
            const recs = xarTraitImplRecs(cmTkey, stbl);
            return (al_bool((!(recs === null))) && al_bool((!(al_equal(xarImplRecMod(xarListLast(recs)), cm)))));
          })()
          : null
      );
      if (((!(tm === null)) && al_truthy(xarInlineModP(tm, stbl)))) {
        return (xarFmtModPath(tm, "ts", kw) + "." + xarSanitizeIdent(raw, "ts", kw));
      } else if (al_truthy(cmExtFwd)) {
        return (xarFmtModPath(cm, "ts", kw) + "." + xarSanitizeIdent(raw, "ts", kw));
      } else {
        return xarSanitizeIdent(raw, lang, kw);
      }
    }
  } else if (al_equal(lang, "rust")) {
    const kw = xarEnvKw(env);
    const id = xarSanitizeIdent(raw, lang, kw);
    const tv = (al_truthy(qualBound) ? xarCurBoundTvIn(raw, env, stbl) : null);
    const cm = xarEnvCurmod(env);
    if ((!(tv === null))) {
      return (tv + "::" + xarSanitizeIdent(xarKeyBase(raw), lang, kw));
    } else if (al_equal(id, "_")) {
      return "_wild";
    } else if (((!(cm === null)) &&
      (!(stbl === null)) &&
      stbl.has("__has_traits") &&
      (bytesFindByte(raw, 0n, 47n) < 0n) &&
      (!(al_truthy(xarModHasDefP(cm, stringDowncase(raw), stbl)))) &&
      al_truthy((() => {
        const [tl, mlow] = xarMethodTraitIn(raw, env, stbl);
        return (
          (!(tl === null))
            ? ((xarKeyMod(tl) === null) ? xarTraitOwnsMethodP(tl, mlow, stbl) : null)
            : null
        );
      })()))) {
      return ("crate::" + id);
    } else {
      return id;
    }
  } else {
    return xarSanitizeIdent(raw, lang, xarEnvKw(env));
  }
}

/**
 * Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS) or
 * colliding TS namespace alias expansion, then base sanitization.
 */
export function xarEnvLookupIn(raw: unknown, env: unknown, stbl: unknown, lang: unknown): unknown {
  return xarEnvLookupInOpt(raw, env, stbl, lang, true);
}

/**
 * Look up a symbol's rendered identifier in the current lexical environment without inline-module
 * resolution.
 */
export function xarEnvLookup(sym_2: unknown, env: unknown, lang: unknown): unknown {
  return xarEnvLookupIn(al_str(sym_2), env, null, lang);
}

/** Look up a raw symbol string's rendered identifier in the current lexical environment. */
export function xarEnvLookupStr(raw: unknown, env: unknown, lang: unknown): unknown {
  return xarEnvLookupIn(raw, env, null, lang);
}

/** Exclude the reader's two distinguished constants from identifier mangling. */
// local
function xarMangleSymbolP(x: unknown): boolean {
  return (symbolp(x) && (al_bool((!(x === null))) && al_bool((!(al_eq(x, true))))));
}

/** Walk list spines directly, saving a continuation only for a compound child with remaining siblings. */
// local
/** @unique seen: (!map any bool) */
function xarCollectSyms(x: unknown, stk: readonly unknown[], seen: ReadonlyMap<unknown, boolean>, acc: XarStrList): XarStrList {
  if (pairp(x)) {
    const head_2 = head(x);
    const tail_2 = tail(x);
    if ((pairp(head_2) || vecp(head_2))) {
      return xarCollectSyms(head_2, ((tail_2 === null) ? stk : cons(tail_2, stk)), seen, acc);
    } else if ((al_truthy(xarMangleSymbolP(head_2)) && (!seen.has(head_2)))) {
      return xarCollectSyms(tail_2, stk, mapPut(seen, head_2, true), cons(al_str(head_2), acc));
    } else {
      return xarCollectSyms(tail_2, stk, seen, acc);
    }
  } else if (vecp(x)) {
    return xarCollectSyms(xarVecToList(x), stk, seen, acc);
  } else {
    const found = (al_truthy(xarMangleSymbolP(x)) ? al_bool((!seen.has(x))) : null);
    if ((stk === null)) {
      return reverse((al_truthy(found) ? cons(al_str(x), acc) : acc));
    } else if (al_truthy(found)) {
      return xarCollectSyms(head(stk), tail(stk), mapPut(seen, x, true), cons(al_str(x), acc));
    } else {
      return xarCollectSyms(head(stk), tail(stk), seen, acc);
    }
  }
}

/**
 * Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
 * form.
 */
export function xarMangleFresh(base: string, k: bigint, taken: ReadonlyMap<unknown, unknown>, bases: XarStrSet): string {
  const cand = (base + "_" + al_str(k));
  if ((taken.has(cand) || bases.has(cand))) {
    return xarMangleFresh(base, al_wrap((k + 1n)), taken, bases);
  } else {
    return cand;
  }
}

/**
 * Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
 * emitted helpers.
 */
export function xarMangleReserved(lang: string): ReadonlyMap<unknown, unknown> {
  return xarListToSet(xarHelperNames());
}

/**
 * Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
 * name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
 * the builtin that legitimately owns the name (not defined by the program) keeps it.
 */
export function xarInternalNames(): XarStrSet {
  return xarListToSet([
    "sym",
    "cons",
    "head",
    "tail",
    "concat",
    "apply",
    "isStruct",
    "raise_err",
    "catch_return",
    "return_val",
    "string_to_symbol",
    "map_put",
    "map_del",
    "force",
    "par_let",
    "parLet",
    "print",
    "str",
    "int",
    "list",
    "sum",
    "max",
    "min",
    "abs",
    "len",
    "isinstance",
    "float",
    "bool",
    "range",
    "dict",
    "set",
    "tuple",
    "String",
    "Number",
    "BigInt",
    "Math",
    "Array",
    "Map",
    "Error",
    "Object",
    "TextEncoder",
    "TextDecoder",
    "Float32Array",
    "Float64Array",
    "Int32Array",
    "Uint8Array",
    "Infinity",
    "NaN",
    "undefined",
    "vec",
    "Vec",
    "Some",
    "None",
    "Ok",
    "Err",
    "Box",
    "Val",
    "Option",
    "Result",
    "String",
    "f64",
    "i64",
    "AlienTruthy",
    "is_alien_truthy",
    "alien_truthy_always"
  ]);
}

/**
 * Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
 * allocation avoids them.
 */
export function xarMangleMarks(ks: XarStrList, kw: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return kw;
  } else {
    return xarMangleMarks(tail(ks), mapPut(kw, ("out: " + head(ks)), true));
  }
}

/** Names of top-level defs (raw), anywhere in the program including module bodies. */
export function xarUserDefsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarUserDefsLoop(rest, acc);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      pairp(tail(f)) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarUserDefsLoop(rest, mapPut(acc, fraw, true));
    } else if ((al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f))))) {
      return xarUserDefsLoop(rest, mapPut(acc, al_str(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarUserDefsLoop(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarUserDefsLoop(rest, acc);
    }
  }
}

/** Declared module names and import aliases (lowercase), for the `p/m` qualification rule. */
export function xarQualModsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f)) && pairp(tail(f)) && symbolp(head(tail(f)))))) {
      return xarQualModsLoop(rest, acc);
    } else if (al_eq(head(f), sym("module"))) {
      return xarQualModsLoop(xarAppendFast(tail(tail(f)), rest), mapPut(acc, ("qm: " + stringDowncase(al_str(head(tail(f))))), true));
    } else if (al_eq(head(f), sym("import"))) {
      const [hasAl, alias, _ho, _on] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
      const a1 = mapPut(acc, ("qm: " + stringDowncase(al_str(head(tail(f))))), true);
      return xarQualModsLoop(rest, (
        (al_truthy(hasAl) && symbolp(alias))
          ? mapPut(a1, ("qm: " + stringDowncase(al_str(alias))), true)
          : a1
      ));
    } else {
      return xarQualModsLoop(rest, acc);
    }
  }
}

/** Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names). */
export function xarMangleMarksPfx(ks: XarStrList, pfx: string, kw: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return kw;
  } else {
    return xarMangleMarksPfx(tail(ks), pfx, mapPut(kw, (pfx + head(ks)), true));
  }
}

/** Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance. */
export function xarMangleBasesAndMap(names: XarStrList, lang: string, kw: ReadonlyMap<unknown, unknown>, bases: XarStrSet, bmap: XarStrMap): unknown {
  if ((names === null)) {
    return [bases, bmap];
  } else {
    const raw = head(names);
    const b = xarSanitizeIdentBase(raw, lang, kw);
    return xarMangleBasesAndMap(tail(names), lang, kw, mapPut(bases, b, true), mapPut(bmap, raw, b));
  }
}

/**
 * Assign injective `mg:` renames across all program symbols while allowing non-redefined builtins to
 * keep internal host names.
 */
export function xarMangleAssign2(names: XarStrList, lang: string, kw: ReadonlyMap<unknown, unknown>, bases: XarStrSet, bmap: XarStrMap, taken: ReadonlyMap<unknown, unknown>, ov: XarStrMap, scache: XarStrMap, udefs: XarStrSet, inames: XarStrSet): unknown {
  if ((names === null)) {
    return [taken, ov, scache];
  } else {
    const raw = head(names);
    const b = bmap.get(raw);
    const ownerOk = (al_equal(taken.get(b), sym("internal")) && al_bool((udefs.get(raw) === null)));
    const cacheable = al_bool((bytesFindByte(raw, 0n, 47n) < 0n));
    if ((al_equal(raw, "_") || (!taken.has(b)) || al_truthy(ownerOk))) {
      return xarMangleAssign2(tail(names), lang, kw, bases, bmap, mapPut(taken, b, raw), ov, (al_truthy(cacheable) ? mapPut(scache, raw, b) : scache), udefs, inames);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarMangleAssign2(tail(names), lang, kw, bases, bmap, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), (al_truthy(cacheable) ? mapPut(scache, raw, cand) : scache), udefs, inames);
    }
  }
}

/**
 * Tag renderer-internal and host-builtin names in the taken map so user defs colliding with them get
 * renamed.
 */
export function xarMarkInternal(ks: XarStrList, taken: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return taken;
  } else {
    return xarMarkInternal(tail(ks), mapPut(taken, head(ks), sym("internal")));
  }
}

/**
 * Record one `tl:` mark for a slash-bearing top-level name, unless the module its prefix names
 * defines that exact member itself, so genuine `module/member` references keep splitting.
 */
export function xarTopSlashMarkOne(nm: unknown, stbl: unknown, kw: unknown): unknown {
  const low = stringDowncase(nm);
  const n = al_len(low);
  const sl = xarLastSlashLoop(low, 0n, n, -1n);
  if (((sl > 0n) &&
    (al_wrap((sl + 1n)) < n) &&
    (!(al_truthy(xarModHasDefP(al_sub(low, 0n, sl), al_sub(low, al_wrap((sl + 1n)), n), stbl)))) &&
    (!(al_truthy(xarModHasTypeP(al_sub(low, 0n, sl), al_sub(low, al_wrap((sl + 1n)), n), stbl)))))) {
    return mapPut(kw, ("tl: " + low), true);
  } else {
    return kw;
  }
}

/**
 * Mark a top-level struct's field accessors and updaters (`X-field`, `X-with-field`) so they stay
 * whole names when the struct's own name contains a slash.
 */
export function xarTopSlashFieldMarks(base: unknown, fields: unknown, stbl: unknown, kw: unknown): unknown {
  if ((fields === null)) {
    return kw;
  } else {
    const f = stringDowncase(al_str(head(fields)));
    return xarTopSlashFieldMarks(base, tail(fields), stbl, xarTopSlashMarkOne((base + "-with-" + f), stbl, xarTopSlashMarkOne((base + "-" + f), stbl, kw)));
  }
}

/**
 * Walk the symbol table and mark every slash-bearing top-level declaration plus its derived
 * `make-`/`-p`/field helpers, so `|m/s-x|` reads as an accessor of top-level `|m/s|`, not module `m`.
 */
export function xarTopSlashMarksLoop(ks: unknown, stbl: unknown, kw: unknown): unknown {
  if ((ks === null)) {
    return kw;
  } else {
    const k = head(ks);
    if (((al_len(k) > 11n) &&
      al_equal(al_sub(k, 0n, 11n), "__top_type_") &&
      (xarLastSlashLoop(k, 11n, al_len(k), -1n) > 0n))) {
      const base = al_sub(k, 11n, al_len(k));
      const kw1 = xarTopSlashMarkOne(base, stbl, kw);
      const kw2 = xarTopSlashMarkOne(("make-" + base), stbl, kw1);
      const kw3 = xarTopSlashMarkOne((base + "-p"), stbl, kw2);
      return xarTopSlashMarksLoop(tail(ks), stbl, xarTopSlashFieldMarks(base, stbl.get(base), stbl, kw3));
    } else {
      return xarTopSlashMarksLoop(tail(ks), stbl, kw);
    }
  }
}

/**
 * Seed a keyword table with the program's top-level slash-name marks before any identifier is
 * sanitized, so mangling and rendering agree on which names are module-qualified.
 */
export function xarTopSlashMarks(stbl: unknown, kw: unknown): unknown {
  if ((stbl === null)) {
    return kw;
  } else {
    return xarTopSlashMarksLoop(mapKeys(stbl), stbl, kw);
  }
}

/**
 * Collect the raw `make-<struct>` constructor names the Rust backend synthesizes. They never appear as symbols in
 * the source, so without them the mangling table is not injective over the names actually emitted: `(struct a-b ...)`
 * beside `(struct a_b ...)`, or `(struct point ...)` beside a user `make_point` def, would collide on one `pub fn`.
 */
export function xarSynthCtorNames(stk: unknown, seen: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return reverse(acc);
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarSynthCtorNames(rest, seen, acc);
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarSynthCtorNames(xarAppendFast(tail(tail(f)), rest), seen, acc);
    } else if (((al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) && pairp(tail(f)))) {
      const [_ssym, sraw, _tps] = xarSplitTypeHdr(head(tail(f)));
      const nm = ("make-" + sraw);
      if (((al_len(sraw) === 0n) || seen.has(nm))) {
        return xarSynthCtorNames(rest, seen, acc);
      } else {
        return xarSynthCtorNames(rest, mapPut(seen, nm, true), cons(nm, acc));
      }
    } else {
      return xarSynthCtorNames(rest, seen, acc);
    }
  }
}

/** Build the seen-set of already-collected program symbols so a synthesized constructor name is never mangled twice. */
export function xarNameSet(names: XarStrList, acc: XarStrSet): XarStrSet {
  if ((names === null)) {
    return acc;
  } else {
    return xarNameSet(tail(names), mapPut(acc, head(names), true));
  }
}

/**
 * Build the per-target keyword + injective-mangling table (`qm:`, `tl:`, `int:`, `mg:`, `out:`) for
 * an entire parsed program.
 */
export function xarBuildMangle(forms: unknown, lang: string, stbl: unknown): ReadonlyMap<unknown, unknown> {
  const kw00 = mapPut(xarKwMap(lang), "qm-on", true);
  const kw0 = xarTopSlashMarks(stbl, xarMergeMap(kw00, xarQualModsLoop(forms, new Map())));
  const names0 = xarCollectSyms(forms, null, new Map(), null);
  const names = (
    al_equal(lang, "rust")
      ? xarAppendFast(names0, xarSynthCtorNames(forms, xarNameSet(names0, new Map()), null))
      : names0
  );
  const udefs = xarUserDefsLoop(forms, new Map());
  const inames = xarInternalNames();
  const taken0 = xarMarkInternal(mapKeys(inames), xarMangleReserved(lang));
  const kw1 = xarMangleMarksPfx(mapKeys(inames), "int: ", kw0);
  const [bases, bmap] = xarMangleBasesAndMap(names, lang, kw0, new Map(), new Map());
  const [taken, ov, scache] = xarMangleAssign2(names, lang, kw0, bases, bmap, taken0, new Map(), new Map(), udefs, inames);
  return mapPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), sym("scache"), scache);
}

/** Return a map containing all entries of the base map overlaid with entries from an extra map. */
export function xarMergeMap<K, V>(m: ReadonlyMap<K, V>, extra: ReadonlyMap<K, V>): ReadonlyMap<K, V> {
  return xarMergeKeys(m, extra, mapKeys(extra));
}

/** Tail-recursively copy a key list from an overlay map into a target map. */
export function xarMergeKeys<K, V>(m: ReadonlyMap<K, V>, extra: ReadonlyMap<K, V>, ks: readonly K[]): ReadonlyMap<K, V> {
  if ((ks === null)) {
    return m;
  } else {
    return xarMergeKeys(mapPut(m, head(ks), extra.get(head(ks))), extra, tail(ks));
  }
}

/** Keyword map for LANG that carries the program's mangling table (falls back to plain). */
export function xarStblKw(stbl: unknown, lang: string): ReadonlyMap<unknown, unknown> {
  const k = ((stbl === null) ? null : stbl.get(("__kw_" + lang)));
  if ((k === null)) {
    return xarKwMap(lang);
  } else {
    return k;
  }
}

/**
 * Type / variant names go through PascalCase, which is not injective either
 * (`foo-bar` and `foo_bar` -> FooBar).  Disambiguate with a numeric suffix.
 * Check whether a symbol-table key is a recorded PascalCase type or variant entry (`__pascal_*`).
 */
export function xarPascalKeyP(k: string): boolean {
  return (al_bool((al_len(k) > 9n)) && al_equal(al_sub(k, 0n, 9n), "__pascal_"));
}

/**
 * Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key,
 * preserving slashes inside top-level bare symbols while stripping inline module prefixes.
 */
export function xarPascalUlow(k: string, stbl: ReadonlyMap<unknown, unknown>): string {
  const low = al_sub(k, 9n, al_len(k));
  if (stbl.has(("__top_type_" + low))) {
    return low;
  } else {
    const sl = bytesFindByte(low, 0n, 47n);
    if (((sl > 0n) &&
      (al_wrap((sl + 1n)) < al_len(low)) &&
      al_truthy(xarInlineModP(al_sub(low, 0n, sl), stbl)))) {
      return al_sub(low, al_wrap((sl + 1n)), al_len(low));
    } else {
      return low;
    }
  }
}

/**
 * Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
 * collisions.
 */
export function xarPascalCollect(ks: XarStrList, stbl: ReadonlyMap<unknown, unknown>, bases: ReadonlyMap<unknown, unknown>, order: XarStrList): unknown {
  if ((ks === null)) {
    return [bases, reverse(order)];
  } else {
    const k = head(ks);
    if ((al_truthy(xarPascalKeyP(k)) && (!(bases.has(("low: " + xarPascalUlow(k, stbl))))))) {
      const ul = xarPascalUlow(k, stbl);
      return xarPascalCollect(tail(ks), stbl, mapPut(mapPut(bases, ("low: " + ul), stbl.get(k)), ("all: " + stbl.get(k)), true), cons(ul, order));
    } else {
      return xarPascalCollect(tail(ks), stbl, bases, order);
    }
  }
}

/**
 * Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
 * PascalCase names.
 */
export function xarPascalFresh(b: string, k: bigint, taken: XarStrSet, all: ReadonlyMap<unknown, unknown>): string {
  const cand = (b + al_str(k));
  if ((taken.has(cand) || all.has(("all: " + cand)))) {
    return xarPascalFresh(b, al_wrap((k + 1n)), taken, all);
  } else {
    return cand;
  }
}

/**
 * Assign disambiguated PascalCase names for any distinct Alien types/variants that collapse to the
 * same PascalCase spelling.
 */
export function xarPascalAssign(lows: XarStrList, bases: ReadonlyMap<unknown, unknown>, taken: XarStrSet, final: XarStrMap): XarStrMap {
  if ((lows === null)) {
    return final;
  } else {
    const low = head(lows);
    const b = bases.get(("low: " + low));
    if (taken.has(b)) {
      const cand = xarPascalFresh(b, 2n, taken, bases);
      return xarPascalAssign(tail(lows), bases, mapPut(taken, cand, true), mapPut(final, low, cand));
    } else {
      return xarPascalAssign(tail(lows), bases, mapPut(taken, b, true), final);
    }
  }
}

/** Rewrite colliding `__pascal_*` entries in the symbol table with their disambiguated names. */
export function xarPascalApply(ks: XarStrList, stbl: ReadonlyMap<unknown, unknown>, final: XarStrMap): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    const hit = (al_truthy(xarPascalKeyP(k)) ? final.get(xarPascalUlow(k, stbl)) : null);
    return xarPascalApply(tail(ks), ((hit === null) ? stbl : mapPut(stbl, k, hit)), final);
  }
}

/**
 * Make PascalCase type and variant rendering injective across the whole file so distinct types never
 * share a class/enum name.
 */
export function xarFixPascalCollisions(stbl: unknown): unknown {
  const ks = mapKeys(stbl);
  const [bases, lows] = xarPascalCollect(ks, stbl, new Map(), null);
  const final = xarPascalAssign(lows, bases, new Map(), new Map());
  return xarPascalApply(ks, stbl, final);
}

/**
 * Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
 * base-name)`.
 */
export function xarStripBang(s: unknown): unknown {
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    return [true, al_sub(s, 1n, al_len(s))];
  } else {
    return [null, s];
  }
}

/** Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil. */
export function xarTyIsUniqueP(ty: unknown): unknown {
  if (symbolp(ty)) {
    const s = al_str(ty);
    return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    return (al_truthy(isb) ? xarStrEq2(hn, "vec", "map") : null);
  } else {
    return null;
  }
}

/**
 * Lowercased parameter name of one generic header element: a bare type parameter, or the head of a
 * Wave-T9C constrained group `(a Ord Show)`.
 */
export function xarTparamEltName(x: unknown): string {
  if ((pairp(x) && symbolp(head(x)))) {
    return stringDowncase(al_str(head(x)));
  } else {
    return stringDowncase(al_str(x));
  }
}

/**
 * Collect the raw (case-preserving) names of a proper symbol list, used for Wave-T9C constraint
 * names so targets can render `A: Ord` with the declaration's own spelling.
 */
export function xarSymRawStrs(xs: unknown, acc: XarStrList): XarStrList {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarSymRawStrs(tail(xs), cons(al_str(head(xs)), acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Constraint names declared on one generic header element, in source order, empty for an
 * unconstrained parameter.
 */
export function xarTparamEltConstraints(x: unknown): XarStrList {
  if ((pairp(x) && al_truthy(xarProperListP(x)) && symbolp(head(x)))) {
    return xarSymRawStrs(tail(x), null);
  } else {
    return null;
  }
}

/**
 * Extract lowercased generic type parameter names from a parameterized type header, accepting the
 * Wave-T9C constrained form `(a Ord)` beside a bare `a`.
 */
export function xarTparamStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarTparamStrs(tail(xs), cons(xarTparamEltName(head(xs)), acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
 * tparams)`.
 */
export function xarSplitTypeHdr(hdr: unknown): unknown {
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return [head(hdr), al_str(head(hdr)), xarTparamStrs(tail(hdr), null)];
  } else {
    return [hdr, (symbolp(hdr) ? al_str(hdr) : ""), null];
  }
}

/** Return true when every element of a proper list is a symbol (validating generic type parameter lists). */
export function xarAllSymsP(xs: unknown): boolean {
  return (
    al_truthy(xarProperListP(xs))
      ? xarAllP(xs, ((x) => {
        return symbolp(x);
      }))
      : null
  );
}

/**
 * Recognize a Wave-T9C constrained generic header element `(a Ord Show)`: a type-parameter symbol
 * followed by at least one trait-constraint name.
 */
export function xarTparamConstrainedP(x: unknown): boolean {
  return (
    pairp(x)
      ? (
        al_truthy(xarProperListP(x))
          ? (
            symbolp(head(x))
              ? (
                (!(head(x) === null))
                  ? ((!(al_eq(head(x), true))) ? (pairp(tail(x)) ? xarAllSymsP(tail(x)) : null) : null)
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
 * Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)`
 * list whose parameters are bare symbols or Wave-T9C constrained groups.
 */
export function xarFnHdrP(hdr: unknown): unknown {
  return (
    symbolp(hdr)
      ? true
      : (
        pairp(hdr)
          ? (
            al_truthy(xarProperListP(hdr))
              ? (
                symbolp(head(hdr))
                  ? (
                    (!(head(hdr) === null))
                      ? (
                        (!(al_eq(head(hdr), true)))
                          ? xarAllP(tail(hdr), ((x) => {
                            return (symbolp(x) ? true : xarTparamConstrainedP(x));
                          }))
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
  );
}

/**
 * Build the `lowercased parameter -> constraint names` map of a generic header tail, the single
 * source every target renderer reads Wave-T9C bounds from.
 */
export function xarHdrConstraintsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    const cs = xarTparamEltConstraints(head(xs));
    return xarHdrConstraintsLoop(tail(xs), ((cs === null) ? acc : mapPut(acc, xarTparamEltName(head(xs)), cs)));
  } else {
    return acc;
  }
}

/** Constraint map of a `def` header (empty when the declaration constrains nothing). */
export function xarHdrConstraints(hdr: unknown): unknown {
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return xarHdrConstraintsLoop(tail(hdr), new Map());
  } else {
    return new Map();
  }
}

/**
 * Constraint-name lists aligned with a declaration's value type parameters, so bound rendering
 * walks parameters and bounds in lockstep.
 */
export function xarTparamBounds(tps: unknown, cmap: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    return xarTparamBounds(tail(tps), cmap, cons(al_map_get_or(cmap, head(tps), null), acc));
  }
}

/** True when at least one of a declaration's type parameters carries a Wave-T9C constraint. */
export function xarAnyBoundsP(bounds: unknown): boolean {
  if ((bounds === null)) {
    return null;
  } else if ((!(head(bounds) === null))) {
    return true;
  } else {
    return xarAnyBoundsP(tail(bounds));
  }
}

/** Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`. */
export function xarSplitFnHdr(hdr: unknown): unknown {
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return [head(hdr), al_str(head(hdr)), xarTparamStrs(tail(hdr), null)];
  } else {
    return [hdr, (symbolp(hdr) ? al_str(hdr) : ""), null];
  }
}

/** Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering. */
export function xarStblWithTpset(stbl: unknown, tpset: unknown): unknown {
  if ((tpset === null)) {
    return stbl;
  } else {
    return mapPut(((stbl === null) ? new Map() : stbl), "__cur_tpset", tpset);
  }
}

/** Check whether a string already appears in a string list. */
export function xarStrInListP(s: string, xs: XarStrList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xarStrInListP(s, tail(xs));
  }
}

/**
 * Index one parameter's constraints by canonical trait key, preserving every parameter that carries
 * the same trait in declaration order so multi-parameter Rust call sites can pick the matching bound.
 */
export function xarBoundsAddTraits(cs: unknown, tvname: string, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else {
    return xarBoundsAddTraits(tail(cs), tvname, env, stbl, (() => {
      const k = xarResolveTraitKeyEnv(head(cs), env, stbl);
      const prev = al_map_get_or(acc, k, null);
      if (al_truthy(xarStrInListP(tvname, prev))) {
        return acc;
      } else {
        return mapPut(acc, k, xarAppendFast(prev, [tvname]));
      }
    })());
  }
}

/**
 * Walk a declaration's parameters and constraint lists in lockstep, building `trait-key -> rendered
 * parameter list`.
 */
export function xarStblBoundsMap(tps: unknown, bounds: unknown, tpset: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    const tv = al_map_get_or(tpset, head(tps), head(tps));
    const cs = ((bounds === null) ? null : head(bounds));
    return xarStblBoundsMap(tail(tps), ((bounds === null) ? null : tail(bounds)), tpset, env, stbl, ((cs === null) ? acc : xarBoundsAddTraits(cs, tv, env, stbl, acc)));
  }
}

/**
 * Attach the enclosing declaration's Wave-T9C bounds to a symbol-table copy, resolving each trait
 * name in `env` so Rust call sites qualify module-scoped trait methods as `A::m(..)` too.
 */
export function xarStblWithBoundsIn(stbl: unknown, env: unknown, tps: unknown, bounds: unknown, tpset: unknown): unknown {
  const m = xarStblBoundsMap(tps, bounds, tpset, env, stbl, new Map());
  if ((al_len(mapKeys(m)) === 0n)) {
    return stbl;
  } else {
    return mapPut(((stbl === null) ? new Map() : stbl), "__cur_bounds", m);
  }
}

/** Attach top-level Wave-T9C bounds to a symbol-table copy when no module scope is active. */
export function xarStblWithBounds(stbl: unknown, tps: unknown, bounds: unknown, tpset: unknown): unknown {
  return xarStblWithBoundsIn(stbl, null, tps, bounds, tpset);
}

/** All rendered type parameters in scope whose bound declares a trait method resolved in `env`, in declaration order. */
export function xarCurBoundTvsIn(raw: string, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const bm = stbl.get("__cur_bounds");
    if ((bm === null)) {
      return null;
    } else {
      const [tl, _mlow] = xarMethodTraitIn(raw, env, stbl);
      if ((tl === null)) {
        return null;
      } else {
        return bm.get(tl);
      }
    }
  }
}

/** All rendered type parameters in scope whose bound declares a bare trait method, in declaration order. */
export function xarCurBoundTvs(mlow: string, stbl: unknown): unknown {
  return xarCurBoundTvsIn(mlow, null, stbl);
}

/** Unambiguous rendered type parameter whose bound declares a trait method resolved in `env`, or `nil`. */
export function xarCurBoundTvIn(raw: string, env: unknown, stbl: unknown): unknown {
  const tvs = xarCurBoundTvsIn(raw, env, stbl);
  if ((pairp(tvs) && (tail(tvs) === null))) {
    return head(tvs);
  } else {
    return null;
  }
}

/** Unambiguous rendered type parameter whose bound declares a bare trait method, or `nil`. */
export function xarCurBoundTv(mlow: string, stbl: unknown): unknown {
  return xarCurBoundTvIn(mlow, null, stbl);
}

/**
 * Record typed parameter raw type expressions into `acc`, clearing untyped names so shadowing stays
 * accurate when Rust resolves trait dispatch arguments.
 */
export function xarStblPutParamTysLoop(params: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return acc;
  } else if ((symbolp(head(params)) && al_equal(stringDowncase(al_str(head(params))), "&rest"))) {
    return xarStblPutParamTysLoop(tail(params), acc);
  } else {
    const [psym, hasTy, ty, _hp, _pr] = xarSplitTypedParam(head(params));
    const k = stringDowncase(al_str(psym));
    return xarStblPutParamTysLoop(tail(params), (al_truthy(hasTy) ? mapPut(acc, k, ty) : mapPut(acc, k, null)));
  }
}

/**
 * Attach the enclosing function's parameter type expressions to `stbl` for Rust trait-call dispatch
 * and non-Clone function-argument handling.
 */
export function xarStblWithParamTys(stbl: unknown, params: unknown): unknown {
  const prev = ((stbl === null) ? new Map() : al_map_get_or(stbl, "__cur_var_tys", new Map()));
  return mapPut(((stbl === null) ? new Map() : stbl), "__cur_var_tys", xarStblPutParamTysLoop(params, prev));
}

/** Check whether a raw Alien type expression is a `(fn ...)` / `(function ...)` type (ignoring `!`). */
export function xarTyIsFnP(ty: unknown): boolean {
  return (
    pairp(ty)
      ? (
        symbolp(head(ty))
          ? (() => {
            const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
            return xarStrEq2(hn, "fn", "function");
          })()
          : null
      )
      : null
  );
}

/**
 * Extract the compile-time length of a sized vector type (`(f64-vec N)`, `(vec T N)`, `(pvec T N)`),
 * or `-1` when the type is not length-indexed.
 */
export function xarTySizedLen(ty: unknown): bigint {
  if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    if (al_truthy(xarPrimVecHeadP(hn))) {
      return xarPrimVecLen(tail(ty));
    } else if ((al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      return xarVecTailLen(tail(ty));
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/** Last element of a non-empty proper list, used to inspect the tail value of a `progn` expression. */
export function xarListLast(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if ((!pairp(tail(xs)))) {
    return head(xs);
  } else {
    return xarListLast(tail(xs));
  }
}

/**
 * Best-effort inference of a call argument's raw Alien type expression from literals, tracked
 * parameter/local types, container indexing, primitive ops, and simple conditionals.
 */
export function xarInferArgTy(arg: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else if (f64p(arg)) {
    return sym("f64");
  } else if (numberp(arg)) {
    return sym("i64");
  } else if (stringp(arg)) {
    return sym("str");
  } else if (al_eq(arg, true)) {
    return sym("bool");
  } else if ((symbolp(arg) && (!(arg === null)))) {
    const vt = stbl.get("__cur_var_tys");
    if ((vt === null)) {
      return null;
    } else {
      return vt.get(stringDowncase(al_str(arg)));
    }
  } else if ((pairp(arg) && symbolp(head(arg)))) {
    const hn = stringDowncase(al_str(head(arg)));
    const args = tail(arg);
    if (((al_equal(hn, "at") ||
        al_equal(hn, "vec-ref") ||
        al_equal(hn, "pvec-ref") ||
        al_equal(hn, "vec-get-or") ||
        al_equal(hn, "pvec-get-or") ||
        al_equal(hn, "car") ||
        al_equal(hn, "list-head-or")) &&
      pairp(args))) {
      const cty = xarInferArgTy(head(args), stbl);
      if ((pairp(cty) && symbolp(head(cty)) && pairp(tail(cty)))) {
        const [_isb, chn] = xarStripBang(stringDowncase(al_str(head(cty))));
        if ((al_equal(chn, "vec") || al_equal(chn, "pvec") || al_equal(chn, "list"))) {
          return head(tail(cty));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((al_equal(hn, "if") && pairp(args) && pairp(tail(args)))) {
      const t1 = xarInferArgTy(head(tail(args)), stbl);
      if ((!(t1 === null))) {
        return t1;
      } else if (pairp(tail(tail(args)))) {
        return xarInferArgTy(head(tail(tail(args))), stbl);
      } else {
        return null;
      }
    } else if ((al_equal(hn, "progn") && pairp(args))) {
      return xarInferArgTy(xarListLast(args), stbl);
    } else if ((al_equal(hn, "fx+") ||
      al_equal(hn, "fx-") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "fx/") ||
      al_equal(hn, "fxmod") ||
      al_equal(hn, "fxand") ||
      al_equal(hn, "fxor") ||
      al_equal(hn, "fxxor") ||
      al_equal(hn, "fxshl") ||
      al_equal(hn, "fxshr") ||
      al_equal(hn, "+") ||
      al_equal(hn, "-") ||
      al_equal(hn, "*") ||
      al_equal(hn, "/") ||
      al_equal(hn, "mod") ||
      al_equal(hn, "len") ||
      al_equal(hn, "str-len") ||
      al_equal(hn, "vec-len") ||
      al_equal(hn, "pvec-len") ||
      al_equal(hn, "int"))) {
      return sym("i64");
    } else if ((al_equal(hn, "f64+") ||
      al_equal(hn, "f64-") ||
      al_equal(hn, "f64*") ||
      al_equal(hn, "f64/") ||
      al_equal(hn, "f64-sqrt") ||
      al_equal(hn, "f64"))) {
      return sym("f64");
    } else if ((al_equal(hn, "cat") ||
      al_equal(hn, "str") ||
      al_equal(hn, "sub") ||
      al_equal(hn, "string-append") ||
      al_equal(hn, "substring"))) {
      return sym("str");
    } else if ((al_equal(hn, "not") ||
      al_equal(hn, "=") ||
      al_equal(hn, "<") ||
      al_equal(hn, ">") ||
      al_equal(hn, "<=") ||
      al_equal(hn, ">=") ||
      al_equal(hn, "fx=") ||
      al_equal(hn, "fx<") ||
      al_equal(hn, "fx>") ||
      al_equal(hn, "fx<=") ||
      al_equal(hn, "fx>=") ||
      al_equal(hn, "f64=") ||
      al_equal(hn, "f64<") ||
      al_equal(hn, "f64>") ||
      al_equal(hn, "equal") ||
      al_equal(hn, "eq") ||
      al_equal(hn, "null"))) {
      return sym("bool");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Update `__cur_var_tys` for parallel `let`/`par-let` bindings so local aliases propagate type
 * parameters and shadowed names never leak outer types.
 */
export function xarStblLetTysLoop(bnds: unknown, outerStbl: unknown, acc: unknown): unknown {
  if ((!pairp(bnds))) {
    return acc;
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const ity = (al_truthy(hasTy) ? ty : xarInferArgTy(rhs, outerStbl));
    return xarStblLetTysLoop(tail(bnds), outerStbl, mapPut(acc, stringDowncase(al_str(sym_2)), ity));
  }
}

/** Update `__cur_var_tys` sequentially for `let*` bindings. */
export function xarStblLetstarTysLoop(bnds: unknown, stbl: unknown): unknown {
  if ((!pairp(bnds))) {
    return stbl;
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const ity = (al_truthy(hasTy) ? ty : xarInferArgTy(rhs, stbl));
    const vt = al_map_get_or(stbl, "__cur_var_tys", new Map());
    const st2 = mapPut(stbl, "__cur_var_tys", mapPut(vt, stringDowncase(al_str(sym_2)), ity));
    return xarStblLetstarTysLoop(tail(bnds), st2);
  }
}

/**
 * Return an updated `stbl` carrying `let`/`par-let`/`let*` binding types when Rust trait bounds or
 * trait declarations are active, leaving `stbl` untouched otherwise.
 */
export function xarStblLetTys(stbl: unknown, bnds: unknown, isStar: boolean, lang: string): unknown {
  if ((al_equal(lang, "rust") &&
    (!(stbl === null)) &&
    (stbl.has("__cur_bounds") || stbl.has("__has_traits")))) {
    if (al_truthy(isStar)) {
      return xarStblLetstarTysLoop(bnds, stbl);
    } else {
      const vt = al_map_get_or(stbl, "__cur_var_tys", new Map());
      return mapPut(stbl, "__cur_var_tys", xarStblLetTysLoop(bnds, stbl, vt));
    }
  } else {
    return stbl;
  }
}

/** Return an updated `stbl` recording lambda parameter types when Rust trait bounds or traits are active. */
export function xarStblLambdaTys(stbl: unknown, params: unknown, lang: string): unknown {
  if ((al_equal(lang, "rust") &&
    (!(stbl === null)) &&
    (stbl.has("__cur_bounds") || stbl.has("__has_traits")))) {
    return xarStblWithParamTys(stbl, params);
  } else {
    return stbl;
  }
}

/**
 * Update `__cur_var_tys` for `mv-let`/`bind` binders: declared binder types win, then element types
 * inferred from a direct `(values ...)` (or single-value) producer, else `nil` to clear shadowed outer types.
 */
export function xarStblMvletTysLoop(vars: unknown, vals: unknown, outerStbl: unknown, acc: unknown): unknown {
  if ((!pairp(vars))) {
    return acc;
  } else {
    const [sym_2, hasTy, ty] = xarSplitLetLhs(head(vars));
    const hasV = pairp(vals);
    const ity = (al_truthy(hasTy) ? ty : (al_truthy(hasV) ? xarInferArgTy(head(vals), outerStbl) : null));
    const acc2 = (
      (symbolp(sym_2) && (!(al_equal(al_str(sym_2), "_"))))
        ? mapPut(acc, stringDowncase(al_str(sym_2)), ity)
        : acc
    );
    return xarStblMvletTysLoop(tail(vars), (al_truthy(hasV) ? tail(vals) : null), outerStbl, acc2);
  }
}

/** Return an updated `stbl` recording `mv-let`/`bind` binder types when Rust trait bounds or traits are active. */
export function xarStblMvletTys(stbl: unknown, vars: unknown, prod: unknown, lang: string): unknown {
  if ((al_equal(lang, "rust") &&
    (!(stbl === null)) &&
    (stbl.has("__cur_bounds") || stbl.has("__has_traits")) &&
    al_truthy(xarProperListP(vars)))) {
    const vals = ((pairp(prod) && symbolp(head(prod)) && al_equal(stringDowncase(al_str(head(prod))), "values")) ? tail(prod) : ((pairp(vars) && (tail(vars) === null)) ? [prod] : null));
    const vt = al_map_get_or(stbl, "__cur_var_tys", new Map());
    return mapPut(stbl, "__cur_var_tys", xarStblMvletTysLoop(vars, vals, stbl, vt));
  } else {
    return stbl;
  }
}

/** Propagate struct/ADT field types into constructor sub-patterns and clear/retype shadowed match binders. */
export function xarStblPatTysFields(args: unknown, ftys: unknown, env: unknown, stbl: unknown, vt: unknown): unknown {
  if ((!pairp(args))) {
    return vt;
  } else {
    const ft = (pairp(ftys) ? head(ftys) : null);
    const frem = (pairp(ftys) ? tail(ftys) : null);
    return xarStblPatTysFields(tail(args), frem, env, stbl, xarStblPatTysLoop(head(args), ft, env, stbl, vt));
  }
}

/** Apply `xar-stbl-pat-tys-loop` across every branch of an `(or ...)` pattern. */
export function xarStblPatTysOr(alts: unknown, hint: unknown, env: unknown, stbl: unknown, vt: unknown): unknown {
  if ((!pairp(alts))) {
    return vt;
  } else {
    return xarStblPatTysOr(tail(alts), hint, env, stbl, xarStblPatTysLoop(head(alts), hint, env, stbl, vt));
  }
}

/**
 * Record every symbol bound by `pat` in `vt`, using `hint` or resolved struct/ADT field types so shadowed
 * names never retain an outer type-parameter binding inside match guards or bodies.
 */
export function xarStblPatTysLoop(pat: unknown, hint: unknown, env: unknown, stbl: unknown, vt: unknown): unknown {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return vt;
  } else if (symbolp(pat)) {
    const nm = al_str(pat);
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
      return vt;
    } else {
      return mapPut(vt, stringDowncase(nm), hint);
    }
  } else if ((!pairp(pat))) {
    return vt;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return vt;
  } else if (symbolp(head(pat))) {
    const hn = al_str(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarStblPatTysOr(args, hint, env, stbl, vt);
    } else {
      const ftys = xarStblGetFieldTysIn(hn, env, stbl);
      return xarStblPatTysFields(args, ftys, env, stbl, vt);
    }
  } else {
    return vt;
  }
}

/** Clear the transient match-scrutinee type hint on `stbl` before descending into an inner arm or `recv-match`. */
export function xarStblClearMatchScrut(stbl: unknown): unknown {
  if (((!(stbl === null)) && stbl.has("__cur_match_scrut_ty"))) {
    return mapPut(stbl, "__cur_match_scrut_ty", null);
  } else {
    return stbl;
  }
}

/**
 * Return an updated `stbl` carrying pattern binder types for a `match`/`recv-match` arm when Rust trait
 * bounds or traits are active.
 */
export function xarStblPatTys(stbl: unknown, pat: unknown, env: unknown, lang: string): unknown {
  if ((al_equal(lang, "rust") &&
    (!(stbl === null)) &&
    (stbl.has("__cur_bounds") || stbl.has("__has_traits")))) {
    const hint = stbl.get("__cur_match_scrut_ty");
    const vt = al_map_get_or(stbl, "__cur_var_tys", new Map());
    const st2 = mapPut(stbl, "__cur_var_tys", xarStblPatTysLoop(pat, hint, env, stbl, vt));
    return xarStblClearMatchScrut(st2);
  } else {
    return stbl;
  }
}

/** Collect all parameter indices of a trait method whose declared type is the trait's type variable. */
export function xarTraitDispatchIdxsLoop(params: unknown, tyvar: string, i: bigint, acc: unknown): unknown {
  if ((!pairp(params))) {
    return reverse(acc);
  } else {
    const [_ps, hasTy, ty] = xarSplitTypedItem(head(params));
    return xarTraitDispatchIdxsLoop(tail(params), tyvar, al_wrap((i + 1n)), (
      (al_truthy(hasTy) && symbolp(ty) && al_equal(stringDowncase(al_str(ty)), tyvar))
        ? cons(i, acc)
        : acc
    ));
  }
}

/** All parameter indices of trait method `mlow` declared with the trait's implementing type variable. */
export function xarTraitDispatchIdxs(mlow: string, tf: unknown): unknown {
  if ((tf === null)) {
    return [0n];
  } else {
    const [_tr, tyvar] = xarTraitHdr(tf);
    const decls = xarFilter(xarTraitMethods(tf), ((d) => {
      return al_equal(stringDowncase(al_str(head(d))), mlow);
    }));
    if (((decls === null) || al_equal(tyvar, ""))) {
      return null;
    } else {
      return xarTraitDispatchIdxsLoop(head(tail(head(decls))), tyvar, 0n, null);
    }
  }
}

/** Resolve an inferred raw type expression to a matching rendered type parameter in `tvs`, or `nil`. */
export function xarTyMatchBoundTv(aty: unknown, tpset: unknown, tvs: XarStrList): unknown {
  if ((symbolp(aty) && (!(tpset === null)))) {
    const [_isb, nm] = xarStripBang(stringDowncase(al_str(aty)));
    const tv = tpset.get(nm);
    if ((stringp(tv) && al_truthy(xarStrInListP(tv, tvs)))) {
      return tv;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Pick the qualifying Rust type parameter by checking the trait method's dispatch argument indices. */
export function xarRustPickTvFromIdxs(idxs: unknown, args: unknown, nargs: bigint, tpset: unknown, tvs: XarStrList, stbl: unknown): unknown {
  if ((idxs === null)) {
    return null;
  } else {
    const idx = head(idxs);
    if (((idx >= 0n) && (idx < nargs))) {
      const hit = xarTyMatchBoundTv(xarInferArgTy(nth(idx, args), stbl), tpset, tvs);
      if ((!(hit === null))) {
        return hit;
      } else {
        return xarRustPickTvFromIdxs(tail(idxs), args, nargs, tpset, tvs, stbl);
      }
    } else {
      return xarRustPickTvFromIdxs(tail(idxs), args, nargs, tpset, tvs, stbl);
    }
  }
}

/** Fallback scan across all call arguments when no trait dispatch index matched. */
export function xarRustPickTvFromArgs(args: unknown, tpset: unknown, tvs: XarStrList, stbl: unknown): unknown {
  if ((!pairp(args))) {
    return null;
  } else {
    const hit = xarTyMatchBoundTv(xarInferArgTy(head(args), stbl), tpset, tvs);
    if ((!(hit === null))) {
      return hit;
    } else {
      return xarRustPickTvFromArgs(tail(args), tpset, tvs, stbl);
    }
  }
}

/** True when a call argument is a concrete literal or carries a known non-type-parameter type. */
export function xarRustArgIsConcreteP(arg: unknown, tpset: unknown, stbl: unknown): boolean {
  if ((numberp(arg) || f64p(arg) || stringp(arg) || (arg === null) || al_eq(arg, true))) {
    return true;
  } else {
    const aty = xarInferArgTy(arg, stbl);
    if ((aty === null)) {
      return null;
    } else if (symbolp(aty)) {
      const [_isb, nm] = xarStripBang(stringDowncase(al_str(aty)));
      return (al_bool((tpset === null)) || al_bool((!tpset.has(nm))));
    } else {
      return true;
    }
  }
}

/** True when any trait-dispatch argument at indices `idxs` is concrete rather than a type parameter. */
export function xarRustAnyIdxConcreteP(idxs: unknown, args: unknown, nargs: bigint, tpset: unknown, stbl: unknown): boolean {
  if ((idxs === null)) {
    return null;
  } else {
    const idx = head(idxs);
    if (((idx >= 0n) && (idx < nargs) && al_truthy(xarRustArgIsConcreteP(nth(idx, args), tpset, stbl)))) {
      return true;
    } else {
      return xarRustAnyIdxConcreteP(tail(idxs), args, nargs, tpset, stbl);
    }
  }
}

/**
 * Pick the Rust type parameter (`A`, `B`, ...) that qualifies a trait-method call site resolved in `env`
 * from its actual dispatch arguments, or `nil` when the call should stay unqualified.
 */
export function xarRustCallBoundTvIn(raw: string, args: unknown, env: unknown, stbl: unknown): unknown {
  const tvs = xarCurBoundTvsIn(raw, env, stbl);
  if ((tvs === null)) {
    return null;
  } else {
    const [tl, mlow] = xarMethodTraitIn(raw, env, stbl);
    const tpset = xarEffTpset(null, stbl);
    const tf = ((tl === null) ? null : xarTraitFormOf(tl, stbl));
    const idxs = xarTraitDispatchIdxs(mlow, tf);
    const nargs = xarProperListLen(args);
    const hit = xarRustPickTvFromIdxs(idxs, args, nargs, tpset, tvs, stbl);
    if ((!(hit === null))) {
      return hit;
    } else if ((tail(tvs) === null)) {
      if (al_truthy(xarRustAnyIdxConcreteP(idxs, args, nargs, tpset, stbl))) {
        return null;
      } else {
        return head(tvs);
      }
    } else {
      return xarRustPickTvFromArgs(args, tpset, tvs, stbl);
    }
  }
}

/** Pick the Rust type parameter qualifying a bare trait-method call site without module context. */
export function xarRustCallBoundTv(raw: string, args: unknown, stbl: unknown): unknown {
  return xarRustCallBoundTvIn(raw, args, null, stbl);
}

/**
 * Prepare arguments for a Rust bound-qualified trait call: borrow `(fn ...)`-typed identifiers with
 * `&` (since `impl Fn` is not `Clone` and `&F` implements `Fn`), and `.clone()` other identifiers.
 */
export function xarRustCloneBoundArgsTyped(rawArgs: unknown, vals: unknown, stbl: unknown, acc: XarStrList): XarStrList {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const v = head(vals);
    const hasRaw = pairp(rawArgs);
    const r = (al_truthy(hasRaw) ? head(rawArgs) : null);
    const rrem = (al_truthy(hasRaw) ? tail(rawArgs) : null);
    const out = (
      al_truthy(xarIdentLikeP(v))
        ? (
          (al_truthy(hasRaw) && al_truthy(xarTyIsFnP(xarInferArgTy(r, stbl))))
            ? ("&" + v)
            : (v + ".clone()")
        )
        : v
    );
    return xarRustCloneBoundArgsTyped(rrem, tail(vals), stbl, cons(out, acc));
  }
}

/**
 * Convert concrete `str` arguments to owned `String` (`.to_string()`) on unqualified Rust trait-method
 * forwarder calls, matching `impl Trait for String` when Alien string literals or locals render as `&str`.
 */
export function xarRustCoerceTraitStrArgs(rawArgs: unknown, vals: unknown, stbl: unknown, acc: XarStrList): XarStrList {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const v = head(vals);
    const hasRaw = pairp(rawArgs);
    const r = (al_truthy(hasRaw) ? head(rawArgs) : null);
    const rrem = (al_truthy(hasRaw) ? tail(rawArgs) : null);
    const out = (
      (al_truthy(hasRaw) && al_eq(xarInferArgTy(r, stbl), sym("str")))
        ? (xarWrapRecv(v) + ".to_string()")
        : v
    );
    return xarRustCoerceTraitStrArgs(rrem, tail(vals), stbl, cons(out, acc));
  }
}

/**
 * Attach the enclosing function's declared `!e` effect-variable set to an immutable symbol table copy, so a type
 * application on an imported or otherwise unresolved constructor (`(ExtRouter !e)`) still erases its effect
 * argument instead of leaking an undeclared target type parameter.
 */
export function xarStblWithEvset(stbl: unknown, evset: unknown): unknown {
  if ((evset === null)) {
    return stbl;
  } else {
    return mapPut(((stbl === null) ? new Map() : stbl), "__cur_evset", evset);
  }
}

/** Attach the enclosing declaration's value type-parameter set and `!e` effect-variable set to `stbl`. */
export function xarStblWithHdrParams(stbl: unknown, tpset: unknown, tparams: unknown): unknown {
  const [_vtps, evars] = xarPartitionTparams(tparams);
  const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
  return xarStblWithEvset(xarStblWithTpset(stbl, tpset), evset);
}

/** Resolve the enclosing function's effect-variable set from the symbol table's scoped slot. */
export function xarCurEvset(stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    return stbl.get("__cur_evset");
  }
}

/** Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot. */
export function xarEffTpset(tpset: unknown, stbl: unknown): unknown {
  if ((!(tpset === null))) {
    return tpset;
  } else if ((stbl === null)) {
    return null;
  } else {
    return stbl.get("__cur_tpset");
  }
}

/** Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`. */
export function xarStblRustDyn(stbl: unknown, lang: unknown): unknown {
  if (al_equal(lang, "rust")) {
    return mapPut(((stbl === null) ? new Map() : stbl), "__rust_dyn_fn", true);
  } else {
    return stbl;
  }
}

/** Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters. */
export function xarTparamFresh(base: string, k: bigint, taken: XarStrSet): string {
  const cand = (base + al_str(k));
  if (taken.has(cand)) {
    return xarTparamFresh(base, al_wrap((k + 1n)), taken);
  } else {
    return cand;
  }
}

/** Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map. */
export function xarDisambigTparamsLoop(tps: unknown, kw: unknown, isGo: unknown, taken: unknown, accVs: unknown, tpmap: unknown): unknown {
  if ((tps === null)) {
    return [reverse(accVs), tpmap];
  } else {
    const tp = head(tps);
    const base = (al_truthy(isGo) ? xarGoPascalIdent(tp, kw) : xarPascalIdent(tp, kw));
    const chosen = (taken.has(base) ? xarTparamFresh(base, 2n, taken) : base);
    const ntaken = mapPut(taken, chosen, true);
    const ntpmap = (tpmap.has(tp) ? tpmap : mapPut(tpmap, tp, chosen));
    return xarDisambigTparamsLoop(tail(tps), kw, isGo, ntaken, cons(chosen, accVs), ntpmap);
  }
}

/** Return true if a lowercased generic header parameter is a `!`-prefixed effect variable (e.g. `!e`). */
export function xarEffVarStrP(s: string): boolean {
  return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
}

/** Tail-recursively partition generic header parameters into value type parameters and `!`-prefixed effect variables. */
export function xarPartitionTparamsLoop(tps: unknown, accT: unknown, accE: unknown): unknown {
  if ((tps === null)) {
    return [reverse(accT), reverse(accE)];
  } else {
    const tp = head(tps);
    if (al_truthy(xarEffVarStrP(tp))) {
      return xarPartitionTparamsLoop(tail(tps), accT, cons(tp, accE));
    } else {
      return xarPartitionTparamsLoop(tail(tps), cons(tp, accT), accE);
    }
  }
}

/** Split a generic header parameter list into `(values value-tparams effect-vars)` preserving declaration order. */
export function xarPartitionTparams(tps: unknown): unknown {
  return xarPartitionTparamsLoop(tps, null, null);
}

/** Value (non-effect) parameters of a declared type header, the arity a target type application carries. */
export function xarValueTparams(tps: unknown): unknown {
  const [vtps, _evs] = xarPartitionTparams(tps);
  return vtps;
}

/**
 * Recognize a `(trait (Ord a) (m (params) -> R) ...)` declaration, the Wave-T9C trait form whose
 * header names the trait and its single implementing type variable.
 */
export function xarTraitFormP(f: unknown): boolean {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            al_equal(al_str(head(f)), "trait")
              ? (
                (xarProperListLen(f) >= 2n)
                  ? (
                    symbolp(head(tail(f)))
                      ? true
                      : (
                        pairp(head(tail(f)))
                          ? (al_truthy(xarProperListP(head(tail(f)))) ? symbolp(head(head(tail(f)))) : null)
                          : null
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
}

/**
 * Split a trait header into `(values raw-name tyvar-low)`, where the type variable is `""` for the
 * bare `(trait Name ...)` spelling.
 */
export function xarTraitHdr(f: unknown): unknown {
  const h = head(tail(f));
  if (symbolp(h)) {
    return [al_str(h), ""];
  } else {
    return [al_str(head(h)), (pairp(tail(h)) ? stringDowncase(al_str(head(tail(h)))) : "")];
  }
}

/**
 * Recognize a Wave-T11 default method `(def m (params) [-> R] body...)` inside a trait body (also
 * spelled `def-`, `defun` or `defun-local`), the shape whose body every impl omitting `m` reaches;
 * a header with no body after its `-> R` marker is a declaration, not a default.
 */
export function xarTraitDefaultDefP(d: unknown): boolean {
  return (
    pairp(d)
      ? (
        symbolp(head(d))
          ? (
            al_truthy(al_or(
              xarStrEq2(al_str(head(d)), "def", "def-"),
              () => xarStrEq2(al_str(head(d)), "defun", "defun-local")
            ))
              ? (
                al_truthy(xarProperListP(d))
                  ? (
                    (xarProperListLen(d) >= 4n)
                      ? (
                        symbolp(head(tail(d)))
                          ? (
                            al_truthy(xarProperListP(head(tail(tail(d)))))
                              ? (() => {
                                const rest = tail(tail(tail(d)));
                                if ((symbolp(head(rest)) && al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")))) {
                                  return al_bool((xarProperListLen(rest) >= 3n));
                                } else {
                                  return true;
                                }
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
}

/**
 * Recognize a bodyless `(def m (params) -> R)` inside a trait: a required method declaration spelled
 * with a definition head, never a default.
 */
export function xarTraitBodylessDefP(d: unknown): boolean {
  return (
    pairp(d)
      ? (
        symbolp(head(d))
          ? (
            al_truthy(al_or(
              xarStrEq2(al_str(head(d)), "def", "def-"),
              () => xarStrEq2(al_str(head(d)), "defun", "defun-local")
            ))
              ? (
                al_truthy(xarProperListP(d))
                  ? (
                    (xarProperListLen(d) >= 3n)
                      ? (
                        symbolp(head(tail(d)))
                          ? (
                            al_truthy(xarProperListP(head(tail(tail(d)))))
                              ? al_bool((!al_truthy(xarTraitDefaultDefP(d))))
                              : null
                          )
                          : null
                      )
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

/** Recognize the `:super` keyword that introduces a trait's supertrait header or header list. */
// local
function xarSuperKwP(x: unknown): boolean {
  return (symbolp(x) && al_equal(stringDowncase(al_str(x)), ":super"));
}

/** Recognize a renderer-internal `(:alien-... ...)` marker entry, which is never a trait method. */
export function xarT11MarkerP(d: unknown): boolean {
  return (
    pairp(d)
      ? (
        symbolp(head(d))
          ? (() => {
            const s = al_str(head(d));
            return (al_bool((al_len(s) > 7n)) && al_equal(al_sub(s, 0n, 7n), ":alien-"));
          })()
          : null
      )
      : null
  );
}

/**
 * Declaration-shaped view `(m (params) -> R)` of a default method, so signature consumers treat
 * defaulted and required methods alike.
 */
export function xarDefaultAsDecl(d: unknown): unknown {
  const rest = tail(tail(tail(d)));
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")) &&
    pairp(tail(rest)))) {
    return [head(tail(d)), head(tail(tail(d))), head(rest), head(tail(rest))];
  } else {
    return [head(tail(d)), head(tail(tail(d)))];
  }
}

/**
 * Walk a trait body collecting method headers: skip `:super` and its operand and internal markers,
 * turn default definitions into declaration headers, and drop malformed entries.
 */
// local
function xarTraitItemsLoop(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else if (al_truthy(xarSuperKwP(head(xs)))) {
    return xarTraitItemsLoop((pairp(tail(xs)) ? tail(tail(xs)) : null), acc);
  } else if (al_truthy(xarTraitDefaultDefP(head(xs)))) {
    return xarTraitItemsLoop(tail(xs), cons(xarDefaultAsDecl(head(xs)), acc));
  } else if (al_truthy(xarT11MarkerP(head(xs)))) {
    return xarTraitItemsLoop(tail(xs), acc);
  } else if (al_truthy(xarTraitBodylessDefP(head(xs)))) {
    return xarTraitItemsLoop(tail(xs), cons(xarDefaultAsDecl(head(xs)), acc));
  } else {
    const d = head(xs);
    return xarTraitItemsLoop(tail(xs), (
      (pairp(d) &&
        symbolp(head(d)) &&
        al_truthy(xarProperListP(d)) &&
        (xarProperListLen(d) >= 2n) &&
        (!(al_truthy(xarStrEq2(al_str(head(d)), "def", "def-")))) &&
        (!(al_truthy(xarStrEq2(al_str(head(d)), "defun", "defun-local")))))
        ? cons(d, acc)
        : acc
    ));
  }
}

/** Method declaration headers of a trait (required and defaulted alike), in source order. */
export function xarTraitMethods(f: unknown): unknown {
  return xarTraitItemsLoop(tail(tail(f)), null);
}

/** Default method definitions of a trait (`(def m ...)` entries with real bodies), in source order. */
export function xarTraitDefaults(f: unknown): unknown {
  return xarFilter(tail(tail(f)), ((d) => {
    return xarTraitDefaultDefP(d);
  }));
}

/** Lowercased names of a trait's default methods. */
export function xarTraitDefaultLows(f: unknown): unknown {
  return xarMapList(xarTraitDefaults(f), ((d) => {
    return stringDowncase(al_str(head(tail(d))));
  }));
}

/** Find the operand following `:super` in a trait body, or `nil` when the trait has no supertraits. */
// local
function xarTraitSuperArg(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if ((al_truthy(xarSuperKwP(head(xs))) && pairp(tail(xs)))) {
    return head(tail(xs));
  } else {
    return xarTraitSuperArg(tail(xs));
  }
}

/**
 * Supertrait headers of a trait: `:super (Eq a)` yields one header and `:super ((Eq a) (Show a))`
 * a list of them; anything else yields none.
 */
export function xarTraitSupers(f: unknown): unknown {
  const x = xarTraitSuperArg(tail(tail(f)));
  if ((pairp(x) && symbolp(head(x)))) {
    return [x];
  } else if ((pairp(x) &&
    al_truthy(xarProperListP(x)) &&
    al_truthy(xarAllP(x, ((h) => {
      return (pairp(h) && symbolp(head(h)));
    }))))) {
    return x;
  } else {
    return null;
  }
}

/** Raw supertrait names of a trait (`Eq`, `Show`), the spellings bounds and extends clauses use. */
export function xarTraitSuperRaws(f: unknown): unknown {
  return xarMapList(xarTraitSupers(f), ((h) => {
    return al_str(head(h));
  }));
}

/**
 * Transitive supertrait closure of a trait, breadth first and deduplicated, resolving each
 * supertrait through `lookup` (a `tlow -> trait-form` function); a cycle cannot loop.
 */
export function xarTraitSuperClosure(f: unknown, lookup: unknown): unknown {
  return xarSuperClosureLoop(xarTraitSuperRaws(f), lookup, new Map(), null);
}

/** Worklist step of `xar-trait-super-closure`. */
// local
function xarSuperClosureLoop(todo: unknown, lookup: unknown, seen: unknown, acc: unknown): unknown {
  if ((todo === null)) {
    return reverse(acc);
  } else if (seen.has(stringDowncase(head(todo)))) {
    return xarSuperClosureLoop(tail(todo), lookup, seen, acc);
  } else {
    const r = head(todo);
    const tf = lookup(stringDowncase(r));
    const more = ((tf === null) ? null : xarTraitSuperRaws(tf));
    return xarSuperClosureLoop(xarAppendFast(tail(todo), more), lookup, mapPut(seen, stringDowncase(r), true), cons(r, acc));
  }
}

/**
 * Drop the `&rest` marker from a parameter list, keeping the typed tail parameter itself, so trait
 * signatures and generated forwarders never declare a phantom parameter for the marker.
 */
export function xarStripRestMarker(params: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return reverse(acc);
  } else if ((symbolp(head(params)) && al_equal(stringDowncase(al_str(head(params))), "&rest"))) {
    return xarStripRestMarker(tail(params), acc);
  } else {
    return xarStripRestMarker(tail(params), cons(head(params), acc));
  }
}

/**
 * Split a trait method header into `(values raw-name params has-ret ret-expr)`, reading the `-> R`
 * marker the declaration shares with `def`.
 */
export function xarTraitMethodParts(d: unknown): unknown {
  const raw = al_str(head(d));
  const params = xarStripRestMarker(head(tail(d)), null);
  const rest = tail(tail(d));
  const hasRet = (
    pairp(rest)
      ? (
        symbolp(head(rest))
          ? (al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")) ? pairp(tail(rest)) : null)
          : null
      )
      : null
  );
  return [raw, params, hasRet, (al_truthy(hasRet) ? head(tail(rest)) : null)];
}

/**
 * Recognize an `(impl (Ord i64) (def m ...) ...)` declaration (Wave-T9C) or its parameterized
 * Wave-T11 form `(impl ((a Ord)) (Ord (list a)) ...)` binding one trait to a generic type.
 */
export function xarImplFormP(f: unknown): boolean {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            al_equal(al_str(head(f)), "impl")
              ? (
                (xarProperListLen(f) >= 2n)
                  ? (
                    pairp(head(tail(f)))
                      ? (
                        al_truthy(xarProperListP(head(tail(f))))
                          ? (
                            symbolp(head(head(tail(f))))
                              ? pairp(tail(head(tail(f))))
                              : (
                                al_truthy(xarImplConsShapeP(head(tail(f))))
                                  ? (
                                    pairp(tail(tail(f)))
                                      ? (
                                        pairp(head(tail(tail(f))))
                                          ? (
                                            al_truthy(xarProperListP(head(tail(tail(f)))))
                                              ? (symbolp(head(head(tail(tail(f))))) && pairp(tail(head(tail(tail(f))))))
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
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
}

/** Recognize the Wave-T11 constraint list `((a Ord) (b))` that opens a parameterized impl. */
export function xarImplConsShapeP(x: unknown): boolean {
  return (
    pairp(x)
      ? (
        al_truthy(xarProperListP(x))
          ? xarAllP(x, ((c) => {
            return (
              pairp(c)
                ? (
                  symbolp(head(c))
                    ? (
                      al_truthy(xarProperListP(c))
                        ? xarAllP(tail(c), ((s) => {
                          return symbolp(s);
                        }))
                        : null
                    )
                    : null
                )
                : null
            );
          }))
          : null
      )
      : null
  );
}

/** True for a parameterized impl `(impl ((a Ord)) (Ord (list a)) ...)`. */
export function xarImplParamP(f: unknown): boolean {
  return pairp(head(head(tail(f))));
}

/** Header `(Trait Type)` of an impl, skipping the constraint list of a parameterized impl. */
// local
function xarImplHdrForm(f: unknown): unknown {
  if (al_truthy(xarImplParamP(f))) {
    return head(tail(tail(f)));
  } else {
    return head(tail(f));
  }
}

/** Constraint list `((a Ord) ...)` of a parameterized impl, or `nil` for a concrete one. */
export function xarImplCons(f: unknown): unknown {
  if (al_truthy(xarImplParamP(f))) {
    return head(tail(f));
  } else {
    return null;
  }
}

/** Split an impl header into `(values trait-raw type-expr)`. */
export function xarImplHdr(f: unknown): unknown {
  const h = xarImplHdrForm(f);
  return [al_str(head(h)), head(tail(h))];
}

/** Member `def` forms of an impl, ignoring anything that is not a well-formed definition. */
export function xarImplMembers(f: unknown): unknown {
  return xarFilter((al_truthy(xarImplParamP(f)) ? tail(tail(tail(f))) : tail(tail(f))), ((d) => {
    return (
      pairp(d)
        ? (
          symbolp(head(d))
            ? (
              al_truthy(al_or(
                xarStrEq2(al_str(head(d)), "def", "def-"),
                () => xarStrEq2(al_str(head(d)), "defun", "defun-local")
              ))
                ? ((xarProperListLen(d) >= 3n) ? xarFnHdrP(head(tail(d))) : null)
                : null
            )
            : null
        )
        : null
    );
  }));
}

/**
 * Flatten a type expression into a lowercase dashed label resolved in `env`/`stbl`, qualifying
 * any inline-module type with its owning module (`Pt` inside `module m` -> `"m-pt"`, `geo/Color`
 * -> `"geo-color"`) so impl-record labels never collide across modules defining same-named types.
 */
export function xarTyExprLabelIn(ty: unknown, env: unknown, stbl: unknown): string {
  if (symbolp(ty)) {
    const raw = al_str(ty);
    if (((env === null) || (stbl === null))) {
      return stringDowncase(raw);
    } else {
      const [tmod, mem] = xarResolveModSym(raw, true, env, stbl);
      if ((tmod === null)) {
        return stringDowncase(raw);
      } else {
        return (xarSlashToDash(tmod) + "-" + stringDowncase(mem));
      }
    }
  } else if ((ty === null)) {
    return "nil";
  } else if (pairp(ty)) {
    return stringJoin(
      xarMapList(ty, ((x) => {
        return xarTyExprLabelIn(x, env, stbl);
      })),
      "-"
    );
  } else {
    return stringDowncase(al_str(ty));
  }
}

/**
 * Flatten a type expression into a lowercase dashed label (`i64`, `point`, `list-i64`) used to build
 * per-impl function and type names that stay injective across impls of one trait.
 */
export function xarTyExprLabel(ty: unknown): string {
  if (symbolp(ty)) {
    return stringDowncase(al_str(ty));
  } else if ((ty === null)) {
    return "nil";
  } else if (pairp(ty)) {
    return stringJoin(
      xarMapList(ty, ((x) => {
        return xarTyExprLabel(x);
      })),
      "-"
    );
  } else {
    return stringDowncase(al_str(ty));
  }
}

/**
 * Map a label's bytes to identifier-safe characters, turning separators into `_` so impl labels are
 * legal names in every target.
 */
export function xarLabelIdentLoop(s: string, i: bigint, n: bigint, acc: XarStrList): string {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    return xarLabelIdentLoop(s, al_wrap((i + 1n)), n, cons(
      (
        (((c >= 48n) && (c <= 57n)) || ((c >= 65n) && (c <= 90n)) || ((c >= 97n) && (c <= 122n)))
          ? al_sub(s, i, al_wrap((i + 1n)))
          : "_"
      ),
      acc
    ));
  }
}

/** Identifier-safe spelling of a label built from a type expression. */
export function xarLabelIdent(s: string): string {
  return xarLabelIdentLoop(s, 0n, al_len(s), null);
}

/** Module prefix of a canonical slash-qualified key (`"m/ord"` -> `"m"`), or `nil` for a bare key. */
export function xarKeyMod(k: string): unknown {
  const n = al_len(k);
  const sl = xarLastSlashLoop(k, 0n, n, -1n);
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
    return al_sub(k, 0n, sl);
  } else {
    return null;
  }
}

/** Unqualified base segment of a canonical key (`"m/ord"` -> `"ord"`, `"ord"` -> `"ord"`). */
export function xarKeyBase(k: string): string {
  const n = al_len(k);
  const sl = xarLastSlashLoop(k, 0n, n, -1n);
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
    return al_sub(k, al_wrap((sl + 1n)), n);
  } else {
    return k;
  }
}

/** Replace `/` bytes with `-` in a canonical trait key so cross-module impl helper names stay bare identifiers. */
export function xarSlashToDashLoop(s: string, i: bigint, n: bigint, acc: XarStrList): string {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarSlashToDashLoop(s, al_wrap((i + 1n)), n, cons(((al_at(s, i) === 47n) ? "-" : al_sub(s, i, al_wrap((i + 1n)))), acc));
  }
}

/** Dash-separated spelling of a canonical trait key (`"m/ord"` -> `"m-ord"`). */
export function xarSlashToDash(s: string): string {
  return xarSlashToDashLoop(s, 0n, al_len(s), null);
}

/**
 * Dashed base name of one impl (`ord-i64` in its declaring module, `m-ord-box` for cross-module impls),
 * the stem every target derives its impl function names from.
 */
export function xarImplBaseRawIn(tkey: string, implMod: unknown, ty: unknown): string {
  const tmod = xarKeyMod(tkey);
  const tbase = xarKeyBase(tkey);
  const tstem = (((tmod === null) || al_equal(tmod, implMod)) ? tbase : xarSlashToDash(tkey));
  return (tstem + "-" + xarTyExprLabel(ty));
}

/** Dashed base name of one impl without module context (`ord-i64`). */
export function xarImplBaseRaw(traitRaw: unknown, ty: unknown): string {
  return (stringDowncase(traitRaw) + "-" + xarTyExprLabel(ty));
}

/**
 * Rewrite one impl member into a uniquely named top-level `def` (`cmp` -> `ord-i64-cmp`) so the
 * ordinary function renderers emit its body and targets without overloading keep distinct names.
 * A parameterized impl's constraints become the member's constrained generic header.
 */
export function xarImplMemberRename(base: unknown, d: unknown, cs: unknown): unknown {
  const hdr = head(tail(d));
  const mraw = (symbolp(hdr) ? al_str(hdr) : al_str(head(hdr)));
  const nsym = stringToSymbol((base + "-" + stringDowncase(mraw)));
  const own = (symbolp(hdr) ? null : tail(hdr));
  const tps = xarAppendFast(cs, own);
  const nhdr = ((tps === null) ? nsym : cons(nsym, tps));
  return cons(head(d), cons(nhdr, tail(tail(d))));
}

/**
 * Give an impl member the impl's constrained generic header while keeping its source name, the shape
 * overloading targets (C++20) and Rust impl items render a parameterized impl member from.
 */
export function xarImplMemberGeneric(d: unknown, cs: unknown): unknown {
  if ((cs === null)) {
    return d;
  } else {
    const hdr = head(tail(d));
    const own = (symbolp(hdr) ? null : tail(hdr));
    const nm = (symbolp(hdr) ? hdr : head(hdr));
    return cons(head(d), cons(cons(nm, xarAppendFast(cs, own)), tail(tail(d))));
  }
}

/** Method name of an impl member as written in the source. */
export function xarImplMemberName(d: unknown): string {
  const hdr = head(tail(d));
  if (symbolp(hdr)) {
    return al_str(hdr);
  } else {
    return al_str(head(hdr));
  }
}

/** All renamed member definitions of an impl using canonical trait key `tkey` and enclosing module `impl-mod`. */
export function xarImplRenamedMembersIn(f: unknown, tkey: string, implMod: unknown): unknown {
  const [_traw, ty] = xarImplHdr(f);
  const base = xarImplBaseRawIn(tkey, implMod, ty);
  const cs = xarImplCons(f);
  return xarMapList(xarImplMembers(f), ((d) => {
    return xarImplMemberRename(base, d, cs);
  }));
}

/** All renamed member definitions of an impl without module context. */
export function xarImplRenamedMembers(f: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const base = xarImplBaseRaw(traw, ty);
  return xarMapList(xarImplMembers(f), ((d) => {
    return xarImplMemberRename(base, d, xarImplCons(f));
  }));
}

/**
 * Parameter symbols of a definition's parameter list, the argument names a synthesized forwarder
 * passes straight through.
 */
export function xarParamSyms(params: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return reverse(acc);
  } else {
    const [psym, _ht, _ty] = xarSplitTypedItem(head(params));
    return xarParamSyms(tail(params), cons(psym, acc));
  }
}

/**
 * Build the synthesized `(def cmp (params) -> R (ord-i64-cmp x y))` forwarder for one trait method
 * with a single impl record, qualifying the callee with the impl's module when it differs from the trait's module.
 */
export function xarMakeForwarderDefIn(mlow: string, tkey: string, rec: unknown): unknown {
  const impl = xarImplRecForm(rec);
  const imod = xarImplRecMod(rec);
  const tmod = xarKeyMod(tkey);
  const [_traw, ty] = xarImplHdr(impl);
  const d = head(xarFilter(xarImplMembers(impl), ((m) => {
    return al_equal(stringDowncase(xarImplMemberName(m)), mlow);
  })));
  const fnBase = (xarImplBaseRawIn(tkey, imod, ty) + "-" + mlow);
  const fn = stringToSymbol((((!(imod === null)) && (!(al_equal(imod, tmod)))) ? (imod + "/" + fnBase) : fnBase));
  const [params, hasRet, ret] = xarDefSigParts(d);
  const call = cons(fn, xarParamSyms(params, null));
  if (al_truthy(hasRet)) {
    return [sym("def"), stringToSymbol(mlow), params, stringToSymbol("->"), ret, call];
  } else {
    return [sym("def"), stringToSymbol(mlow), params, call];
  }
}

/** Build a synthesized forwarder definition for a bare impl form without module context. */
export function xarMakeForwarderDef(mlow: string, impl: unknown): unknown {
  return xarMakeForwarderDefIn(mlow, (() => {
    const [traw, _ty] = xarImplHdr(impl);
    return stringDowncase(traw);
  })(), [impl, null, new Map(), new Map()]);
}

/**
 * Collect one synthesized forwarder per trait method that exactly one impl provides and that the
 * trait owns in its module.
 */
export function xarTraitFwdDefsLoop(mlows: unknown, tkey: unknown, recs: unknown, stbl: unknown, acc: unknown): unknown {
  if ((mlows === null)) {
    return reverse(acc);
  } else {
    const mlow = head(mlows);
    const defs = xarFilter(recs, ((r) => {
      return xarImplHasMemberP(xarImplRecForm(r), mlow);
    }));
    return xarTraitFwdDefsLoop(tail(mlows), tkey, recs, stbl, (
      ((defs === null) ||
        (!(tail(defs) === null)) ||
        (!(al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl)))))
        ? acc
        : cons(xarMakeForwarderDefIn(mlow, tkey, head(defs)), acc)
    ));
  }
}

/** Synthesized monomorphic forwarder definitions of a trait. */
export function xarTraitForwarderDefs(tkey: string, stbl: unknown): unknown {
  const tf = xarTraitFormOf(tkey, stbl);
  const recs = xarTraitImplRecs(tkey, stbl);
  return xarTraitFwdDefsLoop(xarTraitMethodLows(tf, xarTraitImpls(tkey, stbl)), tkey, recs, stbl, null);
}

/**
 * Collect one synthesized definition per trait method that several impls provide, so the name and
 * arity of a dispatching forwarder are registered even where its clauses are emitted by hand.
 */
export function xarTraitDispDefsLoop(mlows: unknown, tkey: unknown, recs: unknown, stbl: unknown, acc: unknown): unknown {
  if ((mlows === null)) {
    return reverse(acc);
  } else {
    const mlow = head(mlows);
    const defs = xarFilter(recs, ((r) => {
      return xarImplHasMemberP(xarImplRecForm(r), mlow);
    }));
    return xarTraitDispDefsLoop(tail(mlows), tkey, recs, stbl, (
      ((defs === null) ||
        (tail(defs) === null) ||
        (!(al_truthy(xarTraitOwnsMethodP(tkey, mlow, stbl)))))
        ? acc
        : cons(xarMakeForwarderDefIn(mlow, tkey, head(defs)), acc)
    ));
  }
}

/** Synthesized definitions standing in for a trait's multi-impl dispatchers. */
export function xarTraitDispatchDefs(tkey: string, stbl: unknown): unknown {
  const tf = xarTraitFormOf(tkey, stbl);
  const recs = xarTraitImplRecs(tkey, stbl);
  return xarTraitDispDefsLoop(xarTraitMethodLows(tf, xarTraitImpls(tkey, stbl)), tkey, recs, stbl, null);
}

/**
 * Return `(values impl-member-defs forwarder-defs)` for an impl resolved under canonical trait key `tkey`
 * and enclosing module `impl-mod`, so callers register impl helpers in `impl-mod` and forwarders in `tmod`.
 */
export function xarImplExpansionPartsIn(f: unknown, tkey: string, implMod: unknown, stbl: unknown): unknown {
  const mems = xarImplRenamedMembersIn(f, tkey, implMod);
  const recs = xarTraitImplRecs(tkey, stbl);
  const fwds = (
    al_truthy(xarImplIsLastRecP(f, implMod, recs))
      ? xarAppendFast(xarTraitForwarderDefs(tkey, stbl), xarTraitDispatchDefs(tkey, stbl))
      : null
  );
  return [mems, fwds];
}

/** Definitions one impl contributes to a target without module context. */
export function xarImplExpansionDefs(f: unknown, stbl: unknown): unknown {
  const [traw, _ty] = xarImplHdr(f);
  const [mems, fwds] = xarImplExpansionPartsIn(f, stringDowncase(traw), null, stbl);
  return xarAppendFast(mems, fwds);
}

/**
 * Replace every `impl` block by its canonical per-impl member definitions in `mod-ctx`/`stbl`,
 * tracking `(import ...)` forms in source order so aliased or unqualified trait impls resolve cleanly.
 */
export function xarExpandImplFormsCtx(forms: unknown, modCtx: unknown, stbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(al_str(head(f)), "import") && (!(stbl === null)))) {
      return xarExpandImplFormsCtx(tail(forms), xarModCtxApplyImport(modCtx, f, stbl), stbl, cons(f, acc));
    } else if (al_truthy(xarImplFormP(f))) {
      const [traw, _ty] = xarImplHdr(f);
      const cm = ((modCtx === null) ? null : modCtx.get("__curmod"));
      const tkey = ((stbl === null) ? stringDowncase(traw) : xarResolveTraitKeyCtx(traw, modCtx, stbl));
      return xarExpandImplFormsCtx(tail(forms), modCtx, stbl, xarRevAppend(xarImplRenamedMembersIn(f, tkey, cm), acc));
    } else {
      return xarExpandImplFormsCtx(tail(forms), modCtx, stbl, cons(f, acc));
    }
  }
}

/** Replace every `impl` block by its canonical per-impl member definitions in scope `env`/`stbl` for name collection. */
export function xarExpandImplFormsIn(forms: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  const mctx = ((env === null) ? xarModCtxEmpty(null) : xarEnvToModCtx(env));
  return xarExpandImplFormsCtx(forms, mctx, stbl, acc);
}

/** Replace every `impl` block by the per-impl definitions it expands to without module context. */
export function xarExpandImplForms(forms: unknown, acc: unknown): unknown {
  return xarExpandImplFormsIn(forms, null, null, acc);
}

/**
 * Replace the trait's type variable by `ty` throughout a type expression, so a default method's
 * signature can be restated for one impl's concrete (or parameterized) type.
 */
export function xarSubstTyvar(x: unknown, tv: string, ty: unknown): unknown {
  if ((symbolp(x) && al_equal(stringDowncase(al_str(x)), tv))) {
    return ty;
  } else if (pairp(x)) {
    return cons(xarSubstTyvar(head(x), tv, ty), xarSubstTyvar(tail(x), tv, ty));
  } else {
    return x;
  }
}

/** Restate a parameter list with the trait's type variable replaced by `ty` in every annotation. */
// local
function xarSubstParams(params: unknown, tv: string, ty: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return reverse(acc);
  } else {
    const p = head(params);
    return xarSubstParams(tail(params), tv, ty, cons(
      (
        (pairp(p) && symbolp(head(p)) && pairp(tail(p)))
          ? cons(head(p), xarSubstTyvar(tail(p), tv, ty))
          : p
      ),
      acc
    ));
  }
}

/**
 * Normalized spelling of a name for cross-target collision checks: lowercase with `-` and `_`
 * removed, so `Ord_list_a`, `ord-list-a` and `OrdListA` all compare equal.
 */
export function xarNameNorm(s: string): string {
  return xarNameNormLoop(stringDowncase(s), 0n, null);
}

/** Byte loop of `xar-name-norm`. */
// local
function xarNameNormLoop(s: string, i: bigint, acc: XarStrList): string {
  if ((i >= al_len(s))) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    return xarNameNormLoop(s, al_wrap((i + 1n)), (((c === 45n) || (c === 95n)) ? acc : cons(al_sub(s, i, al_wrap((i + 1n))), acc)));
  }
}

/**
 * Add the normalized names a declaration introduces (definition, struct, type, ADT and variant,
 * trait, module members) to `acc`, the set synthesized names must never collide with.
 */
// local
function xarUserNormsLoop(forms: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    return xarUserNormsLoop(tail(forms), (
      (!(pairp(f) && symbolp(head(f)) && pairp(tail(f))))
        ? acc
        : (() => {
          const hn = al_str(head(f));
          const h = head(tail(f));
          if (al_equal(hn, "module")) {
            return xarUserNormsLoop(tail(tail(f)), acc);
          } else if (al_equal(hn, "data")) {
            return xarUserNormsVariants(tail(tail(f)), mapPut(acc, xarNameNorm(al_str((pairp(h) ? head(h) : h))), true));
          } else if ((symbolp(h) || (pairp(h) && symbolp(head(h))))) {
            return mapPut(acc, xarNameNorm(al_str((pairp(h) ? head(h) : h))), true);
          } else if ((symbolp(head(f)) && (tail(f) === null))) {
            return acc;
          } else {
            return acc;
          }
        })()
    ));
  }
}

/** Add the normalized name of every ADT variant (bare symbol or `(Variant fields...)`). */
// local
function xarUserNormsVariants(vs: unknown, acc: unknown): unknown {
  if ((!pairp(vs))) {
    return acc;
  } else if (symbolp(head(vs))) {
    return xarUserNormsVariants(tail(vs), mapPut(acc, xarNameNorm(al_str(head(vs))), true));
  } else if ((pairp(head(vs)) && symbolp(head(head(vs))))) {
    return xarUserNormsVariants(tail(vs), mapPut(acc, xarNameNorm(al_str(head(head(vs)))), true));
  } else {
    return xarUserNormsVariants(tail(vs), acc);
  }
}

/** Normalized names a program declares, including bare ADT variant symbols. */
export function xarUserNorms(forms: unknown): unknown {
  return xarUserNormsLoop(forms, new Map());
}

/** First of `base`, `base2`, `base3`, ... whose normalized spelling is not in `taken`. */
export function xarFreshName(base: string, taken: unknown): string {
  if (((taken === null) || (!taken.has(xarNameNorm(base))))) {
    return base;
  } else {
    return xarFreshNameLoop(base, 2n, taken);
  }
}

/** Suffix search of `xar-fresh-name`. */
// local
function xarFreshNameLoop(base: string, k: bigint, taken: unknown): string {
  const cand = (base + al_str(k));
  if (taken.has(xarNameNorm(cand))) {
    return xarFreshNameLoop(base, al_wrap((k + 1n)), taken);
  } else {
    return cand;
  }
}

/**
 * Name of the shared function holding a trait default's real body: the `(:alien-default-fn m name)`
 * marker the desugaring left in the trait, else the canonical `ord-default-le` spelling.
 */
export function xarTraitDefaultFnSym(tf: unknown, mlow: string): unknown {
  const hit = head(xarFilter(tail(tail(tf)), ((x) => {
    return (
      al_truthy(xarT11MarkerP(x))
        ? (
          al_equal(al_str(head(x)), ":alien-default-fn") &&
          (pairp(tail(x)) && al_equal(stringDowncase(al_str(head(tail(x)))), mlow))
        )
        : null
    );
  })));
  if ((pairp(hit) && pairp(tail(tail(hit))))) {
    return head(tail(tail(hit)));
  } else {
    const [traw, _tv] = xarTraitHdr(tf);
    return stringToSymbol((stringDowncase(traw) + "-default-" + mlow));
  }
}

/**
 * Symbol the trait's own scope names a default's shared function by: the `(:alien-default-ref m sym)`
 * marker (module-qualified when the function lives beside impls in another module), else its name.
 */
export function xarTraitDefaultRef(tf: unknown, mlow: string): unknown {
  const hit = head(xarFilter(tail(tail(tf)), ((x) => {
    return (
      al_truthy(xarT11MarkerP(x))
        ? (
          al_equal(al_str(head(x)), ":alien-default-ref") &&
          (pairp(tail(x)) && al_equal(stringDowncase(al_str(head(tail(x)))), mlow))
        )
        : null
    );
  })));
  if ((pairp(hit) && pairp(tail(tail(hit))))) {
    return head(tail(tail(hit)));
  } else {
    return xarTraitDefaultFnSym(tf, mlow);
  }
}

/**
 * Reference to a shared default function homed in scope `home` from code in scope `from`: the bare
 * name within the same scope or towards the top level, else `module/name`.
 */
// local
function xarT11ScopedRef(nm: unknown, home: string, from: string): unknown {
  if ((al_equal(home, from) || al_equal(home, ""))) {
    return nm;
  } else {
    return stringToSymbol((al_sub(home, 1n, al_len(home)) + "/" + al_str(nm)));
  }
}

/** Pieces of a default method `(def m params [-> R] body...)` as `(values params has-ret ret body)`. */
export function xarDefaultParts(d: unknown): unknown {
  const params = head(tail(tail(d)));
  const rest = tail(tail(tail(d)));
  const hasRet = (
    pairp(rest)
      ? (
        symbolp(head(rest))
          ? (al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")) ? pairp(tail(rest)) : null)
          : null
      )
      : null
  );
  return [params, hasRet, (al_truthy(hasRet) ? head(tail(rest)) : null), (al_truthy(hasRet) ? tail(tail(rest)) : rest)];
}

/**
 * Constraint entry `(a Ord Eq Base ...)` naming the trait and its transitive supertraits, the bound a
 * Rust default body needs so every inherited method resolves through `Self::`.
 */
export function xarTraitSelfBound(f: unknown, tvsym: unknown, lookup: unknown): unknown {
  return cons(
    tvsym,
    cons(
      head(head(tail(f))),
      xarMapList(xarTraitSuperClosure(f, lookup), ((r) => {
        return stringToSymbol(r);
      }))
    )
  );
}

/**
 * True when a default method's signature mentions the trait's type variable (a parameter or the
 * return type), the case its shared function must be generic over.
 */
// local
function xarDefaultMentionsTyvarP(params: unknown, hasRet: unknown, ret: unknown, tyvar: string): boolean {
  return (
    (!(al_equal(tyvar, "")))
      ? (
        (!(al_equal(xarSubstParams(params, tyvar, sym("xar-no-tyvar"), null), xarStripNonlist(params))))
          ? true
          : (
            al_truthy(hasRet)
              ? al_bool((!(al_equal(xarSubstTyvar(ret, tyvar, sym("xar-no-tyvar")), ret))))
              : null
          )
      )
      : null
  );
}

/** Normalize a parameter list to a proper list for comparisons (a dotted or atom tail is dropped). */
// local
function xarStripNonlist(xs: unknown): unknown {
  if (pairp(xs)) {
    return cons(head(xs), xarStripNonlist(tail(xs)));
  } else {
    return null;
  }
}

/**
 * Shared module-private function carrying one default's real body: `(def- (ord-default-le (a Ord)) ...)`
 * (the trait bound implies its supertraits). Go leaves the parameter unconstrained because its trait
 * dictionaries live on impl structs, never on the type itself; a default whose signature never
 * mentions the type variable stays a plain function, since no call could infer it.
 */
export function xarTraitDefaultFnDef(f: unknown, d: unknown, lang: string): unknown {
  const [_traw, tyvar] = xarTraitHdr(f);
  const [params, hasRet, ret, body] = xarDefaultParts(d);
  const nm = xarTraitDefaultFnSym(f, stringDowncase(al_str(head(tail(d)))));
  const generic = xarDefaultMentionsTyvarP(params, hasRet, ret, tyvar);
  const tp = (
    al_equal(lang, "go")
      ? head(tail(head(tail(f))))
      : [head(tail(head(tail(f)))), head(head(tail(f)))]
  );
  const hdr = (al_truthy(generic) ? [nm, tp] : nm);
  if (al_truthy(hasRet)) {
    return cons(sym("def-"), cons(hdr, cons(params, cons(stringToSymbol("->"), cons(ret, body)))));
  } else {
    return cons(sym("def-"), cons(hdr, cons(params, body)));
  }
}

/**
 * True for a default whose type variable appears in its return type but in no parameter: no call can
 * infer a shared generic function's type parameter, so each impl gets the body monomorphized instead.
 */
export function xarDefaultMonoP(f: unknown, d: unknown): boolean {
  const [_traw, tyvar] = xarTraitHdr(f);
  const [params, hasRet, ret, _body] = xarDefaultParts(d);
  return (
    (!(al_equal(tyvar, "")))
      ? (
        al_equal(xarSubstParams(params, tyvar, sym("xar-no-tyvar"), null), xarStripNonlist(params))
          ? (
            al_truthy(hasRet)
              ? al_bool((!(al_equal(xarSubstTyvar(ret, tyvar, sym("xar-no-tyvar")), ret))))
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Per-impl stub for an omitted default method: the default's signature restated for the impl type,
 * forwarding to the shared default function (or, for a return-only type variable, carrying the
 * monomorphized body itself), so every target's impl machinery sees a full method set.
 */
export function xarTraitDefaultStub(f: unknown, d: unknown, ty: unknown, scope: string): unknown {
  const [_traw, tyvar] = xarTraitHdr(f);
  const [params, hasRet, ret, body] = xarDefaultParts(d);
  const fn = xarT11ScopedRef(xarTraitDefaultFnSym(f, stringDowncase(al_str(head(tail(d))))), xarTraitDefaultHome(f), scope);
  const ps = (al_equal(tyvar, "") ? params : xarSubstParams(params, tyvar, ty, null));
  const tail_2 = (
    al_truthy(xarDefaultMonoP(f, d))
      ? body
      : [cons(fn, xarParamSyms(xarStripRestMarker(params, null), null))]
  );
  if (al_truthy(hasRet)) {
    return cons(
      sym("def"),
      cons(
        head(tail(d)),
        cons(
          ps,
          cons(
            stringToSymbol("->"),
            cons((al_equal(tyvar, "") ? ret : xarSubstTyvar(ret, tyvar, ty)), tail_2)
          )
        )
      )
    );
  } else {
    return cons(sym("def"), cons(head(tail(d)), cons(ps, tail_2)));
  }
}

/** Lowercased names of the monomorphized (return-only type variable) defaults an impl inherits. */
export function xarImplMonoStubLows(f: unknown): unknown {
  const hit = head(xarFilter(tail(tail(f)), ((x) => {
    return (pairp(x) && (symbolp(head(x)) && al_equal(al_str(head(x)), ":alien-default-mono")));
  })));
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/**
 * Marker an impl carries naming the default methods it inherits, so targets with native defaults
 * (Rust trait defaults, Go embedding) skip the stub and reach the trait's own default instead.
 */
export function xarImplDefaultStubLows(f: unknown): unknown {
  const hit = head(xarFilter(tail(tail(f)), ((x) => {
    return (pairp(x) && (symbolp(head(x)) && al_equal(al_str(head(x)), ":alien-default-stubs")));
  })));
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/** True when an impl member is a synthesized default stub rather than a user override. */
export function xarImplMemberStubP(f: unknown, d: unknown): boolean {
  return xarStrInListP(stringDowncase(xarImplMemberName(d)), xarImplDefaultStubLows(f));
}

/**
 * True when a top-level form is a shared default function the desugaring synthesized (its name is
 * registered under `__synth_defs`), which annotations must never present as user source.
 */
export function xarSynthDefP(f: unknown, stbl: unknown): boolean {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            pairp(tail(f))
              ? (
                (!(stbl === null))
                  ? (
                    stbl.has("__synth_defs")
                      ? (() => {
                        const h = head(tail(f));
                        return al_bool(stbl.get("__synth_defs").has(stringDowncase(al_str((pairp(h) ? head(h) : h)))));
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
}

/** Lowercased shared default-function names a marked trait records. */
export function xarTraitSynthNames(tf: unknown): unknown {
  return xarMapList(xarFilter(tail(tail(tf)), ((x) => {
    return (
      al_truthy(xarT11MarkerP(x))
        ? (al_equal(al_str(head(x)), ":alien-default-fn") && pairp(tail(tail(x))))
        : null
    );
  })), ((x) => {
    return stringDowncase(al_str(head(tail(tail(x)))));
  }));
}

/**
 * Canonical Wave-T11 key of a trait declared in `scope`: the scope path and the lowercased trait
 * name (`Ord` at the top level is `"/ord"`, `Ord` inside `ma` is `"/ma/ord"`), so two modules
 * declaring same-name traits never share one table entry, home scope or default-function name.
 */
// local
function xarT11DeclKey(raw: string, scope: string): string {
  return (scope + "/" + stringDowncase(raw));
}

/** Enclosing scope of a Wave-T11 scope path (`"/ma/mb"` -> `"/ma"`, `"/ma"` and `""` -> `""`). */
// local
function xarT11ScopeUp(scope: string): string {
  const sl = xarLastSlashLoop(scope, 0n, al_len(scope), -1n);
  if ((sl > 0n)) {
    return al_sub(scope, 0n, sl);
  } else {
    return "";
  }
}

/**
 * Nearest key of `keys` naming `low` as seen from `scope`: that scope first, then each enclosing
 * scope out to the top level, `nil` when no enclosing scope declares it.
 */
// local
function xarT11KeyUp(low: string, scope: string, keys: unknown): unknown {
  const k = (scope + "/" + low);
  if (keys.has(k)) {
    return k;
  } else if (al_equal(scope, "")) {
    return null;
  } else {
    return xarT11KeyUp(low, xarT11ScopeUp(scope), keys);
  }
}

/**
 * The one key of `ks` whose base segment is `base`, or `nil` when none or several match: the
 * last-resort fallback that keeps an aliased or re-exported trait spelling resolving while a
 * genuinely ambiguous same-name pair stays scope-resolved.
 */
// local
function xarT11KeyByBase(ks: unknown, base: string, hit: unknown): unknown {
  if ((ks === null)) {
    return hit;
  } else if ((!(al_equal(xarKeyBase(head(ks)), base)))) {
    return xarT11KeyByBase(tail(ks), base, hit);
  } else if ((hit === null)) {
    return xarT11KeyByBase(tail(ks), base, head(ks));
  } else {
    return null;
  }
}

/**
 * Canonical key the trait reference `traw` names from `scope`: a module-qualified spelling as an
 * absolute path first, then the nearest enclosing scope, then the sole trait of that base name.
 */
// local
function xarT11ResolveKey(traw: string, scope: string, keys: unknown): unknown {
  const low = stringDowncase(traw);
  const abs_2 = ((bytesFindByte(low, 0n, 47n) >= 0n) ? ("/" + low) : "");
  const hit = (((al_len(abs_2) > 0n) && keys.has(abs_2)) ? abs_2 : xarT11KeyUp(low, scope, keys));
  if ((hit === null)) {
    return xarT11KeyByBase(mapKeys(keys), xarKeyBase(low), null);
  } else {
    return hit;
  }
}

/**
 * True when a shared default-function name is already claimed: by user source anywhere, or by
 * another defaulting trait whose shared functions are homed in the same scope.
 */
// local
function xarT11NameClaimedP(nm: string, home: string, taken: unknown, claims: unknown): boolean {
  const norm = xarNameNorm(nm);
  return (al_bool(taken.has(norm)) || al_bool(claims.has((home + "|" + norm))));
}

/** Suffix search of `xar-t11-fresh-in-home`. */
// local
function xarT11FreshInHomeLoop(base: string, k: bigint, home: string, taken: unknown, claims: unknown): string {
  const cand = (base + al_str(k));
  if (al_truthy(xarT11NameClaimedP(cand, home, taken, claims))) {
    return xarT11FreshInHomeLoop(base, al_wrap((k + 1n)), home, taken, claims);
  } else {
    return cand;
  }
}

/**
 * `base`, or the first numbered variant of it that no user definition and no trait homed in `home`
 * has claimed.
 */
// local
function xarT11FreshInHome(base: string, home: string, taken: unknown, claims: unknown): string {
  if (al_truthy(xarT11NameClaimedP(base, home, taken, claims))) {
    return xarT11FreshInHomeLoop(base, 2n, home, taken, claims);
  } else {
    return base;
  }
}

/**
 * Fresh shared-function names for a trait's defaults, threading the per-home claim set so two
 * same-name traits whose functions land in one scope never claim the same name.
 */
// local
function xarT11FreshNames(base: string, home: string, ms: unknown, taken: unknown, claims: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return [reverse(acc), claims];
  } else {
    const nm = xarT11FreshInHome((base + "-default-" + head(ms)), home, taken, claims);
    return xarT11FreshNames(base, home, tail(ms), taken, mapPut(claims, (home + "|" + xarNameNorm(nm)), true), cons(stringToSymbol(nm), acc));
  }
}

/**
 * Give each default of a trait a collision-free shared function name, recorded as
 * `(:alien-default-fn m name)` markers appended to the trait form; returns the marked trait and the
 * per-home claim set extended with the names it minted.
 */
// local
function xarT11NameDefaults(f: unknown, taken: unknown, claims: unknown, scope: string, tkey: string, homes: unknown): unknown {
  const [traw, _tv] = xarTraitHdr(f);
  const ms = xarTraitDefaultLows(f);
  const home = al_map_get_or(homes, tkey, scope);
  const [names, claims2] = xarT11FreshNames(stringDowncase(traw), home, ms, taken, claims, null);
  return [xarAppendFast(f, xarAppendFast(xarMapList(xarZipPairs(ms, names, null), ((p) => {
    return [stringToSymbol(":alien-default-fn"), stringToSymbol(head(p)), tail(p)];
  })), cons(
    [stringToSymbol(":alien-default-home"), home],
    xarMapList(xarZipPairs(ms, names, null), ((p) => {
      return [
        stringToSymbol(":alien-default-ref"),
        stringToSymbol(head(p)),
        xarT11ScopedRef(tail(p), home, scope)
      ];
    }))
  ))), claims2];
}

/** Pair two lists element-wise into `(a . b)` conses. */
// local
function xarZipPairs(xs: unknown, ys: unknown, acc: unknown): unknown {
  if (((!pairp(xs)) || (!pairp(ys)))) {
    return reverse(acc);
  } else {
    return xarZipPairs(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), acc));
  }
}

/** Home scope a marked trait recorded for its shared default functions. */
// local
function xarTraitDefaultHome(tf: unknown): string {
  const hit = head(xarFilter(tail(tail(tf)), ((x) => {
    return (al_truthy(xarT11MarkerP(x)) ? al_equal(al_str(head(x)), ":alien-default-home") : null);
  })));
  if ((pairp(hit) && pairp(tail(hit)))) {
    return head(tail(hit));
  } else {
    return "";
  }
}

/**
 * Rewrite every defaulting trait (top level and inside inline modules) with its default-name
 * markers, and collect the rewritten traits into a `canonical-key -> trait-form` table; the claimed
 * name set is threaded so names minted in one scope stay distinct from those minted in another.
 */
// local
function xarT11MarkTraits(forms: unknown, taken: unknown, scope: string, homes: unknown, tbl: unknown, claims: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return [reverse(acc), tbl, claims];
  } else {
    const f = head(forms);
    if ((al_truthy(xarTraitFormP(f)) && (!(xarTraitDefaults(f) === null)))) {
      const [traw, _tv] = xarTraitHdr(f);
      const tkey = xarT11DeclKey(traw, scope);
      const [nf, claims2] = xarT11NameDefaults(f, taken, claims, scope, tkey, homes);
      return xarT11MarkTraits(tail(forms), taken, scope, homes, mapPut(tbl, tkey, nf), claims2, cons(nf, acc));
    } else if ((pairp(f) && symbolp(head(f)) && al_equal(al_str(head(f)), "module") && pairp(tail(f)))) {
      const [body, tbl2, claims2] = xarT11MarkTraits(tail(tail(f)), taken, (scope + "/" + stringDowncase(al_str(head(tail(f))))), homes, tbl, claims, null);
      return xarT11MarkTraits(tail(forms), taken, scope, homes, tbl2, claims2, cons(cons(head(f), cons(head(tail(f)), body)), acc));
    } else {
      return xarT11MarkTraits(tail(forms), taken, scope, homes, tbl, claims, cons(f, acc));
    }
  }
}

/** Set of the canonical keys of every defaulting trait (top level and in modules). */
// local
function xarT11DfltKeys(forms: unknown, scope: string, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else if ((al_truthy(xarTraitFormP(head(forms))) && (!(xarTraitDefaults(head(forms)) === null)))) {
    return xarT11DfltKeys(tail(forms), scope, (() => {
      const [traw, _tv] = xarTraitHdr(head(forms));
      return mapPut(acc, xarT11DeclKey(traw, scope), true);
    })());
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(al_str(head(head(forms))), "module") &&
    pairp(tail(head(forms))))) {
    return xarT11DfltKeys(tail(forms), scope, xarT11DfltKeys(tail(tail(head(forms))), (scope + "/" + stringDowncase(al_str(head(tail(head(forms)))))), acc));
  } else {
    return xarT11DfltKeys(tail(forms), scope, acc);
  }
}

/** Complete one impl with stubs for the defaults it omits plus the marker naming them. */
// local
function xarT11FillImpl(f: unknown, tbl: unknown, scope: string): unknown {
  const [traw, ty] = xarImplHdr(f);
  const tkey = xarT11ResolveKey(traw, scope, tbl);
  const tf = ((tkey === null) ? null : tbl.get(tkey));
  if ((tf === null)) {
    return f;
  } else {
    const have = xarMapList(xarImplMembers(f), ((d) => {
      return stringDowncase(xarImplMemberName(d));
    }));
    const miss = xarFilter(xarTraitDefaults(tf), ((d) => {
      return al_bool((!(al_truthy(xarStrInListP(stringDowncase(al_str(head(tail(d)))), have)))));
    }));
    if ((miss === null)) {
      return f;
    } else {
      return xarAppendFast(f, cons(
        cons(
          stringToSymbol(":alien-default-stubs"),
          xarMapList(miss, ((d) => {
            return stringDowncase(al_str(head(tail(d))));
          }))
        ),
        cons(
          cons(
            stringToSymbol(":alien-default-mono"),
            xarMapList(xarFilter(miss, ((d) => {
              return xarDefaultMonoP(tf, d);
            })), ((d) => {
              return stringDowncase(al_str(head(tail(d))));
            }))
          ),
          xarMapList(miss, ((d) => {
            return xarTraitDefaultStub(tf, d, ty, scope);
          }))
        )
      ));
    }
  }
}

/**
 * Shared default functions of the defaulting traits homed in one scope (a return-only type variable
 * default has no callable shared generic in C++20 or Go, whose impls carry its body instead).
 */
// local
function xarT11ScopeDefaultFns(tlows: unknown, tbl: unknown, lang: string, acc: unknown): unknown {
  if ((tlows === null)) {
    return reverse(acc);
  } else {
    const tf = tbl.get(head(tlows));
    return xarT11ScopeDefaultFns(tail(tlows), tbl, lang, xarRevAppend(xarMapList(xarFilter(xarTraitDefaults(tf), ((d) => {
      return al_bool((!(al_truthy(xarStrEq2(lang, "cpp", "go")) && al_truthy(xarDefaultMonoP(tf, d)))));
    })), ((d) => {
      return xarTraitDefaultFnDef(tf, d, lang);
    })), acc));
  }
}

/**
 * Scope (`""` for the top level, else the module path) where each defaulting trait's shared functions
 * live: beside its last impl, where its forwarders are emitted, else beside the trait itself.
 */
// local
function xarT11HomeScopes(forms: unknown, scope: string, tbl: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    return xarT11HomeScopes(tail(forms), scope, tbl, ((al_truthy(xarTraitFormP(f)) && (!(xarTraitDefaults(f) === null))) ? (() => {
      const [traw, _tv] = xarTraitHdr(f);
      const k = xarT11DeclKey(traw, scope);
      if (acc.has(("i:" + k))) {
        return acc;
      } else {
        return mapPut(acc, k, scope);
      }
    })() : (al_truthy(xarImplFormP(f)) ? (() => {
      const [traw, _ty] = xarImplHdr(f);
      const k = xarT11ResolveKey(traw, scope, tbl);
      if ((k === null)) {
        return acc;
      } else {
        return mapPut(mapPut(acc, k, scope), ("i:" + k), true);
      }
    })() : ((pairp(f) && symbolp(head(f)) && al_equal(al_str(head(f)), "module") && pairp(tail(f))) ? xarT11HomeScopes(tail(tail(f)), (scope + "/" + stringDowncase(al_str(head(tail(f))))), tbl, acc) : acc))));
  }
}

/** Traits whose shared default functions are homed in `scope`. */
// local
function xarT11ScopeTraits(homes: unknown, scope: string, tbl: unknown): unknown {
  return xarFilter(mapKeys(tbl), ((k) => {
    return al_equal(al_map_get_or(homes, k, ""), scope);
  }));
}

/**
 * Fill impls and append each scope's shared default functions at the end of that scope (the top
 * level or an inline module body), keeping positional docblock indices aligned. Rust renders
 * defaults inside the trait and gets stubs only.
 */
// local
function xarT11FillScope(forms: unknown, tbl: unknown, lang: string, scope: string, homes: unknown): unknown {
  const filled = xarMapList(forms, ((f) => {
    if (al_truthy(xarImplFormP(f))) {
      return xarT11FillImpl(f, tbl, scope);
    } else if ((pairp(f) && symbolp(head(f)) && al_equal(al_str(head(f)), "module") && pairp(tail(f)))) {
      return cons(
        head(f),
        cons(
          head(tail(f)),
          xarT11FillScope(tail(tail(f)), tbl, lang, (scope + "/" + stringDowncase(al_str(head(tail(f))))), homes)
        )
      );
    } else {
      return f;
    }
  }));
  if (al_equal(lang, "rust")) {
    return filled;
  } else {
    return xarAppendFast(filled, xarT11ScopeDefaultFns(xarT11ScopeTraits(homes, scope, tbl), tbl, lang, null));
  }
}

/**
 * Wave-T11 pre-pass: name each default's shared function collision-free, stub omitted default
 * methods into every impl (descending into inline modules) and home the shared functions.
 */
export function xarT11Desugar(forms: unknown, lang: string): unknown {
  const taken = xarUserNorms(forms);
  const homes = xarT11HomeScopes(forms, "", xarT11DfltKeys(forms, "", new Map()), new Map());
  const [marked, tbl, _claims] = xarT11MarkTraits(forms, taken, "", homes, new Map(), new Map(), null);
  if ((al_len(mapKeys(tbl)) === 0n)) {
    return forms;
  } else {
    return xarT11FillScope(marked, tbl, lang, "", homes);
  }
}

/**
 * Numeric kind of a type annotation: `int` for the exact integer, `num` for any number (`number` is
 * its alias), else `nil`.
 */
export function xarNumKindOfType(ty: unknown): unknown {
  if (symbolp(ty)) {
    const s = stringDowncase(al_str(ty));
    if (al_equal(s, "int")) {
      return sym("int");
    } else if (al_truthy(xarStrEq2(s, "num", "number"))) {
      return sym("num");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Walk every form for an `int`, `num` or `number` symbol outside call-head and quoted positions,
 * returning `(values uses-int uses-num)` straight from the AST (comments and strings never count).
 */
export function xarNumTypeUses(forms: unknown): unknown {
  return xarNumUsesLoop(forms, null, null);
}

/** Worklist walk of `xar-num-type-uses`. */
// local
function xarNumUsesLoop(todo: unknown, ui: unknown, un: unknown): unknown {
  if ((todo === null)) {
    return [ui, un];
  } else if ((!pairp(todo))) {
    return [ui, un];
  } else {
    const x = head(todo);
    if (symbolp(x)) {
      const k = xarNumKindOfType(x);
      return xarNumUsesLoop(tail(todo), (al_truthy(ui) ? ui : al_eq(k, sym("int"))), (al_truthy(un) ? un : al_eq(k, sym("num"))));
    } else if ((pairp(x) && symbolp(head(x)) && al_truthy(xarStrEq2(al_str(head(x)), "quote", "quasiquote")))) {
      return xarNumUsesLoop(tail(todo), ui, un);
    } else if ((pairp(x) && symbolp(head(x)))) {
      return xarNumUsesLoop(xarAppendFast(xarStripNonlist0(tail(x)), tail(todo)), ui, un);
    } else if (pairp(x)) {
      return xarNumUsesLoop(xarAppendFast(xarStripNonlist0(x), tail(todo)), ui, un);
    } else {
      return xarNumUsesLoop(tail(todo), ui, un);
    }
  }
}

/** Proper-list prefix of a possibly dotted list. */
// local
function xarStripNonlist0(xs: unknown): unknown {
  if (pairp(xs)) {
    return cons(head(xs), xarStripNonlist0(tail(xs)));
  } else {
    return null;
  }
}

/** Header name of a definition form, lowercased, or `""`. */
// local
function xarNpDefName(f: unknown): string {
  const h = head(tail(f));
  if (symbolp(h)) {
    return stringDowncase(al_str(h));
  } else if ((pairp(h) && symbolp(head(h)))) {
    return stringDowncase(al_str(head(h)));
  } else {
    return "";
  }
}

/** True for a `def`/`def-`/`defun`/`defun-local` form with a parameter list. */
// local
function xarNpDefP(f: unknown): boolean {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            al_truthy(al_or(
              xarStrEq2(al_str(head(f)), "def", "def-"),
              () => xarStrEq2(al_str(head(f)), "defun", "defun-local")
            ))
              ? (pairp(tail(f)) && pairp(tail(tail(f))))
              : null
          )
          : null
      )
      : null
  );
}

/** Return kind and per-parameter kinds of a definition, the call-site facts the pass needs. */
// local
function xarNpSig(f: unknown): unknown {
  const params = head(tail(tail(f)));
  const rest = tail(tail(tail(f)));
  const rk = (
    (pairp(rest) &&
      symbolp(head(rest)) &&
      al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")) &&
      pairp(tail(rest)))
      ? xarNumKindOfType(head(tail(rest)))
      : null
  );
  return [rk, xarNpParamKinds(params, null)];
}

/** Kinds of a parameter list (stopping at `&rest`, whose collected list is never numeric). */
// local
function xarNpParamKinds(params: unknown, acc: unknown): unknown {
  if ((!pairp(params))) {
    return reverse(acc);
  } else if ((symbolp(head(params)) && al_equal(stringDowncase(al_str(head(params))), "&rest"))) {
    return reverse(acc);
  } else if ((pairp(head(params)) && pairp(tail(head(params))))) {
    return xarNpParamKinds(tail(params), cons(xarNumKindOfType(head(tail(head(params)))), acc));
  } else {
    return xarNpParamKinds(tail(params), cons(null, acc));
  }
}

/** Collect `fn-low -> #(ret-kind param-kinds)` for every definition (top level and in modules). */
// local
function xarNpFtbl(forms: unknown, tbl: unknown): unknown {
  if ((!pairp(forms))) {
    return tbl;
  } else if (al_truthy(xarNpDefP(head(forms)))) {
    return xarNpFtbl(tail(forms), mapPut(tbl, xarNpDefName(head(forms)), xarNpSig(head(forms))));
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(al_str(head(head(forms))), "module"))) {
    return xarNpFtbl(tail(forms), xarNpFtbl(tail(tail(head(forms))), tbl));
  } else {
    return xarNpFtbl(tail(forms), tbl);
  }
}

/** Bind typed parameters to their numeric kinds and shadow untyped ones. */
// local
function xarNpBindParams(params: unknown, env: unknown): unknown {
  if ((!pairp(params))) {
    return env;
  } else if (symbolp(head(params))) {
    return xarNpBindParams(tail(params), mapDel(env, stringDowncase(al_str(head(params)))));
  } else if ((pairp(head(params)) && symbolp(head(head(params))) && pairp(tail(head(params))))) {
    const k = xarNumKindOfType(head(tail(head(params))));
    const nm = stringDowncase(al_str(head(head(params))));
    return xarNpBindParams(tail(params), ((k === null) ? mapDel(env, nm) : mapPut(env, nm, k)));
  } else {
    return xarNpBindParams(tail(params), env);
  }
}

/** Helper symbol for one checked operation (`al-int-add`, `al-num-mul`, ...). */
// local
function xarNpOpSym(kind: string, op: string): unknown {
  return stringToSymbol(("al-" + kind + "-" + xarNpOpName(op)));
}

/** Name of an arithmetic operator inside a helper symbol. */
// local
function xarNpOpName(op: string): string {
  if (al_equal(op, "+")) {
    return "add";
  } else if (al_equal(op, "-")) {
    return "sub";
  } else {
    return "mul";
  }
}

/** Fold operands left-associatively into nested binary helper calls. */
// local
function xarNpFold(hs: unknown, args: unknown): unknown {
  if ((tail(args) === null)) {
    return head(args);
  } else {
    return xarNpFold(hs, cons([hs, head(args), head(tail(args))], tail(tail(args))));
  }
}

/** Wrap a Rust value bound for a `num` slot in `al-num-from` unless it is already a `num`. */
// local
function xarNpNumArg(e: unknown, k: unknown, lang: string): unknown {
  if ((al_equal(lang, "rust") && (!(al_eq(k, sym("num")))))) {
    return [stringToSymbol("al-num-from"), e];
  } else {
    return e;
  }
}

/** Rewrite a list of expressions, returning `(values exprs kinds)`. */
// local
function xarNpList(xs: unknown, env: unknown, ftbl: unknown, lang: string, accE: unknown, accK: unknown): unknown {
  if ((!pairp(xs))) {
    return [reverse(accE), reverse(accK)];
  } else {
    const [e, k] = xarNpExpr(head(xs), env, ftbl, lang);
    return xarNpList(tail(xs), env, ftbl, lang, cons(e, accE), cons(k, accK));
  }
}

/** Rewrite call arguments for a callee whose parameters have numeric kinds (Rust `num` slots). */
// local
function xarNpCallArgs(es: unknown, ks: unknown, pks: unknown, lang: string, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xarNpCallArgs(tail(es), tail(ks), (pairp(pks) ? tail(pks) : null), lang, cons(
      (
        (pairp(pks) && al_eq(head(pks), sym("num")))
          ? xarNpNumArg(head(es), head(ks), lang)
          : head(es)
      ),
      acc
    ));
  }
}

/** Rewrite `let`/`let*`/`par-let` bindings, threading numeric kinds into the body environment. */
// local
function xarNpBindings(bs: unknown, env0: unknown, env: unknown, ftbl: unknown, lang: string, seq: boolean, acc: unknown): unknown {
  if ((!pairp(bs))) {
    return [reverse(acc), env];
  } else {
    const b = head(bs);
    if ((!(pairp(b) && pairp(tail(b))))) {
      return xarNpBindings(tail(bs), env0, env, ftbl, lang, seq, cons(b, acc));
    } else {
      const lhs = head(b);
      const typed = (pairp(lhs) && (symbolp(head(lhs)) && pairp(tail(lhs))));
      const nm = (al_truthy(typed) ? stringDowncase(al_str(head(lhs))) : (symbolp(lhs) ? stringDowncase(al_str(lhs)) : ""));
      const dk = (al_truthy(typed) ? xarNumKindOfType(head(tail(lhs))) : null);
      const [ie, ik] = xarNpExpr(head(tail(b)), (al_truthy(seq) ? env : env0), ftbl, lang);
      const k = (al_truthy(typed) ? dk : ik);
      const ie2 = (al_eq(dk, sym("num")) ? xarNpNumArg(ie, ik, lang) : ie);
      const env2 = (al_equal(nm, "") ? env : ((k === null) ? mapDel(env, nm) : mapPut(env, nm, k)));
      return xarNpBindings(tail(bs), env0, env2, ftbl, lang, seq, cons(cons(lhs, cons(ie2, tail(tail(b)))), acc));
    }
  }
}

/**
 * Rewrite one expression, returning `(values expr kind)`: arithmetic touching a `num` operand calls
 * the checked `al-num-*` helpers in every non-JS target, arithmetic touching an `int` operand calls the
 * checked `al-int-*` helpers in the fixed-width targets (Rust, Go, C++20), and Rust `num` slots get
 * explicit conversions. JavaScript and TypeScript need none: BigInt and Number already behave so.
 */
export function xarNpExpr(e: unknown, env: unknown, ftbl: unknown, lang: string): unknown {
  if ((symbolp(e) && (!(e === null)) && (!(al_eq(e, true))))) {
    return [e, al_map_get_or(env, stringDowncase(al_str(e)), null)];
  } else if ((!pairp(e))) {
    return [e, null];
  } else if ((!symbolp(head(e)))) {
    const [es, _ks] = xarNpList(e, env, ftbl, lang, null, null);
    return [es, null];
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if (al_truthy(xarStrEq2(hn, "quote", "quasiquote"))) {
      return [e, null];
    } else if (((al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*")) &&
      pairp(tail(e)) &&
      al_truthy(xarProperListP(e)))) {
      const [es, ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      const hasNum = xarStrInListP("num", xarMapList(ks, ((k) => {
        if ((k === null)) {
          return "";
        } else {
          return al_str(k);
        }
      })));
      const hasInt = xarStrInListP("int", xarMapList(ks, ((k) => {
        if ((k === null)) {
          return "";
        } else {
          return al_str(k);
        }
      })));
      const fixed = xarStrEq2(lang, "rust", "go");
      const intOk = (al_truthy(fixed) ? fixed : al_equal(lang, "cpp"));
      const args = ((al_equal(hn, "-") && (tail(es) === null)) ? cons(0n, es) : es);
      if (al_truthy(hasNum)) {
        return [xarNpFold(xarNpOpSym("num", hn), args), sym("num")];
      } else if ((al_truthy(hasInt) && al_truthy(intOk))) {
        return [xarNpFold(xarNpOpSym("int", hn), args), sym("int")];
      } else if (al_truthy(hasInt)) {
        return [cons(head(e), es), sym("int")];
      } else {
        return [cons(head(e), es), null];
      }
    } else if ((al_equal(lang, "go") &&
      (al_truthy(xarStrEq2(hn, "<", ">")) || al_truthy(xarStrEq2(hn, "<=", ">="))) &&
      pairp(tail(e)) &&
      pairp(tail(tail(e))) &&
      (tail(tail(tail(e))) === null))) {
      const [es, ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      if ((al_eq(head(ks), sym("num")) || al_eq(head(tail(ks)), sym("num")))) {
        return [cons(
          stringToSymbol(("al-num-" + (al_equal(hn, "<") ? "lt" : (al_equal(hn, ">") ? "gt" : (al_equal(hn, "<=") ? "le" : "ge"))))),
          es
        ), null];
      } else {
        return [cons(head(e), es), null];
      }
    } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
      pairp(tail(e)) &&
      al_truthy(xarProperListP(head(tail(e)))))) {
      const [bs, env2] = xarNpBindings(head(tail(e)), env, env, ftbl, lang, al_equal(hn, "let*"), null);
      const [body, ks] = xarNpList(tail(tail(e)), env2, ftbl, lang, null, null);
      return [cons(head(e), cons(bs, body)), ((ks === null) ? null : xarListLast(ks))];
    } else if ((al_equal(hn, "lambda") && pairp(tail(e)))) {
      const [body, _ks] = xarNpList(tail(tail(e)), xarNpBindParams(head(tail(e)), env), ftbl, lang, null, null);
      return [cons(head(e), cons(head(tail(e)), body)), null];
    } else if (al_truthy(xarNpDefP(e))) {
      return [xarNpDef(e, env, ftbl, lang), null];
    } else if ((al_equal(hn, "if") && pairp(tail(e)))) {
      const [es, ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      return [cons(head(e), es), (
        pairp(tail(ks))
          ? al_or(head(tail(ks)), () => (pairp(tail(tail(ks))) ? head(tail(tail(ks))) : null))
          : null
      )];
    } else if (al_equal(hn, "progn")) {
      const [es, ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      return [cons(head(e), es), ((ks === null) ? null : xarListLast(ks))];
    } else if (ftbl.has(hn)) {
      const [es, ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      const sig = ftbl.get(hn);
      return [cons(head(e), xarNpCallArgs(es, ks, al_at(sig, 1n), lang, null)), al_at(sig, 0n)];
    } else if (al_truthy(xarProperListP(e))) {
      const [es, _ks] = xarNpList(tail(e), env, ftbl, lang, null, null);
      return [cons(head(e), es), null];
    } else {
      return [e, null];
    }
  }
}

/**
 * Rewrite one definition's body under its typed parameters, converting a Rust `num` function's
 * non-`num` tail value with `al-num-from`.
 */
export function xarNpDef(f: unknown, env: unknown, ftbl: unknown, lang: string): unknown {
  const params = head(tail(tail(f)));
  const rest = tail(tail(tail(f)));
  const hasRet = (
    pairp(rest)
      ? (
        symbolp(head(rest))
          ? (al_truthy(xarStrEq2(al_str(head(rest)), "->", "|->|")) ? pairp(tail(rest)) : null)
          : null
      )
      : null
  );
  const rk = (al_truthy(hasRet) ? xarNumKindOfType(head(tail(rest))) : null);
  const pre = (al_truthy(hasRet) ? [head(rest), head(tail(rest))] : null);
  const tail_2 = (al_truthy(hasRet) ? tail(tail(rest)) : rest);
  const env2 = xarNpBindParams(params, env);
  const [es, ks] = xarNpList(tail_2, env2, ftbl, lang, null, null);
  const es2 = (
    (al_eq(rk, sym("num")) &&
      al_equal(lang, "rust") &&
      pairp(es) &&
      (!(al_eq(xarListLast(ks), sym("num")))))
      ? xarAppendFast(xarNpButlast(es, null), [[stringToSymbol("al-num-from"), xarListLast(es)]])
      : es
  );
  return cons(head(f), cons(head(tail(f)), cons(params, xarAppendFast(pre, es2))));
}

/** All elements of a proper list except its last. */
// local
function xarNpButlast(xs: unknown, acc: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return reverse(acc);
  } else {
    return xarNpButlast(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Rewrite the definitions of one scope: top-level and module definitions, impl members and trait
 * default bodies.
 */
// local
function xarNpForms(forms: unknown, ftbl: unknown, lang: string): unknown {
  return xarMapList(forms, ((f) => {
    if (al_truthy(xarNpDefP(f))) {
      return xarNpDef(f, new Map(), ftbl, lang);
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_truthy(xarStrEq2(al_str(head(f)), "impl", "trait")) &&
      pairp(tail(f)))) {
      return cons(
        head(f),
        cons(
          head(tail(f)),
          xarMapList(tail(tail(f)), ((d) => {
            if (al_truthy(xarNpDefP(d))) {
              return xarNpDef(d, new Map(), ftbl, lang);
            } else {
              return d;
            }
          }))
        )
      );
    } else if ((pairp(f) && symbolp(head(f)) && al_equal(al_str(head(f)), "module") && pairp(tail(f)))) {
      return cons(head(f), cons(head(tail(f)), xarNpForms(tail(tail(f)), ftbl, lang)));
    } else {
      return f;
    }
  }));
}

/**
 * Wave-T11 numeric pass: route arithmetic on `int` / `num` values through checked helpers so no
 * target silently wraps or mixes an exact integer with an f64 (only when the program uses them).
 */
export function xarT11NumPass(forms: unknown, lang: string): unknown {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return forms;
  } else {
    const [ui, un] = xarNumTypeUses(forms);
    if ((!(al_truthy(ui) || al_truthy(un)))) {
      return forms;
    } else {
      return xarNpForms(forms, xarNpFtbl(forms, new Map()), lang);
    }
  }
}

/**
 * Stable reorder moving dispatch entries whose head label (read by `label-of`) is `num`/`number`
 * after all others, so the any-number impl never shadows an `int`, `i64` or `f64` impl.
 */
export function xarNumImplsLast(xs: unknown, labelOf: unknown): unknown {
  return xarAppendFast(xarFilter(xs, ((x) => {
    return al_bool((!(al_truthy(xarStrEq2(labelOf(x), "num", "number")))));
  })), xarFilter(xs, ((x) => {
    return xarStrEq2(labelOf(x), "num", "number");
  })));
}

/**
 * Prepare a program for one target: desugar default methods, route `int`/`num` arithmetic through
 * checked helpers, and return `(values forms info)`, where `info` maps `norms` (user names), `ui` /
 * `un` (whether `int` / `num` types appear) and `helpers` (checked helpers called) read off the AST.
 */
export function xarT11Prepare(forms: unknown, lang: string): unknown {
  const norms = xarUserNorms(forms);
  const [ui, un] = xarNumTypeUses(forms);
  const out = xarT11NumPass(xarT11Desugar(forms, lang), lang);
  return [out, mapPut(mapPut(mapPut(mapPut(new Map(), "norms", norms), "ui", ui), "un", un), "helpers", xarT11HelperUses(out, new Map()))];
}

/**
 * Set of checked-helper stems (`int_add`, `num_from`, ...) called anywhere in the prepared forms,
 * read from call heads only, so a string or comment naming a helper never emits it.
 */
// local
function xarT11HelperUses(todo: unknown, acc: unknown): unknown {
  if ((!pairp(todo))) {
    return acc;
  } else if ((!pairp(head(todo)))) {
    return xarT11HelperUses(tail(todo), acc);
  } else {
    const x = head(todo);
    const hd = head(x);
    const acc2 = (
      (symbolp(hd) && (!(xarT11HelperOp(al_str(hd)) === null)))
        ? mapPut(acc, xarT11HelperStem(al_str(hd)), true)
        : acc
    );
    if ((symbolp(hd) && al_truthy(xarStrEq2(al_str(hd), "quote", "quasiquote")))) {
      return xarT11HelperUses(tail(todo), acc2);
    } else {
      return xarT11HelperUses(xarAppendFast(xarStripNonlist0(x), tail(todo)), acc2);
    }
  }
}

/** Helper stem of a checked helper symbol (`al-int-add` -> `int_add`). */
// local
function xarT11HelperStem(nm: string): string {
  const rest = al_sub(nm, 3n, al_len(nm));
  const d = stringFind(rest, "-", 0n);
  return (al_sub(rest, 0n, d) + "_" + al_sub(rest, al_wrap((d + 1n)), al_len(rest)));
}

/** Record the user-name set, the AST facts and the collision-free numeric type names of one target. */
export function xarT11Stbl(stbl: unknown, info: unknown, lang: string): unknown {
  const norms = info.get("norms");
  const s0 = mapPut(mapPut(mapPut(mapPut(((stbl === null) ? new Map() : stbl), "__user_norms", norms), "__t11_uses_int", info.get("ui")), "__t11_uses_num", info.get("un")), "__t11_helpers", info.get("helpers"));
  const intBase = (al_equal(lang, "rust") ? "AlienInt" : "AlInt");
  return mapPut(mapPut(s0, "__t11_int_name", xarFreshName(intBase, norms)), "__t11_num_name", xarFreshName("AlienNum", norms));
}

/** Collision-free spelling of a synthesized top-level name in the target (`OrdDefaults`, `Ord_i64`). */
export function xarT11Fresh(base: string, stbl: unknown): string {
  return xarFreshName(base, ((stbl === null) ? null : stbl.get("__user_norms")));
}

/** Rendered name of the exact-integer type alias in Rust, Go and C++20. */
export function xarT11IntName(stbl: unknown, lang: string): string {
  return al_map_get_or(((stbl === null) ? new Map() : stbl), "__t11_int_name", (al_equal(lang, "rust") ? "AlienInt" : "AlInt"));
}

/** Rendered name of the Rust any-number type. */
export function xarT11NumName(stbl: unknown): string {
  return al_map_get_or(((stbl === null) ? new Map() : stbl), "__t11_num_name", "AlienNum");
}

/**
 * Exact-numeric preamble of one target: the `int`/`num` type aliases the program's types use and the
 * checked helpers the prepared AST calls, each stating the target's limit so no answer is silently wrong.
 */
export function xarT11NumPrelude(lang: string, stbl: unknown): string {
  const used = al_map_get_or(((stbl === null) ? new Map() : stbl), "__t11_helpers", new Map());
  const anyNum = (
    al_bool(used.has("num_add")) ||
    (
      al_bool(used.has("num_sub")) ||
      (
        al_bool(used.has("num_mul")) ||
        (
          al_bool(used.has("num_from")) ||
          (
            al_bool(used.has("num_lt")) ||
            (al_bool(used.has("num_gt")) || (al_bool(used.has("num_le")) || al_bool(used.has("num_ge"))))
          )
        )
      )
    )
  );
  const anyInt = (al_bool(used.has("int_add")) || (al_bool(used.has("int_sub")) || al_bool(used.has("int_mul"))));
  const ui = (
    al_truthy(anyInt)
      ? anyInt
      : (al_truthy(anyNum) ? anyNum : ((!(stbl === null)) ? stbl.get("__t11_uses_int") : null))
  );
  const un = (al_truthy(anyNum) ? anyNum : ((!(stbl === null)) ? stbl.get("__t11_uses_num") : null));
  if (al_equal(lang, "rust")) {
    return xarT11RustPrelude(stbl, ui, un, anyInt, anyNum);
  } else if (al_equal(lang, "cpp")) {
    return xarT11CppPrelude(stbl, ui, anyInt, anyNum);
  } else if (al_equal(lang, "go")) {
    return xarT11GoPrelude(stbl, ui, anyInt, anyNum, used);
  } else if (al_equal(lang, "py")) {
    if (al_truthy(anyNum)) {
      return xarT11PyNumHelpers();
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Rust `int`/`num` aliases and checked helpers: `int` is `i128`, `num` an enum of exact integer or f64. */
// local
function xarT11RustPrelude(stbl: unknown, ui: unknown, un: unknown, anyInt: unknown, anyNum: unknown): string {
  const iname = xarT11IntName(stbl, "rust");
  const nname = xarT11NumName(stbl);
  return ((
    (al_truthy(ui) || al_truthy(un))
      ? ("// Alien `int` is an exact integer; this Rust view spells it i128 (" + iname + "): int arithmetic is checked and\n" + "// panics past the i128 range, and an integer literal outside it is a compile error.\n" + "pub type " + iname + " = i128;\n")
      : ""
  ) + (
    (al_truthy(anyInt) || al_truthy(anyNum) || al_truthy(un))
      ? (xarT11RustIntFn("add", "checked_add", iname) + xarT11RustIntFn("sub", "checked_sub", iname) + xarT11RustIntFn("mul", "checked_mul", iname))
      : ""
  ) + (
    al_truthy(un)
      ? ("// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,\n" + "// as Alien raises a type error.\n" + "#[derive(Debug, Clone, Copy, PartialEq)]\n" + "pub enum " + nname + " {\n    Int(" + iname + "),\n    F64(f64),\n}\n" + xarT11RustFrom(nname, "i32", ("Int(x as " + iname + ")")) + xarT11RustFrom(nname, "i64", ("Int(x as " + iname + ")")) + xarT11RustFrom(nname, "i128", "Int(x)") + xarT11RustFrom(nname, "f64", "F64(x)") + "impl PartialOrd for " + nname + " {\n" + "    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {\n" + "        match (self, o) {\n" + "            (" + nname + "::Int(a), " + nname + "::Int(b)) => a.partial_cmp(b),\n" + "            (" + nname + "::F64(a), " + nname + "::F64(b)) => a.partial_cmp(b),\n" + "            _ => panic!(\"Alien num comparison: cannot mix int and f64\"),\n" + "        }\n    }\n}\n" + "impl std::fmt::Display for " + nname + " {\n" + "    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {\n" + "        match self {\n            " + nname + "::Int(v) => write!(f, \"{}\", v),\n            " + nname + "::F64(v) => write!(f, \"{:?}\", v),\n        }\n    }\n}\n" + "pub fn al_num_from<T: Into<" + nname + ">>(x: T) -> " + nname + " {\n    x.into()\n}\n" + "pub fn al_num_arith(a: " + nname + ", b: " + nname + ", op: char) -> " + nname + " {\n" + "    match (a, b) {\n" + "        (" + nname + "::Int(x), " + nname + "::Int(y)) => " + nname + "::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),\n" + "        (" + nname + "::F64(x), " + nname + "::F64(y)) => " + nname + "::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),\n" + "        _ => panic!(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\"),\n" + "    }\n}\n" + xarT11RustNumFn("add", "+", "Add", nname) + xarT11RustNumFn("sub", "-", "Sub", nname) + xarT11RustNumFn("mul", "*", "Mul", nname))
      : ""
  ) + ((al_truthy(ui) || al_truthy(un)) ? "\n" : ""));
}

/** One checked Rust `int` helper. */
// local
function xarT11RustIntFn(op: string, chk: string, iname: string): string {
  return ("pub fn al_int_" + op + "(a: impl Into<" + iname + ">, b: impl Into<" + iname + ">) -> " + iname + " {\n" + "    a.into()." + chk + "(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")\n}\n");
}

/** One `From` conversion into the Rust `num` enum. */
// local
function xarT11RustFrom(nname: string, src: string, a: string): string {
  return ("impl From<" + src + "> for " + nname + " {\n    fn from(x: " + src + ") -> Self {\n        " + nname + "::" + a + "\n    }\n}\n");
}

/** One Rust `num` helper plus its operator impl. */
// local
function xarT11RustNumFn(op: string, symOp: string, tr: string, nname: string): string {
  return ("pub fn al_num_" + op + "(a: impl Into<" + nname + ">, b: impl Into<" + nname + ">) -> " + nname + " {\n" + "    al_num_arith(a.into(), b.into(), '" + symOp + "')\n}\n" + "impl std::ops::" + tr + " for " + nname + " {\n    type Output = " + nname + ";\n" + "    fn " + op + "(self, o: " + nname + ") -> " + nname + " {\n        al_num_arith(self, o, '" + symOp + "')\n    }\n}\n");
}

/** C++20 `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `AlVal`. */
// local
function xarT11CppPrelude(stbl: unknown, ui: unknown, anyInt: unknown, anyNum: unknown): string {
  const iname = xarT11IntName(stbl, "cpp");
  return ((
    al_truthy(ui)
      ? ("// Alien `int` is an exact integer; this C++20 view spells it as 64-bit " + iname + ": int arithmetic is checked and\n" + "// throws std::overflow_error past the int64_t range, as does evaluating an integer literal beyond it.\n" + "using " + iname + " = int64_t;\n")
      : ""
  ) + (
    (al_truthy(anyInt) || al_truthy(anyNum))
      ? (xarT11CppIntFn("add", iname) + xarT11CppIntFn("sub", iname) + xarT11CppIntFn("mul", iname))
      : ""
  ) + (
    al_truthy(anyNum)
      ? ("// Alien `num` (any number) is an AlVal holding an int64_t or a double; mixing the two in arithmetic\n" + "// throws std::domain_error, as Alien raises a type error.\n" + "[[nodiscard]] inline AlVal al_num_arith(const AlVal& a, const AlVal& b, char op) {\n" + "  if (a.is_int() && b.is_int()) return AlVal(op == '+' ? al_int_add(a.iv, b.iv) : op == '-' ? al_int_sub(a.iv, b.iv) : al_int_mul(a.iv, b.iv));\n" + "  if (a.is_f64() && b.is_f64()) return AlVal(op == '+' ? a.fv + b.fv : op == '-' ? a.fv - b.fv : a.fv * b.fv);\n" + "  throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");\n" + "}\n" + "[[nodiscard]] inline AlVal al_num_add(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '+'); }\n" + "[[nodiscard]] inline AlVal al_num_sub(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '-'); }\n" + "[[nodiscard]] inline AlVal al_num_mul(const AlVal& a, const AlVal& b) { return al_num_arith(a, b, '*'); }\n")
      : ""
  ) + (al_truthy(ui) ? "\n" : ""));
}

/** One checked C++20 `int` helper. */
// local
function xarT11CppIntFn(op: string, iname: string): string {
  return ("[[nodiscard]] inline " + iname + " al_int_" + op + "(" + iname + " a, " + iname + " b) {\n" + "  " + iname + " r;\n" + "  if (__builtin_" + op + "_overflow(a, b, &r)) throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");\n" + "  return r;\n}\n");
}

/** Go `int` alias and checked helpers: `int` is a 64-bit `AlInt`, `num` an `any`. */
// local
function xarT11GoPrelude(stbl: unknown, ui: unknown, anyInt: unknown, anyNum: unknown, used: unknown): string {
  const iname = xarT11IntName(stbl, "go");
  return ((
    al_truthy(ui)
      ? ("// Alien `int` is an exact integer; this Go view spells it as 64-bit " + iname + ": int arithmetic is checked and\n" + "// panics past the int64 range, and an integer literal beyond it is a compile error.\n" + "type " + iname + " = int64\n\n")
      : ""
  ) + (
    (al_truthy(anyInt) || al_truthy(anyNum))
      ? ("func alIntAdd(a, b " + iname + ") " + iname + " {\n\tr := a + b\n\tif (b > 0 && r < a) || (b < 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" + "func alIntSub(a, b " + iname + ") " + iname + " {\n\tr := a - b\n\tif (b < 0 && r < a) || (b > 0 && r > a) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n" + "func alIntMul(a, b " + iname + ") " + iname + " {\n\tif a == 0 || b == 0 {\n\t\treturn 0\n\t}\n\tr := a * b\n" + "\tif r/b != a || (a == -1 && b == -1<<63) || (b == -1 && a == -1<<63) {\n\t\tpanic(\"Alien int overflow: exceeds the Go view's 64-bit range\")\n\t}\n\treturn r\n}\n\n")
      : ""
  ) + (
    al_truthy(anyNum)
      ? ("// Alien `num` (any number) is an any holding an int64 or a float64; mixing the two panics, as Alien raises a type error.\n" + "func alNumInt(x any) (" + iname + ", bool) {\n\tswitch v := x.(type) {\n\tcase int64:\n\t\treturn v, true\n\tcase int:\n\t\treturn " + iname + "(v), true\n\t}\n\treturn 0, false\n}\n\n" + "func alNumArith(a, b any, op byte) any {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn alIntAdd(ai, bi)\n\t\tcase '-':\n\t\t\treturn alIntSub(ai, bi)\n\t\t}\n\t\treturn alIntMul(ai, bi)\n\t}\n" + "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tswitch op {\n\t\tcase '+':\n\t\t\treturn af + bf\n\t\tcase '-':\n\t\t\treturn af - bf\n\t\t}\n\t\treturn af * bf\n\t}\n" + "\tpanic(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\")\n}\n\n" + "func alNumAdd(a, b any) any { return alNumArith(a, b, '+') }\n\n" + "func alNumSub(a, b any) any { return alNumArith(a, b, '-') }\n\n" + "func alNumMul(a, b any) any { return alNumArith(a, b, '*') }\n\n")
      : ""
  ) + (
    (used.has("num_lt") || used.has("num_gt") || used.has("num_le") || used.has("num_ge"))
      ? ("func alNumCmp(a, b any) int {\n\tai, aok := alNumInt(a)\n\tbi, bok := alNumInt(b)\n\tif aok && bok {\n\t\tif ai < bi {\n\t\t\treturn -1\n\t\t} else if ai > bi {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" + "\taf, afok := a.(float64)\n\tbf, bfok := b.(float64)\n\tif afok && bfok {\n\t\tif af < bf {\n\t\t\treturn -1\n\t\t} else if af > bf {\n\t\t\treturn 1\n\t\t}\n\t\treturn 0\n\t}\n" + "\tpanic(\"Alien num comparison: cannot mix int and f64\")\n}\n\n" + "func alNumLt(a, b any) bool { return alNumCmp(a, b) < 0 }\n\n" + "func alNumGt(a, b any) bool { return alNumCmp(a, b) > 0 }\n\n" + "func alNumLe(a, b any) bool { return alNumCmp(a, b) <= 0 }\n\n" + "func alNumGe(a, b any) bool { return alNumCmp(a, b) >= 0 }\n\n")
      : ""
  ));
}

/** Python checked `num` helpers: mixing an int with a float raises TypeError, as Alien does. */
// local
function xarT11PyNumHelpers(): string {
  return ("def _al_num_chk(a, b):  # Alien `num`: an exact int or a float; mixing the two is a type error as in Alien\n" + "    if isinstance(a, bool) or isinstance(b, bool) or (type(a) is float) != (type(b) is float):\n" + "        raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")\n" + "def al_num_add(a, b): _al_num_chk(a, b); return a + b\n" + "def al_num_sub(a, b): _al_num_chk(a, b); return a - b\n" + "def al_num_mul(a, b): _al_num_chk(a, b); return a * b\n");
}

/** Erlang checked `num` helpers appended after the module's functions when the prepared AST calls them. */
export function xarT11ErlNumHelpers(info: unknown): string {
  if ((!(al_truthy((() => {
    const h = info.get("helpers");
    return (al_bool(h.has("num_add")) || (al_bool(h.has("num_sub")) || al_bool(h.has("num_mul"))));
  })())))) {
    return "";
  } else {
    return ("%% Alien `num`: an exact integer or a float; mixing the two is a type error as in Alien\n" + "al_num_add(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A + B;\n" + "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" + "al_num_sub(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A - B;\n" + "al_num_sub(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n" + "al_num_mul(A, B) when is_integer(A), is_integer(B); is_float(A), is_float(B) -> A * B;\n" + "al_num_mul(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).\n\n");
  }
}

/**
 * Parameter list, return marker and return type of a definition, the pieces a generated forwarder or
 * interface method reuses verbatim.
 */
export function xarDefSigParts(d: unknown): unknown {
  const params = xarStripRestMarker(head(tail(tail(d))), null);
  const rest = tail(tail(tail(d)));
  const [hasRet, rawRet, _hc, _cs, _rq, _en, _dc, _body] = xarSplitDefunPartsEv(rest, null);
  return [params, hasRet, rawRet];
}

/**
 * Recognize a `!`-prefixed symbol in a type-argument position (a static capability `!io`, a declared
 * `!e` effect variable, or a `!Type` uniqueness sigil), which is the only shape an effect argument takes.
 */
export function xarBangSymP(x: unknown): boolean {
  return (
    symbolp(x)
      ? (() => {
        const s = al_str(x);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Lowercased name of a `!`-prefixed symbol with the sigil removed (`!fs-ro` -> `fs-ro`). */
export function xarBangSymName(x: unknown): string {
  const s = al_str(x);
  return stringDowncase(al_sub(s, 1n, al_len(s)));
}

/** Recognize a static capability argument (`!io`, `!fs-ro`, ...) applied to an effect-parameterized type. */
export function xarCapTypeArgP(x: unknown): boolean {
  return (al_truthy(xarBangSymP(x)) ? xarCapNameValidP(xarBangSymName(x)) : null);
}

/**
 * Recognize an effect argument filling a slot the applied header does not resolve: when the type constructor is
 * imported or otherwise unknown, a `!`-symbol naming one of the enclosing function's declared effect variables is
 * an effect argument, never a value type (a `!Node` uniqueness sigil names no effect variable and stays a value).
 */
export function xarEvsetEffArgP(a: unknown, tp: unknown, evset: unknown): boolean {
  return (
    al_equal(tp, "")
      ? (
        (!(evset === null))
          ? (al_truthy(xarBangSymP(a)) ? al_bool(evset.has(stringDowncase(al_str(a)))) : null)
          : null
      )
      : null
  );
}

/** Recognize built-in Alien type constructors whose arguments must never be stripped as user effect arguments. */
export function xarBuiltinTypeCtorP(hn: string): boolean {
  return (
    al_equal(hn, "?")
      ? true
      : (
        al_equal(hn, "or")
          ? true
          : (
            al_equal(hn, "tuple")
              ? true
              : (
                al_equal(hn, "values")
                  ? true
                  : (
                    al_equal(hn, "future")
                      ? true
                      : (
                        al_equal(hn, "pid")
                          ? true
                          : (
                            al_equal(hn, "list")
                              ? true
                              : (
                                al_equal(hn, "vec")
                                  ? true
                                  : (
                                    al_equal(hn, "pvec")
                                      ? true
                                      : (
                                        al_equal(hn, "map")
                                          ? true
                                          : (
                                            al_equal(hn, "pair")
                                              ? true
                                              : (
                                                al_equal(hn, "fn")
                                                  ? true
                                                  : (al_equal(hn, "function") ? true : (al_equal(hn, "struct") ? true : xarPrimVecHeadP(hn)))
                                              )
                                          )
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
 * Recognize one erased effect argument of a type application: a capability (`!io`), a capability set
 * (`(!io !fs)`), the pure spec `()` (on declared effect slots or unresolved constructors), any `!`-symbol
 * filling a declared `!e` slot of the applied header, or a declared effect variable applied to an unresolved constructor.
 */
export function xarEffTypeArgP(a: unknown, tp: unknown, evset: unknown): boolean {
  const tpEff = (stringp(tp) ? xarEffVarStrP(tp) : null);
  if (al_truthy(xarBangSymP(a))) {
    return al_or(xarCapTypeArgP(a), () => (al_truthy(tpEff) ? tpEff : xarEvsetEffArgP(a, tp, evset)));
  } else if ((a === null)) {
    return (al_truthy(tpEff) ? tpEff : al_equal(tp, ""));
  } else if ((pairp(a) && al_truthy(xarProperListP(a)) && al_truthy(xarAllP(a, xarEffSymValidP)))) {
    return true;
  } else {
    return null;
  }
}

/**
 * Walk a type application's arguments against the applied declaration's header parameters in
 * lockstep, dropping every argument that fills an `!e` effect slot (or names a capability directly).
 */
export function xarStripEffArgsLoop(args: unknown, tps: unknown, evset: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const tp = (pairp(tps) ? head(tps) : "");
    const remTps = (pairp(tps) ? tail(tps) : null);
    if (al_truthy(xarEffTypeArgP(a, tp, evset))) {
      return xarStripEffArgsLoop(tail(args), remTps, evset, acc);
    } else {
      return xarStripEffArgsLoop(tail(args), remTps, evset, cons(a, acc));
    }
  }
}

/**
 * Cheap guard: could any argument be an effect spec at all (so the applied header is resolved only
 * for the rare effect-parameterized application)?
 */
export function xarAnyEffShapedArgP(args: unknown): boolean {
  if ((!pairp(args))) {
    return null;
  } else if (((head(args) === null) ||
    al_truthy(xarBangSymP(head(args))) ||
    (pairp(head(args)) &&
      al_truthy(xarProperListP(head(args))) &&
      al_truthy(xarAllP(head(args), xarEffSymValidP))))) {
    return true;
  } else {
    return xarAnyEffShapedArgP(tail(args));
  }
}

/**
 * Erase effect arguments from `(Router !io)` / `(Route str i64 !io)` / `(Router ())` so every target's
 * type parameter list carries value types only; built-in constructors, uniqueness sigils (`!vec`, `!Node`),
 * and the `compact` view are untouched.
 */
export function xarStripEffTypeArgs(args: unknown, hn: unknown, stbl: unknown, modCtx: unknown): unknown {
  if ((al_truthy(xarBuiltinTypeCtorP(hn)) || (!al_truthy(xarAnyEffShapedArgP(args))))) {
    return args;
  } else {
    return xarStripEffArgsLoop(args, xarResolveTypeTparams(hn, stbl, modCtx), xarCurEvset(stbl), null);
  }
}

/**
 * Literal natural-number length of a length-indexed vector annotation, or -1 when the argument is
 * missing, is not an integer literal, is negative, or exceeds i64 (`(vec T n)` with a symbolic `n`
 * stays unindexed).
 */
export function xarVecLenLit(x: unknown): bigint {
  if ((numberp(x) && (!f64p(x)) && (x >= 0n) && (x <= 9223372036854775807n))) {
    return x;
  } else {
    return -1n;
  }
}

/** Declared length of `(vec T N)` / `(pvec T N)`, or -1 for a plain one-argument vector annotation. */
export function xarVecTailLen(args: unknown): bigint {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    return xarVecLenLit(head(tail(args)));
  } else {
    return -1n;
  }
}

/** Declared length of a primitive `(f64-vec N)`-style annotation, or -1 when it carries no literal length. */
export function xarPrimVecLen(args: unknown): bigint {
  if ((pairp(args) && (tail(args) === null))) {
    return xarVecLenLit(head(args));
  } else {
    return -1n;
  }
}

/** Recognize the five length-indexable primitive vector heads (`f64-vec`, `i64-vec`, `f32-vec`, `i32-vec`, `u8-vec`). */
export function xarPrimVecHeadP(nm: string): boolean {
  return (
    al_equal(nm, "f64-vec") ||
    (
      al_equal(nm, "i64-vec") ||
      (al_equal(nm, "f32-vec") || (al_equal(nm, "i32-vec") || al_equal(nm, "u8-vec")))
    )
  );
}

/** `/* len=N * /` provenance comment appended to targets whose type system cannot carry the length itself. */
export function xarLenCmt(n: bigint): string {
  return (" /* len=" + al_str(n) + " */");
}

/** Element type of a primitive length-indexed vector in Python, JS/TS, or Rust (Rust uses it to build `[T; N]`). */
export function xarPrimVecElem(nm: string, lang: string): string {
  if (al_equal(nm, "f64-vec")) {
    return xarLangCase(lang, "float", "number", "f64");
  } else if (al_equal(nm, "f32-vec")) {
    return xarLangCase(lang, "float", "number", "f32");
  } else if (al_equal(nm, "i64-vec")) {
    return xarLangCase(lang, "int", "bigint", "i64");
  } else if (al_equal(nm, "i32-vec")) {
    return xarLangCase(lang, "int", "number", "i32");
  } else {
    return xarLangCase(lang, "int", "number", "u8");
  }
}

/** Go element type of a primitive length-indexed vector, used to build `[]T /* len=N * /`. */
export function xarGoPrimVecElem(nm: string): string {
  if (al_equal(nm, "f64-vec")) {
    return "float64";
  } else if (al_equal(nm, "f32-vec")) {
    return "float32";
  } else if (al_equal(nm, "i64-vec")) {
    return "int64";
  } else if (al_equal(nm, "i32-vec")) {
    return "int32";
  } else {
    return "uint8";
  }
}

/** C++20 element type of a primitive length-indexed vector, used to build `std::vector<T> /* len=N * /`. */
export function xarCppPrimVecElem(nm: string): string {
  if (al_equal(nm, "f64-vec")) {
    return "double";
  } else if (al_equal(nm, "f32-vec")) {
    return "float";
  } else if (al_equal(nm, "i64-vec")) {
    return "int64_t";
  } else if (al_equal(nm, "i32-vec")) {
    return "int32_t";
  } else {
    return "uint8_t";
  }
}

/**
 * Erlang element type of a primitive length-indexed vector: Erlang lists carry no length, so
 * `(f64-vec N)` is the same `list(float())` its unindexed spelling renders as.
 */
export function xarErlPrimVecElem(nm: string): string {
  if ((al_equal(nm, "f64-vec") || al_equal(nm, "f32-vec"))) {
    return "float()";
  } else {
    return "integer()";
  }
}

/** Convert a declaration's generic type parameters (excluding `!`-prefixed effect variables) into collision-free target identifiers and a scoped lookup map. */
export function xarDisambigTparams(tps: unknown, kw: unknown, isGo: unknown): unknown {
  const [vtps, _evs] = xarPartitionTparams(tps);
  if ((vtps === null)) {
    return [null, null];
  } else {
    return xarDisambigTparamsLoop(vtps, kw, isGo, new Map(), null, new Map());
  }
}

/**
 * Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
 * sigil).
 */
export function xarKnownPrimTypeP(nm0: unknown): unknown {
  const [_ub, nm] = xarStripBang(nm0);
  return (
    al_equal(nm, "i64") ||
    (
      al_equal(nm, "int") ||
      (
        al_equal(nm, "fixnum") ||
        (
          al_equal(nm, "num") ||
          (
            al_equal(nm, "number") ||
            (
              al_equal(nm, "f64") ||
              (
                al_equal(nm, "float") ||
                (
                  al_equal(nm, "bool") ||
                  (
                    al_equal(nm, "boolean") ||
                    (
                      al_equal(nm, "str") ||
                      (
                        al_equal(nm, "string") ||
                        (
                          al_equal(nm, "sym") ||
                          (
                            al_equal(nm, "symbol") ||
                            (
                              al_equal(nm, "slice") ||
                              (
                                al_equal(nm, "f64-vec") ||
                                (
                                  al_equal(nm, "i64-vec") ||
                                  (
                                    al_equal(nm, "f32-vec") ||
                                    (
                                      al_equal(nm, "i32-vec") ||
                                      (
                                        al_equal(nm, "u8-vec") ||
                                        (
                                          al_equal(nm, "vec") ||
                                          (
                                            al_equal(nm, "vector") ||
                                            (
                                              al_equal(nm, "pvec") ||
                                              (
                                                al_equal(nm, "map") ||
                                                (
                                                  al_equal(nm, "pid") ||
                                                  (
                                                    al_equal(nm, "any") ||
                                                    (
                                                      al_equal(nm, "val") ||
                                                      (
                                                        al_equal(nm, "list") ||
                                                        (
                                                          al_equal(nm, "pair") ||
                                                          (
                                                            al_equal(nm, "tuple") ||
                                                            (
                                                              al_equal(nm, "future") ||
                                                              (
                                                                al_equal(nm, "fn") ||
                                                                (al_equal(nm, "function") || (al_equal(nm, "values") || al_equal(nm, "struct")))
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file. */
export function xarAllTparamsHasP(nm: unknown, stbl: unknown): unknown {
  return (
    (!(stbl === null))
      ? (() => {
        const atp = stbl.get("__all_tparams");
        return (al_bool((!(atp === null))) && al_bool(atp.has(nm)));
      })()
      : null
  );
}

/**
 * Look up the declared type-parameter list for a generic type across qualified, module-local,
 * imported, and top-level scopes.
 */
export function xarResolveTypeTparams(hn: unknown, stbl: unknown, modCtx: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const sl = xarLastSlashLoop(hn, 0n, al_len(hn), -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < al_len(hn)))) {
      const pfx = al_sub(hn, 0n, sl);
      const mem = al_sub(hn, al_wrap((sl + 1n)), al_len(hn));
      const al = ((modCtx === null) ? null : modCtx.get(("__al_" + pfx)));
      const tm = ((al === null) ? pfx : al);
      return stbl.get(("__type_tparams_" + tm + "/" + mem));
    } else {
      const hitCm = (
        (modCtx === null)
          ? null
          : (() => {
            const cm = modCtx.get("__curmod");
            if ((cm === null)) {
              return null;
            } else {
              return stbl.get(("__type_tparams_" + cm + "/" + hn));
            }
          })()
      );
      if ((!(hitCm === null))) {
        return hitCm;
      } else {
        const uq = ((modCtx === null) ? null : modCtx.get(("__uq_" + hn)));
        const hitUq = ((uq === null) ? null : stbl.get(("__type_tparams_" + uq + "/" + hn)));
        if ((!(hitUq === null))) {
          return hitUq;
        } else {
          return stbl.get(("__type_tparams_" + hn));
        }
      }
    }
  }
}

/**
 * Check whether a type name resolves to a known non-generic (0-arity) struct or ADT in the current
 * module context.
 */
export function xarHasZeroTypeInCtxP(nm: unknown, stbl: unknown, modCtx: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    const sl = xarLastSlashLoop(nm, 0n, al_len(nm), -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < al_len(nm)))) {
      const pfx = al_sub(nm, 0n, sl);
      const mem = al_sub(nm, al_wrap((sl + 1n)), al_len(nm));
      const al = ((modCtx === null) ? null : modCtx.get(("__al_" + pfx)));
      const tm = ((al === null) ? pfx : al);
      return (
        al_bool(stbl.has(("__type_" + tm + "/" + mem))) &&
        al_bool((stbl.get(("__type_tparams_" + tm + "/" + mem)) === null))
      );
    } else {
      const hitCm = (
        (modCtx === null)
          ? null
          : (() => {
            const cm = modCtx.get("__curmod");
            return (
              al_bool((!(cm === null))) &&
              (
                al_bool(stbl.has(("__type_" + cm + "/" + nm))) &&
                al_bool((stbl.get(("__type_tparams_" + cm + "/" + nm)) === null))
              )
            );
          })()
      );
      if (al_truthy(hitCm)) {
        return true;
      } else {
        const uq = ((modCtx === null) ? null : modCtx.get(("__uq_" + nm)));
        if (((!(uq === null)) &&
          stbl.has(("__type_" + uq + "/" + nm)) &&
          (stbl.get(("__type_tparams_" + uq + "/" + nm)) === null))) {
          return true;
        } else {
          return (
            (al_bool(stbl.has(nm)) || al_bool(stbl.has(("__type_" + nm)))) &&
            al_bool((stbl.get(("__type_tparams_" + nm)) === null))
          );
        }
      }
    }
  }
}

/**
 * Return true when every element of a list is a valid Alien type expression in the current module
 * context.
 */
export function xarIsTypeExprListCtxP(xs: unknown, stbl: unknown, tpset: unknown, modCtx: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xarIsTypeExprCtxP(head(xs), stbl, tpset, modCtx)))) {
    return xarIsTypeExprListCtxP(tail(xs), stbl, tpset, modCtx);
  } else {
    return null;
  }
}

/**
 * Validate whether an S-expression is a well-formed Alien type annotation (primitive, generic param,
 * compound, or user type).
 */
export function xarIsTypeExprCtxP(ty: unknown, stbl: unknown, tpset: unknown, modCtx: unknown): unknown {
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
    if (al_truthy(isb)) {
      return al_or(
        xarKnownPrimTypeP(nm),
        () => (((!(tpset === null)) && tpset.has(nm)) ? true : xarAllTparamsHasP(nm, stbl))
      );
    } else {
      return al_or(
        xarKnownPrimTypeP(nm),
        () => (
          ((!(tpset === null)) && tpset.has(nm))
            ? true
            : al_or(xarAllTparamsHasP(nm, stbl), () => xarHasZeroTypeInCtxP(nm, stbl, modCtx))
        )
      );
    }
  } else if ((pairp(ty) &&
    al_truthy(xarProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    (!(al_eq(head(ty), true))))) {
    const [isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = tail(ty);
    const n = xarProperListLen(args);
    if ((al_truthy(isb) && al_equal(hn, "vec"))) {
      return (
        ((n === 1n) || ((n === 2n) && (xarVecTailLen(args) >= 0n)))
          ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx)
          : null
      );
    } else if ((al_truthy(isb) && al_equal(hn, "map"))) {
      return ((n === 2n) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      return (al_bool((n === 1n)) && al_bool((xarPrimVecLen(args) >= 0n)));
    } else if (al_truthy(isb)) {
      return null;
    } else if ((al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      return (
        ((n === 1n) || ((n === 2n) && (xarVecTailLen(args) >= 0n)))
          ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx)
          : null
      );
    } else if ((al_equal(hn, "list") || al_equal(hn, "?") || al_equal(hn, "future"))) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return ((n === 2n) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarStrEq2(hn, "values", "tuple"))) {
      return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx);
    } else if (al_equal(hn, "struct")) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if (al_equal(hn, "or")) {
      return ((n >= 2n) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null);
    } else if (al_equal(hn, "pid")) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return (
        al_truthy(((n === 2n) ? true : ((n === 3n) ? xarEffSpecValidP(head(tail(tail(args)))) : null)))
          ? (
            al_truthy(xarProperListP(head(args)))
              ? (
                al_truthy(xarIsTypeExprListCtxP(head(args), stbl, tpset, modCtx))
                  ? xarIsTypeExprCtxP(head(tail(args)), stbl, tpset, modCtx)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      const lowhd = stringDowncase(al_str(head(ty)));
      const tps = xarResolveTypeTparams(lowhd, stbl, modCtx);
      const vargs = xarStripEffTypeArgs(args, lowhd, stbl, modCtx);
      return (
        (!(tps === null))
          ? (
            (xarProperListLen(vargs) === xarProperListLen(xarValueTparams(tps)))
              ? xarIsTypeExprListCtxP(vargs, stbl, tpset, modCtx)
              : null
          )
          : null
      );
    }
  } else {
    return null;
  }
}

/** Convenience wrapper validating a type expression with local type parameters and no module context. */
export function xarIsTypeExprInP(ty: unknown, stbl: unknown, tpset: unknown): unknown {
  return xarIsTypeExprCtxP(ty, stbl, tpset, null);
}

/** Convenience wrapper validating a type expression against the top-level symbol table. */
export function xarIsTypeExprP(ty: unknown, stbl: unknown): unknown {
  return xarIsTypeExprCtxP(ty, stbl, null, null);
}

/**
 * Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
 * T)` and `(x T pred)` refinements.
 */
export function xarSplitTypedParam(item: unknown): unknown {
  if ((pairp(item) && symbolp(head(item)) && pairp(tail(item)))) {
    if ((tail(tail(item)) === null)) {
      return [head(item), true, head(tail(item)), null, null];
    } else if ((tail(tail(tail(item))) === null)) {
      return [head(item), true, head(tail(item)), true, head(tail(tail(item)))];
    } else {
      return [sym("_"), null, null, null, null];
    }
  } else if (symbolp(item)) {
    return [item, null, null, null, null];
  } else {
    return [sym("_"), null, null, null, null];
  }
}

/** Destructure a possibly typed field/parameter `(name Type)` into `(values sym has-ty ty)`. */
export function xarSplitTypedItem(item: unknown): unknown {
  const [sym_2, hasTy, ty, _hp, _p] = xarSplitTypedParam(item);
  return [sym_2, hasTy, ty];
}

/**
 * Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
 * Type)`.
 */
export function xarSplitLetLhs(lhs: unknown): unknown {
  if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
    return [head(lhs), true, head(tail(lhs))];
  } else {
    return [lhs, null, null];
  }
}

/** Find the index closing the parenthesis opened at index 0, or -1 when it is never closed. */
export function xarParenCloseIdx(s: unknown, i: unknown, n: unknown, depth: unknown): unknown {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === 40n)) {
    return xarParenCloseIdx(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)));
  } else if ((al_at(s, i) === 41n)) {
    if ((depth <= 1n)) {
      return i;
    } else {
      return xarParenCloseIdx(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)));
    }
  } else {
    return xarParenCloseIdx(s, al_wrap((i + 1n)), n, depth);
  }
}

/**
 * True only when a rendered type string is wrapped in ONE outer parenthesis pair, so a union of two
 * parenthesized function types is still parenthesized before `[]` or `| null` is appended.
 */
export function xarParenWrappedP(s: unknown): unknown {
  const n = al_len(s);
  return (
    al_bool((n >= 2n)) &&
    (
      al_bool((al_at(s, 0n) === 40n)) &&
      al_bool((xarParenCloseIdx(s, 0n, n, 0n) === al_wrap((n - 1n))))
    )
  );
}

/**
 * Splice a nested closed union's members into its parent so `(or i64 (or str bool))` renders as one
 * flat set of alternatives on every target (unions are associative, and Go block comments cannot
 * nest).
 */
export function xarFlattenOrArgsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(head(xs)) &&
    symbolp(head(head(xs))) &&
    al_truthy(xarProperListP(head(xs))) &&
    al_equal(stringDowncase(al_str(head(head(xs)))), "or"))) {
    return xarFlattenOrArgsLoop(tail(xs), xarRevAppend(xarFlattenOrArgs(tail(head(xs))), acc));
  } else {
    return xarFlattenOrArgsLoop(tail(xs), cons(head(xs), acc));
  }
}

/** Flatten the member list of a closed union, recursively splicing nested `(or ...)` members. */
export function xarFlattenOrArgs(xs: unknown): unknown {
  if (al_truthy(xarProperListP(xs))) {
    return xarFlattenOrArgsLoop(xs, null);
  } else {
    return xs;
  }
}

/**
 * Recognize the `nil` member of a closed union, written either as the empty list or as the bare
 * symbol `nil`, so `(or T nil)` can be hoisted into the nullable wrapper every target spells itself.
 */
export function xarTyNilMemberP(x: unknown): unknown {
  return (al_bool((x === null)) || (symbolp(x) && al_equal(stringDowncase(al_str(x)), "nil")));
}

/** Partition a flattened union member list into "saw a nil member" plus the surviving members. */
export function xarOrSplitNilLoop(xs: unknown, has: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return [has, reverse(acc)];
  } else if (al_truthy(xarTyNilMemberP(head(xs)))) {
    return xarOrSplitNilLoop(tail(xs), true, acc);
  } else {
    return xarOrSplitNilLoop(tail(xs), has, cons(head(xs), acc));
  }
}

/** Recognize the nullable wrapper `(? T)` so a canonicalized union never nests two of them. */
export function xarTyOptP(ty: unknown): unknown {
  return (
    pairp(ty) &&
    (
      symbolp(head(ty)) &&
      (al_bool((!(head(ty) === null))) && (al_equal(al_str(head(ty)), "?") && pairp(tail(ty))))
    )
  );
}

/**
 * Canonicalize a closed union that lists `nil` among its members into the nullable wrapper `(? T)`,
 * so every target emits its own idiomatic nullable spelling instead of falling back to the dynamic
 * `Any`/`unknown`/`AlienVal`/`any` type that a literal `nil` alternative would otherwise force.
 */
export function xarCanonOrNilTy(ty: unknown): unknown {
  if ((!(pairp(ty) && symbolp(head(ty)) && (!(head(ty) === null)) && al_truthy(xarProperListP(ty))))) {
    return ty;
  } else {
    const hn = stringDowncase(al_str(head(ty)));
    if (al_equal(hn, "or")) {
      const [hasNil, mems] = xarOrSplitNilLoop(xarFlattenOrArgs(tail(ty)), null, null);
      if ((!al_truthy(hasNil))) {
        return ty;
      } else {
        const base = ((mems === null) ? null : ((tail(mems) === null) ? head(mems) : cons(sym("or"), mems)));
        if ((base === null)) {
          return null;
        } else {
          return [sym("?"), xarCanonOrNilTy(base)];
        }
      }
    } else if ((al_equal(hn, "?") && pairp(tail(ty)))) {
      const inner = xarCanonOrNilTy(head(tail(ty)));
      if (al_truthy(xarTyOptP(inner))) {
        return inner;
      } else if (al_eq(inner, head(tail(ty)))) {
        return ty;
      } else {
        return [sym("?"), inner];
      }
    } else {
      return ty;
    }
  }
}

/**
 * Resolve a bare, non-generic type-alias name to the type expression it was declared with, honoring
 * module-qualified names, the enclosing module, and unqualified imports; nil when it names no alias.
 */
export function xarTypeAliasTarget(ty: unknown, env: unknown, stbl: unknown): unknown {
  if (((stbl === null) || (ty === null) || (!symbolp(ty)))) {
    return null;
  } else {
    const raw = al_str(ty);
    const n = al_len(raw);
    const sl = xarLastSlashLoop(raw, 0n, n, -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const meml = stringDowncase(al_sub(raw, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      return stbl.get(("__type_target_" + tm + "/" + meml));
    } else {
      const low = stringDowncase(raw);
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      const hitCm = ((cm === null) ? null : stbl.get(("__type_target_" + cm + "/" + low)));
      if ((!(hitCm === null))) {
        return hitCm;
      } else {
        const uq = ((env === null) ? null : xarEnvUnqual(env));
        const tm = ((uq === null) ? null : uq.get(low));
        const hitUq = ((tm === null) ? null : stbl.get(("__type_target_" + tm + "/" + low)));
        if ((!(hitUq === null))) {
          return hitUq;
        } else {
          return stbl.get(("__type_target_" + low));
        }
      }
    }
  }
}

/**
 * Follow a chain of bare type aliases to the underlying type expression, bounded so a cyclic
 * declaration can never spin, and returning the original expression when nothing resolves.
 */
export function xarExpandTyAlias(ty: unknown, env: unknown, stbl: unknown, depth: unknown): unknown {
  if ((depth <= 0n)) {
    return ty;
  } else {
    const tgt = xarTypeAliasTarget(ty, env, stbl);
    if ((tgt === null)) {
      return ty;
    } else {
      return xarExpandTyAlias(tgt, env, stbl, al_wrap((depth - 1n)));
    }
  }
}

/**
 * Drop duplicate rendered union alternatives, preserving first-occurrence order, so targets that
 * collapse several Alien types onto one spelling (`sym` and `str` both become `str` in Python) do
 * not print that spelling twice.
 */
export function xarDedupStrsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (seen.has(head(xs))) {
    return xarDedupStrsLoop(tail(xs), seen, acc);
  } else {
    return xarDedupStrsLoop(tail(xs), mapPut(seen, head(xs), true), cons(head(xs), acc));
  }
}

/** Deduplicate a list of rendered type strings in declaration order. */
export function xarDedupStrs(xs: unknown): unknown {
  return xarDedupStrsLoop(xs, new Map(), null);
}

/**
 * Remove `/* ... * /` spans from a rendered type string so a nested union comment never lands inside
 * an enclosing union comment (block comments nest in neither Go nor C++).
 */
export function xarStripBlkCmts(s: unknown): unknown {
  const i = stringFind(s, "/*", 0n);
  if ((i < 0n)) {
    return s;
  } else {
    const e = stringFind(s, "*/", al_wrap((i + 2n)));
    if ((e < 0n)) {
      return s;
    } else {
      return xarStripBlkCmts((xarTrim(al_sub(s, 0n, i)) + al_sub(s, al_wrap((e + 2n)), al_len(s))));
    }
  }
}

/** Strip embedded block comments from every rendered union alternative in order. */
export function xarStripBlkCmtsList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarStripBlkCmtsList(tail(xs), cons(xarStripBlkCmts(head(xs)), acc));
  }
}

/** Render a list of Alien type expressions into target-language type strings in order. */
export function xarRenderTypeListIn(tys: unknown, lang: unknown, kw: unknown, env: unknown, stbl: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarRenderTypeListIn(tail(tys), lang, kw, env, stbl, cons(xarRenderTypeIn(head(tys), lang, kw, env, stbl), acc));
  }
}

/** Render a list of Alien type expressions without a lexical/module scope environment. */
export function xarRenderTypeList(tys: unknown, lang: unknown, kw: unknown, stbl: unknown, acc: unknown): unknown {
  return xarRenderTypeListIn(tys, lang, kw, null, stbl, acc);
}

/** Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`). */
export function xarTsFnArgsLoop(tys: unknown, idx: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarTsFnArgsLoop(tail(tys), al_wrap((idx + 1n)), cons(("a" + al_str(idx) + ": " + head(tys)), acc));
  }
}

/**
 * Translate an Alien type expression (primitives, typed arrays, containers, closed unions, typed
 * actor handles, `values`, `fn`, user/generic types) into Python, TS, or Rust syntax.
 */
export function xarRenderTypeIn(ty0: unknown, lang: unknown, kw: unknown, env: unknown, stbl: unknown): unknown {
  const ty = xarCanonOrNilTy(ty0);
  const isJs = xarStrEq2(lang, "js", "ts");
  if (symbolp(ty)) {
    const [isb, nm0] = xarStripBang(stringDowncase(al_str(ty)));
    const nm = nm0;
    const rawSym = (al_truthy(isb) ? al_sub(al_str(ty), 1n, al_len(al_str(ty))) : al_str(ty));
    const effTp = xarEffTpset(null, stbl);
    if (((!(effTp === null)) && effTp.has(nm))) {
      const hit = effTp.get(nm);
      if (stringp(hit)) {
        return hit;
      } else {
        return xarPascalIdent(nm, kw);
      }
    } else if (al_truthy(xarStrEq2(nm, "i64", "fixnum"))) {
      return xarLangCase(lang, "int", "bigint", "i64");
    } else if (al_equal(nm, "int")) {
      return xarLangCase(lang, "int", "bigint", xarT11IntName(stbl, "rust"));
    } else if (al_truthy(xarStrEq2(nm, "num", "number"))) {
      return xarLangCase(lang, "int | float", "(bigint | number)", xarT11NumName(stbl));
    } else if (al_truthy(xarStrEq2(nm, "f64", "float"))) {
      return xarLangCase(lang, "float", "number", "f64");
    } else if (al_truthy(xarStrEq2(nm, "bool", "boolean"))) {
      if (al_truthy(isJs)) {
        return "boolean";
      } else {
        return "bool";
      }
    } else if (al_truthy(xarStrEq2(nm, "str", "string"))) {
      return xarLangCase(lang, "str", "string", "String");
    } else if (al_truthy(xarStrEq2(nm, "sym", "symbol"))) {
      return xarLangCase(lang, "str", "string", "Symbol");
    } else if (al_equal(nm, "slice")) {
      return xarLangCase(lang, "str", "string", "&str");
    } else if (al_equal(nm, "f64-vec")) {
      return xarLangCase(lang, "list[float]", "Float64Array", "Vec<f64>");
    } else if (al_equal(nm, "i64-vec")) {
      return xarLangCase(lang, "list[int]", "bigint[]", "Vec<i64>");
    } else if (al_equal(nm, "f32-vec")) {
      return xarLangCase(lang, "list[float]", "Float32Array", "Vec<f32>");
    } else if (al_equal(nm, "i32-vec")) {
      return xarLangCase(lang, "list[int]", "Int32Array", "Vec<i32>");
    } else if (al_equal(nm, "u8-vec")) {
      return xarLangCase(lang, "list[int]", "Uint8Array", "Vec<u8>");
    } else if (al_equal(nm, "pid")) {
      return "Pid";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return xarLangCase(lang, "Any", "unknown", "Val");
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return xarLangCase(lang, "list[Any]", "readonly unknown[]", "Vec<Val>");
    } else if (al_equal(nm, "map")) {
      return xarLangCase(lang, "dict[Any, Any]", "ReadonlyMap<unknown, unknown>", "HashMap<Val, Val>");
    } else if (al_equal(nm, "pair")) {
      return xarLangCase(lang, "tuple[Any, Any]", "[unknown, unknown]", "(Val, Val)");
    } else if (al_equal(nm, "future")) {
      return xarLangCase(lang, "Future[Any]", "Promise<any>", "Future<Value>");
    } else if (al_equal(nm, "tuple")) {
      return xarLangCase(lang, "tuple[Any, ...]", "readonly unknown[]", "Vec<Val>");
    } else if ((env === null)) {
      return xarLookupPascal(rawSym, stbl, kw);
    } else {
      return xarLookupPascalIn(rawSym, env, stbl, kw, lang);
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(ty))));
    const args = xarStripEffTypeArgs(tail(ty), hn, stbl, xarEnvToModCtx(env));
    const stblSub = xarStblRustDyn(stbl, lang);
    if (al_equal(hn, "?")) {
      const inner = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      if (al_equal(lang, "py")) {
        return (inner + " | None");
      } else if (al_equal(lang, "js")) {
        return ("(" + inner + " | null)");
      } else if (al_equal(lang, "ts")) {
        if ((al_truthy(xarStrContainsP(inner, "=>")) && (!al_truthy(xarParenWrappedP(inner))))) {
          return ("(" + inner + ") | null");
        } else {
          return (inner + " | null");
        }
      } else {
        return ("Option<" + inner + ">");
      }
    } else if (al_equal(hn, "tuple")) {
      const ts = xarRenderTypeListIn(args, lang, kw, env, stblSub, null);
      return xarLangCase(lang, ((ts === null) ? "tuple[()]" : ("tuple[" + stringJoin(ts, ", ") + "]")), ("[" + stringJoin(ts, ", ") + "]"), ((ts === null) ? "()" : ((tail(ts) === null) ? ("(" + head(ts) + ",)") : ("(" + stringJoin(ts, ", ") + ")"))));
    } else if (al_equal(hn, "future")) {
      const elem = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarLangCase(lang, "Any", "any", "Value")
      );
      return xarLangCase(lang, ("Future[" + elem + "]"), ("Promise<" + elem + ">"), ("Future<" + elem + ">"));
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const elem = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      const vlen = (al_equal(hn, "list") ? -1n : xarVecTailLen(args));
      const tsArr = (
        ((al_truthy(xarStrContainsP(elem, "=>")) ||
            al_truthy(xarStrContainsP(elem, " | ")) ||
            al_truthy(xarStrContainsP(elem, "/*")) ||
            ((al_len(elem) >= 9n) && al_equal(al_sub(elem, 0n, 9n), "readonly "))) &&
          (!al_truthy(xarParenWrappedP(elem))))
          ? ("readonly (" + elem + ")[]")
          : ("readonly " + elem + "[]")
      );
      if ((vlen < 0n)) {
        return xarLangCase(lang, ("list[" + elem + "]"), tsArr, ("Vec<" + elem + ">"));
      } else if (al_equal(lang, "py")) {
        return ("Annotated[list[" + elem + "], " + al_str(vlen) + "]");
      } else if (al_equal(lang, "js")) {
        return ("Array<" + elem + ">");
      } else if (al_equal(lang, "ts")) {
        return (tsArr + xarLenCmt(vlen));
      } else {
        return ("[" + elem + "; " + al_str(vlen) + "]");
      }
    } else if (al_truthy(xarPrimVecHeadP(hn))) {
      const vlen = xarPrimVecLen(args);
      const base = xarRenderTypeIn(head(ty), lang, kw, env, stbl);
      if ((vlen < 0n)) {
        return base;
      } else if (al_equal(lang, "py")) {
        return ("Annotated[" + base + ", " + al_str(vlen) + "]");
      } else if (al_equal(lang, "js")) {
        return base;
      } else if (al_equal(lang, "ts")) {
        return (base + xarLenCmt(vlen));
      } else {
        return ("[" + xarPrimVecElem(hn, lang) + "; " + al_str(vlen) + "]");
      }
    } else if (al_equal(hn, "map")) {
      const kt = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarRenderTypeIn(head(tail(args)), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      return xarLangCase(lang, ("dict[" + kt + ", " + vt + "]"), ("ReadonlyMap<" + kt + ", " + vt + ">"), ("HashMap<" + kt + ", " + vt + ">"));
    } else if (al_equal(hn, "pair")) {
      const at = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      const bt = (
        (pairp(args) && pairp(tail(args)))
          ? xarRenderTypeIn(head(tail(args)), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      return xarLangCase(lang, ("tuple[" + at + ", " + bt + "]"), ("[" + at + ", " + bt + "]"), ("(" + at + ", " + bt + ")"));
    } else if (al_equal(hn, "values")) {
      const ts = xarRenderTypeListIn(args, lang, kw, env, stblSub, null);
      return xarLangCase(lang, ((ts === null) ? "tuple[()]" : ((tail(ts) === null) ? head(ts) : ("tuple[" + stringJoin(ts, ", ") + "]"))), ((pairp(ts) && (tail(ts) === null)) ? head(ts) : ("[" + stringJoin(ts, ", ") + "]")), ((ts === null) ? "()" : ((tail(ts) === null) ? head(ts) : ("(" + stringJoin(ts, ", ") + ")"))));
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const ps = (
        (pairp(args) && al_truthy(xarProperListP(head(args))))
          ? xarRenderTypeListIn(head(args), lang, kw, env, stblSub, null)
          : null
      );
      const rt = (
        (pairp(args) && pairp(tail(args)))
          ? xarRenderTypeIn(head(tail(args)), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      const rsDyn = (al_equal(lang, "rust") && (al_bool((!(stbl === null))) && al_bool(stbl.has("__rust_dyn_fn"))));
      return xarLangCase(lang, ("Callable[[" + stringJoin(ps, ", ") + "], " + rt + "]"), ("((" + xarTsFnArgsLoop(ps, 0n, null) + ") => " + rt + ")"), (
        al_truthy(rsDyn)
          ? ("Box<dyn Fn(" + stringJoin(ps, ", ") + ") -> " + rt + ">")
          : ("impl Fn(" + stringJoin(ps, ", ") + ") -> " + rt)
      ));
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarRenderTypeIn(head(args), lang, kw, env, stbl);
      } else {
        return xarRenderTypeIn(sym("any"), lang, kw, env, stbl);
      }
    } else if (al_equal(hn, "or")) {
      const ts = xarDedupStrs(xarRenderTypeListIn(xarFlattenOrArgs(args), lang, kw, env, stblSub, null));
      if ((ts === null)) {
        return xarRenderTypeIn(sym("any"), lang, kw, env, stblSub);
      } else if ((tail(ts) === null)) {
        return head(ts);
      } else if (al_equal(lang, "py")) {
        return stringJoin(ts, " | ");
      } else if (al_equal(lang, "js")) {
        return ("(" + stringJoin(ts, " | ") + ")");
      } else if (al_equal(lang, "ts")) {
        return stringJoin(ts, " | ");
      } else {
        return ("AlienVal<(" + stringJoin(ts, ", ") + ")>");
      }
    } else if (al_equal(hn, "pid")) {
      if (pairp(args)) {
        const m = xarRenderTypeIn(head(args), lang, kw, env, stblSub);
        if (al_equal(lang, "py")) {
          return ("Pid[" + m + "]");
        } else {
          return ("Pid<" + m + ">");
        }
      } else {
        return "Pid";
      }
    } else {
      const cname = (
        (env === null)
          ? xarLookupPascal(al_str(head(ty)), stbl, kw)
          : xarLookupPascalIn(al_str(head(ty)), env, stbl, kw, lang)
      );
      const ts = xarRenderTypeListIn(args, lang, kw, env, stblSub, null);
      if ((ts === null)) {
        return cname;
      } else if (al_equal(lang, "py")) {
        return (cname + "[" + stringJoin(ts, ", ") + "]");
      } else {
        return (cname + "<" + stringJoin(ts, ", ") + ">");
      }
    }
  } else {
    return xarRenderTypeIn(sym("any"), lang, kw, env, stbl);
  }
}

/** Translate an Alien type expression into target syntax without an active module scope. */
export function xarRenderType(ty: unknown, lang: unknown, kw: unknown, stbl: unknown): unknown {
  return xarRenderTypeIn(ty, lang, kw, null, stbl);
}

/** Insert a list of generic type-parameter names into a lookup set. */
export function xarTparamStrsToSet(tps: XarStrList, m: XarStrSet): XarStrSet {
  if ((tps === null)) {
    return m;
  } else {
    return xarTparamStrsToSet(tail(tps), mapPut(m, head(tps), true));
  }
}

/**
 * Check whether a compound type application carries a module-qualified constructor or an effect-shaped argument
 * (e.g. `(ExtRouter !e)`, `(ExtRouter !io)`, `(ExtRouter ())`, `(m/ExtBox i64)`) so single-field structs using
 * imported/external parameterized types are never split into two untyped fields.
 */
export function xarExtTypeAppP(ty: unknown, evset: unknown): boolean {
  return (
    pairp(ty)
      ? (
        symbolp(head(ty))
          ? (
            (!(head(ty) === null))
              ? (
                (!(al_eq(head(ty), true)))
                  ? (
                    al_truthy(xarProperListP(ty))
                      ? (
                        pairp(tail(ty))
                          ? (() => {
                            const hs = al_str(head(ty));
                            return ((stringFind(hs, "/", 0n) >= 0n) ? true : xarAnyEffArgForEvsetP(tail(ty), evset));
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
  );
}

/** True when any argument of a type application is a concrete capability, `()`, capability list, or active `!e`. */
export function xarAnyEffArgForEvsetP(args: unknown, evset: unknown): boolean {
  if ((!pairp(args))) {
    return null;
  } else if (al_truthy((() => {
    const a = head(args);
    return (
      (a === null)
        ? true
        : al_or(
          xarCapTypeArgP(a),
          () => al_or(
            xarEvsetEffArgP(a, "", evset),
            () => (pairp(a) ? (al_truthy(xarProperListP(a)) ? xarAllP(a, xarEffSymValidP) : null) : null)
          )
        )
    );
  })())) {
    return true;
  } else {
    return xarAnyEffArgForEvsetP(tail(args), evset);
  }
}

/**
 * Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
 * Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
 * typed field `(x i64)` (including imported effect-parameterized types) from a field list.
 */
export function xarStructFieldsCtx(form: unknown, stbl: unknown, tpset: unknown, modCtx: unknown): unknown {
  const r2 = tail(tail(form));
  if ((r2 === null)) {
    return null;
  } else if (pairp(tail(r2))) {
    return r2;
  } else {
    const f0 = head(r2);
    if ((f0 === null)) {
      return null;
    } else if (symbolp(f0)) {
      return r2;
    } else if (pairp(f0)) {
      if ((symbolp(head(f0)) &&
        pairp(tail(f0)) &&
        (tail(tail(f0)) === null) &&
        (al_truthy(xarIsTypeExprCtxP(head(tail(f0)), stbl, tpset, modCtx)) ||
          al_truthy(xarExtTypeAppP(head(tail(f0)), xarCurEvset(stbl)))))) {
        return r2;
      } else {
        return f0;
      }
    } else {
      return r2;
    }
  }
}

/** Extract normalized struct field specs using a local type-parameter set and no module context. */
export function xarStructFieldsWith(form: unknown, stbl: unknown, tpset: unknown): unknown {
  return xarStructFieldsCtx(form, stbl, tpset, null);
}

/** Extract normalized struct field specs by deriving the type- and effect-parameter sets from the struct header. */
export function xarStructFields(form: unknown, stbl: unknown): unknown {
  const [_sym, _raw, tps] = xarSplitTypeHdr(head(tail(form)));
  const tpset = xarTparamStrsToSet(xarValueTparams(tps), new Map());
  const stblTp = xarStblWithHdrParams(stbl, tpset, tps);
  return xarStructFieldsWith(form, stblTp, tpset);
}

/** Strip optional type annotations from struct/variant field specs, returning bare field name symbols. */
export function xarFieldNamesLoop(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [fnm, _has, _ty] = xarSplitTypedItem(head(fields));
    return xarFieldNamesLoop(tail(fields), cons(fnm, acc));
  }
}

/** Extract raw field type expressions (`nil` for untyped or type-parameterized fields) from struct/variant specs. */
export function xarFieldTysLoop(fields: unknown, tpset: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [_fnm, hasTy, ty] = xarSplitTypedItem(head(fields));
    const keep = (
      al_truthy(hasTy)
        ? (
          (!symbolp(ty))
            ? true
            : (
              (tpset === null)
                ? true
                : (() => {
                  const [_isb, nm] = xarStripBang(stringDowncase(al_str(ty)));
                  return al_bool((!tpset.has(nm)));
                })()
            )
        )
        : null
    );
    return xarFieldTysLoop(tail(fields), tpset, cons((al_truthy(keep) ? ty : null), acc));
  }
}

/**
 * Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
 * function body.
 */
export function xarSplitContractsLoop(forms: unknown, reqsRev: unknown, ensRev: unknown, decsRev: unknown): unknown {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hn = stringDowncase(al_str(head(head(forms))));
    if (al_equal(hn, "requires")) {
      return xarSplitContractsLoop(tail(forms), xarRevAppend(tail(head(forms)), reqsRev), ensRev, decsRev);
    } else if (al_equal(hn, "ensures")) {
      return xarSplitContractsLoop(tail(forms), reqsRev, xarRevAppend(tail(head(forms)), ensRev), decsRev);
    } else if (al_equal(hn, "decreases")) {
      return xarSplitContractsLoop(tail(forms), reqsRev, ensRev, xarRevAppend(tail(head(forms)), decsRev));
    } else {
      return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms];
    }
  } else {
    return [reverse(reqsRev), reverse(ensRev), reverse(decsRev), ((forms === null) ? [null] : forms)];
  }
}

/**
 * Recognize the twelve static capability/effect names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`,
 * `actors`, `jit`, `try`, `dyn`, `ffi`, `pure`).
 */
export function xarCapNameValidP(low: unknown): unknown {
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
                (
                  al_equal(low, "jit") ||
                  (
                    al_equal(low, "try") ||
                    (al_equal(low, "dyn") || (al_equal(low, "ffi") || al_equal(low, "pure")))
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

/** Validate a single static `!cap` capability annotation symbol. */
export function xarCapSymValidP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = al_str(x);
        return (
          (al_len(s) > 1n)
            ? ((al_at(s, 0n) === 33n) ? xarCapNameValidP(stringDowncase(al_sub(s, 1n, al_len(s)))) : null)
            : null
        );
      })()
      : null
  );
}

/** Validate a single `!`-prefixed capability or declared effect-variable symbol in a `def` header. */
export function xarCapSymValidEvP(x: unknown, evset: unknown): unknown {
  return al_or(
    xarCapSymValidP(x),
    () => (al_bool((!(evset === null))) && (symbolp(x) && al_bool(evset.has(stringDowncase(al_str(x))))))
  );
}

/** Validate that every element of a capability list `(!io !fs ...)` is a valid static capability symbol. */
export function xarCapListValidP(xs: unknown): boolean {
  return (al_truthy(xarProperListP(xs)) ? xarAllP(xs, xarCapSymValidP) : null);
}

/** Validate that every element of a capability/effect list is a static capability or declared effect variable. */
export function xarCapListValidEvP(xs: unknown, evset: unknown): boolean {
  return (
    al_truthy(xarProperListP(xs))
      ? xarAllP(xs, ((x) => {
        return xarCapSymValidEvP(x, evset);
      }))
      : null
  );
}

/** Check whether a form is a valid static capability spec (`!cap` or non-empty proper list `(!cap ...)`). */
export function xarCapSpecValidP(c0: unknown): unknown {
  return al_or(
    xarCapSymValidP(c0),
    () => (pairp(c0) ? (al_truthy(xarProperListP(c0)) ? xarCapListValidP(c0) : null) : null)
  );
}

/** Check whether a form is a valid `def` capability/effect spec under the function's declared effect-variable set. */
export function xarCapSpecValidEvP(c0: unknown, evset: unknown): unknown {
  return al_or(
    xarCapSymValidEvP(c0, evset),
    () => (pairp(c0) ? (al_truthy(xarProperListP(c0)) ? xarCapListValidEvP(c0, evset) : null) : null)
  );
}

/** Validate a single `!`-prefixed effect/capability symbol in `(fn (A ...) R eff)` type position. */
export function xarEffSymValidP(x: unknown): unknown {
  return (
    symbolp(x)
      ? (() => {
        const s = al_str(x);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
      })()
      : null
  );
}

/** Check whether a form is a valid 3rd-argument `(fn ...)` effect spec (`()`, `!pure`, `!cap`, `!e`, or `(!cap !e ...)`). */
export function xarEffSpecValidP(c0: unknown): unknown {
  return (
    (c0 === null)
      ? true
      : al_or(
        xarEffSymValidP(c0),
        () => (pairp(c0) ? (al_truthy(xarProperListP(c0)) ? xarAllP(c0, xarEffSymValidP) : null) : null)
      )
  );
}

/** Return true if a capability spec denotes pure-only (`!pure` or `(!pure ...)`). */
export function xarCapSpecPureP(c0: unknown): unknown {
  if (symbolp(c0)) {
    return al_equal(stringDowncase(al_str(c0)), "!pure");
  } else if ((pairp(c0) && al_truthy(xarProperListP(c0)))) {
    return xarAllP(c0, ((x) => {
      return (symbolp(x) && al_equal(stringDowncase(al_str(x)), "!pure"));
    }));
  } else {
    return null;
  }
}

/** Peel an optional static capability or declared effect-variable spec from a function header when followed by a body. */
export function xarSplitDefunCapEv(rest: unknown, evset: unknown): unknown {
  if ((pairp(rest) && pairp(tail(rest)))) {
    const c0 = head(rest);
    if (al_truthy(xarCapSpecValidEvP(c0, evset))) {
      return [true, c0, tail(rest)];
    } else {
      return [null, null, rest];
    }
  } else {
    return [null, null, rest];
  }
}

/**
 * Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
 * followed by a body.
 */
export function xarSplitDefunCap(rest: unknown): unknown {
  return xarSplitDefunCapEv(rest, null);
}

/** Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments. */
export function xarFmtCapSpecList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return ("(" + stringJoin(reverse(acc), " ") + ")");
  } else {
    return xarFmtCapSpecList(tail(xs), cons(al_str(head(xs)), acc));
  }
}

/** Render a single or list capability spec as readable Alien text for header comments. */
export function xarFmtCapSpec(c0: unknown): unknown {
  if (symbolp(c0)) {
    return al_str(c0);
  } else if (pairp(c0)) {
    return xarFmtCapSpecList(c0, null);
  } else {
    return "";
  }
}

/** Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters. */
export function xarSplitRetRefinementTp(rawret: unknown, stbl: unknown, tpset: unknown, modCtx: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xarProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null))) {
    const t0 = head(rawret);
    const p0 = head(tail(rawret));
    if (al_eq(p0, sym("result"))) {
      return [t0, true, p0];
    } else if (((!pairp(p0)) || al_truthy(xarIsTypeExprCtxP(rawret, stbl, tpset, modCtx)))) {
      return [rawret, null, null];
    } else {
      return [t0, true, p0];
    }
  } else {
    return [rawret, null, null];
  }
}

/**
 * Split a refined return type `(T pred)` from a compound type expression (such as `(list i64)`) in
 * function signatures.
 */
export function xarSplitRetRefinementCtx(rawret: unknown, stbl: unknown, modCtx: unknown): unknown {
  return xarSplitRetRefinementTp(rawret, stbl, null, modCtx);
}

/** Top-level wrapper splitting a refined return type `(T pred)` without a module context. */
export function xarSplitRetRefinement(rawret: unknown, stbl: unknown): unknown {
  return xarSplitRetRefinementCtx(rawret, stbl, null);
}

/** Peel an optional `-> RetType` annotation off the start of a function's body forms. */
export function xarSplitDefunBody(rest: unknown): unknown {
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    al_eq(head(rest), sym("->")) &&
    pairp(tail(rest)) &&
    pairp(tail(tail(rest))))) {
    return [true, head(tail(rest)), tail(tail(rest))];
  } else {
    return [null, null, ((rest === null) ? [null] : rest)];
  }
}

/** Parse a function header's optional return type, capability/effect spec (honoring declared `evset`), contract clauses, and body. */
export function xarSplitDefunPartsEv(rest: unknown, evset: unknown): unknown {
  const [hasRet, retTy, afterRet] = xarSplitDefunBody(rest);
  const [hasCap, capSpec, rem] = xarSplitDefunCapEv(afterRet, evset);
  const [reqs, ens, decs, body] = xarSplitContractsLoop(rem, null, null, null);
  return [hasRet, retTy, hasCap, capSpec, reqs, ens, decs, body];
}

/**
 * Parse a function header's optional return type, static capability spec, contract clauses
 * (`requires`/`ensures`/`decreases`), and body.
 */
export function xarSplitDefunPartsEx(rest: unknown): unknown {
  return xarSplitDefunPartsEv(rest, null);
}

/** Parse a function's return type, contracts, and body while ignoring its capability annotation. */
export function xarSplitDefunParts(rest: unknown): unknown {
  const [hasRet, retTy, _hc, _cs, reqs, ens, decs, body] = xarSplitDefunPartsEx(rest);
  return [hasRet, retTy, reqs, ens, decs, body];
}

/**
 * Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
 * tail-recursive traversal.
 */
export function xarPushListRev(xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else if (pairp(xs)) {
    return xarPushListRev(tail(xs), cons(head(xs), stk));
  } else {
    return cons(xs, stk);
  }
}

/**
 * Test whether a callee name is an mmap, Unix-socket, or streaming subprocess pipe I/O primitive
 * counted in the render summary banner.
 */
export function xarIsIoBuiltinP(hn: unknown): unknown {
  return (
    al_equal(hn, "mmap-file") ||
    (
      al_equal(hn, "unix-listen") ||
      (
        al_equal(hn, "unix-accept") ||
        (
          al_equal(hn, "unix-connect") ||
          (
            al_equal(hn, "unix-read-line") ||
            (
              al_equal(hn, "unix-write") ||
              (
                al_equal(hn, "unix-close") ||
                (
                  al_equal(hn, "proc-spawn") ||
                  (al_equal(hn, "proc-write") || (al_equal(hn, "proc-read-line") || al_equal(hn, "proc-wait")))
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
 * Tail-recursive AST walk counting effectful primitives (`sys-exec`, JIT, `spawn`, `pmap`,
 * mmap/socket I/O) outside quotes.
 */
export function xarPrescanExprLoop(stk: unknown, sx: unknown, jt: unknown, sp: unknown, pm: unknown, io: unknown): unknown {
  if ((stk === null)) {
    return [sx, jt, sp, pm, io];
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xarPrescanExprLoop(rem, sx, jt, sp, pm, io);
    } else {
      const hd = head(e);
      if ((!symbolp(hd))) {
        return xarPrescanExprLoop(xarPushListRev(e, rem), sx, jt, sp, pm, io);
      } else {
        const hn = al_str(hd);
        if (al_truthy(xarStrEq2(hn, "quote", "__xa_vec_lit"))) {
          return xarPrescanExprLoop(rem, sx, jt, sp, pm, io);
        } else {
          const nsx = (al_equal(hn, "sys-exec") ? al_wrap((sx + 1n)) : sx);
          const njt = (
            (al_equal(hn, "xa-jit-call") ||
              al_equal(hn, "xa-jit-sandbox") ||
              al_equal(hn, "xa-jit-sandbox-stats") ||
              al_equal(hn, "xa-jit-sandbox-isolated"))
              ? al_wrap((jt + 1n))
              : jt
          );
          const nsp = (al_equal(hn, "spawn") ? al_wrap((sp + 1n)) : sp);
          const npm = (al_equal(hn, "pmap") ? al_wrap((pm + 1n)) : pm);
          const nio = (al_truthy(xarIsIoBuiltinP(hn)) ? al_wrap((io + 1n)) : io);
          return xarPrescanExprLoop(xarPushListRev(tail(e), rem), nsx, njt, nsp, npm, nio);
        }
      }
    }
  }
}

/**
 * Check whether any field of a `data` variant sanitizes to a candidate JS/TS discriminant property
 * name.
 */
export function xarDataFieldsHaveNameP(fields: unknown, target: unknown, kw: unknown): unknown {
  if ((fields === null)) {
    return null;
  } else {
    const [fsym, _has, _ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(al_str(fsym), "js", kw);
    if (al_equal(fnm, target)) {
      return true;
    } else {
      return xarDataFieldsHaveNameP(tail(fields), target, kw);
    }
  }
}

/** Check whether any variant of an ADT already uses a candidate discriminant property name. */
export function xarDataVariantsHaveFieldP(variants: unknown, target: unknown, kw: unknown): unknown {
  if ((variants === null)) {
    return null;
  } else {
    const v = head(variants);
    if ((pairp(v) && al_truthy(xarDataFieldsHaveNameP(tail(v), target, kw)))) {
      return true;
    } else {
      return xarDataVariantsHaveFieldP(tail(variants), target, kw);
    }
  }
}

/**
 * Prepend `_` to the JS/TS ADT discriminant tag (`tag`, `_tag`, ...) until it avoids every variant
 * field name.
 */
export function xarDataPickDtagLoop(variants: unknown, cand: unknown, kw: unknown): unknown {
  if (al_truthy(xarDataVariantsHaveFieldP(variants, cand, kw))) {
    return xarDataPickDtagLoop(variants, ("_" + cand), kw);
  } else {
    return cand;
  }
}

/** Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT. */
export function xarDataPickDtag(variants: unknown): unknown {
  return xarDataPickDtagLoop(variants, "tag", xarKwJs());
}

/**
 * Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
 * `Box<T>`.
 */
export function xarDataSelfFlags(fields: unknown, tlow: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [_fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const isSelf = (
      al_truthy(hasTy)
        ? (
          (symbolp(ty) && al_equal(stringDowncase(al_str(ty)), tlow)) ||
          (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(al_str(head(ty))), tlow)))
        )
        : null
    );
    return xarDataSelfFlags(tail(fields), tlow, cons(isSelf, acc));
  }
}

/** Record the original spelling only for tokens that contribute to the casing map. */
// local
function xarDeclCasePut(src: string, start: bigint, end: bigint, cases: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  const tok = al_sub(src, start, end);
  return mapPut(cases, stringDowncase(tok), tok);
}

/**
 * Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
 * variant names before reader case-folding.
 */
// local
function xarScanDeclCasesLoop(src: string, idx: bigint, n: bigint, depth: bigint, kind: bigint, inmod: boolean, quoted: boolean, cases: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  const p = xarSkipWs(src, idx, n);
  if ((p >= n)) {
    return cases;
  } else {
    const cc = al_at(src, p);
    const dTop = (al_truthy(inmod) ? 2n : 1n);
    const dHdr = (al_truthy(inmod) ? 3n : 2n);
    if ((cc === 39n)) {
      return xarScanDeclCasesLoop(src, al_wrap((p + 1n)), n, depth, kind, inmod, ((depth === 0n) ? true : quoted), cases);
    } else if ((cc === 34n)) {
      const end = xarCsSkipStr(src, al_wrap((p + 1n)), n);
      const nkind = (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : kind);
      return xarScanDeclCasesLoop(src, end, n, depth, nkind, inmod, null, cases);
    } else if (((cc === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      if ((depth === 0n)) {
        return xarScanDeclCasesLoop(src, xarFastSkipSexpr(src, al_wrap((p + 2n)), n, 1n), n, 0n, 0n, null, null, cases);
      } else {
        const nkind = (((depth === dTop) && (kind === 4n)) ? 6n : (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : kind));
        return xarScanDeclCasesLoop(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)), nkind, inmod, null, cases);
      }
    } else if ((cc === 40n)) {
      if (((depth === 0n) && al_truthy(quoted))) {
        return xarScanDeclCasesLoop(src, xarFastSkipSexpr(src, al_wrap((p + 1n)), n, 1n), n, 0n, 0n, null, null, cases);
      } else {
        const nkind = ((depth === 0n) ? 1n : (((depth === 1n) && (kind === 11n)) ? 1n : (((depth === dTop) && (kind === 2n)) ? 7n : (((depth === dTop) && (kind === 3n)) ? 8n : (((depth === dTop) && (kind === 4n)) ? 5n : (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : (((depth === dHdr) && (kind === 5n)) ? 6n : kind)))))));
        return xarScanDeclCasesLoop(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)), nkind, inmod, null, cases);
      }
    } else if ((cc === 41n)) {
      if ((depth <= 0n)) {
        return xarScanDeclCasesLoop(src, al_wrap((p + 1n)), n, 0n, 0n, null, null, cases);
      } else {
        const nd = al_wrap((depth - 1n));
        const ninmod = ((nd === 0n) ? null : inmod);
        const ndTop = (al_truthy(ninmod) ? 2n : 1n);
        const nkind = ((nd === 0n) ? 0n : ((al_truthy(ninmod) && (nd === 1n)) ? 11n : (((nd === ndTop) && ((kind === 5n) || (kind === 6n) || (kind === 7n) || (kind === 9n))) ? 4n : kind)));
        return xarScanDeclCasesLoop(src, al_wrap((p + 1n)), n, nd, nkind, ninmod, null, cases);
      }
    } else {
      const end0 = xarAtomEnd(src, p, n, p);
      const end = ((end0 <= p) ? al_wrap((p + 1n)) : end0);
      if (((depth === dTop) && (kind === 1n))) {
        const low = stringDowncase(al_sub(src, p, end));
        const nk = (al_equal(low, "data") ? 2n : ((al_equal(low, "struct") ||
          al_equal(low, "defstruct") ||
          al_equal(low, "type") ||
          al_equal(low, "trait")) ? 3n : (((depth === 1n) && al_equal(low, "module")) ? 10n : 0n)));
        if ((nk === 0n)) {
          return xarScanDeclCasesLoop(src, xarFastSkipSexpr(src, end, n, 1n), n, (al_truthy(inmod) ? 1n : 0n), (al_truthy(inmod) ? 11n : 0n), inmod, null, cases);
        } else {
          return xarScanDeclCasesLoop(src, end, n, depth, nk, inmod, null, cases);
        }
      } else if (((depth === 1n) && (kind === 10n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 11n, true, null, cases);
      } else if (((depth === dTop) && (kind === 2n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 4n, inmod, null, xarDeclCasePut(src, p, end, cases));
      } else if (((depth === dTop) && (kind === 3n))) {
        return xarScanDeclCasesLoop(src, xarFastSkipSexpr(src, end, n, 1n), n, (al_truthy(inmod) ? 1n : 0n), (al_truthy(inmod) ? 11n : 0n), inmod, null, xarDeclCasePut(src, p, end, cases));
      } else if (((depth === dHdr) && (kind === 7n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 9n, inmod, null, xarDeclCasePut(src, p, end, cases));
      } else if (((depth === dHdr) && (kind === 8n))) {
        return xarScanDeclCasesLoop(src, xarFastSkipSexpr(src, end, n, 2n), n, (al_truthy(inmod) ? 1n : 0n), (al_truthy(inmod) ? 11n : 0n), inmod, null, xarDeclCasePut(src, p, end, cases));
      } else if (((depth === dTop) && (kind === 4n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 4n, inmod, null, xarDeclCasePut(src, p, end, cases));
      } else if (((depth === dHdr) && (kind === 5n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 6n, inmod, null, xarDeclCasePut(src, p, end, cases));
      } else {
        return xarScanDeclCasesLoop(src, end, n, depth, kind, inmod, null, cases);
      }
    }
  }
}

/**
 * Build a lowercased-to-original-case map for type and variant declarations from raw Alien source
 * text.
 */
export function xarScanDeclCases(src: unknown): unknown {
  if (((src === null) || (!stringp(src)))) {
    return new Map();
  } else {
    const n = al_len(src);
    return xarScanDeclCasesLoop(src, xarSkipShebang(src, n), n, 0n, 0n, null, null, new Map());
  }
}

/** Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body. */
export function xarDocStripSemi(s: unknown, i: unknown, end: unknown): unknown {
  if (((i < end) && (al_at(s, i) === 59n))) {
    return xarDocStripSemi(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/** Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized. */
export function xarDocStripCr(s: unknown, i: unknown, end: unknown): unknown {
  if (((end > i) && (al_at(s, al_wrap((end - 1n))) === 13n))) {
    return xarDocStripCr(s, i, al_wrap((end - 1n)));
  } else {
    return end;
  }
}

/** Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks. */
export function xarDocDividerLoop(s: unknown, i: unknown, n: unknown, cnt: unknown): unknown {
  if ((i >= n)) {
    return al_bool((cnt >= 3n));
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 9n))) {
      return xarDocDividerLoop(s, al_wrap((i + 1n)), n, cnt);
    } else if (((c === 61n) || (c === 45n) || (c === 95n) || (c === 42n) || (c === 126n) || (c === 35n))) {
      return xarDocDividerLoop(s, al_wrap((i + 1n)), n, al_wrap((cnt + 1n)));
    } else {
      return null;
    }
  }
}

/** Strip comment delimiters and one optional space from a comment line, resetting pending lines on divider banners. */
export function xarDocAddCommentLine(src: unknown, i: unknown, end: unknown, pending: unknown): unknown {
  const e = xarDocStripCr(src, i, end);
  const s0 = xarDocStripSemi(src, i, e);
  const s1 = (((s0 < e) && (al_at(src, s0) === 32n)) ? al_wrap((s0 + 1n)) : s0);
  const line = al_sub(src, s1, e);
  if (al_truthy(xarDocDividerLoop(line, 0n, al_len(line), 0n))) {
    return null;
  } else {
    return cons(line, pending);
  }
}

/** Tail-recursively check whether a slice contains only spaces, tabs, or CR bytes for docblock trimming. */
export function xarDocBlankLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xarDocBlankLoop(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Check whether a scanned docblock line is whitespace-only so outer blank lines can be stripped. */
export function xarDocBlankLineP(s: unknown): unknown {
  return xarDocBlankLoop(s, 0n, al_len(s));
}

/** Drop leading blank lines from an accumulated docblock line list before finalizing it. */
export function xarDocTrimHead(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xarDocBlankLineP(head(xs)))) {
    return xarDocTrimHead(tail(xs));
  } else {
    return xs;
  }
}

/** Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty. */
export function xarDocFinalize(pending: unknown): unknown {
  const t1 = xarDocTrimHead(pending);
  if ((t1 === null)) {
    return null;
  } else {
    return xarDocTrimHead(reverse(t1));
  }
}

/** Finalize pending docblock lines and store them under a form's positional key when non-empty. */
export function xarDocPut(docmap: unknown, key: unknown, pending: unknown): unknown {
  const lines = xarDocFinalize(pending);
  if ((lines === null)) {
    return docmap;
  } else {
    return mapPut(docmap, key, lines);
  }
}

/** Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines. */
export function xarDocSkipWs(src: unknown, i: unknown, n: unknown, atBol: unknown, pending: unknown): unknown {
  if ((i >= n)) {
    return [n, pending];
  } else {
    const cc = al_at(src, i);
    if (((cc === 32n) || (cc === 9n) || (cc === 13n) || (cc === 11n) || (cc === 12n))) {
      return xarDocSkipWs(src, al_wrap((i + 1n)), n, atBol, pending);
    } else if ((cc === 10n)) {
      return xarDocSkipWs(src, al_wrap((i + 1n)), n, true, (al_truthy(atBol) ? null : pending));
    } else if ((cc === 59n)) {
      const nl = bytesFindByte(src, al_wrap((i + 1n)), 10n);
      const end = ((nl < 0n) ? n : nl);
      const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
      const npend = (al_truthy(atBol) ? xarDocAddCommentLine(src, i, end, pending) : pending);
      return xarDocSkipWs(src, nxt, n, true, npend);
    } else {
      return [i, pending];
    }
  }
}

/**
 * Walk raw Alien source tracking paren depth and top-level `(module ...)` state to index contiguous docblocks
 * under `t:<idx>` (top-level) and `m:<mod>:<subidx>` (module-level) positional keys.
 */
export function xarScanDocblocksLoop(src: unknown, idx: unknown, n: unknown, depth: unknown, modSt: unknown, topIdx: unknown, subIdx: unknown, quoted: unknown, atBol: unknown, pending: unknown, docmap: unknown): unknown {
  const collectP = (
    al_bool((!al_truthy(quoted))) &&
    (al_bool((depth === 0n)) || (al_bool((depth === 1n)) && al_bool((modSt === 3n))))
  );
  const [p, pend] = (
  al_truthy(collectP)
    ? xarDocSkipWs(src, idx, n, atBol, pending)
    : [xarSkipWs(src, idx, n), null]
);
  if ((p >= n)) {
    return docmap;
  } else {
    const cc = al_at(src, p);
    if (((cc === 39n) || (cc === 96n) || (cc === 44n))) {
      const step = (((cc === 44n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      const nmod = (((depth === 1n) && ((modSt === 1n) || (modSt === 2n))) ? 0n : modSt);
      const nq = (((depth === 0n) || ((depth === 1n) && (modSt === 3n))) ? true : quoted);
      return xarScanDocblocksLoop(src, al_wrap((p + step)), n, depth, nmod, topIdx, subIdx, nq, null, null, docmap);
    } else if ((cc === 34n)) {
      const nxt = xarCsSkipStr(src, al_wrap((p + 1n)), n);
      const nmod = (((depth === 1n) && ((modSt === 1n) || (modSt === 2n))) ? 0n : modSt);
      const ntop = ((depth === 0n) ? al_wrap((topIdx + 1n)) : topIdx);
      const nsub = (((depth === 1n) && (modSt === 3n)) ? al_wrap((subIdx + 1n)) : subIdx);
      return xarScanDocblocksLoop(src, nxt, n, depth, nmod, ntop, nsub, null, null, null, docmap);
    } else if (((cc === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      if ((depth === 0n)) {
        return xarScanDocblocksLoop(src, xarFastSkipSexpr(src, al_wrap((p + 2n)), n, 1n), n, 0n, 0n, al_wrap((topIdx + 1n)), 0n, null, null, null, docmap);
      } else if (((depth === 1n) && (modSt === 3n))) {
        return xarScanDocblocksLoop(src, xarFastSkipSexpr(src, al_wrap((p + 2n)), n, 1n), n, 1n, 3n, topIdx, al_wrap((subIdx + 1n)), null, null, null, docmap);
      } else {
        const nmod = (((depth === 1n) && ((modSt === 1n) || (modSt === 2n))) ? 0n : modSt);
        return xarScanDocblocksLoop(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)), nmod, topIdx, subIdx, null, null, null, docmap);
      }
    } else if ((cc === 40n)) {
      if ((depth === 0n)) {
        if (al_truthy(quoted)) {
          return xarScanDocblocksLoop(src, xarFastSkipSexpr(src, al_wrap((p + 1n)), n, 1n), n, 0n, 0n, al_wrap((topIdx + 1n)), 0n, null, null, null, docmap);
        } else {
          const dm2 = xarDocPut(docmap, ("t:" + al_str(topIdx)), pend);
          return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 1n, 1n, topIdx, 0n, null, null, null, dm2);
        }
      } else if (((depth === 1n) && (modSt === 3n))) {
        const dm2 = (
          al_truthy(quoted)
            ? docmap
            : xarDocPut(docmap, ("m:" + al_str(topIdx) + ":" + al_str(subIdx)), pend)
        );
        return xarScanDocblocksLoop(src, xarFastSkipSexpr(src, al_wrap((p + 1n)), n, 1n), n, 1n, 3n, topIdx, al_wrap((subIdx + 1n)), null, null, null, dm2);
      } else {
        const nmod = (((depth === 1n) && ((modSt === 1n) || (modSt === 2n))) ? 0n : modSt);
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)), nmod, topIdx, subIdx, null, null, null, docmap);
      }
    } else if ((cc === 41n)) {
      if ((depth <= 0n)) {
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 0n, 0n, topIdx, 0n, null, null, null, docmap);
      } else if ((depth === 1n)) {
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 0n, 0n, al_wrap((topIdx + 1n)), 0n, null, null, null, docmap);
      } else if (((depth === 2n) && (modSt === 3n))) {
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 1n, 3n, topIdx, al_wrap((subIdx + 1n)), null, null, null, docmap);
      } else {
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, al_wrap((depth - 1n)), modSt, topIdx, subIdx, null, null, null, docmap);
      }
    } else {
      const end0 = xarAtomEnd(src, p, n, p);
      const end = ((end0 <= p) ? al_wrap((p + 1n)) : end0);
      if ((depth === 0n)) {
        return xarScanDocblocksLoop(src, end, n, 0n, 0n, al_wrap((topIdx + 1n)), 0n, null, null, null, docmap);
      } else if (((depth === 1n) && (modSt === 1n))) {
        const tok = al_sub(src, p, end);
        const low = stringDowncase(tok);
        if ((al_equal(low, "module") || al_equal(tok, "|module|"))) {
          return xarScanDocblocksLoop(src, end, n, 1n, 2n, topIdx, 0n, null, null, null, docmap);
        } else {
          return xarScanDocblocksLoop(src, xarFastSkipSexpr(src, end, n, 1n), n, 0n, 0n, al_wrap((topIdx + 1n)), 0n, null, null, null, docmap);
        }
      } else if (((depth === 1n) && (modSt === 2n))) {
        return xarScanDocblocksLoop(src, end, n, 1n, 3n, topIdx, 0n, null, null, null, docmap);
      } else if (((depth === 1n) && (modSt === 3n))) {
        return xarScanDocblocksLoop(src, end, n, 1n, 3n, topIdx, al_wrap((subIdx + 1n)), null, null, null, docmap);
      } else {
        return xarScanDocblocksLoop(src, end, n, depth, modSt, topIdx, subIdx, null, null, null, docmap);
      }
    }
  }
}

/** Build a positional docblock map from raw Alien source text, returning an empty map for non-string or nil input. */
export function xarScanDocblocks(src: unknown): unknown {
  if (((src === null) || (!stringp(src)))) {
    return new Map();
  } else {
    const n = al_len(src);
    return xarScanDocblocksLoop(src, xarSkipShebang(src, n), n, 0n, 0n, 0n, 0n, null, true, null, new Map());
  }
}

/**
 * Compute the base PascalCase identifier for a type or variant, honoring original source casing when
 * scanned.
 */
export function xarPascalBaseFor(raw: unknown, cases: unknown): unknown {
  const low = stringDowncase(raw);
  const orig = (() => {
    const c = ((cases === null) ? null : cases.get(low));
    if ((c === null)) {
      return raw;
    } else {
      return c;
    }
  })();
  return xarPascalLoop(orig, 0n, al_len(orig), true, null);
}

/** Record declared generic value type parameters (excluding `!e` effect vars) and their Python TypeVar names in the symbol table. */
export function xarAddTparamsMap(tps: unknown, stbl: unknown): unknown {
  const [vtps, _evs] = xarPartitionTparams(tps);
  if ((vtps === null)) {
    return stbl;
  } else {
    const [tvars, _tpm] = xarDisambigTparams(vtps, xarKwPy(), null);
    const old = stbl.get("__all_tparams");
    const m0 = ((old === null) ? new Map() : old);
    const m1 = xarTparamStrsToSet(vtps, m0);
    const oldv = stbl.get("__all_tvar_names");
    const v0 = ((oldv === null) ? new Map() : oldv);
    const v1 = xarTparamStrsToSet(tvars, v0);
    return mapPut(mapPut(mapPut(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true);
  }
}

/**
 * Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
 * module's definition set.
 */
export function xarModAddStructDefNames(mdefs: unknown, slow: unknown, fnames: unknown): unknown {
  if ((fnames === null)) {
    return mdefs;
  } else {
    const fn = stringDowncase(al_str(head(fnames)));
    const d1 = mapPut(mapPut(mdefs, (slow + "-" + fn), true), (slow + "-with-" + fn), true);
    return xarModAddStructDefNames(d1, slow, tail(fnames));
  }
}

/**
 * Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
 * module's definition set.
 */
export function xarModAddDataVarDefs(mdefs: unknown, variants: unknown): unknown {
  if ((variants === null)) {
    return mdefs;
  } else {
    const v = head(variants);
    if (symbolp(v)) {
      const vlow = stringDowncase(al_str(v));
      return xarModAddDataVarDefs(mapPut(mapPut(mdefs, vlow, true), (vlow + "-p"), true), tail(variants));
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vlow = stringDowncase(al_str(head(v)));
      const fnames = xarFieldNamesLoop(tail(v), null);
      const d0 = mapPut(mapPut(mdefs, vlow, true), (vlow + "-p"), true);
      const d1 = xarModAddVariantFieldDefs(d0, vlow, fnames);
      return xarModAddDataVarDefs(d1, tail(variants));
    } else {
      return xarModAddDataVarDefs(mdefs, tail(variants));
    }
  }
}

/**
 * Register `<variant>-<field>` accessor names for one ADT variant in an inline module's definition
 * set.
 */
export function xarModAddVariantFieldDefs(mdefs: unknown, vlow: unknown, fnames: unknown): unknown {
  if ((fnames === null)) {
    return mdefs;
  } else {
    const fn = stringDowncase(al_str(head(fnames)));
    return xarModAddVariantFieldDefs(mapPut(mdefs, (vlow + "-" + fn), true), vlow, tail(fnames));
  }
}

/**
 * Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
 * table.
 */
export function xarPrescanModExps(args: unknown, stbl: unknown, mlow: unknown): unknown {
  if ((args === null)) {
    return stbl;
  } else {
    const a = head(args);
    if (symbolp(a)) {
      const low = stringDowncase(al_str(a));
      if (al_truthy(xarStrEq2(low, "*", ":all"))) {
        return xarPrescanModExps(tail(args), mapPut(stbl, ("__mod_exp_all_" + mlow), true), mlow);
      } else {
        const cur = stbl.get(("__mod_exps_" + mlow));
        const m1 = mapPut(((cur === null) ? new Map() : cur), low, true);
        return xarPrescanModExps(tail(args), mapPut(stbl, ("__mod_exps_" + mlow), m1), mlow);
      }
    } else {
      return xarPrescanModExps(tail(args), stbl, mlow);
    }
  }
}

/**
 * Add a lowercased value/function name to an inline module's `__mod_defs_<mod>` registry when inside
 * a module.
 */
export function xarModPutDef(stbl: unknown, modPfx: unknown, symLow: unknown): unknown {
  if ((modPfx === null)) {
    return stbl;
  } else {
    const cur = stbl.get(("__mod_defs_" + modPfx));
    return mapPut(stbl, ("__mod_defs_" + modPfx), mapPut(((cur === null) ? new Map() : cur), symLow, true));
  }
}

/**
 * Collect raw variant names of a `(data ...)` declaration in source order so renderers can emit
 * tag/class runtime dispatch checks across multi-impl trait forwarders.
 */
export function xarDataVarRaws(vs: unknown, acc: unknown): unknown {
  if ((!pairp(vs))) {
    return reverse(acc);
  } else {
    const v = head(vs);
    return xarDataVarRaws(tail(vs), (symbolp(v) ? cons(al_str(v), acc) : ((pairp(v) && symbolp(head(v))) ? cons(al_str(head(v)), acc) : acc)));
  }
}

/**
 * Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
 * flags, and PascalCase base.
 */
export function xarPrescanDataVariants(tlow: unknown, variants: unknown, stbl: unknown, cases: unknown, modPfx: unknown): unknown {
  if ((variants === null)) {
    return stbl;
  } else {
    const v = head(variants);
    if (symbolp(v)) {
      const vraw = al_str(v);
      const vlow = stringDowncase(vraw);
      const pbase = xarPascalBaseFor(vraw, cases);
      const key = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
      const st00 = mapPut(mapPut(mapPut(mapPut(stbl, key, null), ("__adt_" + key), tlow), ("__adt_self_" + key), null), ("__pascal_" + key), pbase);
      const st0 = mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true);
      return xarPrescanDataVariants(tlow, tail(variants), st0, cases, modPfx);
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vraw = al_str(head(v));
      const vlow = stringDowncase(vraw);
      const pbase = xarPascalBaseFor(vraw, cases);
      const fnames = xarFieldNamesLoop(tail(v), null);
      const tkey = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
      const ttps = stbl.get(("__type_tparams_" + tkey));
      const ttpset = ((ttps === null) ? null : xarTparamStrsToSet(ttps, new Map()));
      const ftys = xarFieldTysLoop(tail(v), ttpset, null);
      const sflags = xarDataSelfFlags(tail(v), tlow, null);
      const key = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
      const st00 = mapPut(mapPut(mapPut(mapPut(mapPut(stbl, key, fnames), ("__ftys_" + key), ftys), ("__adt_" + key), tlow), ("__adt_self_" + key), sflags), ("__pascal_" + key), pbase);
      const st0 = mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true);
      return xarPrescanDataVariants(tlow, tail(variants), st0, cases, modPfx);
    } else {
      return xarPrescanDataVariants(tlow, tail(variants), stbl, cases, modPfx);
    }
  }
}

/** Extract the `(impl ...)` form from a prescanned impl record vector `#(form impl-mod aliases unqual)`. */
export function xarImplRecForm(r: unknown): unknown {
  if (vecp(r)) {
    return al_at(r, 0n);
  } else {
    return r;
  }
}

/** Extract the enclosing inline module name (or `nil`) from a prescanned impl record. */
export function xarImplRecMod(r: unknown): unknown {
  if (vecp(r)) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Extract the import-alias map from a prescanned impl record. */
export function xarImplRecAl(r: unknown): unknown {
  if (vecp(r)) {
    return al_at(r, 2n);
  } else {
    return new Map();
  }
}

/** Extract the unqualified-import map from a prescanned impl record. */
export function xarImplRecUq(r: unknown): unknown {
  if (vecp(r)) {
    return al_at(r, 3n);
  } else {
    return new Map();
  }
}

/** Rebuild a scope env matching the module and import scope where impl record `r` was written. */
export function xarImplRecEnv(r: unknown, env: unknown): unknown {
  return [new Map(), new Map(), xarEnvKw(env), xarImplRecMod(r), xarImplRecAl(r), xarImplRecUq(r)];
}

/** Extract alias (`__al_*`) or unqualified-import (`__uq_*`) submaps from a prescan `mod-ctx` map. */
export function xarCtxExtractPfxLoop(ks: unknown, modCtx: unknown, pfx: string, plen: bigint, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xarCtxExtractPfxLoop(tail(ks), modCtx, pfx, plen, (
      ((al_len(k) > plen) && al_equal(al_sub(k, 0n, plen), pfx))
        ? mapPut(acc, al_sub(k, plen, al_len(k)), modCtx.get(k))
        : acc
    ));
  }
}

/** Extract the alias map (`alias -> mod`) from a prescan `mod-ctx`. */
export function xarCtxAliases(modCtx: unknown): unknown {
  if ((modCtx === null)) {
    return new Map();
  } else {
    return xarCtxExtractPfxLoop(mapKeys(modCtx), modCtx, "__al_", 5n, new Map());
  }
}

/** Extract the unqualified-import map (`sym -> mod`) from a prescan `mod-ctx`. */
export function xarCtxUnqual(modCtx: unknown): unknown {
  if ((modCtx === null)) {
    return new Map();
  } else {
    return xarCtxExtractPfxLoop(mapKeys(modCtx), modCtx, "__uq_", 5n, new Map());
  }
}

/** Resolve a surface trait name (`Ord`, `m/Ord`, `o/Ord`) to its canonical key (`"ord"` or `"m/ord"`). */
export function xarResolveTraitKeyRaw(traw: string, curmod: unknown, aliases: unknown, unqual: unknown, stbl: unknown): string {
  const n = al_len(traw);
  const sl = xarLastSlashLoop(traw, 0n, n, -1n);
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
    const pfx = stringDowncase(al_sub(traw, 0n, sl));
    const mem = stringDowncase(al_sub(traw, al_wrap((sl + 1n)), n));
    const tm = ((aliases === null) ? pfx : al_map_get_or(aliases, pfx, pfx));
    return (tm + "/" + mem);
  } else {
    const low = stringDowncase(traw);
    const uqM = ((unqual === null) ? null : unqual.get(low));
    if (((!(curmod === null)) && (!(stbl === null)) && stbl.has(("__trait_" + curmod + "/" + low)))) {
      return (curmod + "/" + low);
    } else if (((!(uqM === null)) && (!(stbl === null)) && stbl.has(("__trait_" + uqM + "/" + low)))) {
      return (uqM + "/" + low);
    } else if (((!(stbl === null)) && stbl.has(("__trait_" + low)))) {
      return low;
    } else if (((!(uqM === null)) && (!(stbl === null)) && al_truthy(xarInlineModP(uqM, stbl)))) {
      return (uqM + "/" + low);
    } else {
      return low;
    }
  }
}

/** Resolve a surface trait name in a rendering scope `env` to its canonical trait key. */
export function xarResolveTraitKeyEnv(traw: string, env: unknown, stbl: unknown): string {
  if ((env === null)) {
    return xarResolveTraitKeyRaw(traw, null, null, null, stbl);
  } else {
    return xarResolveTraitKeyRaw(traw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env), stbl);
  }
}

/** Resolve a surface trait name in a prescan `mod-ctx` to its canonical trait key. */
export function xarResolveTraitKeyCtx(traw: string, modCtx: unknown, stbl: unknown): string {
  if ((modCtx === null)) {
    return xarResolveTraitKeyRaw(traw, null, null, null, stbl);
  } else {
    const n = al_len(traw);
    const sl = xarLastSlashLoop(traw, 0n, n, -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(traw, 0n, sl));
      const mem = stringDowncase(al_sub(traw, al_wrap((sl + 1n)), n));
      const tm = al_map_get_or(modCtx, ("__al_" + pfx), pfx);
      return (tm + "/" + mem);
    } else {
      const low = stringDowncase(traw);
      const cm = modCtx.get("__curmod");
      const uqM = modCtx.get(("__uq_" + low));
      if (((!(cm === null)) && (!(stbl === null)) && stbl.has(("__trait_" + cm + "/" + low)))) {
        return (cm + "/" + low);
      } else if (((!(uqM === null)) && (!(stbl === null)) && stbl.has(("__trait_" + uqM + "/" + low)))) {
        return (uqM + "/" + low);
      } else if (((!(stbl === null)) && stbl.has(("__trait_" + low)))) {
        return low;
      } else if (((!(uqM === null)) && (!(stbl === null)) && al_truthy(xarInlineModP(uqM, stbl)))) {
        return (uqM + "/" + low);
      } else {
        return low;
      }
    }
  }
}

/** Resolve a surface method call head (`cmp`, `m/cmp`, `o/cmp`) in `env` to `(values canonical-trait-key bare-method-low)`. */
export function xarMethodTraitIn(raw: string, env: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return [null, stringDowncase(raw)];
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const mem = stringDowncase(al_sub(raw, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      return [stbl.get(("__trait_of_" + tm + "/" + mem)), mem];
    } else {
      const low = stringDowncase(raw);
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      const uq = ((env === null) ? null : xarEnvUnqual(env));
      const tm = ((uq === null) ? null : uq.get(low));
      const hitCm = ((cm === null) ? null : stbl.get(("__trait_of_" + cm + "/" + low)));
      const hitUq = ((tm === null) ? null : stbl.get(("__trait_of_" + tm + "/" + low)));
      if ((!(hitCm === null))) {
        return [hitCm, low];
      } else if ((!(hitUq === null))) {
        return [hitUq, low];
      } else {
        return [stbl.get(("__trait_of_" + low)), low];
      }
    }
  }
}

/** Record each trait method's owning canonical trait key, module def entry, and lowercased name list. */
export function xarPrescanTraitMethods(tkey: string, modPfx: unknown, ms: unknown, stbl: unknown, macc: unknown): unknown {
  if ((ms === null)) {
    return mapPut(stbl, ("__trait_methods_" + tkey), reverse(macc));
  } else {
    const mlow = stringDowncase(al_str(head(head(ms))));
    const mkey = ((modPfx === null) ? mlow : (modPfx + "/" + mlow));
    const k = ("__trait_of_" + mkey);
    const s1 = (stbl.has(k) ? stbl : mapPut(stbl, k, tkey));
    const s2 = xarModPutDef(s1, modPfx, mlow);
    return xarPrescanTraitMethods(tkey, modPfx, tail(ms), s2, cons(mlow, macc));
  }
}

/**
 * Register a Wave-T9C `trait` declaration under its canonical key (`ord` or `m/ord`), its PascalCase
 * base, its method index, and its enclosing module's definition table.
 */
export function xarPrescanTrait(f: unknown, stbl: unknown, cases: unknown, modPfx: unknown): unknown {
  const [traw, _tv] = xarTraitHdr(f);
  const tlow = stringDowncase(traw);
  const tkey = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
  const s0 = mapPut(mapPut(mapPut(mapPut(xarModPutDef(stbl, modPfx, tlow), ("__trait_" + tkey), f), ("__trait_pascal_" + tkey), xarPascalBaseFor(traw, cases)), "__has_traits", true), "__has_trait_decl", true);
  const syn = xarTraitSynthNames(f);
  const s1 = (
    (syn === null)
      ? s0
      : mapPut(s0, "__synth_defs", xarRevSetAdd(syn, al_map_get_or(s0, "__synth_defs", new Map())))
  );
  return xarPrescanTraitMethods(tkey, modPfx, xarTraitMethods(f), s1, null);
}

/** Add every string of a list to a set map, the shape `__synth_defs` keeps its names in. */
// local
function xarRevSetAdd(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xarRevSetAdd(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Add a list of lowercased method names into an inline module's export map `exps`. */
export function xarPutExpList(ms: unknown, exps: unknown): unknown {
  if ((ms === null)) {
    return exps;
  } else {
    return xarPutExpList(tail(ms), mapPut(exps, head(ms), true));
  }
}

/**
 * Extend `__mod_exps_<mpfx>` with the methods of every exported trait declared in `mpfx`, matching
 * the compiler rule that `(export Ord)` exports `Ord`'s methods with it.
 */
export function xarPrescanExpandTraitExpsLoop(ks: unknown, mpfx: string, stbl: unknown, exps: unknown): unknown {
  if ((ks === null)) {
    return exps;
  } else {
    const ms = stbl.get(("__trait_methods_" + mpfx + "/" + head(ks)));
    return xarPrescanExpandTraitExpsLoop(tail(ks), mpfx, stbl, ((ms === null) ? exps : xarPutExpList(ms, exps)));
  }
}

/** Apply trait-method export expansion to `__mod_exps_<mpfx>` after a module body finishes Pass 1. */
export function xarPrescanExpandTraitExps(stbl: unknown, mpfx: string): unknown {
  const exps = stbl.get(("__mod_exps_" + mpfx));
  if ((exps === null)) {
    return stbl;
  } else {
    return mapPut(stbl, ("__mod_exps_" + mpfx), xarPrescanExpandTraitExpsLoop(mapKeys(exps), mpfx, stbl, exps));
  }
}

/**
 * Register the per-impl function names an impl expands into, so module-scope resolution and name
 * mangling treat them exactly like hand-written top-level definitions.
 */
export function xarPrescanImplNames(ds: unknown, stbl: unknown, modPfx: unknown): unknown {
  if ((ds === null)) {
    return stbl;
  } else {
    const [_fs, fraw, _tps] = xarSplitFnHdr(head(tail(head(ds))));
    return xarPrescanImplNames(tail(ds), xarModPutDef(stbl, modPfx, stringDowncase(fraw)), modPfx);
  }
}

/**
 * Append one `impl` record (carrying its source module and import context) to its canonical trait's
 * implementation list, mark the synthesized default stubs it inherits, and register its expanded
 * member names in `mod-pfx`.
 */
export function xarPrescanImplCtx(f: unknown, stbl: unknown, modCtx: unknown, modPfx: unknown): unknown {
  const [traw, ty] = xarImplHdr(f);
  const tkey = xarResolveTraitKeyCtx(traw, modCtx, stbl);
  const k = ("__impls_" + tkey);
  const prev = al_map_get_or(stbl, k, null);
  const rec = [f, modPfx, xarCtxAliases(modCtx), xarCtxUnqual(modCtx)];
  const s0 = mapPut(mapPut(stbl, k, xarAppendFast(prev, [rec])), "__has_traits", true);
  const s1 = xarMarkStubDefs(xarImplDefaultStubLows(f), xarImplBaseRawIn(tkey, modPfx, ty), s0);
  return xarPrescanImplNames(xarImplRenamedMembersIn(f, tkey, modPfx), s1, modPfx);
}

/**
 * Record the expanded names of an impl's synthesized default stubs (`ord-i64-le`) under
 * `__stub_def_<name>`, so annotations can leave them out.
 */
// local
function xarMarkStubDefs(lows: unknown, base: string, stbl: unknown): unknown {
  if ((lows === null)) {
    return stbl;
  } else {
    return xarMarkStubDefs(tail(lows), base, mapPut(stbl, ("__stub_def_" + base + "-" + head(lows)), true));
  }
}

/** Trait declaration form registered under a canonical trait key (`"ord"` or `"m/ord"`), or `nil`. */
export function xarTraitFormOf(tkey: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    return stbl.get(("__trait_" + tkey));
  }
}

/** Impl records `#(form impl-mod aliases unqual)` registered for a canonical trait key, in source order. */
export function xarTraitImplRecs(tkey: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    return al_map_get_or(stbl, ("__impls_" + tkey), null);
  }
}

/** Impl AST forms registered for a canonical trait key, in source order. */
export function xarTraitImpls(tkey: unknown, stbl: unknown): unknown {
  return xarMapList(xarTraitImplRecs(tkey, stbl), ((r) => {
    return xarImplRecForm(r);
  }));
}

/** True when `(f, impl-mod)` is the last registered impl record in `recs`. */
export function xarImplIsLastRecP(f: unknown, implMod: unknown, recs: unknown): boolean {
  if ((recs === null)) {
    return true;
  } else if ((tail(recs) === null)) {
    return (al_equal(f, xarImplRecForm(head(recs))) && al_equal(implMod, xarImplRecMod(head(recs))));
  } else {
    return xarImplIsLastRecP(f, implMod, tail(recs));
  }
}

/** Accept a `struct`/`type`/`data` header that is a bare name symbol or a `(Name tparam ...)` list. */
// local
function xarCoreMTypeHdrP(hdr: unknown): boolean {
  return (symbolp(hdr) || (pairp(hdr) && symbolp(head(hdr))));
}

/** True when `(f, impl-mod)` is the last impl record in `recs` that belongs to module `want-mod`. */
export function xarImplIsLastInModP(f: unknown, implMod: unknown, wantMod: unknown, recs: unknown): boolean {
  const inMod = xarFilter(recs, ((r) => {
    return al_equal(xarImplRecMod(r), wantMod);
  }));
  return ((!(inMod === null)) ? xarImplIsLastRecP(f, implMod, inMod) : null);
}

/** True when `recs` contains at least one impl record written inside `want-mod`. */
export function xarTraitHasImplInModP(wantMod: unknown, recs: unknown): boolean {
  return al_bool((!(xarFilter(recs, ((r) => {
    return al_equal(xarImplRecMod(r), wantMod);
  })) === null)));
}

/** Lowercased canonical trait key declaring a method key (`"cmp"` or `"m/cmp"`), or `nil`. */
export function xarMethodTrait(mkey: unknown, stbl: unknown): unknown {
  if ((stbl === null)) {
    return null;
  } else {
    return stbl.get(("__trait_of_" + mkey));
  }
}

/**
 * True when a trait `tkey` may own the monomorphic forwarder of method `mlow` in its declaring module:
 * that module must not define `mlow` as an ordinary function, and no earlier trait in that module
 * may declare the same method.
 */
export function xarTraitOwnsMethodP(tkey: string, mlow: string, stbl: unknown): boolean {
  const tmod = xarKeyMod(tkey);
  const mkey = ((tmod === null) ? mlow : (tmod + "/" + mlow));
  return (
    (!(stbl.has(("__def_name_" + mkey))))
      ? (() => {
        const owner = xarMethodTrait(mkey, stbl);
        return (al_bool((owner === null)) || al_equal(owner, tkey));
      })()
      : null
  );
}

/**
 * Rendered trait name for a target identifier namespace, honoring module qualification in Py/JS
 * (`M__Ord`), TS (`Ord` / `m.Ord`), and Rust (`Ord` / `crate::m::Ord` / `crate::Ord`).
 */
export function xarTraitPascalIn(traw: string, env: unknown, stbl: unknown, kw: unknown, lang: string): string {
  const tkey = xarResolveTraitKeyEnv(traw, env, stbl);
  const tmod = xarKeyMod(tkey);
  const tbase = xarKeyBase(tkey);
  const hit = ((stbl === null) ? null : stbl.get(("__trait_pascal_" + tkey)));
  const pbase = xarFixIdentHead(((hit === null) ? xarPascalLoop(tbase, 0n, al_len(tbase), true, null) : hit), kw);
  const cm = ((env === null) ? null : xarEnvCurmod(env));
  if (((tmod === null) && al_equal(lang, "rust") && (!(cm === null)))) {
    return ("crate::" + pbase);
  } else if ((tmod === null)) {
    return pbase;
  } else if (al_truthy(xarStrEq2(lang, "py", "js"))) {
    return xarFixIdentHead((xarModPascalPfx(tmod, kw) + "__" + pbase), kw);
  } else if (al_equal(lang, "ts")) {
    if (al_equal(cm, tmod)) {
      return pbase;
    } else {
      return (xarFmtModPath(tmod, "ts", kw) + "." + pbase);
    }
  } else if (al_equal(lang, "rust")) {
    if (al_equal(cm, tmod)) {
      return pbase;
    } else {
      return ("crate::" + xarFmtModPath(tmod, "rust", kw) + "::" + pbase);
    }
  } else {
    return pbase;
  }
}

/** Rendered trait name without module scope (falls back to raw spelling for external traits). */
export function xarTraitPascal(traw: unknown, stbl: unknown, kw: unknown): string {
  const tlow = stringDowncase(traw);
  const hit = ((stbl === null) ? null : stbl.get(("__trait_pascal_" + tlow)));
  return xarFixIdentHead(((hit === null) ? xarPascalLoop(traw, 0n, al_len(traw), true, null) : hit), kw);
}

/**
 * First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
 * parameters, and ADT variants.
 */
export function xarPrescanTypeHdrsLoop(forms: unknown, stbl: unknown, cases: unknown, modPfx: unknown): unknown {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarPrescanTypeHdrsLoop(rem, stbl, cases, modPfx);
    } else {
      const hn = al_str(head(f));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(al_str(head(tail(f))));
        const mroot = head(xarSplitDotLoop(mpfx, 0n, al_len(mpfx), 0n, null));
        const s0 = mapPut(mapPut(stbl, ("__inline_mod_" + mpfx), true), ("__inline_mod_root_" + mroot), true);
        const s1 = xarPrescanTypeHdrsLoop(tail(tail(f)), s0, cases, mpfx);
        const s2 = xarPrescanExpandTraitExps(s1, mpfx);
        return xarPrescanTypeHdrsLoop(rem, s2, cases, modPfx);
      } else if ((al_equal(hn, "export") && (!(modPfx === null)))) {
        return xarPrescanTypeHdrsLoop(rem, xarPrescanModExps(tail(f), stbl, modPfx), cases, modPfx);
      } else if (al_truthy(xarTraitFormP(f))) {
        return xarPrescanTypeHdrsLoop(rem, xarPrescanTrait(f, stbl, cases, modPfx), cases, modPfx);
      } else if (al_truthy(xarImplFormP(f))) {
        return xarPrescanTypeHdrsLoop(rem, mapPut(stbl, "__has_traits", true), cases, modPfx);
      } else if (((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-")) &&
        pairp(tail(f)) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const low = stringDowncase(fraw);
        const dkey = ((modPfx === null) ? low : (modPfx + "/" + low));
        return xarPrescanTypeHdrsLoop(rem, mapPut(xarModPutDef(stbl, modPfx, low), ("__def_name_" + dkey), true), cases, modPfx);
      } else if ((al_equal(hn, "type") &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        al_truthy(xarCoreMTypeHdrP(head(tail(f)))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const tlow = stringDowncase(traw);
        const tpbase = xarPascalBaseFor(traw, cases);
        const key = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
        const st00 = mapPut(mapPut(mapPut(stbl, ("__type_" + key), true), ("__pascal_" + key), tpbase), "__has_type_alias", true);
        const st0a = mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true);
        const st0 = ((tps === null) ? mapPut(st0a, ("__type_target_" + key), head(tail(tail(f)))) : st0a);
        const st1 = ((tps === null) ? st0 : mapPut(st0, ("__type_tparams_" + key), tps));
        const st2 = xarModPutDef(st1, modPfx, tlow);
        return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx);
      } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
        pairp(tail(f)) &&
        al_truthy(xarCoreMTypeHdrP(head(tail(f)))))) {
        const [_ssym, sname, tps] = xarSplitTypeHdr(head(tail(f)));
        const slow = stringDowncase(sname);
        const pbase = xarPascalBaseFor(sname, cases);
        const key = ((modPfx === null) ? slow : (modPfx + "/" + slow));
        const st00 = mapPut(mapPut(mapPut(stbl, ("__type_" + key), true), ("__is_struct_" + key), true), ("__pascal_" + key), pbase);
        const st0 = mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true);
        const st1 = ((tps === null) ? st0 : xarAddTparamsMap(tps, mapPut(st0, ("__type_tparams_" + key), tps)));
        const st2 = xarModPutDef(xarModPutDef(xarModPutDef(st1, modPfx, slow), modPfx, ("make-" + slow)), modPfx, (slow + "-p"));
        return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx);
      } else if ((al_equal(hn, "data") && pairp(tail(f)) && al_truthy(xarCoreMTypeHdrP(head(tail(f)))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const tlow = stringDowncase(traw);
        const tpbase = xarPascalBaseFor(traw, cases);
        const dtag = xarDataPickDtag(tail(tail(f)));
        const vraws = xarDataVarRaws(tail(tail(f)), null);
        const key = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
        const st00 = mapPut(mapPut(mapPut(mapPut(stbl, ("__type_" + key), true), ("__adt_dtag_" + key), dtag), ("__adt_vraws_" + key), vraws), ("__pascal_" + key), tpbase);
        const st0 = mapPut(st00, (((modPfx === null) ? "__top_type_" : "__mod_type_") + key), true);
        const st1 = ((tps === null) ? st0 : xarAddTparamsMap(tps, mapPut(st0, ("__type_tparams_" + key), tps)));
        const st2 = xarModPutDef(xarModPutDef(st1, modPfx, tlow), modPfx, (tlow + "-p"));
        const md0 = ((modPfx === null) ? new Map() : al_map_get_or(st2, ("__mod_defs_" + modPfx), new Map()));
        const md1 = xarModAddDataVarDefs(md0, tail(tail(f)));
        const st3 = ((modPfx === null) ? st2 : mapPut(st2, ("__mod_defs_" + modPfx), md1));
        const st4 = xarPrescanDataVariants(tlow, tail(tail(f)), st3, cases, modPfx);
        return xarPrescanTypeHdrsLoop(rem, mapPut(st4, "__has_adt", true), cases, modPfx);
      } else {
        return xarPrescanTypeHdrsLoop(rem, stbl, cases, modPfx);
      }
    }
  }
}

/** Create a module-resolution context map seeded with the current inline module name (if any). */
export function xarModCtxEmpty(curmod: unknown): unknown {
  if ((curmod === null)) {
    return new Map();
  } else {
    return mapPut(new Map(), "__curmod", curmod);
  }
}

/**
 * Bind explicitly listed `:only` imported symbols to their source module in a pre-scan module
 * context.
 */
export function xarModCtxAddOnly(ctx: unknown, tm: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return ctx;
  } else if (pairp(xs)) {
    return xarModCtxAddOnly(mapPut(ctx, ("__uq_" + stringDowncase(al_str(head(xs)))), tm), tm, tail(xs));
  } else {
    return ctx;
  }
}

/** Bind all exported or defined symbols of an imported inline module into a pre-scan module context. */
export function xarModCtxAddAllMod(ctx: unknown, tm: unknown, mdefs: unknown): unknown {
  if ((mdefs === null)) {
    return ctx;
  } else {
    return xarModCtxAddOnlyKeys(ctx, tm, mapKeys(mdefs));
  }
}

/**
 * Tail-recursively register a list of lowercased member keys as unqualified imports from a target
 * module.
 */
export function xarModCtxAddOnlyKeys(ctx: unknown, tm: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return ctx;
  } else {
    return xarModCtxAddOnlyKeys(mapPut(ctx, ("__uq_" + head(ks)), tm), tm, tail(ks));
  }
}

/**
 * Update a pre-scan module context with an `(import ...)` form's alias (`:as`), `:only` filter, or
 * whole-module exports.
 */
export function xarModCtxApplyImport(ctx: unknown, f: unknown, stbl: unknown): unknown {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return ctx;
  } else {
    const tm = stringDowncase(al_str(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(al_str(alias)) : tm);
    const c1 = mapPut(ctx, ("__al_" + apfx), tm);
    if (al_truthy(hasAl)) {
      return c1;
    } else if ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))) {
      return xarModCtxAddOnly(c1, tm, onlys);
    } else {
      const exps = ((stbl === null) ? null : stbl.get(("__mod_exps_" + tm)));
      if ((!(exps === null))) {
        return xarModCtxAddAllMod(c1, tm, exps);
      } else {
        return xarModCtxAddAllMod(c1, tm, ((stbl === null) ? null : stbl.get(("__mod_defs_" + tm))));
      }
    }
  }
}

/**
 * Second pre-scan pass resolving `struct` field lists (now that all type headers are known) and
 * registering struct accessors.
 */
export function xarPrescanTypeFieldsLoop(forms: unknown, stbl: unknown, modCtx: unknown, modPfx: unknown): unknown {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarPrescanTypeFieldsLoop(rem, stbl, modCtx, modPfx);
    } else {
      const hn = al_str(head(f));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(al_str(head(tail(f))));
        const s1 = xarPrescanTypeFieldsLoop(tail(tail(f)), stbl, xarModCtxEmpty(mpfx), mpfx);
        return xarPrescanTypeFieldsLoop(rem, s1, modCtx, modPfx);
      } else if (al_equal(hn, "import")) {
        return xarPrescanTypeFieldsLoop(rem, stbl, xarModCtxApplyImport(modCtx, f, stbl), modPfx);
      } else if (al_truthy(xarImplFormP(f))) {
        return xarPrescanTypeFieldsLoop(rem, xarPrescanImplCtx(f, stbl, modCtx, modPfx), modCtx, modPfx);
      } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
        pairp(tail(f)) &&
        al_truthy(xarCoreMTypeHdrP(head(tail(f)))))) {
        const [_ssym, sname, tps] = xarSplitTypeHdr(head(tail(f)));
        const slow = stringDowncase(sname);
        const tpset = xarTparamStrsToSet(xarValueTparams(tps), new Map());
        const stblTp = xarStblWithHdrParams(stbl, tpset, tps);
        const fields = xarStructFieldsCtx(f, stblTp, tpset, modCtx);
        const fnames = xarFieldNamesLoop(fields, null);
        const ftys = xarFieldTysLoop(fields, tpset, null);
        const st0 = (
          (modPfx === null)
            ? mapPut(mapPut(mapPut(stbl, sname, fnames), slow, fnames), ("__ftys_" + slow), ftys)
            : (() => {
              const qlow = (modPfx + "/" + slow);
              const md0 = al_map_get_or(stbl, ("__mod_defs_" + modPfx), new Map());
              return mapPut(mapPut(mapPut(mapPut(stbl, (modPfx + "/" + sname), fnames), qlow, fnames), ("__ftys_" + qlow), ftys), ("__mod_defs_" + modPfx), xarModAddStructDefNames(md0, slow, fnames));
            })()
        );
        return xarPrescanTypeFieldsLoop(rem, st0, modCtx, modPfx);
      } else {
        return xarPrescanTypeFieldsLoop(rem, stbl, modCtx, modPfx);
      }
    }
  }
}

/**
 * Extract refinement predicate expressions from typed function parameters so effect pre-scanning
 * inspects them too.
 */
export function xarPrescanParamPreds(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if (pairp(ps)) {
    const [_sym, _ht, _ty, hp, pred] = xarSplitTypedParam(head(ps));
    return xarPrescanParamPreds(tail(ps), (al_truthy(hp) ? cons(pred, acc) : acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Third pre-scan pass counting functions, types, effectful definitions, and effectful primitives
 * across top-level and module bodies.
 */
export function xarPrescanTopLoopMod(forms: unknown, df: unknown, st: unknown, ef: unknown, sx: unknown, jt: unknown, sp: unknown, pm: unknown, io: unknown, stbl: unknown, cases: unknown, modCtx: unknown, modPfx: unknown): unknown {
  if ((forms === null)) {
    return [df, st, ef, sx, jt, sp, pm, stbl, io];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!pairp(f))) {
      return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
    } else {
      const hd = head(f);
      if ((!symbolp(hd))) {
        const [nsx, njt, nsp, npm, nio] = xarPrescanExprLoop([f], sx, jt, sp, pm, io);
        return xarPrescanTopLoopMod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
          const mpfx = stringDowncase(al_str(head(tail(f))));
          const mres = xarPrescanTopLoopMod(tail(tail(f)), df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxEmpty(mpfx), mpfx);
          return xarCoreMPrescanResume(rem, mres, cases, modCtx, modPfx);
        } else if (al_equal(hn, "import")) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxApplyImport(modCtx, f, stbl), modPfx);
        } else if (al_equal(hn, "export")) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
        } else if (al_truthy(xarTraitFormP(f))) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
        } else if (al_truthy(xarImplFormP(f))) {
          const [traw, _ty] = xarImplHdr(f);
          const tkey = xarResolveTraitKeyCtx(traw, modCtx, stbl);
          const mres = xarPrescanTopLoopMod(xarImplRenamedMembersIn(f, tkey, modPfx), df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
          return xarCoreMPrescanResume(rem, mres, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-"))) {
          const tps0 = (
            (pairp(tail(f)) && al_truthy(xarFnHdrP(head(tail(f)))))
              ? (() => {
                const [_fs, _fr, ts] = xarSplitFnHdr(head(tail(f)));
                return ts;
              })()
              : null
          );
          const [tps, evars] = xarPartitionTparams(tps0);
          const tpset = ((tps === null) ? null : xarTparamStrsToSet(tps, new Map()));
          const evset = ((evars === null) ? null : xarTparamStrsToSet(evars, new Map()));
          const rest = ((pairp(tail(f)) && pairp(tail(tail(f)))) ? tail(tail(tail(f))) : null);
          const ppreds = (
            (pairp(tail(f)) && pairp(tail(tail(f))))
              ? xarPrescanParamPreds(head(tail(tail(f))), null)
              : null
          );
          const [hr, rty, hc, cs, reqs, ens, decs, body] = xarSplitDefunPartsEv(rest, evset);
          const [_rbase, hrp, rpred] = (al_truthy(hr) ? xarSplitRetRefinementTp(rty, stbl, tpset, modCtx) : [null, null, null]);
          const e0 = xarPushListRev(ppreds, xarPushListRev(reqs, xarPushListRev(ens, xarPushListRev(decs, xarPushListRev(body, null)))));
          const allE = (al_truthy(hrp) ? cons(rpred, e0) : e0);
          const isEff = (al_truthy(hc) ? al_bool((!al_truthy(xarCapSpecPureP(cs)))) : null);
          const [nsx, njt, nsp, npm, nio] = xarPrescanExprLoop(allE, sx, jt, sp, pm, io);
          return xarPrescanTopLoopMod(rem, al_wrap((df + 1n)), st, (al_truthy(isEff) ? al_wrap((ef + 1n)) : ef), nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "type") && pairp(tail(f)) && pairp(tail(tail(f))))) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "defstruct") || al_equal(hn, "struct") || al_equal(hn, "data"))) {
          if ((pairp(tail(f)) && al_truthy(xarCoreMTypeHdrP(head(tail(f)))))) {
            return xarPrescanTopLoopMod(rem, df, al_wrap((st + 1n)), ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
          } else {
            return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
          }
        } else {
          const [nsx, njt, nsp, npm, nio] = xarPrescanExprLoop([f], sx, jt, sp, pm, io);
          return xarPrescanTopLoopMod(rem, df, st, ef, nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx);
        }
      }
    }
  }
}

/**
 * Continue the top-level pre-scan over REM from the counters and symbol table a nested module or
 * impl-body pre-scan returned as #(df st ef sx jt sp pm stbl io).
 */
// local
function xarCoreMPrescanResume(rem: unknown, mres: unknown, cases: unknown, modCtx: unknown, modPfx: unknown): unknown {
  return xarPrescanTopLoopMod(rem, al_at(mres, 0n), al_at(mres, 1n), al_at(mres, 2n), al_at(mres, 3n), al_at(mres, 4n), al_at(mres, 5n), al_at(mres, 6n), al_at(mres, 8n), al_at(mres, 7n), cases, modCtx, modPfx);
}

/**
 * Record every variadic `&rest` function as `__varfn_<key>` -> fixed leading parameter count, so a
 * target without variadics (Rust) can pack a call's trailing arguments into the single tail argument
 * its rendered parameter list declares.
 */
export function xarPrescanVarfnsLoop(forms: unknown, stbl: unknown, modPfx: unknown): unknown {
  if ((!pairp(forms))) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarPrescanVarfnsLoop(rem, stbl, modPfx);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        return xarPrescanVarfnsLoop(rem, xarPrescanVarfnsLoop(tail(tail(f)), stbl, stringDowncase(al_str(head(tail(f))))), modPfx);
      } else if (((flen >= 3n) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun-local")) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const k = xarFnFixedArity(head(tail(tail(f))), null, 0n);
        const low = stringDowncase(fraw);
        const key = ((modPfx === null) ? low : (modPfx + "/" + low));
        return xarPrescanVarfnsLoop(rem, ((k >= 0n) ? mapPut(stbl, ("__varfn_" + key), k) : stbl), modPfx);
      } else {
        return xarPrescanVarfnsLoop(rem, stbl, modPfx);
      }
    }
  }
}

/**
 * Fixed leading parameter count of a `(lambda (... &rest tail) ...)` form, or -1 when the
 * expression is not a variadic lambda, so a target without variadic closures can pack its tail.
 */
export function xarLambdaRestK(e: unknown): unknown {
  if ((pairp(e) &&
    symbolp(head(e)) &&
    (!(head(e) === null)) &&
    al_equal(stringDowncase(al_str(head(e))), "lambda") &&
    pairp(tail(e)) &&
    pairp(head(tail(e))))) {
    return xarFnFixedArity(head(tail(e)), null, 0n);
  } else {
    return -1n;
  }
}

/**
 * Record one local binder in the `__lamvar_` table, poisoning the entry to -1 as soon as the same
 * name is bound twice with different shapes so no call site is ever packed on a guess.
 */
export function xarPrescanLamvarsPut(stbl: unknown, nm: unknown, k: unknown): unknown {
  const key = ("__lamvar_" + stringDowncase(nm));
  const prev = stbl.get(key);
  if ((prev === null)) {
    return mapPut(stbl, key, k);
  } else if ((prev === k)) {
    return stbl;
  } else {
    return mapPut(stbl, key, -1n);
  }
}

/**
 * Record every `let`/`let*`/`bind` binder, mapping a name bound to a variadic `&rest` lambda to its
 * fixed arity and poisoning every other binder of that name.
 */
export function xarPrescanLamvarsBinds(bs: unknown, stbl: unknown): unknown {
  if ((!pairp(bs))) {
    return stbl;
  } else {
    const b = head(bs);
    const s1 = ((pairp(b) && symbolp(head(b)) && (!(head(b) === null)) && pairp(tail(b))) ? xarPrescanLamvarsPut(stbl, al_str(head(b)), xarLambdaRestK(head(tail(b)))) : ((symbolp(b) && (!(b === null))) ? xarPrescanLamvarsPut(stbl, al_str(b), -1n) : stbl));
    return xarPrescanLamvarsBinds(tail(bs), s1);
  }
}

/**
 * Poison every function or lambda parameter name, since a parameter holding a closure carries no
 * statically known rest arity.
 */
export function xarPrescanLamvarsParams(ps: unknown, stbl: unknown): unknown {
  if ((!pairp(ps))) {
    if ((symbolp(ps) && (!(ps === null)))) {
      return xarPrescanLamvarsPut(stbl, al_str(ps), -1n);
    } else {
      return stbl;
    }
  } else {
    const p = head(ps);
    const nm = ((symbolp(p) && (!(p === null))) ? al_str(p) : ((pairp(p) && symbolp(head(p)) && (!(head(p) === null))) ? al_str(head(p)) : null));
    const s1 = ((nm === null) ? stbl : xarPrescanLamvarsPut(stbl, nm, -1n));
    return xarPrescanLamvarsParams(tail(ps), s1);
  }
}

/**
 * Push a form's children onto the pre-scan work list, skipping the improper lists the typed
 * append rejects (quoted dotted pairs reach this walk as ordinary data).
 */
export function xarPrescanLamvarsPush(xs: unknown, rem: unknown): unknown {
  if (al_truthy(xarProperListP(xs))) {
    return xarAppendFast(xs, rem);
  } else {
    return rem;
  }
}

/**
 * Walk every form recording which local names always hold a variadic `&rest` lambda, so Rust, C++20
 * and Erlang can pack the trailing arguments of a `funcall` on such a name into the single list or
 * vector parameter their rendered closure signature declares.
 */
export function xarPrescanLamvarsLoop(stk: unknown, stbl: unknown): unknown {
  if ((!pairp(stk))) {
    return stbl;
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if ((!pairp(f))) {
      return xarPrescanLamvarsLoop(rem, stbl);
    } else if ((!(symbolp(head(f)) && (!(head(f) === null))))) {
      return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(f, rem), stbl);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if ((pairp(tail(f)) &&
        (al_equal(hn, "let") ||
          al_equal(hn, "let*") ||
          al_equal(hn, "par-let") ||
          al_equal(hn, "bind") ||
          al_equal(hn, "mv-let")))) {
        return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(tail(tail(f)), rem), xarPrescanLamvarsBinds(head(tail(f)), stbl));
      } else if ((al_equal(hn, "lambda") && pairp(tail(f)))) {
        return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(tail(tail(f)), rem), xarPrescanLamvarsParams(head(tail(f)), stbl));
      } else if ((pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        (al_equal(hn, "def") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "defmacro")))) {
        return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(tail(tail(tail(f))), rem), xarPrescanLamvarsParams(head(tail(tail(f))), stbl));
      } else if (al_truthy(xarStrEq2(hn, "quote", "quasiquote"))) {
        return xarPrescanLamvarsLoop(rem, stbl);
      } else {
        return xarPrescanLamvarsLoop(xarPrescanLamvarsPush(tail(f), rem), stbl);
      }
    }
  }
}

/**
 * Fixed leading parameter count of the variadic `&rest` lambda a `funcall` targets, whether written
 * inline or named by a local binding the pre-scan proved always holds one; -1 when neither applies.
 */
export function xarLamvarCallK(callee: unknown, stbl: unknown): unknown {
  const k = xarLambdaRestK(callee);
  if ((k >= 0n)) {
    return k;
  } else if (((stbl === null) || (callee === null) || (!symbolp(callee)))) {
    return -1n;
  } else {
    const hit = stbl.get(("__lamvar_" + stringDowncase(al_str(callee))));
    if ((hit === null)) {
      return -1n;
    } else {
      return hit;
    }
  }
}

/** Push every element of a form onto the length-indexed-vector scan worklist paired with its active type-param set. */
export function xarSizedVecPush(f: unknown, tpset: unknown, stk: unknown): unknown {
  if ((!pairp(f))) {
    return stk;
  } else {
    return xarSizedVecPush(tail(f), tpset, cons(cons(head(f), tpset), stk));
  }
}

/**
 * Extract the enclosing declaration's value type-parameter set when a form introduces a generic header,
 * so `(vec a 4)` inside `(def (f a) ...)` / `(struct (S a) ...)` / `(data (D a) ...)` / `(type (T a) ...)`
 * is recognized as a length-indexed vector and emits Python's `from typing import Annotated`.
 */
export function xarSizedVecChildTpset(f: unknown, curTpset: unknown): unknown {
  if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
    const hn = stringDowncase(al_str(head(f)));
    if ((al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "defun-local"))) {
      if (al_truthy(xarFnHdrP(head(tail(f))))) {
        const [_fs, _fr, tps] = xarSplitFnHdr(head(tail(f)));
        const vtps = xarValueTparams(tps);
        if ((vtps === null)) {
          return curTpset;
        } else {
          return xarTparamStrsToSet(vtps, ((curTpset === null) ? new Map() : curTpset));
        }
      } else {
        return curTpset;
      }
    } else if ((al_equal(hn, "struct") ||
      al_equal(hn, "defstruct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type"))) {
      if (pairp(head(tail(f)))) {
        const [_ts, _tr, tps] = xarSplitTypeHdr(head(tail(f)));
        const vtps = xarValueTparams(tps);
        if ((vtps === null)) {
          return curTpset;
        } else {
          return xarTparamStrsToSet(vtps, ((curTpset === null) ? new Map() : curTpset));
        }
      } else {
        return curTpset;
      }
    } else {
      return curTpset;
    }
  } else {
    return curTpset;
  }
}

/**
 * Recognize a length-indexed vector annotation (`(vec T N)`, `(pvec T N)`, `(f64-vec N)`, ...), using
 * the element type (under the active generic `tpset`) to reject value forms such as `(vec 1 2)`.
 */
export function xarSizedVecFormP(f: unknown, stbl: unknown, tpset: unknown): unknown {
  return (
    pairp(f)
      ? (
        symbolp(head(f))
          ? (
            (!(head(f) === null))
              ? (
                (!(al_eq(head(f), true)))
                  ? (
                    al_truthy(xarProperListP(f))
                      ? (() => {
                        const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(f))));
                        const args = tail(f);
                        if (al_truthy(xarPrimVecHeadP(hn))) {
                          return al_bool((xarPrimVecLen(args) >= 0n));
                        } else if ((al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
                          return (
                            (xarVecTailLen(args) >= 0n)
                              ? xarIsTypeExprCtxP(head(args), stbl, ((tpset === null) ? new Map() : tpset), null)
                              : null
                          );
                        } else {
                          return null;
                        }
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
}

/**
 * Flag programs that annotate a length-indexed vector anywhere, so the Python view imports
 * `Annotated` exactly when its `Annotated[list[T], N]` annotations need the name.
 */
export function xarPrescanSizedVecLoop(stk: unknown, stbl: unknown): unknown {
  if ((!pairp(stk))) {
    return stbl;
  } else {
    const it = head(stk);
    const f = head(it);
    const tpset = tail(it);
    const rem = tail(stk);
    if ((!pairp(f))) {
      return xarPrescanSizedVecLoop(rem, stbl);
    } else if (al_truthy(xarSizedVecFormP(f, stbl, tpset))) {
      return mapPut(stbl, "__has_sized_vec", true);
    } else {
      return xarPrescanSizedVecLoop(xarSizedVecPush(f, xarSizedVecChildTpset(f, tpset), rem), stbl);
    }
  }
}

/**
 * Run the four-phase pre-scan (type headers, struct fields, variadic functions, effect/def counts)
 * and return the summary stats vector.
 */
export function xarPrescanTopLoop(forms: unknown, df: unknown, st: unknown, ef: unknown, sx: unknown, jt: unknown, sp: unknown, pm: unknown, io: unknown, stbl: unknown, cases: unknown): unknown {
  const s1 = xarPrescanTypeHdrsLoop(forms, stbl, cases, null);
  const s1b = (s1.has("__has_adt") ? s1 : mapPut(s1, "__no_adt", true));
  const s2 = xarPrescanTypeFieldsLoop(forms, s1b, new Map(), null);
  const s3 = xarPrescanVarfnsLoop(forms, s2, null);
  const s4 = xarPrescanLamvarsLoop(forms, s3);
  const s5 = xarPrescanSizedVecLoop([cons(forms, null)], s4);
  return xarPrescanTopLoopMod(forms, df, st, ef, sx, jt, sp, pm, io, s5, cases, new Map(), null);
}

/** Pre-scan parsed forms using a pre-extracted raw-source declaration casing table. */
export function xarPrescanWithCases(forms: unknown, cases: unknown): unknown {
  return xarPrescanTopLoop(forms, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, new Map(), cases);
}

/** Pre-scan parsed forms with an empty casing table when original source text is unavailable. */
export function xarPrescan(forms: unknown): unknown {
  return xarPrescanWithCases(forms, new Map());
}

/**
 * Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
 * comma-separated banner summary.
 */
export function xarFormatEffects(stats: readonly unknown[]): unknown {
  const sx = al_at(stats, 3n);
  const jt = al_at(stats, 4n);
  const sp = al_at(stats, 5n);
  const pm = al_at(stats, 6n);
  const io = al_vec_get_or(stats, 8n, 0n);
  const p5 = ((io > 0n) ? [("io=" + al_str(io))] : null);
  const p4 = ((pm > 0n) ? cons(("pmap=" + al_str(pm)), p5) : p5);
  const p3 = ((sp > 0n) ? cons(("spawn=" + al_str(sp)), p4) : p4);
  const p2 = ((jt > 0n) ? cons(("xa-jit-call=" + al_str(jt)), p3) : p3);
  const p1 = ((sx > 0n) ? cons(("sys-exec=" + al_str(sx)), p2) : p2);
  if ((p1 === null)) {
    return null;
  } else {
    return stringJoin(p1, ", ");
  }
}

/** Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering. */
export function xarRenderPyTvarNames(vs: XarStrList, acc: XarStrList): string {
  if ((vs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const tv = head(vs);
    return xarRenderPyTvarNames(tail(vs), cons((tv + " = TypeVar(\"" + tv + "\")\n"), acc));
  }
}

/**
 * Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
 * dataclass/typing imports).
 */
export function xarRenderBanner(stats: unknown, lang: unknown): unknown {
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const stbl = al_at(stats, 7n);
  const hasGen = (al_bool((!(stbl === null))) && al_bool(stbl.has("__has_generics")));
  const cmt = (al_equal(lang, "py") ? "# " : "// ");
  const lname = (al_equal(lang, "py") ? "python" : lang);
  const head_2 = (cmt + "[Alien pure view (" + lname + ") | " + al_str(df) + " fns, " + al_str(st) + " structs | " + al_str(ef) + " effectful]\n");
  const eff = xarFormatEffects(stats);
  const effLine = ((eff === null) ? "" : (cmt + "effects: " + eff + "\n"));
  const intLine = (
    (al_equal(lang, "js") || al_equal(lang, "ts"))
      ? (cmt + "integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;\n" + cmt + "mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.\n")
      : ""
  );
  const pyDc = (
    (al_equal(lang, "py") && (st > 0n))
      ? "from __future__ import annotations\nfrom dataclasses import dataclass\n"
      : ""
  );
  const pyGen = (
    (al_equal(lang, "py") && al_truthy(hasGen))
      ? (() => {
        const atv = stbl.get("__all_tvar_names");
        const vs = ((atv === null) ? null : mapKeys(atv));
        return (((st > 0n) ? "" : "from __future__ import annotations\n") + "from typing import Generic, TypeVar\n" + xarRenderPyTvarNames(vs, null));
      })()
      : ""
  );
  const pyAnn = (
    (al_equal(lang, "py") && (!(stbl === null)) && stbl.has("__has_sized_vec"))
      ? ((((st > 0n) || al_truthy(hasGen)) ? "" : "from __future__ import annotations\n") + "from typing import Annotated\n")
      : ""
  );
  const pyTr = (
    (al_equal(lang, "py") && (!(stbl === null)) && stbl.has("__has_trait_decl"))
      ? ((
        ((st > 0n) || al_truthy(hasGen) || (al_len(pyAnn) > 0n))
          ? ""
          : "from __future__ import annotations\n"
      ) + "from typing import Protocol\n")
      : ""
  );
  return (head_2 + effLine + intLine + pyDc + pyGen + pyAnn + pyTr);
}

