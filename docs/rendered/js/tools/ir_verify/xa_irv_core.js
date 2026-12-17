// [Alien pure view (js) | 186 fns, 0 structs | 13 effectful]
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
function al_map_fold(fn, init, m) { // unordered fold calling fn(acc, k, v) for each entry
  if (typeof fn !== "function") throw new TypeError("map-fold: expected function");
  if (!(m instanceof Map)) throw new TypeError("map-fold: expected map");
  let acc = init;
  for (const [k, v] of m.entries()) acc = fn(acc, k, v);
  return acc;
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

/** @typedef {ReadonlyMap<string, string>} XaiStrStrMap */

/** @typedef {[string, string]} XaiStrPair */

/** @typedef {readonly XaiStrPair[]} XaiStrPairList */

/** @typedef {[bigint, bigint]} XaiIntPair */

/** @typedef {readonly XaiIntPair[]} XaiIntPairList */

/** @typedef {unknown} XaiRslotsMap */

/** @typedef {ReadonlyMap<bigint, unknown>} XaiRslotsOv */

/** @typedef {readonly XaiIntPair[]} XaiBlkVec */

/** @typedef {ReadonlyMap<bigint, readonly unknown[]>} XaiInstMap */

/** @typedef {readonly unknown[]} XaiInstVec */

/** @typedef {readonly unknown[]} XaiAmirSt */

/** @typedef {ReadonlyMap<bigint, XaiAmirSt>} XaiStateMap */

/** @typedef {ReadonlyMap<string, unknown>} XaiCfgMap */

/** @typedef {ReadonlyMap<string, string>} XaiSymCache */

/** @typedef {readonly XaiStrSet[]} XaiP1State */

/** @typedef {ReadonlyMap<bigint, XaiP1State>} XaiP1StateMap */

/** @typedef {[bigint, XaiIntList]} XaiRpoFrame */

/** @typedef {[bigint, XaiAmirSt]} XaiEdge */

/** @typedef {readonly XaiEdge[]} XaiEdgeList */

/** @template A @typedef {((a0: A) => boolean)} XaiPred */

/** @typedef {((a0: unknown) => [boolean, string])} XaiNegChecker */

/** @typedef {readonly [string, unknown][]} XaiNegCaseList */

/** Inline operand extractors for short IR instruction lists (avoid out-of-line rt_b_nth calls on hot paths). */
// macro
function xavI1(x) {
  return [sym("car"), [sym("cdr"), x]];
}

/** Extract 3rd element (index 2) of a proper instruction list via inline car/cdr loads. */
// macro
function xavI2(x) {
  return [sym("car"), [sym("cdr"), [sym("cdr"), x]]];
}

/** Extract 4th element (index 3) of a proper instruction list via inline car/cdr loads. */
// macro
function xavI3(x) {
  return [sym("car"), [sym("cdr"), [sym("cdr"), [sym("cdr"), x]]]];
}

/** Extract 5th element (index 4) of a proper instruction list via inline car/cdr loads. */
// macro
function xavI4(x) {
  return [sym("car"), [sym("cdr"), [sym("cdr"), [sym("cdr"), [sym("cdr"), x]]]]];
}

/** Extract 6th element (index 5) of a proper instruction list via inline car/cdr loads. */
// macro
function xavI5(x) {
  return [sym("car"), [sym("cdr"), [sym("cdr"), [sym("cdr"), [sym("cdr"), [sym("cdr"), x]]]]]];
}

/** Inline single-bit register mask (1 << r) for hot MIR dataflow loops. */
// macro
function xavBitm(r) {
  return [sym("fxshl"), 1n, r];
}

/** Inline bit-test predicate on an abstract-state flags word. */
// macro
function xavFlagPm(flags, bit) {
  return [sym("not"), [sym("fx="), [sym("fxand"), flags, bit], 0n]];
}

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

/** Tail-recursive proper-list length counter returning -1 on improper/dotted lists (4x unrolled). */
/** @param {bigint} acc @returns {bigint} */
function xavListLenLoop(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else if ((!pairp(xs))) {
    return -1n;
  } else {
    const t1 = tail(xs);
    if ((t1 === null)) {
      return al_wrap((acc + 1n));
    } else if ((!pairp(t1))) {
      return -1n;
    } else {
      const t2 = tail(t1);
      if ((t2 === null)) {
        return al_wrap((acc + 2n));
      } else if ((!pairp(t2))) {
        return -1n;
      } else {
        const t3 = tail(t2);
        if ((t3 === null)) {
          return al_wrap((acc + 3n));
        } else if ((!pairp(t3))) {
          return -1n;
        } else {
          return xavListLenLoop(tail(t3), al_wrap((acc + 4n)));
        }
      }
    }
  }
}

/**
 * Return proper list length or -1 for dotted lists during strict instruction arity checks.
 * Unrolls lengths 0..6 inline to avoid recursive calls on 1..6-element IR instructions.
 */
/** @returns {bigint} */
function xavListLen(xs) {
  if ((xs === null)) {
    return 0n;
  } else if ((!pairp(xs))) {
    return -1n;
  } else {
    const t1 = tail(xs);
    if ((t1 === null)) {
      return 1n;
    } else if ((!pairp(t1))) {
      return -1n;
    } else {
      const t2 = tail(t1);
      if ((t2 === null)) {
        return 2n;
      } else if ((!pairp(t2))) {
        return -1n;
      } else {
        const t3 = tail(t2);
        if ((t3 === null)) {
          return 3n;
        } else if ((!pairp(t3))) {
          return -1n;
        } else {
          const t4 = tail(t3);
          if ((t4 === null)) {
            return 4n;
          } else if ((!pairp(t4))) {
            return -1n;
          } else {
            const t5 = tail(t4);
            if ((t5 === null)) {
              return 5n;
            } else if ((!pairp(t5))) {
              return -1n;
            } else {
              const t6 = tail(t5);
              if ((t6 === null)) {
                return 6n;
              } else if ((!pairp(t6))) {
                return -1n;
              } else {
                return xavListLenLoop(t6, 6n);
              }
            }
          }
        }
      }
    }
  }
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

/** Return true if path exists and is a regular file (S_IFREG) under guarded sys-stat (failing closed on EACCES/ELOOP/FIFO). */
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xavFileExistsP(path) {
  const sr = xaTry(
    (() => {
      return sysStat(path);
    })
  );
  const st = ((vecp(sr) && al_eq(al_at(sr, 0n), sym("ok"))) ? al_at(sr, 1n) : null);
  return (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 32768n)));
}

/** Return true if path is an existing regular file (S_IFREG) with any execute bit set, failing closed on stat errors. */
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xavExecutableP(path) {
  const sr = xaTry(
    (() => {
      return sysStat(path);
    })
  );
  const st = ((vecp(sr) && al_eq(al_at(sr, 0n), sym("ok"))) ? al_at(sr, 1n) : null);
  return (
    al_bool((!(st === null))) &&
    (al_bool(((nth(2n, st) & 61440n) === 32768n)) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/** Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH. */
/** @param {string} name @caps (!fs-ro !exec !try) @returns {(string | null)} */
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
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; umask 077; base=\"${TMPDIR:-/tmp}\"; case \"$base\" in /*) ;; *) base=/tmp ;; esac; d=$(mktemp -d -- \"$base/xa_irv.XXXXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\""
    ],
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

/**
 * Insert the entries of set `src` missing from set `dst` into `dst` (an unordered zero-allocation map-fold: the
 * union does not depend on the visiting order, so no sorted key list is built).
 */
// local
/** @param {XaiStrSet} src @param {XaiStrSet} dst @returns {XaiStrSet} */
function xavMapUnionInto(src, dst) {
  return al_map_fold(((acc, k, v) => {
    if (acc.has(k)) {
      return acc;
    } else {
      return mapPut(acc, k, v);
    }
  }), dst, src);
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
    return xavMapUnionInto(a, b);
  } else {
    return xavMapUnionInto(b, a);
  }
}

/** Compare boolean sets without materializing and sorting their keys. */
/** @template K @param {ReadonlyMap<K, boolean>} a @param {ReadonlyMap<K, boolean>} b @returns {boolean} */
function xavSetEqP(a, b) {
  return al_equal(a, b);
}

/**
 * Encode a live rslots tag (`nil`, `'fx`, `'nfx`, `'nfx-nil`, `'uninit`, `t`, `'clob`, `'adr`) into a 3-bit code
 * `0..7`, or `-1` for any other tag (such as legacy `'alloc`, which routes to the overflow HAMT map losslessly).
 * `'clob` (code 6) marks a frame spill of a call-clobbered dead register (top of the join lattice); `'adr` (code 7)
 * marks an R2-03 address spill right below `'clob`.
 */
// local
/** @returns {bigint} */
function xavRsEnc(v) {
  if ((v === null)) {
    return 0n;
  } else if (al_eq(v, sym("fx"))) {
    return 1n;
  } else if (al_eq(v, sym("nfx"))) {
    return 2n;
  } else if (al_eq(v, sym("nfx-nil"))) {
    return 3n;
  } else if (al_eq(v, sym("uninit"))) {
    return 4n;
  } else if (al_eq(v, true)) {
    return 5n;
  } else if (al_eq(v, sym("clob"))) {
    return 6n;
  } else if (al_eq(v, sym("adr"))) {
    return 7n;
  } else {
    return -1n;
  }
}

/** Decode a 3-bit rslots code `0..7` back to its symbolic/boolean tag. */
// local
/** @param {bigint} c */
function xavRsDec(c) {
  switch (c) {
    case 0n:
    {
      return null;
    }
    case 1n:
    {
      return sym("fx");
    }
    case 2n:
    {
      return sym("nfx");
    }
    case 3n:
    {
      return sym("nfx-nil");
    }
    case 4n:
    {
      return sym("uninit");
    }
    case 6n:
    {
      return sym("clob");
    }
    case 7n:
    {
      return sym("adr");
    }
    default:
    {
      return true;
    }
  }
}

/** Replace 3-bit lane `slot` (`0..18`, bits `0..56`, leaving bits `57..60` always zero) in word `w` with code `c` (`0..7`). */
// local
/** @param {bigint} w @param {bigint} slot @param {bigint} c @returns {bigint} */
function xavRsSetLane(w, slot, c) {
  const sh = al_wrap((slot * 3n));
  return ((w & (al_wrap((7n << (sh & 63n))) ^ -1n)) | al_wrap((c << (sh & 63n))));
}

/** Read slot tag at rbp-relative offset `off` from compact bit-packed `rs` (`i64` for slots 0..18, or `(w0 w1 . ov)`). */
/** @param {XaiRslotsMap} rs @param {bigint} off */
function xavRsGet(rs, off) {
  if (al_eq(rs, 0n)) {
    return null;
  } else if ((((off & 7n) === 0n) && (off <= -16n))) {
    const slot = (al_wrap((-16n - off)) >> 3n);
    if ((slot < 19n)) {
      const w0 = (numberp(rs) ? rs : head(rs));
      const c = ((w0 >> (al_wrap((slot * 3n)) & 63n)) & 7n);
      if ((!(c === 0n))) {
        return xavRsDec(c);
      } else if (numberp(rs)) {
        return null;
      } else {
        const ov = tail(tail(rs));
        if ((al_len(ov) === 0n)) {
          return null;
        } else {
          return (ov.get(off) ?? null);
        }
      }
    } else if (numberp(rs)) {
      return null;
    } else if ((slot < 38n)) {
      const c = ((head(tail(rs)) >> (al_wrap((al_wrap((slot - 19n)) * 3n)) & 63n)) & 7n);
      if ((!(c === 0n))) {
        return xavRsDec(c);
      } else {
        const ov = tail(tail(rs));
        if ((al_len(ov) === 0n)) {
          return null;
        } else {
          return (ov.get(off) ?? null);
        }
      }
    } else {
      const ov = tail(tail(rs));
      if ((al_len(ov) === 0n)) {
        return null;
      } else {
        return (ov.get(off) ?? null);
      }
    }
  } else if (numberp(rs)) {
    return null;
  } else {
    const ov = tail(tail(rs));
    if ((al_len(ov) === 0n)) {
      return null;
    } else {
      return (ov.get(off) ?? null);
    }
  }
}

/**
 * Update slot tag at rbp-relative offset `off` in compact bit-packed `rs`, preserving eq when unchanged,
 * keeping slots `0..18` (`-16..-160`) as an unboxed 57-bit fixnum, slots `19..37` (`-168..-312`) in `w1`,
 * and routing deeper slots or unknown tags to the overflow HAMT map `ov`.
 */
/** @param {XaiRslotsMap} rs @param {bigint} off @returns {XaiRslotsMap} */
function xavRsPut(rs, off, val) {
  const c = xavRsEnc(val);
  if (((c >= 0n) && ((off & 7n) === 0n) && (off <= -16n) && (off >= -160n))) {
    const slot = (al_wrap((-16n - off)) >> 3n);
    const w0 = (numberp(rs) ? rs : head(rs));
    const nw0 = xavRsSetLane(w0, slot, c);
    if (numberp(rs)) {
      if ((nw0 === w0)) {
        return rs;
      } else {
        return nw0;
      }
    } else {
      const w1 = head(tail(rs));
      const ov = tail(tail(rs));
      const nov = (((al_len(ov) > 0n) && ov.has(off)) ? mapDel(ov, off) : ov);
      if (((nw0 === w0) && al_eq(nov, ov))) {
        return rs;
      } else if (((w1 === 0n) && (al_len(nov) === 0n))) {
        return nw0;
      } else {
        return cons(nw0, cons(w1, nov));
      }
    }
  } else if (((c >= 0n) && ((off & 7n) === 0n) && (off <= -168n) && (off >= -312n))) {
    const slot = al_wrap(((al_wrap((-16n - off)) >> 3n) - 19n));
    const w0 = (numberp(rs) ? rs : head(rs));
    const w1 = (numberp(rs) ? 0n : head(tail(rs)));
    const ov = (numberp(rs) ? new Map() : tail(tail(rs)));
    const nw1 = xavRsSetLane(w1, slot, c);
    const nov = (((al_len(ov) > 0n) && ov.has(off)) ? mapDel(ov, off) : ov);
    if (((nw1 === w1) && al_eq(nov, ov))) {
      return rs;
    } else if (((nw1 === 0n) && (al_len(nov) === 0n))) {
      return w0;
    } else {
      return cons(w0, cons(nw1, nov));
    }
  } else {
    const w0a = (numberp(rs) ? rs : head(rs));
    const w1a = (numberp(rs) ? 0n : head(tail(rs)));
    const ov = (numberp(rs) ? new Map() : tail(tail(rs)));
    const w0 = (
      (((off & 7n) === 0n) && (off <= -16n) && (off >= -160n))
        ? xavRsSetLane(w0a, (al_wrap((-16n - off)) >> 3n), 0n)
        : w0a
    );
    const w1 = (
      (((off & 7n) === 0n) && (off <= -168n) && (off >= -312n))
        ? xavRsSetLane(w1a, al_wrap(((al_wrap((-16n - off)) >> 3n) - 19n)), 0n)
        : w1a
    );
    const oldv = ((al_len(ov) === 0n) ? null : (ov.get(off) ?? null));
    if (((w0 === w0a) && (w1 === w1a) && al_eq(oldv, val))) {
      return rs;
    } else {
      const nov = ((val === null) ? mapDel(ov, off) : mapPut(ov, off, val));
      if (((w1 === 0n) && (al_len(nov) === 0n))) {
        return w0;
      } else {
        return cons(w0, cons(w1, nov));
      }
    }
  }
}

/** Delete slot tag at rbp-relative offset `off` from compact bit-packed `rs`. */
/** @param {XaiRslotsMap} rs @param {bigint} off @returns {XaiRslotsMap} */
function xavRsDel(rs, off) {
  if (al_eq(rs, 0n)) {
    return rs;
  } else {
    return xavRsPut(rs, off, null);
  }
}

/** Join two 3-bit slot codes `ca`, `cb` using the exact `xav-rslots-merge-val` lattice. */
// local
/** @param {bigint} ca @param {bigint} cb @returns {bigint} */
function xavRsMergeCode(ca, cb) {
  if (((ca === 6n) || (cb === 6n))) {
    return 6n;
  } else if (((ca === 7n) || (cb === 7n))) {
    return 7n;
  } else if (((ca === 5n) || (cb === 5n))) {
    return 5n;
  } else if (((ca === 4n) || (cb === 4n))) {
    return 4n;
  } else if (((ca === 2n) || (cb === 2n))) {
    return 2n;
  } else if (((ca === 3n) || (cb === 3n))) {
    return 3n;
  } else if (((ca === 1n) && (cb === 1n))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Merge differing 3-bit lanes of two 57-bit fixnum slot words `wa`, `wb` (19 lanes, bounded by `sh < 57`). */
// local
/** @param {bigint} wa @param {bigint} wb @param {bigint} diff @param {bigint} sh @returns {bigint} */
function xavRsMergeWord(wa, wb, diff, sh) {
  if (((diff === 0n) || (sh >= 57n))) {
    return wa;
  } else if (((diff & 7n) === 0n)) {
    return xavRsMergeWord(wa, wb, (diff >> 3n), al_wrap((sh + 3n)));
  } else {
    const ca = ((wa >> (sh & 63n)) & 7n);
    const cb = ((wb >> (sh & 63n)) & 7n);
    const cm = xavRsMergeCode(ca, cb);
    const wa1 = ((cm === ca) ? wa : ((wa & (al_wrap((7n << (sh & 63n))) ^ -1n)) | al_wrap((cm << (sh & 63n)))));
    return xavRsMergeWord(wa1, wb, (diff >> 3n), al_wrap((sh + 3n)));
  }
}

/**
 * Join stack-slot taints. A call-clobbered dead spill (`'clob`) dominates `'adr`, which dominates plain raw taint;
 * an allocation pointer survives only when both paths agree.
 */
function xavRslotsMergeVal(va, vb) {
  if ((al_eq(va, sym("clob")) || al_eq(vb, sym("clob")))) {
    return sym("clob");
  } else if ((al_eq(va, sym("adr")) || al_eq(vb, sym("adr")))) {
    return sym("adr");
  } else if ((al_eq(va, true) || al_eq(vb, true))) {
    return true;
  } else if ((al_eq(va, sym("alloc")) && al_eq(vb, sym("alloc")))) {
    return sym("alloc");
  } else if ((al_eq(va, sym("alloc")) || al_eq(vb, sym("alloc")))) {
    return true;
  } else if ((al_eq(va, sym("uninit")) || al_eq(vb, sym("uninit")))) {
    return sym("uninit");
  } else if ((al_eq(va, sym("nfx")) || al_eq(vb, sym("nfx")))) {
    return sym("nfx");
  } else if ((al_eq(va, sym("nfx-nil")) || al_eq(vb, sym("nfx-nil")))) {
    return sym("nfx-nil");
  } else if ((al_eq(va, sym("fx")) && al_eq(vb, sym("fx")))) {
    return sym("fx");
  } else {
    return null;
  }
}

/** Update only left-hand overflow slots whose taint changes in the join. */
/** @param {XaiIntList} ks @param {XaiRslotsOv} a @param {XaiRslotsOv} b @returns {XaiRslotsOv} */
function xavRslotsMergeLeft(ks, a, b) {
  if ((ks === null)) {
    return a;
  } else {
    const k = head(ks);
    const old = (a.get(k) ?? null);
    const v = xavRslotsMergeVal(old, (b.get(k) ?? null));
    return xavRslotsMergeLeft(tail(ks), (al_eq(v, old) ? a : ((v === null) ? mapDel(a, k) : mapPut(a, k, v))), b);
  }
}

/** Add right-only overflow slots not in `orig-a`, demoting allocation pointers that lack left-hand proof. */
/** @param {XaiIntList} ks @param {XaiRslotsOv} origA @param {XaiRslotsOv} acc @param {XaiRslotsOv} b @returns {XaiRslotsOv} */
function xavRslotsMergeRight(ks, origA, acc, b) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const v = (origA.has(k) ? null : xavRslotsMergeVal(null, (b.get(k) ?? null)));
    return xavRslotsMergeRight(tail(ks), origA, ((v === null) ? acc : mapPut(acc, k, v)), b);
  }
}

/** Fast pointer-first equality for overflow HAMT rslots maps (zero `map-keys` sort). */
// local
/** @param {XaiRslotsOv} a @param {XaiRslotsOv} b @returns {boolean} */
function xavRslotsOvEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if ((!(al_len(a) === al_len(b)))) {
    return null;
  } else if ((al_len(a) === 0n)) {
    return true;
  } else {
    return al_map_fold(((ok, k, va) => {
      return (al_truthy(ok) ? (al_bool(b.has(k)) && al_eq(va, (b.get(k) ?? null))) : null);
    }), true, a);
  }
}

/** Fast O(1) equality for compact bit-packed `rslots` (1 instruction for <= 19-slot frames). */
/** @param {XaiRslotsMap} a @param {XaiRslotsMap} b @returns {boolean} */
function xavRslotsEqP(a, b) {
  if (al_eq(a, b)) {
    return true;
  } else if ((numberp(a) || numberp(b))) {
    return null;
  } else {
    return (
      (head(a) === head(b))
        ? ((head(tail(a)) === head(tail(b))) ? xavRslotsOvEqP(tail(tail(a)), tail(tail(b))) : null)
        : null
    );
  }
}

/** Fold overflow keys `ks` into `acc` using full `(xav-rs-get a k)` / `(xav-rs-get b k)` so mixed packed+overflow slots stay canonical. */
// local
/** @param {XaiIntList} ks @param {XaiRslotsMap} a @param {XaiRslotsMap} b @param {XaiRslotsMap} acc @returns {XaiRslotsMap} */
function xavRslotsMergeOvKeys(ks, a, b, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const v = xavRslotsMergeVal(xavRsGet(a, k), xavRsGet(b, k));
    return xavRslotsMergeOvKeys(tail(ks), a, b, xavRsPut(acc, k, v));
  }
}

/** True when any overflow key in `ks` falls in the 38-slot packed range (`-312..-16`, 8-aligned; only synthetic legacy `'alloc` slots). */
// local
/** @param {XaiIntList} ks @returns {boolean} */
function xavRsOvHasPackedP(ks) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy((() => {
    const k = head(ks);
    return (al_bool((k <= -16n)) && (al_bool((k >= -312n)) && al_bool(((k & 7n) === 0n))));
  })())) {
    return true;
  } else {
    return xavRsOvHasPackedP(tail(ks));
  }
}

/** Merge two compact bit-packed `rslots` values with zero allocation for <= 19-slot frames and shared-HAMT fast paths. */
/** @param {XaiRslotsMap} a @param {XaiRslotsMap} b @returns {XaiRslotsMap} */
function xavRslotsMerge(a, b) {
  if (al_eq(a, b)) {
    return a;
  } else if ((numberp(a) && numberp(b))) {
    return xavRsMergeWord(a, b, (a ^ b), 0n);
  } else {
    const w0a = (numberp(a) ? a : head(a));
    const w1a = (numberp(a) ? 0n : head(tail(a)));
    const ova = (numberp(a) ? new Map() : tail(tail(a)));
    const w0b = (numberp(b) ? b : head(b));
    const w1b = (numberp(b) ? 0n : head(tail(b)));
    const ovb = (numberp(b) ? new Map() : tail(tail(b)));
    const nw0 = ((w0a === w0b) ? w0a : xavRsMergeWord(w0a, w0b, (w0a ^ w0b), 0n));
    const nw1 = ((w1a === w1b) ? w1a : xavRsMergeWord(w1a, w1b, (w1a ^ w1b), 0n));
    if ((al_eq(ova, ovb) || ((al_len(ova) === 0n) && (al_len(ovb) === 0n)))) {
      if (((nw1 === 0n) && (al_len(ova) === 0n))) {
        return nw0;
      } else if (((!numberp(a)) && (nw0 === w0a) && (nw1 === w1a))) {
        return a;
      } else {
        return cons(nw0, cons(nw1, ova));
      }
    } else {
      const ka = ((al_len(ova) === 0n) ? null : mapKeys(ova));
      const kb = ((al_len(ovb) === 0n) ? null : mapKeys(ovb));
      if ((al_truthy(xavRsOvHasPackedP(ka)) || al_truthy(xavRsOvHasPackedP(kb)))) {
        const base = ((nw1 === 0n) ? nw0 : cons(nw0, cons(nw1, new Map())));
        const r1 = ((ka === null) ? base : xavRslotsMergeOvKeys(ka, a, b, base));
        const r2 = ((kb === null) ? r1 : xavRslotsMergeOvKeys(kb, a, b, r1));
        if (al_truthy(xavRslotsEqP(a, r2))) {
          return a;
        } else {
          return r2;
        }
      } else {
        const nov0 = ((ka === null) ? ova : xavRslotsMergeLeft(ka, ova, ovb));
        const nov = ((kb === null) ? nov0 : xavRslotsMergeRight(kb, ova, nov0, ovb));
        if (((nw1 === 0n) && (al_len(nov) === 0n))) {
          return nw0;
        } else if (((!numberp(a)) && (nw0 === w0a) && (nw1 === w1a) && al_eq(nov, ova))) {
          return a;
        } else {
          return cons(nw0, cons(nw1, nov));
        }
      }
    }
  }
}

/** True when any slot in 57-bit word `w` (starting at `slot`, bounded to `rem` lanes) is raw (`5/6/7`) below `hi` or `'uninit` (`4`) below `lo`. */
/** @param {bigint} w @param {bigint} slot @param {bigint} rem @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xavRsWordBadP(w, slot, rem, lo, hi) {
  if (((w === 0n) || (rem <= 0n) || (slot >= hi))) {
    return null;
  } else {
    const c = (w & 7n);
    if (((c >= 5n) || ((c === 4n) && (slot < lo)))) {
      return true;
    } else {
      return xavRsWordBadP((w >> 3n), al_wrap((slot + 1n)), al_wrap((rem - 1n)), lo, hi);
    }
  }
}

/** Clear every `'fx` (code 1) 3-bit lane in 57-bit word `w` to `0` (`nil`), bounded by `sh < 57`. */
/** @param {bigint} w @param {bigint} cur @param {bigint} sh @returns {bigint} */
function xavRsWordDropFx(w, cur, sh) {
  if (((cur === 0n) || (sh >= 57n))) {
    return w;
  } else if (((cur & 7n) === 1n)) {
    return xavRsWordDropFx((w & (al_wrap((7n << (sh & 63n))) ^ -1n)), (cur >> 3n), al_wrap((sh + 3n)));
  } else {
    return xavRsWordDropFx(w, (cur >> 3n), al_wrap((sh + 3n)));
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

/** Clear GPR `r`'s non-fixnum bit in the low 16 bits of `nfx`, preserving packed MUST-nil bits 16..59. */
/** @param {bigint} nfx @param {bigint} r @returns {bigint} */
function xavNfxClr(nfx, r) {
  return (nfx & (xavBit(r) ^ -1n));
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
 * NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!).
 * Dispatches on byte 3 after confirming the "rt_" prefix for O(1) rejection of non-trap symbols.
 */
/** @returns {boolean} */
function xavTrapLabelP(lbl) {
  if ((!(stringp(lbl) && (al_len(lbl) >= 6n) && al_truthy(stringEqAt(lbl, 0n, "rt_"))))) {
    return null;
  } else {
    switch (al_at(lbl, 3n)) {
      case 98n:
      {
        return (
          al_equal(lbl, "rt_b_error") ||
          (
            al_equal(lbl, "rt_b_error_str") ||
            (
              al_equal(lbl, "rt_b_error_sb") ||
              (al_equal(lbl, "rt_bytes_notstr") || al_equal(lbl, "rt_bad_ret"))
            )
          )
        );
      }
      case 99n:
      {
        return (al_equal(lbl, "rt_cap_err") || al_equal(lbl, "rt_contract_err"));
      }
      case 100n:
      {
        return al_equal(lbl, "rt_div_zero");
      }
      case 101n:
      {
        return (
          al_truthy(stringEqAt(lbl, 0n, "rt_err_"))
            ? al_bool((!(al_equal(lbl, "rt_err_i64_msg"))))
            : null
        );
      }
      case 102n:
      {
        return (al_equal(lbl, "rt_fatal") || al_equal(lbl, "rt_fx_ovf"));
      }
      case 103n:
      {
        return al_equal(lbl, "rt_gc_oom");
      }
      case 105n:
      {
        return al_equal(lbl, "rt_io_err");
      }
      case 111n:
      {
        return (al_equal(lbl, "rt_oom") || al_equal(lbl, "rt_oob_err"));
      }
      case 112n:
      {
        return al_equal(lbl, "rt_prim_oob");
      }
      case 115n:
      {
        return al_or(
          stringEqAt(lbl, 0n, "rt_sb_unwind"),
          () => (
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
        );
      }
      case 116n:
      {
        return al_equal(lbl, "rt_type_err");
      }
      case 117n:
      {
        return al_equal(lbl, "rt_unwind_return");
      }
      default:
      {
        return null;
      }
    }
  }
}

/** O(1) byte-dispatched check for variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`. */
/** @param {string} lbl @returns {boolean} */
function xavRtVariadicNameP(lbl) {
  if ((!((al_len(lbl) >= 8n) && al_truthy(stringEqAt(lbl, 0n, "rt_b_"))))) {
    return null;
  } else {
    switch (al_at(lbl, 5n)) {
      case 97n:
      {
        return (al_equal(lbl, "rt_b_append") || (al_equal(lbl, "rt_b_apply") || al_equal(lbl, "rt_b_add")));
      }
      case 101n:
      {
        return al_equal(lbl, "rt_b_error");
      }
      case 102n:
      {
        return (al_equal(lbl, "rt_b_funcall") || al_equal(lbl, "rt_b_fx_sub_v"));
      }
      case 108n:
      {
        return al_equal(lbl, "rt_b_list");
      }
      case 109n:
      {
        return (al_equal(lbl, "rt_b_mul") || al_equal(lbl, "rt_b_map_new"));
      }
      case 112n:
      {
        return (al_equal(lbl, "rt_b_print") || al_equal(lbl, "rt_b_print_err"));
      }
      case 115n:
      {
        return (al_equal(lbl, "rt_b_string_append") || al_equal(lbl, "rt_b_sub"));
      }
      case 118n:
      {
        return al_equal(lbl, "rt_b_vec");
      }
      case 120n:
      {
        return (
          al_equal(lbl, "rt_b_xa_jit_sandbox") ||
          (al_equal(lbl, "rt_b_xa_jit_sandbox_stats") || al_equal(lbl, "rt_b_xa_jit_sandbox_isolated"))
        );
      }
      default:
      {
        return null;
      }
    }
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
 * Identifies runtime calls whose result in `rax` is raw/unboxed or undefined/clobbered (never a valid GC-traced
 * Alien `val`): integer/u64/bool unboxers and probes, float/vector-scratch helpers returning in `xmm0` or frame
 * scratch, void helpers, and raw/void-returning `rt_ffi_*` helpers.
 */
function xavRtI64UnboxP(tgt) {
  return (
    al_equal(tgt, "rt_val_to_i64")
      ? true
      : (
        al_equal(tgt, "rt_val_to_raw_i64")
          ? true
          : (
            al_equal(tgt, "rt_w1d_val_to_low_u64")
              ? true
              : (
                al_equal(tgt, "rt_w1d_in_nursery")
                  ? true
                  : (
                    al_equal(tgt, "rt_w1d_strbuf_writable")
                      ? true
                      : (
                        al_equal(tgt, "rt_w1d_vec_writable")
                          ? true
                          : (
                            al_equal(tgt, "rt_w1f_u8_copy_fast")
                              ? true
                              : (
                                al_equal(tgt, "rt_x64_u8_copy_fast")
                                  ? true
                                  : (
                                    al_equal(tgt, "rt_x64_u8_copy_avx512")
                                      ? true
                                      : (
                                        al_equal(tgt, "rt_w1d_hash_seed")
                                          ? true
                                          : (
                                            al_equal(tgt, "rt_b_i64_bit_raw")
                                              ? true
                                              : (
                                                al_equal(tgt, "rt_cmp")
                                                  ? true
                                                  : (
                                                    al_equal(tgt, "rt_cmp_i")
                                                      ? true
                                                      : (
                                                        al_equal(tgt, "rt_equal_bool")
                                                          ? true
                                                          : (
                                                            al_equal(tgt, "rt_f32_to_f16")
                                                              ? true
                                                              : (
                                                                al_equal(tgt, "rt_f64_unbox")
                                                                  ? true
                                                                  : (
                                                                    al_equal(tgt, "rt_f64_from_i64_u")
                                                                      ? true
                                                                      : (
                                                                        al_equal(tgt, "rt_f64_both")
                                                                          ? true
                                                                          : (
                                                                            al_equal(tgt, "rt_f16_to_f32")
                                                                              ? true
                                                                              : (
                                                                                al_equal(tgt, "rt_b_f64_vec_sum_u")
                                                                                  ? true
                                                                                  : (
                                                                                    al_equal(tgt, "rt_b_f64_vec_dot_u")
                                                                                      ? true
                                                                                      : (
                                                                                        al_equal(tgt, "rt_ext_bytes_f32_dot_at_u")
                                                                                          ? true
                                                                                          : (
                                                                                            al_equal(tgt, "rt_ext_bytes_f32_l2_at_u")
                                                                                              ? true
                                                                                              : (
                                                                                                al_equal(tgt, "rt_fma_soft_f64")
                                                                                                  ? true
                                                                                                  : (
                                                                                                    al_equal(tgt, "rt_fma_soft_f32")
                                                                                                      ? true
                                                                                                      : (
                                                                                                        al_equal(tgt, "rt_fmsub_soft_f64")
                                                                                                          ? true
                                                                                                          : (
                                                                                                            al_equal(tgt, "rt_fmsub_soft_f32")
                                                                                                              ? true
                                                                                                              : (
                                                                                                                al_equal(tgt, "rt_soft_f64_floor")
                                                                                                                  ? true
                                                                                                                  : (
                                                                                                                    al_equal(tgt, "rt_soft_f64_ceil")
                                                                                                                      ? true
                                                                                                                      : (
                                                                                                                        al_equal(tgt, "rt_soft_f64_trunc")
                                                                                                                          ? true
                                                                                                                          : (
                                                                                                                            al_equal(tgt, "rt_soft_f64_round")
                                                                                                                              ? true
                                                                                                                              : (
                                                                                                                                al_equal(tgt, "rt_rem_slot")
                                                                                                                                  ? true
                                                                                                                                  : (
                                                                                                                                    al_equal(tgt, "rt_arena_enter")
                                                                                                                                      ? true
                                                                                                                                      : (
                                                                                                                                        al_equal(tgt, "rt_arena_unwind_to")
                                                                                                                                          ? true
                                                                                                                                          : (
                                                                                                                                            al_equal(tgt, "rt_arena_unwind_to_depth")
                                                                                                                                              ? true
                                                                                                                                              : (
                                                                                                                                                al_equal(tgt, "rt_arena_exit_mv")
                                                                                                                                                  ? true
                                                                                                                                                  : (
                                                                                                                                                    al_equal(tgt, "rt_sandbox_tick")
                                                                                                                                                      ? true
                                                                                                                                                      : (
                                                                                                                                                        al_equal(tgt, "rt_ffi_f64_dot_ptr_u")
                                                                                                                                                          ? true
                                                                                                                                                          : (
                                                                                                                                                            al_equal(tgt, "rt_ffi_read_f64_u")
                                                                                                                                                              ? true
                                                                                                                                                              : (
                                                                                                                                                                al_equal(tgt, "rt_ffi_read_f32_u")
                                                                                                                                                                  ? true
                                                                                                                                                                  : (
                                                                                                                                                                    al_equal(tgt, "rt_ffi_cleanup_pop_one")
                                                                                                                                                                      ? true
                                                                                                                                                                      : (
                                                                                                                                                                        al_equal(tgt, "rt_ffi_cleanup_unwind")
                                                                                                                                                                          ? true
                                                                                                                                                                          : (
                                                                                                                                                                            al_equal(tgt, "rt_ffi_set_last_err")
                                                                                                                                                                              ? true
                                                                                                                                                                              : (
                                                                                                                                                                                al_equal(tgt, "rt_ffi_clear_last_err")
                                                                                                                                                                                  ? true
                                                                                                                                                                                  : (
                                                                                                                                                                                    al_equal(tgt, "rt_ffi_set_last_err_val")
                                                                                                                                                                                      ? true
                                                                                                                                                                                      : (
                                                                                                                                                                                        al_equal(tgt, "rt_ffi_set_last_err_val_h")
                                                                                                                                                                                          ? true
                                                                                                                                                                                          : al_or(
                                                                                                                                                                                            (stringp(tgt) ? stringEqAt(tgt, 0n, "rt_ffi_val_to_") : null),
                                                                                                                                                                                            () => al_bool((xavAmirVecScratchSize(tgt) > 0n))
                                                                                                                                                                                          )
                                                                                                                                                                                      )
                                                                                                                                                                                  )
                                                                                                                                                                              )
                                                                                                                                                                          )
                                                                                                                                                                      )
                                                                                                                                                                  )
                                                                                                                                                              )
                                                                                                                                                          )
                                                                                                                                                      )
                                                                                                                                                  )
                                                                                                                                              )
                                                                                                                                          )
                                                                                                                                      )
                                                                                                                                  )
                                                                                                                              )
                                                                                                                          )
                                                                                                                      )
                                                                                                                  )
                                                                                                              )
                                                                                                          )
                                                                                                      )
                                                                                                  )
                                                                                              )
                                                                                          )
                                                                                      )
                                                                                  )
                                                                              )
                                                                          )
                                                                      )
                                                                  )
                                                              )
                                                          )
                                                      )
                                                  )
                                              )
                                          )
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
    "rt_b_lt",
    "rt_b_le",
    "rt_b_gt",
    "rt_b_ge",
    "rt_b_num_eq",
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
    "rt_w1d_val_to_low_u64",
    "rt_b_u64_add_carry",
    "rt_b_u64_sub_borrow",
    "rt_b_u64_eq",
    "rt_b_u64_lt",
    "rt_b_u64_le",
    "rt_b_u64_gt",
    "rt_b_u64_ge",
    "rt_b_i64_bit_raw",
    "rt_b_i64_popcnt",
    "rt_b_i64_ctz",
    "rt_b_i64_clz",
    "rt_b_bytes_byte",
    "rt_b_bytes_find_non_ascii",
    "rt_b_bytes_find_byte_in",
    "rt_b_crc32_ieee_str",
    "rt_b_crc32_ieee_u8_vec",
    "rt_b_adler32_update",
    "rt_b_adler32_combine",
    "rt_ext_bytes_len",
    "rt_ext_bytes_u8_at",
    "rt_ext_bytes_u16_at",
    "rt_ext_bytes_u32_at",
    "rt_ext_bytes_eq",
    "rt_ext_bytes_eq_str_at",
    "rt_ext_bytes_cmp_str_range",
    "rt_ext_bytes_crc32c",
    "rt_ext_bytes_f32_dot_at_u",
    "rt_ext_bytes_f32_l2_at_u",
    "rt_mut_bytes_len",
    "rt_mut_bytes_u8_at",
    "rt_mut_bytes_u16_at",
    "rt_mut_bytes_u32_at",
    "rt_mut_bytes_set_u8",
    "rt_mut_bytes_set_u16",
    "rt_mut_bytes_set_u32",
    "rt_mut_bytes_set_i64",
    "rt_mut_bytes_fill",
    "rt_mut_bytes_copy_from",
    "rt_mut_bytes_swizzle4",
    "rt_mut_bytes_color_conv",
    "rt_mut_bytes_png_unfilter",
    "rt_mut_bytes_yuv420_to_rgba",
    "rt_b_bytes_find_json_special",
    "rt_b_bytes_skip_json_ws",
    "rt_b_bytes_find_html_special",
    "rt_fma_soft_f64",
    "rt_fma_soft_f32",
    "rt_fmsub_soft_f64",
    "rt_fmsub_soft_f32",
    "rt_w1d_strbuf_writable",
    "rt_w1d_in_nursery",
    "rt_w1d_vec_writable",
    "rt_w1d_hash_seed",
    "rt_x64_wr_slow",
    "rt_w1f_u8_copy_fast",
    "rt_x64_u8_copy_fast",
    "rt_x64_u8_copy_avx512",
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at",
    "rt_b_u8_vec_find",
    "rt_b_u8_vec_sum",
    "rt_b_nth",
    "rt_b_assoc",
    "rt_b_member",
    "rt_b_f64_vec_sum_u",
    "rt_b_f64_vec_dot_u",
    "rt_b_map_get",
    "rt_b_map_has",
    "rt_b_map_get_raw",
    "rt_b_map_has_raw",
    "rt_b_map_get_sym_raw",
    "rt_b_map_has_sym_raw",
    "rt_b_map_get_id_sub",
    "rt_b_map_get_str_sub",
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
    "rt_f64_from_i64_u",
    "rt_f64_both",
    "rt_big_cmp_abs",
    "rt_crc32c_hw",
    "rt_el_core",
    "rt_ryu_ent_mv",
    "rt_slice_chk",
    "rt_sha256_blocks_shani",
    "rt_sha1_blocks_shani",
    "rt_ffi_find_json_special",
    "rt_ffi_skip_json_ws",
    "rt_ffi_span_eq",
    "rt_ffi_memeq",
    "rt_ffi_copy_at",
    "rt_ffi_memcpy",
    "rt_ffi_memset",
    "rt_ffi_read_u8",
    "rt_ffi_write_u8",
    "rt_ffi_read_i64_fx",
    "rt_ffi_read_i32",
    "rt_ffi_read_u32",
    "rt_ffi_write_i32",
    "rt_ffi_read_u16",
    "rt_ffi_write_u16",
    "rt_ffi_write_i64",
    "rt_ffi_write_f64",
    "rt_ffi_write_f32",
    "rt_ffi_read_f64_u",
    "rt_ffi_read_f32_u",
    "rt_ffi_write_f64_u",
    "rt_ffi_write_f32_u",
    "rt_ffi_err_int_ovf",
    "rt_ffi_read_u32_be",
    "rt_ffi_write_u32_be",
    "rt_ffi_write_u64_be",
    "rt_ffi_f64_dot_ptr_u",
    "rt_ffi_scan_copy_json_str",
    "rt_ffi_parse_i64_to",
    "rt_ffi_parse_f64_to",
    "rt_ffi_zc_aes128_gcm_seal",
    "rt_ffi_zc_aes128_gcm_open",
    "rt_ffi_zc_aes128_gcm_open_noclobb",
    "rt_ffi_zc_aes256_gcm_seal",
    "rt_ffi_zc_aes256_gcm_open",
    "rt_ffi_zc_aes256_gcm_open_noclobb",
    "rt_ffi_zc_chacha20_poly1305_seal",
    "rt_ffi_zc_chacha20_poly1305_open",
    "rt_ffi_zc_chacha20_poly1305_open_noclobb",
    "rt_ffi_zc_sha256",
    "rt_ffi_zc_hmac_sha256",
    "rt_ffi_zc_hmac_sha256_trunc",
    "rt_ffi_zc_aes128_ecb_block",
    "rt_ffi_zc_aes256_ecb_block",
    "rt_ffi_zc_chacha20_block",
    "rt_ffi_zc_chacha20_hp_mask",
    "rt_ffi_zc_chacha20_xor",
    "rt_ffi_zc_aes128_ecb_ctx_init",
    "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
    "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
    "rt_ffi_zc_aes128_ecb_ctx_wipe",
    "rt_ffi_zc_aes256_ecb_ctx_init",
    "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
    "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
    "rt_ffi_zc_aes256_ecb_ctx_wipe",
    "rt_ffi_zc_aes128_gcm_ctx_init",
    "rt_ffi_zc_aes128_gcm_ctx_seal",
    "rt_ffi_zc_aes128_gcm_ctx_open",
    "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
    "rt_ffi_zc_aes128_gcm_ctx_wipe",
    "rt_ffi_zc_aes256_gcm_ctx_init",
    "rt_ffi_zc_aes256_gcm_ctx_seal",
    "rt_ffi_zc_aes256_gcm_ctx_open",
    "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
    "rt_ffi_zc_aes256_gcm_ctx_wipe",
    "rt_ffi_zc_hkdf_sha256_extract",
    "rt_ffi_zc_hkdf_sha256_expand",
    "rt_ffi_zc_hkdf_sha256_expand_label",
    "rt_b_secret_slot_aes128_hp_mask5",
    "rt_ffi_read_leb128_to",
    "rt_ffi_read_zigzag_to",
    "rt_ffi_read_zigzag_array",
    "rt_ffi_write_i64_dec",
    "rt_ffi_write_leb128",
    "rt_ffi_write_zigzag",
    "rt_ffi_write_zigzag_from",
    "rt_ffi_write_zigzag_array",
    "rt_ffi_crc32",
    "rt_ffi_crc32c",
    "rt_ffi_find_byte",
    "rt_ffi_write_i32_vec",
    "rt_val_to_i64",
    "rt_val_to_raw_i64",
    "rt_rem_slot",
    "rt_cell_set",
    "rt_sandbox_tick",
    "rt_sb_chk_cap",
    "rt_tail_guard_chk",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_fma_soft_f64",
    "rt_fma_soft_f32",
    "rt_fmsub_soft_f64",
    "rt_fmsub_soft_f32",
    "rt_fma_soft_v2f64",
    "rt_fma_soft_v4f32",
    "rt_f16_to_f32",
    "rt_f32_to_f16",
    "rt_f16_widen_v",
    "rt_f16_narrow_v",
    "rt_soft_f64_floor",
    "rt_soft_f64_ceil",
    "rt_soft_f64_trunc",
    "rt_soft_f64_round"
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

/** Leaf rt_* helpers proven by x86-64 disassembly to ONLY write rax(0) on all returning paths (preserve all other GPRs and all XMM0..15). */
/** @returns {XaiStrSet} */
function xavRtRaxOnlySet() {
  return xavBuildSetLoop(["rt_b_car", "rt_b_cdr", "rt_b_map_len", "rt_b_string_length", "rt_b_char_code", "rt_sb_chk_cap"], new Map());
}

/** Leaf rt_* helpers proven by x86-64 disassembly to clobber only (rax, rcx, rdx, rsi) and preserve rdi, r8..r11, and XMM0..15. */
/** @returns {XaiStrSet} */
function xavRtCcaPreserveSet() {
  return xavBuildSetLoop(["rt_b_char_code_at"], new Map());
}

/**
 * Audited allowlist of rt_* helpers proven XMM/YMM-clean (zero XMM/YMM writes, zero vzeroupper, zero GC or indirect calls
 * across all returning paths in x86-64 templates). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map fails
 * closed and clobbers ALL xmm0..15 (65535).
 */
/** @returns {XaiStrSet} */
function xavRtXmmPreserveSet() {
  return xavBuildSetLoop([
    "rt_rem_slot",
    "rt_val_to_i64",
    "rt_val_to_raw_i64",
    "rt_slice_chk",
    "rt_sandbox_tick",
    "rt_sb_chk_cap",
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
    "rt_b_car",
    "rt_b_cdr",
    "rt_b_cadr",
    "rt_b_cddr",
    "rt_b_caar",
    "rt_b_cdar",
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
    "rt_b_string_length",
    "rt_b_vec_len",
    "rt_b_map_len",
    "rt_b_slice_len",
    "rt_b_i64_vec_len",
    "rt_b_f64_vec_len",
    "rt_b_f32_vec_len",
    "rt_b_i32_vec_len",
    "rt_b_u8_vec_len",
    "rt_b_i32_vec_ref",
    "rt_b_u8_vec_ref",
    "rt_b_u8_vec_u16_at",
    "rt_b_u8_vec_u32_at",
    "rt_b_u8_vec_u56_at",
    "rt_b_u8_vec_sum",
    "rt_b_char_code",
    "rt_b_char_code_at",
    "rt_b_slice_ref",
    "rt_b_symbol_to_string",
    "rt_b_bytes_byte",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi",
    "rt_w1d_val_to_low_u64",
    "rt_b_u64_add_carry",
    "rt_b_u64_sub_borrow",
    "rt_b_u64_eq",
    "rt_b_u64_lt",
    "rt_b_u64_le",
    "rt_b_u64_gt",
    "rt_b_u64_ge",
    "rt_b_i64_bit_raw",
    "rt_b_i64_popcnt",
    "rt_b_i64_ctz",
    "rt_b_i64_clz",
    "rt_w1d_strbuf_writable",
    "rt_b_bytes_write_file",
    "rt_b_make_map",
    "rt_b_map_get_id_sub",
    "rt_b_write_file",
    "rt_b_write_stdout",
    "rt_b_print_str",
    "rt_b_print_err_str",
    "rt_b_error_str",
    "rt_b_append_file",
    "rt_b_write_elf_raw",
    "rt_b_cli_args",
    "rt_b_sys_mkdir",
    "rt_b_sys_rename",
    "rt_b_sys_unlink",
    "rt_b_unix_accept",
    "rt_b_unix_close",
    "rt_b_unix_connect",
    "rt_b_unix_listen",
    "rt_b_unix_write",
    "rt_b_unix_write_bounded",
    "rt_b_proc_write",
    "rt_b_proc_wait"
  ], new Map());
}

/**
 * Audited partial XMM clobber masks for non-vzeroupper rt_* helpers whose x86-64 disassembly touches a bounded
 * subset of XMM registers. Any routine that executes vzeroupper (clobbering upper YMM0..15) is omitted so it
 * fails closed to 65535.
 */
/** @returns {XaiStrIntMap} */
function xavRtXmmPartialMap() {
  const __th_1 = new Map();
  const __th_2 = xavBuildMaskMapLoop(["rt_b_string_ref"], 1n, __th_1);
  const __th_3 = xavBuildMaskMapLoop(["rt_cmp", "rt_cmp_i", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq"], 3n, __th_2);
  const __th_4 = xavBuildMaskMapLoop([
    "rt_b_f64_i64",
    "rt_b_f64_sqrt",
    "rt_b_f64_to_int",
    "rt_b_f64_to_str",
    "rt_b_f64_vec_from_list",
    "rt_b_print",
    "rt_b_print_err",
    "rt_b_at",
    "rt_b_format_sexp"
  ], 15n, __th_3);
  const __th_5 = xavBuildMaskMapLoop([
    "rt_b_f64",
    "rt_b_f64_add",
    "rt_b_f64_sub",
    "rt_b_f64_mul",
    "rt_b_f64_div",
    "rt_b_f64_floor",
    "rt_b_f64_ceil",
    "rt_b_f64_trunc",
    "rt_b_f64_eq",
    "rt_b_f64_lt",
    "rt_b_f64_gt",
    "rt_b_int",
    "rt_b_f64_vec_set",
    "rt_fbip_f64_vec_set"
  ], 32783n, __th_4);
  return xavBuildMaskMapLoop(["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 32767n, __th_5);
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

/** Fallback k-step walk for legacy list-shaped runtime tables. */
// local
/** @param {bigint} k */
function xavRtTblList(rtTbls, k, dflt) {
  if ((!pairp(rtTbls))) {
    return dflt;
  } else if ((k <= 0n)) {
    return head(rtTbls);
  } else {
    return xavRtTblList(tail(rtTbls), al_wrap((k - 1n)), dflt);
  }
}

/** Slot `k` of the runtime tables record (O(1) on vec `tbls`, k-step walk on legacy list `rt-tbls`), or `dflt`. */
/** @param {bigint} k */
function xavRtTbl(rtTbls, k, dflt) {
  if (vecp(rtTbls)) {
    if (((k >= 0n) && (k < al_len(rtTbls)))) {
      return al_at(rtTbls, k);
    } else {
      return dflt;
    }
  } else {
    return xavRtTblList(rtTbls, k, dflt);
  }
}

/** Return true if `fn-name` is in `mir-nhr` (O(1) cached slot 18 on per-fn vec `rt-tbls`, else map lookup). */
/** @param {string} fnName @returns {boolean} */
function xavRtInNhrP(rtTbls, fnName) {
  if ((vecp(rtTbls) && (al_len(rtTbls) >= 22n))) {
    return al_at(rtTbls, 18n);
  } else {
    const mnhr = xavRtTbl(rtTbls, 5n, null);
    return (al_bool((!(mnhr === null))) && al_bool(mnhr.has(fnName)));
  }
}

/** Return true if `fn-name` is a bound AIR-L `raw-mv` function (O(1) cached slot 19 on per-fn vec `rt-tbls`). */
/** @param {string} fnName @returns {boolean} */
function xavRtInRawMvP(rtTbls, fnName) {
  if ((vecp(rtTbls) && (al_len(rtTbls) >= 22n))) {
    return al_at(rtTbls, 19n);
  } else {
    const rm = xavRtTbl(rtTbls, 16n, null);
    return (al_bool((!(rm === null))) && al_bool(rm.has(fnName)));
  }
}

/** Return true if `fn-name` is in `mir-ipra` (O(1) cached slot 21 on per-fn vec `rt-tbls`). */
/** @param {string} fnName @returns {boolean} */
function xavRtInIpraP(rtTbls, fnName) {
  if ((vecp(rtTbls) && (al_len(rtTbls) >= 22n))) {
    return al_at(rtTbls, 21n);
  } else {
    const mp = xavRtTbl(rtTbls, 13n, null);
    return (al_bool((!(mp === null))) && al_bool(mp.has(fnName)));
  }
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
/** @param {XaiStrIntMap} fnMvMin @returns {[bigint, bigint, bigint, bigint]} */
function xavCallClobberMasks(lbl, rtTbls, fnMvMin) {
  const raxOnly = (vecp(rtTbls) ? al_at(rtTbls, 1n) : nth(1n, rtTbls));
  const ccaSet = (vecp(rtTbls) ? al_at(rtTbls, 2n) : nth(2n, rtTbls));
  const xmmPres = (vecp(rtTbls) ? al_at(rtTbls, 3n) : nth(3n, rtTbls));
  const xmmPart = (vecp(rtTbls) ? al_at(rtTbls, 4n) : nth(4n, rtTbls));
  if (al_truthy(xavMvUserCallP(lbl))) {
    const isF64abi = (stringp(lbl) ? xavStrEndsWithP(lbl, "$f64") : null);
    const mvn0 = (
      ((!(lbl === null)) && (!(al_truthy(xavStrStartsWithP(lbl, "rt_")))))
        ? al_map_get_or(fnMvMin, xavNormCalleeFn(lbl), 1n)
        : 1n
    );
    const mvn = ((mvn0 > 4n) ? 1n : mvn0);
    const gclr = ((mvn >= 4n) ? 263n : ((mvn === 3n) ? 7n : ((mvn === 2n) ? 5n : 1n)));
    const gset = (4038n & (gclr ^ 65535n));
    if (al_truthy(isF64abi)) {
      return [4039n, 0n, 65534n, 1n];
    } else {
      return [gset, gclr, 65535n, 0n];
    }
  } else if (al_equal(lbl, "rt_apply_tp")) {
    return [3014n, 1025n, 65535n, 0n];
  } else if (al_equal(lbl, "rt_x64_wr_slow")) {
    return [2048n, 1024n, 0n, 0n];
  } else if (raxOnly.has(lbl)) {
    return [0n, 1n, 0n, 0n];
  } else if (ccaSet.has(lbl)) {
    return [70n, 1n, 0n, 0n];
  } else if (xmmPres.has(lbl)) {
    return [4038n, 1n, 0n, 0n];
  } else if (xmmPart.has(lbl)) {
    return [4038n, 1n, (xmmPart.get(lbl) ?? null), 0n];
  } else if ((xavAmirVecScratchSize(lbl) > 0n)) {
    return [4038n, 65537n, 65535n, 0n];
  } else {
    return [4038n, 1n, 65535n, 0n];
  }
}

/** Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15 (an exact fixnum, never an f64). */
/** @returns {boolean} */
function xavRegOkP(x) {
  return (al_truthy(fixnump(x)) ? (al_bool((x >= 0n)) && al_bool((x <= 15n))) : null);
}

/** Check that a displacement or immediate is an exact integer (never an f64) fitting in a signed 32-bit integer. */
/** @returns {boolean} */
function xavI32OkP(x) {
  return (al_truthy(fixnump(x)) ? (al_bool((x >= -2147483648n)) && al_bool((x <= 2147483647n))) : null);
}

/** Check that a 64-bit immediate is an exact integer (never an f64) within signed/unsigned 64-bit bounds. */
/** @returns {boolean} */
function xavI64OkP(x) {
  return (
    numberp(x) &&
    (
      al_bool((!f64p(x))) &&
      (al_bool((x >= -9223372036854775808n)) && al_bool((x <= 18446744073709551615n)))
    )
  );
}

/** Check exact arity and register/immediate classes for the W13-D numeric MIR forms. */
/** @param {string} fnName @param {bigint} idx @param {bigint} op @param {bigint} alen @returns {(string | null)} */
function xavCheckFpxInst(ins, fnName, idx, op, alen) {
  const s = xavI2(ins);
  const u = xavI3(ins);
  const ok = (
    al_truthy(xavRegOkP(xavI1(ins)))
      ? (() => {
        switch (op) {
          case 215n:
          case 216n:
          {
            return ((alen === 4n) ? (al_truthy(xavRegOkP(s)) ? xavRegOkP(u) : null) : null);
          }
          case 220n:
          {
            return (
              (alen === 3n)
                ? (al_truthy(fixnump(s)) ? (al_bool((s >= 0n)) && al_bool((s <= 255n))) : null)
                : null
            );
          }
          case 221n:
          case 223n:
          {
            return (
              (alen === 4n)
                ? (
                  al_truthy(xavRegOkP(s))
                    ? (al_truthy(fixnump(u)) ? (al_bool((u >= 0n)) && al_bool((u <= 255n))) : null)
                    : null
                )
                : null
            );
          }
          case 226n:
          {
            return (
              (alen === 4n)
                ? (al_truthy(xavRegOkP(s)) ? (al_truthy(fixnump(u)) ? al_bool((u === 0n)) : null) : null)
                : null
            );
          }
          default:
          {
            return ((alen === 3n) ? xavRegOkP(s) : null);
          }
        }
      })()
      : null
  );
  if (al_truthy(ok)) {
    return null;
  } else {
    return (fnName + "@" + al_str(idx) + ": invalid numeric SIMD operand in op " + al_str(op));
  }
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
              (!(al_equal(lbl, fnName) ||
                al_equal(lbl, (fnName + "$u")) ||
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
        case 263n:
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
          if (((alen === 3n) && al_truthy(xavRegOkP(xavI1(ins))) && al_truthy(xavRegOkP(xavI2(ins))))) {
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
        case 261n:
        {
          if (((alen === 4n) &&
            al_truthy(xavRegOkP(xavI1(ins))) &&
            al_truthy(xavRegOkP(xavI2(ins))) &&
            al_truthy(xavI32OkP(xavI3(ins))))) {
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
            al_truthy(xavRegOkP(xavI1(ins))) &&
            al_truthy(xavI32OkP(xavI2(ins))) &&
            al_truthy(xavRegOkP(xavI3(ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid mem-reg operand/disp in op " + al_str(op));
          }
        }
        case 4n:
        {
          if (((alen === 3n) && al_truthy(xavRegOkP(xavI1(ins))) && al_truthy(xavI64OkP(xavI2(ins))))) {
            return null;
          } else {
            return (fnName + "@" + al_str(idx) + ": invalid mov-ri operand/imm64");
          }
        }
        case 5n:
        case 6n:
        {
          if ((!((alen === 3n) && al_truthy(xavValidCcP(xavI1(ins))) && al_truthy(xavLblOperandOkP(xavI2(ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid jcc condition/label in op " + al_str(op));
          } else {
            const tgt = xavI2(ins);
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
          if ((!((alen === 2n) && al_truthy(xavLblOperandOkP(xavI1(ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid jmp label in op " + al_str(op));
          } else {
            const tgt = xavI1(ins);
            const k = xavLblKey(tgt);
            if ((localLbls.has(k) ||
              fnEntries.has(k) ||
              (stringp(tgt) && al_truthy(stringEqAt(tgt, 0n, "rt_"))))) {
              return null;
            } else {
              return (fnName + "@" + al_str(idx) + ": jmp target neither local nor valid fn entry/rt_*: " + al_str(tgt));
            }
          }
        }
        case 9n:
        {
          if ((!((alen === 2n) && al_truthy(xavLblOperandOkP(xavI1(ins)))))) {
            return (fnName + "@" + al_str(idx) + ": invalid call label");
          } else {
            const tgt = xavI1(ins);
            const k = xavLblKey(tgt);
            if ((fnEntries.has(k) || (stringp(tgt) && al_truthy(stringEqAt(tgt, 0n, "rt_"))))) {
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
    case 266n:
    {
      if (((alen === 3n) && al_truthy(xavRegOkP(xavI1(ins))) && al_truthy(xavI32OkP(xavI2(ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid alu/gs imm32 operand in op " + al_str(op));
      }
    }
    case 15n:
    case 16n:
    {
      if (((alen === 3n) && al_truthy(xavRegOkP(xavI1(ins))) && al_truthy(xavLblOperandOkP(xavI2(ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid rip-load operand in op " + al_str(op));
      }
    }
    case 17n:
    {
      if (((alen === 3n) && al_truthy(xavLblOperandOkP(xavI1(ins))) && al_truthy(xavRegOkP(xavI2(ins))))) {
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
    case 207n:
    case 235n:
    case 236n:
    case 238n:
    {
      if (((alen === 2n) && al_truthy(xavRegOkP(xavI1(ins))))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": invalid unary reg operand in op " + al_str(op));
      }
    }
    case 20n:
    {
      if (((alen === 2n) && al_truthy(xavI32OkP(xavI1(ins))))) {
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
    case 227n:
    case 228n:
    case 229n:
    case 230n:
    case 231n:
    case 232n:
    case 233n:
    case 234n:
    case 237n:
    case 243n:
    case 244n:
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
        al_truthy(xavRegOkP(xavI1(ins))) &&
        numberp(xavI2(ins)) &&
        (xavI2(ins) >= 0n) &&
        (xavI2(ins) <= 63n))) {
        return null;
      } else {
        return (fnName + "@" + al_str(idx) + ": shift immediate out of 0..63 in op " + al_str(op));
      }
    }
    case 137n:
    {
      if (((alen === 3n) &&
        al_truthy(xavRegOkP(xavI1(ins))) &&
        numberp(xavI2(ins)) &&
        (xavI2(ins) >= 0n) &&
        (xavI2(ins) <= 31n))) {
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
      if ((((alen === 4n) ||
          ((alen === 5n) && ((op === 110n) || (op === 125n)) && al_equal(nth(4n, ins), 0n))) &&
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
                      : (
                        (op === 60n)
                          ? true
                          : ((op === 9n) ? (pairp(tail(ins)) ? xavTrapLabelP(xavI1(ins)) : null) : null)
                      )
                  )
              )
          )
      )
  );
}

/**
 * True when MIR instruction `ins` (opcode `op`) can consume unsigned upper bounds: a jump-table dispatch or table
 * address (`lea-rip` of an `xjtbl_*` label, whose loads are bounded), a staged-array call, or a multi-value count store.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} op @returns {boolean} */
function xavInstNeedsUbndP(ins, op) {
  if ((op === 60n)) {
    return true;
  } else if ((op === 15n)) {
    const l = xavI2(ins);
    return (stringp(l) ? xavStrContainsP(l, "xjtbl_") : null);
  } else if ((op === 71n)) {
    return al_equal(xavI1(ins), 216n);
  } else if ((((op === 5n) || (op === 6n)) && pairp(tail(ins)) && pairp(tail(tail(ins))))) {
    const tgt = xavI2(ins);
    return (
      stringp(tgt)
        ? (
          al_equal(tgt, "rt_call_clo")
            ? true
            : (al_equal(tgt, "rt_f16_widen_v") ? true : xavRtVariadicNameP(tgt))
        )
        : null
    );
  } else if ((((op === 7n) || (op === 8n) || (op === 9n)) && pairp(tail(ins)))) {
    const tgt = xavI1(ins);
    return (
      stringp(tgt)
        ? (
          al_equal(tgt, "rt_call_clo")
            ? true
            : (al_equal(tgt, "rt_f16_widen_v") ? true : xavRtVariadicNameP(tgt))
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * True when MIR instruction `ins` (opcode `op`) can read `cd.ptr60` or distinguish `'nfx` from `'nfx-nil`
 * (`cmp-ri`, whose `r != 7` edge clears a nil-only `nfx` (xav-nonnil-guard-edge), `and-rr`, non-tag `and-ri`, lock RMW,
 * GPR->XMM, XMM/YMM loads, `mov-ripr`, writable-TC `mov-gsr`, or `'tcb` base load `gs:[0]`).
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} op @returns {boolean} */
function xavInstNeedsPtr60P(ins, op) {
  switch (op) {
    case 10n:
    case 17n:
    case 26n:
    case 72n:
    case 73n:
    case 74n:
    case 79n:
    case 81n:
    case 92n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 171n:
    case 259n:
    {
      return true;
    }
    case 31n:
    {
      return (
        pairp(tail(ins))
          ? (
            (!(al_equal(xavI1(ins), 4n)))
              ? (
                pairp(tail(tail(ins)))
                  ? (() => {
                    const imm = xavI2(ins);
                    return al_bool((!(numberp(imm) && (imm >= 0n) && (imm <= 7n))));
                  })()
                  : null
              )
              : null
          )
          : null
      );
    }
    case 70n:
    {
      return (pairp(tail(ins)) && (pairp(tail(tail(ins))) && al_equal(xavI2(ins), 0n)));
    }
    case 71n:
    {
      return (
        pairp(tail(ins))
          ? (() => {
            const off = xavI1(ins);
            return (
              numberp(off) &&
              (
                (al_bool((off < 232n)) && al_bool((al_wrap((off + 8n)) > 216n))) ||
                (al_bool((off < 336n)) && al_bool((al_wrap((off + 8n)) > 328n)))
              )
            );
          })()
          : null
      );
    }
    default:
    {
      return null;
    }
  }
}

/**
 * True when MIR instruction `ins` (opcode `op`) reads the closure CFI or fuel state of Section 9d (a static CFI sink):
 * an indirect call or jump, a sandbox fuel store, or a direct transfer to a closure-taking runtime routine
 * (xav-amir-cfi-rt-kind). A function with no such sink and no direct transfer into an r10-reading closure body is
 * verified with fail-closed constant CFI slots (xav-amir-verify-fn), so no CFI word is computed for it.
 */
// local
/** @param {readonly unknown[]} ins @param {bigint} op @returns {boolean} */
function xavInstNeedsCfiP(ins, op) {
  switch (op) {
    case 59n:
    case 60n:
    {
      return true;
    }
    case 71n:
    {
      return (pairp(tail(ins)) && al_equal(xavI1(ins), 328n));
    }
    case 5n:
    case 6n:
    {
      return (pairp(tail(ins)) && (pairp(tail(tail(ins))) && al_bool((xavAmirCfiRtKind(xavI2(ins)) > 0n))));
    }
    case 7n:
    case 8n:
    case 9n:
    {
      return (pairp(tail(ins)) && al_bool((xavAmirCfiRtKind(xavI1(ins)) > 0n)));
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Single-pass CFG builder: builds flat block-range vector `(cons start end)`, block count, `l2b`, label list, packed
 * need bits (bit 0 = `need-ubnd`, bit 1 = `need-ptr60`, bit 2 = the static CFI sink flag `need-cfi`,
 * xav-inst-needs-cfi-p), the user function entries whose exact address a lea-rip takes (`erefs`) and the
 * `(idx . lbl)` static closure records it takes (`crefs`, xav-sclo-roots), without intermediate
 * `bstarts`/`l2i`/`i2b` sorting.
 */
/** @param {readonly unknown[]} insts @param {bigint} idx @param {bigint} curStart @param {bigint} nb @param {boolean} prevTerm @param {readonly unknown[]} bacc @param {XaiStrIntMap} l2b @param {readonly unknown[]} llist @param {bigint} nfBits @param {readonly unknown[]} erefs @param {readonly unknown[]} crefs @returns {readonly unknown[]} */
function xavIndexFnLoop(insts, idx, curStart, nb, prevTerm, bacc, l2b, llist, nfBits, erefs, crefs) {
  if ((insts === null)) {
    const hasTail = al_bool((curStart < idx));
    const bacc2 = (al_truthy(hasTail) ? cons(cons(curStart, idx), bacc) : bacc);
    const nb2 = (al_truthy(hasTail) ? al_wrap((nb + 1n)) : nb);
    return [
      idx,
      vec(...reverse(bacc2)),
      nb2,
      l2b,
      reverse(llist),
      al_bool((!((nfBits & 1n) === 0n))),
      al_bool((!((nfBits & 2n) === 0n))),
      al_bool((!((nfBits & 4n) === 0n))),
      erefs,
      crefs
    ];
  } else {
    const ins = head(insts);
    const op = head(ins);
    const isLbl = (al_bool((op === 0n)) && pairp(tail(ins)));
    const newBlk = ((idx > curStart) ? (al_truthy(isLbl) ? isLbl : prevTerm) : null);
    const bacc1 = (al_truthy(newBlk) ? cons(cons(curStart, idx), bacc) : bacc);
    const nb1 = (al_truthy(newBlk) ? al_wrap((nb + 1n)) : nb);
    const cs1 = (al_truthy(newBlk) ? idx : curStart);
    const l2b1 = (al_truthy(isLbl) ? mapPut(l2b, xavLblKey(xavI1(ins)), nb1) : l2b);
    const llist1 = (al_truthy(isLbl) ? cons(xavI1(ins), llist) : llist);
    const termP = xavIsTermInstP(ins);
    const nf1 = ((((nfBits & 1n) === 0n) && al_truthy(xavInstNeedsUbndP(ins, op))) ? (nfBits | 1n) : nfBits);
    const nf2 = ((((nf1 & 2n) === 0n) && al_truthy(xavInstNeedsPtr60P(ins, op))) ? (nf1 | 2n) : nf1);
    const nf3 = ((((nf2 & 4n) === 0n) && al_truthy(xavInstNeedsCfiP(ins, op))) ? (nf2 | 4n) : nf2);
    const lrip = (al_bool((op === 15n)) && (pairp(tail(ins)) && (pairp(tail(tail(ins))) && stringp(xavI2(ins)))));
    const er1 = (
      (al_truthy(lrip) &&
        (stringFind(xavI2(ins), "xfn", 0n) >= 0n) &&
        (al_truthy(xavAmirUserNsP(xavI2(ins), "xfn_")) || al_truthy(xavAmirUserNsP(xavI2(ins), "xfn:"))))
        ? cons(xavI2(ins), erefs)
        : erefs
    );
    const cr1 = (
      (al_truthy(lrip) &&
        (stringFind(xavI2(ins), "xclo", 0n) >= 0n) &&
        al_truthy(xavScloLblP(xavI2(ins))))
        ? cons(cons(idx, xavI2(ins)), crefs)
        : crefs
    );
    return xavIndexFnLoop(tail(insts), al_wrap((idx + 1n)), cs1, nb1, termP, bacc1, l2b1, llist1, nf3, er1, cr1);
  }
}

/**
 * Build O(1) instruction vector, flat block vector, block count, `l2b` map, label list, `need-ubnd`, `need-ptr60`, the
 * static CFI sink flag, the lea-rip user entry references and the lea-rip static closure records (xav-index-fn-loop)
 * in one pass: (n imap bvec nb l2b llist need-ubnd need-ptr60 need-cfi erefs crefs).
 */
/** @param {readonly unknown[]} insts @returns {readonly unknown[]} */
function xavIndexFn(insts) {
  const res = xavIndexFnLoop(insts, 0n, 0n, 0n, null, null, new Map(), null, 0n, null, null);
  return [
    nth(0n, res),
    vec(...insts),
    nth(1n, res),
    nth(2n, res),
    nth(3n, res),
    nth(4n, res),
    nth(5n, res),
    nth(6n, res),
    nth(7n, res),
    nth(8n, res),
    nth(9n, res)
  ];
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
      (xavI1(i1) === dstReg) &&
      (head(i2) === 15n) &&
      (xavI1(i2) === xavI2(i1)) &&
      stringp(xavI2(i2)) &&
      al_truthy(xavStrContainsP(xavI2(i2), ".Lctbl_")))) {
      return xavI2(i2);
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
      const b = (l2b.get(xavLblKey(lbl)) ?? null);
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
/** @param {bigint} b @param {bigint} nb @param {XaiBlkVec} bmap @param {XaiInstVec} imap @param {readonly unknown[]} llist @param {XaiStrIntMap} l2b @param {string} fnName */
function xavBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName) {
  const br = al_at(bmap, b);
  const s = head(br);
  const e = tail(br);
  const lastIdx = al_wrap((e - 1n));
  const ins = al_at(imap, lastIdx);
  const op = head(ins);
  const hasFall = al_bool((al_wrap((b + 1n)) < nb));
  const fall = (al_truthy(hasFall) ? [al_wrap((b + 1n))] : null);
  if (((op === 7n) || (op === 8n))) {
    const k = xavLblKey(xavI1(ins));
    if (l2b.has(k)) {
      return [[(l2b.get(k) ?? null)], null, null];
    } else {
      return [null, null, null];
    }
  } else if (((op === 5n) || (op === 6n))) {
    if ((!al_truthy(hasFall))) {
      return [null, null, (fnName + "@" + al_str(lastIdx) + ": conditional branch falls off end of function without ret/jmp/trap")];
    } else {
      const k = xavLblKey(xavI2(ins));
      if (l2b.has(k)) {
        return [cons((l2b.get(k) ?? null), fall), null, null];
      } else {
        return [fall, null, null];
      }
    }
  } else if ((op === 21n)) {
    return [null, null, null];
  } else if ((op === 60n)) {
    const tlbl = xavJtblLabelAt(imap, s, lastIdx, xavI1(ins));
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
  } else if (((op === 9n) && al_truthy(xavTrapLabelP(xavI1(ins))))) {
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
 * Rows `(KEY PRED (add EDGE ...) (remove EDGE ...))`: KEY an AIR-L op or terminator, or `(fn KIND)` for a
 * function-level emission owned by no occurrence; PRED names the backend predicate under which the row applies.
 */
/** @returns {readonly unknown[]} */
function xavX64LowerEdges() {
  return [
    ["l.sdiv", sym("always"), [sym("add"), [sym("call"), "rt_div_zero"]], [sym("remove")]],
    ["l.udiv", sym("always"), [sym("add"), [sym("call"), "rt_div_zero"]], [sym("remove")]],
    ["l.srem", sym("always"), [sym("add"), [sym("call"), "rt_div_zero"]], [sym("remove")]],
    ["l.urem", sym("always"), [sym("add"), [sym("call"), "rt_div_zero"]], [sym("remove")]],
    ["l.alloc", sym("always"), [sym("add"), [sym("call"), "rt_alloc"]], [sym("remove")]],
    [
      "l.alloc.fill",
      sym("always"),
      [sym("add"), [sym("call"), "rt_alloc"], [sym("call"), "rt_rem_slot"]],
      [sym("remove")]
    ],
    ["l.store.wb", sym("always"), [sym("add"), [sym("call"), "rt_rem_slot"]], [sym("remove")]],
    [
      "h.clo.new",
      sym("always"),
      [sym("add"), [sym("call"), "rt_alloc_clo"], [sym("call"), "rt_rem_slot"]],
      [sym("remove")]
    ],
    ["call.clo", sym("always"), [sym("add"), [sym("call"), "rt_call_clo"]], [sym("remove")]],
    ["h.mv.call", sym("always"), [sym("add"), [sym("call"), "rt_call_clo"]], [sym("remove")]],
    ["h.arena.enter", sym("always"), [sym("add"), [sym("call"), "rt_arena_enter"]], [sym("remove")]],
    ["h.arena.exit", sym("one-value"), [sym("add"), [sym("call"), "rt_arena_exit"]], [sym("remove")]],
    [
      "h.arena.exit",
      sym("multi-value"),
      [sym("add"), [sym("call"), "rt_arena_exit_mv"]],
      [sym("remove")]
    ],
    ["h.catch.enter", sym("always"), [sym("add"), [sym("call"), "rt_err_catch_depth"]], [sym("remove")]],
    [
      "call.rt",
      sym("rt-in-nursery-1x1"),
      [sym("add")],
      [sym("remove"), [sym("call"), "rt_w1d_in_nursery"]]
    ],
    [
      "call.rt",
      sym("rt-vec-writable-1x1"),
      [sym("add"), [sym("call"), "rt_x64_wr_slow"]],
      [sym("remove"), [sym("call"), "rt_w1d_vec_writable"]]
    ],
    [
      "call.rt",
      sym("rt-hash-seed-0x1"),
      [sym("add")],
      [sym("remove"), [sym("call"), "rt_w1d_hash_seed"]]
    ],
    [
      "br",
      sym("fused-writable-probe"),
      [sym("add"), [sym("call"), "rt_x64_wr_slow"]],
      [sym("remove"), [sym("call"), "rt_w1d_in_nursery"], [sym("call"), "rt_w1d_vec_writable"]]
    ],
    ["tailcall.clo", sym("unguarded"), [sym("add"), [sym("call"), "rt_call_clo"]], [sym("remove")]],
    [
      "tailcall.clo",
      sym("guarded"),
      [
        sym("add"),
        [sym("call"), "rt_call_clo"],
        [sym("tail"), "rt_tail_guard"],
        [sym("call"), "rt_tail_guard_chk"]
      ],
      [sym("remove")]
    ],
    ["tailcall", sym("self-unguarded"), [sym("add")], [sym("remove"), [sym("tail"), "F"]]],
    [
      "tailcall",
      sym("guarded"),
      [sym("add"), [sym("addr"), "F"], [sym("tail"), "rt_tail_guard"]],
      [sym("remove"), [sym("tail"), "F"]]
    ],
    ["tailcall.u", sym("self-unguarded"), [sym("add")], [sym("remove"), [sym("tail"), "F"]]],
    [
      "tailcall.u",
      sym("guarded"),
      [sym("add"), [sym("addr"), "F"], [sym("tail"), "rt_tail_guard"]],
      [sym("remove"), [sym("tail"), "F"]]
    ],
    ["tailcall.rt", sym("self-unguarded"), [sym("add")], [sym("remove"), [sym("tail"), "F"]]],
    [
      "tailcall.rt",
      sym("guarded"),
      [sym("add"), [sym("addr"), "F"], [sym("tail"), "rt_tail_guard"]],
      [sym("remove"), [sym("tail"), "F"]]
    ],
    [
      "tailcall.rt",
      sym("variadic"),
      [sym("add"), [sym("call"), "F"], [sym("call"), "rt_tail_guard_chk"]],
      [sym("remove"), [sym("tail"), "F"]]
    ],
    ["trap", sym("type"), [sym("add"), [sym("call"), "rt_err_type"]], [sym("remove")]],
    ["trap", sym("pair"), [sym("add"), [sym("call"), "rt_err_pair"]], [sym("remove")]],
    ["trap", sym("int"), [sym("add"), [sym("call"), "rt_err_not_num"]], [sym("remove")]],
    ["trap", sym("i64"), [sym("add"), [sym("call"), "rt_err_i64_val"]], [sym("remove")]],
    ["trap", sym("bounds"), [sym("add"), [sym("call"), "rt_prim_oob"]], [sym("remove")]],
    ["trap", sym("arity"), [sym("add"), [sym("call"), "rt_err_arity"]], [sym("remove")]],
    ["trap", sym("overflow"), [sym("add"), [sym("call"), "rt_err_i64raw_ovf"]], [sym("remove")]],
    ["trap", sym("cap"), [sym("add"), [sym("call"), "rt_sb_cap_err"]], [sym("remove")]],
    ["trap", sym("stack"), [sym("add"), [sym("call"), "rt_sb_stack_err"]], [sym("remove")]],
    ["trap", sym("fuel"), [sym("add"), [sym("call"), "rt_sandbox_fuel_err"]], [sym("remove")]],
    ["trap", sym("oom"), [sym("add"), [sym("call"), "rt_gc_oom"]], [sym("remove")]],
    ["trap", sym("match_arity"), [sym("add"), [sym("call"), "rt_err_match_arity"]], [sym("remove")]],
    ["trap", sym("match_fail"), [sym("add"), [sym("call"), "rt_err_match_fail"]], [sym("remove")]],
    [
      "trap",
      sym("user"),
      [sym("add"), [sym("call"), "rt_b_error"], [sym("call"), "rt_err_val"]],
      [sym("remove")]
    ],
    ["unreachable", sym("always"), [sym("add"), [sym("call"), "rt_err_type"]], [sym("remove")]],
    ["h.catch-ret", sym("values-0-1"), [sym("add"), [sym("tail"), "rt_unwind_return"]], [sym("remove")]],
    [
      "h.catch-ret",
      sym("values-n"),
      [sym("add"), [sym("cjmp"), "rt_unwind_return"], [sym("call"), "rt_arena_unwind_to"]],
      [sym("remove")]
    ],
    [
      [sym("fn"), sym("prologue")],
      sym("stack-guard"),
      [sym("add"), [sym("cjmp"), "rt_sb_stack_err"]],
      [sym("remove")]
    ],
    [
      [sym("fn"), sym("prologue")],
      sym("frame-above-i32"),
      [sym("add"), [sym("tail"), "rt_sb_stack_err"]],
      [sym("remove")]
    ],
    [
      [sym("fn"), sym("prologue")],
      sym("sandbox-fuel"),
      [sym("add"), [sym("cjmp"), "rt_sandbox_fuel_err"]],
      [sym("remove")]
    ],
    [
      [sym("fn"), sym("loop-header")],
      sym("sandbox-fuel-frameless"),
      [sym("add"), [sym("cjmp"), "rt_sandbox_fuel_err"]],
      [sym("remove")]
    ],
    [
      [sym("fn"), sym("loop-header")],
      sym("sandbox-fuel-framed"),
      [sym("add"), [sym("call"), "rt_sandbox_fuel_err"]],
      [sym("remove")]
    ]
  ];
}

/**
 * Runtime names the x86-64 selectors only compare and never emit as an edge: the syscall name table, the `nogc` /
 * `nhr` / `tco-rt-ok` whitelists, the noreturn-label predicate, the stack-guard matcher, name-prefix tests and the JIT-only init.
 */
/** @returns {readonly unknown[]} */
function xavX64LowerEdgeNonEdges() {
  return [
    "rt_sigaction",
    "rt_",
    "rt_err_",
    "rt_arena_",
    "rt_fatal_str",
    "rt_prim_oob_val",
    "rt_map_get_str_range",
    "rt_ffi_memset",
    "rt_equal_bool",
    "rt_b_recv_stash_put",
    "rt_b_map_has_sym_raw",
    "rt_b_map_has_raw",
    "rt_b_map_has",
    "rt_b_map_get_sym_raw",
    "rt_b_map_get_raw",
    "rt_b_map_get_id_sub",
    "rt_b_map_get_str_sub",
    "rt_b_map_get",
    "rt_b_fx_sub",
    "rt_b_fx_mul",
    "rt_b_fx_mod",
    "rt_b_fx_div",
    "rt_b_fx_add",
    "rt_b_equal",
    "rt_b_str_eq",
    "rt_w1d_strbuf_writable",
    "rt_w2s_jit_init_freeze",
    "rt_sha1_blocks_shani",
    "rt_alloc_slow",
    "rt_b_cons",
    "rt_b_vec2"
  ];
}

/** RW data words the lowering reads RIP-relative (CPU feature flags): data references, never code-item edges. */
/** @returns {readonly unknown[]} */
function xavX64LowerEdgeDataSyms() {
  return [
    "rt_has_fsgsbase",
    "rt_has_avx2_fma",
    "rt_has_f16c",
    "rt_has_sse41",
    "rt_has_avx512vl_dq",
    "rt_hash_seed"
  ];
}

/** True for a well-formed edge `(KIND CALLEE)` of the lowering edge table. */
// local
/** @returns {boolean} */
function xavX64EdgeOkP(e) {
  return (
    pairp(e) &&
    (
      al_bool((xavListLen(e) === 2n)) &&
      (
        stringp(nth(1n, e)) &&
        (
          al_eq(head(e), sym("call")) ||
          (al_eq(head(e), sym("tail")) || (al_eq(head(e), sym("cjmp")) || al_eq(head(e), sym("addr"))))
        )
      )
    )
  );
}

/** True when every element of `es` is a well-formed edge. */
// local
/** @returns {boolean} */
function xavX64EdgesOkP(es) {
  if ((es === null)) {
    return true;
  } else if (al_truthy(xavX64EdgeOkP(head(es)))) {
    return xavX64EdgesOkP(tail(es));
  } else {
    return null;
  }
}

/** First malformed row of the lowering edge table as a diagnostic, or "" when every row is well formed. */
/** @param {readonly unknown[]} rows @returns {string} */
function xavX64LowerEdgesErr(rows) {
  if ((rows === null)) {
    return "";
  } else {
    const r = head(rows);
    if ((pairp(r) &&
      (xavListLen(r) === 4n) &&
      (stringp(nth(0n, r)) || pairp(nth(0n, r))) &&
      symbolp(nth(1n, r)) &&
      pairp(nth(2n, r)) &&
      al_eq(head(nth(2n, r)), sym("add")) &&
      al_truthy(xavX64EdgesOkP(tail(nth(2n, r)))) &&
      pairp(nth(3n, r)) &&
      al_eq(head(nth(3n, r)), sym("remove")) &&
      al_truthy(xavX64EdgesOkP(tail(nth(3n, r)))) &&
      (pairp(tail(nth(2n, r))) || pairp(tail(nth(3n, r)))))) {
      return xavX64LowerEdgesErr(tail(rows));
    } else {
      return ("malformed x86-64 lowering edge row: " + al_str(r));
    }
  }
}

/** Callee names of every edge in `es` onto `acc`. */
// local
function xavX64EdgeNames(es, acc) {
  if ((es === null)) {
    return acc;
  } else {
    return xavX64EdgeNames(tail(es), cons(nth(1n, head(es)), acc));
  }
}

/** Every runtime name the table accounts for (row add / remove callees, non-edges, data symbols), for the static scan. */
/** @param {readonly unknown[]} rows @returns {readonly unknown[]} */
function xavX64LowerEdgeNames(rows, acc) {
  if ((rows === null)) {
    return append(acc, xavX64LowerEdgeNonEdges(), xavX64LowerEdgeDataSyms());
  } else {
    return xavX64LowerEdgeNames(tail(rows), xavX64EdgeNames(tail(nth(2n, head(rows))), xavX64EdgeNames(tail(nth(3n, head(rows))), acc)));
  }
}

/** Update `om[128]` (incoming `expfix`) and `om[133]` (outgoing TCB extra-arg `pfix` bits `0..51`) on a store to `[x28 + lo..hi)`. */
/** @param {readonly unknown[]} ins @param {bigint} base @param {bigint} lo @param {bigint} hi @param {bigint} pfix @param {XaiIntIntMap} om @returns {XaiIntIntMap} */
function xavA64GcOmTcStore(ins, base, lo, hi, pfix, om) {
  if ((!((base === 28n) && (lo < 928n) && (hi > 512n)))) {
    return om;
  } else {
    const op = head(ins);
    const om0 = (om.has(128n) ? mapDel(om, 128n) : om);
    const cur = al_map_get_or(om0, 133n, 0n);
    if (((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
      (lo >= 512n) &&
      (lo < 928n) &&
      ((lo & 7n) === 0n))) {
      const ek = (al_wrap((lo - 512n)) >> 3n);
      const rs = xavI1(ins);
      const pf = (
        al_equal(rs, 31n)
          ? true
          : (
            al_truthy(fixnump(rs))
              ? (al_bool((rs >= 0n)) && (al_bool((rs < 31n)) && al_bool((!((pfix & xavBit(rs)) === 0n)))))
              : null
          )
      );
      const nv = (al_truthy(pf) ? (cur | xavBit(ek)) : (cur & (xavBit(ek) ^ -1n)));
      if ((nv === 0n)) {
        return mapDel(om0, 133n);
      } else {
        return mapPut(om0, 133n, nv);
      }
    } else if ((al_eq(op, sym("stp-off")) &&
      (lo >= 512n) &&
      (al_wrap((lo + 8n)) <= 920n) &&
      ((lo & 7n) === 0n))) {
      const ek = (al_wrap((lo - 512n)) >> 3n);
      const r0 = xavI1(ins);
      const r1 = xavI2(ins);
      const p0 = (
        al_equal(r0, 31n)
          ? true
          : (
            al_truthy(fixnump(r0))
              ? (al_bool((r0 >= 0n)) && (al_bool((r0 < 31n)) && al_bool((!((pfix & xavBit(r0)) === 0n)))))
              : null
          )
      );
      const p1 = (
        al_equal(r1, 31n)
          ? true
          : (
            al_truthy(fixnump(r1))
              ? (al_bool((r1 >= 0n)) && (al_bool((r1 < 31n)) && al_bool((!((pfix & xavBit(r1)) === 0n)))))
              : null
          )
      );
      const v0 = (al_truthy(p0) ? (cur | xavBit(ek)) : (cur & (xavBit(ek) ^ -1n)));
      const nv = (al_truthy(p1) ? (v0 | xavBit(al_wrap((ek + 1n)))) : (v0 & (xavBit(al_wrap((ek + 1n))) ^ -1n)));
      if ((nv === 0n)) {
        return mapDel(om0, 133n);
      } else {
        return mapPut(om0, 133n, nv);
      }
    } else {
      return mapDel(om0, 133n);
    }
  }
}

/** Mark every label in `ls` into string set `s`. */
// local
/** @param {readonly unknown[]} ls @param {XaiStrSet} s @returns {XaiStrSet} */
function xavA64GcPutStrs(ls, s) {
  if ((ls === null)) {
    return s;
  } else {
    return xavA64GcPutStrs(tail(ls), (stringp(head(ls)) ? mapPut(s, head(ls), true) : s));
  }
}

/** Scan `imap[i..n)` of function `fnm` for address-taken targets (`ataken`), direct call/tail-call edges (`cs`), and non-self callers (`nsc`). */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {string} fnm @param {XaiStrIntMap} l2b @param {XaiStrSet} known @param {XaiStrSet} ataken @param {readonly unknown[]} cs @param {XaiStrSet} nsc @returns {[XaiStrSet, readonly unknown[], XaiStrSet]} */
function xavA64GcScanDcoInsts(imap, i, n, fnm, l2b, known, ataken, cs, nsc) {
  if ((i >= n)) {
    return [ataken, cs, nsc];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add")))) {
      const lbl = xavI2(ins);
      const at1 = (stringp(lbl) ? mapPut(ataken, lbl, true) : ataken);
      const at2 = (al_truthy(xavScloLblP(lbl)) ? xavA64GcPutStrs(xavScloCodeLbls(lbl), at1) : at1);
      return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, at2, cs, nsc);
    } else if (al_eq(op, sym("bl"))) {
      const tgt = xavI1(ins);
      if ((stringp(tgt) && known.has(tgt))) {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cons(tgt, cs), (al_equal(tgt, fnm) ? nsc : mapPut(nsc, tgt, true)));
      } else {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cs, nsc);
      }
    } else if (al_eq(op, sym("b"))) {
      const tgt = xavI1(ins);
      if ((stringp(tgt) && (!l2b.has(xavLblKey(tgt))) && known.has(tgt))) {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cons(tgt, cs), (al_equal(tgt, fnm) ? nsc : mapPut(nsc, tgt, true)));
      } else {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cs, nsc);
      }
    } else if (al_truthy((() => {
      switch (op) {
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      const tgt = ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) ? xavI3(ins) : xavI2(ins));
      const extP = (
        stringp(tgt) &&
        (al_bool((!l2b.has(xavLblKey(tgt)))) && al_bool((!al_truthy(xavA64TrapLblP(tgt)))))
      );
      if ((al_truthy(extP) && known.has(tgt))) {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cons(tgt, cs), (al_equal(tgt, fnm) ? nsc : mapPut(nsc, tgt, true)));
      } else if (al_truthy(extP)) {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, mapPut(ataken, tgt, true), cs, nsc);
      } else {
        return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cs, nsc);
      }
    } else {
      return xavA64GcScanDcoInsts(imap, al_wrap((i + 1n)), n, fnm, l2b, known, ataken, cs, nsc);
    }
  }
}

/**
 * Collect `(values air-exp air-wp)` over `fents`: `air-exp` has AIR `export`/`isr`/`acr-preempt` functions; `air-wp`
 * has zero-parameter `xa-cli-main`/`main` whole-program entrypoints.
 */
// local
/** @param {readonly unknown[]} fents @param {XaiStrSet} aexp @param {XaiStrSet} awp @returns {[XaiStrSet, XaiStrSet]} */
function xavA64GcAirEntrySets(fents, lmod, aexp, awp) {
  if (((fents === null) || (!pairp(lmod)))) {
    return [aexp, awp];
  } else {
    const fe = head(fents);
    const mnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : null);
    const ev = ((pairp(fe) && (xavListLen(fe) >= 7n)) ? nth(6n, fe) : null);
    const anm = ((pairp(ev) && al_eq(head(ev), sym("ev"))) ? xavT2FindAirFnTag(ev) : null);
    const afn = (stringp(anm) ? xavT2FindAirFn(lmod, anm) : (stringp(mnm) ? xavT2FindAirFn(lmod, mnm) : null));
    const b0 = ((pairp(afn) && (xavListLen(afn) >= 6n)) ? tail(tail(tail(tail(tail(afn))))) : null);
    const fa = (
      (pairp(b0) && pairp(head(b0)) && al_equal(xavAirId(head(head(b0))), "attrs"))
        ? tail(head(b0))
        : null
    );
    const exp = (
      pairp(fa)
        ? al_or(
          xavAirListHasIdP(fa, "export"),
          () => al_or(xavAirListHasIdP(fa, "isr"), () => xavAirListHasIdP(fa, "acr-preempt"))
        )
        : null
    );
    const wp = (
      pairp(afn)
        ? (
          (nth(2n, afn) === null)
            ? (() => {
              const fn1 = xavAirId(nth(1n, afn));
              return (al_equal(fn1, "xa-cli-main") || al_equal(fn1, "main"));
            })()
            : null
        )
        : null
    );
    return xavA64GcAirEntrySets(tail(fents), lmod, ((stringp(mnm) && al_truthy(exp)) ? mapPut(aexp, mnm, true) : aexp), ((stringp(mnm) && al_truthy(wp)) ? mapPut(awp, mnm, true) : awp));
  }
}

/** Forward BFS over direct call graph `edges` (`fn -> list of callees`) returning all functions reachable from `wl`. */
// local
/** @param {readonly unknown[]} wl @param {ReadonlyMap<unknown, unknown>} edges @param {XaiStrSet} vis @returns {XaiStrSet} */
function xavA64GcDcoBfs(wl, edges, vis) {
  if ((wl === null)) {
    return vis;
  } else if (vis.has(head(wl))) {
    return xavA64GcDcoBfs(tail(wl), edges, vis);
  } else {
    return xavA64GcDcoBfs(append(al_map_get_or(edges, head(wl), null), tail(wl)), edges, mapPut(vis, head(wl), true));
  }
}

/** Scan all MIR functions in `fents`, building `(values ataken edges nsc)`. */
// local
/** @param {readonly unknown[]} fents @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} known @param {XaiStrSet} ataken @param {ReadonlyMap<unknown, unknown>} edges @param {XaiStrSet} nsc @returns {[XaiStrSet, ReadonlyMap<unknown, unknown>, XaiStrSet]} */
function xavA64GcDcoScanAll(fents, cfgm, known, ataken, edges, nsc) {
  if ((fents === null)) {
    return [ataken, edges, nsc];
  } else {
    const fe = head(fents);
    const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
    if (al_equal(fnm, "")) {
      return xavA64GcDcoScanAll(tail(fents), cfgm, known, ataken, edges, nsc);
    } else {
      const c = al_map_get_or(cfgm, fnm, null);
      const imap = (pairp(c) ? nth(0n, c) : vec(...(nth(4n, fe))));
      const l2b = (
        pairp(c)
          ? nth(3n, c)
          : nth(1n, xavA64IndexLoop(nth(4n, fe), 0n, 0n, 0n, null, null, new Map(), new Map()))
      );
      const [at1, cs1, nsc1] = xavA64GcScanDcoInsts(imap, 0n, al_len(imap), fnm, l2b, known, ataken, null, nsc);
      return xavA64GcDcoScanAll(tail(fents), cfgm, known, at1, (pairp(cs1) ? mapPut(edges, fnm, cs1) : edges), nsc1);
    }
  }
}

/** Collect every callee target appearing in `edges` (`fn -> list of targets`) into `acc`. */
// local
/** @param {readonly unknown[]} ks @param {ReadonlyMap<unknown, unknown>} edges @param {XaiStrSet} acc @returns {XaiStrSet} */
function xavA64GcAllCalled(ks, edges, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return xavA64GcAllCalled(tail(ks), edges, xavA64GcPutStrs((edges.get(head(ks)) ?? null), acc));
  }
}

/** Forward BFS over direct call graph `edges` (`fn -> list of callees`) skipping nodes in `blocked`. */
// local
/** @param {readonly unknown[]} wl @param {ReadonlyMap<unknown, unknown>} edges @param {XaiStrSet} blocked @param {XaiStrSet} vis @returns {XaiStrSet} */
function xavA64GcDcoBfsSkip(wl, edges, blocked, vis) {
  if ((wl === null)) {
    return vis;
  } else if ((vis.has(head(wl)) || blocked.has(head(wl)))) {
    return xavA64GcDcoBfsSkip(tail(wl), edges, blocked, vis);
  } else {
    return xavA64GcDcoBfsSkip(append(al_map_get_or(edges, head(wl), null), tail(wl)), edges, blocked, mapPut(vis, head(wl), true));
  }
}

/** Collect MIR names in `fents` having zero declared AIR `(fix)` formal parameters (safe `ap = 0` cycle breakers). */
// local
/** @param {readonly unknown[]} fents @param {XaiStrSet} acc @returns {XaiStrSet} */
function xavA64GcZeroPfixSet(fents, lmod, acc) {
  if ((fents === null)) {
    return acc;
  } else {
    const fe = head(fents);
    const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
    if (al_equal(fnm, "")) {
      return xavA64GcZeroPfixSet(tail(fents), lmod, acc);
    } else {
      const [gm, em] = xavA64GcEntryPfix(fe, lmod);
      return xavA64GcZeroPfixSet(tail(fents), lmod, (((gm === 0n) && (em === 0n)) ? mapPut(acc, fnm, true) : acc));
    }
  }
}

/**
 * Compute `(values roots edges dead0)` over `mir-fns`: `roots` contains every function that may be entered externally
 * (`hard-r`), zero-`(fix)` unreached cycle breakers, and every node remaining on an unrooted cycle (preventing any
 * self-bootstrapping cycle); `dead0` contains non-exported, non-address-taken helpers with zero external callers.
 */
// local
/** @param {readonly unknown[]} mirFns @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} known @returns {[XaiStrSet, ReadonlyMap<unknown, unknown>, XaiStrSet]} */
function xavA64GcDcoRoots(mirFns, lmod, cfgm, known) {
  const [ataken, edges, nsc] = xavA64GcDcoScanAll(mirFns, cfgm, known, new Map(), new Map(), new Map());
  const [aexp, awp] = xavA64GcAirEntrySets(mirFns, lmod, new Map(), new Map());
  const hardR = xavListFold(((m, k) => {
    if ((al_truthy(xavEnvExtEntryP(k)) ||
      al_equal(k, "main") ||
      al_equal(k, "xfn_main") ||
      al_equal(k, "_start") ||
      ataken.has(k) ||
      aexp.has(k) ||
      awp.has(k))) {
      return mapPut(m, k, true);
    } else {
      return m;
    }
  }), new Map(), mapKeys(known));
  const dead0 = xavListFold(((m, k) => {
    if (((!hardR.has(k)) && (!nsc.has(k)))) {
      return mapPut(m, k, true);
    } else {
      return m;
    }
  }), new Map(), mapKeys(known));
  const r0 = xavListFold(((m, k) => {
    if (((!nsc.has(k)) && (!dead0.has(k)))) {
      return mapPut(m, k, true);
    } else {
      return m;
    }
  }), hardR, mapKeys(known));
  const reach = xavA64GcDcoBfs(append(mapKeys(r0), mapKeys(dead0)), edges, new Map());
  const zpf = xavA64GcZeroPfixSet(mirFns, lmod, new Map());
  const r1 = xavListFold(((m, k) => {
    if (((!reach.has(k)) && (!dead0.has(k)) && zpf.has(k))) {
      return mapPut(m, k, true);
    } else {
      return m;
    }
  }), r0, mapKeys(known));
  const reach1 = xavA64GcDcoBfs(append(mapKeys(r1), mapKeys(dead0)), edges, new Map());
  const cycR = xavListFold(((m, k) => {
    if ((reach1.has(k) || dead0.has(k) || r1.has(k))) {
      return m;
    } else if ((xavA64GcDcoBfsSkip(al_map_get_or(edges, k, null), edges, r1, new Map())).has(k)) {
      return mapPut(m, k, true);
    } else {
      return m;
    }
  }), r1, mapKeys(known));
  const reach2 = xavA64GcDcoBfs(append(mapKeys(cycR), mapKeys(dead0)), edges, new Map());
  const roots = xavListFold(((m, k) => {
    if ((reach2.has(k) || dead0.has(k))) {
      return m;
    } else {
      return mapPut(m, k, true);
    }
  }), cycR, mapKeys(known));
  return [roots, edges, dead0];
}

/**
 * Step block instructions `[i, lim)` starting from converged block in-state `st`, recording direct call sites `cs` and
 * verified closure-init `(L . (k . pfix-p))` observations `co` for `(bl "rt_rem_slot")` indices in `init-m`.
 */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} lim @param {readonly unknown[]} st @param {bigint} metaNgc @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} lf @param {XaiStrSet} known @param {ReadonlyMap<unknown, unknown>} initM @param {string} fnm @param {readonly unknown[]} cs @param {readonly unknown[]} co @returns {[boolean, readonly unknown[], boolean, readonly unknown[], readonly unknown[]]} */
function xavA64GcIoStepBlk(imap, i, lim, st, metaNgc, sn, ln, lf, known, initM, fnm, cs, co) {
  if ((i >= lim)) {
    return [true, st, null, cs, co];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    const nextBrk = (al_bool((al_wrap((i + 1n)) < lim)) && al_eq(head(al_at(imap, al_wrap((i + 1n)))), sym("brk")));
    if (al_eq(op, sym("brk"))) {
      return [true, st, true, cs, co];
    } else if ((al_eq(op, sym("bl")) &&
      stringp(xavI1(ins)) &&
      al_truthy(xavA64TrapLblP(xavI1(ins))) &&
      al_truthy(nextBrk))) {
      return [true, st, true, cs, co];
    } else {
      const cs1 = (
        (al_eq(op, sym("bl")) && stringp(xavI1(ins)) && known.has(xavI1(ins)))
          ? cons(cons(xavI1(ins), cons((al_at(st, 14n) & 255n), al_map_get_or(al_at(st, 15n), 133n, 0n))), cs)
          : cs
      );
      const co1 = (
        (al_eq(op, sym("bl")) && initM.has(i))
          ? (() => {
            const lk = (initM.get(i) ?? null);
            return cons(cons(head(lk), cons(tail(lk), xavA64GcRegPfixP(1n, al_at(st, 14n)))), co);
          })()
          : co
      );
      const [ok, nst, _msg] = xavA64GcStepInst(ins, st, metaNgc, sn, ln, lf, fnm, i);
      if ((!al_truthy(ok))) {
        return [null, nst, null, cs1, co1];
      } else if ((al_eq(op, sym("bl")) &&
        stringp(xavI1(ins)) &&
        (!((al_map_get_or(lf, xavI1(ins), 0n) & 2048n) === 0n)))) {
        return [true, nst, true, cs1, co1];
      } else {
        return xavA64GcIoStepBlk(imap, al_wrap((i + 1n)), lim, nst, metaNgc, sn, ln, lf, known, initM, fnm, cs1, co1);
      }
    }
  }
}

/** True when `tgt` is a non-returning trap or unwind runtime label (`rt_unwind_return` never returns to the caller). */
// local
/** @param {XaiStrSet} noret @returns {boolean} */
function xavA64GcNoretLblP(tgt, noret) {
  return (
    stringp(tgt)
      ? al_or(xavA64TrapLblP(tgt), () => (al_equal(tgt, "rt_unwind_return") || al_bool(noret.has(tgt))))
      : null
  );
}

/** True when block `bi` in `bmap`/`imap` has no normal return or non-`noret` external tail-exit (pure MIR check). */
// local
/** @param {readonly unknown[]} imap @param {bigint} s @param {bigint} e @param {bigint} bi @param {bigint} nb @param {XaiStrIntMap} l2b @param {readonly unknown[]} jtbls @param {XaiStrSet} noret @returns {boolean} */
function xavA64GcBlkNoretP(imap, s, e, bi, nb, l2b, jtbls, noret) {
  const lastI = al_wrap((e - 1n));
  const ins = ((lastI >= s) ? al_at(imap, lastI) : null);
  const top = (pairp(ins) ? head(ins) : null);
  switch (top) {
    case sym("ret"):
    {
      return null;
    }
    case sym("brk"):
    {
      return true;
    }
    case sym("br"):
    {
      const [isJt, tlbl, _jr] = xavA64MatchJtblBr(imap, s, lastI, xavI1(ins));
      return (al_truthy(isJt) ? (stringp(tlbl) && pairp(xavA64GcFindJtbl(jtbls, tlbl))) : null);
    }
    case sym("b"):
    {
      const tgt = xavI1(ins);
      return ((al_map_get_or(l2b, xavLblKey(tgt), -1n) >= 0n) ? true : xavA64GcNoretLblP(tgt, noret));
    }
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("tbz"):
    case sym("tbnz"):
    {
      const tgt = ((al_eq(top, sym("tbz")) || al_eq(top, sym("tbnz"))) ? xavI3(ins) : xavI2(ins));
      return ((al_map_get_or(l2b, xavLblKey(tgt), -1n) >= 0n) ? true : xavA64GcNoretLblP(tgt, noret));
    }
    default:
    {
      return al_bool((al_wrap((bi + 1n)) < nb));
    }
  }
}

/** True when every block `[bi, nb)` of one MIR function satisfies `xav-a64-gc-blk-noret-p`. */
// local
/** @param {readonly unknown[]} bmap @param {readonly unknown[]} imap @param {bigint} bi @param {bigint} nb @param {XaiStrIntMap} l2b @param {readonly unknown[]} jtbls @param {XaiStrSet} noret @returns {boolean} */
function xavA64GcFnNoretP(bmap, imap, bi, nb, l2b, jtbls, noret) {
  if ((bi >= nb)) {
    return true;
  } else if (al_truthy(xavA64GcBlkNoretP(imap, head(al_at(bmap, bi)), tail(al_at(bmap, bi)), bi, nb, l2b, jtbls, noret))) {
    return xavA64GcFnNoretP(bmap, imap, al_wrap((bi + 1n)), nb, l2b, jtbls, noret);
  } else {
    return null;
  }
}

/** Compute MIR-proven non-returning function set `noret` over `mir-fns` (bounded 4-pass LFP: zero `ret`s, only traps/unwinds). */
// local
/** @param {readonly unknown[]} mirFns @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} noret @param {bigint} rem @returns {XaiStrSet} */
function xavA64GcNoretSet(mirFns, cfgm, noret, rem) {
  if ((rem <= 0n)) {
    return noret;
  } else {
    const n1 = xavListFold(((m, fe) => {
      const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
      if ((al_equal(fnm, "") || m.has(fnm))) {
        return m;
      } else {
        const c = al_map_get_or(cfgm, fnm, null);
        const imap = (pairp(c) ? nth(0n, c) : vec(...(nth(4n, fe))));
        const ix = (pairp(c) ? null : xavA64IndexLoop(nth(4n, fe), 0n, 0n, 0n, null, null, new Map(), new Map()));
        const bmap = (pairp(c) ? nth(1n, c) : vec(...(nth(0n, ix))));
        const l2b = (pairp(c) ? nth(3n, c) : nth(1n, ix));
        const jtbls = ((xavListLen(fe) >= 6n) ? nth(5n, fe) : null);
        if (al_truthy(xavA64GcFnNoretP(bmap, imap, 0n, al_len(bmap), l2b, jtbls, m))) {
          return mapPut(m, fnm, true);
        } else {
          return m;
        }
      }
    }), noret, mirFns);
    if ((al_len(n1) === al_len(noret))) {
      return n1;
    } else {
      return xavA64GcNoretSet(mirFns, cfgm, n1, al_wrap((rem - 1n)));
    }
  }
}

/** Refine `st` on the taken edge of a conditional tail-call (`cbz`/`cbnz`/`bcond`) before reading outgoing `pfix` args. */
// local
/** @param {readonly unknown[]} st @param {string} top @param {readonly unknown[]} ins @returns {readonly unknown[]} */
function xavA64GcCondTakenSt(st, top, ins) {
  const cfxm = al_at(st, 12n);
  const cinv = al_at(st, 13n);
  const cc = (al_eq(top, sym("bcond")) ? xavI1(ins) : "");
  const eqP = (al_equal(cc, "eq") || al_equal(cc, "e"));
  const neP = al_equal(cc, "ne");
  const ccEv = (
    (al_eq(top, sym("bcond")) && (cinv <= -4n) && (cinv >= -19n) && (!(cfxm === 0n)))
      ? xavA64NzcvCcEval(cc, al_wrap((-4n - cinv)))
      : -1n
  );
  if ((al_eq(top, sym("bcond")) && al_truthy(eqP) && (cinv === -1n) && (!(cfxm === 0n)))) {
    return xavA64GcRefineFx(st, cfxm);
  } else if ((al_eq(top, sym("bcond")) && al_truthy(neP) && (cinv === -3n) && (!(cfxm === 0n)))) {
    return xavA64GcRefineFx(st, cfxm);
  } else if ((ccEv === 0n)) {
    return xavA64GcRefineFx(st, cfxm);
  } else if (al_eq(top, sym("cbz"))) {
    return xavA64GcRefineCbz(st, xavI1(ins), cfxm, cinv);
  } else if ((al_eq(top, sym("cbnz")) &&
    al_truthy(fixnump(xavI1(ins))) &&
    (xavI1(ins) >= 0n) &&
    (xavI1(ins) < 31n) &&
    (al_at(st, 15n)).has(al_wrap((750n + xavI1(ins)))))) {
    return xavA64GcRefineFx(st, ((al_at(st, 15n)).get(al_wrap((750n + xavI1(ins)))) ?? null));
  } else {
    return st;
  }
}

/** Scan all converged reachable blocks `bis` in `in-m` to compute `(values ok ret-mask call-sites clo-obs)` for one function. */
// local
/** @param {readonly unknown[]} bis @param {ReadonlyMap<unknown, unknown>} inM @param {readonly unknown[]} bmap @param {readonly unknown[]} imap @param {XaiStrIntMap} l2b @param {readonly unknown[]} jtbls @param {bigint} metaNgc @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} lf @param {XaiStrIntMap} rp @param {XaiStrSet} known @param {XaiStrSet} noret @param {ReadonlyMap<unknown, unknown>} initM @param {string} fnm @param {bigint} rm @param {readonly unknown[]} cs @param {readonly unknown[]} co @returns {[boolean, bigint, readonly unknown[], readonly unknown[]]} */
function xavA64GcCollectFnIo(bis, inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs, co) {
  if ((bis === null)) {
    return [true, rm, cs, co];
  } else {
    const bi = head(bis);
    const st = (inM.get(bi) ?? null);
    const br = al_at(bmap, bi);
    const s = head(br);
    const e = tail(br);
    const lastI = al_wrap((e - 1n));
    const lastIns = ((lastI >= s) ? al_at(imap, lastI) : null);
    const top = (pairp(lastIns) ? head(lastIns) : null);
    const isTerm = (() => {
      switch (top) {
        case sym("b"):
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        case sym("ret"):
        case sym("br"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })();
    const bodyEnd = (al_truthy(isTerm) ? lastI : e);
    const [ok, st1, dead, cs1, co1] = xavA64GcIoStepBlk(imap, s, bodyEnd, st, metaNgc, sn, ln, lf, known, initM, fnm, cs, co);
    if ((!al_truthy(ok))) {
      return [null, 0n, cs1, co1];
    } else if (al_truthy(dead)) {
      return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs1, co1);
    } else if ((!al_truthy(isTerm))) {
      const rm1 = ((al_wrap((bi + 1n)) < al_len(bmap)) ? rm : 0n);
      return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm1, cs1, co1);
    } else if (al_eq(top, sym("ret"))) {
      const g = (al_at(st1, 14n) & 255n);
      const x0Nil = al_bool((al_map_get_or(al_at(st1, 9n), 0n, -1n) === 7n));
      const nf = (
        ((!((g & 1n) === 0n)) || al_truthy(x0Nil) || (al_map_get_or(al_at(st1, 15n), 600n, 0n) === 5n))
          ? 512n
          : 0n
      );
      const pr = (
        ((al_map_get_or(al_at(st1, 15n), 136n, 0n) === 1n) ||
          (al_map_get_or(al_at(st1, 15n), 137n, 0n) === 1n) ||
          al_truthy(x0Nil))
          ? 1024n
          : 0n
      );
      const mvc = (
        (al_map_get_or(al_at(st1, 15n), 151n, 0n) === 1n)
          ? al_map_get_or(al_at(st1, 15n), 150n, 0n)
          : 0n
      );
      const mvd = ((mvc >= 2n) ? al_wrap(((g & al_wrap((xavBit(mvc) - 2n))) << 11n)) : 0n);
      return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & (g | (nf | (pr | mvd)))), cs1, co1);
    } else if (al_eq(top, sym("brk"))) {
      return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs1, co1);
    } else if (al_eq(top, sym("br"))) {
      const [isJt, tlbl, _jr] = xavA64MatchJtblBr(imap, s, lastI, xavI1(lastIns));
      const tgts = ((al_truthy(isJt) && stringp(tlbl)) ? xavA64GcFindJtbl(jtbls, tlbl) : null);
      const rm1 = ((al_truthy(isJt) && pairp(tgts)) ? rm : 0n);
      return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm1, cs1, co1);
    } else if (al_eq(top, sym("b"))) {
      const tgt = xavI1(lastIns);
      const ti = al_map_get_or(l2b, xavLblKey(tgt), -1n);
      const prS = ((al_map_get_or(al_at(st1, 15n), 136n, 0n) === 1n) ? 1024n : 0n);
      if ((ti >= 0n)) {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs1, co1);
      } else if (al_truthy(xavA64GcNoretLblP(tgt, noret))) {
        const cs2 = (
          (stringp(tgt) && known.has(tgt))
            ? cons(cons(tgt, cons((al_at(st1, 14n) & 255n), al_map_get_or(al_at(st1, 15n), 133n, 0n))), cs1)
            : cs1
        );
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs2, co1);
      } else if ((stringp(tgt) && al_truthy(xavA64GcRtFixRetP(tgt)))) {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & (513n | prS)), cs1, co1);
      } else if ((al_equal(tgt, "rt_tail_guard") &&
        (al_at(st1, 9n)).has(11n) &&
        (((al_at(st1, 9n)).get(11n) ?? null) === 1n))) {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & (513n | prS)), cs1, co1);
      } else if ((stringp(tgt) && known.has(tgt))) {
        const cs2 = cons(cons(tgt, cons((al_at(st1, 14n) & 255n), al_map_get_or(al_at(st1, 15n), 133n, 0n))), cs1);
        const trp = al_map_get_or(rp, tgt, 0n);
        const prT = (
          ((prS > 0n) ||
            ((!((trp & 1024n) === 0n)) && (!((al_map_get_or(al_at(st1, 15n), 135n, 0n) & 1n) === 0n))))
            ? 1024n
            : 0n
        );
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & ((trp & 520959n) | prT)), cs2, co1);
      } else {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, 0n, cs1, co1);
      }
    } else {
      const tgt = ((al_eq(top, sym("tbz")) || al_eq(top, sym("tbnz"))) ? xavI3(lastIns) : xavI2(lastIns));
      const ti = al_map_get_or(l2b, xavLblKey(tgt), -1n);
      const stT = ((ti >= 0n) ? st1 : xavA64GcCondTakenSt(st1, top, lastIns));
      const prS = ((al_map_get_or(al_at(stT, 15n), 136n, 0n) === 1n) ? 1024n : 0n);
      if (((ti >= 0n) || al_truthy(xavA64GcNoretLblP(tgt, noret)))) {
        const cs2 = (
          ((ti < 0n) && stringp(tgt) && known.has(tgt))
            ? cons(cons(tgt, cons((al_at(stT, 14n) & 255n), al_map_get_or(al_at(stT, 15n), 133n, 0n))), cs1)
            : cs1
        );
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, rm, cs2, co1);
      } else if ((stringp(tgt) && al_truthy(xavA64GcRtFixRetP(tgt)))) {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & (513n | prS)), cs1, co1);
      } else if ((stringp(tgt) && known.has(tgt))) {
        const cs2 = cons(cons(tgt, cons((al_at(stT, 14n) & 255n), al_map_get_or(al_at(stT, 15n), 133n, 0n))), cs1);
        const trp = al_map_get_or(rp, tgt, 0n);
        const prT = (
          ((prS > 0n) ||
            ((!((trp & 1024n) === 0n)) && (!((al_map_get_or(al_at(stT, 15n), 135n, 0n) & 1n) === 0n))))
            ? 1024n
            : 0n
        );
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, (rm & ((trp & 520959n) | prT)), cs2, co1);
      } else {
        return xavA64GcCollectFnIo(tail(bis), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, 0n, cs1, co1);
      }
    }
  }
}

/** Run MIR `pfix` worklist on one function `fe` under current `(ap, rp, cf, lf)`, returning `(values ok ret-mask eg ee cs co)`. */
// local
/** @param {readonly unknown[]} fe @param {XaiStrSet} known @param {XaiStrSet} noret @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} lf @param {XaiStrIntMap} rp @param {ReadonlyMap<unknown, unknown>} ap @param {XaiStrIntMap} cf @param {ReadonlyMap<unknown, unknown>} initM @returns {[boolean, bigint, bigint, bigint, readonly unknown[], readonly unknown[]]} */
function xavA64GcMirScanFn(fe, cfg, known, noret, sn, ln, lf, rp, ap, cf, initM) {
  const fnm = nth(0n, fe);
  const metaNgc = nth(1n, fe);
  const insts = nth(4n, fe);
  const jtbls = ((xavListLen(fe) >= 6n) ? nth(5n, fe) : null);
  const imap = (pairp(cfg) ? nth(0n, cfg) : vec(...insts));
  const ix = (pairp(cfg) ? null : xavA64IndexLoop(insts, 0n, 0n, 0n, null, null, new Map(), new Map()));
  const bmap = (pairp(cfg) ? nth(1n, cfg) : vec(...(nth(0n, ix))));
  const l2b = (pairp(cfg) ? nth(3n, cfg) : nth(1n, ix));
  const nb = al_len(bmap);
  const apE = al_map_get_or(ap, fnm, null);
  const epg = (pairp(apE) ? head(apE) : 0n);
  const epe = (pairp(apE) ? tail(apE) : 0n);
  const clom = al_map_get_or(cf, fnm, 0n);
  const [ok, _msg, inM] = xavA64GcWl(
  [0n],
  mapPut(new Map(), 0n, xavA64GcEntrySt(epg, epe, clom)),
  bmap,
  imap,
  l2b,
  jtbls,
  metaNgc,
  sn,
  ln,
  lf,
  fnm,
  0n,
  al_wrap((256n + al_wrap((nb * 32n))))
);
  if ((!al_truthy(ok))) {
    return [null, 0n, 0n, 0n, null, null];
  } else {
    const st0 = (inM.get(0n) ?? null);
    const eg = (al_at(st0, 14n) & 255n);
    const ee = al_map_get_or(al_at(st0, 15n), 128n, 0n);
    const [ok2, rm, cs, co] = xavA64GcCollectFnIo(mapKeys(inM), inM, bmap, imap, l2b, jtbls, metaNgc, sn, ln, lf, rp, known, noret, initM, fnm, 521983n, null, null);
    return [ok2, (al_truthy(ok2) ? rm : 0n), eg, ee, cs, co];
  }
}

/** Merge call-site `(tgt . (cg . ce))` list `cs` into `(values next-ap seen-call)` (narrowing `ap` via `fxand`). */
// local
/** @param {readonly unknown[]} cs @param {ReadonlyMap<unknown, unknown>} nap @param {XaiStrSet} seen @returns {[ReadonlyMap<unknown, unknown>, XaiStrSet]} */
function xavA64GcApplyCs(cs, nap, seen) {
  if ((cs === null)) {
    return [nap, seen];
  } else {
    const e = head(cs);
    const tgt = head(e);
    const cg = head(tail(e));
    const ce = tail(tail(e));
    if (nap.has(tgt)) {
      const cur = (nap.get(tgt) ?? null);
      const ng = (head(cur) & cg);
      const ne = (tail(cur) & ce);
      const nap1 = (((ng === 0n) && (ne === 0n)) ? mapDel(nap, tgt) : mapPut(nap, tgt, cons(ng, ne)));
      return xavA64GcApplyCs(tail(cs), nap1, mapPut(seen, tgt, true));
    } else {
      return xavA64GcApplyCs(tail(cs), nap, seen);
    }
  }
}

/** Drop every callee in `tgts` from `nap` (used fail-closed when a caller fails MIR verification). */
// local
/** @param {readonly unknown[]} tgts @param {ReadonlyMap<unknown, unknown>} nap @returns {ReadonlyMap<unknown, unknown>} */
function xavA64GcDropApTgts(tgts, nap) {
  if ((tgts === null)) {
    return nap;
  } else {
    return xavA64GcDropApTgts(tail(tgts), (nap.has(head(tgts)) ? mapDel(nap, head(tgts)) : nap));
  }
}

/** True when any callee in `tgts` currently has an entry in `ap`. */
// local
/** @param {readonly unknown[]} tgts @param {ReadonlyMap<unknown, unknown>} ap @returns {boolean} */
function xavA64GcCallsApP(tgts, ap) {
  if ((tgts === null)) {
    return null;
  } else if (ap.has(head(tgts))) {
    return true;
  } else {
    return xavA64GcCallsApP(tail(tgts), ap);
  }
}

/** Merge fixvec flags (`fvx`, bit 8) with MIR-verified return-summary map `rp` (bits 0..7, 9, 10, 12..18) into combined `lf` map. */
// local
/** @param {XaiStrIntMap} rp @param {XaiStrIntMap} fvx @returns {XaiStrIntMap} */
function xavA64GcCombineLf(rp, fvx) {
  return al_map_fold(((m, k, v) => {
    return mapPut(m, k, (al_map_get_or(m, k, 0n) | (v & 521983n)));
  }), fvx, rp);
}

/** Merge closure-init `(L . (k . pfix-p))` observations `co` into `(values next-cf cseen)`. */
// local
/** @param {readonly unknown[]} co @param {XaiStrIntMap} ncf @param {XaiStrIntMap} cseen @returns {[XaiStrIntMap, XaiStrIntMap]} */
function xavA64GcApplyCo(co, ncf, cseen) {
  if ((co === null)) {
    return [ncf, cseen];
  } else {
    const e = head(co);
    const tgt = head(e);
    const k = head(tail(e));
    const pf = tail(tail(e));
    const bit = xavBit(k);
    if ((!ncf.has(tgt))) {
      return xavA64GcApplyCo(tail(co), ncf, cseen);
    } else if (al_truthy(pf)) {
      return xavA64GcApplyCo(tail(co), ncf, mapPut(cseen, tgt, (al_map_get_or(cseen, tgt, 0n) | bit)));
    } else {
      const nv = ((ncf.get(tgt) ?? null) & (bit ^ -1n));
      return xavA64GcApplyCo(tail(co), ((nv === 0n) ? mapDel(ncf, tgt) : mapPut(ncf, tgt, nv)), cseen);
    }
  }
}

/** Drop every closure in `ls` from `ncf` (fail-closed when an allocating function fails MIR verification). */
// local
/** @param {readonly unknown[]} ls @param {XaiStrIntMap} ncf @returns {XaiStrIntMap} */
function xavA64GcDropCf(ls, ncf) {
  if ((ls === null)) {
    return ncf;
  } else {
    return xavA64GcDropCf(tail(ls), (ncf.has(head(ls)) ? mapDel(ncf, head(ls)) : ncf));
  }
}

/** True when any name in `ls` currently has an entry in `xai-str-int-map` `m`. */
// local
/** @param {readonly unknown[]} ls @param {XaiStrIntMap} m @returns {boolean} */
function xavA64GcAnyInImP(ls, m) {
  if ((ls === null)) {
    return null;
  } else if (m.has(head(ls))) {
    return true;
  } else {
    return xavA64GcAnyInImP(tail(ls), m);
  }
}

/** Scan backward up to `rem` straight-line instructions before `(bl "rt_alloc_clo")` at `i` for `(adr-lbl 0 L)` and `(movz 2 n 0)`. */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} rem @param {(string | null)} flbl @param {bigint} nc @param {boolean} w0 @param {boolean} w2 @returns {[(string | null), bigint, bigint]} */
function xavA64GcCloPre(imap, i, rem, flbl, nc, w0, w2) {
  if (((i < 0n) || (rem <= 0n) || (stringp(flbl) && (nc > 0n)))) {
    return [flbl, nc, -1n];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        case sym("bl"):
        case sym("blr"):
        case sym("br"):
        case sym("ret"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return [flbl, nc, -1n];
    } else {
      const wm = xavA64GprWriteMask(ins);
      const gotL = (
        al_bool((!al_truthy(w0))) &&
        (
          al_bool((flbl === null)) &&
          (al_eq(op, sym("adr-lbl")) && (al_equal(xavI1(ins), 0n) && stringp(xavI2(ins))))
        )
      );
      const gotN = (
        (!al_truthy(w2))
          ? (
            (nc <= 0n)
              ? (
                al_eq(op, sym("movz"))
                  ? (
                    al_equal(xavI1(ins), 2n)
                      ? (
                        al_equal(xavI3(ins), 0n)
                          ? (
                            al_truthy(fixnump(xavI2(ins)))
                              ? (al_bool((xavI2(ins) >= 1n)) && al_bool((xavI2(ins) <= 52n)))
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
      if (al_truthy(gotL)) {
        if ((nc > 0n)) {
          return [xavI2(ins), nc, i];
        } else {
          const [fl2, nc2, _i2] = xavA64GcCloPre(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), xavI2(ins), nc, true, (al_truthy(w2) ? w2 : al_bool((!((wm & 4n) === 0n)))));
          return [fl2, nc2, i];
        }
      } else {
        return xavA64GcCloPre(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)), flbl, (al_truthy(gotN) ? xavI2(ins) : nc), (al_truthy(w0) ? w0 : al_bool((!((wm & 1n) === 0n)))), (al_truthy(w2) ? w2 : al_bool((!((wm & 4n) === 0n)))));
      }
    }
  }
}

/** Match `ncaps` straight-line `(bl "rt_rem_slot")` capture-init blocks for closure `flbl` starting at `p`, recording `cidx -> (flbl . k)`. */
// local
/** @param {readonly unknown[]} imap @param {bigint} n @param {bigint} p @param {bigint} k @param {bigint} ncaps @param {string} flbl @param {bigint} coff @param {ReadonlyMap<unknown, unknown>} im @returns {[boolean, ReadonlyMap<unknown, unknown>, bigint]} */
function xavA64GcCloMatchSlots(imap, n, p, k, ncaps, flbl, coff, im) {
  if ((k >= ncaps)) {
    return [true, im, p];
  } else if ((p >= n)) {
    return [null, im, p];
  } else {
    const want = al_wrap((36n + al_wrap((8n * k))));
    const i0 = al_at(imap, p);
    const p1 = ((al_eq(head(i0), sym("ldur-x")) &&
      al_equal(xavI1(i0), 0n) &&
      al_equal(xavI2(i0), 29n) &&
      al_equal(xavI3(i0), coff)) ? al_wrap((p + 1n)) : (((al_wrap((p + 1n)) < n) &&
      al_eq(head(i0), sym("sub-i")) &&
      al_truthy(member(xavI1(i0), [0n, 17n])) &&
      al_equal(xavI2(i0), 29n) &&
      al_equal(xavI3(i0), al_wrap((0n - coff))) &&
      al_equal(al_at(imap, al_wrap((p + 1n))), [sym("ldr-x"), 0n, xavI1(i0), 0n])) ? al_wrap((p + 2n)) : ((k === 0n) ? p : -1n)));
    const p2 = (((p1 < 0n) || (p1 >= n)) ? -1n : (al_equal(al_at(imap, p1), [sym("add-i"), 0n, 0n, want]) ? al_wrap((p1 + 1n)) : (((al_wrap((p1 + 1n)) < n) &&
      al_equal(al_at(imap, p1), [sym("movz"), 17n, want, 0n]) &&
      al_equal(al_at(imap, al_wrap((p1 + 1n))), [sym("add-r"), 0n, 0n, 17n])) ? al_wrap((p1 + 2n)) : -1n)));
    const p3 = (((p2 < 0n) || (p2 >= n)) ? -1n : (al_truthy((() => {
      const ins2 = al_at(imap, p2);
      return (
        al_truthy(member(head(ins2), [sym("ldur-x"), sym("ldr-x"), sym("mov-rr"), sym("movz"), sym("movn")]))
          ? al_equal(xavI1(ins2), 1n)
          : null
      );
    })()) ? al_wrap((p2 + 1n)) : (((al_wrap((p2 + 1n)) < n) &&
      al_eq(head(al_at(imap, p2)), sym("sub-i")) &&
      al_truthy(member(xavI1(al_at(imap, p2)), [1n, 17n])) &&
      al_equal(xavI2(al_at(imap, p2)), 29n) &&
      al_equal(al_at(imap, al_wrap((p2 + 1n))), [sym("ldr-x"), 1n, xavI1(al_at(imap, p2)), 0n])) ? al_wrap((p2 + 2n)) : -1n)));
    if (((p3 >= 0n) && (p3 < n) && al_equal(al_at(imap, p3), [sym("bl"), "rt_rem_slot"]))) {
      return xavA64GcCloMatchSlots(imap, n, al_wrap((p3 + 1n)), al_wrap((k + 1n)), ncaps, flbl, coff, mapPut(im, p3, cons(flbl, k)));
    } else {
      return [null, im, p];
    }
  }
}

/** Match spill of fresh closure `x0` to `[x29 + coff]` right after `(bl "rt_alloc_clo")` at `i` and its `ncaps` init slots. */
// local
/** @param {readonly unknown[]} imap @param {bigint} n @param {bigint} i @param {string} flbl @param {bigint} ncaps @param {ReadonlyMap<unknown, unknown>} im @returns {[boolean, ReadonlyMap<unknown, unknown>, bigint]} */
function xavA64GcCloMatchAfter(imap, n, i, flbl, ncaps, im) {
  const p = al_wrap((i + 1n));
  if ((p >= n)) {
    return [null, im, p];
  } else if (al_truthy((() => {
    const ins = al_at(imap, p);
    return (
      (al_eq(head(ins), sym("stur-x")) || al_eq(head(ins), sym("str-x")))
        ? (
          al_equal(xavI1(ins), 0n)
            ? (
              al_equal(xavI2(ins), 29n)
                ? (al_truthy(fixnump(xavI3(ins))) ? al_bool((xavI3(ins) < 0n)) : null)
                : null
            )
            : null
        )
        : null
    );
  })())) {
    return xavA64GcCloMatchSlots(imap, n, al_wrap((p + 1n)), 0n, ncaps, flbl, xavI3(al_at(imap, p)), im);
  } else if (((al_wrap((p + 1n)) < n) &&
    al_eq(head(al_at(imap, p)), sym("sub-i")) &&
    al_equal(xavI1(al_at(imap, p)), 17n) &&
    al_equal(xavI2(al_at(imap, p)), 29n) &&
    al_truthy(fixnump(xavI3(al_at(imap, p)))) &&
    (xavI3(al_at(imap, p)) > 0n) &&
    al_equal(al_at(imap, al_wrap((p + 1n))), [sym("str-x"), 0n, 17n, 0n]))) {
    return xavA64GcCloMatchSlots(imap, n, al_wrap((p + 2n)), 0n, ncaps, flbl, al_wrap((0n - xavI3(al_at(imap, p)))), im);
  } else {
    return [null, im, p];
  }
}

/** True when non-init `(bl "rt_rem_slot")` at `i` writes to a non-tag-4 slot (preceded within 4 straight-line insts by `add-i 0 _ off` with `(off & 7) != 4`). */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} rem @returns {boolean} */
function xavA64GcRemNoncloP(imap, i, rem) {
  if (((i < 0n) || (rem <= 0n))) {
    return null;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        case sym("bl"):
        case sym("blr"):
        case sym("br"):
        case sym("ret"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return null;
    } else if ((al_eq(op, sym("add-i")) && al_equal(xavI1(ins), 0n) && al_truthy(fixnump(xavI3(ins))))) {
      return al_bool((!((xavI3(ins) & 7n) === 4n)));
    } else if ((!((xavA64GprWriteMask(ins) & 1n) === 0n))) {
      return null;
    } else {
      return xavA64GcRemNoncloP(imap, al_wrap((i - 1n)), al_wrap((rem - 1n)));
    }
  }
}

/** Scan `imap[i..n)` of one MIR function for closure allocations, verified `rt_rem_slot` inits, and any potential closure mutation. */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {XaiStrSet} known @param {XaiStrIntMap} l2b @param {boolean} okMut @param {XaiStrIntMap} cands @param {XaiStrSet} bad @param {ReadonlyMap<unknown, unknown>} im @param {ReadonlyMap<unknown, unknown>} aok @param {readonly unknown[]} cl @returns {[boolean, XaiStrIntMap, XaiStrSet, ReadonlyMap<unknown, unknown>, readonly unknown[]]} */
function xavA64GcCloScanInsts(imap, i, n, known, l2b, okMut, cands, bad, im, aok, cl) {
  if (((!al_truthy(okMut)) || (i >= n))) {
    return [okMut, cands, bad, im, cl];
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((al_eq(op, sym("bl")) && al_equal(xavI1(ins), "rt_alloc_clo"))) {
      const [flbl, nc, lidx] = xavA64GcCloPre(imap, al_wrap((i - 1n)), 5n, null, 0n, null, null);
      if ((stringp(flbl) && known.has(flbl) && (nc > 0n) && (lidx >= 0n))) {
        const [mok, im1, pnext] = xavA64GcCloMatchAfter(imap, n, i, flbl, nc, im);
        const prev = al_map_get_or(cands, flbl, -1n);
        const good = (al_truthy(mok) ? (al_bool((prev < 0n)) || al_bool((prev === nc))) : null);
        return xavA64GcCloScanInsts(imap, (al_truthy(good) ? pnext : al_wrap((i + 1n))), n, known, l2b, okMut, (al_truthy(good) ? mapPut(cands, flbl, nc) : cands), (al_truthy(good) ? bad : mapPut(bad, flbl, true)), (al_truthy(good) ? im1 : im), (al_truthy(good) ? mapPut(aok, lidx, true) : aok), (al_truthy(good) ? cons(flbl, cl) : cl));
      } else {
        return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, okMut, cands, (stringp(flbl) ? mapPut(bad, flbl, true) : bad), im, aok, cl);
      }
    } else if ((al_eq(op, sym("bl")) && al_equal(xavI1(ins), "rt_rem_slot") && (!im.has(i)))) {
      return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, xavA64GcRemNoncloP(imap, al_wrap((i - 1n)), 4n), cands, bad, im, aok, cl);
    } else if ((al_eq(op, sym("bl")) || al_eq(op, sym("b")))) {
      const tgt = xavI1(ins);
      return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, okMut, cands, (
        (stringp(tgt) && known.has(tgt) && (al_eq(op, sym("bl")) || (!l2b.has(xavLblKey(tgt)))))
          ? mapPut(bad, tgt, true)
          : bad
      ), im, aok, cl);
    } else if (al_truthy((() => {
      switch (op) {
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      const tgt = ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) ? xavI3(ins) : xavI2(ins));
      return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, okMut, cands, ((stringp(tgt) && known.has(tgt) && (!l2b.has(xavLblKey(tgt)))) ? mapPut(bad, tgt, true) : bad), im, aok, cl);
    } else if ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add")))) {
      const lbl = xavI2(ins);
      const bad1 = (al_truthy(xavScloLblP(lbl)) ? xavA64GcPutStrs(xavScloCodeLbls(lbl), bad) : bad);
      const bad2 = (
        (stringp(lbl) &&
          known.has(lbl) &&
          (!aok.has(i)) &&
          (!(al_eq(op, sym("adr-lbl")) &&
            al_equal(xavI1(ins), 0n) &&
            al_truthy(xavA64GcCloAdrAheadP(imap, al_wrap((i + 1n)), n, 5n)))))
          ? mapPut(bad1, lbl, true)
          : bad1
      );
      return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, okMut, cands, bad2, im, aok, cl);
    } else {
      const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
      const stBad = (
        al_truthy(isSt)
          ? (
            al_truthy(member(op, [sym("stur-x"), sym("str-x"), sym("stp-off")]))
              ? (
                al_bool((!(base === 28n))) &&
                (
                  al_bool((!(base === 29n))) &&
                  (
                    al_bool((!(base === 31n))) &&
                    (
                      al_bool((lo >= 36n)) &&
                      (
                        al_bool(((lo & 7n) === 4n)) ||
                        (al_bool((al_wrap((hi - lo)) > 8n)) && al_bool(((al_wrap((lo + 8n)) & 7n) === 4n)))
                      )
                    )
                  )
                )
              )
              : null
          )
          : null
      );
      return xavA64GcCloScanInsts(imap, al_wrap((i + 1n)), n, known, l2b, (al_truthy(okMut) ? al_bool((!al_truthy(stBad))) : null), cands, bad, im, aok, cl);
    }
  }
}

/** True when `(bl "rt_alloc_clo")` follows `(adr-lbl 0 L)` within `rem` straight-line instructions without overwriting `x0`. */
// local
/** @param {readonly unknown[]} imap @param {bigint} i @param {bigint} n @param {bigint} rem @returns {boolean} */
function xavA64GcCloAdrAheadP(imap, i, n, rem) {
  if (((i >= n) || (rem <= 0n))) {
    return null;
  } else {
    const ins = al_at(imap, i);
    const op = head(ins);
    if ((al_eq(op, sym("bl")) && al_equal(xavI1(ins), "rt_alloc_clo"))) {
      return true;
    } else if (al_truthy((() => {
      switch (op) {
        case sym("lbl"):
        case sym("b"):
        case sym("bcond"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        case sym("bl"):
        case sym("blr"):
        case sym("br"):
        case sym("ret"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return null;
    } else if ((!((xavA64GprWriteMask(ins) & 1n) === 0n))) {
      return null;
    } else {
      return xavA64GcCloAdrAheadP(imap, al_wrap((i + 1n)), n, al_wrap((rem - 1n)));
    }
  }
}

/** Scan all MIR functions for eligible immutable closures, returning `(values cf0 init-all clo-by)`. */
// local
/** @param {readonly unknown[]} fents @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} known @param {boolean} okMut @param {XaiStrIntMap} cands @param {XaiStrSet} bad @param {ReadonlyMap<unknown, unknown>} initAll @param {ReadonlyMap<unknown, unknown>} cloBy @returns {[boolean, XaiStrIntMap, XaiStrSet, ReadonlyMap<unknown, unknown>, ReadonlyMap<unknown, unknown>]} */
function xavA64GcCloScanAll(fents, cfgm, known, okMut, cands, bad, initAll, cloBy) {
  if (((!al_truthy(okMut)) || (fents === null))) {
    return [okMut, cands, bad, initAll, cloBy];
  } else {
    const fe = head(fents);
    const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
    if (al_equal(fnm, "")) {
      return xavA64GcCloScanAll(tail(fents), cfgm, known, okMut, cands, bad, initAll, cloBy);
    } else {
      const c = al_map_get_or(cfgm, fnm, null);
      const imap = (pairp(c) ? nth(0n, c) : vec(...(nth(4n, fe))));
      const l2b = (
        pairp(c)
          ? nth(3n, c)
          : nth(1n, xavA64IndexLoop(nth(4n, fe), 0n, 0n, 0n, null, null, new Map(), new Map()))
      );
      const [om1, c1, b1, im1, cl1] = xavA64GcCloScanInsts(imap, 0n, al_len(imap), known, l2b, okMut, cands, bad, new Map(), new Map(), null);
      return xavA64GcCloScanAll(tail(fents), cfgm, known, om1, c1, b1, ((al_len(im1) > 0n) ? mapPut(initAll, fnm, im1) : initAll), (pairp(cl1) ? mapPut(cloBy, fnm, cl1) : cloBy));
    }
  }
}

/** Build `(values cf0 init-all clo-by)` over `mir-fns` (fail-closed empty maps if any potential closure mutation exists). */
// local
/** @param {readonly unknown[]} mirFns @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} known @returns {[XaiStrIntMap, ReadonlyMap<unknown, unknown>, ReadonlyMap<unknown, unknown>]} */
function xavA64GcCloScanMod(mirFns, lmod, cfgm, known) {
  const [aexp, awp] = xavA64GcAirEntrySets(mirFns, lmod, new Map(), new Map());
  const [okMut, cands, bad, initAll, cloBy] = xavA64GcCloScanAll(mirFns, cfgm, known, true, new Map(), new Map(), new Map(), new Map());
  if (((!al_truthy(okMut)) || (al_len(cands) === 0n))) {
    return [new Map(), new Map(), new Map()];
  } else {
    const cf0 = al_map_fold(((m, k, nc) => {
      if ((bad.has(k) ||
        al_truthy(xavEnvExtEntryP(k)) ||
        al_equal(k, "main") ||
        al_equal(k, "xfn_main") ||
        al_equal(k, "_start") ||
        aexp.has(k) ||
        awp.has(k))) {
        return m;
      } else {
        return mapPut(m, k, al_wrap((xavBit(nc) - 1n)));
      }
    }), new Map(), cands);
    return [cf0, initAll, cloBy];
  }
}

/** One MIR-GFP pass over `fents`, narrowing `ap` (formal params), `rp` (return bits), and `cf` (closure capture slots). */
// local
/** @param {readonly unknown[]} fents @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} edges @param {XaiStrSet} known @param {XaiStrSet} noret @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} lf @param {ReadonlyMap<unknown, unknown>} initAll @param {ReadonlyMap<unknown, unknown>} cloBy @param {ReadonlyMap<unknown, unknown>} ap @param {XaiStrIntMap} rp @param {XaiStrIntMap} cf @param {ReadonlyMap<unknown, unknown>} nap @param {XaiStrIntMap} nrp @param {XaiStrIntMap} ncf @param {XaiStrSet} seen @param {XaiStrIntMap} cseen @returns {[ReadonlyMap<unknown, unknown>, XaiStrIntMap, XaiStrIntMap, XaiStrSet, XaiStrIntMap]} */
function xavA64GcMirGfpPass(fents, cfgm, edges, known, noret, sn, ln, lf, initAll, cloBy, ap, rp, cf, nap, nrp, ncf, seen, cseen) {
  if ((fents === null)) {
    return [nap, nrp, ncf, seen, cseen];
  } else {
    const fe = head(fents);
    const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
    const oldRp = al_map_get_or(rp, fnm, 0n);
    const tgts = al_map_get_or(edges, fnm, null);
    const clTgts = al_map_get_or(cloBy, fnm, null);
    const need = (
      (oldRp > 0n)
        ? true
        : (
          ap.has(fnm)
            ? true
            : (cf.has(fnm) ? true : al_or(xavA64GcCallsApP(tgts, ap), () => xavA64GcAnyInImP(clTgts, cf)))
        )
    );
    if ((al_equal(fnm, "") || (!al_truthy(need)))) {
      return xavA64GcMirGfpPass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, initAll, cloBy, ap, rp, cf, nap, nrp, ncf, seen, cseen);
    } else {
      const [ok, rm, eg, ee, cs, co] = xavA64GcMirScanFn(fe, al_map_get_or(cfgm, fnm, null), known, noret, sn, ln, lf, rp, ap, cf, al_map_get_or(initAll, fnm, new Map()));
      if ((!al_truthy(ok))) {
        return xavA64GcMirGfpPass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, initAll, cloBy, ap, rp, cf, xavA64GcDropApTgts(tgts, (nap.has(fnm) ? mapDel(nap, fnm) : nap)), nrp, xavA64GcDropCf(clTgts, (ncf.has(fnm) ? mapDel(ncf, fnm) : ncf)), seen, cseen);
      } else {
        const nm = (oldRp & rm);
        const nrp1 = ((nm > 0n) ? mapPut(nrp, fnm, nm) : nrp);
        const nap0 = (
          nap.has(fnm)
            ? (() => {
              const cur = (nap.get(fnm) ?? null);
              const ng = (head(cur) & eg);
              const ne = (tail(cur) & ee);
              if (((ng === 0n) && (ne === 0n))) {
                return mapDel(nap, fnm);
              } else {
                return mapPut(nap, fnm, cons(ng, ne));
              }
            })()
            : nap
        );
        const [nap1, seen1] = xavA64GcApplyCs(cs, nap0, seen);
        const [ncf1, cseen1] = xavA64GcApplyCo(co, ncf, cseen);
        return xavA64GcMirGfpPass(tail(fents), cfgm, edges, known, noret, sn, ln, lf, initAll, cloBy, ap, rp, cf, nap1, nrp1, ncf1, seen1, cseen1);
      }
    }
  }
}

/** True when two `(gpr . ex)` `ap` maps are identical (zero `map-keys` sort). */
// local
/** @param {ReadonlyMap<unknown, unknown>} a @param {ReadonlyMap<unknown, unknown>} b @returns {boolean} */
function xavA64GcApEqP(a, b) {
  return (
    (al_len(a) === al_len(b))
      ? al_map_fold(((ok, k, va) => {
        return (
          al_truthy(ok)
            ? (
              b.has(k)
                ? (() => {
                  const vb = (b.get(k) ?? null);
                  return (al_bool((head(va) === head(vb))) && al_bool((tail(va) === tail(vb))));
                })()
                : null
            )
            : null
        );
      }), true, a)
      : null
  );
}

/** True when two `xai-str-int-map` return-mask maps are identical (zero `map-keys` sort). */
// local
/** @param {XaiStrIntMap} a @param {XaiStrIntMap} b @returns {boolean} */
function xavA64GcRpEqP(a, b) {
  return (
    (al_len(a) === al_len(b))
      ? al_map_fold(((ok, k, va) => {
        return (al_truthy(ok) ? (al_bool(b.has(k)) && al_bool((va === (b.get(k) ?? null)))) : null);
      }), true, a)
      : null
  );
}

/** Push `k` onto worklist `wl` when not already queued in `inq`. */
// local
/** @param {string} k @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[readonly unknown[], XaiStrSet]} */
function xavA64GcWlPush1(k, wl, inq) {
  if ((al_equal(k, "") || inq.has(k))) {
    return [wl, inq];
  } else {
    return [cons(k, wl), mapPut(inq, k, true)];
  }
}

/** Push every name in `xs` onto worklist `wl` when not already queued in `inq`. */
// local
/** @param {readonly unknown[]} xs @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[readonly unknown[], XaiStrSet]} */
function xavA64GcWlPush(xs, wl, inq) {
  if ((xs === null)) {
    return [wl, inq];
  } else {
    const [w1, q1] = xavA64GcWlPush1(head(xs), wl, inq);
    return xavA64GcWlPush(tail(xs), w1, q1);
  }
}

/** Narrow `ap` by call-site list `cs`, enqueuing every callee whose `(gpr . ex)` mask shrank. */
// local
/** @param {readonly unknown[]} cs @param {ReadonlyMap<unknown, unknown>} ap @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[ReadonlyMap<unknown, unknown>, readonly unknown[], XaiStrSet]} */
function xavA64GcApplyCsWl(cs, ap, wl, inq) {
  if ((cs === null)) {
    return [ap, wl, inq];
  } else {
    const e = head(cs);
    const tgt = head(e);
    const cg = head(tail(e));
    const ce = tail(tail(e));
    if ((!ap.has(tgt))) {
      return xavA64GcApplyCsWl(tail(cs), ap, wl, inq);
    } else {
      const cur = (ap.get(tgt) ?? null);
      const ng = (head(cur) & cg);
      const ne = (tail(cur) & ce);
      if (((ng === head(cur)) && (ne === tail(cur)))) {
        return xavA64GcApplyCsWl(tail(cs), ap, wl, inq);
      } else {
        const ap1 = (((ng === 0n) && (ne === 0n)) ? mapDel(ap, tgt) : mapPut(ap, tgt, cons(ng, ne)));
        const [w1, q1] = xavA64GcWlPush1(tgt, wl, inq);
        return xavA64GcApplyCsWl(tail(cs), ap1, w1, q1);
      }
    }
  }
}

/** Narrow `cf` by closure-init `(L . (k . pfix-p))` list `co`, enqueuing every closure whose capture mask shrank. */
// local
/** @param {readonly unknown[]} co @param {XaiStrIntMap} cf @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[XaiStrIntMap, readonly unknown[], XaiStrSet]} */
function xavA64GcApplyCoWl(co, cf, wl, inq) {
  if ((co === null)) {
    return [cf, wl, inq];
  } else {
    const e = head(co);
    const tgt = head(e);
    const k = head(tail(e));
    const pf = tail(tail(e));
    if ((al_truthy(pf) || (!cf.has(tgt)))) {
      return xavA64GcApplyCoWl(tail(co), cf, wl, inq);
    } else {
      const cur = (cf.get(tgt) ?? null);
      const nv = (cur & (xavBit(k) ^ -1n));
      if ((nv === cur)) {
        return xavA64GcApplyCoWl(tail(co), cf, wl, inq);
      } else {
        const cf1 = ((nv === 0n) ? mapDel(cf, tgt) : mapPut(cf, tgt, nv));
        const [w1, q1] = xavA64GcWlPush1(tgt, wl, inq);
        return xavA64GcApplyCoWl(tail(co), cf1, w1, q1);
      }
    }
  }
}

/** Fail-closed drop of `tgts` from `ap`, enqueuing every target that was actually removed. */
// local
/** @param {readonly unknown[]} tgts @param {ReadonlyMap<unknown, unknown>} ap @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[ReadonlyMap<unknown, unknown>, readonly unknown[], XaiStrSet]} */
function xavA64GcDropApWl(tgts, ap, wl, inq) {
  if ((tgts === null)) {
    return [ap, wl, inq];
  } else {
    const t1 = head(tgts);
    if ((!ap.has(t1))) {
      return xavA64GcDropApWl(tail(tgts), ap, wl, inq);
    } else {
      const [w1, q1] = xavA64GcWlPush1(t1, wl, inq);
      return xavA64GcDropApWl(tail(tgts), mapDel(ap, t1), w1, q1);
    }
  }
}

/** Fail-closed drop of `tgts` from `cf`, enqueuing every closure that was actually removed. */
// local
/** @param {readonly unknown[]} tgts @param {XaiStrIntMap} cf @param {readonly unknown[]} wl @param {XaiStrSet} inq @returns {[XaiStrIntMap, readonly unknown[], XaiStrSet]} */
function xavA64GcDropCfWl(tgts, cf, wl, inq) {
  if ((tgts === null)) {
    return [cf, wl, inq];
  } else {
    const t1 = head(tgts);
    if ((!cf.has(t1))) {
      return xavA64GcDropCfWl(tail(tgts), cf, wl, inq);
    } else {
      const [w1, q1] = xavA64GcWlPush1(t1, wl, inq);
      return xavA64GcDropCfWl(tail(tgts), mapDel(cf, t1), w1, q1);
    }
  }
}

/** Seed worklist `(wl . inq)` with functions affected by round-0 shrinkage in `(ap, rp, cf)` via `rev` caller edges. */
// local
/** @param {ReadonlyMap<unknown, unknown>} ap @param {ReadonlyMap<unknown, unknown>} nap @param {XaiStrIntMap} rp @param {XaiStrIntMap} nrp @param {XaiStrIntMap} cf @param {XaiStrIntMap} ncf @param {ReadonlyMap<unknown, unknown>} rev @returns {[readonly unknown[], XaiStrSet]} */
function xavA64GcDiffWl(ap, nap, rp, nrp, cf, ncf, rev) {
  const p1 = al_map_fold(((st, k, va) => {
    const vb = al_map_get_or(nap, k, null);
    if ((pairp(vb) && (head(va) === head(vb)) && (tail(va) === tail(vb)))) {
      return st;
    } else if (tail(st).has(k)) {
      return st;
    } else {
      return cons(cons(k, head(st)), mapPut(tail(st), k, true));
    }
  }), cons(null, new Map()), ap);
  const p2 = al_map_fold(((st, k, va) => {
    if ((ncf.has(k) && (va === (ncf.get(k) ?? null)))) {
      return st;
    } else if (tail(st).has(k)) {
      return st;
    } else {
      return cons(cons(k, head(st)), mapPut(tail(st), k, true));
    }
  }), p1, cf);
  const p3 = al_map_fold(((st, k, va) => {
    if ((nrp.has(k) && (va === (nrp.get(k) ?? null)))) {
      return st;
    } else {
      return xavListFold(((s, c) => {
        if (tail(s).has(c)) {
          return s;
        } else {
          return cons(cons(c, head(s)), mapPut(tail(s), c, true));
        }
      }), st, al_map_get_or(rev, k, null));
    }
  }), p2, rp);
  return [head(p3), tail(p3)];
}

/** Worklist-driven MIR-verified GFP loop over `(ap, rp, cf)` using reverse call edges `rev` and incremental `lf` updates. */
// local
/** @param {readonly unknown[]} wl @param {XaiStrSet} inq @param {ReadonlyMap<unknown, unknown>} fmap @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} edges @param {ReadonlyMap<unknown, unknown>} rev @param {XaiStrSet} known @param {XaiStrSet} noret @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} fvx @param {XaiStrIntMap} lf @param {ReadonlyMap<unknown, unknown>} initAll @param {ReadonlyMap<unknown, unknown>} cloBy @param {ReadonlyMap<unknown, unknown>} ap @param {XaiStrIntMap} rp @param {XaiStrIntMap} cf @param {bigint} rem @returns {[ReadonlyMap<unknown, unknown>, XaiStrIntMap, XaiStrIntMap]} */
function xavA64GcMirGfpWl(wl, inq, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf, initAll, cloBy, ap, rp, cf, rem) {
  if (((wl === null) || ((al_len(ap) === 0n) && (al_len(rp) === 0n) && (al_len(cf) === 0n)))) {
    return [ap, rp, cf];
  } else if ((rem <= 0n)) {
    return [new Map(), new Map(), new Map()];
  } else {
    const fnm = head(wl);
    const wl0 = tail(wl);
    const inq0 = mapDel(inq, fnm);
    const fe = al_map_get_or(fmap, fnm, null);
    const oldRp = al_map_get_or(rp, fnm, 0n);
    const tgts = al_map_get_or(edges, fnm, null);
    const clTgts = al_map_get_or(cloBy, fnm, null);
    const need = (
      pairp(fe)
        ? (
          (oldRp > 0n)
            ? true
            : (
              ap.has(fnm)
                ? true
                : (cf.has(fnm) ? true : al_or(xavA64GcCallsApP(tgts, ap), () => xavA64GcAnyInImP(clTgts, cf)))
            )
        )
        : null
    );
    if ((!al_truthy(need))) {
      return xavA64GcMirGfpWl(wl0, inq0, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf, initAll, cloBy, ap, rp, cf, rem);
    } else {
      const [ok, rm, eg, ee, cs, co] = xavA64GcMirScanFn(fe, al_map_get_or(cfgm, fnm, null), known, noret, sn, ln, lf, rp, ap, cf, al_map_get_or(initAll, fnm, new Map()));
      if ((!al_truthy(ok))) {
        const rp1 = ((oldRp > 0n) ? mapDel(rp, fnm) : rp);
        const lf1 = (
          (oldRp > 0n)
            ? (() => {
              const fv = al_map_get_or(fvx, fnm, 0n);
              if ((fv === 0n)) {
                return mapDel(lf, fnm);
              } else {
                return mapPut(lf, fnm, fv);
              }
            })()
            : lf
        );
        const [ap1, w1, q1] = xavA64GcDropApWl(cons(fnm, tgts), ap, wl0, inq0);
        const [cf1, w2, q2] = xavA64GcDropCfWl(cons(fnm, clTgts), cf, w1, q1);
        const [w3, q3] = ((oldRp > 0n) ? xavA64GcWlPush(al_map_get_or(rev, fnm, null), w2, q2) : [w2, q2]);
        return xavA64GcMirGfpWl(w3, q3, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, initAll, cloBy, ap1, rp1, cf1, al_wrap((rem - 1n)));
      } else {
        const nm = (oldRp & rm);
        const rpChg = al_bool((!(nm === oldRp)));
        const rp1 = ((!al_truthy(rpChg)) ? rp : ((nm > 0n) ? mapPut(rp, fnm, nm) : mapDel(rp, fnm)));
        const lf1 = (
          (!al_truthy(rpChg))
            ? lf
            : (() => {
              const nlv = (al_map_get_or(fvx, fnm, 0n) | (nm & 521983n));
              if ((nlv === 0n)) {
                return mapDel(lf, fnm);
              } else {
                return mapPut(lf, fnm, nlv);
              }
            })()
        );
        const apE = al_map_get_or(ap, fnm, null);
        const apChg = (
          pairp(apE) &&
          (al_bool((!((head(apE) & eg) === head(apE)))) || al_bool((!((tail(apE) & ee) === tail(apE)))))
        );
        const ap0 = (
          (!al_truthy(apChg))
            ? ap
            : (() => {
              const ng = (head(apE) & eg);
              const ne = (tail(apE) & ee);
              if (((ng === 0n) && (ne === 0n))) {
                return mapDel(ap, fnm);
              } else {
                return mapPut(ap, fnm, cons(ng, ne));
              }
            })()
        );
        const [w1, q1] = (al_truthy(rpChg) ? xavA64GcWlPush(al_map_get_or(rev, fnm, null), wl0, inq0) : [wl0, inq0]);
        const [w2, q2] = (al_truthy(apChg) ? xavA64GcWlPush1(fnm, w1, q1) : [w1, q1]);
        const [ap1, w3, q3] = xavA64GcApplyCsWl(cs, ap0, w2, q2);
        const [cf1, w4, q4] = xavA64GcApplyCoWl(co, cf, w3, q3);
        return xavA64GcMirGfpWl(w4, q4, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, initAll, cloBy, ap1, rp1, cf1, al_wrap((rem - 1n)));
      }
    }
  }
}

/** Run round 0 over `mir-fns` (pruning `seen`/`dead0`/`cseen`), then iterate the worklist GFP over `(ap, rp, cf)`. */
// local
/** @param {readonly unknown[]} mirFns @param {ReadonlyMap<unknown, unknown>} cfgm @param {ReadonlyMap<unknown, unknown>} edges @param {ReadonlyMap<unknown, unknown>} rev @param {XaiStrSet} known @param {XaiStrSet} noret @param {XaiStrSet} sn @param {XaiStrSet} ln @param {XaiStrIntMap} fvx @param {XaiStrSet} dead0 @param {ReadonlyMap<unknown, unknown>} initAll @param {ReadonlyMap<unknown, unknown>} cloBy @param {ReadonlyMap<unknown, unknown>} ap @param {XaiStrIntMap} rp @param {XaiStrIntMap} cf @param {bigint} rem @returns {[ReadonlyMap<unknown, unknown>, XaiStrIntMap, XaiStrIntMap]} */
function xavA64GcMirGfpLoop(mirFns, cfgm, edges, rev, known, noret, sn, ln, fvx, dead0, initAll, cloBy, ap, rp, cf, rem) {
  if (((al_len(ap) === 0n) && (al_len(rp) === 0n) && (al_len(cf) === 0n))) {
    return [ap, rp, cf];
  } else if ((rem <= 0n)) {
    return [new Map(), new Map(), new Map()];
  } else {
    const lf0 = xavA64GcCombineLf(rp, fvx);
    const [nap0, nrp0, ncf0, seen, cseen] = xavA64GcMirGfpPass(mirFns, cfgm, edges, known, noret, sn, ln, lf0, initAll, cloBy, ap, rp, cf, ap, new Map(), cf, new Map(), new Map());
    const nap = al_map_fold(((m, k, v) => {
      if ((seen.has(k) || dead0.has(k))) {
        return mapPut(m, k, v);
      } else {
        return m;
      }
    }), new Map(), nap0);
    const nrp = al_map_fold(((m, k, v) => {
      if (dead0.has(k)) {
        return m;
      } else {
        return mapPut(m, k, v);
      }
    }), new Map(), nrp0);
    const ncf = al_map_fold(((m, k, v) => {
      const nv = (v & al_map_get_or(cseen, k, 0n));
      if ((nv === 0n)) {
        return m;
      } else {
        return mapPut(m, k, nv);
      }
    }), new Map(), ncf0);
    const same = (
      al_truthy(xavA64GcApEqP(ap, nap))
        ? (al_truthy(xavA64GcRpEqP(rp, nrp)) ? xavA64GcRpEqP(cf, ncf) : null)
        : null
    );
    if (al_truthy(same)) {
      return [nap, nrp, ncf];
    } else {
      const fmap = xavListFold(((m, fe) => {
        if ((pairp(fe) && stringp(nth(0n, fe)))) {
          return mapPut(m, nth(0n, fe), fe);
        } else {
          return m;
        }
      }), new Map(), mirFns);
      const lf1 = xavA64GcCombineLf(nrp, fvx);
      const [wl, inq] = xavA64GcDiffWl(ap, nap, rp, nrp, cf, ncf, rev);
      return xavA64GcMirGfpWl(wl, inq, fmap, cfgm, edges, rev, known, noret, sn, ln, fvx, lf1, initAll, cloBy, nap, nrp, ncf, al_wrap((rem * al_wrap((al_len(fmap) + 1n)))));
    }
  }
}

/** Build reverse call graph `callee -> list of callers` from `edges` (`caller -> list of callees`) via `map-fold`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} edges @returns {ReadonlyMap<unknown, unknown>} */
function xavA64GcRevEdges(edges) {
  return al_map_fold(((acc, c, ts) => {
    return xavListFold(((m, t1) => {
      return mapPut(m, t1, cons(c, al_map_get_or(m, t1, null)));
    }), acc, ts);
  }), new Map(), edges);
}

/**
 * Seed initial optimistic `ap` map (`fn -> (gpr . ex)`) for direct-call-only functions: `dead0` gets only declared AIR
 * `(fix)` params; called non-root functions feeding `(fix)`-param callees also get full optimistic `(255 . 52-bit)`
 * masks narrowed purely by caller MIR call sites and entry back-edges.
 */
// local
/** @param {readonly unknown[]} fents @param {XaiStrSet} roots @param {XaiStrSet} dead0 @param {ReadonlyMap<unknown, unknown>} rev @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xavA64GcSeedAp(fents, lmod, roots, dead0, rev, acc) {
  const a0 = xavListFold(((m, fe) => {
    const fnm = ((pairp(fe) && stringp(nth(0n, fe))) ? nth(0n, fe) : "");
    if ((al_equal(fnm, "") || roots.has(fnm))) {
      return m;
    } else {
      const [gm, em] = xavA64GcEntryPfix(fe, lmod);
      if (((gm > 0n) || (em > 0n))) {
        return mapPut(m, fnm, cons(gm, em));
      } else {
        return m;
      }
    }
  }), acc, fents);
  const need = xavA64GcDcoBfs(al_map_fold(((ks, k, _v) => {
    return cons(k, ks);
  }), null, a0), rev, new Map());
  return al_map_fold(((m, k, _v) => {
    if ((roots.has(k) || dead0.has(k))) {
      return m;
    } else {
      return mapPut(m, k, cons(255n, 4503599627370495n));
    }
  }), a0, need);
}

/**
 * Compute MIR-verified inter-procedural `(values apfix rpfix clofix)` over `mir-fns`: formal `(fix)` parameters are
 * proven at every caller's MIR call site (and entry back-edges), fixnum return bits are proven at every `ret` and
 * tail-call of the callee's own MIR, and closure capture slots are proven at every `rt_alloc_clo` init site.
 */
/** @param {readonly unknown[]} mirFns @param {ReadonlyMap<unknown, unknown>} cfgm @param {XaiStrSet} sn @returns {[ReadonlyMap<unknown, unknown>, XaiStrIntMap, XaiStrIntMap]} */
function xavA64GcMirFixMod(mirFns, lmod, cfgm, sn) {
  if (((mirFns === null) || (!pairp(lmod)))) {
    return [new Map(), new Map(), new Map()];
  } else {
    const known = xavA64GcKnownSet(mirFns, new Map());
    const noret = xavA64GcNoretSet(mirFns, cfgm, new Map(), 4n);
    const ln = xavA64GcLocalNogc(mirFns, cfgm, sn);
    const fvx0 = xavA64GcAddFixvecs(mirFns, lmod, new Map());
    const fvx = al_map_fold(((m, k, _v) => {
      return mapPut(m, k, (al_map_get_or(m, k, 0n) | 2048n));
    }), fvx0, noret);
    const rp0 = xavA64GcSeedFixret(mirFns, lmod);
    const [roots, edges, dead0] = xavA64GcDcoRoots(mirFns, lmod, cfgm, known);
    const [cf0, initAll, cloBy] = xavA64GcCloScanMod(mirFns, lmod, cfgm, known);
    const rev = xavA64GcRevEdges(edges);
    const ap0 = xavA64GcSeedAp(mirFns, lmod, roots, dead0, rev, new Map());
    const budget = al_wrap((al_wrap((al_len(ap0) * 16n)) + al_wrap((al_wrap((al_len(rp0) * 8n)) + al_wrap((al_wrap((al_len(cf0) * 16n)) + 8n))))));
    const [ap1, rp1, cf1] = xavA64GcMirGfpLoop(mirFns, cfgm, edges, rev, known, noret, sn, ln, fvx, dead0, initAll, cloBy, ap0, rp0, cf0, budget);
    const rp2 = al_map_fold(((m, k, _v) => {
      return mapPut(m, k, (al_map_get_or(m, k, 0n) | 2048n));
    }), rp1, noret);
    return [ap1, rp2, cf1];
  }
}

/** Fixnum-proven register bitmask for `cmp-i`/`cmn-i` against a tag-0 immediate or `cmp-r` against a proven fixnum GPR, or 0. */
/** @param {string} op @param {readonly unknown[]} ins @param {bigint} pf @returns {bigint} */
function xavA64GcCmpFxm(op, ins, pf) {
  const a = xavI1(ins);
  const b = xavI2(ins);
  if ((!(al_truthy(fixnump(a)) && al_truthy(fixnump(b))))) {
    return 0n;
  } else if (((al_eq(op, sym("cmp-i")) || al_eq(op, sym("cmn-i"))) &&
    (a >= 0n) &&
    (a < 26n) &&
    ((b & 7n) === 0n))) {
    return xavBit(a);
  } else if (al_eq(op, sym("cmp-r"))) {
    const pa = xavA64GcRegPfixP(a, pf);
    const pb = xavA64GcRegPfixP(b, pf);
    if ((al_truthy(pa) && (!al_truthy(pb)) && (b >= 0n) && (b < 26n))) {
      return xavBit(b);
    } else if ((al_truthy(pb) && (!al_truthy(pa)) && (a >= 0n) && (a < 26n))) {
      return xavBit(a);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Propagate conditional tag-proof entries (`om[700..780]`) across `(csel rd r1 r2 cc)` when both arms are `pfix` under `om0[k]`. */
/** @param {XaiIntIntMap} om0 @param {XaiIntIntMap} om1 @param {bigint} rd @param {bigint} r1 @param {bigint} r2 @param {bigint} pfix @returns {XaiIntIntMap} */
function xavA64GcCselOm(om0, om1, rd, r1, r2, pfix) {
  if (((al_len(om0) === 0n) || (rd < 0n) || (rd >= 31n))) {
    return om1;
  } else {
    return al_map_fold(((acc, k, m) => {
      if ((((k >= 700n) && (k < 731n)) || ((k >= 750n) && (k < 781n)))) {
        const rtag = ((k >= 750n) ? al_wrap((k - 750n)) : al_wrap((k - 700n)));
        const ok1 = (
          al_bool((r1 === 31n)) ||
          (al_bool((r1 >= 0n)) && (al_bool((r1 < 31n)) && al_bool((!(((pfix | m) & xavBit(r1)) === 0n)))))
        );
        const ok2 = (
          al_bool((r2 === 31n)) ||
          (al_bool((r2 >= 0n)) && (al_bool((r2 < 31n)) && al_bool((!(((pfix | m) & xavBit(r2)) === 0n)))))
        );
        if (((!(rtag === rd)) && al_truthy(ok1) && al_truthy(ok2))) {
          return mapPut(acc, k, (al_map_get_or(acc, k, 0n) | xavBit(rd)));
        } else {
          return acc;
        }
      } else {
        return acc;
      }
    }), om1, om0);
  }
}

/** Mark result GPR lanes `r..7` whose bit is set in `mask` as `'tag0` after a MIR-verified fixnum-returning call. */
/** @param {readonly unknown[]} st @param {bigint} r @param {bigint} mask @returns {readonly unknown[]} */
function xavA64CspMarkTag0Lanes(st, r, mask) {
  if ((r >= 8n)) {
    return st;
  } else if ((!((mask & xavBit(r)) === 0n))) {
    return xavA64CspMarkTag0Lanes(mapPut(st, r, sym("tag0")), al_wrap((r + 1n)), mask);
  } else {
    return xavA64CspMarkTag0Lanes(st, al_wrap((r + 1n)), mask);
  }
}

/**
 * Step `(csel rd r1 r2 cc)` in A-CSP: returns `'tag0` when both arms are `tag0` (or guarded by active NZCV `tmap[200]`),
 * returns `'fxk` (GC-safe non-heap, NOT `'tag0`) for canonical MV-receive cascade `tmap[201]/tmap[203]` with `7`/`15`
 * fallback, else records both operand tokens (depth 1).
 */
/** @param {readonly unknown[]} st @param {readonly unknown[]} ins @param {bigint} d @param {readonly unknown[]} cx @returns {readonly unknown[]} */
function xavA64CspStepCsel(st, ins, d, cx) {
  const r1 = xavI2(ins);
  const r2 = xavI3(ins);
  const cc = xavI4(ins);
  const a = xavA64CspGtok(st, r1, null);
  const b = xavA64CspGtok(st, r2, null);
  const tm = al_at(st, 67n);
  const fxm = al_map_get_or(tm, 200n, 0n);
  const mvBase = (
    al_equal(cc, "gt")
      ? (
        al_truthy(fixnump(d))
          ? (
            (d >= 1n)
              ? (
                (d <= 7n)
                  ? (
                    al_equal(r1, d)
                      ? (
                        (al_map_get_or(tm, 203n, -1n) === d)
                          ? (
                            (!((al_map_get_or(tm, 201n, 0n) & xavBit(d)) === 0n))
                              ? xavA64CspTag0P(a, al_at(cx, 6n))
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
  const mvT0 = (al_truthy(mvBase) ? xavA64CspTag0P(b, al_at(cx, 6n)) : null);
  const mvFxk = (
    al_truthy(mvBase)
      ? (
        pairp(b) &&
        (al_eq(head(b), sym("k")) && (al_bool((tail(b) === 7n)) || al_bool((tail(b) === 15n))))
      )
      : null
  );
  const aT0 = al_or(
    xavA64CspTag0P(a, al_at(cx, 6n)),
    () => (
      (al_equal(cc, "eq") || al_equal(cc, "e"))
        ? (
          al_truthy(fixnump(r1))
            ? (al_bool((r1 >= 0n)) && (al_bool((r1 < 31n)) && al_bool((!((fxm & xavBit(r1)) === 0n)))))
            : null
        )
        : null
    )
  );
  const bT0 = al_or(
    xavA64CspTag0P(b, al_at(cx, 6n)),
    () => (
      al_equal(cc, "ne")
        ? (
          al_truthy(fixnump(r2))
            ? (al_bool((r2 >= 0n)) && (al_bool((r2 < 31n)) && al_bool((!((fxm & xavBit(r2)) === 0n)))))
            : null
        )
        : null
    )
  );
  const tok = ((al_truthy(mvT0) || (al_truthy(aT0) && al_truthy(bT0))) ? sym("tag0") : (al_truthy(mvFxk) ? sym("fxk") : xavA64CspCselTok(a, b, al_at(cx, 6n))));
  return xavA64CspGset(st, d, tok);
}

/** Initial entry `tmap`: assigns each GPR `r` (`0..30`) its own entry copy-ID `300+r -> r` (pure MIR, zero SSA names). */
/** @param {bigint} r @param {ReadonlyMap<unknown, unknown>} m @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapEntry(r, m) {
  if ((r >= 31n)) {
    return m;
  } else {
    return xavA64CspTmapEntry(al_wrap((r + 1n)), mapPut(m, al_wrap((300n + r)), r));
  }
}

/**
 * Exact equivalence-class intersection of two pure-MIR `tmap` maps: `100..200` GPR masks intersect bitwise; copy-ID
 * keys (`< 0`, `0..30`, `300..330`) present in both maps stay linked iff `(ta[k1], tb[k1]) == (ta[k2], tb[k2])`,
 * using deterministic canonical ID `200000000 + min_k + 1000000` when `v1 != v2` and that ID is not already kept
 * unchanged by any copy-ID key (preventing cross-join copy-ID collision).
 */
/** @param {ReadonlyMap<unknown, unknown>} ta @param {ReadonlyMap<unknown, unknown>} tb @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapJoin(ta, tb) {
  if (al_eq(ta, tb)) {
    return ta;
  } else if (((al_len(ta) === 0n) || (al_len(tb) === 0n))) {
    return new Map();
  } else {
    const kept = al_map_fold(((km, k, v1) => {
      if ((((k < 100n) || (k >= 300n)) && tb.has(k) && (v1 === (tb.get(k) ?? null)))) {
        return mapPut(km, v1, true);
      } else {
        return km;
      }
    }), new Map(), ta);
    const grp = al_map_fold(((g, k, v1) => {
      if ((((k < 100n) || (k >= 300n)) && tb.has(k))) {
        const pk = cons(v1, (tb.get(k) ?? null));
        const cur = al_map_get_or(g, pk, null);
        if (pairp(cur)) {
          return mapPut(g, pk, cons(((k < head(cur)) ? k : head(cur)), al_wrap((tail(cur) + 1n))));
        } else {
          return mapPut(g, pk, cons(k, 1n));
        }
      } else {
        return g;
      }
    }), new Map(), ta);
    return al_map_fold(((m, k, v1) => {
      if ((!tb.has(k))) {
        return m;
      } else {
        const v2 = (tb.get(k) ?? null);
        if (((k >= 100n) && (k <= 200n))) {
          const nv = (v1 & v2);
          if ((nv === 0n)) {
            return m;
          } else {
            return mapPut(m, k, nv);
          }
        } else if (((k < 100n) || (k >= 300n))) {
          const info = al_map_get_or(grp, cons(v1, v2), null);
          if ((v1 === v2)) {
            return mapPut(m, k, v1);
          } else if ((pairp(info) && (tail(info) >= 2n))) {
            const cid = al_wrap((200000000n + al_wrap((head(info) + 1000000n))));
            if (kept.has(cid)) {
              return m;
            } else {
              return mapPut(m, k, cid);
            }
          } else {
            return m;
          }
        } else if ((v1 === v2)) {
          return mapPut(m, k, v1);
        } else {
          return m;
        }
      }
    }), new Map(), ta);
  }
}

/** True when token `tok` must never be upgraded to a tag-000 fixnum (`frame`, `tc`, `dp`, `clob`, `stale`, `undef`). */
// local
/** @returns {boolean} */
function xavA64CspNoTag0TokP(tok) {
  return al_or(
    xavA64CspFrameTokP(tok),
    () => al_or(
      xavA64CspTcTokP(tok),
      () => al_or(
        xavA64CspDpTokP(tok),
        () => (al_eq(tok, sym("clob")) || (al_eq(tok, sym("stale")) || al_eq(tok, sym("undef"))))
      )
    )
  );
}

/** Drop every copy-ID entry (`<0`, `0..30`, `300..330`) in `tm` currently equal to `vid` (prevents loop-redef aliasing). */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} vid @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapKillVid(tm, vid) {
  if ((al_len(tm) === 0n)) {
    return tm;
  } else {
    return al_map_fold(((m, k, v) => {
      if ((((k < 100n) || (k >= 300n)) && (v === vid))) {
        return m;
      } else {
        return mapPut(m, k, v);
      }
    }), new Map(), tm);
  }
}

/** Bitmask of GPRs `0..30` (`!= skip-r`, non-pointer/frame/stale) in `tm` whose MIR copy-ID (`300+r`) equals `vid`. */
// local
/** @param {readonly unknown[]} st @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} vid @param {bigint} skipR @returns {bigint} */
function xavA64CspTmapVidGmask(st, tm, vid, skipR) {
  return al_map_fold(((acc, k, v) => {
    if (((k >= 300n) && (k < 331n) && (v === vid))) {
      const r = al_wrap((k - 300n));
      if (((r === skipR) || al_truthy(xavA64CspNoTag0TokP(al_at(st, r))))) {
        return acc;
      } else {
        return (acc | xavBit(r));
      }
    } else {
      return acc;
    }
  }), 0n, tm);
}

/**
 * Fail-closed NZCV flag-clobber check: returns `nil` ONLY on explicitly verified non-flag-writing AArch64 opcodes;
 * every flag-setting op (`adds-*`, `subs-*`, `adcs`, `cmn-*`, `cmp-*`, `tst-*`, `ccmp-*`, `fcmp-*`), call, label,
 * and unknown op returns `t` (invalidating `tmap[200]` and `tmap[203]`).
 */
/** @returns {boolean} */
function xavA64CspClobFlagsP(op) {
  switch (op) {
    case sym("movz"):
    case sym("movk"):
    case sym("movn"):
    case sym("mov-rr"):
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("add-ext"):
    case sym("sub-ext"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("crc32cb"):
    case sym("crc32ch"):
    case sym("crc32cw"):
    case sym("crc32cx"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("msub"):
    case sym("madd"):
    case sym("add-i"):
    case sym("add-i12"):
    case sym("sub-i"):
    case sym("sub-i12"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("and-bm"):
    case sym("orr-bm"):
    case sym("eor-bm"):
    case sym("and-bm0"):
    case sym("orr-bm0"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("fcsel-d"):
    case sym("cset"):
    case sym("ldur-x"):
    case sym("stur-x"):
    case sym("ldur-w"):
    case sym("stur-w"):
    case sym("ldursw-x"):
    case sym("ldur-h"):
    case sym("stur-h"):
    case sym("ldursh-x"):
    case sym("ldur-b"):
    case sym("stur-b"):
    case sym("ldursb-x"):
    case sym("ldur-d"):
    case sym("stur-d"):
    case sym("ldur-s"):
    case sym("stur-s"):
    case sym("ldur-q"):
    case sym("stur-q"):
    case sym("ldr-x"):
    case sym("str-x"):
    case sym("ldr-w"):
    case sym("str-w"):
    case sym("ldrsw-x"):
    case sym("ldr-h"):
    case sym("str-h"):
    case sym("ldrsh-x"):
    case sym("ldr-b"):
    case sym("str-b"):
    case sym("ldrsb-x"):
    case sym("ldr-d"):
    case sym("str-d"):
    case sym("ldr-s"):
    case sym("str-s"):
    case sym("ldr-q"):
    case sym("str-q"):
    case sym("ldr-rx"):
    case sym("str-rx"):
    case sym("ldr-rw"):
    case sym("str-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("str-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("str-rb"):
    case sym("ldrsb-rx"):
    case sym("ldr-rd"):
    case sym("str-rd"):
    case sym("ldr-rs"):
    case sym("str-rs"):
    case sym("ldr-rq"):
    case sym("str-rq"):
    case sym("stp-pre"):
    case sym("stp-off"):
    case sym("stp-d-off"):
    case sym("stp-q-off"):
    case sym("ldp-post"):
    case sym("ldp-off"):
    case sym("ldp-d-off"):
    case sym("ldp-q-off"):
    case sym("ldar-x"):
    case sym("stlr-x"):
    case sym("ldar-w"):
    case sym("stlr-w"):
    case sym("ldar-h"):
    case sym("stlr-h"):
    case sym("ldar-b"):
    case sym("stlr-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    case sym("stlxr-x"):
    case sym("stlxr-w"):
    case sym("stlxr-h"):
    case sym("stlxr-b"):
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    case sym("ldaddal-x"):
    case sym("ldaddal-w"):
    case sym("ldaddal-h"):
    case sym("ldaddal-b"):
    case sym("swpal-x"):
    case sym("swpal-w"):
    case sym("swpal-h"):
    case sym("swpal-b"):
    case sym("ldsetal-x"):
    case sym("ldsetal-w"):
    case sym("ldclral-x"):
    case sym("ldclral-w"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("adr-str-x"):
    case sym("b"):
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("tbz"):
    case sym("tbnz"):
    case sym("ret"):
    case sym("nop"):
    case sym("align32"):
    case sym("dmb-ish"):
    case sym("dmb-ishld"):
    case sym("dmb-oshld"):
    case sym("dmb-osh"):
    case sym("dsb-ish"):
    case sym("dsb-ishst"):
    case sym("dsb-sy"):
    case sym("isb"):
    case sym("yield"):
    case sym("clrex"):
    case sym("fadd-d"):
    case sym("fsub-d"):
    case sym("fmul-d"):
    case sym("fdiv-d"):
    case sym("fsqrt-d"):
    case sym("frintm-d"):
    case sym("frintp-d"):
    case sym("frintz-d"):
    case sym("fmadd-d"):
    case sym("fmsub-d"):
    case sym("fmov-dd"):
    case sym("fmov-dx"):
    case sym("fmov-xd"):
    case sym("fmov-di"):
    case sym("scvtf-dx"):
    case sym("fcvtzs-xd"):
    case sym("fadd-s"):
    case sym("fsub-s"):
    case sym("fmul-s"):
    case sym("fdiv-s"):
    case sym("fsqrt-s"):
    case sym("fmadd-s"):
    case sym("fmsub-s"):
    case sym("fmov-ss"):
    case sym("fmov-sx"):
    case sym("fmov-xs"):
    case sym("fcvt-ds"):
    case sym("fcvt-sd"):
    case sym("fcvt-sh"):
    case sym("fcvt-hs"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su1"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-sdot-s4"):
    case sym("v-zip1-d"):
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-bsl"):
    case sym("v-eor"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-rev32"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256su0"):
    case sym("v-saddlp-s4"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-gpr"):
    case sym("v-fsqrt"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-dup-elt"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    case sym("v-movi0"):
    {
      return null;
    }
    default:
    {
      return true;
    }
  }
}

/** Propagate `tmap[100..130]` tag-0 GPR masks across `(csel rd r1 r2 cc)` when both `r1` and `r2` are `tag0` or in `tm0[k]`. */
// local
/** @param {readonly unknown[]} st @param {ReadonlyMap<unknown, unknown>} tm0 @param {ReadonlyMap<unknown, unknown>} tm1 @param {bigint} rd @param {bigint} r1 @param {bigint} r2 @param {ReadonlyMap<unknown, unknown>} gcs @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapCsel(st, tm0, tm1, rd, r1, r2, gcs) {
  const t1 = xavA64CspTag0P(xavA64CspGtok(st, r1, null), gcs);
  const t2 = xavA64CspTag0P(xavA64CspGtok(st, r2, null), gcs);
  return al_map_fold(((m, k, v) => {
    if (((k >= 100n) && (k < 131n) && (!(al_wrap((k - 100n)) === rd)))) {
      const ok1 = (
        al_truthy(t1)
          ? t1
          : (al_bool((r1 >= 0n)) && (al_bool((r1 < 31n)) && al_bool((!((v & xavBit(r1)) === 0n)))))
      );
      const ok2 = (
        al_truthy(t2)
          ? t2
          : (al_bool((r2 >= 0n)) && (al_bool((r2 < 31n)) && al_bool((!((v & xavBit(r2)) === 0n)))))
      );
      if ((al_truthy(ok1) && al_truthy(ok2))) {
        return mapPut(m, k, (al_map_get_or(m, k, 0n) | xavBit(rd)));
      } else {
        return m;
      }
    } else {
      return m;
    }
  }), tm1, tm0);
}

/** Drop all frame-slot copy-IDs (`k < 0`) in `tm` overlapping `[lo, hi)` (or all `< 0` when `all-p` is true). */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {boolean} allP @param {bigint} lo @param {bigint} hi @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapKillStk(tm, allP, lo, hi) {
  if ((al_len(tm) === 0n)) {
    return tm;
  } else {
    return al_map_fold(((m, k, v) => {
      if (((k < 0n) && (al_truthy(allP) || ((k < hi) && (al_wrap((k + 8n)) > lo))))) {
        return m;
      } else {
        return mapPut(m, k, v);
      }
    }), new Map(), tm);
  }
}

/** Link register `rs` (`0..30`) and frame slot `off < 0` with a shared MIR copy-ID in `tm` (seeding fresh `fv` if absent). */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} rs @param {bigint} off @param {bigint} j @param {bigint} slotK @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapLinkStore(tm, rs, off, j, slotK) {
  if (((rs < 0n) || (rs >= 31n) || (off >= 0n))) {
    return tm;
  } else {
    const rk = al_wrap((300n + rs));
    if (tm.has(rk)) {
      return mapPut(tm, off, (tm.get(rk) ?? null));
    } else {
      const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + slotK))));
      return mapPut(mapPut(xavA64CspTmapKillVid(tm, fv), rk, fv), off, fv);
    }
  }
}

/** Update frame-slot MIR copy-IDs (`< 0`) in `tm1` for memory store `ins` at `j` using pre-instruction `st`. */
// local
/** @param {readonly unknown[]} st @param {ReadonlyMap<unknown, unknown>} tm1 @param {readonly unknown[]} ins @param {bigint} j @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapStore(st, tm1, ins, j) {
  if ((xavA64DynStoreBase(ins) >= 0n)) {
    return xavA64CspTmapKillStk(tm1, true, 0n, 0n);
  } else {
    const [isSt, base, lo, hi] = xavA64StoreSpan(ins);
    if ((!al_truthy(isSt))) {
      return tm1;
    } else if (((base === 28n) && al_equal(al_at(st, 28n), cons(sym("tc"), 0n)))) {
      return tm1;
    } else if (((base === 29n) && al_equal(al_at(st, 29n), cons(sym("f"), 0n)))) {
      const tm2 = xavA64CspTmapKillStk(tm1, null, lo, hi);
      const op = head(ins);
      if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
        (lo < 0n) &&
        ((lo & 7n) === 0n) &&
        al_truthy(fixnump(xavI1(ins))))) {
        return xavA64CspTmapLinkStore(tm2, xavI1(ins), lo, j, xavI1(ins));
      } else if ((al_eq(op, sym("stp-off")) && (lo < 0n) && ((lo & 7n) === 0n))) {
        const r0 = xavI1(ins);
        const r1 = xavI2(ins);
        const tm3 = (al_truthy(fixnump(r0)) ? xavA64CspTmapLinkStore(tm2, r0, lo, j, r0) : tm2);
        if (al_truthy(fixnump(r1))) {
          return xavA64CspTmapLinkStore(tm3, r1, al_wrap((lo + 8n)), j, al_wrap((32n + r1)));
        } else {
          return tm3;
        }
      } else {
        return tm2;
      }
    } else {
      return xavA64CspTmapKillStk(tm1, true, 0n, 0n);
    }
  }
}

/** Assign fresh MIR copy-ID `100 + j*64 + r` to GPR `r`, first invalidating any existing entry with that same ID. */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} j @param {bigint} r @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapSetFresh(tm, j, r) {
  if (((r < 0n) || (r >= 31n))) {
    return tm;
  } else {
    const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + r))));
    return mapPut(xavA64CspTmapKillVid(tm, fv), al_wrap((300n + r)), fv);
  }
}

/** Assign fresh MIR copy-IDs for every GPR `r` in `[r, 31)` whose bit is set in `wm`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} wm @param {bigint} j @param {bigint} r @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapFreshWm(tm, wm, j, r) {
  if (((r >= 31n) || (wm === 0n))) {
    return tm;
  } else if ((!((wm & xavBit(r)) === 0n))) {
    return xavA64CspTmapFreshWm(xavA64CspTmapSetFresh(tm, j, r), wm, j, al_wrap((r + 1n)));
  } else {
    return xavA64CspTmapFreshWm(tm, wm, j, al_wrap((r + 1n)));
  }
}

/** Propagate `tm0` GPR tag-proof mask bits from `rs` to `rd` across `(mov-rr rd rs)` for keys `100..200`. */
// local
/** @param {ReadonlyMap<unknown, unknown>} tm @param {bigint} rd @param {bigint} rs @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapMovMasks(tm, rd, rs) {
  const bs = xavBit(rs);
  const bd = xavBit(rd);
  return al_map_fold(((m, k, v) => {
    if (((k >= 100n) && (k <= 200n) && (!(k === al_wrap((100n + rd)))) && (!((v & bs) === 0n)))) {
      return mapPut(m, k, (v | bd));
    } else {
      return m;
    }
  }), tm, tm);
}

/** Update MV-receive cascade keys `201..204` in `tm` across instruction `ins` (pure MIR, matched to A64-MIR-GC `mv-keep`). */
// local
/** @param {readonly unknown[]} st @param {ReadonlyMap<unknown, unknown>} tm0 @param {ReadonlyMap<unknown, unknown>} tm @param {readonly unknown[]} ins @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspTmapMv(st, tm0, tm, ins) {
  if ((!tm0.has(201n))) {
    return tm;
  } else {
    const op = head(ins);
    if ((al_eq(op, sym("ldp-off")) &&
      al_equal(xavI3(ins), 28n) &&
      al_equal(xavI4(ins), 27n) &&
      al_equal(al_at(st, 28n), cons(sym("tc"), 0n)) &&
      al_truthy(fixnump(xavI1(ins))) &&
      al_truthy(fixnump(xavI2(ins))))) {
      return mapPut(mapPut(tm, 204n, xavI1(ins)), 202n, xavI2(ins));
    } else if (((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
      al_equal(xavI2(ins), 28n) &&
      al_equal(al_at(st, 28n), cons(sym("tc"), 0n)) &&
      al_truthy(fixnump(xavI1(ins))))) {
      if (al_equal(xavI3(ins), 224n)) {
        return mapPut(tm, 202n, xavI1(ins));
      } else if (al_equal(xavI3(ins), 216n)) {
        return mapPut(tm, 204n, xavI1(ins));
      } else {
        return tm;
      }
    } else if ((al_eq(op, sym("cmp-r")) &&
      al_truthy(fixnump(xavI1(ins))) &&
      al_equal(xavI2(ins), 29n) &&
      al_equal(al_at(st, 29n), cons(sym("f"), 0n)) &&
      (al_map_get_or(tm0, 202n, -1n) === xavI1(ins)))) {
      return mapPut(tm, 203n, 0n);
    } else if ((al_eq(op, sym("ccmp-i")) &&
      al_truthy(fixnump(xavI1(ins))) &&
      al_truthy(fixnump(xavI2(ins))) &&
      al_equal(xavI3(ins), 4n) &&
      stringp(xavI4(ins)) &&
      tm0.has(203n) &&
      (al_map_get_or(tm0, 204n, -1n) === xavI1(ins)) &&
      al_truthy((() => {
        const prev = (tm0.get(203n) ?? null);
        const k = xavI2(ins);
        const cc = xavI4(ins);
        return (
          al_bool((k >= 1n)) &&
          (
            al_bool((k <= 7n)) &&
            (
              (al_bool((prev === 0n)) && (al_equal(cc, "eq") || al_equal(cc, "e"))) ||
              (al_bool((prev > 0n)) && (al_equal(cc, "gt") && al_bool((k > prev))))
            )
          )
        );
      })()))) {
      return mapPut(tm, 203n, xavI2(ins));
    } else if (((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
      al_equal(xavI2(ins), 28n) &&
      (al_equal(xavI3(ins), 216n) || al_equal(xavI3(ins), 224n)))) {
      return mapDel(mapDel(mapDel(mapDel(tm, 201n), 202n), 203n), 204n);
    } else {
      return tm;
    }
  }
}

/** Pure-MIR step of `tmap` (slot 67) across instruction `ins` at `j` (clears everything on GC safepoint calls, seeding `201` for `rpfix` MV returns). */
/** @param {readonly unknown[]} st @param {readonly unknown[]} ins @param {bigint} j @param {boolean} spP @param {ReadonlyMap<unknown, unknown>} gcs @param {XaiStrIntMap} rpfix @returns {ReadonlyMap<unknown, unknown>} */
function xavA64CspStepTmap(st, ins, j, spP, gcs, rpfix) {
  const op = head(ins);
  const mvRm = (
    (al_eq(op, sym("bl")) && stringp(xavI1(ins)))
      ? ((al_map_get_or(rpfix, xavI1(ins), 0n) >> 11n) & 254n)
      : 0n
  );
  if ((al_truthy(member(op, [sym("bl"), sym("blr")])) && al_truthy(spP))) {
    if ((mvRm > 0n)) {
      return mapPut(new Map(), 201n, mvRm);
    } else {
      return new Map();
    }
  } else {
    const tm0 = al_at(st, 67n);
    const wm = (al_truthy(member(op, [sym("bl"), sym("blr")])) ? 1074266111n : (al_eq(op, sym("lbl")) ? 196608n : xavA64GprWriteMask(ins)));
    const fclob = xavA64CspClobFlagsP(op);
    const kstk = al_bool((!((wm & xavBit(29n)) === 0n)));
    const kmv = al_or(
      member(op, [sym("bl"), sym("blr")]),
      () => (al_truthy(kstk) ? kstk : al_bool((!((wm & xavBit(28n)) === 0n))))
    );
    const tm1 = (
      ((al_len(tm0) === 0n) || ((wm === 0n) && (!al_truthy(fclob)) && (!al_truthy(kmv))))
        ? tm0
        : al_map_fold(((m, k, v) => {
          if ((k < 0n)) {
            if (al_truthy(kstk)) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else if ((k === 200n)) {
            if (al_truthy(fclob)) {
              return m;
            } else {
              const nv = (v & (wm ^ -1n));
              if ((nv === 0n)) {
                return m;
              } else {
                return mapPut(m, k, nv);
              }
            }
          } else if ((k === 201n)) {
            if (al_truthy(kmv)) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else if (((k === 202n) || (k === 204n))) {
            if ((al_truthy(kmv) || (!((wm & xavBit(v)) === 0n)))) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else if ((k === 203n)) {
            if ((al_truthy(kmv) || al_truthy(fclob))) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else if (((k >= 100n) && (k < 131n))) {
            if ((!((wm & xavBit(al_wrap((k - 100n)))) === 0n))) {
              return m;
            } else {
              const nv = (v & (wm ^ -1n));
              if ((nv === 0n)) {
                return m;
              } else {
                return mapPut(m, k, nv);
              }
            }
          } else if ((k < 31n)) {
            if ((!((wm & xavBit(k)) === 0n))) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else if (((k >= 300n) && (k < 331n))) {
            if ((!((wm & xavBit(al_wrap((k - 300n)))) === 0n))) {
              return m;
            } else {
              return mapPut(m, k, v);
            }
          } else {
            return mapPut(m, k, v);
          }
        }), new Map(), tm0)
    );
    const tm1a = xavA64CspTmapMv(st, tm0, xavA64CspTmapStore(st, tm1, ins, j), ins);
    const d = xavI1(ins);
    if (al_truthy(member(op, [sym("bl"), sym("blr")]))) {
      if ((mvRm > 0n)) {
        return mapPut(tm1a, 201n, mvRm);
      } else {
        return tm1a;
      }
    } else if (al_eq(op, sym("lbl"))) {
      return tm1a;
    } else if ((al_eq(op, sym("tst-bm")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_equal(xavI2(ins), 0n) &&
      al_equal(xavI3(ins), 2n))) {
      if (al_truthy(xavA64CspNoTag0TokP(al_at(st, d)))) {
        return tm1a;
      } else {
        const gm = (
          tm0.has(al_wrap((300n + d)))
            ? (xavBit(d) | xavA64CspTmapVidGmask(st, tm0, (tm0.get(al_wrap((300n + d))) ?? null), -1n))
            : xavBit(d)
        );
        return mapPut(tm1a, 200n, gm);
      }
    } else if ((al_eq(op, sym("cmp-i")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_equal(xavI2(ins), 0n) &&
      tm0.has(al_wrap((100n + d))))) {
      return mapPut(tm1a, 200n, (tm0.get(al_wrap((100n + d))) ?? null));
    } else if ((al_eq(op, sym("and-bm")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_truthy(fixnump(xavI2(ins))) &&
      (xavI2(ins) >= 0n) &&
      (xavI2(ins) < 31n) &&
      al_equal(xavI3(ins), 0n) &&
      al_equal(xavI4(ins), 2n))) {
      const rn = xavI2(ins);
      const okRn = al_bool((!(al_truthy(xavA64CspNoTag0TokP(al_at(st, rn))))));
      const vid = (
        (al_truthy(okRn) && tm0.has(al_wrap((300n + rn))))
          ? (tm0.get(al_wrap((300n + rn))) ?? null)
          : -1n
      );
      const tm2 = xavA64CspTmapSetFresh(tm1a, j, d);
      const tm3 = ((vid >= 0n) ? mapPut(tm2, d, vid) : tm2);
      const gm = (
        al_truthy(okRn)
          ? (((!(rn === d)) ? xavBit(rn) : 0n) | ((vid >= 0n) ? xavA64CspTmapVidGmask(st, tm0, vid, d) : 0n))
          : 0n
      );
      if ((gm > 0n)) {
        return mapPut(tm3, al_wrap((100n + d)), gm);
      } else {
        return tm3;
      }
    } else if ((al_eq(op, sym("orr-r")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_truthy(fixnump(xavI2(ins))) &&
      al_truthy(fixnump(xavI3(ins))) &&
      (xavI2(ins) >= 0n) &&
      (xavI2(ins) < 31n) &&
      (xavI3(ins) >= 0n) &&
      (xavI3(ins) < 31n) &&
      tm0.has(al_wrap((100n + xavI2(ins)))) &&
      tm0.has(al_wrap((100n + xavI3(ins)))))) {
      const gm = (((tm0.get(al_wrap((100n + xavI2(ins)))) ?? null) | (tm0.get(al_wrap((100n + xavI3(ins)))) ?? null)) & (xavBit(d) ^ -1n));
      const tm2 = xavA64CspTmapSetFresh(tm1a, j, d);
      if ((gm > 0n)) {
        return mapPut(tm2, al_wrap((100n + d)), gm);
      } else {
        return tm2;
      }
    } else if ((al_eq(op, sym("mov-rr")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_truthy(fixnump(xavI2(ins))) &&
      (xavI2(ins) >= 0n) &&
      (xavI2(ins) < 31n))) {
      const rs = xavI2(ins);
      const tm2 = (tm0.has(al_wrap((300n + rs))) ? mapPut(tm1a, al_wrap((300n + d)), (tm0.get(al_wrap((300n + rs))) ?? null)) : ((!(d === rs)) ? (() => {
        const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + d))));
        return mapPut(mapPut(xavA64CspTmapKillVid(tm1a, fv), al_wrap((300n + rs)), fv), al_wrap((300n + d)), fv);
      })() : xavA64CspTmapSetFresh(tm1a, j, d)));
      const tm3 = (tm0.has(rs) ? mapPut(tm2, d, (tm0.get(rs) ?? null)) : tm2);
      const tm4 = (
        tm0.has(al_wrap((100n + rs)))
          ? (() => {
            const mv = ((tm0.get(al_wrap((100n + rs))) ?? null) & (xavBit(d) ^ -1n));
            if ((mv === 0n)) {
              return tm3;
            } else {
              return mapPut(tm3, al_wrap((100n + d)), mv);
            }
          })()
          : tm3
      );
      return xavA64CspTmapMovMasks(tm4, d, rs);
    } else if (((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_equal(xavI2(ins), 29n) &&
      al_equal(al_at(st, 29n), cons(sym("f"), 0n)) &&
      al_truthy(fixnump(xavI3(ins))) &&
      (xavI3(ins) < 0n))) {
      if (tm0.has(xavI3(ins))) {
        return mapPut(tm1a, al_wrap((300n + d)), (tm0.get(xavI3(ins)) ?? null));
      } else {
        const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + d))));
        return mapPut(mapPut(xavA64CspTmapKillVid(tm1a, fv), xavI3(ins), fv), al_wrap((300n + d)), fv);
      }
    } else if ((al_eq(op, sym("ldp-off")) &&
      al_equal(xavI3(ins), 29n) &&
      al_equal(al_at(st, 29n), cons(sym("f"), 0n)) &&
      al_truthy(fixnump(xavI4(ins))))) {
      const o1 = al_wrap((8n * xavI4(ins)));
      const o2 = al_wrap((o1 + 8n));
      const d1 = xavI1(ins);
      const d2 = xavI2(ins);
      const tm2 = ((!(al_truthy(fixnump(d1)) && (d1 >= 0n) && (d1 < 31n))) ? tm1a : (((o1 < 0n) && tm0.has(o1)) ? mapPut(tm1a, al_wrap((300n + d1)), (tm0.get(o1) ?? null)) : ((o1 < 0n) ? (() => {
        const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + d1))));
        return mapPut(mapPut(xavA64CspTmapKillVid(tm1a, fv), o1, fv), al_wrap((300n + d1)), fv);
      })() : xavA64CspTmapSetFresh(tm1a, j, d1))));
      if ((!(al_truthy(fixnump(d2)) && (d2 >= 0n) && (d2 < 31n)))) {
        return tm2;
      } else if (((o2 < 0n) && tm0.has(o2))) {
        return mapPut(tm2, al_wrap((300n + d2)), (tm0.get(o2) ?? null));
      } else if ((o2 < 0n)) {
        const fv = al_wrap((100n + al_wrap((al_wrap((j * 64n)) + al_wrap((32n + d2))))));
        return mapPut(mapPut(xavA64CspTmapKillVid(tm2, fv), o2, fv), al_wrap((300n + d2)), fv);
      } else {
        return xavA64CspTmapSetFresh(tm2, j, d2);
      }
    } else if ((al_eq(op, sym("csel")) &&
      al_truthy(fixnump(d)) &&
      (d >= 0n) &&
      (d < 31n) &&
      al_truthy(fixnump(xavI2(ins))) &&
      al_truthy(fixnump(xavI3(ins))))) {
      const r1 = xavI2(ins);
      const r2 = xavI3(ins);
      const tm2 = (
        ((r1 >= 0n) &&
          (r1 < 31n) &&
          (r2 >= 0n) &&
          (r2 < 31n) &&
          tm0.has(al_wrap((300n + r1))) &&
          tm0.has(al_wrap((300n + r2))) &&
          ((tm0.get(al_wrap((300n + r1))) ?? null) === (tm0.get(al_wrap((300n + r2))) ?? null)))
          ? mapPut(tm1a, al_wrap((300n + d)), (tm0.get(al_wrap((300n + r1))) ?? null))
          : xavA64CspTmapSetFresh(tm1a, j, d)
      );
      return xavA64CspTmapCsel(st, tm0, tm2, d, r1, r2, gcs);
    } else {
      return xavA64CspTmapFreshWm(tm1a, wm, j, 0n);
    }
  }
}

/** Upgrade one token `cur` to a proven tag-000 word (`(f0 . ns)` when named, `'tag0` otherwise), leaving pointer/frame/stale unchanged. */
// local
/** @param {ReadonlyMap<unknown, unknown>} gcs @returns {(string | [unknown, unknown])} */
function xavA64CspTokToF0(cur, gcs) {
  if (al_truthy(xavA64CspNoTag0TokP(cur))) {
    return cur;
  } else if (pairp(xavA64CspTnames(cur))) {
    if (al_eq(head(cur), sym("f0"))) {
      return cur;
    } else {
      return cons(sym("f0"), tail(cur));
    }
  } else if (al_truthy(xavA64CspTag0P(cur, gcs))) {
    return cur;
  } else {
    return sym("tag0");
  }
}

/** Refine ONLY GPR `r` in `st` to a proven tag-000 word (never broadcasting to unrelated registers by SSA name). */
/** @param {readonly unknown[]} st @param {bigint} r @param {ReadonlyMap<unknown, unknown>} gcs @returns {readonly unknown[]} */
function xavA64CspRefineRegOne(st, r, gcs) {
  if (((r < 0n) || (r >= 31n))) {
    return st;
  } else {
    const cur = al_at(st, r);
    const nw = xavA64CspTokToF0(cur, gcs);
    if (al_eq(nw, cur)) {
      return st;
    } else {
      return mapPut(st, r, nw);
    }
  }
}

/** Refine every GPR `r` (`[r, 31)`) whose bit is set in `gm` via `xav-a64-csp-refine-reg-one`. */
// local
/** @param {readonly unknown[]} st @param {bigint} gm @param {bigint} r @param {ReadonlyMap<unknown, unknown>} gcs @returns {readonly unknown[]} */
function xavA64CspRefineGmask(st, gm, r, gcs) {
  if (((r >= 31n) || (gm === 0n))) {
    return st;
  } else if ((!((gm & xavBit(r)) === 0n))) {
    return xavA64CspRefineGmask(xavA64CspRefineRegOne(st, r, gcs), gm, al_wrap((r + 1n)), gcs);
  } else {
    return xavA64CspRefineGmask(st, gm, al_wrap((r + 1n)), gcs);
  }
}

/** Upgrade ONLY GPRs (`300..330`) and frame slots (`< 0`) in `st` whose MIR copy-ID in `tmap` equals `vid`. */
/** @param {readonly unknown[]} st @param {bigint} vid @param {ReadonlyMap<unknown, unknown>} gcs @returns {readonly unknown[]} */
function xavA64CspRefineVid(st, vid, gcs) {
  if ((vid < 0n)) {
    return st;
  } else {
    const tm = al_at(st, 67n);
    const s1 = al_map_fold(((s, k, v) => {
      if (((k >= 300n) && (k < 331n) && (v === vid))) {
        return xavA64CspRefineRegOne(s, al_wrap((k - 300n)), gcs);
      } else {
        return s;
      }
    }), st, tm);
    const m0 = al_at(s1, 64n);
    const m1 = al_map_fold(((m, k, v) => {
      if (((k < 0n) && (v === vid) && m.has(k))) {
        const cur = (m.get(k) ?? null);
        const nw = xavA64CspTokToF0(cur, gcs);
        if (al_eq(nw, cur)) {
          return m;
        } else {
          return mapPut(m, k, nw);
        }
      } else {
        return m;
      }
    }), m0, tm);
    if (al_eq(m1, m0)) {
      return s1;
    } else {
      return mapPut(s1, 64n, m1);
    }
  }
}

/** On a proven `r == 0` edge, upgrade ONLY MIR-verified copies of `r`'s `(and-bm r src 0 2)` source (`tmap[r]` and `tmap[100+r]`). */
/** @param {readonly unknown[]} st @param {bigint} r @param {ReadonlyMap<unknown, unknown>} gcs @returns {readonly unknown[]} */
function xavA64CspRefineTmapZero(st, r, gcs) {
  if (((r < 0n) || (r >= 31n))) {
    return st;
  } else {
    const tm = al_at(st, 67n);
    const vid = al_map_get_or(tm, r, -1n);
    const s1 = ((vid >= 0n) ? xavA64CspRefineVid(st, vid, gcs) : st);
    const gm = al_map_get_or(tm, al_wrap((100n + r)), 0n);
    if ((gm > 0n)) {
      return xavA64CspRefineGmask(s1, gm, 0n, gcs);
    } else {
      return s1;
    }
  }
}

