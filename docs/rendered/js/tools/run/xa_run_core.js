// [Alien pure view (js) | 174 fns, 0 structs | 53 effectful]
// effects: sys-exec=7, io=6
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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

/** Run a child alien-run with the shared BASE command prefix followed by the given arguments. */
// macro
function xarMStRun(base, ...args) {
  return [sym("xar-st-exec"), [sym("append"), base, [sym("list"), ...args]]];
}

/** True when a child run exited 0. */
// macro
function xarMRc0(r) {
  return [sym("fx="), [sym("vec-get-or"), r, 0n, 1n], 0n];
}

/** True when a child run exited 0 and printed exactly OUT on stdout. */
// macro
function xarMOkOut(r, out) {
  return [sym("and"), [sym("fx="), [sym("vec-get-or"), r, 0n, 1n], 0n], [sym("equal"), [sym("vec-get-or"), r, 1n, ""], out]];
}

/** True when a child run failed with a nonzero exit and its stderr mentions SUB. */
// macro
function xarMFailHas(r, sub) {
  return [sym("and"), [sym("not"), [sym("fx="), [sym("vec-get-or"), r, 0n, 0n], 0n]], [sym("xar-str-contains-p"), [sym("vec-get-or"), r, 2n, ""], sub]];
}

/** Run a child alien-run like `xar-m-st-run`, but from working directory DIR (with CDPATH cleared). */
// macro
function xarMStRunIn(dir, base, ...args) {
  return [sym("xar-st-exec"), [sym("append"), [sym("list"), "/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", dir], base, [sym("list"), ...args]]];
}

/** A child run's stdout with one trailing newline stripped (e.g. a `--build-only` binary path). */
// macro
function xarMOut1(r) {
  return [sym("xar-strip-one-nl"), [sym("vec-get-or"), r, 1n, ""]];
}

/** True when every listed child run failed with a nonzero exit and mentions SUB on stderr. */
// macro
function xarMAllFailHas(sub, ...rs) {
  if ((tail(rs) === null)) {
    return [sym("xar-m-fail-has"), head(rs), sub];
  } else {
    return [sym("and"), [sym("xar-m-fail-has"), head(rs), sub], [sym("xar-m-all-fail-has"), sub, ...tail(rs)]];
  }
}

/** Render a child run's exit code (-1 when absent) for failure diagnostics. */
// macro
function xarMRcStr(r) {
  return [sym("str"), [sym("vec-get-or"), r, 0n, -1n]];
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
 * runs GNU `stat -c FMT` or the BSD `stat -f` translation (%a %h %i %Y %Z %s %f %A), `cm_d` applies a directory mode
 * clearing setgid (GNU 5-digit form), `mv_t` replaces a non-directory (`mv -fT` / `mv -fh`), `cp_mode` copies a
 * mode (`chmod --reference`), `os_lnk` admits only the Apple /tmp and /var root symlinks, `sha256_` hashes stdin.
 */
/** @returns {string} */
function xarShPortableFns() {
  return "xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; st() { _sf=$1; shift; if ! xp_bsd; then stat -c \"$_sf\" \"$@\"; return; fi; _so=; _sa=0; while [ -n \"$_sf\" ]; do case $_sf in %a*) _so=\"$_so@%Mp%Lp\"; _sa=1;; %h*) _so=\"$_so%l\";; %i*) _so=\"$_so%i\";; %Y*) _so=\"$_so%m\";; %Z*) _so=\"$_so%c\";; %s*) _so=\"$_so%z\";; %f*) _so=\"$_so%Xp\";; %A*) _so=\"$_so%Sp\";; %?*) _so=\"$_so${_sf%\"${_sf#??}\"}\";; *) _so=\"$_so${_sf%\"${_sf#?}\"}\"; _sf=${_sf#?}; continue;; esac; _sf=${_sf#??}; done; if [ \"$_sa\" = 0 ]; then stat -f \"$_so\" \"$@\"; return; fi; _sr=$(stat -f \"$_so\" \"$@\") || return 1; printf '%s\\n' \"$_sr\" | sed 's/@0*\\([0-7]\\)/\\1/g'; }; cm_d() { chmod -- \"0$1\" \"$2\" 2>/dev/null || chmod -- \"$1\" \"$2\"; }; mv_t() { if xp_bsd; then if [ -d \"$2\" ] && [ ! -L \"$2\" ]; then return 1; fi; mv -fh -- \"$1\" \"$2\"; else mv -fT -- \"$1\" \"$2\"; fi; }; cp_mode() { if xp_bsd; then _cm=$(stat -f %Mp%Lp -- \"$1\") && chmod -- \"$_cm\" \"$2\"; else chmod --reference=\"$1\" -- \"$2\"; fi; }; os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; _ot=$(readlink -- \"$1\" 2>/dev/null) || return 1; case $_ot in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; [ ! -L /private ] && [ -d \"/private$1\" ] && [ ! -L \"/private$1\" ]; }; sha256_() { if xp_bsd; then shasum -a 256; else sha256sum; fi; }; ";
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

/** Return true when `p` is an absolute path without `/.`, `/..`, or `//` components (already canonical if symlink-free). */
// local
/** @param {string} p @returns {boolean} */
function xarAbsCleanP(p) {
  return (
    al_truthy(xarAbsPathP(p))
      ? (
        al_bool((stringFind(p, "//", 0n) < 0n)) &&
        (
          al_bool((stringFind(p, "/./", 0n) < 0n)) &&
          (
            al_bool((stringFind(p, "/../", 0n) < 0n)) &&
            (
              al_bool((!((al_len(p) >= 2n) && al_equal(al_sub(p, al_wrap((al_len(p) - 2n)), al_len(p)), "/.")))) &&
              al_bool((!((al_len(p) >= 3n) && al_equal(al_sub(p, al_wrap((al_len(p) - 3n)), al_len(p)), "/.."))))
            )
          )
        )
      )
      : null
  );
}

/** Return the first regular, executable path from a candidate list, skipping `xar-realpath` when already canonical under `self-dir`. */
/** @param {XarStrList} paths @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {unknown} */
function xarProbeExec(paths, mnts) {
  if ((paths === null)) {
    return null;
  } else {
    const p = head(paths);
    if (((!(p === null)) && (al_len(p) > 0n) && al_truthy(xarExecOkP(p, mnts)))) {
      if ((al_truthy(xarAbsCleanP(p)) && al_truthy(xarRegStatP(xarTryLstat(p))))) {
        return p;
      } else {
        const rp = xarRealpath(p);
        if ((!(rp === null))) {
          return rp;
        } else {
          return p;
        }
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

/** Split a module name like 'sh' into relative directory and filename segments. */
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

/** Pre-validate a module search root once (control chars, symlink-free prefix, and directory check) for repeated DFS lookups. */
// local
/** @param {unknown} root @caps (!fs-ro !try) @returns {XarTagResult} */
function xarPrepModRoot(root) {
  if (((root === null) || (al_len(root) === 0n))) {
    return cons(sym("missing"), null);
  } else if (al_truthy(xarHasBadCtrlP(root))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + root));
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
        return cons(sym("ok"), clean);
      }
    }
  }
}

/** Probe a module under an already-validated search root descriptor without repeating ancestor lstat walks. */
// local
/** @param {XarTagResult} prep @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
function xarProbePreppedRoot(prep, segs) {
  if (al_eq(head(prep), sym("ok"))) {
    return xarProbeModSegsLoop(tail(prep), segs);
  } else {
    return prep;
  }
}

/** Locate an imported module file using pre-validated entry-dir and lib-dir descriptors. */
// local
/** @param {string} modName @param {XarTagResult} entryR @param {XarTagResult} libR @param {string} entryDir @param {unknown} libDir @caps (!fs-ro !try) @returns {XarTagResult} */
function xarFindModFilePrepped(modName, entryR, libR, entryDir, libDir) {
  if ((!al_truthy(xarValidModNameP(modName)))) {
    return cons(sym("err"), ("Security error: invalid module name: " + modName));
  } else {
    const segs = xarSplitModSegs(modName);
    const r1 = xarProbePreppedRoot(entryR, segs);
    if (al_eq(head(r1), sym("ok"))) {
      return r1;
    } else if (al_eq(head(r1), sym("sec"))) {
      return cons(sym("err"), tail(r1));
    } else if ((!(libDir === null))) {
      const r2 = xarProbePreppedRoot(libR, segs);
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

/** Probe a single search root for a module with zero subprocess forks, enforcing symlink-free prefix and leaf checks. */
/** @param {unknown} root @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
function xarProbeOneModRoot(root, segs) {
  return xarProbePreppedRoot(xarPrepModRoot(root), segs);
}

/** Safely probe a module under entry-dir first and optional lib-dir second using zero-fork sys-lstat checks. */
/** @param {string} entryDir @param {unknown} libDir @param {XarStrList} segs @caps (!fs-ro !try) @returns {XarTagResult} */
function xarProbeModRoots(entryDir, libDir, segs) {
  const r1 = xarProbeOneModRoot(entryDir, segs);
  if ((!(al_eq(head(r1), sym("missing"))))) {
    return r1;
  } else if ((!(libDir === null))) {
    return xarProbeOneModRoot(libDir, segs);
  } else {
    return cons(sym("missing"), null);
  }
}

/** Locate an imported module file by probing the script's directory first and --lib-dir second. */
/** @param {string} modName @param {string} entryDir @param {unknown} libDir @caps (!fs-ro !try) @returns {XarTagResult} */
function xarFindModFile(modName, entryDir, libDir) {
  return xarFindModFilePrepped(modName, xarPrepModRoot(entryDir), xarPrepModRoot(libDir), entryDir, libDir);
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

/**
 * Finish one module-body child form whose head ends at HEND: validate it when it is an `(import ...)`, then
 * resume the child scan after it.
 */
// local
/** @param {string} txt @param {bigint} p @param {bigint} hend @param {boolean} isImp @param {bigint} n @param {unknown} curMod @param {XarStrSet} seenImps @param {XarStrList} impsRev */
function xarMScanModForm(txt, p, hend, isImp, n, curMod, seenImps, impsRev) {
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
            return xarMScanModForm(txt, p, hend, al_eq(xarParseOneSym(txt, hp, hend), sym("import")), n, curMod, seenImps, impsRev);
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
          return xarMScanModForm(txt, p, hend, ((al_wrap((hend - hp)) === 6n) ? xarImportAtP(txt, hp, n) : null), n, curMod, seenImps, impsRev);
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

/**
 * Finish one top-level form whose head symbol ends at HEND: validate an `import` head, descend into a
 * `module` body, or skip any other form, then resume the top-level scan after it.
 */
// local
/** @param {string} txt @param {bigint} p @param {bigint} hend @param {unknown} kind @param {bigint} n @param {XarStrSet} inlines @param {XarStrSet} seenImps @param {XarStrList} impsRev */
function xarMScanTopForm(txt, p, hend, kind, n, inlines, seenImps, impsRev) {
  if (al_eq(kind, sym("import"))) {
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
  } else if (al_eq(kind, sym("module"))) {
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
            return xarMScanTopForm(txt, p, hend, xarParseOneSym(txt, hp, hend), n, inlines, seenImps, impsRev);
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
          const kind = (((hlen === 6n) && al_truthy(xarImportAtP(txt, hp, n))) ? sym("import") : (((hlen === 6n) && al_truthy(xarModuleAtP(txt, hp, n))) ? sym("module") : null));
          return xarMScanTopForm(txt, p, hend, kind, n, inlines, seenImps, impsRev);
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

/** Iteratively resolve transitive external (import ...) dependencies using pre-validated search roots. */
// local
/** @param {readonly unknown[]} stack @param {XarStrSet} visiting @param {XarStrList} active @param {XarStrSet} visited @param {bigint} cnt @param {readonly XarVecRes[]} orderedRev @param {string} entryDir @param {unknown} libDir @param {XarTagResult} entryR @param {XarTagResult} libR @caps (!fs-ro !try) @returns {XarResult} */
function xarResolveDfsPrepped(stack, visiting, active, visited, cnt, orderedRev, entryDir, libDir, entryR, libR) {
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
      return xarResolveDfsPrepped(rem, mapDel(visiting, mname), tail(active), mapPut(visited, mname, true), cnt, cons([mname, mpath, mtxt], orderedRev), entryDir, libDir, entryR, libR);
    } else {
      const depth = nth(2n, fr);
      if (visited.has(mname)) {
        return xarResolveDfsPrepped(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir, entryR, libR);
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
        return xarLetErrWith(e(cons(null, e)), (mpath(xarFindModFilePrepped(mname, entryR, libR, entryDir, libDir)))(), xarLetOk(mtxt(xarTryReadFile(mpath))(info(xarScanFileImports(mpath, mtxt))), (() => {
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
            return xarResolveDfsPrepped(st2, mapPut(visiting, mname, true), cons(mname, active), visited, al_wrap((cnt + 1n)), orderedRev, entryDir, libDir, entryR, libR);
          }
        })()));
      }
    }
  }
}

/** Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards. */
/** @param {readonly unknown[]} stack @param {XarStrSet} visiting @param {XarStrList} active @param {XarStrSet} visited @param {bigint} cnt @param {readonly XarVecRes[]} orderedRev @param {string} entryDir @param {unknown} libDir @caps (!fs-ro !try) @returns {XarResult} */
function xarResolveDfsLoop(stack, visiting, active, visited, cnt, orderedRev, entryDir, libDir) {
  return xarResolveDfsPrepped(stack, visiting, active, visited, cnt, orderedRev, entryDir, libDir, xarPrepModRoot(entryDir), xarPrepModRoot(libDir));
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

/** Pre-hash the shared `"script:<len>:<src>\n" + mods` payload once into a 64-hex SHA-256 digest so hint and real keys never hash sources twice. */
// local
/** @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarBuildKeyBodySha(src, mods) {
  return xarSha256Hex(xarBuildKeyBodyBlob(src, mods));
}

/** Compute an untrusted zero-fork speculative hint key reusing a precomputed 64-hex `body-sha`. */
// local
/** @param {XarOpts} opts @param {string} rp1 @param {unknown} st1 @param {string} rp2 @param {unknown} st2 @param {string} bodySha @returns {string} */
function xarComputeHintKeySha(opts, rp1, st1, rp2, st2, bodySha) {
  const fastFp = (rp1 + ":" + al_str(nth(0n, st1)) + ":" + al_str(nth(1n, st1)) + ":" + al_str(nth(2n, st1)) + "\n" + rp2 + ":" + al_str(nth(0n, st2)) + ":" + al_str(nth(1n, st2)) + ":" + al_str(nth(2n, st2)));
  const tier = (al_truthy(al_map_get_or(opts, "o2", null)) ? "O2" : "O1");
  const tc = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? "no-tc" : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? "strict" : "tc"));
  const caps = al_map_get_or(opts, "caps", null);
  const capsK = ((caps === null) ? "-" : ("=" + caps));
  const ccK = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? "1" : "0");
  const fastK = (al_truthy(al_map_get_or(opts, "fast", null)) ? "1" : "0");
  const shakeK = (al_truthy(al_map_get_or(opts, "shake", null)) ? "1" : "0");
  const parts = [
    "alien-run-hint-v2\n",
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
    "body:",
    bodySha,
    "\n"
  ];
  return xarSha256Hex(bytesConcat(parts));
}

/** Compute an untrusted zero-fork speculative hint key to prefetch script-<key> in one combined stat call on warm hits. */
/** @param {XarOpts} opts @param {string} rp1 @param {unknown} st1 @param {string} rp2 @param {unknown} st2 @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods) {
  return xarComputeHintKeySha(opts, rp1, st1, rp2, st2, xarBuildKeyBodySha(src, mods));
}

/** Compute the alien-run-v4 SHA-256 hex cache key reusing a precomputed 64-hex `body-sha` (eliminating duplicate source hashing on warm hits). */
// local
/** @param {XarOpts} opts @param {string} toolFp @param {string} bodySha @returns {string} */
function xarComputeCacheKeySha(opts, toolFp, bodySha) {
  const tier = (al_truthy(al_map_get_or(opts, "o2", null)) ? "O2" : "O1");
  const tc = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? "no-tc" : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? "strict" : "tc"));
  const caps = al_map_get_or(opts, "caps", null);
  const capsK = ((caps === null) ? "-" : ("=" + caps));
  const ccK = (al_truthy(al_map_get_or(opts, "check-contracts", null)) ? "1" : "0");
  const fastK = (al_truthy(al_map_get_or(opts, "fast", null)) ? "1" : "0");
  const shakeK = (al_truthy(al_map_get_or(opts, "shake", null)) ? "1" : "0");
  const parts = [
    "alien-run-v4\n",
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
    "body:",
    bodySha,
    "\n"
  ];
  return xarSha256Hex(bytesConcat(parts));
}

/** Compute the alien-run-v4 SHA-256 hex cache key covering all compilation flags, typecheck mode, tool fingerprint, script, and transitive modules. */
/** @param {XarOpts} opts @param {string} toolFp @param {string} src @param {readonly XarVecRes[]} mods @returns {string} */
function xarComputeCacheKey(opts, toolFp, src, mods) {
  return xarComputeCacheKeySha(opts, toolFp, xarBuildKeyBodySha(src, mods));
}

