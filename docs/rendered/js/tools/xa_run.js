// [Alien pure view (js) | 222 fns, 0 structs | 92 effectful]
// effects: sys-exec=35, io=6
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
// macro
function xarLetOk(bnds, ...body) {
  if ((bnds === null)) {
    if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const b = head(bnds);
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], sym("res#"), [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-ok"), tail(bnds), ...body]]]];
  }
}

/** Result binder invoking custom error handler (evar ebody) on (nil . err). */
// macro
function xarLetOkWith(errSpec, bnds, ...body) {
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
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("null"), [sym("car"), sym("res#")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-ok-with"), errSpec, tail(bnds), ...body]]]];
  }
}

/** Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg). */
// macro
function xarLetErrWith(errSpec, bnds, ...body) {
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
    return [sym("let"), [[sym("res#"), nth(1n, b)]], [sym("if"), [sym("eq"), [sym("car"), sym("res#")], [sym("quote"), sym("err")]], [sym("let"), [[evar, [sym("cdr"), sym("res#")]]], ebody], [sym("let"), [[head(b), [sym("cdr"), sym("res#")]]], [sym("xar-let-err-with"), errSpec, tail(bnds), ...body]]]];
  }
}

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

/** Build an internal shell command without inherited Bash options. */
/** @param {XarStrList} args @returns {XarStrList} */
function xarShellArgv(args) {
  return append(["env", "-u", "SHELLOPTS", "-u", "BASHOPTS", "/bin/sh", "-c"], args);
}

/** Write non-empty raw bytes to stdout verbatim via write-stdout without adding a trailing newline. */
/** @param {string} s @caps (!io !try) @returns {unknown} */
function xarWriteStdout(s) {
  if ((al_len(s) === 0n)) {
    return null;
  } else {
    const _r = xaTry(
      (() => {
        return writeStdout(s);
      })
    );
    return null;
  }
}

/** Build an argv invoking /bin/sh -c with SHELLOPTS and BASHOPTS stripped so caller shell options cannot alter internal helpers. */
/** @param {string} script @param {XarStrList} args @returns {XarStrList} */
function xarSafeShArgv(script, args) {
  return cons(
    "/usr/bin/env",
    cons(
      "-u",
      cons("SHELLOPTS", cons("-u", cons("BASHOPTS", cons("/bin/sh", cons("-c", cons(script, args))))))
    )
  );
}

/** Write non-empty raw bytes to fd 2 without adding a trailing newline (zero-fork print-err when LF-terminated). */
/** @param {string} s @param {bigint} n @caps (!io !fs-ro !exec !try) @returns {unknown} */
function xarPrintErrRaw(s, n) {
  if ((al_at(s, al_wrap((n - 1n))) === 10n)) {
    return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    const catBin = (al_truthy(xarExecutableP("/usr/bin/cat")) ? "/usr/bin/cat" : "/bin/cat");
    const cmd = xarShellArgv([("exec " + catBin + " >&2")]);
    const sp = xaTry(
      (() => {
        return procSpawn(cmd);
      })
    );
    if ((!(al_eq(al_at(sp, 0n), sym("ok"))))) {
      return printErr(s);
    } else {
      const h = al_at(sp, 1n);
      const wr = xaTry(
        (() => {
          procWrite(h, s);
          procWrite(h, null);
          return true;
        })
      );
      const _cl = (
        al_eq(al_at(wr, 0n), sym("ok"))
          ? null
          : xaTry(
            (() => {
              return procWrite(h, null);
            })
          )
      );
      const wt = xaTry(
        (() => {
          return procWait(h);
        })
      );
      if ((al_eq(al_at(wr, 0n), sym("ok")) && al_eq(al_at(wt, 0n), sym("ok")) && (al_at(wt, 1n) === 0n))) {
        return null;
      } else {
        return printErr(s);
      }
    }
  }
}

/** Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise. */
/** @param {string} s @caps (!io !fs-ro !exec !try) @returns {unknown} */
function xarWriteStderr(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((!(xarTryStat("/dev/stderr") === null))) {
    return xarPrintErrRaw(s, n);
  } else {
    return xarWriteStdout(s);
  }
}

/** Relay captured child stdout and stderr faithfully without adding spurious blank lines or trailing newlines. */
/** @param {string} out @param {string} err @caps (!io !fs-ro !exec !try) @returns {unknown} */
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
/** @param {string} msg @param {bigint} code @caps (!io !fs-ro !exec !try) @returns {bigint} */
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

/** Reject ASCII control bytes without going through generic sequence indexing. */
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
  return (
    stringp(s)
      ? ((al_len(s) > 0n) ? xarStrAllBytesLoop(s, 0n, al_len(s), xarDigitByteP) : null)
      : null
  );
}

/** Check whether a byte code is ASCII whitespace (space, tab, LF, CR). */
/** @param {bigint} cc @returns {boolean} */
function xarWsByteP(cc) {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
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
    const lo = bytesSkipWs(s, 0n);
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

/** Return true if needle occurs anywhere inside haystack. */
/** @param {unknown} hay @param {unknown} needle @returns {boolean} */
function xarStrContainsP(hay, needle) {
  return (
    al_bool((!(hay === null))) &&
    (al_bool((!(needle === null))) && al_bool((stringFind(hay, needle, 0n) >= 0n)))
  );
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
  return (al_str(whole) + "." + al_str(frac));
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

/** Split a path into non-empty segments without allocating for repeated slashes. */
/** @param {string} s @param {bigint} start @param {bigint} n @param {XarStrList} acc @returns {XarStrList} */
function xarSplitSlashesLoop(s, start, n, acc) {
  if ((start >= n)) {
    return reverse(acc);
  } else {
    const hit = bytesFindByte(s, start, 47n);
    if ((hit < 0n)) {
      return reverse(cons(al_sub(s, start, n), acc));
    } else if ((hit === start)) {
      return xarSplitSlashesLoop(s, al_wrap((start + 1n)), n, acc);
    } else {
      return xarSplitSlashesLoop(s, al_wrap((hit + 1n)), n, cons(al_sub(s, start, hit), acc));
    }
  }
}

/** Split a POSIX path on '/' while omitting empty segments and preserving spaces inside segments. */
function xarSplitSlashes(s) {
  if ((s === null)) {
    return null;
  } else {
    return xarSplitSlashesLoop(s, 0n, al_len(s), null);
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
  const r = xaTry(
    (() => {
      return readFile(path);
    })
  );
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
  const r = xaTry(
    (() => {
      return mmapFile(path);
    })
  );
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
    if (((elen > nlen) &&
      (al_at(buf, al_wrap((pos + nlen))) === 61n) &&
      al_truthy(stringEqAt(buf, pos, name)))) {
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
    const shCmd = "IFS=' \t\n'; set -f; unset -f '[' test printf 2>/dev/null; case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const ex = sysExec(xarSafeShArgv(shCmd, ["_", name]), "");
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
    if (((uidLine === null) && (llen >= 4n) && al_truthy(stringEqAt(buf, pos, "Uid:")))) {
      return xarParseProcStatusLoop(buf, nxt, n, al_sub(buf, al_wrap((pos + 4n)), end), capLine);
    } else if (((capLine === null) && (llen >= 7n) && al_truthy(stringEqAt(buf, pos, "CapEff:")))) {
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
      if (((al_len(utoks) < 4n) ||
        (!(al_truthy(xarUintStrP(nth(0n, utoks))))) ||
        (!(al_truthy(xarUintStrP(nth(1n, utoks))))) ||
        (!(al_truthy(xarUintStrP(nth(3n, utoks))))) ||
        (!(al_len(capS) === 16n)) ||
        (!(al_truthy(xarStrAllBytesLoop(capS, 0n, 16n, xarHexCharP)))))) {
        return [null, null, null];
      } else {
        const ruid = nth(0n, utoks);
        const euid = nth(1n, utoks);
        const fsuid = nth(3n, utoks);
        const lastNib = xarHexVal(al_at(capS, 15n));
        const unpriv = (
          al_equal(ruid, euid) &&
          (
            al_equal(euid, fsuid) &&
            (
              al_bool((!(al_equal(euid, "0")))) &&
              (al_bool((lastNib >= 0n)) && al_bool(((lastNib & 6n) === 0n)))
            )
          )
        );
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

/** Parse a non-empty unsigned decimal integer in buf[pos..end) (at most 15 digits), returning nil on invalid bytes. */
function xarParseUintSliceLoop(buf, i, end, acc) {
  if ((i >= end)) {
    return acc;
  } else {
    const c = al_at(buf, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xarParseUintSliceLoop(buf, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    } else {
      return null;
    }
  }
}

/** Parse an unsigned fixnum decimal integer from buf[pos..end), or return nil if empty, too long, or non-numeric. */
function xarParseUintSlice(buf, pos, end) {
  const n = al_wrap((end - pos));
  if (((n <= 0n) || (n > 15n))) {
    return null;
  } else {
    return xarParseUintSliceLoop(buf, pos, end, 0n);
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

/**
 * Locate the first matching mountinfo separator without accepting any hit past this line.
 * Extract (fstype . super-options) from the same line, or return nil if malformed.
 */
/** @param {string} buf @param {bigint} pos @param {bigint} end */
function xarMountinfoTailInLine(buf, pos, end) {
  const dash = stringFind(buf, " - ", pos);
  if (((dash < 0n) || (dash > al_wrap((end - 3n))))) {
    return null;
  } else {
    const ftS = al_wrap((dash + 3n));
    const sp1 = bytesFindByte(buf, ftS, 32n);
    const ftE = (((sp1 < 0n) || (sp1 > end)) ? end : sp1);
    if ((ftE <= ftS)) {
      return null;
    } else {
      const ft = al_sub(buf, ftS, ftE);
      const srcS = ((ftE < end) ? al_wrap((ftE + 1n)) : end);
      const sp2 = ((srcS < end) ? bytesFindByte(buf, srcS, 32n) : -1n);
      const sbS = (((sp2 >= 0n) && (sp2 < end)) ? al_wrap((sp2 + 1n)) : end);
      const sbOpts = ((sbS < end) ? al_sub(buf, sbS, end) : "");
      return cons(ft, sbOpts);
    }
  }
}

/**
 * Collect all /proc/self/mountinfo entries whose mount point is a path-boundary prefix of p, allocating only for matching lines.
 * Returns (t . entries) where each entry is #(mid pid mlen opts fstype sb-opts), or (nil . nil) on malformed matching lines.
 */
function xarMountCollectLoop(buf, pos, n, p, plen, acc) {
  if ((pos >= n)) {
    return cons(true, reverse(acc));
  } else {
    const nl = bytesFindByte(buf, pos, 10n);
    const end = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    const mpS = xarSkipSpacesLoop(buf, pos, end, 4n);
    if ((mpS < 0n)) {
      return xarMountCollectLoop(buf, nxt, n, p, plen, acc);
    } else {
      const mpE = bytesFindByte(buf, mpS, 32n);
      if (((mpE < 0n) || (mpE >= end))) {
        return xarMountCollectLoop(buf, nxt, n, p, plen, acc);
      } else if ((!(al_truthy(xarMountPrefixAtP(buf, mpS, mpE, p, plen))))) {
        return xarMountCollectLoop(buf, nxt, n, p, plen, acc);
      } else {
        const sp0 = bytesFindByte(buf, pos, 32n);
        const sp1 = (((sp0 >= 0n) && (sp0 < end)) ? bytesFindByte(buf, al_wrap((sp0 + 1n)), 32n) : -1n);
        const mid = (((sp0 >= 0n) && (sp0 < end)) ? xarParseUintSlice(buf, pos, sp0) : null);
        const pid = (((sp1 >= 0n) && (sp1 < end)) ? xarParseUintSlice(buf, al_wrap((sp0 + 1n)), sp1) : null);
        const bs = bytesFindByte(buf, mpS, 92n);
        const hasBs = (al_bool((bs >= 0n)) && al_bool((bs < mpE)));
        const optS = al_wrap((mpE + 1n));
        const optE0 = bytesFindByte(buf, optS, 32n);
        const optE = (((optE0 < 0n) || (optE0 > end)) ? end : optE0);
        const tail_2 = xarMountinfoTailInLine(buf, optE, end);
        if (((mid === null) || (pid === null) || (tail_2 === null) || al_truthy(hasBs))) {
          return cons(null, null);
        } else {
          return xarMountCollectLoop(buf, nxt, n, p, plen, cons([mid, pid, al_wrap((mpE - mpS)), al_sub(buf, optS, optE), head(tail_2), tail(tail_2)], acc));
        }
      }
    }
  }
}

/** Test whether any collected mount entry has mount ID equal to target-mid. */
function xarMountHasMidP(cands, targetMid) {
  if ((cands === null)) {
    return null;
  } else if ((al_at(head(cands), 0n) === targetMid)) {
    return true;
  } else {
    return xarMountHasMidP(tail(cands), targetMid);
  }
}

/** Find the unique root mount entry (mount point "/" with self-parent or parent outside cands), returning nil if absent or ambiguous. */
function xarMountFindRootLoop(xs, cands, root) {
  if ((xs === null)) {
    return root;
  } else {
    const m = head(xs);
    const mid = al_at(m, 0n);
    const pid = al_at(m, 1n);
    const mlen = al_at(m, 2n);
    if (((mlen === 1n) && ((pid === mid) || (!(al_truthy(xarMountHasMidP(cands, pid))))))) {
      if ((!(root === null))) {
        return null;
      } else {
        return xarMountFindRootLoop(tail(xs), cands, m);
      }
    } else {
      return xarMountFindRootLoop(tail(xs), cands, root);
    }
  }
}

/** Find a unique stacked over-mount child mounted at the exact same mount point as cur (follow_mount step). */
function xarMountFindSameChildLoop(xs, curMid, curMlen, hit) {
  if ((xs === null)) {
    if ((hit === null)) {
      return cons(sym("none"), null);
    } else {
      return cons(sym("ok"), hit);
    }
  } else {
    const m = head(xs);
    if (((al_at(m, 1n) === curMid) && (al_at(m, 2n) === curMlen) && (!(al_at(m, 0n) === curMid)))) {
      if ((!(hit === null))) {
        return cons(sym("ambig"), null);
      } else {
        return xarMountFindSameChildLoop(tail(xs), curMid, curMlen, m);
      }
    } else {
      return xarMountFindSameChildLoop(tail(xs), curMid, curMlen, hit);
    }
  }
}

/** Find the unique direct child of cur at the shallowest strictly deeper prefix of p (matching Linux VFS left-to-right lookup). */
function xarMountFindShallowChildLoop(xs, curMid, curMlen, best, bestMlen, ambig) {
  if ((xs === null)) {
    if (al_truthy(ambig)) {
      return cons(sym("ambig"), null);
    } else if ((best === null)) {
      return cons(sym("none"), null);
    } else {
      return cons(sym("ok"), best);
    }
  } else {
    const m = head(xs);
    const mlen = al_at(m, 2n);
    if (((al_at(m, 1n) === curMid) && (mlen > curMlen))) {
      if ((mlen < bestMlen)) {
        return xarMountFindShallowChildLoop(tail(xs), curMid, curMlen, m, mlen, null);
      } else if ((mlen === bestMlen)) {
        return xarMountFindShallowChildLoop(tail(xs), curMid, curMlen, best, bestMlen, true);
      } else {
        return xarMountFindShallowChildLoop(tail(xs), curMid, curMlen, best, bestMlen, ambig);
      }
    } else {
      return xarMountFindShallowChildLoop(tail(xs), curMid, curMlen, best, bestMlen, ambig);
    }
  }
}

/** Walk the Linux VFS mount tree from root to the active mount covering p, failing closed on ambiguity or cycles. */
function xarMountWalkLoop(cur, cands, steps) {
  if ((steps > 256n)) {
    return null;
  } else {
    const same = xarMountFindSameChildLoop(cands, al_at(cur, 0n), al_at(cur, 2n), null);
    if (al_eq(head(same), sym("ambig"))) {
      return null;
    } else if (al_eq(head(same), sym("ok"))) {
      return xarMountWalkLoop(tail(same), cands, al_wrap((steps + 1n)));
    } else {
      const nxt = xarMountFindShallowChildLoop(cands, al_at(cur, 0n), al_at(cur, 2n), null, 2147483647n, null);
      if (al_eq(head(nxt), sym("ambig"))) {
        return null;
      } else if (al_eq(head(nxt), sym("none"))) {
        return cur;
      } else {
        return xarMountWalkLoop(tail(nxt), cands, al_wrap((steps + 1n)));
      }
    }
  }
}

/** Resolve the active mountinfo entry #(mid pid mlen opts fstype sb-opts) covering canon-path respecting over-mounts, or nil on error. */
function xarMountResolve(mntBuf, canonPath) {
  if (((mntBuf === null) ||
    (!al_truthy(xarAbsPathP(canonPath))) ||
    al_truthy(xarHasBadCtrlP(canonPath)) ||
    al_truthy(xarStrContainsP(canonPath, " ")) ||
    al_truthy(xarStrContainsP(canonPath, "\\")))) {
    return null;
  } else {
    const col = xarMountCollectLoop(mntBuf, 0n, al_len(mntBuf), canonPath, al_len(canonPath), null);
    if ((head(col) === null)) {
      return null;
    } else {
      const cands = tail(col);
      const root = xarMountFindRootLoop(cands, cands, null);
      if ((root === null)) {
        return null;
      } else {
        return xarMountWalkLoop(root, cands, 0n);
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
  return (
    al_equal(ft, "ext4") ||
    (
      al_equal(ft, "btrfs") ||
      (
        al_equal(ft, "xfs") ||
        (
          al_equal(ft, "tmpfs") ||
          (
            al_equal(ft, "ext3") ||
            (
              al_equal(ft, "ext2") ||
              (
                al_equal(ft, "ramfs") ||
                (
                  al_equal(ft, "zfs") ||
                  (
                    al_equal(ft, "f2fs") ||
                    (
                      al_equal(ft, "jfs") ||
                      (al_equal(ft, "bcachefs") || (al_equal(ft, "reiserfs") || al_equal(ft, "overlay")))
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

/** Return true only when mountinfo confirms path's active mount resides on a strict POSIX-DAC local filesystem. */
function xarPosixDacMountP(mntBuf, canonPath) {
  const hit = xarMountResolve(mntBuf, canonPath);
  if ((hit === null)) {
    return null;
  } else {
    return xarPosixDacFstypeP(al_at(hit, 4n));
  }
}

/** Return true only when mountinfo confirms path's active mount does not carry the noexec option. */
function xarMountExecOkP(mntBuf, canonPath) {
  const hit = xarMountResolve(mntBuf, canonPath);
  if ((hit === null)) {
    return null;
  } else {
    const opts = al_at(hit, 3n);
    const sbOpts = al_at(hit, 5n);
    return (
      al_bool((!(al_truthy(xarMountHasOptLoop(opts, 0n, al_len(opts), "noexec", 6n))))) &&
      al_bool((!(al_truthy(xarMountHasOptLoop(sbOpts, 0n, al_len(sbOpts), "noexec", 6n)))))
    );
  }
}

/** Check whether a sys-stat or sys-lstat tuple represents a regular file (S_IFREG). */
function xarRegStatP(st) {
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool(((nth(2n, st) & 61440n) === 32768n)))
  );
}

/** Check whether a sys-stat or sys-lstat tuple represents a directory (S_IFDIR). */
function xarDirStatP(st) {
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(nth(3n, st) === null))) && al_bool(((nth(2n, st) & 61440n) === 16384n)))
  );
}

/** Check whether a sys-lstat tuple represents a symbolic link (S_IFLNK). */
function xarSymlinkStatP(st) {
  return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)));
}

/** Probe sys-stat under xa-try, returning nil on I/O errors (e.g. EACCES, ELOOP) so runner checks print clean diagnostics. */
/** @param {string} path @caps (!fs-ro !try) @returns {unknown} */
function xarTryStat(path) {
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
/** @param {string} path @caps (!fs-ro !try) @returns {unknown} */
function xarTryLstat(path) {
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
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xarRegularFileP(path) {
  return xarRegStatP(xarTryStat(path));
}

/** Check via sys-stat that a path exists and is a directory. */
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xarDirP(path) {
  return xarDirStatP(xarTryStat(path));
}

/** Check via sys-stat that a non-directory path has at least one execute permission bit. */
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xarExecutableP(path) {
  const st = xarTryStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Verify via sanitized shell test -x that the current user actually has execute permission on path. */
/** @param {string} path @caps !exec @returns {boolean} */
function xarExecOkSlowP(path) {
  return al_bool((nth(
    0n,
    sysExec(
      xarSafeShArgv("IFS=' \t\n'; set -f; unset -f '[' test 2>/dev/null; [ -x \"$1\" ]", ["_", path]),
      ""
    )
  ) === 0n));
}

/** Check that path is an executable regular file, avoiding a fork when all exec bits (0111) are set on an exec-capable mount. */
/** @param {string} path @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {boolean} */
function xarExecOkP(path, mnts) {
  const st = xarTryStat(path);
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
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok")) &&
    al_truthy(xarAbsPathP(al_vec_get_or(r, 1n, null))))) {
    return al_vec_get_or(r, 1n, null);
  } else {
    return null;
  }
}

/** Iteratively resolve path segments from root '/', enforcing intermediate directory existence, trailing-slash directory semantics, and following symlinks up to 40 hops. */
/** @param {string} cur @param {XarStrList} segs @param {bigint} hops @param {boolean} wantDir @caps (!fs-ro !try) @returns {unknown} */
function xarRealpathLoop(cur, segs, hops, wantDir) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    if ((al_truthy(wantDir) && (!al_truthy(xarDirStatP(xarTryLstat(cur)))))) {
      return null;
    } else {
      return cur;
    }
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xarRealpathLoop(cur, rem, hops, wantDir);
    } else if (al_equal(seg, "..")) {
      if ((!al_truthy(xarDirStatP(xarTryLstat(cur))))) {
        return null;
      } else {
        return xarRealpathLoop(xarDirname(cur), rem, hops, wantDir);
      }
    } else {
      const next = xarPathJoin(cur, seg);
      const st = xarTryLstat(next);
      if (al_truthy(xarSymlinkStatP(st))) {
        const tgt = sysReadlink(next);
        if (((tgt === null) || (al_len(tgt) === 0n) || al_truthy(xarHasBadCtrlP(tgt)))) {
          return null;
        } else {
          const ttrail = (al_bool((al_len(tgt) > 1n)) && al_bool((al_at(tgt, al_wrap((al_len(tgt) - 1n))) === 47n)));
          const nwant = ((rem === null) ? (al_truthy(wantDir) ? wantDir : ttrail) : wantDir);
          const tsegs = xarSplitSlashes(tgt);
          if (al_truthy(xarAbsPathP(tgt))) {
            return xarRealpathLoop("/", append(tsegs, rem), al_wrap((hops + 1n)), nwant);
          } else {
            return xarRealpathLoop(cur, append(tsegs, rem), al_wrap((hops + 1n)), nwant);
          }
        }
      } else if ((rem === null)) {
        if ((al_truthy(wantDir) && (!al_truthy(xarDirStatP(st))))) {
          return null;
        } else {
          return next;
        }
      } else if (al_truthy(xarDirStatP(st))) {
        return xarRealpathLoop(next, rem, hops, wantDir);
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
    if (al_truthy(xarAbsPathP(path))) {
      return xarRealpathLoop("/", xarSplitSlashes(path), 0n, wantDir);
    } else {
      const cwd = xarTryGetcwd();
      if ((cwd === null)) {
        return null;
      } else {
        return xarRealpathLoop("/", xarSplitSlashes(xarPathJoin(cwd, path)), 0n, wantDir);
      }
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
      if (((!al_truthy(xarHasDotSegP(xarSplitSlashes(pwdClean)))) &&
        al_truthy(xarDirP(pwdClean)) &&
        al_equal(xarRealpath(pwdClean), phys))) {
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
/** @param {XarStrList} segs @param {XarStrList} stk @caps (!fs-ro !try) @returns {unknown} */
function xarWalkAbsSymlinkStack(segs, stk) {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xarWalkAbsSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xarWalkAbsSymlinkStack(rem, ((stk === null) ? null : tail(stk)));
    } else {
      const next = ((stk === null) ? ("/" + seg) : (head(stk) + "/" + seg));
      const st = xarTryLstat(next);
      if (al_truthy(xarSymlinkStatP(st))) {
        const os = ((stk === null) ? xarAppleOsSymlinkTarget(next) : null);
        if ((os === null)) {
          return next;
        } else {
          return xarWalkAbsSymlinkStack(rem, [os, "/private"]);
        }
      } else {
        return xarWalkAbsSymlinkStack(rem, cons(next, stk));
      }
    }
  }
}

/** Incrementally walk a relative path's segments with a normalized stack (preserving leading '..'), lstat-checking every pushed component before '..' can pop it. */
/** @param {XarStrList} segs @param {unknown} stk @caps (!fs-ro !try) @returns {unknown} */
function xarWalkRelSymlinkStack(segs, stk) {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xarWalkRelSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      if (((!(stk === null)) && (!(al_equal(head(head(stk)), ".."))))) {
        return xarWalkRelSymlinkStack(rem, tail(stk));
      } else {
        const next = ((stk === null) ? ".." : (tail(head(stk)) + "/.."));
        return xarWalkRelSymlinkStack(rem, cons(cons("..", next), stk));
      }
    } else {
      const next = ((stk === null) ? seg : (tail(head(stk)) + "/" + seg));
      const st = xarTryLstat(next);
      if (al_truthy(xarSymlinkStatP(st))) {
        return next;
      } else {
        return xarWalkRelSymlinkStack(rem, cons(cons(seg, next), stk));
      }
    }
  }
}

/** Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot evade symlink guards. */
/** @param {string} absPath @caps (!fs-ro !try) @returns {unknown} */
function xarCheckAbsSymlinkHit(absPath) {
  return xarWalkAbsSymlinkStack(xarSplitSlashes(absPath), null);
}

/** Check every incrementally-pushed prefix of a relative path without prepending $PWD. */
/** @param {string} relPath @caps (!fs-ro !try) @returns {unknown} */
function xarCheckRelSymlinkHit(relPath) {
  return xarWalkRelSymlinkStack(xarSplitSlashes(relPath), null);
}

/** Walk prefix components of a read-only module or --lib-dir path via sys-lstat without prepending $PWD for relative paths. */
/** @param {unknown} path @caps (!fs-ro !try) @returns {unknown} */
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

/**
 * Return the canonical absolute path of the running executable via sys-readlink on /proc/self/exe; without /proc
 * (macOS) fall back to argv0 when absolute or containing '/' (`build/alien-run`, canonicalized against the CWD).
 */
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
  } else if (((al_len(argv0) > 0n) && (stringFind(argv0, "/", 0n) >= 0n))) {
    const rp = xarRealpath(argv0);
    if ((stringp(rp) && al_truthy(xarAbsPathP(rp)))) {
      return rp;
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
/** @caps (!fs-ro !try) @returns {boolean} */
function xarHostIsMacosP() {
  return (
    (xarTryLstat("/proc/self") === null)
      ? xarRegularFileP("/System/Library/CoreServices/SystemVersion.plist")
      : null
  );
}

/**
 * Physical directory ("/private/tmp" or "/private/var") behind the two root-owned Apple OS symlinks /tmp and /var
 * on a macOS host, or nil for every other path, link target or host (which the symlink guards keep refusing).
 */
/** @param {string} p @caps (!fs-ro !try) @returns {unknown} */
function xarAppleOsSymlinkTarget(p) {
  if (((al_equal(p, "/tmp") || al_equal(p, "/var")) && al_truthy(xarHostIsMacosP()))) {
    const r = xaTry(
      (() => {
        return sysReadlink(p);
      })
    );
    const tg = (al_eq(al_at(r, 0n), sym("ok")) ? al_at(r, 1n) : null);
    const phys = ("/private" + p);
    if ((stringp(tg) &&
      (al_equal(tg, ("private" + p)) || al_equal(tg, phys)) &&
      (!al_truthy(xarSymlinkStatP(xarTryLstat("/private")))) &&
      (!al_truthy(xarSymlinkStatP(xarTryLstat(phys)))) &&
      al_truthy(xarDirP(phys)))) {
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
/** @returns {string} */
function xarShPortableFns() {
  return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ";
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

/**
 * POSIX shell trust predicates for PATH tool discovery (matching tools/xa_cli.aln plus non-UPG group-write and
 * intermediate symlink-hop checks): unsets shadow functions incl. '['/true, skips empty/relative/dot PATH entries,
 * verifies owner under $HOME, and rejects world/untrusted-group writable hits, intermediate symlink dirs, and ancestors.
 */
/** @returns {string} */
function xarShTrustFns() {
  return "IFS=' \t\n'; set -f; unset -f '[' test true ls id getent readlink printf 2>/dev/null; upg_ok() { u=$(PATH=/usr/bin:/bin id -un 2>/dev/null) || return 1; [ \"$1\" = \"$u\" ] || return 1; ent=$(PATH=/usr/bin:/bin getent group \"$1\" 2>/dev/null) || return 1; mem=\"${ent##*:}\"; [ -z \"$mem\" ] || [ \"$mem\" = \"$u\" ]; }; chk() { [ -O \"$1\" ] || return 1; m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; anc_ok() { d=\"$1\"; while :; do m=$(PATH=/usr/bin:/bin ls -ldL -- \"$d\" 2>/dev/null) || return 1; case \"$m\" in ????????w[tT]*) ;; ????????w*) return 1;; ?????w*) set -- \"$d\" $m; upg_ok \"$5\" || return 1; d=\"$1\";; esac; [ \"$d\" = / ] && return 0; n=\"${d%/*}\"; [ -n \"$n\" ] || n=/; d=\"$n\"; done; }; no_uw() { m=$(PATH=/usr/bin:/bin ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; upg_ok \"$5\" || return 1;; esac; return 0; }; under_home() { case \"${HOME-}\" in /*) ;; *) return 1;; esac; h=\"${HOME-}\"; while [ \"${#h}\" -gt 1 ]; do case \"$h\" in */) h=\"${h%/}\";; *) break;; esac; done; [ \"$h\" != \"/\" ] || return 1; case \"$1\" in \"$h\"|\"$h\"/*) return 0;; esac; rh=$(PATH=/usr/bin:/bin readlink -f -- \"$h\" 2>/dev/null || :); rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null || :); if [ -n \"$rh\" ] && [ \"$rh\" != \"/\" ] && [ -n \"$rp\" ]; then case \"$rp\" in \"$rh\"|\"$rh\"/*) return 0;; esac; fi; return 1; }; chain_ok() { _p=\"$1\"; _hops=0; while :; do case \"$_p\" in /*) ;; *) return 1;; esac; _cur=\"/\"; _rem=\"${_p#/}\"; while [ -n \"$_rem\" ]; do _seg=\"${_rem%%/*}\"; if [ \"$_seg\" = \"$_rem\" ]; then _rem=\"\"; else _rem=\"${_rem#*/}\"; fi; anc_ok \"$_cur\" || return 1; case \"$_seg\" in ''|.) continue;; ..) if [ \"$_cur\" != \"/\" ]; then _cur=\"${_cur%/*}\"; [ -n \"$_cur\" ] || _cur=\"/\"; fi; continue;; esac; if [ \"$_cur\" = \"/\" ]; then _nxt=\"/$_seg\"; else _nxt=\"$_cur/$_seg\"; fi; if [ -L \"$_nxt\" ]; then no_uw \"$_cur\" || return 1; if under_home \"$_cur\"; then chk \"$_cur\" || return 1; fi; _hops=$((_hops + 1)); [ \"$_hops\" -le 40 ] || return 1; _tgt=$(PATH=/usr/bin:/bin readlink -- \"$_nxt\" 2>/dev/null) || return 1; [ -n \"$_tgt\" ] || return 1; case \"$_tgt\" in /*) _p=\"$_tgt\";; *) if [ \"$_cur\" = \"/\" ]; then _p=\"/$_tgt\"; else _p=\"$_cur/$_tgt\"; fi;; esac; if [ -n \"$_rem\" ]; then _p=\"$_p/$_rem\"; fi; continue 2; fi; _cur=\"$_nxt\"; done; return 0; done; }; chk_hit() { [ -f \"$1\" ] && [ -x \"$1\" ] || return 1; chain_ok \"$1\" || return 1; hd=\"${1%/*}\"; [ -n \"$hd\" ] || hd=\"/\"; no_uw \"$hd\" && no_uw \"$1\" && anc_ok \"$hd\" || return 1; rp=$(PATH=/usr/bin:/bin readlink -f -- \"$1\" 2>/dev/null) || return 1; [ -n \"$rp\" ] || return 1; rhd=\"${rp%/*}\"; [ -n \"$rhd\" ] || rhd=\"/\"; no_uw \"$rhd\" && no_uw \"$rp\" && anc_ok \"$rhd\" || return 1; if under_home \"$1\"; then chk \"$hd\" && chk \"$1\" || return 1; fi; if under_home \"$rp\"; then chk \"$rhd\" && chk \"$rp\" || return 1; fi; return 0; }; path_hit() ( _nl='\n'; _ifs=\"$IFS\"; IFS=:; set -f; for _d in ${PATH-}; do IFS=\"$_ifs\"; case \"$_d\" in /*) ;; *) continue;; esac; case \"$_d\" in *\"$_nl\"*) continue;; esac; case \"$_d/\" in */./*|*/../*) continue;; esac; while [ \"${#_d}\" -gt 1 ]; do case \"$_d\" in */) _d=\"${_d%/}\";; *) break;; esac; done; if [ \"$_d\" = / ]; then _p=\"/$1\"; else _p=\"$_d/$1\"; fi; if [ -f \"$_p\" ] && [ -x \"$_p\" ] && chk_hit \"$_p\"; then printf '%s' \"$_p\"; exit 0; fi; done; exit 1 )";
}

/** Resolve a bare binary name on trusted absolute PATH entries, skipping empty/relative/dot entries and verifying owner/permissions. */
/** @param {string} name @caps (!fs-ro !exec !try) @returns {unknown} */
function xarWhich(name) {
  if (((al_len(name) === 0n) ||
    al_equal(name, ".") ||
    al_equal(name, "..") ||
    (bytesFindByte(name, 0n, 47n) >= 0n) ||
    al_truthy(xarHasBadCtrlP(name)))) {
    return null;
  } else {
    const ex = sysExec(
      [
        "/usr/bin/env",
        "-u",
        "SHELLOPTS",
        "-u",
        "BASHOPTS",
        "/bin/sh",
        "-c",
        (xarShTrustFns() + "; case \"$1\" in ''|.|..|*/*) exit 1;; esac; path_hit \"$1\""),
        "_",
        name
      ],
      ""
    );
    const rc = nth(0n, ex);
    const out = xarStripOneNl(nth(1n, ex));
    if (((rc === 0n) &&
      al_truthy(xarAbsPathP(out)) &&
      (!al_truthy(xarHasBadCtrlP(out))) &&
      al_truthy(xarRegularFileP(out)) &&
      al_truthy(xarExecutableP(out)))) {
      return out;
    } else {
      return null;
    }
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
/** @param {XarStrList} names @caps (!fs-ro !exec !try) @returns {unknown} */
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

/** Resolve an explicit or auto-discovered helper binary (sibling of self or trusted PATH; never untrusted CWD). */
/** @param {unknown} explicit @param {string} selfDir @param {XarStrList} names @param {string} label @param {string} flag @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarResolveTool(explicit, selfDir, names, label, flag, mnts) {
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
      const wh = xarWhichFirst(names);
      if ((!(wh === null))) {
        return cons(true, wh);
      } else {
        return cons(
          null,
          ("no native " + al_list_head_or(names, label) + " found (pass " + flag + " <path> or run 'make all')")
        );
      }
    }
  }
}

/** Detect the Alien repository root strictly from the runner's or CLI's own build/ parent directory (never untrusted CWD). */
/** @param {string} selfDir @param {string} cliPath @caps (!fs-ro !try) @returns {unknown} */
function xarDetectRepoRoot(selfDir, cliPath) {
  const selfParent = (
    (al_truthy(xarAbsPathP(selfDir)) && al_equal(xarBasename(selfDir), "build"))
      ? xarDirname(selfDir)
      : null
  );
  const cliDir = (al_truthy(xarAbsPathP(cliPath)) ? xarDirname(cliPath) : "");
  const cliParent = (
    (al_truthy(xarAbsPathP(cliDir)) && al_equal(xarBasename(cliDir), "build"))
      ? xarDirname(cliDir)
      : null
  );
  if (((!(selfParent === null)) && al_truthy(xarDirP(selfParent)))) {
    return selfParent;
  } else if (((!(cliParent === null)) && al_truthy(xarDirP(cliParent)))) {
    return cliParent;
  } else {
    return null;
  }
}

/** Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free. */
/** @param {unknown} explicit @param {unknown} repoRoot @caps (!fs-ro !try) @returns {XarResult} */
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
  const ex = sysExec(
    xarSafeShArgv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", ["_", pfx]),
    ""
  );
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if (((rc === 0n) && (al_len(out) > 0n) && (!al_truthy(xarHasBadCtrlP(out))))) {
    return cons(true, out);
  } else {
    return cons(null, "failed to create private temporary directory");
  }
}

/** Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem. */
/** @param {string} parent @param {string} pfx @caps !exec @returns {XarResult} */
function xarMktempDirIn(parent, pfx) {
  const ex = sysExec(
    xarSafeShArgv("IFS=' \t\n'; set -f; unset -f mktemp chmod printf 2>/dev/null; PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && (chmod -- 00700 \"$d\" 2>/dev/null || chmod -- 0700 \"$d\") && printf '%s' \"$d\"", ["_", parent, pfx]),
    ""
  );
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if (((rc === 0n) && (al_len(out) > 0n) && (!al_truthy(xarHasBadCtrlP(out))))) {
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

/** Decode an ASCII hexadecimal byte ('0'-'9', 'a'-'f', 'A'-'F') into 0..15, or -1 if invalid. */
/** @param {bigint} c @returns {bigint} */
function xarHexValCi(c) {
  if (((c >= 48n) && (c <= 57n))) {
    return al_wrap((c - 48n));
  } else if (((c >= 97n) && (c <= 102n))) {
    return al_wrap((c - 87n));
  } else if (((c >= 65n) && (c <= 70n))) {
    return al_wrap((c - 55n));
  } else {
    return -1n;
  }
}

/** Tail-recursively parse a non-empty hexadecimal unsigned integer string (at most 14 digits), returning nil on invalid bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {unknown} */
function xarParseHexUintLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const v = xarHexValCi(al_at(s, i));
    if ((v < 0n)) {
      return null;
    } else {
      return xarParseHexUintLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc << 4n)) + v)));
    }
  }
}

/** Parse a non-empty ASCII hexadecimal unsigned integer (e.g. stat %f mode), returning nil on malformed input. */
/** @param {unknown} s @returns {unknown} */
function xarParseHexUint(s) {
  const n = (stringp(s) ? al_len(s) : 0n);
  if (((n === 0n) || (n > 14n))) {
    return null;
  } else {
    return xarParseHexUintLoop(s, 0n, n, 0n);
  }
}

/** Split on a single byte, preserving empty fields (or omitting the last empty field for lines). */
/** @param {string} s @param {bigint} start @param {bigint} n @param {bigint} sep @param {boolean} omitFinalEmpty @param {XarStrList} acc @returns {XarStrList} */
function xarSplitByteLoop(s, start, n, sep, omitFinalEmpty, acc) {
  if ((start >= n)) {
    return reverse((al_truthy(omitFinalEmpty) ? acc : cons("", acc)));
  } else {
    const hit = bytesFindByte(s, start, sep);
    if ((hit < 0n)) {
      return reverse(cons(al_sub(s, start, n), acc));
    } else {
      return xarSplitByteLoop(s, al_wrap((hit + 1n)), n, sep, omitFinalEmpty, cons(al_sub(s, start, hit), acc));
    }
  }
}

/** Parse one pipe-delimited stat line (%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z) into #(mode-int uid-str nlink-str fp-str), or nil. */
/** @param {string} line @returns {unknown} */
function xarParseStatRec(line) {
  const fs = xarSplitByteLoop(line, 0n, al_len(line), 124n, null, null);
  if ((!(al_len(fs) === 10n))) {
    return null;
  } else {
    const modeS = nth(0n, fs);
    const uidS = nth(1n, fs);
    const nlinkS = nth(2n, fs);
    const devS = nth(3n, fs);
    const inoS = nth(4n, fs);
    const szS = nth(5n, fs);
    const mtS = nth(6n, fs);
    const ctS = nth(7n, fs);
    const mnsS = nth(8n, fs);
    const cnsS = nth(9n, fs);
    const modeI = xarParseHexUint(modeS);
    if (((modeI === null) ||
      (!al_truthy(xarUintStrP(uidS))) ||
      (!al_truthy(xarUintStrP(nlinkS))) ||
      (!al_truthy(xarUintStrP(devS))) ||
      (!al_truthy(xarUintStrP(inoS))) ||
      (!al_truthy(xarUintStrP(szS))) ||
      (al_len(mtS) === 0n) ||
      (al_len(ctS) === 0n) ||
      (al_len(mnsS) === 0n) ||
      (al_len(cnsS) === 0n))) {
      return null;
    } else {
      return [
        modeI,
        uidS,
        nlinkS,
        (devS + ":" + inoS + ":" + szS + ":" + mtS + ":" + ctS + ":" + mnsS + ":" + cnsS + ":" + modeS)
      ];
    }
  }
}

/** Parse a list of stat output lines into parsed records, returning nil if any line is malformed. */
/** @param {XarStrList} lines @param {unknown} acc @returns {unknown} */
function xarParseStatLinesLoop(lines, acc) {
  if ((lines === null)) {
    return reverse(acc);
  } else {
    const rec = xarParseStatRec(head(lines));
    if ((rec === null)) {
      return null;
    } else {
      return xarParseStatLinesLoop(tail(lines), cons(rec, acc));
    }
  }
}

/**
 * Query authoritative kernel stat metadata (mode/uid/nlink/dev/ino/size/mtime/ctime) for paths in one direct stat call (no shell).
 * macOS BSD stat prints the same ten fields via `stat [-L] -f` (%Xp hex mode, %l nlink, %z size, %m/%c and %Sm/%Sc).
 */
/** @param {boolean} followP @param {XarStrList} paths @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarStatBatch(followP, paths) {
  const bsd = xarHostIsMacosP();
  const flags = (al_truthy(bsd) ? (
    al_truthy(followP)
      ? ["-L", "-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
      : ["-f", "%Xp|%u|%l|%d|%i|%z|%m|%c|%Sm|%Sc"]
  ) : [(al_truthy(followP) ? "-Lc" : "-c"), "%f|%u|%h|%d|%i|%s|%Y|%Z|%y|%z"]);
  const cmd = cons("stat", append(flags, cons("--", paths)));
  const ex = sysExec(cmd, "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if ((!(rc === 0n))) {
    return cons(null, "stat failed");
  } else {
    const lines = xarSplitByteLoop(out, 0n, al_len(out), 10n, true, null);
    const recs = ((al_len(lines) === al_len(paths)) ? xarParseStatLinesLoop(lines, null) : null);
    if ((recs === null)) {
      return cons(null, "unexpected stat output");
    } else {
      return cons(true, recs);
    }
  }
}

/** Verify that a stat record is a non-symlink mode-0700 directory owned by uid-str. */
/** @param {unknown} rec @param {string} uidStr @returns {boolean} */
function xarStatRecDir0700P(rec, uidStr) {
  return (
    al_bool((!(rec === null))) &&
    (
      al_bool(((al_at(rec, 0n) & 61440n) === 16384n)) &&
      (al_bool(((al_at(rec, 0n) & 4095n) === 448n)) && al_equal(al_at(rec, 1n), uidStr))
    )
  );
}

/** Verify that a stat record is a non-symlink regular file with exact permission bits, owner uid-str, and nlink == 1. */
/** @param {unknown} rec @param {string} uidStr @param {bigint} wantMode @returns {boolean} */
function xarStatRecRegP(rec, uidStr, wantMode) {
  return (
    al_bool((!(rec === null))) &&
    (
      al_bool(((al_at(rec, 0n) & 61440n) === 32768n)) &&
      (
        al_bool(((al_at(rec, 0n) & 4095n) === wantMode)) &&
        (al_equal(al_at(rec, 1n), uidStr) && al_equal(al_at(rec, 2n), "1"))
      )
    )
  );
}

/** Verify that a stat record is a non-symlink regular file (S_IFREG). */
/** @param {unknown} rec @returns {boolean} */
function xarStatRecAnyRegP(rec) {
  return (al_bool((!(rec === null))) && al_bool(((al_at(rec, 0n) & 61440n) === 32768n)));
}

/** Compute authoritative stat fingerprints (canonical-path:dev:ino:size:mtime:ctime:mode) for compiler and CLI binaries. */
/** @param {string} compiler @param {string} cli @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarStatFingerprint(compiler, cli) {
  const rp1 = xarRealpath(compiler);
  const rp2 = xarRealpath(cli);
  const p1 = ((!(rp1 === null)) ? rp1 : compiler);
  const p2 = ((!(rp2 === null)) ? rp2 : cli);
  const sr = xarStatBatch(true, [compiler, cli]);
  if ((head(sr) === null)) {
    return cons(null, "failed to stat compiler/CLI binaries for cache fingerprint");
  } else {
    const recs = tail(sr);
    const r1 = nth(0n, recs);
    const r2 = nth(1n, recs);
    return cons(true, (p1 + ":" + al_at(r1, 3n) + "\n" + p2 + ":" + al_at(r2, 3n)));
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
  return (
    al_bool((al_wrap((i + 6n)) <= n)) &&
    (
      al_bool((xarAsciiTolower(al_at(s, i)) === 105n)) &&
      (
        al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 1n)))) === 109n)) &&
        (
          al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 2n)))) === 112n)) &&
          (
            al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 3n)))) === 111n)) &&
            (
              al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 4n)))) === 114n)) &&
              al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 5n)))) === 116n))
            )
          )
        )
      )
    )
  );
}

/** Probe only possible initial bytes of a mixed-case import token, skipping intervening bytes natively. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} initial @returns {boolean} */
function xarFindImportLoop(s, i, n, initial) {
  const p = bytesFindByte(s, i, initial);
  return (
    (p >= 0n)
      ? (
        (al_wrap((p + 6n)) <= n)
          ? al_or(xarImportAtP(s, p, n), () => xarFindImportLoop(s, al_wrap((p + 1n)), n, initial))
          : null
      )
      : null
  );
}

/** Fall back to AST scanning on any case of `import` or a possible escaped symbol. */
/** @param {unknown} s @returns {boolean} */
function xarMayHaveImportP(s) {
  return (
    (!(s === null))
      ? (
        (bytesFindByte(s, 0n, 124n) >= 0n)
          ? true
          : (
            (bytesFindByte(s, 0n, 92n) >= 0n)
              ? true
              : (() => {
                const n = al_len(s);
                return al_or(xarFindImportLoop(s, 0n, n, 105n), () => xarFindImportLoop(s, 0n, n, 73n));
              })()
          )
      )
      : null
  );
}

/** Check whether a byte is a valid leading character of a module segment (letter or underscore). */
/** @param {bigint} c @returns {boolean} */
function xarModSegStartP(c) {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen). */
/** @param {bigint} c @returns {boolean} */
function xarModSegCharP(c) {
  return al_or(
    xarModSegStartP(c),
    () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n)))
  );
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
/** @param {string} cur @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
function xarProbeModSegsLoop(cur, segs) {
  if ((tail(segs) === null)) {
    const leaf = xarPathJoin(cur, (head(segs) + ".aln"));
    const st = xarTryLstat(leaf);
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
    const st = xarTryLstat(next);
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
/** @param {unknown} root @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
function xarProbeOneModRoot(root, segs) {
  if (((root === null) || (al_len(root) === 0n))) {
    return cons(sym("missing"), null);
  } else {
    const clean = xarStripTrailingSlashes(root, al_len(root));
    const shit = xarModPathSymlinkHit(clean);
    if ((!(shit === null))) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + shit));
    } else {
      const st = xarTryLstat(clean);
      if ((!al_truthy(xarDirStatP(st)))) {
        return cons(sym("missing"), null);
      } else {
        return xarProbeModSegsLoop(clean, segs);
      }
    }
  }
}

/** Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks. */
/** @param {string} entryDir @param {unknown} libDir @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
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
/** @param {string} modName @param {string} entryDir @param {unknown} libDir @caps (!fs-ro !try) @returns {XarTagResult} */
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
      return cons(
        sym("err"),
        ("Module error: module '" + modName + "' not found in " + entryDir + " or " + libDir)
      );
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
    return al_str(arg);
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
      const nm = al_str(arg);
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
      const mname = ((pairp(tail(f)) && symbolp(head(tail(f)))) ? al_str(head(tail(f))) : null);
      const in2 = ((!(mname === null)) ? mapPut(inlines, mname, true) : inlines);
      return xarLetOk((cr(
        (
          pairp(tail(f))
            ? xarScanModChildren(tail(tail(f)), mname, seenImps, impsRev)
            : cons(true, cons(seenImps, impsRev))
        )
      ))(), xarScanAstModsLoop(tail(forms), in2, head(cr), tail(cr)));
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

/** Test whether the 6 bytes at index i spell 'module' case-insensitively. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xarModuleAtP(s, i, n) {
  return (
    al_bool((al_wrap((i + 6n)) <= n)) &&
    (
      al_bool((xarAsciiTolower(al_at(s, i)) === 109n)) &&
      (
        al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 1n)))) === 111n)) &&
        (
          al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 2n)))) === 100n)) &&
          (
            al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 3n)))) === 117n)) &&
            (
              al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 4n)))) === 108n)) &&
              al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 5n)))) === 101n))
            )
          )
        )
      )
    )
  );
}

/** Advance past optional line-0 `#!` shebang matching `try-parse-lisp`. */
// local
/** @param {string} s @param {bigint} n @returns {bigint} */
function xarRawSkipShebang(s, n) {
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

/** Skip ASCII whitespace and `;`-to-newline comments natively. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarRawSkipWs(s, i, n) {
  const p = bytesSkipWs(s, i);
  if ((p >= n)) {
    return n;
  } else if ((al_at(s, p) === 59n)) {
    const nl = bytesFindByte(s, al_wrap((p + 1n)), 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return xarRawSkipWs(s, al_wrap((nl + 1n)), n);
    }
  } else {
    return p;
  }
}

/** Advance through a `"..."` or `|...|` literal in O(N) total bytes by retaining the next terminator offset `q` across non-terminator escapes. */
// local
/** @param {string} s @param {bigint} n @param {bigint} term @param {bigint} q @param {bigint} bs @returns {bigint} */
function xarRawSkipLitLoop(s, n, term, q, bs) {
  if (((bs < 0n) || (bs > q))) {
    return al_wrap((q + 1n));
  } else if ((al_wrap((bs + 1n)) === q)) {
    const next = al_wrap((bs + 2n));
    if ((next >= n)) {
      return -1n;
    } else {
      const nq = bytesFindByte(s, next, term);
      if ((nq < 0n)) {
        return -1n;
      } else {
        return xarRawSkipLitLoop(s, n, term, nq, bytesFindByte(s, next, 92n));
      }
    }
  } else {
    const next = al_wrap((bs + 2n));
    if ((next >= n)) {
      return -1n;
    } else {
      return xarRawSkipLitLoop(s, n, term, q, bytesFindByte(s, next, 92n));
    }
  }
}

/** Skip a `"..."` string or `|...|` bar-symbol literal in linear O(N) time using native `bytes-find-byte`, returning -1 if unterminated. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} term @returns {bigint} */
function xarRawSkipLit(s, i, n, term) {
  if ((i >= n)) {
    return -1n;
  } else {
    const q = bytesFindByte(s, i, term);
    if ((q < 0n)) {
      return -1n;
    } else {
      return xarRawSkipLitLoop(s, n, term, q, bytesFindByte(s, i, 92n));
    }
  }
}

/** Skip a balanced S-expression starting with `depth >= 1` after `(` or `#(`, inlining whitespace, comments, and post-atom delimiters. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {boolean} dq @returns {bigint} */
function xarRawSkipBalanced(s, i, n, depth, dq) {
  const p = (((i < n) && (al_at(s, i) > 32n)) ? i : bytesSkipWs(s, i));
  if ((p >= n)) {
    return -1n;
  } else {
    const c = al_at(s, p);
    if ((c === 41n)) {
      if (al_truthy(dq)) {
        return -1n;
      } else if ((depth <= 1n)) {
        return al_wrap((p + 1n));
      } else {
        return xarRawSkipBalanced(s, al_wrap((p + 1n)), n, al_wrap((depth - 1n)), null);
      }
    } else if ((c === 40n)) {
      return xarRawSkipBalanced(s, al_wrap((p + 1n)), n, al_wrap((depth + 1n)), null);
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((p + 1n)), 10n);
      if ((nl < 0n)) {
        return -1n;
      } else {
        return xarRawSkipBalanced(s, al_wrap((nl + 1n)), n, depth, dq);
      }
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(s, al_wrap((p + 1n))) === 40n))) {
      return xarRawSkipBalanced(s, al_wrap((p + 2n)), n, al_wrap((depth + 1n)), null);
    } else if (((c === 34n) || (c === 124n))) {
      const end = xarRawSkipLit(s, al_wrap((p + 1n)), n, c);
      if ((end < 0n)) {
        return -1n;
      } else {
        return xarRawSkipBalanced(s, end, n, depth, null);
      }
    } else if (((c === 39n) || (c === 96n))) {
      return xarRawSkipBalanced(s, al_wrap((p + 1n)), n, depth, true);
    } else if ((c === 44n)) {
      const step = (((al_wrap((p + 1n)) < n) && (al_at(s, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      return xarRawSkipBalanced(s, al_wrap((p + step)), n, depth, true);
    } else {
      const end = bytesScanAtom(s, al_wrap((p + 1n)));
      if ((end >= n)) {
        return -1n;
      } else {
        const c1 = al_at(s, end);
        if ((c1 === 32n)) {
          return xarRawSkipBalanced(s, al_wrap((end + 1n)), n, depth, null);
        } else if ((c1 === 41n)) {
          if ((depth <= 1n)) {
            return al_wrap((end + 1n));
          } else {
            return xarRawSkipBalanced(s, al_wrap((end + 1n)), n, al_wrap((depth - 1n)), null);
          }
        } else {
          return xarRawSkipBalanced(s, end, n, depth, null);
        }
      }
    }
  }
}

/** Skip one raw S-expression datum (including leading quote prefixes), returning end offset or -1 on error. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xarRawSkipDatum(s, i, n) {
  const p = xarRawSkipWs(s, i, n);
  if ((p >= n)) {
    return -1n;
  } else {
    const c = al_at(s, p);
    if ((c === 41n)) {
      return -1n;
    } else if ((c === 40n)) {
      return xarRawSkipBalanced(s, al_wrap((p + 1n)), n, 1n, null);
    } else if (((c === 35n) && (al_wrap((p + 1n)) < n) && (al_at(s, al_wrap((p + 1n))) === 40n))) {
      return xarRawSkipBalanced(s, al_wrap((p + 2n)), n, 1n, null);
    } else if (((c === 34n) || (c === 124n))) {
      return xarRawSkipLit(s, al_wrap((p + 1n)), n, c);
    } else if (((c === 39n) || (c === 96n))) {
      return xarRawSkipDatum(s, al_wrap((p + 1n)), n);
    } else if ((c === 44n)) {
      const step = (((al_wrap((p + 1n)) < n) && (al_at(s, al_wrap((p + 1n))) === 64n)) ? 2n : 1n);
      return xarRawSkipDatum(s, al_wrap((p + step)), n);
    } else {
      const end = bytesScanAtom(s, p);
      if ((end <= p)) {
        return al_wrap((p + 1n));
      } else {
        return end;
      }
    }
  }
}

/** Parse a tiny single-form slice `(import ...)` via `try-parse-lisp` and validate it via `xar-check-import-form`. */
// local
/** @param {string} txt @param {bigint} start @param {bigint} end @param {unknown} curMod @param {XarStrSet} seenImps @param {XarStrList} impsRev */
function xarCheckRawImport(txt, start, end, curMod, seenImps, impsRev) {
  const r = tryParseLisp(al_sub(txt, start, end));
  if ((!(al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))))) {
    return [sym("fallback"), null, null];
  } else {
    const fs = al_vec_get_or(r, 1n, null);
    if ((pairp(fs) && (tail(fs) === null) && pairp(head(fs)))) {
      const ir = xarCheckImportForm(head(fs), curMod, seenImps, impsRev);
      if (al_truthy(head(ir))) {
        return [sym("ok"), head(tail(ir)), tail(tail(ir))];
      } else {
        return [sym("err"), tail(ir), null];
      }
    } else {
      return [sym("fallback"), null, null];
    }
  }
}

/** Parse one tiny token slice via `try-parse-lisp` to decode bar-escaped `|...|` symbols with 100% One-Reader fidelity. */
// local
/** @param {string} s @param {bigint} start @param {bigint} end @returns {unknown} */
function xarParseOneSym(s, start, end) {
  const r = tryParseLisp(al_sub(s, start, end));
  if (al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))) {
    const fs = al_vec_get_or(r, 1n, null);
    if ((pairp(fs) && (tail(fs) === null) && symbolp(head(fs)))) {
      return head(fs);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scan direct child forms inside a top-level `(module ...)` body, parsing only `(import ...)` forms and skipping all other forms. */
// local
/** @param {string} txt @param {bigint} i @param {bigint} n @param {unknown} curMod @param {XarStrSet} seenImps @param {XarStrList} impsRev */
function xarFastScanModChildren(txt, i, n, curMod, seenImps, impsRev) {
  const p = xarRawSkipWs(txt, i, n);
  if ((p >= n)) {
    return [sym("fallback"), n, seenImps, impsRev];
  } else {
    const c = al_at(txt, p);
    if ((c === 41n)) {
      return [sym("ok"), al_wrap((p + 1n)), seenImps, impsRev];
    } else if ((c === 40n)) {
      const hp = xarRawSkipWs(txt, al_wrap((p + 1n)), n);
      if ((hp >= n)) {
        return [sym("fallback"), n, seenImps, impsRev];
      } else {
        const hc = al_at(txt, hp);
        if ((hc === 41n)) {
          return xarFastScanModChildren(txt, al_wrap((hp + 1n)), n, curMod, seenImps, impsRev);
        } else if ((hc === 124n)) {
          const hend = xarRawSkipLit(txt, al_wrap((hp + 1n)), n, 124n);
          if ((hend < 0n)) {
            return [sym("fallback"), n, seenImps, impsRev];
          } else {
            const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
            if ((end < 0n)) {
              return [sym("fallback"), n, seenImps, impsRev];
            } else if (al_eq(xarParseOneSym(txt, hp, hend), sym("import"))) {
              const [st, a, b] = xarCheckRawImport(txt, p, end, curMod, seenImps, impsRev);
              if (al_eq(st, sym("ok"))) {
                return xarFastScanModChildren(txt, end, n, curMod, a, b);
              } else {
                return [st, a, b, null];
              }
            } else {
              return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev);
            }
          }
        } else if (((hc === 40n) ||
          (hc === 34n) ||
          (hc === 39n) ||
          (hc === 96n) ||
          (hc === 44n) ||
          ((hc === 35n) && (al_wrap((hp + 1n)) < n) && (al_at(txt, al_wrap((hp + 1n))) === 40n)))) {
          const end = xarRawSkipBalanced(txt, hp, n, 1n, null);
          if ((end < 0n)) {
            return [sym("fallback"), n, seenImps, impsRev];
          } else {
            return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev);
          }
        } else {
          const hend = bytesScanAtom(txt, hp);
          const isImp = ((al_wrap((hend - hp)) === 6n) ? xarImportAtP(txt, hp, n) : null);
          const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
          if ((end < 0n)) {
            return [sym("fallback"), n, seenImps, impsRev];
          } else if (al_truthy(isImp)) {
            const [st, a, b] = xarCheckRawImport(txt, p, end, curMod, seenImps, impsRev);
            if (al_eq(st, sym("ok"))) {
              return xarFastScanModChildren(txt, end, n, curMod, a, b);
            } else {
              return [st, a, b, null];
            }
          } else {
            return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev);
          }
        }
      }
    } else {
      const end = xarRawSkipDatum(txt, p, n);
      if ((end < 0n)) {
        return [sym("fallback"), n, seenImps, impsRev];
      } else if (((al_wrap((end - p)) === 1n) && (c === 46n))) {
        return [sym("fallback"), n, seenImps, impsRev];
      } else {
        return xarFastScanModChildren(txt, end, n, curMod, seenImps, impsRev);
      }
    }
  }
}

/** Scan top-level forms in raw source bytes without building a full AST, parsing only `(import ...)` and `(module <name> ...)` headers. */
// local
/** @param {string} txt @param {bigint} i @param {bigint} n @param {XarStrSet} inlines @param {XarStrSet} seenImps @param {XarStrList} impsRev */
function xarFastScanTop(txt, i, n, inlines, seenImps, impsRev) {
  const p = xarRawSkipWs(txt, i, n);
  if ((p >= n)) {
    return [sym("ok"), inlines, reverse(impsRev)];
  } else {
    const c = al_at(txt, p);
    if ((c === 41n)) {
      return [sym("fallback"), null, null];
    } else if ((c === 40n)) {
      const hp = xarRawSkipWs(txt, al_wrap((p + 1n)), n);
      if ((hp >= n)) {
        return [sym("fallback"), null, null];
      } else {
        const hc = al_at(txt, hp);
        if ((hc === 41n)) {
          return xarFastScanTop(txt, al_wrap((hp + 1n)), n, inlines, seenImps, impsRev);
        } else if ((hc === 124n)) {
          const hend = xarRawSkipLit(txt, al_wrap((hp + 1n)), n, 124n);
          if ((hend < 0n)) {
            return [sym("fallback"), null, null];
          } else {
            const hsym = xarParseOneSym(txt, hp, hend);
            if (al_eq(hsym, sym("import"))) {
              const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
              if ((end < 0n)) {
                return [sym("fallback"), null, null];
              } else {
                const [st, a, b] = xarCheckRawImport(txt, p, end, null, seenImps, impsRev);
                if (al_eq(st, sym("ok"))) {
                  return xarFastScanTop(txt, end, n, inlines, a, b);
                } else {
                  return [st, a, null];
                }
              }
            } else if (al_eq(hsym, sym("module"))) {
              const np = xarRawSkipWs(txt, hend, n);
              if ((np >= n)) {
                return [sym("fallback"), null, null];
              } else if ((al_at(txt, np) === 41n)) {
                return xarFastScanTop(txt, al_wrap((np + 1n)), n, inlines, seenImps, impsRev);
              } else {
                const nend = xarRawSkipDatum(txt, np, n);
                const nc = al_at(txt, np);
                if (((nend < 0n) || ((al_wrap((nend - np)) === 1n) && (nc === 46n)))) {
                  return [sym("fallback"), null, null];
                } else {
                  const msym = (
                    ((nc === 40n) || (nc === 34n) || (nc === 39n) || (nc === 96n) || (nc === 44n))
                      ? null
                      : xarParseOneSym(txt, np, nend)
                  );
                  const mname = ((msym === null) ? null : al_str(msym));
                  const in2 = ((mname === null) ? inlines : mapPut(inlines, mname, true));
                  const [st, mend, s2, ir2] = xarFastScanModChildren(txt, nend, n, mname, seenImps, impsRev);
                  if (al_eq(st, sym("ok"))) {
                    return xarFastScanTop(txt, mend, n, in2, s2, ir2);
                  } else {
                    return [st, mend, null];
                  }
                }
              }
            } else {
              const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
              if ((end < 0n)) {
                return [sym("fallback"), null, null];
              } else {
                return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev);
              }
            }
          }
        } else if (((hc === 40n) ||
          (hc === 34n) ||
          (hc === 39n) ||
          (hc === 96n) ||
          (hc === 44n) ||
          ((hc === 35n) && (al_wrap((hp + 1n)) < n) && (al_at(txt, al_wrap((hp + 1n))) === 40n)))) {
          const end = xarRawSkipBalanced(txt, hp, n, 1n, null);
          if ((end < 0n)) {
            return [sym("fallback"), null, null];
          } else {
            return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev);
          }
        } else {
          const hend = bytesScanAtom(txt, hp);
          const hlen = al_wrap((hend - hp));
          if (((hlen === 6n) && al_truthy(xarImportAtP(txt, hp, n)))) {
            const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
            if ((end < 0n)) {
              return [sym("fallback"), null, null];
            } else {
              const [st, a, b] = xarCheckRawImport(txt, p, end, null, seenImps, impsRev);
              if (al_eq(st, sym("ok"))) {
                return xarFastScanTop(txt, end, n, inlines, a, b);
              } else {
                return [st, a, null];
              }
            }
          } else if (((hlen === 6n) && al_truthy(xarModuleAtP(txt, hp, n)))) {
            const np = xarRawSkipWs(txt, hend, n);
            if ((np >= n)) {
              return [sym("fallback"), null, null];
            } else if ((al_at(txt, np) === 41n)) {
              return xarFastScanTop(txt, al_wrap((np + 1n)), n, inlines, seenImps, impsRev);
            } else {
              const nend = xarRawSkipDatum(txt, np, n);
              const nc = al_at(txt, np);
              if (((nend < 0n) || ((al_wrap((nend - np)) === 1n) && (nc === 46n)))) {
                return [sym("fallback"), null, null];
              } else {
                const msym = (
                  ((nc === 40n) || (nc === 34n) || (nc === 39n) || (nc === 96n) || (nc === 44n))
                    ? null
                    : xarParseOneSym(txt, np, nend)
                );
                const mname = ((msym === null) ? null : al_str(msym));
                const in2 = ((mname === null) ? inlines : mapPut(inlines, mname, true));
                const [st, mend, s2, ir2] = xarFastScanModChildren(txt, nend, n, mname, seenImps, impsRev);
                if (al_eq(st, sym("ok"))) {
                  return xarFastScanTop(txt, mend, n, in2, s2, ir2);
                } else {
                  return [st, mend, null];
                }
              }
            }
          } else {
            const end = xarRawSkipBalanced(txt, hend, n, 1n, null);
            if ((end < 0n)) {
              return [sym("fallback"), null, null];
            } else {
              return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev);
            }
          }
        }
      }
    } else {
      const end = xarRawSkipDatum(txt, p, n);
      if (((end < 0n) || ((al_wrap((end - p)) === 1n) && (c === 46n)))) {
        return [sym("fallback"), null, null];
      } else {
        return xarFastScanTop(txt, end, n, inlines, seenImps, impsRev);
      }
    }
  }
}

/** Scan an Alien source file purely to extract its inline module names and import list, falling back to full `xar-parse-lisp` on syntax errors. */
/** @param {string} path @param {string} txt @returns {XarResult} */
function xarScanFileImports(path, txt) {
  const n = al_len(txt);
  const start = xarRawSkipShebang(txt, n);
  const [st, a, b] = xarFastScanTop(txt, start, n, new Map(), new Map(), null);
  if (al_eq(st, sym("ok"))) {
    return cons(true, [a, b]);
  } else if (al_eq(st, sym("err"))) {
    return cons(null, a);
  } else {
    return xarLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xarParseLisp(txt))(), xarScanAstModsImports(forms));
  }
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
        return cons(
          null,
          ("Module error: circular import detected: " + xarFormatCycleLoop(active, mname, [mname]))
        );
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
  return xarLetOk(src(xarTryReadFile(scriptPath))(), (
    (!al_truthy(xarMayHaveImportP(src)))
      ? cons(true, [src, null])
      : xarLetOk((info(xarScanFileImports(scriptPath, src)))(), (() => {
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
      })())
  ));
}

/** Classify a top-level definition head as 'pub (def/defun), 'priv (def-/defun-local), or nil for any other head. */
// local
/** @param {unknown} hd @returns {unknown} */
function xarDefKind(hd) {
  if ((al_eq(hd, sym("def")) || al_eq(hd, sym("defun")))) {
    return sym("pub");
  } else if ((al_eq(hd, sym("def-")) || al_eq(hd, sym("defun-local")))) {
    return sym("priv");
  } else {
    return null;
  }
}

/** Return the name a `(def name ...)` or generic `(def (name tvar ...) ...)` form defines, or nil when it has none. */
// local
/** @param {unknown} f @returns {unknown} */
function xarDefName(f) {
  if ((!pairp(tail(f)))) {
    return null;
  } else {
    const h = head(tail(f));
    if (symbolp(h)) {
      return al_str(h);
    } else if ((pairp(h) && symbolp(head(h)))) {
      return al_str(head(h));
    } else {
      return null;
    }
  }
}

/** Recognize declaration heads (functions, macros, types, exports, FFI) that never run code at program init. */
// local
/** @param {unknown} hd @returns {boolean} */
function xarInertHeadP(hd) {
  return (
    al_bool((!(xarDefKind(hd) === null))) ||
    (
      al_eq(hd, sym("defmacro")) ||
      (
        al_eq(hd, sym("struct")) ||
        (
          al_eq(hd, sym("data")) ||
          (
            al_eq(hd, sym("type")) ||
            (al_eq(hd, sym("export")) || (al_eq(hd, sym("export-c")) || al_eq(hd, sym("extern-c"))))
          )
        )
      )
    )
  );
}

/** True when every form of a list is a declaration or an `(import ...)`, so evaluating it at init runs no code. */
// local
/** @param {unknown} forms @returns {boolean} */
function xarInertFormsP(forms) {
  if ((!pairp(forms))) {
    return al_bool((forms === null));
  } else {
    const f = head(forms);
    return (
      pairp(f)
        ? (
          al_truthy(al_or(xarInertHeadP(head(f)), () => al_eq(head(f), sym("import"))))
            ? xarInertFormsP(tail(forms))
            : null
        )
        : null
    );
  }
}

/** Collect the compiler's export names from an `(export ...)` element list (it applies `str` to every element). */
// local
/** @param {unknown} xs @param {XarStrList} acc @returns {XarStrList} */
function xarExportNamesLoop(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else {
    const x = head(xs);
    return xarExportNamesLoop(tail(xs), cons(((symbolp(x) || stringp(x)) ? al_str(x) : ""), acc));
  }
}

/** True when a `(module name ...)` body directly defines xa-cli-main, which stays module-scoped and is never exported. */
// local
/** @param {unknown} forms @returns {boolean} */
function xarModDefinesCliP(forms) {
  if ((!pairp(forms))) {
    return null;
  } else {
    const f = head(forms);
    return (
      (pairp(f) && (!(xarDefKind(head(f)) === null)) && al_equal(xarDefName(f), "xa-cli-main"))
        ? true
        : xarModDefinesCliP(tail(forms))
    );
  }
}

/**
 * Fold entry-script top-level forms into #(cli-kind cli-in-mod main-def export-names active-p), where active-p
 * marks a form (expression, macro call, defvar, code-running module) that runs or may generate code at init.
 */
// local
/** @param {unknown} forms @param {unknown} cliKind @param {boolean} cliInMod @param {boolean} mainDef @param {XarStrList} exps @param {boolean} active @returns {XarVecRes} */
function xarEntryScanLoop(forms, cliKind, cliInMod, mainDef, exps, active) {
  if ((!pairp(forms))) {
    return [cliKind, cliInMod, mainDef, exps, active];
  } else {
    const f = head(forms);
    const rest = tail(forms);
    const hd = (pairp(f) ? head(f) : null);
    const kind = xarDefKind(hd);
    const nm = ((kind === null) ? null : xarDefName(f));
    if ((!pairp(f))) {
      return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, true);
    } else if (((!(kind === null)) && al_equal(nm, "xa-cli-main"))) {
      return xarEntryScanLoop(rest, (al_eq(cliKind, sym("pub")) ? sym("pub") : kind), cliInMod, mainDef, exps, active);
    } else if (((!(kind === null)) && al_equal(nm, "main"))) {
      return xarEntryScanLoop(rest, cliKind, cliInMod, true, exps, active);
    } else if (al_eq(hd, sym("export"))) {
      return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, xarExportNamesLoop(tail(f), exps), active);
    } else if (al_eq(hd, sym("export-c"))) {
      const afn = (
        (pairp(tail(f)) && pairp(tail(tail(f))) && symbolp(head(tail(tail(f)))))
          ? al_str(head(tail(tail(f))))
          : ""
      );
      return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, cons(afn, exps), active);
    } else if ((al_truthy(xarInertHeadP(hd)) || al_eq(hd, sym("import")))) {
      return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, active);
    } else if (al_eq(hd, sym("module"))) {
      const body = (pairp(tail(f)) ? tail(tail(f)) : null);
      return xarEntryScanLoop(rest, cliKind, (al_truthy(cliInMod) ? cliInMod : xarModDefinesCliP(body)), mainDef, exps, (al_truthy(active) ? active : al_bool((!al_truthy(xarInertFormsP(body))))));
    } else {
      return xarEntryScanLoop(rest, cliKind, cliInMod, mainDef, exps, true);
    }
  }
}

/** True when every transitively imported module source parses to declarations only (no init-time code). */
// local
/** @param {readonly XarVecRes[]} mods @returns {boolean} */
function xarModsInertP(mods) {
  if ((mods === null)) {
    return true;
  } else {
    const r = tryParseLisp(al_vec_get_or(head(mods), 2n, ""));
    return (
      al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))
        ? (al_truthy(xarModsFormsInertP(al_vec_get_or(r, 1n, null))) ? xarModsInertP(tail(mods)) : null)
        : null
    );
  }
}

/** True when a module file's top-level forms are declarations, imports, or `(module name ...)` forms of declarations. */
// local
/** @param {unknown} forms @returns {boolean} */
function xarModsFormsInertP(forms) {
  if ((!pairp(forms))) {
    return al_bool((forms === null));
  } else {
    const f = head(forms);
    return (
      pairp(f)
        ? (
          al_truthy(al_or(
            xarInertHeadP(head(f)),
            () => (
              al_eq(head(f), sym("import"))
                ? true
                : (al_eq(head(f), sym("module")) ? (pairp(tail(f)) ? xarInertFormsP(tail(tail(f))) : null) : null)
            )
          ))
            ? xarModsFormsInertP(tail(forms))
            : null
        )
        : null
    );
  }
}

/**
 * Diagnose an entry script whose compiled binary would never call an exported `(def xa-cli-main () ...)`: the
 * runtime then runs only top-level init code and exits 0, so a `main`/private/unexported entry silently does nothing.
 * Returns nil when xa-cli-main is exported, the source does not parse (the compiler reports it), or init code may run
 * (mods-known nil means the imported modules were not resolved, so they may hold init code).
 */
/** @param {string} label @param {string} src @param {readonly XarVecRes[]} mods @param {boolean} modsKnown @returns {unknown} */
function xarEntryDiagnostic(label, src, mods, modsKnown) {
  const r = tryParseLisp(src);
  if ((!(al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok"))))) {
    return null;
  } else {
    const sc = xarEntryScanLoop(al_vec_get_or(r, 1n, null), null, null, null, null, null);
    const cliKind = al_vec_get_or(sc, 0n, null);
    const exps = al_vec_get_or(sc, 3n, null);
    const active = al_vec_get_or(sc, 4n, null);
    const listed = xarStrListContainsP(exps, "xa-cli-main");
    const pfx = (label + ": ");
    const hint = " (alien-run calls (def xa-cli-main () ...), whose integer result is the exit code)";
    if ((al_eq(cliKind, sym("pub")) && ((exps === null) || al_truthy(listed)))) {
      return null;
    } else if (al_eq(cliKind, sym("pub"))) {
      return (pfx + "a top-level (export ...) or (export-c ...) form omits xa-cli-main, so it is not exported and" + " the script would exit 0 without running it; add xa-cli-main to the export list");
    } else if (al_eq(cliKind, sym("priv"))) {
      return (pfx + "xa-cli-main is defined with def- or defun-local, so it is not exported and the script would" + " exit 0 without running it; define it with def");
    } else if (al_truthy(al_vec_get_or(sc, 1n, null))) {
      return (pfx + "xa-cli-main is defined inside a (module ...) form, where it is module-scoped and never run;" + " define it at top level");
    } else if ((al_truthy(al_vec_get_or(sc, 2n, null)) && (!al_truthy(active)))) {
      return (pfx + "defines main but no xa-cli-main entrypoint, so the script would exit 0 without running main;" + " rename main to xa-cli-main" + hint + ", or run: alien --file " + label + " --run main");
    } else if (((!al_truthy(active)) && al_truthy(modsKnown) && al_truthy(xarModsInertP(mods)))) {
      return (pfx + "defines no xa-cli-main entrypoint and no top-level expressions, so the script would exit 0" + " without running anything; define (def xa-cli-main () ...)" + hint);
    } else {
      return null;
    }
  }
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
    const entry = bytesConcat(["mod:", al_str(al_len(mname)), ":", mname, ":", al_str(al_len(mtxt)), ":", mtxt, "\n"]);
    return xarKeyAppendMods(tail(mods), cons(entry, acc));
  }
}

/** Push length-framed module name and source byte pieces onto a reversed preimage list for a single `bytes-concat`. */
// local
/** @param {readonly XarVecRes[]} mods @param {XarStrList} acc @returns {XarStrList} */
function xarKeyPushModsRev(mods, acc) {
  if ((mods === null)) {
    return acc;
  } else {
    const m = head(mods);
    const mname = al_vec_get_or(m, 0n, "");
    const mtxt = al_vec_get_or(m, 2n, "");
    return xarKeyPushModsRev(tail(mods), cons(
      "\n",
      cons(
        mtxt,
        cons(
          ":",
          cons(
            al_str(al_len(mtxt)),
            cons(":", cons(mname, cons(":", cons(al_str(al_len(mname)), cons("mod:", acc)))))
          )
        )
      )
    ));
  }
}

/** Pre-encode the shared `"script:<len>:<src>\n" + mods` SHA-256 preimage suffix in one flat `bytes-concat`. */
// local
/** @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarBuildKeyBodyBlob(src, mods) {
  const acc0 = ["\n", src, ":", al_str(al_len(src)), "script:"];
  return bytesConcat(reverse(xarKeyPushModsRev(mods, acc0)));
}

/** Compute an untrusted zero-fork speculative hint key reusing a pre-built script+mods payload blob. */
// local
/** @param {XarOpts} opts @param {string} rp1 @param {unknown} st1 @param {string} rp2 @param {unknown} st2 @param {string} bodyBlob @returns {string} */
function xarComputeHintKeyBlob(opts, rp1, st1, rp2, st2, bodyBlob) {
  const fastFp = (rp1 + ":" + al_str(nth(0n, st1)) + ":" + al_str(nth(1n, st1)) + ":" + al_str(nth(2n, st1)) + "\n" + rp2 + ":" + al_str(nth(0n, st2)) + ":" + al_str(nth(1n, st2)) + ":" + al_str(nth(2n, st2)));
  const tier = (al_truthy(al_map_get_or(opts, "o2", null)) ? "O2" : "O1");
  const tc = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? "no-tc" : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? "strict" : "tc"));
  const caps = al_map_get_or(opts, "caps", null);
  const capsK = ((caps === null) ? "-" : ("=" + caps));
  const ccK = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? "1" : "0");
  const fastK = (al_truthy(al_map_get_or(opts, "fast", null)) ? "1" : "0");
  const shakeK = (al_truthy(al_map_get_or(opts, "shake", null)) ? "1" : "0");
  const parts = [
    "alien-run-hint-v1\n",
    "tier:",
    al_str(al_len(tier)),
    ":",
    tier,
    "\n",
    "tc:",
    al_str(al_len(tc)),
    ":",
    tc,
    "\n",
    "caps:",
    al_str(al_len(capsK)),
    ":",
    capsK,
    "\n",
    "contracts:",
    al_str(al_len(ccK)),
    ":",
    ccK,
    "\n",
    "fast:",
    al_str(al_len(fastK)),
    ":",
    fastK,
    "\n",
    "shake:",
    al_str(al_len(shakeK)),
    ":",
    shakeK,
    "\n",
    "tools:",
    al_str(al_len(fastFp)),
    ":",
    fastFp,
    "\n",
    bodyBlob
  ];
  return xarSha256Hex(bytesConcat(parts));
}

/** Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits. */
/** @param {XarOpts} opts @param {string} rp1 @param {unknown} st1 @param {string} rp2 @param {unknown} st2 @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods) {
  return xarComputeHintKeyBlob(opts, rp1, st1, rp2, st2, xarBuildKeyBodyBlob(src, mods));
}

/**
 * Compute the alien-run-v3 SHA-256 hex cache key reusing a pre-built script+mods payload blob (v3 retires v2
 * entries, which predate the entrypoint check and could cache a silently no-op entrypoint-less binary).
 */
// local
/** @param {XarOpts} opts @param {string} toolFp @param {string} bodyBlob @returns {string} */
function xarComputeCacheKeyBlob(opts, toolFp, bodyBlob) {
  const tier = (al_truthy(al_map_get_or(opts, "o2", null)) ? "O2" : "O1");
  const tc = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? "no-tc" : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? "strict" : "tc"));
  const caps = al_map_get_or(opts, "caps", null);
  const capsK = ((caps === null) ? "-" : ("=" + caps));
  const ccK = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? "1" : "0");
  const fastK = (al_truthy(al_map_get_or(opts, "fast", null)) ? "1" : "0");
  const shakeK = (al_truthy(al_map_get_or(opts, "shake", null)) ? "1" : "0");
  const parts = [
    "alien-run-v3\n",
    "tier:",
    al_str(al_len(tier)),
    ":",
    tier,
    "\n",
    "tc:",
    al_str(al_len(tc)),
    ":",
    tc,
    "\n",
    "caps:",
    al_str(al_len(capsK)),
    ":",
    capsK,
    "\n",
    "contracts:",
    al_str(al_len(ccK)),
    ":",
    ccK,
    "\n",
    "fast:",
    al_str(al_len(fastK)),
    ":",
    fastK,
    "\n",
    "shake:",
    al_str(al_len(shakeK)),
    ":",
    shakeK,
    "\n",
    "tools:",
    al_str(al_len(toolFp)),
    ":",
    toolFp,
    "\n",
    bodyBlob
  ];
  return xarSha256Hex(bytesConcat(parts));
}

/** Compute the alien-run-v3 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules. */
/** @param {XarOpts} opts @param {string} toolFp @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarComputeCacheKey(opts, toolFp, src, mods) {
  return xarComputeCacheKeyBlob(opts, toolFp, xarBuildKeyBodyBlob(src, mods));
}

/** Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer. */
/** @param {string} dir @caps !exec @returns {XarResult} */
function xarEnsureCacheDirSlow(dir) {
  const shCmd = ("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; " + "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; " + xarShPortableFns() + "chk_pfx() { " + "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; " + "done; return 0; }; " + "chk_pfx \"$d\" || exit 2; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "need_purge=0; me=$(id -u) || exit 1; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "need_purge=1; " + "fi; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "sent=\"$d/.alien-run-v2-owner\"; " + "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; " + "if [ \"$need_purge\" = 1 ]; then " + "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; " + "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; " + "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; " + "done; set -f; " + "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; " + "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; " + "fi; " + "readlink -f -- \"$d\"");
  const ex = sysExec(xarSafeShArgv(shCmd, ["_", dir]), "");
  const rc = nth(0n, ex);
  const out = xarStripOneNl(nth(1n, ex));
  if (((rc === 0n) && al_truthy(xarAbsPathP(out)))) {
    return cons(true, out);
  } else if ((rc === 2n)) {
    return cons(
      null,
      ("Security error: refusing symlinked cache directory: " + ((al_len(out) > 0n) ? out : dir))
    );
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

/** Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount. */
/** @param {string} canonDir @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {boolean} */
function xarCacheSentinelOkP(canonDir, procSt, mnts) {
  if ((!(al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, canonDir))))) {
    return null;
  } else {
    const uidStr = al_vec_get_or(procSt, 1n, "");
    const sent = xarPathJoin(canonDir, ".alien-run-v2-owner");
    const st1 = sysLstat(sent);
    if ((!(al_truthy(xarRegStatP(st1)) && ((nth(2n, st1) & 4095n) === 384n)))) {
      return null;
    } else {
      const bs = xarStatBatch(null, [canonDir, sent]);
      if (((head(bs) === null) ||
        (!(al_truthy(xarStatRecDir0700P(nth(0n, tail(bs)), uidStr)))) ||
        (!(al_truthy(xarStatRecRegP(nth(1n, tail(bs)), uidStr, 384n)))))) {
        return null;
      } else {
        const sr = xarTryMmapFile(sent);
        if ((head(sr) === null)) {
          return null;
        } else {
          const st2 = sysLstat(sent);
          return (al_equal(st1, st2) && al_equal(xarTrim(tail(sr)), uidStr));
        }
      }
    }
  }
}

/** Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel. */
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
      if ((al_truthy(xarDirStatP(st)) &&
        ((nth(2n, st) & 4095n) === 448n) &&
        al_truthy(al_vec_get_or(procSt, 2n, null)))) {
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
    const ex = sysExec(
      xarSafeShArgv("IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"", null),
      ""
    );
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
  const shCmd = ("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; " + xarShPortableFns() + "me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
  const ex = sysExec(xarSafeShArgv(shCmd, ["_", cacheDir, entry, sidecar]), "");
  return al_bool((nth(0n, ex) === 0n));
}

/** Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity. */
/** @param {string} cacheDir @param {string} key @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {unknown} */
function xarCacheCheck(cacheDir, key, procSt, mnts) {
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const stDir = sysLstat(cacheDir);
  const stBin = sysLstat(entry);
  const stSha = sysLstat(sidecar);
  if ((!(al_truthy(xarDirStatP(stDir)) &&
    ((nth(2n, stDir) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stBin)) &&
    ((nth(2n, stBin) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stSha)) &&
    ((nth(2n, stSha) & 4095n) === 384n)))) {
    return null;
  } else {
    const ownOk = (
      (al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, cacheDir)))
        ? (() => {
          const uidStr = al_vec_get_or(procSt, 1n, "");
          const bs = xarStatBatch(null, [cacheDir, entry, sidecar]);
          return (
            al_truthy(head(bs))
              ? (
                al_truthy(xarStatRecDir0700P(nth(0n, tail(bs)), uidStr))
                  ? (
                    al_truthy(xarStatRecRegP(nth(1n, tail(bs)), uidStr, 448n))
                      ? xarStatRecRegP(nth(2n, tail(bs)), uidStr, 384n)
                      : null
                  )
                  : null
              )
              : null
          );
        })()
        : xarCacheCheckOwnersSlow(cacheDir, entry, sidecar)
    );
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
  const p3 = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? append(p2, ["--no-typecheck"]) : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? append(p2, ["--strict-types"]) : p2));
  const caps = al_map_get_or(opts, "caps", null);
  const p4 = ((!(caps === null)) ? append(p3, ["--caps", caps]) : p3);
  const p5 = (
    al_truthy(al_map_get_or(opts, "check-contracts", null))
      ? append(p4, ["--check-contracts"])
      : p4
  );
  const p6 = (al_truthy(al_map_get_or(opts, "fast", null)) ? append(p5, ["--fast"]) : p5);
  const p7 = (al_truthy(al_map_get_or(opts, "shake", null)) ? append(p6, ["--shake"]) : p6);
  const safeScript = (
    (al_truthy(xarStartsWithDashP(scriptPath)) &&
      (xarLastSlash(scriptPath, al_wrap((al_len(scriptPath) - 1n))) < 0n))
      ? ("./" + scriptPath)
      : scriptPath
  );
  return append(p7, ["--file", safeScript, "--bin", outBin]);
}

/** Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err). */
/** @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} outBin @caps !exec @returns {XarVecRes} */
function xarCompileToBin(cli, compiler, libDir, opts, scriptPath, outBin) {
  const cmd = xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin);
  const argv = xarShellArgv(append(["exec \"$@\"", "_"], cmd));
  const ex = sysExec(argv, "");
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
  } else if ((!(nth(0n, sysExec(["chmod", "--", octStr, path], "")) === 0n))) {
    return null;
  } else {
    const st2 = sysLstat(path);
    return (al_truthy(xarRegStatP(st2)) ? al_bool(((nth(2n, st2) & 4095n) === wantMode)) : null);
  }
}

/** Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir. */
/** @param {string} stageDir @param {string} cacheDir @param {unknown} hintKey @param {string} fullKey @caps (!fs !exec !try) @returns {unknown} */
function xarPublishHintInStage(stageDir, cacheDir, hintKey, fullKey) {
  if (((hintKey === null) || (al_len(hintKey) === 0n))) {
    return null;
  } else {
    const stagedHint = xarPathJoin(stageDir, "script.hint");
    const hintPath = xarPathJoin(cacheDir, (".hint-" + hintKey));
    const wh = xaTry(
      (() => {
        return bytesWriteFile((fullKey + "\n"), stagedHint, 384n);
      })
    );
    if ((al_eq(al_vec_get_or(wh, 0n, sym("err")), sym("ok")) &&
      al_truthy(xarEnsureFileMode(stagedHint, 384n, "00600")))) {
      const _r = xaTry(
        (() => {
          return sysRename(stagedHint, hintPath);
        })
      );
      return null;
    } else {
      return null;
    }
  }
}

/** Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking. */
/** @param {string} cacheDir @param {unknown} hintKey @param {string} fullKey @caps (!io !fs !try) @returns {unknown} */
function xarRefreshHintBestEffort(cacheDir, hintKey, fullKey) {
  if (((hintKey === null) || (al_len(hintKey) === 0n))) {
    return null;
  } else {
    const hintPath = xarPathJoin(cacheDir, (".hint-" + hintKey));
    const tmpPath = xarPathJoin(cacheDir, (".tmp.hint-" + al_str(sysTimeNs())));
    const wh = xaTry(
      (() => {
        return bytesWriteFile((fullKey + "\n"), tmpPath, 384n);
      })
    );
    if (al_eq(al_vec_get_or(wh, 0n, sym("err")), sym("ok"))) {
      const st = sysLstat(tmpPath);
      if ((al_truthy(xarRegStatP(st)) && ((nth(2n, st) & 4095n) === 384n))) {
        const rn = xaTry(
          (() => {
            return sysRename(tmpPath, hintPath);
          })
        );
        if ((al_eq(al_vec_get_or(rn, 0n, sym("err")), sym("ok")) && al_truthy(al_vec_get_or(rn, 1n, null)))) {
          return null;
        } else {
          const _u = xaTry(
            (() => {
              return sysUnlink(tmpPath);
            })
          );
          return null;
        }
      } else {
        const _u = xaTry(
          (() => {
            return sysUnlink(tmpPath);
          })
        );
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * True when the script and every transitively imported module still hash to key after compilation, proving the
 * compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
 */
// local
/** @param {string} key @param {XarOpts} opts @param {string} toolFp @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !try) @returns {boolean} */
function xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir) {
  const dr = xarCollectScriptDeps(scriptPath, libDir);
  return (
    al_truthy(head(dr))
      ? al_equal(xarComputeCacheKey(opts, toolFp, al_vec_get_or(tail(dr), 0n, ""), al_vec_get_or(tail(dr), 1n, null)), key)
      : null
  );
}

/** True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps). */
// local
/** @param {string} name @returns {boolean} */
function xarStaleTempNameP(name) {
  return (
    (al_len(name) > 5n)
      ? (
        al_truthy(stringEqAt(name, 0n, ".tmp."))
          ? al_or(
            stringEqAt(name, 5n, "stage."),
            () => al_or(stringEqAt(name, 5n, "hint-"), () => stringEqAt(name, 5n, "owner."))
          )
          : null
      )
      : null
  );
}

/** Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long). */
// local
/** @param {string} cacheDir @param {XarStrList} names @param {bigint} nowSec @caps (!fs !exec !try) @returns {unknown} */
function xarSweepStaleLoop(cacheDir, names, nowSec) {
  if ((names === null)) {
    return null;
  } else {
    const nm = head(names);
    if ((!al_truthy(xarStaleTempNameP(nm)))) {
      return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
    } else {
      const p = xarPathJoin(cacheDir, nm);
      const st = xarTryLstat(p);
      if (((st === null) || (!((nth(1n, st) + 86400n) < nowSec)))) {
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      } else if (al_truthy(xarDirStatP(st))) {
        xarRmTempDir(p);
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      } else {
        const _u = xaTry(
          (() => {
            return sysUnlink(p);
          })
        );
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      }
    }
  }
}

/** Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir. */
// local
/** @param {string} cacheDir @param {string} stageDir @caps (!fs !exec !try) @returns {unknown} */
function xarSweepStaleTemps(cacheDir, stageDir) {
  const st = xarTryLstat(stageDir);
  const r = xaTry(
    (() => {
      return sysReaddir(cacheDir);
    })
  );
  if ((al_truthy(xarDirStatP(st)) && al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok")))) {
    return xarSweepStaleLoop(cacheDir, al_vec_get_or(r, 1n, null), nth(1n, st));
  } else {
    return null;
  }
}

/**
 * Compile script into a private staging directory inside cache-dir and atomically publish sidecar, binary, and optional
 * hint; returns #(changed) without publishing when a source changed while compiling, so the caller re-hashes and retries.
 */
/** @param {string} cacheDir @param {string} key @param {unknown} hintKey @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} toolFp @caps (!fs !exec !try) @returns {XarVecRes} */
function xarCacheCompileStore(cacheDir, key, hintKey, cli, compiler, libDir, opts, scriptPath, toolFp) {
  return xarLetOkWith(e([sym("sys-err"), e]), (stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(), (() => {
    const _sw = xarSweepStaleTemps(cacheDir, stageDir);
    const stagedBin = xarPathJoin(stageDir, "script");
    const stagedSha = xarPathJoin(stageDir, "script.sha256");
    const entry = xarPathJoin(cacheDir, ("script-" + key));
    const sidecar = (entry + ".sha256");
    const cres = xarCompileToBin(cli, compiler, libDir, opts, scriptPath, stagedBin);
    if ((!(al_eq(al_vec_get_or(cres, 0n, sym("err")), sym("ok"))))) {
      xarRmTempDir(stageDir);
      return cres;
    } else if ((!(al_truthy(xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir))))) {
      xarRmTempDir(stageDir);
      return [sym("changed"), null];
    } else {
      return xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key);
    }
  })());
}

/** Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames. */
// local
/** @param {string} stageDir @param {string} stagedBin @param {string} stagedSha @param {string} entry @param {string} sidecar @param {string} cacheDir @param {unknown} hintKey @param {string} key @caps (!fs !exec !try) @returns {XarVecRes} */
function xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key) {
  if ((!al_truthy(xarRegularFileP(stagedBin)))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "compiler succeeded but produced no binary"];
  } else if ((!(al_truthy(xarEnsureFileMode(stagedBin, 448n, "0700"))))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "failed to chmod 0700 staged script binary"];
  } else {
    const br = xarTryMmapFile(stagedBin);
    if ((head(br) === null)) {
      xarRmTempDir(stageDir);
      return [sym("sys-err"), tail(br)];
    } else {
      const bsha = xarSha256Hex(tail(br));
      const wr = xaTry(
        (() => {
          return bytesWriteFile((bsha + "\n"), stagedSha, 384n);
        })
      );
      if ((!(al_eq(al_vec_get_or(wr, 0n, sym("err")), sym("ok"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to write cache sha256 sidecar"];
      } else if ((!(al_truthy(xarEnsureFileMode(stagedSha, 384n, "0600"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedSha, sidecar))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedBin, entry))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cached script binary"];
      } else {
        xarPublishHintInStage(stageDir, cacheDir, hintKey, key);
        xarRmTempDir(stageDir);
        return [sym("ok"), entry];
      }
    }
  }
}

/** Shield an executable path containing '=' from env's NAME=VALUE argument parser. */
// local
/** @param {string} exe @param {XarStrList} args @caps (!fs-ro !try) @returns {XarStrList} */
function xarEqualsSafeArgv(exe, args) {
  const niceBin = ((al_truthy(xarRegularFileP("/usr/bin/nice")) && al_truthy(xarExecutableP("/usr/bin/nice"))) ? "/usr/bin/nice" : ((al_truthy(xarRegularFileP("/bin/nice")) && al_truthy(xarExecutableP("/bin/nice"))) ? "/bin/nice" : null));
  if (al_truthy(niceBin)) {
    return cons(niceBin, cons("-n", cons("0", cons("--", cons(exe, args)))));
  } else {
    return cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(exe, args)))));
  }
}

/** Resolve the source label and launch the compiled script without interpreting its path or modifying its options. */
/** @param {string} binPath @param {string} scriptPath @param {XarStrList} scriptArgs @caps (!fs-ro !try) @returns {XarStrList} */
function xarBuildExecArgv(binPath, scriptPath, scriptArgs) {
  const absScript = xarRealpath(scriptPath);
  const haveScript = (al_bool((!(absScript === null))) && al_bool((!al_truthy(xarHasBadCtrlP(absScript)))));
  const safeBin = (al_truthy(xarAbsPathP(binPath)) ? binPath : ("./" + binPath));
  const envBin = (al_truthy(xarRegularFileP("/usr/bin/env")) ? "/usr/bin/env" : (al_truthy(xarRegularFileP("/bin/env")) ? "/bin/env" : null));
  const envCmd = (
    (al_truthy(envBin) && (stringFind(safeBin, "=", 0n) >= 0n))
      ? xarEqualsSafeArgv(safeBin, scriptArgs)
      : cons(safeBin, scriptArgs)
  );
  if ((al_truthy(haveScript) && al_truthy(envBin))) {
    return cons(envBin, cons("--", cons(("ALIEN_SCRIPT_PATH=" + absScript), envCmd)));
  } else if (al_truthy(haveScript)) {
    return cons(
      "/bin/sh",
      cons(
        "-c",
        cons(
          "ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"",
          cons("_", cons(absScript, cons(safeBin, scriptArgs)))
        )
      )
    );
  } else if (al_truthy(envBin)) {
    return cons(envBin, cons("-u", cons("ALIEN_SCRIPT_PATH", cons("--", envCmd))));
  } else {
    return cons(
      "/bin/sh",
      cons("-c", cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", cons("_", cons(safeBin, scriptArgs))))
    );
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
/** @param {XarVecRes} cres @caps (!io !fs-ro !exec !try) @returns {bigint} */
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

/**
 * Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
 * fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
 */
// local
/** @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !try) @returns {unknown} */
function xarNoCacheEntryDiagnostic(scriptPath, libDir) {
  const dr = xarCollectScriptDeps(scriptPath, libDir);
  if (al_truthy(head(dr))) {
    return xarEntryDiagnostic(scriptPath, al_vec_get_or(tail(dr), 0n, ""), al_vec_get_or(tail(dr), 1n, null), true);
  } else {
    const sr = xarTryReadFile(scriptPath);
    if (al_truthy(head(sr))) {
      return xarEntryDiagnostic(scriptPath, tail(sr), null, null);
    } else {
      return null;
    }
  }
}

/** Execute a script in --no-cache mode inside a private temp directory that is always removed after execution. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunNoCache(opts, cli, compiler, libDir) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  const diag = xarNoCacheEntryDiagnostic(scriptPath, libDir);
  if ((!(diag === null))) {
    return xarErr(diag, 1n);
  } else {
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
}

/** Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing. */
/** @param {unknown} explicit @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecRes} procSt @caps !exec @returns {unknown} */
function xarPickFastCacheDir(explicit, repoRoot, procEnv, procSt) {
  if ((!(explicit === null))) {
    return explicit;
  } else {
    const envC = xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE");
    if (((!(envC === null)) && (al_len(envC) > 0n))) {
      return envC;
    } else if ((!(repoRoot === null))) {
      return xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts");
    } else if ((al_truthy(al_vec_get_or(procSt, 0n, null)) && (!(al_vec_get_or(procSt, 1n, null) === null)))) {
      const tdRaw = xarGetenv(procEnv, "TMPDIR");
      const td = (((!(tdRaw === null)) && (al_len(tdRaw) > 0n)) ? tdRaw : "/tmp");
      return (td + "/alien-script-cache-" + al_vec_get_or(procSt, 1n, ""));
    } else {
      return null;
    }
  }
}

/** Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths. */
/** @param {XarOpts} opts @param {string} compiler @param {string} cli @param {string} src @param {readonly XarVecRes[]} mods @caps (!fs-ro !try) @returns {unknown} */
function xarMakeHintKey(opts, compiler, cli, src, mods) {
  const rp1 = xarRealpath(compiler);
  const rp2 = xarRealpath(cli);
  if (((rp1 === null) || (rp2 === null))) {
    return null;
  } else {
    const st1 = sysLstat(rp1);
    const st2 = sysLstat(rp2);
    if ((al_truthy(xarRegStatP(st1)) && al_truthy(xarRegStatP(st2)))) {
      return xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods);
    } else {
      return null;
    }
  }
}

/** Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file. */
/** @param {string} canonDir @param {string} hkey @caps (!fs-ro !try) @returns {unknown} */
function xarReadValidHintKey(canonDir, hkey) {
  const hpath = xarPathJoin(canonDir, (".hint-" + hkey));
  const stH = sysLstat(hpath);
  if ((!(al_truthy(xarRegStatP(stH)) && ((nth(2n, stH) & 4095n) === 384n) && (nth(0n, stH) <= 128n)))) {
    return null;
  } else {
    const hr = xarTryMmapFile(hpath);
    if ((head(hr) === null)) {
      return null;
    } else {
      const candKey = xarTrim(tail(hr));
      if (al_truthy(xarHex64P(candKey))) {
        return candKey;
      } else {
        return null;
      }
    }
  }
}

/** Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate. */
/** @param {string} canonDir @param {unknown} stDir0 @param {string} sent @param {unknown} stSent @param {string} rpComp @param {unknown} stC1 @param {string} rpCli @param {unknown} stC2 @param {string} candKey @param {XarOpts} opts @param {string} bodyBlob @param {string} uidStr @caps (!fs-ro !exec !try) @returns {XarTagResult} */
function xarVerifyFastWarmEntry(canonDir, stDir0, sent, stSent, rpComp, stC1, rpCli, stC2, candKey, opts, bodyBlob, uidStr) {
  const entry = xarPathJoin(canonDir, ("script-" + candKey));
  const sidecar = (entry + ".sha256");
  const stBin = sysLstat(entry);
  const stSha = sysLstat(sidecar);
  if ((!(al_truthy(xarRegStatP(stBin)) &&
    ((nth(2n, stBin) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stSha)) &&
    ((nth(2n, stSha) & 4095n) === 384n)))) {
    return cons(sym("miss"), null);
  } else {
    const bs = xarStatBatch(null, [canonDir, sent, rpComp, rpCli, entry, sidecar]);
    if ((head(bs) === null)) {
      return cons(sym("miss"), null);
    } else {
      const recs = tail(bs);
      const rDir = nth(0n, recs);
      const rSent = nth(1n, recs);
      const rComp = nth(2n, recs);
      const rCli = nth(3n, recs);
      const rBin = nth(4n, recs);
      const rSha = nth(5n, recs);
      if ((!(al_truthy(xarStatRecDir0700P(rDir, uidStr)) &&
        al_truthy(xarStatRecRegP(rSent, uidStr, 384n)) &&
        al_truthy(xarStatRecAnyRegP(rComp)) &&
        al_truthy(xarStatRecAnyRegP(rCli)) &&
        al_truthy(xarStatRecRegP(rBin, uidStr, 448n)) &&
        al_truthy(xarStatRecRegP(rSha, uidStr, 384n))))) {
        return cons(sym("miss"), null);
      } else {
        const toolFp = (rpComp + ":" + al_at(rComp, 3n) + "\n" + rpCli + ":" + al_at(rCli, 3n));
        const realKey = xarComputeCacheKeyBlob(opts, toolFp, bodyBlob);
        if ((!(al_equal(realKey, candKey)))) {
          return cons(sym("miss"), null);
        } else {
          const sentR = xarTryMmapFile(sent);
          const sr = xarTryMmapFile(sidecar);
          const br = xarTryMmapFile(entry);
          if ((al_truthy(head(sentR)) &&
            al_equal(stSent, sysLstat(sent)) &&
            al_equal(xarTrim(tail(sentR)), uidStr) &&
            al_truthy(head(sr)) &&
            al_equal(stSha, sysLstat(sidecar)) &&
            al_truthy(xarHex64P(xarTrim(tail(sr)))) &&
            al_truthy(head(br)) &&
            al_equal(stBin, sysLstat(entry)) &&
            al_equal(stC1, sysLstat(rpComp)) &&
            al_equal(stC2, sysLstat(rpCli)) &&
            al_equal(stDir0, sysLstat(canonDir)) &&
            al_equal(xarTrim(tail(sr)), xarSha256Hex(tail(br))))) {
            return cons(sym("hit"), entry);
          } else {
            return cons(sym("miss"), null);
          }
        }
      }
    }
  }
}

/**
 * Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
 * Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
 */
/** @param {unknown} rawDir @param {XarOpts} opts @param {string} compiler @param {string} cli @param {string} src @param {readonly XarVecRes[]} mods @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarTagResult} */
function xarTryFastWarmHit(rawDir, opts, compiler, cli, src, mods, procEnv, procSt, mnts) {
  if (((rawDir === null) || (al_len(rawDir) === 0n) || al_truthy(xarHasBadCtrlP(rawDir)))) {
    return cons(sym("miss"), null);
  } else {
    const shit = xarPathSymlinkHit(rawDir, procEnv);
    if ((!(shit === null))) {
      return cons(sym("sec"), ("Security error: refusing symlinked cache directory: " + shit));
    } else if ((!(al_truthy(al_vec_get_or(procSt, 2n, null))))) {
      return cons(sym("miss"), null);
    } else {
      const uidStr = al_vec_get_or(procSt, 1n, "");
      const clean = xarStripTrailingSlashes(rawDir, al_len(rawDir));
      const stDir0 = sysLstat(clean);
      if ((!(al_truthy(xarDirStatP(stDir0)) && ((nth(2n, stDir0) & 4095n) === 448n)))) {
        return cons(sym("miss"), null);
      } else {
        const canonDir = xarRealpath(clean);
        if (((canonDir === null) || (!(al_truthy(xarPosixDacMountP(mnts, canonDir)))))) {
          return cons(sym("miss"), null);
        } else {
          const sent = xarPathJoin(canonDir, ".alien-run-v2-owner");
          const stSent = sysLstat(sent);
          const rpComp = xarRealpath(compiler);
          const rpCli = xarRealpath(cli);
          if (((!(al_truthy(xarRegStatP(stSent)) && ((nth(2n, stSent) & 4095n) === 384n))) ||
            (rpComp === null) ||
            (rpCli === null))) {
            return cons(sym("miss"), null);
          } else {
            const stC1 = sysLstat(rpComp);
            const stC2 = sysLstat(rpCli);
            if (((!al_truthy(xarRegStatP(stC1))) || (!al_truthy(xarRegStatP(stC2))))) {
              return cons(sym("miss"), null);
            } else {
              const bodyBlob = xarBuildKeyBodyBlob(src, mods);
              const hkey = xarComputeHintKeyBlob(opts, rpComp, stC1, rpCli, stC2, bodyBlob);
              const candKey = xarReadValidHintKey(canonDir, hkey);
              if ((candKey === null)) {
                return cons(sym("miss"), null);
              } else {
                return xarVerifyFastWarmEntry(canonDir, stDir0, sent, stSent, rpComp, stC1, rpCli, stC2, candKey, opts, bodyBlob, uidStr);
              }
            }
          }
        }
      }
    }
  }
}

/** Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts) {
  return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, 1n);
}

/** One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation. */
// local
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecRes} procSt @param {unknown} mnts @param {bigint} attempt @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, attempt) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  const buildOnly = al_map_get_or(opts, "build-only", null);
  return xarLetOkWith(e(xarErr(e, 1n)), (deps(xarCollectScriptDeps(scriptPath, libDir)))(), (() => {
    const src = al_vec_get_or(deps, 0n, "");
    const mods = al_vec_get_or(deps, 1n, null);
    const rawCdir = xarPickFastCacheDir(al_map_get_or(opts, "cache-dir", null), repoRoot, procEnv, procSt);
    const fast = xarTryFastWarmHit(rawCdir, opts, compiler, cli, src, mods, procEnv, procSt, mnts);
    if (al_eq(head(fast), sym("sec"))) {
      return xarErr(tail(fast), 1n);
    } else if (al_eq(head(fast), sym("hit"))) {
      const binPath = tail(fast);
      if (al_truthy(buildOnly)) {
        print(binPath);
        return 0n;
      } else {
        return xarRunCompiled(binPath, scriptPath, scriptArgs);
      }
    } else {
      return xarLetOkWith(e(xarErr(e, 1n)), (cacheDir(xarResolveCacheDir(al_map_get_or(opts, "cache-dir", null), repoRoot, procEnv, procSt, mnts)))(toolFp(xarStatFingerprint(compiler, cli))), (() => {
        const key = xarComputeCacheKey(opts, toolFp, src, mods);
        const hkey = xarMakeHintKey(opts, compiler, cli, src, mods);
        const hit = xarCacheCheck(cacheDir, key, procSt, mnts);
        if ((!(hit === null))) {
          const binPath = tail(hit);
          xarRefreshHintBestEffort(cacheDir, hkey, key);
          if (al_truthy(buildOnly)) {
            print(binPath);
            return 0n;
          } else {
            return xarRunCompiled(binPath, scriptPath, scriptArgs);
          }
        } else {
          const diag = xarEntryDiagnostic(scriptPath, src, mods, true);
          if ((!(diag === null))) {
            return xarErr(diag, 1n);
          } else {
            const sres = xarCacheCompileStore(cacheDir, key, hkey, cli, compiler, libDir, opts, scriptPath, toolFp);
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
            } else if ((al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("changed")) && (attempt < 3n))) {
              return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, al_wrap((attempt + 1n)));
            } else if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("changed"))) {
              return xarErr(("script or imported module sources kept changing during compilation (" + al_str(attempt) + " attempts); refusing to cache a binary that does not match them"), 1n);
            } else {
              return xarErr(al_vec_get_or(sres, 1n, "cache compile error"), 1n);
            }
          }
        }
      })());
    }
  })());
}

/** Check whether a single capability token is one of the 9 supported static capability names. */
function xarCapsNameOkP(s) {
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
            (al_equal(s, "exec") || (al_equal(s, "actors") || (al_equal(s, "jit") || al_equal(s, "try"))))
          )
        )
      )
    )
  );
}

/** Validate each comma-separated capability token inside a --caps specification. */
function xarCapsPartsValidLoop(s, n, start, i) {
  if ((i >= n)) {
    return xarCapsNameOkP(al_sub(s, start, n));
  } else if ((al_at(s, i) === 44n)) {
    return (
      al_truthy(xarCapsNameOkP(al_sub(s, start, i)))
        ? xarCapsPartsValidLoop(s, n, al_wrap((i + 1n)), al_wrap((i + 1n)))
        : null
    );
  } else {
    return xarCapsPartsValidLoop(s, n, start, al_wrap((i + 1n)));
  }
}

/** Accept none, all, *, empty string, or a comma-separated list of known capability names. */
function xarCapsValidP(s) {
  return (
    al_equal(s, "")
      ? true
      : (
        al_equal(s, "none")
          ? true
          : (
            al_equal(s, "all")
              ? true
              : (al_equal(s, "*") ? true : xarCapsPartsValidLoop(s, al_len(s), 0n, 0n))
          )
      )
  );
}

/** Print alien-run usage and option reference to stdout. */
/** @caps !io @returns {bigint} */
function xarPrintHelp() {
  print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
  print("Options:");
  print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)");
  print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)");
  print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)");
  print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
  print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)");
  print("  --check-contracts     Enable runtime requires/ensures contract checks");
  print("  --fast                Use warm compile daemon when running (falls back to cold)");
  print("  --shake               Enable dead-code elimination for smaller cached binaries");
  print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
  print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)");
  print("  --no-typecheck        Skip offline static type checking for faster script launch");
  print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any");
  print("  -O2, --O2, --o2       Compile script with -O2 optimization");
  print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap");
  print("  --self-test           Run the built-in self-test suite");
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
      return cons(
        null,
        ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)")
      );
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
    } else if (al_equal(a, "--strict-types")) {
      return xarParseArgsLoop(rest, mapPut(opts, "strict-types", true));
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

/** Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID. */
/** @param {boolean} ok @param {string} name @param {string} detail @param {readonly bigint[]} st @caps !io @returns {readonly bigint[]} */
function xarStRecord(ok, name, detail, st) {
  const passed = al_vec_get_or(st, 0n, 0n);
  const failed = al_vec_get_or(st, 1n, 0n);
  const label = (al_str(al_wrap((al_wrap((passed + failed)) + 1n))) + ". " + name);
  if (al_truthy(ok)) {
    print(("[PASS] " + label + ((al_len(detail) > 0n) ? (" (" + detail + ")") : "")));
    return [al_wrap((passed + 1n)), failed];
  } else {
    print(("[FAIL] " + label + ((al_len(detail) > 0n) ? (": " + detail) : "")));
    return [passed, al_wrap((failed + 1n))];
  }
}

/** Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched. */
/** @param {string} path @caps !exec @returns {string} */
function xarStInodeStamp(path) {
  const ex = sysExec(
    ["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path],
    ""
  );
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
  const shCmd = append(
    [
      "/bin/sh",
      "-c",
      "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
      "_",
      tmpdir
    ],
    cmd
  );
  const t0 = sysTimeNs();
  const ex = sysExec(shCmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Return t iff string s ends with exact suffix sfx. */
/** @param {string} s @param {string} sfx @returns {boolean} */
function xarEndsWithP(s, sfx) {
  const slen = al_len(s);
  const flen = al_len(sfx);
  return ((slen >= flen) ? xarMatchAtLoop(s, al_wrap((slen - flen)), sfx, 0n, flen) : null);
}

/** Read stat inode:nlink string for path via stat -c '%i:%h' to verify hardlink rejection and inode replacement. */
/** @param {string} path @caps !exec @returns {string} */
function xarStInoNlink(path) {
  const ex = sysExec(["stat", "-c", "%i:%h", "--", path], "");
  const out = xarTrim(nth(1n, ex));
  if ((nth(0n, ex) === 0n)) {
    return out;
  } else {
    return "";
  }
}

/** Check filesystem, tool discovery, script path, and environment invariants after the core runner checks. */
/** @param {string} selfExe @param {string} cli @param {string} compiler @param {XarStrList} base @param {string} work @param {string} cacheDir @param {string} fastScript @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunAuditChecks(selfExe, cli, compiler, base, work, cacheDir, fastScript, st0) {
  const mi1 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const mi2 = (mi1 + "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n");
  const mi3 = (mi2 + "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const mi4 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n" + "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n");
  const mi5 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n");
  const ok15 = (
    (!(al_truthy(xarMountExecOkP(mi1, "/a/parent/sub/comp"))))
      ? (
        al_truthy(xarMountExecOkP(mi2, "/a/parent/sub/comp"))
          ? (
            al_bool((!(al_truthy(xarMountExecOkP(mi3, "/a/parent/sub/comp"))))) &&
            (
              al_bool((!(al_truthy(xarPosixDacMountP(mi4, "/a/parent/sub/c"))))) &&
              al_bool((!(al_truthy(xarPosixDacMountP(mi5, "/a/parent/sub/c")))))
            )
          )
          : null
      )
      : null
  );
  const st15 = xarStRecord(ok15, "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)", (al_truthy(ok15) ? "5 over-mount cases verified" : "over-mount bypassed"), st0);
  const hlCache = xarPathJoin(work, "hl_cache");
  const hlOther = xarPathJoin(work, "hl_other");
  const hlScript = xarPathJoin(work, "hl_s.aln");
  const _mhl = sysMkdir(hlOther);
  const _whl = writeFile(hlScript, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n");
  const r160 = xarStExec(append(base, ["--cache-dir", hlCache, "--build-only", hlScript]));
  const hlBin = xarTrim(al_vec_get_or(r160, 1n, ""));
  const hlSha = (hlBin + ".sha256");
  const hlSent = xarPathJoin(hlCache, ".alien-run-v2-owner");
  const in1 = xarStInoNlink(hlBin);
  const _l1 = sysExec(["ln", "--", hlBin, xarPathJoin(hlOther, "b1")], "");
  const _l2 = sysExec(["ln", "--", hlSent, xarPathJoin(hlOther, "s1")], "");
  const r161 = xarStExec(append(base, ["--cache-dir", hlCache, hlScript]));
  const in2 = xarStInoNlink(hlBin);
  const sn2 = xarStInoNlink(hlSent);
  const _l3 = sysExec(["ln", "--", hlBin, xarPathJoin(hlOther, "b2")], "");
  const r162 = xarStExec(append(base, ["--cache-dir", hlCache, hlScript]));
  const in3 = xarStInoNlink(hlBin);
  const sh3 = xarStInoNlink(hlSha);
  const _l4 = sysExec(["ln", "--", hlSha, xarPathJoin(hlOther, "h4")], "");
  const r163 = xarStExec(append(base, ["--cache-dir", hlCache, hlScript]));
  const sh4 = xarStInoNlink(hlSha);
  const ok16 = (
    (al_vec_get_or(r160, 0n, 1n) === 0n)
      ? (
        (al_vec_get_or(r161, 0n, 1n) === 0n)
          ? (
            al_equal(al_vec_get_or(r161, 1n, ""), "hl-ok\n")
              ? (
                (!(al_equal(in1, in2)))
                  ? (
                    al_truthy(xarEndsWithP(in2, ":1"))
                      ? (
                        al_truthy(xarEndsWithP(sn2, ":1"))
                          ? (
                            (al_vec_get_or(r162, 0n, 1n) === 0n)
                              ? (
                                al_equal(al_vec_get_or(r162, 1n, ""), "hl-ok\n")
                                  ? (
                                    (!(al_equal(in2, in3)))
                                      ? (
                                        al_truthy(xarEndsWithP(in3, ":1"))
                                          ? (
                                            (al_vec_get_or(r163, 0n, 1n) === 0n)
                                              ? (
                                                al_equal(al_vec_get_or(r163, 1n, ""), "hl-ok\n")
                                                  ? ((!(al_equal(sh3, sh4))) ? xarEndsWithP(sh4, ":1") : null)
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const st16 = xarStRecord(ok16, "cache fast path enforces nlink == 1 on sentinel/binary/sidecar", (
    al_truthy(ok16)
      ? "hardlinks rejected & replaced"
      : (in1 + " -> " + in2 + " -> " + in3 + " / " + sh3 + " -> " + sh4)
  ), st15);
  const rpFile = xarPathJoin(work, "rp_reg_file");
  const rpDir = xarPathJoin(work, "rp_real_dir");
  const rpBad = xarPathJoin(work, "rp_bad_slash");
  const rpFlink = xarPathJoin(work, "rp_file_link");
  const rpBadCh = xarPathJoin(work, "rp_bad_chain");
  const rpGood = xarPathJoin(work, "rp_good_slash");
  const rpDlink = xarPathJoin(work, "rp_dir_link");
  const rpGoodCh = xarPathJoin(work, "rp_good_chain");
  const _wrf = writeFile(rpFile, "x");
  const _mrd = sysMkdir(rpDir);
  const _rl1 = sysExec(["ln", "-s", (rpFile + "/"), rpBad], "");
  const _rl2 = sysExec(["ln", "-s", rpFile, rpFlink], "");
  const _rl3 = sysExec(["ln", "-s", (rpFlink + "/"), rpBadCh], "");
  const _rl4 = sysExec(["ln", "-s", (rpDir + "/"), rpGood], "");
  const _rl5 = sysExec(["ln", "-s", rpDir, rpDlink], "");
  const _rl6 = sysExec(["ln", "-s", (rpDlink + "/"), rpGoodCh], "");
  const rpDirC = xarRealpath(rpDir);
  const ok17 = (
    al_bool((xarRealpath(rpBad) === null)) &&
    (
      al_bool((xarRealpath(rpBadCh) === null)) &&
      (
        al_bool((!(rpDirC === null))) &&
        (al_equal(xarRealpath(rpGood), rpDirC) && al_equal(xarRealpath(rpGoodCh), rpDirC))
      )
    )
  );
  const st17 = xarStRecord(ok17, "xar-realpath preserves trailing '/' on symlink targets", (al_truthy(ok17) ? "file/ -> nil, dir/ -> dir" : "trailing-slash mismatch"), st16);
  const f3Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; " + "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; " + "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; " + "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; " + "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); " + "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; " + "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; " + "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; " + "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; " + "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; " + "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; " + "exit 0");
  const r18 = xarStExec(["/bin/sh", "-c", f3Sh, "_", work, selfExe, cli, compiler, fastScript, cacheDir]);
  const ok18 = al_bool((al_vec_get_or(r18, 0n, 1n) === 0n));
  const st18 = xarStRecord(ok18, "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)", (
    al_truthy(ok18)
      ? "CWD hijack & lib injection blocked"
      : ("rc=" + al_str(al_vec_get_or(r18, 0n, -1n)) + " " + al_vec_get_or(r18, 2n, ""))
  ), st17);
  const f4Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; " + "mkdir -p \"$w/fp/build\"; " + "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; " + "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; " + "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; " + "sz=$(stat -c %s -- \"$w/fp/build/alien-compiler\"); mt=$(stat -c %Y -- \"$w/fp/build/alien-compiler\"); " + "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 755 \"$w/fp/build/c.new\"; " + "mv -f -- \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; touch -d \"@$mt\" -- \"$w/fp/build/alien-compiler\"; " + "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; " + "exit 0");
  const r19 = xarStExec(["/bin/sh", "-c", f4Sh, "_", work, selfExe, cli, compiler]);
  const ok19 = al_bool((al_vec_get_or(r19, 0n, 1n) === 0n));
  const st19 = xarStRecord(ok19, "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)", (
    al_truthy(ok19)
      ? "same-size/mtime swap caused cache miss"
      : ("rc=" + al_str(al_vec_get_or(r19, 0n, -1n)))
  ), st18);
  const f11Sh = ("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; " + "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; " + "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; " + "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); " + "[ \"$out\" = \"UNSET\" ]");
  const r20 = xarStExec(append(["/bin/sh", "-c", f11Sh, "_", work, cacheDir], base));
  const ok20 = al_bool((al_vec_get_or(r20, 0n, 1n) === 0n));
  const st20 = xarStRecord(ok20, "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)", (
    al_truthy(ok20)
      ? "ALIEN_SCRIPT_PATH=UNSET"
      : ("rc=" + al_str(al_vec_get_or(r20, 0n, -1n)) + " " + al_vec_get_or(r20, 2n, ""))
  ), st19);
  const bfSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; " + "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; " + "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; " + "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; " + "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; " + "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" " + "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; " + "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" " + "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out2\" = \"fast-ok\" ]; [ \"$(stat -c '%a' -- \"$c0777\")\" = \"700\" ]; " + "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); " + "[ \"$out3\" = \"fast-ok\" ]");
  const r21 = xarStExec(["/bin/sh", "-c", bfSh, "_", work, selfExe, cli, compiler, fastScript]);
  const ok21 = al_bool((al_vec_get_or(r21, 0n, 1n) === 0n));
  const st21 = xarStRecord(ok21, "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]", (
    al_truthy(ok21)
      ? "mktemp/0700/exec-ok hardened"
      : ("rc=" + al_str(al_vec_get_or(r21, 0n, -1n)) + " " + al_vec_get_or(r21, 2n, ""))
  ), st20);
  const eqSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; " + "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); " + "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]");
  const r22 = xarStExec(["/bin/sh", "-c", eqSh, "_", work, selfExe, cli, compiler, fastScript]);
  const ok22 = al_bool((al_vec_get_or(r22, 0n, 1n) === 0n));
  const st22 = xarStRecord(ok22, "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths", (
    al_truthy(ok22)
      ? "stderr clean on '=' cache path"
      : ("rc=" + al_str(al_vec_get_or(r22, 0n, -1n)) + " " + al_vec_get_or(r22, 2n, ""))
  ), st21);
  return st22;
}

/** Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout. */
// local
/** @param {XarStrList} base @param {XarStrList} flags @param {string} script @param {string} diagSub @caps (!io !exec) @returns {boolean} */
function xarStEntryRejectedP(base, flags, script, diagSub) {
  const r = xarStExec(append(base, append(flags, [script])));
  return (
    (al_vec_get_or(r, 0n, 0n) === 1n)
      ? (
        al_equal(al_vec_get_or(r, 1n, "x"), "")
          ? xarStrContainsP(al_vec_get_or(r, 2n, ""), diagSub)
          : null
      )
      : null
  );
}

/**
 * Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
 * a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
 */
/** @param {string} cli @param {XarStrList} base @param {string} work @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunEntryChecks(cli, base, work, st0) {
  const epMain = xarPathJoin(work, "ep_main.aln");
  const epPriv = xarPathJoin(work, "ep_priv.aln");
  const epUnexp = xarPathJoin(work, "ep_unexported.aln");
  const epMod = xarPathJoin(work, "ep_module.aln");
  const epNone = xarPathJoin(work, "ep_none.aln");
  const epTop = xarPathJoin(work, "ep_toplevel.aln");
  const epCall = xarPathJoin(work, "ep_main_called.aln");
  const epMac = xarPathJoin(work, "ep_macro.aln");
  const epGen = xarPathJoin(work, "ep_generic.aln");
  const epCache = xarPathJoin(work, "ep_cache");
  const _w1 = writeFile(epMain, "(def main () -> i64 !io (print \"main-ran\") 7)\n");
  const _w2 = writeFile(epPriv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n");
  const _w3 = writeFile(
    epUnexp,
    "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
  );
  const _w4 = writeFile(
    epMod,
    "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
  );
  const _w5 = writeFile(epNone, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n");
  const _w6 = writeFile(epTop, "(def helper () 1)\n(print \"top-ran\")\n");
  const _w7 = writeFile(epCall, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n");
  const _w8 = writeFile(
    epMac,
    "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
  );
  const _w9 = writeFile(epGen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n");
  const cf = ["--cache-dir", epCache];
  const rejOk = (
    al_truthy(xarStEntryRejectedP(base, cf, epMain, "defines main but no xa-cli-main entrypoint"))
      ? (
        al_truthy(xarStEntryRejectedP(base, ["--no-cache"], epMain, "defines main but no xa-cli-main entrypoint"))
          ? (
            al_truthy(xarStEntryRejectedP(base, append(cf, ["--build-only"]), epMain, "defines main but no xa-cli-main"))
              ? (
                al_truthy(xarStEntryRejectedP(base, cf, epPriv, "defined with def- or defun-local"))
                  ? (
                    al_truthy(xarStEntryRejectedP(base, cf, epUnexp, "omits xa-cli-main"))
                      ? (
                        al_truthy(xarStEntryRejectedP(base, cf, epMod, "module-scoped"))
                          ? xarStEntryRejectedP(base, cf, epNone, "defines no xa-cli-main entrypoint")
                          : null
                      )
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
  const rTop = xarStExec(append(base, append(cf, [epTop])));
  const rCall = xarStExec(append(base, append(cf, [epCall])));
  const rMac = xarStExec(append(base, append(cf, [epMac])));
  const rGen = xarStExec(append(base, append(cf, [epGen])));
  const left = (al_truthy(xarDirP(epCache)) ? xarStDirEntryCount(epCache) : 0n);
  const ok24 = (
    al_truthy(rejOk)
      ? (
        al_bool((al_vec_get_or(rTop, 0n, 1n) === 0n)) &&
        (
          al_equal(al_vec_get_or(rTop, 1n, ""), "top-ran\n") &&
          (
            al_bool((al_vec_get_or(rCall, 0n, 1n) === 0n)) &&
            (
              al_equal(al_vec_get_or(rCall, 1n, ""), "called-ran\n") &&
              (
                al_bool((al_vec_get_or(rMac, 0n, 1n) === 5n)) &&
                (
                  al_equal(al_vec_get_or(rMac, 1n, ""), "macro-ran\n") &&
                  (
                    al_bool((al_vec_get_or(rGen, 0n, 1n) === 6n)) &&
                    al_equal(al_vec_get_or(rGen, 1n, ""), "generic-ran\n")
                  )
                )
              )
            )
          )
        )
      )
      : null
  );
  const st24 = xarStRecord(ok24, "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0", (
    al_truthy(ok24)
      ? "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run"
      : ("rejected=" + (al_truthy(rejOk) ? "ok" : "FAIL") + " top=" + al_str(al_vec_get_or(rTop, 0n, -1n)) + " call=" + al_str(al_vec_get_or(rCall, 0n, -1n)) + " macro=" + al_str(al_vec_get_or(rMac, 0n, -1n)) + " generic=" + al_str(al_vec_get_or(rGen, 0n, -1n)) + " cache-entries=" + al_str(left))
  ), st0);
  const ttDir = xarPathJoin(work, "toctou");
  const _md = sysMkdir(ttDir);
  const ttScript = xarPathJoin(ttDir, "s.aln");
  const ttCli = xarPathJoin(ttDir, "fakecli");
  const ttCache = xarPathJoin(ttDir, "cache");
  const v1Src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n";
  const _wv1 = writeFile(ttScript, v1Src);
  const _wfc = writeFile(
    ttCli,
    ("#!/bin/sh\n" + "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; " + "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n" + "exec \"$XAR_TT_CLI\" \"$@\"\n")
  );
  const _cfc = sysExec(["chmod", "--", "755", ttCli], "");
  const ttEnv = ["/usr/bin/env", ("XAR_TT_DIR=" + ttDir), ("XAR_TT_CLI=" + cli)];
  const ttCmd = append(ttEnv, append(base, ["--cli", ttCli, "--cache-dir", ttCache, ttScript]));
  const r25a = xarStExec(ttCmd);
  const _wv2 = writeFile(ttScript, v1Src);
  const r25b = xarStExec(ttCmd);
  const ok25 = (
    al_bool((al_vec_get_or(r25a, 0n, 1n) === 0n)) &&
    (
      al_equal(al_vec_get_or(r25a, 1n, ""), "v2\n") &&
      (al_bool((al_vec_get_or(r25b, 0n, 1n) === 0n)) && al_equal(al_vec_get_or(r25b, 1n, ""), "v1\n"))
    )
  );
  const st25 = xarStRecord(ok25, "source edited mid-compile is never cached under the pre-edit key", (
    al_truthy(ok25)
      ? "edit re-hashed & recompiled; restored source recompiled"
      : ("run1=" + xarStripOneNl(al_vec_get_or(r25a, 1n, "")) + " run2=" + xarStripOneNl(al_vec_get_or(r25b, 1n, "")) + " " + al_vec_get_or(r25a, 2n, "") + al_vec_get_or(r25b, 2n, ""))
  ), st24);
  const swCache = xarPathJoin(work, "sweep_cache");
  const swScript = xarPathJoin(work, "sweep_s.aln");
  const _ws1 = writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n");
  const r26a = xarStExec(append(base, ["--cache-dir", swCache, swScript]));
  const swSh = ("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; " + ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; " + "touch -d '2 days ago' -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"");
  const r26s = xarStExec(["/bin/sh", "-c", swSh, "_", swCache]);
  const _ws2 = writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n");
  const r26b = xarStExec(append(base, ["--cache-dir", swCache, swScript]));
  const ok26 = (
    (al_vec_get_or(r26a, 0n, 1n) === 0n)
      ? (
        (al_vec_get_or(r26s, 0n, 1n) === 0n)
          ? (
            (al_vec_get_or(r26b, 0n, 1n) === 0n)
              ? (
                al_equal(al_vec_get_or(r26b, 1n, ""), "sw2\n")
                  ? (
                    (xarTryLstat(xarPathJoin(swCache, ".tmp.stage.OLDX")) === null)
                      ? (
                        (xarTryLstat(xarPathJoin(swCache, ".tmp.hint-1")) === null)
                          ? (
                            al_truthy(xarDirP(xarPathJoin(swCache, ".tmp.stage.NEWX")))
                              ? al_bool((!(xarTryLstat(xarPathJoin(swCache, ".tmp.keep")) === null)))
                              : null
                          )
                          : null
                      )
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
  const st26 = xarStRecord(ok26, "day-old staging dirs/temps of killed runs are swept on the next cold compile", (
    al_truthy(ok26)
      ? "stale stage dir & hint temp removed; fresh stage dir kept"
      : ("rc=" + al_str(al_vec_get_or(r26a, 0n, -1n)) + "/" + al_str(al_vec_get_or(r26s, 0n, -1n)) + "/" + al_str(al_vec_get_or(r26b, 0n, -1n)) + " " + al_vec_get_or(r26s, 2n, ""))
  ), st25);
  return st26;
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
  writeFile(
    ccScript,
    ("(def pos-inc (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 0))\n" + "  (+ x 1))\n" + "(def bad-ens (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 100))\n" + "  (+ x 1))\n" + "(def xa-cli-main () !io\n" + "  (let ((a (cdr (sys-argv))))\n" + "    (cond\n" + "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n" + "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n" + "      (t (print (pos-inc 5)) 0))))\n")
  );
  writeFile(fastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n");
  const r10Pure = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "none", pureScript]));
  const r10Io = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "none", ioScript]));
  const r10IoOk = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "io", ioScript]));
  const ok10 = (
    (al_vec_get_or(r10Pure, 0n, 1n) === 0n)
      ? (
        (!(al_vec_get_or(r10Io, 0n, 0n) === 0n))
          ? (
            al_truthy(xarStrContainsP(al_vec_get_or(r10Io, 2n, ""), "Capability error"))
              ? (
                al_bool((al_vec_get_or(r10IoOk, 0n, 1n) === 0n)) &&
                al_equal(al_vec_get_or(r10IoOk, 1n, ""), "io-ok\n")
              )
              : null
          )
          : null
      )
      : null
  );
  const st10 = xarStRecord(ok10, "--caps static isolation (pure ok, !io rejected under none)", ("pure=" + al_str(al_vec_get_or(r10Pure, 0n, -1n)) + ", io/none=" + al_str(al_vec_get_or(r10Io, 0n, -1n)) + ", io/io=" + al_str(al_vec_get_or(r10IoOk, 0n, -1n))), st0);
  const r11Ok = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript]));
  const r11Req = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript, "req"]));
  const r11Ens = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", ccScript, "ens"]));
  const ok11 = (
    (al_vec_get_or(r11Ok, 0n, 1n) === 0n)
      ? (
        al_equal(al_vec_get_or(r11Ok, 1n, ""), "6\n")
          ? (
            (!(al_vec_get_or(r11Req, 0n, 0n) === 0n))
              ? (
                al_truthy(xarStrContainsP(al_vec_get_or(r11Req, 2n, ""), "Contract violation"))
                  ? (
                    (!(al_vec_get_or(r11Ens, 0n, 0n) === 0n))
                      ? xarStrContainsP(al_vec_get_or(r11Ens, 2n, ""), "Contract violation")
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
  const st11 = xarStRecord(ok11, "--check-contracts catches requires & ensures violations", ("ok=" + al_str(al_vec_get_or(r11Ok, 0n, -1n)) + ", req=" + al_str(al_vec_get_or(r11Req, 0n, -1n)) + ", ens=" + al_str(al_vec_get_or(r11Ens, 0n, -1n))), st10);
  const bBase = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", ioScript]));
  const bO2 = xarStExec(append(base, ["--cache-dir", cacheDir, "-O2", "--build-only", ioScript]));
  const bCaps = xarStExec(append(base, ["--cache-dir", cacheDir, "--caps", "io", "--build-only", ioScript]));
  const bCc = xarStExec(append(base, ["--cache-dir", cacheDir, "--check-contracts", "--build-only", ioScript]));
  const bShk = xarStExec(append(base, ["--cache-dir", cacheDir, "--shake", "--build-only", ioScript]));
  const bFst = xarStExec(append(base, ["--cache-dir", cacheDir, "--fast", "--build-only", ioScript]));
  const paths12 = [
    xarStripOneNl(al_vec_get_or(bBase, 1n, "")),
    xarStripOneNl(al_vec_get_or(bO2, 1n, "")),
    xarStripOneNl(al_vec_get_or(bCaps, 1n, "")),
    xarStripOneNl(al_vec_get_or(bCc, 1n, "")),
    xarStripOneNl(al_vec_get_or(bShk, 1n, "")),
    xarStripOneNl(al_vec_get_or(bFst, 1n, ""))
  ];
  const stB0 = sysLstat(head(paths12));
  const stS0 = sysLstat((head(paths12) + ".sha256"));
  const ok12 = (
    (al_vec_get_or(bBase, 0n, 1n) === 0n)
      ? (
        (al_vec_get_or(bO2, 0n, 1n) === 0n)
          ? (
            (al_vec_get_or(bCaps, 0n, 1n) === 0n)
              ? (
                (al_vec_get_or(bCc, 0n, 1n) === 0n)
                  ? (
                    (al_vec_get_or(bShk, 0n, 1n) === 0n)
                      ? (
                        (al_vec_get_or(bFst, 0n, 1n) === 0n)
                          ? (
                            al_truthy(xarStAllDistinctP(paths12))
                              ? (
                                al_truthy(xarRegStatP(stB0))
                                  ? (
                                    ((nth(2n, stB0) & 4095n) === 448n)
                                      ? (al_truthy(xarRegStatP(stS0)) ? al_bool(((nth(2n, stS0) & 4095n) === 384n)) : null)
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
  const st12 = xarStRecord(ok12, "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", (al_truthy(ok12) ? "6 distinct 0700/0600 entries" : "cache key collision or build error"), st11);
  const spScript = xarPathJoin(work, "script_path_check.aln");
  const _wsp = writeFile(
    spScript,
    "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
  );
  const r13Sp = xarStExec(append(base, ["--cache-dir", cacheDir, spScript]));
  const wantSp = xarRealpath(spScript);
  const r13Cold = xarStExec(append(base, ["--cache-dir", cacheDir, fastScript]));
  const r13Warm = xarStExec(append(base, ["--cache-dir", cacheDir, fastScript]));
  const ok13 = (
    al_bool((al_vec_get_or(r13Sp, 0n, 1n) === 0n)) &&
    (
      al_bool((!(wantSp === null))) &&
      (
        al_equal(xarStripOneNl(al_vec_get_or(r13Sp, 1n, "")), wantSp) &&
        (
          al_bool((al_vec_get_or(r13Cold, 0n, 1n) === 0n)) &&
          (
            al_equal(al_vec_get_or(r13Cold, 1n, ""), "fast-ok\n") &&
            (
              al_bool((al_vec_get_or(r13Warm, 0n, 1n) === 0n)) &&
              (
                al_equal(al_vec_get_or(r13Warm, 1n, ""), "fast-ok\n") &&
                (
                  al_bool((al_vec_get_or(r13Warm, 3n, 0n) < al_vec_get_or(r13Cold, 3n, 0n))) &&
                  al_bool((al_vec_get_or(r13Warm, 3n, 0n) < 50000000n))
                )
              )
            )
          )
        )
      )
    )
  );
  const st13 = xarStRecord(ok13, "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", ("cold=" + xarFormatMs(al_vec_get_or(r13Cold, 3n, 0n)) + "ms, warm=" + xarFormatMs(al_vec_get_or(r13Warm, 3n, 0n)) + "ms"), st12);
  return st13;
}

/** Execute the 26-check built-in self-test suite in an isolated temporary workspace. */
/** @param {XarOpts} opts @param {string} selfExe @param {string} selfDir @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunSelfTest(opts, selfExe, selfDir, mnts) {
  return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(al_map_get_or(opts, "cli", null), selfDir, ["alien"], "alien CLI", "--cli", mnts)))(
    compiler(xarResolveTool(al_map_get_or(opts, "compiler", null), selfDir, ["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts)),
    work(xarMktempDir("alien-run-selftest"))
  ), (() => {
    const procEnv = xarLoadProcEnv();
    const gcSize = al_map_get_or(opts, "gc-size", null);
    const cliRp = xarRealpath(cli);
    const compRp = xarRealpath(compiler);
    const cliAbs = ((!(cliRp === null)) ? cliRp : cli);
    const compAbs = ((!(compRp === null)) ? compRp : compiler);
    const rawBase = xarStBaseCmd(selfExe, cliAbs, compAbs, gcSize);
    const base = (
      al_equal(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1")
        ? append(["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], rawBase)
        : rawBase
    );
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
    writeFile(
      modWrap,
      "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
    );
    writeFile(
      appScript,
      "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
    );
    writeFile(argsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
    writeFile(
      exitScript,
      "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
    );
    writeFile(
      notcScript,
      "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
    );
    const cmdApp = append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, appScript]);
    const r1 = xarStExec(cmdApp);
    const b1 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
    const bin1 = xarTrim(al_vec_get_or(b1, 1n, ""));
    const stamp1 = xarStInodeStamp(bin1);
    const ok1 = (
      (al_vec_get_or(r1, 0n, 1n) === 0n)
        ? (
          al_equal(al_vec_get_or(r1, 1n, ""), "val=15\n")
            ? (
              (al_vec_get_or(b1, 0n, 1n) === 0n)
                ? (al_truthy(xarRegularFileP(bin1)) ? xarRegularFileP((bin1 + ".sha256")) : null)
                : null
            )
            : null
        )
        : null
    );
    const st1 = xarStRecord(ok1, "cold compile + transitive --lib-dir import", ("cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), [0n, 0n]);
    const r2 = xarStExec(cmdApp);
    const stamp2 = xarStInodeStamp(bin1);
    const ok2 = (
      al_bool((al_vec_get_or(r2, 0n, 1n) === 0n)) &&
      (
        al_equal(al_vec_get_or(r2, 1n, ""), "val=15\n") &&
        (
          al_bool((al_len(stamp1) > 0n)) &&
          (al_equal(stamp1, stamp2) && al_bool((al_vec_get_or(r2, 3n, 0n) < al_vec_get_or(r1, 3n, 0n))))
        )
      )
    );
    const st2 = xarStRecord(ok2, "warm cache hit (reused + faster)", ("warm=" + xarFormatMs(al_vec_get_or(r2, 3n, 0n)) + "ms vs cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), st1);
    writeFile(
      appScript,
      "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
    );
    const r3 = xarStExec(cmdApp);
    const b3 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
    const bin3 = xarTrim(al_vec_get_or(b3, 1n, ""));
    const ok3 = (
      al_bool((al_vec_get_or(r3, 0n, 1n) === 0n)) &&
      (al_equal(al_vec_get_or(r3, 1n, ""), "val2=15\n") && al_bool((!(al_equal(bin3, bin1)))))
    );
    const st3 = xarStRecord(ok3, "cache invalidation on script change", (al_truthy(ok3) ? "new cache key" : ("out=" + al_vec_get_or(r3, 1n, ""))), st2);
    writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
    const r4 = xarStExec(cmdApp);
    const b4 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
    const bin4 = xarTrim(al_vec_get_or(b4, 1n, ""));
    const ok4 = (
      al_bool((al_vec_get_or(r4, 0n, 1n) === 0n)) &&
      (al_equal(al_vec_get_or(r4, 1n, ""), "val2=42\n") && al_bool((!(al_equal(bin4, bin3)))))
    );
    const st4 = xarStRecord(ok4, "cache invalidation on transitive module change", (al_truthy(ok4) ? "new cache key" : ("out=" + al_vec_get_or(r4, 1n, ""))), st3);
    const r5a = xarStExec(append(base, ["--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4"]));
    const r5b = xarStExec(append(base, ["--cache-dir", cacheDir, "--", argsScript, "--help"]));
    const ok5 = (
      al_bool((al_vec_get_or(r5a, 0n, 1n) === 0n)) &&
      (
        al_equal(al_vec_get_or(r5a, 1n, ""), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") &&
        (
          al_bool((al_vec_get_or(r5b, 0n, 1n) === 0n)) &&
          al_equal(al_vec_get_or(r5b, 1n, ""), "(\"--help\")\n")
        )
      )
    );
    const st5 = xarStRecord(ok5, "verbatim argument forwarding (--help/--unknown/--)", (al_truthy(ok5) ? "forwarded exact" : ("out=" + al_vec_get_or(r5a, 1n, ""))), st4);
    const e0 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "0"]));
    const e1 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "1"]));
    const e2 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "2"]));
    const e42 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "42"]));
    const ok6 = (
      al_bool((al_vec_get_or(e0, 0n, 1n) === 0n)) &&
      (
        al_bool((al_vec_get_or(e1, 0n, 0n) === 1n)) &&
        (al_bool((al_vec_get_or(e2, 0n, 0n) === 2n)) && al_bool((al_vec_get_or(e42, 0n, 0n) === 42n)))
      )
    );
    const st6 = xarStRecord(ok6, "exact exit code propagation (0, 1, 2, 42)", (al_str(al_vec_get_or(e0, 0n, -1n)) + "," + al_str(al_vec_get_or(e1, 0n, -1n)) + "," + al_str(al_vec_get_or(e2, 0n, -1n)) + "," + al_str(al_vec_get_or(e42, 0n, -1n))), st5);
    const b7 = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", argsScript]));
    const bin7 = xarStripOneNl(al_vec_get_or(b7, 1n, ""));
    const d7 = (
      ((al_vec_get_or(b7, 0n, 1n) === 0n) &&
        al_truthy(xarAbsPathP(bin7)) &&
        al_truthy(xarExecutableP(bin7)))
        ? xarStExec([bin7, "direct", "--ok"])
        : [1n, "", "", 0n]
    );
    const bad7 = xarStExec(append(base, ["--build-only", "--no-cache", argsScript]));
    const ok7 = (
      al_bool((al_vec_get_or(b7, 0n, 1n) === 0n)) &&
      (
        al_bool((al_vec_get_or(d7, 0n, 1n) === 0n)) &&
        (
          al_equal(al_vec_get_or(d7, 1n, ""), "(\"direct\" \"--ok\")\n") &&
          al_bool((al_vec_get_or(bad7, 0n, 0n) === 2n))
        )
      )
    );
    const st7 = xarStRecord(ok7, "--build-only direct exec + --no-cache conflict (rc=2)", (
      al_truthy(ok7)
        ? "verified"
        : ("rc=" + al_str(al_vec_get_or(b7, 0n, -1n)) + "/" + al_str(al_vec_get_or(d7, 0n, -1n)) + "/" + al_str(al_vec_get_or(bad7, 0n, -1n)))
    ), st6);
    const r8a = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", argsScript, "nocache"]));
    const left8a = xarStDirEntryCount(tmpRoot);
    const r8b = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", exitScript, "42"]));
    const left8b = xarStDirEntryCount(tmpRoot);
    const r8c = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", unusedCache, argsScript, "env-nocache"]));
    const left8c = xarStDirEntryCount(tmpRoot);
    const r8d = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", cacheDir, "--build-only", argsScript]));
    const ok8 = (
      (al_vec_get_or(r8a, 0n, 1n) === 0n)
        ? (
          al_equal(al_vec_get_or(r8a, 1n, ""), "(\"nocache\")\n")
            ? (
              (left8a === 0n)
                ? (
                  (al_vec_get_or(r8b, 0n, 0n) === 42n)
                    ? (
                      (left8b === 0n)
                        ? (
                          (al_vec_get_or(r8c, 0n, 1n) === 0n)
                            ? (
                              al_equal(al_vec_get_or(r8c, 1n, ""), "(\"env-nocache\")\n")
                                ? (
                                  (left8c === 0n)
                                    ? (
                                      (!al_truthy(xarDirP(unusedCache)))
                                        ? (
                                          (al_vec_get_or(r8d, 0n, 1n) === 0n)
                                            ? xarRegularFileP(xarStripOneNl(al_vec_get_or(r8d, 1n, "")))
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    const st8 = xarStRecord(ok8, "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", ("leftover=" + al_str(left8a) + "," + al_str(left8b) + "," + al_str(left8c)), st7);
    const r9a = xarStExec(append(base, ["--cache-dir", symCache, argsScript]));
    const r9b = xarStExec(append(base, ["--cache-dir", (symCache + " "), argsScript]));
    const r9c = xarStExec(append(
      ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symCache],
      base,
      ["--cache-dir", "relcache", argsScript]
    ));
    const r9e = xarStExec(append(base, ["--cache-dir", xarPathJoin(work, "ghost/../sym_cache/sub"), argsScript]));
    const dangSym = xarPathJoin(work, "dang_sym");
    const _ds9 = sysExec(["ln", "-s", xarPathJoin(realSymTgt, "nonexistent"), dangSym], "");
    const r9j = xarStExec(append(base, ["--cache-dir", xarPathJoin(work, "ghost/../sym_cache/.."), argsScript]));
    const r9k = xarStExec(append(base, ["--cache-dir", xarPathJoin(work, "ghost/../dang_sym/.."), argsScript]));
    const r9l = xarStExec(append(base, ["--cache-dir", xarPathJoin(work, "ghost/../dang_sym/../sub"), argsScript]));
    const sgidParent = xarPathJoin(work, "sgid_parent");
    const _sg1 = sysMkdir(sgidParent);
    const _sg2 = sysExec(["chmod", "--", "2755", sgidParent], "");
    const r9d = xarStExec(append(base, ["--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok"]));
    const realCwd9 = xarPathJoin(work, "real_cwd9");
    const dangPwd9 = xarPathJoin(work, "dangling_pwd9");
    const _rc9 = sysMkdir(realCwd9);
    const _dp9 = sysExec(["ln", "-s", xarPathJoin(work, "no_such_dir/../real_cwd9"), dangPwd9], "");
    const r9f = xarStExec(append(
      [
        "/bin/sh",
        "-c",
        "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
        "_",
        realCwd9,
        dangPwd9
      ],
      base,
      ["--cache-dir", "okcache", argsScript, "dpwd-ok"]
    ));
    const r9g = xarStExec(append(
      ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symWork],
      base,
      ["--lib-dir", "lib", "--cache-dir", cacheDir, "./app.aln"]
    ));
    const r9h = xarStExec(append(
      ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
      base,
      ["--lib-dir", "sym_lib", "--cache-dir", cacheDir, "./app.aln"]
    ));
    const r9i = xarStExec(append(
      ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
      base,
      ["--lib-dir", "ghost/../sym_lib", "--cache-dir", cacheDir, "./app.aln"]
    ));
    const r9m = xarStExec(append(
      ["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", work],
      base,
      ["--lib-dir", "ghost/../sym_lib/../lib", "--cache-dir", cacheDir, "./app.aln"]
    ));
    const tgtCnt = xarStDirEntryCount(realSymTgt);
    const ok9 = (
      (!(al_vec_get_or(r9a, 0n, 0n) === 0n))
        ? (
          al_truthy(xarStrContainsP(al_vec_get_or(r9a, 2n, ""), "symlink"))
            ? (
              (al_vec_get_or(r9b, 0n, 1n) === 0n)
                ? (
                  (tgtCnt === 0n)
                    ? (
                      (!(al_vec_get_or(r9c, 0n, 0n) === 0n))
                        ? (
                          al_truthy(xarStrContainsP(al_vec_get_or(r9c, 2n, ""), "symlink"))
                            ? (
                              (!(al_vec_get_or(r9e, 0n, 0n) === 0n))
                                ? (
                                  al_truthy(xarStrContainsP(al_vec_get_or(r9e, 2n, ""), "symlink"))
                                    ? (
                                      (!(al_vec_get_or(r9j, 0n, 0n) === 0n))
                                        ? (
                                          al_truthy(xarStrContainsP(al_vec_get_or(r9j, 2n, ""), "symlink"))
                                            ? (
                                              (!(al_vec_get_or(r9k, 0n, 0n) === 0n))
                                                ? (
                                                  al_truthy(xarStrContainsP(al_vec_get_or(r9k, 2n, ""), "symlink"))
                                                    ? (
                                                      (!(al_vec_get_or(r9l, 0n, 0n) === 0n))
                                                        ? (
                                                          al_truthy(xarStrContainsP(al_vec_get_or(r9l, 2n, ""), "symlink"))
                                                            ? (
                                                              (al_vec_get_or(r9d, 0n, 1n) === 0n)
                                                                ? (
                                                                  al_equal(al_vec_get_or(r9d, 1n, ""), "(\"sgid-ok\")\n")
                                                                    ? (
                                                                      (al_vec_get_or(r9f, 0n, 1n) === 0n)
                                                                        ? (
                                                                          al_equal(al_vec_get_or(r9f, 1n, ""), "(\"dpwd-ok\")\n")
                                                                            ? (
                                                                              (al_vec_get_or(r9g, 0n, 1n) === 0n)
                                                                                ? (
                                                                                  al_equal(al_vec_get_or(r9g, 1n, ""), "val2=42\n")
                                                                                    ? (
                                                                                      (!(al_vec_get_or(r9h, 0n, 0n) === 0n))
                                                                                        ? (
                                                                                          al_truthy(xarStrContainsP(al_vec_get_or(r9h, 2n, ""), "symlink"))
                                                                                            ? (
                                                                                              (!(al_vec_get_or(r9i, 0n, 0n) === 0n))
                                                                                                ? (
                                                                                                  al_truthy(xarStrContainsP(al_vec_get_or(r9i, 2n, ""), "symlink"))
                                                                                                    ? (
                                                                                                      (!(al_vec_get_or(r9m, 0n, 0n) === 0n))
                                                                                                        ? xarStrContainsP(al_vec_get_or(r9m, 2n, ""), "symlink")
                                                                                                        : null
                                                                                                    )
                                                                                                    : null
                                                                                                )
                                                                                                : null
                                                                                            )
                                                                                            : null
                                                                                        )
                                                                                        : null
                                                                                    )
                                                                                    : null
                                                                                )
                                                                                : null
                                                                            )
                                                                            : null
                                                                        )
                                                                        : null
                                                                    )
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    const st9 = xarStRecord(ok9, "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", ("rc=" + al_str(al_vec_get_or(r9a, 0n, -1n)) + "/" + al_str(al_vec_get_or(r9c, 0n, -1n)) + "/" + al_str(al_vec_get_or(r9e, 0n, -1n)) + "/" + al_str(al_vec_get_or(r9g, 0n, -1n)) + "/" + al_str(al_vec_get_or(r9h, 0n, -1n)) + "/" + al_str(al_vec_get_or(r9i, 0n, -1n)) + ", target-entries=" + al_str(tgtCnt)), st8);
    const st13 = xarStRunSafetyAndSpeed(base, work, cacheDir, st9);
    const r14a = xarStExec(append(base, ["--cache-dir", cacheDir, notcScript]));
    const r14b = xarStExec(append(base, ["--cache-dir", cacheDir, "--no-typecheck", notcScript]));
    const r14c = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", "--no-typecheck", notcScript]));
    const b14a = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", argsScript]));
    const b14b = xarStExec(append(base, ["--cache-dir", cacheDir, "--no-typecheck", "--build-only", argsScript]));
    const bin14a = xarStripOneNl(al_vec_get_or(b14a, 1n, ""));
    const bin14b = xarStripOneNl(al_vec_get_or(b14b, 1n, ""));
    const ok14 = (
      (!(al_vec_get_or(r14a, 0n, 0n) === 0n))
        ? (
          al_truthy(al_or(
            xarStrContainsP(al_vec_get_or(r14a, 2n, ""), "Type error"),
            () => xarStrContainsP(al_vec_get_or(r14a, 1n, ""), "Type error")
          ))
            ? (
              (al_vec_get_or(r14b, 0n, 1n) === 0n)
                ? (
                  al_equal(al_vec_get_or(r14b, 1n, ""), "2\n")
                    ? (
                      (al_vec_get_or(r14c, 0n, 1n) === 0n)
                        ? (
                          al_equal(al_vec_get_or(r14c, 1n, ""), "2\n")
                            ? (
                              (al_vec_get_or(b14a, 0n, 1n) === 0n)
                                ? (
                                  (al_vec_get_or(b14b, 0n, 1n) === 0n)
                                    ? (
                                      al_truthy(xarRegularFileP(bin14a))
                                        ? (al_truthy(xarRegularFileP(bin14b)) ? al_bool((!(al_equal(bin14a, bin14b)))) : null)
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    const st14 = xarStRecord(ok14, "--no-typecheck bypass + cache key separation", (
      al_truthy(ok14)
        ? "distinct cache keys"
        : ("rc=" + al_str(al_vec_get_or(r14a, 0n, -1n)) + "/" + al_str(al_vec_get_or(r14b, 0n, -1n)) + "/" + al_str(al_vec_get_or(r14c, 0n, -1n)))
    ), st13);
    const strictScript = xarPathJoin(work, "strict_ok.aln");
    const _w15 = writeFile(strictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n");
    const r15Cf = xarStExec(append(base, ["--strict-types", "--no-typecheck", strictScript]));
    const r15Run = xarStExec(append(base, ["--cache-dir", cacheDir, "--strict-types", strictScript]));
    const b15d = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", strictScript]));
    const b15n = xarStExec(append(base, ["--cache-dir", cacheDir, "--no-typecheck", "--build-only", strictScript]));
    const b15s = xarStExec(append(base, ["--cache-dir", cacheDir, "--strict-types", "--build-only", strictScript]));
    const bin15d = xarStripOneNl(al_vec_get_or(b15d, 1n, ""));
    const bin15n = xarStripOneNl(al_vec_get_or(b15n, 1n, ""));
    const bin15s = xarStripOneNl(al_vec_get_or(b15s, 1n, ""));
    const ok15s = (
      (!(al_vec_get_or(r15Cf, 0n, 0n) === 0n))
        ? (
          al_truthy(xarStrContainsP(al_vec_get_or(r15Cf, 2n, ""), "--strict-types cannot be combined with --no-typecheck"))
            ? (
              (al_vec_get_or(r15Run, 0n, 1n) === 0n)
                ? (
                  al_equal(al_vec_get_or(r15Run, 1n, ""), "strict-ok\n")
                    ? (
                      (al_vec_get_or(b15d, 0n, 1n) === 0n)
                        ? (
                          (al_vec_get_or(b15n, 0n, 1n) === 0n)
                            ? (
                              (al_vec_get_or(b15s, 0n, 1n) === 0n)
                                ? (
                                  al_truthy(xarRegularFileP(bin15d))
                                    ? (
                                      al_truthy(xarRegularFileP(bin15n))
                                        ? (
                                          al_truthy(xarRegularFileP(bin15s))
                                            ? (al_bool((!(al_equal(bin15s, bin15d)))) && al_bool((!(al_equal(bin15s, bin15n)))))
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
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
    const st15s = xarStRecord(ok15s, "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key", (
      al_truthy(ok15s)
        ? "3 distinct tc/no-tc/strict cache keys"
        : ("cf=" + al_str(al_vec_get_or(r15Cf, 0n, -1n)) + " run=" + al_str(al_vec_get_or(r15Run, 0n, -1n)))
    ), st14);
    const st23 = xarStRunAuditChecks(selfExe, cliAbs, compAbs, base, work, cacheDir, xarPathJoin(work, "fast_hello.aln"), st15s);
    const stFinal = xarStRunEntryChecks(cliAbs, base, work, st23);
    xarRmTempDir(work);
    print(("alien-run self-test: " + al_str(al_vec_get_or(stFinal, 0n, 0n)) + " passed, " + al_str(al_vec_get_or(stFinal, 1n, 1n)) + " failed"));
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
    })() : ((al_truthy(al_map_get_or(opts, "strict-types", null)) &&
      al_truthy(al_map_get_or(opts, "no-typecheck", null))) ? xarErr("--strict-types cannot be combined with --no-typecheck", 2n) : ((al_truthy(al_map_get_or(opts, "build-only", null)) &&
      al_truthy(al_map_get_or(opts, "no-cache", null))) ? xarErr("--build-only cannot be combined with --no-cache", 2n) : ((al_map_get_or(opts, "script", null) === null) ? xarErr("missing <script.aln> (use --help for usage)", 2n) : (() => {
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
        return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(al_map_get_or(opts, "cli", null), selfDir, ["alien"], "alien CLI", "--cli", mnts)))(compiler(xarResolveTool(al_map_get_or(opts, "compiler", null), selfDir, ["alien-compiler", "xa_stage2"], "compiler", "--compiler", mnts))), (() => {
          const repoRoot = xarDetectRepoRoot(selfDir, cli);
          return xarLetOkWith(e(xarErr(e, 1n)), (libDir(xarResolveLibDir(al_map_get_or(opts, "lib-dir", null), repoRoot)))(), (() => {
            const envNoCache = al_equal(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1");
            const noCache = al_or(
              al_map_get_or(opts, "no-cache", null),
              () => (
                al_truthy(envNoCache)
                  ? al_bool((!(al_truthy(al_map_get_or(opts, "build-only", null)))))
                  : null
              )
            );
            if (al_truthy(noCache)) {
              return xarRunNoCache(opts, cli, compiler, libDir);
            } else {
              return xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts);
            }
          })());
        })());
      }
    })()))))));
  }
}

