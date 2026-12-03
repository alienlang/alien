// [Alien pure view (js) | 153 fns, 0 structs | 68 effectful]
// effects: sys-exec=21, io=1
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

/** Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early. */
defmacro(xarLetOk, bnds(_rest, body), ((bnds === null) ? ((tail(body) === null) ? head(body) : quasiquote(unquoteSplicing(body))) : (() => {
  const b = head(bnds);
  return quasiquote((() => {
  const res_ = unquote(nth(1n, b));
  if ((head(res_) === null)) {
    return res_;
  } else {
    const unquote = tail(res_);
    return xarLetOk(unquote(tail(bnds)), unquoteSplicing(body));
  }
})());
})()));

/** Result binder invoking custom error handler (evar ebody) on (nil . err). */
defmacro(xarLetOkWith, errSpec(bnds, _rest, body), ((bnds === null) ? ((tail(body) === null) ? head(body) : quasiquote(unquoteSplicing(body))) : (() => {
  const b = head(bnds);
  const evar = head(errSpec);
  const ebody = head(tail(errSpec));
  return quasiquote((() => {
  const res_ = unquote(nth(1n, b));
  if ((head(res_) === null)) {
    const unquote = tail(res_);
    return unquote(ebody);
  } else {
    const unquote = tail(res_);
    return xarLetOkWith(unquote(errSpec), unquote(tail(bnds)), unquoteSplicing(body));
  }
})());
})()));

/** Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg). */
defmacro(xarLetErrWith, errSpec(bnds, _rest, body), ((bnds === null) ? ((tail(body) === null) ? head(body) : quasiquote(unquoteSplicing(body))) : (() => {
  const b = head(bnds);
  const evar = head(errSpec);
  const ebody = head(tail(errSpec));
  return quasiquote((() => {
  const res_ = unquote(nth(1n, b));
  if (al_eq(head(res_), sym("err"))) {
    const unquote = tail(res_);
    return unquote(ebody);
  } else {
    const unquote = tail(res_);
    return xarLetErrWith(unquote(errSpec), unquote(tail(bnds)), unquoteSplicing(body));
  }
})());
})()));

/** List of strings (CLI arguments, path segments, module names). */
/** @typedef {readonly string[]} XarStrList */

/** CLI option map storing boolean flags, optional string paths, and forwarded arg lists. */
/** @typedef {ReadonlyMap<string, unknown>} XarOpts */

/** Set of string names backed by a bool-valued map. */
/** @typedef {ReadonlyMap<string, boolean>} XarStrSet */

/** Boolean-tagged result pair: (t . value) on success or (nil . error-message) on failure. */
/** @typedef {[boolean, unknown]} XarResult */

/** Symbol-tagged result pair: ('ok . value), ('err . msg), ('sec . msg), or ('missing . nil). */
/** @typedef {[string, unknown]} XarTagResult */

/** Tagged tuple vector returned by compilation or self-test helpers. */
/** @typedef {readonly unknown[]} XarVecRes */

/** Write non-empty text to stdout without duplicating a trailing newline. */
/** @param {string} s @caps !io @returns {unknown} */
function xarWriteStdout(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, -1n) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/** Write non-empty text to fd 2 via print-err without duplicating a trailing newline. */
/** @param {string} s @param {bigint} n @caps !io @returns {unknown} */
function xarPrintErrRaw(s, n) {
  if ((al_at(s, -1n) === 10n)) {
    return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return printErr(s);
  }
}

/** Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise. */
/** @param {string} s @caps (!io !fs-ro) @returns {unknown} */
function xarWriteStderr(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((!(sysStat("/dev/stderr") === null))) {
    return xarPrintErrRaw(s, n);
  } else {
    return xarWriteStdout(s);
  }
}

/** Relay captured child stdout and stderr faithfully without adding spurious blank lines. */
/** @param {string} out @param {string} err @caps (!io !fs-ro) @returns {unknown} */
function xarForwardIo(out, err) {
  xarWriteStdout(out);
  xarWriteStderr(err);
  return null;
}

/** Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes. */
/** @param {bigint} rc @returns {bigint} */
function xarNormRc(rc) {
  if ((rc < 0n)) {
    return al_wrap((128n + al_wrap((0n - rc))));
  } else {
    return rc;
  }
}

/** Print an alien-run error line to stderr and return the requested process exit code. */
/** @param {string} msg @param {bigint} code @caps (!io !fs-ro) @returns {bigint} */
function xarErr(msg, code) {
  xarWriteStderr(("alien-run: error: " + msg + "\n"));
  return code;
}

/** Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte. */
/** @param {bigint} v @returns {string} */
function xarHexNibble(v) {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Decode a lowercase hexadecimal ASCII byte into 0..15, or -1 if invalid. */
function xarHexVal(c) {
  if (((c >= 48n) && (c <= 57n))) {
    return al_wrap((c - 48n));
  } else if (((c >= 97n) && (c <= 102n))) {
    return al_wrap((c - 87n));
  } else {
    return -1n;
  }
}

/** Tail-recursively convert a raw byte string into a lowercase hexadecimal string. */
/** @param {string} b @param {bigint} i @param {bigint} n @param {XarStrList} acc @returns {string} */
function xarBytesToHexLoop(b, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(b, i);
    return xarBytesToHexLoop(b, al_wrap((i + 1n)), n, cons(xarHexNibble((c & 15n)), cons(xarHexNibble(((c >> 4n) & 15n)), acc)));
  }
}

/** Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256. */
/** @param {string} s @returns {string} */
function xarSha256Hex(s) {
  const raw = sha256(s);
  return xarBytesToHexLoop(raw, 0n, al_len(raw), null);
}

/** Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f'). */
/** @param {bigint} c @returns {boolean} */
function xarHexCharP(c) {
  return ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c >= 97n)) && al_bool((c <= 102n))));
}

/** Test whether an ASCII byte code is a decimal digit ('0'-'9'). */
/** @param {bigint} c @returns {boolean} */
function xarDigitByteP(c) {
  return (al_bool((c >= 48n)) && al_bool((c <= 57n)));
}

/** Tail-recursively verify that every byte of a string satisfies a checked byte predicate. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {((a0: bigint) => boolean)} pred @returns {boolean} */
function xarStrAllBytesLoop(s, i, n, pred) {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(pred(al_at(s, i)))) {
    return xarStrAllBytesLoop(s, al_wrap((i + 1n)), n, pred);
  } else {
    return null;
  }
}

/** Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest. */
/** @param {unknown} s @returns {boolean} */
function xarHex64P(s) {
  return (stringp(s) ? ((al_len(s) === 64n) ? xarStrAllBytesLoop(s, 0n, 64n, xarHexCharP) : null) : null);
}

/** Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags. */
/** @param {bigint} cc @returns {boolean} */
function xarBadCtrlByteP(cc) {
  return (al_bool((cc < 32n)) || al_bool((cc === 127n)));
}

/** Tail-recursively scan a string for disallowed ASCII control bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarHasBadCtrlLoop(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xarBadCtrlByteP(al_at(s, i)))) {
    return true;
  } else {
    return xarHasBadCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a string contains any unsafe control byte. */
/** @param {unknown} s @returns {boolean} */
function xarHasBadCtrlP(s) {
  if ((s === null)) {
    return null;
  } else {
    return xarHasBadCtrlLoop(s, 0n, al_len(s));
  }
}

/** Strip at most one trailing LF byte without altering leading or trailing spaces in filenames. */
/** @param {unknown} s @returns {string} */
function xarStripOneNl(s) {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    if (((n > 0n) && (al_at(s, al_wrap((n - 1n))) === 10n))) {
      return al_sub(s, 0n, al_wrap((n - 1n)));
    } else {
      return s;
    }
  }
}

/** Validate that a string is a non-empty unsigned ASCII decimal integer. */
/** @param {unknown} s @returns {boolean} */
function xarUintStrP(s) {
  return (stringp(s) ? ((al_len(s) > 0n) ? xarStrAllBytesLoop(s, 0n, al_len(s), xarDigitByteP) : null) : null);
}

/** Check whether a byte code is ASCII whitespace (space, tab, LF, CR). */
/** @param {bigint} cc @returns {boolean} */
function xarWsByteP(cc) {
  return (al_bool((cc === 32n)) || (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n)))));
}

/** Advance past leading ASCII whitespace to find the first non-blank index. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarTrimLeft(s, i, n) {
  if ((i >= n)) {
    return i;
  } else if (al_truthy(xarWsByteP(al_at(s, i)))) {
    return xarTrimLeft(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Retreat past trailing ASCII whitespace to find the trimmed exclusive end index. */
/** @param {string} s @param {bigint} lo @param {bigint} hi @returns {bigint} */
function xarTrimRight(s, lo, hi) {
  if ((hi <= lo)) {
    return lo;
  } else if (al_truthy(xarWsByteP(al_at(s, al_wrap((hi - 1n)))))) {
    return xarTrimRight(s, lo, al_wrap((hi - 1n)));
  } else {
    return hi;
  }
}

/** Strip leading and trailing ASCII whitespace, returning empty string for nil. */
/** @param {unknown} s @returns {string} */
function xarTrim(s) {
  if ((s === null)) {
    return "";
  } else {
    const n = al_len(s);
    const lo = xarTrimLeft(s, 0n, n);
    const hi = xarTrimRight(s, lo, n);
    return al_sub(s, lo, hi);
  }
}

/** Scan backward to find the last '/' separator in a path, or -1 if none. */
/** @param {string} s @param {bigint} i @returns {bigint} */
function xarLastSlash(s, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xarLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Strip trailing slashes from a POSIX path while preserving root "/". */
/** @param {string} path @param {bigint} hi @returns {string} */
function xarStripTrailingSlashes(path, hi) {
  if (((hi > 1n) && (al_at(path, al_wrap((hi - 1n))) === 47n))) {
    return xarStripTrailingSlashes(path, al_wrap((hi - 1n)));
  } else {
    return al_sub(path, 0n, hi);
  }
}

/** Return the parent directory portion of a POSIX path. */
/** @param {unknown} path @returns {string} */
function xarDirname(path) {
  if (((path === null) || (al_len(path) === 0n))) {
    return ".";
  } else {
    const clean = xarStripTrailingSlashes(path, al_len(path));
    const n = al_len(clean);
    const idx = xarLastSlash(clean, al_wrap((n - 1n)));
    if ((idx < 0n)) {
      return ".";
    } else if ((idx === 0n)) {
      return "/";
    } else {
      return al_sub(clean, 0n, idx);
    }
  }
}

/** Return the final path component of a POSIX path after stripping trailing slashes. */
/** @param {unknown} path @returns {string} */
function xarBasename(path) {
  if (((path === null) || (al_len(path) === 0n))) {
    return "";
  } else {
    const clean = xarStripTrailingSlashes(path, al_len(path));
    const n = al_len(clean);
    const idx = xarLastSlash(clean, al_wrap((n - 1n)));
    if ((idx < 0n)) {
      return clean;
    } else {
      return al_sub(clean, al_wrap((idx + 1n)), n);
    }
  }
}

/** Join a directory and child entry name with a single slash separator. */
/** @param {string} dir @param {string} name @returns {string} */
function xarPathJoin(dir, name) {
  const n = al_len(dir);
  if ((n === 0n)) {
    return name;
  } else if ((al_at(dir, -1n) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Check whether a path is non-empty and starts with '/'. */
/** @param {unknown} p @returns {boolean} */
function xarAbsPathP(p) {
  return (al_bool((!(p === null))) && (al_bool((al_len(p) > 0n)) && al_bool((al_at(p, 0n) === 47n))));
}

/** Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag. */
/** @param {unknown} p @returns {unknown} */
function xarExplicitPath(p) {
  if (((p === null) || (al_len(p) === 0n) || (xarLastSlash(p, al_wrap((al_len(p) - 1n))) >= 0n))) {
    return p;
  } else {
    return ("./" + p);
  }
}

/** Test whether a CLI token begins with '-'. */
/** @param {unknown} s @returns {boolean} */
function xarStartsWithDashP(s) {
  return (al_bool((!(s === null))) && (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 45n))));
}

/** Compare needle bytes against haystack starting at pos. */
/** @param {string} hay @param {bigint} pos @param {string} needle @param {bigint} j @param {bigint} nlen @returns {boolean} */
function xarMatchAtLoop(hay, pos, needle, j, nlen) {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xarMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Linearly scan haystack positions for the first occurrence of needle. */
/** @param {string} hay @param {bigint} pos @param {bigint} maxpos @param {string} needle @param {bigint} nlen @returns {bigint} */
function xarStrFindLoop(hay, pos, maxpos, needle, nlen) {
  if ((pos > maxpos)) {
    return -1n;
  } else if (al_truthy(xarMatchAtLoop(hay, pos, needle, 0n, nlen))) {
    return pos;
  } else {
    return xarStrFindLoop(hay, al_wrap((pos + 1n)), maxpos, needle, nlen);
  }
}

/** Return true if needle occurs anywhere inside haystack. */
/** @param {unknown} hay @param {unknown} needle @returns {boolean} */
function xarStrContainsP(hay, needle) {
  if (((hay === null) || (needle === null))) {
    return null;
  } else {
    const hlen = al_len(hay);
    const nlen = al_len(needle);
    if ((nlen === 0n)) {
      return true;
    } else if ((nlen > hlen)) {
      return null;
    } else {
      return al_bool((xarStrFindLoop(hay, 0n, al_wrap((hlen - nlen)), needle, nlen) >= 0n));
    }
  }
}

/** Test list membership by structural equality. */
/** @template A @param {readonly A[]} xs @param {A} target @returns {boolean} */
function xarStrListContainsP(xs, target) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xarStrListContainsP(tail(xs), target);
  }
}

/** Format a nanosecond duration as milliseconds rounded to one decimal place. */
/** @param {bigint} dtNs @returns {string} */
function xarFormatMs(dtNs) {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Lowercase the first character of a parse-lisp error message for consistent formatting. */
/** @param {unknown} msg @returns {unknown} */
function xarLcFirst(msg) {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Tail-recursively split a path string on '/' into non-empty path segments. */
function xarSplitSlashesLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if ((al_at(s, i) === 47n)) {
    return xarSplitSlashesLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), ((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else {
    return xarSplitSlashesLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments. */
function xarSplitSlashes(s) {
  if (((s === null) || (al_len(s) === 0n))) {
    return null;
  } else {
    return xarSplitSlashesLoop(s, 0n, al_len(s), 0n, null);
  }
}

/** Collapse "." and ".." segments lexically on a split segment list of an absolute path. */
function xarNormAbsSegsLoop(segs, stk) {
  if ((segs === null)) {
    return reverse(stk);
  } else {
    const s = head(segs);
    const rem = tail(segs);
    if ((al_equal(s, "") || al_equal(s, "."))) {
      return xarNormAbsSegsLoop(rem, stk);
    } else if (al_equal(s, "..")) {
      return xarNormAbsSegsLoop(rem, ((stk === null) ? null : tail(stk)));
    } else {
      return xarNormAbsSegsLoop(rem, cons(s, stk));
    }
  }
}

/** Check whether a segment list contains "." or ".." dot-traversal segments. */
function xarHasDotSegP(segs) {
  if ((segs === null)) {
    return null;
  } else if ((al_equal(head(segs), ".") || al_equal(head(segs), ".."))) {
    return true;
  } else {
    return xarHasDotSegP(tail(segs));
  }
}

/** Safely read a file under xa-try, converting runtime I/O errors into (nil . msg). */
/** @param {string} path @caps (!fs-ro !try) @returns {XarResult} */
function xarTryReadFile(path) {
  const r = xaTry((() => {
  return readFile(path);
}));
  if (al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))) {
    return cons(true, al_vec_get_or(r, 1n, ""));
  } else {
    const ev = al_vec_get_or(r, 1n, "read error");
    return cons(null, ("cannot read " + path + ": " + (stringp(ev) ? ev : formatSexp(ev))));
  }
}

/** Safely read a regular file via non-blocking mmap-file under xa-try, returning (t . bytes) or (nil . msg). */
/** @param {string} path @caps (!fs-ro !try) @returns {XarResult} */
function xarTryMmapFile(path) {
  const r = xaTry((() => {
  return mmapFile(path);
}));
  if (al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))) {
    return cons(true, al_vec_get_or(r, 1n, ""));
  } else {
    const ev = al_vec_get_or(r, 1n, "read error");
    return cons(null, ("cannot read " + path + ": " + (stringp(ev) ? ev : formatSexp(ev))));
  }
}

/** Read /proc/self/environ once for zero-fork environment lookups, returning (t . buf) or nil. */
/** @caps (!fs-ro !try) */
function xarLoadProcEnv() {
  const r = xarTryReadFile("/proc/self/environ");
  if (al_truthy(head(r))) {
    return r;
  } else {
    return null;
  }
}

/** Scan NUL-delimited KEY=VAL records in /proc/self/environ for an exact variable name match. */
function xarProcEnvFindLoop(buf, pos, n, name, nlen) {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const elen = al_wrap((end - pos));
    if (((elen > nlen) && (al_at(buf, al_wrap((pos + nlen))) === 61n) && al_truthy(xarMatchAtLoop(buf, pos, name, 0n, nlen)))) {
      return cons(true, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1n)))), end));
    } else {
      return xarProcEnvFindLoop(buf, al_wrap((end + 1n)), n, name, nlen);
    }
  }
}

/** Look up an environment variable from cached /proc/self/environ bytes, falling back to /bin/sh if procfs is absent. */
/** @caps !exec */
function xarGetenv(procEnv, name) {
  if ((!(procEnv === null))) {
    const buf = tail(procEnv);
    const hit = xarProcEnvFindLoop(buf, 0n, al_len(buf), name, al_len(name));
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

/** Split a single line on ASCII space/tab into non-empty tokens for /proc/self/status parsing. */
function xarSplitWsLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if (((al_at(s, i) === 32n) || (al_at(s, i) === 9n))) {
    return xarSplitWsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), ((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else {
    return xarSplitWsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Parse Uid: and CapEff: lines from /proc/self/status to identify euid and DAC-bypass capabilities. */
function xarParseProcStatusLoop(buf, pos, n, uidLine, capLine) {
  if (((pos >= n) || ((!(uidLine === null)) && (!(capLine === null))))) {
    return cons(uidLine, capLine);
  } else {
    const nl = bytesFindByte(buf, pos, 10n);
    const end = ((nl < 0n) ? n : nl);
    const llen = al_wrap((end - pos));
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    if (((uidLine === null) && (llen >= 4n) && al_truthy(xarMatchAtLoop(buf, pos, "Uid:", 0n, 4n)))) {
      return xarParseProcStatusLoop(buf, nxt, n, al_sub(buf, al_wrap((pos + 4n)), end), capLine);
    } else if (((capLine === null) && (llen >= 7n) && al_truthy(xarMatchAtLoop(buf, pos, "CapEff:", 0n, 7n)))) {
      return xarParseProcStatusLoop(buf, nxt, n, uidLine, al_sub(buf, al_wrap((pos + 7n)), end));
    } else {
      return xarParseProcStatusLoop(buf, nxt, n, uidLine, capLine);
    }
  }
}

/** Read /proc/self/status once and return #(ok uid-str unpriv-p), where unpriv-p guarantees kernel DAC enforces 0700/0600 ownership. */
/** @caps (!fs-ro !try) */
function xarLoadProcStatus() {
  const r = xarTryReadFile("/proc/self/status");
  if ((head(r) === null)) {
    return [null, null, null];
  } else {
    const buf = tail(r);
    const parsed = xarParseProcStatusLoop(buf, 0n, al_len(buf), null, null);
    const uidRaw = head(parsed);
    const capRaw = tail(parsed);
    if (((uidRaw === null) || (capRaw === null))) {
      return [null, null, null];
    } else {
      const utoks = xarSplitWsLoop(uidRaw, 0n, al_len(uidRaw), 0n, null);
      const capS = xarTrim(capRaw);
      if (((al_len(utoks) < 4n) || (!(al_truthy(xarUintStrP(nth(0n, utoks))))) || (!(al_truthy(xarUintStrP(nth(1n, utoks))))) || (!(al_truthy(xarUintStrP(nth(3n, utoks))))) || (!(al_len(capS) === 16n)) || (!(al_truthy(xarStrAllBytesLoop(capS, 0n, 16n, xarHexCharP)))))) {
        return [null, null, null];
      } else {
        const ruid = nth(0n, utoks);
        const euid = nth(1n, utoks);
        const fsuid = nth(3n, utoks);
        const lastNib = xarHexVal(al_at(capS, 15n));
        const unpriv = (al_equal(ruid, euid) && (al_equal(euid, fsuid) && (al_bool((!(al_equal(euid, "0")))) && (al_bool((lastNib >= 0n)) && al_bool(((lastNib & 6n) === 0n))))));
        return [true, euid, unpriv];
      }
    }
  }
}

/** Skip k single-space-delimited fields starting at pos within [pos, end), returning the start index of the next field or -1. */
function xarSkipSpacesLoop(buf, pos, end, k) {
  if ((k <= 0n)) {
    return pos;
  } else if ((pos >= end)) {
    return -1n;
  } else {
    const sp = bytesFindByte(buf, pos, 32n);
    if (((sp < 0n) || (sp >= end))) {
      return -1n;
    } else {
      return xarSkipSpacesLoop(buf, al_wrap((sp + 1n)), end, al_wrap((k - 1n)));
    }
  }
}

/** Test in-place (zero allocations) whether buf[mp-s..mp-e) is a path-boundary prefix of canonical path p. */
function xarMountPrefixAtP(buf, mpS, mpE, p, plen) {
  const mlen = al_wrap((mpE - mpS));
  if ((mlen <= 0n)) {
    return null;
  } else if (((mlen === 1n) && (al_at(buf, mpS) === 47n))) {
    return xarAbsPathP(p);
  } else if ((mlen > plen)) {
    return null;
  } else if ((mlen === plen)) {
    return xarMatchAtLoop(buf, mpS, p, 0n, mlen);
  } else {
    return ((al_at(p, mlen) === 47n) ? xarMatchAtLoop(buf, mpS, p, 0n, mlen) : null);
  }
}

/** Find the filesystem type token immediately following " - " within a single /proc/self/mountinfo line slice. */
function xarMountinfoFstypeInLine(buf, pos, end) {
  const dash = xarStrFindLoop(buf, pos, al_wrap((end - 3n)), " - ", 3n);
  if ((dash < 0n)) {
    return null;
  } else {
    const ftS = al_wrap((dash + 3n));
    const sp = bytesFindByte(buf, ftS, 32n);
    const ftE = (((sp < 0n) || (sp > end)) ? end : sp);
    if ((ftE > ftS)) {
      return al_sub(buf, ftS, ftE);
    } else {
      return null;
    }
  }
}

/** Scan raw /proc/self/mountinfo bytes line-by-line with zero allocations for non-matching lines to find the longest mount for p. */
function xarMountScanLoop(buf, pos, n, p, plen, best, bestLen) {
  if ((pos >= n)) {
    return best;
  } else {
    const nl = bytesFindByte(buf, pos, 10n);
    const end = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    const mpS = xarSkipSpacesLoop(buf, pos, end, 4n);
    if ((mpS < 0n)) {
      return xarMountScanLoop(buf, nxt, n, p, plen, best, bestLen);
    } else {
      const mpE = bytesFindByte(buf, mpS, 32n);
      if (((mpE < 0n) || (mpE >= end))) {
        return xarMountScanLoop(buf, nxt, n, p, plen, best, bestLen);
      } else {
        const mlen = al_wrap((mpE - mpS));
        if (((mlen >= bestLen) && al_truthy(xarMountPrefixAtP(buf, mpS, mpE, p, plen)))) {
          const optS = al_wrap((mpE + 1n));
          const optE0 = bytesFindByte(buf, optS, 32n);
          const optE = (((optE0 < 0n) || (optE0 > end)) ? end : optE0);
          const ft = xarMountinfoFstypeInLine(buf, optE, end);
          if (((ft === null) || (bytesFindByte(buf, mpS, 92n) >= 0n))) {
            if (((!(ft === null)) && (bytesFindByte(buf, mpS, 92n) >= mpE))) {
              return xarMountScanLoop(buf, nxt, n, p, plen, [al_sub(buf, optS, optE), ft], mlen);
            } else {
              return xarMountScanLoop(buf, nxt, n, p, plen, best, bestLen);
            }
          } else {
            return xarMountScanLoop(buf, nxt, n, p, plen, [al_sub(buf, optS, optE), ft], mlen);
          }
        } else {
          return xarMountScanLoop(buf, nxt, n, p, plen, best, bestLen);
        }
      }
    }
  }
}

/** Read /proc/self/mountinfo raw bytes once with zero forks for fast on-demand mount lookups. */
/** @caps (!fs-ro !try) */
function xarLoadMountinfo() {
  const r = xarTryReadFile("/proc/self/mountinfo");
  if (al_truthy(head(r))) {
    return tail(r);
  } else {
    return null;
  }
}

/** Check whether a comma-separated mount option string contains an exact option token (e.g. "noexec"). */
function xarMountHasOptLoop(opts, pos, n, target, tlen) {
  if ((pos >= n)) {
    return null;
  } else {
    const comma = bytesFindByte(opts, pos, 44n);
    const end = ((comma < 0n) ? n : comma);
    const olen = al_wrap((end - pos));
    const nxt = ((comma < 0n) ? n : al_wrap((comma + 1n)));
    if (((olen === tlen) && al_truthy(xarMatchAtLoop(opts, pos, target, 0n, tlen)))) {
      return true;
    } else {
      return xarMountHasOptLoop(opts, nxt, n, target, tlen);
    }
  }
}

/** Identify standard local Linux filesystems where kernel POSIX DAC strictly enforces mode 0700/0600 ownership. */
function xarPosixDacFstypeP(ft) {
  return (al_equal(ft, "ext4") || (al_equal(ft, "btrfs") || (al_equal(ft, "xfs") || (al_equal(ft, "tmpfs") || (al_equal(ft, "ext3") || (al_equal(ft, "ext2") || (al_equal(ft, "ramfs") || (al_equal(ft, "zfs") || (al_equal(ft, "f2fs") || (al_equal(ft, "jfs") || (al_equal(ft, "bcachefs") || (al_equal(ft, "reiserfs") || al_equal(ft, "overlay")))))))))))));
}

/** Return true only when mountinfo confirms path resides on a strict POSIX-DAC local filesystem. */
function xarPosixDacMountP(mntBuf, canonPath) {
  if (((mntBuf === null) || (!al_truthy(xarAbsPathP(canonPath))) || al_truthy(xarStrContainsP(canonPath, " ")) || al_truthy(xarStrContainsP(canonPath, "\\")))) {
    return null;
  } else {
    const hit = xarMountScanLoop(mntBuf, 0n, al_len(mntBuf), canonPath, al_len(canonPath), null, -1n);
    if ((hit === null)) {
      return null;
    } else {
      return xarPosixDacFstypeP(al_at(hit, 1n));
    }
  }
}

/** Return true only when mountinfo confirms path's mount does not carry the noexec option. */
function xarMountExecOkP(mntBuf, canonPath) {
  if (((mntBuf === null) || (!al_truthy(xarAbsPathP(canonPath))) || al_truthy(xarStrContainsP(canonPath, " ")) || al_truthy(xarStrContainsP(canonPath, "\\")))) {
    return null;
  } else {
    const hit = xarMountScanLoop(mntBuf, 0n, al_len(mntBuf), canonPath, al_len(canonPath), null, -1n);
    if ((hit === null)) {
      return null;
    } else {
      const opts = al_at(hit, 0n);
      return al_bool((!(al_truthy(xarMountHasOptLoop(opts, 0n, al_len(opts), "noexec", 6n)))));
    }
  }
}

/** Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG). */
function xarRegStatP(st) {
  return (al_bool((!(st === null))) && (al_bool((!(al_truthy(nth(3n, st))))) && al_bool(((nth(2n, st) & 61440n) === 32768n))));
}

/** Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR). */
function xarDirStatP(st) {
  return (al_bool((!(st === null))) && (al_bool((!(nth(3n, st) === null))) && al_bool(((nth(2n, st) & 61440n) === 16384n))));
}

/** Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK). */
function xarSymlinkStatP(st) {
  return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)));
}

/** Check via sys-stat that a path exists and is a regular file (S_IFREG). */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xarRegularFileP(path) {
  return xarRegStatP(sysStat(path));
}

/** Check via sys-stat that a path exists and is a directory. */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xarDirP(path) {
  return xarDirStatP(sysStat(path));
}

/** Check via sys-stat that a non-directory path has at least one execute permission bit. */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xarExecutableP(path) {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n)))));
}

/** Verify via shell test -x that the current user actually has execute permission on path. */
/** @param {string} path @caps !exec @returns {boolean} */
function xarExecOkSlowP(path) {
  return al_bool((nth(0n, sysExec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")) === 0n));
}

/** Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount. */
/** @param {string} path @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {boolean} */
function xarExecOkP(path, mnts) {
  const st = sysStat(path);
  if ((!al_truthy(xarRegStatP(st)))) {
    return null;
  } else if (((nth(2n, st) & 73n) === 0n)) {
    return null;
  } else if (((nth(2n, st) & 73n) === 73n)) {
    const rp = xarRealpath(path);
    if (((!(rp === null)) && al_truthy(xarMountExecOkP(mnts, rp)))) {
      return true;
    } else {
      return xarExecOkSlowP(path);
    }
  } else {
    return xarExecOkSlowP(path);
  }
}

/** Read physical current working directory via sys-getcwd under xa-try, returning nil on error. */
/** @caps (!fs-ro !try) @returns {unknown} */
function xarTryGetcwd() {
  const r = xaTry((() => {
  return sysGetcwd();
}));
  if ((al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok")) && al_truthy(xarAbsPathP(al_vec_get_or(r, 1n, null))))) {
    return al_vec_get_or(r, 1n, null);
  } else {
    return null;
  }
}

/** Iteratively resolve path segments from root '/', enforcing intermediate directory existence and following symlinks up to 40 hops. */
/** @param {string} cur @param {XarStrList} segs @param {bigint} hops @caps !fs-ro @returns {unknown} */
function xarRealpathLoop(cur, segs, hops) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    return cur;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xarRealpathLoop(cur, rem, hops);
    } else if (al_equal(seg, "..")) {
      if ((!al_truthy(xarDirStatP(sysLstat(cur))))) {
        return null;
      } else {
        return xarRealpathLoop(xarDirname(cur), rem, hops);
      }
    } else {
      const next = xarPathJoin(cur, seg);
      const st = sysLstat(next);
      if (al_truthy(xarSymlinkStatP(st))) {
        const tgt = sysReadlink(next);
        if (((tgt === null) || (al_len(tgt) === 0n) || al_truthy(xarHasBadCtrlP(tgt)))) {
          return null;
        } else {
          const tsegs = xarSplitSlashes(tgt);
          if (al_truthy(xarAbsPathP(tgt))) {
            return xarRealpathLoop("/", append(tsegs, rem), al_wrap((hops + 1n)));
          } else {
            return xarRealpathLoop(cur, append(tsegs, rem), al_wrap((hops + 1n)));
          }
        }
      } else if ((rem === null)) {
        return next;
      } else if (al_truthy(xarDirStatP(st))) {
        return xarRealpathLoop(next, rem, hops);
      } else {
        return null;
      }
    }
  }
}

/** Resolve canonical absolute path with zero subprocess forks using sys-getcwd, sys-lstat, and sys-readlink. */
/** @param {unknown} path @caps (!fs-ro !try) @returns {unknown} */
function xarRealpath(path) {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xarHasBadCtrlP(path)))) {
    return null;
  } else {
    const wantDir = (al_bool((al_len(path) > 1n)) && al_bool((al_at(path, al_wrap((al_len(path) - 1n))) === 47n)));
    const res = (al_truthy(xarAbsPathP(path)) ? xarRealpathLoop("/", xarSplitSlashes(path), 0n) : (() => {
  const cwd = xarTryGetcwd();
  if ((cwd === null)) {
    return null;
  } else {
    return xarRealpathLoop("/", xarSplitSlashes(xarPathJoin(cwd, path)), 0n);
  }
})());
    if ((res === null)) {
      return null;
    } else if ((al_truthy(wantDir) && (!al_truthy(xarDirP(res))))) {
      return null;
    } else {
      return res;
    }
  }
}

/** Return POSIX logical CWD ($PWD when valid existing directory resolving to physical CWD, else sys-getcwd) with zero forks. */
/** @param {unknown} procEnv @caps (!fs-ro !exec !try) @returns {unknown} */
function xarLogicalCwd(procEnv) {
  const phys = xarTryGetcwd();
  if ((phys === null)) {
    return null;
  } else {
    const pwdRaw = xarGetenv(procEnv, "PWD");
    if (((!(pwdRaw === null)) && al_truthy(xarAbsPathP(pwdRaw)) && (!al_truthy(xarHasBadCtrlP(pwdRaw))))) {
      const pwdClean = xarStripTrailingSlashes(pwdRaw, al_len(pwdRaw));
      if (((!al_truthy(xarHasDotSegP(xarSplitSlashes(pwdClean)))) && al_truthy(xarDirP(pwdClean)) && al_equal(xarRealpath(pwdClean), phys))) {
        return pwdClean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/** Walk every prefix component of an absolute path via sys-lstat and return the first symlink component found. */
/** @param {string} cur @param {XarStrList} segs @caps !fs-ro @returns {unknown} */
function xarWalkSymlinkSegs(cur, segs) {
  if ((segs === null)) {
    return null;
  } else {
    const next = xarPathJoin(cur, head(segs));
    const st = sysLstat(next);
    if (al_truthy(xarSymlinkStatP(st))) {
      return next;
    } else {
      return xarWalkSymlinkSegs(next, tail(segs));
    }
  }
}

/** Check both raw and lexically-collapsed prefixes of an absolute path so ghost/../sym traversal cannot evade symlink guards. */
/** @param {string} absPath @caps !fs-ro @returns {unknown} */
function xarCheckAbsSymlinkHit(absPath) {
  const rawSegs = xarSplitSlashes(absPath);
  const rawHit = xarWalkSymlinkSegs("/", rawSegs);
  if ((!(rawHit === null))) {
    return rawHit;
  } else if (al_truthy(xarHasDotSegP(rawSegs))) {
    return xarWalkSymlinkSegs("/", xarNormAbsSegsLoop(rawSegs, null));
  } else {
    return null;
  }
}

/** Collapse "." and ".." segments lexically on a relative path segment list while preserving leading ".." traversals. */
/** @param {XarStrList} segs @param {XarStrList} stk @returns {XarStrList} */
function xarNormRelSegsLoop(segs, stk) {
  if ((segs === null)) {
    return reverse(stk);
  } else {
    const s = head(segs);
    const rem = tail(segs);
    if ((al_equal(s, "") || al_equal(s, "."))) {
      return xarNormRelSegsLoop(rem, stk);
    } else if (al_equal(s, "..")) {
      if (((!(stk === null)) && (!(al_equal(head(stk), ".."))))) {
        return xarNormRelSegsLoop(rem, tail(stk));
      } else {
        return xarNormRelSegsLoop(rem, cons("..", stk));
      }
    } else {
      return xarNormRelSegsLoop(rem, cons(s, stk));
    }
  }
}

/** Check both raw and lexically-collapsed prefixes of a relative path without prepending $PWD. */
/** @param {string} relPath @caps !fs-ro @returns {unknown} */
function xarCheckRelSymlinkHit(relPath) {
  const rawSegs = xarSplitSlashes(relPath);
  const rawHit = xarWalkSymlinkSegs("", rawSegs);
  if ((!(rawHit === null))) {
    return rawHit;
  } else if (al_truthy(xarHasDotSegP(rawSegs))) {
    return xarWalkSymlinkSegs("", xarNormRelSegsLoop(rawSegs, null));
  } else {
    return null;
  }
}

/** Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths. */
/** @param {unknown} path @caps !fs-ro @returns {unknown} */
function xarModPathSymlinkHit(path) {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xarHasBadCtrlP(path))) {
    return path;
  } else {
    const clean = xarStripTrailingSlashes(path, al_len(path));
    if (al_truthy(xarAbsPathP(clean))) {
      return xarCheckAbsSymlinkHit(clean);
    } else {
      return xarCheckRelSymlinkHit(clean);
    }
  }
}

/** Walk every prefix component of a writable cache path (expanding logical $PWD for relative paths) via sys-lstat and return the first symlink found. */
/** @param {unknown} path @param {unknown} procEnv @caps (!fs-ro !exec !try) @returns {unknown} */
function xarPathSymlinkHit(path, procEnv) {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xarHasBadCtrlP(path))) {
    return path;
  } else {
    const clean = xarStripTrailingSlashes(path, al_len(path));
    if (al_truthy(xarAbsPathP(clean))) {
      return xarCheckAbsSymlinkHit(clean);
    } else {
      const lcwd = xarLogicalCwd(procEnv);
      if ((lcwd === null)) {
        return path;
      } else {
        return xarCheckAbsSymlinkHit(xarPathJoin(lcwd, clean));
      }
    }
  }
}

/** Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe, falling back to argv0. */
/** @param {string} argv0 @caps (!fs-ro !try) @returns {string} */
function xarRealSelfExe(argv0) {
  const lnk = sysReadlink("/proc/self/exe");
  if (((!(lnk === null)) && (al_len(lnk) > 1n) && al_truthy(xarAbsPathP(lnk)))) {
    return lnk;
  } else if (al_truthy(xarAbsPathP(argv0))) {
    const rp = xarRealpath(argv0);
    if ((!(rp === null))) {
      return rp;
    } else {
      return argv0;
    }
  } else {
    return "";
  }
}

/** Return the canonical directory containing the running executable, or "" when unknown. */
/** @param {string} argv0 @caps (!fs-ro !try) @returns {string} */
function xarRealSelfDir(argv0) {
  const exe = xarRealSelfExe(argv0);
  if (al_truthy(xarAbsPathP(exe))) {
    return xarDirname(exe);
  } else {
    return "";
  }
}

/** Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking. */
/** @param {string} name @caps (!fs-ro !exec) @returns {unknown} */
function xarWhich(name) {
  const ex = sysExec(["/bin/sh", "-c", "p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) [ -x \"$p\" ] && printf %s \"$p\" ;; esac", "_", name], "");
  const rc = nth(0n, ex);
  const out = xarStripOneNl(nth(1n, ex));
  if (((rc === 0n) && al_truthy(xarAbsPathP(out)) && al_truthy(xarRegularFileP(out)) && al_truthy(xarExecutableP(out)))) {
    return out;
  } else {
    return null;
  }
}

/** Join candidate binary names onto an absolute directory path for sibling probing. */
/** @param {string} dir @param {XarStrList} names @param {XarStrList} acc @returns {XarStrList} */
function xarJoinAbsAll(dir, names, acc) {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const p = (al_truthy(xarAbsPathP(dir)) ? xarPathJoin(dir, head(names)) : "");
    return xarJoinAbsAll(dir, tail(names), cons(p, acc));
  }
}

/** Return the first regular, executable path from a candidate list, canonicalizing hits via zero-fork xar-realpath. */
/** @param {XarStrList} paths @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {unknown} */
function xarProbeExec(paths, mnts) {
  if ((paths === null)) {
    return null;
  } else {
    const p = head(paths);
    if (((!(p === null)) && (al_len(p) > 0n) && al_truthy(xarExecOkP(p, mnts)))) {
      const rp = xarRealpath(p);
      if ((!(rp === null))) {
        return rp;
      } else {
        return p;
      }
    } else {
      return xarProbeExec(tail(paths), mnts);
    }
  }
}

/** Search candidate binary names on trusted PATH and return the first hit. */
/** @param {XarStrList} names @caps (!fs-ro !exec) @returns {unknown} */
function xarWhichFirst(names) {
  if ((names === null)) {
    return null;
  } else {
    const hit = xarWhich(head(names));
    if ((!(hit === null))) {
      return hit;
    } else {
      return xarWhichFirst(tail(names));
    }
  }
}

/** Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH), canonicalizing relative hits. */
/** @param {unknown} explicit @param {string} selfDir @param {XarStrList} names @param {XarStrList} relFallbacks @param {string} label @param {string} flag @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarResolveTool(explicit, selfDir, names, relFallbacks, label, flag, mnts) {
  if ((!(explicit === null))) {
    if (((al_len(explicit) === 0n) || al_truthy(xarHasBadCtrlP(explicit)))) {
      return cons(null, (label + " binary path is invalid"));
    } else {
      const ep = xarExplicitPath(explicit);
      if ((!al_truthy(xarRegularFileP(ep)))) {
        return cons(null, (label + " binary not found: " + explicit));
      } else if ((!(al_truthy(xarExecOkP(ep, mnts))))) {
        return cons(null, (label + " binary is not executable: " + explicit));
      } else {
        const rp = xarRealpath(ep);
        return cons(true, ((!(rp === null)) ? rp : ep));
      }
    }
  } else {
    const sib = xarProbeExec(xarJoinAbsAll(selfDir, names, null), mnts);
    if ((!(sib === null))) {
      return cons(true, sib);
    } else {
      const rel = xarProbeExec(relFallbacks, mnts);
      if ((!(rel === null))) {
        return cons(true, rel);
      } else {
        const wh = xarWhichFirst(names);
        if ((!(wh === null))) {
          return cons(true, wh);
        } else {
          return cons(null, ("no native " + al_list_head_or(names, label) + " found (pass " + flag + " <path> or run 'make all')"));
        }
      }
    }
  }
}

/** Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers. */
/** @param {string} selfDir @param {string} cliPath @caps (!fs-ro !try) @returns {unknown} */
function xarDetectRepoRoot(selfDir, cliPath) {
  const selfParent = ((al_truthy(xarAbsPathP(selfDir)) && al_equal(xarBasename(selfDir), "build")) ? xarDirname(selfDir) : null);
  const cliDir = (al_truthy(xarAbsPathP(cliPath)) ? xarDirname(cliPath) : "");
  const cliParent = ((al_truthy(xarAbsPathP(cliDir)) && al_equal(xarBasename(cliDir), "build")) ? xarDirname(cliDir) : null);
  if (((!(selfParent === null)) && al_truthy(xarDirP(selfParent)))) {
    return selfParent;
  } else if (((!(cliParent === null)) && al_truthy(xarDirP(cliParent)))) {
    return cliParent;
  } else {
    const cwd = xarTryGetcwd();
    if (((!(cwd === null)) && (al_truthy(xarRegularFileP(xarPathJoin(cwd, "src/xa_compiler_all.aln"))) || al_truthy(xarRegularFileP(xarPathJoin(cwd, "lib/macros.aln")))))) {
      return cwd;
    } else {
      return null;
    }
  }
}

/** Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free. */
/** @param {unknown} explicit @param {unknown} repoRoot @caps !fs-ro @returns {XarResult} */
function xarResolveLibDir(explicit, repoRoot) {
  if ((!(explicit === null))) {
    if (((al_len(explicit) === 0n) || al_truthy(xarHasBadCtrlP(explicit)))) {
      return cons(null, ("--lib-dir is invalid: " + explicit));
    } else {
      const shit = xarModPathSymlinkHit(explicit);
      if ((!(shit === null))) {
        return cons(null, ("Security error: refusing symlinked --lib-dir path: " + shit));
      } else if ((!al_truthy(xarDirP(explicit)))) {
        return cons(null, ("--lib-dir is not an existing directory: " + explicit));
      } else {
        return cons(true, explicit);
      }
    }
  } else if ((repoRoot === null)) {
    return cons(true, null);
  } else {
    const cand = xarPathJoin(repoRoot, "lib");
    if ((al_truthy(xarDirP(cand)) && (xarModPathSymlinkHit(cand) === null))) {
      return cons(true, cand);
    } else {
      return cons(true, null);
    }
  }
}

/** Create a mode-0700 private temporary directory under $TMPDIR or /tmp. */
/** @param {string} pfx @caps !exec @returns {XarResult} */
function xarMktempDir(pfx) {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", pfx], "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if (((rc === 0n) && (al_len(out) > 0n))) {
    return cons(true, out);
  } else {
    return cons(null, "failed to create private temporary directory");
  }
}

/** Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem. */
/** @param {string} parent @param {string} pfx @caps !exec @returns {XarResult} */
function xarMktempDirIn(parent, pfx) {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", parent, pfx], "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if (((rc === 0n) && (al_len(out) > 0n))) {
    return cons(true, out);
  } else {
    return cons(null, "failed to create staging directory in cache");
  }
}

/** Recursively delete a temporary directory created by alien-run. */
/** @param {unknown} dir @caps !exec @returns {unknown} */
function xarRmTempDir(dir) {
  if (((!(dir === null)) && (al_len(dir) > 0n))) {
    const _ = sysExec(["rm", "-rf", "--", dir], "");
    return null;
  } else {
    return null;
  }
}

/** Compute stable zero-fork stat fingerprints (canonical-path:size:mtime:mode) for compiler and CLI binaries via sys-stat. */
/** @param {string} compiler @param {string} cli @caps (!fs-ro !try) @returns {XarResult} */
function xarStatFingerprint(compiler, cli) {
  const st1 = sysStat(compiler);
  const st2 = sysStat(cli);
  if (((st1 === null) || (st2 === null))) {
    return cons(null, "failed to stat compiler/CLI binaries for cache fingerprint");
  } else {
    const rp1 = xarRealpath(compiler);
    const rp2 = xarRealpath(cli);
    const p1 = ((!(rp1 === null)) ? rp1 : compiler);
    const p2 = ((!(rp2 === null)) ? rp2 : cli);
    return cons(true, (p1 + ":" + String(nth(0n, st1)) + ":" + String(nth(1n, st1)) + ":" + String(nth(2n, st1)) + "\n" + p2 + ":" + String(nth(0n, st2)) + ":" + String(nth(1n, st2)) + ":" + String(nth(2n, st2))));
  }
}

/** Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg). */
/** @param {string} src @returns {XarResult} */
function xarParseLisp(src) {
  const r = tryParseLisp(src);
  if (al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))) {
    return cons(true, al_vec_get_or(r, 1n, null));
  } else {
    return cons(null, xarLcFirst(al_vec_get_or(r, 1n, "")));
  }
}

/** Fold an ASCII uppercase byte (A-Z) to lowercase (a-z). */
/** @param {bigint} c @returns {bigint} */
function xarAsciiTolower(c) {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Test whether the 6 bytes at index i spell 'import' case-insensitively. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarImportAtP(s, i, n) {
  return (al_bool((al_wrap((i + 6n)) <= n)) && (al_bool((xarAsciiTolower(al_at(s, i)) === 105n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 1n)))) === 109n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 2n)))) === 112n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 3n)))) === 111n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 4n)))) === 114n)) && al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 5n)))) === 116n))))))));
}

/** Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarMayHaveImportLoop(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xarImportAtP(s, i, n))) {
    return true;
  } else if ((al_at(s, i) === 124n)) {
    return true;
  } else if ((al_at(s, i) === 92n)) {
    return true;
  } else {
    return xarMayHaveImportLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if source text could contain an (import ...) form and needs AST import scanning. */
/** @param {unknown} s @returns {boolean} */
function xarMayHaveImportP(s) {
  if ((s === null)) {
    return null;
  } else {
    return xarMayHaveImportLoop(s, 0n, al_len(s));
  }
}

/** Check whether a byte is a valid leading character of a module segment (letter or underscore). */
/** @param {bigint} c @returns {boolean} */
function xarModSegStartP(c) {
  return ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n))));
}

/** Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen). */
/** @param {bigint} c @returns {boolean} */
function xarModSegCharP(c) {
  return al_or(xarModSegStartP(c), () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n))));
}

/** Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset). */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} segLen @param {bigint} segCnt @returns {boolean} */
function xarValidModNameLoop(s, i, n, segLen, segCnt) {
  if ((i >= n)) {
    return (al_bool((segLen > 0n)) && al_bool((segCnt <= 8n)));
  } else {
    const c = al_at(s, i);
    if ((c === 46n)) {
      if (((segLen === 0n) || (segCnt >= 8n))) {
        return null;
      } else {
        return xarValidModNameLoop(s, al_wrap((i + 1n)), n, 0n, al_wrap((segCnt + 1n)));
      }
    } else if ((segLen === 0n)) {
      if (al_truthy(xarModSegStartP(c))) {
        return xarValidModNameLoop(s, al_wrap((i + 1n)), n, 1n, segCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xarModSegCharP(c))) {
      return xarValidModNameLoop(s, al_wrap((i + 1n)), n, al_wrap((segLen + 1n)), segCnt);
    } else {
      return null;
    }
  }
}

/** Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...). */
/** @param {unknown} name @returns {boolean} */
function xarValidModNameP(name) {
  if (((name === null) || (!stringp(name)))) {
    return null;
  } else {
    const n = al_len(name);
    if (((n === 0n) || (n > 64n))) {
      return null;
    } else {
      return xarValidModNameLoop(name, 0n, n, 0n, 1n);
    }
  }
}

/** Tail-recursively split a validated dotted module name on '.' into relative path segments. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XarStrList} acc @returns {XarStrList} */
function xarSplitModSegsLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xarSplitModSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xarSplitModSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a module name like 'exp.sh' into relative directory and filename segments. */
/** @param {string} name @returns {XarStrList} */
function xarSplitModSegs(name) {
  return xarSplitModSegsLoop(name, 0n, al_len(name), 0n, null);
}

/** Walk module segments below an already-validated root via sys-lstat, refusing symlinks and non-regular leaves. */
/** @param {string} cur @param {XarStrList} segs @caps !fs-ro @returns {XarTagResult} */
function xarProbeModSegsLoop(cur, segs) {
  if ((tail(segs) === null)) {
    const leaf = xarPathJoin(cur, (head(segs) + ".aln"));
    const st = sysLstat(leaf);
    if ((st === null)) {
      return cons(sym("missing"), null);
    } else if (al_truthy(xarSymlinkStatP(st))) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + leaf));
    } else if ((!al_truthy(xarRegStatP(st)))) {
      return cons(sym("sec"), ("Security error: module path is not a regular file: " + leaf));
    } else {
      return cons(sym("ok"), leaf);
    }
  } else {
    const next = xarPathJoin(cur, head(segs));
    const st = sysLstat(next);
    if ((st === null)) {
      return cons(sym("missing"), null);
    } else if (al_truthy(xarSymlinkStatP(st))) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + next));
    } else if ((!al_truthy(xarDirStatP(st)))) {
      return cons(sym("missing"), null);
    } else {
      return xarProbeModSegsLoop(next, tail(segs));
    }
  }
}

/** Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks. */
/** @param {unknown} root @param {XarStrList} segs @caps !fs-ro @returns {XarTagResult} */
function xarProbeOneModRoot(root, segs) {
  if (((root === null) || (al_len(root) === 0n))) {
    return cons(sym("missing"), null);
  } else {
    const clean = xarStripTrailingSlashes(root, al_len(root));
    const shit = xarModPathSymlinkHit(clean);
    if ((!(shit === null))) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + shit));
    } else {
      const st = sysLstat(clean);
      if ((!al_truthy(xarDirStatP(st)))) {
        return cons(sym("missing"), null);
      } else {
        return xarProbeModSegsLoop(clean, segs);
      }
    }
  }
}

/** Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks. */
/** @param {string} entryDir @param {unknown} libDir @param {XarStrList} segs @caps !fs-ro @returns {XarTagResult} */
function xarProbeModRoots(entryDir, libDir, segs) {
  if (al_truthy(xarHasBadCtrlP(entryDir))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + entryDir));
  } else if (((!(libDir === null)) && al_truthy(xarHasBadCtrlP(libDir)))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + libDir));
  } else {
    const r1 = xarProbeOneModRoot(entryDir, segs);
    if ((!(al_eq(head(r1), sym("missing"))))) {
      return r1;
    } else if ((!(libDir === null))) {
      return xarProbeOneModRoot(libDir, segs);
    } else {
      return cons(sym("missing"), null);
    }
  }
}

/** Locate an imported module file by probing the script's directory first and --lib-dir second. */
/** @param {string} modName @param {string} entryDir @param {unknown} libDir @caps !fs-ro @returns {XarTagResult} */
function xarFindModFile(modName, entryDir, libDir) {
  if ((!al_truthy(xarValidModNameP(modName)))) {
    return cons(sym("err"), ("Security error: invalid module name: " + modName));
  } else {
    const segs = xarSplitModSegs(modName);
    const r = xarProbeModRoots(entryDir, libDir, segs);
    if (al_eq(head(r), sym("ok"))) {
      return r;
    } else if (al_eq(head(r), sym("sec"))) {
      return cons(sym("err"), tail(r));
    } else if ((!(libDir === null))) {
      return cons(sym("err"), ("Module error: module '" + modName + "' not found in " + entryDir + " or " + libDir));
    } else {
      return cons(sym("err"), ("Module error: module '" + modName + "' not found in " + entryDir));
    }
  }
}

/** Format a non-symbol (import ...) argument for error diagnostics. */
/** @param {unknown} arg @returns {string} */
function xarFormatBadModArg(arg) {
  if (stringp(arg)) {
    return arg;
  } else if ((arg === null)) {
    return "nil";
  } else if (al_eq(arg, true)) {
    return "t";
  } else if (symbolp(arg)) {
    return String(arg);
  } else {
    return formatSexp(arg);
  }
}

/** Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports. */
/** @param {unknown} form @param {unknown} curMod @param {XarStrSet} seenImps @param {XarStrList} impsRev @returns {XarResult} */
function xarCheckImportForm(form, curMod, seenImps, impsRev) {
  if ((!pairp(tail(form)))) {
    return cons(null, "Security error: invalid module name: ");
  } else {
    const arg = head(tail(form));
    if ((!symbolp(arg))) {
      return cons(null, ("Security error: invalid module name: " + xarFormatBadModArg(arg)));
    } else {
      const nm = String(arg);
      if ((!al_truthy(xarValidModNameP(nm)))) {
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

/** Scan direct child forms inside a (module ...) block to collect its (import ...) declarations. */
/** @param {unknown} forms @param {unknown} curMod @param {XarStrSet} seenImps @param {XarStrList} impsRev @returns {XarResult} */
function xarScanModChildren(forms, curMod, seenImps, impsRev) {
  if ((!pairp(forms))) {
    return cons(true, cons(seenImps, impsRev));
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xarLetOk((ir(xarCheckImportForm(f, curMod, seenImps, impsRev)))(), xarScanModChildren(tail(forms), curMod, head(ir), tail(ir)));
    } else {
      return xarScanModChildren(tail(forms), curMod, seenImps, impsRev);
    }
  }
}

/** Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names. */
/** @param {unknown} forms @param {XarStrSet} inlines @param {XarStrSet} seenImps @param {XarStrList} impsRev @returns {XarResult} */
function xarScanAstModsLoop(forms, inlines, seenImps, impsRev) {
  if ((!pairp(forms))) {
    return cons(true, [inlines, reverse(impsRev)]);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("module")))) {
      const mname = ((pairp(tail(f)) && symbolp(head(tail(f)))) ? String(head(tail(f))) : null);
      const in2 = ((!(mname === null)) ? mapPut(inlines, mname, true) : inlines);
      return xarLetOk((cr((pairp(tail(f)) ? xarScanModChildren(tail(tail(f)), mname, seenImps, impsRev) : cons(true, cons(seenImps, impsRev)))))(), xarScanAstModsLoop(tail(forms), in2, head(cr), tail(cr)));
    } else if ((pairp(f) && al_eq(head(f), sym("import")))) {
      return xarLetOk((ir(xarCheckImportForm(f, null, seenImps, impsRev)))(), xarScanAstModsLoop(tail(forms), inlines, head(ir), tail(ir)));
    } else {
      return xarScanAstModsLoop(tail(forms), inlines, seenImps, impsRev);
    }
  }
}

/** Extract inline module names and ordered external import names from parsed top-level AST forms. */
/** @param {unknown} forms @returns {XarResult} */
function xarScanAstModsImports(forms) {
  return xarScanAstModsLoop(forms, new Map(), new Map(), null);
}

/** Filter out inline-defined modules from an import list so only external file dependencies remain. */
/** @param {XarStrList} imps @param {XarStrSet} inlines @param {XarStrList} acc @returns {XarStrList} */
function xarFilterExtImportsLoop(imps, inlines, acc) {
  if ((imps === null)) {
    return reverse(acc);
  } else {
    const m = head(imps);
    if (inlines.has(m)) {
      return xarFilterExtImportsLoop(tail(imps), inlines, acc);
    } else {
      return xarFilterExtImportsLoop(tail(imps), inlines, cons(m, acc));
    }
  }
}

/** Format a circular import chain from the active DFS stack for diagnostics. */
/** @param {XarStrList} active @param {string} target @param {XarStrList} acc @returns {string} */
function xarFormatCycleLoop(active, target, acc) {
  if ((active === null)) {
    return stringJoin(cons(target, acc), " -> ");
  } else {
    const m = head(active);
    if (al_equal(m, target)) {
      return stringJoin(cons(m, acc), " -> ");
    } else {
      return xarFormatCycleLoop(tail(active), target, cons(m, acc));
    }
  }
}

/** Push pending ('visit mod depth) frames onto the explicit iterative DFS stack. */
/** @param {XarStrList} imps @param {bigint} depth @param {readonly unknown[]} stack @returns {readonly unknown[]} */
function xarPushVisitFrames(imps, depth, stack) {
  if ((imps === null)) {
    return stack;
  } else {
    return xarPushVisitFrames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack));
  }
}

/** Parse an Alien source file purely and extract its inline module names and import list. */
/** @param {string} path @param {string} txt @returns {XarResult} */
function xarScanFileImports(path, txt) {
  return xarLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xarParseLisp(txt))(), xarScanAstModsImports(forms));
}

/** Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards. */
/** @param {readonly unknown[]} stack @param {XarStrSet} visiting @param {XarStrList} active @param {XarStrSet} visited @param {bigint} cnt @param {readonly XarVecRes[]} orderedRev @param {string} entryDir @param {unknown} libDir @caps (!fs-ro !try) @returns {XarResult} */
function xarResolveDfsLoop(stack, visiting, active, visited, cnt, orderedRev, entryDir, libDir) {
  if ((stack === null)) {
    return cons(true, reverse(orderedRev));
  } else {
    const fr = head(stack);
    const rem = tail(stack);
    const tag = head(fr);
    const mname = nth(1n, fr);
    if (al_eq(tag, sym("finish"))) {
      const mpath = nth(2n, fr);
      const mtxt = nth(3n, fr);
      return xarResolveDfsLoop(rem, mapDel(visiting, mname), tail(active), mapPut(visited, mname, true), cnt, cons([mname, mpath, mtxt], orderedRev), entryDir, libDir);
    } else {
      const depth = nth(2n, fr);
      if (visited.has(mname)) {
        return xarResolveDfsLoop(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir);
      } else if (visiting.has(mname)) {
        return cons(null, ("Module error: circular import detected: " + xarFormatCycleLoop(active, mname, [mname])));
      } else if ((depth > 64n)) {
        return cons(null, "Module error: import recursion depth exceeds limit (64)");
      } else if ((cnt >= 256n)) {
        return cons(null, "Module error: resolved module count exceeds limit (256)");
      } else {
        return xarLetErrWith(e(cons(null, e)), (mpath(xarFindModFile(mname, entryDir, libDir)))(), xarLetOk(mtxt(xarTryReadFile(mpath))(info(xarScanFileImports(mpath, mtxt))), (() => {
  const inlines = al_vec_get_or(info, 0n, new Map());
  const imps = al_vec_get_or(info, 1n, null);
  if ((!inlines.has(mname))) {
    return cons(null, ("Module error: file " + mpath + " must declare (module " + mname + " ...)"));
  } else if (al_truthy(xarStrListContainsP(imps, mname))) {
    return cons(null, ("Module error: circular import detected: " + mname + " -> " + mname));
  } else {
    const extImps = xarFilterExtImportsLoop(imps, inlines, null);
    const st1 = cons([sym("finish"), mname, mpath, mtxt], rem);
    const st2 = xarPushVisitFrames(reverse(extImps), al_wrap((depth + 1n)), st1);
    return xarResolveDfsLoop(st2, mapPut(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1n)), orderedRev, entryDir, libDir);
  }
})()));
      }
    }
  }
}

/** Read the script source and resolve all transitive imported modules into (t . #(src mods)). */
/** @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !try) @returns {XarResult} */
function xarCollectScriptDeps(scriptPath, libDir) {
  return xarLetOk(src(xarTryReadFile(scriptPath))(), ((!al_truthy(xarMayHaveImportP(src))) ? cons(true, [src, null]) : xarLetOk((info(xarScanFileImports(scriptPath, src)))(), (() => {
  const inlines = al_vec_get_or(info, 0n, new Map());
  const imps = al_vec_get_or(info, 1n, null);
  const extImps = xarFilterExtImportsLoop(imps, inlines, null);
  if ((extImps === null)) {
    return cons(true, [src, null]);
  } else {
    const entryDir = xarDirname(scriptPath);
    const initSt = xarPushVisitFrames(reverse(extImps), 1n, null);
    return xarLetOk((mods(xarResolveDfsLoop(initSt, new Map(), null, new Map(), 0n, null, entryDir, libDir)))(), cons(true, [src, mods]));
  }
})())));
}

/** Append length-framed module name and source byte entries onto the SHA-256 preimage list. */
/** @param {readonly XarVecRes[]} mods @param {XarStrList} acc @returns {XarStrList} */
function xarKeyAppendMods(mods, acc) {
  if ((mods === null)) {
    return reverse(acc);
  } else {
    const m = head(mods);
    const mname = al_vec_get_or(m, 0n, "");
    const mtxt = al_vec_get_or(m, 2n, "");
    const entry = bytesConcat(["mod:", String(al_len(mname)), ":", mname, ":", String(al_len(mtxt)), ":", mtxt, "\n"]);
    return xarKeyAppendMods(tail(mods), cons(entry, acc));
  }
}

/** Compute the alien-run-v2 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules. */
/** @param {XarOpts} opts @param {string} toolFp @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarComputeCacheKey(opts, toolFp, src, mods) {
  const tier = (al_truthy(al_map_get_or(opts, "o2", null)) ? "O2" : "O1");
  const tc = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? "no-tc" : "tc");
  const caps = al_map_get_or(opts, "caps", null);
  const capsK = ((caps === null) ? "-" : ("=" + caps));
  const ccK = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? "1" : "0");
  const fastK = (al_truthy(al_map_get_or(opts, "fast", null)) ? "1" : "0");
  const shakeK = (al_truthy(al_map_get_or(opts, "shake", null)) ? "1" : "0");
  const hdr = ["alien-run-v2\n", "tier:", String(al_len(tier)), ":", tier, "\n", "tc:", String(al_len(tc)), ":", tc, "\n", "caps:", String(al_len(capsK)), ":", capsK, "\n", "contracts:", String(al_len(ccK)), ":", ccK, "\n", "fast:", String(al_len(fastK)), ":", fastK, "\n", "shake:", String(al_len(shakeK)), ":", shakeK, "\n", "tools:", String(al_len(toolFp)), ":", toolFp, "\n", "script:", String(al_len(src)), ":", src, "\n"];
  const parts = append(hdr, xarKeyAppendMods(mods, null));
  return xarSha256Hex(bytesConcat(parts));
}

/** Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer. */
/** @param {string} dir @caps !exec @returns {XarResult} */
function xarEnsureCacheDirSlow(dir) {
  const shCmd = ("PATH=/usr/bin:/bin; d=\"$1\"; " + "chk_pfx() { " + "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "done; return 0; }; " + "chk_pfx \"$d\" || exit 2; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "need_purge=0; me=$(id -u) || exit 1; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "if [ \"$(stat -c '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "need_purge=1; " + "fi; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "sent=\"$d/.alien-run-v2-owner\"; " + "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(stat -c '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; " + "if [ \"$need_purge\" = 1 ]; then " + "for f in \"$d\"/script-*; do " + "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; " + "if [ -L \"$f\" ] || [ \"$(stat -c '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; " + "done; " + "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; " + "chmod 00600 -- \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; " + "fi; " + "readlink -f -- \"$d\"");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", dir], "");
  const rc = nth(0n, ex);
  const out = xarStripOneNl(nth(1n, ex));
  if (((rc === 0n) && al_truthy(xarAbsPathP(out)))) {
    return cons(true, out);
  } else if ((rc === 2n)) {
    return cons(null, ("Security error: refusing symlinked cache directory: " + ((al_len(out) > 0n) ? out : dir)));
  } else if ((rc === 3n)) {
    return cons(null, ("cache directory path is not a directory: " + dir));
  } else if ((rc === 4n)) {
    return cons(null, ("Security error: cache directory not owned by current user: " + dir));
  } else if ((rc === 5n)) {
    return cons(null, ("Security error: failed to enforce mode 0700 on cache directory: " + dir));
  } else if ((rc === 6n)) {
    return cons(null, ("failed to create cache directory: " + dir));
  } else {
    return cons(null, ("failed to validate cache directory: " + dir));
  }
}

/** Check whether a mode-0600 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount. */
/** @param {string} canonDir @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !try) @returns {boolean} */
function xarCacheSentinelOkP(canonDir, procSt, mnts) {
  if ((!(al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, canonDir))))) {
    return null;
  } else {
    const sent = xarPathJoin(canonDir, ".alien-run-v2-owner");
    const st1 = sysLstat(sent);
    if ((!(al_truthy(xarRegStatP(st1)) && ((nth(2n, st1) & 4095n) === 384n)))) {
      return null;
    } else {
      const sr = xarTryMmapFile(sent);
      if ((head(sr) === null)) {
        return null;
      } else {
        const st2 = sysLstat(sent);
        return (al_equal(st1, st2) && al_equal(xarTrim(tail(sr)), al_vec_get_or(procSt, 1n, "")));
      }
    }
  }
}

/** Validate or create a mode-0700 user-owned non-symlink cache directory; warm hits run with zero forks via sys-lstat + sentinel. */
/** @param {unknown} dir @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarEnsureCacheDir(dir, procEnv, procSt, mnts) {
  if (((dir === null) || (al_len(dir) === 0n) || al_truthy(xarHasBadCtrlP(dir)))) {
    return cons(null, "invalid cache directory path");
  } else {
    const shit = xarPathSymlinkHit(dir, procEnv);
    if ((!(shit === null))) {
      return cons(null, ("Security error: refusing symlinked cache directory: " + shit));
    } else {
      const clean = xarStripTrailingSlashes(dir, al_len(dir));
      const st = sysLstat(clean);
      if ((al_truthy(xarDirStatP(st)) && ((nth(2n, st) & 4095n) === 448n) && al_truthy(al_vec_get_or(procSt, 2n, null)))) {
        const rp = xarRealpath(clean);
        if (((!(rp === null)) && al_truthy(xarCacheSentinelOkP(rp, procSt, mnts)))) {
          return cons(true, rp);
        } else {
          return xarEnsureCacheDirSlow(dir);
        }
      } else {
        return xarEnsureCacheDirSlow(dir);
      }
    }
  }
}

/** Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks). */
/** @param {unknown} procEnv @param {XarVecRes} procSt @caps !exec @returns {XarResult} */
function xarDefaultTmpCache(procEnv, procSt) {
  if ((al_truthy(al_vec_get_or(procSt, 0n, null)) && (!(al_vec_get_or(procSt, 1n, null) === null)))) {
    const tdRaw = xarGetenv(procEnv, "TMPDIR");
    const td = (((!(tdRaw === null)) && (al_len(tdRaw) > 0n)) ? tdRaw : "/tmp");
    return cons(true, (td + "/alien-script-cache-" + al_vec_get_or(procSt, 1n, "")));
  } else {
    const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""], "");
    const out = nth(1n, ex);
    if (((nth(0n, ex) === 0n) && (al_len(out) > 0n))) {
      return cons(true, out);
    } else {
      return cons(null, "failed to determine default temporary cache directory");
    }
  }
}

/** Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR. */
/** @param {unknown} explicit @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarResolveCacheDir(explicit, repoRoot, procEnv, procSt, mnts) {
  if ((!(explicit === null))) {
    return xarEnsureCacheDir(explicit, procEnv, procSt, mnts);
  } else {
    const envC = xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE");
    if (((!(envC === null)) && (al_len(envC) > 0n))) {
      return xarEnsureCacheDir(envC, procEnv, procSt, mnts);
    } else if ((!(repoRoot === null))) {
      const repoC = xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts");
      const r = xarEnsureCacheDir(repoC, procEnv, procSt, mnts);
      if (al_truthy(head(r))) {
        return r;
      } else if (al_truthy(xarStrContainsP(tail(r), "Security error"))) {
        return r;
      } else {
        return xarLetOk((tmpC(xarDefaultTmpCache(procEnv, procSt)))(), xarEnsureCacheDir(tmpC, procEnv, procSt, mnts));
      }
    } else {
      return xarLetOk((tmpC(xarDefaultTmpCache(procEnv, procSt)))(), xarEnsureCacheDir(tmpC, procEnv, procSt, mnts));
    }
  }
}

/** Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1. */
/** @param {string} cacheDir @param {string} entry @param {string} sidecar @caps !exec @returns {boolean} */
function xarCacheCheckOwnersSlow(cacheDir, entry, sidecar) {
  const shCmd = ("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", cacheDir, entry, sidecar], "");
  return al_bool((nth(0n, ex) === 0n));
}

/** Verify an existing cached binary and its .sha256 sidecar with zero forks on POSIX-DAC mounts via double-lstat + mmap-file + sha256. */
/** @param {string} cacheDir @param {string} key @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {unknown} */
function xarCacheCheck(cacheDir, key, procSt, mnts) {
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const stDir = sysLstat(cacheDir);
  const stBin = sysLstat(entry);
  const stSha = sysLstat(sidecar);
  if ((!(al_truthy(xarDirStatP(stDir)) && ((nth(2n, stDir) & 4095n) === 448n) && al_truthy(xarRegStatP(stBin)) && ((nth(2n, stBin) & 4095n) === 448n) && al_truthy(xarRegStatP(stSha)) && ((nth(2n, stSha) & 4095n) === 384n)))) {
    return null;
  } else {
    const ownOk = ((al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, cacheDir))) ? true : xarCacheCheckOwnersSlow(cacheDir, entry, sidecar));
    if ((!al_truthy(ownOk))) {
      return null;
    } else {
      const sr = xarTryMmapFile(sidecar);
      if (((head(sr) === null) || (!(al_equal(stSha, sysLstat(sidecar)))))) {
        return null;
      } else {
        const want = xarTrim(tail(sr));
        if ((!al_truthy(xarHex64P(want)))) {
          return null;
        } else {
          const br = xarTryMmapFile(entry);
          if (((head(br) === null) || (!(al_equal(stBin, sysLstat(entry)))))) {
            return null;
          } else if (al_equal(want, xarSha256Hex(tail(br)))) {
            return cons(true, entry);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags. */
/** @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} outBin @returns {XarStrList} */
function xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin) {
  const p0 = [cli, "--compiler", compiler];
  const p1 = ((!(libDir === null)) ? append(p0, ["--lib-dir", libDir]) : p0);
  const p2 = (al_truthy(al_map_get_or(opts, "o2", null)) ? append(p1, ["-O2"]) : p1);
  const p3 = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? append(p2, ["--no-typecheck"]) : p2);
  const caps = al_map_get_or(opts, "caps", null);
  const p4 = ((!(caps === null)) ? append(p3, ["--caps", caps]) : p3);
  const p5 = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? append(p4, ["--check-contracts"]) : p4);
  const p6 = (al_truthy(al_map_get_or(opts, "fast", null)) ? append(p5, ["--fast"]) : p5);
  const p7 = (al_truthy(al_map_get_or(opts, "shake", null)) ? append(p6, ["--shake"]) : p6);
  const safeScript = ((al_truthy(xarStartsWithDashP(scriptPath)) && (xarLastSlash(scriptPath, al_wrap((al_len(scriptPath) - 1n))) < 0n)) ? ("./" + scriptPath) : scriptPath);
  return append(p7, ["--file", safeScript, "--bin", outBin]);
}

/** Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err). */
/** @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} outBin @caps !exec @returns {XarVecRes} */
function xarCompileToBin(cli, compiler, libDir, opts, scriptPath, outBin) {
  const cmd = xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin);
  const ex = sysExec(cmd, "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  if ((rc === 0n)) {
    return [sym("ok"), null];
  } else {
    return [sym("err"), xarNormRc(rc), out, err];
  }
}

/** Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod. */
/** @param {string} path @param {bigint} wantMode @param {string} octStr @caps (!fs-ro !exec) @returns {boolean} */
function xarEnsureFileMode(path, wantMode, octStr) {
  const st = sysLstat(path);
  if ((!al_truthy(xarRegStatP(st)))) {
    return null;
  } else if (((nth(2n, st) & 4095n) === wantMode)) {
    return true;
  } else if ((!(nth(0n, sysExec(["chmod", octStr, "--", path], "")) === 0n))) {
    return null;
  } else {
    const st2 = sysLstat(path);
    return (al_truthy(xarRegStatP(st2)) ? al_bool(((nth(2n, st2) & 4095n) === wantMode)) : null);
  }
}

/** Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary. */
/** @param {string} cacheDir @param {string} key @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @caps (!fs !exec !try) @returns {XarVecRes} */
function xarCacheCompileStore(cacheDir, key, cli, compiler, libDir, opts, scriptPath) {
  return xarLetOkWith(e([sym("sys-err"), e]), (stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(), (() => {
  const stagedBin = xarPathJoin(stageDir, "script");
  const stagedSha = xarPathJoin(stageDir, "script.sha256");
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const cres = xarCompileToBin(cli, compiler, libDir, opts, scriptPath, stagedBin);
  if ((!(al_eq(al_vec_get_or(cres, 0n, sym("err")), sym("ok"))))) {
    xarRmTempDir(stageDir);
    return cres;
  } else if ((!al_truthy(xarRegularFileP(stagedBin)))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "compiler succeeded but produced no binary"];
  } else if ((!(al_truthy(xarEnsureFileMode(stagedBin, 448n, "00700"))))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "failed to chmod 0700 staged script binary"];
  } else {
    const br = xarTryMmapFile(stagedBin);
    if ((head(br) === null)) {
      xarRmTempDir(stageDir);
      return [sym("sys-err"), tail(br)];
    } else {
      const bsha = xarSha256Hex(tail(br));
      const wr = xaTry((() => {
  return bytesWriteFile((bsha + "\n"), stagedSha, 384n);
}));
      if ((!(al_eq(al_vec_get_or(wr, 0n, sym("err")), sym("ok"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to write cache sha256 sidecar"];
      } else if ((!(al_truthy(xarEnsureFileMode(stagedSha, 384n, "00600"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedSha, sidecar))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedBin, entry))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cached script binary"];
      } else {
        xarRmTempDir(stageDir);
        return [sym("ok"), entry];
      }
    }
  }
})());
}

/** Build argv for executing a compiled script binary, injecting ALIEN_SCRIPT_PATH via /usr/bin/env without an extra fork. */
/** @param {string} binPath @param {string} scriptPath @param {XarStrList} scriptArgs @caps (!fs-ro !try) @returns {XarStrList} */
function xarBuildExecArgv(binPath, scriptPath, scriptArgs) {
  const absScript = xarRealpath(scriptPath);
  if (((!(absScript === null)) && (!al_truthy(xarHasBadCtrlP(absScript))) && al_truthy(xarRegularFileP("/usr/bin/env")))) {
    const envAssign = ("ALIEN_SCRIPT_PATH=" + absScript);
    if (al_truthy(xarStrContainsP(binPath, "="))) {
      return cons("/usr/bin/env", cons("--", cons(envAssign, cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(binPath, scriptArgs))))))));
    } else {
      return cons("/usr/bin/env", cons("--", cons(envAssign, cons(binPath, scriptArgs))));
    }
  } else {
    return cons(binPath, scriptArgs);
  }
}

/** Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code. */
/** @param {string} binPath @param {string} scriptPath @param {XarStrList} scriptArgs @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xarRunCompiled(binPath, scriptPath, scriptArgs) {
  const cmd = xarBuildExecArgv(binPath, scriptPath, scriptArgs);
  const ex = sysExec(cmd, "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  xarForwardIo(out, err);
  return xarNormRc(rc);
}

/** Emit compiler diagnostics on failed script compilation and return its normalized exit code. */
/** @param {XarVecRes} cres @caps (!io !fs-ro) @returns {bigint} */
function xarReportCompileFail(cres) {
  const rc = al_vec_get_or(cres, 1n, 1n);
  const out = al_vec_get_or(cres, 2n, "");
  const err = al_vec_get_or(cres, 3n, "");
  xarForwardIo(out, err);
  if ((rc === 0n)) {
    return 1n;
  } else {
    return rc;
  }
}

/** Execute a script in --no-cache mode inside a private temp directory that is always removed after execution. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunNoCache(opts, cli, compiler, libDir) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  return xarLetOkWith(e(xarErr(e, 1n)), tmpDir(xarMktempDir("alien-run"))(), (() => {
  const tmpBin = xarPathJoin(tmpDir, "script");
  const cres = xarCompileToBin(cli, compiler, libDir, opts, scriptPath, tmpBin);
  if ((!(al_eq(al_vec_get_or(cres, 0n, sym("err")), sym("ok"))))) {
    xarRmTempDir(tmpDir);
    return xarReportCompileFail(cres);
  } else {
    const rc = xarRunCompiled(tmpBin, scriptPath, scriptArgs);
    xarRmTempDir(tmpDir);
    return rc;
  }
})());
}

/** Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  const buildOnly = al_map_get_or(opts, "build-only", null);
  return xarLetOkWith(e(xarErr(e, 1n)), (cacheDir(xarResolveCacheDir(al_map_get_or(opts, "cache-dir", null), repoRoot, procEnv, procSt, mnts)))(deps(xarCollectScriptDeps(scriptPath, libDir)), toolFp(xarStatFingerprint(compiler, cli))), (() => {
  const src = al_vec_get_or(deps, 0n, "");
  const mods = al_vec_get_or(deps, 1n, null);
  const key = xarComputeCacheKey(opts, toolFp, src, mods);
  const hit = xarCacheCheck(cacheDir, key, procSt, mnts);
  if ((!(hit === null))) {
    const binPath = tail(hit);
    if (al_truthy(buildOnly)) {
      print(binPath);
      return 0n;
    } else {
      return xarRunCompiled(binPath, scriptPath, scriptArgs);
    }
  } else {
    const sres = xarCacheCompileStore(cacheDir, key, cli, compiler, libDir, opts, scriptPath);
    if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("ok"))) {
      const binPath = al_vec_get_or(sres, 1n, "");
      if (al_truthy(buildOnly)) {
        print(binPath);
        return 0n;
      } else {
        return xarRunCompiled(binPath, scriptPath, scriptArgs);
      }
    } else if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("err"))) {
      return xarReportCompileFail(sres);
    } else {
      return xarErr(al_vec_get_or(sres, 1n, "cache compile error"), 1n);
    }
  }
})());
}

/** Check whether a single capability token is one of the 9 supported static capability names. */
function xarCapsNameOkP(s) {
  return (al_equal(s, "io") || (al_equal(s, "fs-ro") || (al_equal(s, "fs-rw") || (al_equal(s, "fs") || (al_equal(s, "net") || (al_equal(s, "exec") || (al_equal(s, "actors") || (al_equal(s, "jit") || al_equal(s, "try")))))))));
}

/** Validate each comma-separated capability token inside a --caps specification. */
function xarCapsPartsValidLoop(s, n, start, i) {
  if ((i >= n)) {
    return xarCapsNameOkP(al_sub(s, start, n));
  } else if ((al_at(s, i) === 44n)) {
    return (al_truthy(xarCapsNameOkP(al_sub(s, start, i))) ? xarCapsPartsValidLoop(s, n, al_wrap((i + 1n)), al_wrap((i + 1n))) : null);
  } else {
    return xarCapsPartsValidLoop(s, n, start, al_wrap((i + 1n)));
  }
}

/** Accept none, all, *, empty string, or a comma-separated list of known capability names. */
function xarCapsValidP(s) {
  return (al_equal(s, "") ? true : (al_equal(s, "none") ? true : (al_equal(s, "all") ? true : (al_equal(s, "*") ? true : xarCapsPartsValidLoop(s, al_len(s), 0n, 0n)))));
}

/** Print alien-run usage and option reference to stdout. */
/** @caps !io @returns {bigint} */
function xarPrintHelp() {
  print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
  print("Options:");
  print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)");
  print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)");
  print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)");
  print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
  print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)");
  print("  --check-contracts     Enable runtime requires/ensures contract checks");
  print("  --fast                Use warm compile daemon when running (falls back to cold)");
  print("  --shake               Enable dead-code elimination for smaller cached binaries");
  print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
  print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)");
  print("  --no-typecheck        Skip offline static type checking for faster script launch");
  print("  -O2, --O2, --o2       Compile script with -O2 optimization");
  print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap");
  print("  --self-test           Run built-in 14-check self-test suite");
  print("  -h, --help            Print usage and exit 0");
  return 0n;
}

/** Initialize the default CLI option map. */
/** @returns {XarOpts} */
function xarDefaultOpts() {
  return new Map();
}

/** Consume a required string value for flag and continue parsing alien-run options. */
/** @param {string} flag @param {XarStrList} rest @param {XarOpts} opts @param {string} key @returns {XarResult} */
function xarTakeOpt(flag, rest, opts, key) {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xarParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Consume, lowercase, and validate a --caps argument before continuing option parsing. */
function xarTakeCaps(rest, opts) {
  if ((rest === null)) {
    return cons(null, "missing value for --caps");
  } else {
    const v = stringDowncase(head(rest));
    if (al_truthy(xarCapsValidP(v))) {
      return xarParseArgsLoop(tail(rest), mapPut(opts, "caps", v));
    } else {
      return cons(null, ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)"));
    }
  }
}

/** Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim. */
/** @param {XarStrList} args @param {XarOpts} opts @returns {XarResult} */
function xarParseArgsLoop(args, opts) {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if (al_equal(a, "--")) {
      if ((rest === null)) {
        return cons(null, "missing <script.aln> after --");
      } else {
        return cons(true, mapPut(mapPut(opts, "script", head(rest)), "script-args", tail(rest)));
      }
    } else if ((al_equal(a, "-h") || al_equal(a, "--help"))) {
      return cons(true, mapPut(opts, "help", true));
    } else if (al_equal(a, "--self-test")) {
      return xarParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--build-only")) {
      return xarParseArgsLoop(rest, mapPut(opts, "build-only", true));
    } else if (al_equal(a, "--no-cache")) {
      return xarParseArgsLoop(rest, mapPut(opts, "no-cache", true));
    } else if (al_equal(a, "--no-typecheck")) {
      return xarParseArgsLoop(rest, mapPut(opts, "no-typecheck", true));
    } else if ((al_equal(a, "-O2") || al_equal(a, "--o2") || al_equal(a, "--O2"))) {
      return xarParseArgsLoop(rest, mapPut(opts, "o2", true));
    } else if (al_equal(a, "--check-contracts")) {
      return xarParseArgsLoop(rest, mapPut(opts, "check-contracts", true));
    } else if (al_equal(a, "--fast")) {
      return xarParseArgsLoop(rest, mapPut(opts, "fast", true));
    } else if (al_equal(a, "--shake")) {
      return xarParseArgsLoop(rest, mapPut(opts, "shake", true));
    } else if (al_equal(a, "--caps")) {
      return xarTakeCaps(rest, opts);
    } else if (al_equal(a, "--lib-dir")) {
      return xarTakeOpt(a, rest, opts, "lib-dir");
    } else if (al_equal(a, "--compiler")) {
      return xarTakeOpt(a, rest, opts, "compiler");
    } else if (al_equal(a, "--cli")) {
      return xarTakeOpt(a, rest, opts, "cli");
    } else if (al_equal(a, "--cache-dir")) {
      return xarTakeOpt(a, rest, opts, "cache-dir");
    } else if ((al_equal(a, "--gc-size") || al_equal(a, "--gc-thresh"))) {
      if ((rest === null)) {
        return cons(null, ("missing value for " + a));
      } else if ((!al_truthy(xarUintStrP(head(rest))))) {
        return cons(null, ("invalid integer for " + a + ": " + head(rest)));
      } else {
        return xarParseArgsLoop(tail(rest), mapPut(opts, "gc-size", head(rest)));
      }
    } else if (al_truthy(xarStartsWithDashP(a))) {
      return cons(null, ("unknown option: " + a));
    } else {
      return cons(true, mapPut(mapPut(opts, "script", a), "script-args", rest));
    }
  }
}

/** Record one self-test check result, printing [PASS] or [FAIL] and incrementing pass/fail counters. */
/** @param {boolean} ok @param {string} name @param {string} detail @param {readonly bigint[]} st @caps !io @returns {readonly bigint[]} */
function xarStRecord(ok, name, detail, st) {
  const passed = al_vec_get_or(st, 0n, 0n);
  const failed = al_vec_get_or(st, 1n, 0n);
  if (al_truthy(ok)) {
    print(("[PASS] " + name + ((al_len(detail) > 0n) ? (" (" + detail + ")") : "")));
    return [al_wrap((passed + 1n)), failed];
  } else {
    print(("[FAIL] " + name + ((al_len(detail) > 0n) ? (": " + detail) : "")));
    return [passed, al_wrap((failed + 1n))];
  }
}

/** Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched. */
/** @param {string} path @caps !exec @returns {string} */
function xarStInodeStamp(path) {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path], "");
  const out = xarTrim(nth(1n, ex));
  if ((nth(0n, ex) === 0n)) {
    return out;
  } else {
    return "";
  }
}

/** Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind). */
/** @param {string} dir @caps !fs-ro @returns {bigint} */
function xarStDirEntryCount(dir) {
  const xs = sysReaddir(dir);
  return xarStCountRealEntries(xs, 0n);
}

/** Tail-recursively count directory entries excluding "." and "..". */
/** @param {XarStrList} xs @param {bigint} acc @returns {bigint} */
function xarStCountRealEntries(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    const e = head(xs);
    if ((al_equal(e, ".") || al_equal(e, ".."))) {
      return xarStCountRealEntries(tail(xs), acc);
    } else {
      return xarStCountRealEntries(tail(xs), al_wrap((acc + 1n)));
    }
  }
}

/** Verify that every element of a string list is pairwise distinct (for cache key separation checks). */
function xarStAllDistinctP(xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xarStrListContainsP(tail(xs), head(xs)))) {
    return null;
  } else {
    return xarStAllDistinctP(tail(xs));
  }
}

/** Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size. */
/** @param {string} selfExe @param {string} cli @param {string} compiler @param {unknown} gcSize @returns {XarStrList} */
function xarStBaseCmd(selfExe, cli, compiler, gcSize) {
  if ((!(gcSize === null))) {
    return [selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler];
  } else {
    return [selfExe, "--cli", cli, "--compiler", compiler];
  }
}

/** Run a child alien-run invocation and return #(rc out err elapsed-ns). */
/** @param {XarStrList} cmd @caps (!io !exec) @returns {XarVecRes} */
function xarStExec(cmd) {
  const t0 = sysTimeNs();
  const ex = sysExec(cmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation. */
/** @param {string} tmpdir @param {XarStrList} cmd @caps (!io !exec) @returns {XarVecRes} */
function xarStExecTmpdir(tmpdir, cmd) {
  const shCmd = append(["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd);
  const t0 = sysTimeNs();
  const ex = sysExec(shCmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests. */
/** @param {string} tmpdir @param {XarStrList} cmd @caps (!io !exec) @returns {XarVecRes} */
function xarStExecEnvNocache(tmpdir, cmd) {
  const shCmd = append(["/bin/sh", "-c", "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"", "_", tmpdir], cmd);
  const t0 = sysTimeNs();
  const ex = sysExec(shCmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency. */
/** @param {XarStrList} base @param {string} work @param {string} cacheDir @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunSafetyAndSpeed(base, work, cacheDir, st0) {
  const pureScript = xarPathJoin(work, "pure_ok.aln");
  const ioScript = xarPathJoin(work, "io_need.aln");
  const ccScript = xarPathJoin(work, "contracts.aln");
  const fastScript = xarPathJoin(work, "fast_hello.aln");
  writeFile(pureScript, "(def xa-cli-main ()\n  0)\n");
  writeFile(ioScript, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n");
  writeFile(ccScript, ("(def pos-inc (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 0))\n" + "  (+ x 1))\n" + "(def bad-ens (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 100))\n" + "  (+ x 1))\n" + "(def xa-cli-main () !io\n" + "  (let ((a (cdr (sys-argv))))\n" + "    (cond\n" + "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n" + "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n" + "      (t (print (pos-inc 5)) 0))))\n"));
  writeFile(fastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n");
  const r10Pure = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "none", pureScript]));
  const r10Io = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "none", ioScript]));
  const r10IoOk = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "io", ioScript]));
  const ok10 = ((al_vec_get_or(r10Pure, 0n, 1n) === 0n) ? ((!(al_vec_get_or(r10Io, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r10Io, 2n, ""), "Capability error")) ? (al_bool((al_vec_get_or(r10IoOk, 0n, 1n) === 0n)) && al_equal(al_vec_get_or(r10IoOk, 1n, ""), "io-ok\n")) : null) : null) : null);
  const st10 = xarStRecord(ok10, "10. --caps static isolation (pure ok, !io rejected under none)", ("pure=" + String(al_vec_get_or(r10Pure, 0n, -1n)) + ", io/none=" + String(al_vec_get_or(r10Io, 0n, -1n)) + ", io/io=" + String(al_vec_get_or(r10IoOk, 0n, -1n))), st0);
  const r11Ok = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript]));
  const r11Req = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript, "req"]));
  const r11Ens = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript, "ens"]));
  const ok11 = ((al_vec_get_or(r11Ok, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r11Ok, 1n, ""), "6\n") ? ((!(al_vec_get_or(r11Req, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r11Req, 2n, ""), "Contract violation")) ? ((!(al_vec_get_or(r11Ens, 0n, 0n) === 0n)) ? xarStrContainsP(al_vec_get_or(r11Ens, 2n, ""), "Contract violation") : null) : null) : null) : null) : null);
  const st11 = xarStRecord(ok11, "11. --check-contracts catches requires & ensures violations", ("ok=" + String(al_vec_get_or(r11Ok, 0n, -1n)) + ", req=" + String(al_vec_get_or(r11Req, 0n, -1n)) + ", ens=" + String(al_vec_get_or(r11Ens, 0n, -1n))), st10);
  const bBase = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", ioScript]));
  const bO2 = xarStExec(append(base, ["--cache-dir", cacheDir, "-O2", "--build-only", ioScript]));
  const bCaps = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "io", "--build-only", ioScript]));
  const bCc = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", "--build-only", ioScript]));
  const bShk = xarStExec(append(base, ["--cache-dir", cacheDir, "--shake", "--build-only", ioScript]));
  const bFst = xarStExec(append(base, ["--cache-dir", cacheDir, "--fast", "--build-only", ioScript]));
  const paths12 = [xarStripOneNl(al_vec_get_or(bBase, 1n, "")), xarStripOneNl(al_vec_get_or(bO2, 1n, "")), xarStripOneNl(al_vec_get_or(bCaps, 1n, "")), xarStripOneNl(al_vec_get_or(bCc, 1n, "")), xarStripOneNl(al_vec_get_or(bShk, 1n, "")), xarStripOneNl(al_vec_get_or(bFst, 1n, ""))];
  const stB0 = sysLstat(head(paths12));
  const stS0 = sysLstat((head(paths12) + ".sha256"));
  const ok12 = ((al_vec_get_or(bBase, 0n, 1n) === 0n) ? ((al_vec_get_or(bO2, 0n, 1n) === 0n) ? ((al_vec_get_or(bCaps, 0n, 1n) === 0n) ? ((al_vec_get_or(bCc, 0n, 1n) === 0n) ? ((al_vec_get_or(bShk, 0n, 1n) === 0n) ? ((al_vec_get_or(bFst, 0n, 1n) === 0n) ? (al_truthy(xarStAllDistinctP(paths12)) ? (al_truthy(xarRegStatP(stB0)) ? (((nth(2n, stB0) & 4095n) === 448n) ? (al_truthy(xarRegStatP(stS0)) ? al_bool(((nth(2n, stS0) & 4095n) === 384n)) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null);
  const st12 = xarStRecord(ok12, "12. distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", (al_truthy(ok12) ? "6 distinct 0700/0600 entries" : "cache key collision or build error"), st11);
  const spScript = xarPathJoin(work, "script_path_check.aln");
  const _wsp = writeFile(spScript, "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n");
  const r13Sp = xarStExec(append(base, ["--cache-dir", cacheDir, spScript]));
  const wantSp = xarRealpath(spScript);
  const r13Cold = xarStExec(append(base, ["--cache-dir", cacheDir, fastScript]));
  const r13Warm = xarStExec(append(base, ["--cache-dir", cacheDir, fastScript]));
  const ok13 = (al_bool((al_vec_get_or(r13Sp, 0n, 1n) === 0n)) && (al_bool((!(wantSp === null))) && (al_equal(xarStripOneNl(al_vec_get_or(r13Sp, 1n, "")), wantSp) && (al_bool((al_vec_get_or(r13Cold, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r13Cold, 1n, ""), "fast-ok\n") && (al_bool((al_vec_get_or(r13Warm, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r13Warm, 1n, ""), "fast-ok\n") && (al_bool((al_vec_get_or(r13Warm, 3n, 0n) < al_vec_get_or(r13Cold, 3n, 0n))) && al_bool((al_vec_get_or(r13Warm, 3n, 0n) < 50000000n))))))))));
  const st13 = xarStRecord(ok13, "13. zero-fork warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", ("cold=" + xarFormatMs(al_vec_get_or(r13Cold, 3n, 0n)) + "ms, warm=" + xarFormatMs(al_vec_get_or(r13Warm, 3n, 0n)) + "ms"), st12);
  return st13;
}

/** Execute the 14-check built-in self-test suite in an isolated temporary workspace. */
/** @param {XarOpts} opts @param {string} selfExe @param {string} selfDir @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunSelfTest(opts, selfExe, selfDir, mnts) {
  return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(al_map_get_or(opts, "cli", null), selfDir, ["alien"], ["build/alien"], "alien CLI", "--cli", mnts)))(compiler(xarResolveTool(al_map_get_or(opts, "compiler", null), selfDir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler", mnts)), work(xarMktempDir("alien-run-selftest"))), (() => {
  const procEnv = xarLoadProcEnv();
  const gcSize = al_map_get_or(opts, "gc-size", null);
  const cliRp = xarRealpath(cli);
  const compRp = xarRealpath(compiler);
  const cliAbs = ((!(cliRp === null)) ? cliRp : cli);
  const compAbs = ((!(compRp === null)) ? compRp : compiler);
  const rawBase = xarStBaseCmd(selfExe, cliAbs, compAbs, gcSize);
  const base = (al_equal(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1") ? append(["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], rawBase) : rawBase);
  const libDir = xarPathJoin(work, "lib");
  const subDir = xarPathJoin(libDir, "sub");
  const cacheDir = xarPathJoin(work, "cache");
  const tmpRoot = xarPathJoin(work, "tmproot");
  const realSymTgt = xarPathJoin(work, "real_cache");
  const symCache = xarPathJoin(work, "sym_cache");
  const symWork = xarPathJoin(work, "sym_work");
  const symLib = xarPathJoin(work, "sym_lib");
  const unusedCache = xarPathJoin(work, "unused_nocache_dir");
  const modLeaf = xarPathJoin(subDir, "leaf.aln");
  const modWrap = xarPathJoin(libDir, "wrap.aln");
  const appScript = xarPathJoin(work, "app.aln");
  const argsScript = xarPathJoin(work, "args.aln");
  const exitScript = xarPathJoin(work, "exit_code.aln");
  const notcScript = xarPathJoin(work, "notc.aln");
  sysMkdir(libDir);
  sysMkdir(subDir);
  sysMkdir(tmpRoot);
  sysMkdir(realSymTgt);
  sysExec(["ln", "-s", realSymTgt, symCache], "");
  sysExec(["ln", "-s", work, symWork], "");
  sysExec(["ln", "-s", libDir, symLib], "");
  writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
  writeFile(modWrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n");
  writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n");
  writeFile(argsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
  writeFile(exitScript, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n");
  writeFile(notcScript, "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n");
  const cmdApp = append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, appScript]);
  const r1 = xarStExec(cmdApp);
  const b1 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin1 = xarTrim(al_vec_get_or(b1, 1n, ""));
  const stamp1 = xarStInodeStamp(bin1);
  const ok1 = ((al_vec_get_or(r1, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r1, 1n, ""), "val=15\n") ? ((al_vec_get_or(b1, 0n, 1n) === 0n) ? (al_truthy(xarRegularFileP(bin1)) ? xarRegularFileP((bin1 + ".sha256")) : null) : null) : null) : null);
  const st1 = xarStRecord(ok1, "1. cold compile + transitive --lib-dir import", ("cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), [0n, 0n]);
  const r2 = xarStExec(cmdApp);
  const stamp2 = xarStInodeStamp(bin1);
  const ok2 = (al_bool((al_vec_get_or(r2, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r2, 1n, ""), "val=15\n") && (al_bool((al_len(stamp1) > 0n)) && (al_equal(stamp1, stamp2) && al_bool((al_vec_get_or(r2, 3n, 0n) < al_vec_get_or(r1, 3n, 0n)))))));
  const st2 = xarStRecord(ok2, "2. warm cache hit (reused + faster)", ("warm=" + xarFormatMs(al_vec_get_or(r2, 3n, 0n)) + "ms vs cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), st1);
  writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n");
  const r3 = xarStExec(cmdApp);
  const b3 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin3 = xarTrim(al_vec_get_or(b3, 1n, ""));
  const ok3 = (al_bool((al_vec_get_or(r3, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r3, 1n, ""), "val2=15\n") && al_bool((!(al_equal(bin3, bin1))))));
  const st3 = xarStRecord(ok3, "3. cache invalidation on script change", (al_truthy(ok3) ? "new cache key" : ("out=" + al_vec_get_or(r3, 1n, ""))), st2);
  writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
  const r4 = xarStExec(cmdApp);
  const b4 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin4 = xarTrim(al_vec_get_or(b4, 1n, ""));
  const ok4 = (al_bool((al_vec_get_or(r4, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r4, 1n, ""), "val2=42\n") && al_bool((!(al_equal(bin4, bin3))))));
  const st4 = xarStRecord(ok4, "4. cache invalidation on transitive module change", (al_truthy(ok4) ? "new cache key" : ("out=" + al_vec_get_or(r4, 1n, ""))), st3);
  const r5a = xarStExec(append(base, ["--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4"]));
  const r5b = xarStExec(append(base, ["--cache-dir", cacheDir, "--", argsScript, "--help"]));
  const ok5 = (al_bool((al_vec_get_or(r5a, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(r5a, 1n, ""), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") && (al_bool((al_vec_get_or(r5b, 0n, 1n) === 0n)) && al_equal(al_vec_get_or(r5b, 1n, ""), "(\"--help\")\n"))));
  const st5 = xarStRecord(ok5, "5. verbatim argument forwarding (--help/--unknown/--)", (al_truthy(ok5) ? "forwarded exact" : ("out=" + al_vec_get_or(r5a, 1n, ""))), st4);
  const e0 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "0"]));
  const e1 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "1"]));
  const e2 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "2"]));
  const e42 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "42"]));
  const ok6 = (al_bool((al_vec_get_or(e0, 0n, 1n) === 0n)) && (al_bool((al_vec_get_or(e1, 0n, 0n) === 1n)) && (al_bool((al_vec_get_or(e2, 0n, 0n) === 2n)) && al_bool((al_vec_get_or(e42, 0n, 0n) === 42n)))));
  const st6 = xarStRecord(ok6, "6. exact exit code propagation (0, 1, 2, 42)", (String(al_vec_get_or(e0, 0n, -1n)) + "," + String(al_vec_get_or(e1, 0n, -1n)) + "," + String(al_vec_get_or(e2, 0n, -1n)) + "," + String(al_vec_get_or(e42, 0n, -1n))), st5);
  const b7 = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", argsScript]));
  const bin7 = xarStripOneNl(al_vec_get_or(b7, 1n, ""));
  const d7 = (((al_vec_get_or(b7, 0n, 1n) === 0n) && al_truthy(xarAbsPathP(bin7)) && al_truthy(xarExecutableP(bin7))) ? xarStExec([bin7, "direct", "--ok"]) : [1n, "", "", 0n]);
  const bad7 = xarStExec(append(base, ["--build-only", "--no-cache", argsScript]));
  const ok7 = (al_bool((al_vec_get_or(b7, 0n, 1n) === 0n)) && (al_bool((al_vec_get_or(d7, 0n, 1n) === 0n)) && (al_equal(al_vec_get_or(d7, 1n, ""), "(\"direct\" \"--ok\")\n") && al_bool((al_vec_get_or(bad7, 0n, 0n) === 2n)))));
  const st7 = xarStRecord(ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", (al_truthy(ok7) ? "verified" : ("rc=" + String(al_vec_get_or(b7, 0n, -1n)) + "/" + String(al_vec_get_or(d7, 0n, -1n)) + "/" + String(al_vec_get_or(bad7, 0n, -1n)))), st6);
  const r8a = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", argsScript, "nocache"]));
  const left8a = xarStDirEntryCount(tmpRoot);
  const r8b = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", exitScript, "42"]));
  const left8b = xarStDirEntryCount(tmpRoot);
  const r8c = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", unusedCache, argsScript, "env-nocache"]));
  const left8c = xarStDirEntryCount(tmpRoot);
  const r8d = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", cacheDir, "--build-only", argsScript]));
  const ok8 = ((al_vec_get_or(r8a, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r8a, 1n, ""), "(\"nocache\")\n") ? ((left8a === 0n) ? ((al_vec_get_or(r8b, 0n, 0n) === 42n) ? ((left8b === 0n) ? ((al_vec_get_or(r8c, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r8c, 1n, ""), "(\"env-nocache\")\n") ? ((left8c === 0n) ? ((!al_truthy(xarDirP(unusedCache))) ? ((al_vec_get_or(r8d, 0n, 1n) === 0n) ? xarRegularFileP(xarStripOneNl(al_vec_get_or(r8d, 1n, ""))) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null);
  const st8 = xarStRecord(ok8, "8. --no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", ("leftover=" + String(left8a) + "," + String(left8b) + "," + String(left8c)), st7);
  const r9a = xarStExec(append(base, ["--cache-dir", symCache, argsScript]));
  const r9b = xarStExec(append(base, ["--cache-dir", (symCache + " "), argsScript]));
  const r9c = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symCache], base, ["--cache-dir", "relcache", argsScript]));
  const r9e = xarStExec(append(base, ["--cache-dir", xarPathJoin(work, "ghost/../sym_cache/sub"), argsScript]));
  const sgidParent = xarPathJoin(work, "sgid_parent");
  const _sg1 = sysMkdir(sgidParent);
  const _sg2 = sysExec(["chmod", "2755", "--", sgidParent], "");
  const r9d = xarStExec(append(base, ["--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok"]));
  const realCwd9 = xarPathJoin(work, "real_cwd9");
  const dangPwd9 = xarPathJoin(work, "dangling_pwd9");
  const _rc9 = sysMkdir(realCwd9);
  const _dp9 = sysExec(["ln", "-s", xarPathJoin(work, "no_such_dir/../real_cwd9"), dangPwd9], "");
  const r9f = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"", "_", realCwd9, dangPwd9], base, ["--cache-dir", "okcache", argsScript, "dpwd-ok"]));
  const r9g = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symWork], base, ["--lib-dir", "lib", "--cache-dir", cacheDir, "./app.aln"]));
  const r9h = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work], base, ["--lib-dir", "sym_lib", "--cache-dir", cacheDir, "./app.aln"]));
  const r9i = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work], base, ["--lib-dir", "ghost/../sym_lib", "--cache-dir", cacheDir, "./app.aln"]));
  const tgtCnt = xarStDirEntryCount(realSymTgt);
  const ok9 = ((!(al_vec_get_or(r9a, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r9a, 2n, ""), "symlink")) ? ((al_vec_get_or(r9b, 0n, 1n) === 0n) ? ((tgtCnt === 0n) ? ((!(al_vec_get_or(r9c, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r9c, 2n, ""), "symlink")) ? ((!(al_vec_get_or(r9e, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r9e, 2n, ""), "symlink")) ? ((al_vec_get_or(r9d, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r9d, 1n, ""), "(\"sgid-ok\")\n") ? ((al_vec_get_or(r9f, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r9f, 1n, ""), "(\"dpwd-ok\")\n") ? ((al_vec_get_or(r9g, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r9g, 1n, ""), "val2=42\n") ? ((!(al_vec_get_or(r9h, 0n, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_vec_get_or(r9h, 2n, ""), "symlink")) ? ((!(al_vec_get_or(r9i, 0n, 0n) === 0n)) ? xarStrContainsP(al_vec_get_or(r9i, 2n, ""), "symlink") : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null);
  const st9 = xarStRecord(ok9, "9. cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", ("rc=" + String(al_vec_get_or(r9a, 0n, -1n)) + "/" + String(al_vec_get_or(r9c, 0n, -1n)) + "/" + String(al_vec_get_or(r9e, 0n, -1n)) + "/" + String(al_vec_get_or(r9g, 0n, -1n)) + "/" + String(al_vec_get_or(r9h, 0n, -1n)) + "/" + String(al_vec_get_or(r9i, 0n, -1n)) + ", target-entries=" + String(tgtCnt)), st8);
  const st13 = xarStRunSafetyAndSpeed(base, work, cacheDir, st9);
  const r14a = xarStExec(append(base, ["--cache-dir", cacheDir, notcScript]));
  const r14b = xarStExec(append(base, ["--cache-dir", cacheDir, "--no-typecheck", notcScript]));
  const r14c = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", "--no-typecheck", notcScript]));
  const b14a = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", argsScript]));
  const b14b = xarStExec(append(base, ["--cache-dir", cacheDir, "--no-typecheck", "--build-only", argsScript]));
  const bin14a = xarStripOneNl(al_vec_get_or(b14a, 1n, ""));
  const bin14b = xarStripOneNl(al_vec_get_or(b14b, 1n, ""));
  const ok14 = ((!(al_vec_get_or(r14a, 0n, 0n) === 0n)) ? (al_truthy(al_or(xarStrContainsP(al_vec_get_or(r14a, 2n, ""), "Type error"), () => xarStrContainsP(al_vec_get_or(r14a, 1n, ""), "Type error"))) ? ((al_vec_get_or(r14b, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r14b, 1n, ""), "2\n") ? ((al_vec_get_or(r14c, 0n, 1n) === 0n) ? (al_equal(al_vec_get_or(r14c, 1n, ""), "2\n") ? ((al_vec_get_or(b14a, 0n, 1n) === 0n) ? ((al_vec_get_or(b14b, 0n, 1n) === 0n) ? (al_truthy(xarRegularFileP(bin14a)) ? (al_truthy(xarRegularFileP(bin14b)) ? al_bool((!(al_equal(bin14a, bin14b)))) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null);
  const stFinal = xarStRecord(ok14, "14. --no-typecheck bypass + cache key separation", (al_truthy(ok14) ? "distinct cache keys" : ("rc=" + String(al_vec_get_or(r14a, 0n, -1n)) + "/" + String(al_vec_get_or(r14b, 0n, -1n)) + "/" + String(al_vec_get_or(r14c, 0n, -1n)))), st13);
  xarRmTempDir(work);
  print(("alien-run self-test: " + String(al_vec_get_or(stFinal, 0n, 0n)) + " passed, " + String(al_vec_get_or(stFinal, 1n, 1n)) + " failed"));
  if ((al_vec_get_or(stFinal, 1n, 1n) === 0n)) {
    return 0n;
  } else {
    return 1n;
  }
})());
}

/** Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test. */
/** @caps (!io !fs !exec !try) @returns {bigint} */
function xaCliMain() {
  const argv = sysArgv();
  const argv0 = al_list_head_or(argv, "");
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xarErr("no script given (use --help for usage)", 2n);
  } else {
    return xarLetOkWith(e(xarErr(e, 2n)), (opts(xarParseArgsLoop(args, xarDefaultOpts())))(), (al_truthy(al_map_get_or(opts, "help", null)) ? xarPrintHelp() : (al_truthy(al_map_get_or(opts, "self-test", null)) ? (() => {
  const selfExe = xarRealSelfExe(argv0);
  const selfDir = (al_truthy(xarAbsPathP(selfExe)) ? xarDirname(selfExe) : "");
  const mnts = xarLoadMountinfo();
  return xarRunSelfTest(opts, selfExe, selfDir, mnts);
})() : ((al_truthy(al_map_get_or(opts, "build-only", null)) && al_truthy(al_map_get_or(opts, "no-cache", null))) ? xarErr("--build-only cannot be combined with --no-cache", 2n) : ((al_map_get_or(opts, "script", null) === null) ? xarErr("missing <script.aln> (use --help for usage)", 2n) : (() => {
  const scriptPath = al_map_get_or(opts, "script", "");
  if (((al_len(scriptPath) === 0n) || al_truthy(xarHasBadCtrlP(scriptPath)))) {
    return xarErr("invalid script path", 1n);
  } else if ((!al_truthy(xarRegularFileP(scriptPath)))) {
    return xarErr(("script file not found or not a regular file: " + scriptPath), 1n);
  } else {
    const selfDir = xarRealSelfDir(argv0);
    const procEnv = xarLoadProcEnv();
    const procSt = xarLoadProcStatus();
    const mnts = xarLoadMountinfo();
    return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(al_map_get_or(opts, "cli", null), selfDir, ["alien"], ["build/alien"], "alien CLI", "--cli", mnts)))(compiler(xarResolveTool(al_map_get_or(opts, "compiler", null), selfDir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler", mnts))), (() => {
  const repoRoot = xarDetectRepoRoot(selfDir, cli);
  return xarLetOkWith(e(xarErr(e, 1n)), (libDir(xarResolveLibDir(al_map_get_or(opts, "lib-dir", null), repoRoot)))(), (() => {
  const envNoCache = al_equal(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1");
  const noCache = al_or(al_map_get_or(opts, "no-cache", null), () => (al_truthy(envNoCache) ? al_bool((!(al_truthy(al_map_get_or(opts, "build-only", null))))) : null));
  if (al_truthy(noCache)) {
    return xarRunNoCache(opts, cli, compiler, libDir);
  } else {
    return xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts);
  }
})());
})());
  }
})())))));
  }
}

