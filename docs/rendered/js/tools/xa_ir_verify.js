// [Alien pure view (js) | 400 fns, 0 structs | 51 effectful]
// effects: sys-exec=5, spawn=1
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

/** Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts)`. */
/** @param {unknown} fents @param {XaiStrSet} m @returns {XaiStrSet} */
function xavAmirCollectCodeLbls(fents, m) {
  if ((!pairp(fents))) {
    return m;
  } else {
    const fe = head(fents);
    const m1 = ((pairp(fe) && (!(nth(0n, fe) === null))) ? mapPut(m, xavLblKey(al_str(nth(0n, fe))), true) : m);
    const m2 = ((pairp(fe) && (xavListLen(fe) === 5n)) ? xavCollectCodeLblsInsts(nth(4n, fe), m1) : m1);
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

/** Identifies the checked signed integer unboxers whose result stays raw in rax. */
function xavRtI64UnboxP(tgt) {
  return (al_equal(tgt, "rt_val_to_i64") || al_equal(tgt, "rt_val_to_raw_i64"));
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
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_find",
    "rt_b_u8_vec_sum",
    "rt_b_nth",
    "rt_b_assoc",
    "rt_b_member",
    "rt_b_map_get_raw",
    "rt_b_map_has_raw",
    "rt_b_map_has_sym_raw",
    "rt_map_get_str_range",
    "rt_b_string_eq_at",
    "rt_b_string_find",
    "rt_b_slice_eq",
    "rt_str_range_eq",
    "rt_b_f64_eq",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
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
  const m3 = mapPut(m2, "rt_b_f64_vec_sum", 31n);
  const m4 = mapPut(m3, "rt_b_f64_vec_dot", 63n);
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

/**
 * Resolve a memory-access base register to its entry_rsp-relative offset (`i64`), `'raw` (unframed rbp or
 * unknown stack offset), or `nil` when the register is not known to be rbp/rsp-derived (R2-03).
 */
/** @param {bigint} base @param {bigint} rsp @param {boolean} framed @param {XaiFpMap} fpm */
function xavFpBaseEa(base, rsp, framed, fpm) {
  if ((base === 4n)) {
    return rsp;
  } else if ((base === 5n)) {
    if (al_truthy(framed)) {
      return -8n;
    } else {
      return sym("raw");
    }
  } else if (fpm.has(base)) {
    return fpm.get(base);
  } else {
    return null;
  }
}

/** Delete every register whose bit is set in `mask` from `fpm` (skipping the scan when `fpm` is empty). */
/** @param {XaiFpMap} fpm @param {bigint} mask @param {bigint} r @returns {XaiFpMap} */
function xavFpmDelMaskLoop(fpm, mask, r) {
  if (((r >= 16n) || (al_len(fpm) === 0n))) {
    return fpm;
  } else if (((!((mask & xavBit(r)) === 0n)) && fpm.has(r))) {
    return xavFpmDelMaskLoop(mapDel(fpm, r), mask, al_wrap((r + 1n)));
  } else {
    return xavFpmDelMaskLoop(fpm, mask, al_wrap((r + 1n)));
  }
}

/** Clear every GPR in bitmask `mask` from the rbp/rsp-derived pointer map `fpm`. */
/** @param {XaiFpMap} fpm @param {bigint} mask @returns {XaiFpMap} */
function xavFpmDelMask(fpm, mask) {
  if (((mask === 0n) || (al_len(fpm) === 0n))) {
    return fpm;
  } else {
    return xavFpmDelMaskLoop(fpm, mask, 0n);
  }
}

/** Add a bounded integer displacement `imm` to a tracked stack-pointer offset `base-ea`, yielding `'raw` on overflow or unknown base. */
function xavFpmAddOff(baseEa, imm) {
  if ((numberp(baseEa) &&
    numberp(imm) &&
    (baseEa >= -1000000000n) &&
    (baseEa <= 1000000000n) &&
    (imm >= -1000000000n) &&
    (imm <= 1000000000n))) {
    return al_wrap((baseEa + imm));
  } else {
    return sym("raw");
  }
}

/**
 * Advance the rbp/rsp-derived pointer-copy map across one non-call instruction: tracks `mov`, `lea`, `add`/`sub`,
 * bitwise ops on stack copies, `cmovcc`, and `lea-sib`, clearing any other written register from `fpm`.
 */
/** @param {readonly unknown[]} ins @param {bigint} rsp @param {boolean} framed @param {XaiFpMap} fpm @param {bigint} wmask @returns {XaiFpMap} */
function xavStepFpm(ins, rsp, framed, fpm, wmask) {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else {
        const src = xavFpBaseEa(s, rsp, framed, fpm);
        if ((!(src === null))) {
          return mapPut(fpm, d, src);
        } else if (fpm.has(d)) {
          return mapDel(fpm, d);
        } else {
          return fpm;
        }
      }
    }
    case 14n:
    {
      const d = nth(1n, ins);
      const base = nth(2n, ins);
      const disp = nth(3n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else {
        const be = xavFpBaseEa(base, rsp, framed, fpm);
        if ((!(be === null))) {
          return mapPut(fpm, d, xavFpmAddOff(be, disp));
        } else if (fpm.has(d)) {
          return mapDel(fpm, d);
        } else {
          return fpm;
        }
      }
    }
    case 11n:
    {
      const d = nth(1n, ins);
      const imm = nth(2n, ins);
      if (((!(d === 4n)) && (!(d === 5n)) && fpm.has(d))) {
        return mapPut(fpm, d, xavFpmAddOff(fpm.get(d), imm));
      } else {
        return xavFpmDelMask(fpm, wmask);
      }
    }
    case 12n:
    {
      const d = nth(1n, ins);
      const imm = nth(2n, ins);
      if (((!(d === 4n)) && (!(d === 5n)) && fpm.has(d))) {
        const neg = (
          (numberp(imm) && (imm >= -1000000000n) && (imm <= 1000000000n))
            ? al_wrap((0n - imm))
            : sym("raw")
        );
        return mapPut(fpm, d, xavFpmAddOff(fpm.get(d), neg));
      } else {
        return xavFpmDelMask(fpm, wmask);
      }
    }
    case 23n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else if ((fpm.has(d) || (!(xavFpBaseEa(s, rsp, framed, fpm) === null)))) {
        return mapPut(fpm, d, sym("raw"));
      } else {
        return fpm;
      }
    }
    case 24n:
    case 27n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else if ((d === s)) {
        if (fpm.has(d)) {
          return mapDel(fpm, d);
        } else {
          return fpm;
        }
      } else if (fpm.has(d)) {
        return mapPut(fpm, d, sym("raw"));
      } else {
        return fpm;
      }
    }
    case 25n:
    case 26n:
    case 31n:
    case 32n:
    case 33n:
    {
      const d = nth(1n, ins);
      if (((!(d === 4n)) && (!(d === 5n)) && fpm.has(d))) {
        return mapPut(fpm, d, sym("raw"));
      } else {
        return xavFpmDelMask(fpm, wmask);
      }
    }
    case 76n:
    {
      const d = nth(2n, ins);
      const s = nth(3n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else {
        const da = (fpm.has(d) ? fpm.get(d) : null);
        const sa = xavFpBaseEa(s, rsp, framed, fpm);
        if (((da === null) && (sa === null))) {
          return fpm;
        } else if (al_equal(da, sa)) {
          return mapPut(fpm, d, da);
        } else {
          return mapPut(fpm, d, sym("raw"));
        }
      }
    }
    case 148n:
    {
      const d = nth(1n, ins);
      if (((d === 4n) || (d === 5n))) {
        return xavFpmDelMask(fpm, wmask);
      } else if (((!(xavFpBaseEa(nth(2n, ins), rsp, framed, fpm) === null)) ||
        (!(xavFpBaseEa(nth(3n, ins), rsp, framed, fpm) === null)))) {
        return mapPut(fpm, d, sym("raw"));
      } else {
        return xavFpmDelMask(fpm, wmask);
      }
    }
    default:
    {
      return xavFpmDelMask(fpm, wmask);
    }
  }
}

/** Join two rbp/rsp-derived pointer maps at a CFG merge: identical offsets survive, any disagreement widens to `'raw`. */
/** @param {XaiIntList} ks @param {XaiFpMap} a @param {XaiFpMap} b @param {XaiFpMap} acc @returns {XaiFpMap} */
function xavFpmMergeKeys(ks, a, b, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const inA = al_bool(a.has(k));
    const inB = al_bool(b.has(k));
    const v = ((al_truthy(inA) && al_truthy(inB) && al_equal(a.get(k), b.get(k))) ? a.get(k) : sym("raw"));
    return xavFpmMergeKeys(tail(ks), a, b, mapPut(acc, k, v));
  }
}

/** Merge two `fp-map` instances monotonically across a CFG join (lattice height 2 per register: absent < offset < `'raw`). */
/** @param {XaiFpMap} a @param {XaiFpMap} b @returns {XaiFpMap} */
function xavFpmMerge(a, b) {
  if (((al_len(a) === 0n) && (al_len(b) === 0n))) {
    return a;
  } else {
    return xavFpmMergeKeys(mapKeys(b), a, b, xavFpmMergeKeys(mapKeys(a), a, b, new Map()));
  }
}

/** Test whether a bit is set in the abstract state's frame/provenance flags word. */
/** @param {bigint} flags @param {bigint} bit @returns {boolean} */
function xavFlagP(flags, bit) {
  return al_bool((!((flags & bit) === 0n)));
}

/** Set a bit in the abstract state's frame/provenance flags word. */
/** @param {bigint} flags @param {bigint} bit @returns {bigint} */
function xavFlagSet(flags, bit) {
  return (flags | bit);
}

/** Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept). */
/** @param {bigint} flags @param {bigint} bit @returns {bigint} */
function xavFlagClr(flags, bit) {
  return (flags & (bit ^ -1n));
}

/** Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word. */
/** @param {bigint} vk @param {bigint} r @returns {bigint} */
function xavVkGet(vk, r) {
  return ((vk >> (al_wrap((r << 1n)) & 63n)) & 3n);
}

/** Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word. */
/** @param {bigint} vk @param {bigint} r @param {bigint} v @returns {bigint} */
function xavVkSet(vk, r, v) {
  const sh = al_wrap((r << 1n));
  const clr = ((al_wrap((3n << (sh & 63n))) ^ 4294967295n) & 4294967295n);
  return ((vk & clr) | al_wrap(((v & 3n) << (sh & 63n))));
}

/** Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2) */
/** @param {bigint} v @returns {bigint} */
function xavVkRank(v) {
  switch (v) {
    case 1n:
    {
      return 0n;
    }
    case 3n:
    {
      return 1n;
    }
    case 0n:
    {
      return 2n;
    }
    default:
    {
      return 3n;
    }
  }
}

/** Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw). */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function xavVkJoin1(a, b) {
  if ((a === b)) {
    return a;
  } else if ((xavVkRank(a) >= xavVkRank(b))) {
    return a;
  } else {
    return b;
  }
}

/**
 * Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
 * the original high bit is the low rank bit. Select the right lane only when its rank is larger.
 */
/** @param {bigint} v1 @param {bigint} v2 @returns {bigint} */
function xavVkJoin(v1, v2) {
  const diff = (v1 ^ v2);
  const hiDiff = (diff & 1431655765n);
  const rightHiWins = (v1 & hiDiff);
  const rightLoWins = ((v2 >> 1n) & (diff >> 1n));
  const right = (rightHiWins | (rightLoWins & (1431655765n ^ hiDiff)));
  const lanes = (right | al_wrap((right << 1n)));
  return (v1 ^ (lanes & diff));
}

/** Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction */
function xavInstRwMasks(ins) {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 20n:
    case 21n:
    case 46n:
    case 47n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 75n:
    case 105n:
    {
      return [0n, 0n, 0n, 0n];
    }
    case 1n:
    {
      return [xavBit(nth(2n, ins)), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    {
      return [xavBit(nth(2n, ins)), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 3n:
    case 39n:
    case 136n:
    {
      return [(xavBit(nth(1n, ins)) | xavBit(nth(3n, ins))), 0n, 0n, 0n];
    }
    case 142n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    case 4n:
    case 15n:
    case 16n:
    case 70n:
    {
      return [0n, xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 9n:
    {
      return [0n, 0n, 0n, 0n];
    }
    case 10n:
    case 13n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 137n:
    case 138n:
    {
      const b = xavBit(nth(1n, ins));
      return [b, b, 0n, 0n];
    }
    case 17n:
    case 71n:
    {
      return [xavBit(nth(2n, ins)), 0n, 0n, 0n];
    }
    case 18n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    case 19n:
    {
      return [0n, xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 22n:
    case 28n:
    {
      return [(xavBit(nth(1n, ins)) | xavBit(nth(2n, ins))), 0n, 0n, 0n];
    }
    case 24n:
    case 27n:
    case 163n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if ((d === s)) {
        return [0n, xavBit(d), 0n, 0n];
      } else {
        return [(xavBit(d) | xavBit(s)), xavBit(d), 0n, 0n];
      }
    }
    case 23n:
    case 25n:
    case 26n:
    case 29n:
    case 30n:
    case 37n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return [(xavBit(d) | xavBit(s)), xavBit(d), 0n, 0n];
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    {
      return [(xavBit(nth(2n, ins)) | xavBit(nth(3n, ins))), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 41n:
    case 43n:
    case 45n:
    {
      return [(xavBit(nth(1n, ins)) | (xavBit(nth(2n, ins)) | xavBit(nth(3n, ins)))), 0n, 0n, 0n];
    }
    case 52n:
    {
      return [1n, 4n, 0n, 0n];
    }
    case 53n:
    {
      return [1n, 2051n, 0n, 0n];
    }
    case 54n:
    case 55n:
    {
      return [194n, 194n, 0n, 0n];
    }
    case 56n:
    case 69n:
    case 78n:
    case 139n:
    {
      return [xavBit(nth(2n, ins)), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 57n:
    case 58n:
    case 67n:
    {
      return [(xavBit(nth(1n, ins)) | 2n), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 59n:
    case 60n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    case 63n:
    case 64n:
    {
      return [(1n | xavBit(nth(1n, ins))), 5n, 0n, 0n];
    }
    case 65n:
    case 66n:
    {
      return [(5n | xavBit(nth(1n, ins))), 5n, 0n, 0n];
    }
    case 68n:
    {
      return [0n, 5n, 0n, 0n];
    }
    case 72n:
    case 73n:
    {
      return [(xavBit(nth(1n, ins)) | xavBit(nth(3n, ins))), xavBit(nth(3n, ins)), 0n, 0n];
    }
    case 74n:
    {
      return [(1n | (xavBit(nth(1n, ins)) | xavBit(nth(3n, ins)))), 1n, 0n, 0n];
    }
    case 76n:
    {
      const d = nth(2n, ins);
      const s = nth(3n, ins);
      return [(xavBit(d) | xavBit(s)), xavBit(d), 0n, 0n];
    }
    case 77n:
    {
      return [xavBit(nth(2n, ins)), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 79n:
    case 92n:
    {
      return [xavBit(nth(2n, ins)), 0n, 0n, xavBit(nth(1n, ins))];
    }
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    {
      return [0n, xavBit(nth(1n, ins)), xavBit(nth(2n, ins)), 0n];
    }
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
    {
      return [xavBit(nth(2n, ins)), 0n, 0n, xavBit(nth(1n, ins))];
    }
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 118n:
    case 119n:
    case 153n:
    case 154n:
    case 156n:
    case 157n:
    case 159n:
    case 160n:
    case 179n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return [0n, 0n, (xavBit(d) | xavBit(s)), xavBit(d)];
    }
    case 90n:
    case 94n:
    case 116n:
    case 117n:
    case 133n:
    case 152n:
    case 155n:
    {
      return [0n, 0n, xavBit(nth(2n, ins)), xavBit(nth(1n, ins))];
    }
    case 158n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return [0n, 0n, (1n | (xavBit(d) | xavBit(s))), xavBit(d)];
    }
    case 91n:
    {
      return [0n, 0n, (xavBit(nth(1n, ins)) | xavBit(nth(2n, ins))), 0n];
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return [xavBit(nth(1n, ins)), 0n, xavBit(nth(3n, ins)), 0n];
    }
    case 103n:
    {
      return [3n, 15n, 0n, 0n];
    }
    case 104n:
    {
      return [2n, 5n, 0n, 0n];
    }
    case 108n:
    case 109n:
    case 123n:
    case 124n:
    case 129n:
    case 130n:
    case 131n:
    {
      return [0n, 0n, (xavBit(nth(2n, ins)) | xavBit(nth(3n, ins))), xavBit(nth(1n, ins))];
    }
    case 110n:
    case 125n:
    case 161n:
    case 162n:
    {
      return [0n, 0n, (xavBit(nth(1n, ins)) | (xavBit(nth(2n, ins)) | xavBit(nth(3n, ins)))), xavBit(nth(1n, ins))];
    }
    case 112n:
    {
      return [0n, 0n, xavBit(nth(2n, ins)), xavBit(nth(1n, ins))];
    }
    case 113n:
    {
      const d = nth(1n, ins);
      const s1 = nth(2n, ins);
      const s2 = nth(3n, ins);
      if ((s1 === s2)) {
        return [0n, 0n, 0n, xavBit(d)];
      } else {
        return [0n, 0n, (xavBit(s1) | xavBit(s2)), xavBit(d)];
      }
    }
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 173n:
    {
      return [0n, 0n, xavBit(nth(2n, ins)), xavBit(nth(1n, ins))];
    }
    case 168n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if ((d === s)) {
        return [0n, 0n, 0n, xavBit(d)];
      } else {
        return [0n, 0n, (xavBit(d) | xavBit(s)), xavBit(d)];
      }
    }
    case 169n:
    case 170n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return [0n, 0n, (xavBit(d) | xavBit(s)), xavBit(d)];
    }
    case 171n:
    {
      return [xavBit(nth(2n, ins)), 0n, 0n, xavBit(nth(1n, ins))];
    }
    case 172n:
    case 174n:
    {
      return [0n, 0n, (xavBit(nth(2n, ins)) | xavBit(nth(3n, ins))), xavBit(nth(1n, ins))];
    }
    case 175n:
    case 176n:
    {
      return [0n, 0n, (xavBit(nth(1n, ins)) | (xavBit(nth(2n, ins)) | xavBit(nth(3n, ins)))), xavBit(nth(1n, ins))];
    }
    case 177n:
    {
      return [0n, xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 178n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    default:
    {
      return [0n, 0n, 0n, 0n];
    }
  }
}

/** Find first set bit index in 16-bit mask (for diagnostic reporting) */
/** @param {bigint} mask @param {bigint} i @returns {bigint} */
function xavFirstBitLoop(mask, i) {
  if ((i >= 16n)) {
    return -1n;
  } else if ((!((mask & al_wrap((1n << (i & 63n)))) === 0n))) {
    return i;
  } else {
    return xavFirstBitLoop(mask, al_wrap((i + 1n)));
  }
}

/** Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40] */
/** @param {boolean} framed @param {bigint} nslots @param {bigint} off @returns {boolean} */
function xavIsGcSlotP(framed, nslots, off) {
  return (
    al_truthy(framed)
      ? (
        al_bool((nslots > 3n)) &&
        (al_bool((off <= -40n)) && al_bool((off >= al_wrap((-8n * al_wrap((nslots + 1n)))))))
      )
      : null
  );
}

/** Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask */
/** @param {bigint} x @returns {bigint} */
function xavAlignDown8(x) {
  return (x & -8n);
}

/** Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi) */
/** @param {bigint} slot @param {bigint} endSlot @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavTaintGcLoop(slot, endSlot, rslots) {
  if ((slot > endSlot)) {
    return rslots;
  } else {
    return xavTaintGcLoop(al_wrap((slot + 8n)), endSlot, mapPut(rslots, slot, true));
  }
}

/**
 * Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
 * while a partially covered 'uninit slot stays 'uninit so its unwritten or stale bytes remain unreadable.
 */
/** @param {bigint} slot @param {bigint} endSlot @param {bigint} lo @param {bigint} hi @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavTaintStoreLoop(slot, endSlot, lo, hi, rslots) {
  if ((slot > endSlot)) {
    return rslots;
  } else {
    return xavTaintStoreLoop(al_wrap((slot + 8n)), endSlot, lo, hi, (
      (((slot < lo) || (al_wrap((slot + 8n)) > hi)) && al_eq(rslots.get(slot), sym("uninit")))
        ? rslots
        : mapPut(rslots, slot, true)
    ));
  }
}

/**
 * Clip a stack store span [lo, hi) below the frame header (-32) and apply coverage-aware raw tainting at any depth: a
 * raw store far below the GC window still taints its slot, so a later 8-byte reload of it is raw, never "any".
 */
/** @param {bigint} lo @param {bigint} hi @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavTaintStoreRange(lo, hi, rslots) {
  const ahi = ((hi < -32n) ? hi : -32n);
  if ((lo >= ahi)) {
    return rslots;
  } else {
    return xavTaintStoreLoop(xavAlignDown8(lo), xavAlignDown8(al_wrap((ahi - 1n))), lo, hi, rslots);
  }
}

/**
 * Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); with KEEP-RAW,
 * slots already known to hold raw values stay raw.
 */
function xavUninitRangeLoop(off, end, rslots, keepRaw) {
  if ((off < end)) {
    return rslots;
  } else {
    return xavUninitRangeLoop(al_wrap((off - 8n)), end, (
      (al_truthy(keepRaw) && al_eq(rslots.get(off), true))
        ? rslots
        : mapPut(rslots, off, sym("uninit"))
    ), keepRaw);
  }
}

/**
 * Value kind of an 8-byte load from the frame slot at rbp offset ROFF (tracked when 8-aligned and <= TOP): 'nfx is a
 * tagged pointer (1) and a raw tag is raw (2). An 'uninit GC slot of the counted window (GC-P: never written, or not
 * scanned by the last GC) holds garbage, never a root, so it is raw (2); an 'uninit spill slot outside the window keeps
 * "any" (3), as the allocator spills only non-pointer values there (a fixnum may live across a GC call unscanned).
 * Other tracked slots are "any" (3) unless GC-P marks a scanned root (1). Above TOP, the frame header words (GC count
 * word [rbp-8], saved rbp [rbp+0], return address [rbp+8]) are raw machine words (2) and only the caller's stack
 * arguments ([rbp+16] and up) are "any" (3). A misaligned load splices the bytes of two slots: raw (2).
 */
/** @param {bigint} roff @param {bigint} top @param {XaiRslotsMap} rslots @param {boolean} gcP @returns {bigint} */
function xavFrameLoadKind(roff, top, rslots, gcP) {
  if ((!((roff & 7n) === 0n))) {
    return 2n;
  } else if ((roff > top)) {
    if (((roff >= -8n) && (roff < 16n))) {
      return 2n;
    } else {
      return 3n;
    }
  } else {
    const rtag = rslots.get(roff);
    if ((al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx")))) {
      return 1n;
    } else if (al_eq(rtag, sym("uninit"))) {
      if (al_truthy(gcP)) {
        return 2n;
      } else {
        return 3n;
      }
    } else if ((!(rtag === null))) {
      return 2n;
    } else if (al_truthy(gcP)) {
      return 1n;
    } else {
      return 3n;
    }
  }
}

/**
 * Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
 * have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
 */
function xavHi(flags) {
  return (flags >> 16n);
}

/** Replace HI in a frame flags word. */
function xavHiSet(flags, h) {
  return ((flags & 65535n) | al_wrap((h << 16n)));
}

/**
 * Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
 *   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
 *          5=flt/simd-store, 6=sib-load, 7=sib-store
 */
function xavMemAccessInfo(ins) {
  const op = head(ins);
  switch (op) {
    case 2n:
    {
      return [1n, nth(2n, ins), nth(3n, ins), 8n];
    }
    case 135n:
    {
      return [1n, nth(2n, ins), nth(3n, ins), 4n];
    }
    case 136n:
    {
      return [4n, nth(1n, ins), nth(2n, ins), 4n];
    }
    case 38n:
    {
      return [1n, nth(2n, ins), nth(3n, ins), 1n];
    }
    case 81n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 16n];
    }
    case 95n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 8n];
    }
    case 97n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 16n];
    }
    case 106n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 32n];
    }
    case 111n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 8n];
    }
    case 114n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 4n];
    }
    case 121n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 32n];
    }
    case 134n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 16n];
    }
    case 171n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 16n];
    }
    case 126n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 4n];
    }
    case 127n:
    {
      return [2n, nth(2n, ins), nth(3n, ins), 32n];
    }
    case 3n:
    {
      return [3n, nth(1n, ins), nth(2n, ins), 8n];
    }
    case 142n:
    {
      return [3n, nth(1n, ins), nth(2n, ins), 8n];
    }
    case 39n:
    {
      return [4n, nth(1n, ins), nth(2n, ins), 1n];
    }
    case 72n:
    case 73n:
    case 74n:
    {
      return [4n, nth(1n, ins), nth(2n, ins), 8n];
    }
    case 96n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 8n];
    }
    case 98n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 16n];
    }
    case 151n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 16n];
    }
    case 107n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 32n];
    }
    case 115n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 4n];
    }
    case 122n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 32n];
    }
    case 128n:
    {
      return [5n, nth(1n, ins), nth(2n, ins), 32n];
    }
    case 40n:
    {
      return [6n, nth(2n, ins), 0n, 1n];
    }
    case 42n:
    {
      return [6n, nth(2n, ins), 0n, 4n];
    }
    case 44n:
    {
      return [6n, nth(2n, ins), 0n, 8n];
    }
    case 120n:
    {
      return [6n, nth(2n, ins), 0n, 4n];
    }
    case 41n:
    {
      return [7n, nth(1n, ins), 0n, 1n];
    }
    case 43n:
    {
      return [7n, nth(1n, ins), 0n, 4n];
    }
    case 45n:
    {
      return [7n, nth(1n, ins), 0n, 8n];
    }
    default:
    {
      return [0n, 0n, 0n, 0n];
    }
  }
}

/**
 * Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag).
 * Excludes all defined .text code labels (code-lbls) and xfn_* / xfn:* prefixes so raw code pointers cannot be laundered!
 */
/** @param {bigint} tag @param {XaiStrSet} codeLbls @returns {boolean} */
function xavStaticDataTagP(lbl, tag, codeLbls) {
  if (((!stringp(lbl)) ||
    ((!(codeLbls === null)) && codeLbls.has(xavLblKey(lbl))) ||
    al_truthy(xavStrStartsWithP(lbl, "xfn_")) ||
    al_truthy(xavStrStartsWithP(lbl, "xfn:")) ||
    al_truthy(xavStrContainsP(lbl, "_xfn_")) ||
    al_truthy(xavStrContainsP(lbl, "_xfn:")))) {
    return null;
  } else {
    switch (tag) {
      case 2n:
      {
        return al_or(
          xavStrStartsWithP(lbl, "xstr_"),
          () => al_or(
            xavStrStartsWithP(lbl, "xbx_db_"),
            () => al_or(xavStrContainsP(lbl, "_xstr_"), () => xavStrContainsP(lbl, "_xbx_db_"))
          )
        );
      }
      case 4n:
      {
        return al_or(
          xavStrStartsWithP(lbl, "xclo_"),
          () => al_or(
            xavStrStartsWithP(lbl, "xclo:"),
            () => al_or(
              xavStrStartsWithP(lbl, "rt_clo_"),
              () => al_or(xavStrContainsP(lbl, "_xclo_"), () => xavStrContainsP(lbl, "_xclo:"))
            )
          )
        );
      }
      case 5n:
      {
        return al_or(
          xavStrStartsWithP(lbl, "xbx_df64_"),
          () => al_or(
            xavStrStartsWithP(lbl, "xbx_dtv_"),
            () => al_or(xavStrContainsP(lbl, "_xbx_df64_"), () => xavStrContainsP(lbl, "_xbx_dtv_"))
          )
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals) */
function xavRripNonfxLblP(lbl) {
  return (
    stringp(lbl)
      ? (
        al_equal(lbl, "rt_val_t")
          ? true
          : (
            al_equal(lbl, "rt_val_empty_str")
              ? true
              : al_or(
                xavStrStartsWithP(lbl, "xsym_"),
                () => al_or(
                  xavStrStartsWithP(lbl, "xbig_"),
                  () => al_or(
                    xavStrStartsWithP(lbl, "xq_"),
                    () => al_or(
                      xavStrContainsP(lbl, "_xsym_"),
                      () => al_or(xavStrContainsP(lbl, "_xbig_"), () => xavStrContainsP(lbl, "_xq_"))
                    )
                  )
                )
              )
          )
      )
      : null
  );
}

/** Runtime helpers known to return non-fixnum tagged pointers (never fixnums) */
function xavRtNonfxRetP(tgt) {
  return (
    stringp(tgt) &&
    (
      al_equal(tgt, "rt_b_cons") ||
      (
        al_equal(tgt, "rt_alloc_clo") ||
        (
          al_equal(tgt, "rt_make_clo") ||
          (
            al_equal(tgt, "rt_b_vec") ||
            (
              al_equal(tgt, "rt_b_cat") ||
              (
                al_equal(tgt, "rt_b_str") ||
                (al_equal(tgt, "rt_b_list") || (al_equal(tgt, "rt_b_map") || al_equal(tgt, "rt_b_f64_box")))
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
 * raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
 * Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
 */
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevNfx @param {bigint} rsp @param {boolean} framed @param {bigint} nslots @param {bigint} vk @param {XaiRslotsMap} rslots @param {boolean} r10Alloc @param {bigint} nfx @param {XaiStrSet} codeLbls @param {XaiFpMap} fpm */
function xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, r10Alloc, nfx, codeLbls, fpm) {
  const op = head(ins);
  switch (op) {
    case 38n:
    case 40n:
    case 42n:
    case 56n:
    case 69n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 138n:
    case 139n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 53n:
    {
      return [xavVkSet(vk, 0n, 2n), rslots, xavNfxClr(nfx, 0n)];
    }
    case 35n:
    case 36n:
    {
      const dst = nth(1n, ins);
      const cnt = nth(2n, ins);
      const isPow2Mod = (
        al_bool((op === 35n)) &&
        (
          al_bool((!(prevIns === null))) &&
          (
            al_bool((head(prevIns) === 34n)) &&
            (
              al_bool((nth(1n, prevIns) === dst)) &&
              (
                al_bool((nth(2n, prevIns) === cnt)) &&
                (al_bool((xavVkGet(prevVk, dst) === 1n)) && al_bool((!(al_truthy(xavNfxP(prevNfx, dst))))))
              )
            )
          )
        )
      );
      if ((cnt === 0n)) {
        return [vk, rslots, nfx];
      } else if (al_truthy(isPow2Mod)) {
        return [xavVkSet(vk, dst, 1n), rslots, xavNfxClr(nfx, dst)];
      } else {
        return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
      }
    }
    case 58n:
    case 67n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 34n:
    {
      const dst = nth(1n, ins);
      const cnt = (nth(2n, ins) & 63n);
      const cur = xavVkGet(vk, dst);
      const k = ((cnt === 0n) ? cur : ((cnt >= 3n) ? 1n : (((cur === 2n) || al_truthy(xavNfxP(nfx, dst))) ? 2n : ((cur === 1n) ? 1n : 3n))));
      const nnfx = ((cnt === 0n) ? nfx : xavNfxClr(nfx, dst));
      return [xavVkSet(vk, dst, k), rslots, nnfx];
    }
    case 52n:
    {
      return [xavVkSet(vk, 2n, 2n), rslots, xavNfxClr(nfx, 2n)];
    }
    case 65n:
    case 66n:
    case 68n:
    {
      return [xavVkSet(xavVkSet(vk, 0n, 2n), 2n, 2n), rslots, xavNfxClr(xavNfxClr(nfx, 0n), 2n)];
    }
    case 77n:
    {
      const dst = nth(1n, ins);
      const src = nth(2n, ins);
      const imm = nth(3n, ins);
      const sk = xavVkGet(vk, src);
      const k = (((imm & 7n) === 0n) ? 1n : (((sk === 2n) || al_truthy(xavNfxP(nfx, src))) ? 2n : ((sk === 1n) ? 1n : 3n)));
      return [xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst)];
    }
    case 4n:
    {
      const dst = nth(1n, ins);
      const imm = nth(2n, ins);
      const isNil = al_equal(imm, 7n);
      const k = ((al_truthy(isNil) || al_equal(al_mod(imm, 8n), 0n)) ? 1n : 2n);
      return [xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, isNil)];
    }
    case 16n:
    {
      const dst = nth(1n, ins);
      const lbl = nth(2n, ins);
      return [xavVkSet(vk, dst, 1n), rslots, xavNfxPut(nfx, dst, xavRripNonfxLblP(lbl))];
    }
    case 15n:
    {
      const dst = nth(1n, ins);
      return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
    }
    case 14n:
    {
      const dst = nth(1n, ins);
      const base = nth(2n, ins);
      const disp = nth(3n, ins);
      const lo = (disp & 7n);
      const bk = xavVkGet(vk, base);
      const bnfx = xavNfxP(nfx, base);
      const isStaticTag = (
        (!(prevIns === null))
          ? (
            (head(prevIns) === 15n)
              ? ((nth(1n, prevIns) === base) ? xavStaticDataTagP(nth(2n, prevIns), disp, codeLbls) : null)
              : null
          )
          : null
      );
      const isPtrTag = (
        al_truthy(isStaticTag)
          ? isStaticTag
          : (
            ((base === 12n) && (!(lo === 0n)))
              ? true
              : ((base === 10n) ? ((!(lo === 0n)) ? r10Alloc : null) : null)
          )
      );
      const k = (al_truthy(isPtrTag) ? 1n : (((base === 12n) && (lo === 0n)) ? 2n : ((bk === 2n) ? 2n : ((!(lo === 0n)) ? 2n : ((al_truthy(bnfx) && (!(disp === 0n))) ? 2n : ((bk === 1n) ? 1n : 3n))))));
      const dnfx = (
        al_truthy(isPtrTag)
          ? isPtrTag
          : (al_truthy(bnfx) ? (al_bool((disp === 0n)) && al_bool((!(k === 2n)))) : null)
      );
      return [xavVkSet(vk, dst, k), rslots, xavNfxPut(nfx, dst, dnfx)];
    }
    case 1n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return [xavVkSet(vk, d, xavVkGet(vk, s)), rslots, xavNfxPut(nfx, d, xavNfxP(nfx, s))];
    }
    case 2n:
    {
      const dst = nth(1n, ins);
      const base = nth(2n, ins);
      const off = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if (al_eq(be, sym("raw"))) {
        return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
      } else if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [xavVkSet(vk, dst, xavFrameLoadKind(roff, -40n, rslots, xavIsGcSlotP(framed, nslots, roff))), rslots, xavNfxPut(nfx, dst, (al_bool(((roff & 7n) === 0n)) && al_eq(rslots.get(roff), sym("nfx"))))];
      } else if (numberp(be)) {
        return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
      } else {
        return [xavVkSet(vk, dst, 3n), rslots, xavNfxClr(nfx, dst)];
      }
    }
    case 3n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const src = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        if ((((roff & 7n) === 0n) && (roff <= -40n))) {
          const sk = xavVkGet(vk, src);
          if (((sk === 2n) || (sk === 0n))) {
            return [vk, mapPut(rslots, roff, true), nfx];
          } else if (al_truthy(xavNfxP(nfx, src))) {
            return [vk, mapPut(rslots, roff, sym("nfx")), nfx];
          } else {
            return [vk, (rslots.has(roff) ? mapDel(rslots, roff) : rslots), nfx];
          }
        } else {
          return [vk, xavTaintStoreRange(roff, al_wrap((roff + 8n)), rslots), nfx];
        }
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 142n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const imm = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        if ((((roff & 7n) === 0n) && (roff <= -40n))) {
          return [vk, (al_equal(imm, 7n) ? mapPut(rslots, roff, sym("nfx")) : (((imm & 7n) === 0n) ? (rslots.has(roff) ? mapDel(rslots, roff) : rslots) : mapPut(rslots, roff, true))), nfx];
        } else {
          return [vk, xavTaintStoreRange(roff, al_wrap((roff + 8n)), rslots), nfx];
        }
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 39n:
    case 136n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const width = ((op === 136n) ? 4n : 1n);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [vk, xavTaintStoreRange(roff, al_wrap((roff + width)), rslots), nfx];
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 72n:
    case 73n:
    case 74n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const d = ((op === 74n) ? 0n : nth(3n, ins));
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      const fp = (al_truthy(framed) ? numberp(be) : null);
      const roff = (al_truthy(fp) ? al_wrap((al_wrap((be + off)) + 8n)) : 0n);
      const dk = (al_eq(be, sym("raw")) ? 2n : (al_truthy(fp) ? xavFrameLoadKind(roff, -40n, rslots, xavIsGcSlotP(framed, nslots, roff)) : (numberp(be) ? 2n : 3n)));
      const dnfx = (al_truthy(fp) ? (al_bool(((roff & 7n) === 0n)) && al_eq(rslots.get(roff), sym("nfx"))) : null);
      const nrslots = (al_truthy(fp) ? xavTaintStoreRange(roff, al_wrap((roff + 8n)), rslots) : rslots);
      return [xavVkSet(vk, d, dk), nrslots, xavNfxPut(nfx, d, dnfx)];
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const width = (() => {
        switch (op) {
          case 115n:
          {
            return 4n;
          }
          case 96n:
          {
            return 8n;
          }
          case 98n:
          case 151n:
          {
            return 16n;
          }
          default:
          {
            return 32n;
          }
        }
      })();
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [vk, xavTaintStoreRange(roff, al_wrap((roff + width)), rslots), nfx];
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 11n:
    case 12n:
    case 32n:
    case 33n:
    {
      const dst = nth(1n, ins);
      const imm = nth(2n, ins);
      const cur = xavVkGet(vk, dst);
      const dnfx = xavNfxP(nfx, dst);
      const isStaticTag = (
        (op === 11n)
          ? (
            (!(prevIns === null))
              ? (
                (head(prevIns) === 15n)
                  ? ((nth(1n, prevIns) === dst) ? xavStaticDataTagP(nth(2n, prevIns), imm, codeLbls) : null)
                  : null
              )
              : null
          )
          : null
      );
      const isAllocTag = (
        (op === 11n)
          ? (
            (dst === 10n)
              ? (al_truthy(r10Alloc) ? (al_bool((imm >= 1n)) && al_bool((imm <= 6n))) : null)
              : null
          )
          : null
      );
      const k = ((al_truthy(isStaticTag) || al_truthy(isAllocTag)) ? 1n : ((cur === 2n) ? 2n : ((!((imm & 7n) === 0n)) ? 2n : ((al_truthy(dnfx) && (!(al_equal(imm, 0n)))) ? 2n : cur))));
      const nnfx = ((al_truthy(isStaticTag) || al_truthy(isAllocTag)) ? xavNfxSet(nfx, dst) : ((al_truthy(dnfx) && al_equal(imm, 0n) && (!(k === 2n))) ? nfx : xavNfxClr(nfx, dst)));
      return [xavVkSet(vk, dst, k), rslots, nnfx];
    }
    case 31n:
    {
      const dst = nth(1n, ins);
      const imm = nth(2n, ins);
      const k = (((imm & 7n) === 0n) ? 1n : 2n);
      return [xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst)];
    }
    case 24n:
    case 27n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if ((d === s)) {
        return [xavVkSet(vk, d, 1n), rslots, xavNfxClr(nfx, d)];
      } else {
        const dk = xavVkGet(vk, d);
        const sk = xavVkGet(vk, s);
        return [xavVkSet(vk, d, (((dk === 2n) || (sk === 2n) || al_truthy(xavNfxP(nfx, d)) || al_truthy(xavNfxP(nfx, s))) ? 2n : (((dk === 1n) && (sk === 1n)) ? 1n : 3n))), rslots, xavNfxClr(nfx, d)];
      }
    }
    case 163n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, ((d === nth(2n, ins)) ? 1n : 2n)), rslots, xavNfxClr(nfx, d)];
    }
    case 23n:
    case 25n:
    case 26n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      const dk = xavVkGet(vk, d);
      const sk = xavVkGet(vk, s);
      return [xavVkSet(vk, d, (((dk === 2n) || (sk === 2n) || al_truthy(xavNfxP(nfx, d)) || al_truthy(xavNfxP(nfx, s))) ? 2n : (((dk === 1n) && (sk === 1n)) ? 1n : 3n))), rslots, xavNfxClr(nfx, d)];
    }
    case 29n:
    case 30n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 37n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      const dk = xavVkGet(vk, d);
      const sk = xavVkGet(vk, s);
      const isFxMul = (
        (!(prevIns === null))
          ? (
            (head(prevIns) === 36n)
              ? (
                (nth(2n, prevIns) === 3n)
                  ? al_or(
                    (
                      (nth(1n, prevIns) === d)
                        ? (() => {
                          const pk = xavVkGet(prevVk, d);
                          return (
                            (al_bool((pk === 1n)) || al_bool((pk === 3n))) &&
                            (
                              al_bool((!(al_truthy(xavNfxP(prevNfx, d))))) &&
                              ((al_bool((sk === 1n)) || al_bool((sk === 3n))) && al_bool((!(al_truthy(xavNfxP(nfx, s))))))
                            )
                          );
                        })()
                        : null
                    ),
                    () => (
                      (nth(1n, prevIns) === s)
                        ? (() => {
                          const pk = xavVkGet(prevVk, s);
                          return (
                            (al_bool((pk === 1n)) || al_bool((pk === 3n))) &&
                            (
                              al_bool((!(al_truthy(xavNfxP(prevNfx, s))))) &&
                              ((al_bool((dk === 1n)) || al_bool((dk === 3n))) && al_bool((!(al_truthy(xavNfxP(nfx, d))))))
                            )
                          );
                        })()
                        : null
                    )
                  )
                  : null
              )
              : null
          )
          : null
      );
      return [xavVkSet(vk, d, (al_truthy(isFxMul) ? 1n : (al_truthy(xavImmMovP(prevIns, s, d)) ? xavImulImmKind(nth(2n, prevIns)) : (al_truthy(xavImmMovP(prevIns, d, s)) ? xavImulImmKind(nth(2n, prevIns)) : (((dk === 2n) || (sk === 2n) || al_truthy(xavNfxP(nfx, d)) || al_truthy(xavNfxP(nfx, s))) ? 2n : (((dk === 1n) && (sk === 1n)) ? 1n : 3n)))))), rslots, xavNfxClr(nfx, d)];
    }
    case 57n:
    case 61n:
    {
      const d = nth(1n, ins);
      const dk = xavVkGet(vk, d);
      const k = (((dk === 2n) || al_truthy(xavNfxP(nfx, d))) ? 2n : ((dk === 1n) ? 1n : 3n));
      return [xavVkSet(vk, d, k), rslots, xavNfxClr(nfx, d)];
    }
    case 62n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 44n:
    {
      const d = nth(1n, ins);
      const be = xavFpBaseEa(nth(2n, ins), rsp, framed, fpm);
      return [xavVkSet(vk, d, ((!(be === null)) ? 2n : 3n)), rslots, xavNfxClr(nfx, d)];
    }
    case 19n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, (((d === 5n) || (!al_truthy(framed))) ? 2n : 3n)), rslots, xavNfxClr(nfx, d)];
    }
    case 70n:
    {
      const dst = nth(1n, ins);
      const off = nth(2n, ins);
      return [xavVkSet(vk, dst, ((!al_truthy(xavTcValueOffP(off))) ? 2n : (((off >= 232n) && (off <= 256n)) ? 1n : 3n))), rslots, xavNfxClr(nfx, dst)];
    }
    case 76n:
    {
      const d = nth(2n, ins);
      const s = nth(3n, ins);
      return [xavVkSet(vk, d, xavVkJoin1(xavVkGet(vk, d), xavVkGet(vk, s))), rslots, xavNfxPut(nfx, d, al_or(xavNfxP(nfx, d), () => xavNfxP(nfx, s)))];
    }
    case 63n:
    case 64n:
    {
      const r = nth(1n, ins);
      const k = (
        ((xavVkGet(vk, 0n) === 2n) ||
          (xavVkGet(vk, r) === 2n) ||
          al_truthy(xavNfxP(nfx, 0n)) ||
          al_truthy(xavNfxP(nfx, r)))
          ? 2n
          : 3n
      );
      return [xavVkSet(xavVkSet(vk, 0n, k), 2n, k), rslots, xavNfxClr(xavNfxClr(nfx, 0n), 2n)];
    }
    case 104n:
    {
      return [xavVkSet(xavVkSet(vk, 0n, 2n), 2n, 2n), rslots, xavNfxClr(xavNfxClr(nfx, 0n), 2n)];
    }
    case 103n:
    {
      return [xavVkSet(xavVkSet(xavVkSet(xavVkSet(vk, 0n, 2n), 1n, 2n), 2n, 2n), 3n, 2n), rslots, (nfx & 65520n)];
    }
    default:
    {
      return [vk, rslots, nfx];
    }
  }
}

/**
 * True when the previous instruction loaded the integer constant multiplier into register r (`mov r, imm`) and the
 * other imul operand is a different register, so `imul` multiplies by a known immediate like imul-rri (77).
 */
/** @param {bigint} r @param {bigint} other @returns {boolean} */
function xavImmMovP(prevIns, r, other) {
  return (
    al_bool((!(prevIns === null))) &&
    (
      al_bool((head(prevIns) === 4n)) &&
      (al_bool((nth(1n, prevIns) === r)) && (al_bool((!(r === other))) && numberp(nth(2n, prevIns))))
    )
  );
}

/**
 * Value kind of an integer-constant product (`mov r, imm; imul`): imm % 8 == 0 always produces low 3 bits == 0
 * (valid tagged fixnum; `mod` handles 64-bit BigInts without crashing). An odd immediate can forge tags on any
 * non-fixnum operand (including tagged heap pointers and 'any' values), so it stays raw (2) unless AIR MIR's
 * `aux.fx` already proved the other operand is a fixnum.
 */
/** @returns {bigint} */
function xavImulImmKind(imm) {
  if (al_equal(al_mod(imm, 8n), 0n)) {
    return 1n;
  } else {
    return 2n;
  }
}

/** Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops. */
/** @param {readonly unknown[]} ins @returns {bigint} */
function xavGprWriteSuperset(ins) {
  const op = head(ins);
  switch (op) {
    case 9n:
    case 59n:
    {
      return 65535n;
    }
    case 18n:
    case 20n:
    {
      return 16n;
    }
    case 19n:
    {
      return (xavBit(nth(1n, ins)) | 16n);
    }
    case 0n:
    case 3n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 10n:
    case 13n:
    case 17n:
    case 21n:
    case 22n:
    case 28n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 46n:
    case 47n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 60n:
    case 71n:
    case 75n:
    case 79n:
    case 81n:
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 92n:
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 105n:
    case 106n:
    case 107n:
    case 108n:
    case 109n:
    case 110n:
    case 111n:
    case 112n:
    case 113n:
    case 114n:
    case 115n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 121n:
    case 122n:
    case 123n:
    case 124n:
    case 125n:
    case 126n:
    case 127n:
    case 128n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 134n:
    case 136n:
    case 142n:
    case 144n:
    case 150n:
    case 151n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 171n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    case 178n:
    case 179n:
    {
      return 0n;
    }
    default:
    {
      const [_r, wm, _xr, _xw] = xavAmirRwMasks(ins);
      if ((wm === 0n)) {
        return 65535n;
      } else {
        return wm;
      }
    }
  }
}

/** Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`. */
/** @param {XaiIntIntMap} vids @param {bigint} wmask @param {bigint} r @param {bigint} nid */
function xavVidKillMask(vids, wmask, r, nid) {
  if ((r >= 16n)) {
    return [vids, nid];
  } else if ((!((wmask & xavBit(r)) === 0n))) {
    return xavVidKillMask(mapPut(vids, r, nid), wmask, al_wrap((r + 1n)), al_wrap((nid + 1n)));
  } else {
    return xavVidKillMask(vids, wmask, al_wrap((r + 1n)), nid);
  }
}

/** Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents. */
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} limit @param {XaiIntIntMap} vids @param {bigint} nid @returns {XaiIntIntMap} */
function xavVidSimLoop(imap, idx, limit, vids, nid) {
  if ((idx >= limit)) {
    return vids;
  } else {
    const ins = al_at(imap, idx);
    const op = head(ins);
    if ((op === 1n)) {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return xavVidSimLoop(imap, al_wrap((idx + 1n)), limit, mapPut(vids, d, al_map_get_or(vids, s, s)), nid);
    } else {
      const wm = xavGprWriteSuperset(ins);
      if ((wm === 0n)) {
        return xavVidSimLoop(imap, al_wrap((idx + 1n)), limit, vids, nid);
      } else if ((wm === 65535n)) {
        return xavVidSimLoop(imap, al_wrap((idx + 1n)), limit, new Map(), 16n);
      } else {
        const [v2, nid2] = xavVidKillMask(vids, wm, 0n, nid);
        return xavVidSimLoop(imap, al_wrap((idx + 1n)), limit, v2, nid2);
      }
    }
  }
}

/** Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`. */
/** @param {XaiIntIntMap} vids @param {bigint} v1 @param {bigint} v2 @param {bigint} r @param {bigint} acc @returns {bigint} */
function xavVidMatchMaskLoop(vids, v1, v2, r, acc) {
  if ((r >= 16n)) {
    return acc;
  } else {
    const vr = al_map_get_or(vids, r, r);
    return xavVidMatchMaskLoop(vids, v1, v2, al_wrap((r + 1n)), (((vr === v1) || (vr === v2)) ? (acc | xavBit(r)) : acc));
  }
}

/**
 * Copy-equivalence partitions: a list of 16 class representatives (the lowest-numbered GPR holding the same 64-bit
 * value), so `(0 1 ... 15)` means no two registers are known equal.
 */
/** @returns {readonly unknown[]} */
function xavEqIdentity() {
  return [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n];
}

/** Seed vid map for a partition (each register mapped to its representative, singletons left implicit); nil is identity. */
/** @param {bigint} r @param {XaiIntIntMap} m @returns {XaiIntIntMap} */
function xavEqToVids(eq0, r, m) {
  if ((!pairp(eq0))) {
    return m;
  } else if ((head(eq0) === r)) {
    return xavEqToVids(tail(eq0), al_wrap((r + 1n)), m);
  } else {
    return xavEqToVids(tail(eq0), al_wrap((r + 1n)), mapPut(m, r, head(eq0)));
  }
}

/**
 * Canonical partition of a simulated vid map: each register maps to the lowest register sharing its vid (`first`
 * remembers the first register seen per vid), in one pass.
 */
/** @param {XaiIntIntMap} vids @param {bigint} r @param {XaiIntIntMap} first @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavEqCanon(vids, r, first, acc) {
  if ((r >= 16n)) {
    return reverse(acc);
  } else {
    const id = al_map_get_or(vids, r, r);
    const f = first.get(id);
    if ((f === null)) {
      return xavEqCanon(vids, al_wrap((r + 1n)), mapPut(first, id, r), cons(r, acc));
    } else {
      return xavEqCanon(vids, al_wrap((r + 1n)), first, cons(f, acc));
    }
  }
}

/**
 * One-pass meet of two partitions keyed by the representative pair `16 * a + b`: registers stay equal only when equal
 * in both.
 */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @param {bigint} r @param {XaiIntIntMap} first @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavEqMeetLoop(a, b, r, first, acc) {
  if (((a === null) || (b === null))) {
    return reverse(acc);
  } else {
    const k = al_wrap((al_wrap((head(a) * 16n)) + head(b)));
    const f = first.get(k);
    if ((f === null)) {
      return xavEqMeetLoop(tail(a), tail(b), al_wrap((r + 1n)), mapPut(first, k, r), cons(r, acc));
    } else {
      return xavEqMeetLoop(tail(a), tail(b), al_wrap((r + 1n)), first, cons(f, acc));
    }
  }
}

/** Meet (intersection) of two copy partitions at a CFG join. */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {readonly unknown[]} */
function xavEqMeet(a, b) {
  if (al_equal(a, b)) {
    return a;
  } else {
    return xavEqMeetLoop(a, b, 0n, new Map(), null);
  }
}

/**
 * Fixnum-test implications: an alist of `(f . w)` sorted by `f`, each meaning register `f` nonzero proves register `w`
 * a fixnum (the flag a `(1 t w) (31 t 7) (140 "e" f) (141 f)` test leaves for a later `test f, f` branch).
 */
/** @param {readonly unknown[]} impl @param {bigint} wm @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavImplKill(impl, wm, acc) {
  if ((impl === null)) {
    return reverse(acc);
  } else if (((!((wm & xavBit(head(head(impl)))) === 0n)) || (!((wm & xavBit(tail(head(impl)))) === 0n)))) {
    return xavImplKill(tail(impl), wm, acc);
  } else {
    return xavImplKill(tail(impl), wm, cons(head(impl), acc));
  }
}

/** Insert implication `(f . w)` into a sorted alist that holds no entry for `f`. */
/** @param {readonly unknown[]} impl @param {bigint} f @param {bigint} w @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavImplAdd(impl, f, w, acc) {
  if (((impl === null) || (head(head(impl)) > f))) {
    return xavAppendFast(reverse(acc), cons(cons(f, w), impl));
  } else {
    return xavImplAdd(tail(impl), f, w, cons(head(impl), acc));
  }
}

/** Witness register an implication alist records for flag `f`, or -1. */
/** @param {readonly unknown[]} impl @param {bigint} f @returns {bigint} */
function xavImplGet(impl, f) {
  if ((impl === null)) {
    return -1n;
  } else if ((head(head(impl)) === f)) {
    return tail(head(impl));
  } else {
    return xavImplGet(tail(impl), f);
  }
}

/** Meet of sorted implication alists at a CFG join: keep the entries both paths carry. */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavImplMeet(a, b, acc) {
  if (((a === null) || (b === null))) {
    return reverse(acc);
  } else if ((head(head(a)) < head(head(b)))) {
    return xavImplMeet(tail(a), b, acc);
  } else if ((head(head(a)) > head(head(b)))) {
    return xavImplMeet(a, tail(b), acc);
  } else if ((tail(head(a)) === tail(head(b)))) {
    return xavImplMeet(tail(a), tail(b), cons(head(a), acc));
  } else {
    return xavImplMeet(tail(a), tail(b), acc);
  }
}

/**
 * Witness `w` when the `(141 f)` at `idx` completes `(1 t w) (31 t 7) (140 "e" f) (141 f)` inside the block range that
 * starts at `lo` (so f = 1 exactly when `w & 7 == 0`), else -1. `w` must survive the test (w != t, w != f).
 */
/** @param {XaiInstVec} imap @param {bigint} lo @param {bigint} idx @param {bigint} f @returns {bigint} */
function xavImplIdiomW(imap, lo, idx, f) {
  if ((al_wrap((idx - 3n)) < lo)) {
    return -1n;
  } else {
    const i1 = al_at(imap, al_wrap((idx - 1n)));
    const i2 = al_at(imap, al_wrap((idx - 2n)));
    const i3 = al_at(imap, al_wrap((idx - 3n)));
    if (((head(i1) === 140n) &&
      al_equal(nth(1n, i1), "e") &&
      al_equal(nth(2n, i1), f) &&
      (head(i2) === 31n) &&
      al_equal(nth(2n, i2), 7n) &&
      (head(i3) === 1n) &&
      al_equal(nth(1n, i3), nth(1n, i2)) &&
      numberp(nth(2n, i3)) &&
      (!(al_equal(nth(2n, i3), nth(1n, i2)))) &&
      (!(al_equal(nth(2n, i3), f))))) {
      return nth(2n, i3);
    } else {
      return -1n;
    }
  }
}

/**
 * Forward-simulate copy vids and implications together over `[idx, limit)` of the block range starting at `lo`
 * (copies as in xav-vid-sim-loop; every write, by the fail-closed xav-gpr-write-superset, kills the implications it
 * touches before a completed fixnum test adds one), returning `(values vids impl)`.
 */
/** @param {XaiInstVec} imap @param {bigint} lo @param {bigint} idx @param {bigint} limit @param {XaiIntIntMap} vids @param {bigint} nid @param {readonly unknown[]} impl */
function xavEqiSimLoop(imap, lo, idx, limit, vids, nid, impl) {
  if ((idx >= limit)) {
    return [vids, impl];
  } else {
    const ins = al_at(imap, idx);
    const op = head(ins);
    if ((op === 1n)) {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      return xavEqiSimLoop(imap, lo, al_wrap((idx + 1n)), limit, mapPut(vids, d, al_map_get_or(vids, s, s)), nid, ((impl === null) ? impl : xavImplKill(impl, xavBit(d), null)));
    } else {
      const wm = xavGprWriteSuperset(ins);
      if ((wm === 0n)) {
        return xavEqiSimLoop(imap, lo, al_wrap((idx + 1n)), limit, vids, nid, impl);
      } else if ((wm === 65535n)) {
        return xavEqiSimLoop(imap, lo, al_wrap((idx + 1n)), limit, new Map(), 16n, null);
      } else {
        const [v2, nid2] = xavVidKillMask(vids, wm, 0n, nid);
        const k = ((impl === null) ? impl : xavImplKill(impl, wm, null));
        const w = (((op === 141n) && numberp(nth(1n, ins))) ? xavImplIdiomW(imap, lo, idx, nth(1n, ins)) : -1n);
        return xavEqiSimLoop(imap, lo, al_wrap((idx + 1n)), limit, v2, nid2, ((w < 0n) ? k : xavImplAdd(k, nth(1n, ins), w, null)));
      }
    }
  }
}

/** Entry facts of the must pre-pass: the identity copy partition paired with no implications. */
/** @returns {readonly unknown[]} */
function xavEqiIdentity() {
  return cons(xavEqIdentity(), null);
}

/** Meet of pre-pass facts `(partition . implications)` at a CFG join. */
/** @param {readonly unknown[]} a @param {readonly unknown[]} b @returns {readonly unknown[]} */
function xavEqiMeet(a, b) {
  if (al_equal(a, b)) {
    return a;
  } else {
    return cons(xavEqMeet(head(a), head(b)), xavImplMeet(tail(a), tail(b), null));
  }
}

/** Exit facts of block `[s, e)` entered with pre-pass facts `st`. */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {readonly unknown[]} st @returns {readonly unknown[]} */
function xavEqiTransfer(imap, s, e, st) {
  const [vids, impl] = xavEqiSimLoop(imap, s, s, e, xavEqToVids(head(st), 0n, new Map()), 16n, tail(st));
  return cons(((al_len(vids) === 0n) ? xavEqIdentity() : xavEqCanon(vids, 0n, new Map(), null)), impl);
}

/**
 * Edge on which the flag tested by a block-ending `(28 f f) (5|6 cc tgt)` is nonzero ("e": the fall-through, "ne": a
 * local target), as `(values blk mask)` with the bit of the witness that the implications reaching the test prove a
 * fixnum there; `(values -1 0)` when the block has no such test or no implication covers `f`.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk */
function xavImplGuardEdge(imap, s, e, l2b, fallBlk, impl0) {
  const i0 = al_wrap((e - 1n));
  if (((!pairp(impl0)) || (al_wrap((i0 - 1n)) < s))) {
    return [-1n, 0n];
  } else {
    const ins0 = al_at(imap, i0);
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    if ((!(((head(ins0) === 5n) || (head(ins0) === 6n)) &&
      (head(ins1) === 28n) &&
      numberp(nth(1n, ins1)) &&
      al_equal(nth(1n, ins1), nth(2n, ins1))))) {
      return [-1n, 0n];
    } else {
      const f = nth(1n, ins1);
      const cc = nth(1n, ins0);
      const tgt = nth(2n, ins0);
      const tk = xavLblKey(tgt);
      const blk = (al_equal(cc, "e") ? (
        (al_truthy(xavTrapLabelP(tgt)) || (l2b.has(tk) && (!(l2b.get(tk) === fallBlk))))
          ? fallBlk
          : -1n
      ) : (al_equal(cc, "ne") ? ((l2b.has(tk) && (!(l2b.get(tk) === fallBlk))) ? l2b.get(tk) : -1n) : -1n));
      if ((blk < 0n)) {
        return [-1n, 0n];
      } else {
        const [_vids, impl] = xavEqiSimLoop(imap, s, s, al_wrap((i0 - 1n)), new Map(), 16n, impl0);
        const w = xavImplGet(impl, f);
        if ((w < 0n)) {
          return [-1n, 0n];
        } else {
          return [blk, xavBit(w)];
        }
      }
    }
  }
}

/**
 * Blocks entered through lea-rip-taken local labels (catch handlers and any other address-taken target): their
 * entry facts stay identity because such edges carry no register copies or tests the pre-pass can see.
 */
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} n @param {XaiStrIntMap} l2b @param {XaiIntSet} acc @returns {XaiIntSet} */
function xavEqAddrBlks(imap, i, n, l2b, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_at(imap, i);
    return xavEqAddrBlks(imap, al_wrap((i + 1n)), n, l2b, (
      ((head(ins) === 15n) && l2b.has(xavLblKey(nth(2n, ins))))
        ? mapPut(acc, l2b.get(xavLblKey(nth(2n, ins))), true)
        : acc
    ));
  }
}

/**
 * True when the function holds a fixnum tag test (`(13 r 7)` or `(31 r 7)`), the only shapes whose guard edges read
 * the pre-pass facts; other functions skip the pre-pass.
 */
/** @param {XaiInstVec} imap @param {bigint} i @param {bigint} n @returns {boolean} */
function xavEqHasFxTestP(imap, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_at(imap, i);
    if ((((head(ins) === 13n) || (head(ins) === 31n)) && al_equal(nth(2n, ins), 7n))) {
      return true;
    } else {
      return xavEqHasFxTestP(imap, al_wrap((i + 1n)), n);
    }
  }
}

/** Propagate block exit facts `out` to successors, meeting at joins and pinning address-taken blocks to identity. */
/** @param {XaiIntList} succs @param {readonly unknown[]} out @param {XaiIntSet} addr @param {ReadonlyMap<unknown, unknown>} inM @param {XaiIntList} wl */
function xavEqProp(succs, out, addr, inM, wl) {
  if ((succs === null)) {
    return [inM, wl];
  } else {
    const sb = head(succs);
    const old = inM.get(sb);
    const new_ = (addr.has(sb) ? xavEqiIdentity() : ((old === null) ? out : xavEqiMeet(old, out)));
    if (al_equal(new_, old)) {
      return xavEqProp(tail(succs), out, addr, inM, wl);
    } else {
      return xavEqProp(tail(succs), out, addr, mapPut(inM, sb, new_), cons(sb, wl));
    }
  }
}

/** Worklist for the must pre-pass; on a step-budget overrun it returns an empty map (every block identity). */
/** @param {XaiIntList} wl @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap @param {XaiIntSet} addr @param {ReadonlyMap<unknown, unknown>} inM @param {bigint} steps */
function xavEqWl(wl, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap, addr, inM, steps) {
  if ((wl === null)) {
    return inM;
  } else if ((steps <= 0n)) {
    return new Map();
  } else {
    const b = head(wl);
    const br = bmap.get(b);
    const out = xavEqiTransfer(imap, nth(0n, br), nth(1n, br), inM.get(b));
    const [succs, _isJtbl, err, _disp] = xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap);
    if ((!(err === null))) {
      return xavEqWl(tail(wl), nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap, addr, inM, al_wrap((steps - 1n)));
    } else {
      const [in2, wl2] = xavEqProp(succs, out, addr, inM, tail(wl));
      return xavEqWl(wl2, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap, addr, in2, al_wrap((steps - 1n)));
    }
  }
}

/** Seed the pre-pass with identity facts at every block in `bs` (the address-taken roots). */
/** @param {XaiIntList} bs @param {ReadonlyMap<unknown, unknown>} inM @returns {ReadonlyMap<unknown, unknown>} */
function xavEqSeedRoots(bs, inM) {
  if ((bs === null)) {
    return inM;
  } else {
    return xavEqSeedRoots(tail(bs), mapPut(inM, head(bs), xavEqiIdentity()));
  }
}

/**
 * Must pre-pass for one MIR function: block -> `(partition . implications)`, the GPRs proven bit-identical and the
 * fixnum-test flags valid on every path into the block (meet = intersection). The entry and every address-taken block
 * (catch handlers, entered by unwinding rather than by a CFG edge) are roots with identity facts, so a handler's
 * successors meet the handler path too. Only fixnum-guard edges consume the result.
 */
/** @param {bigint} n @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap @returns {ReadonlyMap<unknown, unknown>} */
function xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap) {
  if ((!(al_truthy(xavEqHasFxTestP(imap, 0n, n))))) {
    return new Map();
  } else {
    const addr = xavEqAddrBlks(imap, 0n, n, l2b, new Map());
    const roots = mapKeys(addr);
    return xavEqWl(cons(0n, roots), nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap, addr, xavEqSeedRoots(roots, mapPut(new Map(), 0n, xavEqiIdentity())), al_wrap((1000n + al_wrap((64n * nb)))));
  }
}

/**
 * rbp offset of the frame slot that a fixnum guard re-tests right after reloading it, `(2 tr 5 off) (13 tr 7) (5|6 ..)`
 * ending block `[s, e)`: on the guard's ZF=1 edge that slot holds the same proven fixnum as `tr` (applied only to a
 * slot holding a tagged value, so raw or uninitialized words stay raw). Nil otherwise.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e */
function xavFxGuardSlot(imap, s, e) {
  const i0 = al_wrap((e - 1n));
  if ((al_wrap((i0 - 2n)) < s)) {
    return null;
  } else {
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    const ins2 = al_at(imap, al_wrap((i0 - 2n)));
    if (((head(ins1) === 13n) &&
      (nth(2n, ins1) === 7n) &&
      (head(ins2) === 2n) &&
      (nth(1n, ins2) === nth(1n, ins1)) &&
      (!(nth(1n, ins2) === 5n)) &&
      (nth(2n, ins2) === 5n) &&
      numberp(nth(3n, ins2)) &&
      ((nth(3n, ins2) & 7n) === 0n) &&
      (nth(3n, ins2) <= -16n))) {
      return nth(3n, ins2);
    } else {
      return null;
    }
  }
}

/**
 * Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
 * Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
 * Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none); `eq0` seeds the copy
 * simulation with the registers proven equal at block entry (xav-amir-copy-eq), so copies made in predecessors count.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk */
function xavFxGuardEdge(imap, s, e, l2b, fallBlk, eq0) {
  const i0 = al_wrap((e - 1n));
  if ((i0 < al_wrap((s + 1n)))) {
    return [-1n, 0n];
  } else {
    const ins0 = al_at(imap, i0);
    const op0 = head(ins0);
    const fxBlk = (
      (!((op0 === 5n) || (op0 === 6n)))
        ? -1n
        : (() => {
          const cc = nth(1n, ins0);
          const tgt = nth(2n, ins0);
          if (al_equal(cc, "ne")) {
            if ((al_truthy(xavTrapLabelP(tgt)) ||
              al_truthy((() => {
                const tk = xavLblKey(tgt);
                return (al_bool(l2b.has(tk)) && al_bool((!(l2b.get(tk) === fallBlk))));
              })()))) {
              return fallBlk;
            } else {
              return -1n;
            }
          } else if (al_equal(cc, "e")) {
            const tk = xavLblKey(tgt);
            if ((l2b.has(tk) && (!(l2b.get(tk) === fallBlk)))) {
              return l2b.get(tk);
            } else {
              return -1n;
            }
          } else {
            return -1n;
          }
        })()
    );
    if ((fxBlk < 0n)) {
      return [-1n, 0n];
    } else {
      const ins1 = al_at(imap, al_wrap((i0 - 1n)));
      if (((head(ins1) === 13n) && (nth(2n, ins1) === 7n))) {
        const tr = nth(1n, ins1);
        if (((al_wrap((i0 - 2n)) >= s) &&
          al_truthy((() => {
            const ins2 = al_at(imap, al_wrap((i0 - 2n)));
            return (al_bool((head(ins2) === 25n)) && al_bool((nth(1n, ins2) === tr)));
          })()))) {
          const ins2 = al_at(imap, al_wrap((i0 - 2n)));
          const r2 = nth(2n, ins2);
          const vids = xavVidSimLoop(imap, s, al_wrap((i0 - 2n)), xavEqToVids(eq0, 0n, new Map()), 16n);
          const v1 = al_map_get_or(vids, tr, tr);
          const v2 = al_map_get_or(vids, r2, r2);
          return [fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0n, 0n)];
        } else {
          const vids = xavVidSimLoop(imap, s, al_wrap((i0 - 1n)), xavEqToVids(eq0, 0n, new Map()), 16n);
          const v1 = al_map_get_or(vids, tr, tr);
          return [fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0n, 0n)];
        }
      } else if (((i0 >= al_wrap((s + 2n))) &&
        (((head(ins1) === 28n) && (nth(1n, ins1) === nth(2n, ins1))) ||
          ((head(ins1) === 10n) && (nth(2n, ins1) === 0n))) &&
        al_truthy((() => {
          const ins2 = al_at(imap, al_wrap((i0 - 2n)));
          return (
            al_bool((head(ins2) === 31n)) &&
            (al_bool((nth(1n, ins2) === nth(1n, ins1))) && al_bool((nth(2n, ins2) === 7n)))
          );
        })()))) {
        const tmp = nth(1n, al_at(imap, al_wrap((i0 - 2n))));
        if (((al_wrap((i0 - 3n)) >= s) &&
          al_truthy((() => {
            const ins3 = al_at(imap, al_wrap((i0 - 3n)));
            return (al_bool((head(ins3) === 25n)) && al_bool((nth(1n, ins3) === tmp)));
          })()))) {
          const ins3 = al_at(imap, al_wrap((i0 - 3n)));
          const r2 = nth(2n, ins3);
          const vids = xavVidSimLoop(imap, s, al_wrap((i0 - 3n)), xavEqToVids(eq0, 0n, new Map()), 16n);
          const v1 = al_map_get_or(vids, tmp, tmp);
          const v2 = al_map_get_or(vids, r2, r2);
          return [fxBlk, xavVidMatchMaskLoop(vids, v1, v2, 0n, 0n)];
        } else {
          const vids = xavVidSimLoop(imap, s, al_wrap((i0 - 2n)), xavEqToVids(eq0, 0n, new Map()), 16n);
          const v1 = al_map_get_or(vids, tmp, tmp);
          return [fxBlk, xavVidMatchMaskLoop(vids, v1, v1, 0n, 0n)];
        }
      } else {
        return [-1n, 0n];
      }
    }
  }
}

/**
 * Identify a 64-bit fixnum-constant equality branch ending block `[s, e)`: `(28 r r)` (`testq r, r`, proving `r == 0`)
 * or `(10 r imm)` (`cmpq r, imm32` with `(imm & 7) == 0`, proving `r == sign_ext(imm32)`), followed by `(5|6 "e"|"ne" tgt)`.
 * On the ZF=1 successor edge (`z-blk`), `r` and every register proven equal to `r` (via `eq0` and intra-block copies)
 * hold a valid tagged fixnum, returning `(values z-blk mask)` (still subject to `xav-fx-vk-mask` R2-03 filtering).
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk */
function xavZeroGuardEdge(imap, s, e, l2b, fallBlk, eq0) {
  const i0 = al_wrap((e - 1n));
  if ((i0 < al_wrap((s + 1n)))) {
    return [-1n, 0n];
  } else {
    const ins0 = al_at(imap, i0);
    const op0 = head(ins0);
    const ins1 = al_at(imap, al_wrap((i0 - 1n)));
    const op1 = head(ins1);
    const r = (((op1 === 28n) && numberp(nth(1n, ins1)) && al_equal(nth(1n, ins1), nth(2n, ins1))) ? nth(1n, ins1) : (((op1 === 10n) &&
      numberp(nth(1n, ins1)) &&
      numberp(nth(2n, ins1)) &&
      (!(f64p(nth(2n, ins1)))) &&
      al_truthy(xavI32OkP(nth(2n, ins1))) &&
      ((nth(2n, ins1) & 7n) === 0n)) ? nth(1n, ins1) : -1n));
    if (((r < 0n) || (r >= 16n) || (!((op0 === 5n) || (op0 === 6n))))) {
      return [-1n, 0n];
    } else {
      const cc = nth(1n, ins0);
      const tgt = nth(2n, ins0);
      const tk = xavLblKey(tgt);
      const zBlk = (al_equal(cc, "ne") ? (
        (al_truthy(xavTrapLabelP(tgt)) || (l2b.has(tk) && (!(l2b.get(tk) === fallBlk))))
          ? fallBlk
          : -1n
      ) : (al_equal(cc, "e") ? ((l2b.has(tk) && (!(l2b.get(tk) === fallBlk))) ? l2b.get(tk) : -1n) : -1n));
      if ((zBlk < 0n)) {
        return [-1n, 0n];
      } else {
        const vids = xavVidSimLoop(imap, s, al_wrap((i0 - 1n)), xavEqToVids(eq0, 0n, new Map()), 16n);
        const v1 = al_map_get_or(vids, r, r);
        return [zBlk, xavVidMatchMaskLoop(vids, v1, v1, 0n, 0n)];
      }
    }
  }
}

/**
 * Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
 * Escape quotes, backslashes, and newlines when serializing IR string operands.
 */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XaiStrList} acc @returns {string} */
function xavEscStrLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(cons("\"", reverse(cons("\"", acc))));
  } else {
    const cc = al_at(s, i);
    if ((cc === 34n)) {
      return xavEscStrLoop(s, al_wrap((i + 1n)), n, cons("\\\"", acc));
    } else if ((cc === 92n)) {
      return xavEscStrLoop(s, al_wrap((i + 1n)), n, cons("\\\\", acc));
    } else if ((cc === 10n)) {
      return xavEscStrLoop(s, al_wrap((i + 1n)), n, cons("\\n", acc));
    } else {
      return xavEscStrLoop(s, al_wrap((i + 1n)), n, cons(bytesByte(cc), acc));
    }
  }
}

/** Format a single IR operand atom as S-expression text. */
/** @returns {string} */
function xavFmtAtom(x) {
  if (stringp(x)) {
    return xavEscStrLoop(x, 0n, al_len(x), null);
  } else if (numberp(x)) {
    return al_str(x);
  } else if ((x === null)) {
    return "nil";
  } else if (al_eq(x, true)) {
    return "t";
  } else {
    return al_str(x);
  }
}

/** Format one raw IR instruction list as a parenthesized S-expression line. */
/** @param {readonly unknown[]} xs @param {XaiStrList} acc @returns {string} */
function xavFmtInstArgs(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(cons("(", reverse(cons(")\n", acc))));
  } else {
    const acc1 = ((acc === null) ? acc : cons(" ", acc));
    return xavFmtInstArgs(tail(xs), cons(xavFmtAtom(head(xs)), acc1));
  }
}

/** Serialize a list of raw IR instructions into S-expression text for encoder testing. */
/** @param {readonly unknown[]} insts @param {XaiStrList} acc @returns {string} */
function xavFmtIrLoop(insts, acc) {
  if ((insts === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xavFmtIrLoop(tail(insts), cons(xavFmtInstArgs(head(insts), null), acc));
  }
}

/**
 * Exhaustive generator helpers (all 177 active opcodes in 0..179, tricky REX/ModRM/SIB/VEX edge cases!)
 * Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
 */
/** @param {bigint} base @param {XaiIntList} disps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenMovRmMrDisps(base, disps, acc) {
  if ((disps === null)) {
    return acc;
  } else {
    const d = head(disps);
    const __th_1 = acc;
    const __th_2 = cons([2n, 0n, base, d], __th_1);
    const __th_3 = cons([2n, 15n, base, d], __th_2);
    const __th_4 = cons([3n, base, d, 0n], __th_3);
    const __th_5 = cons([3n, base, d, 15n], __th_4);
    const __th_6 = cons([14n, 8n, base, d], __th_5);
    return xavGenMovRmMrDisps(base, tail(disps), __th_6);
  }
}

/** Sweep mov/lea memory encodings across all tricky base registers (rsp/rbp/r12/r13) and displacements. */
/** @param {XaiIntList} bases @param {XaiIntList} disps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenMovMemBases(bases, disps, acc) {
  if ((bases === null)) {
    return acc;
  } else {
    return xavGenMovMemBases(tail(bases), disps, xavGenMovRmMrDisps(head(bases), disps, acc));
  }
}

/** Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes. */
/** @param {XaiIntList} regs @param {readonly unknown[]} imms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenMovRiImms(regs, imms, acc) {
  if ((regs === null)) {
    return acc;
  } else {
    return xavGenMovRiImms(tail(regs), imms, xavGenMovRiForReg(head(regs), imms, acc));
  }
}

/** Emit mov-ri test instructions for one destination register over all immediate values. */
/** @param {bigint} r @param {readonly unknown[]} imms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenMovRiForReg(r, imms, acc) {
  if ((imms === null)) {
    return acc;
  } else {
    return xavGenMovRiForReg(r, tail(imms), cons([4n, r, head(imms)], acc));
  }
}

/** Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes. */
/** @param {bigint} op @param {XaiStrList} ccs @param {string} lbl @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenJccAll(op, ccs, lbl, acc) {
  if ((ccs === null)) {
    return acc;
  } else {
    return xavGenJccAll(op, tail(ccs), lbl, cons([op, head(ccs), lbl], acc));
  }
}

/** Emit low- and high-register cmovcc instructions across all 14 condition codes. */
/** @param {XaiStrList} ccs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenCmovAll(ccs, acc) {
  if ((ccs === null)) {
    return acc;
  } else {
    const cc = head(ccs);
    const __th_1 = acc;
    const __th_2 = cons([76n, cc, 0n, 3n], __th_1);
    const __th_3 = cons([76n, cc, 15n, 8n], __th_2);
    return xavGenCmovAll(tail(ccs), __th_3);
  }
}

/** Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers. */
/** @param {bigint} base @param {XaiIntList} idxs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenSibForBase(base, idxs, acc) {
  if ((idxs === null)) {
    return acc;
  } else {
    const idx = head(idxs);
    const __th_1 = acc;
    const __th_2 = cons([40n, 0n, base, idx], __th_1);
    const __th_3 = cons([40n, 15n, base, idx], __th_2);
    const __th_4 = cons([41n, base, idx, 7n], __th_3);
    const __th_5 = cons([41n, base, idx, 15n], __th_4);
    const __th_6 = cons([42n, 0n, base, idx], __th_5);
    const __th_7 = cons([42n, 12n, base, idx], __th_6);
    const __th_8 = cons([43n, base, idx, 1n], __th_7);
    const __th_9 = cons([43n, base, idx, 14n], __th_8);
    const __th_10 = cons([44n, 0n, base, idx], __th_9);
    const __th_11 = cons([44n, 13n, base, idx], __th_10);
    const __th_12 = cons([45n, base, idx, 2n], __th_11);
    const __th_13 = cons([45n, base, idx, 15n], __th_12);
    return xavGenSibForBase(base, tail(idxs), __th_13);
  }
}

/** Sweep all SIB indexed load/store opcodes (40..45) across tricky bases and non-rsp indices. */
/** @param {XaiIntList} bases @param {XaiIntList} idxs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenSibAll(bases, idxs, acc) {
  if ((bases === null)) {
    return acc;
  } else {
    return xavGenSibAll(tail(bases), idxs, xavGenSibForBase(head(bases), idxs, acc));
  }
}

/** Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates. */
/** @param {XaiIntList} ops @param {XaiIntList} regs @param {XaiIntList} imms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenAluriOps(ops, regs, imms, acc) {
  if ((ops === null)) {
    return acc;
  } else {
    return xavGenAluriOps(tail(ops), regs, imms, xavGenAluriRegs(head(ops), regs, imms, acc));
  }
}

/** Emit register-immediate tests for one ALU opcode across a list of target registers. */
/** @param {bigint} op @param {XaiIntList} regs @param {XaiIntList} imms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenAluriRegs(op, regs, imms, acc) {
  if ((regs === null)) {
    return acc;
  } else {
    return xavGenAluriRegs(op, tail(regs), imms, xavGenAluriImms(op, head(regs), imms, acc));
  }
}

/** Emit register-immediate tests for one opcode/register pair over all immediate classes. */
/** @param {bigint} op @param {bigint} r @param {XaiIntList} imms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenAluriImms(op, r, imms, acc) {
  if ((imms === null)) {
    return acc;
  } else {
    return xavGenAluriImms(op, r, tail(imms), cons([op, r, head(imms)], acc));
  }
}

/** Generate register-register encoder tests across a list of opcodes and register pairs. */
/** @param {XaiIntList} ops @param {XaiIntPairList} pairs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenRrOps(ops, pairs, acc) {
  if ((ops === null)) {
    return acc;
  } else {
    return xavGenRrOps(tail(ops), pairs, xavGenRrPairs(head(ops), pairs, acc));
  }
}

/** Emit one register-register opcode across low/high REX-boundary register pairs. */
/** @param {bigint} op @param {XaiIntPairList} pairs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenRrPairs(op, pairs, acc) {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    return xavGenRrPairs(op, tail(pairs), cons([op, head(p), tail(p)], acc));
  }
}

/** Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements. */
/** @param {bigint} op @param {XaiIntList} xregs @param {XaiIntList} bases @param {XaiIntList} disps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenSseMem(op, xregs, bases, disps, acc) {
  if ((xregs === null)) {
    return acc;
  } else {
    return xavGenSseMem(op, tail(xregs), bases, disps, xavGenSseMemBases(op, head(xregs), bases, disps, acc));
  }
}

/** Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers. */
/** @param {bigint} op @param {bigint} xr @param {XaiIntList} bases @param {XaiIntList} disps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenSseMemBases(op, xr, bases, disps, acc) {
  if ((bases === null)) {
    return acc;
  } else {
    return xavGenSseMemBases(op, xr, tail(bases), disps, xavGenSseMemDisps(op, xr, head(bases), disps, acc));
  }
}

/** Emit load or store memory-operand test instructions across displacements for one reg/base pair. */
/** @param {bigint} op @param {bigint} xr @param {bigint} base @param {XaiIntList} disps @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenSseMemDisps(op, xr, base, disps, acc) {
  if ((disps === null)) {
    return acc;
  } else {
    const d = head(disps);
    const ins = (
      ((op === 96n) ||
        (op === 98n) ||
        (op === 107n) ||
        (op === 136n) ||
        (op === 115n) ||
        (op === 122n) ||
        (op === 128n) ||
        (op === 151n))
        ? [op, base, d, xr]
        : [op, xr, base, d]
    );
    return xavGenSseMemDisps(op, xr, base, tail(disps), cons(ins, acc));
  }
}

/** Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding. */
/** @param {bigint} k @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavPushRaxN(k, acc) {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xavPushRaxN(al_wrap((k - 1n)), cons([18n, 0n], acc));
  }
}

/** Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16. */
/** @param {bigint} k @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenAlign16ShiftsLoop(k, acc) {
  if ((k > 15n)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xavPushRaxN(k, __th_1);
    const __th_3 = cons([51n], __th_2);
    return xavGenAlign16ShiftsLoop(al_wrap((k + 1n)), __th_3);
  }
}

/** Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!) */
/** @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenAlign16Shifts(acc) {
  return xavGenAlign16ShiftsLoop(1n, cons([51n], acc));
}

/**
 * Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
 * (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
 * Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
 */
/** @param {readonly (readonly unknown[])[]} prefixes @param {readonly unknown[]} vals @param {readonly (readonly unknown[])[]} acc @returns {readonly (readonly unknown[])[]} */
function xavCrossExt(prefixes, vals, acc) {
  if ((prefixes === null)) {
    return acc;
  } else {
    return xavCrossExt(tail(prefixes), vals, xavCrossExtVals(head(prefixes), vals, acc));
  }
}

/** Append each value in a domain list onto a single operand prefix tuple. */
/** @param {readonly unknown[]} p @param {readonly unknown[]} vals @param {readonly (readonly unknown[])[]} acc @returns {readonly (readonly unknown[])[]} */
function xavCrossExtVals(p, vals, acc) {
  if ((vals === null)) {
    return acc;
  } else {
    return xavCrossExtVals(p, tail(vals), cons(cons(head(vals), p), acc));
  }
}

/** Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests. */
/** @param {readonly (readonly unknown[])[]} prefixes @param {readonly unknown[]} lists @returns {readonly (readonly unknown[])[]} */
function xavCrossLoop(prefixes, lists) {
  if ((lists === null)) {
    return prefixes;
  } else {
    return xavCrossLoop(xavCrossExt(prefixes, head(lists), null), tail(lists));
  }
}

/** Prepend an opcode onto each generated operand tuple and push onto the IR accumulator. */
/** @param {bigint} op @param {readonly (readonly unknown[])[]} tuples @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavCrossEmit(op, tuples, acc) {
  if ((tuples === null)) {
    return acc;
  } else {
    return xavCrossEmit(op, tail(tuples), cons(cons(op, reverse(head(tuples))), acc));
  }
}

/** Emit instructions for the Cartesian product of operand lists under one opcode. */
/** @param {bigint} op @param {readonly unknown[]} lists @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavGenCross(op, lists, acc) {
  return xavCrossEmit(op, xavCrossLoop([null], lists), acc);
}

/** Sweep extended encodings over their register, displacement, and immediate boundaries. */
/** @param {XaiStrList} ccs @param {readonly unknown[]} a0 @returns {readonly unknown[]} */
function xavGenR5Ops(ccs, a0) {
  const regs16 = [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n];
  const dst = [0n, 15n];
  const tb = [0n, 3n, 4n, 5n, 8n, 12n, 13n, 15n];
  const ti = [0n, 1n, 5n, 12n, 13n, 15n];
  const ds = [0n, 1n, -1n, 127n, -128n, 128n, -129n, 65536n, -65536n];
  const ids = [0n, -128n, 127n, 128n, -129n, 70000n];
  const __th_1 = a0;
  const __th_2 = xavGenCross(140n, [ccs, regs16], __th_1);
  const __th_3 = xavGenCross(141n, [regs16], __th_2);
  const __th_4 = xavGenCross(142n, [tb, ds, [-1n, -2147483648n, 0n, 127n, 2147483647n]], __th_3);
  const __th_5 = xavGenCross(143n, [[0n, 8n, 15n], tb, ds], __th_4);
  const __th_6 = xavGenCross(144n, [tb, ds, [0n, 3n, 4n, 5n, 8n, 12n, 15n]], __th_5);
  const __th_7 = xavGenCross(145n, [[8n, 16n, 32n], [0n, 5n, 8n, 15n], regs16], __th_6);
  const __th_8 = xavGenCross(148n, [dst, [0n, 3n, 4n, 5n, 12n, 13n], ti, [0n, 1n, 2n, 3n], ids], __th_7);
  const __th_9 = xavGenCross(150n, [[0n, 8n, 4096n, 65496n, 63424n, 2147483647n], [-1n, -2147483648n, 0n, 2147483647n, 7n]], __th_8);
  const __th_10 = xavGenCross(40n, [dst, [0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], ids], __th_9);
  const __th_11 = xavGenCross(41n, [[0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], dst, ids], __th_10);
  const __th_12 = xavGenCross(42n, [dst, [0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], ids], __th_11);
  const __th_13 = xavGenCross(43n, [[0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], dst, ids], __th_12);
  const __th_14 = xavGenCross(44n, [dst, [0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], ids], __th_13);
  const __th_15 = xavGenCross(45n, [[0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], dst, ids], __th_14);
  const __th_16 = xavGenCross(120n, [dst, [0n, 4n, 5n, 12n, 13n], [1n, 5n, 12n, 15n], ids], __th_15);
  const __th_17 = xavGenSseMem(151n, [0n, 7n, 8n, 12n, 15n], [0n, 4n, 5n, 12n, 13n], [0n, 16n, -16n, 256n], __th_16);
  const __th_18 = xavGenRrOps([152n, 153n, 154n, 156n, 158n, 159n, 160n, 179n], [cons(0n, 1n), cons(0n, 7n), cons(7n, 8n), cons(8n, 12n), cons(12n, 15n), cons(15n, 0n)], __th_17);
  const __th_19 = xavGenCross(155n, [[0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n], [0n, 14n, 27n, 177n, 255n]], __th_18);
  const __th_20 = xavGenCross(157n, [[0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n], [0n, 4n, 8n, 12n, 16n, 255n]], __th_19);
  const __th_21 = xavGenCross(161n, [[0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n]], __th_20);
  const __th_22 = xavGenCross(162n, [[0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n], [0n, 7n, 8n, 15n]], __th_21);
  const __th_23 = xavGenCross(163n, [regs16, regs16], __th_22);
  const __th_24 = xavGenRrOps([164n, 165n, 166n, 167n, 168n, 169n, 170n, 173n], [cons(0n, 1n), cons(0n, 7n), cons(7n, 8n), cons(8n, 12n), cons(12n, 15n), cons(15n, 0n)], __th_23);
  const __th_25 = xavGenSseMem(171n, [0n, 7n, 8n, 12n, 15n], [0n, 4n, 5n, 12n, 13n], [0n, 16n, -16n, 256n], __th_24);
  const __th_26 = xavGenCross(172n, [[0n, 8n, 15n], [0n, 7n, 12n], [0n, 8n, 15n]], __th_25);
  const __th_27 = xavGenCross(174n, [[0n, 8n, 15n], [0n, 7n, 12n], [0n, 8n, 15n]], __th_26);
  const __th_28 = xavGenCross(175n, [[0n, 8n, 15n], [0n, 7n, 12n], [0n, 8n, 15n]], __th_27);
  const __th_29 = xavGenCross(176n, [[0n, 8n, 15n], [0n, 7n, 12n], [0n, 8n, 15n]], __th_28);
  const __th_30 = xavGenCross(177n, [regs16], __th_29);
  return xavGenCross(178n, [regs16], __th_30);
}

/**
 * Build exhaustive executable IR covering all 172 executable opcodes in 0..179 (excluding data pseudos 46..50 and
 * reserved 146, 147, 149) plus indexed-with-displacement forms (40..45, 120, 148).
 */
/** @returns {readonly unknown[]} */
function xavBuildEncCodeIr() {
  const ccs = ["e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"];
  const trickyBases = [0n, 3n, 4n, 5n, 8n, 12n, 13n, 15n];
  const trickyIdxs = [0n, 1n, 5n, 12n, 13n, 15n];
  const disps = [0n, 1n, -1n, 127n, -128n, 128n, -129n, 65536n, -65536n];
  const movriImms = [
    0n,
    1n,
    -1n,
    127n,
    -128n,
    128n,
    2147483647n,
    -2147483648n,
    4294967295n,
    -4294967296n,
    1152921504606846975n,
    -1152921504606846976n,
    -9223372036854775808n
  ];
  const rrPairs = [cons(0n, 1n), cons(3n, 4n), cons(5n, 12n), cons(8n, 13n), cons(14n, 15n), cons(15n, 0n)];
  const xPairs = [cons(0n, 1n), cons(0n, 7n), cons(7n, 8n), cons(8n, 12n), cons(12n, 15n), cons(15n, 0n)];
  const xregs = [0n, 7n, 8n, 12n, 15n];
  const mBases = [0n, 4n, 5n, 12n, 13n];
  const mDisps = [0n, 16n, -16n, 256n];
  const a = xavPushInsts(null, 0n(".Lstart"), 0n("_start"));
  const a_2 = xavGenRrPairs(1n, rrPairs, a);
  const a_3 = xavGenMovMemBases(trickyBases, disps, a_2);
  const a_4 = xavGenMovRiImms([0n, 3n, 4n, 5n, 8n, 12n, 13n, 15n], movriImms, a_3);
  const a_5 = xavGenJccAll(5n, ccs, ".Lfar", a_4);
  const a_6 = xavPushInsts(a_5, 7n(".Lfar"));
  const a_7 = xavPushInsts(a_6, 9n(".Lfar"));
  const a_8 = xavPushInsts(a_7, 0n(".Lsh_bwd"));
  const a_9 = xavGenJccAll(6n, ccs, ".Lsh_fwd", a_8);
  const a_10 = xavPushInsts(a_9, 8n(".Lsh_fwd"));
  const a_11 = xavPushInsts(a_10, 6n("e", ".Lsh_bwd"));
  const a_12 = xavPushInsts(a_11, 8n(".Lsh_bwd"));
  const a_13 = xavPushInsts(a_12, 0n(".Lsh_fwd"));
  const a_14 = xavGenAluriOps([10n, 11n, 12n, 31n, 32n, 33n], [0n, 4n, 5n, 8n, 12n, 15n], [0n, 1n, -1n, 127n, -128n, 128n, -1000n, 100000n], a_13);
  const a_15 = xavGenAluriRegs(13n, [0n, 1n, 3n, 4n, 5n, 7n, 8n, 12n, 15n], [0n, 7n, 127n, 128n, 65535n, -1n], a_14);
  const a_16 = xavPushInsts(a_15, 15n(0n, ".Lfar"), 15n(12n, ".Lfar"), 15n(15n, ".Lstart"));
  const a_17 = xavPushInsts(a_16, 16n(0n, ".Lfar"), 16n(13n, ".Lfar"), 16n(15n, ".Lstart"));
  const a_18 = xavPushInsts(a_17, 17n(".Lfar", 0n), 17n(".Lfar", 12n), 17n(".Lstart", 15n));
  const a_19 = xavPushInsts(a_18, 18n(0n), 18n(5n), 18n(8n), 18n(15n));
  const a_20 = xavPushInsts(a_19, 19n(15n), 19n(8n), 19n(5n), 19n(0n));
  const a_21 = xavPushInsts(a_20, 20n(0n), 20n(7n), 20n(-128n), 20n(127n), 20n(128n), 20n(100000n), 20n(-100000n));
  const a_22 = xavGenRrOps([22n, 23n, 24n, 25n, 26n, 27n, 28n, 29n, 30n, 37n], rrPairs, a_21);
  const a_23 = xavGenAluriOps([34n, 35n, 36n], [0n, 1n, 8n, 12n, 15n], [1n, 3n, 7n, 31n, 63n], a_22);
  const a_24 = xavPushInsts(a_23, 57n(0n), 57n(12n), 58n(1n), 58n(15n), 67n(8n), 67n(13n));
  const a_25 = xavPushInsts(a_24, 38n(0n, 0n, 0n), 38n(15n, 4n, 0n), 38n(8n, 5n, 0n), 38n(12n, 12n, 16n), 38n(13n, 13n, 128n));
  const a_26 = xavPushInsts(a_25, 39n(0n, 0n, 0n), 39n(4n, 0n, 4n), 39n(5n, 0n, 7n), 39n(12n, 16n, 12n), 39n(13n, 128n, 15n));
  const a_27 = xavGenSibAll([0n, 4n, 5n, 12n, 13n], trickyIdxs, a_26);
  const a_28 = xavGenAlign16Shifts(a_27);
  const a_29 = xavPushInsts(a_28, 52n(), 53n(), 54n(), 55n());
  const a_30 = xavGenRrPairs(56n, rrPairs, a_29);
  const a_31 = xavPushInsts(a_30, 59n(0n), 59n(11n), 59n(15n), 60n(2n), 60n(11n), 60n(12n));
  const a_32 = xavPushInsts(a_31, 61n(0n), 61n(12n), 62n(3n), 62n(15n), 63n(1n), 63n(13n), 64n(2n), 64n(14n), 65n(6n), 65n(11n), 66n(7n), 66n(15n));
  const a_33 = xavPushInsts(a_32, 68n(), 75n());
  const a_34 = xavGenRrOps([69n, 78n, 139n], rrPairs, a_33);
  const a_35 = xavPushInsts(a_34, 70n(0n, 0n), 70n(9n, 224n), 70n(15n, 65496n), 71n(0n, 0n), 71n(216n, 9n), 71n(65496n, 15n));
  const a_36 = xavPushInsts(a_35, 72n(3n, 0n, 0n), 72n(4n, 8n, 12n), 72n(13n, 0n, 15n), 73n(0n, 0n, 1n), 73n(12n, 16n, 14n), 73n(5n, 0n, 9n), 74n(3n, 0n, 2n), 74n(12n, 128n, 15n), 74n(13n, 0n, 8n));
  const a_37 = xavGenCmovAll(ccs, a_36);
  const a_38 = xavPushInsts(a_37, 77n(0n, 3n, 8n), 77n(8n, 15n, -128n), 77n(12n, 13n, 100000n));
  const a_39 = xavGenRrOps([79n, 80n, 84n, 92n, 93n], xPairs, a_38);
  const a_40 = xavGenSseMem(81n, xregs, mBases, mDisps, a_39);
  const a_41 = xavGenRrOps([82n, 83n, 85n, 86n, 87n, 88n, 89n, 90n, 91n, 94n, 99n, 100n, 101n, 102n], xPairs, a_40);
  const a_42 = xavGenSseMem(95n, xregs, mBases, mDisps, a_41);
  const a_43 = xavGenSseMem(96n, xregs, mBases, mDisps, a_42);
  const a_44 = xavGenSseMem(97n, xregs, mBases, mDisps, a_43);
  const a_45 = xavGenSseMem(98n, xregs, mBases, mDisps, a_44);
  const a_46 = xavPushInsts(a_45, 103n(), 104n(), 105n());
  const a_47 = xavGenSseMem(106n, xregs, mBases, mDisps, a_46);
  const a_48 = xavGenSseMem(107n, xregs, mBases, mDisps, a_47);
  const a_49 = xavPushInsts(a_48, 108n(0n, 7n, 8n), 108n(8n, 12n, 15n), 108n(15n, 0n, 12n));
  const a_50 = xavPushInsts(a_49, 109n(0n, 7n, 8n), 109n(12n, 15n, 0n), 109n(8n, 8n, 15n));
  const a_51 = xavPushInsts(a_50, 110n(0n, 7n, 8n), 110n(8n, 12n, 15n), 110n(15n, 8n, 0n));
  const a_52 = xavGenSseMem(111n, xregs, mBases, mDisps, a_51);
  const a_53 = xavPushInsts(a_52, 112n(0n, 7n, 0n), 112n(0n, 7n, 1n), 112n(8n, 15n, 0n), 112n(15n, 12n, 1n));
  const a_54 = xavPushInsts(a_53, 113n(0n, 0n, 0n), 113n(8n, 12n, 15n), 113n(15n, 15n, 15n));
  const a_55 = xavGenSseMem(114n, xregs, mBases, mDisps, a_54);
  const a_56 = xavGenSseMem(115n, xregs, mBases, mDisps, a_55);
  const a_57 = xavGenRrOps([116n, 117n, 118n, 119n, 132n, 133n], xPairs, a_56);
  const a_58 = xavPushInsts(a_57, 132n(4n, 0n), 132n(5n, 8n), 132n(13n, 15n));
  const a_59 = xavPushInsts(a_58, 120n(0n, 0n, 1n), 120n(15n, 4n, 5n), 120n(8n, 5n, 12n), 120n(12n, 12n, 13n), 120n(14n, 13n, 15n));
  const a_60 = xavGenSseMem(121n, xregs, mBases, mDisps, a_59);
  const a_61 = xavGenSseMem(134n, xregs, mBases, mDisps, a_60);
  const a_62 = xavGenSseMem(135n, xregs, mBases, mDisps, a_61);
  const a_63 = xavGenSseMem(136n, xregs, mBases, mDisps, a_62);
  const a_64 = xavGenAluriOps([137n], [0n, 1n, 3n, 8n, 12n, 15n], [0n, 1n, 7n, 13n, 16n, 31n], a_63);
  const a_65 = xavPushInsts(a_64, 138n(0n), 138n(1n), 138n(3n), 138n(7n), 138n(8n), 138n(12n), 138n(15n));
  const a_66 = xavGenSseMem(122n, xregs, mBases, mDisps, a_65);
  const a_67 = xavPushInsts(a_66, 123n(0n, 7n, 8n), 123n(8n, 12n, 15n), 123n(15n, 0n, 12n));
  const a_68 = xavPushInsts(a_67, 124n(0n, 7n, 8n), 124n(12n, 15n, 0n), 124n(8n, 8n, 15n));
  const a_69 = xavPushInsts(a_68, 125n(0n, 7n, 8n), 125n(8n, 12n, 15n), 125n(15n, 8n, 0n));
  const a_70 = xavGenSseMem(126n, xregs, mBases, mDisps, a_69);
  const a_71 = xavGenSseMem(127n, xregs, mBases, mDisps, a_70);
  const a_72 = xavGenSseMem(128n, xregs, mBases, mDisps, a_71);
  const a_73 = xavPushInsts(a_72, 129n(0n, 7n, 8n), 129n(8n, 12n, 15n), 129n(15n, 0n, 12n));
  const a_74 = xavPushInsts(a_73, 130n(0n, 7n, 8n), 130n(12n, 15n, 0n), 130n(8n, 8n, 15n));
  const a_75 = xavPushInsts(a_74, 131n(0n, 7n, 8n), 131n(8n, 12n, 15n), 131n(15n, 8n, 0n));
  const a_76 = xavGenR5Ops(ccs, a_75);
  const a_77 = xavPushInsts(a_76, 21n(), 0n(".Lfar"));
  return reverse(a_77);
}

/** Build IR for xa-check-enc-sizes covering all 177 active opcodes in 0..179 (adds data pseudos 46..50). */
/** @returns {readonly unknown[]} */
function xavBuildEncAll114Ir() {
  const tail_2 = [[50n], [46n, 123456789n], [47n, "_start"], [48n, "hello_alien"], [49n, 13n], [50n], [51n]];
  return xavAppendFast(xavBuildEncCodeIr(), tail_2);
}

/** Skip one horizontal whitespace run without constructing a list of individual bytes. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xavSkipHws(s, i, n) {
  if (((i < n) &&
    al_truthy((() => {
      const b = al_at(s, i);
      return (al_bool((b === 32n)) || al_bool((b === 9n)));
    })()))) {
    return xavSkipHws(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Preserve existing single spaces and slice only at tabs or runs that actually need normalizing. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XaiStrList} acc @returns {string} */
function xavCollapseWsLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    if ((acc === null)) {
      return s;
    } else {
      return bytesConcat(reverse(cons(al_sub(s, start, n), acc)));
    }
  } else {
    const b = al_at(s, i);
    if (((b === 32n) || (b === 9n))) {
      const end = xavSkipHws(s, al_wrap((i + 1n)), n);
      if (((b === 32n) && (end === al_wrap((i + 1n))))) {
        return xavCollapseWsLoop(s, end, n, start, acc);
      } else {
        return xavCollapseWsLoop(s, end, n, end, cons(" ", cons(al_sub(s, start, i), acc)));
      }
    } else {
      return xavCollapseWsLoop(s, al_wrap((i + 1n)), n, start, acc);
    }
  }
}

/** Trim and normalize horizontal whitespace without changing instruction boundaries or operands. */
/** @param {string} s @returns {string} */
function xavCollapseWs(s) {
  const t1 = xavTrim(s);
  return xavCollapseWsLoop(t1, 0n, al_len(t1), 0n, null);
}

/** Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<'). */
/** @param {string} s @param {bigint} chByte @returns {string} */
function xavStripFromChar(s, chByte) {
  const p = bytesFindByte(s, 0n, chByte);
  if ((p < 0n)) {
    return s;
  } else {
    return al_sub(s, 0n, p);
  }
}

/** Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment. */
/** @param {string} raw */
function xavExtractCommentAddr(raw) {
  const h = bytesFindByte(raw, 0n, 35n);
  if ((h < 0n)) {
    return null;
  } else {
    const after = xavTrim(al_sub(raw, al_wrap((h + 1n)), al_len(raw)));
    const sp = bytesFindByte(after, 0n, 32n);
    const tok = ((sp < 0n) ? after : al_sub(after, 0n, sp));
    return xavParseHex(tok);
  }
}

/** Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes. */
/** @param {string} raw @returns {string} */
function xavPreCleanDisasm(raw) {
  const s0 = xavStripFromChar(raw, 35n);
  const s1 = xavStripFromChar(s0, 60n);
  const s2 = xavCollapseWs(s1);
  if (al_truthy(xavStrStartsWithP(s2, "rex "))) {
    return al_sub(s2, 4n, al_len(s2));
  } else {
    return s2;
  }
}

/** Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>! */
/** @param {string} s @param {XaiIntIntMap} a2i */
function xavNormRipExpr(s, ripTgt, a2i, baseAddr) {
  const p0 = stringFind(s, "[rip+", 0n);
  const p = ((p0 >= 0n) ? p0 : stringFind(s, "[rip-", 0n));
  if ((p < 0n)) {
    return [true, s, null];
  } else {
    const rb = bytesFindByte(s, p, 93n);
    if ((rb < 0n)) {
      return [null, s, "malformed [rip...] operand"];
    } else if ((ripTgt === null)) {
      return [null, s, ("missing resolved target address for RIP-relative insn: " + s)];
    } else {
      const rep = (
        a2i.has(ripTgt)
          ? ("[rip->TGT#" + al_str(a2i.get(ripTgt)) + "]")
          : ("[rip->OFF#" + al_str((ripTgt - baseAddr)) + "]")
      );
      return [true, (al_sub(s, 0n, p) + rep + al_sub(s, al_wrap((rb + 1n)), al_len(s))), null];
    }
  }
}

/** Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings. */
/** @param {string} r @returns {string} */
function xavReg32To64(r) {
  if (al_equal(r, "eax")) {
    return "rax";
  } else if (al_equal(r, "ecx")) {
    return "rcx";
  } else if (al_equal(r, "edx")) {
    return "rdx";
  } else if (al_equal(r, "ebx")) {
    return "rbx";
  } else if (al_equal(r, "esp")) {
    return "rsp";
  } else if (al_equal(r, "ebp")) {
    return "rbp";
  } else if (al_equal(r, "esi")) {
    return "rsi";
  } else if (al_equal(r, "edi")) {
    return "rdi";
  } else if (al_equal(r, "r8d")) {
    return "r8";
  } else if (al_equal(r, "r9d")) {
    return "r9";
  } else if (al_equal(r, "r10d")) {
    return "r10";
  } else if (al_equal(r, "r11d")) {
    return "r11";
  } else if (al_equal(r, "r12d")) {
    return "r12";
  } else if (al_equal(r, "r13d")) {
    return "r13";
  } else if (al_equal(r, "r14d")) {
    return "r14";
  } else if (al_equal(r, "r15d")) {
    return "r15";
  } else {
    return r;
  }
}

/** Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings. */
/** @param {string} r @returns {string} */
function xavReg8To64(r) {
  if (al_equal(r, "al")) {
    return "rax";
  } else if (al_equal(r, "cl")) {
    return "rcx";
  } else if (al_equal(r, "dl")) {
    return "rdx";
  } else if (al_equal(r, "bl")) {
    return "rbx";
  } else if (al_equal(r, "spl")) {
    return "rsp";
  } else if (al_equal(r, "bpl")) {
    return "rbp";
  } else if (al_equal(r, "sil")) {
    return "rsi";
  } else if (al_equal(r, "dil")) {
    return "rdi";
  } else if (al_equal(r, "r8b")) {
    return "r8";
  } else if (al_equal(r, "r9b")) {
    return "r9";
  } else if (al_equal(r, "r10b")) {
    return "r10";
  } else if (al_equal(r, "r11b")) {
    return "r11";
  } else if (al_equal(r, "r12b")) {
    return "r12";
  } else if (al_equal(r, "r13b")) {
    return "r13";
  } else if (al_equal(r, "r14b")) {
    return "r14";
  } else if (al_equal(r, "r15b")) {
    return "r15";
  } else {
    return r;
  }
}

/** Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch. */
/** @param {string} m @returns {boolean} */
function xavIsBranchMnemP(m) {
  return (
    al_equal(m, "jmp") ||
    (
      al_equal(m, "call") ||
      (
        al_equal(m, "je") ||
        (
          al_equal(m, "jne") ||
          (
            al_equal(m, "jl") ||
            (
              al_equal(m, "jle") ||
              (
                al_equal(m, "jg") ||
                (
                  al_equal(m, "jge") ||
                  (
                    al_equal(m, "jb") ||
                    (
                      al_equal(m, "jbe") ||
                      (
                        al_equal(m, "ja") ||
                        (
                          al_equal(m, "jae") ||
                          (al_equal(m, "jo") || (al_equal(m, "jno") || (al_equal(m, "js") || al_equal(m, "jns"))))
                        )
                      )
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

/** Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!) */
/** @param {string} s @returns {boolean} */
function xavIsNopLineP(s) {
  return (
    al_equal(s, "nop")
      ? true
      : al_or(
        xavStrStartsWithP(s, "nop "),
        () => al_or(
          xavStrStartsWithP(s, "cs nop"),
          () => al_or(
            xavStrStartsWithP(s, "data16 cs nop"),
            () => al_or(
              xavStrStartsWithP(s, "data16 nop"),
              () => (al_equal(s, "data16 xchg ax,ax") || al_equal(s, "xchg ax,ax"))
            )
          )
        )
      )
  );
}

/** Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices. */
/** @param {string} raw @param {XaiIntIntMap} a2i */
function xavNormDisasmInsn(raw, a2i, baseAddr) {
  const ripTgt = xavExtractCommentAddr(raw);
  const s3 = xavPreCleanDisasm(raw);
  const s4 = (al_truthy(xavStrStartsWithP(s3, "movabs ")) ? ("mov " + al_sub(s3, 7n, al_len(s3))) : s3);
  const [okR, s5, errR] = xavNormRipExpr(s4, ripTgt, a2i, baseAddr);
  if ((okR === null)) {
    return [null, s5, errR];
  } else {
    const sp = bytesFindByte(s5, 0n, 32n);
    if ((sp < 0n)) {
      return [true, s5, null];
    } else {
      const mnem = al_sub(s5, 0n, sp);
      const ops = al_sub(s5, al_wrap((sp + 1n)), al_len(s5));
      const cm = bytesFindByte(ops, 0n, 44n);
      if ((al_truthy(xavIsBranchMnemP(mnem)) &&
        al_truthy(xavAllHexP((al_truthy(xavStrStartsWithP(ops, "0x")) ? al_sub(ops, 2n, al_len(ops)) : ops))))) {
        const btgt = xavParseHex(ops);
        if (((!(btgt === null)) && a2i.has(btgt))) {
          return [true, (mnem + " TGT#" + al_str(a2i.get(btgt))), null];
        } else {
          return [null, s5, ("branch/call target address " + ops + " does not land on an instruction boundary")];
        }
      } else if (((al_equal(mnem, "shl") ||
          al_equal(mnem, "shr") ||
          al_equal(mnem, "sar") ||
          al_equal(mnem, "ror")) &&
        al_truthy(xavStrEndsWithP(ops, ",1")))) {
        return [true, (mnem + " " + al_sub(ops, 0n, al_wrap((al_len(ops) - 2n))) + ",0x1"), null];
      } else if ((al_equal(mnem, "mov") && (cm > 0n))) {
        const lhs = al_sub(ops, 0n, cm);
        const rhs = al_sub(ops, al_wrap((cm + 1n)), al_len(ops));
        if ((al_truthy(xavStrStartsWithP(rhs, "0x")) && (al_len(rhs) <= 10n))) {
          return [true, ("mov " + xavReg32To64(lhs) + "," + rhs), null];
        } else {
          return [true, s5, null];
        }
      } else if ((al_equal(mnem, "test") && (cm > 0n))) {
        const lhs = al_sub(ops, 0n, cm);
        const rhs = al_sub(ops, al_wrap((cm + 1n)), al_len(ops));
        if (al_truthy(xavStrStartsWithP(rhs, "0x"))) {
          const v = xavParseHex(rhs);
          if (((!(v === null)) && (v >= 0n) && (v <= 127n))) {
            return [true, ("test " + xavReg8To64(lhs) + "," + rhs), null];
          } else {
            return [true, s5, null];
          }
        } else {
          return [true, s5, null];
        }
      } else {
        return [true, s5, null];
      }
    }
  }
}

/** Pass 1: collect (addr . body) for non-NOP insns, build addr->next-real-idx map, reject "(bad)"! */
/** @param {XaiStrList} lines @param {bigint} curIdx @param {XaiIntIntMap} a2i @param {readonly [bigint, string][]} acc */
function xavParseObjdumpP1(lines, curIdx, baseAddr, a2i, acc) {
  if ((lines === null)) {
    return [true, reverse(acc), a2i, baseAddr, null];
  } else {
    const ln = head(lines);
    const tab = bytesFindByte(ln, 0n, 9n);
    if ((tab < 0n)) {
      return xavParseObjdumpP1(tail(lines), curIdx, baseAddr, a2i, acc);
    } else {
      const pfx = xavTrim(al_sub(ln, 0n, tab));
      const plen = al_len(pfx);
      if (((plen === 0n) || (!(al_at(pfx, al_wrap((plen - 1n))) === 58n)))) {
        return xavParseObjdumpP1(tail(lines), curIdx, baseAddr, a2i, acc);
      } else {
        const addr = xavParseHex(al_sub(pfx, 0n, al_wrap((plen - 1n))));
        const body = xavTrim(al_sub(ln, al_wrap((tab + 1n)), al_len(ln)));
        if (((addr === null) || (al_len(body) === 0n))) {
          return xavParseObjdumpP1(tail(lines), curIdx, baseAddr, a2i, acc);
        } else if (al_truthy(xavStrContainsP(body, "(bad)"))) {
          return [null, null, a2i, baseAddr, ("illegal/bad x86-64 encoding at " + pfx + " " + body)];
        } else {
          const base2 = ((baseAddr === null) ? addr : baseAddr);
          const a2i2 = mapPut(a2i, addr, curIdx);
          const clean = xavPreCleanDisasm(body);
          if (al_truthy(xavIsNopLineP(clean))) {
            return xavParseObjdumpP1(tail(lines), curIdx, base2, a2i2, acc);
          } else {
            return xavParseObjdumpP1(tail(lines), al_wrap((curIdx + 1n)), base2, a2i2, cons(cons(addr, body), acc));
          }
        }
      }
    }
  }
}

/** Pass 2: normalize every instruction resolving exact branch & RIP target indices! */
/** @param {readonly [bigint, string][]} rawList @param {XaiIntIntMap} a2i @param {XaiStrList} acc */
function xavParseObjdumpP2(rawList, a2i, baseAddr, acc) {
  if ((rawList === null)) {
    return [true, reverse(acc), null];
  } else {
    const body = tail(head(rawList));
    const [ok, norm, err] = xavNormDisasmInsn(body, a2i, baseAddr);
    if ((ok === null)) {
      return [null, null, err];
    } else {
      return xavParseObjdumpP2(tail(rawList), a2i, baseAddr, cons(norm, acc));
    }
  }
}

/**
 * Parse objdump output into normalized instruction list with exact branch/RIP target verification!
 * Returns (values ok-p norm-insts err-msg)
 */
/** @param {XaiStrList} lines */
function xavParseObjdump(lines) {
  const [ok1, rawList, a2i, baseAddr, err1] = xavParseObjdumpP1(lines, 0n, null, new Map(), null);
  if ((ok1 === null)) {
    return [null, null, err1];
  } else {
    return xavParseObjdumpP2(rawList, a2i, baseAddr, null);
  }
}

/** Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence. */
/** @param {XaiStrList} xs @param {XaiStrList} ys @param {bigint} idx */
function xavCmpDisasmLoop(xs, ys, idx) {
  if (((xs === null) && (ys === null))) {
    return [true, idx, null];
  } else if (((xs === null) || (ys === null))) {
    return [null, idx, ("instruction count mismatch at #" + al_str(idx) + " (ELF=" + ((xs === null) ? "<EOF>" : head(xs)) + ", GAS=" + ((ys === null) ? "<EOF>" : head(ys)) + ")")];
  } else if ((!(al_equal(head(xs), head(ys))))) {
    return [null, idx, ("disassembly mismatch at #" + al_str(idx) + ": ELF='" + head(xs) + "' vs GAS='" + head(ys) + "'")];
  } else {
    return xavCmpDisasmLoop(tail(xs), tail(ys), al_wrap((idx + 1n)));
  }
}

/** Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!) */
/** @param {string} objdump @param {string} elfPath @caps (!fs-ro !exec) */
function xavDisasmElf(objdump, elfPath) {
  return xavBindOk(xavFail3, (ok1(out1)(
    xavRunCmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", elfPath], "objdump ELF"),
    out1
  ))((pok1(ins1, err1))(xavParseObjdump(xavSplitLines(out1)))), (
    (!(ins1 === null))
      ? [true, ins1, null]
      : (() => {
        const raw = readFile(elfPath);
        const rlen = al_len(raw);
        if ((rlen < 176n)) {
          return [null, null, "ELF binary smaller than 176 bytes"];
        } else {
          const codeEnd = bytesU64At(raw, 96n);
          if (((codeEnd < 176n) || (codeEnd > rlen))) {
            return [null, null, ("invalid ELF PT_LOAD[0] filesz=" + al_str(codeEnd))];
          } else {
            return xavBindOk(xavFail3, (ok2(out2)(
              xavRunCmd([
                objdump,
                "-D",
                "-b",
                "binary",
                "-m",
                "i386:x86-64",
                "-M",
                "intel",
                "--no-show-raw-insn",
                "--start-address=176",
                ("--stop-address=" + al_str(codeEnd)),
                elfPath
              ], "objdump binary ELF"),
              out2
            ))(), xavParseObjdump(xavSplitLines(out2)));
          }
        }
      })()
  ));
}

/**
 * Full Part B encoder cross-checker
 * Returns (values ok-p summary-msg)
 * Fallback encoder gate returning (values ok msg skip-line) without stdout I/O so workers never interleave output.
 */
/** @param {string} comp @param {string} td @caps (!fs !exec) */
function xavRunCheckSizesOnlyQuiet(comp, td) {
  const pAll = xavPathJoin(td, "enc_all114.ir");
  const skipMsg = "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found";
  writeFile(pAll, xavFmtIrLoop(xavBuildEncAll114Ir(), null));
  const [okSz, outSz] = xavRunCmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", pAll], "xa-check-enc-sizes");
  if ((okSz === null)) {
    return [null, outSz, skipMsg];
  } else {
    const sSz = xavTrim(outSz);
    if ((!(al_truthy(xavStrContainsP(sSz, "OK:"))))) {
      return [null, ("xa-check-enc-sizes did not report OK:<N>: " + sSz), skipMsg];
    } else {
      return [true, ("sizes=" + sSz + " elf_vs_gas=SKIPPED(objdump not found)"), skipMsg];
    }
  }
}

/** Part B encoder cross-checker returning (values ok msg skip-line) for race-free worker execution. */
/** @param {string} comp @param {string} td @caps (!fs !exec) */
function xavRunCheckEncoderQuiet(comp, td) {
  const objdump = xavResolveTool("objdump");
  const gas = xavResolveTool("as");
  if ((objdump === null)) {
    return xavRunCheckSizesOnlyQuiet(comp, td);
  } else {
    const ir114 = xavBuildEncAll114Ir();
    const ircode = xavBuildEncCodeIr();
    const pAll = xavPathJoin(td, "enc_all114.ir");
    const pCode = xavPathJoin(td, "enc_code.ir");
    const pElf = xavPathJoin(td, "enc_direct.elf");
    const pGas = xavPathJoin(td, "enc_gas.s");
    const pObj = xavPathJoin(td, "enc_gas.o");
    writeFile(pAll, xavFmtIrLoop(ir114, null));
    writeFile(pCode, xavFmtIrLoop(ircode, null));
    const [okSz, outSz] = xavRunCmd([comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", pAll], "xa-check-enc-sizes");
    if ((okSz === null)) {
      return [null, outSz, null];
    } else {
      const sSz = xavTrim(outSz);
      if ((!(al_truthy(xavStrContainsP(sSz, "OK:"))))) {
        return [null, ("xa-check-enc-sizes did not report OK:<N>: " + sSz), null];
      } else {
        const [okElf, outElf] = xavRunCmd([comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", pCode, "--out-elf", pElf], "xa-assemble-raw-ir-elf");
        if ((okElf === null)) {
          return [null, outElf, null];
        } else {
          const [okDe, elfIns, errDe] = xavDisasmElf(objdump, pElf);
          if ((okDe === null)) {
            return [null, errDe, null];
          } else {
            const nElf = xavListLen(elfIns);
            if ((nElf === 0n)) {
              return [null, "ELF disassembly produced 0 instructions", null];
            } else if ((gas === null)) {
              return [true, ("sizes=" + sSz + " elf_insns=" + al_str(nElf) + " elf_vs_gas=SKIPPED(as not found)"), "[SKIP] encoder ELF64-vs-GAS cross-check: as not found"];
            } else {
              const [okG, outG] = xavRunCmd([comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", pCode, "--arg", pGas], "xa-emit-raw-ir-gas-to");
              if ((okG === null)) {
                return [null, outG, null];
              } else {
                const [okAs, outAs] = xavRunCmd([gas, "--64", pGas, "-o", pObj], "gnu-as");
                if ((okAs === null)) {
                  return [null, outAs, null];
                } else {
                  const [okDg, outDg] = xavRunCmd([objdump, "-d", "-M", "intel", "--no-show-raw-insn", pObj], "objdump GAS .o");
                  if ((okDg === null)) {
                    return [null, outDg, null];
                  } else {
                    const [pokG, gasIns, errG] = xavParseObjdump(xavSplitLines(outDg));
                    if ((pokG === null)) {
                      return [null, errG, null];
                    } else {
                      const [okCmp, cnt, cerr] = xavCmpDisasmLoop(elfIns, gasIns, 0n);
                      if ((okCmp === null)) {
                        return [null, cerr, null];
                      } else {
                        return [true, ("sizes=" + sSz + " elf_vs_gas=" + al_str(cnt) + "/" + al_str(cnt) + " exact_match=100%"), null];
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity. */
/** @param {string} comp @param {string} td @caps (!io !fs !exec) */
function xavRunCheckEncoder(comp, td) {
  const [ok, msg, skipMsg] = xavRunCheckEncoderQuiet(comp, td);
  if ((!(skipMsg === null))) {
    print(skipMsg);
  }
  return [ok, msg];
}

/** Print a list of buffered diagnostic lines in canonical order. */
/** @param {XaiStrList} lines @caps !io */
function xavPrintLines(lines) {
  if ((lines === null)) {
    return null;
  } else {
    print(head(lines));
    return xavPrintLines(tail(lines));
  }
}

/** Write the N-22 AIR multi-value `(return-val (values ...))` regression source file into `td` and return its path. */
/** @param {string} td @caps !fs @returns {string} */
function xavWriteN22Reg(td) {
  const lp = (td + "/reg_n22.aln");
  const _w = writeFile(
    lp,
    ("(def throw2 () (return-val (values 10 20)))\n" + "(def throw3 () (return-val (values 10 20 30)))\n" + "(def throw8 () (return-val (values 1 2 3 4 5 6 7 8)))\n" + "(def throw-loop ((i i64) (n i64))\n" + "  (if (>= i n)\n" + "    (return-val (values i (+ i 1) (+ i 2)))\n" + "    (if (= i 3)\n" + "      (return-val (values 100 200))\n" + "      (throw-loop (+ i 1) n))))\n" + "(def throw-arena ((x i64))\n" + "  (with-arena\n" + "    (let ((xs (list x (+ x 1))))\n" + "      (return-val (values (car xs) (car (cdr xs)))))))\n" + "(def main ()\n" + "  (list\n" + "    (mv-let (a b) (catch-return (throw2)) (list a b))\n" + "    (mv-let (a b c) (catch-return (throw3)) (list a b c))\n" + "    (mv-let (a b c d e f g h) (catch-return (throw8)) (list a b c d e f g h))\n" + "    (mv-let (a b) (catch-return (throw-loop 0 5)) (list a b))\n" + "    (mv-let (a b c) (catch-return (throw-loop 4 6)) (list a b c))\n" + "    (mv-let (a b) (catch-return (throw-arena 41)) (list a b))))\n")
  );
  return lp;
}

/**
 * Write the Opus-3 R3 AIR MIR false-positive regression source into `td` and return its path: two case jump tables in
 * one loop whose edge-copy trampolines see different register state (one table also has an `xjtd_` default and the
 * outer join has no direct arm), and fixnum lengths scaled by non-multiple-of-8 immediates live across allocations.
 * Each was reported as an R1 violation before per-table .data jump-table targets, referenced-only `xjta_b_` aliases,
 * and immediate-multiplier imul kinds.
 */
/** @param {string} td @caps !fs @returns {string} */
function xavWriteR3Reg(td) {
  const lp = (td + "/reg_r3.aln");
  const _w = writeFile(
    lp,
    ("(def lp0 (i acc a b)\n" + "  (if (<= i 0) acc\n" + "    (lp0 (- i 1) (case acc ((2 7) i) (1 (len (list 0 (case b (2 b) (10 a) (5 a) (11 b) (8 a) (6 a) (else b)))))\n" + "                   (10 i) (else 0)) a b)))\n" + "(def g (y) (cons y y))\n" + "(def scaled (x y) (let ((n (* (len x) 3))) (list n (g y))))\n" + "(def scaled-neg (x y) (let ((n (* (len x) -7))) (vec n (g y) (g n))))\n" + "(def main () (list (lp0 5 1 2 3) (lp0 7 1 6 8) (scaled \"abc\" 2) (scaled-neg (list 1 2) 3)))\n")
  );
  return lp;
}

/**
 * Write the tail-call regression source into `td` and return its path: adjacent mutually recursive typed functions,
 * an AIR tail call that the x64 backend folds into a conditional tail jcc to another function's entry, and MV values
 * returned through rt_b_funcall inside with-arena (re-tagged only by the gs:[224]/gs:[216] cmovle clamp).
 */
/** @param {string} td @caps !fs @returns {string} */
function xavWriteTailfallReg(td) {
  const lp = (td + "/reg_tailfall.aln");
  const _w = writeFile(
    lp,
    ("(def tf-even ((n i64)) -> i64 (if (fx= n 0) 1 (tf-odd (fx- n 1))))\n" + "(def tf-odd ((n i64)) -> i64 (if (fx= n 0) 0 (tf-even (fx- n 1))))\n" + "(def tf-ping ((n i64)) -> i64 (if (= n 0) 0 (tf-pong (- n 1))))\n" + "(def tf-pong ((n i64)) -> i64 (tf-ping n))\n" + "(def tf-arena (x) (with-arena (funcall (lambda (y) (values (list y) (list y y))) x)))\n" + "(def main () (list (tf-even 10) (tf-odd 7) (tf-ping 5) (mv-let (a b) (tf-arena 3) (list a b))))\n")
  );
  return lp;
}

/** Normalize symbol/string identifier to lowercase string (nil for non-ident) */
function xavAirId(x) {
  if (symbolp(x)) {
    return al_str(x);
  } else if (stringp(x)) {
    return stringDowncase(x);
  } else {
    return null;
  }
}

/** Recognized AIR block terminators */
/** @returns {boolean} */
function xavAirTermOpP(op) {
  return (
    stringp(op) &&
    (
      al_equal(op, "jump") ||
      (
        al_equal(op, "br") ||
        (
          al_equal(op, "switch") ||
          (
            al_equal(op, "ret") ||
            (
              al_equal(op, "tailcall") ||
              (
                al_equal(op, "tailcall.u") ||
                (
                  al_equal(op, "tailcall.clo") ||
                  (
                    al_equal(op, "tailcall.rt") ||
                    (al_equal(op, "h.catch-ret") || (al_equal(op, "trap") || al_equal(op, "unreachable")))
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

/** Tail clauses emitted at end of instructions / terminators by xa-air-print-mod */
/** @returns {boolean} */
function xavAirTailClauseP(x) {
  return (
    pairp(x)
      ? (() => {
        const h = xavAirId(head(x));
        return (
          al_bool((!(h === null))) &&
          (
            al_equal(h, "facts") ||
            (
              al_equal(h, "src") ||
              (
                al_equal(h, "ord") ||
                (
                  al_equal(h, "reuse") ||
                  (al_equal(h, "cap") || (al_equal(h, "eff") || (al_equal(h, "attr") || al_equal(h, "attrs"))))
                )
              )
            )
          )
        );
      })()
      : null
  );
}

/** Verify every element of a list of AIR clauses or subforms is either atomic or a proper list. */
/** @returns {boolean} */
function xavAirClausesProperP(cls) {
  if ((cls === null)) {
    return true;
  } else if ((!pairp(cls))) {
    return null;
  } else if ((pairp(head(cls)) && (xavListLen(head(cls)) < 0n))) {
    return null;
  } else {
    return xavAirClausesProperP(tail(cls));
  }
}

/** Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (values ok-p core-args clauses err). */
/** @param {unknown} xs @param {readonly unknown[]} args @param {readonly unknown[]} cls */
function xavAirSplitClausesLoop(xs, args, cls) {
  if ((xs === null)) {
    return [true, reverse(args), reverse(cls), null];
  } else if ((!pairp(xs))) {
    return [null, null, null, "malformed AIR instruction (dotted tail)"];
  } else {
    const x = head(xs);
    if (al_truthy(xavAirTailClauseP(x))) {
      if (((xavListLen(x) < 1n) || (!al_truthy(xavAirClausesProperP(tail(x)))))) {
        return [null, null, null, "malformed AIR tail clause (dotted tail)"];
      } else {
        return xavAirSplitClausesLoop(tail(xs), args, cons(x, cls));
      }
    } else if ((pairp(x) &&
      (al_equal(xavAirId(head(x)), "blk") || al_equal(xavAirId(head(x)), "default")) &&
      (xavListLen(x) < 2n))) {
      return [null, null, null, "malformed AIR block/default operand (dotted tail)"];
    } else {
      return xavAirSplitClausesLoop(tail(xs), cons(x, args), cls);
    }
  }
}

/** Check whether clause list contains (attr key val) or bare key inside (attrs ...). */
/** @param {unknown} cls @param {string} key @returns {boolean} */
function xavAirClausesHasAttrP(cls, key) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const c = head(cls);
    const h = (pairp(c) ? xavAirId(head(c)) : null);
    if ((al_equal(h, "attr") && pairp(tail(c)) && al_equal(xavAirId(nth(1n, c)), key))) {
      if (pairp(tail(tail(c)))) {
        return al_bool((!(nth(2n, c) === null)));
      } else {
        return true;
      }
    } else if ((al_equal(h, "attrs") && pairp(tail(c)))) {
      if (al_truthy(xavAirListHasIdP(tail(c), key))) {
        return true;
      } else {
        return xavAirClausesHasAttrP(tail(cls), key);
      }
    } else {
      return xavAirClausesHasAttrP(tail(cls), key);
    }
  }
}

/** Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair. */
/** @param {unknown} xs @param {string} key @returns {boolean} */
function xavAirListHasIdP(xs, key) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_equal(xavAirId(head(xs)), key)) {
    return true;
  } else if ((pairp(head(xs)) && al_equal(xavAirId(head(head(xs))), key))) {
    if (pairp(tail(head(xs)))) {
      return al_bool((!(nth(1n, head(xs)) === null)));
    } else {
      return true;
    }
  } else {
    return xavAirListHasIdP(tail(xs), key);
  }
}

/** Extract effect names from function attrs list ((effects ...) ...). */
/** @param {unknown} attrs @returns {boolean} */
function xavAirFnHasAllocEffP(attrs) {
  if ((!pairp(attrs))) {
    return null;
  } else {
    const a = head(attrs);
    const h = (pairp(a) ? xavAirId(head(a)) : null);
    if (al_equal(h, "effects")) {
      return al_or(
        xavAirListHasIdP(tail(a), "alloc"),
        () => al_or(xavAirListHasIdP(tail(a), "move"), () => xavAirListHasIdP(tail(a), "hp"))
      );
    } else {
      return xavAirFnHasAllocEffP(tail(attrs));
    }
  }
}

/** Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec") */
/** @returns {string} */
function xavAirTypeStr(ty) {
  if (symbolp(ty)) {
    return al_str(ty);
  } else if (stringp(ty)) {
    return stringDowncase(ty);
  } else if ((pairp(ty) && (al_equal(xavAirId(head(ty)), "v") || al_equal(xavAirId(head(ty)), "vec")))) {
    return "vec";
  } else {
    return "unknown";
  }
}

/** Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err) */
/** @param {unknown} ps @param {XaiStrPairList} acc */
function xavAirParseParamsLoop(ps, acc) {
  if ((ps === null)) {
    return [true, reverse(acc), null];
  } else if ((!pairp(ps))) {
    return [null, null, "malformed AIR parameter list (dotted tail)"];
  } else {
    const p = head(ps);
    if ((symbolp(p) && (!(p === null)) && (!(al_eq(p, true))))) {
      return xavAirParseParamsLoop(tail(ps), cons(cons(al_str(p), "val"), acc));
    } else if ((pairp(p) && (xavListLen(p) >= 2n))) {
      const nm = xavAirId(nth(0n, p));
      if (((nm === null) || al_equal(nm, "t"))) {
        return [null, null, "invalid AIR parameter name"];
      } else {
        return xavAirParseParamsLoop(tail(ps), cons(cons(nm, xavAirTypeStr(nth(1n, p))), acc));
      }
    } else {
      return [null, null, "malformed AIR parameter"];
    }
  }
}

/** Parse instruction destination spec: either (v ty ...) or ((v1 t1 ...) (v2 t2 ...) ...) */
function xavAirParseDsts(dspec) {
  if ((!pairp(dspec))) {
    return [null, null, "malformed '=' destination"];
  } else if (pairp(head(dspec))) {
    return xavAirParseParamsLoop(dspec, null);
  } else {
    if ((xavListLen(dspec) < 2n)) {
      return [null, null, "malformed single '=' destination"];
    } else {
      const nm = xavAirId(nth(0n, dspec));
      if (((nm === null) || al_equal(nm, "t"))) {
        return [null, null, "invalid '=' destination name"];
      } else {
        return [true, [cons(nm, xavAirTypeStr(nth(1n, dspec)))], null];
      }
    }
  }
}

/** Validate the 2 leading metadata operands `(sym C_NAME) (i nfixed)` for `call.ext` and `call.ext.raw`. */
function xavAirCheckCallExtArgs(op, args) {
  if ((!(al_equal(op, "call.ext") || al_equal(op, "call.ext.raw")))) {
    return null;
  } else if ((xavListLen(args) < 2n)) {
    return (op + " requires at least 2 metadata operands: (sym C_NAME) (i nfixed)");
  } else {
    const a0 = nth(0n, args);
    const a1 = nth(1n, args);
    if ((!(pairp(a0) &&
      al_equal(xavAirId(head(a0)), "sym") &&
      pairp(tail(a0)) &&
      (tail(tail(a0)) === null) &&
      (symbolp(nth(1n, a0)) || stringp(nth(1n, a0)))))) {
      return (op + " operand 0 must be (sym C_NAME)");
    } else if ((!(pairp(a1) &&
      al_equal(xavAirId(head(a1)), "i") &&
      pairp(tail(a1)) &&
      (tail(tail(a1)) === null) &&
      numberp(nth(1n, a1)) &&
      (nth(1n, a1) >= 0n)))) {
      return (op + " operand 1 must be non-negative (i nfixed)");
    } else {
      return null;
    }
  }
}

/** Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err) */
function xavAirParseInst(form) {
  if (((!pairp(form)) || (xavListLen(form) < 1n))) {
    return [null, null, "AIR instruction is not a proper list"];
  } else {
    const hd = xavAirId(head(form));
    if (al_equal(hd, "=")) {
      if ((xavListLen(form) < 3n)) {
        return [null, null, "malformed '=' instruction"];
      } else {
        const [okD, dsts, errD] = xavAirParseDsts(nth(1n, form));
        if ((okD === null)) {
          return [null, null, errD];
        } else {
          const rhs = nth(2n, form);
          const tcls = tail(tail(tail(form)));
          if (((!pairp(rhs)) || (xavListLen(rhs) < 1n))) {
            return [null, null, "malformed '=' RHS"];
          } else if ((!al_truthy(xavAirClausesProperP(tcls)))) {
            return [null, null, "malformed '=' trailing clause (dotted tail)"];
          } else {
            const op = xavAirId(head(rhs));
            if ((op === null)) {
              return [null, null, "missing op in '=' RHS"];
            } else {
              const [okS, args, cls0, errS] = xavAirSplitClausesLoop(tail(rhs), null, null);
              if ((okS === null)) {
                return [null, null, errS];
              } else {
                const ceErr = xavAirCheckCallExtArgs(op, args);
                if ((!(ceErr === null))) {
                  return [null, null, ceErr];
                } else {
                  return [true, [dsts, op, args, xavAppendFast(cls0, tcls)], null];
                }
              }
            }
          }
        }
      }
    } else if ((hd === null)) {
      return [null, null, "missing op in AIR instruction"];
    } else {
      const [okS, args, cls, errS] = xavAirSplitClausesLoop(tail(form), null, null);
      if ((okS === null)) {
        return [null, null, errS];
      } else {
        const ceErr = xavAirCheckCallExtArgs(hd, args);
        if ((!(ceErr === null))) {
          return [null, null, ceErr];
        } else {
          return [true, [null, hd, args, cls], null];
        }
      }
    }
  }
}

/** Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err) */
function xavAirParseBlkRef(x) {
  if ((symbolp(x) && (!(x === null)) && (!(al_eq(x, true))))) {
    return [true, cons(al_str(x), null), null];
  } else if ((pairp(x) && (xavListLen(x) >= 1n) && (!(xavAirId(head(x)) === null)))) {
    return [true, cons(xavAirId(head(x)), tail(x)), null];
  } else {
    return [null, null, "malformed block reference"];
  }
}

/** Extract all SSA variable names (strings) referenced by a single AIR operand */
/** @param {XaiStrList} acc @returns {XaiStrList} */
function xavAirOpndVars(x, acc) {
  if (((x === null) || al_eq(x, true) || numberp(x) || stringp(x))) {
    return acc;
  } else if (symbolp(x)) {
    return cons(al_str(x), acc);
  } else if (pairp(x)) {
    const h = xavAirId(head(x));
    if ((al_equal(h, "i") ||
      al_equal(h, "f") ||
      al_equal(h, "sym") ||
      al_equal(h, "str") ||
      al_equal(h, "data") ||
      al_equal(h, "type") ||
      al_equal(h, "kind") ||
      al_equal(h, "fact") ||
      al_equal(h, "facts") ||
      al_equal(h, "src") ||
      al_equal(h, "ord") ||
      al_equal(h, "reuse") ||
      al_equal(h, "cap") ||
      al_equal(h, "eff") ||
      al_equal(h, "attr") ||
      al_equal(h, "attrs"))) {
      return acc;
    } else if (al_equal(h, "blk")) {
      if ((pairp(tail(x)) && pairp(tail(tail(x))))) {
        return xavAirOpndsVarsLoop(tail(tail(x)), acc);
      } else {
        return acc;
      }
    } else if (al_equal(h, "default")) {
      if ((pairp(tail(x)) && pairp(nth(1n, x)))) {
        return xavAirOpndsVarsLoop(tail(nth(1n, x)), acc);
      } else {
        return acc;
      }
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/** Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`. */
/** @param {unknown} xs @param {XaiStrList} acc @returns {XaiStrList} */
function xavAirOpndsVarsLoop(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else {
    return xavAirOpndsVarsLoop(tail(xs), xavAirOpndVars(head(xs), acc));
  }
}

/** Extract all (blk bname arg...) handler/branch block refs embedded in instruction args */
/** @param {unknown} args @param {readonly [string, readonly unknown[]][]} acc @returns {readonly [string, readonly unknown[]][]} */
function xavAirCollectBlkOpndsLoop(args, acc) {
  if ((!pairp(args))) {
    return reverse(acc);
  } else {
    const x = head(args);
    if ((pairp(x) && al_equal(xavAirId(head(x)), "blk") && (xavListLen(x) >= 2n))) {
      const bn = xavAirId(nth(1n, x));
      return xavAirCollectBlkOpndsLoop(tail(args), ((bn === null) ? acc : cons(cons(bn, tail(tail(x))), acc)));
    } else {
      return xavAirCollectBlkOpndsLoop(tail(args), acc);
    }
  }
}

/** Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err) */
/** @param {unknown} arms */
function xavAirParseSwArms(arms, acc) {
  if ((arms === null)) {
    return [true, reverse(acc), null];
  } else if ((!pairp(arms))) {
    return [null, null, "malformed switch arms list (dotted tail)"];
  } else {
    const a = head(arms);
    if ((!(pairp(a) && (xavListLen(a) === 2n)))) {
      return [null, null, "malformed switch arm"];
    } else {
      const [okR, bref, errR] = xavAirParseBlkRef(nth(1n, a));
      if ((okR === null)) {
        return [null, null, errR];
      } else {
        return xavAirParseSwArms(tail(arms), cons(bref, acc));
      }
    }
  }
}

/**
 * Extract terminator CFG targets and value operands:
 * Returns (values ok-p targets-list val-vars err)
 * where targets-list is list of (cons bname arg-list)
 */
function xavAirTermInfo(term) {
  const op = nth(1n, term);
  const args = nth(2n, term);
  if (al_equal(op, "jump")) {
    if ((args === null)) {
      return [null, null, null, "jump missing target block"];
    } else {
      const bn = xavAirId(head(args));
      const bargs = tail(args);
      if ((bn === null)) {
        return [null, null, null, "jump target must be block name"];
      } else {
        return [true, [cons(bn, bargs)], xavAirOpndsVarsLoop(bargs, null), null];
      }
    }
  } else if (al_equal(op, "br")) {
    if ((!(xavListLen(args) === 3n))) {
      return [null, null, null, "br requires (br cond then-tgt else-tgt)"];
    } else {
      const [ok1, r1, e1] = xavAirParseBlkRef(nth(1n, args));
      if ((ok1 === null)) {
        return [null, null, null, ("br then target: " + e1)];
      } else {
        const [ok2, r2, e2] = xavAirParseBlkRef(nth(2n, args));
        if ((ok2 === null)) {
          return [null, null, null, ("br else target: " + e2)];
        } else {
          const v0 = xavAirOpndVars(nth(0n, args), null);
          const v1 = xavAirOpndsVarsLoop(tail(r1), v0);
          const v2 = xavAirOpndsVarsLoop(tail(r2), v1);
          return [true, [r1, r2], v2, null];
        }
      }
    }
  } else if (al_equal(op, "switch")) {
    if ((xavListLen(args) < 3n)) {
      return [null, null, null, "switch requires val, arms, and default"];
    } else {
      const valOp = nth(0n, args);
      const armsForm = nth(1n, args);
      const defForm = nth(2n, args);
      if ((!(pairp(defForm) && al_equal(xavAirId(head(defForm)), "default") && pairp(tail(defForm))))) {
        return [null, null, null, "switch missing (default <blk>)"];
      } else {
        const [okA, arefs, errA] = ((armsForm === null) ? [true, null, null] : xavAirParseSwArms(armsForm, null));
        if ((okA === null)) {
          return [null, null, null, errA];
        } else {
          const [okD, dref, errD] = xavAirParseBlkRef(nth(1n, defForm));
          if ((okD === null)) {
            return [null, null, null, ("switch default target: " + errD)];
          } else {
            const tgts = cons(dref, arefs);
            const v0 = xavAirOpndVars(valOp, null);
            const vs = xavAirCollectTgtsVars(tgts, v0);
            return [true, tgts, vs, null];
          }
        }
      }
    }
  } else if ((al_equal(op, "ret") ||
    al_equal(op, "tailcall") ||
    al_equal(op, "tailcall.u") ||
    al_equal(op, "tailcall.clo") ||
    al_equal(op, "tailcall.rt") ||
    al_equal(op, "h.catch-ret") ||
    al_equal(op, "trap") ||
    al_equal(op, "unreachable"))) {
    return [true, null, xavAirOpndsVarsLoop(args, null), null];
  } else {
    return [null, null, null, ("invalid terminator op: " + op)];
  }
}

/** Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges. */
/** @param {readonly [string, readonly unknown[]][]} tgts @param {XaiStrList} acc @returns {XaiStrList} */
function xavAirCollectTgtsVars(tgts, acc) {
  if ((tgts === null)) {
    return acc;
  } else {
    return xavAirCollectTgtsVars(tail(tgts), xavAirOpndsVarsLoop(tail(head(tgts)), acc));
  }
}

/**
 * Parse all blocks of a function:
 * Returns (values ok-p blks-list bname->id bname->arity err)
 * Each parsed block is: (list bid bname bparams insts-list term)
 */
/** @param {unknown} forms @param {readonly unknown[]} instsAcc @param {string} fnName @param {string} bname */
function xavAirParseBlkBody(forms, instsAcc, fnName, bname) {
  if ((forms === null)) {
    return [null, null, null, (fnName + "/" + bname + ": empty block missing terminator")];
  } else if ((!pairp(forms))) {
    return [null, null, null, (fnName + "/" + bname + ": malformed block body (dotted tail)")];
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const [okI, pi, errI] = xavAirParseInst(f);
    if ((okI === null)) {
      return [null, null, null, (fnName + "/" + bname + ": " + errI)];
    } else {
      const op = nth(1n, pi);
      const hasDsts = al_bool((!(nth(0n, pi) === null)));
      if ((rem === null)) {
        if ((al_truthy(hasDsts) || (!al_truthy(xavAirTermOpP(op))))) {
          return [null, null, null, (fnName + "/" + bname + ": block does not end in a valid terminator (got " + op + ")")];
        } else {
          return [true, reverse(instsAcc), pi, null];
        }
      } else if ((!pairp(rem))) {
        return [null, null, null, (fnName + "/" + bname + ": malformed block body (dotted tail)")];
      } else if (((!al_truthy(hasDsts)) && al_truthy(xavAirTermOpP(op)))) {
        return [null, null, null, (fnName + "/" + bname + ": terminator '" + op + "' in middle of block")];
      } else {
        return xavAirParseBlkBody(rem, cons(pi, instsAcc), fnName, bname);
      }
    }
  }
}

/** Return true when a block's `(attrs ...)` clause list contains the `handler` attribute. */
/** @param {readonly unknown[]} xs @returns {boolean} */
function xavAirBattrsHasHandlerP(xs) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy((() => {
    const a = head(xs);
    return (al_equal(xavAirId(a), "handler") || (pairp(a) && al_equal(xavAirId(head(a)), "handler")));
  })())) {
    return true;
  } else {
    return xavAirBattrsHasHandlerP(tail(xs));
  }
}

/** Return true when every parsed block parameter `(name . ty-str)` has type `"val"`. */
/** @param {XaiStrPairList} ps @returns {boolean} */
function xavAirAllValParamsP(ps) {
  if ((ps === null)) {
    return true;
  } else if (al_equal(tail(head(ps)), "val")) {
    return xavAirAllValParamsP(tail(ps));
  } else {
    return null;
  }
}

/**
 * Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions
 * while populating block ID, arity, and `(is-handler . all-val-p)` metadata maps.
 */
/** @param {unknown} forms @param {bigint} bid @param {readonly unknown[]} blks @param {XaiStrIntMap} b2i @param {XaiStrIntMap} b2a @param {XaiBlkMetaMap} b2h @param {string} fnName */
function xavAirParseBlocksLoop(forms, bid, blks, b2i, b2a, b2h, fnName) {
  if ((forms === null)) {
    if ((bid === 0n)) {
      return [null, null, null, null, null, (fnName + ": function has zero blocks")];
    } else {
      return [true, reverse(blks), b2i, b2a, b2h, null];
    }
  } else if ((!pairp(forms))) {
    return [null, null, null, null, null, (fnName + ": malformed block list (dotted tail)")];
  } else {
    const f = head(forms);
    if ((!(pairp(f) && al_equal(xavAirId(head(f)), "block") && (xavListLen(f) >= 3n)))) {
      return [null, null, null, null, null, (fnName + ": expected (block <name> (<params>...) ...)")];
    } else {
      const bname = xavAirId(nth(1n, f));
      const pform = nth(2n, f);
      const body0 = tail(tail(tail(f)));
      if ((bname === null)) {
        return [null, null, null, null, null, (fnName + ": invalid block name")];
      } else if (b2i.has(bname)) {
        return [null, null, null, null, null, (fnName + ": duplicate block name " + bname)];
      } else {
        const [okP, bparams, errP] = ((pform === null) ? [true, null, null] : xavAirParseParamsLoop(pform, null));
        if ((okP === null)) {
          return [null, null, null, null, null, (fnName + "/" + bname + ": " + errP)];
        } else {
          const hasBattrs = (pairp(body0) && (pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs")));
          if ((al_truthy(hasBattrs) &&
            ((xavListLen(head(body0)) < 1n) || (!al_truthy(xavAirClausesProperP(tail(head(body0)))))))) {
            return [null, null, null, null, null, (fnName + "/" + bname + ": malformed block (attrs ...)")];
          } else {
            const isHnd = (al_truthy(hasBattrs) ? xavAirBattrsHasHandlerP(tail(head(body0))) : null);
            const allVal = xavAirAllValParamsP(bparams);
            const body = (al_truthy(hasBattrs) ? tail(body0) : body0);
            const [okB, insts, term, errB] = xavAirParseBlkBody(body, null, fnName, bname);
            if ((okB === null)) {
              return [null, null, null, null, null, errB];
            } else {
              return xavAirParseBlocksLoop(tail(forms), al_wrap((bid + 1n)), cons([bid, bname, bparams, insts, term], blks), mapPut(b2i, bname, bid), mapPut(b2a, bname, xavListLen(bparams)), mapPut(b2h, bname, cons(isHnd, allVal)), fnName);
            }
          }
        }
      }
    }
  }
}

/**
 * Check all block targets in a block (terminator or embedded `(blk ...)` ops) & build succs/preds.
 * When `allow-omit-p` is true (`h.catch.enter` handler targets), the target must carry `(attrs handler)`
 * and an empty argument list is accepted only when every target block parameter has type `val`.
 */
/** @param {readonly [string, readonly unknown[]][]} tgts @param {XaiStrIntMap} b2i @param {XaiStrIntMap} b2a @param {XaiBlkMetaMap} b2h @param {string} fnName @param {string} bname @param {boolean} allowOmitP @param {XaiIntList} succsAcc */
function xavAirCheckTgtList(tgts, b2i, b2a, b2h, fnName, bname, allowOmitP, succsAcc) {
  if ((tgts === null)) {
    return [true, reverse(succsAcc), null];
  } else {
    const t1 = head(tgts);
    const tn = head(t1);
    const targs = tail(t1);
    if ((!b2i.has(tn))) {
      return [null, null, (fnName + "/" + bname + ": branch/jump to non-existent block '" + tn + "'")];
    } else {
      const hm = al_map_get_or(b2h, tn, cons(null, null));
      if ((al_truthy(allowOmitP) && (!al_truthy(head(hm))))) {
        return [null, null, (fnName + "/" + bname + ": h.catch.enter target '" + tn + "' must carry (attrs handler)")];
      } else if (((!(al_truthy(allowOmitP) && (targs === null) && al_truthy(tail(hm)))) &&
        (!(xavListLen(targs) === b2a.get(tn))))) {
        return [null, null, (fnName + "/" + bname + ": block arg arity mismatch to '" + tn + "' (got " + al_str(xavListLen(targs)) + ", want " + al_str(b2a.get(tn)) + ")")];
      } else {
        return xavAirCheckTgtList(tail(tgts), b2i, b2a, b2h, fnName, bname, allowOmitP, cons(b2i.get(tn), succsAcc));
      }
    }
  }
}

/** Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions. */
/** @param {readonly unknown[]} insts @param {readonly [string, readonly unknown[]][]} acc @returns {readonly [string, readonly unknown[]][]} */
function xavAirCollectInstBlkRefs(insts, acc) {
  if ((insts === null)) {
    return acc;
  } else {
    return xavAirCollectInstBlkRefs(tail(insts), xavAppendFast(xavAirCollectBlkOpndsLoop(nth(2n, head(insts)), null), acc));
  }
}

/** Partition embedded `(blk ...)` operands in non-terminator instructions into `(catch-targets . other-targets)`. */
/** @param {readonly unknown[]} insts @param {readonly [string, readonly unknown[]][]} hacc @param {readonly [string, readonly unknown[]][]} oacc @returns {[readonly [string, readonly unknown[]][], readonly [string, readonly unknown[]][]]} */
function xavAirPartitionInstBlkRefs(insts, hacc, oacc) {
  if ((insts === null)) {
    return cons(hacc, oacc);
  } else {
    const ins = head(insts);
    const op = nth(1n, ins);
    const refs = xavAirCollectBlkOpndsLoop(nth(2n, ins), null);
    if (al_equal(op, "h.catch.enter")) {
      return xavAirPartitionInstBlkRefs(tail(insts), xavAppendFast(refs, hacc), oacc);
    } else {
      return xavAirPartitionInstBlkRefs(tail(insts), hacc, xavAppendFast(refs, oacc));
    }
  }
}

/** Validate every block's terminator and instruction block-references against `b2i`/`b2a`/`b2h` and build the CFG successor and predecessor maps. */
/** @param {readonly unknown[]} blks @param {XaiStrIntMap} b2i @param {XaiStrIntMap} b2a @param {XaiBlkMetaMap} b2h @param {string} fnName @param {XaiIntListMap} succsM @param {XaiIntListMap} predsM */
function xavAirBuildCfgLoop(blks, b2i, b2a, b2h, fnName, succsM, predsM) {
  if ((blks === null)) {
    return [true, succsM, predsM, null];
  } else {
    const blk = head(blks);
    const bid = nth(0n, blk);
    const bname = nth(1n, blk);
    const insts = nth(3n, blk);
    const term = nth(4n, blk);
    const [okT, ttgts, _tv, errT] = xavAirTermInfo(term);
    if ((okT === null)) {
      return [null, succsM, predsM, (fnName + "/" + bname + ": " + errT)];
    } else {
      const irefs = xavAirPartitionInstBlkRefs(insts, null, null);
      const htgts = head(irefs);
      const otgts = tail(irefs);
      const [okS, sids1, errS] = xavAirCheckTgtList(xavAppendFast(ttgts, otgts), b2i, b2a, b2h, fnName, bname, null, null);
      if ((okS === null)) {
        return [null, succsM, predsM, errS];
      } else {
        const [okH, sids2, errH] = xavAirCheckTgtList(htgts, b2i, b2a, b2h, fnName, bname, true, null);
        if ((okH === null)) {
          return [null, succsM, predsM, errH];
        } else {
          const sids = xavAppendFast(sids1, sids2);
          const pm2 = xavAirAddPreds(sids, bid, predsM);
          return xavAirBuildCfgLoop(tail(blks), b2i, b2a, b2h, fnName, mapPut(succsM, bid, sids), pm2);
        }
      }
    }
  }
}

/** Record `from-b` as a CFG predecessor for each successor block ID in `sids`. */
/** @param {XaiIntList} sids @param {bigint} fromB @param {XaiIntListMap} predsM @returns {XaiIntListMap} */
function xavAirAddPreds(sids, fromB, predsM) {
  if ((sids === null)) {
    return predsM;
  } else {
    const sb = head(sids);
    const cur = al_map_get_or(predsM, sb, null);
    return xavAirAddPreds(tail(sids), fromB, mapPut(predsM, sb, cons(fromB, cur)));
  }
}

/** Remove keys absent from the other dominator set, reusing unchanged trie nodes. */
/** @param {XaiIntList} ks @param {XaiIntSet} b @param {XaiIntSet} acc @returns {XaiIntSet} */
function xavAirInterKeys(ks, b, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const key = head(ks);
    return xavAirInterKeys(tail(ks), b, (b.has(key) ? acc : mapDel(acc, key)));
  }
}

/** Intersect the smaller dominator set with the larger one without rebuilding it. */
/** @param {XaiIntSet} a @param {XaiIntSet} b @returns {XaiIntSet} */
function xavAirMapInter(a, b) {
  if (al_eq(a, b)) {
    return a;
  } else if ((al_len(a) <= al_len(b))) {
    return xavAirInterKeys(mapKeys(a), b, a);
  } else {
    return xavAirInterKeys(mapKeys(b), a, b);
  }
}

/** Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks. */
/** @param {XaiIntList} rblks @param {XaiIntSet} allReach @param {XaiDomMap} domM @returns {XaiDomMap} */
function xavAirInitDomLoop(rblks, allReach, domM) {
  if ((rblks === null)) {
    return domM;
  } else {
    const b = head(rblks);
    return xavAirInitDomLoop(tail(rblks), allReach, mapPut(domM, b, ((b === 0n) ? mapPut(new Map(), 0n, true) : allReach)));
  }
}

/** Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis. */
/** @param {XaiIntList} preds @param {XaiIntSet} reach @param {XaiDomMap} domM */
function xavAirInterPreds(preds, reach, domM, acc) {
  if ((preds === null)) {
    return acc;
  } else {
    const p = head(preds);
    if ((!reach.has(p))) {
      return xavAirInterPreds(tail(preds), reach, domM, acc);
    } else {
      const dp = domM.get(p);
      return xavAirInterPreds(tail(preds), reach, domM, ((acc === null) ? dp : xavAirMapInter(acc, dp)));
    }
  }
}

/** Run one iterative dominator update pass over reachable blocks in RPO order and report whether any block's dominator set shrank. */
/** @param {XaiIntList} rblks @param {XaiIntSet} reach @param {XaiIntListMap} predsM @param {XaiDomMap} domM @param {boolean} changed */
function xavAirDomPass(rblks, reach, predsM, domM, changed) {
  if ((rblks === null)) {
    return [domM, changed];
  } else {
    const b = head(rblks);
    if ((b === 0n)) {
      return xavAirDomPass(tail(rblks), reach, predsM, domM, changed);
    } else {
      const inter = xavAirInterPreds(al_map_get_or(predsM, b, null), reach, domM, null);
      const nd = mapPut(((inter === null) ? new Map() : inter), b, true);
      const od = domM.get(b);
      if (al_truthy(xavSetEqP(od, nd))) {
        return xavAirDomPass(tail(rblks), reach, predsM, domM, changed);
      } else {
        return xavAirDomPass(tail(rblks), reach, predsM, mapPut(domM, b, nd), true);
      }
    }
  }
}

/**
 * Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
 * Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
 */
/** @param {readonly XaiRpoFrame[]} stk @param {XaiIntListMap} succsM @param {XaiIntSet} vis @param {XaiIntList} po */
function xavAirRpoLoop(stk, succsM, vis, po) {
  if ((stk === null)) {
    return [po, vis];
  } else {
    const top = head(stk);
    const b = head(top);
    const srem = tail(top);
    if ((srem === null)) {
      return xavAirRpoLoop(tail(stk), succsM, vis, cons(b, po));
    } else {
      const s = head(srem);
      const stk1 = cons(cons(b, tail(srem)), tail(stk));
      if (vis.has(s)) {
        return xavAirRpoLoop(stk1, succsM, vis, po);
      } else {
        return xavAirRpoLoop(cons(cons(s, al_map_get_or(succsM, s, null)), stk1), succsM, mapPut(vis, s, true), po);
      }
    }
  }
}

/** Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted. */
/** @param {XaiIntList} rpo @param {XaiIntSet} reach @param {XaiIntListMap} predsM @param {XaiDomMap} domM @param {bigint} iters @param {string} fnName */
function xavAirDomFixpt(rpo, reach, predsM, domM, iters, fnName) {
  if ((iters <= 0n)) {
    return [null, domM, (fnName + ": AIR dominator fixed-point did not converge")];
  } else {
    const [dm2, ch] = xavAirDomPass(rpo, reach, predsM, domM, null);
    if ((ch === null)) {
      return [true, dm2, null];
    } else {
      return xavAirDomFixpt(rpo, reach, predsM, dm2, al_wrap((iters - 1n)), fnName);
    }
  }
}

/**
 * Collect SSA defs across the function & reject duplicate defs.
 * Entry block params may mirror function params (exact same names).
 * Returns (values ok-p def-blk def-pos val-ty err)
 */
/** @param {XaiStrPairList} defs @param {bigint} bid @param {bigint} pos @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {XaiStrStrMap} valTy @param {string} fnName @param {XaiStrSet} allowDupM */
function xavAirRegDefsLoop(defs, bid, pos, defBlk, defPos, valTy, fnName, allowDupM) {
  if ((defs === null)) {
    return [true, defBlk, defPos, valTy, null];
  } else {
    const d = head(defs);
    const nm = head(d);
    const ty = tail(d);
    if ((defBlk.has(nm) && (!allowDupM.has(nm)))) {
      return [null, defBlk, defPos, valTy, (fnName + ": duplicate SSA definition of '" + nm + "'")];
    } else {
      return xavAirRegDefsLoop(tail(defs), bid, pos, mapPut(defBlk, nm, bid), mapPut(defPos, nm, pos), mapPut(valTy, nm, ty), fnName, allowDupM);
    }
  }
}

/** Register every instruction destination in a block into the SSA definition block/position/type maps, rejecting duplicate SSA definitions. */
/** @param {readonly unknown[]} insts @param {bigint} bid @param {bigint} idx @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {XaiStrStrMap} valTy @param {string} fnName */
function xavAirRegInstsDefs(insts, bid, idx, defBlk, defPos, valTy, fnName) {
  if ((insts === null)) {
    return [true, defBlk, defPos, valTy, null];
  } else {
    const dsts = nth(0n, head(insts));
    const [ok, db, dp, vt, err] = xavAirRegDefsLoop(dsts, bid, idx, defBlk, defPos, valTy, fnName, new Map());
    if ((ok === null)) {
      return [null, db, dp, vt, err];
    } else {
      return xavAirRegInstsDefs(tail(insts), bid, al_wrap((idx + 1n)), db, dp, vt, fnName);
    }
  }
}

/** Register all block-parameter and instruction SSA definitions across a function (allowing entry block params to match function params). */
/** @param {readonly unknown[]} blks @param {XaiStrSet} fnParamsM @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {XaiStrStrMap} valTy @param {string} fnName */
function xavAirCollectAllDefs(blks, fnParamsM, defBlk, defPos, valTy, fnName) {
  if ((blks === null)) {
    return [true, defBlk, defPos, valTy, null];
  } else {
    const blk = head(blks);
    const bid = nth(0n, blk);
    const bparams = nth(2n, blk);
    const insts = nth(3n, blk);
    const allowM = ((bid === 0n) ? fnParamsM : new Map());
    const [ok1, db1, dp1, vt1, e1] = xavAirRegDefsLoop(bparams, bid, -1n, defBlk, defPos, valTy, fnName, allowM);
    if ((ok1 === null)) {
      return [null, db1, dp1, vt1, e1];
    } else {
      const [ok2, db2, dp2, vt2, e2] = xavAirRegInstsDefs(insts, bid, 0n, db1, dp1, vt1, fnName);
      if ((ok2 === null)) {
        return [null, db2, dp2, vt2, e2];
      } else {
        return xavAirCollectAllDefs(tail(blks), fnParamsM, db2, dp2, vt2, fnName);
      }
    }
  }
}

/** Check strict dominance of every SSA variable use in reachable blocks */
/** @param {XaiStrList} vars @param {bigint} bid @param {bigint} pos @param {XaiIntSet} domB @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {string} fnName @param {string} bname */
function xavAirCheckUsesList(vars, bid, pos, domB, defBlk, defPos, fnName, bname) {
  if ((vars === null)) {
    return null;
  } else {
    const v = head(vars);
    if ((!defBlk.has(v))) {
      return (fnName + "/" + bname + ": use of undefined SSA value '" + v + "'");
    } else {
      const db = defBlk.get(v);
      const dp = defPos.get(v);
      if (((db === bid) && (dp < pos))) {
        return xavAirCheckUsesList(tail(vars), bid, pos, domB, defBlk, defPos, fnName, bname);
      } else if (((!(db === bid)) && domB.has(db))) {
        return xavAirCheckUsesList(tail(vars), bid, pos, domB, defBlk, defPos, fnName, bname);
      } else {
        return (fnName + "/" + bname + ": non-dominating SSA use of '" + v + "' (defined in blk#" + al_str(db) + ")");
      }
    }
  }
}

/** Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition. */
/** @param {readonly unknown[]} insts @param {bigint} bid @param {bigint} idx @param {XaiIntSet} domB @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {string} fnName @param {string} bname */
function xavAirCheckBlkDomInsts(insts, bid, idx, domB, defBlk, defPos, fnName, bname) {
  if ((insts === null)) {
    return null;
  } else {
    const ins = head(insts);
    const uvs = xavAirOpndsVarsLoop(nth(2n, ins), null);
    const e1 = xavAirCheckUsesList(uvs, bid, idx, domB, defBlk, defPos, fnName, bname);
    if ((!(e1 === null))) {
      return e1;
    } else {
      return xavAirCheckBlkDomInsts(tail(insts), bid, al_wrap((idx + 1n)), domB, defBlk, defPos, fnName, bname);
    }
  }
}

/** Verify strict SSA dominance for all instruction and terminator uses across every reachable block in an AIR function. */
/** @param {readonly unknown[]} blks @param {XaiIntSet} reach @param {XaiDomMap} domM @param {XaiStrIntMap} defBlk @param {XaiStrIntMap} defPos @param {string} fnName */
function xavAirCheckAllDom(blks, reach, domM, defBlk, defPos, fnName) {
  if ((blks === null)) {
    return null;
  } else {
    const blk = head(blks);
    const bid = nth(0n, blk);
    const bname = nth(1n, blk);
    const insts = nth(3n, blk);
    const term = nth(4n, blk);
    if ((!reach.has(bid))) {
      return xavAirCheckAllDom(tail(blks), reach, domM, defBlk, defPos, fnName);
    } else {
      const domB = domM.get(bid);
      const e1 = xavAirCheckBlkDomInsts(insts, bid, 0n, domB, defBlk, defPos, fnName, bname);
      if ((!(e1 === null))) {
        return e1;
      } else {
        const [_ok, _tgts, tvs, _et] = xavAirTermInfo(term);
        const e2 = xavAirCheckUsesList(tvs, bid, 1000000n, domB, defBlk, defPos, fnName, bname);
        if ((!(e2 === null))) {
          return e2;
        } else {
          return xavAirCheckAllDom(tail(blks), reach, domM, defBlk, defPos, fnName);
        }
      }
    }
  }
}

/** These operations safepoint independently of their operands, attributes and callees. */
// local
/** @param {string} op @returns {boolean} */
function xavAirOpAlwaysSpP(op) {
  return (
    al_equal(op, "call.clo") ||
    (
      al_equal(op, "h.mv.call") ||
      (
        al_equal(op, "tailcall.clo") ||
        (
          al_equal(op, "l.alloc") ||
          (
            al_equal(op, "l.alloc.fill") ||
            (
              al_equal(op, "h.cons") ||
              (
                al_equal(op, "h.clo.new") ||
                (
                  al_equal(op, "h.add") ||
                  (
                    al_equal(op, "h.sub") ||
                    (
                      al_equal(op, "h.mul") ||
                      (
                        al_equal(op, "h.div") ||
                        (
                          al_equal(op, "h.mod") ||
                          (
                            al_equal(op, "h.f64.box") ||
                            (
                              al_equal(op, "h.map.put") ||
                              (
                                al_equal(op, "h.map.put.reuse") ||
                                (
                                  al_equal(op, "h.rev.reuse") ||
                                  (
                                    al_equal(op, "h.str.cat") ||
                                    (
                                      al_equal(op, "h.struct.new") ||
                                      (
                                        al_equal(op, "h.vec.new") ||
                                        (
                                          al_equal(op, "h.vec.set") ||
                                          (
                                            al_equal(op, "h.vec.set.reuse") ||
                                            (al_equal(op, "h.arena.exit") || al_equal(op, "h.catch.exit"))
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p). */
/** @param {readonly unknown[]} ins @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirInstIsSafepointP(ins, fnEffMap) {
  const op = nth(1n, ins);
  const args = nth(2n, ins);
  const cls = nth(3n, ins);
  if ((al_equal(op, "call") || al_equal(op, "call.u"))) {
    const c0 = al_list_head_or(args, null);
    if ((pairp(c0) && al_equal(xavAirId(head(c0)), "sym") && pairp(tail(c0)))) {
      const cn = xavAirId(nth(1n, c0));
      if (((!(cn === null)) && fnEffMap.has(cn))) {
        return al_or(fnEffMap.get(cn), () => xavAirClausesHasAttrP(cls, "safepoint"));
      } else {
        return true;
      }
    } else {
      return true;
    }
  } else if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call") || al_equal(op, "call.ext"))) {
    return true;
  } else if (al_equal(op, "call.ext.raw")) {
    return null;
  } else if (al_equal(op, "call.rt")) {
    return al_bool((!(al_truthy(xavAirClausesHasAttrP(cls, "nogc")) &&
      (!(al_truthy(xavAirClausesHasAttrP(cls, "safepoint")))))));
  } else {
    return xavAirOpAlwaysSpP(op);
  }
}

/** Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `call.ext`, `call.ext.raw`, `h.mv.call`) subject to Rule P1 call-argument checks. */
/** @param {string} op @returns {boolean} */
function xavAirIsAnyCallP(op) {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.clo") ||
        (
          al_equal(op, "call.rt") ||
          (al_equal(op, "call.ext") || (al_equal(op, "call.ext.raw") || al_equal(op, "h.mv.call")))
        )
      )
    )
  );
}

/**
 * Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
 * State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
 */
/** @param {XaiStrList} vars @param {XaiStrSet} pois @param {string} fnName @param {string} bname */
function xavAirP1CheckPoisoned(vars, pois, fnName, bname) {
  if ((vars === null)) {
    return null;
  } else if (pois.has(head(vars))) {
    return (fnName + "/" + bname + ": Rule P1 violation: derived ptr '" + head(vars) + "' used after safepoint");
  } else {
    return xavAirP1CheckPoisoned(tail(vars), pois, fnName, bname);
  }
}

/** Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall. */
/** @param {XaiStrList} vars @param {XaiStrSet} defd @param {string} op @param {string} fnName @param {string} bname */
function xavAirP1CheckCallArgs(vars, defd, op, fnName, bname) {
  if ((vars === null)) {
    return null;
  } else if (defd.has(head(vars))) {
    return (fnName + "/" + bname + ": Rule P1 violation: live heap ptr '" + head(vars) + "' passed to safepointing " + op);
  } else {
    return xavAirP1CheckCallArgs(tail(vars), defd, op, fnName, bname);
  }
}

/** Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`. */
/** @param {XaiStrPairList} dsts @param {string} op @param {XaiStrSet} defd @param {XaiStrSet} untag @returns {[XaiStrSet, XaiStrSet]} */
function xavAirP1AddDsts(dsts, op, defd, untag) {
  if ((dsts === null)) {
    return cons(defd, untag);
  } else {
    const d = head(dsts);
    const nm = head(d);
    const ty = tail(d);
    const isPtr = (al_equal(ty, "ptr") && al_bool((!(al_equal(op, "l.alloca")))));
    const isAlloc = (al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill"));
    return xavAirP1AddDsts(tail(dsts), op, (al_truthy(isPtr) ? mapPut(defd, nm, true) : defd), ((al_truthy(isPtr) && al_truthy(isAlloc)) ? mapPut(untag, nm, true) : untag));
  }
}

/** Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC. */
/** @param {readonly unknown[]} insts @param {XaiStrSet} defd @param {XaiStrSet} pois @param {XaiStrSet} untag @param {XaiStrSet} fnEffMap @param {string} fnName @param {string} bname */
function xavAirP1StepInsts(insts, defd, pois, untag, fnEffMap, fnName, bname) {
  if ((insts === null)) {
    return [true, [defd, pois, untag], null];
  } else {
    const ins = head(insts);
    const dsts = nth(0n, ins);
    const op = nth(1n, ins);
    const args = nth(2n, ins);
    const spP = (((al_len(defd) > 0n) || (al_len(untag) > 0n)) ? xavAirInstIsSafepointP(ins, fnEffMap) : null);
    const checkCall = (
      al_truthy(spP)
        ? (al_truthy(xavAirIsAnyCallP(op)) ? al_bool((al_len(defd) > 0n)) : null)
        : null
    );
    const uvs = ((al_truthy(checkCall) || (al_len(pois) > 0n)) ? xavAirOpndsVarsLoop(args, null) : null);
    const e1 = xavAirP1CheckPoisoned(uvs, pois, fnName, bname);
    if ((!(e1 === null))) {
      return [null, null, e1];
    } else {
      const e2 = (al_truthy(checkCall) ? xavAirP1CheckCallArgs(uvs, defd, op, fnName, bname) : null);
      if ((!(e2 === null))) {
        return [null, null, e2];
      } else if ((al_truthy(spP) && (al_len(untag) > 0n))) {
        return [null, null, (fnName + "/" + bname + ": Alloc-Init-Tag violation: untagged l.alloc ptr '" + head(mapKeys(untag)) + "' live at safepoint " + op)];
      } else {
        const untag1 = (
          (al_equal(op, "l.tag") && pairp(args) && symbolp(head(args)))
            ? (() => {
              const vn = al_str(head(args));
              if (untag.has(vn)) {
                return mapDel(untag, vn);
              } else {
                return untag;
              }
            })()
            : untag
        );
        const pois1 = (al_truthy(spP) ? xavMapUnion(pois, defd) : pois);
        const pois2 = xavAirP1DelDsts(dsts, pois1);
        const defd1 = (al_truthy(spP) ? new Map() : defd);
        const du2 = xavAirP1AddDsts(dsts, op, defd1, untag1);
        return xavAirP1StepInsts(tail(insts), head(du2), pois2, tail(du2), fnEffMap, fnName, bname);
      }
    }
  }
}

/** Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list. */
/** @param {XaiStrPairList} dsts @param {XaiStrSet} pois @returns {XaiStrSet} */
function xavAirP1DelDsts(dsts, pois) {
  if ((dsts === null)) {
    return pois;
  } else {
    const nm = head(head(dsts));
    return xavAirP1DelDsts(tail(dsts), (pois.has(nm) ? mapDel(pois, nm) : pois));
  }
}

/** Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets. */
/** @param {XaiP1State} s1 @param {XaiP1State} s2 @returns {XaiP1State} */
function xavAirP1StMerge(s1, s2) {
  return [
    xavMapUnion(nth(0n, s1), nth(0n, s2)),
    xavMapUnion(nth(1n, s1), nth(1n, s2)),
    xavMapUnion(nth(2n, s1), nth(2n, s2))
  ];
}

/** Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence. */
/** @param {XaiP1State} s1 @param {XaiP1State} s2 @returns {boolean} */
function xavAirP1StEqP(s1, s2) {
  return (
    al_truthy(xavSetEqP(nth(0n, s1), nth(0n, s2)))
      ? (al_truthy(xavSetEqP(nth(1n, s1), nth(1n, s2))) ? xavSetEqP(nth(2n, s1), nth(2n, s2)) : null)
      : null
  );
}

/** Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry. */
/** @param {XaiStrPairList} bparams @param {XaiStrSet} defd @returns {XaiStrSet} */
function xavAirP1AddParamPtrs(bparams, defd) {
  if ((bparams === null)) {
    return defd;
  } else {
    const p = head(bparams);
    return xavAirP1AddParamPtrs(tail(bparams), (al_equal(tail(p), "ptr") ? mapPut(defd, head(p), true) : defd));
  }
}

/** Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors. */
/** @param {XaiIntList} sids @param {XaiP1State} outSt @param {boolean} isHandlerP @param {XaiP1StateMap} inM @param {XaiIntList} wl */
function xavAirP1PropSuccs(sids, outSt, isHandlerP, inM, wl) {
  if ((sids === null)) {
    return [inM, wl];
  } else {
    const sb = head(sids);
    const est = (
      al_truthy(isHandlerP)
        ? [new Map(), xavMapUnion(nth(1n, outSt), nth(0n, outSt)), nth(2n, outSt)]
        : outSt
    );
    if ((!inM.has(sb))) {
      return xavAirP1PropSuccs(tail(sids), outSt, isHandlerP, mapPut(inM, sb, est), cons(sb, wl));
    } else {
      const old = inM.get(sb);
      const mrg = xavAirP1StMerge(old, est);
      if (al_truthy(xavAirP1StEqP(old, mrg))) {
        return xavAirP1PropSuccs(tail(sids), outSt, isHandlerP, inM, wl);
      } else {
        return xavAirP1PropSuccs(tail(sids), outSt, isHandlerP, mapPut(inM, sb, mrg), cons(sb, wl));
      }
    }
  }
}

/** Determine whether an AIR terminator (`tailcall*`) can trigger GC using transitive callee effects and explicit `nogc`/`safepoint` attributes. */
/** @param {readonly unknown[]} term @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirTermIsSafepointP(term, fnEffMap) {
  const op = nth(1n, term);
  const args = nth(2n, term);
  const cls = nth(3n, term);
  if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
    const c0 = al_list_head_or(args, null);
    if ((pairp(c0) && al_equal(xavAirId(head(c0)), "sym") && pairp(tail(c0)))) {
      const cn = xavAirId(nth(1n, c0));
      if (((!(cn === null)) && fnEffMap.has(cn))) {
        return al_or(fnEffMap.get(cn), () => xavAirClausesHasAttrP(cls, "safepoint"));
      } else {
        return true;
      }
    } else {
      return true;
    }
  } else if (al_equal(op, "tailcall.clo")) {
    return true;
  } else if (al_equal(op, "tailcall.rt")) {
    return al_bool((!(al_truthy(xavAirClausesHasAttrP(cls, "nogc")) &&
      (!(al_truthy(xavAirClausesHasAttrP(cls, "safepoint")))))));
  } else {
    return null;
  }
}

/**
 * Worklist step budget for the Rule P1 dataflow of an `nblks`-block function. The union lattice is monotone, so the
 * budget only guards against runaway input; it grows with the function (a 1047-block recv-match-heavy `xa-cli-main`
 * converges in about 25k block visits) instead of a flat 20000 that falsely rejected valid large functions.
 */
/** @param {bigint} nblks @returns {bigint} */
function xavAirP1StepBound(nblks) {
  return al_wrap((20000n + al_wrap((64n * nblks))));
}

/** Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function. */
/** @param {XaiIntList} wl @param {XaiInstMap} blkM @param {XaiStrIntMap} b2i @param {XaiStrSet} fnEffMap @param {XaiP1StateMap} inM @param {string} fnName @param {bigint} steps */
function xavAirP1WlLoop(wl, blkM, b2i, fnEffMap, inM, fnName, steps) {
  if ((wl === null)) {
    return null;
  } else if ((steps <= 0n)) {
    return (fnName + ": AIR P1 fixed-point exceeded iteration bound");
  } else {
    const bid = head(wl);
    const rem = tail(wl);
    const blk = blkM.get(bid);
    const bname = nth(1n, blk);
    const bparams = nth(2n, blk);
    const insts = nth(3n, blk);
    const term = nth(4n, blk);
    const ist = inM.get(bid);
    const defd0 = xavAirP1AddParamPtrs(bparams, nth(0n, ist));
    const pois0 = xavAirP1DelDsts(bparams, nth(1n, ist));
    const [okS, outSt, errS] = xavAirP1StepInsts(insts, defd0, pois0, nth(2n, ist), fnEffMap, fnName, bname);
    if ((okS === null)) {
      return errS;
    } else {
      const [_ok, ttgts, tvs, _et] = xavAirTermInfo(term);
      const eTv = xavAirP1CheckPoisoned(tvs, nth(1n, outSt), fnName, bname);
      const tSp = xavAirTermIsSafepointP(term, fnEffMap);
      const eTc = ((!(eTv === null)) ? eTv : ((!al_truthy(tSp)) ? null : ((!(xavAirP1CheckCallArgs(tvs, nth(0n, outSt), nth(1n, term), fnName, bname) === null)) ? xavAirP1CheckCallArgs(tvs, nth(0n, outSt), nth(1n, term), fnName, bname) : ((al_len(nth(2n, outSt)) > 0n) ? (fnName + "/" + bname + ": Alloc-Init-Tag violation: untagged l.alloc ptr '" + head(mapKeys(nth(2n, outSt))) + "' live at safepointing " + nth(1n, term)) : null))));
      if ((!(eTc === null))) {
        return eTc;
      } else {
        const tsids = xavAirTgtsToIds(ttgts, b2i, null);
        const hsids = xavAirTgtsToIds(xavAirCollectInstBlkRefs(insts, null), b2i, null);
        const [im1, wl1] = xavAirP1PropSuccs(tsids, outSt, null, inM, rem);
        const [im2, wl2] = xavAirP1PropSuccs(hsids, outSt, true, im1, wl1);
        return xavAirP1WlLoop(wl2, blkM, b2i, fnEffMap, im2, fnName, al_wrap((steps - 1n)));
      }
    }
  }
}

/** Map a list of `(block-name . args)` edge targets to their numeric block IDs via `b2i`. */
/** @param {readonly [string, readonly unknown[]][]} tgts @param {XaiStrIntMap} b2i @param {XaiIntList} acc @returns {XaiIntList} */
function xavAirTgtsToIds(tgts, b2i, acc) {
  if ((tgts === null)) {
    return reverse(acc);
  } else {
    return xavAirTgtsToIds(tail(tgts), b2i, cons(b2i.get(head(head(tgts))), acc));
  }
}

/** Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification. */
/** @param {readonly unknown[]} blks @param {XaiInstMap} m @returns {XaiInstMap} */
function xavAirIndexBlksM(blks, m) {
  if ((blks === null)) {
    return m;
  } else {
    return xavAirIndexBlksM(tail(blks), mapPut(m, nth(0n, head(blks)), head(blks)));
  }
}

/** Verify a single parsed AIR (func ...) form */
/** @param {XaiStrSet} fnEffMap */
function xavAirVerifyFnForm(fform, fnEffMap) {
  if ((!(pairp(fform) && al_equal(xavAirId(head(fform)), "func") && (xavListLen(fform) >= 6n)))) {
    return [null, "malformed (func ...) form"];
  } else {
    const fnName = xavAirId(nth(1n, fform));
    const pform = nth(2n, fform);
    const arr = xavAirId(nth(3n, fform));
    const body0 = tail(tail(tail(tail(tail(fform)))));
    if ((fnName === null)) {
      return [null, "invalid AIR function name"];
    } else if ((!(al_equal(arr, "->")))) {
      return [null, (fnName + ": expected '->' in func signature")];
    } else {
      const [okFp, fparams, errFp] = ((pform === null) ? [true, null, null] : xavAirParseParamsLoop(pform, null));
      if ((okFp === null)) {
        return [null, (fnName + ": " + errFp)];
      } else {
        const bforms = (
          (pairp(body0) && pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs"))
            ? tail(body0)
            : body0
        );
        const [okBs, blks, b2i, b2a, b2h, errBs] = xavAirParseBlocksLoop(bforms, 0n, null, new Map(), new Map(), new Map(), fnName);
        if ((okBs === null)) {
          return [null, errBs];
        } else {
          const [okCfg, succsM, predsM, errCfg] = xavAirBuildCfgLoop(blks, b2i, b2a, b2h, fnName, new Map(), new Map());
          if ((okCfg === null)) {
            return [null, errCfg];
          } else {
            const fpM = xavAirP1AddParamPtrsAll(fparams, new Map());
            const initDb = xavAirInitFpMap(fparams, 0n, new Map());
            const initDp = xavAirInitFpMap(fparams, -1n, new Map());
            const initVt = xavAirInitFpTy(fparams, new Map());
            const [okD, defBlk, defPos, valTy, errD] = xavAirCollectAllDefs(blks, fpM, initDb, initDp, initVt, fnName);
            if ((okD === null)) {
              return [null, errD];
            } else {
              const [rpo, reach] = xavAirRpoLoop([cons(0n, al_map_get_or(succsM, 0n, null))], succsM, mapPut(new Map(), 0n, true), null);
              const dom0 = xavAirInitDomLoop(rpo, reach, new Map());
              const maxIt = al_wrap((al_wrap((4n * xavListLen(rpo))) + 64n));
              const [okDom, domM, domConvErr] = xavAirDomFixpt(rpo, reach, predsM, dom0, maxIt, fnName);
              if ((okDom === null)) {
                return [null, domConvErr];
              } else {
                const domErr = xavAirCheckAllDom(blks, reach, domM, defBlk, defPos, fnName);
                if ((!(domErr === null))) {
                  return [null, domErr];
                } else {
                  const blkM = xavAirIndexBlksM(blks, new Map());
                  const eDefd = xavAirP1AddParamPtrs(fparams, new Map());
                  const in0 = mapPut(new Map(), 0n, [eDefd, new Map(), new Map()]);
                  const p1Err = xavAirP1WlLoop([0n], blkM, b2i, fnEffMap, in0, fnName, xavAirP1StepBound(xavListLen(blks)));
                  if ((!(p1Err === null))) {
                    return [null, p1Err];
                  } else {
                    return [true, "OK"];
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters). */
/** @param {XaiStrPairList} ps @param {XaiStrSet} m @returns {XaiStrSet} */
function xavAirP1AddParamPtrsAll(ps, m) {
  return xavListFold(((acc, p) => {
    return mapPut(acc, head(p), true);
  }), m, ps);
}

/** Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `val` for all function parameters. */
/** @template K, A, V @param {readonly [K, A][]} ps @param {V} val @param {ReadonlyMap<K, V>} m @returns {ReadonlyMap<K, V>} */
function xavAirInitFpMap(ps, val, m) {
  return xavListFold(((acc, p) => {
    return mapPut(acc, head(p), val);
  }), m, ps);
}

/** Seed the SSA value-type map with the declared types of all function parameters. */
/** @param {XaiStrPairList} ps @param {XaiStrStrMap} m @returns {XaiStrStrMap} */
function xavAirInitFpTy(ps, m) {
  return xavListFold(((acc, p) => {
    return mapPut(acc, head(p), tail(p));
  }), m, ps);
}

/** Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms, rejecting dotted tails. */
/** @param {unknown} items @param {readonly unknown[]} fns @param {XaiStrSet} fnEffMap @returns {[boolean, readonly unknown[], XaiStrSet, (string | null)]} */
function xavAirScanModItems(items, fns, fnEffMap) {
  if ((items === null)) {
    return [true, reverse(fns), fnEffMap, null];
  } else if ((!pairp(items))) {
    return [null, null, fnEffMap, "malformed air-module item list (dotted tail)"];
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(xavAirId(head(it)), "func"))) {
      if ((xavListLen(it) < 6n)) {
        return [null, null, fnEffMap, "malformed (func ...) form"];
      } else {
        const fnName = xavAirId(nth(1n, it));
        const body0 = tail(tail(tail(tail(tail(it)))));
        const hasAttrs = (pairp(body0) && (pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs")));
        if ((fnName === null)) {
          return [null, null, fnEffMap, "invalid AIR function name"];
        } else if (fnEffMap.has(fnName)) {
          return [null, null, fnEffMap, ("duplicate AIR function name: " + fnName)];
        } else if ((al_truthy(hasAttrs) &&
          ((xavListLen(head(body0)) < 1n) || (!al_truthy(xavAirClausesProperP(tail(head(body0)))))))) {
          return [null, null, fnEffMap, "malformed function (attrs ...) form"];
        } else {
          const allocP = (al_truthy(hasAttrs) ? xavAirFnHasAllocEffP(tail(head(body0))) : null);
          return xavAirScanModItems(tail(items), cons(it, fns), mapPut(fnEffMap, fnName, allocP));
        }
      }
    } else {
      return xavAirScanModItems(tail(items), fns, fnEffMap);
    }
  }
}

/** Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions. */
/** @param {readonly unknown[]} fns @param {XaiStrSet} fnEffMap @param {bigint} cnt @returns {[boolean, string, bigint]} */
function xavAirVerifyFnsLoop(fns, fnEffMap, cnt) {
  if ((fns === null)) {
    return [true, "OK", cnt];
  } else {
    const [ok, err] = xavAirVerifyFnForm(head(fns), fnEffMap);
    if ((ok === null)) {
      return [null, err, cnt];
    } else {
      return xavAirVerifyFnsLoop(tail(fns), fnEffMap, al_wrap((cnt + 1n)));
    }
  }
}

/**
 * The effect pass only needs to parse operands and clauses for calls that may or may not safepoint.
 * The later structural pass still parses and validates every statement, including faulting shapes here.
 */
/** @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirEffRawInstSpP(form, fnEffMap) {
  if ((!pairp(form))) {
    return null;
  } else {
    const head_2 = xavAirId(head(form));
    const rhs = (al_equal(head_2, "=") ? nth(2n, form) : null);
    const op = (al_equal(head_2, "=") ? (pairp(rhs) ? xavAirId(head(rhs)) : null) : head_2);
    if ((op === null)) {
      return null;
    } else if (al_truthy(xavAirOpAlwaysSpP(op))) {
      return true;
    } else if ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))) {
      const [ok, ins, _e] = xavAirParseInst(form);
      return (al_truthy(ok) ? xavAirInstIsSafepointP(ins, fnEffMap) : null);
    } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const [ok, ins, _e] = xavAirParseInst(form);
      return (al_truthy(ok) ? xavAirTermIsSafepointP(ins, fnEffMap) : null);
    } else {
      return null;
    }
  }
}

/** Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`. */
/** @param {unknown} stmts @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirEffScanStmts(stmts, fnEffMap) {
  if ((!pairp(stmts))) {
    return null;
  } else if (al_truthy(xavAirEffRawInstSpP(head(stmts), fnEffMap))) {
    return true;
  } else {
    return xavAirEffScanStmts(tail(stmts), fnEffMap);
  }
}

/** Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint. */
/** @param {unknown} blks @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirEffScanBlks(blks, fnEffMap) {
  if ((!pairp(blks))) {
    return null;
  } else if ((pairp(head(blks)) &&
    al_equal(xavAirId(head(head(blks))), "block") &&
    (xavListLen(head(blks)) >= 4n) &&
    al_truthy(xavAirEffScanStmts(tail(tail(tail(head(blks)))), fnEffMap)))) {
    return true;
  } else {
    return xavAirEffScanBlks(tail(blks), fnEffMap);
  }
}

/** Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map. */
/** @param {XaiStrSet} fnEffMap @returns {boolean} */
function xavAirEffFnBodySpP(fnForm, fnEffMap) {
  if ((!(pairp(fnForm) && (xavListLen(fnForm) >= 6n)))) {
    return null;
  } else {
    const body0 = tail(tail(tail(tail(tail(fnForm)))));
    const blks = (
      (pairp(body0) && pairp(head(body0)) && al_equal(xavAirId(head(head(body0))), "attrs"))
        ? tail(body0)
        : body0
    );
    return xavAirEffScanBlks(blks, fnEffMap);
  }
}

/** Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op. */
/** @param {readonly unknown[]} fns @param {XaiStrSet} fnEffMap @param {boolean} changed */
function xavAirEffPass(fns, fnEffMap, changed) {
  if ((fns === null)) {
    return [fnEffMap, changed];
  } else {
    const fnForm = head(fns);
    const fname = xavAirId(nth(1n, fnForm));
    if (((fname === null) || al_truthy(al_map_get_or(fnEffMap, fname, null)))) {
      return xavAirEffPass(tail(fns), fnEffMap, changed);
    } else if (al_truthy(xavAirEffFnBodySpP(fnForm, fnEffMap))) {
      return xavAirEffPass(tail(fns), mapPut(fnEffMap, fname, true), true);
    } else {
      return xavAirEffPass(tail(fns), fnEffMap, changed);
    }
  }
}

/** Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity. */
/** @param {readonly unknown[]} fns @param {XaiStrSet} fnEffMap @param {bigint} iters */
function xavAirEffFixpt(fns, fnEffMap, iters) {
  if ((iters <= 0n)) {
    return [null, fnEffMap, "AIR transitive safepoint effect closure did not converge"];
  } else {
    const [m2, ch] = xavAirEffPass(fns, fnEffMap, null);
    if ((ch === null)) {
      return [true, m2, null];
    } else {
      return xavAirEffFixpt(fns, m2, al_wrap((iters - 1n)));
    }
  }
}

/** Verify a parsed (air-module ...) S-expression */
function xavAirVerifyMod(modForm) {
  return xavAirVerifyModOpts(modForm, null);
}

/**
 * Verify a parsed (air-module ...) S-expression; `allow-empty` accepts a well-formed module with zero functions (a
 * macro-only source whose dump has no MIR either, so nothing is left unverified) instead of rejecting it.
 */
/** @param {boolean} allowEmpty */
function xavAirVerifyModOpts(modForm, allowEmpty) {
  if (((!pairp(modForm)) ||
    (!(al_equal(xavAirId(head(modForm)), "air-module"))) ||
    (xavListLen(modForm) < 2n))) {
    return [null, "expected (air-module <name> ...)", 0n];
  } else {
    const [okS, fns, fnEff0, errS] = xavAirScanModItems(tail(tail(modForm)), null, new Map());
    if ((okS === null)) {
      return [null, errS, 0n];
    } else if (((fns === null) && al_truthy(allowEmpty))) {
      return [true, "OK", 0n];
    } else if ((fns === null)) {
      return [null, "air-module contains zero functions", 0n];
    } else {
      const [okE, fnEffMap, errE] = xavAirEffFixpt(fns, fnEff0, al_wrap((xavListLen(fns) + 4n)));
      if ((okE === null)) {
        return [null, errE, 0n];
      } else {
        return xavAirVerifyFnsLoop(fns, fnEffMap, 0n);
      }
    }
  }
}

/** Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176, FSGSBASE 177..178, paddb 179). */
/** @param {string} fnName @param {bigint} idx @param {XaiStrSet} localLbls @param {XaiStrSet} fnEntries */
function xavAmirCheckInstBounds(ins, fnName, idx, localLbls, fnEntries) {
  if ((!pairp(ins))) {
    return (fnName + "@" + al_str(idx) + ": MIR instruction is not a list");
  } else {
    const op = head(ins);
    const alen = xavListLen(ins);
    if (((!numberp(op)) || (op < 0n) || (op > 179n) || (op === 146n) || (op === 147n) || (op === 149n))) {
      return (fnName + "@" + al_str(idx) + ": MIR opcode out of range 0..179: " + al_str(op));
    } else if (((op === 177n) || (op === 178n))) {
      if (((alen === 2n) && al_truthy(xavRegOkP(nth(1n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid FSGSBASE reg operand in op " + al_str(op));
      }
    } else if ((((op >= 164n) && (op <= 170n)) || (op === 173n))) {
      if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid SIMD reg-reg operand in op " + al_str(op));
      }
    } else if ((op === 171n)) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavI32OkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid vpmovsxdq-ym operand in op 171");
      }
    } else if (((op === 172n) || (op === 174n) || (op === 175n) || (op === 176n))) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid VEX yyy operand in op " + al_str(op));
      }
    } else if (((op === 40n) || (op === 42n) || (op === 44n) || (op === 120n))) {
      if ((!(((alen === 4n) || (alen === 5n)) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))) &&
        ((alen === 4n) || al_truthy(xavI32OkP(nth(4n, ins))))))) {
        return (fnName + "@" + al_str(idx) + ": invalid SIB load operand in op " + al_str(op));
      } else if ((nth(3n, ins) === 4n)) {
        return (fnName + "@" + al_str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + al_str(op));
      } else {
        return null;
      }
    } else if (((op === 41n) || (op === 43n) || (op === 45n))) {
      if ((!(((alen === 4n) || (alen === 5n)) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))) &&
        ((alen === 4n) || al_truthy(xavI32OkP(nth(4n, ins))))))) {
        return (fnName + "@" + al_str(idx) + ": invalid SIB store operand in op " + al_str(op));
      } else if ((nth(2n, ins) === 4n)) {
        return (fnName + "@" + al_str(idx) + ": forbidden rsp (reg 4) as SIB index in op " + al_str(op));
      } else {
        return null;
      }
    } else if ((op === 140n)) {
      if (((alen === 3n) && al_truthy(xavValidCcP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid setcc operand in op 140");
      }
    } else if ((op === 141n)) {
      if (((alen === 2n) && al_truthy(xavRegOkP(nth(1n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid movzx-rb operand in op 141");
      }
    } else if ((op === 142n)) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavI32OkP(nth(2n, ins))) &&
        al_truthy(xavI32OkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-mi64 operand in op 142");
      }
    } else if ((op === 143n)) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavI32OkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid movzx-rm16 operand in op 143");
      }
    } else if ((op === 144n)) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavI32OkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-mr16 operand in op 144");
      }
    } else if ((op === 145n)) {
      if (((alen === 4n) &&
        numberp(nth(1n, ins)) &&
        ((nth(1n, ins) === 8n) || (nth(1n, ins) === 16n) || (nth(1n, ins) === 32n)) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid movsx-rr operand in op 145");
      }
    } else if ((op === 148n)) {
      if ((!((alen === 6n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))) &&
        numberp(nth(4n, ins)) &&
        (nth(4n, ins) >= 0n) &&
        (nth(4n, ins) <= 3n) &&
        al_truthy(xavI32OkP(nth(5n, ins)))))) {
        return (fnName + "@" + al_str(idx) + ": invalid lea-sib operand in op 148");
      } else if ((nth(3n, ins) === 4n)) {
        return (fnName + "@" + al_str(idx) + ": forbidden rsp (reg 4) as lea-sib index in op 148");
      } else {
        return null;
      }
    } else if ((op === 150n)) {
      if (((alen === 3n) && al_truthy(xavI32OkP(nth(1n, ins))) && al_truthy(xavI32OkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid mov-gsi64 operand in op 150");
      }
    } else if ((op === 151n)) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavI32OkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid movdqu-mx operand in op 151");
      }
    } else if (((op === 152n) ||
      (op === 153n) ||
      (op === 154n) ||
      (op === 156n) ||
      (op === 158n) ||
      (op === 159n) ||
      (op === 160n) ||
      (op === 179n))) {
      if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid SSE/SHA-NI reg-reg operand in op " + al_str(op));
      }
    } else if (((op === 155n) || (op === 157n))) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        numberp(nth(3n, ins)) &&
        (nth(3n, ins) >= 0n) &&
        (nth(3n, ins) <= 255n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid SSE/SSSE3 xxi imm8 operand in op " + al_str(op));
      }
    } else if (((op === 161n) || (op === 162n))) {
      if (((alen === 4n) &&
        al_truthy(xavRegOkP(nth(1n, ins))) &&
        al_truthy(xavRegOkP(nth(2n, ins))) &&
        al_truthy(xavRegOkP(nth(3n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid scalar FMA operands");
      }
    } else if ((op === 163n)) {
      if (((alen === 3n) && al_truthy(xavRegOkP(nth(1n, ins))) && al_truthy(xavRegOkP(nth(2n, ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid xor-rr32 operands");
      }
    } else if ((((op === 5n) || (op === 6n)) &&
      (alen === 3n) &&
      al_truthy(xavValidCcP(nth(1n, ins))) &&
      al_truthy(xavLblOperandOkP(nth(2n, ins))) &&
      (!(localLbls.has(xavLblKey(nth(2n, ins))))) &&
      fnEntries.has(xavLblKey(nth(2n, ins))))) {
      return null;
    } else {
      return xavCheckInstBounds(ins, fnName, idx, localLbls, fnEntries);
    }
  }
}

/** Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function. */
/** @param {readonly unknown[]} insts @param {bigint} idx @param {string} fnName @param {XaiStrSet} localLbls @param {XaiStrSet} fnEntries */
function xavAmirCheckBoundsLoop(insts, idx, fnName, localLbls, fnEntries) {
  if ((insts === null)) {
    return null;
  } else {
    const e = xavAmirCheckInstBounds(head(insts), fnName, idx, localLbls, fnEntries);
    if ((!(e === null))) {
      return e;
    } else {
      return xavAmirCheckBoundsLoop(tail(insts), al_wrap((idx + 1n)), fnName, localLbls, fnEntries);
    }
  }
}

/** RW masks extending xav-inst-rw-masks for R5 opcodes 140..150 */
function xavAmirRwMasks(ins) {
  const op = head(ins);
  switch (op) {
    case 140n:
    {
      return [0n, xavBit(nth(2n, ins)), 0n, 0n];
    }
    case 141n:
    {
      const b = xavBit(nth(1n, ins));
      return [b, b, 0n, 0n];
    }
    case 142n:
    {
      return [xavBit(nth(1n, ins)), 0n, 0n, 0n];
    }
    case 143n:
    {
      return [xavBit(nth(2n, ins)), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 144n:
    {
      return [(xavBit(nth(1n, ins)) | xavBit(nth(3n, ins))), 0n, 0n, 0n];
    }
    case 145n:
    {
      return [xavBit(nth(3n, ins)), xavBit(nth(2n, ins)), 0n, 0n];
    }
    case 148n:
    {
      return [(xavBit(nth(2n, ins)) | xavBit(nth(3n, ins))), xavBit(nth(1n, ins)), 0n, 0n];
    }
    case 150n:
    {
      return [0n, 0n, 0n, 0n];
    }
    default:
    {
      return xavInstRwMasks(ins);
    }
  }
}

/** Memory access classification extending xav-mem-access-info for R5 opcodes 142..144 */
function xavAmirMemInfo(ins) {
  const op = head(ins);
  switch (op) {
    case 142n:
    {
      return [3n, nth(1n, ins), nth(2n, ins), 8n];
    }
    case 143n:
    {
      return [1n, nth(2n, ins), nth(3n, ins), 2n];
    }
    case 144n:
    {
      return [4n, nth(1n, ins), nth(2n, ins), 2n];
    }
    default:
    {
      return xavMemAccessInfo(ins);
    }
  }
}

/**
 * AIR MIR abstract state (10-element list):
 *   0: rsp           (int <= 0, multiple of 8)
 *   1: nslots        (int >= 0 from prologue push-i)
 *   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
 *                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
 *                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
 *                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
 *                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
 *                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
 *   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
 *   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
 *   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
 *   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
 *   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
 *   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
 *   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
 *  10: fp-map        (HAMT map of GPR -> entry_rsp-relative i64 offset or 'raw for rbp/rsp-derived pointer copies)
 */
/** @param {bigint} rsp @param {bigint} nslots @param {bigint} flags @param {bigint} amask @param {bigint} r12b @param {bigint} vk @param {XaiRslotsMap} rslots @param {XaiIntIntMap} soffs @param {bigint} aux @param {bigint} nfx @param {XaiFpMap} fpm @returns {readonly unknown[]} */
function xavAmirMkSt(rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx, fpm) {
  return [rsp, nslots, flags, amask, r12b, vk, rslots, soffs, aux, nfx, fpm];
}

/** Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved/fp maps. */
/** @returns {readonly unknown[]} */
function xavAmirEntrySt() {
  return xavAmirMkSt(0n, 0n, 0n, 4096n, 0n, 1515543125n, new Map(), new Map(), 0n, 0n, new Map());
}

/** Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`. */
/** @param {bigint} aux @param {bigint} r @returns {boolean} */
function xavAmirHdrHasP(aux, r) {
  return al_bool((!((aux & xavBit(r)) === 0n)));
}

/** Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`. */
/** @param {bigint} aux @param {bigint} r @returns {boolean} */
function xavAmirFxHasP(aux, r) {
  return al_bool((!(((aux >> 16n) & xavBit(r)) === 0n)));
}

/** Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`. */
/** @param {bigint} aux @param {bigint} r @returns {boolean} */
function xavAmirUntagHasP(aux, r) {
  return al_bool((!(((aux >> 32n) & xavBit(r)) === 0n)));
}

/** Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word. */
/** @param {bigint} hdr @param {bigint} fx_2 @param {bigint} untag @returns {bigint} */
function xavAmirPackAux(hdr, fx_2, untag) {
  return ((hdr & 65535n) | (al_wrap(((fx_2 & 65535n) << 16n)) | al_wrap(((untag & 65535n) << 32n))));
}

/**
 * Check whether register `r` is a valid tagged heap-object pointer base for header untagging: tagged (1) or any (3)
 * kind (raw-classified non-heap words, see xav-amir-raw-load-p, never qualify) and not a stack, nursery or limit
 * register, a fresh allocation, a proven fixnum, a loaded header word or an already-untagged header pointer (R2-03).
 */
/** @param {bigint} r @param {bigint} vk @param {bigint} amask @param {bigint} aux @returns {boolean} */
function xavAmirTagPtrBaseP(r, vk, amask, aux) {
  const k = xavVkGet(vk, r);
  return (
    al_bool((!(r === 4n))) &&
    (
      al_bool((!(r === 5n))) &&
      (
        al_bool((!(r === 12n))) &&
        (
          al_bool((!(r === 13n))) &&
          (
            al_bool(((amask & xavBit(r)) === 0n)) &&
            (
              (al_bool((k === 1n)) || al_bool((k === 3n))) &&
              (
                al_bool((!(al_truthy(xavAmirHdrHasP(aux, r))))) &&
                (
                  al_bool((!(al_truthy(xavAmirUntagHasP(aux, r))))) &&
                  al_bool((!(al_truthy(xavAmirFxHasP(aux, r)))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering. */
/** @param {readonly unknown[]} ins @param {bigint} prevAux @param {bigint} aux @param {bigint} vk @param {bigint} amask @param {bigint} wmask @returns {bigint} */
function xavAmirStepAux(ins, prevIns, prevAux, aux, vk, amask, wmask) {
  const op = head(ins);
  const notw = ((wmask ^ 65535n) & 65535n);
  const h0 = (aux & notw);
  const fx0 = ((aux >> 16n) & notw);
  const u0 = ((aux >> 32n) & notw);
  const h1 = (((op === 2n) &&
    ((nth(3n, ins) === -5n) || (nth(3n, ins) === -2n) || (nth(3n, ins) === -1n)) &&
    al_truthy(xavAmirTagPtrBaseP(nth(2n, ins), vk, amask, aux))) ? (h0 | xavBit(nth(1n, ins))) : (((op === 2n) && (nth(3n, ins) === 0n) && al_truthy(xavAmirUntagHasP(aux, nth(2n, ins)))) ? (h0 | xavBit(nth(1n, ins))) : (((op === 1n) && al_truthy(xavAmirHdrHasP(aux, nth(2n, ins)))) ? (h0 | xavBit(nth(1n, ins))) : h0)));
  const u1 = (((op === 11n) &&
    ((nth(2n, ins) === -5n) || (nth(2n, ins) === -2n) || (nth(2n, ins) === -1n)) &&
    al_truthy(xavAmirTagPtrBaseP(nth(1n, ins), vk, amask, aux))) ? (u0 | xavBit(nth(1n, ins))) : (((op === 12n) &&
    ((nth(2n, ins) === 5n) || (nth(2n, ins) === 2n) || (nth(2n, ins) === 1n)) &&
    al_truthy(xavAmirTagPtrBaseP(nth(1n, ins), vk, amask, aux))) ? (u0 | xavBit(nth(1n, ins))) : (((op === 14n) &&
    ((nth(3n, ins) === -5n) || (nth(3n, ins) === -2n) || (nth(3n, ins) === -1n)) &&
    al_truthy(xavAmirTagPtrBaseP(nth(2n, ins), vk, amask, aux))) ? (u0 | xavBit(nth(1n, ins))) : (((op === 1n) && al_truthy(xavAmirUntagHasP(aux, nth(2n, ins)))) ? (u0 | xavBit(nth(1n, ins))) : u0))));
  const fx1 = (((op === 34n) && (nth(2n, ins) === 3n)) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 4n) && al_equal(al_mod(nth(2n, ins), 8n), 0n)) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 31n) && ((nth(2n, ins) & 7n) === 0n)) ? (fx0 | xavBit(nth(1n, ins))) : ((((op === 24n) || (op === 27n) || (op === 163n)) && (nth(1n, ins) === nth(2n, ins))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 77n) && al_equal(nth(3n, ins), 8n)) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 1n) && al_truthy(xavAmirFxHasP(aux, nth(2n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 37n) &&
    (al_truthy(xavAmirFxHasP(aux, nth(1n, ins))) || al_truthy(xavAmirFxHasP(aux, nth(2n, ins))))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 26n) &&
    (al_truthy(xavAmirFxHasP(aux, nth(1n, ins))) || al_truthy(xavAmirFxHasP(aux, nth(2n, ins))))) ? (fx0 | xavBit(nth(1n, ins))) : ((((op === 23n) || (op === 24n) || (op === 25n) || (op === 27n)) &&
    al_truthy(xavAmirFxHasP(aux, nth(1n, ins))) &&
    al_truthy(xavAmirFxHasP(aux, nth(2n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : ((((op === 11n) || (op === 12n)) &&
    ((nth(2n, ins) & 7n) === 0n) &&
    al_truthy(xavAmirFxHasP(aux, nth(1n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 14n) && ((nth(3n, ins) & 7n) === 0n) && al_truthy(xavAmirFxHasP(aux, nth(2n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 12n) &&
    (nth(2n, ins) === 8n) &&
    (!(prevIns === null)) &&
    (head(prevIns) === 35n) &&
    (nth(1n, prevIns) === nth(1n, ins)) &&
    (nth(2n, prevIns) === 8n) &&
    al_truthy(xavAmirHdrHasP(prevAux, nth(1n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : (((op === 14n) &&
    (nth(3n, ins) === -8n) &&
    (!(prevIns === null)) &&
    (head(prevIns) === 35n) &&
    (nth(1n, prevIns) === nth(2n, ins)) &&
    (nth(2n, prevIns) === 8n) &&
    al_truthy(xavAmirHdrHasP(prevAux, nth(2n, ins)))) ? (fx0 | xavBit(nth(1n, ins))) : fx0)))))))))))));
  return xavAmirPackAux(h1, fx1, u1);
}

/**
 * Proven-fixnum provenance through the frame: an 8-byte `mov-rm` reload of an aligned slot tagged 'fx (last written
 * with a proven fixnum, see the AIR mov-mr rule) sets the destination's `fx` bit in packed provenance mask `aux`.
 */
/** @param {bigint} aux @param {readonly unknown[]} ins @param {bigint} rsp @param {boolean} framed @param {XaiRslotsMap} rslots @param {XaiFpMap} fpm @returns {bigint} */
function xavAmirFxSlotLoad(aux, ins, rsp, framed, rslots, fpm) {
  if (((!al_truthy(framed)) || (!(head(ins) === 2n)) || (al_len(rslots) === 0n))) {
    return aux;
  } else {
    const be = xavFpBaseEa(nth(2n, ins), rsp, framed, fpm);
    if ((!numberp(be))) {
      return aux;
    } else {
      const roff = al_wrap((al_wrap((be + nth(3n, ins))) + 8n));
      if ((((roff & 7n) === 0n) && al_eq(rslots.get(roff), sym("fx")))) {
        return (aux | al_wrap((xavBit(nth(1n, ins)) << 16n)));
      } else {
        return aux;
      }
    }
  }
}

/** Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags. */
/** @param {bigint} r @returns {bigint} */
function xavAmirCsSavedBit(r) {
  switch (r) {
    case 3n:
    {
      return 8n;
    }
    case 14n:
    {
      return 16n;
    }
    case 15n:
    {
      return 32n;
    }
    default:
    {
      return 0n;
    }
  }
}

/** Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags. */
/** @param {bigint} r @returns {bigint} */
function xavAmirCsDirtyBit(r) {
  switch (r) {
    case 3n:
    {
      return 64n;
    }
    case 14n:
    {
      return 128n;
    }
    case 15n:
    {
      return 256n;
    }
    default:
    {
      return 0n;
    }
  }
}

/** AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!) */
/** @param {boolean} framed @param {boolean} hasPushi @param {bigint} nslots @param {bigint} off @returns {boolean} */
function xavAmirIsGcSlotP(framed, hasPushi, nslots, off) {
  return (
    al_truthy(framed)
      ? (
        al_truthy(hasPushi)
          ? (
            al_bool((nslots > 0n)) &&
            (al_bool((off <= -16n)) && al_bool((off >= al_wrap((-8n * al_wrap((nslots + 1n)))))))
          )
          : null
      )
      : null
  );
}

/** Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data. */
/** @param {bigint} lo @param {bigint} hi @param {bigint} gcLo @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavAmirTaintGcRange(lo, hi, gcLo, rslots) {
  const alo = ((lo > gcLo) ? lo : gcLo);
  const ahi = ((hi < -8n) ? hi : -8n);
  if ((alo >= ahi)) {
    return rslots;
  } else {
    return xavTaintGcLoop(xavAlignDown8(alo), xavAlignDown8(al_wrap((ahi - 1n))), rslots);
  }
}

/**
 * Clip an AIR stack store span [lo, hi) below the frame header (-8) and apply coverage-aware raw tainting at any depth
 * (no floor: a raw spill far below the GC window must not leave a stale clean tag that a later 8-byte reload trusts).
 */
/** @param {bigint} lo @param {bigint} hi @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavAmirTaintStoreRange(lo, hi, rslots) {
  const ahi = ((hi < -8n) ? hi : -8n);
  if ((lo >= ahi)) {
    return rslots;
  } else {
    return xavTaintStoreLoop(xavAlignDown8(lo), xavAlignDown8(al_wrap((ahi - 1n))), lo, hi, rslots);
  }
}

/** Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range. */
/** @param {XaiIntList} ks @param {XaiRslotsMap} rslots @param {boolean} framed @param {boolean} hasPushi @param {bigint} nslots @returns {boolean} */
function xavAmirRslotsHasGcLoop(ks, rslots, framed, hasPushi, nslots) {
  if ((ks === null)) {
    return null;
  } else if (((!(al_eq(rslots.get(head(ks)), sym("nfx")))) &&
    (!(al_eq(rslots.get(head(ks)), sym("fx")))) &&
    al_truthy(xavAmirIsGcSlotP(framed, hasPushi, nslots, head(ks))))) {
    return true;
  } else {
    return xavAmirRslotsHasGcLoop(tail(ks), rslots, framed, hasPushi, nslots);
  }
}

/** Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint. */
/** @param {XaiRslotsMap} rslots @param {boolean} framed @param {boolean} hasPushi @param {bigint} nslots @returns {boolean} */
function xavAmirRslotsHasGcP(rslots, framed, hasPushi, nslots) {
  if (((!al_truthy(framed)) || (!al_truthy(hasPushi)) || (nslots <= 0n) || (al_len(rslots) === 0n))) {
    return null;
  } else {
    return xavAmirRslotsHasGcLoop(mapKeys(rslots), rslots, framed, hasPushi, nslots);
  }
}

/** Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register. */
/** @param {XaiIntList} ks @param {XaiIntIntMap} soffs @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xavAmirSoffsOverlapP(ks, soffs, lo, hi) {
  return xavListAnyP(((k) => {
    const off = soffs.get(k);
    return (al_bool((lo < al_wrap((off + 8n)))) && al_bool((hi > off)));
  }), ks);
}

/** True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8). */
/** @param {XaiIntList} ks @param {XaiIntIntMap} soffs @param {bigint} nrspRbp @returns {boolean} */
function xavAmirSoffsPoppedP(ks, soffs, nrspRbp) {
  return xavListAnyP(((k) => {
    return al_bool((soffs.get(k) < nrspRbp));
  }), ks);
}

/** Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps. */
/** @param {XaiIntList} ks @param {XaiIntIntMap} a @param {XaiIntIntMap} b @returns {boolean} */
function xavAmirSoffsEqLoop(ks, a, b) {
  return xavListAllP(((k) => {
    return (al_bool(b.has(k)) && al_bool((a.get(k) === b.get(k))));
  }), ks);
}

/** Return true when two callee-saved register offset maps have identical entries. */
/** @param {XaiIntIntMap} a @param {XaiIntIntMap} b @returns {boolean} */
function xavAmirSoffsEqP(a, b) {
  return ((al_len(a) === al_len(b)) ? xavAmirSoffsEqLoop(mapKeys(a), a, b) : null);
}

/** Check structural equality of two 11-field AIR MIR abstract states to detect worklist fixed-point convergence. */
/** @param {readonly unknown[]} s1 @param {readonly unknown[]} s2 @returns {boolean} */
function xavAmirStEqP(s1, s2) {
  return (
    (nth(0n, s1) === nth(0n, s2))
      ? (
        (nth(1n, s1) === nth(1n, s2))
          ? (
            (nth(2n, s1) === nth(2n, s2))
              ? (
                (nth(3n, s1) === nth(3n, s2))
                  ? (
                    (nth(4n, s1) === nth(4n, s2))
                      ? (
                        (nth(5n, s1) === nth(5n, s2))
                          ? (
                            (nth(8n, s1) === nth(8n, s2))
                              ? (
                                (nth(9n, s1) === nth(9n, s2))
                                  ? (
                                    al_equal(nth(6n, s1), nth(6n, s2))
                                      ? (
                                        al_truthy(xavAmirSoffsEqP(nth(7n, s1), nth(7n, s2)))
                                          ? al_equal(nth(10n, s1), nth(10n, s2))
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
}

/** Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match! */
/** @param {readonly unknown[]} old @param {readonly unknown[]} new_ @param {string} fnName @param {bigint} blk @returns {[boolean, unknown]} */
function xavAmirStMerge(old, new_, fnName, blk) {
  const rsp1 = nth(0n, old);
  const rsp2 = nth(0n, new_);
  const ns1 = nth(1n, old);
  const ns2 = nth(1n, new_);
  const fl1 = nth(2n, old);
  const fl2 = nth(2n, new_);
  if ((!(rsp1 === rsp2))) {
    return [null, (fnName + " blk#" + al_str(blk) + ": MIR stack depth mismatch at merge (" + al_str(rsp1) + " vs " + al_str(rsp2) + ")")];
  } else if ((!((fl1 & 1087n) === (fl2 & 1087n)))) {
    return [null, (fnName + " blk#" + al_str(blk) + ": MIR frame state mismatch at merge (" + al_str((fl1 & 1087n)) + " vs " + al_str((fl2 & 1087n)) + ")")];
  } else if ((al_truthy(xavFlagP(fl1, 2n)) && (!(ns1 === ns2)) && (!(al_truthy(xavFlagP(fl1, 1024n)))))) {
    return [null, (fnName + " blk#" + al_str(blk) + ": MIR nslots mismatch at merge (" + al_str(ns1) + " vs " + al_str(ns2) + ")")];
  } else if ((!(al_truthy(xavAmirSoffsEqP(nth(7n, old), nth(7n, new_)))))) {
    return [null, (fnName + " blk#" + al_str(blk) + ": MIR saved-root slot offsets mismatch at merge")];
  } else {
    const structFl = (fl1 & 1087n);
    const dirtyFl = ((fl1 | fl2) & 448n);
    const proFl = ((fl1 & fl2) & 31232n);
    const mfl = ((structFl | (dirtyFl | proFl)) | al_wrap((((xavHi(fl1) > xavHi(fl2)) ? xavHi(fl1) : xavHi(fl2)) << 16n)));
    return [true, xavAmirMkSt(rsp1, ((ns2 < ns1) ? ns2 : ns1), mfl, (nth(3n, old) & nth(3n, new_)), (nth(4n, old) & nth(4n, new_)), xavVkJoin(nth(5n, old), nth(5n, new_)), xavRslotsMerge(nth(6n, old), nth(6n, new_)), nth(7n, old), (nth(8n, old) & nth(8n, new_)), (nth(9n, old) | nth(9n, new_)), xavFpmMerge(nth(10n, old), nth(10n, new_)))];
  }
}

/**
 * Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
 * active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
 * a GC-capable call; with KEEP-RAW, slots known raw stay raw.
 */
function xavAmirUninitBelowWindow(lo, hi, nslots, rslots, keepRaw) {
  const top = ((nslots > 0n) ? al_wrap((-8n * al_wrap((nslots + 1n)))) : -8n);
  const h = ((hi < top) ? hi : top);
  const l = ((lo > -408n) ? lo : -408n);
  if ((l >= h)) {
    return rslots;
  } else {
    return xavUninitRangeLoop(xavAlignDown8(al_wrap((h - 1n))), (al_wrap((l + 7n)) & -8n), rslots, keepRaw);
  }
}

/**
 * True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
 * marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
 */
function xavAmirUninitGcReadP(rslots, lo, w, n) {
  const s = xavAlignDown8(lo);
  if ((s >= al_wrap((lo + w)))) {
    return null;
  } else if (((s <= -16n) &&
    (s >= al_wrap((-8n * al_wrap((n + 1n))))) &&
    al_eq(rslots.get(s), sym("uninit")))) {
    return true;
  } else {
    return xavAmirUninitGcReadP(rslots, al_wrap((s + 8n)), al_wrap((w - al_wrap((al_wrap((s + 8n)) - lo)))), n);
  }
}

/**
 * AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
 * LO (scanned on every path) holds a value the GC must not see.
 */
function xavAmirRslotsBadLoop(ks, rslots, framed, hasPushi, lo, hi) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy((() => {
    const v = rslots.get(head(ks));
    if ((al_eq(v, sym("nfx")) || al_eq(v, sym("fx")))) {
      return null;
    } else if (al_eq(v, sym("uninit"))) {
      return xavAmirIsGcSlotP(framed, hasPushi, lo, head(ks));
    } else {
      return xavAmirIsGcSlotP(framed, hasPushi, hi, head(ks));
    }
  })())) {
    return true;
  } else {
    return xavAmirRslotsBadLoop(tail(ks), rslots, framed, hasPushi, lo, hi);
  }
}

/** True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO. */
function xavAmirRslotsBadP(rslots, framed, hasPushi, lo, hi) {
  const h = ((hi > lo) ? hi : lo);
  if (((!al_truthy(framed)) || (!al_truthy(hasPushi)) || (h <= 0n) || (al_len(rslots) === 0n))) {
    return null;
  } else {
    return xavAmirRslotsBadLoop(mapKeys(rslots), rslots, framed, hasPushi, lo, h);
  }
}

/**
 * AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
 * below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
 * new count must hold GC-safe values).
 */
function xavAmirCountStore(ins, st, fnName, idx) {
  const c = nth(3n, ins);
  const rsp = nth(0n, st);
  const flags = nth(2n, st);
  const soffs = nth(7n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  if ((!(al_truthy(framed) &&
    al_truthy(hasPushi) &&
    al_truthy(xavFlagP(flags, 1024n)) &&
    (!(al_truthy(xavFlagP(flags, 512n))))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": GC slot count store outside a running-count frame body")];
  } else if ((c < al_len(soffs))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": GC slot count " + al_str(c) + " below the saved callee roots")];
  } else if ((c > 50n)) {
    return [null, st, (fnName + "@" + al_str(idx) + ": GC slot count " + al_str(c) + " above the running-count limit 50")];
  } else if ((rsp > al_wrap((-8n * al_wrap((c + 2n)))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": GC slot count " + al_str(c) + " exceeds allocated stack rsp=" + al_str(rsp))];
  } else if (al_truthy(xavAmirRslotsHasGcP(nth(6n, st), framed, hasPushi, c))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": GC slot count " + al_str(c) + " covers a raw/uninit slot")];
  } else {
    return [true, xavAmirMkSt(rsp, c, xavHiSet(flags, c), nth(3n, st), nth(4n, st), nth(5n, st), nth(6n, st), soffs, nth(8n, st), nth(9n, st), nth(10n, st)), null];
  }
}

/**
 * Thread-context words that hold Alien values: aligned 8-byte slots in the GC-scanned mv-roots (232..263), root-stash
 * (65480) and JEV/parse cache (69744..69799) regions plus the extra-args buffer (512..8703). Every unaligned offset
 * and every other gs: word (TC base, nursery/old-space bounds, stack limit, catch chain, MV count/marker, JIT root
 * table pointers, sandbox state, counters) is a raw machine word (R2-03).
 */
/** @param {bigint} off @returns {boolean} */
function xavTcValueOffP(off) {
  return (
    al_bool(((off & 7n) === 0n)) &&
    (
      (al_bool((off >= 232n)) && al_bool((off < 264n))) ||
      (
        (al_bool((off >= 512n)) && al_bool((off < 8704n))) ||
        (
          (al_bool((off >= 65480n)) && al_bool((off < 65488n))) ||
          (al_bool((off >= 69744n)) && al_bool((off < 69800n)))
        )
      )
    )
  );
}

/**
 * True when an AIR MIR load leaves a word that is never an Alien value in its destination, which must then be raw (2)
 * rather than "any" (3), so it can neither enter a GC root nor serve as a header-untag base (R2-03): a frame header or
 * caller-frame word (the [rbp-8] slot count, saved rbp, return address, anything above, an unaligned frame word, or any
 * unframed rbp/rsp/fp-copy stack load), a frame slot still marked 'uninit since `sub rsp` reserved it (`rc-frame` nil:
 * outside running-count frames, where 'uninit only ever means never written; a running-count frame also marks slots
 * left unscanned across a GC call 'uninit, and the compiler legitimately keeps fixnums there), a loaded heap-object
 * header word (`aux1`: provenance after the load), or a thread-context word outside xav-tc-value-off-p, the TC base
 * gs:[0] and unaligned offsets included. Covers mov-rm (2), mov-rgs (70), SIB loads (44) and lock xadd / xchg / cmpxchg
 * (72..74) on the frame. A load through any other raw base stays "any": the backend addresses heap fields through raw
 * `lea r, [obj + off - tag]` pointers.
 */
/** @param {readonly unknown[]} ins @param {bigint} rsp @param {boolean} framed @param {boolean} rcFrame @param {XaiRslotsMap} rslots @param {bigint} aux1 @param {XaiFpMap} fpm @returns {boolean} */
function xavAmirRawLoadP(ins, rsp, framed, rcFrame, rslots, aux1, fpm) {
  const op = head(ins);
  if ((op === 70n)) {
    return al_bool((!(al_truthy(xavTcValueOffP(nth(2n, ins))))));
  } else if ((op === 2n)) {
    const base = nth(2n, ins);
    const off = nth(3n, ins);
    const be = xavFpBaseEa(base, rsp, framed, fpm);
    if (al_eq(be, sym("raw"))) {
      return true;
    } else if ((al_truthy(framed) && numberp(be))) {
      const roff = al_wrap((al_wrap((be + off)) + 8n));
      return (
        al_bool((!((roff & 7n) === 0n))) ||
        (
          al_bool((roff > -16n)) ||
          (al_bool((!al_truthy(rcFrame))) && al_eq(rslots.get(roff), sym("uninit")))
        )
      );
    } else if (numberp(be)) {
      return true;
    } else {
      return xavAmirHdrHasP(aux1, nth(1n, ins));
    }
  } else if ((op === 44n)) {
    return al_bool((!(xavFpBaseEa(nth(2n, ins), rsp, framed, fpm) === null)));
  } else if (((op === 72n) || (op === 73n) || (op === 74n))) {
    return al_bool((!(xavFpBaseEa(nth(1n, ins), rsp, framed, fpm) === null)));
  } else {
    return null;
  }
}

/**
 * Runtime helpers proven to always return a tagged 61-bit fixnum (low 3 bits == 0, never nil, pointer, or BigInt),
 * so AIR MIR sets `aux.fx` on `rax` after calling them (allowing `imul` by an odd immediate to stay tagged).
 */
/** @returns {boolean} */
function xavRtFxRetP(tgt) {
  return (
    stringp(tgt) &&
    (
      al_equal(tgt, "rt_b_len") ||
      (
        al_equal(tgt, "rt_b_length") ||
        (
          al_equal(tgt, "rt_b_string_length") ||
          (
            al_equal(tgt, "rt_b_vec_len") ||
            (
              al_equal(tgt, "rt_b_map_len") ||
              (
                al_equal(tgt, "rt_b_pvec_len") ||
                (
                  al_equal(tgt, "rt_b_slice_len") ||
                  (
                    al_equal(tgt, "rt_b_f64_vec_len") ||
                    (
                      al_equal(tgt, "rt_b_i64_vec_len") ||
                      (
                        al_equal(tgt, "rt_b_f32_vec_len") ||
                        (
                          al_equal(tgt, "rt_b_i32_vec_len") ||
                          (
                            al_equal(tgt, "rt_b_u8_vec_len") ||
                            (
                              al_equal(tgt, "rt_b_char_code_at") ||
                              (
                                al_equal(tgt, "rt_b_slice_ref") ||
                                (
                                  al_equal(tgt, "rt_b_u8_vec_ref") ||
                                  (
                                    al_equal(tgt, "rt_b_i32_vec_ref") ||
                                    (
                                      al_equal(tgt, "rt_b_fx_add") ||
                                      (
                                        al_equal(tgt, "rt_b_fx_sub") ||
                                        (
                                          al_equal(tgt, "rt_b_fx_mul") ||
                                          (
                                            al_equal(tgt, "rt_b_fx_div") ||
                                            (
                                              al_equal(tgt, "rt_b_fx_mod") ||
                                              (
                                                al_equal(tgt, "rt_b_fxand") ||
                                                (
                                                  al_equal(tgt, "rt_b_fxor") ||
                                                  (al_equal(tgt, "rt_b_fxxor") || (al_equal(tgt, "rt_b_fxshl") || al_equal(tgt, "rt_b_fxshr")))
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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

/** Destination register of an xav-amir-raw-load-p load: cmpxchg (74) leaves the old value in rax. */
/** @param {readonly unknown[]} ins @returns {bigint} */
function xavAmirLoadDst(ins) {
  switch (head(ins)) {
    case 74n:
    {
      return 0n;
    }
    case 72n:
    case 73n:
    {
      return nth(3n, ins);
    }
    default:
    {
      return nth(1n, ins);
    }
  }
}

/** Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!) */
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {bigint} rsp @param {boolean} framed @param {boolean} hasPushi @param {bigint} nslots @param {bigint} amask @param {bigint} aux @param {bigint} vk @param {XaiRslotsMap} rslots @param {bigint} nfx @param {XaiStrSet} codeLbls @param {XaiFpMap} fpm */
function xavAmirUpdateVkind(ins, prevIns, prevVk, prevAux, prevNfx, rsp, framed, hasPushi, nslots, amask, aux, vk, rslots, nfx, codeLbls, fpm) {
  const op = head(ins);
  switch (op) {
    case 140n:
    {
      const d = nth(2n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 141n:
    case 143n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 145n:
    {
      const d = nth(2n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 142n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const imm = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        if ((((roff & 7n) === 0n) && (roff <= -16n))) {
          if (al_equal(imm, 7n)) {
            return [vk, mapPut(rslots, roff, sym("nfx")), nfx];
          } else if (al_equal(al_mod(imm, 8n), 0n)) {
            return [vk, mapPut(rslots, roff, sym("fx")), nfx];
          } else {
            return [vk, mapPut(rslots, roff, true), nfx];
          }
        } else {
          return [vk, xavAmirTaintStoreRange(roff, al_wrap((roff + 8n)), rslots), nfx];
        }
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 144n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [vk, xavAmirTaintStoreRange(roff, al_wrap((roff + 2n)), rslots), nfx];
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 148n:
    {
      const dst = nth(1n, ins);
      const base = nth(2n, ins);
      const idx = nth(3n, ins);
      const disp = nth(5n, ins);
      const bk = xavVkGet(vk, base);
      const ik = xavVkGet(vk, idx);
      const k = (((bk === 2n) ||
        (ik === 2n) ||
        al_truthy(xavNfxP(nfx, base)) ||
        al_truthy(xavNfxP(nfx, idx)) ||
        (!((disp & 7n) === 0n))) ? 2n : (((bk === 1n) && (ik === 1n)) ? 1n : 3n));
      return [xavVkSet(vk, dst, k), rslots, xavNfxClr(nfx, dst)];
    }
    case 150n:
    {
      return [vk, rslots, nfx];
    }
    case 177n:
    {
      const d = nth(1n, ins);
      return [xavVkSet(vk, d, 2n), rslots, xavNfxClr(nfx, d)];
    }
    case 12n:
    {
      const dst = nth(1n, ins);
      const imm = nth(2n, ins);
      if (((imm === 8n) &&
        (!(prevIns === null)) &&
        (head(prevIns) === 35n) &&
        (nth(1n, prevIns) === dst) &&
        (nth(2n, prevIns) === 8n) &&
        al_truthy(xavAmirHdrHasP(prevAux, dst)))) {
        return [xavVkSet(vk, dst, 1n), rslots, xavNfxClr(nfx, dst)];
      } else {
        return xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, null, nfx, codeLbls, fpm);
      }
    }
    case 37n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      const isFxProd = al_or(xavAmirFxHasP(aux, d), () => xavAmirFxHasP(aux, s));
      if (al_truthy(isFxProd)) {
        return [xavVkSet(vk, d, 1n), rslots, xavNfxClr(nfx, d)];
      } else {
        return xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, null, nfx, codeLbls, fpm);
      }
    }
    case 11n:
    {
      const dst = nth(1n, ins);
      const imm = nth(2n, ins);
      if (((!((amask & xavBit(dst)) === 0n)) && (imm >= 1n) && (imm <= 6n))) {
        return [xavVkSet(vk, dst, 1n), rslots, xavNfxSet(nfx, dst)];
      } else {
        return xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, null, nfx, codeLbls, fpm);
      }
    }
    case 14n:
    {
      const dst = nth(1n, ins);
      const base = nth(2n, ins);
      const disp = nth(3n, ins);
      if (((!((amask & xavBit(base)) === 0n)) && (!((disp & 7n) === 0n)))) {
        return [xavVkSet(vk, dst, 1n), rslots, xavNfxSet(nfx, dst)];
      } else if (((disp === -8n) &&
        (!(prevIns === null)) &&
        (head(prevIns) === 35n) &&
        (nth(1n, prevIns) === base) &&
        (nth(2n, prevIns) === 8n) &&
        al_truthy(xavAmirHdrHasP(prevAux, base)))) {
        return [xavVkSet(vk, dst, 1n), rslots, xavNfxClr(nfx, dst)];
      } else {
        return xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, null, nfx, codeLbls, fpm);
      }
    }
    case 2n:
    {
      const dst = nth(1n, ins);
      const base = nth(2n, ins);
      const off = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if (al_eq(be, sym("raw"))) {
        return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
      } else if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [xavVkSet(vk, dst, xavFrameLoadKind(roff, -16n, rslots, xavAmirIsGcSlotP(framed, hasPushi, nslots, roff))), rslots, xavNfxPut(nfx, dst, (al_bool(((roff & 7n) === 0n)) && al_eq(rslots.get(roff), sym("nfx"))))];
      } else if (numberp(be)) {
        return [xavVkSet(vk, dst, 2n), rslots, xavNfxClr(nfx, dst)];
      } else {
        return [xavVkSet(vk, dst, 3n), rslots, xavNfxClr(nfx, dst)];
      }
    }
    case 3n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const src = nth(3n, ins);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        if ((((roff & 7n) === 0n) && (roff <= -16n))) {
          const sk = xavVkGet(vk, src);
          if (((sk === 1n) && al_truthy(xavAmirFxHasP(aux, src)))) {
            return [vk, mapPut(rslots, roff, sym("fx")), nfx];
          } else if (((sk === 2n) || (sk === 0n))) {
            return [vk, mapPut(rslots, roff, true), nfx];
          } else if (al_truthy(xavNfxP(nfx, src))) {
            return [vk, mapPut(rslots, roff, sym("nfx")), nfx];
          } else {
            return [vk, (rslots.has(roff) ? mapDel(rslots, roff) : rslots), nfx];
          }
        } else {
          return [vk, xavAmirTaintStoreRange(roff, al_wrap((roff + 8n)), rslots), nfx];
        }
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 39n:
    case 136n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const width = ((op === 136n) ? 4n : 1n);
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [vk, xavAmirTaintStoreRange(roff, al_wrap((roff + width)), rslots), nfx];
      } else {
        return [vk, rslots, nfx];
      }
    }
    case 72n:
    case 73n:
    case 74n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const d = ((op === 74n) ? 0n : nth(3n, ins));
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      const fp = (al_truthy(framed) ? numberp(be) : null);
      const roff = (al_truthy(fp) ? al_wrap((al_wrap((be + off)) + 8n)) : 0n);
      const dk = (al_eq(be, sym("raw")) ? 2n : (al_truthy(fp) ? xavFrameLoadKind(roff, -16n, rslots, xavAmirIsGcSlotP(framed, hasPushi, nslots, roff)) : (numberp(be) ? 2n : 3n)));
      const dnfx = (al_truthy(fp) ? (al_bool(((roff & 7n) === 0n)) && al_eq(rslots.get(roff), sym("nfx"))) : null);
      const nrslots = (al_truthy(fp) ? xavAmirTaintStoreRange(roff, al_wrap((roff + 8n)), rslots) : rslots);
      return [xavVkSet(vk, d, dk), nrslots, xavNfxPut(nfx, d, dnfx)];
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      const base = nth(1n, ins);
      const off = nth(2n, ins);
      const width = (() => {
        switch (op) {
          case 115n:
          {
            return 4n;
          }
          case 96n:
          {
            return 8n;
          }
          case 98n:
          case 151n:
          {
            return 16n;
          }
          default:
          {
            return 32n;
          }
        }
      })();
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      if ((al_truthy(framed) && numberp(be))) {
        const roff = al_wrap((al_wrap((be + off)) + 8n));
        return [vk, xavAmirTaintStoreRange(roff, al_wrap((roff + width)), rslots), nfx];
      } else {
        return [vk, rslots, nfx];
      }
    }
    default:
    {
      return xavUpdateVkind(ins, prevIns, prevVk, prevNfx, rsp, framed, nslots, vk, rslots, null, nfx, codeLbls, fpm);
    }
  }
}

/** Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants! */
/** @param {readonly unknown[]} ins @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} st @param {string} fnName @param {bigint} idx @param {boolean} isJtblLast @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls */
function xavAmirStepInst(ins, prevIns, prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, isJtblLast, l2b, rtTbls, codeLbls) {
  const op = head(ins);
  const rsp = nth(0n, st);
  const nslots = nth(1n, st);
  const flags = nth(2n, st);
  const amask = nth(3n, st);
  const r12b = nth(4n, st);
  const vk = nth(5n, st);
  const rslots = nth(6n, st);
  const soffs = nth(7n, st);
  const aux = nth(8n, st);
  const nfx = nth(9n, st);
  const fpm = nth(10n, st);
  const framed = xavFlagP(flags, 1n);
  const hasPushi = xavFlagP(flags, 2n);
  const rbpSaved = xavFlagP(flags, 4n);
  const inGcPro = xavFlagP(flags, 512n);
  const strictNoalloc = nth(0n, rtTbls);
  const [_rmask, wmask, _xrm, _xwm] = xavAmirRwMasks(ins);
  const [mkind, base, disp, width] = xavAmirMemInfo(ins);
  const isWr = (al_bool((mkind === 3n)) || (al_bool((mkind === 4n)) || al_bool((mkind === 5n))));
  const isFlt = al_bool((mkind === 5n));
  const isSibWr = al_bool((mkind === 7n));
  const isBd = (al_bool((mkind >= 1n)) && al_bool((mkind <= 5n)));
  const rbpOff = ((base === 5n) ? disp : al_wrap((al_wrap((rsp + 8n)) + disp)));
  const rbpEnd = al_wrap((rbpOff + width));
  const gcLo = al_wrap((-8n * al_wrap((nslots + 1n))));
  const nhi = ((xavHi(flags) > nslots) ? xavHi(flags) : nslots);
  const gcHi = al_wrap((-8n * al_wrap((nhi + 1n))));
  const isUncountedCsSave = (
    al_truthy(framed)
      ? (
        al_truthy(hasPushi)
          ? (
            al_bool((nslots === 0n)) &&
            (
              al_bool((op === 3n)) &&
              (
                al_bool((base === 5n)) &&
                (
                  al_bool((!(xavAmirCsSavedBit(nth(3n, ins)) === 0n))) &&
                  (
                    al_bool((!(al_truthy(xavFlagP(flags, xavAmirCsSavedBit(nth(3n, ins))))))) &&
                    al_bool((!(al_truthy(xavFlagP(flags, xavAmirCsDirtyBit(nth(3n, ins)))))))
                  )
                )
              )
            )
          )
          : null
      )
      : null
  );
  if (((op === 142n) && al_eq(nth(1n, ins), 5n) && al_eq(nth(2n, ins), -8n))) {
    return xavAmirCountStore(ins, st, fnName, idx);
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    ((mkind === 1n) || (mkind === 2n) || (op === 72n) || (op === 73n) || (op === 74n)) &&
    al_truthy((() => {
      const be = xavFpBaseEa(base, rsp, framed, fpm);
      return (
        numberp(be)
          ? (
            (metaNgc > 0n)
              ? xavAmirUninitGcReadP(rslots, al_wrap((al_wrap((be + disp)) + 8n)), width, metaNgc)
              : null
          )
          : null
      );
    })()))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": read of a GC slot never written or left unscanned across a GC call")];
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    (op === 19n) &&
    (metaNgc > 0n) &&
    al_truthy(xavAmirUninitGcReadP(rslots, al_wrap((rsp + 8n)), 8n, metaNgc)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": read of a GC slot never written or left unscanned across a GC call")];
  } else if ((al_truthy(xavFlagP(flags, 1024n)) &&
    al_truthy(framed) &&
    (op === 14n) &&
    (metaNgc > 0n) &&
    al_truthy((() => {
      const be = xavFpBaseEa(nth(2n, ins), rsp, framed, fpm);
      return (
        numberp(be)
          ? (() => {
            const loff = al_wrap((al_wrap((be + nth(3n, ins))) + 8n));
            return (
              al_bool((loff <= -16n)) &&
              (al_bool((loff >= al_wrap((-8n * al_wrap((metaNgc + 1n)))))) && al_bool((loff < gcLo)))
            );
          })()
          : null
      );
    })()))) {
    const be = xavFpBaseEa(nth(2n, ins), rsp, framed, fpm);
    const loff = al_wrap((al_wrap((be + nth(3n, ins))) + 8n));
    return [null, st, (fnName + "@" + al_str(idx) + ": address of GC slot [rbp" + al_str(loff) + "] escapes outside the counted window (nslots=" + al_str(nslots) + ")")];
  } else if ((al_truthy(isSibWr) && ((base === 5n) || (base === 4n)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden SIB store via " + xavRegName(base))];
  } else if ((al_truthy(isBd) && (!al_truthy(framed)) && (base === 4n) && (disp < 0n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed access [rsp+" + al_str(disp) + "] below rsp")];
  } else if ((al_truthy(isBd) &&
    (!al_truthy(framed)) &&
    al_truthy(isWr) &&
    (base === 4n) &&
    al_truthy((
      al_truthy(rbpSaved)
        ? al_bool((al_wrap((al_wrap((rsp + disp)) + width)) > -8n))
        : al_bool((al_wrap((al_wrap((rsp + disp)) + width)) > 0n))
    )))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed write overlaps saved rbp/caller frame")];
  } else if ((al_truthy(isBd) && (!al_truthy(framed)) && al_truthy(isWr) && (base === 5n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unframed write through caller [rbp+" + al_str(disp) + "]")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    ((base === 5n) || (base === 4n)) &&
    (rbpOff < al_wrap((rsp + 8n))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": frame access below current rsp")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    al_truthy(isWr) &&
    ((base === 5n) || (base === 4n)) &&
    (rbpEnd > -8n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    al_truthy(isWr) &&
    ((base === 5n) || (base === 4n)) &&
    (!al_truthy(isUncountedCsSave)) &&
    al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, rbpOff, rbpEnd)))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 write overwrites saved callee-saved register slot")];
  } else if ((al_truthy(isBd) &&
    al_truthy(framed) &&
    al_truthy(hasPushi) &&
    al_truthy(isFlt) &&
    ((base === 5n) || (base === 4n)) &&
    (nhi > 0n) &&
    (rbpOff < -8n) &&
    (rbpEnd > gcHi))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": R2 violation: unboxed float/SIMD write overlaps GC-root slots")];
  } else if ((!((wmask & 8192n) === 0n))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": forbidden write to nursery limit reg r13")];
  } else if (((!((wmask & 4096n) === 0n)) &&
    (!(((op === 11n) && (nth(1n, ins) === 12n) && (nth(2n, ins) > 0n) && ((nth(2n, ins) & 7n) === 0n)) ||
      ((op === 14n) &&
        (nth(1n, ins) === 12n) &&
        (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
        (nth(3n, ins) > 0n) &&
        ((nth(3n, ins) & 7n) === 0n)) ||
      ((op === 1n) && (nth(1n, ins) === 12n) && (!((r12b & xavBit(nth(2n, ins))) === 0n))))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to nursery pointer r12")];
  } else if (((!((wmask & 32n) === 0n)) &&
    (!(((op === 1n) &&
        (nth(1n, ins) === 5n) &&
        (nth(2n, ins) === 4n) &&
        (!al_truthy(framed)) &&
        (rsp === -8n) &&
        al_truthy(rbpSaved)) ||
      ((op === 19n) && (nth(1n, ins) === 5n) && al_truthy(rbpSaved) && (rsp === -8n)))))) {
    return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to frame pointer rbp")];
  } else {
    const wCs = (wmask & 49160n);
    const savedCsRegs = ((al_truthy(xavFlagP(flags, 8n)) ? 8n : 0n) | ((al_truthy(xavFlagP(flags, 16n)) ? 16384n : 0n) | (al_truthy(xavFlagP(flags, 32n)) ? 32768n : 0n)));
    const unsavedW = (wCs & (savedCsRegs ^ 65535n));
    if ((!(unsavedW === 0n))) {
      return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: write to unsaved callee-saved reg " + xavRegName(xavFirstBitLoop(unsavedW, 0n)))];
    } else {
      const isRest3 = (
        al_bool((op === 2n)) &&
        (
          al_bool((nth(1n, ins) === 3n)) &&
          (
            al_bool((nth(2n, ins) === 5n)) &&
            (al_bool(soffs.has(3n)) && al_bool((nth(3n, ins) === soffs.get(3n))))
          )
        )
      );
      const isRest14 = (
        al_bool((op === 2n)) &&
        (
          al_bool((nth(1n, ins) === 14n)) &&
          (
            al_bool((nth(2n, ins) === 5n)) &&
            (al_bool(soffs.has(14n)) && al_bool((nth(3n, ins) === soffs.get(14n))))
          )
        )
      );
      const isRest15 = (
        al_bool((op === 2n)) &&
        (
          al_bool((nth(1n, ins) === 15n)) &&
          (
            al_bool((nth(2n, ins) === 5n)) &&
            (al_bool(soffs.has(15n)) && al_bool((nth(3n, ins) === soffs.get(15n))))
          )
        )
      );
      const f1 = (al_truthy(isRest3) ? xavFlagClr(flags, 64n) : ((!((wmask & 8n) === 0n)) ? xavFlagSet(flags, 64n) : flags));
      const f2 = (al_truthy(isRest14) ? xavFlagClr(f1, 128n) : ((!((wmask & 16384n) === 0n)) ? xavFlagSet(f1, 128n) : f1));
      const f3 = (al_truthy(isRest15) ? xavFlagClr(f2, 256n) : ((!((wmask & 32768n) === 0n)) ? xavFlagSet(f2, 256n) : f2));
      const f3b = ((!((wmask & 512n) === 0n)) ? xavFlagClr(f3, 2048n) : f3);
      const mvCmovP = xavAmirMvCmovOkP(prevIns, ins, (
        al_truthy(xavFlagP(f3b, 4096n))
          ? (al_truthy(xavFlagP(f3b, 8192n)) ? xavFlagP(f3b, 16384n) : null)
          : null
      ), vk);
      const f3c = (((op === 18n) ||
        (op === 19n) ||
        (op === 20n) ||
        (!((wmask & 16n) === 0n)) ||
        (((op === 71n) || (op === 150n)) && ((nth(1n, ins) === 224n) || (nth(1n, ins) === 216n)))) ? xavFlagClr(f3b, 28672n) : (((op === 70n) &&
        (nth(1n, ins) === 11n) &&
        (nth(2n, ins) === 216n) &&
        al_truthy(xavFlagP(f3b, 4096n))) ? xavFlagSet(f3b, 8192n) : (() => {
        const fc0 = ((!((wmask & 2048n) === 0n)) ? xavFlagClr(f3b, 8192n) : f3b);
        if (((!al_truthy(mvCmovP)) && (!((wmask & 262n) === 0n)))) {
          return xavFlagClr(fc0, 16384n);
        } else {
          return fc0;
        }
      })()));
      const f4 = (al_truthy(isUncountedCsSave) ? xavFlagSet(f3c, xavAmirCsSavedBit(nth(3n, ins))) : f3c);
      const soffs1 = (al_truthy(isUncountedCsSave) ? mapPut(soffs, nth(3n, ins), disp) : soffs);
      const w12 = al_bool((!((wmask & 4096n) === 0n)));
      const notw = ((wmask ^ 65535n) & 65535n);
      const am1 = (() => {
        const a0 = ((amask & notw) | 4096n);
        if (((op === 1n) && (!((amask & xavBit(nth(2n, ins))) === 0n)))) {
          return (a0 | xavBit(nth(1n, ins)));
        } else if (((op === 14n) &&
          (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
          (nth(3n, ins) >= 0n) &&
          ((nth(3n, ins) & 7n) === 0n))) {
          return (a0 | xavBit(nth(1n, ins)));
        } else {
          return a0;
        }
      })();
      const b1 = (
        al_truthy(w12)
          ? 0n
          : (() => {
            const b0 = (r12b & notw);
            if (((op === 14n) &&
              (!((amask & xavBit(nth(2n, ins))) === 0n)) &&
              (nth(3n, ins) > 0n) &&
              ((nth(3n, ins) & 7n) === 0n))) {
              return (b0 | xavBit(nth(1n, ins)));
            } else if (((op === 11n) &&
              (nth(2n, ins) > 0n) &&
              ((nth(2n, ins) & 7n) === 0n) &&
              ((!((amask & xavBit(nth(1n, ins))) === 0n)) || (!((r12b & xavBit(nth(1n, ins))) === 0n))))) {
              return (b0 | xavBit(nth(1n, ins)));
            } else {
              return b0;
            }
          })()
      );
      const aux1 = xavAmirFxSlotLoad(xavAmirStepAux(ins, prevIns, prevAux, aux, vk, amask, wmask), ins, rsp, framed, rslots, fpm);
      const fpm1 = xavStepFpm(ins, rsp, framed, fpm, wmask);
      if ((op === 18n)) {
        const r = nth(1n, ins);
        const nrsp = al_wrap((rsp - 8n));
        const poff = al_wrap((nrsp + 8n));
        if (((r === 5n) && (al_truthy(framed) || (!(rsp === 0n)) || al_truthy(rbpSaved)))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": non-canonical push rbp")];
        } else if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: framed prologue must start with push-i nslots")];
        } else if ((al_truthy(framed) &&
          al_truthy(hasPushi) &&
          ((poff > -16n) ||
            al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, al_wrap((poff + 8n))))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: push overwrites protected frame slot")];
        } else {
          const csb = xavAmirCsSavedBit(r);
          const isProSave = (
            al_truthy(framed)
              ? (
                al_truthy(hasPushi)
                  ? (
                    al_truthy(inGcPro)
                      ? (
                        (nslots > 0n)
                          ? (
                            (!(csb === 0n))
                              ? ((!(al_truthy(xavFlagP(f4, csb)))) ? xavAmirIsGcSlotP(framed, hasPushi, nslots, poff) : null)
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
          const nfl = (((r === 5n) && (!al_truthy(framed)) && (rsp === 0n) && (!al_truthy(rbpSaved))) ? xavFlagSet(f4, 4n) : (al_truthy(isProSave) ? xavFlagSet(f4, csb) : xavFlagClr(f4, 512n)));
          const soffs2 = (al_truthy(isProSave) ? mapPut(soffs1, r, poff) : soffs1);
          const nrslots = (
            (al_truthy(framed) && (!al_truthy(isProSave)) && (poff <= -16n))
              ? (() => {
                const rk = xavVkGet(vk, r);
                if (((rk === 2n) || (rk === 0n))) {
                  return mapPut(rslots, poff, true);
                } else if (al_truthy(xavNfxP(nfx, r))) {
                  return mapPut(rslots, poff, sym("nfx"));
                } else if (rslots.has(poff)) {
                  return mapDel(rslots, poff);
                } else {
                  return rslots;
                }
              })()
              : rslots
          );
          return [true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs2, aux1, nfx, fpm1), null];
        }
      } else if ((op === 20n)) {
        const imm = nth(1n, ins);
        const nrsp = al_wrap((rsp - 8n));
        const poff = al_wrap((nrsp + 8n));
        if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
          if ((imm < 0n)) {
            return [null, st, (fnName + "@" + al_str(idx) + ": negative prologue nslots " + al_str(imm))];
          } else {
            const pfl = xavHiSet(xavFlagSet(xavFlagSet(f4, 2n), 512n), imm);
            return [true, xavAmirMkSt(nrsp, imm, (((metaNgc > 0n) && (imm < metaNgc)) ? xavFlagSet(pfl, 1024n) : pfl), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
          }
        } else if ((al_truthy(framed) &&
          al_truthy(hasPushi) &&
          ((poff > -16n) ||
            al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs1), soffs1, poff, al_wrap((poff + 8n))))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: push-i overwrites protected frame slot")];
        } else {
          const nfl = xavFlagClr(f4, 512n);
          const nrslots = (
            (al_truthy(framed) && (poff <= -16n))
              ? (al_equal(imm, 7n) ? mapPut(rslots, poff, sym("nfx")) : (al_equal(al_mod(imm, 8n), 0n) ? (rslots.has(poff) ? mapDel(rslots, poff) : rslots) : mapPut(rslots, poff, true)))
              : rslots
          );
          return [true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else if ((op === 19n)) {
        const r = nth(1n, ins);
        const nrsp = al_wrap((rsp + 8n));
        if ((r === 4n)) {
          return [null, st, (fnName + "@" + al_str(idx) + ": forbidden pop rsp")];
        } else if ((nrsp > 0n)) {
          return [null, st, (fnName + "@" + al_str(idx) + ": pop underflow (rsp > 0)")];
        } else if (((r === 5n) && ((!al_truthy(rbpSaved)) || (!(rsp === -8n))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": non-canonical pop rbp")];
        } else if ((al_truthy(framed) &&
          al_truthy((
            al_truthy(hasPushi)
              ? ((nrsp > -16n) ? true : xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, al_wrap((nrsp + 8n))))
              : al_bool((nrsp > -8n))
          )))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: pop rises into protected frame slot")];
        } else if ((al_truthy(rbpSaved) && (!(r === 5n)) && (nrsp > -8n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3/R4 violation: pop rises above saved rbp slot")];
        } else {
          const poff = al_wrap((rsp + 8n));
          const rtag = ((al_truthy(framed) && (poff <= -16n)) ? rslots.get(poff) : null);
          const nfl = ((r === 5n) ? xavFlagClr(f4, 2623n) : xavFlagClr(f4, 512n));
          const nsoffs = ((r === 5n) ? new Map() : soffs1);
          const nrslots = ((al_truthy(framed) && rslots.has(poff)) ? mapDel(rslots, poff) : rslots);
          const popVk = (((r === 5n) || (!al_truthy(framed))) ? 2n : ((poff > -16n) ? 2n : ((al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))) ? 1n : (al_eq(rtag, sym("uninit")) ? (
            ((!(al_truthy(xavFlagP(f4, 1024n)))) ||
              al_truthy(xavAmirIsGcSlotP(framed, hasPushi, nhi, poff)))
              ? 2n
              : 3n
          ) : ((!(rtag === null)) ? 2n : 3n)))));
          const nnfx = xavNfxPut(nfx, r, (
            al_truthy(framed)
              ? (al_bool((!(r === 5n))) && (al_bool((poff <= -16n)) && al_eq(rtag, sym("nfx"))))
              : null
          ));
          return [true, xavAmirMkSt(nrsp, nslots, nfl, am1, b1, xavVkSet(vk, r, popVk), nrslots, nsoffs, aux1, nnfx, fpm1), null];
        }
      } else if (((op === 1n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === 4n))) {
        return [true, xavAmirMkSt(rsp, nslots, xavFlagSet(f4, 1n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
      } else if (((op === 1n) && (nth(1n, ins) === 4n) && (nth(2n, ins) === 5n))) {
        if ((!(al_truthy(framed) && al_truthy(rbpSaved)))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": illegal mov rsp, rbp")];
        } else {
          return [true, xavAmirMkSt(-8n, nslots, xavFlagClr(f4, 2619n), am1, b1, vk, new Map(), new Map(), aux1, nfx, fpm1), null];
        }
      } else if (((op === 12n) && (nth(1n, ins) === 4n))) {
        const k = nth(2n, ins);
        if ((al_truthy(framed) && (!al_truthy(hasPushi)) && (rsp === -8n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: framed prologue missing push-i nslots")];
        } else if (((k < 0n) || (!((k & 7n) === 0n)))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": invalid sub rsp, " + al_str(k))];
        } else {
          const nrsp = al_wrap((rsp - k));
          const nrslots0 = (
            (al_truthy(framed) && al_truthy(hasPushi) && (nslots > 0n))
              ? xavAmirTaintGcRange(al_wrap((nrsp + 8n)), al_wrap((rsp + 8n)), gcLo, rslots)
              : rslots
          );
          const nrslots = (
            al_truthy(framed)
              ? xavAmirUninitBelowWindow(al_wrap((nrsp + 8n)), al_wrap((rsp + 8n)), nslots, nrslots0, null)
              : nrslots0
          );
          return [true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, nrslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else if (((op === 11n) && (nth(1n, ins) === 4n))) {
        const k = nth(2n, ins);
        const nrsp = al_wrap((rsp + k));
        if (((k < 0n) ||
          (!((k & 7n) === 0n)) ||
          (nrsp > 0n) ||
          (al_truthy(rbpSaved) && (nrsp > -8n)) ||
          (al_truthy(framed) &&
            al_truthy((
              al_truthy(hasPushi)
                ? ((nrsp > -16n) ? true : xavAmirSoffsPoppedP(mapKeys(soffs1), soffs1, al_wrap((nrsp + 8n))))
                : al_bool((nrsp > -8n))
            ))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": invalid add rsp, " + al_str(k))];
        } else {
          return [true, xavAmirMkSt(nrsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else if (((op === 9n) || (op === 59n))) {
        const tgt = ((op === 9n) ? nth(1n, ins) : null);
        const isTrap = ((!(tgt === null)) ? xavTrapLabelP(tgt) : null);
        const isGcCall = (
          al_bool((!al_truthy(isTrap))) &&
          (al_bool((tgt === null)) || al_bool((!strictNoalloc.has(tgt))))
        );
        if (((rsp > 0n) || (!((rsp & 7n) === 0n)))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": unaligned/positive rsp=" + al_str(rsp) + " at call")];
        } else if (al_truthy(isTrap)) {
          return [true, st, null];
        } else if ((al_truthy(isGcCall) && (!(al_truthy(framed) && al_truthy(hasPushi))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: GC-capable call " + ((tgt === null) ? "<indirect>" : tgt) + " without counted frame header")];
        } else if ((al_truthy(isGcCall) &&
          (metaNgc > 0n) &&
          (nslots < metaNgc) &&
          (!(al_truthy(xavFlagP(f4, 1024n)))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: push-i nslots=" + al_str(nslots) + " smaller than required GC slots " + al_str(metaNgc))];
        } else if ((al_truthy(isGcCall) && (nslots > 0n) && (rsp > al_wrap((-8n * al_wrap((nslots + 2n))))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R4 violation: nslots=" + al_str(nslots) + " exceeds allocated stack rsp=" + al_str(rsp))];
        } else if ((al_truthy(isGcCall) &&
          (nhi > 0n) &&
          al_truthy(xavAmirRslotsBadP(rslots, framed, hasPushi, nslots, nhi)))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R1 violation: raw/uninit value live in GC-root slot at call " + ((tgt === null) ? "<indirect>" : tgt))];
        } else if ((al_truthy(isGcCall) &&
          (nslots > 0n) &&
          ((al_truthy(xavFlagP(f4, 8n)) && (xavVkGet(vk, 3n) === 2n)) ||
            (al_truthy(xavFlagP(f4, 16n)) && (xavVkGet(vk, 14n) === 2n)) ||
            (al_truthy(xavFlagP(f4, 32n)) && (xavVkGet(vk, 15n) === 2n))))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R1 violation: raw unboxed value in callee-saved GC root reg at call " + ((tgt === null) ? "<indirect>" : tgt))];
        } else {
          const [gset, _gclr, _xset, _xclr] = xavCallClobberMasks(tgt, rtTbls, new Map());
          const isAllocCall = (al_equal(tgt, "rt_alloc") || al_equal(tgt, "rt_alloc_slow"));
          const isF64abiTgt = (stringp(tgt) ? xavStrEndsWithP(tgt, "$f64") : null);
          const isUserCall = ((!al_truthy(isF64abiTgt)) ? xavMvUserCallP(tgt) : null);
          const retVk = ((al_truthy(isF64abiTgt) || al_truthy(isAllocCall) || al_truthy(xavRtI64UnboxP(tgt))) ? 2n : 1n);
          const vk0 = xavVkClobberMaskLoop(vk, gset, 0n);
          const vk1a = xavVkSet(vk0, 0n, retVk);
          const vk1 = (
            (al_truthy(isUserCall) && (!(al_equal(tgt, "rt_b_funcall"))))
              ? xavVkSet(xavVkSet(xavVkSet(vk1a, 2n, 1n), 1n, 1n), 8n, 1n)
              : vk1a
          );
          const nam = (al_truthy(isGcCall) ? (al_truthy(isAllocCall) ? 4097n : 4096n) : ((am1 & 53256n) | 4096n));
          const nb1 = (al_truthy(isGcCall) ? 0n : (b1 & 53256n));
          const nauxFx = (() => {
            const csFx = ((aux1 >> 16n) & 49160n);
            if (al_truthy(xavRtFxRetP(tgt))) {
              return (csFx | 1n);
            } else {
              return csFx;
            }
          })();
          const naux = xavAmirPackAux(0n, nauxFx, 0n);
          const nnfx0 = (nfx & ((gset ^ 65535n) & 65535n));
          const nnfx = xavNfxPut(nnfx0, 0n, xavRtNonfxRetP(tgt));
          const nfpm = xavFpmDelMask(fpm, (gset | 1n));
          const nflCall = (() => {
            const fc = xavFlagClr(f4, 31232n);
            if (al_truthy(isUserCall)) {
              return xavFlagSet(fc, 16384n);
            } else {
              return fc;
            }
          })();
          return [true, xavAmirMkSt(rsp, nslots, nflCall, nam, nb1, vk1, (
            (al_truthy(isGcCall) && al_truthy(framed) && al_truthy(xavFlagP(f4, 1024n)))
              ? xavAmirUninitBelowWindow(al_wrap((rsp + 8n)), -8n, nslots, rslots, true)
              : rslots
          ), soffs1, naux, nnfx, nfpm), null];
        }
      } else if ((((op === 5n) || (op === 6n)) &&
        (!(l2b.has(xavLblKey(nth(2n, ins))))) &&
        (!(al_truthy(xavTrapLabelP(nth(2n, ins))))) &&
        ((!(rsp === 0n)) || al_truthy(framed) || al_truthy(rbpSaved) || (!((f4 & 448n) === 0n))))) {
        return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: conditional tail jcc to " + al_str(nth(2n, ins)) + ((!(rsp === 0n)) ? (" with rsp=" + al_str(rsp)) : ((al_truthy(framed) || al_truthy(rbpSaved)) ? " with unpopped frame" : " with dirty callee-saved reg")))];
      } else if ((op === 21n)) {
        if ((!(rsp === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with non-zero rsp=" + al_str(rsp))];
        } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with unpopped frame")];
        } else if ((!((f4 & 448n) === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: ret with unrestored callee-saved reg")];
        } else {
          return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else if (((op === 7n) || (op === 8n))) {
        const tgt = nth(1n, ins);
        if ((l2b.has(xavLblKey(tgt)) || al_truthy(xavTrapLabelP(tgt)))) {
          return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        } else if ((!(rsp === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with rsp=" + al_str(rsp))];
        } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with unpopped frame")];
        } else if ((!((f4 & 448n) === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: tail jmp to " + al_str(tgt) + " with dirty callee-saved reg")];
        } else {
          return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else if ((op === 60n)) {
        if (al_truthy(isJtblLast)) {
          return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        } else if ((!(rsp === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with rsp=" + al_str(rsp))];
        } else if ((al_truthy(framed) || al_truthy(rbpSaved))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with unpopped frame")];
        } else if ((!((f4 & 448n) === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": R3 violation: indirect tail jmp-r with dirty callee-saved reg")];
        } else {
          return [true, xavAmirMkSt(rsp, nslots, f4, am1, b1, vk, rslots, soffs1, aux1, nfx, fpm1), null];
        }
      } else {
        if ((!((wmask & 16n) === 0n))) {
          return [null, st, (fnName + "@" + al_str(idx) + ": unauthorized write to rsp")];
        } else if (al_truthy(mvCmovP)) {
          const d = nth(2n, ins);
          const s = nth(3n, ins);
          const nvk = xavVkSet(vk, d, 1n);
          const nnfx = xavNfxPut(nfx, d, al_or(xavNfxP(nfx, d), () => xavNfxP(nfx, s)));
          return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, nvk, rslots, soffs1, aux1, nnfx, fpm1), null];
        } else {
          const [nvk0, nrslots, nnfx0] = xavAmirUpdateVkind(ins, prevIns, prevVk, prevAux, prevNfx, rsp, framed, hasPushi, nhi, amask, aux, vk, rslots, nfx, codeLbls, fpm);
          const rawLd = xavAmirRawLoadP(ins, rsp, framed, xavFlagP(f4, 1024n), rslots, aux1, fpm);
          const nvk = (al_truthy(rawLd) ? xavVkSet(nvk0, xavAmirLoadDst(ins), 2n) : nvk0);
          const nnfx = (al_truthy(rawLd) ? xavNfxClr(nnfx0, xavAmirLoadDst(ins)) : nnfx0);
          return [true, xavAmirMkSt(rsp, nslots, xavFlagClr(f4, 512n), am1, b1, nvk, nrslots, soffs1, aux1, nnfx, fpm1), null];
        }
      }
    }
  }
}

/**
 * Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
 * value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
 * operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
 */
/** @param {bigint} vk @param {bigint} mask @param {bigint} r @returns {bigint} */
function xavVkFxMaskLoop(vk, mask, r) {
  if ((r >= 16n)) {
    return vk;
  } else {
    return xavVkFxMaskLoop((((mask & xavBit(r)) === 0n) ? vk : xavVkSet(vk, r, 1n)), mask, al_wrap((r + 1n)));
  }
}

/**
 * Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
 * frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), and untagged heap-object
 * pointers (`aux >> 32`, field 8) of state `st`.
 */
/** @param {bigint} mask @param {readonly unknown[]} st @returns {bigint} */
function xavFxVkMask(mask, st) {
  const deny = (12336n | ((nth(3n, st) & 65535n) | ((nth(8n, st) >> 32n) & 65535n)));
  return xavFxVkMaskLoop((mask & (deny ^ 65535n)), nth(10n, st), 0n);
}

/** Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`. */
/** @param {bigint} mask @param {XaiFpMap} fpm @param {bigint} r @returns {bigint} */
function xavFxVkMaskLoop(mask, fpm, r) {
  if (((r >= 16n) || (al_len(fpm) === 0n))) {
    return mask;
  } else if (((!((mask & xavBit(r)) === 0n)) && fpm.has(r))) {
    return xavFxVkMaskLoop((mask ^ xavBit(r)), fpm, al_wrap((r + 1n)));
  } else {
    return xavFxVkMaskLoop(mask, fpm, al_wrap((r + 1n)));
  }
}

/** Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber. */
/** @param {bigint} vk @param {bigint} mask @param {bigint} r @returns {bigint} */
function xavVkClobberMaskLoop(vk, mask, r) {
  if ((r >= 16n)) {
    return vk;
  } else {
    const vk1 = ((!((mask & xavBit(r)) === 0n)) ? xavVkSet(vk, r, 2n) : vk);
    return xavVkClobberMaskLoop(vk1, mask, al_wrap((r + 1n)));
  }
}

/**
 * Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
 * with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
 */
/** @param {readonly unknown[]} ins @param {boolean} mvCntOk @param {bigint} vk @returns {boolean} */
function xavAmirMvCmovOkP(prevIns, ins, mvCntOk, vk) {
  return (
    al_truthy(mvCntOk)
      ? (
        (!(prevIns === null))
          ? (
            (head(prevIns) === 10n)
              ? (
                (nth(1n, prevIns) === 11n)
                  ? (
                    (head(ins) === 76n)
                      ? (
                        al_equal(nth(1n, ins), "le")
                          ? (
                            (xavVkGet(vk, nth(3n, ins)) === 1n)
                              ? (() => {
                                const k = nth(2n, prevIns);
                                const d = nth(2n, ins);
                                return (
                                  (al_bool((k === 1n)) && al_bool((d === 2n))) ||
                                  ((al_bool((k === 2n)) && al_bool((d === 1n))) || (al_bool((k === 3n)) && al_bool((d === 8n))))
                                );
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
 * Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
 * proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @param {XaiStrIntMap} l2b @param {bigint} fallBlk @returns {boolean} */
function xavAmirFallthroughMvMarkerP(imap, s, e, l2b, fallBlk) {
  return (
    (al_wrap((e - s)) >= 3n)
      ? (() => {
        const i2 = al_at(imap, al_wrap((e - 3n)));
        const i1 = al_at(imap, al_wrap((e - 2n)));
        const i0 = al_at(imap, al_wrap((e - 1n)));
        return (
          (head(i2) === 70n)
            ? (
              (nth(2n, i2) === 224n)
                ? (
                  (head(i1) === 22n)
                    ? (
                      (nth(1n, i1) === nth(1n, i2))
                        ? (
                          (nth(2n, i1) === 4n)
                            ? (
                              ((head(i0) === 5n) || (head(i0) === 6n))
                                ? (
                                  al_equal(nth(1n, i0), "ne")
                                    ? (() => {
                                      const tgt = nth(2n, i0);
                                      return al_or(
                                        xavTrapLabelP(tgt),
                                        () => (() => {
                                          const tk = xavLblKey(tgt);
                                          return (al_bool(l2b.has(tk)) && al_bool((!(l2b.get(tk) === fallBlk))));
                                        })()
                                      );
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
      })()
      : null
  );
}

/**
 * Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
 * proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
 */
/** @param {XaiInstVec} imap @param {bigint} s @param {bigint} e @returns {boolean} */
function xavAmirFallthroughCatchPtrP(imap, s, e) {
  return (
    al_bool((al_wrap((e - s)) >= 3n)) &&
    (
      al_equal(al_at(imap, al_wrap((e - 3n))), [70n, 9n, 208n]) &&
      (
        al_equal(al_at(imap, al_wrap((e - 2n))), [10n, 9n, 0n]) &&
        al_equal(al_at(imap, al_wrap((e - 1n))), [5n, "e", "rt_unwind_return"])
      )
    )
  );
}

/**
 * Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
 * that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
 */
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @returns {boolean} */
function xavAmirCatchArenaUnwindP(imap, idx, end) {
  return (
    al_bool((al_wrap((idx + 20n)) === end)) &&
    (
      al_equal(al_at(imap, idx), [18n, 7n]) &&
      (
        al_equal(al_at(imap, al_wrap((idx + 1n))), [18n, 2n]) &&
        (
          al_equal(al_at(imap, al_wrap((idx + 2n))), [18n, 1n]) &&
          (
            al_equal(al_at(imap, al_wrap((idx + 3n))), [18n, 8n]) &&
            (
              al_equal(al_at(imap, al_wrap((idx + 4n))), [18n, 9n]) &&
              (
                al_equal(al_at(imap, al_wrap((idx + 5n))), [1n, 10n, 4n]) &&
                (
                  al_equal(al_at(imap, al_wrap((idx + 6n))), [31n, 4n, -16n]) &&
                  (
                    al_equal(al_at(imap, al_wrap((idx + 7n))), [18n, 10n]) &&
                    (
                      al_equal(al_at(imap, al_wrap((idx + 8n))), [12n, 4n, 8n]) &&
                      (
                        al_equal(al_at(imap, al_wrap((idx + 9n))), [2n, 7n, 9n, 8n]) &&
                        (
                          al_equal(al_at(imap, al_wrap((idx + 10n))), [1n, 6n, 9n]) &&
                          (
                            al_equal(al_at(imap, al_wrap((idx + 11n))), [9n, "rt_arena_unwind_to"]) &&
                            (
                              al_equal(al_at(imap, al_wrap((idx + 12n))), [11n, 4n, 8n]) &&
                              (
                                al_equal(al_at(imap, al_wrap((idx + 13n))), [19n, 10n]) &&
                                (
                                  al_equal(al_at(imap, al_wrap((idx + 14n))), [1n, 4n, 10n]) &&
                                  (
                                    al_equal(al_at(imap, al_wrap((idx + 15n))), [19n, 9n]) &&
                                    (
                                      al_equal(al_at(imap, al_wrap((idx + 16n))), [19n, 8n]) &&
                                      (
                                        al_equal(al_at(imap, al_wrap((idx + 17n))), [19n, 1n]) &&
                                        (
                                          al_equal(al_at(imap, al_wrap((idx + 18n))), [19n, 2n]) &&
                                          al_equal(al_at(imap, al_wrap((idx + 19n))), [19n, 7n])
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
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
 * Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
 * publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
 */
/** @param {XaiInstVec} imap @param {bigint} idx @param {bigint} end @returns {boolean} */
function xavAmirCatchRetTailP(imap, idx, end) {
  return (
    (al_wrap((idx + 11n)) === end)
      ? (
        al_truthy((() => {
          const i0 = al_at(imap, idx);
          return (
            pairp(i0) &&
            (
              al_bool((xavListLen(i0) === 3n)) &&
              (
                al_bool((head(i0) === 4n)) &&
                (
                  al_bool((nth(1n, i0) === 11n)) &&
                  (numberp(nth(2n, i0)) && (al_bool((nth(2n, i0) >= 2n)) && al_bool((nth(2n, i0) <= 8n))))
                )
              )
            )
          );
        })())
          ? (
            al_equal(al_at(imap, al_wrap((idx + 1n))), [71n, 216n, 11n]) &&
            (
              al_equal(al_at(imap, al_wrap((idx + 2n))), [2n, 10n, 9n, 16n]) &&
              (
                al_equal(al_at(imap, al_wrap((idx + 3n))), [71n, 224n, 10n]) &&
                (
                  al_equal(al_at(imap, al_wrap((idx + 4n))), [2n, 10n, 9n, 0n]) &&
                  (
                    al_equal(al_at(imap, al_wrap((idx + 5n))), [71n, 208n, 10n]) &&
                    (
                      al_equal(al_at(imap, al_wrap((idx + 6n))), [2n, 5n, 9n, 8n]) &&
                      (
                        al_equal(al_at(imap, al_wrap((idx + 7n))), [2n, 4n, 9n, 16n]) &&
                        (
                          al_equal(al_at(imap, al_wrap((idx + 8n))), [2n, 11n, 9n, 24n]) &&
                          (
                            al_equal(al_at(imap, al_wrap((idx + 9n))), [1n, 0n, 7n]) &&
                            al_equal(al_at(imap, al_wrap((idx + 10n))), [60n, 11n])
                          )
                        )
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
  );
}

/**
 * Raw-slot map without its 'fx proofs (they become clean, i.e. tagged): a catch handler sees the frame as it is at the
 * throw, not at the lea that registered it, so it gets no fixnum proof a later store in the region could have voided.
 */
/** @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavRslotsDropFx(rslots) {
  if ((al_len(rslots) === 0n)) {
    return rslots;
  } else {
    return xavRslotsDropFxLoop(mapKeys(rslots), rslots);
  }
}

/** Delete the 'fx entries among keys `ks` of `rslots`. */
/** @param {XaiIntList} ks @param {XaiRslotsMap} rslots @returns {XaiRslotsMap} */
function xavRslotsDropFxLoop(ks, rslots) {
  if ((ks === null)) {
    return rslots;
  } else if (al_eq(rslots.get(head(ks)), sym("fx"))) {
    return xavRslotsDropFxLoop(tail(ks), mapDel(rslots, head(ks)));
  } else {
    return xavRslotsDropFxLoop(tail(ks), rslots);
  }
}

/** Static data label whose raw address register `r` still holds from an earlier same-block `lea-rip`, or nil. */
/** @param {readonly unknown[]} lrip @param {bigint} r */
function xavAmirLripGet(lrip, r) {
  if ((lrip === null)) {
    return null;
  } else if ((head(head(lrip)) === r)) {
    return tail(head(lrip));
  } else {
    return xavAmirLripGet(tail(lrip), r);
  }
}

/** Keep the lea-rip provenance entries whose register is outside the write mask `wm`. */
/** @param {readonly unknown[]} lrip @param {bigint} wm @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xavAmirLripKill(lrip, wm, acc) {
  if ((lrip === null)) {
    return reverse(acc);
  } else if (((wm & xavBit(head(head(lrip)))) === 0n)) {
    return xavAmirLripKill(tail(lrip), wm, cons(head(lrip), acc));
  } else {
    return xavAmirLripKill(tail(lrip), wm, acc);
  }
}

/**
 * Advance same-block lea-rip provenance across `ins`: drop every register `ins` may write (fail-closed superset, all
 * registers on calls and unknown ops), then record `(15 r L)` as `r` holding label L's raw address.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} lrip @returns {readonly unknown[]} */
function xavAmirLripStep(ins, lrip) {
  const wm = xavGprWriteSuperset(ins);
  const kept = (((lrip === null) || (wm === 0n)) ? lrip : xavAmirLripKill(lrip, wm, null));
  if (((head(ins) === 15n) && numberp(nth(1n, ins)) && stringp(nth(2n, ins)))) {
    return cons(cons(nth(1n, ins), nth(2n, ins)), kept);
  } else {
    return kept;
  }
}

/**
 * Previous instruction handed to the static-object tagging rules: when `ins` tags (lea-rm 14 / add-ri 11) a register
 * that still holds a lea-rip raw address from earlier in the block (a scheduler or the Rule-5d move commute may slot
 * independent instructions in between), the synthetic adjacent `(15 r L)`; otherwise the real previous instruction.
 */
/** @param {readonly unknown[]} ins @param {readonly unknown[]} lrip */
function xavAmirLripPrev(ins, prevIns, lrip) {
  if ((lrip === null)) {
    return prevIns;
  } else {
    const op = head(ins);
    const r = ((op === 14n) ? nth(2n, ins) : ((op === 11n) ? nth(1n, ins) : -1n));
    const lbl = ((r < 0n) ? null : xavAmirLripGet(lrip, r));
    if ((lbl === null)) {
      return prevIns;
    } else {
      return [15n, r, lbl];
    }
  }
}

/**
 * Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
 * `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
 */
/** @param {bigint} idx @param {bigint} end @param {XaiInstVec} imap @param {readonly unknown[]} st @param {string} fnName @param {boolean} isJtbl @param {XaiStrIntMap} l2b @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {XaiEdgeList} catchEdges @param {bigint} prevVk @param {bigint} prevAux @param {bigint} prevNfx @param {readonly unknown[]} lrip */
function xavAmirExecBlk(idx, end, imap, st, fnName, metaNgc, isJtbl, l2b, rtTbls, codeLbls, catchEdges, prevIns, prevVk, prevAux, prevNfx, lrip) {
  if ((idx >= end)) {
    return [true, st, catchEdges, null];
  } else if ((al_truthy(xavAmirCatchArenaUnwindP(imap, idx, end)) &&
    al_truthy((() => {
      const rsp = nth(0n, st);
      const fl = nth(2n, st);
      const soffs = nth(7n, st);
      return (
        al_truthy(xavFlagP(fl, 2048n))
          ? (
            al_truthy(xavFlagP(fl, 1n))
              ? (
                al_truthy(xavFlagP(fl, 2n))
                  ? (
                    al_bool((!(al_truthy(xavFlagP(fl, 512n))))) &&
                    (
                      al_bool((rsp <= -16n)) &&
                      (
                        al_bool(((rsp & 7n) === 0n)) &&
                        al_bool((!(al_truthy(xavAmirSoffsOverlapP(mapKeys(soffs), soffs, al_wrap((rsp - 32n)), al_wrap((rsp + 8n)))))))
                      )
                    )
                  )
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    const nst = xavAmirMkSt(nth(0n, st), nth(1n, st), xavFlagClr(nth(2n, st), 29184n), ((nth(3n, st) & 53256n) | 4096n), (nth(4n, st) & 53256n), xavVkClobberMaskLoop(nth(5n, st), 3137n, 0n), nth(6n, st), nth(7n, st), xavAmirPackAux(0n, ((nth(8n, st) >> 16n) & 49160n), 0n), (nth(9n, st) & 62398n), xavFpmDelMask(nth(10n, st), 3137n));
    return [true, nst, catchEdges, null];
  } else if ((al_truthy(xavAmirCatchRetTailP(imap, idx, end)) &&
    al_truthy((() => {
      const rsp = nth(0n, st);
      const fl = nth(2n, st);
      return (
        al_truthy(xavFlagP(fl, 2048n))
          ? (
            al_truthy(xavFlagP(fl, 1n))
              ? (
                al_truthy(xavFlagP(fl, 2n))
                  ? (
                    al_bool((!(al_truthy(xavFlagP(fl, 512n))))) &&
                    (al_bool((rsp <= 0n)) && al_bool(((rsp & 7n) === 0n)))
                  )
                  : null
              )
              : null
          )
          : null
      );
    })()))) {
    return [true, st, catchEdges, null];
  } else {
    const ins = al_at(imap, idx);
    const isLast = al_bool((idx === al_wrap((end - 1n))));
    const curVk = nth(5n, st);
    const curAux = nth(8n, st);
    const curNfx = nth(9n, st);
    const [ok, nst, err] = xavAmirStepInst(ins, xavAmirLripPrev(ins, prevIns, lrip), prevVk, prevAux, prevNfx, st, fnName, idx, metaNgc, (al_truthy(isLast) ? isJtbl : null), l2b, rtTbls, codeLbls);
    if ((ok === null)) {
      return [null, st, catchEdges, err];
    } else {
      const ce2 = (
        ((head(ins) === 15n) && l2b.has(xavLblKey(nth(2n, ins))))
          ? (() => {
            const hblk = l2b.get(xavLblKey(nth(2n, ins)));
            const hvk = xavVkSet(xavVkClobberMaskLoop(nth(5n, nst), 4038n, 0n), 0n, 1n);
            const hst = xavAmirMkSt(nth(0n, nst), nth(1n, nst), xavFlagSet(xavFlagClr(nth(2n, nst), 14848n), 16384n), 4096n, 0n, hvk, xavRslotsDropFx(nth(6n, nst)), nth(7n, nst), xavAmirPackAux(0n, ((nth(8n, nst) >> 16n) & 49160n), 0n), (nth(9n, nst) & 53256n), xavFpmDelMask(nth(10n, nst), 4039n));
            return cons(cons(hblk, hst), catchEdges);
          })()
          : catchEdges
      );
      return xavAmirExecBlk(al_wrap((idx + 1n)), end, imap, nst, fnName, metaNgc, isJtbl, l2b, rtTbls, codeLbls, ce2, ins, curVk, curAux, curNfx, xavAmirLripStep(ins, lrip));
    }
  }
}

/** Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist. */
/** @param {XaiEdgeList} edges @param {XaiStateMap} inStates @param {XaiIntList} wl @param {string} fnName */
function xavAmirPropEdges(edges, inStates, wl, fnName) {
  if ((edges === null)) {
    return [true, inStates, wl, null];
  } else {
    const e = head(edges);
    const tgt = head(e);
    const st = tail(e);
    if ((!inStates.has(tgt))) {
      return xavAmirPropEdges(tail(edges), mapPut(inStates, tgt, st), cons(tgt, wl), fnName);
    } else {
      const [ok, mrg] = xavAmirStMerge(inStates.get(tgt), st, fnName, tgt);
      if ((ok === null)) {
        return [null, inStates, wl, mrg];
      } else if (al_truthy(xavAmirStEqP(inStates.get(tgt), mrg))) {
        return xavAmirPropEdges(tail(edges), inStates, wl, fnName);
      } else {
        return xavAmirPropEdges(tail(edges), mapPut(inStates, tgt, mrg), cons(tgt, wl), fnName);
      }
    }
  }
}

/**
 * Recognize AIR switch jump-table dispatch:
 *   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
 * Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
 */
/** @param {XaiInstVec} imap @param {bigint} startIdx @param {bigint} curIdx @param {bigint} dstReg @param {bigint} rem */
function xavAmirJtblFindMov(imap, startIdx, curIdx, dstReg, rem) {
  if (((curIdx < startIdx) || (rem < 0n))) {
    return null;
  } else {
    const ins = al_at(imap, curIdx);
    if (((head(ins) === 44n) && (nth(1n, ins) === dstReg))) {
      if ((curIdx > startIdx)) {
        const i2 = al_at(imap, al_wrap((curIdx - 1n)));
        if (((head(i2) === 15n) &&
          (nth(1n, i2) === nth(2n, ins)) &&
          stringp(nth(2n, i2)) &&
          al_truthy(xavStrStartsWithP(nth(2n, i2), "xjtbl_")))) {
          return nth(2n, i2);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      const [_r, wm, _xr, _xw] = xavAmirRwMasks(ins);
      if ((!((wm & xavBit(dstReg)) === 0n))) {
        return null;
      } else {
        return xavAmirJtblFindMov(imap, startIdx, al_wrap((curIdx - 1n)), dstReg, al_wrap((rem - 1n)));
      }
    }
  }
}

/** Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors. */
/** @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {XaiIntList} acc @returns {XaiIntList} */
function xavAmirCollectXjtaLoop(llist, l2b, acc) {
  if ((llist === null)) {
    return acc;
  } else {
    const lbl = head(llist);
    if ((stringp(lbl) &&
      (al_truthy(xavStrStartsWithP(lbl, "xjta_")) || al_truthy(xavStrStartsWithP(lbl, "xjtd_"))))) {
      return xavAmirCollectXjtaLoop(tail(llist), l2b, cons(l2b.get(xavLblKey(lbl)), acc));
    } else {
      return xavAmirCollectXjtaLoop(tail(llist), l2b, acc);
    }
  }
}

/**
 * Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
 * if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
 */
/** @param {string} tlbl @param {XaiStrIntMap} l2b @param {string} fnName @param {XaiIntSet} bseen @param {XaiIntList} bids @param {XaiStrSet} claimed */
function xavAmirResolveJtblTgts(tgts, tlbl, l2b, fnName, bseen, bids, claimed) {
  if ((tgts === null)) {
    return [true, null, reverse(bids), claimed];
  } else {
    const tgt = head(tgts);
    const k = xavLblKey(tgt);
    if ((!l2b.has(k))) {
      return [null, (fnName + ": jump table " + tlbl + " references unknown local label " + tgt), null, claimed];
    } else {
      const bid = l2b.get(k);
      const claimed1 = mapPut(claimed, k, true);
      if (bseen.has(bid)) {
        return xavAmirResolveJtblTgts(tail(tgts), tlbl, l2b, fnName, bseen, bids, claimed1);
      } else {
        return xavAmirResolveJtblTgts(tail(tgts), tlbl, l2b, fnName, mapPut(bseen, bid, true), cons(bid, bids), claimed1);
      }
    }
  }
}

/**
 * Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
 * 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
 */
/** @param {XaiStrIntMap} l2b @param {string} fnName @param {XaiJtblMap} jmap @param {XaiStrSet} claimed */
function xavAmirBuildJtblMap(jtbls, l2b, fnName, jmap, claimed) {
  if ((jtbls === null)) {
    return [true, null, jmap, claimed];
  } else {
    const jt = head(jtbls);
    const tlbl = head(jt);
    if (jmap.has(tlbl)) {
      return [null, (fnName + ": duplicate jump-table metadata for " + tlbl), jmap, claimed];
    } else {
      const [ok, err, bids, claimed1] = xavAmirResolveJtblTgts(tail(jt), tlbl, l2b, fnName, new Map(), null, claimed);
      if ((ok === null)) {
        return [null, err, jmap, claimed1];
      } else {
        return xavAmirBuildJtblMap(tail(jtbls), l2b, fnName, mapPut(jmap, tlbl, bids), claimed1);
      }
    }
  }
}

/** Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata. */
/** @param {readonly unknown[]} llist @param {XaiStrSet} claimed @param {string} fnName */
function xavAmirCheckUnclaimedJtblLbls(llist, claimed, fnName) {
  if ((llist === null)) {
    return null;
  } else {
    const lbl = head(llist);
    if ((stringp(lbl) &&
      (al_truthy(xavStrStartsWithP(lbl, "xjta_")) || al_truthy(xavStrStartsWithP(lbl, "xjtd_"))) &&
      (!claimed.has(xavLblKey(lbl))))) {
      return (fnName + ": jump-table target label " + lbl + " is unaccounted for in jump-table metadata");
    } else {
      return xavAmirCheckUnclaimedJtblLbls(tail(llist), claimed, fnName);
    }
  }
}

/** Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG. */
/** @param {XaiStrList} keys @param {XaiStrSet} seenJtbls @param {string} fnName */
function xavAmirCheckUnreachedJtbls(keys, seenJtbls, fnName) {
  if ((keys === null)) {
    return null;
  } else if ((!seenJtbls.has(head(keys)))) {
    return (fnName + ": jump table " + head(keys) + " in metadata is never reached by any verified dispatch");
  } else {
    return xavAmirCheckUnreachedJtbls(tail(keys), seenJtbls, fnName);
  }
}

/**
 * Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
 * verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
 * `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
 */
/** @param {bigint} b @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap */
function xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap) {
  const br = bmap.get(b);
  const s = nth(0n, br);
  const e = nth(1n, br);
  const lastIdx = al_wrap((e - 1n));
  const ins = al_at(imap, lastIdx);
  const op = head(ins);
  if ((op === 60n)) {
    const tlbl = xavAmirJtblFindMov(imap, s, al_wrap((lastIdx - 1n)), nth(1n, ins), 3n);
    if ((!(tlbl === null))) {
      if (al_truthy(hasJtblMeta)) {
        if ((!jtblMap.has(tlbl))) {
          return [null, null, (fnName + "@" + al_str(lastIdx) + ": jump-table dispatch " + tlbl + " missing from jump-table metadata"), null];
        } else {
          const js = jtblMap.get(tlbl);
          if ((js === null)) {
            return [null, null, (fnName + "@" + al_str(lastIdx) + ": empty jump-table target list for " + tlbl), null];
          } else {
            return [js, true, null, tlbl];
          }
        }
      } else {
        const js = xavAmirCollectXjtaLoop(llist, l2b, null);
        if ((js === null)) {
          return [null, null, null, null];
        } else {
          return [js, true, null, null];
        }
      }
    } else {
      const [succs, isJtbl, fallErr] = xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName);
      return [succs, isJtbl, fallErr, null];
    }
  } else {
    const [succs, isJtbl, fallErr] = xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName);
    return [succs, isJtbl, fallErr, null];
  }
}

/**
 * Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
 * slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
 * / `mv-marker-ok` (4096) along `fall-blk`.
 */
/** @param {XaiIntList} succs @param {readonly unknown[]} st @param {bigint} fallBlk @param {bigint} fxBlk @param {bigint} fxMask @param {bigint} zBlk @param {bigint} zMask @param {boolean} catchFallP @param {boolean} mvFallP @param {XaiEdgeList} acc @returns {XaiEdgeList} */
function xavAmirMakeEdgesFx(succs, st, fallBlk, fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, acc) {
  if ((succs === null)) {
    return acc;
  } else {
    const sb = head(succs);
    const doFx1 = (al_bool((!(fxMask === 0n))) && al_bool((sb === fxBlk)));
    const doZ = (al_bool((!al_truthy(doFx1))) && (al_bool((!(zMask === 0n))) && al_bool((sb === zBlk))));
    const doFx = (al_truthy(doFx1) ? doFx1 : doZ);
    const em = (al_truthy(doFx1) ? fxMask : (al_truthy(doZ) ? zMask : 0n));
    const doCp = (al_truthy(catchFallP) ? al_bool((sb === fallBlk)) : null);
    const doMv = (al_truthy(mvFallP) ? al_bool((sb === fallBlk)) : null);
    const est = (
      (al_truthy(doFx) || al_truthy(doCp) || al_truthy(doMv))
        ? (() => {
          const fl0 = nth(2n, st);
          const fl1 = (al_truthy(doCp) ? xavFlagSet(fl0, 2048n) : fl0);
          const nfl = (al_truthy(doMv) ? xavFlagSet(fl1, 4096n) : fl1);
          const aux = nth(8n, st);
          const fvm = (al_truthy(doFx) ? xavFxVkMask(em, st) : 0n);
          const nfxm = ((fvm ^ 65535n) & 65535n);
          const naux = (
            al_truthy(doFx)
              ? xavAmirPackAux((aux & 65535n), (((aux >> 16n) & 65535n) | fvm), (((aux >> 32n) & 65535n) & nfxm))
              : aux
          );
          const nnfx = (al_truthy(doFx) ? (nth(9n, st) & nfxm) : nth(9n, st));
          const nvk = (al_truthy(doFx) ? xavVkFxMaskLoop(nth(5n, st), fvm, 0n) : nth(5n, st));
          const rtag = (
            (al_truthy(doFx1) && (!(fvm === 0n)) && (!(fxSlot === null)))
              ? (nth(6n, st)).get(fxSlot)
              : true
          );
          const nrs = (
            (al_truthy(doFx1) &&
              (!(fvm === 0n)) &&
              (!(fxSlot === null)) &&
              al_truthy(xavFlagP(fl0, 1n)) &&
              ((rtag === null) || al_eq(rtag, sym("nfx")) || al_eq(rtag, sym("fx"))))
              ? mapPut(nth(6n, st), fxSlot, sym("fx"))
              : nth(6n, st)
          );
          return xavAmirMkSt(nth(0n, st), nth(1n, st), nfl, nth(3n, st), nth(4n, st), nvk, nrs, nth(7n, st), naux, nnfx, nth(10n, st));
        })()
        : st
    );
    return xavAmirMakeEdgesFx(tail(succs), st, fallBlk, fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, cons(cons(sb, est), acc));
  }
}

/** Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges. */
/** @param {XaiIntList} wl @param {bigint} nb @param {XaiIntListMap} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {XaiStateMap} inStates @param {string} fnName @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {boolean} hasJtblMeta @param {XaiJtblMap} jtblMap @param {XaiStrSet} seenJtbls @param {bigint} steps @param {ReadonlyMap<unknown, unknown>} eqM */
function xavAmirWlLoop(wl, nb, bmap, imap, llist, l2b, inStates, fnName, metaNgc, rtTbls, codeLbls, hasJtblMeta, jtblMap, seenJtbls, steps, eqM) {
  if ((wl === null)) {
    if (al_truthy(hasJtblMeta)) {
      const uerr = xavAmirCheckUnreachedJtbls(mapKeys(jtblMap), seenJtbls, fnName);
      if ((uerr === null)) {
        return [true, "OK"];
      } else {
        return [null, uerr];
      }
    } else {
      return [true, "OK"];
    }
  } else if ((steps <= 0n)) {
    return [null, (fnName + ": AIR MIR CFG verifier exceeded iteration bound")];
  } else {
    const b = head(wl);
    const rem = tail(wl);
    const br = bmap.get(b);
    const s = nth(0n, br);
    const e = nth(1n, br);
    const [succs, isJtbl, fallErr, dispTlbl] = xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtblMeta, jtblMap);
    if ((!(fallErr === null))) {
      return [null, fallErr];
    } else {
      const seen2 = ((dispTlbl === null) ? seenJtbls : mapPut(seenJtbls, dispTlbl, true));
      const [okB, outSt, cedges, errB] = xavAmirExecBlk(s, e, imap, inStates.get(b), fnName, metaNgc, isJtbl, l2b, rtTbls, codeLbls, null, null, 0n, 0n, 0n, null);
      if ((okB === null)) {
        return [null, errB];
      } else {
        const [fxBlk, fxMask, zBlk, zMask] = (() => {
  const pre = eqM.get(b);
  const [gb, gm] = xavFxGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? head(pre) : null));
  if ((gb >= 0n)) {
    return [gb, gm, -1n, 0n];
  } else {
    const [ib, im] = xavImplGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? tail(pre) : null));
    const [zb, zm] = xavZeroGuardEdge(imap, s, e, l2b, al_wrap((b + 1n)), (pairp(pre) ? head(pre) : null));
    if ((ib >= 0n)) {
      return [ib, im, zb, zm];
    } else {
      return [zb, zm, -1n, 0n];
    }
  }
})();
        const catchFallP = xavAmirFallthroughCatchPtrP(imap, s, e);
        const mvFallP = xavAmirFallthroughMvMarkerP(imap, s, e, l2b, al_wrap((b + 1n)));
        const fxSlot = ((fxBlk < 0n) ? null : xavFxGuardSlot(imap, s, e));
        const allEdges = xavAppendFast(xavAmirMakeEdgesFx(succs, outSt, al_wrap((b + 1n)), fxBlk, fxMask, fxSlot, zBlk, zMask, catchFallP, mvFallP, null), cedges);
        const [okP, is2, wl2, errP] = xavAmirPropEdges(allEdges, inStates, rem, fnName);
        if ((okP === null)) {
          return [null, errP];
        } else {
          return xavAmirWlLoop(wl2, nb, bmap, imap, llist, l2b, is2, fnName, metaNgc, rtTbls, codeLbls, hasJtblMeta, jtblMap, seen2, al_wrap((steps - 1n)), eqM);
        }
      }
    }
  }
}

/**
 * Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
 * or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
 */
/** @param {readonly unknown[]} insts @returns {boolean} */
function xavAmirHasGuardP(insts, minFrame) {
  if ((insts === null)) {
    return null;
  } else if ((pairp(tail(insts)) &&
    pairp(tail(tail(insts))) &&
    al_equal(head(insts), [70n, 11n, 504n]) &&
    (((minFrame <= 4096n) &&
        al_equal(nth(1n, insts), [22n, 4n, 11n]) &&
        al_equal(nth(2n, insts), [5n, "be", "rt_sb_stack_err"])) ||
      (al_equal(nth(1n, insts), [28n, 11n, 11n]) &&
        pairp(nth(2n, insts)) &&
        al_equal(head(nth(2n, insts)), 5n) &&
        al_equal(nth(1n, nth(2n, insts)), "e") &&
        pairp(tail(tail(tail(insts)))) &&
        al_truthy((() => {
          const lok = nth(2n, nth(2n, insts));
          const r3 = tail(tail(tail(insts)));
          return (
            (al_equal(head(r3), [7n, "rt_sb_stack_err"]) &&
              pairp(tail(r3)) &&
              al_equal(nth(1n, r3), [0n, lok]))
              ? true
              : (
                pairp(tail(r3))
                  ? (
                    pairp(tail(tail(r3)))
                      ? (
                        pairp(tail(tail(tail(r3))))
                          ? (
                            pairp(tail(tail(tail(tail(r3)))))
                              ? (
                                pairp(head(r3))
                                  ? (
                                    al_equal(head(head(r3)), 11n)
                                      ? (
                                        al_equal(nth(1n, head(r3)), 11n)
                                          ? (
                                            al_truthy((() => {
                                              const imm = nth(2n, head(r3));
                                              return (
                                                numberp(imm) &&
                                                (al_bool((!f64p(imm))) && (al_bool((imm > 4096n)) && al_bool((imm >= minFrame))))
                                              );
                                            })())
                                              ? (
                                                al_equal(nth(1n, r3), [5n, "b", "rt_sb_stack_err"]) &&
                                                (
                                                  al_equal(nth(2n, r3), [22n, 4n, 11n]) &&
                                                  (al_equal(nth(3n, r3), [5n, "be", "rt_sb_stack_err"]) && al_equal(nth(4n, r3), [0n, lok]))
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
                  )
                  : null
              )
          );
        })()))))) {
    return true;
  } else {
    return xavAmirHasGuardP(tail(insts), minFrame);
  }
}

/** Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls]) */
/** @param {XaiStrSet} fnEntries @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls */
function xavAmirVerifyFn(fent, fnEntries, rtTbls, codeLbls) {
  const flen = (pairp(fent) ? xavListLen(fent) : -1n);
  if ((!((flen === 5n) || (flen === 6n)))) {
    return [null, "malformed AIR MIR function entry", 0n];
  } else {
    const fnName = al_str(nth(0n, fent));
    const metaNgc = nth(1n, fent);
    const totBytes = nth(2n, fent);
    const noguardP = nth(3n, fent);
    const insts = nth(4n, fent);
    const hasJtblMeta = al_bool((flen === 6n));
    const reqFrame = ((numberp(totBytes) && (!f64p(totBytes)) && (totBytes > 0n)) ? (totBytes + 16n) : 0n);
    if (((insts === null) ||
      (xavListLen(insts) < 1n) ||
      (!pairp(head(insts))) ||
      (!(al_equal(head(head(insts)), 0n))))) {
      return [null, (fnName + ": AIR MIR function must start with (0 fn-lbl)"), 0n];
    } else if (((noguardP === null) && (!(al_truthy(xavAmirHasGuardP(insts, reqFrame)))))) {
      return [null, (fnName + ": missing entry stack guard (gs:[504])"), 0n];
    } else {
      const localLbls = xavCollectLabelsLoop(insts, new Map());
      const berr = xavAmirCheckBoundsLoop(insts, 0n, fnName, localLbls, fnEntries);
      if ((!(berr === null))) {
        return [null, berr, 0n];
      } else {
        const idxRes = xavIndexFn(insts);
        const n = nth(0n, idxRes);
        const imap = nth(1n, idxRes);
        const l2i = nth(2n, idxRes);
        const llist = nth(3n, idxRes);
        const bstarts = nth(4n, idxRes);
        const blkRes = xavBuildBlocksLoop(0n, n, bstarts, 0n, 0n, new Map(), new Map());
        const nb = nth(0n, blkRes);
        const bmap = nth(1n, blkRes);
        const i2b = nth(2n, blkRes);
        const l2b = xavMapLblsToBlks(mapKeys(l2i), l2i, i2b, new Map());
        const in0 = mapPut(new Map(), 0n, xavAmirEntrySt());
        if (al_truthy(hasJtblMeta)) {
          const [jok, jerr, jtblMap, claimed] = xavAmirBuildJtblMap(nth(5n, fent), l2b, fnName, new Map(), new Map());
          if ((jok === null)) {
            return [null, jerr, n];
          } else {
            const cerr = xavAmirCheckUnclaimedJtblLbls(llist, claimed, fnName);
            if ((!(cerr === null))) {
              return [null, cerr, n];
            } else {
              const [ok, msg] = xavAmirWlLoop([0n], nb, bmap, imap, llist, l2b, in0, fnName, metaNgc, rtTbls, codeLbls, true, jtblMap, new Map(), 40000n, xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, true, jtblMap));
              if (al_truthy(ok)) {
                return [true, "OK", n];
              } else {
                return [null, msg, n];
              }
            }
          }
        } else {
          const [ok, msg] = xavAmirWlLoop([0n], nb, bmap, imap, llist, l2b, in0, fnName, metaNgc, rtTbls, codeLbls, null, new Map(), new Map(), 40000n, xavAmirCopyEq(n, nb, bmap, imap, llist, l2b, fnName, null, new Map()));
          if (al_truthy(ok)) {
            return [true, "OK", n];
          } else {
            return [null, msg, n];
          }
        }
      }
    }
  }
}

/** Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated. */
/** @param {readonly unknown[]} fents @param {XaiStrSet} m @returns {XaiStrSet} */
function xavAmirCollectEntries(fents, m) {
  if ((fents === null)) {
    return m;
  } else {
    const fe = head(fents);
    const nm = (pairp(fe) ? al_str(nth(0n, fe)) : null);
    return xavAmirCollectEntries(tail(fents), ((nm === null) ? m : mapPut(m, xavLblKey(nm), true)));
  }
}

/** Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts. */
/** @param {readonly unknown[]} fents @param {XaiStrSet} fnEntries @param {readonly unknown[]} rtTbls @param {XaiStrSet} codeLbls @param {bigint} nf @param {bigint} ni */
function xavAmirVerifyFnsLoop(fents, fnEntries, rtTbls, codeLbls, nf, ni) {
  if ((fents === null)) {
    return [true, "OK", nf, ni];
  } else {
    const [ok, msg, cnt] = xavAmirVerifyFn(head(fents), fnEntries, rtTbls, codeLbls);
    if ((ok === null)) {
      return [null, msg, nf, ni];
    } else {
      return xavAmirVerifyFnsLoop(tail(fents), fnEntries, rtTbls, codeLbls, al_wrap((nf + 1n)), al_wrap((ni + cnt)));
    }
  }
}

/**
 * Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
 * AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
 * non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
 */
/** @param {bigint} idx @param {string} what @param {bigint} maxOp */
function xavIrShapeErr(insts, idx, what, maxOp) {
  if ((insts === null)) {
    return null;
  } else if ((!pairp(insts))) {
    return (what + ": instruction stream is not a proper list");
  } else if (al_truthy((() => {
    const ins = head(insts);
    return al_bool((!(pairp(ins) &&
      (xavListLen(ins) > 0n) &&
      numberp(head(ins)) &&
      (head(ins) >= 0n) &&
      (head(ins) <= maxOp))));
  })())) {
    return (what + "@" + al_str(idx) + ": malformed IR instruction (expected a proper list headed by an opcode 0.." + al_str(maxOp) + "): " + al_str(head(insts)));
  } else {
    return xavIrShapeErr(tail(insts), al_wrap((idx + 1n)), what, maxOp);
  }
}

/** True when `xs` is a proper list of label strings. */
/** @returns {boolean} */
function xavAmirJtblStrsOkP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((!stringp(head(xs)))) {
    return null;
  } else {
    return xavAmirJtblStrsOkP(tail(xs));
  }
}

/**
 * Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
 * `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
 */
/** @param {string} fnName */
function xavAmirJtblsShapeErr(jtbls, fnName) {
  if ((jtbls === null)) {
    return null;
  } else if ((!pairp(jtbls))) {
    return (fnName + ": malformed AIR MIR jump-table metadata (expected proper list)");
  } else {
    const jt = head(jtbls);
    if ((pairp(jt) &&
      (xavListLen(jt) >= 2n) &&
      stringp(head(jt)) &&
      al_truthy(xavStrStartsWithP(head(jt), "xjtbl_")) &&
      al_truthy(xavAmirJtblStrsOkP(tail(jt))))) {
      return xavAmirJtblsShapeErr(tail(jtbls), fnName);
    } else {
      return (fnName + ": malformed AIR MIR jump-table entry: " + al_str(jt));
    }
  }
}

/**
 * AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
 * nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
 * instruction (opcodes in 0..179), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
 */
function xavAmirShapeErr(fents) {
  if ((!pairp(fents))) {
    return null;
  } else {
    const fe = head(fents);
    const flen = (pairp(fe) ? xavListLen(fe) : -1n);
    const okEnt = (al_bool((flen === 5n)) || al_bool((flen === 6n)));
    const ngc = (al_truthy(okEnt) ? nth(1n, fe) : 0n);
    const e = ((!al_truthy(okEnt)) ? null : ((!(numberp(ngc) && (ngc >= 0n) && (ngc <= 2147483647n))) ? (al_str(nth(0n, fe)) + ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): " + al_str(ngc)) : (() => {
      const ie = xavIrShapeErr(nth(4n, fe), 0n, al_str(nth(0n, fe)), 179n);
      if ((!(ie === null))) {
        return ie;
      } else if ((flen === 6n)) {
        return xavAmirJtblsShapeErr(nth(5n, fe), al_str(nth(0n, fe)));
      } else {
        return null;
      }
    })()));
    if ((e === null)) {
      return xavAmirShapeErr(tail(fents));
    } else {
      return e;
    }
  }
}

/**
 * Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
 * diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
 */
function xavAmirDumpShapeErr(form) {
  if ((!(xavListLen(form) === 5n))) {
    return "malformed xa-air-mir-dump (expected 5 elements)";
  } else if (((nth(2n, form) === null) && (nth(3n, form) === null) && (nth(4n, form) === null))) {
    return "empty xa-air-mir-dump (no AIR or MIR input)";
  } else {
    const e = xavAmirShapeErr(nth(4n, form));
    if ((e === null)) {
      return null;
    } else {
      return ("[" + al_str(nth(1n, form)) + " MIR] " + e);
    }
  }
}

/** Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables. */
/** @param {readonly unknown[]} rtTbls */
function xavVerifyAirFormRt(form, rtTbls) {
  if ((!pairp(form))) {
    return [null, "AIR dump root must be a list", 0n, 0n, 0n];
  } else if (al_equal(xavAirId(head(form)), "air-module")) {
    const [ok, msg, nf] = xavAirVerifyMod(form);
    return [ok, msg, nf, 0n, 0n];
  } else if (al_equal(xavAirId(head(form)), "xa-air-mir-dump")) {
    const serr = xavAmirDumpShapeErr(form);
    if ((!(serr === null))) {
      return [null, serr, 0n, 0n, 0n];
    } else {
      const mode = nth(1n, form);
      const hmod = nth(2n, form);
      const lmod = nth(3n, form);
      const mirFns = nth(4n, form);
      const [okH, msgH, nfH] = ((hmod === null) ? [true, "OK", 0n] : xavAirVerifyModOpts(hmod, al_bool((mirFns === null))));
      if ((okH === null)) {
        return [null, ("[" + al_str(mode) + " AIR-H] " + msgH), 0n, 0n, 0n];
      } else {
        const [okL, msgL, nfL] = ((lmod === null) ? [true, "OK", 0n] : xavAirVerifyModOpts(lmod, al_bool((mirFns === null))));
        if ((okL === null)) {
          return [null, ("[" + al_str(mode) + " AIR-L] " + msgL), nfH, 0n, 0n];
        } else if (((!(mirFns === null)) && (xavListLen(mirFns) < 0n))) {
          return [null, ("[" + al_str(mode) + " MIR] malformed mir-fns list (dotted tail)"), al_wrap((nfH + nfL)), 0n, 0n];
        } else {
          const fnEntries = xavAmirCollectEntries(mirFns, new Map());
          const codeLbls = xavAmirCollectCodeLbls(mirFns, new Map());
          const [okM, msgM, mFns, mInsts] = (
  (mirFns === null)
    ? [true, "OK", 0n, 0n]
    : xavAmirVerifyFnsLoop(mirFns, fnEntries, rtTbls, codeLbls, 0n, 0n)
);
          if ((okM === null)) {
            return [null, ("[" + al_str(mode) + " MIR] " + msgM), al_wrap((nfH + nfL)), mFns, mInsts];
          } else {
            return [true, "OK", al_wrap((nfH + nfL)), mFns, mInsts];
          }
        }
      }
    }
  } else {
    return [null, ("unknown AIR dump head: " + al_str(head(form))), 0n, 0n, 0n];
  }
}

/**
 * Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
 * runtime tables (trailing forms are rejected rather than silently left unverified).
 */
/** @param {string} airPath @param {readonly unknown[]} rtTbls @caps (!fs-ro !try) @returns {[boolean, string, bigint, bigint, bigint]} */
function xavVerifyAirFileRt(airPath, rtTbls) {
  if ((!al_truthy(xavFileExistsP(airPath)))) {
    return [null, ("AIR file not found: " + airPath), 0n, 0n, 0n];
  } else {
    const rf = xaTry(
      (() => {
        return readFile(airPath);
      })
    );
    if ((!(vecp(rf) && al_eq(al_at(rf, 0n), sym("ok"))))) {
      return [null, ("AIR parse error in " + airPath + ": " + al_str(al_at(rf, 1n))), 0n, 0n, 0n];
    } else {
      const pr = xaTry(
        (() => {
          return parseLisp(al_at(rf, 1n));
        })
      );
      if ((!(vecp(pr) && al_eq(al_at(pr, 0n), sym("ok"))))) {
        return [null, ("AIR parse error in " + airPath + ": " + al_str(al_at(pr, 1n))), 0n, 0n, 0n];
      } else {
        const forms = al_at(pr, 1n);
        if ((forms === null)) {
          return [null, ("empty AIR file: " + airPath), 0n, 0n, 0n];
        } else if ((!(tail(forms) === null))) {
          return [null, ("unexpected top-level forms after the AIR dump in " + airPath), 0n, 0n, 0n];
        } else {
          return xavVerifyAirFormRt(head(forms), rtTbls);
        }
      }
    }
  }
}

/** Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR. */
/** @param {string} airPath @caps (!fs-ro !try) @returns {[boolean, string, bigint, bigint, bigint]} */
function xavVerifyAirFile(airPath) {
  return xavVerifyAirFileRt(airPath, xavMakeRtTables());
}

/**
 * Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
 * runtime tables, like xav-verify-lisp-air-rt.
 */
/** @param {string} comp @param {string} lispPath @param {string} td @param {string} tag @param {readonly unknown[]} rtTbls @caps (!fs-ro !exec !try) */
function xavVerifyLispAirO2Rt(comp, lispPath, td, tag, rtTbls) {
  const ap = xavPathJoin(td, (tag + ".airdump"));
  const [okD, msgD] = xavRunCmd([comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", lispPath, "--arg", ap], ("dump-air-o2 " + tag));
  if ((okD === null)) {
    return [null, msgD, 0n, 0n, 0n];
  } else {
    return xavVerifyAirFileRt(ap, rtTbls);
  }
}

/** Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables. */
/** @param {string} comp @param {string} lispPath @param {string} td @param {string} tag @param {boolean} m4bP @param {readonly unknown[]} rtTbls @caps (!fs-ro !exec !try) */
function xavVerifyLispAirRt(comp, lispPath, td, tag, m4bP, rtTbls) {
  const ap = xavPathJoin(td, (tag + ".airdump"));
  const fnName = (al_truthy(m4bP) ? "xa-dump-air-m4b-mir-to" : "xa-dump-air-mir-to");
  const [okD, msgD] = xavRunCmd([comp, "--call", fnName, "--aln-file-arg", lispPath, "--arg", ap], ("dump-air " + tag));
  if ((okD === null)) {
    return [null, msgD, 0n, 0n, 0n];
  } else {
    return xavVerifyAirFileRt(ap, rtTbls);
  }
}

/** Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts))) */
// macro
function xavAmirNeg(name, fnLbl, metaNgc, noguard, ...insts) {
  return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "neg", null, null, [sym("list"), [sym("list"), fnLbl, metaNgc, 80n, noguard, [sym("list"), ...insts]]]]];
}

/** Helper for AIR negative MIR cases carrying explicit 6th-element jump-table target metadata. */
// macro
function xavAmirNegJtbl(name, fnLbl, metaNgc, noguard, jtbls, ...insts) {
  return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "neg", null, null, [sym("list"), [sym("list"), fnLbl, metaNgc, 80n, noguard, [sym("list"), ...insts], jtbls]]]];
}

/** Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases. */
function xavAirNegativeTests() {
  return [
    cons(
      "air-neg-missing-term",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-mid-block-term",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("ret"), sym("x")],
            [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]],
            [sym("ret"), sym("x")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-bad-jump-target",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("block"), sym("entry"), [[sym("x"), sym("val")]], [sym("jump"), sym("nonexistent_blk")]]
        ]
      ]
    ),
    cons(
      "air-neg-bad-br-target",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1n], [sym("i"), 1n]]],
            [sym("br"), sym("c"), sym("ok_blk"), sym("missing_else")]
          ],
          [sym("block"), sym("ok_blk"), null, [sym("ret"), sym("x")]]
        ]
      ]
    ),
    cons(
      "air-neg-bad-block-arity",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("jump"), sym("join"), sym("x"), sym("x")]
          ],
          [sym("block"), sym("join"), [[sym("y"), sym("val")]], [sym("ret"), sym("y")]]
        ]
      ]
    ),
    cons(
      "air-neg-dup-ssa-def",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("v0"), sym("i64")], [sym("l.val.bits"), sym("x")]],
            [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("v0"), [sym("i"), 1n]]],
            [sym("ret"), sym("x")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-undef-ssa-use",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("v0"), sym("i64")], [sym("l.add"), sym("ghost_var"), [sym("i"), 1n]]],
            [sym("ret"), sym("x")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-non-dom-use",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("c"), sym("b1")], [sym("l.eq"), [sym("i"), 1n], [sym("i"), 1n]]],
            [sym("br"), sym("c"), sym("left"), sym("right")]
          ],
          [
            sym("block"),
            sym("left"),
            null,
            [sym("="), [sym("lv"), sym("i64")], [sym("l.val.bits"), sym("x")]],
            [sym("jump"), sym("merge")]
          ],
          [sym("block"), sym("right"), null, [sym("jump"), sym("merge")]],
          [
            sym("block"),
            sym("merge"),
            null,
            [sym("="), [sym("bad"), sym("i64")], [sym("l.add"), sym("lv"), [sym("i"), 1n]]],
            [sym("ret"), sym("x")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-p1-ptr-across-safepoint",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
            [
              sym("="),
              [sym("r"), sym("val")],
              [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
            ],
            [
              sym("="),
              [sym("w"), sym("i64")],
              [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0n]]
            ],
            [sym("ret"), sym("r")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-p1-untagged-alloc",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("p"), sym("ptr")], [sym("l.alloc"), [sym("i"), 24n], [sym("i"), 0n]]],
            [
              sym("="),
              [sym("r"), sym("val")],
              [sym("call.rt"), [sym("sym"), sym("rt_b_cons")], sym("x"), sym("x")]
            ],
            [sym("ret"), sym("r")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-p1-ptr-passed-to-call",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
            [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]],
            [sym("ret"), sym("r")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-p1-ptr-tailcall",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
            [sym("tailcall.rt"), [sym("sym"), sym("rt_b_print")], sym("p")]
          ]
        ]
      ]
    ),
    cons(
      "air-neg-p1-lying-callee-attrs",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("g"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("c"), sym("val")], [sym("h.cons"), sym("x"), sym("x")]],
            [sym("ret"), sym("c")]
          ]
        ],
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("="), [sym("p"), sym("ptr")], [sym("l.addr"), sym("x")]],
            [sym("="), [sym("r"), sym("val")], [sym("call"), [sym("sym"), sym("g")], sym("x")]],
            [
              sym("="),
              [sym("w"), sym("i64")],
              [sym("l.load"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 0n]]
            ],
            [sym("ret"), sym("r")]
          ]
        ]
      ]
    ),
    xavAmirNeg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0n, true, [0n, "xfn_aneg12"], [4n, 0n, 8n]),
    xavAmirNeg("air-mir-neg-bad-jmp-target", "xfn_aneg13", 0n, true, [0n, "xfn_aneg13"], [7n, 9999n], [21n]),
    xavAmirNeg("air-mir-neg-missing-guard", "xfn_aneg14", 0n, null, [0n, "xfn_aneg14"], [4n, 0n, 8n], [21n]),
    xavAmirNeg("air-mir-neg-stack-merge", "xfn_aneg15", 0n, true, [0n, "xfn_aneg15"], [10n, 7n, 0n], [5n, "e", 1n], [18n, 0n], [0n, 1n], [21n]),
    xavAmirNeg("air-mir-neg-r1-raw-gc-slot", "xfn_aneg16", 2n, true, [0n, "xfn_aneg16"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [92n, 0n, 7n], [93n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r1-raw-root-reg", "xfn_aneg17", 1n, true, [0n, "xfn_aneg17"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [18n, 3n], [12n, 4n, 64n], [140n, "e", 3n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r2-float-in-gc", "xfn_aneg18", 2n, true, [0n, "xfn_aneg18"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [92n, 0n, 7n], [96n, 5n, -24n, 0n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r3-dirty-rbx", "xfn_aneg19", 1n, true, [0n, "xfn_aneg19"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [18n, 3n], [12n, 4n, 64n], [4n, 3n, 16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r3-write-retaddr", "xfn_aneg20", 1n, true, [0n, "xfn_aneg20"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [18n, 3n], [12n, 4n, 64n], [4n, 0n, 0n], [3n, 5n, 8n, 0n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r4-unframed-gc", "xfn_aneg21", 0n, true, [0n, "xfn_aneg21"], [12n, 4n, 8n], [9n, "rt_b_cons"], [11n, 4n, 8n], [21n]),
    xavAmirNeg("air-mir-neg-r4-nslots-oob", "xfn_aneg22", 40n, true, [0n, "xfn_aneg22"], [18n, 5n], [1n, 5n, 4n], [20n, 40n], [18n, 3n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-launder-shr8-sub8", "xfn_aneg23", 2n, true, [0n, "xfn_aneg23"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 7n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-launder-nil-imul", "xfn_aneg24", 2n, true, [0n, "xfn_aneg24"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [4n, 11n, 2n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-launder-or-fx-nil", "xfn_aneg24b", 2n, true, [0n, "xfn_aneg24b"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 8n], [4n, 1n, 7n], [25n, 0n, 1n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-launder-lea-fx-disp", "xfn_aneg24c", 2n, true, [0n, "xfn_aneg24c"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 8n], [14n, 0n, 0n, 3n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-jtbl-clobber-spoof", "xfn_aneg25", 1n, true, [0n, "xfn_aneg25"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [18n, 3n], [12n, 4n, 64n], [15n, 11n, "xjtbl_0"], [44n, 11n, 11n, 0n], [4n, 11n, 12345n], [60n, 11n], [0n, "xjta_0"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-self-fallthrough", "xfn_aneg26", 2n, true, [0n, "xfn_aneg26"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [1n, 11n, 0n], [31n, 11n, 7n], [28n, 11n, 11n], [5n, "ne", 1n], [0n, 1n], [4n, 11n, 2n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r1-atomic-gc-slot", "xfn_aneg27", 2n, true, [0n, "xfn_aneg27"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 1n], [72n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-hdr-mask-rbp-launder", "xfn_aneg28", 2n, true, [0n, "xfn_aneg28"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 5n, -1n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-nongc-call-clobbers-r12b", "xfn_aneg29", 2n, true, [0n, "xfn_aneg29"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [14n, 10n, 12n, 16n], [9n, "rt_b_equal"], [1n, 12n, 10n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-nongc-call-clobbers-amask", "xfn_aneg30", 2n, true, [0n, "xfn_aneg30"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 10n, 12n], [9n, "rt_b_equal"], [11n, 10n, 1n], [3n, 5n, -24n, 10n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-call-clobbered-rcx-gc-slot", "xfn_aneg31", 2n, true, [0n, "xfn_aneg31"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [9n, "rt_b_cons"], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32", 2n, true, [0n, "xfn_aneg32"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [14n, 10n, 12n, -4096n], [14n, 12n, 10n, 8n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33", 2n, true, [0n, "xfn_aneg33"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [11n, 4n, 88n], [20n, 999999n], [12n, 4n, 80n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r5-9-corrupt-gc-ptr", "xfn_aneg34", 2n, true, [0n, "xfn_aneg34"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 0n], [11n, 0n, 1n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r5-9-codeptr-gc", "xfn_aneg35", 2n, true, [0n, "xfn_aneg35"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [15n, 0n, "xfn_aneg35"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36", 1n, true, [0n, "xfn_aneg36"], [18n, 5n], [1n, 5n, 4n], [20n, 1n], [18n, 3n], [12n, 4n, 64n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [11n, 4n, 8n], [18n, 0n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h1-preframe-pop-rbp", "xfn_aneg37", 0n, true, [0n, "xfn_aneg37"], [18n, 5n], [19n, 0n], [18n, 0n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h3-and-ri-tag-forge", "xfn_aneg38", 2n, true, [0n, "xfn_aneg38"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [31n, 0n, 1n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h3-not-r-tag-forge", "xfn_aneg39", 2n, true, [0n, "xfn_aneg39"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 8n], [62n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h3-neg-nil-tag-forge", "xfn_aneg40", 2n, true, [0n, "xfn_aneg40"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [61n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-h3-lea-sib-nil-forge", "xfn_aneg41", 2n, true, [0n, "xfn_aneg41"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [148n, 0n, 0n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rev-m2-xstr-code-lbl", "xfn_aneg42", 2n, true, [0n, "xfn_aneg42"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [0n, "xstr_mir_code"], [15n, 0n, "xstr_mir_code"], [11n, 0n, 2n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-count-covers-uninit", "xfn_aneg43", 4n, true, [0n, "xfn_aneg43"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [142n, 5n, -8n, 4n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-count-covers-stale", "xfn_aneg44", 4n, true, [0n, "xfn_aneg44"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 0n, 8n], [3n, 5n, -40n, 0n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [142n, 5n, -8n, 4n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-count-below-roots", "xfn_aneg45", 4n, true, [0n, "xfn_aneg45"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [142n, 5n, -8n, 2n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-live-slot-uncounted", "xfn_aneg46", 4n, true, [0n, "xfn_aneg46"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-read-never-written", "xfn_aneg47", 4n, true, [0n, "xfn_aneg47"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-merge-raw-in-scanned-slot", "xfn_aneg48", 4n, true, [0n, "xfn_aneg48"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [142n, 5n, -40n, 7n], [10n, 7n, 0n], [5n, "e", 1n], [142n, 5n, -8n, 4n], [0n, 1n], [4n, 0n, 1n], [3n, 5n, -40n, 0n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-staged-outside-window", "xfn_aneg49", 4n, true, [0n, "xfn_aneg49"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [142n, 5n, -40n, 7n], [14n, 6n, 5n, -40n], [4n, 7n, 1n], [9n, "rt_b_list"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-count-above-limit", "xfn_aneg50", 60n, true, [0n, "xfn_aneg50"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 512n], [142n, 5n, -8n, 55n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-stale-movss-launder", "xfn_aneg51", 4n, true, [0n, "xfn_aneg51"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [92n, 0n, 0n], [115n, 5n, -40n, 0n], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-unaligned-movsd-stale", "xfn_aneg52", 5n, true, [0n, "xfn_aneg52"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [3n, 5n, -48n, 0n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [92n, 0n, 0n], [96n, 5n, -44n, 0n], [2n, 0n, 5n, -48n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-partial-gpr-below-window", "xfn_aneg53", 5n, true, [0n, "xfn_aneg53"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 0n, 8n], [3n, 5n, -40n, 0n], [3n, 5n, -48n, 0n], [142n, 5n, -8n, 4n], [4n, 1n, 12345n], [136n, 5n, -48n, 1n], [142n, 5n, -8n, 5n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [4n, 0n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    cons(
      "air-neg-catch-nonhandler",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("h.catch.enter"), [sym("blk"), sym("hnd")]],
            [sym("h.catch.exit")],
            [sym("ret"), sym("x")]
          ],
          [sym("block"), sym("hnd"), [[sym("y"), sym("val")]], [sym("ret"), sym("y")]]
        ]
      ]
    ),
    cons(
      "air-neg-catch-ptr-param",
      [
        sym("air-module"),
        sym("m"),
        [
          sym("func"),
          sym("f"),
          [[sym("x"), sym("val")]],
          sym("->"),
          [sym("val")],
          [
            sym("block"),
            sym("entry"),
            [[sym("x"), sym("val")]],
            [sym("h.catch.enter"), [sym("blk"), sym("hnd")]],
            [sym("h.catch.exit")],
            [sym("ret"), sym("x")]
          ],
          [
            sym("block"),
            sym("hnd"),
            [[sym("p"), sym("ptr")]],
            [sym("attrs"), sym("handler")],
            [sym("ret"), sym("x")]
          ]
        ]
      ]
    ),
    xavAmirNeg("air-mir-neg-untag-rbp-launder", "xfn_aneg55", 2n, true, [0n, "xfn_aneg55"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [14n, 11n, 5n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-untag-raw-launder", "xfn_aneg56", 2n, true, [0n, "xfn_aneg56"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 11n, 12345n], [11n, 11n, -5n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-untag-fx-launder", "xfn_aneg57", 2n, true, [0n, "xfn_aneg57"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 11n, 16n], [11n, 11n, -5n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-untag-rbp-copy", "xfn_aneg58", 2n, true, [0n, "xfn_aneg58"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 11n, 5n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-untag-r13-copy", "xfn_aneg59", 2n, true, [0n, "xfn_aneg59"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 11n, 13n], [11n, 11n, -5n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-n22-rbp-write-fallthrough", "xfn_aneg60", 3n, true, [0n, "xfn_aneg60"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [70n, 9n, 208n], [10n, 9n, 0n], [5n, "e", "rt_unwind_return"], [2n, 5n, 9n, 8n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-n22-rbp-write-no-catch-prov", "xfn_aneg61", 3n, true, [0n, "xfn_aneg61"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [4n, 9n, 0n], [4n, 11n, 2n], [71n, 216n, 11n], [2n, 10n, 9n, 16n], [71n, 224n, 10n], [2n, 10n, 9n, 0n], [71n, 208n, 10n], [2n, 5n, 9n, 8n], [2n, 4n, 9n, 16n], [2n, 11n, 9n, 24n], [1n, 0n, 7n], [60n, 11n]),
    xavAmirNeg("air-mir-neg-n22-rbp-write-r9-clobbered", "xfn_aneg62", 3n, true, [0n, "xfn_aneg62"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [70n, 9n, 208n], [10n, 9n, 0n], [5n, "e", "rt_unwind_return"], [4n, 9n, 123n], [4n, 11n, 2n], [71n, 216n, 11n], [2n, 10n, 9n, 16n], [71n, 224n, 10n], [2n, 10n, 9n, 0n], [71n, 208n, 10n], [2n, 5n, 9n, 8n], [2n, 4n, 9n, 16n], [2n, 11n, 9n, 24n], [1n, 0n, 7n], [60n, 11n]),
    xavAmirNeg("air-mir-neg-n22-rbp-write-bad-merge", "xfn_aneg63", 3n, true, [0n, "xfn_aneg63"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [10n, 7n, 0n], [5n, "e", ".Ln22_bad"], [70n, 9n, 208n], [10n, 9n, 0n], [5n, "e", "rt_unwind_return"], [7n, ".Ln22_join"], [0n, ".Ln22_bad"], [4n, 9n, 0n], [0n, ".Ln22_join"], [4n, 11n, 2n], [71n, 216n, 11n], [2n, 10n, 9n, 16n], [71n, 224n, 10n], [2n, 10n, 9n, 0n], [71n, 208n, 10n], [2n, 5n, 9n, 8n], [2n, 4n, 9n, 16n], [2n, 11n, 9n, 24n], [1n, 0n, 7n], [60n, 11n]),
    xavAmirNeg("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64", 3n, true, [0n, "xfn_aneg64"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [70n, 9n, 208n], [10n, 9n, 0n], [5n, "e", "rt_unwind_return"], [4n, 11n, 2n], [71n, 216n, 11n], [2n, 10n, 9n, 16n], [71n, 224n, 10n], [2n, 10n, 9n, 0n], [71n, 208n, 10n], [2n, 5n, 9n, 8n], [2n, 4n, 9n, 16n], [2n, 11n, 9n, 24n], [1n, 0n, 7n], [21n]),
    xavAmirNeg("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65", 3n, true, [0n, "xfn_aneg65"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [4n, 9n, 0n], [18n, 7n], [18n, 2n], [18n, 1n], [18n, 8n], [18n, 9n], [1n, 10n, 4n], [31n, 4n, -16n], [18n, 10n], [12n, 4n, 8n], [2n, 7n, 9n, 8n], [1n, 6n, 9n], [9n, "rt_arena_unwind_to"], [11n, 4n, 8n], [19n, 10n], [1n, 4n, 10n], [19n, 9n], [19n, 8n], [19n, 1n], [19n, 2n], [19n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66", 3n, true, [0n, "xfn_aneg66"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [70n, 9n, 208n], [10n, 9n, 0n], [5n, "e", "rt_unwind_return"], [18n, 7n], [18n, 2n], [18n, 1n], [18n, 8n], [18n, 9n], [1n, 10n, 4n], [31n, 4n, -16n], [18n, 10n], [12n, 4n, 8n], [2n, 7n, 9n, 8n], [1n, 6n, 9n], [9n, "rt_b_cons"], [11n, 4n, 8n], [19n, 10n], [1n, 4n, 10n], [19n, 9n], [19n, 8n], [19n, 1n], [19n, 2n], [19n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-n22-mv-recv-unguarded-rdx", "xfn_aneg67", 3n, true, [0n, "xfn_aneg67"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [15n, 0n, ".Lh58"], [7n, ".Lend58"], [0n, ".Lh58"], [1n, 3n, 2n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [0n, ".Lend58"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-n22-mv-cmov-raw-launder", "xfn_aneg68", 3n, true, [0n, "xfn_aneg68"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [15n, 0n, ".Lh59"], [7n, ".Lend59"], [0n, ".Lh59"], [70n, 11n, 224n], [22n, 11n, 4n], [5n, "ne", ".Lend59"], [70n, 11n, 216n], [4n, 2n, 1n], [4n, 0n, 7n], [10n, 11n, 1n], [76n, "le", 2n, 0n], [1n, 3n, 2n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [0n, ".Lend59"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-own-arm-raw", "xfn_aneg69", 2n, true, [["xjtbl_3", "xjtd_1", "xjta_2"], ["xjtbl_6", "xjtd_4", "xjta_5"]], [0n, "xfn_aneg69"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 0n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjtd_1"], [7n, ".Lj69"], [0n, "xjta_2"], [7n, ".Lj69"], [0n, ".Lj69"], [4n, 0n, 13n], [15n, 11n, "xjtbl_6"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjtd_4"], [7n, ".Le69"], [0n, "xjta_5"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le69"], [0n, ".Le69"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-alias-raw", "xfn_aneg70", 2n, true, [["xjtbl_4", "xjtd_2", "xjta_3", "xjta_b_1"]], [0n, "xfn_aneg70"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 0n], [15n, 11n, "xjtbl_4"], [44n, 11n, 11n, 0n], [4n, 0n, 13n], [60n, 11n], [0n, "xjtd_2"], [7n, ".Le70"], [0n, "xjta_3"], [7n, ".Le70"], [0n, "xjta_b_1"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le70"], [0n, ".Le70"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    cons(
      "air-mir-neg-cond-tail-framed",
      [
        sym("xa-air-mir-dump"),
        "neg",
        null,
        null,
        [
          ["xfn_actgt71", 0n, 80n, true, [[0n, "xfn_actgt71"], [4n, 0n, 8n], [21n]]],
          [
            "xfn_aneg71",
            3n,
            80n,
            true,
            [
              [0n, "xfn_aneg71"],
              [18n, 5n],
              [1n, 5n, 4n],
              [20n, 3n],
              [18n, 3n],
              [18n, 14n],
              [18n, 15n],
              [13n, 7n, 7n],
              [5n, "e", "xfn_actgt71"],
              [2n, 15n, 5n, -32n],
              [2n, 14n, 5n, -24n],
              [2n, 3n, 5n, -16n],
              [1n, 4n, 5n],
              [19n, 5n],
              [21n]
            ]
          ]
        ]
      ]
    ),
    cons(
      "air-mir-neg-cond-tail-rbp-saved",
      [
        sym("xa-air-mir-dump"),
        "neg",
        null,
        null,
        [
          ["xfn_actgt72", 0n, 80n, true, [[0n, "xfn_actgt72"], [4n, 0n, 8n], [21n]]],
          [
            "xfn_aneg72",
            0n,
            80n,
            true,
            [
              [0n, "xfn_aneg72"],
              [18n, 5n],
              [13n, 7n, 7n],
              [5n, "e", "xfn_actgt72"],
              [19n, 5n],
              [4n, 0n, 8n],
              [21n]
            ]
          ]
        ]
      ]
    ),
    cons(
      "air-mir-neg-cond-tail-dirty-rbx",
      [
        sym("xa-air-mir-dump"),
        "neg",
        null,
        null,
        [
          ["xfn_actgt73", 0n, 80n, true, [[0n, "xfn_actgt73"], [4n, 0n, 8n], [21n]]],
          [
            "xfn_aneg73",
            1n,
            80n,
            true,
            [
              [0n, "xfn_aneg73"],
              [18n, 5n],
              [1n, 5n, 4n],
              [20n, 1n],
              [18n, 3n],
              [12n, 4n, 64n],
              [4n, 3n, 16n],
              [1n, 4n, 5n],
              [19n, 5n],
              [13n, 7n, 7n],
              [5n, "e", "xfn_actgt73"],
              [4n, 0n, 8n],
              [21n]
            ]
          ]
        ]
      ]
    ),
    xavAmirNeg("air-mir-neg-cond-tail-not-entry", "xfn_aneg74", 0n, true, [0n, "xfn_aneg74"], [13n, 7n, 7n], [5n, "e", "xfn_nowhere74"], [4n, 0n, 8n], [21n]),
    xavAmirNeg("air-mir-neg-funcall-mv-unclamped-rdx", "xfn_aneg75", 4n, true, [0n, "xfn_aneg75"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [4n, 7n, 8n], [14n, 6n, 5n, -40n], [9n, "rt_b_funcall"], [3n, 5n, -40n, 2n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp0-launder", "xfn_aneg76", 2n, true, [0n, "xfn_aneg76"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 11n, 5n, 0n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-tls16-launder", "xfn_aneg77", 2n, true, [0n, "xfn_aneg77"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [70n, 11n, 16n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-uninit-launder", "xfn_aneg78", 2n, true, [0n, "xfn_aneg78"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 11n, 5n, -40n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-hdr-word-launder", "xfn_aneg79", 2n, true, [0n, "xfn_aneg79"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 7n, -5n], [14n, 11n, 0n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-retaddr-gc-slot", "xfn_aneg80", 2n, true, [0n, "xfn_aneg80"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 5n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-sib-frame-retaddr", "xfn_aneg81", 2n, true, [0n, "xfn_aneg81"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 1n], [44n, 0n, 5n, 1n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-hdr-gc-slot", "xfn_aneg82", 2n, true, [0n, "xfn_aneg82"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 7n, -5n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-pop-uninit", "xfn_aneg83", 2n, true, [0n, "xfn_aneg83"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [19n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-shape-bigint-opcode", "xfn_aneg84", 0n, true, [0n, "xfn_aneg84"], [99999999999999999999999999999999n, 1n], [21n]),
    xavAmirNeg("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85", 99999999999999999999999999999999n, true, [0n, "xfn_aneg85"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 7n, 8n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-jtbl-nometa-unnumbered-arm", "xfn_aneg86", 2n, true, [0n, "xfn_aneg86"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 13n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Le86"], [0n, "xjta_5"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le86"], [0n, ".Le86"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-jtbl-nometa-cross-table", "xfn_aneg87", 2n, true, [0n, "xfn_aneg87"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 13n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Lj87"], [0n, ".Lj87"], [4n, 0n, 8n], [15n, 11n, "xjtbl_6"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_5"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le87"], [0n, ".Le87"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88", 2n, true, [["xjtbl_3", "xjta_2"]], [0n, "xfn_aneg88"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 13n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Le88"], [0n, "xjta_5"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le88"], [0n, ".Le88"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89", 2n, true, null, [0n, "xfn_aneg89"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 8n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Le89"], [0n, ".Le89"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90", 2n, true, [["xjtbl_3", "xjta_2"], ["xjtbl_99", "xjta_5"]], [0n, "xfn_aneg90"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 13n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Le90"], [0n, "xjta_5"], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [7n, ".Le90"], [0n, ".Le90"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNegJtbl("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91", 2n, true, [["xjtbl_3", "xjta_2", "xjta_999"]], [0n, "xfn_aneg91"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 8n], [15n, 11n, "xjtbl_3"], [44n, 11n, 11n, 0n], [60n, 11n], [0n, "xjta_2"], [7n, ".Le91"], [0n, ".Le91"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-imul-mov-imm-param", "xfn_aneg92", 2n, true, [0n, "xfn_aneg92"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 3n], [37n, 7n, 1n], [3n, 5n, -24n, 7n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-imul-mov-imm-any", "xfn_aneg93b", 2n, true, [0n, "xfn_aneg93b"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 7n, 6n, 0n], [4n, 1n, 3n], [37n, 7n, 1n], [3n, 5n, -24n, 7n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-imul-mov-imm-bigint-odd", "xfn_aneg93", 2n, true, [0n, "xfn_aneg93"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 4611686018427387905n], [37n, 7n, 1n], [3n, 5n, -24n, 7n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-tc-unaligned-233", "xfn_aneg94", 2n, true, [0n, "xfn_aneg94"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [70n, 0n, 233n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-tc-unaligned-260-launder", "xfn_aneg95", 2n, true, [0n, "xfn_aneg95"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [70n, 11n, 260n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-unframed-rsp-overlap-launder", "xfn_aneg96", 2n, true, [0n, "xfn_aneg96"], [18n, 0n], [2n, 11n, 4n, 1n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [19n, 1n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-unframed-rsp-overlap-direct", "xfn_aneg97", 2n, true, [0n, "xfn_aneg97"], [18n, 0n], [2n, 0n, 4n, 1n], [19n, 1n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-copy-retaddr", "xfn_aneg98", 2n, true, [0n, "xfn_aneg98"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [2n, 0n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-lea-retaddr", "xfn_aneg99", 2n, true, [0n, "xfn_aneg99"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [14n, 0n, 5n, 8n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-add-retaddr", "xfn_aneg100", 2n, true, [0n, "xfn_aneg100"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [11n, 0n, 8n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-sub-retaddr", "xfn_aneg101", 2n, true, [0n, "xfn_aneg101"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [12n, 0n, -8n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-unframed-rsp-copy", "xfn_aneg102", 2n, true, [0n, "xfn_aneg102"], [1n, 0n, 4n], [2n, 0n, 0n, 0n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-copy-launder", "xfn_aneg103", 2n, true, [0n, "xfn_aneg103"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 11n, 5n], [2n, 11n, 11n, 8n], [14n, 11n, 11n, -1n], [2n, 0n, 11n, 0n], [35n, 0n, 8n], [12n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rsp-copy-across-frame", "xfn_aneg104", 2n, true, [0n, "xfn_aneg104"], [1n, 0n, 4n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-chain-saved-rbp", "xfn_aneg105", 2n, true, [0n, "xfn_aneg105"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [1n, 1n, 0n], [2n, 0n, 1n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-cmov-copy", "xfn_aneg106", 2n, true, [0n, "xfn_aneg106"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [13n, 7n, 7n], [76n, "e", 0n, 5n], [2n, 0n, 0n, 8n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-add-rr", "xfn_aneg107", 2n, true, [0n, "xfn_aneg107"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [23n, 0n, 7n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-and-raw", "xfn_aneg108", 2n, true, [0n, "xfn_aneg108"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [31n, 0n, -8n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-rbp-lea-sib", "xfn_aneg109", 2n, true, [0n, "xfn_aneg109"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [148n, 0n, 5n, 7n, 3n, 0n], [2n, 0n, 0n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-r203-unframed-rsp-unaligned", "xfn_aneg110", 2n, true, [0n, "xfn_aneg110"], [18n, 0n], [18n, 0n], [2n, 0n, 4n, 1n], [19n, 1n], [19n, 1n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-deep-movsd-reload", "xfn_aneg112", 2n, true, [0n, "xfn_aneg112"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 512n], [4n, 0n, 8n], [3n, 5n, -424n, 0n], [92n, 0n, 0n], [96n, 5n, -424n, 0n], [2n, 0n, 5n, -424n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-deep-partial-reload", "xfn_aneg113", 2n, true, [0n, "xfn_aneg113"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 512n], [4n, 0n, 8n], [3n, 5n, -424n, 0n], [4n, 1n, 12345n], [136n, 5n, -424n, 1n], [2n, 0n, 5n, -424n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-misaligned-load-launder", "xfn_aneg114", 2n, true, [0n, "xfn_aneg114"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 12345n], [3n, 5n, -56n, 1n], [3n, 5n, -64n, 1n], [2n, 0n, 5n, -60n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-xchg-dest-launder", "xfn_aneg115", 2n, true, [0n, "xfn_aneg115"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 12345n], [3n, 5n, -56n, 1n], [4n, 2n, 8n], [73n, 5n, -56n, 2n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-xadd-dest-launder", "xfn_aneg116", 2n, true, [0n, "xfn_aneg116"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 12345n], [3n, 5n, -56n, 1n], [4n, 2n, 8n], [72n, 5n, -56n, 2n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-cmpxchg-dest-launder", "xfn_aneg117", 2n, true, [0n, "xfn_aneg117"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 12345n], [3n, 5n, -56n, 1n], [4n, 0n, 8n], [4n, 2n, 16n], [74n, 5n, -56n, 2n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-xchg-read-never-written", "xfn_aneg118", 4n, true, [0n, "xfn_aneg118"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 1n, 8n], [73n, 5n, -40n, 1n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-xchg-read-partial-uninit", "xfn_aneg119", 4n, true, [0n, "xfn_aneg119"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 1n, 12345n], [136n, 5n, -40n, 1n], [4n, 1n, 8n], [73n, 5n, -40n, 1n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-count-word-launder", "xfn_aneg120", 2n, true, [0n, "xfn_aneg120"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 2n, 5n, -8n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-uninit-gc-load-launder", "xfn_aneg121", 3n, true, [0n, "xfn_aneg121"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 2n, 5n, -32n], [4n, 0n, 7n], [3n, 5n, -32n, 0n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-uninit-gc-xchg-launder", "xfn_aneg122", 3n, true, [0n, "xfn_aneg122"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 1n, 8n], [73n, 5n, -32n, 1n], [4n, 0n, 7n], [3n, 5n, -32n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-unframed-saved-rbp-launder", "xfn_aneg126", 2n, true, [0n, "xfn_aneg126"], [18n, 5n], [2n, 10n, 4n, 0n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 10n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-unframed-stack-launder", "xfn_aneg127", 2n, true, [0n, "xfn_aneg127"], [12n, 4n, 16n], [4n, 1n, 12345n], [3n, 4n, 0n, 1n], [2n, 10n, 4n, 0n], [11n, 4n, 16n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 10n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-unframed-push-pop-raw", "xfn_aneg128", 2n, true, [0n, "xfn_aneg128"], [4n, 1n, 12345n], [18n, 1n], [19n, 2n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-pop-uninit", "xfn_aneg129", 4n, true, [0n, "xfn_aneg129"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 8n], [19n, 2n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-gcd-lea-rsp-outside-window", "xfn_aneg130", 4n, true, [0n, "xfn_aneg130"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 0n, 7n], [3n, 5n, -40n, 0n], [14n, 7n, 4n, 8n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-xgetbv-launder", "xfn_aneg131", 2n, true, [0n, "xfn_aneg131"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [104n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-cpuid-launder", "xfn_aneg132", 2n, true, [0n, "xfn_aneg132"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 0n], [103n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rdtsc-launder", "xfn_aneg133", 2n, true, [0n, "xfn_aneg133"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [68n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-pop-rbp-launder", "xfn_aneg134", 2n, true, [0n, "xfn_aneg134"], [18n, 5n], [1n, 5n, 4n], [1n, 4n, 5n], [19n, 5n], [1n, 10n, 5n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 10n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-unframed-caller-arg-launder", "xfn_aneg135", 2n, true, [0n, "xfn_aneg135"], [2n, 10n, 4n, 8n], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -24n, 10n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-vk-other-reg", "xfn_aneg123", 2n, true, [0n, "xfn_aneg123"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [4n, 11n, 3n], [37n, 0n, 11n], [13n, 1n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-lea-rip-base-overwritten", "xfn_aneg124", 2n, true, [0n, "xfn_aneg124"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [15n, 1n, "xstr_pos2"], [4n, 1n, 328n], [14n, 6n, 1n, 2n], [3n, 5n, -24n, 6n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-copy-eq-one-pred", "xfn_aneg125", 2n, true, [0n, "xfn_aneg125"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [10n, 6n, 0n], [5n, "e", 1n], [1n, 0n, 2n], [7n, 2n], [0n, 1n], [1n, 0n, 1n], [0n, 2n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-slot-overwritten-raw", "xfn_aneg126", 2n, true, [0n, "xfn_aneg126"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -56n, 2n], [1n, 1n, 7n], [4n, 11n, 3n], [37n, 1n, 11n], [3n, 5n, -56n, 1n], [9n, "rt_b_cons"], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-slot-merge-tagged", "xfn_aneg127", 2n, true, [0n, "xfn_aneg127"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [13n, 2n, 7n], [5n, "ne", 9n], [10n, 6n, 0n], [5n, "e", 1n], [3n, 5n, -56n, 2n], [7n, 2n], [0n, 1n], [3n, 5n, -56n, 7n], [0n, 2n], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-slot-other-slot", "xfn_aneg128", 2n, true, [0n, "xfn_aneg128"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -56n, 7n], [2n, 1n, 5n, -64n], [13n, 1n, 7n], [5n, "ne", 9n], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-flag-polarity", "xfn_aneg129", 2n, true, [0n, "xfn_aneg129"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "e", 2n], [141n, 2n], [10n, 6n, 0n], [5n, "e", 1n], [4n, 1n, 5n], [7n, 2n], [0n, 1n], [4n, 8n, 9n], [0n, 2n], [28n, 2n, 2n], [5n, "ne", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-flag-witness-killed", "xfn_aneg130", 2n, true, [0n, "xfn_aneg130"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "e", 2n], [141n, 2n], [10n, 6n, 0n], [5n, "e", 1n], [4n, 1n, 5n], [7n, 2n], [0n, 1n], [1n, 0n, 6n], [0n, 2n], [28n, 2n, 2n], [5n, "e", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-flag-sete-ne", "xfn_aneg131", 2n, true, [0n, "xfn_aneg131"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "ne", 2n], [141n, 2n], [10n, 6n, 0n], [5n, "e", 1n], [4n, 1n, 5n], [7n, 2n], [0n, 1n], [4n, 8n, 9n], [0n, 2n], [28n, 2n, 2n], [5n, "e", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-flag-redefined", "xfn_aneg132", 2n, true, [0n, "xfn_aneg132"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "e", 2n], [141n, 2n], [10n, 6n, 0n], [5n, "e", 1n], [4n, 1n, 5n], [7n, 2n], [0n, 1n], [4n, 2n, 1n], [0n, 2n], [28n, 2n, 2n], [5n, "e", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    cons(
      "air-mir-neg-empty-air-with-mir",
      [
        sym("xa-air-mir-dump"),
        "neg",
        [sym("air-module"), sym("m")],
        null,
        [
          [
            "xfn_aneg133",
            2n,
            80n,
            true,
            [
              [0n, "xfn_aneg133"],
              [18n, 5n],
              [1n, 5n, 4n],
              [20n, 2n],
              [18n, 3n],
              [20n, 7n],
              [12n, 4n, 64n],
              [9n, "rt_b_cons"],
              [2n, 3n, 5n, -16n],
              [1n, 4n, 5n],
              [19n, 5n],
              [21n]
            ]
          ]
        ]
      ]
    ),
    xavAmirNeg("air-mir-neg-fx-guard-rbp-copy", "xfn_aneg134", 2n, true, [0n, "xfn_aneg134"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [13n, 0n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-alloc-copy", "xfn_aneg135", 2n, true, [0n, "xfn_aneg135"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 12n], [13n, 0n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-slot-rbp-copy", "xfn_aneg136", 2n, true, [0n, "xfn_aneg136"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [13n, 0n, 7n], [5n, "ne", 9n], [3n, 5n, -56n, 0n], [2n, 1n, 5n, -56n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-slot-raw-slot", "xfn_aneg137", 2n, true, [0n, "xfn_aneg137"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 1n, 7n], [4n, 11n, 3n], [37n, 1n, 11n], [3n, 5n, -56n, 1n], [2n, 1n, 5n, -56n], [13n, 1n, 7n], [5n, "ne", 9n], [2n, 0n, 5n, -56n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-copy-eq-handler-path", "xfn_aneg138", 2n, true, [0n, "xfn_aneg138"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [15n, 1n, 77n], [1n, 0n, 2n], [7n, 2n], [0n, 77n], [4n, 11n, 3n], [37n, 0n, 11n], [7n, 2n], [0n, 2n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-flag-handler-path", "xfn_aneg139", 2n, true, [0n, "xfn_aneg139"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "e", 2n], [141n, 2n], [15n, 1n, 77n], [7n, 2n], [0n, 77n], [4n, 11n, 3n], [37n, 0n, 11n], [7n, 2n], [0n, 2n], [28n, 2n, 2n], [5n, "e", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-slot-stale-at-handler", "xfn_aneg140", 2n, true, [0n, "xfn_aneg140"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -56n, 2n], [15n, 1n, 77n], [3n, 5n, -56n, 7n], [9n, "rt_b_cons"], [7n, 9n], [0n, 77n], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-rbp-imul-launder", "xfn_aneg141", 2n, true, [0n, "xfn_aneg141"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [13n, 0n, 7n], [5n, "ne", 9n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-alloc-imul-launder", "xfn_aneg142", 2n, true, [0n, "xfn_aneg142"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 12n], [13n, 0n, 7n], [5n, "ne", 9n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-slot-rbp-imul-launder", "xfn_aneg143", 2n, true, [0n, "xfn_aneg143"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [13n, 0n, 7n], [5n, "ne", 9n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -56n, 0n], [2n, 1n, 5n, -56n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-zero-guard-polarity", "xfn_aneg144", 2n, true, [0n, "xfn_aneg144"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [10n, 7n, 7n], [140n, "e", 0n], [141n, 0n], [28n, 0n, 0n], [5n, "e", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-zero-guard-rbp-copy", "xfn_aneg145", 2n, true, [0n, "xfn_aneg145"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 5n], [28n, 0n, 0n], [5n, "ne", 9n], [4n, 11n, 1n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fixconst-guard-nontag0", "xfn_aneg146", 2n, true, [0n, "xfn_aneg146"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [10n, 0n, 7n], [5n, "ne", 9n], [148n, 1n, 0n, 0n, 0n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fixconst-guard-polarity", "xfn_aneg147", 2n, true, [0n, "xfn_aneg147"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [10n, 0n, 64n], [5n, "e", 9n], [148n, 1n, 0n, 0n, 0n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-zero-guard-copy-clobbered", "xfn_aneg148", 2n, true, [0n, "xfn_aneg148"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [4n, 0n, 7n], [28n, 7n, 7n], [5n, "ne", 9n], [148n, 1n, 0n, 7n, 0n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-untag-ptr", "xfn_aneg149", 2n, true, [0n, "xfn_aneg149"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 5n, -24n], [14n, 1n, 0n, -1n], [13n, 1n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [2n, 1n, 5n, -24n], [2n, 2n, 1n, 8n], [3n, 5n, -24n, 2n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-fx-guard-untag-imul-launder", "xfn_aneg150", 2n, true, [0n, "xfn_aneg150"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [2n, 0n, 5n, -24n], [14n, 1n, 0n, -1n], [13n, 1n, 7n], [5n, "ne", 9n], [4n, 11n, 1n], [37n, 1n, 11n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-rdgsbase-launder", "xfn_aneg151", 2n, true, [0n, "xfn_aneg151"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 0n], [177n, 0n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirNeg("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152", 2n, true, [0n, "xfn_aneg152"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [178n, 99n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n])
  ];
}

/** Helper for AIR positive MIR cases: a one-function (xa-air-mir-dump "pos" ...) like xav-amir-neg that must verify. */
// macro
function xavAmirPos(name, fnLbl, metaNgc, noguard, ...insts) {
  return [sym("cons"), name, [sym("list"), [sym("quote"), sym("xa-air-mir-dump")], "pos", null, null, [sym("list"), [sym("list"), fnLbl, metaNgc, 80n, noguard, [sym("list"), ...insts]]]]];
}

/**
 * Hand-written MIR shapes of compiler output that earlier verifiers falsely rejected (opus-4 R13 `alien-ir-verify
 * --file` triage), each paired with the negative mutants named in its comment so the suite pins both sides.
 */
function xavAirMirPositiveTests() {
  return [
    xavAmirPos("air-mir-pos-fx-guard-raw-producer", "xfn_apos1", 2n, true, [0n, "xfn_apos1"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [4n, 11n, 3n], [37n, 0n, 11n], [13n, 0n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-lea-rip-commuted", "xfn_apos2", 2n, true, [0n, "xfn_apos2"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [15n, 1n, "xstr_pos2"], [4n, 2n, 328n], [14n, 6n, 1n, 2n], [3n, 5n, -24n, 6n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-copy-eq-join", "xfn_apos3", 2n, true, [0n, "xfn_apos3"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [10n, 6n, 0n], [5n, "e", 1n], [1n, 0n, 2n], [7n, 2n], [0n, 1n], [1n, 0n, 2n], [0n, 2n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-fx-slot-roundtrip", "xfn_apos4", 2n, true, [0n, "xfn_apos4"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 2n, 7n], [4n, 11n, 3n], [37n, 2n, 11n], [13n, 2n, 7n], [5n, "ne", 9n], [3n, 5n, -56n, 2n], [9n, "rt_b_cons"], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-fx-guard-slot-retest", "xfn_apos5", 2n, true, [0n, "xfn_apos5"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [3n, 5n, -56n, 7n], [2n, 1n, 5n, -56n], [13n, 1n, 7n], [5n, "ne", 9n], [2n, 0n, 5n, -56n], [4n, 11n, 4n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-fx-flag-join", "xfn_apos6", 2n, true, [0n, "xfn_apos6"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [1n, 0n, 7n], [1n, 1n, 0n], [31n, 1n, 7n], [140n, "e", 2n], [141n, 2n], [10n, 6n, 0n], [5n, "e", 1n], [4n, 1n, 5n], [7n, 2n], [0n, 1n], [4n, 8n, 9n], [0n, 2n], [28n, 2n, 2n], [5n, "e", 9n], [4n, 11n, 3n], [37n, 0n, 11n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    cons(
      "air-mir-pos-empty-dump",
      [sym("xa-air-mir-dump"), "m4b", [sym("air-module"), sym("m")], [sym("air-module"), sym("m")], null]
    ),
    xavAmirPos("air-mir-pos-zero-guard-reuse", "xfn_apos8", 2n, true, [0n, "xfn_apos8"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [10n, 7n, 7n], [140n, "e", 0n], [141n, 0n], [28n, 0n, 0n], [5n, "e", 1n], [7n, 9n], [0n, 1n], [3n, 5n, -24n, 0n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-fixconst-guard", "xfn_apos9", 2n, true, [0n, "xfn_apos9"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 0n, 7n], [10n, 0n, 64n], [5n, "ne", 9n], [148n, 1n, 0n, 0n, 0n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]),
    xavAmirPos("air-mir-pos-zero-guard-copy", "xfn_apos10", 2n, true, [0n, "xfn_apos10"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [18n, 3n], [20n, 7n], [12n, 4n, 64n], [4n, 2n, 7n], [1n, 0n, 2n], [28n, 2n, 2n], [5n, "ne", 9n], [148n, 1n, 0n, 2n, 0n, 0n], [3n, 5n, -24n, 1n], [9n, "rt_b_cons"], [0n, 9n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n])
  ];
}

/** Verify every positive MIR fixture, failing on the first false rejection. */
/** @param {XaiNegCaseList} tests @param {readonly unknown[]} rtTbls @param {XaiStrList} logsRev */
function xavRunAirPosRtLoop(tests, rtTbls, verbose, logsRev) {
  if ((tests === null)) {
    return [true, reverse(logsRev), null];
  } else {
    const name = head(head(tests));
    const [ok, msg, _af, _mf, _mi] = xavVerifyAirFormRt(tail(head(tests)), rtTbls);
    if ((ok === null)) {
      return [null, reverse(logsRev), ("AIR positive MIR test falsely rejected: " + name + " (" + msg + ")")];
    } else {
      return xavRunAirPosRtLoop(tail(tests), rtTbls, verbose, (al_truthy(verbose) ? cons(("  [ACCEPT OK] " + name), logsRev) : logsRev));
    }
  }
}

/**
 * Expected rejection reason (a substring of the verifier message, with the MIR instruction index) for every negative
 * case, so a fault that is rejected for an unrelated reason (a malformed fixture, a moved check) fails the suite.
 */
/** @returns {XaiStrPairList} */
function xavAirNegExpected() {
  return [
    cons("air-neg-missing-term", "f/entry: block does not end in a valid terminator"),
    cons("air-neg-mid-block-term", "f/entry: terminator 'ret' in middle of block"),
    cons("air-neg-bad-jump-target", "branch/jump to non-existent block 'nonexistent_blk'"),
    cons("air-neg-bad-br-target", "branch/jump to non-existent block 'missing_else'"),
    cons("air-neg-bad-block-arity", "block arg arity mismatch to 'join' (got 2, want 1)"),
    cons("air-neg-dup-ssa-def", "duplicate SSA definition of 'v0'"),
    cons("air-neg-undef-ssa-use", "use of undefined SSA value 'ghost_var'"),
    cons("air-neg-non-dom-use", "non-dominating SSA use of 'lv'"),
    cons("air-neg-p1-ptr-across-safepoint", "Rule P1 violation: derived ptr 'p' used after safepoint"),
    cons(
      "air-neg-p1-untagged-alloc",
      "Alloc-Init-Tag violation: untagged l.alloc ptr 'p' live at safepoint"
    ),
    cons(
      "air-neg-p1-ptr-passed-to-call",
      "Rule P1 violation: live heap ptr 'p' passed to safepointing call.rt"
    ),
    cons(
      "air-neg-p1-ptr-tailcall",
      "Rule P1 violation: live heap ptr 'p' passed to safepointing tailcall.rt"
    ),
    cons("air-neg-p1-lying-callee-attrs", "Rule P1 violation: derived ptr 'p' used after safepoint"),
    cons("air-mir-neg-fallthrough-eof", "xfn_aneg12@1: control falls off end of function"),
    cons("air-mir-neg-bad-jmp-target", "xfn_aneg13@1: jmp target neither local nor valid fn entry"),
    cons("air-mir-neg-missing-guard", "xfn_aneg14: missing entry stack guard"),
    cons("air-mir-neg-stack-merge", "xfn_aneg15 blk#2: MIR stack depth mismatch at merge"),
    cons(
      "air-mir-neg-r1-raw-gc-slot",
      "xfn_aneg16@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-r1-raw-root-reg",
      "xfn_aneg17@7: R1 violation: raw unboxed value in callee-saved GC root reg"
    ),
    cons(
      "air-mir-neg-r2-float-in-gc",
      "xfn_aneg18@8: R2 violation: unboxed float/SIMD write overlaps GC-root slots"
    ),
    cons("air-mir-neg-r3-dirty-rbx", "xfn_aneg19@9: R3 violation: ret with unrestored callee-saved reg"),
    cons("air-mir-neg-r3-write-retaddr", "xfn_aneg20@7: R3/R4 write overlaps protected frame header"),
    cons(
      "air-mir-neg-r4-unframed-gc",
      "xfn_aneg21@2: R4 violation: GC-capable call rt_b_cons without counted frame header"
    ),
    cons("air-mir-neg-r4-nslots-oob", "xfn_aneg22@5: R4 violation: nslots=40 exceeds allocated stack"),
    cons(
      "air-mir-neg-launder-shr8-sub8",
      "xfn_aneg23@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-launder-nil-imul",
      "xfn_aneg24@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-launder-or-fx-nil",
      "xfn_aneg24b@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-launder-lea-fx-disp",
      "xfn_aneg24c@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-jtbl-clobber-spoof",
      "xfn_aneg25@9: R3 violation: indirect tail jmp-r with rsp=-88"
    ),
    cons(
      "air-mir-neg-fx-guard-self-fallthrough",
      "xfn_aneg26@16: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-r1-atomic-gc-slot",
      "xfn_aneg27@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-hdr-mask-rbp-launder",
      "xfn_aneg28@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-nongc-call-clobbers-r12b",
      "xfn_aneg29@9: unauthorized write to nursery pointer r12"
    ),
    cons(
      "air-mir-neg-nongc-call-clobbers-amask",
      "xfn_aneg30@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-call-clobbered-rcx-gc-slot",
      "xfn_aneg31@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-lea-neg-r12-rewind", "xfn_aneg32@8: unauthorized write to nursery pointer r12"),
    cons("air-mir-neg-r5-8-add-rsp-smash", "xfn_aneg33@7: invalid add rsp, 88"),
    cons(
      "air-mir-neg-r5-9-corrupt-gc-ptr",
      "xfn_aneg34@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-r5-9-codeptr-gc",
      "xfn_aneg35@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-rev-h1-epilogue-add-rsp-rbp", "xfn_aneg36@8: invalid add rsp, 8"),
    cons(
      "air-mir-neg-rev-h1-preframe-pop-rbp",
      "xfn_aneg37@2: R3/R4 violation: pop rises above saved rbp slot"
    ),
    cons(
      "air-mir-neg-rev-h3-and-ri-tag-forge",
      "xfn_aneg38@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rev-h3-not-r-tag-forge",
      "xfn_aneg39@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rev-h3-neg-nil-tag-forge",
      "xfn_aneg40@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rev-h3-lea-sib-nil-forge",
      "xfn_aneg41@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rev-m2-xstr-code-lbl",
      "xfn_aneg42@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-gcd-count-covers-uninit",
      "xfn_aneg43@8: GC slot count 4 covers a raw/uninit slot"
    ),
    cons(
      "air-mir-neg-gcd-count-covers-stale",
      "xfn_aneg44@13: GC slot count 4 covers a raw/uninit slot"
    ),
    cons(
      "air-mir-neg-gcd-count-below-roots",
      "xfn_aneg45@8: GC slot count 2 below the saved callee roots"
    ),
    cons(
      "air-mir-neg-gcd-live-slot-uncounted",
      "xfn_aneg46@15: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-read-never-written",
      "xfn_aneg47@8: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-merge-raw-in-scanned-slot",
      "xfn_aneg48@17: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-gcd-staged-outside-window",
      "xfn_aneg49@9: address of GC slot [rbp-40] escapes outside the counted window"
    ),
    cons(
      "air-mir-neg-gcd-count-above-limit",
      "xfn_aneg50@8: GC slot count 55 above the running-count limit 50"
    ),
    cons(
      "air-mir-neg-gcd-stale-movss-launder",
      "xfn_aneg51@17: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-unaligned-movsd-stale",
      "xfn_aneg52@17: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-partial-gpr-below-window",
      "xfn_aneg53@14: GC slot count 5 covers a raw/uninit slot"
    ),
    cons("air-neg-catch-nonhandler", "h.catch.enter target 'hnd' must carry (attrs handler)"),
    cons("air-neg-catch-ptr-param", "block arg arity mismatch to 'hnd' (got 0, want 1)"),
    cons(
      "air-mir-neg-untag-rbp-launder",
      "xfn_aneg55@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-untag-raw-launder",
      "xfn_aneg56@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-untag-fx-launder",
      "xfn_aneg57@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-untag-rbp-copy",
      "xfn_aneg58@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-untag-r13-copy",
      "xfn_aneg59@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-n22-rbp-write-fallthrough",
      "xfn_aneg60@10: unauthorized write to frame pointer rbp"
    ),
    cons(
      "air-mir-neg-n22-rbp-write-no-catch-prov",
      "xfn_aneg61@14: unauthorized write to frame pointer rbp"
    ),
    cons(
      "air-mir-neg-n22-rbp-write-r9-clobbered",
      "xfn_aneg62@17: unauthorized write to frame pointer rbp"
    ),
    cons(
      "air-mir-neg-n22-rbp-write-bad-merge",
      "xfn_aneg63@22: unauthorized write to frame pointer rbp"
    ),
    cons("air-mir-neg-n22-tail-missing-jmp", "xfn_aneg64@16: unauthorized write to frame pointer rbp"),
    cons("air-mir-neg-n22-arena-and-rsp-no-prov", "xfn_aneg65@14: unauthorized write to rsp"),
    cons("air-mir-neg-n22-arena-wrong-callee", "xfn_aneg66@16: unauthorized write to rsp"),
    cons(
      "air-mir-neg-n22-mv-recv-unguarded-rdx",
      "xfn_aneg67@13: R1 violation: raw unboxed value in callee-saved GC root reg"
    ),
    cons(
      "air-mir-neg-n22-mv-cmov-raw-launder",
      "xfn_aneg68@21: R1 violation: raw unboxed value in callee-saved GC root reg"
    ),
    cons("air-mir-neg-jtbl-own-arm-raw", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-jtbl-alias-raw", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-cond-tail-framed", "R3 violation: conditional tail jcc to xfn_actgt71"),
    cons("air-mir-neg-cond-tail-rbp-saved", "R3 violation: conditional tail jcc to xfn_actgt72"),
    cons("air-mir-neg-cond-tail-dirty-rbx", "R3 violation: conditional tail jcc to xfn_actgt73"),
    cons("air-mir-neg-cond-tail-not-entry", "xfn_aneg74@2: jcc target"),
    cons("air-mir-neg-funcall-mv-unclamped-rdx", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp0-launder", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-tls16-launder", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-uninit-launder", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-hdr-word-launder", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-retaddr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-sib-frame-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-hdr-gc-slot", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-pop-uninit", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-shape-bigint-opcode", "xfn_aneg84"),
    cons("air-mir-neg-shape-bigint-meta-ngc", "xfn_aneg85"),
    cons(
      "air-mir-neg-jtbl-nometa-unnumbered-arm",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-jtbl-nometa-cross-table", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-jtbl-meta-unaccounted-arm", "xfn_aneg88"),
    cons("air-mir-neg-jtbl-meta-missing-table", "xfn_aneg89"),
    cons("air-mir-neg-jtbl-meta-unreached-table", "xfn_aneg90"),
    cons("air-mir-neg-jtbl-meta-unknown-target", "xfn_aneg91"),
    cons("air-mir-neg-imul-mov-imm-param", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-imul-mov-imm-any", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-imul-mov-imm-bigint-odd", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-tc-unaligned-233", "R1 violation: raw/uninit value live in GC-root slot"),
    cons(
      "air-mir-neg-r203-tc-unaligned-260-launder",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-r203-unframed-rsp-overlap-launder",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-r203-unframed-rsp-overlap-direct",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-r203-rbp-copy-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-lea-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-add-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-sub-retaddr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-unframed-rsp-copy", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-copy-launder", "R1 violation: raw/uninit value live in GC-root slot"),
    cons(
      "air-mir-neg-r203-rsp-copy-across-frame",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-r203-rbp-chain-saved-rbp", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-cmov-copy", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-add-rr", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-and-raw", "R1 violation: raw/uninit value live in GC-root slot"),
    cons("air-mir-neg-r203-rbp-lea-sib", "R1 violation: raw/uninit value live in GC-root slot"),
    cons(
      "air-mir-neg-r203-unframed-rsp-unaligned",
      "R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-deep-movsd-reload",
      "xfn_aneg112@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-deep-partial-reload",
      "xfn_aneg113@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-misaligned-load-launder",
      "xfn_aneg114@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-xchg-dest-launder",
      "xfn_aneg115@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-xadd-dest-launder",
      "xfn_aneg116@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-cmpxchg-dest-launder",
      "xfn_aneg117@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-gcd-xchg-read-never-written",
      "xfn_aneg118@9: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-xchg-read-partial-uninit",
      "xfn_aneg119@11: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-count-word-launder",
      "xfn_aneg120@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-uninit-gc-load-launder",
      "xfn_aneg121@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-uninit-gc-xchg-launder",
      "xfn_aneg122@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-unframed-saved-rbp-launder",
      "xfn_aneg126@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-unframed-stack-launder",
      "xfn_aneg127@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-unframed-push-pop-raw",
      "xfn_aneg128@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-gcd-pop-uninit",
      "xfn_aneg129@8: read of a GC slot never written or left unscanned"
    ),
    cons(
      "air-mir-neg-gcd-lea-rsp-outside-window",
      "xfn_aneg130@10: address of GC slot [rbp-40] escapes outside the counted window"
    ),
    cons(
      "air-mir-neg-xgetbv-launder",
      "xfn_aneg131@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-cpuid-launder",
      "xfn_aneg132@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rdtsc-launder",
      "xfn_aneg133@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-pop-rbp-launder",
      "xfn_aneg134@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-unframed-caller-arg-launder",
      "xfn_aneg135@9: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-vk-other-reg",
      "xfn_aneg123@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-lea-rip-base-overwritten",
      "xfn_aneg124@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-copy-eq-one-pred",
      "xfn_aneg125@20: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-slot-overwritten-raw",
      "xfn_aneg126@22: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-slot-merge-tagged",
      "xfn_aneg127@23: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-slot-other-slot",
      "xfn_aneg128@15: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-flag-polarity",
      "xfn_aneg129@24: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-flag-witness-killed",
      "xfn_aneg130@24: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-flag-sete-ne",
      "xfn_aneg131@24: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-flag-redefined",
      "xfn_aneg132@24: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-empty-air-with-mir", "[neg AIR-H] air-module contains zero functions"),
    cons(
      "air-mir-neg-fx-guard-rbp-copy",
      "xfn_aneg134@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-alloc-copy",
      "xfn_aneg135@11: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-slot-rbp-copy",
      "xfn_aneg136@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-slot-raw-slot",
      "xfn_aneg137@16: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-copy-eq-handler-path",
      "xfn_aneg138@21: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-flag-handler-path",
      "xfn_aneg139@24: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-slot-stale-at-handler",
      "xfn_aneg140@22: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-rbp-imul-launder",
      "xfn_aneg141@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-alloc-imul-launder",
      "xfn_aneg142@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-slot-rbp-imul-launder",
      "xfn_aneg143@15: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-zero-guard-polarity",
      "xfn_aneg144@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-zero-guard-rbp-copy",
      "xfn_aneg145@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fixconst-guard-nontag0",
      "xfn_aneg146@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fixconst-guard-polarity",
      "xfn_aneg147@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-zero-guard-copy-clobbered",
      "xfn_aneg148@13: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-untag-ptr",
      "xfn_aneg149@12: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-fx-guard-untag-imul-launder",
      "xfn_aneg150@14: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons(
      "air-mir-neg-rdgsbase-launder",
      "xfn_aneg151@10: R1 violation: raw/uninit value live in GC-root slot"
    ),
    cons("air-mir-neg-wrgsbase-bad-reg", "xfn_aneg152@7: invalid FSGSBASE reg operand in op 178")
  ];
}

/** Look up the value paired with string key K in a (str . str) alist, or nil. */
/** @param {XaiStrPairList} xs @param {string} k */
function xavAlistStrGet(xs, k) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(head(xs)), k)) {
    return tail(head(xs));
  } else {
    return xavAlistStrGet(tail(xs), k);
  }
}

/**
 * Run every AIR/MIR negative fault-injection test via the shared checked negative-case runner.
 * Run AIR-H/AIR-L/MIR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
 */
/** @param {XaiNegCaseList} tests @param {readonly unknown[]} rtTbls @param {bigint} cnt @param {XaiStrList} logsRev */
function xavRunAirNegRtLoop(tests, rtTbls, cnt, verbose, logsRev) {
  if ((tests === null)) {
    return [true, cnt, reverse(logsRev), null];
  } else {
    const tc = head(tests);
    const name = head(tc);
    const form = tail(tc);
    const [ok, msg, _af, _mf, _mi] = xavVerifyAirFormRt(form, rtTbls);
    const want = xavAlistStrGet(xavAirNegExpected(), name);
    if (al_truthy(ok)) {
      return [null, cnt, reverse(logsRev), ("AIR negative test FAILED to reject: " + name)];
    } else if ((want === null)) {
      return [null, cnt, reverse(logsRev), ("AIR negative test has no expected rejection reason: " + name)];
    } else if ((stringFind(msg, want, 0n) < 0n)) {
      return [null, cnt, reverse(logsRev), ("AIR negative test rejected for the wrong reason: " + name + " (want \"" + want + "\", got \"" + msg + "\")")];
    } else {
      const nlogs = (al_truthy(verbose) ? cons(("  [REJECT OK] " + name + ": " + msg), logsRev) : logsRev);
      return xavRunAirNegRtLoop(tail(tests), rtTbls, al_wrap((cnt + 1n)), verbose, nlogs);
    }
  }
}

/** Run all AIR-H/AIR-L and lowered x86-64 MIR negative fault-injection tests, failing if any faulty case passes. */
/** @param {XaiNegCaseList} tests @param {bigint} cnt @caps !io */
function xavRunAirNegLoop(tests, cnt, verbose) {
  const [ok, ncnt, logs, err] = xavRunAirNegRtLoop(tests, xavMakeRtTables(), cnt, verbose, null);
  xavPrintLines(logs);
  return [ok, ncnt, err];
}

/** Source fixture shared by the runtime regression corpus and the AIR verifier suites. */
/** @returns {string} */
function xavAirFuncallMvPath() {
  return "tests/regress/sol1_r5_funcall_mv.aln";
}

/**
 * Regression source shared with the runtime corpus: generic `*` by a constant against fact-trusted fixnums (typed call
 * results, closed-world parameters) kept live across allocating calls must stay R1-clean at -O1, M4b and -O2.
 */
/** @returns {string} */
function xavAirMulfxPath() {
  return "tests/regress/sol4_r28_mul_const_trusted_ok.aln";
}

/** Run AIR and AIR-M4b verification on representative programs, including the funcall MV regression. */
/** @returns {XaiStrPairList} */
function xavAirSelfTestTargets() {
  return [
    cons("hello_pure", "examples/hello_pure.aln"),
    cons("multicore_actors", "examples/multicore_actors.aln"),
    cons("verif_targets", "bench/verify/verif_targets.aln"),
    cons("mini_alien", "bench/mini_alien.aln"),
    cons("funcall_mv", xavAirFuncallMvPath())
  ];
}

/** Construct a kind-matched failure result vector when a self-test worker throws or crashes on a job. */
/** @param {string} msg */
function xavStCrashRes(kind, msg) {
  if ((al_eq(kind, sym("neg-air")) || al_eq(kind, sym("gcd")) || al_eq(kind, sym("sh")))) {
    return [null, 0n, 0n, null, msg];
  } else if (al_eq(kind, sym("enc"))) {
    return [null, msg, null];
  } else {
    return [null, msg, 0n, 0n, 0n];
  }
}

/** Check malformed module boundaries without changing the numbered negative corpus or its manifest. */
// local
/** @param {readonly unknown[]} rtTbls @returns {(string | null)} */
function xavStShapeErrors(rtTbls) {
  const [ok1, err1, _a1, _f1, _i1] = xavVerifyAirFormRt([
  sym("air-module"),
  sym("r12"),
  [
    sym("func"),
    sym("same"),
    null,
    sym("->"),
    [sym("val")],
    [sym("block"), sym("entry"), null, [sym("ret"), null]]
  ],
  [
    sym("func"),
    sym("same"),
    null,
    sym("->"),
    [sym("val")],
    [sym("block"), sym("entry"), null, [sym("ret"), null]]
  ]
], rtTbls);
  const [ok2, err2, _a2, _f2, _i2] = xavVerifyAirFormRt([sym("xa-air-mir-dump"), sym("air"), null, null, null], rtTbls);
  if ((al_truthy(ok1) || (!(al_equal(err1, "duplicate AIR function name: same"))))) {
    return "duplicate AIR function was not rejected";
  } else if ((al_truthy(ok2) || (!(al_equal(err2, "empty xa-air-mir-dump (no AIR or MIR input)"))))) {
    return "empty AIR/MIR dump was not rejected";
  } else {
    return null;
  }
}

/**
 * Execute one parallel self-test work unit (`'air`, `'air-o2`, `'gcd`, `'sh`, `'enc`, or `'neg-air`: the fault
 * injections, then the positive MIR fixtures and module-shape checks) using shared runtime tables.
 */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @caps (!fs !exec !try) */
function xavStRunOneRaw(job, comp, td, rtTbls, verbose) {
  const kind = al_at(job, 0n);
  if (al_eq(kind, sym("air"))) {
    const path = al_at(job, 2n);
    const tag = al_at(job, 3n);
    const m4bP = al_at(job, 4n);
    if ((!al_truthy(xavFileExistsP(path)))) {
      return [null, ("AIR self-test target missing: " + path), 0n, 0n, 0n];
    } else {
      const [ok, msg, af, mf, mi] = xavVerifyLispAirRt(comp, path, td, tag, m4bP, rtTbls);
      return [ok, msg, af, mf, mi];
    }
  } else if (al_eq(kind, sym("air-o2"))) {
    const path = al_at(job, 2n);
    const tag = al_at(job, 3n);
    if ((!al_truthy(xavFileExistsP(path)))) {
      return [null, ("AIR -O2 self-test target missing: " + path), 0n, 0n, 0n];
    } else {
      const [ok, msg, af, mf, mi] = xavVerifyLispAirO2Rt(comp, path, td, tag, rtTbls);
      return [ok, msg, af, mf, mi];
    }
  } else if (al_eq(kind, sym("gcd"))) {
    const cases = xavGcdUnitCases();
    const [ok, ncnt, logs, err] = xavRunGcdUnitsRtLoop(cases, comp, 0n, verbose, null);
    return [ok, ncnt, xavListLen(cases), logs, err];
  } else if (al_eq(kind, sym("sh"))) {
    const cases = xavShUnitCases();
    const [ok, ncnt, logs, err] = xavRunShUnitsRtLoop(cases, comp, rtTbls, 0n, verbose, null);
    return [ok, ncnt, xavListLen(cases), logs, err];
  } else if (al_eq(kind, sym("enc"))) {
    const [ok, msg, skipMsg] = xavRunCheckEncoderQuiet(comp, td);
    return [ok, msg, skipMsg];
  } else if (al_eq(kind, sym("neg-air"))) {
    const negs = xavAirNegativeTests();
    const [ok, ncnt, logs, err] = xavRunAirNegRtLoop(negs, rtTbls, 0n, verbose, null);
    if ((ok === null)) {
      return [ok, ncnt, xavListLen(negs), logs, err];
    } else {
      const shapeError = xavStShapeErrors(rtTbls);
      if ((!(shapeError === null))) {
        return [null, ncnt, xavListLen(negs), logs, shapeError];
      } else {
        const [pok, plogs, perr] = xavRunAirPosRtLoop(xavAirMirPositiveTests(), rtTbls, verbose, null);
        return [pok, ncnt, xavListLen(negs), xavAppendFast(logs, plogs), perr];
      }
    }
  } else {
    return [null, ("unknown self-test job kind: " + al_str(kind))];
  }
}

/** Execute one parallel self-test work unit under `xa-try`, converting exceptions into kind-matched failure vectors. */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @caps (!fs !exec !try) @returns {readonly unknown[]} */
function xavStRunOne(job, comp, td, rtTbls, verbose) {
  const kind = al_at(job, 0n);
  const tr = xaTry(
    (() => {
      return xavStRunOneRaw(job, comp, td, rtTbls, verbose);
    })
  );
  if ((vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))) {
    return al_at(tr, 1n);
  } else {
    return xavStCrashRes(kind, ("verifier exception: " + al_str(al_at(tr, 1n))));
  }
}

/** OS-thread worker actor executing self-test verification jobs until receiving nil, isolating job exceptions via `xa-try`. */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @caps (!actors !fs !exec !try) */
function xavStWorker(parent, comp, td, rtTbls, verbose) {
  const job = recv();
  if ((job === null)) {
    return null;
  } else {
    const jkey = al_at(job, 1n);
    const res = xavStRunOne(job, comp, td, rtTbls, verbose);
    send(parent, [sym("xav-ok"), self(), jkey, res]);
    return xavStWorker(parent, comp, td, rtTbls, verbose);
  }
}

/** Spawn and monitor `n` OS-thread worker actors for parallel verifier self-test execution. */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @param {bigint} n @caps (!actors !fs !exec !try) */
function xavStSpawnWorkers(parent, comp, td, rtTbls, verbose, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xavStWorker, [parent, comp, td, rtTbls, verbose]);
    monitor(pid);
    return xavStSpawnWorkers(parent, comp, td, rtTbls, verbose, al_wrap((n - 1n)), cons(pid, acc));
  }
}

/** Build initial live-worker PID membership set for filtering monitor `down` notices. */
function xavStInitLive(pids, m) {
  if ((pids === null)) {
    return m;
  } else {
    return xavStInitLive(tail(pids), mapPut(m, head(pids), true));
  }
}

/** Deal the initial wave of self-test jobs to spawned worker actors, recording active job vectors and shutting down excess workers. */
/** @param {readonly Pid[]} pids @param {readonly unknown[]} jobs @param {bigint} pend @param {ReadonlyMap<Pid, readonly unknown[]>} active @caps !actors @returns {[readonly unknown[], bigint, ReadonlyMap<Pid, readonly unknown[]>]} */
function xavStDispatchInit(pids, jobs, pend, active) {
  if ((pids === null)) {
    return [jobs, pend, active];
  } else if ((jobs === null)) {
    send(head(pids), null);
    return xavStDispatchInit(tail(pids), null, pend, active);
  } else {
    const wpid = head(pids);
    const job = head(jobs);
    send(wpid, job);
    return xavStDispatchInit(tail(pids), tail(jobs), al_wrap((pend + 1n)), mapPut(active, wpid, job));
  }
}

/** Mark remaining queued jobs with kind-matched crash failure vectors if all monitored workers die before draining the queue. */
function xavStFailQueued(remJobs, reason, resMap) {
  if ((remJobs === null)) {
    return resMap;
  } else {
    const job = head(remJobs);
    const kind = al_at(job, 0n);
    const jkey = al_at(job, 1n);
    return xavStFailQueued(tail(remJobs), reason, mapPut(resMap, jkey, xavStCrashRes(kind, ("verifier worker crashed: " + al_str(reason)))));
  }
}

/** Coordinator loop collecting worker completions and draining monitored `down` notices until all live workers exit. */
/** @param {bigint} pending @param {bigint} alive @caps !actors */
function xavStPoolLoop(remJobs, pending, alive, resMap, active, live) {
  if (((pending <= 0n) && (alive <= 0n))) {
    return resMap;
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("down")) && live.has(nth(1n, msg)))) {
      const wpid = nth(1n, msg);
      const reason = nth(2n, msg);
      const job = active.get(wpid);
      const nlive = mapDel(live, wpid);
      const nalive = al_wrap((alive - 1n));
      if ((job === null)) {
        return xavStPoolLoop(remJobs, pending, nalive, resMap, active, nlive);
      } else {
        const nactive = mapDel(active, wpid);
        const kind = al_at(job, 0n);
        const jkey = al_at(job, 1n);
        const nrmap = mapPut(resMap, jkey, xavStCrashRes(kind, ("verifier worker crashed: " + al_str(reason))));
        const npend = al_wrap((pending - 1n));
        if (((npend <= 0n) && pairp(remJobs))) {
          return xavStPoolLoop(null, 0n, nalive, xavStFailQueued(remJobs, reason, nrmap), nactive, nlive);
        } else {
          return xavStPoolLoop(remJobs, npend, nalive, nrmap, nactive, nlive);
        }
      }
    } else if ((vecp(msg) &&
      (al_len(msg) === 4n) &&
      al_eq(al_at(msg, 0n), sym("xav-ok")) &&
      live.has(al_at(msg, 1n)))) {
      const wpid = al_at(msg, 1n);
      const jkey = al_at(msg, 2n);
      const nrmap = mapPut(resMap, jkey, al_at(msg, 3n));
      const nactive = (active.has(wpid) ? mapDel(active, wpid) : active);
      if ((remJobs === null)) {
        send(wpid, null);
        return xavStPoolLoop(null, al_wrap((pending - 1n)), alive, nrmap, nactive, live);
      } else {
        const njob = head(remJobs);
        send(wpid, njob);
        return xavStPoolLoop(tail(remJobs), pending, alive, nrmap, mapPut(nactive, wpid, njob), live);
      }
    } else {
      return xavStPoolLoop(remJobs, pending, alive, resMap, active, live);
    }
  }
}

/** Execute a list of self-test jobs sequentially into a key-indexed result map (used when `--jobs 1`). */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @caps (!fs !exec !try) */
function xavStRunSerial(jobList, comp, td, rtTbls, verbose, resMap) {
  if ((jobList === null)) {
    return resMap;
  } else {
    const job = head(jobList);
    const res = xavStRunOne(job, comp, td, rtTbls, verbose);
    return xavStRunSerial(tail(jobList), comp, td, rtTbls, verbose, mapPut(resMap, al_at(job, 1n), res));
  }
}

/** Run a list of self-test jobs serially (when `jobs <= 1`) or across up to `jobs` monitored worker actors. */
/** @param {string} comp @param {string} td @param {readonly unknown[]} rtTbls @param {bigint} jobs @caps (!fs !exec !actors !try) */
function xavStRunPool(jobList, comp, td, rtTbls, verbose, jobs) {
  const nj = xavListLen(jobList);
  if ((nj === 0n)) {
    return new Map();
  } else if ((jobs <= 1n)) {
    return xavStRunSerial(jobList, comp, td, rtTbls, verbose, new Map());
  } else {
    const nw = ((jobs < nj) ? jobs : nj);
    const pids = xavStSpawnWorkers(self(), comp, td, rtTbls, verbose, nw, null);
    const live0 = xavStInitLive(pids, new Map());
    const [rem, pend, active] = xavStDispatchInit(pids, jobList, 0n, new Map());
    return xavStPoolLoop(rem, pend, nw, new Map(), active, live0);
  }
}

/** Aggregate AIR positive target results (AIR and AIR m4b) from the parallel result map in canonical order. */
/** @param {XaiStrPairList} targets @param {bigint} totAf @param {bigint} totMf @param {bigint} totMi @caps !io */
function xavCollectAirPos(targets, rmap, totAf, totMf, totMi, verbose) {
  if ((targets === null)) {
    return [true, totAf, totMf, totMi, null];
  } else {
    const ent = head(targets);
    const tag = head(ent);
    const path = tail(ent);
    const r1 = rmap.get(("air:" + tag + ":air"));
    const r2 = rmap.get(("air:" + tag + ":m4b"));
    if (((r1 === null) || (al_at(r1, 0n) === null))) {
      return [null, totAf, totMf, totMi, (path + " (AIR): " + ((r1 === null) ? "missing worker result" : al_at(r1, 1n)))];
    } else {
      if (al_truthy(verbose)) {
        print(("  [OK] " + path + " AIR: air_fns=" + al_str(al_at(r1, 2n)) + " mir_fns=" + al_str(al_at(r1, 3n)) + " mir_insts=" + al_str(al_at(r1, 4n))));
      }
      if (((r2 === null) || (al_at(r2, 0n) === null))) {
        return [null, totAf, totMf, totMi, (path + " (AIR m4b): " + ((r2 === null) ? "missing worker result" : al_at(r2, 1n)))];
      } else {
        if (al_truthy(verbose)) {
          print(("  [OK] " + path + " AIR m4b: air_fns=" + al_str(al_at(r2, 2n)) + " mir_fns=" + al_str(al_at(r2, 3n)) + " mir_insts=" + al_str(al_at(r2, 4n))));
        }
        return xavCollectAirPos(tail(targets), rmap, al_wrap((totAf + al_wrap((al_at(r1, 2n) + al_at(r2, 2n))))), al_wrap((totMf + al_wrap((al_at(r1, 3n) + al_at(r2, 3n))))), al_wrap((totMi + al_wrap((al_at(r1, 4n) + al_at(r2, 4n))))), verbose);
      }
    }
  }
}

/**
 * The positive AIR targets whose `-O2` MIR (running GC slot counts) is within the verifier's model
 * (bench/mini_alien.aln's `-O2` MIR has cross-function conditional tail jumps the MIR verifier does not model).
 */
/** @returns {XaiStrPairList} */
function xavAirO2SelfTestTargets() {
  return [
    cons("hello_pure", "examples/hello_pure.aln"),
    cons("multicore_actors", "examples/multicore_actors.aln"),
    cons("verif_targets", "bench/verify/verif_targets.aln"),
    cons("funcall_mv", xavAirFuncallMvPath())
  ];
}

/** Collect the positive AIR, M4b and -O2 target results, totaling the verified AIR and MIR counts. */
/** @param {XaiStrPairList} targets @param {bigint} totAf @param {bigint} totMf @param {bigint} totMi @caps !io */
function xavCollectAirO2(targets, rmap, totAf, totMf, totMi, verbose) {
  const [okP, af, mf, mi, errP] = xavCollectAirPos(xavAirSelfTestTargets(), rmap, totAf, totMf, totMi, verbose);
  if ((okP === null)) {
    return [null, af, mf, mi, errP];
  } else {
    return xavCollectAirO2Loop(targets, rmap, af, mf, mi, verbose);
  }
}

/** Fold the `-O2` AIR target results into the running totals, failing on the first missing or failed result. */
/** @param {XaiStrPairList} targets @param {bigint} totAf @param {bigint} totMf @param {bigint} totMi @caps !io */
function xavCollectAirO2Loop(targets, rmap, totAf, totMf, totMi, verbose) {
  if ((targets === null)) {
    return [true, totAf, totMf, totMi, null];
  } else {
    const ent = head(targets);
    const r = rmap.get(("air:" + head(ent) + ":o2"));
    if (((r === null) || (al_at(r, 0n) === null))) {
      return [null, totAf, totMf, totMi, (tail(ent) + " (AIR -O2): " + ((r === null) ? "missing worker result" : al_at(r, 1n)))];
    } else {
      if (al_truthy(verbose)) {
        print(("  [OK] " + tail(ent) + " AIR -O2: air_fns=" + al_str(al_at(r, 2n)) + " mir_fns=" + al_str(al_at(r, 3n)) + " mir_insts=" + al_str(al_at(r, 4n))));
      }
      return xavCollectAirO2Loop(tail(targets), rmap, al_wrap((totAf + al_at(r, 2n))), al_wrap((totMf + al_at(r, 3n))), al_wrap((totMi + al_at(r, 4n))), verbose);
    }
  }
}

/**
 * Final self-test summary: fail when the xa-gcd-run unit job `rg` or the stub-hoist pass unit job `rs` failed
 * (printing their logs), else join the AIR part HEAD, both unit counts and the encoder part REST.
 */
/** @param {string} head_2 @param {string} rest @caps !io */
function xavStGcdSummary(rg, rs, head_2, rest) {
  if ((rg === null)) {
    return [null, "xa-gcd-run unit checks: missing worker result"];
  } else if ((rs === null)) {
    return [null, "stub-hoist unit checks: missing worker result"];
  } else {
    if (pairp(al_at(rg, 3n))) {
      xavPrintLines(al_at(rg, 3n));
    }
    if (pairp(al_at(rs, 3n))) {
      xavPrintLines(al_at(rs, 3n));
    }
    if ((al_at(rg, 0n) === null)) {
      return [null, al_str(al_at(rg, 4n))];
    } else if ((al_at(rs, 0n) === null)) {
      return [null, al_str(al_at(rs, 4n))];
    } else {
      return [true, (head_2 + " gcd_units=" + al_str(al_at(rg, 1n)) + "/" + al_str(al_at(rg, 2n)) + " sh_units=" + al_str(al_at(rs, 1n)) + "/" + al_str(al_at(rs, 2n)) + " " + rest)];
    }
  }
}

/**
 * Collect one positive AIR regression source's (`tag`: reg_n22, reg_r3) AIR/M4b/AIR-O2 results from `rmap` and add
 * them to the running totals.
 */
/** @param {string} tag @param {bigint} af @param {bigint} mf @param {bigint} mi @caps !io */
function xavCollectAirReg(rmap, tag, af, mf, mi, verbose) {
  const r1 = rmap.get(("air:" + tag + ":air"));
  const r2 = rmap.get(("air:" + tag + ":m4b"));
  const r3 = rmap.get(("air:" + tag + ":o2"));
  if (((r1 === null) || (al_at(r1, 0n) === null))) {
    return [null, af, mf, mi, (tag + " (AIR): " + ((r1 === null) ? "missing worker result" : al_at(r1, 1n)))];
  } else if (((r2 === null) || (al_at(r2, 0n) === null))) {
    return [null, af, mf, mi, (tag + " (AIR m4b): " + ((r2 === null) ? "missing worker result" : al_at(r2, 1n)))];
  } else if (((r3 === null) || (al_at(r3, 0n) === null))) {
    return [null, af, mf, mi, (tag + " (AIR -O2): " + ((r3 === null) ? "missing worker result" : al_at(r3, 1n)))];
  } else {
    if (al_truthy(verbose)) {
      print(("  [OK] " + tag + " AIR: air_fns=" + al_str(al_at(r1, 2n)) + " mir_fns=" + al_str(al_at(r1, 3n)) + " mir_insts=" + al_str(al_at(r1, 4n))));
      print(("  [OK] " + tag + " AIR m4b: air_fns=" + al_str(al_at(r2, 2n)) + " mir_fns=" + al_str(al_at(r2, 3n)) + " mir_insts=" + al_str(al_at(r2, 4n))));
      print(("  [OK] " + tag + " AIR -O2: air_fns=" + al_str(al_at(r3, 2n)) + " mir_fns=" + al_str(al_at(r3, 3n)) + " mir_insts=" + al_str(al_at(r3, 4n))));
    }
    return [true, al_wrap((af + al_wrap((al_at(r1, 2n) + al_wrap((al_at(r2, 2n) + al_at(r3, 2n))))))), al_wrap((mf + al_wrap((al_at(r1, 3n) + al_wrap((al_at(r2, 3n) + al_at(r3, 3n))))))), al_wrap((mi + al_wrap((al_at(r1, 4n) + al_wrap((al_at(r2, 4n) + al_at(r3, 4n))))))), null];
  }
}

/** Collect the reg_tailfall AIR / AIR-M4b results (conditional tail jcc to another function's entry) into the totals. */
/** @param {bigint} af @param {bigint} mf @param {bigint} mi @caps !io */
function xavCollectAirRegTailfall(rmap, af, mf, mi, verbose) {
  const r1 = rmap.get("air:reg_tailfall:air");
  const r2 = rmap.get("air:reg_tailfall:m4b");
  if (((r1 === null) || (al_at(r1, 0n) === null))) {
    return [null, af, mf, mi, ("reg_tailfall (AIR): " + ((r1 === null) ? "missing worker result" : al_at(r1, 1n)))];
  } else if (((r2 === null) || (al_at(r2, 0n) === null))) {
    return [null, af, mf, mi, ("reg_tailfall (AIR m4b): " + ((r2 === null) ? "missing worker result" : al_at(r2, 1n)))];
  } else {
    if (al_truthy(verbose)) {
      print(("  [OK] reg_tailfall AIR: air_fns=" + al_str(al_at(r1, 2n)) + " mir_fns=" + al_str(al_at(r1, 3n)) + " mir_insts=" + al_str(al_at(r1, 4n))));
      print(("  [OK] reg_tailfall AIR m4b: air_fns=" + al_str(al_at(r2, 2n)) + " mir_fns=" + al_str(al_at(r2, 3n)) + " mir_insts=" + al_str(al_at(r2, 4n))));
    }
    return [true, al_wrap((af + al_wrap((al_at(r1, 2n) + al_at(r2, 2n))))), al_wrap((mf + al_wrap((al_at(r1, 3n) + al_at(r2, 3n))))), al_wrap((mi + al_wrap((al_at(r1, 4n) + al_at(r2, 4n))))), null];
  }
}

/** Collect all positive AIR regression sources (reg_n22, reg_r3, reg_mulfx, reg_tailfall) into the running AIR totals. */
/** @param {bigint} af @param {bigint} mf @param {bigint} mi @caps !io */
function xavCollectAirRegs(rmap, af, mf, mi, verbose) {
  const [ok1, af1, mf1, mi1, err1] = xavCollectAirReg(rmap, "reg_n22", af, mf, mi, verbose);
  if ((ok1 === null)) {
    return [null, af1, mf1, mi1, err1];
  } else {
    const [ok2, af2, mf2, mi2, err2] = xavCollectAirReg(rmap, "reg_r3", af1, mf1, mi1, verbose);
    if ((ok2 === null)) {
      return [null, af2, mf2, mi2, err2];
    } else {
      const [ok3, af3, mf3, mi3, err3] = xavCollectAirReg(rmap, "reg_mulfx", af2, mf2, mi2, verbose);
      if ((ok3 === null)) {
        return [null, af3, mf3, mi3, err3];
      } else {
        return xavCollectAirRegTailfall(rmap, af3, mf3, mi3, verbose);
      }
    }
  }
}

/**
 * Direct unit checks of the compiler's running GC slot count pass (xa-gcd-run): (name args expected), ARGS the
 * --args list (chunks ns base dnew dold nogc cold) and EXPECTED its printed (initmask plan count) result.
 */
function xavGcdUnitCases() {
  return [
    [
      "gcd-jt-unrelated-jmpr",
      "((((3 5 -40 0) (9 \"rt_b_cons\") (15 10 \"jtbl\") (0 \"L_ind\") (60 11) (0 \"L_a\") (4 0 8) (7 \"L_end\") (0 \"L_b\") (2 0 5 -40) (0 \"L_end\") (2 15 5 -32) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\")) nil nil 1000)",
      "(0 ((1 0 4)) 3)"
    ],
    [
      "gcd-jt-exact",
      "((((4 0 8) (9 \"rt_b_cons\") (15 1 \"jtbl\") (44 2 1 0) (60 2) (0 \"L_a\") (2 0 5 -40) (1 4 5) (19 5) (21) (0 \"L_b\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\") (47 \"L_b\")) nil nil 1000)",
      "(8 ((1 0 4) (12 0 4)) 3)"
    ],
    [
      "gcd-simd-store-width",
      "((((98 5 -48 0) (9 \"rt_b_cons\") (1 4 5) (19 5) (21))) 4 3 nil nil nil 1000)",
      "nil"
    ],
    [
      "gcd-raw-immediate-store",
      "((((142 5 -40 1) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
      "nil"
    ],
    [
      "gcd-staged-window",
      "((((3 5 -48 0) (3 5 -40 0) (4 7 2) (14 6 5 -48) (9 \"rt_b_list\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
      "(0 ((3 0 5)) 3)"
    ],
    [
      "gcd-loop-floor",
      "((((0 \"L\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
      "(8 nil 4)"
    ],
    [
      "gcd-cold-path-store",
      "((((0 \"L\") (3 5 -40 0) (5 \"ne\" \"C\") (0 \"K\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21) (0 \"C\") (9 \"rt_b_cons\") (7 \"K\"))) 5 3 nil nil nil 9)",
      "(0 ((10 0 4)) 3)"
    ],
    [
      "gcd-staged-window-gc-rw",
      "((((3 5 -56 10) (14 7 5 -40) (2 9 5 -56) (3 5 -64 9) (9 \"rt_b_list\") (2 0 5 -64) (1 4 5) (19 5) (21))) 7 3 nil nil nil 1000)",
      "nil"
    ],
    [
      "gcd-active-lea-rsp",
      "((((3 5 -40 0) (14 6 4 8) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
      "nil"
    ]
  ];
}

/**
 * Run every xa-gcd-run unit check against the compiler, collecting log lines instead of printing (worker-safe):
 * (values ok-p passed logs err), failing on the first mismatch.
 */
/** @param {string} comp @param {bigint} cnt @caps !exec */
function xavRunGcdUnitsRtLoop(cases, comp, cnt, verbose, logsRev) {
  if ((cases === null)) {
    return [true, cnt, reverse(logsRev), null];
  } else {
    const c = head(cases);
    const name = nth(0n, c);
    const [ok, out] = xavRunCmd([comp, "--call", "xa-gcd-run", "--args", nth(1n, c)], name);
    if ((ok === null)) {
      return [null, cnt, reverse(logsRev), ("gcd unit check " + name + ": " + out)];
    } else if ((!(al_equal(xavTrim(out), nth(2n, c))))) {
      return [null, cnt, reverse(logsRev), ("gcd unit check " + name + ": expected " + nth(2n, c) + " got " + xavTrim(out))];
    } else {
      return xavRunGcdUnitsRtLoop(tail(cases), comp, al_wrap((cnt + 1n)), verbose, (al_truthy(verbose) ? cons(("  [OK] " + name + " -> " + xavTrim(out)), logsRev) : logsRev));
    }
  }
}

/** Counted two-slot frame prologue shared by the stub-hoist pass units: `push-i 2` and two nil-initialized GC slots. */
/** @returns {readonly unknown[]} */
function xavShPro2() {
  return [[0n, "xfn_p"], [18n, 5n], [1n, 5n, 4n], [20n, 2n], [20n, 7n], [20n, 7n], [12n, 4n, 16n]];
}

/**
 * Stub-hoist pass units `(name gc-count mir hoisted-p)` over verifier-clean functions. The six fixnum-guard hazards
 * (a GC-root or raw-area store above `test r, 7`, an `or`/`and`/reload guard split, a copy across an implied
 * `test f, f` guard) must stay unrewritten, and two `sete`-function copies whose implied proof an in-block write
 * kills (a `cmov` of the flag, a reload of the copied register) must still hoist.
 */
/** @returns {readonly unknown[]} */
function xavShUnitCases() {
  return [
    [
      "sh-fx-groot",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 0n, 7n],
        [4n, 11n, 3n],
        [37n, 0n, 11n],
        [13n, 0n, 7n],
        [5n, "e", ".Ls"],
        [142n, 5n, -24n, 7n],
        [9n, "rt_b_cons"],
        [7n, ".Lt"],
        [0n, ".Ls"],
        [3n, 5n, -24n, 0n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [9n, "rt_b_cons"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      null
    ],
    [
      "sh-fx-or",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 6n, 7n],
        [4n, 11n, 3n],
        [37n, 6n, 11n],
        [1n, 0n, 7n],
        [25n, 0n, 6n],
        [13n, 0n, 7n],
        [5n, "e", ".Ls"],
        [4n, 8n, 7n],
        [9n, "rt_b_cons"],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [4n, 8n, 16n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [3n, 5n, -24n, 6n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      null
    ],
    [
      "sh-fx-and",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 6n, 7n],
        [4n, 11n, 3n],
        [37n, 6n, 11n],
        [1n, 0n, 6n],
        [31n, 0n, 7n],
        [28n, 0n, 0n],
        [5n, "ne", ".Ls"],
        [3n, 5n, -24n, 6n],
        [9n, "rt_b_cons"],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [4n, 8n, 16n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [9n, "rt_b_cons"],
        [7n, ".Lend"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      null
    ],
    [
      "sh-fx-rld",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [3n, 5n, -24n, 7n],
        [2n, 1n, 5n, -24n],
        [13n, 1n, 7n],
        [5n, "e", ".Ls"],
        [4n, 8n, 7n],
        [9n, "rt_b_cons"],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [4n, 8n, 16n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [2n, 0n, 5n, -24n],
        [4n, 11n, 3n],
        [37n, 0n, 11n],
        [3n, 5n, -16n, 0n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      null
    ],
    [
      "sh-fx-impl2",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 6n, 7n],
        [4n, 11n, 3n],
        [37n, 6n, 11n],
        [1n, 1n, 6n],
        [31n, 1n, 7n],
        [140n, "e", 2n],
        [141n, 2n],
        [7n, ".L2"],
        [0n, ".L2"],
        [28n, 2n, 2n],
        [5n, "ne", ".Ls"],
        [4n, 8n, 7n],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [1n, 8n, 6n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [3n, 5n, -24n, 8n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      null
    ],
    [
      "sh-fx-rawslot",
      4n,
      [
        [0n, "xfn_p"],
        [18n, 5n],
        [1n, 5n, 4n],
        [20n, 4n],
        [20n, 7n],
        [20n, 7n],
        [20n, 7n],
        [20n, 7n],
        [12n, 4n, 16n],
        [0n, ".L1"],
        [1n, 0n, 7n],
        [4n, 11n, 3n],
        [37n, 0n, 11n],
        [13n, 0n, 7n],
        [5n, "e", ".Ls"],
        [3n, 5n, -56n, 6n],
        [9n, "rt_b_cons"],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [3n, 5n, -56n, 0n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [4n, 2n, 8n],
        [2n, 1n, 5n, -56n],
        [3n, 5n, -40n, 1n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ],
      null
    ],
    [
      "sh-sete-cmov",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 6n, 7n],
        [4n, 11n, 3n],
        [37n, 6n, 11n],
        [1n, 1n, 6n],
        [31n, 1n, 7n],
        [140n, "e", 2n],
        [141n, 2n],
        [7n, ".L2"],
        [0n, ".L2"],
        [76n, "ne", 2n, 7n],
        [28n, 2n, 2n],
        [5n, "ne", ".Ls"],
        [4n, 8n, 7n],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [1n, 8n, 7n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [3n, 5n, -24n, 8n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      true
    ],
    [
      "sh-sete-reload",
      2n,
      xavAppendFast(xavShPro2(), [
        [0n, ".L1"],
        [1n, 6n, 7n],
        [4n, 11n, 3n],
        [37n, 6n, 11n],
        [1n, 1n, 6n],
        [31n, 1n, 7n],
        [140n, "e", 2n],
        [141n, 2n],
        [7n, ".L2"],
        [0n, ".L2"],
        [2n, 6n, 5n, -16n],
        [28n, 2n, 2n],
        [5n, "ne", ".Ls"],
        [4n, 8n, 7n],
        [7n, ".Lend"],
        [0n, ".Ls"],
        [1n, 8n, 6n],
        [7n, ".Lt"],
        [0n, ".Lt"],
        [3n, 5n, -24n, 8n],
        [9n, "rt_b_cons"],
        [0n, ".Lend"],
        [1n, 4n, 5n],
        [19n, 5n],
        [21n]
      ]),
      true
    ]
  ];
}

/** One MIR function wrapped as the xa-air-mir-dump form the verifier checks (frame metadata `gc-count`, 80, guarded). */
/** @param {readonly unknown[]} mir @param {bigint} ngc @returns {readonly unknown[]} */
function xavShDump(mir, ngc) {
  return [sym("xa-air-mir-dump"), "sh", null, null, [["xfn_p", ngc, 80n, true, mir, null]]];
}

/**
 * Check one stub-hoist pass unit end to end: the fixture verifies, the live compiler's `xa-be-x64-stub-hoist` output
 * still verifies, and the pass rewrote the fixture exactly when expected. Returns nil or an error message.
 */
/** @param {string} comp @param {readonly unknown[]} rtTbls @caps (!exec !try) @returns {(string | null)} */
function xavShUnitErr(c, comp, rtTbls) {
  const name = nth(0n, c);
  const ngc = nth(1n, c);
  const mir = nth(2n, c);
  const [ok0, msg0, _a0, _f0, _i0] = xavVerifyAirFormRt(xavShDump(mir, ngc), rtTbls);
  if ((ok0 === null)) {
    return (name + ": fixture is not verifier-clean (" + msg0 + ")");
  } else {
    const [okc, out] = xavRunCmd([comp, "--call", "xa-be-x64-stub-hoist", "--args", ("(" + al_str(mir) + " nil nil -1000000000)")], name);
    if ((okc === null)) {
      return (name + ": " + out);
    } else {
      const pr = xaTry(
        (() => {
          return parseLisp(out);
        })
      );
      if ((!(vecp(pr) &&
        al_eq(al_at(pr, 0n), sym("ok")) &&
        pairp(al_at(pr, 1n)) &&
        pairp(head(al_at(pr, 1n)))))) {
        return (name + ": unreadable stub-hoist output " + xavTrunc(out, 120n));
      } else {
        const res = head(al_at(pr, 1n));
        const hoisted = al_bool((!(al_equal(res, mir))));
        const [ok1, msg1, _a1, _f1, _i1] = xavVerifyAirFormRt(xavShDump(res, ngc), rtTbls);
        if ((ok1 === null)) {
          return (name + ": stub-hoist output fails verification: " + msg1);
        } else if ((!(al_eq(hoisted, nth(3n, c))))) {
          return (name + ": stub-hoist " + (al_truthy(hoisted) ? "rewrote" : "refused") + " the fixture (expected " + (al_truthy(nth(3n, c)) ? "a hoist" : "no rewrite") + ")");
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Run every stub-hoist pass unit against the compiler, collecting log lines instead of printing (worker-safe):
 * (values ok-p passed logs err), failing on the first mismatch.
 */
/** @param {string} comp @param {readonly unknown[]} rtTbls @param {bigint} cnt @caps (!exec !try) */
function xavRunShUnitsRtLoop(cases, comp, rtTbls, cnt, verbose, logsRev) {
  if ((cases === null)) {
    return [true, cnt, reverse(logsRev), null];
  } else {
    const e = xavShUnitErr(head(cases), comp, rtTbls);
    if ((!(e === null))) {
      return [null, cnt, reverse(logsRev), ("stub-hoist unit " + e)];
    } else {
      return xavRunShUnitsRtLoop(tail(cases), comp, rtTbls, al_wrap((cnt + 1n)), verbose, (
        al_truthy(verbose)
          ? cons(("  [OK] " + nth(0n, head(cases)) + " -> output verifies"), logsRev)
          : logsRev
      ));
    }
  }
}

/**
 * Self-test driver: run the AIR/MIR positive targets (5x2 + 4x `-O2` + the N-22/R3/mul-fx/tailfall regressions), the
 * AIR fault-injection negative tests, the xa-gcd-run unit checks, the stub-hoist pass units, and the encoder
 * cross-check in parallel LPT order.
 */
/** @param {string} comp @param {string} td @param {bigint} jobs @caps (!io !fs !exec !actors !try) */
function xavRunSelfTest(comp, td, verbose, jobs) {
  const rtTbls = xavMakeRtTables();
  const n22Lp = xavWriteN22Reg(td);
  const r3Lp = xavWriteR3Reg(td);
  const tfLp = xavWriteTailfallReg(td);
  const allJobs = [
    [sym("air"), "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", null],
    [sym("air"), "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true],
    [sym("enc"), "enc"],
    [sym("air"), "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", null],
    [
      sym("air"),
      "air:multicore_actors:air",
      "examples/multicore_actors.aln",
      "multicore_actors_air",
      null
    ],
    [sym("air"), "air:verif_targets:air", "bench/verify/verif_targets.aln", "verif_targets_air", null],
    [sym("air"), "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true],
    [
      sym("air"),
      "air:multicore_actors:m4b",
      "examples/multicore_actors.aln",
      "multicore_actors_m4b",
      true
    ],
    [sym("air"), "air:verif_targets:m4b", "bench/verify/verif_targets.aln", "verif_targets_m4b", true],
    [sym("air-o2"), "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"],
    [
      sym("air-o2"),
      "air:multicore_actors:o2",
      "examples/multicore_actors.aln",
      "multicore_actors_air_o2"
    ],
    [sym("air-o2"), "air:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_air_o2"],
    [sym("air"), "air:reg_n22:air", n22Lp, "reg_n22_air", null],
    [sym("air"), "air:reg_n22:m4b", n22Lp, "reg_n22_m4b", true],
    [sym("air-o2"), "air:reg_n22:o2", n22Lp, "reg_n22_air_o2"],
    [sym("air"), "air:reg_r3:air", r3Lp, "reg_r3_air", null],
    [sym("air"), "air:reg_r3:m4b", r3Lp, "reg_r3_m4b", true],
    [sym("air-o2"), "air:reg_r3:o2", r3Lp, "reg_r3_air_o2"],
    [sym("air"), "air:reg_tailfall:air", tfLp, "reg_tailfall_air", null],
    [sym("air"), "air:reg_tailfall:m4b", tfLp, "reg_tailfall_m4b", true],
    [sym("air"), "air:reg_mulfx:air", xavAirMulfxPath(), "reg_mulfx_air", null],
    [sym("air"), "air:reg_mulfx:m4b", xavAirMulfxPath(), "reg_mulfx_m4b", true],
    [sym("air-o2"), "air:reg_mulfx:o2", xavAirMulfxPath(), "reg_mulfx_air_o2"],
    [sym("air"), "air:funcall_mv:air", xavAirFuncallMvPath(), "funcall_mv_air", null],
    [sym("air"), "air:funcall_mv:m4b", xavAirFuncallMvPath(), "funcall_mv_m4b", true],
    [sym("air-o2"), "air:funcall_mv:o2", xavAirFuncallMvPath(), "funcall_mv_air_o2"],
    [sym("gcd"), "gcd"],
    [sym("sh"), "sh"],
    [sym("neg-air"), "neg:air"]
  ];
  const rmap = xavStRunPool(allJobs, comp, td, rtTbls, verbose, jobs);
  const [okAp0, af0, mf0, mi0, errAp0] = xavCollectAirO2(xavAirO2SelfTestTargets(), rmap, 0n, 0n, 0n, verbose);
  if ((okAp0 === null)) {
    return [null, ("AIR verification failed: " + errAp0)];
  } else {
    const [okAp, af, mf, mi, errAp] = xavCollectAirRegs(rmap, af0, mf0, mi0, verbose);
    if ((okAp === null)) {
      return [null, ("AIR verification failed: " + errAp)];
    } else {
      const rnAir = rmap.get("neg:air");
      if ((rnAir === null)) {
        return [null, "AIR verification failed: missing negative test worker result"];
      } else {
        if (pairp(al_at(rnAir, 3n))) {
          xavPrintLines(al_at(rnAir, 3n));
        }
        if ((al_at(rnAir, 0n) === null)) {
          return [null, ("AIR verification failed: " + al_str(al_at(rnAir, 4n)))];
        } else {
          const renc = rmap.get("enc");
          if ((renc === null)) {
            return [null, "encoder cross-check failed: missing worker result"];
          } else {
            if (stringp(al_at(renc, 2n))) {
              print(al_at(renc, 2n));
            }
            if ((al_at(renc, 0n) === null)) {
              return [null, ("encoder cross-check failed: " + al_at(renc, 1n))];
            } else {
              return xavStGcdSummary(rmap.get("gcd"), rmap.get("sh"), ("targets=5x2+4xO2 air_fns=" + al_str(af) + " mir_fns=" + al_str(mf) + " mir_insts=" + al_str(mi) + " neg_rejected=" + al_str(al_at(rnAir, 1n)) + "/" + al_str(al_at(rnAir, 2n))), al_at(renc, 1n));
            }
          }
        }
      }
    }
  }
}

/**
 * The --self-test usage line, counted from the live suites so it cannot drift: AIR/M4b targets, -O2 AIR targets,
 * the AIR regress jobs (reg_n22, reg_r3 and reg_mulfx air/m4b/-O2, reg_tailfall air/m4b), AIR negatives, gcd units
 * and stub-hoist pass units.
 */
/** @returns {string} */
function xavSelfTestUsage() {
  return ("  --self-test         Run AIR/MIR (" + al_str(xavListLen(xavAirSelfTestTargets())) + "x2+" + al_str(xavListLen(xavAirO2SelfTestTargets())) + "xO2 + 11 regress + " + al_str(xavListLen(xavAirNegativeTests())) + " neg), " + al_str(xavListLen(xavGcdUnitCases())) + " gcd + " + al_str(xavListLen(xavShUnitCases())) + " stub-hoist units & encoder cross-check");
}

/** Print CLI usage and option descriptions for alien-ir-verify. */
/** @caps !io */
function xavPrintHelp() {
  print("Alien Pure Native AIR/MIR CFG Verifier & 0..179 (177-Opcode) Encoder Cross-Checker");
  print("");
  print("Usage: alien-ir-verify [options]");
  print("  --file <aln>        Dump & verify AIR-H/AIR-L CFG/SSA/P1 and x86-64 MIR CFG/R1-R4 at -O1 and -O2");
  print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file");
  print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check");
  print(xavSelfTestUsage());
  print("  --jobs <N>          Parallel worker threads for --self-test (1..16, default: 8)");
  print("  --compiler <path>   Compiler binary (default: next to this executable)");
  print("  --verbose, -v       Print per-target verification details");
  print("  --help, -h          Show this help message");
  return 0n;
}

/**
 * Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
 * resolved), never CWD-relative: running a tool inside an untrusted checkout must not
 * execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
 * Find the index of the final '/' separator in a path string, or -1 if none.
 */
/** @param {string} s @param {bigint} i @returns {bigint} */
function xavLastSlash(s, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 47n)) {
    return i;
  } else {
    return xavLastSlash(s, al_wrap((i - 1n)));
  }
}

/** Resolve the directory containing the running verifier binary via /proc/$PPID/exe. */
/** @caps !exec */
function xavSelfDir() {
  const ex = sysExec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], "");
  const raw = nth(1n, ex);
  const n0 = al_len(raw);
  const out = (
    ((n0 > 0n) && (al_at(raw, al_wrap((n0 - 1n))) === 10n))
      ? al_sub(raw, 0n, al_wrap((n0 - 1n)))
      : raw
  );
  const n = al_len(out);
  if (((nth(0n, ex) === 0n) && (n > 1n) && (al_at(out, 0n) === 47n))) {
    const i = xavLastSlash(out, al_wrap((n - 1n)));
    if ((i > 0n)) {
      return al_sub(out, 0n, i);
    } else {
      return "/";
    }
  } else {
    return null;
  }
}

/** Build a sibling binary path under the verifier's own install directory. */
/** @param {string} name @returns {string} */
function xavDefaultPath(dir, name) {
  if ((dir === null)) {
    return "";
  } else if (al_equal(dir, "/")) {
    return ("/" + name);
  } else {
    return (dir + "/" + name);
  }
}

/** Populate the default sibling alien-compiler path when --compiler was not supplied. */
/** @param {XaiCfgMap} cfg @caps !exec @returns {XaiCfgMap} */
function xavFillDefaults(cfg) {
  if ((cfg.get("compiler") === null)) {
    return mapPut(cfg, "compiler", xavDefaultPath(xavSelfDir(), "alien-compiler"));
  } else {
    return cfg;
  }
}

/** Construct the default CLI configuration map before argument parsing. */
/** @returns {XaiCfgMap} */
function xavDefaultCfg() {
  const m = new Map();
  const m_2 = mapPut(m, "file", null);
  const m_3 = mapPut(m_2, "air-file", null);
  const m_4 = mapPut(m_3, "check-encoder", null);
  const m_5 = mapPut(m_4, "self-test", null);
  const m_6 = mapPut(m_5, "compiler", null);
  const m_7 = mapPut(m_6, "jobs", 8n);
  const m_8 = mapPut(m_7, "verbose", null);
  const m_9 = mapPut(m_8, "help", null);
  return m_9;
}

/** Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc */
function xavParsePosIntLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xavParsePosIntLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
    } else {
      return null;
    }
  }
}

/** Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags. */
/** @param {XaiStrList} args @param {XaiCfgMap} cfg @returns {[boolean, unknown]} */
function xavParseArgsLoop(args, cfg) {
  if ((args === null)) {
    return cons(true, cfg);
  } else {
    const a = head(args);
    const rem = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xavParseArgsLoop(rem, mapPut(cfg, "help", true));
    } else if ((al_equal(a, "--verbose") || al_equal(a, "-v"))) {
      return xavParseArgsLoop(rem, mapPut(cfg, "verbose", true));
    } else if (al_equal(a, "--check-encoder")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "check-encoder", true));
    } else if (al_equal(a, "--self-test")) {
      return xavParseArgsLoop(rem, mapPut(cfg, "self-test", true));
    } else if (al_equal(a, "--jobs")) {
      if ((rem === null)) {
        return cons(null, "missing value for --jobs");
      } else {
        const sv = head(rem);
        const jv = ((al_len(sv) === 0n) ? null : xavParsePosIntLoop(sv, 0n, al_len(sv), 0n));
        if (((jv === null) || (jv < 1n) || (jv > 16n))) {
          return cons(null, ("invalid --jobs value (expected 1..16): " + sv));
        } else {
          return xavParseArgsLoop(tail(rem), mapPut(cfg, "jobs", jv));
        }
      }
    } else if (al_equal(a, "--file")) {
      if ((rem === null)) {
        return cons(null, "missing value for --file");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "file", head(rem)));
      }
    } else if (al_equal(a, "--air-file")) {
      if ((rem === null)) {
        return cons(null, "missing value for --air-file");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "air-file", head(rem)));
      }
    } else if (al_equal(a, "--compiler")) {
      if ((rem === null)) {
        return cons(null, "missing value for --compiler");
      } else {
        return xavParseArgsLoop(tail(rem), mapPut(cfg, "compiler", head(rem)));
      }
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1. */
/** @param {boolean} okP @param {string} msg @caps (!io !fs-ro !exec) @returns {bigint} */
function xavFinish(td, t0, okP, msg) {
  const _rm = xavRmRf(td);
  const ms = xavMsSince(t0);
  if (al_truthy(okP)) {
    print(("IR-VERIFY PASS (" + al_str(ms) + " ms): " + msg));
    return 0n;
  } else {
    xavWriteStderr(("IR-VERIFY FAIL (" + al_str(ms) + " ms): " + msg + "\n"));
    return 1n;
  }
}

/** Verify a single .aln source file's AIR-H/AIR-L/MIR under AIR, AIR m4b, and AIR -O2. */
/** @param {XaiCfgMap} cfg @param {string} td @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xavRunFileMode(cfg, td, t0) {
  const comp = cfg.get("compiler");
  const lp = cfg.get("file");
  if ((!al_truthy(xavFileExistsP(lp)))) {
    return xavFinish(td, t0, null, ("source file not found: " + lp));
  } else {
    const rtTbls = xavMakeRtTables();
    const [ok1, m1, af1, mf1, mi1] = xavVerifyLispAirRt(comp, lp, td, "file_air", null, rtTbls);
    if ((ok1 === null)) {
      return xavFinish(td, t0, null, (lp + " (AIR): " + m1));
    } else {
      const [ok2, m2, af2, mf2, mi2] = xavVerifyLispAirRt(comp, lp, td, "file_m4b", true, rtTbls);
      if ((ok2 === null)) {
        return xavFinish(td, t0, null, (lp + " (AIR m4b): " + m2));
      } else {
        const [ok3, m3, af3, mf3, mi3] = xavVerifyLispAirO2Rt(comp, lp, td, "file_air_o2", rtTbls);
        if ((ok3 === null)) {
          return xavFinish(td, t0, null, (lp + " (AIR -O2): " + m3));
        } else {
          return xavFinish(td, t0, true, ("file=" + lp + " air(air_fns=" + al_str(af1) + ",mir_fns=" + al_str(mf1) + ",mir_insts=" + al_str(mi1) + ")" + " air-m4b(air_fns=" + al_str(af2) + ",mir_fns=" + al_str(mf2) + ",mir_insts=" + al_str(mi2) + ")" + " air-o2(air_fns=" + al_str(af3) + ",mir_fns=" + al_str(mf3) + ",mir_insts=" + al_str(mi3) + ")"));
        }
      }
    }
  }
}

/** Exported CLI entrypoint dispatching --air-file, --file, --check-encoder, and --self-test modes. */
/** @caps (!io !fs !exec !actors !try) */
function xaCliMain() {
  const t0 = sysTimeNs();
  const pres = xavParseArgsLoop(tail(sysArgv()), xavDefaultCfg());
  if ((head(pres) === null)) {
    return xavErr(tail(pres));
  } else {
    const cfg = xavFillDefaults(tail(pres));
    if (al_truthy(cfg.get("help"))) {
      return xavPrintHelp();
    } else if ((!(cfg.get("air-file") === null))) {
      const ap = cfg.get("air-file");
      const [ok, msg, af, mf, mi] = xavVerifyAirFile(ap);
      if (al_truthy(ok)) {
        return xavFinish(null, t0, true, ("air-file=" + ap + " air_fns=" + al_str(af) + " mir_fns=" + al_str(mf) + " mir_insts=" + al_str(mi)));
      } else {
        return xavFinish(null, t0, null, (ap + ": " + msg));
      }
    } else if ((al_truthy(cfg.get("self-test")) ||
      al_truthy(cfg.get("check-encoder")) ||
      (!(cfg.get("file") === null)))) {
      const comp = cfg.get("compiler");
      if ((!al_truthy(xavFileExistsP(comp)))) {
        return xavErr(("compiler not found: " + comp));
      } else {
        const tdRes = xavMktempDir();
        if ((head(tdRes) === null)) {
          return xavErr(tail(tdRes));
        } else {
          const td = tail(tdRes);
          if (al_truthy(cfg.get("self-test"))) {
            const [ok, msg] = xavRunSelfTest(comp, td, cfg.get("verbose"), cfg.get("jobs"));
            return xavFinish(td, t0, ok, msg);
          } else if (al_truthy(cfg.get("check-encoder"))) {
            const [ok, msg] = xavRunCheckEncoder(comp, td);
            return xavFinish(td, t0, ok, msg);
          } else {
            return xavRunFileMode(cfg, td, t0);
          }
        }
      }
    } else {
      xavPrintHelp();
      return 1n;
    }
  }
}

