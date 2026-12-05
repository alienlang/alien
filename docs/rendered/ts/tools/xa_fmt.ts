// [Alien pure view (ts) | 469 fns, 0 structs | 35 effectful]
// effects: sys-exec=24, pmap=2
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Rebuild CST item replacing its node while preserving lead-triv & eol-cmt (single-eval). */
// macro
export function xafItemWithNode(it: unknown, nd: unknown): unknown {
  return [sym("let"), [[sym("it#"), it]], [sym("xaf-mk-item"), [sym("xaf-item-triv"), sym("it#")], nd, [sym("xaf-item-eol"), sym("it#")]]];
}

/** Return (values t (xaf-mk-list-node items trail)) if chg, else (values nil orig). */
// macro
export function xafRetListIf(chg: unknown, items: unknown, trail: unknown, orig: unknown): unknown {
  return [sym("if"), chg, [sym("values"), [sym("not"), null], [sym("xaf-mk-list-node"), items, trail]], [sym("values"), null, orig]];
}

/** Eager self-test runner (runs every form without short-circuiting) + unchanged helper. */
// macro
export function xafAllPass(...forms: readonly unknown[]): unknown {
  if ((forms === null)) {
    return [sym("not"), null];
  } else if ((tail(forms) === null)) {
    return head(forms);
  } else {
    return [sym("let"), [[sym("ok#"), head(forms)], [sym("rest#"), [sym("xaf-all-pass"), ...tail(forms)]]], [sym("and"), sym("ok#"), sym("rest#")]];
  }
}

/** Self-test helper asserting that formatting leaves a source snippet byte-identical. */
// macro
export function xafStUnchanged(name: unknown, src: unknown, flags: unknown): unknown {
  return [sym("let"), [[sym("s#"), src]], [sym("xaf-st-case"), name, sym("s#"), sym("s#"), flags]];
}

/** Shared type aliases for common formatter containers and pure higher-order callbacks. */
export type XafStrList = readonly string[];

export type XafStrSet = ReadonlyMap<string, boolean>;

export type XafStrMap = ReadonlyMap<string, string>;

export type XafParseRes = [boolean, unknown];

export type XafPred<A> = ((a0: A) => boolean);

export type XafCmp<A> = ((a0: A, a1: A) => boolean);

/** Classify ASCII whitespace bytes (space, tab, LF, CR) for tokenization. */
export function xafWsP(cc: bigint): boolean {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Identify delimiter bytes that terminate plain atoms in the Alien reader grammar. */
export function xafDelimP(cc: bigint): boolean {
  return al_or(
    xafWsP(cc),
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

/** Tail-recursive accumulator measuring list length without stack growth. */
export function xafListLenLoop<A>(xs: readonly A[], n: bigint): bigint {
  if ((xs === null)) {
    return n;
  } else {
    return xafListLenLoop(tail(xs), al_wrap((n + 1n)));
  }
}

/** Compute proper list length for AST/CST arity and bounds checks. */
export function xafListLen<A>(xs: readonly A[]): bigint {
  return xafListLenLoop(xs, 0n);
}

/** Prepend reversed elements onto a tail list in linear time. */
export function xafRevAppend<A>(rxs: readonly A[], tail_2: readonly A[]): readonly A[] {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xafRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Non-destructively concatenate two lists for trivia and AST item splicing. */
export function xafAppend<A>(xs: readonly A[], ys: readonly A[]): readonly A[] {
  return xafRevAppend(reverse(xs), ys);
}

/** Check whether a pure predicate holds for at least one element of a list. */
export function xafAnyP<A>(xs: readonly A[], pred: XafPred<A>): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(pred(head(xs)))) {
    return true;
  } else {
    return xafAnyP(tail(xs), pred);
  }
}

/** Check whether a pure predicate holds for every element of a list. */
export function xafAllP<A>(xs: readonly A[], pred: XafPred<A>): boolean {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xafAllP(tail(xs), pred);
  } else {
    return null;
  }
}

/** Build an indentation string using 16-, 4-, and 1-space chunks to cut allocations. */
export function xafSpacesLoop(n: bigint, acc: XafStrList): string {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 16n)) {
    return xafSpacesLoop(al_wrap((n - 16n)), cons("                ", acc));
  } else if ((n >= 4n)) {
    return xafSpacesLoop(al_wrap((n - 4n)), cons("    ", acc));
  } else {
    return xafSpacesLoop(al_wrap((n - 1n)), cons(" ", acc));
  }
}

/** Produce an indentation prefix of ASCII spaces for emitted lines. */
export function xafSpaces(n: bigint): string {
  if ((n <= 0n)) {
    return "";
  } else {
    return xafSpacesLoop(n, null);
  }
}

/** Scan backward from a byte offset to the preceding newline to find its column. */
export function xafLineColLoop(src: string, pos: bigint, i: bigint): bigint {
  if ((i < 0n)) {
    return pos;
  } else if ((al_at(src, i) === 10n)) {
    return al_wrap((pos - al_wrap((i + 1n))));
  } else {
    return xafLineColLoop(src, pos, al_wrap((i - 1n)));
  }
}

/** Compute the 0-based source column of a token for span-preserving reindentation. */
export function xafLineCol(src: string, pos: bigint): bigint {
  return xafLineColLoop(src, pos, al_wrap((pos - 1n)));
}

/** Check whether a rendered fragment spans multiple lines to decide inline vs. block layout. */
export function xafHasNl(s: string): boolean {
  return al_bool((bytesFindByte(s, 0n, 10n) >= 0n));
}

/** Strip trailing horizontal whitespace and CR bytes from the end of a comment slice. */
export function xafTrimRightLoop(s: string, i: bigint): string {
  if ((i <= 0n)) {
    return "";
  } else {
    const c = al_at(s, al_wrap((i - 1n)));
    if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xafTrimRightLoop(s, al_wrap((i - 1n)));
    } else {
      return al_sub(s, 0n, i);
    }
  }
}

/** Normalize captured comment text by removing trailing spaces, tabs, and CR. */
export function xafTrimRight(s: string): string {
  return xafTrimRightLoop(s, al_len(s));
}

/** Locate the first newline byte in a string, or -1 if single-line. */
export function xafFirstNlPos(s: string): bigint {
  return bytesFindByte(s, 0n, 10n);
}

/**
 * Scanner state shared by every raw-text scanner below; it mirrors the builtin reader's tokenizer (parse-lisp) exactly.
 * Mode: nil = at a token start (after whitespace, a delimiter or a closed literal), 1 = inside a plain atom (a `|` there is an
 * ordinary byte), 34 = inside "string", 124 = inside |symbol|. Inside a literal a backslash escapes the next byte and only the
 * matching unescaped terminator closes it (`;` `(` `"` ... are ordinary bytes there). `esc` = previous byte was an escaping
 * backslash.
 * Check whether the raw-text scanner is currently inside a string or |symbol| literal.
 */
export function xafLitP(m: unknown): unknown {
  return (al_truthy(m) ? (al_bool((m === 34n)) || al_bool((m === 124n))) : null);
}

/** Advance the raw-text scanner mode on one non-literal, non-comment byte. */
export function xafStepMode(c: unknown): unknown {
  if ((c === 34n)) {
    return 34n;
  } else if ((c === 124n)) {
    return 124n;
  } else if (al_truthy(xafDelimP(c))) {
    return null;
  } else {
    return 1n;
  }
}

/** Mode after consuming s[i,end). A `;` outside a literal skips to the end of its line. Mode 1 never survives a line end. */
export function xafScanMode(s: unknown, i: unknown, end: unknown, m: unknown, esc: unknown): unknown {
  if ((i >= end)) {
    if (al_eq(m, 1n)) {
      return null;
    } else {
      return m;
    }
  } else {
    const c = al_at(s, i);
    if (al_truthy(xafLitP(m))) {
      if (al_truthy(esc)) {
        return xafScanMode(s, al_wrap((i + 1n)), end, m, null);
      } else if ((c === 92n)) {
        return xafScanMode(s, al_wrap((i + 1n)), end, m, true);
      } else if ((c === m)) {
        return xafScanMode(s, al_wrap((i + 1n)), end, null, null);
      } else {
        return xafScanMode(s, al_wrap((i + 1n)), end, m, null);
      }
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, i, 10n);
      if (((nl < 0n) || (nl >= end))) {
        return null;
      } else {
        return xafScanMode(s, nl, end, null, null);
      }
    } else if ((al_eq(m, 1n) && (c === 124n))) {
      return xafScanMode(s, al_wrap((i + 1n)), end, 1n, null);
    } else {
      return xafScanMode(s, al_wrap((i + 1n)), end, xafStepMode(c), null);
    }
  }
}

/** Does s[i,n) (one line, starting in mode m) contain a `;` comment outside any literal? */
export function xafLineHasCmtLoop(s: unknown, i: unknown, n: unknown, m: unknown, esc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (al_truthy(xafLitP(m))) {
      if (al_truthy(esc)) {
        return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, m, null);
      } else if ((c === 92n)) {
        return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, m, true);
      } else if ((c === m)) {
        return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, null, null);
      } else {
        return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, m, null);
      }
    } else if ((c === 59n)) {
      return true;
    } else if ((al_eq(m, 1n) && (c === 124n))) {
      return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, 1n, null);
    } else {
      return xafLineHasCmtLoop(s, al_wrap((i + 1n)), n, xafStepMode(c), null);
    }
  }
}

/** Detect a live `;` comment on a rendered block's final line so closing parens break safely. */
export function xafHasTrailingLineCmt(s: unknown): unknown {
  if ((bytesFindByte(s, 0n, 59n) < 0n)) {
    return null;
  } else {
    const n = al_len(s);
    const ls = xafFindLastNl(s, al_wrap((n - 1n)));
    const st = al_wrap((ls + 1n));
    const m0 = xafScanMode(s, 0n, st, null, null);
    return xafLineHasCmtLoop(s, st, n, m0, null);
  }
}

/** Scan backward for the final newline byte to isolate a string's last line. */
export function xafFindLastNl(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 10n)) {
    return i;
  } else {
    return xafFindLastNl(s, al_wrap((i - 1n)));
  }
}

/** Construct a CST item pairing a node with its leading trivia and end-of-line comment. */
export function xafMkItem(triv: unknown, node: unknown, eol: unknown): unknown {
  return [sym("item"), triv, node, eol];
}

/** Access the leading comments and blank-line markers attached to a CST item. */
export function xafItemTriv(it: unknown): unknown {
  return al_at(it, 1n);
}

/** Access the underlying CST node wrapped by an item. */
export function xafItemNode(it: unknown): unknown {
  return al_at(it, 2n);
}

/** Access the trailing same-line comment string attached to a CST item. */
export function xafItemEol(it: unknown): unknown {
  return al_at(it, 3n);
}

/** Read the structural tag ('atom, 'quote, 'list, 'vec, or 'dot) of a CST node. */
export function xafNodeKind(nd: unknown): unknown {
  return al_at(nd, 0n);
}

/** Read a CST node's original source start offset (-1 for rewritten synthetic nodes). */
export function xafNodeStart(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return al_at(nd, 3n);
  } else if (al_eq(k, sym("quote"))) {
    return al_at(nd, 3n);
  } else if (al_eq(k, sym("dot"))) {
    return al_at(nd, 4n);
  } else {
    return al_at(nd, 3n);
  }
}

/** Read a CST node's original source end offset for verbatim span emission. */
export function xafNodeEnd(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return al_at(nd, 4n);
  } else if (al_eq(k, sym("quote"))) {
    return al_at(nd, 4n);
  } else if (al_eq(k, sym("dot"))) {
    return al_at(nd, 5n);
  } else {
    return al_at(nd, 4n);
  }
}

/** Read a CST node's original starting column to compute reindentation deltas. */
export function xafNodeCol(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return al_at(nd, 5n);
  } else if (al_eq(k, sym("quote"))) {
    return al_at(nd, 5n);
  } else if (al_eq(k, sym("dot"))) {
    return al_at(nd, 6n);
  } else {
    return al_at(nd, 5n);
  }
}

/** Distinguish symbol atoms (including |...| escapes) from strings and numeric literals. */
export function xafIsSymNode(nd: unknown): unknown {
  return (al_eq(al_at(nd, 0n), sym("atom")) ? al_at(nd, 6n) : null);
}

/**
 * Exactly parse-lisp's number grammar (xa-std-is-int-str / xa-std-fl-lit-p): an integer is -?DIGITS; an f64 literal is
 * [+-]?DIGITS(.DIGITS)?([eE][+-]?DIGITS)? with a fraction or an exponent and nothing left over. Everything else (`+5`, `1.`,
 * `.5`, `1e`, `1abc`, `0x1f`, `-`) is a symbol.
 * Scan past a contiguous ASCII digit run for reader-exact number classification.
 */
export function xafDigitsEnd(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xafDigitsEnd(s, al_wrap((i + 1n)), n);
    } else {
      return i;
    }
  }
}

/** Validate and advance past an optional float exponent (`e`/`E` with sign and digits). */
export function xafExpEnd(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && ((al_at(s, i) === 101n) || (al_at(s, i) === 69n)))) {
    const j = (
      ((al_wrap((i + 1n)) < n) &&
        ((al_at(s, al_wrap((i + 1n))) === 45n) || (al_at(s, al_wrap((i + 1n))) === 43n)))
        ? al_wrap((i + 2n))
        : al_wrap((i + 1n))
    );
    const k = xafDigitsEnd(s, j, n);
    if ((k === j)) {
      return -1n;
    } else {
      return k;
    }
  } else {
    return i;
  }
}

/** Classify whether an unquoted atom token parses as an integer or f64 literal in parse-lisp. */
export function xafAtomIsNumP(raw: unknown): unknown {
  const n = al_len(raw);
  if ((n === 0n)) {
    return null;
  } else {
    const c0 = al_at(raw, 0n);
    if ((!(((c0 >= 48n) && (c0 <= 57n)) || (c0 === 45n) || (c0 === 43n)))) {
      return null;
    } else {
      const i1 = (((c0 === 45n) || (c0 === 43n)) ? 1n : 0n);
      const e1 = xafDigitsEnd(raw, i1, n);
      if ((e1 === i1)) {
        return null;
      } else {
        const dot = (al_bool((e1 < n)) && al_bool((al_at(raw, e1) === 46n)));
        const e2 = (al_truthy(dot) ? xafDigitsEnd(raw, al_wrap((e1 + 1n)), n) : e1);
        if ((al_truthy(dot) && (e2 === al_wrap((e1 + 1n))))) {
          return null;
        } else if (((!al_truthy(dot)) && (e1 === n))) {
          return al_bool((!(c0 === 43n)));
        } else {
          const e3 = xafExpEnd(raw, e2, n);
          return ((e3 === n) ? (al_truthy(dot) ? dot : al_bool((e3 > e2))) : null);
        }
      }
    }
  }
}

/** Name of a |...| symbol token: the bytes between the bars with `\n` `\t` `\r` unescaped and any other `\x` read as x. */
export function xafBarNameLoop(raw: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= al_wrap((n - 1n)))) {
    return bytesConcat(reverse(acc));
  } else if ((al_at(raw, i) === 92n)) {
    const e = al_at(raw, al_wrap((i + 1n)));
    return xafBarNameLoop(raw, al_wrap((i + 2n)), n, cons(
      ((e === 110n) ? "\n" : ((e === 116n) ? "\t" : ((e === 114n) ? "\r" : al_sub(raw, al_wrap((i + 1n)), al_wrap((i + 2n)))))),
      acc
    ));
  } else {
    return xafBarNameLoop(raw, al_wrap((i + 1n)), n, cons(al_sub(raw, i, al_wrap((i + 1n))), acc));
  }
}

/**
 * Matching key of a symbol token. A plain atom is its lower-cased text; |name| is the SAME symbol as the plain atom `name`
 * (so it keys like it, including |t| / |T| -> "t"), except that names the reader would not read back as a symbol (nil,
 * numbers, `.`, `"`-leading names, the empty name) or names already starting with "|" get a "|" prefix so the map is
 * bijective and no plain atom, string literal, or distinct bar symbol can ever alias another.
 */
export function xafBarLow(raw: unknown): unknown {
  const name = xafBarNameLoop(raw, 1n, al_len(raw), null);
  const low = stringDowncase(name);
  if ((al_equal(low, "nil") ||
    al_equal(name, ".") ||
    (al_len(name) === 0n) ||
    (al_at(low, 0n) === 124n) ||
    (al_at(low, 0n) === 34n) ||
    al_truthy(xafAtomIsNumP(name)))) {
    return ("|" + low);
  } else {
    return low;
  }
}

/** Return the canonical lowercased matching key of a symbol node, or nil for non-symbols. */
export function xafSymLow(nd: unknown): unknown {
  if (al_truthy(xafIsSymNode(nd))) {
    return al_at(nd, 2n);
  } else {
    return null;
  }
}

/** Extract the lowercased head symbol name of a non-empty list node for form dispatch. */
export function xafListHeadLow(nd: readonly unknown[]): unknown {
  if (al_eq(al_at(nd, 0n), sym("list"))) {
    const hd = al_list_head_or(al_at(nd, 1n), null);
    if ((hd === null)) {
      return null;
    } else {
      return xafSymLow(xafItemNode(hd));
    }
  } else {
    return null;
  }
}

/** Scan an escaped string or |symbol| in one pass, carrying the last line start. */
export function xafSkipLitLoop(src: string, i: bigint, n: bigint, term: bigint, ls: bigint): unknown {
  if ((i >= n)) {
    return [null, ((term === 34n) ? "Unterminated string literal" : "Unterminated |symbol|"), ls];
  } else {
    const c = al_at(src, i);
    const next = al_wrap((i + 1n));
    if ((c === term)) {
      return [true, next, ls];
    } else if ((c === 92n)) {
      if ((next >= n)) {
        return xafSkipLitLoop(src, n, n, term, ls);
      } else {
        const after = al_wrap((next + 1n));
        return xafSkipLitLoop(src, after, n, term, ((al_at(src, next) === 10n) ? after : ls));
      }
    } else {
      return xafSkipLitLoop(src, next, n, term, ((c === 10n) ? next : ls));
    }
  }
}

/** Check whether an ASCII string contains any uppercase A..Z byte, avoiding string-downcase allocation when already lowercase. */
// local
function xafHasUpperP(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (((c >= 65n) && (c <= 90n))) {
      return true;
    } else {
      return xafHasUpperP(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Return `s` unchanged when already lowercase, falling back to `string-downcase` only when A..Z is present. */
// local
function xafFastDowncase(s: string): string {
  if (al_truthy(xafHasUpperP(s, 0n, al_len(s)))) {
    return stringDowncase(s);
  } else {
    return s;
  }
}

/** Advance past contiguous horizontal ASCII whitespace (` `, `\t`, `\r`) in a tight loop. */
// local
function xafSkipHorizWs(src: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(src, i);
    if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xafSkipHorizWs(src, al_wrap((i + 1n)), n);
    } else {
      return i;
    }
  }
}

/** Consume horizontal whitespace and an optional trailing `;` comment on the same line. */
export function xafScanEolCmt(src: string, i: bigint, n: bigint): unknown {
  const p = xafSkipHorizWs(src, i, n);
  if (((p < n) && (al_at(src, p) === 59n))) {
    const nl = bytesFindByte(src, p, 10n);
    const end = ((nl < 0n) ? n : nl);
    const txt = xafTrimRight(al_sub(src, p, end));
    return [txt, end];
  } else {
    return ["", p];
  }
}

/**
 * Advance past leading trivia, also tracking current line-start offset ls in O(1).
 * Collect leading comments and blank-line separators preceding the next token.
 */
export function xafScanTriviaLoop(src: string, i: bigint, n: bigint, nls: bigint, ls: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return [reverse(acc), i, ls];
  } else {
    const c = al_at(src, i);
    if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xafScanTriviaLoop(src, xafSkipHorizWs(src, al_wrap((i + 1n)), n), n, nls, ls, acc);
    } else if ((c === 10n)) {
      const next = bytesSkipWs(src, al_wrap((i + 1n)));
      const last = xafFindLastNl(src, al_wrap((next - 1n)));
      const blank = (al_bool((nls > 0n)) || al_bool((last > i)));
      const n2 = (al_truthy(blank) ? 2n : 1n);
      return xafScanTriviaLoop(src, next, n, n2, al_wrap((last + 1n)), ((al_truthy(blank) && (nls < 2n)) ? cons(cons(sym("blank"), 1n), acc) : acc));
    } else if ((c === 59n)) {
      const nl = bytesFindByte(src, i, 10n);
      const end = ((nl < 0n) ? n : nl);
      const txt = xafTrimRight(al_sub(src, i, end));
      const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
      const ls2 = ((nl < 0n) ? ls : al_wrap((nl + 1n)));
      return xafScanTriviaLoop(src, nxt, n, 1n, ls2, cons(cons(sym("cmt"), txt), acc));
    } else {
      return [reverse(acc), i, ls];
    }
  }
}

/** Wrap pending quote prefixes inside-out, scanning for trailing comments only on the complete item. */
// local
function xafAttachNode(src: string, node: readonly unknown[], endPos: bigint, quotes: readonly (readonly unknown[])[], triv: readonly [unknown, unknown][]): unknown {
  if ((quotes === null)) {
    const [eol, nxt] = xafScanEolCmt(src, endPos, al_len(src));
    return [nxt, xafMkItem(triv, node, eol)];
  } else {
    const q = head(quotes);
    const inner = xafMkItem(triv, node, "");
    const wrapped = [sym("quote"), al_at(q, 0n), inner, al_at(q, 1n), endPos, al_at(q, 2n)];
    return xafAttachNode(src, wrapped, endPos, tail(quotes), al_at(q, 3n));
  }
}

/**
 * Dotted pairs follow parse-lisp exactly: a bare unquoted `.` token is a normal item until its list closes; it is the
 * dotted-pair marker only when it is the PENULTIMATE item and at least one item precedes it (so `(. a)`, `(a . b c)` and
 * `#(. 1)` keep `.` as an ordinary symbol, while `(a . b)` is dotted and `#(a . b)` is rejected). A quoted dot (`'.`) or
 * the symbol |.| is never a marker (those are quote / bar nodes, not the bare atom ".").
 * Recognize a bare unquoted `.` atom that may serve as a dotted-pair separator on list close.
 */
export function xafBareDotItemP(it: unknown): unknown {
  const nd = xafItemNode(it);
  return (al_eq(al_at(nd, 0n), sym("atom")) && al_equal(al_at(nd, 1n), "."));
}

/** Check whether a reversed list's penultimate item is a bare `.` with at least one head element. */
export function xafDotPenultP(ritems: unknown): unknown {
  return (
    pairp(ritems)
      ? (
        pairp(tail(ritems))
          ? (pairp(tail(tail(ritems))) ? xafBareDotItemP(head(tail(ritems))) : null)
          : null
      )
      : null
  );
}

/** Fold any leading/EOL comments on the `.` separator into the dotted tail item so none are lost. */
export function xafMergeDotTail(dotIt: unknown, tailIt: unknown): unknown {
  const eol = xafItemEol(dotIt);
  const extra = ((al_len(eol) > 0n) ? [cons(sym("cmt"), eol)] : null);
  return xafMkItem(xafAppend(xafItemTriv(dotIt), xafAppend(extra, xafItemTriv(tailIt))), xafItemNode(tailIt), xafItemEol(tailIt));
}

/** Finish one streaming item at top level; otherwise tail-call the specialized reader. */
// macro
export function xafParseNext(single: unknown, loop: unknown, src: unknown, pos: unknown, n: unknown, ls: unknown, frames: unknown, item: unknown, ritems: unknown): unknown {
  const resume = [loop, src, pos, n, ls, frames, null, [sym("cons"), item, ritems]];
  if (al_truthy(single)) {
    return [sym("if"), [sym("null"), frames], [sym("values"), [sym("quote"), sym("ok")], item, pos, ls], resume];
  } else {
    return resume;
  }
}

/** Preserve the two reader result protocols without branching on mode at runtime. */
// macro
export function xafParseError(single: unknown, msg: unknown, pos: unknown, ls: unknown): unknown {
  if (al_truthy(single)) {
    return [sym("values"), [sym("quote"), sym("err")], msg, pos, ls];
  } else {
    return [sym("values"), null, msg, null];
  }
}

/** Generate the shared EOL fast path, with the appropriate top-level continuation. */
// macro
export function xafDefineParseAdd(single: unknown, name: unknown, loop: unknown): unknown {
  return [sym("def-"), name, [[sym("src"), sym("str")], [sym("end-pos"), sym("i64")], [sym("n"), sym("i64")], [sym("ls"), sym("i64")], [sym("frames"), [sym("list"), sym("vec")]], [sym("quotes"), [sym("list"), sym("vec")]], [sym("triv"), [sym("list"), sym("pair")]], [sym("ritems"), [sym("list"), sym("vec")]], [sym("node"), sym("vec")]], [sym("cond"), [[sym("not"), [sym("null"), sym("quotes")]], [sym("bind"), [sym("next"), sym("item")], [sym("xaf-attach-node"), sym("src"), sym("node"), sym("end-pos"), sym("quotes"), sym("triv")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), sym("item"), sym("ritems")]]], [[sym("fx>="), sym("end-pos"), sym("n")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("n"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [true, [sym("let"), [[sym("c1"), [sym("byte"), sym("src"), sym("end-pos")]]], [sym("cond"), [[sym("or"), [sym("fx="), sym("c1"), 41n], [sym("fx="), sym("c1"), 10n]], [sym("xaf-parse-next"), single, loop, sym("src"), sym("end-pos"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [[sym("and"), [sym("fx="), sym("c1"), 32n], [sym("fx<"), [sym("fx+"), sym("end-pos"), 1n], sym("n")], [sym("let"), [[sym("c2"), [sym("byte"), sym("src"), [sym("fx+"), sym("end-pos"), 1n]]]], [sym("and"), [sym("fx>"), sym("c2"), 32n], [sym("not"), [sym("fx="), sym("c2"), 59n]]]]], [sym("xaf-parse-next"), single, loop, sym("src"), [sym("fx+"), sym("end-pos"), 1n], sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), ""], sym("ritems")]], [true, [sym("bind"), [sym("eol"), sym("next")], [sym("xaf-scan-eol-cmt"), sym("src"), sym("end-pos"), sym("n")], [sym("xaf-parse-next"), single, loop, sym("src"), sym("next"), sym("n"), sym("ls"), sym("frames"), [sym("vec"), [sym("quote"), sym("item")], sym("triv"), sym("node"), sym("eol")], sym("ritems")]]]]]]]];
}

/** Generate both readers from one scanner so full and streaming mode recognize identical tokens. */
// macro
export function xafDefineParseLoop(single: unknown, loop: unknown, attach: unknown): unknown {
  return [sym("def-"), loop, [[sym("src"), sym("str")], [sym("i"), sym("i64")], [sym("n"), sym("i64")], [sym("ls"), sym("i64")], [sym("frames"), [sym("list"), sym("vec")]], [sym("quotes"), [sym("list"), sym("vec")]], [sym("ritems"), [sym("list"), sym("vec")]]], [sym("bind"), [sym("triv"), sym("p"), sym("ls1")], [sym("if"), [sym("and"), [sym("fx<"), sym("i"), sym("n")], [sym("let"), [[sym("c0"), [sym("byte"), sym("src"), sym("i")]]], [sym("and"), [sym("fx>"), sym("c0"), 32n], [sym("not"), [sym("fx="), sym("c0"), 59n]]]]], [sym("values"), null, sym("i"), sym("ls")], [sym("xaf-scan-trivia-loop"), sym("src"), sym("i"), sym("n"), 0n, sym("ls"), null]], [sym("if"), [sym("fx>="), sym("p"), sym("n")], [sym("if"), [sym("or"), [sym("pairp"), sym("frames")], [sym("pairp"), sym("quotes")]], [sym("xaf-parse-error"), single, "Unclosed '(' or '#(' or dangling quote", sym("n"), sym("ls1")], (
    al_truthy(single)
      ? [sym("values"), [sym("quote"), sym("eof")], null, sym("n"), sym("ls1")]
      : [sym("values"), true, [sym("reverse"), sym("ritems")], sym("triv")]
  )], [sym("let"), [[sym("c"), [sym("byte"), sym("src"), sym("p")]]], [sym("cond"), [[sym("or"), [sym("fx="), sym("c"), 39n], [sym("fx="), sym("c"), 96n], [sym("fx="), sym("c"), 44n]], [sym("let*"), [[sym("splice"), [sym("and"), [sym("fx="), sym("c"), 44n], [sym("fx<"), [sym("fx+"), sym("p"), 1n], sym("n")], [sym("fx="), [sym("byte"), sym("src"), [sym("fx+"), sym("p"), 1n]], 64n]]], [sym("qstr"), [sym("cond"), [[sym("fx="), sym("c"), 39n], "'"], [[sym("fx="), sym("c"), 96n], "`"], [sym("splice"), ",@"], [true, ","]]], [sym("next"), [sym("fx+"), sym("p"), [sym("if"), sym("splice"), 2n, 1n]]]], [loop, sym("src"), sym("next"), sym("n"), sym("ls1"), sym("frames"), [sym("cons"), [sym("vec"), sym("qstr"), sym("p"), [sym("fx-"), sym("p"), sym("ls1")], sym("triv")], sym("quotes")], sym("ritems")]]], [[sym("or"), [sym("fx="), sym("c"), 40n], [sym("and"), [sym("fx="), sym("c"), 35n], [sym("fx<"), [sym("fx+"), sym("p"), 1n], sym("n")], [sym("fx="), [sym("byte"), sym("src"), [sym("fx+"), sym("p"), 1n]], 40n]]], [sym("let"), [[sym("fr"), [sym("vec"), [sym("if"), [sym("fx="), sym("c"), 40n], [sym("quote"), sym("list")], [sym("quote"), sym("vec")]], sym("p"), [sym("fx-"), sym("p"), sym("ls1")], sym("ritems"), sym("quotes"), sym("triv")]]], [loop, sym("src"), [sym("fx+"), sym("p"), [sym("if"), [sym("fx="), sym("c"), 40n], 1n, 2n]], sym("n"), sym("ls1"), [sym("cons"), sym("fr"), sym("frames")], null, null]]], [[sym("fx="), sym("c"), 41n], [sym("if"), [sym("or"), [sym("null"), sym("frames")], [sym("pairp"), sym("quotes")]], [sym("xaf-parse-error"), single, "Unexpected ')'", sym("p"), sym("ls1")], [sym("let*"), [[sym("fr"), [sym("car"), sym("frames")]], [sym("kind"), [sym("at"), sym("fr"), 0n]], [sym("start"), [sym("at"), sym("fr"), 1n]], [sym("col"), [sym("at"), sym("fr"), 2n]], [sym("end-pos"), [sym("fx+"), sym("p"), 1n]], [sym("dotted"), [sym("xaf-dot-penult-p"), sym("ritems")]]], [sym("if"), [sym("and"), sym("dotted"), [sym("eq"), sym("kind"), [sym("quote"), sym("vec")]]], [sym("xaf-parse-error"), single, "Dotted pair syntax not allowed inside vector literal", sym("p"), sym("ls1")], [sym("let"), [[sym("node"), [sym("if"), sym("dotted"), [sym("vec"), [sym("quote"), sym("dot")], [sym("reverse"), [sym("cddr"), sym("ritems")]], [sym("xaf-merge-dot-tail"), [sym("cadr"), sym("ritems")], [sym("car"), sym("ritems")]], sym("triv"), sym("start"), sym("end-pos"), sym("col")], [sym("vec"), sym("kind"), [sym("reverse"), sym("ritems")], sym("triv"), sym("start"), sym("end-pos"), sym("col")]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), [sym("cdr"), sym("frames")], [sym("at"), sym("fr"), 4n], [sym("at"), sym("fr"), 5n], [sym("at"), sym("fr"), 3n], sym("node")]]]]]], [[sym("or"), [sym("fx="), sym("c"), 34n], [sym("fx="), sym("c"), 124n]], [sym("bind"), [sym("ok"), sym("end-pos"), sym("ls2")], [sym("xaf-skip-lit-loop"), sym("src"), [sym("fx+"), sym("p"), 1n], sym("n"), sym("c"), sym("ls1")], [sym("if"), [sym("null"), sym("ok")], [sym("xaf-parse-error"), single, sym("end-pos"), sym("p"), sym("ls1")], [sym("let*"), [[sym("raw"), [sym("sub"), sym("src"), sym("p"), sym("end-pos")]], [sym("node"), [sym("vec"), [sym("quote"), sym("atom")], sym("raw"), [sym("if"), [sym("fx="), sym("c"), 34n], sym("raw"), [sym("xaf-bar-low"), sym("raw")]], sym("p"), sym("end-pos"), [sym("fx-"), sym("p"), sym("ls1")], [sym("not"), [sym("fx="), sym("c"), 34n]]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls2"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]], [true, [sym("let*"), [[sym("end-pos"), [sym("bytes-scan-atom"), sym("src"), sym("p")]], [sym("raw"), [sym("sub"), sym("src"), sym("p"), sym("end-pos")]], [sym("numeric"), [sym("and"), [sym("or"), [sym("fx="), sym("c"), 45n], [sym("fx="), sym("c"), 43n], [sym("and"), [sym("fx>="), sym("c"), 48n], [sym("fx<="), sym("c"), 57n]]], [sym("xaf-atom-is-num-p"), sym("raw")]]], [sym("node"), [sym("vec"), [sym("quote"), sym("atom")], sym("raw"), [sym("xaf-fast-downcase"), sym("raw")], sym("p"), sym("end-pos"), [sym("fx-"), sym("p"), sym("ls1")], [sym("not"), sym("numeric")]]]], [attach, sym("src"), sym("end-pos"), sym("n"), sym("ls1"), sym("frames"), sym("quotes"), sym("triv"), sym("ritems"), sym("node")]]]]]]]];
}

xafDefineParseAdd(null, xafParseAddFast, xafParseLoop);

xafDefineParseLoop(null, xafParseLoop, xafParseAddFast);

xafDefineParseAdd(true, xafParseOneAdd, xafParseOneLoop);

xafDefineParseLoop(true, xafParseOneLoop, xafParseOneAdd);

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
export function xafShebangEnd(src: string): bigint {
  const n = al_len(src);
  if (((n >= 2n) && (al_at(src, 0n) === 35n) && (al_at(src, 1n) === 33n))) {
    const nl = bytesFindByte(src, 2n, 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return al_wrap((nl + 1n));
    }
  } else {
    return 0n;
  }
}

/** Parse Alien source text into top-level CST items plus trailing end-of-file trivia. */
export function xafParseCst(src: unknown): unknown {
  const n = al_len(src);
  const sbEnd = xafShebangEnd(src);
  const start = (((sbEnd > 0n) && (al_at(src, al_wrap((sbEnd - 1n))) === 10n)) ? al_wrap((sbEnd - 1n)) : sbEnd);
  return xafParseLoop(src, start, n, sbEnd, null, null, null);
}

/** Reject special forms and control constructs that cannot be safely rewritten into `->>` steps. */
export function xafThreadBadHeadP(hn: unknown): unknown {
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
                                                            al_equal(hn, "trait") ||
                                                            (
                                                              al_equal(hn, "impl") ||
                                                              (
                                                                al_equal(hn, "import") ||
                                                                (
                                                                  al_equal(hn, "export") ||
                                                                  (
                                                                    al_equal(hn, "extern-c") ||
                                                                    (
                                                                      al_equal(hn, "export-c") ||
                                                                      (
                                                                        al_equal(hn, "ffi-callback") ||
                                                                        (
                                                                          al_equal(hn, "c-fn") ||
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
              )
            )
          )
        )
      )
    )
  );
}

/** Check whether a node is a colon-prefixed keyword symbol (e.g., `:field`). */
export function xafIsKwSymP(nd: unknown): unknown {
  return (
    al_truthy(xafIsSymNode(nd))
      ? (() => {
        const s = al_at(nd, 2n);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 58n)));
      })()
      : null
  );
}

/** Detect keyword arguments in a call so keyword-macro invocations are never threaded. */
export function xafHasKwArgP(items: readonly (readonly unknown[])[]): boolean {
  return xafAnyP(items, ((it) => {
    return xafIsKwSymP(xafItemNode(it));
  }));
}

/** Test whether `name` is registered in `bound`'s macro set without allocating a prefixed lookup key. */
// local
function xafHasMacP(name: string, bound: ReadonlyMap<unknown, unknown>): boolean {
  const ms = bound.get("__xaf_mac_set__");
  return (al_bool((!(ms === null))) && al_bool(ms.has(name)));
}

/** Record one macro name into `bound`'s `"__xaf_mac_set__"` sub-map. */
// local
function xafPutMac(bmap: ReadonlyMap<unknown, unknown>, name: string): ReadonlyMap<unknown, unknown> {
  const ms = bmap.get("__xaf_mac_set__");
  return mapPut(bmap, "__xaf_mac_set__", mapPut(((ms === null) ? new Map() : ms), name, true));
}

/** Record one local top-level def name into `bound`'s `"__xaf_ldef_set__"` sub-map. */
// local
function xafPutLdef(bmap: ReadonlyMap<unknown, unknown>, name: string): ReadonlyMap<unknown, unknown> {
  const ls = bmap.get("__xaf_ldef_set__");
  return mapPut(bmap, "__xaf_ldef_set__", mapPut(((ls === null) ? new Map() : ls), name, true));
}

/** Identify calls to user-defined, compiler-internal, or opaque imported macros to block unsafe rewrites. */
export function xafIsUserMacP(hn: unknown, bound: unknown): unknown {
  return (
    (!(hn === null))
      ? (
        ((al_len(hn) > 2n) &&
          (al_at(hn, 0n) === 120n) &&
          (al_equal(hn, "xa-asm") ||
            al_equal(hn, "xa-emit") ||
            al_equal(hn, "xa-cmod-upd") ||
            al_equal(hn, "xa-fnctx-upd")))
          ? true
          : al_or(
            xafHasMacP(hn, bound),
            () => (
              bound.has("__xaf_ext_imp__")
                ? (
                  al_truthy((() => {
                    const ls = bound.get("__xaf_ldef_set__");
                    return (al_bool((ls === null)) || al_bool((!ls.has(hn))));
                  })())
                    ? (al_bool((!al_truthy(xafThreadBadHeadP(hn)))) && al_bool((!al_truthy(xafIsCoreFnP(hn)))))
                    : null
                )
                : null
            )
          )
      )
      : null
  );
}

/** Whitelist built-in core functions known not to be macros even when opaque imports are present. */
export function xafIsCoreFnP(hn: unknown): unknown {
  return (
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
                        al_equal(hn, "fx+") ||
                        (
                          al_equal(hn, "fx-") ||
                          (
                            al_equal(hn, "fx*") ||
                            (
                              al_equal(hn, "fx/") ||
                              (
                                al_equal(hn, "fxmod") ||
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
                                            al_equal(hn, "cons") ||
                                            (
                                              al_equal(hn, "car") ||
                                              (
                                                al_equal(hn, "cdr") ||
                                                (
                                                  al_equal(hn, "cadr") ||
                                                  (
                                                    al_equal(hn, "cddr") ||
                                                    (
                                                      al_equal(hn, "list") ||
                                                      (
                                                        al_equal(hn, "null") ||
                                                        (
                                                          al_equal(hn, "not") ||
                                                          (
                                                            al_equal(hn, "eq") ||
                                                            (
                                                              al_equal(hn, "equal") ||
                                                              (
                                                                al_equal(hn, "pairp") ||
                                                                (
                                                                  al_equal(hn, "symbolp") ||
                                                                  (
                                                                    al_equal(hn, "stringp") ||
                                                                    (
                                                                      al_equal(hn, "numberp") ||
                                                                      (
                                                                        al_equal(hn, "append") ||
                                                                        (
                                                                          al_equal(hn, "reverse") ||
                                                                          (
                                                                            al_equal(hn, "nth") ||
                                                                            (
                                                                              al_equal(hn, "len") ||
                                                                              (
                                                                                al_equal(hn, "at") ||
                                                                                (
                                                                                  al_equal(hn, "put") ||
                                                                                  (
                                                                                    al_equal(hn, "get") ||
                                                                                    (
                                                                                      al_equal(hn, "has") ||
                                                                                      (
                                                                                        al_equal(hn, "del") ||
                                                                                        (
                                                                                          al_equal(hn, "cat") ||
                                                                                          (
                                                                                            al_equal(hn, "sub") ||
                                                                                            (
                                                                                              al_equal(hn, "str") ||
                                                                                              (
                                                                                                al_equal(hn, "sym") ||
                                                                                                (
                                                                                                  al_equal(hn, "int") ||
                                                                                                  (
                                                                                                    al_equal(hn, "vec") ||
                                                                                                    (
                                                                                                      al_equal(hn, "map-get-or") ||
                                                                                                      (
                                                                                                        al_equal(hn, "get-or") ||
                                                                                                        (
                                                                                                          al_equal(hn, "vec-get-or") ||
                                                                                                          (
                                                                                                            al_equal(hn, "pvec-get-or") ||
                                                                                                            (
                                                                                                              al_equal(hn, "list-head-or") ||
                                                                                                              (al_equal(hn, "try-parse-lisp") || (al_equal(hn, "print") || al_equal(hn, "error")))
                                                                                                            )
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Register macro names (bare or module-prefixed) into the lexical bound/macro tracking map. */
export function xafAddMacNames(pfx: unknown, mns: unknown, acc: unknown): unknown {
  if ((mns === null)) {
    return acc;
  } else {
    return xafAddMacNames(pfx, tail(mns), xafPutMac(acc, ((pfx === null) ? head(mns) : (pfx + "/" + head(mns)))));
  }
}

/** Gather `defmacro` names declared directly inside a `(module ...)` body. */
export function xafCollectModMacs(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "defmacro") && pairp(tail(xs)))) {
        const mn = xafSymLow(xafItemNode(head(tail(xs))));
        return xafCollectModMacs(tail(items), ((mn === null) ? acc : cons(mn, acc)));
      } else {
        return xafCollectModMacs(tail(items), acc);
      }
    } else {
      return xafCollectModMacs(tail(items), acc);
    }
  }
}

/** Collect exported symbol names listed inside an `(export ...)` clause. */
export function xafCollectExportSyms(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const s = xafSymLow(xafItemNode(head(items)));
    return xafCollectExportSyms(tail(items), ((s === null) ? acc : cons(s, acc)));
  }
}

/** Aggregate all symbols exported by a `(module ...)` body for import resolution. */
export function xafCollectModExports(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if (al_equal(hn, "export")) {
        return xafCollectModExports(tail(items), xafCollectExportSyms(tail(xs), acc));
      } else {
        return xafCollectModExports(tail(items), acc);
      }
    } else {
      return xafCollectModExports(tail(items), acc);
    }
  }
}

/** First-pass scope scan indexing top-level macros, local defs, and in-file module definitions. */
export function xafCollectTopPass1(items: unknown, bmap: unknown, mmods: unknown, mexports: unknown): unknown {
  if ((items === null)) {
    return [bmap, mmods, mexports];
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "defmacro") && pairp(tail(xs)))) {
        const mn = xafSymLow(xafItemNode(head(tail(xs))));
        return xafCollectTopPass1(tail(items), ((mn === null) ? bmap : xafPutMac(bmap, mn)), mmods, mexports);
      } else if ((al_truthy(xafDefunHeadP(hn)) && pairp(tail(xs)))) {
        const fn = xafTypeHdrName(xafItemNode(head(tail(xs))));
        return xafCollectTopPass1(tail(items), ((fn === null) ? bmap : xafPutLdef(bmap, fn)), mmods, mexports);
      } else if ((al_equal(hn, "module") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((modn === null)) {
          return xafCollectTopPass1(tail(items), bmap, mmods, mexports);
        } else {
          const mmacs = xafCollectModMacs(tail(tail(xs)), null);
          const mexps = xafCollectModExports(tail(tail(xs)), null);
          const b2 = xafAddMacNames(modn, mmacs, bmap);
          return xafCollectTopPass1(tail(items), b2, mapPut(mmods, modn, mmacs), mapPut(mexports, modn, mexps));
        }
      } else {
        return xafCollectTopPass1(tail(items), bmap, mmods, mexports);
      }
    } else {
      return xafCollectTopPass1(tail(items), bmap, mmods, mexports);
    }
  }
}

/** Second-pass scan resolving `(import ...)` forms to propagate module macro visibility and external-import flags. */
export function xafCollectImportsPass2(items: unknown, mmods: unknown, bmap: unknown): unknown {
  if ((items === null)) {
    return bmap;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "import") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((modn === null)) {
          return xafCollectImportsPass2(tail(items), mmods, bmap);
        } else if ((!mmods.has(modn))) {
          return xafCollectImportsPass2(tail(items), mmods, mapPut(bmap, "__xaf_ext_imp__", true));
        } else {
          const mmacs = al_map_get_or(mmods, modn, null);
          const rest = tail(tail(xs));
          const r0 = al_list_head_or(rest, null);
          const kw = ((r0 === null) ? null : xafSymLow(xafItemNode(r0)));
          const b2 = ((al_equal(kw, ":as") && pairp(tail(rest))) ? (() => {
            const al = xafSymLow(xafItemNode(head(tail(rest))));
            if ((al === null)) {
              return bmap;
            } else {
              return xafAddMacNames(al, mmacs, bmap);
            }
          })() : xafAddMacNames(null, mmacs, bmap));
          return xafCollectImportsPass2(tail(items), mmods, b2);
        }
      } else if ((al_equal(hn, "module") && pairp(tail(xs)) && pairp(tail(tail(xs))))) {
        return xafCollectImportsPass2(tail(items), mmods, xafCollectImportsPass2(tail(tail(xs)), mmods, bmap));
      } else {
        return xafCollectImportsPass2(tail(items), mmods, bmap);
      }
    } else {
      return xafCollectImportsPass2(tail(items), mmods, bmap);
    }
  }
}

/** Collect direct `(type ...)` alias definitions and nominal `struct`/`data` declarations in one scope. */
export function xafCollectScopeTypes(items: unknown, owner: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "type") && (xafListLen(xs) === 3n))) {
        const hdrNd = xafItemNode(head(tail(xs)));
        const tname = xafTypeHdrName(hdrNd);
        return xafCollectScopeTypes(tail(items), owner, (
          (tname === null)
            ? acc
            : mapPut(acc, tname, [xafTypeHdrTparams(hdrNd), xafItemNode(nth(2n, xs)), owner, tname])
        ));
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data")) &&
        pairp(tail(xs)))) {
        const sname = xafTypeHdrName(xafItemNode(head(tail(xs))));
        return xafCollectScopeTypes(tail(items), owner, (((sname === null) || acc.has(sname)) ? acc : mapPut(acc, sname, sym("nominal"))));
      } else {
        return xafCollectScopeTypes(tail(items), owner, acc);
      }
    } else {
      return xafCollectScopeTypes(tail(items), owner, acc);
    }
  }
}

/** Collect raw local type and struct/data tables for every top-level `(module ...)` body in the file. */
export function xafCollectModRawTypes(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "module") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((modn === null)) {
          return xafCollectModRawTypes(tail(items), acc);
        } else {
          const mt = xafCollectScopeTypes(tail(tail(xs)), modn, new Map());
          return xafCollectModRawTypes(tail(items), ((al_len(mt) > 0n) ? mapPut(acc, modn, mt) : acc));
        }
      } else {
        return xafCollectModRawTypes(tail(items), acc);
      }
    } else {
      return xafCollectModRawTypes(tail(items), acc);
    }
  }
}

/** Overlay all key-value entries from one scope map onto another. */
export function xafMergeMapKeys(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    const k = head(ks);
    return xafMergeMapKeys(tail(ks), src, mapPut(dst, k, src.get(k)));
  }
}

/** Bind exported module type aliases and nominal types into an importing scope map respecting `:as` and `:only`. */
export function xafBindImpTypesLoop(exps: unknown, mt: unknown, pfx: unknown, alias: unknown, onlymap: unknown, hasOnly: unknown, tmap: unknown): unknown {
  if ((exps === null)) {
    return tmap;
  } else {
    const tn = head(exps);
    if ((!mt.has(tn))) {
      return xafBindImpTypesLoop(tail(exps), mt, pfx, alias, onlymap, hasOnly, tmap);
    } else {
      const ent = mt.get(tn);
      const inOnly = (al_bool((!al_truthy(hasOnly))) || al_bool(onlymap.has(tn)));
      const t1 = (((alias === null) || al_truthy(inOnly)) ? mapPut(tmap, (pfx + "/" + tn), ent) : tmap);
      const t2 = (((alias === null) && al_truthy(inOnly)) ? mapPut(t1, tn, ent) : t1);
      return xafBindImpTypesLoop(tail(exps), mt, pfx, alias, onlymap, hasOnly, t2);
    }
  }
}

/** Apply in-file `(import ...)` clauses in one scope to bring exported module type aliases into view. */
export function xafApplyTypeImports(items: unknown, rawMtypes: unknown, mexports: unknown, tmap: unknown): unknown {
  if ((items === null)) {
    return tmap;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "import") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if (((modn === null) || (!rawMtypes.has(modn)))) {
          return xafApplyTypeImports(tail(items), rawMtypes, mexports, tmap);
        } else {
          const [ok, alias, onlymap, onlykeys, hasOnly] = xafParseMacrosImpOpts(tail(tail(xs)), null, new Map(), null, null);
          if ((ok === null)) {
            return xafApplyTypeImports(tail(items), rawMtypes, mexports, tmap);
          } else {
            const pfx = ((alias === null) ? modn : alias);
            const exps = al_map_get_or(mexports, modn, null);
            const mt = rawMtypes.get(modn);
            return xafApplyTypeImports(tail(items), rawMtypes, mexports, xafBindImpTypesLoop(exps, mt, pfx, alias, onlymap, hasOnly, tmap));
          }
        }
      } else {
        return xafApplyTypeImports(tail(items), rawMtypes, mexports, tmap);
      }
    } else {
      return xafApplyTypeImports(tail(items), rawMtypes, mexports, tmap);
    }
  }
}

/** Build per-module effective type maps combining top-level types, module imports, and local overrides. */
export function xafBuildModTypeMaps(items: unknown, topRaw: unknown, rawMtypes: unknown, mexports: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "module") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((modn === null)) {
          return xafBuildModTypeMaps(tail(items), topRaw, rawMtypes, mexports, acc);
        } else {
          const mRaw = al_map_get_or(rawMtypes, modn, new Map());
          const mImp = xafApplyTypeImports(tail(tail(xs)), rawMtypes, mexports, topRaw);
          const mTmap = xafMergeMapKeys(mapKeys(mRaw), mRaw, mImp);
          return xafBuildModTypeMaps(tail(items), topRaw, rawMtypes, mexports, mapPut(acc, modn, mTmap));
        }
      } else {
        return xafBuildModTypeMaps(tail(items), topRaw, rawMtypes, mexports, acc);
      }
    } else {
      return xafBuildModTypeMaps(tail(items), topRaw, rawMtypes, mexports, acc);
    }
  }
}

/** Collect the `!`-prefixed effect-variable names of one parameterized header `(Name !e ...)`. */
export function xafCollectHdrEvars(pitems: unknown, acc: unknown): unknown {
  if ((pitems === null)) {
    return acc;
  } else {
    const pn = xafItemNode(head(pitems));
    if ((al_truthy(xafIsSymNode(pn)) &&
      al_truthy((() => {
        const s = al_at(pn, 2n);
        return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
      })()))) {
      return xafCollectHdrEvars(tail(pitems), mapPut(acc, al_at(pn, 2n), true));
    } else {
      return xafCollectHdrEvars(tail(pitems), acc);
    }
  }
}

/**
 * Scan a scope's `type`/`struct`/`data`/`def` headers (descending into inline modules) for declared
 * effect variables, so `!e` in a type argument is never mistaken for a unique `!Type` marker.
 */
export function xafCollectEvarsItems(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((!(al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n))))) {
      return xafCollectEvarsItems(tail(items), acc);
    } else {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "module") && pairp(tail(xs)))) {
        return xafCollectEvarsItems(tail(items), xafCollectEvarsItems(tail(tail(xs)), acc));
      } else if ((al_truthy(xafTraitImplHeadP(hn)) && pairp(tail(xs)))) {
        const [hdr, members] = xafSplitTraitImplHdr(hn, tail(xs));
        const h0 = xafItemNode(head(hdr));
        const acc1 = ((al_equal(hn, "trait") && al_eq(al_at(h0, 0n), sym("list")) && pairp(al_at(h0, 1n))) ? xafCollectHdrEvars(tail(al_at(h0, 1n)), acc) : ((al_equal(hn, "impl") &&
          pairp(tail(hdr)) &&
          al_eq(al_at(h0, 0n), sym("list")) &&
          pairp(al_at(h0, 1n))) ? xafCollectHdrEvars(al_at(h0, 1n), acc) : acc));
        return xafCollectEvarsItems(tail(items), xafCollectEvarsItems(members, acc1));
      } else if (((al_equal(hn, "type") ||
          al_equal(hn, "struct") ||
          al_equal(hn, "defstruct") ||
          al_equal(hn, "data") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(xs)))) {
        const hdr = xafItemNode(head(tail(xs)));
        return xafCollectEvarsItems(tail(items), (
          (al_eq(al_at(hdr, 0n), sym("list")) && pairp(al_at(hdr, 1n)))
            ? xafCollectHdrEvars(tail(al_at(hdr, 1n)), acc)
            : acc
        ));
      } else {
        return xafCollectEvarsItems(tail(items), acc);
      }
    }
  }
}

/** Attach top-level and per-module type-alias maps onto the scope map when any type declarations exist. */
export function xafAttachTypeMaps(items: unknown, mexports: unknown, bmap: unknown): unknown {
  const topRaw = xafCollectScopeTypes(items, "", new Map());
  const rawMtypes = xafCollectModRawTypes(items, new Map());
  if (((al_len(topRaw) === 0n) && (al_len(rawMtypes) === 0n))) {
    return bmap;
  } else {
    const topTmap = xafApplyTypeImports(items, rawMtypes, mexports, topRaw);
    const allTmaps = xafBuildModTypeMaps(items, topRaw, rawMtypes, mexports, mapPut(new Map(), "", topTmap));
    return mapPut(mapPut(bmap, "__xaf_types__", topTmap), "__xaf_mtypes__", allTmaps);
  }
}

/** Run both collection passes to build the macro/def/type-alias map alongside per-module macro and export tables. */
export function xafCollectMacrosWithMods(items: unknown, acc: unknown): unknown {
  const [b1, mmods, mexports] = xafCollectTopPass1(items, acc, new Map(), new Map());
  const b2 = xafCollectImportsPass2(items, mmods, b1);
  const evars = xafCollectEvarsItems(items, new Map());
  const b2e = ((al_len(evars) === 0n) ? b2 : mapPut(b2, "__xaf_evars__", evars));
  const b3 = xafAttachTypeMaps(items, mexports, b2e);
  return [b3, mmods, mexports];
}

/** Convenience wrapper returning the collected macro map and per-module macro table. */
export function xafCollectMacrosWithMmods(items: unknown, acc: unknown): unknown {
  const [b2, mmods, mexports] = xafCollectMacrosWithMods(items, acc);
  return [b2, mmods];
}

/** Convenience wrapper returning only the collected macro/def visibility map. */
export function xafCollectMacrosLoop(items: unknown, acc: unknown): unknown {
  const [b2, mmods, mexports] = xafCollectMacrosWithMods(items, acc);
  return b2;
}

/** Push the CST nodes of an item list onto an explicit traversal stack. */
export function xafPushItemNodes(items: unknown, stk: unknown): unknown {
  if ((items === null)) {
    return stk;
  } else {
    return xafPushItemNodes(tail(items), cons(xafItemNode(head(items)), stk));
  }
}

/** Push CST nodes paired with their current quasiquote nesting depth onto a traversal stack. */
export function xafPushItemNodesQq(items: unknown, qq: unknown, stk: unknown): unknown {
  if ((items === null)) {
    return stk;
  } else {
    return xafPushItemNodesQq(tail(items), qq, cons(cons(xafItemNode(head(items)), qq), stk));
  }
}

/** Expand a compound CST node onto the mention-search stack while updating quasiquote depth accurately. */
export function xafMentionsPushChildren(nd: unknown, qq: unknown, rem: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("quote"))) {
    const qstr = al_at(nd, 1n);
    const inner = xafItemNode(al_at(nd, 2n));
    if (al_equal(qstr, "'")) {
      if ((qq === 0n)) {
        return rem;
      } else {
        return cons(cons(inner, qq), rem);
      }
    } else if (al_equal(qstr, "`")) {
      return cons(cons(inner, al_wrap((qq + 1n))), rem);
    } else if ((al_equal(qstr, ",") || al_equal(qstr, ",@"))) {
      return cons(cons(inner, ((qq > 0n) ? al_wrap((qq - 1n)) : 0n)), rem);
    } else {
      return cons(cons(inner, qq), rem);
    }
  } else if (al_eq(k, sym("vec"))) {
    return xafPushItemNodesQq(al_at(nd, 1n), qq, rem);
  } else if (al_eq(k, sym("dot"))) {
    return cons(cons(xafItemNode(al_at(nd, 2n)), qq), xafPushItemNodesQq(al_at(nd, 1n), qq, rem));
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return rem;
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        if ((qq === 0n)) {
          return rem;
        } else {
          return xafPushItemNodesQq(tail(items), qq, rem);
        }
      } else if (al_equal(hn, "quasiquote")) {
        return xafPushItemNodesQq(tail(items), al_wrap((qq + 1n)), rem);
      } else if ((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"))) {
        return xafPushItemNodesQq(tail(items), ((qq > 0n) ? al_wrap((qq - 1n)) : 0n), rem);
      } else {
        return xafPushItemNodesQq(items, qq, rem);
      }
    }
  } else {
    return rem;
  }
}

/** Explicit-stack search checking whether a target symbol appears evaluated (qq=0) in a subtree. */
export function xafMentionsSymLoop(stk: unknown, target: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ent = head(stk);
    const nd = head(ent);
    const qq = tail(ent);
    const rem = tail(stk);
    if (al_eq(al_at(nd, 0n), sym("atom"))) {
      if (((qq === 0n) && al_truthy(xafIsSymNode(nd)) && al_equal(al_at(nd, 2n), target))) {
        return true;
      } else {
        return xafMentionsSymLoop(rem, target);
      }
    } else {
      return xafMentionsSymLoop(xafMentionsPushChildren(nd, qq, rem), target);
    }
  }
}

/** Determine if a CST subtree references a symbol in evaluated position (guarding against capture). */
export function xafMentionsSym(nd: unknown, target: unknown): unknown {
  return xafMentionsSymLoop([cons(nd, 0n)], target);
}

/** Explicit-stack search checking if any symbol from a map appears evaluated in a subtree. */
export function xafMentionsAnyLoop(stk: unknown, tmap: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ent = head(stk);
    const nd = head(ent);
    const qq = tail(ent);
    const rem = tail(stk);
    if (al_eq(al_at(nd, 0n), sym("atom"))) {
      if (((qq === 0n) && al_truthy(xafIsSymNode(nd)) && tmap.has(al_at(nd, 2n)))) {
        return true;
      } else {
        return xafMentionsAnyLoop(rem, tmap);
      }
    } else {
      return xafMentionsAnyLoop(xafMentionsPushChildren(nd, qq, rem), tmap);
    }
  }
}

/** Determine if a CST subtree references any symbol in a set (used for parallel-let safety). */
export function xafMentionsAny(nd: unknown, tmap: unknown): unknown {
  if ((al_len(tmap) === 0n)) {
    return null;
  } else {
    return xafMentionsAnyLoop([cons(nd, 0n)], tmap);
  }
}

/**
 * t if nd contains (at quasiquote depth 0, outside quotes) a call whose head is a user/opaque macro.
 * Such calls may expand to arbitrary symbols, so textual capture checks are unsound.
 */
export function xafHasUserMacCallLoop(stk: unknown, bound: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ent = head(stk);
    const nd = head(ent);
    const qq = tail(ent);
    const rem = tail(stk);
    const k = al_at(nd, 0n);
    if ((al_eq(k, sym("list")) && (qq === 0n))) {
      const items = al_at(nd, 1n);
      const hn = (pairp(items) ? xafSymLow(xafItemNode(head(items))) : null);
      if (al_equal(hn, "quote")) {
        return xafHasUserMacCallLoop(rem, bound);
      } else if (al_truthy(xafIsUserMacP(hn, bound))) {
        return true;
      } else {
        return xafHasUserMacCallLoop(xafMentionsPushChildren(nd, qq, rem), bound);
      }
    } else if ((al_eq(k, sym("quote")) ||
      al_eq(k, sym("vec")) ||
      al_eq(k, sym("dot")) ||
      al_eq(k, sym("list")))) {
      return xafHasUserMacCallLoop(xafMentionsPushChildren(nd, qq, rem), bound);
    } else {
      return xafHasUserMacCallLoop(rem, bound);
    }
  }
}

/** Check whether an expression contains an unquoted user/opaque macro call whose expansion could capture variables. */
export function xafHasUserMacCallP(nd: unknown, bound: unknown): unknown {
  return xafHasUserMacCallLoop([cons(nd, 0n)], bound);
}

/** Check whether any item in a list contains an unquoted user or opaque macro call. */
export function xafItemsHaveUserMacCallP(items: unknown, bound: unknown): unknown {
  if ((items === null)) {
    return null;
  } else if (al_truthy(xafHasUserMacCallP(xafItemNode(head(items)), bound))) {
    return true;
  } else {
    return xafItemsHaveUserMacCallP(tail(items), bound);
  }
}

/** t if nd contains (anywhere, including inside quotes) a compiler-internal __xa* /__xam* symbol. */
export function xafHasInternalSymLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const nd = head(stk);
    const rem = tail(stk);
    const k = al_at(nd, 0n);
    if (al_eq(k, sym("atom"))) {
      const low = al_at(nd, 2n);
      if ((al_truthy(xafIsSymNode(nd)) && (al_len(low) >= 4n) && al_truthy(stringEqAt(low, 0n, "__xa")))) {
        return true;
      } else {
        return xafHasInternalSymLoop(rem);
      }
    } else if (al_eq(k, sym("quote"))) {
      return xafHasInternalSymLoop(cons(xafItemNode(al_at(nd, 2n)), rem));
    } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
      return xafHasInternalSymLoop(xafPushItemNodes(al_at(nd, 1n), rem));
    } else if (al_eq(k, sym("dot"))) {
      return xafHasInternalSymLoop(cons(xafItemNode(al_at(nd, 2n)), xafPushItemNodes(al_at(nd, 1n), rem)));
    } else {
      return xafHasInternalSymLoop(rem);
    }
  }
}

/** Check whether any item in a list references compiler-internal `__xa*` symbols. */
export function xafItemsHaveInternalSymP(items: unknown): unknown {
  return xafHasInternalSymLoop(xafPushItemNodes(items, null));
}

/** Test whether any item in a list references a given symbol in evaluated position. */
export function xafItemsMentionSym(items: unknown, target: unknown): unknown {
  if ((items === null)) {
    return null;
  } else if (al_truthy(xafMentionsSym(xafItemNode(head(items)), target))) {
    return true;
  } else {
    return xafItemsMentionSym(tail(items), target);
  }
}

/** Check whether a node is an atom or simple quote that cannot have evaluation side effects. */
export function xafPureAtomP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return true;
  } else if (al_eq(k, sym("quote"))) {
    return al_equal(al_at(nd, 1n), "'");
  } else if ((al_eq(k, sym("list")) && al_equal(xafListHeadLow(nd), "quote"))) {
    return true;
  } else {
    return null;
  }
}

/** Verify that all intermediate arguments in a nested call are pure atoms so unwrapping preserves evaluation order. */
export function xafAllPureAtomsP(items: readonly (readonly unknown[])[]): boolean {
  return xafAllP(items, ((it) => {
    return xafPureAtomP(xafItemNode(it));
  }));
}

/** Recognize pure constant literals (nil, t, numbers, strings, quoted atoms) safe to deduplicate in guards. */
export function xafPureLiteralP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    const raw = al_at(nd, 1n);
    const low = al_at(nd, 2n);
    return (
      al_equal(low, "nil")
        ? true
        : (
          al_equal(low, "t")
            ? true
            : (((al_len(raw) > 0n) && (al_at(raw, 0n) === 34n)) ? true : xafAtomIsNumP(raw))
        )
    );
  } else if (al_eq(k, sym("quote"))) {
    return (al_equal(al_at(nd, 1n), "'") && al_eq(al_at(xafItemNode(al_at(nd, 2n)), 0n), sym("atom")));
  } else if ((al_eq(k, sym("list")) &&
    al_equal(xafListHeadLow(nd), "quote") &&
    (xafListLen(al_at(nd, 1n)) === 2n))) {
    return al_eq(al_at(xafItemNode(head(tail(al_at(nd, 1n)))), 0n), sym("atom"));
  } else {
    return null;
  }
}

/** Recursively compare two item lists for structural AST equality ignoring comments and spans. */
export function xafNodeStructEqList(xs: unknown, ys: unknown): unknown {
  if (((xs === null) && (ys === null))) {
    return true;
  } else if (((xs === null) || (ys === null))) {
    return null;
  } else if (al_truthy(xafNodeStructEq(xafItemNode(head(xs)), xafItemNode(head(ys))))) {
    return xafNodeStructEqList(tail(xs), tail(ys));
  } else {
    return null;
  }
}

/** Compare two CST nodes for canonical structural equality (using lowercased symbol keys and atom-kind parity). */
export function xafNodeStructEq(a: unknown, b: unknown): unknown {
  const ka = al_at(a, 0n);
  const kb = al_at(b, 0n);
  if ((!(al_eq(ka, kb)))) {
    return null;
  } else if (al_eq(ka, sym("atom"))) {
    return (al_eq(xafIsSymNode(a), xafIsSymNode(b)) && al_equal(al_at(a, 2n), al_at(b, 2n)));
  } else if (al_eq(ka, sym("quote"))) {
    return (
      al_equal(al_at(a, 1n), al_at(b, 1n))
        ? xafNodeStructEq(xafItemNode(al_at(a, 2n)), xafItemNode(al_at(b, 2n)))
        : null
    );
  } else if ((al_eq(ka, sym("list")) || al_eq(ka, sym("vec")))) {
    return xafNodeStructEqList(al_at(a, 1n), al_at(b, 1n));
  } else if (al_eq(ka, sym("dot"))) {
    return (
      al_truthy(xafNodeStructEqList(al_at(a, 1n), al_at(b, 1n)))
        ? xafNodeStructEq(xafItemNode(al_at(a, 2n)), xafItemNode(al_at(b, 2n)))
        : null
    );
  } else {
    return null;
  }
}

/** Extract the bound variable name from either a plain `x` or typed `(x Type)` binding LHS. */
export function xafBndLhsSym(bndNd: unknown): unknown {
  if ((al_eq(al_at(bndNd, 0n), sym("list")) && (xafListLen(al_at(bndNd, 1n)) === 2n))) {
    const lhs = xafItemNode(head(al_at(bndNd, 1n)));
    if (al_truthy(xafIsSymNode(lhs))) {
      return al_at(lhs, 2n);
    } else if ((al_eq(al_at(lhs, 0n), sym("list")) &&
      pairp(al_at(lhs, 1n)) &&
      al_truthy(xafIsSymNode(xafItemNode(head(al_at(lhs, 1n))))))) {
      return al_at(xafItemNode(head(al_at(lhs, 1n))), 2n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extract the bound variable name only when the binding LHS is an untyped plain symbol. */
export function xafBndPlainSym(bndNd: unknown): unknown {
  if ((al_eq(al_at(bndNd, 0n), sym("list")) && (xafListLen(al_at(bndNd, 1n)) === 2n))) {
    const lhs = xafItemNode(head(al_at(bndNd, 1n)));
    if (al_truthy(xafIsSymNode(lhs))) {
      return al_at(lhs, 2n);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Return the RHS expression item of a two-element `(lhs rhs)` let-binding node. */
export function xafBndRhsItem(bndNd: unknown): unknown {
  return head(tail(al_at(bndNd, 1n)));
}

/** Verify that a let-binding node is a well-formed 2-element list with a recognizable LHS symbol. */
export function xafBndValidP(bndNd: unknown): unknown {
  return (
    al_eq(al_at(bndNd, 0n), sym("list")) &&
    (al_bool((xafListLen(al_at(bndNd, 1n)) === 2n)) && al_bool((!(xafBndLhsSym(bndNd) === null))))
  );
}

/** Ensure every binding in a let/let* header is well-formed before attempting flattening. */
export function xafAllBndsValidP(bitems: readonly (readonly unknown[])[]): boolean {
  return xafAllP(bitems, ((it) => {
    return xafBndValidP(xafItemNode(it));
  }));
}

/** Walk parallel `let` bindings checking that no RHS mentions an earlier binder in the same header. */
export function xafParLetSeqSafeLoop(bitems: unknown, seen: unknown, bound: unknown): unknown {
  if ((bitems === null)) {
    return true;
  } else {
    const bnd = xafItemNode(head(bitems));
    const nm = xafBndLhsSym(bnd);
    const rhs = xafItemNode(xafBndRhsItem(bnd));
    if ((al_truthy(xafMentionsAny(rhs, seen)) ||
      ((al_len(seen) > 0n) && al_truthy(xafHasUserMacCallP(rhs, bound))))) {
      return null;
    } else {
      return xafParLetSeqSafeLoop(tail(bitems), ((nm === null) ? seen : mapPut(seen, nm, true)), bound);
    }
  }
}

/** Decide whether a parallel `let` can be safely converted to sequential `let*` without changing scoping. */
export function xafParLetSeqSafeP(bitems: unknown, bound: unknown): unknown {
  if (((bitems === null) || (tail(bitems) === null))) {
    return true;
  } else {
    return xafParLetSeqSafeLoop(bitems, new Map(), bound);
  }
}

/** Distinguish effect capability markers (`!io`, `!fs`, `!ffi`, etc.) from linear/unique `!Type` annotations. */
export function xafCapSymP(s: unknown): unknown {
  return (
    al_equal(s, "!io") ||
    (
      al_equal(s, "!fs") ||
      (
        al_equal(s, "!fs-ro") ||
        (
          al_equal(s, "!fs-rw") ||
          (
            al_equal(s, "!net") ||
            (
              al_equal(s, "!exec") ||
              (
                al_equal(s, "!actors") ||
                (
                  al_equal(s, "!jit") ||
                  (al_equal(s, "!try") || (al_equal(s, "!dyn") || (al_equal(s, "!ffi") || al_equal(s, "!pure"))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Recognize built-in Alien type names and keywords so unresolved external types can be distinguished. */
export function xafIsBuiltinTypeNameP(s: unknown): unknown {
  return (
    al_equal(s, "any") ||
    (
      al_equal(s, "t") ||
      (
        al_equal(s, "nil") ||
        (
          al_equal(s, "_") ||
          (
            al_equal(s, "i64") ||
            (
              al_equal(s, "int") ||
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
                                        al_equal(s, "bytes") ||
                                        (
                                          al_equal(s, "chan") ||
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
                                                                    al_equal(s, "?") ||
                                                                    (
                                                                      al_equal(s, "or") ||
                                                                      (
                                                                        al_equal(s, "tuple") ||
                                                                        (
                                                                          al_equal(s, "future") ||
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

/** Test whether a symbol string is a non-capability linear/unique `!Type` marker. */
export function xafBangTypeSymP(s: unknown): unknown {
  return (
    al_bool((al_len(s) > 1n)) &&
    (al_bool((al_at(s, 0n) === 33n)) && al_bool((!al_truthy(xafCapSymP(s)))))
  );
}

/** Push type-argument CST nodes onto the uniqueness-resolution worklist under the caller's scope. */
export function xafPushTypeItems(items: unknown, tmap: unknown, tps: unknown, topP: unknown, stk: unknown): unknown {
  if ((items === null)) {
    return stk;
  } else {
    return xafPushTypeItems(tail(items), tmap, tps, topP, cons([xafItemNode(head(items)), tmap, tps, topP], stk));
  }
}

/** Return true when a parameterized type alias body can expose a type argument at top-level position. */
export function xafTypeAliasArgTopP(ebody: unknown, etps: unknown, ntmap: unknown): unknown {
  if (al_truthy(xafIsSymNode(ebody))) {
    return al_bool(etps.has(al_at(ebody, 2n)));
  } else if ((al_eq(al_at(ebody, 0n), sym("list")) && pairp(al_at(ebody, 1n)))) {
    const hd = xafItemNode(head(al_at(ebody, 1n)));
    if ((!al_truthy(xafIsSymNode(hd)))) {
      return null;
    } else {
      const hs = al_at(hd, 2n);
      return (
        al_equal(hs, "or") ||
        (
          al_bool((!al_truthy(xafIsBuiltinTypeNameP(hs)))) &&
          al_bool((!((!(ntmap === null)) && al_eq(ntmap.get(hs), sym("nominal")))))
        )
      );
    }
  } else {
    return null;
  }
}

/**
 * True when a `!`-prefixed type argument names an effect variable declared by a header in this file
 * (`(struct (Router !e) ...)`) rather than a linear/unique `!Type` ownership marker.
 */
export function xafEvarSymP(s: unknown, evars: unknown): boolean {
  return (al_bool((!(evars === null))) && al_bool(evars.has(s)));
}

/**
 * Search a type annotation AST (resolving local and module-scoped `(type ...)` aliases safely
 * with cycle/DAG memoization) for any linear/unique `!Type` ownership marker.
 */
export function xafNodeHasBangTypeLoop(stk: unknown, allTmaps: unknown, hasExtImp: unknown, evars: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    const nd = al_at(fr, 0n);
    const tmap = al_at(fr, 1n);
    const tps = al_at(fr, 2n);
    const topP = al_at(fr, 3n);
    const k = al_at(nd, 0n);
    if (al_truthy(xafIsSymNode(nd))) {
      const s = al_at(nd, 2n);
      if (al_truthy(xafBangTypeSymP(s))) {
        if (al_truthy(xafEvarSymP(s, evars))) {
          return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
        } else {
          return true;
        }
      } else if (((!(tps === null)) && tps.has(s))) {
        return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
      } else if (((!(tmap === null)) && tmap.has(s))) {
        const ent = tmap.get(s);
        if ((al_eq(ent, sym("nominal")) || (al_len(al_at(ent, 0n)) > 0n))) {
          return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
        } else {
          const eowner = al_at(ent, 2n);
          const ckey = (al_str(al_len(eowner)) + ":" + eowner + ":" + al_at(ent, 3n));
          if (seen.has(ckey)) {
            return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
          } else {
            const ntmap = ((allTmaps === null) ? tmap : al_map_get_or(allTmaps, eowner, tmap));
            return xafNodeHasBangTypeLoop(cons([al_at(ent, 1n), ntmap, al_at(ent, 0n), topP], rem), allTmaps, hasExtImp, evars, mapPut(seen, ckey, true));
          }
        }
      } else if ((al_truthy(topP) && al_truthy(hasExtImp) && (!al_truthy(xafIsBuiltinTypeNameP(s))))) {
        return true;
      } else {
        return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
      }
    } else if (al_eq(k, sym("list"))) {
      const items = al_at(nd, 1n);
      if ((items === null)) {
        return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
      } else {
        const hdNd = xafItemNode(head(items));
        const args = tail(items);
        if ((!al_truthy(xafIsSymNode(hdNd)))) {
          return xafNodeHasBangTypeLoop(xafPushTypeItems(items, tmap, tps, null, rem), allTmaps, hasExtImp, evars, seen);
        } else {
          const hs = al_at(hdNd, 2n);
          if (al_truthy(xafBangTypeSymP(hs))) {
            return true;
          } else if ((al_equal(hs, "struct") || al_equal(hs, "fn") || al_equal(hs, "function"))) {
            return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
          } else if (((!((!(tps === null)) && tps.has(hs))) && (!(tmap === null)) && tmap.has(hs))) {
            const ent = tmap.get(hs);
            if (al_eq(ent, sym("nominal"))) {
              return xafNodeHasBangTypeLoop(xafPushTypeItems(args, tmap, tps, null, rem), allTmaps, hasExtImp, evars, seen);
            } else {
              const etps = al_at(ent, 0n);
              const ebody = al_at(ent, 1n);
              const eowner = al_at(ent, 2n);
              const ntmap = ((allTmaps === null) ? tmap : al_map_get_or(allTmaps, eowner, tmap));
              const argTop = (al_truthy(topP) ? xafTypeAliasArgTopP(ebody, etps, ntmap) : null);
              const rem1 = xafPushTypeItems(args, tmap, tps, argTop, rem);
              const ckey = (al_str(al_len(eowner)) + ":" + eowner + ":" + al_at(ent, 3n));
              if (seen.has(ckey)) {
                return xafNodeHasBangTypeLoop(rem1, allTmaps, hasExtImp, evars, seen);
              } else {
                return xafNodeHasBangTypeLoop(cons([ebody, ntmap, etps, topP], rem1), allTmaps, hasExtImp, evars, mapPut(seen, ckey, true));
              }
            }
          } else if ((al_truthy(topP) &&
            al_truthy(hasExtImp) &&
            (!((!(tps === null)) && tps.has(hs))) &&
            (!al_truthy(xafIsBuiltinTypeNameP(hs))))) {
            return true;
          } else {
            return xafNodeHasBangTypeLoop(xafPushTypeItems(args, tmap, tps, (al_equal(hs, "or") ? topP : null), rem), allTmaps, hasExtImp, evars, seen);
          }
        }
      }
    } else {
      return xafNodeHasBangTypeLoop(rem, allTmaps, hasExtImp, evars, seen);
    }
  }
}

/** Walk the CST list spines to find uniqueness annotations or imports without a work cell per token. */
// local
function xafItemsHaveUqOrImpLoop(items: readonly (readonly unknown[])[], stack: readonly (readonly (readonly unknown[])[])[]): boolean {
  if ((items === null)) {
    return (pairp(stack) ? xafItemsHaveUqOrImpLoop(head(stack), tail(stack)) : null);
  } else {
    const nd = xafItemNode(head(items));
    const rest = tail(items);
    const kind = al_at(nd, 0n);
    if (al_eq(kind, sym("list"))) {
      const children = al_at(nd, 1n);
      if ((children === null)) {
        return xafItemsHaveUqOrImpLoop(rest, stack);
      } else if (al_equal(xafSymLow(xafItemNode(head(children))), "import")) {
        return true;
      } else {
        return xafItemsHaveUqOrImpLoop(children, ((rest === null) ? stack : cons(rest, stack)));
      }
    } else if ((al_eq(kind, sym("atom")) &&
      al_truthy(al_at(nd, 6n)) &&
      al_truthy((() => {
        const name = al_at(nd, 2n);
        return (
          al_bool((al_len(name) > 1n)) &&
          (al_bool((al_at(name, 0n) === 33n)) && al_bool((!al_truthy(xafCapSymP(name)))))
        );
      })()))) {
      return true;
    } else {
      return xafItemsHaveUqOrImpLoop(rest, stack);
    }
  }
}

/** Check whether a typed binding or parameter carries (directly or via `(type ...)` aliases) a unique `!Type` annotation. */
export function xafLhsIsUniqP(lhsNd: unknown, bmap: unknown): unknown {
  return (
    al_eq(al_at(lhsNd, 0n), sym("list"))
      ? (
        pairp(al_at(lhsNd, 1n))
          ? (
            pairp(tail(al_at(lhsNd, 1n)))
              ? (() => {
                const tmap = ((bmap === null) ? null : bmap.get("__xaf_types__"));
                const allTmaps = ((bmap === null) ? null : bmap.get("__xaf_mtypes__"));
                const fnTps = ((bmap === null) ? null : bmap.get("__xaf_fn_tparams__"));
                const evars = ((bmap === null) ? null : bmap.get("__xaf_evars__"));
                const hasExt = (al_bool((!(bmap === null))) && al_bool(bmap.has("__xaf_ext_imp__")));
                return xafNodeHasBangTypeLoop([[xafItemNode(head(tail(al_at(lhsNd, 1n)))), tmap, fnTps, true]], allTmaps, hasExt, evars, new Map());
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Record function/lambda/bind parameter names (tagging unique `!Type` params and skipping `&rest`) in the lexical scope map. */
export function xafBindParamsMap(pitems: unknown, bmap: unknown): unknown {
  if ((pitems === null)) {
    return bmap;
  } else {
    const pn = xafItemNode(head(pitems));
    if (al_truthy(xafIsSymNode(pn))) {
      const s = al_at(pn, 2n);
      return xafBindParamsMap(tail(pitems), (al_equal(s, "&rest") ? bmap : mapPut(bmap, s, true)));
    } else if ((al_eq(al_at(pn, 0n), sym("list")) &&
      pairp(al_at(pn, 1n)) &&
      al_truthy(xafIsSymNode(xafItemNode(head(al_at(pn, 1n))))))) {
      const nm = al_at(xafItemNode(head(al_at(pn, 1n))), 2n);
      if (al_equal(nm, "&rest")) {
        return xafBindParamsMap(tail(pitems), bmap);
      } else {
        const tag = (al_truthy(xafLhsIsUniqP(pn, bmap)) ? sym("uniq") : true);
        return xafBindParamsMap(tail(pitems), mapPut(bmap, nm, tag));
      }
    } else {
      return xafBindParamsMap(tail(pitems), bmap);
    }
  }
}

/** Record let-binding LHS names (tagging unique `!Type` bindings) in the lexical scope map. */
export function xafBindLetBndsMap(bitems: unknown, bmap: unknown): unknown {
  if ((bitems === null)) {
    return bmap;
  } else {
    const bnd = xafItemNode(head(bitems));
    const nm = xafBndLhsSym(bnd);
    if ((nm === null)) {
      return xafBindLetBndsMap(tail(bitems), bmap);
    } else {
      const lhsNd = xafItemNode(head(al_at(bnd, 1n)));
      const tag = (al_truthy(xafLhsIsUniqP(lhsNd, bmap)) ? sym("uniq") : true);
      return xafBindLetBndsMap(tail(bitems), mapPut(bmap, nm, tag));
    }
  }
}

/** Record let-binding LHS names as shadowed in the lexical scope map. */
export function xafBindBndsMap(bitems: unknown, bmap: unknown): unknown {
  if ((bitems === null)) {
    return bmap;
  } else {
    const nm = xafBndLhsSym(xafItemNode(head(bitems)));
    return xafBindBndsMap(tail(bitems), ((nm === null) ? bmap : mapPut(bmap, nm, true)));
  }
}

/** Filter blank-line entries out of trivia lists, retaining only actual comment entries. */
export function xafStripBlankTriv(triv: unknown, acc: unknown): unknown {
  if ((triv === null)) {
    return reverse(acc);
  } else if (al_eq(head(head(triv)), sym("cmt"))) {
    return xafStripBlankTriv(tail(triv), cons(head(triv), acc));
  } else {
    return xafStripBlankTriv(tail(triv), acc);
  }
}

/** Attach relocated comments to the front of a CST item's leading trivia so comments survive rewrites. */
export function xafPrependTrivToItem(extra: unknown, it: unknown): unknown {
  if ((extra === null)) {
    return it;
  } else {
    return xafMkItem(xafAppend(extra, xafItemTriv(it)), xafItemNode(it), xafItemEol(it));
  }
}

/** Collect both leading and EOL comments from an absorbed wrapper item for lossless relocation. */
export function xafItemExtraCmts(it: unknown): unknown {
  const lead = xafStripBlankTriv(xafItemTriv(it), null);
  const eol = xafItemEol(it);
  if ((al_len(eol) > 0n)) {
    return xafAppend(lead, [cons(sym("cmt"), eol)]);
  } else {
    return lead;
  }
}

/** Create a synthetic symbol CST item with no trivia for newly synthesized form heads. */
export function xafMkSymItem(name: unknown): unknown {
  return xafMkItem(null, [sym("atom"), name, stringDowncase(name), -1n, -1n, -1n, true], "");
}

/** Create a synthetic list CST node (start=-1) that will be formatted by the emitter. */
export function xafMkListNode(items: unknown, trail: unknown): unknown {
  return [sym("list"), items, trail, -1n, -1n, -1n];
}

/** Split a non-empty list into its leading prefix elements and its final element. */
export function xafSplitLastLoop<A>(xs: readonly A[], acc: readonly A[]): unknown {
  if ((tail(xs) === null)) {
    return [reverse(acc), head(xs)];
  } else {
    return xafSplitLastLoop(tail(xs), cons(head(xs), acc));
  }
}

/** Check whether a CST item carries any leading or end-of-line comments. */
export function xafItemHasCmtsP(it: readonly unknown[]): boolean {
  return (
    al_bool((!(xafStripBlankTriv(xafItemTriv(it), null) === null))) ||
    al_bool((al_len(xafItemEol(it)) > 0n))
  );
}

/** Check whether any item in a list carries comments that would be lost or reordered by a rewrite. */
export function xafItemsHaveCmtsP(items: readonly (readonly unknown[])[]): boolean {
  return xafAnyP(items, xafItemHasCmtsP);
}

/**
 * Match call (fn a1 ... ak target) or nested pure-arg (fn1 a... (fn2 b... target))
 * where target does not occur in intermediate args and comments will not be dropped/reordered.
 * Returns (values t step-pairs-list) in execution order, or (values nil nil).
 */
export function xafMatchThreadStep(nd: unknown, target: unknown, allowUnwrap: unknown, bound: unknown): unknown {
  if (((!(al_eq(al_at(nd, 0n), sym("list")))) || (!(xafStripBlankTriv(al_at(nd, 2n), null) === null)))) {
    return [null, null];
  } else {
    const items = al_at(nd, 1n);
    if (((items === null) || (tail(items) === null))) {
      return [null, null];
    } else {
      const hdIt = head(items);
      const hdNd = xafItemNode(hdIt);
      const hn = xafSymLow(hdNd);
      if (((hn === null) ||
        al_equal(hn, target) ||
        al_truthy(xafThreadBadHeadP(hn)) ||
        al_truthy(xafIsUserMacP(hn, bound)) ||
        al_truthy(xafHasKwArgP(tail(items))) ||
        al_truthy(xafItemHasCmtsP(hdIt)))) {
        return [null, null];
      } else {
        const [mid, lastIt] = xafSplitLastLoop(tail(items), null);
        const lastNd = xafItemNode(lastIt);
        if ((al_truthy(xafItemsMentionSym(mid, target)) || al_truthy(xafItemHasCmtsP(lastIt)))) {
          return [null, null];
        } else if ((al_truthy(xafIsSymNode(lastNd)) && al_equal(al_at(lastNd, 2n), target))) {
          const stepNd = ((mid === null) ? hdNd : xafMkListNode(cons(xafMkItem(null, hdNd, ""), mid), null));
          return [true, [cons(null, stepNd)]];
        } else if ((al_truthy(allowUnwrap) &&
          (!(al_equal(hn, "f64-vec-axpy"))) &&
          al_eq(al_at(lastNd, 0n), sym("list")) &&
          al_truthy(xafAllPureAtomsP(mid)) &&
          (!al_truthy(xafItemsHaveCmtsP(mid))))) {
          const [ok, innerPairs] = xafMatchThreadStep(lastNd, target, allowUnwrap, bound);
          if ((ok === null)) {
            return [null, null];
          } else {
            const stepNd = ((mid === null) ? hdNd : xafMkListNode(cons(xafMkItem(null, hdNd, ""), mid), null));
            return [true, xafAppend(innerPairs, [cons(null, stepNd)])];
          }
        } else {
          return [null, null];
        }
      }
    }
  }
}

/** Convert matched thread-step nodes into CST items, attaching absorbed leading and EOL comments. */
export function xafPairsToStepItems(pairs: unknown, leadCmts: unknown, tailEol: unknown, firstp: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const p = head(pairs);
    const extra = head(p);
    const nd = tail(p);
    const triv = (al_truthy(firstp) ? xafAppend(leadCmts, extra) : extra);
    const eol = ((tail(pairs) === null) ? tailEol : "");
    const it = xafMkItem(triv, nd, eol);
    return xafPairsToStepItems(tail(pairs), leadCmts, tailEol, null, cons(it, acc));
  }
}

/**
 * Walk bindings backwards from body to find longest sound thread-last suffix.
 * rbitems: reversed list of binding items (b_N, b_{N-1}, ...)
 * cur-step-items: accumulated step items (in forward order)
 * absorbed: number of bindings absorbed so far
 * Returns (values prefix-bitems-rev init-item steps-items absorbed-cnt)
 */
export function xafThreadSuffixLoop(rbitems: unknown, curVar: unknown, curStepItems: unknown, absorbed: unknown, allowUnwrap: unknown, bound: unknown): unknown {
  if ((rbitems === null)) {
    return [null, null, curStepItems, absorbed];
  } else {
    const bi = head(rbitems);
    const bnd = xafItemNode(bi);
    const vnm = xafBndPlainSym(bnd);
    if (((vnm === null) || (!(al_equal(vnm, curVar))))) {
      return [rbitems, null, curStepItems, absorbed];
    } else {
      const lhsIt = head(al_at(bnd, 1n));
      const rhsIt = xafBndRhsItem(bnd);
      const rhsNd = xafItemNode(rhsIt);
      const remRb = tail(rbitems);
      const bPre = xafAppend(xafStripBlankTriv(xafItemTriv(bi), null), xafItemExtraCmts(lhsIt));
      const bPost = xafAppend(xafStripBlankTriv(al_at(bnd, 2n), null), ((al_len(xafItemEol(bi)) > 0n) ? [cons(sym("cmt"), xafItemEol(bi))] : null));
      const stepsPost = (
        (pairp(curStepItems) && (!(bPost === null)))
          ? cons(xafPrependTrivToItem(bPost, head(curStepItems)), tail(curStepItems))
          : curStepItems
      );
      if ((remRb === null)) {
        return [null, xafPrependTrivToItem(bPre, rhsIt), stepsPost, al_wrap((absorbed + 1n))];
      } else {
        const prevBnd = xafItemNode(head(remRb));
        const prevVar = xafBndPlainSym(prevBnd);
        if ((prevVar === null)) {
          return [remRb, xafPrependTrivToItem(bPre, rhsIt), stepsPost, al_wrap((absorbed + 1n))];
        } else {
          const [ok, stPairs] = xafMatchThreadStep(rhsNd, prevVar, allowUnwrap, bound);
          if (((ok === null) ||
            ((!(al_equal(prevVar, curVar))) && al_truthy(xafItemsMentionSym(stepsPost, prevVar))))) {
            return [remRb, xafPrependTrivToItem(bPre, rhsIt), stepsPost, al_wrap((absorbed + 1n))];
          } else {
            const lead = xafAppend(bPre, xafStripBlankTriv(xafItemTriv(rhsIt), null));
            const newIts = xafPairsToStepItems(stPairs, lead, xafItemEol(rhsIt), true, null);
            return xafThreadSuffixLoop(remRb, prevVar, xafAppend(newIts, stepsPost), al_wrap((absorbed + 1n)), allowUnwrap, bound);
          }
        }
      }
    }
  }
}

/**
 * Return the peelable leaf symbol key if an initial call peels safely to a non-unique symbol
 * without reordering side effects, borrows, or comments; otherwise nil.
 */
export function xafPeelLeafSafeSym(nd: unknown, bound: unknown): unknown {
  if (al_truthy(xafIsSymNode(nd))) {
    const s = al_at(nd, 2n);
    if (al_eq(bound.get(s), sym("uniq"))) {
      return null;
    } else {
      return s;
    }
  } else if ((al_eq(al_at(nd, 0n), sym("list")) &&
    (xafStripBlankTriv(al_at(nd, 2n), null) === null) &&
    pairp(al_at(nd, 1n)) &&
    pairp(tail(al_at(nd, 1n))))) {
    const items = al_at(nd, 1n);
    const hdIt = head(items);
    const hn = xafSymLow(xafItemNode(hdIt));
    if (((hn === null) ||
      al_equal(hn, "f64-vec-axpy") ||
      al_truthy(xafThreadBadHeadP(hn)) ||
      al_truthy(xafIsUserMacP(hn, bound)) ||
      al_truthy(xafHasKwArgP(tail(items))) ||
      al_truthy(xafItemHasCmtsP(hdIt)))) {
      return null;
    } else {
      const [mid, lastIt] = xafSplitLastLoop(tail(items), null);
      if ((al_truthy(xafAllPureAtomsP(mid)) &&
        (!al_truthy(xafItemsHaveCmtsP(mid))) &&
        (!al_truthy(xafItemHasCmtsP(lastIt))))) {
        const leaf = xafPeelLeafSafeSym(xafItemNode(lastIt), bound);
        if (((!(leaf === null)) && (!(al_truthy(xafItemsMentionSym(mid, leaf)))))) {
          return leaf;
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/**
 * Optionally peel init-item = (fn a1 ... ak init0) -> init0 + (fn a1 ... ak)
 * recursively while evaluation order, borrow/consume order, comment order, and !T uniqueness are preserved.
 */
export function xafMaybePeelInit(initIt: unknown, steps: unknown, bound: unknown, allowNested: unknown): unknown {
  const nd = xafItemNode(initIt);
  if (((!(al_eq(al_at(nd, 0n), sym("list")))) || (!(xafStripBlankTriv(al_at(nd, 2n), null) === null)))) {
    return [initIt, steps];
  } else {
    const items = al_at(nd, 1n);
    if (((items === null) || (tail(items) === null))) {
      return [initIt, steps];
    } else {
      const hdIt = head(items);
      const hdNd = xafItemNode(hdIt);
      const hn = xafSymLow(hdNd);
      if (((hn === null) ||
        al_equal(hn, "f64-vec-axpy") ||
        al_truthy(xafThreadBadHeadP(hn)) ||
        al_truthy(xafIsUserMacP(hn, bound)) ||
        al_truthy(xafHasKwArgP(tail(items))) ||
        al_truthy(xafItemHasCmtsP(hdIt)))) {
        return [initIt, steps];
      } else {
        const [mid, lastIt] = xafSplitLastLoop(tail(items), null);
        const lastNd = xafItemNode(lastIt);
        const okSym = (
          al_truthy(xafIsSymNode(lastNd))
            ? (
              al_bool((!(al_eq(bound.get(al_at(lastNd, 2n)), sym("uniq"))))) &&
              (
                al_bool((!(al_truthy(xafItemsMentionSym(mid, al_at(lastNd, 2n)))))) &&
                al_bool((!(al_truthy(xafItemsHaveUserMacCallP(mid, bound)))))
              )
            )
            : null
        );
        const nestLeaf = (
          (al_truthy(allowNested) &&
            al_eq(al_at(lastNd, 0n), sym("list")) &&
            al_truthy(xafAllPureAtomsP(mid)))
            ? xafPeelLeafSafeSym(lastNd, bound)
            : null
        );
        const okNest = (al_bool((!(nestLeaf === null))) && al_bool((!(al_truthy(xafItemsMentionSym(mid, nestLeaf))))));
        if (((al_truthy(okSym) || al_truthy(okNest)) &&
          (!al_truthy(xafItemHasCmtsP(lastIt))) &&
          (!al_truthy(xafItemsHaveCmtsP(mid))))) {
          const initCmts = xafStripBlankTriv(xafItemTriv(initIt), null);
          const stNd = ((mid === null) ? hdNd : xafMkListNode(cons(xafMkItem(null, hdNd, ""), mid), null));
          const stIt = xafMkItem(null, stNd, xafItemEol(initIt));
          const newInit = xafMkItem(initCmts, lastNd, "");
          return xafMaybePeelInit(newInit, cons(stIt, steps), bound, allowNested);
        } else {
          return [initIt, steps];
        }
      }
    }
  }
}

/**
 * Match body against last-var: either a normal call (fn ... last-var) OR an existing (->> init s1 ...)
 * where init is last-var (or matches last-var) and last-var does not occur in s1...
 */
export function xafMatchThreadBody(bodyIt: unknown, lastVar: unknown, allowUnwrap: unknown, bound: unknown): unknown {
  const bnd = xafItemNode(bodyIt);
  if ((al_equal(xafListHeadLow(bnd), "->>") &&
    pairp(tail(al_at(bnd, 1n))) &&
    (!(al_truthy(xafItemHasCmtsP(head(al_at(bnd, 1n)))))))) {
    const args = tail(al_at(bnd, 1n));
    const initIt = head(args);
    const initNd = xafItemNode(initIt);
    const steps = tail(args);
    const blead = xafStripBlankTriv(xafItemTriv(bodyIt), null);
    const beol = ((al_len(xafItemEol(bodyIt)) > 0n) ? [cons(sym("cmt"), xafItemEol(bodyIt))] : null);
    const btr = xafAppend(xafStripBlankTriv(al_at(bnd, 2n), null), beol);
    if (al_truthy(xafItemsMentionSym(steps, lastVar))) {
      return [null, null, null];
    } else if ((al_truthy(xafIsSymNode(initNd)) && al_equal(al_at(initNd, 2n), lastVar) && pairp(steps))) {
      const icmts = xafAppend(blead, xafItemExtraCmts(initIt));
      const steps2 = cons(xafPrependTrivToItem(icmts, head(steps)), tail(steps));
      return [true, steps2, btr];
    } else {
      const [ok, bpairs] = xafMatchThreadStep(initNd, lastVar, allowUnwrap, bound);
      if ((ok === null)) {
        return [null, null, null];
      } else {
        const ilead = xafAppend(blead, xafStripBlankTriv(xafItemTriv(initIt), null));
        const psteps = xafPairsToStepItems(bpairs, ilead, xafItemEol(initIt), true, null);
        return [true, xafAppend(psteps, steps), btr];
      }
    }
  } else {
    const [ok, bpairs] = xafMatchThreadStep(bnd, lastVar, allowUnwrap, bound);
    if ((ok === null)) {
      return [null, null, null];
    } else {
      const blead = xafStripBlankTriv(xafItemTriv(bodyIt), null);
      const firstSteps = xafPairsToStepItems(bpairs, blead, xafItemEol(bodyIt), true, null);
      return [true, firstSteps, null];
    }
  }
}

/**
 * Try turning suffix of (let* bnds-it body-it) into (->> ...)
 * Requires >= 2 chained bindings (i.e. >= 3 expressions) so trivial 1-let stays readable.
 */
export function xafTryThreadLetstar(hdIt: unknown, bndsIt: unknown, bodyIt: unknown, trail: unknown, bound: unknown): unknown {
  if (bound.has("->>")) {
    return [null, null];
  } else {
    const bndsNd = xafItemNode(bndsIt);
    const bitems = al_at(bndsNd, 1n);
    const allowUnwrap = al_bool((bound.get("__xaf_uq_file__") === null));
    if (((bitems === null) || (tail(bitems) === null))) {
      return [null, null];
    } else {
      const rbitems = reverse(bitems);
      const lastBnd = xafItemNode(head(rbitems));
      const lastVar = xafBndPlainSym(lastBnd);
      if ((lastVar === null)) {
        return [null, null];
      } else {
        const [ok, firstSteps0, btrail] = xafMatchThreadBody(bodyIt, lastVar, allowUnwrap, bound);
        if ((ok === null)) {
          return [null, null];
        } else {
          const bAfter = xafAppend(xafStripBlankTriv(al_at(bndsNd, 2n), null), ((al_len(xafItemEol(bndsIt)) > 0n) ? [cons(sym("cmt"), xafItemEol(bndsIt))] : null));
          const firstSteps = (
            (pairp(firstSteps0) && (!(bAfter === null)))
              ? cons(xafPrependTrivToItem(bAfter, head(firstSteps0)), tail(firstSteps0))
              : firstSteps0
          );
          const [remRb, initIt, steps, absorbed] = xafThreadSuffixLoop(rbitems, lastVar, firstSteps, 0n, allowUnwrap, bound);
          if ((absorbed < 2n)) {
            return [null, null];
          } else {
            const hdCmts = xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(bndsIt), null));
            const pfx = reverse(remRb);
            const initBound = xafBindLetBndsMap(pfx, bound);
            if ((initBound.has("->>") || ((!(pfx === null)) && (!(tail(pfx) === null)) && bound.has("let*")))) {
              return [null, null];
            } else {
              const [init2, steps2] = xafMaybePeelInit(initIt, steps, initBound, allowUnwrap);
              const init3 = (((pfx === null) && (!(hdCmts === null))) ? xafPrependTrivToItem(hdCmts, init2) : init2);
              const thNd = xafMkListNode(cons(xafMkSymItem("->>"), cons(init3, steps2)), xafAppend(btrail, trail));
              if ((pfx === null)) {
                return [true, thNd];
              } else {
                const hdSym = ((tail(pfx) === null) ? "let" : "let*");
                const pfx2 = ((hdCmts === null) ? pfx : cons(xafPrependTrivToItem(hdCmts, head(pfx)), tail(pfx)));
                return [true, xafMkListNode([xafMkSymItem(hdSym), xafMkItem(null, xafMkListNode(pfx2, null), ""), xafMkItem(null, thNd, "")], null)];
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Transform A: Flatten nested (let ...) / (let* ...) into a single (let* ...)
 * Preserves every comment in exact source order!
 */
export function xafFlattenLetLoop(curNd: unknown, accBnds: unknown, accTrail: unknown, anyMerged: unknown, bound: unknown): unknown {
  const items = al_at(curNd, 1n);
  const body = tail(tail(items));
  if (((anyMerged === null) &&
    ((body === null) ||
      (!(tail(body) === null)) ||
      al_truthy((() => {
        const b0Hn = xafListHeadLow(xafItemNode(head(body)));
        return al_bool((!(al_equal(b0Hn, "let") || al_equal(b0Hn, "let*"))));
      })())))) {
    return [null, curNd];
  } else {
    const hdIt = head(items);
    const hn = xafSymLow(xafItemNode(hdIt));
    const bndsIt = head(tail(items));
    const bndsNd = xafItemNode(bndsIt);
    const curTrail = xafStripBlankTriv(al_at(curNd, 2n), null);
    if (((!(al_eq(al_at(bndsNd, 0n), sym("list")))) ||
      (body === null) ||
      (!(al_truthy(xafAllBndsValidP(al_at(bndsNd, 1n))))))) {
      return [null, curNd];
    } else {
      const bitems = al_at(bndsNd, 1n);
      const isLet = al_equal(hn, "let");
      const seqOk = (al_truthy(isLet) ? xafParLetSeqSafeP(bitems, bound) : true);
      if (((anyMerged === null) && (!al_truthy(seqOk)))) {
        return [null, curNd];
      } else {
        const preBnds = xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(bndsIt), null));
        const bitems2 = (
          (pairp(bitems) && (!(preBnds === null)))
            ? cons(xafPrependTrivToItem(preBnds, head(bitems)), tail(bitems))
            : bitems
        );
        const nacc = xafAppend(accBnds, bitems2);
        const afterBnds0 = xafAppend(((bitems === null) ? preBnds : null), xafStripBlankTriv(al_at(bndsNd, 2n), null));
        const afterBnds = (
          (al_len(xafItemEol(bndsIt)) > 0n)
            ? xafAppend(afterBnds0, [cons(sym("cmt"), xafItemEol(bndsIt))])
            : afterBnds0
        );
        const ntrail = xafAppend(curTrail, accTrail);
        if ((tail(body) === null)) {
          const b0It = head(body);
          const b0Nd = xafItemNode(b0It);
          const b0Hn = xafListHeadLow(b0Nd);
          if (((al_equal(b0Hn, "let") || al_equal(b0Hn, "let*")) &&
            (xafListLen(al_at(b0Nd, 1n)) >= 3n) &&
            al_truthy((() => {
              const ib = xafItemNode(head(tail(al_at(b0Nd, 1n))));
              return (
                al_eq(al_at(ib, 0n), sym("list"))
                  ? (
                    al_truthy(xafAllBndsValidP(al_at(ib, 1n)))
                      ? (al_equal(b0Hn, "let*") ? true : xafParLetSeqSafeP(al_at(ib, 1n), bound))
                      : null
                  )
                  : null
              );
            })()))) {
            const b0Lead = xafAppend(afterBnds, xafStripBlankTriv(xafItemTriv(b0It), null));
            const b0Eol = ((al_len(xafItemEol(b0It)) > 0n) ? [cons(sym("cmt"), xafItemEol(b0It))] : null);
            const iitems = al_at(b0Nd, 1n);
            const ihdIt = xafPrependTrivToItem(b0Lead, head(iitems));
            const nextNd = xafMkListNode(cons(ihdIt, tail(iitems)), al_at(b0Nd, 2n));
            return xafFlattenLetLoop(nextNd, nacc, xafAppend(b0Eol, ntrail), true, bound);
          } else if (al_truthy(anyMerged)) {
            const body2 = ((afterBnds === null) ? body : cons(xafPrependTrivToItem(afterBnds, head(body)), tail(body)));
            return [true, xafMkListNode(cons(xafMkSymItem("let*"), cons(xafMkItem(null, xafMkListNode(nacc, null), ""), body2)), ntrail)];
          } else {
            return [null, curNd];
          }
        } else if (al_truthy(anyMerged)) {
          const body2 = ((afterBnds === null) ? body : cons(xafPrependTrivToItem(afterBnds, head(body)), tail(body)));
          return [true, xafMkListNode(cons(xafMkSymItem("let*"), cons(xafMkItem(null, xafMkListNode(nacc, null), ""), body2)), ntrail)];
        } else {
          return [null, curNd];
        }
      }
    }
  }
}

/**
 * Transform C: Nested else-if chains -> (cond ...)
 * Reject `t`/`else`/`otherwise` as `if` tests when building `cond` so default clauses aren't misread.
 */
export function xafCondTestSafeP(tstNd: unknown): unknown {
  const low = xafSymLow(tstNd);
  return al_bool((!(al_equal(low, "t") || al_equal(low, "else") || al_equal(low, "otherwise"))));
}

/** Flatten a right-nested chain of 3-arg `if` forms (and trailing `cond`) into `cond` clauses while preserving comments. */
export function xafCollectElseifLoop(curNd: unknown, accCls: unknown, accTrail: unknown): unknown {
  const hn = xafListHeadLow(curNd);
  if ((al_equal(hn, "if") && (xafListLen(al_at(curNd, 1n)) === 4n))) {
    const items = al_at(curNd, 1n);
    const hdIt = head(items);
    const tstIt = head(tail(items));
    const thnIt = nth(2n, items);
    const elsIt = nth(3n, items);
    if ((!al_truthy(xafCondTestSafeP(xafItemNode(tstIt))))) {
      return [reverse(accCls), xafMkItem(null, curNd, ""), accTrail];
    } else {
      const clLead = xafAppend(xafItemExtraCmts(hdIt), xafStripBlankTriv(xafItemTriv(tstIt), null));
      const clNd = xafMkListNode([xafMkItem(null, xafItemNode(tstIt), xafItemEol(tstIt)), thnIt], null);
      const clIt = xafMkItem(clLead, clNd, "");
      const elsCmts = xafStripBlankTriv(xafItemTriv(elsIt), null);
      const elsEol = ((al_len(xafItemEol(elsIt)) > 0n) ? [cons(sym("cmt"), xafItemEol(elsIt))] : null);
      const elsNd = xafItemNode(elsIt);
      const curTr = xafStripBlankTriv(al_at(curNd, 2n), null);
      const ntrail = xafAppend(curTr, accTrail);
      if ((al_equal(xafListHeadLow(elsNd), "if") &&
        (xafListLen(al_at(elsNd, 1n)) === 4n) &&
        al_truthy(xafCondTestSafeP(xafItemNode(head(tail(al_at(elsNd, 1n)))))))) {
        const eitems = al_at(elsNd, 1n);
        const ehd = xafPrependTrivToItem(elsCmts, head(eitems));
        const nxt = xafMkListNode(cons(ehd, tail(eitems)), al_at(elsNd, 2n));
        return xafCollectElseifLoop(nxt, cons(clIt, accCls), xafAppend(elsEol, ntrail));
      } else if ((al_equal(xafListHeadLow(elsNd), "cond") && pairp(tail(al_at(elsNd, 1n))))) {
        const icls = tail(al_at(elsNd, 1n));
        const ihdCmts = xafAppend(elsCmts, xafItemExtraCmts(head(al_at(elsNd, 1n))));
        const icls2 = ((ihdCmts === null) ? icls : cons(xafPrependTrivToItem(ihdCmts, head(icls)), tail(icls)));
        const allCls = xafAppend(reverse(cons(clIt, accCls)), icls2);
        const innerTr = xafStripBlankTriv(al_at(elsNd, 2n), null);
        return [allCls, null, xafAppend(innerTr, xafAppend(elsEol, ntrail))];
      } else {
        return [reverse(cons(clIt, accCls)), elsIt, ntrail];
      }
    }
  } else {
    return [reverse(accCls), xafMkItem(null, curNd, ""), accTrail];
  }
}

/** Transform C: rewrite nested else-if chains into `(cond ...)` when `t` and `cond` are unshadowed. */
export function xafTryElseifToCond(nd: unknown, bound: unknown): unknown {
  if ((bound.has("t") || bound.has("cond"))) {
    return [null, nd];
  } else {
    const items = al_at(nd, 1n);
    if ((!(xafListLen(items) === 4n))) {
      return [null, nd];
    } else {
      const elsNd = xafItemNode(nth(3n, items));
      const ehn = xafListHeadLow(elsNd);
      if (((al_equal(ehn, "if") && (xafListLen(al_at(elsNd, 1n)) === 4n)) ||
        (al_equal(ehn, "cond") && pairp(tail(al_at(elsNd, 1n)))))) {
        const [cls, lastEls, trail] = xafCollectElseifLoop(nd, null, null);
        if (((cls === null) || ((!(lastEls === null)) && (tail(cls) === null)))) {
          return [null, nd];
        } else {
          const allCls = (
            (lastEls === null)
              ? cls
              : (() => {
                const tCl = xafMkItem(xafStripBlankTriv(xafItemTriv(lastEls), null), xafMkListNode([xafMkSymItem("t"), xafMkItem(null, xafItemNode(lastEls), xafItemEol(lastEls))], null), "");
                return xafAppend(cls, [tCl]);
              })()
          );
          return [true, xafMkListNode(cons(xafMkSymItem("cond"), allCls), trail)];
        }
      } else {
        return [null, nd];
      }
    }
  }
}

/**
 * Transform D: (if c1 (if c2 body alt) alt) -> (if (and c1 c2) body alt)
 * Check that an existing `(and ...)` test has no inner wrapper comments blocking argument splicing.
 */
export function xafAndSpliceOkP(nd: unknown): unknown {
  if ((al_equal(xafListHeadLow(nd), "and") && pairp(tail(al_at(nd, 1n))))) {
    return (
      al_bool((!(al_truthy(xafItemHasCmtsP(head(al_at(nd, 1n))))))) &&
      al_bool((xafStripBlankTriv(al_at(nd, 2n), null) === null))
    );
  } else {
    return true;
  }
}

/** Extract the operand list of an `(and ...)` node, or wrap a non-`and` test as a singleton list. */
export function xafAndParts(nd: unknown): unknown {
  if ((al_equal(xafListHeadLow(nd), "and") && pairp(tail(al_at(nd, 1n))))) {
    return tail(al_at(nd, 1n));
  } else {
    return [xafMkItem(null, nd, "")];
  }
}

/** Transform D: collapse `(if c1 (if c2 body alt) alt)` with identical pure-literal `alt` into `(if (and c1 c2) body alt)`. */
export function xafTryThenGuard(nd: unknown, bound: unknown): unknown {
  if (bound.has("and")) {
    return [null, nd];
  } else {
    const items = al_at(nd, 1n);
    if ((!(xafListLen(items) === 4n))) {
      return [null, nd];
    } else {
      const hd1It = head(items);
      const tst1It = head(tail(items));
      const thn1It = nth(2n, items);
      const els1It = nth(3n, items);
      const thn1Nd = xafItemNode(thn1It);
      const els1Nd = xafItemNode(els1It);
      if ((al_equal(xafListHeadLow(thn1Nd), "if") &&
        (xafListLen(al_at(thn1Nd, 1n)) === 4n) &&
        al_truthy(xafPureLiteralP(els1Nd)) &&
        al_truthy(xafNodeStructEq(els1Nd, xafItemNode(nth(3n, al_at(thn1Nd, 1n))))))) {
        const titems = al_at(thn1Nd, 1n);
        const hd2It = head(titems);
        const tst2It = head(tail(titems));
        const bodyIt = nth(2n, titems);
        const els2It = nth(3n, titems);
        if ((al_truthy(xafItemHasCmtsP(hd1It)) ||
          al_truthy(xafItemHasCmtsP(hd2It)) ||
          (al_len(xafItemEol(tst1It)) > 0n) ||
          (al_len(xafItemEol(tst2It)) > 0n) ||
          (al_len(xafItemEol(thn1It)) > 0n) ||
          al_truthy(xafItemHasCmtsP(els2It)) ||
          (!(xafStripBlankTriv(al_at(thn1Nd, 2n), null) === null)) ||
          (!al_truthy(xafAndSpliceOkP(xafItemNode(tst1It)))) ||
          (!al_truthy(xafAndSpliceOkP(xafItemNode(tst2It)))))) {
          return [null, nd];
        } else {
          const p1 = xafAndParts(xafItemNode(tst1It));
          const p2 = xafAndParts(xafItemNode(tst2It));
          const andNd = xafMkListNode(cons(xafMkSymItem("and"), xafAppend(p1, p2)), null);
          const cmts = xafAppend(xafStripBlankTriv(xafItemTriv(tst1It), null), xafAppend(xafStripBlankTriv(xafItemTriv(thn1It), null), xafStripBlankTriv(xafItemTriv(tst2It), null)));
          return [true, xafMkListNode([xafMkSymItem("if"), xafMkItem(cmts, andNd, ""), bodyIt, els1It], al_at(nd, 2n))];
        }
      } else {
        return [null, nd];
      }
    }
  }
}

/** Exact match with lib/macros.aln valid-binder-p on lowercased symbol name. */
export function xafValidMacroBinderP(low: unknown): unknown {
  if ((low === null)) {
    return null;
  } else {
    const n = al_len(low);
    if ((n === 0n)) {
      return null;
    } else if (al_equal(low, "nil")) {
      return null;
    } else if (al_equal(low, "|nil")) {
      return null;
    } else if (al_equal(low, "|")) {
      return null;
    } else if (al_equal(low, "t")) {
      return null;
    } else if ((al_at(low, 0n) === 58n)) {
      return null;
    } else if ((al_at(low, 0n) === 33n)) {
      return null;
    } else if (al_equal(low, "&rest")) {
      return null;
    } else if (al_equal(low, "quote")) {
      return null;
    } else if (al_equal(low, "quasiquote")) {
      return null;
    } else if (al_equal(low, "unquote")) {
      return null;
    } else if (al_equal(low, "unquote-splicing")) {
      return null;
    } else if (((n >= 5n) && al_equal(al_sub(low, 0n, 5n), "__xa_"))) {
      return null;
    } else if (((n >= 6n) && al_equal(al_sub(low, 0n, 6n), "__xam_"))) {
      return null;
    } else if (((n >= 7n) && al_equal(al_sub(low, 0n, 7n), "xa-std-"))) {
      return null;
    } else if ((bytesFindByte(low, 0n, 47n) >= 0n)) {
      return null;
    } else {
      return true;
    }
  }
}

/** Check whether a lowercased symbol ends with `#` (auto-gensym suffix syntax). */
export function xafHasTrailingHashP(low: unknown): unknown {
  if ((low === null)) {
    return null;
  } else {
    const n = al_len(low);
    return (al_bool((n >= 2n)) && al_bool((al_at(low, al_wrap((n - 1n))) === 35n)));
  }
}

/** Test whether a CST node is a symbol ending with `#`. */
export function xafHasTrailingHashNodeP(nd: unknown): unknown {
  return (al_truthy(xafIsSymNode(nd)) ? xafHasTrailingHashP(al_at(nd, 2n)) : null);
}

/** Identify valid auto-gensym names (`foo#`, excluding keywords, caps, and qualified paths). */
export function xafIsGsSymP(low: unknown): unknown {
  if ((low === null)) {
    return null;
  } else {
    const n = al_len(low);
    return (
      al_bool((n >= 2n)) &&
      (
        al_bool((al_at(low, al_wrap((n - 1n))) === 35n)) &&
        (
          al_bool((!(al_at(low, 0n) === 58n))) &&
          (al_bool((!(al_at(low, 0n) === 33n))) && al_bool((bytesFindByte(low, 0n, 47n) < 0n)))
        )
      )
    );
  }
}

/** Test whether a CST node is a valid auto-gensym symbol. */
export function xafIsGsNodeP(nd: unknown): unknown {
  return (al_truthy(xafIsSymNode(nd)) ? xafIsGsSymP(al_at(nd, 2n)) : null);
}

/** Extract the parameter name from either a plain symbol or a typed `(name Type)` parameter. */
export function xafParamLhsSym(nd: unknown): unknown {
  if (al_truthy(xafIsSymNode(nd))) {
    return al_at(nd, 2n);
  } else if ((al_eq(al_at(nd, 0n), sym("list")) &&
    pairp(al_at(nd, 1n)) &&
    al_truthy(xafIsSymNode(xafItemNode(head(al_at(nd, 1n))))))) {
    return al_at(xafItemNode(head(al_at(nd, 1n))), 2n);
  } else {
    return null;
  }
}

/** Unwrap the template body of either `` `form `` or `(quasiquote form)`. */
export function xafQqInner(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if ((al_eq(k, sym("quote")) && al_equal(al_at(nd, 1n), "`"))) {
    return xafItemNode(al_at(nd, 2n));
  } else if ((al_eq(k, sym("list")) &&
    (xafListLen(al_at(nd, 1n)) === 2n) &&
    al_equal(xafListHeadLow(nd), "quasiquote"))) {
    return xafItemNode(head(tail(al_at(nd, 1n))));
  } else {
    return null;
  }
}

/** Unwrap the expression inside either `,expr` or `(unquote expr)`. */
export function xafUnqInner(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if ((al_eq(k, sym("quote")) && al_equal(al_at(nd, 1n), ","))) {
    return xafItemNode(al_at(nd, 2n));
  } else if ((al_eq(k, sym("list")) &&
    (xafListLen(al_at(nd, 1n)) === 2n) &&
    al_equal(xafListHeadLow(nd), "unquote"))) {
    return xafItemNode(head(tail(al_at(nd, 1n))));
  } else {
    return null;
  }
}

/** Detect unquote-splicing forms (`,@x` or `(unquote-splicing x)`), which Tier 2 templates forbid. */
export function xafIsUnqSpliceP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  return (
    (al_eq(k, sym("quote")) && al_equal(al_at(nd, 1n), ",@")) ||
    (al_eq(k, sym("list")) && al_equal(xafListHeadLow(nd), "unquote-splicing"))
  );
}

/** Detect nested quasiquote forms, which Tier 2 template validation rejects. */
export function xafIsAnyQqP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  return (
    (al_eq(k, sym("quote")) && al_equal(al_at(nd, 1n), "`")) ||
    (al_eq(k, sym("list")) && al_equal(xafListHeadLow(nd), "quasiquote"))
  );
}

/** Sum AST node counts across a list of CST items for shrinkage gating. */
export function xafAstNodeCountItems(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xafAstNodeCountItems(tail(items), al_wrap((acc + xafAstNodeCount(xafItemNode(head(items))))));
  }
}

/** Count total CST nodes in a subtree to ensure macro folds strictly reduce AST size. */
export function xafAstNodeCount(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return 1n;
  } else if (al_eq(k, sym("quote"))) {
    return al_wrap((1n + xafAstNodeCount(xafItemNode(al_at(nd, 2n)))));
  } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
    return xafAstNodeCountItems(al_at(nd, 1n), 1n);
  } else if (al_eq(k, sym("dot"))) {
    return al_wrap((xafAstNodeCountItems(al_at(nd, 1n), 1n) + xafAstNodeCount(xafItemNode(al_at(nd, 2n)))));
  } else {
    return 1n;
  }
}

/** Accumulate comment strings from a trivia list in source order. */
export function xafCstCmtsAppendTriv(triv: unknown, acc: unknown): unknown {
  if ((triv === null)) {
    return acc;
  } else {
    const t0 = head(triv);
    return xafCstCmtsAppendTriv(tail(triv), (al_eq(head(t0), sym("cmt")) ? cons(tail(t0), acc) : acc));
  }
}

/** Collect all comments attached to a CST item (leading trivia, inner node, and EOL). */
export function xafCstItemCmts(it: unknown, acc: unknown): unknown {
  const a1 = xafCstCmtsAppendTriv(xafItemTriv(it), acc);
  const a2 = xafCstNodeCmtsAcc(xafItemNode(it), a1);
  const eol = xafItemEol(it);
  if ((al_len(eol) > 0n)) {
    return cons(eol, a2);
  } else {
    return a2;
  }
}

/** Collect all comments across a sequence of CST items in source order. */
export function xafCstItemsCmts(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xafCstItemsCmts(tail(items), xafCstItemCmts(head(items), acc));
  }
}

/** Recursively collect every comment inside a CST node to verify lossless preservation. */
export function xafCstNodeCmtsAcc(nd: unknown, acc: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return acc;
  } else if (al_eq(k, sym("quote"))) {
    return xafCstItemCmts(al_at(nd, 2n), acc);
  } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
    return xafCstCmtsAppendTriv(al_at(nd, 2n), xafCstItemsCmts(al_at(nd, 1n), acc));
  } else if (al_eq(k, sym("dot"))) {
    return xafCstCmtsAppendTriv(al_at(nd, 3n), xafCstItemCmts(al_at(nd, 2n), xafCstItemsCmts(al_at(nd, 1n), acc)));
  } else {
    return acc;
  }
}

/** Fast-path check for whether a trivia list holds any `'cmt` entry so macro folding can skip comment-diffing when none exist. */
export function xafTrivHasCmtP(triv: unknown): unknown {
  if ((triv === null)) {
    return null;
  } else if (al_eq(head(head(triv)), sym("cmt"))) {
    return true;
  } else {
    return xafTrivHasCmtP(tail(triv));
  }
}

/** Check whether a CST item carries leading, end-of-line, or nested comments so lossless folding can short-circuit on comment-free nodes. */
export function xafCstItemHasCmtsP(it: unknown): unknown {
  return al_or(
    xafTrivHasCmtP(xafItemTriv(it)),
    () => ((al_len(xafItemEol(it)) > 0n) ? true : xafCstHasCmtsP(xafItemNode(it)))
  );
}

/** Return true on the first CST item in a list that contains any comment. */
export function xafCstItemsHasCmtsP(items: unknown): unknown {
  if ((items === null)) {
    return null;
  } else if (al_truthy(xafCstItemHasCmtsP(head(items)))) {
    return true;
  } else {
    return xafCstItemsHasCmtsP(tail(items));
  }
}

/** Recursively detect whether any comment lives inside a CST node (quotes, lists, vectors, and dotted pairs). */
export function xafCstHasCmtsP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return null;
  } else if (al_eq(k, sym("quote"))) {
    return xafCstItemHasCmtsP(al_at(nd, 2n));
  } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
    return al_or(xafTrivHasCmtP(al_at(nd, 2n)), () => xafCstItemsHasCmtsP(al_at(nd, 1n)));
  } else if (al_eq(k, sym("dot"))) {
    return al_or(
      xafTrivHasCmtP(al_at(nd, 3n)),
      () => al_or(xafCstItemHasCmtsP(al_at(nd, 2n)), () => xafCstItemsHasCmtsP(al_at(nd, 1n)))
    );
  } else {
    return null;
  }
}

/** Return the ordered list of all comment strings inside a CST node for equality checking. */
export function xafCstNodeCmts(nd: unknown): unknown {
  return reverse(xafCstNodeCmtsAcc(nd, null));
}

/**
 * Check whether a trait method declaration or an impl member definition in this file binds a name.
 * This set only ever blocks a fold (a call to such a name resolves to the method, not to a macro);
 * it is deliberately separate from `topdefs`, which `xaf-tmpl-sym-mod-unsafe-p` also reads to permit folds.
 */
// local
function xafTimShadowedP(sym_2: unknown, bound: unknown): unknown {
  if (((sym_2 === null) || (bound === null))) {
    return null;
  } else {
    const m = bound.get("__xaf_tim_defs__");
    return (al_bool((!(m === null))) && al_bool((!(m.get(sym_2) === null))));
  }
}

/** Verify a core operator or target macro name is not shadowed by locals, top-level defs, or macros. */
export function xafCoreUnshadowedP(sym_2: unknown, bound: unknown, fctx: unknown): unknown {
  const topdefs = al_at(fctx, 2n);
  const mcnts = al_at(fctx, 3n);
  return (
    al_bool((bound.get(sym_2) === null)) &&
    (
      al_bool((topdefs.get(sym_2) === null)) &&
      (
        al_bool((mcnts.get(sym_2) === null)) &&
        (
          al_bool((!(al_truthy(xafTimShadowedP(sym_2, bound))))) &&
          al_bool((!(al_truthy(xafHasMacP(sym_2, bound)))))
        )
      )
    )
  );
}

/** Whitelist side-effect-free pure operations safe to duplicate when collapsing repeated macro parameters. */
export function xafPureOpP(hn: unknown): unknown {
  return (
    al_equal(hn, "+") ||
    (
      al_equal(hn, "-") ||
      (
        al_equal(hn, "*") ||
        (
          al_equal(hn, "fx+") ||
          (
            al_equal(hn, "fx-") ||
            (
              al_equal(hn, "fx*") ||
              (
                al_equal(hn, "f64+") ||
                (
                  al_equal(hn, "f64-") ||
                  (
                    al_equal(hn, "f64*") ||
                    (
                      al_equal(hn, "bitand") ||
                      (
                        al_equal(hn, "bitor") ||
                        (
                          al_equal(hn, "bitxor") ||
                          (
                            al_equal(hn, "shl") ||
                            (
                              al_equal(hn, "shr") ||
                              (
                                al_equal(hn, "fxand") ||
                                (
                                  al_equal(hn, "fxor") ||
                                  (
                                    al_equal(hn, "fxxor") ||
                                    (
                                      al_equal(hn, "fxshl") ||
                                      (
                                        al_equal(hn, "fxshr") ||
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
                                                              al_equal(hn, "f64=") ||
                                                              (
                                                                al_equal(hn, "f64<") ||
                                                                (
                                                                  al_equal(hn, "f64>") ||
                                                                  (
                                                                    al_equal(hn, "f64<=") ||
                                                                    (
                                                                      al_equal(hn, "f64>=") ||
                                                                      (
                                                                        al_equal(hn, "eq") ||
                                                                        (
                                                                          al_equal(hn, "equal") ||
                                                                          (
                                                                            al_equal(hn, "null") ||
                                                                            (
                                                                              al_equal(hn, "not") ||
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
                                                                                            al_equal(hn, "cons") ||
                                                                                            (
                                                                                              al_equal(hn, "list") ||
                                                                                              (
                                                                                                al_equal(hn, "vec") ||
                                                                                                (
                                                                                                  al_equal(hn, "len") ||
                                                                                                  (
                                                                                                    al_equal(hn, "cat") ||
                                                                                                    (
                                                                                                      al_equal(hn, "str") ||
                                                                                                      (
                                                                                                        al_equal(hn, "string-downcase") ||
                                                                                                        (
                                                                                                          al_equal(hn, "string-upcase") ||
                                                                                                          (
                                                                                                            al_equal(hn, "reverse") ||
                                                                                                            (al_equal(hn, "append") || (al_equal(hn, "and") || (al_equal(hn, "or") || al_equal(hn, "if"))))
                                                                                                          )
                                                                                                        )
                                                                                                      )
                                                                                                    )
                                                                                                  )
                                                                                                )
                                                                                              )
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Identify built-in core symbols and keywords that remain safe even in scopes with opaque imports. */
export function xafIsCoreSymP(s: unknown): unknown {
  return (
    al_equal(s, "t")
      ? true
      : (
        al_equal(s, "nil")
          ? true
          : (
            al_equal(s, "else")
              ? true
              : (
                al_equal(s, "otherwise")
                  ? true
                  : (
                    al_equal(s, "_")
                      ? true
                      : (
                        ((al_len(s) > 0n) && (al_at(s, 0n) === 58n))
                          ? true
                          : al_or(
                            xafThreadBadHeadP(s),
                            () => al_or(
                              xafIsCoreFnP(s),
                              () => al_or(
                                xafPureOpP(s),
                                () => (
                                  al_equal(s, "f64/") ||
                                  (
                                    al_equal(s, "bytes-concat") ||
                                    (
                                      al_equal(s, "bytes-find-byte") ||
                                      (
                                        al_equal(s, "string-find") ||
                                        (
                                          al_equal(s, "char-code-at") ||
                                          (
                                            al_equal(s, "read-file") ||
                                            (
                                              al_equal(s, "write-file") ||
                                              (
                                                al_equal(s, "map-keys") ||
                                                (
                                                  al_equal(s, "map-len") ||
                                                  (
                                                    al_equal(s, "map-get") ||
                                                    (
                                                      al_equal(s, "map-has") ||
                                                      (
                                                        al_equal(s, "map-put") ||
                                                        (
                                                          al_equal(s, "map-del") ||
                                                          (
                                                            al_equal(s, "make-map") ||
                                                            (
                                                              al_equal(s, "vec-len") ||
                                                              (
                                                                al_equal(s, "vec-ref") ||
                                                                (
                                                                  al_equal(s, "pvecp") ||
                                                                  (
                                                                    al_equal(s, "pvec-empty") ||
                                                                    (
                                                                      al_equal(s, "pvec-len") ||
                                                                      (
                                                                        al_equal(s, "pvec-ref") ||
                                                                        (
                                                                          al_equal(s, "pvec-set") ||
                                                                          (
                                                                            al_equal(s, "pvec-push") ||
                                                                            (
                                                                              al_equal(s, "i64") ||
                                                                              (
                                                                                al_equal(s, "f64") ||
                                                                                (
                                                                                  al_equal(s, "num") ||
                                                                                  (
                                                                                    al_equal(s, "number") ||
                                                                                    (
                                                                                      al_equal(s, "bool") ||
                                                                                      (
                                                                                        al_equal(s, "any") ||
                                                                                        (
                                                                                          al_equal(s, "pvec") ||
                                                                                          (
                                                                                            al_equal(s, "f64-vec") ||
                                                                                            (
                                                                                              al_equal(s, "i64-vec") ||
                                                                                              (al_equal(s, "f32-vec") || (al_equal(s, "i32-vec") || al_equal(s, "u8-vec")))
                                                                                            )
                                                                                          )
                                                                                        )
                                                                                      )
                                                                                    )
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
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

/** Reject template symbols that module qualification or opaque imports could rebind at expansion time. */
export function xafTmplSymModUnsafeP(sym_2: unknown, fctx: unknown): unknown {
  if (((fctx === null) || (sym_2 === null))) {
    return null;
  } else {
    const sl = xafFindLastSlash(sym_2, al_wrap((al_len(sym_2) - 1n)));
    if (((sl > 0n) &&
      (!(al_equal(sym_2, "/"))) &&
      (!(al_equal(sym_2, "fx/"))) &&
      (!(al_equal(sym_2, "f64/"))))) {
      return al_bool((al_at(fctx, 6n)).has(al_sub(sym_2, 0n, sl)));
    } else {
      const modLocals = al_at(fctx, 4n);
      const impSyms = al_at(fctx, 5n);
      const hasOpaque = al_at(fctx, 7n);
      const fileTopdefs = al_at(fctx, 8n);
      return (
        ((!(modLocals === null)) && modLocals.has(sym_2))
          ? true
          : (
            impSyms.has(sym_2)
              ? true
              : (
                al_truthy(hasOpaque)
                  ? (al_bool((!al_truthy(xafIsCoreSymP(sym_2)))) && al_bool((!fileTopdefs.has(sym_2))))
                  : null
              )
          )
      );
    }
  }
}

/** Reject literal binders in templates or `when-let` that would shadow module-local or imported symbols. */
export function xafBinderModUnsafeP(v: unknown, fctx: unknown): unknown {
  if (((fctx === null) || (v === null))) {
    return null;
  } else {
    const modLocals = al_at(fctx, 4n);
    const impSyms = al_at(fctx, 5n);
    const hasOpaque = al_at(fctx, 7n);
    return (
      al_truthy(hasOpaque)
        ? hasOpaque
        : ((al_bool((!(modLocals === null))) && al_bool(modLocals.has(v))) || al_bool(impSyms.has(v)))
    );
  }
}

/** Check that all sub-patterns in a list avoid module-unsafe binder shadowing. */
export function xafPatBindersModOkItems(items: unknown, fctx: unknown): unknown {
  if ((items === null)) {
    return true;
  } else if (al_truthy(xafPatBindersModOkP(xafItemNode(head(items)), fctx))) {
    return xafPatBindersModOkItems(tail(items), fctx);
  } else {
    return null;
  }
}

/** Verify a `match` pattern binds no symbol that collides with module-local or imported names. */
export function xafPatBindersModOkP(patNd: unknown, fctx: unknown): unknown {
  if ((fctx === null)) {
    return true;
  } else {
    const k = al_at(patNd, 0n);
    if (al_eq(k, sym("atom"))) {
      if (al_truthy(xafIsSymNode(patNd))) {
        const low = al_at(patNd, 2n);
        if ((al_equal(low, "_") ||
          al_equal(low, "nil") ||
          al_equal(low, "t") ||
          ((al_len(low) > 0n) && (al_at(low, 0n) === 58n)))) {
          return true;
        } else {
          return al_bool((!(al_truthy(xafBinderModUnsafeP(low, fctx)))));
        }
      } else {
        return true;
      }
    } else if (al_eq(k, sym("quote"))) {
      return true;
    } else if (al_eq(k, sym("vec"))) {
      return xafPatBindersModOkItems(al_at(patNd, 1n), fctx);
    } else if (al_eq(k, sym("dot"))) {
      return (
        al_truthy(xafPatBindersModOkItems(al_at(patNd, 1n), fctx))
          ? xafPatBindersModOkP(xafItemNode(al_at(patNd, 2n)), fctx)
          : null
      );
    } else if (al_eq(k, sym("list"))) {
      const items = al_at(patNd, 1n);
      if (((items === null) || al_equal(xafSymLow(xafItemNode(head(items))), "quote"))) {
        return true;
      } else {
        return xafPatBindersModOkItems(tail(items), fctx);
      }
    } else {
      return true;
    }
  }
}

/** Check that every argument item in a call is provably side-effect-free. */
export function xafExprPureItemsP(items: unknown, bound: unknown, fctx: unknown): unknown {
  if ((items === null)) {
    return true;
  } else if (al_truthy(xafExprPureP(xafItemNode(head(items)), bound, fctx))) {
    return xafExprPureItemsP(tail(items), bound, fctx);
  } else {
    return null;
  }
}

/** Determine if an expression is provably pure so duplicating it across repeated macro parameters preserves semantics. */
export function xafExprPureP(nd: unknown, bound: unknown, fctx: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return true;
  } else if (al_eq(k, sym("quote"))) {
    return al_equal(al_at(nd, 1n), "'");
  } else if (al_eq(k, sym("vec"))) {
    return true;
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return null;
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if ((hn === null)) {
        return null;
      } else if (al_equal(hn, "quote")) {
        return xafCoreUnshadowedP("quote", bound, fctx);
      } else if ((al_truthy(xafPureOpP(hn)) &&
        al_truthy(xafCoreUnshadowedP(hn, bound, fctx)) &&
        (!(al_truthy(xafIsUserMacP(hn, bound)))))) {
        return xafExprPureItemsP(tail(items), bound, fctx);
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Add all pattern-bound variables across a list of sub-patterns to the lexical bound map. */
export function xafBindPatVarsItems(items: unknown, bound: unknown): unknown {
  if ((items === null)) {
    return bound;
  } else {
    return xafBindPatVarsItems(tail(items), xafBindPatVars(xafItemNode(head(items)), bound));
  }
}

/** Collect variables bound by a `match` pattern into the lexical scope map. */
export function xafBindPatVars(patNd: unknown, bound: unknown): unknown {
  const k = al_at(patNd, 0n);
  if (al_eq(k, sym("atom"))) {
    if (al_truthy(xafIsSymNode(patNd))) {
      const low = al_at(patNd, 2n);
      if ((al_equal(low, "_") || al_equal(low, "nil") || ((al_len(low) > 0n) && (al_at(low, 0n) === 58n)))) {
        return bound;
      } else {
        return mapPut(bound, low, true);
      }
    } else {
      return bound;
    }
  } else if (al_eq(k, sym("quote"))) {
    return bound;
  } else if (al_eq(k, sym("vec"))) {
    return xafBindPatVarsItems(al_at(patNd, 1n), bound);
  } else if (al_eq(k, sym("dot"))) {
    return xafBindPatVars(xafItemNode(al_at(patNd, 2n)), xafBindPatVarsItems(al_at(patNd, 1n), bound));
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(patNd, 1n);
    if ((items === null)) {
      return bound;
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        return bound;
      } else {
        return xafBindPatVarsItems(tail(items), bound);
      }
    }
  } else {
    return bound;
  }
}

/**
 * Scope definition & macro harvesting for Tier 1 and Tier 2
 * Extract the type or field name from either a plain symbol or parameterized `(Name T...)` header.
 */
export function xafTypeHdrName(nd: unknown): unknown {
  if (al_truthy(xafIsSymNode(nd))) {
    return al_at(nd, 2n);
  } else if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
    return xafSymLow(xafItemNode(head(al_at(nd, 1n))));
  } else {
    return null;
  }
}

/**
 * Resolve one generic header element to its type variable: bare `a` or constrained `(a Ord Show)`.
 * Returns nil for `!`-prefixed effect variables and anything that is not a type variable.
 */
// local
function xafTparamName(pn: unknown): unknown {
  const snd = (al_truthy(xafIsSymNode(pn)) ? pn : ((al_eq(al_at(pn, 0n), sym("list")) && pairp(al_at(pn, 1n))) ? (() => {
    const h = xafItemNode(head(al_at(pn, 1n)));
    if (al_truthy(xafIsSymNode(h))) {
      return h;
    } else {
      return null;
    }
  })() : null));
  if ((snd === null)) {
    return null;
  } else {
    const s = al_at(snd, 2n);
    if (((al_len(s) > 0n) && (!(al_at(s, 0n) === 33n)))) {
      return s;
    } else {
      return null;
    }
  }
}

/** Collect value type parameter names from a header list, skipping `!`-prefixed effect variables. */
export function xafBindTparamsMap(pitems: unknown, bmap: unknown): unknown {
  if ((pitems === null)) {
    return bmap;
  } else {
    const nm = xafTparamName(xafItemNode(head(pitems)));
    if ((nm === null)) {
      return xafBindTparamsMap(tail(pitems), bmap);
    } else {
      return xafBindTparamsMap(tail(pitems), mapPut(bmap, nm, true));
    }
  }
}

/** Collect generic value type parameter names from a parameterized `def`/`struct`/`data` header (excluding `!e` effect vars). */
export function xafTypeHdrTparams(nd: unknown): unknown {
  if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)) && pairp(tail(al_at(nd, 1n))))) {
    return xafBindTparamsMap(tail(al_at(nd, 1n)), new Map());
  } else {
    return new Map();
  }
}

/** Recognize built-in, `!Type`, compound, or type-parameter annotations in struct field specs. */
export function xafIsBuiltinTypeNodeP(nd: unknown, tparams: unknown): unknown {
  if (al_eq(al_at(nd, 0n), sym("list"))) {
    return true;
  } else if (al_truthy(xafIsSymNode(nd))) {
    const s = al_at(nd, 2n);
    return (
      al_bool(tparams.has(s)) ||
      (
        (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n))) ||
        (
          al_equal(s, "int") ||
          (
            al_equal(s, "i64") ||
            (
              al_equal(s, "f64") ||
              (
                al_equal(s, "num") ||
                (
                  al_equal(s, "number") ||
                  (
                    al_equal(s, "str") ||
                    (
                      al_equal(s, "string") ||
                      (
                        al_equal(s, "bool") ||
                        (
                          al_equal(s, "any") ||
                          (
                            al_equal(s, "list") ||
                            (
                              al_equal(s, "vec") ||
                              (
                                al_equal(s, "pvec") ||
                                (
                                  al_equal(s, "map") ||
                                  (
                                    al_equal(s, "pair") ||
                                    (
                                      al_equal(s, "tuple") ||
                                      (
                                        al_equal(s, "future") ||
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
                                                    al_equal(s, "bytes") ||
                                                    (
                                                      al_equal(s, "chan") ||
                                                      (al_equal(s, "pid") || (al_equal(s, "symbol") || (al_equal(s, "sym") || al_equal(s, "fn"))))
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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
  } else {
    return null;
  }
}

/** Register generated `struct-field` accessor and `struct-with-field` updater names in topdefs. */
export function xafAddStructField(sname: unknown, fn: unknown, topdefs: unknown): unknown {
  if ((fn === null)) {
    return topdefs;
  } else {
    return mapPut(mapPut(topdefs, (sname + "-" + fn), true), (sname + "-with-" + fn), true);
  }
}

/** Register field accessors/updaters for every field spec in a `struct` definition. */
export function xafAddStructTopdefs(sname: unknown, fields: unknown, topdefs: unknown): unknown {
  if ((fields === null)) {
    return topdefs;
  } else {
    const fnd = xafItemNode(head(fields));
    const fn = xafTypeHdrName(fnd);
    return xafAddStructTopdefs(sname, tail(fields), xafAddStructField(sname, fn, topdefs));
  }
}

/** Register constructor, predicate, and field helpers generated by a `struct`/`defstruct` form. */
export function xafAddStructFormDefs(sn: unknown, hdrNd: unknown, r2: unknown, topdefs: unknown): unknown {
  const t1 = mapPut(mapPut(mapPut(topdefs, sn, true), ("make-" + sn), true), (sn + "-p"), true);
  if ((r2 === null)) {
    return t1;
  } else if (((tail(r2) === null) && al_eq(al_at(xafItemNode(head(r2)), 0n), sym("list")))) {
    const f0its = al_at(xafItemNode(head(r2)), 1n);
    if ((f0its === null)) {
      return t1;
    } else if (al_eq(al_at(xafItemNode(head(f0its)), 0n), sym("list"))) {
      return xafAddStructTopdefs(sn, f0its, t1);
    } else if ((!(xafListLen(f0its) === 2n))) {
      return xafAddStructTopdefs(sn, f0its, t1);
    } else {
      const tparams = xafTypeHdrTparams(hdrNd);
      const a0 = xafSymLow(xafItemNode(head(f0its)));
      const bNd = xafItemNode(head(tail(f0its)));
      const t2 = xafAddStructField(sn, a0, t1);
      if (al_truthy(xafIsBuiltinTypeNodeP(bNd, tparams))) {
        return t2;
      } else {
        return xafAddStructField(sn, xafSymLow(bNd), t2);
      }
    }
  } else {
    return xafAddStructTopdefs(sn, r2, t1);
  }
}

/** Register field accessor names generated for an ADT variant's payload fields. */
export function xafAddDataVarFields(vname: unknown, fspecs: unknown, topdefs: unknown): unknown {
  if ((fspecs === null)) {
    return topdefs;
  } else {
    const fnd = xafItemNode(head(fspecs));
    const fn = xafTypeHdrName(fnd);
    return xafAddDataVarFields(vname, tail(fspecs), ((fn === null) ? topdefs : mapPut(topdefs, (vname + "-" + fn), true)));
  }
}

/** Register constructors, predicates, and field accessors for every variant of a `data` definition. */
export function xafAddDataTopdefs(vars: unknown, topdefs: unknown): unknown {
  if ((vars === null)) {
    return topdefs;
  } else {
    const vnd = xafItemNode(head(vars));
    const vn = xafTypeHdrName(vnd);
    if ((vn === null)) {
      return xafAddDataTopdefs(tail(vars), topdefs);
    } else {
      const t1 = mapPut(mapPut(topdefs, vn, true), (vn + "-p"), true);
      const t2 = (
        (al_eq(al_at(vnd, 0n), sym("list")) && pairp(tail(al_at(vnd, 1n))))
          ? xafAddDataVarFields(vn, tail(al_at(vnd, 1n)), t1)
          : t1
      );
      return xafAddDataTopdefs(tail(vars), t2);
    }
  }
}

/** Harvest all top-level/module value definitions and macro occurrence counts for shadowing checks. */
export function xafCollectScopeDefs(items: unknown, topdefs: unknown, mcnts: unknown): unknown {
  if ((items === null)) {
    return [topdefs, mcnts];
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "defmacro") && pairp(tail(xs)))) {
        const mn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((mn === null)) {
          return xafCollectScopeDefs(tail(items), topdefs, mcnts);
        } else {
          return xafCollectScopeDefs(tail(items), topdefs, mapPut(mcnts, mn, al_wrap((al_map_get_or(mcnts, mn, 0n) + 1n))));
        }
      } else if ((al_truthy(xafDefunHeadP(hn)) && pairp(tail(xs)))) {
        const fn = xafTypeHdrName(xafItemNode(head(tail(xs))));
        return xafCollectScopeDefs(tail(items), ((fn === null) ? topdefs : mapPut(topdefs, fn, true)), mcnts);
      } else if ((al_equal(hn, "defvar") && pairp(tail(xs)))) {
        const fn = xafSymLow(xafItemNode(head(tail(xs))));
        return xafCollectScopeDefs(tail(items), ((fn === null) ? topdefs : mapPut(topdefs, fn, true)), mcnts);
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) && pairp(tail(xs)))) {
        const hdrNd = xafItemNode(head(tail(xs)));
        const sn = xafTypeHdrName(hdrNd);
        const t2 = ((sn === null) ? topdefs : xafAddStructFormDefs(sn, hdrNd, tail(tail(xs)), topdefs));
        return xafCollectScopeDefs(tail(items), t2, mcnts);
      } else if ((al_equal(hn, "data") && pairp(tail(xs)))) {
        const dn = xafTypeHdrName(xafItemNode(head(tail(xs))));
        const t1 = ((dn === null) ? topdefs : mapPut(mapPut(topdefs, dn, true), (dn + "-p"), true));
        const t2 = xafAddDataTopdefs(tail(tail(xs)), t1);
        return xafCollectScopeDefs(tail(items), t2, mcnts);
      } else if ((al_equal(hn, "type") && pairp(tail(xs)))) {
        const tn = xafTypeHdrName(xafItemNode(head(tail(xs))));
        return xafCollectScopeDefs(tail(items), ((tn === null) ? topdefs : mapPut(topdefs, tn, true)), mcnts);
      } else {
        return xafCollectScopeDefs(tail(items), topdefs, mcnts);
      }
    } else {
      return xafCollectScopeDefs(tail(items), topdefs, mcnts);
    }
  }
}

/** Insert a list of string keys into a HAMT map with value `t`. */
export function xafPutStrList(ks: XafStrList, m: XafStrSet): XafStrSet {
  if ((ks === null)) {
    return m;
  } else {
    return xafPutStrList(tail(ks), mapPut(m, head(ks), true));
  }
}

/** Return the canonical list of macro names exported by standard `lib/macros.aln`. */
export function xafMacrosExportsList(): XafStrList {
  return [
    "when",
    "unless",
    "if-let",
    "when-let",
    "->",
    "doto",
    "let-ok",
    "cond-let",
    "some->",
    "as->",
    "cond->",
    "and-let*",
    "let-result",
    "let-some",
    "newtype",
    "do-with"
  ];
}

/** Validate a module alias or `:only` symbol name (non-keyword, non-cap, unqualified). */
export function xafValidAliasSymP(low: unknown): unknown {
  return (
    al_bool((!(low === null))) &&
    (
      al_bool((al_len(low) > 0n)) &&
      (
        al_bool((!(al_at(low, 0n) === 58n))) &&
        (al_bool((!(al_at(low, 0n) === 33n))) && al_bool((bytesFindByte(low, 0n, 47n) < 0n)))
      )
    )
  );
}

/** Parse the symbol list following `:only` in an `(import ...)` form. */
export function xafParseOnlySyms(items: unknown, acc: unknown, ks: unknown): unknown {
  if ((items === null)) {
    return [true, acc, reverse(ks)];
  } else {
    const s = xafSymLow(xafItemNode(head(items)));
    if (((!(s === null)) && al_truthy(xafValidAliasSymP(s)))) {
      return xafParseOnlySyms(tail(items), mapPut(acc, s, true), cons(s, ks));
    } else {
      return [null, null, null];
    }
  }
}

/** Parse `:as` and `:only` options on an `(import ...)` form, failing closed on unknown options. */
export function xafParseMacrosImpOpts(opts: unknown, alias: unknown, onlymap: unknown, onlykeys: unknown, hasOnly: unknown): unknown {
  if ((opts === null)) {
    return [true, alias, onlymap, onlykeys, hasOnly];
  } else {
    const kw = xafSymLow(xafItemNode(head(opts)));
    if (al_equal(kw, ":as")) {
      if (((!(alias === null)) || (tail(opts) === null))) {
        return [null, null, null, null, null];
      } else {
        const al = xafSymLow(xafItemNode(head(tail(opts))));
        if ((!al_truthy(xafValidAliasSymP(al)))) {
          return [null, null, null, null, null];
        } else {
          return xafParseMacrosImpOpts(tail(tail(opts)), al, onlymap, onlykeys, hasOnly);
        }
      }
    } else if (al_equal(kw, ":only")) {
      if ((al_truthy(hasOnly) || (tail(opts) === null))) {
        return [null, null, null, null, null];
      } else {
        const ond = xafItemNode(head(tail(opts)));
        if ((!(al_eq(al_at(ond, 0n), sym("list"))))) {
          return [null, null, null, null, null];
        } else {
          const [ok, om, oks] = xafParseOnlySyms(al_at(ond, 1n), new Map(), null);
          if ((ok === null)) {
            return [null, null, null, null, null];
          } else {
            return xafParseMacrosImpOpts(tail(tail(opts)), alias, om, oks, true);
          }
        }
      }
    } else {
      return [null, null, null, null, null];
    }
  }
}

/** Extract the `:as` alias symbol from an import option list, if present. */
export function xafFindImpAlias(opts: unknown): unknown {
  if ((opts === null)) {
    return null;
  } else {
    const kw = xafSymLow(xafItemNode(head(opts)));
    if ((al_equal(kw, ":as") && pairp(tail(opts)))) {
      return xafSymLow(xafItemNode(head(tail(opts))));
    } else {
      return xafFindImpAlias(tail(opts));
    }
  }
}

/** Detect module alias collisions across imports so Tier 1 folding never emits an ambiguous prefix. */
export function xafCollectAliasConflicts(items: unknown, mmods: unknown, amap: unknown): unknown {
  if ((items === null)) {
    return amap;
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "import") && pairp(tail(xs)))) {
        const modn = xafSymLow(xafItemNode(head(tail(xs))));
        if ((modn === null)) {
          return xafCollectAliasConflicts(tail(items), mmods, amap);
        } else {
          const al0 = xafFindImpAlias(tail(tail(xs)));
          const al = ((al0 === null) ? modn : al0);
          const prev = amap.get(al);
          const val = ((mmods.has(al) && (!(al_equal(al, modn)))) ? "__conflict__" : (((!(prev === null)) && (!(al_equal(prev, modn)))) ? "__conflict__" : modn));
          return xafCollectAliasConflicts(tail(items), mmods, mapPut(amap, al, val));
        }
      } else {
        return xafCollectAliasConflicts(tail(items), mmods, amap);
      }
    } else {
      return xafCollectAliasConflicts(tail(items), mmods, amap);
    }
  }
}

/** Activate a Tier 1 macro (`when`/`unless`/`when-let`/`if-let`) in the fold table unless shadowed or filtered. */
export function xafT1PutIfAllowed(t1Map: XafStrMap, cname: string, pfx: string, onlymap: unknown, hasOnly: unknown, impSyms: XafStrSet, alias: unknown): XafStrMap {
  if ((t1Map.has(cname) ||
    ((alias === null) && impSyms.has(cname)) ||
    (al_truthy(hasOnly) && (onlymap.get(cname) === null)))) {
    return t1Map;
  } else {
    return mapPut(t1Map, cname, (pfx + cname));
  }
}

/** Update the fold context in source order upon encountering an `(import ...)` form. */
export function xafApplyImportToFctx(nd: unknown, fctx: unknown, mmods: unknown, modExports: unknown, aconf: unknown): unknown {
  if (((fctx === null) || (!(al_eq(al_at(nd, 0n), sym("list")))))) {
    return fctx;
  } else {
    const xs = al_at(nd, 1n);
    if (((xs === null) ||
      (tail(xs) === null) ||
      (!(al_equal(xafSymLow(xafItemNode(head(xs))), "import"))))) {
      return fctx;
    } else {
      const t1Map = al_at(fctx, 0n);
      const t2List = al_at(fctx, 1n);
      const topdefs = al_at(fctx, 2n);
      const mcnts = al_at(fctx, 3n);
      const modLocals = al_at(fctx, 4n);
      const impSyms = al_at(fctx, 5n);
      const impAliases = al_at(fctx, 6n);
      const hasOpaque = al_at(fctx, 7n);
      const fileTopdefs = al_at(fctx, 8n);
      const modn = xafSymLow(xafItemNode(head(tail(xs))));
      if ((modn === null)) {
        return [t1Map, t2List, topdefs, mcnts, modLocals, impSyms, impAliases, true, fileTopdefs];
      } else {
        const [ok, alias, onlymap, onlykeys, hasOnly] = xafParseMacrosImpOpts(tail(tail(xs)), null, null, null, null);
        if ((ok === null)) {
          const al0 = xafFindImpAlias(tail(tail(xs)));
          const aliases2 = ((al0 === null) ? impAliases : mapPut(impAliases, al0, true));
          return [t1Map, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, true, fileTopdefs];
        } else {
          const aliases2 = ((alias === null) ? impAliases : mapPut(impAliases, alias, true));
          const isLocalMod = al_bool(modExports.has(modn));
          const isStdMacros = (
            al_equal(modn, "macros") &&
            (al_bool((!mmods.has("macros"))) && al_bool((!al_truthy(isLocalMod))))
          );
          const t1New = (
            (al_truthy(isStdMacros) && ((alias === null) || al_equal(aconf.get(alias), "macros")))
              ? (() => {
                const pfx = ((alias === null) ? "" : (alias + "/"));
                const m1 = xafT1PutIfAllowed(t1Map, "when", pfx, onlymap, hasOnly, impSyms, alias);
                const m2 = xafT1PutIfAllowed(m1, "unless", pfx, onlymap, hasOnly, impSyms, alias);
                const m3 = xafT1PutIfAllowed(m2, "when-let", pfx, onlymap, hasOnly, impSyms, alias);
                const m4 = xafT1PutIfAllowed(m3, "if-let", pfx, onlymap, hasOnly, impSyms, alias);
                return m4;
              })()
              : t1Map
          );
          if ((!(alias === null))) {
            return [t1New, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, hasOpaque, fileTopdefs];
          } else if (al_truthy(hasOnly)) {
            return [
              t1New,
              t2List,
              topdefs,
              mcnts,
              modLocals,
              xafPutStrList(onlykeys, impSyms),
              aliases2,
              hasOpaque,
              fileTopdefs
            ];
          } else if (al_truthy(isLocalMod)) {
            return [
              t1New,
              t2List,
              topdefs,
              mcnts,
              modLocals,
              xafPutStrList(modExports.get(modn), impSyms),
              aliases2,
              hasOpaque,
              fileTopdefs
            ];
          } else if (al_truthy(isStdMacros)) {
            return [
              t1New,
              t2List,
              topdefs,
              mcnts,
              modLocals,
              xafPutStrList(xafMacrosExportsList(), impSyms),
              aliases2,
              hasOpaque,
              fileTopdefs
            ];
          } else {
            return [t1New, t2List, topdefs, mcnts, modLocals, impSyms, aliases2, true, fileTopdefs];
          }
        }
      }
    }
  }
}

/** Check whether a head symbol matches any currently active Tier 1 macro name (bare or aliased). */
export function xafT1UsesNameP(t1Map: XafStrMap, nm: string): boolean {
  return (
    al_equal(t1Map.get("when"), nm) ||
    (
      al_equal(t1Map.get("unless"), nm) ||
      (al_equal(t1Map.get("when-let"), nm) || al_equal(t1Map.get("if-let"), nm))
    )
  );
}

/** Test whether a list head is an active Tier 1 macro in the current lexical scope. */
export function xafIsT1ActiveHeadP(hn: unknown, bound: unknown): unknown {
  const fctx = bound.get("__xaf_fold_ctx__");
  if (((fctx === null) || (hn === null))) {
    return null;
  } else {
    return xafT1UsesNameP(al_at(fctx, 0n), hn);
  }
}

/** Resolve the emitted name for a Tier 1 macro if imported and unshadowed in the current scope. */
export function xafT1Target(cname: unknown, bound: unknown, fctx: unknown): unknown {
  const target = (al_at(fctx, 0n)).get(cname);
  if ((target === null)) {
    return null;
  } else if (al_truthy(xafCoreUnshadowedP(target, bound, fctx))) {
    return target;
  } else {
    return null;
  }
}

/**
 * Tier 2 harvesting: validate pure quasiquote template macros
 * Check string membership in a list (used for gensym scope tracking).
 */
export function xafListMemStr(xs: XafStrList, s: string): boolean {
  return xafAnyP(xs, ((x) => {
    return al_equal(x, s);
  }));
}

/** Reject special forms, contracts, and proof directives as Tier 2 foldable macro names. */
export function xafT2ReservedNameP(nm: unknown): unknown {
  return al_or(
    xafThreadBadHeadP(nm),
    () => (
      al_equal(nm, "requires") ||
      (
        al_equal(nm, "ensures") ||
        (
          al_equal(nm, "decreases") ||
          (
            al_equal(nm, "invariant") ||
            (
              al_equal(nm, "law") ||
              (
                al_equal(nm, "bidi-law") ||
                (al_equal(nm, "verify-theorem") || (al_equal(nm, "nil") || al_equal(nm, "t")))
              )
            )
          )
        )
      )
    )
  );
}

/** Validate a Tier 2 macro's parameter list (unique plain binders, no `&rest` or `#` suffix). */
export function xafT2ParseParams(pitems: unknown, seen: unknown, acc: unknown): unknown {
  if ((pitems === null)) {
    if ((acc === null)) {
      return [null, null, null];
    } else {
      return [true, reverse(acc), seen];
    }
  } else {
    const pnd = xafItemNode(head(pitems));
    if ((!al_truthy(xafIsSymNode(pnd)))) {
      return [null, null, null];
    } else {
      const low = al_at(pnd, 2n);
      if (((!al_truthy(xafValidMacroBinderP(low))) ||
        al_truthy(xafHasTrailingHashP(low)) ||
        seen.has(low))) {
        return [null, null, null];
      } else {
        return xafT2ParseParams(tail(pitems), mapPut(seen, low, true), cons(low, acc));
      }
    }
  }
}

/** Check that all items inside a quoted list literal in a template contain no unquotes or `#` symbols. */
export function xafT2QuoteLiteralOkItems(items: readonly (readonly unknown[])[]): boolean {
  return xafAllP(items, ((it) => {
    return xafT2QuoteLiteralOkP(xafItemNode(it));
  }));
}

/** Verify a quoted datum inside a Tier 2 template is a pure constant without unquotes or gensym suffixes. */
export function xafT2QuoteLiteralOkP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return al_bool((!al_truthy(xafHasTrailingHashNodeP(nd))));
  } else if (al_eq(k, sym("quote"))) {
    return (al_equal(al_at(nd, 1n), "'") ? xafT2QuoteLiteralOkP(xafItemNode(al_at(nd, 2n))) : null);
  } else if (al_eq(k, sym("list"))) {
    return (
      (!al_truthy(xafIsUnqSpliceP(nd)))
        ? (
          (!al_truthy(xafIsAnyQqP(nd)))
            ? ((xafUnqInner(nd) === null) ? xafT2QuoteLiteralOkItems(al_at(nd, 1n)) : null)
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Validate `let`/`let*` bindings in a Tier 2 template, tracking in-scope auto-gensyms and module safety. */
export function xafT2ValidateLetBnds(bitems: unknown, pset: unknown, gsScope: unknown, seqP: unknown, used: unknown, seenLhs: unknown, newGs: unknown, fctx: unknown): unknown {
  if ((bitems === null)) {
    return [true, used, (al_truthy(seqP) ? gsScope : xafAppend(newGs, gsScope))];
  } else {
    const bnd = xafItemNode(head(bitems));
    if (((!(al_eq(al_at(bnd, 0n), sym("list")))) || (!(xafListLen(al_at(bnd, 1n)) === 2n)))) {
      return [null, null, null];
    } else {
      const lhs = xafItemNode(head(al_at(bnd, 1n)));
      const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
      const [ok1, u1] = xafT2ValidateTmpl(rhs, pset, gsScope, used, fctx);
      if ((ok1 === null)) {
        return [null, null, null];
      } else if (al_truthy(xafIsGsNodeP(lhs))) {
        const gs = al_at(lhs, 2n);
        if ((al_truthy(xafListMemStr(gsScope, gs)) || al_truthy(xafListMemStr(seenLhs, gs)))) {
          return [null, null, null];
        } else {
          return xafT2ValidateLetBnds(tail(bitems), pset, (al_truthy(seqP) ? cons(gs, gsScope) : gsScope), seqP, u1, cons(gs, seenLhs), cons(gs, newGs), fctx);
        }
      } else {
        const [ok2, u2] = xafT2ValidateBinderNode(lhs, pset, gsScope, u1, fctx);
        if ((ok2 === null)) {
          return [null, null, null];
        } else {
          return xafT2ValidateLetBnds(tail(bitems), pset, gsScope, seqP, u2, seenLhs, newGs, fctx);
        }
      }
    }
  }
}

/** Verify that a list of CST items inside a Tier-2 static type position is static and module-safe. */
export function xafT2StaticTypeItemsOkP(items: unknown, fctx: unknown): unknown {
  if ((items === null)) {
    return true;
  } else if (al_truthy(xafT2StaticTypeOkP(xafItemNode(head(items)), fctx))) {
    return xafT2StaticTypeItemsOkP(tail(items), fctx);
  } else {
    return null;
  }
}

/**
 * Verify that a Tier-2 template static type CST node (lambda return type or typed binder annotation)
 * is purely static (no `,`, `,@`, `` ` ``, `'`, `(quote ...)`, or `x#`) and has no module-unsafe symbols.
 */
export function xafT2StaticTypeOkP(nd: unknown, fctx: unknown): unknown {
  if ((!(xafUnqInner(nd) === null))) {
    return null;
  } else if (al_truthy(xafIsUnqSpliceP(nd))) {
    return null;
  } else if (al_truthy(xafIsAnyQqP(nd))) {
    return null;
  } else if (al_truthy(xafHasTrailingHashNodeP(nd))) {
    return null;
  } else if (al_eq(al_at(nd, 0n), sym("quote"))) {
    return null;
  } else if (al_eq(al_at(nd, 0n), sym("atom"))) {
    if (al_truthy(xafIsSymNode(nd))) {
      return al_bool((!(al_truthy(xafTmplSymModUnsafeP(al_at(nd, 2n), fctx)))));
    } else {
      return true;
    }
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    if (al_equal(xafListHeadLow(nd), "quote")) {
      return null;
    } else {
      return xafT2StaticTypeItemsOkP(al_at(nd, 1n), fctx);
    }
  } else if (al_eq(al_at(nd, 0n), sym("vec"))) {
    return xafT2StaticTypeItemsOkP(al_at(nd, 1n), fctx);
  } else if (al_eq(al_at(nd, 0n), sym("dot"))) {
    return (
      al_truthy(xafT2StaticTypeItemsOkP(al_at(nd, 1n), fctx))
        ? xafT2StaticTypeOkP(xafItemNode(al_at(nd, 2n)), fctx)
        : null
    );
  } else {
    return null;
  }
}

/** Validate a non-gensym, non-&rest Tier-2 binder (unquoted param, plain sym, or typed `(var Type)` with static type). */
// local
function xafT2ValidateBinderNode(nd: unknown, pset: unknown, gsScope: unknown, used: unknown, fctx: unknown): unknown {
  if ((!(xafUnqInner(nd) === null))) {
    return xafT2ValidateTmpl(nd, pset, gsScope, used, fctx);
  } else if (al_truthy(xafIsSymNode(nd))) {
    const bnm = al_at(nd, 2n);
    if ((al_truthy(xafValidMacroBinderP(bnm)) &&
      (!al_truthy(xafHasTrailingHashP(bnm))) &&
      (!(al_truthy(xafBinderModUnsafeP(bnm, fctx)))) &&
      (!(al_truthy(xafTmplSymModUnsafeP(bnm, fctx)))))) {
      return [true, used];
    } else {
      return [null, null];
    }
  } else if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)) && pairp(tail(al_at(nd, 1n))))) {
    const v0 = xafItemNode(head(al_at(nd, 1n)));
    if ((!al_truthy(xafIsSymNode(v0)))) {
      return [null, null];
    } else {
      const bnm = al_at(v0, 2n);
      if ((al_truthy(xafValidMacroBinderP(bnm)) &&
        (!al_truthy(xafHasTrailingHashP(bnm))) &&
        (!(al_truthy(xafBinderModUnsafeP(bnm, fctx)))) &&
        (!(al_truthy(xafTmplSymModUnsafeP(bnm, fctx)))) &&
        al_truthy(xafT2StaticTypeItemsOkP(tail(al_at(nd, 1n)), fctx)))) {
        return [true, used];
      } else {
        return [null, null];
      }
    }
  } else {
    return [null, null];
  }
}

/** Validate `lambda`/`bind` parameter lists in a Tier 2 template for unique gensyms, static typed binders, and trailing `&rest`. */
export function xafT2ValidateSymBinders(vitems: unknown, pset: unknown, gsScope: unknown, used: unknown, seenLhs: unknown, newGs: unknown, fctx: unknown, allowRest: unknown): unknown {
  if ((vitems === null)) {
    return [true, used, xafAppend(newGs, gsScope)];
  } else {
    const vnd = xafItemNode(head(vitems));
    if ((al_truthy(xafIsSymNode(vnd)) && al_equal(al_at(vnd, 2n), "&rest"))) {
      if ((al_truthy(allowRest) && pairp(tail(vitems)) && (tail(tail(vitems)) === null))) {
        return xafT2ValidateSymBinders(tail(vitems), pset, gsScope, used, seenLhs, newGs, fctx, null);
      } else {
        return [null, null, null];
      }
    } else if (al_truthy(xafIsGsNodeP(vnd))) {
      const gs = al_at(vnd, 2n);
      if ((al_truthy(xafListMemStr(gsScope, gs)) || al_truthy(xafListMemStr(seenLhs, gs)))) {
        return [null, null, null];
      } else {
        return xafT2ValidateSymBinders(tail(vitems), pset, gsScope, used, cons(gs, seenLhs), cons(gs, newGs), fctx, allowRest);
      }
    } else {
      const [ok1, u1] = xafT2ValidateBinderNode(vnd, pset, gsScope, used, fctx);
      if ((ok1 === null)) {
        return [null, null, null];
      } else {
        return xafT2ValidateSymBinders(tail(vitems), pset, gsScope, u1, seenLhs, newGs, fctx, allowRest);
      }
    }
  }
}

/** Validate `case` clauses in a Tier 2 template, allowing constant tags or unquoted parameter tags. */
export function xafT2ValidateCaseCls(cls: unknown, pset: unknown, gsScope: unknown, used: unknown, fctx: unknown): unknown {
  if ((cls === null)) {
    return [true, used];
  } else {
    const cnd = xafItemNode(head(cls));
    if (((!(al_eq(al_at(cnd, 0n), sym("list")))) || (al_at(cnd, 1n) === null))) {
      return [null, null];
    } else {
      const tag = xafItemNode(head(al_at(cnd, 1n)));
      const body = tail(al_at(cnd, 1n));
      if ((!(xafUnqInner(tag) === null))) {
        const [okt, ut] = xafT2ValidateTmpl(tag, pset, gsScope, used, fctx);
        if ((okt === null)) {
          return [null, null];
        } else {
          const [okb, ub] = xafT2ValidateItems(body, pset, gsScope, ut, fctx);
          if ((okb === null)) {
            return [null, null];
          } else {
            return xafT2ValidateCaseCls(tail(cls), pset, gsScope, ub, fctx);
          }
        }
      } else if ((!al_truthy(xafT2QuoteLiteralOkP(tag)))) {
        return [null, null];
      } else {
        const [okb, ub] = xafT2ValidateItems(body, pset, gsScope, used, fctx);
        if ((okb === null)) {
          return [null, null];
        } else {
          return xafT2ValidateCaseCls(tail(cls), pset, gsScope, ub, fctx);
        }
      }
    }
  }
}

/** Validate `match`/`recv-match` clauses in a Tier 2 template, checking pattern binder safety. */
export function xafT2ValidateMatchCls(cls: unknown, pset: unknown, gsScope: unknown, used: unknown, fctx: unknown, isRecv: unknown): unknown {
  if ((cls === null)) {
    return [true, used];
  } else {
    const cnd = xafItemNode(head(cls));
    if (((!(al_eq(al_at(cnd, 0n), sym("list")))) ||
      (al_at(cnd, 1n) === null) ||
      (tail(al_at(cnd, 1n)) === null))) {
      return [null, null];
    } else {
      const pat = xafItemNode(head(al_at(cnd, 1n)));
      const rest = tail(al_at(cnd, 1n));
      const isAfter = (
        al_truthy(isRecv)
          ? (
            al_eq(al_at(pat, 0n), sym("list")) &&
            (pairp(al_at(pat, 1n)) && al_equal(xafSymLow(xafItemNode(head(al_at(pat, 1n)))), ":after"))
          )
          : null
      );
      if (((!al_truthy(isAfter)) && (!(al_truthy(xafPatBindersModOkP(pat, fctx)))))) {
        return [null, null];
      } else {
        const [okp, up] = xafT2ValidateTmpl(pat, pset, gsScope, used, fctx);
        if ((okp === null)) {
          return [null, null];
        } else {
          const [okb, ub] = xafT2ValidateItems(rest, pset, gsScope, up, fctx);
          if ((okb === null)) {
            return [null, null];
          } else {
            return xafT2ValidateMatchCls(tail(cls), pset, gsScope, ub, fctx, isRecv);
          }
        }
      }
    }
  }
}

/** Validate every item in a Tier 2 template list and accumulate which macro parameters are referenced. */
export function xafT2ValidateItems(items: unknown, pset: unknown, gsScope: unknown, used: unknown, fctx: unknown): unknown {
  if ((items === null)) {
    return [true, used];
  } else {
    const [ok1, u1] = xafT2ValidateTmpl(xafItemNode(head(items)), pset, gsScope, used, fctx);
    if ((ok1 === null)) {
      return [null, null];
    } else {
      return xafT2ValidateItems(tail(items), pset, gsScope, u1, fctx);
    }
  }
}

/** Certify that a quasiquoted `defmacro` body is a pure, hygienic Tier 2 template safe for anti-unification. */
export function xafT2ValidateTmpl(nd: unknown, pset: unknown, gsScope: unknown, used: unknown, fctx: unknown): unknown {
  if ((al_truthy(xafIsUnqSpliceP(nd)) || al_truthy(xafIsAnyQqP(nd)))) {
    return [null, null];
  } else if ((!(xafUnqInner(nd) === null))) {
    const u = xafUnqInner(nd);
    if ((al_truthy(xafIsSymNode(u)) && pset.has(al_at(u, 2n)))) {
      return [true, mapPut(used, al_at(u, 2n), true)];
    } else {
      return [null, null];
    }
  } else {
    const k = al_at(nd, 0n);
    if (al_eq(k, sym("atom"))) {
      if (al_truthy(xafIsGsNodeP(nd))) {
        if (al_truthy(xafListMemStr(gsScope, al_at(nd, 2n)))) {
          return [true, used];
        } else {
          return [null, null];
        }
      } else if (al_truthy(xafHasTrailingHashNodeP(nd))) {
        return [null, null];
      } else if ((al_truthy(xafIsSymNode(nd)) && al_truthy(xafTmplSymModUnsafeP(al_at(nd, 2n), fctx)))) {
        return [null, null];
      } else {
        return [true, used];
      }
    } else if (al_eq(k, sym("quote"))) {
      if ((al_equal(al_at(nd, 1n), "'") && al_truthy(xafT2QuoteLiteralOkP(xafItemNode(al_at(nd, 2n)))))) {
        return [true, used];
      } else {
        return [null, null];
      }
    } else if (al_eq(k, sym("list"))) {
      const items = al_at(nd, 1n);
      if ((items === null)) {
        return [true, used];
      } else {
        const hd = xafItemNode(head(items));
        const hn = xafSymLow(hd);
        if (al_equal(hn, "quote")) {
          if (((xafListLen(items) === 2n) && al_truthy(xafT2QuoteLiteralOkP(xafItemNode(head(tail(items))))))) {
            return [true, used];
          } else {
            return [null, null];
          }
        } else if (((al_equal(hn, "let") ||
            al_equal(hn, "let*") ||
            (al_equal(hn, "par-let") &&
              (xafListLen(items) >= 3n) &&
              al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")) &&
              al_truthy(xafAllBndsValidP(al_at(xafItemNode(head(tail(items))), 1n))))) &&
          (xafListLen(items) >= 3n) &&
          al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
          const [okb, ub, gs2] = xafT2ValidateLetBnds(al_at(xafItemNode(head(tail(items))), 1n), pset, gsScope, al_equal(hn, "let*"), used, null, null, fctx);
          if ((okb === null)) {
            return [null, null];
          } else {
            return xafT2ValidateItems(tail(tail(items)), pset, gs2, ub, fctx);
          }
        } else if ((al_equal(hn, "lambda") &&
          (xafListLen(items) >= 3n) &&
          al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
          const [okp, up, gs2] = xafT2ValidateSymBinders(al_at(xafItemNode(head(tail(items))), 1n), pset, gsScope, used, null, null, fctx, true);
          if ((okp === null)) {
            return [null, null];
          } else {
            const [lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
            if ((!(al_truthy(xafT2StaticTypeItemsOkP(lhdr, fctx))))) {
              return [null, null];
            } else {
              return xafT2ValidateItems(lbody, pset, gs2, up, fctx);
            }
          }
        } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
          (xafListLen(items) >= 4n) &&
          al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
          const [okpr, upr] = xafT2ValidateTmpl(xafItemNode(nth(2n, items)), pset, gsScope, used, fctx);
          if ((okpr === null)) {
            return [null, null];
          } else {
            const [okv, uv, gs2] = xafT2ValidateSymBinders(al_at(xafItemNode(head(tail(items))), 1n), pset, gsScope, upr, null, null, fctx, null);
            if ((okv === null)) {
              return [null, null];
            } else {
              return xafT2ValidateItems(tail(tail(tail(items))), pset, gs2, uv, fctx);
            }
          }
        } else if ((al_equal(hn, "case") && (xafListLen(items) >= 2n))) {
          const [okk, uk] = xafT2ValidateTmpl(xafItemNode(head(tail(items))), pset, gsScope, used, fctx);
          if ((okk === null)) {
            return [null, null];
          } else {
            return xafT2ValidateCaseCls(tail(tail(items)), pset, gsScope, uk, fctx);
          }
        } else if ((al_equal(hn, "match") && (xafListLen(items) >= 2n))) {
          const [oks, us] = xafT2ValidateTmpl(xafItemNode(head(tail(items))), pset, gsScope, used, fctx);
          if ((oks === null)) {
            return [null, null];
          } else {
            return xafT2ValidateMatchCls(tail(tail(items)), pset, gsScope, us, fctx, null);
          }
        } else if (al_equal(hn, "recv-match")) {
          return xafT2ValidateMatchCls(tail(items), pset, gsScope, used, fctx, true);
        } else {
          return xafT2ValidateItems(items, pset, gsScope, used, fctx);
        }
      }
    } else {
      return [null, null];
    }
  }
}

/** Ensure every declared Tier 2 macro parameter appears at least once in its template. */
export function xafT2AllParamsUsedP(params: unknown, used: unknown): unknown {
  if ((params === null)) {
    return true;
  } else if (used.has(head(params))) {
    return xafT2AllParamsUsedP(tail(params), used);
  } else {
    return null;
  }
}

/**
 * Recognize a bare type-variable symbol valid in a parameterized `impl` constraint list
 * (plain non-builtin, non-keyword, non-`!`, unqualified identifier).
 */
// local
function xafImplTyvarSymP(nd: readonly unknown[]): boolean {
  return (
    al_truthy(xafIsSymNode(nd))
      ? (() => {
        const s = al_at(nd, 2n);
        return (
          al_bool((al_len(s) > 0n)) &&
          (
            al_bool((!(al_at(s, 0n) === 58n))) &&
            (
              al_bool((!(al_at(s, 0n) === 33n))) &&
              (al_bool((bytesFindByte(s, 0n, 47n) < 0n)) && al_bool((!al_truthy(xafIsBuiltinTypeNameP(s)))))
            )
          )
        );
      })()
      : null
  );
}

/** Recognize a trait name symbol inside a `(tyvar Trait ...)` constraint clause. */
// local
function xafImplTraitSymP(nd: readonly unknown[]): boolean {
  return (
    al_truthy(xafIsSymNode(nd))
      ? (() => {
        const s = al_at(nd, 2n);
        return (
          al_bool((al_len(s) > 0n)) &&
          (al_bool((!(al_at(s, 0n) === 58n))) && al_bool((!(al_at(s, 0n) === 33n))))
        );
      })()
      : null
  );
}

/** Check whether one element of an `impl` constraint list is `(tyvar Trait ...)`, a bare tyvar, or an `!e` effect var. */
// local
function xafImplConsElemP(it: readonly unknown[]): boolean {
  const nd = xafItemNode(it);
  if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
    const xs = al_at(nd, 1n);
    return (
      al_truthy(xafImplTyvarSymP(xafItemNode(head(xs))))
        ? xafAllP(tail(xs), ((tIt) => {
          return xafImplTraitSymP(xafItemNode(tIt));
        }))
        : null
    );
  } else if (al_truthy(xafImplTyvarSymP(nd))) {
    return true;
  } else if (al_truthy(xafIsSymNode(nd))) {
    const s = al_at(nd, 2n);
    return (
      al_bool((al_len(s) > 1n)) &&
      (al_bool((al_at(s, 0n) === 33n)) && al_bool((!al_truthy(xafCapSymP(s)))))
    );
  } else {
    return null;
  }
}

/**
 * Recognize the leading constraint list `((a Ord) ...)` (or single bare tyvar `(a)`) of a parameterized `impl`,
 * distinguishing it from concrete `(Trait Type ...)` headers even when the first body form is a macro call.
 */
// local
function xafImplConsShapeP(nd: readonly unknown[]): boolean {
  return (
    al_eq(al_at(nd, 0n), sym("list"))
      ? (
        pairp(al_at(nd, 1n))
          ? (() => {
            const xs = al_at(nd, 1n);
            const x0 = xafItemNode(head(xs));
            return (
              (al_eq(al_at(x0, 0n), sym("list")) || (tail(xs) === null))
                ? xafAllP(xs, ((it) => {
                  return xafImplConsElemP(it);
                }))
                : null
            );
          })()
          : null
      )
      : null
  );
}

/**
 * Split the arguments after `trait` or `impl` into `(values hdr-items member-items)`, keeping
 * `:super <arg>` on `trait` and a leading `<constraints> <trait-app>` pair on parameterized `impl` as header.
 */
// local
function xafSplitTraitImplHdr(hn: string, args: readonly (readonly unknown[])[]): unknown {
  if ((args === null)) {
    return [null, null];
  } else {
    const a0 = head(args);
    const rest = tail(args);
    if ((al_equal(hn, "trait") &&
      pairp(rest) &&
      al_equal(xafSymLow(xafItemNode(head(rest))), ":super") &&
      pairp(tail(rest)))) {
      return [[a0, head(rest), head(tail(rest))], tail(tail(rest))];
    } else if ((al_equal(hn, "impl") &&
      pairp(rest) &&
      al_truthy(xafImplConsShapeP(xafItemNode(a0))) &&
      al_truthy((() => {
        const a1Nd = xafItemNode(head(rest));
        return (
          al_eq(al_at(a1Nd, 0n), sym("list"))
            ? (
              pairp(al_at(a1Nd, 1n))
                ? (
                  pairp(tail(al_at(a1Nd, 1n)))
                    ? (() => {
                      const h1 = xafSymLow(xafItemNode(head(al_at(a1Nd, 1n))));
                      return (al_bool((!(h1 === null))) && al_bool((!al_truthy(xafDefunHeadP(h1)))));
                    })()
                    : null
                )
                : null
            )
            : null
        );
      })()))) {
      return [[a0, head(rest)], tail(rest)];
    } else {
      return [[a0], rest];
    }
  }
}

/**
 * Name bound by one `trait` or `impl` member: the head of a bodyless method declaration, or the
 * defined name of a `def`/`def-`/`defun`/`defun-local` member (plain or parameterized header).
 */
// local
function xafTraitImplMemberName(nd: unknown): unknown {
  if ((!(al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n))))) {
    return null;
  } else {
    const xs = al_at(nd, 1n);
    const hn = xafSymLow(xafItemNode(head(xs)));
    if ((hn === null)) {
      return null;
    } else if (al_truthy(xafDefunHeadP(hn))) {
      if (pairp(tail(xs))) {
        return xafTypeHdrName(xafItemNode(head(tail(xs))));
      } else {
        return null;
      }
    } else {
      return hn;
    }
  }
}

/**
 * Collect the member names declared by every `trait` and defined by every `impl` in a scope,
 * descending into inline modules, so folding never emits a call those methods would capture.
 */
// local
function xafCollectTraitImplDefs(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const nd = xafItemNode(head(items));
    if ((!(al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n))))) {
      return xafCollectTraitImplDefs(tail(items), acc);
    } else {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if ((al_equal(hn, "module") && pairp(tail(xs)))) {
        return xafCollectTraitImplDefs(tail(items), xafCollectTraitImplDefs(tail(tail(xs)), acc));
      } else if ((al_truthy(xafTraitImplHeadP(hn)) && pairp(tail(xs)))) {
        const [_hdr, members] = xafSplitTraitImplHdr(hn, tail(xs));
        return xafCollectTraitImplDefs(tail(items), xafCollectMemberNames(members, acc));
      } else {
        return xafCollectTraitImplDefs(tail(items), acc);
      }
    }
  }
}

/** Fold one trait/impl body into the shadow set, skipping members that declare no name. */
// local
function xafCollectMemberNames(members: unknown, acc: unknown): unknown {
  if ((members === null)) {
    return acc;
  } else {
    const nm = xafTraitImplMemberName(xafItemNode(head(members)));
    return xafCollectMemberNames(tail(members), ((nm === null) ? acc : mapPut(acc, nm, true)));
  }
}

/**
 * Recognize the `trait` and `impl` declaration heads, whose headers and method declarations
 * are never expression sites for rewriting, folding, or discovery.
 */
// local
function xafTraitImplHeadP(name: unknown): unknown {
  return (al_equal(name, "trait") || al_equal(name, "impl"));
}

/** Reject top-level definition forms, quotes, and unquoted heads as Tier 2 template roots. */
export function xafT2BadTmplHeadP(hd: unknown): unknown {
  return (
    (!(xafUnqInner(hd) === null))
      ? true
      : al_or(
        xafIsUnqSpliceP(hd),
        () => al_or(
          xafIsAnyQqP(hd),
          () => al_or(
            xafHasTrailingHashNodeP(hd),
            () => (() => {
              const hn = xafSymLow(hd);
              return (
                al_equal(hn, "def")
                  ? true
                  : (
                    al_equal(hn, "defun")
                      ? true
                      : (
                        al_equal(hn, "def-")
                          ? true
                          : (
                            al_equal(hn, "defun-local")
                              ? true
                              : (
                                al_equal(hn, "defmacro")
                                  ? true
                                  : (
                                    al_equal(hn, "defvar")
                                      ? true
                                      : (
                                        al_equal(hn, "struct")
                                          ? true
                                          : (
                                            al_equal(hn, "defstruct")
                                              ? true
                                              : (
                                                al_equal(hn, "data")
                                                  ? true
                                                  : (
                                                    al_equal(hn, "module")
                                                      ? true
                                                      : (
                                                        al_equal(hn, "import")
                                                          ? true
                                                          : (
                                                            al_equal(hn, "export")
                                                              ? true
                                                              : (
                                                                al_equal(hn, "extern-c")
                                                                  ? true
                                                                  : (
                                                                    al_equal(hn, "export-c")
                                                                      ? true
                                                                      : al_or(
                                                                        xafTraitImplHeadP(hn),
                                                                        () => (
                                                                          al_equal(hn, "quote") ||
                                                                          (al_equal(hn, "quasiquote") || (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")))
                                                                        )
                                                                      )
                                                                  )
                                                              )
                                                          )
                                                      )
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
          )
        )
      )
  );
}

/** Harvest unique, unshadowed pure quasiquote `defmacro` definitions in a scope as Tier 2 fold specs. */
export function xafCollectT2Macros(items: unknown, topdefs: unknown, mcnts: unknown, fctx0: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) &&
      (xafListLen(al_at(nd, 1n)) === 4n) &&
      al_equal(xafListHeadLow(nd), "defmacro"))) {
      const xs = al_at(nd, 1n);
      const mnd = xafItemNode(head(tail(xs)));
      const pnd = xafItemNode(nth(2n, xs));
      const bnd = xafItemNode(nth(3n, xs));
      const mlow = xafSymLow(mnd);
      if (((!(mlow === null)) &&
        al_truthy(xafValidMacroBinderP(mlow)) &&
        (!al_truthy(xafT2ReservedNameP(mlow))) &&
        (mcnts.get(mlow) === 1n) &&
        (topdefs.get(mlow) === null) &&
        al_eq(al_at(pnd, 0n), sym("list")))) {
        const [okp, params, pset] = xafT2ParseParams(al_at(pnd, 1n), new Map(), null);
        const tmpl = (al_truthy(okp) ? xafQqInner(bnd) : null);
        if ((al_truthy(okp) &&
          (!(tmpl === null)) &&
          al_eq(al_at(tmpl, 0n), sym("list")) &&
          pairp(al_at(tmpl, 1n)) &&
          (!(al_truthy(xafT2BadTmplHeadP(xafItemNode(head(al_at(tmpl, 1n))))))))) {
          const [okt, used] = xafT2ValidateTmpl(tmpl, pset, null, new Map(), fctx0);
          if ((al_truthy(okt) && al_truthy(xafT2AllParamsUsedP(params, used)))) {
            return xafCollectT2Macros(tail(items), topdefs, mcnts, fctx0, cons([al_at(mnd, 1n), mlow, params, tmpl, xafDiscTmplFreeSyms(tmpl, new Map(), null)], acc));
          } else {
            return xafCollectT2Macros(tail(items), topdefs, mcnts, fctx0, acc);
          }
        } else {
          return xafCollectT2Macros(tail(items), topdefs, mcnts, fctx0, acc);
        }
      } else {
        return xafCollectT2Macros(tail(items), topdefs, mcnts, fctx0, acc);
      }
    } else {
      return xafCollectT2Macros(tail(items), topdefs, mcnts, fctx0, acc);
    }
  }
}

/** Initialize a scope's fold context with harvested definitions, module-local tables, and Tier 2 macro specs. */
export function xafBuildFoldCtxInit(items: unknown, isMod: unknown, fileTopdefs: unknown): unknown {
  const [topdefs, mcnts] = xafCollectScopeDefs(items, new Map(), new Map());
  const modLocals = (al_truthy(isMod) ? xafPutStrList(mapKeys(mcnts), topdefs) : null);
  const ftd = ((fileTopdefs === null) ? topdefs : fileTopdefs);
  const fctx0 = [new Map(), null, topdefs, mcnts, modLocals, new Map(), new Map(), null, ftd];
  const t2List = xafCollectT2Macros(items, topdefs, mcnts, fctx0, null);
  return [new Map(), t2List, topdefs, mcnts, modLocals, new Map(), new Map(), null, ftd];
}

/**
 * Tier 1 Folding: when, unless, when-let, if-let
 * Check whether a `(progn ...)` branch can be spliced into `when`/`unless`/`when-let` without losing comments.
 */
export function xafPrognUnwrapOkP(nd: unknown, it: unknown, nb: unknown, fctx: unknown): unknown {
  return (
    al_eq(al_at(nd, 0n), sym("list"))
      ? (
        al_equal(xafListHeadLow(nd), "progn")
          ? (
            pairp(tail(al_at(nd, 1n)))
              ? (
                al_truthy(xafCoreUnshadowedP("progn", nb, fctx))
                  ? (
                    al_bool((!(al_truthy(xafItemHasCmtsP(head(al_at(nd, 1n))))))) &&
                    (
                      al_bool((xafStripBlankTriv(al_at(nd, 2n), null) === null)) &&
                      al_bool((al_len(xafItemEol(it)) === 0n))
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

/** Tier 1 fold: rewrite `(if c body nil)` to `when` and `(if c nil body)` to `unless` with shrinkage/comment checks. */
export function xafTryFoldIfT1(nd: unknown, bound: unknown): unknown {
  const fctx = bound.get("__xaf_fold_ctx__");
  if (((fctx === null) ||
    (!(al_eq(al_at(nd, 0n), sym("list")))) ||
    (!(xafListLen(al_at(nd, 1n)) === 4n)))) {
    return [null, nd];
  } else {
    const items = al_at(nd, 1n);
    const hdIt = head(items);
    const cIt = head(tail(items));
    const thnIt = nth(2n, items);
    const elsIt = nth(3n, items);
    const thnNd = xafItemNode(thnIt);
    const elsNd = xafItemNode(elsIt);
    const thnNil = al_equal(xafSymLow(thnNd), "nil");
    const elsNil = al_equal(xafSymLow(elsNd), "nil");
    if (((!(al_equal(xafSymLow(xafItemNode(hdIt)), "if"))) ||
      al_truthy(xafItemHasCmtsP(hdIt)) ||
      (!(al_truthy(xafCoreUnshadowedP("if", bound, fctx)))) ||
      (!(al_truthy(xafCoreUnshadowedP("nil", bound, fctx)))))) {
      return [null, nd];
    } else if ((al_truthy(elsNil) && (!al_truthy(thnNil)))) {
      const tgt = xafT1Target("when", bound, fctx);
      if (((tgt === null) || al_truthy(xafItemHasCmtsP(elsIt)))) {
        return [null, nd];
      } else {
        const bodyIts = (
          al_truthy(xafPrognUnwrapOkP(thnNd, thnIt, bound, fctx))
            ? (() => {
              const pargs = tail(al_at(thnNd, 1n));
              const plead = xafStripBlankTriv(xafItemTriv(thnIt), null);
              if ((plead === null)) {
                return pargs;
              } else {
                return cons(xafPrependTrivToItem(plead, head(pargs)), tail(pargs));
              }
            })()
            : [thnIt]
        );
        const res = xafMkListNode(cons(xafMkSymItem(tgt), cons(cIt, bodyIts)), al_at(nd, 2n));
        if (((xafAstNodeCount(res) < xafAstNodeCount(nd)) &&
          al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(res)))) {
          return [true, res];
        } else {
          return [null, nd];
        }
      }
    } else if ((al_truthy(thnNil) && (!al_truthy(elsNil)))) {
      const tgt = xafT1Target("unless", bound, fctx);
      if (((tgt === null) || al_truthy(xafItemHasCmtsP(thnIt)))) {
        return [null, nd];
      } else {
        const bodyIts = (
          al_truthy(xafPrognUnwrapOkP(elsNd, elsIt, bound, fctx))
            ? (() => {
              const pargs = tail(al_at(elsNd, 1n));
              const plead = xafStripBlankTriv(xafItemTriv(elsIt), null);
              if ((plead === null)) {
                return pargs;
              } else {
                return cons(xafPrependTrivToItem(plead, head(pargs)), tail(pargs));
              }
            })()
            : [elsIt]
        );
        const res = xafMkListNode(cons(xafMkSymItem(tgt), cons(cIt, bodyIts)), al_at(nd, 2n));
        if (((xafAstNodeCount(res) < xafAstNodeCount(nd)) &&
          al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(res)))) {
          return [true, res];
        } else {
          return [null, nd];
        }
      }
    } else {
      return [null, nd];
    }
  }
}

/** Tier 1 fold: rewrite `(let ((v expr)) (if v then else))` to `when-let` or `if-let` when hygiene and comments hold. */
export function xafTryFoldLetT1(nd: unknown, bound: unknown, flags: unknown): unknown {
  const fctx = bound.get("__xaf_fold_ctx__");
  if (((fctx === null) ||
    (!(al_eq(al_at(nd, 0n), sym("list")))) ||
    (!(xafListLen(al_at(nd, 1n)) === 3n)))) {
    return [null, nd];
  } else {
    const items = al_at(nd, 1n);
    const hdIt = head(items);
    const bndsIt = head(tail(items));
    const bodyIt = nth(2n, items);
    const bndsNd = xafItemNode(bndsIt);
    const bodyNd = xafItemNode(bodyIt);
    if (((!(al_equal(xafSymLow(xafItemNode(hdIt)), "let"))) ||
      (!(al_eq(al_at(bndsNd, 0n), sym("list")))) ||
      (!(xafListLen(al_at(bndsNd, 1n)) === 1n)) ||
      (!(al_eq(al_at(bodyNd, 0n), sym("list")))) ||
      (!(xafListLen(al_at(bodyNd, 1n)) === 4n)) ||
      (!(al_equal(xafListHeadLow(bodyNd), "if"))) ||
      al_truthy(xafItemHasCmtsP(hdIt)) ||
      al_truthy(xafItemHasCmtsP(bndsIt)) ||
      (!(xafStripBlankTriv(al_at(bndsNd, 2n), null) === null)) ||
      (al_len(xafItemEol(bodyIt)) > 0n) ||
      (!(xafStripBlankTriv(al_at(bodyNd, 2n), null) === null)) ||
      (!(al_truthy(xafCoreUnshadowedP("let", bound, fctx)))) ||
      (!(al_truthy(xafCoreUnshadowedP("if", bound, fctx)))) ||
      (!(al_truthy(xafCoreUnshadowedP("nil", bound, fctx)))))) {
      return [null, nd];
    } else {
      const bi = head(al_at(bndsNd, 1n));
      const bndNd = xafItemNode(bi);
      const v = xafBndPlainSym(bndNd);
      const ifIts = al_at(bodyNd, 1n);
      const ifHdIt = head(ifIts);
      const condIt = head(tail(ifIts));
      const thnIt = nth(2n, ifIts);
      const elsIt = nth(3n, ifIts);
      const condSym = xafSymLow(xafItemNode(condIt));
      const thnNd = xafItemNode(thnIt);
      const elsNd = xafItemNode(elsIt);
      const thnNil = al_equal(xafSymLow(thnNd), "nil");
      const elsNil = al_equal(xafSymLow(elsNd), "nil");
      if (((v === null) ||
        (!al_truthy(xafValidMacroBinderP(v))) ||
        al_truthy(xafBinderModUnsafeP(v, fctx)) ||
        al_equal(v, "if") ||
        al_equal(v, "let") ||
        (!(al_equal(condSym, v))) ||
        al_truthy(xafItemHasCmtsP(ifHdIt)) ||
        al_truthy(xafItemHasCmtsP(condIt)))) {
        return [null, nd];
      } else {
        const nb = mapPut(bound, v, true);
        const lhsIt = head(al_at(bndNd, 1n));
        const rhsIt = head(tail(al_at(bndNd, 1n)));
        const bodyLead = xafStripBlankTriv(xafItemTriv(bodyIt), null);
        if ((al_truthy(elsNil) && (!al_truthy(thnNil)))) {
          const tgt = xafT1Target("when-let", bound, fctx);
          if (((tgt === null) || al_truthy(xafItemHasCmtsP(elsIt)))) {
            return [null, nd];
          } else {
            const [rchg, rhs2] = xafXformNode(xafItemNode(rhsIt), bound, flags);
            const bi2 = (
              al_truthy(rchg)
                ? xafItemWithNode(bi, xafMkListNode([lhsIt, xafItemWithNode(rhsIt, rhs2)], al_at(bndNd, 2n)))
                : bi
            );
            if (al_truthy(xafPrognUnwrapOkP(thnNd, thnIt, nb, fctx))) {
              const [pchg, pbody2] = xafXformItems(tail(al_at(thnNd, 1n)), nb, flags);
              const lead = xafAppend(bodyLead, xafStripBlankTriv(xafItemTriv(thnIt), null));
              const bIts = ((lead === null) ? pbody2 : cons(xafPrependTrivToItem(lead, head(pbody2)), tail(pbody2)));
              const res = xafMkListNode(cons(xafMkSymItem(tgt), cons(bi2, bIts)), al_at(nd, 2n));
              const postCnt = al_wrap((9n + al_wrap((xafAstNodeCount(xafItemNode(bi2)) + xafAstNodeCountItems(pbody2, 0n)))));
              if (((xafAstNodeCount(res) < postCnt) && al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(res)))) {
                return [true, res];
              } else {
                return [null, nd];
              }
            } else {
              const [tchg, thn2] = xafXformNode(thnNd, nb, flags);
              const thnIt2 = xafPrependTrivToItem(bodyLead, (al_truthy(tchg) ? xafItemWithNode(thnIt, thn2) : thnIt));
              const res = xafMkListNode([xafMkSymItem(tgt), bi2, thnIt2], al_at(nd, 2n));
              const postCnt = al_wrap((7n + al_wrap((xafAstNodeCount(xafItemNode(bi2)) + xafAstNodeCount(thn2)))));
              if (((!(al_equal(xafSymLow(thn2), "nil"))) &&
                (xafAstNodeCount(res) < postCnt) &&
                al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(res)))) {
                return [true, res];
              } else {
                return [null, nd];
              }
            }
          }
        } else if ((!al_truthy(elsNil))) {
          const tgt = xafT1Target("if-let", bound, fctx);
          if (((tgt === null) ||
            al_truthy(xafMentionsSym(elsNd, v)) ||
            al_truthy(xafHasUserMacCallP(elsNd, bound)))) {
            return [null, nd];
          } else {
            const [rchg, rhs2] = xafXformNode(xafItemNode(rhsIt), bound, flags);
            const [tchg, thn2] = xafXformNode(thnNd, nb, flags);
            const [echg, els2] = xafXformNode(elsNd, nb, flags);
            if ((al_equal(xafSymLow(els2), "nil") || al_truthy(xafMentionsSym(els2, v)))) {
              return [null, nd];
            } else {
              const bi2 = (
                al_truthy(rchg)
                  ? xafItemWithNode(bi, xafMkListNode([lhsIt, xafItemWithNode(rhsIt, rhs2)], al_at(bndNd, 2n)))
                  : bi
              );
              const thnIt2 = xafPrependTrivToItem(bodyLead, (al_truthy(tchg) ? xafItemWithNode(thnIt, thn2) : thnIt));
              const elsIt2 = (al_truthy(echg) ? xafItemWithNode(elsIt, els2) : elsIt);
              const res = xafMkListNode([xafMkSymItem(tgt), bi2, thnIt2, elsIt2], al_at(nd, 2n));
              const postCnt = al_wrap((6n + al_wrap((xafAstNodeCount(xafItemNode(bi2)) + al_wrap((xafAstNodeCount(thn2) + xafAstNodeCount(els2)))))));
              if (((xafAstNodeCount(res) < postCnt) && al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(res)))) {
                return [true, res];
              } else {
                return [null, nd];
              }
            }
          }
        } else {
          return [null, nd];
        }
      }
    }
  }
}

/**
 * Tier 2 Folding: Pure Template Macro Anti-Unification + Self-Certifying Round-Trip
 * menv = #(bound fctx gs-scope tloc)
 * mst  = #(pmap gsmap revgs)  (pmap maps param -> (cons nd bound))
 * Check whether a template literal symbol is shadowed by an in-scope auto-gensym binding.
 */
export function xafGsScopeCollidesSymP(sym_2: unknown, gsScope: unknown, gsmap: unknown): unknown {
  if ((gsScope === null)) {
    return null;
  } else if (al_equal(gsmap.get(head(gsScope)), sym_2)) {
    return true;
  } else {
    return xafGsScopeCollidesSymP(sym_2, tail(gsScope), gsmap);
  }
}

/** Check whether a matched macro argument references a local variable bound by an enclosing template gensym. */
export function xafGsScopeCapturedByArgP(argNd: unknown, gsScope: unknown, gsmap: unknown): unknown {
  if ((gsScope === null)) {
    return null;
  } else if (al_truthy((() => {
    const mapped = gsmap.get(head(gsScope));
    return ((!(mapped === null)) ? xafMentionsSym(argNd, mapped) : null);
  })())) {
    return true;
  } else {
    return xafGsScopeCapturedByArgP(argNd, tail(gsScope), gsmap);
  }
}

/** Match a template auto-gensym binder against a source symbol, enforcing a 1-to-1 bijection across bindings. */
export function xafMatchGsBinder(gs: unknown, candNd: unknown, gsmap: unknown, revgs: unknown, newGs: unknown): unknown {
  if (((!al_truthy(xafIsSymNode(candNd))) || al_truthy(xafListMemStr(newGs, gs)))) {
    return [null, null, null, null];
  } else {
    const sym_2 = al_at(candNd, 2n);
    if ((!al_truthy(xafValidMacroBinderP(sym_2)))) {
      return [null, null, null, null];
    } else {
      const prev = gsmap.get(gs);
      if ((!(prev === null))) {
        if (al_equal(prev, sym_2)) {
          return [true, gsmap, revgs, cons(gs, newGs)];
        } else {
          return [null, null, null, null];
        }
      } else if (revgs.has(sym_2)) {
        return [null, null, null, null];
      } else {
        return [true, mapPut(gsmap, gs, sym_2), mapPut(revgs, sym_2, gs), cons(gs, newGs)];
      }
    }
  }
}

/** Match a non-gensym template binder (plain, typed, or unquoted param) against a source binding LHS. */
export function xafMatchLiteralBinderNode(tlhs: unknown, nlhs: unknown, evalMenv: unknown, mst: unknown): unknown {
  if ((!(xafUnqInner(tlhs) === null))) {
    const name = xafSymLow(nlhs);
    const fctx = al_at(evalMenv, 1n);
    if (((al_truthy(xafValidMacroBinderP(name)) && (!al_truthy(xafHasTrailingHashP(name)))) ||
      (al_eq(al_at(nlhs, 0n), sym("list")) &&
        pairp(al_at(nlhs, 1n)) &&
        pairp(tail(al_at(nlhs, 1n))) &&
        al_truthy((() => {
          const pnm = xafParamLhsSym(nlhs);
          return (al_truthy(xafValidMacroBinderP(pnm)) ? al_bool((!al_truthy(xafHasTrailingHashP(pnm)))) : null);
        })()) &&
        al_truthy(xafT2StaticTypeItemsOkP(tail(al_at(nlhs, 1n)), fctx)) &&
        (al_at(fctx, 4n) === null) &&
        (al_at(fctx, 7n) === null) &&
        (mapKeys(al_at(fctx, 5n)) === null) &&
        (mapKeys(al_at(fctx, 6n)) === null)))) {
      return xafMatchTmpl(tlhs, nlhs, evalMenv, mst, null);
    } else {
      return null;
    }
  } else if ((al_eq(al_at(tlhs, 0n), sym("list")) &&
    al_eq(al_at(nlhs, 0n), sym("list")) &&
    pairp(al_at(tlhs, 1n)) &&
    pairp(al_at(nlhs, 1n)) &&
    (xafListLen(al_at(tlhs, 1n)) === xafListLen(al_at(nlhs, 1n))))) {
    const mst1 = xafMatchTmpl(xafItemNode(head(al_at(tlhs, 1n))), xafItemNode(head(al_at(nlhs, 1n))), evalMenv, mst, null);
    if (((!(mst1 === null)) &&
      al_truthy(xafNodeStructEqList(tail(al_at(tlhs, 1n)), tail(al_at(nlhs, 1n)))))) {
      return mst1;
    } else {
      return null;
    }
  } else {
    return xafMatchTmpl(tlhs, nlhs, evalMenv, mst, null);
  }
}

/** Unify `let`/`let*`/`par-let` binding lists between a Tier 2 template and candidate AST while updating scope. */
export function xafMatchLetBnds(titems: unknown, nitems: unknown, outerMenv: unknown, curMenv: unknown, mst: unknown, seqP: unknown, newGs: unknown, seenPar: unknown): unknown {
  if (((titems === null) && (nitems === null))) {
    const ogs = al_at(outerMenv, 2n);
    const cbound = al_at(curMenv, 0n);
    const fctx = al_at(curMenv, 1n);
    const cgs = al_at(curMenv, 2n);
    const ctloc = al_at(curMenv, 3n);
    const finGs = (al_truthy(seqP) ? cgs : xafAppend(newGs, ogs));
    return [mst, [cbound, fctx, finGs, ctloc]];
  } else if (((titems === null) || (nitems === null))) {
    return [null, null];
  } else {
    const tb = xafItemNode(head(titems));
    const nb = xafItemNode(head(nitems));
    if (((!(al_eq(al_at(tb, 0n), sym("list")))) ||
      (!(al_eq(al_at(nb, 0n), sym("list")))) ||
      (!(xafListLen(al_at(tb, 1n)) === 2n)) ||
      (!(xafListLen(al_at(nb, 1n)) === 2n)))) {
      return [null, null];
    } else {
      const tlhs = xafItemNode(head(al_at(tb, 1n)));
      const trhs = xafItemNode(head(tail(al_at(tb, 1n))));
      const nlhs = xafItemNode(head(al_at(nb, 1n)));
      const nrhs = xafItemNode(head(tail(al_at(nb, 1n))));
      const bnm = xafBndLhsSym(nb);
      const fctx = al_at(curMenv, 1n);
      if (((!al_truthy(seqP)) && (!(bnm === null)) && seenPar.has(bnm))) {
        return [null, null];
      } else {
        const seenPar2 = ((al_truthy(seqP) || (bnm === null)) ? seenPar : mapPut(seenPar, bnm, true));
        const evalMenv = (al_truthy(seqP) ? curMenv : outerMenv);
        const mst1 = xafMatchTmpl(trhs, nrhs, evalMenv, mst, null);
        if ((mst1 === null)) {
          return [null, null];
        } else {
          const cbound = al_at(curMenv, 0n);
          const cgs = al_at(curMenv, 2n);
          const ctloc = al_at(curMenv, 3n);
          if (al_truthy(xafIsGsNodeP(tlhs))) {
            const [ok2, g2, r2, ng2] = xafMatchGsBinder(al_at(tlhs, 2n), nlhs, al_at(mst1, 1n), al_at(mst1, 2n), newGs);
            if ((ok2 === null)) {
              return [null, null];
            } else {
              const mst2 = [al_at(mst1, 0n), g2, r2];
              const cbound2 = ((bnm === null) ? cbound : mapPut(cbound, bnm, true));
              const cgs2 = (al_truthy(seqP) ? cons(al_at(tlhs, 2n), cgs) : cgs);
              const cur2 = [cbound2, fctx, cgs2, ctloc];
              return xafMatchLetBnds(tail(titems), tail(nitems), outerMenv, cur2, mst2, seqP, ng2, seenPar2);
            }
          } else {
            const tbnm = xafBndLhsSym(tb);
            if ((((xafUnqInner(tlhs) === null) &&
                (!(tbnm === null)) &&
                al_truthy(xafBinderModUnsafeP(tbnm, fctx))) ||
              ((!(xafUnqInner(tlhs) === null)) &&
                (!(bnm === null)) &&
                al_truthy(xafBinderModUnsafeP(bnm, fctx))))) {
              return [null, null];
            } else {
              const mst2 = xafMatchLiteralBinderNode(tlhs, nlhs, evalMenv, mst1);
              if ((mst2 === null)) {
                return [null, null];
              } else {
                const cbound2 = ((bnm === null) ? cbound : mapPut(cbound, bnm, true));
                const ctloc2 = (((xafUnqInner(tlhs) === null) && (!(tbnm === null))) ? mapPut(ctloc, tbnm, true) : ctloc);
                const cur2 = [cbound2, fctx, cgs, ctloc2];
                return xafMatchLetBnds(tail(titems), tail(nitems), outerMenv, cur2, mst2, seqP, newGs, seenPar2);
              }
            }
          }
        }
      }
    }
  }
}

/** Unify `lambda`/`mv-let`/`bind` parameter lists between a Tier 2 template and candidate AST. */
export function xafMatchSymBinders(titems: unknown, nitems: unknown, outerMenv: unknown, curMenv: unknown, mst: unknown, newGs: unknown, seenPar: unknown, allowRest: unknown): unknown {
  if (((titems === null) && (nitems === null))) {
    const cbound = al_at(curMenv, 0n);
    const fctx = al_at(curMenv, 1n);
    const ctloc = al_at(curMenv, 3n);
    return [mst, [cbound, fctx, xafAppend(newGs, al_at(outerMenv, 2n)), ctloc]];
  } else if (((titems === null) || (nitems === null))) {
    return [null, null];
  } else {
    const tn = xafItemNode(head(titems));
    const nn = xafItemNode(head(nitems));
    const tRest = (al_truthy(xafIsSymNode(tn)) ? al_equal(al_at(tn, 2n), "&rest") : null);
    const nRest = (al_truthy(xafIsSymNode(nn)) ? al_equal(al_at(nn, 2n), "&rest") : null);
    if ((al_truthy(tRest) || al_truthy(nRest))) {
      if ((al_truthy(allowRest) &&
        al_truthy(tRest) &&
        al_truthy(nRest) &&
        pairp(tail(titems)) &&
        (tail(tail(titems)) === null) &&
        pairp(tail(nitems)) &&
        (tail(tail(nitems)) === null))) {
        return xafMatchSymBinders(tail(titems), tail(nitems), outerMenv, curMenv, mst, newGs, seenPar, null);
      } else {
        return [null, null];
      }
    } else {
      const bnm = xafParamLhsSym(nn);
      const cbound = al_at(curMenv, 0n);
      const fctx = al_at(curMenv, 1n);
      const cgs = al_at(curMenv, 2n);
      const ctloc = al_at(curMenv, 3n);
      if (((!(bnm === null)) && seenPar.has(bnm))) {
        return [null, null];
      } else {
        const seenPar2 = ((bnm === null) ? seenPar : mapPut(seenPar, bnm, true));
        if (al_truthy(xafIsGsNodeP(tn))) {
          const [ok1, g1, r1, ng1] = xafMatchGsBinder(al_at(tn, 2n), nn, al_at(mst, 1n), al_at(mst, 2n), newGs);
          if ((ok1 === null)) {
            return [null, null];
          } else {
            const mst1 = [al_at(mst, 0n), g1, r1];
            const cbound2 = ((bnm === null) ? cbound : mapPut(cbound, bnm, true));
            const cur2 = [cbound2, fctx, cgs, ctloc];
            return xafMatchSymBinders(tail(titems), tail(nitems), outerMenv, cur2, mst1, ng1, seenPar2, allowRest);
          }
        } else {
          const tbnm = xafParamLhsSym(tn);
          if ((((xafUnqInner(tn) === null) && (!(tbnm === null)) && al_truthy(xafBinderModUnsafeP(tbnm, fctx))) ||
            ((!(xafUnqInner(tn) === null)) &&
              (!(bnm === null)) &&
              al_truthy(xafBinderModUnsafeP(bnm, fctx))))) {
            return [null, null];
          } else {
            const mst1 = xafMatchLiteralBinderNode(tn, nn, outerMenv, mst);
            if ((mst1 === null)) {
              return [null, null];
            } else {
              const cbound2 = ((bnm === null) ? cbound : mapPut(cbound, bnm, true));
              const ctloc2 = (((xafUnqInner(tn) === null) && (!(tbnm === null))) ? mapPut(ctloc, tbnm, true) : ctloc);
              const cur2 = [cbound2, fctx, cgs, ctloc2];
              return xafMatchSymBinders(tail(titems), tail(nitems), outerMenv, cur2, mst1, newGs, seenPar2, allowRest);
            }
          }
        }
      }
    }
  }
}

/** Unify `case` clauses between a Tier 2 template and candidate AST. */
export function xafMatchCaseCls(tcls: unknown, ncls: unknown, menv: unknown, mst: unknown): unknown {
  if (((tcls === null) && (ncls === null))) {
    return mst;
  } else if (((tcls === null) || (ncls === null))) {
    return null;
  } else {
    const tc = xafItemNode(head(tcls));
    const nc = xafItemNode(head(ncls));
    if (((!(al_eq(al_at(tc, 0n), sym("list")))) ||
      (!(al_eq(al_at(nc, 0n), sym("list")))) ||
      (al_at(tc, 1n) === null) ||
      (al_at(nc, 1n) === null) ||
      (!(xafListLen(al_at(tc, 1n)) === xafListLen(al_at(nc, 1n)))))) {
      return null;
    } else {
      const ttag = xafItemNode(head(al_at(tc, 1n)));
      const ntag = xafItemNode(head(al_at(nc, 1n)));
      const tbody = tail(al_at(tc, 1n));
      const nbody = tail(al_at(nc, 1n));
      const mst1 = ((!(xafUnqInner(ttag) === null)) ? xafMatchTmpl(ttag, ntag, menv, mst, null) : ((al_truthy(xafT2QuoteLiteralOkP(ttag)) && al_truthy(xafNodeStructEq(ttag, ntag))) ? mst : null));
      if ((mst1 === null)) {
        return null;
      } else {
        const mst2 = xafMatchTmplItems(tbody, nbody, menv, mst1);
        if ((mst2 === null)) {
          return null;
        } else {
          return xafMatchCaseCls(tail(tcls), tail(ncls), menv, mst2);
        }
      }
    }
  }
}

/** Unify `match`/`recv-match` clauses between a Tier 2 template and candidate AST, binding pattern vars. */
export function xafMatchMatchCls(tcls: unknown, ncls: unknown, menv: unknown, mst: unknown, isRecv: unknown): unknown {
  if (((tcls === null) && (ncls === null))) {
    return mst;
  } else if (((tcls === null) || (ncls === null))) {
    return null;
  } else {
    const tc = xafItemNode(head(tcls));
    const nc = xafItemNode(head(ncls));
    if (((!(al_eq(al_at(tc, 0n), sym("list")))) ||
      (!(al_eq(al_at(nc, 0n), sym("list")))) ||
      (al_at(tc, 1n) === null) ||
      (al_at(nc, 1n) === null) ||
      (tail(al_at(tc, 1n)) === null) ||
      (tail(al_at(nc, 1n)) === null) ||
      (!(xafListLen(al_at(tc, 1n)) === xafListLen(al_at(nc, 1n)))))) {
      return null;
    } else {
      const tpat = xafItemNode(head(al_at(tc, 1n)));
      const npat = xafItemNode(head(al_at(nc, 1n)));
      const trest = tail(al_at(tc, 1n));
      const nrest = tail(al_at(nc, 1n));
      const fctx = al_at(menv, 1n);
      const isAfter = (
        al_truthy(isRecv)
          ? (
            al_eq(al_at(tpat, 0n), sym("list")) &&
            (pairp(al_at(tpat, 1n)) && al_equal(xafSymLow(xafItemNode(head(al_at(tpat, 1n)))), ":after"))
          )
          : null
      );
      if (((!al_truthy(isAfter)) &&
        ((!(al_truthy(xafPatBindersModOkP(tpat, fctx)))) ||
          (!(al_truthy(xafPatBindersModOkP(npat, fctx))))))) {
        return null;
      } else {
        const mst1 = xafMatchTmpl(tpat, npat, menv, mst, null);
        if ((mst1 === null)) {
          return null;
        } else {
          const bmenv = (
            al_truthy(isAfter)
              ? menv
              : [
                xafBindPatVars(npat, al_at(menv, 0n)),
                fctx,
                al_at(menv, 2n),
                xafBindPatVars(tpat, al_at(menv, 3n))
              ]
          );
          const mst2 = xafMatchTmplItems(trest, nrest, bmenv, mst1);
          if ((mst2 === null)) {
            return null;
          } else {
            return xafMatchMatchCls(tail(tcls), tail(ncls), menv, mst2, isRecv);
          }
        }
      }
    }
  }
}

/** Sequentially unify corresponding items of a template list and candidate list. */
export function xafMatchTmplItems(titems: unknown, nitems: unknown, menv: unknown, mst: unknown): unknown {
  if (((titems === null) && (nitems === null))) {
    return mst;
  } else if (((titems === null) || (nitems === null))) {
    return null;
  } else {
    const mst1 = xafMatchTmpl(xafItemNode(head(titems)), xafItemNode(head(nitems)), menv, mst, null);
    if ((mst1 === null)) {
      return null;
    } else {
      return xafMatchTmplItems(tail(titems), tail(nitems), menv, mst1);
    }
  }
}

/** Anti-unify a Tier 2 macro template against a candidate CST node with capture, purity, and shadowing guards. */
export function xafMatchTmpl(tnd: unknown, nd: unknown, menv: unknown, mst: unknown, isHead: unknown): unknown {
  const unq = xafUnqInner(tnd);
  const bound = al_at(menv, 0n);
  const fctx = al_at(menv, 1n);
  const gsScope = al_at(menv, 2n);
  const tloc = al_at(menv, 3n);
  if ((!(unq === null))) {
    const p = al_at(unq, 2n);
    const pmap = al_at(mst, 0n);
    const gsmap = al_at(mst, 1n);
    const revgs = al_at(mst, 2n);
    if ((al_truthy(xafGsScopeCapturedByArgP(nd, gsScope, gsmap)) ||
      ((!(gsScope === null)) && al_truthy(xafHasUserMacCallP(nd, bound))))) {
      return null;
    } else if (pmap.has(p)) {
      const prev = pmap.get(p);
      if ((al_truthy(xafNodeStructEq(head(prev), nd)) &&
        al_truthy(xafExprPureP(head(prev), tail(prev), fctx)) &&
        al_truthy(xafExprPureP(nd, bound, fctx)))) {
        return mst;
      } else {
        return null;
      }
    } else {
      return [mapPut(pmap, p, cons(nd, bound)), gsmap, revgs];
    }
  } else {
    const tk = al_at(tnd, 0n);
    const nk = al_at(nd, 0n);
    if ((!(al_eq(tk, nk)))) {
      return null;
    } else if (al_eq(tk, sym("atom"))) {
      const gsmap = al_at(mst, 1n);
      if (al_truthy(xafIsGsNodeP(tnd))) {
        const gs = al_at(tnd, 2n);
        if ((al_truthy(xafListMemStr(gsScope, gs)) &&
          al_truthy(xafIsSymNode(nd)) &&
          ((!al_truthy(isHead)) || (!(al_truthy(xafIsCoreSymP(al_at(nd, 2n)))))) &&
          al_equal(al_at(nd, 2n), gsmap.get(gs)))) {
          return mst;
        } else {
          return null;
        }
      } else if (al_truthy(xafHasTrailingHashNodeP(tnd))) {
        return null;
      } else if (al_truthy(xafIsSymNode(tnd))) {
        const sym_2 = al_at(tnd, 2n);
        if ((al_truthy(xafIsSymNode(nd)) &&
          al_equal(sym_2, al_at(nd, 2n)) &&
          (!(al_truthy(xafGsScopeCollidesSymP(sym_2, gsScope, gsmap)))) &&
          ((!al_truthy(isHead)) || (bound.get(sym_2) === null) || tloc.has(sym_2)) &&
          (tloc.has(sym_2) || (!(al_truthy(xafTmplSymModUnsafeP(sym_2, fctx))))))) {
          return mst;
        } else {
          return null;
        }
      } else {
        if (((!al_truthy(xafIsSymNode(nd))) && al_equal(al_at(tnd, 2n), al_at(nd, 2n)))) {
          return mst;
        } else {
          return null;
        }
      }
    } else if (al_eq(tk, sym("quote"))) {
      if ((al_equal(al_at(tnd, 1n), "'") &&
        al_truthy(xafT2QuoteLiteralOkP(xafItemNode(al_at(tnd, 2n)))) &&
        al_truthy(xafNodeStructEq(tnd, nd)))) {
        return mst;
      } else {
        return null;
      }
    } else if (al_eq(tk, sym("list"))) {
      const tits = al_at(tnd, 1n);
      const nits = al_at(nd, 1n);
      if (((tits === null) && (nits === null))) {
        return mst;
      } else if (((tits === null) || (nits === null))) {
        return null;
      } else {
        const tlen = xafListLen(tits);
        if ((!(tlen === xafListLen(nits)))) {
          return null;
        } else {
          const thd = xafItemNode(head(tits));
          const nhd = xafItemNode(head(nits));
          const thn = xafSymLow(thd);
          if (al_equal(thn, "quote")) {
            if (((tlen === 2n) &&
              al_truthy(xafCoreUnshadowedP("quote", bound, fctx)) &&
              al_truthy(xafT2QuoteLiteralOkP(xafItemNode(head(tail(tits))))) &&
              al_truthy(xafNodeStructEq(tnd, nd)))) {
              return mst;
            } else {
              return null;
            }
          } else {
            const mst1 = xafMatchTmpl(thd, nhd, menv, mst, true);
            if ((mst1 === null)) {
              return null;
            } else if (((al_equal(thn, "let") ||
                al_equal(thn, "let*") ||
                (al_equal(thn, "par-let") &&
                  (tlen >= 3n) &&
                  al_eq(al_at(xafItemNode(head(tail(tits))), 0n), sym("list")) &&
                  al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")) &&
                  al_truthy(xafAllBndsValidP(al_at(xafItemNode(head(tail(tits))), 1n))) &&
                  al_truthy(xafAllBndsValidP(al_at(xafItemNode(head(tail(nits))), 1n))))) &&
              (tlen >= 3n) &&
              al_eq(al_at(xafItemNode(head(tail(tits))), 0n), sym("list")) &&
              al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")) &&
              al_truthy(xafCoreUnshadowedP(thn, bound, fctx)))) {
              const [mst2, bmenv] = xafMatchLetBnds(al_at(xafItemNode(head(tail(tits))), 1n), al_at(xafItemNode(head(tail(nits))), 1n), menv, menv, mst1, al_equal(thn, "let*"), null, new Map());
              if ((mst2 === null)) {
                return null;
              } else {
                return xafMatchTmplItems(tail(tail(tits)), tail(tail(nits)), bmenv, mst2);
              }
            } else if ((al_equal(thn, "lambda") &&
              (tlen >= 3n) &&
              al_eq(al_at(xafItemNode(head(tail(tits))), 0n), sym("list")) &&
              al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")) &&
              al_truthy(xafCoreUnshadowedP("lambda", bound, fctx)))) {
              const [lhdrT, lbodyT] = xafSkipLambdaHeader(tail(tail(tits)));
              const [lhdrN, lbodyN] = xafSkipLambdaHeader(tail(tail(nits)));
              if ((!(al_truthy(xafNodeStructEqList(lhdrT, lhdrN))))) {
                return null;
              } else {
                const [mst2, bmenv] = xafMatchSymBinders(al_at(xafItemNode(head(tail(tits))), 1n), al_at(xafItemNode(head(tail(nits))), 1n), menv, menv, mst1, null, new Map(), true);
                if ((mst2 === null)) {
                  return null;
                } else {
                  return xafMatchTmplItems(lbodyT, lbodyN, bmenv, mst2);
                }
              }
            } else if (((al_equal(thn, "mv-let") || al_equal(thn, "bind")) &&
              (tlen >= 4n) &&
              al_eq(al_at(xafItemNode(head(tail(tits))), 0n), sym("list")) &&
              al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")) &&
              al_truthy(xafCoreUnshadowedP(thn, bound, fctx)))) {
              const mst2 = xafMatchTmpl(xafItemNode(nth(2n, tits)), xafItemNode(nth(2n, nits)), menv, mst1, null);
              if ((mst2 === null)) {
                return null;
              } else {
                const [mst3, bmenv] = xafMatchSymBinders(al_at(xafItemNode(head(tail(tits))), 1n), al_at(xafItemNode(head(tail(nits))), 1n), menv, menv, mst2, null, new Map(), null);
                if ((mst3 === null)) {
                  return null;
                } else {
                  return xafMatchTmplItems(tail(tail(tail(tits))), tail(tail(tail(nits))), bmenv, mst3);
                }
              }
            } else if ((al_equal(thn, "case") && (tlen >= 2n) && al_truthy(xafCoreUnshadowedP("case", bound, fctx)))) {
              const mst2 = xafMatchTmpl(xafItemNode(head(tail(tits))), xafItemNode(head(tail(nits))), menv, mst1, null);
              if ((mst2 === null)) {
                return null;
              } else {
                return xafMatchCaseCls(tail(tail(tits)), tail(tail(nits)), menv, mst2);
              }
            } else if ((al_equal(thn, "match") && (tlen >= 2n) && al_truthy(xafCoreUnshadowedP("match", bound, fctx)))) {
              const mst2 = xafMatchTmpl(xafItemNode(head(tail(tits))), xafItemNode(head(tail(nits))), menv, mst1, null);
              if ((mst2 === null)) {
                return null;
              } else {
                return xafMatchMatchCls(tail(tail(tits)), tail(tail(nits)), menv, mst2, null);
              }
            } else if ((al_equal(thn, "recv-match") && al_truthy(xafCoreUnshadowedP("recv-match", bound, fctx)))) {
              return xafMatchMatchCls(tail(tits), tail(nits), menv, mst1, true);
            } else {
              return xafMatchTmplItems(tail(tits), tail(nits), menv, mst1);
            }
          }
        }
      }
    } else {
      return null;
    }
  }
}

/** Instantiate every item of a template list for round-trip certification. */
export function xafInstTmplItems(titems: unknown, pmap: unknown, gsmap: unknown, acc: unknown): unknown {
  if ((titems === null)) {
    return reverse(acc);
  } else {
    const nd2 = xafInstTmpl(xafItemNode(head(titems)), pmap, gsmap);
    return xafInstTmplItems(tail(titems), pmap, gsmap, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Re-expand a matched Tier 2 template with its captured arguments and gensyms to certify structural equality. */
export function xafInstTmpl(tnd: unknown, pmap: unknown, gsmap: unknown): unknown {
  const unq = xafUnqInner(tnd);
  if ((!(unq === null))) {
    return head(pmap.get(al_at(unq, 2n)));
  } else {
    const k = al_at(tnd, 0n);
    if (al_eq(k, sym("atom"))) {
      if (al_truthy(xafIsGsNodeP(tnd))) {
        const mapped = gsmap.get(al_at(tnd, 2n));
        return [sym("atom"), mapped, mapped, -1n, -1n, -1n, true];
      } else {
        return tnd;
      }
    } else if (al_eq(k, sym("quote"))) {
      return tnd;
    } else if (al_eq(k, sym("list"))) {
      if (al_equal(xafListHeadLow(tnd), "quote")) {
        return tnd;
      } else {
        return xafMkListNode(xafInstTmplItems(al_at(tnd, 1n), pmap, gsmap, null), null);
      }
    } else {
      return tnd;
    }
  }
}

/** Assemble the ordered macro call argument items from a matched parameter map. */
export function xafBuildT2Args(params: unknown, pmap: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return [true, reverse(acc)];
  } else {
    const p = head(params);
    if ((!pmap.has(p))) {
      return [null, null];
    } else {
      return xafBuildT2Args(tail(params), pmap, cons(xafMkItem(null, head(pmap.get(p)), ""), acc));
    }
  }
}

/** Core Tier 2 macro-folding matcher that checks shadowing, opaque imports, hygiene, AST shrinkage, comment preservation, and round-trip structural equality. */
export function xafTryOneT2Core(spec: unknown, nd: unknown, bound: unknown, fctx: unknown, skipTmplInt: unknown, fileHasInt: unknown, siteHasCmts: unknown, knownSz: unknown): unknown {
  const mRaw = al_at(spec, 0n);
  const mLow = al_at(spec, 1n);
  const params = al_at(spec, 2n);
  const tmpl = al_at(spec, 3n);
  if (((!(bound.get(mLow) === null)) ||
    al_truthy(xafTimShadowedP(mLow, bound)) ||
    al_truthy(al_at(fctx, 7n)) ||
    al_truthy(xafT1UsesNameP(al_at(fctx, 0n), mLow)) ||
    (al_at(fctx, 5n)).has(mLow))) {
    return [null, null, 0n];
  } else {
    const em = new Map();
    const menv0 = [bound, fctx, null, em];
    const mst0 = [em, em, em];
    const mst = xafMatchTmpl(tmpl, nd, menv0, mst0, null);
    if (((mst === null) ||
      al_truthy(xafHasUserMacCallP(tmpl, bound)) ||
      ((!al_truthy(skipTmplInt)) && al_truthy(xafHasInternalSymLoop([tmpl]))))) {
      return [null, null, 0n];
    } else {
      const pmap = al_at(mst, 0n);
      const gsmap = al_at(mst, 1n);
      const [oka, argIts] = xafBuildT2Args(params, pmap, null);
      if (((oka === null) || (al_truthy(fileHasInt) && al_truthy(xafItemsHaveInternalSymP(argIts))))) {
        return [null, null, 0n];
      } else {
        const oldCnt = ((knownSz > 0n) ? knownSz : xafAstNodeCount(nd));
        const newCnt = al_wrap((2n + xafAstNodeCountItems(argIts, 0n)));
        if ((!(newCnt < oldCnt))) {
          return [null, null, 0n];
        } else {
          const callNd = xafMkListNode(cons(xafMkSymItem(mRaw), argIts), al_at(nd, 2n));
          if ((al_truthy(siteHasCmts) &&
            al_truthy(xafCstHasCmtsP(nd)) &&
            (!(al_equal(xafCstNodeCmts(nd), xafCstNodeCmts(callNd)))))) {
            return [null, null, 0n];
          } else {
            const inst = xafInstTmpl(tmpl, pmap, gsmap);
            if (al_truthy(xafNodeStructEq(inst, nd))) {
              return [true, callNd, newCnt];
            } else {
              return [null, null, 0n];
            }
          }
        }
      }
    }
  }
}

/** Attempt to fold a CST node with one Tier 2 macro spec and verify round-trip equality, shrinkage, and comments. */
export function xafTryOneT2(spec: unknown, nd: unknown, bound: unknown, fctx: unknown): unknown {
  return xafTryOneT2Core(spec, nd, bound, fctx, null, true, true, 0n);
}

/** Try all candidate Tier 2 macros against a node and pick the smallest valid fold. */
export function xafTryFoldT2Loop(specs: unknown, nd: unknown, bound: unknown, fctx: unknown, discoveryP: unknown, bestNd: unknown, bestCnt: unknown): unknown {
  if ((specs === null)) {
    if ((bestNd === null)) {
      return [null, nd];
    } else {
      return [true, bestNd];
    }
  } else {
    const spec = head(specs);
    if ((al_truthy(discoveryP) && al_truthy(xafDiscCapturesBoundP(al_at(spec, 4n), bound)))) {
      return xafTryFoldT2Loop(tail(specs), nd, bound, fctx, discoveryP, bestNd, bestCnt);
    } else {
      const [ok, cand, cnt] = xafTryOneT2(spec, nd, bound, fctx);
      if ((al_truthy(ok) && ((bestNd === null) || (cnt < bestCnt)))) {
        return xafTryFoldT2Loop(tail(specs), nd, bound, fctx, discoveryP, cand, cnt);
      } else {
        return xafTryFoldT2Loop(tail(specs), nd, bound, fctx, discoveryP, bestNd, bestCnt);
      }
    }
  }
}

/** Entry point attempting Tier 2 macro folding on a list node when a fold context is active. */
export function xafTryFoldT2(nd: unknown, bound: unknown, discoveryP: unknown): unknown {
  const fctx = bound.get("__xaf_fold_ctx__");
  if (((fctx === null) || (!(al_eq(al_at(nd, 0n), sym("list")))) || (al_at(fctx, 1n) === null))) {
    return [null, nd];
  } else {
    return xafTryFoldT2Loop(al_at(fctx, 1n), nd, bound, fctx, discoveryP, null, 0n);
  }
}

/** Finalize a transformed list node and optionally run Tier 2 macro folding when enabled. */
export function xafFinishListNode(chg: unknown, items: unknown, trail: unknown, orig: unknown, bound: unknown, flags: unknown): unknown {
  const cur = (al_truthy(chg) ? xafMkListNode(items, trail) : orig);
  if ((al_truthy(al_at(flags, 4n)) && (!(al_truthy(al_at(flags, 5n)))))) {
    const [fchg, fnd] = xafTryFoldT2(cur, bound, null);
    if (al_truthy(fchg)) {
      return [true, fnd];
    } else {
      return [chg, cur];
    }
  } else {
    return [chg, cur];
  }
}

/**
 * ->> steps: a symbol-headed step is never macro-expanded by the expander, so only
 * transform its arguments, never the step node itself (no fold of the step head).
 */
export function xafXformThreadSteps(items: unknown, bound: unknown, flags: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((items === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const it = head(items);
    const snd = xafItemNode(it);
    if ((al_eq(al_at(snd, 0n), sym("list")) &&
      pairp(al_at(snd, 1n)) &&
      al_truthy(xafIsSymNode(xafItemNode(head(al_at(snd, 1n))))))) {
      const [chg, args2] = xafXformItems(tail(al_at(snd, 1n)), bound, flags);
      const it2 = (
        al_truthy(chg)
          ? xafItemWithNode(it, xafMkListNode(cons(head(al_at(snd, 1n)), args2), al_at(snd, 2n)))
          : it
      );
      return xafXformThreadSteps(tail(items), bound, flags, cons(it2, acc), (al_truthy(anyChg) ? anyChg : chg));
    } else {
      const [chg, nd2] = xafXformNode(snd, bound, flags);
      const it2 = (al_truthy(chg) ? xafItemWithNode(it, nd2) : it);
      return xafXformThreadSteps(tail(items), bound, flags, cons(it2, acc), (al_truthy(anyChg) ? anyChg : chg));
    }
  }
}

/** Transform siblings bottom-up, then reverse the rebuilt list after the first edit. */
// local
function xafXformItemsChanged(items: readonly (readonly unknown[])[], bound: ReadonlyMap<unknown, unknown>, flags: readonly unknown[], acc: readonly (readonly unknown[])[]): unknown {
  if ((items === null)) {
    return [true, reverse(acc)];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    if (al_eq(al_at(nd, 0n), sym("list"))) {
      const [chg, nd2] = xafXformNode(nd, bound, flags);
      return xafXformItemsChanged(tail(items), bound, flags, cons((al_truthy(chg) ? xafItemWithNode(it, nd2) : it), acc));
    } else {
      return xafXformItemsChanged(tail(items), bound, flags, cons(it, acc));
    }
  }
}

/** Copy only the prefix that precedes an actual rewrite. */
// local
function xafXformItemsPrefix(items: readonly (readonly unknown[])[], n: bigint, acc: readonly (readonly unknown[])[]): readonly (readonly unknown[])[] {
  if ((n === 0n)) {
    return acc;
  } else {
    return xafXformItemsPrefix(tail(items), al_wrap((n - 1n)), cons(head(items), acc));
  }
}

/** Scan unchanged siblings without allocating; only list nodes are transformable. */
// local
function xafXformItemsLoop(items: readonly (readonly unknown[])[], bound: ReadonlyMap<unknown, unknown>, flags: readonly unknown[], orig: readonly (readonly unknown[])[], n: bigint): unknown {
  if ((items === null)) {
    return [null, orig];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    if (al_eq(al_at(nd, 0n), sym("list"))) {
      const [chg, nd2] = xafXformNode(nd, bound, flags);
      if (al_truthy(chg)) {
        return xafXformItemsChanged(tail(items), bound, flags, cons(xafItemWithNode(it, nd2), xafXformItemsPrefix(orig, n, null)));
      } else {
        return xafXformItemsLoop(tail(items), bound, flags, orig, al_wrap((n + 1n)));
      }
    } else {
      return xafXformItemsLoop(tail(items), bound, flags, orig, al_wrap((n + 1n)));
    }
  }
}

/** Transform siblings under one lexical scope, sharing the input list when no node changed. */
// local
function xafXformItems(items: readonly (readonly unknown[])[], bound: ReadonlyMap<unknown, unknown>, flags: readonly unknown[]): unknown {
  return xafXformItemsLoop(items, bound, flags, items, 0n);
}

/** Recognize function definition heads (`def`, `defun`, `def-`, `defun-local`). */
export function xafDefunHeadP(name: unknown): unknown {
  return (
    al_equal(name, "def") ||
    (al_equal(name, "defun") || (al_equal(name, "def-") || al_equal(name, "defun-local")))
  );
}

/** Transform top-level or direct `(module ...)` declaration items, preserving `(type ...)` aliases untouched. */
export function xafXformDeclItems(items: unknown, bound: unknown, flags: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((items === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    if (al_equal(xafListHeadLow(nd), "type")) {
      return xafXformDeclItems(tail(items), bound, flags, cons(it, acc), anyChg);
    } else {
      const [chg, nd2] = xafXformNode(nd, bound, flags);
      const it2 = (al_truthy(chg) ? xafItemWithNode(it, nd2) : it);
      return xafXformDeclItems(tail(items), bound, flags, cons(it2, acc), (al_truthy(anyChg) ? anyChg : chg));
    }
  }
}

/** Transform top-level or module items in source order, updating the fold context at each `import`. */
export function xafXformScopeItems(items: unknown, bound: unknown, flags: unknown, mmods: unknown, mexports: unknown, aconf: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((items === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    const name = xafListHeadLow(nd);
    if (al_equal(name, "import")) {
      const fctx2 = xafApplyImportToFctx(nd, bound.get("__xaf_fold_ctx__"), mmods, mexports, aconf);
      const b2 = mapPut(bound, "__xaf_fold_ctx__", fctx2);
      return xafXformScopeItems(tail(items), b2, flags, mmods, mexports, aconf, cons(it, acc), anyChg);
    } else if (al_equal(name, "type")) {
      return xafXformScopeItems(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), anyChg);
    } else if ((al_truthy(al_at(flags, 5n)) && (!al_truthy(xafDefunHeadP(name))))) {
      return xafXformScopeItems(tail(items), bound, flags, mmods, mexports, aconf, cons(it, acc), anyChg);
    } else {
      const [chg, nd2] = xafXformNode(nd, bound, flags);
      const it2 = (al_truthy(chg) ? xafItemWithNode(it, nd2) : it);
      return xafXformScopeItems(tail(items), bound, flags, mmods, mexports, aconf, cons(it2, acc), (al_truthy(anyChg) ? anyChg : chg));
    }
  }
}

/** Transform RHS expressions of `let`/`let*`/`par-let` bindings under the appropriate parallel or sequential scope. */
export function xafXformLetBnds(bitems: unknown, evalBound: unknown, curBound: unknown, seqP: unknown, flags: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((bitems === null)) {
    return [anyChg, reverse(acc), curBound];
  } else {
    const bi = head(bitems);
    const bnd = xafItemNode(bi);
    if ((al_eq(al_at(bnd, 0n), sym("list")) &&
      al_truthy((() => {
        const bs = al_at(bnd, 1n);
        return (pairp(bs) && (pairp(tail(bs)) && al_bool((tail(tail(bs)) === null))));
      })()))) {
      const bs = al_at(bnd, 1n);
      const lhsIt = head(bs);
      const rhsIt = head(tail(bs));
      const lhsNd = xafItemNode(lhsIt);
      const rhsNd = xafItemNode(rhsIt);
      const nm = (al_truthy(xafIsSymNode(lhsNd)) ? al_at(lhsNd, 2n) : ((al_eq(al_at(lhsNd, 0n), sym("list")) &&
        pairp(al_at(lhsNd, 1n)) &&
        al_truthy(xafIsSymNode(xafItemNode(head(al_at(lhsNd, 1n)))))) ? al_at(xafItemNode(head(al_at(lhsNd, 1n))), 2n) : null));
      const tag = (
        (al_eq(al_at(lhsNd, 0n), sym("list")) && al_truthy(xafLhsIsUniqP(lhsNd, curBound)))
          ? sym("uniq")
          : true
      );
      const eb = (al_truthy(seqP) ? curBound : evalBound);
      const nb = ((nm === null) ? curBound : mapPut(curBound, nm, tag));
      if (al_eq(al_at(rhsNd, 0n), sym("list"))) {
        const [chg, rhs2] = xafXformNode(rhsNd, eb, flags);
        const bi2 = (
          al_truthy(chg)
            ? xafItemWithNode(bi, xafMkListNode([lhsIt, xafItemWithNode(rhsIt, rhs2)], al_at(bnd, 2n)))
            : bi
        );
        return xafXformLetBnds(tail(bitems), evalBound, nb, seqP, flags, cons(bi2, acc), (al_truthy(anyChg) ? anyChg : chg));
      } else {
        return xafXformLetBnds(tail(bitems), evalBound, nb, seqP, flags, cons(bi, acc), anyChg);
      }
    } else {
      return xafXformLetBnds(tail(bitems), evalBound, curBound, seqP, flags, cons(bi, acc), anyChg);
    }
  }
}

/** Transform clause expressions, skipping the literal key in `case` but visiting the test in `cond`. */
// local
function xafXformClauses(keepKey: boolean, cls: readonly (readonly unknown[])[], bound: ReadonlyMap<unknown, unknown>, flags: readonly unknown[], acc: readonly (readonly unknown[])[], anyChg: boolean): unknown {
  if ((cls === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const ci = head(cls);
    const cnd = xafItemNode(ci);
    if ((al_eq(al_at(cnd, 0n), sym("list")) && ((!al_truthy(keepKey)) || pairp(al_at(cnd, 1n))))) {
      const items = al_at(cnd, 1n);
      const [chg, body] = xafXformItems((al_truthy(keepKey) ? tail(items) : items), bound, flags);
      const ci2 = (
        al_truthy(chg)
          ? xafItemWithNode(ci, xafMkListNode((al_truthy(keepKey) ? cons(head(items), body) : body), al_at(cnd, 2n)))
          : ci
      );
      return xafXformClauses(keepKey, tail(cls), bound, flags, cons(ci2, acc), (al_truthy(anyChg) ? anyChg : chg));
    } else {
      return xafXformClauses(keepKey, tail(cls), bound, flags, cons(ci, acc), anyChg);
    }
  }
}

/** Mark rewrite targets found in a pattern as shadowed in its clause. */
// local
function xafBindPatSpecialsLoop(patNd: unknown, bound: ReadonlyMap<unknown, unknown>, names: XafStrList): ReadonlyMap<unknown, unknown> {
  if ((names === null)) {
    return bound;
  } else {
    const name = head(names);
    return xafBindPatSpecialsLoop(patNd, (al_truthy(xafMentionsSym(patNd, name)) ? mapPut(bound, name, true) : bound), tail(names));
  }
}

/** Keep formatter-introduced special forms from capturing pattern variables. */
export function xafBindPatSpecials(patNd: unknown, bound: unknown): unknown {
  return xafBindPatSpecialsLoop(patNd, bound, ["t", "cond", "and", "or", "->>", "let*"]);
}

/** Transform `match`/`recv-match` clause guards and bodies with pattern variables added to the bound map. */
export function xafXformMatchCls(cls: unknown, bound: unknown, flags: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((cls === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const ci = head(cls);
    const cnd = xafItemNode(ci);
    if ((al_eq(al_at(cnd, 0n), sym("list")) && pairp(al_at(cnd, 1n)) && pairp(tail(al_at(cnd, 1n))))) {
      const patNd = xafItemNode(head(al_at(cnd, 1n)));
      const b1 = xafBindPatSpecials(patNd, bound);
      const b2 = (al_truthy(al_at(flags, 4n)) ? xafBindPatVars(patNd, b1) : b1);
      const rest = tail(al_at(cnd, 1n));
      if ((al_equal(xafSymLow(xafItemNode(head(rest))), ":when") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest))))) {
        const [chg1, g2] = xafXformNode(xafItemNode(head(tail(rest))), b2, flags);
        const [chg2, bd2] = xafXformItems(tail(tail(rest)), b2, flags);
        const chg = (al_truthy(chg1) ? chg1 : chg2);
        const ci2 = (
          al_truthy(chg)
            ? xafItemWithNode(ci, xafMkListNode(cons(head(al_at(cnd, 1n)), cons(head(rest), cons(xafItemWithNode(head(tail(rest)), g2), bd2))), al_at(cnd, 2n)))
            : ci
        );
        return xafXformMatchCls(tail(cls), bound, flags, cons(ci2, acc), (al_truthy(anyChg) ? anyChg : chg));
      } else {
        const [chg, bd2] = xafXformItems(rest, b2, flags);
        const ci2 = (
          al_truthy(chg)
            ? xafItemWithNode(ci, xafMkListNode(cons(head(al_at(cnd, 1n)), bd2), al_at(cnd, 2n)))
            : ci
        );
        return xafXformMatchCls(tail(cls), bound, flags, cons(ci2, acc), (al_truthy(anyChg) ? anyChg : chg));
      }
    } else {
      return xafXformMatchCls(tail(cls), bound, flags, cons(ci, acc), anyChg);
    }
  }
}

/** Orchestrate Tier 1 let-folding, iterative `let`/`let*` flattening, `->>` threading, and Tier 2 folding on let forms. */
export function xafXformLetForm(nd: unknown, hn: unknown, bound: unknown, flags: unknown): unknown {
  const items = al_at(nd, 1n);
  const bndsIt = head(tail(items));
  const bndsNd = xafItemNode(bndsIt);
  const body = tail(tail(items));
  const isStar = al_equal(hn, "let*");
  if ((!(al_eq(al_at(bndsNd, 0n), sym("list"))))) {
    return [null, nd];
  } else {
    const [lt1Chg, lt1Nd] = (
  (al_truthy(al_at(flags, 4n)) && (!(al_truthy(al_at(flags, 5n)))) && al_equal(hn, "let"))
    ? xafTryFoldLetT1(nd, bound, flags)
    : [null, nd]
);
    if (al_truthy(lt1Chg)) {
      return [true, lt1Nd];
    } else {
      const [flatChg, fnd] = (
  (al_truthy(al_at(flags, 0n)) &&
    (!bound.has("let*")) &&
    (al_equal(hn, "let") || al_equal(hn, "let*")))
    ? xafFlattenLetLoop(nd, null, null, null, bound)
    : [null, nd]
);
      const fitems = al_at(fnd, 1n);
      const fhn = xafSymLow(xafItemNode(head(fitems)));
      const fbndsIt = head(tail(fitems));
      const fbndsNd = xafItemNode(fbndsIt);
      const fbody = tail(tail(fitems));
      const fstar = al_equal(fhn, "let*");
      const [bchg, b2, nb] = xafXformLetBnds(al_at(fbndsNd, 1n), bound, bound, fstar, flags, null, null);
      const [bdchg, bd2] = xafXformItems(fbody, nb, flags);
      const any1 = (al_truthy(flatChg) ? flatChg : (al_truthy(bchg) ? bchg : bdchg));
      const cur = (
        al_truthy(any1)
          ? xafMkListNode(cons(
            head(fitems),
            cons(
              xafItemWithNode(fbndsIt, (al_truthy(bchg) ? xafMkListNode(b2, al_at(fbndsNd, 2n)) : fbndsNd)),
              bd2
            )
          ), al_at(fnd, 2n))
          : nd
      );
      const [flat2, fnd2] = (
  (al_truthy(bdchg) &&
    al_truthy(al_at(flags, 0n)) &&
    (!bound.has("let*")) &&
    (al_equal(fhn, "let") || al_equal(fhn, "let*")))
    ? xafFlattenLetLoop(cur, null, null, null, bound)
    : [null, cur]
);
      const any2 = (al_truthy(any1) ? any1 : flat2);
      const c2items = al_at(fnd2, 1n);
      const c2hn = xafSymLow(xafItemNode(head(c2items)));
      const c2bnds = xafItemNode(head(tail(c2items)));
      const c2body = tail(tail(c2items));
      const [resChg, resNd] = (
  (al_truthy(al_at(flags, 1n)) &&
    al_equal(c2hn, "let*") &&
    pairp(c2body) &&
    (tail(c2body) === null) &&
    al_eq(al_at(c2bnds, 0n), sym("list")))
    ? (() => {
      const [tchg, tnd] = xafTryThreadLetstar(head(c2items), head(tail(c2items)), head(c2body), al_at(fnd2, 2n), bound);
      if (al_truthy(tchg)) {
        return [true, tnd];
      } else {
        return [any2, fnd2];
      }
    })()
    : [any2, fnd2]
);
      if ((al_truthy(al_at(flags, 4n)) && (!(al_truthy(al_at(flags, 5n)))))) {
        const [m2chg, m2nd] = xafTryFoldT2(resNd, bound, null);
        if (al_truthy(m2chg)) {
          return [true, m2nd];
        } else {
          return [resChg, resNd];
        }
      } else {
        return [resChg, resNd];
      }
    }
  }
}

/** Orchestrate then-guard `and` folding, else-if `cond` flattening, and Tier 1/Tier 2 folding on `if` forms. */
export function xafXformIfForm(nd: unknown, bound: unknown, flags: unknown): unknown {
  const items = al_at(nd, 1n);
  const [achg, a2] = xafXformItems(tail(items), bound, flags);
  const cur = (al_truthy(achg) ? xafMkListNode(cons(head(items), a2), al_at(nd, 2n)) : nd);
  const [gchg, gnd] = (al_truthy(al_at(flags, 3n)) ? xafTryThenGuard(cur, bound) : [null, cur]);
  const cur2 = (al_truthy(gchg) ? gnd : cur);
  const [cchg, cnd] = (al_truthy(al_at(flags, 2n)) ? xafTryElseifToCond(cur2, bound) : [null, cur2]);
  const cur3 = (al_truthy(cchg) ? cnd : cur2);
  const any1 = (al_truthy(achg) ? achg : (al_truthy(gchg) ? gchg : cchg));
  if (((!(al_truthy(al_at(flags, 4n)))) || al_truthy(al_at(flags, 5n)))) {
    return [any1, cur3];
  } else {
    const [t1chg, t1nd] = (al_equal(xafListHeadLow(cur3), "if") ? xafTryFoldIfT1(cur3, bound) : [null, cur3]);
    if (al_truthy(t1chg)) {
      return [true, t1nd];
    } else {
      const [t2chg, t2nd] = xafTryFoldT2(cur3, bound, null);
      if (al_truthy(t2chg)) {
        return [true, t2nd];
      } else {
        return [any1, cur3];
      }
    }
  }
}

/** Partition optional `-> RetType` and `!cap` annotations from a function definition's body items. */
export function xafSkipDefunHeader(rest: unknown): unknown {
  const h1 = (
    (pairp(rest) &&
      al_equal(xafSymLow(xafItemNode(head(rest))), "->") &&
      pairp(tail(rest)) &&
      pairp(tail(tail(rest))))
      ? [head(rest), head(tail(rest))]
      : null
  );
  const r1 = ((h1 === null) ? rest : tail(tail(rest)));
  const c0 = ((pairp(r1) && pairp(tail(r1))) ? xafItemNode(head(r1)) : null);
  const isCap = (
    (!(c0 === null))
      ? al_or(
        (
          al_truthy(xafIsSymNode(c0))
            ? (al_bool((al_len(al_at(c0, 2n)) > 0n)) && al_bool((al_at(al_at(c0, 2n), 0n) === 33n)))
            : null
        ),
        () => (
          al_eq(al_at(c0, 0n), sym("list"))
            ? (
              pairp(al_at(c0, 1n))
                ? (() => {
                  const s = xafSymLow(xafItemNode(head(al_at(c0, 1n))));
                  return (al_bool((!(s === null))) && (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 33n))));
                })()
                : null
            )
            : null
        )
      )
      : null
  );
  if (al_truthy(isCap)) {
    return [xafAppend(h1, [head(r1)]), tail(r1)];
  } else {
    return [h1, r1];
  }
}

/** Partition an optional `-> RetType` return-type annotation from a `lambda` body list. */
export function xafSkipLambdaHeader(rest: unknown): unknown {
  if ((pairp(rest) &&
    al_equal(xafSymLow(xafItemNode(head(rest))), "->") &&
    pairp(tail(rest)) &&
    pairp(tail(tail(rest))))) {
    return [[head(rest), head(tail(rest))], tail(tail(rest))];
  } else {
    return [null, rest];
  }
}

/** Separate leading `requires`/`ensures`/`decreases`/`invariant` contracts so formatting does not rewrite them. */
export function xafSkipDefunContracts(rest: unknown, acc: unknown): unknown {
  if ((pairp(rest) && pairp(tail(rest)))) {
    const hn = xafListHeadLow(xafItemNode(head(rest)));
    if ((al_equal(hn, "requires") ||
      al_equal(hn, "ensures") ||
      al_equal(hn, "decreases") ||
      al_equal(hn, "invariant"))) {
      return xafSkipDefunContracts(tail(rest), cons(head(rest), acc));
    } else {
      return [reverse(acc), rest];
    }
  } else {
    return [reverse(acc), rest];
  }
}

/**
 * Transform only the member definitions (`def`, `def-`, `defun`, `defun-local` with a body, fixed-arity or
 * rest-symbol) of a `trait` or `impl` body; headers and bodyless declarations keep their source form.
 */
// local
function xafXformTraitMembers(items: unknown, bound: unknown, flags: unknown, acc: unknown, anyChg: unknown): unknown {
  if ((items === null)) {
    return [anyChg, reverse(acc)];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    const xs = ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n))) ? al_at(nd, 1n) : null);
    const defp = (
      (!(xs === null))
        ? (
          al_truthy(xafDefunHeadP(xafSymLow(xafItemNode(head(xs)))))
            ? ((xafListLen(xs) >= 4n) ? xafParamSpecNodeP(xafItemNode(nth(2n, xs))) : null)
            : null
        )
        : null
    );
    if ((defp === null)) {
      return xafXformTraitMembers(tail(items), bound, flags, cons(it, acc), anyChg);
    } else {
      const [chg, nd2] = xafXformNode(nd, bound, flags);
      const it2 = (al_truthy(chg) ? xafItemWithNode(it, nd2) : it);
      return xafXformTraitMembers(tail(items), bound, flags, cons(it2, acc), (al_truthy(anyChg) ? anyChg : chg));
    }
  }
}

/**
 * Declaration-level handler for `(trait (C a) [:super ...] ...)` and `(impl [<constraints>] (C T) ...)`:
 * never rewrite or fold the form itself, its header, or a bodyless method declaration; only descend into member bodies.
 */
// local
function xafXformTraitImplForm(nd: unknown, hn: unknown, items: unknown, bound: unknown, flags: unknown): unknown {
  const [hdr, members] = xafSplitTraitImplHdr(hn, tail(items));
  const h0 = xafItemNode(head(hdr));
  const b0 = ((al_equal(hn, "trait") &&
    al_eq(al_at(h0, 0n), sym("list")) &&
    pairp(al_at(h0, 1n)) &&
    pairp(tail(al_at(h0, 1n)))) ? mapPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(tail(al_at(h0, 1n)), al_map_get_or(bound, "__xaf_fn_tparams__", new Map()))) : ((al_equal(hn, "impl") &&
    pairp(tail(hdr)) &&
    al_eq(al_at(h0, 0n), sym("list")) &&
    pairp(al_at(h0, 1n))) ? mapPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(al_at(h0, 1n), al_map_get_or(bound, "__xaf_fn_tparams__", new Map()))) : bound));
  const [chg, ms] = xafXformTraitMembers(members, b0, flags, null, null);
  return xafRetListIf(chg, cons(head(items), xafAppend(hdr, ms)), al_at(nd, 2n), nd);
}

/** Top-level CST node transformer; folds discovered templates in preorder before descending. */
export function xafXformNode(nd: unknown, bound: unknown, flags: unknown): unknown {
  if ((al_truthy(al_at(flags, 5n)) && al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
    const head_2 = xafItemNode(head(al_at(nd, 1n)));
    const name = xafSymLow(head_2);
    if (((name === null) ||
      al_truthy(xafDiscSkipFormP(name, bound)) ||
      al_truthy(xafT2BadTmplHeadP(head_2)))) {
      return xafXformNodeInner(nd, bound, flags);
    } else {
      const [folded, result] = xafTryFoldT2(nd, bound, true);
      if (al_truthy(folded)) {
        return [true, result];
      } else {
        return xafXformNodeInner(nd, bound, flags);
      }
    }
  } else {
    return xafXformNodeInner(nd, bound, flags);
  }
}

/** Check whether a head symbol belongs to the skip-untouched special/declaration forms (fast first-byte dispatch). */
// local
function xafSkipHeadP(hn: string, c0: bigint): boolean {
  switch (c0) {
    case 113n:
    {
      return (al_equal(hn, "quote") || al_equal(hn, "quasiquote"));
    }
    case 117n:
    {
      return (al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"));
    }
    case 100n:
    {
      return (al_equal(hn, "defmacro") || (al_equal(hn, "defstruct") || al_equal(hn, "data")));
    }
    case 95n:
    {
      return al_equal(hn, "__xa_vec_lit");
    }
    case 115n:
    {
      return al_equal(hn, "struct");
    }
    case 101n:
    {
      return (al_equal(hn, "export") || (al_equal(hn, "extern-c") || al_equal(hn, "export-c")));
    }
    case 105n:
    {
      return al_equal(hn, "import");
    }
    case 108n:
    {
      return al_equal(hn, "law");
    }
    case 98n:
    {
      return al_equal(hn, "bidi-law");
    }
    case 118n:
    {
      return al_equal(hn, "verify-theorem");
    }
    default:
    {
      return null;
    }
  }
}

/** Transform a normal function-call list node, skipping head inspection and `xaf-finish-list-node` in standard mode. */
// local
function xafXformCallDefault(nd: unknown, items: unknown, bound: unknown, flags: unknown): unknown {
  if (((!(al_truthy(al_at(flags, 4n)))) &&
    (!(al_eq(al_at(xafItemNode(head(items)), 0n), sym("list")))))) {
    const [chg, xs2] = xafXformItems(tail(items), bound, flags);
    if (al_truthy(chg)) {
      return [true, xafMkListNode(cons(head(items), xs2), al_at(nd, 2n))];
    } else {
      return [null, nd];
    }
  } else {
    const [chg, xs2] = xafXformItems(items, bound, flags);
    return xafFinishListNode(chg, xs2, al_at(nd, 2n), nd, bound, flags);
  }
}

/** Recognize a `def` or `lambda` parameter-list node: a parenthesized list, `nil`, or a bare rest symbol. */
// local
function xafParamSpecNodeP(nd: unknown): unknown {
  return (al_eq(al_at(nd, 0n), sym("list")) ? true : xafIsSymNode(nd));
}

/** Extend `bmap` with all parameter names from a list, empty `nil`, or bare rest-symbol parameter spec. */
// local
function xafBindParamSpec(nd: unknown, bmap: unknown): unknown {
  if (al_eq(al_at(nd, 0n), sym("list"))) {
    return xafBindParamsMap(al_at(nd, 1n), bmap);
  } else if (al_truthy(xafIsSymNode(nd))) {
    const s = al_at(nd, 2n);
    if (al_equal(s, "nil")) {
      return bmap;
    } else {
      return mapPut(bmap, s, true);
    }
  } else {
    return bmap;
  }
}

/** Dispatch lexical-scope-aware AST transformations across all Alien special forms and function calls. */
export function xafXformNodeInner(nd: unknown, bound: unknown, flags: unknown): unknown {
  const k = al_at(nd, 0n);
  if ((!(al_eq(k, sym("list"))))) {
    return [null, nd];
  } else {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return [null, nd];
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (((hn === null) || (al_len(hn) === 0n))) {
        return xafXformCallDefault(nd, items, bound, flags);
      } else {
        const c0 = al_at(hn, 0n);
        if ((al_truthy(xafSkipHeadP(hn, c0)) ||
          al_truthy(xafIsUserMacP(hn, bound)) ||
          (al_truthy(al_at(flags, 4n)) &&
            (al_equal(hn, "requires") ||
              al_equal(hn, "ensures") ||
              al_equal(hn, "decreases") ||
              al_equal(hn, "invariant") ||
              al_truthy(xafIsT1ActiveHeadP(hn, bound)))))) {
          return [null, nd];
        } else {
          switch (c0) {
            case 100n:
            {
              if ((al_truthy(xafDefunHeadP(hn)) &&
                (xafListLen(items) >= 4n) &&
                al_truthy(xafParamSpecNodeP(xafItemNode(nth(2n, items)))))) {
                const hdrNd = xafItemNode(head(tail(items)));
                const pNd = xafItemNode(nth(2n, items));
                const b1 = (
                  (al_eq(al_at(hdrNd, 0n), sym("list")) &&
                    pairp(al_at(hdrNd, 1n)) &&
                    pairp(tail(al_at(hdrNd, 1n))))
                    ? mapPut(bound, "__xaf_fn_tparams__", xafBindTparamsMap(tail(al_at(hdrNd, 1n)), al_map_get_or(bound, "__xaf_fn_tparams__", new Map())))
                    : bound
                );
                const b2 = xafBindParamSpec(pNd, b1);
                const [hdr, rest1] = xafSkipDefunHeader(tail(tail(tail(items))));
                const [ctrs, body] = xafSkipDefunContracts(rest1, null);
                const [chg, body2] = xafXformItems(body, b2, flags);
                return xafRetListIf(chg, cons(
                  head(items),
                  cons(head(tail(items)), cons(nth(2n, items), xafAppend(hdr, xafAppend(ctrs, body2))))
                ), al_at(nd, 2n), nd);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 109n:
            {
              if ((al_equal(hn, "module") && (xafListLen(items) >= 3n))) {
                const modn = xafSymLow(xafItemNode(head(tail(items))));
                const mmacs = xafCollectModMacs(tail(tail(items)), null);
                const mtypes = bound.get("__xaf_mtypes__");
                const mb00 = xafAddMacNames(null, mmacs, bound);
                const mb0 = (
                  ((!(modn === null)) && (!(mtypes === null)) && mtypes.has(modn))
                    ? mapPut(mb00, "__xaf_types__", mtypes.get(modn))
                    : mb00
                );
                if (al_truthy(al_at(flags, 4n))) {
                  const mmods = bound.get("__xaf_mmods__");
                  const mexports = bound.get("__xaf_mexports__");
                  const ftd = bound.get("__xaf_file_topdefs__");
                  const mfctx = xafBuildFoldCtxInit(tail(tail(items)), true, ftd);
                  const maconf = xafCollectAliasConflicts(tail(tail(items)), mmods, new Map());
                  const mb = mapPut(mb0, "__xaf_fold_ctx__", mfctx);
                  const [chg, b2] = xafXformScopeItems(tail(tail(items)), mb, flags, mmods, mexports, maconf, null, null);
                  return xafRetListIf(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2n), nd);
                } else {
                  const [chg, b2] = xafXformDeclItems(tail(tail(items)), mb0, flags, null, null);
                  return xafRetListIf(chg, cons(head(items), cons(head(tail(items)), b2)), al_at(nd, 2n), nd);
                }
              } else if ((al_equal(hn, "mv-let") &&
                (xafListLen(items) >= 4n) &&
                al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
                const vitems = al_at(xafItemNode(head(tail(items))), 1n);
                const b2 = xafBindParamsMap(vitems, bound);
                const [chg1, p2] = xafXformNode(xafItemNode(nth(2n, items)), bound, flags);
                const [chg2, bd2] = xafXformItems(tail(tail(tail(items))), b2, flags);
                return xafFinishListNode((al_truthy(chg1) ? chg1 : chg2), cons(head(items), cons(head(tail(items)), cons(xafItemWithNode(nth(2n, items), p2), bd2))), al_at(nd, 2n), nd, bound, flags);
              } else if ((al_equal(hn, "match") && (xafListLen(items) >= 2n))) {
                const [chg1, s2] = xafXformNode(xafItemNode(head(tail(items))), bound, flags);
                const [chg2, c2] = xafXformMatchCls(tail(tail(items)), bound, flags, null, null);
                return xafFinishListNode((al_truthy(chg1) ? chg1 : chg2), cons(head(items), cons(xafItemWithNode(head(tail(items)), s2), c2)), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 108n:
            {
              if (((al_equal(hn, "let") || al_equal(hn, "let*")) && (xafListLen(items) >= 3n))) {
                return xafXformLetForm(nd, hn, bound, flags);
              } else if ((al_equal(hn, "lambda") &&
                (xafListLen(items) >= 3n) &&
                al_truthy(xafParamSpecNodeP(xafItemNode(head(tail(items))))))) {
                const b2 = xafBindParamSpec(xafItemNode(head(tail(items))), bound);
                const [lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
                const [chg, bd2] = xafXformItems(lbody, b2, flags);
                return xafFinishListNode(chg, cons(head(items), cons(head(tail(items)), xafAppend(lhdr, bd2))), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 112n:
            {
              if ((al_equal(hn, "par-let") && (xafListLen(items) >= 3n))) {
                return xafXformLetForm(nd, hn, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 98n:
            {
              if ((al_equal(hn, "bind") &&
                (xafListLen(items) >= 4n) &&
                al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
                const vitems = al_at(xafItemNode(head(tail(items))), 1n);
                const b2 = xafBindParamsMap(vitems, bound);
                const [chg1, p2] = xafXformNode(xafItemNode(nth(2n, items)), bound, flags);
                const [chg2, bd2] = xafXformItems(tail(tail(tail(items))), b2, flags);
                return xafFinishListNode((al_truthy(chg1) ? chg1 : chg2), cons(head(items), cons(head(tail(items)), cons(xafItemWithNode(nth(2n, items), p2), bd2))), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 105n:
            {
              if (al_equal(hn, "if")) {
                return xafXformIfForm(nd, bound, flags);
              } else if ((al_equal(hn, "impl") && (bound.get(hn) === null) && (xafListLen(items) >= 2n))) {
                return xafXformTraitImplForm(nd, hn, items, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 116n:
            {
              if ((al_equal(hn, "trait") && (bound.get(hn) === null) && (xafListLen(items) >= 2n))) {
                return xafXformTraitImplForm(nd, hn, items, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 99n:
            {
              if (al_equal(hn, "cond")) {
                const [chg, cls2] = xafXformClauses(null, tail(items), bound, flags, null, null);
                return xafFinishListNode(chg, cons(head(items), cls2), al_at(nd, 2n), nd, bound, flags);
              } else if ((al_equal(hn, "case") && (xafListLen(items) >= 2n))) {
                const [chg1, k2] = xafXformNode(xafItemNode(head(tail(items))), bound, flags);
                const [chg2, c2] = xafXformClauses(true, tail(tail(items)), bound, flags, null, null);
                return xafFinishListNode((al_truthy(chg1) ? chg1 : chg2), cons(head(items), cons(xafItemWithNode(head(tail(items)), k2), c2)), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 114n:
            {
              if (al_equal(hn, "recv-match")) {
                const [chg, c2] = xafXformMatchCls(tail(items), bound, flags, null, null);
                return xafFinishListNode(chg, cons(head(items), c2), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 45n:
            {
              if ((al_equal(hn, "->>") && pairp(tail(items)))) {
                const [chg1, init2] = xafXformNode(xafItemNode(head(tail(items))), bound, flags);
                const [chg2, steps2] = xafXformThreadSteps(tail(tail(items)), bound, flags, null, null);
                return xafFinishListNode((al_truthy(chg1) ? chg1 : chg2), cons(
                  head(items),
                  cons((al_truthy(chg1) ? xafItemWithNode(head(tail(items)), init2) : head(tail(items))), steps2)
                ), al_at(nd, 2n), nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            case 97n:
            case 111n:
            {
              if ((al_truthy(al_at(flags, 3n)) &&
                (al_equal(hn, "and") || al_equal(hn, "or")) &&
                (!bound.has(hn)) &&
                pairp(tail(items)))) {
                const [achg, a2] = xafXformItems(tail(items), bound, flags);
                const [fchg, flatA, ftrail] = xafFlattenAndorItems(a2, hn, null, null, al_at(nd, 2n), null);
                return xafFinishListNode((al_truthy(achg) ? achg : fchg), cons(head(items), flatA), ftrail, nd, bound, flags);
              } else {
                return xafXformCallDefault(nd, items, bound, flags);
              }
            }
            default:
            {
              return xafXformCallDefault(nd, items, bound, flags);
            }
          }
        }
      }
    }
  }
}

/** Splice nested same-operator `(and ...)` or `(or ...)` children while preserving comments and skipping 0-arg forms. */
export function xafFlattenAndorItems(items: unknown, op: unknown, acc: unknown, accTrail: unknown, origTrail: unknown, chg: unknown): unknown {
  if ((items === null)) {
    return [chg, reverse(acc), xafAppend(accTrail, origTrail)];
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    if ((al_equal(xafListHeadLow(nd), op) && pairp(tail(al_at(nd, 1n))))) {
      const cargs = tail(al_at(nd, 1n));
      const lead = xafAppend(xafStripBlankTriv(xafItemTriv(it), null), xafItemExtraCmts(head(al_at(nd, 1n))));
      const eol = xafItemEol(it);
      const cargs2 = ((lead === null) ? cargs : cons(xafPrependTrivToItem(lead, head(cargs)), tail(cargs)));
      const ctrail0 = xafStripBlankTriv(al_at(nd, 2n), null);
      const ctrail = ((al_len(eol) > 0n) ? xafAppend(ctrail0, [cons(sym("cmt"), eol)]) : ctrail0);
      const rem = tail(items);
      if ((pairp(rem) && (!(ctrail === null)))) {
        return xafFlattenAndorItems(cons(xafPrependTrivToItem(ctrail, head(rem)), tail(rem)), op, xafRevAppend(cargs2, acc), accTrail, origTrail, true);
      } else {
        return xafFlattenAndorItems(rem, op, xafRevAppend(cargs2, acc), xafAppend(accTrail, ctrail), origTrail, true);
      }
    } else {
      return xafFlattenAndorItems(tail(items), op, cons(it, acc), accTrail, origTrail, chg);
    }
  }
}

/**
 * Scan string literal state across [i, end)
 * Count leading ASCII space characters on a line to compute relative indentation shifts.
 */
export function xafCountLeadSpaces(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return 0n;
  } else if ((al_at(s, i) === 32n)) {
    return al_wrap((1n + xafCountLeadSpaces(s, al_wrap((i + 1n)), n)));
  } else {
    return 0n;
  }
}

/** Shift indentation of subsequent lines in a verbatim span while leaving multi-line string/|symbol| bodies untouched. */
export function xafReindentLines(s: unknown, i: unknown, n: unknown, delta: unknown, instr: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const nl = bytesFindByte(s, i, 10n);
    const lend = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    const line = al_sub(s, i, lend);
    const nlS = ((nl < 0n) ? "" : "\n");
    const instr2 = xafScanMode(s, i, lend, instr, null);
    if ((al_truthy(xafLitP(instr)) || (al_len(line) === 0n))) {
      return xafReindentLines(s, nxt, n, delta, instr2, cons((line + nlS), acc));
    } else {
      const lsp = xafCountLeadSpaces(s, i, lend);
      const nind = al_wrap((lsp + delta));
      const cind = ((nind < 0n) ? 0n : nind);
      const rest = al_sub(s, al_wrap((i + lsp)), lend);
      return xafReindentLines(s, nxt, n, delta, instr2, cons((xafSpaces(cind) + rest + nlS), acc));
    }
  }
}

/** Emit an untouched source span verbatim, reindenting continuation lines only when its starting column changed. */
export function xafReindentSpan(src: unknown, st: unknown, en: unknown, oldCol: unknown, newCol: unknown): unknown {
  const raw = al_sub(src, st, en);
  if (((oldCol === newCol) || (!al_truthy(xafHasNl(raw))))) {
    return raw;
  } else {
    const nl = bytesFindByte(raw, 0n, 10n);
    const first = al_sub(raw, 0n, al_wrap((nl + 1n)));
    const instr1 = xafScanMode(raw, 0n, nl, null, null);
    const delta = al_wrap((newCol - oldCol));
    return (first + xafReindentLines(raw, al_wrap((nl + 1n)), al_len(raw), delta, instr1, null));
  }
}

/** Render leading blank lines and `;` comments aligned to the target column. */
export function xafEmitTriv(triv: unknown, col: unknown, acc: unknown): unknown {
  if ((triv === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const t0 = head(triv);
    if (al_eq(head(t0), sym("blank"))) {
      return xafEmitTriv(tail(triv), col, cons("\n", acc));
    } else {
      return xafEmitTriv(tail(triv), col, cons((xafSpaces(col) + tail(t0) + "\n"), acc));
    }
  }
}

/** Close a formatted S-expression, breaking onto a new indented line if trailing comments are present. */
export function xafEmitClose(bodyS: unknown, trail: unknown, col: unknown): unknown {
  const trS = xafEmitTriv(xafStripBlankTriv(trail, null), col, null);
  const needNl = ((al_len(trS) > 0n) ? true : xafHasTrailingLineCmt(bodyS));
  if (al_truthy(needNl)) {
    return (bodyS + "\n" + trS + xafSpaces(col) + ")");
  } else {
    return (bodyS + ")");
  }
}

/** Emit a CST item's node followed by any attached same-line EOL comment. */
export function xafEmitItemBody(src: unknown, it: unknown, col: unknown): unknown {
  const s = xafEmitNode(src, xafItemNode(it), col);
  const eol = xafItemEol(it);
  if ((al_len(eol) > 0n)) {
    return (s + " " + eol);
  } else {
    return s;
  }
}

/** Render a sequence of CST items one per line aligned to a common column. */
export function xafEmitLinesLoop(src: unknown, items: unknown, col: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = head(items);
    const tr = xafEmitTriv(xafItemTriv(it), col, null);
    const bs = xafEmitItemBody(src, it, col);
    const sep = ((tail(items) === null) ? "" : "\n");
    return xafEmitLinesLoop(src, tail(items), col, cons((tr + xafSpaces(col) + bs + sep), acc));
  }
}

/** Render `let`/`let*` binding pairs aligned under the opening binding paren, keeping comments intact. */
export function xafEmitLetBnds(src: unknown, bitems: unknown, bcol: unknown, acc: unknown, firstp: unknown): unknown {
  if ((bitems === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = head(bitems);
    const tr = xafEmitTriv(xafItemTriv(it), bcol, null);
    const bs = xafEmitItemBody(src, it, bcol);
    const sep = ((tail(bitems) === null) ? "" : "\n");
    if ((al_truthy(firstp) && (al_len(tr) === 0n))) {
      return xafEmitLetBnds(src, tail(bitems), bcol, cons((bs + sep), acc), null);
    } else {
      const pfx = (al_truthy(firstp) ? ("\n" + tr + xafSpaces(bcol)) : (tr + xafSpaces(bcol)));
      return xafEmitLetBnds(src, tail(bitems), bcol, cons((pfx + bs + sep), acc), null);
    }
  }
}

/** Render one `cond` clause inline if short and comment-free, otherwise as a multi-line indented block. */
export function xafEmitCondClause(src: unknown, ci: unknown, col: unknown): unknown {
  const cnd = xafItemNode(ci);
  const tr = xafEmitTriv(xafItemTriv(ci), col, null);
  const eol = xafItemEol(ci);
  const eolS = ((al_len(eol) > 0n) ? (" " + eol) : "");
  if ((!(al_eq(al_at(cnd, 0n), sym("list"))))) {
    return (tr + xafSpaces(col) + xafEmitNode(src, cnd, col) + eolS);
  } else {
    const citems = al_at(cnd, 1n);
    if (((citems === null) || (xafNodeStart(cnd) >= 0n))) {
      return (tr + xafSpaces(col) + xafEmitNode(src, cnd, col) + eolS);
    } else if ((xafListLen(citems) === 2n)) {
      const tIt = head(citems);
      const bIt = head(tail(citems));
      const tTr = xafStripBlankTriv(xafItemTriv(tIt), null);
      const ts = xafEmitItemBody(src, tIt, al_wrap((col + 1n)));
      const bTr = xafItemTriv(bIt);
      const bsInline = xafEmitItemBody(src, bIt, (col + 2n + al_len(ts)));
      const inlineOk = (
        al_bool((tTr === null)) &&
        (
          al_bool((bTr === null)) &&
          (
            al_bool((al_at(cnd, 2n) === null)) &&
            (
              al_bool((!al_truthy(xafHasNl(ts)))) &&
              (
                al_bool((!al_truthy(xafHasTrailingLineCmt(ts)))) &&
                (
                  al_bool((!al_truthy(xafHasNl(bsInline)))) &&
                  (
                    al_bool((!al_truthy(xafHasTrailingLineCmt(bsInline)))) &&
                    al_bool(((col + 3n + al_len(ts) + al_len(bsInline)) <= 78n))
                  )
                )
              )
            )
          )
        )
      );
      if (al_truthy(inlineOk)) {
        return (tr + xafSpaces(col) + "(" + ts + " " + bsInline + ")" + eolS);
      } else {
        const bcol = al_wrap((col + 1n));
        const ttrS = xafEmitTriv(tTr, bcol, null);
        const tHdr = ((tTr === null) ? ("(" + ts) : ("(\n" + ttrS + xafSpaces(bcol) + ts));
        const btrS = xafEmitTriv(bTr, bcol, null);
        const bs = xafEmitItemBody(src, bIt, bcol);
        const inner = (tHdr + "\n" + btrS + xafSpaces(bcol) + bs);
        return (tr + xafSpaces(col) + xafEmitClose(inner, al_at(cnd, 2n), bcol) + eolS);
      }
    } else {
      const tIt = head(citems);
      const tTr = xafStripBlankTriv(xafItemTriv(tIt), null);
      const bcol = al_wrap((col + 1n));
      const ts = xafEmitItemBody(src, tIt, bcol);
      const tHdr = ((tTr === null) ? ("(" + ts) : ("(\n" + xafEmitTriv(tTr, bcol, null) + xafSpaces(bcol) + ts));
      const restS = xafEmitLinesLoop(src, tail(citems), bcol, null);
      const inner = (tHdr + "\n" + restS);
      return (tr + xafSpaces(col) + xafEmitClose(inner, al_at(cnd, 2n), bcol) + eolS);
    }
  }
}

/** Render all clauses of a `cond` form separated by newlines. */
export function xafEmitCondClauses(src: unknown, cls: unknown, col: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = xafEmitCondClause(src, head(cls), col);
    const sep = ((tail(cls) === null) ? "" : "\n");
    return xafEmitCondClauses(src, tail(cls), col, cons((s + sep), acc));
  }
}

/** Scan backward for `/` to separate module prefixes from base symbol names. */
export function xafFindLastSlash(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xafFindLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Strip any `mod/` qualifier from a symbol to recognize aliased Tier 1 layout forms. */
export function xafBaseSymName(hn: unknown): unknown {
  if ((hn === null)) {
    return null;
  } else {
    const sl = xafFindLastSlash(hn, al_wrap((al_len(hn) - 1n)));
    if ((sl < 0n)) {
      return hn;
    } else {
      return al_sub(hn, al_wrap((sl + 1n)), al_len(hn));
    }
  }
}

/** Try rendering call arguments onto one line; return nil if any argument has comments or newlines. */
export function xafEmitInlineArgs(src: unknown, items: unknown, col: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = head(items);
    const tr = xafItemTriv(it);
    const eol = xafItemEol(it);
    const s = xafEmitNode(src, xafItemNode(it), col);
    if (((!(tr === null)) || (al_len(eol) > 0n) || al_truthy(xafHasNl(s)))) {
      return null;
    } else {
      return xafEmitInlineArgs(src, tail(items), (col + 1n + al_len(s)), cons((" " + s), acc));
    }
  }
}

/** Render a function definition's optional `-> RetType` and `!cap` annotations inline when single-line, or cleanly aligned when multiline. */
export function xafEmitDefunHdr(src: unknown, hdr: unknown, col: unknown, hdrCol: unknown): unknown {
  if ((hdr === null)) {
    return "";
  } else {
    const hs = xafEmitInlineArgs(src, hdr, hdrCol, null);
    if ((!(hs === null))) {
      return hs;
    } else {
      const hcol = al_wrap((col + 2n));
      const aIt = head(hdr);
      if ((pairp(tail(hdr)) &&
        al_equal(xafSymLow(xafItemNode(aIt)), "->") &&
        (al_len(xafItemEol(aIt)) === 0n) &&
        (xafItemTriv(head(tail(hdr))) === null))) {
        const aTr = xafEmitTriv(xafItemTriv(aIt), hcol, null);
        const rS = xafEmitItemBody(src, head(tail(hdr)), al_wrap((hcol + 3n)));
        const rest = tail(tail(hdr));
        const restS = ((rest === null) ? "" : ("\n" + xafEmitLinesLoop(src, rest, hcol, null)));
        return ("\n" + aTr + xafSpaces(hcol) + "-> " + rS + restS);
      } else {
        return ("\n" + xafEmitLinesLoop(src, hdr, hcol, null));
      }
    }
  }
}

/**
 * Render additional `trait` (`:super <arg>`) or parameterized `impl` (`<trait-app>`) header items
 * on the opening line when comment-free, breaking to `col + 2` only for leading trivia or prior EOL comments.
 */
// local
function xafEmitTraitHdrRest(src: string, items: readonly (readonly unknown[])[], col: bigint, curCol: bigint, acc: XafStrList): string {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const it = head(items);
    const tr = xafItemTriv(it);
    const eol = xafItemEol(it);
    const needNl = (al_bool((curCol < 0n)) || al_bool((!(tr === null))));
    const icol = (al_truthy(needNl) ? al_wrap((col + 2n)) : al_wrap((curCol + 1n)));
    const pfx = (al_truthy(needNl) ? ("\n" + xafEmitTriv(tr, icol, null) + xafSpaces(icol)) : " ");
    const bs = xafEmitItemBody(src, it, icol);
    const nextCol = (((al_len(eol) > 0n) || al_truthy(xafHasNl(bs))) ? -1n : al_wrap((icol + al_len(bs))));
    return xafEmitTraitHdrRest(src, tail(items), col, nextCol, cons((pfx + bs), acc));
  }
}

/**
 * Wave-T11 trait and impl arm of `xaf-emit-node`: lays out a `trait`/`impl` form's header items and its members,
 * keeping the first header item on the head line when it carries no leading trivia.
 */
export function xafEmitTraitImpl(src: unknown, hn: unknown, args: unknown, hdS: unknown, trail: unknown, col: unknown): unknown {
  const [hdr, members] = xafSplitTraitImplHdr(hn, args);
  const a0 = head(hdr);
  const hdrS = (
    (xafItemTriv(a0) === null)
      ? (() => {
        const a0Col = (col + al_len(hn) + 2n);
        const a0S = xafEmitItemBody(src, a0, a0Col);
        const endCol = (
          ((al_len(xafItemEol(a0)) > 0n) || al_truthy(xafHasNl(a0S)))
            ? -1n
            : al_wrap((a0Col + al_len(a0S)))
        );
        return (" " + a0S + xafEmitTraitHdrRest(src, tail(hdr), col, endCol, null));
      })()
      : xafEmitTraitHdrRest(src, hdr, col, -1n, null)
  );
  const restS = ((members === null) ? "" : ("\n" + xafEmitLinesLoop(src, members, al_wrap((col + 2n)), null)));
  return xafEmitClose(("(" + hdS + hdrS + restS), trail, al_wrap((col + 2n)));
}

/** Pretty-print a CST node: verbatim-reindent unmodified spans and lay out rewritten forms cleanly. */
export function xafEmitNode(src: unknown, nd: unknown, col: unknown): unknown {
  const st = xafNodeStart(nd);
  if ((st >= 0n)) {
    return xafReindentSpan(src, st, xafNodeEnd(nd), xafNodeCol(nd), col);
  } else {
    const k = al_at(nd, 0n);
    if (al_eq(k, sym("atom"))) {
      return al_at(nd, 1n);
    } else if (al_eq(k, sym("quote"))) {
      const qi = al_at(nd, 2n);
      const qtr = xafStripBlankTriv(xafItemTriv(qi), null);
      if ((qtr === null)) {
        return (al_at(nd, 1n) + xafEmitItemBody(src, qi, al_wrap((col + al_len(al_at(nd, 1n))))));
      } else {
        return (al_at(nd, 1n) + "\n" + xafEmitTriv(qtr, col, null) + xafSpaces(col) + xafEmitItemBody(src, qi, col));
      }
    } else if (al_eq(k, sym("dot"))) {
      const items = al_at(nd, 1n);
      const tailIt = al_at(nd, 2n);
      const trail = al_at(nd, 3n);
      const inlHd = ((trail === null) ? xafEmitInlineArgs(src, items, al_wrap((col + 1n)), null) : null);
      const tTr = xafItemTriv(tailIt);
      const tEol = xafItemEol(tailIt);
      const tS = (
        ((!(inlHd === null)) && (tTr === null) && (al_len(tEol) === 0n))
          ? xafEmitNode(src, xafItemNode(tailIt), (col + 4n + al_len(inlHd)))
          : null
      );
      if (((!(inlHd === null)) &&
        (!(tS === null)) &&
        (!al_truthy(xafHasNl(tS))) &&
        ((col + 5n + al_len(inlHd) + al_len(tS)) <= 80n))) {
        return ("(" + al_sub(inlHd, 1n, al_len(inlHd)) + " . " + tS + ")");
      } else {
        const bcol = al_wrap((col + 2n));
        const hdS = xafEmitLinesLoop(src, items, bcol, null);
        const tTrS = xafEmitTriv(tTr, bcol, null);
        const tBs = xafEmitItemBody(src, tailIt, al_wrap((bcol + 2n)));
        return xafEmitClose(("(\n" + hdS + "\n" + tTrS + xafSpaces(bcol) + ". " + tBs), trail, bcol);
      }
    } else if (al_eq(k, sym("vec"))) {
      const items = al_at(nd, 1n);
      const trail = al_at(nd, 2n);
      if ((items === null)) {
        return xafEmitClose("#(", trail, al_wrap((col + 2n)));
      } else {
        const inl = ((trail === null) ? xafEmitInlineArgs(src, items, al_wrap((col + 2n)), null) : null);
        if (((!(inl === null)) && ((col + 2n + al_len(inl)) <= 78n))) {
          return ("#(" + al_sub(inl, 1n, al_len(inl)) + ")");
        } else {
          return xafEmitClose(("#(\n" + xafEmitLinesLoop(src, items, al_wrap((col + 2n)), null)), trail, al_wrap((col + 2n)));
        }
      }
    } else if (al_eq(k, sym("list"))) {
      const items = al_at(nd, 1n);
      const trail = al_at(nd, 2n);
      if ((items === null)) {
        return xafEmitClose("(", trail, al_wrap((col + 2n)));
      } else {
        const hdIt = head(items);
        const hdNd = xafItemNode(hdIt);
        const hn = xafSymLow(hdNd);
        const args = tail(items);
        const hdS = xafEmitNode(src, hdNd, al_wrap((col + 1n)));
        if (al_truthy(xafItemHasCmtsP(hdIt))) {
          const hdTr = xafStripBlankTriv(xafItemTriv(hdIt), null);
          const hdB = xafEmitItemBody(src, hdIt, ((hdTr === null) ? al_wrap((col + 1n)) : al_wrap((col + 2n))));
          const pfx = (
            (hdTr === null)
              ? ("(" + hdB)
              : ("(\n" + xafEmitTriv(hdTr, al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + hdB)
          );
          const restS = ((args === null) ? "" : ("\n" + xafEmitLinesLoop(src, args, al_wrap((col + 2n)), null)));
          return xafEmitClose((pfx + restS), trail, al_wrap((col + 2n)));
        } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
          pairp(args) &&
          pairp(tail(args)) &&
          al_eq(al_at(xafItemNode(head(args)), 0n), sym("list")))) {
          const bndsIt = head(args);
          const bndsNd = xafItemNode(bndsIt);
          const bitems = al_at(bndsNd, 1n);
          const bndsTr = xafStripBlankTriv(xafItemTriv(bndsIt), null);
          const bndsEol = xafItemEol(bndsIt);
          const bndsEolS = ((al_len(bndsEol) > 0n) ? (" " + bndsEol) : "");
          const bcol = ((bndsTr === null) ? (col + al_len(hn) + 3n) : al_wrap((col + 3n)));
          const bstr = (
            (bitems === null)
              ? xafEmitClose("(", al_at(bndsNd, 2n), bcol)
              : xafEmitClose(("(" + xafEmitLetBnds(src, bitems, bcol, null, true)), al_at(bndsNd, 2n), bcol)
          );
          const bodyS = xafEmitLinesLoop(src, tail(args), al_wrap((col + 2n)), null);
          const inner = (
            (bndsTr === null)
              ? ("(" + hdS + " " + bstr + bndsEolS + "\n" + bodyS)
              : ("(" + hdS + "\n" + xafEmitTriv(bndsTr, al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + bstr + bndsEolS + "\n" + bodyS)
          );
          return xafEmitClose(inner, trail, al_wrap((col + 2n)));
        } else if ((al_equal(hn, "->>") && pairp(args))) {
          const initIt = head(args);
          const steps = tail(args);
          const initTr = xafStripBlankTriv(xafItemTriv(initIt), null);
          const initS = xafEmitItemBody(src, initIt, al_wrap((col + 5n)));
          if ((steps === null)) {
            if ((initTr === null)) {
              return xafEmitClose(("(->> " + initS), trail, al_wrap((col + 2n)));
            } else {
              return xafEmitClose(("(->>\n" + xafEmitTriv(initTr, al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + xafEmitItemBody(src, initIt, al_wrap((col + 2n)))), trail, al_wrap((col + 2n)));
            }
          } else {
            const stS = xafEmitLinesLoop(src, steps, al_wrap((col + 2n)), null);
            const hdr = (
              ((initTr === null) && (!al_truthy(xafHasNl(initS))))
                ? ("(->> " + initS + "\n")
                : ("(->>\n" + xafEmitTriv(initTr, al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + xafEmitItemBody(src, initIt, al_wrap((col + 2n))) + "\n")
            );
            return xafEmitClose((hdr + stS), trail, al_wrap((col + 2n)));
          }
        } else if (al_equal(hn, "cond")) {
          if ((args === null)) {
            return xafEmitClose("(cond", trail, al_wrap((col + 2n)));
          } else {
            const cs = xafEmitCondClauses(src, args, al_wrap((col + 2n)), null);
            return xafEmitClose(("(cond\n" + cs), trail, al_wrap((col + 2n)));
          }
        } else if ((al_equal(hn, "if") && (xafListLen(args) >= 2n))) {
          const tIt = head(args);
          const tS = xafEmitItemBody(src, tIt, al_wrap((col + 4n)));
          const tTr = xafStripBlankTriv(xafItemTriv(tIt), null);
          const bS = xafEmitLinesLoop(src, tail(args), al_wrap((col + 2n)), null);
          const hdr = (
            (tTr === null)
              ? ("(if " + tS + "\n")
              : ("(if\n" + xafEmitTriv(tTr, al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + xafEmitItemBody(src, tIt, al_wrap((col + 2n))) + "\n")
          );
          return xafEmitClose((hdr + bS), trail, al_wrap((col + 2n)));
        } else if ((al_truthy(xafDefunHeadP(hn)) &&
          (xafListLen(args) >= 3n) &&
          (!al_truthy(xafItemHasCmtsP(head(args)))) &&
          (!al_truthy(xafItemHasCmtsP(head(tail(args))))))) {
          const [hdr, body] = xafSkipDefunHeader(tail(tail(args)));
          const nmCol = (col + al_len(hn) + 2n);
          const nmS = xafEmitItemBody(src, head(args), nmCol);
          const nmMl = xafHasNl(nmS);
          const psCol = (al_truthy(nmMl) ? al_wrap((col + 2n)) : al_wrap((al_wrap((nmCol + al_len(nmS))) + 1n)));
          const psSep = (al_truthy(nmMl) ? ("\n" + xafSpaces(psCol)) : " ");
          const psS = xafEmitItemBody(src, head(tail(args)), psCol);
          const hdrCol = (
            al_truthy(xafHasNl(psS))
              ? al_wrap((col + 2n))
              : al_wrap((al_wrap((psCol + al_len(psS))) + 1n))
          );
          const hdrS = xafEmitDefunHdr(src, hdr, col, hdrCol);
          const bS = xafEmitLinesLoop(src, body, al_wrap((col + 2n)), null);
          return xafEmitClose(("(" + hdS + " " + nmS + psSep + psS + hdrS + "\n" + bS), trail, al_wrap((col + 2n)));
        } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
          (xafListLen(args) >= 3n) &&
          (!al_truthy(xafItemHasCmtsP(head(args)))))) {
          const vsS = xafEmitItemBody(src, head(args), (col + al_len(hn) + 2n));
          const prIt = head(tail(args));
          const prS = xafEmitItemBody(src, prIt, (col + al_len(hn) + 3n + al_len(vsS)));
          const bS = xafEmitLinesLoop(src, tail(tail(args)), al_wrap((col + 2n)), null);
          const hdr = (
            ((xafItemTriv(prIt) === null) &&
              (!al_truthy(xafHasNl(prS))) &&
              ((col + al_len(hn) + 4n + al_len(vsS) + al_len(prS)) <= 84n))
              ? ("(" + hdS + " " + vsS + " " + prS + "\n")
              : ("(" + hdS + " " + vsS + "\n" + xafEmitTriv(xafItemTriv(prIt), al_wrap((col + 2n)), null) + xafSpaces(al_wrap((col + 2n))) + xafEmitItemBody(src, prIt, al_wrap((col + 2n))) + "\n")
          );
          return xafEmitClose((hdr + bS), trail, al_wrap((col + 2n)));
        } else if ((al_equal(hn, "lambda") && pairp(args) && (!al_truthy(xafItemHasCmtsP(head(args)))))) {
          const [lhdr, lbody] = xafSkipLambdaHeader(tail(args));
          const psCol = (col + al_len(hn) + 2n);
          const psS = xafEmitItemBody(src, head(args), psCol);
          const hdrCol = (
            al_truthy(xafHasNl(psS))
              ? al_wrap((col + 2n))
              : al_wrap((al_wrap((psCol + al_len(psS))) + 1n))
          );
          const hdrS = xafEmitDefunHdr(src, lhdr, col, hdrCol);
          const restS = ((lbody === null) ? "" : ("\n" + xafEmitLinesLoop(src, lbody, al_wrap((col + 2n)), null)));
          return xafEmitClose(("(" + hdS + " " + psS + hdrS + restS), trail, al_wrap((col + 2n)));
        } else if ((pairp(args) &&
          (al_equal(hn, "case") || al_equal(hn, "match") || al_equal(hn, "module")) &&
          (!al_truthy(xafItemHasCmtsP(head(args)))))) {
          const a0S = xafEmitItemBody(src, head(args), (col + al_len(hn) + 2n));
          const restS = (
            (tail(args) === null)
              ? ""
              : ("\n" + xafEmitLinesLoop(src, tail(args), al_wrap((col + 2n)), null))
          );
          return xafEmitClose(("(" + hdS + " " + a0S + restS), trail, al_wrap((col + 2n)));
        } else if ((pairp(args) &&
          al_truthy(xafTraitImplHeadP(hn)) &&
          al_eq(al_at(xafItemNode(head(args)), 0n), sym("list")))) {
          return xafEmitTraitImpl(src, hn, args, hdS, trail, col);
        } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena") || al_equal(hn, "recv-match"))) {
          if ((args === null)) {
            return xafEmitClose(("(" + hdS), trail, al_wrap((col + 2n)));
          } else {
            return xafEmitClose(("(" + hdS + "\n" + xafEmitLinesLoop(src, args, al_wrap((col + 2n)), null)), trail, al_wrap((col + 2n)));
          }
        } else if (al_truthy((() => {
          const bn = xafBaseSymName(hn);
          return (
            pairp(args) &&
            (
              al_bool((xafListLen(args) >= 3n)) &&
              (
                al_equal(bn, "if-let") ||
                (al_equal(bn, "when") || (al_equal(bn, "unless") || al_equal(bn, "when-let")))
              )
            )
          );
        })())) {
          const a0It = head(args);
          const a0S = xafEmitItemBody(src, a0It, (col + 2n + al_len(hdS)));
          const restS = xafEmitLinesLoop(src, tail(args), al_wrap((col + 2n)), null);
          if (((xafItemTriv(a0It) === null) &&
            (!al_truthy(xafHasNl(a0S))) &&
            ((col + 3n + al_len(hdS) + al_len(a0S)) <= 76n))) {
            return xafEmitClose(("(" + hdS + " " + a0S + "\n" + restS), trail, al_wrap((col + 2n)));
          } else {
            return xafEmitClose(("(" + hdS + "\n" + xafEmitLinesLoop(src, args, al_wrap((col + 2n)), null)), trail, al_wrap((col + 2n)));
          }
        } else {
          const inl = (
            ((trail === null) && (!al_truthy(xafHasNl(hdS))))
              ? xafEmitInlineArgs(src, args, (col + 1n + al_len(hdS)), null)
              : null
          );
          if (((!(inl === null)) && ((col + 2n + al_len(hdS) + al_len(inl)) <= 80n))) {
            return ("(" + hdS + inl + ")");
          } else if ((args === null)) {
            return xafEmitClose(("(" + hdS), trail, al_wrap((col + 2n)));
          } else {
            const a0It = head(args);
            const a0S = xafEmitItemBody(src, a0It, (col + 2n + al_len(hdS)));
            if (((xafItemTriv(a0It) === null) &&
              (!al_truthy(xafHasNl(a0S))) &&
              ((col + 3n + al_len(hdS) + al_len(a0S)) <= 76n))) {
              const restS = (
                (tail(args) === null)
                  ? ""
                  : ("\n" + xafEmitLinesLoop(src, tail(args), al_wrap((col + 2n)), null))
              );
              return xafEmitClose(("(" + hdS + " " + a0S + restS), trail, al_wrap((col + 2n)));
            } else {
              return xafEmitClose(("(" + hdS + "\n" + xafEmitLinesLoop(src, args, al_wrap((col + 2n)), null)), trail, al_wrap((col + 2n)));
            }
          }
        }
      }
    } else {
      return "";
    }
  }
}

/** Render top-level CST items as fragments for a single final join with the shebang and trailing trivia. */
export function xafEmitTopLoop(src: unknown, items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    const tr = xafEmitTriv(xafItemTriv(it), 0n, null);
    const bs = xafEmitItemBody(src, it, 0n);
    return xafEmitTopLoop(src, tail(items), cons("\n", cons(bs, cons(tr, acc))));
  }
}

/** Join formatted fragments once before checking the output against the compiler reader. */
export function xafEmitChecked(src: string, sbPfx: string, items: unknown, trail: unknown): unknown {
  const gitems = xafGuardLeadShebang(sbPfx, items);
  const body = xafEmitTopLoop(src, gitems, [sbPfx]);
  const out = bytesConcat(reverse(cons(xafEmitTriv(trail, 0n, null), body)));
  return xafCheckedOut(sbPfx, out);
}

/**
 * The compiler's own reader (pure builtin try-parse-lisp) is the oracle for what is valid source. Run it inside
 * an arena and drop the parsed AST immediately on ok so large files never pin tens of MB on the GC heap.
 */
export function xafRefParse(src: string): XafParseRes {
  {
    // with-arena
    const r = tryParseLisp(src);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return cons(true, null);
    } else {
      return cons(null, al_at(r, 1n));
    }
  }
}

/** Bar-quote a bare atom (escaping '|' and '\') so a leading `#!` symbol cannot become a byte-0 shebang. */
export function xafBarEscapeAtom(s: string, i: bigint, n: bigint, acc: XafStrList): string {
  if ((i >= n)) {
    return bytesConcat(reverse(cons("|", acc)));
  } else {
    const c = al_at(s, i);
    if ((c === 124n)) {
      return xafBarEscapeAtom(s, al_wrap((i + 1n)), n, cons("\\|", acc));
    } else if ((c === 92n)) {
      return xafBarEscapeAtom(s, al_wrap((i + 1n)), n, cons("\\\\", acc));
    } else {
      return xafBarEscapeAtom(s, al_wrap((i + 1n)), n, cons(al_sub(s, i, al_wrap((i + 1n))), acc));
    }
  }
}

/** Guard the first top-level item against starting at byte offset 0 with `#!` when the input had no shebang. */
export function xafGuardLeadShebang(sbPfx: string, items: unknown): unknown {
  if (((al_len(sbPfx) > 0n) || (items === null))) {
    return items;
  } else {
    const it = head(items);
    const nd = xafItemNode(it);
    if (((xafItemTriv(it) === null) &&
      al_eq(al_at(nd, 0n), sym("atom")) &&
      al_truthy((() => {
        const raw = al_at(nd, 1n);
        return (
          al_bool((al_len(raw) >= 2n)) &&
          (al_bool((al_at(raw, 0n) === 35n)) && al_bool((al_at(raw, 1n) === 33n)))
        );
      })()))) {
      const raw = al_at(nd, 1n);
      const qraw = xafBarEscapeAtom(raw, 0n, al_len(raw), ["|"]);
      const nnd = [sym("atom"), qraw, al_at(nd, 2n), -1n, -1n, 0n, true];
      return cons(xafMkItem(null, nnd, xafItemEol(it)), tail(items));
    } else {
      return items;
    }
  }
}

/** Advance past ASCII whitespace and `;`-to-newline comments during zero-CST raw prescanning. */
// local
function xafRawSkipWs(src: string, i: bigint, n: bigint): bigint {
  const p = bytesSkipWs(src, i);
  if ((p >= n)) {
    return n;
  } else if ((al_at(src, p) === 59n)) {
    const nl = bytesFindByte(src, al_wrap((p + 1n)), 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return xafRawSkipWs(src, al_wrap((nl + 1n)), n);
    }
  } else {
    return p;
  }
}

/** Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, returning `(values ok next-pos)` without CST allocation. */
// local
function xafRawSkipBalanced(src: string, i: bigint, n: bigint, depth: bigint): unknown {
  const p = xafRawSkipWs(src, i, n);
  if ((p >= n)) {
    return [null, n];
  } else {
    const c = al_at(src, p);
    if ((c === 41n)) {
      if ((depth <= 1n)) {
        return [true, al_wrap((p + 1n))];
      } else {
        return xafRawSkipBalanced(src, al_wrap((p + 1n)), n, al_wrap((depth - 1n)));
      }
    } else if ((c === 40n)) {
      return xafRawSkipBalanced(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)));
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      return xafRawSkipBalanced(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)));
    } else if (((c === 34n) || (c === 124n))) {
      const [ok, endPos, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, c, 0n);
      if ((ok === null)) {
        return [null, n];
      } else {
        return xafRawSkipBalanced(src, endPos, n, depth);
      }
    } else if (((c === 39n) || (c === 96n))) {
      return xafRawSkipBalanced(src, al_wrap((p + 1n)), n, depth);
    } else if ((c === 44n)) {
      const step = (((al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      return xafRawSkipBalanced(src, al_wrap((p + step)), n, depth);
    } else {
      const end = bytesScanAtom(src, p);
      return xafRawSkipBalanced(src, ((end <= p) ? al_wrap((p + 1n)) : end), n, depth);
    }
  }
}

/** Skip one single raw datum (used for quoted forms that `xaf-items-have-uq-or-imp-loop` does not descend into). */
// local
function xafRawSkipDatum(src: string, i: bigint, n: bigint): unknown {
  const p = xafRawSkipWs(src, i, n);
  if ((p >= n)) {
    return [null, n];
  } else {
    const c = al_at(src, p);
    if ((c === 41n)) {
      return [null, p];
    } else if ((c === 40n)) {
      return xafRawSkipBalanced(src, al_wrap((p + 1n)), n, 1n);
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      return xafRawSkipBalanced(src, al_wrap((p + 2n)), n, 1n);
    } else if (((c === 34n) || (c === 124n))) {
      const [ok, endPos, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, c, 0n);
      if ((ok === null)) {
        return [null, n];
      } else {
        return [true, endPos];
      }
    } else if (((c === 39n) || (c === 96n))) {
      return xafRawSkipDatum(src, al_wrap((p + 1n)), n);
    } else if ((c === 44n)) {
      const step = (((al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      return xafRawSkipDatum(src, al_wrap((p + step)), n);
    } else {
      const end = bytesScanAtom(src, p);
      return [true, ((end <= p) ? al_wrap((p + 1n)) : end)];
    }
  }
}

/** Scan a balanced list body (`depth >= 1`) without building CST nodes, tracking whether any unquoted `(import ...)` or non-cap `!Type` appears. */
// local
function xafScanUqAndSkip(src: string, i: bigint, n: bigint, depth: bigint, atHead: boolean, hasUq: boolean): unknown {
  const p = xafRawSkipWs(src, i, n);
  if ((p >= n)) {
    return [null, n, hasUq];
  } else {
    const c = al_at(src, p);
    if ((c === 41n)) {
      if ((depth <= 1n)) {
        return [true, al_wrap((p + 1n)), hasUq];
      } else {
        return xafScanUqAndSkip(src, al_wrap((p + 1n)), n, al_wrap((depth - 1n)), null, hasUq);
      }
    } else if ((c === 40n)) {
      if (al_truthy(hasUq)) {
        const [ok, end] = xafRawSkipBalanced(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)));
        return [ok, end, true];
      } else {
        return xafScanUqAndSkip(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)), true, null);
      }
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      const [ok, end] = xafRawSkipBalanced(src, al_wrap((p + 2n)), n, 1n);
      if ((ok === null)) {
        return [null, n, hasUq];
      } else {
        return xafScanUqAndSkip(src, end, n, depth, null, hasUq);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      const step = (((c === 44n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      const [ok, end] = xafRawSkipDatum(src, al_wrap((p + step)), n);
      if ((ok === null)) {
        return [null, n, hasUq];
      } else {
        return xafScanUqAndSkip(src, end, n, depth, null, hasUq);
      }
    } else if ((c === 34n)) {
      const [ok, end, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, 34n, 0n);
      if ((ok === null)) {
        return [null, n, hasUq];
      } else {
        return xafScanUqAndSkip(src, end, n, depth, null, hasUq);
      }
    } else if ((c === 124n)) {
      const [ok, end, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, 124n, 0n);
      if ((ok === null)) {
        return [null, n, hasUq];
      } else {
        const nuq = (
          al_truthy(hasUq)
            ? true
            : (() => {
              const low = xafBarLow(al_sub(src, p, end));
              return al_or(
                (al_truthy(atHead) ? al_equal(low, "import") : null),
                () => (
                  al_bool((al_len(low) > 1n)) &&
                  (al_bool((al_at(low, 0n) === 33n)) && al_bool((!al_truthy(xafCapSymP(low)))))
                )
              );
            })()
        );
        if (al_truthy(nuq)) {
          const [ok2, end2] = xafRawSkipBalanced(src, end, n, depth);
          return [ok2, end2, true];
        } else {
          return xafScanUqAndSkip(src, end, n, depth, null, null);
        }
      }
    } else {
      const end = bytesScanAtom(src, p);
      const nuq = (al_truthy(hasUq) ? true : (((c === 33n) && (al_wrap((end - p)) > 1n)) ? al_bool((!(al_truthy(xafCapSymP(xafFastDowncase(al_sub(src, p, end))))))) : ((al_truthy(atHead) && (al_wrap((end - p)) === 6n) && ((c === 105n) || (c === 73n))) ? al_equal(xafFastDowncase(al_sub(src, p, end)), "import") : null)));
      if (al_truthy(nuq)) {
        const [ok2, end2] = xafRawSkipBalanced(src, end, n, depth);
        return [ok2, end2, true];
      } else {
        return xafScanUqAndSkip(src, end, n, depth, null, null);
      }
    }
  }
}

/** Extract the lowercased function name (second token or `(name ...)` head) from a raw `(def* ...)` header. */
// local
function xafRawPeekDefunName(src: string, i: bigint, n: bigint): unknown {
  const p0 = xafRawSkipWs(src, i, n);
  if ((p0 >= n)) {
    return null;
  } else {
    const c0 = al_at(src, p0);
    const p = ((c0 === 40n) ? xafRawSkipWs(src, al_wrap((p0 + 1n)), n) : p0);
    if ((p >= n)) {
      return null;
    } else {
      const c = al_at(src, p);
      if (((c === 40n) || (c === 41n) || (c === 34n) || (c === 39n) || (c === 96n) || (c === 44n))) {
        return null;
      } else if ((c === 124n)) {
        const [ok, end, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, 124n, 0n);
        if (al_truthy(ok)) {
          return xafBarLow(al_sub(src, p, end));
        } else {
          return null;
        }
      } else {
        const end = bytesScanAtom(src, p);
        const raw = al_sub(src, p, end);
        if ((((c === 45n) || (c === 43n) || ((c >= 48n) && (c <= 57n))) && al_truthy(xafAtomIsNumP(raw)))) {
          return null;
        } else {
          return xafFastDowncase(raw);
        }
      }
    }
  }
}

/** Confirm a raw `has-uq` hit on one top-level form at offset `p` via exact CST `xaf-items-have-uq-or-imp-loop` inside an arena. */
// local
function xafStreamConfirmUq(src: string, p: bigint, n: bigint): string {
  {
    // with-arena
    const [st, it, _end, _ls] = xafParseOneLoop(src, p, n, 0n, null, null, null);
    if ((!(al_eq(st, sym("ok"))))) {
      return sym("err");
    } else if (al_truthy(xafItemsHaveUqOrImpLoop([it], null))) {
      return sym("yes");
    } else {
      return sym("no");
    }
  }
}

/** Preserve declarations for scope analysis instead of skipping them as raw data. */
// local
function xafPrescanDecl(src: string, pos: bigint, n: bigint, decls: readonly (readonly unknown[])[], ldefs: ReadonlyMap<unknown, unknown>, hasUq: boolean): unknown {
  const [st, item, end, _ls] = xafParseOneLoop(src, pos, n, 0n, null, null, null);
  if (al_eq(st, sym("ok"))) {
    return xafStreamPrescan(src, end, n, cons(item, decls), ldefs, hasUq);
  } else {
    return [sym("err"), null, ldefs, hasUq];
  }
}

/** Skip a non-declaration list, confirming the first suspected unique type or import against exact CST syntax. */
// local
function xafPrescanListBody(src: string, start: bigint, body: bigint, n: bigint, decls: readonly (readonly unknown[])[], ldefs: ReadonlyMap<unknown, unknown>, hasUq: boolean, scanUq: boolean): unknown {
  const [ok, end, foundUq] = xafScanUqAndSkip(src, body, n, 1n, null, scanUq);
  if ((ok === null)) {
    return [sym("err"), null, ldefs, hasUq];
  } else if (((!al_truthy(hasUq)) && al_truthy(foundUq))) {
    const cf = xafStreamConfirmUq(src, start, n);
    if (al_eq(cf, sym("err"))) {
      return [sym("err"), null, ldefs, hasUq];
    } else {
      return xafStreamPrescan(src, end, n, decls, ldefs, al_eq(cf, sym("yes")));
    }
  } else {
    return xafStreamPrescan(src, end, n, decls, ldefs, hasUq);
  }
}

/** Pass 1 of streaming formatter: scan top-level forms collecting declaration CST items, local def names, and `!Type`/`import` presence. */
// local
function xafStreamPrescan(src: string, i: bigint, n: bigint, decls: readonly (readonly unknown[])[], ldefs: ReadonlyMap<unknown, unknown>, hasUq: boolean): unknown {
  const p = xafRawSkipWs(src, i, n);
  if ((p >= n)) {
    return [sym("ok"), reverse(decls), ldefs, hasUq];
  } else {
    const c = al_at(src, p);
    if ((c === 41n)) {
      return [sym("err"), null, ldefs, hasUq];
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      const step = (((c === 44n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      const [ok, end] = xafRawSkipDatum(src, al_wrap((p + step)), n);
      if ((ok === null)) {
        return [sym("err"), null, ldefs, hasUq];
      } else {
        return xafStreamPrescan(src, end, n, decls, ldefs, hasUq);
      }
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      const [ok, end] = xafRawSkipBalanced(src, al_wrap((p + 2n)), n, 1n);
      if ((ok === null)) {
        return [sym("err"), null, ldefs, hasUq];
      } else {
        return xafStreamPrescan(src, end, n, decls, ldefs, hasUq);
      }
    } else if ((c === 34n)) {
      const [ok, end, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, 34n, 0n);
      if ((ok === null)) {
        return [sym("err"), null, ldefs, hasUq];
      } else {
        return xafStreamPrescan(src, end, n, decls, ldefs, hasUq);
      }
    } else if ((c === 124n)) {
      const [ok, end, _ls] = xafSkipLitLoop(src, al_wrap((p + 1n)), n, 124n, 0n);
      if ((ok === null)) {
        return [sym("err"), null, ldefs, hasUq];
      } else {
        const nuq = (
          al_truthy(hasUq)
            ? hasUq
            : (() => {
              const low = xafBarLow(al_sub(src, p, end));
              return (
                al_bool((al_len(low) > 1n)) &&
                (al_bool((al_at(low, 0n) === 33n)) && al_bool((!al_truthy(xafCapSymP(low)))))
              );
            })()
        );
        return xafStreamPrescan(src, end, n, decls, ldefs, nuq);
      }
    } else if ((c === 40n)) {
      const hp = xafRawSkipWs(src, al_wrap((p + 1n)), n);
      if ((hp >= n)) {
        return [sym("err"), null, ldefs, hasUq];
      } else {
        const hc = al_at(src, hp);
        if ((hc === 41n)) {
          return xafStreamPrescan(src, al_wrap((hp + 1n)), n, decls, ldefs, hasUq);
        } else if ((hc === 124n)) {
          return xafPrescanDecl(src, p, n, decls, ldefs, hasUq);
        } else if (((hc === 40n) ||
          (hc === 34n) ||
          (hc === 39n) ||
          (hc === 96n) ||
          (hc === 44n) ||
          ((hc === 35n) && (al_wrap((hp + 1n)) < n) && (al_at(src, al_wrap((hp + 1n))) === 40n)))) {
          return xafPrescanListBody(src, p, hp, n, decls, ldefs, hasUq, hasUq);
        } else {
          const hend = bytesScanAtom(src, hp);
          const hlen = al_wrap((hend - hp));
          const hn = xafFastDowncase(al_sub(src, hp, hend));
          if (al_equal(hn, "module")) {
            const [ok, end] = xafRawSkipBalanced(src, hend, n, 1n);
            if ((ok === null)) {
              return [sym("err"), null, ldefs, hasUq];
            } else if ((al_wrap((al_wrap((end - p)) * 4n)) > n)) {
              return [sym("fallback"), null, ldefs, hasUq];
            } else {
              return xafPrescanDecl(src, p, n, decls, ldefs, hasUq);
            }
          } else if ((al_equal(hn, "defmacro") ||
            al_equal(hn, "import") ||
            al_equal(hn, "type") ||
            al_equal(hn, "struct") ||
            al_equal(hn, "defstruct") ||
            al_equal(hn, "data") ||
            al_equal(hn, "trait") ||
            al_equal(hn, "impl"))) {
            return xafPrescanDecl(src, p, n, decls, ldefs, hasUq);
          } else if (al_truthy(xafDefunHeadP(hn))) {
            const hp2 = xafRawSkipWs(src, hend, n);
            const polyHdr = (al_bool((hp2 < n)) && al_bool((al_at(src, hp2) === 40n)));
            const fn = xafRawPeekDefunName(src, hend, n);
            const ldefs2 = ((fn === null) ? ldefs : mapPut(ldefs, fn, true));
            if (al_truthy(polyHdr)) {
              return xafPrescanDecl(src, p, n, decls, ldefs2, hasUq);
            } else {
              return xafPrescanListBody(src, p, hend, n, decls, ldefs2, hasUq, hasUq);
            }
          } else {
            const nuq0 = (
              al_truthy(hasUq)
                ? hasUq
                : (al_bool((hc === 33n)) && (al_bool((hlen > 1n)) && al_bool((!al_truthy(xafCapSymP(hn))))))
            );
            return xafPrescanListBody(src, p, hend, n, decls, ldefs, hasUq, nuq0);
          }
        }
      }
    } else {
      const end = bytesScanAtom(src, p);
      const nuq = (
        al_truthy(hasUq)
          ? hasUq
          : (
            al_bool((c === 33n)) &&
            (
              al_bool((al_wrap((end - p)) > 1n)) &&
              al_bool((!(al_truthy(xafCapSymP(xafFastDowncase(al_sub(src, p, end)))))))
            )
          )
      );
      return xafStreamPrescan(src, end, n, decls, ldefs, nuq);
    }
  }
}

/** Pass 2 of streaming formatter: parse and check one top-level form at a time inside its own small arena. */
// local
function xafStreamCheckLoop(src: string, pos: bigint, n: bigint, ls: bigint, b0: ReadonlyMap<unknown, unknown>, flags: readonly unknown[]): string {
  const step = (() => {
    const [st, it, nextPos, nextLs] = xafParseOneLoop(src, pos, n, ls, null, null, null);
    if (al_eq(st, sym("eof"))) {
      return [sym("eof"), nextPos, nextLs];
    } else if (al_eq(st, sym("err"))) {
      return [sym("err"), 0n, 0n];
    } else {
      const nd = xafItemNode(it);
      if (al_equal(xafListHeadLow(nd), "type")) {
        return [sym("ok"), nextPos, nextLs];
      } else {
        const [chg, _nd2] = xafXformNode(nd, b0, flags);
        return [(al_truthy(chg) ? sym("changed") : sym("ok")), nextPos, nextLs];
      }
    }
  })();
  const st = al_at(step, 0n);
  if (al_eq(st, sym("ok"))) {
    return xafStreamCheckLoop(src, al_at(step, 1n), n, al_at(step, 2n), b0, flags);
  } else if (al_eq(st, sym("eof"))) {
    return sym("clean");
  } else if (al_eq(st, sym("changed"))) {
    return sym("changed");
  } else {
    return sym("err");
  }
}

/** Format already-parsed CST items (building scope tables, transforming, emitting, and checking rewritten output). */
// local
function xafFormatParsed(src: string, flags: readonly unknown[], items: unknown, trail: unknown): unknown {
  const sbPfx = al_sub(src, 0n, xafShebangEnd(src));
  const hasUq = xafItemsHaveUqOrImpLoop(items, null);
  const initB = (al_truthy(hasUq) ? mapPut(new Map(), "__xaf_uq_file__", true) : new Map());
  const [b0, mmods, mexports] = xafCollectMacrosWithMods(items, initB);
  if (al_truthy(al_vec_get_or(flags, 4n, null))) {
    const fctx0 = xafBuildFoldCtxInit(items, null, null);
    const aconf = xafCollectAliasConflicts(items, mmods, new Map());
    const tim = xafCollectTraitImplDefs(items, new Map());
    const b0t = ((al_len(tim) === 0n) ? b0 : mapPut(b0, "__xaf_tim_defs__", tim));
    const b1 = mapPut(mapPut(mapPut(mapPut(b0t, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2n)), "__xaf_fold_ctx__", fctx0);
    const [chg, items2] = xafXformScopeItems(items, b1, flags, mmods, mexports, aconf, null, null);
    if ((!al_truthy(chg))) {
      return [true, null, src];
    } else {
      return xafEmitChecked(src, sbPfx, items2, trail);
    }
  } else {
    const [chg, items2] = xafXformDeclItems(items, b0, flags, null, null);
    if ((!al_truthy(chg))) {
      return [true, null, src];
    } else {
      return xafEmitChecked(src, sbPfx, items2, trail);
    }
  }
}

/** Parse, collect scope/macro tables, transform, emit, and re-parse-check a source string. */
export function xafFormatChecked(src: string, flags: readonly unknown[]): unknown {
  const [ok, items, trail] = xafParseCst(src);
  if ((ok === null)) {
    return [null, ("internal reader disagreement (parse-lisp accepts this source): " + items), null];
  } else {
    return xafFormatParsed(src, flags, items, trail);
  }
}

/** Run full-file CST formatting inside an arena, deferring `xaf-ref-parse` to syntax-error fallback and rewritten-output validation. */
// local
function xafFormatFull(src: string, flags: readonly unknown[]): unknown {
  const res = (() => {
    const [ok, items, trail] = xafParseCst(src);
    if ((ok === null)) {
      return [sym("parse-err"), items, null];
    } else {
      const [fok, chg, out] = xafFormatParsed(src, flags, items, trail);
      return [fok, chg, out];
    }
  })();
  if (al_eq(al_at(res, 0n), sym("parse-err"))) {
    const ref = xafRefParse(src);
    if (al_truthy(head(ref))) {
      return [null, ("internal reader disagreement (parse-lisp accepts this source): " + al_at(res, 1n)), null];
    } else {
      return [null, tail(ref), null];
    }
  } else {
    return [al_at(res, 0n), al_at(res, 1n), al_at(res, 2n)];
  }
}

/** Verify rewritten output still parses and preserves the exact byte-0 shebang prefix (fail closed). */
export function xafCheckedOut(sbPfx: string, out: string): unknown {
  const chk = xafRefParse(out);
  const outSb = al_sub(out, 0n, xafShebangEnd(out));
  if ((head(chk) === null)) {
    return [null, ("internal error: rewritten output does not parse: " + tail(chk)), null];
  } else if ((!(al_equal(outSb, sbPfx)))) {
    return [null, "internal error: rewritten output altered byte-0 shebang prefix", null];
  } else {
    return [true, true, out];
  }
}

/** Public formatting pipeline: use per-form arena streaming on large standard-mode inputs, falling back to full-file CST emit on edits or `try-parse-lisp` on parse errors. */
export function xafFormatSource(src: string, flags: readonly unknown[]): unknown {
  const n = al_len(src);
  if ((al_truthy(al_vec_get_or(flags, 4n, null)) || (n <= 4096n))) {
    return xafFormatFull(src, flags);
  } else {
    const sbEnd = xafShebangEnd(src);
    const start = (((sbEnd > 0n) && (al_at(src, al_wrap((sbEnd - 1n))) === 10n)) ? al_wrap((sbEnd - 1n)) : sbEnd);
    const [pst, decls, ldefs, hasUq0] = xafStreamPrescan(src, sbEnd, n, null, new Map(), null);
    if (al_eq(pst, sym("err"))) {
      return xafFormatFull(src, flags);
    } else if (al_eq(pst, sym("fallback"))) {
      return xafFormatFull(src, flags);
    } else {
      const hasUq = (al_truthy(hasUq0) ? hasUq0 : xafItemsHaveUqOrImpLoop(decls, null));
      const initB0 = (al_truthy(hasUq) ? mapPut(new Map(), "__xaf_uq_file__", true) : new Map());
      const initB = ((al_len(ldefs) > 0n) ? mapPut(initB0, "__xaf_ldef_set__", ldefs) : initB0);
      const [b0, _mm, _me] = xafCollectMacrosWithMods(decls, initB);
      const res = xafStreamCheckLoop(src, start, n, sbEnd, b0, flags);
      if (al_eq(res, sym("clean"))) {
        return [true, null, src];
      } else {
        return xafFormatFull(src, flags);
      }
    }
  }
}

/** Lexicographically compare two strings byte-by-byte for deterministic candidate tie-breaking. */
export function xafDiscStrCmpLoop(a: string, b: string, i: bigint, na: bigint, nb: bigint): bigint {
  if (((i >= na) && (i >= nb))) {
    return 0n;
  } else if ((i >= na)) {
    return -1n;
  } else if ((i >= nb)) {
    return 1n;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca < cb)) {
      return -1n;
    } else if ((ca > cb)) {
      return 1n;
    } else {
      return xafDiscStrCmpLoop(a, b, al_wrap((i + 1n)), na, nb);
    }
  }
}

/** Compare two canonical template strings to guarantee deterministic MDL ranking order. */
export function xafDiscStrCmp(a: string, b: string): bigint {
  return xafDiscStrCmpLoop(a, b, 0n, al_len(a), al_len(b));
}

/** Check that a CLI argument consists solely of ASCII decimal digits. */
export function xafDiscAllDigitsP(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xafDiscAllDigitsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Parse a bounded non-negative CLI integer (<= 9 digits, rejecting BigInt overflow). */
export function xafDiscParseNonnegInt(s: unknown): unknown {
  const n = al_len(s);
  if (((n > 0n) && (n <= 9n) && al_truthy(xafDiscAllDigitsP(s, 0n, n)))) {
    return [true, al_int(s)];
  } else {
    return [null, 0n];
  }
}

/** Verify that a `--discover-prefix` string contains only printable non-delimiter, non-slash ASCII bytes. */
export function xafDiscValidPrefixCharsP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c > 32n) && (c < 127n) && (!al_truthy(xafDelimP(c))) && (!(c === 47n)))) {
      return xafDiscValidPrefixCharsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Validate `--discover-prefix` so generated macro names are legal, non-reserved, non-gensym identifiers. */
export function xafDiscValidPrefixP(pfx: unknown): unknown {
  const n = al_len(pfx);
  if (((n === 0n) || (!(al_truthy(xafDiscValidPrefixCharsP(pfx, 0n, n)))))) {
    return null;
  } else {
    const sample = (pfx + "1");
    const low = stringDowncase(sample);
    return (
      (!al_truthy(xafAtomIsNumP(sample)))
        ? (
          al_truthy(xafValidMacroBinderP(low))
            ? (al_bool((!al_truthy(xafT2ReservedNameP(low)))) && al_bool((!al_truthy(xafIsGsSymP(low)))))
            : null
        )
        : null
    );
  }
}

/** Explicit-stack node counter that stops early once a subtree exceeds the size cap. */
export function xafDiscNodeCountLoop(stk: unknown, acc: unknown, cap: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else if ((acc > cap)) {
    return acc;
  } else {
    const nd = head(stk);
    const rem = tail(stk);
    const k = al_at(nd, 0n);
    const acc1 = al_wrap((acc + 1n));
    if (al_eq(k, sym("atom"))) {
      return xafDiscNodeCountLoop(rem, acc1, cap);
    } else if (al_eq(k, sym("quote"))) {
      return xafDiscNodeCountLoop(cons(xafItemNode(al_at(nd, 2n)), rem), acc1, cap);
    } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
      return xafDiscNodeCountLoop(xafPushItemNodes(al_at(nd, 1n), rem), acc1, cap);
    } else if (al_eq(k, sym("dot"))) {
      return xafDiscNodeCountLoop(cons(xafItemNode(al_at(nd, 2n)), xafPushItemNodes(al_at(nd, 1n), rem)), acc1, cap);
    } else {
      return xafDiscNodeCountLoop(rem, acc1, cap);
    }
  }
}

/** Measure AST node count up to a cap to filter out tiny or oversized discovery sites quickly. */
export function xafDiscNodeCountCapped(nd: unknown, cap: unknown): unknown {
  return xafDiscNodeCountLoop([nd], 0n, cap);
}

/** Strip source spans and trivia from a list of CST items. */
export function xafDiscStripSpansItems(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const nd2 = xafDiscStripSpans(xafItemNode(head(items)));
    return xafDiscStripSpansItems(tail(items), cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Remove original source spans and comments from a CST node to produce a clean synthetic template. */
export function xafDiscStripSpans(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return [sym("atom"), al_at(nd, 1n), al_at(nd, 2n), -1n, -1n, -1n, al_at(nd, 6n)];
  } else if (al_eq(k, sym("quote"))) {
    return [
      sym("quote"),
      al_at(nd, 1n),
      xafMkItem(null, xafDiscStripSpans(xafItemNode(al_at(nd, 2n))), ""),
      -1n,
      -1n,
      -1n
    ];
  } else if (al_eq(k, sym("list"))) {
    return xafMkListNode(xafDiscStripSpansItems(al_at(nd, 1n), null), null);
  } else if (al_eq(k, sym("vec"))) {
    return [sym("vec"), xafDiscStripSpansItems(al_at(nd, 1n), null), null, -1n, -1n, -1n];
  } else if (al_eq(k, sym("dot"))) {
    return [
      sym("dot"),
      xafDiscStripSpansItems(al_at(nd, 1n), null),
      xafMkItem(null, xafDiscStripSpans(xafItemNode(al_at(nd, 2n))), ""),
      null,
      -1n,
      -1n,
      -1n
    ];
  } else {
    return nd;
  }
}

/** Render list items into a canonical single-spaced string for template deduplication. */
export function xafDiscCanonItems(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = xafDiscCanonStr(xafItemNode(head(items)));
    const acc2 = ((acc === null) ? [s] : cons(s, cons(" ", acc)));
    return xafDiscCanonItems(tail(items), acc2);
  }
}

/** Serialize a normalized AST/template into a canonical string key for dedup and tie-breaking. */
export function xafDiscCanonStr(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    return al_at(nd, 1n);
  } else if (al_eq(k, sym("quote"))) {
    return (al_at(nd, 1n) + xafDiscCanonStr(xafItemNode(al_at(nd, 2n))));
  } else if (al_eq(k, sym("list"))) {
    return ("(" + xafDiscCanonItems(al_at(nd, 1n), null) + ")");
  } else if (al_eq(k, sym("vec"))) {
    return ("#(" + xafDiscCanonItems(al_at(nd, 1n), null) + ")");
  } else if (al_eq(k, sym("dot"))) {
    return ("(" + xafDiscCanonItems(al_at(nd, 1n), null) + " . " + xafDiscCanonStr(xafItemNode(al_at(nd, 2n))) + ")");
  } else {
    return "";
  }
}

/** Remove a shadowed symbol from an alpha-renaming map if present. */
export function xafDiscDelIfHas(m: unknown, k: unknown): unknown {
  if (((!(k === null)) && m.has(k))) {
    return mapDel(m, k);
  } else {
    return m;
  }
}

/** Check whether a local binder node can be safely alpha-renamed to a fresh `vN#` auto-gensym. */
export function xafDiscFreshBinderP(nd: unknown, used: unknown): unknown {
  return (
    al_truthy(xafIsSymNode(nd))
      ? (
        al_truthy(xafValidMacroBinderP(al_at(nd, 2n)))
          ? (
            al_bool((!(al_truthy(xafIsCoreSymP(al_at(nd, 2n)))))) &&
            (al_bool((!al_truthy(xafIsGsNodeP(nd)))) && al_bool((!(used.has(al_at(nd, 2n))))))
          )
          : null
      )
      : null
  );
}

/** Alpha-normalize `lambda`/`bind` parameter lists (renaming binders when scoped discovery is active). */
export function xafDiscAlphaParams(pitems: unknown, rmap: unknown, used: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((pitems === null)) {
    return [xafMkListNode(reverse(acc), null), rmap, used, gcnt];
  } else {
    const pn = xafItemNode(head(pitems));
    const nm = xafParamLhsSym(pn);
    if ((rmap.has(sym("scoped-binders")) && al_truthy(xafDiscFreshBinderP(pn, used)))) {
      const gs = ("v" + al_str(gcnt) + "#");
      return xafDiscAlphaParams(tail(pitems), mapPut(rmap, nm, gs), mapPut(used, nm, true), al_wrap((gcnt + 1n)), cons(xafMkSymItem(gs), acc));
    } else {
      return xafDiscAlphaParams(tail(pitems), xafDiscDelIfHas(rmap, nm), used, gcnt, cons(xafMkItem(null, xafDiscStripSpans(pn), ""), acc));
    }
  }
}

/** Drop pattern-bound symbols across a list of sub-patterns from the alpha-renaming map. */
export function xafDiscDelPatVarsItems(items: unknown, rmap: unknown): unknown {
  if ((items === null)) {
    return rmap;
  } else {
    return xafDiscDelPatVarsItems(tail(items), xafDiscDelPatVars(xafItemNode(head(items)), rmap));
  }
}

/** Remove `match` pattern binders from the alpha-renaming map so inner references stay unrenamed. */
export function xafDiscDelPatVars(patNd: unknown, rmap: unknown): unknown {
  const k = al_at(patNd, 0n);
  if (al_eq(k, sym("atom"))) {
    if (al_truthy(xafIsSymNode(patNd))) {
      const low = al_at(patNd, 2n);
      if ((al_equal(low, "_") || al_equal(low, "nil") || ((al_len(low) > 0n) && (al_at(low, 0n) === 58n)))) {
        return rmap;
      } else {
        return xafDiscDelIfHas(rmap, low);
      }
    } else {
      return rmap;
    }
  } else if (al_eq(k, sym("quote"))) {
    return rmap;
  } else if (al_eq(k, sym("vec"))) {
    return xafDiscDelPatVarsItems(al_at(patNd, 1n), rmap);
  } else if (al_eq(k, sym("dot"))) {
    return xafDiscDelPatVars(xafItemNode(al_at(patNd, 2n)), xafDiscDelPatVarsItems(al_at(patNd, 1n), rmap));
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(patNd, 1n);
    if (((items === null) || al_equal(xafSymLow(xafItemNode(head(items))), "quote"))) {
      return rmap;
    } else {
      return xafDiscDelPatVarsItems(tail(items), rmap);
    }
  } else {
    return rmap;
  }
}

/** Alpha-rename fresh `let`/`let*` binders to canonical `v0#`, `v1#`, ... auto-gensyms. */
export function xafDiscAlphaLetBnds(bitems: unknown, outerRmap: unknown, curRmap: unknown, usedOrig: unknown, gcnt: unknown, seqP: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return [reverse(acc), curRmap, usedOrig, gcnt];
  } else {
    const bi = head(bitems);
    const bnd = xafItemNode(bi);
    if ((al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))) {
      const lhs = xafItemNode(head(al_at(bnd, 1n)));
      const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
      const evalRmap = (al_truthy(seqP) ? curRmap : outerRmap);
      const [rhs2, u1, g1] = xafDiscAlphaNode(rhs, evalRmap, usedOrig, gcnt);
      if (al_truthy(xafDiscFreshBinderP(lhs, u1))) {
        const sym_2 = al_at(lhs, 2n);
        const gs = ("v" + al_str(g1) + "#");
        const lhs2 = [sym("atom"), gs, gs, -1n, -1n, -1n, true];
        const nbnd = xafMkListNode([xafMkItem(null, lhs2, ""), xafMkItem(null, rhs2, "")], null);
        return xafDiscAlphaLetBnds(tail(bitems), outerRmap, mapPut(curRmap, sym_2, gs), mapPut(u1, sym_2, true), al_wrap((g1 + 1n)), seqP, cons(xafMkItem(null, nbnd, ""), acc));
      } else {
        const nm = xafBndLhsSym(bnd);
        const lhs2 = xafDiscStripSpans(lhs);
        const nbnd = xafMkListNode([xafMkItem(null, lhs2, ""), xafMkItem(null, rhs2, "")], null);
        return xafDiscAlphaLetBnds(tail(bitems), outerRmap, xafDiscDelIfHas(curRmap, nm), u1, g1, seqP, cons(xafMkItem(null, nbnd, ""), acc));
      }
    } else {
      return xafDiscAlphaLetBnds(tail(bitems), outerRmap, curRmap, usedOrig, gcnt, seqP, cons(xafMkItem(null, xafDiscStripSpans(bnd), ""), acc));
    }
  }
}

/** Alpha-normalize every item in a list, threading the fresh-gensym counter. */
export function xafDiscAlphaItems(items: unknown, rmap: unknown, usedOrig: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [reverse(acc), usedOrig, gcnt];
  } else {
    const [nd2, u1, g1] = xafDiscAlphaNode(xafItemNode(head(items)), rmap, usedOrig, gcnt);
    return xafDiscAlphaItems(tail(items), rmap, u1, g1, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Alpha-normalize `case` clause bodies while preserving literal datum keys verbatim. */
export function xafDiscAlphaCaseCls(cls: unknown, rmap: unknown, usedOrig: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return [reverse(acc), usedOrig, gcnt];
  } else {
    const cnd = xafItemNode(head(cls));
    if ((al_eq(al_at(cnd, 0n), sym("list")) && pairp(al_at(cnd, 1n)))) {
      const k2 = xafDiscStripSpans(xafItemNode(head(al_at(cnd, 1n))));
      const [b2, u1, g1] = xafDiscAlphaItems(tail(al_at(cnd, 1n)), rmap, usedOrig, gcnt, null);
      const nc = xafMkListNode(cons(xafMkItem(null, k2, ""), b2), null);
      return xafDiscAlphaCaseCls(tail(cls), rmap, u1, g1, cons(xafMkItem(null, nc, ""), acc));
    } else {
      return xafDiscAlphaCaseCls(tail(cls), rmap, usedOrig, gcnt, cons(xafMkItem(null, xafDiscStripSpans(cnd), ""), acc));
    }
  }
}

/** Alpha-normalize `match`/`recv-match` clause guards and bodies while respecting pattern shadowing. */
export function xafDiscAlphaMatchCls(cls: unknown, rmap: unknown, usedOrig: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return [reverse(acc), usedOrig, gcnt];
  } else {
    const cnd = xafItemNode(head(cls));
    if ((al_eq(al_at(cnd, 0n), sym("list")) && pairp(al_at(cnd, 1n)) && pairp(tail(al_at(cnd, 1n))))) {
      const pat = xafItemNode(head(al_at(cnd, 1n)));
      const pat2 = xafDiscStripSpans(pat);
      const rmap2 = xafDiscDelPatVars(pat, rmap);
      const rest = tail(al_at(cnd, 1n));
      if ((al_equal(xafSymLow(xafItemNode(head(rest))), ":when") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest))))) {
        const [g2, u1, gc1] = xafDiscAlphaNode(xafItemNode(head(tail(rest))), rmap2, usedOrig, gcnt);
        const [bd2, u2, gc2] = xafDiscAlphaItems(tail(tail(rest)), rmap2, u1, gc1, null);
        const nc = xafMkListNode(cons(xafMkItem(null, pat2, ""), cons(xafMkSymItem(":when"), cons(xafMkItem(null, g2, ""), bd2))), null);
        return xafDiscAlphaMatchCls(tail(cls), rmap, u2, gc2, cons(xafMkItem(null, nc, ""), acc));
      } else {
        const [bd2, u1, gc1] = xafDiscAlphaItems(rest, rmap2, usedOrig, gcnt, null);
        const nc = xafMkListNode(cons(xafMkItem(null, pat2, ""), bd2), null);
        return xafDiscAlphaMatchCls(tail(cls), rmap, u1, gc1, cons(xafMkItem(null, nc, ""), acc));
      }
    } else {
      return xafDiscAlphaMatchCls(tail(cls), rmap, usedOrig, gcnt, cons(xafMkItem(null, xafDiscStripSpans(cnd), ""), acc));
    }
  }
}

/** Normalize local binders to canonical `vN#` names so structurally identical expressions cluster together. */
export function xafDiscAlphaNode(nd: unknown, rmap: unknown, usedOrig: unknown, gcnt: unknown): unknown {
  const k = al_at(nd, 0n);
  if (al_eq(k, sym("atom"))) {
    if ((al_truthy(xafIsSymNode(nd)) && rmap.has(al_at(nd, 2n)))) {
      const gs = rmap.get(al_at(nd, 2n));
      return [[sym("atom"), gs, gs, -1n, -1n, -1n, true], usedOrig, gcnt];
    } else {
      return [[sym("atom"), al_at(nd, 1n), al_at(nd, 2n), -1n, -1n, -1n, al_at(nd, 6n)], usedOrig, gcnt];
    }
  } else if (al_eq(k, sym("quote"))) {
    return [xafDiscStripSpans(nd), usedOrig, gcnt];
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return [xafMkListNode(null, null), usedOrig, gcnt];
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        return [xafDiscStripSpans(nd), usedOrig, gcnt];
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [b2, r2, u1, g1] = xafDiscAlphaLetBnds(al_at(xafItemNode(head(tail(items))), 1n), rmap, rmap, usedOrig, gcnt, al_equal(hn, "let*"), null);
        const [bd2, u2, g2] = xafDiscAlphaItems(tail(tail(items)), r2, u1, g1, null);
        return [xafMkListNode(cons(
          xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
          cons(xafMkItem(null, xafMkListNode(b2, null), ""), bd2)
        ), null), u2, g2];
      } else if ((al_equal(hn, "lambda") &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [ps2, rmap2, u1, g1] = xafDiscAlphaParams(al_at(xafItemNode(head(tail(items))), 1n), rmap, usedOrig, gcnt, null);
        const [lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
        const lhdr2 = xafDiscStripSpansItems(lhdr, null);
        const [bd2, u2, g2] = xafDiscAlphaItems(lbody, rmap2, u1, g1, null);
        return [xafMkListNode(cons(
          xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
          cons(xafMkItem(null, ps2, ""), xafAppend(lhdr2, bd2))
        ), null), u2, g2];
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
        (xafListLen(items) >= 4n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [p2, u1, g1] = xafDiscAlphaNode(xafItemNode(nth(2n, items)), rmap, usedOrig, gcnt);
        const [vs2, rmap2, u2, g2] = xafDiscAlphaParams(al_at(xafItemNode(head(tail(items))), 1n), rmap, u1, g1, null);
        const [bd2, u3, g3] = xafDiscAlphaItems(tail(tail(tail(items))), rmap2, u2, g2, null);
        return [xafMkListNode(cons(
          xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
          cons(xafMkItem(null, vs2, ""), cons(xafMkItem(null, p2, ""), bd2))
        ), null), u3, g3];
      } else if ((al_equal(hn, "case") && (xafListLen(items) >= 2n))) {
        const [k2, u1, g1] = xafDiscAlphaNode(xafItemNode(head(tail(items))), rmap, usedOrig, gcnt);
        const [c2, u2, g2] = xafDiscAlphaCaseCls(tail(tail(items)), rmap, u1, g1, null);
        return [xafMkListNode(cons(
          xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
          cons(xafMkItem(null, k2, ""), c2)
        ), null), u2, g2];
      } else if ((al_equal(hn, "match") && (xafListLen(items) >= 2n))) {
        const [s2, u1, g1] = xafDiscAlphaNode(xafItemNode(head(tail(items))), rmap, usedOrig, gcnt);
        const [c2, u2, g2] = xafDiscAlphaMatchCls(tail(tail(items)), rmap, u1, g1, null);
        return [xafMkListNode(cons(
          xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
          cons(xafMkItem(null, s2, ""), c2)
        ), null), u2, g2];
      } else if (al_equal(hn, "recv-match")) {
        const [c2, u1, g1] = xafDiscAlphaMatchCls(tail(items), rmap, usedOrig, gcnt, null);
        return [xafMkListNode(cons(xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""), c2), null), u1, g1];
      } else {
        const [xs2, u1, g1] = xafDiscAlphaItems(items, rmap, usedOrig, gcnt, null);
        return [xafMkListNode(xs2, null), u1, g1];
      }
    }
  } else {
    return [xafDiscStripSpans(nd), usedOrig, gcnt];
  }
}

/** Entry point for alpha-normalizing a candidate site (optionally renaming lambda/bind parameters in scoped mode). */
export function xafDiscAlphaNorm(nd: unknown, scopedP: unknown): unknown {
  const [nd2, u, g] = xafDiscAlphaNode(nd, (al_truthy(scopedP) ? mapPut(new Map(), sym("scoped-binders"), true) : new Map()), new Map(), 0n);
  return nd2;
}

/** Push reversed items as `'enter` frames onto the discovery DFS stack in source order. */
export function xafDiscPushRevFrames(ritems: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  if ((ritems === null)) {
    return stk;
  } else {
    return xafDiscPushRevFrames(tail(ritems), bound, fctx, cons([sym("enter"), xafItemNode(head(ritems)), bound, fctx], stk));
  }
}

/** Schedule a list of expression items for left-to-right preorder DFS site extraction. */
export function xafDiscPushItems(items: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  return xafDiscPushRevFrames(reverse(items), bound, fctx, stk);
}

/** Collect `(rhs . eval-bound)` pairs and the body scope for `let`/`let*`/`par-let` during site extraction. */
export function xafDiscPrepLetBnds(bitems: unknown, evalBound: unknown, curBound: unknown, seqP: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return [reverse(acc), curBound];
  } else {
    const bnd = xafItemNode(head(bitems));
    if ((al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))) {
      const lhsIt = head(al_at(bnd, 1n));
      const rhsNd = xafItemNode(head(tail(al_at(bnd, 1n))));
      const nm = xafBndLhsSym(bnd);
      const tag = (al_truthy(xafLhsIsUniqP(xafItemNode(lhsIt), curBound)) ? sym("uniq") : true);
      const eb = (al_truthy(seqP) ? curBound : evalBound);
      const nb = ((nm === null) ? curBound : mapPut(curBound, nm, tag));
      return xafDiscPrepLetBnds(tail(bitems), evalBound, nb, seqP, cons(cons(rhsNd, eb), acc));
    } else {
      return xafDiscPrepLetBnds(tail(bitems), evalBound, curBound, seqP, acc);
    }
  }
}

/** Push reversed `(node . bound)` pairs onto the discovery DFS stack. */
export function xafDiscPushPairsRev(rpairs: unknown, fctx: unknown, stk: unknown): unknown {
  if ((rpairs === null)) {
    return stk;
  } else {
    const p = head(rpairs);
    return xafDiscPushPairsRev(tail(rpairs), fctx, cons([sym("enter"), head(p), tail(p), fctx], stk));
  }
}

/** Schedule `case` clause body expressions onto the discovery DFS stack. */
export function xafDiscPushCaseCls(rcls: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  if ((rcls === null)) {
    return stk;
  } else {
    const cnd = xafItemNode(head(rcls));
    if ((al_eq(al_at(cnd, 0n), sym("list")) && pairp(al_at(cnd, 1n)))) {
      return xafDiscPushCaseCls(tail(rcls), bound, fctx, xafDiscPushItems(tail(al_at(cnd, 1n)), bound, fctx, stk));
    } else {
      return xafDiscPushCaseCls(tail(rcls), bound, fctx, stk);
    }
  }
}

/** Schedule `match`/`recv-match` clause guards and bodies with pattern variables bound. */
export function xafDiscPushMatchCls(rcls: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  if ((rcls === null)) {
    return stk;
  } else {
    const cnd = xafItemNode(head(rcls));
    if ((al_eq(al_at(cnd, 0n), sym("list")) && pairp(al_at(cnd, 1n)) && pairp(tail(al_at(cnd, 1n))))) {
      const patNd = xafItemNode(head(al_at(cnd, 1n)));
      const b1 = xafBindPatSpecials(patNd, bound);
      const b2 = xafBindPatVars(patNd, b1);
      const rest = tail(al_at(cnd, 1n));
      if ((al_equal(xafSymLow(xafItemNode(head(rest))), ":when") &&
        pairp(tail(rest)) &&
        pairp(tail(tail(rest))))) {
        const __th_1 = stk;
        const __th_2 = xafDiscPushItems(tail(tail(rest)), b2, fctx, __th_1);
        const __th_3 = cons([sym("enter"), xafItemNode(head(tail(rest))), b2, fctx], __th_2);
        return xafDiscPushMatchCls(tail(rcls), bound, fctx, __th_3);
      } else {
        return xafDiscPushMatchCls(tail(rcls), bound, fctx, xafDiscPushItems(rest, b2, fctx, stk));
      }
    } else {
      return xafDiscPushMatchCls(tail(rcls), bound, fctx, stk);
    }
  }
}

/** Schedule all test and body expressions of `cond` clauses onto the discovery DFS stack. */
export function xafDiscPushCondCls(rcls: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  if ((rcls === null)) {
    return stk;
  } else {
    const cnd = xafItemNode(head(rcls));
    if (al_eq(al_at(cnd, 0n), sym("list"))) {
      return xafDiscPushCondCls(tail(rcls), bound, fctx, xafDiscPushItems(al_at(cnd, 1n), bound, fctx, stk));
    } else {
      return xafDiscPushCondCls(tail(rcls), bound, fctx, stk);
    }
  }
}

/**
 * ->> steps: the expander never macro-expands a symbol step head, so never record
 * the step node itself as a fold site; only its argument subtrees.
 */
export function xafDiscPushThreadSteps(rsteps: unknown, bound: unknown, fctx: unknown, stk: unknown): unknown {
  if ((rsteps === null)) {
    return stk;
  } else {
    const snd = xafItemNode(head(rsteps));
    if ((al_eq(al_at(snd, 0n), sym("list")) &&
      pairp(al_at(snd, 1n)) &&
      al_truthy(xafIsSymNode(xafItemNode(head(al_at(snd, 1n))))))) {
      return xafDiscPushThreadSteps(tail(rsteps), bound, fctx, xafDiscPushItems(tail(al_at(snd, 1n)), bound, fctx, stk));
    } else if (al_eq(al_at(snd, 0n), sym("list"))) {
      return xafDiscPushThreadSteps(tail(rsteps), bound, fctx, cons([sym("enter"), snd, bound, fctx], stk));
    } else {
      return xafDiscPushThreadSteps(tail(rsteps), bound, fctx, stk);
    }
  }
}

/** Skip non-expression forms, quotes, contracts, defs, trait/impl declarations, and user/Tier-1 macros during discovery site extraction. */
export function xafDiscSkipFormP(hn: unknown, bound: unknown): unknown {
  return (
    al_equal(hn, "quote")
      ? true
      : (
        al_equal(hn, "quasiquote")
          ? true
          : (
            al_equal(hn, "unquote")
              ? true
              : (
                al_equal(hn, "unquote-splicing")
                  ? true
                  : (
                    al_equal(hn, "defmacro")
                      ? true
                      : (
                        al_equal(hn, "__xa_vec_lit")
                          ? true
                          : (
                            al_equal(hn, "struct")
                              ? true
                              : (
                                al_equal(hn, "defstruct")
                                  ? true
                                  : (
                                    al_equal(hn, "data")
                                      ? true
                                      : (
                                        al_equal(hn, "export")
                                          ? true
                                          : (
                                            al_equal(hn, "import")
                                              ? true
                                              : (
                                                al_equal(hn, "extern-c")
                                                  ? true
                                                  : (
                                                    al_equal(hn, "export-c")
                                                      ? true
                                                      : (
                                                        al_equal(hn, "law")
                                                          ? true
                                                          : (
                                                            al_equal(hn, "bidi-law")
                                                              ? true
                                                              : (
                                                                al_equal(hn, "verify-theorem")
                                                                  ? true
                                                                  : (
                                                                    al_equal(hn, "requires")
                                                                      ? true
                                                                      : (
                                                                        al_equal(hn, "ensures")
                                                                          ? true
                                                                          : (
                                                                            al_equal(hn, "decreases")
                                                                              ? true
                                                                              : (
                                                                                al_equal(hn, "invariant")
                                                                                  ? true
                                                                                  : (
                                                                                    al_equal(hn, "def")
                                                                                      ? true
                                                                                      : (
                                                                                        al_equal(hn, "defun")
                                                                                          ? true
                                                                                          : (
                                                                                            al_equal(hn, "def-")
                                                                                              ? true
                                                                                              : (
                                                                                                al_equal(hn, "defun-local")
                                                                                                  ? true
                                                                                                  : al_or(
                                                                                                    (al_truthy(xafTraitImplHeadP(hn)) ? al_bool((bound.get(hn) === null)) : null),
                                                                                                    () => al_or(xafIsUserMacP(hn, bound), () => xafIsT1ActiveHeadP(hn, bound))
                                                                                                  )
                                                                                              )
                                                                                          )
                                                                                      )
                                                                                  )
                                                                              )
                                                                          )
                                                                      )
                                                                  )
                                                              )
                                                          )
                                                      )
                                                  )
                                              )
                                          )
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
 * Explicit-stack DFS over expressions inside a file.
 * Records raw sites #(file-idx in-id nd bound fctx fn-has-cmts file-has-int) in sites-rev and out-id in out-map[in-id].
 */
export function xafDiscWalkLoop(stk: unknown, fileIdx: unknown, fnHasCmts: unknown, fileHasInt: unknown, seq: unknown, sitesRev: unknown, outMap: unknown): unknown {
  if ((stk === null)) {
    return [seq, sitesRev, outMap];
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    const tag = al_at(fr, 0n);
    if (al_eq(tag, sym("exit"))) {
      return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, mapPut(outMap, al_at(fr, 1n), seq));
    } else {
      const nd = al_at(fr, 1n);
      const bound = al_at(fr, 2n);
      const fctx = al_at(fr, 3n);
      const k = al_at(nd, 0n);
      if ((!(al_eq(k, sym("list"))))) {
        return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap);
      } else {
        const items = al_at(nd, 1n);
        if ((items === null)) {
          return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap);
        } else {
          const hd = xafItemNode(head(items));
          const hn = xafSymLow(hd);
          if (al_truthy(xafDiscSkipFormP(hn, bound))) {
            return xafDiscWalkLoop(rem, fileIdx, fnHasCmts, fileHasInt, seq, sitesRev, outMap);
          } else {
            const inId = al_wrap((seq + 1n));
            const recOk = (al_bool((!(hn === null))) && al_bool((!al_truthy(xafT2BadTmplHeadP(hd)))));
            const sites2 = (
              al_truthy(recOk)
                ? cons([fileIdx, inId, nd, bound, fctx, fnHasCmts, fileHasInt], sitesRev)
                : sitesRev
            );
            const rem1 = cons([sym("exit"), inId], rem);
            const stk2 = (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
              (xafListLen(items) >= 3n) &&
              al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list"))) ? (() => {
              const [rhsPairs, nb] = xafDiscPrepLetBnds(al_at(xafItemNode(head(tail(items))), 1n), bound, bound, al_equal(hn, "let*"), null);
              const s1 = xafDiscPushItems(tail(tail(items)), nb, fctx, rem1);
              return xafDiscPushPairsRev(reverse(rhsPairs), fctx, s1);
            })() : (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
              (xafListLen(items) >= 4n) &&
              al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list"))) ? (() => {
              const b2 = xafBindParamsMap(al_at(xafItemNode(head(tail(items))), 1n), bound);
              const s1 = xafDiscPushItems(tail(tail(tail(items))), b2, fctx, rem1);
              return cons([sym("enter"), xafItemNode(nth(2n, items)), bound, fctx], s1);
            })() : ((al_equal(hn, "lambda") &&
              (xafListLen(items) >= 3n) &&
              al_truthy(xafParamSpecNodeP(xafItemNode(head(tail(items)))))) ? (() => {
              const b2 = xafBindParamSpec(xafItemNode(head(tail(items))), bound);
              const [_lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
              return xafDiscPushItems(lbody, b2, fctx, rem1);
            })() : ((al_equal(hn, "case") && (xafListLen(items) >= 2n)) ? (() => {
              const s1 = xafDiscPushCaseCls(reverse(tail(tail(items))), bound, fctx, rem1);
              return cons([sym("enter"), xafItemNode(head(tail(items))), bound, fctx], s1);
            })() : ((al_equal(hn, "match") && (xafListLen(items) >= 2n)) ? (() => {
              const s1 = xafDiscPushMatchCls(reverse(tail(tail(items))), bound, fctx, rem1);
              return cons([sym("enter"), xafItemNode(head(tail(items))), bound, fctx], s1);
            })() : (al_equal(hn, "recv-match") ? xafDiscPushMatchCls(reverse(tail(items)), bound, fctx, rem1) : (al_equal(hn, "cond") ? xafDiscPushCondCls(reverse(tail(items)), bound, fctx, rem1) : ((al_equal(hn, "->>") && pairp(tail(items))) ? (() => {
              const s1 = xafDiscPushThreadSteps(reverse(tail(tail(items))), bound, fctx, rem1);
              return cons([sym("enter"), xafItemNode(head(tail(items))), bound, fctx], s1);
            })() : xafDiscPushItems(((hn === null) ? items : tail(items)), bound, fctx, rem1)))))))));
            return xafDiscWalkLoop(stk2, fileIdx, fnHasCmts, fileHasInt, inId, sites2, outMap);
          }
        }
      }
    }
  }
}

/** Attach each site's DFS exit timestamp (`out-id`) for O(1) non-overlapping match skipping. */
export function xafDiscFinalizeSites(rawSites: unknown, outMap: unknown, acc: unknown): unknown {
  if ((rawSites === null)) {
    return acc;
  } else {
    const s = head(rawSites);
    const inId = al_at(s, 1n);
    const outId = outMap.get(inId);
    return xafDiscFinalizeSites(tail(rawSites), outMap, cons(
      [
        al_at(s, 0n),
        inId,
        ((outId === null) ? inId : outId),
        al_at(s, 2n),
        al_at(s, 3n),
        al_at(s, 4n),
        al_at(s, 5n),
        al_at(s, 6n),
        0n
      ],
      acc
    ));
  }
}

/** Collect every symbol occurring anywhere in a file so generated macro names never collide. */
export function xafDiscCollectSymsLoop(stk: unknown, used: unknown): unknown {
  if ((stk === null)) {
    return used;
  } else {
    const nd = head(stk);
    const rem = tail(stk);
    const k = al_at(nd, 0n);
    if (al_eq(k, sym("atom"))) {
      if (al_truthy(xafIsSymNode(nd))) {
        return xafDiscCollectSymsLoop(rem, mapPut(used, al_at(nd, 2n), true));
      } else {
        return xafDiscCollectSymsLoop(rem, used);
      }
    } else if (al_eq(k, sym("quote"))) {
      return xafDiscCollectSymsLoop(cons(xafItemNode(al_at(nd, 2n)), rem), used);
    } else if ((al_eq(k, sym("list")) || al_eq(k, sym("vec")))) {
      return xafDiscCollectSymsLoop(xafPushItemNodes(al_at(nd, 1n), rem), used);
    } else if (al_eq(k, sym("dot"))) {
      return xafDiscCollectSymsLoop(xafPushItemNodes(al_at(nd, 1n), cons(xafItemNode(al_at(nd, 2n)), rem)), used);
    } else {
      return xafDiscCollectSymsLoop(rem, used);
    }
  }
}

/** Walk top-level definitions in a file, updating import fold contexts and extracting expression sites from function bodies. */
export function xafDiscCollectTopForms(items: unknown, bound: unknown, fctx: unknown, mmods: unknown, mexports: unknown, aconf: unknown, fileIdx: unknown, seq: unknown, sitesRev: unknown, outMap: unknown): unknown {
  if ((items === null)) {
    return [seq, sitesRev, outMap];
  } else {
    const nd = xafItemNode(head(items));
    if ((al_eq(al_at(nd, 0n), sym("list")) && pairp(al_at(nd, 1n)))) {
      const xs = al_at(nd, 1n);
      const hn = xafSymLow(xafItemNode(head(xs)));
      if (al_equal(hn, "import")) {
        const fctx2 = xafApplyImportToFctx(nd, fctx, mmods, mexports, aconf);
        const b2 = mapPut(bound, "__xaf_fold_ctx__", fctx2);
        return xafDiscCollectTopForms(tail(items), b2, fctx2, mmods, mexports, aconf, fileIdx, seq, sitesRev, outMap);
      } else if ((al_truthy(xafDefunHeadP(hn)) &&
        (xafListLen(xs) >= 4n) &&
        al_truthy(xafParamSpecNodeP(xafItemNode(nth(2n, xs)))))) {
        const hdrNd = xafItemNode(head(tail(xs)));
        const pNd = xafItemNode(nth(2n, xs));
        const b1 = (
          al_eq(al_at(hdrNd, 0n), sym("list"))
            ? mapPut(bound, "__xaf_fn_tparams__", xafTypeHdrTparams(hdrNd))
            : bound
        );
        const b2 = xafBindParamSpec(pNd, b1);
        const fnHasCmts = xafCstHasCmtsP(nd);
        const fnHasInt = xafHasInternalSymLoop([nd]);
        const [hdr, rest1] = xafSkipDefunHeader(tail(tail(tail(xs))));
        const [ctrs, body] = xafSkipDefunContracts(rest1, null);
        const stk0 = xafDiscPushItems(body, b2, fctx, null);
        const [seq2, sites2, om2] = xafDiscWalkLoop(stk0, fileIdx, fnHasCmts, fnHasInt, seq, sitesRev, outMap);
        return xafDiscCollectTopForms(tail(items), bound, fctx, mmods, mexports, aconf, fileIdx, seq2, sites2, om2);
      } else {
        return xafDiscCollectTopForms(tail(items), bound, fctx, mmods, mexports, aconf, fileIdx, seq, sitesRev, outMap);
      }
    } else {
      return xafDiscCollectTopForms(tail(items), bound, fctx, mmods, mexports, aconf, fileIdx, seq, sitesRev, outMap);
    }
  }
}

/** Parse all input files, extract expression sites with lexical contexts, and collect all used symbol names. */
export function xafDiscParseAllFiles(srcPairs: unknown, fileIdx: unknown, accSites: unknown, used: unknown): unknown {
  if ((srcPairs === null)) {
    return [true, reverse(accSites), used];
  } else {
    const pair = head(srcPairs);
    const path = head(pair);
    const src = tail(pair);
    const [ok, items, trail] = xafParseCst(src);
    if ((ok === null)) {
      return [null, ("alien-fmt parse error in " + path + ": " + items), used];
    } else {
      const hasUq = xafItemsHaveUqOrImpLoop(items, null);
      const initB = (al_truthy(hasUq) ? mapPut(new Map(), "__xaf_uq_file__", true) : new Map());
      const [b0, mmods, mexports] = xafCollectMacrosWithMods(items, initB);
      const fctx0 = xafBuildFoldCtxInit(items, null, null);
      const aconf = xafCollectAliasConflicts(items, mmods, new Map());
      const b1 = mapPut(mapPut(mapPut(mapPut(b0, "__xaf_mmods__", mmods), "__xaf_mexports__", mexports), "__xaf_file_topdefs__", al_at(fctx0, 2n)), "__xaf_fold_ctx__", fctx0);
      const u1 = xafPutStrList(mapKeys(al_at(fctx0, 2n)), xafPutStrList(mapKeys(al_at(fctx0, 3n)), xafPutStrList(mapKeys(mmods), used)));
      const u2 = xafDiscCollectSymsLoop(xafPushItemNodes(items, null), u1);
      const [seq, sitesRev, outMap] = xafDiscCollectTopForms(items, b1, fctx0, mmods, mexports, aconf, fileIdx, 0n, null, new Map());
      const fsites = xafDiscFinalizeSites(sitesRev, outMap, null);
      const acc2 = xafRevAppend(fsites, accSites);
      return xafDiscParseAllFiles(tail(srcPairs), al_wrap((fileIdx + 1n)), acc2, u2);
    }
  }
}

/** Produce the skeleton token for an atom (preserving gensyms, booleans, keywords, and optionally short literals). */
export function xafDiscSkelAtom(nd: unknown, exactLitP: unknown): unknown {
  const raw = al_at(nd, 1n);
  const low = al_at(nd, 2n);
  if (al_truthy(xafIsGsNodeP(nd))) {
    return low;
  } else if ((al_equal(low, "nil") || al_equal(low, "t"))) {
    return low;
  } else if (((al_len(raw) > 0n) && (al_at(raw, 0n) === 58n))) {
    return low;
  } else if (((al_len(raw) > 0n) && (al_at(raw, 0n) === 34n))) {
    if ((al_truthy(exactLitP) && (al_len(raw) <= 18n))) {
      return raw;
    } else {
      return "$S";
    }
  } else if (al_truthy(xafAtomIsNumP(raw))) {
    if (al_truthy(exactLitP)) {
      return raw;
    } else {
      return "$N";
    }
  } else {
    return "_";
  }
}

/** Build the skeleton string for a `let`/`let*` binding header. */
export function xafDiscSkelLetBnds(bitems: unknown, d: unknown, exactLitP: unknown, maskRhsP: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const bnd = xafItemNode(head(bitems));
    const s = (
      (al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))
        ? (() => {
          const lhs = xafItemNode(head(al_at(bnd, 1n)));
          const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
          const ls = (al_truthy(xafIsGsNodeP(lhs)) ? al_at(lhs, 2n) : "_");
          const rs = (al_truthy(maskRhsP) ? "_" : xafDiscSkel(rhs, al_wrap((d - 1n)), exactLitP));
          return ("(" + ls + " " + rs + ")");
        })()
        : "_"
    );
    const acc2 = ((acc === null) ? [s] : cons(s, cons(" ", acc)));
    return xafDiscSkelLetBnds(tail(bitems), d, exactLitP, maskRhsP, acc2);
  }
}

/** Build the skeleton string for `cond` clauses at a bounded depth. */
export function xafDiscSkelCondCls(cls: unknown, d: unknown, exactLitP: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const cnd = xafItemNode(head(cls));
    const s = (
      al_eq(al_at(cnd, 0n), sym("list"))
        ? ("(" + xafDiscSkelItems(al_at(cnd, 1n), al_wrap((d - 1n)), exactLitP, null) + ")")
        : "_"
    );
    const acc2 = ((acc === null) ? [s] : cons(s, cons(" ", acc)));
    return xafDiscSkelCondCls(tail(cls), d, exactLitP, acc2);
  }
}

/** Build the space-separated skeleton string for a sequence of CST items. */
export function xafDiscSkelItems(items: unknown, d: unknown, exactLitP: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = xafDiscSkel(xafItemNode(head(items)), d, exactLitP);
    const acc2 = ((acc === null) ? [s] : cons(s, cons(" ", acc)));
    return xafDiscSkelItems(tail(items), d, exactLitP, acc2);
  }
}

/** Compute a depth-bounded structural skeleton key to bucket potentially anti-unifiable sites. */
export function xafDiscSkel(nd: unknown, d: unknown, exactLitP: unknown): unknown {
  const k = al_at(nd, 0n);
  if ((d <= 0n)) {
    if (al_eq(k, sym("atom"))) {
      const low = al_at(nd, 2n);
      if ((al_truthy(xafIsGsNodeP(nd)) || al_equal(low, "nil") || al_equal(low, "t"))) {
        return low;
      } else {
        return "_";
      }
    } else if ((al_eq(k, sym("quote")) && al_equal(al_at(nd, 1n), "'"))) {
      return "'_";
    } else {
      return "_";
    }
  } else if (al_eq(k, sym("atom"))) {
    return xafDiscSkelAtom(nd, exactLitP);
  } else if (al_eq(k, sym("quote"))) {
    if (al_equal(al_at(nd, 1n), "'")) {
      const in_ = xafItemNode(al_at(nd, 2n));
      if ((al_eq(al_at(in_, 0n), sym("atom")) && (al_truthy(exactLitP) || (d >= 2n)))) {
        return ("'" + al_at(in_, 1n));
      } else {
        return "'_";
      }
    } else {
      return "_";
    }
  } else if (al_eq(k, sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return "()";
    } else {
      const hd = xafItemNode(head(items));
      const hn = xafSymLow(hd);
      if (al_equal(hn, "quote")) {
        if (((xafListLen(items) === 2n) && al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("atom")))) {
          return ("'" + al_at(xafItemNode(head(tail(items))), 1n));
        } else {
          return "'_";
        }
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const bs = xafDiscSkelLetBnds(al_at(xafItemNode(head(tail(items))), 1n), d, exactLitP, null, null);
        const bds = xafDiscSkelItems(tail(tail(items)), al_wrap((d - 1n)), exactLitP, null);
        return ("(" + hn + " (" + bs + ") " + bds + ")");
      } else if ((al_equal(hn, "cond") && pairp(tail(items)))) {
        return ("(cond " + xafDiscSkelCondCls(tail(items), d, exactLitP, null) + ")");
      } else {
        const hs = ((hn === null) ? xafDiscSkel(hd, al_wrap((d - 1n)), exactLitP) : al_at(hd, 1n));
        const as = (
          (tail(items) === null)
            ? ""
            : (" " + xafDiscSkelItems(tail(items), al_wrap((d - 1n)), exactLitP, null))
        );
        return ("(" + hs + as + ")");
      }
    }
  } else {
    return "_";
  }
}

/** Coarse skeleton focusing on let-body or first-child/if-guard shape. */
export function xafDiscSkelCoarse(nd: unknown): unknown {
  const items = al_at(nd, 1n);
  const hd = xafItemNode(head(items));
  const hn = xafSymLow(hd);
  const n = xafListLen(items);
  if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
    (n >= 3n) &&
    al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
    const bs = xafDiscSkelLetBnds(al_at(xafItemNode(head(tail(items))), 1n), 1n, null, true, null);
    const bds = xafDiscSkelItems(tail(tail(items)), 2n, null, null);
    return ("1:(" + hn + " (" + bs + ") " + bds + ")");
  } else if ((al_equal(hn, "if") && (n === 4n))) {
    const ts = xafDiscSkel(xafItemNode(head(tail(items))), 1n, null);
    const s1 = xafDiscSkel(xafItemNode(nth(2n, items)), 0n, null);
    const s2 = xafDiscSkel(xafItemNode(nth(3n, items)), 0n, null);
    return ("1:(if " + ts + " " + s1 + " " + s2 + ")");
  } else if ((n >= 2n)) {
    const a0 = xafDiscSkel(xafItemNode(head(tail(items))), 1n, null);
    return ("1:(" + al_at(hd, 1n) + "/" + al_str(n) + " " + a0 + ")");
  } else {
    return null;
  }
}

/** Compute an extra shallow skeleton key capturing `let`/`let*` shape and `if`-with-nil/t idioms. */
export function xafDiscSkelExtra(nd: unknown): unknown {
  const items = al_at(nd, 1n);
  const hd = xafItemNode(head(items));
  const hn = xafSymLow(hd);
  const n = xafListLen(items);
  if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
    (n >= 3n) &&
    al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
    const bs = xafDiscSkelLetBnds(al_at(xafItemNode(head(tail(items))), 1n), 1n, null, true, null);
    const bds = xafDiscSkelItems(tail(tail(items)), 1n, null, null);
    return ("4:(" + hn + " (" + bs + ") " + bds + ")");
  } else if ((al_equal(hn, "if") && (n === 4n))) {
    const s1 = xafDiscSkel(xafItemNode(nth(2n, items)), 0n, null);
    const s2 = xafDiscSkel(xafItemNode(nth(3n, items)), 0n, null);
    if ((al_equal(s1, "nil") || al_equal(s2, "nil") || al_equal(s1, "t") || al_equal(s2, "t"))) {
      return ("4:(if _ " + s1 + " " + s2 + ")");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Repeated-arg equality-class key for lists with 2..6 args (catches (* e e) etc.).
 * Find the earliest index of a structurally equal argument to assign repetition equivalence classes.
 */
export function xafDiscFindEqArg(nd: unknown, seen: unknown, idx: unknown): unknown {
  if ((seen === null)) {
    return -1n;
  } else if (al_truthy(xafNodeStructEq(nd, head(seen)))) {
    return idx;
  } else {
    return xafDiscFindEqArg(nd, tail(seen), al_wrap((idx + 1n)));
  }
}

/** Encode repeated-argument positions (e.g., `0,0`) for calls with 2-6 arguments, or nil if none repeat. */
export function xafDiscRepClasses(args: unknown, seen: unknown, nextC: unknown, hasDup: unknown, acc: unknown): unknown {
  if ((args === null)) {
    if (al_truthy(hasDup)) {
      return bytesConcat(reverse(acc));
    } else {
      return null;
    }
  } else {
    const nd = xafItemNode(head(args));
    const found = xafDiscFindEqArg(nd, seen, 0n);
    const sep = ((acc === null) ? "" : ",");
    if ((found >= 0n)) {
      return xafDiscRepClasses(tail(args), seen, nextC, true, cons((sep + al_str(found)), acc));
    } else {
      return xafDiscRepClasses(tail(args), xafAppend(seen, [nd]), al_wrap((nextC + 1n)), hasDup, cons((sep + al_str(nextC)), acc));
    }
  }
}

/** Build a repeated-argument bucket key (catching patterns like `(* e e)` across distinct subtrees). */
export function xafDiscSkelRep(nd: unknown): unknown {
  const items = al_at(nd, 1n);
  const n = xafListLen(items);
  if (((n >= 3n) && (n <= 7n))) {
    const cls = xafDiscRepClasses(tail(items), null, 0n, null, null);
    if ((cls === null)) {
      return null;
    } else {
      return ("R:" + al_at(xafItemNode(head(items)), 1n) + "/" + al_str(n) + ":" + cls);
    }
  } else {
    return null;
  }
}

/** Insert an expression instance into a skeleton bucket while preserving first-seen key order. */
export function xafDiscAddBucket(bmap: unknown, bkeys: unknown, key: unknown, inst: unknown): unknown {
  if ((key === null)) {
    return [bmap, bkeys];
  } else if (bmap.has(key)) {
    return [mapPut(bmap, key, cons(inst, bmap.get(key))), bkeys];
  } else {
    return [mapPut(bmap, key, [inst]), cons(key, bkeys)];
  }
}

/** Build a `head#arity` index key to narrow whole-program match counting to compatible sites. */
export function xafDiscHeadArityKey(nd: unknown): unknown {
  const items = al_at(nd, 1n);
  const hn = xafSymLow(xafItemNode(head(items)));
  return (hn + "#" + al_str(xafListLen(items)));
}

/** Reverse each accumulated candidate-site list into source order and prepend its count for O(1) bucket pruning during discovery. */
export function xafDiscFinalizeSiteIdx(ks: unknown, siteIdx: unknown): unknown {
  if ((ks === null)) {
    return siteIdx;
  } else {
    const k = head(ks);
    const rs = siteIdx.get(k);
    const fs = reverse(rs);
    return xafDiscFinalizeSiteIdx(tail(ks), mapPut(siteIdx, k, cons(xafListLen(fs), fs)));
  }
}

/** Secondary exact index key for sites whose child-1 is a non-empty list with symbol head or an atom. */
export function xafDiscSiteSubkey(hak: unknown, nd: unknown): unknown {
  const its = al_at(nd, 1n);
  if ((!pairp(tail(its)))) {
    return null;
  } else {
    const c1 = xafItemNode(head(tail(its)));
    const k = al_at(c1, 0n);
    if (al_eq(k, sym("atom"))) {
      return (hak + ":A:" + al_at(c1, 2n));
    } else if ((al_eq(k, sym("list")) && pairp(al_at(c1, 1n)))) {
      const hd = xafItemNode(head(al_at(c1, 1n)));
      if (al_truthy(xafIsSymNode(hd))) {
        return (hak + ":L:" + al_str(xafListLen(al_at(c1, 1n))) + ":" + al_at(hd, 2n));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Index extracted sites by `head#arity` and assign medium-sized sites to multi-depth skeleton buckets. */
export function xafDiscIndexSites(sites: unknown, scopedP: unknown, siteIdx: unknown, bmap: unknown, bkeys: unknown): unknown {
  if ((sites === null)) {
    return [xafDiscFinalizeSiteIdx(mapKeys(siteIdx), siteIdx), bmap, reverse(bkeys)];
  } else {
    const s = head(sites);
    const nd = al_at(s, 3n);
    const bound = al_at(s, 4n);
    const fctx = al_at(s, 5n);
    const sz = xafDiscNodeCountCapped(nd, 81n);
    const s2 = (
      (sz <= 80n)
        ? [al_at(s, 0n), al_at(s, 1n), al_at(s, 2n), nd, bound, fctx, al_at(s, 6n), al_at(s, 7n), sz]
        : s
    );
    const hak = xafDiscHeadArityKey(nd);
    const siteIdx1 = mapPut(siteIdx, hak, cons(s2, al_map_get_or(siteIdx, hak, null)));
    const subk = xafDiscSiteSubkey(hak, nd);
    const siteIdx2 = (
      (subk === null)
        ? siteIdx1
        : mapPut(siteIdx1, subk, cons(s2, al_map_get_or(siteIdx1, subk, null)))
    );
    if (((sz < 5n) || (sz > 80n))) {
      return xafDiscIndexSites(tail(sites), scopedP, siteIdx2, bmap, bkeys);
    } else {
      const anorm = xafDiscAlphaNorm(nd, scopedP);
      const inst = [anorm, bound, fctx];
      const k1 = xafDiscSkelCoarse(anorm);
      const k2 = ("2:" + xafDiscSkel(anorm, 2n, null));
      const k3 = ("3:" + xafDiscSkel(anorm, 3n, true));
      const k4 = xafDiscSkelExtra(anorm);
      const kr = xafDiscSkelRep(anorm);
      const [bm1, bk1] = xafDiscAddBucket(bmap, bkeys, k1, inst);
      const [bm2, bk2] = xafDiscAddBucket(bm1, bk1, k2, inst);
      const [bm3, bk3] = xafDiscAddBucket(bm2, bk2, k3, inst);
      const [bm4, bk4] = xafDiscAddBucket(bm3, bk3, k4, inst);
      const [bm5, bk5] = xafDiscAddBucket(bm4, bk4, kr, inst);
      return xafDiscIndexSites(tail(sites), scopedP, siteIdx2, bm5, bk5);
    }
  }
}

/** Compare two item lists for exact raw-text and structure equality during LGG computation. */
export function xafDiscExactEqList(xs: unknown, ys: unknown): unknown {
  if (((xs === null) && (ys === null))) {
    return true;
  } else if (((xs === null) || (ys === null))) {
    return null;
  } else if (al_truthy(xafDiscExactEq(xafItemNode(head(xs)), xafItemNode(head(ys))))) {
    return xafDiscExactEqList(tail(xs), tail(ys));
  } else {
    return null;
  }
}

/** Compare two CST nodes for exact raw-text and tag equality (stricter than case-insensitive structural equality). */
export function xafDiscExactEq(a: unknown, b: unknown): unknown {
  const ka = al_at(a, 0n);
  const kb = al_at(b, 0n);
  if ((!(al_eq(ka, kb)))) {
    return null;
  } else if (al_eq(ka, sym("atom"))) {
    return (al_eq(xafIsSymNode(a), xafIsSymNode(b)) && al_equal(al_at(a, 1n), al_at(b, 1n)));
  } else if (al_eq(ka, sym("quote"))) {
    return (
      al_equal(al_at(a, 1n), al_at(b, 1n))
        ? xafDiscExactEq(xafItemNode(al_at(a, 2n)), xafItemNode(al_at(b, 2n)))
        : null
    );
  } else if ((al_eq(ka, sym("list")) || al_eq(ka, sym("vec")))) {
    return xafDiscExactEqList(al_at(a, 1n), al_at(b, 1n));
  } else if (al_eq(ka, sym("dot"))) {
    return (
      al_truthy(xafDiscExactEqList(al_at(a, 1n), al_at(b, 1n)))
        ? xafDiscExactEq(xafItemNode(al_at(a, 2n)), xafItemNode(al_at(b, 2n)))
        : null
    );
  } else {
    return null;
  }
}

/** Check whether a generalized LGG node is a placeholder `hole`. */
export function xafDiscIsHoleP(nd: unknown): unknown {
  return al_eq(al_at(nd, 0n), sym("hole"));
}

/** Identify AST nodes (vectors, dotted pairs, quotes/unquotes) that cannot appear literally inside a template. */
export function xafDiscNonTmplNodeP(nd: unknown): unknown {
  const k = al_at(nd, 0n);
  return (
    al_eq(k, sym("vec"))
      ? true
      : (
        al_eq(k, sym("dot"))
          ? true
          : al_or(
            xafIsAnyQqP(nd),
            () => al_or(
              xafIsUnqSpliceP(nd),
              () => (
                al_bool((!(xafUnqInner(nd) === null))) ||
                (
                  al_eq(k, sym("quote")) &&
                  al_bool((!(al_equal(al_at(nd, 1n), "'") && al_truthy(xafT2QuoteLiteralOkP(nd)))))
                )
              )
            )
          )
      )
  );
}

/** Sanitize a list of CST items by replacing non-template nodes with holes. */
export function xafDiscSanitizeItems(items: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [reverse(acc), hcnt];
  } else {
    const [nd2, hc2] = xafDiscSanitizeInit(xafItemNode(head(items)), hcnt);
    return xafDiscSanitizeItems(tail(items), hc2, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Sanitize `let`/`let*` bindings before starting LGG folding, failing on non-template LHS nodes. */
export function xafDiscSanitizeLetBnds(bitems: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return [true, reverse(acc), hcnt];
  } else {
    const bnd = xafItemNode(head(bitems));
    if ((al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))) {
      const lhs = xafItemNode(head(al_at(bnd, 1n)));
      const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
      if (al_truthy(xafDiscNonTmplNodeP(lhs))) {
        return [null, null, hcnt];
      } else {
        const [rhs2, hc2] = xafDiscSanitizeInit(rhs, hcnt);
        const nb = xafMkListNode([xafMkItem(null, xafDiscStripSpans(lhs), ""), xafMkItem(null, rhs2, "")], null);
        return xafDiscSanitizeLetBnds(tail(bitems), hc2, cons(xafMkItem(null, nb, ""), acc));
      }
    } else {
      return [null, null, hcnt];
    }
  }
}

/** Convert a bucket's first instance into an initial LGG template with non-template subtrees replaced by holes. */
export function xafDiscSanitizeInit(nd: unknown, hcnt: unknown): unknown {
  if (al_truthy(xafDiscNonTmplNodeP(nd))) {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  } else if (al_eq(al_at(nd, 0n), sym("atom"))) {
    return [[sym("atom"), al_at(nd, 1n), al_at(nd, 2n), -1n, -1n, -1n, al_at(nd, 6n)], hcnt];
  } else if (al_eq(al_at(nd, 0n), sym("quote"))) {
    return [xafDiscStripSpans(nd), hcnt];
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return [xafMkListNode(null, null), hcnt];
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        if (((xafListLen(items) === 2n) && al_truthy(xafT2QuoteLiteralOkP(xafItemNode(head(tail(items))))))) {
          return [xafDiscStripSpans(nd), hcnt];
        } else {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        }
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [okb, b2, hc1] = xafDiscSanitizeLetBnds(al_at(xafItemNode(head(tail(items))), 1n), hcnt, null);
        if ((okb === null)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          const [bd2, hc2] = xafDiscSanitizeItems(tail(tail(items)), hc1, null);
          return [xafMkListNode(cons(
            xafMkItem(null, xafDiscStripSpans(xafItemNode(head(items))), ""),
            cons(xafMkItem(null, xafMkListNode(b2, null), ""), bd2)
          ), null), hc2];
        }
      } else {
        const [xs2, hc1] = xafDiscSanitizeItems(items, hcnt, null);
        return [xafMkListNode(xs2, null), hc1];
      }
    }
  } else {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  }
}

/** Compute pairwise LGG across two equal-length item lists, aborting if holes exceed 16. */
export function xafDiscLggItems(aitems: unknown, bitems: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((hcnt > 16n)) {
    return [null, null, hcnt];
  } else if (((aitems === null) && (bitems === null))) {
    return [true, reverse(acc), hcnt];
  } else if (((aitems === null) || (bitems === null))) {
    return [null, null, hcnt];
  } else {
    const [n2, hc2] = xafDiscLggPair(xafItemNode(head(aitems)), xafItemNode(head(bitems)), hcnt);
    if ((hc2 > 16n)) {
      return [null, null, hc2];
    } else {
      return xafDiscLggItems(tail(aitems), tail(bitems), hc2, cons(xafMkItem(null, n2, ""), acc));
    }
  }
}

/** Compute pairwise LGG across `let`/`let*` bindings, requiring identical binder symbols on the LHS. */
export function xafDiscLggLetBnds(aitems: unknown, bitems: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((hcnt > 16n)) {
    return [null, null, hcnt];
  } else if (((aitems === null) && (bitems === null))) {
    return [true, reverse(acc), hcnt];
  } else if (((aitems === null) || (bitems === null))) {
    return [null, null, hcnt];
  } else {
    const ab = xafItemNode(head(aitems));
    const bb = xafItemNode(head(bitems));
    if (((!(al_eq(al_at(ab, 0n), sym("list")))) ||
      (!(al_eq(al_at(bb, 0n), sym("list")))) ||
      (!(xafListLen(al_at(ab, 1n)) === 2n)) ||
      (!(xafListLen(al_at(bb, 1n)) === 2n)))) {
      return [null, null, hcnt];
    } else {
      const alhs = xafItemNode(head(al_at(ab, 1n)));
      const arhs = xafItemNode(head(tail(al_at(ab, 1n))));
      const blhs = xafItemNode(head(al_at(bb, 1n)));
      const brhs = xafItemNode(head(tail(al_at(bb, 1n))));
      if ((!(al_eq(al_at(alhs, 0n), sym("atom")) &&
        al_eq(al_at(blhs, 0n), sym("atom")) &&
        al_eq(xafIsSymNode(alhs), xafIsSymNode(blhs)) &&
        al_equal(al_at(alhs, 1n), al_at(blhs, 1n))))) {
        return [null, null, hcnt];
      } else {
        const [rhs2, hc2] = xafDiscLggPair(arhs, brhs, hcnt);
        if ((hc2 > 16n)) {
          return [null, null, hc2];
        } else {
          const nb = xafMkListNode([
            xafMkItem(null, [sym("atom"), al_at(alhs, 1n), al_at(alhs, 2n), -1n, -1n, -1n, al_at(alhs, 6n)], ""),
            xafMkItem(null, rhs2, "")
          ], null);
          return xafDiscLggLetBnds(tail(aitems), tail(bitems), hc2, cons(xafMkItem(null, nb, ""), acc));
        }
      }
    }
  }
}

/** Compute pairwise LGG across `cond` clauses of matching length. */
export function xafDiscLggCondCls(acls: unknown, bcls: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((hcnt > 16n)) {
    return [null, null, hcnt];
  } else if (((acls === null) && (bcls === null))) {
    return [true, reverse(acc), hcnt];
  } else if (((acls === null) || (bcls === null))) {
    return [null, null, hcnt];
  } else {
    const ac = xafItemNode(head(acls));
    const bc = xafItemNode(head(bcls));
    if (((!(al_eq(al_at(ac, 0n), sym("list")))) ||
      (!(al_eq(al_at(bc, 0n), sym("list")))) ||
      (!(xafListLen(al_at(ac, 1n)) === xafListLen(al_at(bc, 1n)))))) {
      return [null, null, hcnt];
    } else {
      const [okc, xs2, hc2] = xafDiscLggItems(al_at(ac, 1n), al_at(bc, 1n), hcnt, null);
      if ((okc === null)) {
        return [null, null, hc2];
      } else {
        return xafDiscLggCondCls(tail(acls), tail(bcls), hc2, cons(xafMkItem(null, xafMkListNode(xs2, null), ""), acc));
      }
    }
  }
}

/** Compute pairwise LGG across `case` clauses, requiring identical datum keys. */
export function xafDiscLggCaseCls(acls: unknown, bcls: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((hcnt > 16n)) {
    return [null, null, hcnt];
  } else if (((acls === null) && (bcls === null))) {
    return [true, reverse(acc), hcnt];
  } else if (((acls === null) || (bcls === null))) {
    return [null, null, hcnt];
  } else {
    const ac = xafItemNode(head(acls));
    const bc = xafItemNode(head(bcls));
    if (((!(al_eq(al_at(ac, 0n), sym("list")))) ||
      (!(al_eq(al_at(bc, 0n), sym("list")))) ||
      (!(xafListLen(al_at(ac, 1n)) === xafListLen(al_at(bc, 1n)))) ||
      (al_at(ac, 1n) === null) ||
      (!(al_truthy(xafDiscExactEq(xafItemNode(head(al_at(ac, 1n))), xafItemNode(head(al_at(bc, 1n))))))))) {
      return [null, null, hcnt];
    } else {
      const [okb, b2, hc2] = xafDiscLggItems(tail(al_at(ac, 1n)), tail(al_at(bc, 1n)), hcnt, null);
      if ((okb === null)) {
        return [null, null, hc2];
      } else {
        const nc = xafMkListNode(cons(head(al_at(ac, 1n)), b2), null);
        return xafDiscLggCaseCls(tail(acls), tail(bcls), hc2, cons(xafMkItem(null, nc, ""), acc));
      }
    }
  }
}

/** Compute Plotkin's least general generalization (anti-unification) of two AST nodes with a 16-hole cap. */
export function xafDiscLggPair(a: unknown, b: unknown, hcnt: unknown): unknown {
  if (al_truthy(xafDiscIsHoleP(a))) {
    return [a, hcnt];
  } else if ((al_truthy(xafDiscNonTmplNodeP(a)) || al_truthy(xafDiscNonTmplNodeP(b)))) {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  } else if ((!(al_eq(al_at(a, 0n), al_at(b, 0n))))) {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  } else if (al_eq(al_at(a, 0n), sym("atom"))) {
    if ((al_eq(xafIsSymNode(a), xafIsSymNode(b)) && al_equal(al_at(a, 1n), al_at(b, 1n)))) {
      return [[sym("atom"), al_at(a, 1n), al_at(a, 2n), -1n, -1n, -1n, al_at(a, 6n)], hcnt];
    } else {
      return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
    }
  } else if (al_eq(al_at(a, 0n), sym("quote"))) {
    if ((al_equal(al_at(a, 1n), "'") &&
      al_equal(al_at(b, 1n), "'") &&
      al_truthy(xafT2QuoteLiteralOkP(a)) &&
      al_truthy(xafDiscExactEq(a, b)))) {
      return [xafDiscStripSpans(a), hcnt];
    } else {
      return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
    }
  } else if (al_eq(al_at(a, 0n), sym("list"))) {
    const aitems = al_at(a, 1n);
    const bitems = al_at(b, 1n);
    if (((aitems === null) && (bitems === null))) {
      return [xafMkListNode(null, null), hcnt];
    } else if (((aitems === null) || (bitems === null) || (!(xafListLen(aitems) === xafListLen(bitems))))) {
      return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
    } else {
      const ahd = xafItemNode(head(aitems));
      const bhd = xafItemNode(head(bitems));
      const ahn = xafSymLow(ahd);
      const bhn = xafSymLow(bhd);
      if (((ahn === null) || (bhn === null) || (!(al_equal(al_at(ahd, 1n), al_at(bhd, 1n)))))) {
        return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
      } else if (al_equal(ahn, "quote")) {
        if (((xafListLen(aitems) === 2n) &&
          al_truthy(xafT2QuoteLiteralOkP(xafItemNode(head(tail(aitems))))) &&
          al_truthy(xafDiscExactEq(a, b)))) {
          return [xafDiscStripSpans(a), hcnt];
        } else {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        }
      } else if (((al_equal(ahn, "let") || al_equal(ahn, "let*") || al_equal(ahn, "par-let")) &&
        (xafListLen(aitems) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(aitems))), 0n), sym("list")) &&
        al_eq(al_at(xafItemNode(head(tail(bitems))), 0n), sym("list")))) {
        const [okb, b2, hc1] = xafDiscLggLetBnds(al_at(xafItemNode(head(tail(aitems))), 1n), al_at(xafItemNode(head(tail(bitems))), 1n), hcnt, null);
        if ((okb === null)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          const [okbd, bd2, hc2] = xafDiscLggItems(tail(tail(aitems)), tail(tail(bitems)), hc1, null);
          if ((okbd === null)) {
            return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
          } else {
            return [xafMkListNode(cons(
              xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""),
              cons(xafMkItem(null, xafMkListNode(b2, null), ""), bd2)
            ), null), hc2];
          }
        }
      } else if ((al_equal(ahn, "cond") && pairp(tail(aitems)))) {
        const [okc, c2, hc1] = xafDiscLggCondCls(tail(aitems), tail(bitems), hcnt, null);
        if ((okc === null)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          return [xafMkListNode(cons(xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""), c2), null), hc1];
        }
      } else if ((al_equal(ahn, "lambda") &&
        (xafListLen(aitems) >= 3n) &&
        al_truthy(xafDiscExactEq(xafItemNode(head(tail(aitems))), xafItemNode(head(tail(bitems))))))) {
        const [lhdrA, lbodyA] = xafSkipLambdaHeader(tail(tail(aitems)));
        const [lhdrB, lbodyB] = xafSkipLambdaHeader(tail(tail(bitems)));
        if ((!(al_truthy(xafDiscExactEqList(lhdrA, lhdrB))))) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          const [okbd, bd2, hc1] = xafDiscLggItems(lbodyA, lbodyB, hcnt, null);
          if ((okbd === null)) {
            return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
          } else {
            return [xafMkListNode(cons(
              xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""),
              cons(head(tail(aitems)), xafAppend(lhdrA, bd2))
            ), null), hc1];
          }
        }
      } else if (((al_equal(ahn, "mv-let") || al_equal(ahn, "bind")) &&
        (xafListLen(aitems) >= 4n) &&
        al_truthy(xafDiscExactEq(xafItemNode(head(tail(aitems))), xafItemNode(head(tail(bitems))))))) {
        const [p2, hc1] = xafDiscLggPair(xafItemNode(nth(2n, aitems)), xafItemNode(nth(2n, bitems)), hcnt);
        if ((hc1 > 16n)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          const [okbd, bd2, hc2] = xafDiscLggItems(tail(tail(tail(aitems))), tail(tail(tail(bitems))), hc1, null);
          if ((okbd === null)) {
            return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
          } else {
            return [xafMkListNode(cons(
              xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""),
              cons(head(tail(aitems)), cons(xafMkItem(null, p2, ""), bd2))
            ), null), hc2];
          }
        }
      } else if (((al_equal(ahn, "case") || al_equal(ahn, "match")) && (xafListLen(aitems) >= 2n))) {
        const [k2, hc1] = xafDiscLggPair(xafItemNode(head(tail(aitems))), xafItemNode(head(tail(bitems))), hcnt);
        if ((hc1 > 16n)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          const [okc, c2, hc2] = xafDiscLggCaseCls(tail(tail(aitems)), tail(tail(bitems)), hc1, null);
          if ((okc === null)) {
            return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
          } else {
            return [xafMkListNode(cons(
              xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""),
              cons(xafMkItem(null, k2, ""), c2)
            ), null), hc2];
          }
        }
      } else if ((al_equal(ahn, "lambda") ||
        al_equal(ahn, "mv-let") ||
        al_equal(ahn, "bind") ||
        al_equal(ahn, "case") ||
        al_equal(ahn, "match") ||
        al_equal(ahn, "recv-match"))) {
        return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
      } else {
        const [oka, as2, hc1] = xafDiscLggItems(tail(aitems), tail(bitems), hcnt, null);
        if ((oka === null)) {
          return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
        } else {
          return [xafMkListNode(cons(xafMkItem(null, [sym("atom"), al_at(ahd, 1n), ahn, -1n, -1n, -1n, true], ""), as2), null), hc1];
        }
      }
    }
  } else {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  }
}

/** Re-index holes in deterministic left-to-right DFS order so hole IDs are contiguous 0..H-1. */
export function xafDiscReindexHolesItems(items: unknown, hcnt: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [reverse(acc), hcnt];
  } else {
    const [nd2, hc2] = xafDiscReindexHoles(xafItemNode(head(items)), hcnt);
    return xafDiscReindexHolesItems(tail(items), hc2, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Relabel LGG holes sequentially (0..H-1) in deterministic left-to-right DFS order. */
export function xafDiscReindexHoles(nd: unknown, hcnt: unknown): unknown {
  if (al_truthy(xafDiscIsHoleP(nd))) {
    return [[sym("hole"), hcnt], al_wrap((hcnt + 1n))];
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    const [xs2, hc2] = xafDiscReindexHolesItems(al_at(nd, 1n), hcnt, null);
    return [xafMkListNode(xs2, null), hc2];
  } else {
    return [nd, hcnt];
  }
}

/** Fold pairwise LGG over all instances in a bucket and reindex the resulting holes. */
export function xafDiscLggFold(cur: unknown, rest: unknown, hcnt: unknown): unknown {
  if ((al_truthy(xafDiscIsHoleP(cur)) || (hcnt > 16n))) {
    return [null, null, 0n];
  } else if ((rest === null)) {
    const [cur2, hc2] = xafDiscReindexHoles(cur, 0n);
    if (((hc2 >= 1n) && (hc2 <= 16n) && al_eq(al_at(cur2, 0n), sym("list")) && pairp(al_at(cur2, 1n)))) {
      return [true, cur2, hc2];
    } else {
      return [null, null, 0n];
    }
  } else {
    const [nxt, hc2] = xafDiscLggPair(cur, al_at(head(rest), 0n), hcnt);
    return xafDiscLggFold(nxt, tail(rest), hc2);
  }
}

/** Generalize a bucket of alpha-normalized instances into a single hole-bearing template. */
export function xafDiscLggBucket(insts: unknown): unknown {
  const [t0, hc0] = xafDiscSanitizeInit(al_at(head(insts), 0n), 0n);
  return xafDiscLggFold(t0, tail(insts), hc0);
}

/**
 * Track enclosing binding dependencies and exact lexical scope for purity checks.
 * Extract hole values and track enclosing gensym/lexical scopes across `let`/`let*` bindings.
 */
export function xafDiscExtractLetBnds(titems: unknown, nitems: unknown, gsMap: unknown, outerB: unknown, curB: unknown, seqP: unknown, newGs: unknown, hmap: unknown): unknown {
  if (((titems === null) && (nitems === null))) {
    return [true, hmap, (al_truthy(seqP) ? gsMap : newGs), curB];
  } else if (((titems === null) || (nitems === null))) {
    return [null, null, null, null];
  } else {
    const tb = xafItemNode(head(titems));
    const nb = xafItemNode(head(nitems));
    if (((!(al_eq(al_at(tb, 0n), sym("list")))) ||
      (!(al_eq(al_at(nb, 0n), sym("list")))) ||
      (!(xafListLen(al_at(tb, 1n)) === 2n)) ||
      (!(xafListLen(al_at(nb, 1n)) === 2n)))) {
      return [null, null, null, null];
    } else {
      const tlhs = xafItemNode(head(al_at(tb, 1n)));
      const trhs = xafItemNode(head(tail(al_at(tb, 1n))));
      const nrhs = xafItemNode(head(tail(al_at(nb, 1n))));
      const evalB = (al_truthy(seqP) ? curB : outerB);
      const bnm = xafBndLhsSym(nb);
      const curB2 = ((bnm === null) ? curB : mapPut(curB, bnm, true));
      const [ok1, hm1] = xafDiscExtractHoles(trhs, nrhs, gsMap, evalB, hmap);
      if ((ok1 === null)) {
        return [null, null, null, null];
      } else if (al_truthy(xafIsGsNodeP(tlhs))) {
        const gs = al_at(tlhs, 2n);
        return xafDiscExtractLetBnds(tail(titems), tail(nitems), (al_truthy(seqP) ? mapPut(gsMap, gs, true) : gsMap), outerB, curB2, seqP, mapPut(newGs, gs, true), hm1);
      } else {
        return xafDiscExtractLetBnds(tail(titems), tail(nitems), gsMap, outerB, curB2, seqP, newGs, hm1);
      }
    }
  }
}

/** Recursively extract concrete hole expressions across parallel template and instance item lists. */
export function xafDiscExtractItems(titems: unknown, nitems: unknown, gsMap: unknown, curB: unknown, hmap: unknown): unknown {
  if (((titems === null) && (nitems === null))) {
    return [true, hmap];
  } else if (((titems === null) || (nitems === null))) {
    return [null, null];
  } else {
    const [ok1, hm1] = xafDiscExtractHoles(xafItemNode(head(titems)), xafItemNode(head(nitems)), gsMap, curB, hmap);
    if ((ok1 === null)) {
      return [null, null];
    } else {
      return xafDiscExtractItems(tail(titems), tail(nitems), gsMap, curB, hm1);
    }
  }
}

/** Record auto-gensym parameter names from a template `lambda`/`bind` header into the active gensym map. */
export function xafDiscParamGensyms(items: unknown, gsMap: unknown): unknown {
  if ((items === null)) {
    return gsMap;
  } else {
    const param = xafItemNode(head(items));
    return xafDiscParamGensyms(tail(items), (al_truthy(xafIsGsNodeP(param)) ? mapPut(gsMap, al_at(param, 2n), true) : gsMap));
  }
}

/** Record any enclosing template gensym symbols referenced inside a hole's concrete expression. */
export function xafDiscNoteCaptures(names: unknown, nd: unknown, captures: unknown): unknown {
  if ((names === null)) {
    return captures;
  } else {
    const name = head(names);
    return xafDiscNoteCaptures(tail(names), nd, (
      (captures.has(name) || (!(al_truthy(xafMentionsSym(nd, name)))))
        ? captures
        : mapPut(captures, name, true)
    ));
  }
}

/** Extract concrete hole expressions across `match` clauses while extending lexical scope with pattern variables. */
export function xafDiscExtractMatchCls(tcls: unknown, ncls: unknown, gsMap: unknown, curB: unknown, hmap: unknown): unknown {
  if (((tcls === null) && (ncls === null))) {
    return [true, hmap];
  } else if (((tcls === null) || (ncls === null))) {
    return [null, null];
  } else {
    const tc = xafItemNode(head(tcls));
    const nc = xafItemNode(head(ncls));
    if (((!(al_eq(al_at(tc, 0n), sym("list")))) ||
      (!(al_eq(al_at(nc, 0n), sym("list")))) ||
      (al_at(tc, 1n) === null) ||
      (al_at(nc, 1n) === null) ||
      (!(xafListLen(al_at(tc, 1n)) === xafListLen(al_at(nc, 1n)))))) {
      return [null, null];
    } else {
      const npat = xafItemNode(head(al_at(nc, 1n)));
      const b2 = xafBindPatVars(npat, curB);
      const [ok1, hm1] = xafDiscExtractItems(tail(al_at(tc, 1n)), tail(al_at(nc, 1n)), gsMap, b2, hmap);
      if ((ok1 === null)) {
        return [null, null];
      } else {
        return xafDiscExtractMatchCls(tail(tcls), tail(ncls), gsMap, curB, hm1);
      }
    }
  }
}

/** Map each template hole ID to its concrete subtree and lexical bound map, recording any captured template gensyms. */
export function xafDiscExtractHoles(tnd: unknown, nd: unknown, gsMap: unknown, curB: unknown, hmap: unknown): unknown {
  if (al_truthy(xafDiscIsHoleP(tnd))) {
    const next = mapPut(hmap, al_at(tnd, 1n), cons(nd, curB));
    const captures = hmap.get(sym("captures"));
    return [true, (
      al_truthy(xafMentionsAny(nd, gsMap))
        ? mapPut(next, sym("captures"), xafDiscNoteCaptures(mapKeys(gsMap), nd, captures))
        : next
    )];
  } else if ((al_eq(al_at(tnd, 0n), sym("list")) && al_eq(al_at(nd, 0n), sym("list")))) {
    const tits = al_at(tnd, 1n);
    const nits = al_at(nd, 1n);
    if (((tits === null) || (!(xafListLen(tits) === xafListLen(nits))))) {
      if (((tits === null) && (nits === null))) {
        return [true, hmap];
      } else {
        return [null, null];
      }
    } else {
      const thn = xafSymLow(xafItemNode(head(tits)));
      if (al_equal(thn, "quote")) {
        return [true, hmap];
      } else if (((al_equal(thn, "let") || al_equal(thn, "let*") || al_equal(thn, "par-let")) &&
        (xafListLen(tits) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(tits))), 0n), sym("list")) &&
        al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")))) {
        const [okb, hm1, gs2, b2] = xafDiscExtractLetBnds(al_at(xafItemNode(head(tail(tits))), 1n), al_at(xafItemNode(head(tail(nits))), 1n), gsMap, curB, curB, al_equal(thn, "let*"), gsMap, hmap);
        if ((okb === null)) {
          return [null, null];
        } else {
          return xafDiscExtractItems(tail(tail(tits)), tail(tail(nits)), gs2, b2, hm1);
        }
      } else if ((al_equal(thn, "lambda") &&
        (xafListLen(tits) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")))) {
        const b2 = xafBindParamsMap(al_at(xafItemNode(head(tail(nits))), 1n), curB);
        const gs2 = xafDiscParamGensyms(al_at(xafItemNode(head(tail(tits))), 1n), gsMap);
        const [_lhdrT, lbodyT] = xafSkipLambdaHeader(tail(tail(tits)));
        const [_lhdrN, lbodyN] = xafSkipLambdaHeader(tail(tail(nits)));
        return xafDiscExtractItems(lbodyT, lbodyN, gs2, b2, hmap);
      } else if (((al_equal(thn, "mv-let") || al_equal(thn, "bind")) &&
        (xafListLen(tits) >= 4n) &&
        al_eq(al_at(xafItemNode(head(tail(nits))), 0n), sym("list")))) {
        const [okp, hm1] = xafDiscExtractHoles(xafItemNode(nth(2n, tits)), xafItemNode(nth(2n, nits)), gsMap, curB, hmap);
        if ((okp === null)) {
          return [null, null];
        } else {
          const b2 = xafBindParamsMap(al_at(xafItemNode(head(tail(nits))), 1n), curB);
          const gs2 = xafDiscParamGensyms(al_at(xafItemNode(head(tail(tits))), 1n), gsMap);
          return xafDiscExtractItems(tail(tail(tail(tits))), tail(tail(tail(nits))), gs2, b2, hm1);
        }
      } else if ((al_equal(thn, "match") && (xafListLen(tits) >= 2n))) {
        const [ok1, hm1] = xafDiscExtractHoles(xafItemNode(head(tail(tits))), xafItemNode(head(tail(nits))), gsMap, curB, hmap);
        if ((ok1 === null)) {
          return [null, null];
        } else {
          return xafDiscExtractMatchCls(tail(tail(tits)), tail(tail(nits)), gsMap, curB, hm1);
        }
      } else {
        return xafDiscExtractItems(tits, nits, gsMap, curB, hmap);
      }
    }
  } else {
    return [true, hmap];
  }
}

/**
 * Purity-safe repeated-param collapsing across all instances in the bucket.
 * Intersect hole purity flags across instances so only holes pure at every site can be merged.
 */
export function xafDiscUpdatePurity(i: unknown, hcnt: unknown, hmap: unknown, fctx: unknown, pmap: unknown): unknown {
  if ((i >= hcnt)) {
    return pmap;
  } else {
    const prev = pmap.get(i);
    const ent = hmap.get(i);
    const keep = (al_truthy(prev) ? xafExprPureP(head(ent), tail(ent), fctx) : null);
    return xafDiscUpdatePurity(al_wrap((i + 1n)), hcnt, hmap, fctx, mapPut(pmap, i, keep));
  }
}

/** Initialize all hole purity flags to `t` before intersecting across bucket instances. */
/** @unique pmap: (!map i64 bool), -> (!map i64 bool) */
export function xafDiscInitPureMap(i: bigint, hcnt: bigint, pmap: ReadonlyMap<bigint, boolean>): ReadonlyMap<bigint, boolean> {
  if ((i >= hcnt)) {
    return pmap;
  } else {
    return xafDiscInitPureMap(al_wrap((i + 1n)), hcnt, mapPut(pmap, i, true));
  }
}

/** Seed candidate mergeable hole pairs `(i . j)` from the first instance where both holes are pure and identical. */
export function xafDiscInitPairsInner(i: unknown, j: unknown, hcnt: unknown, hmap: unknown, pmap: unknown, acc: unknown): unknown {
  if ((j >= hcnt)) {
    return acc;
  } else {
    const ok = (
      al_truthy(pmap.get(i))
        ? (al_truthy(pmap.get(j)) ? xafDiscExactEq(head(hmap.get(i)), head(hmap.get(j))) : null)
        : null
    );
    return xafDiscInitPairsInner(i, al_wrap((j + 1n)), hcnt, hmap, pmap, (al_truthy(ok) ? cons(cons(i, j), acc) : acc));
  }
}

/** Collect all initial pure identical hole pairs `(i . j)` across `0 <= i < j < hcnt`. */
export function xafDiscInitPairsOuter(i: unknown, hcnt: unknown, hmap: unknown, pmap: unknown, acc: unknown): unknown {
  if ((i >= hcnt)) {
    return reverse(acc);
  } else {
    return xafDiscInitPairsOuter(al_wrap((i + 1n)), hcnt, hmap, pmap, xafDiscInitPairsInner(i, al_wrap((i + 1n)), hcnt, hmap, pmap, acc));
  }
}

/** Retain only hole pairs that remain pure and structurally identical in the current instance. */
export function xafDiscFilterPairs(pairs: unknown, hmap: unknown, pmap: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const pr = head(pairs);
    const h1 = head(pr);
    const h2 = tail(pr);
    const keep = (
      al_truthy(pmap.get(h1))
        ? (al_truthy(pmap.get(h2)) ? xafDiscExactEq(head(hmap.get(h1)), head(hmap.get(h2))) : null)
        : null
    );
    return xafDiscFilterPairs(tail(pairs), hmap, pmap, (al_truthy(keep) ? cons(pr, acc) : acc));
  }
}

/** Extract holes across every bucket instance to compute mergeable pure pairs and captured binders. */
export function xafDiscCheckBucketLoop(tnd: unknown, insts: unknown, hcnt: unknown, firstP: unknown, pmap: unknown, pairs: unknown, captures: unknown, scopedP: unknown): unknown {
  if ((insts === null)) {
    return [true, pairs, captures];
  } else {
    const inst = head(insts);
    const nd = al_at(inst, 0n);
    const bound = al_at(inst, 1n);
    const fctx = al_at(inst, 2n);
    const [ok, hmap] = xafDiscExtractHoles(tnd, nd, new Map(), bound, mapPut(new Map(), sym("captures"), captures));
    if (((ok === null) || ((!al_truthy(scopedP)) && (!(mapKeys(hmap.get(sym("captures"))) === null))))) {
      return [null, null, null];
    } else {
      const pmap2 = xafDiscUpdatePurity(0n, hcnt, hmap, fctx, pmap);
      const pairs2 = (
        al_truthy(firstP)
          ? xafDiscInitPairsOuter(0n, hcnt, hmap, pmap2, null)
          : xafDiscFilterPairs(pairs, hmap, pmap2, null)
      );
      return xafDiscCheckBucketLoop(tnd, tail(insts), hcnt, null, pmap2, pairs2, hmap.get(sym("captures")), scopedP);
    }
  }
}

/** Find the earliest canonical hole ID that a repeated pure hole merges into, or -1 if distinct. */
export function xafDiscFindMergeParent(h: unknown, pairs: unknown): unknown {
  if ((pairs === null)) {
    return -1n;
  } else if ((tail(head(pairs)) === h)) {
    return head(head(pairs));
  } else {
    return xafDiscFindMergeParent(h, tail(pairs));
  }
}

/** Assign parameter names `p0..p5` to unique/merged holes, rejecting templates outside 1..6 parameters. */
export function xafDiscAssignParamsLoop(h: unknown, hcnt: unknown, pairs: unknown, hToP: unknown, pcnt: unknown, paramsRev: unknown): unknown {
  if ((h >= hcnt)) {
    if (((pcnt >= 1n) && (pcnt <= 6n))) {
      return [true, hToP, reverse(paramsRev)];
    } else {
      return [null, null, null];
    }
  } else {
    const par = xafDiscFindMergeParent(h, pairs);
    if ((par >= 0n)) {
      return xafDiscAssignParamsLoop(al_wrap((h + 1n)), hcnt, pairs, mapPut(hToP, h, hToP.get(par)), pcnt, paramsRev);
    } else if ((pcnt >= 6n)) {
      return [null, null, null];
    } else {
      const pname = ("p" + al_str(pcnt));
      return xafDiscAssignParamsLoop(al_wrap((h + 1n)), hcnt, pairs, mapPut(hToP, h, pname), al_wrap((pcnt + 1n)), cons(pname, paramsRev));
    }
  }
}

/**
 * Expose a binder as a syntax argument only when a hole uses it. The macro
 * reuses the caller's binder and splices its dependent fragment verbatim.
 */
export function xafDiscBinderParams(names: unknown, idx: unknown, lifted: unknown, params: unknown): unknown {
  if ((names === null)) {
    return [lifted, params];
  } else {
    const pname = ("b" + al_str(idx));
    return xafDiscBinderParams(tail(names), al_wrap((idx + 1n)), mapPut(lifted, head(names), pname), cons(pname, params));
  }
}

/** Build a synthetic `,param` unquote node for inserting a macro parameter into a quasiquote template. */
export function xafDiscUnquoteParam(name: unknown): unknown {
  return [sym("quote"), ",", xafMkSymItem(name), -1n, -1n, -1n];
}

/** Replace holes and lifted binders with unquoted parameters across a list of template items. */
export function xafDiscFillHolesItems(items: unknown, hToP: unknown, lifted: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return reverse(acc);
  } else {
    const nd2 = xafDiscFillHoles(xafItemNode(head(items)), hToP, lifted);
    return xafDiscFillHolesItems(tail(items), hToP, lifted, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Substitute LGG holes and captured scoped binders with `,pN` / `,bN` unquotes to form a macro template. */
export function xafDiscFillHoles(nd: unknown, hToP: unknown, lifted: unknown): unknown {
  if (al_truthy(xafDiscIsHoleP(nd))) {
    return xafDiscUnquoteParam(hToP.get(al_at(nd, 1n)));
  } else if ((al_truthy(xafIsGsNodeP(nd)) && lifted.has(al_at(nd, 2n)))) {
    return xafDiscUnquoteParam(lifted.get(al_at(nd, 2n)));
  } else if ((al_eq(al_at(nd, 0n), sym("list")) && (!(al_equal(xafListHeadLow(nd), "quote"))))) {
    return xafMkListNode(xafDiscFillHolesItems(al_at(nd, 1n), hToP, lifted, null), null);
  } else {
    return nd;
  }
}

/**
 * Canonical renumbering of surviving auto-gensyms to v0#, v1#, ...
 * Renumber surviving auto-gensym binders inside `let`/`let*` headers to canonical `v0#`, `v1#`, ... order.
 */
export function xafDiscRenumLetBnds(bitems: unknown, outerRen: unknown, curRen: unknown, gcnt: unknown, seqP: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return [reverse(acc), curRen, gcnt];
  } else {
    const bnd = xafItemNode(head(bitems));
    if ((al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))) {
      const lhs = xafItemNode(head(al_at(bnd, 1n)));
      const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
      const evalRen = (al_truthy(seqP) ? curRen : outerRen);
      const [rhs2, g1] = xafDiscRenumGs(rhs, evalRen, gcnt);
      if (al_truthy(xafIsGsNodeP(lhs))) {
        const old = al_at(lhs, 2n);
        const ngs = ("v" + al_str(g1) + "#");
        const lhs2 = [sym("atom"), ngs, ngs, -1n, -1n, -1n, true];
        const nb = xafMkListNode([xafMkItem(null, lhs2, ""), xafMkItem(null, rhs2, "")], null);
        return xafDiscRenumLetBnds(tail(bitems), outerRen, mapPut(curRen, old, ngs), al_wrap((g1 + 1n)), seqP, cons(xafMkItem(null, nb, ""), acc));
      } else {
        const nb = xafMkListNode([xafMkItem(null, lhs, ""), xafMkItem(null, rhs2, "")], null);
        return xafDiscRenumLetBnds(tail(bitems), outerRen, curRen, g1, seqP, cons(xafMkItem(null, nb, ""), acc));
      }
    } else {
      return xafDiscRenumLetBnds(tail(bitems), outerRen, curRen, gcnt, seqP, cons(head(bitems), acc));
    }
  }
}

/** Apply canonical auto-gensym renumbering across a list of template items. */
export function xafDiscRenumItems(items: unknown, ren: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [reverse(acc), gcnt];
  } else {
    const [nd2, g1] = xafDiscRenumGs(xafItemNode(head(items)), ren, gcnt);
    return xafDiscRenumItems(tail(items), ren, g1, cons(xafMkItem(null, nd2, ""), acc));
  }
}

/** Renumber surviving auto-gensym parameters in `lambda`/`bind` headers to canonical `vN#` names. */
export function xafDiscRenumParams(items: unknown, ren: unknown, gcnt: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return [xafMkListNode(reverse(acc), null), ren, gcnt];
  } else {
    const param = xafItemNode(head(items));
    if (al_truthy(xafIsGsNodeP(param))) {
      const gs = ("v" + al_str(gcnt) + "#");
      return xafDiscRenumParams(tail(items), mapPut(ren, al_at(param, 2n), gs), al_wrap((gcnt + 1n)), cons(xafMkSymItem(gs), acc));
    } else {
      return xafDiscRenumParams(tail(items), ren, gcnt, cons(head(items), acc));
    }
  }
}

/** Walk a template to canonically renumber remaining auto-gensyms in deterministic DFS order. */
export function xafDiscRenumGs(nd: unknown, ren: unknown, gcnt: unknown): unknown {
  if ((!(xafUnqInner(nd) === null))) {
    return [nd, gcnt];
  } else if (al_eq(al_at(nd, 0n), sym("atom"))) {
    if ((al_truthy(xafIsGsNodeP(nd)) && ren.has(al_at(nd, 2n)))) {
      const ngs = ren.get(al_at(nd, 2n));
      return [[sym("atom"), ngs, ngs, -1n, -1n, -1n, true], gcnt];
    } else {
      return [nd, gcnt];
    }
  } else if (al_eq(al_at(nd, 0n), sym("quote"))) {
    return [nd, gcnt];
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return [nd, gcnt];
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        return [nd, gcnt];
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [b2, ren2, g1] = xafDiscRenumLetBnds(al_at(xafItemNode(head(tail(items))), 1n), ren, ren, gcnt, al_equal(hn, "let*"), null);
        const [bd2, g2] = xafDiscRenumItems(tail(tail(items)), ren2, g1, null);
        return [xafMkListNode(cons(head(items), cons(xafMkItem(null, xafMkListNode(b2, null), ""), bd2)), null), g2];
      } else if ((al_equal(hn, "lambda") &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [params, ren2, g1] = xafDiscRenumParams(al_at(xafItemNode(head(tail(items))), 1n), ren, gcnt, null);
        const [lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
        const [body, g2] = xafDiscRenumItems(lbody, ren2, g1, null);
        return [xafMkListNode(cons(head(items), cons(xafMkItem(null, params, ""), xafAppend(lhdr, body))), null), g2];
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
        (xafListLen(items) >= 4n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [producer, g1] = xafDiscRenumGs(xafItemNode(nth(2n, items)), ren, gcnt);
        const [params, ren2, g2] = xafDiscRenumParams(al_at(xafItemNode(head(tail(items))), 1n), ren, g1, null);
        const [body, g3] = xafDiscRenumItems(tail(tail(tail(items))), ren2, g2, null);
        return [xafMkListNode(cons(head(items), cons(xafMkItem(null, params, ""), cons(xafMkItem(null, producer, ""), body))), null), g3];
      } else {
        const [xs2, g1] = xafDiscRenumItems(items, ren, gcnt, null);
        return [xafMkListNode(xs2, null), g1];
      }
    }
  } else {
    return [nd, gcnt];
  }
}

/** Build a lookup map of a candidate template's declared parameter names. */
export function xafDiscMakePset(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    return xafDiscMakePset(tail(params), mapPut(acc, head(params), true));
  }
}

/** Certify a discovered `(params, tmpl)` pair using the same Tier 2 validator used by `--fold-macros`. */
export function xafDiscValidateCand(params: unknown, tmpl: unknown): unknown {
  const k = xafListLen(params);
  if (((k < 1n) ||
    (k > 6n) ||
    (!(al_eq(al_at(tmpl, 0n), sym("list")))) ||
    (al_at(tmpl, 1n) === null) ||
    al_truthy(xafT2BadTmplHeadP(xafItemNode(head(al_at(tmpl, 1n))))))) {
    return null;
  } else {
    const pset = xafDiscMakePset(params, new Map());
    const fctx0 = [new Map(), null, new Map(), new Map(), null, new Map(), new Map(), null, new Map()];
    const [okt, used] = xafT2ValidateTmpl(tmpl, pset, null, new Map(), fctx0);
    return (al_truthy(okt) ? xafT2AllParamsUsedP(params, used) : null);
  }
}

/**
 * Collect free literal symbols in a candidate template (for non-anaphoric check)
 * Collect free literal symbols from `let`/`let*` binding RHSs while adding LHS binders to template-local scope.
 */
export function xafDiscTmplFreeLetBnds(bitems: unknown, outerL: unknown, curL: unknown, seqP: unknown, acc: unknown): unknown {
  if ((bitems === null)) {
    return [curL, acc];
  } else {
    const bnd = xafItemNode(head(bitems));
    if ((al_eq(al_at(bnd, 0n), sym("list")) && (xafListLen(al_at(bnd, 1n)) === 2n))) {
      const lhs = xafItemNode(head(al_at(bnd, 1n)));
      const rhs = xafItemNode(head(tail(al_at(bnd, 1n))));
      const acc1 = xafDiscTmplFreeSyms(rhs, (al_truthy(seqP) ? curL : outerL), acc);
      const bnm = xafBndLhsSym(bnd);
      const curL2 = ((bnm === null) ? curL : mapPut(curL, bnm, true));
      return xafDiscTmplFreeLetBnds(tail(bitems), outerL, curL2, seqP, acc1);
    } else {
      return xafDiscTmplFreeLetBnds(tail(bitems), outerL, curL, seqP, acc);
    }
  }
}

/** Accumulate free literal symbols across a list of template items. */
export function xafDiscTmplFreeItems(items: unknown, tloc: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xafDiscTmplFreeItems(tail(items), tloc, xafDiscTmplFreeSyms(xafItemNode(head(items)), tloc, acc));
  }
}

/** Collect all free literal symbols in a candidate template to filter out anaphoric captures. */
export function xafDiscTmplFreeSyms(nd: unknown, tloc: unknown, acc: unknown): unknown {
  if ((!(xafUnqInner(nd) === null))) {
    return acc;
  } else if (al_eq(al_at(nd, 0n), sym("quote"))) {
    return acc;
  } else if (al_eq(al_at(nd, 0n), sym("atom"))) {
    if ((al_truthy(xafIsSymNode(nd)) && (!al_truthy(xafIsGsNodeP(nd))))) {
      const low = al_at(nd, 2n);
      if ((al_equal(low, "nil") ||
        al_equal(low, "t") ||
        (al_at(low, 0n) === 58n) ||
        (al_at(low, 0n) === 33n) ||
        tloc.has(low))) {
        return acc;
      } else {
        return cons(low, acc);
      }
    } else {
      return acc;
    }
  } else if (al_eq(al_at(nd, 0n), sym("list"))) {
    const items = al_at(nd, 1n);
    if ((items === null)) {
      return acc;
    } else {
      const hn = xafSymLow(xafItemNode(head(items)));
      if (al_equal(hn, "quote")) {
        return acc;
      } else if (((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let")) &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [tloc2, acc1] = xafDiscTmplFreeLetBnds(al_at(xafItemNode(head(tail(items))), 1n), tloc, tloc, al_equal(hn, "let*"), acc);
        return xafDiscTmplFreeItems(tail(tail(items)), tloc2, acc1);
      } else if ((al_equal(hn, "lambda") &&
        (xafListLen(items) >= 3n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const [_lhdr, lbody] = xafSkipLambdaHeader(tail(tail(items)));
        return xafDiscTmplFreeItems(lbody, xafBindParamsMap(al_at(xafItemNode(head(tail(items))), 1n), tloc), acc);
      } else if (((al_equal(hn, "mv-let") || al_equal(hn, "bind")) &&
        (xafListLen(items) >= 4n) &&
        al_eq(al_at(xafItemNode(head(tail(items))), 0n), sym("list")))) {
        const acc1 = xafDiscTmplFreeSyms(xafItemNode(nth(2n, items)), tloc, acc);
        return xafDiscTmplFreeItems(tail(tail(tail(items))), xafBindParamsMap(al_at(xafItemNode(head(tail(items))), 1n), tloc), acc1);
      } else {
        return xafDiscTmplFreeItems(items, tloc, acc);
      }
    }
  } else {
    return acc;
  }
}

/** Test whether any free literal symbol in a template is shadowed by a site's lexical bindings. */
export function xafDiscCapturesBoundP(fsyms: unknown, bound: unknown): unknown {
  if ((fsyms === null)) {
    return null;
  } else if (bound.has(head(fsyms))) {
    return true;
  } else {
    return xafDiscCapturesBoundP(tail(fsyms), bound);
  }
}

/**
 * Exact O(1) structural pre-filter on child 1 & child 2 of a template list.
 * Returns nil (wildcard) or #(list len head-low) / #(list-len len) / #(atom low).
 */
export function xafDiscChildFlt(tc: unknown): unknown {
  if ((!(xafUnqInner(tc) === null))) {
    return null;
  } else if (al_eq(al_at(tc, 0n), sym("atom"))) {
    if (al_truthy(xafIsGsNodeP(tc))) {
      return null;
    } else {
      return [sym("atom"), al_at(tc, 2n)];
    }
  } else if (al_eq(al_at(tc, 0n), sym("list"))) {
    const its = al_at(tc, 1n);
    if ((its === null)) {
      return [sym("list-len"), 0n];
    } else {
      const hd = xafItemNode(head(its));
      if (((xafUnqInner(hd) === null) && al_truthy(xafIsSymNode(hd)) && (!al_truthy(xafIsGsNodeP(hd))))) {
        return [sym("list"), xafListLen(its), al_at(hd, 2n)];
      } else {
        return [sym("list-len"), xafListLen(its)];
      }
    }
  } else {
    return null;
  }
}

/** Evaluate a precomputed O(1) structural child filter (`'atom`, `'list`, or `'list-len`) against a candidate CST child node. */
export function xafDiscChildMatchP(flt: unknown, nc: unknown): unknown {
  if ((flt === null)) {
    return true;
  } else {
    const fk = al_at(flt, 0n);
    if (al_eq(fk, sym("atom"))) {
      return (al_eq(al_at(nc, 0n), sym("atom")) && al_equal(al_at(nc, 2n), al_at(flt, 1n)));
    } else if (al_eq(fk, sym("list"))) {
      return (
        al_eq(al_at(nc, 0n), sym("list"))
          ? (() => {
            const its = al_at(nc, 1n);
            return (
              pairp(its)
                ? (() => {
                  const hd = xafItemNode(head(its));
                  return (
                    al_truthy(xafIsSymNode(hd))
                      ? (al_equal(al_at(hd, 2n), al_at(flt, 2n)) && al_bool((xafListLen(its) === al_at(flt, 1n))))
                      : null
                  );
                })()
                : null
            );
          })()
          : null
      );
    } else {
      return (al_eq(al_at(nc, 0n), sym("list")) && al_bool((xafListLen(al_at(nc, 1n)) === al_at(flt, 1n))));
    }
  }
}

/** Apply child-1 and child-2 structural pre-filters to reject non-matching macro sites before running the full Tier 2 matcher. */
export function xafDiscNodeFltOk(f1: unknown, f2: unknown, nd: unknown): unknown {
  const its = al_at(nd, 1n);
  return (
    al_truthy(((f1 === null) ? true : xafDiscChildMatchP(f1, xafItemNode(head(tail(its))))))
      ? ((f2 === null) ? true : xafDiscChildMatchP(f2, xafItemNode(nth(2n, its))))
      : null
  );
}

/** Count non-overlapping Tier 2 foldable matches and exact AST node savings across candidate sites. */
export function xafDiscCountMatchesLoop(spec: unknown, fsyms: unknown, f1: unknown, f2: unknown, sites: unknown, remCnt: unknown, minNeed: unknown, curFile: unknown, skipUntil: unknown, cnt: unknown, savings: unknown): unknown {
  if ((sites === null)) {
    return [cnt, savings];
  } else if ((al_wrap((cnt + remCnt)) < minNeed)) {
    return [0n, 0n];
  } else {
    const s = head(sites);
    const fidx = al_at(s, 0n);
    const inId = al_at(s, 1n);
    const outId = al_at(s, 2n);
    const nd = al_at(s, 3n);
    const bound = al_at(s, 4n);
    const fctx = al_at(s, 5n);
    const sk = ((fidx === curFile) ? skipUntil : -1n);
    if (((inId <= sk) ||
      (!(al_truthy(xafDiscNodeFltOk(f1, f2, nd)))) ||
      al_truthy(xafDiscCapturesBoundP(fsyms, bound)))) {
      return xafDiscCountMatchesLoop(spec, fsyms, f1, f2, tail(sites), al_wrap((remCnt - 1n)), minNeed, fidx, sk, cnt, savings);
    } else {
      const [ok, callNd, ncnt] = xafTryOneT2Core(spec, nd, bound, fctx, true, al_at(s, 7n), al_at(s, 6n), al_at(s, 8n));
      if (al_truthy(ok)) {
        const oldSz = ((al_at(s, 8n) > 0n) ? al_at(s, 8n) : xafAstNodeCount(nd));
        return xafDiscCountMatchesLoop(spec, fsyms, f1, f2, tail(sites), al_wrap((remCnt - 1n)), minNeed, fidx, outId, al_wrap((cnt + 1n)), al_wrap((savings + al_wrap((oldSz - ncnt)))));
      } else {
        return xafDiscCountMatchesLoop(spec, fsyms, f1, f2, tail(sites), al_wrap((remCnt - 1n)), minNeed, fidx, sk, cnt, savings);
      }
    }
  }
}

/** Build the secondary site-index key (`:A:<atom>` or `:L:<len>:<head>`) from a template's child-1 filter to narrow candidate site lookups. */
export function xafDiscTmplSubkey(hak: unknown, f1: unknown): unknown {
  if ((f1 === null)) {
    return null;
  } else if (al_eq(al_at(f1, 0n), sym("atom"))) {
    return (hak + ":A:" + al_at(f1, 1n));
  } else if (al_eq(al_at(f1, 0n), sym("list"))) {
    return (hak + ":L:" + al_str(al_at(f1, 1n)) + ":" + al_at(f1, 2n));
  } else {
    return null;
  }
}

/** Measure true non-overlapping match count and AST savings for a candidate template using the Tier 2 matcher. */
export function xafDiscCountMatches(params: unknown, tmpl: unknown, siteIdx: unknown, minNeed: unknown): unknown {
  const hak = xafDiscHeadArityKey(tmpl);
  const tits = al_at(tmpl, 1n);
  const f1 = (pairp(tail(tits)) ? xafDiscChildFlt(xafItemNode(head(tail(tits)))) : null);
  const subk = xafDiscTmplSubkey(hak, f1);
  const ent = siteIdx.get(((subk === null) ? hak : subk));
  if (((ent === null) || (head(ent) < minNeed) || al_truthy(xafHasInternalSymLoop([tmpl])))) {
    return [0n, 0n];
  } else {
    const tot = head(ent);
    const sites = tail(ent);
    const f1Chk = ((subk === null) ? f1 : null);
    const f2 = (
      (pairp(tail(tits)) && pairp(tail(tail(tits))))
        ? xafDiscChildFlt(xafItemNode(nth(2n, tits)))
        : null
    );
    const fsyms = xafDiscTmplFreeSyms(tmpl, new Map(), null);
    const spec = ["__xaf_disc_cand__", "__xaf_disc_cand__", params, tmpl];
    return xafDiscCountMatchesLoop(spec, fsyms, f1Chk, f2, sites, tot, minNeed, -1n, -1n, 0n, 0n);
  }
}

/** Validate, deduplicate, and score a candidate template by MDL net node gain (`savings - def_overhead`). */
export function xafDiscScoreTemplate(params: unknown, tmpl: unknown, siteIdx: unknown, minGain: unknown, scopedP: unknown, seen: unknown, cands: unknown): unknown {
  if ((!(al_truthy(xafDiscValidateCand(params, tmpl))))) {
    return [seen, cands];
  } else {
    const canon = xafDiscCanonStr(tmpl);
    if (seen.has(canon)) {
      return [seen, cands];
    } else {
      const seen2 = mapPut(seen, canon, true);
      const arity = xafListLen(params);
      const tmplSz = xafAstNodeCount(tmpl);
      const unitSavings = al_wrap((tmplSz - al_wrap((1n + arity))));
      const defOv = al_wrap(((al_truthy(scopedP) ? 5n : 4n) + al_wrap((arity + tmplSz))));
      if (((!al_truthy(scopedP)) && (unitSavings <= 0n))) {
        return [seen2, cands];
      } else {
        const needGain = al_wrap((minGain + defOv));
        const minNeed = (
          (al_truthy(scopedP) || (needGain <= 0n))
            ? 3n
            : (() => {
              const ceilM = al_wrap(al_div(al_wrap((needGain + al_wrap((unitSavings - 1n)))), unitSavings));
              if ((ceilM > 3n)) {
                return ceilM;
              } else {
                return 3n;
              }
            })()
        );
        const [matches, savings] = xafDiscCountMatches(params, tmpl, siteIdx, minNeed);
        const gain = al_wrap(((al_truthy(scopedP) ? savings : al_wrap((matches * unitSavings))) - defOv));
        if (((matches >= 3n) && (gain >= minGain))) {
          return [seen2, cons([gain, matches, arity, tmplSz, canon, params, tmpl], cands)];
        } else {
          return [seen2, cands];
        }
      }
    }
  }
}

/** Generalize a family of instances via LGG, collapse pure repeated holes, renumber gensyms, and score the candidate. */
export function xafDiscEvalFamily(insts: unknown, siteIdx: unknown, minGain: unknown, scopedP: unknown, seen: unknown, cands: unknown): unknown {
  const [okl, tnd, hcnt] = xafDiscLggBucket(insts);
  if ((okl === null)) {
    return [seen, cands];
  } else {
    const [okp, pairs, captures] = xafDiscCheckBucketLoop(tnd, insts, hcnt, true, xafDiscInitPureMap(0n, hcnt, new Map()), null, new Map(), scopedP);
    if ((okp === null)) {
      return [seen, cands];
    } else {
      const [oka, hToP, params] = xafDiscAssignParamsLoop(0n, hcnt, pairs, new Map(), 0n, null);
      if ((oka === null)) {
        return [seen, cands];
      } else {
        const [lifted, binders] = xafDiscBinderParams(mapKeys(captures), 0n, new Map(), null);
        const tmpl0 = xafDiscFillHoles(tnd, hToP, lifted);
        const allParams = xafRevAppend(binders, params);
        const [tmpl, gfin] = xafDiscRenumGs(tmpl0, new Map(), 0n);
        return xafDiscScoreTemplate(allParams, tmpl, siteIdx, minGain, scopedP, seen, cands);
      }
    }
  }
}

/**
 * Use at most five evenly spaced seeds, including the endpoints. Each pair
 * proposes a template whose support is checked against all eligible sites.
 */
export function xafDiscSampleSeeds(insts: unknown, last: unknown, pos: unknown, picked: unknown, acc: unknown): unknown {
  if ((picked === 5n)) {
    return reverse(acc);
  } else if ((pos === al_wrap(al_div(al_wrap((last * picked)), 4n)))) {
    return xafDiscSampleSeeds(tail(insts), last, al_wrap((pos + 1n)), al_wrap((picked + 1n)), cons(head(insts), acc));
  } else {
    return xafDiscSampleSeeds(tail(insts), last, al_wrap((pos + 1n)), picked, acc);
  }
}

/** Propose pairwise higher-order templates between one seed and remaining seeds to overcome noisy buckets. */
export function xafDiscEvalSeedPairs(seed: unknown, rest: unknown, siteIdx: unknown, minGain: unknown, seen: unknown, cands: unknown): unknown {
  if ((rest === null)) {
    return [seen, cands];
  } else {
    const [seen2, cands2] = xafDiscEvalFamily([seed, head(rest)], siteIdx, minGain, true, seen, cands);
    return xafDiscEvalSeedPairs(seed, tail(rest), siteIdx, minGain, seen2, cands2);
  }
}

/** Evaluate all unordered pairs of sampled bucket seeds in higher-order discovery mode. */
export function xafDiscEvalSeeds(seeds: unknown, siteIdx: unknown, minGain: unknown, seen: unknown, cands: unknown): unknown {
  if ((tail(seeds) === null)) {
    return [seen, cands];
  } else {
    const [seen2, cands2] = xafDiscEvalSeedPairs(head(seeds), tail(seeds), siteIdx, minGain, seen, cands);
    return xafDiscEvalSeeds(tail(seeds), siteIdx, minGain, seen2, cands2);
  }
}

/** Run template generalization and scoring over every skeleton bucket with at least 3 instances. */
export function xafDiscEvalBuckets(bkeys: unknown, bmap: unknown, siteIdx: unknown, minGain: unknown, scopedP: unknown, seen: unknown, cands: unknown): unknown {
  if ((bkeys === null)) {
    return cands;
  } else {
    const rinsts = bmap.get(head(bkeys));
    if (((rinsts === null) || (tail(rinsts) === null) || (tail(tail(rinsts)) === null))) {
      return xafDiscEvalBuckets(tail(bkeys), bmap, siteIdx, minGain, scopedP, seen, cands);
    } else {
      const insts = reverse(rinsts);
      const [seen2, cands2] = xafDiscEvalFamily(insts, siteIdx, minGain, scopedP, seen, cands);
      if ((al_truthy(scopedP) && pairp(tail(tail(tail(insts)))))) {
        const size = xafListLen(insts);
        const seeds = ((size <= 5n) ? insts : xafDiscSampleSeeds(insts, al_wrap((size - 1n)), 0n, 0n, null));
        const [seen3, cands3] = xafDiscEvalSeeds(seeds, siteIdx, minGain, seen2, cands2);
        return xafDiscEvalBuckets(tail(bkeys), bmap, siteIdx, minGain, scopedP, seen3, cands3);
      } else {
        return xafDiscEvalBuckets(tail(bkeys), bmap, siteIdx, minGain, scopedP, seen2, cands2);
      }
    }
  }
}

/** Total order comparator ranking candidates by MDL gain DESC, match count DESC, then canonical string ASC. */
export function xafDiscCandBetterP(a: readonly unknown[], b: readonly unknown[]): boolean {
  const ga = al_at(a, 0n);
  const gb = al_at(b, 0n);
  if ((ga > gb)) {
    return true;
  } else if ((ga < gb)) {
    return null;
  } else {
    const ma = al_at(a, 1n);
    const mb = al_at(b, 1n);
    if ((ma > mb)) {
      return true;
    } else if ((ma < mb)) {
      return null;
    } else {
      return al_bool((xafDiscStrCmp(al_at(a, 4n), al_at(b, 4n)) < 0n));
    }
  }
}

/** Split a list into two alternating halves for deterministic merge sort. */
export function xafDiscSplitLoop<A>(xs: readonly A[], left: readonly A[], right: readonly A[], toggle: boolean): unknown {
  if ((xs === null)) {
    return [left, right];
  } else if (al_truthy(toggle)) {
    return xafDiscSplitLoop(tail(xs), cons(head(xs), left), right, null);
  } else {
    return xafDiscSplitLoop(tail(xs), left, cons(head(xs), right), true);
  }
}

/** Merge two sorted lists under a checked binary comparator. */
export function xafDiscMergeLoop<A>(xs: readonly A[], ys: readonly A[], cmp: XafCmp<A>, acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return xafRevAppend(acc, ys);
  } else if ((ys === null)) {
    return xafRevAppend(acc, xs);
  } else if (al_truthy(cmp(head(xs), head(ys)))) {
    return xafDiscMergeLoop(tail(xs), ys, cmp, cons(head(xs), acc));
  } else {
    return xafDiscMergeLoop(xs, tail(ys), cmp, cons(head(ys), acc));
  }
}

/** Generic deterministic merge sort parameterized by a checked binary comparator. */
export function xafDiscMergeSort<A>(xs: readonly A[], cmp: XafCmp<A>): readonly A[] {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    const [l, r] = xafDiscSplitLoop(xs, null, null, true);
    return xafDiscMergeLoop(xafDiscMergeSort(l, cmp), xafDiscMergeSort(r, cmp), cmp, null);
  }
}

/** Deterministically merge-sort discovered macro candidates. */
export function xafDiscSortCands(xs: readonly (readonly unknown[])[]): readonly (readonly unknown[])[] {
  return xafDiscMergeSort(xs, xafDiscCandBetterP);
}

/** Take the top-N highest-ranked items from a list. */
export function xafDiscTakeLoop<A>(xs: readonly A[], n: bigint, acc: readonly A[]): readonly A[] {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xafDiscTakeLoop(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Format a macro parameter list as space-separated names. */
export function xafDiscJoinParams(params: XafStrList, acc: XafStrList): string {
  if ((params === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const acc2 = ((acc === null) ? [head(params)] : cons(head(params), cons(" ", acc)));
    return xafDiscJoinParams(tail(params), acc2);
  }
}

/** Allocate the next `<prefix><idx>` macro name unused anywhere in the input files. */
export function xafDiscNextFreeName(prefix: string, idx: bigint, used: XafStrSet): unknown {
  const cand = (prefix + al_str(idx));
  const low = stringDowncase(cand);
  if (used.has(low)) {
    return xafDiscNextFreeName(prefix, al_wrap((idx + 1n)), used);
  } else {
    return [cand, al_wrap((idx + 1n)), mapPut(used, low, true)];
  }
}

/** Pretty-print ranked macro candidates as ready-to-paste `(defmacro ...)` blocks with MDL stats. */
export function xafDiscFormatCands(cands: unknown, prefix: unknown, rank: unknown, nameIdx: unknown, used: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = head(cands);
    const gain = al_at(c, 0n);
    const matches = al_at(c, 1n);
    const arity = al_at(c, 2n);
    const tmplSz = al_at(c, 3n);
    const params = al_at(c, 5n);
    const tmpl = al_at(c, 6n);
    const [mname, nextIdx, used2] = xafDiscNextFreeName(prefix, nameIdx, used);
    const pstr = xafDiscJoinParams(params, null);
    const qqNd = [sym("quote"), "`", xafMkItem(null, tmpl, ""), -1n, -1n, -1n];
    const bodyS = xafEmitNode("", qqNd, 2n);
    const block = ("\n\n;; [" + al_str(rank) + "] gain=" + al_str(gain) + " matches=" + al_str(matches) + " arity=" + al_str(arity) + " tmpl_nodes=" + al_str(tmplSz) + "\n(defmacro " + mname + " (" + pstr + ")\n  " + bodyS + ")");
    return xafDiscFormatCands(tail(cands), prefix, al_wrap((rank + 1n)), nextIdx, used2, cons(block, acc));
  }
}

/** End-to-end macro discovery pipeline over `(path . src)` pairs returning formatted `defmacro` suggestions. */
export function xafDiscoverSources(srcPairs: readonly [string, string][], dcfg: readonly unknown[]): unknown {
  const prefix = al_vec_get_or(dcfg, 1n, "auto-mac-");
  const minGain = al_vec_get_or(dcfg, 2n, 25n);
  const maxCnt = al_vec_get_or(dcfg, 3n, 15n);
  const scopedP = al_vec_get_or(dcfg, 4n, null);
  if ((!al_truthy(xafDiscValidPrefixP(prefix)))) {
    return [null, ("alien-fmt: invalid --discover-prefix: " + prefix), null];
  } else {
    const [ok, sites, used] = xafDiscParseAllFiles(srcPairs, 0n, null, new Map());
    if ((ok === null)) {
      return [null, sites, null];
    } else {
      const [siteIdx, bmap, bkeys] = xafDiscIndexSites(sites, scopedP, new Map(), new Map(), null);
      const rawCands = xafDiscEvalBuckets(bkeys, bmap, siteIdx, minGain, scopedP, new Map(), null);
      const sorted = xafDiscSortCands(rawCands);
      const top = xafDiscTakeLoop(sorted, maxCnt, null);
      const mode = (al_truthy(scopedP) ? "--discover-higher-order" : "--discover-macros");
      const hdr = (";; alien-fmt " + mode + ": " + al_str(xafListLen(top)) + " candidate(s) (files=" + al_str(xafListLen(srcPairs)) + " min_gain=" + al_str(minGain) + " max=" + al_str(maxCnt) + ")");
      const out = (hdr + xafDiscFormatCands(top, prefix, 1n, 1n, used, null));
      return [true, out, top];
    }
  }
}

/** Read all input file paths into `(path . content)` pairs for multi-file macro discovery. */
/** @caps !fs */
export function xafDiscReadFiles(files: XafStrList, acc: readonly [string, string][]): readonly [string, string][] {
  if ((files === null)) {
    return reverse(acc);
  } else {
    const path = head(files);
    const src = readFile(path);
    return xafDiscReadFiles(tail(files), cons(cons(path, src), acc));
  }
}

/** CLI runner for `--discover-macros` / `--discover-higher-order` that reads files and prints candidates. */
/** @caps (!io !fs) */
export function xafDiscoverFiles(files: XafStrList, dcfg: readonly unknown[]): bigint {
  const srcPairs = xafDiscReadFiles(files, null);
  const [ok, out, top] = xafDiscoverSources(srcPairs, dcfg);
  if ((ok === null)) {
    throw new Error(out);
  } else {
    print(out);
    return 0n;
  }
}

/** Extract every `;` comment outside literals, skipping whole whitespace and atom runs. */
// local
function xafCollectCmtsLoop(s: string, i: bigint, n: bigint, acc: XafStrList): XafStrList {
  const p = bytesSkipWs(s, i);
  if ((p >= n)) {
    return reverse(acc);
  } else {
    const c = al_at(s, p);
    if ((c === 59n)) {
      const nl = bytesFindByte(s, p, 10n);
      const end = ((nl < 0n) ? n : nl);
      const txt = xafTrimRight(al_sub(s, p, end));
      const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
      return xafCollectCmtsLoop(s, nxt, n, cons(txt, acc));
    } else if (((c === 34n) || (c === 124n))) {
      const [ok, end, ls] = xafSkipLitLoop(s, al_wrap((p + 1n)), n, c, 0n);
      if (al_truthy(ok)) {
        return xafCollectCmtsLoop(s, end, n, acc);
      } else {
        return reverse(acc);
      }
    } else {
      const end = bytesScanAtom(s, p);
      return xafCollectCmtsLoop(s, ((p === end) ? al_wrap((p + 1n)) : end), n, acc);
    }
  }
}

/** Verify that formatting neither dropped, altered, nor reordered any shebang line or comment. */
export function xafCheckCommentsPreserved(before: string, after: string): boolean {
  return (
    al_equal(before, after)
      ? true
      : (() => {
        const sbB = xafShebangEnd(before);
        const sbA = xafShebangEnd(after);
        return (
          al_equal(al_sub(before, 0n, sbB), al_sub(after, 0n, sbA)) &&
          al_equal(xafCollectCmtsLoop(before, sbB, al_len(before), null), xafCollectCmtsLoop(after, sbA, al_len(after), null))
        );
      })()
  );
}

/** Self-test assertion checking exact formatted output, lossless comment preservation, and idempotency. */
/** @caps !io */
export function xafStCase(name: string, src: string, expected: string, flags: readonly unknown[]): boolean {
  const [ok, chg, out] = xafFormatSource(src, flags);
  if ((ok === null)) {
    print(("[FAIL] " + name + ": parse error: " + chg));
    return null;
  } else if ((!(al_equal(out, expected)))) {
    print(("[FAIL] " + name + "\n  expected:\n" + expected + "\n  got:\n" + out));
    return null;
  } else if ((!(al_truthy(xafCheckCommentsPreserved(src, out))))) {
    print(("[FAIL] " + name + ": comment mismatch"));
    return null;
  } else {
    const [ok2, chg2, out2] = xafFormatSource(out, flags);
    if (((ok2 === null) || (!(al_equal(out2, out))))) {
      print(("[FAIL] " + name + ": not idempotent\n" + out2));
      return null;
    } else {
      print(("  [PASS] " + name));
      return true;
    }
  }
}

/** Self-test assertion verifying parse success, comment preservation, and idempotency without pinning exact layout. */
/** @caps !io */
export function xafStCmtOk(name: string, src: string, flags: readonly unknown[]): boolean {
  const [ok, chg, out] = xafFormatSource(src, flags);
  if ((ok === null)) {
    print(("[FAIL] " + name + ": parse error: " + chg));
    return null;
  } else if ((!(al_truthy(xafCheckCommentsPreserved(src, out))))) {
    print(("[FAIL] " + name + ": comment mismatch\n  got:\n" + out));
    return null;
  } else {
    const [ok2, chg2, out2] = xafFormatSource(out, flags);
    if (((ok2 === null) || (!(al_equal(out2, out))))) {
      print(("[FAIL] " + name + ": not idempotent\n  out1:\n" + out + "\n  out2:\n" + out2));
      return null;
    } else {
      print(("  [PASS] " + name));
      return true;
    }
  }
}

/** Self-test assertion verifying that malformed source is cleanly rejected by the parser. */
/** @caps !io */
export function xafStParseErr(name: string, src: string, flags: readonly unknown[]): boolean {
  const [ok, chg, out] = xafFormatSource(src, flags);
  if ((ok === null)) {
    print(("  [PASS] " + name));
    return true;
  } else {
    print(("[FAIL] " + name + ": expected parse error, got ok"));
    return null;
  }
}

/** Self-test suite covering Tier 1 (`when`/`unless`/`when-let`/`if-let`) and Tier 2 template macro folding. */
/** @caps (!io !fs !exec) */
export function xafRunFoldSelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  return xafAllPass(xafStCase("fold-t1-when-single", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (print x)\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0) (print x)))\n", allFold), xafStCase("fold-t1-when-progn", "(import macros)\n(def f (x)\n  (if (> x 0)\n    (progn\n      (a x)\n      (b x))\n    nil))\n", "(import macros)\n(def f (x)\n  (when (> x 0)\n    (a x)\n    (b x)))\n", allFold), xafStCase("fold-t1-unless-single", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (print x)))\n", "(import macros)\n(def f (x)\n  (unless (= x 0) (print x)))\n", allFold), xafStCase("fold-t1-unless-progn", "(import macros)\n(def f (x)\n  (if (= x 0)\n    nil\n    (progn\n      (a x)\n      (b x))))\n", "(import macros)\n(def f (x)\n  (unless (= x 0)\n    (a x)\n    (b x)))\n", allFold), xafStCase("fold-t1-when-let-single", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k)) (+ v 1)))\n", allFold), xafStCase("fold-t1-when-let-progn", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (progn\n        (print v)\n        (+ v 1))\n      nil)))\n", "(import macros)\n(def f (m k)\n  (when-let (v (get m k))\n    (print v)\n    (+ v 1)))\n", allFold), xafStCase("fold-t1-if-let", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v\n      (+ v 1)\n      0)))\n", "(import macros)\n(def f (m k)\n  (if-let (v (get m k))\n    (+ v 1)\n    0))\n", allFold), xafStCase("fold-t1-qualified-alias", "(import macros :as m)\n(def f (a b tbl k)\n  (list\n    (if a (g1) nil)\n    (if b nil (g2))\n    (let ((v (get tbl k)))\n      (if v (+ v 1) nil))\n    (let ((w (get tbl k)))\n      (if w (+ w 2) 0))))\n", "(import macros :as m)\n(def f (a b tbl k)\n  (list (m/when a (g1))\n    (m/unless b (g2))\n    (m/when-let (v (get tbl k)) (+ v 1))\n    (m/if-let (w (get tbl k))\n      (+ w 2)\n      0)))\n", allFold), xafStCase("fold-t1-only-filter", "(import macros :only (when))\n(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", "(import macros :only (when))\n(def f (a b m k)\n  (list (when a 1)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", allFold), xafStUnchanged("fold-t1-default-flag-off", "(import macros)\n(def f (a m k)\n  (list\n    (if a 1 nil)\n    (let ((v (get m k)))\n      (if v (+ v 1) 0))))\n", all), xafStUnchanged("fold-t1-no-import-macros", "(def f (a b m k)\n  (list\n    (if a 1 nil)\n    (if b nil 2)\n    (let ((v (get m k)))\n      (if v (+ v 1) nil))\n    (let ((w (get m k)))\n      (if w (+ w 1) 0))))\n", allFold), xafStUnchanged("fold-t1-if-let-free-in-else-blocked", "(import macros)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (list v))))\n", allFold), xafStCase("fold-t1-shadowed-blocked", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (if x (progn 1 2) nil))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", "(import macros)\n(def unless (a b) b)\n(def f1 (when x)\n  (if x 1 nil))\n(def f2 (if x)\n  (if x 1 nil))\n(def f3 (let m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) 0)))\n(def f4 (progn x)\n  (when x (progn 1 2)))\n(def f5 (x a)\n  (match x\n    ((Mk when) (if a 1 nil))))\n(def f6 (x)\n  (if x nil 42))\n", allFold), xafStUnchanged("fold-t1-skip-quote-contract-defmacro-vec", "(import macros)\n(defmacro my-m (c)\n  `(if ,c 1 nil))\n(def f ((x int)) -> int\n  (requires (if (> x 0) t nil))\n  (ensures (if (> result 0) t nil))\n  (list '(if x 1 nil) #((if x 1 nil))))\n", allFold), xafStUnchanged("fold-t1-comment-in-discarded-wrapper", "(import macros)\n(def f (c m k)\n  (list\n    (if c\n      (a)\n      ;; keep-else-cmt\n      nil)\n    (if c (a) nil ; keep-eol\n      )\n    (let ((v (get m k))) ; keep-bnds-eol\n      (if v (+ v 1) 0))))\n", allFold), xafStCase("fold-t1-nested-compose-idempotent", "(import macros)\n(def f (a b)\n  (let ((v (if a 1 nil)))\n    (if v\n      (progn\n        (if b nil 2)\n        (let ((x 1))\n          (let ((y 2))\n            (+ v x y))))\n      nil)))\n", "(import macros)\n(def f (a b)\n  (when-let (v (when a 1))\n    (unless b 2)\n    (let* ((x 1)\n           (y 2))\n      (+ v x y))))\n", allFold), xafStCase("fold-t2-1arg-and-2arg", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (+ n 1) (+ (* n 2) (+ y 1))))\n", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(defmacro add-mul (a b)\n  `(+ (* ,a 2) ,b))\n(def f (n y)\n  (list (inc1 n) (add-mul n (inc1 y))))\n", allFold), xafStCase("fold-t2-repeated-param-pure-vs-impure", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (* (+ a 1) (+ a 1)) (* (next-id) (next-id))))\n", "(defmacro sq (x)\n  `(* ,x ,x))\n(def f (a)\n  (list (sq (+ a 1)) (* (next-id) (next-id))))\n", allFold), xafStCase("fold-t2-keeps-typed-binder-arguments", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n) (let (((x i64) n)) (+ (* 100 2) 500)))\n", "(defmacro bind-some (v init) `(let ((,v ,init)) (+ (* 100 2) 500)))\n(def demo (n)\n  (bind-some (x i64) n))\n", allFold), xafStUnchanged("fold-t2-keeps-special-form-head-under-shadowing", "(defmacro guarded-lambda (value) `(lambda (fn#) (list (fn# t 120 232) (+ ,value 99) 130)))\n(def demo (n)\n  (lambda (if) (list (if t 120 232) (+ n 99) 130)))\n", allFold), xafStCase("fold-t2-auto-gensym", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (let ((v (compute y)))\n    (+ v v)))\n", "(defmacro dbl-let (x)\n  `(let ((tmp# ,x))\n     (+ tmp# tmp#)))\n(def f (y)\n  (dbl-let (compute y)))\n", allFold), xafStCase("fold-t2-auto-gensym-capture-blocked", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let ((v 10))\n      (+ v (+ y 1)))))\n", "(defmacro let-plus (x body)\n  `(let ((tmp# ,x))\n     (+ tmp# ,body)))\n(def f (y)\n  (list\n    (let ((v 10))\n      (+ v (+ v 1)))\n    (let-plus 10 (+ y 1))))\n", allFold), xafStUnchanged("fold-t2-shadowed-macro-and-head-blocked", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (inc1 n)\n  (+ n 1))\n(def g (+ n)\n  (+ n 1))\n", allFold), xafStCmtOk("fold-t2-wrapper-comment-preserved", "(defmacro inc1 (x)\n  `(+ ,x 1))\n(def f (a b)\n  (list\n    (+ a ; keep-wrapper-cmt\n       1)\n    (+ (* a ; inside-arg\n          b)\n       1)))\n", allFold), xafStUnchanged("fold-t1-fail-closed-except-and-local-macros", "(import macros :except (when))\n(def f (x)\n  (if x 1 nil))\n", allFold), xafStCase("fold-t1-module-scoping", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (if x 1 nil)))\n(def top (x)\n  (if x 1 nil))\n", "(import macros)\n(module m1\n  (def f (x)\n    (if x 1 nil)))\n(module m2\n  (import macros :as mm)\n  (def g (x)\n    (mm/when x 1)))\n(def top (x)\n  (when x 1))\n", allFold), xafStUnchanged("fold-t1-invalid-binders-blocked", "(import macros)\n(def f (m k)\n  (list\n    (let (((v int) (get m k)))\n      (if v (+ v 1) 0))\n    (let ((__xa_v (get m k)))\n      (if __xa_v (+ __xa_v 1) 0))))\n", allFold), xafStCase("fold-t2-gs-bijection-and-literal-collision", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list\n    (let ((u 1) (v 2))\n      (+ u v))\n    (let ((y 10))\n      (+ y y))\n    (let ((v 10))\n      (+ v y))))\n", "(defmacro pair-add (x y)\n  `(let ((a# ,x) (b# ,y))\n     (+ a# b#)))\n(defmacro add-y (x)\n  `(let ((tmp# ,x))\n     (+ tmp# y)))\n(def f (y)\n  (list (pair-add 1 2)\n    (let ((y 10))\n      (+ y y))\n    (add-y 10)))\n", allFold), xafStUnchanged("fold-t2-invalid-templates-and-cmt-reorder-blocked", "(defmacro bad-rest (x &rest ys) `(+ ,x 1))\n(defmacro bad-spl (xs) `(list ,@xs))\n(defmacro bad-unused (x y) `(+ ,x 1))\n(defmacro bad-gs (x) `(+ free# ,x))\n(defmacro dup (x) `(+ ,x 1))\n(defmacro dup (x) `(+ ,x 2))\n(defmacro rev-sub (a b) `(- ,b ,a))\n(def f (x y)\n  (list (+ x 1) (+ x 2)\n    (- (+ x ; c1\n          1)\n       (+ y ; c2\n          2))))\n", allFold));
}

/** Count non-overlapping occurrences of a substring to verify folded macro call counts in tests. */
export function xafStCountSubstr(hay: unknown, needle: unknown, pos: unknown, acc: unknown): unknown {
  const hit = stringFind(hay, needle, pos);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xafStCountSubstr(hay, needle, al_wrap((hit + al_len(needle))), al_wrap((acc + 1n)));
  }
}

/** Self-test helper verifying macro discovery, expected match/arity stats, round-trip folding, and idempotency. */
/** @caps !io */
export function xafStDiscRoundtrip(name: unknown, src: unknown, dcfg: unknown, expMatches: unknown, expArity: unknown, reqSubstr: unknown): unknown {
  const [ok, out, top] = xafDiscoverSources([cons("test.aln", src)], dcfg);
  if ((ok === null)) {
    print(("[FAIL] " + name + ": discover error: " + out));
    return null;
  } else if ((top === null)) {
    print(("[FAIL] " + name + ": no candidates discovered\n" + out));
    return null;
  } else {
    const c0 = head(top);
    const gain = al_at(c0, 0n);
    const matches = al_at(c0, 1n);
    const arity = al_at(c0, 2n);
    const pfx = al_at(dcfg, 1n);
    const mcall = ("(" + pfx + "1 ");
    const combined = (out + "\n\n" + src);
    const allFold = (
      al_truthy(al_at(dcfg, 4n))
        ? [null, null, null, null, true, true]
        : [true, true, true, true, true, null]
    );
    if ((!(matches === expMatches))) {
      print(("[FAIL] " + name + ": expected matches=" + al_str(expMatches) + " got " + al_str(matches) + "\n" + out));
      return null;
    } else if ((!(arity === expArity))) {
      print(("[FAIL] " + name + ": expected arity=" + al_str(expArity) + " got " + al_str(arity) + "\n" + out));
      return null;
    } else if ((gain <= 0n)) {
      print(("[FAIL] " + name + ": expected gain>0 got " + al_str(gain)));
      return null;
    } else if (((al_len(reqSubstr) > 0n) && (stringFind(out, reqSubstr, 0n) < 0n))) {
      print(("[FAIL] " + name + ": missing '" + reqSubstr + "' in:\n" + out));
      return null;
    } else {
      const [fok, fchg, fout] = xafFormatSource(combined, allFold);
      if (((fok === null) || (fchg === null))) {
        print(("[FAIL] " + name + ": fold-macros failed or made no change\n" + out));
        return null;
      } else if ((!(xafStCountSubstr(fout, mcall, 0n, 0n) === expMatches))) {
        print(("[FAIL] " + name + ": expected " + al_str(expMatches) + " folded calls, got:\n" + fout));
        return null;
      } else if ((!(al_truthy(xafCheckCommentsPreserved(combined, fout))))) {
        print(("[FAIL] " + name + ": comment drift during fold"));
        return null;
      } else {
        const [fok2, fchg2, fout2] = xafFormatSource(fout, allFold);
        if (((fok2 === null) || (!(al_equal(fout2, fout))))) {
          print(("[FAIL] " + name + ": fold not idempotent"));
          return null;
        } else {
          print(("  [PASS] " + name));
          return true;
        }
      }
    }
  }
}

/** Self-test suite covering LGG discovery, purity-safe collapsing, scoped holes, tie-breaking, and guards. */
/** @caps (!io !fs !exec) */
export function xafRunDiscoverSelfTests(): unknown {
  const dcfg1 = [true, "auto-mac-", 10n, 1n, null];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const higher = [true, "auto-mac-", 1n, 1n, true];
  return xafAllPass(xafStDiscRoundtrip("discover-pure-pattern-and-fold", "(def f (a b c d)\n  ;; keep-fn-cmt\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n", dcfg1, 4n, 1n, "(defmacro auto-mac-1 (p0)"), xafStDiscRoundtrip("discover-auto-gensym-let-and-fold", "(def g (x y z w)\n  ;; keep-let-cmt\n  (list\n    (let ((a (f1 x))) (if (null a) 0 (+ a 1)))\n    (let ((b (f2 y))) (if (null b) 0 (+ b 1)))\n    (let ((c (f3 z))) (if (null c) 0 (+ c 1)))\n    (let ((d (f4 w))) (if (null d) 0 (+ d 1)))))\n", dcfg1, 4n, 1n, "v0#"), xafStDiscRoundtrip("discover-impure-no-merge", "(def h (x y z w)\n  (list\n    (if (eq (tick1 x) 0) (+ (tick1 x) 1) -1)\n    (if (eq (tick2 y) 0) (+ (tick2 y) 1) -1)\n    (if (eq (tick3 z) 0) (+ (tick3 z) 1) -1)\n    (if (eq (tick4 w) 0) (+ (tick4 w) 1) -1)))\n", dcfg1, 4n, 2n, "(defmacro auto-mac-1 (p0 p1)"), xafStDiscRoundtrip("discover-pure-repeated-param-merge", "(def p (x y z w)\n  (list\n    (if (eq (+ x 1) 0) (* (+ x 1) 2) -1)\n    (if (eq (- y 2) 0) (* (- y 2) 2) -1)\n    (if (eq (* z 3) 0) (* (* z 3) 2) -1)\n    (if (eq (fx+ w 4) 0) (* (fx+ w 4) 2) -1)))\n", dcfg1, 4n, 1n, "(defmacro auto-mac-1 (p0)"), xafStDiscRoundtrip("discover-scoped-let-hole", "(def demo ()\n  (list\n    (let ((a (list 1 2 3)))\n      (if (and (pairp a) (pairp (cdr a)))\n        (list 'ok (car a) (len a) (+ (len a) 1))\n        (list 'empty nil 0 0)))\n    (let ((b (list 4 5 6)))\n      (if (and (pairp b) (pairp (cdr b)))\n        (list 'ok (car b) (len b) (len (reverse b)))\n        (list 'empty nil 0 0)))\n    (let ((c (list 7 8 9)))\n      (if (and (pairp c) (pairp (cdr c)))\n        (list 'ok (car c) (len c) (* (len c) 2))\n        (list 'empty nil 0 0)))\n    (let ((d (list 10 11 12)))\n      (if (and (pairp d) (pairp (cdr d)))\n        (list 'ok (car d) (len d) (car (reverse d)))\n        (list 'empty nil 0 0)))))\n", higher, 4n, 5n, "(let ((,b0"), xafStDiscRoundtrip("discover-scoped-lambda-hole", "(def f ()\n  (list\n    (lambda (a) (if (and (pairp a) (pairp (cdr a))) (list 'ok (car a) (len a) (+ (len a) 1)) (list 'empty nil 0 0)))\n    (lambda (b) (if (and (pairp b) (pairp (cdr b))) (list 'ok (car b) (len b) (len (reverse b))) (list 'empty nil 0 0)))\n    (lambda (c) (if (and (pairp c) (pairp (cdr c))) (list 'ok (car c) (len c) (* (len c) 2)) (list 'empty nil 0 0)))\n    (lambda (d) (if (and (pairp d) (pairp (cdr d))) (list 'ok (car d) (len d) (car (reverse d))) (list 'empty nil 0 0)))))\n", higher, 4n, 2n, "(lambda (,b0)"), xafStDiscRoundtrip("discover-refine-outlier-bucket", "(def demo (x y z w)\n  (list\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr x))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr y))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (fx* (len (reverse (cdr z))) 4) 10) 20) 30) 41)\n    (mod (* (+ (fx+ (mod w 8) 10) 20) 30) 41)))\n", higher, 3n, 1n, "(mod (* (+ (fx+ (fx* (len (reverse (cdr ,p0)))"), xafStDiscRoundtrip("discover-fold-before-formatting", "(def demo (a b c d)\n  (list (if (pairp a) (if (pairp (cdr a)) (+ (len a) 1) 0) 0)\n        (if (pairp b) (if (pairp (cdr b)) (+ (len b) 1) 0) 0)\n        (if (pairp c) (if (pairp (cdr c)) (+ (len c) 1) 0) 0)\n        (if (pairp d) (if (pairp (cdr d)) (+ (len d) 1) 0) 0)))\n", higher, 4n, 1n, "(if (pairp ,p0)"), xafStDiscRoundtrip("discover-fold-excludes-shadowing", "(defvar z 2)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) z) (car (cons z a)))\n        (if (pairp b) (+ (len b) z) (car (cons z b)))\n        (if (pairp c) (+ (len c) z) (car (cons z c)))\n        (let ((z 9))\n          (if (pairp d) (+ (len d) z) (car (cons z d))))))\n", higher, 3n, 1n, "(+ (len ,p0) z)"), (() => {
    const src = "(import external)\n(def demo (a b c d)\n  (list (if (pairp a) (+ (len a) 2) (car (cons 3 a)))\n        (if (pairp b) (+ (len b) 2) (car (cons 3 b)))\n        (if (pairp c) (+ (len c) 2) (car (cons 3 c)))\n        (if (pairp d) (+ (len d) 2) (car (cons 3 d)))))\n";
    const macro = "(defmacro auto-mac-1 (p0) `(if (pairp ,p0) (+ (len ,p0) 2) (car (cons 3 ,p0))))\n";
    const [ok, out, top] = xafDiscoverSources([cons("test.aln", src)], higher);
    if ((al_truthy(ok) && (top === null))) {
      return xafStUnchanged("discover-blocks-opaque-import-collision", (macro + src), [null, null, null, null, true, true]);
    } else {
      print(("[FAIL] discover-blocks-opaque-import-collision:\n" + out));
      return null;
    }
  })(), (() => {
    const srcSkip = "(defmacro m (x) `(if (null ,x) 0 ,x))\n(def f ((a int) (b int)) -> int\n  (requires (if (null a) 0 a))\n  (ensures (if (null b) 0 b))\n  (list\n    '(if (null a) 0 a)\n    #((if (null a) 0 a) (if (null b) 0 b))\n    (if (null a) 0 a)\n    (if (null b) 0 b)\n    (if (null a) ; wrapper-cmt-1\n      0 a)\n    (if (null b) ; wrapper-cmt-2\n      0 b)))\n";
    const [ok, out, top] = xafDiscoverSources([cons("skip.aln", srcSkip)], dcfgLow);
    if ((al_truthy(ok) && (top === null))) {
      print("  [PASS] discover-skip-nonexpr-and-wrapper-cmt");
      return true;
    } else {
      print(("[FAIL] discover-skip-nonexpr-and-wrapper-cmt: expected 0 cands\n" + out));
      return null;
    }
  })(), (() => {
    const s1 = "(def f1 (a b)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (+ (* a 2) 3)\n    (+ (* b 2) 3)))\n";
    const s2 = "(def f2 (c d)\n  (list\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))\n    (+ (* c 2) 3)\n    (+ (* d 2) 3)))\n";
    const pairs = [cons("a.aln", s1), cons("b.aln", s2)];
    const dcfgC = [true, "my-mac-", 1n, 1n, null];
    const [ok1, out1, top1] = xafDiscoverSources(pairs, dcfgC);
    const [ok2, out2, top2] = xafDiscoverSources(pairs, dcfgC);
    if ((al_truthy(ok1) &&
      al_truthy(ok2) &&
      al_equal(out1, out2) &&
      (xafListLen(top1) === 1n) &&
      (stringFind(out1, "(defmacro my-mac-1 ", 0n) >= 0n) &&
      (stringFind(out1, "files=2", 0n) >= 0n))) {
      print("  [PASS] discover-deterministic-multifile-prefix-max");
      return true;
    } else {
      print(("[FAIL] discover-deterministic-multifile-prefix-max:\n" + out1));
      return null;
    }
  })(), (() => {
    const srcTie = "(def t1 (a b c d)\n  (list\n    (zb (+ a 1) 2) (zb (+ b 1) 2) (zb (+ c 1) 2) (zb (+ d 1) 2)\n    (za (+ a 1) 2) (za (+ b 1) 2) (za (+ c 1) 2) (za (+ d 1) 2)))\n";
    const [ok, out, top] = xafDiscoverSources([cons("tie.aln", srcTie)], dcfgLow);
    if ((al_truthy(ok) &&
      (xafListLen(top) === 2n) &&
      al_equal(al_at(head(top), 4n), "(za (+ ,p0 1) 2)") &&
      al_equal(al_at(head(tail(top)), 4n), "(zb (+ ,p0 1) 2)"))) {
      print("  [PASS] discover-tiebreak-lexicographic");
      return true;
    } else {
      print(("[FAIL] discover-tiebreak-lexicographic:\n" + out));
      return null;
    }
  })());
}

/** Regression suite locking in adversarial-audit fixes for module scoping, capture, gensym bijection, and `->>` safety. */
/** @caps (!io !fs !exec) */
export function xafRunAuditRegressionTests(): unknown {
  const allFold = [true, true, true, true, true, null];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  return xafAllPass(xafStUnchanged("audit-c1-mod-local-t2-blocked", "(def helper (x) (+ x 1000))\n(module m (export run)\n  (def helper (x) (+ x 1))\n  (defmacro inc-h (x) `(helper (+ ,x 2)))\n  (def run () (helper (+ 5 2))))\n", allFold), xafStUnchanged("audit-c1-imported-and-aliased-t2-blocked", "(module foo (export bar) (def bar (x) (+ x 10)))\n(import foo)\n(import foo :as f)\n(defmacro m1 (x) `(bar (+ ,x 1)))\n(defmacro m2 (x) `(f/bar (+ ,x 1)))\n(def main () (list (bar (+ 5 1)) (f/bar (+ 5 1))))\n", allFold), xafStCase("audit-c2-binder-shadows-import-blocked", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list\n    (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7)) (if bar (+ bar 1) nil))\n    (let ((bar 5)) (+ bar 1))))\n", "(import macros)\n(module foo (export bar) (def bar () 999))\n(import foo)\n(defmacro bind-bar (x b) `(let ((bar ,x)) ,b))\n(def main ()\n  (list (let ((when 7)) (if when (+ when 1) nil))\n    (let ((bar 7))\n      (when bar (+ bar 1)))\n    (let ((bar 5)) (+ bar 1))))\n", allFold), (() => {
    const sT2 = "(defmacro m (x) `(list ,x :k#))\n(def main () (list 1 :k#))\n";
    const sD = "(def f (a b c d)\n  (list\n    (list (+ a 2) ':tag# 0)\n    (list (+ b 2) ':tag# 0)\n    (list (+ c 2) ':tag# 0)\n    (list (+ d 2) ':tag# 0)))\n";
    const ok1 = xafStUnchanged("audit-c3-t2-trailing-hash-blocked", sT2, allFold);
    const [dok, dout, dtop] = xafDiscoverSources([cons("c3.aln", sD)], dcfgLow);
    if ((al_truthy(ok1) && al_truthy(dok) && (stringFind(dout, ":tag#", 0n) < 0n))) {
      print("  [PASS] audit-c3-discover-trailing-hash-blocked");
      return true;
    } else {
      print(("[FAIL] audit-c3-discover-trailing-hash-blocked:\n" + dout));
      return null;
    }
  })(), xafStCase("audit-h4-import-source-order", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (if x 1 nil) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (if x nil 42))\n", "(def f (x) (if x 1 nil))\n(import macros :only (when))\n(def g (x)\n  (list (when x 1) (if x nil 42)))\n(import macros :as m)\n(def h (x)\n  (m/unless x 42))\n", allFold), (() => {
    const sT2 = "(defmacro m (x) `(lambda (+) (list ,x ,x 0 0)))\n(def f (a) (lambda (+) (list (+ a) (+ a) 0 0)))\n";
    const sD = "(def f (a b c d)\n  (list\n    (lambda (+) (list (+ a) (+ a) 0 0))\n    (lambda (+) (list (+ b) (+ b) 0 0))\n    (lambda (+) (list (+ c) (+ c) 0 0))\n    (lambda (+) (list (+ d) (+ d) 0 0))))\n";
    const ok1 = xafStUnchanged("audit-h5-t2-nested-shadowed-purity", sT2, allFold);
    const [dok, dout, dtop] = xafDiscoverSources([cons("h5.aln", sD)], dcfgLow);
    if ((al_truthy(ok1) && al_truthy(dok) && (stringFind(dout, "(list ,p0 ,p0 0 0)", 0n) < 0n))) {
      print("  [PASS] audit-h5-discover-nested-shadowed-purity");
      return true;
    } else {
      print(("[FAIL] audit-h5-discover-nested-shadowed-purity:\n" + dout));
      return null;
    }
  })(), (() => {
    const sCol = "(def auto-mac-1 (x) (+ x 99))\n(def f (a b c d)\n  (list\n    (if (null a) 0 (+ (len a) 1))\n    (if (null b) 0 (+ (len b) 1))\n    (if (null c) 0 (+ (len c) 1))\n    (if (null d) 0 (+ (len d) 1))))\n";
    const [dok, dout, dtop] = xafDiscoverSources([cons("h6.aln", sCol)], [true, "auto-mac-", 10n, 1n, null]);
    if ((al_truthy(dok) &&
      (stringFind(dout, "(defmacro auto-mac-2 (p0)", 0n) >= 0n) &&
      (stringFind(dout, "(defmacro auto-mac-1 ", 0n) < 0n))) {
      print("  [PASS] audit-h6-discover-collision-free-name");
      return true;
    } else {
      print(("[FAIL] audit-h6-discover-collision-free-name:\n" + dout));
      return null;
    }
  })(), xafStUnchanged("audit-m7-parallel-dup-binder-blocked", "(defmacro m (x y) `(let ((a# ,x) (u ,y)) a#))\n(def f () (let ((u 10) (u 20)) u))\n", allFold), (() => {
    const [okb, vb] = xafDiscParseNonnegInt("999999999999999999999999999");
    if ((okb === null)) {
      print("  [PASS] audit-m8-bigint-cli-rejected");
      return true;
    } else {
      print("[FAIL] audit-m8-bigint-cli-rejected");
      return null;
    }
  })(), (() => {
    const sSt = "(import macros)\n(struct when x y)\n(def f (v) (if v 1 nil))\n";
    const sAn = "(def f (r0)\n  (list\n    (if (and (not (null r0)) (eq (car r0) 'a)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'b)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'c)) (cdr r0) nil)\n    (if (and (not (null r0)) (eq (car r0) 'd)) (cdr r0) nil)))\n";
    const ok1 = xafStUnchanged("audit-m9-untyped-struct-shadows-when", sSt, allFold);
    const [dok, dout, dtop] = xafDiscoverSources([cons("an.aln", sAn)], dcfgLow);
    if ((al_truthy(ok1) && al_truthy(dok) && (dtop === null))) {
      print("  [PASS] audit-non-anaphoric-r0-filtered");
      return true;
    } else {
      print(("[FAIL] audit-non-anaphoric-r0-filtered:\n" + dout));
      return null;
    }
  })(), xafStUnchanged("audit-r2-h1-anaphoric-mac-t1-blocked", "(import macros)\n(defmacro getv () `v)\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v (+ v 1) (getv))))\n", allFold), xafStUnchanged("audit-r2-h1-anaphoric-mac-t2-blocked", "(defmacro getv () `v)\n(defmacro or2 (e d) `(let ((r# ,e)) (if r# r# ,d)))\n(def k3 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", allFold), xafStUnchanged("audit-r2-h2-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f () (->> 10 (+ 5 1)))\n", allFold), (() => {
    const sJ = "(defmacro inc1 (a) `(+ ,a 1))\n(def f (x)\n  (let* ((a (g x))\n         (a (+ a 1)))\n    (h a)))\n";
    const [ok1, c1, o1] = xafFormatSource(sJ, allFold);
    const [ok2, c2, o2] = xafFormatSource(o1, allFold);
    if ((al_truthy(ok1) &&
      al_truthy(ok2) &&
      (c2 === null) &&
      ((stringFind(o1, "->>", 0n) < 0n) || (stringFind(o1, "(inc1", 0n) < 0n)))) {
      print("  [PASS] audit-r2-h2-thread-then-fold-idempotent");
      return true;
    } else {
      print(("[FAIL] audit-r2-h2-thread-then-fold-idempotent:\n" + o1 + "\n---\n" + o2));
      return null;
    }
  })(), xafStUnchanged("audit-r2-m3-internal-sym-arg-blocked", "(defmacro pair1 (a) `(cons ,a 1))\n(def f () (cons '__xa_mod_top 1))\n", allFold), xafStUnchanged("audit-r3-h4-template-user-mac-blocked", "(defmacro getv () `v)\n(defmacro or3 (e)\n  `(let ((r# ,e))\n     (if r# r# (list (getv) 0))))\n(def k2 (v c)\n  (let ((v (car c)))\n    (if v v (list (getv) 0))))\n", allFold), xafStUnchanged("audit-r3-m5-shadowed-thread-step-not-folded", "(defmacro inc1 (a) `(+ ,a 1))\n(def f (->> x) (->> x (+ 5 1)))\n", allFold), xafStUnchanged("audit-r3-l6-internal-sym-template-blocked", "(defmacro pair1 (a) `(cons ,a '__xa_mod_top))\n(def f () (cons 1 '__xa_mod_top))\n", allFold), (() => {
    const sUp = "(def f1 (a) (+ (+ a 10) (+ __XA_FOO 20)))\n(def f2 (b) (+ (+ b 10) (+ __XA_BAR 20)))\n(def f3 (c) (+ (+ c 10) (+ __XA_BAZ 20)))\n(def f4 (d) (+ (+ d 10) (+ __XA_QUX 20)))\n";
    const sBar = "(def f1 (a) (+ (+ a 10) (+ |\\_\\_xa_foo| 20)))\n(def f2 (b) (+ (+ b 10) (+ |\\_\\_xa_bar| 20)))\n(def f3 (c) (+ (+ c 10) (+ |\\_\\_xa_baz| 20)))\n(def f4 (d) (+ (+ d 10) (+ |\\_\\_xa_qux| 20)))\n";
    const [ok1, _o1, t1] = xafDiscoverSources([cons("up.aln", sUp)], dcfgLow);
    const [ok2, _o2, t2] = xafDiscoverSources([cons("bar.aln", sBar)], dcfgLow);
    if ((al_truthy(ok1) && al_truthy(ok2) && (t1 === null) && (t2 === null))) {
      print("  [PASS] audit-r4-h1-upper-bar-internal-sym-discover-blocked");
      return true;
    } else {
      print("[FAIL] audit-r4-h1-upper-bar-internal-sym-discover-blocked");
      return null;
    }
  })(), (() => {
    const allDef = [true, true, true, true, null, null];
    return xafAllPass(xafStUnchanged("audit-r4-4-cond-bar-t-let-blocked", "(def f (a b)\n  (let ((|t| nil))\n    (if a 1 (if b 2 3))))\n", allDef), xafStUnchanged("audit-r4-4-cond-bar-T-param-blocked", "(def f (|T| a b)\n  (if a 1 (if b 2 3)))\n", allDef), xafStUnchanged("audit-r4-4-cond-bar-t-test-blocked", "(def f (a b)\n  (if |t| 1 (if b 2 3)))\n", allDef), xafStUnchanged("audit-r4-4-fold-iflet-bar-t-blocked", "(import macros)\n(def f (x)\n  (let ((|t| x))\n    (if |t| (+ |t| 1) 99)))\n", allFold), xafStUnchanged("audit-r4-4-fold-iflet-bar-nil-empty-blocked", "(import macros)\n(def f (x)\n  (list\n    (let ((|nil| x)) (if |nil| (+ |nil| 1) 99))\n    (let ((|| x)) (if || (+ || 1) 99))))\n", allFold), xafStCase("audit-rev-h4-bar-pipe-bijective-let", "(def f (x)\n  (let ((|\\|12| x) (|12| 99))\n    (let ((z (+ |\\|12| |12|)))\n      z)))\n", "(def f (x)\n  (let* ((|\\|12| x)\n         (|12| 99)\n         (z (+ |\\|12| |12|)))\n    z))\n", allDef), xafStCase("audit-rev-h4-fold-bar-pipe-nil-valid-binder", "(import macros)\n(def f (x)\n  (let ((|\\|nil| x))\n    (if |\\|nil| (+ |\\|nil| 1) 99)))\n", "(import macros)\n(def f (x)\n  (if-let (|\\|nil| x)\n    (+ |\\|nil| 1)\n    99))\n", allFold), xafStUnchanged("audit-sol-4-par-let-inner-macro-not-letstar", "(defmacro get-x () `x)\n(def main ()\n  (let ((x 10))\n    (let ((x 20) (y (get-x)))\n      (list x y))))\n", allDef), xafStUnchanged("audit-sol-4-par-let-outer-macro-not-letstar", "(defmacro get-x () `x)\n(def main (x)\n  (let ((x 20) (y (get-x)))\n    (let ((z 30))\n      (list x y z))))\n", allDef));
  })());
}

/** Regression: the in-place writer must refuse hard-linked and read-only files and leave them untouched. */
/** @caps (!io !fs !exec) */
export function xafStAtomicGuards(): unknown {
  const d0 = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_st.XXXXXX\") && printf %s \"$d\""
    ],
    ""
  );
  const d = nth(1n, d0);
  const setup = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; cd \"$1\" && printf old > plain && printf old > hl && ln hl hl2 && printf old > ro && chmod 444 ro",
      "_",
      d
    ],
    ""
  );
  const rPlain = sysExec(["/bin/sh", "-c", xafAtomicScript(), "_", (d + "/plain")], "new");
  const rHl = sysExec(["/bin/sh", "-c", xafAtomicScript(), "_", (d + "/hl")], "new");
  const rRo = sysExec(["/bin/sh", "-c", xafAtomicScript(), "_", (d + "/ro")], "new");
  const chk = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; cd \"$1\" && [ \"$(cat plain)\" = new ] && [ \"$(cat hl)\" = old ] && [ \"$(cat hl2)\" = old ] && [ \"$(cat ro)\" = old ]",
      "_",
      d
    ],
    ""
  );
  const _rm = sysExec(
    ["/bin/sh", "-c", "PATH=/usr/bin:/bin; chmod -R -- u+w \"$1\"; rm -rf -- \"$1\"", "_", d],
    ""
  );
  const ok = (
    al_bool((nth(0n, setup) === 0n)) &&
    (
      al_bool((nth(0n, rPlain) === 0n)) &&
      (
        al_bool((nth(0n, rHl) === 1n)) &&
        (al_bool((nth(0n, rRo) === 1n)) && al_bool((nth(0n, chk) === 0n)))
      )
    )
  );
  if (al_truthy(ok)) {
    print("  [PASS] in-place writer refuses hard-linked and read-only files");
    return true;
  } else {
    print("[FAIL] in-place writer guards (hard link / read-only)");
    return null;
  }
}

/** Regression (Sol #1 + Rev-H1): CLI stdout preserves EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair, and separates multi-file stdout. */
/** @caps (!io !fs !exec !try) */
export function xafStShebangEofStdout(): unknown {
  const d0 = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/xaf_sb.XXXXXX\") && printf %s \"$d\""
    ],
    ""
  );
  const d = nth(1n, d0);
  const selfR = xaTry(
    (() => {
      return sysReadlink("/proc/self/exe");
    })
  );
  const selfExe = (
    (al_eq(al_at(selfR, 0n), sym("ok")) &&
      stringp(al_at(selfR, 1n)) &&
      (al_len(al_at(selfR, 1n)) > 0n))
      ? al_at(selfR, 1n)
      : head(sysArgv())
  );
  const fSb = (d + "/shebang.aln");
  const fOk = (d + "/ok.aln");
  const fOut = (d + "/out.bin");
  const fCmp = (d + "/cmp.bin");
  const uDir = (d + "/u");
  const _w1 = writeFile(fSb, "#!");
  const _w2 = writeFile(fOk, "(def f () 1)\n");
  const _mu = sysMkdir(uDir);
  const rPipe = sysExec([selfExe, fSb], "");
  const rFile = sysExec(["/bin/sh", "-c", "\"$1\" \"$2\" > \"$3\"", "_", selfExe, fSb, fOut], "");
  const fileBytes = ((nth(0n, rFile) === 0n) ? readFile(fOut) : "");
  const rCmp = sysExec(
    ["/bin/sh", "-c", "(\"$1\" \"$2\"; printf 'AFTER\\n') > \"$3\"", "_", selfExe, fSb, fCmp],
    ""
  );
  const cmpBytes = ((nth(0n, rCmp) === 0n) ? readFile(fCmp) : "");
  const rUnlk = sysExec(
    [
      "/bin/sh",
      "-c",
      "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
      "_",
      selfExe,
      fSb,
      uDir
    ],
    ""
  );
  const uEntries = sysReaddir(uDir);
  const rSock = sysExec(
    [
      "/bin/sh",
      "-c",
      "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
      "_",
      selfExe,
      fSb
    ],
    ""
  );
  const rMulti = sysExec([selfExe, fSb, fOk], "");
  const _rm = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; rm -rf -- \"$1\"", "_", d], "");
  const ok = (
    al_bool((nth(0n, d0) === 0n)) &&
    (
      al_bool((nth(0n, rPipe) === 0n)) &&
      (
        al_equal(nth(1n, rPipe), "#!") &&
        (
          al_bool((nth(0n, rFile) === 0n)) &&
          (
            al_equal(fileBytes, "#!") &&
            (
              al_bool((nth(0n, rCmp) === 0n)) &&
              (
                al_equal(cmpBytes, "#!AFTER\n") &&
                (
                  al_bool((nth(0n, rUnlk) === 0n)) &&
                  (
                    al_equal(nth(1n, rUnlk), "#!") &&
                    (
                      al_bool((uEntries === null)) &&
                      (
                        al_bool((nth(0n, rSock) === 0n)) &&
                        (al_bool((nth(0n, rMulti) === 0n)) && al_equal(nth(1n, rMulti), "#!\n(def f () 1)\n"))
                      )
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
  if (al_truthy(ok)) {
    print("  [PASS] cli-stdout-preserves-eof-only-shebang");
    return true;
  } else {
    print(("[FAIL] cli-stdout-preserves-eof-only-shebang (pipe=" + formatSexp(nth(1n, rPipe)) + " file=" + formatSexp(fileBytes) + " cmp=" + formatSexp(cmpBytes) + " unlk=" + formatSexp(nth(1n, rUnlk)) + " u-ent=" + formatSexp(uEntries) + " sock-rc=" + al_str(nth(0n, rSock)) + " multi=" + formatSexp(nth(1n, rMulti)) + ")"));
    return null;
  }
}

/** Self-test suite verifying Wave 2 Haskell-style typing parity: type aliases, explicit fn type params, and checked `(fn ...)` types. */
/** @caps (!io !fs !exec) */
export function xafRunWave2TypingSelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  return xafAllPass(xafStUnchanged("wave2-type-aliases-top-level", ";; Map variable names to integers.\n(type Env (map str i64))\n\n;; Parameterized table alias.\n(type (Table v) (map str v))\n", all), xafStUnchanged("wave2-type-aliases-skip-fold", "(defmacro mk-map (k v) `(map ,k ,v))\n(type Env (map str i64))\n(type (Table v) (map str v))\n(type Pred (fn (i64 str) bool))\n", allFold), (() => {
    const sDisc = "(type T1 (map str (list i64)))\n(type T2 (map str (list i64)))\n(type T3 (map str (list i64)))\n(type T4 (map str (list i64)))\n";
    const [ok, out, top] = xafDiscoverSources([cons("w2.aln", sDisc)], dcfgLow);
    if ((al_truthy(ok) && (top === null))) {
      print("  [PASS] wave2-type-aliases-skip-discover");
      return true;
    } else {
      print(("[FAIL] wave2-type-aliases-skip-discover:\n" + out));
      return null;
    }
  })(), xafStUnchanged("wave2-def-tparams-swap-unchanged", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n", all), xafStCase("wave2-def-tparams-swap-letstar", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n", ";; Swap pair components.\n(def (swap a b) ((p (pair a b))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n", all), xafStUnchanged("wave2-def-local-tparams-id-unchanged", "(def- (id a) ((x a)) -> a x)\n", all), xafStCase("wave2-def-local-tparams-thread", "(def- (pipe-id a) ((x a)) -> a\n  (let* ((y (f1 x))\n         (z (f2 y)))\n    (f3 z)))\n", "(def- (pipe-id a) ((x a)) -> a\n  (->> x\n    f1\n    f2\n    f3))\n", all), xafStCase("wave2-defun-and-defun-local-tparams", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let ((r x))\n    (let ((out r))\n      out)))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (if (null x)\n    (funcall f x)\n    (if (pairp x)\n      (funcall f x)\n      (funcall f x))))\n", "(defun (const-fn a b) ((x a) (y b)) -> a\n  (let* ((r x)\n         (out r))\n    out))\n\n(defun-local (apply-fn a b) ((f (fn (a) b)) (x a)) -> b !io\n  (cond\n    ((null x) (funcall f x))\n    ((pairp x) (funcall f x))\n    (t (funcall f x))))\n", all), xafStCase("wave2-checked-fn-types-all-positions", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let ((v (funcall f)))\n    (let ((w (+ v 1)))\n      w)))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0))))\n      (let ((ys (map-impl xs f)))\n        ys))))\n", "(type Thunk (fn () i64))\n(type Pred (fn (i64 str) bool))\n(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n\n(def run-thunk ((f (fn () i64))) -> i64\n  (let* ((v (funcall f))\n         (w (+ v 1)))\n    w))\n\n(def (make-mapper a b) ()\n  -> (fn ((list a)\n          (fn (a) b))\n       (list b))\n  (lambda ((xs (list a)) (f (fn (a) b)))\n    (let* (((p (fn (i64 str) bool)) (lambda ((n i64) (s str)) (> n 0)))\n           (ys (map-impl xs f)))\n      ys)))\n", all), xafStCase("wave2-module-types-and-generic-defs", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x))))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", "(module w2\n  (export Env Table swap)\n\n  ;; Environment alias.\n  (type Env (map str i64))\n\n  ;; Table alias.\n  (type (Table v) (map str v))\n\n  ;; Swap pair.\n  (def (swap a b) ((p (pair a b))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x)))\n\n  ;; Internal thunk helper.\n  (defun-local (call0 a) ((f (fn () i64)) (x a)) -> i64\n    (funcall f)))\n", all), xafStUnchanged("wave2-generic-def-shadows-tier1-macro", "(import macros)\n(def (when a) ((x a)) -> a x)\n(def f (c)\n  (if c 1 nil))\n", allFold), xafStCase("wave2-generic-def-registers-local-def", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (let* ((b (step acc))\n         (c (step b)))\n    (step c)))\n", "(import extmod)\n(def (step a) ((x a)) -> a x)\n(def f (acc)\n  (->> acc\n    step\n    step\n    step))\n", all), xafStUnchanged("wave2-ext-import-type-blocks-letstar", "(import ext)\n(def f (a)\n  (let ((x 1) (y (type a)))\n    (let ((z 3))\n      (list x y z))))\n", all), xafStUnchanged("wave2-ext-import-type-blocks-if-let", "(import macros)\n(import ext)\n(def f (m k)\n  (let ((v (get m k)))\n    (if v (+ v 1) (type))))\n", allFold), xafStCase("wave2-expr-type-call-formatted-and-folded", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type (let ((a x)) (let ((b (+ a 1))) b)))\n    (type (+ x 1))))\n", "(type Env (map str i64))\n(def type (x) (+ x 1))\n(defmacro inc-type (x) `(type (+ ,x 1)))\n(def f (x)\n  (list\n    (type\n      (let* ((a x)\n             (b (+ a 1)))\n        b))\n    (inc-type x)))\n", allFold), xafStDiscRoundtrip("wave2-expr-type-call-discovered", "(def type (x) (+ x 1))\n(def f (a b c d)\n  (list\n    (type (+ a 1))\n    (type (+ b 1))\n    (type (+ c 1))\n    (type (+ d 1))))\n", [true, "auto-mac-", 1n, 15n, null], 4n, 1n, "(defmacro auto-mac-1 (p0)"), xafStCase("wave2-multiline-generic-hdr-and-params", "(def (swap a\n           b) ((p (pair a b))\n               (q (pair b a))) -> (pair b a)\n  (let ((x (car p)))\n    (let ((y (cdr p)))\n      (cons y x))))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let ((x (car p)))\n      (let ((y (cdr p)))\n        (cons y x)))))\n", "(def (swap a\n           b)\n  ((p (pair a b))\n   (q (pair b a))) -> (pair b a)\n  (let* ((x (car p))\n         (y (cdr p)))\n    (cons y x)))\n\n(module m\n  (def (swap2 a\n              b)\n    ((p (pair a b))\n     (q (pair b a))) -> (pair b a)\n    (let* ((x (car p))\n           (y (cdr p)))\n      (cons y x))))\n", all));
}

/** Self-test suite covering N-08 (->> init peeling borrow/uniqueness order and type alias resolution) and N-09 (bar-quoted symbol vs literal distinction). */
/** @caps (!io !fs !exec) */
export function xafRunN08N09SelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  return xafAllPass(xafStCase("n08-no-peel-alias-borrow-order", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(type U (!vec i64))\n(def step1 ((n i64) (v U)) -> U (vec-set v 0 n))\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) (vec-set v 0 (+ (vec-ref v 0) n)))\n(def good-before-fmt ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xafStCase("n08-no-peel-untyped-mid-mentions-sym", "(def f (v)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(def f (v)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n", all), xafStCase("n08-no-peel-imported-alias-borrow-and-consume", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (let* ((a (step1 (vec-len v) v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n(def- f2 ((v U)) -> (vec i64)\n  (let* ((a (consume v))\n         (b (step2 10 a)))\n    (step3 20 b)))\n", "(import ext_types)\n(def step1 ((n i64) (v U)) -> U v)\n(def step2 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def step3 ((n i64) (v (vec i64))) -> (vec i64) v)\n(def- consume ((v U)) -> U v)\n(def f1 ((v U)) -> (vec i64)\n  (->> (step1 (vec-len v) v)\n    (step2 10)\n    (step3 20)))\n(def- f2 ((v U)) -> (vec i64)\n  (->> (consume v)\n    (step2 10)\n    (step3 20)))\n", all), xafStCase("n08-no-peel-transitive-and-param-uniq-aliases", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (let* ((a (consume1 v))\n         (b (g a)))\n    (h b)))\n(def- use-u ((v (U i64)))\n  (let* ((a (consume2 v))\n         (b (g a)))\n    (h b)))\n(def- use-let ()\n  (let* (((w B) (vec 1 2 3))\n         (a (consume1 w))\n         (b (g a)))\n    (h b)))\n", "(type A (!vec i64))\n(type B A)\n(type (U a) (!vec a))\n(def- consume1 ((v B)) -> B v)\n(def- consume2 ((v (U i64))) -> (U i64) v)\n(def- use-b ((v B))\n  (->> (consume1 v)\n    g\n    h))\n(def- use-u ((v (U i64)))\n  (->> (consume2 v)\n    g\n    h))\n(def- use-let ()\n  (let (((w B) (vec 1 2 3)))\n    (->> (consume1 w)\n      g\n      h)))\n", all), xafStCase("n08-no-peel-module-scoped-uniq-aliases", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (let* ((a (consume v))\n           (b (g a)))\n      (h b)))\n  (def- f2 ((p Priv))\n    (let* ((a (consume p))\n           (b (g a)))\n      (h b))))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (let* ((a (consume-top v))\n         (b (g a)))\n    (h b)))\n", "(module m\n  (export U)\n  (type Priv (!vec i64))\n  (type U Priv)\n  (def- consume ((v U)) -> U v)\n  (def- f1 ((v U))\n    (->> (consume v)\n      g\n      h))\n  (def- f2 ((p Priv))\n    (->> (consume p)\n      g\n      h)))\n(import m :as mm)\n(def- consume-top ((v mm/U)) -> mm/U v)\n(def- f3 ((v mm/U))\n  (->> (consume-top v)\n    g\n    h))\n", all), xafStCase("n08-cyclic-alias-safe-and-tparam-shadows-alias", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n(def (f-gen a) ((x a)) -> a\n  (let* ((p (g1 x))\n         (q (g2 p)))\n    (g3 q)))\n", "(type CycA CycB)\n(type CycB CycA)\n(type a (!vec i64))\n(def f-cyc ((x CycA))\n  (->> x\n    g1\n    g2\n    g3))\n(def (f-gen a) ((x a)) -> a\n  (->> x\n    g1\n    g2\n    g3))\n", all), xafStUnchanged("n09-no-fold-bar-quoted-str-sym-vs-str", "(def f ((c1 bool) (c2 bool))\n  (let ((|\"foo\"| 999))\n    (if c1\n      (if c2\n        42\n        |\"foo\"|)\n      \"foo\")))\n", all), xafStUnchanged("n09-no-fold-bar-num-sym-vs-num", "(def f ((c1 bool) (c2 bool))\n  (let ((|123| 999))\n    (if c1\n      (if c2\n        42\n        |123|)\n      123)))\n", all), xafStUnchanged("n09-no-fold-quoted-bar-str-and-bar-nil", "(def f (c1 c2)\n  (list\n    (if c1 (if c2 42 '|\"foo\"|) '\"foo\")\n    (if c1 (if c2 42 '|123|) '123)\n    (if c1 (if c2 42 |nil|) nil)))\n", all), xafStUnchanged("n09-no-fold-t2-macro-bar-str-vs-str", "(defmacro dup (x) `(list ,x ,x))\n(def f ()\n  (let ((|\"foo\"| 999))\n    (list \"foo\" |\"foo\"|)))\n", allFold), xafStCase("n09-fold-same-str-and-same-bar-sym-literals", "(def f (c1 c2)\n  (list\n    (if c1\n      (if c2\n        42\n        \"foo\")\n      \"foo\")\n    (if c1\n      (if c2\n        42\n        '|x|)\n      'x)\n    (if c1\n      (if c2\n        42\n        |t|)\n      t)))\n", "(def f (c1 c2)\n  (list\n    (if (and c1 c2)\n      42\n      \"foo\")\n    (if (and c1 c2)\n      42\n      'x)\n    (if (and c1 c2)\n      42\n      t)))\n", all), (
    al_truthy(xafStUnchanged("n09-nonliteral-bar-x-if-unchanged", "(def f (c1 c2 x)\n  (if c1\n    (if c2\n      42\n      |x|)\n    x))\n", all))
      ? (() => {
        const [ok, its, _tr] = xafParseCst("\"foo\" |\"foo\"| |\"FOO\"| 123 |123| nil |nil| x |x|");
        const a0 = xafItemNode(nth(0n, its));
        const a1 = xafItemNode(nth(1n, its));
        const a2 = xafItemNode(nth(2n, its));
        const a3 = xafItemNode(nth(3n, its));
        const a4 = xafItemNode(nth(4n, its));
        const a5 = xafItemNode(nth(5n, its));
        const a6 = xafItemNode(nth(6n, its));
        const a7 = xafItemNode(nth(7n, its));
        const a8 = xafItemNode(nth(8n, its));
        const chk = (
          al_truthy(ok)
            ? (
              (!(al_truthy(xafNodeStructEq(a0, a1))))
                ? (
                  al_truthy(xafNodeStructEq(a1, a2))
                    ? (
                      (!(al_truthy(xafNodeStructEq(a3, a4))))
                        ? ((!(al_truthy(xafNodeStructEq(a5, a6)))) ? xafNodeStructEq(a7, a8) : null)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        print(((al_truthy(chk) ? "  [PASS] " : "[FAIL] ") + "n09-struct-eq-atom-kinds"));
        return chk;
      })()
      : null
  ));
}

/**
 * Self-test suite covering Wave-T7 typing & effect enhancements: typed `lambda` with `-> RetType`,
 * typed `bind`/`mv-let`, effect-polymorphic `(def (f a !e) ... !e)`, `(? T)`, `(tuple ...)`, `(future T)`,
 * `(values ...)`, and 3-arg `(fn ... eff)` across flattening, folding, and macro discovery.
 */
/** @caps (!io !fs !exec) */
export function xafRunWaveT7SelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  return xafAllPass(xafStUnchanged("t7-typed-lambda-unchanged", "(def make-fn () -> (fn (i64 any) (? i64))\n  (lambda ((x i64) y) -> (? i64)\n    (if (null y) nil (+ x y))))\n", all), xafStCase("t7-typed-lambda-letstar-and-header", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let ((a (+ x 1)))\n      (let ((b (* a 2)))\n        #(b \"ok\")))))\n", "(def mk ()\n  (lambda ((x i64) y) -> (tuple i64 str)\n    (let* ((a (+ x 1))\n           (b (* a 2)))\n      #(b \"ok\"))))\n", all), xafStCase("t7-typed-lambda-shadowing-safe", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (lambda ((t i64) (x str)) -> i64\n      (if a 1 (if b 2 t)))\n    (lambda ((x t)) -> i64\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xafStCase("t7-typed-bind-and-mvlet-flatten", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let ((x (+ c 1)))\n        (let ((y (+ x d)))\n          y)))))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"hi\")\n    (mv-let ((c (? i64)) d) (values a (len b))\n      (let* ((x (+ c 1))\n             (y (+ x d)))\n        y))))\n", all), xafStCase("t7-typed-bind-shadowing-safe", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (if a 1 (if b 2 3)))))\n", "(def f (a b)\n  (list\n    (bind ((t i64) (x str)) (values 1 \"a\")\n      (if a 1 (if b 2 t)))\n    (bind ((x t) (y i64)) (values 1 2)\n      (cond\n        (a 1)\n        (b 2)\n        (t 3)))))\n", all), xafStCase("t7-effect-poly-def-and-3arg-fn", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let ((x o))\n    (let ((y x))\n      (match y\n        (None None)\n        ((Some v) (Some (funcall f v)))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n  (let* ((x o)\n         (y x))\n    (match y\n      (None None)\n      ((Some v) (Some (funcall f v))))))\n\n(def (with-io a !e) ((f (fn (a) a (!io !e))) (g (fn () i64 ())) (x a)) -> a (!io !e)\n  (funcall f x))\n", all), xafStUnchanged("t7-new-types-no-false-fold", "(defmacro mk-tup (a b) `(tuple ,a ,b))\n(type MaybeInt (? i64))\n(type Triple (tuple i64 str bool))\n(type IntFut (future i64))\n(type AnyFut future)\n(type Cb (fn (i64) str !io))\n(type PureCb (fn () i64 ()))\n(type Ret (values i64 str))\n(def f ((x (? i64))) -> (tuple i64 str)\n  (funcall (lambda ((a (? i64))) -> (tuple i64 str) #(1 \"ok\")) x))\n", allFold), (() => {
    const sDisc = ("(def f ()\n" + "  (list\n" + "    (lambda ((a i64)) -> (tuple i64 str) #(a \"a\"))\n" + "    (lambda ((b str)) -> (tuple i64 str) #(1 b))\n" + "    (lambda ((c i64) (d str)) -> (tuple i64 str) #(c d))\n" + "    (lambda () -> (tuple i64 str) #(0 \"\"))))\n");
    const [ok, out, top] = xafDiscoverSources([cons("t7.aln", sDisc)], dcfgLow);
    if ((al_truthy(ok) && (top === null))) {
      print("  [PASS] t7-typed-lambda-skip-discover");
      return true;
    } else {
      print(("[FAIL] t7-typed-lambda-skip-discover:\n" + out));
      return null;
    }
  })(), xafStCase("t7-ext-import-new-types-thread", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (let* ((a (step1 x))\n         (b (step2 a)))\n    (step3 b)))\n", "(import ext)\n(def step1 ((x (? i64))) -> (? i64) x)\n(def step2 ((x (? i64))) -> (? i64) x)\n(def step3 ((x (? i64))) -> (? i64) x)\n(def f ((x (? i64)) (y (tuple i64 str)) (z (future i64))) -> (? i64)\n  (->> x\n    step1\n    step2\n    step3))\n", all), xafStCase("t7-typed-lambda-and-bind-thread", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (let* ((p (g1 x))\n               (q (g2 p)))\n          (g3 q)))\n      a\n      b)))\n", "(def f ((n i64)) -> i64\n  (bind ((a i64) (b str)) (values n \"ok\")\n    (funcall\n      (lambda ((x i64) y) -> i64\n        (->> x\n          g1\n          g2\n          g3))\n      a\n      b)))\n", all), xafStUnchanged("t7-t2-reject-unquote-in-lambda-ret-type", "(defmacro m-splice (k) `(lambda (x) -> (tuple ,@k) (+ x ,k)))\n(def f () (lambda (x) -> (tuple ,@k) (+ x 10)))\n", allFold), xafStUnchanged("w8-fmt1-lambda-ret-mod-local-struct-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> Box (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p Box) (q Box)) -> Box\n    (funcall (lambda (x) -> Box (if (> x 0) p q)) 1)))\n", allFold), xafStUnchanged("w8-fmt1-lambda-ret-compound-mod-local-no-fold", "(module m\n  (export run)\n  (struct Box (v str))\n  (defmacro mk (a b)\n    `(lambda (x#) -> (? (list Box)) (if (> x# 0) ,a ,b)))\n  (def (run Box) ((p (? (list Box))) (q (? (list Box)))) -> (? (list Box))\n    (funcall (lambda (x) -> (? (list Box)) (if (> x 0) p q)) 1)))\n", allFold), xafStUnchanged("w8-fmt2-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type MyTy str)\n  (defmacro mk (b)\n    `(lambda ((x MyTy)) (if (null x) ,b x)))\n  (def (run MyTy) ((p MyTy) (q MyTy)) -> MyTy\n    (funcall (lambda ((x MyTy)) (if (null x) q x)) p)))\n", allFold), xafStUnchanged("w8-fmt2-generic-type-alias-mod-local-no-fold", "(module m\n  (export run)\n  (type (MyBox a) (list a))\n  (defmacro mk (b)\n    `(lambda ((x (MyBox i64))) (if (null x) ,b x)))\n  (def (run MyBox) ((p (MyBox i64)) (q (MyBox i64))) -> (MyBox i64)\n    (funcall (lambda ((x (MyBox i64))) (if (null x) q x)) p)))\n", allFold), xafStUnchanged("ffi-extern-c-export-c-cap-preserve", "(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n(def my-norm ((x f64) (y f64)) -> f64 !ffi\n  (c-hypot x y))\n(def pure-add ((a i64) (b i64)) -> i64\n  (+ a b))\n(export-c \"exact_add\" pure-add ((a i64) (b i64)) -> i64)\n", allFold), xafStUnchanged("ffi-v2-c-fn-ffi-callback-preserve", "(extern-c c-apply \"c_apply\" ((f (c-fn ((a i64) (b i64)) -> i64)) (x i64)) -> i64)\n(def add2 ((a i64) (b i64)) -> i64\n  (+ a b))\n(def run ((x i64)) -> i64 !ffi\n  (let* ((cb (ffi-callback add2 ((a i64) (b i64)) -> i64))\n         (r (c-apply cb x)))\n    (c-apply (ffi-callback add2 ((a i64) (b i64)) -> i64) r)))\n", allFold));
}

/** Pad a fixture by joining identical lines without hand-unrolling the concatenation. */
// local
function xafStRepeat(n: bigint, line: string, acc: XafStrList): string {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return xafStRepeat(al_wrap((n - 1n)), line, cons(line, acc));
  }
}

/** Keep byte-exact fixture prefixes shared without using the formatter to build expected output. */
// local
/** @caps !io */
function xafStCaseWithPrefix(name: string, prefix: string, src: string, expected: string, flags: readonly unknown[]): boolean {
  return xafStCase(name, (prefix + src), (prefix + expected), flags);
}

/** Both discovery modes must leave repeated type syntax out of their candidate sets. */
// local
/** @caps !io */
function xafStNoTypeCandidates(name: string, path: string, src: string, low: readonly unknown[], ho: readonly unknown[]): boolean {
  const inputs = [cons(path, src)];
  const [ok1, out1, top1] = xafDiscoverSources(inputs, low);
  const [ok2, out2, top2] = xafDiscoverSources(inputs, ho);
  if ((al_truthy(ok1) && (top1 === null) && al_truthy(ok2) && (top2 === null))) {
    print(("  [PASS] " + name));
    return true;
  } else {
    print(("[FAIL] " + name + ":\n" + out1 + "\n" + out2));
    return null;
  }
}

/**
 * Render a controlled three-step pipeline fixture independent of the formatter under test.
 * Rows are (header input first-binding second-binding keep-first); `keep-first` is true for unpeeled inputs.
 */
// macro
export function xafStThreadTyping(name: unknown, flags: unknown, prelude: unknown, ...defs: readonly unknown[]): unknown {
  const steps = "(def step1 (x) x)\n(def step2 (x) x)\n(def step3 (x) x)\n";
  const build = ((self, rows, src, expected) => {
    if ((rows === null)) {
      return [src, expected];
    } else {
      const row = head(rows);
      const header = head(row);
      const input = head(tail(row));
      const binders = tail(tail(row));
      const b1 = head(binders);
      const b2 = head(tail(binders));
      const keepFirst = head(tail(tail(binders)));
      const before = (header + "\n  (let* ((" + b1 + " (step1 " + input + ")) (" + b2 + " (step2 " + b1 + "))) (step3 " + b2 + ")))\n");
      const after = (header + "\n  (->> " + (al_truthy(keepFirst) ? ("(step1 " + input + ")") : (input + "\n    step1")) + "\n    step2\n    step3))\n");
      return self(self, tail(rows), (src + before), (expected + after));
    }
  });
  const parts = build(build, defs, "", "");
  return [sym("xaf-st-case-with-prefix"), name, [sym("cat"), prelude, steps], head(parts), head(tail(parts)), flags];
}

/**
 * Self-test suite covering Wave-T9A typing features: closed unions `(or ...)`, typed actors `(pid M)`,
 * and typed `&rest` parameters across idempotent formatting, folding, discovery, and Tier-2 safety.
 */
/** @caps (!io !fs !exec) */
export function xafRunWaveT9aSelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const foldDisc = [null, null, null, null, true, true];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const dcfgHo = [true, "auto-mac-", 1n, 15n, true];
  return xafAllPass(xafStCmtOk("t9a-idempotent-unions-pids-rest", (";; Leading doc for union type\n" + "(type IntOrStr (or i64 str))\n" + "(type NestedUnion (or i64 ; int arm\n" + "                      (or str bool) ; nested arm\n" + "                      (pid (or i64 str))))\n" + "(type ComplexU (list (map str (? (fn ((pid (or i64 str))) (or bool str))))))\n" + "(def tell ((p (pid i64)) (n i64)) -> bool !actors\n" + "  (pidp p))\n" + "(def sum-all\n" + "  ((a i64) ; first param\n" + "   ;; rest marker\n" + "   &rest ; eol on rest\n" + "   (xs (list (or i64 (or str bool))))) ; eol on rest param\n" + "  ;; lead before arrow\n" + "  -> (or i64\n" + "         (or str (pid (or i64 bool))))\n" + "  (let ((x a))\n" + "    (let ((y (len xs)))\n" + "      (or x (or y 0)))))\n" + "(def- priv-rest ((x (or i64 str)) &rest (xs (list (pid (or i64 str))))) -> (pid (or i64 str))\n" + "  (car xs))\n" + "(defun old-rest ((a i64) &rest (xs (list i64))) -> i64\n" + "  (let ((s a)) (let ((n (len xs))) (+ s n))))\n" + "(defun-local old-local ((p (pid (or i64 str))) &rest (rs (list (or i64 str)))) -> (or i64 str)\n" + "  (funcall (lambda ((k (or i64 (or str bool))) &rest (ys (list i64))) -> (or i64 str)\n" + "             (or k (or (car ys) 0)))\n" + "    (car rs)))\n" + "(defmacro with-rest (a &rest body)\n" + "  `(let ((x# ,a)) ,@body))\n"), all), xafStCase("t9a-or-type-preserved-vs-value-flattened", ("(type NestedU (or i64 (or str bool)))\n" + "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "(data Msg (Ping (v (or i64 (or str bool)))))\n" + "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) (or x (or 1 2))))\n" + "    (par-let (((z (or i64 (or str bool))) (or y (or 3 4))))\n" + "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool))))) (values z (self))\n" + "        (funcall\n" + "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "            (or k (or w (car rs))))\n" + "          w)))))\n"), ("(type NestedU (or i64 (or str bool)))\n" + "(struct Box (v (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "(data Msg (Ping (v (or i64 (or str bool)))))\n" + "(def f ((x (or i64 (or str bool))) &rest (xs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) (or x 1 2)))\n" + "    (par-let (((z (or i64 (or str bool))) (or y 3 4)))\n" + "      (bind ((w (or i64 (or str bool))) (p (pid (or i64 (or str bool)))))\n" + "        (values z (self))\n" + "        (funcall\n" + "          (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 (or str bool))))) -> (or i64 (or str bool))\n" + "            (or k w (car rs)))\n" + "          w)))))\n"), all), xafStCaseWithPrefix("t9a-no-false-fold-macros", ("(defmacro wrap-or (x) `(or ,x str bool))\n" + "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" + "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" + "(type U1 (or i64 str bool))\n" + "(type P1 (pid (or i64 str)))\n" + "(type L1 (list (or i64 str)))\n" + "(def f ((x (or i64 str bool)) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 str bool)\n" + "  (let (((y (or i64 str bool)) x))\n" + "    (bind ((z (or i64 str bool)) (q (pid (or i64 str)))) (values y p)\n" + "      (funcall\n" + "        (lambda ((k (or i64 str bool)) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n"), "          (or k str bool))\n        z))))\n", "          (wrap-or k))\n        z))))\n", allFold), xafStUnchanged("t9a-no-false-fold-discovered", ("(defmacro wrap-or (x) `(or ,x (or str bool)))\n" + "(defmacro wrap-pid (m) `(pid (or ,m str)))\n" + "(defmacro wrap-list (ty) `(list (or ,ty str)))\n" + "(type U1 (or i64 (or str bool)))\n" + "(type P1 (pid (or i64 str)))\n" + "(def f ((x (or i64 (or str bool))) (p (pid (or i64 str))) &rest (xs (list (or i64 str)))) -> (or i64 (or str bool))\n" + "  (let (((y (or i64 (or str bool))) x))\n" + "    (bind ((z (or i64 (or str bool))) (q (pid (or i64 str)))) (values y p)\n" + "      (funcall\n" + "        (lambda ((k (or i64 (or str bool))) &rest (rs (list (or i64 str)))) -> (pid (or i64 str))\n" + "          q)\n" + "        z))))\n"), foldDisc), (() => {
    const sDisc = ("(type U1 (or i64 (or str (pid (or bool i64)))))\n" + "(type U2 (or i64 (or str (pid (or bool i64)))))\n" + "(type U3 (or i64 (or str (pid (or bool i64)))))\n" + "(type U4 (or i64 (or str (pid (or bool i64)))))\n" + "(def f1 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f2 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f3 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def f4 ((x (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) x)\n" + "(def g (p)\n" + "  (list\n" + "    (lambda ((a (or i64 (or str (pid bool)))) &rest (xs (list (or i64 str)))) -> (or i64 (pid str)) a)\n" + "    (lambda ((b (or i64 (or str (pid bool)))) &rest (ys (list (or i64 str)))) -> (or i64 (pid str)) b)\n" + "    (lambda ((c (or i64 (or str (pid bool)))) &rest (zs (list (or i64 str)))) -> (or i64 (pid str)) c)\n" + "    (lambda ((d (or i64 (or str (pid bool)))) &rest (ws (list (or i64 str)))) -> (or i64 (pid str)) d)\n" + "    (let (((a (or i64 (or str (pid bool)))) 1)) a)\n" + "    (let (((b (or i64 (or str (pid bool)))) 2)) b)\n" + "    (let (((c (or i64 (or str (pid bool)))) 3)) c)\n" + "    (let (((d (or i64 (or str (pid bool)))) 4)) d)\n" + "    (par-let (((x (or i64 str)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 bool)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 f64)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (par-let (((x (or i64 sym)) 1) ((y (pid i64)) 2)) (+ x 10))\n" + "    (bind ((a (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 1 p) a)\n" + "    (bind ((b (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 2 p) b)\n" + "    (bind ((c (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 3 p) c)\n" + "    (bind ((d (or i64 (or str (pid bool)))) (q (pid (or i64 str)))) (values 4 p) d)))\n");
    return xafStNoTypeCandidates("t9a-no-false-discover-macros-and-ho", "t9a.aln", sDisc, dcfgLow, dcfgHo);
  })(), xafStUnchanged("t9a-t2-reject-unquoted-and-modlocal-types", ("(module m\n" + "  (export run)\n" + "  (type MyTy str)\n" + "  (defmacro m-unq-param (ty v) `(lambda ((x (or i64 ,ty))) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-unq-let (ty v) `(let (((x (or i64 ,ty)) ,v)) (+ (+ x 1) 2)))\n" + "  (defmacro m-unq-rest (ty v) `(lambda ((a i64) &rest (xs (list ,ty))) (+ (+ a (len xs)) (+ ,v 2))))\n" + "  (defmacro m-unq-ret-or (ty v) `(lambda (x) -> (or i64 ,ty) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-unq-ret-pid (ty v) `(lambda (x) -> (pid ,ty) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-mod-or (v) `(lambda ((x (or MyTy i64))) (+ (+ x 1) (+ ,v 2))))\n" + "  (defmacro m-mod-pid (v) `(lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-rest (v) `(lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ ,v 2))))\n" + "  (def (run MyTy) ((p MyTy)) -> i64\n" + "    (list\n" + "      (lambda ((x (or i64 MyTy))) (+ (+ x 1) (+ 9 2)))\n" + "      (let (((x (or i64 MyTy)) 10)) (+ (+ x 1) 2))\n" + "      (lambda ((a i64) &rest (xs (list MyTy))) (+ (+ a (len xs)) (+ 9 2)))\n" + "      (lambda (x) -> (or i64 MyTy) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda (x) -> (pid MyTy) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda ((x (or MyTy i64))) (+ (+ x 1) (+ 9 2)))\n" + "      (lambda ((p (pid MyTy))) (+ (+ (pidp p) 1) (+ 9 2))))))\n"), allFold), xafStUnchanged("t9a-t2-reject-invalid-rest-positions", ("(defmacro m-bind-rest (v) `(bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro m-bad-rest-pos (v) `(lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro m-dangling-rest (v) `(lambda ((a i64) &rest) (+ (+ a 1) (+ ,v 2))))\n" + "(defmacro m-unq-match-rest (r v) `(lambda ((a i64) ,r) (+ (+ a 1) (+ ,v 2))))\n" + "(def f ()\n" + "  (list\n" + "    (bind ((a i64) &rest (xs (list i64))) (values 1 2) (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda (&rest (xs (list i64)) (a i64)) (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 9 2)))\n" + "    (lambda ((a i64) &rest) (+ (+ a 1) (+ 8 2)))))\n"), allFold), xafStCase("t9a-t2-allow-valid-static-union-pid-rest", ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" + "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(def f (or pid q)\n" + "  (list\n" + "    (lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ 9 2)))\n" + "    (lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p q))\n" + "    (lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ 9 2)))))\n"), ("(defmacro mk-or (v) `(lambda ((x (or i64 str))) -> (or i64 str) (+ (+ x 1) (+ ,v 2))))\n" + "(defmacro mk-pid (v) `(lambda ((p (pid i64))) -> (pid i64) (if (pidp p) p ,v)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list i64))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(def f (or pid q)\n" + "  (list (mk-or 9) (mk-pid q) (mk-rest 9)))\n"), allFold), xafStThreadTyping("t9a-ext-import-union-pid-rest-thread", all, "(import ext)\n(type (OrStr a) (or a str))\n", ("(def f-or ((x (or i64 str))) -> (or i64 str)")("x", "a", "b", null), ("(def f-or-ext ((x (or ExtU str))) -> (or ExtU str)")("x", "a", "b", true), ("(def f-or-alias-ext ((x (OrStr ExtU))) -> (OrStr ExtU)")("x", "a", "b", true), ("(def f-or-uniq ((x (or (!vec i64) str))) -> (or (!vec i64) str)")("x", "a", "b", true), ("(def f-pid ((p (pid i64))) -> (pid i64)")("p", "a", "b", null), ("(def f-rest ((a i64) &rest (xs (list i64))) -> (list i64)")("xs", "p", "q", null)), xafStUnchanged("t9a-typed-rest-shadowing-safe", ("(def f-t ((a i64) &rest (t (list i64))) -> i64\n" + "  (if (= a 1) 10 (if (= a 2) 20 (len t))))\n" + "(def f-or ((a i64) &rest (or (list i64))) -> i64\n" + "  (or a (or 1 2)))\n" + "(def f-lam (a b)\n" + "  (lambda ((x i64) &rest (t (list i64))) -> i64\n" + "    (if a 1 (if b 2 (len t)))))\n"), all));
}

/**
 * Self-test suite covering Wave-T9B typing features: effect-parameterized `struct`/`data`/`type`
 * headers and their `!io` applications, plus length-indexed vectors `(vec T N)` and
 * `(f64-vec N)`..`(u8-vec N)`, across idempotent formatting, folding, discovery, and Tier-2 safety.
 */
/** @caps (!io !fs !exec) */
export function xafRunWaveT9bSelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const foldDisc = [null, null, null, null, true, true];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const dcfgHo = [true, "auto-mac-", 1n, 15n, true];
  return xafAllPass(xafStCmtOk("t9b-idempotent-effect-params-sized-vecs", (";; Effect-parameterized router and its length-indexed buffers.\n" + "(struct (Router !e) (id i64)) ; eol on struct\n" + "(struct (Route v w !e) ; eol on generic header\n" + "  (k v)\n" + "  (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(type RouterIo (Router !io))\n" + "(type Cells (f64-vec 4)) ; four doubles\n" + ";; grid of pairs\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(struct Board\n" + "  ;; lead on field\n" + "  (cells (f64-vec 4))\n" + "  (tags (vec str 3))) ; eol on last field\n" + "(def t9b-sum\n" + "  ((b Board) ; the board\n" + "   (r (Router !io))\n" + "   &rest ; eol on rest\n" + "   (cs (list (f64-vec 4)))) ; eol on rest param\n" + "  ;; lead before arrow\n" + "  -> (vec str 3)\n" + "  (let (((xs (vec str 3)) (Board-tags b)))\n" + "    xs))\n" + "(defmacro with-cells (b &rest body)\n" + "  `(let (((cs (f64-vec 4)) (Board-cells ,b))) ,@body))\n"), all), xafStCase("t9b-sized-vec-types-preserved-vs-values-flattened", ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" + "  (let (((cs (f64-vec 4)) (Board-cells b)))\n" + "    (let (((n (i64-vec 5)) (make-counts cs)))\n" + "      (or (len n) (or (len g) 0)))))\n"), ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def f ((b Board) (r (Router !io)) (g (vec (vec i64 2) 3))) -> i64\n" + "  (let* (((cs (f64-vec 4)) (Board-cells b))\n" + "         ((n (i64-vec 5)) (make-counts cs)))\n" + "    (or (len n) (len g) 0)))\n"), all), xafStCase("t9b-no-false-fold-macros", ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" + "      (funcall\n" + "        (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" + "        b))))\n"), ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro mk-sized (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (bind ((b (f64-vec 4)) (q (vec str 3))) (values a ts)\n" + "      (funcall (mk-sized 9) b))))\n"), allFold), xafStUnchanged("t9b-no-false-fold-discovered", ("(defmacro wrap-cells (x) `(vec ,x 3))\n" + "(defmacro wrap-f64 (n) `(f64-vec ,n))\n" + "(defmacro wrap-eff (e) `(Router ,e))\n" + "(struct (Router !e) (id i64))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(def f ((cs (f64-vec 4)) (ts (vec str 3)) (r (Router !io))) -> i64\n" + "  (let (((a (f64-vec 4)) cs))\n" + "    (+ (len a) (len ts))))\n"), foldDisc), (() => {
    const sDisc = ("(struct (Router !e) (id i64))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(type U1 (vec (f64-vec 4) 3))\n" + "(type U2 (vec (f64-vec 4) 3))\n" + "(type U3 (vec (f64-vec 4) 3))\n" + "(type U4 (vec (f64-vec 4) 3))\n" + "(def f1 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f2 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f3 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def f4 ((x (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at x 0))\n" + "(def g (p)\n" + "  (list\n" + "    (lambda ((a (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at a 0))\n" + "    (lambda ((b (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at b 0))\n" + "    (lambda ((c (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at c 0))\n" + "    (lambda ((d (vec (f64-vec 4) 3)) (r (Router !io))) -> (f64-vec 4) (at d 0))))\n");
    return xafStNoTypeCandidates("t9b-no-false-discover-macros-and-ho", "t9b.aln", sDisc, dcfgLow, dcfgHo);
  })(), xafStCaseWithPrefix("t9b-t2-allow-valid-static-sized-vec-effect-arg", ("(struct (Router !e) (id i64))\n" + "(struct Board (cells (f64-vec 4)))\n" + "(defmacro mk-cells (v) `(lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ ,v 2))))\n" + "(defmacro mk-tags (v) `(lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts ,v)))\n" + "(defmacro mk-grid (v) `(lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ ,v 2))))\n" + "(defmacro mk-let (v) `(let (((cs (f64-vec 4)) (Board-cells ,v))) (len cs)))\n" + "(defmacro mk-rest (v) `(lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ ,v 2))))\n" + "(defmacro mk-eff (v) `(lambda ((r (Router !io))) -> (Router !io) (if ,v r r)))\n" + "(defmacro mk-evar (v) `(lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ ,v 2))))\n" + "(def f (b q)\n"), ("  (list\n" + "    (lambda ((cs (f64-vec 4))) -> i64 (+ (len cs) (+ 9 2)))\n" + "    (lambda ((ts (vec str 3))) -> (vec str 3) (if (len ts) ts q))\n" + "    (lambda ((g (vec (vec i64 2) 3))) -> i64 (+ (len g) (+ 9 2)))\n" + "    (let (((cs (f64-vec 4)) (Board-cells b))) (len cs))\n" + "    (lambda ((a i64) &rest (xs (list (u8-vec 8)))) -> i64 (+ (+ a (len xs)) (+ 9 2)))\n" + "    (lambda ((r (Router !io))) -> (Router !io) (if q r r))\n" + "    (lambda ((r (Router !e))) -> i64 (+ (Router-id r) (+ 9 2)))))\n"), ("  (list (mk-cells 9)\n" + "    (mk-tags q)\n" + "    (mk-grid 9)\n" + "    (mk-let b)\n" + "    (mk-rest 9)\n" + "    (mk-eff q)\n" + "    (mk-evar 9)))\n"), allFold), xafStUnchanged("t9b-t2-reject-unquoted-length-and-modlocal", ("(module m\n" + "  (export run)\n" + "  (type MyTy str)\n" + "  (defmacro m-unq-len (n v) `(lambda ((xs (vec i64 ,n))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-unq-elem (ty v) `(lambda ((xs (vec ,ty 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-vec (v) `(lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ ,v 2))))\n" + "  (defmacro m-mod-cells (v) `(let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ ,v 2))))\n" + "  (def (run MyTy) ((p MyTy)) -> i64\n" + "    (list\n" + "      (lambda ((xs (vec i64 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" + "      (lambda ((xs (vec MyTy 3))) (+ (+ (len xs) 1) (+ 9 2)))\n" + "      (let (((cs (f64-vec 4)) (make-cells MyTy))) (+ (len cs) (+ 9 2))))))\n"), allFold), xafStThreadTyping("t9b-effect-var-arg-not-unique-thread", all, ("(struct (Router !e) (id i64))\n" + "(type (RouteOf a !e) (Route a i64 !e))\n" + "(struct (Route v w !e) (k v) (val w))\n"), ("(def f-cells ((c (f64-vec 4))) -> (f64-vec 4)")("c", "a", "b", null), ("(def f-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3)")("g", "a", "b", null), ("(def f-router ((r (Router !io))) -> (Router !io)")("r", "a", "b", null), ("(def f-alias ((r (RouteOf str !io))) -> (RouteOf str !io)")("r", "a", "b", null), ("(def f-uniq ((v (!vec i64))) -> (!vec i64)")("v", "a", "b", true)));
}

/**
 * Wave T9C self-tests: `trait`/`impl` declarations and constrained generic headers stay byte-exact,
 * lay out one member per line when rebuilt, and are never folded or discovered as macro call sites.
 */
/** @caps (!io !fs !exec) */
export function xafRunWaveT9cSelfTests(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const foldDisc = [null, null, null, null, true, true];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const dcfgHo = [true, "auto-mac-", 1n, 15n, true];
  const sCanon = (";; Total ordering over one type.\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + ";; Machine integers order by value.\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0)))\n" + "  (def- eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + ";; Pick the larger of two ordered values, tagging the comparison.\n" + "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (if (fx> (cmp x y) 0) x y))\n" + "\n" + ";; Equality over one constrained type variable.\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (eqv x y))\n");
  const sMessyImpl = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(impl (Ord i64)\n" + "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" + "    (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n");
  const sMessyImplOut = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0)))\n" + "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n");
  const sTraitImplMacros = ("(defmacro cmp-sig (r)\n" + "  `(cmp ((x a) (y a)) -> ,r))\n" + "(defmacro ord-of (k)\n" + "  `(Ord (map ,k i64)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord (map str i64))\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def mirror (f)\n" + "  (list (f (cmp ((x a) (y a)) -> i64)) (f (Ord (map str i64)))))\n");
  const sTraitImplMacrosOut = ("(defmacro cmp-sig (r)\n" + "  `(cmp ((x a) (y a)) -> ,r))\n" + "(defmacro ord-of (k)\n" + "  `(Ord (map ,k i64)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord (map str i64))\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def mirror (f)\n" + "  (list (f (cmp-sig i64)) (f (ord-of str))))\n");
  const sDiscTrait = ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(trait (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "(impl (Ord i64)\n" + "  (def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" + "  (def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n");
  const sDiscDef = ("(def c1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n" + "(def c2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3)))\n");
  return xafAllPass(xafStUnchanged("t9c-trait-impl-constrained-headers-stable", sCanon, all), xafStUnchanged("t9c-trait-impl-constrained-headers-stable-fold", sCanon, allFold), xafStCase("t9c-impl-members-reindent-one-per-line", sMessyImpl, sMessyImplOut, all), xafStCase("t9c-trait-member-never-collapsed-inline", "(trait (Sh a) (def shw ((x a)) -> str (let ((p (pre x))) (let ((q (post p))) (str q)))))\n", ("(trait (Sh a)\n" + "  (def shw ((x a)) -> str\n" + "    (->> x\n" + "      pre\n" + "      post\n" + "      str)))\n"), all), xafStCase("t9c-long-trait-impl-header-stays-on-head-line", ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" + "       (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0))))\n" + "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" + "    (def cmp ((x a) (y b)) -> i64 (let ((p (pre x))) (let ((q (post p))) (fin q)))))\n"), ("(impl (Ordering (map str (vec (pair i64 i64) 32)) (list str) i64 bool f64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (cond\n" + "      ((fx< x y) -1)\n" + "      ((fx> x y) 1)\n" + "      (t 0))))\n" + "(trait (Ordering (vvvvvvvvvvvvvvvvvvvvvvvvvvvv a) (wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww b) c)\n" + "  (def cmp ((x a) (y b)) -> i64\n" + "    (->> x\n" + "      pre\n" + "      post\n" + "      fin)))\n"), all), xafStCase("t9c-constrained-header-kept-on-def-line", ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (let ((c (cmp x y)))\n" + "    (let ((d (sign c)))\n" + "      (if (fx> d 0) x y))))\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (let ((u (norm x)))\n" + "    (let ((v (norm y)))\n" + "      (eqv u v))))\n"), ("(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a !e\n" + "  (let* ((c (cmp x y))\n" + "         (d (sign c)))\n" + "    (if (fx> d 0) x y)))\n" + "(def (same (a Eq)) ((x a) (y a)) -> bool\n" + "  (let* ((u (norm x))\n" + "         (v (norm y)))\n" + "    (eqv u v)))\n"), all), (() => {
    const [okf1, chgf1, outf1] = xafFormatSource(sMessyImpl, all);
    const [okf2, chgf2, outf2] = xafFormatSource(outf1, all);
    const [okf3, chgf3, outf3] = xafFormatSource(outf2, all);
    if ((al_truthy(okf1) &&
      al_truthy(okf2) &&
      al_truthy(okf3) &&
      (!(al_equal(outf1, sMessyImpl))) &&
      al_equal(outf2, outf1) &&
      al_equal(outf3, outf1))) {
      print("  [PASS] t9c-format-twice-equals-once");
      return true;
    } else {
      print(("[FAIL] t9c-format-twice-equals-once:\n" + outf1 + "\n--\n" + outf2));
      return null;
    }
  })(), xafStCase("t9c-no-false-fold-macros-trait-impl", sTraitImplMacros, sTraitImplMacrosOut, allFold), xafStCase("t9c-no-false-fold-discovered-trait-impl", sTraitImplMacros, sTraitImplMacrosOut, foldDisc), xafStUnchanged("t9c-no-fold-whole-trait-impl-form", ("(defmacro mk-impl (b)\n" + "  `(impl (Ord i64)\n" + "     (def cmp ((x i64) (y i64)) -> i64 ,b)))\n" + "(defmacro mk-trait (nm)\n" + "  `(trait (,nm a)\n" + "     (cmp ((x a) (y a)) -> i64)\n" + "     (eqv ((x a) (y a)) -> bool)))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n"), allFold), xafStCase("t9c-tier2-still-folds-impl-member-body", ("(defmacro inc1 (x)\n" + "  `(+ (* ,x 2) 1))\n" + "(def top-use ((n i64)) -> i64\n" + "  (+ (* n 2) 1))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (+ (* x 2) 1)))\n"), ("(defmacro inc1 (x)\n" + "  `(+ (* ,x 2) 1))\n" + "(def top-use ((n i64)) -> i64\n" + "  (inc1 n))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64\n" + "    (inc1 x)))\n"), allFold), (() => {
    const [okd1, outd1, topd1] = xafDiscoverSources([cons("t9c-trait.aln", sDiscTrait)], dcfgLow);
    const [okd2, outd2, topd2] = xafDiscoverSources([cons("t9c-trait.aln", sDiscTrait)], dcfgHo);
    const [okd3, outd3, topd3] = xafDiscoverSources([cons("t9c-def.aln", sDiscDef)], dcfgLow);
    if ((al_truthy(okd1) &&
      (topd1 === null) &&
      al_truthy(okd2) &&
      (topd2 === null) &&
      al_truthy(okd3) &&
      (xafListLen(topd3) === 1n))) {
      print("  [PASS] t9c-no-false-discover-macros-and-ho");
      return true;
    } else {
      print(("[FAIL] t9c-no-false-discover-macros-and-ho:\n" + outd1 + "\n" + outd2 + "\n" + outd3));
      return null;
    }
  })(), xafStThreadTyping("t9c-constrained-tparam-is-not-unique", all, "(import other/mod)\n", ("(def (f-plain a) ((c a)) -> a")("c", "p", "q", null), ("(def (f-constrained (a Ord Eq) !e) ((c a)) -> a !e")("c", "p", "q", null)), xafStCase("t9c-no-fold-t1-shadowed-by-trait-method", ("(import macros)\n" + "(trait (Guard a) (when ((x a)) -> a))\n" + "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (when x) nil))\n" + "(def (other (a Guard)) ((x a)) -> a\n" + "  (let ((v (lookup x)))\n" + "    (if v (+ v 1) 0)))\n"), ("(import macros)\n" + "(trait (Guard a) (when ((x a)) -> a))\n" + "(impl (Guard i64) (def when ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (when x) nil))\n" + "(def (other (a Guard)) ((x a)) -> a\n" + "  (if-let (v (lookup x))\n" + "    (+ v 1)\n" + "    0))\n"), allFold), xafStCase("t9c-fold-t1-when-no-trait-shadow", ("(import macros)\n" + "(trait (Guard a) (grd ((x a)) -> a))\n" + "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (if (fx> 1 0) (grd x) nil))\n"), ("(import macros)\n" + "(trait (Guard a) (grd ((x a)) -> a))\n" + "(impl (Guard i64) (def grd ((x i64)) -> i64 x))\n" + "(def (use-it (a Guard)) ((x a)) -> a\n" + "  (when (fx> 1 0) (grd x)))\n"), allFold), xafStCaseWithPrefix("t9c-no-fold-t2-macro-shadowed-by-impl-method", ("(defmacro cmp (x y)\n" + "  `(+ (* ,x 2) ,y))\n" + "(defmacro inc1 (x)\n" + "  `(+ (* ,x 3) 1))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(def (use-it (a Ord)) ((x i64) (y i64)) -> i64\n"), "  (list (+ (* x 2) y) (+ (* y 3) 1)))\n", "  (list (+ (* x 2) y) (inc1 y)))\n", allFold), xafStUnchanged("t9c-no-fold-t2-shadowed-by-module-trait-method", ("(defmacro cmp (x y)\n" + "  `(+ (* ,x 2) ,y))\n" + "(module m\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64))\n" + "  (def use-m ((x i64) (y i64)) -> i64\n" + "    (+ (* x 2) y)))\n" + "(def use-top ((x i64) (y i64)) -> i64\n" + "  (+ (* x 2) y))\n"), allFold), xafStCase("t9c-lexically-bound-trait-impl-names-still-formatted", ("(def uses-trait-var () -> i64\n" + "  (let ((trait (lambda (x y) (fx+ x y)))\n" + "        (impl (lambda (x y) (fx* x y))))\n" + "    (let ((a (trait 1 (if (fx> 2 1) 3 (if (fx> 1 0) 4 5)))))\n" + "      (impl a 2))))\n"), ("(def uses-trait-var () -> i64\n" + "  (let* ((trait (lambda (x y) (fx+ x y)))\n" + "         (impl (lambda (x y) (fx* x y)))\n" + "         (a\n" + "           (trait 1\n" + "             (cond\n" + "               ((fx> 2 1) 3)\n" + "               ((fx> 1 0) 4)\n" + "               (t 5)))))\n" + "    (impl a 2)))\n"), all), xafStCase("t9c-impl-member-spellings-and-rest-params", ("(impl (Ex i64)\n" + "  (def m1 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (def- m2 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (defun m3 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (defun-local m4 ((x i64)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q))))\n" + "  (def m5 args (let ((p (f1 args))) (let ((q (f2 p))) (f3 q)))))\n"), ("(impl (Ex i64)\n" + "  (def m1 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (def- m2 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (defun m3 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (defun-local m4 ((x i64)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3))\n" + "  (def m5 args\n" + "    (->> args\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xafStCase("t9c-impl-member-effect-var-not-unique", ("(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(impl (Ord i64)\n" + "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" + "    (let* ((p (step1 r)) (q (step2 p))) (step3 q))))\n"), ("(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(impl (Ord i64)\n" + "  (def (cmp !e) ((r (Box !e))) -> (Box !e) !e\n" + "    (->> r\n" + "      step1\n" + "      step2\n" + "      step3)))\n"), all), xafStUnchanged("w10-def-nil-params-preserves-return-type-and-contracts", ("(defmacro my-vec (a) `(or ,a (vec ,a 4)))\n" + "(def f nil -> (or i64 (vec i64 4))\n" + "  (ensures (if (> result 0) t (if (= result 0) t nil)))\n" + "  (vec 1 2 3 4))\n" + "(def g () -> (fn () (or i64 (vec i64 4)))\n" + "  (lambda nil -> (or i64 (vec i64 4))\n" + "    (vec 1 2 3 4)))\n"), allFold), xafStCaseWithPrefix("w10-def-nil-params-still-formats-body", "(def f nil -> (or i64 (or str bool))\n  (requires (and (> 1 0) (and (> 2 0) t)))\n", "  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all), (() => {
    const [_ok, items, _tr] = xafParseCst("(a b . c)");
    const dotNd = xafDiscStripSpans(xafItemNode(head(items)));
    const emitted = xafEmitNode("", dotNd, 0n);
    const ok = al_equal(emitted, "(a b . c)");
    if (al_truthy(ok)) {
      print("  [PASS] w10-emit-synthetic-dot-node");
      return true;
    } else {
      print(("[FAIL] w10-emit-synthetic-dot-node: got=" + emitted));
      return null;
    }
  })(), xafStThreadTyping("w10-stream-prescan-def-evar-parity", all, xafStRepeat(60n, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", null), ("(def (run-e !e) ((r (fn () i64 !e))) -> i64 !e")("r", "p", "q", null)));
}

/**
 * Wave T11 self-tests: `int`/`num` types, `:super` supertraits, default `def` trait methods,
 * and parameterized `impl` headers stay clean, idempotent, and free of false folding or discovery.
 */
/** @caps (!io !fs !exec) */
export function xafRunWaveT11SelfTests(): unknown {
  return xafAllPass(xafStT11Types(), xafStT11Supertraits(), xafStT11ParamImpls(), xafStT11Headers(), xafStT11Idempotence(), xafStT11ImplMembers());
}

/**
 * Wave T11 part 1: `int` and `num` in every type position stay byte-identical, call positions still format
 * and thread, and neither macro folding nor type discovery fires on repeated type syntax.
 */
/** @caps (!io !fs !exec) */
export function xafStT11Types(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const dcfgHo = [true, "auto-mac-", 1n, 15n, true];
  const sIntNumTypes = ("(type BigInt int)\n" + "(type Qty num)\n" + "(type OptInt (? int))\n" + "(type IntOrStr (or int str))\n" + "(type NumFn (fn (int) num))\n" + "(type IntNumTup (tuple int num))\n" + "(type IntNumVals (values int num))\n" + "(type Containers (pair (list int) (pair (vec num) (pair (map str int) (pvec int)))))\n" + "(struct Ledger (id int) (bal num) (tags (map str int)))\n" + "(struct Counter (val num))\n" + "(data Measure\n" + "  (Exact (n int))\n" + "  (Approx (v num))\n" + "  (Batch (xs (vec num)) (ys (pvec int))))\n" + "(def f1 ((a int) (b num) (c (? int)) (d (or int str))) -> (values int num)\n" + "  (let* (((x int) a)\n" + "         ((y num) b))\n" + "    (values x y)))\n" + "(def- f2 ((xs (list int)) (vs (vec num)) (m (map str int)) (p (pvec int)) (g (fn (int) num))) -> (tuple int num)\n" + "  (bind ((k int) (v num)) (f1 (car xs) (at vs 0) nil (car xs))\n" + "    (mv-let ((u int) (w num)) (values k (funcall g k))\n" + "      (list u w (len m) (len p)))))\n" + "(defun f3 ((x int) &rest (rs (list int))) -> (or int str)\n" + "  (let (((n int) (len rs)))\n" + "    (+ x n)))\n" + "(defun-local f4 ((f (fn (int) num))) -> (fn (int) num)\n" + "  (lambda ((z int)) -> num\n" + "    (funcall f z)))\n" + "(def f5 () -> (fn () int)\n" + "  (lambda nil -> int 0))\n");
  return xafAllPass(xafStUnchanged("t11-int-num-all-type-positions-unchanged", sIntNumTypes, all), xafStCase("t11-int-call-position-still-formatted-and-threaded", ("(import other/mod)\n" + "(def to-int-chain ((x num)) -> int\n" + "  (let ((a (str x)))\n" + "    (let ((b (int a)))\n" + "      (str b))))\n" + "(def parse-pair ((s str) (n int)) -> (values int num)\n" + "  (let (((v int) (int s)))\n" + "    (let (((w num) (+ v n)))\n" + "      (values v w))))\n"), ("(import other/mod)\n" + "(def to-int-chain ((x num)) -> int\n" + "  (->> x\n" + "    str\n" + "    int\n" + "    str))\n" + "(def parse-pair ((s str) (n int)) -> (values int num)\n" + "  (let* (((v int) (int s))\n" + "         ((w num) (+ v n)))\n" + "    (values v w)))\n"), all), xafStCaseWithPrefix("t11-int-num-no-false-fold-macros", ("(defmacro wrap-list (x) `(list (list ,x)))\n" + "(defmacro wrap-vec (x) `(vec (vec ,x)))\n" + "(defmacro wrap-or (x) `(or ,x str bool))\n" + "(defmacro to-int-inc (x) `(+ (int ,x) 1))\n" + "(type IntList (list (list int)))\n" + "(type NumVec (vec (vec num)))\n" + "(type IntOrStr (or int str bool))\n" + "(struct Box (xs (list (list int))) (vs (vec (vec num))) (u (or int str bool)))\n" + "(data Val (IV (n int)) (NV (v num)) (LV (xs (list (list int)))))\n" + "(def f ((a (list (list int))) (b (vec (vec num))) (c (or int str bool)) &rest (rs (list (list int)))) -> (fn (int) num)\n" + "  (let (((y (or int str bool)) c))\n" + "    (bind ((p (list (list int))) (q (vec (vec num)))) (values a b)\n" + "      (lambda ((z int)) -> num\n"), "        (list (+ (int z) 1) (or y str bool))))))\n", "        (list (to-int-inc z) (wrap-or y))))))\n", allFold), (() => {
    const sDisc = ("(type T1 (list int))\n" + "(type T2 (list int))\n" + "(type T3 (vec num))\n" + "(type T4 (vec num))\n" + "(type T5 (or int str))\n" + "(type T6 (or int str))\n" + "(type T7 (fn (int) num))\n" + "(type T8 (fn (int) num))\n" + "(def f1 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 1 2))\n" + "(def f2 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 3 4))\n" + "(def f3 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 5 6))\n" + "(def f4 ((a (list int)) (b (vec num)) (c (map str int)) (d (pvec int))) -> (values int num) (values 7 8))\n" + "(def g ()\n" + "  (list\n" + "    (lambda nil -> (list int) nil)\n" + "    (lambda nil -> (list int) nil)\n" + "    (lambda nil -> (vec num) (vec))\n" + "    (lambda nil -> (vec num) (vec))))\n");
    return xafStNoTypeCandidates("t11-int-num-no-false-discover-macros-and-ho", "t11-types.aln", sDisc, dcfgLow, dcfgHo);
  })());
}

/**
 * Wave T11 part 2: single and multiple `:super` supertrait headers stay unchanged, default trait-method
 * bodies still flatten, header comments survive, and a default method never shadows a macro of the same name.
 */
/** @caps (!io !fs !exec) */
export function xafStT11Supertraits(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const sSuperCanon = ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (fx< (cmp x y) 0)))\n" + "\n" + "(trait (PrettyOrd a) :super ((Eq a) (Show a))\n" + "  (pord ((x a) (y a)) -> i64)\n" + "  (def show-cmp ((x a) (y a)) -> str\n" + "    (str (pord x y))))\n");
  return xafAllPass(xafStUnchanged("t11-supertrait-single-and-multi-unchanged", sSuperCanon, all), xafStCase("t11-supertrait-default-method-flattened-bodyless-kept", ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r)))\n" + "  (def sign ((x a) (y a)) -> i64 (if (fx< (cmp x y) 0) -1 (if (fx> (cmp x y) 0) 1 0))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64)\n" + "  (def pipe ((x a)) -> str (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), ("(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r))\n" + "  (def sign ((x a) (y a)) -> i64\n" + "    (cond\n" + "      ((fx< (cmp x y) 0) -1)\n" + "      ((fx> (cmp x y) 0) 1)\n" + "      (t 0))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64)\n" + "  (def pipe ((x a)) -> str\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xafStCase("t11-supertrait-header-comments-preserved", ("(trait (Ord a) :super (Eq a) ; extends Eq\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n" + "(trait (ShowOrd a)\n" + "  ;; requires both Eq and Show\n" + "  :super ((Eq a) (Show a))\n" + "  (def tag ((x a)) -> i64 (let ((p (f1 x))) (let ((q (f2 p))) (f3 q)))))\n"), ("(trait (Ord a) :super (Eq a) ; extends Eq\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r)))\n" + "(trait (ShowOrd a)\n" + "  ;; requires both Eq and Show\n" + "  :super ((Eq a) (Show a))\n" + "  (def tag ((x a)) -> i64\n" + "    (->> x\n" + "      f1\n" + "      f2\n" + "      f3)))\n"), all), xafStCase("t11-default-trait-method-shadows-t1-and-t2-not-super", ("(import macros)\n" + "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" + "(defmacro clone (x) `(+ (* ,x 3) 1))\n" + "(trait (Guard a) :super (Clone a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def when ((x a)) -> a x)\n" + "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" + "(def use-sites ((x i64) (y i64)) -> (list any)\n" + "  (list\n" + "    (if (fx> x 0) (when x) nil)\n" + "    (let ((v (lookup x)))\n" + "      (if v (+ v 1) 0))\n" + "    (< (* x 2) y)\n" + "    (+ (* x 3) 1)))\n"), ("(import macros)\n" + "(defmacro lt (a b) `(< (* ,a 2) ,b))\n" + "(defmacro clone (x) `(+ (* ,x 3) 1))\n" + "(trait (Guard a) :super (Clone a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def when ((x a)) -> a x)\n" + "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n" + "(def use-sites ((x i64) (y i64)) -> (list any)\n" + "  (list (if (fx> x 0) (when x) nil)\n" + "    (if-let (v (lookup x))\n" + "      (+ v 1)\n" + "      0)\n" + "    (< (* x 2) y)\n" + "    (clone x)))\n"), allFold));
}

/**
 * Wave T11 part 3: parameterized `impl` headers stay unchanged while their member bodies transform, an empty
 * parameterized impl is kept, and no trait or impl name is mistaken for a macro or a type parameter.
 */
/** @caps (!io !fs !exec) */
export function xafStT11ParamImpls(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  return xafAllPass(xafStCase("t11-param-impl-headers-unchanged-bodies-transformed", ("(struct (Box a) (val a))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (if (null xs) -1 (if (null ys) 1 0))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64 (let ((vx (Box-val x))) (let ((vy (Box-val y))) (cmp vx vy)))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n"), ("(struct (Box a) (val a))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (cond\n" + "      ((null xs) -1)\n" + "      ((null ys) 1)\n" + "      (t 0))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (->> p1\n" + "      f1\n" + "      f2\n" + "      f3)))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" + "    (let* ((vx (Box-val x))\n" + "           (vy (Box-val y)))\n" + "      (cmp vx vy))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str\n" + "    (let* ((s (to-str t))\n" + "           (r (wrap s)))\n" + "      r)))\n"), all), xafStCase("t11-param-impl-empty-and-no-false-trait-shadow", ("(struct Counter (val num))\n" + "(defmacro ord (x) `(+ (* ,x 2) 1))\n" + "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" + "(defmacro Counter-num (x) `(+ ,x 99))\n" + "(impl ((a Ord)) (Ord (list a)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def f ((x i64) (y i64)) -> (list i64)\n" + "  (list (+ (* x 2) 1) (- (* x 3) y) (+ x 99)))\n"), ("(struct Counter (val num))\n" + "(defmacro ord (x) `(+ (* ,x 2) 1))\n" + "(defmacro cmp (x y) `(- (* ,x 3) ,y))\n" + "(defmacro Counter-num (x) `(+ ,x 99))\n" + "(impl ((a Ord)) (Ord (list a)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def f ((x i64) (y i64)) -> (list i64)\n" + "  (list (ord x) (- (* x 3) y) (Counter-num x)))\n"), allFold), xafStCase("t11-tparam-in-trait-default-and-param-impl-not-unique", ("(import other/mod)\n" + "(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def norm ((x a)) -> a\n" + "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x a) (y a)) -> i64\n" + "    (let* ((p (step1 x)) (q (step2 p))) (step3 q))))\n"), ("(import other/mod)\n" + "(def step1 (x) x)\n" + "(def step2 (x) x)\n" + "(def step3 (x) x)\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def norm ((x a)) -> a\n" + "    (->> x\n" + "      step1\n" + "      step2\n" + "      step3)))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x a) (y a)) -> i64\n" + "    (->> x\n" + "      step1\n" + "      step2\n" + "      step3)))\n"), all));
}

/**
 * Wave T11 part 4: macro folding inside trait and parameterized impl headers folds only real call sites, and
 * neither discovery mode proposes a candidate from a repeated supertrait header or default-method body.
 */
/** @caps (!io !fs !exec) */
export function xafStT11Headers(): unknown {
  const allFold = [true, true, true, true, true, null];
  const foldDisc = [null, null, null, null, true, true];
  const dcfgLow = [true, "auto-mac-", 1n, 15n, null];
  const dcfgHo = [true, "auto-mac-", 1n, 15n, true];
  return xafAllPass((() => {
    const sHdrFold = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (Eq (list a))) (f (Ord (list a))) (f (Ord (pair a b)))))\n");
    const sHdrFoldOut = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64\n" + "    (inc1 x)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (inc1 (len xs))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n");
    const sHdrDiscOut = ("(defmacro super-eq (a) `(Eq (list ,a)))\n" + "(defmacro ord-list (a) `(Ord (list ,a)))\n" + "(defmacro ord-pair (a b) `(Ord (pair ,a ,b)))\n" + "(defmacro inc1 (x) `(+ (* ,x 2) 1))\n" + "(trait (Ord a) :super (Eq (list a))\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def bump ((x i64)) -> i64 (+ (* x 2) 1)))\n" + "(trait (RichOrd a) :super ((Eq (list a)) (Show a))\n" + "  (rcmp ((x a) (y a)) -> i64))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (+ (* (len xs) 2) 1)))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 0))\n" + "(def mirror (f)\n" + "  (list (f (super-eq a)) (f (ord-list a)) (f (ord-pair a b))))\n");
    const [ok1, _c1, out1] = xafFormatSource(sHdrFold, allFold);
    const [ok2, _c2, out2] = xafFormatSource(sHdrFold, foldDisc);
    if ((al_truthy(ok1) && al_equal(out1, sHdrFoldOut) && al_truthy(ok2) && al_equal(out2, sHdrDiscOut))) {
      print("  [PASS] t11-no-false-fold-macros-and-discovered-new-headers");
      return true;
    } else {
      print(("[FAIL] t11-no-false-fold-macros-and-discovered-new-headers:\n" + out1 + "\n--\n" + out2));
      return null;
    }
  })(), (() => {
    const sDiscHdrs = ("(trait (Ord1 a) :super (Eq a)\n" + "  (c1 ((x a) (y a)) -> i64)\n" + "  (def d1 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(trait (Ord2 a) :super ((Eq a) (Show a))\n" + "  (c2 ((x a) (y a)) -> i64)\n" + "  (def d2 ((x a) (y a)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def m1 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def m2 ((x i64) (y i64)) -> i64 (list (+ (* x 7) 3) (+ (* y 7) 3) (+ (* x 7) 3))))\n");
    return xafStNoTypeCandidates("t11-no-false-discover-new-headers-and-defaults", "t11-hdrs.aln", sDiscHdrs, dcfgLow, dcfgHo);
  })());
}

/**
 * Wave T11 part 5: formatting every construct of the wave twice equals formatting it once, with and without
 * folding, and stream mode over a padded source agrees byte for byte with the whole-file run.
 */
/** @caps (!io !fs !exec) */
export function xafStT11Idempotence(): unknown {
  const all = [true, true, true, true, null, null];
  const allFold = [true, true, true, true, true, null];
  const sIdempAll = ("(type Qty num)\n" + "(type IntPair (tuple int num))\n" + "(struct (Box a) (val a) (cnt int) (wt num))\n" + "(data (Tree a) (Leaf (v a)) (Node (l (Tree a)) (r (Tree a))))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> (or int (or str bool)))\n" + "  (def lt ((x a) (y a)) -> bool\n" + "    (let ((c (cmp x y)))\n" + "      (let ((r (fx< c 0)))\n" + "        r))))\n" + "(trait (RichOrd a) :super ((Eq a) (Show a))\n" + "  (rcmp ((x a) (y a)) -> int)\n" + "  (def rtag ((x a) (y a)) -> int\n" + "    (if (fx< (rcmp x y) 0) -1 (if (fx> (rcmp x y) 0) 1 0))))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (let ((n (len xs)))\n" + "      (let ((m (len ys)))\n" + "        (fx- n m)))))\n" + "(impl ((a Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (let ((a1 (step1 p1)))\n" + "      (let ((a2 (step2 a1)))\n" + "        (step3 a2)))))\n" + "(impl ((a Ord)) (Ord (Box a))\n" + "  (def cmp ((x (Box a)) (y (Box a))) -> i64\n" + "    (let ((vx (Box-val x)))\n" + "      (let ((vy (Box-val y)))\n" + "        (cmp vx vy)))))\n" + "(def parse-num ((s str) (k num)) -> int\n" + "  (let ((n (int s)))\n" + "    (let ((m (+ n k)))\n" + "      (int m))))\n");
  return xafAllPass((() => {
    const [ok1, _c1, out1] = xafFormatSource(sIdempAll, all);
    const [ok2, chg2, out2] = xafFormatSource(out1, all);
    const [ok3, chg3, out3] = xafFormatSource(out2, all);
    const [okf1, _cf1, outf1] = xafFormatSource(sIdempAll, allFold);
    const [okf2, chgf2, outf2] = xafFormatSource(outf1, allFold);
    if ((al_truthy(ok1) &&
      al_truthy(ok2) &&
      al_truthy(ok3) &&
      al_truthy(okf1) &&
      al_truthy(okf2) &&
      (!(al_equal(out1, sIdempAll))) &&
      (!al_truthy(chg2)) &&
      al_equal(out2, out1) &&
      (!al_truthy(chg3)) &&
      al_equal(out3, out1) &&
      (!al_truthy(chgf2)) &&
      al_equal(outf2, outf1))) {
      print("  [PASS] t11-idempotent-twice-equals-once-all-constructs");
      return true;
    } else {
      print(("[FAIL] t11-idempotent-twice-equals-once-all-constructs:\n" + out1 + "\n--\n" + out2));
      return null;
    }
  })(), (() => {
    const pad = xafStRepeat(60n, ";; xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n", null);
    const bigSrc = (pad + sIdempAll);
    const [ok1, chg1, out1] = xafFormatSource(bigSrc, all);
    const [ok2, chg2, out2] = xafFormatSource(out1, all);
    const [okSm, _cs, outSm] = xafFormatSource(sIdempAll, all);
    if ((al_truthy(ok1) &&
      al_truthy(chg1) &&
      al_truthy(ok2) &&
      (!al_truthy(chg2)) &&
      al_truthy(okSm) &&
      al_equal(out1, (pad + outSm)) &&
      al_equal(out2, out1))) {
      print("  [PASS] t11-stream-mode-parity-all-constructs");
      return true;
    } else {
      print(("[FAIL] t11-stream-mode-parity-all-constructs:\n" + out1));
      return null;
    }
  })());
}

/**
 * Wave T11 part 6: a macro call or a non-`def` form as an impl's first member stays a member rather than
 * becoming a header item, and every parameterized impl cons shape is classified the same way on a reformat.
 */
/** @caps (!io !fs !exec) */
export function xafStT11ImplMembers(): unknown {
  const all = [true, true, true, true, null, null];
  return xafAllPass((() => {
    const sIn = ("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" + "(impl (Ord i64)\n" + "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" + "  (def lt ((x i64) (y i64)) -> bool (let ((c (cmp x y))) (let ((r (fx< c 0))) r))))\n");
    const sOut = ("(defmacro gen-cmp (x) `(def cmp ((a i64) (b i64)) -> i64 ,x))\n" + "(impl (Ord i64)\n" + "  (gen-cmp (let ((u (f1 1))) (let ((v (f2 u))) (f3 v))))\n" + "  (def lt ((x i64) (y i64)) -> bool\n" + "    (let* ((c (cmp x y))\n" + "           (r (fx< c 0)))\n" + "      r)))\n");
    const [ok1, chg1, out1] = xafFormatSource(sIn, all);
    const [ok2, chg2, out2] = xafFormatSource(out1, all);
    if ((al_truthy(ok1) &&
      al_truthy(chg1) &&
      al_equal(out1, sOut) &&
      al_truthy(ok2) &&
      (!al_truthy(chg2)) &&
      al_equal(out2, out1))) {
      print("  [PASS] t11-concrete-impl-macro-first-member-stays-member");
      return true;
    } else {
      print(("[FAIL] t11-concrete-impl-macro-first-member-stays-member:\n" + out1));
      return null;
    }
  })(), (() => {
    const sIn = ("(impl (Ord Pt)\n" + "  (with-defaults (cmp eqv))\n" + "  (def lt ((x Pt) (y Pt)) -> bool (if (fx< (cmp x y) 0) t (if (fx> (cmp x y) 0) nil nil))))\n" + "(impl (Ord (Box i64))\n" + "  (note-impl \"box\")\n" + "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64 (let ((a (Box-val x))) (let ((b (Box-val y))) (fx- a b)))))\n");
    const sOut = ("(impl (Ord Pt)\n" + "  (with-defaults (cmp eqv))\n" + "  (def lt ((x Pt) (y Pt)) -> bool\n" + "    (cond\n" + "      ((fx< (cmp x y) 0) t)\n" + "      ((fx> (cmp x y) 0) nil)\n" + "      (t nil))))\n" + "(impl (Ord (Box i64))\n" + "  (note-impl \"box\")\n" + "  (def cmp ((x (Box i64)) (y (Box i64))) -> i64\n" + "    (let* ((a (Box-val x))\n" + "           (b (Box-val y)))\n" + "      (fx- a b))))\n");
    const [ok1, chg1, out1] = xafFormatSource(sIn, all);
    const [ok2, chg2, out2] = xafFormatSource(out1, all);
    if ((al_truthy(ok1) &&
      al_truthy(chg1) &&
      al_equal(out1, sOut) &&
      al_truthy(ok2) &&
      (!al_truthy(chg2)) &&
      al_equal(out2, out1))) {
      print("  [PASS] t11-concrete-impl-nondef-first-member-stays-member");
      return true;
    } else {
      print(("[FAIL] t11-concrete-impl-nondef-first-member-stays-member:\n" + out1));
      return null;
    }
  })(), (() => {
    const sIn = ("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (gen-eq t)\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64 (let ((n (len xs))) (let ((m (len ys))) (fx- n m)))))\n" + "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64 (let ((u (f1 p1))) (let ((v (f2 u))) (f3 v)))))\n" + "(impl ((a)) (Show (Box a))\n" + "  (def show ((x (Box a))) -> str (let ((s (to-str x))) (let ((r (wrap s))) r))))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str (let ((s (to-str t))) (let ((r (wrap s))) r))))\n");
    const sOut = ("(defmacro gen-eq (x) `(def eqv ((a (list t)) (b (list t))) -> bool ,x))\n" + "(impl ((a Ord)) (Ord (list a))\n" + "  (gen-eq t)\n" + "  (def cmp ((xs (list a)) (ys (list a))) -> i64\n" + "    (let* ((n (len xs))\n" + "           (m (len ys)))\n" + "      (fx- n m))))\n" + "(impl ((a m/Ord) (b Ord)) (Ord (pair a b))\n" + "  (def cmp ((p1 (pair a b)) (p2 (pair a b))) -> i64\n" + "    (->> p1\n" + "      f1\n" + "      f2\n" + "      f3)))\n" + "(impl ((a)) (Show (Box a))\n" + "  (def show ((x (Box a))) -> str\n" + "    (let* ((s (to-str x))\n" + "           (r (wrap s)))\n" + "      r)))\n" + "(impl (a) (Show (Tree a))\n" + "  (def show ((t (Tree a))) -> str\n" + "    (let* ((s (to-str t))\n" + "           (r (wrap s)))\n" + "      r)))\n");
    const [ok1, chg1, out1] = xafFormatSource(sIn, all);
    const [ok2, chg2, out2] = xafFormatSource(out1, all);
    if ((al_truthy(ok1) &&
      al_truthy(chg1) &&
      al_equal(out1, sOut) &&
      al_truthy(ok2) &&
      (!al_truthy(chg2)) &&
      al_equal(out2, out1))) {
      print("  [PASS] t11-param-impl-cons-shape-classified-and-idempotent");
      return true;
    } else {
      print(("[FAIL] t11-param-impl-cons-shape-classified-and-idempotent:\n" + out1));
      return null;
    }
  })());
}

/** Master `--self-test` suite exercising flattening, comment preservation, reader parity, atomic writes, folding, and discovery. */
/** @caps (!io !fs !exec !try) */
export function xafRunSelfTest(): unknown {
  const all = [true, true, true, true, null, null];
  const ok = xafAllPass(xafStCase("nested-let-to-letstar", "(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all), xafStCase("buf-chain-to-thread", "(def emit (acc)\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      (xa-rt-epi-onto buf))))\n", "(def emit (acc)\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    (xa-op2 \"and-ri\" 1 31)\n    xa-rt-epi-onto))\n", all), xafStCase("linear-renamed-chain-to-thread", "(def emit2 (mod)\n  (let ((m1 (xa-cmod-emit (list 1 11 0) mod)))\n    (let ((m2 (xa-cmod-emit (list 2 10 4 0) m1)))\n      (xa-cmod-emit (list 3 4 0 2) m2))))\n", "(def emit2 (mod)\n  (->> mod\n    (xa-cmod-emit (list 1 11 0))\n    (xa-cmod-emit (list 2 10 4 0))\n    (xa-cmod-emit (list 3 4 0 2))))\n", all), xafStCase("preserve-comments-in-thread", "(def emitc (acc)\n  ;; start\n  (let ((buf (xa-op1 \"label\" \"L1\" acc)))\n    ;; middle\n    (let ((buf (xa-op2 \"and-ri\" 1 31 buf)))\n      ;; end\n      (xa-op1 \"jmp\" \"done\" buf))))\n", "(def emitc (acc)\n  ;; start\n  (->> acc\n    (xa-op1 \"label\" \"L1\")\n    ;; middle\n    (xa-op2 \"and-ri\" 1 31)\n    ;; end\n    (xa-op1 \"jmp\" \"done\")))\n", all), xafStCase("elseif-to-cond", "(def g (x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      30)))\n", "(def g (x)\n  (cond\n    ((= x 1) 10)\n    ((= x 2) 20)\n    (t 30)))\n", all), xafStCase("then-guard-to-and", "(def h (a b)\n  (if a\n    (if b\n      42\n      nil)\n    nil))\n", "(def h (a b)\n  (if (and a b)\n    42\n    nil))\n", all), xafStUnchanged("no-corrupt-par-let-shadow", "(def s (a)\n  (let ((a 1) (b a))\n    (let ((c (+ a b)))\n      c)))\n", all), xafStUnchanged("no-cond-when-t-shadowed", "(def st (t x)\n  (if (= x 1)\n    10\n    (if (= x 2)\n      20\n      t)))\n", all), xafStCase("no-thread-when-double-use", "(def dbl (acc)\n  (let ((b (f acc)))\n    (let ((b (g b b)))\n      (h b))))\n", "(def dbl (acc)\n  (let* ((b (f acc))\n         (b (g b b)))\n    (h b)))\n", all), xafStUnchanged("skip-quoted-code", "(def q ()\n  '(let ((a 1)) (let ((b 2)) (if a (if b 1 2) 3))))\n", all), xafStCase("no-peel-impure-init-order", "(def ord (a)\n  (let ((b (f (err1 a) (err2 a))))\n    (let ((b (g b)))\n      (h b))))\n", "(def ord (a)\n  (->> (f (err1 a) (err2 a))\n    g\n    h))\n", all), xafStCase("nested-call-unwrap-in-thread", "(def nest (acc)\n  (let ((buf (xa-rt-data-q \"a\" 0 acc)))\n    (let ((buf (xa-rt-data-q \"c\" 0 (xa-rt-data-q \"b\" 0 buf))))\n      (xa-rt-data-q \"d\" 0 buf))))\n", "(def nest (acc)\n  (->> acc\n    (xa-rt-data-q \"a\" 0)\n    (xa-rt-data-q \"b\" 0)\n    (xa-rt-data-q \"c\" 0)\n    (xa-rt-data-q \"d\" 0)))\n", all), xafStCase("flatten-nested-and-or", "(def ao (a b c d)\n  (and a (and b (or c (or d nil)))))\n", "(def ao (a b c d)\n  (and a b (or c d nil)))\n", all), xafStUnchanged("no-splice-empty-and", "(def ea (a)\n  (and a (and)))\n", all), xafStUnchanged("quote-delim-after-atom", "(def q2 (a)\n  (list a'(if c1 (if c2 1 2) 3)))\n", all), xafStCmtOk("head-item-comment-preserved", "(def ; head-cmt\n  f (x)\n  (let ((a x))\n    (let ((b a))\n      b)))\n", all), xafStCmtOk("elseif-els-eol-and-trail-order", "(def f (x)\n  (if (= x 1)\n    10 ; thn1\n    (if (= x 2)\n      20\n      30 ; inner-els\n      ; inner-trail\n      ) ; els-eol\n    ; outer-trail\n    ))\n", all), xafStCmtOk("let-bnds-eol-and-trail-order", "(def f (x)\n  (let ((a x)) ; outer-bnds-eol\n    (let ((b a)) ; inner-bnds-eol\n      (+ a b)\n      ; inner-trail\n      )\n    ; outer-trail\n    ))\n", all), xafStCmtOk("thread-bnds-eol-and-trail-preserved", "(def f (acc)\n  (let ((buf (g1 acc))) ; b1-eol\n    (let ((buf (g2 buf))) ; b2-eol\n      (g3 buf)\n      ; t-inner\n      )\n    ; t-outer\n    ))\n", all), xafStCmtOk("if-and-andor-comments-preserved", "(def f (a b c)\n  (list\n    (if a ; tst1-eol\n      (if b ; tst2-eol\n        42\n        nil)\n      nil)\n    (and a (and ; spliced-hd\n      b c ; inner-trail\n      ) ; outer-trail\n      )))\n", all), xafAllPass(xafStCmtOk("nested-quote-comment", "(def nq ()\n  ' ; q1\n  'a)\n", all), xafStParseErr("reject-dotted-vec", "(def dv () #(1 . 2))\n", all)), xafStCmtOk("cond-test-leading-comment", "(def f (x)\n  (if\n    ;; tst-lead\n    (= x 1)\n    10\n    (if (= x 2) 20 30)))\n", all), xafStUnchanged("skip-const-vec-literal", "(def main ()\n  #((let ((a 1)) (let ((b 2)) (+ a b))) (if a 1 (if b 2 3))))\n", all), xafStCase("preserve-contracts-no-cond", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let ((a x))\n    (let ((b a))\n      b)))\n", "(def f ((x int)) -> int\n  (ensures (if (> x 0) (> result 0) (if (< x 0) (< result 0) (= result 0))))\n  (let* ((a x)\n         (b a))\n    b))\n", all), xafStCase("no-peel-unique-producer", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (let* ((a (consume (vec 1 2 3)))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def main ()\n  (->> (consume (vec 1 2 3))\n    g\n    h))\n", all), xafStCase("no-peel-unique-param", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (let* ((a (consume v))\n         (b (g a)))\n    (h b)))\n", "(def- consume ((v !vec)) -> !vec v)\n(def use-v ((v !vec))\n  (->> (consume v)\n    g\n    h))\n", all), xafStCase("no-thread-when-shadowed", "(def f ((->> i64) (x i64)) -> i64\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (- b 3))))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", "(def f ((->> i64) (x i64)) -> i64\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (- b 3)))\n(def g (x)\n  (let* ((->> 1)\n         (a (g1 x))\n         (b (g2 a)))\n    (g3 b)))\n", all), xafStUnchanged("no-letstar-when-shadowed", "(def f (let* x)\n  (let ((a x))\n    (let ((b a))\n      (+ a b))))\n", all), xafStUnchanged("no-cond-and-thread-in-match-shadow", "(def g (x a b y)\n  (list\n    (match x\n      ((Mk cond) (if a 1 (if b 2 3))))\n    (match x\n      ((Mk and) (if a (if b 1 nil) nil)))\n    (match x\n      ((Mk ->>) (let* ((p (g1 y)) (q (g2 p))) (g3 q))))))\n", all), xafStCase("preserve-quasiquote-unquote-splice", "(def qq (x xs)\n  (let ((a x))\n    (let ((b `(1 ,a ,@xs)))\n      b)))\n", "(def qq (x xs)\n  (let* ((a x)\n         (b `(1 ,a ,@xs)))\n    b))\n", all), xafStUnchanged("preserve-defmacro-and-calls", "(defmacro my-let-ok (bnds &rest body)\n  `(let ((r# ,(car bnds))) (if r# (progn ,@body) nil)))\n(def f (x)\n  (my-let-ok (x) (let ((a 1)) (let ((b 2)) (+ a b)))))\n", all), xafStUnchanged("no-thread-user-macro-call", "(defmacro mstep (x) `(+ ,x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mstep b)))\n    (g2 b)))\n", all), xafStUnchanged("no-thread-mod-qualified-and-aliased-macro", "(module mm (export mstep) (defmacro mstep (x) `(+ ,x 1)))\n(import mm :as a)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (mm/mstep b)))\n    (g2 b)))\n(def g (acc)\n  (let* ((b (g1 acc))\n         (b (a/mstep b)))\n    (g2 b)))\n", all), xafStUnchanged("no-thread-external-import-call", "(import extmod)\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (extmod/mstep b)))\n    (g2 b)))\n", all), xafStCase("mod-private-macro-does-not-leak", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (let* ((b (g1 acc))\n         (b (step b)))\n    (g2 b)))\n", "(module mm (defmacro step (x) `(+ ,x 1)))\n(def step (x) (+ x 1))\n(def f (acc)\n  (->> acc\n    g1\n    step\n    g2))\n", all), xafStCase("bar-symbols-with-delimiters-kept-verbatim", "(def f (x)\n  (let ((a |x ; y|))\n    (let ((b (g |)| |\"| a)))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |x ; y|)\n         (b (g |)| |\"| a)))\n    (+ a b)))\n", all), xafStCase("bar-symbol-mentions-its-plain-name", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", "(def f (x)\n  (let* ((a (f1 x))\n         (b (g1 |a| a)))\n    (h b)))\n", all), xafStCase("multiline-bar-symbol-never-reindented", "(def f (x)\n  (let ((a |p;\n  q|))\n    (let ((b a))\n      (+ a b))))\n", "(def f (x)\n  (let* ((a |p;\n  q|)\n         (b a))\n    (+ a b)))\n", all), (
    al_truthy(xafStCmtOk("comment-after-bar-with-quote", "(def f (x)\n  (list |a\"b| x)) ; real\n", all))
      ? (
        al_truthy((() => {
          const s = " \t\r\npre|mid ; first  \r\n|escaped\\|;inside| ; second\n\"escaped\\\";inside\nnext\" ; third\n";
          const ok = al_equal(xafCollectCmtsLoop(s, 0n, al_len(s), null), ["; first", "; second", "; third"]);
          if (al_truthy(ok)) {
            return true;
          } else {
            print("[FAIL] comment scanner token boundaries");
            return null;
          }
        })())
          ? (
            al_truthy(xafStParseErr("reject-unterminated-bar", "(def f () |abc)\n", all))
              ? xafStParseErr("reject-dotted-vec-after-bar", "(def f () #(|a| . 2))\n", all)
              : null
          )
          : null
      )
      : null
  ), (
    al_truthy(xafStCase("dot-is-ordinary-unless-penultimate-in-list", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", "(def f () (list '(. a) '(a . b c) #(. 1) '(a . b) '|.| '.))\n", all))
      ? xafStCmtOk("comment-between-dot-and-tail", "(def f () '(a . ; c\n b))\n", all)
      : null
  ), (() => {
    const ok = (
      al_truthy(xafAtomIsNumP("1.5"))
        ? (
          al_truthy(xafAtomIsNumP("+1.5"))
            ? (
              al_truthy(xafAtomIsNumP("-0.0"))
                ? (
                  al_truthy(xafAtomIsNumP("1e5"))
                    ? (
                      al_truthy(xafAtomIsNumP("2E-3"))
                        ? (
                          al_truthy(xafAtomIsNumP("-5"))
                            ? (
                              al_truthy(xafAtomIsNumP("5"))
                                ? (
                                  al_bool((!al_truthy(xafAtomIsNumP("+5")))) &&
                                  (
                                    al_bool((!al_truthy(xafAtomIsNumP("1.")))) &&
                                    (
                                      al_bool((!al_truthy(xafAtomIsNumP(".5")))) &&
                                      (
                                        al_bool((!al_truthy(xafAtomIsNumP("1abc")))) &&
                                        (
                                          al_bool((!al_truthy(xafAtomIsNumP("-")))) &&
                                          (
                                            al_bool((!al_truthy(xafAtomIsNumP("1e")))) &&
                                            (
                                              al_bool((!al_truthy(xafAtomIsNumP("1.2.3")))) &&
                                              (al_bool((!al_truthy(xafAtomIsNumP("0x1f")))) && al_bool((!al_truthy(xafAtomIsNumP("1e+")))))
                                            )
                                          )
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
    );
    print(((al_truthy(ok) ? "  [PASS] " : "[FAIL] ") + "number-grammar-matches-reader"));
    return ok;
  })(), (() => {
    const ok = (
      al_equal(xafBarLow("|X|"), "x") &&
      (
        al_equal(xafBarLow("|nil|"), "|nil") &&
        (
          al_equal(xafBarLow("|T|"), "t") &&
          (
            al_equal(xafBarLow("|12|"), "|12") &&
            (
              al_equal(xafBarLow("||"), "|") &&
              (
                al_equal(xafBarLow("|.|"), "|.") &&
                (
                  al_equal(xafBarLow("|\\|12|"), "||12") &&
                  (
                    al_equal(xafBarLow("|\\|nil|"), "||nil") &&
                    (
                      al_equal(xafBarLow("|\\|.|"), "||.") &&
                      (
                        al_equal(xafBarLow("|\\||"), "||") &&
                        (
                          al_equal(xafBarLow("|\"foo\"|"), "|\"foo\"") &&
                          (
                            al_equal(xafBarLow("|\\|\"foo\"|"), "||\"foo\"") &&
                            (
                              al_equal(xafBarLow("|\"|"), "|\"") &&
                              (al_equal(xafBarLow("|a\\|b|"), "a|b") && al_equal(xafBarLow("|a\\nb|"), "a\nb"))
                            )
                          )
                        )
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
    print(((al_truthy(ok) ? "  [PASS] " : "[FAIL] ") + "bar-symbol-keys"));
    return ok;
  })(), xafStCase("no-thread-kw-macro-and-compiler-macros", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", "(def f (ctx x)\n  (let* ((mx (g1 x))\n         (nctx (xa-fnctx-upd ctx :slot 1 :maxslot mx)))\n    (cons 0 nctx)))\n(def g (obj x)\n  (let* ((v (h1 x))\n         (o2 (ext-upd obj :field v)))\n    (h2 o2)))\n", all), (
    al_truthy(xafStCase("no-capture-quasiquote-quote-unquote-let", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b `',a))\n    (let ((c (+ a b)))\n      c)))\n", all))
      ? (
        al_truthy(xafStCase("no-capture-nested-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b ``',,a))\n    (let ((c (+ a b)))\n      c)))\n", all))
          ? xafStCase("no-capture-explicit-quasiquote-quote-unquote", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", "(def f (a)\n  (let ((a 1) (b (quasiquote (quote (unquote a)))))\n    (let ((c (+ a b)))\n      c)))\n", all)
          : null
      )
      : null
  ), (
    al_truthy(xafStCase("no-thread-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 `',a b)))\n", all))
      ? xafStCase("no-thread-nested-quasiquote-quote-unquote", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", "(def f (x)\n  (let* ((a (g1 x))\n         (b (g2 a)))\n    (g3 ``',,a b)))\n", all)
      : null
  ), xafStCase("param-uniq-containers-no-thread", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", "(def f ((v (!vec i64)) (m (!map str i64)) (p (pvec i64))) -> (!vec i64)\n  (let* (((u (!vec i64)) (vec-set v 0 (map-get-or m \"a\" 0)))\n         (x (pvec-get-or p 0 (vec-get-or u 0 (list-head-or nil 1)))))\n    (vec-set u 0 x)))\n", all), xafStCase("stdlib-helpers-and-macros-exports", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", "(import macros)\n(def f (s m)\n  (let-result ((forms (parse-lisp-result s)))\n    (let-some ((v (map-get-opt m \"k\")))\n      (cons v forms))))\n", all), (
    al_truthy(xafStCase("preserve-shebang-line-on-rewrite", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let ((a (+ x 1)))\n    (let ((b (* a 2)))\n      (+ a b))))\n", "#!/usr/bin/env alien-run\n;; doc\n(def f (x)\n  (let* ((a (+ x 1))\n         (b (* a 2)))\n    (+ a b)))\n", all))
      ? (
        al_truthy(xafStCase("preserve-shebang-blank-and-weird-chars", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "#!/usr/bin/env -S alien-run ; \"quote |bar\n\n; real comment\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
          ? (
            al_truthy(xafStCase("preserve-shebang-only-no-newline", "#!/usr/bin/env alien-run", "#!/usr/bin/env alien-run", all))
              ? (
                al_truthy(xafStCase("no-promote-leading-space-hashbang-atom", " #!/bin/sh\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!/bin/sh|\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
                  ? (
                    al_truthy(xafStCase("no-promote-leading-nl-hashbang-atom-with-bar-bs", "\n#!a|b\\c ; note\n(def f (x)\n  (let ((a 1))\n    (let ((b 2))\n      (+ a b))))\n", "|#!a\\|b\\\\c| ; note\n(def f (x)\n  (let* ((a 1)\n         (b 2))\n    (+ a b)))\n", all))
                      ? xafStParseErr("reject-shebang-after-space-with-unclosed", " #!/bin/sh (\n(def f () 1)\n", all)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  ), xafStAtomicGuards(), xafStShebangEofStdout(), xafStCliDiscoveryModes(), xafRunFoldSelfTests(), xafRunDiscoverSelfTests(), xafRunAuditRegressionTests(), xafRunWave2TypingSelfTests(), xafRunN08N09SelfTests(), xafRunWaveT7SelfTests(), xafRunWaveT9aSelfTests(), xafRunWaveT9bSelfTests(), xafRunWaveT9cSelfTests(), xafRunWaveT11SelfTests());
  if (al_truthy(ok)) {
    print("[PASS] alien-fmt self-test: 242/242 cases passed");
    return 0n;
  } else {
    print("[FAIL] alien-fmt self-test failed");
    throw new Error("alien-fmt self-test failed");
  }
}

/** Write formatted source bytes directly to stdout (fd 1) without appending an extraneous trailing newline. */
/** @caps !io */
export function xafWriteStdout(s: string): unknown {
  if ((al_len(s) === 0n)) {
    return null;
  } else {
    return writeStdout(s);
  }
}

/** Check via shell test whether a path is a symlink or non-regular file so `-i` refuses to clobber it. */
/** @caps !exec */
export function xafNotRegularP(path: string): boolean {
  const ex = sysExec(
    ["/bin/sh", "-c", "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then exit 0; else exit 1; fi", "_", path],
    ""
  );
  return al_bool((nth(0n, ex) === 0n));
}

/**
 * POSIX shell prelude shared with alien/alien-run (GNU coreutils on Linux, BSD userland on macOS): `st FMT ARGS`
 * runs GNU `stat -c FMT` or the BSD `stat -f` translation, `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`),
 * and `cp_mode` copies a mode (`chmod --reference`); the other helpers are unused here.
 */
export function xafShPortableFns(): string {
  return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ";
}

/** Return the POSIX shell script that safely writes via temp-file + chmod + atomic rename with symlink/hardlink/RO guards. */
export function xafAtomicScript(): string {
  return ("PATH=/usr/bin:/bin; " + xafShPortableFns() + "if [ -L \"$1\" ] || [ ! -f \"$1\" ]; then echo \"alien-fmt: refusing to overwrite symlink or non-regular file: $1\" >&2; exit 1; fi; if [ \"$(st %h -- \"$1\")\" != 1 ]; then echo \"alien-fmt: refusing to rewrite a file with multiple hard links (rename would break the link): $1\" >&2; exit 1; fi; case \"$(st %A -- \"$1\")\" in ??w*) ;; *) echo \"alien-fmt: refusing to overwrite a read-only file: $1\" >&2; exit 1;; esac; d=$(dirname -- \"$1\"); b=$(basename -- \"$1\"); t=$(mktemp -- \"$d/.${b}.fmt.XXXXXX\") || exit 1; cat > \"$t\" && cp_mode \"$1\" \"$t\" && mv_t \"$t\" \"$1\" || { rm -f -- \"$t\"; exit 1; }");
}

/** Atomically replace a regular file in place with formatted output via `xaf-atomic-script`. */
/** @caps (!fs !exec) */
export function xafWriteAtomic(path: string, out: string): boolean {
  const ex = sysExec(["/bin/sh", "-c", xafAtomicScript(), "_", path], out);
  const rc = nth(0n, ex);
  if ((rc === 0n)) {
    return true;
  } else {
    throw new Error(("alien-fmt write error for " + path + ": " + xafTrimRight(nth(2n, ex))));
  }
}

/** Format, check, or atomically rewrite each CLI input file while enforcing comment preservation. */
/** @caps (!io !fs !exec) */
export function xafProcessFiles(files: XafStrList, inPlace: unknown, checkOnly: unknown, flags: readonly unknown[], changedCnt: bigint): bigint {
  if ((files === null)) {
    if ((al_truthy(checkOnly) && (changedCnt > 0n))) {
      throw new Error(("alien-fmt --check: " + al_str(changedCnt) + " file(s) need formatting"));
    } else {
      return 0n;
    }
  } else {
    const path = head(files);
    if ((al_truthy(inPlace) && al_truthy(xafNotRegularP(path)))) {
      throw new Error(("alien-fmt: refusing to format symlink or non-regular file in place: " + path));
    } else {
      const src = readFile(path);
      const [ok, chg, out] = xafFormatSource(src, flags);
      if ((ok === null)) {
        throw new Error(("alien-fmt parse error in " + path + ": " + chg));
      } else if (((!(al_eq(src, out))) && (!(al_truthy(xafCheckCommentsPreserved(src, out)))))) {
        throw new Error(("alien-fmt internal error: comment drift in " + path));
      } else if (al_truthy(checkOnly)) {
        if (al_truthy(chg)) {
          print(("[DIFF] " + path));
          return xafProcessFiles(tail(files), inPlace, checkOnly, flags, al_wrap((changedCnt + 1n)));
        } else {
          return xafProcessFiles(tail(files), inPlace, checkOnly, flags, changedCnt);
        }
      } else if (al_truthy(inPlace)) {
        if (al_truthy(chg)) {
          xafWriteAtomic(path, out);
          print(("[FMT] " + path + " (" + al_str(al_len(src)) + " -> " + al_str(al_len(out)) + " B)"));
          return xafProcessFiles(tail(files), inPlace, checkOnly, flags, al_wrap((changedCnt + 1n)));
        } else {
          return xafProcessFiles(tail(files), inPlace, checkOnly, flags, changedCnt);
        }
      } else {
        const hasMore = al_bool((!(tail(files) === null)));
        if ((al_truthy(hasMore) && (al_len(out) > 0n) && (!(al_at(out, -1n) === 10n)))) {
          xafWriteStdout((out + "\n"));
        } else {
          xafWriteStdout(out);
        }
        return xafProcessFiles(tail(files), inPlace, checkOnly, flags, changedCnt);
      }
    }
  }
}

/** Collect all remaining arguments after `--` as literal file paths. */
export function xafParseCliFiles(args: XafStrList, files: XafStrList): XafStrList {
  if ((args === null)) {
    return reverse(files);
  } else {
    return xafParseCliFiles(tail(args), cons(head(args), files));
  }
}

/** Treat a following option as a missing discovery value, not as a prefix or number. */
export function xafDiscValueMissingP(args: unknown): unknown {
  if ((tail(args) === null)) {
    return true;
  } else {
    const next = head(tail(args));
    return (
      al_equal(next, "-i") ||
      (
        al_equal(next, "-h") ||
        (
          al_bool((al_len(next) >= 2n)) &&
          (al_bool((al_at(next, 0n) === 45n)) && al_bool((al_at(next, 1n) === 45n)))
        )
      )
    );
  }
}

/**
 * Parse CLI flags (`-i`, `--check`, `--self-test`, `--no-*`, `--fold-*`, `--discover-*`) and file arguments.
 * Slot 6 of dcfg records explicit tuning (slots 4/5 track higher-order vs standard discovery), independently of the tuning values or the discovery mode.
 */
export function xafParseCli(args: unknown, inPlace: unknown, checkOnly: unknown, selfTest: unknown, flags: unknown, dcfg: unknown, files: unknown): unknown {
  if ((args === null)) {
    return [inPlace, checkOnly, selfTest, flags, reverse(files), dcfg];
  } else {
    const a = head(args);
    if (al_equal(a, "--")) {
      return [inPlace, checkOnly, selfTest, flags, xafParseCliFiles(tail(args), files), dcfg];
    } else if ((al_equal(a, "-h") || al_equal(a, "--help"))) {
      return [sym("help"), null, null, flags, null, dcfg];
    } else if ((al_equal(a, "-i") || al_equal(a, "--in-place"))) {
      return xafParseCli(tail(args), true, checkOnly, selfTest, flags, dcfg, files);
    } else if (al_equal(a, "--check")) {
      return xafParseCli(tail(args), inPlace, true, selfTest, flags, dcfg, files);
    } else if (al_equal(a, "--self-test")) {
      return xafParseCli(tail(args), inPlace, checkOnly, true, flags, dcfg, files);
    } else if (al_equal(a, "--no-letstar")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, mapPut(flags, 0n, null), dcfg, files);
    } else if (al_equal(a, "--no-thread")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, mapPut(flags, 1n, null), dcfg, files);
    } else if (al_equal(a, "--no-cond")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, mapPut(flags, 2n, null), dcfg, files);
    } else if (al_equal(a, "--no-and")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, mapPut(flags, 3n, null), dcfg, files);
    } else if (al_equal(a, "--fold-macros")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, mapPut(flags, 4n, true), dcfg, files);
    } else if (al_equal(a, "--fold-discovered")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, [null, null, null, null, true, true], dcfg, files);
    } else if (al_equal(a, "--discover-macros")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, flags, mapPut(mapPut(dcfg, 0n, true), 5n, true), files);
    } else if (al_equal(a, "--discover-higher-order")) {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, flags, mapPut(mapPut(dcfg, 0n, true), 4n, true), files);
    } else if (al_equal(a, "--discover-prefix")) {
      if (al_truthy(xafDiscValueMissingP(args))) {
        return [sym("usage-error"), "--discover-prefix requires an argument", null, flags, null, dcfg];
      } else {
        const pfx = head(tail(args));
        if ((!al_truthy(xafDiscValidPrefixP(pfx)))) {
          return [sym("usage-error"), ("invalid --discover-prefix: " + pfx), null, flags, null, dcfg];
        } else {
          return xafParseCli(tail(tail(args)), inPlace, checkOnly, selfTest, flags, mapPut(mapPut(dcfg, 1n, pfx), 6n, true), files);
        }
      }
    } else if ((al_equal(a, "--discover-min-gain") || al_equal(a, "--discover-max"))) {
      if (al_truthy(xafDiscValueMissingP(args))) {
        return [sym("usage-error"), (a + " requires an argument"), null, flags, null, dcfg];
      } else {
        const [ok, v] = xafDiscParseNonnegInt(head(tail(args)));
        if ((ok === null)) {
          return [sym("usage-error"), ("invalid " + a + ": " + head(tail(args))), null, flags, null, dcfg];
        } else {
          const slot = (al_equal(a, "--discover-min-gain") ? 2n : 3n);
          return xafParseCli(tail(tail(args)), inPlace, checkOnly, selfTest, flags, mapPut(mapPut(dcfg, slot, v), 6n, true), files);
        }
      }
    } else if (((al_len(a) > 1n) && (al_at(a, 0n) === 45n))) {
      return [sym("usage-error"), ("unknown option: " + a), null, flags, null, dcfg];
    } else {
      return xafParseCli(tail(args), inPlace, checkOnly, selfTest, flags, dcfg, cons(a, files));
    }
  }
}

/** Return the one-line CLI usage summary for `alien-fmt`. */
export function xafUsageLine(): string {
  return "Usage: alien-fmt [--self-test | -i | --check | --discover-macros | --discover-higher-order] [--no-letstar] [--no-thread] [--no-cond] [--no-and] [--fold-macros | --fold-discovered] [--discover-prefix <pfx>] [--discover-min-gain <n>] [--discover-max <n>] [--] <file.aln ...>";
}

/** Print full CLI help text describing formatting, folding, and discovery options. */
/** @caps !io */
export function xafPrintHelp(): bigint {
  print(xafUsageLine());
  print("  -i, --in-place   Rewrite files in place (atomic rename; refuses symlinks, non-regular files,");
  print("                   read-only files and files with more than one hard link)");
  print("  --check          Report files that need formatting; exit 1 if any");
  print("  --self-test      Run the built-in self-test");
  print("  --fold-macros    Fold repeated shapes into lib/macros.aln (Tier 1) and in-file macros (Tier 2) calls");
  print("  --fold-discovered  Fold the macros defined at the top of the input (see --discover-macros) back into the code");
  print("  --discover-macros / --discover-higher-order  Choose one; cannot combine with -i, --check, or formatting flags");
  print("  --discover-prefix <pfx>, --discover-min-gain <n>, --discover-max <n>  Tune macro discovery");
  print("  --help, -h       Show this help message");
  return 0n;
}

/** Reports CLI usage errors without a Lisp backtrace. */
/** @caps !io */
export function xafCliError(msg: string): bigint {
  printErr(("alien-fmt: " + msg + " (try --help)"));
  return 2n;
}

/** Parse argv using shared CLI defaults; discovery tracks explicit mode/tuning even when values equal defaults. */
export function xafCliConfig(args: unknown): unknown {
  return xafParseCli(args, null, null, null, [true, true, true, true, null, null], [null, "auto-mac-", 25n, 15n, null, null, null], null);
}

/** Reject combinations that would silently ignore a requested CLI action or setting. */
export function xafCliModeError(inPlace: unknown, checkOnly: unknown, selfTest: unknown, flags: unknown, dcfg: unknown, files: unknown): unknown {
  const formatting = (
    (!(al_truthy(al_at(flags, 0n))))
      ? true
      : (
        (!(al_truthy(al_at(flags, 1n))))
          ? true
          : (
            (!(al_truthy(al_at(flags, 2n))))
              ? true
              : ((!(al_truthy(al_at(flags, 3n)))) ? true : al_at(flags, 4n))
          )
      )
  );
  const discovery = al_at(dcfg, 0n);
  const tuning = al_at(dcfg, 6n);
  if ((al_truthy(selfTest) &&
    (al_truthy(inPlace) ||
      al_truthy(checkOnly) ||
      al_truthy(discovery) ||
      al_truthy(tuning) ||
      al_truthy(formatting) ||
      (!(files === null))))) {
    return "--self-test cannot be combined with formatting, discovery, or file arguments";
  } else if ((al_truthy(inPlace) && al_truthy(checkOnly))) {
    return "-i/--in-place and --check are mutually exclusive";
  } else if ((al_truthy(al_at(dcfg, 4n)) && al_truthy(al_at(dcfg, 5n)))) {
    return "--discover-macros and --discover-higher-order are mutually exclusive";
  } else if ((al_truthy(tuning) && (!al_truthy(discovery)))) {
    return "discovery tuning requires --discover-macros or --discover-higher-order";
  } else if ((al_truthy(discovery) && (al_truthy(inPlace) || al_truthy(checkOnly) || al_truthy(formatting)))) {
    return "macro discovery cannot be combined with -i/--in-place, --check, or formatting flags";
  } else if (((files === null) &&
    (al_truthy(inPlace) || al_truthy(checkOnly) || al_truthy(discovery) || al_truthy(formatting)))) {
    return "at least one input file is required";
  } else {
    return null;
  }
}

/** Check self-test conflicts at the parser boundary to avoid recursively invoking the self-test on failure. */
export function xafStSelfTestConflictP(args: unknown): unknown {
  const cfg = xafCliConfig(cons("--self-test", args));
  return al_equal(xafCliModeError(al_at(cfg, 0n), al_at(cfg, 1n), al_at(cfg, 2n), al_at(cfg, 3n), al_at(cfg, 5n), al_at(cfg, 4n)), "--self-test cannot be combined with formatting, discovery, or file arguments");
}

/** Checks that discovery cannot mask a conflicting check, rewrite, fold, or self-test request. */
/** @caps (!io !fs-ro !exec) */
export function xafStCliDiscoveryModes(): unknown {
  const self = sysReadlink("/proc/self/exe");
  const rCheck = sysExec([self, "--check", "--discover-macros", "unused.aln"], "");
  const rWrite = sysExec([self, "-i", "--discover-higher-order", "unused.aln"], "");
  const rFold = sysExec([self, "--fold-discovered", "--discover-macros", "unused.aln"], "");
  const rBoth = sysExec([self, "--discover-macros", "--discover-higher-order", "unused.aln"], "");
  const rReversed = sysExec([self, "--discover-higher-order", "--discover-macros", "unused.aln"], "");
  const rTuning = sysExec([self, "--discover-prefix", "foo", "unused.aln"], "");
  const rEmpty = sysExec([self, "--check"], "");
  const ok = (
    (nth(0n, rCheck) === 2n)
      ? (
        (stringFind(nth(2n, rCheck), "macro discovery cannot be combined", 0n) >= 0n)
          ? (
            (nth(0n, rWrite) === 2n)
              ? (
                (stringFind(nth(2n, rWrite), "macro discovery cannot be combined", 0n) >= 0n)
                  ? (
                    (nth(0n, rFold) === 2n)
                      ? (
                        (stringFind(nth(2n, rFold), "macro discovery cannot be combined", 0n) >= 0n)
                          ? (
                            (nth(0n, rBoth) === 2n)
                              ? (
                                (stringFind(nth(2n, rBoth), "mutually exclusive", 0n) >= 0n)
                                  ? (
                                    (nth(0n, rReversed) === 2n)
                                      ? (
                                        al_equal(nth(2n, rReversed), nth(2n, rBoth))
                                          ? (
                                            (nth(0n, rTuning) === 2n)
                                              ? (
                                                (stringFind(nth(2n, rTuning), "discovery tuning requires", 0n) >= 0n)
                                                  ? (
                                                    al_truthy(xafStSelfTestConflictP(["--discover-macros"]))
                                                      ? (
                                                        al_truthy(xafStSelfTestConflictP(["--no-letstar"]))
                                                          ? (
                                                            al_truthy(xafStSelfTestConflictP(["--discover-prefix", "foo"]))
                                                              ? (
                                                                al_truthy(xafStSelfTestConflictP(["--discover-min-gain", "25"]))
                                                                  ? (
                                                                    al_bool((nth(0n, rEmpty) === 2n)) &&
                                                                    al_bool((stringFind(nth(2n, rEmpty), "at least one input file is required", 0n) >= 0n))
                                                                  )
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  print(((al_truthy(ok) ? "  [PASS] " : "[FAIL] ") + "cli-discovery-modes-and-empty-check"));
  return ok;
}

/** Top-level `alien-fmt` CLI entrypoint dispatching help, self-test, macro discovery, and file formatting. */
/** @caps (!io !fs !exec !try) */
export function xaCliMain(): bigint {
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  const cfg = xafCliConfig(args);
  const inPlace = al_at(cfg, 0n);
  const checkOnly = al_at(cfg, 1n);
  const selfTest = al_at(cfg, 2n);
  const flags = al_at(cfg, 3n);
  const files = al_at(cfg, 4n);
  const dcfg = al_at(cfg, 5n);
  if (al_eq(inPlace, sym("help"))) {
    return xafPrintHelp();
  } else if (al_eq(inPlace, sym("usage-error"))) {
    return xafCliError(checkOnly);
  } else {
    const err = xafCliModeError(inPlace, checkOnly, selfTest, flags, dcfg, files);
    if (al_truthy(err)) {
      return xafCliError(err);
    } else if (al_truthy(selfTest)) {
      return xafRunSelfTest();
    } else if ((files === null)) {
      print(xafUsageLine());
      return 0n;
    } else if (al_truthy(al_at(dcfg, 0n))) {
      return xafDiscoverFiles(files, dcfg);
    } else {
      return xafProcessFiles(files, inPlace, checkOnly, flags, 0n);
    }
  }
}

