// [Alien pure view (js) | 1017 fns, 0 structs | 84 effectful]
// effects: sys-exec=41, spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs, d) { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Hygienic 3-way language dispatch (evaluates lang once): py | js/ts | rust. */
// macro
function xarLangCase(lang, pyExpr, jsExpr, rsExpr) {
  return [sym("let"), [[sym("lang#"), lang]], [sym("if"), [sym("equal"), sym("lang#"), "py"], pyExpr, [sym("if"), [sym("or"), [sym("equal"), sym("lang#"), "js"], [sym("equal"), sym("lang#"), "ts"]], jsExpr, rsExpr]]];
}

/**
 * Discovered pure macro (via alien-fmt --discover-macros)
 * Two-way string-equality shorthand used across dispatch checks to avoid repeating `equal`.
 */
// macro
function xarStrEq2(x, a, b) {
  return [sym("or"), [sym("equal"), x, a], [sym("equal"), x, b]];
}

/** Hygienic multi-substring assertion helper (evaluates hay once). */
// macro
function xarHasAllIn(h, ...needles) {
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
function xarHasAll(hay, ...needles) {
  if ((needles === null)) {
    return [sym("progn"), hay, [sym("not"), null]];
  } else {
    return [sym("let"), [[sym("h#"), hay]], [sym("xar-has-all-in"), sym("h#"), ...needles]];
  }
}

/** Self-test parse-and-report wrapper (single-eval, 0-body safe). */
// macro
function xarWithParsed(label, formsVar, srcExpr, ...body) {
  const bforms = ((body === null) ? [null] : body);
  return [sym("let"), [[sym("lbl#"), label], [sym("pres#"), [sym("xar-parse-lisp"), srcExpr]]], [sym("if"), [sym("null"), [sym("car"), sym("pres#")]], [sym("xar-st-report"), sym("lbl#"), null, [sym("cdr"), sym("pres#")]], [sym("let"), [[formsVar, [sym("cdr"), sym("pres#")]]], ...bforms]]];
}

/** Write rendered py/js to temp dir, validate with python3/node, unlink, run body. */
// macro
function xarWithPyJsCheck(td, stem, pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, ...body) {
  const bforms = ((body === null) ? [null] : body);
  return [sym("let*"), [[sym("td#"), td], [sym("stem#"), stem], [sym("pyo#"), pyOut], [sym("jso#"), jsOut], [sym("pyp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".py"]]], [sym("jsp#"), [sym("xar-path-join"), sym("td#"), [sym("cat"), sym("stem#"), ".js"]]]], [sym("progn"), [sym("write-file"), sym("pyp#"), sym("pyo#")], [sym("write-file"), sym("jsp#"), sym("jso#")], [sym("bind"), [pyOk, pyErr], [sym("xar-validate-py"), sym("pyp#")], [sym("bind"), [jsOk, jsErr], [sym("xar-validate-js"), sym("jsp#")], [sym("progn"), [sym("xar-safe-unlink"), sym("pyp#")], [sym("xar-safe-unlink"), sym("jsp#")], ...bforms]]]]];
}

/** Shared type aliases for common renderer containers and pure higher-order callbacks. */
/** @typedef {readonly string[]} XarStrList */

/** @typedef {ReadonlyMap<string, boolean>} XarStrSet */

/** @typedef {ReadonlyMap<string, string>} XarStrMap */

/** @typedef {[boolean, unknown]} XarParseRes */

/** @template A, B @typedef {((a0: A) => B)} XarMapFn */

/** @template A @typedef {((a0: A) => boolean)} XarPred */

/** Write rendered output bytes directly to stdout (fd 1) without appending an extraneous trailing newline. */
/** @param {string} s @caps !io */
function xarWriteStdout(s) {
  if ((al_len(s) === 0n)) {
    return null;
  } else {
    return writeStdout(s);
  }
}

/** Write a diagnostic directly to stderr (fd 2), never falling back to stdout. */
/** @param {string} s @caps !io */
function xarWriteStderr(s) {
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
/** @param {string} msg @caps (!io !fs) @returns {bigint} */
function xarErr(msg) {
  xarWriteStderr(("alien-render: error: " + msg + "\n"));
  return 1n;
}

/**
 * Tail-recursive `rev-append` prepending reversed list elements onto an existing tail without stack
 * growth.
 */
/** @template A @param {readonly A[]} rxs */
function xarRevAppend(rxs, tail_2) {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xarRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Tail-recursive list concatenation built on `xar-rev-append` for pure-by-default stack safety. */
/** @template A @param {readonly A[]} xs @param {readonly A[]} ys @returns {readonly A[]} */
function xarAppendFast(xs, ys) {
  return xarRevAppend(reverse(xs), ys);
}

/** Tail-recursively apply a pure transform function to every element of a list. */
/** @template A, B @param {readonly A[]} xs @param {XarMapFn<A, B>} f @param {readonly B[]} acc @returns {readonly B[]} */
function xarMapListLoop(xs, f, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarMapListLoop(tail(xs), f, cons(f(head(xs)), acc));
  }
}

/** Map a pure checked function over a list preserving element order. */
/** @template A, B @param {readonly A[]} xs @param {XarMapFn<A, B>} f @returns {readonly B[]} */
function xarMapList(xs, f) {
  return xarMapListLoop(xs, f, null);
}

/** Check whether a pure predicate holds for every element of a list. */
/** @template A @param {readonly A[]} xs @param {XarPred<A>} pred @returns {boolean} */
function xarAllP(xs, pred) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xarAllP(tail(xs), pred);
  } else {
    return null;
  }
}

/**
 * Tail-recursive accumulator measuring a proper list's length, returning -1 if a dotted tail is
 * encountered.
 */
function xarProperListLenLoop(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xarProperListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Return the length of a proper list, or -1 for improper/dotted lists. */
function xarProperListLen(xs) {
  return xarProperListLenLoop(xs, 0n);
}

/** Predicate checking that a value is nil or a nil-terminated proper list. */
function xarProperListP(xs) {
  return al_bool((xarProperListLen(xs) >= 0n));
}

/** Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp. */
/** @caps !io */
function xarMsSince(t0) {
  const dt = (sysTimeNs() - t0);
  if ((dt < 0n)) {
    return 0n;
  } else {
    return al_div(dt, 1000000n);
  }
}

/** Format a nanosecond duration as rounded milliseconds with one decimal digit (e.g. `12.3`). */
function xarFormatMs(dtNs) {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Return true if a path exists on disk and is not a directory. */
/** @caps !fs-ro */
function xarRegularFileP(path) {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(al_truthy(nth(3n, st))))));
}

/** Unlink a temporary file only if the path is non-nil and refers to an existing regular file. */
/** @caps !fs */
function xarSafeUnlink(path) {
  if (((!(path === null)) && al_truthy(xarRegularFileP(path)))) {
    return sysUnlink(path);
  } else {
    return null;
  }
}

/** Join a directory prefix and child path with `/`, avoiding duplicate slashes. */
/** @param {string} dir @param {string} name @returns {string} */
function xarPathJoin(dir, name) {
  if ((al_len(dir) === 0n)) {
    return name;
  } else if ((al_at(dir, al_wrap((al_len(dir) - 1n))) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Tail-recursively count newline bytes in a buffer using SSE2 `bytes-find-byte`. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function xarCountLinesLoop(s, i, n, acc) {
  const hit = bytesFindByte(s, i, 10n);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xarCountLinesLoop(s, al_wrap((hit + 1n)), n, al_wrap((acc + 1n)));
  }
}

/** Count logical lines in a rendered source string, counting a final unterminated line as one. */
/** @param {string} s @returns {bigint} */
function xarCountLines(s) {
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
/** @param {string} hay @param {string} needle @returns {boolean} */
function xarStrContainsP(hay, needle) {
  if ((al_len(needle) === 0n)) {
    return true;
  } else {
    return al_bool((stringFind(hay, needle, 0n) >= 0n));
  }
}

/** Build a run of spaces in 8-space chunks for deep indentation levels beyond the precomputed cache. */
/** @param {bigint} n @param {XarStrList} acc @returns {string} */
function xarSpacesLoop(n, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 8n)) {
    return xarSpacesLoop(al_wrap((n - 8n)), cons("        ", acc));
  } else {
    return xarSpacesLoop(al_wrap((n - 1n)), cons(" ", acc));
  }
}

/** Return 4-space indentation for Python and Rust output, fast-pathing nesting depths 0..6. */
/** @param {bigint} lvl @returns {string} */
function xarIndent(lvl) {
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
/** @param {bigint} lvl @returns {string} */
function xarIndent2(lvl) {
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
/** @param {string} lang @param {bigint} lvl @returns {string} */
function xarLangIndent(lang, lvl) {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarIndent2(lvl);
  } else {
    return xarIndent(lvl);
  }
}

/** Return one indentation step string for any supported human target language. */
/** @param {string} lang @returns {string} */
function xarLangUnit(lang) {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return "  ";
  } else if (al_equal(lang, "go")) {
    return "\t";
  } else {
    return "    ";
  }
}

/** Tail-recursively prepend PAD after every non-trailing newline that is not followed by another newline. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {string} pad @param {bigint} seg @param {XarStrList} acc @returns {string} */
function xarIndentContLoop(s, i, n, pad, seg, acc) {
  const pos = stringFind(s, "\n", i);
  if ((pos < 0n)) {
    return bytesConcat(reverse(((seg < n) ? cons(al_sub(s, seg, n), acc) : acc)));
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
/** @param {string} s @param {string} pad @returns {string} */
function xarIndentCont(s, pad) {
  if (((al_len(pad) === 0n) || (stringFind(s, "\n", 0n) < 0n))) {
    return s;
  } else {
    return xarIndentContLoop(s, 0n, al_len(s), pad, 0n, null);
  }
}

/** Check whether a sequence of rendered items contains any newline or exceeds LIMIT columns on one line. */
/** @param {XarStrList} items @param {bigint} total @param {bigint} limit @returns {boolean} */
function xarListNeedsWrapP(items, total, limit) {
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
/** @param {XarStrList} items @param {string} unit @param {boolean} trail @param {XarStrList} acc @returns {string} */
function xarFmtDelimItemsLoop(items, unit, trail, acc) {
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
/** @param {string} open @param {string} close @param {XarStrList} items @param {string} unit @param {boolean} trail @param {bigint} limit @returns {string} */
function xarFmtDelim(open, close, items, unit, trail, limit) {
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
/** @param {XarStrList} parts @param {string} op @param {string} unit @param {boolean} first @param {XarStrList} acc @returns {string} */
function xarFmtBinChainLoop(parts, op, unit, first, acc) {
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
/** @param {XarStrList} parts @param {string} op @param {string} unit @param {bigint} limit @returns {string} */
function xarFmtBinChain(parts, op, unit, limit) {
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
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} inStr @param {boolean} esc @returns {boolean} */
function xarHasDepth0NlLoop(s, i, n, depth, inStr, esc) {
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
/** @param {string} c @returns {string} */
function xarWrapPyCond(c) {
  if ((stringFind(c, "\n", 0n) < 0n)) {
    return c;
  } else if (al_truthy(xarHasDepth0NlLoop(c, 0n, al_len(c), 0n, 0n, null))) {
    return ("(\n    " + xarIndentCont(c, "    ") + "\n)");
  } else {
    return c;
  }
}

/** Convert a 0..15 nibble into its lowercase ASCII hexadecimal byte. */
/** @param {bigint} v @returns {string} */
function xarHexNibble(v) {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Escape quotes, backslashes, and ASCII control bytes for double-quoted target string literals. */
/** @param {bigint} cc @returns {string} */
function xarEscapeCtrl(cc) {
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
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} seg @param {XarStrList} acc @returns {string} */
function xarEscapeStrLoop(s, i, n, seg, acc) {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(cons("\"", reverse(cons("\"", acc2))));
  } else {
    const cc = al_at(s, i);
    if (((cc === 34n) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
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
/** @param {string} s @returns {string} */
function xarEscapeStr(s) {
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
function xarContP(s, i, n, lo, hi) {
  return (al_bool((i < n)) && (al_bool((al_at(s, i) >= lo)) && al_bool((al_at(s, i) <= hi))));
}

/**
 * Return the valid UTF-8 sequence length (1..4) starting at the current offset, or 0 for
 * ill-formed/surrogate/overlong bytes.
 */
function xarUtf8SeqLen(s, i, n) {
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
function xarBadByteEsc(c, lang) {
  if (al_equal(lang, "rust")) {
    return "\\u{FFFD}";
  } else {
    return ("\\udc" + xarHexNibble(((c >> 4n) & 15n)) + xarHexNibble((c & 15n)));
  }
}

/** SWAR fast-path scanning 4 bytes at a time with `0x80808080` to skip pure-ASCII spans in string literals. */
function xarAsciiScan4(s, i, lim) {
  if ((i > lim)) {
    return i;
  } else if (((bytesU32At(s, i) & 2155905152n) === 0n)) {
    return xarAsciiScan4(s, al_wrap((i + 4n)), lim);
  } else {
    return i;
  }
}

/** Find the first non-ASCII byte (>= 128) at or after `i` by combining 4-byte SWAR scanning with a scalar tail scan. */
function xarFindNonAscii(s, i, n) {
  const i0 = xarAsciiScan4(s, i, al_wrap((n - 4n)));
  return xarFindNonAsciiTail(s, i0, n);
}

/** Finish scanning for a byte >= 128 one byte at a time after `xar-ascii-scan4` stops at a high bit or the final <4 bytes. */
function xarFindNonAsciiTail(s, i, n) {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) >= 128n)) {
    return i;
  } else {
    return xarFindNonAsciiTail(s, al_wrap((i + 1n)), n);
  }
}

/** Tail-recursively pass valid UTF-8 spans through verbatim while escaping every ill-formed byte. */
function xarFixBytesLoop(s, i, n, seg, lang, acc) {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(((n > seg) ? cons(al_sub(s, seg, n), acc) : acc)));
    }
  } else {
    const c = al_at(s, i);
    if ((c < 128n)) {
      return xarFixBytesLoop(s, xarFindNonAscii(s, al_wrap((i + 1n)), n), n, seg, lang, acc);
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarFixBytesLoop(s, al_wrap((i + k)), n, seg, lang, acc);
      } else {
        return xarFixBytesLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), lang, cons(xarBadByteEsc(c, lang), ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
      }
    }
  }
}

/** Sanitize rendered target source so every non-UTF-8 byte becomes a valid host escape sequence. */
function xarFixBytes(s, lang) {
  const n = al_len(s);
  const p = xarFindNonAscii(s, 0n, n);
  if ((p >= n)) {
    return s;
  } else {
    return xarFixBytesLoop(s, p, n, 0n, lang, null);
  }
}

/** Tail-recursively populate a unique map-backed membership set from a list of keys. */
/** @template A @param {readonly A[]} xs @param {ReadonlyMap<A, boolean>} m @unique m: (!map a bool), -> (!map a bool) @returns {ReadonlyMap<A, boolean>} */
function xarListToSetLoop(xs, m) {
  if ((xs === null)) {
    return m;
  } else {
    return xarListToSetLoop(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Convert a list of keys into an O(1)-lookup map set. */
/** @template A @param {readonly A[]} xs @returns {ReadonlyMap<A, boolean>} */
function xarListToSet(xs) {
  return xarListToSetLoop(xs, new Map());
}

/** Tail-recursively copy vector elements from back to front into a cons list. */
/** @template A @param {readonly A[]} v @param {bigint} i @param {readonly A[]} acc @returns {readonly A[]} */
function xarVecToListLoop(v, i, acc) {
  if ((i < 0n)) {
    return acc;
  } else {
    return xarVecToListLoop(v, al_wrap((i - 1n)), cons(al_at(v, i), acc));
  }
}

/** Convert a vector into a proper list preserving element order. */
/** @template A @param {readonly A[]} v @returns {readonly A[]} */
function xarVecToList(v) {
  return xarVecToListLoop(v, al_wrap((al_len(v) - 1n)), null);
}

/**
 * Collapse whitespace (including UTF-8 U+2028/U+2029) and truncate to 120 bytes for `--annotate`
 * comments.
 */
function xarCompactStrLoop(s, i, n, seg, acc, lastWs) {
  if (((i >= n) || (i >= 120n))) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    const out = (((acc === null) && (seg === 0n) && (i >= n)) ? s : bytesConcat(reverse(acc2)));
    if ((i < n)) {
      return (out + "...");
    } else {
      return out;
    }
  } else {
    const cc = al_at(s, i);
    if (((cc === 226n) &&
      (al_wrap((i + 2n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 128n) &&
      ((al_at(s, al_wrap((i + 2n))) === 168n) || (al_at(s, al_wrap((i + 2n))) === 169n)))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      if (al_truthy(lastWs)) {
        return xarCompactStrLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), acc2, true);
      } else {
        return xarCompactStrLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), cons(" ", acc2), true);
      }
    } else if (((cc === 10n) || (cc === 13n) || (cc === 9n) || (cc === 32n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      if (al_truthy(lastWs)) {
        return xarCompactStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc2, true);
      } else {
        return xarCompactStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(" ", acc2), true);
      }
    } else {
      return xarCompactStrLoop(s, al_wrap((i + 1n)), n, seg, acc, null);
    }
  }
}

/**
 * Strip line breaks (including U+2028/U+2029) and break `* /` inside block comments so rendered
 * comments stay syntactically safe.
 */
function xarSanitizeCommentLoop(s, i, n, seg, isBlock, acc) {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
    }
  } else {
    const cc = al_at(s, i);
    if (((cc === 10n) || (cc === 13n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), isBlock, cons(" ", acc2));
    } else if (((cc === 226n) &&
      (al_wrap((i + 2n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 128n) &&
      ((al_at(s, al_wrap((i + 2n))) === 168n) || (al_at(s, al_wrap((i + 2n))) === 169n)))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 3n)), n, al_wrap((i + 3n)), isBlock, cons(" ", acc2));
    } else if ((al_truthy(isBlock) &&
      (cc === 42n) &&
      (al_wrap((i + 1n)) < n) &&
      (al_at(s, al_wrap((i + 1n))) === 47n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      return xarSanitizeCommentLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), isBlock, cons("* /", acc2));
    } else {
      return xarSanitizeCommentLoop(s, al_wrap((i + 1n)), n, seg, isBlock, acc);
    }
  }
}

/** Make arbitrary text safe to embed inside a single-line or block comment in any target language. */
function xarSanitizeComment(s, isBlock) {
  return xarSanitizeCommentLoop(s, 0n, al_len(s), 0n, isBlock, null);
}

/**
 * Format a single-line source annotation comment showing the original Alien S-expression for
 * `--annotate`.
 */
function xarAnnotateLine(form, lang) {
  const pfx = (al_equal(lang, "py") ? "# Alien: " : (al_equal(lang, "erl") ? "% Alien: " : (al_equal(lang, "compact") ? "; Alien: " : "// Alien: ")));
  const raw = formatSexp(form);
  const cmp = xarCompactStrLoop(raw, 0n, al_len(raw), 0n, null, null);
  return (pfx + cmp + "\n");
}

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
function xarSkipShebang(s, n) {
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
function xarSkipWs(s, idx, n) {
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

/** Decode a single backslash-escaped character inside an Alien string literal. */
function xarUnescChar(ncc, s, idx1) {
  switch (ncc) {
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
      return stringRef(s, idx1);
    }
  }
}

/** Slow-path string literal scanner handling backslash escapes after a `\` is encountered. */
function xarScanStrEsc(s, idx, n, segStart, acc) {
  if ((idx >= n)) {
    return cons(null, "unterminated string literal");
  } else {
    const cc = al_at(s, idx);
    if ((cc === 34n)) {
      const acc2 = ((idx > segStart) ? cons(al_sub(s, segStart, idx), acc) : acc);
      return cons(true, cons(al_wrap((idx + 1n)), bytesConcat(reverse(acc2))));
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      const acc2 = ((idx > segStart) ? cons(al_sub(s, segStart, idx), acc) : acc);
      const idx1 = al_wrap((idx + 1n));
      const rep = xarUnescChar(al_at(s, idx1), s, idx1);
      const nxt = al_wrap((idx + 2n));
      return xarScanStrEsc(s, nxt, n, nxt, cons(rep, acc2));
    } else {
      return xarScanStrEsc(s, al_wrap((idx + 1n)), n, segStart, acc);
    }
  }
}

/**
 * Locate the first backslash before a closing quote, or return -1 when the string needs no
 * unescaping.
 */
function xarFindBsBefore(s, idx, end) {
  if ((idx >= end)) {
    return -1n;
  } else if ((al_at(s, idx) === 92n)) {
    return idx;
  } else {
    return xarFindBsBefore(s, al_wrap((idx + 1n)), end);
  }
}

/** Fast-path string literal scanner that slices directly when no backslash precedes the closing quote. */
function xarScanStrFast(s, start, n) {
  const q = bytesFindByte(s, start, 34n);
  if ((q < 0n)) {
    return cons(null, "unterminated string literal");
  } else {
    const bs = xarFindBsBefore(s, start, q);
    if ((bs < 0n)) {
      return cons(true, cons(al_wrap((q + 1n)), al_sub(s, start, q)));
    } else {
      return xarScanStrEsc(s, bs, n, start, null);
    }
  }
}

/**
 * |...| raw-text token scanner for the span-preserving rewriters below: at a token start `|` the token runs to the matching
 * unescaped `|` (backslash escapes the next byte), exactly like the compiler's reader; elsewhere `|` is an ordinary atom byte.
 */
function xarBarEnd(s, i, n) {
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
function xarAtomEnd(s, i, n, from) {
  if ((al_at(s, i) === 124n)) {
    return xarBarEnd(s, al_wrap((i + 1n)), n);
  } else {
    return bytesScanAtom(s, from);
  }
}

/**
 * Reader: the compiler's own builtin parse-lisp (authoritative). The only adaptation is the renderer's AST convention for
 * vector literals: #(a b) is carried as (__xa_vec_lit a b).
 * Tail-recursively rewrite vector literals inside a cons list (preserving dotted tails) into
 * `(__xa_vec_lit ...)` forms.
 */
function xarVlList(x, acc) {
  if (pairp(x)) {
    return xarVlList(tail(x), cons(xarVl(head(x)), acc));
  } else {
    return xarRevAppend(acc, xarVl(x));
  }
}

/** Rewrite a parsed vector literal into the renderer's `(__xa_vec_lit elem ...)` AST representation. */
function xarVlVec(v, i, acc) {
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
function xarVl(x) {
  if (pairp(x)) {
    return xarVlList(x, null);
  } else if (vecp(x)) {
    return xarVlVec(x, al_wrap((al_len(x) - 1n)), null);
  } else {
    return x;
  }
}

/** the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording) */
function xarLcFirst(msg) {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Zero-allocation check: does parsed AST contain any vector literal #( ... )? */
function xarHasVecLoop(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (vecp(x)) {
      return true;
    } else if (pairp(x)) {
      return xarHasVecLoop(cons(head(x), cons(tail(x), rem)));
    } else {
      return xarHasVecLoop(rem);
    }
  }
}

/**
 * Parse Alien source via pure `try-parse-lisp`, normalizing vector literals and
 * lower-casing error text.
 */
/** @param {string} src @returns {XarParseRes} */
function xarParseLisp(src) {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    const ast = al_at(r, 1n);
    return cons(
      true,
      (((stringFind(src, "#(", 0n) < 0n) || (!al_truthy(xarHasVecLoop([ast])))) ? ast : xarVl(ast))
    );
  } else {
    return cons(null, xarLcFirst(al_at(r, 1n)));
  }
}

/**
 * Reserved Python 3 keywords (including soft keywords `match`/`case`/`type`) that cannot be emitted
 * as bare identifiers.
 */
/** @returns {ReadonlyMap<unknown, unknown>} */
function xarKwPy() {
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
/** @returns {ReadonlyMap<unknown, unknown>} */
function xarKwJs() {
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
/** @returns {ReadonlyMap<unknown, unknown>} */
function xarKwRust() {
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
/** @param {string} lang @returns {ReadonlyMap<unknown, unknown>} */
function xarKwMap(lang) {
  if (al_equal(lang, "py")) {
    return xarKwPy();
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarKwJs();
  } else {
    return xarKwRust();
  }
}

/** Test whether an ASCII byte is alphanumeric or an underscore. */
function xarIsAlnumOrUnder(cc) {
  return (
    (al_bool((cc >= 97n)) && al_bool((cc <= 122n))) ||
    (
      (al_bool((cc >= 65n)) && al_bool((cc <= 90n))) ||
      ((al_bool((cc >= 48n)) && al_bool((cc <= 57n))) || al_bool((cc === 95n)))
    )
  );
}

/** Uppercase an ASCII lowercase letter byte while leaving other bytes unchanged. */
function xarCapCc(cc) {
  if (((cc >= 97n) && (cc <= 122n))) {
    return bytesByte(al_wrap((cc - 32n)));
  } else {
    return bytesByte(cc);
  }
}

/** Return true for targets that use camelCase identifier sanitization (JS and TS). */
function xarIsCamel(lang) {
  return xarStrEq2(lang, "js", "ts");
}

/**
 * Map Lisp punctuation (`?`, `!`, `+`, `*`, `/`, `<`, `>`, `=`, `.`, `:`) to valid snake_case or
 * camelCase identifier tokens.
 */
function xarSanSpecial(cc, camel, hasOut) {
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
function xarSanLoop(s, i, n, seg, camel, capNext, acc) {
  if ((i >= n)) {
    if (((acc === null) && (seg === 0n))) {
      return s;
    } else {
      return bytesConcat(reverse(((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
    }
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      const tok = (al_truthy(camel) ? ((acc2 === null) ? "to" : "To") : "_to_");
      return xarSanLoop(s, al_wrap((i + 2n)), n, al_wrap((i + 2n)), camel, camel, cons(tok, acc2));
    } else if ((cc === 45n)) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      if (al_truthy(camel)) {
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, al_bool((!(acc2 === null))), ((acc2 === null) ? cons("_", acc2) : acc2));
      } else {
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons("_", acc2));
      }
    } else if (al_truthy(xarIsAlnumOrUnder(cc))) {
      if ((al_truthy(capNext) && (cc >= 97n) && (cc <= 122n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons(xarCapCc(cc), acc2));
      } else {
        return xarSanLoop(s, al_wrap((i + 1n)), n, seg, camel, null, acc);
      }
    } else {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      const tok = xarSanSpecial(cc, camel, al_bool((!(acc2 === null))));
      return xarSanLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), camel, null, cons(tok, acc2));
    }
  }
}

/**
 * Ensure a sanitized identifier is non-empty, does not start with a digit, and does not collide with
 * a target keyword.
 */
function xarFixIdentHead(s, kw) {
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
function xarLastSlashLoop(s, i, n, last) {
  if ((i >= n)) {
    return last;
  } else {
    return xarLastSlashLoop(s, al_wrap((i + 1n)), n, ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Split a dotted module path (e.g. `a.b.c`) into its component segment strings. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XarStrList} acc @returns {XarStrList} */
function xarSplitDotLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xarSplitDotLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xarSplitDotLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Sanitize each segment of a dotted module path into a target-valid identifier. */
/** @param {XarStrList} segs @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrList} acc @returns {XarStrList} */
function xarFmtModSegs(segs, lang, kw, acc) {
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
/** @param {string} modraw @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @returns {string} */
function xarFmtModPath(modraw, lang, kw) {
  const sep = (al_equal(lang, "rust") ? "::" : ".");
  const segs = xarSplitDotLoop(modraw, 0n, al_len(modraw), 0n, null);
  const fsegs = xarFmtModSegs(segs, lang, kw, null);
  return stringJoin(fsegs, sep);
}

/** Infer the target language (`rust`, `py`, or `ts`) from sentinel keys present in a keyword map. */
function xarKwLangFromMap(kw) {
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
function xarSanitizeIdent(raw, lang, kw) {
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
 * (the keyword map built by xar-build-mangle carries "qm: <lowercase name>"). Any other name containing `/`
 * (a def, let or lambda binder such as `a/b`) is an ordinary symbol: `/` is sanitized like every other special char,
 * never turned into `a.b` / `a::b`. Without a mangling table (plain keyword map) the legacy rule applies.
 */
function xarQualPrefixOk(pfx, kw) {
  return (al_bool((!kw.has("qm-on"))) || al_bool(kw.has(("qm: " + stringDowncase(pfx)))));
}

/**
 * Base non-injective identifier sanitizer that splits declared `mod/member` paths and sanitizes bare
 * Lisp names.
 */
function xarSanitizeIdentBase(raw, lang, kw) {
  if (al_equal(raw, "_")) {
    return "_";
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") ||
        al_equal(raw, "fx/") ||
        al_equal(raw, "f64/") ||
        (bytesFindByte(raw, 0n, 47n) < 0n))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && al_truthy(xarQualPrefixOk(al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const sep = (al_equal(lang, "rust") ? "::" : ".");
      return (xarFmtModPath(pfx, lang, kw) + sep + xarSanitizeIdent(mem, lang, kw));
    } else {
      const camel = xarIsCamel(lang);
      const base = xarSanLoop(raw, 0n, n, 0n, camel, null, null);
      return xarFixIdentHead(base, kw);
    }
  }
}

/** Tail-recursively convert an Alien type or variant name into PascalCase, expanding `->` to `To`. */
function xarPascalLoop(s, i, n, capNext, acc) {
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
function xarPascalIdent(raw, kw) {
  const base = xarPascalLoop(raw, 0n, al_len(raw), true, null);
  return xarFixIdentHead(base, kw);
}

/** Sanitize dotted module segments and join them with `_` for flattened single-file Py/JS prefixes. */
/** @param {XarStrList} segs @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrList} acc @returns {string} */
function xarModFlatSegsLoop(segs, lang, kw, acc) {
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
/** @param {XarStrList} segs @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrList} acc @returns {string} */
function xarModPascalSegsLoop(segs, kw, acc) {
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
/** @param {string} mlow @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @returns {string} */
function xarModFlatPfx(mlow, lang, kw) {
  const segs = xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null);
  return xarModFlatSegsLoop(segs, lang, kw, null);
}

/** Build the flattened PascalCase type prefix used when lowering inline module types into Py/JS. */
/** @param {string} mlow @param {ReadonlyMap<unknown, unknown>} kw @returns {string} */
function xarModPascalPfx(mlow, kw) {
  const segs = xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null);
  return xarModPascalSegsLoop(segs, kw, null);
}

/** Check whether a lowercased module name was declared inline in the current file's symbol table. */
function xarInlineModP(mlow, stbl) {
  return (
    al_bool((!(stbl === null))) &&
    (al_bool((!(mlow === null))) && al_bool(stbl.has(("__inline_mod_" + mlow))))
  );
}

/** Check whether an inline module defines a given value/function/accessor symbol. */
function xarModHasDefP(mlow, syml, stbl) {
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

/** Check whether an inline module declares a given struct or algebraic data type. */
function xarModHasTypeP(mlow, syml, stbl) {
  return (
    al_bool((!(stbl === null))) &&
    (
      al_bool((!(mlow === null))) &&
      (
        al_bool(stbl.has(("__type_" + mlow + "/" + syml))) ||
        (al_bool(stbl.has(("__adt_" + mlow + "/" + syml))) || al_bool(stbl.has((mlow + "/" + syml))))
      )
    )
  );
}

/**
 * Resolve a qualified, module-local, or unqualified-imported symbol to its owning inline module and
 * bare member name.
 */
function xarResolveModSym(raw, isType, env, stbl) {
  if ((stbl === null)) {
    return [null, null];
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const al = xarEnvAliases(env);
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      if (al_truthy(xarInlineModP(tm, stbl))) {
        return [tm, mem];
      } else {
        return [null, null];
      }
    } else {
      const low = stringDowncase(raw);
      const cm = xarEnvCurmod(env);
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

/**
 * Resolve a type/variant name to its collision-free PascalCase identifier, prefixing inline-module
 * types in Py/JS and honoring module-local declaration casing in TS/Rust.
 */
function xarLookupPascalIn(raw, env, stbl, kw, lang) {
  if (al_truthy(xarStrEq2(lang, "py", "js"))) {
    const [tmod, mem] = xarResolveModSym(raw, true, env, stbl);
    if ((!(tmod === null))) {
      const qlow = (tmod + "/" + stringDowncase(mem));
      const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + qlow)));
      const mbase = ((hit === null) ? xarPascalLoop(mem, 0n, al_len(mem), true, null) : hit);
      return xarFixIdentHead((xarModPascalPfx(tmod, kw) + "__" + mbase), kw);
    } else {
      return xarLookupPascal(raw, stbl, kw);
    }
  } else {
    const cm = ((env === null) ? null : xarEnvCurmod(env));
    const sl = xarLastSlashLoop(raw, 0n, al_len(raw), -1n);
    const hitCm = (
      ((!(cm === null)) && (sl < 0n) && (!(stbl === null)))
        ? stbl.get(("__pascal_" + cm + "/" + stringDowncase(raw)))
        : null
    );
    if ((!(hitCm === null))) {
      return xarFixIdentHead(hitCm, kw);
    } else {
      return xarLookupPascal(raw, stbl, kw);
    }
  }
}

/**
 * Look up a type or variant's collision-resolved PascalCase name in the symbol table, supporting
 * `mod/Type` paths.
 */
function xarLookupPascal(raw, stbl, kw) {
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
    const pfx = al_sub(raw, 0n, sl);
    const mem = al_sub(raw, al_wrap((sl + 1n)), n);
    const lang = xarKwLangFromMap(kw);
    const sep = (al_equal(lang, "rust") ? "::" : ".");
    const low = stringDowncase(raw);
    const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
    const mbase = ((hit === null) ? xarPascalLoop(mem, 0n, al_len(mem), true, null) : hit);
    return (xarFmtModPath(pfx, lang, kw) + sep + xarFixIdentHead(mbase, kw));
  } else {
    const low = stringDowncase(raw);
    const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
    const base = ((hit === null) ? xarPascalLoop(raw, 0n, al_len(raw), true, null) : hit);
    return xarFixIdentHead(base, kw);
  }
}

/**
 * Scope env: (vec rmap used kw curmod aliases unqual)
 * Create a fresh scope environment initialized with the target language's plain keyword map.
 */
function xarEnvEmpty(lang) {
  return [new Map(), new Map(), xarKwMap(lang), null, new Map(), new Map()];
}

/**
 * Create a fresh scope environment initialized with the program's injective-mangled keyword map from
 * the symbol table.
 */
function xarEnvEmptyS(lang, stbl) {
  return [new Map(), new Map(), xarStblKw(stbl, lang), null, new Map(), new Map()];
}

/** Read the raw-symbol-to-rendered-identifier rename map from a scope environment vector. */
/** @param {readonly unknown[]} env */
function xarEnvRmap(env) {
  return al_at(env, 0n);
}

/** Read the set of rendered identifiers already bound in the current lexical scope. */
/** @param {readonly unknown[]} env */
function xarEnvUsed(env) {
  return al_at(env, 1n);
}

/** Read the keyword and injective-mangling table from a scope environment vector. */
/** @param {readonly unknown[]} env */
function xarEnvKw(env) {
  return al_at(env, 2n);
}

/** Read the enclosing inline module name (or nil at top level) from a scope environment. */
/** @param {readonly unknown[]} env */
function xarEnvCurmod(env) {
  return al_vec_get_or(env, 3n, null);
}

/** Read the import-alias map (`alias -> module`) from a scope environment. */
/** @param {readonly unknown[]} env */
function xarEnvAliases(env) {
  return al_vec_get_or(env, 4n, null);
}

/** Read the unqualified-import map (`member -> module`) from a scope environment. */
/** @param {readonly unknown[]} env */
function xarEnvUnqual(env) {
  return al_vec_get_or(env, 5n, null);
}

/**
 * Return a copy of the scope environment updated with a new module context, import aliases, and
 * unqualified imports.
 */
/** @param {readonly unknown[]} env @returns {readonly unknown[]} */
function xarEnvWithMod(env, curmod, aliases, unqual) {
  return [xarEnvRmap(env), xarEnvUsed(env), xarEnvKw(env), curmod, aliases, unqual];
}

/** Return a copy of the scope environment with an updated set of used rendered names. */
/** @param {readonly unknown[]} env @returns {readonly unknown[]} */
function xarEnvWithUsed(env, used) {
  return [xarEnvRmap(env), used, xarEnvKw(env), xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Merge a list of rendered identifier names into a `used` set to prevent inner shadow collisions. */
/** @param {XarStrList} ks @param {XarStrSet} dst @returns {XarStrSet} */
function xarMergeUsedLoop(ks, dst) {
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
function xarEnvFreshLoop(base, k, used, kw) {
  const cand = (base + "_" + String(k));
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
function xarEnvAlloc(rawSym, env, lang, dedupAlways) {
  const raw = (symbolp(rawSym) ? String(rawSym) : "_v");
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
  const nused = mapPut(used, chosen, true);
  return [chosen, [nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)]];
}

/**
 * Allocate a binder like `xar-env-alloc`, keeping wildcard `_` unrenamed unless deduplication is
 * forced.
 */
function xarEnvAllocWild(rawSym, env, lang, dedupAlways) {
  const raw = (symbolp(rawSym) ? String(rawSym) : "_");
  if ((al_equal(raw, "_") && (!al_truthy(dedupAlways)))) {
    return ["_", env];
  } else {
    return xarEnvAlloc(rawSym, env, lang, dedupAlways);
  }
}

/**
 * Resolve a symbol reference through lexical renames first, then inline-module flattening (Py/JS),
 * then base sanitization.
 */
function xarEnvLookupIn(raw, env, stbl, lang) {
  const hit = xarEnvRmap(env).get(raw);
  if (al_truthy(hit)) {
    return hit;
  } else if (al_truthy(xarStrEq2(lang, "py", "js"))) {
    const [tmod, mem] = xarResolveModSym(raw, null, env, stbl);
    if ((!(tmod === null))) {
      const kw = xarEnvKw(env);
      return xarFixIdentHead((xarModFlatPfx(tmod, lang, kw) + "__" + xarSanitizeIdent(mem, lang, kw)), kw);
    } else {
      return xarSanitizeIdent(raw, lang, xarEnvKw(env));
    }
  } else {
    return xarSanitizeIdent(raw, lang, xarEnvKw(env));
  }
}

/**
 * Look up a symbol's rendered identifier in the current lexical environment without inline-module
 * resolution.
 */
function xarEnvLookup(sym_2, env, lang) {
  return xarEnvLookupIn(String(sym_2), env, null, lang);
}

/** Look up a raw symbol string's rendered identifier in the current lexical environment. */
function xarEnvLookupStr(raw, env, lang) {
  return xarEnvLookupIn(raw, env, null, lang);
}

/**
 * Depth-first worklist walk collecting every unique symbol in first-occurrence order for
 * deterministic injective mangling.
 */
function xarCollectSymsLoop(stk, seen, acc) {
  if ((stk === null)) {
    return reverse(acc);
  } else {
    const x = head(stk);
    const rest = tail(stk);
    if ((x === null)) {
      return xarCollectSymsLoop(rest, seen, acc);
    } else if (al_eq(x, true)) {
      return xarCollectSymsLoop(rest, seen, acc);
    } else if (symbolp(x)) {
      const nm = String(x);
      if (seen.has(nm)) {
        return xarCollectSymsLoop(rest, seen, acc);
      } else {
        return xarCollectSymsLoop(rest, mapPut(seen, nm, true), cons(nm, acc));
      }
    } else if (pairp(x)) {
      return xarCollectSymsLoop(cons(head(x), cons(tail(x), rest)), seen, acc);
    } else if (vecp(x)) {
      return xarCollectSymsLoop(xarAppendFast(xarVecToList(x), rest), seen, acc);
    } else {
      return xarCollectSymsLoop(rest, seen, acc);
    }
  }
}

/**
 * Precompute the set of all base-sanitized identifiers so fresh `_N` suffixes never collide with
 * another symbol's base.
 */
/** @param {XarStrList} names @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrSet} acc @returns {XarStrSet} */
function xarMangleBases(names, lang, kw, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xarMangleBases(tail(names), lang, kw, mapPut(acc, xarSanitizeIdentBase(head(names), lang, kw), true));
  }
}

/**
 * Find the lowest `base_N` candidate unused by both already-assigned names and every symbol's base
 * form.
 */
/** @param {string} base @param {bigint} k @param {ReadonlyMap<unknown, unknown>} taken @param {XarStrSet} bases @returns {string} */
function xarMangleFresh(base, k, taken, bases) {
  const cand = (base + "_" + String(k));
  if ((taken.has(cand) || bases.has(cand))) {
    return xarMangleFresh(base, al_wrap((k + 1n)), taken, bases);
  } else {
    return cand;
  }
}

/**
 * Legacy first-occurrence injective mangling pass assigning `_2`/`_3` overrides for colliding
 * sanitized names.
 */
/** @param {XarStrList} names @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrSet} bases @param {ReadonlyMap<unknown, unknown>} taken @param {XarStrMap} ov */
function xarMangleAssign(names, lang, kw, bases, taken, ov) {
  if ((names === null)) {
    return [taken, ov];
  } else {
    const raw = head(names);
    const b = xarSanitizeIdentBase(raw, lang, kw);
    if ((al_equal(raw, "_") || (!taken.has(b)))) {
      return xarMangleAssign(tail(names), lang, kw, bases, mapPut(taken, b, raw), ov);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarMangleAssign(tail(names), lang, kw, bases, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand));
    }
  }
}

/**
 * Seed the taken-name table with all `al_*` runtime helper names so user identifiers never shadow
 * emitted helpers.
 */
/** @param {string} lang @returns {ReadonlyMap<unknown, unknown>} */
function xarMangleReserved(lang) {
  return xarListToSet(xarHelperNames());
}

/**
 * Identifiers the renderer itself emits (quote/cons helpers, prelude names, host-language builtins it calls). A user
 * name that sanitizes onto one of them is renamed (`sym` -> `sym_2`), so user code can never capture or forge a helper;
 * the builtin that legitimately owns the name (not defined by the program) keeps it.
 */
/** @returns {XarStrSet} */
function xarInternalNames() {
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
    "i64"
  ]);
}

/**
 * Record every final program-wide mangled identifier under `out: <name>` so local fresh-name
 * allocation avoids them.
 */
/** @param {XarStrList} ks @param {ReadonlyMap<unknown, unknown>} kw @returns {ReadonlyMap<unknown, unknown>} */
function xarMangleMarks(ks, kw) {
  if ((ks === null)) {
    return kw;
  } else {
    return xarMangleMarks(tail(ks), mapPut(kw, ("out: " + head(ks)), true));
  }
}

/** Names of top-level defs (raw), anywhere in the program including module bodies. */
function xarUserDefsLoop(stk, acc) {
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
      return xarUserDefsLoop(rest, mapPut(acc, String(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarUserDefsLoop(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarUserDefsLoop(rest, acc);
    }
  }
}

/** Declared module names and import aliases (lowercase), for the `p/m` qualification rule. */
function xarQualModsLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f)) && pairp(tail(f)) && symbolp(head(tail(f)))))) {
      return xarQualModsLoop(rest, acc);
    } else if (al_eq(head(f), sym("module"))) {
      return xarQualModsLoop(xarAppendFast(tail(tail(f)), rest), mapPut(acc, ("qm: " + stringDowncase(String(head(tail(f))))), true));
    } else if (al_eq(head(f), sym("import"))) {
      const [hasAl, alias, _ho, _on] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
      const a1 = mapPut(acc, ("qm: " + stringDowncase(String(head(tail(f))))), true);
      return xarQualModsLoop(rest, (
        (al_truthy(hasAl) && symbolp(alias))
          ? mapPut(a1, ("qm: " + stringDowncase(String(alias))), true)
          : a1
      ));
    } else {
      return xarQualModsLoop(rest, acc);
    }
  }
}

/** Insert a list of keys into a map under a shared string prefix (e.g. `int: ` for internal names). */
/** @param {XarStrList} ks @param {string} pfx @param {ReadonlyMap<unknown, unknown>} kw @returns {ReadonlyMap<unknown, unknown>} */
function xarMangleMarksPfx(ks, pfx, kw) {
  if ((ks === null)) {
    return kw;
  } else {
    return xarMangleMarksPfx(tail(ks), pfx, mapPut(kw, (pfx + head(ks)), true));
  }
}

/** Precompute sanitized target-language base identifiers in one pass, returning both the occupied base set and raw-to-base map for collision avoidance. */
/** @param {XarStrList} names @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrSet} bases @param {XarStrMap} bmap */
function xarMangleBasesAndMap(names, lang, kw, bases, bmap) {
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
/** @param {XarStrList} names @param {string} lang @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrSet} bases @param {XarStrMap} bmap @param {ReadonlyMap<unknown, unknown>} taken @param {XarStrMap} ov @param {XarStrMap} scache @param {XarStrSet} udefs @param {XarStrSet} inames */
function xarMangleAssign2(names, lang, kw, bases, bmap, taken, ov, scache, udefs, inames) {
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
/** @param {XarStrList} ks @param {ReadonlyMap<unknown, unknown>} taken @returns {ReadonlyMap<unknown, unknown>} */
function xarMarkInternal(ks, taken) {
  if ((ks === null)) {
    return taken;
  } else {
    return xarMarkInternal(tail(ks), mapPut(taken, head(ks), sym("internal")));
  }
}

/**
 * Build the per-target keyword + injective-mangling table (`qm:`, `int:`, `mg:`, `out:`) for an
 * entire parsed program.
 */
/** @param {string} lang @returns {ReadonlyMap<unknown, unknown>} */
function xarBuildMangle(forms, lang) {
  const kw00 = mapPut(xarKwMap(lang), "qm-on", true);
  const kw0 = xarMergeMap(kw00, xarQualModsLoop(forms, new Map()));
  const names = xarCollectSymsLoop([forms], new Map(), null);
  const udefs = xarUserDefsLoop(forms, new Map());
  const inames = xarInternalNames();
  const taken0 = xarMarkInternal(mapKeys(inames), xarMangleReserved(lang));
  const kw1 = xarMangleMarksPfx(mapKeys(inames), "int: ", kw0);
  const [bases, bmap] = xarMangleBasesAndMap(names, lang, kw0, new Map(), new Map());
  const [taken, ov, scache] = xarMangleAssign2(names, lang, kw0, bases, bmap, taken0, new Map(), new Map(), udefs, inames);
  return mapPut(xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov)), sym("scache"), scache);
}

/** Return a map containing all entries of the base map overlaid with entries from an extra map. */
/** @template K, V @param {ReadonlyMap<K, V>} m @param {ReadonlyMap<K, V>} extra @returns {ReadonlyMap<K, V>} */
function xarMergeMap(m, extra) {
  return xarMergeKeys(m, extra, mapKeys(extra));
}

/** Tail-recursively copy a key list from an overlay map into a target map. */
/** @template K, V @param {ReadonlyMap<K, V>} m @param {ReadonlyMap<K, V>} extra @param {readonly K[]} ks @returns {ReadonlyMap<K, V>} */
function xarMergeKeys(m, extra, ks) {
  if ((ks === null)) {
    return m;
  } else {
    return xarMergeKeys(mapPut(m, head(ks), extra.get(head(ks))), extra, tail(ks));
  }
}

/** Keyword map for LANG that carries the program's mangling table (falls back to plain). */
/** @param {string} lang @returns {ReadonlyMap<unknown, unknown>} */
function xarStblKw(stbl, lang) {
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
/** @param {string} k @returns {boolean} */
function xarPascalKeyP(k) {
  return (al_bool((al_len(k) > 9n)) && al_equal(al_sub(k, 0n, 9n), "__pascal_"));
}

/** Extract the unqualified lowercased type/variant name from a `__pascal_*` symbol-table key. */
/** @param {string} k @returns {string} */
function xarPascalUlow(k) {
  const low = al_sub(k, 9n, al_len(k));
  const sl = xarLastSlashLoop(low, 0n, al_len(low), -1n);
  if (((sl >= 0n) && (al_wrap((sl + 1n)) < al_len(low)))) {
    return al_sub(low, al_wrap((sl + 1n)), al_len(low));
  } else {
    return low;
  }
}

/**
 * Collect unique unqualified PascalCase keys and their base rendered names to detect case-folding
 * collisions.
 */
/** @param {XarStrList} ks @param {ReadonlyMap<unknown, unknown>} stbl @param {ReadonlyMap<unknown, unknown>} bases @param {XarStrList} order */
function xarPascalCollect(ks, stbl, bases, order) {
  if ((ks === null)) {
    return [bases, reverse(order)];
  } else {
    const k = head(ks);
    if ((al_truthy(xarPascalKeyP(k)) && (!(bases.has(("low: " + xarPascalUlow(k))))))) {
      return xarPascalCollect(tail(ks), stbl, mapPut(mapPut(bases, ("low: " + xarPascalUlow(k)), stbl.get(k)), ("all: " + stbl.get(k)), true), cons(xarPascalUlow(k), order));
    } else {
      return xarPascalCollect(tail(ks), stbl, bases, order);
    }
  }
}

/**
 * Pick the first unused numeric suffix (`Name2`, `Name3`, ...) that avoids both assigned and base
 * PascalCase names.
 */
/** @param {string} b @param {bigint} k @param {XarStrSet} taken @param {ReadonlyMap<unknown, unknown>} all @returns {string} */
function xarPascalFresh(b, k, taken, all) {
  const cand = (b + String(k));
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
/** @param {XarStrList} lows @param {ReadonlyMap<unknown, unknown>} bases @param {XarStrSet} taken @param {XarStrMap} final @returns {XarStrMap} */
function xarPascalAssign(lows, bases, taken, final) {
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
/** @param {XarStrList} ks @param {ReadonlyMap<unknown, unknown>} stbl @param {XarStrMap} final @returns {ReadonlyMap<unknown, unknown>} */
function xarPascalApply(ks, stbl, final) {
  if ((ks === null)) {
    return stbl;
  } else {
    const k = head(ks);
    const hit = (al_truthy(xarPascalKeyP(k)) ? final.get(xarPascalUlow(k)) : null);
    return xarPascalApply(tail(ks), ((hit === null) ? stbl : mapPut(stbl, k, hit)), final);
  }
}

/**
 * Make PascalCase type and variant rendering injective across the whole file so distinct types never
 * share a class/enum name.
 */
function xarFixPascalCollisions(stbl) {
  const ks = mapKeys(stbl);
  const [bases, lows] = xarPascalCollect(ks, stbl, new Map(), null);
  const final = xarPascalAssign(lows, bases, new Map(), new Map());
  return xarPascalApply(ks, stbl, final);
}

/**
 * Strip a leading `!` uniqueness sigil from a type-name string, returning `(values had-bang
 * base-name)`.
 */
function xarStripBang(s) {
  if (((al_len(s) > 1n) && (al_at(s, 0n) === 33n))) {
    return [true, al_sub(s, 1n, al_len(s))];
  } else {
    return [null, s];
  }
}

/** Return true when a type symbol or parameterized unique container carries Alien's leading `!` linear/unique ownership sigil. */
function xarTyIsUniqueP(ty) {
  if (symbolp(ty)) {
    const s = String(ty);
    return (al_bool((al_len(s) > 1n)) && al_bool((al_at(s, 0n) === 33n)));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    return (al_truthy(isb) ? xarStrEq2(hn, "vec", "map") : null);
  } else {
    return null;
  }
}

/** Strip a leading `!` from a unique type symbol or parameterized unique container to recover its underlying base type. */
function xarTyUniqueBase(ty) {
  if ((!al_truthy(xarTyIsUniqueP(ty)))) {
    return ty;
  } else if (symbolp(ty)) {
    const s = String(ty);
    return stringToSymbol(al_sub(s, 1n, al_len(s)));
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const s = String(head(ty));
    return cons(stringToSymbol(al_sub(s, 1n, al_len(s))), tail(ty));
  } else {
    return ty;
  }
}

/** Extract lowercased generic type parameter names from a parameterized type header. */
function xarTparamStrs(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarTparamStrs(tail(xs), cons(stringDowncase(String(head(xs))), acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Split a `struct`/`data`/`type` header (plain symbol or `(Name T1 T2)`) into `(values sym raw-name
 * tparams)`.
 */
function xarSplitTypeHdr(hdr) {
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return [head(hdr), String(head(hdr)), xarTparamStrs(tail(hdr), null)];
  } else {
    return [hdr, (symbolp(hdr) ? String(hdr) : ""), null];
  }
}

/** Return true when every element of a proper list is a symbol (validating generic type parameter lists). */
/** @returns {boolean} */
function xarAllSymsP(xs) {
  return (
    al_truthy(xarProperListP(xs))
      ? xarAllP(xs, ((x) => {
        return symbolp(x);
      }))
      : null
  );
}

/** Check whether a `def`/`def-`/`defun`/`defun-local` header is a symbol or a proper `(name tp1 ...)` symbol list. */
function xarFnHdrP(hdr) {
  return (
    symbolp(hdr)
      ? true
      : (
        pairp(hdr)
          ? (
            al_truthy(xarProperListP(hdr))
              ? (
                symbolp(head(hdr))
                  ? ((!(head(hdr) === null)) ? ((!(al_eq(head(hdr), true))) ? xarAllSymsP(tail(hdr)) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
  );
}

/** Split a function header (symbol or `(name tp1 ...)`) into `(values fn-sym raw-name tparams)`. */
function xarSplitFnHdr(hdr) {
  if ((pairp(hdr) && symbolp(head(hdr)))) {
    return [head(hdr), String(head(hdr)), xarTparamStrs(tail(hdr), null)];
  } else {
    return [hdr, (symbolp(hdr) ? String(hdr) : ""), null];
  }
}

/** Attach the active generic type-parameter set to an immutable symbol table copy for scoped type rendering. */
function xarStblWithTpset(stbl, tpset) {
  if ((tpset === null)) {
    return stbl;
  } else {
    return mapPut(((stbl === null) ? new Map() : stbl), "__cur_tpset", tpset);
  }
}

/** Resolve the active generic type-parameter set from an explicit argument or the symbol table's scoped slot. */
function xarEffTpset(tpset, stbl) {
  if ((!(tpset === null))) {
    return tpset;
  } else if ((stbl === null)) {
    return null;
  } else {
    return stbl.get("__cur_tpset");
  }
}

/** Mark a symbol-table copy so Rust `(fn ...)` types inside aliases, structs, ADTs, containers, or nested fn types emit `Box<dyn Fn(...) -> R>`. */
function xarStblRustDyn(stbl, lang) {
  if (al_equal(lang, "rust")) {
    return mapPut(((stbl === null) ? new Map() : stbl), "__rust_dyn_fn", true);
  } else {
    return stbl;
  }
}

/** Find the first unused numeric suffix (`Base2`, `Base3`, ...) for disambiguating colliding generic type parameters. */
/** @param {string} base @param {bigint} k @param {XarStrSet} taken @returns {string} */
function xarTparamFresh(base, k, taken) {
  const cand = (base + String(k));
  if (taken.has(cand)) {
    return xarTparamFresh(base, al_wrap((k + 1n)), taken);
  } else {
    return cand;
  }
}

/** Disambiguate generic type parameters per declaration into distinct PascalCase identifiers and a `raw-low -> rendered` lookup map. */
function xarDisambigTparamsLoop(tps, kw, isGo, taken, accVs, tpmap) {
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

/** Convert a declaration's generic type parameters into collision-free target identifiers and a scoped lookup map. */
function xarDisambigTparams(tps, kw, isGo) {
  if ((tps === null)) {
    return [null, null];
  } else {
    return xarDisambigTparamsLoop(tps, kw, isGo, new Map(), null, new Map());
  }
}

/**
 * Recognize Alien's built-in primitive and container type names (ignoring any leading `!` uniqueness
 * sigil).
 */
function xarKnownPrimTypeP(nm0) {
  const [_ub, nm] = xarStripBang(nm0);
  return (
    al_equal(nm, "i64") ||
    (
      al_equal(nm, "int") ||
      (
        al_equal(nm, "fixnum") ||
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
  );
}

/** Check whether a lowercased symbol was declared as a generic type parameter anywhere in the file. */
function xarAllTparamsHasP(nm, stbl) {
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
function xarResolveTypeTparams(hn, stbl, modCtx) {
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
function xarHasZeroTypeInCtxP(nm, stbl, modCtx) {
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
function xarIsTypeExprListCtxP(xs, stbl, tpset, modCtx) {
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
function xarIsTypeExprCtxP(ty, stbl, tpset, modCtx) {
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(String(ty)));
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
    const [isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    const n = xarProperListLen(args);
    if ((al_truthy(isb) && al_equal(hn, "vec"))) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if ((al_truthy(isb) && al_equal(hn, "map"))) {
      return ((n === 2n) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null);
    } else if (al_truthy(isb)) {
      return null;
    } else if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return ((n === 2n) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null);
    } else if (al_equal(hn, "values")) {
      return xarIsTypeExprListCtxP(args, stbl, tpset, modCtx);
    } else if (al_equal(hn, "struct")) {
      return ((n === 1n) ? xarIsTypeExprCtxP(head(args), stbl, tpset, modCtx) : null);
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return (
        (n === 2n)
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
      const tps = xarResolveTypeTparams(stringDowncase(String(head(ty))), stbl, modCtx);
      return (
        (!(tps === null))
          ? ((n === xarProperListLen(tps)) ? xarIsTypeExprListCtxP(args, stbl, tpset, modCtx) : null)
          : null
      );
    }
  } else {
    return null;
  }
}

/** Convenience wrapper validating a type expression with local type parameters and no module context. */
function xarIsTypeExprInP(ty, stbl, tpset) {
  return xarIsTypeExprCtxP(ty, stbl, tpset, null);
}

/** Convenience wrapper validating a type expression against the top-level symbol table. */
function xarIsTypeExprP(ty, stbl) {
  return xarIsTypeExprCtxP(ty, stbl, null, null);
}

/**
 * Destructure a parameter or field item into `(values sym has-ty ty has-pred pred)` supporting `(x
 * T)` and `(x T pred)` refinements.
 */
function xarSplitTypedParam(item) {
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
function xarSplitTypedItem(item) {
  const [sym_2, hasTy, ty, _hp, _p] = xarSplitTypedParam(item);
  return [sym_2, hasTy, ty];
}

/**
 * Split a `let` binder into `(values lhs has-ty ty)` when written with a gradual type annotation `(x
 * Type)`.
 */
function xarSplitLetLhs(lhs) {
  if ((pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && (tail(tail(lhs)) === null))) {
    return [head(lhs), true, head(tail(lhs))];
  } else {
    return [lhs, null, null];
  }
}

/** Render a list of Alien type expressions into target-language type strings in order. */
function xarRenderTypeListIn(tys, lang, kw, env, stbl, acc) {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarRenderTypeListIn(tail(tys), lang, kw, env, stbl, cons(xarRenderTypeIn(head(tys), lang, kw, env, stbl), acc));
  }
}

/** Render a list of Alien type expressions without a lexical/module scope environment. */
function xarRenderTypeList(tys, lang, kw, stbl, acc) {
  return xarRenderTypeListIn(tys, lang, kw, null, stbl, acc);
}

/** Synthesize positional TypeScript function-type parameter lists (`a0: T0, a1: T1`). */
function xarTsFnArgsLoop(tys, idx, acc) {
  if ((tys === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarTsFnArgsLoop(tail(tys), al_wrap((idx + 1n)), cons(("a" + String(idx) + ": " + head(tys)), acc));
  }
}

/**
 * Translate an Alien type expression (primitives, typed arrays, containers, `values`, `fn`,
 * user/generic types) into Python, TS, or Rust syntax.
 */
function xarRenderTypeIn(ty, lang, kw, env, stbl) {
  const isJs = xarStrEq2(lang, "js", "ts");
  if (symbolp(ty)) {
    const [isb, nm0] = xarStripBang(stringDowncase(String(ty)));
    const nm = nm0;
    const rawSym = (al_truthy(isb) ? al_sub(String(ty), 1n, al_len(String(ty))) : String(ty));
    const effTp = xarEffTpset(null, stbl);
    if (((!(effTp === null)) && effTp.has(nm))) {
      const hit = effTp.get(nm);
      if (stringp(hit)) {
        return hit;
      } else {
        return xarPascalIdent(nm, kw);
      }
    } else if ((al_equal(nm, "i64") || al_equal(nm, "int") || al_equal(nm, "fixnum"))) {
      return xarLangCase(lang, "int", "bigint", "i64");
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
    } else if ((env === null)) {
      return xarLookupPascal(rawSym, stbl, kw);
    } else {
      return xarLookupPascalIn(rawSym, env, stbl, kw, lang);
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    const stblSub = xarStblRustDyn(stbl, lang);
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const elem = (
        pairp(args)
          ? xarRenderTypeIn(head(args), lang, kw, env, stblSub)
          : xarRenderTypeIn(sym("any"), lang, kw, env, stblSub)
      );
      return xarLangCase(lang, ("list[" + elem + "]"), (
        (al_truthy(xarStrContainsP(elem, "=>")) ||
          ((al_len(elem) >= 9n) && al_equal(al_sub(elem, 0n, 9n), "readonly ")))
          ? ("readonly (" + elem + ")[]")
          : ("readonly " + elem + "[]")
      ), ("Vec<" + elem + ">"));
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
      return xarLangCase(lang, ((ts === null) ? "tuple[()]" : ("tuple[" + stringJoin(ts, ", ") + "]")), ("[" + stringJoin(ts, ", ") + "]"), ("(" + stringJoin(ts, ", ") + ")"));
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
    } else {
      const cname = (
        (env === null)
          ? xarLookupPascal(String(head(ty)), stbl, kw)
          : xarLookupPascalIn(String(head(ty)), env, stbl, kw, lang)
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
function xarRenderType(ty, lang, kw, stbl) {
  return xarRenderTypeIn(ty, lang, kw, null, stbl);
}

/** Insert a list of generic type-parameter names into a lookup set. */
/** @param {XarStrList} tps @param {XarStrSet} m @returns {XarStrSet} */
function xarTparamStrsToSet(tps, m) {
  if ((tps === null)) {
    return m;
  } else {
    return xarTparamStrsToSet(tail(tps), mapPut(m, head(tps), true));
  }
}

/**
 * Stats vec: (vec defuns structs eff-fns sys-exec jit spawn pmap stbl io)
 * Normalize both `(struct S f1 f2)` and `(struct S (f1 f2))` field syntax, distinguishing a single
 * typed field `(x i64)` from a field list.
 */
function xarStructFieldsCtx(form, stbl, tpset, modCtx) {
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
        al_truthy(xarIsTypeExprCtxP(head(tail(f0)), stbl, tpset, modCtx)))) {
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
function xarStructFieldsWith(form, stbl, tpset) {
  return xarStructFieldsCtx(form, stbl, tpset, null);
}

/**
 * Extract normalized struct field specs by deriving the type-parameter set directly from the struct
 * header.
 */
function xarStructFields(form, stbl) {
  const [_sym, _raw, tps] = xarSplitTypeHdr(head(tail(form)));
  return xarStructFieldsWith(form, stbl, xarTparamStrsToSet(tps, new Map()));
}

/** Strip optional type annotations from struct/variant field specs, returning bare field name symbols. */
function xarFieldNamesLoop(fields, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [fnm, _has, _ty] = xarSplitTypedItem(head(fields));
    return xarFieldNamesLoop(tail(fields), cons(fnm, acc));
  }
}

/**
 * Peel leading `(requires ...)`, `(ensures ...)`, and `(decreases ...)` contract clauses off a
 * function body.
 */
function xarSplitContractsLoop(forms, reqsRev, ensRev, decsRev) {
  if ((pairp(forms) && pairp(tail(forms)) && pairp(head(forms)) && symbolp(head(head(forms))))) {
    const hn = stringDowncase(String(head(head(forms))));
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
 * Recognize the ten static capability names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
 * `jit`, `try`, `dyn`).
 */
function xarCapNameValidP(low) {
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

/** Validate a single `!cap` capability annotation symbol. */
function xarCapSymValidP(x) {
  return (
    symbolp(x)
      ? (() => {
        const s = String(x);
        return (
          (al_len(s) > 1n)
            ? ((al_at(s, 0n) === 33n) ? xarCapNameValidP(stringDowncase(al_sub(s, 1n, al_len(s)))) : null)
            : null
        );
      })()
      : null
  );
}

/** Validate that every element of a capability list `(!io !fs ...)` is a valid capability symbol. */
/** @returns {boolean} */
function xarCapListValidP(xs) {
  return (al_truthy(xarProperListP(xs)) ? xarAllP(xs, xarCapSymValidP) : null);
}

/**
 * Check whether a form is a valid capability spec (either a single `!cap` or a proper list of `!cap`
 * symbols).
 */
function xarCapSpecValidP(c0) {
  return al_or(
    xarCapSymValidP(c0),
    () => (
      pairp(c0)
        ? (al_truthy(xarProperListP(c0)) ? (pairp(c0) ? xarCapListValidP(c0) : null) : null)
        : null
    )
  );
}

/**
 * Peel an optional static capability annotation (`!io` or `(!io !fs)`) from a function's header when
 * followed by a body.
 */
function xarSplitDefunCap(rest) {
  if ((pairp(rest) && pairp(tail(rest)))) {
    const c0 = head(rest);
    if (al_truthy(xarCapSpecValidP(c0))) {
      return [true, c0, tail(rest)];
    } else {
      return [null, null, rest];
    }
  } else {
    return [null, null, rest];
  }
}

/** Format a multi-capability spec list back into `(!a !b)` text for rendered doc comments. */
function xarFmtCapSpecList(xs, acc) {
  if ((xs === null)) {
    return ("(" + stringJoin(reverse(acc), " ") + ")");
  } else {
    return xarFmtCapSpecList(tail(xs), cons(String(head(xs)), acc));
  }
}

/** Render a single or list capability spec as readable Alien text for header comments. */
function xarFmtCapSpec(c0) {
  if (symbolp(c0)) {
    return String(c0);
  } else if (pairp(c0)) {
    return xarFmtCapSpecList(c0, null);
  } else {
    return "";
  }
}

/** Split a refined return type `(T pred)` from a compound type expression while honoring local type parameters. */
function xarSplitRetRefinementTp(rawret, stbl, tpset, modCtx) {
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
function xarSplitRetRefinementCtx(rawret, stbl, modCtx) {
  return xarSplitRetRefinementTp(rawret, stbl, null, modCtx);
}

/** Top-level wrapper splitting a refined return type `(T pred)` without a module context. */
function xarSplitRetRefinement(rawret, stbl) {
  return xarSplitRetRefinementCtx(rawret, stbl, null);
}

/** Peel an optional `-> RetType` annotation off the start of a function's body forms. */
function xarSplitDefunBody(rest) {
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

/**
 * Parse a function header's optional return type, capability spec, contract clauses
 * (`requires`/`ensures`/`decreases`), and body.
 */
function xarSplitDefunPartsEx(rest) {
  const [hasRet, retTy, afterRet] = xarSplitDefunBody(rest);
  const [hasCap, capSpec, rem] = xarSplitDefunCap(afterRet);
  const [reqs, ens, decs, body] = xarSplitContractsLoop(rem, null, null, null);
  return [hasRet, retTy, hasCap, capSpec, reqs, ens, decs, body];
}

/** Parse a function's return type, contracts, and body while ignoring its capability annotation. */
function xarSplitDefunParts(rest) {
  const [hasRet, retTy, _hc, _cs, reqs, ens, decs, body] = xarSplitDefunPartsEx(rest);
  return [hasRet, retTy, reqs, ens, decs, body];
}

/**
 * Push elements of a (possibly dotted) S-expression onto an explicit worklist stack for
 * tail-recursive traversal.
 */
function xarPushListRev(xs, stk) {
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
function xarIsIoBuiltinP(hn) {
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
function xarPrescanExprLoop(stk, sx, jt, sp, pm, io) {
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
        const hn = String(hd);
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
function xarDataFieldsHaveNameP(fields, target, kw) {
  if ((fields === null)) {
    return null;
  } else {
    const [fsym, _has, _ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(String(fsym), "js", kw);
    if (al_equal(fnm, target)) {
      return true;
    } else {
      return xarDataFieldsHaveNameP(tail(fields), target, kw);
    }
  }
}

/** Check whether any variant of an ADT already uses a candidate discriminant property name. */
function xarDataVariantsHaveFieldP(variants, target, kw) {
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
function xarDataPickDtagLoop(variants, cand, kw) {
  if (al_truthy(xarDataVariantsHaveFieldP(variants, cand, kw))) {
    return xarDataPickDtagLoop(variants, ("_" + cand), kw);
  } else {
    return cand;
  }
}

/** Choose a collision-free discriminant property name (`tag` by default) for a JS/TS tagged-union ADT. */
function xarDataPickDtag(variants) {
  return xarDataPickDtagLoop(variants, "tag", xarKwJs());
}

/**
 * Mark which variant fields recursively reference the enclosing ADT so Rust rendering wraps them in
 * `Box<T>`.
 */
function xarDataSelfFlags(fields, tlow, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [_fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const isSelf = (
      al_truthy(hasTy)
        ? (
          (symbolp(ty) && al_equal(stringDowncase(String(ty)), tlow)) ||
          (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(String(head(ty))), tlow)))
        )
        : null
    );
    return xarDataSelfFlags(tail(fields), tlow, cons(isSelf, acc));
  }
}

/**
 * Single-pass raw-source scanner capturing original declaration casing of `data`, `struct`, and
 * variant names before reader case-folding.
 */
function xarScanDeclCasesLoop(src, idx, n, depth, kind, inmod, quoted, cases) {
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
      const sr = xarScanStrFast(src, al_wrap((p + 1n)), n);
      if ((head(sr) === null)) {
        return cases;
      } else {
        const nkind = (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : kind);
        return xarScanDeclCasesLoop(src, head(tail(sr)), n, depth, nkind, inmod, null, cases);
      }
    } else if (((cc === 35n) && (al_wrap((p + 1n)) < n) && (al_at(src, al_wrap((p + 1n))) === 40n))) {
      const nkind = ((depth === 0n) ? 0n : (((depth === dTop) && (kind === 4n)) ? 6n : (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : kind)));
      return xarScanDeclCasesLoop(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)), nkind, inmod, null, cases);
    } else if ((cc === 40n)) {
      const nkind = ((depth === 0n) ? (al_truthy(quoted) ? 0n : 1n) : (((depth === 1n) && (kind === 11n)) ? 1n : (((depth === dTop) && (kind === 2n)) ? 7n : (((depth === dTop) && (kind === 3n)) ? 8n : (((depth === dTop) && (kind === 4n)) ? 5n : (((depth === dTop) && ((kind === 1n) || (kind === 2n) || (kind === 3n))) ? 0n : (((depth === dHdr) && (kind === 5n)) ? 6n : kind)))))));
      return xarScanDeclCasesLoop(src, al_wrap((p + 1n)), n, al_wrap((depth + 1n)), nkind, inmod, null, cases);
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
      const tok = al_sub(src, p, end);
      const low = stringDowncase(tok);
      if (((depth === dTop) && (kind === 1n))) {
        const nk = (al_equal(low, "data") ? 2n : ((al_equal(low, "struct") || al_equal(low, "defstruct") || al_equal(low, "type")) ? 3n : (((depth === 1n) && al_equal(low, "module")) ? 10n : 0n)));
        return xarScanDeclCasesLoop(src, end, n, depth, nk, inmod, null, cases);
      } else if (((depth === 1n) && (kind === 10n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 11n, true, null, cases);
      } else if (((depth === dTop) && (kind === 2n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 4n, inmod, null, mapPut(cases, low, tok));
      } else if (((depth === dTop) && (kind === 3n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 0n, inmod, null, mapPut(cases, low, tok));
      } else if (((depth === dHdr) && (kind === 7n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 9n, inmod, null, mapPut(cases, low, tok));
      } else if (((depth === dHdr) && (kind === 8n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 0n, inmod, null, mapPut(cases, low, tok));
      } else if (((depth === dTop) && (kind === 4n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 4n, inmod, null, mapPut(cases, low, tok));
      } else if (((depth === dHdr) && (kind === 5n))) {
        return xarScanDeclCasesLoop(src, end, n, depth, 6n, inmod, null, mapPut(cases, low, tok));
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
function xarScanDeclCases(src) {
  if (((src === null) || (!stringp(src)))) {
    return new Map();
  } else {
    const n = al_len(src);
    return xarScanDeclCasesLoop(src, xarSkipShebang(src, n), n, 0n, 0n, null, null, new Map());
  }
}

/** Advance past leading `;` comment delimiters so extracted docblock text begins at the comment body. */
function xarDocStripSemi(s, i, end) {
  if (((i < end) && (al_at(s, i) === 59n))) {
    return xarDocStripSemi(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/** Trim trailing CR bytes from CRLF comment lines so scanned docblocks stay LF-normalized. */
function xarDocStripCr(s, i, end) {
  if (((end > i) && (al_at(s, al_wrap((end - 1n))) === 13n))) {
    return xarDocStripCr(s, i, al_wrap((end - 1n)));
  } else {
    return end;
  }
}

/** Detect decorative divider lines (`===`, `---`, `***`, etc.) so section rules never attach as docblocks. */
function xarDocDividerLoop(s, i, n, cnt) {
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
function xarDocAddCommentLine(src, i, end, pending) {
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
function xarDocBlankLoop(s, i, n) {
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
function xarDocBlankLineP(s) {
  return xarDocBlankLoop(s, 0n, al_len(s));
}

/** Drop leading blank lines from an accumulated docblock line list before finalizing it. */
function xarDocTrimHead(xs) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xarDocBlankLineP(head(xs)))) {
    return xarDocTrimHead(tail(xs));
  } else {
    return xs;
  }
}

/** Trim outer blank lines and restore top-to-bottom order for a collected docblock, returning nil if empty. */
function xarDocFinalize(pending) {
  const t1 = xarDocTrimHead(pending);
  if ((t1 === null)) {
    return null;
  } else {
    return xarDocTrimHead(reverse(t1));
  }
}

/** Finalize pending docblock lines and store them under a form's positional key when non-empty. */
function xarDocPut(docmap, key, pending) {
  const lines = xarDocFinalize(pending);
  if ((lines === null)) {
    return docmap;
  } else {
    return mapPut(docmap, key, lines);
  }
}

/** Advance past whitespace and comments at docblock-eligible depths, collecting contiguous comment lines and resetting on blank lines. */
function xarDocSkipWs(src, i, n, atBol, pending) {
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
function xarScanDocblocksLoop(src, idx, n, depth, modSt, topIdx, subIdx, quoted, atBol, pending, docmap) {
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
      const nmod = ((depth === 0n) ? 0n : (((depth === 1n) && ((modSt === 1n) || (modSt === 2n))) ? 0n : modSt));
      return xarScanDocblocksLoop(src, al_wrap((p + 2n)), n, al_wrap((depth + 1n)), nmod, topIdx, subIdx, null, null, null, docmap);
    } else if ((cc === 40n)) {
      if ((depth === 0n)) {
        const dm2 = (al_truthy(quoted) ? docmap : xarDocPut(docmap, ("t:" + String(topIdx)), pend));
        const nmod = (al_truthy(quoted) ? 0n : 1n);
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 1n, nmod, topIdx, 0n, null, null, null, dm2);
      } else if (((depth === 1n) && (modSt === 3n))) {
        const dm2 = (
          al_truthy(quoted)
            ? docmap
            : xarDocPut(docmap, ("m:" + String(topIdx) + ":" + String(subIdx)), pend)
        );
        return xarScanDocblocksLoop(src, al_wrap((p + 1n)), n, 2n, 3n, topIdx, subIdx, null, null, null, dm2);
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
        const nmod = ((al_equal(low, "module") || al_equal(tok, "|module|")) ? 2n : 0n);
        return xarScanDocblocksLoop(src, end, n, 1n, nmod, topIdx, 0n, null, null, null, docmap);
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
function xarScanDocblocks(src) {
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
function xarPascalBaseFor(raw, cases) {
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

/** Record declared generic type parameters (and their disambiguated Python TypeVar names) in the symbol table. */
function xarAddTparamsMap(tps, stbl) {
  if ((tps === null)) {
    return stbl;
  } else {
    const [tvars, _tpm] = xarDisambigTparams(tps, xarKwPy(), null);
    const old = stbl.get("__all_tparams");
    const m0 = ((old === null) ? new Map() : old);
    const m1 = xarTparamStrsToSet(tps, m0);
    const oldv = stbl.get("__all_tvar_names");
    const v0 = ((oldv === null) ? new Map() : oldv);
    const v1 = xarTparamStrsToSet(tvars, v0);
    return mapPut(mapPut(mapPut(stbl, "__all_tparams", m1), "__all_tvar_names", v1), "__has_generics", true);
  }
}

/** Register a list of value/function symbols as members defined inside an inline module. */
function xarModAddDefsList(mdefs, names) {
  if ((names === null)) {
    return mdefs;
  } else {
    return xarModAddDefsList(mapPut(mdefs, stringDowncase(String(head(names))), true), tail(names));
  }
}

/**
 * Register generated `<struct>-<field>` getters and `<struct>-with-<field>` updaters in an inline
 * module's definition set.
 */
function xarModAddStructDefNames(mdefs, slow, fnames) {
  if ((fnames === null)) {
    return mdefs;
  } else {
    const fn = stringDowncase(String(head(fnames)));
    const d1 = mapPut(mapPut(mdefs, (slow + "-" + fn), true), (slow + "-with-" + fn), true);
    return xarModAddStructDefNames(d1, slow, tail(fnames));
  }
}

/**
 * Register ADT variant constructors, `-p` predicates, and `<variant>-<field>` accessors in an inline
 * module's definition set.
 */
function xarModAddDataVarDefs(mdefs, variants) {
  if ((variants === null)) {
    return mdefs;
  } else {
    const v = head(variants);
    if (symbolp(v)) {
      const vlow = stringDowncase(String(v));
      return xarModAddDataVarDefs(mapPut(mapPut(mdefs, vlow, true), (vlow + "-p"), true), tail(variants));
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vlow = stringDowncase(String(head(v)));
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
function xarModAddVariantFieldDefs(mdefs, vlow, fnames) {
  if ((fnames === null)) {
    return mdefs;
  } else {
    const fn = stringDowncase(String(head(fnames)));
    return xarModAddVariantFieldDefs(mapPut(mdefs, (vlow + "-" + fn), true), vlow, tail(fnames));
  }
}

/**
 * Record an inline module's `(export ...)` symbols (or `*`/`:all` wildcard export) in the symbol
 * table.
 */
function xarPrescanModExps(args, stbl, mlow) {
  if ((args === null)) {
    return stbl;
  } else {
    const a = head(args);
    if (symbolp(a)) {
      const low = stringDowncase(String(a));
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
function xarModPutDef(stbl, modPfx, symLow) {
  if ((modPfx === null)) {
    return stbl;
  } else {
    const cur = stbl.get(("__mod_defs_" + modPfx));
    return mapPut(stbl, ("__mod_defs_" + modPfx), mapPut(((cur === null) ? new Map() : cur), symLow, true));
  }
}

/**
 * Register every variant of a `data` ADT in the symbol table with its fields, owning ADT, recursion
 * flags, and PascalCase base.
 */
function xarPrescanDataVariants(tlow, variants, stbl, cases, modPfx) {
  if ((variants === null)) {
    return stbl;
  } else {
    const v = head(variants);
    if (symbolp(v)) {
      const vraw = String(v);
      const vlow = stringDowncase(vraw);
      const pbase = xarPascalBaseFor(vraw, cases);
      const key = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
      const st0 = mapPut(mapPut(mapPut(mapPut(stbl, key, null), ("__adt_" + key), tlow), ("__adt_self_" + key), null), ("__pascal_" + key), pbase);
      return xarPrescanDataVariants(tlow, tail(variants), st0, cases, modPfx);
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vraw = String(head(v));
      const vlow = stringDowncase(vraw);
      const pbase = xarPascalBaseFor(vraw, cases);
      const fnames = xarFieldNamesLoop(tail(v), null);
      const sflags = xarDataSelfFlags(tail(v), tlow, null);
      const key = ((modPfx === null) ? vlow : (modPfx + "/" + vlow));
      const st0 = mapPut(mapPut(mapPut(mapPut(stbl, key, fnames), ("__adt_" + key), tlow), ("__adt_self_" + key), sflags), ("__pascal_" + key), pbase);
      return xarPrescanDataVariants(tlow, tail(variants), st0, cases, modPfx);
    } else {
      return xarPrescanDataVariants(tlow, tail(variants), stbl, cases, modPfx);
    }
  }
}

/**
 * First pre-scan pass registering inline modules, exports, defs, `struct`/`data` headers, type
 * parameters, and ADT variants.
 */
function xarPrescanTypeHdrsLoop(forms, stbl, cases, modPfx) {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarPrescanTypeHdrsLoop(rem, stbl, cases, modPfx);
    } else {
      const hn = String(head(f));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(String(head(tail(f))));
        const s0 = mapPut(stbl, ("__inline_mod_" + mpfx), true);
        const s1 = xarPrescanTypeHdrsLoop(tail(tail(f)), s0, cases, mpfx);
        return xarPrescanTypeHdrsLoop(rem, s1, cases, modPfx);
      } else if ((al_equal(hn, "export") && (!(modPfx === null)))) {
        return xarPrescanTypeHdrsLoop(rem, xarPrescanModExps(tail(f), stbl, modPfx), cases, modPfx);
      } else if (((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-")) &&
        pairp(tail(f)) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        return xarPrescanTypeHdrsLoop(rem, xarModPutDef(stbl, modPfx, stringDowncase(fraw)), cases, modPfx);
      } else if ((al_equal(hn, "type") &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const tlow = stringDowncase(traw);
        const tpbase = xarPascalBaseFor(traw, cases);
        const key = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
        const st0 = mapPut(mapPut(mapPut(stbl, ("__type_" + key), true), ("__pascal_" + key), tpbase), "__has_type_alias", true);
        const st1 = ((tps === null) ? st0 : mapPut(st0, ("__type_tparams_" + key), tps));
        const st2 = xarModPutDef(st1, modPfx, tlow);
        return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx);
      } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
        pairp(tail(f)) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_ssym, sname, tps] = xarSplitTypeHdr(head(tail(f)));
        const slow = stringDowncase(sname);
        const pbase = xarPascalBaseFor(sname, cases);
        const key = ((modPfx === null) ? slow : (modPfx + "/" + slow));
        const st0 = mapPut(mapPut(stbl, ("__type_" + key), true), ("__pascal_" + key), pbase);
        const st1 = ((tps === null) ? st0 : xarAddTparamsMap(tps, mapPut(st0, ("__type_tparams_" + key), tps)));
        const st2 = xarModPutDef(xarModPutDef(xarModPutDef(st1, modPfx, slow), modPfx, ("make-" + slow)), modPfx, (slow + "-p"));
        return xarPrescanTypeHdrsLoop(rem, st2, cases, modPfx);
      } else if ((al_equal(hn, "data") &&
        pairp(tail(f)) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tps] = xarSplitTypeHdr(head(tail(f)));
        const tlow = stringDowncase(traw);
        const tpbase = xarPascalBaseFor(traw, cases);
        const dtag = xarDataPickDtag(tail(tail(f)));
        const key = ((modPfx === null) ? tlow : (modPfx + "/" + tlow));
        const st0 = mapPut(mapPut(mapPut(stbl, ("__type_" + key), true), ("__adt_dtag_" + key), dtag), ("__pascal_" + key), tpbase);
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
function xarModCtxEmpty(curmod) {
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
function xarModCtxAddOnly(ctx, tm, xs) {
  if ((xs === null)) {
    return ctx;
  } else if (pairp(xs)) {
    return xarModCtxAddOnly(mapPut(ctx, ("__uq_" + stringDowncase(String(head(xs)))), tm), tm, tail(xs));
  } else {
    return ctx;
  }
}

/** Bind all exported or defined symbols of an imported inline module into a pre-scan module context. */
function xarModCtxAddAllMod(ctx, tm, mdefs) {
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
function xarModCtxAddOnlyKeys(ctx, tm, ks) {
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
function xarModCtxApplyImport(ctx, f, stbl) {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return ctx;
  } else {
    const tm = stringDowncase(String(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(String(alias)) : tm);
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
function xarPrescanTypeFieldsLoop(forms, stbl, modCtx, modPfx) {
  if ((forms === null)) {
    return stbl;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarPrescanTypeFieldsLoop(rem, stbl, modCtx, modPfx);
    } else {
      const hn = String(head(f));
      if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
        const mpfx = stringDowncase(String(head(tail(f))));
        const s1 = xarPrescanTypeFieldsLoop(tail(tail(f)), stbl, xarModCtxEmpty(mpfx), mpfx);
        return xarPrescanTypeFieldsLoop(rem, s1, modCtx, modPfx);
      } else if (al_equal(hn, "import")) {
        return xarPrescanTypeFieldsLoop(rem, stbl, xarModCtxApplyImport(modCtx, f, stbl), modPfx);
      } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
        pairp(tail(f)) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_ssym, sname, tps] = xarSplitTypeHdr(head(tail(f)));
        const slow = stringDowncase(sname);
        const tpset = xarTparamStrsToSet(tps, new Map());
        const fields = xarStructFieldsCtx(f, stbl, tpset, modCtx);
        const fnames = xarFieldNamesLoop(fields, null);
        const st0 = (
          (modPfx === null)
            ? mapPut(mapPut(stbl, sname, fnames), slow, fnames)
            : (() => {
              const qlow = (modPfx + "/" + slow);
              const md0 = al_map_get_or(stbl, ("__mod_defs_" + modPfx), new Map());
              return mapPut(mapPut(mapPut(stbl, (modPfx + "/" + sname), fnames), qlow, fnames), ("__mod_defs_" + modPfx), xarModAddStructDefNames(md0, slow, fnames));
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
function xarPrescanParamPreds(ps, acc) {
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
function xarPrescanTopLoopMod(forms, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx) {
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
        const hn = String(hd);
        if ((al_equal(hn, "module") && pairp(tail(f)) && symbolp(head(tail(f))))) {
          const mpfx = stringDowncase(String(head(tail(f))));
          const mres = xarPrescanTopLoopMod(tail(tail(f)), df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxEmpty(mpfx), mpfx);
          return xarPrescanTopLoopMod(rem, al_at(mres, 0n), al_at(mres, 1n), al_at(mres, 2n), al_at(mres, 3n), al_at(mres, 4n), al_at(mres, 5n), al_at(mres, 6n), al_at(mres, 8n), al_at(mres, 7n), cases, modCtx, modPfx);
        } else if (al_equal(hn, "import")) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, xarModCtxApplyImport(modCtx, f, stbl), modPfx);
        } else if (al_equal(hn, "export")) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "defun") ||
          al_equal(hn, "defun-local") ||
          al_equal(hn, "def") ||
          al_equal(hn, "def-"))) {
          const tps = (
            (pairp(tail(f)) && al_truthy(xarFnHdrP(head(tail(f)))))
              ? (() => {
                const [_fs, _fr, ts] = xarSplitFnHdr(head(tail(f)));
                return ts;
              })()
              : null
          );
          const tpset = ((tps === null) ? null : xarTparamStrsToSet(tps, new Map()));
          const rest = ((pairp(tail(f)) && pairp(tail(tail(f)))) ? tail(tail(tail(f))) : null);
          const ppreds = (
            (pairp(tail(f)) && pairp(tail(tail(f))))
              ? xarPrescanParamPreds(head(tail(tail(f))), null)
              : null
          );
          const [hr, rty, hc, _cs, reqs, ens, decs, body] = xarSplitDefunPartsEx(rest);
          const [_rbase, hrp, rpred] = (al_truthy(hr) ? xarSplitRetRefinementTp(rty, stbl, tpset, modCtx) : [null, null, null]);
          const e0 = xarPushListRev(ppreds, xarPushListRev(reqs, xarPushListRev(ens, xarPushListRev(decs, xarPushListRev(body, null)))));
          const allE = (al_truthy(hrp) ? cons(rpred, e0) : e0);
          const [nsx, njt, nsp, npm, nio] = xarPrescanExprLoop(allE, sx, jt, sp, pm, io);
          return xarPrescanTopLoopMod(rem, al_wrap((df + 1n)), st, (al_truthy(hc) ? al_wrap((ef + 1n)) : ef), nsx, njt, nsp, npm, nio, stbl, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "type") && pairp(tail(f)) && pairp(tail(tail(f))))) {
          return xarPrescanTopLoopMod(rem, df, st, ef, sx, jt, sp, pm, io, stbl, cases, modCtx, modPfx);
        } else if ((al_equal(hn, "defstruct") || al_equal(hn, "struct") || al_equal(hn, "data"))) {
          if ((pairp(tail(f)) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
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
 * Run the three-phase pre-scan (type headers, struct fields, effect/def counts) and return the
 * summary stats vector.
 */
function xarPrescanTopLoop(forms, df, st, ef, sx, jt, sp, pm, io, stbl, cases) {
  const s1 = xarPrescanTypeHdrsLoop(forms, stbl, cases, null);
  const s1b = (s1.has("__has_adt") ? s1 : mapPut(s1, "__no_adt", true));
  const s2 = xarPrescanTypeFieldsLoop(forms, s1b, new Map(), null);
  return xarPrescanTopLoopMod(forms, df, st, ef, sx, jt, sp, pm, io, s2, cases, new Map(), null);
}

/** Pre-scan parsed forms using a pre-extracted raw-source declaration casing table. */
function xarPrescanWithCases(forms, cases) {
  return xarPrescanTopLoop(forms, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, new Map(), cases);
}

/** Pre-scan parsed forms with an empty casing table when original source text is unavailable. */
function xarPrescan(forms) {
  return xarPrescanWithCases(forms, new Map());
}

/**
 * Format non-zero effect counts (`sys-exec`, `xa-jit-call`, `spawn`, `pmap`, `io`) into a
 * comma-separated banner summary.
 */
/** @param {readonly unknown[]} stats */
function xarFormatEffects(stats) {
  const sx = al_at(stats, 3n);
  const jt = al_at(stats, 4n);
  const sp = al_at(stats, 5n);
  const pm = al_at(stats, 6n);
  const io = al_vec_get_or(stats, 8n, 0n);
  const p5 = ((io > 0n) ? [("io=" + String(io))] : null);
  const p4 = ((pm > 0n) ? cons(("pmap=" + String(pm)), p5) : p5);
  const p3 = ((sp > 0n) ? cons(("spawn=" + String(sp)), p4) : p4);
  const p2 = ((jt > 0n) ? cons(("xa-jit-call=" + String(jt)), p3) : p3);
  const p1 = ((sx > 0n) ? cons(("sys-exec=" + String(sx)), p2) : p2);
  if ((p1 === null)) {
    return null;
  } else {
    return stringJoin(p1, ", ");
  }
}

/** Emit deduplicated `T = TypeVar("T")` declarations for all generic TypeVar names used in a Python rendering. */
/** @param {XarStrList} vs @param {XarStrList} acc @returns {string} */
function xarRenderPyTvarNames(vs, acc) {
  if ((vs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const tv = head(vs);
    return xarRenderPyTvarNames(tail(vs), cons((tv + " = TypeVar(\"" + tv + "\")\n"), acc));
  }
}

/** Emit `T = TypeVar("T")` declarations for all generic type parameters used in a Python rendering. */
/** @param {XarStrList} ks @param {ReadonlyMap<unknown, unknown>} kw @param {XarStrList} acc @returns {string} */
function xarRenderPyTvarLines(ks, kw, acc) {
  if ((ks === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const tv = xarPascalIdent(head(ks), kw);
    return xarRenderPyTvarLines(tail(ks), kw, cons((tv + " = TypeVar(\"" + tv + "\")\n"), acc));
  }
}

/**
 * Emit the target-language file header banner (summary stats, effects, JS BigInt note, and Python
 * dataclass/typing imports).
 */
function xarRenderBanner(stats, lang) {
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const stbl = al_at(stats, 7n);
  const hasGen = (al_bool((!(stbl === null))) && al_bool(stbl.has("__has_generics")));
  const cmt = (al_equal(lang, "py") ? "# " : "// ");
  const lname = (al_equal(lang, "py") ? "python" : lang);
  const head_2 = (cmt + "[Alien pure view (" + lname + ") | " + String(df) + " fns, " + String(st) + " structs | " + String(ef) + " effectful]\n");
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
  return (head_2 + effLine + intLine + pyDc + pyGen);
}

/** Render Alien `nil` as `null` in JS/TS and `None` in Python/Rust. */
function xarLitNil(lang) {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return "null";
  } else {
    return "None";
  }
}

/** Render Alien `t` as `True` in Python and `true` in JS/TS/Rust. */
function xarLitTrue(lang) {
  if (al_equal(lang, "py")) {
    return "True";
  } else {
    return "true";
  }
}

/** Render boolean false as `False` in Python and `false` in JS/TS/Rust. */
function xarLitFalse(lang) {
  if (al_equal(lang, "py")) {
    return "False";
  } else {
    return "false";
  }
}

/**
 * Integer literal: exact in every target.  In JS/TS every Alien integer is a BigInt (`123n`) so arithmetic
 * never silently loses precision; beyond i64 (Rust) it is rendered as a bigint(...) call.
 */
function xarRenderIntLit(q, lang) {
  if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (String(q) + "n");
  } else if (al_equal(lang, "rust")) {
    if (((q > 9223372036854775807n) || (q < -9223372036854775808n))) {
      return ("bigint(\"" + String(q) + "\")");
    } else {
      return String(q);
    }
  } else {
    return String(q);
  }
}

/** Identify Alien primitive heads guaranteed to yield booleans (`t`/`nil`) so `and`/`or` rendering can emit native boolean operators safely. */
function xarBoolHeadP(hn) {
  const n = al_len(hn);
  if ((n === 0n)) {
    return null;
  } else {
    switch (al_at(hn, 0n)) {
      case 60n:
      {
        return (al_equal(hn, "<") || al_equal(hn, "<="));
      }
      case 62n:
      {
        return (al_equal(hn, ">") || al_equal(hn, ">="));
      }
      case 61n:
      {
        return al_equal(hn, "=");
      }
      case 102n:
      {
        return (
          al_equal(hn, "fx<") ||
          (
            al_equal(hn, "fx<=") ||
            (
              al_equal(hn, "fx>") ||
              (
                al_equal(hn, "fx>=") ||
                (
                  al_equal(hn, "fx=") ||
                  (
                    al_equal(hn, "f64<") ||
                    (
                      al_equal(hn, "f64>") ||
                      (
                        al_equal(hn, "f64<=") ||
                        (
                          al_equal(hn, "f64>=") ||
                          (
                            al_equal(hn, "f64=") ||
                            (al_equal(hn, "f64p") || (al_equal(hn, "f64-vecp") || al_equal(hn, "f32-vecp")))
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
      case 101n:
      {
        return (al_equal(hn, "eq") || al_equal(hn, "equal"));
      }
      case 110n:
      {
        return (al_equal(hn, "null") || (al_equal(hn, "not") || al_equal(hn, "numberp")));
      }
      case 112n:
      {
        return al_equal(hn, "pairp");
      }
      case 115n:
      {
        return (al_equal(hn, "symbolp") || al_equal(hn, "stringp"));
      }
      case 118n:
      {
        return al_equal(hn, "vecp");
      }
      case 109n:
      {
        return (al_equal(hn, "mapp") || al_equal(hn, "map-has"));
      }
      case 104n:
      {
        return al_equal(hn, "has");
      }
      case 105n:
      {
        return (al_equal(hn, "i64-vecp") || al_equal(hn, "i32-vecp"));
      }
      case 117n:
      {
        return al_equal(hn, "u8-vecp");
      }
      default:
      {
        return null;
      }
    }
  }
}

/** True when EXPR statically yields t/nil only (so host truthiness is faithful). */
function xarStaticBoolP(expr, env) {
  if (al_eq(expr, true)) {
    return true;
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else {
    const hn = String(head(expr));
    if ((!(xarEnvRmap(env).get(hn) === null))) {
      return null;
    } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
      return (al_truthy(xarProperListP(tail(expr))) ? xarAllStaticBoolP(tail(expr), env) : null);
    } else {
      return xarBoolHeadP(hn);
    }
  }
}

/**
 * Wrap a rendered expression in `al_truthy(...)` to enforce Alien truthiness (only `nil` is false;
 * `0`, `""`, `[]` are truthy).
 */
function xarTruthyCall(s, lang) {
  return ("al_truthy(" + s + ")");
}

/** Negate a rendered boolean condition using Python `not` or JS/TS/Rust `!`. */
function xarNotStr(s, lang) {
  if (al_equal(lang, "py")) {
    return ("(not " + s + ")");
  } else {
    return ("(!" + xarWrapRecv(s) + ")");
  }
}

/** Map logical `and`/`or` to `and`/`or` in Python and `&&`/`||` in JS/TS/Rust. */
function xarCondOp(hn, lang) {
  if (al_equal(hn, "and")) {
    if (al_equal(lang, "py")) {
      return "and";
    } else {
      return "&&";
    }
  } else if (al_equal(lang, "py")) {
    return "or";
  } else {
    return "||";
  }
}

/** Render a list of operand expressions as host boolean conditions for short-circuit `and`/`or`. */
function xarRenderCondList(xs, env, stbl, lang, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarRenderCondList(tail(xs), env, stbl, lang, cons(xarRenderCond(head(xs), env, stbl, lang), acc));
  }
}

function xarCmpHeadP(hn) {
  return (
    al_equal(hn, "=") ||
    (
      al_equal(hn, "fx=") ||
      (
        al_equal(hn, "f64=") ||
        (
          al_equal(hn, "<") ||
          (
            al_equal(hn, "fx<") ||
            (
              al_equal(hn, "f64<") ||
              (
                al_equal(hn, "<=") ||
                (
                  al_equal(hn, "fx<=") ||
                  (
                    al_equal(hn, "f64<=") ||
                    (
                      al_equal(hn, ">") ||
                      (
                        al_equal(hn, "fx>") ||
                        (
                          al_equal(hn, "f64>") ||
                          (al_equal(hn, ">=") || (al_equal(hn, "fx>=") || al_equal(hn, "f64>=")))
                        )
                      )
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

function xarWrapAlBool(s, lang) {
  if ((al_equal(lang, "py") || al_truthy(xarStrEq2(lang, "js", "ts")))) {
    return ("al_bool(" + s + ")");
  } else {
    return s;
  }
}

function xarRawBoolCallP(hn, n) {
  return (
    (al_equal(hn, "not") && (n === 1n))
      ? true
      : (
        (al_equal(hn, "null") && (n === 1n))
          ? true
          : al_or(
            (al_truthy(xarStrEq2(hn, "map-has", "has")) ? al_bool((n === 2n)) : null),
            () => (
              ((al_equal(hn, "i64-vecp") ||
                  al_equal(hn, "f64-vecp") ||
                  al_equal(hn, "f32-vecp") ||
                  al_equal(hn, "i32-vecp") ||
                  al_equal(hn, "u8-vecp")) &&
                (n === 1n))
                ? true
                : (al_truthy(xarCmpHeadP(hn)) ? al_bool((n >= 2n)) : null)
            )
          )
      )
  );
}

function xarPyNumEqChain(vals, acc) {
  if (((vals === null) || (tail(vals) === null))) {
    if ((acc === null)) {
      return "True";
    } else if ((tail(acc) === null)) {
      return head(acc);
    } else {
      return ("(" + stringJoin(reverse(acc), " and ") + ")");
    }
  } else {
    return xarPyNumEqChain(tail(vals), cons(("al_num_eq(" + head(vals) + ", " + head(tail(vals)) + ")"), acc));
  }
}

/**
 * Render host-boolean primitive calls without al_bool(...) wrapper (returns nil if not such a call).
 * Used directly in condition position (xar-render-cond) and wrapped with al_bool(...) in value position
 * for py/js/ts so predicates return True/None (py) or true/null (js/ts) instead of False/false.
 */
function xarRenderRawBoolCall(hn, args, n, env, stbl, lang) {
  if ((al_equal(hn, "not") && (n === 1n))) {
    return xarNotStr(xarRenderCond(head(args), env, stbl, lang), lang);
  } else if ((al_equal(hn, "null") && (n === 1n))) {
    const a0 = xarRenderExpr(head(args), env, stbl, lang);
    if (al_equal(lang, "py")) {
      return ("(" + a0 + " is None)");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return ("(" + a0 + " === null)");
    } else {
      return (xarWrapRecv(a0) + ".is_none()");
    }
  } else if ((al_truthy(xarStrEq2(hn, "map-has", "has")) && (n === 2n))) {
    const m = xarRenderExpr(head(args), env, stbl, lang);
    const k = xarRenderExpr(head(tail(args)), env, stbl, lang);
    if (al_equal(lang, "py")) {
      return ("(" + k + " in " + m + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (xarWrapRecv(m) + ".has(" + k + ")");
    } else {
      return (xarWrapRecv(m) + ".contains_key(" + k + ")");
    }
  } else if (((al_equal(hn, "i64-vecp") ||
      al_equal(hn, "f64-vecp") ||
      al_equal(hn, "f32-vecp") ||
      al_equal(hn, "i32-vecp") ||
      al_equal(hn, "u8-vecp")) &&
    (n === 1n))) {
    const v = xarRenderExpr(head(args), env, stbl, lang);
    const jsCtor = (al_equal(hn, "f64-vecp") ? "Float64Array" : (al_equal(hn, "f32-vecp") ? "Float32Array" : (al_equal(hn, "i32-vecp") ? "Int32Array" : (al_equal(hn, "u8-vecp") ? "Uint8Array" : null))));
    if (al_equal(lang, "py")) {
      return ("isinstance(" + v + ", list)");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      if ((jsCtor === null)) {
        return ("Array.isArray(" + v + ")");
      } else {
        return ("(" + v + " instanceof " + jsCtor + ")");
      }
    } else {
      return (xarSanitizeIdent(hn, "rust", xarEnvKw(env)) + "(" + v + ")");
    }
  } else if (((al_equal(hn, "=") || al_equal(hn, "fx=") || al_equal(hn, "f64=")) &&
    (n >= 2n) &&
    al_equal(lang, "py"))) {
    return xarPyNumEqChain(xarRenderExprList(args, env, stbl, lang, null), null);
  } else if ((al_truthy(xarCmpHeadP(hn)) && (n >= 2n))) {
    return xarRenderInfixRaw(hn, args, env, stbl, lang);
  } else {
    return null;
  }
}

/** Render EXPR as a host-language boolean condition with Alien truthiness. */
function xarRenderCond(expr, env, stbl, lang) {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? String(head(expr)) : "");
  const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    return xarNotStr(xarRenderCond(head(args), env, stbl, lang), lang);
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    return xarFmtBinChain(xarRenderCondList(args, env, stbl, lang, null), xarCondOp(hn, lang), xarLangUnit(lang), 96n);
  } else {
    const rb = (
      ((!al_truthy(local)) && pairp(expr) && symbolp(head(expr)))
        ? xarRenderRawBoolCall(hn, args, n, env, stbl, lang)
        : null
    );
    if ((!(rb === null))) {
      return rb;
    } else {
      const s = xarRenderExpr(expr, env, stbl, lang);
      if (al_truthy(xarStaticBoolP(expr, env))) {
        return s;
      } else {
        return xarTruthyCall(s, lang);
      }
    }
  }
}

/**
 * Return true for side-effect-free atomic expressions safe to duplicate in a conditional `or`
 * expression.
 */
function xarAtomExprP(e) {
  return (
    symbolp(e) ||
    (numberp(e) || (f64p(e) || (stringp(e) || (al_bool((e === null)) || al_eq(e, true)))))
  );
}

/** Check whether every operand of an `and`/`or` chain statically produces only `t`/`nil`. */
function xarAllStaticBoolP(xs, env) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xarStaticBoolP(head(xs), env))) {
    return xarAllStaticBoolP(tail(xs), env);
  } else {
    return null;
  }
}

/** Format a single-branch conditional expression inline when short, or across indented lines when long or multi-line. */
/** @param {string} fc @param {string} thn @param {string} els @param {string} lang @returns {string} */
function xarFmtCondExpr(fc, thn, els, lang) {
  const u = xarLangUnit(lang);
  const inline = xarLangCase(lang, ("(" + thn + " if " + fc + " else " + els + ")"), ("(" + fc + " ? " + thn + " : " + els + ")"), ("(if " + fc + " { " + thn + " } else { " + els + " })"));
  if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
    return inline;
  } else {
    return xarLangCase(lang, ("(\n" + u + xarIndentCont(thn, u) + "\n" + u + "if " + xarIndentCont(fc, u) + "\n" + u + "else " + xarIndentCont(els, u) + "\n)"), ("(\n" + u + xarIndentCont(fc, u) + "\n" + u + u + "? " + xarIndentCont(thn, (u + u)) + "\n" + u + u + ": " + xarIndentCont(els, (u + u)) + "\n)"), ("if " + xarIndentCont(fc, u) + " {\n" + u + xarIndentCont(thn, u) + "\n} else {\n" + u + xarIndentCont(els, u) + "\n}"));
  }
}

/**
 * Lower value-position `and`/`or` into short-circuit ternaries or `al_or` thunks so the deciding
 * operand is returned without re-evaluation.
 */
function xarAndorValueStr(hn, first, restS, firstS, firstBool, allBool, env, stbl, lang) {
  if (al_truthy(allBool)) {
    const op = xarCondOp(hn, lang);
    const u = xarLangUnit(lang);
    const inline = ("(" + firstS + " " + op + " " + restS + ")");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return inline;
    } else {
      return ("(\n" + u + xarIndentCont(firstS, u) + " " + op + "\n" + u + xarIndentCont(restS, u) + "\n)");
    }
  } else if ((al_truthy(firstBool) && al_equal(hn, "and"))) {
    const fc = xarRenderCond(first, env, stbl, lang);
    return xarFmtCondExpr(fc, restS, xarLitNil(lang), lang);
  } else if ((al_truthy(firstBool) && al_equal(hn, "or"))) {
    const fc = xarRenderCond(first, env, stbl, lang);
    return xarFmtCondExpr(fc, xarLitTrue(lang), restS, lang);
  } else if (al_equal(hn, "and")) {
    const c = xarTruthyCall(firstS, lang);
    return xarFmtCondExpr(c, restS, xarLitNil(lang), lang);
  } else if (al_truthy(xarAtomExprP(first))) {
    const c = xarTruthyCall(firstS, lang);
    return xarFmtCondExpr(c, firstS, restS, lang);
  } else {
    const u = xarLangUnit(lang);
    const inline = xarLangCase(lang, ("al_or(" + firstS + ", lambda: " + restS + ")"), ("al_or(" + firstS + ", () => " + restS + ")"), ("al_or(" + firstS + ", || " + restS + ")"));
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return inline;
    } else {
      return xarLangCase(lang, ("al_or(\n" + u + xarIndentCont(firstS, u) + ",\n" + u + "lambda: " + xarIndentCont(restS, u) + "\n)"), ("al_or(\n" + u + xarIndentCont(firstS, u) + ",\n" + u + "() => " + xarIndentCont(restS, u) + "\n)"), ("al_or(\n" + u + xarIndentCont(firstS, u) + ",\n" + u + "|| " + xarIndentCont(restS, u) + "\n)"));
    }
  }
}

/** `and` / `or` in value position: Alien returns the deciding operand, nil is the only false. */
function xarRenderAndorTail(hn, args, env, stbl, lang) {
  const first = head(args);
  const rest = tail(args);
  if ((rest === null)) {
    return [xarRenderExpr(first, env, stbl, lang), xarStaticBoolP(first, env)];
  } else {
    const firstS = xarRenderExpr(first, env, stbl, lang);
    const firstBool = xarStaticBoolP(first, env);
    const [restS, restBool] = xarRenderAndorTail(hn, rest, env, stbl, lang);
    const allBool = (al_truthy(firstBool) ? restBool : null);
    return [xarAndorValueStr(hn, first, restS, firstS, firstBool, allBool, env, stbl, lang), allBool];
  }
}

/** Render Alien `and`/`or` forms preserving short-circuiting and value-returning semantics for 0, 1, and multi-argument calls. */
function xarRenderAndor(hn, args, env, stbl, lang) {
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if (al_equal(hn, "and")) {
      return xarLitTrue(lang);
    } else {
      return xarLitNil(lang);
    }
  } else if ((n === 1n)) {
    return xarRenderExpr(head(args), env, stbl, lang);
  } else {
    const [s, _b] = xarRenderAndorTail(hn, args, env, stbl, lang);
    return s;
  }
}

/** Wrap a rendered integer expression to the 61-bit fixnum range. */
function xarFxWrap(s) {
  return ("al_wrap(" + s + ")");
}

/**
 * Identify fixnum arithmetic/shift ops (`fx+`, `fx-`, `fx*`, `fx/`, `fxshl`) whose result must wrap
 * to signed 61-bit range.
 */
function xarFxWrapOpP(hn) {
  return (
    al_equal(hn, "fx+") ||
    (al_equal(hn, "fx-") || (al_equal(hn, "fx*") || (al_equal(hn, "fx/") || al_equal(hn, "fxshl"))))
  );
}

/**
 * Master list of `al_*` semantics helpers and `sym` whose calls trigger conditional prelude emission
 * and identifier reservation.
 */
function xarHelperNames() {
  return [
    "al_truthy",
    "al_bool",
    "al_num_eq",
    "al_or",
    "al_eq",
    "al_equal",
    "al_at",
    "al_vec_ref",
    "al_map_get_or",
    "al_vec_get_or",
    "al_list_head_or",
    "al_div",
    "al_mod",
    "al_wrap",
    "al_len",
    "al_sub",
    "al_bytes",
    "al_int",
    "al_idx",
    "sym"
  ];
}

/**
 * Scan rendered output for `<helper>(` occurrences to emit only the prelude helpers actually
 * referenced.
 */
function xarHelpersUsedLoop(hs, body, acc) {
  if ((hs === null)) {
    return reverse(acc);
  } else {
    return xarHelpersUsedLoop(tail(hs), body, (al_truthy(xarStrContainsP(body, (head(hs) + "("))) ? cons(head(hs), acc) : acc));
  }
}

/**
 * Emit Python implementations of the referenced `al_*` and `sym` helpers preserving Alien truthiness,
 * byte strings, and 61-bit wrap.
 */
function xarPreludePy(used) {
  return ((
    used.has("sym")
      ? ("class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)\n" + "    __slots__ = (\"name\",)\n" + "    def __init__(self, name): self.name = name\n" + "    def __repr__(self): return self.name\n" + "_al_syms = {}\n" + "def sym(s): return _al_syms.setdefault(s, _AlSym(s))\n")
      : ""
  ) + (
    used.has("al_truthy")
      ? "def al_truthy(x): return x is not None and x is not False  # only nil is false (0, \"\", [] are true)\n"
      : ""
  ) + (
    used.has("al_bool")
      ? "def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)\n"
      : ""
  ) + (
    used.has("al_num_eq")
      ? "def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)\n"
      : ""
  ) + (
    used.has("al_or")
      ? "def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand\n"
      : ""
  ) + (
    used.has("al_eq")
      ? ("def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None\n" + "    if a is b: return True\n" + "    if (a is None or a is False) and (b is None or b is False): return True\n" + "    return True if (type(a) is int and type(b) is int and a == b) else None\n")
      : ""
  ) + (
    used.has("al_equal")
      ? ("def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None\n" + "    if a is b: return True\n" + "    if (a is None or a is False) and (b is None or b is False): return True\n" + "    if type(a) is not type(b): return None\n" + "    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None\n" + "    if isinstance(a, dict):\n" + "        if len(a) != len(b): return None\n" + "        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}\n" + "        for k, v in a.items():\n" + "            hit = bm.get((type(k), k))\n" + "            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None\n" + "        return True\n" + "    if hasattr(a, \"__dataclass_fields__\"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None\n" + "    return True if a == b else None\n")
      : ""
  ) + (
    used.has("al_div")
      ? ("def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error\n" + "    if type(a) is int and type(b) is int: return a // b\n" + "    if type(a) is float and type(b) is float:\n" + "        if b == 0.0:\n" + "            if a == 0.0 or a != a: return float(\"nan\")\n" + "            return float(\"-inf\") if ((a < 0.0) != (str(b) == \"-0.0\")) else float(\"inf\")\n" + "        return a / b\n" + "    raise TypeError(\"Cannot mix integer and float operands\")\n")
      : ""
  ) + (
    used.has("al_int")
      ? ("def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n" + "    if type(x) is int: return x\n" + "    if type(x) is float:\n" + "        if x != x or x == float(\"inf\") or x == float(\"-inf\"): raise ValueError(\"int of a non-finite float\")\n" + "        return int(x)\n" + "    if type(x) is str:\n" + "        i, n = 0, len(x)\n" + "        while i < n and x[i] in \" \\t\\n\\r\": i += 1\n" + "        j = i + 1 if i < n and x[i] in \"+-\" else i\n" + "        k = j\n" + "        while k < n and \"0\" <= x[k] <= \"9\": k += 1\n" + "        return int(x[i:k]) if k > j else 0\n" + "    raise TypeError(\"int: unsupported operand\")\n")
      : ""
  ) + (
    used.has("al_at")
      ? ("def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n" + "    if v is None: return None\n" + "    return v.encode(\"utf-8\", \"surrogateescape\")[i] if isinstance(v, str) else v[i]\n")
      : ""
  ) + (
    used.has("al_len")
      ? ("def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count\n" + "    return len(v.encode(\"utf-8\", \"surrogateescape\")) if isinstance(v, str) else len(v)\n")
      : ""
  ) + (
    used.has("al_sub")
      ? ("def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes\n" + "    if not isinstance(s, str): return s[i:j]\n" + "    return s.encode(\"utf-8\", \"surrogateescape\")[i:j].decode(\"utf-8\", \"surrogateescape\")\n")
      : ""
  ) + (
    used.has("al_vec_ref")
      ? "def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error\n"
      : ""
  ) + (
    used.has("al_map_get_or")
      ? ("def al_map_get_or(m, k, d):  # preserves nil values when key is present\n" + "    if not isinstance(m, dict): raise TypeError(\"map-get-or: expected map\")\n" + "    return m[k] if k in m else d\n")
      : ""
  ) + (
    used.has("al_vec_get_or")
      ? ("def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default\n" + "    if not isinstance(v, list): raise TypeError(\"vec-get-or: expected vec\")\n" + "    if type(i) is not int: raise TypeError(\"index must be an integer\")\n" + "    k = i + len(v) if i < 0 else i\n" + "    return v[k] if 0 <= k < len(v) else d\n")
      : ""
  ) + (
    used.has("al_list_head_or")
      ? ("def al_list_head_or(xs, d):  # head of list or default when empty\n" + "    if xs is None: return d\n" + "    if not isinstance(xs, (list, tuple)): raise TypeError(\"list-head-or: expected list\")\n" + "    return d if len(xs) == 0 else xs[0]\n")
      : ""
  ) + (
    used.has("al_wrap")
      ? "def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits\n"
      : ""
  ));
}

/**
 * Emit JS or TypeScript implementations of the referenced `al_*` and `sym` helpers (BigInt
 * arithmetic, UTF-8 byte strings, structural `equal`).
 */
function xarPreludeJs(used, ts) {
  const a = (al_truthy(ts) ? ": any" : "");
  const r = (al_truthy(ts) ? ": any" : "");
  return ((
    used.has("sym")
      ? ("const sym = (s" + (al_truthy(ts) ? ": string" : "") + ")" + (al_truthy(ts) ? ": symbol" : "") + " => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name\n")
      : ""
  ) + (
    used.has("al_truthy")
      ? ("const al_truthy = (x" + a + ") => x !== null && x !== undefined && x !== false; // only nil is false (0, \"\", [] are true)\n")
      : ""
  ) + (
    used.has("al_bool")
      ? ("const al_bool = (x" + a + ")" + r + " => (x ? true : null); // Alien predicates return true or null (nil)\n")
      : ""
  ) + (
    used.has("al_or")
      ? ("const al_or = (a" + a + ", b" + a + ") => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand\n")
      : ""
  ) + (
    used.has("al_eq")
      ? ("const al_eq = (a" + a + ", b" + a + ")" + r + " => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)\n")
      : ""
  ) + (
    used.has("al_equal")
      ? ("function al_equal(a" + a + ", b" + a + ")" + r + " { // equal: structural; returns true or null\n" + "  if (a === b) return true;\n" + "  if (Array.isArray(a) !== Array.isArray(b)) return null;\n" + "  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;\n" + "  if (a && b && typeof a === \"object\" && typeof b === \"object\") {\n" + "    if (a.constructor !== b.constructor) return null;\n" + "    const ka = Object.keys(a), kb = Object.keys(b);\n" + "    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;\n" + "  }\n" + "  return null;\n" + "}\n")
      : ""
  ) + (
    (used.has("al_at") || used.has("al_len") || used.has("al_sub"))
      ? ("function al_bytes(s" + a + ")" + r + " { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF\n" + "  const out" + (al_truthy(ts) ? ": number[]" : "") + " = [];\n" + "  for (const ch of s) {\n" + "    const c = ch.codePointAt(0)" + (al_truthy(ts) ? "!" : "") + ";\n" + "    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);\n" + "    else for (const b of new TextEncoder().encode(ch)) out.push(b);\n" + "  }\n" + "  return Uint8Array.from(out);\n" + "}\n")
      : ""
  ) + (
    (used.has("al_idx") ||
      used.has("al_at") ||
      used.has("al_sub") ||
      used.has("al_vec_ref") ||
      used.has("al_vec_get_or"))
      ? ("function al_idx(i" + a + ")" + (al_truthy(ts) ? ": number" : "") + " { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien\n" + "  if (typeof i !== \"bigint\") throw new TypeError(\"index must be an integer\");\n" + "  return Number(i);\n" + "}\n")
      : ""
  ) + (
    used.has("al_at")
      ? ("function al_at(v" + a + ", i" + a + ")" + r + " { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)\n" + "  if (v === null) return null;\n" + "  const b = typeof v === \"string\" ? al_bytes(v) : v; // strings are byte strings (UTF-8)\n" + "  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);\n" + "  if (k < 0 || k >= b.length) throw new Error(\"Index out of bounds\");\n" + "  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt\n" + "}\n")
      : ""
  ) + (
    used.has("al_len")
      ? ("function al_len(v" + a + ")" + r + " { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)\n" + "  return BigInt(typeof v === \"string\" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));\n" + "}\n")
      : ""
  ) + (
    used.has("al_sub")
      ? ("function al_sub(s" + a + ", i" + a + ", j" + a + ")" + r + " { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)\n" + "  if (typeof s !== \"string\") return s.slice(al_idx(i), al_idx(j));\n" + "  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));\n" + "}\n")
      : ""
  ) + (
    used.has("al_vec_ref")
      ? ("function al_vec_ref(v" + a + ", i" + a + ")" + r + " { // negative i counts from the end; out of range is an error\n" + "  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);\n" + "  if (k < 0 || k >= v.length) throw new Error(\"Index out of bounds\");\n" + "  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt\n" + "}\n")
      : ""
  ) + (
    used.has("al_map_get_or")
      ? ("function al_map_get_or(m" + a + ", k" + a + ", d" + a + ")" + r + " { // preserves nil values when key is present\n" + "  if (!(m instanceof Map)) throw new TypeError(\"map-get-or: expected map\");\n" + "  return m.has(k) ? m.get(k) : d;\n" + "}\n")
      : ""
  ) + (
    used.has("al_vec_get_or")
      ? ("function al_vec_get_or(v" + a + ", i" + a + ", d" + a + ")" + r + " { // negative i counts from the end; out of range returns default\n" + "  if (!Array.isArray(v)) throw new TypeError(\"vec-get-or: expected vec\");\n" + "  const idx = al_idx(i);\n" + "  const k = idx < 0 ? v.length + idx : idx;\n" + "  return (k >= 0 && k < v.length) ? v[k] : d;\n" + "}\n")
      : ""
  ) + (
    used.has("al_list_head_or")
      ? ("function al_list_head_or(xs" + a + ", d" + a + ")" + r + " { // head of list or default\n" + "  if (xs === null || xs === undefined) return d;\n" + "  if (!Array.isArray(xs)) throw new TypeError(\"list-head-or: expected list\");\n" + "  return xs.length === 0 ? d : xs[0];\n" + "}\n")
      : ""
  ) + (
    used.has("al_int")
      ? ("function al_int(x" + a + ")" + r + " { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; \"12abc\" -> 12, \"abc\" -> 0)\n" + "  if (typeof x === \"bigint\") return x;\n" + "  if (typeof x === \"number\") { if (!Number.isFinite(x)) throw new RangeError(\"int of a non-finite float\"); return BigInt(Math.trunc(x)); }\n" + "  if (typeof x === \"string\") { const m = /^[ \\t\\n\\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }\n" + "  throw new TypeError(\"int: unsupported operand\");\n" + "}\n")
      : ""
  ) + (
    used.has("al_div")
      ? ("function al_div(a" + a + ", b" + a + ")" + r + " { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error\n" + "  if (typeof a === \"bigint\" && typeof b === \"bigint\") {\n" + "    if (b === 0n) throw new Error(\"division by zero\");\n" + "    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;\n" + "  }\n" + "  if (typeof a === \"number\" && typeof b === \"number\") return a / b;\n" + "  throw new TypeError(\"Cannot mix integer and float operands\");\n" + "}\n")
      : ""
  ) + (
    used.has("al_mod")
      ? ("function al_mod(a" + a + ", b" + a + ")" + r + " { // integer floored modulo: result has the sign of b\n" + "  if (typeof a !== \"bigint\" || typeof b !== \"bigint\") throw new TypeError(\"mod expects integer operands\");\n" + "  if (b === 0n) throw new Error(\"division by zero\");\n" + "  const m = a % b;\n" + "  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;\n" + "}\n")
      : ""
  ) + (
    used.has("al_wrap")
      ? ("const al_wrap = (x" + a + ")" + r + " => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)\n")
      : ""
  ));
}

/**
 * Emit Rust semantics comments and `al_div`/`al_mod`/`al_wrap` helpers for any `al_*` calls present
 * in the view.
 */
function xarPreludeRust(used) {
  return ((
    (used.has("al_truthy") ||
      used.has("al_or") ||
      used.has("al_eq") ||
      used.has("al_equal") ||
      used.has("al_at") ||
      used.has("al_vec_ref") ||
      used.has("al_map_get_or") ||
      used.has("al_vec_get_or") ||
      used.has("al_list_head_or"))
      ? ("// al_truthy(v): false only for nil (0, \"\", empty vec are true); al_or(a, f): first non-nil\n" + "// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end\n" + "// al_vec_ref(v, i): negative i counts from the end, out of range is an error\n" + "// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default\n")
      : ""
  ) + (
    used.has("al_div")
      ? "fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored\n"
      : ""
  ) + (
    used.has("al_mod")
      ? "fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored\n"
      : ""
  ) + (
    used.has("al_wrap")
      ? "fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits\n"
      : ""
  ));
}

/**
 * Definitions for exactly the al_* helpers that BODY calls (empty when none).
 * Remove a specific helper name from a used-helper list (used to omit `sym` from Rust preludes).
 */
function xarDropName(xs, n) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), n)) {
    return xarDropName(tail(xs), n);
  } else {
    return cons(head(xs), xarDropName(tail(xs), n));
  }
}

/**
 * Emit the minimal prelude block defining every `al_*`/`sym` helper called in the rendered body,
 * including transitive dependencies.
 */
function xarRenderPrelude(body, lang) {
  const names0 = xarHelpersUsedLoop(xarHelperNames(), body, null);
  const names = (al_equal(lang, "rust") ? xarDropName(names0, "sym") : names0);
  if ((names === null)) {
    return "";
  } else {
    const nset = xarListToSet(names);
    const used0 = (nset.has("al_or") ? mapPut(nset, "al_truthy", true) : nset);
    const used = (
      (used0.has("al_at") ||
        used0.has("al_sub") ||
        used0.has("al_vec_ref") ||
        used0.has("al_vec_get_or"))
        ? mapPut(used0, "al_idx", true)
        : used0
    );
    const cmt = (al_equal(lang, "py") ? "# " : "// ");
    const code = (al_equal(lang, "py") ? xarPreludePy(used) : (al_equal(lang, "js") ? xarPreludeJs(used, null) : (al_equal(lang, "ts") ? xarPreludeJs(used, true) : xarPreludeRust(used))));
    return (cmt + "Alien semantics helpers used below\n" + code);
  }
}

/**
 * Parenthesize negative literals or unbracketed compound expressions before attaching method/indexing
 * suffixes.
 */
function xarWrapRecv(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return "()";
  } else {
    const c0 = al_at(s, 0n);
    const c1 = al_at(s, -1n);
    if (((c0 === 45n) ||
      (al_truthy(xarStrContainsP(s, " ")) &&
        (!((c0 === 40n) && (c1 === 41n))) &&
        (!((c0 === 91n) && (c1 === 93n)))))) {
      return ("(" + s + ")");
    } else {
      return s;
    }
  }
}

/**
 * Host literal for an f64: finite values print as their shortest round-trip text; +-inf (an overflowing literal such
 * as 1e999) and NaN have no bare-text form in any target language.
 */
function xarF64Lit(x, lang) {
  const t0 = String(x);
  if ((!(x === x))) {
    if (al_equal(lang, "py")) {
      return "float('nan')";
    } else if (al_equal(lang, "rust")) {
      return "f64::NAN";
    } else {
      return "NaN";
    }
  } else if (al_equal(t0, "inf")) {
    if (al_equal(lang, "py")) {
      return "float('inf')";
    } else if (al_equal(lang, "rust")) {
      return "f64::INFINITY";
    } else {
      return "Infinity";
    }
  } else if (al_equal(t0, "-inf")) {
    if (al_equal(lang, "py")) {
      return "(-float('inf'))";
    } else if (al_equal(lang, "rust")) {
      return "f64::NEG_INFINITY";
    } else {
      return "(-Infinity)";
    }
  } else {
    return t0;
  }
}

/**
 * Render an integer or f64 literal using BigInt `n` suffixes in JS/TS and finite/NaN/Inf host syntax
 * for floats.
 */
function xarNumLit(x, lang) {
  if (f64p(x)) {
    return xarF64Lit(x, lang);
  } else if ((al_equal(lang, "js") || al_equal(lang, "ts"))) {
    return xarRenderIntLit(x, lang);
  } else {
    return String(x);
  }
}

/**
 * Return true only for finite `f64` values (excluding NaN, `inf`, and `-inf`) that are valid in
 * native match/case patterns.
 */
function xarFiniteF64P(x) {
  return (
    f64p(x)
      ? (
        (x === x)
          ? (() => {
            const s = String(x);
            return (al_bool((!(al_equal(s, "inf")))) && al_bool((!(al_equal(s, "-inf")))));
          })()
          : null
      )
      : null
  );
}

/**
 * Render a quoted proper list as a host list/vec literal, or fold an improper dotted tail into nested
 * `cons(...)` calls.
 */
function xarRenderQuoteList(xs, lang, acc) {
  if ((xs === null)) {
    const items = reverse(acc);
    return xarFmtDelim((al_equal(lang, "rust") ? "vec![" : "["), "]", items, xarLangUnit(lang), null, 100n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarRenderQuoteList(tail(xs), lang, cons(xarRenderQuote(head(xs), lang), acc));
  } else {
    const rhead = xarRenderQuote(xs, lang);
    const rrev = acc;
    return xarFoldConsPair(rrev, rhead);
  }
}

/**
 * Fold reversed leading elements of a dotted pair onto a rendered tail string via nested `cons(head,
 * tail)`.
 */
function xarFoldConsPair(ritems, tailStr) {
  if ((ritems === null)) {
    return tailStr;
  } else {
    return xarFoldConsPair(tail(ritems), ("cons(" + head(ritems) + ", " + tailStr + ")"));
  }
}

/**
 * Render any quoted Alien datum (nil, bool, int, float, string, interned `sym(...)`, vector, list, or
 * dotted pair) into host syntax.
 */
function xarRenderQuote(q, lang) {
  if ((q === null)) {
    return xarLitNil(lang);
  } else if (al_eq(q, true)) {
    return xarLitTrue(lang);
  } else if (numberp(q)) {
    return xarRenderIntLit(q, lang);
  } else if (f64p(q)) {
    return xarF64Lit(q, lang);
  } else if (stringp(q)) {
    return xarEscapeStr(q);
  } else if (symbolp(q)) {
    return ("sym(" + xarEscapeStr(String(q)) + ")");
  } else if (vecp(q)) {
    return xarRenderQuoteList(xarVecToList(q), lang, null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarRenderQuoteList(tail(q), lang, null);
    } else {
      return xarRenderQuoteList(q, lang, null);
    }
  } else {
    return xarEscapeStr(formatSexp(q));
  }
}

/**
 * Render a quasiquoted list into host list/vec syntax, expanding top-level splices as `*expr`/`...expr`
 * in Py/JS/TS or `unquote_splicing(expr)` in Rust and improper tails via `cons(...)`.
 */
function xarRenderQqList(xs, env, stbl, lang, depth, proper, acc) {
  if ((xs === null)) {
    const inner = stringJoin(reverse(acc), ", ");
    if (al_equal(lang, "rust")) {
      return ("vec![" + inner + "]");
    } else {
      return ("[" + inner + "]");
    }
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    const it = head(xs);
    const el = (
      ((depth === 1n) &&
        al_truthy(proper) &&
        pairp(it) &&
        symbolp(head(it)) &&
        al_eq(head(it), sym("unquote-splicing")) &&
        pairp(tail(it)))
        ? (() => {
          const es = xarRenderExpr(head(tail(it)), env, stbl, lang);
          if (al_equal(lang, "py")) {
            return ("*" + xarWrapRecv(es));
          } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
            return ("..." + xarWrapRecv(es));
          } else {
            return ("unquote_splicing(" + es + ")");
          }
        })()
        : xarRenderQq(it, env, stbl, lang, depth)
    );
    return xarRenderQqList(tail(xs), env, stbl, lang, depth, proper, cons(el, acc));
  } else {
    return xarFoldConsPair(acc, xarRenderQq(xs, env, stbl, lang, depth));
  }
}

/**
 * Render a quasiquoted template while tracking nesting depth so `unquote`/`unquote-splicing` evaluate
 * only at depth 1 and quoted data never gets misparsed as host code.
 */
function xarRenderQq(q, env, stbl, lang, depth) {
  if (((q === null) || al_eq(q, true) || numberp(q) || f64p(q) || stringp(q) || symbolp(q))) {
    return xarRenderQuote(q, lang);
  } else if (vecp(q)) {
    return xarRenderQqList(xarVecToList(q), env, stbl, lang, depth, true, null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return xarRenderExpr(head(tail(q)), env, stbl, lang);
      } else {
        const inner = xarRenderQq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1n)));
        if (al_equal(lang, "rust")) {
          return ("vec![sym(\"unquote\"), " + inner + "]");
        } else {
          return ("[sym(\"unquote\"), " + inner + "]");
        }
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      if ((depth === 1n)) {
        return ("unquote_splicing(" + xarRenderExpr(head(tail(q)), env, stbl, lang) + ")");
      } else {
        const inner = xarRenderQq(head(tail(q)), env, stbl, lang, al_wrap((depth - 1n)));
        if (al_equal(lang, "rust")) {
          return ("vec![sym(\"unquote-splicing\"), " + inner + "]");
        } else {
          return ("[sym(\"unquote-splicing\"), " + inner + "]");
        }
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q)))) {
      const inner = xarRenderQq(head(tail(q)), env, stbl, lang, al_wrap((depth + 1n)));
      if (al_equal(lang, "rust")) {
        return ("vec![sym(\"quasiquote\"), " + inner + "]");
      } else {
        return ("[sym(\"quasiquote\"), " + inner + "]");
      }
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarRenderQqList(tail(q), env, stbl, lang, depth, xarProperListP(tail(q)), null);
    } else {
      return xarRenderQqList(q, env, stbl, lang, depth, xarProperListP(q), null);
    }
  } else {
    return xarEscapeStr(formatSexp(q));
  }
}

/** Render a list of argument expressions into host syntax strings in evaluation order. */
function xarRenderExprList(xs, env, stbl, lang, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarRenderExprList(tail(xs), env, stbl, lang, cons(xarRenderExpr(head(xs), env, stbl, lang), acc));
  } else {
    return reverse(cons(xarRenderExpr(xs, env, stbl, lang), acc));
  }
}

/**
 * Map arithmetic, bitwise, comparison, and boolean builtins to their target-language infix operator
 * token.
 */
function xarInfixOp(hn, lang) {
  if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
    return "+";
  } else if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
    return "-";
  } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
    return "*";
  } else if (al_truthy(xarStrEq2(hn, "/", "fx/"))) {
    if (al_equal(lang, "py")) {
      return "//";
    } else {
      return "/";
    }
  } else if (al_equal(hn, "f64/")) {
    return "/";
  } else if (al_truthy(xarStrEq2(hn, "mod", "fxmod"))) {
    return "%";
  } else if (al_equal(hn, "fxand")) {
    return "&";
  } else if (al_equal(hn, "fxor")) {
    return "|";
  } else if (al_equal(hn, "fxxor")) {
    return "^";
  } else if (al_equal(hn, "fxshl")) {
    return "<<";
  } else if (al_equal(hn, "fxshr")) {
    return ">>";
  } else if ((al_equal(hn, "<") || al_equal(hn, "fx<") || al_equal(hn, "f64<"))) {
    return "<";
  } else if ((al_equal(hn, "<=") || al_equal(hn, "fx<=") || al_equal(hn, "f64<="))) {
    return "<=";
  } else if ((al_equal(hn, ">") || al_equal(hn, "fx>") || al_equal(hn, "f64>"))) {
    return ">";
  } else if ((al_equal(hn, ">=") || al_equal(hn, "fx>=") || al_equal(hn, "f64>="))) {
    return ">=";
  } else if ((al_equal(hn, "=") ||
    al_equal(hn, "fx=") ||
    al_equal(hn, "f64=") ||
    al_equal(hn, "eq") ||
    al_equal(hn, "equal"))) {
    if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return "===";
    } else {
      return "==";
    }
  } else if (al_equal(hn, "and")) {
    if (al_equal(lang, "py")) {
      return "and";
    } else {
      return "&&";
    }
  } else if (al_equal(hn, "or")) {
    if (al_equal(lang, "py")) {
      return "or";
    } else {
      return "||";
    }
  } else {
    return null;
  }
}

/**
 * Render an infix operator expression and apply 61-bit `al_wrap` when the head is a wrapping fixnum
 * op.
 */
function xarRenderInfix(hn, args, env, stbl, lang) {
  const s = xarRenderInfixRaw(hn, args, env, stbl, lang);
  if ((al_truthy(xarFxWrapOpP(hn)) && (xarProperListLen(args) >= 1n))) {
    return xarFxWrap(s);
  } else {
    return s;
  }
}

/** Left-fold a floored helper call: (/ a b c) -> al_div(al_div(a, b), c) */
function xarRenderHelperFold(fn, vals, acc) {
  if ((vals === null)) {
    return acc;
  } else {
    return xarRenderHelperFold(fn, tail(vals), (fn + "(" + acc + ", " + head(vals) + ")"));
  }
}

/**
 * Render 0-ary identity, unary negation/pass-through, or n-ary parenthesized infix chains for
 * operator builtins.
 */
function xarRenderInfixRaw(hn, args, env, stbl, lang) {
  const op = xarInfixOp(hn, lang);
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if (al_truthy(xarStrEq2(hn, "+", "fx+"))) {
      return xarRenderIntLit(0n, lang);
    } else if (al_equal(hn, "f64+")) {
      return "0.0";
    } else if (al_truthy(xarStrEq2(hn, "*", "fx*"))) {
      return xarRenderIntLit(1n, lang);
    } else if (al_equal(hn, "f64*")) {
      return "1.0";
    } else if (al_equal(hn, "and")) {
      return xarLitTrue(lang);
    } else if (al_equal(hn, "or")) {
      return xarLitNil(lang);
    } else {
      return (xarSanitizeIdent(hn, lang, xarEnvKw(env)) + "()");
    }
  } else if ((n === 1n)) {
    const a0 = xarRenderExpr(head(args), env, stbl, lang);
    if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
      return ("(-" + xarWrapRecv(a0) + ")");
    } else if ((al_equal(hn, "+") ||
      al_equal(hn, "fx+") ||
      al_equal(hn, "f64+") ||
      al_equal(hn, "*") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "f64*") ||
      al_equal(hn, "and") ||
      al_equal(hn, "or"))) {
      return a0;
    } else {
      return (xarSanitizeIdent(hn, lang, xarEnvKw(env)) + "(" + a0 + ")");
    }
  } else if ((al_truthy(xarStrEq2(hn, "fxshl", "fxshr")) && (n === 2n))) {
    const a0 = xarRenderExpr(head(args), env, stbl, lang);
    const a1Ast = head(tail(args));
    const a1 = xarRenderExpr(a1Ast, env, stbl, lang);
    const rhs = (
      (numberp(a1Ast) && (a1Ast >= 0n) && (a1Ast <= 63n))
        ? a1
        : ("(" + a1 + " & " + xarRenderIntLit(63n, lang) + ")")
    );
    return ("(" + a0 + " " + op + " " + rhs + ")");
  } else {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return ("(" + stringJoin(vals, (" " + op + " ")) + ")");
  }
}

/** Lower a value-position `(cond ...)` into nested host ternary/if-expressions with Alien truthiness. */
function xarRenderCondExprLoop(clauses, env, stbl, lang) {
  if ((clauses === null)) {
    return xarLitNil(lang);
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderCondExprLoop(rem, env, stbl, lang);
    } else {
      const test = head(cl);
      const body = tail(cl);
      const bexpr = ((body === null) ? xarRenderExpr(test, env, stbl, lang) : ((tail(body) === null) ? xarRenderExpr(head(body), env, stbl, lang) : xarRenderPrognExpr(body, env, stbl, lang)));
      if ((al_eq(test, true) ||
        (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true)))) {
        return bexpr;
      } else {
        const tc = xarRenderCond(test, env, stbl, lang);
        const restE = xarRenderCondExprLoop(rem, env, stbl, lang);
        return xarLangCase(lang, ("(" + bexpr + " if " + tc + " else " + restE + ")"), ("(" + tc + " ? " + bexpr + " : " + restE + ")"), ("(if " + tc + " { " + bexpr + " } else { " + restE + " })"));
      }
    }
  }
}

/**
 * Lower a value-position `(progn ...)` into a Python tuple-slice `(...)[-1]`, JS IIFE, or Rust block
 * expression.
 */
function xarRenderPrognExpr(exprs, env, stbl, lang) {
  if ((exprs === null)) {
    return xarLitNil(lang);
  } else if ((tail(exprs) === null)) {
    return xarRenderExpr(head(exprs), env, stbl, lang);
  } else {
    return xarLangCase(lang, (() => {
      const vals = xarRenderExprList(exprs, env, stbl, lang, null);
      return ("(" + stringJoin(vals, ", ") + ")[-1]");
    })(), (() => {
      const bstr = xarRenderStmts(exprs, "ret", 1n, env, stbl, lang, null);
      return ("(() => {\n" + bstr + "})()");
    })(), (() => {
      const bstr = xarRenderStmts(exprs, "ret", 1n, env, stbl, lang, null);
      return ("{\n" + bstr + "}");
    })());
  }
}

/**
 * Allocate unique Python lambda parameter names for `mv-let`/`bind` targets so duplicate binders stay
 * valid Python.
 */
function xarPyBindUnique(syms, env, lang, acc) {
  if ((syms === null)) {
    return [reverse(acc), env];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(syms));
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    return xarPyBindUnique(tail(syms), env2, lang, cons(nm, acc));
  }
}

/**
 * Evaluate `let` RHS expressions against the outer scope while allocating fresh Python lambda
 * parameters for parallel binding.
 */
function xarPyLetExprPrep(bnds, outerEnv, env, stbl, accPs, accAs) {
  if ((bnds === null)) {
    return [reverse(accPs), reverse(accAs), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const rstr = xarRenderExpr(rhs, outerEnv, stbl, "py");
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, "py", true);
    return xarPyLetExprPrep(tail(bnds), outerEnv, env2, stbl, cons(nm, accPs), cons(rstr, accAs));
  }
}

/** Format an immediately invoked Python lambda inline when short, or across indented lines when long. */
/** @param {string} psS @param {string} bodyS @param {string} argS @returns {string} */
function xarPyFmtIifeLambda(psS, bodyS, argS) {
  const inline = ("(lambda " + psS + ": " + bodyS + ")(" + argS + ")");
  if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
    return inline;
  } else {
    return ("(\n    lambda " + psS + ":\n        " + xarIndentCont(bodyS, "        ") + "\n)(" + xarIndentCont(argS, "    ") + ")");
  }
}

/**
 * Lower expression-position `(let ...)` in Python to an immediately invoked lambda preserving
 * parallel binding semantics.
 */
function xarPyLetExpr(bnds, body, env, stbl) {
  if ((!al_truthy(xarProperListP(bnds)))) {
    return xarRenderPrognExpr(body, env, stbl, "py");
  } else if ((bnds === null)) {
    return xarRenderPrognExpr(body, env, stbl, "py");
  } else {
    const [ps, as, env2] = xarPyLetExprPrep(bnds, env, env, stbl, null, null);
    const bstr = xarRenderPrognExpr(body, env2, stbl, "py");
    return xarPyFmtIifeLambda(stringJoin(ps, ", "), bstr, stringJoin(as, ", "));
  }
}

/**
 * Lower expression-position `(let* ...)` in Python to nested immediately invoked lambdas preserving
 * sequential scoping.
 */
function xarPyLetstarExpr(bnds, body, env, stbl) {
  if (((bnds === null) || (!pairp(bnds)))) {
    return xarRenderPrognExpr(body, env, stbl, "py");
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const rstr = xarRenderExpr(rhs, env, stbl, "py");
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, "py", true);
    const inner = xarPyLetstarExpr(tail(bnds), body, env2, stbl);
    return xarPyFmtIifeLambda(nm, inner, rstr);
  }
}

/**
 * Lower expression-position `(mv-let ...)`/`(bind ...)` in Python via starred tuple unpacking into a
 * lambda.
 */
function xarPyMvletExpr(vars, prod, body, env, stbl) {
  const pstr = xarRenderExpr(prod, env, stbl, "py");
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    return ("(" + pstr + ", " + xarRenderPrognExpr(body, env, stbl, "py") + ")[-1]");
  } else {
    const [ps, env2] = xarPyBindUnique(vars, env, "py", null);
    const bstr = xarRenderPrognExpr(body, env2, stbl, "py");
    return xarPyFmtIifeLambda(stringJoin(ps, ", "), bstr, ("*(" + pstr + ")"));
  }
}

/** The default clause of `case` is keyed `else` or `t` (`otherwise` is an ordinary key in Alien). */
function xarCaseDefaultP(kpat) {
  return (al_eq(kpat, sym("else")) || al_eq(kpat, true));
}

/** A clause key of nil is an empty key list: it never matches (Alien `case`). */
function xarCaseKeys(kpat) {
  if ((kpat === null)) {
    return null;
  } else if (pairp(kpat)) {
    return kpat;
  } else {
    return [kpat];
  }
}

/**
 * Build a Python `or`-chain comparing a `case` key temporary against all keys in a clause (or `False`
 * for an empty key list).
 */
function xarPyCaseKeyCond(kvar, keys, env) {
  if ((keys === null)) {
    return "False";
  } else {
    const checks = xarPyCaseKeyChecks(kvar, keys, env, null);
    return stringJoin(checks, " or ");
  }
}

/** Build individual `kvar == <quoted-key>` equality checks for a Python expression-mode `case` clause. */
function xarPyCaseKeyChecks(kvar, keys, env, acc) {
  if ((keys === null)) {
    return reverse(acc);
  } else {
    const kstr = xarRenderQuote(head(keys), "py");
    return xarPyCaseKeyChecks(kvar, tail(keys), env, cons(("al_equal(" + kvar + ", " + kstr + ")"), acc));
  }
}

/**
 * Lower expression-position `(case ...)` in Python to nested ternary expressions respecting
 * `else`/`t` defaults.
 */
function xarPyCaseExprLoop(kvar, clauses, env, stbl) {
  if ((clauses === null)) {
    return "None";
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarPyCaseExprLoop(kvar, rem, env, stbl);
    } else {
      const kpat = head(cl);
      const body = tail(cl);
      const bstr = xarRenderPrognExpr(body, env, stbl, "py");
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return bstr;
      } else {
        const keys = xarCaseKeys(kpat);
        const condS = xarPyCaseKeyCond(kvar, keys, env);
        const restS = xarPyCaseExprLoop(kvar, rem, env, stbl);
        return ("(" + bstr + " if " + condS + " else " + restS + ")");
      }
    }
  }
}

/** Format untyped lambda parameters with target-native variadic prefixes (`*xs` in Py, `...xs` in JS/TS). */
function xarFmtUntypedParams(ps, hasRest, lang, acc) {
  if ((ps === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(ps);
    const isLast = al_bool((tail(ps) === null));
    const entry = ((al_truthy(hasRest) && al_truthy(isLast) && al_equal(lang, "py")) ? ("*" + nm) : ((al_truthy(hasRest) && al_truthy(isLast) && al_truthy(xarStrEq2(lang, "js", "ts"))) ? ("..." + nm) : nm));
    return xarFmtUntypedParams(tail(ps), hasRest, lang, cons(entry, acc));
  }
}

/** Render an anonymous `(lambda ...)` as a Python lambda, JS/TS arrow function block, or Rust closure. */
function xarRenderLambdaExpr(params, body, env, stbl, lang) {
  const [ps, hasRest, env2] = xarBindParams(params, env, stbl, lang);
  const pstr = xarFmtUntypedParams(ps, hasRest, lang, null);
  if (al_equal(lang, "py")) {
    const bstr = xarRenderPrognExpr(body, env2, stbl, lang);
    return ("(lambda " + pstr + ": " + bstr + ")");
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    const b1 = ((body === null) ? [null] : body);
    const bstr = xarRenderStmts(b1, "ret", 1n, env2, stbl, lang, null);
    return ("((" + pstr + ") => {\n" + bstr + "})");
  } else {
    const b1 = ((body === null) ? [null] : body);
    const bstr = xarRenderStmts(b1, "ret", 1n, env2, stbl, lang, null);
    return ("(|" + pstr + "| {\n" + bstr + "})");
  }
}

/**
 * Lower compound special forms (`let`, `let*`, `mv-let`, `case`, `match`, `recv-match`, `progn`,
 * `cond`, `lambda`, `error`, `catch-return`) in expression position.
 */
function xarRenderCompoundExpr(expr, env, stbl, lang) {
  const hd = head(expr);
  const args = tail(expr);
  const hn = String(hd);
  if ((al_equal(hn, "let") ||
    al_equal(hn, "par-let") ||
    al_equal(hn, "let*") ||
    al_equal(hn, "mv-let") ||
    al_equal(hn, "bind") ||
    al_equal(hn, "case") ||
    al_equal(hn, "match") ||
    al_equal(hn, "recv-match"))) {
    if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      const bstr = xarRenderStmts([expr], "ret", 1n, env, stbl, lang, null);
      return ("(() => {\n" + bstr + "})()");
    } else if (al_equal(lang, "rust")) {
      const bstr = xarRenderStmts([expr], "ret", 1n, env, stbl, lang, null);
      return ("{\n" + bstr + "}");
    } else if (al_truthy(xarStrEq2(hn, "let", "par-let"))) {
      return xarPyLetExpr(head(args), tail(args), env, stbl);
    } else if (al_equal(hn, "let*")) {
      return xarPyLetstarExpr(head(args), tail(args), env, stbl);
    } else if (al_truthy(xarStrEq2(hn, "mv-let", "bind"))) {
      return xarPyMvletExpr(head(args), head(tail(args)), tail(tail(args)), env, stbl);
    } else if (al_equal(hn, "case")) {
      if ((args === null)) {
        return "None";
      } else {
        const [kv, env2] = xarEnvAlloc(sym("__xar_k"), env, "py", true);
        const kstr = xarRenderExpr(head(args), env, stbl, "py");
        const bodyS = xarPyCaseExprLoop(kv, tail(args), env2, stbl);
        return ("(lambda " + kv + ": " + bodyS + ")(" + kstr + ")");
      }
    } else if (al_equal(hn, "match")) {
      if ((args === null)) {
        return "None";
      } else {
        const isAdt = xarMatchAdtInP(tail(args), env, stbl);
        const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "py", true);
        const mstr = xarRenderExpr(head(args), env, stbl, "py");
        const bodyS = xarPyMatchExprLoop(mv, tail(args), env2, stbl, isAdt);
        return ("(lambda " + mv + ": " + bodyS + ")(" + mstr + ")");
      }
    } else {
      return xarPyRecvMatchExpr(args, env, stbl);
    }
  } else if (al_truthy(xarStrEq2(hn, "progn", "with-arena"))) {
    return xarRenderPrognExpr(args, env, stbl, lang);
  } else if (al_equal(hn, "cond")) {
    return xarRenderCondExprLoop(args, env, stbl, lang);
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xarRenderLambdaExpr(head(args), tail(args), env, stbl, lang);
    } else {
      return xarRenderLambdaExpr(null, null, env, stbl, lang);
    }
  } else if (al_equal(hn, "error")) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    const argS = ((vals === null) ? "\"error\"" : stringJoin(vals, ", "));
    if (al_equal(lang, "py")) {
      return ("raise_err(" + argS + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return ("(() => { throw new Error(" + argS + "); })()");
    } else {
      return ("panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ")");
    }
  } else if (al_equal(hn, "catch-return")) {
    if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      const bstr = xarRenderStmts([expr], "ret", 1n, env, stbl, lang, null);
      return ("(() => {\n" + bstr + "})()");
    } else {
      const bstr = xarRenderPrognExpr(args, env, stbl, lang);
      if (al_equal(lang, "py")) {
        return ("catch_return(lambda: " + bstr + ")");
      } else {
        return ("catch_return(|| " + bstr + ")");
      }
    }
  } else if (al_equal(hn, "return-val")) {
    const vstr = ((args === null) ? xarLitNil(lang) : xarRenderExpr(head(args), env, stbl, lang));
    return ("return_val(" + vstr + ")");
  } else {
    return xarLitNil(lang);
  }
}

/**
 * Group flat `(map k1 v1 k2 v2 ...)` arguments into Python `k: v`, JS `[k, v]`, or Rust `(k, v)` map
 * literal entries.
 */
/** @param {XarStrList} vals @param {string} lang @param {XarStrList} acc @returns {XarStrList} */
function xarRenderMapPairs(vals, lang, acc) {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const k = head(vals);
    const v = al_list_head_or(tail(vals), xarLitNil(lang));
    const rem = (pairp(tail(vals)) ? tail(tail(vals)) : null);
    const pairS = xarLangCase(lang, (k + ": " + v), ("[" + k + ", " + v + "]"), ("(" + k + ", " + v + ")"));
    return xarRenderMapPairs(rem, lang, cons(pairS, acc));
  }
}

/**
 * Render a `(map ...)` constructor as a Python dict, JS/TS `new Map(...)`, or Rust
 * `HashMap::from(...)`.
 */
function xarRenderMapExpr(args, env, stbl, lang) {
  if ((args === null)) {
    return xarLangCase(lang, "{}", "new Map()", "HashMap::new()");
  } else {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    const pairs = xarRenderMapPairs(vals, lang, null);
    const u = xarLangUnit(lang);
    return xarLangCase(lang, xarFmtDelim("{", "}", pairs, u, null, 96n), xarFmtDelim("new Map([", "])", pairs, u, null, 96n), xarFmtDelim("HashMap::from([", "])", pairs, u, null, 96n));
  }
}

/**
 * Wrap recursive ADT constructor arguments in `Box::new(...)` for Rust enum variants that
 * self-reference.
 */
function xarWrapRustBoxArgs(vals, selfFlags, acc) {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const v = head(vals);
    const isSelf = (pairp(selfFlags) ? head(selfFlags) : null);
    const nv = (al_truthy(isSelf) ? ("Box::new(" + v + ")") : v);
    const remFlags = (pairp(selfFlags) ? tail(selfFlags) : null);
    return xarWrapRustBoxArgs(tail(vals), remFlags, cons(nv, acc));
  }
}

/** Identify core special forms whose heads must never be intercepted as shadowed local calls. */
function xarSpecialHeadP(hn) {
  return (
    al_equal(hn, "quote") ||
    (
      al_equal(hn, "quasiquote") ||
      (
        al_equal(hn, "__xa_vec_lit") ||
        (
          al_equal(hn, "if") ||
          (
            al_equal(hn, "and") ||
            (
              al_equal(hn, "or") ||
              (
                al_equal(hn, "let") ||
                (
                  al_equal(hn, "par-let") ||
                  (
                    al_equal(hn, "let*") ||
                    (
                      al_equal(hn, "cond") ||
                      (
                        al_equal(hn, "case") ||
                        (
                          al_equal(hn, "match") ||
                          (
                            al_equal(hn, "lambda") ||
                            (
                              al_equal(hn, "progn") ||
                              (
                                al_equal(hn, "setq") ||
                                (
                                  al_equal(hn, "while") ||
                                  (
                                    al_equal(hn, "with-arena") ||
                                    (
                                      al_equal(hn, "mv-let") ||
                                      (
                                        al_equal(hn, "bind") ||
                                        (al_equal(hn, "recv-match") || (al_equal(hn, "future") || al_equal(hn, "->>")))
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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
 * Reject special forms and declarations as `->>` pipeline steps, matching the compiler's thread-last
 * expansion rules.
 */
function xarThreadBadHeadP(hn) {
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
  );
}

/**
 * Validate that a `->>` step is a callable symbol or proper call list whose head is not a disallowed
 * special form.
 */
function xarThreadStepOkP(st) {
  if (symbolp(st)) {
    return (
      al_bool((!(st === null))) &&
      (
        al_bool((!(al_eq(st, true)))) &&
        al_bool((!al_truthy(xarThreadBadHeadP(stringDowncase(String(st))))))
      )
    );
  } else if ((pairp(st) && al_truthy(xarProperListP(st)))) {
    const shd = head(st);
    return (
      pairp(shd) ||
      (
        symbolp(shd) &&
        (
          al_bool((!(shd === null))) &&
          (
            al_bool((!(al_eq(shd, true)))) &&
            al_bool((!al_truthy(xarThreadBadHeadP(stringDowncase(String(shd))))))
          )
        )
      )
    );
  } else {
    return null;
  }
}

/**
 * Collect all symbols occurring in a `->>` form so synthetic `__th_N` temporaries never capture user
 * variables.
 */
function xarThreadUsedLoop(stk, used) {
  if ((stk === null)) {
    return used;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (symbolp(e)) {
      return xarThreadUsedLoop(rem, mapPut(used, stringDowncase(String(e)), true));
    } else if (pairp(e)) {
      return xarThreadUsedLoop(cons(head(e), cons(tail(e), rem)), used);
    } else {
      return xarThreadUsedLoop(rem, used);
    }
  }
}

/**
 * Generate a hygienic `__th_N` temporary symbol unused by both the `->>` AST and the current scope
 * rename map.
 */
function xarThreadFresh(n, used, env) {
  const nm = ("__th_" + String(n));
  if ((used.has(nm) || ((!(env === null)) && (!(xarEnvRmap(env).get(nm) === null))))) {
    return xarThreadFresh(al_wrap((n + 1n)), used, env);
  } else {
    return [stringToSymbol(nm), al_wrap((n + 1n)), mapPut(used, nm, true)];
  }
}

/**
 * Append the threaded temporary as the last argument of one `->>` step, raising on invalid step
 * syntax.
 */
function xarThreadApplyStep(st, tsym) {
  if ((!al_truthy(xarThreadStepOkP(st)))) {
    throw new Error(("Invalid ->> step: " + formatSexp(st)));
  } else if (symbolp(st)) {
    return [st, tsym];
  } else {
    return append(st, [tsym]);
  }
}

/**
 * Desugar `->>` steps into a sequential `let*` chain of hygienic `__th_N` bindings matching the
 * compiler.
 */
function xarDesugarThreadSteps(steps, prev, n, used, env, acc) {
  const applied = xarThreadApplyStep(head(steps), prev);
  if ((tail(steps) === null)) {
    return [sym("let*"), reverse(acc), applied];
  } else {
    const [nsym, n1, u1] = xarThreadFresh(n, used, env);
    return xarDesugarThreadSteps(tail(steps), nsym, n1, u1, env, cons([nsym, applied], acc));
  }
}

/**
 * Expand a thread-last `(->> init step ...)` pipeline into an equivalent `let*` form before
 * rendering.
 */
function xarDesugarThread(args, env) {
  if (((args === null) || (!al_truthy(xarProperListP(args))))) {
    throw new Error("Syntax error: ->> requires at least 1 argument");
  } else if ((tail(args) === null)) {
    return head(args);
  } else {
    const used = xarThreadUsedLoop([args], new Map());
    const [tsym, n1, u1] = xarThreadFresh(1n, used, env);
    return xarDesugarThreadSteps(tail(args), tsym, n1, u1, env, [[tsym, head(args)]]);
  }
}

/**
 * Dispatch any symbol-headed S-expression through local shadowing, builtins, typed arrays, compound
 * forms, ADT constructors, or user calls.
 */
function xarRenderBuiltinExpr(expr, env, stbl, lang) {
  const hd = head(expr);
  const args = tail(expr);
  const hn = String(hd);
  const n = xarProperListLen(args);
  if (((!al_truthy(xarSpecialHeadP(hn))) && (!(xarEnvRmap(env).get(hn) === null)))) {
    return (xarEnvLookupIn(hn, env, stbl, lang) + "(" + stringJoin(xarRenderExprList(args, env, stbl, lang, null), ", ") + ")");
  } else if (al_equal(hn, "quote")) {
    if (pairp(args)) {
      return xarRenderQuote(head(args), lang);
    } else {
      return xarLitNil(lang);
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (pairp(args)) {
      return xarRenderQq(head(args), env, stbl, lang, 1n);
    } else {
      return xarLitNil(lang);
    }
  } else if ((al_equal(hn, "unquote") && (n === 1n))) {
    return ("unquote(" + xarRenderExpr(head(args), env, stbl, lang) + ")");
  } else if ((al_equal(hn, "unquote-splicing") && (n === 1n))) {
    return ("unquote_splicing(" + xarRenderExpr(head(args), env, stbl, lang) + ")");
  } else if (al_equal(hn, "->>")) {
    return xarRenderExpr(xarDesugarThread(args, env), env, stbl, lang);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    if (al_equal(lang, "rust")) {
      return ("vec![" + stringJoin(vals, ", ") + "]");
    } else {
      return ("[" + stringJoin(vals, ", ") + "]");
    }
  } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
    return xarRenderAndor(hn, args, env, stbl, lang);
  } else if ((al_equal(hn, "eq") && (n === 2n))) {
    return ("al_eq(" + stringJoin(xarRenderExprList(args, env, stbl, lang, null), ", ") + ")");
  } else if ((al_equal(hn, "equal") &&
    (n === 2n) &&
    (al_equal(lang, "py") || al_truthy(xarStrEq2(lang, "js", "ts"))))) {
    return ("al_equal(" + stringJoin(xarRenderExprList(args, env, stbl, lang, null), ", ") + ")");
  } else if ((al_equal(hn, "/") && (n >= 2n))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return xarRenderHelperFold("al_div", tail(vals), head(vals));
  } else if ((al_equal(hn, "fx/") && (n >= 2n) && (!(al_equal(lang, "py"))))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return xarFxWrap(xarRenderHelperFold("al_div", tail(vals), head(vals)));
  } else if ((al_truthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2n) && (!(al_equal(lang, "py"))))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return xarRenderHelperFold("al_mod", tail(vals), head(vals));
  } else if (al_truthy(xarRawBoolCallP(hn, n))) {
    return xarWrapAlBool(xarRenderRawBoolCall(hn, args, n, env, stbl, lang), lang);
  } else if (al_truthy(xarInfixOp(hn, lang))) {
    return xarRenderInfix(hn, args, env, stbl, lang);
  } else if ((al_equal(hn, "if") && (n >= 2n))) {
    const c = xarRenderCond(head(args), env, stbl, lang);
    const th = xarRenderExpr(head(tail(args)), env, stbl, lang);
    const el = ((n >= 3n) ? xarRenderExpr(head(tail(tail(args))), env, stbl, lang) : xarLitNil(lang));
    return xarFmtCondExpr(c, th, el, lang);
  } else if (((al_equal(hn, "vec-ref") ||
      al_equal(hn, "at") ||
      al_equal(hn, "i64-vec-ref") ||
      al_equal(hn, "f32-vec-ref") ||
      al_equal(hn, "i32-vec-ref") ||
      al_equal(hn, "u8-vec-ref")) &&
    (n === 2n))) {
    const v0 = xarRenderExpr(head(args), env, stbl, lang);
    const i = xarRenderExpr(head(tail(args)), env, stbl, lang);
    const litOk = (
      numberp(head(tail(args)))
        ? ((head(tail(args)) >= 0n) ? xarStrEq2(lang, "py", "rust") : null)
        : null
    );
    if (al_equal(hn, "at")) {
      return ("al_at(" + v0 + ", " + i + ")");
    } else if (al_truthy(litOk)) {
      return (xarWrapRecv(v0) + "[" + i + "]");
    } else {
      return ("al_vec_ref(" + v0 + ", " + i + ")");
    }
  } else if (((al_equal(hn, "i64-vec-make") ||
      al_equal(hn, "f32-vec-make") ||
      al_equal(hn, "i32-vec-make") ||
      al_equal(hn, "u8-vec-make")) &&
    (n === 2n))) {
    const cnt = xarRenderExpr(head(args), env, stbl, lang);
    const fill = xarRenderExpr(head(tail(args)), env, stbl, lang);
    const jsCtor = (al_equal(hn, "f32-vec-make") ? "Float32Array" : (al_equal(hn, "i32-vec-make") ? "Int32Array" : (al_equal(hn, "u8-vec-make") ? "Uint8Array" : null)));
    if (al_equal(lang, "py")) {
      return ("([" + fill + "] * " + xarWrapRecv(cnt) + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      if ((jsCtor === null)) {
        return ("new Array(al_idx(" + cnt + ")).fill(" + fill + ")");
      } else {
        return ("new " + jsCtor + "(al_idx(" + cnt + ")).fill(" + (
          (al_equal(hn, "u8-vec-make") || al_equal(hn, "i32-vec-make"))
            ? ("Number(" + fill + ")")
            : fill
        ) + ")");
      }
    } else {
      return ("vec![" + fill + "; (" + cnt + ") as usize]");
    }
  } else if (((al_equal(hn, "i64-vec-from-list") ||
      al_equal(hn, "f32-vec-from-list") ||
      al_equal(hn, "i32-vec-from-list") ||
      al_equal(hn, "u8-vec-from-list")) &&
    (n === 1n))) {
    const xs = xarRenderExpr(head(args), env, stbl, lang);
    const jsCtor = (al_equal(hn, "f32-vec-from-list") ? "Float32Array" : (al_equal(hn, "i32-vec-from-list") ? "Int32Array" : (al_equal(hn, "u8-vec-from-list") ? "Uint8Array" : null)));
    if (al_equal(lang, "py")) {
      return ("list(" + xs + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      if ((jsCtor === null)) {
        return ("[..." + xs + "]");
      } else if ((al_equal(hn, "u8-vec-from-list") || al_equal(hn, "i32-vec-from-list"))) {
        return (jsCtor + ".from(" + xs + ", Number)");
      } else {
        return ("new " + jsCtor + "(" + xs + ")");
      }
    } else {
      return (xarWrapRecv(xs) + ".clone()");
    }
  } else if (((al_equal(hn, "i64-vec-sum") ||
      al_equal(hn, "f64-vec-sum") ||
      al_equal(hn, "f32-vec-sum") ||
      al_equal(hn, "i32-vec-sum") ||
      al_equal(hn, "u8-vec-sum")) &&
    (n === 1n))) {
    const v = xarRenderExpr(head(args), env, stbl, lang);
    if (al_equal(lang, "py")) {
      return ("sum(" + v + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      if (al_equal(hn, "i64-vec-sum")) {
        return (xarWrapRecv(v) + ".reduce((a, b) => a + b, 0n)");
      } else if ((al_equal(hn, "i32-vec-sum") || al_equal(hn, "u8-vec-sum"))) {
        return (xarWrapRecv(v) + ".reduce((a, b) => a + BigInt(b), 0n)");
      } else {
        return (xarWrapRecv(v) + ".reduce((a, b) => a + b, 0)");
      }
    } else {
      return (xarWrapRecv(v) + ".iter().sum()");
    }
  } else if ((al_truthy(xarStrEq2(hn, "map-get", "get")) && (n === 2n))) {
    const m = xarWrapRecv(xarRenderExpr(head(args), env, stbl, lang));
    const k = xarRenderExpr(head(tail(args)), env, stbl, lang);
    return (m + ".get(" + k + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n === 3n))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return ("al_map_get_or(" + stringJoin(vals, ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n === 3n))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return ("al_vec_get_or(" + stringJoin(vals, ", ") + ")");
  } else if ((al_equal(hn, "list-head-or") && (n === 2n))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return ("al_list_head_or(" + stringJoin(vals, ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-put", "put")) && (n === 3n))) {
    const fn = xarEnvLookupStr("map-put", env, lang);
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return (fn + "(" + stringJoin(vals, ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-del", "del")) && (n === 2n))) {
    const fn = xarEnvLookupStr("map-del", env, lang);
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return (fn + "(" + stringJoin(vals, ", ") + ")");
  } else if (((al_equal(hn, "slice") || al_equal(hn, "substring") || al_equal(hn, "sub")) && (n === 3n))) {
    const s = xarWrapRecv(xarRenderExpr(head(args), env, stbl, lang));
    const i = xarRenderExpr(head(tail(args)), env, stbl, lang);
    const j = xarRenderExpr(head(tail(tail(args))), env, stbl, lang);
    if ((al_equal(lang, "py") || al_equal(lang, "js") || al_equal(lang, "ts"))) {
      return ("al_sub(" + s + ", " + i + ", " + j + ")");
    } else {
      return ("(&" + s + "[" + i + ".." + j + "] /* approximate: byte-string sub, panics off a UTF-8 boundary */)");
    }
  } else if ((al_truthy(xarStrEq2(hn, "char-code-at", "byte")) && (n === 2n))) {
    const s = xarRenderExpr(head(args), env, stbl, lang);
    const i = xarRenderExpr(head(tail(args)), env, stbl, lang);
    return ("al_at(" + s + ", " + i + ")");
  } else if (((al_equal(hn, "string-length") ||
      al_equal(hn, "vec-len") ||
      al_equal(hn, "map-len") ||
      al_equal(hn, "length") ||
      al_equal(hn, "slice-len") ||
      al_equal(hn, "i64-vec-len") ||
      al_equal(hn, "f32-vec-len") ||
      al_equal(hn, "i32-vec-len") ||
      al_equal(hn, "u8-vec-len") ||
      al_equal(hn, "len")) &&
    (n === 1n))) {
    const x = xarRenderExpr(head(args), env, stbl, lang);
    if ((al_equal(lang, "py") || al_equal(lang, "js") || al_equal(lang, "ts"))) {
      return ("al_len(" + x + ")");
    } else {
      return (xarWrapRecv(x) + ".len()");
    }
  } else if (al_truthy(xarStrEq2(hn, "string-append", "cat"))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    if (al_equal(lang, "rust")) {
      return ("concat(" + stringJoin(vals, ", ") + ")");
    } else if ((vals === null)) {
      return "\"\"";
    } else if ((tail(vals) === null)) {
      return head(vals);
    } else {
      return ("(" + stringJoin(vals, " + ") + ")");
    }
  } else if ((al_equal(hn, "str") && (n === 1n))) {
    const x = xarRenderExpr(head(args), env, stbl, lang);
    if (al_equal(lang, "py")) {
      return ("str(" + x + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return ("String(" + x + ")");
    } else {
      return (xarWrapRecv(x) + ".to_string()");
    }
  } else if ((al_truthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n === 1n))) {
    const fn = xarEnvLookupStr("string-to-symbol", env, lang);
    const x = xarRenderExpr(head(args), env, stbl, lang);
    return (fn + "(" + x + ")");
  } else if ((al_equal(hn, "int") && (n === 1n))) {
    const x = xarRenderExpr(head(args), env, stbl, lang);
    if ((al_equal(lang, "py") || al_truthy(xarStrEq2(lang, "js", "ts")))) {
      return ("al_int(" + x + ")");
    } else {
      return ("(" + xarWrapRecv(x) + " as i64)");
    }
  } else if ((al_equal(hn, "car") && (n === 1n))) {
    return ("head(" + xarRenderExpr(head(args), env, stbl, lang) + ")");
  } else if ((al_equal(hn, "cdr") && (n === 1n))) {
    return ("tail(" + xarRenderExpr(head(args), env, stbl, lang) + ")");
  } else if ((al_equal(hn, "cadr") && (n === 1n))) {
    return ("head(tail(" + xarRenderExpr(head(args), env, stbl, lang) + "))");
  } else if ((al_equal(hn, "cddr") && (n === 1n))) {
    return ("tail(tail(" + xarRenderExpr(head(args), env, stbl, lang) + "))");
  } else if ((al_equal(hn, "list") && (n === 0n))) {
    return xarLitNil(lang);
  } else if (al_truthy(xarStrEq2(hn, "list", "vec"))) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return xarFmtDelim((al_equal(lang, "rust") ? "vec![" : "["), "]", vals, xarLangUnit(lang), null, 100n);
  } else if ((al_equal(hn, "make-map") && (n === 0n))) {
    if (al_equal(lang, "py")) {
      return "{}";
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return "new Map()";
    } else {
      return "Map::new()";
    }
  } else if (al_equal(hn, "map")) {
    return xarRenderMapExpr(args, env, stbl, lang);
  } else if ((al_equal(hn, "funcall") && (n >= 1n))) {
    const f = xarWrapRecv(xarRenderExpr(head(args), env, stbl, lang));
    const restVals = xarRenderExprList(tail(args), env, stbl, lang, null);
    return (f + "(" + stringJoin(restVals, ", ") + ")");
  } else if ((al_equal(hn, "apply") && (n === 2n))) {
    const f = xarWrapRecv(xarRenderExpr(head(args), env, stbl, lang));
    const a = xarRenderExpr(head(tail(args)), env, stbl, lang);
    if (al_equal(lang, "py")) {
      return (f + "(*" + xarWrapRecv(a) + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (f + "(..." + xarWrapRecv(a) + ")");
    } else {
      return ("apply(" + f + ", " + a + ")");
    }
  } else if (al_equal(hn, "values")) {
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return ("[" + stringJoin(vals, ", ") + "]");
    } else if ((xarProperListLen(vals) === 1n)) {
      return head(vals);
    } else {
      return ("(" + stringJoin(vals, ", ") + ")");
    }
  } else if ((al_equal(hn, "let") ||
    al_equal(hn, "par-let") ||
    al_equal(hn, "let*") ||
    al_equal(hn, "mv-let") ||
    al_equal(hn, "bind") ||
    al_equal(hn, "progn") ||
    al_equal(hn, "with-arena") ||
    al_equal(hn, "cond") ||
    al_equal(hn, "case") ||
    al_equal(hn, "match") ||
    al_equal(hn, "recv-match") ||
    al_equal(hn, "lambda") ||
    al_equal(hn, "error") ||
    al_equal(hn, "catch-return") ||
    al_equal(hn, "return-val"))) {
    return xarRenderCompoundExpr(expr, env, stbl, lang);
  } else if ((al_equal(hn, "mmap-file") ||
    al_equal(hn, "f64-vec-axpy") ||
    al_equal(hn, "f64-vec-set") ||
    al_equal(hn, "f32-vec-set") ||
    al_equal(hn, "f32-vec-dot") ||
    al_equal(hn, "f32-vec-add") ||
    al_equal(hn, "f32-vec-scale") ||
    al_equal(hn, "i32-vec-set") ||
    al_equal(hn, "i32-vec-add") ||
    al_equal(hn, "i32-vec-dot") ||
    al_equal(hn, "u8-vec-set") ||
    al_equal(hn, "u8-vec-find") ||
    al_equal(hn, "xa-jit-sandbox-stats") ||
    al_equal(hn, "xa-jit-sandbox-isolated") ||
    al_equal(hn, "unix-listen") ||
    al_equal(hn, "unix-accept") ||
    al_equal(hn, "unix-connect") ||
    al_equal(hn, "unix-read-line") ||
    al_equal(hn, "unix-write") ||
    al_equal(hn, "unix-close"))) {
    const fn = xarEnvLookupStr(hn, env, lang);
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return (fn + "(" + stringJoin(vals, ", ") + ")");
  } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
    const [adtKey, baseKey, vmem, tmod] = xarResolveAdtVar(hn, env, stbl);
    const kw = xarEnvKw(env);
    const vname = xarLookupPascalIn(hn, env, stbl, kw, lang);
    const enumRaw = stbl.get(adtKey);
    const enumKey = ((tmod === null) ? enumRaw : (tmod + "/" + enumRaw));
    const ctor = (
      al_equal(lang, "rust")
        ? (xarLookupPascalIn(enumKey, env, stbl, kw, lang) + "::" + vname)
        : vname
    );
    const vals0 = xarRenderExprList(args, env, stbl, lang, null);
    const vals = (
      al_equal(lang, "rust")
        ? xarWrapRustBoxArgs(vals0, stbl.get(("__adt_self_" + baseKey)), null)
        : vals0
    );
    if ((al_equal(lang, "rust") && (vals === null))) {
      return ctor;
    } else {
      return xarFmtDelim((ctor + "("), ")", vals, xarLangUnit(lang), null, 100n);
    }
  } else {
    const fn = xarEnvLookupIn(String(hd), env, stbl, lang);
    const vals = xarRenderExprList(args, env, stbl, lang, null);
    return xarFmtDelim((fn + "("), ")", vals, xarLangUnit(lang), null, 100n);
  }
}

/**
 * Resolve a variant constructor symbol across qualified, module-local, imported, and top-level ADT
 * entries in the symbol table.
 */
function xarResolveAdtVar(raw, env, stbl) {
  if (((stbl === null) || stbl.has("__no_adt") || (!stringp(raw)))) {
    return [null, null, raw, null];
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(raw, 0n, sl));
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      const meml = stringDowncase(mem);
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      const bk = (tm + "/" + meml);
      const ak = ("__adt_" + bk);
      if (stbl.has(ak)) {
        return [ak, bk, mem, tm];
      } else {
        return [null, null, raw, null];
      }
    } else {
      const low = stringDowncase(raw);
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      if (((!(cm === null)) && stbl.has(("__adt_" + cm + "/" + low)))) {
        const bk = (cm + "/" + low);
        return [("__adt_" + bk), bk, raw, cm];
      } else {
        const uq = ((env === null) ? null : xarEnvUnqual(env));
        const tm = ((uq === null) ? null : uq.get(low));
        if (((!(tm === null)) && stbl.has(("__adt_" + tm + "/" + low)))) {
          const bk = (tm + "/" + low);
          return [("__adt_" + bk), bk, raw, tm];
        } else {
          const ak = ("__adt_" + low);
          if (stbl.has(ak)) {
            return [ak, low, raw, null];
          } else {
            return [null, null, raw, null];
          }
        }
      }
    }
  }
}

/** Test whether a call head resolves to a declared ADT variant constructor. */
function xarAdtCtorHeadP(hn, env, stbl) {
  const [ak, _bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  return al_bool((!(ak === null)));
}

/** Test whether a bare symbol resolves to a 0-field (unit) ADT variant in the active module scope. */
function xarAdtZeroFieldInP(pat, env, stbl) {
  if ((symbolp(pat) && (!(stbl === null)))) {
    const [ak, bk, _m, _tm] = xarResolveAdtVar(String(pat), env, stbl);
    return (al_bool((!(ak === null))) && al_bool((stbl.get(bk) === null)));
  } else {
    return null;
  }
}

/** Test whether a bare symbol is a top-level 0-field ADT variant. */
function xarAdtZeroFieldP(pat, stbl) {
  return xarAdtZeroFieldInP(pat, null, stbl);
}

/**
 * Resolve a struct or ADT variant name to its canonical symbol-table key across module aliases,
 * current module, and imports.
 */
function xarStblResolveKey(hn, env, stbl) {
  if ((stbl === null)) {
    return null;
  } else {
    const n = al_len(hn);
    const sl = (
      (al_equal(hn, "/") || al_equal(hn, "fx/") || al_equal(hn, "f64/"))
        ? -1n
        : xarLastSlashLoop(hn, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = stringDowncase(al_sub(hn, 0n, sl));
      const meml = stringDowncase(al_sub(hn, al_wrap((sl + 1n)), n));
      const al = ((env === null) ? null : xarEnvAliases(env));
      const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
      const qk = (tm + "/" + meml);
      if (stbl.has(qk)) {
        return qk;
      } else {
        return null;
      }
    } else {
      const low = stringDowncase(hn);
      const cm = ((env === null) ? null : xarEnvCurmod(env));
      if (((!(cm === null)) && stbl.has((cm + "/" + low)))) {
        return (cm + "/" + low);
      } else {
        const uq = ((env === null) ? null : xarEnvUnqual(env));
        const tm = ((uq === null) ? null : uq.get(low));
        if (((!(tm === null)) && stbl.has((tm + "/" + low)))) {
          return (tm + "/" + low);
        } else if (stbl.has(hn)) {
          return hn;
        } else if (stbl.has(low)) {
          return low;
        } else {
          return null;
        }
      }
    }
  }
}

/** Return true if a struct or variant name is registered in the symbol table within the current scope. */
function xarStblHasInP(hn, env, stbl) {
  return al_bool((!(xarStblResolveKey(hn, env, stbl) === null)));
}

/** Fetch the ordered field-name list for a resolved struct or ADT variant from the symbol table. */
function xarStblGetFieldsIn(hn, env, stbl) {
  const k = xarStblResolveKey(hn, env, stbl);
  if ((k === null)) {
    return null;
  } else {
    return stbl.get(k);
  }
}

/** Top-level convenience check testing whether a struct or variant name exists in the symbol table. */
function xarStblHasP(hn, stbl) {
  return xarStblHasInP(hn, null, stbl);
}

/** Top-level convenience lookup returning a struct or variant's field names from the symbol table. */
function xarStblGetFields(hn, stbl) {
  return xarStblGetFieldsIn(hn, null, stbl);
}

/**
 * Top-level expression renderer handling literals, symbols, zero-field ADT constructors, vectors,
 * builtin forms, and indirect calls.
 */
function xarRenderExpr(expr, env, stbl, lang) {
  if ((expr === null)) {
    return xarLitNil(lang);
  } else if (al_eq(expr, true)) {
    return xarLitTrue(lang);
  } else if (numberp(expr)) {
    return xarRenderIntLit(expr, lang);
  } else if (f64p(expr)) {
    return xarF64Lit(expr, lang);
  } else if (stringp(expr)) {
    return xarEscapeStr(expr);
  } else if (symbolp(expr)) {
    if (((xarEnvRmap(env).get(String(expr)) === null) && al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
      const [ak, _bk, _m, tmod] = xarResolveAdtVar(String(expr), env, stbl);
      const kw = xarEnvKw(env);
      const vname = xarLookupPascalIn(String(expr), env, stbl, kw, lang);
      if (al_equal(lang, "rust")) {
        const enumRaw = stbl.get(ak);
        const enumKey = ((tmod === null) ? enumRaw : (tmod + "/" + enumRaw));
        return (xarLookupPascalIn(enumKey, env, stbl, kw, lang) + "::" + vname);
      } else {
        return (vname + "()");
      }
    } else {
      return xarEnvLookupIn(String(expr), env, stbl, lang);
    }
  } else if (vecp(expr)) {
    const vals = xarRenderExprList(xarVecToList(expr), env, stbl, lang, null);
    return xarFmtDelim((al_equal(lang, "rust") ? "vec![" : "["), "]", vals, xarLangUnit(lang), null, 100n);
  } else if (pairp(expr)) {
    const hd = head(expr);
    if (symbolp(hd)) {
      return xarRenderBuiltinExpr(expr, env, stbl, lang);
    } else {
      const fn = xarWrapRecv(xarRenderExpr(hd, env, stbl, lang));
      const vals = xarRenderExprList(tail(expr), env, stbl, lang, null);
      return xarFmtDelim((fn + "("), ")", vals, xarLangUnit(lang), null, 100n);
    }
  } else {
    return xarLitNil(lang);
  }
}

/**
 * Expression-mode helper for (match ...) in Python
 * Compile an Alien match pattern into an inline Python boolean test expression for expression-mode
 * `(match ...)`.
 */
function xarPatExprCondIn(pat, scrut, env, stbl) {
  if ((pat === null)) {
    return ("(" + scrut + " is None)");
  } else if (al_eq(pat, true)) {
    return ("(" + scrut + " is True)");
  } else if ((numberp(pat) || f64p(pat))) {
    return ("al_equal(" + scrut + ", " + xarNumLit(pat, "py") + ")");
  } else if (stringp(pat)) {
    return ("(" + scrut + " == " + xarEscapeStr(pat) + ")");
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "nil")) {
      return ("(" + scrut + " is None)");
    } else if (al_equal(nm, "t")) {
      return ("(" + scrut + " is True)");
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return ("isinstance(" + scrut + ", " + xarLookupPascalIn(nm, env, stbl, xarStblKw(stbl, "py"), "py") + ")");
    } else {
      return "True";
    }
  } else if ((!pairp(pat))) {
    return "True";
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return ("al_equal(" + scrut + ", " + xarRenderQuote(head(tail(pat)), "py") + ")");
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return ("al_equal(" + scrut + ", " + xarRenderQuote(pat, "py") + ")");
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarPatOrCondIn(args, scrut, env, stbl, null);
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        return ("(is_pair(" + scrut + ") and " + xarPatExprCondIn(head(args), ("head(" + scrut + ")"), env, stbl) + " and " + xarPatExprCondIn(head(tail(args)), ("tail(" + scrut + ")"), env, stbl) + ")");
      } else {
        return "False";
      }
    } else if (al_equal(hn, "list")) {
      return xarPatListCondIn(args, scrut, env, stbl);
    } else if (al_equal(hn, "vec")) {
      return xarPatVecCondIn(args, 0n, xarProperListLen(args), scrut, env, stbl, null);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const sname = xarLookupPascalIn(hn, env, stbl, xarStblKw(stbl, "py"), "py");
      return xarPatStructCondIn(sname, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl);
    } else {
      return "False";
    }
  } else {
    return "False";
  }
}

/** Convenience wrapper compiling a Python expression-mode pattern test with no active module scope. */
function xarPatExprCond(pat, scrut, stbl) {
  return xarPatExprCondIn(pat, scrut, null, stbl);
}

/** Combine sub-pattern tests of an `(or p1 p2 ...)` match pattern into a Python disjunction. */
function xarPatOrCondIn(pats, scrut, env, stbl, acc) {
  if ((pats === null)) {
    if ((acc === null)) {
      return "False";
    } else {
      return ("(" + stringJoin(reverse(acc), " or ") + ")");
    }
  } else {
    return xarPatOrCondIn(tail(pats), scrut, env, stbl, cons(xarPatExprCondIn(head(pats), scrut, env, stbl), acc));
  }
}

/**
 * Compile a `(list p1 ...)` pattern into nested Python `is_pair`/`head`/`tail` checks ending with `is
 * None`.
 */
function xarPatListCondIn(pats, scrut, env, stbl) {
  if ((pats === null)) {
    return ("(" + scrut + " is None)");
  } else {
    return ("(is_pair(" + scrut + ") and " + xarPatExprCondIn(head(pats), ("head(" + scrut + ")"), env, stbl) + " and " + xarPatListCondIn(tail(pats), ("tail(" + scrut + ")"), env, stbl) + ")");
  }
}

/**
 * Compile a `(vec p1 ...)` pattern into a Python `isinstance(..., list)` + length + element test
 * conjunction.
 */
function xarPatVecCondIn(pats, idx, n, scrut, env, stbl, acc) {
  if ((pats === null)) {
    const hdr = ("isinstance(" + scrut + ", list) and len(" + scrut + ") == " + String(n));
    return ("(" + stringJoin(cons(hdr, reverse(acc)), " and ") + ")");
  } else {
    return xarPatVecCondIn(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, cons(xarPatExprCondIn(head(pats), (scrut + "[" + String(idx) + "]"), env, stbl), acc));
  }
}

/** Build Python attribute sub-tests for each non-wildcard field pattern of a struct/variant match. */
function xarPatStructFieldsCondIn(fields, args, scrut, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarSanitizeIdent(String(head(fields)), "py", xarStblKw(stbl, "py"));
    const sub = xarPatExprCondIn(head(args), (scrut + "." + f), env, stbl);
    return xarPatStructFieldsCondIn(tail(fields), tail(args), scrut, env, stbl, (al_equal(sub, "True") ? acc : cons(sub, acc)));
  }
}

/** Combine a Python `isinstance(scrut, Class)` check with all field sub-pattern checks. */
function xarPatStructCondIn(sname, fields, args, scrut, env, stbl) {
  const hdr = ("isinstance(" + scrut + ", " + sname + ")");
  const subs = xarPatStructFieldsCondIn(fields, args, scrut, env, stbl, null);
  if ((subs === null)) {
    return hdr;
  } else {
    return ("(" + stringJoin(cons(hdr, subs), " and ") + ")");
  }
}

/**
 * Extract `(var-sym . access-expr)` bindings from a pattern for expression-mode `match` or `if`-chain
 * lowering.
 */
function xarPatCollectBindsIn(pat, access, env, stbl, lang, acc) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
      return acc;
    } else {
      return cons(cons(pat, access), acc);
    }
  } else if ((!pairp(pat))) {
    return acc;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) ||
      al_eq(head(pat), sym("__xa_vec_lit")) ||
      al_eq(head(pat), sym("or"))))) {
    return acc;
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      const hacc = ("head(" + access + ")");
      const tacc = ("tail(" + access + ")");
      return xarPatCollectBindsIn(head(tail(args)), tacc, env, stbl, lang, xarPatCollectBindsIn(head(args), hacc, env, stbl, lang, acc));
    } else if (al_equal(hn, "list")) {
      return xarPatCollectListBindsIn(args, access, env, stbl, lang, acc);
    } else if (al_equal(hn, "vec")) {
      return xarPatCollectVecBindsIn(args, 0n, access, env, stbl, lang, acc);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return xarPatCollectStructBindsIn(xarStblGetFieldsIn(hn, env, stbl), args, access, env, stbl, lang, acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/**
 * Recursively collect variable bindings from each element of a `(list ...)` pattern via `head`/`tail`
 * chains.
 */
function xarPatCollectListBindsIn(pats, access, env, stbl, lang, acc) {
  if ((pats === null)) {
    return acc;
  } else {
    return xarPatCollectListBindsIn(tail(pats), ("tail(" + access + ")"), env, stbl, lang, xarPatCollectBindsIn(head(pats), ("head(" + access + ")"), env, stbl, lang, acc));
  }
}

/** Recursively collect variable bindings from each indexed slot of a `(vec ...)` pattern. */
function xarPatCollectVecBindsIn(pats, idx, access, env, stbl, lang, acc) {
  if ((pats === null)) {
    return acc;
  } else {
    return xarPatCollectVecBindsIn(tail(pats), al_wrap((idx + 1n)), access, env, stbl, lang, xarPatCollectBindsIn(head(pats), (access + "[" + String(idx) + "]"), env, stbl, lang, acc));
  }
}

/** Recursively collect variable bindings from each named field of a struct/variant pattern. */
function xarPatCollectStructBindsIn(fields, args, access, env, stbl, lang, acc) {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const f = xarSanitizeIdent(String(head(fields)), lang, xarStblKw(stbl, lang));
    const facc = (access + "." + f);
    return xarPatCollectStructBindsIn(tail(fields), tail(args), access, env, stbl, lang, xarPatCollectBindsIn(head(args), facc, env, stbl, lang, acc));
  }
}

/** Pattern variable set helpers (for `or`-pattern shared bindings & expansion) */
function xarPatBindVarsIn(pat, env, stbl, acc) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
      return acc;
    } else {
      return mapPut(acc, nm, true);
    }
  } else if ((!pairp(pat))) {
    return acc;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return acc;
  } else if (symbolp(head(pat))) {
    return xarPatsBindVarsIn(tail(pat), env, stbl, acc);
  } else {
    return acc;
  }
}

function xarPatsBindVarsIn(ps, env, stbl, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return xarPatsBindVarsIn(tail(ps), env, stbl, xarPatBindVarsIn(head(ps), env, stbl, acc));
  }
}

function xarMapSameKeysLoop(ks, b) {
  if ((ks === null)) {
    return true;
  } else if ((!b.has(head(ks)))) {
    return null;
  } else {
    return xarMapSameKeysLoop(tail(ks), b);
  }
}

function xarMapSameKeysP(a, b) {
  return ((al_len(a) === al_len(b)) ? xarMapSameKeysLoop(mapKeys(a), b) : null);
}

function xarOrSameVarsLoop(ps, v0, env, stbl) {
  if ((ps === null)) {
    return true;
  } else if ((!(al_truthy(xarMapSameKeysP(v0, xarPatBindVarsIn(head(ps), env, stbl, new Map())))))) {
    return null;
  } else {
    return xarOrSameVarsLoop(tail(ps), v0, env, stbl);
  }
}

function xarOrSameVarsInP(ps, env, stbl) {
  if ((ps === null)) {
    return null;
  } else {
    const v0 = xarPatBindVarsIn(head(ps), env, stbl, new Map());
    return xarOrSameVarsLoop(tail(ps), v0, env, stbl);
  }
}

function xarSharedAddVars(ks, rmap, shared) {
  if ((ks === null)) {
    return shared;
  } else {
    const k = head(ks);
    const v = rmap.get(k);
    return xarSharedAddVars(tail(ks), rmap, ((v === null) ? shared : mapPut(shared, k, v)));
  }
}

function xarPatHasOrBindsInP(pat, env, stbl) {
  if (((!pairp(pat)) || (!symbolp(head(pat))))) {
    return null;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return null;
  } else if (al_equal(String(head(pat)), "or")) {
    return al_bool((al_len(xarPatsBindVarsIn(tail(pat), env, stbl, new Map())) > 0n));
  } else {
    return xarPatsHasOrBindsInP(tail(pat), env, stbl);
  }
}

function xarPatsHasOrBindsInP(ps, env, stbl) {
  if ((ps === null)) {
    return null;
  } else if (al_truthy(xarPatHasOrBindsInP(head(ps), env, stbl))) {
    return true;
  } else {
    return xarPatsHasOrBindsInP(tail(ps), env, stbl);
  }
}

function xarPatCartPrependOne(h, tails, acc) {
  if ((tails === null)) {
    return reverse(acc);
  } else {
    return xarPatCartPrependOne(h, tail(tails), cons(cons(h, head(tails)), acc));
  }
}

function xarPatCartPrepend(heads, tails, acc) {
  if ((heads === null)) {
    return acc;
  } else {
    return xarPatCartPrepend(tail(heads), tails, xarAppendFast(acc, xarPatCartPrependOne(head(heads), tails, null)));
  }
}

function xarPatExpandArgs(args, env, stbl) {
  if ((args === null)) {
    return [null];
  } else {
    const hAlts = xarPatExpandOrsIn(head(args), env, stbl);
    const tAlts = xarPatExpandArgs(tail(args), env, stbl);
    return xarPatCartPrepend(hAlts, tAlts, null);
  }
}

function xarPatWrapHead(hd, combos, acc) {
  if ((combos === null)) {
    return reverse(acc);
  } else {
    return xarPatWrapHead(hd, tail(combos), cons(cons(hd, head(combos)), acc));
  }
}

function xarPatExpandOrList(ps, env, stbl, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return xarPatExpandOrList(tail(ps), env, stbl, xarAppendFast(acc, xarPatExpandOrsIn(head(ps), env, stbl)));
  }
}

function xarPatExpandOrsIn(pat, env, stbl) {
  if ((!(al_truthy(xarPatHasOrBindsInP(pat, env, stbl))))) {
    return [pat];
  } else if (al_equal(String(head(pat)), "or")) {
    return xarPatExpandOrList(tail(pat), env, stbl, null);
  } else {
    return xarPatWrapHead(head(pat), xarPatExpandArgs(tail(pat), env, stbl), null);
  }
}

function xarOrPlainClauses(alts, body, rem) {
  if ((alts === null)) {
    return rem;
  } else {
    return cons(cons(head(alts), body), xarOrPlainClauses(tail(alts), body, rem));
  }
}

function xarNegateCondList(conds, lang, acc) {
  if ((conds === null)) {
    return reverse(acc);
  } else {
    const c = head(conds);
    const nc = (al_equal(lang, "py") ? ("(not " + c + ")") : ("(!" + xarWrapRecv(c) + ")"));
    return xarNegateCondList(tail(conds), lang, cons(nc, acc));
  }
}

function xarPrependPrevNegs(prevConds, condS, lang) {
  if ((prevConds === null)) {
    return condS;
  } else {
    const negs = xarNegateCondList(reverse(prevConds), lang, null);
    const sep = (al_equal(lang, "py") ? " and " : " && ");
    return ("(" + stringJoin(xarAppendFast(negs, [condS]), sep) + ")");
  }
}

/**
 * Split a `match` clause into `(values pattern has-guard guard-expr body-forms)`, handling optional
 * `:when` guards.
 */
function xarSplitMatchClause(cl) {
  if ((pairp(cl) &&
    pairp(tail(cl)) &&
    pairp(tail(tail(cl))) &&
    symbolp(head(tail(cl))) &&
    al_equal(stringDowncase(String(head(tail(cl)))), ":when") &&
    pairp(tail(tail(tail(cl)))))) {
    return [head(cl), true, head(tail(tail(cl))), tail(tail(tail(cl)))];
  } else {
    return [(pairp(cl) ? head(cl) : sym("_")), null, null, (pairp(cl) ? tail(cl) : [null])];
  }
}

/**
 * Separate a `recv-match` clause list into pattern clauses plus an optional `(:after timeout ...)`
 * fallback.
 */
function xarSplitRecvClauses(clauses, accP) {
  if ((clauses === null)) {
    return [reverse(accP), null, null, null];
  } else {
    const cl = head(clauses);
    if ((pairp(cl) &&
      pairp(head(cl)) &&
      symbolp(head(head(cl))) &&
      al_equal(stringDowncase(String(head(head(cl)))), ":after"))) {
      const a0 = head(cl);
      const toE = (pairp(tail(a0)) ? head(tail(a0)) : 0n);
      const abody = ((tail(cl) === null) ? [null] : tail(cl));
      return [reverse(accP), true, toE, abody];
    } else {
      return xarSplitRecvClauses(tail(clauses), cons(cl, accP));
    }
  }
}

function xarPatIsAdtInP(pat, env, stbl) {
  if ((pairp(pat) && symbolp(head(pat)) && al_equal(String(head(pat)), "or"))) {
    return xarPatsAnyAdtInP(tail(pat), env, stbl);
  } else if ((pairp(pat) && symbolp(head(pat)) && al_truthy(xarAdtCtorHeadP(String(head(pat)), env, stbl)))) {
    return true;
  } else if ((symbolp(pat) &&
    al_truthy((() => {
      const sn = stringDowncase(String(pat));
      return (
        (!(al_equal(sn, "_")))
          ? (
            (!(al_equal(sn, "else")))
              ? (
                (!(al_equal(sn, "t")))
                  ? ((!(al_equal(sn, "nil"))) ? xarAdtCtorHeadP(String(pat), env, stbl) : null)
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    return true;
  } else {
    return null;
  }
}

function xarPatsAnyAdtInP(ps, env, stbl) {
  if ((ps === null)) {
    return null;
  } else if (al_truthy(xarPatIsAdtInP(head(ps), env, stbl))) {
    return true;
  } else {
    return xarPatsAnyAdtInP(tail(ps), env, stbl);
  }
}

/**
 * Detect whether any clause in a `match` discriminates on an ADT variant (so bare `t` acts as a
 * wildcard fallback rather than boolean true).
 */
function xarMatchAdtInP(clauses, env, stbl) {
  if (((clauses === null) || (stbl === null))) {
    return null;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return xarMatchAdtInP(tail(clauses), env, stbl);
    } else if (al_truthy(xarPatIsAdtInP(head(cl), env, stbl))) {
      return true;
    } else {
      return xarMatchAdtInP(tail(clauses), env, stbl);
    }
  }
}

/** Top-level wrapper checking whether a `match` clause list matches on ADT variants. */
function xarMatchAdtP(clauses, stbl) {
  return xarMatchAdtInP(clauses, null, stbl);
}

function xarPyWrapPatGuard(bnds, guard, env, stbl) {
  if ((bnds === null)) {
    return xarRenderCond(guard, env, stbl, "py");
  } else {
    const [ps, as, env2] = xarPyPatBindsPrep(bnds, env, null, null);
    const gstr = xarRenderCond(guard, env2, stbl, "py");
    return ("(lambda " + stringJoin(ps, ", ") + ": " + gstr + ")(" + stringJoin(as, ", ") + ")");
  }
}

function xarPyMatchExprOrAlts(mv, alts, guard, body, rem, env, stbl, isAdt, prevConds) {
  if ((alts === null)) {
    return xarPyMatchExprLoop(mv, rem, env, stbl, isAdt);
  } else {
    const pat = head(alts);
    const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
    const condS = (al_truthy(isWild) ? "True" : xarPatExprCondIn(pat, mv, env, stbl));
    const bnds = (al_truthy(isWild) ? null : reverse(xarPatCollectBindsIn(pat, mv, env, stbl, "py", null)));
    const bExpr = xarPyWrapPatBinds(bnds, body, env, stbl);
    const gExpr = xarPyWrapPatGuard(bnds, guard, env, stbl);
    const c1 = (al_equal(condS, "True") ? gExpr : ("(" + condS + " and " + gExpr + ")"));
    const fullCond = xarPrependPrevNegs(prevConds, c1, "py");
    return ("(" + bExpr + " if " + fullCond + " else " + xarPyMatchExprOrAlts(mv, tail(alts), guard, body, rem, env, stbl, isAdt, cons(condS, prevConds)) + ")");
  }
}

/**
 * Lower expression-position `(match ...)` in Python into nested ternary expressions with optional
 * `:when` guards and pattern bindings.
 */
function xarPyMatchExprLoop(mv, clauses, env, stbl, isAdt) {
  if ((clauses === null)) {
    return "None";
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarPyMatchExprLoop(mv, rem, env, stbl, isAdt);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarPyMatchExprOrAlts(mv, alts, guard, body, rem, env, stbl, isAdt, null);
        } else {
          return xarPyMatchExprLoop(mv, xarOrPlainClauses(alts, body, rem), env, stbl, isAdt);
        }
      } else {
        const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
        const condS = (al_truthy(isWild) ? "True" : xarPatExprCondIn(pat, mv, env, stbl));
        const bnds = (al_truthy(isWild) ? null : reverse(xarPatCollectBindsIn(pat, mv, env, stbl, "py", null)));
        const bExpr = xarPyWrapPatBinds(bnds, body, env, stbl);
        const gExpr = (al_truthy(hasG) ? xarPyWrapPatGuard(bnds, guard, env, stbl) : null);
        const fullCond = ((!al_truthy(hasG)) ? condS : (al_equal(condS, "True") ? gExpr : ("(" + condS + " and " + gExpr + ")")));
        if (((!al_truthy(hasG)) && al_equal(condS, "True"))) {
          return bExpr;
        } else {
          return xarFmtCondExpr(fullCond, bExpr, xarPyMatchExprLoop(mv, rem, env, stbl, isAdt), "py");
        }
      }
    }
  }
}

/**
 * Lower expression-position `(recv-match ...)` in Python using `recv()` or `recv_timeout(...)` with
 * an `:after` timeout branch.
 */
function xarPyRecvMatchExpr(args, env, stbl) {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(args, null);
  const isAdt = xarMatchAdtInP(pcls, env, stbl);
  if ((!al_truthy(hasAfter))) {
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "py", true);
    const bodyS = xarPyMatchExprLoop(mv, pcls, env2, stbl, isAdt);
    return xarPyFmtIifeLambda(mv, bodyS, "recv()");
  } else {
    const [msgv, env1] = xarEnvAlloc(sym("__xar_msg"), env, "py", true);
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env1, "py", true);
    const tstr = xarRenderExpr(toE, env, stbl, "py");
    const aExpr = xarRenderPrognExpr(abody, env1, stbl, "py");
    const mExpr = ((pcls === null) ? "None" : xarPyMatchExprLoop(mv, pcls, env2, stbl, isAdt));
    const valExpr = ((pcls === null) ? "None" : xarPyFmtIifeLambda(mv, mExpr, (msgv + "[1]")));
    const condBody = xarFmtCondExpr(("(" + msgv + " is None)"), aExpr, valExpr, "py");
    return xarPyFmtIifeLambda(msgv, condBody, ("recv_timeout(" + tstr + ")"));
  }
}

/**
 * Wrap a Python expression-mode match body or guard in an immediately invoked lambda binding
 * extracted pattern variables.
 */
function xarPyWrapPatBinds(bnds, body, env, stbl) {
  if ((bnds === null)) {
    return xarRenderPrognExpr(body, env, stbl, "py");
  } else {
    const [ps, as, env2] = xarPyPatBindsPrep(bnds, env, null, null);
    const bstr = xarRenderPrognExpr(body, env2, stbl, "py");
    return ("(lambda " + stringJoin(ps, ", ") + ": " + bstr + ")(" + stringJoin(as, ", ") + ")");
  }
}

/** Allocate fresh Python parameter names for extracted `(sym . access-expr)` pattern bindings. */
function xarPyPatBindsPrep(bnds, env, accPs, accAs) {
  if ((bnds === null)) {
    return [reverse(accPs), reverse(accAs), env];
  } else {
    const sym_2 = head(head(bnds));
    const aexpr = tail(head(bnds));
    const [nm, env2] = xarEnvAlloc(sym_2, env, "py", true);
    return xarPyPatBindsPrep(tail(bnds), env2, cons(nm, accPs), cons(aexpr, accAs));
  }
}

/**
 * Python 3.10+ native `match` statement pattern compiler
 * Test whether a pattern symbol is a variable binder rather than `_`, `nil`, `t`, or a 0-field ADT variant (a
 * top-level `else` head was already normalized to `_`).
 */
function xarPyPatIsVarInP(pat, env, stbl) {
  return (
    symbolp(pat)
      ? (() => {
        const nm = String(pat);
        return (
          al_bool((!(al_equal(nm, "_")))) &&
          (
            al_bool((!(al_equal(nm, "nil")))) &&
            (al_bool((!(al_equal(nm, "t")))) && al_bool((!(al_truthy(xarAdtZeroFieldInP(pat, env, stbl))))))
          )
        );
      })()
      : null
  );
}

/**
 * Check whether a pattern binds any variables (used to disallow binding inside Python `or`
 * sub-patterns).
 */
function xarPyPatHasBindsInP(pat, env, stbl) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return null;
  } else if (symbolp(pat)) {
    return xarPyPatIsVarInP(pat, env, stbl);
  } else if ((!pairp(pat))) {
    return null;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return null;
  } else if (symbolp(head(pat))) {
    return xarPyPatsAnyBindInP(tail(pat), env, stbl);
  } else {
    return null;
  }
}

/** Return true if any pattern in a list binds a variable. */
function xarPyPatsAnyBindInP(ps, env, stbl) {
  if ((ps === null)) {
    return null;
  } else if (al_truthy(xarPyPatHasBindsInP(head(ps), env, stbl))) {
    return true;
  } else {
    return xarPyPatsAnyBindInP(tail(ps), env, stbl);
  }
}

/**
 * Flatten nested (cons p1 (cons p2 ... tail)) for Python PEP 634 sequence patterns.
 * Returns (values heads-list tail-pat ok-p). Valid PEP 634 tails: nil, 'nil, (list ...), _, else, or bare var.
 */
function xarPyConsFlatten(pat, env, stbl, acc) {
  if ((pairp(pat) &&
    symbolp(head(pat)) &&
    al_equal(String(head(pat)), "cons") &&
    (xarProperListLen(tail(pat)) === 2n))) {
    return xarPyConsFlatten(head(tail(tail(pat))), env, stbl, cons(head(tail(pat)), acc));
  } else if (((pat === null) ||
    (symbolp(pat) && al_equal(String(pat), "nil")) ||
    (pairp(pat) &&
      symbolp(head(pat)) &&
      al_eq(head(pat), sym("quote")) &&
      (head(tail(pat)) === null)))) {
    return [reverse(acc), null, true];
  } else if ((pairp(pat) &&
    symbolp(head(pat)) &&
    al_equal(String(head(pat)), "list") &&
    al_truthy(xarProperListP(tail(pat))))) {
    return [xarAppendFast(reverse(acc), tail(pat)), null, true];
  } else if ((symbolp(pat) && al_equal(String(pat), "_"))) {
    return [reverse(acc), sym("_"), true];
  } else if (al_truthy(xarPyPatIsVarInP(pat, env, stbl))) {
    return [reverse(acc), pat, true];
  } else {
    return [null, null, null];
  }
}

/**
 * Python PEP 634 `case 0:` / `case 1:` / `case 1.0:` uses `==`, conflating bool/int/float.
 * Reject bare and quoted numeric literals here so Python falls back to the `al_equal` if-chain!
 * Check whether a pattern can be compiled directly to a Python 3.10+ `match`/`case` pattern without
 * losing semantics or irrefutability rules.
 */
function xarPyPatCanMatchInP(pat, env, stbl, isLast) {
  if (((pat === null) || al_eq(pat, true) || stringp(pat))) {
    return true;
  } else if ((numberp(pat) || f64p(pat))) {
    return null;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    return (
      al_equal(nm, "_")
        ? true
        : (
          al_equal(nm, "nil")
            ? true
            : (al_equal(nm, "t") ? true : al_or(xarAdtZeroFieldInP(pat, env, stbl), () => isLast))
        )
    );
  } else if ((!pairp(pat))) {
    return null;
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return (
      symbolp(head(tail(pat))) ||
      (
        al_bool((head(tail(pat)) === null)) ||
        (al_eq(head(tail(pat)), true) || stringp(head(tail(pat))))
      )
    );
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return null;
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return (
        al_truthy(xarOrSameVarsInP(args, env, stbl))
          ? (al_truthy(xarPyPatsNoQuoteP(args)) ? xarPyPatsCanMatchInP(args, env, stbl, isLast) : null)
          : null
      );
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        const [heads, _tail, okF] = xarPyConsFlatten(pat, env, stbl, null);
        return (al_truthy(okF) ? xarPyPatsCanMatchInP(heads, env, stbl, true) : null);
      } else {
        return null;
      }
    } else if (al_truthy(xarStrEq2(hn, "list", "vec"))) {
      return xarPyPatsCanMatchInP(args, env, stbl, true);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return (
        (xarProperListLen(args) === xarProperListLen(xarStblGetFieldsIn(hn, env, stbl)))
          ? xarPyPatsCanMatchInP(args, env, stbl, true)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verify that every sub-pattern in a list is eligible for Python native `match`/`case` compilation. */
function xarPyPatsCanMatchInP(ps, env, stbl, isLast) {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xarPyPatCanMatchInP(head(ps), env, stbl, isLast))) {
    return xarPyPatsCanMatchInP(tail(ps), env, stbl, isLast);
  } else {
    return null;
  }
}

/**
 * Reject quoted symbols inside Python `or` patterns since they require guard temporaries unsupported
 * across `|` alternatives.
 */
function xarPyPatsNoQuoteP(ps) {
  if ((ps === null)) {
    return true;
  } else {
    const p = head(ps);
    if ((pairp(p) && symbolp(head(p)) && al_eq(head(p), sym("quote")) && symbolp(head(tail(p))))) {
      return null;
    } else if (pairp(p)) {
      return (al_truthy(xarPyPatsNoQuoteP(p)) ? xarPyPatsNoQuoteP(tail(ps)) : null);
    } else {
      return xarPyPatsNoQuoteP(tail(ps));
    }
  }
}

/**
 * Determine whether an entire `(match ...)` can use Python 3.10+ native `match`/`case`, falling back
 * to `if`/`elif` otherwise.
 */
function xarPyMatchAllOkInP(clauses, env, stbl) {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const [pat, hasG, _g, _b] = xarSplitMatchClause(cl);
      if (al_truthy(xarPyPatCanMatchInP(pat, env, stbl, ((rem === null) ? true : hasG)))) {
        return xarPyMatchAllOkInP(rem, env, stbl);
      } else {
        return null;
      }
    }
  }
}

/**
 * Allocate an unused `_xa_mN` temporary identifier for guarding quoted-symbol patterns in Python
 * `match`.
 */
function xarPyFreshTemp(gid, env) {
  const used = xarEnvUsed(env);
  const cand = ("_xa_m" + String(gid));
  if (used.has(cand)) {
    return xarPyFreshTemp(al_wrap((gid + 1n)), env);
  } else {
    const nenv = [
      xarEnvRmap(env),
      mapPut(used, cand, true),
      xarEnvKw(env),
      xarEnvCurmod(env),
      xarEnvAliases(env),
      xarEnvUnqual(env)
    ];
    return [cand, nenv, al_wrap((gid + 1n))];
  }
}

function xarStrListHasP(xs, s) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xarStrListHasP(tail(xs), s);
  }
}

function xarPyStarNormLines(svs, lvl, acc) {
  if ((svs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(svs);
    return xarPyStarNormLines(tail(svs), lvl, cons((xarIndent(lvl) + v + " = " + v + " or None\n"), acc));
  }
}

function xarPyStarGuardArgs(svs, acc) {
  if ((svs === null)) {
    return reverse(acc);
  } else {
    return xarPyStarGuardArgs(tail(svs), cons(("(" + head(svs) + " or None)"), acc));
  }
}

/**
 * Compile Python `match` pattern -> (values pat-str guards-rev star-vars-rev env gid)
 * `shared` maps bound symbol names from earlier `or` alternatives to their already-allocated rendered names.
 * `stars` collects capture variable names bound via `*rest` so empty `[]` is normalized to `None` (Alien `nil`).
 */
function xarPyCompilePatIn(pat, env, stbl, guards, stars, gid, shared) {
  if ((pat === null)) {
    return ["None", guards, stars, env, gid];
  } else if (al_eq(pat, true)) {
    return ["True", guards, stars, env, gid];
  } else if ((numberp(pat) || f64p(pat))) {
    return [xarNumLit(pat, "py"), guards, stars, env, gid];
  } else if (stringp(pat)) {
    return [xarEscapeStr(pat), guards, stars, env, gid];
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "_")) {
      return ["_", guards, stars, env, gid];
    } else if (al_equal(nm, "nil")) {
      return ["None", guards, stars, env, gid];
    } else if (al_equal(nm, "t")) {
      return ["True", guards, stars, env, gid];
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return [(xarLookupPascalIn(nm, env, stbl, xarStblKw(stbl, "py"), "py") + "()"), guards, stars, env, gid];
    } else if (((!(shared === null)) && shared.has(nm))) {
      return [shared.get(nm), guards, stars, env, gid];
    } else {
      const [vn, env2] = xarEnvAlloc(pat, env, "py", true);
      return [vn, guards, stars, env2, gid];
    }
  } else if ((pairp(pat) && symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    const qv = head(tail(pat));
    if ((qv === null)) {
      return ["None", guards, stars, env, gid];
    } else if (al_eq(qv, true)) {
      return ["True", guards, stars, env, gid];
    } else if ((numberp(qv) || f64p(qv))) {
      return [xarNumLit(qv, "py"), guards, stars, env, gid];
    } else if (stringp(qv)) {
      return [xarEscapeStr(qv), guards, stars, env, gid];
    } else {
      const [gv, env2, gid2] = xarPyFreshTemp(gid, env);
      const gcond = (gv + " == " + xarRenderQuote(qv, "py"));
      return [gv, cons(gcond, guards), stars, env2, gid2];
    }
  } else if ((pairp(pat) && symbolp(head(pat)))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      if ((args === null)) {
        return ["_", guards, stars, env, gid];
      } else {
        const [p0, g1, s1, env1, gid1] = xarPyCompilePatIn(head(args), env, stbl, guards, stars, gid, shared);
        const v0 = xarPatBindVarsIn(head(args), env, stbl, new Map());
        const orSh = xarSharedAddVars(mapKeys(v0), xarEnvRmap(env1), ((shared === null) ? new Map() : shared));
        const [ps, g2, s2, env2, gid2] = xarPyCompilePatListIn(tail(args), env1, stbl, g1, s1, gid1, orSh, [p0]);
        return [stringJoin(ps, " | "), g2, s2, env2, gid2];
      }
    } else if (al_equal(hn, "cons")) {
      const [heads, tailPat, _ok] = xarPyConsFlatten(pat, env, stbl, null);
      const [ps, g1, s1, env1, gid1] = xarPyCompilePatListIn(heads, env, stbl, guards, stars, gid, shared, null);
      if ((tailPat === null)) {
        return [("[" + stringJoin(ps, ", ") + "]"), g1, s1, env1, gid1];
      } else {
        const [tstr, g2, s2, env2, gid2] = xarPyCompilePatIn(tailPat, env1, stbl, g1, s1, gid1, shared);
        const isW = al_equal(tstr, "_");
        const restP = (al_truthy(isW) ? "*_" : ("*" + tstr));
        const s3 = ((al_truthy(isW) || al_truthy(xarStrListHasP(s2, tstr))) ? s2 : cons(tstr, s2));
        return [("[" + stringJoin(xarAppendFast(ps, [restP]), ", ") + "]"), g2, s3, env2, gid2];
      }
    } else if (al_equal(hn, "list")) {
      if ((args === null)) {
        return ["None", guards, stars, env, gid];
      } else {
        const [ps, g2, s2, env2, gid2] = xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, null);
        return [("[" + stringJoin(ps, ", ") + "]"), g2, s2, env2, gid2];
      }
    } else if (al_equal(hn, "vec")) {
      const [ps, g2, s2, env2, gid2] = xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, null);
      return [("[" + stringJoin(ps, ", ") + "]"), g2, s2, env2, gid2];
    } else {
      const sname = xarLookupPascalIn(hn, env, stbl, xarStblKw(stbl, "py"), "py");
      const [ps, g2, s2, env2, gid2] = xarPyCompilePatListIn(args, env, stbl, guards, stars, gid, shared, null);
      return [(sname + "(" + stringJoin(ps, ", ") + ")"), g2, s2, env2, gid2];
    }
  } else {
    return ["_", guards, stars, env, gid];
  }
}

/**
 * Compile a list of sub-patterns for Python native `match`, threading guard expressions, lexical env,
 * and temp IDs.
 */
function xarPyCompilePatListIn(pats, env, stbl, guards, stars, gid, shared, acc) {
  if ((pats === null)) {
    return [reverse(acc), guards, stars, env, gid];
  } else {
    const [ps, g2, s2, env2, gid2] = xarPyCompilePatIn(head(pats), env, stbl, guards, stars, gid, shared);
    return xarPyCompilePatListIn(tail(pats), env2, stbl, g2, s2, gid2, shared, cons(ps, acc));
  }
}

function xarPyCompilePat(pat, env, stbl, guards, gid) {
  return xarPyCompilePatIn(pat, env, stbl, guards, null, gid, null);
}

/**
 * Emit Python 3.10+ `case <pat> [if <guards>]:` blocks for every clause of a native `match`
 * statement.
 */
function xarRenderPyMatchClauses(clauses, mode, lvl, env, stbl, isAdt, acc) {
  if ((clauses === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderPyMatchClauses(rem, mode, lvl, env, stbl, isAdt, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
      const [pstr, guards0, stars0, env2, _gid] = (al_truthy(isWild) ? ["_", null, null, env, 0n] : xarPyCompilePat(pat, env, stbl, null, 0n));
      const svs = reverse(stars0);
      const g0 = (al_truthy(hasG) ? xarRenderCond(guard, env2, stbl, "py") : null);
      const g1 = (
        (al_truthy(hasG) && (!(svs === null)))
          ? ("(lambda " + stringJoin(svs, ", ") + ": " + g0 + ")(" + stringJoin(xarPyStarGuardArgs(svs, null), ", ") + ")")
          : g0
      );
      const guards = (al_truthy(hasG) ? cons(g1, guards0) : guards0);
      const pad = xarIndent(lvl);
      const graw = (
        (guards === null)
          ? ""
          : (() => {
            const gs = reverse(guards);
            if ((tail(gs) === null)) {
              return head(gs);
            } else {
              return xarFmtBinChain(gs, "and", "    ", 96n);
            }
          })()
      );
      const gstr = ((guards === null) ? "" : (" if " + xarIndentCont(xarWrapPyCond(graw), pad)));
      const hdr = (pad + "case " + pstr + gstr + ":\n");
      const normS = xarPyStarNormLines(svs, al_wrap((lvl + 1n)), null);
      const b1 = ((rawBody === null) ? [null] : rawBody);
      const bstr = (normS + xarRenderStmts(b1, mode, al_wrap((lvl + 1n)), env2, stbl, "py", null));
      return xarRenderPyMatchClauses(rem, mode, lvl, env, stbl, isAdt, cons(bstr, cons(hdr, acc)));
    }
  }
}

/**
 * JS/TS/Py-fallback `match` via clean if/else if/else chain
 * Compile an Alien match pattern into a JS/TS/Rust-fallback boolean condition expression against the
 * scrutinee.
 */
function xarJsPatCondIn(pat, scrut, env, stbl, lang) {
  if ((pat === null)) {
    return ("(" + scrut + " === null)");
  } else if (al_eq(pat, true)) {
    return ("(" + scrut + " === true)");
  } else if ((numberp(pat) || f64p(pat))) {
    return ("(" + scrut + " === " + xarNumLit(pat, lang) + ")");
  } else if (stringp(pat)) {
    return ("(" + scrut + " === " + xarEscapeStr(pat) + ")");
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "nil")) {
      return ("(" + scrut + " === null)");
    } else if (al_equal(nm, "t")) {
      return ("(" + scrut + " === true)");
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return xarJsPatStructIn(nm, null, null, scrut, env, stbl, lang);
    } else {
      return "true";
    }
  } else if ((!pairp(pat))) {
    return "true";
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return ("(" + scrut + " === " + xarRenderQuote(head(tail(pat)), lang) + ")");
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return ("(" + scrut + " === " + xarRenderQuote(pat, lang) + ")");
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarJsPatOrIn(args, scrut, env, stbl, lang, null);
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        return ("(isPair(" + scrut + ") && " + xarJsPatCondIn(head(args), ("head(" + scrut + ")"), env, stbl, lang) + " && " + xarJsPatCondIn(head(tail(args)), ("tail(" + scrut + ")"), env, stbl, lang) + ")");
      } else {
        return "false";
      }
    } else if (al_equal(hn, "list")) {
      return xarJsPatListIn(args, scrut, env, stbl, lang);
    } else if (al_equal(hn, "vec")) {
      return xarJsPatVecIn(args, 0n, xarProperListLen(args), scrut, env, stbl, lang, null);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return xarJsPatStructIn(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl, lang);
    } else {
      return "false";
    }
  } else {
    return "false";
  }
}

/** Convenience wrapper compiling a JS/TS pattern condition without an active module scope. */
function xarJsPatCond(pat, scrut, stbl, lang) {
  return xarJsPatCondIn(pat, scrut, null, stbl, lang);
}

/** Combine sub-pattern tests of an `(or ...)` pattern into a `||` disjunction for `if`-chain lowering. */
function xarJsPatOrIn(pats, scrut, env, stbl, lang, acc) {
  if ((pats === null)) {
    if ((acc === null)) {
      return "false";
    } else {
      return ("(" + stringJoin(reverse(acc), " || ") + ")");
    }
  } else {
    return xarJsPatOrIn(tail(pats), scrut, env, stbl, lang, cons(xarJsPatCondIn(head(pats), scrut, env, stbl, lang), acc));
  }
}

/** Compile a `(list ...)` pattern into nested `isPair`/`head`/`tail` checks terminated by `=== null`. */
function xarJsPatListIn(pats, scrut, env, stbl, lang) {
  if ((pats === null)) {
    return ("(" + scrut + " === null)");
  } else {
    return ("(isPair(" + scrut + ") && " + xarJsPatCondIn(head(pats), ("head(" + scrut + ")"), env, stbl, lang) + " && " + xarJsPatListIn(tail(pats), ("tail(" + scrut + ")"), env, stbl, lang) + ")");
  }
}

/** Compile a `(vec ...)` pattern into an `Array.isArray` + exact-length + per-index check conjunction. */
function xarJsPatVecIn(pats, idx, n, scrut, env, stbl, lang, acc) {
  if ((pats === null)) {
    const hdr = ("Array.isArray(" + scrut + ") && " + scrut + ".length === " + String(n));
    return ("(" + stringJoin(cons(hdr, reverse(acc)), " && ") + ")");
  } else {
    return xarJsPatVecIn(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, lang, cons(xarJsPatCondIn(head(pats), (scrut + "[" + String(idx) + "]"), env, stbl, lang), acc));
  }
}

/**
 * Build field-access sub-conditions for every non-trivial field pattern of a struct or ADT match in
 * JS/TS.
 */
function xarJsPatStructFieldsIn(fields, args, scrut, env, stbl, lang, acc) {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarSanitizeIdent(String(head(fields)), lang, xarStblKw(stbl, lang));
    const sub = xarJsPatCondIn(head(args), (scrut + "." + f), env, stbl, lang);
    return xarJsPatStructFieldsIn(tail(fields), tail(args), scrut, env, stbl, lang, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/**
 * Compile a struct or ADT variant test using the collision-free discriminant tag for ADTs or
 * `isStruct(...)` for structs.
 */
function xarJsPatStructIn(hn, fields, args, scrut, env, stbl, lang) {
  const [adtKey, _bk, _m, tmod] = xarResolveAdtVar(hn, env, stbl);
  const kw = xarStblKw(stbl, lang);
  const hdr = (
    (!(adtKey === null))
      ? (() => {
        const tlow = stbl.get(adtKey);
        const dkey = ((tmod === null) ? tlow : (tmod + "/" + tlow));
        const dt = stbl.get(("__adt_dtag_" + dkey));
        const dtag = ((dt === null) ? "tag" : dt);
        const tagS = xarLookupPascalIn(hn, env, stbl, kw, lang);
        return ("(" + scrut + " !== null && typeof " + scrut + " === \"object\" && " + scrut + "." + dtag + " === " + xarEscapeStr(tagS) + ")");
      })()
      : (() => {
        const sname = xarLookupPascalIn(hn, env, stbl, kw, lang);
        return ("isStruct(" + scrut + ", " + xarEscapeStr(sname) + ")");
      })()
  );
  const subs = xarJsPatStructFieldsIn(fields, args, scrut, env, stbl, lang, null);
  if ((subs === null)) {
    return hdr;
  } else {
    return ("(" + stringJoin(cons(hdr, subs), " && ") + ")");
  }
}

/** Dedicated Rust predicate renderer for non-ADT `if`-chain match fallback (never emits JS syntax!) */
function xarRustAndParts(parts) {
  if ((parts === null)) {
    return "true";
  } else if ((tail(parts) === null)) {
    return head(parts);
  } else {
    return ("(" + stringJoin(parts, " && ") + ")");
  }
}

function xarRustKeepNontrivial(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarRustKeepNontrivial(tail(xs), (al_equal(head(xs), "true") ? acc : cons(head(xs), acc)));
  }
}

function xarRustPatCondIn(pat, scrut, env, stbl) {
  if ((pat === null)) {
    return (xarWrapRecv(scrut) + ".is_none()");
  } else if (al_eq(pat, true)) {
    return ("(" + scrut + " == true)");
  } else if ((numberp(pat) || f64p(pat))) {
    return ("(" + scrut + " == " + xarNumLit(pat, "rust") + ")");
  } else if (stringp(pat)) {
    return ("(" + scrut + " == " + xarEscapeStr(pat) + ")");
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "nil")) {
      return (xarWrapRecv(scrut) + ".is_none()");
    } else if (al_equal(nm, "t")) {
      return ("(" + scrut + " == true)");
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return xarRustPatStructIn(nm, null, null, scrut, env, stbl);
    } else {
      return "true";
    }
  } else if ((!pairp(pat))) {
    return "true";
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return ("(" + scrut + " == " + xarRenderQuote(head(tail(pat)), "rust") + ")");
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return ("(" + scrut + " == " + xarRenderQuote(pat, "rust") + ")");
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarRustPatOrIn(args, scrut, env, stbl, null);
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        const c0 = xarRustPatCondIn(head(args), ("head(" + scrut + ")"), env, stbl);
        const c1 = xarRustPatCondIn(head(tail(args)), ("tail(" + scrut + ")"), env, stbl);
        const ps = xarRustKeepNontrivial([("is_pair(" + scrut + ")"), c0, c1], null);
        return xarRustAndParts(ps);
      } else {
        return "false";
      }
    } else if (al_equal(hn, "list")) {
      return xarRustPatListIn(args, scrut, env, stbl);
    } else if (al_equal(hn, "vec")) {
      return xarRustPatVecIn(args, 0n, xarProperListLen(args), scrut, env, stbl, null);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return xarRustPatStructIn(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl);
    } else {
      return "false";
    }
  } else {
    return "false";
  }
}

function xarRustPatOrIn(pats, scrut, env, stbl, acc) {
  if ((pats === null)) {
    if ((acc === null)) {
      return "false";
    } else {
      return ("(" + stringJoin(reverse(acc), " || ") + ")");
    }
  } else {
    return xarRustPatOrIn(tail(pats), scrut, env, stbl, cons(xarRustPatCondIn(head(pats), scrut, env, stbl), acc));
  }
}

function xarRustPatListIn(pats, scrut, env, stbl) {
  if ((pats === null)) {
    return (xarWrapRecv(scrut) + ".is_none()");
  } else {
    const c0 = xarRustPatCondIn(head(pats), ("head(" + scrut + ")"), env, stbl);
    const c1 = xarRustPatListIn(tail(pats), ("tail(" + scrut + ")"), env, stbl);
    const ps = xarRustKeepNontrivial([("is_pair(" + scrut + ")"), c0, c1], null);
    return xarRustAndParts(ps);
  }
}

function xarRustPatVecIn(pats, idx, n, scrut, env, stbl, acc) {
  if ((pats === null)) {
    const hdr = ("is_vec(" + scrut + ") && " + xarWrapRecv(scrut) + ".len() == " + String(n));
    const subs = xarRustKeepNontrivial(reverse(acc), null);
    return ("(" + stringJoin(cons(hdr, subs), " && ") + ")");
  } else {
    return xarRustPatVecIn(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, cons(xarRustPatCondIn(head(pats), (scrut + "[" + String(idx) + "]"), env, stbl), acc));
  }
}

function xarRustPatStructFieldsIn(fields, args, scrut, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarSanitizeIdent(String(head(fields)), "rust", xarStblKw(stbl, "rust"));
    const sub = xarRustPatCondIn(head(args), (scrut + "." + f), env, stbl);
    return xarRustPatStructFieldsIn(tail(fields), tail(args), scrut, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

function xarRustPatStructIn(hn, fields, args, scrut, env, stbl) {
  const [adtKey, _bk, _m, tmod] = xarResolveAdtVar(hn, env, stbl);
  const kw = xarStblKw(stbl, "rust");
  const hdr = (
    (!(adtKey === null))
      ? (() => {
        const enumRaw = stbl.get(adtKey);
        const enumKey = ((tmod === null) ? enumRaw : (tmod + "/" + enumRaw));
        const vname = xarLookupPascalIn(hn, env, stbl, kw, "rust");
        const ename = xarLookupPascalIn(enumKey, env, stbl, kw, "rust");
        if ((fields === null)) {
          return ("matches!(" + scrut + ", " + ename + "::" + vname + ")");
        } else {
          return ("matches!(" + scrut + ", " + ename + "::" + vname + "(..))");
        }
      })()
      : (() => {
        const sname = xarLookupPascalIn(hn, env, stbl, kw, "rust");
        return ("is_struct(" + scrut + ", " + xarEscapeStr(sname) + ")");
      })()
  );
  const subs = xarRustPatStructFieldsIn(fields, args, scrut, env, stbl, null);
  if ((subs === null)) {
    return hdr;
  } else {
    return ("(" + stringJoin(cons(hdr, subs), " && ") + ")");
  }
}

/**
 * Emit local variable binding statements (`nm = expr` / `const nm = expr` / `let nm = expr`) for a
 * matched branch's extracted fields.
 */
function xarEmitPatBinds(bnds, lvl, env, lang, acc) {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const sym_2 = head(head(bnds));
    const aexpr = tail(head(bnds));
    const pad = xarLangIndent(lang, lvl);
    const [nm, env2] = xarEnvAlloc(sym_2, env, lang, true);
    const line = (al_equal(lang, "py") ? (pad + nm + " = " + aexpr + "\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "const " + nm + " = " + aexpr + ";\n") : (pad + "let " + nm + " = " + aexpr + ";\n")));
    return xarEmitPatBinds(tail(bnds), lvl, env2, lang, cons(line, acc));
  }
}

/**
 * Pair bound guard parameter names with their scrutinee access expressions for inline guard
 * evaluation.
 */
function xarCollectGuardBindParts(bnds, env2, lang, accP, accA) {
  if ((bnds === null)) {
    return [reverse(accP), reverse(accA)];
  } else {
    const b = head(bnds);
    const nm = xarEnvLookup(head(b), env2, lang);
    const ax = tail(b);
    return xarCollectGuardBindParts(tail(bnds), env2, lang, cons(nm, accP), cons(ax, accA));
  }
}

/**
 * Render a `:when` guard expression, wrapping it in an immediately invoked lambda/closure when the
 * guard references pattern binders.
 */
function xarRenderGuardWithBinds(guard, bnds, env2, stbl, lang) {
  const gstr = xarRenderCond(guard, env2, stbl, lang);
  if ((bnds === null)) {
    return gstr;
  } else {
    const [pnames, accs] = xarCollectGuardBindParts(bnds, env2, lang, null, null);
    if (al_equal(lang, "py")) {
      return ("(lambda " + stringJoin(pnames, ", ") + ": " + gstr + ")(" + stringJoin(accs, ", ") + ")");
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return ("((" + stringJoin(pnames, ", ") + ") => " + gstr + ")(" + stringJoin(accs, ", ") + ")");
    } else {
      return ("(|" + stringJoin(pnames, ", ") + "| " + gstr + ")(" + stringJoin(accs, ", ") + ")");
    }
  }
}

function xarIfPatCond(pat, scrut, env, stbl, lang, isWild) {
  if (al_truthy(isWild)) {
    if (al_equal(lang, "py")) {
      return "True";
    } else {
      return "true";
    }
  } else if (al_equal(lang, "py")) {
    return xarPatExprCondIn(pat, scrut, env, stbl);
  } else if (al_equal(lang, "rust")) {
    return xarRustPatCondIn(pat, scrut, env, stbl);
  } else {
    return xarJsPatCondIn(pat, scrut, env, stbl, lang);
  }
}

function xarRenderIfMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, isAdt, prevConds, acc) {
  if ((alts === null)) {
    return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, first, isAdt, acc);
  } else {
    const pat = head(alts);
    const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
    const condBase = xarIfPatCond(pat, scrut, env, stbl, lang, isWild);
    const baseTrue = xarStrEq2(condBase, "True", "true");
    const pad = xarLangIndent(lang, lvl);
    const bnds = (al_truthy(isWild) ? null : reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, null)));
    const [env2, bndS] = xarEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, lang, null);
    const gstr = xarRenderGuardWithBinds(guard, bnds, env2, stbl, lang);
    const c1 = (al_truthy(baseTrue) ? gstr : (al_equal(lang, "py") ? (condBase + " and " + gstr) : (condBase + " && " + gstr)));
    const condS = xarPrependPrevNegs(prevConds, c1, lang);
    const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, lang, null);
    const hdr = xarFmtIfHdr(pad, (al_truthy(first) ? "if" : (al_equal(lang, "py") ? "elif" : "} else if")), condS, lang);
    return xarRenderIfMatchOrGuarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, lang, null, isAdt, cons(condBase, prevConds), cons(bstr, cons(bndS, cons(hdr, acc))));
  }
}

/** Format a JS/TS/Python/Rust `if` or `else if` header line, indenting multi-line conditions cleanly. */
/** @param {string} pad @param {string} kw @param {string} cstr @param {string} lang @returns {string} */
function xarFmtIfHdr(pad, kw, cstr, lang) {
  if (al_equal(lang, "py")) {
    const wc = xarIndentCont(xarWrapPyCond(cstr), pad);
    return (pad + kw + " " + wc + ":\n");
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (pad + kw + " (" + xarIndentCont(cstr, pad) + ") {\n");
  } else {
    return (pad + kw + " " + xarIndentCont(cstr, pad) + " {\n");
  }
}

/**
 * Emit sequential return-mode `if` blocks for JS/TS `match` clauses so `:when` guards use bound
 * local `const` declarations instead of giant inline arrow-function IIFEs.
 */
function xarRenderJsRetMatchClauses(scrut, clauses, lvl, env, stbl, lang, isAdt, acc) {
  if ((clauses === null)) {
    return bytesConcat(reverse(cons((xarLangIndent(lang, lvl) + "return null;\n"), acc)));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarRenderIfMatchOrGuarded(scrut, alts, guard, body, rem, "ret", lvl, env, stbl, lang, true, isAdt, null, acc);
        } else {
          return xarRenderJsRetMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), lvl, env, stbl, lang, isAdt, acc);
        }
      } else {
        const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
        const condBase = xarIfPatCond(pat, scrut, env, stbl, lang, isWild);
        const baseTrue = al_equal(condBase, "true");
        const isElse = ((!al_truthy(hasG)) ? baseTrue : null);
        const pad = xarLangIndent(lang, lvl);
        const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
        const bnds = (al_truthy(isWild) ? null : reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, null)));
        if (al_truthy(isElse)) {
          const [env2, bs0] = xarEmitPatBinds(bnds, lvl, env, lang, null);
          const b0 = xarRenderStmts(body, "ret", lvl, env2, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
        } else if ((al_truthy(baseTrue) && al_truthy(hasG))) {
          if ((bnds === null)) {
            const gstr = xarRenderCond(guard, env, stbl, lang);
            const hdr = xarFmtIfHdr(pad, "if", gstr, lang);
            const bstr = xarRenderStmts(body, "ret", al_wrap((lvl + 1n)), env, stbl, lang, null);
            const blk = (hdr + bstr + pad + "}\n");
            return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, cons(blk, acc));
          } else {
            const [env2, bndS] = xarEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, lang, null);
            const gstr = xarRenderCond(guard, env2, stbl, lang);
            const ghdr = xarFmtIfHdr(pad1, "if", gstr, lang);
            const bstr = xarRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, lang, null);
            const blk = (pad + "{\n" + bndS + ghdr + bstr + pad1 + "}\n" + pad + "}\n");
            return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, cons(blk, acc));
          }
        } else {
          const [env2, bndS] = xarEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, lang, null);
          const hdr = xarFmtIfHdr(pad, "if", condBase, lang);
          const inner = (
            al_truthy(hasG)
              ? (() => {
                const gstr = xarRenderCond(guard, env2, stbl, lang);
                const ghdr = xarFmtIfHdr(pad1, "if", gstr, lang);
                const bstr = xarRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, lang, null);
                return (bndS + ghdr + bstr + pad1 + "}\n");
              })()
              : (bndS + xarRenderStmts(body, "ret", al_wrap((lvl + 1n)), env2, stbl, lang, null))
          );
          const blk = (hdr + inner + pad + "}\n");
          return xarRenderJsRetMatchClauses(scrut, rem, lvl, env, stbl, lang, isAdt, cons(blk, acc));
        }
      }
    }
  }
}

/**
 * Lower a `match` into an `if`/`elif`/`else` (or `if`/`else if`/`else`) statement chain across Python
 * fallback, JS/TS, and Rust fallback.
 */
function xarRenderIfMatchClauses(scrut, clauses, mode, lvl, env, stbl, lang, first, isAdt, acc) {
  if ((al_truthy(first) &&
    (acc === null) &&
    al_truthy(xarStrEq2(lang, "js", "ts")) &&
    al_equal(mode, "ret"))) {
    return xarRenderJsRetMatchClauses(scrut, clauses, lvl, env, stbl, lang, isAdt, null);
  } else if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarLangIndent(lang, lvl);
      const retNil = (al_equal(lang, "py") ? (
        al_truthy(first)
          ? xarEmitRetStr("None", mode, lvl, lang)
          : (pad + "else:\n" + xarEmitRetStr("None", mode, al_wrap((lvl + 1n)), lang))
      ) : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (
        al_truthy(first)
          ? (pad + "return null;\n")
          : (pad + "} else {\n" + xarLangIndent(lang, al_wrap((lvl + 1n))) + "return null;\n" + pad + "}\n")
      ) : (
        al_truthy(first)
          ? (pad + "None\n")
          : (pad + "} else {\n" + xarLangIndent(lang, al_wrap((lvl + 1n))) + "None\n" + pad + "}\n")
      )));
      return bytesConcat(reverse(cons(retNil, acc)));
    } else {
      const cls = (
        ((!al_truthy(first)) && (!(al_equal(lang, "py"))))
          ? cons((xarLangIndent(lang, lvl) + "}\n"), acc)
          : acc
      );
      return bytesConcat(reverse(cls));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, first, isAdt, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      if (al_truthy(xarPatHasOrBindsInP(pat, env, stbl))) {
        const alts = xarPatExpandOrsIn(pat, env, stbl);
        if (al_truthy(hasG)) {
          return xarRenderIfMatchOrGuarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, lang, first, isAdt, null, acc);
        } else {
          return xarRenderIfMatchClauses(scrut, xarOrPlainClauses(alts, body, rem), mode, lvl, env, stbl, lang, first, isAdt, acc);
        }
      } else {
        const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
        const condBase = xarIfPatCond(pat, scrut, env, stbl, lang, isWild);
        const baseTrue = xarStrEq2(condBase, "True", "true");
        const isElse = ((!al_truthy(hasG)) ? baseTrue : null);
        const pad = xarLangIndent(lang, lvl);
        const bnds = (al_truthy(isWild) ? null : reverse(xarPatCollectBindsIn(pat, scrut, env, stbl, lang, null)));
        const [env2, bndS] = xarEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, lang, null);
        const gstr = (al_truthy(hasG) ? xarRenderGuardWithBinds(guard, bnds, env2, stbl, lang) : null);
        const condS = ((!al_truthy(hasG)) ? condBase : (al_truthy(baseTrue) ? gstr : (al_equal(lang, "py") ? xarFmtBinChain([condBase, gstr], "and", "    ", 96n) : xarFmtBinChain([condBase, gstr], "&&", xarLangUnit(lang), 96n))));
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, lang, null);
        if (al_equal(lang, "py")) {
          const hdr = ((al_truthy(first) && al_truthy(isElse)) ? null : (al_truthy(first) ? xarFmtIfHdr(pad, "if", condS, "py") : (al_truthy(isElse) ? (pad + "else:\n") : xarFmtIfHdr(pad, "elif", condS, "py"))));
          if ((hdr === null)) {
            const b0 = xarRenderStmts(body, mode, lvl, env2, stbl, lang, null);
            const [_e, bs0] = xarEmitPatBinds(bnds, lvl, env, lang, null);
            return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
          } else if (al_truthy(isElse)) {
            return bytesConcat(reverse(cons(bstr, cons(bndS, cons(hdr, acc)))));
          } else {
            return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, null, isAdt, cons(bstr, cons(bndS, cons(hdr, acc))));
          }
        } else if ((al_truthy(first) && al_truthy(isElse))) {
          const [_e, bs0] = xarEmitPatBinds(bnds, lvl, env, lang, null);
          const b0 = xarRenderStmts(body, mode, lvl, env2, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
        } else {
          const hdr = (al_truthy(first) ? xarFmtIfHdr(pad, "if", condS, lang) : (al_truthy(isElse) ? (pad + "} else {\n") : xarFmtIfHdr(pad, "} else if", condS, lang)));
          if (al_truthy(isElse)) {
            const endb = (pad + "}\n");
            return bytesConcat(reverse(cons(endb, cons(bstr, cons(bndS, cons(hdr, acc))))));
          } else {
            return xarRenderIfMatchClauses(scrut, rem, mode, lvl, env, stbl, lang, null, isAdt, cons(bstr, cons(bndS, cons(hdr, acc))));
          }
        }
      }
    }
  }
}

/**
 * Rust native `match` pattern check & compiler
 * Check whether a pattern can be lowered to a native Rust `match` arm (literals, wildcards, `or`,
 * structs/ADT variants).
 */
function xarRustPatOkInP(pat, env, stbl, isLast) {
  if (((pat === null) ||
    al_eq(pat, true) ||
    numberp(pat) ||
    al_truthy(xarFiniteF64P(pat)) ||
    stringp(pat))) {
    return true;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    return (
      al_equal(nm, "_")
        ? true
        : (
          al_equal(nm, "nil")
            ? true
            : (al_equal(nm, "t") ? true : al_or(xarAdtZeroFieldInP(pat, env, stbl), () => isLast))
        )
    );
  } else if ((!pairp(pat))) {
    return null;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return null;
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return (
        al_truthy(xarOrSameVarsInP(args, env, stbl))
          ? xarRustPatsOkInP(args, env, stbl, isLast)
          : null
      );
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return (
        (xarProperListLen(args) === xarProperListLen(xarStblGetFieldsIn(hn, env, stbl)))
          ? xarRustPatsOkInP(args, env, stbl, true)
          : null
      );
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verify that every sub-pattern in a list is eligible for native Rust `match` compilation. */
function xarRustPatsOkInP(ps, env, stbl, isLast) {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xarRustPatOkInP(head(ps), env, stbl, isLast))) {
    return xarRustPatsOkInP(tail(ps), env, stbl, isLast);
  } else {
    return null;
  }
}

/**
 * Determine whether all clauses of a `match` can use native Rust `match` syntax rather than an
 * `if`/`else if` fallback.
 */
function xarRustMatchAllOkInP(clauses, env, stbl) {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const [pat, hasG, _g, _b] = xarSplitMatchClause(cl);
      if (al_truthy(xarRustPatOkInP(pat, env, stbl, ((rem === null) ? true : hasG)))) {
        return xarRustMatchAllOkInP(rem, env, stbl);
      } else {
        return null;
      }
    }
  }
}

/**
 * Compile a pattern into native Rust `match` pattern syntax, qualifying ADT variants with
 * `Enum::Variant`.
 */
function xarRustCompilePatIn(pat, env, stbl, shared) {
  if ((pat === null)) {
    return ["None", env];
  } else if (al_eq(pat, true)) {
    return ["true", env];
  } else if ((numberp(pat) || f64p(pat))) {
    return [xarNumLit(pat, "rust"), env];
  } else if (stringp(pat)) {
    return [xarEscapeStr(pat), env];
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "_")) {
      return ["_", env];
    } else if (al_equal(nm, "nil")) {
      return ["None", env];
    } else if (al_equal(nm, "t")) {
      return ["true", env];
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      const [ak, _bk, _m, tmod] = xarResolveAdtVar(nm, env, stbl);
      const kw = xarStblKw(stbl, "rust");
      const sname = xarLookupPascalIn(nm, env, stbl, kw, "rust");
      const enumRaw = stbl.get(ak);
      const enumKey = ((tmod === null) ? enumRaw : (tmod + "/" + enumRaw));
      return [(xarLookupPascalIn(enumKey, env, stbl, kw, "rust") + "::" + sname), env];
    } else if (((!(shared === null)) && shared.has(nm))) {
      return [shared.get(nm), env];
    } else {
      const [vn, env2] = xarEnvAlloc(pat, env, "rust", true);
      return [vn, env2];
    }
  } else if ((pairp(pat) && symbolp(head(pat)))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      if ((args === null)) {
        return ["_", env];
      } else {
        const [p0, env1] = xarRustCompilePatIn(head(args), env, stbl, shared);
        const v0 = xarPatBindVarsIn(head(args), env, stbl, new Map());
        const orSh = xarSharedAddVars(mapKeys(v0), xarEnvRmap(env1), ((shared === null) ? new Map() : shared));
        const [ps, env2] = xarRustCompilePatListIn(tail(args), env1, stbl, orSh, [p0]);
        return [stringJoin(ps, " | "), env2];
      }
    } else {
      const [ak, _bk, _m, tmod] = xarResolveAdtVar(hn, env, stbl);
      const kw = xarStblKw(stbl, "rust");
      const sname = xarLookupPascalIn(hn, env, stbl, kw, "rust");
      const ctor = (
        (!(ak === null))
          ? (() => {
            const enumRaw = stbl.get(ak);
            const enumKey = ((tmod === null) ? enumRaw : (tmod + "/" + enumRaw));
            return (xarLookupPascalIn(enumKey, env, stbl, kw, "rust") + "::" + sname);
          })()
          : sname
      );
      const [ps, env2] = xarRustCompilePatListIn(args, env, stbl, shared, null);
      if (((!(ak === null)) && (ps === null))) {
        return [ctor, env2];
      } else {
        return [(ctor + "(" + stringJoin(ps, ", ") + ")"), env2];
      }
    }
  } else {
    return ["_", env];
  }
}

/** Compile a list of sub-patterns for Rust `match`, threading lexical variable allocations. */
function xarRustCompilePatListIn(pats, env, stbl, shared, acc) {
  if ((pats === null)) {
    return [reverse(acc), env];
  } else {
    const [ps, env2] = xarRustCompilePatIn(head(pats), env, stbl, shared);
    return xarRustCompilePatListIn(tail(pats), env2, stbl, shared, cons(ps, acc));
  }
}

function xarRustCompilePat(pat, env, stbl) {
  return xarRustCompilePatIn(pat, env, stbl, null);
}

/**
 * Emit Rust `match` arms with optional `if` guards and an exhaustive `_ => ...` fallback when the
 * last arm is guarded.
 */
function xarRenderRustMatchClauses(clauses, mode, lvl, env, stbl, isAdt, lastGuarded, acc) {
  if ((clauses === null)) {
    const acc2 = (
      al_truthy(lastGuarded)
        ? cons((xarIndent(lvl) + "_ => " + (al_equal(mode, "void") ? "{}\n" : "None\n")), acc)
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderRustMatchClauses(rem, mode, lvl, env, stbl, isAdt, lastGuarded, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
      const [pstr, env2] = (al_truthy(isWild) ? ["_", env] : xarRustCompilePat(pat, env, stbl));
      const pad = xarIndent(lvl);
      const gpart = (al_truthy(hasG) ? (" if " + xarRenderCond(guard, env2, stbl, "rust")) : "");
      const hdr = (pad + pstr + gpart + " => {\n");
      const b1 = ((rawBody === null) ? [null] : rawBody);
      const bstr = xarRenderStmts(b1, mode, al_wrap((lvl + 1n)), env2, stbl, "rust", null);
      const endb = (pad + "}\n");
      return xarRenderRustMatchClauses(rem, mode, lvl, env, stbl, isAdt, hasG, cons(endb, cons(bstr, cons(hdr, acc))));
    }
  }
}

/**
 * Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
 * return expression.
 */
function xarEmitRetStr(s, mode, lvl, lang) {
  const pad = xarLangIndent(lang, lvl);
  const s2 = xarIndentCont(s, pad);
  if (al_equal(mode, "void")) {
    if (al_equal(lang, "py")) {
      return (pad + s2 + "\n");
    } else {
      return (pad + s2 + ";\n");
    }
  } else if (al_equal(mode, "result")) {
    if (al_equal(lang, "py")) {
      return (pad + "result = " + s2 + "\n");
    } else {
      return (pad + "let result = " + s2 + ";\n");
    }
  } else if (al_equal(lang, "py")) {
    return (pad + "return " + s2 + "\n");
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (pad + "return " + s2 + ";\n");
  } else {
    return (pad + s2 + "\n");
  }
}

/**
 * Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
 * string in brace languages).
 */
function xarEmitPass(mode, lvl, lang) {
  const pad = xarLangIndent(lang, lvl);
  if ((!(al_equal(mode, "void")))) {
    return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang);
  } else if (al_equal(lang, "py")) {
    return (pad + "pass\n");
  } else {
    return "";
  }
}

/**
 * Unwrap an Alien function type `(fn (P...) R)` (ignoring `!` or `(struct ...)` wrappers) into
 * `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
 */
function xarUnwrapFnType(ty) {
  if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    if ((al_equal(hn, "struct") && pairp(args) && (tail(args) === null))) {
      return xarUnwrapFnType(head(args));
    } else if ((al_truthy(xarStrEq2(hn, "fn", "function")) &&
      pairp(args) &&
      al_truthy(xarProperListP(head(args))) &&
      pairp(tail(args)) &&
      (tail(tail(args)) === null))) {
      return [true, head(args), head(tail(args))];
    } else {
      return [null, null, null];
    }
  } else {
    return [null, null, null];
  }
}

/** Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`). */
function xarFmtRustClosureParams(ps, ptys, acc) {
  if ((ps === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarFmtRustClosureParams(tail(ps), tail(ptys), cons((head(ps) + ": " + head(ptys)), acc));
  }
}

/**
 * Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
 * and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
 */
function xarRenderRustTypedLambda(params, body, fnPtys, fnRty, env, stbl) {
  const [ps, hasRest, env2] = xarBindParams(params, env, stbl, "rust");
  const kw = xarEnvKw(env);
  const stblDyn = xarStblRustDyn(stbl, "rust");
  const rptys = xarRenderTypeListIn(fnPtys, "rust", kw, env, stblDyn, null);
  if (((!al_truthy(hasRest)) && (xarProperListLen(ps) === xarProperListLen(rptys)))) {
    const [rIsFn, _rp, _rr] = xarUnwrapFnType(fnRty);
    const pstr = xarFmtRustClosureParams(ps, rptys, null);
    const rstr = (al_truthy(rIsFn) ? "" : (" -> " + xarRenderTypeIn(fnRty, "rust", kw, env, stblDyn)));
    const b1 = ((body === null) ? [null] : body);
    const bstr = xarRenderStmts(b1, "ret", 1n, env2, stbl, "rust", null);
    return ("(|" + pstr + "|" + rstr + " {\n" + bstr + "})");
  } else {
    return xarRenderLambdaExpr(params, body, env, stbl, "rust");
  }
}

/**
 * Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
 * direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided.
 */
function xarRenderLetRhs(rhs, hasTy, ty, env, stbl, lang) {
  if ((al_truthy(hasTy) &&
    al_equal(lang, "rust") &&
    pairp(rhs) &&
    symbolp(head(rhs)) &&
    al_equal(String(head(rhs)), "lambda") &&
    pairp(tail(rhs)))) {
    const [isFn, ptys, rty] = xarUnwrapFnType(ty);
    if (al_truthy(isFn)) {
      return xarRenderRustTypedLambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl);
    } else {
      return xarRenderExpr(rhs, env, stbl, lang);
    }
  } else {
    return xarRenderExpr(rhs, env, stbl, lang);
  }
}

/**
 * Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
 * types that `rustc` rejects with E0562 while preserving concrete and container types.
 */
function xarRenderLetType(ty, lang, kw, env, stbl) {
  const ts = xarRenderTypeIn(ty, lang, kw, env, stbl);
  if ((al_equal(lang, "rust") && (al_len(ts) >= 5n) && al_equal(al_sub(ts, 0n, 5n), "impl "))) {
    return null;
  } else {
    return ts;
  }
}

/** Flatten `let` bindings into statements (parallel evaluation on outer-env!) */
function xarLetPrepLoop(bnds, outerEnv, env, stbl, lang, dedup, accBnds) {
  if ((bnds === null)) {
    return [reverse(accBnds), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const rstr = xarRenderLetRhs(rhs, hasTy, ty, outerEnv, stbl, lang);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, dedup);
    const tyS = (al_truthy(hasTy) ? xarRenderLetType(ty, lang, xarEnvKw(env), outerEnv, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    return xarLetPrepLoop(tail(bnds), outerEnv, env2, stbl, lang, dedup, cons([nm, rstr, tyS, isU], accBnds));
  }
}

/**
 * Format a single local binding line with optional gradual type annotation and `!unique` trailing
 * comment.
 */
function xarEmitLetLine(nm, rstr, tyS, isU, pad, lang) {
  const r2 = xarIndentCont(rstr, pad);
  const tann = ((tyS === null) ? "" : (": " + tyS));
  const ucmt = (al_truthy(isU) ? (al_equal(lang, "py") ? "  # !unique" : " // !unique") : "");
  if (al_equal(lang, "py")) {
    return (pad + nm + tann + " = " + r2 + ucmt + "\n");
  } else if (al_equal(lang, "js")) {
    return (pad + "const " + nm + " = " + r2 + ";" + ucmt + "\n");
  } else if (al_equal(lang, "ts")) {
    return (pad + "const " + nm + tann + " = " + r2 + ";" + ucmt + "\n");
  } else {
    return (pad + "let " + nm + tann + " = " + r2 + ";" + ucmt + "\n");
  }
}

/**
 * Render a prepared list of parallel `let` bindings into indented target-language declaration
 * statements.
 */
function xarEmitLetBnds(pbnds, lvl, lang, acc) {
  if ((pbnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = head(pbnds);
    const nm = al_at(b, 0n);
    const rstr = al_at(b, 1n);
    const tyS = al_at(b, 2n);
    const isU = al_vec_get_or(b, 3n, null);
    const pad = xarLangIndent(lang, lvl);
    const line = xarEmitLetLine(nm, rstr, tyS, isU, pad, lang);
    return xarEmitLetBnds(tail(pbnds), lvl, lang, cons(line, acc));
  }
}

/** Flatten `let*` bindings sequentially (tail-recursive!) */
function xarLetstarEmitLoop(bnds, lvl, env, stbl, lang, acc) {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const rstr = xarRenderLetRhs(rhs, hasTy, ty, env, stbl, lang);
    const tyS = (al_truthy(hasTy) ? xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    const pad = xarLangIndent(lang, lvl);
    const line = xarEmitLetLine(nm, rstr, tyS, isU, pad, lang);
    return xarLetstarEmitLoop(tail(bnds), lvl, env2, stbl, lang, cons(line, acc));
  }
}

/** Allocate fresh lexical binder names for each target variable of an `mv-let`/`bind` destructuring. */
function xarMvletBindLoop(vars, env, lang, acc) {
  if ((vars === null)) {
    return [reverse(acc), env];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    return xarMvletBindLoop(tail(vars), env2, lang, cons(nm, acc));
  }
}

/**
 * Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
 * destructuring, or Rust tuple destructuring.
 */
function xarEmitMvlet(vars, prod, lvl, env, stbl, lang) {
  const pstr = xarRenderExpr(prod, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    return [env, xarEmitRetStr(pstr, "void", lvl, lang)];
  } else {
    const [nms, env2] = xarMvletBindLoop(vars, env, lang, null);
    const line = (al_equal(lang, "py") ? (
      (tail(nms) === null)
        ? (pad + head(nms) + " = " + pstr + "\n")
        : (pad + stringJoin(nms, ", ") + " = " + pstr + "\n")
    ) : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "const [" + stringJoin(nms, ", ") + "] = " + pstr + ";\n") : (pad + "let (" + stringJoin(nms, ", ") + ") = " + pstr + ";\n")));
    return [env2, line];
  }
}

/**
 * If / Cond statement renderer (with elif / else if flattening!)
 * Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
 * if`/`else`) chains.
 */
function xarRenderIfChain(tst, thn, els, mode, lvl, env, stbl, lang, isFirst, acc) {
  const pad = xarLangIndent(lang, lvl);
  const cstr = xarRenderCond(tst, env, stbl, lang);
  const hdr = xarFmtIfHdr(pad, (al_truthy(isFirst) ? "if" : (al_equal(lang, "py") ? "elif" : "} else if")), cstr, lang);
  const thnS = xarRenderStmts([thn], mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
  const acc1 = cons(thnS, cons(hdr, acc));
  if ((pairp(els) &&
    symbolp(head(els)) &&
    al_eq(head(els), sym("if")) &&
    (xarProperListLen(tail(els)) >= 2n))) {
    const ea = tail(els);
    const et = head(ea);
    const eth = head(tail(ea));
    const eel = (pairp(tail(tail(ea))) ? head(tail(tail(ea))) : null);
    return xarRenderIfChain(et, eth, eel, mode, lvl, env, stbl, lang, null, acc1);
  } else if (((els === null) && al_equal(mode, "void"))) {
    if (al_equal(lang, "py")) {
      return bytesConcat(reverse(acc1));
    } else {
      return bytesConcat(reverse(cons((pad + "}\n"), acc1)));
    }
  } else {
    const ehdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
    const elsS = xarRenderStmts([els], mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
    const acc2 = cons(elsS, cons(ehdr, acc1));
    if (al_equal(lang, "py")) {
      return bytesConcat(reverse(acc2));
    } else {
      return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
    }
  }
}

/**
 * Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
 * the final `else` branch.
 */
function xarRenderCondChain(clauses, mode, lvl, env, stbl, lang, isFirst, acc) {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarLangIndent(lang, lvl);
      const retS = xarEmitRetStr(xarLitNil(lang), mode, al_wrap((lvl + 1n)), lang);
      const tail_2 = (al_equal(lang, "py") ? (
        al_truthy(isFirst)
          ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
          : (pad + "else:\n" + retS)
      ) : (
        al_truthy(isFirst)
          ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
          : (pad + "} else {\n" + retS + pad + "}\n")
      ));
      return bytesConcat(reverse(cons(tail_2, acc)));
    } else if ((al_truthy(isFirst) || al_equal(lang, "py"))) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarLangIndent(lang, lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, isFirst, acc);
    } else {
      const tst = head(cl);
      const body = ((tail(cl) === null) ? [tst] : tail(cl));
      const isElse = (
        al_eq(tst, true) ||
        (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
      );
      const pad = xarLangIndent(lang, lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(isFirst)) {
          const b0 = xarRenderStmts(body, mode, lvl, env, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, acc)));
        } else {
          const hdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
          const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          const acc2 = cons(bstr, cons(hdr, acc));
          if (al_equal(lang, "py")) {
            return bytesConcat(reverse(acc2));
          } else {
            return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
          }
        }
      } else {
        const cstr = xarRenderCond(tst, env, stbl, lang);
        const hdr = xarFmtIfHdr(pad, (al_truthy(isFirst) ? "if" : (al_equal(lang, "py") ? "elif" : "} else if")), cstr, lang);
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, null, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/**
 * `case` statement helpers
 * Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
 * expressible in Python/Rust native `match`.
 */
function xarPyLitKeyP(k) {
  return (
    (k === null)
      ? true
      : (al_eq(k, true) ? true : (numberp(k) ? true : al_or(xarFiniteF64P(k), () => stringp(k))))
  );
}

/** Check whether every key in a multi-key `case` clause is a native-matchable literal. */
function xarPyLitKeysP(ks) {
  if ((ks === null)) {
    return true;
  } else if ((pairp(ks) && al_truthy(xarPyLitKeyP(head(ks))))) {
    return xarPyLitKeysP(tail(ks));
  } else {
    return null;
  }
}

/**
 * Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
 * lists, default only in last position).
 */
function xarPyCaseMatchOkP(clauses) {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const kpat = head(cl);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return al_bool((tail(clauses) === null));
      } else if ((kpat === null)) {
        return null;
      } else if (pairp(kpat)) {
        return (
          (!(kpat === null))
            ? (al_truthy(xarPyLitKeysP(kpat)) ? xarPyCaseMatchOkP(tail(clauses)) : null)
            : null
        );
      } else {
        return (al_truthy(xarPyLitKeyP(kpat)) ? xarPyCaseMatchOkP(tail(clauses)) : null);
      }
    }
  }
}

/** Render a single literal `case` key into a Python `match` pattern token. */
function xarPyLitPatStr(k) {
  if ((k === null)) {
    return "None";
  } else if (al_eq(k, true)) {
    return "True";
  } else if ((numberp(k) || f64p(k))) {
    return xarNumLit(k, "py");
  } else if (stringp(k)) {
    return xarEscapeStr(k);
  } else {
    return "_";
  }
}

/** Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern. */
function xarPyLitPatList(ks, acc) {
  if ((ks === null)) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarPyLitPatList(tail(ks), cons(xarPyLitPatStr(head(ks)), acc));
  }
}

/**
 * Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
 * default in value modes.
 */
function xarRenderPyCaseMatch(clauses, mode, lvl, env, stbl, hasElse, acc) {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasElse)) && (!(al_equal(mode, "void"))))
        ? cons((xarIndent(lvl) + "case _:\n" + xarEmitRetStr("None", mode, al_wrap((lvl + 1n)), "py")), acc)
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pstr = (al_truthy(isElse) ? "_" : xarPyLitPatList(xarCaseKeys(kpat), null));
      const hdr = (xarIndent(lvl) + "case " + pstr + ":\n");
      const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, "py", null);
      return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, (al_truthy(hasElse) ? hasElse : isElse), cons(bstr, cons(hdr, acc)));
    }
  }
}

/**
 * Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
 * a non-final default clause.
 */
function xarRenderCaseIf(kvar, clauses, mode, lvl, env, stbl, lang, first, acc) {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarLangIndent(lang, lvl);
      if (al_equal(lang, "py")) {
        const tail_2 = (
          al_truthy(first)
            ? xarEmitRetStr("None", mode, lvl, lang)
            : (pad + "else:\n" + xarEmitRetStr("None", mode, al_wrap((lvl + 1n)), lang))
        );
        return bytesConcat(reverse(cons(tail_2, acc)));
      } else {
        const tail_2 = (
          al_truthy(first)
            ? xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
            : (pad + "} else {\n" + xarEmitRetStr(xarLitNil(lang), mode, al_wrap((lvl + 1n)), lang) + pad + "}\n")
        );
        return bytesConcat(reverse(cons(tail_2, acc)));
      }
    } else if ((al_truthy(first) || al_equal(lang, "py"))) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarLangIndent(lang, lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, first, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarLangIndent(lang, lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(first)) {
          const b0 = xarRenderStmts(body, mode, lvl, env, stbl, lang, null);
          return bytesConcat(reverse(cons(b0, acc)));
        } else {
          const hdr = (al_equal(lang, "py") ? (pad + "else:\n") : (pad + "} else {\n"));
          const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          const acc2 = cons(bstr, cons(hdr, acc));
          if (al_equal(lang, "py")) {
            return bytesConcat(reverse(acc2));
          } else {
            return bytesConcat(reverse(cons((pad + "}\n"), acc2)));
          }
        }
      } else {
        const keys = xarCaseKeys(kpat);
        const eqOp = (al_truthy(xarStrEq2(lang, "js", "ts")) ? " === " : " == ");
        const orOp = (al_equal(lang, "py") ? " or " : " || ");
        const condS = ((keys === null) ? xarLitFalse(lang) : xarCaseIfCond(kvar, keys, eqOp, orOp, lang, null));
        const hdr = (al_equal(lang, "py") ? (pad + (al_truthy(first) ? "if " : "elif ") + condS + ":\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + (al_truthy(first) ? "if (" : "} else if (") + condS + ") {\n") : (pad + (al_truthy(first) ? "if " : "} else if ") + condS + " {\n")));
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, null, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/** Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause. */
function xarCaseIfCond(kvar, keys, eqOp, orOp, lang, acc) {
  if ((keys === null)) {
    return stringJoin(reverse(acc), orOp);
  } else {
    const chk = (
      al_equal(lang, "py")
        ? ("al_equal(" + kvar + ", " + xarRenderQuote(head(keys), lang) + ")")
        : (kvar + eqOp + xarRenderQuote(head(keys), lang))
    );
    return xarCaseIfCond(kvar, tail(keys), eqOp, orOp, lang, cons(chk, acc));
  }
}

/** Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch. */
function xarJsSwitchLabels(keys, pad, lang, acc) {
  if ((keys === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarJsSwitchLabels(tail(keys), pad, lang, cons((pad + "case " + xarRenderQuote(head(keys), lang) + ":\n"), acc));
  }
}

/**
 * Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
 * match Alien's ordered dispatch.
 */
function xarRenderJsSwitch(clauses, mode, lvl, env, stbl, lang, hasDef, acc) {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasDef)) && al_equal(mode, "ret"))
        ? cons(
          (xarLangIndent(lang, lvl) + "default: {\n" + xarLangIndent(lang, al_wrap((lvl + 1n))) + "return null;\n" + xarLangIndent(lang, lvl) + "}\n"),
          acc
        )
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarLangIndent(lang, lvl);
      const keys = (al_truthy(isElse) ? null : xarCaseKeys(kpat));
      if (((!al_truthy(isElse)) && (keys === null))) {
        return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc);
      } else if ((al_truthy(isElse) && al_truthy(hasDef))) {
        return xarRenderJsSwitch(null, mode, lvl, env, stbl, lang, hasDef, acc);
      } else {
        const lbls = (al_truthy(isElse) ? (pad + "default:\n") : xarJsSwitchLabels(keys, pad, lang, null));
        const open = (pad + "{\n");
        const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        const brk = (
          (al_equal(mode, "void") && (!al_truthy(isElse)))
            ? (xarLangIndent(lang, al_wrap((lvl + 1n))) + "break;\n")
            : ""
        );
        const cls = (pad + "}\n");
        return xarRenderJsSwitch((al_truthy(isElse) ? null : rem), mode, lvl, env, stbl, lang, (al_truthy(hasDef) ? hasDef : isElse), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))));
      }
    }
  }
}

/**
 * Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
 * so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
 */
function xarPyCaseNoNumKeyP(k) {
  return (al_bool((k === null)) || (al_eq(k, true) || stringp(k)));
}

function xarPyCaseNoNumKeysP(ks) {
  if ((ks === null)) {
    return true;
  } else if ((pairp(ks) && al_truthy(xarPyCaseNoNumKeyP(head(ks))))) {
    return xarPyCaseNoNumKeysP(tail(ks));
  } else {
    return null;
  }
}

function xarPyCaseMatchSafeP(clauses) {
  if ((clauses === null)) {
    return true;
  } else {
    const cl = head(clauses);
    if ((!pairp(cl))) {
      return null;
    } else {
      const kpat = head(cl);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        return al_bool((tail(clauses) === null));
      } else if ((kpat === null)) {
        return null;
      } else if (pairp(kpat)) {
        return (al_truthy(xarPyCaseNoNumKeysP(kpat)) ? xarPyCaseMatchSafeP(tail(clauses)) : null);
      } else {
        return (al_truthy(xarPyCaseNoNumKeyP(kpat)) ? xarPyCaseMatchSafeP(tail(clauses)) : null);
      }
    }
  }
}

/**
 * Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
 * `if`/`elif` fallback.
 */
function xarRenderCaseStmt(key, clauses, mode, lvl, env, stbl, lang) {
  const kstr = xarRenderExpr(key, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyCaseMatchSafeP(clauses))) {
      return (pad + "match " + kstr + ":\n" + xarRenderPyCaseMatch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, null, null));
    } else {
      const [kv, env2] = xarEnvAlloc(sym("__xar_case_k"), env, "py", true);
      return (pad + kv + " = " + kstr + "\n" + xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "py", true, null));
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return (pad + "switch (" + kstr + ") {\n" + xarRenderJsSwitch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, lang, null, null) + pad + "}\n");
  } else {
    if (al_truthy(xarPyCaseMatchOkP(clauses))) {
      return (pad + "match " + kstr + " {\n" + xarRenderRustCaseMatch(clauses, mode, al_wrap((lvl + 1n)), env, stbl, null, null) + pad + "}\n");
    } else {
      const [kv, env2] = xarEnvAlloc(sym("__xar_case_k"), env, "rust", true);
      return (pad + "let " + kv + " = " + kstr + ";\n" + xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "rust", true, null));
    }
  }
}

/** Render a single literal `case` key into a Rust `match` pattern token. */
function xarRustLitPatStr(k) {
  if ((k === null)) {
    return "None";
  } else if (al_eq(k, true)) {
    return "true";
  } else if ((numberp(k) || f64p(k))) {
    return xarNumLit(k, "rust");
  } else if (stringp(k)) {
    return xarEscapeStr(k);
  } else {
    return "_";
  }
}

/** Join multiple literal `case` keys into a Rust `k1 | k2` pattern. */
function xarRustLitPatList(ks, acc) {
  if ((ks === null)) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarRustLitPatList(tail(ks), cons(xarRustLitPatStr(head(ks)), acc));
  }
}

/**
 * Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
 * default clause exists.
 */
function xarRenderRustCaseMatch(clauses, mode, lvl, env, stbl, hasElse, acc) {
  if ((clauses === null)) {
    const acc2 = (
      (!al_truthy(hasElse))
        ? cons((xarIndent(lvl) + "_ => " + (al_equal(mode, "ret") ? "None,\n" : "{},\n")), acc)
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pstr = (al_truthy(isElse) ? "_" : xarRustLitPatList(xarCaseKeys(kpat), null));
      const pad = xarIndent(lvl);
      const hdr = (pad + pstr + " => {\n");
      const bstr = xarRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, "rust", null);
      const cls = (pad + "}\n");
      return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, (al_truthy(hasElse) ? hasElse : isElse), cons(cls, cons(bstr, cons(hdr, acc))));
    }
  }
}

/**
 * Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
 * `if`-chain per target.
 */
function xarRenderMatchClausesOnVar(mv, clauses, mode, lvl, env2, stbl, lang, isAdt) {
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyMatchAllOkInP(clauses, env2, stbl))) {
      return (xarLangIndent(lang, lvl) + "match " + mv + ":\n" + xarRenderPyMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env2, stbl, isAdt, null));
    } else {
      return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, null);
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, null);
  } else if (al_truthy(xarRustMatchAllOkInP(clauses, env2, stbl))) {
    return (xarLangIndent(lang, lvl) + "match " + mv + " {\n" + xarRenderRustMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env2, stbl, isAdt, null, null) + xarLangIndent(lang, lvl) + "}\n");
  } else {
    return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, null);
  }
}

/**
 * Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
 * JS/TS/fallback `if`-chain.
 */
function xarRenderMatchStmt(scrut, clauses, mode, lvl, env, stbl, lang) {
  const sstr = xarRenderExpr(scrut, env, stbl, lang);
  const pad = xarLangIndent(lang, lvl);
  const isAdt = xarMatchAdtInP(clauses, env, stbl);
  if (al_equal(lang, "py")) {
    if (al_truthy(xarPyMatchAllOkInP(clauses, env, stbl))) {
      return (pad + "match " + sstr + ":\n" + xarRenderPyMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env, stbl, isAdt, null));
    } else {
      const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "py", true);
      return (pad + mv + " = " + sstr + "\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, null));
    }
  } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, lang, true);
    return (pad + "const " + mv + " = " + sstr + ";\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, null));
  } else if (al_truthy(xarRustMatchAllOkInP(clauses, env, stbl))) {
    return (pad + "match " + sstr + " {\n" + xarRenderRustMatchClauses(clauses, mode, al_wrap((lvl + 1n)), env, stbl, isAdt, null, null) + pad + "}\n");
  } else {
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env, "rust", true);
    return (pad + "let " + mv + " = " + sstr + ";\n" + xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, null));
  }
}

/**
 * Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
 * `:after` timeout handling.
 */
function xarRenderRecvMatchStmt(clauses, mode, lvl, env, stbl, lang) {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(clauses, null);
  const pad = xarLangIndent(lang, lvl);
  const isAdt = xarMatchAdtInP(pcls, env, stbl);
  if ((!al_truthy(hasAfter))) {
    const [mv, env2] = xarEnvAlloc(sym("__xar_msg"), env, lang, true);
    if (al_equal(lang, "py")) {
      return (pad + mv + " = recv()  # recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt)
      ));
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (pad + "const " + mv + " = recv(); // recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt)
      ));
    } else {
      return (pad + "let " + mv + " = recv(); // recv-match\n" + (
        (pcls === null)
          ? xarEmitPass(mode, lvl, lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt)
      ));
    }
  } else {
    const [msgv, env1] = xarEnvAlloc(sym("__xar_msg"), env, lang, true);
    const [mv, env2] = xarEnvAlloc(sym("__xar_m"), env1, lang, true);
    const tstr = xarRenderExpr(toE, env, stbl, lang);
    const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
    const astr = xarRenderStmts(abody, mode, al_wrap((lvl + 1n)), env1, stbl, lang, null);
    const mstr = (
      (pcls === null)
        ? xarEmitPass(mode, al_wrap((lvl + 1n)), lang)
        : xarRenderMatchClausesOnVar(mv, pcls, mode, al_wrap((lvl + 1n)), env2, stbl, lang, isAdt)
    );
    if (al_equal(lang, "py")) {
      return (pad + msgv + " = recv_timeout(" + tstr + ")  # recv-match\n" + pad + "if " + msgv + " is None:\n" + astr + pad + "else:\n" + ((pcls === null) ? "" : (pad1 + mv + " = " + msgv + "[1]\n")) + mstr);
    } else if (al_truthy(xarStrEq2(lang, "js", "ts"))) {
      return (pad + "const " + msgv + " = recvTimeout(" + tstr + "); // recv-match\n" + pad + "if (" + msgv + " === null) {\n" + astr + pad + "} else {\n" + ((pcls === null) ? "" : (pad1 + "const " + mv + " = " + msgv + "[1];\n")) + mstr + pad + "}\n");
    } else {
      const astr2 = xarRenderStmts(abody, mode, al_wrap((lvl + 2n)), env1, stbl, "rust", null);
      const mstr2 = (
        (pcls === null)
          ? xarEmitPass(mode, al_wrap((lvl + 2n)), lang)
          : xarRenderMatchClausesOnVar(mv, pcls, mode, al_wrap((lvl + 2n)), env2, stbl, "rust", isAdt)
      );
      const pad2 = xarLangIndent(lang, al_wrap((lvl + 2n)));
      return (pad + "let " + msgv + " = recv_timeout(" + tstr + "); // recv-match\n" + pad + "match " + msgv + " {\n" + pad1 + "None => {\n" + astr2 + pad1 + "}\n" + pad1 + "Some(" + mv + ") => {\n" + ((pcls === null) ? pad2 : "") + mstr2 + pad1 + "}\n" + pad + "}\n");
    }
  }
}

/**
 * Tail-recursive statement sequence renderer!
 * Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
 */
function xarRenderStmts(stmts, mode, lvl, env, stbl, lang, acc) {
  if ((stmts === null)) {
    return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
  } else {
    const cur = head(stmts);
    const rem = tail(stmts);
    if (pairp(rem)) {
      const s1 = xarRenderStmts([cur], "void", lvl, env, stbl, lang, null);
      return xarRenderStmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc));
    } else if ((pairp(cur) && symbolp(head(cur)))) {
      const hn = String(head(cur));
      const args = tail(cur);
      if (al_equal(hn, "progn")) {
        if ((args === null)) {
          return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
        } else {
          return xarRenderStmts(args, mode, lvl, env, stbl, lang, acc);
        }
      } else if (al_equal(hn, "with-arena")) {
        const pad = xarLangIndent(lang, lvl);
        const cbody = ((args === null) ? [null] : args);
        if (al_equal(lang, "py")) {
          return bytesConcat(reverse(cons((pad + "# with-arena\n" + xarRenderStmts(cbody, mode, lvl, env, stbl, "py", null)), acc)));
        } else if ((al_truthy(xarStrEq2(lang, "js", "ts")) && (!(al_equal(mode, "result"))))) {
          const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
          const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
          return bytesConcat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)));
        } else if (al_equal(lang, "rust")) {
          const pad1 = xarLangIndent(lang, al_wrap((lvl + 1n)));
          const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, "rust", null);
          return bytesConcat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)));
        } else {
          return bytesConcat(reverse(cons((pad + "// with-arena\n" + xarRenderStmts(cbody, mode, lvl, env, stbl, lang, null)), acc)));
        }
      } else if ((al_truthy(xarStrEq2(hn, "let", "par-let")) && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        const isPar = al_equal(hn, "par-let");
        const pad = xarLangIndent(lang, lvl);
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc);
        } else {
          const dedup = true;
          const [pbnds, env2] = xarLetPrepLoop(bnds, env, env, stbl, lang, dedup, null);
          const cmt = (al_truthy(isPar) ? (pad + (al_equal(lang, "py") ? "# par-let\n" : "// par-let\n")) : "");
          const bstr = (cmt + xarEmitLetBnds(pbnds, lvl, lang, null));
          return xarRenderStmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc));
        }
      } else if ((al_equal(hn, "let*") && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc);
        } else {
          const [env2, bstr] = xarLetstarEmitLoop(bnds, lvl, env, stbl, lang, null);
          return xarRenderStmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc));
        }
      } else if ((al_truthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args)))) {
        const vars = head(args);
        const prod = head(tail(args));
        const body = ((tail(tail(args)) === null) ? [null] : tail(tail(args)));
        const [env2, bstr] = xarEmitMvlet(vars, prod, lvl, env, stbl, lang);
        return xarRenderStmts(body, mode, lvl, env2, stbl, lang, cons(bstr, acc));
      } else if (al_equal(hn, "if")) {
        const n = xarProperListLen(args);
        if ((n < 2n)) {
          return bytesConcat(reverse(cons(xarEmitPass(mode, lvl, lang), acc)));
        } else {
          const tst = head(args);
          const thn = head(tail(args));
          const els = ((n >= 3n) ? head(tail(tail(args))) : null);
          const s = xarRenderIfChain(tst, thn, els, mode, lvl, env, stbl, lang, true, null);
          return bytesConcat(reverse(cons(s, acc)));
        }
      } else if (al_equal(hn, "cond")) {
        const s = xarRenderCondChain(args, mode, lvl, env, stbl, lang, true, null);
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "->>")) {
        return xarRenderStmts([xarDesugarThread(args, env)], mode, lvl, env, stbl, lang, acc);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        const s = xarRenderCaseStmt(head(args), tail(args), mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if ((al_equal(hn, "match") && pairp(args))) {
        const s = xarRenderMatchStmt(head(args), tail(args), mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if ((al_equal(hn, "recv-match") && pairp(args))) {
        const s = xarRenderRecvMatchStmt(args, mode, lvl, env, stbl, lang);
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "error")) {
        const pad = xarLangIndent(lang, lvl);
        const vals = xarRenderExprList(args, env, stbl, lang, null);
        const argS = ((vals === null) ? "\"error\"" : stringJoin(vals, ", "));
        const line = (al_equal(lang, "py") ? (pad + "raise RuntimeError(" + argS + ")\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "throw new Error(" + argS + ");\n") : (pad + "panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ");\n")));
        return bytesConcat(reverse(cons(line, acc)));
      } else if (al_equal(hn, "catch-return")) {
        const pad = xarLangIndent(lang, lvl);
        const cbody = ((args === null) ? [null] : args);
        const bstr = xarRenderStmts(cbody, mode, al_wrap((lvl + 1n)), env, stbl, lang, null);
        const s = (al_equal(lang, "py") ? (pad + "try:\n" + bstr + pad + "except ReturnVal as _rv:\n" + xarIndent(al_wrap((lvl + 1n))) + (al_equal(mode, "ret") ? "return _rv.value\n" : (al_equal(mode, "result") ? "result = _rv.value\n" : "_rv.value\n"))) : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "try {\n" + bstr + pad + "} catch (_rv) {\n" + xarIndent2(al_wrap((lvl + 1n))) + (al_equal(mode, "ret") ? "return _rv;\n" : "void _rv;\n") + pad + "}\n") : (pad + "catch_return(|| {\n" + bstr + pad + "})\n")));
        return bytesConcat(reverse(cons(s, acc)));
      } else if (al_equal(hn, "return-val")) {
        const pad = xarLangIndent(lang, lvl);
        const vstr = ((args === null) ? xarLitNil(lang) : xarRenderExpr(head(args), env, stbl, lang));
        const line = (al_equal(lang, "py") ? (pad + "raise ReturnVal(" + vstr + ")\n") : (al_truthy(xarStrEq2(lang, "js", "ts")) ? (pad + "throw " + vstr + ";\n") : (pad + "return " + vstr + ";\n")));
        return bytesConcat(reverse(cons(line, acc)));
      } else if (al_equal(hn, "values")) {
        const vals = xarRenderExprList(args, env, stbl, lang, null);
        const vstr = (al_truthy(xarStrEq2(lang, "js", "ts")) ? ("[" + stringJoin(vals, ", ") + "]") : ((xarProperListLen(vals) === 0n) ? "()" : ((xarProperListLen(vals) === 1n) ? head(vals) : ("(" + stringJoin(vals, ", ") + ")"))));
        return bytesConcat(reverse(cons(xarEmitRetStr(vstr, mode, lvl, lang), acc)));
      } else {
        const estr = xarRenderExpr(cur, env, stbl, lang);
        return bytesConcat(reverse(cons(xarEmitRetStr(estr, mode, lvl, lang), acc)));
      }
    } else {
      const estr = xarRenderExpr(cur, env, stbl, lang);
      return bytesConcat(reverse(cons(xarEmitRetStr(estr, mode, lvl, lang), acc)));
    }
  }
}

/**
 * Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted variadic
 * flags, parameter refinement predicates, and `!unique` notes.
 */
function xarBindTypedParamsRest(ps, env, stbl, lang, accN, accT, accP, accU) {
  const kw = xarEnvKw(env);
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(String(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(tail(ps)));
      const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
      const stblR = (al_equal(lang, "rust") ? xarStblRustDyn(stbl, lang) : stbl);
      const tys = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stblR) : null);
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      const naccU = (
        (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
          ? cons((nm + ": " + String(ty)), accU)
          : accU
      );
      return [reverse(cons(nm, accN)), reverse(cons(tys, accT)), true, reverse(naccP), reverse(naccU), env2];
    } else {
      return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
    }
  } else if (pairp(ps)) {
    const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
    const [nm, env2] = xarEnvAllocWild(sym_2, env, lang, true);
    const tys = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
    const naccU = (
      (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
        ? cons((nm + ": " + String(ty)), accU)
        : accU
    );
    return xarBindTypedParamsRest(tail(ps), env2, stbl, lang, cons(nm, accN), cons(tys, accT), naccP, naccU);
  } else if (symbolp(ps)) {
    const [nm, env2] = xarEnvAllocWild(ps, env, lang, true);
    return [reverse(cons(nm, accN)), reverse(cons(null, accT)), true, reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  }
}

/**
 * Bind function parameters in lexical scope while collecting rendered types, parameter refinement
 * predicates, and `!unique` notes (discarding the variadic rest flag).
 */
function xarBindTypedParamsEx(ps, env, stbl, lang, accN, accT, accP, accU) {
  const [nms, tys, _hr, preqs, uniqs, env2] = xarBindTypedParamsRest(ps, env, stbl, lang, accN, accT, accP, accU);
  return [nms, tys, preqs, uniqs, env2];
}

/**
 * Bind function parameters and return `(values param-names param-types has-rest new-env)` without
 * refinement or uniqueness lists.
 */
function xarBindTypedParamsLoop(ps, env, stbl, lang, accN, accT) {
  const [nms, tys, hasRest, _ps, _us, env2] = xarBindTypedParamsRest(ps, env, stbl, lang, accN, accT, null, null);
  return [nms, tys, hasRest, env2];
}

/**
 * Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
 * untyped lambdas).
 */
function xarBindParams(ps, env, stbl, lang) {
  const [nms, _tys, hasRest, env2] = xarBindTypedParamsLoop(ps, env, stbl, lang, null, null);
  return [nms, hasRest, env2];
}

/**
 * Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
 * annotated.
 */
function xarFmtPyParamsEx(pnames, ptypes, hasRest, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const pfx = ((al_truthy(hasRest) && (tail(pnames) === null)) ? "*" : "");
    const entry = ((ty === null) ? (pfx + nm) : (pfx + nm + ": " + ty));
    return xarFmtPyParamsEx(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Format Python function parameters without a variadic rest parameter. */
function xarFmtPyParams(pnames, ptypes, acc) {
  return xarFmtPyParamsEx(pnames, ptypes, null, acc);
}

/** Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter. */
function xarFmtJsParams(pnames, hasRest, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const entry = ((al_truthy(hasRest) && (tail(pnames) === null)) ? ("..." + nm) : nm);
    return xarFmtJsParams(tail(pnames), hasRest, cons(entry, acc));
  }
}

/**
 * Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
 * and defaulting untyped params to `unknown`.
 */
function xarFmtTsParamsEx(pnames, ptypes, hasRest, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const et = ((ty === null) ? "unknown" : ty);
    const isRest = (al_truthy(hasRest) ? al_bool((tail(pnames) === null)) : null);
    const entry = (
      al_truthy(isRest)
        ? (() => {
          const arr = (
            (al_truthy(xarStrContainsP(et, "=>")) ||
              ((al_len(et) >= 9n) && al_equal(al_sub(et, 0n, 9n), "readonly ")))
              ? ("readonly (" + et + ")[]")
              : ("readonly " + et + "[]")
          );
          return ("..." + nm + ": " + arr);
        })()
        : (nm + ": " + et)
    );
    return xarFmtTsParamsEx(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Format TypeScript function parameters, defaulting untyped parameters to `unknown`. */
function xarFmtTsParams(pnames, ptypes, acc) {
  return xarFmtTsParamsEx(pnames, ptypes, null, acc);
}

/**
 * Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
 * parameters to `Val`.
 */
function xarFmtRustParamsEx(pnames, ptypes, hasRest, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const isRest = (al_truthy(hasRest) ? al_bool((tail(pnames) === null)) : null);
    const rt = ((ty === null) ? "Val" : (al_truthy(isRest) ? ("Vec<" + ty + ">") : ty));
    return xarFmtRustParamsEx(tail(pnames), tail(ptypes), hasRest, cons((nm + ": " + rt), acc));
  }
}

/** Format Rust function parameters, defaulting untyped parameters to `Val`. */
function xarFmtRustParams(pnames, ptypes, acc) {
  return xarFmtRustParamsEx(pnames, ptypes, null, acc);
}

/**
 * Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
 * reference the captured return value.
 */
function xarMakeEnsEnv(env, lang) {
  const rmap = xarEnvRmap(env);
  const used = xarEnvUsed(env);
  const kw = xarEnvKw(env);
  return [
    mapPut(rmap, "result", "result"),
    mapPut(used, "result", true),
    kw,
    xarEnvCurmod(env),
    xarEnvAliases(env),
    xarEnvUnqual(env)
  ];
}

/**
 * Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
 * `__uq_`).
 */
function xarCtxAddKvLoop(m, pfx, ks, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return xarCtxAddKvLoop(m, pfx, tail(ks), mapPut(acc, (pfx + head(ks)), m.get(head(ks))));
  }
}

/**
 * Project the module, alias, and unqualified-import fields of a render environment into the flat map
 * format expected by type-context lookups.
 */
function xarEnvToModCtx(env) {
  if ((env === null)) {
    return new Map();
  } else {
    const cm = xarEnvCurmod(env);
    const al = xarEnvAliases(env);
    const uq = xarEnvUnqual(env);
    const c0 = ((cm === null) ? new Map() : mapPut(new Map(), "__curmod", cm));
    const c1 = ((al === null) ? c0 : xarCtxAddKvLoop(al, "__al_", mapKeys(al), c0));
    if ((uq === null)) {
      return c1;
    } else {
      return xarCtxAddKvLoop(uq, "__uq_", mapKeys(uq), c1);
    }
  }
}

/**
 * Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
 * map.
 */
function xarEnvAddOnly(uq, tm, xs) {
  if ((xs === null)) {
    return uq;
  } else if (pairp(xs)) {
    return xarEnvAddOnly((symbolp(head(xs)) ? mapPut(uq, stringDowncase(String(head(xs))), tm) : uq), tm, tail(xs));
  } else {
    return uq;
  }
}

/** Tail-recursively map a list of lowercased member names to their defining inline module. */
function xarEnvAddKeys(uq, tm, ks) {
  if ((ks === null)) {
    return uq;
  } else {
    return xarEnvAddKeys(mapPut(uq, head(ks), tm), tm, tail(ks));
  }
}

/**
 * Reserve sanitized imported identifier names in the `used` set so local variables do not collide
 * with imported symbols.
 */
function xarAddUsedIdents(ks, lang, kw, used) {
  if ((ks === null)) {
    return used;
  } else {
    return xarAddUsedIdents(tail(ks), lang, kw, mapPut(used, xarSanitizeIdent(head(ks), lang, kw), true));
  }
}

/**
 * Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
 * imports, and reserved `used` names.
 */
function xarEnvApplyImport(env, f, stbl, lang) {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(String(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(String(alias)) : tm);
    const al0 = xarEnvAliases(env);
    const al1 = mapPut(((al0 === null) ? new Map() : al0), apfx, tm);
    const uq0 = (() => {
      const m = xarEnvUnqual(env);
      if ((m === null)) {
        return new Map();
      } else {
        return m;
      }
    })();
    const uq1 = ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys))) ? xarEnvAddOnly(uq0, tm, onlys) : (al_truthy(hasAl) ? uq0 : (() => {
      const expAll = ((stbl === null) ? null : stbl.get(("__mod_exp_all_" + tm)));
      const exps = ((stbl === null) ? null : stbl.get(("__mod_exps_" + tm)));
      if (((!al_truthy(expAll)) && (!(exps === null)))) {
        return xarEnvAddKeys(uq0, tm, mapKeys(exps));
      } else {
        const defs = ((stbl === null) ? null : stbl.get(("__mod_defs_" + tm)));
        if ((defs === null)) {
          return uq0;
        } else {
          return xarEnvAddKeys(uq0, tm, mapKeys(defs));
        }
      }
    })()));
    const kw = xarEnvKw(env);
    const u1 = xarAddUsedIdents(mapKeys(uq1), lang, kw, xarEnvUsed(env));
    const u2 = mapPut(u1, xarSanitizeIdent(apfx, lang, kw), true);
    return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1);
  }
}

/**
 * Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
 * `debug_assert!` statements.
 */
function xarRenderContractAsserts(exprs, kind, env, stbl, lang, acc) {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarRenderCond(head(exprs), env, stbl, lang);
    const line = (
      al_equal(lang, "py")
        ? ("    assert " + es + ", \"" + kind + "\"\n")
        : ("    debug_assert!(" + es + ");\n")
    );
    return xarRenderContractAsserts(tail(exprs), kind, env, stbl, lang, cons(line, acc));
  }
}

/** Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS. */
function xarJsdocContractTags(exprs, tag, env, stbl, lang, acc) {
  if ((exprs === null)) {
    return reverse(acc);
  } else {
    const es = xarSanitizeComment(xarRenderCond(head(exprs), env, stbl, lang), true);
    return xarJsdocContractTags(tail(exprs), tag, env, stbl, lang, cons(("@" + tag + " " + es), acc));
  }
}

/**
 * Assemble a single-line JSDoc `/** ... * /` block combining `@param`, `@returns`, `@caps`, `@unique`,
 * and contract tags.
 */
function xarJsJsdocTags(pnames, ptypes, hasRet, retTy, extraTags, acc) {
  if ((pnames === null)) {
    const acc1 = xarRevAppend(extraTags, acc);
    const acc2 = (al_truthy(hasRet) ? cons(("@returns {" + retTy + "}"), acc1) : acc1);
    if ((acc2 === null)) {
      return "";
    } else {
      return ("/** " + xarSanitizeComment(stringJoin(reverse(acc2), " "), true) + " */\n");
    }
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    return xarJsJsdocTags(tail(pnames), tail(ptypes), hasRet, retTy, extraTags, ((ty === null) ? acc : cons(("@param {" + ty + "} " + nm), acc)));
  }
}

/** Render `(decreases ...)` termination measures as indented comments at the top of a function body. */
function xarRenderDecreasesComments(decs, env, stbl, lang, acc) {
  if ((decs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarSanitizeComment(xarRenderExpr(head(decs), env, stbl, lang), null);
    const pad = xarLangIndent(lang, 1n);
    const cmt = (al_equal(lang, "py") ? "# decreases: " : "// decreases: ");
    const line = (pad + cmt + es + "\n");
    return xarRenderDecreasesComments(tail(decs), env, stbl, lang, cons(line, acc));
  }
}

/**
 * Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
 * Python and Rust.
 */
function xarRenderCapComment(capS, lang) {
  if (((capS === null) || (al_len(capS) === 0n))) {
    return "";
  } else {
    const cmt = (al_equal(lang, "py") ? "# " : "// ");
    const clean = xarSanitizeComment(capS, null);
    return (cmt + "!caps: " + clean + "\n");
  }
}

/**
 * Render `!unique` ownership annotations on parameters and return types as a preceding header comment
 * for Python and Rust.
 */
function xarRenderUniqComment(uniqNotes, lang) {
  if ((uniqNotes === null)) {
    return "";
  } else {
    const cmt = (al_equal(lang, "py") ? "# " : "// ");
    return (cmt + "!unique: " + xarSanitizeComment(stringJoin(uniqNotes, ", "), null) + "\n");
  }
}

/**
 * Allocate function parameters cleanly without colliding with top-level `used` names, then merge
 * top-level `used` back for the body.
 */
function xarBindDefunParamsKeepUsed(params, env0, stbl, lang) {
  const topUsed = xarEnvUsed(env0);
  const paramEnv0 = xarEnvWithUsed(env0, new Map());
  const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1Raw] = xarBindTypedParamsRest(params, paramEnv0, stbl, lang, null, null, null, null);
  const env1 = xarEnvWithUsed(env1Raw, xarMergeUsedLoop(pnames, topUsed));
  return [pnames, ptypes, hasRest, paramReqs, uniqPs, env1];
}

/**
 * Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
 * gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
 */
function xarRenderDefunEnvEx(form, isLocal, isMacro, env0, stbl, lang) {
  const [_fnSym, fnRaw, tparams] = xarSplitFnHdr(head(tail(form)));
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarEnvKw(env0);
  const cm = xarEnvCurmod(env0);
  const baseFn = xarSanitizeIdent(fnRaw, lang, kw);
  const fnName = (
    ((!(cm === null)) && al_truthy(xarStrEq2(lang, "py", "js")))
      ? xarFixIdentHead((xarModFlatPfx(cm, lang, kw) + "__" + baseFn), kw)
      : baseFn
  );
  const modCtx = xarEnvToModCtx(env0);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const tgenPy = ((tvars === null) ? "" : ("[" + stringJoin(tvars, ", ") + "]"));
  const tgenBr = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  const tmplAcc = ((tvars === null) ? null : [("@template " + stringJoin(tvars, ", "))]);
  const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEx(rest);
  const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
  const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1] = xarBindDefunParamsKeepUsed(params, env0, stblTp, lang);
  const reqs = xarAppendFast(paramReqs, reqs0);
  const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
  const retTy = (al_truthy(hasRet) ? xarRenderTypeIn(retTyExpr, lang, kw, env1, stblTp) : null);
  const uniqAll = (
    (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
      ? xarAppendFast(uniqPs, [("-> " + String(retTyExpr))])
      : uniqPs
  );
  const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : null);
  const capTag = ((capS === null) ? null : [("@caps " + xarSanitizeComment(capS, true))]);
  const uniqTag = (
    (uniqAll === null)
      ? null
      : [("@unique " + xarSanitizeComment(stringJoin(uniqAll, ", "), true))]
  );
  const ensEnv = xarMakeEnsEnv(env1, lang);
  const decS = xarRenderDecreasesComments(decs, env1, stblTp, lang, null);
  const pstr = (al_equal(lang, "py") ? xarFmtPyParamsEx(pnames, ptypes, hasRest, null) : (al_equal(lang, "ts") ? xarFmtTsParamsEx(pnames, ptypes, hasRest, null) : (al_equal(lang, "rust") ? xarFmtRustParamsEx(pnames, ptypes, hasRest, null) : xarFmtJsParams(pnames, hasRest, null))));
  const locCmt = (al_truthy(isMacro) ? (al_equal(lang, "py") ? "# macro\n" : "// macro\n") : (al_truthy(isLocal) ? (al_equal(lang, "py") ? "# local\n" : "// local\n") : ""));
  if (al_equal(lang, "py")) {
    const capCmt = xarRenderCapComment(capS, "py");
    const uniqCmt = xarRenderUniqComment(uniqAll, "py");
    const retAnn = (al_truthy(hasRet) ? (" -> " + retTy) : "");
    const reqS = xarRenderContractAsserts(reqs, "requires", env1, stblTp, "py", null);
    const bstr = (
      (ens === null)
        ? xarRenderStmts(body, "ret", 1n, env1, stblTp, "py", null)
        : (xarRenderStmts(body, "result", 1n, env1, stblTp, "py", null) + xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "py", null) + "    return result\n")
    );
    return (locCmt + capCmt + uniqCmt + "def " + fnName + tgenPy + "(" + pstr + ")" + retAnn + ":\n" + decS + reqS + bstr + "\n");
  } else if (al_equal(lang, "js")) {
    const ctags = xarAppendFast(capTag, xarAppendFast(uniqTag, xarAppendFast(xarJsdocContractTags(reqs, "requires", env1, stblTp, "js", null), xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "js", null))));
    const jsdoc = xarJsJsdocTags(pnames, ptypes, hasRet, retTy, ctags, tmplAcc);
    const bstr = xarRenderStmts(body, "ret", 1n, env1, stblTp, lang, null);
    return (locCmt + jsdoc + "function " + fnName + "(" + pstr + ") {\n" + decS + bstr + "}\n\n");
  } else if (al_equal(lang, "ts")) {
    const exp = (al_truthy(isLocal) ? "" : "export ");
    const retAnn = (al_truthy(hasRet) ? retTy : "unknown");
    const ctags = xarAppendFast(capTag, xarAppendFast(uniqTag, xarAppendFast(xarJsdocContractTags(reqs, "requires", env1, stblTp, "ts", null), xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "ts", null))));
    const jsdoc = ((ctags === null) ? "" : ("/** " + xarSanitizeComment(stringJoin(ctags, " "), true) + " */\n"));
    const bstr = xarRenderStmts(body, "ret", 1n, env1, stblTp, lang, null);
    return (locCmt + jsdoc + exp + "function " + fnName + tgenBr + "(" + pstr + "): " + retAnn + " {\n" + decS + bstr + "}\n\n");
  } else {
    const capCmt = xarRenderCapComment(capS, "rust");
    const uniqCmt = xarRenderUniqComment(uniqAll, "rust");
    const pub = (al_truthy(isLocal) ? "" : "pub ");
    const retAnn = (al_truthy(hasRet) ? retTy : "Val");
    const reqS = xarRenderContractAsserts(reqs, "requires", env1, stblTp, "rust", null);
    const bstr = (
      (ens === null)
        ? xarRenderStmts(body, "ret", 1n, env1, stblTp, "rust", null)
        : (() => {
          const resBind = (
            (tail(body) === null)
              ? ("    let result = " + xarIndentCont(xarRenderExpr(head(body), env1, stblTp, "rust"), "    ") + ";\n")
              : ("    let result = {\n" + xarRenderStmts(body, "ret", 2n, env1, stblTp, "rust", null) + "    };\n")
          );
          return (resBind + xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "rust", null) + "    result\n");
        })()
    );
    return (locCmt + capCmt + uniqCmt + pub + "fn " + fnName + tgenBr + "(" + pstr + ") -> " + retAnn + " {\n" + decS + reqS + bstr + "}\n\n");
  }
}

/**
 * Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
 * types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
 */
function xarRenderDefunEnv(form, isLocal, env0, stbl, lang) {
  return xarRenderDefunEnvEx(form, isLocal, null, env0, stbl, lang);
}

/** Render a top-level function definition using a fresh scope environment built from the symbol table. */
function xarRenderDefun(form, isLocal, stbl, lang) {
  return xarRenderDefunEnv(form, isLocal, xarEnvEmptyS(lang, stbl), stbl, lang);
}

/**
 * Sanitize struct/variant field names and render their optional gradual types within the active
 * scope.
 */
function xarPrepStructFieldsIn(fields, env, stbl, lang, kw, accN, accT) {
  if ((fields === null)) {
    return [reverse(accN), reverse(accT)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(String(fsym), lang, kw);
    const fty = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    return xarPrepStructFieldsIn(tail(fields), env, stbl, lang, kw, cons(fnm, accN), cons(fty, accT));
  }
}

/**
 * Sanitize struct/variant field names and render their optional types without an enclosing module
 * scope.
 */
function xarPrepStructFields(fields, stbl, lang, kw, accN, accT) {
  return xarPrepStructFieldsIn(fields, null, stbl, lang, kw, accN, accT);
}

/** Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`). */
function xarPascalTparams(tparams, kw, acc) {
  if ((tparams === null)) {
    return reverse(acc);
  } else {
    return xarPascalTparams(tail(tparams), kw, cons(xarPascalIdent(head(tparams), kw), acc));
  }
}

/**
 * Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
 * interface, or Rust struct.
 */
function xarRenderDefstructEnv(form, env, stbl, lang) {
  const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(snameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang);
  const tgenPy = ((tvars === null) ? "" : ("(Generic[" + stringJoin(tvars, ", ") + "])"));
  const tgenBr = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  const fields = xarStructFieldsCtx(form, stblTp, ((tpset === null) ? new Map() : tpset), xarEnvToModCtx(env));
  const [fnames, ftypes] = xarPrepStructFieldsIn(fields, env, stblTp, lang, kw, null, null);
  if (al_equal(lang, "py")) {
    const flines = ((fnames === null) ? "    pass\n" : xarPyStructFields(fnames, ftypes, null));
    return ("@dataclass(frozen=True)\nclass " + cname + tgenPy + ":\n" + flines + "\n");
  } else if (al_equal(lang, "js")) {
    const tmpl = ((tvars === null) ? "" : ("/** @template " + stringJoin(tvars, ", ") + " */\n"));
    const args = stringJoin(fnames, ", ");
    const assigns = xarJsStructAssigns(fnames, null);
    return (tmpl + "class " + cname + " {\n  constructor(" + args + ") {\n" + assigns + "    Object.freeze(this);\n  }\n}\n\n");
  } else if (al_equal(lang, "ts")) {
    const flines = xarTsStructFields(fnames, ftypes, null);
    return ("export interface " + cname + tgenBr + " {\n" + flines + "}\n\n");
  } else {
    const flines = xarRustStructFields(fnames, ftypes, null);
    return ("pub struct " + cname + tgenBr + " {\n" + flines + "}\n\n");
  }
}

/** Render a top-level struct declaration using an empty scope environment backed by the symbol table. */
function xarRenderDefstruct(form, stbl, lang) {
  return xarRenderDefstructEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang);
}

/** Format typed Python dataclass field lines, defaulting untyped fields to `object`. */
function xarPyStructFields(fs, ts, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const ty = ((head(ts) === null) ? "object" : head(ts));
    return xarPyStructFields(tail(fs), tail(ts), cons(("    " + head(fs) + ": " + ty + "\n"), acc));
  }
}

/** Emit `this.field = field;` constructor assignments for a frozen JS struct class. */
function xarJsStructAssigns(fs, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarJsStructAssigns(tail(fs), cons(("    this." + head(fs) + " = " + head(fs) + ";\n"), acc));
  }
}

/**
 * Format `readonly field: Type;` interface members for TypeScript structs, defaulting untyped fields
 * to `unknown`.
 */
function xarTsStructFields(fs, ts, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const ty = ((head(ts) === null) ? "unknown" : head(ts));
    return xarTsStructFields(tail(fs), tail(ts), cons(("  readonly " + head(fs) + ": " + ty + ";\n"), acc));
  }
}

/** Format `pub field: Type,` struct fields for Rust, defaulting untyped fields to `Val`. */
function xarRustStructFields(fs, ts, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const ty = ((head(ts) === null) ? "Val" : head(ts));
    return xarRustStructFields(tail(fs), tail(ts), cons(("    pub " + head(fs) + ": " + ty + ",\n"), acc));
  }
}

/** Render an `(export ...)` form as a sanitized target-language comment listing exported symbols. */
function xarRenderExport(args, lang) {
  const cmt = (al_equal(lang, "py") ? "# export: " : "// export: ");
  const names = xarExportNames(args, null);
  return (cmt + xarSanitizeComment(stringJoin(names, ", "), null) + "\n\n");
}

/** Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails. */
/** @param {XarStrList} acc @returns {XarStrList} */
function xarExportNames(args, acc) {
  if (pairp(args)) {
    const a = head(args);
    const s = (symbolp(a) ? String(a) : formatSexp(a));
    return xarExportNames(tail(args), cons(s, acc));
  } else if ((args === null)) {
    return reverse(acc);
  } else {
    const s = (symbolp(args) ? String(args) : formatSexp(args));
    return reverse(cons(s, acc));
  }
}

/**
 * Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
 * `Box<...>`.
 */
function xarPrepDataFieldsIn(fields, env, stbl, lang, kw, tlow, accN, accT, accRt) {
  if ((fields === null)) {
    return [reverse(accN), reverse(accT), reverse(accRt)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fnm = xarSanitizeIdent(String(fsym), lang, kw);
    const fty = (al_truthy(hasTy) ? xarRenderTypeIn(ty, lang, kw, env, stbl) : null);
    const isSelf = (
      al_truthy(hasTy)
        ? (
          (symbolp(ty) && al_equal(stringDowncase(String(ty)), tlow)) ||
          (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(String(head(ty))), tlow)))
        )
        : null
    );
    const baseR = ((fty === null) ? "Val" : fty);
    const rty = (al_truthy(isSelf) ? ("Box<" + baseR + ">") : baseR);
    return xarPrepDataFieldsIn(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, accN), cons(fty, accT), cons(rty, accRt));
  }
}

/** Prepare ADT variant fields without an enclosing module scope. */
function xarPrepDataFields(fields, stbl, lang, kw, tlow, accN, accT, accRt) {
  return xarPrepDataFieldsIn(fields, null, stbl, lang, kw, tlow, accN, accT, accRt);
}

/** Format TypeScript variant payload fields (`field: Type; ...`) inside a tagged-union object type. */
function xarTsDataFields(fs, ts, acc) {
  if ((fs === null)) {
    return stringJoin(reverse(acc), "; ");
  } else {
    const ty = ((head(ts) === null) ? "unknown" : head(ts));
    return xarTsDataFields(tail(fs), tail(ts), cons((head(fs) + ": " + ty), acc));
  }
}

/**
 * Format JS JSDoc `@typedef` variant payload fields (`field: Type, ...`), defaulting untyped fields
 * to `*`.
 */
function xarJsDataFields(fs, ts, acc) {
  if ((fs === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const ty = ((head(ts) === null) ? "*" : head(ts));
    return xarJsDataFields(tail(fs), tail(ts), cons((head(fs) + ": " + ty), acc));
  }
}

/** Emit a JSDoc `/** ... * /` signature comment for a JS ADT variant constructor function. */
function xarJsDataJsdoc(fs, ts, retTy, tvars, acc) {
  if ((fs === null)) {
    const acc1 = ((tvars === null) ? acc : cons(("@template " + stringJoin(tvars, ", ")), acc));
    const acc2 = cons(("@returns {" + retTy + "}"), acc1);
    return ("/** " + xarSanitizeComment(stringJoin(reverse(acc2), " "), true) + " */\n");
  } else {
    const ty = ((head(ts) === null) ? "*" : head(ts));
    return xarJsDataJsdoc(tail(fs), tail(ts), retTy, tvars, cons(("@param {" + ty + "} " + head(fs)), acc));
  }
}

/** Render an ADT as frozen Python dataclasses for each variant followed by a union type alias. */
function xarRenderDataPyIn(variants, env, tname, tlow, tvars, stbl, kw, accCls, accNm) {
  const clsGen = ((tvars === null) ? "" : ("(Generic[" + stringJoin(tvars, ", ") + "])"));
  const aliasGen = ((tvars === null) ? "" : ("[" + stringJoin(tvars, ", ") + "]"));
  if ((variants === null)) {
    const alias = (
      (accNm === null)
        ? (tname + " = object\n\n")
        : (tname + " = " + stringJoin(reverse(accNm), " | ") + "\n\n")
    );
    return (bytesConcat(reverse(accCls)) + alias);
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? String(head(v)) : String(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "py");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rtypes] = xarPrepDataFieldsIn(fields, env, stbl, "py", kw, tlow, null, null, null);
    const flines = ((fnames === null) ? "    pass\n" : xarPyStructFields(fnames, ftypes, null));
    const cls = ("@dataclass(frozen=True)\nclass " + cname + clsGen + ":\n" + flines + "\n");
    return xarRenderDataPyIn(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, accCls), cons((cname + aliasGen), accNm));
  }
}

/** Top-level wrapper rendering an ADT to Python dataclasses and union alias without a module scope. */
function xarRenderDataPy(variants, tname, tlow, tvars, stbl, kw, accCls, accNm) {
  return xarRenderDataPyIn(variants, null, tname, tlow, tvars, stbl, kw, accCls, accNm);
}

/** Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields. */
function xarRenderDataRustIn(variants, env, tname, tlow, tvars, stbl, kw, acc) {
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    return ("#[derive(Debug, Clone, PartialEq)]\npub enum " + tname + tgen + " {\n" + bytesConcat(reverse(acc)) + "}\n\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? String(head(v)) : String(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "rust");
    const fields = (pairp(v) ? tail(v) : null);
    const [_fn, _ft, rtypes] = xarPrepDataFieldsIn(fields, env, stbl, "rust", kw, tlow, null, null, null);
    const line = (
      (rtypes === null)
        ? ("    " + cname + ",\n")
        : ("    " + cname + "(" + stringJoin(rtypes, ", ") + "),\n")
    );
    return xarRenderDataRustIn(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc));
  }
}

/** Top-level wrapper rendering an ADT to a Rust enum without a module scope. */
function xarRenderDataRust(variants, tname, tlow, tvars, stbl, kw, acc) {
  return xarRenderDataRustIn(variants, null, tname, tlow, tvars, stbl, kw, acc);
}

/**
 * Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
 * the collision-free tag.
 */
function xarRenderDataTsIn(variants, env, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn) {
  const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    const tline = ("export type " + tname + tgen + " = " + ((accTy === null) ? "never" : stringJoin(reverse(accTy), " | ")) + ";\n");
    return (tline + bytesConcat(reverse(accFn)) + "\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? String(head(v)) : String(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "ts");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rt] = xarPrepDataFieldsIn(fields, env, stbl, "ts", kw, tlow, null, null, null);
    const vty = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\"; " + xarTsDataFields(fnames, ftypes, null) + " }")
    );
    const fparams = xarFmtTsParams(fnames, ftypes, null);
    const retObj = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + stringJoin(fnames, ", ") + " }")
    );
    const fn = ("export function " + cname + tgen + "(" + fparams + "): " + tname + tgen + " { return " + retObj + "; }\n");
    return xarRenderDataTsIn(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, accTy), cons(fn, accFn));
  }
}

/** Top-level wrapper rendering an ADT to TypeScript without a module scope. */
function xarRenderDataTs(variants, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn) {
  return xarRenderDataTsIn(variants, null, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn);
}

/**
 * Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
 * collision-free discriminant tag.
 */
function xarRenderDataJsIn(variants, env, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn) {
  const tmpl = ((tvars === null) ? "" : ("@template " + stringJoin(tvars, ", ") + " "));
  const retT = ((tvars === null) ? tname : (tname + "<" + stringJoin(tvars, ", ") + ">"));
  if ((variants === null)) {
    const tdef = ("/** " + tmpl + "@typedef {" + xarSanitizeComment(((accTy === null) ? "Object" : stringJoin(reverse(accTy), " | ")), true) + "} " + xarSanitizeComment(tname, true) + " */\n");
    return (tdef + bytesConcat(reverse(accFn)) + "\n");
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? String(head(v)) : String(v));
    const cname = xarLookupPascalIn(vraw, env, stbl, kw, "js");
    const fields = (pairp(v) ? tail(v) : null);
    const [fnames, ftypes, _rt] = xarPrepDataFieldsIn(fields, env, stbl, "js", kw, tlow, null, null, null);
    const vty = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + xarJsDataFields(fnames, ftypes, null) + " }")
    );
    const jsdoc = xarJsDataJsdoc(fnames, ftypes, retT, tvars, null);
    const fparams = stringJoin(fnames, ", ");
    const retObj = (
      (fnames === null)
        ? ("{ " + dtag + ": \"" + cname + "\" }")
        : ("{ " + dtag + ": \"" + cname + "\", " + stringJoin(fnames, ", ") + " }")
    );
    const fn = (jsdoc + "function " + cname + "(" + fparams + ") { return " + retObj + "; }\n");
    return xarRenderDataJsIn(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, accTy), cons(fn, accFn));
  }
}

/** Top-level wrapper rendering an ADT to JavaScript without a module scope. */
function xarRenderDataJs(variants, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn) {
  return xarRenderDataJsIn(variants, null, tname, tlow, tvars, stbl, kw, dtag, accTy, accFn);
}

/**
 * Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
 * discriminant tag and type params.
 */
function xarRenderDataEnv(form, env, stbl, lang) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const tlow = stringDowncase(tnameRaw);
  const kw = xarEnvKw(env);
  const tname = xarLookupPascalIn(tnameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang);
  const variants = tail(tail(form));
  const cm = xarEnvCurmod(env);
  const dkey = ((cm === null) ? tlow : (cm + "/" + tlow));
  const dt = ((stbl === null) ? null : stbl.get(("__adt_dtag_" + dkey)));
  const dtag = ((dt === null) ? "tag" : dt);
  if (al_equal(lang, "py")) {
    return xarRenderDataPyIn(variants, env, tname, tlow, tvars, stblTp, kw, null, null);
  } else if (al_equal(lang, "js")) {
    return xarRenderDataJsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, null, null);
  } else if (al_equal(lang, "ts")) {
    return xarRenderDataTsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, null, null);
  } else {
    return xarRenderDataRustIn(variants, env, tname, tlow, tvars, stblTp, kw, null);
  }
}

/** Top-level wrapper rendering a `(data ...)` declaration using a fresh scope environment. */
function xarRenderData(form, stbl, lang) {
  return xarRenderDataEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang);
}

/**
 * Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
 * Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
 */
function xarRenderTypeAliasEnv(form, env, stbl, lang) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const targetTy = head(tail(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarLookupPascalIn(tnameRaw, env, stbl, kw, lang);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, null);
  const stblTp = xarStblRustDyn(xarStblWithTpset(stbl, tpset), lang);
  const rhs = xarRenderTypeIn(targetTy, lang, kw, env, stblTp);
  if (al_equal(lang, "py")) {
    const tgen = ((tvars === null) ? "" : ("[" + stringJoin(tvars, ", ") + "]"));
    return ("type " + cname + tgen + " = " + rhs + "\n\n");
  } else if (al_equal(lang, "js")) {
    const tmpl = ((tvars === null) ? "" : ("@template " + stringJoin(tvars, ", ") + " "));
    return ("/** " + tmpl + "@typedef {" + xarSanitizeComment(rhs, true) + "} " + xarSanitizeComment(cname, true) + " */\n\n");
  } else if (al_equal(lang, "ts")) {
    const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
    return ("export type " + cname + tgen + " = " + rhs + ";\n\n");
  } else {
    const tgen = ((tvars === null) ? "" : ("<" + stringJoin(tvars, ", ") + ">"));
    return ("pub type " + cname + tgen + " = " + rhs + ";\n\n");
  }
}

/**
 * Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
 * block.
 */
function xarIndentLinesLoop(s, i, n, pad, start, acc) {
  if ((i >= n)) {
    if ((start < n)) {
      return bytesConcat(reverse(cons(al_sub(s, start, n), cons(pad, acc))));
    } else {
      return bytesConcat(reverse(acc));
    }
  } else if ((al_at(s, i) === 10n)) {
    const line = al_sub(s, start, al_wrap((i + 1n)));
    if ((i === start)) {
      return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, al_wrap((i + 1n)), cons("\n", acc));
    } else {
      return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, al_wrap((i + 1n)), cons(line, cons(pad, acc)));
    }
  } else {
    return xarIndentLinesLoop(s, al_wrap((i + 1n)), n, pad, start, acc);
  }
}

/**
 * Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
 * mod` blocks).
 */
function xarIndentBlock(s, pad) {
  return xarIndentLinesLoop(s, 0n, al_len(s), pad, 0n, null);
}

/** Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form. */
function xarParseImportOpts(opts, hasAl, alias, hasOn, onlys) {
  if ((opts === null)) {
    return [hasAl, alias, hasOn, onlys];
  } else {
    const kw = head(opts);
    if ((symbolp(kw) && pairp(tail(opts)))) {
      const ks = stringDowncase(String(kw));
      if (al_equal(ks, ":as")) {
        return xarParseImportOpts(tail(tail(opts)), true, head(tail(opts)), hasOn, onlys);
      } else if (al_equal(ks, ":only")) {
        return xarParseImportOpts(tail(tail(opts)), hasAl, alias, true, head(tail(opts)));
      } else {
        return [hasAl, alias, hasOn, onlys];
      }
    } else {
      return [hasAl, alias, hasOn, onlys];
    }
  }
}

/** Sanitize a list of imported symbol names into target-language identifiers. */
function xarSanSymList(xs, lang, kw, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarSanSymList(tail(xs), lang, kw, cons(xarSanitizeIdent(String(head(xs)), lang, kw), acc));
  } else {
    return reverse(acc);
  }
}

/**
 * Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
 * emitting `use crate::...` in Rust, etc.).
 */
function xarRenderImportIn(args, lang, stbl) {
  if (((args === null) || (!symbolp(head(args))))) {
    return "";
  } else {
    const mraw = String(head(args));
    const mlow = stringDowncase(mraw);
    if ((al_truthy(xarStrEq2(lang, "py", "js")) && al_truthy(xarInlineModP(mlow, stbl)))) {
      return "";
    } else {
      const kw = xarStblKw(stbl, lang);
      const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
      const onlyL = (
        (al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))
          ? xarSanSymList(onlys, lang, kw, null)
          : null
      );
      if (al_equal(lang, "py")) {
        const mp = xarFmtModPath(mraw, "py", kw);
        if ((!(onlyL === null))) {
          const acmt = (al_truthy(hasAl) ? ("  # as " + xarSanitizeComment(String(alias), null)) : "");
          return ("from " + mp + " import " + stringJoin(onlyL, ", ") + acmt + "\n\n");
        } else if (al_truthy(hasAl)) {
          return ("import " + mp + " as " + xarSanitizeIdent(String(alias), "py", kw) + "\n\n");
        } else {
          return ("import " + mp + "\n\n");
        }
      } else if (al_equal(lang, "js")) {
        const ap = (al_truthy(hasAl) ? (" as " + String(alias)) : "");
        const op = ((!(onlyL === null)) ? (" (" + stringJoin(onlyL, ", ") + ")") : "");
        return ("// import " + xarSanitizeComment((mraw + ap + op), null) + "\n\n");
      } else if (al_equal(lang, "ts")) {
        if (al_truthy(xarInlineModP(mlow, stbl))) {
          const mp = xarFmtModPath(mraw, "ts", kw);
          if ((!(onlyL === null))) {
            const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(String(alias), null)) : "");
            return ("const { " + stringJoin(onlyL, ", ") + " } = " + mp + ";" + acmt + "\n\n");
          } else if (al_truthy(hasAl)) {
            return ("import " + xarSanitizeIdent(String(alias), "ts", kw) + " = " + mp + ";\n\n");
          } else {
            return ("// local namespace " + mp + "\n\n");
          }
        } else {
          const mpath = ("./" + stringJoin(xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null), "/"));
          const msan = xarSanitizeIdent(mraw, "ts", kw);
          if ((!(onlyL === null))) {
            const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(String(alias), null)) : "");
            return ("import { " + stringJoin(onlyL, ", ") + " } from " + xarEscapeStr(mpath) + ";" + acmt + "\n\n");
          } else if (al_truthy(hasAl)) {
            return ("import * as " + xarSanitizeIdent(String(alias), "ts", kw) + " from " + xarEscapeStr(mpath) + ";\n\n");
          } else {
            return ("import * as " + msan + " from " + xarEscapeStr(mpath) + ";\n\n");
          }
        }
      } else {
        const mp0 = xarFmtModPath(mraw, "rust", kw);
        const mp = (al_truthy(xarInlineModP(mlow, stbl)) ? ("crate::" + mp0) : mp0);
        if ((!(onlyL === null))) {
          const acmt = (al_truthy(hasAl) ? (" // as " + xarSanitizeComment(String(alias), null)) : "");
          return ("use " + mp + "::{" + stringJoin(onlyL, ", ") + "};" + acmt + "\n\n");
        } else if (al_truthy(hasAl)) {
          return ("use " + mp + " as " + xarSanitizeIdent(String(alias), "rust", kw) + ";\n\n");
        } else {
          return ("use " + mp + "::*;\n\n");
        }
      }
    }
  }
}

/** Render an `(import ...)` form without an inline-module symbol table. */
function xarRenderImport(args, lang) {
  return xarRenderImportIn(args, lang, null);
}

/** Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust. */
function xarWrapRustMods(segs, body, kw) {
  if ((segs === null)) {
    return body;
  } else {
    const inner = xarWrapRustMods(tail(segs), body, kw);
    const nm = xarSanitizeIdent(head(segs), "rust", kw);
    return ("pub mod " + nm + " {\n" + xarIndentBlock(inner, "    ") + "}\n");
  }
}

/**
 * Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
 * Py/JS.
 */
function xarCollectModFlatDefs(forms, lang, kw, mlow, used) {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_equal(String(head(f)), "defun") ||
            al_equal(String(head(f)), "defun-local") ||
            al_equal(String(head(f)), "def") ||
            al_equal(String(head(f)), "def-")) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_equal(String(head(f)), "defmacro") && symbolp(head(tail(f))))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      const baseFn = xarSanitizeIdent(fraw, lang, kw);
      const flatFn = xarFixIdentHead((xarModFlatPfx(mlow, lang, kw) + "__" + baseFn), kw);
      return xarCollectModFlatDefs(rem, lang, kw, mlow, mapPut(used, flatFn, true));
    } else {
      return xarCollectModFlatDefs(rem, lang, kw, mlow, used);
    }
  }
}

/**
 * Seed the `used` set with all top-level and flattened inline-module function names to prevent local
 * binder shadowing.
 */
function xarCollectTopDefsLoop(forms, lang, kw, curmod, used) {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarCollectTopDefsLoop(rem, lang, kw, curmod, used);
    } else {
      const hn = String(head(f));
      const flen = xarProperListLen(f);
      if (((flen >= 3n) &&
        (((al_equal(hn, "defun") ||
              al_equal(hn, "defun-local") ||
              al_equal(hn, "def") ||
              al_equal(hn, "def-")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const baseFn = xarSanitizeIdent(fraw, lang, kw);
        const u1 = mapPut(used, baseFn, true);
        const u2 = (
          ((!(curmod === null)) && al_truthy(xarStrEq2(lang, "py", "js")))
            ? mapPut(u1, xarFixIdentHead((xarModFlatPfx(curmod, lang, kw) + "__" + baseFn), kw), true)
            : u1
        );
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, u2);
      } else if ((al_equal(hn, "module") &&
        (flen >= 2n) &&
        symbolp(head(tail(f))) &&
        al_truthy(xarStrEq2(lang, "py", "js")))) {
        const mlow = stringDowncase(String(head(tail(f))));
        const u1 = xarCollectModFlatDefs(tail(tail(f)), lang, kw, mlow, used);
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, u1);
      } else {
        return xarCollectTopDefsLoop(rem, lang, kw, curmod, used);
      }
    }
  }
}

/**
 * Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
 * environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
 */
function xarSeedDefNamesLoop(forms, rmap, lang, kw, curmod) {
  if ((forms === null)) {
    return rmap;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("def-")) ||
            al_eq(head(f), sym("defun-local"))) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))))) {
      const [_fsym, raw, _tps] = xarSplitFnHdr(head(tail(f)));
      const base = xarSanitizeIdent(raw, lang, kw);
      const nm = (
        ((!(curmod === null)) && (al_equal(lang, "py") || al_equal(lang, "js")))
          ? xarFixIdentHead((xarModFlatPfx(curmod, lang, kw) + "__" + base), kw)
          : base
      );
      return xarSeedDefNamesLoop(tail(forms), mapPut(rmap, raw, nm), lang, kw, curmod);
    } else {
      return xarSeedDefNamesLoop(tail(forms), rmap, lang, kw, curmod);
    }
  }
}

/**
 * Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
 * form list.
 */
function xarEnvSeedTopDefs(forms, env, lang) {
  const kw = xarEnvKw(env);
  const u1 = xarCollectTopDefsLoop(forms, lang, kw, xarEnvCurmod(env), xarEnvUsed(env));
  const rm = xarSeedDefNamesLoop(forms, xarEnvRmap(env), lang, kw, xarEnvCurmod(env));
  return [rm, u1, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`). */
function xarDocblockFormP(f) {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = String(head(f));
    return (
      al_equal(hn, "def") ||
      (
        al_equal(hn, "def-") ||
        (
          al_equal(hn, "defun") ||
          (
            al_equal(hn, "defun-local") ||
            (
              al_equal(hn, "struct") ||
              (
                al_equal(hn, "defstruct") ||
                (
                  al_equal(hn, "data") ||
                  (al_equal(hn, "type") || (al_equal(hn, "module") || al_equal(hn, "defmacro")))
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

/** Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines. */
function xarRenderDocPrefixLoop(lines, pfx, emptyLine, acc) {
  if ((lines === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const clean = xarSanitizeComment(head(lines), null);
    const ln = (al_truthy(xarDocBlankLineP(clean)) ? emptyLine : (pfx + clean + "\n"));
    return xarRenderDocPrefixLoop(tail(lines), pfx, emptyLine, cons(ln, acc));
  }
}

/** Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `* /` sequences. */
function xarRenderDocJsdocBody(lines, acc) {
  if ((lines === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const clean = xarSanitizeComment(head(lines), true);
    const ln = (al_truthy(xarDocBlankLineP(clean)) ? " *\n" : (" * " + clean + "\n"));
    return xarRenderDocJsdocBody(tail(lines), cons(ln, acc));
  }
}

/** Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... * /`), Rust (`///`), Go (`//`), or Erlang (`%%`). */
function xarRenderDocblockLines(lines, lang) {
  if ((lines === null)) {
    return "";
  } else if (al_equal(lang, "py")) {
    return xarRenderDocPrefixLoop(lines, "# ", "#\n", null);
  } else if ((al_equal(lang, "js") || al_equal(lang, "ts"))) {
    if ((tail(lines) === null)) {
      return ("/** " + xarSanitizeComment(head(lines), true) + " */\n");
    } else {
      return ("/**\n" + xarRenderDocJsdocBody(lines, null) + " */\n");
    }
  } else if (al_equal(lang, "rust")) {
    return xarRenderDocPrefixLoop(lines, "/// ", "///\n", null);
  } else if (al_equal(lang, "go")) {
    return xarRenderDocPrefixLoop(lines, "// ", "//\n", null);
  } else if (al_equal(lang, "erl")) {
    return xarRenderDocPrefixLoop(lines, "%% ", "%%\n", null);
  } else {
    return "";
  }
}

/** Look up and render the scanned docblock for an indexed top-level or module-level declaration when present. */
function xarRenderDocblockFor(f, docmap, docPfx, idx, lang) {
  if (((docmap === null) || (al_len(docPfx) === 0n) || (!al_truthy(xarDocblockFormP(f))))) {
    return "";
  } else {
    const lines = docmap.get((docPfx + String(idx)));
    if ((lines === null)) {
      return "";
    } else {
      return xarRenderDocblockLines(lines, lang);
    }
  }
}

/**
 * Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
 * inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
 */
function xarTsExtImportP(f, stbl) {
  return (
    pairp(f) &&
    (
      symbolp(head(f)) &&
      (
        al_equal(String(head(f)), "import") &&
        (
          pairp(tail(f)) &&
          (
            symbolp(head(tail(f))) &&
            al_bool((!(al_truthy(xarInlineModP(stringDowncase(String(head(tail(f)))), stbl)))))
          )
        )
      )
    )
  );
}

/**
 * Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
 * nested modules), deduplicating identical imports against `seen`.
 */
function xarTsHoistModImports(forms, stbl, annotate, seen, acc) {
  if ((forms === null)) {
    return [bytesConcat(reverse(acc)), seen];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if (al_truthy(xarTsExtImportP(f, stbl))) {
      const code = xarRenderImportIn(tail(f), "ts", stbl);
      if (((al_len(code) === 0n) || seen.has(code))) {
        return xarTsHoistModImports(rem, stbl, annotate, seen, acc);
      } else {
        const ann = (al_truthy(annotate) ? xarAnnotateLine(f, "ts") : "");
        return xarTsHoistModImports(rem, stbl, annotate, mapPut(seen, code, true), cons(code, cons(ann, acc)));
      }
    } else if ((pairp(f) &&
      symbolp(head(f)) &&
      al_equal(String(head(f)), "module") &&
      (xarProperListLen(f) >= 2n) &&
      symbolp(head(tail(f))))) {
      const [nested, seen2] = xarTsHoistModImports(tail(tail(f)), stbl, annotate, seen, null);
      return xarTsHoistModImports(rem, stbl, annotate, seen2, ((al_len(nested) === 0n) ? acc : cons(nested, acc)));
    } else {
      return xarTsHoistModImports(rem, stbl, annotate, seen, acc);
    }
  }
}

/**
 * Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
 * nested `pub mod` in Rust.
 */
function xarRenderModuleEnv(form, env, stbl, lang, annotate, docmap, docPfx) {
  const mname = String(head(tail(form)));
  const mlow = stringDowncase(mname);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarEnvEmptyS(lang, stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarEnvSeedTopDefs(body, menv0, lang);
  const bstr = xarRenderTopLoopEnv(body, stbl, lang, annotate, menv, docmap, docPfx, 0n, null);
  if (al_equal(lang, "py")) {
    return ("# module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
  } else if (al_equal(lang, "js")) {
    return ("// module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
  } else if (al_equal(lang, "ts")) {
    return ("export namespace " + xarFmtModPath(mname, "ts", xarStblKw(stbl, "ts")) + " {\n" + xarIndentBlock(bstr, "  ") + "}\n\n");
  } else {
    return (xarWrapRustMods(xarSplitDotLoop(mname, 0n, al_len(mname), 0n, null), bstr, xarStblKw(stbl, "rust")) + "\n");
  }
}

/**
 * Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
 * external TypeScript ES imports above `export namespace`).
 */
function xarRenderModule(form, stbl, lang, annotate) {
  const body = xarRenderModuleEnv(form, xarEnvEmptyS(lang, stbl), stbl, lang, annotate, new Map(), "");
  if (al_equal(lang, "ts")) {
    const [hoisted, _seen] = xarTsHoistModImports(tail(tail(form)), stbl, annotate, new Map(), null);
    return (hoisted + body);
  } else {
    return body;
  }
}

/**
 * Dispatch a single top-level or module-level form
 * (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
 */
function xarRenderTopFormEnv(f, env, stbl, lang, annotate, docmap, docPfx, idx) {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = String(head(f));
    const flen = xarProperListLen(f);
    if (((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-")) &&
      (flen >= 3n) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      return xarRenderDefunEnv(f, xarStrEq2(hn, "defun-local", "def-"), env, stbl, lang);
    } else if ((al_equal(hn, "defmacro") && (flen >= 3n) && symbolp(head(tail(f))))) {
      return xarRenderDefunEnvEx(f, null, true, env, stbl, lang);
    } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderDefstructEnv(f, env, stbl, lang);
    } else if ((al_equal(hn, "data") &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderDataEnv(f, env, stbl, lang);
    } else if ((al_equal(hn, "type") &&
      (flen >= 3n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarRenderTypeAliasEnv(f, env, stbl, lang);
    } else if (al_equal(hn, "export")) {
      return xarRenderExport(tail(f), lang);
    } else if (al_equal(hn, "import")) {
      if ((al_equal(lang, "ts") && (!(xarEnvCurmod(env) === null)) && al_truthy(xarTsExtImportP(f, stbl)))) {
        return "";
      } else {
        return xarRenderImportIn(tail(f), lang, stbl);
      }
    } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const cpfx = (al_equal(docPfx, "t:") ? ("m:" + String(idx) + ":") : "");
      return xarRenderModuleEnv(f, env, stbl, lang, annotate, docmap, cpfx);
    } else {
      return (xarRenderStmts([f], "void", 0n, env, stbl, lang, null) + "\n");
    }
  } else {
    return (xarRenderStmts([f], "void", 0n, env, stbl, lang, null) + "\n");
  }
}

/** Render a single top-level form using a fresh scope environment backed by the symbol table. */
function xarRenderTopForm(f, stbl, lang) {
  return xarRenderTopFormEnv(f, xarEnvEmptyS(lang, stbl), stbl, lang, null, new Map(), "", 0n);
}

/**
 * Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
 * TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
 */
function xarRenderTopLoopEnvSeen(forms, stbl, lang, annotate, env, docmap, docPfx, idx, seen, acc) {
  if ((forms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(forms);
    const isImp = (pairp(f) && (symbolp(head(f)) && al_equal(String(head(f)), "import")));
    const isTopTs = (al_equal(lang, "ts") && al_bool((xarEnvCurmod(env) === null)));
    const isTopTsMod = (
      al_truthy(isTopTs)
        ? (
          pairp(f) &&
          (
            symbolp(head(f)) &&
            (
              al_equal(String(head(f)), "module") &&
              (al_bool((xarProperListLen(f) >= 2n)) && symbolp(head(tail(f))))
            )
          )
        )
        : null
    );
    const env2 = (al_truthy(isImp) ? xarEnvApplyImport(env, f, stbl, lang) : env);
    const code = xarRenderTopFormEnv(f, env, stbl, lang, annotate, docmap, docPfx, idx);
    if ((al_truthy(isImp) && (al_len(code) === 0n))) {
      return xarRenderTopLoopEnvSeen(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen, acc);
    } else if ((al_truthy(isTopTs) &&
      al_truthy(isImp) &&
      al_truthy(xarTsExtImportP(f, stbl)) &&
      seen.has(code))) {
      return xarRenderTopLoopEnvSeen(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen, acc);
    } else if (al_truthy(isTopTsMod)) {
      const [hoisted, seen2] = xarTsHoistModImports(tail(tail(f)), stbl, annotate, seen, null);
      const ann = (al_truthy(annotate) ? xarAnnotateLine(f, lang) : "");
      const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, lang);
      return xarRenderTopLoopEnvSeen(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen2, cons(code, cons(doc, cons(ann, ((al_len(hoisted) === 0n) ? acc : cons(hoisted, acc))))));
    } else {
      const ann = (al_truthy(annotate) ? xarAnnotateLine(f, lang) : "");
      const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, lang);
      const seen2 = (
        (al_truthy(isTopTs) && al_truthy(isImp) && al_truthy(xarTsExtImportP(f, stbl)))
          ? mapPut(seen, code, true)
          : seen
      );
      return xarRenderTopLoopEnvSeen(tail(forms), stbl, lang, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), seen2, cons(code, cons(doc, cons(ann, acc))));
    }
  }
}

/**
 * Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
 * `--annotate` comments.
 */
function xarRenderTopLoopEnv(forms, stbl, lang, annotate, env, docmap, docPfx, idx, acc) {
  return xarRenderTopLoopEnvSeen(forms, stbl, lang, annotate, env, docmap, docPfx, idx, new Map(), acc);
}

/** Render a program's top-level forms after seeding top-level definition names into the initial scope. */
function xarRenderTopLoop(forms, stbl, lang, annotate, acc) {
  return xarRenderTopLoopEnv(forms, stbl, lang, annotate, xarEnvSeedTopDefs(forms, xarEnvEmptyS(lang, stbl), lang), new Map(), "", 0n, acc);
}

/**
 * Only aliases whose behaviour is identical for EVERY input (including ill-typed ones and
 * error messages) may be canonicalized: verified against the compiler.  The polymorphic
 * 1-token forms len/at/put/str/sym/int are NOT equivalent to the typed builtins
 * (string-length, vec-ref, vec-set, number-to-string, string-to-number, ...): the typed
 * ones raise on wrong types or differ on valid input (f64->str 5 = "5.0"), the polymorphic
 * ones silently accept, so rewriting one into the other would change behaviour.
 */
function xarCompactRenameBuiltin(hn) {
  if (al_equal(hn, "string-append")) {
    return sym("cat");
  } else if (al_equal(hn, "substring")) {
    return sym("sub");
  } else if (al_equal(hn, "map-get")) {
    return sym("get");
  } else if (al_equal(hn, "map-get-or")) {
    return sym("get-or");
  } else if (al_equal(hn, "map-has")) {
    return sym("has");
  } else if (al_equal(hn, "map-del")) {
    return sym("del");
  } else {
    return null;
  }
}

/** Record a non-wildcard bound symbol in the compact rewriter's lexical shadow set. */
function xarCompactBindSym(sym_2, bound) {
  if (symbolp(sym_2)) {
    const nm = String(sym_2);
    if (al_equal(nm, "_")) {
      return bound;
    } else {
      return mapPut(bound, nm, true);
    }
  } else {
    return bound;
  }
}

/**
 * Extract the variable symbol from a possibly typed `let` binder and add it to the lexical shadow
 * set.
 */
function xarCompactBindLhs(lhs, bound) {
  const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
  return xarCompactBindSym(sym_2, bound);
}

/**
 * Add all parameter symbols (including rest parameters) of a `def`/`lambda` to the compact rewriter's
 * shadow set.
 */
function xarCompactBindParams(ps, bound) {
  if ((ps === null)) {
    return bound;
  } else if (pairp(ps)) {
    const [sym_2, _ht, _ty] = xarSplitTypedItem(head(ps));
    return xarCompactBindParams(tail(ps), xarCompactBindSym(sym_2, bound));
  } else if (symbolp(ps)) {
    return xarCompactBindSym(ps, bound);
  } else {
    return bound;
  }
}

/**
 * Recursively compact refinement predicates inside typed parameter declarations while leaving plain
 * parameters untouched.
 */
function xarCompactParamsListCtx(ps, bound, stbl, modCtx, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else if (pairp(ps)) {
    const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
    if (al_truthy(hasPred)) {
      return xarCompactParamsListCtx(tail(ps), bound, stbl, modCtx, cons([sym_2, ty, xarCompactExprCtx(pred, bound, stbl, modCtx)], acc));
    } else {
      return xarCompactParamsListCtx(tail(ps), bound, stbl, modCtx, cons(head(ps), acc));
    }
  } else {
    return reverse(xarRevAppend(acc, ps));
  }
}

/**
 * Convenience wrapper compacting parameter refinement predicates without symbol-table or module
 * context.
 */
function xarCompactParamsList(ps, bound, acc) {
  return xarCompactParamsListCtx(ps, bound, null, null, acc);
}

/**
 * Add all destructured binder variables of an `mv-let`/`bind` form to the compact rewriter's shadow
 * set.
 */
function xarCompactBindVarList(vars, bound) {
  if ((vars === null)) {
    return bound;
  } else if (pairp(vars)) {
    return xarCompactBindVarList(tail(vars), xarCompactBindLhs(head(vars), bound));
  } else if (symbolp(vars)) {
    return xarCompactBindSym(vars, bound);
  } else {
    return bound;
  }
}

/** Collect lexical binders introduced by a list of match sub-patterns for the compact rewriter. */
function xarCompactPatBindList(pats, bound) {
  if ((pats === null)) {
    return bound;
  } else if (pairp(pats)) {
    return xarCompactPatBindList(tail(pats), xarCompactPatBind(head(pats), bound));
  } else {
    return xarCompactPatBind(pats, bound);
  }
}

/**
 * Record variable symbols bound by a `match` pattern (skipping literals, quotes, `_`, `nil`, `t`) so
 * body rewrites respect shadowing.
 */
function xarCompactPatBind(pat, bound) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return bound;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if ((al_equal(nm, "_") || al_equal(nm, "nil") || al_equal(nm, "t"))) {
      return bound;
    } else {
      return mapPut(bound, nm, true);
    }
  } else if ((!pairp(pat))) {
    return bound;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return bound;
  } else if (symbolp(head(pat))) {
    return xarCompactPatBindList(tail(pat), bound);
  } else {
    return bound;
  }
}

/** Apply semantics-preserving compact canonicalization to every expression in a list. */
function xarCompactExprListCtx(xs, bound, stbl, modCtx, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarCompactExprListCtx(tail(xs), bound, stbl, modCtx, cons(xarCompactExprCtx(head(xs), bound, stbl, modCtx), acc));
  }
}

/** Convenience wrapper compacting a list of expressions without symbol-table or module context. */
function xarCompactExprList(xs, bound, acc) {
  return xarCompactExprListCtx(xs, bound, null, null, acc);
}

/**
 * Compact parallel `let`/`par-let` binding RHS expressions under the outer shadow set while
 * accumulating newly bound names.
 */
function xarCompactLetBndsCtx(bnds, outerBound, curBound, stbl, modCtx, acc) {
  if ((bnds === null)) {
    return [reverse(acc), curBound];
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const lhs = head(b);
      const rhs2 = xarCompactExprCtx(head(tail(b)), outerBound, stbl, modCtx);
      const nb = cons(lhs, cons(rhs2, tail(tail(b))));
      const nbound = xarCompactBindLhs(lhs, curBound);
      return xarCompactLetBndsCtx(tail(bnds), outerBound, nbound, stbl, modCtx, cons(nb, acc));
    } else {
      return xarCompactLetBndsCtx(tail(bnds), outerBound, xarCompactBindLhs(b, curBound), stbl, modCtx, cons(b, acc));
    }
  }
}

/** Compact sequential `let*` bindings, extending the lexical shadow set after each binding. */
function xarCompactLetstarBndsCtx(bnds, bound, stbl, modCtx, acc) {
  if ((bnds === null)) {
    return [reverse(acc), bound];
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const lhs = head(b);
      const rhs2 = xarCompactExprCtx(head(tail(b)), bound, stbl, modCtx);
      const nb = cons(lhs, cons(rhs2, tail(tail(b))));
      const nbound = xarCompactBindLhs(lhs, bound);
      return xarCompactLetstarBndsCtx(tail(bnds), nbound, stbl, modCtx, cons(nb, acc));
    } else {
      return xarCompactLetstarBndsCtx(tail(bnds), xarCompactBindLhs(b, bound), stbl, modCtx, cons(b, acc));
    }
  }
}

/** Compact every test and body expression across all `(cond ...)` clauses. */
function xarCompactCondClausesCtx(clauses, bound, stbl, modCtx, acc) {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xarProperListP(cl)))) {
      return xarCompactCondClausesCtx(tail(clauses), bound, stbl, modCtx, cons(xarCompactExprListCtx(cl, bound, stbl, modCtx, null), acc));
    } else {
      return xarCompactCondClausesCtx(tail(clauses), bound, stbl, modCtx, cons(cl, acc));
    }
  }
}

/** Compact `case` clause bodies while leaving the literal key patterns in clause heads untouched. */
function xarCompactCaseClausesCtx(clauses, bound, stbl, modCtx, acc) {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xarProperListP(cl)))) {
      const ncl = cons(head(cl), xarCompactExprListCtx(tail(cl), bound, stbl, modCtx, null));
      return xarCompactCaseClausesCtx(tail(clauses), bound, stbl, modCtx, cons(ncl, acc));
    } else {
      return xarCompactCaseClausesCtx(tail(clauses), bound, stbl, modCtx, cons(cl, acc));
    }
  }
}

/** Compact `match` clause `:when` guards and bodies under each clause's pattern-extended shadow set. */
function xarCompactMatchClausesCtx(clauses, bound, stbl, modCtx, acc) {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xarProperListP(cl)) && pairp(tail(cl)))) {
      const [pat, hasG, guard, body] = xarSplitMatchClause(cl);
      const cbound = xarCompactPatBind(pat, bound);
      const body2 = xarCompactExprListCtx(body, cbound, stbl, modCtx, null);
      const ncl = (
        al_truthy(hasG)
          ? cons(pat, cons(head(tail(cl)), cons(xarCompactExprCtx(guard, cbound, stbl, modCtx), body2)))
          : cons(pat, body2)
      );
      return xarCompactMatchClausesCtx(tail(clauses), bound, stbl, modCtx, cons(ncl, acc));
    } else {
      return xarCompactMatchClausesCtx(tail(clauses), bound, stbl, modCtx, cons(cl, acc));
    }
  }
}

/** Compact `recv-match` `:after` timeout clauses and pattern-guarded message clauses. */
function xarCompactRecvClausesCtx(clauses, bound, stbl, modCtx, acc) {
  if ((clauses === null)) {
    return reverse(acc);
  } else {
    const cl = head(clauses);
    if ((pairp(cl) && al_truthy(xarProperListP(cl)))) {
      if ((pairp(head(cl)) &&
        symbolp(head(head(cl))) &&
        al_equal(stringDowncase(String(head(head(cl)))), ":after"))) {
        const a0 = head(cl);
        const na0 = (
          pairp(tail(a0))
            ? cons(head(a0), cons(xarCompactExprCtx(head(tail(a0)), bound, stbl, modCtx), tail(tail(a0))))
            : a0
        );
        const ncl = cons(na0, xarCompactExprListCtx(tail(cl), bound, stbl, modCtx, null));
        return xarCompactRecvClausesCtx(tail(clauses), bound, stbl, modCtx, cons(ncl, acc));
      } else {
        const [pat, hasG, guard, body] = xarSplitMatchClause(cl);
        const cbound = xarCompactPatBind(pat, bound);
        const body2 = xarCompactExprListCtx(body, cbound, stbl, modCtx, null);
        const ncl = (
          al_truthy(hasG)
            ? cons(pat, cons(head(tail(cl)), cons(xarCompactExprCtx(guard, cbound, stbl, modCtx), body2)))
            : cons(pat, body2)
        );
        return xarCompactRecvClausesCtx(tail(clauses), bound, stbl, modCtx, cons(ncl, acc));
      }
    } else {
      return xarCompactRecvClausesCtx(tail(clauses), bound, stbl, modCtx, cons(cl, acc));
    }
  }
}

/**
 * Compact a function/lambda's optional return refinement predicate (with `result` bound and local
 * type parameters), capability header, and body forms.
 */
function xarCompactRetRestTp(rest, bound, stbl, tpset, modCtx) {
  const [hasRet, rawRet, hasCap, capSpec, reqs, ens, decs, body] = xarSplitDefunPartsEx(rest);
  const afterRetList = (al_truthy(hasRet) ? (() => {
    const r2 = tail(tail(rest));
    if (al_truthy(hasCap)) {
      return tail(r2);
    } else {
      return r2;
    }
  })() : (al_truthy(hasCap) ? tail(rest) : rest));
  const compRest = (
    ((hasRet === null) && (hasCap === null) && (reqs === null) && (ens === null) && (decs === null))
      ? xarCompactExprListCtx(rest, bound, stbl, modCtx, null)
      : xarCompactExprListCtx(afterRetList, bound, stbl, modCtx, null)
  );
  const withCap = (al_truthy(hasCap) ? cons(capSpec, compRest) : compRest);
  if ((!al_truthy(hasRet))) {
    return withCap;
  } else {
    const [rbase, hasRp, rpred] = xarSplitRetRefinementTp(rawRet, stbl, tpset, modCtx);
    const nret = (
      al_truthy(hasRp)
        ? [rbase, xarCompactExprCtx(rpred, mapPut(bound, "result", true), stbl, modCtx)]
        : rawRet
    );
    return cons(sym("->"), cons(nret, withCap));
  }
}

/**
 * Compact a function/lambda's optional return refinement predicate (with `result` bound), capability
 * header, and body forms.
 */
function xarCompactRetRestCtx(rest, bound, stbl, modCtx) {
  return xarCompactRetRestTp(rest, bound, stbl, null, modCtx);
}

/** Convenience wrapper compacting a function/lambda tail without symbol-table or module context. */
function xarCompactRetRest(rest, bound) {
  return xarCompactRetRestCtx(rest, bound, null, null);
}

/**
 * Quasiquote depth-aware walker for AST compact rewriting (Sol-5):
 * never rewrites heads or keywords inside quasiquoted data; only rewrites active unquoted code at depth 1.
 */
function xarCompactQqCtx(expr, depth, bound, stbl, modCtx) {
  if ((!pairp(expr))) {
    return expr;
  } else if ((symbolp(head(expr)) && al_truthy(xarProperListP(expr)) && (xarProperListLen(expr) === 2n))) {
    const hn = String(head(expr));
    if (al_equal(hn, "quasiquote")) {
      return [head(expr), xarCompactQqCtx(head(tail(expr)), al_wrap((depth + 1n)), bound, stbl, modCtx)];
    } else if ((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"))) {
      if ((depth === 1n)) {
        return [head(expr), xarCompactExprCtx(head(tail(expr)), bound, stbl, modCtx)];
      } else {
        return [head(expr), xarCompactQqCtx(head(tail(expr)), al_wrap((depth - 1n)), bound, stbl, modCtx)];
      }
    } else {
      return cons(
        xarCompactQqCtx(head(expr), depth, bound, stbl, modCtx),
        xarCompactQqCtx(tail(expr), depth, bound, stbl, modCtx)
      );
    }
  } else {
    return cons(
      xarCompactQqCtx(head(expr), depth, bound, stbl, modCtx),
      xarCompactQqCtx(tail(expr), depth, bound, stbl, modCtx)
    );
  }
}

/**
 * AST-level compact canonicalizer rewriting exact aliases (`mv-let`->`bind`, 0-arg `make-map`->`map`,
 * `string-append`->`cat`, etc.) while respecting lexical shadowing.
 */
function xarCompactExprCtx(expr, bound, stbl, modCtx) {
  if (((!pairp(expr)) || (!al_truthy(xarProperListP(expr))))) {
    return expr;
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((!symbolp(hd))) {
      return cons(
        xarCompactExprCtx(hd, bound, stbl, modCtx),
        xarCompactExprListCtx(args, bound, stbl, modCtx, null)
      );
    } else {
      const hn = String(hd);
      if (al_truthy(xarStrEq2(hn, "quote", "__xa_vec_lit"))) {
        return expr;
      } else if ((al_equal(hn, "quasiquote") && (xarProperListLen(args) === 1n))) {
        return [hd, xarCompactQqCtx(head(args), 1n, bound, stbl, modCtx)];
      } else if ((al_truthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args)))) {
        const vars = head(args);
        const prod2 = xarCompactExprCtx(head(tail(args)), bound, stbl, modCtx);
        const bound2 = xarCompactBindVarList(vars, bound);
        const body2 = xarCompactExprListCtx(tail(tail(args)), bound2, stbl, modCtx, null);
        return cons(sym("bind"), cons(vars, cons(prod2, body2)));
      } else if ((al_truthy(xarStrEq2(hn, "let", "par-let")) &&
        pairp(args) &&
        al_truthy(xarProperListP(head(args))))) {
        const [bnds2, bound2] = xarCompactLetBndsCtx(head(args), bound, bound, stbl, modCtx, null);
        return cons(
          (al_equal(hn, "par-let") ? sym("par-let") : sym("let")),
          cons(bnds2, xarCompactExprListCtx(tail(args), bound2, stbl, modCtx, null))
        );
      } else if ((al_equal(hn, "let*") && pairp(args) && al_truthy(xarProperListP(head(args))))) {
        const [bnds2, bound2] = xarCompactLetstarBndsCtx(head(args), bound, stbl, modCtx, null);
        return cons(sym("let*"), cons(bnds2, xarCompactExprListCtx(tail(args), bound2, stbl, modCtx, null)));
      } else if ((al_equal(hn, "lambda") && pairp(args))) {
        const params = head(args);
        const bound2 = xarCompactBindParams(params, bound);
        const params2 = xarCompactParamsListCtx(params, bound2, stbl, modCtx, null);
        const rest2 = xarCompactRetRestCtx(tail(args), bound2, stbl, modCtx);
        return cons(sym("lambda"), cons(params2, rest2));
      } else if (al_equal(hn, "cond")) {
        return cons(sym("cond"), xarCompactCondClausesCtx(args, bound, stbl, modCtx, null));
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return cons(
          sym("case"),
          cons(
            xarCompactExprCtx(head(args), bound, stbl, modCtx),
            xarCompactCaseClausesCtx(tail(args), bound, stbl, modCtx, null)
          )
        );
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return cons(
          sym("match"),
          cons(
            xarCompactExprCtx(head(args), bound, stbl, modCtx),
            xarCompactMatchClausesCtx(tail(args), bound, stbl, modCtx, null)
          )
        );
      } else if ((al_equal(hn, "recv-match") && pairp(args))) {
        return cons(sym("recv-match"), xarCompactRecvClausesCtx(args, bound, stbl, modCtx, null));
      } else if (al_truthy(xarStrEq2(hn, "with-arena", "->>"))) {
        return cons(hd, xarCompactExprListCtx(args, bound, stbl, modCtx, null));
      } else if ((al_equal(hn, "make-map") && (args === null))) {
        if ((bound.has("make-map") || bound.has("map"))) {
          return expr;
        } else {
          return [sym("map")];
        }
      } else {
        const ren = (bound.has(hn) ? null : xarCompactRenameBuiltin(hn));
        const nhd = (((!(ren === null)) && (!bound.has(String(ren)))) ? ren : hd);
        return cons(nhd, xarCompactExprListCtx(args, bound, stbl, modCtx, null));
      }
    }
  }
}

/**
 * Convenience wrapper running AST-level compact canonicalization with no symbol-table or module
 * context.
 */
function xarCompactExpr(expr, bound) {
  return xarCompactExprCtx(expr, bound, null, null);
}

/**
 * Canonicalize top-level declarations (`defun`->`def`, `defun-local`->`def-`, `defstruct`->`struct`)
 * with top-level shadow bindings seeded in `top-bound`.
 */
function xarCompactTopFormCtxB(f, topBound, stbl, modCtx) {
  if ((!(pairp(f) && symbolp(head(f)) && al_truthy(xarProperListP(f))))) {
    return xarCompactExprCtx(f, topBound, stbl, modCtx);
  } else {
    const hn = String(head(f));
    const flen = xarProperListLen(f);
    if (((al_equal(hn, "defun") ||
        al_equal(hn, "defun-local") ||
        al_equal(hn, "def") ||
        al_equal(hn, "def-")) &&
      (flen >= 3n) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, _fraw, tps] = xarSplitFnHdr(head(tail(f)));
      const nhd = (al_truthy(xarStrEq2(hn, "defun", "def")) ? sym("def") : sym("def-"));
      const fname = head(tail(f));
      const tpset = ((tps === null) ? null : xarTparamStrsToSet(tps, new Map()));
      const params = head(tail(tail(f)));
      const rest = tail(tail(tail(f)));
      const bound = xarCompactBindParams(params, topBound);
      const params2 = xarCompactParamsListCtx(params, bound, stbl, modCtx, null);
      const rest2 = xarCompactRetRestTp(rest, bound, stbl, tpset, modCtx);
      return cons(nhd, cons(fname, cons(params2, rest2)));
    } else if ((al_equal(hn, "defmacro") && (flen >= 4n) && symbolp(head(tail(f))))) {
      const params = head(tail(tail(f)));
      const body = tail(tail(tail(f)));
      const bound = xarCompactBindParams(params, topBound);
      return cons(
        head(f),
        cons(head(tail(f)), cons(params, xarCompactExprListCtx(body, bound, stbl, modCtx, null)))
      );
    } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return cons(sym("struct"), tail(f));
    } else if ((al_equal(hn, "data") &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return f;
    } else if ((al_equal(hn, "type") &&
      (flen >= 3n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return f;
    } else if (al_truthy(xarStrEq2(hn, "export", "import"))) {
      return f;
    } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const mpfx = stringDowncase(String(head(tail(f))));
      return cons(
        sym("module"),
        cons(
          head(tail(f)),
          xarCompactFormsCtxLoop(tail(tail(f)), topBound, stbl, xarModCtxEmpty(mpfx), null)
        )
      );
    } else {
      return xarCompactExprCtx(f, topBound, stbl, modCtx);
    }
  }
}

/** Canonicalize a top-level declaration without pre-seeded top-level shadow bindings. */
function xarCompactTopFormCtx(f, stbl, modCtx) {
  return xarCompactTopFormCtxB(f, new Map(), stbl, modCtx);
}

/** Convenience wrapper canonicalizing a single top-level form without symbol-table or module context. */
function xarCompactTopForm(f) {
  return xarCompactTopFormCtx(f, null, null);
}

/** Inner loop for `xar-compact-forms-ctx` carrying top-level shadow bindings across forms. */
function xarCompactFormsCtxLoop(forms, topBound, stbl, modCtx, acc) {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const mctx2 = (
      (pairp(f) && symbolp(head(f)) && al_equal(String(head(f)), "import"))
        ? xarModCtxApplyImport(modCtx, f, stbl)
        : modCtx
    );
    return xarCompactFormsCtxLoop(tail(forms), topBound, stbl, mctx2, cons(xarCompactTopFormCtxB(f, topBound, stbl, modCtx), acc));
  }
}

/**
 * Canonicalize a sequence of top-level forms while propagating `(import ...)` context and
 * top-level user definitions (`def`/`defmacro`/`data`/`struct`) for shadow-safe renaming.
 */
function xarCompactFormsCtx(forms, stbl, modCtx, acc) {
  return xarCompactFormsCtxLoop(forms, xarCsCollectTopfns(forms), stbl, modCtx, acc);
}

/** Convenience wrapper canonicalizing a form list without symbol-table or module context. */
function xarCompactForms(forms, acc) {
  return xarCompactFormsCtx(forms, null, null, acc);
}

/**
 * Tail-recursive flat formatter (handles strings with escapes, 'quote, #(vec), dotted pairs)
 * Split a cons chain into its reversed proper elements and dotted tail, stopping before
 * `__xa_vec_lit` tails.
 */
function xarFmtCollectList(cur, acc) {
  if ((pairp(cur) && (!(symbolp(head(cur)) && al_eq(head(cur), sym("__xa_vec_lit")))))) {
    return xarFmtCollectList(tail(cur), cons(head(cur), acc));
  } else {
    return cons(acc, cur);
  }
}

/** Push reversed list elements separated by spaces onto the flat formatter's explicit work stack. */
function xarFmtPushRevElems(relems, stk) {
  if ((relems === null)) {
    return stk;
  } else {
    const nxt = tail(relems);
    const s1 = cons(cons(1n, head(relems)), stk);
    const s2 = ((nxt === null) ? s1 : cons(cons(0n, " "), s1));
    return xarFmtPushRevElems(nxt, s2);
  }
}

/**
 * Tail-recursive stack machine serializing an S-expression onto a single line with escaped strings,
 * `'quote`, `#(vec)`, and dotted pairs.
 */
function xarFmtCompactFlatLoop(stk, out) {
  if ((stk === null)) {
    return bytesConcat(reverse(out));
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const item = tail(top);
    if ((tag === 0n)) {
      return xarFmtCompactFlatLoop(rem, cons(item, out));
    } else if ((item === null)) {
      return xarFmtCompactFlatLoop(rem, cons("nil", out));
    } else if (al_eq(item, true)) {
      return xarFmtCompactFlatLoop(rem, cons("t", out));
    } else if (symbolp(item)) {
      return xarFmtCompactFlatLoop(rem, cons(String(item), out));
    } else if (numberp(item)) {
      return xarFmtCompactFlatLoop(rem, cons(String(item), out));
    } else if (f64p(item)) {
      return xarFmtCompactFlatLoop(rem, cons(String(item), out));
    } else if (stringp(item)) {
      return xarFmtCompactFlatLoop(rem, cons(xarEscapeStr(item), out));
    } else if (vecp(item)) {
      const relems = reverse(xarVecToList(item));
      const s1 = cons(cons(0n, ")"), rem);
      const s2 = xarFmtPushRevElems(relems, s1);
      return xarFmtCompactFlatLoop(s2, cons("#(", out));
    } else if (pairp(item)) {
      if ((symbolp(head(item)) &&
        al_eq(head(item), sym("quote")) &&
        pairp(tail(item)) &&
        (tail(tail(item)) === null))) {
        return xarFmtCompactFlatLoop(cons(cons(1n, head(tail(item))), rem), cons("'", out));
      } else if ((symbolp(head(item)) &&
        al_eq(head(item), sym("__xa_vec_lit")) &&
        al_truthy(xarProperListP(tail(item))))) {
        const relems = reverse(tail(item));
        const s1 = cons(cons(0n, ")"), rem);
        const s2 = xarFmtPushRevElems(relems, s1);
        return xarFmtCompactFlatLoop(s2, cons("#(", out));
      } else if ((symbolp(head(item)) &&
        (al_eq(head(item), sym("fn")) || al_eq(head(item), sym("function"))) &&
        pairp(tail(item)) &&
        (head(tail(item)) === null) &&
        pairp(tail(tail(item))) &&
        (tail(tail(tail(item))) === null))) {
        return xarFmtCompactFlatLoop(cons(
          cons(0n, ("(" + String(head(item)) + " () ")),
          cons(cons(1n, head(tail(tail(item)))), cons(cons(0n, ")"), rem))
        ), out);
      } else {
        const col = xarFmtCollectList(item, null);
        const relems = head(col);
        const tail_2 = tail(col);
        const s1 = cons(cons(0n, ")"), rem);
        const s2 = ((tail_2 === null) ? s1 : cons(cons(0n, " . "), cons(cons(1n, tail_2), s1)));
        const s3 = xarFmtPushRevElems(relems, s2);
        return xarFmtCompactFlatLoop(s3, cons("(", out));
      }
    } else {
      return xarFmtCompactFlatLoop(rem, cons(formatSexp(item), out));
    }
  }
}

/** Format an S-expression as a single flat canonical line. */
function xarFmtCompactFlat(val) {
  return xarFmtCompactFlatLoop([cons(1n, val)], null);
}

/**
 * Prevent single-line collapsing when an empty parameter/binding list (`nil`) must print as `()` via
 * multi-line formatting.
 */
function xarFmtCompactHasEmptyBindlistP(node) {
  if ((pairp(node) && symbolp(head(node)))) {
    const hn = String(head(node));
    if ((al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "defun-local"))) {
      return (pairp(tail(node)) && (pairp(tail(tail(node))) && al_bool((head(tail(tail(node))) === null))));
    } else if ((al_equal(hn, "lambda") ||
      al_equal(hn, "let") ||
      al_equal(hn, "par-let") ||
      al_equal(hn, "let*") ||
      al_equal(hn, "bind") ||
      al_equal(hn, "mv-let"))) {
      return (pairp(tail(node)) && al_bool((head(tail(node)) === null)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Format a parameter or binder list, printing empty `nil` as `()` instead of `nil`. */
function xarFmtCompactParams(ps) {
  if ((ps === null)) {
    return "()";
  } else {
    return xarFmtCompactFlat(ps);
  }
}

/** Format a sequence of indented child forms separated by a precomputed newline-and-padding string. */
function xarFmtCompactItems(items, col, sep, acc) {
  if ((items === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = xarFmtCompactNode(head(items), col);
    return xarFmtCompactItems(tail(items), col, sep, cons(s, cons(sep, acc)));
  }
}

/**
 * Pretty-print a `let`/`let*` binding pair on one line if it fits within column limits, or break
 * before its RHS.
 */
function xarFmtCompactBinding(b, bcol) {
  const bflat = xarFmtCompactFlat(b);
  if (((al_len(bflat) <= 72n) && (al_wrap((bcol + al_len(bflat))) <= 96n))) {
    return bflat;
  } else if ((pairp(b) && al_truthy(xarProperListP(b)) && (xarProperListLen(b) === 2n))) {
    const lhsS = xarFmtCompactFlat(head(b));
    const rhs = head(tail(b));
    const rhsCol = al_wrap((bcol + al_wrap((al_len(lhsS) + 2n))));
    if ((rhsCol <= 60n)) {
      return ("(" + lhsS + " " + xarFmtCompactNode(rhs, rhsCol) + ")");
    } else {
      return ("(" + lhsS + "\n" + xarSpacesLoop(al_wrap((bcol + 2n)), null) + xarFmtCompactNode(rhs, al_wrap((bcol + 2n))) + ")");
    }
  } else {
    return bflat;
  }
}

/** Pretty-print a `let`/`let*` binding list with each binding aligned at the opening binding column. */
function xarFmtCompactBindings(bnds, bcol, first, acc) {
  if ((bnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const bs = xarFmtCompactBinding(head(bnds), bcol);
    const pfx = (al_truthy(first) ? "" : ("\n" + xarSpacesLoop(bcol, null)));
    return xarFmtCompactBindings(tail(bnds), bcol, null, cons(bs, cons(pfx, acc)));
  }
}

/** Pretty-print a `cond`/`case`/`match` clause flat when short, or with indented body lines when long. */
function xarFmtCompactClause(cl, col) {
  const cflat = xarFmtCompactFlat(cl);
  if (((al_len(cflat) <= 72n) && (al_wrap((col + al_len(cflat))) <= 96n))) {
    return cflat;
  } else if ((pairp(cl) && al_truthy(xarProperListP(cl)))) {
    const headS = xarFmtCompactNode(head(cl), al_wrap((col + 1n)));
    const sep = ("\n" + xarSpacesLoop(al_wrap((col + 2n)), null));
    const bodyS = xarFmtCompactItems(tail(cl), al_wrap((col + 2n)), sep, null);
    return ("(" + headS + bodyS + ")");
  } else {
    return cflat;
  }
}

/** Pretty-print a sequence of `cond`/`case`/`match` clauses separated by a newline and indentation. */
function xarFmtCompactClauses(clauses, col, sep, acc) {
  if ((clauses === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const cs = xarFmtCompactClause(head(clauses), col);
    return xarFmtCompactClauses(tail(clauses), col, sep, cons(cs, cons(sep, acc)));
  }
}

/**
 * Pretty-print `def`/`def-`/`defun`/`lambda` keeping name, params, optional `-> RetType`, and
 * capability spec on the header line.
 */
function xarFmtCompactDefun(hn, node, col) {
  const isLam = al_equal(hn, "lambda");
  const params = (al_truthy(isLam) ? head(tail(node)) : head(tail(tail(node))));
  const pstr = xarFmtCompactParams(params);
  const hdr0 = (
    al_truthy(isLam)
      ? ("(lambda " + pstr)
      : ("(" + hn + " " + xarFmtCompactFlat(head(tail(node))) + " " + pstr)
  );
  const rest = (al_truthy(isLam) ? tail(tail(node)) : tail(tail(tail(node))));
  const hasRet = (
    pairp(rest) &&
    (
      symbolp(head(rest)) &&
      (al_eq(head(rest), sym("->")) && (pairp(tail(rest)) && pairp(tail(tail(rest)))))
    )
  );
  const hdr1 = (al_truthy(hasRet) ? (hdr0 + " -> " + xarFmtCompactFlat(head(tail(rest)))) : hdr0);
  const rest1 = (al_truthy(hasRet) ? tail(tail(rest)) : rest);
  const hasCap = (pairp(rest1) ? (al_truthy(xarCapSpecValidP(head(rest1))) ? pairp(tail(rest1)) : null) : null);
  const hdr = (al_truthy(hasCap) ? (hdr1 + " " + xarFmtCompactFlat(head(rest1))) : hdr1);
  const body = (al_truthy(hasCap) ? tail(rest1) : rest1);
  const bcol = al_wrap((col + 2n));
  const sep = ("\n" + xarSpacesLoop(bcol, null));
  return (hdr + xarFmtCompactItems(body, bcol, sep, null) + ")");
}

/** Pretty-print `let`/`par-let`/`let*` with column-aligned bindings and 2-space indented body forms. */
function xarFmtCompactLet(hn, node, col) {
  const bnds = head(tail(node));
  const body = tail(tail(node));
  const bcol = al_wrap((col + (al_equal(hn, "let") ? 6n : (al_equal(hn, "let*") ? 7n : 10n))));
  const bndsS = ((bnds === null) ? "()" : ("(" + xarFmtCompactBindings(bnds, bcol, true, null) + ")"));
  const bodyCol = al_wrap((col + 2n));
  const sep = ("\n" + xarSpacesLoop(bodyCol, null));
  return ("(" + hn + " " + bndsS + xarFmtCompactItems(body, bodyCol, sep, null) + ")");
}

/**
 * Pretty-print `bind`/`mv-let`, keeping short producer expressions on the header line and wrapping
 * long ones.
 */
function xarFmtCompactBind(hn, node, col) {
  const varsS = xarFmtCompactParams(head(tail(node)));
  const prod = head(tail(tail(node)));
  const body = tail(tail(tail(node)));
  const pflat = xarFmtCompactFlat(prod);
  const bcol = al_wrap((col + 2n));
  const sep = ("\n" + xarSpacesLoop(bcol, null));
  const pfxLen = al_wrap((al_len(hn) + al_wrap((al_len(varsS) + 3n))));
  const prodS = (
    ((al_len(pflat) <= 64n) && (al_wrap((col + al_wrap((pfxLen + al_len(pflat))))) <= 96n))
      ? (" " + pflat)
      : (sep + xarFmtCompactNode(prod, bcol))
  );
  return ("(" + hn + " " + varsS + prodS + xarFmtCompactItems(body, bcol, sep, null) + ")");
}

/**
 * Pretty-print `(if test then else)` with the test on the header line and branches indented by 2
 * spaces.
 */
function xarFmtCompactIf(node, col) {
  const tst = head(tail(node));
  const thn = head(tail(tail(node)));
  const elsRest = tail(tail(tail(node)));
  const tflat = xarFmtCompactFlat(tst);
  const tstS = (
    (al_wrap((col + al_wrap((4n + al_len(tflat))))) <= 88n)
      ? tflat
      : xarFmtCompactNode(tst, al_wrap((col + 4n)))
  );
  const bcol = al_wrap((col + 2n));
  const sep = ("\n" + xarSpacesLoop(bcol, null));
  const thnS = (sep + xarFmtCompactNode(thn, bcol));
  const elsS = ((elsRest === null) ? "" : (sep + xarFmtCompactNode(head(elsRest), bcol)));
  return ("(if " + tstS + thnS + elsS + ")");
}

/**
 * Pretty-print any compact S-expression node, keeping forms under 72 chars (and column 96) flat and
 * breaking special forms idiomatically.
 */
function xarFmtCompactNode(node, col) {
  if (((!pairp(node)) || (!al_truthy(xarProperListP(node))))) {
    return xarFmtCompactFlat(node);
  } else {
    const hd = head(node);
    if ((symbolp(hd) &&
      ((al_eq(hd, sym("quote")) && pairp(tail(node)) && (tail(tail(node)) === null)) ||
        al_eq(hd, sym("__xa_vec_lit"))))) {
      return xarFmtCompactFlat(node);
    } else {
      const flat = xarFmtCompactFlat(node);
      const flen = al_len(flat);
      const shortOk = (
        al_bool((flen <= 72n)) &&
        (
          al_bool((al_wrap((col + flen)) <= 96n)) &&
          al_bool((!al_truthy(xarFmtCompactHasEmptyBindlistP(node))))
        )
      );
      if (al_truthy(shortOk)) {
        return flat;
      } else if (symbolp(hd)) {
        const hn = String(hd);
        const len_2 = xarProperListLen(node);
        if (((al_equal(hn, "def") ||
            al_equal(hn, "def-") ||
            al_equal(hn, "defun") ||
            al_equal(hn, "defun-local")) &&
          (len_2 >= 3n))) {
          return xarFmtCompactDefun(hn, node, col);
        } else if ((al_equal(hn, "lambda") && (len_2 >= 2n))) {
          return xarFmtCompactDefun(hn, node, col);
        } else if (((al_equal(hn, "struct") ||
            al_equal(hn, "defstruct") ||
            al_equal(hn, "data") ||
            al_equal(hn, "type")) &&
          (len_2 >= 2n))) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(" + hn + " " + xarFmtCompactFlat(head(tail(node))) + xarFmtCompactItems(tail(tail(node)), bcol, sep, null) + ")");
        } else if ((al_truthy(xarStrEq2(hn, "fn", "function")) && (len_2 === 3n) && (head(tail(node)) === null))) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(" + hn + " ()" + xarFmtCompactItems(tail(tail(node)), bcol, sep, null) + ")");
        } else if (((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*")) &&
          (len_2 >= 2n) &&
          al_truthy(xarProperListP(head(tail(node)))))) {
          return xarFmtCompactLet(hn, node, col);
        } else if ((al_truthy(xarStrEq2(hn, "bind", "mv-let")) && (len_2 >= 3n))) {
          return xarFmtCompactBind(hn, node, col);
        } else if ((al_equal(hn, "if") && ((len_2 === 3n) || (len_2 === 4n)))) {
          return xarFmtCompactIf(node, col);
        } else if (al_equal(hn, "cond")) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(cond" + xarFmtCompactClauses(tail(node), bcol, sep, null) + ")");
        } else if ((al_truthy(xarStrEq2(hn, "case", "match")) && (len_2 >= 2n))) {
          const scrut = head(tail(node));
          const sflat = xarFmtCompactFlat(scrut);
          const scol = al_wrap((col + al_wrap((al_len(hn) + 2n))));
          const scrutS = ((al_wrap((scol + al_len(sflat))) <= 88n) ? sflat : xarFmtCompactNode(scrut, scol));
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(" + hn + " " + scrutS + xarFmtCompactClauses(tail(tail(node)), bcol, sep, null) + ")");
        } else if (al_equal(hn, "progn")) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(progn" + xarFmtCompactItems(tail(node), bcol, sep, null) + ")");
        } else if (al_equal(hn, "with-arena")) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(with-arena" + xarFmtCompactItems(tail(node), bcol, sep, null) + ")");
        } else if ((al_equal(hn, "recv-match") && (len_2 >= 1n))) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(recv-match" + xarFmtCompactClauses(tail(node), bcol, sep, null) + ")");
        } else if ((al_equal(hn, "module") && (len_2 >= 2n))) {
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          return ("(module " + xarFmtCompactFlat(head(tail(node))) + xarFmtCompactItems(tail(tail(node)), bcol, sep, null) + ")");
        } else {
          const args = tail(node);
          const bcol = al_wrap((col + 2n));
          const sep = ("\n" + xarSpacesLoop(bcol, null));
          if ((args === null)) {
            return ("(" + hn + ")");
          } else {
            const a0flat = xarFmtCompactFlat(head(args));
            if ((pairp(tail(args)) &&
              (al_len(a0flat) <= 44n) &&
              (al_wrap((col + al_wrap((al_len(hn) + al_wrap((2n + al_len(a0flat))))))) <= 76n))) {
              return ("(" + hn + " " + a0flat + xarFmtCompactItems(tail(args), bcol, sep, null) + ")");
            } else {
              return ("(" + hn + xarFmtCompactItems(args, bcol, sep, null) + ")");
            }
          }
        }
      } else {
        const hdS = xarFmtCompactNode(hd, al_wrap((col + 1n)));
        const bcol = al_wrap((col + 2n));
        const sep = ("\n" + xarSpacesLoop(bcol, null));
        return ("(" + hdS + xarFmtCompactItems(tail(node), bcol, sep, null) + ")");
      }
    }
  }
}

/**
 * Pretty-print all compacted top-level forms separated by blank lines with optional `; Alien:` source
 * annotations.
 */
function xarFmtCompactTopLoop(rawForms, cmpForms, annotate, acc) {
  if ((cmpForms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const rf = head(rawForms);
    const cf = head(cmpForms);
    const ann = (al_truthy(annotate) ? xarAnnotateLine(rf, "compact") : "");
    const code = xarFmtCompactNode(cf, 0n);
    const tail_2 = ((tail(cmpForms) === null) ? "\n" : "\n\n");
    return xarFmtCompactTopLoop(tail(rawForms), tail(cmpForms), annotate, cons(tail_2, cons(code, cons(ann, acc))));
  }
}

/**
 * Run AST-based compact canonicalization and pretty-printing (used when comments/layout do not need
 * to be preserved).
 */
function xarRenderCompact(forms, _path, opts) {
  const stats = xarPrescan(forms);
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const annotate = ((opts === null) ? null : opts.get("annotate"));
  const cforms = xarCompactFormsCtx(forms, al_at(stats, 7n), new Map(), null);
  const out = xarFmtCompactTopLoop(forms, cforms, annotate, null);
  const lines = xarCountLines(out);
  return [out, df, st, ef, lines];
}

/**
 * Source-preserving, comment-preserving, indentation-preserving lexical-scope-aware rewriter
 * Map exact 1:1 long builtin names to their short Alien aliases as strings for in-place source
 * rewriting.
 */
function xarCsRenameBuiltin(hn) {
  if (al_equal(hn, "string-append")) {
    return "cat";
  } else if (al_equal(hn, "substring")) {
    return "sub";
  } else if (al_equal(hn, "map-get")) {
    return "get";
  } else if (al_equal(hn, "map-get-or")) {
    return "get-or";
  } else if (al_equal(hn, "map-has")) {
    return "has";
  } else if (al_equal(hn, "map-del")) {
    return "del";
  } else {
    return null;
  }
}

/**
 * Collect top-level and inline-module user function names so the source rewriter never renames
 * shadowed builtins.
 * Record generated struct accessor (`S-field`) and updater (`S-with-field`) names in the top-level shadow map.
 */
function xarCsAddStructFields(sn, fnames, acc) {
  if ((fnames === null)) {
    return acc;
  } else {
    const fn = stringDowncase(String(head(fnames)));
    return xarCsAddStructFields(sn, tail(fnames), mapPut(mapPut(acc, (sn + "-" + fn), true), (sn + "-with-" + fn), true));
  }
}

/** Record generated data variant field accessor (`V-field`) names in the top-level shadow map. */
function xarCsAddDataFields(vn, fnames, acc) {
  if ((fnames === null)) {
    return acc;
  } else {
    const fn = stringDowncase(String(head(fnames)));
    return xarCsAddDataFields(vn, tail(fnames), mapPut(acc, (vn + "-" + fn), true));
  }
}

/** Record generated data constructor, predicate (`V-p`), and field accessor names in the top-level shadow map. */
function xarCsAddDataVariants(vs, acc) {
  if ((vs === null)) {
    return acc;
  } else {
    const v = head(vs);
    if (symbolp(v)) {
      const vn = stringDowncase(String(v));
      return xarCsAddDataVariants(tail(vs), mapPut(mapPut(acc, vn, true), (vn + "-p"), true));
    } else if ((pairp(v) && symbolp(head(v)))) {
      const vn = stringDowncase(String(head(v)));
      const __th_1 = true;
      const __th_2 = mapPut(mapPut(acc, vn, true), (vn + "-p"), __th_1);
      const __th_3 = xarCsAddDataFields(vn, xarFieldNamesLoop(tail(v), null), __th_2);
      return xarCsAddDataVariants(tail(vs), __th_3);
    } else {
      return xarCsAddDataVariants(tail(vs), acc);
    }
  }
}

/** Record a list of imported symbol names in the top-level shadow map. */
function xarCsAddSymList(syms, acc) {
  if ((!pairp(syms))) {
    return acc;
  } else {
    const s = head(syms);
    return xarCsAddSymList(tail(syms), (symbolp(s) ? mapPut(acc, stringDowncase(String(s)), true) : acc));
  }
}

/** Collect all top-level and module-nested definition, macro, struct, data, and `:only`-imported names that shadow builtin aliases. */
function xarCsCollectTopfnsLoop(forms, acc) {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      if (((al_eq(head(f), sym("defun")) ||
          al_eq(head(f), sym("def")) ||
          al_eq(head(f), sym("defun-local")) ||
          al_eq(head(f), sym("def-"))) &&
        pairp(tail(f)) &&
        al_truthy(xarFnHdrP(head(tail(f)))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        return xarCsCollectTopfnsLoop(rem, mapPut(acc, stringDowncase(fraw), true));
      } else if ((al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f))))) {
        return xarCsCollectTopfnsLoop(rem, mapPut(acc, stringDowncase(String(head(tail(f)))), true));
      } else if (((al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct"))) && pairp(tail(f)))) {
        const [_ssym, sraw, _tps] = xarSplitTypeHdr(head(tail(f)));
        if ((al_len(sraw) === 0n)) {
          return xarCsCollectTopfnsLoop(rem, acc);
        } else {
          const sn = stringDowncase(sraw);
          const a1 = mapPut(mapPut(mapPut(acc, ("make-" + sn), true), (sn + "-p"), true), (sn + "?"), true);
          const fnames = xarFieldNamesLoop(xarStructFields(f, null), null);
          const a2 = xarCsAddStructFields(sn, fnames, a1);
          return xarCsCollectTopfnsLoop(rem, a2);
        }
      } else if ((al_eq(head(f), sym("data")) && pairp(tail(f)))) {
        const [_dsym, draw, _tps] = xarSplitTypeHdr(head(tail(f)));
        if ((al_len(draw) === 0n)) {
          return xarCsCollectTopfnsLoop(rem, acc);
        } else {
          const dn = stringDowncase(draw);
          const __th_1 = true;
          const __th_2 = mapPut(acc, (dn + "-p"), __th_1);
          const __th_3 = xarCsAddDataVariants(tail(tail(f)), __th_2);
          return xarCsCollectTopfnsLoop(rem, __th_3);
        }
      } else if ((al_eq(head(f), sym("import")) && pairp(tail(f)))) {
        const [hasAl, _alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
        const a1 = (((!al_truthy(hasAl)) && al_truthy(hasOn) && pairp(onlys)) ? xarCsAddSymList(onlys, acc) : acc);
        return xarCsCollectTopfnsLoop(rem, a1);
      } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)) && pairp(tail(tail(f))))) {
        return xarCsCollectTopfnsLoop(rem, xarCsCollectTopfnsLoop(tail(tail(f)), acc));
      } else {
        return xarCsCollectTopfnsLoop(rem, acc);
      }
    } else {
      return xarCsCollectTopfnsLoop(rem, acc);
    }
  }
}

/**
 * Build the set of user-defined top-level function names for shadowing checks in the
 * source-preserving compact rewriter.
 */
function xarCsCollectTopfns(forms) {
  return xarCsCollectTopfnsLoop(forms, new Map());
}

/** Advance past a backslash-escaped string literal during raw-source compact rewriting. */
function xarCsSkipStrEsc(s, idx, n) {
  if ((idx >= n)) {
    return n;
  } else {
    const cc = al_at(s, idx);
    if ((cc === 34n)) {
      return al_wrap((idx + 1n));
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      return xarCsSkipStrEsc(s, al_wrap((idx + 2n)), n);
    } else {
      return xarCsSkipStrEsc(s, al_wrap((idx + 1n)), n);
    }
  }
}

/** Skip over a string literal verbatim so comments and text inside strings are never rewritten. */
function xarCsSkipStr(s, start, n) {
  const q = bytesFindByte(s, start, 34n);
  if ((q < 0n)) {
    return n;
  } else {
    const bs = xarFindBsBefore(s, start, q);
    if ((bs < 0n)) {
      return al_wrap((q + 1n));
    } else {
      return xarCsSkipStrEsc(s, bs, n);
    }
  }
}

/** Decode a |...| pipe-escaped symbol token using Alien's One Reader rules (\n, \t, \r, \x -> x) */
function xarCsBarNameLoop(s, i, end, acc) {
  if ((i >= end)) {
    return bytesConcat(reverse(acc));
  } else if (((al_at(s, i) === 92n) && (al_wrap((i + 1n)) < end))) {
    const e = al_at(s, al_wrap((i + 1n)));
    return xarCsBarNameLoop(s, al_wrap((i + 2n)), end, cons(
      ((e === 110n) ? "\n" : ((e === 116n) ? "\t" : ((e === 114n) ? "\r" : al_sub(s, al_wrap((i + 1n)), al_wrap((i + 2n)))))),
      acc
    ));
  } else {
    return xarCsBarNameLoop(s, al_wrap((i + 1n)), end, cons(al_sub(s, i, al_wrap((i + 1n))), acc));
  }
}

function xarCsBarTokP(s, i, end) {
  return (
    al_bool((al_wrap((end - i)) >= 2n)) &&
    (al_bool((al_at(s, i) === 124n)) && al_bool((al_at(s, al_wrap((end - 1n))) === 124n)))
  );
}

function xarCsDecodeSym(s, i, end) {
  if (al_truthy(xarCsBarTokP(s, i, end))) {
    return stringDowncase(xarCsBarNameLoop(s, al_wrap((i + 1n)), al_wrap((end - 1n)), null));
  } else {
    return stringDowncase(al_sub(s, i, end));
  }
}

/**
 * Return the lowercased identifier name if a raw token can introduce a lexical binding (rejecting
 * numbers, `#`, `.`, `_`, `nil`, `t`).
 */
function xarCsBindableSym(s, i, end) {
  const len_2 = al_wrap((end - i));
  if ((len_2 <= 0n)) {
    return null;
  } else if (al_truthy(xarCsBarTokP(s, i, end))) {
    const low = stringDowncase(xarCsBarNameLoop(s, al_wrap((i + 1n)), al_wrap((end - 1n)), null));
    if (al_equal(low, "_")) {
      return null;
    } else if (al_equal(low, "nil")) {
      return "|nil";
    } else {
      return low;
    }
  } else {
    const c0 = al_at(s, i);
    if (((c0 >= 48n) && (c0 <= 57n))) {
      return null;
    } else if ((c0 === 35n)) {
      return null;
    } else if (((c0 === 45n) &&
      (len_2 > 1n) &&
      al_truthy((() => {
        const c1 = al_at(s, al_wrap((i + 1n)));
        return (al_bool((c1 >= 48n)) && al_bool((c1 <= 57n)));
      })()))) {
      return null;
    } else if (((len_2 === 1n) && ((c0 === 46n) || (c0 === 95n)))) {
      return null;
    } else {
      const low = stringDowncase(al_sub(s, i, end));
      if (al_truthy(xarStrEq2(low, "nil", "t"))) {
        return null;
      } else {
        return low;
      }
    }
  }
}

/** Apply pending reader prefixes ('q, 'qq, 'uq) in source order to parent (fq, qq) -> (values nfq nqq) */
function xarCsApplyPendingLoop(ops, fq, qq) {
  if ((ops === null)) {
    return [fq, qq];
  } else {
    const op = head(ops);
    if ((fq > 0n)) {
      return [1n, qq];
    } else if (al_eq(op, sym("q"))) {
      return [1n, qq];
    } else if (al_eq(op, sym("qq"))) {
      return xarCsApplyPendingLoop(tail(ops), 0n, al_wrap((qq + 1n)));
    } else if (al_eq(op, sym("uq"))) {
      return xarCsApplyPendingLoop(tail(ops), 0n, ((qq > 0n) ? al_wrap((qq - 1n)) : 0n));
    } else {
      return xarCsApplyPendingLoop(tail(ops), fq, qq);
    }
  }
}

function xarCsApplyPending(pending, fq, qq) {
  if ((pending === null)) {
    return [fq, qq];
  } else {
    return xarCsApplyPendingLoop(reverse(pending), fq, qq);
  }
}

/**
 * Increment a parser-stack frame's element index and clear transient `ret-ty` state after consuming
 * one form.
 */
function xarCsBump(fr) {
  const ctx = al_at(fr, 5n);
  return [
    al_at(fr, 0n),
    al_wrap((al_at(fr, 1n) + 1n)),
    al_at(fr, 2n),
    al_at(fr, 3n),
    al_at(fr, 4n),
    (al_eq(ctx, sym("ret-ty")) ? null : ctx),
    al_at(fr, 6n)
  ];
}

/**
 * Pop a completed S-expression frame in the source rewriter and propagate bound variables (`params`,
 * `bnds`, `pat`) into its parent.
 */
function xarCsCloseFrame(stk) {
  if ((stk === null)) {
    return null;
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    if ((rem === null)) {
      return null;
    } else {
      const fk = al_at(fr, 0n);
      const fextra = al_at(fr, 4n);
      const par = head(rem);
      const pk = al_at(par, 0n);
      const pidx = al_wrap((al_at(par, 1n) + 1n));
      const pq = al_at(par, 2n);
      const pbound = al_at(par, 3n);
      const pextra = al_at(par, 4n);
      const pctx = (al_eq(al_at(par, 5n), sym("ret-ty")) ? null : al_at(par, 5n));
      const pqq = al_at(par, 6n);
      const npar = (al_eq(fk, sym("params")) ? (
        al_eq(pk, sym("bind"))
          ? [pk, pidx, pq, pbound, fextra, pctx, pqq]
          : [pk, pidx, pq, fextra, pextra, pctx, pqq]
      ) : (al_eq(fk, sym("param-pair")) ? (
        (al_eq(pk, sym("params")) || al_eq(pk, sym("bnd")))
          ? [pk, pidx, pq, pbound, fextra, pctx, pqq]
          : [pk, pidx, pq, pbound, pextra, pctx, pqq]
      ) : (al_eq(fk, sym("bnd")) ? (al_eq(pk, sym("bnds")) ? [pk, pidx, pq, pbound, fextra, pctx, pqq] : (al_eq(pk, sym("bnds-star")) ? [pk, pidx, pq, fextra, fextra, pctx, pqq] : [pk, pidx, pq, pbound, pextra, pctx, pqq])) : ((al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star"))) ? (
        (al_eq(pk, sym("let")) || al_eq(pk, sym("par-let")) || al_eq(pk, sym("let*")))
          ? [pk, pidx, pq, fextra, pextra, pctx, pqq]
          : [pk, pidx, pq, pbound, pextra, pctx, pqq]
      ) : (al_eq(fk, sym("pat")) ? (al_eq(pk, sym("match-cl")) ? [pk, pidx, pq, fextra, pextra, pctx, pqq] : (al_eq(pk, sym("pat")) ? [pk, pidx, pq, pbound, fextra, pctx, pqq] : [pk, pidx, pq, pbound, pextra, pctx, pqq])) : [pk, pidx, pq, pbound, pextra, pctx, pqq])))));
      return cons(npar, tail(rem));
    }
  }
}

/**
 * Push a context-typed frame (`expr`, `params`, `bnds`, `pat`, `raw`, etc.) on `(` to track lexical
 * scope and quote nesting.
 */
function xarCsPushOpen(stk, pending) {
  if ((stk === null)) {
    const [nfq, nqq] = xarCsApplyPending(pending, 0n, 0n);
    return cons([((nfq > 0n) ? sym("raw") : sym("expr")), 0n, nfq, new Map(), null, null, nqq], null);
  } else {
    const fr = head(stk);
    const fk = al_at(fr, 0n);
    const fidx = al_at(fr, 1n);
    const fq = al_at(fr, 2n);
    const fbound = al_at(fr, 3n);
    const fextra = al_at(fr, 4n);
    const fctx = al_at(fr, 5n);
    const fqq = al_at(fr, 6n);
    const [nfq, nqq] = xarCsApplyPending(pending, fq, fqq);
    const child = (((!(pending === null)) && (nfq > 0n)) ? [sym("raw"), 0n, 1n, fbound, null, null, 0n] : (((pending === null) && al_eq(fk, sym("params"))) ? [sym("param-pair"), 0n, 1n, fbound, fextra, null, 0n] : (((pending === null) && (al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star")))) ? [sym("bnd"), 0n, 0n, fbound, fextra, null, 0n] : (((pending === null) && al_eq(fk, sym("bnd")) && (fidx === 0n)) ? [sym("param-pair"), 0n, 1n, fbound, fextra, null, 0n] : (((pending === null) &&
      al_eq(fk, sym("pat")) &&
      (!(al_eq(fctx, sym("no-bind")))) &&
      (fidx >= 1n)) ? [sym("pat"), 0n, 1n, fbound, fextra, null, 0n] : ((nfq > 0n) ? [sym("raw"), 0n, 1n, fbound, null, null, 0n] : ((nqq > 0n) ? [sym("expr"), 0n, 0n, fbound, null, null, nqq] : ((al_eq(fk, sym("defun")) && (fidx === 1n)) ? [sym("raw"), 0n, 1n, fbound, null, null, 0n] : (((al_eq(fk, sym("defun")) && (fidx === 2n)) ||
      (al_eq(fk, sym("lambda")) && (fidx === 1n)) ||
      (al_eq(fk, sym("bind")) && (fidx === 1n))) ? [sym("params"), 0n, 1n, fbound, fbound, null, 0n] : (((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) && al_eq(fctx, sym("ret-ty"))) ? [sym("raw"), 0n, 1n, fbound, null, null, 0n] : (((al_eq(fk, sym("let")) || al_eq(fk, sym("par-let"))) && (fidx === 1n)) ? [sym("bnds"), 0n, 1n, fbound, fbound, null, 0n] : ((al_eq(fk, sym("let*")) && (fidx === 1n)) ? [sym("bnds-star"), 0n, 1n, fbound, fbound, null, 0n] : ((al_eq(fk, sym("case")) && (fidx >= 2n)) ? [sym("case-cl"), 0n, 0n, fbound, null, null, 0n] : ((al_eq(fk, sym("case-cl")) && (fidx === 0n)) ? [sym("raw"), 0n, 1n, fbound, null, null, 0n] : ((al_eq(fk, sym("match")) && (fidx >= 2n)) ? [sym("match-cl"), 0n, 0n, fbound, null, null, 0n] : ((al_eq(fk, sym("recv-match")) && (fidx >= 1n)) ? [sym("match-cl"), 0n, 0n, fbound, null, null, 0n] : ((al_eq(fk, sym("match-cl")) && (fidx === 0n)) ? [sym("pat"), 0n, 1n, fbound, fbound, null, 0n] : (() => {
      const ebound = ((al_eq(fk, sym("bind")) && (fidx >= 3n)) ? fextra : fbound);
      return [sym("expr"), 0n, 0n, ebound, null, null, 0n];
    })())))))))))))))))));
    return cons(child, stk);
  }
}

/** Flush the unmodified raw-source slice up to the current token and append its canonical replacement. */
function xarCsEmit(src, spanStart, i, rep, out) {
  const out1 = ((spanStart < i) ? cons(al_sub(src, spanStart, i), out) : out);
  return cons(rep, out1);
}

/**
 * Process one raw atom token: update binding frames, track `->` return types, and rewrite unshadowed
 * aliases (`defun`, `mv-let`, `string-append`, etc.).
 */
function xarCsHandleAtom(src, i, end, n, topfns, stk, pending, spanStart, out) {
  if ((stk === null)) {
    return [null, spanStart, out];
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    const fk = al_at(fr, 0n);
    const fidx = al_at(fr, 1n);
    const fq = al_at(fr, 2n);
    const fbound = al_at(fr, 3n);
    const fextra = al_at(fr, 4n);
    const fctx = al_at(fr, 5n);
    const fqq = al_at(fr, 6n);
    const [afq, aqq] = xarCsApplyPending(pending, fq, fqq);
    if ((!(pending === null))) {
      return [cons(xarCsBump(fr), rem), spanStart, out];
    } else if ((afq > 0n)) {
      if ((al_eq(fk, sym("params")) || (al_eq(fk, sym("param-pair")) && (fidx === 0n)))) {
        const nm = xarCsBindableSym(src, i, end);
        if ((nm === null)) {
          return [cons(xarCsBump(fr), rem), spanStart, out];
        } else {
          return [cons([fk, al_wrap((fidx + 1n)), fq, fbound, mapPut(fextra, nm, true), fctx, fqq], rem), spanStart, out];
        }
      } else if ((al_eq(fk, sym("bnds")) || al_eq(fk, sym("bnds-star")))) {
        const nm = xarCsBindableSym(src, i, end);
        if ((nm === null)) {
          return [cons(xarCsBump(fr), rem), spanStart, out];
        } else {
          const nextra = mapPut(fextra, nm, true);
          const nbound = (al_eq(fk, sym("bnds-star")) ? nextra : fbound);
          return [cons([fk, al_wrap((fidx + 1n)), fq, nbound, nextra, fctx, fqq], rem), spanStart, out];
        }
      } else if (al_eq(fk, sym("pat"))) {
        if ((fidx === 0n)) {
          const hn = xarCsDecodeSym(src, i, end);
          const nctx = (
            (al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, ":after"))
              ? sym("no-bind")
              : fctx
          );
          return [cons([fk, 1n, fq, fbound, fextra, nctx, fqq], rem), spanStart, out];
        } else if ((!(al_eq(fctx, sym("no-bind"))))) {
          const nm = xarCsBindableSym(src, i, end);
          if ((nm === null)) {
            return [cons(xarCsBump(fr), rem), spanStart, out];
          } else {
            return [cons([fk, al_wrap((fidx + 1n)), fq, fbound, mapPut(fextra, nm, true), fctx, fqq], rem), spanStart, out];
          }
        } else {
          return [cons(xarCsBump(fr), rem), spanStart, out];
        }
      } else {
        return [cons(xarCsBump(fr), rem), spanStart, out];
      }
    } else if ((aqq > 0n)) {
      if ((al_eq(fk, sym("expr")) && (fidx === 0n))) {
        const hn = xarCsDecodeSym(src, i, end);
        if (al_equal(hn, "quasiquote")) {
          return [cons([sym("qq"), 1n, 0n, fbound, fextra, null, al_wrap((fqq + 1n))], rem), spanStart, out];
        } else if ((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing"))) {
          return [cons([sym("uq"), 1n, 0n, fbound, fextra, null, al_wrap((fqq - 1n))], rem), spanStart, out];
        } else {
          return [cons(xarCsBump(fr), rem), spanStart, out];
        }
      } else {
        return [cons(xarCsBump(fr), rem), spanStart, out];
      }
    } else if ((al_eq(fk, sym("bnd")) && (fidx === 0n))) {
      const nm = xarCsBindableSym(src, i, end);
      if ((nm === null)) {
        return [cons(xarCsBump(fr), rem), spanStart, out];
      } else {
        return [cons([fk, 1n, 0n, fbound, mapPut(fextra, nm, true), fctx, 0n], rem), spanStart, out];
      }
    } else if ((al_eq(fk, sym("match-cl")) && (fidx === 0n))) {
      const nm = xarCsBindableSym(src, i, end);
      if ((nm === null)) {
        return [cons(xarCsBump(fr), rem), spanStart, out];
      } else {
        return [cons([fk, 1n, 0n, mapPut(fbound, nm, true), fextra, fctx, 0n], rem), spanStart, out];
      }
    } else if ((al_eq(fk, sym("case-cl")) && (fidx === 0n))) {
      return [cons(xarCsBump(fr), rem), spanStart, out];
    } else if (((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) && al_eq(fctx, sym("ret-ty")))) {
      return [cons([fk, al_wrap((fidx + 1n)), 0n, fbound, fextra, null, 0n], rem), spanStart, out];
    } else if (((al_eq(fk, sym("defun")) || al_eq(fk, sym("lambda"))) &&
      (fidx === (al_eq(fk, sym("defun")) ? 3n : 2n)))) {
      if (((al_wrap((end - i)) === 2n) &&
        (al_at(src, i) === 45n) &&
        (al_at(src, al_wrap((i + 1n))) === 62n))) {
        return [cons([fk, al_wrap((fidx + 1n)), 0n, fbound, fextra, sym("ret-ty"), 0n], rem), spanStart, out];
      } else {
        return [cons(xarCsBump(fr), rem), spanStart, out];
      }
    } else if ((al_eq(fk, sym("expr")) && (fidx === 0n))) {
      const hn = xarCsDecodeSym(src, i, end);
      const isBar = xarCsBarTokP(src, i, end);
      if ((al_equal(hn, "quote") || al_equal(hn, "export") || al_equal(hn, "import"))) {
        return [cons([fk, 1n, 1n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "quasiquote")) {
        return [cons([sym("qq"), 1n, 0n, fbound, fextra, null, 1n], rem), spanStart, out];
      } else if (al_truthy(xarStrEq2(hn, "defun", "def"))) {
        const nfr = [sym("defun"), 1n, 0n, fbound, fextra, null, 0n];
        if (((!al_truthy(isBar)) && al_equal(hn, "defun"))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, "def", out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      } else if (al_truthy(xarStrEq2(hn, "defun-local", "def-"))) {
        const nfr = [sym("defun"), 1n, 0n, fbound, fextra, null, 0n];
        if (((!al_truthy(isBar)) && al_equal(hn, "defun-local"))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, "def-", out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      } else if (al_equal(hn, "defmacro")) {
        return [cons([sym("defun"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "lambda")) {
        return [cons([sym("lambda"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "let")) {
        return [cons([sym("let"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "par-let")) {
        return [cons([sym("par-let"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "let*")) {
        return [cons([sym("let*"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_truthy(xarStrEq2(hn, "mv-let", "bind"))) {
        const nfr = [sym("bind"), 1n, 0n, fbound, fbound, null, 0n];
        if (((!al_truthy(isBar)) && al_equal(hn, "mv-let"))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, "bind", out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      } else if (al_equal(hn, "case")) {
        return [cons([sym("case"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "match")) {
        return [cons([sym("match"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "recv-match")) {
        return [cons([sym("recv-match"), 1n, 0n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_truthy(xarStrEq2(hn, "defstruct", "struct"))) {
        const nfr = [sym("struct"), 1n, 1n, fbound, fextra, null, 0n];
        if (((!al_truthy(isBar)) && al_equal(hn, "defstruct"))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, "struct", out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      } else if (al_equal(hn, "data")) {
        return [cons([sym("struct"), 1n, 1n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "type")) {
        return [cons([sym("struct"), 1n, 1n, fbound, fextra, null, 0n], rem), spanStart, out];
      } else if (al_equal(hn, "make-map")) {
        const nfr = [sym("expr"), 1n, 0n, fbound, fextra, null, 0n];
        if (((!al_truthy(isBar)) &&
          (!fbound.has("make-map")) &&
          (!topfns.has("make-map")) &&
          (!fbound.has("map")) &&
          (!topfns.has("map")) &&
          al_truthy((() => {
            const nxt = xarSkipWs(src, end, n);
            return (al_bool((nxt < n)) && al_bool((al_at(src, nxt) === 41n)));
          })()))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, "map", out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      } else {
        const nfr = [sym("expr"), 1n, 0n, fbound, fextra, null, 0n];
        const rep = (al_truthy(isBar) ? null : xarCsRenameBuiltin(hn));
        if (((!(rep === null)) &&
          (!fbound.has(hn)) &&
          (!topfns.has(hn)) &&
          (!fbound.has(rep)) &&
          (!topfns.has(rep)))) {
          return [cons(nfr, rem), end, xarCsEmit(src, spanStart, i, rep, out)];
        } else {
          return [cons(nfr, rem), spanStart, out];
        }
      }
    } else {
      return [cons(xarCsBump(fr), rem), spanStart, out];
    }
  }
}

/**
 * Single-pass streaming source rewriter preserving comments, whitespace, and indentation while
 * canonicalizing exact aliases.
 */
function xarCsLoop(src, idx, n, topfns, stk, pending, spanStart, out) {
  const i = xarSkipWs(src, idx, n);
  if ((i >= n)) {
    const finalOut = ((spanStart < n) ? cons(al_sub(src, spanStart, n), out) : out);
    return bytesConcat(reverse(finalOut));
  } else {
    const cc = al_at(src, i);
    if ((cc === 39n)) {
      return xarCsLoop(src, al_wrap((i + 1n)), n, topfns, stk, cons(sym("q"), pending), spanStart, out);
    } else if ((cc === 96n)) {
      return xarCsLoop(src, al_wrap((i + 1n)), n, topfns, stk, cons(sym("qq"), pending), spanStart, out);
    } else if ((cc === 44n)) {
      const nxt = (
        ((al_wrap((i + 1n)) < n) && (al_at(src, al_wrap((i + 1n))) === 64n))
          ? al_wrap((i + 2n))
          : al_wrap((i + 1n))
      );
      return xarCsLoop(src, nxt, n, topfns, stk, cons(sym("uq"), pending), spanStart, out);
    } else if ((cc === 40n)) {
      return xarCsLoop(src, al_wrap((i + 1n)), n, topfns, xarCsPushOpen(stk, pending), null, spanStart, out);
    } else if (((cc === 35n) && (al_wrap((i + 1n)) < n) && (al_at(src, al_wrap((i + 1n))) === 40n))) {
      const b = ((stk === null) ? new Map() : al_at(head(stk), 3n));
      return xarCsLoop(src, al_wrap((i + 2n)), n, topfns, cons([sym("raw"), 0n, 1n, b, null, null, 0n], stk), null, spanStart, out);
    } else if ((cc === 41n)) {
      return xarCsLoop(src, al_wrap((i + 1n)), n, topfns, xarCsCloseFrame(stk), null, spanStart, out);
    } else if ((cc === 34n)) {
      const nidx = xarCsSkipStr(src, al_wrap((i + 1n)), n);
      const nstk = ((stk === null) ? null : cons(xarCsBump(head(stk)), tail(stk)));
      return xarCsLoop(src, nidx, n, topfns, nstk, null, spanStart, out);
    } else {
      const end = xarAtomEnd(src, i, n, al_wrap((i + 1n)));
      const [nstk, nspan, nout] = xarCsHandleAtom(src, i, end, n, topfns, stk, pending, spanStart, out);
      return xarCsLoop(src, end, n, topfns, nstk, null, nspan, nout);
    }
  }
}

/**
 * Entry point rewriting raw Alien source text in place with lexical-scope-aware compact alias
 * canonicalization.
 */
function xarCompactSrcRewrite(src, forms) {
  const n = al_len(src);
  return xarCsLoop(src, xarSkipShebang(src, n), n, xarCsCollectTopfns(forms), null, null, 0n, null);
}

/**
 * Render compact Alien by preserving original layout/comments via `xar-compact-src-rewrite` inside a
 * temporary arena.
 */
function xarRenderCompactSrc(src, forms, _opts) {
  const r = (() => {
    const stats = xarPrescan(forms);
    const out = xarCompactSrcRewrite(src, forms);
    return [out, al_at(stats, 0n), al_at(stats, 1n), al_at(stats, 2n), xarCountLines(out)];
  })();
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Collects every declared ADT variant name (lowercased), descending into module bodies. */
function xarMnormVariants(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else if ((pairp(head(forms)) && symbolp(head(head(forms))) && al_truthy(xarProperListP(head(forms))))) {
    const f = head(forms);
    const hn = stringDowncase(String(head(f)));
    return xarMnormVariants(tail(forms), ((al_equal(hn, "data") && pairp(tail(f))) ? xarMnormVariantNames(tail(tail(f)), acc) : ((al_equal(hn, "module") && pairp(tail(f))) ? xarMnormVariants(tail(tail(f)), acc) : acc)));
  } else {
    return xarMnormVariants(tail(forms), acc);
  }
}

/** Adds the names of a `data` form's variant specs (bare symbols or `(Name fields...)`). */
function xarMnormVariantNames(vs, acc) {
  if ((!pairp(vs))) {
    return acc;
  } else if ((symbolp(head(vs)) && (!(head(vs) === null)))) {
    return xarMnormVariantNames(tail(vs), mapPut(acc, stringDowncase(String(head(vs))), true));
  } else if ((pairp(head(vs)) && symbolp(head(head(vs))) && (!(head(head(vs)) === null)))) {
    return xarMnormVariantNames(tail(vs), mapPut(acc, stringDowncase(String(head(head(vs)))), true));
  } else {
    return xarMnormVariantNames(tail(vs), acc);
  }
}

/** Collects the variables one `or` alternative binds (a nested `or` contributes its first alternative). */
function xarMnormAltVars(pat, vars, acc) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = stringDowncase(String(pat));
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      vars.has(nm) ||
      (stringFind(nm, "/", 0n) >= 0n))) {
      return acc;
    } else {
      return mapPut(acc, nm, true);
    }
  } else if ((pairp(pat) && al_truthy(xarProperListP(pat)) && symbolp(head(pat)))) {
    if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
      return acc;
    } else if (al_eq(head(pat), sym("or"))) {
      if (pairp(tail(pat))) {
        return xarMnormAltVars(head(tail(pat)), vars, acc);
      } else {
        return acc;
      }
    } else {
      return xarMnormAltVarsList(tail(pat), vars, acc);
    }
  } else {
    return acc;
  }
}

/** Folds `xar-mnorm-alt-vars` over the sub-patterns of a compound pattern. */
function xarMnormAltVarsList(pats, vars, acc) {
  if (pairp(pats)) {
    return xarMnormAltVarsList(tail(pats), vars, xarMnormAltVars(head(pats), vars, acc));
  } else {
    return acc;
  }
}

/** Raises the compiler's error for an empty `or` or for `or` alternatives binding different variables, at any depth. */
function xarMnormCheckPat(pat, vars) {
  if ((!(pairp(pat) && al_truthy(xarProperListP(pat)) && symbolp(head(pat))))) {
    return true;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return true;
  } else if (al_eq(head(pat), sym("or"))) {
    if ((tail(pat) === null)) {
      throw new Error("Match error: invalid or-pattern");
    } else {
      const ref = xarMnormAltVars(head(tail(pat)), vars, new Map());
      xarMnormCheckAlts(tail(tail(pat)), vars, ref);
      return xarMnormCheckPats(tail(pat), vars);
    }
  } else {
    return xarMnormCheckPats(tail(pat), vars);
  }
}

/** Checks every sub-pattern of a compound pattern. */
function xarMnormCheckPats(pats, vars) {
  if (pairp(pats)) {
    xarMnormCheckPat(head(pats), vars);
    return xarMnormCheckPats(tail(pats), vars);
  } else {
    return true;
  }
}

/** Compares each remaining `or` alternative's bound-variable set with the first alternative's. */
function xarMnormCheckAlts(alts, vars, ref) {
  if ((alts === null)) {
    return true;
  } else {
    const vs = xarMnormAltVars(head(alts), vars, new Map());
    if (((al_len(vs) === al_len(ref)) && al_truthy(xarMapSameKeysLoop(mapKeys(vs), ref)))) {
      return xarMnormCheckAlts(tail(alts), vars, ref);
    } else {
      throw new Error("Match error: or-pattern alternatives must bind identical variables");
    }
  }
}

/** Returns the ADT constructor an alternative requires (a declared variant name), or nil. */
function xarMnormCtor(pat, vars) {
  if ((symbolp(pat) && (!(pat === null)) && vars.has(stringDowncase(String(pat))))) {
    return stringDowncase(String(pat));
  } else if ((pairp(pat) &&
    symbolp(head(pat)) &&
    (!(head(pat) === null)) &&
    vars.has(stringDowncase(String(head(pat)))))) {
    return stringDowncase(String(head(pat)));
  } else {
    return null;
  }
}

/**
 * Proves two patterns can never match the same value (different constructors, literals or vector arities at some
 * common position); nil means they may overlap.
 */
function xarMnormDisjointP(p1, p2, vars) {
  const c1 = xarMnormCtor(p1, vars);
  const c2 = xarMnormCtor(p2, vars);
  if (((!(c1 === null)) && (!(c2 === null)))) {
    if (al_equal(c1, c2)) {
      return (pairp(p1) ? (pairp(p2) ? xarMnormDisjointListP(tail(p1), tail(p2), vars) : null) : null);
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
    (xarProperListLen(p1) === 3n) &&
    (xarProperListLen(p2) === 3n))) {
    return xarMnormDisjointListP(tail(p1), tail(p2), vars);
  } else if ((pairp(p1) &&
    pairp(p2) &&
    al_eq(head(p1), sym("vec")) &&
    al_eq(head(p2), sym("vec")) &&
    al_truthy(xarProperListP(p1)) &&
    al_truthy(xarProperListP(p2)))) {
    if ((xarProperListLen(p1) === xarProperListLen(p2))) {
      return xarMnormDisjointListP(tail(p1), tail(p2), vars);
    } else {
      return true;
    }
  } else if ((pairp(p1) &&
    pairp(p2) &&
    al_eq(head(p1), sym("list")) &&
    al_eq(head(p2), sym("list")) &&
    al_truthy(xarProperListP(p1)) &&
    al_truthy(xarProperListP(p2)))) {
    if ((xarProperListLen(p1) === xarProperListLen(p2))) {
      return xarMnormDisjointListP(tail(p1), tail(p2), vars);
    } else {
      return true;
    }
  } else if (((al_truthy(xarMnormSeqKindP(p1, sym("list"))) && al_truthy(xarMnormSeqKindP(p2, sym("vec")))) ||
    (al_truthy(xarMnormSeqKindP(p1, sym("vec"))) && al_truthy(xarMnormSeqKindP(p2, sym("list")))))) {
    return true;
  } else {
    return null;
  }
}

/** Classifies a pattern as matching only lists (`cons`/`list`) or only vectors (`vec`), so the two never overlap. */
function xarMnormSeqKindP(p, kind) {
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
function xarMnormDisjointListP(ps1, ps2, vars) {
  if (((!pairp(ps1)) || (!pairp(ps2)))) {
    return null;
  } else if (al_truthy(xarMnormDisjointP(head(ps1), head(ps2), vars))) {
    return true;
  } else {
    return xarMnormDisjointListP(tail(ps1), tail(ps2), vars);
  }
}

/** Tests whether the alternatives of an `or` pattern are pairwise disjoint. */
function xarMnormAltsDisjointP(alts, vars) {
  if ((alts === null)) {
    return true;
  } else if (al_truthy(xarMnormDisjointAllP(head(alts), tail(alts), vars))) {
    return xarMnormAltsDisjointP(tail(alts), vars);
  } else {
    return null;
  }
}

/** Tests whether an alternative is disjoint from every alternative in a list. */
function xarMnormDisjointAllP(p, ps, vars) {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xarMnormDisjointP(p, head(ps), vars))) {
    return xarMnormDisjointAllP(p, tail(ps), vars);
  } else {
    return null;
  }
}

/**
 * Finds a variable-binding `or` the target cannot render faithfully: any in Go (its if-chain drops `or` bindings), a
 * guarded overlapping one in Rust/Erlang (they re-run the guard per alternative, Alien runs it on the first match).
 */
function xarMnormBadOrP(pat, vars, lang, hasg) {
  if ((!(pairp(pat) && al_truthy(xarProperListP(pat)) && symbolp(head(pat))))) {
    return null;
  } else if ((al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
    return null;
  } else if ((al_eq(head(pat), sym("or")) &&
    (al_len(xarMnormAltVars(pat, vars, new Map())) > 0n) &&
    (al_equal(lang, "go") ||
      (al_truthy(hasg) &&
        (al_equal(lang, "rust") || al_equal(lang, "erl")) &&
        (!(al_truthy(xarMnormAltsDisjointP(tail(pat), vars)))))))) {
    return true;
  } else {
    return xarMnormBadOrListP(tail(pat), vars, lang, hasg);
  }
}

/** Tests whether any sub-pattern contains an unsupported binding `or`. */
function xarMnormBadOrListP(pats, vars, lang, hasg) {
  if ((!pairp(pats))) {
    return null;
  } else if (al_truthy(xarMnormBadOrP(head(pats), vars, lang, hasg))) {
    return true;
  } else {
    return xarMnormBadOrListP(tail(pats), vars, lang, hasg);
  }
}

/** Normalizes and validates the clause patterns of a `match`/`recv-match` clause list (`:after` arms kept). */
function xarMnormClauses(cls, vars, lang, racc) {
  if ((cls === null)) {
    return reverse(racc);
  } else if ((!pairp(cls))) {
    return xarRevAppend(racc, cls);
  } else if ((!pairp(head(cls)))) {
    return xarMnormClauses(tail(cls), vars, lang, cons(head(cls), racc));
  } else {
    const cl = head(cls);
    const pat = head(cl);
    const hasg = (
      pairp(tail(cl)) &&
      (
        symbolp(head(tail(cl))) &&
        (
          al_bool((!(head(tail(cl)) === null))) &&
          al_equal(stringDowncase(String(head(tail(cl)))), ":when")
        )
      )
    );
    if ((pairp(pat) && symbolp(head(pat)) && al_equal(stringDowncase(String(head(pat))), ":after"))) {
      return xarMnormClauses(tail(cls), vars, lang, cons(cl, racc));
    } else if ((symbolp(pat) && (!(pat === null)) && al_equal(stringDowncase(String(pat)), "else"))) {
      return xarMnormClauses(tail(cls), vars, lang, cons(cons(sym("_"), tail(cl)), racc));
    } else {
      xarMnormCheckPat(pat, vars);
      if (al_truthy(xarMnormBadOrP(pat, vars, lang, hasg))) {
        throw new Error((
  al_equal(lang, "go")
    ? "Match error: go rendering does not support variable-binding or-patterns"
    : ("Match error: " + lang + " rendering does not support a guarded variable-binding or-pattern" + " with overlapping alternatives")
));
      }
      return xarMnormClauses(tail(cls), vars, lang, cons(cl, racc));
    }
  }
}

/** Normalizes the clause patterns of one `match`/`recv-match` form. */
function xarMnormMatchForm(e, vars, lang) {
  if (al_eq(head(e), sym("recv-match"))) {
    return cons(head(e), xarMnormClauses(tail(e), vars, lang, null));
  } else if (pairp(tail(e))) {
    return cons(head(e), cons(head(tail(e)), xarMnormClauses(tail(tail(e)), vars, lang, null)));
  } else {
    return e;
  }
}

/** Explicit-stack rewriter applying `xar-mnorm-match-form` to every `match`/`recv-match`; quoted data untouched. */
function xarMnormEval(e, vars, lang, kstk) {
  if (((!pairp(e)) ||
    (!al_truthy(xarProperListP(e))) ||
    al_eq(head(e), sym("quote")) ||
    al_eq(head(e), sym("__xa_vec_lit")) ||
    al_eq(head(e), sym("quasiquote")))) {
    return xarMnormCont(e, vars, lang, kstk);
  } else {
    const e2 = (
      (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match")))
        ? xarMnormMatchForm(e, vars, lang)
        : e
    );
    return xarMnormEval(head(e2), vars, lang, cons([null, tail(e2)], kstk));
  }
}

/** Continuation step of `xar-mnorm-eval` rebuilding normalized lists bottom-up. */
function xarMnormCont(val, vars, lang, kstk) {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const done = cons(val, al_at(fr, 0n));
    const todo = al_at(fr, 1n);
    if ((todo === null)) {
      return xarMnormCont(reverse(done), vars, lang, tail(kstk));
    } else {
      return xarMnormEval(head(todo), vars, lang, cons([done, tail(todo)], tail(kstk)));
    }
  }
}

/** Normalizes every match clause pattern of a program before rendering it in `lang`. */
function xarMnormForms(forms, lang) {
  return xarMnormEval(forms, xarMnormVariants(forms, new Map()), lang, null);
}

/**
 * Full rendering pipeline: pre-scan, injective mangling, PascalCase collision fix, banner, body,
 * minimal `al_*` prelude, and UTF-8 byte escaping.
 */
function xarRenderProgramWithCases(forms0, lang, annotate, cases, docmap) {
  const forms = (al_equal(lang, "compact") ? forms0 : xarMnormForms(forms0, lang));
  return xarRenderProgramDispatch(forms, lang, annotate, cases, docmap);
}

/** Dispatches a (normalized) program to the compact, Go, Erlang or shared py/js/ts/rust renderer. */
function xarRenderProgramDispatch(forms, lang, annotate, cases, docmap) {
  if (al_equal(lang, "compact")) {
    return xarRenderCompact(forms, "", (al_truthy(annotate) ? mapPut(new Map(), "annotate", true) : new Map()));
  } else if (al_equal(lang, "go")) {
    return xarRenderGoProgramFull(forms, annotate, cases, docmap);
  } else if (al_equal(lang, "erl")) {
    return xarRenderErlProgramDocs(forms, annotate, cases, docmap);
  } else {
    const r = (() => {
      const stats = xarPrescanWithCases(forms, cases);
      const stbl = xarFixPascalCollisions(mapPut(al_at(stats, 7n), ("__kw_" + lang), xarBuildMangle(forms, lang)));
      const banner0 = xarRenderBanner(stats, lang);
      const body = xarRenderTopLoopEnv(forms, stbl, lang, annotate, xarEnvSeedTopDefs(forms, xarEnvEmptyS(lang, stbl), lang), docmap, "t:", 0n, null);
      const banner = (
        (al_equal(lang, "py") &&
          (!(al_truthy(xarStrContainsP(banner0, "from __future__ import annotations")))) &&
          (stbl.has("__has_type_alias") || al_truthy(xarStrContainsP(body, "Callable["))))
          ? (banner0 + "from __future__ import annotations\n")
          : banner0
      );
      const prelude = xarRenderPrelude(body, lang);
      const out = xarFixBytes(((al_len(body) === 0n) ? banner : (banner + prelude + "\n" + body)), lang);
      return [out, al_at(stats, 0n), al_at(stats, 1n), al_at(stats, 2n), xarCountLines(out)];
    })();
    return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
  }
}

/**
 * Render a parsed program while scanning raw source text first to preserve original type/variant
 * casing and positional docblocks across all rendered target languages.
 */
function xarRenderProgramSrc(src, forms, lang, annotate) {
  const docmap = (al_equal(lang, "compact") ? new Map() : xarScanDocblocks(src));
  return xarRenderProgramWithCases(forms, lang, annotate, xarScanDeclCases(src), docmap);
}

/** Render a parsed program without raw source casing metadata. */
function xarRenderProgram(forms, lang, annotate) {
  return xarRenderProgramWithCases(forms, lang, annotate, new Map(), new Map());
}

/** Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache. */
function xarGoTabsLoop(n, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else if ((n >= 4n)) {
    return xarGoTabsLoop(al_wrap((n - 4n)), cons("\t\t\t\t", acc));
  } else {
    return xarGoTabsLoop(al_wrap((n - 1n)), cons("\t", acc));
  }
}

/** Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6. */
function xarGoIndent(lvl) {
  switch (lvl) {
    case 0n:
    {
      return "";
    }
    case 1n:
    {
      return "\t";
    }
    case 2n:
    {
      return "\t\t";
    }
    case 3n:
    {
      return "\t\t\t";
    }
    case 4n:
    {
      return "\t\t\t\t";
    }
    case 5n:
    {
      return "\t\t\t\t\t";
    }
    case 6n:
    {
      return "\t\t\t\t\t\t";
    }
    default:
    {
      return xarGoTabsLoop(lvl, null);
    }
  }
}

/** Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences. */
function xarGoHexByte(cc) {
  return ("\\x" + xarHexNibble(((cc >> 4n) & 15n)) + xarHexNibble((cc & 15n)));
}

/** Map ASCII control characters, quotes, and backslashes to canonical Go double-quoted string escapes. */
function xarGoEscAscii(cc) {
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
      return xarGoHexByte(cc);
    }
  }
}

/**
 * Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
 * and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
 */
function xarGoEscapeStrLoop(s, i, n, seg, acc) {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(cons("\"", reverse(cons("\"", acc2))));
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      if (((cc === 34n) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarGoEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xarGoEscAscii(cc), acc2));
      } else {
        return xarGoEscapeStrLoop(s, al_wrap((i + 1n)), n, seg, acc);
      }
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarGoEscapeStrLoop(s, al_wrap((i + k)), n, seg, acc);
      } else {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarGoEscapeStrLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xarGoHexByte(cc), acc2));
      }
    }
  }
}

/** Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes. */
function xarGoEscapeStr(s) {
  return xarGoEscapeStrLoop(s, 0n, al_len(s), 0n, null);
}

/**
 * Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
 * (including comments/docblocks/annotations).
 */
function xarGoFixUtf8Loop(s, i, n, seg, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(((n > seg) ? cons(al_sub(s, seg, n), acc) : acc)));
  } else {
    const cc = al_at(s, i);
    if ((cc === 0n)) {
      return xarGoFixUtf8Loop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("?", ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
    } else if ((cc < 128n)) {
      return xarGoFixUtf8Loop(s, al_wrap((i + 1n)), n, seg, acc);
    } else {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarGoFixUtf8Loop(s, al_wrap((i + k)), n, seg, acc);
      } else {
        return xarGoFixUtf8Loop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons("?", ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc)));
      }
    }
  }
}

/** Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations. */
function xarGoFixUtf8(s) {
  return xarGoFixUtf8Loop(s, 0n, al_len(s), 0n, null);
}

/** Return the set of Go reserved keywords that mangled identifiers must avoid colliding with. */
/** @returns {ReadonlyMap<unknown, unknown>} */
function xarGoKwMap() {
  return xarListToSet([
    "break",
    "case",
    "chan",
    "const",
    "continue",
    "default",
    "defer",
    "else",
    "fallthrough",
    "for",
    "func",
    "go",
    "goto",
    "if",
    "import",
    "interface",
    "map",
    "package",
    "range",
    "return",
    "select",
    "struct",
    "switch",
    "type",
    "var"
  ]);
}

/** List all `al*` runtime helper functions that the selective Go prelude can emit on demand. */
/** @returns {XarStrList} */
function xarGoHelperNames() {
  return [
    "alSym",
    "alTruthy",
    "alAnd",
    "alOr",
    "alEq",
    "alEqual",
    "alDiv",
    "alMod",
    "alWrap",
    "alAt",
    "alVecRef",
    "alVecGetOr",
    "alLen",
    "alSub",
    "alInt",
    "alStr",
    "alCat",
    "alCons",
    "alHead",
    "alListHeadOr",
    "alTail",
    "alIsPair",
    "alIsVec",
    "alList",
    "alGet",
    "alMapGetOr",
    "alPut",
    "alHas",
    "alDel",
    "alApply",
    "alAssert",
    "alBigInt",
    "alNaN",
    "alInf",
    "alCatchReturn",
    "alReturnVal",
    "alFuture",
    "alForce",
    "alRecv",
    "alRecvTimeout",
    "alQuasiquote",
    "alUnquote",
    "alUnquoteSplice",
    "alValues"
  ];
}

/** Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow. */
/** @returns {XarStrSet} */
function xarGoInternalNames() {
  return xarListToSet(xarAppendFast([
    "AlSym",
    "AlPid",
    "AlPair",
    "any",
    "bool",
    "byte",
    "comparable",
    "complex64",
    "complex128",
    "error",
    "float32",
    "float64",
    "int",
    "int8",
    "int16",
    "int32",
    "int64",
    "rune",
    "string",
    "uint",
    "uint8",
    "uint16",
    "uint32",
    "uint64",
    "uintptr",
    "true",
    "false",
    "iota",
    "nil",
    "append",
    "cap",
    "clear",
    "close",
    "complex",
    "copy",
    "delete",
    "imag",
    "len",
    "make",
    "max",
    "min",
    "new",
    "panic",
    "print",
    "println",
    "real",
    "recover"
  ], xarGoHelperNames()));
}

/** Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers. */
function xarGoSanSpecial(cc) {
  switch (cc) {
    case 63n:
    {
      return "P";
    }
    case 33n:
    {
      return "Bang";
    }
    case 35n:
    {
      return "Hash";
    }
    case 43n:
    {
      return "Plus";
    }
    case 42n:
    {
      return "Star";
    }
    case 47n:
    {
      return "Div";
    }
    case 60n:
    {
      return "Lt";
    }
    case 62n:
    {
      return "Gt";
    }
    case 61n:
    {
      return "Eq";
    }
    case 46n:
    {
      return "Dot";
    }
    case 58n:
    {
      return "_";
    }
    default:
    {
      return "_";
    }
  }
}

/** Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`. */
function xarGoSanLoop(s, i, n, capNext, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      const tok = ((acc === null) ? "to" : "To");
      return xarGoSanLoop(s, al_wrap((i + 2n)), n, true, cons(tok, acc));
    } else if ((cc === 45n)) {
      return xarGoSanLoop(s, al_wrap((i + 1n)), n, al_bool((!(acc === null))), ((acc === null) ? cons("_", acc) : acc));
    } else if (al_truthy(xarIsAlnumOrUnder(cc))) {
      const ch = ((al_truthy(capNext) && (cc >= 97n) && (cc <= 122n)) ? xarCapCc(cc) : bytesByte(cc));
      return xarGoSanLoop(s, al_wrap((i + 1n)), n, null, cons(ch, acc));
    } else {
      return xarGoSanLoop(s, al_wrap((i + 1n)), n, null, cons(xarGoSanSpecial(cc), acc));
    }
  }
}

/** Check whether every byte of a Go identifier candidate is `_` so non-wildcard symbols never collapse to `_`. */
function xarGoAllUnderP(s, i, n) {
  if ((i >= n)) {
    return true;
  } else if ((al_at(s, i) === 95n)) {
    return xarGoAllUnderP(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions. */
function xarGoFixHead(s, kw) {
  const s1 = (((al_len(s) === 0n) || al_truthy(xarGoAllUnderP(s, 0n, al_len(s)))) ? "v_" : s);
  const c0 = al_at(s1, 0n);
  const s2 = (((c0 >= 48n) && (c0 <= 57n)) ? ("_" + s1) : s1);
  if (kw.has(s2)) {
    return (s2 + "_");
  } else {
    return s2;
  }
}

/** Sanitize each dot-separated segment of an Alien module path for Go selector formatting. */
function xarGoFmtModSegs(segs, kw, acc) {
  if ((segs === null)) {
    return reverse(acc);
  } else {
    return xarGoFmtModSegs(tail(segs), kw, cons(xarGoSanitizeIdent(head(segs), kw), acc));
  }
}

/** Format a dotted Alien module path as a dot-joined sequence of sanitized Go identifiers. */
function xarGoFmtModPath(modraw, kw) {
  const segs = xarSplitDotLoop(modraw, 0n, al_len(modraw), 0n, null);
  const fsegs = xarGoFmtModSegs(segs, kw, null);
  return stringJoin(fsegs, ".");
}

/** Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid. */
function xarGoSanitizeIdentBase(raw, kw) {
  if (al_equal(raw, "_")) {
    return "_";
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && al_truthy(xarQualPrefixOk(al_sub(raw, 0n, sl), kw)))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem = al_sub(raw, al_wrap((sl + 1n)), n);
      return (xarGoFmtModPath(pfx, kw) + "." + xarGoSanitizeIdent(mem, kw));
    } else {
      return xarGoFixHead(xarGoSanLoop(raw, 0n, n, null, null), kw);
    }
  }
}

/** Look up the injective mangled Go identifier for a symbol, falling back to base sanitization when uncollided. */
function xarGoSanitizeIdent(raw, kw) {
  if (al_equal(raw, "_")) {
    return "_";
  } else if ((!(kw.get(("mg: " + raw)) === null))) {
    return kw.get(("mg: " + raw));
  } else {
    return xarGoSanitizeIdentBase(raw, kw);
  }
}

/** Convert a raw Alien name to a keyword-safe PascalCase Go identifier for types and generic parameters. */
function xarGoPascalIdent(raw, kw) {
  const base = xarPascalLoop(raw, 0n, al_len(raw), true, null);
  return xarGoFixHead(base, kw);
}

/** Uppercase an ASCII leading lowercase letter so Go struct fields are exported. */
function xarGoUcfirst(s) {
  if ((al_len(s) === 0n)) {
    return "_";
  } else {
    const c0 = al_at(s, 0n);
    if (((c0 >= 97n) && (c0 <= 122n))) {
      return (bytesByte(al_wrap((c0 - 32n))) + al_sub(s, 1n, al_len(s)));
    } else {
      return s;
    }
  }
}

/** Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier. */
function xarGoFieldName(raw, kw) {
  const base = xarGoSanitizeIdent(raw, kw);
  if (al_equal(base, "_")) {
    return "_";
  } else {
    return xarGoFixHead(xarGoUcfirst(base), kw);
  }
}

/** Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names. */
function xarGoUserDefsLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarGoUserDefsLoop(rest, acc);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      pairp(tail(f)) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarGoUserDefsLoop(rest, mapPut(acc, fraw, true));
    } else if ((al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f))))) {
      return xarGoUserDefsLoop(rest, mapPut(acc, String(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarGoUserDefsLoop(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarGoUserDefsLoop(rest, acc);
    }
  }
}

/** Precompute the set of base Go identifiers in a program so collision suffixes never clash with existing symbols. */
function xarGoMangleBases(names, kw, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xarGoMangleBases(tail(names), kw, mapPut(acc, xarGoSanitizeIdentBase(head(names), kw), true));
  }
}

/** Assign unique Go identifiers across all symbols, suffixing collisions while allowing unshadowed internal references. */
function xarGoMangleAssign(names, kw, bases, taken, ov, udefs) {
  if ((names === null)) {
    return [taken, ov];
  } else {
    const raw = head(names);
    const b = xarGoSanitizeIdentBase(raw, kw);
    const ownerOk = (al_equal(taken.get(b), sym("internal")) && al_bool((udefs.get(raw) === null)));
    if ((al_equal(raw, "_") || (!taken.has(b)) || al_truthy(ownerOk))) {
      return xarGoMangleAssign(tail(names), kw, bases, mapPut(taken, b, raw), ov, udefs);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarGoMangleAssign(tail(names), kw, bases, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), udefs);
    }
  }
}

/** Build the per-program Go keyword and injective mangling map preventing symbol, builtin, and helper collisions. */
function xarGoBuildMangle(forms) {
  const kw00 = mapPut(xarGoKwMap(), "qm-on", true);
  const kw0 = xarMergeMap(kw00, xarQualModsLoop(forms, new Map()));
  const names = xarCollectSymsLoop([forms], new Map(), null);
  const bases = xarGoMangleBases(names, kw0, new Map());
  const udefs = xarGoUserDefsLoop(forms, new Map());
  const inames = xarGoInternalNames();
  const res0 = mapPut(xarListToSet(xarGoHelperNames()), "_", true);
  const taken0 = xarMarkInternal(mapKeys(inames), res0);
  const kw1 = xarMangleMarksPfx(mapKeys(inames), "int: ", kw0);
  const [taken, ov] = xarGoMangleAssign(names, kw0, bases, taken0, new Map(), udefs);
  return xarMangleMarks(mapKeys(taken), xarMergeMap(kw1, ov));
}

/** Fetch the prebuilt Go mangling/keyword table from the symbol table, falling back to the base keyword set. */
function xarGoStblKw(stbl) {
  const k = ((stbl === null) ? null : stbl.get("__kw_go"));
  if ((k === null)) {
    return xarGoKwMap();
  } else {
    return k;
  }
}

/** Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause. */
function xarGoDetectSoleMod(forms) {
  if ((pairp(forms) &&
    (tail(forms) === null) &&
    pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(String(head(head(forms))), "module") &&
    pairp(tail(head(forms))) &&
    symbolp(head(tail(head(forms)))))) {
    return stringDowncase(String(head(tail(head(forms)))));
  } else {
    return null;
  }
}

/** Return the final segment of a dot-split module name list. */
function xarGoLastDotSeg(segs) {
  if ((tail(segs) === null)) {
    return head(segs);
  } else {
    return xarGoLastDotSeg(tail(segs));
  }
}

/** Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name. */
function xarGoPkgCleanLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc >= 97n) && (cc <= 122n))) {
      return xarGoPkgCleanLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(cc), acc));
    } else if (((cc >= 65n) && (cc <= 90n))) {
      return xarGoPkgCleanLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(al_wrap((cc + 32n))), acc));
    } else if (((cc >= 48n) && (cc <= 57n))) {
      return xarGoPkgCleanLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(cc), acc));
    } else if (((cc === 95n) || (cc === 45n))) {
      return xarGoPkgCleanLoop(s, al_wrap((i + 1n)), n, cons("_", acc));
    } else {
      return xarGoPkgCleanLoop(s, al_wrap((i + 1n)), n, acc);
    }
  }
}

/** Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid. */
function xarGoPkgName(soleMod, kw) {
  if ((soleMod === null)) {
    return "alien";
  } else {
    const segs = xarSplitDotLoop(soleMod, 0n, al_len(soleMod), 0n, null);
    const last = xarGoLastDotSeg(segs);
    const clean = xarGoPkgCleanLoop(last, 0n, al_len(last), null);
    if (((al_len(clean) === 0n) ||
      al_equal(clean, "_") ||
      ((al_at(clean, 0n) >= 48n) && (al_at(clean, 0n) <= 57n)) ||
      kw.has(clean))) {
      return "alien";
    } else {
      return clean;
    }
  }
}

/** Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes. */
function xarGoSoleModP(mlow, stbl) {
  return (
    al_bool((!(mlow === null))) &&
    (al_bool((!(stbl === null))) && al_equal(mlow, stbl.get("__go_sole_mod")))
  );
}

/** Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes. */
function xarGoModFlatSegs(segs, kw, acc) {
  if ((segs === null)) {
    return stringJoin(reverse(acc), "_");
  } else {
    return xarGoModFlatSegs(tail(segs), kw, cons(xarGoSanitizeIdent(head(segs), kw), acc));
  }
}

/** Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module. */
function xarGoModFlatPfx(mlow, kw) {
  return xarGoModFlatSegs(xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null), kw, null);
}

/** Concatenate PascalCase segments of a module path for flattened Go type prefixes. */
function xarGoModPascalSegs(segs, kw, acc) {
  if ((segs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarGoModPascalSegs(tail(segs), kw, cons(xarGoPascalIdent(head(segs), kw), acc));
  }
}

/** Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module. */
function xarGoModPascalPfx(mlow, kw) {
  return xarGoModPascalSegs(xarSplitDotLoop(mlow, 0n, al_len(mlow), 0n, null), kw, null);
}

/** Create a fresh Go lexical scope environment backed by the symbol table's mangling map. */
function xarGoEnvEmpty(stbl) {
  return [new Map(), new Map(), xarGoStblKw(stbl), null, new Map(), new Map()];
}

/** Allocate a collision-free Go local variable name, appending numeric suffixes when shadowing an in-scope or internal name. */
function xarGoEnvAlloc(rawSym, env) {
  const raw = (symbolp(rawSym) ? String(rawSym) : "_v");
  const kw = xarEnvKw(env);
  const base = xarGoSanitizeIdent(raw, kw);
  const rmap = xarEnvRmap(env);
  const used = xarEnvUsed(env);
  const needFresh = (al_bool(used.has(base)) || al_bool(kw.has(("int: " + base))));
  const chosen = (al_truthy(needFresh) ? xarEnvFreshLoop(base, 2n, used, kw) : base);
  const nrmap = mapPut(rmap, raw, chosen);
  const nused = mapPut(used, chosen, true);
  return [chosen, [nrmap, nused, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)]];
}

/** Allocate a fresh Go local variable name while keeping `_` intact as Go's blank identifier. */
function xarGoEnvAllocWild(rawSym, env) {
  const raw = (symbolp(rawSym) ? String(rawSym) : "_");
  if (al_equal(raw, "_")) {
    return ["_", env];
  } else {
    return xarGoEnvAlloc(rawSym, env);
  }
}

/** Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing. */
function xarGoLookupPascal(raw, env, stbl, kw) {
  const [tmod, mem] = xarResolveModSym(raw, true, env, stbl);
  if ((!(tmod === null))) {
    const qlow = (tmod + "/" + stringDowncase(mem));
    const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + qlow)));
    const mbase = ((hit === null) ? xarPascalLoop(mem, 0n, al_len(mem), true, null) : hit);
    if (al_truthy(xarGoSoleModP(tmod, stbl))) {
      return xarGoFixHead(mbase, kw);
    } else {
      return xarGoFixHead((xarGoModPascalPfx(tmod, kw) + "__" + mbase), kw);
    }
  } else {
    const n = al_len(raw);
    const sl = (
      (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
        ? -1n
        : xarLastSlashLoop(raw, 0n, n, -1n)
    );
    if (((sl > 0n) && (al_wrap((sl + 1n)) < n))) {
      const pfx = al_sub(raw, 0n, sl);
      const mem_2 = al_sub(raw, al_wrap((sl + 1n)), n);
      const low = stringDowncase(raw);
      const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
      const mbase = ((hit === null) ? xarPascalLoop(mem_2, 0n, al_len(mem_2), true, null) : hit);
      return (xarGoFmtModPath(pfx, kw) + "." + xarGoFixHead(mbase, kw));
    } else {
      const low = stringDowncase(raw);
      const hit = ((stbl === null) ? null : stbl.get(("__pascal_" + low)));
      const base = ((hit === null) ? xarPascalLoop(raw, 0n, al_len(raw), true, null) : hit);
      return xarGoFixHead(base, kw);
    }
  }
}

/** Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order. */
function xarGoEnvLookup(raw, env, stbl) {
  const hit = xarEnvRmap(env).get(raw);
  if (al_truthy(hit)) {
    return hit;
  } else {
    const kw = xarEnvKw(env);
    const [tmod, mem] = xarResolveModSym(raw, null, env, stbl);
    if ((!(tmod === null))) {
      if (al_truthy(xarGoSoleModP(tmod, stbl))) {
        return xarGoSanitizeIdent(mem, kw);
      } else {
        return xarGoFixHead((xarGoModFlatPfx(tmod, kw) + "__" + xarGoSanitizeIdent(mem, kw)), kw);
      }
    } else {
      return xarGoSanitizeIdent(raw, kw);
    }
  }
}

/** Mark sanitized imported symbol names as used in the Go scope environment to prevent local shadowing collisions. */
function xarGoAddUsedIdents(ks, kw, used) {
  if ((ks === null)) {
    return used;
  } else {
    return xarGoAddUsedIdents(tail(ks), kw, mapPut(used, xarGoSanitizeIdent(head(ks), kw), true));
  }
}

/** Update Go scope aliases, unqualified imports, and reserved names from an `(import ...)` form. */
function xarGoEnvApplyImport(env, f, stbl) {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(String(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(String(alias)) : tm);
    const al0 = xarEnvAliases(env);
    const al1 = mapPut(((al0 === null) ? new Map() : al0), apfx, tm);
    const uq0 = (() => {
      const m = xarEnvUnqual(env);
      if ((m === null)) {
        return new Map();
      } else {
        return m;
      }
    })();
    const uq1 = ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys))) ? xarEnvAddOnly(uq0, tm, onlys) : (al_truthy(hasAl) ? uq0 : (() => {
      const expAll = ((stbl === null) ? null : stbl.get(("__mod_exp_all_" + tm)));
      const exps = ((stbl === null) ? null : stbl.get(("__mod_exps_" + tm)));
      if (((!al_truthy(expAll)) && (!(exps === null)))) {
        return xarEnvAddKeys(uq0, tm, mapKeys(exps));
      } else {
        const defs = ((stbl === null) ? null : stbl.get(("__mod_defs_" + tm)));
        if ((defs === null)) {
          return uq0;
        } else {
          return xarEnvAddKeys(uq0, tm, mapKeys(defs));
        }
      }
    })()));
    const kw = xarEnvKw(env);
    const u1 = xarGoAddUsedIdents(mapKeys(uq1), kw, xarEnvUsed(env));
    const u2 = mapPut(u1, xarGoSanitizeIdent(apfx, kw), true);
    return xarEnvWithMod(xarEnvWithUsed(env, u2), xarEnvCurmod(env), al1, uq1);
  }
}

/** Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them. */
function xarGoCollectModFlatDefs(forms, kw, mlow, stbl, used) {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("defun-local")) ||
            al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("def-"))) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      const baseFn = xarGoSanitizeIdent(fraw, kw);
      const flatFn = (
        al_truthy(xarGoSoleModP(mlow, stbl))
          ? baseFn
          : xarGoFixHead((xarGoModFlatPfx(mlow, kw) + "__" + baseFn), kw)
      );
      return xarGoCollectModFlatDefs(rem, kw, mlow, stbl, mapPut(used, flatFn, true));
    } else {
      return xarGoCollectModFlatDefs(rem, kw, mlow, stbl, used);
    }
  }
}

/** Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies. */
function xarGoCollectTopDefs(forms, kw, curmod, stbl, used) {
  if ((forms === null)) {
    return used;
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarGoCollectTopDefs(rem, kw, curmod, stbl, used);
    } else {
      const hn = String(head(f));
      const flen = xarProperListLen(f);
      if (((flen >= 3n) &&
        (((al_equal(hn, "defun") ||
              al_equal(hn, "defun-local") ||
              al_equal(hn, "def") ||
              al_equal(hn, "def-")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
        const baseFn = xarGoSanitizeIdent(fraw, kw);
        const u1 = mapPut(used, baseFn, true);
        const u2 = (
          ((!(curmod === null)) && (!(al_truthy(xarGoSoleModP(curmod, stbl)))))
            ? mapPut(u1, xarGoFixHead((xarGoModFlatPfx(curmod, kw) + "__" + baseFn), kw), true)
            : u1
        );
        return xarGoCollectTopDefs(rem, kw, curmod, stbl, u2);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mlow = stringDowncase(String(head(tail(f))));
        const u1 = xarGoCollectModFlatDefs(tail(tail(f)), kw, mlow, stbl, used);
        return xarGoCollectTopDefs(rem, kw, curmod, stbl, u1);
      } else {
        return xarGoCollectTopDefs(rem, kw, curmod, stbl, used);
      }
    }
  }
}

/** Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope. */
function xarGoSeedDefNames(forms, rmap, kw, curmod, stbl) {
  if ((forms === null)) {
    return rmap;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (xarProperListLen(f) >= 3n) &&
      (((al_eq(head(f), sym("def")) ||
            al_eq(head(f), sym("defun")) ||
            al_eq(head(f), sym("def-")) ||
            al_eq(head(f), sym("defun-local"))) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f))))))) {
      const [_fsym, raw, _tps] = xarSplitFnHdr(head(tail(f)));
      const base = xarGoSanitizeIdent(raw, kw);
      const nm = (
        ((!(curmod === null)) && (!(al_truthy(xarGoSoleModP(curmod, stbl)))))
          ? xarGoFixHead((xarGoModFlatPfx(curmod, kw) + "__" + base), kw)
          : base
      );
      return xarGoSeedDefNames(tail(forms), mapPut(rmap, raw, nm), kw, curmod, stbl);
    } else {
      return xarGoSeedDefNames(tail(forms), rmap, kw, curmod, stbl);
    }
  }
}

/** Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering. */
function xarGoEnvSeedTopDefs(forms, env, stbl) {
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const u1 = xarGoCollectTopDefs(forms, kw, cm, stbl, xarEnvUsed(env));
  const rm = xarGoSeedDefNames(forms, xarEnvRmap(env), kw, cm, stbl);
  return [rm, u1, kw, cm, xarEnvAliases(env), xarEnvUnqual(env)];
}

/** Translate a list of Alien type expressions into Go type strings while respecting generic type parameters in scope. */
function xarGoRenderTypeList(tys, kw, env, stbl, tpset, acc) {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarGoRenderTypeList(tail(tys), kw, env, stbl, tpset, cons(xarGoRenderTypeTp(head(tys), kw, env, stbl, tpset), acc));
  }
}

/** Translate an Alien gradual type (primitives, slices, maps, pairs, funcs, generic ADTs) into Go type syntax. */
function xarGoRenderTypeTp(ty, kw, env, stbl, tpset) {
  const effTp = xarEffTpset(tpset, stbl);
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(String(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(String(ty), 1n, al_len(String(ty))) : String(ty));
    if (((!(effTp === null)) && effTp.has(nm))) {
      const hit = effTp.get(nm);
      if (stringp(hit)) {
        return hit;
      } else {
        return xarGoPascalIdent(nm, kw);
      }
    } else if ((al_equal(nm, "i64") || al_equal(nm, "int") || al_equal(nm, "fixnum"))) {
      return "int64";
    } else if (al_truthy(xarStrEq2(nm, "f64", "float"))) {
      return "float64";
    } else if (al_truthy(xarStrEq2(nm, "bool", "boolean"))) {
      return "bool";
    } else if ((al_equal(nm, "str") || al_equal(nm, "string") || al_equal(nm, "slice"))) {
      return "string";
    } else if (al_truthy(xarStrEq2(nm, "sym", "symbol"))) {
      return "AlSym";
    } else if (al_equal(nm, "f64-vec")) {
      return "[]float64";
    } else if (al_equal(nm, "i64-vec")) {
      return "[]int64";
    } else if (al_equal(nm, "f32-vec")) {
      return "[]float32";
    } else if (al_equal(nm, "i32-vec")) {
      return "[]int32";
    } else if (al_equal(nm, "u8-vec")) {
      return "[]uint8";
    } else if (al_equal(nm, "pid")) {
      return "AlPid";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return "any";
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return "[]any";
    } else if (al_equal(nm, "map")) {
      return "map[any]any";
    } else if (al_equal(nm, "pair")) {
      return "AlPair";
    } else {
      return xarGoLookupPascal(rawSym, env, stbl, kw);
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const elem = (pairp(args) ? xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) : "any");
      return ("[]" + elem);
    } else if (al_equal(hn, "map")) {
      const kt = (pairp(args) ? xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) : "any");
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarGoRenderTypeTp(head(tail(args)), kw, env, stbl, tpset)
          : "any"
      );
      return ("map[" + kt + "]" + vt);
    } else if (al_equal(hn, "pair")) {
      const at = (pairp(args) ? xarGoRenderTypeTp(head(args), kw, env, stbl, tpset) : "any");
      const bt = (
        (pairp(args) && pairp(tail(args)))
          ? xarGoRenderTypeTp(head(tail(args)), kw, env, stbl, tpset)
          : "any"
      );
      return ("struct{ Head " + at + "; Tail " + bt + " }");
    } else if (al_equal(hn, "values")) {
      return "[]any";
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const ps = (
        (pairp(args) && al_truthy(xarProperListP(head(args))))
          ? xarGoRenderTypeList(head(args), kw, env, stbl, tpset, null)
          : null
      );
      const rt = (
        (pairp(args) && pairp(tail(args)))
          ? xarGoRenderRetTypeTp(head(tail(args)), kw, env, stbl, tpset)
          : "any"
      );
      if ((al_len(rt) === 0n)) {
        return ("func(" + stringJoin(ps, ", ") + ")");
      } else {
        return ("func(" + stringJoin(ps, ", ") + ") " + rt);
      }
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarGoRenderTypeTp(head(args), kw, env, stbl, tpset);
      } else {
        return "any";
      }
    } else {
      const cname = xarGoLookupPascal(String(head(ty)), env, stbl, kw);
      const ts = xarGoRenderTypeList(args, kw, env, stbl, effTp, null);
      if ((ts === null)) {
        return cname;
      } else {
        return (cname + "[" + stringJoin(ts, ", ") + "]");
      }
    }
  } else {
    return "any";
  }
}

/** Translate an Alien type expression into Go syntax without active generic type parameters. */
function xarGoRenderType(ty, kw, env, stbl) {
  return xarGoRenderTypeTp(ty, kw, env, stbl, null);
}

/** Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax. */
function xarGoRenderRetTypeTp(ty, kw, env, stbl, tpset) {
  if ((pairp(ty) && symbolp(head(ty)) && al_equal(stringDowncase(String(head(ty))), "values"))) {
    const ts = xarGoRenderTypeList(tail(ty), kw, env, stbl, tpset, null);
    const n = xarProperListLen(ts);
    if ((n === 0n)) {
      return "";
    } else if ((n === 1n)) {
      return head(ts);
    } else {
      return ("(" + stringJoin(ts, ", ") + ")");
    }
  } else {
    return xarGoRenderTypeTp(ty, kw, env, stbl, tpset);
  }
}

/** Format a Go function return type without active generic type parameters. */
function xarGoRenderRetType(ty, kw, env, stbl) {
  return xarGoRenderRetTypeTp(ty, kw, env, stbl, null);
}

/** Check whether a return type annotation is a multi-value `(values ...)` of arity >= 2 for native Go multi-return. */
function xarGoMultiRetTyP(ty) {
  return (
    pairp(ty) &&
    (
      symbolp(head(ty)) &&
      (
        al_equal(stringDowncase(String(head(ty))), "values") &&
        al_bool((xarProperListLen(tail(ty)) >= 2n))
      )
    )
  );
}

/** Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions. */
function xarGoAnyTuple(n, acc) {
  if ((n <= 0n)) {
    return ("(" + stringJoin(acc, ", ") + ")");
  } else {
    return xarGoAnyTuple(al_wrap((n - 1n)), cons("any", acc));
  }
}

/** Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return. */
function xarGoExprValuesArity(e) {
  if ((!(pairp(e) && symbolp(head(e))))) {
    return 0n;
  } else {
    const hn = String(head(e));
    const args = tail(e);
    if (al_equal(hn, "values")) {
      const k = xarProperListLen(args);
      if ((k >= 2n)) {
        return k;
      } else {
        return 0n;
      }
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
      if ((pairp(args) && pairp(tail(args)))) {
        return xarGoBodyValuesArity(tail(args));
      } else {
        return 0n;
      }
    } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
      if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
        return xarGoBodyValuesArity(tail(tail(args)));
      } else {
        return 0n;
      }
    } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
      return xarGoBodyValuesArity(args);
    } else if ((al_equal(hn, "if") && (xarProperListLen(args) >= 2n))) {
      const a1 = xarGoExprValuesArity(head(tail(args)));
      if ((a1 >= 2n)) {
        return a1;
      } else if (pairp(tail(tail(args)))) {
        return xarGoExprValuesArity(head(tail(tail(args))));
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/** Inspect a function body's tail expression to infer multi-return `(values ...)` arity when unannotated. */
function xarGoBodyValuesArity(body) {
  if ((body === null)) {
    return 0n;
  } else if ((tail(body) === null)) {
    return xarGoExprValuesArity(head(body));
  } else {
    return xarGoBodyValuesArity(tail(body));
  }
}

/** Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`. */
function xarGoIntLit(q) {
  if (((q > 9223372036854775807n) || (q < -9223372036854775808n))) {
    return ("alBigInt(\"" + String(q) + "\")");
  } else {
    return String(q);
  }
}

/** Render an f64 literal for Go, mapping NaN and +/-Inf to zero-import `alNaN()` and `alInf` helpers. */
function xarGoF64Lit(x) {
  const t0 = String(x);
  if ((!(x === x))) {
    return "alNaN()";
  } else if (al_equal(t0, "inf")) {
    return "alInf(1)";
  } else if (al_equal(t0, "-inf")) {
    return "alInf(-1)";
  } else {
    return t0;
  }
}

/** Dispatch numeric literals to the Go integer or floating-point literal renderer. */
function xarGoNumLit(x) {
  if (f64p(x)) {
    return xarGoF64Lit(x);
  } else {
    return xarGoIntLit(x);
  }
}

/** Fold reversed element expressions into nested `alCons(...)` calls to preserve dotted list tails in Go. */
function xarGoFoldCons(ritems, tailStr) {
  if ((ritems === null)) {
    return tailStr;
  } else {
    return xarGoFoldCons(tail(ritems), ("alCons(" + head(ritems) + ", " + tailStr + ")"));
  }
}

/** Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails. */
function xarGoRenderQuoteList(xs, acc) {
  if ((xs === null)) {
    return xarFmtDelim("[]any{", "}", reverse(acc), "\t", true, 96n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarGoRenderQuoteList(tail(xs), cons(xarGoRenderQuote(head(xs)), acc));
  } else {
    return xarGoFoldCons(acc, xarGoRenderQuote(xs));
  }
}

/** Render quoted Alien data into Go literals (`nil`, `true`, `alSym`, slices, or dotted `alCons` pairs). */
function xarGoRenderQuote(q) {
  if ((q === null)) {
    return "nil";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return xarGoIntLit(q);
  } else if (f64p(q)) {
    return xarGoF64Lit(q);
  } else if (stringp(q)) {
    return xarGoEscapeStr(q);
  } else if (symbolp(q)) {
    return ("alSym(" + xarGoEscapeStr(String(q)) + ")");
  } else if (vecp(q)) {
    return xarGoRenderQuoteList(xarVecToList(q), null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarGoRenderQuoteList(tail(q), null);
    } else {
      return xarGoRenderQuoteList(q, null);
    }
  } else {
    return xarGoEscapeStr(formatSexp(q));
  }
}

/** Render a quasiquoted list via `alList(...)` or `alCons` chains so embedded unquotes evaluate dynamically. */
function xarGoRenderQqList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return ("alList(" + stringJoin(reverse(acc), ", ") + ")");
  } else if (pairp(xs)) {
    return xarGoRenderQqList(tail(xs), env, stbl, cons(xarGoRenderQq(head(xs), env, stbl), acc));
  } else {
    return xarGoFoldCons(acc, xarGoRenderQq(xs, env, stbl));
  }
}

/** Render a quasiquoted template into Go expressions, translating unquote and splicing forms to `alUnquote*` helpers. */
function xarGoRenderQq(q, env, stbl) {
  if ((q === null)) {
    return "nil";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return xarGoIntLit(q);
  } else if (f64p(q)) {
    return xarGoF64Lit(q);
  } else if (stringp(q)) {
    return xarGoEscapeStr(q);
  } else if (symbolp(q)) {
    return ("alSym(" + xarGoEscapeStr(String(q)) + ")");
  } else if (vecp(q)) {
    return xarGoRenderQqList(xarVecToList(q), env, stbl, null);
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      return ("alUnquote(" + xarGoRenderExpr(head(tail(q)), env, stbl) + ")");
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      return ("alUnquoteSplice(" + xarGoRenderExpr(head(tail(q)), env, stbl) + ")");
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return xarGoRenderQqList(tail(q), env, stbl, null);
    } else {
      return xarGoRenderQqList(q, env, stbl, null);
    }
  } else {
    return xarGoEscapeStr(formatSexp(q));
  }
}

/** Parenthesize a Go subexpression when needed so unary operators or calls bind safely. */
function xarGoWrapRecv(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return "nil";
  } else {
    const c0 = al_at(s, 0n);
    const c1 = al_at(s, -1n);
    if (((c0 === 45n) ||
      (al_truthy(xarStrContainsP(s, " ")) &&
        (!((c0 === 40n) && (c1 === 41n))) &&
        (!((c0 === 91n) && (c1 === 93n)))))) {
      return ("(" + s + ")");
    } else {
      return s;
    }
  }
}

/** Render each operand of a boolean `and`/`or` condition into Go boolean expressions. */
function xarGoRenderCondList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xarGoRenderCondList(tail(xs), env, stbl, cons(xarGoRenderCond(head(xs), env, stbl), acc));
  }
}

/** Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`. */
function xarGoRenderCond(expr, env, stbl) {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? String(head(expr)) : "");
  const local = al_bool((!(xarEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    return ("(!" + xarGoWrapRecv(xarGoRenderCond(head(args), env, stbl)) + ")");
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    return xarFmtBinChain(xarGoRenderCondList(args, env, stbl, null), (al_equal(hn, "and") ? "&&" : "||"), "\t", 96n);
  } else {
    const s = xarGoRenderExpr(expr, env, stbl);
    if (al_truthy(xarStaticBoolP(expr, env))) {
      return s;
    } else {
      return ("alTruthy(" + s + ")");
    }
  }
}

/** Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise. */
function xarGoRenderAndor(hn, args, env, stbl) {
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if (al_equal(hn, "and")) {
      return "true";
    } else {
      return "nil";
    }
  } else if ((n === 1n)) {
    return xarGoRenderExpr(head(args), env, stbl);
  } else if (al_truthy(xarAllStaticBoolP(args, env))) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return xarFmtBinChain(vals, (al_equal(hn, "and") ? "&&" : "||"), "\t", 96n);
  } else {
    const firstS = xarGoRenderExpr(head(args), env, stbl);
    const restS = xarGoRenderAndor(hn, tail(args), env, stbl);
    const fn = (al_equal(hn, "and") ? "alAnd" : "alOr");
    const inline = (fn + "(" + firstS + ", func() any { return " + restS + " })");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return inline;
    } else {
      return (fn + "(\n\t" + xarIndentCont(firstS, "\t") + ",\n\tfunc() any {\n\t\treturn " + xarIndentCont(restS, "\t\t") + "\n\t},\n)");
    }
  }
}

/** Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens. */
function xarGoInfixOp(hn) {
  if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
    return "+";
  } else if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
    return "-";
  } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
    return "*";
  } else if (al_equal(hn, "f64/")) {
    return "/";
  } else if (al_equal(hn, "fxand")) {
    return "&";
  } else if (al_equal(hn, "fxor")) {
    return "|";
  } else if (al_equal(hn, "fxxor")) {
    return "^";
  } else if (al_equal(hn, "fxshl")) {
    return "<<";
  } else if (al_equal(hn, "fxshr")) {
    return ">>";
  } else if ((al_equal(hn, "<") || al_equal(hn, "fx<") || al_equal(hn, "f64<"))) {
    return "<";
  } else if ((al_equal(hn, "<=") || al_equal(hn, "fx<=") || al_equal(hn, "f64<="))) {
    return "<=";
  } else if ((al_equal(hn, ">") || al_equal(hn, "fx>") || al_equal(hn, "f64>"))) {
    return ">";
  } else if ((al_equal(hn, ">=") || al_equal(hn, "fx>=") || al_equal(hn, "f64>="))) {
    return ">=";
  } else if ((al_equal(hn, "=") || al_equal(hn, "fx=") || al_equal(hn, "f64="))) {
    return "==";
  } else {
    return null;
  }
}

/** Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands. */
function xarGoCmpOpP(op) {
  return (
    al_equal(op, "<") ||
    (al_equal(op, "<=") || (al_equal(op, ">") || (al_equal(op, ">=") || al_equal(op, "=="))))
  );
}

/** Expand variadic Alien comparisons into pairwise Go `&&` conjunctions. */
function xarGoRenderCmpChain(op, vals, acc) {
  if (((vals === null) || (tail(vals) === null))) {
    return ("(" + stringJoin(reverse(acc), " && ") + ")");
  } else {
    return xarGoRenderCmpChain(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc));
  }
}

/** Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains. */
function xarGoRenderInfixRaw(hn, args, env, stbl) {
  const op = xarGoInfixOp(hn);
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
      return "0";
    } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
      return "1";
    } else {
      return (xarGoSanitizeIdent(hn, xarEnvKw(env)) + "()");
    }
  } else if ((n === 1n)) {
    const a0 = xarGoRenderExpr(head(args), env, stbl);
    if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
      return ("(-" + xarGoWrapRecv(a0) + ")");
    } else if ((al_equal(hn, "+") ||
      al_equal(hn, "fx+") ||
      al_equal(hn, "f64+") ||
      al_equal(hn, "*") ||
      al_equal(hn, "fx*") ||
      al_equal(hn, "f64*"))) {
      return a0;
    } else {
      return (xarGoSanitizeIdent(hn, xarEnvKw(env)) + "(" + a0 + ")");
    }
  } else if ((al_truthy(xarGoCmpOpP(op)) && (n >= 3n))) {
    return xarGoRenderCmpChain(op, xarGoRenderExprList(args, env, stbl, null), null);
  } else {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return ("(" + stringJoin(vals, (" " + op + " ")) + ")");
  }
}

/** Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics. */
function xarGoRenderInfix(hn, args, env, stbl) {
  const s = xarGoRenderInfixRaw(hn, args, env, stbl);
  if ((al_truthy(xarFxWrapOpP(hn)) && (xarProperListLen(args) >= 1n))) {
    return ("alWrap(" + s + ")");
  } else {
    return s;
  }
}

/** Render a list of argument expressions into Go expression strings, tolerating improper tails. */
function xarGoRenderExprList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xarGoRenderExprList(tail(xs), env, stbl, cons(xarGoRenderExpr(head(xs), env, stbl), acc));
  } else {
    return reverse(cons(xarGoRenderExpr(xs, env, stbl), acc));
  }
}

/** Pair alternating key/value Go expressions into `k: v` entries for a Go map literal. */
/** @param {XarStrList} vals @param {XarStrList} acc @returns {XarStrList} */
function xarGoRenderMapPairs(vals, acc) {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const k = head(vals);
    const v = al_list_head_or(tail(vals), "nil");
    const rem = (pairp(tail(vals)) ? tail(tail(vals)) : null);
    return xarGoRenderMapPairs(rem, cons((k + ": " + v), acc));
  }
}

/** Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal. */
function xarGoRenderMapExpr(args, env, stbl) {
  if ((args === null)) {
    return "map[any]any{}";
  } else {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    const pairs = xarGoRenderMapPairs(vals, null);
    return xarFmtDelim("map[any]any{", "}", pairs, "\t", true, 96n);
  }
}

/** Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries. */
function xarGoStructLitFields(fnames, vals, kw, acc) {
  if (((fnames === null) || (vals === null))) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const fnm = xarGoFieldName(String(head(fnames)), kw);
    return xarGoStructLitFields(tail(fnames), tail(vals), kw, cons((fnm + ": " + head(vals)), acc));
  }
}

/** Render an ADT variant constructor call as a Go composite struct literal, naming fields when arity matches. */
function xarGoRenderAdtLit(hn, args, env, stbl) {
  const [_ak, bk, _m, _tm] = xarResolveAdtVar(hn, env, stbl);
  const kw = xarEnvKw(env);
  const vname = xarGoLookupPascal(hn, env, stbl, kw);
  const fnames = ((bk === null) ? null : stbl.get(bk));
  const vals = xarGoRenderExprList(args, env, stbl, null);
  const vn = xarProperListLen(vals);
  const fn = xarProperListLen(fnames);
  if ((vn === 0n)) {
    return (vname + "{}");
  } else if ((vn === fn)) {
    return (vname + "{" + xarGoStructLitFields(fnames, vals, kw, null) + "}");
  } else {
    return (vname + "{" + stringJoin(vals, ", ") + "}");
  }
}

/** Identify special form heads that local variables must not shadow as ordinary Go function calls. */
function xarGoSpecialHeadP(hn) {
  return al_or(
    xarSpecialHeadP(hn),
    () => (
      al_equal(hn, "quasiquote") ||
      (
        al_equal(hn, "unquote") ||
        (
          al_equal(hn, "unquote-splicing") ||
          (al_equal(hn, "catch-return") || (al_equal(hn, "return-val") || al_equal(hn, "values")))
        )
      )
    )
  );
}

/** Detect statement-like compound forms so postcondition wrappers know when to use an IIFE instead of a simple binding. */
function xarGoCompoundFormP(e) {
  return (
    pairp(e)
      ? (
        symbolp(head(e))
          ? (() => {
            const hn = String(head(e));
            return (
              al_equal(hn, "let") ||
              (
                al_equal(hn, "par-let") ||
                (
                  al_equal(hn, "let*") ||
                  (
                    al_equal(hn, "mv-let") ||
                    (
                      al_equal(hn, "bind") ||
                      (
                        al_equal(hn, "progn") ||
                        (
                          al_equal(hn, "with-arena") ||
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
                                      al_equal(hn, "error") ||
                                      (
                                        al_equal(hn, "catch-return") ||
                                        (
                                          al_equal(hn, "return-val") ||
                                          (al_equal(hn, "setq") || (al_equal(hn, "while") || al_equal(hn, "->>")))
                                        )
                                      )
                                    )
                                  )
                                )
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

/** Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression. */
function xarGoRenderIife(expr, env, stbl) {
  const bstr = xarGoRenderStmts([expr], "ret", 1n, env, stbl, null, null);
  return ("func() any {\n" + bstr + "}()");
}

/** Render a `(lambda ...)` form as a Go anonymous `func(...) any { ... }` literal with freshly bound parameters. */
function xarGoRenderLambdaExpr(params, body, env, stbl) {
  const [pnames, ptypes, hasRest, _preqs, _uniqs, env2] = xarGoBindParams(params, env, stbl);
  const pstr = xarGoFmtParams(pnames, ptypes, hasRest, null);
  const b1 = ((body === null) ? [null] : body);
  const bstr = xarGoRenderStmts(b1, "ret", 1n, env2, stbl, null, null);
  return ("func(" + pstr + ") any {\n" + bstr + "}");
}

/** Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls. */
function xarGoRenderBuiltinExpr(expr, env, stbl) {
  const hd = head(expr);
  const args = tail(expr);
  const hn = String(hd);
  const n = xarProperListLen(args);
  if (((!al_truthy(xarGoSpecialHeadP(hn))) && (!(xarEnvRmap(env).get(hn) === null)))) {
    return (xarGoEnvLookup(hn, env, stbl) + "(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (al_equal(hn, "quote")) {
    if (pairp(args)) {
      return xarGoRenderQuote(head(args));
    } else {
      return "nil";
    }
  } else if (al_equal(hn, "quasiquote")) {
    if (pairp(args)) {
      return ("alQuasiquote(" + xarGoRenderQq(head(args), env, stbl) + ")");
    } else {
      return "nil";
    }
  } else if ((al_equal(hn, "unquote") && (n === 1n))) {
    return ("alUnquote(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "unquote-splicing") && (n === 1n))) {
    return ("alUnquoteSplice(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if (al_equal(hn, "->>")) {
    return xarGoRenderExpr(xarDesugarThread(args, env), env, stbl);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    return xarFmtDelim("[]any{", "}", xarGoRenderExprList(args, env, stbl, null), "\t", true, 96n);
  } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
    return xarGoRenderAndor(hn, args, env, stbl);
  } else if ((al_equal(hn, "eq") && (n === 2n))) {
    return ("alEq(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "equal") && (n === 2n))) {
    return ("alEqual(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "/", "fx/")) && (n >= 2n))) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    const folded = xarRenderHelperFold("alDiv", tail(vals), head(vals));
    if (al_equal(hn, "fx/")) {
      return ("alWrap(" + folded + ")");
    } else {
      return folded;
    }
  } else if ((al_truthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2n))) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return xarRenderHelperFold("alMod", tail(vals), head(vals));
  } else if (al_truthy(xarGoInfixOp(hn))) {
    return xarGoRenderInfix(hn, args, env, stbl);
  } else if ((al_equal(hn, "not") && (n === 1n))) {
    return xarGoRenderCond(expr, env, stbl);
  } else if ((al_equal(hn, "null") && (n === 1n))) {
    return ("(" + xarGoRenderExpr(head(args), env, stbl) + " == nil)");
  } else if ((al_equal(hn, "if") && (n >= 2n))) {
    const c = xarGoRenderCond(head(args), env, stbl);
    const th = xarGoRenderExpr(head(tail(args)), env, stbl);
    const el = ((n >= 3n) ? xarGoRenderExpr(head(tail(tail(args))), env, stbl) : "nil");
    if ((al_truthy(xarStrContainsP(c, "\n")) ||
      al_truthy(xarStrContainsP(th, "\n")) ||
      al_truthy(xarStrContainsP(el, "\n")))) {
      return xarGoRenderIife(expr, env, stbl);
    } else {
      return ("func() any { if " + c + " { return " + th + " }; return " + el + " }()");
    }
  } else if (((al_equal(hn, "at") || al_equal(hn, "char-code-at") || al_equal(hn, "byte")) && (n === 2n))) {
    return ("alAt(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if (((al_equal(hn, "vec-ref") ||
      al_equal(hn, "i64-vec-ref") ||
      al_equal(hn, "f32-vec-ref") ||
      al_equal(hn, "i32-vec-ref") ||
      al_equal(hn, "u8-vec-ref")) &&
    (n === 2n))) {
    return ("alVecRef(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-get", "get")) && (n === 2n))) {
    return ("alGet(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n === 3n))) {
    return ("alMapGetOr(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n === 3n))) {
    return ("alVecGetOr(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_equal(hn, "list-head-or") && (n === 2n))) {
    return ("alListHeadOr(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-has", "has")) && (n === 2n))) {
    return ("alHas(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-put", "put")) && (n === 3n))) {
    return ("alPut(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if ((al_truthy(xarStrEq2(hn, "map-del", "del")) && (n === 2n))) {
    return ("alDel(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "slice") || al_equal(hn, "substring") || al_equal(hn, "sub")) && (n === 3n))) {
    return ("alSub(" + stringJoin(xarGoRenderExprList(args, env, stbl, null), ", ") + ")");
  } else if (((al_equal(hn, "string-length") ||
      al_equal(hn, "vec-len") ||
      al_equal(hn, "map-len") ||
      al_equal(hn, "length") ||
      al_equal(hn, "slice-len") ||
      al_equal(hn, "i64-vec-len") ||
      al_equal(hn, "f32-vec-len") ||
      al_equal(hn, "i32-vec-len") ||
      al_equal(hn, "u8-vec-len") ||
      al_equal(hn, "len")) &&
    (n === 1n))) {
    return ("alLen(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if (al_truthy(xarStrEq2(hn, "string-append", "cat"))) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    if ((vals === null)) {
      return "\"\"";
    } else if ((tail(vals) === null)) {
      return head(vals);
    } else {
      return ("alCat(" + stringJoin(vals, ", ") + ")");
    }
  } else if ((al_equal(hn, "str") && (n === 1n))) {
    return ("alStr(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_truthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n === 1n))) {
    return ("alSym(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "int") && (n === 1n))) {
    return ("alInt(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cons") && (n === 2n))) {
    return ("alCons(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_equal(hn, "car") && (n === 1n))) {
    return ("alHead(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cdr") && (n === 1n))) {
    return ("alTail(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if ((al_equal(hn, "cadr") && (n === 1n))) {
    return ("alHead(alTail(" + xarGoRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "cddr") && (n === 1n))) {
    return ("alTail(alTail(" + xarGoRenderExpr(head(args), env, stbl) + "))");
  } else if ((al_equal(hn, "list") && (n === 0n))) {
    return "nil";
  } else if (al_truthy(xarStrEq2(hn, "list", "vec"))) {
    return xarFmtDelim("[]any{", "}", xarGoRenderExprList(args, env, stbl, null), "\t", true, 96n);
  } else if ((al_equal(hn, "make-map") && (n === 0n))) {
    return "map[any]any{}";
  } else if (al_equal(hn, "map")) {
    return xarGoRenderMapExpr(args, env, stbl);
  } else if ((al_equal(hn, "funcall") && (n >= 1n))) {
    const f = xarGoWrapRecv(xarGoRenderExpr(head(args), env, stbl));
    const restVals = xarGoRenderExprList(tail(args), env, stbl, null);
    return (f + "(" + stringJoin(restVals, ", ") + ")");
  } else if ((al_equal(hn, "apply") && (n === 2n))) {
    return ("alApply(" + xarGoRenderExpr(head(args), env, stbl) + ", " + xarGoRenderExpr(head(tail(args)), env, stbl) + ")");
  } else if ((al_equal(hn, "future") && (n >= 1n))) {
    const bstr = xarGoRenderStmts(args, "ret", 1n, env, stbl, null, null);
    return ("alFuture(func() any {\n" + bstr + "})");
  } else if ((al_equal(hn, "force") && (n === 1n))) {
    return ("alForce(" + xarGoRenderExpr(head(args), env, stbl) + ")");
  } else if (al_equal(hn, "values")) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    if ((vals === null)) {
      return "nil";
    } else if ((tail(vals) === null)) {
      return head(vals);
    } else {
      return ("alValues(" + stringJoin(vals, ", ") + ")");
    }
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      return xarGoRenderLambdaExpr(head(args), tail(args), env, stbl);
    } else {
      return xarGoRenderLambdaExpr(null, null, env, stbl);
    }
  } else if (al_equal(hn, "catch-return")) {
    const bstr = xarGoRenderStmts(((args === null) ? [null] : args), "ret", 1n, env, stbl, null, null);
    return ("alCatchReturn(func() any {\n" + bstr + "})");
  } else if (al_equal(hn, "return-val")) {
    return ("alReturnVal(" + ((args === null) ? "nil" : xarGoRenderExpr(head(args), env, stbl)) + ")");
  } else if (al_equal(hn, "error")) {
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return ("func() any { panic(" + al_list_head_or(vals, "\"error\"") + ") }()");
  } else if ((al_equal(hn, "let") ||
    al_equal(hn, "par-let") ||
    al_equal(hn, "let*") ||
    al_equal(hn, "mv-let") ||
    al_equal(hn, "bind") ||
    al_equal(hn, "progn") ||
    al_equal(hn, "with-arena") ||
    al_equal(hn, "cond") ||
    al_equal(hn, "case") ||
    al_equal(hn, "match") ||
    al_equal(hn, "recv-match") ||
    al_equal(hn, "setq") ||
    al_equal(hn, "while"))) {
    return xarGoRenderIife(expr, env, stbl);
  } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
    return xarGoRenderAdtLit(hn, args, env, stbl);
  } else {
    const fn = xarGoEnvLookup(hn, env, stbl);
    const vals = xarGoRenderExprList(args, env, stbl, null);
    return xarFmtDelim((fn + "("), ")", vals, "\t", true, 96n);
  }
}

/** Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls. */
function xarGoRenderExpr(expr, env, stbl) {
  if ((expr === null)) {
    return "nil";
  } else if (al_eq(expr, true)) {
    return "true";
  } else if (numberp(expr)) {
    return xarGoIntLit(expr);
  } else if (f64p(expr)) {
    return xarGoF64Lit(expr);
  } else if (stringp(expr)) {
    return xarGoEscapeStr(expr);
  } else if (symbolp(expr)) {
    if (((xarEnvRmap(env).get(String(expr)) === null) && al_truthy(xarAdtZeroFieldInP(expr, env, stbl)))) {
      return (xarGoLookupPascal(String(expr), env, stbl, xarEnvKw(env)) + "{}");
    } else {
      return xarGoEnvLookup(String(expr), env, stbl);
    }
  } else if (vecp(expr)) {
    return xarFmtDelim("[]any{", "}", xarGoRenderExprList(xarVecToList(expr), env, stbl, null), "\t", true, 96n);
  } else if (pairp(expr)) {
    const hd = head(expr);
    if (symbolp(hd)) {
      return xarGoRenderBuiltinExpr(expr, env, stbl);
    } else {
      const fn = xarGoWrapRecv(xarGoRenderExpr(hd, env, stbl));
      const vals = xarGoRenderExprList(tail(expr), env, stbl, null);
      return xarFmtDelim((fn + "("), ")", vals, "\t", true, 96n);
    }
  } else {
    return "nil";
  }
}

/** Compile an `(or p1 p2 ...)` match pattern into a parenthesized Go `||` disjunction of sub-pattern predicates. */
function xarGoPatOr(pats, scrut, env, stbl, acc) {
  if ((pats === null)) {
    if ((acc === null)) {
      return "false";
    } else {
      return ("(" + stringJoin(reverse(acc), " || ") + ")");
    }
  } else {
    return xarGoPatOr(tail(pats), scrut, env, stbl, cons(xarGoPatCond(head(pats), scrut, env, stbl), acc));
  }
}

/** Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`. */
function xarGoPatList(pats, scrut, env, stbl) {
  if ((pats === null)) {
    return ("(" + scrut + " == nil)");
  } else {
    const c0 = xarGoPatCond(head(pats), ("alHead(" + scrut + ")"), env, stbl);
    const c1 = xarGoPatList(tail(pats), ("alTail(" + scrut + ")"), env, stbl);
    const parts = (
      al_equal(c0, "true")
        ? [("alIsPair(" + scrut + ")"), c1]
        : [("alIsPair(" + scrut + ")"), c0, c1]
    );
    return xarFmtBinChain(parts, "&&", "\t", 96n);
  }
}

/** Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates. */
function xarGoPatVec(pats, idx, n, scrut, env, stbl, acc) {
  if ((pats === null)) {
    const hdr = ("alIsVec(" + scrut + ") && (alLen(" + scrut + ") == " + String(n) + ")");
    return ("(" + stringJoin(cons(hdr, reverse(acc)), " && ") + ")");
  } else {
    return xarGoPatVec(tail(pats), al_wrap((idx + 1n)), n, scrut, env, stbl, cons(xarGoPatCond(head(pats), ("alAt(" + scrut + ", " + String(idx) + ")"), env, stbl), acc));
  }
}

/** Compile struct or ADT pattern sub-patterns into type-asserted Go field predicates, eliding trivially true wildcards. */
function xarGoPatStructFields(sname, fields, args, scrut, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarGoFieldName(String(head(fields)), xarGoStblKw(stbl));
    const sub = xarGoPatCond(head(args), (scrut + ".(" + sname + ")." + f), env, stbl);
    return xarGoPatStructFields(sname, tail(fields), tail(args), scrut, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/** Compile a struct or ADT variant pattern into a zero-import Go type-assertion check conjoined with any non-trivial field predicates. */
function xarGoPatStruct(hn, fields, args, scrut, env, stbl) {
  const kw = xarGoStblKw(stbl);
  const sname = xarGoLookupPascal(hn, env, stbl, kw);
  const hdr = ("func() bool { _, ok := " + scrut + ".(" + sname + "); return ok }()");
  const subs = xarGoPatStructFields(sname, fields, args, scrut, env, stbl, null);
  if ((subs === null)) {
    return hdr;
  } else {
    return ("(" + stringJoin(cons(hdr, subs), " && ") + ")");
  }
}

/** Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values. */
function xarGoPatQuoteEq(q, scrut) {
  if ((q === null)) {
    return ("(" + scrut + " == nil)");
  } else if (al_eq(q, true)) {
    return ("(" + scrut + " == true)");
  } else if ((numberp(q) || al_truthy(xarFiniteF64P(q)) || stringp(q) || symbolp(q))) {
    return ("(" + scrut + " == " + xarGoRenderQuote(q) + ")");
  } else {
    return ("alEqual(" + scrut + ", " + xarGoRenderQuote(q) + ")");
  }
}

/** Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee. */
function xarGoPatCond(pat, scrut, env, stbl) {
  if ((pat === null)) {
    return ("(" + scrut + " == nil)");
  } else if (al_eq(pat, true)) {
    return ("(" + scrut + " == true)");
  } else if (numberp(pat)) {
    return ("(" + scrut + " == " + xarGoIntLit(pat) + ")");
  } else if (f64p(pat)) {
    if (al_truthy(xarFiniteF64P(pat))) {
      return ("(" + scrut + " == " + xarGoF64Lit(pat) + ")");
    } else {
      return ("alEqual(" + scrut + ", " + xarGoF64Lit(pat) + ")");
    }
  } else if (stringp(pat)) {
    return ("(" + scrut + " == " + xarGoEscapeStr(pat) + ")");
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "nil")) {
      return ("(" + scrut + " == nil)");
    } else if (al_equal(nm, "t")) {
      return ("(" + scrut + " == true)");
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      return xarGoPatStruct(nm, null, null, scrut, env, stbl);
    } else {
      return "true";
    }
  } else if ((!pairp(pat))) {
    return "true";
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return xarGoPatQuoteEq(head(tail(pat)), scrut);
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    return ("alEqual(" + scrut + ", " + xarGoRenderQuote(pat) + ")");
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if (al_equal(hn, "or")) {
      return xarGoPatOr(args, scrut, env, stbl, null);
    } else if (al_equal(hn, "cons")) {
      if ((xarProperListLen(args) === 2n)) {
        return ("(alIsPair(" + scrut + ") && " + xarGoPatCond(head(args), ("alHead(" + scrut + ")"), env, stbl) + " && " + xarGoPatCond(head(tail(args)), ("alTail(" + scrut + ")"), env, stbl) + ")");
      } else {
        return "false";
      }
    } else if (al_equal(hn, "list")) {
      return xarGoPatList(args, scrut, env, stbl);
    } else if (al_equal(hn, "vec")) {
      return xarGoPatVec(args, 0n, xarProperListLen(args), scrut, env, stbl, null);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      return xarGoPatStruct(hn, xarStblGetFieldsIn(hn, env, stbl), args, scrut, env, stbl);
    } else {
      return "false";
    }
  } else {
    return "false";
  }
}

/** Collect pattern variable bindings from a `(list ...)` pattern by walking nested `alHead`/`alTail` accessors. */
function xarGoPatCollectListBinds(pats, access, env, stbl, acc) {
  if ((pats === null)) {
    return acc;
  } else {
    return xarGoPatCollectListBinds(tail(pats), ("alTail(" + access + ")"), env, stbl, xarGoPatCollectBinds(head(pats), ("alHead(" + access + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors. */
function xarGoPatCollectVecBinds(pats, idx, access, env, stbl, acc) {
  if ((pats === null)) {
    return acc;
  } else {
    return xarGoPatCollectVecBinds(tail(pats), al_wrap((idx + 1n)), access, env, stbl, xarGoPatCollectBinds(head(pats), ("alAt(" + access + ", " + String(idx) + ")"), env, stbl, acc));
  }
}

/** Collect pattern variable bindings from struct or ADT pattern fields via Go type-asserted field selectors. */
function xarGoPatCollectStructBinds(sname, fields, args, access, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const f = xarGoFieldName(String(head(fields)), xarGoStblKw(stbl));
    const facc = (access + ".(" + sname + ")." + f);
    return xarGoPatCollectStructBinds(sname, tail(fields), tail(args), access, env, stbl, xarGoPatCollectBinds(head(args), facc, env, stbl, acc));
  }
}

/** Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable. */
function xarGoPatCollectBinds(pat, access, env, stbl, acc) {
  if (((pat === null) || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat))) {
    return acc;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if ((al_equal(nm, "_") ||
      al_equal(nm, "nil") ||
      al_equal(nm, "t") ||
      al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
      return acc;
    } else {
      return cons(cons(pat, access), acc);
    }
  } else if ((!pairp(pat))) {
    return acc;
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) ||
      al_eq(head(pat), sym("__xa_vec_lit")) ||
      al_eq(head(pat), sym("or"))))) {
    return acc;
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      return xarGoPatCollectBinds(head(tail(args)), ("alTail(" + access + ")"), env, stbl, xarGoPatCollectBinds(head(args), ("alHead(" + access + ")"), env, stbl, acc));
    } else if (al_equal(hn, "list")) {
      return xarGoPatCollectListBinds(args, access, env, stbl, acc);
    } else if (al_equal(hn, "vec")) {
      return xarGoPatCollectVecBinds(args, 0n, access, env, stbl, acc);
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const sname = xarGoLookupPascal(hn, env, stbl, xarGoStblKw(stbl));
      return xarGoPatCollectStructBinds(sname, xarStblGetFieldsIn(hn, env, stbl), args, access, env, stbl, acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/** Collect struct sub-field predicates directly from a bound typed variable SV instead of repeating type assertions. */
function xarGoPatStructFieldsDirect(fields, args, sv, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return reverse(acc);
  } else {
    const f = xarGoFieldName(String(head(fields)), xarGoStblKw(stbl));
    const sub = xarGoPatCond(head(args), (sv + "." + f), env, stbl);
    return xarGoPatStructFieldsDirect(tail(fields), tail(args), sv, env, stbl, (al_equal(sub, "true") ? acc : cons(sub, acc)));
  }
}

/** Collect pattern variable bindings directly from a bound typed variable SV instead of repeating type assertions. */
function xarGoPatCollectStructBindsDirect(fields, args, sv, env, stbl, acc) {
  if (((fields === null) || (args === null))) {
    return acc;
  } else {
    const f = xarGoFieldName(String(head(fields)), xarGoStblKw(stbl));
    const facc = (sv + "." + f);
    return xarGoPatCollectStructBindsDirect(tail(fields), tail(args), sv, env, stbl, xarGoPatCollectBinds(head(args), facc, env, stbl, acc));
  }
}

/** Detect whether PAT is a direct struct or ADT variant pattern, returning `(values t sname fields pargs)`. */
function xarGoMatchStructPatInfo(pat, env, stbl) {
  const kw = xarGoStblKw(stbl);
  if ((symbolp(pat) && al_truthy(xarAdtZeroFieldInP(pat, env, stbl)))) {
    return [true, xarGoLookupPascal(String(pat), env, stbl, kw), null, null];
  } else if ((pairp(pat) && symbolp(head(pat)) && al_truthy(xarStblHasInP(String(head(pat)), env, stbl)))) {
    const hn = String(head(pat));
    return [true, xarGoLookupPascal(hn, env, stbl, kw), xarStblGetFieldsIn(hn, env, stbl), tail(pat)];
  } else {
    return [null, null, null, null];
  }
}

/** Emit Go `:=` (or `_ =`) binding statements for collected pattern variables and return the extended lexical scope. */
function xarGoEmitPatBinds(bnds, lvl, env, acc) {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const sym_2 = head(head(bnds));
    const aexpr = tail(head(bnds));
    const pad = xarGoIndent(lvl);
    const a2 = xarIndentCont(aexpr, pad);
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    const line = (al_equal(nm, "_") ? (pad + "_ = " + a2 + "\n") : (pad + nm + " := " + a2 + "\n"));
    return xarGoEmitPatBinds(tail(bnds), lvl, env2, cons(line, acc));
  }
}

/** Pair bound pattern variable names with their accessor expressions to build a Go guard closure's parameter and argument lists. */
function xarGoGuardBindParts(bnds, env2, accP, accA) {
  if ((bnds === null)) {
    return [reverse(accP), reverse(accA)];
  } else {
    const b = head(bnds);
    const nm = xarGoEnvLookup(String(head(b)), env2, null);
    const ax = tail(b);
    return xarGoGuardBindParts(tail(bnds), env2, cons((nm + " any"), accP), cons(ax, accA));
  }
}

/** Render a `:when` match guard in Go, wrapping it in a readable `func(...) bool` closure when pattern variables are in scope. */
function xarGoRenderGuardWithBinds(guard, bnds, env2, stbl) {
  const gstr = xarGoRenderCond(guard, env2, stbl);
  if ((bnds === null)) {
    return gstr;
  } else {
    const [ps, as] = xarGoGuardBindParts(bnds, env2, null, null);
    const psS = stringJoin(ps, ", ");
    const asS = stringJoin(as, ", ");
    const inline = ("func(" + psS + ") bool { return " + gstr + " }(" + asS + ")");
    if (((al_len(inline) <= 88n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return inline;
    } else {
      return ("func(" + psS + ") bool {\n\treturn " + xarIndentCont(gstr, "\t") + "\n}(" + asS + ")");
    }
  }
}

/** Emit sequential return-mode Go `if` blocks for Alien `match` clauses using native `if v, ok := scrut.(T); ok` checks. */
function xarGoRenderRetMatchClauses(scrut, clauses, lvl, env, stbl, isAdt, multiRet, acc) {
  if ((clauses === null)) {
    return bytesConcat(reverse(cons(xarGoEmitRetStr("nil", "ret", lvl, multiRet), acc)));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
      const pad = xarGoIndent(lvl);
      const pad1 = xarGoIndent(al_wrap((lvl + 1n)));
      const [isSp, sname, fields, pargs] = (al_truthy(isWild) ? [null, null, null, null] : xarGoMatchStructPatInfo(pat, env, stbl));
      if (al_truthy(isSp)) {
        const [sv, envS] = xarGoEnvAlloc(sym("__xar_v"), env);
        const subConds = xarGoPatStructFieldsDirect(fields, pargs, sv, env, stbl, null);
        const bnds = reverse(xarGoPatCollectStructBindsDirect(fields, pargs, sv, env, stbl, null));
        if (((subConds === null) && (bnds === null))) {
          const inner = (
            al_truthy(hasG)
              ? (() => {
                const gstr = xarIndentCont(xarGoRenderCond(guard, env, stbl), pad1);
                const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 2n)), env, stbl, multiRet, null);
                return (pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
              })()
              : xarGoRenderStmts(body, "ret", al_wrap((lvl + 1n)), env, stbl, multiRet, null)
          );
          const blk = (pad + "if _, ok := " + scrut + ".(" + sname + "); ok {\n" + inner + pad + "}\n");
          return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
        } else if ((subConds === null)) {
          const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), envS, null);
          const inner = (
            al_truthy(hasG)
              ? (() => {
                const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
                const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
                return (bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
              })()
              : (bndS + xarGoRenderStmts(body, "ret", al_wrap((lvl + 1n)), env2, stbl, multiRet, null))
          );
          const blk = (pad + "if " + sv + ", ok := " + scrut + ".(" + sname + "); ok {\n" + inner + pad + "}\n");
          return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
        } else {
          const subC = ((tail(subConds) === null) ? head(subConds) : xarFmtBinChain(subConds, "&&", "\t", 92n));
          const svUsed = ((!(bnds === null)) ? true : xarStrContainsP(subC, sv));
          const svLhs = (al_truthy(svUsed) ? sv : "_");
          const pad2 = xarGoIndent(al_wrap((lvl + 2n)));
          const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 2n)), envS, null);
          const inner2 = (
            al_truthy(hasG)
              ? (() => {
                const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad2);
                const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 3n)), env2, stbl, multiRet, null);
                return (bndS + pad2 + "if " + gstr + " {\n" + bstr + pad2 + "}\n");
              })()
              : (bndS + xarGoRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, multiRet, null))
          );
          const blk = (pad + "if " + svLhs + ", ok := " + scrut + ".(" + sname + "); ok {\n" + pad1 + "if " + xarIndentCont(subC, pad1) + " {\n" + inner2 + pad1 + "}\n" + pad + "}\n");
          return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
        }
      } else {
        const condBase = (al_truthy(isWild) ? "true" : xarGoPatCond(pat, scrut, env, stbl));
        const baseTrue = al_equal(condBase, "true");
        const isElse = ((!al_truthy(hasG)) ? baseTrue : null);
        const bnds = (al_truthy(isWild) ? null : reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, null)));
        if (al_truthy(isElse)) {
          const [env2, bs0] = xarGoEmitPatBinds(bnds, lvl, env, null);
          const b0 = xarGoRenderStmts(body, "ret", lvl, env2, stbl, multiRet, null);
          return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
        } else if ((al_truthy(baseTrue) && al_truthy(hasG))) {
          if ((bnds === null)) {
            const gstr = xarIndentCont(xarGoRenderCond(guard, env, stbl), pad);
            const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 1n)), env, stbl, multiRet, null);
            const blk = (pad + "if " + gstr + " {\n" + bstr + pad + "}\n");
            return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
          } else {
            const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
            const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
            const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
            const blk = (pad + "{\n" + bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n" + pad + "}\n");
            return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
          }
        } else {
          const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
          const inner = (
            al_truthy(hasG)
              ? (() => {
                const gstr = xarIndentCont(xarGoRenderCond(guard, env2, stbl), pad1);
                const bstr = xarGoRenderStmts(body, "ret", al_wrap((lvl + 2n)), env2, stbl, multiRet, null);
                return (bndS + pad1 + "if " + gstr + " {\n" + bstr + pad1 + "}\n");
              })()
              : (bndS + xarGoRenderStmts(body, "ret", al_wrap((lvl + 1n)), env2, stbl, multiRet, null))
          );
          const blk = (pad + "if " + xarIndentCont(condBase, pad) + " {\n" + inner + pad + "}\n");
          return xarGoRenderRetMatchClauses(scrut, rem, lvl, env, stbl, isAdt, multiRet, cons(blk, acc));
        }
      }
    }
  }
}

/** Emit an `if` / `else if` / `else` chain (or sequential `if` blocks in return mode) for Alien `match` clauses. */
function xarGoRenderMatchClauses(scrut, clauses, mode, lvl, env, stbl, first, isAdt, multiRet, acc) {
  if ((al_truthy(first) && (acc === null) && (!(al_equal(mode, "void"))))) {
    return xarGoRenderRetMatchClauses(scrut, clauses, lvl, env, stbl, isAdt, multiRet, null);
  } else if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarGoIndent(lvl);
      const retNil = (
        al_truthy(first)
          ? xarGoEmitRetStr("nil", mode, lvl, multiRet)
          : (pad + "} else {\n" + xarGoEmitRetStr("nil", mode, al_wrap((lvl + 1n)), multiRet) + pad + "}\n")
      );
      return bytesConcat(reverse(cons(retNil, acc)));
    } else {
      const cls = ((!al_truthy(first)) ? cons((xarGoIndent(lvl) + "}\n"), acc) : acc);
      return bytesConcat(reverse(cls));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarGoRenderMatchClauses(scrut, rem, mode, lvl, env, stbl, first, isAdt, multiRet, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const isWild = (al_eq(pat, sym("_")) ? true : (al_truthy(isAdt) ? al_eq(pat, true) : null));
      const condBase = (al_truthy(isWild) ? "true" : xarGoPatCond(pat, scrut, env, stbl));
      const baseTrue = al_equal(condBase, "true");
      const isElse = ((!al_truthy(hasG)) ? baseTrue : null);
      const pad = xarGoIndent(lvl);
      const bnds = (al_truthy(isWild) ? null : reverse(xarGoPatCollectBinds(pat, scrut, env, stbl, null)));
      const [env2, bndS] = xarGoEmitPatBinds(bnds, al_wrap((lvl + 1n)), env, null);
      const gstr = (al_truthy(hasG) ? xarGoRenderGuardWithBinds(guard, bnds, env2, stbl) : null);
      const condS = ((!al_truthy(hasG)) ? condBase : (al_truthy(baseTrue) ? gstr : xarFmtBinChain([condBase, gstr], "&&", "\t", 92n)));
      const condI = xarIndentCont(condS, pad);
      const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env2, stbl, multiRet, null);
      if ((al_truthy(first) && al_truthy(isElse))) {
        const [_e, bs0] = xarGoEmitPatBinds(bnds, lvl, env, null);
        const b0 = xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, null);
        return bytesConcat(reverse(cons(b0, cons(bs0, acc))));
      } else {
        const hdr = (al_truthy(first) ? (pad + "if " + condI + " {\n") : (al_truthy(isElse) ? (pad + "} else {\n") : (pad + "} else if " + condI + " {\n")));
        if (al_truthy(isElse)) {
          return bytesConcat(reverse(cons((pad + "}\n"), cons(bstr, cons(bndS, cons(hdr, acc))))));
        } else {
          return xarGoRenderMatchClauses(scrut, rem, mode, lvl, env, stbl, null, isAdt, multiRet, cons(bstr, cons(bndS, cons(hdr, acc))));
        }
      }
    }
  }
}

/** True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops). */
function xarGoCallStmtP(s) {
  const n = al_len(s);
  return (
    (n >= 3n)
      ? (
        (al_at(s, al_wrap((n - 1n))) === 41n)
          ? (
            al_truthy((() => {
              const c0 = al_at(s, 0n);
              return (
                (al_bool((c0 >= 97n)) && al_bool((c0 <= 122n))) ||
                ((al_bool((c0 >= 65n)) && al_bool((c0 <= 90n))) || al_bool((c0 === 95n)))
              );
            })())
              ? (() => {
                const p = stringFind(s, "(", 0n);
                return (al_bool((p > 0n)) && al_bool((!(al_truthy(xarStrContainsP(al_sub(s, 0n, p), " "))))));
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode. */
function xarGoEmitRetStr(s, mode, lvl, _multiRet) {
  const pad = xarGoIndent(lvl);
  const s2 = xarIndentCont(s, pad);
  if (al_equal(mode, "void")) {
    if (al_truthy(xarGoCallStmtP(s))) {
      return (pad + s2 + "\n");
    } else {
      return (pad + "_ = " + s2 + "\n");
    }
  } else {
    return (pad + "return " + s2 + "\n");
  }
}

/** Emit a fallback `return nil` statement for empty return-mode blocks, or empty text in void mode. */
function xarGoEmitPass(mode, lvl, multiRet) {
  if (al_equal(mode, "void")) {
    return "";
  } else {
    return xarGoEmitRetStr("nil", mode, lvl, multiRet);
  }
}

/** Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker. */
function xarGoEmitLetLine(nm, rstr, tyS, isU, pad) {
  const r2 = xarIndentCont(rstr, pad);
  const ucmt = (al_truthy(isU) ? " // !unique" : "");
  if (al_equal(nm, "_")) {
    return (pad + "_ = " + r2 + ucmt + "\n");
  } else if ((!(tyS === null))) {
    return (pad + "var " + nm + " " + tyS + " = " + r2 + ucmt + "\n");
  } else {
    return (pad + nm + " := " + r2 + ucmt + "\n");
  }
}

/** Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings. */
function xarGoLetPrepLoop(bnds, outerEnv, env, stbl, acc) {
  if ((bnds === null)) {
    return [reverse(acc), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const rstr = xarGoRenderExpr(rhs, outerEnv, stbl);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    const tyS = (al_truthy(hasTy) ? xarGoRenderType(ty, xarEnvKw(env), outerEnv, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    return xarGoLetPrepLoop(tail(bnds), outerEnv, env2, stbl, cons([nm, rstr, tyS, isU], acc));
  }
}

/** Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level. */
function xarGoEmitLetBnds(pbnds, lvl, acc) {
  if ((pbnds === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = head(pbnds);
    const line = xarGoEmitLetLine(al_at(b, 0n), al_at(b, 1n), al_at(b, 2n), al_at(b, 3n), xarGoIndent(lvl));
    return xarGoEmitLetBnds(tail(pbnds), lvl, cons(line, acc));
  }
}

/** Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names. */
function xarGoLetstarEmitLoop(bnds, lvl, env, stbl, acc) {
  if ((bnds === null)) {
    return [env, bytesConcat(reverse(acc))];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const rstr = xarGoRenderExpr(rhs, env, stbl);
    const [sym_2, hasTy, ty] = xarSplitLetLhs(lhs);
    const tyS = (al_truthy(hasTy) ? xarGoRenderType(ty, xarEnvKw(env), env, stbl) : null);
    const isU = (al_truthy(hasTy) ? xarTyIsUniqueP(ty) : null);
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    const line = xarGoEmitLetLine(nm, rstr, tyS, isU, xarGoIndent(lvl));
    return xarGoLetstarEmitLoop(tail(bnds), lvl, env2, stbl, cons(line, acc));
  }
}

/** Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`. */
function xarGoMvletBindLoop(vars, env, acc, hasNonwild) {
  if ((vars === null)) {
    return [reverse(acc), env, hasNonwild];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    return xarGoMvletBindLoop(tail(vars), env2, cons(nm, acc), (al_truthy(hasNonwild) ? hasNonwild : al_bool((!(al_equal(nm, "_"))))));
  }
}

/** Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly. */
function xarGoEmitMvlet(vars, prod, lvl, env, stbl) {
  const pad = xarGoIndent(lvl);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    return [env, xarGoEmitRetStr(xarGoRenderExpr(prod, env, stbl), "void", lvl, null)];
  } else {
    const [nms, env2, hasNw] = xarGoMvletBindLoop(vars, env, null, null);
    const op = (al_truthy(hasNw) ? " := " : " = ");
    const rhs = (
      (pairp(prod) &&
        symbolp(head(prod)) &&
        al_eq(head(prod), sym("values")) &&
        (xarProperListLen(tail(prod)) === xarProperListLen(nms)))
        ? stringJoin(xarGoRenderExprList(tail(prod), env, stbl, null), ", ")
        : xarGoRenderExpr(prod, env, stbl)
    );
    return [env2, (pad + stringJoin(nms, ", ") + op + rhs + "\n")];
  }
}

/** Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode. */
function xarGoRenderIfChain(tst, thn, els, mode, lvl, env, stbl, isFirst, multiRet, acc) {
  const pad = xarGoIndent(lvl);
  const cstr = xarIndentCont(xarGoRenderCond(tst, env, stbl), pad);
  const hdr = (pad + (al_truthy(isFirst) ? "if " : "} else if ") + cstr + " {\n");
  const thnS = xarGoRenderStmts([thn], mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
  const acc1 = cons(thnS, cons(hdr, acc));
  if ((pairp(els) &&
    symbolp(head(els)) &&
    al_eq(head(els), sym("if")) &&
    (xarProperListLen(tail(els)) >= 2n))) {
    const ea = tail(els);
    const et = head(ea);
    const eth = head(tail(ea));
    const eel = (pairp(tail(tail(ea))) ? head(tail(tail(ea))) : null);
    return xarGoRenderIfChain(et, eth, eel, mode, lvl, env, stbl, null, multiRet, acc1);
  } else if (((els === null) && al_equal(mode, "void"))) {
    return bytesConcat(reverse(cons((pad + "}\n"), acc1)));
  } else {
    const ehdr = (pad + "} else {\n");
    const elsS = xarGoRenderStmts([els], mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
    return bytesConcat(reverse(cons((pad + "}\n"), cons(elsS, cons(ehdr, acc1)))));
  }
}

/** Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses. */
function xarGoRenderCondChain(clauses, mode, lvl, env, stbl, isFirst, multiRet, acc) {
  if ((clauses === null)) {
    if ((!(al_equal(mode, "void")))) {
      const pad = xarGoIndent(lvl);
      const tail_2 = (
        al_truthy(isFirst)
          ? xarGoEmitRetStr("nil", mode, lvl, multiRet)
          : (pad + "} else {\n" + xarGoEmitRetStr("nil", mode, al_wrap((lvl + 1n)), multiRet) + pad + "}\n")
      );
      return bytesConcat(reverse(cons(tail_2, acc)));
    } else if (al_truthy(isFirst)) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesConcat(reverse(cons((xarGoIndent(lvl) + "}\n"), acc)));
    }
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarGoRenderCondChain(rem, mode, lvl, env, stbl, isFirst, multiRet, acc);
    } else {
      const tst = head(cl);
      const noBody = al_bool((tail(cl) === null));
      const body = (al_truthy(noBody) ? [tst] : tail(cl));
      const isElse = (
        al_eq(tst, true) ||
        (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
      );
      const pad = xarGoIndent(lvl);
      if (al_truthy(isElse)) {
        if (al_truthy(isFirst)) {
          return bytesConcat(reverse(cons(xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, null), acc)));
        } else {
          const hdr = (pad + "} else {\n");
          const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
          return bytesConcat(reverse(cons((pad + "}\n"), cons(bstr, cons(hdr, acc)))));
        }
      } else if (al_truthy(noBody)) {
        const [cv, env2] = xarGoEnvAlloc(sym("__xar_cond"), env);
        const tstr = xarIndentCont(xarGoRenderExpr(tst, env, stbl), pad);
        const hdr = (pad + (al_truthy(isFirst) ? "if " : "} else if ") + cv + " := " + tstr + "; alTruthy(" + cv + ") {\n");
        const bstr = xarGoEmitRetStr(cv, mode, al_wrap((lvl + 1n)), multiRet);
        return xarGoRenderCondChain(rem, mode, lvl, env2, stbl, null, multiRet, cons(bstr, cons(hdr, acc)));
      } else {
        const cstr = xarIndentCont(xarGoRenderCond(tst, env, stbl), pad);
        const hdr = (pad + (al_truthy(isFirst) ? "if " : "} else if ") + cstr + " {\n");
        const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
        return xarGoRenderCondChain(rem, mode, lvl, env, stbl, null, multiRet, cons(bstr, cons(hdr, acc)));
      }
    }
  }
}

/** Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions. */
function xarGoSwitchKeysList(ks, acc) {
  if ((ks === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoSwitchKeysList(tail(ks), cons(xarGoRenderQuote(head(ks)), acc));
  }
}

/** Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns. */
function xarGoRenderSwitchClauses(clauses, mode, lvl, env, stbl, hasDef, multiRet, acc) {
  if ((clauses === null)) {
    const acc2 = (
      ((!al_truthy(hasDef)) && (!(al_equal(mode, "void"))))
        ? cons(
          (xarGoIndent(lvl) + "default:\n" + xarGoEmitRetStr("nil", mode, al_wrap((lvl + 1n)), multiRet)),
          acc
        )
        : acc
    );
    return bytesConcat(reverse(acc2));
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarGoRenderSwitchClauses(rem, mode, lvl, env, stbl, hasDef, multiRet, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const isElse = xarCaseDefaultP(kpat);
      const pad = xarGoIndent(lvl);
      const keys = (al_truthy(isElse) ? null : xarCaseKeys(kpat));
      if (((!al_truthy(isElse)) && (keys === null))) {
        return xarGoRenderSwitchClauses(rem, mode, lvl, env, stbl, hasDef, multiRet, acc);
      } else if ((al_truthy(isElse) && al_truthy(hasDef))) {
        return xarGoRenderSwitchClauses(null, mode, lvl, env, stbl, hasDef, multiRet, acc);
      } else {
        const lbl = (
          al_truthy(isElse)
            ? (pad + "default:\n")
            : (pad + "case " + xarGoSwitchKeysList(keys, null) + ":\n")
        );
        const bstr = xarGoRenderStmts(body, mode, al_wrap((lvl + 1n)), env, stbl, multiRet, null);
        return xarGoRenderSwitchClauses((al_truthy(isElse) ? null : rem), mode, lvl, env, stbl, (al_truthy(hasDef) ? hasDef : isElse), multiRet, cons(bstr, cons(lbl, acc)));
      }
    }
  }
}

/** Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`. */
function xarGoRenderCaseStmt(key, clauses, mode, lvl, env, stbl, multiRet) {
  const pad = xarGoIndent(lvl);
  const kstr = xarIndentCont(xarGoRenderExpr(key, env, stbl), pad);
  const [kv, env2] = xarGoEnvAlloc(sym("__xar_case_k"), env);
  return (pad + kv + " := " + kstr + "\n" + pad + "switch " + kv + " {\n" + xarGoRenderSwitchClauses(clauses, mode, lvl, env2, stbl, null, multiRet, null) + pad + "}\n");
}

/** Render `(match ...)` in Go by binding the scrutinee once and emitting the clause `if`/`else if` chain. */
function xarGoRenderMatchStmt(scrut, clauses, mode, lvl, env, stbl, multiRet) {
  const pad = xarGoIndent(lvl);
  const sstr = xarIndentCont(xarGoRenderExpr(scrut, env, stbl), pad);
  const isAdt = xarMatchAdtInP(clauses, env, stbl);
  const [mv, env2] = xarGoEnvAlloc(sym("__xar_m"), env);
  return (pad + mv + " := " + sstr + "\n" + xarGoRenderMatchClauses(mv, clauses, mode, lvl, env2, stbl, true, isAdt, multiRet, null));
}

/** Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches. */
function xarGoRenderRecvMatchStmt(clauses, mode, lvl, env, stbl, multiRet) {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(clauses, null);
  const pad = xarGoIndent(lvl);
  const isAdt = xarMatchAdtInP(pcls, env, stbl);
  if ((!al_truthy(hasAfter))) {
    const [mv, env2] = xarGoEnvAlloc(sym("__xar_msg"), env);
    return (pad + mv + " := alRecv() // recv-match\n" + (
      (pcls === null)
        ? xarGoEmitPass(mode, lvl, multiRet)
        : xarGoRenderMatchClauses(mv, pcls, mode, lvl, env2, stbl, true, isAdt, multiRet, null)
    ));
  } else {
    const [msgv, env1] = xarGoEnvAlloc(sym("__xar_msg"), env);
    const [mv, env2] = xarGoEnvAlloc(sym("__xar_m"), env1);
    const tstr = xarGoRenderExpr(toE, env, stbl);
    const pad1 = xarGoIndent(al_wrap((lvl + 1n)));
    const astr = xarGoRenderStmts(abody, mode, al_wrap((lvl + 1n)), env1, stbl, multiRet, null);
    const mstr = (
      (pcls === null)
        ? xarGoEmitPass(mode, al_wrap((lvl + 1n)), multiRet)
        : xarGoRenderMatchClauses(mv, pcls, mode, al_wrap((lvl + 1n)), env2, stbl, true, isAdt, multiRet, null)
    );
    return (pad + msgv + " := alRecvTimeout(" + tstr + ") // recv-match\n" + pad + "if " + msgv + " == nil {\n" + astr + pad + "} else {\n" + ((pcls === null) ? "" : (pad1 + mv + " := alAt(" + msgv + ", 1)\n")) + mstr + pad + "}\n");
  }
}

/** Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, handling all control and binding forms. */
function xarGoRenderStmts(stmts, mode, lvl, env, stbl, multiRet, acc) {
  if ((stmts === null)) {
    return bytesConcat(reverse(cons(xarGoEmitPass(mode, lvl, multiRet), acc)));
  } else {
    const cur = head(stmts);
    const rem = tail(stmts);
    if (pairp(rem)) {
      const s1 = xarGoRenderStmts([cur], "void", lvl, env, stbl, null, null);
      return xarGoRenderStmts(rem, mode, lvl, env, stbl, multiRet, cons(s1, acc));
    } else if ((pairp(cur) && symbolp(head(cur)))) {
      const hn = String(head(cur));
      const args = tail(cur);
      if (al_equal(hn, "progn")) {
        if ((args === null)) {
          return bytesConcat(reverse(cons(xarGoEmitPass(mode, lvl, multiRet), acc)));
        } else {
          return xarGoRenderStmts(args, mode, lvl, env, stbl, multiRet, acc);
        }
      } else if (al_equal(hn, "with-arena")) {
        const pad = xarGoIndent(lvl);
        const cbody = ((args === null) ? [null] : args);
        return bytesConcat(reverse(cons((pad + "// with-arena\n" + xarGoRenderStmts(cbody, mode, lvl, env, stbl, multiRet, null)), acc)));
      } else if ((al_truthy(xarStrEq2(hn, "let", "par-let")) && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        const isPar = al_equal(hn, "par-let");
        const pad = xarGoIndent(lvl);
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, acc);
        } else {
          const [pbnds, env2] = xarGoLetPrepLoop(bnds, env, env, stbl, null);
          const cmt = (al_truthy(isPar) ? (pad + "// par-let\n") : "");
          const bstr = (cmt + xarGoEmitLetBnds(pbnds, lvl, null));
          return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, cons(bstr, acc));
        }
      } else if ((al_equal(hn, "let*") && pairp(args))) {
        const bnds = head(args);
        const body = ((tail(args) === null) ? [null] : tail(args));
        if ((!al_truthy(xarProperListP(bnds)))) {
          return xarGoRenderStmts(body, mode, lvl, env, stbl, multiRet, acc);
        } else {
          const [env2, bstr] = xarGoLetstarEmitLoop(bnds, lvl, env, stbl, null);
          return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, cons(bstr, acc));
        }
      } else if ((al_truthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(tail(args)))) {
        const vars = head(args);
        const prod = head(tail(args));
        const body = ((tail(tail(args)) === null) ? [null] : tail(tail(args)));
        const [env2, bstr] = xarGoEmitMvlet(vars, prod, lvl, env, stbl);
        return xarGoRenderStmts(body, mode, lvl, env2, stbl, multiRet, cons(bstr, acc));
      } else if (al_equal(hn, "if")) {
        const n = xarProperListLen(args);
        if ((n < 2n)) {
          return bytesConcat(reverse(cons(xarGoEmitPass(mode, lvl, multiRet), acc)));
        } else {
          const tst = head(args);
          const thn = head(tail(args));
          const els = ((n >= 3n) ? head(tail(tail(args))) : null);
          const s = xarGoRenderIfChain(tst, thn, els, mode, lvl, env, stbl, true, multiRet, null);
          return bytesConcat(reverse(cons(s, acc)));
        }
      } else if (al_equal(hn, "cond")) {
        return bytesConcat(reverse(cons(xarGoRenderCondChain(args, mode, lvl, env, stbl, true, multiRet, null), acc)));
      } else if (al_equal(hn, "->>")) {
        return xarGoRenderStmts([xarDesugarThread(args, env)], mode, lvl, env, stbl, multiRet, acc);
      } else if ((al_equal(hn, "case") && pairp(args))) {
        return bytesConcat(reverse(cons(xarGoRenderCaseStmt(head(args), tail(args), mode, lvl, env, stbl, multiRet), acc)));
      } else if ((al_equal(hn, "match") && pairp(args))) {
        return bytesConcat(reverse(cons(xarGoRenderMatchStmt(head(args), tail(args), mode, lvl, env, stbl, multiRet), acc)));
      } else if ((al_equal(hn, "recv-match") && pairp(args))) {
        return bytesConcat(reverse(cons(xarGoRenderRecvMatchStmt(args, mode, lvl, env, stbl, multiRet), acc)));
      } else if (al_equal(hn, "error")) {
        const pad = xarGoIndent(lvl);
        const vals = xarGoRenderExprList(args, env, stbl, null);
        const argS = al_list_head_or(vals, "\"error\"");
        return bytesConcat(reverse(cons((pad + "panic(" + argS + ")\n"), acc)));
      } else if ((al_equal(hn, "setq") && (xarProperListLen(args) === 2n) && symbolp(head(args)))) {
        const pad = xarGoIndent(lvl);
        const vnm = xarGoEnvLookup(String(head(args)), env, stbl);
        const val = xarIndentCont(xarGoRenderExpr(head(tail(args)), env, stbl), pad);
        const asgn = (pad + vnm + " = " + val + "\n");
        const tail_2 = (al_equal(mode, "void") ? "" : (pad + "return " + vnm + "\n"));
        return bytesConcat(reverse(cons((asgn + tail_2), acc)));
      } else if ((al_equal(hn, "while") && pairp(args))) {
        const pad = xarGoIndent(lvl);
        const cstr = xarIndentCont(xarGoRenderCond(head(args), env, stbl), pad);
        const bstr = xarGoRenderStmts(tail(args), "void", al_wrap((lvl + 1n)), env, stbl, null, null);
        const loopS = (pad + "for " + cstr + " {\n" + bstr + pad + "}\n");
        const tail_2 = (al_equal(mode, "void") ? "" : xarGoEmitRetStr("nil", mode, lvl, multiRet));
        return bytesConcat(reverse(cons((loopS + tail_2), acc)));
      } else if (al_equal(hn, "catch-return")) {
        const pad = xarGoIndent(lvl);
        const cbody = ((args === null) ? [null] : args);
        const bstr = xarGoRenderStmts(cbody, "ret", al_wrap((lvl + 1n)), env, stbl, null, null);
        const call = ("alCatchReturn(func() any {\n" + bstr + pad + "})");
        return bytesConcat(reverse(cons(xarGoEmitRetStr(call, mode, lvl, multiRet), acc)));
      } else if (al_equal(hn, "return-val")) {
        const pad = xarGoIndent(lvl);
        const vstr = ((args === null) ? "nil" : xarIndentCont(xarGoRenderExpr(head(args), env, stbl), pad));
        return bytesConcat(reverse(cons((pad + "alReturnVal(" + vstr + ")\n"), acc)));
      } else if (al_equal(hn, "values")) {
        const vals = xarGoRenderExprList(args, env, stbl, null);
        const n = xarProperListLen(vals);
        const pad = xarGoIndent(lvl);
        if (al_equal(mode, "void")) {
          return bytesConcat(reverse(cons((pad + "_ = alValues(" + xarIndentCont(stringJoin(vals, ", "), pad) + ")\n"), acc)));
        } else if ((n === 0n)) {
          return bytesConcat(reverse(cons((pad + "return nil\n"), acc)));
        } else if ((n === 1n)) {
          return bytesConcat(reverse(cons((pad + "return " + xarIndentCont(head(vals), pad) + "\n"), acc)));
        } else if (al_truthy(multiRet)) {
          return bytesConcat(reverse(cons((pad + "return " + xarIndentCont(stringJoin(vals, ", "), pad) + "\n"), acc)));
        } else {
          return bytesConcat(reverse(cons((pad + "return alValues(" + xarIndentCont(stringJoin(vals, ", "), pad) + ")\n"), acc)));
        }
      } else {
        const estr = xarGoRenderExpr(cur, env, stbl);
        return bytesConcat(reverse(cons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)));
      }
    } else {
      const estr = xarGoRenderExpr(cur, env, stbl);
      return bytesConcat(reverse(cons(xarGoEmitRetStr(estr, mode, lvl, multiRet), acc)));
    }
  }
}

/** Bind function or lambda parameters into Go scope, collecting Go types, `&rest`/dotted variadic flags, refinements, and `!unique` notes. */
function xarGoBindParamsLoop(ps, env, stbl, accN, accT, accP, accU) {
  const kw = xarEnvKw(env);
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  } else if ((pairp(ps) && symbolp(head(ps)) && al_equal(stringDowncase(String(head(ps))), "&rest"))) {
    if (pairp(tail(ps))) {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(tail(ps)));
      const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
      const tys = (al_truthy(hasTy) ? xarGoRenderType(ty, kw, env, stbl) : "any");
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      return [reverse(cons(nm, accN)), reverse(cons(tys, accT)), true, reverse(naccP), reverse(accU), env2];
    } else {
      return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
    }
  } else if (pairp(ps)) {
    const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
    const [nm, env2] = xarGoEnvAllocWild(sym_2, env);
    const tys = (al_truthy(hasTy) ? xarGoRenderType(ty, kw, env, stbl) : "any");
    const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
    const naccU = (
      (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
        ? cons((nm + ": " + String(ty)), accU)
        : accU
    );
    return xarGoBindParamsLoop(tail(ps), env2, stbl, cons(nm, accN), cons(tys, accT), naccP, naccU);
  } else if (symbolp(ps)) {
    const [nm, env2] = xarGoEnvAllocWild(ps, env);
    return [reverse(cons(nm, accN)), reverse(cons("any", accT)), true, reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), null, reverse(accP), reverse(accU), env];
  }
}

/** Bind a parameter list in a fresh local used-set before merging top-level reservations so parameters shadow globals cleanly. */
function xarGoBindParams(params, env0, stbl) {
  const topUsed = xarEnvUsed(env0);
  const paramEnv0 = xarEnvWithUsed(env0, new Map());
  const [pnames, ptypes, hasRest, preqs, uniqPs, env1Raw] = xarGoBindParamsLoop(params, paramEnv0, stbl, null, null, null, null);
  const env1 = xarEnvWithUsed(env1Raw, xarMergeUsedLoop(mapKeys(topUsed), xarEnvUsed(env1Raw)));
  return [pnames, ptypes, hasRest, preqs, uniqPs, env1];
}

/** Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters. */
function xarGoFmtParams(pnames, ptypes, hasRest, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    const nm = head(pnames);
    const ty = head(ptypes);
    const isLast = al_bool((tail(pnames) === null));
    const entry = ((al_truthy(hasRest) && al_truthy(isLast)) ? (nm + " ..." + ty) : (nm + " " + ty));
    return xarGoFmtParams(tail(pnames), tail(ptypes), hasRest, cons(entry, acc));
  }
}

/** Emit `alAssert(..., kind)` statements for function `requires` preconditions or `ensures` postconditions in Go. */
function xarGoRenderContractAsserts(exprs, kind, env, stbl, acc) {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarGoRenderCond(head(exprs), env, stbl);
    const line = ("\talAssert(" + es + ", \"" + kind + "\")\n");
    return xarGoRenderContractAsserts(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Emit Go `// kind: expr` comments for `decreases` measures or multi-return `ensures` contracts. */
function xarGoRenderContractComments(exprs, kind, env, stbl, acc) {
  if ((exprs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const es = xarSanitizeComment(xarGoRenderExpr(head(exprs), env, stbl), null);
    const line = ("\t// " + kind + ": " + es + "\n");
    return xarGoRenderContractComments(tail(exprs), kind, env, stbl, cons(line, acc));
  }
}

/** Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant. */
function xarGoRenderDefunEnv(form, kindTag, env0, stbl) {
  const [_fnSym, fnRaw, tparams] = xarSplitFnHdr(head(tail(form)));
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarEnvKw(env0);
  const cm = xarEnvCurmod(env0);
  const baseFn = xarGoSanitizeIdent(fnRaw, kw);
  const fnName = (
    ((!(cm === null)) && (!(al_truthy(xarGoSoleModP(cm, stbl)))))
      ? xarGoFixHead((xarGoModFlatPfx(cm, kw) + "__" + baseFn), kw)
      : baseFn
  );
  const modCtx = xarEnvToModCtx(env0);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, true);
  const tdecl = xarGoFmtTparamsDecl(tvars, null);
  const stblTp = xarStblWithTpset(stbl, tpset);
  if ((!((params === null) || pairp(params) || symbolp(params)))) {
    return ("var " + fnName + " = " + xarGoRenderExpr(params, env0, stbl) + "\n\n");
  } else {
    const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEx(rest);
    const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
    const [pnames, ptypes, hasRest, paramReqs, uniqPs, env1] = xarGoBindParams(params, env0, stblTp);
    const reqs = xarAppendFast(paramReqs, reqs0);
    const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
    const inferredMv = (al_truthy(hasRet) ? 0n : xarGoBodyValuesArity(body));
    const multiRet = al_or(
      (al_truthy(hasRet) ? xarGoMultiRetTyP(retTyExpr) : null),
      () => al_bool((inferredMv >= 2n))
    );
    const retAnn = (al_truthy(hasRet) ? xarGoRenderRetTypeTp(retTyExpr, kw, env1, stblTp, tpset) : ((inferredMv >= 2n) ? xarGoAnyTuple(inferredMv, null) : "any"));
    const retSp = ((al_len(retAnn) === 0n) ? "" : (" " + retAnn));
    const uniqAll = (
      (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
        ? xarAppendFast(uniqPs, [("-> " + String(retTyExpr))])
        : uniqPs
    );
    const capS = (al_truthy(hasCap) ? xarFmtCapSpec(capSpec) : null);
    const kindCmt = (al_equal(kindTag, "local") ? "// local\n" : (al_equal(kindTag, "macro") ? "// macro\n" : ""));
    const capCmt = ((capS === null) ? "" : ("// !caps: " + xarSanitizeComment(capS, null) + "\n"));
    const uniqCmt = (
      (uniqAll === null)
        ? ""
        : ("// !unique: " + xarSanitizeComment(stringJoin(uniqAll, ", "), null) + "\n")
    );
    const decS = xarGoRenderContractComments(decs, "decreases", env1, stblTp, null);
    const reqS = xarGoRenderContractAsserts(reqs, "requires", env1, stblTp, null);
    const pstr = xarGoFmtParams(pnames, ptypes, hasRest, null);
    const bstr = ((ens === null) ? xarGoRenderStmts(body, "ret", 1n, env1, stblTp, multiRet, null) : (al_truthy(multiRet) ? (xarGoRenderContractComments(ens, "ensures", env1, stblTp, null) + xarGoRenderStmts(body, "ret", 1n, env1, stblTp, multiRet, null)) : (() => {
      const [resNm, envEns] = xarGoEnvAlloc(sym("result"), env1);
      const resBind = (
        ((tail(body) === null) && (!al_truthy(xarGoCompoundFormP(head(body)))))
          ? ("\t" + resNm + " := " + xarGoRenderExpr(head(body), env1, stblTp) + "\n")
          : ("\t" + resNm + " := func()" + retSp + " {\n" + xarGoRenderStmts(body, "ret", 2n, env1, stblTp, null, null) + "\t}()\n")
      );
      return (resBind + xarGoRenderContractAsserts(ens, "ensures", envEns, stblTp, null) + "\treturn " + resNm + "\n");
    })()));
    return (kindCmt + capCmt + uniqCmt + "func " + fnName + tdecl + "(" + pstr + ")" + retSp + " {\n" + decS + reqS + bstr + "}\n\n");
  }
}

/** Convert generic type parameter names to PascalCase Go type parameter identifiers. */
function xarGoPascalTparams(tparams, kw, acc) {
  if ((tparams === null)) {
    return reverse(acc);
  } else {
    return xarGoPascalTparams(tail(tparams), kw, cons(xarGoPascalIdent(head(tparams), kw), acc));
  }
}

/** Format Go generic type parameter declarations as `[T any, U any]` when non-empty. */
function xarGoFmtTparamsDecl(tvars, acc) {
  if ((tvars === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return ("[" + stringJoin(reverse(acc), ", ") + "]");
    }
  } else {
    return xarGoFmtTparamsDecl(tail(tvars), cons((head(tvars) + " any"), acc));
  }
}

/** Format Go generic type argument applications as `[T, U]` when non-empty. */
function xarGoFmtTparamsUse(tvars) {
  if ((tvars === null)) {
    return "";
  } else {
    return ("[" + stringJoin(tvars, ", ") + "]");
  }
}

/** Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields. */
function xarGoPrepStructFields(fields, env, stbl, kw, slow, tpset, accFn, accPn, accT, seenF) {
  if ((fields === null)) {
    return [reverse(accFn), reverse(accPn), reverse(accT)];
  } else {
    const [fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    const fbase = xarGoFieldName(String(fsym), kw);
    const fnm = (seenF.has(fbase) ? xarMangleFresh(fbase, 2n, seenF, seenF) : fbase);
    const pnm = xarGoSanitizeIdent(String(fsym), kw);
    const fty0 = (al_truthy(hasTy) ? xarGoRenderTypeTp(ty, kw, env, stbl, tpset) : "any");
    const isSelf = (
      al_truthy(hasTy)
        ? (
          al_bool((!(slow === null))) &&
          (
            (symbolp(ty) && al_equal(stringDowncase(String(ty)), slow)) ||
            (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(String(head(ty))), slow)))
          )
        )
        : null
    );
    const fty = (al_truthy(isSelf) ? ("*" + fty0) : fty0);
    return xarGoPrepStructFields(tail(fields), env, stbl, kw, slow, tpset, cons(fnm, accFn), cons(pnm, accPn), cons(fty, accT), mapPut(seenF, fnm, true));
  }
}

/** Format Go struct field declarations as tab-indented `Field Type` lines. */
function xarGoStructFieldLines(fnames, ftypes, acc) {
  if ((fnames === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xarGoStructFieldLines(tail(fnames), tail(ftypes), cons(("\t" + head(fnames) + " " + head(ftypes) + "\n"), acc));
  }
}

/** Format constructor parameter declarations as comma-separated `name Type` pairs for Go `make<Struct>` helpers. */
function xarGoCtorParams(pnames, ftypes, acc) {
  if ((pnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoCtorParams(tail(pnames), tail(ftypes), cons((head(pnames) + " " + head(ftypes)), acc));
  }
}

/** Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors. */
function xarGoCtorInits(fnames, pnames, acc) {
  if ((fnames === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarGoCtorInits(tail(fnames), tail(pnames), cons((head(fnames) + ": " + head(pnames)), acc));
  }
}

/** Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined. */
function xarGoRenderDefstructEnv(form, env, stbl) {
  const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cm = xarEnvCurmod(env);
  const slow = stringDowncase(snameRaw);
  const cname = xarGoLookupPascal(snameRaw, env, stbl, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, true);
  const tdecl = xarGoFmtTparamsDecl(tvars, null);
  const tuse = xarGoFmtTparamsUse(tvars);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const fields = xarStructFieldsCtx(form, stblTp, ((tpset === null) ? new Map() : tpset), xarEnvToModCtx(env));
  const [fnames, pnames, ftypes] = xarGoPrepStructFields(fields, env, stblTp, kw, slow, tpset, null, null, null, new Map());
  const tdef = (
    (fnames === null)
      ? ("type " + cname + tdecl + " struct{}\n\n")
      : ("type " + cname + tdecl + " struct {\n" + xarGoStructFieldLines(fnames, ftypes, null) + "}\n\n")
  );
  const makeRaw = ("make-" + snameRaw);
  const userHasMake = al_bool((!(xarEnvRmap(env).get(makeRaw) === null)));
  const makeBase = xarGoSanitizeIdent(makeRaw, kw);
  const makeFn = (
    ((!(cm === null)) && (!(al_truthy(xarGoSoleModP(cm, stbl)))))
      ? xarGoFixHead((xarGoModFlatPfx(cm, kw) + "__" + makeBase), kw)
      : makeBase
  );
  const ctor = (
    al_truthy(userHasMake)
      ? ""
      : ("func " + makeFn + tdecl + "(" + xarGoCtorParams(pnames, ftypes, null) + ") " + cname + tuse + " {\n" + "\treturn " + cname + tuse + "{" + xarGoCtorInits(fnames, pnames, null) + "}\n" + "}\n\n")
  );
  return (tdef + ctor);
}

/** Render each `(data ...)` ADT variant as a Go struct type implementing the parent sum type's unexported marker method. */
function xarGoRenderDataVariants(variants, env, tname, tvars, tpset, stbl, kw, acc) {
  if ((variants === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const v = head(variants);
    const vraw = (pairp(v) ? String(head(v)) : String(v));
    const vname = xarGoLookupPascal(vraw, env, stbl, kw);
    const fields = (pairp(v) ? tail(v) : null);
    const tdecl = xarGoFmtTparamsDecl(tvars, null);
    const tuse = xarGoFmtTparamsUse(tvars);
    const marker = ("is" + tname + "()");
    const [fnames, _pnames, ftypes] = xarGoPrepStructFields(fields, env, stbl, kw, null, tpset, null, null, null, new Map());
    const vdef = (
      (fnames === null)
        ? ("type " + vname + tdecl + " struct{}\n\n" + "func (" + vname + tuse + ") " + marker + " {}\n\n")
        : ("type " + vname + tdecl + " struct {\n" + xarGoStructFieldLines(fnames, ftypes, null) + "}\n\n" + "func (" + vname + tuse + ") " + marker + " {}\n\n")
    );
    return xarGoRenderDataVariants(tail(variants), env, tname, tvars, tpset, stbl, kw, cons(vdef, acc));
  }
}

/** Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant struct types. */
function xarGoRenderDataEnv(form, env, stbl) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const tname = xarGoLookupPascal(tnameRaw, env, stbl, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, true);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const tdecl = xarGoFmtTparamsDecl(tvars, null);
  const iface = ("type " + tname + tdecl + " interface {\n\tis" + tname + "()\n}\n\n");
  const vdefs = xarGoRenderDataVariants(tail(tail(form)), env, tname, tvars, tpset, stblTp, kw, null);
  return (iface + vdefs);
}

/** Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias. */
function xarGoRenderTypeAliasEnv(form, env, stbl) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarEnvKw(env);
  const cname = xarGoLookupPascal(tnameRaw, env, stbl, kw);
  const [tvars, tpset] = xarDisambigTparams(tparams, kw, true);
  const tdecl = xarGoFmtTparamsDecl(tvars, null);
  const stblTp = xarStblWithTpset(stbl, tpset);
  const rhs = xarGoRenderTypeTp(head(tail(tail(form))), kw, env, stblTp, tpset);
  return ("type " + cname + tdecl + " = " + rhs + "\n\n");
}

/** Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file. */
function xarGoRenderImport(args, stbl) {
  if (((args === null) || (!symbolp(head(args))))) {
    return "";
  } else {
    const mraw = String(head(args));
    const mlow = stringDowncase(mraw);
    if (al_truthy(xarInlineModP(mlow, stbl))) {
      return "";
    } else {
      const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(args), null, null, null, null);
      const ap = (al_truthy(hasAl) ? (" as " + String(alias)) : "");
      const op = (
        (al_truthy(hasOn) && al_truthy(xarProperListP(onlys)))
          ? (" (" + stringJoin(xarExportNames(onlys, null), ", ") + ")")
          : ""
      );
      return ("// import " + xarSanitizeComment((mraw + ap + op), null) + "\n\n");
    }
  }
}

/** Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body. */
function xarGoRenderModuleEnv(form, env, stbl, annotate, docmap, docPfx) {
  const mname = String(head(tail(form)));
  const mlow = stringDowncase(mname);
  const body = tail(tail(form));
  const menv0 = xarEnvWithMod(xarEnvWithUsed(xarGoEnvEmpty(stbl), xarEnvUsed(env)), mlow, new Map(), new Map());
  const menv = xarGoEnvSeedTopDefs(body, menv0, stbl);
  const bstr = xarGoRenderTopLoop(body, stbl, annotate, menv, docmap, docPfx, 0n, null);
  return ("// module " + xarSanitizeComment(mname, null) + "\n\n" + bstr);
}

/** Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks. */
function xarGoRenderTopForm(f, env, stbl, annotate, docmap, docPfx, idx) {
  if ((pairp(f) && symbolp(head(f)))) {
    const hn = String(head(f));
    const flen = xarProperListLen(f);
    if (((flen >= 3n) &&
      (((al_equal(hn, "defun") ||
            al_equal(hn, "defun-local") ||
            al_equal(hn, "def") ||
            al_equal(hn, "def-")) &&
          al_truthy(xarFnHdrP(head(tail(f))))) ||
        (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
      const ktag = (al_truthy(xarStrEq2(hn, "defun-local", "def-")) ? "local" : (al_equal(hn, "defmacro") ? "macro" : "pub"));
      return xarGoRenderDefunEnv(f, ktag, env, stbl);
    } else if ((al_truthy(xarStrEq2(hn, "defstruct", "struct")) &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarGoRenderDefstructEnv(f, env, stbl);
    } else if ((al_equal(hn, "data") &&
      (flen >= 2n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarGoRenderDataEnv(f, env, stbl);
    } else if ((al_equal(hn, "type") &&
      (flen >= 3n) &&
      (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
      return xarGoRenderTypeAliasEnv(f, env, stbl);
    } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const vnm = xarGoSanitizeIdent(String(head(tail(f))), xarEnvKw(env));
      const vval = ((flen >= 3n) ? xarGoRenderExpr(head(tail(tail(f))), env, stbl) : "nil");
      return ("var " + vnm + " = " + vval + "\n\n");
    } else if (al_equal(hn, "export")) {
      return ("// export: " + xarSanitizeComment(stringJoin(xarExportNames(tail(f), null), ", "), null) + "\n\n");
    } else if (al_equal(hn, "import")) {
      return xarGoRenderImport(tail(f), stbl);
    } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
      const cpfx = (al_equal(docPfx, "t:") ? ("m:" + String(idx) + ":") : "");
      return xarGoRenderModuleEnv(f, env, stbl, annotate, docmap, cpfx);
    } else {
      return ("func init() {\n" + xarGoRenderStmts([f], "void", 1n, env, stbl, null, null) + "}\n\n");
    }
  } else {
    return ("func init() {\n" + xarGoRenderStmts([f], "void", 1n, env, stbl, null, null) + "}\n\n");
  }
}

/** Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines. */
function xarGoRenderTopLoop(forms, stbl, annotate, env, docmap, docPfx, idx, acc) {
  if ((forms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const f = head(forms);
    const isImp = (pairp(f) && (symbolp(head(f)) && al_equal(String(head(f)), "import")));
    const env2 = (al_truthy(isImp) ? xarGoEnvApplyImport(env, f, stbl) : env);
    const code = xarGoRenderTopForm(f, env, stbl, annotate, docmap, docPfx, idx);
    if ((al_truthy(isImp) && (al_len(code) === 0n))) {
      return xarGoRenderTopLoop(tail(forms), stbl, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), acc);
    } else {
      const ann = (al_truthy(annotate) ? xarAnnotateLine(f, "go") : "");
      const doc = xarRenderDocblockFor(f, docmap, docPfx, idx, "go");
      return xarGoRenderTopLoop(tail(forms), stbl, annotate, env2, docmap, docPfx, al_wrap((idx + 1n)), cons(code, cons(doc, cons(ann, acc))));
    }
  }
}

/** Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set. */
function xarGoPreludeCode(used) {
  return (((used.has("AlSym") || used.has("alSym")) ? "type AlSym string\n\n" : "") + (used.has("AlPid") ? "type AlPid any\n\n" : "") + (
    (used.has("AlPair") ||
      used.has("alCons") ||
      used.has("alHead") ||
      used.has("alTail") ||
      used.has("alIsPair"))
      ? "type AlPair struct {\n\tHead any\n\tTail any\n}\n\n"
      : ""
  ) + (used.has("alSym") ? "func alSym(s string) AlSym { return AlSym(s) }\n" : "") + (
    used.has("alTruthy")
      ? "func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n"
      : ""
  ) + (
    used.has("alAnd")
      ? "func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n"
      : ""
  ) + (
    used.has("alOr")
      ? "func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n"
      : ""
  ) + (
    used.has("alEq")
      ? ("func alEq(a, b any) (eq bool) {\n" + "\tswitch a.(type) {\n" + "\tcase []any, map[any]any:\n" + "\t\treturn false\n" + "\t}\n" + "\tdefer func() {\n" + "\t\tif recover() != nil {\n" + "\t\t\teq = false\n" + "\t\t}\n" + "\t}()\n" + "\treturn a == b\n" + "}\n")
      : ""
  ) + (
    used.has("alEqual")
      ? ("func alEqual(a, b any) bool { // structural equality\n" + "\tswitch x := a.(type) {\n" + "\tcase []any:\n" + "\t\ty, ok := b.([]any)\n" + "\t\tif !ok || len(x) != len(y) {\n" + "\t\t\treturn false\n" + "\t\t}\n" + "\t\tfor i := range x {\n" + "\t\t\tif !alEqual(x[i], y[i]) {\n" + "\t\t\t\treturn false\n" + "\t\t\t}\n" + "\t\t}\n" + "\t\treturn true\n" + "\tcase map[any]any:\n" + "\t\ty, ok := b.(map[any]any)\n" + "\t\tif !ok || len(x) != len(y) {\n" + "\t\t\treturn false\n" + "\t\t}\n" + "\t\tfor k, v := range x {\n" + "\t\t\tyv, exists := y[k]\n" + "\t\t\tif !exists || !alEqual(v, yv) {\n" + "\t\t\t\treturn false\n" + "\t\t\t}\n" + "\t\t}\n" + "\t\treturn true\n" + "\tdefault:\n" + "\t\treturn alEq(a, b)\n" + "\t}\n" + "}\n")
      : ""
  ) + (
    used.has("alDiv")
      ? "func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n"
      : ""
  ) + (
    used.has("alMod")
      ? "func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n"
      : ""
  ) + (
    used.has("alWrap")
      ? "func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n"
      : ""
  ) + (
    used.has("alAt")
      ? ("func alAt(v any, i int64) any {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn int64(x[i])\n" + "\tcase []any:\n" + "\t\tif i < 0 { i += int64(len(x)) }\n" + "\t\treturn x[i]\n" + "\tdefault:\n" + "\t\treturn nil\n" + "\t}\n" + "}\n")
      : ""
  ) + (used.has("alVecRef") ? "func alVecRef(v any, i int64) any { return alAt(v, i) }\n" : "") + (
    used.has("alVecGetOr")
      ? ("func alVecGetOr(v any, i any, d any) any {\n" + "\txs, ok := v.([]any)\n" + "\tif !ok {\n" + "\t\tpanic(\"vec-get-or: expected vec\")\n" + "\t}\n" + "\tvar idx int64\n" + "\tswitch iv := i.(type) {\n" + "\tcase int64:\n" + "\t\tidx = iv\n" + "\tcase int:\n" + "\t\tidx = int64(iv)\n" + "\tdefault:\n" + "\t\tpanic(\"vec-get-or: expected integer index\")\n" + "\t}\n" + "\tif idx < 0 {\n" + "\t\tidx += int64(len(xs))\n" + "\t}\n" + "\tif idx < 0 || idx >= int64(len(xs)) {\n" + "\t\treturn d\n" + "\t}\n" + "\treturn xs[idx]\n" + "}\n")
      : ""
  ) + (
    used.has("alLen")
      ? ("func alLen(v any) int64 {\n" + "\tswitch x := v.(type) {\n" + "\tcase string:\n" + "\t\treturn int64(len(x))\n" + "\tcase []any:\n" + "\t\treturn int64(len(x))\n" + "\tcase map[any]any:\n" + "\t\treturn int64(len(x))\n" + "\tdefault:\n" + "\t\treturn 0\n" + "\t}\n" + "}\n")
      : ""
  ) + (
    used.has("alSub")
      ? ("func alSub(s any, i, j int64) any {\n" + "\tswitch x := s.(type) {\n" + "\tcase string:\n" + "\t\treturn x[i:j]\n" + "\tcase []any:\n" + "\t\treturn x[i:j]\n" + "\tdefault:\n" + "\t\treturn nil\n" + "\t}\n" + "}\n")
      : ""
  ) + (
    used.has("alInt")
      ? ("func alInt(x any) int64 {\n" + "\tswitch v := x.(type) {\n" + "\tcase int64:\n" + "\t\treturn v\n" + "\tcase float64:\n" + "\t\treturn int64(v)\n" + "\tdefault:\n" + "\t\treturn 0\n" + "\t}\n" + "}\n")
      : ""
  ) + (
    used.has("alStr")
      ? "func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n"
      : ""
  ) + (
    used.has("alCat")
      ? "func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n"
      : ""
  ) + (used.has("alCons") ? "func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n" : "") + (used.has("alHead") ? "func alHead(x any) any { return x.(AlPair).Head }\n" : "") + (
    used.has("alListHeadOr")
      ? ("func alListHeadOr(xs any, d any) any {\n" + "\tif xs == nil {\n" + "\t\treturn d\n" + "\t}\n" + "\tswitch v := xs.(type) {\n" + "\tcase AlPair:\n" + "\t\treturn v.Head\n" + "\tcase []any:\n" + "\t\tif len(v) == 0 {\n" + "\t\t\treturn d\n" + "\t\t}\n" + "\t\treturn v[0]\n" + "\tdefault:\n" + "\t\tpanic(\"list-head-or: expected list\")\n" + "\t}\n" + "}\n")
      : ""
  ) + (used.has("alTail") ? "func alTail(x any) any { return x.(AlPair).Tail }\n" : "") + (used.has("alIsPair") ? "func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n" : "") + (used.has("alIsVec") ? "func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n" : "") + (used.has("alList") ? "func alList(xs ...any) []any { return xs }\n" : "") + (used.has("alGet") ? "func alGet(m map[any]any, k any) any { return m[k] }\n" : "") + (
    used.has("alMapGetOr")
      ? ("func alMapGetOr(m any, k any, d any) any {\n" + "\tmp, ok := m.(map[any]any)\n" + "\tif !ok {\n" + "\t\tpanic(\"map-get-or: expected map\")\n" + "\t}\n" + "\tif v, found := mp[k]; found {\n" + "\t\treturn v\n" + "\t}\n" + "\treturn d\n" + "}\n")
      : ""
  ) + (
    used.has("alPut")
      ? ("func alPut(m any, k, v any) any {\n" + "\tif mp, ok := m.(map[any]any); ok {\n" + "\t\tout := make(map[any]any, len(mp)+1)\n" + "\t\tfor mk, mv := range mp { out[mk] = mv }\n" + "\t\tout[k] = v\n" + "\t\treturn out\n" + "\t}\n" + "\treturn m\n" + "}\n")
      : ""
  ) + (
    used.has("alHas")
      ? "func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n"
      : ""
  ) + (
    used.has("alDel")
      ? ("func alDel(m map[any]any, k any) map[any]any {\n" + "\tout := make(map[any]any, len(m))\n" + "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n" + "\treturn out\n" + "}\n")
      : ""
  ) + (used.has("alApply") ? "func alApply(fn any, args any) any { _ = args; return fn }\n" : "") + (
    used.has("alAssert")
      ? "func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n"
      : ""
  ) + (
    used.has("alBigInt")
      ? "func alBigInt(s string) any { return s } // arbitrary-precision Alien integer\n"
      : ""
  ) + (used.has("alNaN") ? "func alNaN() float64 { var z float64; return z / z }\n" : "") + (
    used.has("alInf")
      ? "func alInf(sign float64) float64 { var z float64; return sign / z }\n"
      : ""
  ) + (
    used.has("alCatchReturn")
      ? ("func alCatchReturn(fn func() any) (res any) {\n" + "\tdefer func() {\n" + "\t\tif r := recover(); r != nil {\n" + "\t\t\tres = r\n" + "\t\t}\n" + "\t}()\n" + "\treturn fn()\n" + "}\n")
      : ""
  ) + (used.has("alReturnVal") ? "func alReturnVal(v any) any { panic(v) }\n" : "") + (
    used.has("alFuture")
      ? "func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n"
      : ""
  ) + (used.has("alForce") ? "func alForce(ch chan any) any { return <-ch }\n" : "") + (used.has("alRecv") ? "func alRecv() any { return nil }\n" : "") + (used.has("alRecvTimeout") ? "func alRecvTimeout(ms int64) any { _ = ms; return nil }\n" : "") + (used.has("alQuasiquote") ? "func alQuasiquote(x any) any { return x }\n" : "") + (used.has("alUnquote") ? "func alUnquote(x any) any { return x }\n" : "") + (used.has("alUnquoteSplice") ? "func alUnquoteSplice(x any) any { return x }\n" : "") + (used.has("alValues") ? "func alValues(xs ...any) []any { return xs }\n" : ""));
}

/** Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude. */
function xarGoRenderPrelude(body) {
  const names = xarHelpersUsedLoop(xarGoHelperNames(), body, null);
  const u0 = xarListToSet(names);
  const u1 = ((u0.has("alAnd") || u0.has("alOr")) ? mapPut(u0, "alTruthy", true) : u0);
  const u2 = (u1.has("alVecRef") ? mapPut(u1, "alAt", true) : u1);
  const u2b = (u2.has("alEqual") ? mapPut(u2, "alEq", true) : u2);
  const u3 = (al_truthy(xarStrContainsP(body, "AlSym")) ? mapPut(u2b, "AlSym", true) : u2b);
  const u4 = (al_truthy(xarStrContainsP(body, "AlPid")) ? mapPut(u3, "AlPid", true) : u3);
  const u5 = (
    (al_truthy(xarStrContainsP(body, "AlPair")) || u4.has("alListHeadOr"))
      ? mapPut(u4, "AlPair", true)
      : u4
  );
  if ((al_len(mapKeys(u5)) === 0n)) {
    return "";
  } else {
    return ("// Alien semantics helpers used below\n" + xarGoPreludeCode(u5) + "\n");
  }
}

/** Emit the Go view summary header comment, optional effect list, and `package <name>` declaration. */
function xarGoRenderBanner(stats, pkgName) {
  const df = al_at(stats, 0n);
  const st = al_at(stats, 1n);
  const ef = al_at(stats, 2n);
  const head_2 = ("// [Alien pure view (go) | " + String(df) + " fns, " + String(st) + " structs | " + String(ef) + " effectful]\n");
  const eff = xarFormatEffects(stats);
  const effLine = ((eff === null) ? "" : ("// effects: " + eff + "\n"));
  return (head_2 + effLine + "package " + pkgName + "\n\n");
}

/** Full Go rendering pipeline combining prescan, injective mangling, sole-module package detection, selective prelude, and UTF-8 sanitization. */
function xarRenderGoProgramFull(forms, annotate, cases, docs) {
  const r = (() => {
    const stats = xarPrescanWithCases(forms, cases);
    const kw = xarGoBuildMangle(forms);
    const soleMod = xarGoDetectSoleMod(forms);
    const pkgName = xarGoPkgName(soleMod, kw);
    const stbl0 = xarFixPascalCollisions(mapPut(al_at(stats, 7n), "__kw_go", kw));
    const stbl = ((soleMod === null) ? stbl0 : mapPut(stbl0, "__go_sole_mod", soleMod));
    const banner = xarGoRenderBanner(stats, pkgName);
    const env0 = xarGoEnvSeedTopDefs(forms, xarGoEnvEmpty(stbl), stbl);
    const body = xarGoRenderTopLoop(forms, stbl, annotate, env0, docs, "t:", 0n, null);
    const prelude = xarGoRenderPrelude(body);
    const out = xarGoFixUtf8(((al_len(body) === 0n) ? banner : (banner + prelude + body)));
    return [out, al_at(stats, 0n), al_at(stats, 1n), al_at(stats, 2n), xarCountLines(out)];
  })();
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Render parsed Alien forms to Go without raw-source docblocks. */
function xarRenderGoProgram(forms, annotate, cases) {
  return xarRenderGoProgramFull(forms, annotate, cases, new Map());
}

/** Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks. */
function xarRenderGoProgramSrc(src, forms, annotate) {
  return xarRenderGoProgramFull(forms, annotate, xarScanDeclCases(src), xarScanDocblocks(src));
}

/** Erlang reserved keywords (OTP 27+, including maybe/else) */
/** @returns {ReadonlyMap<unknown, unknown>} */
function xarErlKw() {
  return xarListToSet([
    "after",
    "and",
    "andalso",
    "band",
    "begin",
    "bnot",
    "bor",
    "bsl",
    "bsr",
    "bxor",
    "case",
    "catch",
    "cond",
    "div",
    "end",
    "fun",
    "if",
    "let",
    "not",
    "of",
    "or",
    "orelse",
    "receive",
    "rem",
    "try",
    "when",
    "xor",
    "maybe",
    "else"
  ]);
}

/** Auto-imported Erlang BIFs that user-defined top-level functions must not shadow */
function xarErlBifs() {
  return xarListToSet([
    "abs",
    "apply",
    "atom_to_binary",
    "atom_to_list",
    "binary_part",
    "binary_to_atom",
    "binary_to_existing_atom",
    "binary_to_float",
    "binary_to_integer",
    "binary_to_list",
    "binary_to_term",
    "bit_size",
    "bitstring_to_list",
    "byte_size",
    "ceil",
    "date",
    "demonitor",
    "element",
    "erase",
    "error",
    "exit",
    "float",
    "float_to_binary",
    "float_to_list",
    "floor",
    "garbage_collect",
    "get",
    "get_keys",
    "group_leader",
    "halt",
    "hd",
    "integer_to_binary",
    "integer_to_list",
    "iolist_size",
    "iolist_to_binary",
    "is_alive",
    "is_atom",
    "is_binary",
    "is_bitstring",
    "is_boolean",
    "is_float",
    "is_function",
    "is_integer",
    "is_list",
    "is_map",
    "is_map_key",
    "is_number",
    "is_pid",
    "is_port",
    "is_process_alive",
    "is_record",
    "is_reference",
    "is_tuple",
    "length",
    "link",
    "list_to_atom",
    "list_to_binary",
    "list_to_bitstring",
    "list_to_existing_atom",
    "list_to_float",
    "list_to_integer",
    "list_to_pid",
    "list_to_port",
    "list_to_ref",
    "list_to_tuple",
    "make_ref",
    "map_get",
    "map_size",
    "max",
    "min",
    "monitor",
    "monitor_node",
    "node",
    "nodes",
    "now",
    "open_port",
    "pid_to_list",
    "port_close",
    "port_command",
    "port_connect",
    "port_control",
    "pre_loaded",
    "process_flag",
    "process_info",
    "processes",
    "purge_module",
    "put",
    "register",
    "registered",
    "round",
    "self",
    "setelement",
    "size",
    "spawn",
    "spawn_link",
    "spawn_monitor",
    "spawn_opt",
    "split_binary",
    "statistics",
    "term_to_binary",
    "throw",
    "time",
    "tl",
    "trunc",
    "tuple_size",
    "tuple_to_list",
    "unlink",
    "unregister",
    "whereis"
  ]);
}

/** Reserved helper names emitted by this renderer */
function xarErlHelperNames() {
  return [
    "al_truthy",
    "al_assert",
    "al_div",
    "al_mod",
    "al_wrap",
    "al_equal",
    "al_eq",
    "al_vec",
    "al_at",
    "al_map_get_or",
    "al_vec_get_or",
    "al_list_head_or",
    "al_try_parse_lisp",
    "al_put",
    "al_len",
    "al_sub",
    "al_nth",
    "al_car",
    "al_cdr",
    "al_str",
    "al_int",
    "al_f64",
    "al_sym",
    "al_vec_sum",
    "al_apply",
    "al_future",
    "al_force",
    "al_try",
    "al_while",
    "al_pairp",
    "al_null",
    "al_vecp",
    "al_futurep",
    "al_toplevel"
  ];
}

/** Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification. */
function xarErlIsLower(cc) {
  return (al_bool((cc >= 97n)) && al_bool((cc <= 122n)));
}

/** Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification. */
function xarErlIsUpper(cc) {
  return (al_bool((cc >= 65n)) && al_bool((cc <= 90n)));
}

/** Check whether an ASCII byte is an ASCII digit `0`..`9`. */
function xarErlIsDigit(cc) {
  return (al_bool((cc >= 48n)) && al_bool((cc <= 57n)));
}

/** Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization. */
function xarErlLowCc(cc) {
  if (al_truthy(xarErlIsUpper(cc))) {
    return bytesByte(al_wrap((cc + 32n)));
  } else {
    return bytesByte(cc);
  }
}

/** Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes. */
function xarErlHexEsc(cc) {
  return ("\\x{" + xarHexNibble(((cc >> 4n) & 15n)) + xarHexNibble((cc & 15n)) + "}");
}

/** Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes) */
function xarErlEscapeQuotedLoop(s, i, n, qcc, seg, acc) {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    const qstr = bytesByte(qcc);
    return bytesConcat(cons(qstr, reverse(cons(qstr, acc2))));
  } else {
    const cc = al_at(s, i);
    if (((cc === qcc) || (cc === 92n) || (cc < 32n) || (cc === 127n))) {
      const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
      const rep = ((cc === 10n) ? "\\n" : ((cc === 13n) ? "\\r" : ((cc === 9n) ? "\\t" : ((cc === 92n) ? "\\\\" : ((cc === 34n) ? "\\\"" : ((cc === 39n) ? "\\'" : xarErlHexEsc(cc)))))));
      return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, al_wrap((i + 1n)), cons(rep, acc2));
    } else if ((cc >= 128n)) {
      const k = xarUtf8SeqLen(s, i, n);
      if ((k > 0n)) {
        return xarErlEscapeQuotedLoop(s, al_wrap((i + k)), n, qcc, seg, acc);
      } else {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, al_wrap((i + 1n)), cons(xarErlHexEsc(cc), acc2));
      }
    } else {
      return xarErlEscapeQuotedLoop(s, al_wrap((i + 1n)), n, qcc, seg, acc);
    }
  }
}

/** Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping. */
function xarErlEscapeStr(s) {
  return xarErlEscapeQuotedLoop(s, 0n, al_len(s), 34n, 0n, null);
}

/** Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping. */
function xarErlEscapeAtomQ(s) {
  return xarErlEscapeQuotedLoop(s, 0n, al_len(s), 39n, 0n, null);
}

/** Check if raw string is a valid bare unquoted Erlang atom */
function xarErlBareAtomCharsP(s, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const cc = al_at(s, i);
    if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsDigit(cc)) || (cc === 95n))) {
      return xarErlBareAtomCharsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords. */
function xarErlBareAtomP(s, kw) {
  const n = al_len(s);
  return (
    (n > 0n)
      ? (
        al_truthy(xarErlIsLower(al_at(s, 0n)))
          ? (al_truthy(xarErlBareAtomCharsP(s, 1n, n)) ? al_bool((!kw.has(s))) : null)
          : null
      )
      : null
  );
}

/** Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise. */
function xarErlAtomLit(raw, kw) {
  if (al_truthy(xarErlBareAtomP(raw, kw))) {
    return raw;
  } else {
    return xarErlEscapeAtomQ(raw);
  }
}

/** Sanitize raw Alien identifier to lowercase unquoted Erlang atom base */
function xarErlSanAtomLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 2n)), n, cons("_to_", acc));
    } else if ((cc === 45n)) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons("_", acc));
    } else if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsDigit(cc)) || (cc === 95n))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(cc), acc));
    } else if (al_truthy(xarErlIsUpper(cc))) {
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(xarErlLowCc(cc), acc));
    } else {
      const tok = xarSanSpecial(cc, null, al_bool((!(acc === null))));
      return xarErlSanAtomLoop(s, al_wrap((i + 1n)), n, cons(tok, acc));
    }
  }
}

/** Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`) and avoids Erlang keywords by appending `_`. */
function xarErlFixAtomHead(s, kw) {
  const s1 = ((al_len(s) === 0n) ? "a_sym" : s);
  const c0 = al_at(s1, 0n);
  const s2 = (al_truthy(xarErlIsLower(c0)) ? s1 : ("a_" + s1));
  if (kw.has(s2)) {
    return (s2 + "_");
  } else {
    return s2;
  }
}

/** Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`. */
function xarErlSanAtomBase(raw, kw) {
  if (al_equal(raw, "_")) {
    return "a_wild";
  } else {
    return xarErlFixAtomHead(xarErlSanAtomLoop(raw, 0n, al_len(raw), null), kw);
  }
}

/** Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom. */
function xarErlModSegsLoop(segs, kw, acc) {
  if ((segs === null)) {
    return xarErlFixAtomHead(stringJoin(reverse(acc), "_"), kw);
  } else {
    return xarErlModSegsLoop(tail(segs), kw, cons(xarErlSanAtomBase(head(segs), kw), acc));
  }
}

/** Convert a dotted Alien module name into a valid unquoted Erlang module atom. */
function xarErlModAtom(mraw, kw) {
  const segs = xarSplitDotLoop(mraw, 0n, al_len(mraw), 0n, null);
  return xarErlModSegsLoop(segs, kw, null);
}

/** Injective Erlang identifier mangling: never collapses distinct symbols (foo-bar vs foo_bar) */
function xarErlMangleBases(names, kw, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xarErlMangleBases(tail(names), kw, mapPut(acc, xarErlSanAtomBase(head(names), kw), true));
  }
}

/** Assign unique Erlang atom identifiers across all program symbols, suffixing collisions while leaving unshadowed BIFs intact. */
function xarErlMangleAssign(names, kw, bases, taken, ov, udefs) {
  if ((names === null)) {
    return [taken, ov];
  } else {
    const raw = head(names);
    const b = xarErlSanAtomBase(raw, kw);
    const hit = taken.get(b);
    const bifOk = (al_equal(hit, sym("bif")) && al_bool((udefs.get(raw) === null)));
    if ((al_equal(raw, "_") || (hit === null) || al_truthy(bifOk))) {
      return xarErlMangleAssign(tail(names), kw, bases, mapPut(taken, b, raw), ov, udefs);
    } else {
      const cand = xarMangleFresh(b, 2n, taken, bases);
      return xarErlMangleAssign(tail(names), kw, bases, mapPut(taken, cand, raw), mapPut(ov, ("mg: " + raw), cand), udefs);
    }
  }
}

/** Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed. */
function xarErlMarkBifs(ks, taken) {
  if ((ks === null)) {
    return taken;
  } else {
    return xarErlMarkBifs(tail(ks), mapPut(taken, head(ks), sym("bif")));
  }
}

/** Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers. */
function xarErlCollectAllUdefs(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectAllUdefs(rest, acc);
    } else if (((al_eq(head(f), sym("def")) ||
        al_eq(head(f), sym("defun")) ||
        al_eq(head(f), sym("def-")) ||
        al_eq(head(f), sym("defun-local"))) &&
      pairp(tail(f)) &&
      al_truthy(xarFnHdrP(head(tail(f)))))) {
      const [_fsym, fraw, _tps] = xarSplitFnHdr(head(tail(f)));
      return xarErlCollectAllUdefs(rest, mapPut(acc, fraw, true));
    } else if (((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))))) {
      return xarErlCollectAllUdefs(rest, mapPut(acc, String(head(tail(f))), true));
    } else if ((al_eq(head(f), sym("module")) && pairp(tail(f)))) {
      return xarErlCollectAllUdefs(xarAppendFast(tail(tail(f)), rest), acc);
    } else {
      return xarErlCollectAllUdefs(rest, acc);
    }
  }
}

/** Build the per-program Erlang keyword and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions. */
function xarErlBuildMangle(forms) {
  const kw00 = mapPut(xarErlKw(), "qm-on", true);
  const kw0 = xarMergeMap(kw00, xarQualModsLoop(forms, new Map()));
  const names = xarCollectSymsLoop([forms], new Map(), null);
  const bases = xarErlMangleBases(names, kw0, new Map());
  const udefs = xarErlCollectAllUdefs(forms, new Map());
  const bifs = xarErlBifs();
  const taken0 = xarErlMarkBifs(mapKeys(bifs), xarListToSet(xarErlHelperNames()));
  const [taken, ov] = xarErlMangleAssign(names, kw0, bases, taken0, new Map(), udefs);
  return xarMangleMarks(mapKeys(taken), xarMergeMap(kw0, ov));
}

/** Look up the injective mangled Erlang atom for a symbol, falling back to base atom sanitization when uncollided. */
function xarErlAtomIdent(raw, kw) {
  const hit = kw.get(("mg: " + raw));
  if ((!(hit === null))) {
    return hit;
  } else {
    return xarErlSanAtomBase(raw, kw);
  }
}

/** Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*) */
function xarErlVarLoop(s, i, n, capNext, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const cc = al_at(s, i);
    if (((cc === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
      return xarErlVarLoop(s, al_wrap((i + 2n)), n, true, cons("To", acc));
    } else if (((cc === 45n) || (cc === 95n))) {
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, true, acc);
    } else if ((al_truthy(xarErlIsLower(cc)) || al_truthy(xarErlIsUpper(cc)) || al_truthy(xarErlIsDigit(cc)))) {
      const ch = ((al_truthy(capNext) && al_truthy(xarErlIsLower(cc))) ? xarCapCc(cc) : bytesByte(cc));
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, null, cons(ch, acc));
    } else {
      const tok = xarSanSpecial(cc, true, al_bool((!(acc === null))));
      return xarErlVarLoop(s, al_wrap((i + 1n)), n, true, cons(tok, acc));
    }
  }
}

/** Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`. */
function xarErlVarBase(raw) {
  if (al_equal(raw, "_")) {
    return "_";
  } else if ((al_len(raw) === 0n)) {
    return "V";
  } else if ((al_at(raw, 0n) === 95n)) {
    const rest = xarErlVarLoop(raw, 1n, al_len(raw), true, null);
    if ((al_len(rest) === 0n)) {
      return "_V";
    } else {
      return ("_" + rest);
    }
  } else {
    const b = xarErlVarLoop(raw, 0n, al_len(raw), true, null);
    if ((al_len(b) === 0n)) {
      return "V";
    } else if (al_truthy(xarErlIsUpper(al_at(b, 0n)))) {
      return b;
    } else if (al_truthy(xarErlIsLower(al_at(b, 0n)))) {
      return (xarCapCc(al_at(b, 0n)) + al_sub(b, 1n, al_len(b)));
    } else {
      return ("V" + b);
    }
  }
}

/** Erlang env: (vec rmap used kw curmod aliases unqual funs vars) */
function xarErlEnvMake(rmap, used, kw, curmod, aliases, unqual, funs, vars) {
  return [rmap, used, kw, curmod, aliases, unqual, funs, vars];
}

/** Read the local variable rename map slot from an Erlang renderer environment vector. */
function xarErlEnvRmap(e) {
  return al_at(e, 0n);
}

/** Read the set of already-allocated Erlang variable names from an Erlang environment vector. */
function xarErlEnvUsed(e) {
  return al_at(e, 1n);
}

/** Read the keyword and injective mangling map slot from an Erlang environment vector. */
function xarErlEnvKw(e) {
  return al_at(e, 2n);
}

/** Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector. */
function xarErlEnvCurmod(e) {
  return al_at(e, 3n);
}

/** Read the imported module alias map slot from an Erlang environment vector. */
function xarErlEnvAliases(e) {
  return al_at(e, 4n);
}

/** Read the unqualified-import lookup map slot from an Erlang environment vector. */
function xarErlEnvUnqual(e) {
  return al_at(e, 5n);
}

/** Read the prescanned function name/arity table slot from an Erlang environment vector. */
function xarErlEnvFuns(e) {
  return al_at(e, 6n);
}

/** Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector. */
function xarErlEnvVars(e) {
  return al_at(e, 7n);
}

/** Return a copy of an Erlang environment with an updated set of allocated variable names. */
function xarErlEnvWithUsed(e, used) {
  return xarErlEnvMake(xarErlEnvRmap(e), used, xarErlEnvKw(e), xarErlEnvCurmod(e), xarErlEnvAliases(e), xarErlEnvUnqual(e), xarErlEnvFuns(e), xarErlEnvVars(e));
}

/** Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports. */
function xarErlEnvWithMod(e, curmod, aliases, unqual) {
  return xarErlEnvMake(xarErlEnvRmap(e), xarErlEnvUsed(e), xarErlEnvKw(e), curmod, aliases, unqual, xarErlEnvFuns(e), xarErlEnvVars(e));
}

/** Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics. */
function xarErlFreshVarLoop(base, k, used) {
  const cand = (base + "_" + String(k));
  if (used.has(cand)) {
    return xarErlFreshVarLoop(base, al_wrap((k + 1n)), used);
  } else {
    return cand;
  }
}

/** Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope. */
function xarErlAllocVar(rawSym, env) {
  const raw = (symbolp(rawSym) ? String(rawSym) : "_v");
  if (al_equal(raw, "_")) {
    return ["_", env];
  } else {
    const base = xarErlVarBase(raw);
    const used = xarErlEnvUsed(env);
    const chosen = (used.has(base) ? xarErlFreshVarLoop(base, 1n, used) : base);
    const nrmap = mapPut(xarErlEnvRmap(env), raw, chosen);
    const nused = mapPut(used, chosen, true);
    return [chosen, xarErlEnvMake(nrmap, nused, xarErlEnvKw(env), xarErlEnvCurmod(env), xarErlEnvAliases(env), xarErlEnvUnqual(env), xarErlEnvFuns(env), xarErlEnvVars(env))];
  }
}

/** Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used. */
function xarErlFreshTmp(pfx, env) {
  const used = xarErlEnvUsed(env);
  const chosen = xarErlFreshVarLoop(pfx, 1n, used);
  return [chosen, xarErlEnvWithUsed(env, mapPut(used, chosen, true))];
}

/** Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals) */
function xarErlFindCharLoop(s, i, n, cc) {
  if ((i >= n)) {
    return -1n;
  } else if ((al_at(s, i) === cc)) {
    return i;
  } else {
    return xarErlFindCharLoop(s, al_wrap((i + 1n)), n, cc);
  }
}

/** Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`. */
function xarErlFixFloatStr(s) {
  const n = al_len(s);
  const dot = xarErlFindCharLoop(s, 0n, n, 46n);
  const el = xarErlFindCharLoop(s, 0n, n, 101n);
  const eu = xarErlFindCharLoop(s, 0n, n, 69n);
  const epos = ((el >= 0n) ? el : eu);
  if (((dot < 0n) && (epos >= 0n))) {
    return (al_sub(s, 0n, epos) + ".0" + al_sub(s, epos, n));
  } else if ((dot < 0n)) {
    return (s + ".0");
  } else if ((dot === 0n)) {
    return ("0" + s);
  } else if (((dot === 1n) && (al_at(s, 0n) === 45n))) {
    return ("-0" + al_sub(s, 1n, n));
  } else if ((al_wrap((dot + 1n)) === n)) {
    return (s + "0");
  } else if (((epos >= 0n) && (al_wrap((dot + 1n)) === epos))) {
    return (al_sub(s, 0n, al_wrap((dot + 1n))) + "0" + al_sub(s, epos, n));
  } else {
    return s;
  }
}

/** Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats. */
function xarErlF64Lit(x) {
  const t0 = String(x);
  if ((!(x === x))) {
    return "al_nan";
  } else if (al_equal(t0, "inf")) {
    return "al_inf";
  } else if (al_equal(t0, "-inf")) {
    return "al_neg_inf";
  } else {
    return xarErlFixFloatStr(t0);
  }
}

/** Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing. */
function xarErlNumLit(x) {
  if (f64p(x)) {
    return xarErlF64Lit(x);
  } else {
    return String(x);
  }
}

/** Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode. */
function xarErlAnnotateLine(form) {
  const raw = formatSexp(form);
  const cmp = xarCompactStrLoop(raw, 0n, al_len(raw), 0n, null, null);
  return ("% Alien: " + cmp + "\n");
}

/** Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms. */
function xarErlDetectSingleModLoop(forms, found) {
  if ((forms === null)) {
    return found;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_eq(head(f), sym("module")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      (found === null))) {
      return xarErlDetectSingleModLoop(tail(forms), stringDowncase(String(head(tail(f)))));
    } else {
      return null;
    }
  }
}

/** Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms. */
function xarErlSingleMod(forms) {
  return xarErlDetectSingleModLoop(forms, null);
}

/** Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes. */
function xarErlIsSingleModP(mlow, stbl) {
  return (
    al_bool((!(mlow === null))) &&
    (al_bool((!(stbl === null))) && al_equal(stbl.get("__erl_single_mod"), mlow))
  );
}

/** Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module. */
function xarErlFlatFnName(raw, curmod, kw, stbl) {
  const base = xarErlAtomIdent(raw, kw);
  if (((curmod === null) || al_truthy(xarErlIsSingleModP(curmod, stbl)))) {
    return base;
  } else {
    return xarErlFixAtomHead((xarErlModAtom(curmod, kw) + "__" + base), kw);
  }
}

/** Compute a function's Erlang arity from its parameter list, ignoring the `&rest` marker while counting rest/dotted params. */
function xarErlCountParamsLoop(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else if (pairp(ps)) {
    if ((symbolp(head(ps)) && al_equal(stringDowncase(String(head(ps))), "&rest"))) {
      return xarErlCountParamsLoop(tail(ps), acc);
    } else {
      return xarErlCountParamsLoop(tail(ps), al_wrap((acc + 1n)));
    }
  } else if (symbolp(ps)) {
    return al_wrap((acc + 1n));
  } else {
    return acc;
  }
}

/** Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types, refinement predicates, and `!unique` notes. */
function xarErlBindParamsEx(ps, env, stbl, accN, accT, accP, accU) {
  if ((ps === null)) {
    return [reverse(accN), reverse(accT), reverse(accP), reverse(accU), env];
  } else if (pairp(ps)) {
    if ((symbolp(head(ps)) && al_equal(stringDowncase(String(head(ps))), "&rest"))) {
      return xarErlBindParamsEx(tail(ps), env, stbl, accN, accT, accP, accU);
    } else {
      const [sym_2, hasTy, ty, hasPred, pred] = xarSplitTypedParam(head(ps));
      const [nm, env2] = xarErlAllocVar(sym_2, env);
      const tys = (al_truthy(hasTy) ? xarErlRenderType(ty, env, stbl, null) : null);
      const naccP = (al_truthy(hasPred) ? cons(pred, accP) : accP);
      const naccU = (
        (al_truthy(hasTy) && al_truthy(xarTyIsUniqueP(ty)))
          ? cons((nm + ": " + String(ty)), accU)
          : accU
      );
      return xarErlBindParamsEx(tail(ps), env2, stbl, cons(nm, accN), cons(tys, accT), naccP, naccU);
    }
  } else if (symbolp(ps)) {
    const [nm, env2] = xarErlAllocVar(ps, env);
    return [reverse(cons(nm, accN)), reverse(cons(null, accT)), reverse(accP), reverse(accU), env2];
  } else {
    return [reverse(accN), reverse(accT), reverse(accP), reverse(accU), env];
  }
}

/** Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings. */
function xarErlRenderTypeList(tys, env, stbl, tpset, acc) {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xarErlRenderTypeList(tail(tys), env, stbl, tpset, cons(xarErlRenderType(head(tys), env, stbl, tpset), acc));
  }
}

/**
 * Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
 * returning `(values rendered-name is-remote)`.
 */
function xarErlResolveTypeAtom(raw, env, stbl) {
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && al_truthy(xarQualPrefixOk(al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const mem = al_sub(raw, al_wrap((sl + 1n)), n);
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    if (al_truthy(xarInlineModP(tm, stbl))) {
      return [xarErlFlatFnName(mem, tm, kw, stbl), null];
    } else {
      return [(xarErlModAtom(tm, kw) + ":" + xarErlAtomIdent(mem, kw)), true];
    }
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    if (((!(cm === null)) && al_truthy(xarModHasTypeP(cm, low, stbl)))) {
      return [xarErlFlatFnName(raw, cm, kw, stbl), null];
    } else if (al_truthy((() => {
      const uq = xarErlEnvUnqual(env);
      const tm = ((uq === null) ? null : uq.get(low));
      return (
        (!(tm === null))
          ? (al_truthy(xarInlineModP(tm, stbl)) ? xarModHasTypeP(tm, low, stbl) : null)
          : null
      );
    })())) {
      return [xarErlFlatFnName(raw, xarErlEnvUnqual(env).get(low), kw, stbl), null];
    } else {
      return [xarErlAtomIdent(low, kw), null];
    }
  }
}

/** Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`. */
function xarErlTvarName(tp) {
  const v = xarErlVarBase(tp);
  if (al_equal(v, "_")) {
    return "_V";
  } else {
    return v;
  }
}

/** Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.). */
function xarErlRenderType(ty, env, stbl, tpset) {
  const effTp = xarEffTpset(tpset, stbl);
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(String(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(String(ty), 1n, al_len(String(ty))) : String(ty));
    if (((!(effTp === null)) && effTp.has(nm))) {
      return xarErlTvarName(nm);
    } else if ((al_equal(nm, "i64") || al_equal(nm, "int") || al_equal(nm, "fixnum"))) {
      return "integer()";
    } else if (al_truthy(xarStrEq2(nm, "f64", "float"))) {
      return "float()";
    } else if (al_truthy(xarStrEq2(nm, "bool", "boolean"))) {
      return "boolean()";
    } else if ((al_equal(nm, "str") || al_equal(nm, "string") || al_equal(nm, "slice"))) {
      return "string()";
    } else if (al_truthy(xarStrEq2(nm, "sym", "symbol"))) {
      return "atom()";
    } else if (al_equal(nm, "pid")) {
      return "pid()";
    } else if ((al_equal(nm, "any") || al_equal(nm, "val") || al_equal(nm, "t"))) {
      return "any()";
    } else if ((al_equal(nm, "f64-vec") || al_equal(nm, "f32-vec"))) {
      return "list(float())";
    } else if ((al_equal(nm, "i64-vec") || al_equal(nm, "i32-vec") || al_equal(nm, "u8-vec"))) {
      return "list(integer())";
    } else if ((al_equal(nm, "list") || al_equal(nm, "vec") || al_equal(nm, "vector") || al_equal(nm, "pvec"))) {
      return "list()";
    } else if (al_equal(nm, "map")) {
      return "map()";
    } else if (al_equal(nm, "pair")) {
      return "{any(), any()}";
    } else {
      const [tatom, _rem] = xarErlResolveTypeAtom(rawSym, env, stbl);
      return (tatom + "()");
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    const rawHd = (al_truthy(isb) ? al_sub(String(head(ty)), 1n, al_len(String(head(ty)))) : String(head(ty)));
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      const el = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      return ("list(" + el + ")");
    } else if (al_equal(hn, "map")) {
      const kt = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      const vt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("#{" + kt + " => " + vt + "}");
    } else if (al_equal(hn, "pair")) {
      const at = (pairp(args) ? xarErlRenderType(head(args), env, stbl, effTp) : "any()");
      const bt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("{" + at + ", " + bt + "}");
    } else if (al_equal(hn, "values")) {
      const ts = xarErlRenderTypeList(args, env, stbl, effTp, null);
      if ((ts === null)) {
        return "{values}";
      } else {
        return ("{values, " + stringJoin(ts, ", ") + "}");
      }
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      const ps = (
        (pairp(args) && al_truthy(xarProperListP(head(args))))
          ? xarErlRenderTypeList(head(args), env, stbl, effTp, null)
          : null
      );
      const rt = (
        (pairp(args) && pairp(tail(args)))
          ? xarErlRenderType(head(tail(args)), env, stbl, effTp)
          : "any()"
      );
      return ("fun((" + stringJoin(ps, ", ") + ") -> " + rt + ")");
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarErlRenderType(head(args), env, stbl, effTp);
      } else {
        return "any()";
      }
    } else {
      const [tatom, _rem] = xarErlResolveTypeAtom(rawHd, env, stbl);
      const ts = xarErlRenderTypeList(args, env, stbl, effTp, null);
      return (tatom + "(" + stringJoin(ts, ", ") + ")");
    }
  } else {
    return "any()";
  }
}

/** Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list. */
function xarErlCollectFunsLoop(forms, curmod, kw, stbl, funs, vars, exps, expSeen) {
  if ((forms === null)) {
    return [funs, vars, reverse(exps)];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen);
    } else {
      const hn = String(head(f));
      const flen = xarProperListLen(f);
      if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mlow = stringDowncase(String(head(tail(f))));
        const [f1, v1, e1] = xarErlCollectFunsLoop(tail(tail(f)), mlow, kw, stbl, funs, vars, null, expSeen);
        const exps2 = xarRevAppend(e1, exps);
        const seen2 = xarErlAddSeenList(e1, expSeen);
        return xarErlCollectFunsLoop(rem, curmod, kw, stbl, f1, v1, exps2, seen2);
      } else if (((flen >= 3n) &&
        (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const [_fsym, raw, _tps] = xarSplitFnHdr(head(tail(f)));
        const low = stringDowncase(raw);
        const arity = xarErlCountParamsLoop(head(tail(tail(f))), 0n);
        const ename = xarErlFlatFnName(raw, curmod, kw, stbl);
        const key = ((curmod === null) ? low : (curmod + "/" + low));
        const eaKey = (ename + "/" + String(arity));
        const funs1 = mapPut(mapPut(funs, key, cons(ename, arity)), ("__def_" + eaKey), true);
        const isPub = xarStrEq2(hn, "def", "defun");
        const addExp = (al_truthy(isPub) ? al_bool((!expSeen.has(eaKey))) : null);
        return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs1, vars, (al_truthy(addExp) ? cons(eaKey, exps) : exps), (al_truthy(addExp) ? mapPut(expSeen, eaKey, true) : expSeen));
      } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const raw = String(head(tail(f)));
        const low = stringDowncase(raw);
        const ename = xarErlFlatFnName(raw, curmod, kw, stbl);
        const key = ((curmod === null) ? low : (curmod + "/" + low));
        const eaKey = (ename + "/0");
        const funs1 = mapPut(funs, ("__def_" + eaKey), true);
        const vars1 = mapPut(vars, key, ename);
        return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs1, vars1, exps, expSeen);
      } else {
        return xarErlCollectFunsLoop(rem, curmod, kw, stbl, funs, vars, exps, expSeen);
      }
    }
  }
}

/** Insert a list of exported `name/arity` keys into the export deduplication map. */
function xarErlAddSeenList(xs, m) {
  if ((xs === null)) {
    return m;
  } else {
    return xarErlAddSeenList(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call. */
function xarErlResolveCallTarget(raw, env, stbl) {
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && al_truthy(xarQualPrefixOk(al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const mem = al_sub(raw, al_wrap((sl + 1n)), n);
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    if (al_truthy(xarInlineModP(tm, stbl))) {
      return xarErlFlatFnName(mem, tm, kw, stbl);
    } else {
      return (xarErlModAtom(tm, kw) + ":" + xarErlAtomIdent(mem, kw));
    }
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    if (((!(cm === null)) && al_truthy(xarModHasDefP(cm, low, stbl)))) {
      return xarErlFlatFnName(raw, cm, kw, stbl);
    } else if (al_truthy((() => {
      const uq = xarErlEnvUnqual(env);
      return (
        (!(uq === null))
          ? ((!(uq.get(low) === null)) ? xarInlineModP(uq.get(low), stbl) : null)
          : null
      );
    })())) {
      return xarErlFlatFnName(raw, xarErlEnvUnqual(env).get(low), kw, stbl);
    } else {
      return xarErlAtomIdent(raw, kw);
    }
  }
}

/** Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`. */
function xarErlLookupFunEntry(raw, env, stbl) {
  const funs = xarErlEnvFuns(env);
  const kw = xarErlEnvKw(env);
  const n = al_len(raw);
  const sl = (
    (al_equal(raw, "/") || al_equal(raw, "fx/") || al_equal(raw, "f64/"))
      ? -1n
      : xarLastSlashLoop(raw, 0n, n, -1n)
  );
  if (((sl > 0n) && (al_wrap((sl + 1n)) < n) && al_truthy(xarQualPrefixOk(al_sub(raw, 0n, sl), kw)))) {
    const pfx = stringDowncase(al_sub(raw, 0n, sl));
    const meml = stringDowncase(al_sub(raw, al_wrap((sl + 1n)), n));
    const al = xarErlEnvAliases(env);
    const tm = ((al === null) ? pfx : al_map_get_or(al, pfx, pfx));
    return funs.get((tm + "/" + meml));
  } else {
    const low = stringDowncase(raw);
    const cm = xarErlEnvCurmod(env);
    const hitCm = ((cm === null) ? null : funs.get((cm + "/" + low)));
    if ((!(hitCm === null))) {
      return hitCm;
    } else {
      const uq = xarErlEnvUnqual(env);
      const tm = ((uq === null) ? null : uq.get(low));
      const hitUq = ((tm === null) ? null : funs.get((tm + "/" + low)));
      if ((!(hitUq === null))) {
        return hitUq;
      } else {
        return funs.get(low);
      }
    }
  }
}

/** Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`. */
function xarErlLookupVarDef(raw, env) {
  const vars = xarErlEnvVars(env);
  const low = stringDowncase(raw);
  const cm = xarErlEnvCurmod(env);
  const hitCm = ((cm === null) ? null : vars.get((cm + "/" + low)));
  if ((!(hitCm === null))) {
    return hitCm;
  } else {
    return vars.get(low);
  }
}

/** Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result) */
function xarErlAdtTag(vmem, kw) {
  return xarErlAtomIdent(vmem, kw);
}

/** Resolve struct record name atom */
function xarErlStructRecName(raw, env, stbl) {
  const kw = xarErlEnvKw(env);
  const key = xarStblResolveKey(raw, env, stbl);
  if ((key === null)) {
    return xarErlAtomIdent(raw, kw);
  } else {
    const sl = xarLastSlashLoop(key, 0n, al_len(key), -1n);
    if (((sl > 0n) && (al_wrap((sl + 1n)) < al_len(key)))) {
      const tm = al_sub(key, 0n, sl);
      const mem = al_sub(key, al_wrap((sl + 1n)), al_len(key));
      return xarErlFlatFnName(mem, tm, kw, stbl);
    } else {
      return xarErlAtomIdent(key, kw);
    }
  }
}

/** Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails. */
function xarErlQuoteList(xs, kw, acc) {
  if ((xs === null)) {
    return xarFmtDelim("[", "]", reverse(acc), "    ", null, 100n);
  } else if ((pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit")))))) {
    return xarErlQuoteList(tail(xs), kw, cons(xarErlRenderQuote(head(xs), kw), acc));
  } else {
    const tailS = xarErlRenderQuote(xs, kw);
    return ("[" + stringJoin(reverse(acc), ", ") + " | " + tailS + "]");
  }
}

/** Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists). */
function xarErlRenderQuote(q, kw) {
  if ((q === null)) {
    return "nil";
  } else if (al_eq(q, true)) {
    return "true";
  } else if (numberp(q)) {
    return String(q);
  } else if (f64p(q)) {
    return xarErlF64Lit(q);
  } else if (stringp(q)) {
    return xarErlEscapeStr(q);
  } else if (symbolp(q)) {
    return xarErlAtomLit(String(q), kw);
  } else if (vecp(q)) {
    return ("{al_vec, " + xarErlQuoteList(xarVecToList(q), kw, null) + "}");
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      return ("{al_vec, " + xarErlQuoteList(tail(q), kw, null) + "}");
    } else {
      return xarErlQuoteList(q, kw, null);
    }
  } else {
    return xarErlEscapeStr(formatSexp(q));
  }
}

/** Quasiquote renderer: handles (unquote x) and (unquote-splicing xs) */
function xarErlQqListHasSpliceP(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if ((pairp(head(xs)) && symbolp(head(head(xs))) && al_eq(head(head(xs)), sym("unquote-splicing")))) {
    return true;
  } else {
    return xarErlQqListHasSpliceP(tail(xs));
  }
}

/** Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression. */
function xarErlQqPlainList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return [("[" + stringJoin(reverse(acc), ", ") + "]"), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const [s, u1] = xarErlRenderQq(head(xs), env, stbl);
    return xarErlQqPlainList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  } else {
    const [ts, u1] = xarErlRenderQq(xs, env, stbl);
    return [("[" + stringJoin(reverse(acc), ", ") + " | " + ts + "]"), u1];
  }
}

/** Render a quasiquoted list containing `unquote-splicing` by concatenating singleton lists and spliced subexpressions with `++`. */
function xarErlQqSpliceParts(xs, env, stbl, acc) {
  if ((xs === null)) {
    return [("(" + stringJoin(reverse(acc), " ++ ") + ")"), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const it = head(xs);
    if ((pairp(it) && symbolp(head(it)) && al_eq(head(it), sym("unquote-splicing")) && pairp(tail(it)))) {
      const [s, u1] = xarErlExpr(head(tail(it)), env, stbl, null, 0n);
      return xarErlQqSpliceParts(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
    } else {
      const [s, u1] = xarErlRenderQq(it, env, stbl);
      return xarErlQqSpliceParts(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(("[" + s + "]"), acc));
    }
  } else {
    const [ts, u1] = xarErlRenderQq(xs, env, stbl);
    return [("(" + stringJoin(reverse(cons(ts, acc)), " ++ ") + ")"), u1];
  }
}

/** Render a quasiquoted template into Erlang expressions, evaluating unquoted forms directly and splicing with `++`. */
function xarErlRenderQq(q, env, stbl) {
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  if ((q === null)) {
    return ["nil", u];
  } else if (al_eq(q, true)) {
    return ["true", u];
  } else if (numberp(q)) {
    return [String(q), u];
  } else if (f64p(q)) {
    return [xarErlF64Lit(q), u];
  } else if (stringp(q)) {
    return [xarErlEscapeStr(q), u];
  } else if (symbolp(q)) {
    return [xarErlAtomLit(String(q), kw), u];
  } else if (pairp(q)) {
    if ((symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q)))) {
      return xarErlExpr(head(tail(q)), env, stbl, null, 0n);
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q)))) {
      return xarErlExpr(head(tail(q)), env, stbl, null, 0n);
    } else if ((symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit")))) {
      const [ls, u1] = xarErlQqPlainList(tail(q), env, stbl, null);
      return [("al_vec(" + ls + ")"), u1];
    } else if (al_truthy(xarErlQqListHasSpliceP(q))) {
      return xarErlQqSpliceParts(q, env, stbl, null);
    } else {
      return xarErlQqPlainList(q, env, stbl, null);
    }
  } else {
    return [xarErlEscapeStr(formatSexp(q)), u];
  }
}

/** Return the set of Alien comparison and type-predicate heads guaranteed to evaluate to Erlang `true`/`false`. */
function xarErlBoolHeads() {
  return xarListToSet([
    "<",
    "<=",
    ">",
    ">=",
    "=",
    "fx<",
    "fx<=",
    "fx>",
    "fx>=",
    "fx=",
    "f64<",
    "f64>",
    "f64<=",
    "f64>=",
    "f64=",
    "eq",
    "equal",
    "null",
    "not",
    "pairp",
    "symbolp",
    "numberp",
    "stringp",
    "vecp",
    "f64p",
    "mapp",
    "pidp",
    "has",
    "map-has",
    "futurep",
    "i64-vecp",
    "f64-vecp",
    "f32-vecp",
    "i32-vecp",
    "u8-vecp"
  ]);
}

/** Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted. */
function xarErlStaticBoolP(expr, env) {
  if (al_eq(expr, true)) {
    return true;
  } else if ((!pairp(expr))) {
    return null;
  } else if ((!symbolp(head(expr)))) {
    return null;
  } else {
    const hn = String(head(expr));
    if ((!(xarErlEnvRmap(env).get(hn) === null))) {
      return null;
    } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
      return (al_truthy(xarProperListP(tail(expr))) ? xarErlAllStaticBoolP(tail(expr), env) : null);
    } else {
      return al_bool(xarErlBoolHeads().has(hn));
    }
  }
}

/** Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices. */
function xarErlAllStaticBoolP(xs, env) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xarErlStaticBoolP(head(xs), env))) {
    return xarErlAllStaticBoolP(tail(xs), env);
  } else {
    return null;
  }
}

/** Return the set of Alien operators and predicates that translate to legal Erlang `when` guard expressions. */
function xarErlGuardOps() {
  return xarListToSet([
    "<",
    "<=",
    ">",
    ">=",
    "=",
    "fx<",
    "fx<=",
    "fx>",
    "fx>=",
    "fx=",
    "f64<",
    "f64>",
    "f64<=",
    "f64>=",
    "f64=",
    "eq",
    "equal",
    "+",
    "-",
    "*",
    "f64+",
    "f64-",
    "f64*",
    "not",
    "and",
    "or",
    "null",
    "numberp",
    "f64p",
    "pairp",
    "symbolp",
    "mapp",
    "pidp",
    "vecp",
    "stringp"
  ]);
}

/** Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe. */
function xarErlGuardArgsSafeP(xs, env) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return (al_truthy(xarErlGuardSafeP(head(xs), env)) ? xarErlGuardArgsSafeP(tail(xs), env) : null);
  } else {
    return null;
  }
}

/** Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without violating BEAM guard restrictions. */
function xarErlGuardSafeP(expr, env) {
  if (((expr === null) || al_eq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr))) {
    return true;
  } else if (symbolp(expr)) {
    return al_bool((!(xarErlEnvRmap(env).get(String(expr)) === null)));
  } else if ((pairp(expr) && symbolp(head(expr)))) {
    const hn = String(head(expr));
    const args = tail(expr);
    if (al_equal(hn, "quote")) {
      return true;
    } else if ((!(xarErlEnvRmap(env).get(hn) === null))) {
      return null;
    } else if ((al_equal(hn, "null") || al_equal(hn, "pairp") || al_equal(hn, "vecp"))) {
      return (
        (xarProperListLen(args) === 1n)
          ? (al_truthy(xarAtomExprP(head(args))) ? xarErlGuardSafeP(head(args), env) : null)
          : null
      );
    } else if ((xarErlGuardOps().has(hn) && al_truthy(xarProperListP(args)))) {
      return xarErlGuardArgsSafeP(args, env);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Render a boolean condition expression (always evaluates to true/false) */
function xarErlCondList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [s, u1] = xarErlCond(head(xs), env, stbl);
    return xarErlCondList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  }
}

/** Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`. */
function xarErlCond(expr, env, stbl) {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? String(head(expr)) : "");
  const local = al_bool((!(xarErlEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    const [s, u1] = xarErlCond(head(args), env, stbl);
    return [("(not " + s + ")"), u1];
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    const [parts, u1] = xarErlCondList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? "andalso" : "orelse");
    return [xarFmtBinChain(parts, op, "    ", 96n), u1];
  } else {
    const [s, u1] = xarErlExpr(expr, env, stbl, null, 0n);
    if (al_truthy(xarErlStaticBoolP(expr, env))) {
      return [s, u1];
    } else {
      return [("al_truthy(" + s + ")"), u1];
    }
  }
}

/** Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context. */
function xarErlGuardExprList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [s, u1] = xarErlGuardExpr(head(xs), env, stbl);
    return xarErlGuardExprList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  }
}

/**
 * Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
 * using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
 */
function xarErlGuardExpr(expr, env, stbl) {
  const hn = ((pairp(expr) && symbolp(head(expr))) ? String(head(expr)) : "");
  const local = al_bool((!(xarErlEnvRmap(env).get(hn) === null)));
  const args = (pairp(expr) ? tail(expr) : null);
  const n = xarProperListLen(args);
  if (((!al_truthy(local)) && al_equal(hn, "not") && (n === 1n))) {
    const [s, u1] = xarErlGuardExpr(head(args), env, stbl);
    return [("(not " + s + ")"), u1];
  } else if (((!al_truthy(local)) && al_equal(hn, "and") && (n === 0n))) {
    return ["true", xarErlEnvUsed(env)];
  } else if (((!al_truthy(local)) && al_equal(hn, "or") && (n === 0n))) {
    return ["false", xarErlEnvUsed(env)];
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n === 1n))) {
    return xarErlGuardExpr(head(args), env, stbl);
  } else if (((!al_truthy(local)) && al_truthy(xarStrEq2(hn, "and", "or")) && (n >= 2n))) {
    const [parts, u1] = xarErlGuardExprList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? " andalso " : " orelse ");
    return [("(" + stringJoin(parts, op) + ")"), u1];
  } else {
    const [s, u1] = xarErlExpr(expr, env, stbl, null, 0n);
    if (al_truthy(xarErlStaticBoolP(expr, env))) {
      return [s, u1];
    } else {
      return [("((" + s + " =/= nil) andalso (" + s + " =/= false))"), u1];
    }
  }
}

/** Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses. */
function xarErlPatExpandList(pats, acc) {
  if ((pats === null)) {
    return [reverse(acc)];
  } else {
    const alts = xarErlExpandOrPat(head(pats));
    return xarErlPatExpandListAlts(alts, tail(pats), acc, null);
  }
}

/** Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments. */
function xarErlPatExpandListAlts(alts, rem, acc, out) {
  if ((alts === null)) {
    return out;
  } else {
    const sub = xarErlPatExpandList(rem, cons(head(alts), acc));
    return xarErlPatExpandListAlts(tail(alts), rem, acc, xarAppendFast(out, sub));
  }
}

/** Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns. */
function xarErlExpandOrList(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xarErlExpandOrList(tail(xs), xarAppendFast(acc, xarErlExpandOrPat(head(xs))));
  }
}

/** Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts. */
function xarErlExpandOrPat(pat) {
  if ((!pairp(pat))) {
    return [pat];
  } else if ((symbolp(head(pat)) &&
    (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit"))))) {
    return [pat];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("or")) && al_truthy(xarProperListP(tail(pat))))) {
    if ((tail(pat) === null)) {
      return [sym("_")];
    } else {
      return xarErlExpandOrList(tail(pat), null);
    }
  } else if ((symbolp(head(pat)) && al_truthy(xarProperListP(tail(pat))))) {
    const argLists = xarErlPatExpandList(tail(pat), null);
    return xarErlPrependHead(head(pat), argLists, null);
  } else {
    return [pat];
  }
}

/** Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion. */
function xarErlPrependHead(hd, argLists, acc) {
  if ((argLists === null)) {
    return reverse(acc);
  } else {
    return xarErlPrependHead(hd, tail(argLists), cons(cons(hd, head(argLists)), acc));
  }
}

/** Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks. */
function xarErlPatList(pats, env, stbl, isAdt, pvars, acc) {
  if ((pats === null)) {
    return [reverse(acc), env, pvars];
  } else {
    const [ps, env1, pv1] = xarErlRenderPat(head(pats), env, stbl, isAdt, pvars);
    return xarErlPatList(tail(pats), env1, stbl, isAdt, pv1, cons(ps, acc));
  }
}

/** Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots. */
function xarErlPatStructFields(fields, args, env, stbl, isAdt, pvars, kw, acc) {
  if (((fields === null) || (args === null))) {
    return [reverse(acc), env, pvars];
  } else {
    const fname = xarErlAtomIdent(String(head(fields)), kw);
    const apat = head(args);
    if ((symbolp(apat) && al_equal(String(apat), "_"))) {
      return xarErlPatStructFields(tail(fields), tail(args), env, stbl, isAdt, pvars, kw, acc);
    } else {
      const [ps, env1, pv1] = xarErlRenderPat(apat, env, stbl, isAdt, pvars);
      return xarErlPatStructFields(tail(fields), tail(args), env1, stbl, isAdt, pv1, kw, cons((fname + " = " + ps), acc));
    }
  }
}

/** Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax. */
function xarErlRenderPat(pat, env, stbl, isAdt, pvars) {
  const kw = xarErlEnvKw(env);
  if ((pat === null)) {
    return ["nil", env, pvars];
  } else if (al_eq(pat, true)) {
    return [(al_truthy(isAdt) ? "_" : "true"), env, pvars];
  } else if (numberp(pat)) {
    return [String(pat), env, pvars];
  } else if (f64p(pat)) {
    return [xarErlF64Lit(pat), env, pvars];
  } else if (stringp(pat)) {
    return [xarErlEscapeStr(pat), env, pvars];
  } else if (symbolp(pat)) {
    const nm = String(pat);
    if (al_equal(nm, "_")) {
      return ["_", env, pvars];
    } else if (al_equal(nm, "nil")) {
      return ["nil", env, pvars];
    } else if (al_equal(nm, "t")) {
      return [(al_truthy(isAdt) ? "_" : "true"), env, pvars];
    } else if (al_truthy(xarAdtZeroFieldInP(pat, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(nm, env, stbl);
      return [("{" + xarErlAdtTag(vmem, kw) + "}"), env, pvars];
    } else if ((!(pvars.get(nm) === null))) {
      return [pvars.get(nm), env, pvars];
    } else {
      const [vnm, env1] = xarErlAllocVar(pat, env);
      return [vnm, env1, mapPut(pvars, nm, vnm)];
    }
  } else if ((!pairp(pat))) {
    return ["_", env, pvars];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("quote")))) {
    return [xarErlRenderQuote((pairp(tail(pat)) ? head(tail(pat)) : null), kw), env, pvars];
  } else if ((symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit")))) {
    const [els, env1, pv1] = xarErlPatList(tail(pat), env, stbl, isAdt, pvars, null);
    return [("{al_vec, [" + stringJoin(els, ", ") + "]}"), env1, pv1];
  } else if (symbolp(head(pat))) {
    const hn = String(head(pat));
    const args = tail(pat);
    if ((al_equal(hn, "cons") && (xarProperListLen(args) === 2n))) {
      const [hs, env1, pv1] = xarErlRenderPat(head(args), env, stbl, isAdt, pvars);
      const [ts, env2, pv2] = xarErlRenderPat(head(tail(args)), env1, stbl, isAdt, pv1);
      return [("[" + hs + " | " + ts + "]"), env2, pv2];
    } else if (al_equal(hn, "list")) {
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      return [("[" + stringJoin(els, ", ") + "]"), env1, pv1];
    } else if (al_equal(hn, "vec")) {
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      return [("{al_vec, [" + stringJoin(els, ", ") + "]}"), env1, pv1];
    } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(hn, env, stbl);
      const [els, env1, pv1] = xarErlPatList(args, env, stbl, isAdt, pvars, null);
      const tag = xarErlAdtTag(vmem, kw);
      if ((els === null)) {
        return [("{" + tag + "}"), env1, pv1];
      } else {
        return [("{" + tag + ", " + stringJoin(els, ", ") + "}"), env1, pv1];
      }
    } else if (al_truthy(xarStblHasInP(hn, env, stbl))) {
      const rname = xarErlStructRecName(hn, env, stbl);
      const fields = xarStblGetFieldsIn(hn, env, stbl);
      const [fls, env1, pv1] = xarErlPatStructFields(fields, args, env, stbl, isAdt, pvars, kw, null);
      return [("#" + rname + "{" + stringJoin(fls, ", ") + "}"), env1, pv1];
    } else {
      return ["_", env, pvars];
    }
  } else {
    return ["_", env, pvars];
  }
}

/** Render a list of argument expressions into Erlang expression strings while threading the used-variable set. */
function xarErlExprList(xs, env, stbl, acc) {
  if ((xs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else if (pairp(xs)) {
    const [s, u1] = xarErlExpr(head(xs), env, stbl, null, 0n);
    return xarErlExprList(tail(xs), xarErlEnvWithUsed(env, u1), stbl, cons(s, acc));
  } else {
    const [s, u1] = xarErlExpr(xs, env, stbl, null, 0n);
    return [reverse(cons(s, acc)), u1];
  }
}

/** Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence. */
function xarErlFoldBin(op, vals, acc) {
  if ((vals === null)) {
    return acc;
  } else {
    return xarErlFoldBin(op, tail(vals), ("(" + acc + " " + op + " " + head(vals) + ")"));
  }
}

/** Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons. */
function xarErlFoldCmp(op, vals, acc) {
  if (((vals === null) || (tail(vals) === null))) {
    if ((acc === null)) {
      return "true";
    } else if ((tail(acc) === null)) {
      return head(acc);
    } else {
      return ("(" + stringJoin(reverse(acc), " andalso ") + ")");
    }
  } else {
    return xarErlFoldCmp(op, tail(vals), cons(("(" + head(vals) + " " + op + " " + head(tail(vals)) + ")"), acc));
  }
}

/** Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`). */
function xarErlInfixOp(hn) {
  if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
    return "+";
  } else if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
    return "-";
  } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
    return "*";
  } else if (al_equal(hn, "f64/")) {
    return "/";
  } else if (al_equal(hn, "fxand")) {
    return "band";
  } else if (al_equal(hn, "fxor")) {
    return "bor";
  } else if (al_equal(hn, "fxxor")) {
    return "bxor";
  } else if (al_equal(hn, "fxshl")) {
    return "bsl";
  } else if (al_equal(hn, "fxshr")) {
    return "bsr";
  } else {
    return null;
  }
}

/** Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`). */
function xarErlCmpOp(hn) {
  if ((al_equal(hn, "<") || al_equal(hn, "fx<") || al_equal(hn, "f64<"))) {
    return "<";
  } else if ((al_equal(hn, "<=") || al_equal(hn, "fx<=") || al_equal(hn, "f64<="))) {
    return "=<";
  } else if ((al_equal(hn, ">") || al_equal(hn, "fx>") || al_equal(hn, "f64>"))) {
    return ">";
  } else if ((al_equal(hn, ">=") || al_equal(hn, "fx>=") || al_equal(hn, "f64>="))) {
    return ">=";
  } else if ((al_equal(hn, "=") || al_equal(hn, "f64="))) {
    return "==";
  } else if ((al_equal(hn, "fx=") || al_equal(hn, "eq") || al_equal(hn, "equal"))) {
    return "=:=";
  } else {
    return null;
  }
}

/** Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end. */
function xarErlRenderSeqItems(exprs, env, stbl, lvl, acc) {
  if ((exprs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const isLast = al_bool((tail(exprs) === null));
    const [s, u1] = xarErlExpr(head(exprs), env, stbl, isLast, lvl);
    return xarErlRenderSeqItems(tail(exprs), xarErlEnvWithUsed(env, u1), stbl, lvl, cons(s, acc));
  }
}

/** Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed. */
function xarErlRenderBody(exprs, env, stbl, inSeq, lvl) {
  const pad = xarIndent(lvl);
  if ((exprs === null)) {
    return ["nil", xarErlEnvUsed(env)];
  } else if ((tail(exprs) === null)) {
    return xarErlExpr(head(exprs), env, stbl, inSeq, lvl);
  } else {
    const [items, u1] = xarErlRenderSeqItems(exprs, env, stbl, (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n))), null);
    const sep = (",\n" + xarIndent((al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)))));
    if (al_truthy(inSeq)) {
      return [stringJoin(items, sep), u1];
    } else {
      return [("begin\n" + xarIndent(al_wrap((lvl + 1n))) + stringJoin(items, sep) + "\n" + pad + "end"), u1];
    }
  }
}

/** let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars) */
function xarErlLetPrep(bnds, outerEnv, bindEnv, stbl, lvl, acc) {
  if ((bnds === null)) {
    return [reverse(acc), bindEnv];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [rstr, u1] = xarErlExpr(rhs, xarErlEnvWithUsed(outerEnv, xarErlEnvUsed(bindEnv)), stbl, null, lvl);
    const benv1 = xarErlEnvWithUsed(bindEnv, u1);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, benv2] = xarErlAllocVar(sym_2, benv1);
    return xarErlLetPrep(tail(bnds), outerEnv, benv2, stbl, lvl, cons((nm + " = " + rstr), acc));
  }
}

/** Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables. */
function xarErlRenderLet(bnds, body, isPar, env, stbl, inSeq, lvl) {
  if (((bnds === null) || (!al_truthy(xarProperListP(bnds))))) {
    return xarErlRenderBody(body, env, stbl, inSeq, lvl);
  } else {
    const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
    const [assigns, env2] = xarErlLetPrep(bnds, env, env, stbl, ilvl, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const sep = (",\n" + pad);
    const cmt = (al_truthy(isPar) ? ("% par-let\n" + pad) : "");
    const seq = (cmt + stringJoin(assigns, sep) + sep + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** let* (sequential bindings) */
function xarErlLetstarLoop(bnds, env, stbl, lvl, acc) {
  if ((bnds === null)) {
    return [reverse(acc), env];
  } else {
    const b = head(bnds);
    const lhs = (pairp(b) ? head(b) : b);
    const rhs = ((pairp(b) && pairp(tail(b))) ? head(tail(b)) : null);
    const [rstr, u1] = xarErlExpr(rhs, env, stbl, null, lvl);
    const env1 = xarErlEnvWithUsed(env, u1);
    const [sym_2, _ht, _ty] = xarSplitLetLhs(lhs);
    const [nm, env2] = xarErlAllocVar(sym_2, env1);
    return xarErlLetstarLoop(tail(bnds), env2, stbl, lvl, cons((nm + " = " + rstr), acc));
  }
}

/** Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence. */
function xarErlRenderLetstar(bnds, body, env, stbl, inSeq, lvl) {
  if (((bnds === null) || (!al_truthy(xarProperListP(bnds))))) {
    return xarErlRenderBody(body, env, stbl, inSeq, lvl);
  } else {
    const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
    const [assigns, env2] = xarErlLetstarLoop(bnds, env, stbl, ilvl, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const sep = (",\n" + pad);
    const seq = (stringJoin(assigns, sep) + sep + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** bind / mv-let (multiple values via {values, A, B, ...}) */
function xarErlBindVarsLoop(vars, env, acc) {
  if ((vars === null)) {
    return [reverse(acc), env];
  } else {
    const [sym_2, _ht, _ty] = xarSplitLetLhs(head(vars));
    const [nm, env1] = xarErlAllocVar(sym_2, env);
    return xarErlBindVarsLoop(tail(vars), env1, cons(nm, acc));
  }
}

/** Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples. */
function xarErlRenderMvlet(vars, prod, body, env, stbl, inSeq, lvl) {
  const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
  const [pstr, u1] = xarErlExpr(prod, env, stbl, null, ilvl);
  const env1 = xarErlEnvWithUsed(env, u1);
  if (((vars === null) || (!al_truthy(xarProperListP(vars))))) {
    const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const seq = ("_ = " + pstr + ",\n" + pad + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  } else {
    const [vnames, env2] = xarErlBindVarsLoop(vars, env1, null);
    const [bstr, u2] = xarErlRenderBody(body, env2, stbl, true, ilvl);
    const pad = xarIndent(ilvl);
    const lhs = ((tail(vnames) === null) ? head(vnames) : ("{values, " + stringJoin(vnames, ", ") + "}"));
    const seq = (lhs + " = " + pstr + ",\n" + pad + bstr);
    if (al_truthy(inSeq)) {
      return [seq, u2];
    } else {
      return [("begin\n" + pad + seq + "\n" + xarIndent(lvl) + "end"), u2];
    }
  }
}

/** if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!) */
function xarErlFmtBranch(cpad, head_2, bstr, blvl) {
  if (al_truthy(xarStrContainsP(bstr, "\n"))) {
    return (cpad + head_2 + " ->\n" + xarIndent(blvl) + bstr);
  } else {
    return (cpad + head_2 + " -> " + bstr);
  }
}

/** Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position. */
function xarErlRenderIf(tst, thn, els, env, stbl, lvl) {
  const [cstr, u1] = xarErlCond(tst, env, stbl);
  const env1 = xarErlEnvWithUsed(env, u1);
  const clvl = al_wrap((lvl + 1n));
  const blvl = al_wrap((lvl + 2n));
  const pad = xarIndent(lvl);
  const cpad = xarIndent(al_wrap((lvl + 1n)));
  const [tstr, u2] = xarErlExpr(thn, env1, stbl, true, blvl);
  const [estr, u3] = xarErlExpr(els, xarErlEnvWithUsed(env1, u2), stbl, true, blvl);
  return [("case " + xarIndentCont(cstr, pad) + " of\n" + xarErlFmtBranch(cpad, "true", tstr, blvl) + ";\n" + xarErlFmtBranch(cpad, "false", estr, blvl) + "\n" + pad + "end"), u3];
}

/** Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults. */
function xarErlRenderCondLoop(clauses, env, stbl, lvl) {
  if ((clauses === null)) {
    return ["nil", xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderCondLoop(rem, env, stbl, lvl);
    } else {
      const test = head(cl);
      const body = tail(cl);
      if ((al_eq(test, true) ||
        al_eq(test, sym("else")) ||
        (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true)))) {
        if ((body === null)) {
          return ["true", xarErlEnvUsed(env)];
        } else {
          return xarErlRenderBody(body, env, stbl, true, lvl);
        }
      } else if ((body === null)) {
        const [ts, u1] = xarErlExpr(test, env, stbl, null, 0n);
        const [vnm, env1] = xarErlFreshTmp("AlCond", xarErlEnvWithUsed(env, u1));
        const [restS, u2] = xarErlRenderCondLoop(rem, env1, stbl, al_wrap((lvl + 1n)));
        const pad = xarIndent(lvl);
        const cpad = xarIndent(al_wrap((lvl + 1n)));
        return [("case " + ts + " of\n" + cpad + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + ";\n" + cpad + "_ -> " + restS + "\n" + pad + "end"), u2];
      } else {
        const [cstr, u1] = xarErlCond(test, env, stbl);
        const env1 = xarErlEnvWithUsed(env, u1);
        const clvl = al_wrap((lvl + 1n));
        const pad = xarIndent(lvl);
        const cpad = xarIndent(al_wrap((lvl + 1n)));
        const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, clvl);
        const [restS, u3] = xarErlRenderCondLoop(rem, xarErlEnvWithUsed(env1, u2), stbl, clvl);
        return [("case " + xarIndentCont(cstr, pad) + " of\n" + cpad + "true -> " + bstr + ";\n" + cpad + "false -> " + restS + "\n" + pad + "end"), u3];
      }
    }
  }
}

/** Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL. */
/** @param {string} open @param {string} close @param {XarStrList} items @param {bigint} lvl @param {bigint} limit @returns {string} */
function xarErlFmtDelim(open, close, items, lvl, limit) {
  return xarIndentCont(xarFmtDelim(open, close, items, "    ", null, limit), xarIndent(lvl));
}

/** and / or in value position (preserves Alien deciding-operand semantics) */
function xarErlRenderAndor(hn, args, env, stbl, lvl) {
  const n = xarProperListLen(args);
  const pad = xarIndent(lvl);
  const cpad = xarIndent(al_wrap((lvl + 1n)));
  const bpad = xarIndent(al_wrap((lvl + 2n)));
  if ((n === 0n)) {
    return [(al_equal(hn, "and") ? "true" : "nil"), xarErlEnvUsed(env)];
  } else if ((n === 1n)) {
    return xarErlExpr(head(args), env, stbl, null, lvl);
  } else if (al_truthy(xarErlAllStaticBoolP(args, env))) {
    const [parts, u1] = xarErlExprList(args, env, stbl, null);
    const op = (al_equal(hn, "and") ? "andalso" : "orelse");
    return [xarIndentCont(xarFmtBinChain(parts, op, "    ", 96n), pad), u1];
  } else if (al_equal(hn, "and")) {
    const [cstr, u1] = xarErlCond(head(args), env, stbl);
    const [rstr, u2] = xarErlRenderAndor(hn, tail(args), xarErlEnvWithUsed(env, u1), stbl, al_wrap((lvl + 2n)));
    const inline = ("case " + cstr + " of true -> " + rstr + "; false -> nil end");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return [inline, u2];
    } else {
      return [("case " + xarIndentCont(cstr, pad) + " of\n" + cpad + "true ->\n" + bpad + rstr + ";\n" + cpad + "false -> nil\n" + pad + "end"), u2];
    }
  } else {
    const [fstr, u1] = xarErlExpr(head(args), env, stbl, null, lvl);
    const [vnm, env1] = xarErlFreshTmp("AlOr", xarErlEnvWithUsed(env, u1));
    const [rstr, u2] = xarErlRenderAndor(hn, tail(args), env1, stbl, al_wrap((lvl + 2n)));
    const inline = ("case " + fstr + " of " + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + "; _ -> " + rstr + " end");
    if (((al_len(inline) <= 96n) && (stringFind(inline, "\n", 0n) < 0n))) {
      return [inline, u2];
    } else {
      return [("case " + fstr + " of\n" + cpad + vnm + " when " + vnm + " =/= nil, " + vnm + " =/= false -> " + vnm + ";\n" + cpad + "_ ->\n" + bpad + rstr + "\n" + pad + "end"), u2];
    }
  }
}

/** case (Alien multi-key equality dispatch) */
function xarErlCaseGuardList(vnm, keys, kw, acc) {
  if ((keys === null)) {
    return stringJoin(reverse(acc), "; ");
  } else {
    return xarErlCaseGuardList(vnm, tail(keys), kw, cons((vnm + " =:= " + xarErlRenderQuote(head(keys), kw)), acc));
  }
}

/** Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults. */
function xarErlRenderCaseClauses(clauses, env, stbl, lvl, hasDef, acc) {
  if (((clauses === null) || al_truthy(hasDef))) {
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const finalAcc = (al_truthy(hasDef) ? acc : cons((cpad + "_ -> nil"), acc));
    return [reverse(finalAcc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderCaseClauses(rem, env, stbl, lvl, hasDef, acc);
    } else {
      const kpat = head(cl);
      const body = ((tail(cl) === null) ? [null] : tail(cl));
      const cpad = xarIndent(al_wrap((lvl + 1n)));
      const kw = xarErlEnvKw(env);
      if (al_truthy(xarCaseDefaultP(kpat))) {
        const [bstr, u1] = xarErlRenderBody(body, env, stbl, true, al_wrap((lvl + 1n)));
        return xarErlRenderCaseClauses(null, xarErlEnvWithUsed(env, u1), stbl, lvl, true, cons((cpad + "_ -> " + bstr), acc));
      } else if ((xarCaseKeys(kpat) === null)) {
        return xarErlRenderCaseClauses(rem, env, stbl, lvl, null, acc);
      } else {
        const keys = xarCaseKeys(kpat);
        if ((tail(keys) === null)) {
          const klit = xarErlRenderQuote(head(keys), kw);
          const [bstr, u1] = xarErlRenderBody(body, env, stbl, true, al_wrap((lvl + 1n)));
          return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env, u1), stbl, lvl, null, cons((cpad + klit + " -> " + bstr), acc));
        } else {
          const [vnm, env1] = xarErlFreshTmp("AlCase", env);
          const grd = xarErlCaseGuardList(vnm, keys, kw, null);
          const [bstr, u1] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
          return xarErlRenderCaseClauses(rem, xarErlEnvWithUsed(env1, u1), stbl, lvl, null, cons((cpad + vnm + " when " + grd + " -> " + bstr), acc));
        }
      }
    }
  }
}

/** Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty. */
function xarErlRenderCase(scrut, clauses, env, stbl, lvl) {
  const [sstr, u1] = xarErlExpr(scrut, env, stbl, null, 0n);
  const env1 = xarErlEnvWithUsed(env, u1);
  const pad = xarIndent(lvl);
  if ((clauses === null)) {
    return [("begin _ = " + sstr + ", nil end"), u1];
  } else {
    const [cls, u2] = xarErlRenderCaseClauses(clauses, env1, stbl, lvl, null, null);
    return [("case " + sstr + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u2];
  }
}

/** match (Alien structural/ADT pattern matching with :when guards and or-patterns) */
function xarErlPatIsWildP(pat, env, stbl, isAdt) {
  if (al_eq(pat, sym("_"))) {
    return true;
  } else if (al_eq(pat, sym("else"))) {
    return true;
  } else if ((al_truthy(isAdt) && al_eq(pat, true))) {
    return true;
  } else if (symbolp(pat)) {
    const nm = String(pat);
    return (
      al_bool((!(al_equal(nm, "nil")))) &&
      (al_bool((!(al_equal(nm, "t")))) && al_bool((!(al_truthy(xarAdtZeroFieldInP(pat, env, stbl))))))
    );
  } else {
    return null;
  }
}

/** Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks. */
function xarErlRenderMatchAlts(alts, hasG, guard, body, remClauses, env, stbl, isAdt, lvl, acc) {
  if ((alts === null)) {
    return [acc, xarErlEnvUsed(env)];
  } else {
    const pat = head(alts);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [pstr, env1, _pv] = xarErlRenderPat(pat, env, stbl, isAdt, new Map());
    if ((!al_truthy(hasG))) {
      const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, cons((cpad + pstr + " -> " + bstr), acc));
    } else if (al_truthy(xarErlGuardSafeP(guard, env1))) {
      const [gstr, u2] = xarErlGuardExpr(guard, env1, stbl);
      const [bstr, u3] = xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc));
    } else {
      const [gstr, u2] = xarErlCond(guard, env1, stbl);
      const env2 = xarErlEnvWithUsed(env1, u2);
      const [bstr, u3] = xarErlRenderBody(body, env2, stbl, true, al_wrap((lvl + 2n)));
      const [vnm, env3] = xarErlFreshTmp("AlVal", xarErlEnvWithUsed(env, u3));
      const [fstr, u4] = (
  (remClauses === null)
    ? ["nil", xarErlEnvUsed(env3)]
    : xarErlRenderMatchOnVar(vnm, remClauses, env3, stbl, isAdt, al_wrap((lvl + 2n)))
);
      const pbind = (al_equal(pstr, "_") ? vnm : (pstr + " = " + vnm));
      const bpad = xarIndent(al_wrap((lvl + 2n)));
      const clS = (cpad + pbind + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end");
      return xarErlRenderMatchAlts(tail(alts), hasG, guard, body, remClauses, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, cons(clS, acc));
    }
  }
}

/** Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive. */
function xarErlRenderMatchClauses(clauses, env, stbl, isAdt, lvl, hasWild, acc) {
  if (((clauses === null) || al_truthy(hasWild))) {
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const finalAcc = (al_truthy(hasWild) ? acc : cons((cpad + "_ -> nil"), acc));
    return [reverse(finalAcc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderMatchClauses(rem, env, stbl, isAdt, lvl, hasWild, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const alts = xarErlExpandOrPat(pat);
      const wildNow = ((!al_truthy(hasG)) ? xarErlPatIsWildP(pat, env, stbl, isAdt) : null);
      const [acc1, u1] = xarErlRenderMatchAlts(alts, hasG, guard, body, rem, env, stbl, isAdt, lvl, acc);
      return xarErlRenderMatchClauses((al_truthy(wildNow) ? null : rem), xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, wildNow, acc1);
    }
  }
}

/** Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false. */
function xarErlRenderMatchOnVar(vnm, clauses, env, stbl, isAdt, lvl) {
  const pad = xarIndent(lvl);
  const [cls, u1] = xarErlRenderMatchClauses(clauses, env, stbl, isAdt, lvl, null, null);
  return [("case " + vnm + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u1];
}

/** Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards. */
function xarErlRenderMatch(scrut, clauses, env, stbl, lvl) {
  const [sstr, u1] = xarErlExpr(scrut, env, stbl, null, 0n);
  const env1 = xarErlEnvWithUsed(env, u1);
  const pad = xarIndent(lvl);
  if ((clauses === null)) {
    return [("begin _ = " + sstr + ", nil end"), u1];
  } else {
    const isAdt = xarMatchAdtInP(clauses, env1, stbl);
    const [cls, u2] = xarErlRenderMatchClauses(clauses, env1, stbl, isAdt, lvl, null, null);
    return [("case " + sstr + " of\n" + stringJoin(cls, ";\n") + "\n" + pad + "end"), u2];
  }
}

/** recv-match -> native Erlang `receive ... after ... end`! */
function xarErlFindWildClause(clauses, env, stbl, isAdt) {
  if ((clauses === null)) {
    return null;
  } else {
    const cl = head(clauses);
    if (pairp(cl)) {
      const [pat, hasG, _g, rawBody] = xarSplitMatchClause(cl);
      if (((!al_truthy(hasG)) && al_truthy(xarErlPatIsWildP(pat, env, stbl, isAdt)))) {
        if ((rawBody === null)) {
          return [null];
        } else {
          return rawBody;
        }
      } else {
        return xarErlFindWildClause(tail(clauses), env, stbl, isAdt);
      }
    } else {
      return xarErlFindWildClause(tail(clauses), env, stbl, isAdt);
    }
  }
}

/** Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions. */
function xarErlRenderRecvAlts(alts, hasG, guard, body, wildBody, env, stbl, isAdt, lvl, acc) {
  if ((alts === null)) {
    return [acc, xarErlEnvUsed(env)];
  } else {
    const pat = head(alts);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [pstr, env1, _pv] = xarErlRenderPat(pat, env, stbl, isAdt, new Map());
    if ((!al_truthy(hasG))) {
      const [bstr, u2] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u2), stbl, isAdt, lvl, cons((cpad + pstr + " -> " + bstr), acc));
    } else if (al_truthy(xarErlGuardSafeP(guard, env1))) {
      const [gstr, u2] = xarErlGuardExpr(guard, env1, stbl);
      const [bstr, u3] = xarErlRenderBody(body, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u3), stbl, isAdt, lvl, cons((cpad + pstr + " when " + gstr + " -> " + bstr), acc));
    } else {
      const [gstr, u2] = xarErlCond(guard, env1, stbl);
      const env2 = xarErlEnvWithUsed(env1, u2);
      const [bstr, u3] = xarErlRenderBody(body, env2, stbl, true, al_wrap((lvl + 2n)));
      const [fstr, u4] = (
  (!(wildBody === null))
    ? xarErlRenderBody(wildBody, xarErlEnvWithUsed(env, u3), stbl, true, al_wrap((lvl + 2n)))
    : ["error(invalid_message)", u3]
);
      const bpad = xarIndent(al_wrap((lvl + 2n)));
      const clS = (cpad + pstr + " ->\n" + bpad + "case " + gstr + " of\n" + bpad + "    true -> " + bstr + ";\n" + bpad + "    false -> " + fstr + "\n" + bpad + "end");
      return xarErlRenderRecvAlts(tail(alts), hasG, guard, body, wildBody, xarErlEnvWithUsed(env, u4), stbl, isAdt, lvl, cons(clS, acc));
    }
  }
}

/** Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms. */
function xarErlRenderRecvClauses(clauses, wildBody, env, stbl, isAdt, lvl, acc) {
  if ((clauses === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const cl = head(clauses);
    const rem = tail(clauses);
    if ((!pairp(cl))) {
      return xarErlRenderRecvClauses(rem, wildBody, env, stbl, isAdt, lvl, acc);
    } else {
      const [pat, hasG, guard, rawBody] = xarSplitMatchClause(cl);
      const body = ((rawBody === null) ? [null] : rawBody);
      const alts = xarErlExpandOrPat(pat);
      const [acc1, u1] = xarErlRenderRecvAlts(alts, hasG, guard, body, wildBody, env, stbl, isAdt, lvl, acc);
      return xarErlRenderRecvClauses(rem, wildBody, xarErlEnvWithUsed(env, u1), stbl, isAdt, lvl, acc1);
    }
  }
}

/** Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block. */
function xarErlRenderRecvMatch(args, env, stbl, lvl) {
  const [pcls, hasAfter, toE, abody] = xarSplitRecvClauses(args, null);
  if (((pcls === null) && (!al_truthy(hasAfter)))) {
    return ["nil", xarErlEnvUsed(env)];
  } else {
    const isAdt = xarMatchAdtInP(pcls, env, stbl);
    const wildBody = xarErlFindWildClause(pcls, env, stbl, isAdt);
    const pad = xarIndent(lvl);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    const [cls, u1] = xarErlRenderRecvClauses(pcls, wildBody, env, stbl, isAdt, lvl, null);
    const env1 = xarErlEnvWithUsed(env, u1);
    const pstr = ((cls === null) ? "" : ("\n" + stringJoin(cls, ";\n")));
    if ((!al_truthy(hasAfter))) {
      return [("receive" + pstr + "\n" + pad + "end"), u1];
    } else {
      const [tstr, u2] = xarErlExpr(toE, env1, stbl, null, 0n);
      const [astr, u3] = xarErlRenderBody(abody, xarErlEnvWithUsed(env1, u2), stbl, true, al_wrap((lvl + 1n)));
      return [("receive" + pstr + "\n" + pad + "after " + tstr + " ->\n" + cpad + astr + "\n" + pad + "end"), u3];
    }
  }
}

/** Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal. */
/** @param {XarStrList} vals @param {XarStrList} acc @returns {XarStrList} */
function xarErlMapPairs(vals, acc) {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    const k = head(vals);
    const v = al_list_head_or(tail(vals), "nil");
    const rem = (pairp(tail(vals)) ? tail(tail(vals)) : null);
    return xarErlMapPairs(rem, cons((k + " => " + v), acc));
  }
}

/** Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly. */
function xarErlRenderSpawn(args, env, stbl) {
  const n = xarProperListLen(args);
  if ((n === 0n)) {
    return ["spawn(fun() -> nil end)", xarErlEnvUsed(env)];
  } else if ((n === 1n)) {
    const fnE = head(args);
    if ((symbolp(fnE) && (xarErlEnvRmap(env).get(String(fnE)) === null))) {
      return [("spawn(fun() -> " + xarErlResolveCallTarget(String(fnE), env, stbl) + "() end)"), xarErlEnvUsed(env)];
    } else {
      const [fs, u1] = xarErlExpr(fnE, env, stbl, null, 0n);
      return [("spawn(fun() -> (" + fs + ")() end)"), u1];
    }
  } else {
    const fnE = head(args);
    const alst = head(tail(args));
    if ((pairp(alst) &&
      symbolp(head(alst)) &&
      al_eq(head(alst), sym("list")) &&
      al_truthy(xarProperListP(tail(alst))))) {
      const [avals, u1] = xarErlExprList(tail(alst), env, stbl, null);
      if ((symbolp(fnE) && (xarErlEnvRmap(env).get(String(fnE)) === null))) {
        return [("spawn(fun() -> " + xarErlResolveCallTarget(String(fnE), env, stbl) + "(" + stringJoin(avals, ", ") + ") end)"), u1];
      } else {
        const [fs, u2] = xarErlExpr(fnE, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
        return [("spawn(fun() -> (" + fs + ")(" + stringJoin(avals, ", ") + ") end)"), u2];
      }
    } else {
      const [fs, u1] = xarErlExpr(fnE, env, stbl, null, 0n);
      const [as, u2] = xarErlExpr(alst, xarErlEnvWithUsed(env, u1), stbl, null, 0n);
      return [("spawn(fun() -> al_apply(" + fs + ", " + as + ") end)"), u2];
    }
  }
}

/** Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars. */
function xarErlExpr(expr, env, stbl, inSeq, lvl) {
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  if ((expr === null)) {
    return ["nil", u];
  } else if (al_eq(expr, true)) {
    return ["true", u];
  } else if (numberp(expr)) {
    return [String(expr), u];
  } else if (f64p(expr)) {
    return [xarErlF64Lit(expr), u];
  } else if (stringp(expr)) {
    return [xarErlEscapeStr(expr), u];
  } else if (symbolp(expr)) {
    const raw = String(expr);
    const lhit = xarErlEnvRmap(env).get(raw);
    if ((!(lhit === null))) {
      return [lhit, u];
    } else if (al_equal(raw, "nil")) {
      return ["nil", u];
    } else if (al_equal(raw, "t")) {
      return ["true", u];
    } else if (al_truthy(xarAdtZeroFieldInP(expr, env, stbl))) {
      const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(raw, env, stbl);
      return [("{" + xarErlAdtTag(vmem, kw) + "}"), u];
    } else if ((!(xarErlLookupVarDef(raw, env) === null))) {
      return [(xarErlLookupVarDef(raw, env) + "()"), u];
    } else if ((!(xarErlLookupFunEntry(raw, env, stbl) === null))) {
      const fe = xarErlLookupFunEntry(raw, env, stbl);
      return [("fun " + head(fe) + "/" + String(tail(fe))), u];
    } else {
      return [xarErlAtomLit(raw, kw), u];
    }
  } else if ((!pairp(expr))) {
    return [xarErlEscapeStr(formatSexp(expr)), u];
  } else if ((!symbolp(head(expr)))) {
    const [fs, u1] = xarErlExpr(head(expr), env, stbl, null, 0n);
    const [avals, u2] = xarErlExprList(tail(expr), xarErlEnvWithUsed(env, u1), stbl, null);
    return [("(" + fs + ")(" + stringJoin(avals, ", ") + ")"), u2];
  } else {
    return xarErlCallExpr(expr, env, stbl, inSeq, lvl);
  }
}

/** Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls. */
function xarErlCallExpr(expr, env, stbl, inSeq, lvl) {
  const hd = head(expr);
  const args = tail(expr);
  const hn = String(hd);
  const n = xarProperListLen(args);
  const kw = xarErlEnvKw(env);
  const u = xarErlEnvUsed(env);
  const lhit = xarErlEnvRmap(env).get(hn);
  if (((!al_truthy(xarSpecialHeadP(hn))) && (!(lhit === null)))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [(lhit + "(" + stringJoin(avals, ", ") + ")"), u1];
  } else if (al_equal(hn, "quote")) {
    return [(pairp(args) ? xarIndentCont(xarErlRenderQuote(head(args), kw), xarIndent(lvl)) : "nil"), u];
  } else if (al_equal(hn, "quasiquote")) {
    if (pairp(args)) {
      return xarErlRenderQq(head(args), env, stbl);
    } else {
      return ["nil", u];
    }
  } else if (al_equal(hn, "__xa_vec_lit")) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [xarErlFmtDelim("al_vec([", "])", avals, lvl, 100n), u1];
  } else if (al_equal(hn, "->>")) {
    return xarErlExpr(xarDesugarThread(args, env), env, stbl, inSeq, lvl);
  } else if (al_equal(hn, "if")) {
    if ((n < 2n)) {
      return ["nil", u];
    } else {
      return xarErlRenderIf(head(args), head(tail(args)), ((n >= 3n) ? head(tail(tail(args))) : null), env, stbl, lvl);
    }
  } else if (al_equal(hn, "cond")) {
    return xarErlRenderCondLoop(args, env, stbl, lvl);
  } else if (al_truthy(xarStrEq2(hn, "and", "or"))) {
    return xarErlRenderAndor(hn, args, env, stbl, lvl);
  } else if ((al_equal(hn, "not") && (n === 1n))) {
    const [s, u1] = xarErlCond(head(args), env, stbl);
    return [("(not " + s + ")"), u1];
  } else if (al_truthy(xarStrEq2(hn, "let", "par-let"))) {
    if ((!pairp(args))) {
      return ["nil", u];
    } else {
      return xarErlRenderLet(head(args), ((tail(args) === null) ? [null] : tail(args)), al_equal(hn, "par-let"), env, stbl, inSeq, lvl);
    }
  } else if (al_equal(hn, "let*")) {
    if ((!pairp(args))) {
      return ["nil", u];
    } else {
      return xarErlRenderLetstar(head(args), ((tail(args) === null) ? [null] : tail(args)), env, stbl, inSeq, lvl);
    }
  } else if (al_truthy(xarStrEq2(hn, "bind", "mv-let"))) {
    if ((n < 2n)) {
      return ["nil", u];
    } else {
      return xarErlRenderMvlet(head(args), head(tail(args)), ((tail(tail(args)) === null) ? [null] : tail(tail(args))), env, stbl, inSeq, lvl);
    }
  } else if (al_equal(hn, "progn")) {
    return xarErlRenderBody(args, env, stbl, inSeq, lvl);
  } else if (al_equal(hn, "with-arena")) {
    const ilvl = (al_truthy(inSeq) ? lvl : al_wrap((lvl + 1n)));
    const [bstr, u1] = xarErlRenderBody(args, env, stbl, true, ilvl);
    if (al_truthy(inSeq)) {
      return [("% with-arena\n" + xarIndent(ilvl) + bstr), u1];
    } else {
      return [("begin\n" + xarIndent(ilvl) + "% with-arena\n" + xarIndent(ilvl) + bstr + "\n" + xarIndent(lvl) + "end"), u1];
    }
  } else if (al_equal(hn, "case")) {
    if ((!pairp(args))) {
      return ["nil", u];
    } else {
      return xarErlRenderCase(head(args), tail(args), env, stbl, lvl);
    }
  } else if (al_equal(hn, "match")) {
    if ((!pairp(args))) {
      return ["nil", u];
    } else {
      return xarErlRenderMatch(head(args), tail(args), env, stbl, lvl);
    }
  } else if ((al_equal(hn, "self") && (n === 0n))) {
    return ["self()", u];
  } else if (al_equal(hn, "spawn")) {
    return xarErlRenderSpawn(args, env, stbl);
  } else if ((al_equal(hn, "send") && (n === 2n))) {
    const [p, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [m, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("(" + p + " ! " + m + ")"), u2];
  } else if ((al_equal(hn, "recv") && (n === 0n))) {
    const [mv, env1] = xarErlFreshTmp("AlMsg", env);
    return [("receive " + mv + " -> " + mv + " end"), xarErlEnvUsed(env1)];
  } else if ((al_equal(hn, "recv-timeout") && (n === 1n))) {
    const [ms, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [mv, env1] = xarErlFreshTmp("AlMsg", xarErlEnvWithUsed(env, u1));
    return [("receive " + mv + " -> " + mv + " after " + ms + " -> nil end"), xarErlEnvUsed(env1)];
  } else if (al_equal(hn, "recv-match")) {
    return xarErlRenderRecvMatch(args, env, stbl, lvl);
  } else if (al_equal(hn, "lambda")) {
    const params = (pairp(args) ? head(args) : null);
    const body = ((pairp(args) && pairp(tail(args))) ? tail(args) : [null]);
    const [pnames, _pt, _pr, _pu, env1] = xarErlBindParamsEx(params, env, stbl, null, null, null, null);
    const [bstr, u1] = xarErlRenderBody(body, env1, stbl, true, al_wrap((lvl + 1n)));
    return [("fun(" + stringJoin(pnames, ", ") + ") -> " + bstr + " end"), u1];
  } else if ((al_equal(hn, "funcall") && (n >= 1n))) {
    const [fs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [avals, u2] = xarErlExprList(tail(args), xarErlEnvWithUsed(env, u1), stbl, null);
    const fcall = (
      (symbolp(head(args)) && (!(xarErlEnvRmap(env).get(String(head(args))) === null)))
        ? fs
        : ("(" + fs + ")")
    );
    return [(fcall + "(" + stringJoin(avals, ", ") + ")"), u2];
  } else if ((al_equal(hn, "apply") && (n === 2n))) {
    const [fs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [as, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("al_apply(" + fs + ", " + as + ")"), u2];
  } else if (al_equal(hn, "values")) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    if ((avals === null)) {
      return ["{values}", u1];
    } else if ((tail(avals) === null)) {
      return [head(avals), u1];
    } else {
      return [("{values, " + stringJoin(avals, ", ") + "}"), u1];
    }
  } else if (al_equal(hn, "error")) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    if ((avals === null)) {
      return ["error(alien_error)", u1];
    } else if ((tail(avals) === null)) {
      return [("error(" + head(avals) + ")"), u1];
    } else {
      return [("error({" + stringJoin(avals, ", ") + "})"), u1];
    }
  } else if (al_equal(hn, "catch-return")) {
    const cbody = ((args === null) ? [null] : args);
    const [bstr, u1] = xarErlRenderBody(cbody, env, stbl, true, al_wrap((lvl + 1n)));
    const [rv, env1] = xarErlFreshTmp("AlRv", xarErlEnvWithUsed(env, u1));
    const pad = xarIndent(lvl);
    const cpad = xarIndent(al_wrap((lvl + 1n)));
    return [("try\n" + cpad + bstr + "\n" + pad + "catch\n" + cpad + "throw:{al_return, " + rv + "} -> " + rv + "\n" + pad + "end"), xarErlEnvUsed(env1)];
  } else if (al_equal(hn, "return-val")) {
    const [vstr, u1] = ((args === null) ? ["nil", u] : xarErlExpr(head(args), env, stbl, null, 0n));
    return [("throw({al_return, " + vstr + "})"), u1];
  } else if ((al_equal(hn, "future") && (n >= 1n))) {
    const [bstr, u1] = xarErlRenderBody(args, env, stbl, true, al_wrap((lvl + 1n)));
    return [("al_future(fun() -> " + bstr + " end)"), u1];
  } else if ((al_equal(hn, "force") && (n === 1n))) {
    const [fs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_force(" + fs + ")"), u1];
  } else if ((al_equal(hn, "futurep") && (n === 1n))) {
    const [xs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    if (al_truthy(xarAtomExprP(head(args)))) {
      return [("(is_tuple(" + xs + ") andalso element(1, " + xs + ") =:= al_future)"), u1];
    } else {
      return [("al_futurep(" + xs + ")"), u1];
    }
  } else if ((al_equal(hn, "xa-try") && (n === 1n))) {
    const [ts, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_try(" + ts + ")"), u1];
  } else if ((al_equal(hn, "setq") && (n === 2n) && symbolp(head(args)))) {
    const katom = xarErlAtomLit(String(head(args)), kw);
    const [vs, u1] = xarErlExpr(head(tail(args)), env, stbl, null, 0n);
    const [tv, env1] = xarErlFreshTmp("AlSet", xarErlEnvWithUsed(env, u1));
    return [("begin " + tv + " = " + vs + ", _ = put(" + katom + ", " + tv + "), " + tv + " end"), xarErlEnvUsed(env1)];
  } else if ((al_equal(hn, "while") && (n >= 1n))) {
    const [cs, u1] = xarErlCond(head(args), env, stbl);
    const [bs, u2] = xarErlRenderBody(((tail(args) === null) ? [null] : tail(args)), xarErlEnvWithUsed(env, u1), stbl, true, al_wrap((lvl + 1n)));
    return [("al_while(fun() -> " + cs + " end, fun() -> " + bs + " end)"), u2];
  } else if ((al_truthy(xarStrEq2(hn, "/", "fx/")) && (n >= 2n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    const res = xarRenderHelperFold("al_div", tail(avals), head(avals));
    return [(al_equal(hn, "fx/") ? ("al_wrap(" + res + ")") : res), u1];
  } else if ((al_truthy(xarStrEq2(hn, "mod", "fxmod")) && (n >= 2n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [xarRenderHelperFold("al_mod", tail(avals), head(avals)), u1];
  } else if ((!(xarErlInfixOp(hn) === null))) {
    const op = xarErlInfixOp(hn);
    const wrap = xarFxWrapOpP(hn);
    if ((n === 0n)) {
      if ((al_equal(hn, "+") || al_equal(hn, "fx+") || al_equal(hn, "f64+"))) {
        return ["0", u];
      } else if ((al_equal(hn, "*") || al_equal(hn, "fx*") || al_equal(hn, "f64*"))) {
        return ["1", u];
      } else {
        return ["0", u];
      }
    } else if ((n === 1n)) {
      const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
      if ((al_equal(hn, "-") || al_equal(hn, "fx-") || al_equal(hn, "f64-"))) {
        const r = ("(-" + xarWrapRecv(a0) + ")");
        return [(al_truthy(wrap) ? ("al_wrap(" + r + ")") : r), u1];
      } else {
        return [a0, u1];
      }
    } else {
      const [avals, u1] = xarErlExprList(args, env, stbl, null);
      const r = xarErlFoldBin(op, tail(avals), head(avals));
      return [(al_truthy(wrap) ? ("al_wrap(" + r + ")") : r), u1];
    }
  } else if ((!(xarErlCmpOp(hn) === null))) {
    const op = xarErlCmpOp(hn);
    if ((n < 2n)) {
      return ["true", u];
    } else {
      const [avals, u1] = xarErlExprList(args, env, stbl, null);
      return [xarErlFoldCmp(op, avals, null), u1];
    }
  } else if ((al_equal(hn, "null") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    if (al_truthy(xarAtomExprP(head(args)))) {
      return [("(" + a0 + " =:= nil orelse " + a0 + " =:= [])"), u1];
    } else {
      return [("al_null(" + a0 + ")"), u1];
    }
  } else if ((al_equal(hn, "pairp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    if (al_truthy(xarAtomExprP(head(args)))) {
      return [("(is_list(" + a0 + ") andalso " + a0 + " =/= [])"), u1];
    } else {
      return [("al_pairp(" + a0 + ")"), u1];
    }
  } else if ((al_equal(hn, "numberp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_number(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "f64p") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_float(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "symbolp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_atom(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "stringp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_list(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "mapp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_map(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "pidp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("is_pid(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "pvecp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_vecp(" + a0 + ")"), u1];
  } else if (((al_equal(hn, "vecp") ||
      al_equal(hn, "i64-vecp") ||
      al_equal(hn, "f64-vecp") ||
      al_equal(hn, "f32-vecp") ||
      al_equal(hn, "i32-vecp") ||
      al_equal(hn, "u8-vecp")) &&
    (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    if (al_truthy(xarAtomExprP(head(args)))) {
      return [("(is_tuple(" + a0 + ") andalso element(1, " + a0 + ") =:= al_vec)"), u1];
    } else {
      return [("al_vecp(" + a0 + ")"), u1];
    }
  } else if ((al_equal(hn, "cons") && (n === 2n))) {
    const [h, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    if ((head(tail(args)) === null)) {
      return [("[" + h + "]"), u1];
    } else {
      const [tl, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
      return [("[" + h + " | " + tl + "]"), u2];
    }
  } else if ((al_equal(hn, "car") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_car(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "cdr") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_cdr(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "cadr") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_car(al_cdr(" + a0 + "))"), u1];
  } else if ((al_equal(hn, "cddr") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_cdr(al_cdr(" + a0 + "))"), u1];
  } else if (al_equal(hn, "list")) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [xarErlFmtDelim("[", "]", avals, lvl, 100n), u1];
  } else if (al_equal(hn, "vec")) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [xarErlFmtDelim("al_vec([", "])", avals, lvl, 100n), u1];
  } else if ((al_equal(hn, "nth") && (n === 2n))) {
    const [i, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [xs, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("al_nth(" + i + ", " + xs + ")"), u2];
  } else if ((al_equal(hn, "reverse") && (n === 1n))) {
    const [xs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("lists:reverse(" + xs + ")"), u1];
  } else if ((al_equal(hn, "append") && (n === 2n))) {
    const [a, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [b, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("(" + a + " ++ " + b + ")"), u2];
  } else if ((al_equal(hn, "make-map") && (n === 0n))) {
    return ["#{}", u];
  } else if (al_equal(hn, "map")) {
    if ((args === null)) {
      return ["#{}", u];
    } else {
      const [avals, u1] = xarErlExprList(args, env, stbl, null);
      return [("#{" + stringJoin(xarErlMapPairs(avals, null), ", ") + "}"), u1];
    }
  } else if ((al_truthy(xarStrEq2(hn, "map-get", "get")) && (n === 2n))) {
    const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("maps:get(" + k + ", " + m + ", nil)"), u2];
  } else if ((al_truthy(xarStrEq2(hn, "map-get-or", "get-or")) && (n === 3n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("al_map_get_or(" + stringJoin(avals, ", ") + ")"), u1];
  } else if ((al_truthy(xarStrEq2(hn, "vec-get-or", "pvec-get-or")) && (n === 3n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("al_vec_get_or(" + stringJoin(avals, ", ") + ")"), u1];
  } else if ((al_equal(hn, "list-head-or") && (n === 2n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("al_list_head_or(" + stringJoin(avals, ", ") + ")"), u1];
  } else if ((al_equal(hn, "try-parse-lisp") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_try_parse_lisp(" + a0 + ")"), u1];
  } else if ((al_truthy(xarStrEq2(hn, "map-has", "has")) && (n === 2n))) {
    const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("maps:is_key(" + k + ", " + m + ")"), u2];
  } else if ((al_equal(hn, "map-put") && (n === 3n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("maps:put(" + head(tail(avals)) + ", " + head(tail(tail(avals))) + ", " + head(avals) + ")"), u1];
  } else if ((al_equal(hn, "put") && (n === 3n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("al_put(" + stringJoin(avals, ", ") + ")"), u1];
  } else if ((al_truthy(xarStrEq2(hn, "map-del", "del")) && (n === 2n))) {
    const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [k, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("maps:remove(" + k + ", " + m + ")"), u2];
  } else if ((al_equal(hn, "map-keys") && (n === 1n))) {
    const [m, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("maps:keys(" + m + ")"), u1];
  } else if (al_truthy(xarStrEq2(hn, "string-append", "cat"))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    if ((avals === null)) {
      return ["\"\"", u1];
    } else if ((tail(avals) === null)) {
      return [head(avals), u1];
    } else {
      return [("(" + stringJoin(avals, " ++ ") + ")"), u1];
    }
  } else if ((al_equal(hn, "str") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_str(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "int") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_int(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "f64") && (n === 1n))) {
    if (numberp(head(args))) {
      return [(String(head(args)) + ".0"), u];
    } else {
      const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
      return [("al_f64(" + a0 + ")"), u1];
    }
  } else if ((al_equal(hn, "f64->int") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("trunc(" + a0 + ")"), u1];
  } else if ((al_truthy(xarStrEq2(hn, "string-to-symbol", "sym")) && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_sym(" + a0 + ")"), u1];
  } else if ((al_equal(hn, "string-downcase") && (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("string:lowercase(" + a0 + ")"), u1];
  } else if (((al_equal(hn, "string-length") ||
      al_equal(hn, "vec-len") ||
      al_equal(hn, "pvec-len") ||
      al_equal(hn, "map-len") ||
      al_equal(hn, "length") ||
      al_equal(hn, "slice-len") ||
      al_equal(hn, "i64-vec-len") ||
      al_equal(hn, "f32-vec-len") ||
      al_equal(hn, "i32-vec-len") ||
      al_equal(hn, "u8-vec-len") ||
      al_equal(hn, "len")) &&
    (n === 1n))) {
    const [a0, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_len(" + a0 + ")"), u1];
  } else if (((al_equal(hn, "at") ||
      al_equal(hn, "vec-ref") ||
      al_equal(hn, "pvec-ref") ||
      al_equal(hn, "char-code-at") ||
      al_equal(hn, "byte") ||
      al_equal(hn, "i64-vec-ref") ||
      al_equal(hn, "f32-vec-ref") ||
      al_equal(hn, "i32-vec-ref") ||
      al_equal(hn, "u8-vec-ref")) &&
    (n === 2n))) {
    const [v, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [i, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("al_at(" + v + ", " + i + ")"), u2];
  } else if (((al_equal(hn, "sub") || al_equal(hn, "slice") || al_equal(hn, "substring")) && (n === 3n))) {
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [("al_sub(" + stringJoin(avals, ", ") + ")"), u1];
  } else if (((al_equal(hn, "i64-vec-from-list") ||
      al_equal(hn, "f32-vec-from-list") ||
      al_equal(hn, "i32-vec-from-list") ||
      al_equal(hn, "u8-vec-from-list")) &&
    (n === 1n))) {
    const [xs, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_vec(" + xs + ")"), u1];
  } else if (((al_equal(hn, "i64-vec-make") ||
      al_equal(hn, "f32-vec-make") ||
      al_equal(hn, "i32-vec-make") ||
      al_equal(hn, "u8-vec-make")) &&
    (n === 2n))) {
    const [cnt, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    const [fill, u2] = xarErlExpr(head(tail(args)), xarErlEnvWithUsed(env, u1), stbl, null, 0n);
    return [("al_vec(lists:duplicate(" + cnt + ", " + fill + "))"), u2];
  } else if (((al_equal(hn, "i64-vec-sum") ||
      al_equal(hn, "f64-vec-sum") ||
      al_equal(hn, "f32-vec-sum") ||
      al_equal(hn, "i32-vec-sum") ||
      al_equal(hn, "u8-vec-sum")) &&
    (n === 1n))) {
    const [v, u1] = xarErlExpr(head(args), env, stbl, null, 0n);
    return [("al_vec_sum(" + v + ")"), u1];
  } else if (al_truthy(xarAdtCtorHeadP(hn, env, stbl))) {
    const [_ak, _bk, vmem, _tm] = xarResolveAdtVar(hn, env, stbl);
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    const tag = xarErlAdtTag(vmem, kw);
    if ((avals === null)) {
      return [("{" + tag + "}"), u1];
    } else {
      return [("{" + tag + ", " + stringJoin(avals, ", ") + "}"), u1];
    }
  } else {
    const target = xarErlResolveCallTarget(hn, env, stbl);
    const [avals, u1] = xarErlExprList(args, env, stbl, null);
    return [xarErlFmtDelim((target + "("), ")", avals, lvl, 100n), u1];
  }
}

/** Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions. */
function xarErlRenderAsserts(exprs, kind, env, stbl, acc) {
  if ((exprs === null)) {
    return [reverse(acc), xarErlEnvUsed(env)];
  } else {
    const [cs, u1] = xarErlCond(head(exprs), env, stbl);
    return xarErlRenderAsserts(tail(exprs), kind, xarErlEnvWithUsed(env, u1), stbl, cons(("    al_assert(" + cs + ", \"" + kind + "\")"), acc));
  }
}

/** Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies. */
function xarErlRenderDecreases(decs, env, stbl, acc) {
  if ((decs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const [es, _u] = xarErlExpr(head(decs), env, stbl, null, 0n);
    return xarErlRenderDecreases(tail(decs), env, stbl, cons(("    % decreases: " + xarSanitizeComment(es, null) + "\n"), acc));
  }
}

/** Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`. */
function xarErlFmtSpecParams(ptypes, acc) {
  if ((ptypes === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarErlFmtSpecParams(tail(ptypes), cons(((head(ptypes) === null) ? "any()" : head(ptypes)), acc));
  }
}

/** Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed. */
function xarErlHasAnyTypeP(ptypes) {
  if ((ptypes === null)) {
    return null;
  } else if ((!(head(ptypes) === null))) {
    return true;
  } else {
    return xarErlHasAnyTypeP(tail(ptypes));
  }
}

/** Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks. */
function xarErlRenderDefun(form, isLocal, isMacro, env0, stbl, doc, annotate) {
  const [_fnSym, rawFn, tparams] = xarSplitFnHdr(head(tail(form)));
  const params = head(tail(tail(form)));
  const rest = tail(tail(tail(form)));
  const kw = xarErlEnvKw(env0);
  const cm = xarErlEnvCurmod(env0);
  const fnName = xarErlFlatFnName(rawFn, cm, kw, stbl);
  const modCtx = xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0)));
  const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
  const stblTp = xarStblWithTpset(stbl, tpset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const [hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body] = xarSplitDefunPartsEx(rest);
  const [retTyExpr, hasRpred, rpred] = (
  al_truthy(hasRet)
    ? xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx)
    : [null, null, null]
);
  const fnEnv0 = xarErlEnvMake(new Map(), new Map(), kw, cm, xarErlEnvAliases(env0), xarErlEnvUnqual(env0), xarErlEnvFuns(env0), xarErlEnvVars(env0));
  const [pnames, ptypes, paramReqs, uniqPs, env1] = xarErlBindParamsEx(params, fnEnv0, stblTp, null, null, null, null);
  const reqs = xarAppendFast(paramReqs, reqs0);
  const ens = (al_truthy(hasRpred) ? cons(rpred, ens0) : ens0);
  const retTy = (al_truthy(hasRet) ? xarErlRenderType(retTyExpr, env1, stblTp, tpset) : null);
  const uniqAll = (
    (al_truthy(hasRet) && al_truthy(xarTyIsUniqueP(retTyExpr)))
      ? xarAppendFast(uniqPs, [("-> " + String(retTyExpr))])
      : uniqPs
  );
  const specCmt = (
    (al_truthy(hasRet) || al_truthy(xarErlHasAnyTypeP(ptypes)))
      ? ("% -spec " + fnName + "(" + xarErlFmtSpecParams(ptypes, null) + ") -> " + (al_truthy(hasRet) ? retTy : "any()") + ".\n")
      : ""
  );
  const locCmt = (al_truthy(isMacro) ? "% @macro\n" : (al_truthy(isLocal) ? "% local\n" : ""));
  const capCmt = (
    al_truthy(hasCap)
      ? ("% !caps: " + xarSanitizeComment(xarFmtCapSpec(capSpec), null) + "\n")
      : ""
  );
  const uniqCmt = (
    (uniqAll === null)
      ? ""
      : ("% !unique: " + xarSanitizeComment(stringJoin(uniqAll, ", "), null) + "\n")
  );
  const decS = xarErlRenderDecreases(decs, env1, stblTp, null);
  const [reqLines, u1] = xarErlRenderAsserts(reqs, "requires", env1, stblTp, null);
  const env2 = xarErlEnvWithUsed(env1, u1);
  const reqPfx = ((reqLines === null) ? "" : (stringJoin(reqLines, ",\n") + ",\n"));
  if ((ens === null)) {
    const [bstr, _u2] = xarErlRenderBody(body, env2, stblTp, true, 1n);
    return (ann + doc + locCmt + capCmt + uniqCmt + specCmt + fnName + "(" + stringJoin(pnames, ", ") + ") ->\n" + decS + reqPfx + "    " + bstr + ".\n\n");
  } else {
    const [rvar, env3] = xarErlFreshTmp("Result", env2);
    const [bstr, u2] = xarErlRenderBody(body, env3, stblTp, null, 1n);
    const ensEnv = xarErlEnvMake(mapPut(xarErlEnvRmap(env3), "result", rvar), u2, kw, cm, xarErlEnvAliases(env3), xarErlEnvUnqual(env3), xarErlEnvFuns(env3), xarErlEnvVars(env3));
    const [ensLines, _u3] = xarErlRenderAsserts(ens, "ensures", ensEnv, stblTp, null);
    return (ann + doc + locCmt + capCmt + uniqCmt + specCmt + fnName + "(" + stringJoin(pnames, ", ") + ") ->\n" + decS + reqPfx + "    " + rvar + " = " + bstr + ",\n" + stringJoin(ensLines, ",\n") + ",\n" + "    " + rvar + ".\n\n");
  }
}

/** Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers */
function xarErlStructFieldAtoms(fields, kw, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [fsym, _ht, _ty] = xarSplitTypedItem(head(fields));
    return xarErlStructFieldAtoms(tail(fields), kw, cons(xarErlAtomIdent(String(fsym), kw), acc));
  }
}

/** Build Erlang constructor variable names and `field = Var` record initializer pairs from a struct's field atoms. */
function xarErlStructCtorArgs(fatoms, accV, accP) {
  if ((fatoms === null)) {
    return [reverse(accV), reverse(accP)];
  } else {
    const fa = head(fatoms);
    const vn = xarErlVarBase(fa);
    return xarErlStructCtorArgs(tail(fatoms), cons(vn, accV), cons((fa + " = " + vn), accP));
  }
}

/** Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an Erlang `-record`. */
function xarErlStructFieldHelpers(rname, sraw, curmod, fatoms, kw, stbl, funs, acc) {
  if ((fatoms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const fa = head(fatoms);
    const gfn = xarErlFlatFnName((sraw + "-" + fa), curmod, kw, stbl);
    const wfn = xarErlFlatFnName((sraw + "-with-" + fa), curmod, kw, stbl);
    const gline = (
      funs.has(("__def_" + gfn + "/1"))
        ? ""
        : (gfn + "(#" + rname + "{" + fa + " = Val}) -> Val.\n")
    );
    const wline = (
      funs.has(("__def_" + wfn + "/2"))
        ? ""
        : (wfn + "(Rec, Val) -> Rec#" + rname + "{" + fa + " = Val}.\n")
    );
    return xarErlStructFieldHelpers(rname, sraw, curmod, tail(fatoms), kw, stbl, funs, cons((gline + wline), acc));
  }
}

/** Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding `make_*`, `*_p`, getter, and updater helpers. */
function xarErlRenderStruct(form, env, stbl, doc, annotate) {
  const [_ssym, snameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const rname = xarErlFlatFnName(snameRaw, cm, kw, stbl);
  const modCtx = xarEnvToModCtx(xarEnvWithMod(xarEnvEmpty("py"), cm, xarErlEnvAliases(env), xarErlEnvUnqual(env)));
  const fields = xarStructFieldsCtx(form, stbl, xarTparamStrsToSet(tparams, new Map()), modCtx);
  const fatoms = xarErlStructFieldAtoms(fields, kw, null);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const recDecl = (ann + doc + "-record(" + rname + ", {" + stringJoin(fatoms, ", ") + "}).\n\n");
  const funs = xarErlEnvFuns(env);
  const nfields = xarProperListLen(fatoms);
  const mkFn = xarErlFlatFnName(("make-" + snameRaw), cm, kw, stbl);
  const pFn = xarErlFlatFnName((snameRaw + "-p"), cm, kw, stbl);
  const [vargs, fpairs] = xarErlStructCtorArgs(fatoms, null, null);
  const mkLine = (
    funs.has(("__def_" + mkFn + "/" + String(nfields)))
      ? ""
      : (mkFn + "(" + stringJoin(vargs, ", ") + ") -> #" + rname + "{" + stringJoin(fpairs, ", ") + "}.\n")
  );
  const pLine = (funs.has(("__def_" + pFn + "/1")) ? "" : (pFn + "(X) -> is_record(X, " + rname + ").\n"));
  const flines = xarErlStructFieldHelpers(rname, snameRaw, cm, fatoms, kw, stbl, funs, null);
  const hblock = (mkLine + pLine + flines);
  return [recDecl, ((al_len(hblock) === 0n) ? "" : (hblock + "\n"))];
}

/** Data ADT -> tagged tuple -type comment/spec */
function xarErlDataVarType(v, env, stbl, tpset) {
  const kw = xarErlEnvKw(env);
  if (symbolp(v)) {
    return ("{" + xarErlAdtTag(String(v), kw) + "}");
  } else {
    const vraw = String(head(v));
    const tag = xarErlAdtTag(vraw, kw);
    const ftys = xarErlDataFieldTypes(tail(v), env, stbl, tpset, null);
    if ((ftys === null)) {
      return ("{" + tag + "}");
    } else {
      return ("{" + tag + ", " + stringJoin(ftys, ", ") + "}");
    }
  }
}

/** Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`. */
function xarErlDataFieldTypes(fields, env, stbl, tpset, acc) {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    const [_fsym, hasTy, ty] = xarSplitTypedItem(head(fields));
    return xarErlDataFieldTypes(tail(fields), env, stbl, tpset, cons((al_truthy(hasTy) ? xarErlRenderType(ty, env, stbl, tpset) : "any()"), acc));
  }
}

/** Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions. */
function xarErlDataVariantsTypes(vs, env, stbl, tpset, acc) {
  if ((vs === null)) {
    return reverse(acc);
  } else {
    return xarErlDataVariantsTypes(tail(vs), env, stbl, tpset, cons(xarErlDataVarType(head(vs), env, stbl, tpset), acc));
  }
}

/** Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments. */
function xarErlTparamsVars(tps, acc) {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    return xarErlTparamsVars(tail(tps), cons(xarErlTvarName(head(tps)), acc));
  }
}

/** Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment. */
function xarErlRenderData(form, env, stbl, doc, annotate) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tatom = xarErlFlatFnName(tnameRaw, cm, kw, stbl);
  const tpset = xarTparamStrsToSet(tparams, new Map());
  const tvars = xarErlTparamsVars(tparams, null);
  const vstrs = xarErlDataVariantsTypes(tail(tail(form)), env, stbl, tpset, null);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const rhs = ((vstrs === null) ? "none()" : stringJoin(vstrs, " | "));
  return (ann + doc + "%% -type " + tatom + "(" + stringJoin(tvars, ", ") + ") :: " + rhs + ".\n\n");
}

/** Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types. */
function xarErlPrimTypeP(nm) {
  return (
    al_equal(nm, "i64") ||
    (
      al_equal(nm, "int") ||
      (
        al_equal(nm, "fixnum") ||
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
                      al_equal(nm, "slice") ||
                      (
                        al_equal(nm, "sym") ||
                        (
                          al_equal(nm, "symbol") ||
                          (
                            al_equal(nm, "pid") ||
                            (
                              al_equal(nm, "any") ||
                              (
                                al_equal(nm, "val") ||
                                (
                                  al_equal(nm, "t") ||
                                  (
                                    al_equal(nm, "f64-vec") ||
                                    (
                                      al_equal(nm, "f32-vec") ||
                                      (
                                        al_equal(nm, "i64-vec") ||
                                        (
                                          al_equal(nm, "i32-vec") ||
                                          (
                                            al_equal(nm, "u8-vec") ||
                                            (
                                              al_equal(nm, "list") ||
                                              (
                                                al_equal(nm, "vec") ||
                                                (
                                                  al_equal(nm, "vector") ||
                                                  (al_equal(nm, "pvec") || (al_equal(nm, "map") || al_equal(nm, "pair")))
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes. */
function xarErlBuiltinTypeSet() {
  return xarListToSet([
    "integer/0",
    "string/0",
    "list/0",
    "list/1",
    "map/0",
    "boolean/0",
    "term/0",
    "number/0",
    "node/0",
    "timeout/0",
    "byte/0",
    "char/0",
    "any/0",
    "none/0",
    "tuple/0",
    "atom/0",
    "float/0",
    "binary/0",
    "bitstring/0",
    "pid/0",
    "port/0",
    "reference/0",
    "function/0",
    "fun/0",
    "iolist/0",
    "iodata/0",
    "module/0",
    "mfa/0",
    "arity/0",
    "identifier/0",
    "no_return/0",
    "pos_integer/0",
    "neg_integer/0",
    "non_neg_integer/0",
    "nonempty_list/0",
    "nonempty_list/1",
    "maybe_improper_list/0",
    "maybe_improper_list/2",
    "nonempty_improper_list/2",
    "nonempty_maybe_improper_list/0",
    "nonempty_maybe_improper_list/2",
    "nonempty_string/0",
    "nonempty_binary/0",
    "nonempty_bitstring/0",
    "nil/0",
    "dynamic/0"
  ]);
}

/** Check whether a list of type parameter names contains duplicate Erlang variable spellings. */
function xarErlTparamsDupP(tps, seen) {
  if ((tps === null)) {
    return null;
  } else {
    const v = xarErlTvarName(head(tps));
    if (seen.has(v)) {
      return true;
    } else {
      return xarErlTparamsDupP(tail(tps), mapPut(seen, v, true));
    }
  }
}

/** Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions. */
function xarErlTvarUsedListP(tp, xs) {
  if ((xs === null)) {
    return null;
  } else if (pairp(xs)) {
    if (al_truthy(xarErlTvarUsedP(tp, head(xs)))) {
      return true;
    } else {
      return xarErlTvarUsedListP(tp, tail(xs));
    }
  } else {
    return null;
  }
}

/** Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed. */
function xarErlTvarUsedP(tp, ty) {
  if (symbolp(ty)) {
    const [_isb, nm] = xarStripBang(stringDowncase(String(ty)));
    return al_equal(nm, tp);
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [_isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      return (pairp(args) ? xarErlTvarUsedP(tp, head(args)) : null);
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return al_or(
        (pairp(args) ? xarErlTvarUsedP(tp, head(args)) : null),
        () => (pairp(args) ? (pairp(tail(args)) ? xarErlTvarUsedP(tp, head(tail(args))) : null) : null)
      );
    } else if (al_equal(hn, "values")) {
      return (al_truthy(xarProperListP(args)) ? xarErlTvarUsedListP(tp, args) : null);
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return al_or(
        (
          pairp(args)
            ? (al_truthy(xarProperListP(head(args))) ? xarErlTvarUsedListP(tp, head(args)) : null)
            : null
        ),
        () => (pairp(args) ? (pairp(tail(args)) ? xarErlTvarUsedP(tp, head(tail(args))) : null) : null)
      );
    } else if (al_equal(hn, "struct")) {
      return (pairp(args) ? ((tail(args) === null) ? xarErlTvarUsedP(tp, head(args)) : null) : null);
    } else {
      return (al_truthy(xarProperListP(args)) ? xarErlTvarUsedListP(tp, args) : null);
    }
  } else {
    return null;
  }
}

/** Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them. */
function xarErlAliasTparamsVars(tps, ty, acc) {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const tp = head(tps);
    const v0 = xarErlTvarName(tp);
    const v = (
      (al_truthy(xarErlTvarUsedP(tp, ty)) || ((al_len(v0) > 0n) && (al_at(v0, 0n) === 95n)))
        ? v0
        : ("_" + v0)
    );
    return xarErlAliasTparamsVars(tail(tps), ty, cons(v, acc));
  }
}

/** Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute. */
function xarErlTypeSafeListP(xs, env, stbl, tpset, safeSet) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (al_truthy(xarErlTypeSafeP(head(xs), env, stbl, tpset, safeSet))) {
      return xarErlTypeSafeListP(tail(xs), env, stbl, tpset, safeSet);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases. */
function xarErlTypeSafeP(ty, env, stbl, tpset, safeSet) {
  if (symbolp(ty)) {
    const [isb, nm] = xarStripBang(stringDowncase(String(ty)));
    const rawSym = (al_truthy(isb) ? al_sub(String(ty), 1n, al_len(String(ty))) : String(ty));
    if (((!(tpset === null)) && tpset.has(nm))) {
      return true;
    } else if (al_truthy(xarErlPrimTypeP(nm))) {
      return true;
    } else {
      const [tatom, isRem] = xarErlResolveTypeAtom(rawSym, env, stbl);
      return (al_bool((!al_truthy(isRem))) && al_bool(safeSet.has((tatom + "/0"))));
    }
  } else if ((pairp(ty) && symbolp(head(ty)))) {
    const [isb, hn] = xarStripBang(stringDowncase(String(head(ty))));
    const args = tail(ty);
    const rawHd = (al_truthy(isb) ? al_sub(String(head(ty)), 1n, al_len(String(head(ty)))) : String(head(ty)));
    if ((al_equal(hn, "list") || al_equal(hn, "vec") || al_equal(hn, "pvec"))) {
      if (pairp(args)) {
        return xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet);
      } else {
        return true;
      }
    } else if (al_truthy(xarStrEq2(hn, "map", "pair"))) {
      return (
        al_truthy((pairp(args) ? xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet) : true))
          ? (
            (pairp(args) && pairp(tail(args)))
              ? xarErlTypeSafeP(head(tail(args)), env, stbl, tpset, safeSet)
              : true
          )
          : null
      );
    } else if (al_equal(hn, "values")) {
      return (al_truthy(xarProperListP(args)) ? xarErlTypeSafeListP(args, env, stbl, tpset, safeSet) : null);
    } else if (al_truthy(xarStrEq2(hn, "fn", "function"))) {
      return (
        al_truthy((
          (pairp(args) && al_truthy(xarProperListP(head(args))))
            ? xarErlTypeSafeListP(head(args), env, stbl, tpset, safeSet)
            : true
        ))
          ? (
            (pairp(args) && pairp(tail(args)))
              ? xarErlTypeSafeP(head(tail(args)), env, stbl, tpset, safeSet)
              : true
          )
          : null
      );
    } else if (al_equal(hn, "struct")) {
      if ((pairp(args) && (tail(args) === null))) {
        return xarErlTypeSafeP(head(args), env, stbl, tpset, safeSet);
      } else {
        return true;
      }
    } else {
      const [tatom, isRem] = xarErlResolveTypeAtom(rawHd, env, stbl);
      const n = xarProperListLen(args);
      return (
        (!al_truthy(isRem))
          ? (
            (n >= 0n)
              ? (
                safeSet.has((tatom + "/" + String(n)))
                  ? xarErlTypeSafeListP(args, env, stbl, tpset, safeSet)
                  : null
              )
              : null
          )
          : null
      );
    }
  } else {
    return true;
  }
}

/** Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys. */
function xarErlCollectTypeAliasesLoop(forms, env, stbl, posPfx, idx, builtins, seen, acc) {
  if ((forms === null)) {
    return [reverse(acc), seen];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const nidx = al_wrap((idx + 1n));
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
    } else {
      const hn = String(head(f));
      const flen = xarProperListLen(f);
      if (al_equal(hn, "import")) {
        return xarErlCollectTypeAliasesLoop(rem, xarErlEnvApplyImport(env, f, stbl), stbl, posPfx, nidx, builtins, seen, acc);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mlow = stringDowncase(String(head(tail(f))));
        const cpfx = (al_equal(posPfx, "t:") ? ("m:" + String(idx) + ":") : (posPfx + String(idx) + ":"));
        const menv = xarErlEnvWithMod(env, mlow, new Map(), new Map());
        const [subEntries, seen1] = xarErlCollectTypeAliasesLoop(tail(tail(f)), menv, stbl, cpfx, 0n, builtins, seen, null);
        return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen1, xarRevAppend(subEntries, acc));
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [_tsym, traw, tparams] = xarSplitTypeHdr(head(tail(f)));
        const kw = xarErlEnvKw(env);
        const cm = xarErlEnvCurmod(env);
        const tatom = xarErlFlatFnName(traw, cm, kw, stbl);
        const arity = xarProperListLen(tparams);
        const taKey = (tatom + "/" + String(arity));
        const posKey = (posPfx + String(idx));
        const dupTp = xarErlTparamsDupP(tparams, new Map());
        if ((al_truthy(dupTp) || seen.has(taKey) || builtins.has(taKey))) {
          return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
        } else {
          return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, mapPut(seen, taKey, true), cons([taKey, posKey, tparams, head(tail(tail(f))), env], acc));
        }
      } else {
        return xarErlCollectTypeAliasesLoop(rem, env, stbl, posPfx, nidx, builtins, seen, acc);
      }
    }
  }
}

/** Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`. */
function xarErlFilterSafeOnce(entries, stbl, safeSet, nextSet, dropped) {
  if ((entries === null)) {
    return [nextSet, dropped];
  } else {
    const e = head(entries);
    const taKey = al_at(e, 0n);
    const tparams = al_at(e, 2n);
    const target = al_at(e, 3n);
    const eenv = al_at(e, 4n);
    if ((!safeSet.has(taKey))) {
      return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, nextSet, dropped);
    } else {
      const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
      if (al_truthy(xarErlTypeSafeP(target, eenv, stbl, tpset, safeSet))) {
        return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, mapPut(nextSet, taKey, true), dropped);
      } else {
        return xarErlFilterSafeOnce(tail(entries), stbl, safeSet, nextSet, true);
      }
    }
  }
}

/** Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases. */
function xarErlComputeSafeTypes(entries, stbl, safeSet) {
  const [nextSet, dropped] = xarErlFilterSafeOnce(entries, stbl, safeSet, new Map(), null);
  if (al_truthy(dropped)) {
    return xarErlComputeSafeTypes(entries, stbl, nextSet);
  } else {
    return nextSet;
  }
}

/** Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases. */
function xarErlFinalizeSafeTypes(entries, safeSet, safePos, expAcc) {
  if ((entries === null)) {
    return [safePos, reverse(expAcc)];
  } else {
    const e = head(entries);
    const taKey = al_at(e, 0n);
    const posKey = al_at(e, 1n);
    if (safeSet.has(taKey)) {
      return xarErlFinalizeSafeTypes(tail(entries), safeSet, mapPut(safePos, posKey, true), cons(taKey, expAcc));
    } else {
      return xarErlFinalizeSafeTypes(tail(entries), safeSet, safePos, expAcc);
    }
  }
}

/** Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise. */
function xarErlRenderTypeAlias(form, env, stbl, doc, annotate, posKey) {
  const [_tsym, tnameRaw, tparams] = xarSplitTypeHdr(head(tail(form)));
  const targetTy = head(tail(tail(form)));
  const kw = xarErlEnvKw(env);
  const cm = xarErlEnvCurmod(env);
  const tatom = xarErlFlatFnName(tnameRaw, cm, kw, stbl);
  const tpset = ((tparams === null) ? null : xarTparamStrsToSet(tparams, new Map()));
  const stblTp = xarStblWithTpset(stbl, tpset);
  const tvars = xarErlAliasTparamsVars(tparams, targetTy, null);
  const rhs = xarErlRenderType(targetTy, env, stblTp, tpset);
  const ann = (al_truthy(annotate) ? xarErlAnnotateLine(form) : "");
  const spos = ((stbl === null) ? null : stbl.get("__erl_safe_pos"));
  const pfx = (((!(spos === null)) && spos.has(posKey)) ? "-type " : "%% -type ");
  return (ann + doc + pfx + tatom + "(" + stringJoin(tvars, ", ") + ") :: " + rhs + ".\n\n");
}

/** Apply (import ...) to Erlang env */
function xarErlEnvApplyImport(env, f, stbl) {
  if ((!(pairp(tail(f)) && symbolp(head(tail(f)))))) {
    return env;
  } else {
    const tm = stringDowncase(String(head(tail(f))));
    const [hasAl, alias, hasOn, onlys] = xarParseImportOpts(tail(tail(f)), null, null, null, null);
    const apfx = (al_truthy(hasAl) ? stringDowncase(String(alias)) : tm);
    const al1 = mapPut(xarErlEnvAliases(env), apfx, tm);
    const uq0 = xarErlEnvUnqual(env);
    const uq1 = ((al_truthy(hasOn) && al_truthy(xarProperListP(onlys))) ? xarEnvAddOnly(uq0, tm, onlys) : (al_truthy(hasAl) ? uq0 : (() => {
      const expAll = ((stbl === null) ? null : stbl.get(("__mod_exp_all_" + tm)));
      const exps = ((stbl === null) ? null : stbl.get(("__mod_exps_" + tm)));
      if (((!al_truthy(expAll)) && (!(exps === null)))) {
        return xarEnvAddKeys(uq0, tm, mapKeys(exps));
      } else {
        const defs = ((stbl === null) ? null : stbl.get(("__mod_defs_" + tm)));
        if ((defs === null)) {
          return uq0;
        } else {
          return xarEnvAddKeys(uq0, tm, mapKeys(defs));
        }
      }
    })()));
    return xarErlEnvWithMod(env, xarErlEnvCurmod(env), al1, uq1);
  }
}

/** Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys. */
function xarErlRenderFormsLoop(forms, env, stbl, docs, docPfx, posPfx, idx, annotate, recAcc, typeAcc, fnAcc, topAcc) {
  if ((forms === null)) {
    return [recAcc, typeAcc, fnAcc, topAcc];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const nidx = al_wrap((idx + 1n));
    if ((!(pairp(f) && symbolp(head(f))))) {
      return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, cons(f, topAcc));
    } else {
      const hn = String(head(f));
      const flen = xarProperListLen(f);
      const doc = xarRenderDocblockFor(f, docs, docPfx, idx, "erl");
      if (((flen >= 3n) &&
        (((al_equal(hn, "def") ||
              al_equal(hn, "defun") ||
              al_equal(hn, "def-") ||
              al_equal(hn, "defun-local")) &&
            al_truthy(xarFnHdrP(head(tail(f))))) ||
          (al_equal(hn, "defmacro") && symbolp(head(tail(f))))))) {
        const code = xarErlRenderDefun(f, xarStrEq2(hn, "def-", "defun-local"), al_equal(hn, "defmacro"), env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if ((al_truthy(xarStrEq2(hn, "struct", "defstruct")) &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const [rdecl, hcode] = xarErlRenderStruct(f, env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, cons(rdecl, recAcc), typeAcc, ((al_len(hcode) === 0n) ? fnAcc : cons(hcode, fnAcc)), topAcc);
      } else if ((al_equal(hn, "data") &&
        (flen >= 2n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const tdecl = xarErlRenderData(f, env, stbl, doc, annotate);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, cons(tdecl, typeAcc), fnAcc, topAcc);
      } else if ((al_equal(hn, "type") &&
        (flen >= 3n) &&
        (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f)))))))) {
        const tdecl = xarErlRenderTypeAlias(f, env, stbl, doc, annotate, (posPfx + String(idx)));
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, cons(tdecl, typeAcc), fnAcc, topAcc);
      } else if ((al_equal(hn, "defvar") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const raw = String(head(tail(f)));
        const kw = xarErlEnvKw(env);
        const cm = xarErlEnvCurmod(env);
        const vfn = xarErlFlatFnName(raw, cm, kw, stbl);
        const init = ((flen >= 3n) ? head(tail(tail(f))) : null);
        const ann = (al_truthy(annotate) ? xarErlAnnotateLine(f) : "");
        const [istr, _u] = xarErlExpr(init, env, stbl, true, 1n);
        const code = (ann + vfn + "() ->\n    " + istr + ".\n\n");
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, cons(code, fnAcc), topAcc);
      } else if (al_equal(hn, "export")) {
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc);
      } else if (al_equal(hn, "import")) {
        const env2 = xarErlEnvApplyImport(env, f, stbl);
        return xarErlRenderFormsLoop(rem, env2, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, topAcc);
      } else if ((al_equal(hn, "module") && (flen >= 2n) && symbolp(head(tail(f))))) {
        const mraw = String(head(tail(f)));
        const mlow = stringDowncase(mraw);
        const cpfx = (al_equal(docPfx, "t:") ? ("m:" + String(idx) + ":") : "");
        const pcpfx = (al_equal(posPfx, "t:") ? ("m:" + String(idx) + ":") : (posPfx + String(idx) + ":"));
        const mhdr = (doc + "% module " + xarSanitizeComment(mraw, null) + "\n\n");
        const menv = xarErlEnvWithMod(env, mlow, new Map(), new Map());
        const [r1, t1, f1, top1] = xarErlRenderFormsLoop(tail(tail(f)), menv, stbl, docs, cpfx, pcpfx, 0n, annotate, recAcc, typeAcc, cons(mhdr, fnAcc), topAcc);
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, r1, t1, f1, top1);
      } else {
        return xarErlRenderFormsLoop(rem, env, stbl, docs, docPfx, posPfx, nidx, annotate, recAcc, typeAcc, fnAcc, cons(f, topAcc));
      }
    }
  }
}

/** Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`). */
function xarErlHelpersUsed(body) {
  const u0 = xarListToSet(xarHelpersUsedLoop(xarErlHelperNames(), body, null));
  const u1 = (u0.has("al_assert") ? mapPut(u0, "al_truthy", true) : u0);
  const u2 = (u1.has("al_f64") ? mapPut(u1, "al_int", true) : u1);
  return u2;
}

/** Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module. */
function xarErlRenderHelpers(body) {
  const used = xarErlHelpersUsed(body);
  if ((mapKeys(used) === null)) {
    return "";
  } else {
    return ("%% Alien semantics helpers\n\n" + (
      used.has("al_truthy")
        ? ("al_truthy(nil) -> false;\n" + "al_truthy(false) -> false;\n" + "al_truthy(_) -> true.\n\n")
        : ""
    ) + (
      used.has("al_assert")
        ? ("al_assert(Cond, Kind) ->\n" + "    case al_truthy(Cond) of\n" + "        true -> ok;\n" + "        false -> erlang:error({contract_failed, Kind})\n" + "    end.\n\n")
        : ""
    ) + (
      used.has("al_div")
        ? ("al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" + "    Q = A div B,\n" + "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n" + "        true -> Q - 1;\n" + "        false -> Q\n" + "    end;\n" + "al_div(A, B) when is_float(A), is_float(B) ->\n" + "    A / B.\n\n")
        : ""
    ) + (
      used.has("al_mod")
        ? ("al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n" + "    M = A rem B,\n" + "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n" + "        true -> M + B;\n" + "        false -> M\n" + "    end.\n\n")
        : ""
    ) + (
      used.has("al_wrap")
        ? ("al_wrap(X) when is_integer(X) ->\n" + "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n")
        : ""
    ) + (used.has("al_equal") ? "al_equal(A, B) -> A =:= B.\n\n" : "") + (used.has("al_eq") ? "al_eq(A, B) -> A =:= B.\n\n" : "") + (used.has("al_vec") ? "al_vec(Xs) -> {al_vec, Xs}.\n\n" : "") + (
      used.has("al_at")
        ? ("al_at(nil, _) -> nil;\n" + "al_at({al_vec, L}, I) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    lists:nth(K + 1, L);\n" + "al_at(L, I) when is_list(L) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    lists:nth(K + 1, L).\n\n")
        : ""
    ) + (
      used.has("al_map_get_or")
        ? ("al_map_get_or(M, K, D) when is_map(M) ->\n" + "    case maps:find(K, M) of\n" + "        {ok, V} -> V;\n" + "        error -> D\n" + "    end;\n" + "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n")
        : ""
    ) + (
      used.has("al_vec_get_or")
        ? ("al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    case K >= 0 andalso K < Len of\n" + "        true -> lists:nth(K + 1, L);\n" + "        false -> D\n" + "    end;\n" + "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n")
        : ""
    ) + (
      used.has("al_list_head_or")
        ? ("al_list_head_or(nil, D) -> D;\n" + "al_list_head_or([], D) -> D;\n" + "al_list_head_or([H | _], _) -> H;\n" + "al_list_head_or(_, _) -> erlang:error(badarg).\n\n")
        : ""
    ) + (
      used.has("al_try_parse_lisp")
        ? ("al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n" + "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n")
        : ""
    ) + (
      used.has("al_put")
        ? ("al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n" + "al_put({al_vec, L}, I, V) ->\n" + "    Len = length(L),\n" + "    K = case I < 0 of true -> Len + I; false -> I end,\n" + "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n" + "    {al_vec, Prefix ++ [V | Suffix]}.\n\n")
        : ""
    ) + (
      used.has("al_len")
        ? ("al_len(nil) -> 0;\n" + "al_len({al_vec, L}) -> length(L);\n" + "al_len(M) when is_map(M) -> map_size(M);\n" + "al_len(L) when is_list(L) -> length(L);\n" + "al_len(B) when is_binary(B) -> byte_size(B).\n\n")
        : ""
    ) + (
      used.has("al_sub")
        ? ("al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n" + "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n")
        : ""
    ) + (
      used.has("al_nth")
        ? ("al_nth(I, L) when is_list(L), I >= 0 ->\n" + "    case I < length(L) of\n" + "        true -> lists:nth(I + 1, L);\n" + "        false -> nil\n" + "    end;\n" + "al_nth(_, _) -> nil.\n\n")
        : ""
    ) + (used.has("al_car") ? ("al_car([H | _]) -> H;\n" + "al_car(_) -> nil.\n\n") : "") + (used.has("al_cdr") ? ("al_cdr([_ | T]) -> T;\n" + "al_cdr(_) -> nil.\n\n") : "") + (
      used.has("al_str")
        ? ("al_str(X) when is_integer(X) -> integer_to_list(X);\n" + "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n" + "al_str(X) when is_atom(X) -> atom_to_list(X);\n" + "al_str(X) when is_list(X) -> X;\n" + "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n")
        : ""
    ) + (
      used.has("al_int")
        ? ("al_int(X) when is_integer(X) -> X;\n" + "al_int(X) when is_float(X) -> trunc(X);\n" + "al_int(S) when is_list(S) ->\n" + "    case string:to_integer(string:trim(S, leading)) of\n" + "        {N, _} when is_integer(N) -> N;\n" + "        _ -> 0\n" + "    end.\n\n")
        : ""
    ) + (
      used.has("al_f64")
        ? ("al_f64(X) when is_float(X) -> X;\n" + "al_f64(X) when is_integer(X) -> float(X);\n" + "al_f64(S) when is_list(S) ->\n" + "    case string:to_float(S) of\n" + "        {F, _} when is_float(F) -> F;\n" + "        _ -> float(al_int(S))\n" + "    end.\n\n")
        : ""
    ) + (
      used.has("al_sym")
        ? ("al_sym(S) when is_list(S) -> list_to_atom(S);\n" + "al_sym(A) when is_atom(A) -> A.\n\n")
        : ""
    ) + (
      used.has("al_vec_sum")
        ? ("al_vec_sum({al_vec, L}) -> lists:sum(L);\n" + "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n")
        : ""
    ) + (
      used.has("al_apply")
        ? "al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n"
        : ""
    ) + (
      used.has("al_future")
        ? ("al_future(Thunk) ->\n" + "    Ref = make_ref(),\n" + "    Parent = self(),\n" + "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n" + "    {al_future, Ref}.\n\n")
        : ""
    ) + (
      used.has("al_force")
        ? ("al_force({al_future, Ref}) ->\n" + "    receive {Ref, Val} -> Val end.\n\n")
        : ""
    ) + (
      used.has("al_try")
        ? ("al_try(Thunk) ->\n" + "    try {al_vec, [ok, Thunk()]}\n" + "    catch _:Reason -> {al_vec, [err, Reason]}\n" + "    end.\n\n")
        : ""
    ) + (
      used.has("al_while")
        ? ("al_while(Cond, Body) ->\n" + "    case Cond() of\n" + "        true -> Body(), al_while(Cond, Body);\n" + "        false -> nil\n" + "    end.\n\n")
        : ""
    ) + (used.has("al_pairp") ? ("al_pairp([_ | _]) -> true;\n" + "al_pairp(_) -> false.\n\n") : "") + (
      used.has("al_null")
        ? ("al_null(nil) -> true;\n" + "al_null([]) -> true;\n" + "al_null(_) -> false.\n\n")
        : ""
    ) + (used.has("al_vecp") ? ("al_vecp({al_vec, _}) -> true;\n" + "al_vecp(_) -> false.\n\n") : "") + (
      used.has("al_futurep")
        ? ("al_futurep({al_future, _}) -> true;\n" + "al_futurep(_) -> false.\n\n")
        : ""
    ));
  }
}

/** Full Erlang rendering pipeline combining prescan, injective mangling, single-module naming, records, functions, `al_toplevel/0`, and selective helpers. */
function xarRenderErlProgramDocs(forms, annotate, cases, docs) {
  const r = (() => {
    const stats = xarPrescanWithCases(forms, cases);
    const df = al_at(stats, 0n);
    const st = al_at(stats, 1n);
    const ef = al_at(stats, 2n);
    const kw = xarErlBuildMangle(forms);
    const smod = xarErlSingleMod(forms);
    const stbl0 = mapPut(al_at(stats, 7n), "__kw_erl", kw);
    const stbl = ((smod === null) ? stbl0 : mapPut(stbl0, "__erl_single_mod", smod));
    const modName = ((smod === null) ? "alien_mod" : xarErlModAtom(smod, kw));
    const eff = xarFormatEffects(stats);
    const banner = ("% [Alien pure view (erlang) | " + String(df) + " fns, " + String(st) + " structs | " + String(ef) + " effectful]\n" + ((eff === null) ? "" : ("% effects: " + eff + "\n")));
    const [funs, vars, exps] = xarErlCollectFunsLoop(forms, null, kw, stbl, new Map(), new Map(), null, new Map());
    const env0 = xarErlEnvMake(new Map(), new Map(), kw, null, new Map(), new Map(), funs, vars);
    const [taEntries, taSeen] = xarErlCollectTypeAliasesLoop(forms, env0, stbl, "t:", 0n, xarErlBuiltinTypeSet(), new Map(), null);
    const safeKeys = xarErlComputeSafeTypes(taEntries, stbl, taSeen);
    const [safePos, expTypes] = xarErlFinalizeSafeTypes(taEntries, safeKeys, new Map(), null);
    const stbl2 = mapPut(stbl, "__erl_safe_pos", safePos);
    const [recAcc, typeAcc, fnAcc, topAcc] = xarErlRenderFormsLoop(forms, env0, stbl2, docs, "t:", "t:", 0n, annotate, null, null, null, null);
    const topExprs = reverse(topAcc);
    const topFn = (
      (topExprs === null)
        ? ""
        : (() => {
          const [tb, _u] = xarErlRenderBody(topExprs, env0, stbl2, true, 1n);
          return ("al_toplevel() ->\n    " + tb + ".\n\n");
        })()
    );
    const expsAll = ((topExprs === null) ? exps : xarAppendFast(exps, ["al_toplevel/0"]));
    const expTypeLine = ((expTypes === null) ? "" : ("-export_type([" + stringJoin(expTypes, ", ") + "]).\n"));
    const modHdr = ("-module(" + modName + ").\n" + ((expsAll === null) ? "-export([]).\n" : ("-export([" + stringJoin(expsAll, ", ") + "]).\n")) + expTypeLine + "\n");
    const recStr = bytesConcat(reverse(recAcc));
    const typeStr = bytesConcat(reverse(typeAcc));
    const fnStr = (bytesConcat(reverse(fnAcc)) + topFn);
    const helperStr = xarErlRenderHelpers(fnStr);
    const out = (banner + modHdr + recStr + typeStr + fnStr + helperStr);
    return [out, df, st, ef, xarCountLines(out)];
  })();
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Render parsed Alien forms to Erlang without raw-source docblocks. */
function xarRenderErlProgram(forms, annotate, cases) {
  return xarRenderErlProgramDocs(forms, annotate, cases, new Map());
}

/**
 * Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
 * outcome.
 */
/** @caps !io */
function xarStReport(name, ok, detail) {
  print(((al_truthy(ok) ? "[PASS] " : "[FAIL] ") + name + ((al_len(detail) === 0n) ? "" : (" -- " + detail))));
  return ok;
}

/**
 * ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
 * sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
 * exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
 * $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
 */
/** @caps !fs-ro */
function xarExecFileP(p) {
  const st = sysStat(p);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/**
 * Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
 * (if group-writable) is owned by root or current user's group.
 */
/** @caps !exec */
function xarTrustedSysPathP(p) {
  const shCmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\"";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", p], "");
  return al_bool((head(ex) === 0n));
}

/**
 * Probe a list of standard binary directories for an executable regular file matching the requested
 * tool name.
 */
/** @caps !fs-ro */
function xarWhichLoop(name, dirs) {
  if ((dirs === null)) {
    return "";
  } else {
    const p = (head(dirs) + "/" + name);
    if (al_truthy(xarExecFileP(p))) {
      return p;
    } else {
      return xarWhichLoop(name, tail(dirs));
    }
  }
}

/**
 * Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
 * and non-world-writable checks.
 */
/** @caps !exec */
function xarWhichLocal(name) {
  const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
  if ((head(ex) === 0n)) {
    return head(tail(ex));
  } else {
    return "";
  }
}

/** Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code. */
/** @caps !exec */
function xarPy310OkP(p) {
  const ex = sysExec([p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], "");
  return al_bool((head(ex) === 0n));
}

/** Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback. */
/** @caps (!fs-ro !exec) */
function xarWhichPyLoop(cands, firstAny, checkTrust) {
  if ((cands === null)) {
    return [null, firstAny];
  } else {
    const p = head(cands);
    if (((al_len(p) > 0n) &&
      al_truthy(xarExecFileP(p)) &&
      ((!al_truthy(checkTrust)) ||
        (!(al_truthy(stringEqAt(p, 0n, "/usr/local/")))) ||
        al_truthy(xarTrustedSysPathP(p))))) {
      if (al_truthy(xarPy310OkP(p))) {
        return [true, p];
      } else {
        return xarWhichPyLoop(tail(cands), (al_equal(firstAny, "") ? p : firstAny), checkTrust);
      }
    } else {
      return xarWhichPyLoop(tail(cands), firstAny, checkTrust);
    }
  }
}

/** Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates. */
/** @caps (!fs-ro !exec) */
function xarWhichPy() {
  const [ok0, p0] = xarWhichPyLoop(["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", true);
  if (al_truthy(ok0)) {
    return p0;
  } else {
    const locCands = [
      xarWhichLocal("python3"),
      xarWhichLocal("python3.12"),
      xarWhichLocal("python3.11"),
      xarWhichLocal("python3.10")
    ];
    const [_ok1, p1] = xarWhichPyLoop(locCands, p0, null);
    return p1;
  }
}

/**
 * Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
 * validated `$HOME/.local/bin`.
 */
/** @caps (!fs-ro !exec) */
function xarWhich(name) {
  if (al_equal(name, "python3")) {
    return xarWhichPy();
  } else {
    const p = xarWhichLoop(name, ["/usr/bin", "/bin", "/usr/local/bin"]);
    if (al_equal(p, "")) {
      return xarWhichLocal(name);
    } else {
      return p;
    }
  }
}

/** Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable. */
/** @caps (!fs-ro !exec) */
function xarTrustedCachedToolP(name, p) {
  if (al_equal(p, "")) {
    return true;
  } else if ((al_equal(p, ("/usr/bin/" + name)) || al_equal(p, ("/bin/" + name)))) {
    return xarExecFileP(p);
  } else if (al_equal(p, ("/usr/local/bin/" + name))) {
    return (al_truthy(xarExecFileP(p)) ? xarTrustedSysPathP(p) : null);
  } else if (al_equal(name, "python3")) {
    return (
      al_equal(p, xarWhichLocal("python3")) ||
      (
        al_equal(p, xarWhichLocal("python3.12")) ||
        (al_equal(p, xarWhichLocal("python3.11")) || al_equal(p, xarWhichLocal("python3.10")))
      )
    );
  } else {
    return al_equal(p, xarWhichLocal(name));
  }
}

/** Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it. */
/** @caps !exec */
function xarCacheDirSafeP(td) {
  const shCmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", td], "");
  return al_bool((head(ex) === 0n));
}

/** Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery. */
/** @caps !exec */
function xarWriteToolCache(td, name, p) {
  const shCmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }";
  return sysExec(["/bin/sh", "-c", shCmd, "_", td, name, p], "");
}

/**
 * Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
 * spawning workers). Strictly validates both td ownership/mode and the cached executable against
 * the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
 */
/** @caps (!fs !exec) */
function xarWhichCached(name, refPath) {
  const td = xarTdOf(refPath);
  const cf = (al_equal(td, "") ? "" : (td + "/tool_" + name + ".path"));
  if (((al_len(cf) > 0n) && (!(sysStat(cf) === null)) && al_truthy(xarCacheDirSafeP(td)))) {
    const p = readFile(cf);
    if (al_truthy(xarTrustedCachedToolP(name, p))) {
      return p;
    } else {
      return xarWhich(name);
    }
  } else {
    return xarWhich(name);
  }
}

/**
 * Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
 * logging.
 */
function xarTdOf(path) {
  const pos = stringFind(path, "xa_render_st_", 0n);
  if ((pos < 0n)) {
    return "";
  } else {
    const sl = stringFind(path, "/", pos);
    if ((sl < 0n)) {
      return path;
    } else {
      return al_sub(path, 0n, sl);
    }
  }
}

/** Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`. */
function xarSkipTdOf(path) {
  const pos = stringFind(path, "xa_render_st_", 0n);
  if ((pos < 0n)) {
    return "";
  } else {
    const sl = stringFind(path, "/", pos);
    if ((sl < 0n)) {
      return path;
    } else {
      const nxt = al_wrap((sl + 1n));
      if (al_truthy(stringEqAt(path, nxt, "c_"))) {
        const sl2 = stringFind(path, "/", nxt);
        if ((sl2 < 0n)) {
          return path;
        } else {
          return al_sub(path, 0n, sl2);
        }
      } else {
        return al_sub(path, 0n, sl);
      }
    }
  }
}

/**
 * Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
 * `skips.log`.
 */
/** @caps (!io !fs) */
function xarSkip(tool, label, refPath) {
  const td = xarSkipTdOf(refPath);
  print(("[SKIP] " + label + ": " + tool + " not found"));
  if (al_equal(td, "")) {
    null;
  } else {
    const lp = (td + "/skips.log");
    const old = ((sysStat(lp) === null) ? "" : readFile(lp));
    writeFile(lp, (old + tool + "|" + label + "\n"));
  }
  return null;
}

/** Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`). */
function xarCountNl(s, idx, acc) {
  if ((idx >= al_len(s))) {
    return acc;
  } else {
    return xarCountNl(s, al_wrap((idx + 1n)), ((al_at(s, idx) === 10n) ? al_wrap((acc + 1n)) : acc));
  }
}

/**
 * Read `skips.log` from the self-test temp directory and return the total number of skipped
 * optional-tool checks.
 */
/** @caps !fs */
function xarSkipCount(td) {
  const lp = (td + "/skips.log");
  if ((sysStat(lp) === null)) {
    return 0n;
  } else {
    return xarCountNl(readFile(lp), 0n, 0n);
  }
}

/** "t" / "nil" / "skip" for report details */
function xarOkstr(ok, err) {
  if (al_equal(err, "SKIPPED")) {
    return "skip";
  } else if (al_truthy(ok)) {
    return "t";
  } else {
    return "nil";
  }
}

/** Run dependency preflight for optional `python3`/`node` tools, print availability, and cache resolved paths in `td` for parallel workers. */
/** @caps (!io !fs !exec) */
function xarPreflightTd(td) {
  print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---");
  const py = xarWhich("python3");
  const nd = xarWhich("node");
  const gf = xarWhich("gofmt");
  const el = xarWhich("erlc");
  const rs = xarWhich("rustc");
  xarWriteToolCache(td, "python3", py);
  xarWriteToolCache(td, "node", nd);
  xarWriteToolCache(td, "gofmt", gf);
  xarWriteToolCache(td, "erlc", el);
  xarWriteToolCache(td, "rustc", rs);
  print(("  python3: " + (al_equal(py, "") ? "MISSING" : py)));
  print(("  node: " + (al_equal(nd, "") ? "MISSING" : nd)));
  print(("  gofmt: " + (al_equal(gf, "") ? "MISSING" : gf)));
  print(("  erlc: " + (al_equal(el, "") ? "MISSING" : el)));
  print(("  rustc: " + (al_equal(rs, "") ? "MISSING" : rs)));
  return print("--- end preflight ---");
}

/**
 * Print the startup dependency preflight banner reporting whether optional `python3` and `node` tools
 * were found.
 */
/** @caps (!io !fs-ro !exec) */
function xarPreflight() {
  print("--- dependency preflight (python3/node/gofmt/erlc are optional; checks needing them [SKIP] when missing) ---");
  const py = xarWhich("python3");
  const nd = xarWhich("node");
  const gf = xarWhich("gofmt");
  const el = xarWhich("erlc");
  print(("  python3: " + (al_equal(py, "") ? "MISSING" : py)));
  print(("  node: " + (al_equal(nd, "") ? "MISSING" : nd)));
  print(("  gofmt: " + (al_equal(gf, "") ? "MISSING" : gf)));
  print(("  erlc: " + (al_equal(el, "") ? "MISSING" : el)));
  return print("--- end preflight ---");
}

/**
 * Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
 * "SKIPPED")` if `python3` is absent.
 */
/** @caps (!io !fs !exec) */
function xarValidatePy(path) {
  const py = xarWhichCached("python3", path);
  if (al_equal(py, "")) {
    xarSkip("python3", ("python syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/**
 * Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
 * absent.
 */
/** @caps (!io !fs !exec) */
function xarValidateJs(path) {
  const node = xarWhichCached("node", path);
  if (al_equal(node, "")) {
    xarSkip("node", ("javascript syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([node, "--check", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/**
 * Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
 * `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
 */
/** @caps (!io !fs !exec) */
function xarValidateTs(path) {
  const node = xarWhichCached("node", path);
  if (al_equal(node, "")) {
    xarSkip("node", ("typescript syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const jsCmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}");
    const res = sysExec([node, "-e", jsCmd, path], "");
    if (((head(res) === 0n) && al_equal(nth(1n, res), "NO_STRIP_TS"))) {
      xarSkip("node(stripTypeScriptTypes)", ("typescript syntax check " + path), path);
      return [true, "SKIPPED"];
    } else {
      return [al_bool((head(res) === 0n)), nth(2n, res)];
    }
  }
}

/**
 * Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
 * returning `(values t "SKIPPED")` if `rustc` is absent.
 */
/** @caps (!io !fs !exec) */
function xarValidateRust(path, td) {
  const rs = xarWhichCached("rustc", path);
  if (al_equal(rs, "")) {
    xarSkip("rustc", ("rust syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const rmeta = xarPathJoin(td, "check.rmeta");
    const res = sysExec([rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path], "");
    xarSafeUnlink(rmeta);
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/** Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent. */
/** @caps (!io !fs !exec) */
function xarValidateGo(path) {
  const gf = xarWhichCached("gofmt", path);
  if (al_equal(gf, "")) {
    xarSkip("gofmt", "go syntax check", path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([gf, "-e", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/** Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent. */
/** @caps (!io !fs !exec) */
function xarValidateErl(path, td) {
  const erlc = xarWhichCached("erlc", path);
  if (al_equal(erlc, "")) {
    xarSkip("erlc", "erlang erlc check", path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([erlc, "-o", td, path], "");
    return [al_bool((head(res) === 0n)), (nth(1n, res) + nth(2n, res))];
  }
}

/**
 * Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
 * `match`, f64, vectors, and quotes.
 */
function xarStSyntheticSrc() {
  return ("(export calc-pt)\n" + "(defstruct pt x y)\n" + "(defstruct box tag inner)\n" + "(defun-local helper-inc (x)\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + "(defun match-stmt-demo (bx)\n" + "  (match bx\n" + "    ((box 'ok (pt px py)) (fx+ px py))\n" + "    (_ 0)))\n" + "(defun calc-pt (a b s m v)\n" + "  (let ((pt1 (make-pt a b))\n" + "        (a (fx+ a 10)))\n" + "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n" + "      (let* ((fn (lambda (k) (fx+ k q)))\n" + "             (sub (slice s 0 2))\n" + "             (ch (char-code-at sub 0))\n" + "             (mv1 (map-put (make-map) 'k r))\n" + "             (has (map-has mv1 'k))\n" + "             (got (map-get mv1 'k))\n" + "             (v0 (vec-ref v 0))\n" + "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n" + "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n" + "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n" + "             (m1 (match (make-box 'ok pt1)\n" + "                   ((box 'ok (pt px py)) (fx+ px py))\n" + "                   (_ (error \"bad box\")))))\n" + "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n" + "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n");
}

/** Strip trailing ASCII whitespace and newlines from a string. */
function xarTrimWsEnd(s, i) {
  if ((i <= 0n)) {
    return "";
  } else {
    const cc = al_at(s, al_wrap((i - 1n)));
    if (((cc === 10n) || (cc === 13n) || (cc === 32n) || (cc === 9n))) {
      return xarTrimWsEnd(s, al_wrap((i - 1n)));
    } else {
      return al_sub(s, 0n, i);
    }
  }
}

/** Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout). */
function xarTrim(s) {
  return xarTrimWsEnd(s, al_len(s));
}

/**
 * Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
 * execution checks.
 */
/** @caps !exec */
function xarMakeTempDir() {
  const res = sysExec(["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], "");
  if ((head(res) === 0n)) {
    const raw = nth(1n, res);
    const td = xarTrimWsEnd(raw, al_len(raw));
    if ((al_len(td) > 0n)) {
      return td;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Remove `skips.log` and the self-test temporary directory once all checks complete. */
/** @caps (!fs-rw !exec) */
function xarRmTempDir(td) {
  if ((!(td === null))) {
    return sysExec(["/bin/rm", "-rf", "--", td], "");
  } else {
    return null;
  }
}

/**
 * Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
 * syntax and idioms.
 */
/** @caps (!io !fs !exec) */
function xarStSynthetic(td) {
  return xarWithParsed("synthetic-all-features", forms, xarStSyntheticSrc(), (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", true);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", true);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    return xarWithPyJsCheck(td, "syn", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const hasPure = (
        al_truthy(xarHasAll(pyOut, "pure view (python)", "0 effectful"))
          ? xarHasAll(jsOut, "pure view (js)", "0 effectful")
          : null
      );
      const hasIdioms = (
        al_truthy(xarHasAll(pyOut, "@dataclass(frozen=True)", "match "))
          ? (
            al_truthy(xarStrContainsP(jsOut, "function "))
              ? (
                al_truthy(xarStrContainsP(tsOut, "export interface "))
                  ? xarStrContainsP(rsOut, "pub struct ")
                  : null
              )
              : null
          )
          : null
      );
      const ok = (al_truthy(pyOk) ? (al_truthy(jsOk) ? (al_truthy(hasPure) ? hasIdioms : null) : null) : null);
      return xarStReport("synthetic-all-features", ok, (
        al_truthy(ok)
          ? "py ast.parse=0, js node--check=0, ts/rust idioms ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " pure=" + (al_truthy(hasPure) ? "t" : "nil") + " idioms=" + (al_truthy(hasIdioms) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
 * `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
 */
/** @caps (!io !fs !exec) */
function xarStEffectsPureByDefault(td) {
  const src = ("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n" + "(def log-msg ((s str)) -> i64 !io (print s) 0)\n" + "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n" + "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n" + "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n");
  return xarWithParsed("effects-pure-by-default", forms, src, (() => {
    const [pyOut, _d1, _s1, ef1, _l1] = xarRenderProgram(forms, "py", null);
    const [jsOut, _d2, _s2, _e2, _l2] = xarRenderProgram(forms, "js", null);
    const [tsOut, _d3, _s3, _e3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rsOut, _d4, _s4, _e4, _l4] = xarRenderProgram(forms, "rust", null);
    const [cmpOut, _d5, _s5, ef5, _l5] = xarRenderProgram(forms, "compact", null);
    return xarWithPyJsCheck(td, "eff", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const reCmp = xarParseLisp(cmpOut);
      const noLegacy = (
        al_bool((!(al_truthy(xarStrContainsP(pyOut, "!IMPURE"))))) &&
        (
          al_bool((!(al_truthy(xarStrContainsP(jsOut, "!IMPURE"))))) &&
          (
            al_bool((!(al_truthy(xarStrContainsP(pyOut, "!pure"))))) &&
            al_bool((!(al_truthy(xarStrContainsP(jsOut, "@pure")))))
          )
        )
      );
      const hasBanner = (
        (ef1 === 4n)
          ? (
            (ef5 === 4n)
              ? (
                al_truthy(xarHasAll(pyOut, "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]", "effects: sys-exec=1"))
                  ? xarStrContainsP(jsOut, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]")
                  : null
              )
              : null
          )
          : null
      );
      const hasCaps = (
        al_truthy(xarHasAll(pyOut, "# !caps: !io\n", "# !caps: (!io !fs-ro)\n", "# !caps: !dyn\n", "# !caps: !exec\n"))
          ? (
            al_truthy(xarHasAll(jsOut, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn"))
              ? (
                al_truthy(xarStrContainsP(tsOut, "@caps !dyn"))
                  ? (
                    al_truthy(xarHasAll(rsOut, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n"))
                      ? (
                        (!(head(reCmp) === null))
                          ? xarHasAll(cmpOut, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn")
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
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (al_truthy(noLegacy) ? (al_truthy(hasBanner) ? hasCaps : null) : null)
              : null
          )
          : null
      );
      return xarStReport("effects-pure-by-default", ok, (
        al_truthy(ok)
          ? "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " leg=" + (al_truthy(noLegacy) ? "t" : "nil") + " bnr=" + (al_truthy(hasBanner) ? "t" : "nil") + " caps=" + (al_truthy(hasCaps) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
 * syntax-checking both.
 */
/** @caps (!io !fs !exec) */
function xarStMiniAlien(td) {
  if ((!al_truthy(xarRegularFileP("bench/mini_alien.aln")))) {
    return xarStReport("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)");
  } else {
    const t0 = sysTimeNs();
    return xarWithParsed("stress-mini-alien", forms, readFile("bench/mini_alien.aln"), (() => {
      const [pyOut, df, _st, _imp, pyl] = xarRenderProgram(forms, "py", null);
      const [jsOut, _df2, _st2, _imp2, jsl] = xarRenderProgram(forms, "js", null);
      const dtMs = xarFormatMs((sysTimeNs() - t0));
      return xarWithPyJsCheck(td, "mini", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
        const ok = (al_truthy(pyOk) ? jsOk : null);
        return xarStReport("stress-mini-alien", ok, (
          al_truthy(ok)
            ? ("defuns=" + String(df) + " py_lines=" + String(pyl) + " js_lines=" + String(jsl) + " render_ms=" + dtMs)
            : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })());
    })());
  }
}

/**
 * Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
 * and short alias ops across all 4 target languages.
 */
/** @caps (!io !fs !exec) */
function xarStTypedHints(td) {
  const src = ("(defstruct point (x i64) (y i64))\n" + "(defstruct box (val f64))\n" + "(defstruct legacy-pt (x y))\n" + "(defstruct node (tag sym) val (next any))\n" + "(struct pair-box (a i64) (b str))\n" + "(defun add-pts ((a point) (b point)) -> point\n" + "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n" + "        ((y i64) (fx+ (point-y a) (point-y b))))\n" + "    (make-point x y)))\n" + "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n" + "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n" + "         (v (f64-vec-ref fv 0)))\n" + "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n" + "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n" + "  (bind (k c) (values (len xs) (byte s 0))\n" + "    (let* ((m0 (map))\n" + "           (m1 (map \"a\" k \"b\" c))\n" + "           (m2 (put m1 \"c\" (int v)))\n" + "           (m3 (del m2 \"b\"))\n" + "           (ok (has m3 \"a\"))\n" + "           (g (get m3 \"a\"))\n" + "           (s1 (cat (sub s 0 1) (str g)))\n" + "           (x0 (at xs 0))\n" + "           (sy (sym s1)))\n" + "      (values (if ok (+ x0 g) 0) (str sy)))))\n" + "(def- local-inc ((x i64)) -> i64 (+ x 1))\n");
  return xarWithParsed("typed-hints-all-langs", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    return xarWithPyJsCheck(td, "ty", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyChk = xarHasAll(pyOut, "def add_pts(a: Point, b: Point) -> Point:", "x: int", "val: float", "list[int]", "dict[str, int]", "list[float]", "tuple[int, str]", "y: object", "class PairBox:", "def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:", "al_at(s, 0)", "al_int(v)", "map_del(m2, \"b\")", "def local_inc(x: int) -> int:");
      const jsChk = xarHasAll(jsOut, "@param {Point}", "@returns {Point}", "new Map([[\"a\", k], [\"b\", c]])", "al_at(s, 0n)", "al_int(v)");
      const tsChk = xarHasAll(tsOut, "export function addPts(a: Point, b: Point): Point", "readonly x: bigint;", "readonly val: number;", "ReadonlyMap<string, bigint>", "Float64Array", "export interface PairBox", "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]", "new Map()", "al_len(xs)");
      const rsChk = xarHasAll(rsOut, "pub fn add_pts(a: Point, b: Point) -> Point", "pub x: i64,", "pub val: f64,", "HashMap<String, i64>", "Vec<f64>", "pub struct PairBox", "pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)", "HashMap::new()", "HashMap::from([(\"a\", k), (\"b\", c)])", "al_at(s, 0)", "(v as i64)", "g.to_string()");
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
              : null
          )
          : null
      );
      return xarStReport("typed-hints-all-langs", ok, (
        al_truthy(ok)
          ? "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test verifying source-preserving compact rewriting: canonical renames, preserved
 * comments/quotes, shadowing safety, size shrink, and re-parse parity.
 */
/** @caps !io */
function xarStCompact() {
  const src = ("; keep-this-comment!\n" + "(defstruct pt (x i64) (y i64))\n" + "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n" + "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n" + "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n" + "    (let* ((m0 (make-map))\n" + "           (m1 (map-put m0 \"k\" (number-to-string a)))\n" + "           (g (map-get m1 \"k\"))\n" + "           (c (char-code-at s i))\n" + "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n" + "           (q '(defun string-append map-get))\n" + "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n" + "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n" + "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n" + "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n" + "                  (fx+ (string-length sub) (len msg)))))\n" + "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n");
  return xarWithParsed("compact-rerender-roundtrip", forms, src, (() => {
    const [cmpOut, _df, _st, _imp, _ln] = xarRenderCompactSrc(src, forms, new Map());
    const hasRenames = xarHasAll(cmpOut, "(def ", "(def- ", "(struct ", "(bind ", "(map)", "(cat ", "(get ", "(number-to-string a)", "(vec-ref v 0)", "(char-code-at s i)");
    const hasComment = xarStrContainsP(cmpOut, "; keep-this-comment!");
    const hasQuote = xarStrContainsP(cmpOut, "'(defun string-append map-get)");
    const hasF64vec = xarHasAll(cmpOut, "(f64-vec-len fv)", "(f64-vec-ref fv 0)");
    const hasShadow = xarHasAll(cmpOut, "(number-to-string 5)", "(sub 1)", "(string-length sub)");
    const hasTypes = xarStrContainsP(cmpOut, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64");
    const shrankOk = (
      al_bool((al_len(cmpOut) < al_len(src))) &&
      al_bool((xarCountLines(cmpOut) === xarCountLines(src)))
    );
    const reparsedStd = xaStdParseLisp(cmpOut);
    const reparsedFast = xarParseLisp(cmpOut);
    const parseOk = (
      al_bool((!(head(reparsedFast) === null))) &&
      (
        al_bool((xarProperListLen(reparsedStd) === 3n)) &&
        al_bool((xarProperListLen(tail(reparsedFast)) === 3n))
      )
    );
    const ok = (
      al_truthy(hasRenames)
        ? (
          al_truthy(hasComment)
            ? (
              al_truthy(hasQuote)
                ? (
                  al_truthy(hasF64vec)
                    ? (
                      al_truthy(hasShadow)
                        ? (al_truthy(hasTypes) ? (al_truthy(shrankOk) ? parseOk : null) : null)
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
    return xarStReport("compact-rerender-roundtrip", ok, (
      al_truthy(ok)
        ? "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok"
        : ("renames=" + (al_truthy(hasRenames) ? "t" : "nil") + " comment=" + (al_truthy(hasComment) ? "t" : "nil") + " quote=" + (al_truthy(hasQuote) ? "t" : "nil") + " f64vec=" + (al_truthy(hasF64vec) ? "t" : "nil") + " shadow=" + (al_truthy(hasShadow) ? "t" : "nil") + " types=" + (al_truthy(hasTypes) ? "t" : "nil") + " shrink=" + (al_truthy(shrankOk) ? "t" : "nil") + " parse=" + (al_truthy(parseOk) ? "t" : "nil"))
    ));
  })());
}

/**
 * Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
 * and `xa-jit-sandbox` rendering across all 5 targets.
 */
/** @caps (!io !fs !exec) */
function xarStContracts(td) {
  const src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n" + "  (requires (> (vec-len xs) 0))\n" + "  (ensures (>= result 0))\n" + "  (let* ((v1 (i64-vec-make 3 1))\n" + "         (v2 (i64-vec-from-list '(1 2 3)))\n" + "         (v3 (i64-vec-set v1 0 9))\n" + "         (s1 (i64-vec-sum v3))\n" + "         (fv2 (f64-vec-set fv 0 (f64 1)))\n" + "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n" + "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n" + "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n");
  return xarWithParsed("contracts-and-wave1", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    const [cmpOut, _dc, _sc, _ic, _lc] = xarRenderCompactSrc(src, forms, new Map());
    return xarWithPyJsCheck(td, "ctr", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyChk = xarHasAll(pyOut, "assert (lo <= hi), \"requires\"", "assert ((result >= lo) and (result <= hi)), \"ensures\"", "return result", "xs: list[int]", "f64_vec_set(", "isinstance(fv, list)", "sum(");
      const jsChk = xarHasAll(jsOut, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "(fv instanceof Float64Array)", "@param {bigint[]} xs");
      const tsChk = xarHasAll(tsOut, "@requires (lo <= hi)", "@ensures ((result >= lo) && (result <= hi))", "f64VecSet(", "xs: bigint[]");
      const rsChk = xarHasAll(rsOut, "debug_assert!((lo <= hi));", "debug_assert!(((result >= lo) && (result <= hi)));", "xs: Vec<i64>", "f64_vec_set(", "let result =");
      const cmpChk = xarHasAll(cmpOut, "(requires (<= lo hi))", "(requires (> (vec-len xs) 0))", "(f64-vec-set ", "(f64-vecp fv)", "(ensures (>= result 0))");
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyChk)
                  ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("contracts-and-wave1", ok, (
        al_truthy(ok)
          ? "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " cmp_chk=" + (al_truthy(cmpChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
 * `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
 */
/** @caps (!io !fs !exec) */
function xarStAdtAndDecreases(td) {
  const src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-lit-expr ((e Expr)) -> i64\n" + "  (+ 0 (match e\n" + "         ((Lit _) 1)\n" + "         (t 0))))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def bool-t ((b bool)) -> i64\n" + "  (match b\n" + "    (t 1)\n" + "    (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n" + "  (let* ((raw (mmap-file p))\n" + "         (ax (f64-vec-axpy a x y))\n" + "         (st (xa-jit-sandbox-stats))\n" + "         (srv (unix-listen \"/tmp/s\"))\n" + "         (cli (unix-connect \"/tmp/s\"))\n" + "         (acc (unix-accept srv))\n" + "         (ln (unix-read-line acc))\n" + "         (wr (unix-write cli \"ok\")))\n" + "    (unix-close acc)\n" + "    (unix-close cli)\n" + "    (unix-close srv)\n" + "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n");
  return xarWithParsed("adt-and-decreases", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    const [cmpOut, _dc, _sc, _ic, _lc] = xarRenderCompactSrc(src, forms, new Map());
    return xarWithPyJsCheck(td, "adt", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyChk = xarHasAll(pyOut, "@dataclass(frozen=True)", "class Lit:", "class Add:", "Expr = Lit | Add", "case _:", "case True:", "(1 if isinstance(", "# decreases: n", "assert (n >= 0), \"requires\"", "assert (result >= 0), \"ensures\"", "mmap_file(", "f64_vec_axpy(", "xa_jit_sandbox_stats(", "unix_listen(", "effects: xa-jit-call=1, io=9");
      const jsChk = xarHasAll(jsOut, "@typedef", "function Lit(n)", "function Add(a, b)", "} else {", "(__xar_m === true)", "// decreases: n", "mmapFile(", "f64VecAxpy(");
      const tsChk = xarHasAll(tsOut, "export type Expr = ", "export function Lit(", "export function Add(", "} else {", "(__xar_m === true)", "// decreases: n");
      const rsChk = xarHasAll(rsOut, "#[derive(Debug, Clone, PartialEq)]", "pub enum Expr", "Lit(i64),", "Add(Box<Expr>, Box<Expr>),", "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))", "_ => {", "true => {", "// decreases: n");
      const cmpFast = xarParseLisp(cmpOut);
      const cmpChk = (
        (!(head(cmpFast) === null))
          ? xarHasAll(cmpOut, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)")
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyChk)
                  ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("adt-and-decreases", ok, (
        al_truthy(ok)
          ? "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " cmp_chk=" + (al_truthy(cmpChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
 * JS/TS `_tag`, comment `* /`/newline sanitization, and `_xa_m0` hygiene.
 */
/** @caps (!io !fs !exec) */
function xarStSecurityFixes(td) {
  const src = ("(data Opt (None) (Some (val i64)))\n" + "(data TagNode (Leaf (tag sym)) (EmptyVal))\n" + "(def opt-or ((o Opt) (d i64)) -> i64\n" + "  (match o (None d) ((Some v) v)))\n" + "(def mk-none () -> Opt None)\n" + "(def mk-empty-tag () -> TagNode EmptyVal)\n" + "(def match-tag ((n TagNode)) -> sym\n" + "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n" + "(def cmt-safe ((s str) (n i64)) -> i64\n" + "  (requires (equal s \"*/ alert(1) /*\"))\n" + "  (decreases \"a\\nb\")\n" + "  n)\n" + "(def py-sym-match ((_g0 i64) (x any)) -> i64\n" + "  (match x ('ok _g0) (_ 0)))\n");
  return xarWithParsed("security-fixes", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgramSrc(src, forms, "rust", null);
    return xarWithPyJsCheck(td, "sec", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const sanNl = al_equal(xarSanitizeComment("a\nb*/c", true), "a b* /c");
      const pyChk = (
        al_truthy(sanNl)
          ? xarHasAll(pyOut, "return None_()", "case None_():", "class EmptyVal:", "TagNode = Leaf | EmptyVal", "return EmptyVal()", "case EmptyVal():", "_xa_m0", "# decreases: \"a\\nb\"")
          : null
      );
      const jsChk = (
        al_truthy(xarHasAll(jsOut, "return None();", "=== \"None\"", "_tag: \"Leaf\", tag", "return EmptyVal();", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)"))
          ? al_bool((!(al_truthy(xarStrContainsP(jsOut, "*/ alert(1)")))))
          : null
      );
      const tsChk = (
        al_truthy(xarHasAll(tsOut, "return None();", "export type TagNode =", "return EmptyVal();", "{ _tag: \"Leaf\"; tag:", "_tag === \"EmptyVal\"", "// decreases: \"a\\nb\"", "* / alert(1)"))
          ? al_bool((!(al_truthy(xarStrContainsP(tsOut, "*/ alert(1)")))))
          : null
      );
      const rsChk = xarHasAll(rsOut, "Opt::None", "pub enum TagNode", "TagNode::EmptyVal =>", "// decreases: \"a\\nb\"");
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
              : null
          )
          : null
      );
      return xarStReport("security-fixes", ok, (
        al_truthy(ok)
          ? "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
 * `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
 */
/** @caps (!io !fs !exec) */
function xarStSprint234(td) {
  const src = ("(data (Option a) (None) (Some (val a)))\n" + "(data (Result a e) (Ok (val a)) (Err (err e)))\n" + "(struct (Box a) (val a))\n" + "(data Msg (Ping (n i64)))\n" + "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n" + "  (Some x))\n" + "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (match o\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some v) 0)\n" + "    (None 0)))\n" + "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n" + "  (with-arena\n" + "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n" + "      (let ((d (f32-vec-dot a tmp))\n" + "            (s1 (i32-vec-sum b))\n" + "            (idx (u8-vec-find c 65 0)))\n" + "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n" + "(def check-res ((r (Result i64 str))) -> i64\n" + "  (match r\n" + "    ((Ok v) :when (> v 10) v)\n" + "    ((Ok v) (unwrap-pos (Some v)))\n" + "    ((Err _) -1)))\n" + "(def guard-fall ((x i64)) -> i64\n" + "  (match x\n" + "    (n :when (> n 5) n)\n" + "    (_ 0)))\n" + "(def wait-msg () -> i64\n" + "  (recv-match\n" + "    ((Ping v) :when (> v 0) v)\n" + "    ((:after 50) 0)))\n" + "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n" + "  (par-let (((a i64) (force (future 10)))\n" + "            (b (if (futurep (future 1)) 1 0)))\n" + "    (let ((ys (pmap-vec f xs)))\n" + "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n" + "(module Geo\n" + "  (export norm2)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (+ (ex/helper x) 1)))\n");
  return xarWithParsed("sprint234", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgramSrc(src, forms, "rust", null);
    const [cmpSrc, _d5, _s5, _i5, _l5] = xarRenderCompactSrc(src, forms, null);
    const [cmpAst, _d6, _s6, _i6, _l6] = xarRenderProgram(forms, "compact", null);
    return xarWithPyJsCheck(td, "sp234", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const reSrc = xarParseLisp(cmpSrc);
      const reAst = xarParseLisp(cmpAst);
      const pyChk = (
        al_truthy(xarHasAll(pyOut, "Generic[A]", "Option[int]", "Result[int, str]", "f32_vec_dot", "if (v > 0):", "if (n > 5):", "# with-arena", "# par-let", "pmap_vec", "pfold", "futurep", "force(future(10))", "# recv-match", "pure view (python)", "2 effectful", "# !caps: (!io !fs-ro)", "# !caps: !dyn", "ex.helper", "!unique"))
          ? al_bool((!(al_truthy(xarStrContainsP(pyOut, "!pure")))))
          : null
      );
      const jsChk = (
        al_truthy(xarHasAll(jsOut, "f32VecDot", "@caps (!io !fs-ro)", "@caps !dyn", "with-arena", "// par-let", "pmapVec", "pfold", "recv-match", "ex.helper", "&&"))
          ? al_bool((!(al_truthy(xarStrContainsP(jsOut, "@pure")))))
          : null
      );
      const tsChk = xarHasAll(tsOut, "type Option<A> =", "type Result<A, E> =", "interface Box<A>", "Option<bigint>", "Result<bigint, string>", "@caps !dyn", "namespace geo", "ex.helper", "// par-let", "pmapVec", "Float32Array");
      const rsChk = xarHasAll(rsOut, "pub enum Option<A>", "pub struct Box<A>", "Option<i64>", "Result<i64, String>", "// !caps: !dyn", "if (v > 0) =>", "pub mod geo", "ex::helper", "// par-let", "pmap_vec", "Vec<f32>");
      const cmpChk = (
        (!(head(reSrc) === null))
          ? (
            (!(head(reAst) === null))
              ? (
                al_truthy(xarHasAll(cmpSrc, "(Option a)", "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", "(x i64 (> x 0))", "-> (i64 (>= result 0))", ":when", "(with-arena", "(par-let", "(recv-match", "(module Geo"))
                  ? xarHasAll(cmpAst, "!f32-vec", "(!io !fs-ro)", "-> i64 !dyn", ":when", "(with-arena", "(par-let", "(pmap-vec", "(pfold", "(recv-match", "(module geo")
                  : null
              )
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyChk)
                  ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("sprint234", ok, (
        al_truthy(ok)
          ? "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " cmp_chk=" + (al_truthy(cmpChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
 * truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
 */
function xarStFidSrc() {
  return ("(def foo-bar (x) (+ x 1))\n" + "(def foo_bar (x) (+ x 1000))\n" + "(def a? (x) x)\n" + "(def a-p (x) x)\n" + "(def class (x) x)\n" + "(def class_ (x) x)\n" + "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n" + "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n" + "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n" + "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n" + "(def truthy (x) (if x 'yes 'no))\n" + "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n" + "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n" + "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n" + "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n" + "(def big () 100000000000000000000)\n");
}

/**
 * Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
 * parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
 */
/** @caps (!io !fs !exec) */
function xarStFidelity(td) {
  return xarWithParsed("render-fidelity", forms, xarStFidSrc(), (() => {
    const [py, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", null);
    const [js, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", null);
    const [ts, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rs, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    return xarWithPyJsCheck(td, "fid", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const mPy = xarHasAll(py, "def foo_bar(x)", "def foo_bar_2(x)", "foo_bar_2(1)", "def a_p_2(x)", "def class__2(x)");
      const mJs = xarHasAll(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)");
      const mRs = xarHasAll(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x");
      const dPy = xarHasAll(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))");
      const dJs = (
        al_truthy(xarHasAll(js, "al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(js, "(a / b)"))))) &&
            al_bool((!(al_truthy(xarStrContainsP(js, "(a % b)")))))
          )
          : null
      );
      const dTs = xarHasAll(ts, "al_div(a, b)", "function al_mod(a: any, b: any)");
      const dRs = (
        al_truthy(xarHasAll(rs, "al_div(a, b)", "al_mod(a, b)", "fn al_div(a: i64, b: i64)", "(if (a == 1) { 42 } else { None })"))
          ? al_bool((!(al_truthy(xarStrContainsP(rs, "(a / b)")))))
          : null
      );
      const lRs = xarHasAll(rs, "let x_2 = y;", "let y_2 = x;");
      const lPy = xarHasAll(py, "x_2 = y", "y_2 = x", "x_2 = 2");
      const tPy = (
        al_truthy(xarHasAll(py, "if al_truthy(x):", "def al_truthy(x)", "al_truthy(a)", "al_or(", "((a < 1) and al_truthy(g(b)))"))
          ? al_bool((!(al_truthy(xarStrContainsP(py, "if x:")))))
          : null
      );
      const tJs = (
        al_truthy(xarHasAll(js, "if (al_truthy(x))", "const al_truthy ="))
          ? al_bool((!(al_truthy(xarStrContainsP(js, "if (x)")))))
          : null
      );
      const tTs = xarStrContainsP(ts, "al_truthy(x)");
      const eJs = xarHasAll(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)");
      const ePy = xarHasAll(py, "al_eq(a, b)", "def al_eq(a, b)");
      const iAll = (
        al_truthy(xarStrContainsP(py, "al_at(v, -1)"))
          ? (
            al_truthy(xarStrContainsP(js, "al_at(v, -1n)"))
              ? (
                al_truthy(xarStrContainsP(rs, "al_vec_ref(v, -2)"))
                  ? (al_truthy(xarStrContainsP(js, "al_vec_ref(v, 1n)")) ? xarStrContainsP(py, "v[1]") : null)
                  : null
              )
              : null
          )
          : null
      );
      const wAll = (
        al_truthy(xarHasAll(py, "al_wrap((a + 1))", "def al_wrap(x)"))
          ? (
            al_truthy(xarStrContainsP(js, "al_wrap((a * a))"))
              ? (
                al_truthy(xarStrContainsP(rs, "al_wrap((a << 3))"))
                  ? xarStrContainsP(ts, "al_wrap((-a))")
                  : null
              )
              : null
          )
          : null
      );
      const bAll = (
        al_truthy(xarStrContainsP(js, "100000000000000000000n"))
          ? (
            al_truthy(xarStrContainsP(py, "return 100000000000000000000"))
              ? xarStrContainsP(rs, "bigint(\"100000000000000000000\")")
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(mPy)
                  ? (
                    al_truthy(mJs)
                      ? (
                        al_truthy(mRs)
                          ? (
                            al_truthy(dPy)
                              ? (
                                al_truthy(dJs)
                                  ? (
                                    al_truthy(dTs)
                                      ? (
                                        al_truthy(dRs)
                                          ? (
                                            al_truthy(lRs)
                                              ? (
                                                al_truthy(lPy)
                                                  ? (
                                                    al_truthy(tPy)
                                                      ? (
                                                        al_truthy(tJs)
                                                          ? (
                                                            al_truthy(tTs)
                                                              ? (
                                                                al_truthy(eJs)
                                                                  ? (al_truthy(ePy) ? (al_truthy(iAll) ? (al_truthy(wAll) ? bAll : null) : null) : null)
                                                                  : null
                                                              )
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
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
      return xarStReport("render-fidelity", ok, (
        al_truthy(ok)
          ? "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " mangle=" + (al_truthy(mPy) ? "t" : "nil") + (al_truthy(mJs) ? "t" : "nil") + (al_truthy(mRs) ? "t" : "nil") + " div=" + (al_truthy(dPy) ? "t" : "nil") + (al_truthy(dJs) ? "t" : "nil") + (al_truthy(dTs) ? "t" : "nil") + (al_truthy(dRs) ? "t" : "nil") + " let=" + (al_truthy(lRs) ? "t" : "nil") + (al_truthy(lPy) ? "t" : "nil") + " truthy=" + (al_truthy(tPy) ? "t" : "nil") + (al_truthy(tJs) ? "t" : "nil") + (al_truthy(tTs) ? "t" : "nil") + " eq=" + (al_truthy(eJs) ? "t" : "nil") + (al_truthy(ePy) ? "t" : "nil") + " at=" + (al_truthy(iAll) ? "t" : "nil") + " wrap=" + (al_truthy(wAll) ? "t" : "nil") + " big=" + (al_truthy(bAll) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
 * rewritten to non-equivalent polymorphic aliases.
 */
function xarStCfKept(o) {
  return xarHasAll(o, "(number-to-string a)", "(symbol-to-string a)", "(string-length s)", "(vec-ref a 0)", "(char-code-at s 0)", "(map-put a b 1)", "(vec-set a 0 1)", "(string-to-number s)", "(f64->str a)", "(f64->int a)", "(string-to-symbol s)", "(map-len a)", "(vec-len a)");
}

/**
 * Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
 * `map-get`/`has`/`del`) still canonicalize.
 */
function xarStCfSafe(o) {
  return xarHasAll(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)");
}

/**
 * Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
 * exact aliases, and respect pattern-bound shadowing.
 */
/** @caps !io */
function xarStCompactFidelity() {
  const src = ("(def f (a b s)\n" + "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n" + "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n" + "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n" + "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n" + "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n");
  return xarWithParsed("compact-fidelity", forms, src, (() => {
    const [out, _d, _s, _i, _l] = xarRenderCompactSrc(src, forms, new Map());
    const [out2, _d2, _s2, _i2, _l2] = xarRenderCompact(forms, "", new Map());
    const ok = (
      al_truthy(xarStCfKept(out))
        ? (
          al_truthy(xarStCfKept(out2))
            ? (
              al_truthy(xarStCfSafe(out))
                ? (
                  al_truthy(xarStCfSafe(out2))
                    ? (
                      al_truthy(xarStrContainsP(out, "(substring \"ab\" 0 1)"))
                        ? xarStrContainsP(out2, "(substring \"ab\" 0 1)")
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
    return xarStReport("compact-fidelity", ok, (
      al_truthy(ok)
        ? "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize"
        : ("src-rewriter=" + out + " ast-rewriter=" + out2)
    ));
  })());
}

/**
 * Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
 * generic-arity vs refinement return-type disambiguation.
 */
/** @caps (!io !fs !exec) */
function xarStModScopeAndRefinements(td) {
  const src = ("(struct Point (x i64) (y i64))\n" + "(struct (Box a) (val a))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n" + "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n" + "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n" + "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n" + "(module Alpha\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 1))\n" + "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n" + "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n" + "(module Beta\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 10))\n" + "  (def use-beta ((x i64)) -> i64 (helper x)))\n" + "(module foo-bar (export k) (def k () -> i64 1))\n" + "(module foo_bar (export k) (def k () -> i64 2))\n" + "(import Alpha :as al)\n" + "(import Beta :only (helper))\n" + "(import ExtMod :only (extfn))\n" + "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n");
  return xarWithParsed("mod-scope-and-refinements", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgramSrc(src, forms, "rust", null);
    const [cmpAst, _d5, _s5, _i5, _l5] = xarRenderProgram(forms, "compact", null);
    return xarWithPyJsCheck(td, "r3m2h1", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyChk = (
        al_truthy(xarHasAll(pyOut, "def use_box_opt(x: int) -> Box[Option[int]]:", "def use_box_ref(x: int) -> Box[int]:", "def use_point_ref(x: int) -> Point:", "assert (point_x(result) > 0), \"ensures\"", "assert (not (result is None)), \"ensures\"", "assert (box_val(result) > 0), \"ensures\"", "def alpha__helper(", "def beta__helper(", "class Alpha__Tag:", "class Beta__Tag:", "class Alpha__MakeTag:", "class Beta__MakeTag:", "alpha__helper(5)", "beta__helper(5)", "return beta__helper(x)", "from extmod import extfn"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(pyOut, "import alpha"))))) &&
            al_bool((!(al_truthy(xarStrContainsP(pyOut, "from beta import")))))
          )
          : null
      );
      const jsChk = (
        al_truthy(xarHasAll(jsOut, "@returns {Box<Option<bigint>>}", "@ensures (pointX(result) > 0n)", "@ensures (!(result === null))", "function alpha__helper(", "function beta__helper(", "class Alpha__Tag", "class Beta__Tag", "alpha__helper(5n)", "beta__helper(5n)", "// import extmod (extfn)"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(jsOut, "// import alpha"))))) &&
            al_bool((!(al_truthy(xarStrContainsP(jsOut, "// import beta")))))
          )
          : null
      );
      const tsRsCmpChk = (
        al_truthy(xarHasAll(tsOut, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;"))
          ? (
            al_truthy(xarHasAll(rsOut, "Box<Option<i64>>", "pub mod foo_bar", "pub mod foo_bar_2", "use crate::alpha as al;", "debug_assert!((point_x(result) > 0));"))
              ? xarHasAll(cmpAst, "-> (box (option i64))", "-> (point (> (point-x result) 0))", "-> (list (not (null result)))")
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (al_truthy(jsOk) ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? tsRsCmpChk : null) : null) : null)
          : null
      );
      return xarStReport("mod-scope-and-refinements", ok, (
        al_truthy(ok)
          ? "inline module scoping (py/js) & generic-arity refinements ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " trc=" + (al_truthy(tsRsCmpChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
 * Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
 * match patterns, and non-literal symbol tokens.
 */
function xarStFloatSrc() {
  return ("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n" + "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n" + "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n" + "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n" + "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n");
}

/**
 * f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
 * literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
 */
/** @caps (!io !fs !exec) */
function xarStFloatLiterals(td) {
  const pres = xarParseLisp(xarStFloatSrc());
  if ((head(pres) === null)) {
    return xarStReport("float-literals", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _d1, _s1, _i1, _l1] = xarRenderProgram(forms, "py", null);
    const [js, _d2, _s2, _i2, _l2] = xarRenderProgram(forms, "js", null);
    const [ts, _d3, _s3, _i3, _l3] = xarRenderProgram(forms, "ts", null);
    const [rs, _d4, _s4, _i4, _l4] = xarRenderProgram(forms, "rust", null);
    return xarStFloatCheck(td, py, js, ts, rs);
  }
}

/**
 * Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
 * literal rendering and non-literal symbol preservation.
 */
/** @caps (!io !fs !exec) */
function xarStFloatCheck(td, py, js, ts, rs) {
  const pyp = xarPathJoin(td, "fl.py");
  const jsp = xarPathJoin(td, "fl.js");
  writeFile(pyp, py);
  writeFile(jsp, js);
  const [pyOk, pyErr] = xarValidatePy(pyp);
  const [jsOk, jsErr] = xarValidateJs(jsp);
  const pyb = xarWhichCached("python3", td);
  const nodeb = xarWhichCached("node", td);
  const pr = (
    al_equal(pyb, "")
      ? (() => {
        xarSkip("python3", "float-literals python execution", pyp);
        return [0n, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""];
      })()
      : sysExec([pyb, "-"], (py + "\nprint(plain())\n"))
  );
  const jr = (
    al_equal(nodeb, "")
      ? (() => {
        xarSkip("node", "float-literals node execution", jsp);
        return [0n, "1.5,1e+22,5e-324,0.1,100000,0.25", ""];
      })()
      : sysExec([nodeb, "-"], (js + "\nconsole.log(plain().join(\",\"));\n"))
  );
  const txtOk = (
    al_truthy(xarStrContainsP(py, "(3.14159 * (r * r))"))
      ? (
        al_truthy(xarStrContainsP(py, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]"))
          ? (
            al_truthy(xarStrContainsP(py, "al_equal(__xar_m, 1.5)"))
              ? (
                al_truthy(xarStrContainsP(py, "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")"))
                  ? (
                    al_truthy(xarStrContainsP(js, "(3.14159 * (r * r))"))
                      ? (
                        al_truthy(xarStrContainsP(js, "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,"))
                          ? (
                            al_truthy(xarStrContainsP(js, "(__xar_m === 1.5)"))
                              ? (
                                al_truthy(xarStrContainsP(ts, "(3.14159 * (r * r))"))
                                  ? (
                                    al_truthy(xarStrContainsP(ts, "-0.0"))
                                      ? (
                                        al_truthy(xarStrContainsP(rs, "(3.14159 * (r * r))"))
                                          ? (
                                            al_truthy(xarStrContainsP(rs, "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,"))
                                              ? xarStrContainsP(rs, "1.5 =>")
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const runOk = (
    al_bool((head(pr) === 0n)) &&
    (
      al_equal(xarTrim(head(tail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") &&
      (
        al_bool((head(jr) === 0n)) &&
        al_equal(xarTrim(head(tail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25")
      )
    )
  );
  const ok = (al_truthy(pyOk) ? (al_truthy(jsOk) ? (al_truthy(txtOk) ? runOk : null) : null) : null);
  xarSafeUnlink(pyp);
  xarSafeUnlink(jsp);
  return xarStReport("float-literals", ok, (
    al_truthy(ok)
      ? "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols"
      : ("txt=" + (al_truthy(txtOk) ? "t" : "nil") + " run=" + (al_truthy(runOk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr + " py=" + xarTrim(head(tail(pr))) + " js=" + xarTrim(head(tail(jr))) + "\n" + py)
  ));
}

/**
 * JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
 * and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
 */
/** @caps (!io !fs !exec) */
function xarStJsInts(td) {
  const src = ("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n" + "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)" + " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)" + " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)" + " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))" + " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")" + " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n" + "(def bad () (+ 1 1.5))\n" + "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("js-integers", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [js, _a, _b, _c, _d] = xarRenderProgram(forms, "js", null);
    const [ts, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "ts", null);
    const nodeb = xarWhichCached("node", td);
    const want = "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30";
    const jr = (
      al_equal(nodeb, "")
        ? (() => {
          xarSkip("node", "js-integers execution", (td + "/x"));
          return [0n, want, ""];
        })()
        : sysExec(
          [nodeb, "-"],
          (js + "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n" + "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")
        )
    );
    const ok = (
      (head(jr) === 0n)
        ? (
          al_equal(xarTrim(head(tail(jr))), want)
            ? (
              al_truthy(xarStrContainsP(js, "9007199254740993n"))
                ? (
                  al_truthy(xarStrContainsP(js, "integer model: every Alien integer is a BigInt"))
                    ? xarStrContainsP(ts, "bigint")
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xarStReport("js-integers", ok, (
      al_truthy(ok)
        ? "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws"
        : ("js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
    ));
  }
}

/**
 * Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
 * confirming a `nil` `case` key never matches.
 */
/** @caps (!io !fs !exec) */
function xarStBytesCase(td) {
  const src = ("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n" + "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n" + "(def cm (x) (case x (nil 0) (else 3)))\n");
  return xarWithParsed("bytes-and-nil-case", forms, src, (() => {
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [rs, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "rust", null);
    const pyb = xarWhichCached("python3", td);
    const nodeb = xarWhichCached("node", td);
    const pr = (
      al_equal(pyb, "")
        ? (() => {
          xarSkip("python3", "bytes-and-nil-case python execution", (td + "/x"));
          return [0n, "[6, 195, 195, 3] 9 3 1 1 9", ""];
        })()
        : sysExec([pyb, "-"], (py + "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"))
    );
    const jr = (
      al_equal(nodeb, "")
        ? (() => {
          xarSkip("node", "bytes-and-nil-case javascript execution", (td + "/x"));
          return [0n, "6,195,195,3 9 3 1 1 9", ""];
        })()
        : sysExec(
          [nodeb, "-"],
          (js + "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")
        )
    );
    const ok = (
      (head(pr) === 0n)
        ? (
          al_equal(xarTrim(head(tail(pr))), "[6, 195, 195, 3] 9 3 1 1 9")
            ? (
              (head(jr) === 0n)
                ? (
                  al_equal(xarTrim(head(tail(jr))), "6,195,195,3 9 3 1 1 9")
                    ? (
                      (!(al_truthy(xarStrContainsP(py, "case None"))))
                        ? (
                          (!(al_truthy(xarStrContainsP(js, "case null"))))
                            ? (
                              (!(al_truthy(xarStrContainsP(rs, "None =>"))))
                                ? xarStrContainsP(rs, "approximate: byte-string sub")
                                : null
                            )
                            : null
                        )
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
    return xarStReport("bytes-and-nil-case", ok, (
      al_truthy(ok)
        ? "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches"
        : ("py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
    ));
  })());
}

/**
 * Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
 * defs and deduplicate across all 4 targets.
 */
/** @caps (!io !fs !exec) */
function xarStShadowing(td) {
  const src = ("(def g () 10)\n" + "(def- h () 5)\n" + "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n" + "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n" + "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n" + "(def f3 (g) (+ g 1))\n" + "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n" + "(module ShMod\n" + "  (export mg mf)\n" + "  (def mg () 10)\n" + "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n" + "(import ShMod)\n" + "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n");
  return xarWithParsed("shadowing-dedup", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgramSrc(src, forms, "rust", null);
    return xarWithPyJsCheck(td, "shad", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyChk = (
        al_truthy(xarHasAll(pyOut, "g_2 = 20", "y = (g() + 1)", "return (g_2 + y)", "h_2 = 20", "x_2 = 20", "def f3(g):", "def mf_imp():", "mg_2 = 20"))
          ? al_bool((!(al_truthy(xarStrContainsP(pyOut, "par_let(x(")))))
          : null
      );
      const jsChk = (
        al_truthy(xarHasAll(jsOut, "const g_2 = 20n;", "const y = (g() + 1n);", "return (g_2 + y);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g)", "const mg_2 = 20n;"))
          ? al_bool((!(al_truthy(xarStrContainsP(jsOut, "parLet(x(")))))
          : null
      );
      const tsChk = (
        al_truthy(xarHasAll(tsOut, "const g_2 = 20n;", "const y = (g() + 1n);", "const h_2 = 20n;", "const x_2 = 20n;", "function f3(g: unknown)", "const mg_2 = 20n;"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(tsOut, "parLet(x("))))) &&
            al_bool((!(al_truthy(xarStrContainsP(tsOut, "const mg = 20n;")))))
          )
          : null
      );
      const rsChk = (
        al_truthy(xarHasAll(rsOut, "let g_2 = 20;", "let y = (g() + 1);", "(g_2 + y)", "let h_2 = 20;", "let x_2 = 20;", "let y = (x + 1);", "pub fn f3(g: Val)", "let mg_2 = 20;"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(rsOut, "par_let(x("))))) &&
            al_bool((!(al_truthy(xarStrContainsP(rsOut, "let mg = 20;")))))
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
              : null
          )
          : null
      );
      return xarStReport("shadowing-dedup", ok, (
        al_truthy(ok)
          ? "top-level/module def shadowing & Rust let dedup ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })());
  })());
}

/**
 * Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
 * in JS/Rust, compact preservation, and bad-step rejection.
 */
/** @caps (!io !fs !exec) */
function xarStThreadLast(td) {
  const src = ("(def inc (x) (+ x 1))\n" + "(def g (a b) (+ a b))\n" + "(def h (a b) (- a b))\n" + "(def demo () (->> 5 inc (- 20) inc))\n" + "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n" + "(print (demo))\n" + "(print (ord))\n");
  return xarWithParsed("thread-last-render", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [rsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "rust", null);
    const cmpOut = xarCompactSrcRewrite(src, forms);
    const pyP = xarPathJoin(td, "th.py");
    const _w = writeFile(pyP, pyOut);
    const pyb = xarWhichCached("python3", td);
    const pr = (
      al_equal(pyb, "")
        ? (() => {
          xarSkip("python3", "thread-last-render python execution", (td + "/x"));
          return [0n, "15\n1\n2\n3\n85", ""];
        })()
        : sysExec([pyb, pyP], "")
    );
    const _u = xarSafeUnlink(pyP);
    const pyOk = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(nth(1n, pr)), "15\n1\n2\n3\n85"));
    const jsChk = xarHasAll(jsOut, "__th_1", "inc(");
    const rsChk = xarHasAll(rsOut, "__th_1", "inc(");
    const cmpChk = xarStrContainsP(cmpOut, "(->> 5 inc (- 20) inc)");
    const badChk = (
      al_bool((!al_truthy(xarThreadStepOkP(42n)))) &&
      (
        al_bool((!al_truthy(xarThreadStepOkP(true)))) &&
        (
          al_bool((!(al_truthy(xarThreadStepOkP([true, 1n]))))) &&
          (
            al_bool((!(al_truthy(xarThreadStepOkP([null, 2n]))))) &&
            (
              al_bool((!(al_truthy(xarThreadStepOkP([42n, 2n]))))) &&
              al_bool((!(al_truthy(xarThreadStepOkP([sym("let"), [[sym("x"), 1n]], sym("x")])))))
            )
          )
        )
      )
    );
    const ok = (
      al_truthy(pyOk)
        ? (al_truthy(jsChk) ? (al_truthy(rsChk) ? (al_truthy(cmpChk) ? badChk : null) : null) : null)
        : null
    );
    return xarStReport("thread-last-render", ok, (
      al_truthy(ok)
        ? "py=15,1,2,3,85 js/rs/compact/bad-step ok"
        : ("py=" + xarTrim(nth(1n, pr)) + " js=" + (al_truthy(jsChk) ? "t" : "nil") + " rs=" + (al_truthy(rsChk) ? "t" : "nil") + " cmp=" + (al_truthy(cmpChk) ? "t" : "nil") + " bad=" + (al_truthy(badChk) ? "t" : "nil"))
    ));
  })());
}

/**
 * ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
 * renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
 * with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
 * Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
 * comments, and malformed inputs) for reader-parity testing.
 */
function xarRcSnippets() {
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

/** Check that two parsed ASTs are structurally equal and format identically via `format-program`. */
function xarRcSame(a, b) {
  return (al_equal(a, b) && al_equal(formatProgram(a), formatProgram(b)));
}

/**
 * Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
 * yields the exact adapted AST.
 */
/** @caps !try */
function xarRcCheck(txt) {
  const b = xaTry(
    (() => {
      return parseLisp(txt);
    })
  );
  const m = xarParseLisp(txt);
  if (al_eq(al_at(b, 0n), sym("ok"))) {
    if ((head(m) === null)) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xarRcSame(xarVl(al_at(b, 1n)), tail(m)))) {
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

/**
 * Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
 * mismatch or nil.
 */
/** @caps !try */
function xarRcCheckAll(items, i) {
  if ((items === null)) {
    return null;
  } else {
    const e = xarRcCheck(head(items));
    if ((e === null)) {
      return xarRcCheckAll(tail(items), al_wrap((i + 1n)));
    } else {
      return ("snippet " + String(i) + ": " + e);
    }
  }
}

/** Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory. */
/** @caps !fs-ro */
function xarRcCorpusPath() {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** names defined by "def NAME(" lines of a python rendering */
/** @param {string} py @param {bigint} i @param {bigint} n @param {XarStrList} acc @returns {XarStrList} */
function xarRcPyDefNames(py, i, n, acc) {
  const p = stringFind(py, "\ndef ", i);
  if ((p < 0n)) {
    return reverse(acc);
  } else {
    const q = stringFind(py, "(", al_wrap((p + 5n)));
    if ((q < 0n)) {
      return reverse(acc);
    } else {
      return xarRcPyDefNames(py, q, n, cons(al_sub(py, al_wrap((p + 5n)), q), acc));
    }
  }
}

/** Return true when all rendered Python `def` names in a list are pairwise distinct. */
/** @param {XarStrList} names @param {XarStrSet} seen @returns {boolean} */
function xarRcDistinctP(names, seen) {
  if ((names === null)) {
    return true;
  } else if (seen.has(head(names))) {
    return null;
  } else {
    return xarRcDistinctP(tail(names), mapPut(seen, head(names), true));
  }
}

/**
 * Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
 * `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
 */
/** @caps (!io !fs !exec !try) */
function xarStReaderParity(td) {
  const e1 = xarRcCheckAll(xarRcSnippets(), 0n);
  const cp = xarRcCorpusPath();
  const src = ((cp === null) ? null : readFile(cp));
  const e2 = ((src === null) ? null : xarRcCheck(src));
  const pres = ((src === null) ? cons(true, null) : xarParseLisp(src));
  const forms = tail(pres);
  const clashSrc = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n";
  const cres = xarParseLisp(clashSrc);
  if ((cp === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  } else {
    print((((e2 === null) ? "[PASS] " : "[FAIL] ") + "reader-corpus " + cp + ((e2 === null) ? "" : (": " + e2))));
  }
  const ok1 = al_bool((e1 === null));
  const ok2 = al_bool((e2 === null));
  print(((al_truthy(ok1) ? "[PASS] " : "[FAIL] ") + "reader-snippets" + (al_truthy(ok1) ? "" : (": " + e1))));
  const [cpy, _a, _b, _c, _d] = xarRenderProgram(tail(cres), "py", null);
  const names = xarRcPyDefNames(("\n" + cpy), 0n, al_len(cpy), null);
  const ok3 = ((al_len(names) === 5n) ? xarRcDistinctP(names, new Map()) : null);
  print(((al_truthy(ok3) ? "[PASS] " : "[FAIL] ") + "mangled-names-distinct (|a b| a_b |a-b| |a;b|): " + formatSexp(names)));
  if ((src === null)) {
    return (al_truthy(ok1) ? ok3 : null);
  } else {
    const [py, _a1, _b1, _c1, _d1] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgram(forms, "rust", null);
    const cmp = xarCompactSrcRewrite(src, forms);
    const cmpAst = xarParseLisp(cmp);
    const ok4 = (al_truthy(head(cmpAst)) ? xarRcSame(tail(cmpAst), forms) : null);
    const pyp = xarPathJoin(td, "rc.py");
    const jsp = xarPathJoin(td, "rc.js");
    writeFile(pyp, py);
    writeFile(jsp, js);
    const [pyOk, pyErr] = xarValidatePy(pyp);
    const [jsOk, jsErr] = xarValidateJs(jsp);
    const all = (
      al_truthy(ok1)
        ? (
          al_truthy(ok2)
            ? (
              al_truthy(ok3)
                ? (
                  al_truthy(ok4)
                    ? (
                      al_truthy(pyOk)
                        ? (
                          al_truthy(jsOk)
                            ? (
                              al_truthy(xarStrContainsP(py, "sym(\";\")"))
                                ? (
                                  al_truthy(xarStrContainsP(py, "sym(\"a b\")"))
                                    ? (
                                      al_truthy(xarStrContainsP(py, "(x + 1000)"))
                                        ? (
                                          al_truthy(xarStrContainsP(js, "(x + 1000n)"))
                                            ? (al_truthy(xarStrContainsP(rs, "(x + 1000)")) ? xarStrContainsP(ts, "(x + 1000n)") : null)
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    xarSafeUnlink(pyp);
    xarSafeUnlink(jsp);
    return xarStReport("reader-render-corpus", all, (
      al_truthy(all)
        ? "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept"
        : ("compact=" + (al_truthy(ok4) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr + "\n" + py)
    ));
  }
}

/**
 * Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
 * Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
 */
/** @param {string} src @caps !io */
function xarStRenderPy(src) {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return cons(null, tail(pres));
  } else {
    const [py, _a, _b, _c, _d] = xarRenderProgram(tail(pres), "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(tail(pres), "js", null);
    const [rs, _a3, _b3, _c3, _d3] = xarRenderProgram(tail(pres), "rust", null);
    return cons(true, [py, js, rs]);
  }
}

/**
 * Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
 * compare stdout against expected output.
 */
/** @caps (!io !fs !exec) */
function xarStRunPy(td, label, py, tail_2, want) {
  const pyb = xarWhichCached("python3", td);
  if (al_equal(pyb, "")) {
    xarSkip("python3", label, (td + "/x"));
    return true;
  } else {
    const r = sysExec([pyb, "-"], (py + "\n" + tail_2 + "\n"));
    return (al_bool((head(r) === 0n)) && al_equal(xarTrim(head(tail(r))), want));
  }
}

/**
 * Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
 * literals, and non-UTF-8 byte escaping across Py/JS/Rust.
 */
/** @caps (!io !fs !exec) */
function xarStFix3(td) {
  const r1 = xarStRenderPy(("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n" + "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"));
  const r2 = xarStRenderPy(("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n" + "(def q () 'a)\n" + "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"));
  const r3 = xarStRenderPy("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n");
  const r4 = xarStRenderPy(("(def main () (len \"a" + bytesByte(255n) + "b" + bytesByte(128n) + "\"))\n(def u () \"caf" + bytesByte(195n) + bytesByte(169n) + "\")\n"));
  const ok1 = (
    al_truthy(head(r1))
      ? (
        (!(al_truthy(xarStrContainsP(head(tail(r1)), "a.b"))))
          ? (
            (!(al_truthy(xarStrContainsP(head(tail(r1)), "c.d"))))
              ? (
                (!(al_truthy(xarStrContainsP(nth(2n, r1), "a.b"))))
                  ? (
                    (!(al_truthy(xarStrContainsP(nth(3n, r1), "a::b"))))
                      ? xarStRunPy(td, "slash-binders python execution", head(tail(r1)), "print(main())", "[6, 3, 100]")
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
  const ok2 = (
    al_truthy(head(r2))
      ? (
        al_truthy(xarStrContainsP(head(tail(r2)), "sym_2(1)"))
          ? (
            (!(al_truthy(xarStrContainsP(head(tail(r2)), "string_to_symbol"))))
              ? (
                al_truthy(xarStrContainsP(head(tail(r2)), "return sym(\"a\")"))
                  ? (
                    al_truthy(xarStrContainsP(nth(2n, r2), "len_2(2n)"))
                      ? (
                        al_truthy(xarStrContainsP(nth(3n, r2), "len_2(2)"))
                          ? (
                            (!(al_truthy(xarStrContainsP(head(tail(r2)), "al_len"))))
                              ? xarStRunPy(td, "shadowed-builtins python execution", head(tail(r2)), "sym = lambda s: s\nprint(main())", "73")
                              : null
                          )
                          : null
                      )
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
  const ok3 = (
    al_truthy(head(r3))
      ? (
        al_truthy(xarStrContainsP(head(tail(r3)), "float('inf')"))
          ? (
            al_truthy(xarStrContainsP(nth(2n, r3), "Infinity"))
              ? (
                al_truthy(xarStrContainsP(nth(3n, r3), "f64::INFINITY"))
                  ? (
                    al_truthy(xarStrContainsP(nth(3n, r3), "f64::NEG_INFINITY"))
                      ? (
                        (!(al_truthy(xarStrContainsP(head(tail(r3)), "case inf:"))))
                          ? (
                            (!(al_truthy(xarStrContainsP(nth(3n, r3), "inf =>"))))
                              ? xarStRunPy(td, "inf-literals python execution", head(tail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]")
                              : null
                          )
                          : null
                      )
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
  const ok4 = (
    al_truthy(head(r4))
      ? (
        al_truthy(xarStrContainsP(head(tail(r4)), "\\udcff"))
          ? (
            al_truthy(xarStrContainsP(head(tail(r4)), "\\udc80"))
              ? (
                al_truthy(xarStrContainsP(head(tail(r4)), ("caf" + bytesByte(195n) + bytesByte(169n))))
                  ? (
                    al_truthy(xarStrContainsP(nth(2n, r4), "\\udcff"))
                      ? (
                        al_truthy(xarStrContainsP(nth(3n, r4), "\\u{FFFD}"))
                          ? xarStRunPy(td, "non-utf8-bytes python execution", head(tail(r4)), "print(main())", "4")
                          : null
                      )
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
  const ok = (al_truthy(ok1) ? (al_truthy(ok2) ? (al_truthy(ok3) ? ok4 : null) : null) : null);
  return xarStReport("fix3-slash-shadow-inf-bytes", ok, (
    al_truthy(ok)
      ? "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes"
      : ("slash=" + (al_truthy(ok1) ? "t" : "nil") + " shadow=" + (al_truthy(ok2) ? "t" : "nil") + " inf=" + (al_truthy(ok3) ? "t" : "nil") + " bytes=" + (al_truthy(ok4) ? "t" : "nil"))
  ));
}

/**
 * Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
 * The rendered code is executed under python3 / node and compared with what Alien itself returns.
 */
/** @caps (!io !fs !exec) */
function xarStSymCase(td) {
  const src = ("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n" + "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n" + "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n" + "(def cs (x) (case x (a 1) (b 2) (else 3)))\n" + "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n" + "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n" + "(def ints () (list (int \"" + bytesByte(11n) + "12\") (int \"" + bytesByte(12n) + "12\") (int \"" + bytesByte(0n) + "12\") " + "(int \"12" + bytesByte(0n) + "5\") (int \" " + bytesByte(11n) + "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n");
  const want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1";
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("symbol-case-keys", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgram(forms, "rust", null);
    const pyb = xarWhichCached("python3", td);
    const nodeb = xarWhichCached("node", td);
    const pr = (
      al_equal(pyb, "")
        ? (() => {
          xarSkip("python3", "symbol-case-keys python execution", (td + "/x"));
          return [0n, want, ""];
        })()
        : sysExec([pyb, "-"], (py + "\nprint(\",\".join(map(str, main())))\n"))
    );
    const jr = (
      al_equal(nodeb, "")
        ? (() => {
          xarSkip("node", "symbol-case-keys javascript execution", (td + "/x"));
          return [0n, (want + " 0,0,0,12,0,-7,5,0"), ""];
        })()
        : sysExec(
          [nodeb, "-"],
          (js + "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")
        )
    );
    const ok = (
      (head(pr) === 0n)
        ? (
          al_equal(xarTrim(head(tail(pr))), want)
            ? (
              (head(jr) === 0n)
                ? (
                  al_equal(xarTrim(head(tail(jr))), (want + " 0,0,0,12,0,-7,5,0"))
                    ? (
                      al_truthy(xarStrContainsP(ts, "const sym = (s: string): symbol => Symbol.for(s)"))
                        ? (
                          al_truthy(xarStrContainsP(ts, "case sym(\"a\"):"))
                            ? (
                              al_truthy(xarStrContainsP(rs, "== sym(\"a\")"))
                                ? al_bool((!(al_truthy(xarStrContainsP(rs, "const sym")))))
                                : null
                            )
                            : null
                        )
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
    return xarStReport("symbol-case-keys", ok, (
      al_truthy(ok)
        ? "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)"
        : ("py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
    ));
  }
}

/** Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust. */
/** @caps (!io !fs !exec) */
function xarStDocblocks(td) {
  const src = (";;; FILE-HEADER-MUST-NOT-ATTACH\n" + ";;; Second file header line\n" + "\n" + ";;; ========\n" + ";; --------\n" + ";; Core math module.\r\n" + "(module doc.math\n" + "  (export Box make-box Val ok-p add-safe)\n" + "  ;; Tagged value ADT.\n" + "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n" + "  (struct Box (x i64))\n" + "\n" + "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n" + "  ;;\n" + "  ;;   - preserves extra leading space\n" + "  (def add-safe ((x i64) (y i64)) -> i64\n" + "    (+ x y)))\n" + "\n" + "(import doc.math :as dm)\n" + "\n" + ";; Private helper after elided inline import.\n" + "(def- helper-double ((n i64)) -> i64\n" + "  (dm/add-safe n n))\n" + "\n" + ";;; ========\n" + ";;; SECTION-BANNER-MUST-NOT-ATTACH\n" + ";;; ========\n" + "(def no-doc-after-divider ((n i64)) -> i64 n)\n" + "\n" + ";; Pipe-escaped function docblock.\n" + "(def |pipe-fn| ((x i64)) -> i64 x)\n" + "\n" + ";; Macro docblock.\n" + "(defmacro id-mac (x) x)\n");
  return xarWithParsed("docblocks", forms, src, (() => {
    const [pyOut, _d1, _s1, _i1, _l1] = xarRenderProgramSrc(src, forms, "py", null);
    const [jsOut, _d2, _s2, _i2, _l2] = xarRenderProgramSrc(src, forms, "js", null);
    const [tsOut, _d3, _s3, _i3, _l3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rsOut, _d4, _s4, _i4, _l4] = xarRenderProgramSrc(src, forms, "rust", null);
    const [goOut, _dg, _sg, _ig, _lg] = xarRenderProgramSrc(src, forms, "go", null);
    const [erlOut, _de, _se, _ie, _le] = xarRenderProgramSrc(src, forms, "erl", null);
    const [pyAnn, _d5, _s5, _i5, _l5] = xarRenderProgramSrc(src, forms, "py", true);
    const [jsAnn, _d6, _s6, _i6, _l6] = xarRenderProgramSrc(src, forms, "js", true);
    const [rsAnn, _d7, _s7, _i7, _l7] = xarRenderProgramSrc(src, forms, "rust", true);
    return xarWithPyJsCheck(td, "doc", pyOut, jsOut, pyOk, pyErr, jsOk, jsErr, xarWithPyJsCheck(td, "docann", pyAnn, jsAnn, pyaOk, pyaErr, jsaOk, jsaErr, (() => {
      const pyChk = (
        al_truthy(xarHasAll(pyOut, "# Core math module.\n# module doc.math", "# Tagged value ADT.\n", "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n", "# Private helper after elided inline import.\n# local\ndef helper_double", "# Pipe-escaped function docblock.\n", "# Macro docblock.\n"))
          ? (
            al_truthy(xarHasAll(pyAnn, "# Alien: ", "# Private helper after elided inline import."))
              ? (
                al_bool((!(al_truthy(xarStrContainsP(pyOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(pyOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(pyOut, "TRAILING-MUST-NOT-ATTACH"))))) &&
                    (
                      al_bool((!(al_truthy(xarStrContainsP(pyOut, "========"))))) &&
                      (
                        al_bool((!(al_truthy(xarStrContainsP(pyOut, "--------"))))) &&
                        al_bool((!(al_truthy(xarStrContainsP(pyOut, "\r")))))
                      )
                    )
                  )
                )
              )
              : null
          )
          : null
      );
      const jsChk = (
        al_truthy(xarHasAll(jsOut, "/** Core math module. */\n// module doc.math", "/** Tagged value ADT. */\n", "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n", "/** Private helper after elided inline import. */\n// local\n", "/** Macro docblock. */\n"))
          ? (
            al_truthy(xarHasAll(jsAnn, "// Alien: ", "/** Private helper after elided inline import. */"))
              ? (
                al_bool((!(al_truthy(xarStrContainsP(jsOut, "*/ alert(1)"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(jsOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(jsOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
                    (
                      al_bool((!(al_truthy(xarStrContainsP(jsOut, "TRAILING-MUST-NOT-ATTACH"))))) &&
                      al_bool((!(al_truthy(xarStrContainsP(jsOut, "========")))))
                    )
                  )
                )
              )
              : null
          )
          : null
      );
      const tsChk = (
        al_truthy(xarHasAll(tsOut, "/** Core math module. */\nexport namespace doc.math", "  /** Tagged value ADT. */\n", "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n", "/** Private helper after elided inline import. */\n"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(tsOut, "*/ alert(1)"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(tsOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
              (
                al_bool((!(al_truthy(xarStrContainsP(tsOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
                al_bool((!(al_truthy(xarStrContainsP(tsOut, "TRAILING-MUST-NOT-ATTACH")))))
              )
            )
          )
          : null
      );
      const rsChk = (
        al_truthy(xarHasAll(rsOut, "/// Core math module.\npub mod doc {", "        /// Tagged value ADT.\n", "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe", "/// Private helper after elided inline import.\n// local\nfn helper_double", "/// Macro docblock.\n"))
          ? (
            al_truthy(xarHasAll(rsAnn, "// Alien: ", "/// Private helper after elided inline import."))
              ? (
                al_bool((!(al_truthy(xarStrContainsP(rsOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(rsOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(rsOut, "TRAILING-MUST-NOT-ATTACH"))))) &&
                    al_bool((!(al_truthy(xarStrContainsP(rsOut, "========")))))
                  )
                )
              )
              : null
          )
          : null
      );
      const goChk = (
        al_truthy(xarHasAll(goOut, "// Core math module.\n// module doc.math", "// Pipe-escaped function docblock.\nfunc pipeFn", "// Private helper after elided inline import.\n// local\nfunc helperDouble"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(goOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(goOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
              al_bool((!(al_truthy(xarStrContainsP(goOut, "TRAILING-MUST-NOT-ATTACH")))))
            )
          )
          : null
      );
      const erlChk = (
        al_truthy(xarHasAll(erlOut, "%% Core math module.\n% module doc.math", "%% Pipe-escaped function docblock.\n% -spec pipe_fn(", "%% Private helper after elided inline import.\n% local\n"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(erlOut, "FILE-HEADER-MUST-NOT-ATTACH"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(erlOut, "SECTION-BANNER-MUST-NOT-ATTACH"))))) &&
              al_bool((!(al_truthy(xarStrContainsP(erlOut, "TRAILING-MUST-NOT-ATTACH")))))
            )
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyaOk)
                  ? (
                    al_truthy(jsaOk)
                      ? (
                        al_truthy(pyChk)
                          ? (
                            al_truthy(jsChk)
                              ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? (al_truthy(goChk) ? erlChk : null) : null) : null)
                              : null
                          )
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
      return xarStReport("docblocks", ok, (
        al_truthy(ok)
          ? "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " pya_ok=" + xarOkstr(pyaOk, pyaErr) + " jsa_ok=" + xarOkstr(jsaOk, jsaErr) + " py_chk=" + (al_truthy(pyChk) ? "t" : "nil") + " js_chk=" + (al_truthy(jsChk) ? "t" : "nil") + " ts_chk=" + (al_truthy(tsChk) ? "t" : "nil") + " rs_chk=" + (al_truthy(rsChk) ? "t" : "nil") + " go_chk=" + (al_truthy(goChk) ? "t" : "nil") + " erl_chk=" + (al_truthy(erlChk) ? "t" : "nil") + " py_err=" + pyErr + " js_err=" + jsErr)
      ));
    })()));
  })());
}

/** Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it. */
/** @caps (!io !fs !exec) */
function xarStGoCheckOne(td, stem, srcGo) {
  const gp = xarPathJoin(td, (stem + ".go"));
  writeFile(gp, srcGo);
  const [ok, err] = xarValidateGo(gp);
  xarSafeUnlink(gp);
  return [ok, err];
}

/** Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`. */
/** @caps (!io !fs !exec) */
function xarStGo(td) {
  const normOk = (
    al_equal(xarNormLang("go"), "go") &&
    (al_equal(xarNormLang("golang"), "go") && al_equal(xarNormLang("GoLang"), "go"))
  );
  const richSrc = (";;; ============================================================================\n" + ";;; Section 1: Should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Injective mangling + Go keywords + literals + actors.\n" + "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n" + "  (+ type func range select))\n" + "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n" + "  (let* ((big 1000000000000000000000000000000)\n" + "         (inf 1e999)\n" + "         (ninf -1e999)\n" + "         (nan (f64/ (f64 0) (f64 0)))\n" + "         (raw \"a\\nb\\t\\\"" + bytesByte(255n) + bytesByte(128n) + "caf" + bytesByte(195n) + bytesByte(169n) + "\")\n" + "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         (res (adt/unwrap-pos opt 0))\n" + "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n" + "         (rm (recv-match\n" + "               ((or 'ping 'pong) 1)\n" + "               ((:after 100) 0))))\n" + "    (with-arena\n" + "      (catch-return\n" + "        (if (> res 0)\n" + "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n" + "          (foo-bar 1 2 3 4))))))\n" + "(def punct-arg (|-|) (+ |-| 1))\n");
  const pres1 = xarParseLisp(xarStSyntheticSrc());
  const pres2 = xarParseLisp(richSrc);
  if (((head(pres1) === null) || (head(pres2) === null))) {
    return xarStReport("go-renderer", null, "failed to parse go self-test sources");
  } else {
    const [goSyn, _d1, _s1, _e1, _l1] = xarRenderProgram(tail(pres1), "go", true);
    const [goRich, _d2, _s2, _e2, _l2] = xarRenderProgramSrc(richSrc, tail(pres2), "go", null);
    const [goRichAnn, _d3, _s3, _e3, _l3] = xarRenderProgramSrc(richSrc, tail(pres2), "go", true);
    const [ok1, err1] = xarStGoCheckOne(td, "go_syn", goSyn);
    const [ok2, err2] = xarStGoCheckOne(td, "go_rich", goRich);
    const [ok3, err3] = xarStGoCheckOne(td, "go_rich_ann", goRichAnn);
    const synChk = xarHasAll(goSyn, "// [Alien pure view (go)", "package alien", "// Alien: ", "type Pt struct", "func makePt(", "switch ", "alSym(", "alWrap(");
    const richChk = (
      al_truthy(xarHasAll(goRich, "type AdtCore__Option[A any] interface", "type AdtCore__None[A any] struct{}", "type AdtCore__Some[A any] struct", "type AdtCore__Result[Ok any, Err any] interface", "\tVal Ok\n", "\tMsg Err\n", "type AdtCore__Box[A any] struct", "func adt_core__whenOk(c any, body ...any)", "func fooBar(", "func foo_bar(", "type_ int64", "func_ int64", "range_ int64", "select_ int64", "alBigInt(\"1000000000000000000000000000000\")", "alInf(1)", "alInf(-1)", "\\xff\\x80", "alAssert(", "// decreases: ", "// !caps: !actors", "alFuture(", "alRecvTimeout(", "alCatchReturn(", "alQuasiquote(", "_, ok := __xar_m.(AdtCore__None)", "_, ok := __xar_m.(AdtCore__Some)", "if r := recover(); r != nil"))
        ? (
          al_bool((!(al_truthy(xarStrContainsP(goRich, "alIsStruct"))))) &&
          (
            al_bool((!(al_truthy(xarStrContainsP(goRich, "func punctArg(_ "))))) &&
            al_bool((!(al_truthy(xarStrContainsP(goRich, "import \"")))))
          )
        )
        : null
    );
    const docChk = (
      al_truthy(xarHasAll(goRich, "// Core ADT module.\n// module adt.core\n", "// Generic option sum type.\ntype AdtCore__Option", "// Boxed value struct.\ntype AdtCore__Box", "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos", "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"))
        ? (
          (!(al_truthy(xarStrContainsP(goRich, "Should NOT attach"))))
            ? (
              (!(al_truthy(xarStrContainsP(goRich, "Detached comment"))))
                ? xarHasAll(goRichAnn, "// Alien: ", "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar")
                : null
            )
            : null
        )
        : null
    );
    const ok = (
      al_truthy(normOk)
        ? (
          al_truthy(ok1)
            ? (
              al_truthy(ok2)
                ? (al_truthy(ok3) ? (al_truthy(synChk) ? (al_truthy(richChk) ? docChk : null) : null) : null)
                : null
            )
            : null
        )
        : null
    );
    return xarStReport("go-renderer", ok, (
      al_truthy(ok)
        ? ("gofmt=" + xarOkstr(ok1, err1) + "/" + xarOkstr(ok2, err2) + "/" + xarOkstr(ok3, err3) + ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok")
        : ("norm=" + (al_truthy(normOk) ? "t" : "nil") + " ok1=" + xarOkstr(ok1, err1) + " ok2=" + xarOkstr(ok2, err2) + " ok3=" + xarOkstr(ok3, err3) + " syn=" + (al_truthy(synChk) ? "t" : "nil") + " rich=" + (al_truthy(richChk) ? "t" : "nil") + " doc=" + (al_truthy(docChk) ? "t" : "nil") + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)
    ));
  }
}

/** Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`. */
/** @caps (!io !fs !exec) */
function xarStErl(td) {
  const src = (";;; ============================================================================\n" + ";;; Section 1: Erlang self-test\n" + ";;; ============================================================================\n" + "\n" + ";; Detached comment followed by blank line must NOT attach.\n" + "\n" + ";; Option ADT for testing tagged tuples.\n" + "(data (Option a) (None) (Some (val a)))\n" + ";; Point record.\n" + "(defstruct pt x y)\n" + ";; Helper with shadowed let* bindings.\n" + "(def- helper-inc ((x i64))\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + ";; Actor demo with spawn, send, recv-match, and timeout.\n" + "(def actor-demo ((opt (Option i64))) !actors\n" + "  (let* ((me (self))\n" + "         (_p (spawn helper-inc (list 5)))\n" + "         (_s (send me (Some 42)))\n" + "         (v (match opt\n" + "              (None 0)\n" + "              ((Some n) :when (> n 0) n)\n" + "              ((Some _) 0)))\n" + "         (r (recv-match\n" + "              ((Some m) :when (> m 0) m)\n" + "              ((:after 100) nil))))\n" + "    (if (and r (> v 0))\n" + "      (+ r v 1000000000000000000000000000000)\n" + "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n" + "(def foo-bar (x) x)\n" + "(def foo_bar (x) (+ x 1))\n" + "(def case (after) (if after 1 2))\n" + "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n" + "(def under-arg (__) (+ __ 1))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("erlang-renderer", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [out, df, st, ef, _lines] = xarRenderProgramSrc(src, forms, "erl", null);
    const [outAnn, _df2, _st2, _ef2, _l2] = xarRenderProgramSrc(src, forms, "erl", true);
    const [outNodoc, _df3, _st3, _ef3, _l3] = xarRenderProgram(forms, "erl", null);
    const ep = xarPathJoin(td, "alien_mod.erl");
    writeFile(ep, out);
    const [erlcOk, erlcErr] = xarValidateErl(ep, td);
    xarSafeUnlink(ep);
    xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
    const okHdr = xarHasAll(out, "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]", "-module(alien_mod).", "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1]).");
    const okNoPriv = al_bool((!(al_truthy(xarStrContainsP(out, "helper_inc/1")))));
    const okStructs = xarHasAll(out, "-record(pt, {x, y}).", "%% -type option(A) :: {none} | {some, A}.", "make_pt(X, Y) -> #pt{x = X, y = Y}.");
    const okShadow = xarHasAll(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))");
    const okActors = xarHasAll(out, "self()", "spawn(fun() -> helper_inc(5) end)", "(Me ! {some, 42})", "receive", "{some, M} when (M > 0) -> M", "after 100 ->");
    const okExprs = (
      al_truthy(xarHasAll(out, "case ", "true -> ", "false -> ", "1000000000000000000000000000000", "al_vec([1, 2])", "#{k => 1}", "al_wrap(", "al_truthy(", "case_(After) ->", "when ((X =/= nil) andalso (X =/= false)) -> 1", "when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2", "under_arg(_V) ->"))
        ? (
          al_bool((!(al_truthy(xarStrContainsP(out, "when al_truthy("))))) &&
          (
            al_bool((!(al_truthy(xarStrContainsP(out, "when (al_truthy("))))) &&
            al_bool((!(al_truthy(xarStrContainsP(out, "under_arg(_)")))))
          )
        )
        : null
    );
    const okNoUnusedHelpers = al_bool((!(al_truthy(xarStrContainsP(out, "al_div(")))));
    const okDocs = (
      al_truthy(xarHasAll(out, "%% Option ADT for testing tagged tuples.\n%% -type option(A)", "%% Point record.\n-record(pt, {x, y}).", "%% Helper with shadowed let* bindings.\n% local\n", "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors"))
        ? (
          (!(al_truthy(xarStrContainsP(out, "Detached comment"))))
            ? (
              (!(al_truthy(xarStrContainsP(out, "Section 1: Erlang self-test"))))
                ? (
                  al_truthy(xarHasAll(outAnn, "% Alien: (def actor-demo", "%% Actor demo with spawn"))
                    ? (
                      (!(al_truthy(xarStrContainsP(outNodoc, "%% Actor demo with spawn"))))
                        ? xarStrContainsP(outNodoc, "-module(alien_mod).")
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
    const okCounts = (al_bool((df === 7n)) && (al_bool((st === 2n)) && al_bool((ef === 1n))));
    const ok = (
      al_truthy(erlcOk)
        ? (
          al_truthy(okHdr)
            ? (
              al_truthy(okNoPriv)
                ? (
                  al_truthy(okStructs)
                    ? (
                      al_truthy(okShadow)
                        ? (
                          al_truthy(okActors)
                            ? (
                              al_truthy(okExprs)
                                ? (al_truthy(okNoUnusedHelpers) ? (al_truthy(okDocs) ? okCounts : null) : null)
                                : null
                            )
                            : null
                        )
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
    return xarStReport("erlang-renderer", ok, (
      al_truthy(ok)
        ? ("erlc=" + xarOkstr(erlcOk, erlcErr) + " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok")
        : ("erlc=" + xarOkstr(erlcOk, erlcErr) + " err=" + xarTrim(erlcErr) + " hdr=" + String(okHdr) + " nopriv=" + String(okNoPriv) + " structs=" + String(okStructs) + " shadow=" + String(okShadow) + " actors=" + String(okActors) + " exprs=" + String(okExprs) + " unused=" + String(okNoUnusedHelpers) + " docs=" + String(okDocs) + " counts=" + String(okCounts))
    ));
  }
}

/** Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed. */
/** @param {string} src @returns {boolean} */
function xarStCompactShadowKeptP(src) {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return null;
  } else {
    const forms = tail(pres);
    const [cmp, _a, _b, _c, _d] = xarRenderCompact(forms, "", null);
    const [cs, _e, _f, _g, _h] = xarRenderCompactSrc(src, forms, null);
    return (al_truthy(xarStrContainsP(cmp, "(map-get-or m")) ? xarStrContainsP(cs, "(map-get-or m") : null);
  }
}

/**
 * Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
 * container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
 * and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
 */
/** @caps (!io !fs !exec) */
function xarStContainersAndHelpers(td) {
  const src = ("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n" + "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n" + "  (let* (((u (!vec i64)) v)\n" + "         (a (map-get-or m \"a\" 99))\n" + "         (b (get-or m \"nilk\" 99))\n" + "         (c (map-get-or m \"missing\" 7))\n" + "         (d (vec-get-or u -1 -1))\n" + "         (e (vec-get-or u 9 -5))\n" + "         (f (pvec-get-or p 0 -2))\n" + "         (g (pvec-get-or p -9 -3))\n" + "         (h (list-head-or xs 11))\n" + "         (k (list-head-or nil 13)))\n" + "    (list a b c d e f g h k)))\n" + "(def parse-demo ((s str)) (try-parse-lisp s))\n" + "(def run-demo ()\n" + "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("containers-and-helpers", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a1, _b1, _c1, _d1] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgram(forms, "rust", null);
    const [goOut, _a5, _b5, _c5, _d5] = xarRenderProgram(forms, "go", null);
    const [erlOut, _a6, _b6, _c6, _d6] = xarRenderProgram(forms, "erl", null);
    const [cmp, _a7, _b7, _c7, _d7] = xarRenderCompact(forms, "", null);
    const gp = xarPathJoin(td, "ct_helpers.go");
    const ep = xarPathJoin(td, "alien_mod.erl");
    writeFile(gp, goOut);
    writeFile(ep, erlOut);
    const [goFmtOk, goFmtErr] = xarValidateGo(gp);
    const [erlcOk, erlcErr] = xarValidateErl(ep, td);
    xarSafeUnlink(gp);
    xarSafeUnlink(ep);
    xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
    const pyb = xarWhichCached("python3", td);
    const nodeb = xarWhichCached("node", td);
    const pyWant = "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
    const jsWant = "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
    const pyDrv = (py + "\ndef _chk(fn):\n" + "    try:\n" + "        fn()\n" + "        return 'bad'\n" + "    except TypeError:\n" + "        return 'ok'\n" + "print(\",\".join(map(str, run_demo()))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))" + " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))" + " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))" + " + '|' + _chk(lambda: al_list_head_or('abc', -1))" + " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n");
    const jsDrv = (js + "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n" + "console.log(runDemo().map(String).join(',')" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))" + " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))" + " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))" + " + '|' + _chk(() => al_list_head_or('abc', -1n))" + " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n");
    const pr = (
      al_equal(pyb, "")
        ? (() => {
          xarSkip("python3", "containers-and-helpers python", (td + "/x"));
          return [0n, pyWant, ""];
        })()
        : sysExec([pyb, "-"], pyDrv)
    );
    const jr = (
      al_equal(nodeb, "")
        ? (() => {
          xarSkip("node", "containers-and-helpers node", (td + "/x"));
          return [0n, jsWant, ""];
        })()
        : sysExec([nodeb, "-"], jsDrv)
    );
    const pyOk = (
      (head(pr) === 0n)
        ? (
          al_equal(xarTrim(head(tail(pr))), pyWant)
            ? xarHasAll(py, "pv: list[int]", "uv: list[str]", "um: dict[str, int]", "pr: tuple[str, int]", "u: list[int] = v  # !unique", "try_parse_lisp(s)")
            : null
        )
        : null
    );
    const jsOk = (
      (head(jr) === 0n)
        ? (al_equal(xarTrim(head(tail(jr))), jsWant) ? xarStrContainsP(js, "tryParseLisp(s)") : null)
        : null
    );
    const tsOk = xarHasAll(ts, "pv: readonly bigint[]", "uv: readonly string[]", "um: ReadonlyMap<string, bigint>", "pr: [string, bigint]", "nested: readonly (readonly bigint[])[]", "const u: readonly bigint[] = v; // !unique", "al_map_get_or", "al_vec_get_or", "al_list_head_or");
    const rsOk = xarHasAll(rs, "pv: Vec<i64>", "uv: Vec<String>", "um: HashMap<String, i64>", "pr: (String, i64)", "let u: Vec<i64> = v; // !unique", "try_parse_lisp(s)");
    const goOk = (
      al_truthy(goFmtOk)
        ? xarHasAll(goOut, "Pv []int64", "Uv []string", "Um map[string]int64", "Nested [][]int64", "alMapGetOr(", "alVecGetOr(", "alListHeadOr(", "tryParseLisp(s)")
        : null
    );
    const erlOk = (
      al_truthy(erlcOk)
        ? xarHasAll(erlOut, "list(integer())", "#{string() => integer()}", "al_map_get_or(", "al_vec_get_or(", "al_list_head_or(", "al_try_parse_lisp(S)")
        : null
    );
    const cmpRe = xarParseLisp(cmp);
    const shOk = (
      al_truthy(xarStCompactShadowKeptP("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n"))
        ? (
          al_truthy(xarStCompactShadowKeptP("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n"))
            ? (
              al_truthy(xarStCompactShadowKeptP("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n"))
                ? xarStCompactShadowKeptP("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n")
                : null
            )
            : null
        )
        : null
    );
    const cmpOk = (
      (!(head(cmpRe) === null))
        ? (
          al_truthy(xarHasAll(cmp, "(pvec i64)", "(!vec i64)", "(!map str i64)", "(get-or m", "(vec-get-or u", "(pvec-get-or p", "(list-head-or xs", "(try-parse-lisp s)"))
            ? shOk
            : null
        )
        : null
    );
    const ok = (
      al_truthy(pyOk)
        ? (
          al_truthy(jsOk)
            ? (
              al_truthy(tsOk)
                ? (al_truthy(rsOk) ? (al_truthy(goOk) ? (al_truthy(erlOk) ? cmpOk : null) : null) : null)
                : null
            )
            : null
        )
        : null
    );
    return xarStReport("containers-and-helpers", ok, (
      al_truthy(ok)
        ? "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok"
        : ("py=" + String(pyOk) + ":" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + String(jsOk) + ":" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " ts=" + String(tsOk) + " rs=" + String(rsOk) + " go=" + String(goOk) + ":" + goFmtErr + " erl=" + String(erlOk) + ":" + erlcErr + " cmp=" + String(cmpOk) + " sh=" + String(shOk))
    ));
  }
}

/** R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback. */
/** @caps (!io !fs !exec) */
function xarStR410Match(td) {
  const src = ("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n" + "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n" + "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n" + "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n" + "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n" + "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("r4-10-match-or-cons-rust", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgram(forms, "rust", null);
    return xarWithPyJsCheck(td, "r410", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pyWant = "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope";
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "r4-10 python execution", (td + "/x"));
            return [0n, pyWant, ""];
          })()
          : sysExec(
            [pyb, "-"],
            (py + "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), " + "fexpr(A(10, 3)), fexpr(B(3, 10)), " + "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")
          )
      );
      const jsWant = "7,7,7,0,8,8";
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "r4-10 node execution", (td + "/x"));
            return [0n, jsWant, ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), " + "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")
          )
      );
      const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
      const rsOk = (
        al_truthy(xarHasAll(rs, "E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(rs, "y_2"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(rs, "x_2"))))) &&
              (
                al_bool((!(al_truthy(xarStrContainsP(rs, "==="))))) &&
                al_bool((!(al_truthy(xarStrContainsP(rs, "null")))))
              )
            )
          )
          : null
      );
      const tsOk = xarHasAll(ts, "const x = __xar_m.x;", "const y = __xar_m.y;");
      const pyTxt = (
        al_truthy(xarHasAll(py, "case A(x, y) | B(y, x):", "case [a, b, *rest]:"))
          ? al_bool((!(al_truthy(xarStrContainsP(py, "*[")))))
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyRun)
                  ? (al_truthy(jsRun) ? (al_truthy(rsOk) ? (al_truthy(tsOk) ? pyTxt : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("r4-10-match-or-cons-rust", ok, (
        al_truthy(ok)
          ? "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_run=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js_run=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " rs=" + (al_truthy(rsOk) ? "t" : "nil") + " ts=" + (al_truthy(tsOk) ? "t" : "nil") + " py_txt=" + (al_truthy(pyTxt) ? "t" : "nil"))
      ));
    })());
  }
}

/** Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output. */
/** @caps !try */
function xarStRenderRaisesP(forms, lang) {
  const r = xaTry(
    (() => {
      const [out, _d, _s, _e, _l] = xarRenderProgram(forms, lang, null);
      return out;
    })
  );
  return al_bool((!(al_eq(al_at(r, 0n), sym("ok")))));
}

/** Tests whether rendering fails closed for every language in a list. */
/** @caps !try */
function xarStRenderRaisesAllP(forms, langs) {
  if ((langs === null)) {
    return true;
  } else if (al_truthy(xarStRenderRaisesP(forms, head(langs)))) {
    return xarStRenderRaisesAllP(forms, tail(langs));
  } else {
    return null;
  }
}

/**
 * Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
 * compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
 */
/** @caps (!io !fs !exec !try) */
function xarStElseOrPatterns(td) {
  const src = ("(data Wrapper (WrapElse (item any)))\n" + "(data Pair2 (P2 (a any) (b any)))\n" + "(def f ()\n" + "  (let ((else 1))\n" + "    (list (match (WrapElse 99) ((WrapElse else) else))\n" + "          (match (P2 3 4) ((P2 _ else) else))\n" + "          (match 7 (else else))\n" + "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n" + "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n" + "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n");
  const nogoSrc = ("(data Wrapper (WrapElse (item any)))\n" + "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n");
  const asymSrc = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n";
  const pres = xarParseLisp(src);
  const gres = xarParseLisp(nogoSrc);
  const ares = xarParseLisp(asymSrc);
  if (((head(pres) === null) || (head(gres) === null) || (head(ares) === null))) {
    return xarStReport("else-or-pattern-semantics", null, "self-test source parse error");
  } else {
    const forms = tail(pres);
    const gforms = tail(gres);
    const aforms = tail(ares);
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [rs, _a3, _b3, _c3, _d3] = xarRenderProgram(gforms, "rust", null);
    const [er, _a4, _b4, _c4, _d4] = xarRenderProgram(gforms, "erl", null);
    const [go, _a5, _b5, _c5, _d5] = xarRenderProgram(gforms, "go", null);
    return xarWithPyJsCheck(td, "elsepat", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pyWant = "[99, 4, 1, 5, 8] 0 3 0";
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "else-pattern python execution", (td + "/x"));
            return [0n, pyWant, ""];
          })()
          : sysExec([pyb, "-"], (py + "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
      );
      const jsWant = "99,4,1,5,8 0 3 0";
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "else-pattern node execution", (td + "/x"));
            return [0n, jsWant, ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")
          )
      );
      const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
      const rsOk = al_bool((!(al_truthy(xarStrContainsP(rs, "WrapElse(_)")))));
      const erOk = al_bool((!(al_truthy(xarStrContainsP(er, "{wrapelse, _} -> Else")))));
      const goOk = xarHasAll(go, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2");
      const rejAsym = xarStRenderRaisesAllP(aforms, ["py", "js", "ts", "rust", "go", "erl"]);
      const rejGuard = xarStRenderRaisesAllP(forms, ["rust", "erl", "go"]);
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(pyRun)
                  ? (
                    al_truthy(jsRun)
                      ? (
                        al_truthy(rsOk)
                          ? (al_truthy(erOk) ? (al_truthy(goOk) ? (al_truthy(rejAsym) ? rejGuard : null) : null) : null)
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
      return xarStReport("else-or-pattern-semantics", ok, (
        al_truthy(ok)
          ? "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded/go binding ors fail closed"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py_run=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js_run=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " rs=" + (al_truthy(rsOk) ? "t" : "nil") + " erl=" + (al_truthy(erOk) ? "t" : "nil") + " go=" + (al_truthy(goOk) ? "t" : "nil") + " rej_asym=" + (al_truthy(rejAsym) ? "t" : "nil") + " rej_guard=" + (al_truthy(rejGuard) ? "t" : "nil"))
      ));
    })());
  }
}

/** R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63. */
/** @caps (!io !fs !exec) */
function xarStR411Sem(td) {
  const src = ("(def f ()\n" + "  (list (eq t 1) (equal 1 1.0)\n" + "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n" + "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n" + "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n" + "        (+ (+) 1) (* (*) 5)\n" + "        (not t) (not nil)\n" + "        (int \"12abc\") (int \"abc\") (int -3.7)\n" + "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n" + "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n" + "        (case (= 1 1) (1 10) (else 20))\n" + "        (case 1.0 (1 10) (else 30))))\n" + "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("r4-11-sem-parity", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgram(forms, "ts", null);
    return xarWithPyJsCheck(td, "r411", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pyWant = "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]";
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "r4-11 python execution", (td + "/x"));
            return [0n, pyWant, ""];
          })()
          : sysExec([pyb, "-"], (py + "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"))
      );
      const jsWant = "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9";
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "r4-11 node execution", (td + "/x"));
            return [0n, jsWant, ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")
          )
      );
      const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
      const tsOk = xarHasAll(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n");
      const ok = (
        al_truthy(pyOk)
          ? (al_truthy(jsOk) ? (al_truthy(pyRun) ? (al_truthy(jsRun) ? tsOk : null) : null) : null)
          : null
      );
      return xarStReport("r4-11-sem-parity", ok, (
        al_truthy(ok)
          ? "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " ts=" + (al_truthy(tsOk) ? "t" : "nil"))
      ));
    })());
  }
}

/**
 * Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
 * dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
 */
/** @caps (!io !fs !exec) */
function xarStRevParity(td) {
  const src = ("(data E (A (x any) (y any)) (B (y any) (x any)))\n" + "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n" + "(def mcons (xs)\n" + "  (match xs\n" + "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n" + "    ((cons a (cons b rest)) (list a b rest))\n" + "    (nil 'empty)\n" + "    (_ 'other)))\n" + "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n" + "(def mguard-shadow (e)\n" + "  (+ 10 (match e\n" + "          ((or (A not _) (B _ not)) :when (not 1) 5)\n" + "          (_ 0))))\n" + "(def sem-extra ()\n" + "  (list\n" + "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n" + "    (equal (map 1 10) (map t 10))\n" + "    (equal (map 1 10) (map 1.0 10))\n" + "    (equal (map 1 10) (map 1 10))\n" + "    (mguard-shadow (A (lambda (z) 0) 99))\n" + "    (mguard-shadow (B 99 (lambda (z) 0)))\n" + "    (mguard-shadow (A (lambda (z) nil) 99))\n" + "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n" + "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n" + "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("rev-h5-m1-m3-m4-l1-l2", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a, _b, _c, _d] = xarRenderProgram(forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgram(forms, "js", null);
    return xarWithPyJsCheck(td, "revp", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pyWant = "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]";
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "rev-parity python execution", (td + "/x"));
            return [0n, pyWant, ""];
          })()
          : sysExec(
            [pyb, "-"],
            (py + "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")
          )
      );
      const jsWant = "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null";
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "rev-parity node execution", (td + "/x"));
            return [0n, jsWant, ""];
          })()
          : sysExec([nodeb, "-"], (js + "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
      );
      const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
      const pyTxt = (
        (!(al_truthy(xarStrContainsP(py, "case 1:"))))
          ? xarHasAll(py, "al_num_eq(", "rest = rest or None")
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (al_truthy(jsOk) ? (al_truthy(pyRun) ? (al_truthy(jsRun) ? pyTxt : null) : null) : null)
          : null
      );
      return xarStReport("rev-h5-m1-m3-m4-l1-l2", ok, (
        al_truthy(ok)
          ? "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok"
          : ("py_ok=" + xarOkstr(pyOk, pyErr) + " js_ok=" + xarOkstr(jsOk, jsErr) + " py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " txt=" + (al_truthy(pyTxt) ? "t" : "nil"))
      ));
    })());
  }
}

/** Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|. */
/** @caps !io */
function xarStSol5Compact() {
  const src = ("(def q () `(defun foo () (string-append \"a\" \"b\")))\n" + "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n" + "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n" + "(def s (|cat|) (string-append \"a\" \"b\"))\n" + "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def ok-act () (string-append \"a\" \"b\"))\n");
  return xarWithParsed("sol-5-compact-qq-bar", forms, src, (() => {
    const [outSrc, _d, _s, _i, _l] = xarRenderCompactSrc(src, forms, new Map());
    const [outAst, _d2, _s2, _i2, _l2] = xarRenderCompact(forms, "", new Map());
    const srcOk = (
      al_truthy(xarHasAll(outSrc, "`(defun foo () (string-append \"a\" \"b\"))", ",(cat x \"b\")", "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))", "(quasiquote (defun bar () (string-append \"x\" \"y\")))", "(def s (|cat|) (string-append \"a\" \"b\"))", "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act () (cat \"a\" \"b\"))"))
        ? al_bool((!(al_truthy(xarStrContainsP(outSrc, "`(def foo")))))
        : null
    );
    const astOk = (
      al_truthy(xarHasAll(outAst, "(quasiquote (defun foo nil (string-append \"a\" \"b\")))", "(unquote (cat x \"b\"))", "(unquote (string-append \"c\" \"d\"))", "(unquote (cat x \"e\"))", "(def s (cat) (string-append \"a\" \"b\"))", "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))", "(def ok-act ()\n  (cat \"a\" \"b\"))"))
        ? al_bool((!(al_truthy(xarStrContainsP(outAst, "(quasiquote (def foo")))))
        : null
    );
    const ok = (al_truthy(srcOk) ? astOk : null);
    return xarStReport("sol-5-compact-qq-bar", ok, (
      al_truthy(ok)
        ? "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders"
        : ("src_ok=" + (al_truthy(srcOk) ? "t" : "nil") + " ast_ok=" + (al_truthy(astOk) ? "t" : "nil") + "\nSRC:\n" + outSrc + "\nAST:\n" + outAst)
    ));
  })());
}

/**
 * Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
 * colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
 */
/** @caps (!io !fs !exec) */
function xarStWave2EdgeChecks(td) {
  const src = ("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n" + "(type (ColAlias a-b a_b) (pair a-b a_b))\n" + "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n" + "(def (take-uniq a) ((x !a)) -> !a x)\n" + "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n" + "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n" + "(module Outer (module Inner (type DeepAlias i64)))\n" + "(type (UnderTp _) i64)\n" + "(type (UnderUse _) _)\n" + "(type (ExtraList a b) (list a b))\n" + "(type (ExtraPair a b c) (pair a b c))\n" + "(type (ExtraStruct a b) (struct a b))\n" + "(type (BadHead a) ((i64 a) i64))\n" + "(type (ImpFn a b) (fn (a . b) i64))\n" + "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n" + "(import ValOnly)\n" + "(type foo i64)\n" + "(type bar foo)\n" + "(type node i64)\n" + "(type (list a) a)\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return [null, tail(pres)];
  } else {
    const forms = tail(pres);
    const [py, _a1, _b1, _c1, _d1] = xarRenderProgramSrc(src, forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgramSrc(src, forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgramSrc(src, forms, "rust", null);
    const [goOut, _a5, _b5, _c5, _d5] = xarRenderGoProgramSrc(src, forms, null);
    const [erlOut, _a6, _b6, _c6, _d6] = xarRenderProgramSrc(src, forms, "erl", null);
    const [cmpAst, _a7, _b7, _c7, _d7] = xarRenderCompact(forms, "", new Map());
    const pyp = xarPathJoin(td, "w2_edge.py");
    const jsp = xarPathJoin(td, "w2_edge.js");
    const gp = xarPathJoin(td, "w2_edge.go");
    const ep = xarPathJoin(td, "alien_mod.erl");
    writeFile(pyp, py);
    writeFile(jsp, js);
    writeFile(gp, goOut);
    writeFile(ep, erlOut);
    const [jsOk, jsErr] = xarValidateJs(jsp);
    const [goOk, goErr] = xarValidateGo(gp);
    const [erlcOk, erlcErr] = xarValidateErl(ep, td);
    const pyb = xarWhichCached("python3", td);
    const pycRes = (
      al_equal(pyb, "")
        ? (() => {
          xarSkip("python3", "wave2-edge python compile", (td + "/x"));
          return [0n, "", ""];
        })()
        : sysExec([pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp], "")
    );
    const pyOk = al_bool((head(pycRes) === 0n));
    const pyErr = nth(2n, pycRes);
    xarSafeUnlink(pyp);
    xarSafeUnlink(jsp);
    xarSafeUnlink(gp);
    xarSafeUnlink(ep);
    xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
    const h2Ok = (
      al_truthy(xarHasAll(py, "AB = TypeVar(\"AB\")", "AB2 = TypeVar(\"AB2\")", "class ColBox(Generic[AB, AB2]):", "type ColAlias[AB, AB2] = tuple[AB, AB2]", "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:"))
        ? (
          al_truthy(xarHasAll(ts, "export type ColAlias<AB, AB2> = [AB, AB2];", "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]"))
            ? (
              al_truthy(xarHasAll(rs, "pub type ColAlias<AB, AB2> = (AB, AB2);", "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)"))
                ? xarHasAll(goOut, "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }", "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }")
                : null
            )
            : null
        )
        : null
    );
    const m4Ok = (
      al_truthy(xarStrContainsP(py, "def take_uniq[A](x: A) -> A:"))
        ? (
          al_truthy(xarStrContainsP(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}"))
            ? (
              al_truthy(xarStrContainsP(ts, "export function takeUniq<A>(x: A): A"))
                ? (
                  al_truthy(xarStrContainsP(rs, "pub fn take_uniq<A>(x: A) -> A"))
                    ? (
                      al_truthy(xarStrContainsP(goOut, "func takeUniq[A any](x A) A"))
                        ? xarStrContainsP(erlOut, "-spec take_uniq(A) -> A.")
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
    const m6Ok = (
      al_truthy(xarStrContainsP(cmpAst, "(fn ()"))
        ? al_bool((!(al_truthy(xarStrContainsP(cmpAst, "(fn nil")))))
        : null
    );
    const m8Ok = xarStrContainsP(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64");
    const erlOk = (
      al_truthy(erlcOk)
        ? (
          (!(al_truthy(xarStrContainsP(erlcErr, "local redefinition of built-in type"))))
            ? (
              al_truthy(xarHasAll(erlOut, "inner__deepalias/0", "-type inner__deepalias() :: integer().", "-type undertp(_V) :: integer().", "-type underuse(_V) :: _V.", "-type extralist(A, _B) :: list(A).", "-type extrapair(A, B, _C) :: {A, B}.", "-type extrastruct(_A, _B) :: any().", "-type badhead(_A) :: any().", "-type impfn(_A, _B) :: fun(() -> integer()).", "-type foo() :: integer().", "-type bar() :: foo().", "%% -type node() :: integer().", "%% -type list(A) :: A."))
                ? (
                  al_bool((!(al_truthy(xarStrContainsP(erlOut, "valonly__foo()"))))) &&
                  (
                    al_bool((!(al_truthy(xarStrContainsP(erlOut, "node/0"))))) &&
                    al_bool((!(al_truthy(xarStrContainsP(erlOut, "list/1")))))
                  )
                )
                : null
            )
            : null
        )
        : null
    );
    const ok = (
      al_truthy(pyOk)
        ? (
          al_truthy(jsOk)
            ? (
              al_truthy(goOk)
                ? (
                  al_truthy(erlOk)
                    ? (al_truthy(h2Ok) ? (al_truthy(m4Ok) ? (al_truthy(m6Ok) ? m8Ok : null) : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return [ok, (
      al_truthy(ok)
        ? ""
        : ("edge[py=" + xarOkstr(pyOk, pyErr) + " js=" + xarOkstr(jsOk, jsErr) + " go=" + xarOkstr(goOk, goErr) + " erlc=" + xarOkstr(erlcOk, erlcErr) + " h2=" + (al_truthy(h2Ok) ? "t" : "nil") + " m4=" + (al_truthy(m4Ok) ? "t" : "nil") + " m6=" + (al_truthy(m6Ok) ? "t" : "nil") + " m8=" + (al_truthy(m8Ok) ? "t" : "nil") + " erl=" + (al_truthy(erlOk) ? "t" : "nil") + "]")
    )];
  }
}

/**
 * Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
 * and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
 */
/** @caps (!io !fs !exec) */
function xarStWave2Typing(td) {
  const src = (";; Integer score alias.\n" + "(type Score i64)\n" + ";; String-to-i64 environment map.\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type Thunk (fn () i64))\n" + "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n" + "(type (Phantom v) i64)\n" + ";; Swap the two elements of a pair.\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a)\n" + "  (cons (cdr p) (car p)))\n" + "(def- (id t) ((x t)) -> t\n" + "  (let (((y t) x)) y))\n" + "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n" + "  (f x))\n" + "(defun-local (const-fn a b) ((x a) (y b)) -> a\n" + "  x)\n" + "(def run-thunk ((f (fn () i64))) -> Score\n" + "  (f))\n" + "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n" + "  (f n s))\n" + "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n" + "  (list (f (car xs))))\n" + "(def lookup-score ((e Env) (k str)) -> Score\n" + "  (map-get-or e k 0))\n" + "(def pvec-erl-ops ((p (pvec i64))) -> i64\n" + "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n" + "(module PolyMod\n" + "  (export mswap mid BoxTable)\n" + "  (type (BoxTable v) (map str v))\n" + "  ;; Module-scoped generic swap.\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def (mid a) ((x a)) -> a x))\n" + "(def use-mod ()\n" + "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n" + "        (const-fn 7 \"ok\")\n" + "        (run-thunk (lambda () 99))\n" + "        (id 5)\n" + "        (PolyMod/mid 20)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("wave2-typing-all-langs", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _a1, _b1, _c1, _d1] = xarRenderProgramSrc(src, forms, "py", null);
    const [js, _a2, _b2, _c2, _d2] = xarRenderProgramSrc(src, forms, "js", null);
    const [ts, _a3, _b3, _c3, _d3] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rs, _a4, _b4, _c4, _d4] = xarRenderProgramSrc(src, forms, "rust", null);
    const [goOut, _a5, _b5, _c5, _d5] = xarRenderGoProgramSrc(src, forms, null);
    const [erlOut, _a6, _b6, _c6, _d6] = xarRenderProgramSrc(src, forms, "erl", null);
    const [cmpSrc, _a7, _b7, _c7, _d7] = xarRenderCompactSrc(src, forms, new Map());
    const [cmpAst, _a8, _b8, _c8, _d8] = xarRenderCompact(forms, "", new Map());
    return xarWithPyJsCheck(td, "w2ty", py, js, pySynOk, pySynErr, jsSynOk, jsSynErr, (() => {
      const gp = xarPathJoin(td, "w2_typing.go");
      const ep = xarPathJoin(td, "alien_mod.erl");
      writeFile(gp, goOut);
      writeFile(ep, erlOut);
      const [goFmtOk, goFmtErr] = xarValidateGo(gp);
      const [erlcOk, erlcErr] = xarValidateErl(ep, td);
      xarSafeUnlink(gp);
      xarSafeUnlink(ep);
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pyWant = "[42, 7, 99, 5, 20]";
      const jsWant = "42,7,99,5,20";
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "wave2-typing python", (td + "/x"));
            return [0n, pyWant, ""];
          })()
          : sysExec([pyb, "-"], (py + "\nprint(use_mod())\n"))
      );
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "wave2-typing node", (td + "/x"));
            return [0n, jsWant, ""];
          })()
          : sysExec([nodeb, "-"], (js + "\nconsole.log(useMod().map(String).join(','));\n"))
      );
      const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
      const pyChk = xarHasAll(py, "# Integer score alias.\ntype Score = int", "# String-to-i64 environment map.\ntype Env = dict[str, int]", "type Table[V] = dict[str, V]", "type Thunk = Callable[[], int]", "type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]", "# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "def id[T](x: T) -> T:", "y: T = x", "def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:", "def run_thunk(f: Callable[[], int]) -> Score:", "def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:", "type Polymod__BoxTable[V] = dict[str, V]", "def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:", "polymod__mid(");
      const jsChk = xarHasAll(js, "/** @typedef {bigint} Score */", "/** @typedef {ReadonlyMap<string, bigint>} Env */", "/** @template V @typedef {ReadonlyMap<string, V>} Table */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)", "/** @template T @param {T} x @returns {T} */\nfunction id(x)", "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */", "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)");
      const tsChk = xarHasAll(ts, "export type Score = bigint;", "export type Env = ReadonlyMap<string, bigint>;", "export type Table<V> = ReadonlyMap<string, V>;", "export type Thunk = (() => bigint);", "export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);", "export function swap<A, B>(p: [A, B]): [B, A]", "function id<T>(x: T): T", "const y: T = x;", "export function runThunk(f: (() => bigint)): Score", "export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean", "export namespace polymod", "export type BoxTable<V> = ReadonlyMap<string, V>;", "export function mswap<A, B>(p: [A, B]): [B, A]");
      const rsChk = xarHasAll(rs, "pub type Score = i64;", "pub type Env = HashMap<String, i64>;", "pub type Table<V> = HashMap<String, V>;", "pub type Thunk = Box<dyn Fn() -> i64>;", "pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;", "pub fn swap<A, B>(p: (A, B)) -> (B, A)", "fn id<T>(x: T) -> T", "let y: T = x;", "pub fn run_thunk(f: impl Fn() -> i64) -> Score", "pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool", "pub mod polymod", "pub type BoxTable<V> = HashMap<String, V>;", "pub fn mswap<A, B>(p: (A, B)) -> (B, A)");
      const goChk = xarHasAll(goOut, "type Score = int64", "type Env = map[string]int64", "type Table[V any] = map[string]V", "type Thunk = func() int64", "type Mapper[A any, B any] = func([]A, func(A) B) []B", "func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }", "func id[T any](x T) T", "func runThunk(f func() int64) Score", "func combine2(f func(int64, string) bool, n int64, s string) bool", "type Polymod__BoxTable[V any] = map[string]V", "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }");
      const erlChk = xarHasAll(erlOut, "-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).", "-type score() :: integer().", "-type env() :: #{string() => integer()}.", "-type table(V) :: #{string() => V}.", "-type thunk() :: fun(() -> integer()).", "-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).", "-type phantom(_V) :: integer().", "-type polymod__boxtable(V) :: #{string() => V}.", "-spec swap({A, B}) -> {B, A}.", "-spec id(T) -> T.", "-spec run_thunk(fun(() -> integer())) -> score().", "-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().", "polymod__mswap/1", "-spec polymod__mswap({A, B}) -> {B, A}.", "al_vecp(P)", "al_len(P)", "al_at(P, 0)");
      const cmpSrcOk = (
        (!(head(xarParseLisp(cmpSrc)) === null))
          ? (
            al_truthy(xarHasAll(cmpSrc, "(type Score i64)", "(type Env (map str i64))", "(type (Table v) (map str v))", "(type Thunk (fn () i64))", "(def (swap a b) ((p (pair a b))) -> (pair b a)", "(def- (id t) ((x t)) -> t", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b", "(def- (const-fn a b) ((x a) (y b)) -> a"))
              ? (
                al_bool((!(al_truthy(xarStrContainsP(cmpSrc, "(defun "))))) &&
                al_bool((!(al_truthy(xarStrContainsP(cmpSrc, "(defun-local ")))))
              )
              : null
          )
          : null
      );
      const cmpAstOk = (
        (!(head(xarParseLisp(cmpAst)) === null))
          ? (
            al_truthy(xarHasAll(cmpAst, "(type score i64)", "(type env (map str i64))", "(type (table v) (map str v))", "(type thunk (fn () i64))", "(def (swap a b)", "(def- (id t)", "(def (apply-fn a b)", "(def- (const-fn a b)"))
              ? (
                al_bool((!(al_truthy(xarStrContainsP(cmpAst, "(fn nil "))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(cmpAst, "(defun "))))) &&
                  al_bool((!(al_truthy(xarStrContainsP(cmpAst, "(defun-local ")))))
                )
              )
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pySynOk)
          ? (
            al_truthy(jsSynOk)
              ? (
                al_truthy(goFmtOk)
                  ? (
                    al_truthy(erlcOk)
                      ? (
                        al_truthy(pyRun)
                          ? (
                            al_truthy(jsRun)
                              ? (
                                al_truthy(pyChk)
                                  ? (
                                    al_truthy(jsChk)
                                      ? (
                                        al_truthy(tsChk)
                                          ? (
                                            al_truthy(rsChk)
                                              ? (al_truthy(goChk) ? (al_truthy(erlChk) ? (al_truthy(cmpSrcOk) ? cmpAstOk : null) : null) : null)
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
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
      const [edgeOk, edgeErr] = xarStWave2EdgeChecks(td);
      const allOk = (al_truthy(ok) ? edgeOk : null);
      return xarStReport("wave2-typing-all-langs", allOk, (
        al_truthy(allOk)
          ? "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok"
          : ("py_syn=" + xarOkstr(pySynOk, pySynErr) + " js_syn=" + xarOkstr(jsSynOk, jsSynErr) + " gofmt=" + xarOkstr(goFmtOk, goFmtErr) + " erlc=" + xarOkstr(erlcOk, erlcErr) + " py_run=" + (al_truthy(pyRun) ? "t" : ("nil:" + xarTrim(head(tail(pr))) + "|" + xarTrim(nth(2n, pr)))) + " js_run=" + (al_truthy(jsRun) ? "t" : ("nil:" + xarTrim(head(tail(jr))) + "|" + xarTrim(nth(2n, jr)))) + " py=" + (al_truthy(pyChk) ? "t" : "nil") + " js=" + (al_truthy(jsChk) ? "t" : "nil") + " ts=" + (al_truthy(tsChk) ? "t" : "nil") + " rs=" + (al_truthy(rsChk) ? "t" : "nil") + " go=" + (al_truthy(goChk) ? "t" : "nil") + " erl=" + (al_truthy(erlChk) ? "t" : "nil") + " cmp_src=" + (al_truthy(cmpSrcOk) ? "t" : "nil") + " cmp_ast=" + (al_truthy(cmpAstOk) ? "t" : "nil") + " " + edgeErr)
      ));
    })());
  }
}

/** Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair. */
/** @caps (!io !fs !exec !try) */
function xarStSol1ShebangEof(td) {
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
  const fSb = xarPathJoin(td, "shebang.aln");
  const fOut = xarPathJoin(td, "out.bin");
  const fCmp = xarPathJoin(td, "cmp.bin");
  const uDir = xarPathJoin(td, "u");
  const _w = writeFile(fSb, "#!");
  const _mu = sysMkdir(uDir);
  const rPipe = sysExec([selfExe, "--lang", "compact", "--file", fSb], "");
  const rFile = sysExec(
    ["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", selfExe, fSb, fOut],
    ""
  );
  const fileBytes = ((head(rFile) === 0n) ? readFile(fOut) : "");
  const rCmp = sysExec(
    [
      "/bin/sh",
      "-c",
      "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
      "_",
      selfExe,
      fSb,
      fCmp
    ],
    ""
  );
  const cmpBytes = ((head(rCmp) === 0n) ? readFile(fCmp) : "");
  const rUnlk = sysExec(
    [
      "/bin/sh",
      "-c",
      "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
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
      "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
      "_",
      selfExe,
      fSb
    ],
    ""
  );
  const ok = (
    al_bool((head(rPipe) === 0n)) &&
    (
      al_equal(head(tail(rPipe)), "#!") &&
      (
        al_bool((head(rFile) === 0n)) &&
        (
          al_equal(fileBytes, "#!") &&
          (
            al_bool((head(rCmp) === 0n)) &&
            (
              al_equal(cmpBytes, "#!AFTER\n") &&
              (
                al_bool((head(rUnlk) === 0n)) &&
                (
                  al_equal(head(tail(rUnlk)), "#!") &&
                  (al_bool((uEntries === null)) && al_bool((head(rSock) === 0n)))
                )
              )
            )
          )
        )
      )
    )
  );
  return xarStReport("sol-1-shebang-eof-stdout", ok, (
    al_truthy(ok)
      ? "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair"
      : ("pipe=" + formatSexp(head(tail(rPipe))) + " file=" + formatSexp(fileBytes) + " cmp=" + formatSexp(cmpBytes) + " unlk=" + formatSexp(head(tail(rUnlk))) + " u-ent=" + formatSexp(uEntries) + " sock-rc=" + String(head(rSock)))
  ));
}

/**
 * Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
 * `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
 */
/** @caps (!io !fs !exec !try) */
function xarStNeonN23N24N25(td) {
  const srcMac = (";; Top-level addition macro.\n" + "(defmacro add-mac (a b) `(+ ,a ,b))\n" + ";; Module with macros.\n" + "(module m_mac\n" + "  (import result)\n" + "  (export try-it when-mac)\n" + "  ;; Captures thunk error.\n" + "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n" + "  ;; Conditional sequence macro.\n" + "  (defmacro when-mac (c &rest body)\n" + "    (cond\n" + "      ((null body) `(if ,c nil nil))\n" + "      (t `(if ,c (progn ,@body) nil)))))\n");
  const srcMacRs = (";; Typed top-level macro.\n" + "(defmacro id-num ((x i64)) -> i64 x)\n" + "(module m_typed\n" + "  ;; Typed module macro.\n" + "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n");
  const srcTs = (";; First module doc.\n" + "(module mod_a\n" + "  (import result)\n" + "  (import exp.str :as s)\n" + "  (import exp.path :only (join))\n" + "  ;; Child doc after imports.\n" + "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n" + ";; Second module doc.\n" + "(module mod_b\n" + "  (import exp.str :as s)\n" + "  (module inner_b\n" + "    (import exp.json :as j)\n" + "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n");
  const srcRsLet = ("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let (((h (fn (i64) i64)) g)) h))\n" + "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n" + "(def fc () -> i64\n" + "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n" + "(def fc-ret () -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n" + "(def fc-cap ((a i64)) -> i64\n" + "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n" + "(type F1 (fn (i64) i64))\n" + "(def fc-ho ((cb F1)) -> i64\n" + "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n" + "    (funcall h cb 41)))\n" + "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n" + "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n" + "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n" + "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n" + "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n" + "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n");
  const pMac = xarParseLisp(srcMac);
  const pMrs = xarParseLisp(srcMacRs);
  const pTs = xarParseLisp(srcTs);
  const pLet = xarParseLisp(srcRsLet);
  if (((head(pMac) === null) ||
    (head(pMrs) === null) ||
    (head(pTs) === null) ||
    (head(pLet) === null))) {
    return xarStReport("neon-n23-n24-n25", null, "parse failure in regression test sources");
  } else {
    const [mPy, _a1, _b1, _c1, _d1] = xarRenderProgramSrc(srcMac, tail(pMac), "py", null);
    const [mJs, _a2, _b2, _c2, _d2] = xarRenderProgramSrc(srcMac, tail(pMac), "js", null);
    const [mTs, _a3, _b3, _c3, _d3] = xarRenderProgramSrc(srcMac, tail(pMac), "ts", null);
    const [mRs, _a4, _b4, _c4, _d4] = xarRenderProgramSrc(srcMac, tail(pMac), "rust", null);
    const [mrsOut, _a5, _b5, _c5, _d5] = xarRenderProgramSrc(srcMacRs, tail(pMrs), "rust", null);
    const [tsOut, _a6, _b6, _c6, _d6] = xarRenderProgramSrc(srcTs, tail(pTs), "ts", null);
    const [letRs, _a7, _b7, _c7, _d7] = xarRenderProgramSrc(srcRsLet, tail(pLet), "rust", null);
    return xarWithPyJsCheck(td, "n23m", mPy, mJs, pyOk, pyErr, jsOk, jsErr, (() => {
      const mtsP = xarPathJoin(td, "n23_mac.ts");
      const tsP = xarPathJoin(td, "n24_hoist.ts");
      const mrsP = xarPathJoin(td, "n23_typed_mac.rs");
      const lrsP = xarPathJoin(td, "n25_let_fn.rs");
      writeFile(mtsP, mTs);
      writeFile(tsP, tsOut);
      writeFile(mrsP, mrsOut);
      writeFile(lrsP, letRs);
      const [mtsOk, mtsErr] = xarValidateTs(mtsP);
      const [tsOk, tsErr] = xarValidateTs(tsP);
      const [mrsOk, mrsErr] = xarValidateRust(mrsP, td);
      const [lrsOk, lrsErr] = xarValidateRust(lrsP, td);
      xarSafeUnlink(mtsP);
      xarSafeUnlink(tsP);
      xarSafeUnlink(mrsP);
      xarSafeUnlink(lrsP);
      const n23Chk = (
        (!(al_truthy(xarStrContainsP(mPy, "defmacro("))))
          ? (
            (!(al_truthy(xarStrContainsP(mJs, "defmacro("))))
              ? (
                (!(al_truthy(xarStrContainsP(mTs, "defmacro("))))
                  ? (
                    (!(al_truthy(xarStrContainsP(mRs, "defmacro("))))
                      ? (
                        al_truthy(xarHasAll(mPy, "# Top-level addition macro.\n# macro\ndef add_mac(a, b):", "# macro\ndef m_mac__try_it(thunk):", "# macro\ndef m_mac__when_mac(c, *body):"))
                          ? (
                            al_truthy(xarHasAll(mJs, "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)", "// macro\nfunction m_mac__whenMac(c, ...body)"))
                              ? (
                                al_truthy(xarHasAll(mTs, "import * as result from \"./result\";", "// macro\nexport function addMac(a: unknown, b: unknown): unknown", "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown"))
                                  ? xarHasAll(mRs, "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val", "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val", "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val")
                                  : null
                              )
                              : null
                          )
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
      const impSPos = stringFind(tsOut, "import * as s from \"./exp/str\";", 0n);
      const impSDup = (
        (impSPos < 0n)
          ? -1n
          : stringFind(tsOut, "import * as s from \"./exp/str\";", al_wrap((impSPos + 1n)))
      );
      const nsAPos = stringFind(tsOut, "/** First module doc. */\nexport namespace mod_a", 0n);
      const impJPos = stringFind(tsOut, "import * as j from \"./exp/json\";", 0n);
      const nsBPos = stringFind(tsOut, "/** Second module doc. */\nexport namespace mod_b", 0n);
      const n24Chk = (
        (impSPos >= 0n)
          ? (
            (impSDup < 0n)
              ? (
                (nsAPos >= 0n)
                  ? (
                    (impSPos < nsAPos)
                      ? (
                        (impJPos >= 0n)
                          ? (
                            (nsBPos >= 0n)
                              ? (
                                (impJPos < nsBPos)
                                  ? (
                                    (!(al_truthy(xarStrContainsP(tsOut, "  import "))))
                                      ? xarHasAll(tsOut, "import * as result from \"./result\";", "import { join } from \"./exp/path\";", "  /** Child doc after imports. */\n  export function fa(")
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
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
      const n25Chk = (
        (!(al_truthy(xarStrContainsP(letRs, "let h: impl Fn"))))
          ? (
            (!(al_truthy(xarStrContainsP(letRs, "let k: impl Fn"))))
              ? xarHasAll(letRs, "let h = g;", "let k = h;", "let h = (|x: i64| -> i64 {", "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;", "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;")
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(mtsOk)
                  ? (
                    al_truthy(tsOk)
                      ? (
                        al_truthy(mrsOk)
                          ? (al_truthy(lrsOk) ? (al_truthy(n23Chk) ? (al_truthy(n24Chk) ? n25Chk : null) : null) : null)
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
      return xarStReport("neon-n23-n24-n25", ok, (
        al_truthy(ok)
          ? "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings"
          : ("py=" + xarOkstr(pyOk, pyErr) + " js=" + xarOkstr(jsOk, jsErr) + " mts=" + xarOkstr(mtsOk, mtsErr) + " ts=" + xarOkstr(tsOk, tsErr) + " mrs=" + xarOkstr(mrsOk, mrsErr) + " lrs=" + xarOkstr(lrsOk, lrsErr) + " n23=" + (al_truthy(n23Chk) ? "t" : "nil") + " n24=" + (al_truthy(n24Chk) ? "t" : "nil") + " n25=" + (al_truthy(n25Chk) ? "t" : "nil") + " errs=" + pyErr + "|" + jsErr + "|" + mtsErr + "|" + tsErr + "|" + mrsErr + "|" + lrsErr)
      ));
    })());
  }
}

/** Compute the longest single line length in a rendered output string for readability checks. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} mx @returns {bigint} */
function xarStMaxLineLenLoop(s, i, n, mx) {
  if ((i >= n)) {
    return mx;
  } else {
    const nl = stringFind(s, "\n", i);
    const end = ((nl < 0n) ? n : nl);
    const ln = al_wrap((end - i));
    const mx2 = ((ln > mx) ? ln : mx);
    return xarStMaxLineLenLoop(s, al_wrap((end + 1n)), n, mx2);
  }
}

/** Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains. */
/** @caps (!io !fs !exec) */
function xarStReadableMultiline(td) {
  const src = ("(data (Option a) (None) (Some (val a)))\n" + "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n" + "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n" + "  (match opt\n" + "    (None fallback)\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some _) fallback)))\n" + "(def handle-req ((r Req)) -> i64\n" + "  (match r\n" + "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n" + "     reply-port)\n" + "    (Bye 0)))\n" + "(def big-struct (a b c d e f g h)\n" + "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n" + "(def long-and (a b c d e f)\n" + "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n" + "(def bad-subpat ((opt (Option any))) -> i64\n" + "  (match opt ((Some (cons 1)) 5) (_ 0)))\n" + "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n" + "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("readable-multiline", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [py, _1, _2, _3, _4] = xarRenderProgramSrc(src, forms, "py", null);
    const [js, _5, _6, _7, _8] = xarRenderProgramSrc(src, forms, "js", null);
    const [ts, _9, _10, _11, _12] = xarRenderProgramSrc(src, forms, "ts", null);
    const [rs, _13, _14, _15, _16] = xarRenderProgramSrc(src, forms, "rust", null);
    const [go, _17, _18, _19, _20] = xarRenderProgramSrc(src, forms, "go", null);
    const [er, _21, _22, _23, _24] = xarRenderProgramSrc(src, forms, "erl", null);
    return xarWithPyJsCheck(td, "ml", py, js, pyOk, pyErr, jsOk, jsErr, (() => {
      const [goOk, goErr] = xarStGoCheckOne(td, "ml", go);
      const ep = xarPathJoin(td, "alien_mod.erl");
      writeFile(ep, er);
      const [erOk, erErr] = xarValidateErl(ep, td);
      xarSafeUnlink(ep);
      const mxPy = xarStMaxLineLenLoop(py, 0n, al_len(py), 0n);
      const mxJs = xarStMaxLineLenLoop(js, 0n, al_len(js), 0n);
      const mxTs = xarStMaxLineLenLoop(ts, 0n, al_len(ts), 0n);
      const mxRs = xarStMaxLineLenLoop(rs, 0n, al_len(rs), 0n);
      const mxGo = xarStMaxLineLenLoop(go, 0n, al_len(go), 0n);
      const mxEr = xarStMaxLineLenLoop(er, 0n, al_len(er), 0n);
      const goClean = (
        al_truthy(xarStrContainsP(go, "if __xar_v, ok := __xar_m.(Some); ok"))
          ? (
            al_truthy(xarStrContainsP(go, "if __xar_v, ok := __xar_m.(JitReq); ok"))
              ? (
                al_truthy(xarStrContainsP(go, "if _, ok := __xar_m.(Some); ok {\n\t\tif false {"))
                  ? (
                    al_bool((!(al_truthy(xarStrContainsP(go, "func() bool { _, ok :="))))) &&
                    al_bool((!(al_truthy(xarStrContainsP(go, "&& func(")))))
                  )
                  : null
              )
              : null
          )
          : null
      );
      const jsClean = (
        al_truthy(xarStrContainsP(js, "const replyPid = __xar_m.replyPid;"))
          ? al_bool((!(al_truthy(xarStrContainsP(js, "&& ((replyPid")))))
          : null
      );
      const pyClean = (
        al_truthy(xarStrContainsP(py, "\n            (a > 0) and\n"))
          ? al_equal(xarWrapPyCond("(a) and\n(b)"), "(\n    (a) and\n    (b)\n)")
          : null
      );
      const lensOk = (
        al_bool((mxPy <= 125n)) &&
        (al_bool((mxRs <= 125n)) && (al_bool((mxGo <= 105n)) && al_bool((mxEr <= 175n))))
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(goOk)
                  ? (
                    al_truthy(erOk)
                      ? (al_truthy(goClean) ? (al_truthy(jsClean) ? (al_truthy(pyClean) ? lensOk : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("readable-multiline", ok, ("py=" + String(mxPy) + " js=" + String(mxJs) + " ts=" + String(mxTs) + " rs=" + String(mxRs) + " go=" + String(mxGo) + " erl=" + String(mxEr) + " syn=" + xarOkstr(pyOk, pyErr) + "/" + xarOkstr(jsOk, jsErr) + "/" + xarOkstr(goOk, goErr) + "/" + xarOkstr(erOk, erErr) + " clean=" + (al_truthy(goClean) ? "t" : "nil") + "/" + (al_truthy(jsClean) ? "t" : "nil") + "/" + (al_truthy(pyClean) ? "t" : "nil")));
    })());
  }
}

/** Dispatch one numbered self-test case (1..33) in an isolated temp directory for `--st-case` worker subprocesses. */
/** @caps (!io !fs !exec !try) */
function xarStRunOne(idx, td) {
  switch (idx) {
    case 1n:
    {
      return xarStSynthetic(td);
    }
    case 2n:
    {
      return xarStEffectsPureByDefault(td);
    }
    case 3n:
    {
      return xarStMiniAlien(td);
    }
    case 4n:
    {
      return xarStTypedHints(td);
    }
    case 5n:
    {
      return xarStCompact();
    }
    case 6n:
    {
      return xarStContracts(td);
    }
    case 7n:
    {
      return xarStAdtAndDecreases(td);
    }
    case 8n:
    {
      return xarStSecurityFixes(td);
    }
    case 9n:
    {
      return xarStSprint234(td);
    }
    case 10n:
    {
      return xarStFidelity(td);
    }
    case 11n:
    {
      return xarStCompactFidelity();
    }
    case 12n:
    {
      return xarStModScopeAndRefinements(td);
    }
    case 13n:
    {
      return xarStBytesCase(td);
    }
    case 14n:
    {
      return xarStShadowing(td);
    }
    case 15n:
    {
      return xarStFloatLiterals(td);
    }
    case 16n:
    {
      return xarStReaderParity(td);
    }
    case 17n:
    {
      return xarStFix3(td);
    }
    case 18n:
    {
      return xarStThreadLast(td);
    }
    case 19n:
    {
      return xarStJsInts(td);
    }
    case 20n:
    {
      return xarStSymCase(td);
    }
    case 21n:
    {
      return xarStDocblocks(td);
    }
    case 22n:
    {
      return xarStGo(td);
    }
    case 23n:
    {
      return xarStErl(td);
    }
    case 24n:
    {
      return xarStR410Match(td);
    }
    case 25n:
    {
      return xarStR411Sem(td);
    }
    case 26n:
    {
      return xarStRevParity(td);
    }
    case 27n:
    {
      return xarStSol5Compact();
    }
    case 28n:
    {
      return xarStContainersAndHelpers(td);
    }
    case 29n:
    {
      return xarStWave2Typing(td);
    }
    case 30n:
    {
      return xarStSol1ShebangEof(td);
    }
    case 31n:
    {
      return xarStNeonN23N24N25(td);
    }
    case 32n:
    {
      return xarStElseOrPatterns(td);
    }
    case 33n:
    {
      return xarStReadableMultiline(td);
    }
    default:
    {
      return null;
    }
  }
}

/** Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator. */
/** @caps (!actors !fs !exec !try) */
function xarStWorker(parent, selfExe, td) {
  const idx = recv();
  if ((idx === null)) {
    return null;
  } else {
    const subd = (td + "/c_" + String(idx));
    const _mk = sysMkdir(subd);
    const tr = xaTry(
      (() => {
        return sysExec([selfExe, "--st-case", String(idx), subd], "");
      })
    );
    const res = (
      (vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))
        ? al_at(tr, 1n)
        : [-1n, "", ("self-test worker exception: " + String(al_at(tr, 1n)))]
    );
    send(parent, [sym("ok"), self(), idx, head(res), head(tail(res)), nth(2n, res)]);
    return xarStWorker(parent, selfExe, td);
  }
}

/** Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases. */
/** @caps (!actors !fs !exec !try) */
function xarStSpawnWorkers(parent, selfExe, td, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xarStWorker, [parent, selfExe, td]);
    monitor(pid);
    return xarStSpawnWorkers(parent, selfExe, td, al_wrap((n - 1n)), cons(pid, acc));
  }
}

/** Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments. */
/** @caps !actors */
function xarStDispatchInit(pids, jobs, pend, active) {
  if ((pids === null)) {
    return [jobs, pend, active];
  } else if ((jobs === null)) {
    send(head(pids), null);
    return xarStDispatchInit(tail(pids), null, pend, active);
  } else {
    send(head(pids), head(jobs));
    return xarStDispatchInit(tail(pids), tail(jobs), al_wrap((pend + 1n)), mapPut(active, head(pids), head(jobs)));
  }
}

/** Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages. */
/** @caps !actors */
function xarStPoolLoop(rem, pend, alive, rmap, active) {
  if (((pend <= 0n) && (alive <= 0n))) {
    return rmap;
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const wpid = nth(1n, msg);
      const cur = active.get(wpid);
      const nalive = al_wrap((alive - 1n));
      if ((cur === null)) {
        return xarStPoolLoop(rem, pend, nalive, rmap, active);
      } else {
        return xarStPoolLoop(rem, al_wrap((pend - 1n)), nalive, mapPut(rmap, cur, [sym("ok"), null, cur, -1n, "", ("[FAIL] self-test case " + String(cur) + " crashed")]), mapDel(active, wpid));
      }
    } else if ((vecp(msg) && (al_len(msg) === 6n) && al_eq(al_at(msg, 0n), sym("ok")))) {
      const wpid = al_at(msg, 1n);
      const idx = al_at(msg, 2n);
      const nmap = mapPut(rmap, idx, msg);
      const nact = (active.has(wpid) ? mapDel(active, wpid) : active);
      if ((rem === null)) {
        send(wpid, null);
        return xarStPoolLoop(null, al_wrap((pend - 1n)), alive, nmap, nact);
      } else {
        send(wpid, head(rem));
        return xarStPoolLoop(tail(rem), pend, alive, nmap, mapPut(nact, wpid, head(rem)));
      }
    } else {
      return xarStPoolLoop(rem, pend, alive, rmap, active);
    }
  }
}

/** Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines. */
/** @param {string} s @returns {string} */
function xarStripNl1(s) {
  const n = al_len(s);
  if (((n > 0n) && (al_at(s, al_wrap((n - 1n))) === 10n))) {
    return al_sub(s, 0n, al_wrap((n - 1n)));
  } else {
    return s;
  }
}

/** Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status. */
/** @caps (!io !fs) */
function xarStCollect(i, n, td, rmap, allOk, nskip) {
  if ((i > n)) {
    return [allOk, nskip];
  } else {
    const m = rmap.get(i);
    const subd = (td + "/c_" + String(i));
    const skp = xarSkipCount(subd);
    if ((m === null)) {
      print(("[FAIL] self-test case " + String(i) + " missing result"));
      return xarStCollect(al_wrap((i + 1n)), n, td, rmap, null, al_wrap((nskip + skp)));
    } else {
      const rc = al_at(m, 3n);
      const out = al_at(m, 4n);
      const err = al_at(m, 5n);
      if ((al_len(out) > 0n)) {
        print(xarStripNl1(out));
      }
      if ((al_len(err) > 0n)) {
        print(xarStripNl1(err));
      }
      if (((!(rc === 0n)) && (al_len(out) === 0n) && (al_len(err) === 0n))) {
        print(("[FAIL] self-test case " + String(i) + " exited rc=" + String(rc)));
      }
      return xarStCollect(al_wrap((i + 1n)), n, td, rmap, (al_truthy(allOk) ? al_bool((rc === 0n)) : null), al_wrap((nskip + skp)));
    }
  }
}

/**
 * Orchestrate all 20 built-in `--self-test` checks, report optional-tool skip counts and elapsed
 * time, clean up the temp dir, and return exit code 0 or 1.
 */
/** @caps (!io !fs !exec !actors !try) */
function xarRunSelfTest() {
  const td = xarMakeTempDir();
  if ((td === null)) {
    xarPreflight();
    xarStReport("mktemp-dir", null, "failed to create private temp dir");
    return 1n;
  } else {
    const _pf = xarPreflightTd(td);
    const t0 = sysTimeNs();
    const argv0 = head(sysArgv());
    const selfExe = ((stringp(argv0) && (stringFind(argv0, "/", 0n) >= 0n)) ? argv0 : "/proc/self/exe");
    const order = [
      15n,
      6n,
      10n,
      12n,
      16n,
      21n,
      22n,
      28n,
      29n,
      30n,
      31n,
      32n,
      33n,
      3n,
      2n,
      20n,
      14n,
      8n,
      9n,
      4n,
      19n,
      1n,
      7n,
      13n,
      17n,
      18n,
      23n,
      24n,
      25n,
      26n,
      27n,
      5n,
      11n
    ];
    const pids = xarStSpawnWorkers(self(), selfExe, td, 6n, null);
    const [rem, pend, active] = xarStDispatchInit(pids, order, 0n, new Map());
    const rmap = xarStPoolLoop(rem, pend, 6n, new Map(), active);
    const [allOk, nskip] = xarStCollect(1n, 33n, td, rmap, true, 0n);
    const ms = xarFormatMs((sysTimeNs() - t0));
    print(("SUMMARY: " + (al_truthy(allOk) ? "all checks PASS" : "FAIL present") + "; SKIP=" + String(nskip) + " optional-tool checks skipped (not counted as PASS)"));
    xarRmTempDir(td);
    print(("SELF-TEST " + (al_truthy(allOk) ? "ALL PASSED" : "FAILED") + " in " + ms + " ms"));
    if (al_truthy(allOk)) {
      return 0n;
    } else {
      return 1n;
    }
  }
}

/** Print CLI usage and flag documentation for `alien-render --help` and return exit code 0. */
/** @caps !io */
function xarPrintHelp() {
  print("Alien -> Python / JS / TS / Rust / Go / Erlang / Compact Alien Pure Code-Review Renderer");
  print("");
  print("Usage: alien-render [options] [<in.aln>]");
  print("  --file <in.aln>     Input Alien source file (or pass positional <in.aln>)");
  print("  --lang <L>           Target: py|python|js|javascript|ts|typescript|rust|rs|go|golang|erl|erlang|compact|alien (default: py)");
  print("  --out <out-file>     Output file path (default: stdout)");
  print("  --annotate           Emit # Alien: / // Alien: / % Alien: / ; Alien: comments above top-level defs");
  print("  --stats              Emit RENDER stats line (stderr if stdout, stdout if --out)");
  print("  --self-test          Run built-in Python ast.parse, Node --check, gofmt -e, Erlang & compact self-test suite");
  print("  --help, -h           Show this help message");
  return 0n;
}

/**
 * Normalize CLI `--lang` target aliases (`python`->`py`, `javascript`->`js`, `typescript`->`ts`,
 * `rs`->`rust`, `alien`->`compact`).
 */
function xarNormLang(raw) {
  const low = stringDowncase(raw);
  if (al_truthy(xarStrEq2(low, "py", "python"))) {
    return "py";
  } else if (al_truthy(xarStrEq2(low, "js", "javascript"))) {
    return "js";
  } else if (al_truthy(xarStrEq2(low, "ts", "typescript"))) {
    return "ts";
  } else if (al_truthy(xarStrEq2(low, "rust", "rs"))) {
    return "rust";
  } else if (al_truthy(xarStrEq2(low, "go", "golang"))) {
    return "go";
  } else if (al_truthy(xarStrEq2(low, "erl", "erlang"))) {
    return "erl";
  } else if (al_truthy(xarStrEq2(low, "compact", "alien"))) {
    return "compact";
  } else {
    return null;
  }
}

/** Return the default CLI options map (`--lang py`). */
function xarDefaultOpts() {
  return mapPut(new Map(), "lang", "py");
}

/** Consume a required string argument following a CLI flag or return a missing-value error. */
/** @param {string} flag @param {XarStrList} rest @param {ReadonlyMap<unknown, unknown>} opts @param {string} key @returns {XarParseRes} */
function xarTakeStr(flag, rest, opts, key) {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xarParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/**
 * Tail-recursive CLI argument parser supporting flags, `--` end-of-options, and a single positional
 * input path.
 */
/** @param {XarStrList} args @param {ReadonlyMap<unknown, unknown>} opts @returns {XarParseRes} */
function xarParseArgsLoop(args, opts) {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if (al_truthy(xarStrEq2(a, "--help", "-h"))) {
      return xarParseArgsLoop(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--file")) {
      return xarTakeStr(a, rest, opts, "file");
    } else if (al_equal(a, "--lang")) {
      if ((rest === null)) {
        return cons(null, "missing value for --lang");
      } else {
        const nl = xarNormLang(head(rest));
        if ((nl === null)) {
          return cons(null, ("unsupported --lang: " + head(rest)));
        } else {
          return xarParseArgsLoop(tail(rest), mapPut(opts, "lang", nl));
        }
      }
    } else if (al_equal(a, "--out")) {
      return xarTakeStr(a, rest, opts, "out");
    } else if (al_equal(a, "--annotate")) {
      return xarParseArgsLoop(rest, mapPut(opts, "annotate", true));
    } else if (al_equal(a, "--stats")) {
      return xarParseArgsLoop(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--self-test")) {
      return xarParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--")) {
      if ((rest === null)) {
        return cons(true, opts);
      } else if (((tail(rest) === null) && (opts.get("file") === null))) {
        return cons(true, mapPut(opts, "file", head(rest)));
      } else {
        return cons(null, "unexpected extra positional arguments after --");
      }
    } else if (((al_len(a) > 0n) && (al_at(a, 0n) === 45n))) {
      return cons(null, ("unknown option: " + a));
    } else {
      if ((opts.get("file") === null)) {
        return xarParseArgsLoop(rest, mapPut(opts, "file", a));
      } else {
        return cons(null, ("unexpected positional argument: " + a));
      }
    }
  }
}

/**
 * Format the single-line `RENDER lang=... defuns=... structs=... effectful=... lines=... ms=...`
 * summary for `--stats`.
 */
/** @param {string} lang @param {bigint} df @param {bigint} st @param {bigint} ef @param {bigint} lines @param {bigint} ms @returns {string} */
function xarFormatStats(lang, df, st, ef, lines, ms) {
  return ("RENDER lang=" + lang + " defuns=" + String(df) + " structs=" + String(st) + " effectful=" + String(ef) + " lines=" + String(lines) + " ms=" + String(ms));
}

/**
 * Read, parse, and render the input `.aln` file to stdout or `--out`, emitting optional `--stats` and
 * returning CLI exit code 0 or 1.
 */
/** @param {ReadonlyMap<unknown, unknown>} opts @caps (!io !fs) @returns {bigint} */
function xarRunRenderFile(opts) {
  const inPath = opts.get("file");
  if ((inPath === null)) {
    return xarErr("missing --file <in.aln> or <in.aln> (use --help for usage)");
  } else if ((!al_truthy(xarRegularFileP(inPath)))) {
    return xarErr(("input file not found: " + inPath));
  } else {
    const t0 = sysTimeNs();
    const src = readFile(inPath);
    const pres = xarParseLisp(src);
    if ((head(pres) === null)) {
      return xarErr(("parse error in " + inPath + ": " + tail(pres)));
    } else {
      const lang = al_map_get_or(opts, "lang", "py");
      const outPath = opts.get("out");
      const wantAnn = opts.get("annotate");
      const wantStats = opts.get("stats");
      const [out, df, st, ef, lines] = (
  al_equal(lang, "compact")
    ? xarRenderCompactSrc(src, tail(pres), opts)
    : xarRenderProgramSrc(src, tail(pres), lang, wantAnn)
);
      const ms = xarMsSince(t0);
      const stLine = xarFormatStats(lang, df, st, ef, lines, ms);
      if ((!(outPath === null))) {
        writeFile(outPath, out);
        if (al_truthy(wantStats)) {
          print(stLine);
        }
      } else {
        xarWriteStdout(out);
        if (al_truthy(wantStats)) {
          xarWriteStderr((stLine + "\n"));
        }
      }
      return 0n;
    }
  }
}

/** Check that a non-empty CLI argument contains only ASCII digits before converting it as a `--st-case` index. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarDigitsOnlyP(s, i, n) {
  if ((n === 0n)) {
    return null;
  } else if ((i >= n)) {
    return true;
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xarDigitsOnlyP(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/**
 * Exported CLI entrypoint for `alien-render`: parse `sys-argv` and dispatch to `--help`,
 * `--self-test`, or single-file rendering.
 */
/** @caps (!io !fs !exec !actors !try) */
function xaCliMain() {
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xarErr("no arguments given (use --help for usage)");
  } else if ((al_equal(head(args), "--st-case") && pairp(tail(args)) && pairp(tail(tail(args))))) {
    const sidx = head(tail(args));
    if ((!(al_truthy(xarDigitsOnlyP(sidx, 0n, al_len(sidx)))))) {
      return xarErr(("invalid --st-case index: " + sidx));
    } else {
      const idx = al_int(sidx);
      if (((idx < 1n) || (idx > 33n))) {
        return xarErr(("invalid --st-case index (expected 1..33): " + sidx));
      } else if (al_truthy(xarStRunOne(idx, nth(2n, args)))) {
        return 0n;
      } else {
        return 1n;
      }
    }
  } else {
    const pres = xarParseArgsLoop(args, xarDefaultOpts());
    if ((head(pres) === null)) {
      return xarErr(tail(pres));
    } else {
      const opts = tail(pres);
      if (al_truthy(opts.get("help"))) {
        return xarPrintHelp();
      } else if (al_truthy(opts.get("self-test"))) {
        return xarRunSelfTest();
      } else {
        return xarRunRenderFile(opts);
      }
    }
  }
}

