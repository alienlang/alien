// [Alien pure view (ts) | 161 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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

/** Derives a literal "(" without embedding raw unbalanced parens in Stage-0 source strings. */
export function xaStdLparen(): unknown {
  return stringRef("()", 0n);
}

/** Derives a literal ")" without embedding raw unbalanced parens in Stage-0 source strings. */
export function xaStdRparen(): unknown {
  return stringRef("()", 1n);
}

/** Merges adjacent string pairs in one pass for O(N log N) balanced-tree string concatenation. */
export function xaStdJoinPass(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((tail(xs) === null)) {
    return reverse(cons(head(xs), acc));
  } else {
    const m = (head(xs) + nth(1n, xs));
    return xaStdJoinPass(tail(tail(xs)), cons(m, acc));
  }
}

/** Joins a list of string chunks in one linear O(N) pass via native string-join. */
export function xaStdJoinChunks(xs: unknown): unknown {
  return stringJoin(xs, "");
}

/** Reverses an accumulated chunk list and joins it in one linear O(N) pass via native string-join. */
export function xaStdJoinRev(rxs: unknown): unknown {
  return stringJoin(reverse(rxs), "");
}

/** Builds an indentation string in 8-space chunks then single spaces to minimize conses. */
export function xaStdSpacesLoop(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return xaStdJoinRev(acc);
  } else if ((n >= 8n)) {
    return xaStdSpacesLoop((n - 8n), cons("        ", acc));
  } else {
    return xaStdSpacesLoop((n - 1n), cons(" ", acc));
  }
}

/** Returns a string of n ASCII spaces for pretty-printer indentation. */
export function xaStdSpaces(n: unknown): unknown {
  return xaStdSpacesLoop(n, null);
}

/** Tail-recursively counts list elements for pretty-printer arity dispatch. */
export function xaStdListLenLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaStdListLenLoop(tail(xs), (acc + 1n));
  }
}

/** Checks whether a value is nil-terminated so dotted pairs are formatted flat instead of as special forms. */
export function xaStdProperListP(v: unknown): unknown {
  if ((v === null)) {
    return true;
  } else if (pairp(v)) {
    return xaStdProperListP(tail(v));
  } else {
    return null;
  }
}

/** Maps backslash, quote, newline, tab, and CR byte codes to Lisp string escapes; passes others through. */
export function xaStdEscChar(cc: unknown, ch: unknown): unknown {
  if (al_equal(cc, 92n)) {
    return "\\\\";
  } else if (al_equal(cc, 34n)) {
    return "\\\"";
  } else if (al_equal(cc, 10n)) {
    return "\\n";
  } else if (al_equal(cc, 9n)) {
    return "\\t";
  } else if (al_equal(cc, 13n)) {
    return "\\r";
  } else {
    return ch;
  }
}

/** Scans ahead to the next byte needing string escaping so plain runs can be sliced verbatim. */
export function xaStdEscRun(s: unknown, idx: unknown, lim: unknown): unknown {
  if ((idx >= lim)) {
    return idx;
  } else {
    const cc = al_at(s, idx);
    if (((cc === 92n) || (cc === 34n) || (cc === 10n) || (cc === 9n) || (cc === 13n))) {
      return idx;
    } else {
      return xaStdEscRun(s, al_wrap((idx + 1n)), lim);
    }
  }
}

/** Alternates raw string slices with escaped characters and appends the closing quote at lim. */
export function xaStdEscLoop(s: unknown, idx: unknown, lim: unknown, acc: unknown): unknown {
  const e = xaStdEscRun(s, idx, lim);
  const acc2 = ((e > idx) ? cons(al_sub(s, idx, e), acc) : acc);
  if ((e >= lim)) {
    return xaStdJoinRev(cons("\"", acc2));
  } else {
    return xaStdEscLoop(s, al_wrap((e + 1n)), lim, cons(xaStdEscChar(al_at(s, e), null), acc2));
  }
}

/** Formats a string as a double-quoted, backslash-escaped Lisp literal. */
export function xaStdEscapeStr(s: unknown): unknown {
  return xaStdEscLoop(s, 0n, al_len(s), ["\""]);
}

/** Recognizes 2-element (quote x) lists so the formatter prints them concisely as 'x. */
export function xaStdIsQuoteForm(v: unknown): unknown {
  if ((pairp(v) === null)) {
    return null;
  } else {
    const hd = head(v);
    if ((!(al_equal(hd, sym("quote"))))) {
      return null;
    } else {
      const tl = tail(v);
      if ((pairp(tl) === null)) {
        return null;
      } else {
        return al_bool((tail(tl) === null));
      }
    }
  }
}

/** Splits a proper or improper list into (values reversed-elements final-tail) iteratively. */
export function xaStdCollectList(cur: unknown, acc: readonly unknown[]): [readonly unknown[], unknown] {
  if (pairp(cur)) {
    return xaStdCollectList(tail(cur), cons(head(cur), acc));
  } else {
    return [acc, cur];
  }
}

/** Pushes formatter jobs in print order; tag 2 emits a leading space before its datum. */
export function xaStdPushRevElems(relems: unknown, stk: unknown): unknown {
  if ((relems === null)) {
    return stk;
  } else {
    const itm = head(relems);
    const nxt = tail(relems);
    if ((nxt === null)) {
      return cons(cons(1n, itm), stk);
    } else {
      return xaStdPushRevElems(nxt, cons(cons(2n, itm), stk));
    }
  }
}

/** Formats a cons cell as 'x for quote forms or schedules its parenthesized/dotted elements on the worklist. */
export function xaStdFmtPair(item: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if (al_truthy(xaStdIsQuoteForm(item))) {
    return xaStdFmtLoop(cons(cons(1n, nth(1n, item)), stk), cons("'", out), lp, rp);
  } else {
    const [relems, tail_2]: [readonly unknown[], unknown] = xaStdCollectList(item, null);
    const s1 = cons(cons(0n, rp), stk);
    const s2 = xaStdFmtPairTail(tail_2, s1);
    const s3 = xaStdPushRevElems(relems, s2);
    return xaStdFmtLoop(s3, cons(lp, out), lp, rp);
  }
}

/** Pushes " . " and a non-nil dotted tail onto the formatter worklist before the closing paren. */
export function xaStdFmtPairTail(tail_2: unknown, stk: unknown): unknown {
  if ((tail_2 === null)) {
    return stk;
  } else {
    const s1 = cons(cons(1n, tail_2), stk);
    return cons(cons(0n, " . "), s1);
  }
}

/**
 * Iterative formatter worklist: raw text (0), datum (1), or space then datum (2).
 * Unknown runtime handles use builtin format-sexp.
 */
export function xaStdFmtLoop(stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if ((stk === null)) {
    return xaStdJoinRev(out);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const item = tail(top);
    const out1 = ((tag === 2n) ? cons(" ", out) : out);
    if ((tag === 0n)) {
      return xaStdFmtLoop(rem, cons(item, out1), lp, rp);
    } else if ((item === null)) {
      return xaStdFmtLoop(rem, cons("nil", out1), lp, rp);
    } else if (symbolp(item)) {
      return xaStdFmtLoop(rem, cons(xaStdSymRepr(al_str(item)), out1), lp, rp);
    } else if (numberp(item)) {
      return xaStdFmtLoop(rem, cons(al_str(item), out1), lp, rp);
    } else if (stringp(item)) {
      return xaStdFmtLoop(rem, cons(xaStdEscapeStr(item), out1), lp, rp);
    } else if (pairp(item)) {
      return xaStdFmtPair(item, rem, out1, lp, rp);
    } else {
      return xaStdFmtLoop(rem, cons(formatSexp(item), out1), lp, rp);
    }
  }
}

/** Tail-recursive single-line S-expression serializer safe on arbitrarily deep structures. */
export function xaStdFormatSexp(val: unknown): unknown {
  const lp = xaStdLparen();
  const rp = xaStdRparen();
  const job = cons(1n, val);
  return xaStdFmtLoop([job], null, lp, rp);
}

/** Pushes reversed subforms onto the pretty-printer stack with a shared column indent and separator. */
export function xaStdPushPrettyRev(ritems: unknown, ind: unknown, sep: unknown, stk: unknown): unknown {
  if ((ritems === null)) {
    return stk;
  } else {
    const itm = head(ritems);
    const __th_1 = stk;
    const __th_2 = cons([1n, itm, ind], __th_1);
    const __th_3 = cons([0n, sep, 0n], __th_2);
    return xaStdPushPrettyRev(tail(ritems), ind, sep, __th_3);
  }
}

/** Joins single-line representations of a defun body with spaces to test whether it fits in 88 columns. */
export function xaStdFmtDefunFlat(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaStdJoinRev(acc);
  } else {
    const s = xaStdFormatSexp(head(xs));
    const nxt = tail(xs);
    if ((nxt === null)) {
      return xaStdJoinRev(cons(s, acc));
    } else {
      return xaStdFmtDefunFlat(nxt, cons(" ", cons(s, acc)));
    }
  }
}

/** Formats (defun ...) flat when within 88 columns, otherwise breaks body forms at ind + 2. */
export function xaStdPrDefun(val: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const nm = xaStdFormatSexp(nth(1n, val));
  const ps = nth(2n, val);
  const body = tail(tail(tail(val)));
  const pstr = xaStdPrParams(ps, lp, rp);
  const hdr = (lp + ("defun " + (nm + (" " + pstr))));
  const bflat = xaStdFmtDefunFlat(body, null);
  const flat = (hdr + (" " + (bflat + rp)));
  const totlen = (al_len(flat) + ind);
  if ((totlen <= 88n)) {
    return xaStdPrLoop(stk, cons(flat, out), lp, rp);
  } else {
    const nind = (ind + 2n);
    const pad = ("\n" + xaStdSpaces(nind));
    const s1 = cons([0n, rp, 0n], stk);
    const s2 = xaStdPushPrettyRev(reverse(body), nind, pad, s1);
    return xaStdPrLoop(s2, cons(hdr, out), lp, rp);
  }
}

/** Formats a defun parameter list as () when empty instead of nil. */
export function xaStdPrParams(ps: unknown, lp: unknown, rp: unknown): unknown {
  if ((ps === null)) {
    return (lp + rp);
  } else {
    return xaStdFormatSexp(ps);
  }
}

/** Multi-line layout for let aligning bindings at ind + 6 and body forms at ind + 2. */
export function xaStdPrLet(val: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const bnds = nth(1n, val);
  const body = tail(tail(val));
  const bindind = (ind + 6n);
  const bodyind = (ind + 2n);
  const bpad = ("\n" + xaStdSpaces(bindind));
  const pad = ("\n" + xaStdSpaces(bodyind));
  const s1 = cons([0n, rp, 0n], stk);
  const s2 = xaStdPushPrettyRev(reverse(body), bodyind, pad, s1);
  const s3 = cons([0n, rp, 0n], s2);
  const s4 = xaStdPushPrettyRev(reverse(tail(bnds)), bindind, bpad, s3);
  const s5 = cons([1n, head(bnds), bindind], s4);
  const open = (lp + ("let " + lp));
  return xaStdPrLoop(s5, cons(open, out), lp, rp);
}

/** Multi-line layout for if placing the test at ind + 4 and then/else branches at ind + 2. */
export function xaStdPrIf(val: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const tst = nth(1n, val);
  const thn = nth(2n, val);
  const r3 = tail(tail(tail(val)));
  const pad = ("\n" + xaStdSpaces((ind + 2n)));
  const s1 = cons([0n, rp, 0n], stk);
  const s2 = xaStdPrIfAlt(r3, (ind + 2n), pad, s1);
  const s3 = cons([1n, thn, (ind + 2n)], s2);
  const s4 = cons([0n, pad, 0n], s3);
  const s5 = cons([1n, tst, (ind + 4n)], s4);
  const open = (lp + "if ");
  return xaStdPrLoop(s5, cons(open, out), lp, rp);
}

/** Pushes the optional else branch of an if form onto the pretty-printer worklist when present. */
export function xaStdPrIfAlt(r3: unknown, ind: unknown, pad: unknown, stk: unknown): unknown {
  if ((r3 === null)) {
    return stk;
  } else {
    const s1 = cons([1n, head(r3), ind], stk);
    return cons([0n, pad, 0n], s1);
  }
}

/** Generic multi-line layout placing each argument of a head form (progn/list/and/or/catch-return) at ind + 2. */
export function xaStdPrBlock(name: unknown, items: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const nind = (ind + 2n);
  const pad = ("\n" + xaStdSpaces(nind));
  const s1 = cons([0n, rp, 0n], stk);
  const s2 = xaStdPushPrettyRev(reverse(items), nind, pad, s1);
  const open = (lp + name);
  return xaStdPrLoop(s2, cons(open, out), lp, rp);
}

/** Multi-line layout for while keeping the condition inline at ind + 7 and indenting body forms at ind + 2. */
export function xaStdPrWhile(val: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const cond = nth(1n, val);
  const body = tail(tail(val));
  const nind = (ind + 2n);
  const pad = ("\n" + xaStdSpaces(nind));
  const s1 = cons([0n, rp, 0n], stk);
  const s2 = xaStdPushPrettyRev(reverse(body), nind, pad, s1);
  const s3 = cons([1n, cond, (ind + 7n)], s2);
  const open = (lp + "while ");
  return xaStdPrLoop(s3, cons(open, out), lp, rp);
}

/** Chooses between 88-column single-line output and form-specific multi-line layouts. */
export function xaStdPrDispatch(val: unknown, ind: unknown, stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  const hd = head(val);
  const n = xaStdListLenLoop(val, 0n);
  if ((al_equal(hd, sym("defun")) && (n >= 4n))) {
    return xaStdPrDefun(val, ind, stk, out, lp, rp);
  } else {
    const flat = xaStdFormatSexp(val);
    const totlen = (al_len(flat) + ind);
    if ((totlen <= 88n)) {
      return xaStdPrLoop(stk, cons(flat, out), lp, rp);
    } else if ((al_equal(hd, sym("let")) && (n >= 3n) && pairp(nth(1n, val)))) {
      return xaStdPrLet(val, ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("if")) && al_equal(n, 3n))) {
      return xaStdPrIf(val, ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("if")) && al_equal(n, 4n))) {
      return xaStdPrIf(val, ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("list")) && (n >= 4n))) {
      return xaStdPrBlock("list", tail(val), ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("catch-return")) && (n >= 2n))) {
      return xaStdPrBlock("catch-return", tail(val), ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("while")) && (n >= 3n))) {
      return xaStdPrWhile(val, ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("progn")) && (n >= 2n))) {
      return xaStdPrBlock("progn", tail(val), ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("and")) && (n >= 3n))) {
      return xaStdPrBlock("and", tail(val), ind, stk, out, lp, rp);
    } else if ((al_equal(hd, sym("or")) && (n >= 3n))) {
      return xaStdPrBlock("or", tail(val), ind, stk, out, lp, rp);
    } else {
      return xaStdPrLoop(stk, cons(flat, out), lp, rp);
    }
  }
}

/** Iterative worklist driver (tag 0 = raw text, tag 1 = form + indent) for 88-column pretty-printing. */
export function xaStdPrLoop(stk: unknown, out: unknown, lp: unknown, rp: unknown): unknown {
  if ((stk === null)) {
    return xaStdJoinRev(out);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const val = nth(1n, top);
    const ind = nth(2n, top);
    if (al_equal(tag, 0n)) {
      return xaStdPrLoop(rem, cons(val, out), lp, rp);
    } else if ((pairp(val) === null)) {
      return xaStdPrLoop(rem, cons(xaStdFormatSexp(val), out), lp, rp);
    } else if ((xaStdProperListP(val) === null)) {
      return xaStdPrLoop(rem, cons(xaStdFormatSexp(val), out), lp, rp);
    } else {
      return xaStdPrDispatch(val, ind, rem, out, lp, rp);
    }
  }
}

/** Pretty-prints top-level forms separated by blank lines with a single trailing newline. */
export function xaStdFormatProgLoop(forms: unknown, acc: unknown, lp: unknown, rp: unknown): unknown {
  if ((forms === null)) {
    return xaStdJoinRev(cons("\n", acc));
  } else {
    const job = [1n, head(forms), 0n];
    const fstr = xaStdPrLoop([job], null, lp, rp);
    const nxt = tail(forms);
    if ((nxt === null)) {
      return xaStdFormatProgLoop(nxt, cons(fstr, acc), lp, rp);
    } else {
      return xaStdFormatProgLoop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp);
    }
  }
}

/** Formats a list of top-level forms into an 88-column program string, or "" when empty. */
export function xaStdFormatProgram(forms: unknown): unknown {
  if ((forms === null)) {
    return "";
  } else {
    const lp = xaStdLparen();
    const rp = xaStdRparen();
    return xaStdFormatProgLoop(forms, null, lp, rp);
  }
}

/** Recognizes ASCII whitespace bytes (space, LF, tab, CR) for the Lisp tokenizer. */
export function xaStdIsWs(cc: unknown): unknown {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 10n)) || (al_bool((cc === 9n)) || al_bool((cc === 13n))))
  );
}

/** Advances past contiguous ASCII whitespace in a tight 3-argument loop (Stage-0 compliant). */
export function xaStdSkipWs(s: string, idx: bigint, n: bigint): bigint {
  if ((idx >= n)) {
    return idx;
  } else {
    const cc = al_at(s, idx);
    if (((cc === 32n) || (cc === 10n) || (cc === 9n) || (cc === 13n))) {
      return xaStdSkipWs(s, al_wrap((idx + 1n)), n);
    } else {
      return idx;
    }
  }
}

/**
 * Recognizes whitespace and punctuation that terminate a bare atom. The mask marks bytes
 * 9, 10, 13, 32, 34, 39, 40, 41, 44, 59; backtick (96) is outside fixnum-mask range.
 */
export function xaStdIsDelim(cc: unknown): unknown {
  return (
    (al_bool((cc < 60n)) && al_bool((!(((576482214255011328n >> (cc & 63n)) & 1n) === 0n)))) ||
    al_bool((cc === 96n))
  );
}

/** Advances past a ';' line comment up to (without consuming) the terminating LF or EOF. */
export function xaStdSkipComment(s: unknown, idx: unknown, n: unknown): unknown {
  const end = stringFind(s, "\n", idx);
  if ((end < 0n)) {
    return n;
  } else {
    return end;
  }
}

/** Scans from after a bare atom's first byte to its delimiter or EOF, with inlined delimiter test. */
export function xaStdScanAtom(s: string, idx: bigint, n: bigint): bigint {
  if ((idx >= n)) {
    return idx;
  } else {
    const cc = al_at(s, idx);
    if ((cc > 96n)) {
      return xaStdScanAtom(s, al_wrap((idx + 1n)), n);
    } else if ((cc >= 60n)) {
      if ((cc === 96n)) {
        return idx;
      } else {
        return xaStdScanAtom(s, al_wrap((idx + 1n)), n);
      }
    } else if ((((576482214255011328n >> (cc & 63n)) & 1n) === 0n)) {
      return xaStdScanAtom(s, al_wrap((idx + 1n)), n);
    } else {
      return idx;
    }
  }
}

/** Decodes single-character escape codes (n, t, r, ", \), passing unrecognized escaped chars literally. */
export function xaStdUnesc(ch: unknown): unknown {
  if (al_equal(ch, "n")) {
    return "\n";
  } else if (al_equal(ch, "t")) {
    return "\t";
  } else if (al_equal(ch, "r")) {
    return "\r";
  } else if (al_equal(ch, "\"")) {
    return "\"";
  } else if (al_equal(ch, "\\")) {
    return "\\";
  } else {
    return ch;
  }
}

/** Scans a string or |symbol| body up to its closing delimiter or backslash without allocating slices. */
export function xaStdScanRun(s: unknown, idx: unknown, n: unknown, term: unknown): unknown {
  if ((idx >= n)) {
    return idx;
  } else {
    const cc = al_at(s, idx);
    if (((cc === term) || (cc === 92n))) {
      return idx;
    } else {
      return xaStdScanRun(s, al_wrap((idx + 1n)), n, term);
    }
  }
}

/** Scans a delimited string (34) or |symbol| (124) into (values next-idx text), or (values nil msg) if unterminated. */
export function xaStdScanStr(s: string, idx: bigint, n: bigint, acc: readonly unknown[], term: bigint): [bigint | null, string] {
  const e = xaStdScanRun(s, idx, n, term);
  const acc2 = ((e > idx) ? cons(al_sub(s, idx, e), acc) : acc);
  if ((al_wrap((e + 1n)) >= n)) {
    if (((e < n) && (al_at(s, e) === term))) {
      return [al_wrap((e + 1n)), xaStdJoinRev(acc2)];
    } else {
      return xaStdUnclosedToken(term);
    }
  } else if ((al_at(s, e) === term)) {
    return [al_wrap((e + 1n)), xaStdJoinRev(acc2)];
  } else {
    return xaStdScanStr(s, al_wrap((e + 2n)), n, cons(xaStdUnesc(stringRef(s, al_wrap((e + 1n)))), acc2), term);
  }
}

/** Consumes one backslash-escaped character; kept for bootstrap stdlib parity (xa-std-scan-str is self-tail-recursive). */
export function xaStdScanStrEsc(s: string, idx: bigint, n: bigint, acc: readonly unknown[], term: bigint): [bigint | null, string] {
  return xaStdScanStr(s, al_wrap((idx + 2n)), n, cons(xaStdUnesc(stringRef(s, al_wrap((idx + 1n)))), acc), term);
}

/** Slices one delimited token with no temporary chunk list on the common unescaped path. */
export function xaStdReadDelimited(s: string, idx: bigint, n: bigint, term: bigint): [bigint | null, string] {
  const end = xaStdScanRun(s, idx, n, term);
  if ((end >= n)) {
    return xaStdUnclosedToken(term);
  } else if ((al_at(s, end) === term)) {
    return [al_wrap((end + 1n)), al_sub(s, idx, end)];
  } else if ((al_wrap((end + 1n)) >= n)) {
    return xaStdUnclosedToken(term);
  } else {
    return xaStdScanStr(s, al_wrap((end + 2n)), n, cons(xaStdUnesc(stringRef(s, al_wrap((end + 1n)))), ((end > idx) ? [al_sub(s, idx, end)] : null)), term);
  }
}

/** Reads one string token, preserving its case and bytes. */
export function xaStdTokStr(s: string, idx: bigint, n: bigint): [bigint | null, string] {
  return xaStdReadDelimited(s, idx, n, 34n);
}

/** Reads one bar symbol token; the caller interns the text after a successful read. */
export function xaStdTokBar(s: string, idx: bigint, n: bigint): [bigint | null, string] {
  return xaStdReadDelimited(s, idx, n, 124n);
}

/** Advances from the start of a comment's body to EOF or the next line. */
export function xaStdTokComment(s: string, idx: bigint, n: bigint): bigint {
  const end = xaStdSkipComment(s, idx, n);
  if ((end < n)) {
    return al_wrap((end + 1n));
  } else {
    return n;
  }
}

/** Selects the same diagnostic at EOF whether or not the token contained escapes. */
export function xaStdUnclosedToken(term: bigint): [bigint | null, string] {
  return [null, ((term === 34n) ? "Unterminated string literal" : "Unterminated |symbol|")];
}

/**
 * Checks the suffix for lexical errors, which take precedence over an earlier structural error.
 * Kept under the tokenizer's name so an older compiler can bootstrap this stdlib.
 */
export function xaStdTokLoop(s: string, idx: bigint, n: bigint, msg: string): [string, unknown] {
  if ((idx >= n)) {
    return [sym("err"), msg];
  } else {
    const cc = al_at(s, idx);
    const next = al_wrap((idx + 1n));
    if ((cc === 59n)) {
      return xaStdTokLoop(s, xaStdSkipComment(s, next, n), n, msg);
    } else if (((cc === 34n) || (cc === 124n))) {
      const [nidx, sv]: [bigint | null, string] = xaStdReadDelimited(s, next, n, cc);
      if ((nidx === null)) {
        return [sym("err"), sv];
      } else {
        return xaStdTokLoop(s, nidx, n, msg);
      }
    } else if (((cc === 44n) && (next < n) && (al_at(s, next) === 64n))) {
      return xaStdTokLoop(s, al_wrap((next + 1n)), n, msg);
    } else if (al_truthy(xaStdIsDelim(cc))) {
      return xaStdTokLoop(s, next, n, msg);
    } else {
      return xaStdTokLoop(s, xaStdScanAtom(s, next, n), n, msg);
    }
  }
}

/** Checks that every byte in [idx, n) is an ASCII decimal digit '0'..'9'. */
export function xaStdAllDigits(s: string, idx: bigint, n: bigint): boolean {
  if ((idx >= n)) {
    return true;
  } else {
    const cc = al_at(s, idx);
    if (((cc < 48n) || (cc > 57n))) {
      return null;
    } else {
      return xaStdAllDigits(s, al_wrap((idx + 1n)), n);
    }
  }
}

/** Recognizes base-10 integer literals (optional leading '-' followed by one or more digits). */
export function xaStdIsIntStr(s: string): boolean {
  const n = al_len(s);
  return ((n > 0n) ? xaStdAllDigits(s, (((n > 1n) && (al_at(s, 0n) === 45n)) ? 1n : 0n), n) : null);
}

/**
 * ---- f64 literal syntax ----
 * An atom token is an f64 literal iff it is  [+-]? DIGITS ( "." DIGITS )? ( [eE] [+-]? DIGITS )?  with at least one of
 * the fraction / the exponent present and nothing left over (1.5  -0.5  1e5  1.0e+22  2E-3).  "1." ".5" "1e" "e5"
 * "1.2.3" "0x1f" "a.b" "1/2" stay symbols; inf / nan have no literal.  Value: xa-std-f64-parse (correctly rounded).
 * Validates an optional [eE][+-]?DIGITS exponent suffix, returning -1 if malformed or i unchanged if absent.
 */
export function xaStdFlExpEnd(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (al_equal(al_at(s, i), 101n) || al_equal(al_at(s, i), 69n)))) {
    const j = (
      (((i + 1n) < n) && (al_equal(al_at(s, (i + 1n)), 45n) || al_equal(al_at(s, (i + 1n)), 43n)))
        ? (i + 2n)
        : (i + 1n)
    );
    const k = xaStdF64ScanDigits(s, j, n);
    if (al_equal(k, j)) {
      return -1n;
    } else {
      return k;
    }
  } else {
    return i;
  }
}

/** Tests whether an atom matches the exact f64 literal grammar (digits with fraction and/or exponent). */
export function xaStdFlLitP(s: unknown): unknown {
  const n = al_len(s);
  const c0 = ((n > 0n) ? al_at(s, 0n) : 0n);
  const i1 = ((al_equal(c0, 45n) || al_equal(c0, 43n)) ? 1n : 0n);
  const e1 = xaStdF64ScanDigits(s, i1, n);
  if (al_equal(e1, i1)) {
    return null;
  } else {
    const dot = (al_bool((e1 < n)) && al_equal(al_at(s, e1), 46n));
    const e2 = (al_truthy(dot) ? xaStdF64ScanDigits(s, (e1 + 1n), n) : e1);
    if ((al_truthy(dot) && al_equal(e2, (e1 + 1n)))) {
      return null;
    } else {
      const e3 = xaStdFlExpEnd(s, e2, n);
      return (al_equal(e3, n) ? (al_truthy(dot) ? dot : al_bool((e3 > e2))) : null);
    }
  }
}

/** Folds up to 18 ASCII decimal digits directly from s[idx..end) without slicing; returns -1 on any non-digit. */
export function xaStdParseFixnum(s: string, idx: bigint, end: bigint, acc: bigint): bigint {
  if ((idx >= end)) {
    return acc;
  } else {
    const d = al_wrap((al_at(s, idx) - 48n));
    if (((d >= 0n) && (d <= 9n))) {
      return xaStdParseFixnum(s, al_wrap((idx + 1n)), end, al_wrap((al_wrap((acc * 10n)) + d)));
    } else {
      return -1n;
    }
  }
}

/** Converts an atom span with zero heap allocation for t, nil, +, -, and <=18-digit fixnums. */
export function xaStdParseAtom(s: unknown, idx: unknown, end: unknown, cc: unknown): unknown {
  const n = al_wrap((end - idx));
  if (((cc >= 48n) && (cc <= 57n))) {
    if ((n === 1n)) {
      return al_wrap((cc - 48n));
    } else if ((n <= 18n)) {
      const v = xaStdParseFixnum(s, al_wrap((idx + 1n)), end, al_wrap((cc - 48n)));
      if ((v >= 0n)) {
        return v;
      } else {
        const text = al_sub(s, idx, end);
        if (al_truthy(xaStdFlLitP(text))) {
          return xaStdF64Parse(text);
        } else {
          return stringToSymbol(text);
        }
      }
    } else {
      const text = al_sub(s, idx, end);
      if (al_truthy(xaStdIsIntStr(text))) {
        return al_int(text);
      } else if (al_truthy(xaStdFlLitP(text))) {
        return xaStdF64Parse(text);
      } else {
        return stringToSymbol(text);
      }
    }
  } else if ((cc === 45n)) {
    if ((n === 1n)) {
      return sym("-");
    } else if ((n <= 19n)) {
      const v = xaStdParseFixnum(s, al_wrap((idx + 1n)), end, 0n);
      if ((v >= 0n)) {
        return al_wrap((0n - v));
      } else {
        const text = al_sub(s, idx, end);
        if (al_truthy(xaStdFlLitP(text))) {
          return xaStdF64Parse(text);
        } else {
          return stringToSymbol(text);
        }
      }
    } else {
      const text = al_sub(s, idx, end);
      if (al_truthy(xaStdIsIntStr(text))) {
        return al_int(text);
      } else if (al_truthy(xaStdFlLitP(text))) {
        return xaStdF64Parse(text);
      } else {
        return stringToSymbol(text);
      }
    }
  } else if (((n === 1n) && ((cc === 116n) || (cc === 84n)))) {
    return true;
  } else if (((n === 3n) &&
    ((cc === 110n) || (cc === 78n)) &&
    al_truthy((() => {
      const c1 = al_at(s, al_wrap((idx + 1n)));
      const c2 = al_at(s, al_wrap((idx + 2n)));
      return (
        (al_bool((c1 === 105n)) || al_bool((c1 === 73n))) &&
        (al_bool((c2 === 108n)) || al_bool((c2 === 76n)))
      );
    })()))) {
    return null;
  } else if ((cc === 43n)) {
    if ((n === 1n)) {
      return sym("+");
    } else {
      const text = al_sub(s, idx, end);
      if (al_truthy(xaStdFlLitP(text))) {
        return xaStdF64Parse(text);
      } else {
        return stringToSymbol(text);
      }
    }
  } else if (((n === 1n) && (cc === 46n))) {
    return xaStdDotMarker();
  } else {
    return stringToSymbol(al_sub(s, idx, end));
  }
}

/** Wraps a datum in accumulated reader-prefix symbols (quote/quasiquote/unquote*) from innermost out. */
export function xaStdWrapQuotes(val: unknown, pfxs: unknown): unknown {
  if ((pfxs === null)) {
    return val;
  } else {
    return xaStdWrapQuotes([head(pfxs), val], tail(pfxs));
  }
}

/**
 * A bare unescaped "." token is read as the dotted-pair marker: an f64 NaN, a value no other token can produce (there is
 * no NaN literal). Where it is not the penultimate item of a list it turns back into the symbol '.; the quoted token
 * |.| and (quote .) are ordinary symbols and never mark a dot.
 */
export function xaStdDotMarker(): unknown {
  return (f64(0n) / f64(0n));
}

/** Identifies the NaN dotted-pair sentinel via x != x (unique because NaN has no reader literal). */
export function xaStdDotP(x: unknown): unknown {
  if (f64p(x)) {
    return al_bool((!(x === x)));
  } else {
    return null;
  }
}

/** Restores a dotted-pair sentinel to the ordinary symbol '. when not acting as a cons separator. */
export function xaStdUndot(x: unknown): unknown {
  if (al_truthy(xaStdDotP(x))) {
    return sym(".");
  } else {
    return x;
  }
}

/** Reverses accumulated frame elements into forward order while turning any stray dot sentinels into '. */
export function xaStdFixDots(ritems: unknown, acc: unknown): unknown {
  if ((ritems === null)) {
    return acc;
  } else {
    return xaStdFixDots(tail(ritems), cons(xaStdUndot(head(ritems)), acc));
  }
}

/** Folds reversed head items onto an explicit dotted tail while normalizing any stray dot sentinels. */
export function xaStdBuildListRev(ritems: unknown, acc: unknown): unknown {
  if ((ritems === null)) {
    return acc;
  } else {
    return xaStdBuildListRev(tail(ritems), cons(xaStdUndot(head(ritems)), acc));
  }
}

/** Checks whether a reversed frame has >= 3 items with a bare dot sentinel in penultimate position. */
export function xaStdDotPenultP(ritems: unknown): unknown {
  return (
    pairp(ritems)
      ? (pairp(tail(ritems)) ? (pairp(tail(tail(ritems))) ? xaStdDotP(nth(1n, ritems)) : null) : null)
      : null
  );
}

/** Closes a (...) frame into a dotted pair list when penultimate is a bare dot, else a proper list. */
export function xaStdCloseList(ritems: unknown): unknown {
  if (al_truthy(xaStdDotPenultP(ritems))) {
    return xaStdBuildListRev(tail(tail(ritems)), xaStdUndot(head(ritems)));
  } else {
    return xaStdFixDots(ritems, null);
  }
}

/** Closes a vector after the caller has rejected dotted-pair syntax. */
export function xaStdCloseVec(items: readonly unknown[]): unknown {
  return vec(...(xaStdFixDots(items, null)));
}

/** Constructs the active frame's value: dot-free frames use native reverse directly without scanning for sentinels. */
export function xaStdCloseFrame(kind: bigint, items: readonly unknown[]): unknown {
  if ((kind === 1n)) {
    return reverse(items);
  } else if ((kind === 2n)) {
    return vec(...reverse(items));
  } else if ((kind === 5n)) {
    return xaStdCloseList(items);
  } else {
    return xaStdCloseVec(items);
  }
}

/** Finalizes the top-level frame or reports an unmatched opening delimiter or prefix. */
export function xaStdParseEnd(items: unknown, pfx: unknown, parents: unknown): [string, unknown] {
  if (((!(parents === null)) || (!(pfx === null)))) {
    return [sym("err"), "Unclosed '(' or '#(' or dangling quote"];
  } else {
    return [sym("ok"), xaStdFixDots(items, null)];
  }
}

/** Wraps pending prefixes and adds a non-dot value to the current frame (kept for bootstrap stdlib parity). */
export function xaStdAttach(val: unknown, s: string, idx: bigint, n: bigint, items: unknown, pfx: unknown, kind: bigint, parents: unknown): [string, unknown] {
  const v = ((pfx === null) ? val : xaStdWrapQuotes(val, pfx));
  return xaStdParseLoop(s, idx, n, cons(v, items), null, kind, parents);
}

/** Closes the active frame (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack). */
export function xaStdParseRparen(s: string, idx: bigint, n: bigint, items: unknown, pfx: unknown, kind: bigint, parents: unknown): [string, unknown] {
  if ((parents === null)) {
    return xaStdTokLoop(s, idx, n, "Unexpected ')'");
  } else if ((!(pfx === null))) {
    return xaStdTokLoop(s, idx, n, "Dangling quote before ')'");
  } else if (((kind === 6n) && al_truthy(xaStdDotPenultP(items)))) {
    return xaStdTokLoop(s, idx, n, "Dotted pair syntax not allowed inside vector literal");
  } else {
    const val = xaStdCloseFrame(kind, items);
    const parent = head(parents);
    const head_2 = head(parent);
    const ppfx = tail(parent);
    const v = ((ppfx === null) ? val : xaStdWrapQuotes(val, ppfx));
    return xaStdParseLoop(s, idx, n, cons(v, tail(head_2)), null, head(head_2), tail(parents));
  }
}

/** Reads an escaped string or symbol (kept for bootstrap stdlib parity; inlined in xa-std-parse-loop for O(1) Wasm stack). */
export function xaStdParseDelimited(s: string, idx: bigint, n: bigint, items: unknown, pfx: unknown, kind: bigint, parents: unknown, cc: bigint): [string, unknown] {
  const [nidx, sv]: [bigint | null, string] = xaStdReadDelimited(s, idx, n, cc);
  if ((nidx === null)) {
    return [sym("err"), sv];
  } else {
    const val = ((cc === 124n) ? stringToSymbol(sv) : sv);
    const v = ((pfx === null) ? val : xaStdWrapQuotes(val, pfx));
    return xaStdParseLoop(s, nidx, n, cons(v, items), null, kind, parents);
  }
}

/**
 * Reads directly into reversed frame elements; bit 2 of kind marks frames containing a bare '.' sentinel.
 * Strictly self-tail-recursive so Wasm32 `--wasm-no-tail-call` parses arbitrarily large inputs in O(1) stack.
 */
export function xaStdParseLoop(s: string, idx: bigint, n: bigint, items: unknown, pfx: unknown, kind: bigint, parents: unknown): [string, unknown] {
  const idx_2 = xaStdSkipWs(s, idx, n);
  if ((idx_2 >= n)) {
    if (((parents === null) && (pfx === null) && (kind === 0n))) {
      return [sym("ok"), reverse(items)];
    } else {
      return xaStdParseEnd(items, pfx, parents);
    }
  } else {
    const cc = al_at(s, idx_2);
    const next = al_wrap((idx_2 + 1n));
    if ((cc === 40n)) {
      return xaStdParseLoop(s, next, n, null, null, 1n, cons(cons(cons(kind, items), pfx), parents));
    } else if ((cc === 41n)) {
      if ((parents === null)) {
        return xaStdTokLoop(s, next, n, "Unexpected ')'");
      } else if ((!(pfx === null))) {
        return xaStdTokLoop(s, next, n, "Dangling quote before ')'");
      } else if (((kind === 6n) && al_truthy(xaStdDotPenultP(items)))) {
        return xaStdTokLoop(s, next, n, "Dotted pair syntax not allowed inside vector literal");
      } else {
        const val = xaStdCloseFrame(kind, items);
        const parent = head(parents);
        const head_2 = head(parent);
        const ppfx = tail(parent);
        const v = ((ppfx === null) ? val : xaStdWrapQuotes(val, ppfx));
        return xaStdParseLoop(s, next, n, cons(v, tail(head_2)), null, head(head_2), tail(parents));
      }
    } else if ((cc === 59n)) {
      return xaStdParseLoop(s, xaStdSkipComment(s, next, n), n, items, pfx, kind, parents);
    } else if (((cc === 35n) && (next < n) && (al_at(s, next) === 40n))) {
      return xaStdParseLoop(s, al_wrap((next + 1n)), n, null, null, 2n, cons(cons(cons(kind, items), pfx), parents));
    } else if ((cc === 39n)) {
      return xaStdParseLoop(s, next, n, items, cons(sym("quote"), pfx), kind, parents);
    } else if ((cc === 96n)) {
      return xaStdParseLoop(s, next, n, items, cons(sym("quasiquote"), pfx), kind, parents);
    } else if ((cc === 44n)) {
      if (((next < n) && (al_at(s, next) === 64n))) {
        return xaStdParseLoop(s, al_wrap((next + 1n)), n, items, cons(sym("unquote-splicing"), pfx), kind, parents);
      } else {
        return xaStdParseLoop(s, next, n, items, cons(sym("unquote"), pfx), kind, parents);
      }
    } else if (((cc === 34n) || (cc === 124n))) {
      const [nidx, sv]: [bigint | null, string] = xaStdReadDelimited(s, next, n, cc);
      if ((nidx === null)) {
        return [sym("err"), sv];
      } else {
        const val = ((cc === 124n) ? stringToSymbol(sv) : sv);
        const v = ((pfx === null) ? val : xaStdWrapQuotes(val, pfx));
        return xaStdParseLoop(s, nidx, n, cons(v, items), null, kind, parents);
      }
    } else {
      const end = xaStdScanAtom(s, next, n);
      if (((end === next) && (cc === 46n))) {
        if ((pfx === null)) {
          return xaStdParseLoop(s, end, n, cons(xaStdDotMarker(), items), null, (kind | 4n), parents);
        } else {
          return xaStdParseLoop(s, end, n, cons(xaStdWrapQuotes(sym("."), pfx), items), null, kind, parents);
        }
      } else {
        const val = xaStdParseAtom(s, idx_2, end, cc);
        const v = ((pfx === null) ? val : xaStdWrapQuotes(val, pfx));
        return xaStdParseLoop(s, end, n, cons(v, items), null, kind, parents);
      }
    }
  }
}

/** Pure shared reader core, skipping a line-0 shebang and returning #(ok forms) or #(err msg). */
export function xaStdParseLispTry(src: unknown): [string, unknown] {
  const n = al_len(src);
  const start = (((n >= 2n) && al_truthy(stringEqAt(src, 0n, "#!"))) ? xaStdTokComment(src, 2n, n) : 0n);
  return xaStdParseLoop(src, start, n, null, null, 0n, null);
}

/** Tail-recursive Lisp reader that raises the shared reader's syntax diagnostic. */
export function xaStdParseLisp(src: unknown): readonly unknown[] {
  const r = xaStdParseLispTry(src);
  if (al_eq(al_vec_ref(r, 0n), sym("ok"))) {
    return al_vec_ref(r, 1n);
  } else {
    throw new Error(al_vec_ref(r, 1n));
  }
}

/**
 * ---- Symbol printing: |bars| only when the plain name would not read back as the same symbol ----
 * A plain symbol prints as its name. A name that is empty, "nil", integer-like (xa-std-is-int-str), float-like (xa-std-fl-lit-p), ".",
 * starts with "#", or contains whitespace / ( ) ; ' " ` , | \ prints as |name| with "|" and "\" escaped
 * as \| and \\ (every other byte raw). Both readers read |...| (at the start of a token) as that symbol.
 * Tests whether a byte requires bar quoting, using the same delimiter set as the reader.
 */
export function xaStdSymBadChar(cc: unknown): unknown {
  return al_or(xaStdIsDelim(cc), () => (al_bool((cc === 124n)) || al_bool((cc === 92n))));
}

/** Scans a symbol's bytes to detect any character that forces |...| bar-quoting. */
export function xaStdSymScan(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaStdSymBadChar(al_at(s, i)))) {
    return true;
  } else {
    return xaStdSymScan(s, (i + 1n), n);
  }
}

/** Decides whether a symbol must print with bars to round-trip as a symbol. */
export function xaStdSymNeedsBar(s: unknown): unknown {
  const n = al_len(s);
  const cc = ((n === 0n) ? 0n : al_at(s, 0n));
  return (
    (n === 0n)
      ? true
      : (
        (cc === 35n)
          ? true
          : (
            ((cc === 46n) && (n === 1n))
              ? true
              : (
                al_equal(s, "nil")
                  ? true
                  : al_or(
                    (
                      ((cc === 45n) || (cc === 43n) || ((cc >= 48n) && (cc <= 57n)))
                        ? al_or(xaStdIsIntStr(s), () => xaStdFlLitP(s))
                        : null
                    ),
                    () => xaStdSymScan(s, 0n, n)
                  )
              )
          )
      )
  );
}

/** Scans ahead inside a bar-quoted symbol name to the next '|' or '\' requiring a backslash escape. */
export function xaStdSymBarRun(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return i;
  } else {
    const cc = al_at(s, i);
    if ((al_equal(cc, 124n) || al_equal(cc, 92n))) {
      return i;
    } else {
      return xaStdSymBarRun(s, (i + 1n), n);
    }
  }
}

/** Wraps a symbol name in |...| while escaping only '|' and '\' and slicing plain spans verbatim. */
export function xaStdSymBarEsc(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  const e = xaStdSymBarRun(s, i, n);
  const acc2 = ((e > i) ? cons(al_sub(s, i, e), acc) : acc);
  if ((e >= n)) {
    return xaStdJoinRev(cons("|", acc2));
  } else {
    return xaStdSymBarEsc(s, (e + 1n), n, cons((al_equal(al_at(s, e), 124n) ? "\\|" : "\\\\"), acc2));
  }
}

/** Returns a symbol's round-trip-safe printed form, bar-quoting only when plain syntax would misparse. */
export function xaStdSymRepr(s: unknown): unknown {
  if (al_truthy(xaStdSymNeedsBar(s))) {
    return xaStdSymBarEsc(s, 0n, al_len(s), ["|"]);
  } else {
    return s;
  }
}

/**
 * ---- exact big-integer helper for the f64 parser fallback (f64 -> text is native: Ryu in the runtime, rt_ryu) ----
 * Tail-recursive exponentiation by squaring for exact BigInt powers of 2 and 10.
 */
export function xaStdPow(b: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else if (al_equal(al_mod(n, 2n), 1n)) {
    return xaStdPow((b * b), al_div(n, 2n), (acc * b));
  } else {
    return xaStdPow((b * b), al_div(n, 2n), acc);
  }
}

/** Returns exact 2^64 as an f64 for 64-bit exponent steps in xa-std-f64-ldexp. */
export function xaStdFTwo64(): unknown {
  return (f64(4294967296n) * f64(4294967296n));
}

/**
 * ---- string -> f64, correctly rounded (nearest, ties to even): the exact fallback of the f64 parser. The runtime's fast
 * path handles <= 15 digits with |exponent| <= 22; everything else goes to the native Eisel-Lemire (rt_el_scan), which
 * hands the rare undecided cases (subnormals, values within rounding distance of a halfway point) here through the
 * hook xfn___xa_f64_parse ----
 * Computes the bit-length of a positive integer one bit at a time once below 2^64.
 */
export function xaStdBitlenLo(n: unknown, acc: unknown): unknown {
  if ((n < 1n)) {
    return acc;
  } else {
    return xaStdBitlenLo(al_div(n, 2n), (acc + 1n));
  }
}

/** Computes exact BigInt bit-length in 64-bit chunks before falling through to xa-std-bitlen-lo. */
export function xaStdBitlen(n: unknown, acc: unknown, p64: unknown): unknown {
  if ((n >= p64)) {
    return xaStdBitlen(al_div(n, p64), (acc + 64n), p64);
  } else {
    return xaStdBitlenLo(n, acc);
  }
}

/** Scales an exact ratio (num/den) by 2^k, shifting numerator for k >= 0 or denominator for k < 0. */
export function xaStdNdScaled(num: unknown, den: unknown, k: bigint): [unknown, unknown] {
  if ((k >= 0n)) {
    return [(num * xaStdPow(2n, k, 1n)), den];
  } else {
    return [num, (den * xaStdPow(2n, (0n - k), 1n))];
  }
}

/** Multiplies an f64 by 2^(-k) using exact power-of-two steps (2^64 and 2) without introducing rounding error. */
export function xaStdF64Ldexp(x: unknown, k: unknown): unknown {
  if ((k >= 64n)) {
    return xaStdF64Ldexp((x / xaStdFTwo64()), (k - 64n));
  } else if ((k >= 1n)) {
    return xaStdF64Ldexp((x / f64(2n)), (k - 1n));
  } else if ((k <= -64n)) {
    return xaStdF64Ldexp((x * xaStdFTwo64()), (k + 64n));
  } else if ((k <= -1n)) {
    return xaStdF64Ldexp((x * f64(2n)), (k + 1n));
  } else {
    return x;
  }
}

/** Scales the rounded 53-bit significand q by 2^(-k) and applies sign, overflowing to +-inf past 2^1024. */
export function xaStdF64Build(q: unknown, k: unknown, neg: unknown): unknown {
  const x = (((xaStdBitlenLo(q, 0n) - k) > 1024n) ? f64("inf") : xaStdF64Ldexp(f64(q), k));
  if (al_truthy(neg)) {
    return (x * f64(-1n));
  } else {
    return x;
  }
}

/** Rounds exact scaled ratio (num/den)*2^k via IEEE-754 nearest-even before assembling the f64. */
export function xaStdF64Round(num: unknown, den: unknown, k: bigint, neg: unknown): unknown {
  const [nn, dd] = xaStdNdScaled(num, den, k);
  const q = al_div(nn, dd);
  const r2 = (al_mod(nn, dd) * 2n);
  return xaStdF64Build(((r2 > dd) ? (q + 1n) : ((r2 < dd) ? q : (al_equal(al_mod(q, 2n), 1n) ? (q + 1n) : q))), k, neg);
}

/** Picks the binary shift placing num/den into the 53-bit normal significand band (clamping at subnormal 1074). */
export function xaStdF64FromRatio(num: unknown, den: unknown, neg: unknown): unknown {
  const p64 = xaStdPow(2n, 64n, 1n);
  const k0 = (52n - (xaStdBitlen(num, 0n, p64) - xaStdBitlen(den, 0n, p64)));
  const [nn, dd] = xaStdNdScaled(num, den, k0);
  const k1 = ((al_div(nn, dd) < 4503599627370496n) ? (k0 + 1n) : k0);
  return xaStdF64Round(num, den, ((k1 > 1074n) ? 1074n : k1), neg);
}

/** Converts decimal d * 10^e to f64, short-circuiting guaranteed overflow/underflow before exact BigInt scaling. */
export function xaStdF64Conv(d: unknown, e: unknown, l: unknown, neg: unknown): unknown {
  if ((((l - 1n) + e) >= 309n)) {
    if (al_truthy(neg)) {
      return f64("-inf");
    } else {
      return f64("inf");
    }
  } else if (((l + e) <= -326n)) {
    if (al_truthy(neg)) {
      return (f64(0n) * f64(-1n));
    } else {
      return f64(0n);
    }
  } else if ((e >= 0n)) {
    return xaStdF64FromRatio((d * xaStdPow(10n, e, 1n)), 1n, neg);
  } else {
    return xaStdF64FromRatio(d, xaStdPow(10n, (0n - e), 1n), neg);
  }
}

/** Advances past leading ASCII whitespace before parsing an f64 string. */
export function xaStdF64Skipws(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if ((al_equal(c, 32n) || al_equal(c, 9n) || al_equal(c, 10n) || al_equal(c, 13n))) {
      return xaStdF64Skipws(s, (i + 1n), n);
    } else {
      return i;
    }
  }
}

/** Scans a maximal contiguous run of ASCII decimal digits and returns the stopping index. */
export function xaStdF64ScanDigits(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaStdF64ScanDigits(s, (i + 1n), n);
    } else {
      return i;
    }
  }
}

/** Parses an unsigned exponent, saturating past 10^14 to avoid huge BigInt exponents while preserving overflow/underflow. */
export function xaStdF64ExpVal(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaStdF64ExpVal(s, (i + 1n), n, ((acc > 100000000000000n) ? acc : ((acc * 10n) + (c - 48n))));
    } else {
      return acc;
    }
  }
}

/** Parses an optional signed [eE][+-]?DIGITS exponent suffix, returning 0 if absent. */
export function xaStdF64Exp(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && (al_equal(al_at(s, i), 101n) || al_equal(al_at(s, i), 69n)))) {
    const c = (((i + 1n) < n) ? al_at(s, (i + 1n)) : 0n);
    if (al_equal(c, 45n)) {
      return (0n - xaStdF64ExpVal(s, (i + 2n), n, 0n));
    } else if (al_equal(c, 43n)) {
      return xaStdF64ExpVal(s, (i + 2n), n, 0n);
    } else {
      return xaStdF64ExpVal(s, (i + 1n), n, 0n);
    }
  } else {
    return 0n;
  }
}

/** Advances past leading '0' characters in the concatenated decimal significand. */
export function xaStdF64Lead0(s: unknown, i: unknown, n: unknown): unknown {
  if (((i < n) && al_equal(al_at(s, i), 48n))) {
    return xaStdF64Lead0(s, (i + 1n), n);
  } else {
    return i;
  }
}

/** Checks whether any truncated trailing digit is nonzero to compute the sticky rounding digit. */
export function xaStdF64AnyNz(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(al_at(s, i), 48n)) {
    return xaStdF64AnyNz(s, (i + 1n), n);
  } else {
    return true;
  }
}

/** Normalizes decimal significand digits (preserving -0.0) and truncates past 800 digits with a sticky digit. */
export function xaStdF64FromDigits(all: unknown, f: unknown, ex: unknown, neg: unknown): unknown {
  const nl = al_len(all);
  const z = xaStdF64Lead0(all, 0n, nl);
  if ((z >= nl)) {
    if (al_truthy(neg)) {
      return (f64(0n) * f64(-1n));
    } else {
      return f64(0n);
    }
  } else {
    const sig = (nl - z);
    if ((sig > 800n)) {
      const d = al_int((al_sub(all, z, (z + 800n)) + (al_truthy(xaStdF64AnyNz(all, (z + 800n), nl)) ? "1" : "0")));
      return xaStdF64Conv(d, ((ex - f) + (sig - 801n)), 801n, neg);
    } else {
      return xaStdF64Conv(al_int(al_sub(all, z, nl)), (ex - f), sig, neg);
    }
  }
}

/** Exact round-to-nearest-even decimal string to f64 parser backing parse-lisp and runtime hook xfn___xa_f64_parse. */
export function xaStdF64Parse(s: unknown): unknown {
  const n = al_len(s);
  const i0 = xaStdF64Skipws(s, 0n, n);
  const c0 = ((i0 < n) ? al_at(s, i0) : 0n);
  const i1 = ((al_equal(c0, 45n) || al_equal(c0, 43n)) ? (i0 + 1n) : i0);
  const e1 = xaStdF64ScanDigits(s, i1, n);
  const dot = (al_bool((e1 < n)) && al_equal(al_at(s, e1), 46n));
  const e2 = (al_truthy(dot) ? xaStdF64ScanDigits(s, (e1 + 1n), n) : e1);
  const fs = (al_truthy(dot) ? al_sub(s, (e1 + 1n), e2) : "");
  return xaStdF64FromDigits((al_sub(s, i1, e1) + fs), al_len(fs), xaStdF64Exp(s, e2, n), (al_equal(c0, 45n) && (al_bool((e1 > i1)) || al_bool((e2 > (e1 + 1n))))));
}

/** Maps a 4-bit nibble (0..15) to its lowercase hex digit for JSON \u00xx escapes. */
export function xaStdJxHex(d: unknown): unknown {
  return al_sub("0123456789abcdef", d, al_wrap((d + 1n)));
}

/** Encodes a single byte as a JSON \u00xx escape sequence. */
export function xaStdJxU00(c: unknown): unknown {
  return ("\\u00" + (xaStdJxHex((c >> 4n)) + xaStdJxHex((c & 15n))));
}

/** Tests whether byte i is a valid UTF-8 continuation byte (0x80..0xBF). */
export function xaStdJxCont(s: unknown, i: unknown, n: unknown): unknown {
  if ((i < n)) {
    const b = al_at(s, i);
    return (al_bool((b >= 128n)) && al_bool((b < 192n)));
  } else {
    return null;
  }
}

/** Checks that byte i is in bounds and within [lo, hi] for UTF-8 boundary validation. */
export function xaStdJxIn(s: unknown, i: unknown, n: unknown, lo: unknown, hi: unknown): unknown {
  if ((i < n)) {
    const b = al_at(s, i);
    return (al_bool((b >= lo)) && al_bool((b <= hi)));
  } else {
    return null;
  }
}

/** Validates a 4-byte UTF-8 sequence (0xF0..0xF4), rejecting overlong encodings and > U+10FFFF. */
export function xaStdJxSeq4(s: unknown, i: unknown, n: unknown, c: unknown): unknown {
  return (
    al_truthy(((c === 240n) ? xaStdJxIn(s, al_wrap((i + 1n)), n, 144n, 191n) : ((c === 244n) ? xaStdJxIn(s, al_wrap((i + 1n)), n, 128n, 143n) : xaStdJxCont(s, al_wrap((i + 1n)), n))))
      ? (al_truthy(xaStdJxCont(s, al_wrap((i + 2n)), n)) ? xaStdJxCont(s, al_wrap((i + 3n)), n) : null)
      : null
  );
}

/** Validates a 3-byte UTF-8 sequence (0xE0..0xEF), rejecting overlong encodings and UTF-16 surrogates. */
export function xaStdJxSeq3(s: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if ((c === 224n)) {
    return (
      al_truthy(xaStdJxIn(s, al_wrap((i + 1n)), n, 160n, 191n))
        ? xaStdJxCont(s, al_wrap((i + 2n)), n)
        : null
    );
  } else if ((c === 237n)) {
    return (
      al_truthy(xaStdJxIn(s, al_wrap((i + 1n)), n, 128n, 159n))
        ? xaStdJxCont(s, al_wrap((i + 2n)), n)
        : null
    );
  } else {
    return (al_truthy(xaStdJxCont(s, al_wrap((i + 1n)), n)) ? xaStdJxCont(s, al_wrap((i + 2n)), n) : null);
  }
}

/** Returns the byte width (2, 3, or 4) of a valid multi-byte UTF-8 sequence at i, or 0 if invalid. */
export function xaStdJxSeq(s: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if (((c >= 194n) && (c <= 223n))) {
    if (al_truthy(xaStdJxCont(s, al_wrap((i + 1n)), n))) {
      return 2n;
    } else {
      return 0n;
    }
  } else if (((c >= 224n) && (c <= 239n))) {
    if (al_truthy(xaStdJxSeq3(s, i, n, c))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if (((c >= 240n) && (c <= 244n) && al_truthy(xaStdJxSeq4(s, i, n, c)))) {
    return 4n;
  } else {
    return 0n;
  }
}

/** Escapes JSON-special ASCII bytes and control characters (< 0x20) while passing printable ASCII raw. */
export function xaStdJxAscii(s: unknown, i: unknown, c: unknown): unknown {
  if ((c === 34n)) {
    return "\\\"";
  } else if ((c === 92n)) {
    return "\\\\";
  } else if ((c === 10n)) {
    return "\\n";
  } else if ((c === 13n)) {
    return "\\r";
  } else if ((c === 9n)) {
    return "\\t";
  } else if ((c < 32n)) {
    return xaStdJxU00(c);
  } else {
    return al_sub(s, i, al_wrap((i + 1n)));
  }
}

/** Scans a run of ordinary ASCII for the compiler's JSON writer, outside the embedded stdlib interface. */
export function xaJsonAsciiEnd(s: string, i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c < 32n) || (c >= 128n) || (c === 34n) || (c === 92n))) {
      return i;
    } else {
      return xaJsonAsciiEnd(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Walks string bytes, preserving valid multi-byte UTF-8 and escaping control or invalid bytes as \u00xx. */
export function xaStdJxLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaStdJoinRev(acc);
  } else {
    const c = al_at(s, i);
    if (((c >= 32n) && (c < 128n) && (!(c === 34n)) && (!(c === 92n)))) {
      const end = xaJsonAsciiEnd(s, al_wrap((i + 1n)), n);
      return xaStdJxLoop(s, end, n, cons(al_sub(s, i, end), acc));
    } else if ((c < 128n)) {
      return xaStdJxLoop(s, al_wrap((i + 1n)), n, cons(xaStdJxAscii(s, i, c), acc));
    } else {
      const k = xaStdJxSeq(s, i, n, c);
      if ((k > 0n)) {
        return xaStdJxLoop(s, al_wrap((i + k)), n, cons(al_sub(s, i, al_wrap((i + k))), acc));
      } else {
        return xaStdJxLoop(s, al_wrap((i + 1n)), n, cons(xaStdJxU00(c), acc));
      }
    }
  }
}

/** Serializes an Alien string as a double-quoted, UTF-8-safe JSON string literal. */
export function xaStdJsonStr(s: unknown): unknown {
  return ("\"" + (xaStdJxLoop(s, 0n, al_len(s), null) + "\""));
}

/**
 * --- map-keys canonical order -------------------------------------------------------------------------------------
 * (map-keys m) hands the raw HAMT key list (whose order depends on the per-process hash seed) to xa-std-sort-keys
 * through the runtime hook xfn___xa_sort_keys. Canonical order: integers (fixnum/BigInt, numeric), f64 (numeric,
 * -0.0 before +0.0, NaN last), strings (bytewise), symbols (by name, bytewise), nil, pairs (car then cdr), vectors
 * (length, then elements), maps (size, then sorted key list, then values in that key order), slices (bytes), i64-vecs
 * (length, then elements), f64-vecs (11), f32-vecs (12), i32-vecs (13), u8-vecs (14) by kind rank, length, then
 * elements, and every other handle (pids, futures, closures) at rank 10 by printed form. Note: pure Lisp here has no
 * f64->bits builtin, so distinct NaN payloads and closures with identical printed forms tie; Stage-0 VM orders f64/NaN
 * ties by raw IEEE bits and handle ties by stable per-object ID.
 * Identifies an f64-vec by its "#<f64-vec:" printed prefix where no dedicated Lisp predicate exists.
 */
export function xaStdF64vNameP(s: unknown): unknown {
  if ((al_len(s) >= 10n)) {
    return al_equal(al_sub(s, 0n, 10n), "#<f64-vec:");
  } else {
    return null;
  }
}

/** Classifies remaining types without fast predicates (slices, packed typed vectors, handles, f64) via format-sexp. */
export function xaStdKrTail(v: unknown): unknown {
  const s = formatSexp(v);
  const c = al_at(s, 0n);
  const n = al_len(s);
  if ((c === 34n)) {
    return 8n;
  } else if ((c === 35n)) {
    if (al_truthy(xaStdF64vNameP(s))) {
      return 11n;
    } else if (((n >= 10n) && al_equal(al_sub(s, 0n, 10n), "#<f32-vec:"))) {
      return 12n;
    } else if (((n >= 10n) && al_equal(al_sub(s, 0n, 10n), "#<i32-vec:"))) {
      return 13n;
    } else if (((n >= 9n) && al_equal(al_sub(s, 0n, 9n), "#<u8-vec:"))) {
      return 14n;
    } else {
      return 10n;
    }
  } else {
    return 1n;
  }
}

/** Assigns each Alien value its canonical type rank (0..14) for deterministic map-keys ordering. */
export function xaStdKr(v: unknown): unknown {
  if (stringp(v)) {
    return 2n;
  } else if (numberp(v)) {
    return 0n;
  } else if (symbolp(v)) {
    return 3n;
  } else if ((v === null)) {
    return 4n;
  } else if (pairp(v)) {
    return 5n;
  } else if (vecp(v)) {
    return 6n;
  } else if (mapp(v)) {
    return 7n;
  } else if (Array.isArray(v)) {
    return 9n;
  } else {
    return xaStdKrTail(v);
  }
}

/** Three-way numeric comparator (-1, 0, 1) for exact integers (fixnums and BigInts). */
export function xaStdCmpNum(a: unknown, b: unknown): unknown {
  if ((a < b)) {
    return -1n;
  } else if ((a > b)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Total three-way f64 order placing -0.0 before +0.0 (via reciprocal sign) and NaN last. */
export function xaStdCmpF64(a: unknown, b: unknown): unknown {
  if ((a < b)) {
    return -1n;
  } else if ((a > b)) {
    return 1n;
  } else if ((a === b)) {
    if ((a === f64(0n))) {
      const ra = (f64(1n) / a);
      const rb = (f64(1n) / b);
      if ((ra < rb)) {
        return -1n;
      } else if ((ra > rb)) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  } else if ((a === a)) {
    return -1n;
  } else if ((b === b)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Tail-recursive unsigned bytewise comparison over [i, lim), returning -1, 1, or 0 on tie. */
export function xaStdCmpStrLoop(a: unknown, b: unknown, i: unknown, lim: unknown): unknown {
  if ((i >= lim)) {
    return 0n;
  } else {
    const d = al_wrap((al_at(a, i) - al_at(b, i)));
    if ((d === 0n)) {
      return xaStdCmpStrLoop(a, b, al_wrap((i + 1n)), lim);
    } else if ((d < 0n)) {
      return -1n;
    } else {
      return 1n;
    }
  }
}

/** Stage-0 prefix comparator stub delegating to bytewise xa-std-cmp-str-loop (embedded stdlib uses bytes-u32-at). */
export function xaStdCmpStrU32(a: unknown, b: unknown, i: unknown, lim: unknown): unknown {
  return xaStdCmpStrLoop(a, b, i, lim);
}

/** Unsigned bytewise three-way string comparator with eq and byte-0 fast paths. */
export function xaStdCmpStr(a: unknown, b: unknown): unknown {
  if (al_eq(a, b)) {
    return 0n;
  } else {
    const na = al_len(a);
    const nb = al_len(b);
    if ((na > 0n)) {
      if ((nb > 0n)) {
        const d0 = al_wrap((al_at(a, 0n) - al_at(b, 0n)));
        if ((d0 === 0n)) {
          const lim = ((na < nb) ? na : nb);
          const c = ((lim >= 5n) ? xaStdCmpStrU32(a, b, 1n, lim) : xaStdCmpStrLoop(a, b, 1n, lim));
          if ((c === 0n)) {
            if ((na < nb)) {
              return -1n;
            } else if ((na > nb)) {
              return 1n;
            } else {
              return 0n;
            }
          } else {
            return c;
          }
        } else if ((d0 < 0n)) {
          return -1n;
        } else {
          return 1n;
        }
      } else {
        return 1n;
      }
    } else if ((nb === 0n)) {
      return 0n;
    } else {
      return -1n;
    }
  }
}

/** Element-wise integer comparator for equal-length packed integer vectors (i64/i32/u8-vec). */
export function xaStdPkLoop(r: unknown, a: unknown, b: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return 0n;
  } else {
    const va = ((r === 9n) ? al_vec_ref(a, i) : al_at(a, i));
    const vb = ((r === 9n) ? al_vec_ref(b, i) : al_at(b, i));
    const c = xaStdCmpNum(va, vb);
    if ((c === 0n)) {
      return xaStdPkLoop(r, a, b, al_wrap((i + 1n)), n);
    } else {
      return c;
    }
  }
}

/** Compares packed integer vectors by length first, then element-wise. */
export function xaStdPkCmp(r: unknown, a: unknown, b: unknown): unknown {
  const la = ((r === 9n) ? al_len(a) : al_len(a));
  const lb = ((r === 9n) ? al_len(b) : al_len(b));
  if ((la < lb)) {
    return -1n;
  } else if ((la > lb)) {
    return 1n;
  } else {
    return xaStdPkLoop(r, a, b, 0n, la);
  }
}

/** Dispatches same-rank comparisons for atomic ranks (int, f64, str, symbol name, nil). */
export function xaStdAtomCmp(r: unknown, a: unknown, b: unknown): unknown {
  if ((r === 2n)) {
    return xaStdCmpStr(a, b);
  } else if ((r === 0n)) {
    return xaStdCmpNum(a, b);
  } else if ((r === 3n)) {
    return xaStdCmpStr(al_str(a), al_str(b));
  } else if ((r === 1n)) {
    return xaStdCmpF64(a, b);
  } else {
    return 0n;
  }
}

/** Pushes paired vector elements in reverse index order onto the worklist so index 0 compares first. */
export function xaStdPushElems(a: unknown, b: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaStdPushElems(a, b, al_wrap((i - 1n)), cons(cons(al_vec_ref(a, i), al_vec_ref(b, i)), acc));
  }
}

/** Collects map values aligned with its sorted key list for canonical map-to-map comparison. */
export function xaStdMapVals(m: unknown, ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    return xaStdMapVals(m, tail(ks), cons((m.get(head(ks)) ?? null), acc));
  }
}

/** Compares two vectors by length first, then schedules element pairs on the comparison stack. */
export function xaStdKcmpVec(a: unknown, b: unknown, la: unknown, lb: unknown, rest: unknown): unknown {
  if ((la < lb)) {
    return -1n;
  } else if ((la > lb)) {
    return 1n;
  } else {
    return xaStdKcmpLoop(xaStdPushElems(a, b, al_wrap((la - 1n)), rest));
  }
}

/** Compares two maps by size, then by sorted key lists, then by values in that canonical key order. */
export function xaStdKcmpMap(a: unknown, b: unknown, rest: unknown): unknown {
  const la = al_len(a);
  const lb = al_len(b);
  if ((la < lb)) {
    return -1n;
  } else if ((la > lb)) {
    return 1n;
  } else {
    const ka = mapKeys(a);
    const kb = mapKeys(b);
    return xaStdKcmpLoop(cons(cons(ka, kb), cons(cons(xaStdMapVals(a, ka, null), xaStdMapVals(b, kb, null)), rest)));
  }
}

/** Element-wise total f64 comparator for equal-length packed float vectors (f64/f32-vec). */
export function xaStdFvLoop(r: unknown, a: unknown, b: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return 0n;
  } else {
    const va = ((r === 11n) ? al_vec_ref(a, i) : al_at(a, i));
    const vb = ((r === 11n) ? al_vec_ref(b, i) : al_at(b, i));
    const c = xaStdCmpF64(va, vb);
    if ((c === 0n)) {
      return xaStdFvLoop(r, a, b, al_wrap((i + 1n)), n);
    } else {
      return c;
    }
  }
}

/** Compares packed float vectors by length first, then element-wise via xa-std-cmp-f64. */
export function xaStdFvCmp(r: unknown, a: unknown, b: unknown): unknown {
  const la = ((r === 11n) ? al_len(a) : al_len(a));
  const lb = ((r === 11n) ? al_len(b) : al_len(b));
  if ((la < lb)) {
    return -1n;
  } else if ((la > lb)) {
    return 1n;
  } else {
    return xaStdFvLoop(r, a, b, 0n, la);
  }
}

/** Compares packed numeric vectors, slices, and opaque handles, continuing the stack on ties. */
export function xaStdKcmpRaw(r: unknown, a: unknown, b: unknown, rest: unknown): unknown {
  const c = (((r === 9n) || (r === 13n) || (r === 14n)) ? xaStdPkCmp(r, a, b) : (((r === 11n) || (r === 12n)) ? xaStdFvCmp(r, a, b) : xaStdCmpStr(al_str(a), al_str(b))));
  if ((c === 0n)) {
    return xaStdKcmpLoop(rest);
  } else {
    return c;
  }
}

/** Expands same-rank compound keys (pair, vec, map) onto the worklist or delegates to xa-std-kcmp-raw. */
export function xaStdKcmpStep(r: unknown, a: unknown, b: unknown, rest: unknown): unknown {
  if ((r === 5n)) {
    return xaStdKcmpLoop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rest)));
  } else if ((r === 6n)) {
    return xaStdKcmpVec(a, b, al_len(a), al_len(b), rest);
  } else if ((r === 7n)) {
    return xaStdKcmpMap(a, b, rest);
  } else {
    return xaStdKcmpRaw(r, a, b, rest);
  }
}

/** Iterative worklist comparator over (a . b) pairs preventing stack overflow on deeply nested keys. */
export function xaStdKcmpLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return 0n;
  } else {
    const pr = head(stk);
    const a = head(pr);
    const b = tail(pr);
    if ((stringp(a) && stringp(b))) {
      const c = xaStdCmpStr(a, b);
      if ((c === 0n)) {
        return xaStdKcmpLoop(tail(stk));
      } else {
        return c;
      }
    } else {
      const ra = xaStdKr(a);
      const rb = xaStdKr(b);
      if ((ra < rb)) {
        return -1n;
      } else if ((ra > rb)) {
        return 1n;
      } else if ((ra < 5n)) {
        const c = xaStdAtomCmp(ra, a, b);
        if ((c === 0n)) {
          return xaStdKcmpLoop(tail(stk));
        } else {
          return c;
        }
      } else {
        return xaStdKcmpStep(ra, a, b, tail(stk));
      }
    }
  }
}

/**
 * Each key is classified once (decorated as (rank aux . key), aux = the printed/raw bytes or the number to compare) so the
 * merge sort never re-classifies or re-prints a key; only nested elements of compound keys go through xa-std-kr.
 */
export function xaStdDeco(k: unknown): unknown {
  const r = xaStdKr(k);
  return cons(
    r,
    cons(((r === 3n) ? al_str(k) : ((r === 8n) ? al_str(k) : ((r === 10n) ? al_str(k) : k))), k)
  );
}

/** Dispatches using the ranks already computed when decorating the keys. */
export function xaStdDcmpAux(r: bigint, x: unknown, y: unknown): bigint {
  const a = head(tail(x));
  const b = head(tail(y));
  if (((r === 2n) || (r === 3n) || (r === 8n) || (r === 10n))) {
    return xaStdCmpStr(a, b);
  } else if ((r === 0n)) {
    return xaStdCmpNum(a, b);
  } else if ((r === 1n)) {
    return xaStdCmpF64(a, b);
  } else if ((r === 4n)) {
    return 0n;
  } else {
    return xaStdKcmpStep(r, a, b, null);
  }
}

/** Three-way comparator on (rank aux . key) tuples comparing rank before delegating to xa-std-dcmp-aux. */
export function xaStdDcmp(x: unknown, y: unknown): unknown {
  const rx = head(x);
  const ry = head(y);
  if ((rx < ry)) {
    return -1n;
  } else if ((rx > ry)) {
    return 1n;
  } else {
    return xaStdDcmpAux(rx, x, y);
  }
}

/**
 * Bottom-up merge sort over runs. Runs alternate direction every pass: merging ascending runs while consing yields
 * descending runs and vice versa, so no per-pass reverse is needed (dir is 1 for ascending runs, -1 for descending).
 * Tail-recursively reverses the remaining elements of a merge run onto the accumulator.
 */
export function xaStdMsRevOnto(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaStdMsRevOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Merges two sorted runs of direction dir (1 asc / -1 desc) into one reversed-direction run without extra reversing. */
export function xaStdMsMerge(a: unknown, b: unknown, acc: unknown, dir: unknown): unknown {
  if ((a === null)) {
    return xaStdMsRevOnto(b, acc);
  } else if ((b === null)) {
    return xaStdMsRevOnto(a, acc);
  } else if (al_truthy((() => {
    const c = xaStdDcmp(head(a), head(b));
    if ((dir === 1n)) {
      return al_bool((c <= 0n));
    } else {
      return al_bool((c >= 0n));
    }
  })())) {
    return xaStdMsMerge(tail(a), b, cons(head(a), acc), dir);
  } else {
    return xaStdMsMerge(a, tail(b), cons(head(b), acc), dir);
  }
}

/** Merges adjacent pairs of runs in one bottom-up pass, reversing any odd trailing run to match the flipped direction. */
export function xaStdMsPass(runs: unknown, dir: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else if ((tail(runs) === null)) {
    return cons(reverse(head(runs)), acc);
  } else {
    return xaStdMsPass(tail(tail(runs)), dir, cons(xaStdMsMerge(head(runs), head(tail(runs)), null, dir), acc));
  }
}

/** Strips (rank aux . key) decoration while reversing a descending run into final ascending order. */
export function xaStdUndecoRev(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaStdUndecoRev(tail(xs), cons(tail(tail(head(xs))), acc));
  }
}

/** Iterates alternating-direction bottom-up merge passes until one run remains, then undecorates to ascending order. */
export function xaStdMsLoop(runs: unknown, dir: unknown): unknown {
  if ((tail(runs) === null)) {
    return xaStdUndecoRev(((dir === 1n) ? reverse(head(runs)) : head(runs)), null);
  } else {
    return xaStdMsLoop(xaStdMsPass(runs, dir, null), al_wrap((0n - dir)));
  }
}

/** Initializes tiny decorated sorts with singleton runs in the original reversed order. */
export function xaStdMsSingles(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaStdMsSingles(tail(ks), cons(cons(xaStdDeco(head(ks)), null), acc));
  }
}

/** Seeds the decorated sort after its first merge pass, preserving that pass's tie order. */
export function xaStdMsPairs(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const tail_2 = tail(ks);
    const a = xaStdDeco(head(ks));
    const b = xaStdDeco(head(tail_2));
    const run = ((xaStdDcmp(b, a) <= 0n) ? [a, b] : [b, a]);
    return xaStdMsPairs(tail(tail_2), cons(run, acc));
  }
}

/** With an odd count, the first merge pass would leave the original first key as a singleton. */
export function xaStdSortDecorated(ks: unknown): unknown {
  const runs = (
    ((al_len(ks) & 1n) === 0n)
      ? xaStdMsPairs(ks, null)
      : xaStdMsPairs(tail(ks), [[xaStdDeco(head(ks))]])
  );
  return xaStdMsLoop(runs, -1n);
}

/** Tests whether every key in ks is a string so map-keys can use the undecorated string fast path. */
export function xaStdAllStrP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (stringp(head(xs))) {
    return xaStdAllStrP(tail(xs));
  } else {
    return null;
  }
}

/** Sorts a 2-key list directly with zero allocations when already ordered and no decoration overhead. */
export function xaStdSort2(a: unknown, b: unknown, ks: unknown): unknown {
  if ((stringp(a) && stringp(b))) {
    if ((xaStdCmpStr(a, b) <= 0n)) {
      return ks;
    } else {
      return cons(b, cons(a, null));
    }
  } else if ((numberp(a) && numberp(b))) {
    if ((a <= b)) {
      return ks;
    } else {
      return cons(b, cons(a, null));
    }
  } else if ((xaStdKcmpLoop(cons(cons(a, b), null)) <= 0n)) {
    return ks;
  } else {
    return cons(b, cons(a, null));
  }
}

/** Sorts 3 string keys ascending with 2-3 comparisons; returns ks unallocated when already sorted. */
export function xaStdSort3Str(a: unknown, b: unknown, c: unknown, ks: unknown): unknown {
  if ((xaStdCmpStr(a, b) <= 0n)) {
    if ((xaStdCmpStr(b, c) <= 0n)) {
      return ks;
    } else if ((xaStdCmpStr(a, c) <= 0n)) {
      return cons(a, cons(c, cons(b, null)));
    } else {
      return cons(c, cons(a, cons(b, null)));
    }
  } else if ((xaStdCmpStr(a, c) <= 0n)) {
    return cons(b, cons(a, cons(c, null)));
  } else if ((xaStdCmpStr(b, c) <= 0n)) {
    return cons(b, cons(c, cons(a, null)));
  } else {
    return cons(c, cons(b, cons(a, null)));
  }
}

/** Sorts 3 string keys descending into 3 cons cells for zero-reverse merge in the 7-key fast path. */
export function xaStdSort3StrDesc(a: unknown, b: unknown, c: unknown): unknown {
  if ((xaStdCmpStr(a, b) <= 0n)) {
    if ((xaStdCmpStr(b, c) <= 0n)) {
      return cons(c, cons(b, cons(a, null)));
    } else if ((xaStdCmpStr(a, c) <= 0n)) {
      return cons(b, cons(c, cons(a, null)));
    } else {
      return cons(b, cons(a, cons(c, null)));
    }
  } else if ((xaStdCmpStr(a, c) <= 0n)) {
    return cons(c, cons(a, cons(b, null)));
  } else if ((xaStdCmpStr(b, c) <= 0n)) {
    return cons(a, cons(c, cons(b, null)));
  } else {
    return cons(a, cons(b, cons(c, null)));
  }
}

/** Sorts 4 string keys ascending with 4-5 comparisons and exactly 4 cons cells. */
export function xaStdSort4Str(a: unknown, b: unknown, c: unknown, d: unknown): unknown {
  const ab = al_bool((xaStdCmpStr(a, b) <= 0n));
  const lo1 = (al_truthy(ab) ? a : b);
  const hi1 = (al_truthy(ab) ? b : a);
  const cd = al_bool((xaStdCmpStr(c, d) <= 0n));
  const lo2 = (al_truthy(cd) ? c : d);
  const hi2 = (al_truthy(cd) ? d : c);
  if ((xaStdCmpStr(lo1, lo2) <= 0n)) {
    if ((xaStdCmpStr(hi1, lo2) <= 0n)) {
      return cons(lo1, cons(hi1, cons(lo2, cons(hi2, null))));
    } else if ((xaStdCmpStr(hi1, hi2) <= 0n)) {
      return cons(lo1, cons(lo2, cons(hi1, cons(hi2, null))));
    } else {
      return cons(lo1, cons(lo2, cons(hi2, cons(hi1, null))));
    }
  } else if ((xaStdCmpStr(hi2, lo1) <= 0n)) {
    return cons(lo2, cons(hi2, cons(lo1, cons(hi1, null))));
  } else if ((xaStdCmpStr(hi2, hi1) <= 0n)) {
    return cons(lo2, cons(lo1, cons(hi2, cons(hi1, null))));
  } else {
    return cons(lo2, cons(lo1, cons(hi1, cons(hi2, null))));
  }
}

/** Sorts 4 string keys descending so merging two descending runs yields ascending order with zero reverse. */
export function xaStdSort4StrDesc(a: unknown, b: unknown, c: unknown, d: unknown): unknown {
  const ab = al_bool((xaStdCmpStr(a, b) <= 0n));
  const lo1 = (al_truthy(ab) ? a : b);
  const hi1 = (al_truthy(ab) ? b : a);
  const cd = al_bool((xaStdCmpStr(c, d) <= 0n));
  const lo2 = (al_truthy(cd) ? c : d);
  const hi2 = (al_truthy(cd) ? d : c);
  if ((xaStdCmpStr(lo1, lo2) <= 0n)) {
    if ((xaStdCmpStr(hi1, lo2) <= 0n)) {
      return cons(hi2, cons(lo2, cons(hi1, cons(lo1, null))));
    } else if ((xaStdCmpStr(hi1, hi2) <= 0n)) {
      return cons(hi2, cons(hi1, cons(lo2, cons(lo1, null))));
    } else {
      return cons(hi1, cons(hi2, cons(lo2, cons(lo1, null))));
    }
  } else if ((xaStdCmpStr(hi2, lo1) <= 0n)) {
    return cons(hi1, cons(lo1, cons(hi2, cons(lo2, null))));
  } else if ((xaStdCmpStr(hi2, hi1) <= 0n)) {
    return cons(hi1, cons(hi2, cons(lo1, cons(lo2, null))));
  } else {
    return cons(hi2, cons(hi1, cons(lo1, cons(lo2, null))));
  }
}

/** Merges two ascending string runs into one descending run onto acc without decoration. */
export function xaStdSmsMergeAsc(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaStdMsRevOnto(b, acc);
  } else if ((b === null)) {
    return xaStdMsRevOnto(a, acc);
  } else if ((xaStdCmpStr(head(a), head(b)) <= 0n)) {
    return xaStdSmsMergeAsc(tail(a), b, cons(head(a), acc));
  } else {
    return xaStdSmsMergeAsc(a, tail(b), cons(head(b), acc));
  }
}

/** Merges two descending string runs into one ascending run onto acc without decoration or final reverse. */
export function xaStdSmsMergeDesc(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaStdMsRevOnto(b, acc);
  } else if ((b === null)) {
    return xaStdMsRevOnto(a, acc);
  } else if ((xaStdCmpStr(head(a), head(b)) >= 0n)) {
    return xaStdSmsMergeDesc(tail(a), b, cons(head(a), acc));
  } else {
    return xaStdSmsMergeDesc(a, tail(b), cons(head(b), acc));
  }
}

/** Merges adjacent pairs of ascending string runs into descending runs in one bottom-up pass. */
export function xaStdSmsPassAsc(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else if ((tail(runs) === null)) {
    return cons(reverse(head(runs)), acc);
  } else {
    return xaStdSmsPassAsc(tail(tail(runs)), cons(xaStdSmsMergeAsc(head(runs), head(tail(runs)), null), acc));
  }
}

/** Merges adjacent pairs of descending string runs into ascending runs in one bottom-up pass. */
export function xaStdSmsPassDesc(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else if ((tail(runs) === null)) {
    return cons(reverse(head(runs)), acc);
  } else {
    return xaStdSmsPassDesc(tail(tail(runs)), cons(xaStdSmsMergeDesc(head(runs), head(tail(runs)), null), acc));
  }
}

/** Alternates ascending and descending undecorated string merge passes until one ascending run remains. */
export function xaStdSmsLoop(runs: unknown, asc: unknown): unknown {
  if ((tail(runs) === null)) {
    if (al_truthy(asc)) {
      return head(runs);
    } else {
      return reverse(head(runs));
    }
  } else if (al_truthy(asc)) {
    return xaStdSmsLoop(xaStdSmsPassAsc(runs, null), null);
  } else {
    return xaStdSmsLoop(xaStdSmsPassDesc(runs, null), true);
  }
}

/** Chunks a string key list into pre-sorted ascending 4-element runs to skip the first two merge passes. */
export function xaStdSmsRuns4(ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const a = head(ks);
    const t1 = tail(ks);
    if ((t1 === null)) {
      return cons(ks, acc);
    } else {
      const b = head(t1);
      const t2 = tail(t1);
      if ((t2 === null)) {
        return cons(((xaStdCmpStr(a, b) <= 0n) ? ks : cons(b, cons(a, null))), acc);
      } else {
        const c = head(t2);
        const t3 = tail(t2);
        if ((t3 === null)) {
          return cons(xaStdSort3Str(a, b, c, ks), acc);
        } else {
          return xaStdSmsRuns4(tail(t3), cons(xaStdSort4Str(a, b, c, head(t3)), acc));
        }
      }
    }
  }
}

/** Sorts an all-string key list of length >= 5 using zero-reverse 2-run merge for 5..8 keys and 4-run merge sort above. */
export function xaStdSortStrKeys(a: unknown, b: unknown, c: unknown, d: unknown, r4: unknown): unknown {
  const e = head(r4);
  const t5 = tail(r4);
  if ((t5 === null)) {
    return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), r4, null);
  } else {
    const f = head(t5);
    const t6 = tail(t5);
    if ((t6 === null)) {
      return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), ((xaStdCmpStr(e, f) >= 0n) ? r4 : cons(f, cons(e, null))), null);
    } else {
      const g = head(t6);
      const t7 = tail(t6);
      if ((t7 === null)) {
        return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), xaStdSort3StrDesc(e, f, g), null);
      } else if ((tail(t7) === null)) {
        return xaStdSmsMergeDesc(xaStdSort4StrDesc(a, b, c, d), xaStdSort4StrDesc(e, f, g, head(t7)), null);
      } else {
        return xaStdSmsLoop(xaStdSmsRuns4(r4, cons(xaStdSort4Str(a, b, c, d), null)), true);
      }
    }
  }
}

/** Compares two pairs directly with eq and string fast paths before falling back to the iterative worklist. */
export function xaStdCmpPair(a: unknown, b: unknown): unknown {
  if (al_eq(a, b)) {
    return 0n;
  } else {
    const ah = head(a);
    const bh = head(b);
    if (al_eq(ah, bh)) {
      const at = tail(a);
      const bt = tail(b);
      if (al_eq(at, bt)) {
        return 0n;
      } else if ((stringp(at) && stringp(bt))) {
        return xaStdCmpStr(at, bt);
      } else {
        return xaStdKcmpLoop(cons(cons(at, bt), null));
      }
    } else if ((stringp(ah) && stringp(bh))) {
      const c = xaStdCmpStr(ah, bh);
      if ((c === 0n)) {
        return xaStdKcmpLoop(cons(cons(tail(a), tail(b)), null));
      } else {
        return c;
      }
    } else {
      return xaStdKcmpLoop(cons(cons(ah, bh), cons(cons(tail(a), tail(b)), null)));
    }
  }
}

/** Compares equal-length vectors from index i with eq and string fast paths, falling back to the iterative worklist. */
export function xaStdCmpVecAt(a: unknown, b: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return 0n;
  } else {
    const av = al_vec_ref(a, i);
    const bv = al_vec_ref(b, i);
    const next = al_wrap((i + 1n));
    if (al_eq(av, bv)) {
      return xaStdCmpVecAt(a, b, next, n);
    } else if ((stringp(av) && stringp(bv))) {
      const c = xaStdCmpStr(av, bv);
      if ((c === 0n)) {
        return xaStdCmpVecAt(a, b, next, n);
      } else {
        return c;
      }
    } else {
      return xaStdKcmpLoop(xaStdPushElems(a, b, al_wrap((n - 1n)), null));
    }
  }
}

/** Compares two vectors directly by length then elements without rank decoration overhead. */
export function xaStdCmpVec(a: unknown, b: unknown): unknown {
  if (al_eq(a, b)) {
    return 0n;
  } else {
    const la = al_len(a);
    const lb = al_len(b);
    if ((la < lb)) {
      return -1n;
    } else if ((la > lb)) {
      return 1n;
    } else {
      return xaStdCmpVecAt(a, b, 0n, la);
    }
  }
}

/** Merges two same-rank undecorated runs of direction dir (1 asc / -1 desc) into a reversed-direction run. */
export function xaStdRmsMerge(r: unknown, a: unknown, b: unknown, acc: unknown, dir: unknown): unknown {
  if ((a === null)) {
    return xaStdMsRevOnto(b, acc);
  } else if ((b === null)) {
    return xaStdMsRevOnto(a, acc);
  } else if (al_truthy((() => {
    const c = ((r === 5n) ? xaStdCmpPair(head(a), head(b)) : ((r === 6n) ? xaStdCmpVec(head(a), head(b)) : ((r === 0n) ? xaStdCmpNum(head(a), head(b)) : xaStdCmpF64(head(a), head(b)))));
    if ((dir === 1n)) {
      return al_bool((c <= 0n));
    } else {
      return al_bool((c >= 0n));
    }
  })())) {
    return xaStdRmsMerge(r, tail(a), b, cons(head(a), acc), dir);
  } else {
    return xaStdRmsMerge(r, a, tail(b), cons(head(b), acc), dir);
  }
}

/** Merges adjacent pairs of undecorated same-rank runs in one bottom-up pass. */
export function xaStdRmsPass(r: unknown, runs: unknown, dir: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else if ((tail(runs) === null)) {
    return cons(reverse(head(runs)), acc);
  } else {
    return xaStdRmsPass(r, tail(tail(runs)), dir, cons(xaStdRmsMerge(r, head(runs), head(tail(runs)), null, dir), acc));
  }
}

/** Alternates bottom-up merge passes over same-rank runs until one ascending list remains. */
export function xaStdRmsLoop(r: unknown, runs: unknown, dir: unknown): unknown {
  if ((tail(runs) === null)) {
    if ((dir === 1n)) {
      return head(runs);
    } else {
      return reverse(head(runs));
    }
  } else {
    return xaStdRmsLoop(r, xaStdRmsPass(r, runs, dir, null), al_wrap((0n - dir)));
  }
}

/** Pairs raw keys into descending 2-element runs to skip pass 1 of undecorated same-rank merge sort. */
export function xaStdRmsPairs(r: unknown, ks: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const a = head(ks);
    const t1 = tail(ks);
    if ((t1 === null)) {
      return cons(ks, acc);
    } else {
      const b = head(t1);
      const c = ((r === 5n) ? xaStdCmpPair(a, b) : ((r === 6n) ? xaStdCmpVec(a, b) : ((r === 0n) ? xaStdCmpNum(a, b) : xaStdCmpF64(a, b))));
      return xaStdRmsPairs(r, tail(t1), cons(((c <= 0n) ? [b, a] : [a, b]), acc));
    }
  }
}

/** Sorts a homogeneous same-rank bucket without allocating decoration tuples. */
export function xaStdSortRank(r: unknown, ks: unknown): unknown {
  if (((ks === null) || (tail(ks) === null))) {
    return ks;
  } else {
    return xaStdRmsLoop(r, xaStdRmsPairs(r, ks, null), -1n);
  }
}

/** Concatenates two sorted rank buckets without copying when either side is empty. */
export function xaStdCatBucket(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else {
    return append(a, b);
  }
}

/** Partitions mixed keys by canonical type rank in one pass, sorts each non-empty bucket undecorated, and joins them. */
export function xaStdBucketLoop(ks: unknown, b0: unknown, b1: unknown, b2: unknown, b3: unknown, b4: unknown, b5: unknown, b6: unknown, b7: unknown): unknown {
  if ((ks === null)) {
    const __th_1 = (((b7 === null) || (tail(b7) === null)) ? b7 : xaStdSortDecorated(b7));
    const __th_2 = xaStdCatBucket(xaStdSortRank(6n, b6), __th_1);
    const __th_3 = xaStdCatBucket(xaStdSortRank(5n, b5), __th_2);
    const __th_4 = xaStdCatBucket(b4, __th_3);
    const __th_5 = xaStdCatBucket((((b3 === null) || (tail(b3) === null)) ? b3 : xaStdSortDecorated(b3)), __th_4);
    const __th_6 = xaStdCatBucket(xaStdSortKeys(b2), __th_5);
    const __th_7 = xaStdCatBucket(xaStdSortRank(1n, b1), __th_6);
    return xaStdCatBucket(xaStdSortRank(0n, b0), __th_7);
  } else {
    const k = head(ks);
    const rest = tail(ks);
    if (stringp(k)) {
      return xaStdBucketLoop(rest, b0, b1, cons(k, b2), b3, b4, b5, b6, b7);
    } else if (numberp(k)) {
      return xaStdBucketLoop(rest, cons(k, b0), b1, b2, b3, b4, b5, b6, b7);
    } else if (symbolp(k)) {
      return xaStdBucketLoop(rest, b0, b1, b2, cons(k, b3), b4, b5, b6, b7);
    } else if (pairp(k)) {
      return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, cons(k, b5), b6, b7);
    } else if (vecp(k)) {
      return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, b5, cons(k, b6), b7);
    } else if ((k === null)) {
      return xaStdBucketLoop(rest, b0, b1, b2, b3, cons(k, b4), b5, b6, b7);
    } else if (f64p(k)) {
      return xaStdBucketLoop(rest, b0, cons(k, b1), b2, b3, b4, b5, b6, b7);
    } else {
      return xaStdBucketLoop(rest, b0, b1, b2, b3, b4, b5, b6, cons(k, b7));
    }
  }
}

/** Runtime hook (xfn___xa_sort_keys) sorting raw HAMT map-keys into deterministic canonical order. */
export function xaStdSortKeys(ks: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const t1 = tail(ks);
    if ((t1 === null)) {
      return ks;
    } else {
      const a = head(ks);
      const b = head(t1);
      const t2 = tail(t1);
      if ((t2 === null)) {
        return xaStdSort2(a, b, ks);
      } else {
        const c = head(t2);
        const t3 = tail(t2);
        if ((t3 === null)) {
          if ((stringp(a) && stringp(b) && stringp(c))) {
            return xaStdSort3Str(a, b, c, ks);
          } else {
            return xaStdBucketLoop(ks, null, null, null, null, null, null, null, null);
          }
        } else {
          const d = head(t3);
          const t4 = tail(t3);
          if ((t4 === null)) {
            if ((stringp(a) && stringp(b) && stringp(c) && stringp(d))) {
              return xaStdSort4Str(a, b, c, d);
            } else {
              return xaStdBucketLoop(ks, null, null, null, null, null, null, null, null);
            }
          } else if ((stringp(a) && stringp(b) && stringp(c) && stringp(d) && al_truthy(xaStdAllStrP(t4)))) {
            return xaStdSortStrKeys(a, b, c, d, t4);
          } else {
            return xaStdBucketLoop(ks, null, null, null, null, null, null, null, null);
          }
        }
      }
    }
  }
}

