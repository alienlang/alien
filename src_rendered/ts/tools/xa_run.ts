// [Alien pure view (ts) | 108 fns, 0 structs | 49 effectful]
// effects: sys-exec=22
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

/** Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early. */
defmacro(xarLetOk, bnds(_rest, body), ((bnds === null) ? ((tail(body) === null) ? head(body) : quasiquote(unquoteSplicing(body))) : (() => {
  const b = head(bnds);
  return quasiquote((() => {
  const res_ = unquote(nth(1n, b));
  if ((head(res_) === null)) {
    return res_;
  } else {
    const unquote: Car<B> = tail(res_);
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
    const unquote: Evar = tail(res_);
    return unquote(ebody);
  } else {
    const unquote: Car<B> = tail(res_);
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
    const unquote: Evar = tail(res_);
    return unquote(ebody);
  } else {
    const unquote: Car<B> = tail(res_);
    return xarLetErrWith(unquote(errSpec), unquote(tail(bnds)), unquoteSplicing(body));
  }
})());
})()));

/** Write non-empty text to stdout without duplicating a trailing newline. */
/** @caps !io */
export function xarWriteStdout(s: unknown): unknown {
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
/** @caps !io */
export function xarPrintErrRaw(s: unknown, n: unknown): unknown {
  if ((al_at(s, -1n) === 10n)) {
    return printErr(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return printErr(s);
  }
}

/** Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise. */
/** @caps (!io !fs-ro) */
export function xarWriteStderr(s: unknown): unknown {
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
/** @caps (!io !fs-ro) */
export function xarForwardIo(out: unknown, err: unknown): unknown {
  xarWriteStdout(out);
  xarWriteStderr(err);
  return null;
}

/** Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes. */
export function xarNormRc(rc: unknown): unknown {
  if ((rc < 0n)) {
    return al_wrap((128n + al_wrap((0n - rc))));
  } else {
    return rc;
  }
}

/** Print an alien-run error line to stderr and return the requested process exit code. */
/** @caps (!io !fs-ro) */
export function xarErr(msg: unknown, code: unknown): unknown {
  xarWriteStderr(("alien-run: error: " + msg + "\n"));
  return code;
}

/** Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte. */
export function xarHexNibble(v: unknown): unknown {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Tail-recursively convert a raw byte string into a lowercase hexadecimal string. */
export function xarBytesToHexLoop(b: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(b, i);
    return xarBytesToHexLoop(b, al_wrap((i + 1n)), n, cons(xarHexNibble((c & 15n)), cons(xarHexNibble(((c >> 4n) & 15n)), acc)));
  }
}

/** Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256. */
export function xarSha256Hex(s: unknown): unknown {
  const raw = sha256(s);
  return xarBytesToHexLoop(raw, 0n, al_len(raw), null);
}

/** Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f'). */
export function xarHexCharP(c: unknown): unknown {
  return ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c >= 97n)) && al_bool((c <= 102n))));
}

/** Tail-recursively verify that every byte of a string is lowercase hexadecimal. */
export function xarHex64Loop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xarHexCharP(al_at(s, i)))) {
    return xarHex64Loop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest. */
export function xarHex64P(s: unknown): unknown {
  return (stringp(s) ? ((al_len(s) === 64n) ? xarHex64Loop(s, 0n, 64n) : null) : null);
}

/** Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags. */
export function xarBadCtrlByteP(cc: unknown): unknown {
  return (al_bool((cc < 32n)) || al_bool((cc === 127n)));
}

/** Tail-recursively scan a string for disallowed ASCII control bytes. */
export function xarHasBadCtrlLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xarBadCtrlByteP(al_at(s, i)))) {
    return true;
  } else {
    return xarHasBadCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a string contains any unsafe control byte. */
export function xarHasBadCtrlP(s: unknown): unknown {
  if ((s === null)) {
    return null;
  } else {
    return xarHasBadCtrlLoop(s, 0n, al_len(s));
  }
}

/** Strip at most one trailing LF byte without altering leading or trailing spaces in filenames. */
export function xarStripOneNl(s: unknown): unknown {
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

/** Tail-recursively check that every byte in a string is an ASCII decimal digit ('0'-'9'). */
export function xarUintStrLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xarUintStrLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Validate that a string is a non-empty unsigned ASCII decimal integer. */
export function xarUintStrP(s: unknown): unknown {
  return (stringp(s) ? ((al_len(s) > 0n) ? xarUintStrLoop(s, 0n, al_len(s)) : null) : null);
}

/** Check whether a byte code is ASCII whitespace (space, tab, LF, CR). */
export function xarWsByteP(cc: unknown): unknown {
  return (al_bool((cc === 32n)) || (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n)))));
}

/** Advance past leading ASCII whitespace to find the first non-blank index. */
export function xarTrimLeft(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return i;
  } else if (al_truthy(xarWsByteP(al_at(s, i)))) {
    return xarTrimLeft(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Retreat past trailing ASCII whitespace to find the trimmed exclusive end index. */
export function xarTrimRight(s: unknown, lo: unknown, hi: unknown): unknown {
  if ((hi <= lo)) {
    return lo;
  } else if (al_truthy(xarWsByteP(al_at(s, al_wrap((hi - 1n)))))) {
    return xarTrimRight(s, lo, al_wrap((hi - 1n)));
  } else {
    return hi;
  }
}

/** Strip leading and trailing ASCII whitespace, returning empty string for nil. */
export function xarTrim(s: unknown): unknown {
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
export function xarLastSlash(s: unknown, i: unknown): unknown {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xarLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Strip trailing slashes from a POSIX path while preserving root "/". */
export function xarStripTrailingSlashes(path: unknown, hi: unknown): unknown {
  if (((hi > 1n) && (al_at(path, al_wrap((hi - 1n))) === 47n))) {
    return xarStripTrailingSlashes(path, al_wrap((hi - 1n)));
  } else {
    return al_sub(path, 0n, hi);
  }
}

/** Return the parent directory portion of a POSIX path. */
export function xarDirname(path: unknown): unknown {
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
export function xarBasename(path: unknown): unknown {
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
export function xarPathJoin(dir: unknown, name: unknown): unknown {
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
export function xarAbsPathP(p: unknown): unknown {
  return (al_bool((!(p === null))) && (al_bool((al_len(p) > 0n)) && al_bool((al_at(p, 0n) === 47n))));
}

/** Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag. */
export function xarExplicitPath(p: unknown): unknown {
  if (((p === null) || (al_len(p) === 0n) || (xarLastSlash(p, al_wrap((al_len(p) - 1n))) >= 0n))) {
    return p;
  } else {
    return ("./" + p);
  }
}

/** Test whether a CLI token begins with '-'. */
export function xarStartsWithDashP(s: unknown): unknown {
  return (al_bool((!(s === null))) && (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 45n))));
}

/** Compare needle bytes against haystack starting at pos. */
export function xarMatchAtLoop(hay: unknown, pos: unknown, needle: unknown, j: unknown, nlen: unknown): unknown {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xarMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Linearly scan haystack positions for the first occurrence of needle. */
export function xarStrFindLoop(hay: unknown, pos: unknown, maxpos: unknown, needle: unknown, nlen: unknown): unknown {
  if ((pos > maxpos)) {
    return -1n;
  } else if (al_truthy(xarMatchAtLoop(hay, pos, needle, 0n, nlen))) {
    return pos;
  } else {
    return xarStrFindLoop(hay, al_wrap((pos + 1n)), maxpos, needle, nlen);
  }
}

/** Return true if needle occurs anywhere inside haystack. */
export function xarStrContainsP(hay: unknown, needle: unknown): unknown {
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

/** Test string list membership by structural equality. */
export function xarStrListContainsP(xs: unknown, target: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), target)) {
    return true;
  } else {
    return xarStrListContainsP(tail(xs), target);
  }
}

/** Format a nanosecond duration as milliseconds rounded to one decimal place. */
export function xarFormatMs(dtNs: unknown): unknown {
  const safeDt = ((dtNs < 0n) ? 0n : dtNs);
  const tenths = al_div((safeDt + 50000n), 100000n);
  const whole = al_div(tenths, 10n);
  const frac = al_mod(tenths, 10n);
  return (String(whole) + "." + String(frac));
}

/** Lowercase the first character of a parse-lisp error message for consistent formatting. */
export function xarLcFirst(msg: unknown): unknown {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Check via sys-stat that a path exists and is a regular file (S_IFREG). */
/** @caps !fs-ro */
export function xarRegularFileP(path: unknown): unknown {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && (al_bool((!(al_truthy(nth(3n, st))))) && al_bool(((nth(2n, st) & 61440n) === 32768n))));
}

/** Check via sys-stat that a path exists and is a directory. */
/** @caps !fs-ro */
export function xarDirP(path: unknown): unknown {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && al_bool((!(nth(3n, st) === null))));
}

/** Check via sys-stat that a non-directory path has at least one execute permission bit. */
/** @caps !fs-ro */
export function xarExecutableP(path: unknown): unknown {
  const st = sysStat(path);
  return (al_bool((!(st === null))) && (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n)))));
}

/** Verify via shell test -x that the current user actually has execute permission on path. */
/** @caps !exec */
export function xarExecOkP(path: unknown): unknown {
  return al_bool((nth(0n, sysExec(["/bin/sh", "-c", "[ -x \"$1\" ]", "_", path], "")) === 0n));
}

/** Walk every prefix component of a path (expanding logical $PWD for relative paths) and return the first symlink found. */
/** @caps !exec */
export function xarPathSymlinkHit(path: unknown): unknown {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xarHasBadCtrlP(path))) {
    return path;
  } else {
    const shCmd = ("PATH=/usr/bin:/bin; p=\"$1\"; " + "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "[ -n \"$p\" ] || exit 0; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " + "done; exit 0");
    const ex = sysExec(["/bin/sh", "-c", shCmd, "_", path], "");
    if ((nth(0n, ex) === 2n)) {
      return nth(1n, ex);
    } else {
      return null;
    }
  }
}

/** Resolve canonical absolute path via readlink -f, stripping only the single trailing newline. */
/** @caps !exec */
export function xarRealpath(path: unknown): unknown {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xarHasBadCtrlP(path)))) {
    return null;
  } else {
    const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f -- \"$1\" 2>/dev/null", "_", path], "");
    const out = xarStripOneNl(nth(1n, ex));
    if (((nth(0n, ex) === 0n) && al_truthy(xarAbsPathP(out)))) {
      return out;
    } else {
      return null;
    }
  }
}

/** Return the canonical absolute path of the running executable via /proc/$PPID/exe, falling back to argv0. */
/** @caps !exec */
export function xarRealSelfExe(argv0: unknown): unknown {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
  const out = xarStripOneNl(nth(1n, ex));
  if (((nth(0n, ex) === 0n) && (al_len(out) > 1n) && al_truthy(xarAbsPathP(out)))) {
    return out;
  } else if (al_truthy(xarAbsPathP(argv0))) {
    return argv0;
  } else {
    return "";
  }
}

/** Return the canonical directory containing the running executable, or "" when unknown. */
/** @caps !exec */
export function xarRealSelfDir(argv0: unknown): unknown {
  const exe = xarRealSelfExe(argv0);
  if (al_truthy(xarAbsPathP(exe))) {
    return xarDirname(exe);
  } else {
    return "";
  }
}

/** Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking. */
/** @caps (!fs-ro !exec) */
export function xarWhich(name: unknown): unknown {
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
export function xarJoinAbsAll(dir: unknown, names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const p = (al_truthy(xarAbsPathP(dir)) ? xarPathJoin(dir, head(names)) : "");
    return xarJoinAbsAll(dir, tail(names), cons(p, acc));
  }
}

/** Return the first regular, executable path from a candidate list, canonicalizing relative hits. */
/** @caps (!fs-ro !exec) */
export function xarProbeExec(paths: unknown): unknown {
  if ((paths === null)) {
    return null;
  } else {
    const p = head(paths);
    if (((!(p === null)) && (al_len(p) > 0n) && al_truthy(xarRegularFileP(p)) && al_truthy(xarExecutableP(p)) && al_truthy(xarExecOkP(p)))) {
      const rp = xarRealpath(p);
      if ((!(rp === null))) {
        return rp;
      } else {
        return p;
      }
    } else {
      return xarProbeExec(tail(paths));
    }
  }
}

/** Search candidate binary names on trusted PATH and return the first hit. */
/** @caps (!fs-ro !exec) */
export function xarWhichFirst(names: unknown): unknown {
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

/** Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH). */
/** @caps (!fs-ro !exec) */
export function xarResolveTool(explicit: unknown, selfDir: unknown, names: unknown, relFallbacks: unknown, label: unknown, flag: unknown): unknown {
  if ((!(explicit === null))) {
    if (((al_len(explicit) === 0n) || al_truthy(xarHasBadCtrlP(explicit)))) {
      return cons(null, (label + " binary path is invalid"));
    } else {
      const ep = xarExplicitPath(explicit);
      if ((!al_truthy(xarRegularFileP(ep)))) {
        return cons(null, (label + " binary not found: " + explicit));
      } else if ((!(al_truthy(xarExecutableP(ep)) && al_truthy(xarExecOkP(ep))))) {
        return cons(null, (label + " binary is not executable: " + explicit));
      } else {
        return cons(true, ep);
      }
    }
  } else {
    const sib = xarProbeExec(xarJoinAbsAll(selfDir, names, null));
    if ((!(sib === null))) {
      return cons(true, sib);
    } else {
      const rel = xarProbeExec(relFallbacks);
      if ((!(rel === null))) {
        return cons(true, rel);
      } else {
        const wh = xarWhichFirst(names);
        if ((!(wh === null))) {
          return cons(true, wh);
        } else {
          return cons(null, ("no native " + head(names) + " found (pass " + flag + " <path> or run 'make all')"));
        }
      }
    }
  }
}

/** Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers. */
/** @caps (!fs-ro !exec) */
export function xarDetectRepoRoot(selfDir: unknown, cliPath: unknown): unknown {
  const selfParent = ((al_truthy(xarAbsPathP(selfDir)) && al_equal(xarBasename(selfDir), "build")) ? xarDirname(selfDir) : null);
  const cliDir = (al_truthy(xarAbsPathP(cliPath)) ? xarDirname(cliPath) : "");
  const cliParent = ((al_truthy(xarAbsPathP(cliDir)) && al_equal(xarBasename(cliDir), "build")) ? xarDirname(cliDir) : null);
  if (((!(selfParent === null)) && al_truthy(xarDirP(selfParent)))) {
    return selfParent;
  } else if (((!(cliParent === null)) && al_truthy(xarDirP(cliParent)))) {
    return cliParent;
  } else {
    const cwd = xarRealpath(".");
    if (((!(cwd === null)) && (al_truthy(xarRegularFileP(xarPathJoin(cwd, "src/xa_compiler_all.aln"))) || al_truthy(xarRegularFileP(xarPathJoin(cwd, "lib/macros.aln")))))) {
      return cwd;
    } else {
      return null;
    }
  }
}

/** Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free. */
/** @caps (!fs-ro !exec) */
export function xarResolveLibDir(explicit: unknown, repoRoot: unknown): unknown {
  if ((!(explicit === null))) {
    if (((al_len(explicit) === 0n) || al_truthy(xarHasBadCtrlP(explicit)))) {
      return cons(null, ("--lib-dir is invalid: " + explicit));
    } else {
      const shit = xarPathSymlinkHit(explicit);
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
    if ((al_truthy(xarDirP(cand)) && (xarPathSymlinkHit(cand) === null))) {
      return cons(true, cand);
    } else {
      return cons(true, null);
    }
  }
}

/** Create a mode-0700 private temporary directory under $TMPDIR or /tmp. */
/** @caps !exec */
export function xarMktempDir(pfx: unknown): unknown {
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
/** @caps !exec */
export function xarMktempDirIn(parent: unknown, pfx: unknown): unknown {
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
/** @caps !exec */
export function xarRmTempDir(dir: unknown): unknown {
  if (((!(dir === null)) && (al_len(dir) > 0n))) {
    const _ = sysExec(["rm", "-rf", "--", dir], "");
    return null;
  } else {
    return null;
  }
}

/** Compute stable stat fingerprints (dev:ino:size:mtime:ctime) for compiler and CLI binaries. */
/** @caps !exec */
export function xarStatFingerprint(compiler: unknown, cli: unknown): unknown {
  const shCmd = ("PATH=/usr/bin:/bin; " + "a=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$1\" 2>/dev/null) || exit 1; " + "b=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$2\" 2>/dev/null) || exit 1; " + "printf '%s\\n%s' \"$a\" \"$b\"");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", compiler, cli], "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  if (((rc === 0n) && (al_len(out) > 0n))) {
    return cons(true, out);
  } else {
    return cons(null, "failed to stat compiler/CLI binaries for cache fingerprint");
  }
}

/** Parse Alien source via builtin parse-lisp under xa-try, normalizing errors to (nil . msg). */
/** @caps !try */
export function xarParseLisp(src: unknown): unknown {
  const r = xaTry((() => {
  return parseLisp(src);
}));
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, al_at(r, 1n));
  } else {
    return cons(null, xarLcFirst(al_at(r, 1n)));
  }
}

/** Fold an ASCII uppercase byte (A-Z) to lowercase (a-z). */
export function xarAsciiTolower(c: unknown): unknown {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Test whether the 6 bytes at index i spell 'import' case-insensitively. */
export function xarImportAtP(s: unknown, i: unknown, n: unknown): unknown {
  return (al_bool((al_wrap((i + 6n)) <= n)) && (al_bool((xarAsciiTolower(al_at(s, i)) === 105n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 1n)))) === 109n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 2n)))) === 112n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 3n)))) === 111n)) && (al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 4n)))) === 114n)) && al_bool((xarAsciiTolower(al_at(s, al_wrap((i + 5n)))) === 116n))))))));
}

/** Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing. */
export function xarMayHaveImportLoop(s: unknown, i: unknown, n: unknown): unknown {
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
export function xarMayHaveImportP(s: unknown): unknown {
  if ((s === null)) {
    return null;
  } else {
    return xarMayHaveImportLoop(s, 0n, al_len(s));
  }
}

/** Check whether a byte is a valid leading character of a module segment (letter or underscore). */
export function xarModSegStartP(c: unknown): unknown {
  return ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n))));
}

/** Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen). */
export function xarModSegCharP(c: unknown): unknown {
  return al_or(xarModSegStartP(c), () => ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || al_bool((c === 45n))));
}

/** Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset). */
export function xarValidModNameLoop(s: unknown, i: unknown, n: unknown, segLen: unknown, segCnt: unknown): unknown {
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
export function xarValidModNameP(name: unknown): unknown {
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
export function xarSplitModSegsLoop(s: unknown, i: unknown, n: unknown, start: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(cons(al_sub(s, start, n), acc));
  } else if ((al_at(s, i) === 46n)) {
    return xarSplitModSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(al_sub(s, start, i), acc));
  } else {
    return xarSplitModSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a module name like 'exp.sh' into relative directory and filename segments. */
export function xarSplitModSegs(name: unknown): unknown {
  return xarSplitModSegsLoop(name, 0n, al_len(name), 0n, null);
}

/** Convert module path segments into shell arguments, appending '.aln' to the leaf filename. */
export function xarModProbeArgsLoop(segs: unknown, acc: unknown): unknown {
  if ((segs === null)) {
    return reverse(acc);
  } else if ((tail(segs) === null)) {
    return reverse(cons((head(segs) + ".aln"), acc));
  } else {
    return xarModProbeArgsLoop(tail(segs), cons(head(segs), acc));
  }
}

/** Safely probe a module under entry-dir first and optional lib-dir second in one symlink-safe shell check. */
/** @caps !exec */
export function xarProbeModRoots(entryDir: unknown, libDir: unknown, segs: unknown): unknown {
  if (al_truthy(xarHasBadCtrlP(entryDir))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + entryDir));
  } else if (((!(libDir === null)) && al_truthy(xarHasBadCtrlP(libDir)))) {
    return cons(sym("sec"), ("Security error: invalid search root: " + libDir));
  } else {
    const shCmd = ("PATH=/usr/bin:/bin; r1=\"$1\"; r2=\"$2\"; shift 2; " + "probe_one() { " + "r=\"$1\"; shift; " + "while [ \"${#r}\" -gt 1 ]; do case \"$r\" in */) r=\"${r%/}\";; *) break;; esac; done; " + "[ -n \"$r\" ] || return 1; " + "p=\"$r\"; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "done; " + "cur=\"$r\"; if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " + "while [ \"$#\" -gt 1 ]; do " + "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; " + "shift; done; " + "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; " + "if [ ! -e \"$cur\" ]; then return 1; fi; " + "if [ ! -f \"$cur\" ]; then printf '%s' \"$cur\"; return 3; fi; " + "printf '%s' \"$cur\"; return 0; }; " + "probe_one \"$r1\" \"$@\"; rc=$?; " + "if [ \"$rc\" -ne 1 ]; then exit \"$rc\"; fi; " + "if [ -n \"$r2\" ]; then probe_one \"$r2\" \"$@\"; exit $?; fi; " + "exit 1");
    const args = xarModProbeArgsLoop(segs, null);
    const cmd = append(["/bin/sh", "-c", shCmd, "_", entryDir, ((libDir === null) ? "" : libDir)], args);
    const ex = sysExec(cmd, "");
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    if ((rc === 0n)) {
      return cons(sym("ok"), out);
    } else if ((rc === 2n)) {
      return cons(sym("sec"), ("Security error: refusing symlinked module path: " + out));
    } else if ((rc === 3n)) {
      return cons(sym("sec"), ("Security error: module path is not a regular file: " + out));
    } else {
      return cons(sym("missing"), null);
    }
  }
}

/** Locate an imported module file by probing the script's directory first and --lib-dir second. */
/** @caps !exec */
export function xarFindModFile(modName: unknown, entryDir: unknown, libDir: unknown): unknown {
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
export function xarFormatBadModArg(arg: unknown): unknown {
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
export function xarCheckImportForm(form: unknown, curMod: unknown, seenImps: unknown, impsRev: unknown): unknown {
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
export function xarScanModChildren(forms: unknown, curMod: unknown, seenImps: unknown, impsRev: unknown): unknown {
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
export function xarScanAstModsLoop(forms: unknown, inlines: unknown, seenImps: unknown, impsRev: unknown): unknown {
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
export function xarScanAstModsImports(forms: unknown): unknown {
  return xarScanAstModsLoop(forms, new Map(), new Map(), null);
}

/** Filter out inline-defined modules from an import list so only external file dependencies remain. */
export function xarFilterExtImportsLoop(imps: unknown, inlines: unknown, acc: unknown): unknown {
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
export function xarFormatCycleLoop(active: unknown, target: unknown, acc: unknown): unknown {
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
export function xarPushVisitFrames(imps: unknown, depth: unknown, stack: unknown): unknown {
  if ((imps === null)) {
    return stack;
  } else {
    return xarPushVisitFrames(tail(imps), depth, cons([sym("visit"), head(imps), depth], stack));
  }
}

/** Parse an Alien source file and extract its inline module names and import list. */
/** @caps !try */
export function xarScanFileImports(path: unknown, txt: unknown): unknown {
  return xarLetOkWith(e(cons(null, ("parse error in " + path + ": " + e))), forms(xarParseLisp(txt))(), xarScanAstModsImports(forms));
}

/** Safely read a file under xa-try, converting runtime I/O errors into (nil . msg). */
/** @caps (!fs-ro !try) */
export function xarTryReadFile(path: unknown): unknown {
  const r = xaTry((() => {
  return readFile(path);
}));
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, al_at(r, 1n));
  } else {
    return cons(null, ("cannot read " + path + ": " + (stringp(al_at(r, 1n)) ? al_at(r, 1n) : formatSexp(al_at(r, 1n)))));
  }
}

/** Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards. */
/** @caps (!fs-ro !exec !try) */
export function xarResolveDfsLoop(stack: unknown, visiting: unknown, active: unknown, visited: unknown, cnt: unknown, orderedRev: unknown, entryDir: unknown, libDir: unknown): unknown {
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
  const inlines = al_at(info, 0n);
  const imps = al_at(info, 1n);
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
/** @caps (!fs-ro !exec !try) */
export function xarCollectScriptDeps(scriptPath: unknown, libDir: unknown): unknown {
  return xarLetOk(src(xarTryReadFile(scriptPath))(), ((!al_truthy(xarMayHaveImportP(src))) ? cons(true, [src, null]) : xarLetOk((info(xarScanFileImports(scriptPath, src)))(), (() => {
  const inlines = al_at(info, 0n);
  const imps = al_at(info, 1n);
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
export function xarKeyAppendMods(mods: unknown, acc: unknown): unknown {
  if ((mods === null)) {
    return reverse(acc);
  } else {
    const m = head(mods);
    const mname = al_at(m, 0n);
    const mtxt = al_at(m, 2n);
    const entry = bytesConcat(["mod:", String(al_len(mname)), ":", mname, ":", String(al_len(mtxt)), ":", mtxt, "\n"]);
    return xarKeyAppendMods(tail(mods), cons(entry, acc));
  }
}

/** Compute the single SHA-256 hex cache key covering version tag, optimization tier, tool fingerprint, script, and transitive modules. */
export function xarComputeCacheKey(o2: unknown, toolFp: unknown, src: unknown, mods: unknown): unknown {
  const tier = (al_truthy(o2) ? "O2" : "O1");
  const hdr = ["alien-run-v1\n", "tier:", String(al_len(tier)), ":", tier, "\n", "tools:", String(al_len(toolFp)), ":", toolFp, "\n", "script:", String(al_len(src)), ":", src, "\n"];
  const parts = append(hdr, xarKeyAppendMods(mods, null));
  return xarSha256Hex(bytesConcat(parts));
}

/** Validate or create a mode-0700 user-owned non-symlink cache directory and return its canonical path. */
/** @caps !exec */
export function xarEnsureCacheDir(dir: unknown): unknown {
  if (((dir === null) || (al_len(dir) === 0n) || al_truthy(xarHasBadCtrlP(dir)))) {
    return cons(null, "invalid cache directory path");
  } else {
    const shCmd = ("PATH=/usr/bin:/bin; d=\"$1\"; " + "p=\"$d\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "[ -n \"$seg\" ] || continue; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; " + "done; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "me=$(id -u) || exit 1; " + "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; " + "fi; " + "me=$(id -u) || exit 1; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "readlink -f -- \"$d\"");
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
}

/** Read $ALIEN_SCRIPT_CACHE from the process environment, returning "" when unset. */
/** @caps !exec */
export function xarGetEnvCache(): unknown {
  const ex = sysExec(["/bin/sh", "-c", "printf %s \"${ALIEN_SCRIPT_CACHE:-}\""], "");
  if ((nth(0n, ex) === 0n)) {
    return nth(1n, ex);
  } else {
    return "";
  }
}

/** Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid>. */
/** @caps !exec */
export function xarDefaultTmpCache(): unknown {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""], "");
  const out = nth(1n, ex);
  if (((nth(0n, ex) === 0n) && (al_len(out) > 0n))) {
    return cons(true, out);
  } else {
    return cons(null, "failed to determine default temporary cache directory");
  }
}

/** Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR. */
/** @caps !exec */
export function xarResolveCacheDir(explicit: unknown, repoRoot: unknown): unknown {
  if ((!(explicit === null))) {
    return xarEnsureCacheDir(explicit);
  } else {
    const envC = xarGetEnvCache();
    if ((al_len(envC) > 0n)) {
      return xarEnsureCacheDir(envC);
    } else if ((!(repoRoot === null))) {
      const repoC = xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts");
      const r = xarEnsureCacheDir(repoC);
      if (al_truthy(head(r))) {
        return r;
      } else if (al_truthy(xarStrContainsP(tail(r), "Security error"))) {
        return r;
      } else {
        return xarLetOk(tmpC(xarDefaultTmpCache())(), xarEnsureCacheDir(tmpC));
      }
    } else {
      return xarLetOk(tmpC(xarDefaultTmpCache())(), xarEnsureCacheDir(tmpC));
    }
  }
}

/** Verify an existing cached binary and its .sha256 sidecar (ownership, non-symlink, executable, exact SHA-256 match). */
/** @caps (!fs-ro !exec !try) */
export function xarCacheCheck(cacheDir: unknown, key: unknown): unknown {
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const shCmd = ("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u' -- \"$2\" 2>/dev/null)\" = \"$me\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u' -- \"$3\" 2>/dev/null)\" = \"$me\" ] || exit 1; exit 0");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", cacheDir, entry, sidecar], "");
  if ((!(nth(0n, ex) === 0n))) {
    return null;
  } else {
    const sr = xarTryReadFile(sidecar);
    if ((head(sr) === null)) {
      return null;
    } else {
      const want = xarTrim(tail(sr));
      if ((!al_truthy(xarHex64P(want)))) {
        return null;
      } else {
        const br = xarTryReadFile(entry);
        if ((head(br) === null)) {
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

/** Build the argv list for invoking the alien CLI to compile a script to an ELF binary. */
export function xarBuildAlienCmd(cli: unknown, compiler: unknown, libDir: unknown, o2: unknown, scriptPath: unknown, outBin: unknown): unknown {
  const p0 = [cli, "--compiler", compiler];
  const p1 = ((!(libDir === null)) ? append(p0, ["--lib-dir", libDir]) : p0);
  const p2 = (al_truthy(o2) ? append(p1, ["-O2"]) : p1);
  const safeScript = ((al_truthy(xarStartsWithDashP(scriptPath)) && (xarLastSlash(scriptPath, al_wrap((al_len(scriptPath) - 1n))) < 0n)) ? ("./" + scriptPath) : scriptPath);
  return append(p2, ["--file", safeScript, "--bin", outBin]);
}

/** Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err). */
/** @caps !exec */
export function xarCompileToBin(cli: unknown, compiler: unknown, libDir: unknown, o2: unknown, scriptPath: unknown, outBin: unknown): unknown {
  const cmd = xarBuildAlienCmd(cli, compiler, libDir, o2, scriptPath, outBin);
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

/** Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary. */
/** @caps (!fs !exec !try) */
export function xarCacheCompileStore(cacheDir: unknown, key: unknown, cli: unknown, compiler: unknown, libDir: unknown, o2: unknown, scriptPath: unknown): unknown {
  return xarLetOkWith(e([sym("sys-err"), e]), (stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(), (() => {
  const stagedBin = xarPathJoin(stageDir, "script");
  const stagedSha = xarPathJoin(stageDir, "script.sha256");
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const cres = xarCompileToBin(cli, compiler, libDir, o2, scriptPath, stagedBin);
  if ((!(al_eq(al_at(cres, 0n), sym("ok"))))) {
    xarRmTempDir(stageDir);
    return cres;
  } else if ((!al_truthy(xarRegularFileP(stagedBin)))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "compiler succeeded but produced no binary"];
  } else {
    const chm = sysExec(["chmod", "00755", "--", stagedBin], "");
    if ((!(nth(0n, chm) === 0n))) {
      xarRmTempDir(stageDir);
      return [sym("sys-err"), "failed to chmod 755 staged script binary"];
    } else {
      const br = xarTryReadFile(stagedBin);
      if ((head(br) === null)) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), tail(br)];
      } else {
        const bsha = xarSha256Hex(tail(br));
        const wr = xaTry((() => {
  return bytesWriteFile((bsha + "\n"), stagedSha, 384n);
}));
        if ((!(al_eq(al_at(wr, 0n), sym("ok"))))) {
          xarRmTempDir(stageDir);
          return [sym("sys-err"), "failed to write cache sha256 sidecar"];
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
  }
})());
}

/** Execute a compiled script binary with verbatim forwarded arguments and relay stdout/stderr and exit code. */
/** @caps (!io !fs-ro !exec) */
export function xarRunCompiled(binPath: unknown, scriptArgs: unknown): unknown {
  const ex = sysExec(cons(binPath, scriptArgs), "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  xarForwardIo(out, err);
  return xarNormRc(rc);
}

/** Emit compiler diagnostics on failed script compilation and return its normalized exit code. */
/** @caps (!io !fs-ro) */
export function xarReportCompileFail(cres: unknown): unknown {
  const rc = al_at(cres, 1n);
  const out = al_at(cres, 2n);
  const err = al_at(cres, 3n);
  xarForwardIo(out, err);
  if ((rc === 0n)) {
    return 1n;
  } else {
    return rc;
  }
}

/** Execute a script in --no-cache mode inside a private temp directory that is always removed after execution. */
/** @caps (!io !fs !exec !try) */
export function xarRunNoCache(opts: unknown, cli: unknown, compiler: unknown, libDir: unknown): unknown {
  const scriptPath = opts.get("script");
  const scriptArgs = opts.get("script-args");
  const o2 = opts.get("o2");
  return xarLetOkWith(e(xarErr(e, 1n)), tmpDir(xarMktempDir("alien-run"))(), (() => {
  const tmpBin = xarPathJoin(tmpDir, "script");
  const cres = xarCompileToBin(cli, compiler, libDir, o2, scriptPath, tmpBin);
  if ((!(al_eq(al_at(cres, 0n), sym("ok"))))) {
    xarRmTempDir(tmpDir);
    return xarReportCompileFail(cres);
  } else {
    const rc = xarRunCompiled(tmpBin, scriptArgs);
    xarRmTempDir(tmpDir);
    return rc;
  }
})());
}

/** Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it. */
/** @caps (!io !fs !exec !try) */
export function xarRunCached(opts: unknown, cli: unknown, compiler: unknown, libDir: unknown, repoRoot: unknown): unknown {
  const scriptPath = opts.get("script");
  const scriptArgs = opts.get("script-args");
  const o2 = opts.get("o2");
  const buildOnly = opts.get("build-only");
  return xarLetOkWith(e(xarErr(e, 1n)), (cacheDir(xarResolveCacheDir(opts.get("cache-dir"), repoRoot)))(deps(xarCollectScriptDeps(scriptPath, libDir)), toolFp(xarStatFingerprint(compiler, cli))), (() => {
  const src = al_at(deps, 0n);
  const mods = al_at(deps, 1n);
  const key = xarComputeCacheKey(o2, toolFp, src, mods);
  const hit = xarCacheCheck(cacheDir, key);
  if ((!(hit === null))) {
    const binPath = tail(hit);
    if (al_truthy(buildOnly)) {
      print(binPath);
      return 0n;
    } else {
      return xarRunCompiled(binPath, scriptArgs);
    }
  } else {
    const sres = xarCacheCompileStore(cacheDir, key, cli, compiler, libDir, o2, scriptPath);
    if (al_eq(al_at(sres, 0n), sym("ok"))) {
      const binPath = al_at(sres, 1n);
      if (al_truthy(buildOnly)) {
        print(binPath);
        return 0n;
      } else {
        return xarRunCompiled(binPath, scriptArgs);
      }
    } else if (al_eq(al_at(sres, 0n), sym("err"))) {
      return xarReportCompileFail(sres);
    } else {
      return xarErr(al_at(sres, 1n), 1n);
    }
  }
})());
}

/** Print alien-run usage and option reference to stdout. */
/** @caps !io */
export function xarPrintHelp(): unknown {
  print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
  print("Options:");
  print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)");
  print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)");
  print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)");
  print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
  print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
  print("  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)");
  print("  -O2, --o2             Compile script with -O2 optimization");
  print("  --self-test           Run built-in self-test suite");
  print("  -h, --help            Print usage and exit 0");
  return 0n;
}

/** Initialize the default CLI option map. */
export function xarDefaultOpts(): unknown {
  return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "lib-dir", null), "compiler", null), "cli", null), "cache-dir", null), "build-only", null), "no-cache", null), "o2", null), "self-test", null), "help", null), "gc-size", null), "script", null);
}

/** Consume a required string value for flag and continue parsing alien-run options. */
export function xarTakeOpt(flag: unknown, rest: unknown, opts: unknown, key: unknown): unknown {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xarParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim. */
export function xarParseArgsLoop(args: unknown, opts: unknown): unknown {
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
    } else if ((al_equal(a, "-O2") || al_equal(a, "--o2") || al_equal(a, "--O2"))) {
      return xarParseArgsLoop(rest, mapPut(opts, "o2", true));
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
/** @caps !io */
export function xarStRecord(ok: unknown, name: unknown, detail: unknown, st: unknown): unknown {
  const passed = al_at(st, 0n);
  const failed = al_at(st, 1n);
  if (al_truthy(ok)) {
    print(("[PASS] " + name + ((al_len(detail) > 0n) ? (" (" + detail + ")") : "")));
    return [al_wrap((passed + 1n)), failed];
  } else {
    print(("[FAIL] " + name + ((al_len(detail) > 0n) ? (": " + detail) : "")));
    return [passed, al_wrap((failed + 1n))];
  }
}

/** Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched. */
/** @caps !exec */
export function xarStInodeStamp(path: unknown): unknown {
  const ex = sysExec(["/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path], "");
  const out = xarTrim(nth(1n, ex));
  if ((nth(0n, ex) === 0n)) {
    return out;
  } else {
    return "";
  }
}

/** Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind). */
/** @caps !fs-ro */
export function xarStDirEntryCount(dir: unknown): unknown {
  const xs = sysReaddir(dir);
  return xarStCountRealEntries(xs, 0n);
}

/** Tail-recursively count directory entries excluding "." and "..". */
export function xarStCountRealEntries(xs: unknown, acc: unknown): unknown {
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

/** Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size. */
export function xarStBaseCmd(selfExe: unknown, cli: unknown, compiler: unknown, gcSize: unknown): unknown {
  if ((!(gcSize === null))) {
    return [selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler];
  } else {
    return [selfExe, "--cli", cli, "--compiler", compiler];
  }
}

/** Run a child alien-run invocation and return #(rc out err elapsed-ns). */
/** @caps (!io !exec) */
export function xarStExec(cmd: unknown): unknown {
  const t0 = sysTimeNs();
  const ex = sysExec(cmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation. */
/** @caps (!io !exec) */
export function xarStExecTmpdir(tmpdir: unknown, cmd: unknown): unknown {
  const shCmd = append(["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd);
  const t0 = sysTimeNs();
  const ex = sysExec(shCmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Execute the 9-check built-in self-test suite in an isolated temporary workspace. */
/** @caps (!io !fs !exec !try) */
export function xarRunSelfTest(opts: unknown, selfExe: unknown, selfDir: unknown): unknown {
  return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(opts.get("cli"), selfDir, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xarResolveTool(opts.get("compiler"), selfDir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler")), work(xarMktempDir("alien-run-selftest"))), (() => {
  const gcSize = opts.get("gc-size");
  const base = xarStBaseCmd(selfExe, cli, compiler, gcSize);
  const libDir = xarPathJoin(work, "lib");
  const subDir = xarPathJoin(libDir, "sub");
  const cacheDir = xarPathJoin(work, "cache");
  const tmpRoot = xarPathJoin(work, "tmproot");
  const realSymTgt = xarPathJoin(work, "real_cache");
  const symCache = xarPathJoin(work, "sym_cache");
  const modLeaf = xarPathJoin(subDir, "leaf.aln");
  const modWrap = xarPathJoin(libDir, "wrap.aln");
  const appScript = xarPathJoin(work, "app.aln");
  const argsScript = xarPathJoin(work, "args.aln");
  const exitScript = xarPathJoin(work, "exit_code.aln");
  sysMkdir(libDir);
  sysMkdir(subDir);
  sysMkdir(tmpRoot);
  sysMkdir(realSymTgt);
  sysExec(["ln", "-s", realSymTgt, symCache], "");
  writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
  writeFile(modWrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n");
  writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n");
  writeFile(argsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
  writeFile(exitScript, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n");
  const cmdApp = append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, appScript]);
  const r1 = xarStExec(cmdApp);
  const b1 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin1 = xarTrim(al_at(b1, 1n));
  const stamp1 = xarStInodeStamp(bin1);
  const ok1 = ((al_at(r1, 0n) === 0n) ? (al_equal(al_at(r1, 1n), "val=15\n") ? ((al_at(b1, 0n) === 0n) ? (al_truthy(xarRegularFileP(bin1)) ? xarRegularFileP((bin1 + ".sha256")) : null) : null) : null) : null);
  const st1 = xarStRecord(ok1, "1. cold compile + transitive --lib-dir import", ("cold=" + xarFormatMs(al_at(r1, 3n)) + "ms"), [0n, 0n]);
  const r2 = xarStExec(cmdApp);
  const stamp2 = xarStInodeStamp(bin1);
  const ok2 = (al_bool((al_at(r2, 0n) === 0n)) && (al_equal(al_at(r2, 1n), "val=15\n") && (al_bool((al_len(stamp1) > 0n)) && (al_equal(stamp1, stamp2) && al_bool((al_at(r2, 3n) < al_at(r1, 3n)))))));
  const st2 = xarStRecord(ok2, "2. warm cache hit (reused + faster)", ("warm=" + xarFormatMs(al_at(r2, 3n)) + "ms vs cold=" + xarFormatMs(al_at(r1, 3n)) + "ms"), st1);
  writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n");
  const r3 = xarStExec(cmdApp);
  const b3 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin3 = xarTrim(al_at(b3, 1n));
  const ok3 = (al_bool((al_at(r3, 0n) === 0n)) && (al_equal(al_at(r3, 1n), "val2=15\n") && al_bool((!(al_equal(bin3, bin1))))));
  const st3 = xarStRecord(ok3, "3. cache invalidation on script change", (al_truthy(ok3) ? "new cache key" : ("out=" + al_at(r3, 1n))), st2);
  writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
  const r4 = xarStExec(cmdApp);
  const b4 = xarStExec(append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript]));
  const bin4 = xarTrim(al_at(b4, 1n));
  const ok4 = (al_bool((al_at(r4, 0n) === 0n)) && (al_equal(al_at(r4, 1n), "val2=42\n") && al_bool((!(al_equal(bin4, bin3))))));
  const st4 = xarStRecord(ok4, "4. cache invalidation on transitive module change", (al_truthy(ok4) ? "new cache key" : ("out=" + al_at(r4, 1n))), st3);
  const r5a = xarStExec(append(base, ["--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4"]));
  const r5b = xarStExec(append(base, ["--cache-dir", cacheDir, "--", argsScript, "--help"]));
  const ok5 = (al_bool((al_at(r5a, 0n) === 0n)) && (al_equal(al_at(r5a, 1n), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") && (al_bool((al_at(r5b, 0n) === 0n)) && al_equal(al_at(r5b, 1n), "(\"--help\")\n"))));
  const st5 = xarStRecord(ok5, "5. verbatim argument forwarding (--help/--unknown/--)", (al_truthy(ok5) ? "forwarded exact" : ("out=" + al_at(r5a, 1n))), st4);
  const e0 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "0"]));
  const e1 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "1"]));
  const e2 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "2"]));
  const e42 = xarStExec(append(base, ["--cache-dir", cacheDir, exitScript, "42"]));
  const ok6 = (al_bool((al_at(e0, 0n) === 0n)) && (al_bool((al_at(e1, 0n) === 1n)) && (al_bool((al_at(e2, 0n) === 2n)) && al_bool((al_at(e42, 0n) === 42n)))));
  const st6 = xarStRecord(ok6, "6. exact exit code propagation (0, 1, 2, 42)", (String(al_at(e0, 0n)) + "," + String(al_at(e1, 0n)) + "," + String(al_at(e2, 0n)) + "," + String(al_at(e42, 0n))), st5);
  const b7 = xarStExec(append(base, ["--cache-dir", cacheDir, "--build-only", argsScript]));
  const bin7 = xarStripOneNl(al_at(b7, 1n));
  const d7 = (((al_at(b7, 0n) === 0n) && al_truthy(xarAbsPathP(bin7)) && al_truthy(xarExecutableP(bin7))) ? xarStExec([bin7, "direct", "--ok"]) : [1n, "", ""]);
  const bad7 = xarStExec(append(base, ["--build-only", "--no-cache", argsScript]));
  const ok7 = (al_bool((al_at(b7, 0n) === 0n)) && (al_bool((al_at(d7, 0n) === 0n)) && (al_equal(al_at(d7, 1n), "(\"direct\" \"--ok\")\n") && al_bool((al_at(bad7, 0n) === 2n)))));
  const st7 = xarStRecord(ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", (al_truthy(ok7) ? "verified" : ("rc=" + String(al_at(b7, 0n)) + "/" + String(al_at(d7, 0n)) + "/" + String(al_at(bad7, 0n)))), st6);
  const r8a = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", argsScript, "nocache"]));
  const left8a = xarStDirEntryCount(tmpRoot);
  const r8b = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", exitScript, "42"]));
  const left8b = xarStDirEntryCount(tmpRoot);
  const ok8 = (al_bool((al_at(r8a, 0n) === 0n)) && (al_equal(al_at(r8a, 1n), "(\"nocache\")\n") && (al_bool((left8a === 0n)) && (al_bool((al_at(r8b, 0n) === 42n)) && al_bool((left8b === 0n))))));
  const st8 = xarStRecord(ok8, "8. --no-cache temp directory cleanup", ("leftover=" + String(left8a) + "," + String(left8b)), st7);
  const r9a = xarStExec(append(base, ["--cache-dir", symCache, argsScript]));
  const r9b = xarStExec(append(base, ["--cache-dir", (symCache + " "), argsScript]));
  const r9c = xarStExec(append(["/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symCache], base, ["--cache-dir", "relcache", argsScript]));
  const sgidParent = xarPathJoin(work, "sgid_parent");
  const _sg1 = sysMkdir(sgidParent);
  const _sg2 = sysExec(["chmod", "2755", "--", sgidParent], "");
  const r9d = xarStExec(append(base, ["--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok"]));
  const tgtCnt = xarStDirEntryCount(realSymTgt);
  const ok9 = ((!(al_at(r9a, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_at(r9a, 2n), "symlink")) ? ((al_at(r9b, 0n) === 0n) ? ((tgtCnt === 0n) ? ((!(al_at(r9c, 0n) === 0n)) ? (al_truthy(xarStrContainsP(al_at(r9c, 2n), "symlink")) ? (al_bool((al_at(r9d, 0n) === 0n)) && al_equal(al_at(r9d, 1n), "(\"sgid-ok\")\n")) : null) : null) : null) : null) : null) : null);
  const st9 = xarStRecord(ok9, "9. cache security guards (symlink/trailing-space/symlink-cwd/setgid)", ("rc=" + String(al_at(r9a, 0n)) + "/" + String(al_at(r9c, 0n)) + ", target-entries=" + String(tgtCnt)), st8);
  xarRmTempDir(work);
  print(("alien-run self-test: " + String(al_at(st9, 0n)) + " passed, " + String(al_at(st9, 1n)) + " failed"));
  if ((al_at(st9, 1n) === 0n)) {
    return 0n;
  } else {
    return 1n;
  }
})());
}

/** Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test. */
/** @caps (!io !fs !exec !try) */
export function xaCliMain(): unknown {
  const argv = sysArgv();
  const argv0 = ((argv === null) ? "" : head(argv));
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xarErr("no script given (use --help for usage)", 2n);
  } else {
    return xarLetOkWith(e(xarErr(e, 2n)), (opts(xarParseArgsLoop(args, xarDefaultOpts())))(), (al_truthy(opts.get("help")) ? xarPrintHelp() : (al_truthy(opts.get("self-test")) ? (() => {
  const selfExe = xarRealSelfExe(argv0);
  const selfDir = (al_truthy(xarAbsPathP(selfExe)) ? xarDirname(selfExe) : "");
  return xarRunSelfTest(opts, selfExe, selfDir);
})() : ((al_truthy(opts.get("build-only")) && al_truthy(opts.get("no-cache"))) ? xarErr("--build-only cannot be combined with --no-cache", 2n) : ((opts.get("script") === null) ? xarErr("missing <script.aln> (use --help for usage)", 2n) : (() => {
  const scriptPath = opts.get("script");
  if (((al_len(scriptPath) === 0n) || al_truthy(xarHasBadCtrlP(scriptPath)))) {
    return xarErr("invalid script path", 1n);
  } else if ((!al_truthy(xarRegularFileP(scriptPath)))) {
    return xarErr(("script file not found or not a regular file: " + scriptPath), 1n);
  } else {
    const selfDir = xarRealSelfDir(argv0);
    return xarLetOkWith(e(xarErr(e, 1n)), (cli(xarResolveTool(opts.get("cli"), selfDir, ["alien"], ["build/alien"], "alien CLI", "--cli")))(compiler(xarResolveTool(opts.get("compiler"), selfDir, ["alien-compiler", "xa_stage2"], ["build/alien-compiler"], "compiler", "--compiler"))), (() => {
  const repoRoot = xarDetectRepoRoot(selfDir, cli);
  return xarLetOkWith(e(xarErr(e, 1n)), (libDir(xarResolveLibDir(opts.get("lib-dir"), repoRoot)))(), (al_truthy(opts.get("no-cache")) ? xarRunNoCache(opts, cli, compiler, libDir) : xarRunCached(opts, cli, compiler, libDir, repoRoot)));
})());
  }
})())))));
  }
}

