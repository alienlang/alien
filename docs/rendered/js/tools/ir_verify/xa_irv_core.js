// [Alien pure view (js) | 87 fns, 0 structs | 13 effectful]
// effects: sys-exec=4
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
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification. */
/** @typedef {readonly string[]} XaiStrList */

/** @typedef {readonly bigint[]} XaiIntList */

/** @typedef {ReadonlyMap<string, boolean>} XaiStrSet */

/** @typedef {ReadonlyMap<bigint, boolean>} XaiIntSet */

/** @typedef {ReadonlyMap<string, bigint>} XaiStrIntMap */

/** @typedef {ReadonlyMap<string, [boolean, boolean]>} XaiBlkMetaMap */

/** @typedef {ReadonlyMap<bigint, bigint>} XaiIntIntMap */

/** @typedef {ReadonlyMap<bigint, XaiIntList>} XaiIntListMap */

/** @typedef {ReadonlyMap<string, XaiIntList>} XaiJtblMap */

/** @typedef {ReadonlyMap<bigint, unknown>} XaiFpMap */

/** @typedef {ReadonlyMap<bigint, XaiIntSet>} XaiDomMap */

/** @typedef {ReadonlyMap<string, string>} XaiStrStrMap */

/** @typedef {[string, string]} XaiStrPair */

/** @typedef {readonly XaiStrPair[]} XaiStrPairList */

/** @typedef {[bigint, bigint]} XaiIntPair */

/** @typedef {readonly XaiIntPair[]} XaiIntPairList */

/** @typedef {ReadonlyMap<bigint, unknown>} XaiRslotsMap */

/** @typedef {ReadonlyMap<bigint, readonly unknown[]>} XaiInstMap */

/** @typedef {readonly unknown[]} XaiInstVec */

/** @typedef {ReadonlyMap<bigint, readonly unknown[]>} XaiStateMap */

/** @typedef {ReadonlyMap<string, unknown>} XaiCfgMap */

/** @typedef {ReadonlyMap<string, string>} XaiSymCache */

/** @typedef {readonly XaiStrSet[]} XaiP1State */

/** @typedef {ReadonlyMap<bigint, XaiP1State>} XaiP1StateMap */

/** @typedef {[bigint, XaiIntList]} XaiRpoFrame */

/** @typedef {[bigint, readonly unknown[]]} XaiEdge */

/** @typedef {readonly XaiEdge[]} XaiEdgeList */

/** @template A @typedef {((a0: A) => boolean)} XaiPred */

/** @typedef {((a0: unknown) => [boolean, string])} XaiNegChecker */

/** @typedef {readonly [string, unknown][]} XaiNegCaseList */

/**
 * Hygienic multi-value error-chain binder.
 * Each step is:
 *   ((ok-var ... err-var) expr [custom-err-expr])
 *   (let ((var expr) ...))
 *   (guard pred-expr err-expr)
 */
// macro
function xavBindOk(failFn, steps, ...body) {
  if ((steps === null)) {
    if ((body === null)) {
      return null;
    } else if ((tail(body) === null)) {
      return head(body);
    } else {
      return [sym("progn"), ...body];
    }
  } else {
    const st = head(steps);
    if (al_eq(head(st), sym("let"))) {
      return [sym("let*"), head(tail(st)), [sym("xav-bind-ok"), failFn, tail(steps), ...body]];
    } else if (al_eq(head(st), sym("guard"))) {
      return [sym("if"), [sym("not"), head(tail(st))], [failFn, nth(2n, st)], [sym("xav-bind-ok"), failFn, tail(steps), ...body]];
    } else {
      const vars = head(st);
      const expr = head(tail(st));
      const okv = head(vars);
      const errExpr = (pairp(tail(tail(st))) ? nth(2n, st) : head(reverse(vars)));
      return [sym("bind"), vars, expr, [sym("if"), [sym("null"), okv], [failFn, errExpr], [sym("xav-bind-ok"), failFn, tail(steps), ...body]]];
    }
  }
}

/** Prepend multiple (list ...) instruction specs onto acc in order. */
// macro
function xavPushInsts(acc, ...specs) {
  if ((specs === null)) {
    return acc;
  } else {
    return [sym("cons"), [sym("list"), ...head(specs)], [sym("xav-push-insts"), acc, ...tail(specs)]];
  }
}

/** Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue). */
// macro
function xavNegCase(name, noalloc, ...insts) {
  return [sym("cons"), name, [sym("list"), [sym("list"), [sym("quote"), sym("xa-ir-dump")], noalloc, null, [sym("list"), ...insts]]]];
}

/** Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue. */
// macro
function xavNegFramed(name, noalloc, fnName, nslots, ...body) {
  return [sym("xav-neg-case"), name, noalloc, [sym("list"), 0n, fnName], [sym("list"), 18n, 5n], [sym("list"), 1n, 5n, 4n], [sym("list"), 20n, nslots], [sym("list"), 18n, 3n], [sym("list"), 18n, 14n], [sym("list"), 18n, 15n], ...body, [sym("list"), 2n, 15n, 5n, -32n], [sym("list"), 2n, 14n, 5n, -24n], [sym("list"), 2n, 3n, 5n, -16n], [sym("list"), 1n, 4n, 5n], [sym("list"), 19n, 5n], [sym("list"), 21n]];
}

/** Return a 3-value failure tuple for xav-bind-ok error-chaining. */
/** @param {string} msg @returns {[boolean, unknown, string]} */
function xavFail3(msg) {
  return [null, null, msg];
}

/** Write text to stdout without duplicating a trailing newline. */
/** @param {string} s @caps !io */
function xavWriteStdout(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if ((al_at(s, al_wrap((n - 1n))) === 10n)) {
    return print(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return print(s);
  }
}

/** Write text to stderr (falling back to stdout when /dev/stderr is absent). */
/** @param {string} s @caps (!io !fs-ro) */
function xavWriteStderr(s) {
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
    return xavWriteStdout(s);
  }
}

/** Print a formatted CLI error to stderr and return failure exit code 1. */
/** @param {string} msg @caps (!io !fs-ro) @returns {bigint} */
function xavErr(msg) {
  xavWriteStderr(("alien-ir-verify: error: " + msg + "\n"));
  return 1n;
}

/** Tail-recursively prepend reversed list elements onto a tail without stack growth. */
/** @template A @param {readonly A[]} rxs @param {readonly A[]} tail_2 @returns {readonly A[]} */
function xavRevAppend(rxs, tail_2) {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xavRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams. */
/** @template A @param {readonly A[]} xs @param {readonly A[]} ys @returns {readonly A[]} */
function xavAppendFast(xs, ys) {
  return xavRevAppend(reverse(xs), ys);
}

/** Return true if every element of a list satisfies an effect-polymorphic predicate. */
/** @template A @param {((a0: A) => boolean)} pred @param {readonly A[]} xs @caps !e @returns {boolean} */
function xavListAllP(pred, xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xavListAllP(pred, tail(xs));
  } else {
    return null;
  }
}

/** Return true if any element of a list satisfies an effect-polymorphic predicate. */
/** @template A @param {((a0: A) => boolean)} pred @param {readonly A[]} xs @caps !e @returns {boolean} */
function xavListAnyP(pred, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(pred(head(xs)))) {
    return true;
  } else {
    return xavListAnyP(pred, tail(xs));
  }
}

/** Left-fold a list using an effect-polymorphic accumulator step function. */
/** @template A, B @param {((a0: B, a1: A) => B)} f @param {B} acc @param {readonly A[]} xs @caps !e @returns {B} */
function xavListFold(f, acc, xs) {
  if ((xs === null)) {
    return acc;
  } else {
    return xavListFold(f, f(acc, head(xs)), tail(xs));
  }
}

/** Tail-recursive proper-list length counter returning -1 on improper/dotted lists. */
/** @param {bigint} acc @returns {bigint} */
function xavListLenLoop(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else if (pairp(xs)) {
    return xavListLenLoop(tail(xs), al_wrap((acc + 1n)));
  } else {
    return -1n;
  }
}

/** Return proper list length or -1 for dotted lists during strict instruction arity checks. */
/** @returns {bigint} */
function xavListLen(xs) {
  return xavListLenLoop(xs, 0n);
}

/** Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp. */
/** @caps !io @returns {bigint} */
function xavMsSince(t0) {
  const dt = (sysTimeNs() - t0);
  if ((dt < 0n)) {
    return 0n;
  } else {
    return al_div(dt, 1000000n);
  }
}

/** Return true if a byte is ASCII space, tab, LF, or CR. */
/** @param {bigint} cc @returns {boolean} */
function xavIsWs(cc) {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Scan forward past leading ASCII whitespace and return the first non-whitespace index. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xavTrimLeft(s, i, n) {
  if ((i >= n)) {
    return n;
  } else if (al_truthy(xavIsWs(al_at(s, i)))) {
    return xavTrimLeft(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Scan backward past trailing ASCII whitespace and return the trimmed end index. */
/** @param {string} s @param {bigint} end @param {bigint} lo @returns {bigint} */
function xavTrimRight(s, end, lo) {
  if ((end <= lo)) {
    return lo;
  } else if (al_truthy(xavIsWs(al_at(s, al_wrap((end - 1n)))))) {
    return xavTrimRight(s, al_wrap((end - 1n)), lo);
  } else {
    return end;
  }
}

/** Strip leading and trailing ASCII whitespace from a string. */
/** @param {string} s @returns {string} */
function xavTrim(s) {
  const n = al_len(s);
  const lo = xavTrimLeft(s, 0n, n);
  const hi = xavTrimRight(s, n, lo);
  if ((lo >= hi)) {
    return "";
  } else {
    return al_sub(s, lo, hi);
  }
}

/** Tail-recursively trim trailing CR/LF bytes from command output. */
/** @param {string} s @param {bigint} end @returns {string} */
function xavRstripNlLoop(s, end) {
  if ((end <= 0n)) {
    return "";
  } else {
    const cc = al_at(s, al_wrap((end - 1n)));
    if (((cc === 10n) || (cc === 13n))) {
      return xavRstripNlLoop(s, al_wrap((end - 1n)));
    } else {
      return al_sub(s, 0n, end);
    }
  }
}

/** Strip trailing CR/LF characters from a string. */
/** @param {string} s @returns {string} */
function xavRstripNl(s) {
  return xavRstripNlLoop(s, al_len(s));
}

/** Cap diagnostic stdout/stderr snippets to a maximum byte length. */
/** @param {string} s @param {bigint} maxn @returns {string} */
function xavTrunc(s, maxn) {
  if ((al_len(s) <= maxn)) {
    return s;
  } else {
    return al_sub(s, 0n, maxn);
  }
}

/** Match a literal prefix without an interpreted per-byte loop. */
/** @param {string} s @param {string} pfx @returns {boolean} */
function xavStrStartsWithP(s, pfx) {
  return stringEqAt(s, 0n, pfx);
}

/** Match a literal suffix, rejecting shorter strings before computing the offset. */
/** @param {string} s @param {string} sfx @returns {boolean} */
function xavStrEndsWithP(s, sfx) {
  const start = al_wrap((al_len(s) - al_len(sfx)));
  return ((start >= 0n) ? stringEqAt(s, start, sfx) : null);
}

/** Return true if haystack contains the literal substring. */
/** @param {string} hay @param {string} needle @returns {boolean} */
function xavStrContainsP(hay, needle) {
  return al_bool((stringFind(hay, needle, 0n) >= 0n));
}

/** Verify that every byte in a string slice is an ASCII decimal digit (0-9). */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function xavAllDigitsP(s, i, end) {
  if ((i >= end)) {
    return true;
  } else {
    const cc = al_at(s, i);
    if (((cc >= 48n) && (cc <= 57n))) {
      return xavAllDigitsP(s, al_wrap((i + 1n)), end);
    } else {
      return null;
    }
  }
}

/** Return true if a byte is an ASCII hexadecimal digit. */
/** @param {bigint} cc @returns {boolean} */
function xavIsHexCharP(cc) {
  return (
    (al_bool((cc >= 48n)) && al_bool((cc <= 57n))) ||
    (
      (al_bool((cc >= 97n)) && al_bool((cc <= 102n))) ||
      (al_bool((cc >= 65n)) && al_bool((cc <= 70n)))
    )
  );
}

/** Tail-recursive hex-character check over a string range. */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function xavAllHexLoop(s, i, end) {
  if ((i >= end)) {
    return true;
  } else if (al_truthy(xavIsHexCharP(al_at(s, i)))) {
    return xavAllHexLoop(s, al_wrap((i + 1n)), end);
  } else {
    return null;
  }
}

/** Return true if a non-empty string consists solely of hexadecimal digits. */
/** @param {string} s @returns {boolean} */
function xavAllHexP(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else {
    return xavAllHexLoop(s, 0n, n);
  }
}

/** Decode a single ASCII hex digit byte to 0..15, or -1 if invalid. */
/** @param {bigint} cc @returns {bigint} */
function xavHexVal(cc) {
  if (((cc >= 48n) && (cc <= 57n))) {
    return al_wrap((cc - 48n));
  } else if (((cc >= 97n) && (cc <= 102n))) {
    return al_wrap((cc - 87n));
  } else if (((cc >= 65n) && (cc <= 70n))) {
    return al_wrap((cc - 55n));
  } else {
    return -1n;
  }
}

/** Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n */
function xavParseHexLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const d = xavHexVal(al_at(s, i));
    if ((d < 0n)) {
      return null;
    } else {
      return xavParseHexLoop(s, al_wrap((i + 1n)), n, ((acc * 16n) + d));
    }
  }
}

/** Parse an optional-0x hexadecimal string (used for objdump addresses and immediates). */
/** @param {string} s */
function xavParseHex(s) {
  const s1 = (al_truthy(xavStrStartsWithP(s, "0x")) ? al_sub(s, 2n, al_len(s)) : s);
  const n = al_len(s1);
  if ((n === 0n)) {
    return null;
  } else {
    return xavParseHexLoop(s1, 0n, n, 0n);
  }
}

/** Join a directory path and filename with a single slash separator. */
/** @param {string} dir @param {string} name @returns {string} */
function xavPathJoin(dir, name) {
  const n = al_len(dir);
  if ((n === 0n)) {
    return name;
  } else if ((al_at(dir, al_wrap((n - 1n))) === 47n)) {
    return (dir + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Return true if a filesystem path exists according to sys-stat. */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xavFileExistsP(path) {
  return al_bool((!(sysStat(path) === null)));
}

/** Return true if path is an existing non-directory file with any execute bit set. */
/** @param {string} path @caps !fs-ro @returns {boolean} */
function xavExecutableP(path) {
  const st = sysStat(path);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH. */
/** @param {string} name @caps (!fs-ro !exec) @returns {(string | null)} */
function xavResolveTool(name) {
  if (al_truthy(xavExecutableP(("/usr/bin/" + name)))) {
    return ("/usr/bin/" + name);
  } else if (al_truthy(xavExecutableP(("/bin/" + name)))) {
    return ("/bin/" + name);
  } else if (al_truthy(xavExecutableP(("/usr/local/bin/" + name)))) {
    return ("/usr/local/bin/" + name);
  } else {
    const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac";
    const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
    const found = ((nth(0n, ex) === 0n) ? xavTrim(nth(1n, ex)) : "");
    if (((al_len(found) > 0n) && al_truthy(xavExecutableP(found)))) {
      return found;
    } else {
      return null;
    }
  }
}

/** Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts. */
/** @caps !exec @returns {[boolean, string]} */
function xavMktempDir() {
  const ex = sysExec(
    ["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\""],
    ""
  );
  const rc = nth(0n, ex);
  const td = xavRstripNl(nth(1n, ex));
  if (((rc === 0n) && (al_len(td) > 0n) && (al_at(td, 0n) === 47n))) {
    return cons(true, td);
  } else {
    return cons(null, "failed to create private temporary directory");
  }
}

/** Recursively delete an absolute scratch directory after verification completes. */
/** @param {(string | null)} td @caps !exec */
function xavRmRf(td) {
  if (((!(td === null)) && (al_len(td) > 0n) && (al_at(td, 0n) === 47n))) {
    return sysExec(["/bin/rm", "-rf", "--", td], "");
  } else {
    return null;
  }
}

/** Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics. */
/** @param {XaiStrList} argv @param {string} label @caps !exec @returns {[boolean, string]} */
function xavRunCmd(argv, label) {
  const res = sysExec(argv, "");
  const rc = nth(0n, res);
  const out = nth(1n, res);
  const err = nth(2n, res);
  if (((rc < 0n) || (rc >= 128n))) {
    return [null, (label + " SIGNAL CRASH rc=" + al_str(rc) + " out=" + xavTrunc(out, 180n) + " err=" + xavTrunc(err, 180n))];
  } else if ((!(rc === 0n))) {
    return [null, (label + " failed rc=" + al_str(rc) + " out=" + xavTrunc(out, 180n) + " err=" + xavTrunc(err, 180n))];
  } else {
    return [true, out];
  }
}

/** Tail-recursively split a buffer on LF bytes using bytes-find-byte. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XaiStrList} acc @returns {XaiStrList} */
function xavSplitLinesLoop(s, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const nl = bytesFindByte(s, i, 10n);
    if ((nl < 0n)) {
      return reverse(cons(al_sub(s, i, n), acc));
    } else {
      return xavSplitLinesLoop(s, al_wrap((nl + 1n)), n, cons(al_sub(s, i, nl), acc));
    }
  }
}

/** Split subprocess output into a list of newline-delimited lines. */
/** @param {string} s @returns {XaiStrList} */
function xavSplitLines(s) {
  return xavSplitLinesLoop(s, 0n, al_len(s), null);
}

/** Insert keys from a source map into a destination map when not already present. */
/** @template K, V @param {readonly K[]} ks @param {ReadonlyMap<K, V>} src @param {ReadonlyMap<K, V>} dst @returns {ReadonlyMap<K, V>} */
function xavMapUnionKeys(ks, src, dst) {
  if ((ks === null)) {
    return dst;
  } else {
    const key = head(ks);
    return xavMapUnionKeys(tail(ks), src, (dst.has(key) ? dst : mapPut(dst, key, src.get(key))));
  }
}

/** Union the P1 sets, retaining either input unchanged when they already agree. */
/** @param {XaiStrSet} a @param {XaiStrSet} b @returns {XaiStrSet} */
function xavMapUnion(a, b) {
  if (al_eq(a, b)) {
    return a;
  } else if ((al_len(a) === 0n)) {
    return b;
  } else if ((al_len(b) === 0n)) {
    return a;
  } else if ((al_len(a) < al_len(b))) {
    return xavMapUnionKeys(mapKeys(a), a, b);
  } else {
    return xavMapUnionKeys(mapKeys(b), b, a);
  }
}

/** Compare boolean sets without materializing and sorting their keys. */
/** @template K @param {ReadonlyMap<K, boolean>} a @param {ReadonlyMap<K, boolean>} b @returns {boolean} */
function xavSetEqP(a, b) {
  return al_equal(a, b);
}

/** Join stack-slot taints. An allocation pointer survives only when both paths agree. */
function xavRslotsMergeVal(va, vb) {
  if ((al_eq(va, true) || al_eq(vb, true))) {
    return true;
  } else if ((al_eq(va, sym("alloc")) && al_eq(vb, sym("alloc")))) {
    return sym("alloc");
  } else if ((al_eq(va, sym("alloc")) || al_eq(vb, sym("alloc")))) {
    return true;
  } else if ((al_eq(va, sym("uninit")) || al_eq(vb, sym("uninit")))) {
    return sym("uninit");
  } else if ((al_eq(va, sym("nfx")) || al_eq(vb, sym("nfx")))) {
    return sym("nfx");
  } else if ((al_eq(va, sym("fx")) && al_eq(vb, sym("fx")))) {
    return sym("fx");
  } else {
    return null;
  }
}

/**
 * Update only left-hand slots whose taint changes in the join; a slot that becomes clean (nil) is removed, since every
 * reader treats a present key with an unknown tag as raw.
 */
/** @param {XaiIntList} ks @param {XaiRslotsMap} a @param {XaiRslotsMap} b @returns {XaiRslotsMap} */
function xavRslotsMergeLeft(ks, a, b) {
  if ((ks === null)) {
    return a;
  } else {
    const k = head(ks);
    const old = a.get(k);
    const v = xavRslotsMergeVal(old, b.get(k));
    return xavRslotsMergeLeft(tail(ks), (al_eq(v, old) ? a : ((v === null) ? mapDel(a, k) : mapPut(a, k, v))), b);
  }
}

/** Add right-only slots, demoting allocation pointers that lack left-hand proof (a right-only 'fx slot joins clean). */
/** @param {XaiIntList} ks @param {XaiRslotsMap} acc @param {XaiRslotsMap} b @returns {XaiRslotsMap} */
function xavRslotsMergeRight(ks, acc, b) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const v = (acc.has(k) ? null : xavRslotsMergeVal(null, b.get(k)));
    return xavRslotsMergeRight(tail(ks), ((v === null) ? acc : mapPut(acc, k, v)), b);
  }
}

/** Reuse an equal slot map, or update a persistent input only at changed slots. */
/** @param {XaiRslotsMap} a @param {XaiRslotsMap} b @returns {XaiRslotsMap} */
function xavRslotsMerge(a, b) {
  if (al_equal(a, b)) {
    return a;
  } else if ((al_len(a) < al_len(b))) {
    return xavRslotsMerge(b, a);
  } else {
    return xavRslotsMergeRight(mapKeys(b), xavRslotsMergeLeft(mapKeys(a), a, b), b);
  }
}

/** Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask. */
/** @param {bigint} nfx @param {bigint} r @returns {boolean} */
function xavNfxP(nfx, r) {
  return al_bool((!((nfx & xavBit(r)) === 0n)));
}

/** Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask. */
/** @param {bigint} nfx @param {bigint} r @returns {bigint} */
function xavNfxSet(nfx, r) {
  return (nfx | xavBit(r));
}

/** Clear GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask. */
/** @param {bigint} nfx @param {bigint} r @returns {bigint} */
function xavNfxClr(nfx, r) {
  return (nfx & ((xavBit(r) ^ 65535n) & 65535n));
}

/** Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`. */
/** @param {bigint} nfx @param {bigint} r @returns {bigint} */
function xavNfxPut(nfx, r, flag) {
  if (al_truthy(flag)) {
    return xavNfxSet(nfx, r);
  } else {
    return xavNfxClr(nfx, r);
  }
}

/** Collect all .text code labels (0 lbl) across a list of instructions / functions (M2). */
/** @param {unknown} insts @param {XaiStrSet} m @returns {XaiStrSet} */
function xavCollectCodeLblsInsts(insts, m) {
  if ((!pairp(insts))) {
    return m;
  } else {
    const ins = head(insts);
    return xavCollectCodeLblsInsts(tail(insts), (
      (pairp(ins) && al_equal(head(ins), 0n) && pairp(tail(ins)))
        ? mapPut(m, xavLblKey(nth(1n, ins)), true)
        : m
    ));
  }
}

/**
 * Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts [jtbls])`: every
 * function label and every label defined in any function's instruction stream, with or without jump-table metadata.
 */
/** @param {unknown} fents @param {XaiStrSet} m @returns {XaiStrSet} */
function xavAmirCollectCodeLbls(fents, m) {
  if ((!pairp(fents))) {
    return m;
  } else {
    const fe = head(fents);
    const m1 = ((pairp(fe) && (!(nth(0n, fe) === null))) ? mapPut(m, xavLblKey(al_str(nth(0n, fe))), true) : m);
    const m2 = (
      (pairp(fe) && ((xavListLen(fe) === 5n) || (xavListLen(fe) === 6n)))
        ? xavCollectCodeLblsInsts(nth(4n, fe), m1)
        : m1
    );
    return xavAmirCollectCodeLbls(tail(fents), m2);
  }
}

/** Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics. */
/** @param {bigint} r @returns {string} */
function xavRegName(r) {
  switch (r) {
    case 0n:
    {
      return "rax";
    }
    case 1n:
    {
      return "rcx";
    }
    case 2n:
    {
      return "rdx";
    }
    case 3n:
    {
      return "rbx";
    }
    case 4n:
    {
      return "rsp";
    }
    case 5n:
    {
      return "rbp";
    }
    case 6n:
    {
      return "rsi";
    }
    case 7n:
    {
      return "rdi";
    }
    case 8n:
    {
      return "r8";
    }
    case 9n:
    {
      return "r9";
    }
    case 10n:
    {
      return "r10";
    }
    case 11n:
    {
      return "r11";
    }
    case 12n:
    {
      return "r12";
    }
    case 13n:
    {
      return "r13";
    }
    case 14n:
    {
      return "r14";
    }
    case 15n:
    {
      return "r15";
    }
    default:
    {
      return ("r?" + al_str(r));
    }
  }
}

/** Normalize numeric or string IR labels into a unified map key. */
function xavLblKey(lbl) {
  if (numberp(lbl)) {
    return (".L#" + al_str(lbl));
  } else {
    return lbl;
  }
}

/** Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes. */
/** @returns {boolean} */
function xavValidCcP(cc) {
  if ((!stringp(cc))) {
    return null;
  } else {
    return (
      al_equal(cc, "e") ||
      (
        al_equal(cc, "ne") ||
        (
          al_equal(cc, "l") ||
          (
            al_equal(cc, "le") ||
            (
              al_equal(cc, "g") ||
              (
                al_equal(cc, "ge") ||
                (
                  al_equal(cc, "b") ||
                  (
                    al_equal(cc, "be") ||
                    (
                      al_equal(cc, "a") ||
                      (
                        al_equal(cc, "ae") ||
                        (al_equal(cc, "o") || (al_equal(cc, "no") || (al_equal(cc, "s") || al_equal(cc, "ns"))))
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

/**
 * Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
 * NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
 */
/** @returns {boolean} */
function xavTrapLabelP(lbl) {
  if ((!stringp(lbl))) {
    return null;
  } else {
    return al_or(
      xavStrStartsWithP(lbl, "rt_err_"),
      () => al_or(
        xavStrStartsWithP(lbl, "rt_sb_unwind"),
        () => (
          al_equal(lbl, "rt_fatal") ||
          (
            al_equal(lbl, "rt_b_error") ||
            (
              al_equal(lbl, "rt_b_error_sb") ||
              (
                al_equal(lbl, "rt_prim_oob") ||
                (
                  al_equal(lbl, "rt_bytes_notstr") ||
                  (
                    al_equal(lbl, "rt_io_err") ||
                    (
                      al_equal(lbl, "rt_bad_ret") ||
                      (
                        al_equal(lbl, "rt_unwind_return") ||
                        (
                          al_equal(lbl, "rt_cap_err") ||
                          (
                            al_equal(lbl, "rt_contract_err") ||
                            (
                              al_equal(lbl, "rt_fx_ovf") ||
                              (
                                al_equal(lbl, "rt_div_zero") ||
                                (
                                  al_equal(lbl, "rt_oom") ||
                                  (
                                    al_equal(lbl, "rt_gc_oom") ||
                                    (
                                      al_equal(lbl, "rt_oob_err") ||
                                      (
                                        al_equal(lbl, "rt_type_err") ||
                                        (
                                          al_equal(lbl, "rt_sandbox_fuel_err") ||
                                          (
                                            al_equal(lbl, "rt_sandbox_mem_err") ||
                                            (
                                              al_equal(lbl, "rt_sandbox_stack_err") ||
                                              (
                                                al_equal(lbl, "rt_sb_stack_err") ||
                                                (
                                                  al_equal(lbl, "rt_sb_cap_err") ||
                                                  (
                                                    al_equal(lbl, "rt_sb_bad_lim") ||
                                                    (
                                                      al_equal(lbl, "rt_sb_bad_arity") ||
                                                      (
                                                        al_equal(lbl, "rt_sb_fn_notstr") ||
                                                        (
                                                          al_equal(lbl, "rt_sb_nested_err") ||
                                                          (
                                                            al_equal(lbl, "rt_sb_nested_sb_err") ||
                                                            (al_equal(lbl, "rt_sb_nested_try_err") || al_equal(lbl, "rt_sb_do_longjmp"))
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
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

/** Populate a HAMT membership set from a list of keys via checked higher-order fold. */
/** @template K @param {readonly K[]} xs @param {ReadonlyMap<K, boolean>} m @returns {ReadonlyMap<K, boolean>} */
function xavBuildSetLoop(xs, m) {
  return xavListFold(((acc, x) => {
    return mapPut(acc, x, true);
  }), m, xs);
}

/** Map a list of keys to a shared value via checked higher-order fold. */
/** @template K, V @param {readonly K[]} xs @param {V} mask @param {ReadonlyMap<K, V>} m @returns {ReadonlyMap<K, V>} */
function xavBuildMaskMapLoop(xs, mask, m) {
  return xavListFold(((acc, x) => {
    return mapPut(acc, x, mask);
  }), m, xs);
}

/**
 * Identifies the runtime calls whose result stays raw in rax: the checked signed integer unboxers and the 0/1
 * in-place probes the inline FBIP fast paths call (`rt_w1d_in_nursery`, `rt_w1d_strbuf_writable`,
 * `rt_w1d_vec_writable`; x86-64 normally expands the first and last inline, but a real call stays raw).
 */
function xavRtI64UnboxP(tgt) {
  return (
    al_equal(tgt, "rt_val_to_i64") ||
    (
      al_equal(tgt, "rt_val_to_raw_i64") ||
      (
        al_equal(tgt, "rt_w1d_in_nursery") ||
        (al_equal(tgt, "rt_w1d_strbuf_writable") || al_equal(tgt, "rt_w1d_vec_writable"))
      )
    )
  );
}

/** Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln) */
/** @returns {XaiStrSet} */
function xavRtStrictNoallocSet() {
  return xavBuildSetLoop([
    "rt_b_car",
    "rt_b_cdr",
    "rt_b_cadr",
    "rt_b_cddr",
    "rt_b_caar",
    "rt_b_cdar",
    "rt_b_null",
    "rt_b_not",
    "rt_b_pairp",
    "rt_b_symbolp",
    "rt_b_stringp",
    "rt_b_numberp",
    "rt_b_vecp",
    "rt_b_mapp",
    "rt_b_slicep",
    "rt_b_pidp",
    "rt_b_f64p",
    "rt_b_i64_vecp",
    "rt_b_f64_vecp",
    "rt_b_f32_vecp",
    "rt_b_i32_vecp",
    "rt_b_u8_vecp",
    "rt_b_functionp",
    "rt_b_futurep",
    "rt_b_string_length",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_b_slice_len",
    "rt_b_i64_vec_len",
    "rt_b_f64_vec_len",
    "rt_b_f32_vec_len",
    "rt_b_i32_vec_len",
    "rt_b_u8_vec_len",
    "rt_b_len",
    "rt_b_length",
    "rt_b_char_code",
    "rt_b_char_code_at",
    "rt_b_string_ref",
    "rt_b_eq",
    "rt_b_equal",
    "rt_equal_bool",
    "rt_cmp",
    "rt_cmp_i",
    "rt_b_fx_add",
    "rt_b_fx_sub",
    "rt_b_fx_sub_v",
    "rt_b_fx_mul",
    "rt_b_fx_div",
    "rt_b_fx_mod",
    "rt_b_fx_lt",
    "rt_b_fx_gt",
    "rt_b_fx_le",
    "rt_b_fx_ge",
    "rt_b_fx_eq",
    "rt_b_fxand",
    "rt_b_fxor",
    "rt_b_fxxor",
    "rt_b_fxshl",
    "rt_b_fxshr",
    "rt_b_bytes_skip_ws",
    "rt_b_bytes_scan_atom",
    "rt_b_bytes_find_byte",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi",
    "rt_b_bytes_byte",
    "rt_b_bytes_find_non_ascii",
    "rt_b_bytes_find_byte_in",
    "rt_b_bytes_find_json_special",
    "rt_b_bytes_skip_json_ws",
    "rt_w1d_strbuf_writable",
    "rt_w1d_in_nursery",
    "rt_w1d_vec_writable",
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_find",
    "rt_b_u8_vec_sum",
    "rt_b_nth",
    "rt_b_assoc",
    "rt_b_member",
    "rt_b_map_get",
    "rt_b_map_has",
    "rt_b_map_get_raw",
    "rt_b_map_has_raw",
    "rt_b_map_get_sym_raw",
    "rt_b_map_has_sym_raw",
    "rt_map_get_str_range",
    "rt_b_string_eq_at",
    "rt_b_string_find",
    "rt_b_slice_ref",
    "rt_b_slice_eq",
    "rt_str_range_eq",
    "rt_b_f64_eq",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
    "rt_f64_unbox",
    "rt_f64_both",
    "rt_big_cmp_abs",
    "rt_crc32c_hw",
    "rt_el_core",
    "rt_ryu_ent_mv",
    "rt_slice_chk",
    "rt_sha256_blocks_shani",
    "rt_ffi_find_json_special",
    "rt_ffi_skip_json_ws",
    "rt_ffi_span_eq",
    "rt_ffi_memeq",
    "rt_ffi_copy_at",
    "rt_ffi_memcpy",
    "rt_ffi_read_u8",
    "rt_ffi_write_u8",
    "rt_ffi_read_i64_fx",
    "rt_ffi_read_i32",
    "rt_ffi_read_u32",
    "rt_ffi_write_i32",
    "rt_ffi_write_i64",
    "rt_ffi_write_f64",
    "rt_ffi_scan_copy_json_str",
    "rt_ffi_parse_i64_to",
    "rt_ffi_parse_f64_to",
    "rt_ffi_read_leb128_to",
    "rt_ffi_read_zigzag_to",
    "rt_ffi_read_zigzag_array",
    "rt_ffi_write_leb128",
    "rt_ffi_write_zigzag",
    "rt_ffi_write_zigzag_from",
    "rt_ffi_write_zigzag_array",
    "rt_val_to_i64",
    "rt_val_to_raw_i64",
    "rt_rem_slot",
    "rt_cell_set",
    "rt_sandbox_tick",
    "rt_sb_chk_cap",
    "rt_tail_guard_chk",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth"
  ], new Map());
}

/**
 * Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
 * payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
 */
/** @param {bigint} imm @returns {bigint} */
function xavAmirNhrHdrMeta(imm) {
  if ((!((imm >> 8n) === 5921370n))) {
    return 0n;
  } else {
    const q12 = ((imm >> 4n) & 15n);
    const q13 = (imm & 15n);
    const ok12 = (al_bool((q12 === 0n)) || (al_bool((q12 >= 2n)) && al_bool((q12 <= 6n))));
    const ok13 = (al_bool((q13 === 0n)) || (al_bool((q13 >= 2n)) && al_bool((q13 <= 6n))));
    if ((al_truthy(ok12) &&
      al_truthy(ok13) &&
      ((q12 > 0n) || (q13 > 0n)) &&
      ((q12 === 0n) || (q13 === 0n) || (!(q12 === q13))))) {
      return (imm & 255n);
    } else {
      return 0n;
    }
  }
}

/** Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15) */
/** @returns {XaiStrSet} */
function xavRtRaxOnlySet() {
  return xavBuildSetLoop([
    "rt_b_car",
    "rt_b_cdr",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_b_slice_len",
    "rt_b_string_length",
    "rt_b_i64_vec_len",
    "rt_b_f64_vec_len",
    "rt_b_char_code",
    "rt_sandbox_tick",
    "rt_sb_chk_cap"
  ], new Map());
}

/**
 * rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
 * (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
 * BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
 */
/** @returns {XaiStrSet} */
function xavRtCcaPreserveSet() {
  return xavBuildSetLoop(["rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"], new Map());
}

/**
 * Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
 * paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
 * fails closed and clobbers ALL xmm0..15 (65535)!
 */
/** @returns {XaiStrSet} */
function xavRtXmmPreserveSet() {
  return xavBuildSetLoop([
    "rt_alloc",
    "rt_gc",
    "rt_alloc_cell",
    "rt_alloc_clo",
    "rt_cons_slow",
    "rt_f64_box_slow",
    "rt_f64_xmm0_to_int",
    "rt_rem_slot",
    "rt_cell_set",
    "rt_val_to_i64",
    "rt_val_to_raw_i64",
    "rt_i64_to_val",
    "rt_intern_buf",
    "rt_cstr_to_num",
    "rt_slice_chk",
    "rt_sandbox_tick",
    "rt_sb_chk_cap",
    "rt_add2",
    "rt_sub2",
    "rt_mul2",
    "rt_div2",
    "rt_mod2",
    "rt_neg",
    "rt_cmp",
    "rt_cmp_i",
    "rt_b_add",
    "rt_b_sub",
    "rt_b_mul",
    "rt_b_fx_add",
    "rt_b_fx_sub",
    "rt_b_fx_sub_v",
    "rt_b_fx_mul",
    "rt_b_fx_div",
    "rt_b_fx_mod",
    "rt_b_fx_lt",
    "rt_b_fx_gt",
    "rt_b_fx_le",
    "rt_b_fx_ge",
    "rt_b_fx_eq",
    "rt_b_fxand",
    "rt_b_fxor",
    "rt_b_fxxor",
    "rt_b_fxshl",
    "rt_b_fxshr",
    "rt_b_eq",
    "rt_b_lt",
    "rt_b_gt",
    "rt_b_le",
    "rt_b_ge",
    "rt_b_num_eq",
    "rt_b_cons",
    "rt_b_car",
    "rt_b_cdr",
    "rt_b_cadr",
    "rt_b_cddr",
    "rt_b_caar",
    "rt_b_cdar",
    "rt_b_list",
    "rt_b_append",
    "rt_b_reverse",
    "rt_fbip_reverse",
    "rt_b_nth",
    "rt_b_null",
    "rt_b_not",
    "rt_b_pairp",
    "rt_b_symbolp",
    "rt_b_stringp",
    "rt_b_numberp",
    "rt_b_vecp",
    "rt_b_mapp",
    "rt_b_slicep",
    "rt_b_pidp",
    "rt_b_f64p",
    "rt_b_i64_vecp",
    "rt_b_f64_vecp",
    "rt_b_f32_vecp",
    "rt_b_i32_vecp",
    "rt_b_u8_vecp",
    "rt_b_functionp",
    "rt_b_futurep",
    "rt_b_len",
    "rt_b_length",
    "rt_b_elt",
    "rt_b_string_length",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_b_slice_len",
    "rt_b_i64_vec_len",
    "rt_b_f64_vec_len",
    "rt_b_f32_vec_len",
    "rt_b_i32_vec_len",
    "rt_b_u8_vec_len",
    "rt_b_vec",
    "rt_b_vec_ref",
    "rt_b_vec_set",
    "rt_fbip_vec_set",
    "rt_b_i64_vec_make",
    "rt_b_i64_vec_from_list",
    "rt_b_i64_vec_ref",
    "rt_b_i64_vec_set",
    "rt_fbip_i64_vec_set",
    "rt_b_i64_vec_sum",
    "rt_b_i32_vec_make",
    "rt_b_i32_vec_from_list",
    "rt_b_i32_vec_ref",
    "rt_b_i32_vec_set",
    "rt_fbip_i32_vec_set",
    "rt_b_i32_vec_sum",
    "rt_b_u8_vec_make",
    "rt_b_u8_vec_from_list",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_set",
    "rt_fbip_u8_vec_set",
    "rt_b_u8_vec_sum",
    "rt_b_f64_vec_ref",
    "rt_b_char_code",
    "rt_b_char_code_at",
    "rt_b_string_ref",
    "rt_b_string_append",
    "rt_str_append2",
    "rt_b_string_downcase",
    "rt_b_string_join",
    "rt_b_string_eq_at",
    "rt_b_string_find",
    "rt_str_range_eq",
    "rt_b_substring",
    "rt_b_sub",
    "rt_b_slice",
    "rt_b_slice_eq",
    "rt_b_slice_ref",
    "rt_b_slice_to_string",
    "rt_b_slice_to_symbol",
    "rt_str_range_to_str",
    "rt_str_range_to_sym",
    "rt_b_string_to_number",
    "rt_b_number_to_string",
    "rt_b_string_to_symbol",
    "rt_b_symbol_to_string",
    "rt_b_sym",
    "rt_b_bytes_byte",
    "rt_b_bytes_concat",
    "rt_b_bytes_scan_atom",
    "rt_b_bytes_u32",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u64",
    "rt_b_bytes_u64_at",
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi",
    "rt_w1d_strbuf_writable",
    "rt_b_bytes_i64_at",
    "rt_b_bytes_patch_u32",
    "rt_b_bytes_write_file",
    "rt_b_make_map",
    "rt_b_map_get_sym_raw",
    "rt_b_map_has_sym_raw",
    "rt_map_get_str_range",
    "rt_b_read_file",
    "rt_b_read_line",
    "rt_b_write_file",
    "rt_b_write_stdout",
    "rt_b_append_file",
    "rt_b_write_elf_raw",
    "rt_b_mmap_file",
    "rt_b_sys_argv",
    "rt_b_cli_args",
    "rt_b_sys_mkdir",
    "rt_b_sys_readdir",
    "rt_b_sys_rename",
    "rt_b_sys_stat",
    "rt_b_sys_lstat",
    "rt_b_sys_readlink",
    "rt_b_sys_getcwd",
    "rt_b_sys_time_ns",
    "rt_b_sys_unlink",
    "rt_b_self",
    "rt_b_send",
    "rt_b_make_pid",
    "rt_b_monitor",
    "rt_b_node_listen",
    "rt_b_unix_accept",
    "rt_b_unix_close",
    "rt_b_unix_connect",
    "rt_b_unix_listen",
    "rt_b_unix_read_line",
    "rt_b_unix_read_line_bounded",
    "rt_b_unix_write",
    "rt_b_unix_write_bounded",
    "rt_b_proc_spawn",
    "rt_b_proc_write",
    "rt_b_proc_read_line",
    "rt_b_proc_wait"
  ], new Map());
}

/**
 * Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
 * (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
 */
/** @returns {XaiStrIntMap} */
function xavRtXmmPartialMap() {
  const m0 = new Map();
  const m1 = xavBuildMaskMapLoop([
    "rt_equal_bool",
    "rt_b_equal",
    "rt_b_assoc",
    "rt_b_member",
    "rt_b_bytes_find_byte",
    "rt_b_u8_vec_find",
    "rt_b_map_get",
    "rt_b_map_get_raw",
    "rt_b_map_has",
    "rt_b_map_has_raw",
    "rt_b_map_put",
    "rt_b_map_del",
    "rt_b_map_merge",
    "rt_b_map_from_pairs",
    "rt_fbip_map_put",
    "rt_b_recv",
    "rt_b_recv_timeout"
  ], 3n, m0);
  const m2 = xavBuildMaskMapLoop([
    "rt_b_f64",
    "rt_b_f64_add",
    "rt_b_f64_sub",
    "rt_b_f64_mul",
    "rt_b_f64_div",
    "rt_b_f64_sqrt",
    "rt_b_f64_eq",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
    "rt_b_f64_to_int",
    "rt_b_f64_to_str",
    "rt_b_int",
    "rt_b_f64_vec_add",
    "rt_b_f64_vec_mul",
    "rt_b_f64_vec_set",
    "rt_fbip_f64_vec_set",
    "rt_b_f64_vec_scale",
    "rt_b_f64_vec_from_list",
    "rt_b_print",
    "rt_b_print_err",
    "rt_b_at",
    "rt_b_put",
    "rt_b_str",
    "rt_b_format_sexp"
  ], 15n, m1);
  const m3 = mapPut(mapPut(m2, "rt_b_f64_vec_sum", 31n), "rt_b_f64_vec_sum_u", 31n);
  const m4 = mapPut(mapPut(m3, "rt_b_f64_vec_dot", 63n), "rt_b_f64_vec_dot_u", 63n);
  const m5 = mapPut(m4, "rt_b_bytes_skip_ws", 255n);
  const m6 = mapPut(m5, "rt_b_f64_vec_axpy", 511n);
  const m7 = mapPut(m6, "rt_fbip_f64_vec_axpy", 511n);
  return xavBuildMaskMapLoop(["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 2047n, m7);
}

/** Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map) */
/** @returns {readonly unknown[]} */
function xavMakeRtTables() {
  return [
    xavRtStrictNoallocSet(),
    xavRtRaxOnlySet(),
    xavRtCcaPreserveSet(),
    xavRtXmmPreserveSet(),
    xavRtXmmPartialMap()
  ];
}

/** Convert a register index 0..15 into its single-bit 16-bit mask. */
/** @param {bigint} r @returns {bigint} */
function xavBit(r) {
  return al_wrap((1n << (r & 63n)));
}

/** Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12 */
function xavNormCalleeFn(lbl) {
  if ((stringp(lbl) && al_truthy(xavStrEndsWithP(lbl, "$u")))) {
    return al_sub(lbl, 0n, al_wrap((al_len(lbl) - 2n)));
  } else {
    return lbl;
  }
}

/**
 * True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
 * forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
 */
/** @returns {boolean} */
function xavMvUserCallP(lbl) {
  return (
    al_bool((lbl === null)) ||
    (
      al_equal(lbl, "rt_call_clo") ||
      (
        al_equal(lbl, "rt_b_apply") ||
        (al_equal(lbl, "rt_b_funcall") || al_bool((!(al_truthy(xavStrStartsWithP(lbl, "rt_"))))))
      )
    )
  );
}

/** Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target */
/** @param {readonly unknown[]} rtTbls @param {XaiStrIntMap} fnMvMin @returns {[bigint, bigint, bigint, bigint]} */
function xavCallClobberMasks(lbl, rtTbls, fnMvMin) {
  const raxOnly = nth(1n, rtTbls);
  const ccaSet = nth(2n, rtTbls);
  const xmmPres = nth(3n, rtTbls);
  const xmmPart = nth(4n, rtTbls);
  if (al_truthy(xavMvUserCallP(lbl))) {
    const isF64abi = (stringp(lbl) ? xavStrEndsWithP(lbl, "$f64") : null);
    const mvn = (
      ((!(lbl === null)) && (!(al_truthy(xavStrStartsWithP(lbl, "rt_")))))
        ? al_map_get_or(fnMvMin, xavNormCalleeFn(lbl), 1n)
        : 1n
    );
    const gclr = ((mvn >= 4n) ? 263n : ((mvn === 3n) ? 7n : ((mvn === 2n) ? 5n : 1n)));
    const gset = (4038n & (gclr ^ 65535n));
    if (al_truthy(isF64abi)) {
      return [4039n, 0n, 65534n, 1n];
    } else {
      return [gset, gclr, 65535n, 0n];
    }
  } else if (al_equal(lbl, "rt_apply_tp")) {
    return [3014n, 1025n, 65535n, 0n];
  } else if (raxOnly.has(lbl)) {
    return [0n, 1n, 0n, 0n];
  } else if (ccaSet.has(lbl)) {
    return [70n, 1n, 0n, 0n];
  } else if (xmmPres.has(lbl)) {
    return [4038n, 1n, 0n, 0n];
  } else if (xmmPart.has(lbl)) {
    return [4038n, 1n, xmmPart.get(lbl), 0n];
  } else {
    return [4038n, 1n, 65535n, 0n];
  }
}

/** Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15. */
/** @returns {boolean} */
function xavRegOkP(x) {
  return (numberp(x) && (al_bool((x >= 0n)) && al_bool((x <= 15n))));
}

/** Check that a displacement or immediate fits in a signed 32-bit integer. */
/** @returns {boolean} */
function xavI32OkP(x) {
  return (numberp(x) && (al_bool((x >= -2147483648n)) && al_bool((x <= 2147483647n))));
}

/** Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds. */
/** @returns {boolean} */
function xavI64OkP(x) {
  return (numberp(x) && (al_bool((x >= -9223372036854775808n)) && al_bool((x <= 18446744073709551615n))));
}

/** Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID. */
/** @returns {boolean} */
function xavLblOperandOkP(x) {
  return ((stringp(x) && al_bool((al_len(x) > 0n))) || numberp(x));
}

/** Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets. */
/** @template V @param {string} fnName @param {bigint} idx @param {ReadonlyMap<string, V>} localLbls @param {XaiStrSet} fnEntries */
function xavCheckInstBounds(ins, fnName, idx, localLbls, fnEntries) {
  if ((!pairp(ins))) {
    return (fnName + "@" + al_str(idx) + ": instruction is not a list");
  } else {
    const op = head(ins);
    const alen = xavListLen(ins);
    if (((!numberp(op)) || (op < 0n) || ((op > 139n) && (!(op === 142n))))) {
      return (fnName + "@" + al_str(idx) + ": opcode out of range 0..139 (or 142): " + al_str(op));
    } else {
      switch (op) {
        case 0n:
        {
          if ((!((alen === 2n) && al_truthy(xavLblOperandOkP(nth(1n, ins)))))) {
            return (fnName + "@" + al_str(idx) + ": malformed label inst");
          } else {
            const lbl = nth(1n, ins);
            if ((stringp(lbl) && al_truthy(xavStrStartsWithP(lbl, "rt_")))) {
              return (fnName + "@" + al_str(idx) + ": forbidden rt_* label definition in user/std IR: " + lbl);
            } else if ((stringp(lbl) &&
              (al_truthy(xavStrEndsWithP(lbl, "$u")) ||
                al_truthy(xavStrEndsWithP(lbl, "_body")) ||
                al_truthy(xavStrEndsWithP(lbl, "_ret")) ||
                al_truthy(xavIsTgSublabelP(lbl))) &&
              (!(al_equal(lbl, (fnName + "$u")) ||
                al_equal(lbl, (fnName + "_body")) ||
                al_equal(lbl, (fnName + "_ret")) ||
                al_truthy(xavStrStartsWithP(lbl, (fnName + "_tg"))))))) {
              return (fnName + "@" + al_str(idx) + ": foreign sublabel inside " + fnName + ": " + lbl);
            } else {
              return null;
            }
          }
        }
        case 1n:
        case 22n:
        case 23n:
        case 24n:
        case 25n:
        case 26n:
        case 27n:
        case 28n:
        case 29n:
        case 30n:
        case 37n:
        case 56n:
        case 69n:
        case 78n:
        case 79n:
        case 80n:
        case 82n:
        case 83n:
        case 84n:
        case 85n:
        case 86n:
        case 87n:
        case 88n:
        case 89n:
        case 90n:
        case 91n:
        case 92n:
        case 93n:
        case 94n:
        case 99n:
        case 100n:
        case 101n:
        case 102n:
        case 116n:
        case 117n:
        case 118n:
        case 119n:
        case 132n:
        case 133n:
        case 139n:
        {
          if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid reg-reg operand in op " + al_str(op));
          }
        }
        case 2n:
        case 14n:
        case 38n:
        case 81n:
        case 95n:
        case 97n:
        case 106n:
        case 111n:
        case 114n:
        case 121n:
        case 126n:
        case 127n:
        case 134n:
        case 135n:
        {
          if (((alen === 4n) &&
            al_truthy(xavRegOkP(nth(1n, ins))) &&
            al_truthy(xavRegOkP(nth(2n, ins))) &&
            al_truthy(xavI32OkP(nth(3n, ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid reg-mem operand/disp in op " + al_str(op));
          }
        }
        case 3n:
        case 39n:
        case 72n:
        case 73n:
        case 74n:
        case 96n:
        case 98n:
        case 107n:
        case 115n:
        case 122n:
        case 128n:
        case 136n:
        {
          if (((alen === 4n) &&
            al_truthy(xavRegOkP(nth(1n, ins))) &&
            al_truthy(xavI32OkP(nth(2n, ins))) &&
            al_truthy(xavRegOkP(nth(3n, ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid mem-reg operand/disp in op " + al_str(op));
          }
        }
        case 4n:
        {
          if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavI64OkP(nth(2n, ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid mov-ri operand/imm64");
          }
        }
        case 5n:
        case 6n:
        {
          if ((!((alen === 3n) &&
            al_truthy(xavValidCcP(nth(1n, ins))) &&
            al_truthy(xavLblOperandOkP(nth(2n, ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid jcc condition/label in op " + al_str(op));
          } else {
            const tgt = nth(2n, ins);
            const k = xavLblKey(tgt);
            if ((localLbls.has(k) || al_truthy(xavTrapLabelP(tgt)))) {
              return null;
            } else {
              return (fnName + "@" + al_str(idx) + ": jcc target neither local nor known trap: " + al_str(tgt));
            }
          }
        }
        case 7n:
        case 8n:
        {
          if ((!((alen === 2n) && al_truthy(xavLblOperandOkP(nth(1n, ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid jmp label in op " + al_str(op));
          } else {
            const tgt = nth(1n, ins);
            const k = xavLblKey(tgt);
            if ((localLbls.has(k) ||
              fnEntries.has(k) ||
              (stringp(tgt) && al_truthy(xavStrStartsWithP(tgt, "rt_"))))) {
              return null;
            } else {
              return (fnName + "@" + al_str(idx) + ": jmp target neither local nor valid fn entry/rt_*: " + al_str(tgt));
            }
          }
        }
        case 9n:
        {
          if ((!((alen === 2n) && al_truthy(xavLblOperandOkP(nth(1n, ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid call label");
          } else {
            const tgt = nth(1n, ins);
            const k = xavLblKey(tgt);
            if ((fnEntries.has(k) || (stringp(tgt) && al_truthy(xavStrStartsWithP(tgt, "rt_"))))) {
              return null;
            } else {
              return (fnName + "@" + al_str(idx) + ": call target not a valid fn entry or rt_* helper: " + al_str(tgt));
            }
          }
        }
        default:
        {
          return xavCheckInstOperands(ins, fnName, idx, op, alen);
        }
      }
    }
  }
}

/** Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes. */
// local
/** @param {string} fnName @param {bigint} idx @param {bigint} alen */
function xavCheckInstOperands(ins, fnName, idx, op, alen) {
  switch (op) {
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 70n:
    {
      if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavI32OkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid alu/gs imm32 operand in op " + al_str(op));
      }
    }
    case 15n:
    case 16n:
    {
      if (((alen === 3n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavLblOperandOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid rip-load operand in op " + al_str(op));
      }
    }
    case 17n:
    {
      if (((alen === 3n) &&
        al_truthy(xavLblOperandOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-ripr operand");
      }
    }
    case 18n:
    case 19n:
    case 57n:
    case 58n:
    case 59n:
    case 60n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 67n:
    case 138n:
    {
      if (((alen === 2n) && al_truthy(xavRegOkP(nth(1n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid unary reg operand in op " + al_str(op));
      }
    }
    case 20n:
    {
      if (((alen === 2n) && al_truthy(xavI32OkP(nth(1n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid push-i imm32");
      }
    }
    case 21n:
    case 50n:
    case 51n:
    case 52n:
    case 53n:
    case 54n:
    case 55n:
    case 68n:
    case 75n:
    case 103n:
    case 104n:
    case 105n:
    {
      if ((alen === 1n)) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": unexpected operands on 0-arg op " + al_str(op));
      }
    }
    case 34n:
    case 35n:
    case 36n:
    {
      if (((alen === 3n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        (nth(2n, ins) >= 0n) &&
        (nth(2n, ins) <= 63n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": shift immediate out of 0..63 in op " + al_str(op));
      }
    }
    case 137n:
    {
      if (((alen === 3n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        (nth(2n, ins) >= 0n) &&
        (nth(2n, ins) <= 31n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": rotate immediate out of 0..31 in op 137");
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    {
      if ((!((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins)))))) {
        return (fnName + "@" + al_str(idx) + ": invalid SIB load regs in op " + al_str(op));
      } else if ((nth(3n, ins) === 4n)) {
        return (fnName + "@" + al_str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + al_str(op));
      } else {
        return null;
      }
    }
    case 41n:
    case 43n:
    case 45n:
    {
      if ((!((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins)))))) {
        return (fnName + "@" + al_str(idx) + ": invalid SIB store regs in op " + al_str(op));
      } else if ((nth(2n, ins) === 4n)) {
        return (fnName + "@" + al_str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + al_str(op));
      } else {
        return null;
      }
    }
    default:
    {
      return xavCheckInstOperandsB(ins, fnName, idx, op, alen);
    }
  }
}

/** Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled. */
// local
/** @param {string} fnName @param {bigint} idx @param {bigint} alen */
function xavCheckInstOperandsB(ins, fnName, idx, op, alen) {
  switch (op) {
    case 142n:
    {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavI32OkP(nth(2n, ins))) &&
        al_truthy(xavI32OkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-mi64 operand");
      }
    }
    case 46n:
    {
      if (((alen === 2n) && numberp(nth(1n, ins)))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid quad-data");
      }
    }
    case 47n:
    {
      if (((alen === 2n) && al_truthy(xavLblOperandOkP(nth(1n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid quad-label");
      }
    }
    case 48n:
    {
      if (((alen === 2n) && (stringp(nth(1n, ins)) || (numberp(nth(1n, ins)) && (nth(1n, ins) >= 0n))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid ascii pseudo");
      }
    }
    case 49n:
    {
      if (((alen === 2n) && numberp(nth(1n, ins)) && (nth(1n, ins) >= 0n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid zero-bytes pseudo");
      }
    }
    case 71n:
    {
      if (((alen === 3n) && al_truthy(xavI32OkP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-gsr operand");
      }
    }
    case 76n:
    {
      if (((alen === 4n) &&
        al_truthy(xavValidCcP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid cmovcc operand");
      }
    }
    case 77n:
    {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavI32OkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid imul-rri operand");
      }
    }
    case 108n:
    case 109n:
    case 110n:
    case 113n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid VEX yyy operand in op " + al_str(op));
      }
    }
    case 112n:
    {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        numberp(nth(3n, ins)) &&
        (nth(3n, ins) >= 0n) &&
        (nth(3n, ins) <= 255n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid vextractf128 operand/imm8");
      }
    }
    default:
    {
      return (fnName + "@" + al_str(idx) + ": unhandled opcode " + al_str(op));
    }
  }
}

/** Recognize param-type-guard sublabel "<fn>_tg<digits>" */
/** @param {string} lbl @returns {boolean} */
function xavIsTgSublabelP(lbl) {
  const pos = stringFind(lbl, "_tg", 0n);
  if ((pos < 0n)) {
    return null;
  } else {
    const after = al_wrap((pos + 3n));
    const n = al_len(lbl);
    return ((after < n) ? xavAllDigitsP(lbl, after, n) : null);
  }
}

/** Collect local label definitions in an instruction stream into a map */
/** @param {readonly unknown[]} insts @param {XaiStrSet} m @returns {XaiStrSet} */
function xavCollectLabelsLoop(insts, m) {
  if ((insts === null)) {
    return m;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && numberp(head(ins)) && (head(ins) === 0n) && pairp(tail(ins)))) {
      return xavCollectLabelsLoop(tail(insts), mapPut(m, xavLblKey(nth(1n, ins)), true));
    } else {
      return xavCollectLabelsLoop(tail(insts), m);
    }
  }
}

/**
 * Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
 * Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
 */
/** @param {readonly unknown[]} ins @returns {boolean} */
function xavIsTermInstP(ins) {
  const op = head(ins);
  return (
    (op === 5n)
      ? true
      : (
        (op === 6n)
          ? true
          : (
            (op === 7n)
              ? true
              : (
                (op === 8n)
                  ? true
                  : (
                    (op === 21n)
                      ? true
                      : ((op === 60n) ? true : ((op === 9n) ? xavTrapLabelP(nth(1n, ins)) : null))
                  )
              )
          )
      )
  );
}

/** Index a function's label offsets and basic-block leaders in one pass (instruction map is built as an O(1) flat vector). */
/** @param {readonly unknown[]} insts @param {bigint} idx @param {XaiStrIntMap} l2i @param {readonly unknown[]} llist @param {XaiIntSet} bstarts @returns {readonly unknown[]} */
function xavIndexFnLoop(insts, idx, l2i, llist, bstarts) {
  if ((insts === null)) {
    return [idx, l2i, reverse(llist), bstarts];
  } else {
    const ins = head(insts);
    const op = head(ins);
    const bs1 = ((idx === 0n) ? mapPut(bstarts, 0n, true) : bstarts);
    const isLbl = al_bool((op === 0n));
    const l2i2 = (al_truthy(isLbl) ? mapPut(l2i, xavLblKey(nth(1n, ins)), idx) : l2i);
    const llist2 = (al_truthy(isLbl) ? cons(nth(1n, ins), llist) : llist);
    const bs2 = (al_truthy(isLbl) ? mapPut(bs1, idx, true) : bs1);
    const bs3 = (
      (al_truthy(xavIsTermInstP(ins)) && (!(tail(insts) === null)))
        ? mapPut(bs2, al_wrap((idx + 1n)), true)
        : bs2
    );
    return xavIndexFnLoop(tail(insts), al_wrap((idx + 1n)), l2i2, llist2, bs3);
  }
}

/** Build O(1) instruction vector, label map, label list, and block-start set for one function. */
/** @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavIndexFn(insts) {
  const res = xavIndexFnLoop(insts, 0n, new Map(), null, new Map());
  return [nth(0n, res), vec(...insts), nth(1n, res), nth(2n, res), nth(3n, res)];
}

/**
 * Build basic blocks from bstarts over 0..n-1
 * Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
 */
/** @param {bigint} idx @param {bigint} n @param {XaiIntSet} bstarts @param {bigint} curStart @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiIntIntMap} i2b @returns {readonly unknown[]} */
function xavBuildBlocksLoop(idx, n, bstarts, curStart, nb, bmap, i2b) {
  if ((idx >= n)) {
    if ((curStart < n)) {
      return [al_wrap((nb + 1n)), mapPut(bmap, nb, [curStart, n]), mapPut(i2b, curStart, nb)];
    } else {
      return [nb, bmap, i2b];
    }
  } else if (((idx > curStart) && bstarts.has(idx))) {
    return xavBuildBlocksLoop(al_wrap((idx + 1n)), n, bstarts, idx, al_wrap((nb + 1n)), mapPut(bmap, nb, [curStart, idx]), mapPut(i2b, curStart, nb));
  } else {
    return xavBuildBlocksLoop(al_wrap((idx + 1n)), n, bstarts, curStart, nb, bmap, i2b);
  }
}

/** Map every label key in l2i to its block id */
/** @param {XaiStrList} ks @param {XaiStrIntMap} l2i @param {XaiIntIntMap} i2b @param {XaiStrIntMap} out @returns {XaiStrIntMap} */
function xavMapLblsToBlks(ks, l2i, i2b, out) {
  if ((ks === null)) {
    return out;
  } else {
    const k = head(ks);
    const idx = l2i.get(k);
    const blk = i2b.get(idx);
    return xavMapLblsToBlks(tail(ks), l2i, i2b, mapPut(out, k, blk));
  }
}

/**
 * Check if jmp-r at last-idx is a case jump-table dispatch:
 * Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
 * Returns jump-table label string or nil
 */
/** @param {XaiInstVec} imap @param {bigint} startIdx @param {bigint} lastIdx @param {bigint} dstReg */
function xavJtblLabelAt(imap, startIdx, lastIdx, dstReg) {
  if ((al_wrap((lastIdx - startIdx)) < 2n)) {
    return null;
  } else {
    const i1 = al_at(imap, al_wrap((lastIdx - 1n)));
    const i2 = al_at(imap, al_wrap((lastIdx - 2n)));
    if (((head(i1) === 44n) &&
      (nth(1n, i1) === dstReg) &&
      (head(i2) === 15n) &&
      (nth(1n, i2) === nth(2n, i1)) &&
      stringp(nth(2n, i2)) &&
      al_truthy(xavStrContainsP(nth(2n, i2), ".Lctbl_")))) {
      return nth(2n, i2);
    } else {
      return null;
    }
  }
}

/** Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>" */
/** @param {readonly unknown[]} llist @param {string} armPfx @param {string} defLbl @param {XaiStrIntMap} l2b @param {XaiIntList} acc @returns {XaiIntList} */
function xavCollectJtblSuccsLoop(llist, armPfx, defLbl, l2b, acc) {
  if ((llist === null)) {
    return acc;
  } else {
    const lbl = head(llist);
    if ((stringp(lbl) && (al_truthy(xavStrStartsWithP(lbl, armPfx)) || al_equal(lbl, defLbl)))) {
      const b = l2b.get(xavLblKey(lbl));
      return xavCollectJtblSuccsLoop(tail(llist), armPfx, defLbl, l2b, cons(b, acc));
    } else {
      return xavCollectJtblSuccsLoop(tail(llist), armPfx, defLbl, l2b, acc);
    }
  }
}

/** Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks. */
/** @param {string} tlbl @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @returns {XaiIntList} */
function xavJtblSuccs(tlbl, llist, l2b) {
  const pos = stringFind(tlbl, ".Lctbl_", 0n);
  const pfx = al_sub(tlbl, 0n, pos);
  const tid = al_sub(tlbl, al_wrap((pos + 7n)), al_len(tlbl));
  const armPfx = (pfx + ".Lcta_" + tid + "_");
  const defLbl = (pfx + ".Lctd_" + tid);
  return xavCollectJtblSuccsLoop(llist, armPfx, defLbl, l2b, null);
}

/**
 * Compute successors of block b: (values succs is-jtbl-p fall-err)
 * Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
 */
/** @param {bigint} b @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName */
function xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName) {
  const br = bmap.get(b);
  const s = nth(0n, br);
  const e = nth(1n, br);
  const lastIdx = al_wrap((e - 1n));
  const ins = al_at(imap, lastIdx);
  const op = head(ins);
  const hasFall = al_bool((al_wrap((b + 1n)) < nb));
  const fall = (al_truthy(hasFall) ? [al_wrap((b + 1n))] : null);
  if (((op === 7n) || (op === 8n))) {
    const k = xavLblKey(nth(1n, ins));
    if (l2b.has(k)) {
      return [[l2b.get(k)], null, null];
    } else {
      return [null, null, null];
    }
  } else if (((op === 5n) || (op === 6n))) {
    if ((!al_truthy(hasFall))) {
      return [null, null, (fnName + "@" + al_str(lastIdx) + ": conditional branch falls off end of function without ret/jmp/trap")];
    } else {
      const k = xavLblKey(nth(2n, ins));
      if (l2b.has(k)) {
        return [cons(l2b.get(k), fall), null, null];
      } else {
        return [fall, null, null];
      }
    }
  } else if ((op === 21n)) {
    return [null, null, null];
  } else if ((op === 60n)) {
    const tlbl = xavJtblLabelAt(imap, s, lastIdx, nth(1n, ins));
    if ((tlbl === null)) {
      return [null, null, null];
    } else {
      const js = xavJtblSuccs(tlbl, llist, l2b);
      if ((js === null)) {
        return [null, null, null];
      } else {
        return [js, true, null];
      }
    }
  } else if (((op === 9n) && al_truthy(xavTrapLabelP(nth(1n, ins))))) {
    return [null, null, null];
  } else {
    if ((!al_truthy(hasFall))) {
      return [null, null, (fnName + "@" + al_str(lastIdx) + ": control falls off end of function without ret/jmp/trap")];
    } else {
      return [fall, null, null];
    }
  }
}

